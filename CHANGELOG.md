# Changelog

Versions follow [Semantic Versioning](https://semver.org). Before 1.0, a minor version may contain breaking changes.

## 0.2.0

- Added `Fake`, which stands in for a server in tests: it plays back replies, breaks connections and records commands.
- Added `Cursor.advance` and `Cursor.current`, which read results in place.
- Added `Error.is_outcome_unknown`, which tells if a failed write may have happened.
- **Breaking:** `find_one_and_*` now returns `Error.WriteDecode` when a write succeeds but its result can't be decoded. `is_outcome_unknown` returns true for this error.
- When the second try of a write did nothing, the error is now the one of the first try, as in the official drivers.
- **Breaking:** a write that stops after some of its messages went through now fails with `Error.Write`. Its `result` counts them, and the new field `interrupted` has the reason, such as a timeout. Before, the error was the bare reason and the counts were lost.
- **Breaking:** `Error.Network` and `Error.Timeout` have a new field, `sent`. Patterns that end in `..` keep working.

## 0.1.0

First release, for Blood 0.0.19.

- Validate command-specific options, authentication settings, DNS answers and write replies. Authentication errors omit server messages.
- Counted writes require acknowledgement. Use `bulk_write_unacknowledged` for explicit `w=0` batches. Aggregation writes and database drops report write concern failures.
- Preserve the outer transaction after a rejected nested begin. Uncertain commits can be retried on the same session. Change streams retain events after typed decoding fails.
- Bound encoded batch storage, share deadlines across write batches and transaction retries, and negotiate the handshake.
- Require printable ASCII for SCRAM-SHA-256 pending SASLprep support. The Blood transport and cryptography limitations still apply.
