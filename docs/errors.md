---
title: Errors
description: "What each mongo.Error means in Blood, how to spot duplicate keys, and which MongoDB operations are retried."
nav_order: 6
---

# Errors

Everything fails with `mongo.Error`. Printing one gives a sentence for people.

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
| `Network`, `Timeout` | The operation may or may not have happened. |
| `NoServer` | No suitable server answered in time. |
| `Tls`, `Auth` | The server's certificate or the login was refused. |
| `Server` | The server reported an error. `e.code()` gives MongoDB's number for it. |
| `Write` | Some writes failed, or weren't confirmed as widely as you asked. `result` counts what went through. |
| `UnknownCommit` | A transaction may have been committed. See [Transactions](transactions.html). |
| `Bson` | A document didn't fit your type, or couldn't be written. |
| `Protocol` | The server sent something that isn't valid. |
| `Closed` | The session or change stream has ended. |

## Retries

A read, or a write to one document, is tried once more after a broken connection. The server makes sure such a write happens only once. Writes to many documents aren't repeated, because that wouldn't be safe. Turn this off with `retryReads=false` and `retryWrites=false`.

{: .note }
> Errors from the server can contain data, such as the value of a duplicate key. Don't show them to your users.
