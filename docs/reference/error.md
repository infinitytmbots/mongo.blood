---
title: Error
description: "mongo.Error in Blood: every failure in this package."
parent: Reference
nav_order: 7
---

<!-- Written by .github/scripts/api_docs.py. Change the comments in the code instead. -->

{% raw %}

# Error

<a id="error"></a>

```rust
@derive(Eq)
pub enum Error {
    /// The connection string or an option is wrong. The text never quotes the connection string.
    Config(str),
    /// This package doesn't support what was asked for.
    Unsupported(str),
    /// An argument the server would refuse or misread, such as an update without operators.
    Argument(str),
    /// The connection couldn't be opened, or broke. `sent` is true if the command may have reached
    /// the server, and so may have run. For `labels`, see Error.has_label.
    Network { address: str, reason: str, sent: bool, labels: Vec<str> = [] },
    /// Time ran out. `sent` is true if the command may have reached the server, and so may have run.
    Timeout { doing: str, sent: bool },
    /// No server that can take the operation was found in time.
    NoServer { reason: str, labels: Vec<str> = [] },
    /// The commit may have succeeded. Retry commit on the same session before doing other work.
    UnknownCommit(str),
    /// TLS refused the server, or the server refused TLS. Nothing was sent.
    Tls { address: str, reason: str },
    /// The server refused the login, or couldn't prove it knows the password itself.
    Auth(str),
    /// The server sent something that isn't valid MongoDB protocol.
    Protocol(str),
    /// The server ran the command and reported an error.
    Server(ServerError),
    /// Some documents of a write failed, or the write concern wasn't met.
    Write(WriteFailure),
    /// A document couldn't be read or written as BSON.
    Bson(bson.Error),
    /// The server accepted a write, but its returned document didn't fit the requested type.
    WriteDecode(bson.Error),
    /// The client, cursor or session was already closed, or is used in the wrong order.
    Closed(str),
}
```

Every failure in this package.

<h2 id="error-is-duplicate-key">Error.is_duplicate_key</h2>

```rust
pub fn Error.is_duplicate_key(e: Error) -> bool
```

True when a write broke a unique index, `_id` included.

<h2 id="error-code">Error.code</h2>

```rust
pub fn Error.code(e: Error) -> Option<i32>
```

The server's code, when the server reported the error.

<h2 id="error-is-outcome-unknown">Error.is_outcome_unknown</h2>

```rust
pub fn Error.is_outcome_unknown(e: Error) -> bool
```

True if a write may have happened although it failed. Check before you repeat one that must
not happen twice.

The connection broke or time ran out after the command was sent, the server was interrupted
while it worked, the write concern wasn't met, or the returned document couldn't be decoded.
Inside a transaction only the commit counts.

<h2 id="error-has-label">Error.has_label</h2>

```rust
pub fn Error.has_label(e: Error, label: str) -> bool
```

True when the driver or server attached `label`. These say what can be repeated:

- `TransientTransactionError`: the whole transaction, from `begin`.
- `UnknownTransactionCommitResult`: the commit, in the same session.
- `RetryableWriteError`: a write that the driver repeats once by itself, if there is a server and time left for it.

<h2 id="servererror">ServerError</h2>

```rust
@derive(Eq)
pub struct ServerError {
    /// MongoDB's error code, such as 13 for `Unauthorized`.
    pub code: i32,
    /// The code's name, such as `Unauthorized`. Empty if the server didn't send it.
    pub name: str,
    pub message: str,
    /// The server's `errInfo`, `keyPattern` and `keyValue` for a duplicate key, or `violations` for an
    /// index that can't become unique.
    pub details: bson.Document = bson.Document.new(),
    /// Labels such as `TransientTransactionError`.
    pub labels: Vec<str> = [],
}
```

An error the server reported for a whole command.

<h2 id="writefailure">WriteFailure</h2>

```rust
@derive(Eq)
pub struct WriteFailure {
    pub errors: Vec<WriteError>,
    /// Set when the write happened but wasn't confirmed as widely as the write concern asks.
    pub concern: Option<ServerError>,
    /// What the write did before and besides the failures.
    pub result: BulkResult,
    pub labels: Vec<str> = [],
    /// What ended a write that took several messages, after at least one of them went through.
    /// `result` counts the ones that did.
    pub interrupted: Option<Error> = .None,
}
```

The parts of a write that failed. The rest of it went through.

<h2 id="writeerror">WriteError</h2>

```rust
@derive(Eq)
pub struct WriteError {
    /// Its position in the list you passed.
    pub index: u64,
    pub code: i32,
    pub message: str,
    /// More from the server, such as the key that was a duplicate. Empty if there is none.
    pub details: bson.Document,
}
```

One document or statement that failed.

<h2 id="bulkresult">BulkResult</h2>

```rust
@derive(Eq, Show)
pub struct BulkResult {
    pub inserted: u64 = 0,
    /// Documents an update or replace found.
    pub matched: u64 = 0,
    /// Documents an update or replace changed. Lower than `matched` when some already had the new values.
    pub modified: u64 = 0,
    pub deleted: u64 = 0,
    /// Documents an upsert added, by the position of the operation that added them.
    pub upserted: Vec<Upserted> = [],
}
```

Counts from a write.

<h2 id="upserted">Upserted</h2>

```rust
@derive(Eq, Show)
pub struct Upserted {
    pub index: u64,
    pub id: bson.Value,
}
```

A document added by an upsert.

{% endraw %}
