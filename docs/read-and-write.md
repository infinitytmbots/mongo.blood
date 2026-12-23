---
title: Read and write
description: "Find, insert, update, upsert, bulk write, aggregate and index MongoDB documents from Blood, with your own structs."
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

`next` copies each document out. When you need a few fields of many large documents, `advance` and `current` read them where they are:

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

Reading one field of 20,000 documents this way took the client 0.3 ms instead of 16 ms on an Apple M5. The time for the server and the network stays the same, so ask for less with a `projection` first.

A document is gone after the next `advance`. To keep it, call `cursor.current()?.to_document()?`.

## Insert

`insert_one` returns the document's `_id`, and adds one if it has none. `insert_many` takes a list, and is far faster than many calls of `insert_one`.

## Update

```rust
fn restock(books: mongo.Collection, isbn: str) -> bool needs { mongo.Io } fails { mongo.Error } {
    let r = books.update_one(bson.doc().with("_id", isbn), bson.doc().with(r"$inc", bson.doc().with("stock", 10i32)))?
    r.matched == 1
}
```

With `upsert`, the document is added if none matches:

```rust
fn save_title(books: mongo.Collection, isbn: str, title: str) -> bool needs { mongo.Io } fails { mongo.Error } {
    let change = bson.doc().with(r"$set", bson.doc().with("title", title))
    let r = books.update_one(bson.doc().with("_id", isbn), change, mongo.UpdateOptions { upsert: true })?
    r.upserted_id is .Some(_)
}
```

An update must use operators. To replace a whole document, call `replace_one`.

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

## Aggregate

```rust
fn total_stock(books: mongo.Collection) -> i64 needs { mongo.Io } fails { mongo.Error, bson.Error } {
    let group = bson.doc().with("_id", bson.Value.Null).with("total", bson.doc().with(r"$sum", r"$stock"))
    let rows = books.aggregate([bson.doc().with(r"$group", group)])?.all<bson.Document>()?
    if rows.is_empty() { 0 } else { rows[0].get<i64>("total")? }
}
```

## Indexes

```rust
fn prepare(books: mongo.Collection) needs { mongo.Io } fails { mongo.Error } {
    let _ = books.create_index(bson.doc().with("title", 1i32))?
    let _ = books.create_index(bson.doc().with("code", 1i32), mongo.IndexOptions { unique: true, partial_filter: bson.doc().with("code", bson.doc().with(r"$exists", true)) })?
}
```

Creating an index that already exists does nothing.

## Options without a field

Options such as `collation` and `hint` go in `more`:

```rust
fn find_title(books: mongo.Collection, title: str) -> Option<Book> needs { mongo.Io } fails { mongo.Error } {
    let any_case = bson.doc().with("collation", bson.doc().with("locale", "en").with("strength", 2i32))
    books.find_one<Book>(bson.doc().with("title", title), mongo.FindOptions { more: any_case })?
}
```

| Operation | Keys that `more` accepts |
|---|---|
| `find`, `find_one` | `collation`, `hint`, `comment`, `let`, `min`, `max`, `allowDiskUse`, `returnKey`, `showRecordId`, `noCursorTimeout`, `allowPartialResults` |
| `aggregate` | `collation`, `hint`, `comment`, `let`, `allowDiskUse`, `bypassDocumentValidation` |
| Update and replace | `collation`, `hint`, `sort` |
| `find_one_and_*` | `collation`, `hint`, `comment`, `let`, `arrayFilters`, `bypassDocumentValidation` |
| `create_index` | `collation`, `weights`, `sparse`, `hidden`, `wildcardProjection` and other index settings |

Any other key is an error, so `more` can't replace a filter.

For commands without a method, use `Database.run_command`. It returns the raw reply, so check it for a `writeConcernError` yourself.
