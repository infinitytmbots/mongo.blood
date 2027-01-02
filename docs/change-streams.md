---
title: Change streams
description: "Watch a MongoDB collection, database or cluster for live changes in Blood, filter events, and resume after a restart."
nav_order: 5
---

# Change streams

`watch` reports changes to a collection, a database or the whole cluster as they happen. It needs a replica set or a sharded cluster.

```rust
fn next_sale(client: mongo.Client, after: Option<bson.Document>) -> Option<bson.Document> needs { mongo.Io } fails { mongo.Error } {
    let sales = client.collection("shop", "sales")
    let stream = sales.watch([], mongo.WatchOptions { resume_after: after.clone() })?
    defer stream.close()
    // Waits up to five seconds. An app would call this in a loop.
    stream.next<bson.Document>(5_000)?
}
```

`.None` means no event arrived during the wait. For a resumable error, `next` attempts to reopen the cursor once in that call. If that fails, the caller receives the error.

`client.watch` covers all databases but `admin`, `config` and `local`. The login needs the right to watch all of them.

```rust
fn next_anywhere(client: mongo.Client) -> Option<bson.Document> needs { mongo.Io } fails { mongo.Error } {
    let stream = client.watch([])?
    defer stream.close()
    stream.next<bson.Document>(5_000)?
}
```

## Choose what to see

The first argument is a pipeline. It can filter and reshape events, but must keep their `_id`.

```rust
fn count_new(books: mongo.Collection, wait_ms: u64) -> u64 needs { mongo.Io } fails { mongo.Error } {
    let only_new = bson.doc().with(r"$match", bson.doc().with("operationType", "insert"))
    let stream = books.watch([only_new], mongo.WatchOptions { full_document: true })?
    defer stream.close()
    let n: u64 = 0
    while stream.next<bson.Document>(wait_ms)? is .Some(_) { n += 1 }
    n
}
```

`full_document` adds the whole document to update events, as it is by then.

## Carry on after a restart

Save `stream.resume_token()` once you have dealt with an event, and pass it as `resume_after` next time. If your program stops before it saves, it sees that event again, so handling one twice should do no harm.

A typed decode failure leaves the event queued and the checkpoint unchanged. Read it with `next<bson.Document>` to inspect it. An empty batch can advance the checkpoint without delivering an event.

When the collection is dropped or renamed, the stream ends and `next` fails with `Error.Closed`.
