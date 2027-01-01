#!/usr/bin/env bash
# Moves this repository to the newest Blood, step by step:
#   versions  Finds out whether there is a newer one than `toolchain`. If so, `pin` and `newest` go to $GITHUB_OUTPUT.
#   change    Changes the files, with PIN and NEWEST from the first step, and writes the changes to a patch.
#   check     Runs `blood check` everywhere.
#   propose   Opens a pull request with that patch, and starts the tests on it. TESTS says whether `check` worked:
#             success or failure. It runs in a job of its own, which never runs Blood or the code of a package.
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
    # Whoever closes one doesn't want to see it again. A fork can have a branch with this name, too.
    seen=$(gh pr list --repo "$GITHUB_REPOSITORY" --head "blood-$newest" --state all --json number,isCrossRepository \
        --jq '[.[] | select(.isCrossRepository | not)][0].number // empty')
    if [[ -n "$seen" ]]; then
        echo "Pull request $seen is about this already."
        exit 0
    fi
    printf 'pin=%s\nnewest=%s\n' "$pin" "$newest" >> "$GITHUB_OUTPUT"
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
        perl -pi -e 's/(?<![\d.])\Q$ENV{PIN}\E(?!\d)/$ENV{NEWEST}/g' "$file"
    done
    for project in $PROJECTS; do
        # It fixes only some of what it finds, and nothing in code that doesn't compile. The tests show the rest.
        (cd "$project" && blood lint --fix) || true
    done
    if [[ -f .github/scripts/api_docs.py ]]; then python3 .github/scripts/api_docs.py || true; fi
    git diff --stat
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
    {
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
        printf '\nBefore a release, read the release notes, change the version and add it to `CHANGELOG.md`.\n'
    } > "$body"
    git config user.name "github-actions[bot]"
    git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
    git switch -qc "$branch"
    git commit -qm "$title"
    # Without a pull request, the branch can only be from a run that failed.
    git push -q --force origin "$branch"
    if ! url=$(gh pr create --repo "$GITHUB_REPOSITORY" --base main --head "$branch" --title "$title" --body-file "$body"); then
        echo "::error::Can't open the pull request for the branch $branch. Is \"Allow GitHub Actions to create and approve pull requests\" on, under Settings, Actions, General?"
        exit 1
    fi
    echo "$url"
    gh workflow run ci.yml --repo "$GITHUB_REPOSITORY" --ref "$branch"
    # Closes the older updates that this workflow has opened, unless somebody has added commits to one.
    older=$(gh pr list --repo "$GITHUB_REPOSITORY" --base main --state open --limit 100 \
        --json number,author,headRefName,isCrossRepository,commits --jq '
            def version: ltrimstr("blood-") | split(".") | map(tonumber);
            .[] | select((.isCrossRepository | not) and .author.is_bot and .author.login == "app/github-actions"
                and (.headRefName | test("^blood-[0-9]+[.][0-9]+[.][0-9]+$")) and (.commits | length) == 1)
            | select((.headRefName | version) < (env.NEWEST | version)) | .number')
    for one in $older; do gh pr close "$one" --repo "$GITHUB_REPOSITORY" --comment "Replaced by $url."; done
}

case "${1:-}" in
    versions | change | check | propose) "$1" ;;
    *) echo "usage: $0 versions|change|check|propose" >&2; exit 2 ;;
esac
