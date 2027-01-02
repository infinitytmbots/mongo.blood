---
title: Get started
description: "Install the MongoDB driver for the Blood programming language, connect to a server, and insert and find your first document."
nav_order: 1
permalink: /
---

# mongo

This example connects to a local MongoDB server, inserts a document and reads it back with [bson](https://bson.bloodpkgs.org/).

{: .warning }
> **Not for production yet.** The driver uses Blood 0.0.30 for TLS and cryptography. Neither has been audited.

Tests cover MongoDB 7.0, 8.0, 8.3 and 9.0, on standalone servers and replica sets. The driver was also tested by hand on Atlas's shared tier. Sharded clusters remain [unverified](security-and-limits.html).

## Benchmarks

{% include benchmarks.html %}

Median of five rounds against a local MongoDB server, one operation at a time. Background load varied between rounds. [Full results and methodology](https://github.com/infinitytmbots/mongo.blood/tree/main/benchmarks)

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
        Dep { name: "bson", source: .Git { url: "https://github.com/infinitytmbots/bson.blood", tag: "v0.1.6" } }
        Dep {
            name: "mongo"
            source: .Git { url: "https://github.com/infinitytmbots/mongo.blood", tag: "v0.4.0" }
            caps: [.Clock, .Fs, .Net, .Random]
        }
        Dep { name: "tls", source: .Blood, caps: [.Fs] }
    ]
    grants: [
        Grant { via: ["mongo", "tls.io"], source: .Blood, caps: [.Fs, .Net] }
    ]
}
```

## First program

Save this as `main.blood`. Each run inserts a document into `app.people`.

```rust
namespace app

pub fn main() fails { std.sys.IoError, mongo.Error, bson.Error } {
    provide { std.sys.Host, tls.Unaudited } {
        let client = mongo.Client.connect("mongodb://localhost:27017")?
        defer client.close()
        let people = client.collection("app", "people")
        people.insert_one(bson.doc().with("name", "Ada").with("born", 1815i32))?
        let found: Option<bson.Document> = people.find_one(bson.doc().with("name", "Ada"))?
        if found is .Some(ada) { std.sys.Stdio.write_out("${ada.get<str>("name")?} was born in ${ada.get<i32>("born")?}\n")? }
    }
}
```

`main` picks the TLS layer. These examples use `tls.Unaudited`, Blood's own TLS. `tls.Disabled` refuses TLS, for plaintext servers and tests. Blood also has `tls.awslc`, an early layer over AWS-LC. It is native code, so its `Dep` needs `allow_ffi: true`. Provide `tls.awslc.Sys` and `tls.awslc.Live`. The driver's TLS test passes with it, but CI doesn't run that.

Run `blood run`. On an empty database it prints `Ada was born in 1815`.

## Using the driver in your app

Share one [client](connect.html) across tasks. Functions that use it declare `needs { mongo.Io }`. Blood requires you to close clients, cursors, sessions and change streams. Use `defer` where you create each one.

Write MongoDB operators as raw strings like `r"$set"`. In a regular Blood string, `$name` inserts a variable.

- [Query and update documents](read-and-write.html)
- [Run a transaction](transactions.html) or [watch for changes](change-streams.html)
- [Decide whether to retry a write](errors.html)
- [Test with scripted server replies](testing.html)
- [Security and limits](security-and-limits.html) and [API reference](reference/)
