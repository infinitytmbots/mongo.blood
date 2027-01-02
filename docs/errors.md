---
title: Errors
description: "What each mongo.Error means in Blood, how to spot duplicate keys, and which MongoDB operations are retried."
nav_order: 6
---

# Errors

Match `mongo.Error` or call a helper such as `is_duplicate_key()`. This example uses the [Book struct](read-and-write.html) and handles a duplicate ISBN separately.

```rust
fn add_book(books: mongo.Collection, book: Book) -> str needs { mongo.Io } {
    match (try books.insert_one(book)) {
        .Ok(_) => "added",
        .Err(e) if e.is_duplicate_key() => "already there",
        .Err(e) => "failed: $e",
    }
}
```

| Error | What it means |
|---|---|
| `Config`, `Unsupported`, `Argument` | Something in your code or connection string needs fixing. Nothing was sent. |
| `Network`, `Timeout` | The connection failed or time ran out. If `sent` is true, the operation may have happened. |
| `NoServer` | No suitable server answered in time. |
| `Tls`, `Auth` | The server's certificate or the login was refused. |
| `Server` | The server reported an error. `e.code()` gives MongoDB's number for it. |
| `Write` | Some writes failed, or weren't confirmed as widely as you asked. `result` counts what went through. |
| `UnknownCommit` | A transaction may have been committed. See [Transactions](transactions.html). |
| `Bson` | A document didn't fit your type, or couldn't be written. |
| `WriteDecode` | A `find_one_and_*` write succeeded, but the returned document didn't fit your type. Don't repeat the write. |
| `Protocol` | The server sent something that isn't valid. |
| `Closed` | The session or change stream has ended. |

## Did it happen?

If MongoDB applies a write and the connection drops before the reply arrives, repeating that write can change the data twice. Check `is_outcome_unknown()` and reconcile the result before retrying.

```rust
fn charge(payments: mongo.Collection, order: str) -> str needs { mongo.Io } {
    // The order is the `_id`, so a second attempt can't charge twice.
    match (try payments.insert_one(bson.doc().with("_id", order))) {
        .Ok(_) => "charged",
        .Err(e) if e.is_duplicate_key() => "already charged",
        .Err(e) if e.is_outcome_unknown() => "unclear, check the order before you try again",
        .Err(e) => "not charged: $e",
    }
}
```

`is_outcome_unknown` is false only when the write certainly didn't happen, or when the error says exactly what did. Inside a transaction, only the commit counts.

If a batch stops partway through, inspect `Error.Write`. Its `result` counts completed writes and `interrupted` records the cause.

## Retries

The driver can retry an eligible read or acknowledged write once. Retrying a sent write requires server support. Multi-document updates and deletes are ineligible. Set `retryReads=false` or `retryWrites=false` to disable the corresponding retries. [Transactions](transactions.html) have separate retry rules.

In your own retry loop, `e.has_label(..)` says what can be repeated. The labels are those of other MongoDB drivers, also for connection errors:

| Label | What to repeat |
|---|---|
| `TransientTransactionError` | The whole transaction |
| `UnknownTransactionCommitResult` | The commit, in the same session |
| `RetryableWriteError` | Usually nothing. The driver repeats such a write once by itself, if there is a server and time left for it. Check `is_outcome_unknown()` before you do it again. |

{: .note }
> Errors from the server can contain data, such as the value of a duplicate key. Don't show them to your users.
