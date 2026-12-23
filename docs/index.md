---
title: Get started
description: "Install the MongoDB client for the Blood programming language, connect to a server, and insert and find your first document."
nav_order: 1
permalink: /
---

# mongo

A MongoDB client for the [Blood](https://blood-lang.org) programming language. It connects to servers and replica sets, and reads and writes documents as [bson](https://infinitytmbots.github.io/bson.blood/) or as your own structs.

{: .warning }
> Not for production yet. Blood is early pre-alpha, and its cryptography and TLS, which this package relies on, are unaudited.
> This version is built and tested with Blood 0.0.19 and MongoDB 7.0.

## Install

Start a server to try things out:

```sh
docker run --rm -p 127.0.0.1:27017:27017 mongo:7
```

Put this in your `package.blood`, then run `blood pkg lock`. The `caps` and `grants` let the client use the network.

```rust
Package {
    name: "app"
    entry: "app.main"
    deps: [
        Dep { name: "bson", source: .Git { url: "https://github.com/infinitytmbots/bson.blood", tag: "v0.1.0" } }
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

It prints `Ada was born in 1815`.

## Three things to know

- Functions that use the client declare `needs { mongo.Io }`.
- Write operators as `r"$set"`. In an ordinary Blood string, `$name` inserts a variable.
- Clients, cursors, sessions and change streams must be closed. Forgetting is a compile error, and `defer x.close()` takes care of it.

## Where next

- [Connect](connect.html): connection strings, TLS and settings
- [Read and write](read-and-write.html): queries, updates, structs and indexes
- [Transactions](transactions.html)
- [Change streams](change-streams.html): live updates
- [Errors](errors.html)
- [Testing](testing.html): test your app without a server
- [Security and limits](security-and-limits.html): read this before you deploy
- [Reference](reference/): every public function and type
