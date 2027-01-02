---
title: ChangeStream
description: "mongo.ChangeStream in Blood: changes to a collection, a database or the whole cluster, as documents in MongoDB's change event format."
parent: Reference
nav_order: 1
---

<!-- Written by .github/scripts/api_docs.py. Change the comments in the code instead. -->

{% raw %}

# ChangeStream

<a id="changestream"></a>

```rust
pub linear struct ChangeStream {
    // private fields
}
```

Changes to a collection, a database or the whole cluster, as documents in MongoDB's change event format.

After a broken connection or a new primary, the stream carries on where it was. It needs a
replica set or a sharded cluster.

```rust
let stream = orders.watch([])?
defer stream.close()
while running() {
    if stream.next<bson.Document>(1_000)? is .Some(event) { handle(event) }
}
```

<h2 id="changestream-next">ChangeStream.next</h2>

```rust
pub fn ChangeStream.next<T: bson.Decode>(mut s: ChangeStream, wait_ms: u64) -> Option<T> from {} needs { Io } fails { Error }
```

The next change as a `T`, waiting up to `wait_ms` for one. `.None` means nothing happened.

Fails with `Error.Closed` once the server has ended the stream, which it does when the
collection is dropped or renamed. If typed decoding fails, the event remains queued and
the checkpoint stays put. Use `next<bson.Document>` to read the event as a document.

<h2 id="changestream-resume-token">ChangeStream.resume_token</h2>

```rust
pub fn ChangeStream.resume_token(s: ChangeStream) -> Option<bson.Document> from {}
```

Where the stream is now. Save it to carry on later, even in another process, with
`WatchOptions.resume_after`.

<h2 id="changestream-close">ChangeStream.close</h2>

```rust
pub fn ChangeStream.close(move s: ChangeStream) needs { Io }
```

Tells the server that no more changes are wanted.

<h2 id="watchoptions">WatchOptions</h2>

```rust
pub struct WatchOptions {
    /// Carry on where another stream was: its ChangeStream.resume_token.
    pub resume_after: Option<bson.Document> = .None,
    /// Send the whole document with each update, as it is by then, and not just what changed.
    pub full_document: bool = false,
    /// Events per round trip.
    pub batch_size: u32 = 0,
    /// Additional settings, such as `startAtOperationTime`, `comment` or `collation`.
    pub more: bson.Document = bson.Document.new(),
}
```

Options for `watch`.

{% endraw %}
