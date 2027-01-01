#!/usr/bin/env python3
"""Keep the MongoDB specifications checkout and its recorded revision in step.

``specs/config.json`` is the only record of the pinned revision. ``specs/upstream`` is an
ordinary clone that this script manages and git ignores, so there is no second copy of the
SHA to drift from the first.

    sync_specs.py --ensure        clone or move specs/upstream to the recorded revision
    sync_specs.py                 move to the tip of the configured branch and record it
    sync_specs.py --sha <rev>     pin to one revision instead
    sync_specs.py --dry-run       report what a bump would contain; write nothing
    sync_specs.py --check         verify the checkout matches the config and is clean
    sync_specs.py --print-sha     print the recorded SHA alone
"""

from __future__ import annotations

import argparse
import datetime
import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
CONFIG = ROOT / "specs" / "config.json"
CHECKOUT = ROOT / "specs" / "upstream"


def run(args: list[str], cwd: pathlib.Path = ROOT) -> str:
    """Run a command and return its stdout, or exit with its stderr."""
    done = subprocess.run(args, cwd=cwd, capture_output=True, text=True)
    if done.returncode != 0:
        sys.exit(f"{' '.join(args)} failed:\n{done.stderr.strip()}")
    return done.stdout.strip()


def load_config() -> dict:
    if not CONFIG.exists():
        sys.exit(f"{CONFIG} is missing")
    with CONFIG.open() as f:
        return json.load(f)


def save_config(config: dict) -> None:
    """Rewrite the config, keeping the two-space style the file is authored in."""
    with CONFIG.open("w") as f:
        json.dump(config, f, indent=2)
        f.write("\n")


def checkout_head() -> str | None:
    """The revision specs/upstream sits at, or None when it's missing or its first fetch failed."""
    if not (CHECKOUT / ".git").exists():
        return None
    found = subprocess.run(["git", "rev-parse", "-q", "--verify", "HEAD"], cwd=CHECKOUT, capture_output=True, text=True)
    return found.stdout.strip() if found.returncode == 0 else None


def checkout_sha() -> str:
    """The revision specs/upstream sits at, or exit when there is none."""
    head = checkout_head()
    if head is None:
        sys.exit("specs/upstream is missing or incomplete; run: python3 .github/scripts/sync_specs.py --ensure")
    return head


def spec_suite(path: str) -> str:
    """The top-level specification folder a changed path belongs to."""
    parts = path.split("/")
    return parts[1] if len(parts) > 2 and parts[0] == "source" else "(other)"


def churn(current: str, target: str) -> tuple[dict, list[str]]:
    """Fixture and prose changes between two revisions by specification, and the new fixtures."""
    raw = run(["git", "diff", "--name-status", f"{current}..{target}", "--", "source/"], cwd=CHECKOUT)
    by_suite: dict[str, dict[str, int]] = {}
    added_fixtures: list[str] = []
    for line in raw.splitlines():
        if not line.strip():
            continue
        fields = line.split("\t")
        status, path = fields[0][0], fields[-1]
        suite = spec_suite(path)
        kind = "json" if path.endswith(".json") else "prose" if path.endswith(".md") else "other"
        counts = by_suite.setdefault(suite, {})
        counts[f"{kind}:{status}"] = counts.get(f"{kind}:{status}", 0) + 1
        # A renamed fixture is new under its new name.
        if kind == "json" and status in "AR":
            added_fixtures.append(path)
    return by_suite, added_fixtures


def suites_run(config: dict, runner: str | None = None) -> list[dict]:
    """The suites that `runner` covers, or that any runner does."""
    return [s for s in config.get("suites", []) if (runner in s["runners"] if runner else s["runners"])]


def fixtures_of(suites: list[dict], paths: list[str]) -> list[str]:
    """The paths inside one of these suites' folders, which can be several levels deep."""
    folders = tuple(f"source/{s['path']}/" for s in suites)
    return [p for p in paths if p.startswith(folders)]


def matching(name: str, paths: list[str]) -> list[str]:
    """The fixtures a rule's `file` names. It can be only part of a name, as the test runner allows."""
    names = [(p, p.rsplit("/", 1)[-1]) for p in paths]
    return [p for p, base in names if base == name] or [p for p, base in names if name in base]


def stale_rules(config: dict, before: list[str], after: list[str]) -> list[str]:
    """Disables and known differences that name a fixture of `before` and none of `after`."""
    out = []
    for section in ("disabled", "known_differences"):
        for rule in config.get(section, []):
            name = rule.get("file")
            if not name:
                continue
            # Only the unified runner reads these rules, and a rule can be for one suite.
            suites = [s for s in suites_run(config, "unified") if rule.get("suite") in (None, s["id"])]
            had = matching(name, fixtures_of(suites, before))
            # A whole name that is gone must not count as part of another fixture's name.
            whole = any(p.endswith("/" + name) for p in had)
            left = [p for p in matching(name, fixtures_of(suites, after)) if not whole or p.endswith("/" + name)]
            if had and not left:
                out.append(f"{section}: {name}" + (f" / {rule['case']}" if rule.get("case") else ""))
    return out


def fixtures_at(revision: str) -> list[str]:
    """Every JSON fixture in a revision of the specifications."""
    listed = run(["git", "ls-tree", "-r", "--name-only", revision, "--", "source/"], cwd=CHECKOUT)
    return [p for p in listed.splitlines() if p.endswith(".json")]


def report_churn(config: dict, current: str, target: str) -> None:
    by_suite, added = churn(current, target)
    if not by_suite:
        print("No changes under source/.")
        return

    print(f"\nFixture and prose changes by specification ({len(by_suite)} affected):")
    width = max(len(s) for s in by_suite)
    for suite in sorted(by_suite):
        counts = by_suite[suite]
        parts = []
        for kind, label in (("json", "fixtures"), ("prose", "prose")):
            a, d, m, r = (counts.get(f"{kind}:{s}", 0) for s in "ADMR")
            if a or d or m or r:
                text = f"{label} +{a} -{d} ~{m}"
                parts.append(f"{text} ({r} renamed)" if r else text)
        print(f"  {suite.ljust(width)}  {', '.join(parts)}")

    # What the bump would mean for the rules this repository declares.
    stale = stale_rules(config, fixtures_at(current), fixtures_at(target))
    if stale:
        print("\nConfig rules whose fixture disappears upstream (delete these):")
        for rule in stale:
            print(f"  {rule}")

    # Any suite with a runner executes its fixtures, whether unified or legacy.
    landing = sorted(fixtures_of(suites_run(config), added))
    if landing:
        print(f"\nNew fixtures in suites we run ({len(landing)}); these will execute after the bump:")
        for path in landing[:40]:
            print(f"  {path}")
        if len(landing) > 40:
            print(f"  and {len(landing) - 40} more")


def describe_range(current: str, target: str) -> None:
    print(f"current: {current}")
    print(f"target:  {target}")
    if current == target:
        return
    count = run(["git", "rev-list", "--count", f"{current}..{target}"], cwd=CHECKOUT)
    dates = run(["git", "log", "--format=%cs", f"{current}..{target}"], cwd=CHECKOUT).splitlines()
    span = f" ({dates[-1]} to {dates[0]})" if dates else ""
    print(f"{count} upstream commits{span}")


def cmd_check(config: dict) -> int:
    declared = config["specifications"]["sha"]
    actual = checkout_sha()
    if declared != actual:
        print(f"specs/config.json declares {declared}", file=sys.stderr)
        print(f"specs/upstream is at      {actual}", file=sys.stderr)
        print("Run sync_specs.py --ensure to move the checkout, or --sha <rev> to repin.", file=sys.stderr)
        return 1
    dirty = run(["git", "status", "--porcelain"], cwd=CHECKOUT)
    if dirty:
        print(f"specs/upstream has local modifications:\n{dirty}", file=sys.stderr)
        return 1
    print(f"specs/upstream matches specs/config.json at {declared}")
    return 0


def cmd_ensure(config: dict) -> int:
    """Make specs/upstream be exactly the revision specs/config.json records."""
    declared = config["specifications"]["sha"]
    head = checkout_head()
    if head is None:
        # Each step can run again, so a first fetch that failed is picked up here.
        CHECKOUT.mkdir(parents=True, exist_ok=True)
        print(f"Cloning {config['specifications']['repository']} into specs/upstream.")
        run(["git", "init", "-q", "."], cwd=CHECKOUT)
        run(["git", "config", "remote.origin.url", config["specifications"]["repository"]], cwd=CHECKOUT)
        run(["git", "config", "remote.origin.fetch", "+refs/heads/*:refs/remotes/origin/*"], cwd=CHECKOUT)
    elif head == declared:
        print(f"specs/upstream is already at {declared}")
        return 0
    # The revision may predate what a previous fetch brought in, so ask for it by name.
    run(["git", "fetch", "-q", "origin", declared], cwd=CHECKOUT)
    run(["git", "checkout", "-q", "--detach", declared], cwd=CHECKOUT)
    print(f"specs/upstream is at {declared}")
    return 0


def resolve_target(config: dict, sha: str | None) -> str:
    """The revision to move to: an explicit one, or the tip of the configured branch."""
    if sha:
        # The checkout only holds what the pinned revision reaches, so a newer one needs fetching.
        found = subprocess.run(["git", "rev-parse", "-q", "--verify", f"{sha}^{{commit}}"],
                               cwd=CHECKOUT, capture_output=True, text=True)
        if found.returncode != 0:
            print(f"Fetching {sha} from upstream.")
            run(["git", "fetch", "-q", "origin", sha], cwd=CHECKOUT)
        return run(["git", "rev-parse", f"{sha}^{{commit}}"], cwd=CHECKOUT)
    branch = config["specifications"].get("branch", "master")
    print(f"Fetching {branch} from upstream.")
    run(["git", "fetch", "origin", branch], cwd=CHECKOUT)
    return run(["git", "rev-parse", "FETCH_HEAD"], cwd=CHECKOUT)


def cmd_dry_run(config: dict, sha: str | None) -> int:
    current, target = checkout_sha(), resolve_target(config, sha)
    describe_range(current, target)
    if current == target:
        if config["specifications"]["sha"] == target:
            print("Already at target; nothing to adopt.")
        else:
            print(f"specs/upstream is already there, but specs/config.json declares {config['specifications']['sha']}.")
        return 0
    report_churn(config, current, target)
    print("\nDry run: specs/config.json and specs/upstream are unchanged.")
    return 0


def cmd_sync(config: dict, sha: str | None) -> int:
    current, target = checkout_sha(), resolve_target(config, sha)
    describe_range(current, target)
    if current == target == config["specifications"]["sha"]:
        print("Already at target; nothing to do.")
        return 0
    if current != target:
        report_churn(config, current, target)
        run(["git", "checkout", "--detach", target], cwd=CHECKOUT)
    config["specifications"]["sha"] = target
    config["specifications"]["committed"] = run(["git", "log", "-1", "--format=%cs", target], cwd=CHECKOUT)
    config["specifications"]["synced"] = datetime.date.today().isoformat()
    save_config(config)
    print(f"\nMoved specs/upstream to {target} and recorded it in specs/config.json.")
    print("Review the change, then run: git add specs/config.json && git commit")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--sha", help="pin to this revision instead of the branch tip")
    parser.add_argument("--dry-run", action="store_true", help="report what a bump would contain; write nothing")
    parser.add_argument("--check", action="store_true", help="verify the checkout matches the config and is clean")
    parser.add_argument("--ensure", action="store_true", help="clone or move specs/upstream to the recorded revision")
    parser.add_argument("--print-sha", action="store_true", help="print the recorded revision alone")
    args = parser.parse_args()

    config = load_config()
    if args.print_sha:
        print(config["specifications"]["sha"])
        return 0
    if args.ensure:
        return cmd_ensure(config)
    if args.check:
        return cmd_check(config)
    if args.dry_run:
        return cmd_dry_run(config, args.sha)
    return cmd_sync(config, args.sha)


if __name__ == "__main__":
    sys.exit(main())
