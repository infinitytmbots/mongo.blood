---
title: Testing
description: "Test Blood code that uses MongoDB without a server: script replies with mongo.Fake, check what was sent, and simulate lost connections."
nav_order: 7
---

# Test your app without a server

`mongo.Fake` stands in for a MongoDB server. You tell it what to answer, run your code, and look at what it was asked.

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

Your code gets a real `Client`. Cursors, retries, transactions and change streams run the same code as in production, and no network is used.

{: .warning }
> The fake doesn't store documents or understand queries. It can tell you that a filter was sent, not that the filter is right. Keep a few tests against a real server for that.
>
> It always acts as a replica set. Transactions and change streams that work here still fail on a standalone server.

## Answers

`fake.reply(command, reply)` answers the next command with that name. Several replies for one command are used in order.

| Method | Command | Reply |
|---|---|---|
| `find`, `find_one` | `find` | `.Documents([..])` |
| `aggregate`, `watch` | `aggregate` | `.Documents([..])` |
| `count_documents` | `aggregate` | `.Documents([bson.doc().with("n", 5i32)])` |
| `estimated_document_count` | `count` | `.Document(bson.doc().with("n", 5i32))` |
| `distinct` | `distinct` | `.Document(bson.doc().with("values", bson.array(["a", "b"])))` |
| `insert_one`, `insert_many` | `insert` | none needed |
| `update_one`, `update_many`, `replace_one` | `update` | `.Document(bson.doc().with("n", 1i32).with("nModified", 1i32))` |
| `delete_one`, `delete_many` | `delete` | `.Document(bson.doc().with("n", 1i32))` |
| `find_one_and_*` | `findAndModify` | `.Document(bson.doc().with("value", found))` |
| later events of a change stream | `getMore` | `.Documents([..])` |

By default inserts succeed, transactions commit and change streams wait without events. For ordinary cursors, script each `getMore` reply. A missing reply fails with an error that names the command.

## Failures

These are hard to produce with a real server, and one line here:

```rust
test "a payment that may have gone through isn't repeated" {
    provide { std.sys.Host } {
        let fake = mongo.Fake.new()?
        defer fake.close()
        let payments = fake.client().collection("shop", "payments")
        // The client tries once more by itself, so it takes two lost connections.
        fake.reply("insert", .Disconnect)
        fake.reply("insert", .Disconnect)
        assert charge(payments, "order-1").starts_with("unclear")
    }
}
```

- `.Disconnect` breaks the connection after the command arrived.
- `.Error { code, message }` makes the command fail. Code 11000 is a duplicate key, and 112 a conflict that makes `with_transaction` start over.

## What was sent

`fake.sent()` lists every command, oldest first, with its `database` and the `command` document. Session ids and time limits are left out, because they differ from run to run.
