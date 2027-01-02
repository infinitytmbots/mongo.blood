---
name: mongo-blood
description: Read and write MongoDB from Blood with mongo.blood, the MongoDB driver for the Blood language. Use when Blood code connects to MongoDB, or when a task touches `mongo.Client`, `mongo.Collection`, `mongo.Cursor`, `mongo.Session`, `mongo.Fake`, `mongo.Error`, `bson.doc()` or `@derive(bson.Model)`. Also use it to add the package to `package.blood`, to test database code without a server, and to decide whether a failed write may be tried again.
---

# mongo.blood

Filters and updates are documents that you build from typed values. Documents come back as your own structs or as `bson.Document`. `mongo.Fake` runs database code without a server.

- **Before writing:** look up the method under [Signatures](#signatures). Names differ from other drivers.
- **While writing:** run `blood check`, and add a test for each function that uses the database.
- **Before finishing:** `blood check`, `blood lint` and `blood test` pass. The fake doesn't evaluate filters. Run new filters, indexes and pipelines on a real server, or report that you didn't.

Blood's TLS and cryptography are unaudited, so the driver isn't ready for production. Mention this where it matters.

## Set up

Put this in `package.blood` and run `blood pkg lock`. `bson` is there because your code builds documents, and `tls` because `main` and tests name a TLS layer. The `caps` and `grants` are for reading certificates and opening connections, and `blood pkg lock` fails without them.

```rust
Package {
    name: "app"
    entry: "app.main"
    deps: [
        Dep { name: "bson", source: .Git { url: "https://github.com/infinitytmbots/bson.blood", tag: "v0.1.6" } }
        Dep {
            name: "mongo"
            source: .Git { url: "https://github.com/infinitytmbots/mongo.blood", tag: "v0.4.0" }
            caps: [.Clock, .Fs, .Net, .Random]
        }
        Dep { name: "tls", source: .Blood, caps: [.Fs] }
    ]
    grants: [
        Grant { via: ["mongo", "tls.io"], source: .Blood, caps: [.Fs, .Net] }
    ]
}
```

A whole program, in `main.blood`:

```rust
namespace app

@derive(Eq, bson.Model)
struct User {
    @bson.Model(rename: "_id")
    id: str,
    name: str,
    visits: i64 = 0,
    @bson.Model(skip_none)
    email: Option<str>,
}

/// Counts a visit, and adds the user on the first one.
fn visit(users: mongo.Collection, id: str, name: str) -> Option<User> needs { mongo.Io } fails { mongo.Error } {
    let change = bson.doc().with(r"$set", bson.doc().with("name", name)).with(r"$inc", bson.doc().with("visits", 1i64))
    let options = mongo.FindAndModifyOptions { upsert: true, return_new: true }
    users.find_one_and_update(bson.doc().with("_id", id), change, options)?
}

pub fn main() fails { std.sys.IoError, mongo.Error } {
    provide { std.sys.Host, tls.Unaudited } {
        let client = mongo.Client.connect(std.sys.Env.var("MONGODB_URL") ?? "mongodb://localhost:27017")?
        defer client.close()
        let users = client.collection("app", "users")
        if visit(users, "ada", "Ada")? is .Some(user) { std.sys.Stdio.write_out("${user.name}: ${user.visits}\n")? }
    }
}
```

- `main` picks the TLS layer. These examples use `tls.Unaudited`, Blood's own TLS. `tls.Disabled` refuses TLS, for plaintext servers and tests. Blood also has `tls.awslc`, an early layer over AWS-LC. It is native code, so its `Dep` needs `allow_ffi: true`. Provide `tls.awslc.Sys` and `tls.awslc.Live`. The driver's TLS test passes with it, but CI doesn't run that.
- Create one client at startup and share it between tasks. It has a connection pool. Never connect per request.
- The connection string contains a password. Read it from the environment, and never print it or commit it.
- Set a time limit with `?timeoutMS=5000` in the connection string. Without one, queries have no time limit.
- Errors inside `.blood/pkgs` mean that your Blood isn't the one this version is made for, which [the changelog](https://github.com/infinitytmbots/mongo.blood/blob/main/CHANGELOG.md) names. Run `blood update`, or add `toolchain: "X.Y.Z"` with that version to `package.blood`.
- If your own `package.blood` limits its `caps`, they must contain `.Clock`, `.Fs`, `.Net` and `.Random`.
- Test server: `docker run --rm -p 127.0.0.1:27017:27017 mongo:8.0`. Transactions and change streams need a replica set.

## Write this

| Write | Not |
|---|---|
| `r"$set"`, `r"$inc"`, `r"$city"` | `"$inc"`. That puts in a variable called `inc`. If there is one, **it compiles and sends something else** |
| `.with("stock", 5i32)`, `5i64`, `1.5f64` | `.with("stock", 5)` |
| `let users = client.collection("app", "users")` first, then `users.find(..)` | `client.collection("app", "users").find(..)`. The cursor borrows the collection |
| `defer cursor.close()` in the line after `find`. The same for clients, sessions, change streams and fakes | closing at the end of the function. A `?` before that leaves without it |
| `users.find(filter, options)?.all<User>()?`, with a `limit`. `all` also closes the cursor | a loop that fills a list |
| `users.find_one<User>(filter)?`, or a type on the `let` | `let user = users.find_one(filter)?` |
| `needs { mongo.Io } fails { mongo.Error }` on your functions, and `bson.Error` too if they call `document.get` | `needs { std.sys.Poll }`, as the compiler suggests |
| `bson.doc().with(r"$set", bson.doc().with("name", name))` | an update without an operator, which fails with `Error.Argument`. `replace_one` replaces the whole document |
| only the fields that change in `$set` | a whole struct in `$set`. It also writes defaults, and overwrites concurrent changes |
| `@bson.Model(skip_none)` over an `Option` field | without it, `.None` is stored as `null`. `.with("email", none)` always does that |
| `bson.ObjectId.parse(text)?` for an `_id` that the server or driver made | its hex text as a `str`, which matches nothing |
| `bson.DateTime` for a date | text, which neither sorts nor expires as a date |

In a struct, `@bson.Model(rename: "_id")` over a field makes it the document's id. Fields that the struct doesn't have are ignored when reading. A missing one gets its default, `.None`, or else fails with `Error.Bson`.

## Never put a user's JSON into a filter

`{"name": {"$ne": null}}` in place of a name matches everybody. So never call `bson.Document.from_json` on what a user sent and use it as a filter, update or pipeline. Decode it into a struct, and build the filter from its fields:

```rust
@derive(std.Json)
struct Search { name: str }

fn search(users: mongo.Collection, body: str) -> Vec<User> needs { mongo.Io } fails { mongo.Error, std.json.Bad } {
    let wanted: Search = std.json.decode(body)?
    users.find(bson.doc().with("name", wanted.name), mongo.FindOptions { limit: 50 })?.all<User>()?
}
```

Text in a value stays text, whatever is in it. That isn't so for a field's name, the text of a `$regex`, or `$where`: choose names with a `match`, and don't build the other two from what users send. Error texts can hold data from documents, so don't show them to users either.

## When a write fails

The driver retries once where that is safe. If the connection breaks after a write was sent, its outcome is unknown and `e.is_outcome_unknown()` is true. **Check it before retrying a write**, and only repeat writes that are safe to run twice:

```rust
/// Adds the points of a game once, however often it is called.
fn add_points(users: mongo.Collection, id: str, game: str, points: i64) needs { mongo.Io } fails { mongo.Error } {
    let not_yet = bson.doc().with("_id", id).with("games", bson.doc().with(r"$ne", game))
    let change = bson.doc().with(r"$inc", bson.doc().with("points", points)).with(r"$push", bson.doc().with("games", game))
    let tries: u64 = 0
    loop {
        match (try users.update_one(not_yet, change)) {
            .Ok(_) => break,
            // The filter leaves out who has the game already, so another try does no harm.
            .Err(e) if e.is_outcome_unknown() && tries < 3 => tries += 1,
            .Err(e) => fail e,
        }
    }
}
```

For an insert, create the `_id` once, before the first try. If a retry fails with `is_duplicate_key()`, check which index it was: `w.errors[0].details` of `.Write(w)` has `keyPattern`. With `{"_id": 1}`, a document with that `_id` exists. Any other key means that your document was **not** inserted.

| Error | What to do |
|---|---|
| `e.is_duplicate_key()` | Another document has the same `_id` or the same value in a unique index. `keyPattern` in the details says which |
| `e.is_outcome_unknown()` | Check whether it happened, or repeat it if that is safe |
| `.Network`, `.Timeout` with `sent: false`, `.NoServer` | Nothing happened. Try again later |
| `.Write(w)` | `w.result` counts what did go through, and `w.errors` says which failed |
| `.WriteDecode(_)` | The write happened, and only its result didn't fit your type. Don't repeat it |
| `.Config`, `.Argument`, `.Unsupported`, `.Bson` | A mistake in the code or in a document. Trying again changes nothing |

## Transactions

Use one only if several documents must change together. A change to one document needs none.

```rust
fn give(s: mongo.Session, from: str, to: str, points: i64) needs { mongo.Io } fails { mongo.Error } {
    let users = s.collection("app", "users")
    let enough = bson.doc().with("_id", from).with("points", bson.doc().with(r"$gte", points))
    let taken = users.update_one(enough, bson.doc().with(r"$inc", bson.doc().with("points", -points)))?
    if taken.matched == 0 { fail .Argument("not enough points") }
    let given = users.update_one(bson.doc().with("_id", to), bson.doc().with(r"$inc", bson.doc().with("points", points)))?
    if given.matched == 0 { fail .Argument("no such user") }
}

fn transfer(client: mongo.Client, from: str, to: str, points: i64) needs { mongo.Io } fails { mongo.Error } {
    let session = client.start_session()?
    defer session.close()
    session.with_transaction { s => try give(s, from, to, points) }?
}
```

- Take every collection from `s`. What goes through `client.collection` isn't part of the transaction.
- Write `try` before the function in the block. With `?` there, a conflict isn't tried again.
- The block can run several times. Send mails and call other services after it.
- Don't write a loop around it. It tries again by itself, and repeats a commit that got no answer.
- Options go before the block: `session.with_transaction(mongo.TransactionOptions { read_concern: .Some("snapshot") }) { s => .. }`. A collection's own read concern, write concern and read preference don't count in a transaction.

## Tests

```rust
test "a visit is counted, and the user comes back" {
    provide { std.sys.Host, tls.Disabled } {
        let fake = mongo.Fake.new()?
        defer fake.close()
        let ada = bson.doc().with("_id", "ada").with("name", "Ada").with("visits", 1i64)
        fake.reply("findAndModify", .Document(bson.doc().with("value", ada)))
        assert visit(fake.client().collection("app", "users"), "ada", "Ada")? is .Some(user) && user.visits == 1
        let sent = fake.sent()[0].command.clone()
        assert sent.get<bson.Document>("update")?.contains(r"$inc") && sent.get<bool>("upsert")?
    }
}

test "adding points survives a lost connection" {
    provide { std.sys.Host, tls.Disabled } {
        let fake = mongo.Fake.new()?
        defer fake.close()
        // The driver tries once more by itself, so it takes two to reach the code under test.
        fake.reply("update", .Disconnect)
        fake.reply("update", .Disconnect)
        fake.reply("update", .Document(bson.doc().with("n", 0i32).with("nModified", 0i32)))
        add_points(fake.client().collection("app", "users"), "ada", "game-1", 5)?
        assert fake.sent().len() == 3
    }
}
```

- `fake.reply(command, ..)` answers the next command of that name, which is MongoDB's and not the method's. `find_one` sends `find`, `count_documents` and `watch` send `aggregate`, `find_one_and_*` send `findAndModify`, `replace_one` sends `update`, and `create_index` sends `createIndexes`.
- Inserts, commits and aborts work without a reply. Everything else fails with "has no reply for", and names the command.
- The replies are `.Documents([..])` for `find` and `aggregate`, `.Document(..)` for the others, `.Error { code: 11000, message: ".." }` for a duplicate key, code 112 for a conflict in a transaction, and `.Disconnect`.
- It doesn't store anything, and can't tell if a filter is right. Check what was sent with `fake.sent()`.

[Which command and reply each method needs](https://mongo.bloodpkgs.org/testing.html)

## Already there

Don't write these yourself: a connection pool, a second try after a lost connection, finding the new primary, an `_id` for a document without one, splitting large inserts, running a transaction again, resuming a change stream after a broken connection, and turning documents into JSON (`document.to_json()`).

Not there: GridFS, transactions on sharded clusters, client-side encryption, TLS 1.2 and logins other than SCRAM. [All limits](https://mongo.bloodpkgs.org/security-and-limits.html). For a command without a method, use `run_command`, or `run_cursor_command` if it answers with a cursor. The command's name is the first field.

## Signatures

`!` at the end stands for `needs { mongo.Io } fails { mongo.Error }`, so call it with `?`. `{}` as a default is the type with its own defaults. Types without a namespace belong to `mongo`.

<!-- signatures:start -->
```text
mongo.Client
  Client.connect(url: str) -> Client !
  Client.connect_with(config: Config) -> Client !
  .database(name: view str) -> Database
  .collection(database: view str, name: view str) -> Collection
  .list_databases(options: ListOptions = {}) -> Vec<bson.Document> !
  .database_names(options: ListOptions = {}) -> Vec<str> !
  .close() needs { Io }
  .start_session(options: SessionOptions = {}) -> Session needs { std.sys.Clock, std.sys.Random } fails { Error }
  .watch(pipeline: Vec<bson.Document>, options: WatchOptions = {}) -> ChangeStream !
mongo.Database
  .collection(name: view str) -> Collection
  .create_collection(name: view str, options: bson.Document = bson.Document.new()) !
  .run_command(body: bson.Document, options: CommandOptions = {}) -> bson.Document !
  .run_cursor_command(body: bson.Document, options: CursorCommandOptions = {}) -> Cursor !
  .aggregate(pipeline: Vec<bson.Document>, options: AggregateOptions = {}) -> Cursor !
  .list_collections(options: ListOptions = {}) -> Vec<bson.Document> !
  .collection_names(options: ListOptions = {}) -> Vec<str> !
  .drop() !
  .watch(pipeline: Vec<bson.Document>, options: WatchOptions = {}) -> ChangeStream !
mongo.Collection
  .timeout_ms() -> u64
  .find(filter: bson.Document, options: FindOptions = {}) -> Cursor !
  .find_one<T: bson.Decode>(filter: bson.Document, options: FindOptions = {}) -> Option<T> !
  .count_documents(filter: bson.Document, options: CountOptions = {}) -> u64 !
  .estimated_document_count(options: EstimatedCountOptions = {}) -> u64 !
  .distinct<T: bson.Decode>(field: str, filter: bson.Document, options: DistinctOptions = {}) -> Vec<T> !
  .aggregate(pipeline: Vec<bson.Document>, options: AggregateOptions = {}) -> Cursor !
  .insert_one<T: bson.Encode>(document: T, options: InsertOptions = {}) -> bson.Value !
  .insert_many<T: bson.Encode>(documents: [T], options: InsertOptions = {}) -> Vec<bson.Value> !
  .update_one<U: bson.Encode>(filter: bson.Document, update: U, options: UpdateOptions = {}) -> UpdateResult !
  .update_many<U: bson.Encode>(filter: bson.Document, update: U, options: UpdateOptions = {}) -> UpdateResult !
  .replace_one<T: bson.Encode>(filter: bson.Document, replacement: T, options: UpdateOptions = {}) -> UpdateResult !
  .delete_one(filter: bson.Document, options: DeleteOptions = {}) -> u64 !
  .delete_many(filter: bson.Document, options: DeleteOptions = {}) -> u64 !
  .bulk_write(writes: Vec<Write>, options: BulkOptions = {}) -> BulkResult !
  .bulk_write_unacknowledged(writes: Vec<Write>, options: BulkOptions = {}) !
  .find_one_and_update<T: bson.Decode, U: bson.Encode>(filter: bson.Document, update: U, options: FindAndModifyOptions = {}) -> Option<T> !
  .find_one_and_replace<T: bson.Decode, R: bson.Encode>(filter: bson.Document, replacement: R, options: FindAndModifyOptions = {}) -> Option<T> !
  .find_one_and_delete<T: bson.Decode>(filter: bson.Document, options: FindAndModifyOptions = {}) -> Option<T> !
  .create_index(keys: bson.Document, options: IndexOptions = {}) -> str !
  .list_indexes() -> Vec<bson.Document> !
  .drop_index(name: str) !
  .drop_all_indexes() !
  .rename(to: str, drop_target: bool = false) !
  .modify(changes: bson.Document) !
  .drop() !
  .watch(pipeline: Vec<bson.Document>, options: WatchOptions = {}) -> ChangeStream !
mongo.Cursor
  .next<T: bson.Decode>() -> Option<T> !
  .advance() -> bool !
  .current() -> bson.RawDocument fails { Error }
  .all<T: bson.Decode>() -> Vec<T> !
  .close() needs { Io }
mongo.Session
  .database(name: view str) -> Database
  .collection(database: view str, name: view str) -> Collection
  .begin(options: TransactionOptions = {}) fails { Error }
  .commit() !
  .abort() needs { Io }
  .close() needs { Io }
  .with_transaction<T>(options: TransactionOptions = {}, body: |Session| -> Result<T, Error> fails E) -> T needs { Io } fails { Error, E }
mongo.ChangeStream
  .next<T: bson.Decode>(wait_ms: u64) -> Option<T> !
  .resume_token() -> Option<bson.Document>
  .close() needs { Io }
mongo.Error
  .is_duplicate_key() -> bool
  .code() -> Option<i32>
  .is_outcome_unknown() -> bool
  .has_label(label: str) -> bool
mongo.Config
  Config.from_url(url: str) -> Config fails { Error }
  .validate() fails { Error }
mongo.Fake
  Fake.new() -> Fake !
  .client() -> view Client
  .reply(command: str, move reply: FakeReply)
  .sent() -> Vec<SentCommand>
  .close() needs { Io }
mongo.SentCommand
  .name() -> str
mongo.Address
  Address.parse(text: str) -> Address fails { Error }
```
<!-- signatures:end -->

`collection.options` holds what differs from the client's settings, such as `timeout_ms: .Some(500)`.

## Where to read next

| Need | Read |
|---|---|
| The fields of an option, a setting or an error | [references/types.md](references/types.md) |
| Unique and expiring indexes, pages, job queues, aggregation, many writes, following changes | [references/recipes.md](references/recipes.md) |
| One item, in a project that has the package | `blood show --docs mongo.Collection.watch`, or `blood map --sig 'mongo.Collection.*'` |
| The guides | https://mongo.bloodpkgs.org/llms-full.txt has all of them |
| Blood itself | `blood guide`, or its own skill in `share/skill/SKILL.md` of the toolchain |
