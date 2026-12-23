---
title: Transactions
description: "Run MongoDB transactions in Blood that commit, undo and retry by themselves, and handle an uncertain commit safely."
nav_order: 4
---

# Transactions

A transaction makes several changes happen together or not at all. It needs a replica set. Transactions on sharded clusters aren't supported yet.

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

{: .warning }
> Use the session's own collections, from `s.collection(..)`. Operations on other collections aren't part of the transaction.

## When it runs again

`with_transaction` commits if the block returns `.Ok`, and undoes everything if not. It runs the block again when another transaction got in the way or the connection broke, for up to `timeout_ms`, or two minutes.

So keep emails, payments and other effects outside the block, or they can happen twice.

A failure raised with `?` directly in the block also undoes everything, but isn't tried again. That is why the example uses `try`.

## By hand

`begin`, `commit` and `abort` do the same in steps. If a commit fails with the label `UnknownTransactionCommitResult`, it may have happened. Call `commit` again on the same session. Don't repeat the work.

```rust
fn commit_surely(session: mongo.Session) needs { mongo.Io } fails { mongo.Error } {
    let tries: u64 = 0
    loop {
        match (try session.commit()) {
            .Ok(_) => break,
            .Err(e) if tries < 5 && e.has_label("UnknownTransactionCommitResult") => tries += 1,
            .Err(e) => fail e,
        }
    }
}
```
