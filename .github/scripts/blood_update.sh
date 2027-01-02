#!/usr/bin/env bash
# Moves this repository to the newest Blood, step by step:
#   versions  Sets pin and newest for a new update, or retry for a pull request still missing its CI run.
#   change    Changes the files, with PIN and NEWEST from the first step, and writes the changes to a patch.
#   check     Runs `blood check` everywhere.
#   release   Adds a new version to the patch, if nothing but Blood has changed. Runs after `check` worked.
#   propose   Opens a pull request with that patch, and starts the tests on it. TESTS says whether `check` worked:
#             success or failure. It runs in a job of its own, which never runs Blood or the code of a package.
#   retry     Rechecks an open update and starts CI if its dispatch was missed.
# PROJECTS are the folders with a package.lock or a `toolchain`, and MENTIONS the other files that name the version.
set -euo pipefail

manifest=package.blood
if [[ -f workspace.blood ]]; then manifest=workspace.blood; fi
number='[0-9]+\.[0-9]+\.[0-9]+'
results="${RUNNER_TEMP:-/tmp}/update" # What the first job hands to the second.
notes="$results/rewrite.txt"
errors="$results/check.txt"
patch="$results/changes.patch"
export NO_COLOR=1

# A maintainer can change a branch even when it still has only one commit. Record the original commit in the
# pull request and only manage it while that commit is still the head. Keep other matches for duplicate detection.
pulls() {
    gh api --paginate "repos/$GITHUB_REPOSITORY/pulls?base=main&per_page=100&$1" --jq '
        .[] | select(.head.repo.full_name == .base.repo.full_name)
        | .head.sha as $sha
        | [.number, .head.ref,
           (if .state == "open" and .user.login == "github-actions[bot]" and
               ((.body // "") | startswith("<!-- blood-update \($sha) -->"))
            then $sha else "-" end)] | @tsv'
}

lookup() {
    local branch=$1 matches ref sha runs
    seen=
    missing_ci=false
    matches=$(pulls "state=all&head=${GITHUB_REPOSITORY%/*}:$branch")
    if [[ -z "$matches" ]]; then return; fi
    read -r seen ref sha <<< "$matches"
    if [[ "$ref" != "$branch" || "$sha" == - ]]; then return; fi
    runs=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/ci.yml/runs?event=workflow_dispatch&branch=$branch&head_sha=$sha&per_page=1" --jq .total_count)
    if [[ "$runs" == 0 ]]; then missing_ci=true; fi
}

versions() {
    pin=$(sed -nE "s/^ *toolchain: \"($number)\".*/\1/p" "$manifest")
    newest=$(gh api repos/anomalyco/blood/releases/latest --jq .tag_name)
    newest=${newest#v}
    for one in "$pin" "$newest"; do
        if [[ ! "$one" =~ ^$number$ ]]; then
            echo "::error::Can't read the versions: this repository '$pin', newest '$newest'."
            exit 1
        fi
    done
    echo "This repository asks for Blood $pin. The newest is $newest."
    if [[ "$(printf '%s\n' "$pin" "$newest" | sort -V | tail -n 1)" == "$pin" ]]; then exit 0; fi
    # Don't reopen a closed pull request or repeat a dispatch that already ran, even if the tests failed.
    lookup "blood-$newest"
    if [[ -n "$seen" ]]; then
        echo "Pull request $seen is about this already."
        if [[ "$missing_ci" == true ]]; then printf 'retry=%s\n' "$newest" >> "$GITHUB_OUTPUT"; fi
        exit 0
    fi
    printf 'pin=%s\nnewest=%s\n' "$pin" "$newest" >> "$GITHUB_OUTPUT"
}

# Writes the pages that are made from the code and the guides, such as docs/llms-full.txt. They name the versions, too.
pages() {
    if [[ -f .github/scripts/api_docs.py ]]; then python3 .github/scripts/api_docs.py; fi
    if [[ -f tools/api/package.blood ]]; then (cd tools/api && blood run -- reference); fi
}

change() {
    export PIN NEWEST BLOOD_TOOLCHAIN=local # Otherwise Blood looks for the old version.
    mkdir -p "$results"
    : > "$notes"
    for project in $PROJECTS; do
        (
            cd "$project"
            # What these can't change is for a person, and the pull request says so. A new Blood can refuse to read
            # the manifest of an older one, for example.
            blood pkg update 2>&1 | tee -a "$notes" || true
            blood rewrite --to "$NEWEST" --from "$PIN" --apply --allow-dirty 2>&1 | tee -a "$notes" || true
        )
    done
    for file in $MENTIONS $(git ls-files '*package.blood' workspace.blood); do
        perl -pi -e 's/(?<![\d.])\Q$ENV{PIN}\E(?![\d.]*\d)/$ENV{NEWEST}/g' "$file"
    done
    for project in $PROJECTS; do
        # It fixes only some of what it finds, and nothing in code that doesn't compile. The tests show the rest.
        (cd "$project" && blood lint --fix) || true
    done
    pages || true
    git diff --stat
    git diff --binary --no-renames > "$patch"
}

# A file from stdin without what every new Blood changes: its number, and the commit and hash of its own packages.
without_blood() {
    perl -0pe 's/(?<![\d.])(?:\Q$ENV{PIN}\E|\Q$ENV{NEWEST}\E)(?![\d.]*\d)/BLOOD/g;
        s{(url: "https://github\.com/anomalyco/blood\.git"\s+version: "[^"]*"\s+ref: "refs/tags/vBLOOD"\s+commit: )"\w+"(\s+hash: )"[\w:]+"}{$1$2}g'
}

# The newest version in a changelog from stdin.
newest_version() { sed -nE "s/^## ($number)[ \t]*$/\1/p" | head -n 1; }

release() {
    local version next file
    export PIN NEWEST BLOOD_TOOLCHAIN=local
    # All packages of a repository have the same one.
    version=$(git ls-files -z '*package.blood' | xargs -0 sed -nE 's/^ *version: "([^"]+)".*/\1/p' | sort -u)
    if [[ ! "$version" =~ ^$number$ || "$(newest_version < CHANGELOG.md)" != "$version" ]]; then
        echo "The packages and CHANGELOG.md don't agree on one version. The release is for a person."
        return
    fi
    while read -r file; do
        if [[ ! -f "$file" ]] || ! cmp -s <(git show "HEAD:$file" | without_blood) <(without_blood < "$file"); then
            echo "More than the number of Blood has changed in $file. The release is for a person."
            return
        fi
    done < <(git diff --name-only --no-renames)
    next="${version%.*}.$((${version##*.} + 1))"
    export VERSION="$version" NEXT="$next"
    git ls-files -z '*package.blood' | xargs -0 perl -pi -e 's/^( *version: ")\Q$ENV{VERSION}\E"/$1$ENV{NEXT}"/'
    # Where it is a tag of this repository, a constant in the code or a setting of the website. Not in a sentence, which
    # can be about that version only.
    while IFS= read -r -d '' file; do
        perl -pi -e '
            s/(?<=[\@"\/]v)\Q$ENV{VERSION}\E(?![\d.]*\d)/$ENV{NEXT}/g if m{\Q$ENV{GITHUB_REPOSITORY}\E(?![\w-])};
            s/^((?:\w+ )*const VERSION: str = ")\Q$ENV{VERSION}\E"/$1$ENV{NEXT}"/;
            s/^version: \Q$ENV{VERSION}\E$/version: $ENV{NEXT}/ if $ARGV =~ /_config\.yml$/' "$file"
    done < <(git grep -lzIF "$version" -- ':!.github' ':!CHANGELOG.md')
    perl -0pi -e 's/^(?=## )/## $ENV{NEXT}\n\nFor Blood $ENV{NEWEST}. Nothing in the library changed.\n\n/m' CHANGELOG.md
    pages
    echo "Added version $next."
    git diff --binary --no-renames > "$patch"
}

check() {
    : > "$errors"
    result=0
    for project in $PROJECTS; do
        (cd "$project" && blood check) 2>&1 | tee -a "$errors" || result=1
    done
    return "$result"
}

# The start of a file, as code.
quote() { printf '\n``````text\n%s\n``````\n' "$(head -c 20000 "$1")"; }

propose() {
    branch="blood-$NEWEST"
    title="Update Blood to $NEWEST"
    body="${RUNNER_TEMP:-/tmp}/body.md"
    git apply --index "$patch"
    # An update never does that, so something else has written the patch.
    if ! git diff --cached --quiet -- .github; then
        echo "::error::The patch changes files in .github."
        exit 1
    fi
    released=
    if ! git diff --cached --quiet -- CHANGELOG.md; then released=$(newest_version < CHANGELOG.md); fi
    git config user.name "github-actions[bot]"
    git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
    git switch -qc "$branch"
    git commit -qm "$title"
    head=$(git rev-parse HEAD)
    # An empty lease requires the branch to be absent, even if somebody creates it during this run.
    if ! git push -q --force-with-lease="refs/heads/$branch:" origin "$branch"; then
        # If creating the PR failed last time, reuse the identical bot update without writing to the branch.
        git fetch -q --no-tags origin "refs/heads/$branch"
        format='%T %P %ae %ce %B'
        if [[ "$(git log -1 --format="$format" FETCH_HEAD)" != "$(git log -1 --format="$format" HEAD)" ]]; then
            echo "::error::Branch $branch already exists with different work. Leaving it alone."
            exit 1
        fi
        head=$(git rev-parse FETCH_HEAD)
    fi
    {
        echo "<!-- blood-update $head -->"
        echo "[Blood $NEWEST](https://github.com/anomalyco/blood/releases/tag/v$NEWEST) is out. This repository asks for $PIN."
        echo
        if [[ "$TESTS" == success ]]; then
            echo '`blood check` accepts the code. The tests run on this pull request: see the checks below.'
        else
            printf '> [!CAUTION]\n> `blood check` refuses the code. Fix that on this branch before merging.\n'
            quote "$errors"
        fi
        if [[ -s "$notes" ]]; then
            printf '\n<details><summary>What <code>blood pkg update</code> and <code>blood rewrite</code> say</summary>\n'
            quote "$notes"
            printf '\n</details>\n'
        fi
        if [[ -n "$released" ]]; then
            printf '\nMerging this releases %s, once the tests pass on main. Read the release notes of Blood first, and add to `CHANGELOG.md` what users should know.\n' "$released"
        else
            printf '\nBefore a release, read the release notes, change the version and add it to `CHANGELOG.md`.\n'
        fi
    } > "$body"
    if ! url=$(gh pr create --repo "$GITHUB_REPOSITORY" --base main --head "$branch" --title "$title" --body-file "$body"); then
        echo "::error::Can't open the pull request for the branch $branch. Is \"Allow GitHub Actions to create and approve pull requests\" on, under Settings, Actions, General?"
        exit 1
    fi
    echo "$url"
    dispatch "$branch" "$url"
}

retry() {
    branch="blood-$NEWEST"
    lookup "$branch"
    if [[ "$missing_ci" == true ]]; then
        dispatch "$branch" "$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/pull/$seen"
    fi
}

dispatch() {
    local branch=$1 url=$2 candidates one ref sha version
    gh workflow run ci.yml --repo "$GITHUB_REPOSITORY" --ref "$branch"
    candidates=$(pulls "state=open")
    while read -r one ref sha; do
        if [[ "$sha" == - || ! "$ref" =~ ^blood-($number)$ ]]; then continue; fi
        version=${ref#blood-}
        if [[ "$version" != "$NEWEST" && "$(printf '%s\n' "$version" "$NEWEST" | sort -V | head -n 1)" == "$version" ]]; then
            gh pr close "$one" --repo "$GITHUB_REPOSITORY" --comment "Replaced by $url."
        fi
    done <<< "$candidates"
}

case "${1:-}" in
    versions | change | check | release | propose | retry) "$1" ;;
    *) echo "usage: $0 versions|change|check|release|propose|retry" >&2; exit 2 ;;
esac
