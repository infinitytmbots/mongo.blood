# Types of mongo

<!-- Written by .github/scripts/api_docs.py. Change the code instead. -->

Options, settings, results and errors, with their defaults. In options, zeros and empty documents mean "not set".

```blood
@derive(Eq, Show)
pub enum Acknowledge {
    /// This many. 0 means the server doesn't answer at all, so errors go unseen.
    Nodes(u32),
    /// More than half of the replica set.
    Majority,
    /// A custom write concern defined on the server.
    Tag(str),
}

@derive(Eq, Hash)
pub struct Address {
    /// A host name, or an IPv4 or IPv6 address without brackets.
    pub host: str,
    pub port: u16 = 27017,
}

pub struct AggregateOptions {
    /// Documents per round trip.
    pub batch_size: u32 = 0,
    /// Additional options for `aggregate`, such as `allowDiskUse` or `let`.
    pub more: bson.Document = bson.Document.new(),
}

pub struct BulkOptions {
    /// Stop at the first error. `false` tries every write, in any order.
    pub ordered: bool = true,
    /// Additional options for all writes: `comment`, `let` and `bypassDocumentValidation`. Each
    /// reaches the kinds of writes that it can apply to.
    pub more: bson.Document = bson.Document.new(),
}

@derive(Eq, Show)
pub struct BulkResult {
    pub inserted: u64 = 0,
    /// Documents an update or replace found.
    pub matched: u64 = 0,
    /// Documents an update or replace changed. Lower than `matched` when some already had the new values.
    pub modified: u64 = 0,
    pub deleted: u64 = 0,
    /// Documents an upsert added, by the position of the operation that added them.
    pub upserted: Vec<Upserted> = [],
}

pub struct CollectionOptions {
    pub read_preference: Option<ReadPreference> = .None,
    pub read_concern: Option<str> = .None,
    pub write_concern: Option<WriteConcern> = .None,
    pub timeout_ms: Option<u64> = .None,
}

pub struct CommandOptions {
    /// Which server runs the command. `.None` is the primary, whatever the client prefers.
    pub read_preference: Option<ReadPreference> = .None,
}

@derive(Copy, Eq, Show)
pub enum Compressor { Snappy, Zlib, Zstd }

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
    /// Look at the servers again when the last look is older than this, and check on a server that
    /// takes longer than this to reply.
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

pub struct CountOptions {
    pub skip: u64 = 0,
    /// Stop counting here. 0 counts all.
    pub limit: u64 = 0,
    /// Additional options: `collation`, `hint` and `comment`.
    pub more: bson.Document = bson.Document.new(),
}

@derive(Eq)
pub struct Credentials {
    pub username: str,
    pub password: str,
    /// The database that holds the account. `""` takes it from DNS, for `mongodb+srv://` names.
    pub source: str = "admin",
    /// `.None` asks the server, and prefers SHA-256.
    pub mechanism: Option<Mechanism> = .None,
}

pub struct CursorCommandOptions {
    /// Which server runs the command. `.None` is the primary, whatever the client prefers.
    pub read_preference: Option<ReadPreference> = .None,
    /// Documents per round trip after the first one. The command has its own setting for that one.
    pub batch_size: u32 = 0,
    /// Goes along with each request for more.
    pub comment: Option<bson.Value> = .None,
}

pub struct DeleteOptions {
    /// Additional options: `collation`, `hint`, `comment` and `let`.
    pub more: bson.Document = bson.Document.new(),
}

pub struct DistinctOptions {
    /// Additional options: `collation`, `comment` and, from MongoDB 7.1, `hint`.
    pub more: bson.Document = bson.Document.new(),
}

@derive(Eq)
pub enum Error {
    /// The connection string or an option is wrong. The text never quotes the connection string.
    Config(str),
    /// This package doesn't support what was asked for.
    Unsupported(str),
    /// An argument the server would refuse or misread, such as an update without operators.
    Argument(str),
    /// The connection couldn't be opened, or broke. `sent` is true if the command may have reached
    /// the server, and so may have run. For `labels`, see Error.has_label.
    Network { address: str, reason: str, sent: bool, labels: Vec<str> = [] },
    /// Time ran out. `sent` is true if the command may have reached the server, and so may have run.
    Timeout { doing: str, sent: bool },
    /// No server that can take the operation was found in time.
    NoServer { reason: str, labels: Vec<str> = [] },
    /// The commit may have succeeded. Retry commit on the same session before doing other work.
    UnknownCommit(str),
    /// TLS refused the server, or the server refused TLS. Nothing was sent.
    Tls { address: str, reason: str },
    /// The server refused the login, or couldn't prove it knows the password itself.
    Auth(str),
    /// The server sent something that isn't valid MongoDB protocol.
    Protocol(str),
    /// The server ran the command and reported an error.
    Server(ServerError),
    /// Some documents of a write failed, or the write concern wasn't met.
    Write(WriteFailure),
    /// A document couldn't be read or written as BSON.
    Bson(bson.Error),
    /// The server accepted a write, but its returned document didn't fit the requested type.
    WriteDecode(bson.Error),
    /// The client, cursor or session was already closed, or is used in the wrong order.
    Closed(str),
}

pub struct EstimatedCountOptions {
    /// Additional options: `comment`.
    pub more: bson.Document = bson.Document.new(),
}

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

pub struct InsertOptions {
    /// Stop at the first document that fails. `false` tries all of them, in any order.
    pub ordered: bool = true,
    /// Additional options: `comment` and `bypassDocumentValidation`.
    pub more: bson.Document = bson.Document.new(),
}

pub struct ListOptions {
    /// List only what matches, such as `{name: "users"}`.
    pub filter: bson.Document = bson.Document.new(),
    /// Additional options: `comment`, and `authorizedDatabases` or `authorizedCollections`.
    pub more: bson.Document = bson.Document.new(),
}

@derive(Copy, Eq, Show)
pub enum Mechanism {
    ScramSha256,
    ScramSha1,
}

@derive(Copy, Eq, Show)
pub enum ReadMode {
    Primary,
    PrimaryPreferred,
    Secondary,
    SecondaryPreferred,
    Nearest,
}

@derive(Eq, Show)
pub struct ReadPreference {
    pub mode: ReadMode = .Primary,
    /// Sets of tags to look for, most wanted first. An empty document matches every server.
    pub tag_sets: Vec<bson.Document> = [],
}

pub struct SentCommand {
    pub database: str,
    /// The command without the parts that differ from run to run, such as session ids.
    pub command: bson.Document,
}

@derive(Eq)
pub struct ServerError {
    /// MongoDB's error code, such as 13 for `Unauthorized`.
    pub code: i32,
    /// The code's name, such as `Unauthorized`. Empty if the server didn't send it.
    pub name: str,
    pub message: str,
    /// The server's `errInfo`, `keyPattern` and `keyValue` for a duplicate key, or `violations` for an
    /// index that can't become unique.
    pub details: bson.Document = bson.Document.new(),
    /// Labels such as `TransientTransactionError`.
    pub labels: Vec<str> = [],
}

pub struct SessionOptions {
    /// For the session's transactions, unless one has its own.
    pub transaction: TransactionOptions = TransactionOptions {},
}

pub struct TransactionOptions {
    /// What the transaction's reads see, such as `snapshot` or `majority`. A collection's own read concern doesn't count.
    pub read_concern: Option<str> = .None,
    /// How widely the commit has to be confirmed. The writes before it have no write concern of their own.
    pub write_concern: Option<WriteConcern> = .None,
    /// MongoDB reads only from the primary in a transaction, so reads fail with any other mode. Without this
    /// option they use the primary, also if the client or collection prefers another server.
    pub read_preference: Option<ReadPreference> = .None,
    /// How long the server may take for the commit. 0 sets no limit.
    pub commit_timeout_ms: u64 = 0,
}

pub struct UpdateOptions {
    /// Insert a document if none matches.
    pub upsert: bool = false,
    /// Conditions for the `$[name]` placeholders of the update.
    pub array_filters: Vec<bson.Document> = [],
    /// Additional options for `update`, such as `hint`, `collation` or `comment`.
    pub more: bson.Document = bson.Document.new(),
}

pub struct UpdateResult {
    /// Documents that matched the filter.
    pub matched: u64,
    /// Documents that changed. Lower than `matched` when some already had the new values.
    pub modified: u64,
    /// The `_id` of the document an upsert inserted.
    pub upserted_id: Option<bson.Value>,
}

@derive(Eq, Show)
pub struct Upserted {
    pub index: u64,
    pub id: bson.Value,
}

pub struct WatchOptions {
    /// Carry on where another stream was: its ChangeStream.resume_token.
    pub resume_after: Option<bson.Document> = .None,
    /// Send the whole document with each update, as it is by then, and not just what changed.
    pub full_document: bool = false,
    /// Events per round trip.
    pub batch_size: u32 = 0,
    /// Additional settings, such as `startAtOperationTime`, `comment` or `collation`.
    pub more: bson.Document = bson.Document.new(),
}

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

@derive(Eq, Show)
pub struct WriteConcern {
    /// `.None` leaves it to the server, which waits for the majority since MongoDB 5.0.
    pub w: Option<Acknowledge> = .None,
    /// Wait for the on-disk journal.
    pub journal: Option<bool> = .None,
    /// Give up waiting for the other servers after this long. 0 waits forever.
    pub timeout_ms: u64 = 0,
}

@derive(Eq)
pub struct WriteError {
    /// Its position in the list you passed.
    pub index: u64,
    pub code: i32,
    pub message: str,
    /// More from the server, such as the key that was a duplicate. Empty if there is none.
    pub details: bson.Document,
}

@derive(Eq)
pub struct WriteFailure {
    pub errors: Vec<WriteError>,
    /// Set when the write happened but wasn't confirmed as widely as the write concern asks.
    pub concern: Option<ServerError>,
    /// What the write did before and besides the failures.
    pub result: BulkResult,
    pub labels: Vec<str> = [],
    /// What ended a write that took several messages, after at least one of them went through.
    /// `result` counts the ones that did.
    pub interrupted: Option<Error> = .None,
}
```
