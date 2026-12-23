<div align="center">

# mongo

**A MongoDB client for Blood.**

[Documentation](https://infinitytmbots.github.io/mongo.blood/) · [Get started](#get-started) · [Examples](#examples) · [Reference](#reference) · [Security](#security) · [Limits](#limits) · [Changelog](CHANGELOG.md)

</div>

> [!WARNING]
> **Not for production yet.** Blood is early pre-alpha, and its cryptography and TLS, which this package relies on for logins and encryption, are unaudited.
> This version is built and tested with Blood 0.0.19 and MongoDB 7.0.

mongo is a library for the [Blood](https://github.com/anomalyco/blood) programming language. It connects to MongoDB servers, replica sets and sharded clusters, and reads and writes documents as [bson](https://github.com/infinitytmbots/bson.blood) or as your own structs.

- **Survives failures.** Eligible reads and acknowledged single writes can retry once. Retryable writes require server support.
- **Transactions in a block.** They commit, undo and start over by themselves.
- **Live updates.** Change streams report changes as they happen, and carry on after a broken connection.
- **Fast.** It decodes BSON 2 to 3 times as fast as the official Rust driver, and is about level with it on reads and writes to a server. Measured with MongoDB's driver benchmark data on an Apple M5, with `mongodb` 3.11.0.
- **Easy to test.** [`mongo.Fake`](#test-without-a-server) stands in for a server, so your app's tests need no MongoDB.
- **Shares well.** One client serves many tasks from a pool of connections.
- **Hard to leak.** Forgetting to close a client, cursor or session is a compile error.

## Get started

You need a MongoDB server. This starts one for trying things out:

```sh
docker run --rm -p 127.0.0.1:27017:27017 mongo:7
```

A client needs the network, so Blood asks you to allow that. Put this in your `package.blood`, then run `blood pkg lock`:

```rust
Package {
    name: "app"
    entry: "app.main"
    deps: [
        Dep { name: "bson", source: .Git { url: "https://github.com/infinitytmbots/bson.blood", tag: "v0.1.0" } }
        Dep {
            name: "mongo"
            source: .Git { url: "https://github.com/infinitytmbots/mongo.blood", tag: "v0.2.0" }
            caps: [.Clock, .Fs, .Net, .Random]
        }
    ]
    grants: [
        Grant { via: ["mongo", "tls"], caps: [.Fs] }
        Grant { via: ["mongo", "tls.io"], caps: [.Fs, .Net] }
    ]
}
```

```rust
namespace app

pub fn main() fails { std.sys.IoError, mongo.Error, bson.Error } {
    provide { std.sys.Host } {
        let client = mongo.Client.connect("mongodb://localhost:27017")?
        defer client.close()
        let people = client.collection("app", "people")
        people.insert_one(bson.doc().with("name", "Ada").with("born", 1815i32))?
        let found: Option<bson.Document> = people.find_one(bson.doc().with("name", "Ada"))?
        if found is .Some(ada) { std.sys.Stdio.write_out("${ada.get<str>("name")?} was born in ${ada.get<i32>("born")?}\n")? }
    }
}
```

This prints `Ada was born in 1815`.

`blood pkg add github:infinitytmbots/mongo.blood@v0.2.0 --name mongo` prints the same lines to approve.

## Examples

Functions that use the client declare `needs { mongo.Io }`.

### Read into structs

```rust
@derive(bson.Model)
struct Book {
    @bson.Model(rename: "_id")
    isbn: str,
    title: str,
    stock: i32 = 0,
}

fn low_stock(books: mongo.Collection) -> Vec<str> needs { mongo.Io } fails { mongo.Error } {
    let filter = bson.doc().with("stock", bson.doc().with(r"$lt", 5i32))
    let cursor = books.find(filter, mongo.FindOptions { sort: bson.doc().with("title", 1i32), limit: 100 })?
    defer cursor.close()
    let titles: Vec<str> = []
    while cursor.next<Book>()? is .Some(book) { titles.push(book.title.clone()) }
    titles
}
```

`books.find(filter)?.all<Book>()?` reads everything at once and closes the cursor.

### Change documents

Write operators as `r"$set"`, because `$name` in an ordinary Blood string inserts a variable.

```rust
fn restock(books: mongo.Collection, isbn: str) -> bool needs { mongo.Io } fails { mongo.Error } {
    let r = books.update_one(bson.doc().with("_id", isbn), bson.doc().with(r"$inc", bson.doc().with("stock", 10i32)))?
    r.matched == 1
}
```

### Read in place

When you need a few fields of many large documents, `advance` and `current` read them without copying anything.

```rust
fn total_sales(orders: mongo.Collection) -> i64 needs { mongo.Io } fails { mongo.Error, bson.Error } {
    let cursor = orders.find(bson.doc())?
    defer cursor.close()
    let sum: i64 = 0
    while cursor.advance()? {
        if cursor.current()?.get("total")? is .Some(total) { sum += total.as_i64() ?? 0 }
    }
    sum
}
```

### Tell errors apart

```rust
fn add_book(books: mongo.Collection, book: Book) -> str needs { mongo.Io } {
    match (try books.insert_one(book)) {
        .Ok(_) => "added",
        .Err(e) if e.is_duplicate_key() => "already there",
        .Err(e) => "failed: $e",
    }
}
```

Before you repeat a write that must not happen twice, ask `e.is_outcome_unknown()`. It is true when the write may have happened although it failed.

### Test without a server

```rust
test "a new book is stored once" {
    provide { std.sys.Host } {
        let fake = mongo.Fake.new()?
        defer fake.close()
        let books = fake.client().collection("shop", "books")
        assert add_book(books, Book { isbn: "1", title: "Notes" }) == "added"
        fake.reply("insert", .Error { code: 11000, message: "duplicate key" })
        assert add_book(books, Book { isbn: "1", title: "Notes" }) == "already there"
        assert fake.sent().len() == 2 && fake.sent()[0].name() == "insert"
    }
}
```

Your code gets a real client, with its retries, cursors and transactions. The fake only plays back what you tell it to: it doesn't store documents or run queries. [Testing](https://infinitytmbots.github.io/mongo.blood/testing.html) shows how to answer each operation.

### Transactions

They need a replica set. Operations count only if they go through the session's own collections.

```rust
fn sell(s: mongo.Session, isbn: str) needs { mongo.Io } fails { mongo.Error } {
    let in_stock = bson.doc().with("_id", isbn).with("stock", bson.doc().with(r"$gt", 0i32))
    let taken = s.collection("shop", "books").update_one(in_stock, bson.doc().with(r"$inc", bson.doc().with("stock", -1i32)))?
    if taken.matched == 0 { fail .Argument("sold out") }
    let _ = s.collection("shop", "sales").insert_one(bson.doc().with("isbn", isbn))?
}

fn checkout(client: mongo.Client, isbn: str) needs { mongo.Io } fails { mongo.Error } {
    let session = client.start_session()?
    defer session.close()
    session.with_transaction { s => try sell(s, isbn) }?
}
```

Use `try` to return the operation's result from the block. `with_transaction` retries the block after a transient transaction error or a lost connection during the body. Keep email and other external side effects outside it. If the commit result is uncertain, only the commit is retried. The block and its retries share the client's `timeout_ms`, or two minutes by default. A failure raised with `?` directly in the block aborts the attempt and propagates.

For manual control, use `begin`, `commit` and `abort`. A nested begin fails without disturbing the active transaction. If `e.has_label("UnknownTransactionCommitResult")` is true, the write may already have committed. Retry `commit()` on that same session before starting other work. Replaying the business operation could apply it twice.

### Live updates

```rust
fn next_sale(client: mongo.Client, after: Option<bson.Document>) -> Option<bson.Document> needs { mongo.Io } fails { mongo.Error } {
    let sales = client.collection("shop", "sales")
    let stream = sales.watch([], mongo.WatchOptions { resume_after: after.clone() })?
    defer stream.close()
    // Waits up to five seconds. An app would call this in a loop.
    stream.next<bson.Document>(5_000)?
}
```

Save `stream.resume_token()` after processing an event and pass it as `resume_after` on restart. A typed decode failure leaves the event queued with the previous checkpoint. Read it again as `stream.next<bson.Document>(5_000)?` to inspect it. An empty batch can advance the checkpoint without delivering an event. Change streams require a replica set or sharded cluster.

## Reference

| `Collection` | |
|---|---|
| `find`, `find_one`, `count_documents`, `estimated_document_count`, `distinct`, `aggregate` | read |
| `watch` | report changes |
| `insert_one`, `insert_many`, `update_one`, `update_many`, `replace_one`, `delete_one`, `delete_many`, `bulk_write`, `bulk_write_unacknowledged` | write |
| `find_one_and_update`, `find_one_and_replace`, `find_one_and_delete` | change and return, in one step |
| `create_index`, `list_indexes`, `drop_index`, `drop` | manage |
| `options` | read preference, concerns and time limit for this collection |

- Keep a collection in a variable before you call `find` or `aggregate` on it: the cursor borrows it.
- Additional options go in `more`. Each method accepts only the keys below. Duplicates and unsupported keys return `Error.Argument` before dispatch.
- `insert_one`, `replace_one` and the like take a `bson.Document` or any type with `@derive(bson.Model)`. An update can also be a list of pipeline stages.

| Operation | Additional keys |
|---|---|
| `find`, `find_one` | `collation`, `hint`, `comment`, `let`, `min`, `max`, `allowDiskUse`, `returnKey`, `showRecordId`, `noCursorTimeout`, `allowPartialResults` |
| `aggregate` | `collation`, `hint`, `comment`, `let`, `allowDiskUse`, `bypassDocumentValidation` |
| Update and replacement | `collation`, `hint`, `sort` |
| `find_one_and_*` | `collation`, `hint`, `comment`, `let`, `arrayFilters`, `bypassDocumentValidation` |
| `create_index` | `collation`, `weights`, `sparse`, `hidden`, `wildcardProjection`, `default_language`, `language_override`, `textIndexVersion`, `2dsphereIndexVersion`, `bits`, `min`, `max`, `storageEngine`, `v`, `background` |
| `create_collection` options | `capped`, `size`, `max`, `validator`, `validationLevel`, `validationAction`, `collation`, `timeseries`, `expireAfterSeconds`, `clusteredIndex`, `changeStreamPreAndPostImages`, `indexOptionDefaults`, `storageEngine`, `viewOn`, `pipeline`, `comment` |
| `watch` | `startAfter`, `startAtOperationTime`, `fullDocumentBeforeChange`, `showExpandedEvents`, `fullDocument` |

Server version and operation restrictions still apply. Only one change stream starting position can be set.

`Database` has `collection`, `create_collection`, `collection_names`, `watch`, `drop` and `run_command`. Use `run_command` only for trusted commands. It returns the raw successful reply, so check any operation-specific errors, including `writeConcernError`, yourself.

### Write results

- Keep the default acknowledged write concern for results and transactions. Counts, returned documents, management operations and pipelines ending in `$out` or `$merge` require acknowledgement. A failed write concern returns `Error.Write` even if the server already applied the write.
- With `w=0`, `insert_one` and `insert_many` return local IDs only. For other unacknowledged writes use `bulk_write_unacknowledged` with `w=0` outside a session. The server sends no reply, so errors such as duplicate keys are invisible.
- When a write needs several messages and stops after some went through, `Error.Write` has their counts in `result` and the reason in `interrupted`.
- Large writes validate the input before dispatch. The driver can encode documents again to bound its buffers. Keep custom encoders deterministic.

### Connection settings

| Connection string option | Default | |
|---|---|---|
| `tls`, `tlsCAFile` | off, system | encrypt, and trust this PEM file instead of the system's authorities |
| `authSource`, `authMechanism` | the database in the URL or `admin`, strongest offered | `SCRAM-SHA-256` or `SCRAM-SHA-1` |
| `replicaSet`, `directConnection` | | require this set, or use exactly this server |
| `maxPoolSize`, `maxIdleTimeMS` | 100, no limit | connections per server |
| `timeoutMS` | no limit | for each operation, retries included, and for each batch of a cursor |
| `connectTimeoutMS`, `serverSelectionTimeoutMS` | 10 s, 30 s | |
| `readPreference`, `readPreferenceTags`, `readConcernLevel` | `primary` | |
| `w`, `journal`, `wTimeoutMS` | the server's | write concern |
| `retryReads`, `retryWrites` | on | |
| `compressors`, `zlibCompressionLevel` | off, 6 | `zstd`, `snappy` or `zlib`, best first, separated by commas |
| `appName` | | shown in the server's logs |

Unknown options are listed in `Config.warnings`. To set options in code, change the fields of `mongo.Config.from_url(url)?` and pass it to `mongo.Client.connect_with`.

## Security

- `mongodb://` is **plain text** unless you add `tls=true`. `mongodb+srv://` uses TLS by default.
- A mistake in `tls`, `ssl` or `tlsCAFile`, such as `tls=yes`, is an error, never a plain-text connection.
- With TLS, the server's certificate and host name are always checked. There is no option to skip that, and no fallback to plain text.
- SCRAM verifies the password without sending it. Set `authMechanism=SCRAM-SHA-256` to require it. Omitting the mechanism permits negotiation, including SHA-1. Invalid, empty and repeated mechanism settings fail.
- `Config` hides credentials. Login refusals omit server-supplied messages. Other server errors can contain data such as duplicate key values. Keep these out of public responses and unprotected logs.
- Compression is off by default. With TLS, compressing secrets next to text an attacker chooses can leak them through the message size, so think about that before you turn it on. Logins are never compressed.
- Build filters from typed values so user text stays text. Never forward untrusted documents into filters, updates, pipelines, additional options or raw commands. They can contain operators or change validation and matching rules.

Please report vulnerabilities [privately](https://github.com/infinitytmbots/mongo.blood/security/advisories/new).

## Limits

Because Blood doesn't have what they need yet:

- **TLS 1.2.** Blood's TLS speaks 1.3 only, so a server that stops at 1.2 can't be reached with `tls=true`.
- **Logins with certificates (X.509).** Blood's TLS can't send a client certificate.
- **Client-side field level encryption.** Other drivers use a C library from MongoDB for it, and Blood's own cryptography is unaudited.
- **Kerberos logins.** They depend on system libraries written in C.

Not built so far:

- Transactions on sharded clusters, GridFS, load balancers, proxies, Unix sockets, `maxStalenessSeconds`, and logins with LDAP, AWS or OIDC. Options for these fail instead of being ignored.
- Events for monitoring and logging. MongoDB logs slow commands itself, with your `appName`.

Good to know:

- Tested with MongoDB 7.0 on standalone servers and replica sets. The wire-version check rejects servers older than 4.2. Other versions, Atlas and sharded deployments remain unverified.
- Servers are checked while you use the client, not in the background, so the first operation after a failure can take longer.
- `mongodb+srv://` reads name servers from `/etc/resolv.conf`, so it doesn't work on Windows.
- SCRAM-SHA-256 currently requires printable ASCII passwords. Other inputs fail explicitly because Unicode SASLprep is unavailable.
- The operation deadline covers server selection, connection checkout, network I/O, retries and all batches of one write. Synchronous system DNS, local computation and application callbacks cannot be interrupted mid-call.

## Testing

Run `blood pkg lock` once, then `blood check`, `blood lint *.blood internal/*.blood` and `blood test`. Set `MONGODB_SPECS` to a [specifications checkout](https://github.com/mongodb/specifications/tree/49d9ac24315a5d4b3d0ab367bdc42b4374dd5e6d) to include the supported official fixtures. Add `MONGO_TEST_DNS=1` for public DNS lookups.

Use Docker and OpenSSL for isolated live checks. Run each command from the package root.

```sh
bash .github/scripts/integration.sh replica
bash .github/scripts/integration.sh failover
bash .github/scripts/integration.sh tls
```

The scripts bind temporary servers to loopback on ports 37198, 37211–37213 and 37201. They test fault recovery, three compressors, secondary reads, elections, SCRAM and certificate checks. Only set `MONGO_TEST_URL` yourself for a **disposable** deployment. Live tests write and drop databases named `blood_mongo_*`, configure server failpoints and force a primary stepdown on replica sets with at least three members.

## Coming from Rust

| [`mongodb` crate](https://docs.rs/mongodb) | This library |
|---|---|
| `Client::with_uri_str(url).await?` | `mongo.Client.connect(url)?`, which also checks that a server answers |
| `client.database("app").collection::<User>("users")` | `client.collection("app", "users")`, with the type at each read |
| `users.find(doc! {}).sort(..).await?` | `users.find(bson.doc(), mongo.FindOptions { sort: .. })?` |
| `cursor.try_next().await?` | `cursor.next<User>()?` |
| `cursor.advance().await?`, `cursor.current()` | `cursor.advance()?`, `cursor.current()?` |
| `session.start_transaction().and_run(..).await?` | `session.with_transaction { s => .. }?` |
| `users.watch().await?` | `users.watch([])?` |
| `ErrorKind` | `mongo.Error` |

## Issues and license

Bug reports and ideas are welcome in [issues](https://github.com/infinitytmbots/mongo.blood/issues). This is an independent project, not made by the Blood team or MongoDB.

mongo is [MIT licensed](LICENSE).
