#!/usr/bin/env python3
"""Print the specification compatibility table as markdown.

Reads what each suite is from ``specs/config.json`` and what it scored from the ledgers a
test run wrote under ``MONGO_SPEC_LEDGER``. Writes nothing, so redirect it or paste the output
where you want it.

    MONGO_SPEC_LEDGER=specs/results bash .github/scripts/integration.sh shared
    MONGO_TEST_DNS=1 MONGO_SPEC_LEDGER=specs/results blood test -k official
    python3 .github/scripts/spec_table.py
"""

from __future__ import annotations

import argparse
import collections
import glob
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
CONFIG = ROOT / "specs" / "config.json"
LEDGERS = ROOT / "specs" / "results"

# The order layers appear in, and the marker each status renders as.
LAYERS = ["Communication", "Connectivity", "Authentication", "Availability",
          "Resilience", "Programmability", "Observability", "Testability"]
COMPLETE, PARTIAL, MISSING, NEVER = "🟢", "🟡", "🔴", "⚪"


def load_ledgers(directory: pathlib.Path) -> dict[str, list[dict]]:
    """Every ledger entry, grouped by the suite it names."""
    by_suite: dict[str, list[dict]] = collections.defaultdict(list)
    for path in sorted(glob.glob(str(directory / "*.json"))):
        with open(path) as f:
            entry = json.load(f)
        if "suite" in entry:
            by_suite[entry["suite"]].append(entry)
    return by_suite


class Counts:
    """One suite's tests, counted.

    `passed`, `failed` and `skipped` cover everything the driver was asked to do, and add up
    to `total`. The other two fields explain those three rather than adding to them.
    `by_design` is the part of `failed` that comes from a deliberate deviation rather than a
    defect. `elsewhere` counts fixtures gated to another server version by `runOnRequirements`,
    which the driver was never asked to pass, so they sit outside all three.
    """

    def __init__(self) -> None:
        self.passed = self.failed = self.skipped = self.by_design = self.elsewhere = 0

    def add(self, entry: dict) -> None:
        if entry.get("runner") == "unified":
            by_design = sum(entry.get("differences", {}).values())
            self.passed += entry["passed"]
            self.failed += entry["failed"] + by_design
            self.by_design += by_design
            # A test needing an unsupported operation, and one turned off in the config, are
            # both specification behaviour this driver doesn't cover.
            self.skipped += sum(entry.get("skipped", {}).values()) + sum(entry.get("disabled", {}).values())
            self.elsewhere += entry.get("elsewhere", 0)
        else:
            self.passed += entry.get("cases", 0) - entry.get("unsupported", 0) - entry.get("failed", 0)
            self.failed += entry.get("failed", 0)
            self.skipped += entry.get("unsupported", 0)

    def merge(self, other: "Counts") -> None:
        for field in ("passed", "failed", "skipped", "by_design", "elsewhere"):
            setattr(self, field, getattr(self, field) + getattr(other, field))

    @property
    def total(self) -> int:
        return self.passed + self.failed + self.skipped

    @property
    def ran(self) -> int:
        """Tests the driver actually attempted."""
        return self.passed + self.failed

    @property
    def coverage(self) -> float | None:
        """How much of the specification the driver covers."""
        return 100.0 * self.passed / self.total if self.total else None

    @property
    def conformance(self) -> float | None:
        """Of what it attempts, how much it gets right."""
        return 100.0 * self.passed / self.ran if self.ran else None


def counts_of(entries: list[dict]) -> Counts:
    c = Counts()
    for e in entries:
        c.add(e)
    return c


def pct(value: float | None) -> str:
    return "—" if value is None else f"{value:.1f}%"


def render_row(layer: str, suite: dict, entries: list[dict]) -> tuple[str, Counts | None]:
    """One table row, and the counts it contributes to the totals."""
    title = suite["title"]
    if suite["status"] == "wont-implement":
        return f"| {layer} | {title} | {NEVER} | | | | | | |", None
    counts = counts_of(entries)
    if not entries or counts.total == 0:
        return f"| {layer} | {title} | {MISSING} | | | | | | |", None
    marker = COMPLETE if counts.passed == counts.total else PARTIAL
    # A failure count made entirely of deliberate deviations is marked, not hidden.
    failed = f"{counts.failed}†" if counts.by_design else str(counts.failed)
    return (f"| {layer} | {title} | {marker} | {counts.passed} | {failed} | {counts.skipped} | "
            f"{counts.total} | {pct(counts.coverage)} | {pct(counts.conformance)} |"), counts


def breakdown(counts: dict[str, int]) -> str:
    return ", ".join(f"{t} ({n})" for t, n in sorted(counts.items(), key=lambda kv: (-kv[1], kv[0])))


def notes(config: dict, by_suite: dict[str, list[dict]], totals: "Counts") -> list[str]:
    """Where the skipped column comes from, and what sits outside the four buckets."""
    skipped: dict[str, int] = {}
    by_design: dict[str, int] = {}
    elsewhere: dict[str, int] = {}
    disabled: dict[str, int] = {}
    reasons: dict[str, int] = {}
    for suite in config["suites"]:
        title = suite["title"]
        for e in by_suite.get(suite["id"], []):
            def add(where: dict[str, int], n: int) -> None:
                if n:
                    where[title] = where.get(title, 0) + n
            if e.get("runner") == "unified":
                off = sum(e.get("disabled", {}).values())
                add(skipped, sum(e.get("skipped", {}).values()) + off)
                add(disabled, off)
                add(by_design, sum(e.get("differences", {}).values()))
                add(elsewhere, e.get("elsewhere", 0))
                for why, n in e.get("skipped", {}).items():
                    reasons[why] = reasons.get(why, 0) + n
            else:
                add(skipped, e.get("unsupported", 0))

    out = []
    if skipped:
        out.append(f"**Skipped ({totals.skipped}).** Tests the driver didn't attempt, because they "
                   f"need an operation or option it doesn't support. {breakdown(skipped)}.")
        if reasons:
            top = sorted(reasons.items(), key=lambda kv: (-kv[1], kv[0]))[:8]
            out += ["", f"Most common reasons: {', '.join(f'{w} ({n})' for w, n in top)}."]
        if disabled:
            out += ["", f"Of those, {sum(disabled.values())} are turned off explicitly in "
                        f"`specs/config.json`: {breakdown(disabled)}."]
        out.append("")
    if by_design:
        out.append(f"**Failed by design ({totals.by_design}).** Where this driver deliberately differs "
                   f"from MongoDB's own. {breakdown(by_design)}. Each rule declares the failure it "
                   f"expects, so the runner still reports any other failure as a regression.")
        out.append("")
    if elsewhere:
        server = next(iter(e["server_version"] for es in by_suite.values() for e in es
                           if e.get("server_version")), "?")
        out.append(f"**Outside the totals ({totals.elsewhere}).** Fixtures gated by "
                   f"`runOnRequirements` to a server other than the MongoDB {server} these ran "
                   f"against. {breakdown(elsewhere)}. The driver was never asked to pass them, so "
                   f"they are in no column.")
        out.append("")
    return out


def render(config: dict, by_suite: dict[str, list[dict]]) -> str:
    pinned = config["specifications"]
    out = ["## MongoDB drivers specification compatibility", ""]
    out.append("The [driver specifications](https://github.com/mongodb/specifications) cover behaviour "
               "shared across MongoDB drivers. This table is generated from the pinned revision "
               f"[`{pinned['sha'][:7]}`]({pinned['repository']}/tree/{pinned['sha']}).")
    out += ["", f"> {COMPLETE} Complete · {PARTIAL} Partial · {MISSING} No spec test runner yet · "
                f"{NEVER} Will not implement", ""]
    out += ["**Coverage** is passed ÷ total. It says how much of the specification this driver "
            "covers. **Conformance** is passed ÷ (passed + failed). It says how much of what the "
            "driver attempts it gets right. A suite can conform completely and still cover little, "
            "which is what an unimplemented option looks like.", ""]
    out += ["| Driver layer | Specification suite | Status | Passed | Failed | Skipped | Total | Coverage | Conformance |",
            "|---|---|:---:|---:|---:|---:|---:|---:|---:|"]

    totals = Counts()
    for layer in LAYERS:
        rows = [s for s in config["suites"] if s["layer"] == layer]
        for i, suite in enumerate(rows):
            line, counts = render_row(layer if i == 0 else "", suite, by_suite.get(suite["id"], []))
            out.append(line)
            if counts:
                totals.merge(counts)
    failed = f"{totals.failed}†" if totals.by_design else str(totals.failed)
    out.append(f"| | **Total** | | **{totals.passed}** | **{failed}** | **{totals.skipped}** | "
               f"**{totals.total}** | **{pct(totals.coverage)}** | **{pct(totals.conformance)}** |")

    if totals.by_design:
        where = ("All" if totals.by_design == totals.failed
                 else f"{totals.by_design} of the {totals.failed}")
        out += ["", f"† {where} failures are deliberate deviations declared in `specs/config.json`, "
                    "not defects. Any other failure is a regression and fails the build."]
    detail = notes(config, by_suite, totals)
    if detail:
        out += ["", "<details>", "<summary>How the counts are made up</summary>", ""] + detail + ["</details>"]
    out += ["", "BSON conformance lives in the [bson.blood](https://github.com/infinitytmbots/bson.blood) "
                "package, so the BSON specifications aren't listed here."]
    return "\n".join(out) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--ledgers", default=str(LEDGERS), help=f"directory of ledger JSON (default: {LEDGERS})")
    args = parser.parse_args()

    with CONFIG.open() as f:
        config = json.load(f)
    directory = pathlib.Path(args.ledgers)
    by_suite = load_ledgers(directory) if directory.is_dir() else {}
    if not by_suite:
        print(f"No ledgers under {directory}; every measured suite will read as absent.", file=sys.stderr)
        print("Produce them with MONGO_SPEC_LEDGER=specs/results, then run this again.", file=sys.stderr)
    sys.stdout.write(render(config, by_suite))
    return 0


if __name__ == "__main__":
    sys.exit(main())
