---
title: Config
description: "mongo.Config in Blood: everything a Client can be told."
parent: Reference
nav_order: 4
---

<!-- Written by .github/scripts/api_docs.py. Change the comments in the code instead. -->

{% raw %}

# Config

<a id="config"></a>

```rust
pub struct Config {
    /// Servers to start from. The rest of a replica set is found through them.
    pub hosts: Vec<Address>,
    /// The name in a `mongodb+srv://` string. Its DNS records supply `hosts`.
    pub srv_name: str = "",
    /// Account to log in with.
    pub credentials: Option<Credentials> = .None,
    /// Database named in the connection string, or `""`.
    pub database: str = "",
    /// Name the replica set must have. Setting it turns on discovery from a single host.
    pub replica_set: str = "",
    /// Talk to exactly one server and don't look for others.
    pub direct: bool = false,
    pub tls: bool = false,
    /// PEM file with the certificate authorities to trust instead of the system's.
    pub tls_ca_file: str = "",
    /// Ways to compress messages, best first. The first one the server knows is used. Empty turns
    /// compression off.
    pub compressors: Vec<Compressor> = [],
    /// How hard zlib tries, from 0 to 9.
    pub zlib_level: u8 = 6,
    /// Shown in the server's logs.
    pub app_name: str = "",
    /// Limit for opening one connection, with TLS and login.
    pub connect_timeout_ms: u64 = 10_000,
    /// Limit for finding a server that can take an operation.
    pub server_selection_timeout_ms: u64 = 30_000,
    /// Limit for each whole operation. 0 means none.
    pub timeout_ms: u64 = 0,
    /// Most connections to one server. 0 means no limit.
    pub max_pool_size: u64 = 100,
    /// Close a connection that was idle this long. 0 keeps them.
    pub max_idle_time_ms: u64 = 0,
    /// Look at the servers again when the last look is older than this.
    pub heartbeat_ms: u64 = 10_000,
    /// Servers this much slower than the fastest still share the reads.
    pub local_threshold_ms: u64 = 15,
    pub read_preference: ReadPreference = ReadPreference {},
    /// Read concern level, such as `majority`. `""` leaves it to the server.
    pub read_concern: str = "",
    pub write_concern: WriteConcern = WriteConcern {},
    /// Try a write once more after a network error, when the servers can tell it's the same write.
    pub retry_writes: bool = true,
    /// Try a read once more after a network error.
    pub retry_reads: bool = true,
    /// Problems in the connection string that didn't stop it from working.
    pub warnings: Vec<str> = [],
}
```

Everything a [`Client`](client.html#client) can be told. Every field but `hosts` has a default.

<h2 id="config-from-url">Config.from_url</h2>

```rust
pub fn Config.from_url(url: str) -> Config from {} fails { Error }
```

Reads a connection string.

Unknown options and invalid values are skipped and noted in `warnings`, as MongoDB's
specification asks, unless they would have turned TLS on. Options that weaken or change security in a way this package can't provide
fail with `Error.Unsupported` instead.

<h2 id="config-validate">Config.validate</h2>

```rust
pub fn Config.validate(c: Config) fails { Error }
```

Checks settings against each other. [`Client.connect_with`](client.html#client-connect-with) does this for you.

<h2 id="mechanism">Mechanism</h2>

```rust
@derive(Copy, Eq, Show)
pub enum Mechanism {
    ScramSha256,
    ScramSha1,
}
```

How to prove the password.

<h2 id="credentials">Credentials</h2>

```rust
@derive(Eq)
pub struct Credentials {
    pub username: str,
    pub password: str,
    /// The database that holds the account. `""` takes it from DNS, for `mongodb+srv://` names.
    pub source: str = "admin",
    /// `.None` asks the server, and prefers SHA-256.
    pub mechanism: Option<Mechanism> = .None,
}
```

A name and password. Printing one hides both.

<h2 id="compressor">Compressor</h2>

```rust
@derive(Copy, Eq, Show)
pub enum Compressor { Snappy, Zlib, Zstd }
```

A way to compress messages. Snappy is the fastest, and zstd usually makes the smallest.

<h2 id="readmode">ReadMode</h2>

```rust
@derive(Copy, Eq, Show)
pub enum ReadMode {
    Primary,
    PrimaryPreferred,
    Secondary,
    SecondaryPreferred,
    Nearest,
}
```

Which servers of a replica set may answer reads.

<h2 id="readpreference">ReadPreference</h2>

```rust
@derive(Eq, Show)
pub struct ReadPreference {
    pub mode: ReadMode = .Primary,
    /// Sets of tags to look for, most wanted first. An empty document matches every server.
    pub tag_sets: Vec<bson.Document> = [],
}
```

<h2 id="acknowledge">Acknowledge</h2>

```rust
@derive(Eq, Show)
pub enum Acknowledge {
    /// This many. 0 means the server doesn't answer at all, so errors go unseen.
    Nodes(u32),
    /// More than half of the replica set.
    Majority,
    /// A custom write concern defined on the server.
    Tag(str),
}
```

How many servers must confirm a write.

<h2 id="writeconcern">WriteConcern</h2>

```rust
@derive(Eq, Show)
pub struct WriteConcern {
    /// `.None` leaves it to the server, which waits for the majority since MongoDB 5.0.
    pub w: Option<Acknowledge> = .None,
    /// Wait for the on-disk journal.
    pub journal: Option<bool> = .None,
    /// Give up waiting for the other servers after this long. 0 waits forever.
    pub timeout_ms: u64 = 0,
}
```

How safely a write must be stored before it counts as done.

<h2 id="address-parse">Address.parse</h2>

```rust
pub fn Address.parse(text: str) -> Address from {} fails { Error }
```

Reads `host`, `host:port` or `[::1]:port`.

<h2 id="address">Address</h2>

```rust
@derive(Eq, Hash)
pub struct Address {
    /// A host name, or an IPv4 or IPv6 address without brackets.
    pub host: str,
    pub port: u16 = 27017,
}
```

One server.

{% endraw %}
