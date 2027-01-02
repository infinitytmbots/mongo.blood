---
title: Database
description: "Reference for mongo in Blood: Database.collection, Database.create_collection, Database.run_command, Database.run_cursor_command, Database.aggregate, Database.list_collections."
parent: Reference
nav_order: 6
---

<!-- Written by .github/scripts/api_docs.py. Change the comments in the code instead. -->

{% raw %}

# Database

<a id="database"></a>

```rust
pub struct Database {
    // private fields
}
```

<h2 id="database-collection">Database.collection</h2>

```rust
pub fn Database.collection(d: Database, name: view str) -> Collection from { d }
```

<h2 id="database-create-collection">Database.create_collection</h2>

```rust
pub fn Database.create_collection(d: Database, name: view str, options: bson.Document = bson.Document.new()) needs { Io } fails { Error }
```

Creates a collection with settings, such as `{capped: true, size: 1048576}`, `validator` or
`timeseries`. Without settings there is no need: the first write creates it.

<h2 id="database-run-command">Database.run_command</h2>

```rust
pub fn Database.run_command(d: Database, body: bson.Document, options: CommandOptions = CommandOptions {}) -> bson.Document from {} needs { Io } fails { Error }
```

Runs any command and returns its reply.

This is the way to everything that has no method of its own. The command's name must be the
document's first field. It runs on the primary, unless the options say otherwise.

<h2 id="database-run-cursor-command">Database.run_cursor_command</h2>

```rust
pub fn Database.run_cursor_command(d: Database, body: bson.Document, options: CursorCommandOptions = CursorCommandOptions {}) -> Cursor from { d } needs { Io } fails { Error }
```

Runs any command that answers with a cursor, and returns its results.

The command's name must be the document's first field. Fails with `Error.Protocol` if the
command worked but has no cursor.

<h2 id="database-aggregate">Database.aggregate</h2>

```rust
pub fn Database.aggregate(d: Database, pipeline: Vec<bson.Document>, options: AggregateOptions = AggregateOptions {}) -> Cursor from { d } needs { Io } fails { Error }
```

Runs an aggregation pipeline that starts without a collection, such as with `$documents`, or
with `$currentOp` in the database `admin`. See [`Collection.aggregate`](collection.html#collection-aggregate).

<h2 id="database-list-collections">Database.list_collections</h2>

```rust
pub fn Database.list_collections(d: Database, options: ListOptions = ListOptions {}) -> Vec<bson.Document> from {} needs { Io } fails { Error }
```

The database's collections and views, as the server describes them: with their `name`, `type`,
`options` and `info`.

<h2 id="database-collection-names">Database.collection_names</h2>

```rust
pub fn Database.collection_names(d: Database, options: ListOptions = ListOptions {}) -> Vec<str> from {} needs { Io } fails { Error }
```

The names of the database's collections and views.

<h2 id="database-drop">Database.drop</h2>

```rust
pub fn Database.drop(d: Database) needs { Io } fails { Error }
```

Deletes the database and everything in it.

<h2 id="database-watch">Database.watch</h2>

```rust
pub fn Database.watch(d: Database, pipeline: Vec<bson.Document>, options: WatchOptions = WatchOptions {}) -> ChangeStream from { d } needs { Io } fails { Error }
```

Watches every collection of this database. See [`Collection.watch`](collection.html#collection-watch).

<h2 id="listoptions">ListOptions</h2>

```rust
pub struct ListOptions {
    /// List only what matches, such as `{name: "users"}`.
    pub filter: bson.Document = bson.Document.new(),
    /// Additional options: `comment`, and `authorizedDatabases` or `authorizedCollections`.
    pub more: bson.Document = bson.Document.new(),
}
```

Options for [`Client.list_databases`](client.html#client-list-databases), [`Database.list_collections`](database.html#database-list-collections) and the methods that return only names.

<h2 id="commandoptions">CommandOptions</h2>

```rust
pub struct CommandOptions {
    /// Which server runs the command. `.None` is the primary, whatever the client prefers.
    pub read_preference: Option<ReadPreference> = .None,
}
```

Options for [`Database.run_command`](database.html#database-run-command).

<h2 id="cursorcommandoptions">CursorCommandOptions</h2>

```rust
pub struct CursorCommandOptions {
    /// Which server runs the command. `.None` is the primary, whatever the client prefers.
    pub read_preference: Option<ReadPreference> = .None,
    /// Documents per round trip after the first one. The command has its own setting for that one.
    pub batch_size: u32 = 0,
    /// Goes along with each request for more.
    pub comment: Option<bson.Value> = .None,
}
```

Options for [`Database.run_cursor_command`](database.html#database-run-cursor-command).

{% endraw %}
