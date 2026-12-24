---
title: Connect
description: "Connect Blood to MongoDB: connection strings, TLS, connection pooling, time limits, compression and every supported option."
nav_order: 2
---

# Connect

`Client.connect` checks that a server answers and, if you supply credentials, that the login succeeds.

```text
mongodb://localhost:27017
mongodb://user:password@db.example.com/shop?tls=true
mongodb://a.example.com,b.example.com,c.example.com/?replicaSet=rs0&tls=true
mongodb+srv://user:password@cluster.example.com/shop
```

Percent-encode characters such as `@`, `:` and `/` in the password. For example, write `p@ss` as `p%40ss`.

{: .warning }
> `mongodb://` is plain text unless you add `tls=true`. `mongodb+srv://` uses TLS by default.

## One client for the whole app

Create one client and share its connection pool across tasks. Here each task counts documents in a different collection.

```rust
fn count_all(client: mongo.Client, names: Vec<str>) -> Vec<Result<u64, mongo.Error>> needs { mongo.Io, std.tasks.Tasks } {
    std.tasks.par_map(names, { name => try client.collection("shop", name).count_documents(bson.doc()) })
}
```

## Settings in code

Read a connection string into a `Config`, change it, and connect.

```rust
fn connect_carefully(url: str) -> mongo.Client needs { mongo.Io } fails { mongo.Error } {
    let config = mongo.Config.from_url(url)?
    config.app_name = "checkout"
    config.timeout_ms = 5_000
    config.compressors = [.Zstd]
    mongo.Client.connect_with(config)?
}
```

Set `timeout_ms`. Without it, an operation can wait for as long as the server stays silent.

## Options

| Option | Default | Purpose |
|---|---|---|
| `tls`, `tlsCAFile` | off for `mongodb://`, on for `mongodb+srv://`, system CAs | enable TLS and optionally select a PEM trust file |
| `authSource`, `authMechanism` | the database in the URL or `admin`, strongest offered | `SCRAM-SHA-256` or `SCRAM-SHA-1` |
| `replicaSet`, `directConnection` | | require this set, or use exactly this server |
| `maxPoolSize`, `maxIdleTimeMS` | 100, no limit | connections per server |
| `timeoutMS` | no limit | deadline for one operation including retries, or for one cursor batch |
| `connectTimeoutMS`, `serverSelectionTimeoutMS` | 10 s, 30 s | limits for connecting to a host and selecting a server |
| `readPreference`, `readPreferenceTags`, `readConcernLevel` | `primary` | |
| `w`, `journal`, `wTimeoutMS` | the server's | write concern |
| `retryReads`, `retryWrites` | on | retry eligible operations once |
| `compressors`, `zlibCompressionLevel` | off, 6 | `zstd`, `snappy` or `zlib`, best first, separated by commas |
| `appName` | | shown in the server's logs |

Unknown options don't stop the connection. They are listed in `Config.warnings`.
