---
title: Transactions
description: "Run a MongoDB transaction in Blood and distinguish a retry of the whole transaction from a retry of its commit."
nav_order: 4
---

# Transactions

This example decrements the stock count and records the sale in one transaction. The driver requires a replica set and does not support transactions on sharded clusters.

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

`with_transaction` commits when the block returns `.Ok`. The example uses `try sell(s, isbn)` so the driver can retry the block after a transient transaction error or a broken connection during the body. A failure raised directly with `?` aborts the attempt and propagates to the caller.

All attempts share the client's `timeout_ms`, or two minutes by default. If the commit result is uncertain, the driver retries only the commit. Keep emails and other external side effects outside the transaction block because the block can run more than once.

## Manual transactions

Use `begin`, `commit` and `abort` for explicit control. A nested `begin` fails and leaves the outer transaction open. If a commit fails with the label `UnknownTransactionCommitResult`, retry `commit` on the same session before starting other work. Replaying the entire sale could decrement stock twice.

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
