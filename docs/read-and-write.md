---
title: Read and write
description: "Find, insert, update, upsert, bulk write, aggregate and index MongoDB documents from Blood, and manage databases and collections."
nav_order: 3
---

# Read and write

Documents go in and come out as `bson.Document`, or as your own structs with `@derive(bson.Model)`.

```rust
@derive(bson.Model)
struct Book {
    @bson.Model(rename: "_id")
    isbn: str,
    title: str,
    stock: i32 = 0,
}
```

## Find

`find_one` returns the first match. `find` returns a cursor that fetches documents in batches.

```rust
fn low_stock(books: mongo.Collection) -> Vec<str> needs { mongo.Io } fails { mongo.Error } {
    let filter = bson.doc().with("stock", bson.doc().with(r"$lt", 5i32))
    let cursor = books.find(filter, mongo.FindOptions { sort: bson.doc().with("title", 1i32), limit: 100 })?
    defer cursor.close()
    let titles: Vec<str> = []
    while cursor.next<Book>()? is .Some(book) { titles.push(book.title.clone()) }
    titles
}
```

`books.find(filter)?.all<Book>()?` reads everything into a list and closes the cursor.

{: .note }
> Keep a collection in a variable before you call `find`, `aggregate` or `watch` on it. The cursor borrows it.

### Read in place

`next` decodes a document into an owned value. If you only need one field, `advance` and `current` let you read it directly from the current batch.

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

The borrowed document is valid until the next `advance`. To keep it, call `cursor.current()?.to_document()?`. To reduce the data sent by MongoDB, use a `projection` in the query.

## Insert

`insert_one` returns the document's `_id` and adds one if it has none. `insert_many` batches a list of documents into one or more requests. It stops at the first document that fails. With `InsertOptions { ordered: false }`, it tries all of them.

## Update

```rust
fn restock(books: mongo.Collection, isbn: str) -> bool needs { mongo.Io } fails { mongo.Error } {
    let r = books.update_one(bson.doc().with("_id", isbn), bson.doc().with(r"$inc", bson.doc().with("stock", 10i32)))?
    r.matched == 1
}
```

With `upsert`, MongoDB inserts the document if the filter matches nothing.

```rust
fn save_title(books: mongo.Collection, isbn: str, title: str) -> bool needs { mongo.Io } fails { mongo.Error } {
    let change = bson.doc().with(r"$set", bson.doc().with("title", title))
    let r = books.update_one(bson.doc().with("_id", isbn), change, mongo.UpdateOptions { upsert: true })?
    r.upserted_id is .Some(_)
}
```

An update takes a document with operators or a list of pipeline stages. To replace a whole document, call `replace_one`.

## Many writes at once

```rust
fn tidy(books: mongo.Collection) -> mongo.BulkResult needs { mongo.Io } fails { mongo.Error } {
    let sold_out = bson.doc().with("stock", 0i32)
    books.bulk_write([
        .UpdateMany { filter: sold_out.clone(), update: bson.doc().with(r"$set", bson.doc().with("hidden", true)), upsert: false },
        .DeleteMany { filter: bson.doc().with("retired", true) },
    ])?
}
```

Writes run in order and stop at the first error. With `BulkOptions { ordered: false }`, all of them are tried.

`upsert` can be left out if it is `false`. An update also takes `array_filters`, and a list of pipeline stages in `pipeline` instead of `update`. `hint`, `collation` and `sort` go in the `more` of a write, and `comment`, `let` and `bypassDocumentValidation` in the `more` of `BulkOptions`.

## Aggregate

```rust
fn total_stock(books: mongo.Collection) -> i64 needs { mongo.Io } fails { mongo.Error, bson.Error } {
    let group = bson.doc().with("_id", bson.Value.Null).with("total", bson.doc().with(r"$sum", r"$stock"))
    let rows = books.aggregate([bson.doc().with(r"$group", group)])?.all<bson.Document>()?
    if rows.is_empty() { 0 } else { rows[0].get<i64>("total")? }
}
```

`Database.aggregate` runs a pipeline that starts without a collection.

```rust
/// What the server is working on for longer than `seconds`.
fn slow_operations(client: mongo.Client, seconds: i32) -> Vec<bson.Document> needs { mongo.Io } fails { mongo.Error } {
    let slow = bson.doc().with(r"$match", bson.doc().with("secs_running", bson.doc().with(r"$gt", seconds)))
    let admin = client.database("admin")
    admin.aggregate([bson.doc().with(r"$currentOp", bson.doc()), slow])?.all<bson.Document>()?
}
```

## Indexes

```rust
fn prepare(books: mongo.Collection) needs { mongo.Io } fails { mongo.Error } {
    let _ = books.create_index(bson.doc().with("title", 1i32))?
    let _ = books.create_index(bson.doc().with("code", 1i32), mongo.IndexOptions { unique: true, partial_filter: bson.doc().with("code", bson.doc().with(r"$exists", true)) })?
}
```

Creating an index that already exists does nothing. `drop_index` drops one by its name, and `drop_all_indexes` drops all but the one on `_id`.

## Databases and collections

`client.list_databases()` and `db.list_collections()` return what the server knows about each one. `database_names()` and `collection_names()` return only the names. All four take a `filter`.

```rust
fn views(db: mongo.Database) -> Vec<str> needs { mongo.Io } fails { mongo.Error } {
    db.collection_names(mongo.ListOptions { filter: bson.doc().with("type", "view") })?
}
```

A login that may not list everything can ask for its own with `authorizedDatabases` or `authorizedCollections` in `more`.

```rust
/// Swaps in a collection that was filled under another name.
fn publish(db: mongo.Database) needs { mongo.Io } fails { mongo.Error } {
    db.collection("books_new").rename("books", true)?
    db.collection("books").modify(bson.doc().with("validator", bson.doc().with("title", bson.doc().with(r"$type", "string"))))?
}
```

`rename` stays in the same database. Without `true`, it fails if there is a collection with the new name. `modify` takes the settings of MongoDB's [`collMod`](https://www.mongodb.com/docs/manual/reference/command/collMod/). `create_collection` makes one with settings from the start, and `drop` deletes a collection or a database.

## Options without a field

Pass additional options such as `collation` and `hint` in `more`.

```rust
fn find_title(books: mongo.Collection, title: str) -> Option<Book> needs { mongo.Io } fails { mongo.Error } {
    let any_case = bson.doc().with("collation", bson.doc().with("locale", "en").with("strength", 2i32))
    books.find_one<Book>(bson.doc().with("title", title), mongo.FindOptions { more: any_case })?
}
```

A `comment` shows up in the server's logs and profiler, which helps to find where a slow operation comes from.

```rust
fn retire(books: mongo.Collection) -> u64 needs { mongo.Io } fails { mongo.Error } {
    let more = bson.doc().with("hint", "title_1").with("comment", "nightly clean-up")
    books.delete_many(bson.doc().with("retired", true), mongo.DeleteOptions { more })?
}
```

| Operation | Additional keys |
|---|---|
| `find`, `find_one` | `collation`, `hint`, `comment`, `let`, `min`, `max`, `allowDiskUse`, `returnKey`, `showRecordId`, `noCursorTimeout`, `allowPartialResults` |
| `aggregate` | `collation`, `hint`, `comment`, `let`, `allowDiskUse`, `bypassDocumentValidation` |
| `count_documents`, `distinct` | `collation`, `hint`, `comment` |
| `estimated_document_count` | `comment` |
| `insert_one`, `insert_many` | `comment`, `bypassDocumentValidation` |
| `update_one`, `update_many`, `replace_one` | `collation`, `hint`, `sort`, `comment`, `let`, `bypassDocumentValidation` |
| `delete_one`, `delete_many` | `collation`, `hint`, `comment`, `let` |
| `BulkOptions` of `bulk_write` | `comment`, `let`, `bypassDocumentValidation` |
| One update or replacement of a `bulk_write` | `collation`, `hint`, `sort` |
| One delete of a `bulk_write` | `collation`, `hint` |
| `find_one_and_*` | `collation`, `hint`, `comment`, `let`, `arrayFilters`, `bypassDocumentValidation` |
| `create_index` | `collation`, `weights`, `sparse`, `hidden`, `wildcardProjection`, `default_language`, `language_override`, `textIndexVersion`, `2dsphereIndexVersion`, `bits`, `min`, `max`, `storageEngine`, `v`, `background` |
| `create_collection` options | `capped`, `size`, `max`, `validator`, `validationLevel`, `validationAction`, `collation`, `timeseries`, `expireAfterSeconds`, `clusteredIndex`, `changeStreamPreAndPostImages`, `indexOptionDefaults`, `storageEngine`, `viewOn`, `pipeline`, `comment` |
| `modify` | `validator`, `validationLevel`, `validationAction`, `index`, `expireAfterSeconds`, `timeseries`, `changeStreamPreAndPostImages`, `cappedSize`, `cappedMax`, `viewOn`, `pipeline`, `dryRun`, `comment` |
| `list_databases`, `database_names` | `authorizedDatabases`, `comment` |
| `list_collections`, `collection_names` | `authorizedCollections`, `comment` |
| `watch` | `startAfter`, `startAtOperationTime`, `fullDocumentBeforeChange`, `showExpandedEvents`, `fullDocument`, `comment`, `collation` |

Duplicate or unsupported keys return `Error.Argument` before the driver sends the command. Server version and operation restrictions still apply. Choose only one starting position for a change stream.

## Any other command

`Database.run_command` runs a command that has no method, and returns the raw reply. Check it for operation-specific errors such as `writeConcernError`. `Database.run_cursor_command` is for commands that answer with a cursor, and returns their documents. Both use the primary, unless their options have a `read_preference`. Use them only for trusted commands.

## Write results

- Keep the default acknowledged write concern for results and transactions. Counts, returned documents, management operations and pipelines ending in `$out` or `$merge` require acknowledgement. A failed write concern returns `Error.Write` even if the server already applied the write.
- With `w=0`, `insert_one` and `insert_many` return local IDs only. For other unacknowledged writes use `bulk_write_unacknowledged` with `w=0` outside a session. The server sends no reply, so errors such as duplicate keys are invisible.
- When a write needs several messages and stops after some went through, `Error.Write` has their counts in `result` and the reason in `interrupted`.
- Large writes validate the input before dispatch. The driver can encode documents again to bound its buffers. Keep custom encoders deterministic.
