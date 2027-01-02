---
title: Database
description: "Reference for mongo in Blood: Database.collection, Database.create_collection, Database.run_command, Database.list_collections, Database.collection_names, Database.drop."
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
pub fn Database.run_command(d: Database, body: bson.Document) -> bson.Document from {} needs { Io } fails { Error }
```

Runs any command on the primary and returns its reply.

This is the way to everything that has no method of its own. The command's name must be the
document's first field.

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

{% endraw %}
