---
title: Get started
description: "Install the MongoDB client for the Blood programming language, connect to a server, and insert and find your first document."
nav_order: 1
permalink: /
---

# mongo

This example connects to a local MongoDB server, inserts a document and reads it back with [bson](https://infinitytmbots.github.io/bson.blood/).

{: .warning }
> **Not for production yet.** The driver uses Blood 0.0.21 for TLS and cryptography. Neither has been audited.

Tests cover MongoDB 7.0 standalone servers and replica sets. Atlas, sharded clusters and other versions remain [unverified](security-and-limits.html).

## Install

Start a temporary server on loopback. Keep this terminal open while you run the example.

```sh
docker run --rm -p 127.0.0.1:27017:27017 mongo:7
```

In another terminal, put the following in `package.blood` and run `blood pkg lock`. The driver uses filesystem access for trusted certificates and SRV name server settings.

```rust
Package {
    name: "app"
    entry: "app.main"
    deps: [
        Dep { name: "bson", source: .Git { url: "https://github.com/infinitytmbots/bson.blood", tag: "v0.1.1" } }
        Dep {
            name: "mongo"
            source: .Git { url: "https://github.com/infinitytmbots/mongo.blood", tag: "v0.2.0" }
            caps: [.Clock, .Fs, .Net, .Random]
        }
    ]
    grants: [
        Grant { via: ["mongo", "tls"], caps: [.Fs] }
        Grant { via: ["mongo", "tls.io"], caps: [.Fs, .Net] }
    ]
}
```

## First program

Save this as `main.blood`. Each run inserts a document into `app.people`.

```rust
namespace app

pub fn main() fails { std.sys.IoError, mongo.Error, bson.Error } {
    provide { std.sys.Host } {
        let client = mongo.Client.connect("mongodb://localhost:27017")?
        defer client.close()
        let people = client.collection("app", "people")
        people.insert_one(bson.doc().with("name", "Ada").with("born", 1815i32))?
        let found: Option<bson.Document> = people.find_one(bson.doc().with("name", "Ada"))?
        if found is .Some(ada) { std.sys.Stdio.write_out("${ada.get<str>("name")?} was born in ${ada.get<i32>("born")?}\n")? }
    }
}
```

Run `blood run`. On an empty database it prints `Ada was born in 1815`.

## Using the client in your app

Share one [client](connect.html) across tasks. Functions that use it declare `needs { mongo.Io }`. Blood requires you to close clients, cursors, sessions and change streams. Use `defer` where you create each one.

Write MongoDB operators as raw strings like `r"$set"`. In a regular Blood string, `$name` inserts a variable.

- [Query and update documents](read-and-write.html)
- [Run a transaction](transactions.html) or [watch for changes](change-streams.html)
- [Decide whether to retry a write](errors.html)
- [Test with scripted server replies](testing.html)
- [Security and limits](security-and-limits.html) and [API reference](reference/)
