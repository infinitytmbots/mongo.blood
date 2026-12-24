#!/usr/bin/env bash
# Run from the package or workspace root. All fixtures are temporary and bound to loopback.
set -euo pipefail
umask 077
export BLOOD_NO_VERDICT_CACHE=1
unset MONGO_TEST_URL MONGO_TEST_REQUIRE_FAULTS MONGO_TEST_REQUIRE_FAILOVER MONGO_TEST_TLS_CA MONGO_TEST_TLS_PASSWORD
work=$(mktemp -d)
container=
cleanup() {
    if [[ -n "$container" ]]; then docker stop -t 8 "$container" >/dev/null || true; fi
    rm -rf -- "$work"
}
trap cleanup EXIT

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
    replica)
        port=37198
        container=$(docker run --rm -d -p "127.0.0.1:$port:$port" mongo:7 --port "$port" --replSet rs0 --setParameter enableTestCommands=1)
        until_ready mongo_eval 'db.adminCommand({ping:1})'
        mongo_eval 'rs.initiate({_id:"rs0",members:[{_id:0,host:"127.0.0.1:37198"}]})'
        until_ready mongo_eval 'if (!db.hello().isWritablePrimary || !db.adminCommand({getParameter:1,enableTestCommands:1}).enableTestCommands) quit(1)'
        export MONGO_TEST_REQUIRE_FAULTS=1
        for suffix in "" "&compressors=zstd" "&compressors=snappy" "&compressors=zlib"; do
            MONGO_TEST_URL="mongodb://127.0.0.1:$port/?replicaSet=rs0$suffix" blood test --release --timeout 100 -k 'live:'
        done
        ;;
    failover)
        container=$(docker run --rm -d -p 127.0.0.1:37211-37213:37211-37213 --entrypoint sh mongo:7 -ec '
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
            --entrypoint mongod mongo:7 --bind_ip_all --auth --tlsMode requireTLS --tlsCertificateKeyFile /server.pem \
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
    *) echo "Usage: bash $0 {replica|failover|tls}" >&2; exit 2 ;;
esac
