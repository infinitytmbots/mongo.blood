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

<h2 id="cursor-next">Cursor.next</h2>

```rust
pub fn Cursor.next<T: bson.Decode>(mut c: Cursor) -> Option<T> from {} needs { Io } fails { Error }
```

The next document as a `T`, or `.None` at the end. Ask for a `bson.Document` to get it as it is.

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
