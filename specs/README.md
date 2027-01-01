# MongoDB specifications

MongoDB's [specifications](https://github.com/mongodb/specifications) define the behaviour
every MongoDB driver shares. This directory holds the pinned checkout the tests read, and the
rules for how this driver treats it.

| Path | What it is |
|---|---|
| `upstream/` | A clone of MongoDB's specifications, git ignored. Never edit it by hand. |
| `config.json` | The pinned revision, plus the suites we run and what we deliberately skip. |
| `results/` | Generated test ledgers, written only when asked. Not committed. |

The specifications are licensed separately from this driver. See
[`upstream/LICENSE`](upstream/LICENSE).

## Getting the fixtures

`upstream/` is not committed. Fetch it at the pinned revision:

```sh
python3 .github/scripts/sync_specs.py --ensure
```

That clones the specifications on a first run and moves an existing checkout afterwards, so
it is safe to repeat and is what CI runs. Tests that read fixtures do nothing when they can't
find them, so a missing checkout makes `blood test` pass without exercising any
specification. `MONGODB_SPECS` still overrides the
location if you want to point at a checkout of your own.

## Turning tests off

`config.json` has two lists for tests this driver doesn't pass.

`disabled` leaves tests out of the run entirely, for behaviour we don't support and may never
support. A rule names a suite and, optionally, part of a file name and part of a test's
description; an omitted field matches anything, so one rule can cover a single test, a whole
file, or a whole suite:

```json
{ "suite": "transactions", "file": "mongos-pin-auto.json", "reason": "sharded transactions are unsupported" }
```

`known_differences` is for tests that run and are *expected* to fail, because this driver
deliberately behaves differently from MongoDB's own drivers. Each rule names the failure it
expects, so any other failure is still reported as a regression, and a rule whose test starts
passing is reported too:

```json
{ "file": "abort.json", "case": "two aborts",
  "failure": "abortTransaction should have failed", "reason": "abort returns nothing" }
```

Each suite also carries `min_passed`, the fewest tests that must pass on MongoDB 7.0 and newer.
It catches a suite that stopped running.

## Recording results

Set `MONGO_SPEC_LEDGER` to a directory and each suite writes its counts there as JSON:

```sh
MONGO_TEST_DNS=1 MONGO_SPEC_LEDGER=specs/results blood test -k official
MONGO_SPEC_LEDGER=specs/results bash .github/scripts/integration.sh shared
```

`MONGO_TEST_DNS=1` lets the SRV tests ask public name servers. Without it most of them don't run,
and the table counts only the rest.

With `MONGO_SPEC_LEDGER` unset the tests write nothing, so an ordinary `blood test` leaves no files behind.
A ledger entry holds counts and names the suite it belongs to. What that suite is called and
which layer it sits in stays in `config.json`, so the two can't disagree. A suite that both
runners cover, such as read/write concern, produces one entry per runner.

## The compatibility table

`spec_table.py` joins this directory's config to the ledgers and prints a markdown table of
how far the driver conforms, grouped by driver layer. One command runs everything, from
starting a server to printing the table:

```sh
MONGO_VERSION=8.0 bash .github/scripts/integration.sh specs
```

It writes nothing but the ledgers, and git ignores those. To print the table from ledgers you
already have:

```sh
python3 .github/scripts/spec_table.py
```

Each suite breaks into three buckets that add up to its total:

| Bucket | What it is |
|---|---|
| Passed | The driver ran the test and matched the specification. |
| Failed | It ran and didn't. A `†` marks failures that are deliberate deviations. |
| Skipped | It never ran, because it needs an operation or option the driver doesn't support, or because `disabled` turns it off. |

Fixtures gated to another server version by `runOnRequirements` sit outside all three. The
driver was never asked to pass them, so they are in no column.

Two percentages come out of that, because one number can't answer both questions.

- **Coverage** is passed ÷ total. How much of the specification the driver covers.
- **Conformance** is passed ÷ (passed + failed). Of what it attempts, how much it gets right.

A suite can conform completely and still cover little, which is what an unimplemented option
looks like. Authentication reads 26.1% coverage at 100.0% conformance. Everything it attempts
is correct, and it attempts a quarter of the specification.

## Which revision is pinned

`config.json` is the only record of it. Nothing else in the repository names a revision, so
there is no second copy to drift. `.github/scripts/sync_specs.py --check` fails if
`specs/upstream` sits somewhere else or has been edited by hand.

## Moving to a newer revision

See what a bump would contain, without changing anything:

```sh
python3 .github/scripts/sync_specs.py --dry-run
```

It prints the commit range, which specifications gained or lost fixtures, any skip rule in
`config.json` whose fixture no longer exists upstream, and the new fixtures that would start
running. When the report looks right, adopt it:

```sh
python3 .github/scripts/sync_specs.py
git add specs/config.json && git commit
```

`--sha <rev>` pins one revision instead of the branch tip, which is also how you go back if a
bump turns out badly.
