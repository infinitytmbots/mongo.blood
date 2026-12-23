---
title: Cursor
description: "mongo.Cursor in Blood: the documents a query found, fetched a batch at a time."
parent: Reference
nav_order: 5
---

<!-- Written by .github/scripts/api_docs.py. Change the comments in the code instead. -->

{% raw %}

# Cursor

<a id="cursor"></a>

```rust
pub linear struct Cursor {
    // private fields
}
```

The documents a query found, fetched a batch at a time.

```rust
let cursor = users.find(bson.doc())?
defer cursor.close()
while cursor.next<User>()? is .Some(user) { greet(user) }
```

Results stay in the bytes they arrived in until you ask for them. When you need only a few
fields of large documents, read them in place:

```rust
while cursor.advance()? {
    if cursor.current()?.get("total")? is .Some(total) { sum += total.as_i64() ?? 0 }
}
```

<h2 id="cursor-next">Cursor.next</h2>

```rust
pub fn Cursor.next<T: bson.Decode>(mut c: Cursor) -> Option<T> from {} needs { Io } fails { Error }
```

The next document as a `T`, or `.None` at the end. Ask for a `bson.Document` to get it as it is.

<h2 id="cursor-advance">Cursor.advance</h2>

```rust
pub fn Cursor.advance(mut c: Cursor) -> bool needs { Io } fails { Error }
```

Moves to the next document, fetching more if needed. `false` means there are no more.

<h2 id="cursor-current">Cursor.current</h2>

```rust
pub fn Cursor.current(c: Cursor) -> bson.RawDocument from { c } fails { Error }
```

The document that [`Cursor.advance`](cursor.html#cursor-advance) moved to, in place. Nothing is copied, and only the fields
you look at are checked. It is gone after the next `advance`.

<h2 id="cursor-all">Cursor.all</h2>

```rust
pub fn Cursor.all<T: bson.Decode>(move c: Cursor) -> Vec<T> from {} needs { Io } fails { Error }
```

Reads everything that is left into a list and closes the cursor.

<h2 id="cursor-close">Cursor.close</h2>

```rust
pub fn Cursor.close(move c: Cursor) needs { Io }
```

Tells the server that the rest isn't needed.

{% endraw %}
