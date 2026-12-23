# Changelog

Versions follow [Semantic Versioning](https://semver.org). Before 1.0, a minor version may contain breaking changes.

## 0.1.0

First release, for Blood 0.0.19.

- Validate command-specific options, authentication settings, DNS answers and write replies. Authentication errors omit server messages.
- Counted writes require acknowledgement. Use `bulk_write_unacknowledged` for explicit `w=0` batches. Aggregation writes and database drops report write concern failures.
- Preserve the outer transaction after a rejected nested begin. Uncertain commits can be retried on the same session. Change streams retain events after typed decoding fails.
- Bound encoded batch storage, share deadlines across write batches and transaction retries, and negotiate the handshake.
- Require printable ASCII for SCRAM-SHA-256 pending SASLprep support. The Blood transport and cryptography limitations still apply.
