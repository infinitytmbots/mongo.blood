---
title: Collection
description: "mongo.Collection in Blood: a collection of documents."
parent: Reference
nav_order: 3
---

<!-- Written by .github/scripts/api_docs.py. Change the comments in the code instead. -->

{% raw %}

# Collection

<a id="collection"></a>

```rust
pub struct Collection {
    /// Settings that differ from the client's.
    pub options: CollectionOptions = CollectionOptions {},
    // private fields
}
```

A collection of documents.

Documents go in and come out as `bson.Document` or as your own types with
`@derive(bson.Model)`. Filters and updates are documents of typed values, so text from a user
stays text and can't turn into an operator.

<h2 id="collection-timeout-ms">Collection.timeout_ms</h2>

```rust
pub fn Collection.timeout_ms(c: Collection) -> u64
```

<h2 id="collection-find">Collection.find</h2>

```rust
pub fn Collection.find(c: Collection, filter: bson.Document, options: FindOptions = FindOptions {}) -> Cursor from { c } needs { Io } fails { Error }
```

Finds every document that matches `filter`. An empty filter matches all of them.

<h2 id="collection-find-one">Collection.find_one</h2>

```rust
pub fn Collection.find_one<T: bson.Decode>(c: Collection, filter: bson.Document, options: FindOptions = FindOptions {}) -> Option<T> from {} needs { Io } fails { Error }
```

The first document that matches, as a `T`.

<h2 id="collection-count-documents">Collection.count_documents</h2>

```rust
pub fn Collection.count_documents(c: Collection, filter: bson.Document, options: CountOptions = CountOptions {}) -> u64 needs { Io } fails { Error }
```

Counts the documents that match, by looking at each of them.

<h2 id="collection-estimated-document-count">Collection.estimated_document_count</h2>

```rust
pub fn Collection.estimated_document_count(c: Collection, options: EstimatedCountOptions = EstimatedCountOptions {}) -> u64 needs { Io } fails { Error }
```

The number of documents according to the collection's metadata. Fast, but it can be off after
a crash or on a sharded cluster.

<h2 id="collection-distinct">Collection.distinct</h2>

```rust
pub fn Collection.distinct<T: bson.Decode>(c: Collection, field: str, filter: bson.Document, options: DistinctOptions = DistinctOptions {}) -> Vec<T> from {} needs { Io } fails { Error }
```

The different values of `field` in the documents that match.

<h2 id="collection-aggregate">Collection.aggregate</h2>

```rust
pub fn Collection.aggregate(c: Collection, pipeline: Vec<bson.Document>, options: AggregateOptions = AggregateOptions {}) -> Cursor from { c } needs { Io } fails { Error }
```

Runs an aggregation pipeline.

<h2 id="collection-insert-one">Collection.insert_one</h2>

```rust
pub fn Collection.insert_one<T: bson.Encode>(c: Collection, document: T, options: InsertOptions = InsertOptions {}) -> bson.Value from {} needs { Io } fails { Error }
```

Inserts one document and returns its `_id`, which is added if the document has none.

<h2 id="collection-insert-many">Collection.insert_many</h2>

```rust
pub fn Collection.insert_many<T: bson.Encode>(c: Collection, documents: [T], options: InsertOptions = InsertOptions {}) -> Vec<bson.Value> from {} needs { Io } fails { Error }
```

Inserts documents in order and returns their `_id`s. Stops at the first that fails, with
`Error.Write`. To try all of them, turn `InsertOptions.ordered` off.

<h2 id="collection-update-one">Collection.update_one</h2>

```rust
pub fn Collection.update_one<U: bson.Encode>(c: Collection, filter: bson.Document, update: U, options: UpdateOptions = UpdateOptions {}) -> UpdateResult from {} needs { Io } fails { Error }
```

Changes the first document that matches. `update` holds operators, such as `{$set: {age: 37}}`,
or is a list of pipeline stages.

<h2 id="collection-update-many">Collection.update_many</h2>

```rust
pub fn Collection.update_many<U: bson.Encode>(c: Collection, filter: bson.Document, update: U, options: UpdateOptions = UpdateOptions {}) -> UpdateResult from {} needs { Io } fails { Error }
```

Changes every document that matches. See [`Collection.update_one`](collection.html#collection-update-one).

<h2 id="collection-replace-one">Collection.replace_one</h2>

```rust
pub fn Collection.replace_one<T: bson.Encode>(c: Collection, filter: bson.Document, replacement: T, options: UpdateOptions = UpdateOptions {}) -> UpdateResult from {} needs { Io } fails { Error }
```

Replaces everything but the `_id` of the first document that matches.

<h2 id="collection-delete-one">Collection.delete_one</h2>

```rust
pub fn Collection.delete_one(c: Collection, filter: bson.Document, options: DeleteOptions = DeleteOptions {}) -> u64 needs { Io } fails { Error }
```

Deletes the first document that matches, and returns how many were deleted.

<h2 id="collection-delete-many">Collection.delete_many</h2>

```rust
pub fn Collection.delete_many(c: Collection, filter: bson.Document, options: DeleteOptions = DeleteOptions {}) -> u64 needs { Io } fails { Error }
```

Deletes every document that matches, and returns how many. An empty filter matches all of them.

<h2 id="collection-bulk-write">Collection.bulk_write</h2>

```rust
pub fn Collection.bulk_write(c: Collection, writes: Vec<Write>, options: BulkOptions = BulkOptions {}) -> BulkResult from {} needs { Io } fails { Error }
```

Runs many writes in as few round trips as possible.

Fails with `Error.Write` if any of them failed. Its `result` counts the ones that went through.

<h2 id="collection-bulk-write-unacknowledged">Collection.bulk_write_unacknowledged</h2>

```rust
pub fn Collection.bulk_write_unacknowledged(c: Collection, writes: Vec<Write>, options: BulkOptions = BulkOptions {}) needs { Io } fails { Error }
```

Sends a batch with w=0. There is no server result, even if an individual write fails.

<h2 id="collection-find-one-and-update">Collection.find_one_and_update</h2>

```rust
pub fn Collection.find_one_and_update<T: bson.Decode, U: bson.Encode>(c: Collection, filter: bson.Document, update: U, options: FindAndModifyOptions = FindAndModifyOptions {}) -> Option<T> from {} needs { Io } fails { Error }
```

Changes the first document that matches and returns it, as it was unless `return_new` is set.
Nothing else can change it in between.

<h2 id="collection-find-one-and-replace">Collection.find_one_and_replace</h2>

```rust
pub fn Collection.find_one_and_replace<T: bson.Decode, R: bson.Encode>(c: Collection, filter: bson.Document, replacement: R, options: FindAndModifyOptions = FindAndModifyOptions {}) -> Option<T> from {} needs { Io } fails { Error }
```

Replaces the first document that matches and returns it, as it was unless `return_new` is set.

<h2 id="collection-find-one-and-delete">Collection.find_one_and_delete</h2>

```rust
pub fn Collection.find_one_and_delete<T: bson.Decode>(c: Collection, filter: bson.Document, options: FindAndModifyOptions = FindAndModifyOptions {}) -> Option<T> from {} needs { Io } fails { Error }
```

Deletes the first document that matches and returns it.

<h2 id="collection-create-index">Collection.create_index</h2>

```rust
pub fn Collection.create_index(c: Collection, keys: bson.Document, options: IndexOptions = IndexOptions {}) -> str from {} needs { Io } fails { Error }
```

Makes an index on `keys`, such as `{email: 1}`, and returns its name. Does nothing if the
same index exists.

<h2 id="collection-list-indexes">Collection.list_indexes</h2>

```rust
pub fn Collection.list_indexes(c: Collection) -> Vec<bson.Document> from {} needs { Io } fails { Error }
```

The collection's indexes, as the server describes them.

<h2 id="collection-drop-index">Collection.drop_index</h2>

```rust
pub fn Collection.drop_index(c: Collection, name: str) needs { Io } fails { Error }
```

<h2 id="collection-drop-all-indexes">Collection.drop_all_indexes</h2>

```rust
pub fn Collection.drop_all_indexes(c: Collection) needs { Io } fails { Error }
```

Drops every index but the one on `_id`, which MongoDB always keeps.

<h2 id="collection-rename">Collection.rename</h2>

```rust
pub fn Collection.rename(c: Collection, to: str, drop_target: bool = false) needs { Io } fails { Error }
```

Renames the collection within its database. `drop_target` replaces a collection that already
has the new name, and without it that is an error.

This `Collection` keeps the old name. Get another one from the database for the new name.

<h2 id="collection-modify">Collection.modify</h2>

```rust
pub fn Collection.modify(c: Collection, changes: bson.Document) needs { Io } fails { Error }
```

Changes settings of the collection or view, such as `validator`, `expireAfterSeconds` or
`index`, as MongoDB's `collMod` command names them.

<h2 id="collection-drop">Collection.drop</h2>

```rust
pub fn Collection.drop(c: Collection) needs { Io } fails { Error }
```

Deletes the collection with its documents and indexes. Does nothing if there is no such collection.

<h2 id="collection-watch">Collection.watch</h2>

```rust
pub fn Collection.watch(c: Collection, pipeline: Vec<bson.Document>, options: WatchOptions = WatchOptions {}) -> ChangeStream from { c } needs { Io } fails { Error }
```

Watches this collection. `pipeline` can filter and reshape the events, but must keep their `_id`.

<h2 id="collectionoptions">CollectionOptions</h2>

```rust
pub struct CollectionOptions {
    pub read_preference: Option<ReadPreference> = .None,
    pub read_concern: Option<str> = .None,
    pub write_concern: Option<WriteConcern> = .None,
    pub timeout_ms: Option<u64> = .None,
}
```

Settings for one collection. `.None` uses the client's.

<h2 id="findoptions">FindOptions</h2>

```rust
pub struct FindOptions {
    pub sort: bson.Document = bson.Document.new(),
    /// Fields to return, such as `{name: 1}`.
    pub projection: bson.Document = bson.Document.new(),
    pub skip: u64 = 0,
    pub limit: u64 = 0,
    /// Documents per round trip.
    pub batch_size: u32 = 0,
    /// Additional options for `find`, such as `hint` or `collation`.
    pub more: bson.Document = bson.Document.new(),
}
```

Options for [`Collection.find`](collection.html#collection-find) and [`Collection.find_one`](collection.html#collection-find-one). Empty documents and zeros mean "not set".

<h2 id="aggregateoptions">AggregateOptions</h2>

```rust
pub struct AggregateOptions {
    /// Documents per round trip.
    pub batch_size: u32 = 0,
    /// Additional options for `aggregate`, such as `allowDiskUse` or `let`.
    pub more: bson.Document = bson.Document.new(),
}
```

<h2 id="countoptions">CountOptions</h2>

```rust
pub struct CountOptions {
    pub skip: u64 = 0,
    /// Stop counting here. 0 counts all.
    pub limit: u64 = 0,
    /// Additional options: `collation`, `hint` and `comment`.
    pub more: bson.Document = bson.Document.new(),
}
```

Options for [`Collection.count_documents`](collection.html#collection-count-documents).

<h2 id="estimatedcountoptions">EstimatedCountOptions</h2>

```rust
pub struct EstimatedCountOptions {
    /// Additional options: `comment`.
    pub more: bson.Document = bson.Document.new(),
}
```

Options for [`Collection.estimated_document_count`](collection.html#collection-estimated-document-count).

<h2 id="distinctoptions">DistinctOptions</h2>

```rust
pub struct DistinctOptions {
    /// Additional options: `collation`, `comment` and, from MongoDB 7.1, `hint`.
    pub more: bson.Document = bson.Document.new(),
}
```

Options for [`Collection.distinct`](collection.html#collection-distinct).

<h2 id="insertoptions">InsertOptions</h2>

```rust
pub struct InsertOptions {
    /// Stop at the first document that fails. `false` tries all of them, in any order.
    pub ordered: bool = true,
    /// Additional options: `comment` and `bypassDocumentValidation`.
    pub more: bson.Document = bson.Document.new(),
}
```

Options for [`Collection.insert_one`](collection.html#collection-insert-one) and [`Collection.insert_many`](collection.html#collection-insert-many).

<h2 id="updateoptions">UpdateOptions</h2>

```rust
pub struct UpdateOptions {
    /// Insert a document if none matches.
    pub upsert: bool = false,
    /// Conditions for the `$[name]` placeholders of the update.
    pub array_filters: Vec<bson.Document> = [],
    /// Additional options for `update`, such as `hint`, `collation` or `comment`.
    pub more: bson.Document = bson.Document.new(),
}
```

<h2 id="deleteoptions">DeleteOptions</h2>

```rust
pub struct DeleteOptions {
    /// Additional options: `collation`, `hint`, `comment` and `let`.
    pub more: bson.Document = bson.Document.new(),
}
```

Options for [`Collection.delete_one`](collection.html#collection-delete-one) and [`Collection.delete_many`](collection.html#collection-delete-many).

<h2 id="updateresult">UpdateResult</h2>

```rust
pub struct UpdateResult {
    /// Documents that matched the filter.
    pub matched: u64,
    /// Documents that changed. Lower than `matched` when some already had the new values.
    pub modified: u64,
    /// The `_id` of the document an upsert inserted.
    pub upserted_id: Option<bson.Value>,
}
```

<h2 id="findandmodifyoptions">FindAndModifyOptions</h2>

```rust
pub struct FindAndModifyOptions {
    /// Decides which document is taken when several match.
    pub sort: bson.Document = bson.Document.new(),
    pub projection: bson.Document = bson.Document.new(),
    /// Insert a document if none matches.
    pub upsert: bool = false,
    /// Return the document as it is after the change instead of before.
    pub return_new: bool = false,
    /// Additional options for `findAndModify`, such as `hint` or `collation`.
    pub more: bson.Document = bson.Document.new(),
}
```

Options for the `find_one_and_` methods.

<h2 id="indexoptions">IndexOptions</h2>

```rust
pub struct IndexOptions {
    /// Empty for MongoDB's usual name, such as `email_1`.
    pub name: str = "",
    pub unique: bool = false,
    /// Delete documents this many seconds after the indexed date.
    pub expire_after_seconds: Option<u32> = .None,
    /// Index only the documents that match.
    pub partial_filter: bson.Document = bson.Document.new(),
    /// Additional options for `createIndexes`, such as `collation` or `weights`.
    pub more: bson.Document = bson.Document.new(),
}
```

<h2 id="write">Write</h2>

```rust
pub enum Write {
    Insert(bson.Document),
    UpdateOne {
        filter: bson.Document, update: bson.Document = bson.Document.new(), upsert: bool = false,
        pipeline: Vec<bson.Document> = [], array_filters: Vec<bson.Document> = [], more: bson.Document = bson.Document.new(),
    },
    UpdateMany {
        filter: bson.Document, update: bson.Document = bson.Document.new(), upsert: bool = false,
        pipeline: Vec<bson.Document> = [], array_filters: Vec<bson.Document> = [], more: bson.Document = bson.Document.new(),
    },
    ReplaceOne { filter: bson.Document, replacement: bson.Document, upsert: bool = false, more: bson.Document = bson.Document.new() },
    DeleteOne { filter: bson.Document, more: bson.Document = bson.Document.new() },
    DeleteMany { filter: bson.Document, more: bson.Document = bson.Document.new() },
}
```

One write of a [`Collection.bulk_write`](collection.html#collection-bulk-write).

An update has either `update`, with operators such as `$set`, or the stages of a `pipeline`.
`more` takes `collation` and `hint`, and `sort` where only one document changes.

<h2 id="bulkoptions">BulkOptions</h2>

```rust
pub struct BulkOptions {
    /// Stop at the first error. `false` tries every write, in any order.
    pub ordered: bool = true,
    /// Additional options for all writes: `comment`, `let` and `bypassDocumentValidation`. Each
    /// reaches the kinds of writes that it can apply to.
    pub more: bson.Document = bson.Document.new(),
}
```

{% endraw %}
