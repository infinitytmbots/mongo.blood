#!/usr/bin/env bash
# Exercise the updater with local Git remotes and canned GitHub responses. No credentials or network needed.
set -euo pipefail
fail() { echo "Updater test failed: $*" >&2; exit 1; }
script="$(cd "$(dirname "$0")" && pwd)/blood_update.sh"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cd "$scratch"
export RUNNER_TEMP="$PWD" GITHUB_OUTPUT="$PWD/outputs" GITHUB_REPOSITORY=owner/test GITHUB_SERVER_URL=https://example.invalid
export original='' PIN=0.0.9 NEWEST=0.0.10 TESTS=success
mkdir update bin
export PATH="$PWD/bin:$PATH"
cat > bin/gh <<'MOCK'
#!/usr/bin/env bash
set -eu
cd "$RUNNER_TEMP"
case "$*" in
    "api repos/anomalyco/blood/releases/latest "*) echo "v$NEWEST" ;;
    "api --paginate "*"state=all&head=owner:blood-$NEWEST "*) jq -r "${!#}" matching.json ;;
    "api --paginate "*"state=open "*) jq -r "${!#}" open.json ;;
    "api repos/owner/test/actions/workflows/ci.yml/runs?event=workflow_dispatch&branch=blood-$NEWEST&head_sha=$original&per_page=1 "*) echo "${RUNS:-0}" ;;
    "pr create "*) echo create >> events; echo "$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/pull/10"; exit "${CREATE_RC:-0}" ;;
    "workflow run ci.yml --repo owner/test --ref blood-$NEWEST") echo dispatch >> events; exit "${DISPATCH_RC:-0}" ;;
    "pr close "*) echo "close $3" >> events ;;
    *) echo "Unexpected gh command: $*" >&2; exit 2 ;;
esac
MOCK
chmod +x bin/gh

git init -q -b main seed
cd seed
echo '    toolchain: "0.0.9"' > package.blood
git add package.blood
git -c user.name=Test -c user.email=test@example.invalid commit -qm initial
echo '    toolchain: "0.0.10"' > package.blood
git diff > ../update/changes.patch
git clone -q --bare . ../remote.git
cd ..
git clone -q remote.git first
git clone -q remote.git second
branch="blood-$NEWEST"
remote_head() { git --git-dir=remote.git rev-parse "$branch"; }

# Even a branch that could be fast-forwarded belongs to its creator.
git clone -q --bare remote.git existing.git
git --git-dir=existing.git branch "$branch" main
git clone -q existing.git collision
if (cd collision && bash "$script" propose) >collision.log 2>&1; then fail "accepted a branch collision"; fi
[[ "$(git --git-dir=existing.git rev-parse main)" == "$(git --git-dir=existing.git rev-parse "$branch")" ]] || fail "overwrote existing branch"
[[ ! -f events ]] || fail "opened a PR for a different branch"

# Retry PR creation after a failed attempt, without replacing the original commit.
if (cd first && CREATE_RC=1 GIT_COMMITTER_DATE=2026-01-01T00:00:00Z bash "$script" propose) >first.log 2>&1; then fail "ignored PR failure"; fi
original=$(remote_head)
if (cd second && DISPATCH_RC=1 bash "$script" propose) >second.log 2>&1; then fail "ignored dispatch failure"; fi
[[ "$(remote_head)" == "$original" && "$(head -n 1 body.md)" == "<!-- blood-update $original -->" ]] || fail "lost the original commit"
[[ "$(cat events)" == $'create\ncreate\ndispatch' ]] || fail "unexpected PR retry sequence"

# Only an untouched, older update from the bot in this repository may close.
jq -n --arg sha "$original" --rawfile body body.md '
    def pr($n): {number:$n, state:"open", user:{login:"github-actions[bot]"}, body:$body,
        base:{repo:{full_name:"owner/test"}}, head:{repo:{full_name:"owner/test"},ref:"blood-0.0.\($n)",sha:$sha}};
    [pr(9), pr(10), pr(11), (pr(8) | .user.login="maintainer"), (pr(7) | .head.sha="amended"),
     (pr(6) | .head.repo.full_name="fork/test"), (pr(5) | .body="unrelated")]
' > open.json
cd first
git switch -q main
jq '[.[1] | .state="closed"]' ../open.json > ../matching.json
bash "$script" versions
[[ ! -s "$GITHUB_OUTPUT" ]] || fail "reopened a closed update"
jq '[.[1]]' ../open.json > ../matching.json
bash "$script" versions
[[ "$(cat "$GITHUB_OUTPUT")" == "retry=$NEWEST" ]] || fail "missed a failed dispatch"
: > ../events
RUNS=1 bash "$script" retry
[[ ! -s ../events ]] || fail "dispatched twice"
bash "$script" retry
[[ "$(cat ../events)" == $'dispatch\nclose 9' ]] || fail "wrong dispatch or PR closure"
: > "$GITHUB_OUTPUT"
RUNS=1 bash "$script" versions
[[ ! -s "$GITHUB_OUTPUT" ]] || fail "scheduled another retry after CI ran"

# The change itself ends with the pages that are written from the guides.
cat > ../bin/blood <<'MOCK'
#!/usr/bin/env bash
if [[ "$*" == "run -- reference" ]]; then cp ../../guide.md ../../written.txt; fi
MOCK
chmod +x ../bin/blood
mkdir -p tools/api
echo 'Package { name: "api" }' > tools/api/package.blood
echo "Not 0.0.9.1, but Blood 0.0.9." | tee guide.md > written.txt
git add .
git -c user.name=Test -c user.email=test@example.invalid commit -qm pages
PROJECTS=. MENTIONS=guide.md bash "$script" change > ../change.log 2>&1 || fail "the change failed: $(cat ../change.log)"
[[ "$(cat guide.md)" == "Not 0.0.9.1, but Blood $NEWEST." ]] || fail "changed the wrong versions"
grep -Fq "+$(cat guide.md)" ../update/changes.patch && cmp -s guide.md written.txt || fail "left written pages behind"

# An update of nothing but Blood gets a new version, and its pull request says so.
git init -q -b main ../package
cd ../package
mkdir -p kit docs tools/api
lock() {
    printf 'url: "https://github.com/anomalyco/blood.git"\nversion: "0.1.0"\nref: "refs/tags/v%s"\ncommit: "%s"\nhash: "blake3:%s"\n' "$@"
    printf 'url: "https://github.com/owner/other"\nversion: "0.1.9"\nref: "refs/tags/v0.1.9"\ncommit: "%s"\nhash: "blake3:0"\n' "$other"
}
other=aa
printf 'Package {\n    version: "0.1.9"\n    toolchain: "0.0.9"\n}\n' | tee package.blood > kit/package.blood
echo 'Package { name: "api" }' > tools/api/package.blood
printf 'Blood 0.0.9\nurl: "https://github.com/owner/test", tag: "v0.1.9"\ngithub:owner/test@v0.1.9\nowner/other@v0.1.9\nNew in 0.1.9.\n' > guide.md
cp guide.md written.txt
printf 'version: 0.1.9\nremote_theme: some/theme@v0.1.9\n' > docs/_config.yml
echo 'priv const VERSION: str = "0.1.9"' > lib.blood
lock 0.0.9 a1 b1 > package.lock
printf '# Changelog\n\nAbout versions.\n\n## 0.1.9\n\nFor Blood 0.0.9.\n' > CHANGELOG.md
git add .
git -c user.name=Test -c user.email=test@example.invalid commit -qm initial
git clone -q --bare . ../package.git
git remote add origin ../package.git
update() {
    git checkout -q .
    perl -pi -e 's/0\.0\.9/0.0.10/' package.blood kit/package.blood guide.md written.txt
    lock 0.0.10 a2 b2 > package.lock
}
by_hand() {
    git diff > ../update/changes.patch
    cp ../update/changes.patch ../before.patch
    bash "$script" release
    cmp -s ../update/changes.patch ../before.patch && git diff | cmp -s - ../before.patch || fail "released $1"
}
update
echo '// Rewritten' >> lib.blood
by_hand "changed code"
update
echo '// Rewritten' >> package.blood
by_hand "a rewritten manifest"
update
other=bb lock 0.0.10 a2 b2 > package.lock
by_hand "another dependency"
update
perl -pi -e 's/0\.1\.9/0.2.0/' kit/package.blood
by_hand "two versions"
update
bash "$script" release
git checkout -q .
(bash "$script" propose) > ../package.log 2>&1 || fail "couldn't propose a release: $(cat ../package.log)"
for file in package.blood kit/package.blood; do
    [[ "$(cat $file)" == $'Package {\n    version: "0.1.10"\n    toolchain: "0.0.10"\n}' ]] || fail "wrong version in $file"
done
[[ "$(cat guide.md)" == $'Blood 0.0.10\nurl: "https://github.com/owner/test", tag: "v0.1.10"\ngithub:owner/test@v0.1.10\nowner/other@v0.1.9\nNew in 0.1.9.' ]] || fail "wrong version in the guide"
cmp -s guide.md written.txt || fail "left written pages behind in a release"
[[ "$(cat docs/_config.yml)" == $'version: 0.1.10\nremote_theme: some/theme@v0.1.9' ]] || fail "wrong version of the website"
[[ "$(cat lib.blood)" == 'priv const VERSION: str = "0.1.10"' ]] || fail "wrong version in the code"
cmp -s package.lock <(lock 0.0.10 a2 b2) || fail "changed the lock"
[[ "$(cat CHANGELOG.md)" == $'# Changelog\n\nAbout versions.\n\n## 0.1.10\n\nFor Blood 0.0.10. Nothing in the library changed.\n\n## 0.1.9\n\nFor Blood 0.0.9.' ]] || fail "wrong changelog"
grep -Fq 'Merging this releases 0.1.10' ../body.md || fail "the pull request doesn't mention the release"
echo "Blood updater tests passed."
