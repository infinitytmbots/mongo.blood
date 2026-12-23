---
title: Fake
description: "mongo.Fake in Blood: a server that answers what you tell it to, and remembers what it was asked."
parent: Reference
nav_order: 8
---

<!-- Written by .github/scripts/api_docs.py. Change the comments in the code instead. -->

{% raw %}

# Fake

<a id="fake"></a>

```rust
pub struct Fake {
    // private fields
}
```

A server that answers what you tell it to, and remembers what it was asked. It needs no network
and no MongoDB.

Your code gets a real [`Client`](client.html#client), so cursors, retries and transactions behave as they do in
production. The fake doesn't store documents or understand queries: it can't tell you if a
filter is right, only that it was sent. It always acts as a replica set, so transactions and
change streams work here even if your server is a standalone one that refuses them.

```rust
let fake = mongo.Fake.new()?
defer fake.close()
fake.reply("find", .Documents([bson.doc().with("name", "Rex")]))
assert greet_pet(fake.client(), 7)? == "Hello, Rex"
assert fake.sent()[0].name() == "find"
```

By default inserts succeed, transactions commit and change streams wait without events.
An ordinary cursor needs a reply for each `getMore`.

<h2 id="fake-new">Fake.new</h2>

```rust
pub fn Fake.new() -> Fake needs { Io } fails { Error }
```

Starts a fake server, with a client that is connected to it.

<h2 id="fake-client">Fake.client</h2>

```rust
pub fn Fake.client(f: Fake) -> view Client from { f }
```

The client to hand to the code under test.

<h2 id="fake-reply">Fake.reply</h2>

```rust
pub fn Fake.reply(f: Fake, command: str, move reply: FakeReply)
```

Sets the answer to the next `command` that has none yet, such as `find` or `update`. Several
answers for the same command are used in order.

<h2 id="fake-sent">Fake.sent</h2>

```rust
pub fn Fake.sent(f: Fake) -> Vec<SentCommand>
```

Every command so far, oldest first. Handshakes and clean-up aren't included.

<h2 id="fake-close">Fake.close</h2>

```rust
pub fn Fake.close(move f: Fake) needs { Io }
```

<h2 id="fakereply">FakeReply</h2>

```rust
pub enum FakeReply {
    /// Results of `find`, `aggregate` or `getMore`.
    Documents(Vec<bson.Document>),
    /// Any other reply, as MongoDB would send it. `ok: 1` is added.
    Document(bson.Document),
    /// The command fails. Code 11000 on an insert or update is reported as a duplicate key.
    Error { code: i32, message: str },
    /// The connection breaks after the command arrived, so its sender can't tell if it ran.
    Disconnect,
}
```

What a [`Fake`](fake.html#fake) answers to one command.

<h2 id="sentcommand-name">SentCommand.name</h2>

```rust
pub fn SentCommand.name(s: SentCommand) -> str
```

The command's name, such as `find` or `insert`.

<h2 id="sentcommand">SentCommand</h2>

```rust
pub struct SentCommand {
    pub database: str,
    /// The command without the parts that differ from run to run, such as session ids.
    pub command: bson.Document,
}
```

A command that a [`Fake`](fake.html#fake) received.

{% endraw %}
