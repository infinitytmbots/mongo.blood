# Changelog

## 0.4.0

Ordinary work no longer needs `run_command`. Calls written for 0.3 still compile. Patterns that name all fields of `Error.Network` or `Error.NoServer` need `..`, because both have `labels` now.

Databases and collections:

- `Client.list_databases` and `Database.list_collections` return the server's details. They and the methods for names take a `filter` and the `authorized..` options.
- `Collection.rename`, `Collection.modify` and `Collection.drop_all_indexes`.
- `Database.aggregate` runs pipelines without a collection, such as `$currentOp` and `$documents`.
- `Client.watch` watches the whole cluster.
- `Database.run_cursor_command` reads the results of any command that answers with a cursor. It and `run_command` take a `read_preference`.

[Transactions](docs/transactions.md#options):

- `Session.begin`, `Session.with_transaction` and `Client.start_session` take a read concern, a write concern, a read preference and a time limit for the commit.
- **Changed:** a collection's own read concern no longer applies to a transaction that starts with it, as in other drivers. Use `TransactionOptions.read_concern`.

Errors:

- Connection errors have the labels of other drivers: `TransientTransactionError` in a transaction, and `RetryableWriteError` for a write that the driver has repeated.
- `ServerError.details` has the `violations` that keep an index from becoming unique.

Fixed, after the first tests on Atlas:

- A server that answered slowly once could be marked as unreachable, which closed its idle connections. Now it is asked a second time first. So a server that hangs is given up on after two seconds without an answer, and not after one.
- `Client.start_session` failed with `Error.Unsupported` if the connection to the only known server had just broken.

Testing and documentation:

- The driver passes 79.6% of MongoDB's specification tests on MongoDB 8.0, up from 70.8%.
- The live tests also run on Atlas's shared tier, and leave out what it refuses.

## 0.3.1

For Blood 0.0.30, which refuses the code of 0.3.0. Calls written for 0.3.0 still compile. Two rare things don't: implicit copies of a `BulkOptions`, and patterns that name all fields of a `Write` without `..`.

Every operation on documents now takes [the server's options](docs/read-and-write.md#options-without-a-field):

- `count_documents`, `estimated_document_count`, `distinct`, `insert_one`, `insert_many`, `delete_one` and `delete_many` have an options argument, with keys such as `hint`, `collation`, `comment` and `let` in `more`.
- `count_documents` has `skip` and `limit`.
- `insert_many` tries every document with `InsertOptions { ordered: false }`.
- Updates and replacements also take `comment`, `let` and `bypassDocumentValidation`.
- In `bulk_write`, each write takes `collation`, `hint` and `sort`, and updates take `array_filters` or a `pipeline`. `BulkOptions` takes `comment`, `let` and `bypassDocumentValidation`. `upsert` is `false` if left out.
- `WatchOptions` has `batch_size`, and takes `comment` and `collation`.
- The `comment` of a query also goes with its requests for more results.

Also:

- Updated `bson` to `v0.1.6`, which is for Blood 0.0.30 and reads a `Double` from 2^63 up to 2^64 as a `u64`. If your `package.blood` lists `bson` directly, use the same tag.

Testing and documentation:

- The [MongoDB specifications](specs/README.md) that the tests use are pinned in `specs/config.json`, and `integration.sh specs` prints how much of each one the driver covers. With the new options it passes 70.8% of these tests on MongoDB 8.0, up from 66.6%. Thanks to [@alexbevi](https://github.com/alexbevi).

## 0.3.0

For Blood 0.0.28. **Breaking:** `mongo.Io` includes `tls.Tls`, which `std.sys.Host` doesn't provide. Every app has to choose a TLS layer in `main` and in its tests.

Before:

```rust
provide { std.sys.Host } {
```

After:

```rust
provide { std.sys.Host, tls.Unaudited } {
```

- Use `tls.Disabled` instead where nothing uses TLS, such as tests with `mongo.Fake`.
- In `package.blood`, add `Dep { name: "tls", source: .Blood, caps: [.Fs] }`. Remove the grant for `["mongo", "tls"]`, and add `source: .Blood` to the one for `["mongo", "tls.io"]`.
- Connecting with TLS while the app provides `tls.Disabled` fails with an error that says so.

## 0.2.4

For Blood 0.0.26. Fixes found with MongoDB's shared driver tests. The public API is unchanged.

- `Client.database_names` and `Session.abort` retry once after a connection failure. Before, a lost abort could leave a transaction's locks in place until the server timed it out.
- The client's read concern now applies to transactions that begin with a write.
- Writes in a session are causally consistent with its earlier operations, as reads already were.
- `find` sends a `batchSize` of `limit + 1` when `batch_size` equals `limit`, as the CRUD specification requires.
- `ServerError.details` has `keyPattern` and `keyValue` for duplicate keys in `find_one_and_update` and `find_one_and_replace`.
- An empty `authSource=` is an error. Before, it was ignored with a warning.
- `Session.begin` and `Session.commit` use the error messages of the transactions specification, such as `transaction already in progress`.

Testing and documentation:

- CI runs on MongoDB 7.0, 8.0, 8.3 and 9.0, including the shared driver tests.
- Added a [skill for coding agents](skills/mongo-blood/SKILL.md).

## 0.2.3

For Blood 0.0.26 and its connection pool, Snappy and TLS packages. The public API is unchanged.

- Updated `bson` to `v0.1.4`. If your `package.blood` lists `bson` directly, use the same tag.

## 0.2.2

For Blood 0.0.25. The public API is unchanged.

- Updated the connection pool, Snappy and TLS packages to Blood 0.0.25.
- Updated `bson` to `v0.1.3`. If your `package.blood` lists `bson` directly, use the same tag.
- Numeric URI options and DNS labels are checked without copying their bytes. Login messages hand their buffers to BSON.
- Added [benchmarks](benchmarks/README.md) against the official Rust, Go, Node.js and Python drivers, with an interactive chart on the [homepage](https://mongo.bloodpkgs.org/#benchmarks).

## 0.2.1

For Blood 0.0.23.

- Uses `bson` v0.1.2. If your `package.blood` lists `bson`, change its tag to `v0.1.2` too, or `blood pkg lock` fails.
- A server that can't be reached no longer keeps the client from trying the others.
- A server that freezes or drops off the network is noticed even without `timeoutMS`. Before, an operation could wait forever.
- With `timeoutMS`, each batch of a cursor now has the whole limit to itself, as documented. Before, the server counted all batches together.
- `Collection.drop` succeeds if there is no such collection. Before, it failed on MongoDB 6 and older.

## 0.2.0

For Blood 0.0.21.

### Breaking changes since 0.1

- Uses `bson` v0.1.1. If your `package.blood` lists `bson`, change its tag to `v0.1.1` too, or `blood pkg lock` fails.
- `find_one_and_*` returns `Error.WriteDecode` when a write succeeds but decoding the result fails. `is_outcome_unknown()` returns true for this error. Repeating the write could apply it twice.
- If a batch stops after some writes completed, catch `Error.Write`. Its `result` holds the counts and `interrupted` holds the cause. Earlier versions returned only the cause.
- `Error.Network` and `Error.Timeout` gained a `sent` field. Existing patterns ending in `..` still match.

### Queries, tests and retries

- `Cursor.advance` and `Cursor.current` let you [read fields from the current batch](docs/read-and-write.md#read-in-place).
- [`Fake`](docs/testing.md) records commands, returns scripted replies and simulates lost connections.
- `Error.is_outcome_unknown` flags writes whose outcome needs checking. If a retry made no change, the driver now reports the original error.

## 0.1.0

First release, for Blood 0.0.19.

- Validate command-specific options, authentication settings, DNS answers and write replies. Authentication errors omit server messages.
- Counted writes require acknowledgement. Use `bulk_write_unacknowledged` for explicit `w=0` batches. Aggregation writes and database drops report write concern failures.
- Preserve the outer transaction after a rejected nested begin. Uncertain commits can be retried on the same session. Change streams retain events after typed decoding fails.
- Bound encoded batch storage, share deadlines across write batches and transaction retries, and negotiate the handshake.
- Require printable ASCII for SCRAM-SHA-256 pending SASLprep support. The Blood transport and cryptography limitations still apply.

---

[Versioning](https://semver.org/) · Minor releases may break compatibility before 1.0.
