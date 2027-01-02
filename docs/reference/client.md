---
title: Client
description: "mongo.Client in Blood: connections to a MongoDB server, replica set or sharded cluster."
parent: Reference
nav_order: 2
---

<!-- Written by .github/scripts/api_docs.py. Change the comments in the code instead. -->

{% raw %}

# Client

<a id="client"></a>

```rust
pub struct Client {
    // private fields
}
```

Connections to a MongoDB server, replica set or sharded cluster.

Make one and share it: tasks can use the same client at the same time. Close it when done.

```rust
let client = mongo.Client.connect("mongodb://localhost:27017")?
defer client.close()
let users = client.collection("app", "users")
```

<h2 id="client-connect">Client.connect</h2>

```rust
pub fn Client.connect(url: str) -> Client needs { Io } fails { Error }
```

Connects with a `mongodb://` connection string. See [`Client.connect_with`](client.html#client-connect-with).

<h2 id="client-connect-with">Client.connect_with</h2>

```rust
pub fn Client.connect_with(config: Config) -> Client needs { Io } fails { Error }
```

Connects, and checks that a server answers and accepts the login.

<h2 id="client-database">Client.database</h2>

```rust
pub fn Client.database(c: Client, name: view str) -> Database from { c }
```

A database on the server. It doesn't have to exist yet.

<h2 id="client-collection">Client.collection</h2>

```rust
pub fn Client.collection(c: Client, database: view str, name: view str) -> Collection from { c }
```

A collection on the server. It doesn't have to exist yet: the first write creates it.

<h2 id="client-list-databases">Client.list_databases</h2>

```rust
pub fn Client.list_databases(c: Client, options: ListOptions = ListOptions {}) -> Vec<bson.Document> from {} needs { Io } fails { Error }
```

The databases the login may see, as the server describes them: with their `name`, `sizeOnDisk` and `empty`.

<h2 id="client-database-names">Client.database_names</h2>

```rust
pub fn Client.database_names(c: Client, options: ListOptions = ListOptions {}) -> Vec<str> from {} needs { Io } fails { Error }
```

The names of all databases the login may see.

<h2 id="client-close">Client.close</h2>

```rust
pub fn Client.close(move c: Client) needs { Io }
```

Ends the client's sessions and closes its connections. Close cursors and sessions first.

<h2 id="client-start-session">Client.start_session</h2>

```rust
pub fn Client.start_session(c: Client, options: SessionOptions = SessionOptions {}) -> Session from { c } needs { std.sys.Clock, std.sys.Random } fails { Error }
```

Starts a session. Fails with `Error.Unsupported` if the servers have none.

<h2 id="client-watch">Client.watch</h2>

```rust
pub fn Client.watch(c: Client, pipeline: Vec<bson.Document>, options: WatchOptions = WatchOptions {}) -> ChangeStream from { c } needs { Io } fails { Error }
```

Watches every collection of every database, except `admin`, `config` and `local`. See [`Collection.watch`](collection.html#collection-watch).

{% endraw %}
