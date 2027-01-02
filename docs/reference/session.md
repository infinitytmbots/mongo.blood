---
title: Session
description: "mongo.Session in Blood: operations that see each other's effects, and that can form a transaction."
parent: Reference
nav_order: 9
---

<!-- Written by .github/scripts/api_docs.py. Change the comments in the code instead. -->

{% raw %}

# Session

<a id="session"></a>

```rust
pub struct Session {
    // private fields
}
```

Operations that see each other's effects, and that can form a transaction.

Use the collections that [`Session.collection`](session.html#session-collection) returns: operations on other collections
aren't part of the session. A session serves one task at a time.

<h2 id="session-database">Session.database</h2>

```rust
pub fn Session.database(s: Session, name: view str) -> Database from { s }
```

A database whose operations are part of this session.

<h2 id="session-collection">Session.collection</h2>

```rust
pub fn Session.collection(s: Session, database: view str, name: view str) -> Collection from { s }
```

A collection whose operations are part of this session.

<h2 id="session-begin">Session.begin</h2>

```rust
pub fn Session.begin(s: Session, options: TransactionOptions = TransactionOptions {}) fails { Error }
```

Begins a transaction. It needs a replica set, and ends with [`Session.commit`](session.html#session-commit) or [`Session.abort`](session.html#session-abort).

<h2 id="session-commit">Session.commit</h2>

```rust
pub fn Session.commit(s: Session) needs { Io } fails { Error }
```

Makes everything in the transaction happen at once.

If the result has the UnknownTransactionCommitResult label, retry commit on this session
before starting another operation. The server recognizes the same transaction number.

<h2 id="session-abort">Session.abort</h2>

```rust
pub fn Session.abort(s: Session) needs { Io }
```

Undoes everything in the transaction. Errors don't matter: the server gives up on a
transaction by itself when nothing more is heard of it.

<h2 id="session-close">Session.close</h2>

```rust
pub fn Session.close(move s: Session) needs { Io }
```

Ends the session, aborting a transaction that is still open.

<h2 id="session-with-transaction">Session.with_transaction</h2>

```rust
pub fn Session.with_transaction<T>(s: Session, options: TransactionOptions = TransactionOptions {}, body: |Session| -> Result<T, Error> from { body } fails E) -> T needs { Io } fails { Error, E }
```

Runs `body` in a transaction: commits if it returns `.Ok`, and undoes everything if not.

When the server asks for it, or a connection breaks, `body` runs again from the start, for up to
two minutes or the client's `timeout_ms`. So it should do nothing outside the database that can't
be repeated. Use `try` on a function that takes the session:

```rust
let session = client.start_session()?
defer session.close()
let order = session.with_transaction { s => try place_order(s, cart) }?
```

A failure raised with `?` directly in the block undoes everything too, but isn't tried again.

Options go before the block: `session.with_transaction(options) { s => .. }`.

<h2 id="transactionoptions">TransactionOptions</h2>

```rust
pub struct TransactionOptions {
    /// What the transaction's reads see, such as `snapshot` or `majority`. A collection's own read concern doesn't count.
    pub read_concern: Option<str> = .None,
    /// How widely the commit has to be confirmed. The writes before it have no write concern of their own.
    pub write_concern: Option<WriteConcern> = .None,
    /// MongoDB reads only from the primary in a transaction, so reads fail with any other mode. Without this
    /// option they use the primary, also if the client or collection prefers another server.
    pub read_preference: Option<ReadPreference> = .None,
    /// How long the server may take for the commit. 0 sets no limit.
    pub commit_timeout_ms: u64 = 0,
}
```

Options of a transaction. What is left out comes from the session's [`SessionOptions`](session.html#sessionoptions), and then from the client.

<h2 id="sessionoptions">SessionOptions</h2>

```rust
pub struct SessionOptions {
    /// For the session's transactions, unless one has its own.
    pub transaction: TransactionOptions = TransactionOptions {},
}
```

Options for [`Client.start_session`](client.html#client-start-session).

{% endraw %}
