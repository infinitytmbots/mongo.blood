#!/usr/bin/env bash
# Run from the package or workspace root. All fixtures are temporary and bound to loopback.
set -euo pipefail
umask 077
export BLOOD_NO_VERDICT_CACHE=1
unset MONGO_TEST_URL MONGO_TEST_SHARED_URL MONGO_TEST_REQUIRE_FAULTS MONGO_TEST_REQUIRE_FAILOVER MONGO_TEST_TLS_CA MONGO_TEST_TLS_PASSWORD
image=mongo:${MONGO_VERSION:-9.0}
work=$(mktemp -d)
container=
cleanup() {
    if [[ -n "$container" ]]; then docker stop -t 8 "$container" >/dev/null || true; fi
    rm -rf -- "$work"
}
trap cleanup EXIT

# The fixtures come from the pinned checkout unless MONGODB_SPECS overrides it.
specs_root() {
    echo "${MONGODB_SPECS:-specs/upstream}"
}

# Suites record their counts here, for the compatibility table. Nothing else is written.
export MONGO_SPEC_LEDGER="${MONGO_SPEC_LEDGER:-specs/results}"

# Wait for each prerequisite to succeed, including the actual election.
until_ready() {
    for ((i=0; i<60; i++)); do
        if "$@" >"$work/last" 2>&1; then return 0; fi
        sleep 1
    done
    cat "$work/last" >&2
    return 1
}

mongo_eval() {
    docker exec "$container" mongosh --quiet --port "$port" --eval "$1"
}

case "${1:-}" in
    replica | shared | specs)
        port=37198
        container=$(docker run --rm -d -p "127.0.0.1:$port:$port" "$image" --port "$port" --replSet rs0 --setParameter enableTestCommands=1)
        until_ready mongo_eval 'db.adminCommand({ping:1})'
        mongo_eval 'rs.initiate({_id:"rs0",members:[{_id:0,host:"127.0.0.1:37198"}]})'
        until_ready mongo_eval 'if (!db.hello().isWritablePrimary || !db.adminCommand({getParameter:1,enableTestCommands:1}).enableTestCommands) quit(1)'
        if [[ "$1" == shared || "$1" == specs ]]; then
            test -d "$(specs_root)/source/crud/tests"
            # The suites that need no server leave ledgers too, so the table covers them all. Without
            # MONGO_TEST_DNS most of the SRV tests don't run, and the table would call the rest complete.
            if [[ "$1" == specs ]]; then MONGO_TEST_DNS=1 blood test --timeout 100 -k 'official' --show-output; fi
            MONGO_TEST_SHARED_URL="mongodb://127.0.0.1:$port/?replicaSet=rs0" blood test --timeout 600 -k 'shared driver tests' --show-output
            if [[ "$1" == specs ]]; then
                echo
                python3 .github/scripts/spec_table.py
            fi
            exit
        fi
        export MONGO_TEST_REQUIRE_FAULTS=1
        for suffix in "" "&compressors=zstd" "&compressors=snappy" "&compressors=zlib"; do
            MONGO_TEST_URL="mongodb://127.0.0.1:$port/?replicaSet=rs0$suffix" blood test --release --timeout 100 -k 'live:'
        done
        ;;
    failover)
        container=$(docker run --rm -d -p 127.0.0.1:37211-37213:37211-37213 --entrypoint sh "$image" -ec '
            for member in 37211 37212 37213; do
                mkdir "/tmp/rs$member"
                mongod --dbpath "/tmp/rs$member" --port "$member" --bind_ip_all --replSet audit \
                    --wiredTigerCacheSizeGB 0.25 --logpath "/tmp/m$member.log" --fork
            done
            exec tail -f /tmp/m37211.log')
        # They start one by one, and the election needs them all. The last one here gets the commands below.
        for port in 37213 37212 37211; do until_ready mongo_eval 'db.adminCommand({ping:1})'; done
        mongo_eval 'rs.initiate({_id:"audit",members:[37211,37212,37213].map((p,i)=>({_id:i,host:"127.0.0.1:"+p}))})'
        until_ready mongo_eval 'let states=rs.status().members.map(m=>m.state); if (!states.includes(1) || states.filter(x=>x===2).length!==2) quit(1)'
        export MONGO_TEST_REQUIRE_FAILOVER=1
        export MONGO_TEST_URL="mongodb://127.0.0.1:37211,127.0.0.1:37212,127.0.0.1:37213/?replicaSet=audit"
        blood test --timeout 100 -k 'reads can go to a secondary'
        ;;
    tls)
        (
            cd "$work"
            openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj /CN=BloodLocalTestCA -days 2 \
                -keyout ca.key -out ca.crt -addext 'basicConstraints=critical,CA:TRUE' -addext 'keyUsage=critical,keyCertSign,cRLSign'
            openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj /CN=localhost -keyout server.key -out server.csr
            printf '%s\n' 'subjectAltName=DNS:localhost' 'basicConstraints=critical,CA:FALSE' 'keyUsage=critical,digitalSignature' \
                'extendedKeyUsage=serverAuth,clientAuth' > extensions
            openssl x509 -req -in server.csr -days 2 -CA ca.crt -CAkey ca.key -CAcreateserial -out server.crt -extfile extensions
            cat server.crt server.key > server.pem
        )
        container=$(docker run --rm -d -p 127.0.0.1:37201:27017 -v "$work/server.pem:/server.pem:ro" -v "$work/ca.crt:/ca.crt:ro" \
            --entrypoint mongod "$image" --bind_ip_all --auth --tlsMode requireTLS --tlsCertificateKeyFile /server.pem \
            --tlsCAFile /ca.crt --tlsAllowConnectionsWithoutCertificates)
        shell=(mongosh --host localhost --quiet --tls --tlsCAFile /ca.crt)
        until_ready docker exec "$container" "${shell[@]}" --eval 'db.adminCommand({ping:1})'
        password=$(openssl rand -hex 24)
        admin=$(openssl rand -hex 24)
        docker exec -i "$container" "${shell[@]}" --file /dev/stdin <<JS
const a=db.getSiblingDB("admin")
a.createUser({user:"testadmin",pwd:"$admin",roles:["userAdminAnyDatabase"]})
a.auth("testadmin","$admin")
a.createUser({user:"audit_local",pwd:"$password",roles:[{role:"readWrite",db:"blood_audit"}]})
JS
        MONGO_TEST_TLS_CA="$work/ca.crt" MONGO_TEST_TLS_PASSWORD="$password" blood test --timeout 100 -k 'authenticated TLS'
        ;;
    app)
        # Builds the skill's program in a new project, against a tagged copy of this package.
        root=$PWD
        version=$(sed -n 's/^ *version: "\(.*\)".*/\1/p' package.blood)
        mkdir "$work/repo" "$work/app"
        tar --exclude .git --exclude .blood --exclude .mongodb-specs -cf - . | tar -C "$work/repo" -xf -
        git -C "$work/repo" init -q
        git -C "$work/repo" add -A
        git -C "$work/repo" -c user.name=test -c user.email=test@example.invalid commit -qm copy
        git -C "$work/repo" tag "v$version"
        cd "$work/app"
        python3 - "$root/skills/mongo-blood/SKILL.md" "file://$work/repo" <<'P'
import re, sys
from pathlib import Path
blocks = re.findall(r"```rust\n(.*?)```", Path(sys.argv[1]).read_text(), re.S)
one = lambda start: next(b for b in blocks if b.startswith(start))
Path("package.blood").write_text(one("Package {").replace("https://github.com/infinitytmbots/mongo.blood", sys.argv[2]))
Path("main.blood").write_text(one("namespace app"))
Path("main_tests.blood").write_text("namespace app\n\n" + one("/// Adds the points") + "\n" + one("test "))
P
        BLOOD_TOOLCHAIN=$(sed -n 's/^ *toolchain: "\(.*\)".*/\1/p' "$root/package.blood")
        export BLOOD_TOOLCHAIN BLOOD_CACHE_DIR="$work/cache"
        blood pkg lock
        blood check
        blood test
        container=$(docker run --rm -d -p 127.0.0.1:37202:27017 "$image")
        port=27017
        until_ready mongo_eval 'db.adminCommand({ping:1})'
        export MONGODB_URL=mongodb://127.0.0.1:37202
        for visits in 1 2; do blood run | tee "$work/said"; grep -qx "Ada: $visits" "$work/said"; done
        ;;
    *) echo "Usage: MONGO_VERSION=8.0 bash $0 {replica|shared|specs|failover|tls|app}" >&2; exit 2 ;;
esac
