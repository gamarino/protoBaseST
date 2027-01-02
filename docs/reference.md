# Reference

Every public class and message of protoBaseST, grouped as the design spec groups them (section
5.1). The names are `proto_db`'s (`proto_db` at `v2.0.0rc4`, at format 4) with the prefix `PB` and Smalltalk
camelCase; the first table says which is which. This file lists what exists in `src/protobase/`;
a message that is not here is not public. Names that start with an underscore (`_saveInto:`,
`_currentRoot`) are the implementation's, used by the tests, and may change.

Two rules hold for everything below, and the README states them in boxes:

- **Every collection message answers a new version**; the receiver never changes. `add:`,
  `remove:` and `removeAt:` do not mean what Pharo's do.
- **`PBList` positions are zero-based.**

Conventions: a *name* (root, mutable cell, attribute) is a `String`; a `Symbol` is accepted for a
name, since on disk a name is always a string. A timeout or backoff is a SmallInteger of
milliseconds. `Integer` arguments that must be positions or counts and are not are
`PBValidationError`. "Answers a new version" means a new atom with its own oid.

Contents:
[Mapping](#mapping-from-proto_db) |
[Space and databases](#space-and-databases) |
[Transactions](#transactions) |
[Mutable objects](#mutable-objects) |
[Records](#records) |
[Collections](#collections) |
[Values](#values) |
[Errors](#errors) |
[Lower layers](#lower-layers) |
[Indexed queries (0.3.0)](#indexed-queries-030) |
[Vector search (0.4.0)](#vector-search-040) |
[The module and its files](#the-module-and-its-files)

## Mapping from `proto_db`

| `proto_db` | protoBaseST |
|---|---|
| `ObjectSpace`, `FileStorage`, `Database` | `PBObjectSpace`, `PBFileStorage`, `PBDatabase` |
| `Transaction`, `Snapshot`, `HistoryEntry` | `PBTransaction`, `PBSnapshot`, `PBHistoryEntry` |
| `DBObject`, `MutableObject` | `PBObject`, `PBMutableObject` |
| `List`, `Dictionary`, `HashDictionary` | `PBList`, `PBDictionary`, `PBHashDictionary` |
| `Set`, `CountedSet`, `RepeatedKeysDictionary` | `PBSet`, `PBCountedSet`, `PBRepeatedKeysDictionary` |
| `EqualityIndex`, `RangeIndex`, `VectorIndex` | `PBEqualityIndex`, `PBRangeIndex`, `PBVectorIndex` (maintained since 0.4.0's V3; its collections written since V5) |
| `FrozenList`, `FrozenDict`, `MISSING`, a Python tuple | `PBFrozenList`, `PBFrozenDict`, `PBMissing`, `PBTuple` |
| `OpaqueAtom` | `PBOpaqueAtom` |
| `Proto...Error` | `PB...Error` |

Python keyword arguments become keyword parts (`with_(paid_on=d)` is `with: 'paidOn' value: d`).
There is no `asOf:`: `proto_db` has none either ([tutorial/erp.md](tutorial/erp.md), section 12).

## Space and databases

### PBObjectSpace

A directory holding databases, and the process-wide registry of record classes. One round
runner actor per space (`PBRoundRunner`, `round.st`) serialises commits and decides the commits
queued together as one group (group commit, `proto_db` D52) through the space's publisher
(`publisher.st`); it takes the OS lock on `space.lock`, the format's inter-process protocol, and
no other lock exists in the protoST layer.

| Message | Meaning |
|---|---|
| `PBObjectSpace class >> storage: aStorage` | Space over a storage, with the default lock timeout (30000 ms). `PBValidationError` if not a storage. Its module directory is `PBModuleDirectory image`, which compiles nothing when the space is made: a module class is compiled, and a broken one or two classes of one module name refused, only when a registry build needs that module name, so opening a space, and every database that does not list the module, never meet the refusal (decision P2-2; `proto_db` imports a listed module only when it builds a registry, `registry.py:664-745`). |
| `PBObjectSpace class >> storage: aStorage modules: anArray` | The same, its module directory holding the module classes anArray only (`PBModuleDirectory modules:`; the role of the modules mapping of `proto_db`'s ObjectSpace): a module class not given has no Smalltalk version in this space. Two such directories are equal when they hold the same module classes, in any order, and two image directories are equal; an image directory never equals one of given classes. So two spaces opened with equal module sets build equal registries for one module list (R257), and their views of one record compare equal. |
| `PBObjectSpace class >> storage: aStorage directory: aModuleDirectory` | The same, with the module directory given (phase 5, Task 7). With `PBModuleDirectory >> allowing: aCollectionOfNames` (an image or `modules:` directory wrapped with an allowed set; rc6's modules_allowed), a module outside the set is `PBValidationError` "Module '<name>' is not allowed by this runtime's configuration" at every install and registry build, `base` exempt unless installed explicitly; the set must be a collection of non-empty Strings (rc6's texts). `PBValidationError` when aModuleDirectory is not a `PBModuleDirectory`. |
| `moduleDirectory` | The `PBModuleDirectory` the space's snapshots build their registries from (`PBSnapshot >> registry`): the image's, or the classes `storage:modules:` was given. Made once, when the space is made, compiling nothing then; the image's directory reads the loaded classes at each lookup, so a module class loaded later (`Import from:`) is found by the next build. |
| `PBObjectSpace class >> storage: aStorage lockTimeout: ms` | The same, with a positive SmallInteger of milliseconds. A commit waits at most that long for the root lock, counted from the moment it is queued, then `PBTimeoutError`. |
| `PBObjectSpace class >> storage: aClusterStorage coordinator: aCoordinator`, `storage:coordinator:lockTimeout:` | A space of a cluster node: the storage opened with `PBFileStorage clusterPath:`, the coordinator a started `PBClusterCoordinator`. Its commits wait for a write permission up to the coordinator's `acquireTimeout`, or up to the `lockTimeout` given (`PBTimeoutError`, its text naming the bound). The node's `PBSharedTier` is attached to the coordinator before the space is answered (a refused attach closes the tier and is signalled). `PBValidationError` for a storage not in cluster mode; `storage:` refuses a cluster-mode storage. `close` detaches the tier and closes the node's acceptor log; the caller owns the coordinator (it keeps running). |
| `PBObjectSpace class >> registerAtomClass: aClass` | Registers an application record class under its `typeName` and `typeAliases` (`PBTypeRegistry register:`). Process-wide, as `proto_db`'s `register_atom_class`. `PBValidationError` for a name already taken, outside the grammar, or a `proto_db.` name outside the built-in table. |
| `PBObjectSpace class >> defaultLockTimeout` | 30000. |
| `firstLockDelay`, `longestLockDelay` (class) | 1 and 50 ms: the round runner's retry delays while the root lock is held (`PBRoundRunner class >> firstLockDelay`, `longestLockDelay`). |
| `listDatabases` | The names of the databases, sorted, as an Array. |
| `newDatabase: aName` | Creates database `aName` (version 0, empty) and answers it. `PBValidationError` if it exists. The root it publishes is version 7 or above (`PBFormat rootVersionOver:`), in a space of any version 2 to 8 (phase 4, Task 17; until then a space of version 5 to 8 refused it). |
| `openDatabase: aName` | Answers the existing database. `PBValidationError` if absent. |
| `close` | Ends the space; a later message to it or its databases is `PBClosedError`. |
| `committedEpoch` | The epoch of the newest committed root the node knows (`proto_db`'s committed_epoch), `0` when none; without a coordinator, the storage's root epoch (`0` for an empty space). It never goes backwards, `forceRejoin` on a survivor aside. |
| `persistedEpoch` | The epoch of the newest root the node knows persisted in `space.root` (`proto_db`'s persisted_epoch, the persister's), `0` when none; without a coordinator, `committedEpoch`. |
| `sync: ms` | Waits until every commit the node knows is persisted (`proto_db`'s sync): `nil` once the persisted root orders at or above the node's committed root, so `persistedEpoch >= committedEpoch`; `PBTimeoutError` after ms milliseconds (a SmallInteger >= 0, or `nil` for no deadline); `PBUnexpectedError` at once when the persister failed. `nil` at once without a coordinator, or when the node knows no committed root. A durability barrier, not a visibility barrier: a commit on this node that writes something is the barrier for reads. `PBDatabase >> sync:` is the space's. |
| `persisterStats` | The persister's counters, a fresh Dictionary (`proto_db`'s `persister.stats()`): `'cycles'`, `'roots_written'`, `'roots_behind'`, `'roots_busy'`, `'errors'`, `'refreshes'`, `'persisted_epoch'`, `'last_error'`; `nil` without a coordinator. |
| `isClosed`, `storage`, `lockTimeout`, `coordinator` | State (`coordinator` is `nil` without a cluster). |
| `registries` | The space binding of each database's module list, a `PBSpaceRegistries` made with the space (see [The space binding](#the-space-binding)). Per space, never per process (decision P2-17). |
| `reloadRegistry: aName` | Rebuilds the registry of the list the database lists now and binds the database to it (`proto_db`'s `ObjectSpace.reload_registry`): the one recovery from the mismatch. Answers the registry, `nil` when the database lists no modules. `PBValidationError` "Database 'nope' does not exist", or for a name that is not a non-empty String; `PBNotSupportedError` "Database '<db>' lists modules this process cannot load: …" when a listed module has no Smalltalk version (nothing is rebound). |
| `fallbackRegistry` | The registry of a view that names no database: the one distinct non-empty module set the space's databases are bound to, `nil` for none (see below). |
| `view: aRecord` | A `PBObjectView` of aRecord read through `fallbackRegistry`: `proto_db`'s loaded object resolved outside any reader block. |
| `_traceCommits: aBoolean`, `_commitTrace`, `isTracingCommits` | The commit trace, a test seam (P4-50): `_traceCommits: true` starts it empty, `false` stops it; `_commitTrace` answers the events traced since, in order (an Array of tuples: `#prepass`, `#candidate`, `#full`, `#delta`, `#verified`, `#catchUp`, `#reapplied`, `#compared`, `#attribution`, `#semanticCatalog`, `#unavailable`, `#attempt`), `nil` while it is off; `isTracingCommits` answers whether it is on. The engine asks `isTracingCommits` before it builds an event, so a commit with the trace off builds none (V-21); a space subclass that observes the events by overriding `_traceCommit:` answers `isTracingCommits` true to receive them (the inherited `_traceCommit:` still records nothing while the trace is off). |

### PBDatabase

| Message | Meaning |
|---|---|
| `name`, `space` | |
| `newTransaction` | A `PBTransaction` on the current version. |
| `newTransactionAttributedTo: anAttribution` | A `PBTransaction` whose commit declares anAttribution (rc6 `new_transaction(attribution=)`, D75): a `PBAttribution`, its fields (a Dictionary, or an Array of Associations, as `PBAttribution class >> fields:` takes them) or `nil` for none. Anything else is `PBValidationError` "Invalid attribution: <problem>" with rc6's texts (`PBTransaction class >> checkedAttribution:`), before the database is read. The fields keep the caller's order, as rc6's `dict(attribution)` does, when they are given in an order (an Array or OrderedCollection of Associations, a `PBItemMap`, a `PBFrozenDict`); a Dictionary and a `PBAttribution` give them in the order agent, on_behalf_of, activity, source. That order is written in the map `attribution` of every statement the commit stamps (`tests/unit/attribution_order_to_py.st` compares the bytes with rc6's). The new version's `DatabaseRoot` carries the `Attribution` record (between `origin` and `previous`), read back by `PBHistoryEntry >> attribution` and by rc6's `HistoryEntry.attribution`; a commit without one carries none. |
| `run: aBlock attributedTo: anAttribution`, `run: aBlock retries: n backoff: pair attributedTo: anAttribution` | As `run:`, every attempt's commit declaring anAttribution, checked once before the first attempt (rc6 `Database.run(attribution=)`): an invalid one runs no attempt. |
| `backfill: aStatementId attributedTo: anAttribution batch: n` | rc6's `migrations.backfill` (`semantic/migrations.py:1848`; phase 5, Task 15, P5-42): rewrites the stored records an accepted migration still converts, as ordinary commits of at most n records each (`run:attributedTo:`), each batch resuming after the last cell the previous one processed, until none is left; the last batch marks the migration complete. Answers a `PBItemMap` {converted, remaining: 0, state: complete}; `backfill:attributedTo:` uses batches of 100. A concurrent change of a record a batch converts conflicts the batch; a record left unconvertible (a dangling link, a failed fallible conversion) blocks completion until it is repaired. |
| `dryRun: aStatementId`, `dryRun: aStatementId asOf: anEntryOrNil sample: n` | rc6's `migrations.dry_run`: evaluates the migration whose chain starts at aStatementId, proposed or in force, over the current version or the one anEntry names, writing nothing and recording no precondition: a map {version, converted, failures: [{cell, error}], sample: [{cell, before, after}]}, at most n conversions shown (20 by default). |
| `newTransactionDo: aBlock` | Runs the block with a new transaction and answers its value. Commits when the block ends, also by a non-local return (`^`); aborts when an exception unwinds the block, and lets the exception go on. A resumable exception that an enclosing handler resumes does not end the block. Never retries. |
| `run: aBlock`, `run: aBlock retries: n`, `run: aBlock retries: n backoff: pair` | As `newTransactionDo:`, but on `PBConflictError` aborts and retries with a fresh transaction, at most `n` times (default 10), waiting `d * (0.5 + random / 2)` ms with `d = min(high, low * 2^attempt)` and `pair` = `#(low high)` (default `#(1 200)`). After the last retry the conflict is signalled. `PBOutcomeUnknownError` is never retried. The block may run more than once. |
| `PBDatabase class >> backoffFor: attempt low: l high: h random: aRandom` | The wait in milliseconds; the random source is a parameter so tests need no clock. |
| `history` | The committed versions, newest first, as `PBHistoryEntry` objects. |
| `snapshotAt: aReference` | A `PBSnapshot` of the version a `PBHistoryEntry`, a `PBSnapshot`, a reference or the base64 text of a reference names. A reference is a `ByteArray` (`PBSnapshot >> ref`, `PBTransaction >> snapshotRef`, or `proto_db`'s `Snapshot.ref`): the msgpack map of the fields v (1), kind, db, origin and root (a segment of 16 bytes and an offset), in that order, byte for byte what `proto_db` encodes; kind `'snapshot'` or `'pager'` (a pager reference opens its snapshot, as Python's does). `PBReferenceError`, with `proto_db`'s texts, for text that is not base64, a malformed reference (not msgpack, another `v` or kind, a segment that is not 16 bytes, a negative offset, an origin that is not 16 bytes), a name or origin that is not this database's, or a pointer that holds no version of it. Any other field of the map is decoded as a value and every atom it names is loaded (the field, a map's keys and values, a list's or tuple's elements, at any depth, as `proto_db`'s `_probe_atoms`): a field that is not a value (a bare msgpack map included) or that names a dangling or forged atom is `PBReferenceError` "Malformed snapshot reference (field '...': ...)". Any other argument is `PBReferenceError` "A snapshot reference is bytes, not ...". |
| `sync: ms` | The space's `sync:` (`proto_db`'s `Database.sync`). |

### PBHistoryEntry, PBSnapshot

A `PBHistoryEntry` is a committed version without its roots; open it with `snapshotAt:`
(`proto_db` has no `get_root_object` on it either). A `PBSnapshot` is a version opened for
reading, immutable.

| Message | On |
|---|---|
| `version` | both: the version number (0 for the empty database) |
| `committedAt` | both: a `DateTime` in UTC; never earlier than the previous version's |
| `rootNames`, `mutableNames` | both: sorted Arrays |
| `rootNamesAfter: aName`, `mutableNamesAfter: aName` | both: the sorted names that come after aName in key order (a String; anything else is `PBValidationError`), `proto_db`'s iter_root_names and iter_mutable_names with `after=`, as an Array |
| `getMutable: aName` | both: the value of the cell in that version, `nil` when absent |
| `getRootObject: aName` | `PBSnapshot` only: the root, `nil` when absent |
| `registryFrom: aModuleDirectory` | `PBSnapshot` only: the `PBRegistry` of the module list this version lists (`__currentModules`, `base` first), built from aModuleDirectory with `PBRegistry build:from:`, or `nil` when the version lists no module (`proto_db`'s `Snapshot.registry`: an as-of read is never a module-list mismatch). It is built at the first call, never when the snapshot is made (decision P2-2), and kept with its directory: the same directory (identical) answers the same registry again, another directory builds one of its own. A listed module the directory lacks is `PBNotSupportedError` "Database '<db>' lists modules this process cannot load: Module '<m>' has no Smalltalk version in this image: …", the first such module in list order (decision P2-3); a dependency the list lacks is refused the same way. A listed module whose class the directory compiles to a refusal (a broken class, two classes of one module name) is refused at the same point with the same prefix, its class kept (`PBValidationError`). Other refusals of the build are signalled as they are. A failure is not kept: the next call builds again (deviation R202). |
| `registry` | `PBSnapshot` only: `registryFrom:` the space's directory (`PBObjectSpace >> moduleDirectory`); `proto_db`'s `Snapshot.registry`. |
| `view: aRecord` | `PBSnapshot` only: a `PBObjectView` of aRecord (a `PBAtom`; anything else is `PBValidationError`), the record read through this snapshot's registry: `proto_db`'s `o.name` inside a with-snapshot block. The registry is built at the first lookup that needs it, never here (decision P2-2). |
| `databaseName` | both |
| `database` | `PBSnapshot` |
| `ref` | `PBSnapshot` only: a reference to this version, as `ByteArray` (`ref base64Encoded` is the text form `snapshotAt:` also takes), valid in any process of the space; equal to `proto_db`'s `Snapshot.ref` of the same version |
| `attribution` | both: who made the version, as its writer declared it (not authenticated): `nil`, or a Dictionary from `'agent'` (always) and `'on_behalf_of'`, `'activity'`, `'source'` (when given) to Strings (`PBAttribution >> asDictionary`). `nil` for a version of format 4 and for a commit made without one; a stored value that is not a `PBAttribution` is `PBCorruptionError`. protoBaseST builds an attribution (`PBAttribution agent:`, `fields:`) and writes one as a record since phase 5, Task 5; a commit that carries one is Task 6's. |

### PBFileStorage

The directory: segment files `<uuid>.seg`, `space.root`, `space.lock`. It writes as the format
spec's "minimal external writer" does, so `proto_db` processes share the directory. Applications
use it only to open a space; the other messages are the publisher's and the tests'.

| Message | Meaning |
|---|---|
| `PBFileStorage class >> path: aPath` | Opens the directory, creating it if needed. Refuses (`PBNotSupportedError`) a directory with `cluster/`, or whose SpaceRoot carries a `cluster_term`. Durability is always `fsync`. |
| `PBFileStorage class >> path: aPath segmentMaxBytes: n` | A segment rolls over before it exceeds `n` bytes (default 256 MiB). |
| `PBFileStorage class >> clusterPath: aPath`, `clusterPath:segmentMaxBytes:` | Cluster mode (`isClusterMode`), the storage of a cluster node: the directory may hold `cluster/` and cluster roots; `replaceRoot:` publishes only a SpaceRoot that carries a `cluster_term` (`PBValidationError`). Every other check of `path:` stays. |
| `PBFileStorage class >> path: aPath atomCacheEntries: n`, `path:atomCacheEntries:atomCacheBytes:`, `path:segmentMaxBytes:atomCacheEntries:`, `path:segmentMaxBytes:atomCacheEntries:atomCacheBytes:` | The atom cache holds at most `n` records (default 20,000, `defaultAtomCacheEntries`) and at most the given bytes of record payload, measured on disk (default 64 MiB, `defaultAtomCacheBytes`, `proto_db`'s storage cache default); `0` for either disables it. It keeps records already decoded or written, as decoded state, so a load does not read and decode them again; that state takes several times its payload size in memory. Records are immutable once written, so it is never stale, even with other processes writing. A load still answers new, unloaded stubs for the references and runs the class's checks, as a decode does; nothing a transaction loaded stays reachable from it. It is emptied on `close` and on a write failure; each storage instance has its own. |
| `directory`, `segmentMaxBytes`, `atomCacheEntries`, `atomCacheBytes`, `atomCacheSize`, `atomCacheWeight`, `atomCacheMisses`, `isClosed`, `isFailed`, `isCluster`, `isClusterMode` | State. `atomCacheMisses` counts the lookups the atom cache missed since the storage opened (nil without a cache; proto_db's `atom_cache_stats()['misses']`). A write failure of the file system is `PBUnexpectedError` and ends writing through that storage (`isFailed`); reads keep working. |
| `readRoot` | The `PBRootRecord` of `space.root`, `nil` for a new space. |
| `recordAt:`, `loadAt:expecting:`, `refTo:offset:tag:`, `recordsOfSegment:`, `openSegmentCount` | Reading by pointer. |
| `save: anAtom` | Writes the atom and its dependents (dependents first) and answers its `PBAtomPointer`. |
| `pushAtom: anEnvelope`, `flushSegment`, `currentSegment`, `newSegmentId` | One record into the storage's own segment; sync; the segment; a fresh id. A save does not send `pushAtom:`: it pushes through `_pushAtom:saving:state:` (the engine's seam, which `pushAtom:` also runs through), which publishes the saved atom's place and caches the record of the save that won, so a subclass that counts, traces or gates the records written overrides that selector. A storage that is not a `PBFileStorage` implements `pushAtom:` only (`Object >> _pushAtom:saving:state:` sends it). |
| `tryLockRoot`, `unlockRoot`, `holdsRootLock` | The OS lock on `space.lock`. `tryLockRoot` answers at once. |
| `replaceRoot: aRootRecord` | Publishes: lock held (`PBUserError`), segments synced, SpaceRoot pointer checked (the SpaceRoot this storage just wrote is read back and compared byte for byte with what was written; any other pointer is decoded in full), epoch is current + 1 (`PBConflictError`), a record whose version is below the current root's is refused (`PBValidationError`, "... a root is never lower than the root it replaces", on the root read under the lock, whatever the caller computed: the one-way upgrade, R63), a plain storage refuses a cluster node's space (`PBNotSupportedError`) and a cluster-mode one a SpaceRoot without `cluster_term` (`PBValidationError`), then `space.root.tmp` is synced, renamed, and the directory synced. |
| `close` | Never waits and never releases the root lock under a publish. |
| `PBFileStorage class >> rootFileName`, `segmentSuffix`, `rootTempFileName`, `lockFileName`, `clusterDirectoryName`, `defaultSegmentMaxBytes`, `spaceRootTag` | Format constants. |

`PBSegmentReader` (`segment:file:`, `segment`, `segmentHex`, `header`, `size`, `recordAt:`,
`records`, `close`, `isClosed`) and `PBSegmentWriter` (`create:file:`, `segment`, `segmentHex`,
`append:`, `end`, `holdsNoRecord`, `sync`, `close`, `isClosed`) are the storage's files. A writer
only writes segments it created (`#create #exclusive`), and appended bytes are never truncated.

## Transactions

### PBTransaction

Created by `PBDatabase >> newTransaction`, `newTransactionDo:` and `run:`. It reads the version
current when it started, records what it reads, and commits through the space's round runner.
States: active, preparing (the commit's preparation, in the caller: A-7), committing, committed, aborted. A
read of a linked version once the transaction is not active records nothing (R47). After `commit` or `abort`, every message but
`isActive`, `database`, `registry`, `view:`, `attribution` and `printOn:` is `PBUserError`.

| Message | Meaning |
|---|---|
| `database`, `isActive` | |
| `getRootObject: aName` | The root, `nil` when absent. The transaction's own write comes first and records nothing. The first read of the base's value records its unit in the read log. A collection root (an instance of a fine-grained class, `PBLinking isFineGrained:`) records `#rootPresence`, expecting the type name of its class, and answers the transaction's **linked copy** (one per root and transaction; see [Linked collections](#linked-collections)); any other root records `#root`; an absent root records `#absent`. |
| `rootNames` | Sorted names as this transaction sees them. Records `#rootNames` with the base's names: a concurrent creation or removal of any root conflicts, a change of a root's value does not. |
| `setRootObject: aName value: v` | Replaces the root at commit. `v` passes `PBCodec canonical:for:` at once. A name starting with `__` is `PBValidationError` (and so it is for `removeRootObject:`). Records `#root` with the base's value, also when the root was not read: if a concurrent commit changed, created or removed it, this commit conflicts (`proto_db` rc6 R11: no merge and no last writer wins). A collection built from nothing, separately or by another transaction replaces the root the same way. A **linked write** (a version derived from this transaction's linked copy of the same root) records no `#root`: its intentions are reapplied on the current collection at commit (R34, R45); a version marked whole records `#whole` instead and is published as is. |
| `removeRootObject: aName` | Removes the root at commit; records `#root` with the base's value, as `setRootObject:value:`. |
| `getMutable: aName` | The cell's value, `nil` when absent: the transaction's own write, else the base's, whose first observation records `#cell` with that value. |
| `snapshotMutable: aName` | The cell's value in the base, never the transaction's own write; records nothing (`proto_db`'s snapshot_mutable). |
| `mutableNames` | Sorted cell names as this transaction sees them; records `#cellNames` with the base's names. |
| `newMutable: aName value: v` | Creates a cell; it must be absent in the transaction's view (`PBValidationError`). Records `#cell` as `#absent`, so of two concurrent creators the second conflicts. Answers the `PBMutableObject`. |
| `setMutable: aName value: v`, `removeMutable: aName` | Write an existing cell (`PBValidationError` when absent). Record `#cell` with the base's value, a write without a read included: a concurrent change or removal of the cell conflicts, also when `v` is the base value (R10). |
| `newList`, `newDictionary`, `newHashDictionary`, `newSet`, `newCountedSet` | New empty collections, bound to the space's storage, as every new version made from them: committed in another space they are `PBUserError` (atoms cannot move between spaces; P4-34). A collection made with `new` is adopted by the storage that saves it. |
| `newObject: anArray` | A `PBObject` from `{ 'name' -> 'Ada'. 'born' -> 1815 }`, bound to the space's storage as the collections are. |
| `commit` | Publishes. See below. The root published is version 7 or above, never lower than the root it replaces (`PBFormat rootVersionOver:`, R63), in a space of any version 2 to 8. |
| `snapshotRef` | A reference (bytes) to the version this transaction reads: `PBDatabase >> snapshotAt:` opens it. |
| `committedVersion` | The version of the database root this transaction published, which is its place in the commit order (`proto_db`'s committed_version, rc6 spec section 2), or `nil` when it did not commit or published nothing (a transaction without writes, R23). In a group commit round several transactions share one published space root, but each builds its own database version. |
| `abort` | Ends the transaction without publishing. |
| `registry` | The registry the transaction resolves through (`proto_db`'s `Transaction.registry`): `nil` when its version lists no module; the registry of the binding it kept at the start when that binding is for its list (built at the first call, shared by every transaction on the binding); otherwise the mismatch `PBValidationError` when the space never adopted its list (see [The space binding](#the-space-binding)). A `__currentModules` that is not registry state is `PBCorruptionError` here, at the first resolution, never at the start. The registry found is kept for the transaction's life; a refusal is not. Usable after the end. |
| `view: aRecord` | A `PBObjectView` of aRecord read through `registry`: `proto_db`'s `o.name` of an object of the transaction. The registry is asked for at the first lookup that needs it. Usable after the end. |
| `attribution` | A new Dictionary of the attribution this transaction's commit declares (agent, and on_behalf_of, activity, source when given), or `nil` (rc6 `Transaction.attribution`). Answered in any state. |
| `semanticSession`, `model` | A new `PBSemanticSession` over the transaction (`PBSemanticSession on: self`; rc6 `semantic(tr)`), and a `PBModelView` over one. See [the semantic session](#the-loading-rule-and-the-semantic-session-pbsemanticstore-pbsemanticsession). |
| `semanticFieldVersion: aName`, `setSemanticFieldVersion: aName expected: anExpected record: aRecord` | The field version the semantic layer bound for the entity of the cell aName, `nil` when none; and its compare-and-set by identity, answering the one stored afterwards (rc6 semantic_field_version and set_semantic_field_version, `transactions.py:3596`, `:3607`). `PBUserError` when the transaction is not active. The claim check and the action are one step, as rc6 runs both under its lock: the read takes a session read's claim, and the compare-and-set outside an operation of the calling thread takes a staging claim. So another thread's call in between is refused (decision P5-32), never interleaved (Task 11 fix round 1). |
| `installModule: aName` | Installs the registry module aName at commit, with the dependencies the version's list lacks (rc6 install_module, `transactions.py:3694`; phase 5, Task 7, decision P5-28): base first when the list lacks it, then each dependency before the modules that need it; a catalog object (a `PBObject` whose parents are the registry name) is made for every registry name the new modules' extensions introduce that has none. The modules are looked up in the space's module directory and their declarations compiled at once, outside every lock; the resulting list must build a registry. An installed module adds only what it lacks (idempotent); there is no uninstall. A module outside the space's allowed set (`PBModuleDirectory >> allowing:`) or a dependency cycle is `PBValidationError`, a module the directory has no Smalltalk version of `PBNotSupportedError`; nothing of a refused install stays pending. An install whose commit would write the semantic catalog (a module with semantic declarations into a version without a catalog, or a module a stored catalog lacks) composes, at the call and outside every lock, the model the commit writes and runs rc6's install checks over it (`PBSemanticCommit prepareInstall:registry:stored:`: reused names, defined-concept names, reused enumeration names, stricter on stored data, enforceability, R282, the static kind check, and the audit over stored entities), each refusal with rc6's class and text (decision P5-30; the key, identity and invariant audits over stored entities and atoms, refused under their feature's gate text until Tasks 10 and 11 ported them, run as rc6's). While installs are staged, the transaction's session reads the model it would write. At commit the installs merge add-if-absent into `__currentModules` and `__catalog` as they are then, never through the read set (R37), so concurrent installs of other modules both land; a union that cannot be built is a retryable `PBConflictError` naming the concurrently installed modules; the semantic catalog is merged there too (`PBSemanticCommit mergeCatalogUnderRoot:with:names:changes:`, engine code only): the prepared catalog when neither `__semanticCatalog` nor `__semanticStatements` changed, else the committed modules recomposed over the current catalog from items computed outside the root for the committed list (when a concurrent install changed it, the commit computes them and runs its lock step again), a refusal of that composition the same retryable `PBConflictError` (decision P5-30), and so is a recomposition that adds to a stored type what the call's audit did not read (decision P5-31, stricter than rc6). Installs and catalog changes are frozen when the commit starts: staging during a commit is `PBUserError`, as on an ended transaction. `PBUnexpectedError` with the space root held (P-C). |
| `installedModules`, `installsPending` | The installed module names in installation order as this transaction sees them (its version's list, base first, then its own installs; rc6 installed_modules), read without a precondition; `getRootObject: '__currentModules'` answers the same list as an ordinary read, which a concurrent install makes conflict. And whether the transaction installs modules. |
| `catalogObject: aRegistryName` | The catalog object of the registry name as this transaction sees it (its own new object or update included), or `nil` (rc6 catalog_object, `transactions.py:3899`); read without a precondition. A new catalog object handed out here makes the commit conflict if a concurrent install commits another one for the name first. |
| `setCatalogObject: aRegistryName to: anObject` | Replaces the catalog object at commit (rc6 set_catalog_object, `transactions.py:3922`; R189): anObject must be a `PBObject` keeping aRegistryName among its parents (typically `(tr catalogObject: n) withAll: { ... }`), and the name must have a catalog object; otherwise `PBValidationError` with rc6's texts. The commit conflicts when the entry was changed by a concurrent commit since the snapshot (the first updater wins); an install of other names never conflicts with it. |

**Commit.** `commit` closes the transaction (R23: one with no writes publishes nothing), then runs
the **pre-pass** in the caller, without the space root (rc6 R31): it reads the last published root R0,
validates every precondition of the read log against it (the roots' units first, then the cells', in
recording order; `PBConflictError` naming the first that fails, and the commit is never queued), and
applies the writes on it, as a candidate (`PBCandidate`, `src/protobase/commitplan.st`). It then queues a
`PBCommitEntry` carrying the candidate on the space's round runner and waits for its `Future`. A round
takes every commit queued (group commit, `proto_db` D52): the publisher saves each commit's written atoms
and its candidate's maps, takes the root lock once and reads `space.root` once, then builds each commit in
queue order on the root the previous build produced; each root it publishes takes `PBFormat rootVersionOver:` of
the root it builds on (a root `proto_db` upgraded after the commit was queued is built on and never lowered). A commit whose candidate was built on that very
root (by pointer; only a round's first commit can find it, R32) is published as it is: no validation, no
reapplication, no storage read (R64, A-6). Otherwise its preconditions are checked over the diff R0 -> R1
only (`PBDeltaPlan`, R65: the root map's changed entries, then, for each changed collection the log read
finely, the units `changedUnitsTo:root:` answers, `#key` units for `PBDictionary` and `PBHashDictionary`,
`#element` for `PBSet`, `#count` for `PBCountedSet`, `#records` for `PBRepeatedKeysDictionary`, `#position`
for `PBList` (`#whole` when the list got shorter), then the cell map's changed entries), with the same texts and the same first unit as the full validation
(`PBConflictError` for that commit alone: conflicts inside a group are those of sequential commits; see
[Units, tokens and the read log](#units-tokens-and-the-read-log)). A cluster commit runs the same pre-pass in
the caller, against the newest committed root the node knows (`_publishedRecordFor:` answers `_committedRecord`,
rc6's `current_root()`; phase 4, Task 19), and its round validates and reapplies under the write permission
when its base is another root (R38); in cluster mode only, a `PBUnexpectedError` (exactly that class, the tier
not failed) reading that root leaves the commit with no candidate, and the full check runs under the
permission (`PBTransaction >> _prepassUnavailable:`). It builds each new version from the
*current* roots, with this transaction's writes set or removed. Nothing is merged: a write replaces its
root or cell, except a linked write, whose intentions are reapplied on the current collection (see
[Linked collections](#linked-collections)). The reserved root `__intentLog` (left by a writer of an intents mode, R55) is dropped unless the
commit writes it; `__commitReport` (D77) holds the reports of the commit that wrote the version and is dropped by
the next commit that has none, unless that commit writes it itself (phase 5, Task 12). Atoms are saved before the lock
is taken, once. The round ends with one flush and one
publish: the storage epoch advances once per round, and every commit keeps its own version in
the history. A commit alone in the queue runs exactly the single-commit protocol (the same
bytes). A commit with no writes publishes nothing. A failed commit leaves the transaction
aborted. If the lock is held, the runner retries the round from 1 ms, doubling to 50 ms; each
commit ends in `PBTimeoutError` once the space's `lockTimeout` has passed since it was queued.
Neither the runner nor the publisher ever waits, because an actor must not block its worker
(only the committing caller waits, on its `Future`). When a publish fails, `space.root` is read
again: its own root means success; the root it built on means nothing was published (the
original error); another root is `PBConflictError`; a root that cannot be read is
`PBOutcomeUnknownError`. That outcome, and a failure of the lock, of the root read or of the
flush, reaches every commit of the round that was not already decided.

## Mutable objects

### PBMutableObject

An immutable handle naming a cell of the database's mutable table. Its value changes only by
commit; the history keeps every earlier value.

| Message | Meaning |
|---|---|
| `PBMutableObject class >> name: aName` | The handle. |
| `name` | |
| `get: aTransaction` | The cell's value in that transaction (`getMutable:`). |
| `set: aTransaction value: v` | Sets the cell (`setMutable:value:`). |

## Records

### PBObject

`proto_db`'s `DBObject`. Subclass it for an application type.

| Message | Meaning |
|---|---|
| `typeName` (class) | **You define it.** The language-neutral type name: two or more dotted ASCII identifiers (`acme.sales.Order`). |
| `typeAliases` (class) | **You define it, optionally.** Names the type was stored under before. |
| `reservedAttributeNames` (class) | **You define it, optionally.** Behaviour names no implementation may persist. A record holding one is `PBCorruptionError` when loaded. `with_` and `has_defined_attr` are always reserved. |
| `PBObject class >> withAll: anArray` | A record from `{ 'a' -> 1. ... }`; attribute order is kept. |
| `with: aName value: v` | A new version with that attribute set. A change keeps an attribute's place. |
| `withAll: anArray` | A new version with several changes. |
| `at: aName` | The attribute; `nil` when absent. |
| `hasDefinedAttr: aName` | |
| `attributeNames` | |
| `PBObject class >> withAll: anArray parents: aCollection` | A record with parents, in memory (`proto_db`'s `DBObject(parents=..., **attrs)`): aCollection is an Array, an OrderedCollection or a `PBTuple` of registry names (non-empty Strings) and parented atoms (`PBObject`s and opaque atoms), in order, none twice (an atom by its oid); an empty one is no parents. Otherwise `PBValidationError` with `proto_db`'s texts ("A parent registry name must be a non-empty str", "A parent must be a DBObject or a registry name (a non-empty str), not …", "The parent … appears more than once", "parents must be a tuple of DBObjects and registry names (non-empty str), not …"). The attributes are checked first. |
| `withParents: aCollection` | A new version with the same attributes and these parents instead (`with_parents`); `withParents: #()` removes them. Legacy fields named `parents` or `with_parents` are carried, as by `withAll:`. |
| `parents` | The parents: a `PBTuple` of registry names (Strings) and `PBObject`s or opaque atoms (stubs for a stored record), in order; `nil` for a record without. Defined on every atom (`PBAtom >> parents`). A subclass may define its own `parents` method, which then wins; protoBaseST reads the persisted parents through `_persistedParents`, and a record of such a class holding a stored field `parents` is `PBCorruptionError` when loaded. `with:value:` and `withAll:` keep a record's parents as they are (no parent is loaded). Saving a record with parents writes it at format 5 (phase 5, Task 5): each stored parent first, the envelope key p last (rc6 `Atom._save`); a record that is its own parent (by identity or by oid) is `PBValidationError` "Cannot save <type> <oid>: an object may not be its own parent", checked before anything is written. |

Attribute names follow the format's rule: no leading `_`, not `oid`, `atom_pointer` or
`context`, not a reserved name; otherwise `PBValidationError`. An accessor method must only
answer the stored value (`self at: 'total'`); a computing method must be listed as reserved.

`at:`, `hasDefinedAttr:`, `state` and index key paths read the record's own attributes only. What
the record inherits from its parents is read through `PBResolution`.

### PBResolution, PBResolved

`proto_db`'s `resolution.py` (rc6): the linearization of a record's parents and the lookup along it.
Phase 2 of the rc6 parity programme (Task 3: object parents; Task 5: registry names under a
`PBRegistry`, positions `{k. j}`, the super-send core and `invoke:on:call:`).

| Message | Meaning |
|---|---|
| `PBResolution class >> linearize: aRecord registry: aRegistryOrNil` | An Array: the record, then the C3 order of its parents' nodes (records, opaque atoms, registry names), each node once. A node is identified by its oid (a record or an opaque atom) or by itself (a name): the first record met for an oid in a left-to-right depth-first walk stands for it, and another record of the same oid is never read (R159). No C3 order is `PBValidationError` "Inconsistent parent hierarchy: no C3 linearization can order …"; a cycle of stored records is `PBCorruptionError` "A parent cycle among the stored objects …: an object is its own ancestor". The texts name a record as `<type name> <oid>` and a registry name as `registry name '<name>'`. Under a registry a registry name's parents are `PBRegistry parentsOf:` (its extensions' parents, then `base` last, R204); a name no module extends (an empty node, a misspelt name) has `base` alone, or none in a registry without `base`. So `base` comes last from any registry name, an object that lists `base` before another name has no C3 order (`… can order registry name 'base', registry name '…'`), and an object with object parents only never reaches `base`. With no registry a registry name has no parents. |
| `PBResolution class >> resolve: aName in: aRecord registry: aRegistryOrNil` | A `PBResolved`: the record's own attribute first (position 0), then the first definition along the linearization: an object node that holds `aName` (position k, kind `#own`), or an extension of a registry name's chain (`PBRegistry chainOf:`, newest first) that defines it (position `{k. j}`, j the extension's position in the chain, 0 for the newest; kind `#data` with the default as value, or `#method` with the block as value; `module` and `registryName` name the extension), or a miss. Positions are walked in the order 0, 1, …, `{k. 0}`, `{k. 1}`, …, k + 1 (`resolution.py:104-110`). An empty node defines nothing and the walk goes on past it. An attribute holding `nil` is a hit. No name is validated (`resolution.resolve`): a name no attribute can have (`oid`, `_x`, a non-String) is held by no node. A lookup that reaches a registry name with no registry is `PBNotSupportedError` "registry name '…' needs a registry: the database of the resolving transaction or reader lists no modules, or none is current" (`resolution.py:516-518`); an own attribute and a hit before the name node never are. The own attributes are read without computing the linearization. |
| `PBResolution class >> resolve: aName in: aRecord registryFrom: aBlock`, `linearize: aRecord registryFrom: aBlock` | As `resolve:in:registry:` and `linearize:registry:`, aBlock asked for the registry only when the lookup needs it (`registryFor:from:`). The object view's form. |
| `PBResolution class >> registryFor: aRecord from: aBlock implicit: aContextOrNil`, `resolve: aName in: aRecord registry: aRegistry after: aChainLink implicit: aContextOrNil`, `includes: aName in: aRecord registry: aRegistry after: aChainLink implicit: aContextOrNil` | As the forms without `implicit:` (which pass `nil`), the record's parents taken with the implicit parents aContextOrNil (a `PBReadContext`, `_parentsOf:implicit:`): the lookups of a view made with a read context, its `inherited` included (phase 3, Task 20; decision P3-46). |
| `PBResolution class >> registryFor: aRecord from: aBlock` | `nil` when a lookup past the record's own attributes needs no registry: the record has no parents, or no parent is a registry name and the linearization computed without a registry holds none (it is then the same under every registry); aBlock's value otherwise (`resolution.py` `_entry_and_registry`). Computing that linearization may refuse an inconsistent hierarchy or a cycle, as Python's does. |
| `PBResolution class >> resolveItem: aName in: aRecord registry: aRegistryOrNil` | The item form `o[name]`: `aName` not a String, empty, starting with `_`, or a DBObject API name (`oid`, `atom_pointer`, `context`, `with_`, `has_defined_attr`) is `PBValidationError` with `proto_db`'s texts; then as `resolve:in:registry:`. The check `PBObjectView >> at:` makes. |
| `PBResolution class >> resolve: aName in: aRecord registry: aRegistry after: aChainLink` | The core of `inherited` (the super send) (Python's super_proxy and SuperProxy._find, `resolution.py:604-666`): the first definition of `aName` from the position after aChainLink, the running extension, that is `{k. position + 1}` with k the index of its registry name in the record's linearization: the older extensions of that name first, then the following nodes; a miss past the end (R150, R170). The running extension is found in aRegistry by module, qualname and definitions (Python finds it by its code object), and its position there is used, so a link taken from another registry that holds the same extension at another position is accepted. A nil or other non-`PBChainLink` argument is `PBValidationError`. Refused, in `proto_db`'s order: no registry (`PBUserError` "inherited from <qualname> (registry name '…', module '…') with no registry current"); a chain link whose extension aRegistry does not hold (`PBUserError` "…, an extension bound under another registry: the current registry ('base', …) does not contain it"); a linearization without the link's registry name (`PBUserError` "…: the linearization of <record> does not contain '…'"); then a name that is not an attribute name: an empty name, one starting with `_`, `oid`, `atom_pointer`, `context` (`PBValidationError` "'<name>' is not an attribute name", `resolution.py:660-664`) or a non-String (`PBValidationError` "attribute names are str, not <class>", where Python raises `TypeError`). The `PBUserError` texts keep Python's structure (`_super() called from <code> …`); the Smalltalk cause names the chain link, since no running code object is available (docs/deviations.md, Reading). The Python-members check of super_proxy (`resolution.py:640`) has no counterpart: the view has no application members, and `PBRegistry >> shadowedNames` lists the definitions it understands (decision P2-19). |
| `PBResolution class >> invoke: aResolved on: aReceiver call: aPBCall` | A definition at work. A method's block is run with aReceiver and aPBCall (Python binds the function to the receiver). A data default, an attribute and a miss answer their value (`nil` for a miss, R150) to a call without arguments, as reading `o.name` does; a call with arguments to them is `PBValidationError` ("'<selector>' is not a method: it is data (found at (k, j)) and cannot be called with arguments", or "'<selector>' cannot be called with arguments: nothing defines it for <receiver>"), where Python raises `TypeError` calling a value that is not callable. |
| `PBResolved >> value`, `position`, `kind`, `module`, `registryName`, `descriptor`, `isMiss` | `position` is 0, an Integer k, or `{k. j}` (an extension of a registry name); `kind` is `#own`, `#data`, `#method`, `#descriptor` or `#miss`. A miss answers kind `#miss`, value `nil` and position `nil`. A `#descriptor` hit (a declaration of [Declarations](#declarations-descriptors-intents-invariants-and-type-declarations)) answers its descriptor and, as `value`, what the descriptor answers for the record: a Field's default; `nil` at the first Field passed over when no older declaration states a default; `nil` for an end. The `value` of a Computed's or an Aggregate's hit is computed for the record the lookup started from (phase 3, Tasks 7 and 12b; decision P3-20, which ends P2-15; as rc6's resolve, absent read as `nil`): an attribute the record does not hold is read as rc6's `RegistryReader.default` reads it (`PBResolution class >> expressionValueOf:in:registry:running:`: an own or data value, a Field's default, a computed value; a method or a miss is absent), a name a migration in force moved read first, in rc6's order (its migrated_read hook), when the `PBReadContext` carries a schema (`migrated`, below): the value stored under its storage key, or for an alias its current name read as the record answers it; a retired name is refused with the schema's text (phase 3, Task 22), a cell a path, a via or an end's members reach is read through the `PBReadContext` the lookup was made with (below; without one, reaching a cell is `PBUserError` "Evaluating this expression reaches the identity handle '<cell>': pass a reader that reads cells", rc6's text without a reader), and a computed attribute that reads itself, directly or through others, is `PBValidationError` "The computed attribute '<name>' reads itself, directly or through other computed attributes". A computed attribute reading an aggregate the record holds (a maintained aggregate's stored value) reads that stored value, as rc6 reads a stored attribute first; one reading an aggregate the record does not hold evaluates the aggregate over the record's members (both in `tests/unit/descriptor_resolution.st`). The `value` of a Computed defined in Python is `PBNotSupportedError` "The computed attribute '<name>' of '<registry name>' is defined in Python; protoBaseST does not evaluate Python" (P3-4). Its position, module and registry name are exact. |

**Descriptors** (Task 9d; `resolution.py` `_walk` and `_bound`, :424-475). A descriptor definition answers through `PBDescriptor >> valueFor:`: a Field without a default answers `PBResolution undeclared`, and the walk passes it over to the next definition, an older module's default for instance (R150); when nothing after it answers, the hit is the first Field passed over, with value `nil`. An intent is a method definition (kind `#method`, its value a `PBIntent`): sending it through a view, through `inherited` or through a bound method is refused (see Declarations). A call with arguments to a descriptor is `PBValidationError` "'<selector>' is not a method: it is a descriptor (found at (k, j)) and cannot be called with arguments".

No linearization and no position is cached (decision P2-17): each lookup computes its linearization and walks it.

### Module declarations and the registry: PBDefinition, PBExtensionDeclaration, PBModuleDeclaration, PBModuleDirectory, PBRegistry, PBChainLink, PBCall

`proto_db`'s `registry.py` (rc6), the read side: registry modules declared as plain data, and the
immutable registry a module list builds from them (`src/protobase/modreg.st`; phase 2, Task 4). The
Smalltalk spelling of modules, classes that compile to these declarations, is the next section (P2-1).
Resolution through registry names is `PBResolution`'s (above).

| Message | Meaning |
|---|---|
| `PBDefinition class >> data: aValue` | A data default: the canonical form of aValue (`PBCodec canonical:`, so an Array becomes a `PBFrozenList`). An atom at any depth (keys included) is `PBValidationError` "a data default may not hold an atom (found DBObject); a default is shared by every object that inherits it" (`registry.py:533-535`, without the prefix that names the definition; an opaque atom is named `Opaque[<type name>]`). |
| `PBDefinition class >> data: aValue module: aModuleName registryName: aRegistryName definition: aName` | The definition name is checked first (a name starting with `_` or a DBObject API name is refused, as `_check_definition_name` does before the value is looked at); then as `data:`, a refusal prefixed with "Module '…', extension of '…': definition '…': ", as `registry.py` `_definition` does. |
| `PBDefinition class >> method: aBlock` | A method: a block of two arguments, the receiver and a `PBCall` (`selector`, `arguments`), the `PBExtensionMethod` a module class compiles a method to, or a `PBIntent`. Anything else is `PBValidationError`. |
| `PBDefinition class >> descriptor: aDescriptor`, `intent: anIntent` | A descriptor of S1-D (`PBFieldDescriptor`, ...; kind `#descriptor`, `registry.py` `DESCRIPTOR`) and an intent (a `#method` whose value is the `PBIntent`). Anything else is `PBValidationError` "A descriptor definition is a PBDescriptor (PBFieldDescriptor, ...), not ..." or "An intent definition is a PBIntent, not ...". |
| `PBDefinition >> kind`, `value`, `isMethod`, `isIntent`, `isSemantic` | `#data`, `#method` or `#descriptor`; the canonical default, the block or the descriptor. `isSemantic`: a descriptor or an intent (compose.py `_semantic_extension`). Equal when kind and value are equal. |
| `PBExtensionDeclaration class >> registryName: aString parents: anArray definitions: anArrayOfAssociations qualname: aString` [`semantic: aDictionary`] | One extension as declared: the registry name, the registry-name parents it adds, the definitions (`name -> PBDefinition`, in declaration order), the name of its declaration and its semantic declarations (the entity fields, `kind`, `supertypes` and `'constraints'` of S1-D; empty without `semantic:`). It is checked when its module is declared, because `proto_db`'s texts name the module. `semantic` keeps and answers a deep copy (`PBCatalogItems copy:`). |
| `PBModuleDeclaration class >> name: aString depends: anArray extensions: anArray dataDirectory: aStringOrNil source: aString` | One registry module. The checks keep `proto_db`'s texts: a name that is not a non-empty String, depends that are not an Array of names, a name given twice, a self dependency (`registry.py:301-303`); for each extension, the registry name and parents (`:438-448`: each once, not itself, none on `base`); and each definition name (`:484-492`: a name starting with `_`, or one of the DBObject API names `atom_pointer context has_defined_attr oid parents with_ with_parents`). Four refusals have no `proto_db` text, because Python cannot express the input: a definition name that is not a non-empty String, a name defined twice in one extension, a definition that is not a `PBDefinition`, and one `PBExtensionDeclaration` given twice in one module. Names and depends may be an Array or an OrderedCollection (Python's tuple or list). `source` is a text for messages: the refusals of `base` with dependencies and of a module declared twice name it where `proto_db` names a Python module or site (decision P2-8). |
| `PBModuleDirectory class >> withAll: anArray` | The declarations a registry is built from. A second declaration of one name is `PBValidationError` "Module '…' is already declared at …; it cannot be declared again at … (one registry module name has one declaration in a process)". One `PBExtensionDeclaration` in two modules is `PBValidationError` (Python cannot share a declaration; an extension belongs to one module). `declarationNamed:` answers a declaration or `nil`; `names` answers the names sorted by code point. |
| `PBRegistry class >> build: anArrayOfNames from: aModuleDirectory` | The registry of a module list (`Registry.build`). The list must be an Array of non-empty Strings, each once, starting with `base` when not empty (`proto_db`'s texts). The first listed module the directory lacks, in list order, is `PBNotSupportedError` "Module '…' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)" (decision P2-3). Then, in list order: `base` with dependencies is `PBValidationError`, and a dependency the list lacks is `PBNotSupportedError` "Module '…' depends on '…', which is not installed". The load order is `base` first, then repeatedly the smallest name by code point whose dependencies are placed (R253-R255). The list's order plays no part, so two orders of one set build equal registries (`=`, R257). A dependency cycle is "Module dependency cycle: a -> b -> a"; a registry-name parent cycle is "Registry-name parent cycle: …". No registry is cached and no failure is remembered: every call builds again. |
| `PBRegistry class >> installPlanFor: aName over: anArrayOfNames from: aModuleDirectory` | `{ additions. introduced }` (`install_plan`). additions is an Array of `name -> depends` for the modules to add, dependencies first (a depth-first walk in `depends` order), with `base` first when the list lacks it. introduced is the registry names the walked modules declare, each once. A cycle or a missing module is refused as by `build:from:`. |
| `PBRegistry >> key`, `extensions` | The module names in load order; every extension (a `PBChainLink`) in load order, by module and then by declaration. |
| `PBRegistry >> chainOf: aName` | The extensions of a registry name, newest first: the module loaded last comes first, and within a module the extension declared last comes first. Positions count from 0. A name that no module extends answers an empty Array. |
| `PBRegistry >> parentsOf: aName` | The union of the extensions' parents in load order, each once, then `base` last when the registry has `base` (R204, also when `base` is named among the parents). A name that no module extends answers `#('base')`, or `#()` in an empty registry; `base` answers `#()`. |
| `PBRegistry >> unknownNames: anArray` | The names of anArray (in order, each once) that no module extends. |
| `PBRegistry >> shadowedNamesFor: aClass` | The definition names (in load order, each once) that aClass understands as a unary selector or as a selector of one keyword (`name:`). |
| `PBRegistry >> shadowedNames` | `shadowedNamesFor: PBObjectView`: the definitions a view hides behind its own selectors, read through `at:` only (decision P2-19). |
| `PBRegistry >> dependsOf: aModuleName`, `dataDirectoryOf: aModuleName` | What the module's declaration says (`#()` or `nil` for a module not in the registry). |
| `PBChainLink >> registryName`, `module`, `position`, `definitions`, `definitionNamed:`, `qualname`, `semantic` | One extension placed in a registry (`proto_db`'s `Extension`). `definitions` answers fresh `name -> PBDefinition` Associations; `definitionNamed:` answers a `PBDefinition` or `nil`; `semantic` a deep copy of the declaration's semantic declarations (`PBCatalogItems copy:`). |

Every object above is immutable, built by its class-side constructor. Accessors answer copies of
their Arrays. A `PBRegistry`, its `PBChainLink`s and their `PBDefinition`s are protoST value classes (values
phases 1-3, Task 13c fix round 3, decision V-35): one registry is shared by every session over a module list, so its
fields are value collections (`ValueSequence`s and `ValueMap`s) fixed at birth and a reflective write signals
`ModificationForbidden`; a registry keeps of each module its dependencies and data directory, not its declaration. Every walk is iterative: the load order, the cycle search, the assembly and the
install plan.

### Registry modules (read side, 0.5.0)

The Smalltalk spelling of `proto_db`'s registry modules (`src/protobase/extensions.st`; phase 2 of the rc6
parity programme, Task 9; the spelling S1 the maintainer approved, decision P2-1). A module is a class, and
each extension is a class whose class-side methods are its definitions:

```smalltalk
PBModule subclass: #ErpCrmModule.
ErpCrmModule class >> moduleName  ^ 'erp_crm'.
ErpCrmModule class >> depends     ^ #('erp_labels').
ErpCrmModule class >> extensions  ^ { ErpCrmOpportunity }.

PBExtension subclass: #ErpCrmOpportunity.
ErpCrmOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpCrmOpportunity class >> currency ^ 'USD'.
ErpCrmOpportunity class >> label
  ^ [:this | (PBCodec pyStr: this inherited label) , ', expected ' , (PBCodec pyStr: this expected) , ' ' , (PBCodec pyStr: this currency)].
```

A record is read through a reader: `(aSnapshot view: aRecord) label`. Python's self is the block's first
argument (written this), a `PBObjectView`. A method formats a value with `PBCodec pyStr:` where Python formats it
with an f-string or `str()`, so that its answer is proto_db's (decision P2-22). Which modules exist is the set of loaded `PBModule` subclasses
(`PBModuleDirectory image`); loading a module's file with `Import from:` installs its code. No class takes an
entity's name: by convention a module class is the module name in CamelCase followed by `Module`, an
extension class the module's CamelCase followed by the last segment of the registry name.

| Message | Meaning |
|---|---|
| `PBModule class >> moduleName`, `depends`, `extensions`, `dataDirectory` | What a module class defines: its registry module name (a non-empty String), the modules it depends on (an Array of names, `#()` by default), its extension classes in declaration order (the order decides the chain; `#()` by default), the directory of its data files (`nil` by default). |
| `PBModule class >> declaration` | The `PBModuleDeclaration` the class compiles to, its source the class name (decision P2-8's texts name it). The extensions must be an Array of `PBExtension` subclasses, each once (`PBValidationError` otherwise); then each extension class's declaration. A module class with no `moduleName` is refused ("A module name must be a non-empty str, not None"). |
| `PBExtension class >> extends`, `parents` | What an extension class defines: the registry name it extends, and the registry-name parents it adds (`#()` by default). `typeName`, `supertypes`, `entity` and `descriptors` are the declarations of S1-D ([Declarations](#declarations-descriptors-intents-invariants-and-type-declarations)). An extension class is a direct subclass of `PBExtension` (or `PBRelationship` for a relationship type); a subclass of another extension class is `PBValidationError` "Module '<m>', extension class <C>: an extension class is a direct subclass of PBExtension or PBRelationship, not of <S>; a subclass would inherit its superclass's declarations" when a registry is built (decision P2-24); for a type declaration the text adds "; a type declaration names its supertypes with supertypes (here <C> class >> supertypes ^ #('<the superclass's typeName>'))", the parenthesis only when the superclass declares a type. |
| `PBExtension class >> declarationFor: aModuleName` | The `PBExtensionDeclaration` of the class in that module: its qualname is the class name; its definitions are the descriptors and intents of `descriptors`, in their order, then the class-side selectors the class defines itself, less `reservedSelectors` (`extends parents typeName supertypes entity descriptors`, decision P2-11), in code-point order (protoST keeps no declaration order; the order of one extension's definitions changes no answer), then the two fields a `'validity'` adds; its semantic declarations are the entity fields, `kind`, `supertypes` and the invariants as `'constraints'` (see Declarations). A method answering a block is a method definition (a `PBExtensionMethod`); any other answer is a data default, evaluated now and checked by `PBDefinition data:module:registryName:definition:` (an atom inside is refused with the definition named). Refused with `PBValidationError` "Module '<m>', extension of '<r>': definition '<selector>': …": a keyword selector ("a definition is a unary class-side selector, not a keyword selector (<class> class >> <selector>)"), a binary selector, a selector starting with `_`, a DBObject API name (`registry.py:484-492`'s texts), a block taking other than 1 to 3 arguments. |
| `PBExtensionMethod >> value: aView value: aPBCall` | The argument rule. A block `[:this | …]` answers a unary message; `[:this :arg | …]` a message of one keyword; `[:this :arg :keywords | …]` a message of one or more keywords, the first keyword's argument in `arg` and the others in a Dictionary keyed by keyword without its colon (Python's keyword arguments; empty for one keyword). Any other message is `PBValidationError` "Module '<m>', extension of '<r>': definition '<name>': the block answers <a unary message, a message of one keyword, a message of one or more keywords>, not the message #<selector>"; a keyword given twice is refused too. Two `PBExtensionMethod`s are equal when they come from one extension class and selector, so two compilations of the same classes build equal registries. |
| `PBExtensionMethod >> accepts: aSelector` | Whether the argument rule takes the message aSelector names: a unary message for a block of one argument, one keyword for two, one or more keywords for three. An entity version answers a module's method only when it does (decision P3-46). |
| `PBModuleDirectory class >> modules: anArray` | A `PBModuleClassDirectory` of the module classes anArray (an Array of `PBModule` subclasses, each once; `PBValidationError` otherwise). Nothing is compiled here. |
| `PBModuleDirectory class >> image` | A `PBModuleClassDirectory` of every `PBModule` subclass loaded at the time of each lookup: a class loaded later with `Import from:` is found by the next build. |
| `PBModuleClassDirectory >> declarationNamed: aName` | The declaration of the module aName, compiled now from the one class that declares it (`PBModule class >> declaration`), or `nil` when none does. Two classes declaring aName are `PBValidationError` "Module '<m>' is already declared at <class>; it cannot be declared again at <class> (one registry module name has one declaration in a process)" (`registry.py:309-313`, decision P2-8); an extension class another module class lists too is `PBValidationError`; a refusal of the compilation is signalled as it is, and any other `Error` its classes signal while compiled (a method referring to a global that did not load) is `PBNotSupportedError` "Module '<m>' cannot be compiled from <class>: <error>" (`proto_db`: "Module <m> cannot be imported from <path>: <error>", `registry.py:732-745`). Other classes are read without being compiled, and one that signals while read (its `moduleName`, its `extensions`, an extension class's `typeName` or `supertypes`) is taken to declare nothing there. So a broken module class refuses only the builds whose list names its module, as `proto_db`'s `Registry.build` imports only the listed modules (`registry.py:664-745`); a class whose `moduleName` signals has no module name a list can name, so the refusal of a listed module no class declares names it ("…; the module class <class> cannot answer its moduleName (<error>) and may be its class"). |
| `PBModuleClassDirectory >> names` | The module names the classes declare, sorted, each once; nothing is compiled (a class answering no module name, an abstract module class, is left out). |
| `PBObjectView >> record`, `registry` | The record; the reader's registry (`nil` when the version lists no module): a snapshot's, a transaction's (its binding's), or the space's fallback for `aSpace view:`. |
| the view's own selectors | Answer before resolution, as Python members do: `record`, `registry`, `at:`, …, and Object's (value, copy, …). A definition or an own attribute of such a name is read through `at:` (decision P2-19). |
| unary send of a name the view does not understand | The definition's answer: a data default or an attribute as it is, a method's answer, `nil` on a miss (`o.name`, R150; decision P2-18). Resolved from the start of the linearization at every send, so a module loaded later overrides a definition even when an earlier module's method sends it (open recursion). A selector starting with `_` or a DBObject API name (`oid`, …) is not an attribute name: `MessageNotUnderstood`. |
| keyword send `name: x …` | The method `name` called by the argument rule; a data default, an attribute or a miss called with arguments is `PBValidationError` (`PBResolution invoke:on:call:`). |
| `PBObjectView >> at: aName` | `o[name]`: aName checked as an attribute name (`resolveItem:in:registry:`'s texts), then the value, a `PBBoundMethod` for a method, `nil` on a miss. The only way to read a definition named like one of the view's own selectors (value, copy, `record`, …). |
| `PBObjectView >> includes: aName` | `name in o`: whether aName is defined, an own attribute holding `nil` included; `false` for anything that is not an attribute name. |
| `PBObjectView >> resolve: aName`, `linearization` | The `PBResolved` of aName (`resolve:in:registry:` semantics) and the record's linearization, through the reader's registry, asked for only when needed. |
| `PBObjectView >> inherited` | Inside a method: a `PBInheritedView`, the lookup from the position after the running extension (Python's self._super()): `this inherited label`, `this inherited at: 'label'`; `nil` past the end (R150, R170). Its refusals are `PBResolution resolve:in:registry:after:`'s. A view made by a reader has no running extension: `PBUserError` "inherited outside a registry method: <view> was made by a reader (aSnapshot view:), not passed to a method by its registry, so it has no running extension". A receiver that escapes its method has none once the method has returned: "inherited outside a registry method: <view> ran a method that has returned, so it has no running extension". A `PBInheritedView` made during the method keeps its position. `this inherited includes: 'label'` is `"label" in self._super()`: whether a definition is found after the running extension (a field passed over counts), `false` for anything that is not an attribute name; it differs from `this includes:` as `SuperProxy.__contains__` differs from `DBObject.__contains__` (`deviations.md`, "The object view"). The `PBInheritedView` is not a value: a record refuses it as any unsupported value, and its `=` and `hash` are `PBUserError` ("A PBInheritedView is a transient lookup, not a value; it is never compared"), as `SuperProxy.__eq__` raises. |
| `PBObjectView >> =`, `hash`, `printOn:` | Equal when the records are equal, the running extensions are equal, and the registries are: a view in a method compares the registry it holds; a view made by a reader compares the reader's module directory and the set of modules its version lists, which decide the registry (R257), so equality never builds a registry and never signals. `PBObjectView(<record>)`. |
| `PBObjectView class >> new` | `PBUserError`: views are made by readers (`aSnapshot view:`, `aTransaction view:`, `aSpace view:`). |
| `PBObjectView class >> record: aRecord reader: aReader context: aReadContextOrNil` | A view whose lookups take aReadContextOrNil (a `PBReadContext`: the implicit parents of a record, the cells a computed value reads); `record:reader:` passes `nil`, the plain view of `aSnapshot view:`. The frames of the methods it runs, and their `inherited` lookups, keep the context. An entity version reads the names its registry defines through one (phase 3, Task 20; decision P3-46). |
| `PBBoundMethod >> value`, `value:`, `value: anArgument keywords: aDictionary`, `receiver` | A method bound to a view (`view at: 'label'`): called as a unary message, with one keyword, or with the first argument and the other keywords (non-empty Strings without a colon, `PBValidationError` otherwise); each call runs on a fresh frame of the method. `receiver` is a view of the record that records where the method was found and is not itself running a method. |

The registry is asked for only when a lookup needs it, as `proto_db`'s resolution does (decision P2-2): an
own attribute never needs it, nor a record whose linearization holds no registry name, so a database that
lists a module this image has no Smalltalk version of still reads those. The test-only modules are in
`tests/conformance/_rc6_registry_fixture.st` and `tests/conformance/_rc6_catalog_fixture.st`; the module `base`
ships with the library (below), as do the tutorial's `erp_*` modules and the semantic kit's `acme_*` modules.

The shipped modules. `src/protobase.st` imports `'base'` only; a program loads any other with
`Import from: 'protobase/modules/<module name>'`, which also loads the modules it depends on. Each file is the Smalltalk version
of the `proto_db` v2.0.0rc6 module of that name in `examples/tutorial/` (the `erp_*` modules) or
`docs/kit/semantic/` (the `acme_*` modules; every class comment cites the Python lines it ports). For each,
`tests/interop/rc6_module_records.sh` checks that installing it over an empty database plans what `proto_db` plans
(`PBRegistry installPlanFor:over:from:`), that the module list and catalog an install would write (computed by the
test) equal `proto_db`'s, that the registry of that list holds the same extensions and
definition kinds, and that its catalog Module item equals `proto_db`'s `compose.module_contributions`. Method
answers: the `'label'` of `'erp_labels'` and the refusal of `'move_to'` (`'erp_model'`), `'confirm'` and
`'add_line'` (`'acme_sales'`) through a view, the session refusal of a call that binds and the bind error of one
that does not, equal `proto_db`'s for the calls the method-answer vectors cover
(`tests/conformance/rc6_method_answers.st`, decision P2-22), as does `PBCodec pyStr:` for rc6's `str()` of each
leaf kind the codec decodes, and the `'label'` of `'erp_crm'`, which reads the Computed `'expected'` (phase 3, Task
7). What `'move_to'`, `'add_line'` and `'confirm'` answer when they run in a session is crossed with rc6 since
phase 5, Task 11 (`tests/unit/intents_run.st`, entity-write cases of group task11); every other method answer is not
verified.

| File (`src/protobase/modules/`) | Module | Depends on | Declares |
|---|---|---|---|
| `base.st` | `'base'` | | `read_data_file` on the registry name `'base'` (below) |
| `erp_model.st` | `'erp_model'` | | six types: `erp.Group`, `erp.User`, `erp.Membership` (a relationship), `erp.Person`, `erp.Opportunity` (an invariant and the intent `'move_to'`), `erp.Quote` (a relationship) |
| `erp_sales.st` | `'erp_sales'` | `'erp_model'` | twenty types of the sales side, with the enumerations `erp.OrderState` (enforced, with a lifecycle) and `erp.Carrier` (described) |
| `erp_unknown.st` | `'erp_unknown'` | `'erp_model'` | the Field `'expected_close'` on `erp.Opportunity`, with `'unknown_allowed' -> true` |
| `erp_labels.st` | `'erp_labels'` | `'erp_model'` | the data default `'currency'` and the method `'label'` on `erp.Opportunity` |
| `erp_crm.st` | `'erp_crm'` | `'erp_labels'` | `'currency'` and `'label'` again, the method calling `this inherited label`; it reads the Computed `'expected'`, evaluated for the record |
| `erp_forecast.st` | `'erp_forecast'` | `'erp_model'` | the Fields `'close_date'` and `'title'` (relabelled) on `erp.Opportunity`; the type `erp.KeyContact`, a person |
| `erp_rules.st` | `'erp_rules'` | `'erp_model'` | the invariants `'amount_cap'` (level `'warned'`) and `'positive_amount'` (level `'audited'`) on `erp.Opportunity` |
| `erp_regions.st` | `'erp_regions'` | `'erp_model'` | the optional Field `'region'` on `erp.Opportunity`, the Aggregate `'won'` on `erp.User` |
| `erp_regions_required.st` | `'erp_regions_required'` | `'erp_model'` | the Field `'region'`, required |
| `erp_positive.st` | `'erp_positive'` | `'erp_model'` | the structural invariant `'positive_amount'` |
| `erp_positive_warned.st` | `'erp_positive_warned'` | `'erp_model'` | the invariant `'positive_amount'` at the level `'warned'` |
| `erp_pricing.st` | `'erp_pricing'` | `'erp_model'`, `'erp_sales'` | `erp.PriceAgreement` (an identified relationship with a validity period) and `erp.PriceQuote` |
| `acme_sales.st` | `'acme_sales'` | | five types of the semantic demo: `acme.core.Company`, `acme.sales.Customer` (the Aggregate `'committed'`, an enforced invariant), `acme.catalog.Product`, `acme.sales.OrderLine` (a relationship, the Computed `'amount'`), `acme.sales.Order` (the Aggregate `'total'`, the intents `'add_line'` and `'confirm'`) |
| `acme_delivery.st` | `'acme_delivery'` | `'acme_sales'` | the Field `'delivery_date'` on `acme.sales.Order`, and its `'number'` relabelled `'Order no.'` |

Their intents run in a semantic session over a transaction (phase 5, Task 11; see Intents); through a view an intent
is refused. A Computed and an Aggregate are evaluated when
read (phase 3, Tasks 7 and 12b; decision P3-20; see Declarations).

### Declarations: descriptors, intents, invariants and type declarations

`src/protobase/declarations.st`: the semantic declarations of `proto_db` rc6 (`semantic/descriptors.py`: Field,
Enum, Computed, Aggregate, Relation, Role, RelationTo, Invariant, intent, Validity; `semantic/classes.py`: the
checks of a semantic class and of an Extension) in the declaration spelling S1-D the maintainer approved
(decision P2-11; phase 2, Task 9d). An extension class answers, beside `extends` and `parents`:

| Class-side selector | Meaning |
|---|---|
| `typeName` | Instead of `extends`: a type declaration (Python's semantic class), its registry name the type name (a dotted name, `PBTypeRegistry isValidName:`). A subclass of `PBRelationship` (a `PBExtension` subclass) declares a relationship type. |
| `supertypes` | A type declaration's supertypes (an Array of type names), which are also its registry parents; they stand for Python's bases, so a type is a relationship type when a supertype is one (a loaded extension class declares it as one). |
| `entity` | The entity fields: an Array of Associations (or a Dictionary) keyed `meaning label help synonyms key certification abstract disjoint_with complete identified validity`; a String label or help means `{'und' -> text}` (R267); `'validity'` is a `PBValidity`. |
| `descriptors` | An Array, in declaration order, of descriptors, intents and invariants. The descriptors and intents are the catalog's elements in that order; the invariants follow, in their own order (Python's `__constraints__`). |

```smalltalk
PBExtension subclass: #AcmeSalesOrder.
AcmeSalesOrder class >> typeName ^ 'acme.sales.Order'.
AcmeSalesOrder class >> entity   ^ { 'meaning' -> 'A customer''s order'. 'label' -> 'Order'. 'key' -> #('customer' 'number') }.
AcmeSalesOrder class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int' with: { 'required' -> true. 'label' -> 'Number' }.
      PBFieldDescriptor named: 'state' type: (PBEnum values: #('open' 'confirmed' 'cancelled')) with: { 'default' -> 'open' }.
      PBRelationDescriptor named: 'customer' target: 'acme.core.Customer' with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'orders' }.
      PBRelationToDescriptor named: 'lines' target: 'acme.sales.OrderLine' with: { 'role' -> 'order'. 'ordered' -> true }.
      PBAggregateDescriptor named: 'total' with: { 'over' -> 'lines'. 'sum' -> 'amount'. 'maintained' -> true }.
      PBIntent named: 'confirm' with: { 'meaning' -> 'Confirm the order'. 'requires' -> 'state == ''open''' }
        do: [:this | nil] }.
```

| Message | Meaning |
|---|---|
| `PBFieldDescriptor class >> named: aName type: aType` [`with: options`] | A stored attribute; aType is a value kind (`bool int decimal str bytes float date time datetime timedelta uuid list tuple map`, R268) or a `PBEnum`. Options: `required default unit indexed unknown_allowed transitions` and the semantic keywords `meaning label help group order synonyms examples caveats sensitivity certification deprecated ext`. |
| `PBComputedDescriptor class >> named: aName expression: anExpression` [`with: options`] | A computed attribute: an expression text (parsed, R277) or a tree (checked); a block is refused (`proto_db`'s callable Computed is Python-only, R276). Option `'unit'`. |
| `PBComputedDescriptor class >> named: aName languages: anArray with: options` | A computed attribute defined in Python (spelling S3-P, decision P3-11): its catalog item is `proto_db`'s for a callable Computed, `kind 'computed'` and `languages ['python']`, with no expression; anArray is exactly `#('python')`, anything else is `PBValidationError`. Option `'unit'` and the semantic keywords. Reading its value is `PBNotSupportedError` (P3-4). |
| `PBAggregateDescriptor class >> named: aName with: options` | An aggregate over a role: `'over'` (required), exactly one of `'sum'` (an attribute path) and `count`, `where`, `'maintained'`, `'unit'`. |
| `PBRelationDescriptor class >> named: aName target: aType with: options` | A simple link: `'cardinality'` (required: a relation spelling such as `many-to-one`, stored as its two ends, or an end for a relation without an inverse), `'inverse'`, `'ordered'`, `'index_by'`, `'binding'`, `'on_delete'`. |
| `PBRoleDescriptor class >> named: aName target: aType` [`with: options`] | A role of a relationship: `'inverse'`, `'ordered'`, `'index_by'`, `'binding'`, `'on_delete'`, `'inverse_cardinality'`. |
| `PBRelationToDescriptor class >> named: aName target: aType with: options` | The inverse end of a relationship's role: `'role'` (required), `'ordered'`, `'cardinality'`. |
| `PBEnum class >> values: anArray` [`with: options`] | The values of a str field; options `name` (a dotted name), `'enforced'` (a named enumeration only), `'meaning'`. |
| `PBValidity class >> default`, `start:end:kind:`, `with: options` | The record period of a type (kind `date` or `'datetime'`); its two fields are added to the declaration unless it declares them, each a Field of the period's kind (the start required). |
| `PBInvariant class >> expression: anExpression with: options` | An entity-level constraint: `'meaning'` (required), `'enforced'`, `message`, `name`, `'level'`, `'examples_conforming'`, `'examples_violating'`. Unnamed, it is named `PBInvariant nameOf:` its tree (R279). `element: aScope` answers its Constraint item. |
| `PBIntent class >> named: aName with: options do: aBlock` | An intent: `'meaning'` (required), `'requires'` (an expression), `'commutes_with'`, `'parameters'` (an Array of `name -> type`: a value kind, a type name, a type declaration class or nil). The block follows S1's argument rule: `[:this | ...]` for no parameter, `[:this :arg | ...]` or `[:this :arg :keywords | ...]` for one, `[:this :arg :keywords | ...]` for more. |
| `PBIntent >> = other`, `origin` | Two intents are equal when they are one declaration: the same name and element, and the same declaring extension class (`origin`, the class whose `descriptors` declared it), or, when neither has one, the same block; an intent a class declared never equals one no class declared. Each registry build evaluates an extension class's `descriptors` again, so two builds of one module list hold equal intents and build equal registries; two extension classes declaring alike intents hold two intents (decision P2-24). `hash` is the name's. |
| `PBIntent >> bind: aPBCall` | The call's arguments by parameter name (a Dictionary), bound as `proto_db` binds an intent's (`inspect.Signature.bind`): the message's first argument positional, its other keywords by name; a call that does not bind is `PBValidationError` `Intent '<name>': <bind error>` with Python's text. Through a view an intent binds first, then is refused off a semantic session. |
| `aDescriptor element`, `anIntent element` | The catalog item it contributes, a fresh Dictionary: the fields it states, none at its default (`kind 'field'` for a Field). |
| `aDescriptor valueFor: aRecord registryName: aName registry: aRegistry [implicit: aContext] running: anArray` | What reading it answers for aRecord: as `valueFor:`, but a Computed or an Aggregate is evaluated, or refused, as `PBResolved >> value` describes, its cells read through aContext (a `PBReadContext`, or an implicit-parents block or nil, which read none); anArray holds the computed attributes being evaluated (pairs `{record. name}`), so a cycle is refused. |
| `aDescriptor valueFor: aRecord` | What a lookup that reaches it answers: a Field's default or `PBResolution undeclared`; `nil` for an end; for a Computed or an Aggregate, its value for aRecord with no registry and no cells (`valueFor:registryName:registry:implicit:running:` with nils; decision P3-20). |
| `PBDeclarationChecks class >> certifiedBy: aName on: aDate` | `proto_db`'s `Certified`: the certification text "certified by <name> on <date>". |

Options are an Array of Associations (or a Dictionary) keyed by Python's keyword names; a keyword given twice is
refused. Every refusal is `PBValidationError` with Python's text "<where>: <detail>", where names the descriptor
(`Field 'number'`, `Relation 'customer', cardinality`; [deviations](deviations.md)). The compiler
(`declarationFor:`) refuses, with `classes.py:249-293`'s texts: `typeName` together with `extends`; `parents` on a
type declaration; `supertypes` on a plain extension; a `PBRelationship` subclass without `typeName`; a
`PBRoleDescriptor` outside a relationship type; `'identified'` on an entity type; `'validity'` on a relationship that is
not identified and has no relationship type among its supertypes; a validity bound declared as another field; two constraints named alike;
an unknown or malformed entity field; a descriptor or intent named with `_`, a DBObject API name or a reserved
selector, or named like a selector of the class; an intent named like a session primitive (`create update link
unlink relate`); a descriptor answered by a class-side method of its own instead of `descriptors`. The first refusal
of a declaration with several faults is Python's: the entity fields in their declared order (an Array of
Associations; a Dictionary in the order of the keys above), the constraints, the period fields, then the intents'
names. A plain extension that declares a `PBRoleDescriptor` is of a relationship (`kind 'relationship'`). Two
enumerations of one name that differ within a module are refused when its module item is computed, with the two
Enumeration items in Python's repr (`compose.py:385-386`).

Through a view, an intent is refused as `proto_db` refuses a call on a version no semantic session gave
(`classes.py:454-466`): `PBUserError` "The intent '<name>' of '<type name>' is invoked on a version obtained from a
SemanticSession; this version was not", the type name of the record's class (`PBObject`'s is
`proto_db.core.dbobject.DBObject`). An intent runs in a semantic session over a transaction (phase 5, Task 11; see
Intents).

Tests: `tests/unit/declarations.st` (every element and refusal, the compiler), `tests/unit/descriptor_resolution.st`
(descriptor hits through `PBResolution` and views), `tests/unit/invariant_redeclaration.st` (`PBInvariant nameOf:`
across the class's redeclaration), `tests/conformance/rc6_catalog_modules.st` (the catalog fixture's module items
equal `catalog_model.json`'s), `tests/conformance/rc6_catalog_resolution.st` (rc6's resolution of the catalog
fixture's descriptors, recorded by `tests/interop/py_rc6_catalog_resolution_vectors.py`: 7 objects, 17 names each).
Resolution parity with rc6 is verified for the recorded shapes only (decisions P2-15 and P3-20); other shapes are not
verified.

### The module base: PBBaseModule, PBDataFile

`src/protobase/modules/base.st`, imported by `src/protobase.st`, so every program has it in its image
(`proto_db`'s `modules/base.py`, rulings R204-R209; phase 2, Task 10). No other class may declare the module
`base`: two classes of one module name are refused by `PBModuleDirectory image`.

| Message | Meaning |
|---|---|
| `PBBaseModule` | The module `base`: `moduleName` `'base'`, no dependencies, no `dataDirectory`, one extension, `PBBaseModuleBase`. Installed first in every database that installs a module (`installModule:`); the registry name `base` is the last parent of every other registry name (R204). |
| `PBBaseModuleBase` | Its extension of the registry name `base`, with one definition, the method `read_data_file`. A module overrides it and reaches it through `inherited` (this inherited read_data_file: path module: m binary: b). |
| `read_data_file`, sent to a view with the path and, optionally, the keywords module: and binary: | Python's `read_data_file(path, *, module=None, binary=False)`: `PBDataFile read: aPath for: this keywords: aDictionary`: the content, a String decoded as UTF-8 or, with binary: true, the ByteArray (see `PBDataFile`). |
| `PBDataFile class >> read: aPath for: aView keywords: aDictionary` | In `base.py`'s order: a keyword other than module and binary is `PBValidationError` "read_data_file() got an unexpected keyword argument '…'"; a view with no registry is `PBUserError` "read_data_file() called with no registry current"; with no module, `askingModuleOf: aView`; then `directoryOf:in:` the view's registry; then `checkPath:directory:module:`; then `readInside:module:path:joined:`, and the bytes it answers decoded with `utf8Decoded` unless binary: is true. The keyword binary: changes no check. |
| `PBDataFile class >> readInside: aDirectory module: aName path: aPath joined: aJoined` | `base.py`'s `_read_inside` (phase 4, Task 21): opens aJoined with `openOptions` (`#(#read #nonBlocking)`, so a FIFO cannot hold up the open); `PBValidationError` "read_data_file(): the path <repr> of module <m> is not a regular file" unless `BinaryFile >> stat` says a regular file (a FIFO, a device, a directory); the descriptor's real path (`BinaryFile >> realPath`) checked with `check:inside:path:module:`, or, when it is `nil`, the real path after the open, checked and accepted only when `isSameFileAs:` says it names the file opened ("read_data_file(): the file <repr> of module <m> changed while it was opened"); then every byte, read from that descriptor, which is closed on every exit. A missing file raises the open's `FileDoesNotExist`, another failure of the open its `FileSystemError`, unchanged. The open, the descriptor's path and the real path after the open are the seams `_open:`, `_descriptorPathOf:` and `_realPathAfterOpen:in:` (`base.py`'s `_open`, `_descriptor_path`, `_realpath_after_open`; `tests/unit/base_module_swap.st` replaces them). |
| `PBDataFile class >> askingModuleOf: aView` | The module of the registry method that asked (R208): from aView through the calling frames (`PBObjectView >> _caller`), the first frame that does not run a definition named `read_data_file`, so an override passing `module: nil` on keeps the asker. A view made by a reader is not a registry method, nor is a receiver that has escaped its method once the method has returned (a method that answers its receiver, a bound method's `receiver`): `PBUserError` "read_data_file called outside a registry method: pass module: to name the registry module whose data file it reads". A helper a method calls with its receiver during the method asks as that method (deviations.md). |
| `PBDataFile class >> directoryOf: aName in: aRegistry` | The real path (`FileReference >> realPath`) of the module's `dataDirectory`, a String or a `FileReference`; a relative one is resolved against the process's working directory. A name that is not a module of aRegistry is `PBValidationError` "read_data_file(): module '<m>' is not in the registry ('base', …)"; no `dataDirectory` is `PBNotSupportedError` "read_data_file(): module '<m>' has no directory (its module class declares no dataDirectory)", and one that is not a directory "… (its module class declares the dataDirectory '<d>', which is not a directory)". |
| `PBDataFile class >> checkPath: aPath directory: aDirectory module: aName` | The checks that need no file, `base.py:123-150`'s texts (`PBValidationError`): "read_data_file(): the path must be a non-empty str, not <repr>" (anything but a non-empty String, a Symbol included); "the path <repr> holds a NUL character"; "the path <repr> is absolute; a data file is named relative to its module's directory" (`isAbsolute:`: a first character `/` or `\`, or `:` as the second, on every platform: /x, \x, C:x, C:\x, UNC paths); "the path <repr> leaves the directory of module <m> (<directory>)" when the real path of aDirectory joined with aPath (`realPathOf:in:`: symbolic links resolved, `..` folded, a link of a loop kept unresolved, as CPython's non-strict `os.path.realpath`) is not aDirectory or inside it (`check:inside:path:module:`; a real path that is not absolute is not inside). Answers the joined path. |


### The space binding

`src/protobase/binding.st`: `proto_db`'s `_SpaceRegistries` on the read side (rc6 parity phase 2, Task 9a;
decisions P2-10, P2-12 to P2-14). The space adopts the list of its own committed install (phase 5, Task 7).

- **Binding.** The first transaction of a database binds it, in its space, to the module list of its snapshot
  (`__currentModules`, `base` first), building nothing (decision P2-2): a database that lists a module this
  image has no Smalltalk version of still starts transactions and reads plain roots. The registry of a binding
  is built from the space's module directory at the first lookup that needs it, and published once in the
  binding: transactions on one binding share one registry. A transaction keeps the binding it started with
  for its life.
- **The mismatch.** A transaction whose snapshot lists a list the space never adopted (another process
  installed a module) starts and reads plain data; its first resolution through the registry is
  `PBValidationError` "Database 'db': registry built for modules ['base', 'm1'] but the database lists ['base',
  'm1', 'm2']; there is no automatic rebuild: call PBObjectSpace >> reloadRegistry: 'db' to rebuild it" (the
  lists in Python's list form; decision P2-12). There is no automatic rebuild.
- **Adopted lists.** The space adopts the list of the first start and every list `reloadRegistry:` binds; they
  are never pruned. A transaction on an adopted list never mismatches: when its version orders after the bound
  one (`{ label. version }`, label 0 outside cluster mode) the database is bound to it, otherwise the
  transaction gets a binding of its own and the database's binding does not move.
- **reloadRegistry:** reads the list the database lists now, builds a fresh registry and binds the database to
  it, also to a version that orders below the bound one, unless a newer binding appeared meanwhile. There is no
  per-process registry cache, so there is nothing to invalidate (decision P2-13).
- **As-of reads** (snapshots, history entries, pagers) never bind, rebind or take part in the fallback: a
  snapshot builds its own version's registry (`PBSnapshot >> registry`).
- **The fallback** (`aSpace view:`, `fallbackRegistry`): the one distinct non-empty module set the space's
  databases are bound to (a database listing no modules is ignored; two orders of one set are one list, R257),
  the most recent binding's registry; `nil` when none is bound, so a lookup that reaches a registry name is
  `PBNotSupportedError` "… needs a registry …". A database a transaction found stale (another list than its
  binding's) is the mismatch, first. Several sets are `PBUserError` "A record viewed through the space
  (PBObjectSpace >> view:, which names no database) needs a registry, and the databases of this space list
  different modules ('a', 'b'): view it through a transaction or a snapshot of the intended database
  (PBTransaction >> view:, PBSnapshot >> view:)".
- **Cluster mode.** A binding whose origin (`{ label. epoch }` of its space root) orders above the coordinator's
  committed root (after `forceRejoin` on a survivor) is replaced by the next transaction whose origin is the
  committed one, and marked stale (the fallback's mismatch) by any other transaction on an earlier version.

Both refusals answer `listedModules` (`PBDBError`), the module list they are about, where `proto_db` sets
its `ProtoDBError.listed_modules`: the list the database lists (the mismatch) or the list this process cannot load (a failed
build, also a snapshot's).

| Message | Meaning |
|---|---|
| `PBSpaceRegistries class >> space: aSpace` | Made by the space's constructor; nothing bound. |
| `listedIn: aDatabaseRoot database: aName` | The module names the version lists (`#()` without `__currentModules`, `nil` when its read fails or it is not registry state), a copy. What a transaction start binds, read once per version: the space keeps, per database, the pointer of the last roots dictionary whose list was read and that list; a `nil` read is never kept (decision P2-25). |
| `started: aName names: anArray key: aKey origin: anOrigin` | A transaction starts (`proto_db`'s `_SpaceRegistries.started`, every branch): binds the database when unbound; answers the binding the transaction keeps, or `nil` (a mismatch, marked stale). Builds nothing. |
| `registryOf: aBinding database: aName` | The binding's registry, `nil` for an empty list, built on first need outside every table change and published once. |
| `boundFor: aName names: anArray key: aKey origin: anOrigin` | The registry for a transaction that kept no binding, or the mismatch. |
| `fallback` | `PBObjectSpace >> fallbackRegistry`. |
| `reload: aName` | `PBObjectSpace >> reloadRegistry:`. |
| `committedOrigin` | `{ label. epoch }` of the coordinator's committed root, `nil` without a coordinator or root. `_committedOrigin: aBlock` replaces it, once, for tests. |
| `table`, `bindingOf: aName` | The current `PBBindingTable` (immutable: `bound`, `adopted`, `stale`, `seq`, `boundFor:`, `adoptedFor:`, `staleFor:`; `withBinding:for:`, `withStale:for:`, `withoutStale:` answer new tables) and a database's `PBBinding` (`names`, a copy, `seq`, `key`, `origin`, `registry`). |

Every change of the table is a compare-and-set loop on a protoST Atom whose attempt computes the new table and
the answer from the table it read and does nothing else; nothing holds a lock, and a registry is built outside
the loop. Tests: `tests/unit/registry_binding.st`, `registry_binding_concurrency.st` (actors),
`tests/interop/rc6_binding_mismatch.sh` (the mismatch text and the reads before and after `reloadRegistry:`
against `proto_db` rc6).

### Expression text

`src/protobase/exprtext.st`: the text form of `proto_db`'s expression language (R277), read side, as rc6 has it
(`proto_db/semantic/expressions.py`: `parse(text)`, `check_ast(tree)`, `dependencies(tree)`; `descriptors.py`: `invariant_name(tree)`).
Phase 2 of the rc6 parity programme, Task 9b, part of the declaration side brought forward from phase 3
(decisions P2-9, P2-11). Evaluation and `to_planner(tree)` are the next section's (phase 3, Tasks 7 and 14a);
composition is the catalog model's (Task 8).

An expression is a tree, a nested list `[operator, argument...]`. A tree given to these messages is an Array, an
OrderedCollection or a `PBFrozenList` per node; a `PBTuple` is not a node, as a Python tuple is not.

| Message | Meaning |
|---|---|
| `PBExpressionText class >> parse: aString` | The tree of a text: an Array whose first element is the operator String (nested nodes are Arrays too); a constant is `{'const'. value}` with a String, an Integer or a Decimal (the subset has no other literal: `None`, `True` and `False` are keywords, refused; a float literal is refused as an exponent or a suffix is). The grammar is the subset's, not Python's: names and dotted paths (`'attr'` nodes), string literals in single or double quotes with the escapes `\\`, `\'` and `\"`, integers and decimals written `digits.digits` with the ASCII digits only, a `-` before a number, `+ - * /`, the six comparisons (not chained), the words and, or and not and parentheses. `a and b and c` is one `'and'` node; `(a and b) and c` is not flattened. A refusal is `PBValidationError` "Expression text, column <n>: <message>" with `proto_db`'s message and column (1-based, in code points): `'in'`, `'is'`, a call, `//`, `**`, a keyword such as `None`, an unknown character, a bad escape, an unterminated string, a malformed number. More than 128 open parentheses and `'not'`s is refused at the 129th. The tree is then checked (`check:`): a refusal reads "Expression text: <the check's text>". A text that is not a String is `PBValidationError` "An expression text is a str, not <class name>" (the Smalltalk class; `proto_db` names the Python type). |
| `PBExpressionText class >> check: aTree` | `check_ast(tree)` outside queries: every node's operator and arity, a `'const'` node's value canonical (`PBCodec canonical:`; `PBUnknown default` and `PBNoValue default` pass, as the value itself), names and path steps non-empty Strings, the 'over' of an aggregate a role name, a via or a root, a via's origin `['self']`, `['root', name]` or `['cell', name]`, and no node deeper than 128 (the root at depth 1). `'root'` and `'cell'` are refused outside queries. A reserved operator (`'exists'`, `'all'`, `'reach'`) is `PBNotSupportedError`; every other refusal is `PBValidationError` with `proto_db`'s text. Answers aTree. |
| `PBExpressionText class >> check: aTree inQuery: aBoolean` | The same; `true` accepts the origins `'root'` and `'cell'` (`check_ast(tree, in_query=True)`). |
| `PBExpressionText class >> dependencies: aTree` | The Set of Strings aTree reads from its own element: the first step of every `'attr'` node, the 'over' role of an aggregate and the first role of a via from `['self']`. What an aggregate's term and where read belongs to its members; a via from a root or a cell reads nothing of the element. The tree is checked as in a query first. |
| `PBInvariant class >> nameOf: aTree` | The name of an unnamed invariant (R279): `'invariant_'` and the first 8 hex digits of the SHA-256 of the tree's canonical msgpack (`PBCodec`), byte for byte `proto_db`'s: `committed <= credit_limit` is `'invariant_9d9f212a'`. An atom in the tree is `PBValidationError` "an expression holds no atoms, not a <class name>". |
| `PBExpressionText class >> maxExpressionDepth`, `reservedOperators`, `arithmeticOperators`, `comparisonOperators`, `aggregateOperators`, `predicateOperators` | `MAX_EXPRESSION_DEPTH` (128), `RESERVED`, `ARITHMETIC`, `COMPARISONS`, `AGGREGATES`, `PREDICATES`. |

**Code points.** The tokenizer classifies code points as Python's str does (`str.isspace`, `str.isalpha`, `str.isalnum`,
`str.isidentifier`, `keyword.iskeyword`), and quotes what it refuses with Python's `repr` (a code point
`str.isprintable` refuses is escaped: `'\u200b'`). protoST's Character knows ASCII and Latin-1 only, so the classes
are tables of code-point ranges, `PBUnicodeClasses` (`src/protobase/unicodeclasses.st`, generated by
`tools/gen_unicode_classes.py` with the rc6 venv's Python 3.14.6, Unicode 16.0.0): `isSpace:`, `isAlpha:`,
`isAlnum:`, `isXidStart:`, `isXidContinue:`, `isPrintable:`, `isKeyword:`, `unicodeVersion`.

**Unary minus.** A `-` before a number is Python's unary minus on the literal: an Integer is negated, and a Decimal
is negated in Python's default decimal context, as `proto_db`'s parser leaves it: 28 significant digits, rounded
half even, and a zero made positive. `-1.2345678901234567890123456789012` is the constant
`-1.234567890123456789012345679`, the exact ties `-1.0000000000000000000000000005` and
`-1.0000000000000000000000000015` are `-1.000000000000000000000000000` and `-1.000000000000000000000000002`, and
`-0.0` is the constant `0.0`; a literal without a `-` keeps every digit (all recorded vectors). The rounding is
`PBDecimalMath negated:` ("Decimal arithmetic" under [Values](#values)), so the context's exponent limits apply as
in Python and are checked against it by the Decimal vectors: a zero's exponent is clamped into Etiny -1000026 and
Emax 999999, a value below Etiny is rounded to it, and a literal whose negation exceeds Emax
(`-1E+1000000`) signals `PBDecimalTrap` of kind `#overflow`, as `proto_db`'s parser raises `decimal.Overflow`.

The parser is `proto_db`'s operator-precedence parser, step for step (an operand stack and an operator stack,
no recursion), and the check and the dependencies walk with explicit stacks, so no text or tree exhausts the
stack. Tests: `tests/unit/expression_text.st`; `tests/conformance/rc6_expression_text.st` runs the 251
expression text vectors (`tests/conformance/vectors-expression-text/`, recorded from rc6 by
`tests/interop/py_rc6_expression_text_vectors.py`: every expression text of the corpus modules, the texts and
trees of rc6's parse and static-check tests, and protoBaseST's own negation (exact ties included), Unicode and token cases), comparing
the tree, the refusal's class and text, both checks, the dependencies and the invariant name.

### Expression evaluation: PBExpressionEvaluator, PBExpressionReader, PBKinds

`src/protobase/evaluate.st` (phase 3, Task 7): `proto_db` rc6's normative evaluation of a tree on one element
(evaluate, fold_terms and describe_operand of `proto_db/semantic/expressions.py`; in_kind of `semantic/kinds.py`).
Class side only.

| Message | Meaning |
|---|---|
| `PBExpressionEvaluator class >> evaluate: aTree element: anElement cells: aCellsOrNil defaults: aDefaultsOrNil reader: aBlockOrNil` | aTree evaluated with anElement (a record, a map, or a handle followed first) as the current element. aCellsOrNil maps a cell name to its record (anything answering `at:ifAbsent:`); without it, reaching an identity handle is `PBUserError` "Evaluating this expression reaches the identity handle '<name>': pass a reader that reads cells". aDefaultsOrNil holds the catalogued defaults of anElement's own type (name -> value; no other record reached has them). aBlockOrNil, `[:record :name | ...]`, answers what a record reads for an attribute it does not hold, after those defaults (`PBMissing default` for nothing). |
| `PBExpressionEvaluator class >> evaluate: aTree element: anElement reader: aReader`, `evaluate: aTree element: anElement` | The same over a `PBExpressionReader` (a subclass may read roots by overriding `root:`), or with no reader at all. |
| `PBExpressionEvaluator class >> foldTerms: anOperator values: aCollection` [`skipped: aBlock`] | rc6's fold_terms: the aggregate `'sum'`, `'count'`, `'min'`, `'max'` or `'avg'` of the terms aCollection, as an aggregate folds them; aBlock receives the number of `PBUnknown` terms skipped, when there are some. |
| `PBExpressionEvaluator class >> compare: aLeft op: anOperator with: aRight` | D28's comparison (rc6's compare of `proto_db/query/terms.py`), the one a planner term matches with. |
| `PBExpressionEvaluator class >> describeOperand: aValue` | How a refusal names an operand, by its kind and never its value: `'an int'`, `'a Decimal'`, `'None'`, `'a missing value'`, `'an identity handle'`, `'a record of type proto_db.core.dbobject.DBObject'` (a record with no class of its own, a `PBOpaqueAtom` or a converted `PBEntityRecord`, by its stored type name, as rc6 names an opaque atom), `'a collection (List)'`, ... (rc6's texts). |
| `PBExpressionReader class >> cells: aCellsOrNil defaults: aDefaultsOrNil element: anElement fallback: aBlockOrNil`, `new` | rc6's `Reader`: `cell:`, `root:` (refused here), `default:name:`, `follow:`, `members:`, `period:` (none). `withAgentRules` answers the same reader under the agent-query rules (R283): a comparison, or a `'min'` or `'max'`, of two present orderable values of different kinds is `PBValidationError` instead of false. |
| `PBExpressionEvaluator class >> toPlanner: anAst defaults: aCollection`, `toPlanner: anAst` | rc6's to_planner (plan Task 14a, decision P3-23): the planner condition equivalent to anAst, or `nil` when it must run as a residual. A comparison of a one-step `'attr'` (no dotted path, no `@` name) with a `'const'`, either way round (the operator mirrored), is `PBTerm path:op:value:`; `'and'`, `'or'` and `'not'` of such are `PBAnd`, `PBOr` and `PBNot` (one operand: that operand). Anything else is `nil`: two attributes, a path, arithmetic, an operand no index orders, a constant `PBMissing`, `PBUnknown` or `PBNoValue` (the term refuses them), and a comparison on a name of aCollection, the fields that declare a catalogued default (an index sees them missing where evaluation sees the default). The tree is checked first as in a query (`PBExpressionText check:inQuery:`). |
| `PBKinds class >> kindOf: aValue` | The catalog's value kind of a constant: `'bool'`, `'int'`, `'decimal'`, `'float'`, `'str'`, `'bytes'`, `'datetime'`, `'date'`, `'time'`, `'timedelta'`, `'uuid'`, or nil. |
| `PBKinds class >> inKind: aKind value: aValue` | aValue in the numeric kind it is declared to have: an Integer of a `'decimal'` term is the same number as a Decimal of exponent 0; anything else is aValue. |

The answer is a canonical value, `PBMissing default` (absent), `PBUnknown default`, `PBNoValue default`, a
Boolean, or for a `'via'` or a bare `'root'` a `PBTuple` of the members reached, each once, in first-reached
order. As in rc6, a tree is checked node by node as evaluation reaches it (so `["or", true, ...]` never checks
what follows); check the whole tree with `PBExpressionText check:` first.

- **Arithmetic** (`+ - * /`, R264) takes Integers and finite Decimals: two Integers stay an Integer under `+`, `-`
  and `*`; any other pair computes exactly in rc6's exact context (`PBDecimalMath`), and `/` is always the Decimal
  quotient at 28 digits rounded half even, so `1 / 3` is `0.3333333333333333333333333333`. A zero divisor (`0`,
  `0.00`, `-0`) is `PBValidationError` "division by zero in '/'", checked before dividing: no infinity is ever
  answered. A quotient outside the range of decimals is `PBValidationError` "Operator '/' cannot give its result:
  it is outside the range of decimals". A Float, a Boolean, a String, nil or a non-finite Decimal operand is
  `PBValidationError` naming the operator, also when the other operand is absent. An operand `PBUnknown` gives
  `PBUnknown`, else one `PBNoValue` gives `PBNoValue`, else an absent one gives absent (D83).
- **Comparisons** are D28's: absent, unknown and no value are never equal or ordered (`!=` included); `==` is
  order-key equality (`1 == 1.0` decimal is true, `true == 1` is false); an ordering holds only within one type
  rank, so a comparison across kinds is false.
- **Logic** (`'and'`, `'or'`, `'not'`) takes Booleans; an absent, unknown or no-value operand counts as false; `'and'` and
  `'or'` stop at the first operand that decides.
- **Paths**: `['attr', a, b]` follows the one role a (a handle through the cells, a version-bound reference to its
  version) and reads b; the last step reads the stored own attribute, then the default, else absent.
- **Members**: a via, a bare root and an aggregate's 'over' reach each member once (a handle by its cell name, a
  version-bound reference by its entity and version, a record by its oid); an entry record `{member, key}` stands
  for its member; an absent root or role has no members (R265); a role holding anything else is refused.
- **Aggregates**: `'sum'` folds `+` from the Integer 0, `'count'` counts members, `'min'` and `'max'` keep the first least or
  greatest term by order key (a term without one, a list or NaN, is refused), `'avg'` is the quotient of the sum by
  the number of terms; an absent, unknown or no-value term contributes nothing, and `'min'`, `'max'` and `'avg'` of
  nothing are absent.

Tests: `tests/conformance/rc6_expressions.st` runs the 119 entries of the section expressions of the rc6 manifest (111 plain, 5
with cells, 3 with defaults), each result compared as its notation description, so a Decimal by its text;
`tests/unit/expression_evaluate.st` ports rc6's evaluation tests (`test_semantic_expressions.py`,
`test_semantic_unknown.py`).

### Stored catalog items: PBCatalogItems

`src/protobase/catalogitems.st`: the stored `Module` records of a version's semantic catalog, read into items as
`proto_db` rc6 reads them (`catalog/model.py` `from_atoms(catalog)`: `_read_dictionary`, `_read` and `_read_value`,
`model.py:615-684`). Phase 2 of the rc6 parity programme, Task 9c (decisions P2-9, P2-16). Every part `from_atoms(catalog)` reads is read, in its
order and with its checks (`'module_set'`, `'modules'`, `'entities'`, `'code_entities'`, the enumerations, `'ext'`;
`model.py:542-560`), and the modules are answered. Only `check_model(model)`, which `from_atoms(catalog)` runs next, and the
loading rule are phase 3: `PBCatalogModel fromCatalog:` adds check_model (Task 8), the loading rule is the session's ([not done](not-done.md)).

| Message | Meaning |
|---|---|
| `PBCatalogItems class >> moduleItemsIn: aSnapshotOrTransaction` | A Dictionary from module name to its item, read from the version's `__semanticCatalog`; nil when the version has none. A value of another type is `PBCorruptionError` "Semantic root '__semanticCatalog': its value is a <type>, not a proto_db.catalog.SemanticCatalog" (`catalog/atoms.py:755-768`, <type> Python's name of the value's type). |
| `PBCatalogItems class >> moduleItemsOf: aSemanticCatalog` | The same for a `PBSemanticCatalog`, every part of it read (a malformed `'module_set'`, `'entities'`, `'code_entities'`, enumerations or `'ext'` is refused as a malformed Module is); anything else is `PBCorruptionError` "A semantic catalog is a proto_db.catalog.SemanticCatalog, not a <type>". |
| `PBCatalogItems class >> catalogValue: aValue` | aValue when it is nil or a `PBSemanticCatalog`; otherwise the refusal of `moduleItemsIn:`. |
| `PBCatalogItems class >> withoutInstallMarkers: anItem` | A copy of a Module item without `'keys_enforced'`, `'invariants_enforced'` and `'value_types_enforced'`, the markers an install writes (`semantic/store.py:569-570`). |
| `PBCatalogItems class >> moduleItem: aName in: aRegistry` | The Module item of the code module aName (`compose.py` `compose.module_contributions`, :395-414): `name`, `version` `'1'`, `depends` when it has some, its semantic extensions in load order (an extension that states semantic declarations or declares a descriptor or an intent), and the named enumerations of their fields, by name. An extension's item states `module`, `extends`, its `entity` (`kind` `'relationship'` when some extension of the registry declares the type a relationship, then the entity fields, `'abstract'`, `'disjoint_with'`, `'complete'` and `'identified'` only when true or non-empty, then `supertypes`) and its `elements`: the descriptors' and intents' items in definition order, then the invariants', each with scope `'aggregate'` when it reads a maintained aggregate of the type or a registry-name ancestor declared by the module or one it depends on, `'entity'` otherwise. A module aRegistry does not contain is `PBValidationError` "Semantic composition: the registry [...] does not contain the module '<name>'". The order of the elements is the declarations' (two orders are two items). |
| `PBCatalogItems class >> moduleSetIn: aSnapshotOrTransaction` | The stored catalog's `'module_set'`, an Array of names in its order; nil without a catalog. |
| `PBCatalogItems class >> plain: aValue`, `stored: aStoredItem matches: aCodeItem` | `plain:` turns maps into Dictionaries and sequences (`PBTuple`, `PBFrozenList`, Array, OrderedCollection) into Arrays at any depth (`semantic/store.py` `_plain`); `stored:matches:` is whether the stored item without its install markers equals the code item, both plain (`store.py:568-571`, before the strength rules of phase 3). |
| `PBCatalogItems class >> describe: anItem` | The `PBNotation` description of an item or of one of its values: a Dictionary is a `'map'` (keys sorted when they are all Strings), an Array a `'list'`, every other value as `PBNotation describe:` describes it. |
| `PBCatalogItems class >> fieldKindsOf: aCatalogRecordClass`, `entityMapKinds`, `collectionKinds`, `fieldDefaults`, `installMarkers`, `catalogRoot` | The tables of `catalog/atoms.py` the reading follows: each field's value kind, in the class's `fieldOrder` (the names and their order come from `catalog.st`; Module, Extension, Enumeration, Attribute, Role, Constraint, Intent, Expression, Entity, Relationship), the fields an Extension's `'entity'` map may state, the kinds whose empty value is the default, `FIELD_DEFAULTS`. |

**Items.** An item is a Dictionary of the fields the record holds, by catalog name; a field the record type does
not list (a later revision's) is skipped. A field that is not required is omitted at its default: an empty
collection (names, elements, a map, `'ext'`, ...), the `FIELD_DEFAULTS` value (`false` for the flags, `'internal'`
for `'sensitivity'`, `'identity'` for `'binding'`, `'restrict'` for `'on_delete'`, `true` for a Constraint's `'enforced'`,
`false` for an Enumeration's), compared by type and value (`'required'` stored as 0 is kept), and an Extension's
`'entity'` map whose fields are all at their defaults (its `'kind'` at `'entity'`). Elements are items (an Array), an
`'expression'` or `'requires'` the item `{'ast' -> tree}`, a `@tup` of names, values or parameters an Array (a parameter
an Array of two Strings), a map (`'label'`, `'help'`, `'ext'`, `'entity'`, `'transitions'`, each map of `'examples_*'`) a
Dictionary; text, flags, integers, canonical values and trees are the stored values. A malformed record is
`PBCorruptionError` "Malformed semantic catalog record at <path>: <detail>" with `proto_db`'s path
(`modules['m'].extensions[0].elements[2].expression`) and detail ("a tuple, not a FrozenList", "a
proto_db.catalog.Extension, not a str", "'colour' is not an entity-level field", "a tuple of maps", ...).

Tests: `tests/unit/catalog_module_items.st` (a hand-built catalog, each malformed record and part, the kind tables against
`fieldOrder`); `tests/interop/rc6_catalog_items.sh` (37 hand-built catalogs answered by rc6 and by protoBaseST, compared, and
rc6's texts found in the unit test);
`tests/conformance/rc6_catalog_modules.st` (the catalog vector's items equal `catalog_model.json`'s `'modules'`);
`tests/interop/rc6_corpus_module_items.sh` (every database of the rc6 corpus that holds a catalog or lists modules,
compared exactly with rc6: the stored items with `from_atoms(...)["modules"]`, the code items with
`compose.module_contributions`, and whether each stored item matches its code).

### PBAtom, PBTypeRegistry, PBOpaqueAtom

`PBAtom` is the base of everything persisted. `PBTypeRegistry` maps type tags to classes.
Applications meet them through `registerAtomClass:` and through a record read from a file.

| Message | Meaning |
|---|---|
| `PBAtom >> oid`, `tag`, `pointer`, `isSaved`, `isLoaded`, `knownOid`, `state`, `stateAt:` | Identity and the stored fields (`state` and `stateAt:` of a linked collection record `#whole`, see [Linked collections](#linked-collections); the engine reads `_state` and `_stateAt:`, which record nothing). An atom's oid is its record's; an atom not stored draws a version-4 UUID in memory on first need (`proto_db` D21). Atoms are `=` when one object or sharing an oid. |
| `PBAtom class >> typeName`, `typeAliases`, `requiredFields`, `persistedFields`, `integerFields`, `slotFields`, `unloadedAt:storage:` | The class-side declaration. |
| `PBTypeRegistry class >> register:` | As `registerAtomClass:`. |
| `classForTag:`, `tagFor:`, `isRegistered:`, `nameOfTag:`, `nameOfTagOrNil:` (the same name, nil where `nameOfTag:` signals `PBCorruptionError`), `canonicalTag:`, `writerTag:`, `isTag:sameTypeAs:`, `recordShapeForTag:`, `unloadedAtomFor:at:storage:`, `checkOpaqueName:`, `aliasOf:`, `isValidName:`, `builtinNames`, `builtinCount` (40), `registryAliases`, `catalogAliases`, `evolutionAliases`, `isReadOnlyAlias:` | Lookup. An unregistered application name gives `PBOpaqueAtom`; an unknown `proto_db.` name is `PBCorruptionError`. The aliases 22 to 39 (formats 5, 6 and 8) have the classes of the next section (`isReadOnlyAlias:` names them; the name is historical: they are written since phase 5), and `register:` refuses an application class declaring any of their names (`PBValidationError`). |

A `PBOpaqueAtom` is a record of a type with no class here (decision D59). It answers `typeName`,
`tag`, `at:` and `attributeNames`; every other message, and its use where a built-in type is
expected, is `PBNotSupportedError` naming the type. It is never re-written: a reference to it is
kept byte for byte.

### Registry and catalog records (read since 0.5.0, written since phase 5)

The 18 built-in types of aliases 22 to 39 (`proto_db` 2.0.0rc6) are read, and since phase 5 (Task 5) built and
written byte for byte as rc6 writes them, each at its format (a catalog record with an evolved field at 8). Their
classes are in `src/protobase/catalog.st`; the construction of an attribution is in `attribution.st`.

| Alias | Class | Type name | Feature (format) |
|---|---|---|---|
| 22, 23 | `PBModuleList` (`modules`), `PBRegistryCatalog` (`entries`) | `proto_db.registry.ModuleList`, `.Catalog` | `registry` (5) |
| 24 to 34 | `PBSemanticCatalog`, `PBCatalogModule`, `PBCatalogExtension`, `PBCatalogEntity`, `PBCatalogRelationship`, `PBCatalogAttribute`, `PBCatalogRole`, `PBCatalogIntent`, `PBCatalogConstraint`, `PBCatalogExpression`, `PBIntentRecord` | `proto_db.catalog.SemanticCatalog`, `.Module`, `.Extension`, `.Entity`, `.Relationship`, `.Attribute`, `.Role`, `.Intent`, `.Constraint`, `.Expression`, `.IntentRecord` | `'catalog'` (6) |
| 35 to 39 | `PBAttribution`, `PBStatement`, `PBValidationReport`, `PBMigration`, `PBEnumeration` | `proto_db.catalog.Attribution`, `.Statement`, `.ValidationReport`, `.Migration`, `.Enumeration` | `'semantic_evolution'` (8) |

| Message | Meaning |
|---|---|
| `PBModuleList >> entries` | The stored `(name, depends)` pairs in installation order, as `name -> depends` Associations (depends an Array). A `modules` that is not a tuple, a pair that is not a non-empty String and a tuple of non-empty Strings, or a name listed twice is `PBCorruptionError` "Registry root '__currentModules': …" with `proto_db`'s texts (`ModuleList.entries`). |
| `PBModuleList >> names` | The installed module names, `base` first: a list that does not start with `base` (another writer's) is read as if `base` preceded it (R235). |
| `PBRegistryCatalog >> at: aName`, `names` | The catalog object of a registry name, or `nil`; an entry that is not a plain `PBObject` (no subclass) with aName among its persisted parents is `PBCorruptionError` (`Catalog.get`). `names`: the registry names, in key order. An `entries` that is not a `PBDictionary` is `PBCorruptionError`. |
| `PBRegistryRoots class >> modulesIn: aRoots`, `catalogIn: aRoots`, `root: aName in: aRoots class: aClass` | The value of a registry root in a version's roots dictionary (`aSnapshot _root objects`), or `nil` when it is absent. A value of another class is `PBCorruptionError` "Registry root '<name>': its value is a <type>, not a <type name>: it is not registry state", <type> Python's name of the value's type (`registry.registry_root`). |
| `PBRegistryRoots class >> listedModulesIn: aRoots`, `listedModulesOrNilIn: aRoots` | The module names `__currentModules` lists, `base` first, `#()` when it is absent (`registry.listed_modules`); the second answers `nil` where the first signals `PBCorruptionError` (`transactions._listed_modules`). |
| `PBCatalogRecord >> at:`, `hasField:`, `fieldNames`, `state` | The stored fields of a catalog record (24 to 39): `at:` answers the stored value or nil; `fieldNames` is sorted. |
| `PBCatalogRecord class >> fieldOrder`, `requiredFields` | The field order of `proto_db`'s `_fields` (the order it writes them) and its `_required_fields`. A stored record without a required field is `PBCorruptionError` when loaded, as `Atom` load. |
| `PBAttribution >> asDictionary` | The fields `agent on_behalf_of activity source` present; a missing `'agent'` or a field that is not a non-empty `String` is `PBCorruptionError` (`proto_db`'s `Attribution.as_dict`). |
| `PBCatalogRecord class >> withFields: aCollection` (the 16 catalog classes) | A new, unsaved record holding the fields aCollection (Associations name -> value, or a Dictionary), in `fieldOrder`, each value canonical as a record attribute's (UNKNOWN and NO_VALUE accepted). rc6's `_CatalogRecord.__init__` refusals, `PBValidationError`: "<type> has no fields [...]; its fields are [...]" (the unknown names sorted), then "<type> lacks the required fields [...]", then the type's own check: "Invalid intent record: ...", "Invalid statement: ...", "Invalid validation report: ...", "Invalid migration: ..." with rc6's texts (`fieldsProblem:`). A field given twice, or a name that is not a String, is `PBValidationError` (Python's keywords cannot express either). |
| `PBModuleList class >> modules: aCollection`, `new` | `ModuleList(modules=...)`: the (name, depends) pairs (Associations or two-item sequences, depends a sequence), stored as a tuple of tuples, unchecked (rc6 checks them when read: `entries`); `new` holds none. A pair of another shape is `PBValidationError`. |
| `PBRegistryCatalog class >> entries: aPBDictionary`, `new` | `Catalog(entries=...)`, kept as given (checked when read: `at:`, `names`); `new` is `PBValidationError` "... lacks the required fields ['entries']" (rc6's `Catalog()` is a `TypeError`). |
| `PBAttribution class >> agent: aString`, `fields: aCollection`, `problemOf: aValue` | An attribution checked as `transactions._checked_attribution` checks it: aCollection a Dictionary (a `PBItemMap` or a `PBFrozenDict` included) or an Array or OrderedCollection of Associations; refused with `PBValidationError` "Invalid attribution: <problem>", <problem> rc6's attribution_problem (`problemOf:`, the one check `asDictionary` and `PBStatements attributionProblem:` use): "an attribution is a mapping of [...], not a <type>", "an attribution has no fields ...; its fields are [...]", "an attribution names its agent", "the attribution fields [...] are not non-empty text"; a name given twice: "an attribution names the field '<name>' twice". The commit that carries one is Task 6's. |
| `new` (the 16 catalog classes), `with:value:` (all 18 classes) | `new` is `withFields: #()` (each catalog type has a required field, so each refuses it); `with:value:` is rc6's `_Immutable` refusal, `PBUserError` "<Name> is immutable; cannot set '<field>'" (<Name> the last part of the type name). |
| `PBFormat class >> rootWriteVersion` (7), `rootVersionOver: anArray` | rc6 `ROOT_WRITE_VERSION` and next_root_version (`format.py` 246-262): the highest of 7 and the versions in anArray (each an Integer, 0 for none, else readable: `PBValidationError`). The publisher and the cluster round pass the replaced root's version and the storage's written version (`PBFileStorage >> writtenVersion`). |
| `PBRootRecord class >> version:segment:offset:epoch:` | A root record of the given version, one it encodes as given: an Integer from `writeVersion` (4) to the last of `readableVersions` (8); any other, versions 2 and 3 included, is `PBValidationError` naming it; `segment:offset:epoch:` is version 4 (the base version; every root protoBaseST publishes, standalone or in a cluster, is version 7 or above since phase 4). `encode` writes the record's version (at least 4). |
| `PBNotSupportedError class >> semanticGateText: aCheck reason: aReason` | The text of the write gate's refusal of a key left refused (`PBSemanticWriteGate`, decisions P5-2 and P5-46): "This write is checked by the semantic layer in proto_db (aCheck); protoBaseST refuses it: <aReason>". The reason is a String (`PBUnexpectedError` otherwise); no key of the gate is left refused. |
| `PBLogEntry >> version`, `PBLoggedRoots >> version`, `PBLogScan >> version` | The storage format version of an acceptor log entry (4, or 5 to 8 for a kind-7 entry), of the highest accepted root of a log, and the header version (2 or 3) of a scanned framed log. |
| `PBFormat class >> readableVersions` (`#(2 3 4 5 6 7 8)`), `writeVersion` (4), `featureVersions`, `versionOfFeatures:` | The format versions and the features that raise them (`proto_db/storage/format.py`); `writeVersion` is the version of a segment of format-4 records. |
| `PBFormat class >> featuresOf: anAtom`, `evolvedFieldsOf: aTypeName` | The features of an atom's record (its tag, state and persisted parents); the fields of a catalog type that make its record semantic_evolution (`_EVOLVED_FIELDS`, `#()` for another type). |
| `PBAtomEnvelope >> features`, `formatVersion` | The features of the envelope's record and the version it is written at, at the least (rc6 record_version). `encode` writes every format: the key p last for a record with parents. |
| `PBFileStorage >> writtenVersion` | The highest segment version this storage instance wrote (4 before any record of a later format; rc6 written_version). `pushAtom:` writes a record into a segment of its version or above: the segment receiving records is sealed and a new one started at the record's version when it is lower (R151). |
| `PBFormat class >> featuresOfTag:state:hasParents:` | The sorted features a record uses (`'payload_features'`): the feature of its type, a field of a catalog record that belongs to `'semantic_evolution'`, an Extension whose `'entity'` map states `'abstract'`, `'disjoint_with'`, `'complete'`, `'identified'` or `'validity'`, a Role bound or `'lineage'` binding, and `'parents'`. The `@unknown`/`@novalue` rule is added with those values (phase 1, Task 3). |
| `PBFormat class >> featureOfTypeAlias:`, `versionOfTypeAlias:` | The feature and format version of an alias 22 to 39. |

## Collections

All inherit from `PBIndexedCollection` (`proto_db`'s `IndexedCollection`). Every write answers a
new version. Values, keys and elements pass through `PBCodec canonical:` at once; a key or
element that is not orderable (a NaN, a list, a map) is `PBValidationError`. Every write
maintains the collection's indexes in the same step ([Collections gain](#indexes)), vector indexes
included; a collection holding an index of an unknown kind is read only (`PBNotSupportedError`
naming it; ruling IQ5a). An index on an unregistered extractor fails any change that evaluates the extractor
(`PBValidationError` naming it), as in `proto_db`.

**Common** (`PBIndexedCollection`):

| Message | Meaning |
|---|---|
| `PBList new`, `PBDictionary new`, ... | An empty collection. |
| `count`, `size`, `isEmpty`, `notEmpty` | The persisted count (`size` is a synonym). |
| `do: aBlock`, `elements` | The elements in the collection's own order; `elements` as an Array. |
| `indexNames`, `getIndex: aName`, `indexes` | The indexes, sorted; `nil` when absent. |
| `PBEqualityIndex name: aString keySpec: aPBKeySpec unique: aBoolean`, `anIndex isUnique` | A unique equality index (phase 4, Task 13; rc6 R29, B6): a second element under one key is `PBValidationError` in the own view and `PBConflictError` on the `#indexGroup` unit over a concurrent commit; `PBMissing` and `nil` never count; an unorderable key is refused. the field 'unique' is persisted only when true, after 'member_tokens'; `isUnique` is false for every other index. |
| `PBPurity extracting: aBlock`, `isExtracting`, `checkNotExtracting: aString`, `checkNotHoldingRoot: aString` | The purity contract (phase 4, Task 13; rc6 `purity.py`, R27, P-C): inside `extracting:` (where every extractor runs) a transaction read is `PBUserError`; an extractor reached with the space root held is `PBUnexpectedError`. `PBRootHeld during: aBlock`, `isHeld` is the root-held scope. Both scopes are `ScopedValue` bindings (protoST 0.19.0; phase 4, Task 21, decision P4-100), read without a signal, so no handler of the application sees them. |

A collection version keeps no operation log (phase 4, Task 8): its selectors (opLog, logComplete,
isMergeable, rebaseOnto:, markConsumed, consumed) are gone, with the blind-write merge they served
(`proto_db` rc6 R11; the CHANGELOG lists them).

**PBList.** Zero-based positions; a negative position counts from the end; a position out of
range or not an Integer is `PBValidationError`.

| Message | Meaning |
|---|---|
| `getAt: i` | The element. |
| `setAt: i value: v`, `insertAt: i value: v`, `removeAt: i` | `insertAt:` with `i` = count appends. |
| `appendFirst: v`, `appendLast: v`, `extend: aCollection`, `head: n`, `tail: n` | `extend:` of nothing answers the receiver. |
| `sliceFrom: a to: b` | Python slice rules; `nil` is an open end. |

**PBDictionary** (a tree ordered by order key) and **PBHashDictionary** (a tree by hash key;
buckets of key-value tuples):

| Message | Meaning |
|---|---|
| `getAt: k`, `getAt: k default: d`, `has: k` | Keys are compared by order key: `1`, `1.0` and `Decimal 1.00` are one key; `true` is another. |
| `setAt: k value: v`, `removeAt: k` | `removeAt:` of an absent key answers a new version with the same content. |
| `keys`, `values`, `items`, `keysAndValuesDo:`, `do:` | `items` are Associations. `PBDictionary` iterates in key order, `PBHashDictionary` in hash order. |
| `PBDictionary >> keyAtPosition: i` | The key at the 0-based position `i` in key order, in O(log n) by the node counts; a negative `i` counts from the end (P4-8). Out of range: `PBValidationError` ('Dictionary position 6 out of range for a dictionary of 6'), and so is a position that is not an Integer. `PBDictionary` only, as `proto_db`'s `Dictionary`: a hash order has no reference. |
| `PBDictionary >> keysAfter: aKey`, `keysAfter: aKey do: aBlock` | The keys after aKey in key order (an Array), or walked lazily into aBlock, which may leave early. aKey need not be a key. `PBDictionary` only (pre-flight F17): a hash order has none to walk. On a linked version each step records the range from aKey (inclusive) to the key about to be given, and an exhausted walk the range from aKey to the end (R68, P4-85). |
| `PBDictionary >> positionOf: k` | The 0-based position of `k` in key order, in O(log n); `k` is found by its order key. An absent key is `PBValidationError` ('The key 35 is not in the PBDictionary', A-4). |

**PBSet**: `add:`, `remove:`, `has:`, `union:`, `intersection:`, `difference:` (the operand is a
set or anything answering `do:` except a String). They fold `add:` and `remove:`, so the log
records each element's intent.

**PBCountedSet**: `add:` (one occurrence more), `remove:` (one fewer; the last takes the element
out; an absent element answers a new version with the same content), `countOf:`, `has:`, `count`
(distinct elements), `totalCount` (all occurrences), `items` (element to count),
`keysAndValuesDo:`.

**PBRepeatedKeysDictionary**: `getAt:`, `has:`, `keys`, `values`, `items`, `keysAndValuesDo:`,
`totalCount`. Read only; its writes are a non-goal.

**Indexes** are decoded, kept, maintained and queried (0.3.0: [Indexed queries](#indexed-queries-030)): `PBEqualityIndex`, `PBRangeIndex`
(`PBKeyGroupIndex`), `PBVectorIndex` (`dim`, `metric`, `backend`, `params`, `centroids`,
`trainedSize`, `storeEntries`, and the rest of [Vector indexes](#vector-indexes)). On all: `name`, `keySpec`, `hasMemberTokens` (false for an index
written by format 3), `totalCount`. `PBIndexSet` (`names`, `get:`, `size`, `isEmpty`) holds a
collection's indexes.

## Values

The canonical values of the format, and what each is in protoST. Equality between stored values
and dictionary keys follows the format's order keys, never protoST's `=`.

| Format kind | protoST class | Notes |
|---|---|---|
| nil, bool, int, float, str, bytes | `nil`, `true`/`false`, `Integer`, `Float`, `String`, `ByteArray` | an integer outside -2^63..2^64-1 is `{"@int": hex}`; floats keep their 64 bits; a string holding a lone surrogate is refused |
| decimal | `Decimal` (protoST `lib/decimal.st`) | to-scientific-string; sign, exponent, trailing zeros kept |
| date, time, datetime, timedelta | `CalendarDate`, `TimeOfDay`, `DateTime`, `TimeSpan` (protoST `lib/calendar.st`) | fixed offsets and `UTC`; no IANA wall-clock conversion |
| uuid | `UUID` (protoST `lib/uuid.st`) | 16 bytes in RFC 4122 order |
| list | `PBFrozenList` | an `Array` or `OrderedCollection` is copied into one when written |
| tuple | `PBTuple` | orderable when its items are; may be a key |
| map | `PBFrozenDict` | insertion order kept; a protoST `Dictionary` is refused |
| missing | `PBMissing default` | only in index keys |
| unknown, no_value | `PBUnknown default`, `PBNoValue default` | format 8 (`'semantic_evolution'`, D83): valid only as the direct value of a record attribute; see below |
| mutable | `PBMutableObject` | |
| ref | the atom, loaded on access | `PBUnresolvedRef` when decoded without a resolver |
| opaque atom | `PBOpaqueAtom` | |

Everything else (`Symbol` longer than six bytes, `Fraction`, `Character`, `Set`, `Bag`,
`Dictionary`, `Interval`, a block, any other object) is refused with `PBValidationError` naming
the class. A host subclass of a mapped class is stored as its base value.

- `PBFrozenList`, `PBTuple`: `withAll:` (an `Array`, `OrderedCollection`, `PBFrozenList` or
  `PBTuple`), `size`, `isEmpty`, `notEmpty`, `at:` (1-based, as Smalltalk's), `do:`,
  `keysAndValuesDo:`, `associations`, `asArray`, `=`, `hash`.
- `PBFrozenDict`: `withAssociations:`, `size`, `at:`, `at:ifAbsent:`, `includesKey:`, `do:`,
  `keysAndValuesDo:`, `keys`, `associations`, `=` (ignores order, as Python's dict equality).
- The three are protoST value classes (values phases 1-3, Task 13c fix round 2), and so are the key index of a
  `PBFrozenDict` (`PBMapKeyIndex`) and the map-key ids it keeps (`PBOrderKey`, `PBIdentityKey`): a reflective write
  (the kernel's instVarNamed:put: and instVarAt:put:) signals `ModificationForbidden`, and what a field holds is a value too (the
  items, keys and values are `ValueSequence`s, the index's ids a `ValueMap` whose list ids are `ValueSequence`s).
  `asArray`, `keys` and `associations` answer fresh Arrays; `copy` answers the value itself. The generated
  constructors and updates (_items:, _keys:_values:_index:) are private; a birth turns an Array or an
  OrderedCollection it is given into a `ValueSequence`. The slots an atom keeps, and the values of a record the
  atom cache keeps, are the state's `ValueSequence` too.
- `PBUnknown default` (the value exists and is not known) and `PBNoValue default` (it is known not to exist):
  singletons, ranks 16 and 17 of the order (`MISSING < nil < ... < a mutable handle < UNKNOWN < NO_VALUE`),
  payload 0, each equal only to itself; wire forms `{"@unknown": 0}` and `{"@novalue": 0}`. They are read as the
  direct value of a record attribute (`PBCodec decode:`, a record's state) and a `PBObject` may hold one in memory;
  inside a list, tuple or map, as a root, a cell, or a collection's element, key or value, they are refused
  (`PBValidationError` when written, `PBCorruptionError` when read). `PBCodec canonical: aValue forAttribute: aHolder`
  accepts them as the direct value; `canonical:for:` does not. A record attribute holding one is written as
  `{'@unknown': 0}` or `{'@novalue': 0}` (phase 5, Task 5), its record format 8, in a segment of version 8. A comparison operand that is one is
  `PBValidationError`; a key path that reads one answers `PBMissing default` (`PBKeySpec extract:`);
  `PBNotation describe:` answers `{'unknown': true}` / `{'no_value': true}`;
  `PBFormat featuresOfTag:state:hasParents:` answers `#('semantic_evolution')` for a record holding one.
- `PBMissing default`; `PBAtomPointer` (`segment:offset:`, `segmentBytes`, `segmentHex`, `offset`,
  `pythonText`); `PBUnresolvedRef` (`pointer:tag:`, `pointer`, `tag`). Both are value classes, as is
  `PBMutableObject` (Task 13c fix round 3, V-35): a pointer is shared by every transaction that reads its atom, and a
  reflective write into one signals `ModificationForbidden`. A host subclass of `PBMutableObject` is declared with
  protoST's valueSubclass:.
- `PBLegacyZoneDateTime`: a format-3 `["zone", key]` datetime, read lazily. `isLegacyZone` answers
  true (`DateTime >> isLegacyZone` answers false). It signals `PBNotSupportedError` whenever an
  answer needs the zone's offset. It is never written.
- `PBZoneKeys` (`release`, `includes:`, `size`): the pinned list of IANA zone keys (tzdata 2026e).

### Decimal arithmetic: PBDecimalMath

protoST's `Decimal` has no arithmetic; `PBDecimalMath` (`src/protobase/decimalmath.st`, decision P3-1) computes
as `proto_db`'s semantic layer does with Python's `decimal` module, over the coefficient and the exponent with
Integer arithmetic only (no Float anywhere), following the General Decimal Arithmetic specification. Class side
only; every answer is a `Decimal`. An operand is a finite `Decimal` or an Integer (read as Python's
`Decimal(int)`, exponent 0); an infinity, a NaN, a Float or anything else is `PBValidationError`, and so is a
`Decimal` Python cannot construct: an exponent below `PBDecimalMath minEtiny` (-1999999999999999997) or an
adjusted exponent above `PBDecimalMath maxEmax` (999999999999999999), libmpdec's limits on 64 bits.

| Selector | Context | Answer |
|---|---|---|
| `exactAdd: a to: b`, `exactSubtract: b from: a`, `exactMultiply: a by: b` | rc6's `_EXACT`: precision, Emax and Emin at CPython's limits (`MAX_PREC`, `MAX_EMAX` 999999999999999999, `MIN_EMIN`); traps InvalidOperation, Overflow, Inexact and Rounded | `a + b`, `a - b`, `a * b`, exact: a sum takes the smaller exponent, a product the sum of the exponents (`2.00 + 1` is `3.00`, `771.00 * 0.5` is `385.500`); a zero sum is `0` unless both operands are negative zeros |
| `divide: a by: b` | rc6's `_DIVIDE`: 28 digits, half even, Emax `MAX_EMAX`, Emin `MIN_EMIN`; traps InvalidOperation, Overflow and Underflow | the quotient at 28 digits, an exact one at the exponent nearest `a exponent - b exponent` (`6 / 3` is `2`, `1.20 / 2` is `0.60`, `2 / 3` is `0.6666666666666666666666666667`). DivisionByZero is not trapped there: a non-zero dividend over a zero is an infinity (rc6's evaluator refuses a zero divisor before it divides); `0 / 0` traps |
| `fixed: aDecimal` | Python's default context: 28 digits, half even, Emax 999999, Emin -999999 (Etiny -1000026); traps InvalidOperation, DivisionByZero and Overflow | the value rounded into the context, its sign kept (CPython's `_fix`; F10). The one rounding: `divide:by:` and the exact operations finish with the same method, in their own context |
| `negated: aDecimal` | as `fixed:` | Python's `-aDecimal`: a zero made positive, any other value with the other sign, then `fixed:`; `PBExpressionText _negated:` answers it for a Decimal |

A condition the context traps signals `PBDecimalTrap` (an `Error`, not a `PBDBError`: Python raises the
`decimal` module's own exception). Its `kind` is the class Python raises, first letter in lower case
(`#inexact`, `#rounded`, `#overflow`, `#underflow`, `#invalidOperation`, `#divisionByZero`), and its
`messageText` is `str()` of that exception, the trapped conditions in CPython's order:
`'[<class ''decimal.Overflow''>, <class ''decimal.Inexact''>, <class ''decimal.Rounded''>]'` for an exact
result above `MAX_EMAX`, `'[<class ''decimal.DivisionUndefined''>]'` (kind `#invalidOperation`) for `0 / 0`.
In the exact context, a result whose exponent falls below Etiny drops digits: `#inexact` when a dropped digit is
not zero, `#rounded` when only zeros are dropped. An exact sum or difference aligns the coefficient of the operand
with the larger exponent on the other's, as Python does, so `1E+1000001 + 1` is a coefficient of 1,000,002 digits
(about 1 s); an aligned coefficient of more than `PBDecimalMath exactDigitsBound` (2,000,000) digits is
`PBNotSupportedError`, never attempted (decision P3-10, with the measurements; one stored value reaches it, since
an rc6 sum folds from 0: `docs/deviations.md`). No digit count prints a large Integer and no rounding uses protoST's
`//` on two large ones, but the cost of every operation still scales with the input's size as one schoolbook
multiplication does, since protoCore multiplies large Integers schoolbook-style (`fixed:` of a 100,000-digit
coefficient takes about 20 ms, of a 1,000,000-digit one about 3 s); only the exponent gap is bounded.

To add up decimals, fold with `exactAdd:to:` from the Integer 0, as rc6's sum aggregate does (a left fold from the int
0, so `0 + 1E+1` is `10`): `lines inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each total]`.
The answer is a `Decimal` even when every operand is an Integer; a program that needs an Integer for whole
numbers keeps them apart, as rc6's evaluator does.

Tests: `tests/unit/decimal_math.st` runs the 2624 Decimal vectors (`tests/conformance/vectors-decimal/`,
recorded from Python by `tests/interop/py_rc6_decimal_vectors.py` through rc6's own context objects and vendored
by `tests/conformance/fetch_decimal_vectors.sh` with its pinned SHA-256): 124 hand-picked cases (mixed exponents,
60-digit coefficients, sums of a million digits, 2000-digit products below Etiny, each trap, terminating and non-terminating quotients, ties, Emax and Emin, Etiny, division
by zero, `0 / 0`, negative zeros) and 500 cases per operation drawn with the seed 20261220. A result's
printString equals Python's `str()` (a result of more than 4096 characters is recorded as runs of one
character and compared as the sign, coefficient and exponent its text denotes); a trap's kind and text are
compared whole.

## Errors

`PBDBError` (an `Error`) is the root. These mirror `proto_db/errors.py`, so `on: PBLockingError do:`
means the same in both languages. `PBTimeoutError` is not protoST's `TimeoutError`.

| Class | Meaning |
|---|---|
| `PBValidationError` | An argument or value is refused when written or used |
| `PBReferenceError` (under `PBValidationError`) | A snapshot or version does not belong to this database |
| `PBClosedError` (under `PBValidationError`) | The space or storage is closed |
| `PBConstraintError` (under `PBValidationError`) | A structural rule of the model is broken by a write (rc6's `ProtoConstraintError`, phase 5 Task 9): `constraint` names it (`<type>.<element>.required`, `.cardinality`, `.value_type`), `meaning` says it, `entity` is the cell or nil, `values` the values involved (withheld for a personal or secret field) |
| `PBDataLayerRefusal` (under `PBValidationError`) | The data extensions and data types in force do not compose over the code layer (`PBStatements compose:into:`; rc6's `DataLayerRefusal`) |
| `PBUserError` | Misuse: a transaction used after its end, a lock not held |
| `PBCorruptionError` | Stored data is damaged or malformed |
| `PBClusterProtocolError` (under `PBCorruptionError`) | Bytes received on a cluster connection are not a valid protocol-17 frame or message (16 in phase 4 between Tasks 19 and 20, 14 before), or fail frame authentication |
| `PBNotSupportedError` | Valid, but outside what the prototype handles |
| `PBUnexpectedError` | The file system failed |
| `PBOutcomeUnknownError` (under `PBUnexpectedError`) | The commit may or may not have been applied; never retried |
| `PBLockingError` | |
| `PBConflictError` (under `PBLockingError`) | A read root, cell or the root itself changed meanwhile; `unit` and `database` name what |
| `PBTimeoutError` (under `PBLockingError`) | The root lock was not obtained within `lockTimeout` |

`PBDBError >> listedModules` answers the module list an error is about (an Array, `base` first), `nil` for
most errors: the space binding's mismatch and a registry build that cannot load a listed module set it
(`proto_db`'s `ProtoDBError.listed_modules`); `PBObjectSpace >> reloadRegistry:` recovers from either once the module
classes are loaded.

`PBDBError >> code` answers `proto_db`'s numeric code (`ProtoDBError.code`): the one given with `code:` (set once,
before the error is signalled; an explicit 0 included), else the class's `defaultCode`, rc6's default_code: 1 for
`PBDBError`, 10000 validation, 20000 user, 30000 corruption, 30100 misfiled, 40000 not supported, 60000
unexpected, 60100 outcome unknown, 70000 locking, 70100 conflict, 70200 timeout (the subclasses not listed inherit).
The agent boundary keeps it on the error it withholds (P3-49).

`PBConflictError >> unit` answers the `PBUnit` whose precondition failed (see [Units, tokens and the read
log](#units-tokens-and-the-read-log)), `nil` when the conflict is not about one unit, and `database` the name of
the database it belongs to, `nil` when it names none (`proto_db`'s `ProtoConflictError.unit` and `.database`,
R36). Both are kept by a copy. The unit is an inspectable value: there is no hook to re-derive the transaction
from it (P4-6). `PBConflictError class >> text: aText unit: aUnitOrNil database: aNameOrNil` builds one; `held:`
and `text:cause:` build one with neither. A commit's conflict names the unit that failed: `#root` of an
object root or a replaced root, `#cell` of a cell read or written, and the finer units of a linked collection
(below).

### Linked collections

`src/protobase/linking.st` (phase 4, Task 9; `proto_db` rc6 `collections/linking.py`, spec section 9,
R40-R47, and R18, P-B, A-7; decisions P4-35 to P4-45). `getRootObject:` on a collection root answers a
**linked copy**: a new stub of the base collection's record that carries a `PBLink` (the transaction, the
root name, the base pointer). The atom the transaction's base holds is never touched. Every version a
mutator derives from a linked version inherits the link and carries its own record of intentions.

| Message | Meaning |
|---|---|
| `PBLink transaction: aTransaction root: aName [basePointer: p]`, `transaction`, `root`, `basePointer`, `isValid` | A link; valid while its transaction is active (R47): a read of the version afterwards records nothing and signals nothing. |
| `PBLinking isFineGrained: aClass` | Whether a root holding an instance of the class is a collection root: one of the six collection classes, or a subclass that defines none of its listed operations (N5) and whose class side does not redefine the reflection the check uses (includesSelector: and superclass, both Smalltalk's own). Runs no code of the class. |
| `PBLinking linkOf: aValue`, `linkOf: aValue in: aTransaction` | The valid link of a linked version (of the transaction), else `nil`. |
| `PBLinking recordRead: aCollection unit: aUnit expected: aToken`, `recordWhole: aCollection`, `recordKey: aCollection key: aKey`, `recordKey: aCollection key: aKey kind: aKind fromBase: aBoolean`, `recordPersisted: aLink` | The records a linked version's reads make (R44): a unit with its token; the `#whole` unit of the link's root with the base's token; a collection unit (`#key`, `#element`, `#count`, `#records`, `#position`; validated first, nothing when recorded already, R9), with the version's own token or, with `fromBase: true`, the base collection's (R18); A-7's `#whole` unit of a linked version persisted elsewhere. |
| `aCollection _changes` | The record of intentions, in order: `{ 'set'. key. stored }` and `{ 'remove'. key }` for a Dictionary or HashDictionary; `{ 'add'. e }` and `{ 'remove'. e }` for a Set or CountedSet (`{ 'transform'. e. removes. adds }` from a counted set's reapplication); `{ 'append'. values }` and `{ 'set'. position. value }` for a List. Every call logs, linked or not. |
| `PBSet class >> fromIterable: aCollection`, `PBCountedSet class >> fromIterable: aCollection` | A set holding each element once (a counted set each as often as it occurs), the first of equal elements kept: unlinked, no intentions, so assigned to a root it replaces it (R11). |

**The closed list.** These messages have units smaller than the whole collection (decision P4-5: the
list is `proto_db`'s, under protoBaseST's selectors). **Any message not listed takes the whole
collection**, for reads and for writes, and a subclass that overrides a listed message is one unit. The
concepts are in [concepts/08-preconditions.md](concepts/08-preconditions.md).

| Write | Precondition | Intention |
| --- | --- | --- |
| `setRootObject:value:` with a value that is not linked | `#root`: the root holds its base value, absent included | the root holds the value |
| `removeRootObject:` | `#root` | the root is absent |
| `newMutable:value:` | `#cell`: the cell is absent | the cell holds the value |
| `setMutable:value:`, `removeMutable:` | `#cell`: the cell holds its base value | the value, or absent |
| `setAt:value:`, `removeAt:` (`PBDictionary`, `PBHashDictionary`) | `#key` | the value, or absent |
| `add:` (`PBSet`) | none | the element is present |
| `remove:` (`PBSet`) | `#element` | the element is absent |
| `union:`, `difference:` (`PBSet`) | one `add:` or `remove:` per element | |
| `intersection:` (`PBSet`) | `#whole` | |
| `add:`, `remove:` (`PBCountedSet`) | none; counts compose (an indexed set's `remove:` records `#count`) | one adjustment per element |
| `appendLast:`, `extend:` (`PBList`) | none | appended, in commit order |
| `setAt:value:` at a position of the base (`PBList`) | `#position` | the value |
| `insertAt:value:`, `removeAt:`, `appendFirst:`, `sliceFrom:to:`, `head:`, `tail:`, `setAt:value:` at any other position (`PBList`) | `#whole` | the version as built |
| `addIndex:`, `removeIndex:` | `#indexDefs` and `#whole` (a catch-up, below) | |

`PBRepeatedKeysDictionary` is read only.

What a linked version's reads record:

| Read | `PBDictionary`, `PBHashDictionary` | `PBSet` | `PBCountedSet` | `PBRepeatedKeysDictionary` | `PBList` |
|---|---|---|---|---|---|
| unit reads | `getAt:`, `getAt:default:`, `has:`, `setAt:value:`, `removeAt:`: `#key` of the key, with the token of its stored value in the base (`#absent` when absent); a key the version wrote records nothing more (R9, R18) | `has:`, `remove:`: `#element` of the element, with its presence in the base (on an indexed set, `remove:` with the stored member too, from the base); an element the version added or removed records nothing (R9); `add:` records nothing; `union:` and `difference:` are folds of `add:` and `remove:` | `countOf:`, `has:`: `#count` of the element, with its count in the base (R18); `add:` and `remove:` record nothing (D26; an indexed counted set's `remove:` records `#count` from the base) | `getAt:`, `has:`: `#records` of the key, with the token (the storage pointer) of its records in the base; the answered `PBCountedSet` has no units (R5) | `getAt:`, `setAt:value:` of a base position (0 to the base length less one): `#position` of it, with the token of the base's item there; a position the version set records nothing more (R9); `appendLast:`, `extend:` record nothing |
| `intersection:` | | `#whole` of the root | | | |
| a negative position, one the version appended, one outside the list (`getAt:`, `setAt:value:`); `insertAt:value:`, `removeAt:`, `appendFirst:`, `sliceFrom:to:`, `head:`, `tail:` | | | | | `#whole` of the root (A-1, R14); the structural operations mark the version whole, so it is published as is and later reads record nothing (R19) |
| `indexNames` (phase 4, Task 13) | `#indexDefs` of the root, with the token of the base's index definitions (R25, B5) | the same | the same | the same | the same |
| a planned query (`PBPlanner plan:...`, `PBQuery`) | `#indexDefs`; then an equality lookup (`==`, `'in'`) a `PBEqualityIndex` or `PBRangeIndex` of the collection answers, under any filter, sort, limit, union or intersection: `#indexGroup` of each key looked up, with the token of the base's group (R28, B4); a scan of a `PBRangeIndex` by `<`, `<=`, `>`, `>=` or a between operator (`'between[]'` and its three other forms): the `PBKeyRange` of the index keys it scanned (R68); a limit directly over the scan of a `PBDictionary`: the range of keys from the first to the last the window gives (by offset too, A-2), nothing for an empty window, `#whole` when it reaches the end; a vector search and any other plan: `#whole`; the query cache is absent (IQ3) (Task 15, P4-84) | the same | the same | the same | the same |
| `keysAfter: aKey`, `keysAfter: aKey do: aBlock` (Task 15, `PBDictionary` only, F17) | the range from aKey (inclusive) to the last key given, widened as the walk goes; to the end when it is exhausted (R68, P4-85) | | | | |
| `rootNames` of a transaction | `#rootNames` (no `rootNamesAfter:` on a transaction, F16) | | | | |
| `addIndex:`, `removeIndex:` | `#indexDefs`, then `#whole` (the version is whole, R26) | the same | the same | the same | the same |
| every other read: `size`, `count`, `isEmpty`, `notEmpty`, `do:`, `elements`, `keys`, `values`, `items`, `keysAndValuesDo:`, `totalCount`, `indexes`, `getIndex:` (also `#indexDefs`), `asQueryPlan`, `validate`, `keyAtPosition:`, `positionOf:`, and the atom protocol's `state` and `stateAt:` | `#whole` of the root (P-B) | `#whole` | `#whole` | `#whole` | `#whole` |

At commit, a linked write is published as written when the transaction's snapshot is still current, when the
version is whole, or when its root is whole in the read log; otherwise its net intentions are replayed per key on
the current collection (per element for a Set; for a CountedSet, each element's operations composed into one
counter transform, `max(c - removes, 0) + adds`, D26; for a List, each base position set, then the appended values
at the end in one append, after the concurrent appends, R48), after every precondition (`#rootPresence` first)
held (R12, R34). The conflict of a collection unit names it as rc6 does: `Key 'k' ...`, `Element 'e' ...`, `The
count of element 'e' ...`, `Position 2 ...`, `The records of key 'k' of root 'r' of database 'db' was changed by a
concurrent commit (unit RECORDS)`. A linked write's
index keys are computed in the commit's preparation, in the caller, for every element its intentions touch,
and the replay under the root takes them from there (R24, R49; a unique index is checked on the replayed
state, R29); the write records `#indexDefs`, expecting the base's index definitions (R25). A base that holds an
index not maintained from keys (a `PBVectorIndex` of backend `'ivf_flat'`, which files under the current centroids and may
retrain; an index class of the application's; a format-3 index) makes the write take `#whole`, a format-3 index
rebuilt in the preparation (R30, B7, B8); a `PBVectorIndex` of backend `'exact'` or `'hnsw'` is maintained from the canonical
vectors the preparation computed (`PBVectorIndex >> preparedKeyOf:`, P4-80). A transaction whose only operations on
a collection root are `addIndex:` and `removeIndex:` (no other read of that root than its presence and its index
definitions) does not conflict with concurrent commits of the root: its pre-pass, in the caller, catches the
indexes it built up with the root's newest committed collection, removing then adding the elements of every unit
the diff reports changed (a rebuild when the diff names `#whole`), at most `PBReadLog indexCatchUpRounds` (3)
rounds; a fourth is `PBConflictError` on `#whole` (`Root 'd' of database 'db' was changed by concurrent commits
through 3 catch-up rounds of its index definition change (unit WHOLE)`), and so is a unique index a concurrent
commit's elements break (`... was changed by a concurrent commit: the unique index 'u' cannot take a concurrent
commit's elements: ... (unit WHOLE)`), whose retry's `addIndex:` is `PBValidationError` (R69, A-5; decisions P4-76
to P4-79). The caught-up root still conflicts on `#whole` when a commit lands after the pre-pass. The
validation and the replay send nothing to an application value or class: `#rootPresence` and `#key` compare the
current value's class with the base's by identity, and the replay stores the canonical key and stored form the
version logged (P4-39); a unit's key that is or holds an atom is identified and shown from the engine's reads of
the atom (P4-58). A linked
version persisted anywhere else (another root, a cell, a record field, a collection's value, inside a tuple, at
any depth) makes the transaction record its source root's `#whole` unit at the commit's preparation (A-7).

### Units, tokens and the read log

`src/protobase/preconditions.st`: the data of `proto_db`'s precondition model (`proto_db/preconditions.py` at
v2.0.0rc6). Nothing here runs user code (P-C).

| Message | Meaning |
|---|---|
| `PBUnit kind: k root: r key: x index: i` | A conflict unit. The kinds are `proto_db`'s `UnitKind` (`PBUnit kinds`): `#root #rootPresence #rootNames #cell #cellNames #key #element #count #records #position #whole #indexDefs #indexGroup #range`. `root` is a String or `nil` (cells and the name sets), `index` a String or `nil`; a cell's `key` is its name, a `#range` unit's key its `PBKeyRange`. Units are values (`=`, `hash`): the key is identified by its order key, so `10` and `10.0` are one unit and `true` and `1` two (P4-24); a key with no order key by its exact token. |
| `kindName` | `proto_db`'s string of the kind (`'root_presence'`). |
| `asDictionary` | A new Dictionary of `kind` (the `kindName`), `root`, `key` and `index`, as the conformance scenarios spell a conflict: no `key` for a `#range` unit, no `index` when it is `nil`. |
| `isFine` | Whether the kind counts toward the escalation (`#key #element #count #records #position #indexGroup`). |
| `PBKeyRange root: r index: i low: l high: h lowInclusive: a highInclusive: b` | A range invariant (R67) over the Dictionary's own keys (`index` nil) or a range index. l and h are `PBOrderKey`s, `nil` when unbounded. A value. |
| `includesOrderKey: anOrderKey` | Whether the order key lies inside the range. |
| `isViolatedBy: aCollection` | Whether one of the keys of aCollection lies inside the range, by order key (the delta check of a range, P4-84). |
| `unit` | The `#range` unit of the range (its root, index and itself as the key), as a conflict names it. |
| `PBTokens of: aValue` | The token (R6): `#absent` for `PBTokens missing`, an atom's `PBAtomPointer` (never loaded), else the exact token, with the atoms' pointers when the value holds atoms. |
| `PBTokens same: a as: b`, `PBTokens absent`, `PBTokens missing` | Whether two tokens denote one value (by value: R7); the absent token; the value an absent name reads as (`PBTxState missing`). |
| `PBReadLog empty`, `PBReadLog wholeToken: aBlock` | An empty log. `aBlock value: aRootName` answers the expected token of a root's `#whole` unit when it escalates (`nil` without a block). |
| `record: aUnit expected: aToken` | A new log with the precondition, unless the unit is recorded (the first observation wins, R8 and R9) or covered by its root's `#whole` unit. The `escalationLimit` + 1-th fine unit or range of a root replaces them all by the root's `#whole` unit (R66); recording a `#whole` unit does the same. |
| `recordRange: aRange`, `recordRange: aRange covers: anOther` | A new log with the range, once, in order; a recorded range it covers is replaced by it. A range counts toward the limit. |
| `PBReadLog record: aUnit expected: aToken in: anAtom`, `PBReadLog recordRange: aRange covers: anOtherOrNil in: anAtom`, `PBReadLog record: aUnit expected: aToken in: anAtom reading: aReader writing: aWriter`, `PBReadLog recordRange: aRange covers: anOtherOrNil in: anAtom reading: aReader writing: aWriter` (P4-38) | The same records into the log anAtom holds, by compare-and-swap; answers the log installed. In the forms with a reader and a writer, anAtom holds an object with a log (a transaction's state): aReader answers its log (and may refuse it, as for a transaction no longer active), aWriter the held object with a new log; the engine uses these forms (`transactions.st`). An escalation's base token is computed once, outside any compare-and-swap (`proto_db`'s `ReadLog.record` loop); a lost compare-and-swap installs again without computing it again, and a root another record made whole meanwhile keeps its earlier `#whole` unit. |
| `caughtUp: aUnit expected: aToken` | A new log where the recorded unit expects the token (R69); `KeyNotFound` otherwise. |
| `includes: aUnit`, `isWhole: aRootName`, `expectedFor: aUnit ifAbsent: aBlock`, `isEmpty` | Queries. |
| `preconditions`, `ranges` | Fresh Arrays in recording order: unit -> token Associations (P4-25), and the ranges. |
| `PBReadLog escalationLimit`, `PBReadLog indexCatchUpRounds` | 1024 and 3. |

A log is immutable: each record answers a new log. A log several actors share is held in an Atom and
changed with the class-side `...in:` messages, never by swapping the Atom around `record:expected:` (whose
retry would run the `wholeToken:` block again).

### The structural diff of trees: PBTreeDiff

`src/protobase/treediff.st`: the diff delta validation runs (`proto_db/collections/diff.py` at v2.0.0rc6,
R65). It walks two versions of a tree together and skips every pair of subtrees that is the same subtree,
without loading it; subtrees equal by value but not the same subtree are walked. Engine code only (P-C).

| Message | Meaning |
|---|---|
| `PBTreeDiff sameSubtree: a as: b` | The same object (`nil` and `nil` included), or two saved atoms with equal `PBAtomPointer`s (a stub is compared by its pointer, never loaded). |
| `PBTreeDiff changedKeysFrom: oldRoot to: newRoot` | The keys present in one keyed tree only, or whose stored value differs by token (a `PBValueBox` by its pointer, so an equal large value put again is a change; `1` and `1.0` differ): an Array in key order. |
| `PBTreeDiff changedEntriesFrom: oldRoot to: newRoot` | The same walk: an Array of `{ key. old stored value. new stored value }`, `PBTokens missing` for the side that lacks the key (never `#absent`, which a String `'absent'` equals). |
| `PBTreeDiff changedBucketMembersFrom: oldRoot to: newRoot elementOf: aBlock` | The members of a hash collection (a tree from bucket hash to bucket tuple) whose entry differs: added, removed, or stored with another token (the exact member, its count, its value). Only the changed buckets are compared; aBlock answers an entry's member. |
| `PBTreeDiff changedPositionsFrom: oldRoot to: newRoot stop: n` | The positions below `n` whose stored item differs by token between two positional trees that both hold at least `n` items. |

## Lower layers

For tests, tools and readers of the format. An application does not need them.

- **`PBCodec`**: `canonical: v`, `canonical: v for: holder` (the holder names the refusal:
  `Root 'x'`), `valueDepth:`, `check:wrapping:holder:wrapper:`, `maxValueDepth` (1022 msgpack
  containers), `toWire:atomRef:`, `toWire:atomRef:for:`, `fromWire:resolver:`, `encode:`,
  `decode:` (`PBCorruptionError` for malformed bytes), `repr:` (Python's `repr` of a string, used
  in messages), `pyStr:` (Python's `str()` of a value: a String as itself, `nil` as `None`, `true` as `True`, an
  Integer, a Decimal and a Float as Python prints them, a date, time, naive or fixed-offset datetime and timedelta
  in their `str()` forms (`2026-12-19`, `2026-12-19 10:20:30+00:00`, `-1 day, 23:59:59`), a UUID as its bare hex
  form, bytes, a mutable cell, the markers, an atom and every container as their repr (Python's `str()` of them);
  a datetime in an IANA zone is `PBNotSupportedError`, its offset needing a time-zone database; compared with
  rc6's `str()` by the method-answer vectors; the module methods that format values use it, decision P2-22), `tokenRef`, `pointerRef`, `tooDeepData:`.
- **`PBKeys`**: `orderKey:`, `compare:with:`, `isOrderable:`, `hashKey:`, `exactToken:`,
  `checkMapKeys:`, `checkMapKeys:reading:`, `checkDecidableKeys:`, `modulus`, `residue:`,
  `bitLength:`, `signedBytes:`, `feed:`, `offsetWindow`. `PBOrderKey`, `PBIdentityKey`,
  `PBMapKeyIndex` are its value types.
- **Framing** (`framing.st`): `PBSegmentHeader`, `PBRecordHeader`, `PBRootRecord`,
  `PBAtomEnvelope`: `decode:` and `encode` for the byte frames. Integers are little-endian;
  every checksum is CRC-32. Readers accept format versions 2 to 8; protoBaseST writes segment headers of version 4, or of
  the version of the first record a segment holds (5, 6 or 8; R151), and root records of version 7 or above; version 9 is refused with `PBNotSupportedError`
  ([deviations.md](deviations.md#reading)).
- **Framed logs** (`cluster/log.st`): `PBFramedLog`, the append-only log file of `proto_db`'s
  `logfile.py`. Class side: `header:` (kinds `'ROOT'`, `'RANG'`, `'SEGS'`), `frame:`,
  `scan:kind:path:`, `read:kind:` (never writes; a missing file is an empty log),
  `openAppend:kind:` (creates the file with its header, truncates a torn tail and reports it on stderr, syncs; a file
  with more than one hard link is `PBLockingError`, checked on the open file before anything is read or repaired, as
  `proto_db`'s open_log). Any other failure to read a file is `PBUnexpectedError`, where `proto_db` lets `OSError` propagate. An
  open log answers `payloads`, `append:sync:`, `sync`, `close`, `isClosed`, `path`. A scan is a
  `PBLogScan` (`payloads`, `validEnd`, `isTorn`). A torn tail is dropped; a damaged frame
  followed by a valid one is `PBCorruptionError` ("mid-log"); another format version is
  `PBNotSupportedError`. The search for a later valid frame is linear in the file size.
- **Membership** (`cluster/members.st`): `PBPeer` (`nodeId:host:port:`, the id a non-empty String without NUL; `nodeId`,
  `host`, `port`) and `PBMembership` (`peers:voters:`, voters `nil` for the default: the first three ids
  in code point order, every member of a smaller cluster; an explicit set has distinct members,
  odd and at least three when the cluster has three or more). It answers `ids` (code point
  order), `rankOf:`, `voters`, `isVoter:`, `majority` (`V // 2 + 1`), `fingerprint` (CRC-32 of
  the UTF-8 of the voter ids joined with `,`) and `peerNamed:`. An empty or non-String id,
  duplicate ids and more than 4096 members are `PBValidationError`. Class side:
  `ballotAfter:rank:` (`((floor - r) // 4096 + 1) * 4096 + r`), `rankBits` (12), `maxMembers`,
  `refoundStep` (2^44).
- **Configuration** (`cluster/config.st`): `PBClusterConfig nodeId:peers:options:`, the validated settings of one member
  (the node id must be a member). Options, in milliseconds as Integers, with `proto_db`'s defaults: `#leaseDuration` 2000,
  `#driftMargin` (default and minimum `ceiling(2D/3)`, below `D`), `#requestTimeout` 250 (below the belief `D - margin`),
  `#sendReserve` (default `min(requestTimeout, belief // 4)`, at most `belief // 4`), `#acquireTimeout` 30000, `#backoff`
  `#(1 50)`, `#startupGrace` (default `D + margin`), `#persistInterval` 50, `#persistLag` 1000, `#ownerIdleRelease` nil,
  `#voters` nil, `#authKey` nil or a `ByteArray` of at least 32 bytes, `#seed`, and the test seams `#transport` and `#clock`.
  An unknown option or a refused value is `PBValidationError` naming it; `#fetchTimeout` is
  `PBNotSupportedError` (Phase D). An option key is a Symbol or String; a duration is at most `SmallInteger maxVal // 4000` ms; an explicit `nil` for
  `#driftMargin`, `#sendReserve`, `#startupGrace` or `#ownerIdleRelease` (positive when given) means the default. The accessors answer microseconds: `leaseDuration`, `driftMargin`, `belief`,
  `requestTimeout`, `sendReserve`, `acquireTimeout`, `backoffLow`, `backoffHigh`, `startupGrace`, `idleEnd`,
  `persistInterval`, `persistLag`, `ownerIdleRelease`; the constants `wakeSpread`, `minStraggle`, `straggleFactor`,
  `turnSilence`, `gatherAttempts`, `retryHold`, `retryWait`, `permitRetries`, `depth` (0); and `membership`, `nodeId`,
  `rank`, `authKey`, `seed`, `transport`, `clock`; the derived timers `renewalLeft` (half the belief), `permitFloor` (a
  quarter of it), `renewBackoffFloor` (`requestTimeout // 4`, at least 1 ms: the least back-off after a renewal
  round neither won nor fenced, R149a) and `permissionDeadline:`. `PBClusterConfig timerTable` answers the timers that apply at depth 0 as
  rows `{ name. default. what it drives }`.

  The timers that apply at DEPTH 0 over shared storage, generated from `PBClusterConfig timerTable`
  (`tests/docs/timer_table_sync.sh` keeps this table equal to it). None of them decides an
  acceptance, an acknowledgement or the truth of an outcome; the rulings named are `proto_db`'s.
  How to choose the durations is in [tutorial chapter 16](tutorial/16-operating-a-cluster.md#choosing-the-durations).

<!-- timer-table: begin -->
| Timer | Default | Drives (liveness only) |
|---|---|---|
| leaseDuration | 2000 ms | How long a grant blocks other holders on the granter's timer. |
| driftMargin | ceiling(2/3 x leaseDuration), the minimum | The holder's belief is leaseDuration - driftMargin: a third of the promise (R78b). |
| renewal | at half the belief left | When the owner renews while it has demand; a failed renewal ends the term only when a majority fenced it (R149). |
| permitFloor | a quarter of the belief left | No permission is issued with less left; the owner renews first. |
| renewBackoff | requestTimeout / 4, at least 1 ms | After a renewal round neither won nor fenced, no renewal before the refusals' remaining, at least this, within the lease (R149a). |
| idleEnd | leaseDuration / 4 without demand | When an owner releases its term. |
| ownerIdleRelease | nil (off) | Ends a term whose own threads stopped asking (R80). |
| requestTimeout | 250 ms | How long an attempt, a renewal, a recovery round or a query waits; shorter than the belief. |
| sendReserve | min(requestTimeout, belief // 4) | Least validity left before anything acceptable is sent; less gives a truthful retryable conflict (R121). |
| permissionDeadline | valid + requestTimeout | An owner without a done by then abandons the term (O6). |
| startupGrace | leaseDuration + driftMargin | Grants refused after a start (efficiency). |
| backoff | #(1 50) ms | Jittered delay between lost attempts. |
| wakeSpread | 3 ms | Random spread after a release wakes a requester. |
| straggle | 5 ms, factor 4 | Once a majority answered an undecided attempt, how long the rest are awaited (R39). |
| turnSilence | 50 ms, capped by requestTimeout | How long a member defers to the member a release named. |
| acquireTimeout | 30000 ms | When a permit request gives up with a timeout. |
| gatherAttempts | 3 | How many times a rejoin round asks a silent member again. |
| persist | persistInterval 50 ms, persistLag 1000 ms | Persister passes; when any node persists another's commits. |
| retryHold | hold 100 ms, wait 5 ms, 3 retries | Held retries under a permission. |
<!-- timer-table: end -->

- **Lease values** (`cluster/lease.st`): `proto_db`'s `lease.py` as immutable values; time is
  the argument `now:` in microseconds and nothing reads a clock. `PBGrantState initial:now:`
  builds the state of a peer that refuses every request until `now + startupGrace`. A state
  answers:
  - `restore:` (a `PBLoggedRoots`: the logged promise and the accepted root's label count as
    granted) and `restore:seen:` (a term, of which only the second argument is lease activity:
    a rejoin's form);
  - `promise:` (a rejoin's ballot: `{ newState. endedTerm }`, ending a grant of a lower term);
  - `decideRequest:inc:term:now:config:` and `renew:inc:term:now:config:`, each answering a
    `PBGrantDecision`: `verdict` `#grant` or `#reject`, `reason` the wire string `'granted'`,
    `'bad_ballot'`, `'starting'`, `'stale_term'`, `'busy'` or `'term_taken'`, `highest`,
    `remaining`, `promiseToLog` (the term of a grant, `nil` on a refusal), `endedTerm` (a grant
    ended without its holder's release, 0 when none) and `newState`. The holder must be a
    member (`PBValidationError` otherwise);
  - `release:inc:term:now:` (`{ newState. endedTerm }`; closes the term here);
  - `highestSeen`, `termsSeen` (lease activity only, as terms_seen of `proto_db`),
    `highestGranted`, `grantedTop`, `activeGrant` (a `PBActiveGrant`: `holder`, `inc`, `term`,
    `expiry`; or `nil`) and `isStarting:`.

  `PBAttempt term:rid:sentAt:voters:` answers `withGrant:root:committed:certain:`,
  `withReject:reason:highest:remaining:` (a peer counts once), `state` (`#pending`, `#won` at
  `voters // 2 + 1` grants, `#lost` past reach), `needed`, `replies`, `busyRemaining`,
  `isTermFenced` (R149: more than `voters - needed` refusals are permanent: `'stale_term'`,
  `'term_taken'`, or any reason with a highest term above the term),
  `highestSeen`, `committedRoots`, `validUntil:` (a configuration: the send plus the belief,
  never the win) and `bestRoot:suspect:` (`{ root. certain }`: the highest root in root order
  of the granters' and the requester's own). `PBLease term:validUntil:root:certain:` answers
  `remainingAt:`, `isValidAt:`, `term`, `root`, `isCertain`. `PBPermission
  term:seq:rid:owner:root:certain:sentAt:valid:` is a `PBLease` valid until the send of its
  request plus the owner's `valid:`, with `seq`, `rid`, `owner` and `after` (`nil` at depth 0).
  The constructors refuse a missing or ill-typed term, holder, seq or time
  (`PBValidationError`).
- **Coordinator core** (`cluster/core.st`): the sans-IO core's vocabulary. `PBCoordinatorCore new`
  is the rules object, stateless: `dispatch:in:now:` (an event, a `PBNodeState`, the time now in
  microseconds of the node's clock) answers a `PBStep` (`state`, `effects`), and
  `accept:in:now:` (an acceptor event, a `PBAcceptorState`) answers a
  `PBAcceptorStep` (`state`, `appends`, `reply`: the shell writes the appends in order and
  performs the reply only once every append with `sync` true is durable, then hands the step to
  the dispatcher as `PBAcceptorDecided step:`). The event picks its rule method by double
  dispatch (`dispatchWith:in:now:`, `acceptWith:in:now:`), one per event class:
  `dispatchReceived:in:now:`, `dispatchTimerFired:in:now:`, `dispatchStartNode:in:now:`,
  `dispatchStopNode:in:now:`, `dispatchPermitWanted:in:now:`, `dispatchBaseWanted:in:now:`,
  `dispatchReplicateWanted:in:now:`, `dispatchDoneReport:in:now:`,
  `dispatchRejoinWanted:in:now:`, `dispatchAcceptorDecided:in:now:`, `acceptReceived:in:now:`
  and `acceptStart:in:now:`; a rule not yet defined by a later module answers the state
  unchanged with no effect. Events: `PBReceived message:`, `PBTimerFired token:event:`,
  `PBStartNode`, `PBStopNode`, `PBPermitWanted waiter:`, `PBBaseWanted permission:waiter:`,
  `PBReplicateWanted permission:root:pred:waiter:` (the root built and the root it was built on), `PBDoneReport permission:outcome:` (`#committed`,
  `#unknown` or `#none`), `PBRejoinWanted`, `PBAcceptorDecided step:`, `PBAcceptorDiscarded
  step:reason:` (the step the shell discarded because its append failed, and the failure's text; `dispatchAcceptorDiscarded:in:now:`), `PBOwnStepFailed message:error:` (this node's own request or replicate whose acceptor decision signalled a `PBDBError`; `dispatchOwnStepFailed:in:now:`, matched to the current attempt, renewal or replication: a request's waiters are rejected and its attempt lost, a replicate ends unknown or in the violation, a renew ends the ownership and fences). Effects, each answering
  `applyTo:` with one message the shell implements (applySend:, applyToAcceptor:, applyTimer:,
  applySettle:, applyPublishCommitted:, applyPublishAcceptor:, applyFence:, and for the base
  choice applyReadPersisted: and applyProbeRoot:): `PBSend
  to:message:`, `PBToAcceptor event:` (the node's own vote and acceptance, never through the
  transport; the event's class answers `isAcceptorEvent` true: `PBReceived` and `PBStartNode` here, and
  a later module adds its own), `PBTimer after:token:event:` (`fired` is its `PBTimerFired`), `PBSettle
  waiter:outcome:`, `PBPublishCommitted root:`, `PBPublishAcceptor state:`, `PBFence reason:`,
  and `PBLogAppend kind:label:root:sync:` (`payload` is its `PBAcceptorLog` entry), allowed only
  in the appends of an acceptor step. `PBNodeState config:inc:` answers `config`, `inc`,
  `acceptorView`, `hints`, `proposer`, `ownership`, `waiters`, `suspectTerm`, `fenced`, `rejoin`,
  `nextRid`, `withOwnership:` and `with:` (an Array of field -> value associations, the fields
  above from `acceptorView` on); `PBAcceptorStep state:appends:reply:vote:` adds `vote`: the
  grant, reject or ack of the node's own request, renewal, release or replication, which the acceptor answers to
  its dispatcher in the step instead of a `PBSend` (`state:appends:reply:` is the vote nil), and
  `state:appends:reply:vote:learnt:` adds `learnt`, the highest root label the step observed (0
  for none), from which the dispatcher clears its suspicion; `PBAcceptorState config:detachedAt:` is the
  acceptor of a node with no acceptor log attached (`isAttached` false: a request refused
  `'no_storage'`, counted `'grants_refused_no_storage'` for a peer, a plain query answered
  `'unknown'`, nothing appended), `attached:` attaches it to a `PBLoggedRoots` (the lease activity
  kept, the roots, marker and promise the new log's, `tierFailed` cleared; `PBUserError` when
  attached), `detached` drops the log and `withFenced:` takes the shell's fence (the first reason
  kept); `PBAcceptorState config:logged:now:` (the detached acceptor of that start `attached:` to a `PBLoggedRoots`: the
  grant state starts its grace at that time and restores the logged promise; the accepted root
  is the higher in root order of the logged accepted and committed roots) answers `config`,
  `grants`, `accepted`, `committed`, `seqSeen`, `suspectTerm`, `isRejoined`, `rejoinBallot`,
  `tierFailed`, `fenced` and `needsConfirmation` (true for a new acceptor state, L18), and `with:`
  (`#accepted`, `#committed`, `#seqSeen`, `#suspectTerm`, `#rejoinBallot`, `#confirmed`).
  Nothing in the core reads a clock; constructors refuse ill-typed
  arguments (`PBValidationError`). The deterministic simulator that drives it in the tests is
  test support (`tests/unit/_sim.st`), not part of the module.
- **Acceptor rules** (`cluster/acceptor.st`): the acceptor side of `proto_db`'s coordinator as
  rule methods of `PBCoordinatorCore`. In `core.st`, `dispatchReceived:in:now:` drops a message
  whose sender is not another member, drops a type of `fingerprintedTypes` whose vs is not this
  voter set's fingerprint with `PBCount stat: 'config_mismatches'`, then calls the handler of the
  type (`handlerFor:prefix:`: received<Type>:in:now:) when a module defines one;
  `acceptReceived:in:now:` drops a non-member and calls accept<Type>:in:now: (this node's own
  messages included: its vote travels in the step's `vote`, never counts `'grants_given'`, and its
  own release raises no suspicion); `dispatchStartNode:in:now:` hands the start to the acceptor. Here,
  `receivedQuery:in:now:` hands the message to the acceptor (`PBToAcceptor`), as do the
  handlers of requests, renewals and releases, defined in `cluster/proposer.st` only; it answers in
  `acceptRequest:in:now:` and `acceptRenew:in:now:` (nothing when fenced; a refusal of the
  state, 'learner', 'tier_failed', 'rejoining', else `PBGrantState`'s decision; a grant of a
  term above `loggedPromise` appends one synced promise, its grant carries the accepted and
  committed roots and certain, and it counts grants_given), `acceptRelease:in:now:` (dropped
  when fenced; frees the grant, closes the term, suspect for an uncertain held release) and
  `acceptQuery:in:now:` (a plain query's answer: the state `'ok'`, `'empty'`, `'learner'` or
  `'unknown'`, promised max(`termsSeen`, accepted label), 0 when unknown; answered by the
  acceptor, see [deviations.md](deviations.md#cluster-mode); a ballot query is the rejoin's
  witness rule, below). `acceptStart:in:now:` appends the
  rejoined marker for a learner or a lone voter whose log lacks it, rebuilds neither the grace
  nor the restore, and publishes the restored committed root (`PBPublishCommitted`).
  `acceptReplicate:in:now:` (CP 1.7 step 8, `proto_db` `_apply_replicate` over a shared storage)
  accepts a known root labelled with the message's term, not the empty space, whole (chunks 0),
  when `_mayAccept:term:pred:seq:in:` allows it: no refusal of the state, the ballot rule (no
  higher term granted, `_ballotAllows:in:`), not below the accepted root, not a sibling of it,
  the first root of a term after an older accepted root or on an acceptor that accepted nothing,
  a later root only on the accepted root itself (V2', `_extends:with:`), a seq not below the
  term's highest; one synced `#accepted` append, `PBPublishAcceptor`, the committed root the
  message teaches (memory only), `'accepted'`, then `'ack'` (ok, the accepted root, stored
  false). A refusal, a fenced node included, is `'ack'` ok false (`'refused'`). The node's own
  replication is decided alike, answered in the step's vote, uncounted. A `'store'` is never
  accepted (V1; ignored at DEPTH 0). `acceptDone:in:now:` learns a `'committed'` done's root and
  `PBLearnCommitted root:accept:logged:` (`acceptLearnCommitted:in:now:`, `isAccepted`,
  `isLogged`) the committed knowledge the dispatcher observes; a newer committed root is
  published and, when logged, appended `#committed` without a sync (none on a failed tier); a
  root known committed through the cluster is accepted knowledge too. A held release teaches
  its committed root after the grant it ended taints, and an uncertain one taints again; a
  committed label at or above the suspicion clears it (`_learnLabel:clears:`). The acceptor events `PBSuspect term:` (`acceptSuspect:in:now:`: raises
  `suspectTerm`) and `PBAppendFailed reason:` (`acceptAppendFailed:in:now:`: the tier fails,
  the first reason kept; the shell discards the step whose append failed). `wireSeconds:`
  converts microseconds to the wire's seconds (a reject's `remaining`). `PBCount stat:`
  (`stat`; the shell implements applyCount:), `PBAcceptorState >> log` (the identity of the
  attached log), `loggedPromise` (the promise written to that log, 0 for another log) and
  `withGrants:suspectTerm:rejoined:tierFailed:loggedPromise:` are in `core.st`.
- **Proposer rules** (`cluster/proposer.st`): the proposer side of `proto_db`'s coordinator
  (permit's acquisition loop, `_become_owner`, `_open_attempt`, `_on_reply`, `_close_attempt`,
  `_back_off`, `_own_loop_body`, `_renew`, `release` and the fairness hints) as rule methods of
  `PBCoordinatorCore`, over the immutable values `PBHints` (`hint`, `ownerTerm`, `ownerNode`,
  `waiting`, `wantingSince`, `turn`, `myTurn`, `registered`, `wakeups`, `progress`, `draw`;
  `seed:`), `PBProposer` (`phase`: `#rejoin`, `#turn`, `#attempt`, `#backoff`, `#busy` or
  `#spread`; `attempt`, `failures`, `marks`, `token`, `wakeAt`, `startedAt`, `straggling`,
  `backoffEnd`, `busyEnd`, `waited`; `start`) and `PBOwnership` (`lease`, `term`, `queue`,
  `lastDemand`, `lastLocal`, `renewal`, `renewStarted`, `straggling`, `token`, `seq`, `pipeline`,
  `base`, `isCommitted`, `isAbandoned`, `isTermFenced`, `renewAfter`, `isLiveAt:`, `isServingAt:`, `entryOf:seq:`;
  `lease:base:committed:now:`), each answering `with:` (an Array of field -> value associations).
  `dispatchPermitWanted:in:now:` records the waiter's deadline (the event's `timeout`, else
  `acquireTimeout`: `PBPermitWanted waiter:timeout:`), queues it at a
  serving ownership, else asks the owner the hint names (`cluster/owner.st`), else adds it to the
  waiters and starts an acquisition: it waits while the acceptor rejoins, defers to the member a
  release named until `turnSilence` (`'deferrals'`, `'deferral_timeouts'`, a `'want'` broadcast when
  nobody queues it), then opens an attempt (`'attempts'`, `'turns_taken'`): its own request to its
  own acceptor (`PBToAcceptor`, unless a learner) and the request to the other voters, with the
  ballot `ballotFor:` (the node's rank above the highest term its acceptor saw, the hint and the
  labels of its accepted and committed roots). Replies of another incarnation are counted
  `'stale_replies'` and dropped, a learner's reply is not a vote, every reply raises the hint; a
  majority of replies to an undecided attempt waits max(`minStraggle`, `straggleFactor` x elapsed)
  for the rest; the own vote arrives in `dispatchAcceptorDecided:in:now:` (a discarded own grant,
  `dispatchAcceptorDiscarded:in:now:`, is the refusal `'promise_failed'`). A win (`'acquired'`,
  `'ownerships'`) is an ownership whose lease ends at the send plus the belief (L5); a loss
  (`'lost_attempts'`) cancels to every member and its own acceptor and backs off for the jittered
  exponential delay, extended to the refusals' busy remaining (`microsFromWire:`, the inverse
  of `wireSeconds:`, total: a non-finite or huge number answers `wireMicrosCap`, 2^52 us, clamped
  to `leaseDuration` like any busy remaining): a held release or a newly learnt owner ends the back-off, any release only
  its busy extension, after which a member the release did not name waits a random spread of up
  to `wakeSpread`. An owner with demand renews at half the belief left (`'renewals'`,
  `'renewal_failures'`). A renewal round that is not won either fences the term (`isTermFenced`
  of its attempt, `proto_db` 88ca21d, R149: `'terms_fenced'`, the queue refused `'ending'`,
  nothing new issued, never renewed again, released once its pipeline is empty, abandoned only if
  the lease ends first) or backs off (R149a, also a round left pending): no renewal before
  `renewAfter`, the round's close plus min(remaining, max(`busyRemaining`, `renewBackoffFloor`)),
  cleared by a won renewal; without demand for `idleEnd`, or
  without local demand for `ownerIdleRelease` (`'terms_released_idle_local'`), it releases (held,
  certain), naming the member seen waiting longest (`'turns_named'`) and saying `'more'` while local
  waiters remain. `receivedRequest:in:now:`, `receivedRenew:in:now:` (the owner hint),
  `receivedRelease:in:now:` and `receivedWant:in:now:` keep the hints;
  `dispatchTimerFired:in:now:` ignores a timer whose token is not the current one. A waiter whose
  deadline passed ends in `PBTimeoutError` after a lost round, a deferral that yields to a known
  owner, while the acceptor rejoins, or at its deadline behind its own node's fenced term; the back-off never lasts past the earliest deadline.
  `PBCoordinatorCore class >> drawRange` is the Park-Miller range of the seeded draws.
- **Owner rules** (`cluster/owner.st`): rules O1-O8 at DEPTH 0 and abandoned terms (`proto_db`'s
  `_dispatch`, `_on_permit_req`, `_permit_outcome`, `_abandon`, `_refuse_queue`, `_on_done_owner`,
  'finish') and the holder side of a permit request (`_permission_from_owner`,
  `_on_permit_reply`), over the immutable values `PBIssued` (`node`, `seq`, `inc`, `rid`,
  `deadline`, `permit`, `base`), `PBPermitAsk` (`waiter`, `rid`, `sentAt`, `term`, `target`,
  `request`, `retryAt`, `endAt`, `token`) and `PBHolder` (`asks`, `deadlines`, `seen`,
  `replications`, `choices`, `permits`, `deadlineOf:`, `askWithRid:`; `empty`, `permitsSeenLimit`,
  64), kept in `PBNodeState holder`.
  An owner issues one permission at a time (`'permits_issued'`): to a local waiter a
  `PBPermission` settled at once, to a member a `'permit'` valid for the lease's remaining time,
  certain when its base is known committed; its deadline is valid + `requestTimeout`. A
  `'committed'` done retires it and makes its root the base (O3), a `'none'` from the only entry
  removes it (O5), anything else, a done of another incarnation, a missed deadline or a lease
  expiring with a permission out abandons the term (`'terms_abandoned'`, `PBSuspect` to the
  acceptor, `'permit_no'` `'abandoned'` to the queue, an uncertain release). A retried request gets
  the same permit again (O7), also while the term is fenced and its lease valid (R149); the term ends idle only with an empty pipeline (O8); a request for
  a term the node does not serve gets `'permit_no'` (`'not_owner'` or `'ending'`, term the highest
  seen). `receivedDone:in:now:` counts a wake-up and progress, sequences the owner's outcome and
  forwards the done to the acceptor; `dispatchDoneReport:in:now:` broadcasts the holder's done
  (`PBDoneReport permission:outcome:root:`; its copies name the holder for a committed root). A holder asks with `'permit_req'`
  (`'permit_requests_sent'`, retried every `requestTimeout`, `'permit_requests_retried'`); a
  permit of another incarnation is dropped (`'permits_foreign_dropped'`), one nobody waits for
  handed back with done `'none'`, else held (`'permits_held'`, valid from the request's send); a
  refusal (`'permits_refused'`) or a silence of `leaseDuration` forgets the owner only while the
  hint names the term asked under. A local waiter queued at the ownership leaves the queue with
  `PBTimeoutError` at its deadline (its bound). A certain permit, held or issued to a
  local waiter, teaches its base committed (`PBLearnCommitted`, not logged); a grant's committed
  root is committed knowledge only (`cluster/proposer.st`).
- **Holder's replication** (`cluster/holder.st`): `proto_db`'s replicate and `_on_answer` for an
  ack, at DEPTH 0 over a shared storage. `dispatchReplicateWanted:in:now:` refuses a root not
  labelled with the permission's term, and a pred other than `predFor:in:` (the root last sent
  under the permission, else the base bound to it, else its root; the empty space labelled 0
  when it has none), with `PBValidationError`; past the permission or under
  `sendReserve` it sends nothing and settles `#none` (H7); else it sends `'replicate'` (no
  records, chunks 0, the permission's seq, the pred, the committed root, vs, copies this node)
  to the other voters and the own acceptor when a voter (`'replications'`), with a timer at the
  permission's end, recorded as a `PBReplication` (`waiter`, `permission`, `rid`, `root`, `acks`,
  `nacks`, `isOwnPending`, `token`) in `PBHolder replications`. An ack of another incarnation is
  dropped (`'stale_replies'`), of another term or request ignored, of a learner never counted
  (D54); only an ack answering a replication (a learner's too) raises the hint; the own acceptor's ok counts as a
  voter's, its refusal as neither. Once the own
  acceptance answered, the replication is decided: `#committed` exactly when a majority of the
  voters acked while the permission is valid (the commit point, CP 1.7 step 9), teaching the own
  acceptor the root (logged) and clearing a suspicion it answers; more refusals than a majority
  allows, the permission's end (a timer that comes earlier is set again for the time left) or a
  failed own append end it unknown
  (`'replication_failures'`, the node and its acceptor suspect for the term): its waiter is
  settled with a `PBOutcomeUnknownError` whose text is `proto_db`'s for the case, `Node <id>:
  <why>; the root (epoch <e>) may or may not take effect`, where why is `the lease ended before
  this node observed the outcome (<n> acknowledgements, <m> needed, were counted only after the
  lease had ended)`, `<k> members refused the root, and only <n> of the <m> acknowledgements
  needed arrived` or `only <n> of the <m> acknowledgements needed arrived before the lease ended`;
  a failed own append is `Node <id>: the commit of root epoch <e> failed after the root was sent
  (<the failure>); peers may have acknowledged it, so it may or may not take effect`, the
  failure being the reason of the `PBAcceptorDiscarded`.
- **Base choice** (`cluster/holder.st`, CP 1.6): `proto_db`'s `_lease_base`, `recover_root`,
  `_phase_1_floor`, `_base_needs_commit` and the refound and hard guard, as rules over the values
  `PBBaseDecision base:needsCommit:outcome:` (`base`, `needsCommit`, `outcome`: `#ok` or `#stale`,
  `isOk`) and `PBBaseChoice` (a choice or a recovery round in progress: `waiter`,
  `permission`, `every`, `phase`, `rid`, `token`, `suspected`, `answers`, `learnt`, `current`,
  `answered:accepted:committed:state:`), kept in `PBHolder choices`. `dispatchBaseWanted:in:now:`
  is `leaseBase:waiter:in:now:`: a certain permit or a base already bound under the permission
  is the base; else a recovery round (`'query'`, ballot 0, to the other voters, a timer of
  `requestTimeout`, `receivedAnswer:in:now:`; an answer of another incarnation is dropped,
  `'stale_replies'`, a sender's later answer replaces its earlier one) that ends when
  `recoveryDone:in:` answers true: every other voter answered, or, unless `every`, a majority of
  the voters are witnesses (state `'ok'`) that answered, this node counted when it is one. The
  round counts `'recoveries'`; with fewer witnesses than a majority it settles a `PBConflictError`;
  else its result is the highest accepted root of the witnesses (this node's included), their
  committed roots are learnt (`PBLearnCommitted`, accept false, not logged), the hint rises to
  their accepted labels, and the suspicion held at the send is cleared (the acceptor's half by
  `PBRecovered suspected:`, `acceptRecovered:in:now:`, only when at most it). When
  `phase1Floor:` answers true (the permission's root is a known root other than the empty space
  labelled 0, R127) that root is the base if it orders above the result. With no root known
  anywhere the shared storage's persisted root is read (`PBReadPersisted token:`, answered by
  `PBStorageRead token:root:failure:`; `'storage_root_reads'`, learnt committed, not accepted) and
  a term below its label + `refoundStep` refounds: the hint rises to that and the decision is
  `#stale`. A committed root of a later term, or of this term above the base, makes it `#stale`;
  a base below the committed root this node knows reads the persisted root: none, one below it
  or a failed read settles the `PBCorruptionError` that names the operator's remedy (D46), one at
  or above it refounds from it. A base labelled above the term is `#stale`. `needsCommit` is true
  when the base is neither the empty space nor the committed root this node knows (R50); the
  dispatcher reads no base: the round's re-commit build reads its SpaceRoot, and a read that fails
  there sent nothing (R233). (`PBProbeRoot root:token:`, answered by `PBRootProbed
  token:readable:`, `isReadable`, is the rejoin's probe of its adopted root.) An `#ok` base is bound to the
  permission (the next choice under it is certain; `predFor:in:`), and so is each root committed
  under it (`proto_db`'s `bind_root`): a later round under the permission builds on the last
  committed root, which counts as committed knowledge. `PBRecoverWanted every:waiter:`
  (`dispatchRecoverWanted:in:now:`) runs a round alone and settles `{ known. root }` or its
  `PBConflictError`. See [deviations.md](deviations.md#cluster-mode).
- **Commit round** (`cluster/holder.st`, spec 5.6, D-LIVE-2, CC11, CC18): `proto_db`'s
  `_run_round`, `_permit_round`, `_keep`, `_take_kept`, `_await_retries` and `_drop_kept` as a
  pure state machine, `PBCoordinatorCore >> round:in:now:` (an event, a `PBRoundState`, the
  node's clock) answering a `PBStep` whose state is the new `PBRoundState` (`config:`; `queue`,
  `phase`, `batch`, `permission`, `outcome`, `committed`, `base`, `current`, `live`, `building`,
  `built`, `conflicted`, `longest`, `tried`, `rounds`, `awaiting` (the held callers),
  `awaitCount`, `stale`, `holdToken`, `rejoinBallot`, `isHeld`, `withRejoinBallot:`, which never
  lowers it). A commit is a `PBRoundEntry token:caller:willRetry:deadline:` (`caller`: its client,
  `proto_db`'s `entry.thread`; `willRetry`: its caller retries a conflict at once; `deadline`
  carried for the standalone shell). Events (`PBRoundEvent`, `roundWith:in:now:`):
  `PBRoundEnqueued entry:`, `PBPermitted permission:` (a `PBPermission` or an error value),
  `PBBaseDecided decision:` (a `PBBaseDecision` or an error value), `PBBuilt entry:root:micros:`
  (entry `nil` for the re-commit of a base that needs one; root `nil` for nothing to publish),
  `PBBuildConflict entry:error:`, `PBBuildFailed entry:error:tierFailed:micros:` (`isTierFailed`: whether
  the commit's tier had failed, a Boolean the shell always passes; `micros`: how long the failed
  build ran, counted in the round's longest build for CC11 and CC18; `entry:error:tierFailed:`
  records 0), `PBReplicated outcome:`
  (`#committed`, `#none`, or the replication's `PBOutcomeUnknownError`; a bare `#unknown` is
  refused; `outcome`, `error`),
  `PBHoldExpired token:`, `PBDropKept caller:`. Effects: `PBAskPermit`, `PBAskBase permission:`,
  `PBBuild entry:base:stamp:` (stamp `{ term. base epoch + 1 }`), `PBReplicate
  permission:root:pred:`, `PBSettle` of an entry's token (`true`, `false`, or an error value),
  `PBReportDone permission:outcome:root:` (a root exactly with `#committed`), `PBCount`, and the
  hold `PBTimer`. One round at a time takes the whole queue under one permission; a base that
  needs a commit is re-committed first (its unchanged root, one replication); each entry builds
  on the previous root and a conflict fails alone; before each build after the first,
  `groupBoundAllows:now:` (CC11) asks for `sendReserve` plus the longest build of the round, the
  rest going back to the head of the queue, not as attempts; before any send `mayReplicate:now:`
  refuses, with a retryable `PBConflictError` and nothing sent, less than `sendReserve` left
  (R121, `'sends_refused_reserve'` while the permission is valid; the text names the time left, `sendReserve`, the round's
  longest build, the belief and `leaseDuration`, CC18) and a term below the rejoin ballot (L14;
  `dispatchReplicateWanted:` checks it again at the send against the acceptor's ballot and then
  sends nothing, `#none`). A build error of any class fails its commit alone and the round builds
  the next entry (a deviation from rc4, [deviations.md](deviations.md#cluster-mode)); the
  re-commit's error ends the round. Every build, the re-commit's too, comes before the round's
  `PBReplicate`, so a failed build sent nothing: a failed re-commit ends the permission `#none`,
  never `#unknown` (R233). A build that failed with exactly `PBUnexpectedError` (never a
  subclass) once the permission is no longer valid, the tier not failed, is a retryable
  `PBConflictError` "the write permission expired before its base could be read; nothing was
  sent" whose `cause` is that error (`PBConflictError text:cause:`; R212, R231): a commit's
  fails alone, as a conflict of its build; the re-commit's ends the round.
  `#committed` settles the built entries `true`; `#none` is a retryable conflict; an unknown
  outcome settles every built entry with the replication's `PBOutcomeUnknownError` (its text
  says why), never retried. A `#stale` base requeues the
  round at the head of the queue and ends the permission `#unknown` (unless a round under it
  committed); after `termRetries` (5) stale permissions in a row the queued commits fail with a
  `PBConflictError`. A conflicted entry that will retry, while the
  permission is valid and at most `permitRetries` rounds ran, gets a `PBConflictError` with
  `permitHeld` true (`PBConflictError held:`), and the permission is kept for
  max(min(`retryHold`, the time left), `retryWait`) (`retryWait` when no retry is held); once
  every held caller has a commit queued (with none held, as many commits as the round's
  conflicts), or a `PBDropKept caller:` says an awaited one is not coming, the next round runs
  under it; its `PBHoldExpired` ends the wait (what is queued runs, else the permission ends).
- **Rejoin rules** (`cluster/rejoin.st`, CP 'A node that lost its disk', R51, R78a, L13, L14,
  L18): `proto_db`'s `_rejoin`, `_rejoin_round`, `_gather`, `_rejoin_decision`,
  `_complete_rejoin`, `_on_ballot_query` and `force_rejoin` as rule methods of
  `PBCoordinatorCore` over `PBRejoin` (`idle`; `phase`: `#idle`, `#gather`, `#probe`, `#adopt`,
  `#retry` or `#failed`; `isForced`, `blocked`, `ballot`, `attempt`, `answers`, `pending`, `log`), kept
  in `PBNodeState rejoin`, and `PBRejoinAnswer from:` (`state`, `accepted`, `committed`,
  `promised`, `ballot`, `highestLabel`). An acceptor report still rejoining starts the rejoin
  (`rejoinCheck:now:effects:`, from `dispatchAcceptorDecided:in:now:`) unless its tier failed or
  the node is fenced. A round (`rejoinRound:now:effects:`) is a plain gather: a `'query'` to
  every other voter, re-asked up to `gatherAttempts` times, each attempt a new rid and a
  `requestTimeout` timer (`rejoinAnswered:in:now:effects:`, `rejoinTimer:in:now:effects:`).
  `rejoinDecision:forced:in:` answers `{ ids. how }` or nil: `#new` (every other voter loaded,
  none with an accepted root or a promised term), `#rootless`, `#witnesses` (at least
  `rejoinAnswersNeeded:forced:`, min(V - 1, V - majority + 1) `'ok'` answers) or `#forced`
  (majority - 1 loaded). `#witnesses` and `#rootless` take the ballot round: a gather with
  `rejoinBallotFor:in:` (above every promise and label reported, the highest term seen and the
  hint, at this node's rank), whose `'ok'` answers count only when they echo it, and that must
  decide `#witnesses` or `#rootless` again (counted `'rejoin_ballots'`), else the rejoin is
  blocked and retried. The adopted root is probed (`rejoinProbed:in:now:effects:`; unreadable:
  blocked, retried); then the acceptor takes `PBRejoinLearnt learnt:seen:accepted:committed:ballot:log:`
  (refused by an acceptor attached to another log)
  (`acceptRejoinLearnt:in:now:`): it appends the promise of learnt, the accepted root and the
  rejoined marker, in that order, synced, and adopts them (`restore:seen:`), the committed root
  as committed knowledge and the ballot as `rejoinBallot`; its step coming back ends the rejoin
  (counted `'rejoins'`, the hint raised), its append failing fails it (`rejoinDiscarded:in:`).
  `rejoinBlockedIn:` is why a rejoining node cannot complete (`proto_db`'s `rejoin_blocked`).
  The witness: a ballot query to an `'ok'` acceptor promises the ballot (`promise:`, suspect for
  a grant it ends), appends it synced when above `loggedPromise`, and answers echoing it; any
  other state answers as a plain query; a fenced node answers none. `PBRejoinWanted`
  (`dispatchRejoinWanted:in:now:`, the operator's forceRejoin) forces a rejoin not completed
  yet and hands the acceptor `PBForceRejoin` (`acceptForceRejoin:in:now:`): a survivor forgets a
  committed root above its accepted root and needs a confirmation again. `PBLogDetached log:`
  (it names the `PBLoggedRoots` detached; `new` is `PBValidationError`;
  `rejoinDetached:in:now:`, `proto_db`'s detach) drops the rejoin and its forced flag (a late
  report of the detached log starts nothing; a forceRejoin meanwhile is for the next log), and a
  report over another log than the one a rejoin runs for starts a fresh one. `PBConfirmed`
  (`dispatchConfirmed:in:now:`, `acceptConfirmed:in:now:`) clears `needsConfirmation`. See
  [deviations.md](deviations.md#cluster-mode).
- **Root order** (`cluster/rootlog.st`): `PBLabeledRoot` (`label:record:`, the record `nil` for
  the empty space; `label`, `record`, `epoch`, `key`: label, epoch, segment bytes, offset) and
  `PBRootOrder` (`compare:with:`, `max:with:`, and `compareKey:with:`, which takes only keys answered
  by `PBLabeledRoot key` and applies no corruption rule), the only comparison of roots.
  An unknown root is `nil` and orders below every known one; two different roots with equal
  label and epoch are `PBCorruptionError`.
- **Acceptor log** (`cluster/rootlog.st`): `PBAcceptorLog`, `proto_db`'s RootsLog (kind
  `'ROOT'`). Class side: `path:` (resolves the path to its real path, `FileReference >> realPath`,
  so a symbolic link names the real file's lock, a link loop being `PBUnexpectedError`; takes the
  lock on that path plus `lockSuffix` (`'.lock'`) first, a held lock being `PBUserError` naming
  the lock file; then opens or creates the log and its
  directory with `PBFramedLog openAppend:kind:` and syncs the file, its directory and the
  parent directory), `encode:label:root:` (the 41-byte entry of kind `#accepted`, `#committed`,
  `#promise` or `#rejoined`; the root a `PBRootRecord` or `nil`; a root above version 4 is wrapped in a
  versioned entry, kind 7 and the version u16 before the 41 bytes, rc6 `_versioned`), `decode:path:` (pure:
  payloads to a `PBLoggedRoots`; kinds 1 to 7), `logKind`, `framedLogClass` (a test seam). An open log
  answers `append:label:root:` (`#accepted`, synced, or `#committed`, not synced), `promise:`
  (synced; a term not above the durable promise writes nothing), `markRejoined` (synced),
  `load`, `close` (idempotent), `isClosed`, `isFailed`, `path`. The first versioned entry appended to a log of
  log format 2 raises its header to 3, in place and synced, before the entry is written
  (`PBAcceptorLog >> _append:sync:`, rc6 `rootlog._write`); `PBFramedLog >> headerVersion` answers 2 or 3. The methods are not serialized:
  one caller (the acceptor actor) owns the writes, and `load` (which reads by path) is safe from
  any caller. A failed write or sync is
  `PBUnexpectedError` and poisons the log: every later write is `PBUnexpectedError` until it is
  reopened; a closed log refuses writes with `PBClosedError`. `PBLoggedRoots` answers
  `accepted` and `committed` (`PBLabeledRoot` or `nil`), `promise` (0 when none), `top`,
  `isRejoined`, `dataEntryCount` (kinds 5 and 6) and `entries` (`PBLogEntry`: `kind`, `label`,
  `root`, `seq`, `pred`, `records`, `ranges`, `flags`; `nil` where the kind has no such field).
  Malformed entries and two different roots of one kind with equal label and epoch are
  `PBCorruptionError`.
- **Wire messages** (`cluster/protocol.st`): `PBClusterMessage`, the 22 message types of
  `proto_db`'s cluster protocol, at version 17 (`protocol.py` at `v2.0.0rc6`: the precondition model, and records
  that may be format 8; phase 4 Task 20, 16 since Task 19 before it). Class side: `protocolVersion` (17), `schema`
  (a fresh `Dictionary` from each type to its `name -> kind` Associations in the order of the
  format spec's table; kinds `#int #number #str #bool #root #records #uuid #optBytes #optStr
  #ranges #strs #after`), `type:from:fields:` (a message to send: exactly the fields of the type,
  as `name -> wire value`; anything else is `PBValidationError`), `decode:` (the body of one
  frame; another protocol version is refused), `decodeRecorded:protocol:` (a body recorded at protocol 14,
  15 or 16, read for the record only: the rc4 conformance vectors), `rootFrom:` / `rootValue:` (a wire root and a
  `PBLabeledRoot` or `nil`: `[0, nil, nil, label]` is the empty space, the 3-item form reads with label 0 and
  is never written; a root above version 4 carries its version as a fifth item, written so and read at it,
  `readableRootVersions` being `PBFormat readableVersions`, 2 to 8; a fifth item of 4 or less is malformed),
  `rangesFrom:` / `rangesValue:` (`nil` or `{ segment bytes. start. end }` triples, start <=
  end) and `afterFrom:` (`nil` or `{ seq. holder }`). A message answers `type`, `from`, `at:`
  (a fresh copy of a field's wire value; the optional `'unknown'` of `'fetched'` and `'commit_info'`
  reads `false` when absent), `includesField:` (whether an optional field is carried) and
  `encode` (the msgpack map `v type from`, the fields in table order, then the optional fields
  carried). `type:from:fields:` takes the optional fields too. `decode:` signals `PBClusterProtocolError` (a `PBCorruptionError`) for
  bytes that are not one msgpack map (the text names the Python type msgpack-python decodes, as `proto_db`'s
  does: "got list" for an array, "got int" for an integer, and so on), a map key that is not a str or bin, a missing `v`, `type`
  or `from`, another version, an unknown type, a missing or ill-typed field, an ill-typed optional field, or a timestamp ext
  msgpack-python would refuse (extra fields included); extra fields are ignored and never
  re-encoded. `type:from:fields:` also refuses integers of 2^64 or more and the 3-item root
  form. The rules where `proto_db`'s code and format spec differ are in
  [deviations.md](deviations.md#cluster-wire-messages).
- **Frames** (`cluster/protocol.st`): `PBClusterFrame`, class side only. `maxFrameBytes`
  (67108864, `proto_db`'s `MAX_FRAME_BYTES`) and `tagSize` (32). `encode: aMessage to: aNodeId
  key: aKeyOrNil` answers the 4-byte big-endian length then the body; `lengthFrom:` reads the
  length from the first 4 bytes alone and refuses one above `maxFrameBytes`;
  `decodeBody:to:key:` answers the message of a body; `decode:to:key:` that of a whole frame
  (its length must be the size of its body). Without a key (`nil`) the frame is protocol 17 byte
  for byte. The receiver is a non-empty String without NUL, else `PBValidationError`. With a key
  (a `ByteArray` of at least 32 bytes, else `PBValidationError`) the body
  is the msgpack bytes followed by the tag HMAC-SHA-256(key, UTF-8(receiver id) ‖ 0x00 ‖
  msgpack bytes); the length covers both and the 64 MiB limit is unchanged. A tag that does
  not match (another key, another receiver, a changed byte, an unkeyed frame) is
  `PBClusterProtocolError` whose text names authentication; the tags are compared over all 32 bytes.
  Every refusal of received bytes is `PBClusterProtocolError`, and so is encoding a body over
  the limit, as in `proto_db`'s protocol.py. The divergence from the protocol and the
  trusted-network assumption are in [deviations.md](deviations.md#cluster-mode).
- **Transports** (`cluster/transport.st`): `PBInProcessTransport` and `PBTcpTransport`, the two
  implementations of `PBClusterTransport`'s protocol (`proto_db`'s `transport.py`). `start: aNodeId
  peers: aMembership key: aKeyOrNil handler: aBlock` begins receiving: the node id must be a
  member of the `PBMembership`, the key is `nil` or a `ByteArray` of at least 32 bytes, and
  the one-argument block gets each valid, decoded `PBClusterMessage`; a second `start` (or one after `stop`) is
  `PBValidationError`. `send: aMessage to: aNodeId` frames the message for that node
  (`PBClusterFrame`, with the key) and never blocks: a frame over the limit is
  `PBClusterProtocolError` and anything but a `PBClusterMessage` `PBValidationError`; before
  `start` and after `stop` it is a silent no-op; a lost frame is counted, never signalled.
  `stop` answers a `Future` that settles (with `true`) once nothing more is delivered and the
  transport's actors have finished; it is idempotent. `stats` answers a `Dictionary` of
  `'frames_sent'`, `'frames_dropped'`, `'frames_rejected'` and `'connections_dropped'`
  (`PBClusterTransport statNames`). A `PBDBError` signalled by the handler is written to stderr
  and delivery goes on. `isRunning` answers whether the transport is started and not stopped.
  - `PBInProcessNetwork new` (or `seed: anInteger`) is a network of endpoints inside one
    process; `endpoint` answers a new `PBInProcessTransport`. Every message is framed by its
    sender and decoded by its receiver, each with its own key, so a keyed endpoint and an
    unkeyed one refuse each other's frames (`'frames_rejected'`). Faults: `drop: p duplicate: q`
    (probabilities from 0 to 1, drawn from the seeded generator), `partition: anArrayOfGroups`
    (frames flow only inside a group) and `heal`; a stopped endpoint is a crashed node, its node
    id free for a new endpoint. Each endpoint delivers on an actor of its own, in arrival order.
  - `PBTcpTransport listenOn: aPort host: aHost` (port 0 picks a free port; an address that
    cannot be listened on is `PBValidationError`) and `withListener: aServerSocket` (for tests
    that publish ports first), each also with `requestTimeout:` (a positive Integer of
    milliseconds, default `defaultRequestTimeout`, 1000, the timeout of every connect and write).
    `port` answers the port listened on. Frames are length-prefixed over TCP; connections are
    one-way (a node writes only on its own outbound connections). One listener actor accepts;
    one reader actor per connection reads each frame, checking the length before it reads the
    body, and closes the connection at the first refused frame; one sender actor per peer
    drains that peer's queue (bounded at `maxFrameBytes` bytes, the oldest frames dropped first),
    connecting on demand; a failed write is retried once at once on a fresh connection, and a
    failed connect drops the frame and starts a back-off of 100 to 200 ms (`backoffBase`
    microseconds to twice it) during which the frames to that peer are dropped. The handler is called on the readers,
    concurrently with several peers. The differences from `proto_db` are in
    [deviations.md](deviations.md#cluster-mode).
- **The coordinator shell** (`cluster/coordinator.st`, `proto_db`'s `ClusterCoordinator`):
  `PBClusterCoordinator nodeId: anId peers: anArrayOfPBPeer options: aDictionary` (the options of
  `PBClusterConfig`; `#transport` is a test seam, an unstarted `PBClusterTransport`, else a
  `PBTcpTransport` listens on the member's port with `requestTimeout`). `start` opens the
  transport and starts the node with no acceptor log; a start whose transport fails (a port in
  use) leaves the node stopped, as `proto_db`'s does, and signals the transport's error; a
  coordinator is started once (`PBUserError` for a second `start`); `_attach: aTier` (a `Future`) loads the
  tier's roots into a fresh `PBLoggedRoots` and attaches the acceptor, refusing with
  `PBValidationError` a `#startupGrace` below `leaseDuration + driftMargin` over a log that is
  not empty in a cluster of more than one member (L17); it answers `true` at once for the tier
  attached already, or for a tier over the same `storage` object, and refuses another with
  `PBValidationError`; `_detach: aTier` detaches only that tier (or one over its storage), and
  on a stopping node resolves only once the stop has settled; `_detach` detaches whatever is attached (each a `Future` of the tier detached, `nil` for none); a detach hands the
  dispatcher `PBLogDetached`. `stop` answers a `Future` that settles once every pending `Future`
  is settled (a replication in flight `#unknown`, the rest `PBClosedError`), the acceptor step in
  progress has run (the steps queued behind the stop are dropped) and the transport stopped. `stats` (CC24) holds every counter of the rules (0
  until counted; among them `'ignored_messages'`, valid messages from a member of a type never
  sent at DEPTH 0, `PBCoordinatorCore class >> ignoredTypes`, CC7), `'messages_ignored'`
  (messages whose sender is not another member) and
  `'healthy'`, `'fenced'`, `'tier_failed'`, `'persisting'`, `'rejoining'`, `'rejoin_blocked'`,
  `'failure'`, `'dispatch_seconds_max'`, `'dispatch_slow'` (dispatcher steps over 10 ms). The flags read the published
  states; the counters are effects of the rules' turns, so `'rejoins'` rises one turn after `'rejoining'` turns false. `forceRejoin`, `committedRoot` (a `PBLabeledRoot` read from an Atom),
  `committedEpoch`, `needsConfirmation`, `isFenced`, `isRunning`, `nodeId`, `config`,
  `isHealthy` (`stats` `'healthy'`), `owner` (this node while its ownership is live, else the
  owner it learnt last, `nil` when none), `clusterSize`, `voters`, `isVoter`, `majority`
  (`proto_db`'s healthy, owner, cluster_size, voters, is_voter and majority),
  `acceptorState` and `nodeState` (the published states). For the round runner, all `Future`s:
  `_permit` and `_permitWithin:` milliseconds (a `PBPermission`, or rejected with `PBTimeoutError`, `PBUnexpectedError` when fenced,
  `PBClosedError` when not running), `_baseFor:` (a `PBBaseDecision`), `_replicate:under:`
  (`#committed`, `#none` or `#unknown`; rejected with `PBCorruptionError` for a protocol
  violation, `PBValidationError` for a root not built for its permission), `_done:outcome:` and
  `_done:outcome:root:`, `_confirmed` (each `true` once dispatched; rejected with
  `PBClosedError` when not running, also when it races the stop, and `PBUnexpectedError` when
  fenced). A tier answers the protocol `PBSharedTier` implements: `storage`, `loadRoots`,
  `logAccepted:`, `logCommitted:`, `logPromise:`, `logRejoined`, `readPersisted` and `canRead:`; a write that signals a `PBDBError` or a
  `FileSystemError` fails the tier (the step discarded, `'tier_failed'`); a `PBDBError` a rule's
  decision signals drops that message (written to stderr; a local request, or the waiter of an
  own message the acceptor decides, is rejected with it); an error while a decided step's effects
  are performed fences; any other
  error escaping the dispatcher or acceptor actor fences the node for the life of the process. The test seam
  `nodeId:peers:options:rules:acceptorClass:` takes other rules and a subclass of `_PBAcceptor`.
  The differences from `proto_db` are in [deviations.md](deviations.md#cluster-mode).
- **The shared tier** (`cluster/tier.st`, `proto_db`'s `PlainTier`): `PBSharedTier storage:
  aClusterStorage nodeId: anId` opens the node's acceptor log at
  `cluster/<logName>.roots` in the space directory (`logName:`: the id when it matches
  `[A-Za-z0-9._-]{1,64}`, else the hex of its UTF-8 bytes, CC21). A second open of one node's log
  is `PBUserError` naming `cluster/<logName>.roots.lock`; a log holding kind-5 or kind-6 entries
  is `PBNotSupportedError` (CC15); a storage not opened with `clusterPath:` is
  `PBValidationError`. It answers the coordinator's tier protocol (`storage`, `loadRoots`,
  `logAccepted:` and `logCommitted:` taking a `PBLabeledRoot`, `logPromise:`, `logRejoined`,
  `readPersisted`: the storage root as a `PBLabeledRoot`, label and epoch from the SpaceRoot's
  cluster fields, or label 0 and the storage epoch for a plain root, `nil` for an empty space;
  `canRead:`), and `flushLocal`, `persist: aLabeledRoot` (`true` once published, at the version
  `rootVersionOver: { the current root's. aLabeledRoot's }`, as rc6 publishes it; `false` when the
  storage holds a newer root in root order, or that root at a version at or above its own (the
  version is outside the order), `#busy` when the root lock is held
  elsewhere; it never waits, CC19; `PBValidationError` when the label or epoch is not the
  SpaceRoot's `clusterTerm` or `clusterEpoch`), `close`, `nodeId`, `logPath`. `canRead:`
  signals `PBClosedError` on a closed storage. `logClass` is a test seam, and
  so is `PBAcceptorLog class >> _syncDirectory:`. The differences from `proto_db` are in
  [deviations.md](deviations.md#cluster-mode).
- **Commits in cluster mode** (`cluster/round.st`, Task 23; `proto_db`'s `_run_round`,
  `_permit_round`, `_commit_base` and `Database.run`'s held retries): in a space opened with
  `PBObjectSpace storage:coordinator:`, `commit`, `newDatabase:` and `run:` keep their API and
  go through the coordinator: the space's round runner hands each commit to its
  `PBClusterRound`, which performs the effects of the core's round (`round:in:now:`): one write
  permission per round for every commit queued, the base, the builds (each stamped
  `{ term. epoch }`, its SpaceRoot `databases:term:epoch:previous:`), the tier's `flushLocal`
  before the replicate (L11), the done before the next permit (R148). The atoms a commit wrote
  are saved before the permission is asked. A commit answers once a majority acknowledged its
  root (`true`); a conflict is `PBConflictError` (retryable, nothing sent; `permitHeld` when the
  round keeps its permission for the caller's retry); `PBOutcomeUnknownError` once its root left
  the node and no outcome is known; `PBTimeoutError` when no permission comes within
  the space's `lockTimeout` when one was given, else `acquireTimeout` (the text names the bound). `run:` retries a held conflict at once, without the
  backoff (it counts as an attempt), and tells the round when a held retry is not coming.
  `close` closes the round first: a commit in it whose root has not left the node is
  `PBClosedError`, one whose replicate left is `PBOutcomeUnknownError`. A cluster commit never
  writes `space.root` (the persister's, below). The
  coordinator's `stats` add `'critical_commits'` and `critical` (a Dictionary of summed seconds,
  `'build'` and `'replication'`).
- **Reads in cluster mode** (`space.st`, Task 24; `proto_db`'s `_read_storage_root`,
  current_root and committed_epoch): a snapshot (a new transaction, `listDatabases`,
  `openDatabase:`) of a cluster space starts from the newest committed root its node knows, the
  coordinator's `committedRoot`. When the node knows none, it recovers it from the peers first
  (`PBClusterCoordinator >> _recover`, `proto_db`'s recover_root: the committed roots a majority
  of witnesses reports, published to the readers before the recovery answers); a recovery that
  fails (`PBConflictError`) is written to stderr (`recovery from the peers failed ...; reading the
  persisted root`), and only if the node still knows none is the persisted root read and taken
  as committed (`_observePersisted:from:`, counted `'storage_root_reads'`; the empty space as the
  root labelled 0 with no record, so the next snapshot neither recovers nor reads the storage
  again; nothing is learnt from a tier detached meanwhile). Before it, while the
  coordinator's `needsConfirmation` holds (after every attach, and again after `forceRejoin` on a
  survivor), the space runs a confirmation: `_confirmed`, then a commit that writes nothing
  (`PBCommitEntry confirmationDeadline:`) through the round runner, which obtains a write
  permission and commits the base first when it needs a commit, so a restarted node reads at or
  above every root a majority committed (L18). A `PBTimeoutError`, `PBConflictError` or
  `PBOutcomeUnknownError` of the confirmation is written to stderr (`Confirming the committed
  root under the cluster lease failed: ...`) and the read goes on from the root the node knows.
  A commit publishes its root to the node's readers before it returns
  (`PBClusterCoordinator >> _publishCommitted:`), so it reads its own write. The readers' root
  keeps the higher of the roots published (`PBRootOrder`); `PBPublishCommitted root: nil`, which
  the acceptor publishes when `forceRejoin` on a survivor drops its committed root, drops it, and
  an attach resets it to the committed root of the log attached. The confirmation, as every
  cluster commit, waits for its permission up to the space's `lockTimeout` when one was given
  (`storage:coordinator:lockTimeout:`), else up to the coordinator's `acquireTimeout`.
  A transaction that writes nothing asks for no permission and is no barrier; a commit that writes
  something and returns normally is (`run:` writing `'_read_barrier'`, and `newDatabase:`).
- **The persister** (`cluster/persister.st`, Task 25; `proto_db`'s `Persister`): `PBPersister
  tier: aTier coordinator: aCoordinator writer: aWriter` (made by `PBObjectSpace
  storage:coordinator:`, the seam `_newPersister`, started after the attach and stopped by
  `close` before the detach) runs a pass every `persistInterval` on a low band actor: the
  node's newest committed root, when it orders after the persisted one, is written when this
  node committed it (`PBClusterCoordinator >> _committedHere:`) or when the oldest unpersisted
  root has waited `persistLag`; only the newest root is written, through `aWriter persist:`
  (the space's round runner, `PBRoundRunner >> persist:`, the tier's `persist:` on the actor that
  makes every other write of the storage); `false` reads the persisted root again (never
  backwards), `#busy` is retried at the next pass. A pass that does not write while behind reads
  the persisted root at most every max(`persistInterval`, min(250 ms, `persistLag` / 4)), at
  once when `sync:` waits, and teaches it to the coordinator as committed
  (`_learnPersisted:from:`, not counted `'storage_root_reads'`). A `PBDBError` or
  `FileSystemError` of a pass is retried with a delay doubling up to 1 s; any other error stops
  persisting on the node (`_persistenceFailed:`: `stats` `'healthy'` and `'persisting'` false,
  `'failure'` names it; the node keeps voting and committing) and fails every `sync:` at once.
  `start`, `stop` (a `Future`), `waitFor:within:` (what `sync:` waits on), `persistedEpoch`,
  `persistedRoot`, `isRunning`, `failure`, `stats` (`'cycles'`, `'roots_written'`,
  `'roots_behind'`, `'roots_busy'`, `'errors'`, `'refreshes'`, `'persisted_epoch'`, `'last_error'`). The
  space's `_persister` answers it; `persisterStats` is the public read of its `stats`.
- **AVL** (`avl.st`): `PBNode`, `PBPosNode`, `PBKeyNode`, `PBCountedKeyNode`, `PBValueBox`, and
  `PBAvl` (class-side `posAt:index:`, `posInsert:...`, `keyAt:key:`, `keyPut:...`, `check:` and
  others). Positional trees are not subclassable; a keyed node class may be extended with fields.
  A large value is stored in a `PBValueBox`. The indexes and the rank access use these
  `PBAvl` class-side functions, ports of `proto_db`'s `avl.py` (an order key is a
  `PBKeys orderKey:` value; a `nil` bound is open):
  - `keyDo:over:fromOrderKey:inclusive:toOrderKey:inclusive:` evaluates a `[:key :value]`
    block over an order-key range, in key order (`avl.key_iter_okey_range`), and
    `keyReverseDo:over:` over the whole tree in descending order (`avl.key_iter_reversed`).
    `nodeDo:over:fromOrderKey:inclusive:toOrderKey:inclusive:` evaluates a block with each node
    of the range itself, and `nodeDo:over:side:` with each node of a contiguous range that a
    block decides (negative below it, positive above it, 0 inside): the vector index reads a
    list of its store by the list number, an Integer compare, through it.
  - `keyCountBelow:orderKey:inclusive:` answers the number of keys below an order key (or
    equal to it, when inclusive) in O(log n) (`avl.key_count_below`).
  - `keyFromSorted:nodeClass:` builds a balanced keyed tree from an Array of `{ key. value }`
    pairs in strictly increasing key order, and `keyFromSortedOrderKeys:nodeClass:` builds
    one from `{ order key. key. value }` triples (`avl.key_from_sorted`,
    `avl.key_from_sorted_okeys`). The shape is `proto_db`'s node for node. A key out of order
    or repeated, an element that is not an Array of 2 (pairs) or 3 (triples) elements, and a
    node class that is not keyed (checked even for an empty Array) are `PBValidationError`.
  - `keyWeight:` and `keyWeightBelow:orderKey:inclusive:` answer the occurrences of a
    `PBCountedKeyNode` tree, in all or below an order key (`avl.key_weight`,
    `avl.key_weight_below`).
  - `keyDo:over:fromWeight:descending:` evaluates a `[:key :value :skip]` block from
    occurrence `rank` on, where `0 <= rank <= keyWeight:`; the block's third argument counts
    the first node's occurrences before that rank (`avl.key_iter_from_weight`).
  - `posDo:over:from:` and `keyDo:over:from:` walk from a position, `0 <= start <= count`
    (`avl.pos_iter_from`, `avl.key_iter_from`).

  The weight functions refuse a tree that is not weighted, and a rank or start out of range,
  with `PBValidationError`. Every walk evaluates its block as it reaches each node, so a `^`
  from the block stops the walk.
- **Roots**: `PBSpaceRoot` (`databases`, `clusterTerm`, `clusterEpoch`, `clusterPrevious`;
  `databases:` and, for a cluster commit, `databases:term:epoch:previous:`; `databases:stamp:previous:` chooses between them),
  `PBDatabaseRoot` (`objects`, `mutables`, `version`, `committedAt`, `previous`, `origin`).
  A DatabaseRoot without `mutables` is `PBCorruptionError`; a SpaceRoot written by a cluster node
  is `PBNotSupportedError` in a space without a coordinator.
- **`PBNotation`**: `describe:`, `describeObject:`, `describeDatabase:`, `describeRoots:`,
  `describeMutables:`, `describeIndexes:`, `describeOrigin:`, `dumpSpace:to:` (the JSON of
  `proto_db`'s verifier `--out`), `jsonText:`, `build:`, `describeRaw:`, `floatHex:`,
  `floatFromHex:`. `describeObject:` has the kinds of `proto_db` 2.0.0rc6: `{'registry': type, 'attrs': ...}` for a
  `PBModuleList` or `PBRegistryCatalog` and `{'catalog': type, 'attrs': ...}` for one of the 16 catalog
  records, beside `'object'` and `'opaque'`, with the attributes sorted by name, and `'parents'` after
  `'attrs'` for a record that has parents (a stored parent as its object description, a registry name as
  `{'str': name}`). The dump of each rc6 vector space is the manifest's contents
  (`tests/conformance/rc6_contents.st`). A record of a data type (D110) is described as an object:
  `dataTypesOf:` (the data types of a version's stored `__semanticCatalog`), `dataTypesOfCatalog:`,
  `describeObject:dataTypes:`, `describeDatabase:dataTypes:`; a catalog with a field of the wrong kind gives
  none, and `dumpSpace:to:` keeps the data types of the databases it described before, in sorted order.
- **`PBPublisher`**: the publish protocol of a space's commits, owned by its round runner
  (`space:`, `publishGroup:`: one result per entry, `true`, an `Exception` or `#locked`;
  `closeStorage`).
- **`PBRoundRunner`** (`round.st`): the space's commit queue, an actor (`space:` answers the
  proxy, `space:publisher:` over a given publisher, the seam `PBObjectSpace >> _newRunner` a
  test subclass overrides; `enqueue:` answers the entry's `Future`; `closeStorage`; in cluster
  mode `persist:`, the persister's write, the tier's `persist:` on this actor;
  `firstLockDelay`, `longestLockDelay`). Every entry a round takes is settled: an error while
  settling one entry, or any later error of the round, ends the entries it concerns in
  `PBUnexpectedError` naming the cause (`PBOutcomeUnknownError` unless the entry only found the
  root lock held), and a result that is not a decision is `PBOutcomeUnknownError`, never a
  success. **`PBCommitEntry`**: `transaction:willRetry:deadline:`,
  `createDatabase:deadline:`, `confirmationDeadline:` (cluster mode, Task 24; `isConfirmation`)
  (the deadline in monotonic microseconds), `future`, `transaction`,
  `databaseName`, `isCreateDatabase`, `willRetry`, `deadline`, `writtenAtoms`.

## Indexed queries (0.3.0)

> **0.3.0.** Every message of this section is implemented: "Key specs and extractors"
> (`src/protobase/keyspec.st`), `PBMemberKeys` and `PBMisfiledError` (`keygroups.st`,
> `errors.st`), "Indexes" (`indexes.st`), the collection messages of "Collections gain"
> (`collections.st`), "Terms and expressions" (`terms.st`), "Plans and explain" with the indexes'
> access paths and rank access (`plans.st`), `PBPlanner` (`planner.st`), `PBField` and `PBQuery`
> (`query.st`), and `pagerSize:` and "Pagers" (`pager.st`). It is the API of the
> [indexed-queries spec](superpowers/specs/2026-11-18-indexed-queries-design.md) (sections 5.2
> and 5.5); `tests/docs/reference_selectors.sh` checks that every selector it names exists. The
> concepts are in
> [queries.md](queries.md); the tutorial is chapters [17](tutorial/17-indexes.md),
> [18](tutorial/18-queries-and-plans.md) and [19](tutorial/19-ordered-reads-and-pages.md).

| `proto_db` | protoBaseST |
|---|---|
| `KeySpec`, `register_extractor`, `unregister_extractor`, `extractor_version` | `PBKeySpec`, `PBKeySpec registerExtractor:block:version:`, `unregisterExtractor:`, `extractorVersion:` |
| `EqualityIndex(name, key)`, `RangeIndex(name, key)` | `PBEqualityIndex name:keySpec:`, `name:path:`; `PBRangeIndex` the same |
| `add_index`, `remove_index`, `validate` | `addIndex:`, `removeIndex:`, `validate` |
| `Term`, `And`, `Or`, `Not`, `PythonPredicate`, `Expression.compile` | `PBTerm`, `PBAnd`, `PBOr`, `PBNot`, `PBBlockPredicate`, `PBExpression class >> compile:` |
| `F.city == "Oslo"`, `F.age > 70`, `&`, `\|`, `~` | `(PBField path: 'city') eq: 'Oslo'`, `(PBField path: 'age') > 70`, `&`, `\|`, `not` |
| `from_collection(c).where(p).order_by(k).skip(n).take(n)` | `((((PBQuery from: c) where: p) orderBy: k) skip: n) take: n` |
| `select(...)` | `project:`, `collect:` (`select:` is **not** defined on `PBQuery`) |
| `count()`, `first()`, `first_or_none()`, `to_list()`, `explain()`, `plan()`, `pager(n)` | `count`, `first`, `firstOrNil`, `asArray`, `explain`, `plan`, `pagerSize:` |
| `count(p)`, `first(p)`, `first_or_none(p)`, `explain_count()` | `count:`, `first:`, `firstOrNil:`, `explainCount` |
| `F.a.between(a, b, inclusive=(lo, hi))`, `F.a.between_closed(a, b)`, `F.a.range(a, b, bounds)` | `between:and:inclusive:`, `betweenClosed:and:`, `range:to:`, `range:to:bounds:` |
| `plan_query(source, where, order_by, limit, offset)` | `PBPlanner plan:where:orderBy:limit:offset:` |
| `PythonFilter` (an `explain` node) | `BlockFilter` |

### Key specs and extractors

**`PBKeySpec`** (`proto_db`'s `KeySpec`): a frozen `(kind, arg)`, compared by value.

| Message | Meaning |
|---|---|
| `PBKeySpec path: 'address.zip'`, `element`, `extractor: aName` | The three kinds. A path is a non-empty dotted String, not starting with `@`, without blank segments; an extractor name has no whitespace and no leading `@`. Otherwise `PBValidationError`. |
| `PBKeySpec forTermPath: aStringOrNil` | The key spec a term path names: `nil` is the element, `'@name'` an extractor, anything else a path. |
| `PBKeySpec fromData: aTuple`, `asData` | From and to the persisted tuple `('path' 'a.b')`, `('element' nil)`, `('extractor' name)`: `asData` answers a `PBTuple`; `fromData:` takes a `PBTuple`, a `PBFrozenList` or an `Array` of two items, and malformed data is `PBCorruptionError`. |
| `kind`, `arg`, `termPath`, `describe` | `kind` is `'path'`, `'element'` or `'extractor'`; `termPath` is the path, `nil` or `'@name'`; `describe` is the path, `'<element>'` or `'@name'`, as `explain` shows it. |
| `extract: anElement` | The key, or `PBMissing default` when a path step finds no attribute or map key, steps through any other value, or the key is `PBUnknown default` or `PBNoValue default` (so a plan and a scan agree); an explicit `nil` stays `nil`. Steps read a `PBObject`'s own attributes, another atom's persisted fields and a map's keys; names starting with `_` and reserved names are never read from an atom. An extractor's answer passes through `PBCodec canonical:`; an exception its block raises passes through unwrapped. |
| `=`, `hash` | By value: kind and argument. |

**The extractor registry** (process-wide; one `Atom` of an immutable dictionary, changed by
compare-and-swap):

| Message | Meaning |
|---|---|
| `PBKeySpec registerExtractor: aName block: aBlock version: aStringOrNil` | Registers a pure, thread-safe block `[:element | key]`. Registering the same block and version again is a no-op; binding the name to another block or version is `PBValidationError`. |
| `PBKeySpec unregisterExtractor: aName` | `PBValidationError` when not registered. Stored indexes are not rebuilt. |
| `PBKeySpec extractorVersion: aName`, `isExtractorRegistered: aName` | The declared version (`PBValidationError` when not registered); whether it is registered. |

Using an extractor that is not registered is `PBValidationError`: "No key extractor is registered
under 'name'; call PBKeySpec registerExtractor: 'name' block: aBlock version: aStringOrNil in this
process before using an index or term that names it".

An index or term that names an unregistered extractor answers lookups from its stored trees; a
change to its collection that evaluates the extractor (an add, remove or replace event, a
rebuild), a `validate`, or a scan that must extract signals `PBValidationError` naming the
extractor; a blind write, `removeIndex:` and an `addIndex:` of another index pass, as in
`proto_db`. The block must be pure: the purity contract is in
[queries.md](queries.md#extractors-and-their-purity-contract). It runs in the caller, in the
mutator that changes the collection, never in a commit's build (P-C).

**Member keys** (`PBMemberKeys`, class side, `proto_db`'s `keyed.py`): an element of a key group is
filed under its member key, the `PBTuple` `((0, element) | (1, surrogate), exact token)`.

| Message | Meaning |
|---|---|
| `PBMemberKeys memberKeyOf: anElement` | The member key: `(0, element)` for an orderable element, `(1, surrogate)` for an unorderable one, then `PBKeys exactToken:` of the element. |
| `PBMemberKeys surrogate: aValue` | An orderable stand-in: `('l', items)` for a list, `('d', pairs)` for a map (pairs in key order), `('t', items)` for a tuple holding an unorderable value, `('n')` for a NaN, `('v', value)` otherwise. |
| `PBMemberKeys lowestOf: aValue`, `highestOf: aValue` | The order keys enclosing every member key whose equality part is the value's. |
| `PBMemberKeys checkDepth: anElement index: anIndex`, `depthLimits` | The element, or `PBValidationError` when its member key would nest deeper than `PBCodec maxValueDepth` (1022), in `proto_db`'s sentence: "Index 'n' (EqualityIndex on a.b) cannot store this element: ..."; the limits are 1018 containers for an orderable element, 254 nested lists, 169 nested maps. The hooks check every element they store. |
| `PBMemberKeys identityOf: anElement` | `proto_db`'s element_identity: equal for equal elements (atoms by oid, 1 and 1.0 one identity, `true` another, lists and maps item by item, every NaN equal), for comparing multisets. |
| `PBKeyGroups` | The group operations (class side, `keyed.py` `_group_add`, `_group_remove`, `_group_iter`): a group is the `PBTuple` (members, total), members a `PBCountedKeyNode` tree from member key to `(element, count)`. |

### Indexes

**`PBEqualityIndex`**, **`PBRangeIndex`** (both `PBKeyGroupIndex`):

| Message | Meaning |
|---|---|
| `PBEqualityIndex name: aString keySpec: aKeySpec`, `name: aString path: aString` | An empty unsaved index. `name:keySpec:` is the constructor and takes a `PBKeySpec` only: anything else, a String included, is `PBValidationError`. `name:path:` is the convenience for one path, `name: aString keySpec: (PBKeySpec path: aPath)`. `PBRangeIndex` the same. |
| `withAdded: e`, `withRemoved: e`, `withReplaced: old with: new` | A new unsaved index with one occurrence more, fewer, or replaced (removed, then added). Removing an occurrence the index does not hold is `PBValidationError`, also when it holds an equal value with another exact token (1.0 for 1). The receiver never changes. |
| `empty`, `build: aCollection` | An empty index with the same definition; the bulk build over the elements of anything answering `do:` (grouped, sorted, balanced trees as `proto_db`'s build), holding what the fold of `withAdded:` from `empty` holds, key for key and member for member; the receiver's content is never kept. |
| `supports: aTerm`, `estimate: aTerm`, `plan: aTerm` | Whether the index answers the term exactly as a scan would; its `PBEstimate`; its `PBIndexPlan`. An unsupported term is `PBNotSupportedError`. |
| `supportsOrder: aKeySpec`, `orderedPlan: aKeySpec descending: aBoolean` | `PBRangeIndex` only, by its own key spec: every occurrence in key order (`IndexOrderedScan`, the side group of unorderable keys last), descending its exact reverse. Another key spec, or any order on a `PBEqualityIndex`, is `PBNotSupportedError`; a `descending` that is not a Boolean is `PBValidationError`. |
| `explain` | `{ 'index'. 'kind'. 'key'. 'entries'. 'keys'. 'unorderable' }` as a `PBFrozenDict`, in that order; `kind` is `proto_db`'s class name, `'EqualityIndex'` or `'RangeIndex'`; `key` is the key spec's `describe`. |
| `validate: aCollection` | Structural checks and the stored multiset against the elements: `PBCorruptionError` naming the index, or `PBMisfiledError` for an entry its own key does not place (a misfiled format-3 entry, a key tree out of key order). Answers the index. |
| `keySpec` | Unchanged from 0.1.0: the persisted `(kind, arg)` tuple. |
| `keySpecObject` | The key spec as a `PBKeySpec` (`PBKeySpec fromData: self keySpec`); a malformed tuple is `PBValidationError` naming the index, when asked, never at read. |
| `groupCount`, `count`, `countOfKey: aKey`, `membersDo: aBlock` | The number of key groups; the stored occurrences; the occurrences under one orderable key (1, 1.0 and `Decimal` 1 are one key; an unorderable key has no group of its own and is `PBValidationError`); every `[:element :count]`, groups in key order, members in member order, the side group of unorderable keys last. |

| Kind | Operators answered |
|---|---|
| `PBEqualityIndex` | `'=='`, `'in'`, `'!='`, `'?N'`, `'?!N'` |
| `PBRangeIndex` | the same, and `'<'`, `'<='`, `'>'`, `'>='`, `'between[]'`, `'between()'`, `'between(]'`, `'between[)'` |

`PBVectorIndex` answers `near[]` on its own key spec (task V6; [Vector indexes](#vector-indexes)),
and the planner chooses it, through a `PBVectorSearch`, for a query's `near[]` terms (task V7). Its hooks, `validate:` and `explain` work as an index's ([Vector indexes](#vector-indexes), task V3),
and every mutator of a collection holding one runs them (task V5; a format-3 one rebuilt at the
first change).
An index of a kind protoBaseST does not know refuses every hook, through the `PBIndexSet` hooks.

**Collections** gain (on `PBIndexedCollection`):

| Message | Meaning |
|---|---|
| `addIndex: anIndex` | A new version holding the index, built over `elements` now (`anIndex empty build: self`). A name already present is `PBValidationError`. |
| `removeIndex: aName` | A new version without it; an absent name is `PBValidationError`. |
| `validate` | The placement of the content (`PBMisfiledError` for an entry its own key does not place), then every index's `validate:` against `elements`. Answers the receiver. |
| every mutator | Answers content and indexes computed in one step, with the hook order of `proto_db`'s mutator: an add, remove or replace event per element that appears, leaves or changes (a `PBCountedSet` fires only when an element appears or disappears; a slice rebuilds every index); a blind write answers the receiver's index set itself. An index written by format 3 is rebuilt before the first change. |

`PBIndexSet` gains `withIndex:` (a taken name is `PBValidationError`), `without:` (an absent name is
`PBValidationError`), `onAdd:`, `onRemove:`, `onReplace:with:` (the hook on every index, the empty
set answering itself) and `rebuiltStale: aCollection` (every format-3 index rebuilt as `empty
build: aCollection`; the set itself when none is stale), each answering a new set;
`PBMisfiledError` (under `PBCorruptionError`) is new.

### Terms and expressions

`src/protobase/terms.st`, a port of `proto_db`'s `query/terms.py` and `query/expressions.py` (less
the vector parts). Every condition is a frozen value: no message changes it.

| Message | Meaning |
|---|---|
| `PBTerm path: aStringOrNil op: anOperator value: v`, `path: aStringOrNil op: anOperator` | A term; the second form for `'?N'`, `'?!N'`, `'?T'`, `'?!T'`. Operators are `proto_db`'s strings: `'=='` `'!='` `'<'` `'<='` `'>'` `'>='` `'in'` `'between[]'` `'between()'` `'between(]'` `'between[)'` `'?N'` `'?!N'` `'contains'` `'?T'` `'?!T'` (`PBTerm operators`, `unaryOperators`). `'near[]'` takes a `PBNearQuery` ([Near queries](#near-queries)). An operand is made canonical (`PBCodec canonical:`) and must be orderable and not `PBMissing`, `PBUnknown default` or `PBNoValue default`; `'in'` takes an `Array`, `OrderedCollection`, `PBFrozenList`, `PBTuple` or `Set` of operands (a `Set` is sorted by order key, a sequence keeps its order; never a String); a between operator a pair of one type rank. Anything else, an unknown operator or a malformed path included, is `PBValidationError`. |
| `path`, `op`, `value`, `keySpecObject` | The term's parts: `value` is the canonical operand, a `PBTuple` of operands for `'in'` and of `(low, high)` for a between operator, `nil` for a unary one; `keySpecObject` is the `PBKeySpec` its path names (`PBKeySpec forTermPath: path`). A term has no `keySpec`. |
| `matches: anElement` | The scan oracle, `proto_db`'s D28 semantics ([queries.md](queries.md#key-specs-missing-and-nil)): `'=='` and `'in'` by order key (1, 1.0 and `Decimal` 1 are equal, `true` is not 1, `nil` is a value); a `PBMissing` key (an absent attribute, or one holding `PBUnknown default` or `PBNoValue default`) matches only `'?N'`, so `'!='` is not the complement of `'=='`; range operators match keys of the operand's type rank only; unorderable keys match only `'?!N'`, `'!='`, `'contains'`, `'?T'`, `'?!T'`. `'contains'` is a substring of a String or `ByteArray`, an item of a list or tuple, a key of a map, an element of a collection atom by its own membership (`has:`; a `PBList` by element equality). `'?T'` / `'?!T'` test Python's truthiness of a present key. An extractor's exception passes through. |
| `describe`, `asList` | `{ 'path'. 'op'. 'value' }` as a `PBFrozenDict` for `explain`, the value as `proto_db`'s display_value function renders it (`PBTerm displayValue:`: nil, Booleans, Integers, Strings and finite Floats kept; lists and tuples as Arrays; a map as `{ '@dict' -> pairs }`; anything else as Python's `repr` of it, such as `'Decimal(''1.50'')'`); the 0.1 list form (`{ path. op. value }`, `{ path. op. low. high }`, `{ path. 'in'. operands }`, `{ path. op }`). |
| Printing, and refusal texts | A term prints as `PBTerm('a', '==', 1)`, protoBaseST's own form. A refusal text that quotes a term, a near query, an `And`, `Or` or `Not` or a block predicate quotes it as `proto_db`'s repr does, byte for byte: `Term(path='a', op='==', value=1)`, `NearQuery(vector=(1.0, 0.0), k=3, threshold=None, metric=None)`, `And(...)`, `PythonPredicate('block')` (`PBCodec _pyRepr:`, vectors task V7). |
| `=`, `hash` | By path, operator and the order key of the value, as `proto_db`'s `Term`: equal terms match the same elements. |
| `PBExpression`: `evaluate: anElement`, `describe`, `asList`, `termsDo: aBlock`, `&`, `\|`, `not` | Every condition (a term, `PBAnd`, `PBOr`, `PBNot`, `PBBlockPredicate`). `evaluate:` is two-valued: `PBAnd` and `PBOr` short-circuit left to right, `PBNot` negates (so the negation of a comparison is true for an element without the key). `&`, `\|` and `not` take expressions only: anything else, a block included, is `PBValidationError` (ruling CR5). `termsDo:` visits every term depth first, left to right. `describe` is `{ 'and' -> { ... } }`, `{ 'or' -> { ... } }`, `{ 'not' -> ... }`. |
| `PBAnd withAll: anArray`, `PBOr withAll: anArray`, `operands` | Explicit construction: n-ary, nested nodes of the same class flattened, order kept, at least two expressions (`PBValidationError` otherwise). |
| `PBNot of: anExpression`, `operand` | The negation; `PBNot of:` a `PBNot` answers its operand, so `aCondition not not` is the condition itself. |
| `PBExpression class >> compile: anArray` | The 0.1 prefix list syntax, from an `Array`, `OrderedCollection` or `PBFrozenList`: `{ 'city'. '=='. 'Oslo' }`; expressions in sequence are joined by AND; `'&'`, `'\|'` binary, `'!'` unary; nested lists and expressions already built are accepted; an expression compiles to itself. Malformed: `PBValidationError` naming the position, counted from 0 as in `proto_db`. Compiling the `asList` of an expression answers an equal expression. |
| `PBBlockPredicate block: aBlock description: aString`, `block`, `description` | An opaque condition (`proto_db`'s `PythonPredicate`): a block of one argument, whose answer is read as truthiness, and a non-empty description; `describe` is `{ 'block' -> description }`; `asList` is `PBNotSupportedError`. Never answered by an index. |

**`PBField`**, the builder (ruling IQ2):

| Message | Answers |
|---|---|
| `PBField path: aString`, `element`, `extractor: aName` | A field: a dotted path (a non-empty String; a malformed one is `PBValidationError`), the element itself, or a registered extractor. A field is not a condition: `where:` refuses it. Implemented (Task 8, `src/protobase/query.st`). |
| `eq: v`, `ne: v`, `< v`, `<= v`, `> v`, `>= v`, `in: aCollection` | The term of `'=='`, `'!='`, `'<'` ... `'in'`. `=` is **not** overridden: `aField = v` is a Boolean. `in:` refuses a map, a String and a `ByteArray` (`PBValidationError`) and reads any other collection as a sequence. |
| `between: a and: b`, `betweenOpen:and:`, `betweenLeftOpen:and:`, `betweenRightOpen:and:` | `'between[]'`, `'between()'`, `'between(]'`, `'between[)'`. |
| `betweenClosed: a and: b`, `between: a and: b inclusive: { includeLow. includeHigh }` | `'between[]'` (`F.a.between_closed(a, b)`); the between of that bound inclusion (`F.a.between(a, b, inclusive=(lo, hi))`): the pair is an `Array` of two Booleans, anything else `PBValidationError`. |
| `range: a to: b`, `range: a to: b bounds: aString` | The between of the bounds `'[]'` (the default), `'()'`, `'(]'` or `'[)'`, blanks around them ignored (`F.a.range(a, b, bounds)`); other bounds are `PBValidationError`. |
| `isNone`, `notNone`, `isTrue`, `notTrue`, `contains: v` | `'?N'`, `'?!N'`, `'?T'`, `'?!T'`, `'contains'`. |
| `near: aPBNearQuery`, `near: aVector k: anInteger`, `near: aVector threshold: aNumber`, `near: aVector k: anInteger threshold: aNumber`, `near: aVector k: anIntegerOrNil threshold: aNumberOrNil metric: aStringOrNil` | `'near[]'` (`F.v.near(vector, k=, threshold=, metric=)`; vectors task V7): its value the `PBNearQuery` of those fields, validated as `PBNearQuery` validates them (`PBValidationError`); `near:` takes a `PBNearQuery` or a mapping of its fields. Only a vector index answers it ([Near queries](#near-queries)). |

### Queries

**`PBQuery`** (Task 8, `src/protobase/query.st`, a port of `proto_db`'s `query/linq.py`) is
immutable: every message but the ones that run it answers a new query. A cascade
(`q where: p; take: 5`) sends every message to the first receiver and keeps only the last answer.
A query keeps the collection version it was built from: later writes do not change its answer.

| Message | Meaning |
|---|---|
| `PBQuery from: aCollectionOrPlan` | A query over a collection (its indexes are consulted) or a plan; a `PBQuery` is answered as is. Anything else, a protoST collection included, is `PBValidationError`. |
| `where: aConditionOrBlock` | Adds a condition; chained `where:` calls combine with AND. A one-argument block is opaque (a `BlockFilter`) and enters a query only here: `&`, `\|` and `not` take expressions only. Anything else, a Boolean and the 0.1 list syntax included (use `PBExpression compile:`), is `PBValidationError` with the text `where: expects a PBExpression or a one-argument block, got a <class name>` (for `true`: `got a Boolean`). The mixing rule of `linq.py`: a pure condition goes whole to the planner; in a top-level AND the pure conjuncts go to the planner and each block gets its own `BlockFilter` on top; an OR or NOT holding a block is one `BlockFilter` for the whole condition, and is `PBNotSupportedError` when it holds a `near[]` term (`linq.py:344-353`, vectors task V7). |
| `orderBy: aKey`, `orderBy: aKey descending: aBoolean`, `thenBy:`, `thenBy:descending:` | A key is a path String, a `PBField` or a block (a block key always sorts with `Sort`). `orderBy:` replaces the order; a `thenBy:` that does not directly follow `orderBy:` or `thenBy:` is `PBUserError`. |
| `skip: n`, `take: n`, `distinct` | The window (composed like slicing; an Integer >= 0, else `PBValidationError`); first occurrences only. |
| `project: anArrayOfPaths`, `collect: aBlock` | Each row as a `PBFrozenDict` of the paths (an Array of paths or `PBField`s, or a `PBFrozenDict` of output name to path; an absent field is left out), or through a one-argument block. |
| `asArray`, `do: aBlock`, `count`, `first`, `firstOrNil` | Run it. `first` of an empty result is `PBUserError`. |
| `count: aCondition`, `first: aCondition`, `firstOrNil: aCondition` | The same, for the query with `where: aCondition` added (an expression or a one-argument block). |
| `explainCount` | The explain of the plan `count` runs: a `Count` over the query's plan (`explain_count()`). |
| `explain`, `plan` | The plan that runs, explained; the plan itself. |
| `pagerSize: n` | `PBPager on: self pageSize: n` ("Pagers" below). |

`select:` is not defined on `PBQuery`: Smalltalk's `select:` filters, so `proto_db`'s
projection name would read backwards (ruling IQ2).

**`PBPlanner`** (`proto_db`'s `plan_query`, a pure function of its arguments):
`PBPlanner plan: aCollectionOrPlan where: aConditionOrArrayOrNil orderBy: keysOrNil limit: anIntegerOrNil offset: anInteger`
answers a `PBQueryPlan`; `where:` also takes the 0.1 list syntax as an `Array`. Sort keys are
`PBSortKey key: aPathOrFieldOrBlock descending: aBoolean` (plan call IP14). `PBPlanner normalize:`
answers a condition with negations pushed inward and the one exact rewrite (`not isNone` is
`notNone`); a negated `near[]` term is `PBNotSupportedError` (`planner.py:114-116`). Malformed arguments are `PBValidationError` (`proto_db`'s `planner.py:278-343`: the
source, the condition, the sort keys, and a limit or offset that is not an Integer >= 0). The source
is a `PBIndexedCollection` (its indexes are consulted in sorted name order, less an index of an
unknown kind), its `asQueryPlan` (the same), or any other `PBQueryPlan` (no
index; a `Filter` on top). Implemented (Task 7). Since the vectors phase's V7 it has `proto_db`'s
`near[]` rules (`planner.py:194-275`; [queries.md](queries.md#the-planners-rules-for-near)): a
`near[]` term is answered by a `PBVectorSearch` over the cheapest index that supports it, never by
a filter; `near(k)` with other conjuncts is the k nearest among the elements satisfying them (they
are the search's `'where'`, ruling R27); several `near[]` conjuncts are intersected, a disjunction
holding one is always a `PBUnion`, and an order over a condition holding one is a `PBSort`. A
`near[]` term no index supports, and `near(k)` with other conjuncts when no supporting index can
restrict its search, are `PBNotSupportedError` with `proto_db`'s texts.

### Plans and explain

Every node is a `PBQueryPlan`, immutable once built, safe to run on any actor:

| Message | Meaning |
|---|---|
| `execute` | A new `Array` of the rows, each time. |
| `do: aBlock` | The rows one by one, lazily (stop early with a non-local return). |
| `explain` | A `PBFrozenDict`: `'plan'` (the node name), the node's fields, `'estimate'` (`'rows'`, `'cost'`), `'children'`. |
| `estimate` | A `PBEstimate` (`rows`, `cost`: finite, non-negative Floats). |
| `windowFrom: start to: stop` | Rows `start` to `stop - 1` of `execute` (`stop` nil: to the end) as a new `Array`, zero-based and half-open. Sought by rank when the plan offers it, otherwise read through `do:` and stopped after the window. Bounds that are not non-negative Integers are `PBValidationError`. |
| `byRank`, `exactRows` | Whether the plan offers rank access; the exact row count when it is known without producing the rows, else `nil`. |

The nodes are built by their own constructors (`PBQueryPlan new` is `PBUserError`); a malformed
argument is `PBValidationError`:

| Constructor | Meaning |
|---|---|
| `PBCollectionScan on: aCollection`, `aCollection asQueryPlan` | Every element, in the collection's order. `PBCollectionScan on:` records nothing when it is made, as rc6's (P4-83): its `do:`, `exactRows` and `explain` record `#whole` on a linked collection, and its window records what it reads (a `PBDictionary` the range of keys it gives, a `PBList` `#whole`); `asQueryPlan` records `#whole`. A `PBList` and a `PBDictionary` window by position (rank access); the hash collections do not. |
| `anIndex plan: aTerm`, `anIndex orderedPlan: aKeySpec descending: aBoolean` | A `PBIndexPlan`; `PBIndexPlan index:term:part:` builds one from a `PBIndexPart` (`kind:producer:`, `kind:producer:estimate:details:`), which a plan without a term needs an estimate for. A weighted index's plans have rank access. |
| `PBFilter source: aPlan terms: anArray` | The rows for which the conjunction of the expressions holds (`PBExpression compile:`; the 0.1 list syntax works). One term over an index's ordered scan that the index answers windows by rank. |
| `PBBlockFilter source: aPlan predicate: aPBBlockPredicate` | The rows the block accepts. |
| `PBUnion withAll: plans`, `PBIntersect withAll: plans` | Two or more sources; each element identity with its largest, or smallest, multiplicity. Identity is `proto_db`'s element key: 1, 1.0 and `Decimal` 1 are three elements. |
| `PBProject source: aPlan fields: paths`, `source:fields:description:` | Each row as a `PBFrozenDict` of the paths (an Array: each path its own output name) or of a `PBFrozenDict` mapping output name to path, an absent value leaving its field out; or a block's answer. |
| `PBSort source: aPlan keys: { PBSortKey key: k descending: aBoolean }` | Stable and total (orderable keys by order key, unorderable keys after them). A key is a path, a `PBKeySpec` or a block of one argument (`key:descending:description:` names a block in `explain`; `'block'` otherwise). A sort by the index's own key over its plan windows by rank. |
| `PBLimit source: aPlan limit: anIntegerOrNil offset: anInteger` | The window; by rank over a source that offers it. |
| `PBCountPlan source: aPlan` | One row, the number of source rows (read by rank when the source knows it exactly). The class is not `PBCount`, the cluster coordinator's counter effect. |
| `PBDistinct source: aPlan` | The first occurrence of each element identity. |

`PBEstimate rows: r cost: c` (each an Integer or a Float, finite and not negative, kept as a
Float) and `PBCost log2: n` (the descent term, `n asFloat log: 2`) are the cost model's two
messages; `PBFilter selectivityOf: anExpression` is the filter's fraction.

| Node (`explain`) | Class | Fields |
|---|---|---|
| `CollectionScan` | `PBCollectionScan` | `'collection'` (`proto_db`'s class name: `'Dictionary'`, `'List'`, `'HashDictionary'`, `'Set'`, `'CountedSet'`, `'RepeatedKeysDictionary'`, never the protoST class name), `'rows'`, `'indexes'` |
| `IndexLookup`, `IndexRange`, `IndexComplement`, `IndexOrderedScan` | `PBIndexPlan` | `'index'`, `'term'` (`nil` for an ordered scan), `'descending'` (ordered scan) |
| `Filter` | `PBFilter` | `'predicate'` |
| `BlockFilter` | `PBBlockFilter` | `'description'` |
| `Union`, `Intersect` | `PBUnion`, `PBIntersect` | none |
| `Project` | `PBProject` | `'fields'` or `'function'` |
| `Sort` | `PBSort` | `'keys'` (each `{ 'key'. 'descending' }`) |
| `Limit` | `PBLimit` | `'limit'`, `'offset'`, `'by_rank'` (only when true) |
| `Count` | `PBCountPlan` | `'by_rank'` (only when true) |
| `Distinct` | `PBDistinct` | none |

Explain differs from `proto_db`'s in three documented ways ([deviations](deviations.md)): its lists
are `PBFrozenList`s; a block is described by its description, `'block'` by default, never a Python
qualified name; an index's term is described by `PBTerm describe`, so an atom operand prints as
protoBaseST describes it.

The meaning of every node, field and estimate, with three worked plans, is
[queries.md, Reading a plan](queries.md#reading-a-plan).

#### PBVectorSearch (0.4.0)

**`PBVectorSearch`** (`src/protobase/plans.st`, task V6, done), `proto_db`'s `VectorSearch`, joins
the nodes above. It works with any index whose `supports:` accepts the term. The planner builds it
for a query's `near[]` terms (task V7, done); a program may also build it itself, as below.

| Message | Meaning |
|---|---|
| `PBVectorSearch index: aVectorIndex term: aNearTerm where: anExpressionOrNil` | The k nearest (or those within the threshold) answering the term, among the elements satisfying the condition when it is given (the k nearest among those, not a filtered kNN: ruling R27); `proto_db`'s checks and texts, in its order: a term that is not `near[]` is `PBValidationError`, one the index does not support `PBNotSupportedError`; the condition (an expression or the 0.1 list syntax) may not hold a `near[]` term (`PBValidationError`) and needs an index that `supportsFiltered:` the term (`PBNotSupportedError`). It runs `plan:`, or `filteredPlan:where:` with a condition. |
| `index`, `term`, `where`, `inner` | The index, the term, the compiled condition (or nil), the index plan. |
| `do:`, `execute`, `estimate` | Those of its index plan: rows nearest first, ties by member key. |
| `explain` | `'plan'` → `'VectorSearch'`, `'index'` (the index's `explain`), `'term'`, `'where'` when given (a block is `{ 'block' -> description }`, DV5), `'estimate'`, `'children'` (the index plan). |

### Pagers

**`PBPager`** (`src/protobase/pager.st`, a port of `proto_db`'s `query/pager.py`, `Pager`) serves
pages of one plan on one snapshot, in this process: portable tokens and the query result cache are
deferred (spec 3.2). Every page comes from the versions the plan was built on, so a pager never
shows a row twice and never skips one, whatever is committed or written meanwhile. The concepts,
and what a page costs, are in [queries.md](queries.md#ordered-reads-windows-and-pages) and
[chapter 19](tutorial/19-ordered-reads-and-pages.md).

| Message | Meaning |
|---|---|
| `PBPager on: aSource pageSize: n` | A pager of `n` rows per page. aSource is a `PBQuery` (its plan), a `PBQueryPlan`, or a `PBIndexedCollection` (its scan), as `proto_db`'s `cache.as_plan`; `n` an Integer ≥ 1. Anything else is `PBValidationError` (the page size is checked first). |
| `aQuery pagerSize: n` | `PBPager on: aQuery pageSize: n` (`Queryable.pager`). |
| `page: k` | Page k, **zero-based** as `proto_db`'s, as a new `Array`; a new empty `Array` past the last page. k is an Integer ≥ 0, else `PBValidationError`. By rank when the plan offers it; otherwise the plan runs once, when a page, `rows` or `pages` first needs it, and its result is kept and sliced. |
| `rows`, `pages` | The exact number of rows; of pages, `ceiling(rows / n)` (0 for an empty result). |
| `byRank` | True when pages are sought by rank, O(log n + page size): the plan knows its exact row count and offers rank access (`exactRows`, `byRank` of "Plans and explain"). |
| `explain` | A `PBFrozenDict`: `'pager'` → `{ 'page_size'. 'by_rank' }` and `'plan'` → the plan's `explain`. No `'portable'` key (tokens are deferred). |
| `plan`, `pageSize` | The plan paged; the rows per page. |
| `printOn:` | `PBPager(page size 50, by rank)` or `PBPager(page size 50, materialised)`. |

## Vector search (0.4.0)

> The API of [Addendum V](superpowers/specs/2026-11-19-vectors-addendum.md) (sections 2.1 to 2.9),
> written before the code and built by the vectors tasks V1 to V7 (the kernel, near queries, the
> index and its backends, collections written, vector search, the planner's `near[]`
> rules and `PBField near:`); every selector below exists, and the figures are those of
> [deviations.md](deviations.md#vectors). A collection holding a `PBVectorIndex` is written
> like any other (V5, ruling IQ5a). The concepts are in
> [queries.md, Vector search](queries.md#vector-search); the tutorial is
> [chapter 20](tutorial/20-vector-search.md).

| `proto_db` | protoBaseST |
|---|---|
| `VectorIndex(name, key, dim, metric, backend, **params)` | `PBVectorIndex name:keySpec:dim:metric:backend:params:` and its conveniences (hnsw search refused) |
| `NearQuery(vector, k, threshold, metric)` | `PBNearQuery vector:k:threshold:metric:` |
| `VectorSearch(index, term, where)` | `PBVectorSearch index:term:where:` |
| `F.vec.near(v, k=5)`, `near(v, threshold=t)`, `near(v, k=k, threshold=t, metric=m)` | `(PBField path: 'vec') near: v k: 5`, `near:threshold:`, `near:k:threshold:metric:` |
| `near_oracle(elements, key_spec, query, metric, predicate)` | `PBVectorIndex nearOracle:keySpec:query:metric:predicate:` |

### Vector indexes

**`PBVectorIndex`** (`src/protobase/indexes.st`; its backends in `src/protobase/vectors.st`), a port
of `proto_db`'s `indexing/vector.py`:

| Message | Meaning |
|---|---|
| `PBVectorIndex name: aString keySpec: aKeySpec dim: anInteger metric: aString backend: aString params: aDictionaryOrNil` | An empty unsaved index (task V3, done). `dim` an Integer of at least 1 (a Boolean is refused); `metric` one of `'cosine'`, `'l2'`, `'ip'`; `backend` one of `'exact'`, `'ivf_flat'`, `'hnsw'`; `params` nil (the defaults) or a `Dictionary` or `PBFrozenDict` of name (a String) to value, validated and completed as `proto_db`'s `vector_backends.normalize_params` does and stored as a `PBTuple` of `(name, value)` pairs sorted by name in code-point order (`'M'` before `'ef_construction'`). The parameters: `'exact'` takes `'numpy'` (a Boolean, default true, written and without effect: DV2); `'ivf_flat'` takes `'nlist'` (default 16), `'nprobe'` (1 to `'nlist'`, default 4 or `'nlist'` when smaller), `'seed'` (an Integer of at least 0, default 0), `'train_iters'` (default 10), `'retrain_growth'` (a finite number above 1, default 4.0, stored as a Float; an Integer beyond the Float range is CPython's text, DV7 e); `'hnsw'` takes `'M'` (at least 2, default 16), `'seed'`, `'ef_construction'` (default 200), `'ef_search'` (default 64). Checked in `proto_db`'s order (the name and key spec, `dim`, `metric`, `backend`, the parameter names, then the backend's parameters in the order its dict literal evaluates them), so the first fault reported is the same; each fault is `PBValidationError` with `proto_db`'s text. The inherited `name:keySpec:` is `PBValidationError` (a vector index needs `dim`). |
| `name:keySpec:dim:`, `name:keySpec:dim:metric:`, `name:path:dim:metric:` | Conveniences: cosine and exact by default; `name:path:dim:metric:` for a single path. |
| `dim`, `metric`, `backend`, `params`, `paramAt: aName`, `centroids`, `trainedSize`, `memberCount`, `invalidCount` | The definition; one parameter (nil when the backend has none of that name); the IVF centroids (a `PBTuple` of `PBTuple`s of Floats) and the member count they were trained at; the distinct members of the store; the occurrences kept aside as invalid. Also `store` (the store tree), `invalid` (the invalid group, the `PBTuple` (members, total)), `storeEntries` and `totalCount`. |
| `withAdded: e`, `withRemoved: e`, `withReplaced: old with: new`, `empty`, `build: aCollection` | As for every index (task V3, done for exact and hnsw; task V4, done for the IVF lists and training): a new unsaved version, node for node `proto_db`'s (`tests/interop/vector_index_identical.sh`). An element whose key is not a vector of `dim` finite numbers (a `PBTuple` or `PBFrozenList` of Integers, Floats or `Decimal`s, not Booleans, with a finite norm) goes to the invalid group; a valid one is one more occurrence of its member (its exact member key) in the store, under its list number (0 for exact and hnsw; for `'ivf_flat'` the number of its nearest centroid, from 0, or -1 while the index is untrained). Adding a member can train or retrain an IVF index: it trains when it first holds `'nlist'` members and retrains when its members reach `'retrain_growth'` times the size it was trained at (Python's comparison of an int with a Float product: with 2.2 and 25, 55 members do not retrain and 56 do), refiling every member; a removal, a second occurrence of a member or an invalid element never trains. Training is `proto_db`'s pure-Python k-means (the vectors sorted by their bytes, the initial centroids `random.Random(seed).sample`, the squares by the C library's pow), so the centroids are byte for byte those of `proto_db` without numpy on the same host (DV3); `build:` trains once on all its vectors, or not below `'nlist'` of them. Removing an element the index does not hold, or an equal element with another exact token, is `PBValidationError`. An element whose member key would nest deeper than the format allows is `PBValidationError` with `proto_db`'s text; the store key wraps a valid member in 2 more containers. A signalling-NaN `Decimal` component is `PBValidationError` with CPython's text (`proto_db` raises Python's `ValueError` there; DV7 b). Node classes are `proto_db`'s: a build makes `PBKeyNode` trees; the invalid group grows `PBCountedKeyNode`s only from empty. |
| `validate: aCollection` | `proto_db`'s checks (tasks V3 and V4, done), in its order: the training state, the trees, every member under its own key and list with its own vector, positive counts, the invalid group, the totals, and the stored multiset against the elements; `PBCorruptionError` with `proto_db`'s texts. On an index written by format 3 the member keys' tokens are not compared. A total compares as Python's `==` does (`true` is 1, `6.0` is 6), and every value a text quotes is rendered as Python's `repr`. An `'ivf_flat'` index's centroids are checked (`'nlist'` of them or none, a trained size that agrees, each a canonical vector) and every member's list is recomputed from them. Answers the index. |
| `explain` | A `PBFrozenDict`: `'index'`, `'kind'` (`'VectorIndex'`), `'key'`, then `'dim'`, `'metric'`, `'backend'`, `'params'` (a `PBFrozenDict`), `'entries'` (occurrences), `'vectors'` (those with a valid vector), `'members'` (distinct ones), `'invalid'` (task V3, done), and for an IVF index `'lists'` (trained centroids, 0 untrained) and `'trained_size'` (tasks V3 and V4, done). |
| `supports: aTerm`, `supportsFiltered: aTerm` | Whether the index answers a `near[]` term (task V6, done): on its own key spec, with no metric or its own, and a vector of its `dim`. `supportsFiltered:` is the same for a vector index; `PBIndex` answers false. A non-term is `PBValidationError`. |
| `estimate: aTerm`, `plan: aTerm`, `filteredPlan: aTerm where: anExpression` | The model estimate ([queries.md](queries.md#the-cost-model-for-vectors)), in Python's arithmetic, bit for bit `proto_db`'s; a `PBIndexPlan` of kind `'VectorExact'`, `'VectorIvfFlat'` or `'VectorHnsw'`, its details `'backend'`, `'metric'` and, when filtered, `'where'` (task V6, done). The rows are the members nearest first, ties by the member key, each occurrence once; the search runs when the plan does, on this version (no cache, DV4), and every score is `PBVectorMath`'s. An exact search scores every member the condition accepts (no numpy screening, DV2); an `'ivf_flat'` search probes the `'nprobe'` best non-empty lists (and list -1, while untrained), doubling the probe while fewer than k members match, and with `'nprobe'` = `'nlist'` answers exactly. An unsupported term is `PBNotSupportedError` (`proto_db`'s text); a condition holding a `near[]` term is `PBValidationError`. `PBIndex >> filteredPlan:where:` is `PBNotSupportedError` (`base.py`'s text). |
| `PBVectorIndex nearOracle: elements keySpec: aKeySpec query: aPBNearQuery metric: aString predicate: aBlockOrExpressionOrNil` | The brute-force definition of the answer, `proto_db`'s `vector.near_oracle` (task V6, done): elements whose key is not a vector of the query's dimension are ignored, the rest grouped into members by exact member key and ranked as the index ranks them; the predicate is nil, an expression, the 0.1 list syntax or a block (its answer taken as Python's truth). `proto_db`'s texts for a query that is not a `PBNearQuery`, an unknown metric and a key spec that is not a `PBKeySpec`. Used by the tests and the contract. |

An execution of a `'VectorHnsw'` plan is `PBNotSupportedError` naming the index (ruling VQ1, DV1;
the text rewritten for protoST, DV8): the hnsw graph needs hnswlib, a native library protoST
cannot load. Its maintenance, `validate:`, `explain`, `estimate:` and planning work; the refusal
comes at the first execution, never at planning, as `proto_db`'s without hnswlib.

The backends are `PBVectorExact`, `PBVectorIvfFlat` and `PBVectorHnsw` (`src/protobase/vectors.st`),
stateless classes as `proto_db`'s are: `PBVectorBackend named: aString` (`proto_db`'s backend_for), and on each
`backendName`, `kindName`, `defaults`, `check: aDictionary` (the completed parameters, as
Associations in `proto_db`'s order), `listFor: anIndex vector: aVector`, `needsTraining: anIndex`,
`train: anIndex vectors: aVectors` and `explainOf: anIndex`; `PBVectorIvfFlat` adds
`probeOrder: anIndex query: aVector` (`proto_db`'s `_probe_order`: -1, then every list by
descending centroid score, ties by number; task V4) and `untrained` (-1); and, since task V6,
`search: anIndex query: aVector k: k threshold: t eligible: aBlockOrNil` (the `{ element. count }`
pairs, nearest first) and `estimate: anIndex k: k threshold: t filtered: aBoolean`; and, since phase 4
Task 14, `reappliesFromKeys` (`proto_db`'s reapplies_from_keys: `true` for `PBVectorExact` and `PBVectorHnsw`,
whose index a commit reapplies from the vectors its preparation computed, `false` for `PBVectorIvfFlat`, whose
index takes the whole collection, R30, P4-80). They serve the index; an application names a backend by its
String. `PBVectorIndex` adds the keyed hooks `withAdded: anElement key: aVectorOrNil checkUnique: aBoolean`,
`withRemoved: anElement key: aVectorOrNil` and `withReplaced: anOld key: v1 with: aNew key: v2 checkUnique:
aBoolean` (`proto_db`'s `with_added_key` and peers; `nil` files the element as invalid), and `preparedKeyOf:
anElement` (the canonical vector or `nil`, `key_of`; for every other `PBIndex` the extracted key).

### Near queries

**`PBNearQuery`** (`src/protobase/vectors.st`, task V2), `proto_db`'s `NearQuery`, a frozen value:

| Message | Meaning |
|---|---|
| `PBNearQuery vector: aSequence k: anIntegerOrNil threshold: aNumberOrNil metric: aStringOrNil`, `vector:k:`, `vector:threshold:`, `vector:k:threshold:` | A query: a non-empty sequence of finite numbers (Integers, Floats, `Decimal`s; not Booleans), stored as a `PBTuple` of Floats converted as Python's `float()` converts them; `k` an Integer of at least 1; a finite threshold; a metric or nil; at least one of `k` and the threshold. Anything else is `PBValidationError` with `proto_db`'s text, and with CPython's text where `proto_db` raises a Python error (an Integer beyond the Float range, a signalling-NaN `Decimal`; DV7; a metric Python cannot hash, such as an `Array`, gets `proto_db`'s metric text). |
| `vector`, `k`, `threshold`, `metric` | Its fields. |
| `=`, `hash` | By value, with Python's float equality (`0.0 = -0.0`, and the two hash alike). |
| `describe` | `{ 'vector'. 'k'. 'threshold'. 'metric' }` as a `PBFrozenDict`. |

A term `PBTerm path: 'vec' op: 'near[]' value: aPBNearQuery` (a `Dictionary` or `PBFrozenDict` with
only those four keys is converted) is equal to another by its `PBNearQuery`; its `matches:`, and
the `evaluate:` of any expression holding it, are `PBNotSupportedError`. `PBExpression compile:`
reads both of `proto_db`'s list forms, `{ path. 'near[]'. vector. threshold }` (a cosine threshold
query) and `{ path. 'near[]'. aNearQueryOrMapping }`, and `asList` writes them back. A `PBFilter`
over a `near[]` term is `PBValidationError`.

**`PBField`** gains (task V7, done): `near: aPBNearQuery`, `near: aVector k: anInteger`,
`near:threshold:`, `near:k:threshold:` and `near:k:threshold:metric:` (nil allowed for k, threshold
and metric), each answering the `near[]` term ([Terms and expressions](#terms-and-expressions)). In a `PBQuery`,
with exactly one bare `near[]` term with k among the conditions of the leading run of `where:` and
`orderBy:` steps, a block given to those `where:` steps joins the search's `'where'`
(`proto_db`'s mixing rule, R27): the k nearest among the elements it accepts, not the k nearest then
filtered. A `where:` after `skip:`, `take:` or any other step filters that step's rows, as without
`near[]`. A query whose `near[]` term no index supports is `PBNotSupportedError` when it runs.

The plan node, `PBVectorSearch`, is listed with the other nodes, under
[Plans and explain](#pbvectorsearch-040).

### Internal: the vector kernel

`PBVectorMath` and `PBPythonRandom` (`src/protobase/vectors.st`, task V1) are **not public API**:
they exist to compute exactly what CPython computes, and nothing outside the vector port should
depend on them. `PBVectorMath` (class side) holds `floatOf:` (Python's `float()` of an Integer,
Float or `Decimal`), `canonicalVector:dim:`, `fsum:` (CPython's `math.fsum`), `sumNonNegative:`,
`score:query:vector:`, `scorerFor:query:` (a block scoring many vectors against one query: the
metric dispatch, the query's copy and, for cosine, its norm done once; bit for bit
`score:query:vector:`, to which any failure falls back), `scoreFloor:threshold:`,
`rank:query:metric:k:threshold:`, `normalized:`,
`trainingOrderOf:` and `kmeans:nlist:iterations:seed:`. `PBPythonRandom` (class side) holds
`sampleRange:count:seed:` (`random.Random(seed).sample(range(n), k)`) and `bits:count:seed:` (a
test entry point: the first values of `random.getrandbits`). `canonicalVector:dim:` answers a `PBTuple`
of Floats or nil; `normalized:` and `kmeans:nlist:iterations:seed:` answer Arrays of Floats (k-means: an
Array of centroids); `rank:query:metric:k:threshold:` takes entries `{memberKey. element. count. vector}` (a fifth
item, the member key's order key, when the caller holds it: a store node caches it) and answers
`{element. count}` pairs. Where CPython raises an error of its own (the overflow and the
infinities of opposite signs of Python's math.fsum, Python's float of a signalling-NaN `Decimal`, a
sample larger than its population), they
signal `PBValidationError` with CPython's text (DV7). Every result is pinned bit for bit by
`tests/unit/vec_math.st`, `tests/unit/vec_random.st` and the `proto_db` vectors of
`tests/conformance/vector_math.st`. The sums run in protoST's `Float` fsum primitives (Float fsum:,
fsumOfProducts:with: and fsumOfSquaredDifferences:with:, protoST 0.15.0), always present on the protoST 0.20.0 floor; `usesPrimitives` answers whether the kernel calls them, true unless a test
forced the Smalltalk kernel with `_forceSmalltalkKernel:` (tests only), so that every vendored case
runs on both paths. The Smalltalk kernel is the primitives' oracle, and answers where a primitive
cannot (an Integer term, sequences of unequal sizes). `normalized:`, which k-means uses for cosine
(the vectors before training and the centroids after), takes its norm from the primitive and stays
bit for bit the Smalltalk kernel's. In k-means each distance is the sum of `(a - b) raisedTo: 2`
terms (libm pow) by `sumNonNegative:`, computed in one call of protoST's
Float fsumOfPowSquaredDifferences:with: primitive (0.16.0; the same pow and the same sum, bit for
bit, the Smalltalk loop when the kernel is forced); the centroid
sums are plain `+` in data order. `rank:query:metric:k:threshold:`, the IVF probe loop,
`PBVectorIvfFlat listFor:vector:` and `probeOrder:query:` score through one `scorerFor:query:`
per call, so the query is copied to an Array once per call, not once per scored vector.

## The semantic layer (phase 3 of the rc6 parity programme)

### PBSemanticJson

The one writer of the semantic layer's answers (plan phase 3, Task 2b): every harness and step 6 write through
it. Its forms are those of `proto_db` v2.0.0rc6's agent interface (`proto_db/agent/operations.py`, `operations.to_json` and
`operations._flat`) as the rc6 handoff lists them (`docs/kit/semantic/protoBaseST-handoff.md:52-60`), and those of the
recorder `tests/interop/py_rc6_semantic_record.py`.

- `PBSemanticJson toJson: aValue` answers JSON-ready data (`Dictionary` with `String` keys, `Array`, `String`,
  `Integer`, `Float`, `true`, `false`, `nil`) at any depth (an explicit stack, never recursion).
- `PBSemanticJson writeJson: data on: aStream` writes such data as compact JSON text; a `Float` is written as
  Python's `repr`, so `1.0` stays `1.0` and `1` stays `1`. Anything that is not JSON-ready data (a `Decimal`
  not converted, a key that is not a `String`, a non-finite `Float`) is `PBValidationError`.

| Value | Form |
|---|---|
| `nil`, a Boolean, an `Integer`, a `String` | itself |
| a `Float` | itself; a NaN or an infinity is `PBValidationError` |
| a `Decimal` | its text, exponent kept: `'2.00'` (never `'2'`), `'1E+3'`; a NaN or an infinity is `PBValidationError` |
| a `CalendarDate`, `TimeOfDay`, `DateTime` | ISO 8601 text (Python's `datetime.isoformat()`): `'2026-01-02'`, `'13:05:09.000250+02:00'`, `'2026-06-30T23:59:01'`; a datetime in an IANA zone is `PBNotSupportedError` (design 4.3) |
| a `ByteArray` | `{'bytes': base64}` |
| a `PBMutableObject` | `{'cell': name}` |
| `PBUnknown default`, `PBNoValue default` | `{'unknown': true}`, `{'no_value': true}` |
| a `PBList`, a `PBSet` | `{'collection': 'list' \| 'set', 'count': n}` |
| a record (`PBObject`, `PBOpaqueAtom`) | `{'record': stored type name}` |
| a version-bound role: a map of exactly `entity` (a `PBMutableObject`) and `version` (an atom) | `{'entity': {'cell': name}, 'version': {'record': type name}}` |
| an entity version | `{'entity': {'cell': name} or nil, 'type_name': its record's stored type, 'values': {each attribute of its record: its form}}`, plus `'bound': true` when it is the version a role binds |
| a map (`PBFrozenDict`, `Dictionary`) | an object; a key as `operations._key` writes it: a `String` itself, `nil`, a Boolean, a number, a `Decimal`, a `UUID` or a `TimeSpan` as Python's `str()`, a cell its name, any other key its form, or the `json.dumps(form, ensure_ascii=False, sort_keys=True)` text of it |
| an `Array`, `OrderedCollection`, `PBFrozenList`, `PBTuple` | an array of the forms |

Anything else (a `UUID` or a `TimeSpan` as a value, `PBMissing default`, a `Symbol`, a Smalltalk `Set`, an atom
that is no record, `PBList` or `PBSet`) is `PBValidationError` `'<class> has no JSON form'`, as `operations.to_json` refuses
it.

An entity version is read through the interface `PBEntityVersion` answers (Entity versions, below). `toJson:` takes a value `v` as an entity version when `v isPBEntityVersion` answers true; it then
reads `v entity` (a `PBMutableObject`, or nil for a relationship atom), `v record` (the record the version reads,
after the migrations that apply) and `v isBound` (whether it is the version a role binds). `tests/unit/semantic_json.st`
checks the form with a test class that answers this interface. The members of a many end (`PBMembers`, below:
`isPBMembers` true) have the form `{"members": [the form of each member, in traversal order], "ordered": a Boolean}`,
the form `tests/interop/py_rc6_entity_reads.py` records for rc6's `Members`.

The harnesses compare these forms with `tests/interop/compare_semantic.py --strict` (no other mode; its
docstring states the rules: `1` is not `1.0`, arrays keep their order, no key is dropped, the `"explain"` and `"terms"`
keys of a query answer by presence only, refusal classes one to one through the class comments of
`src/protobase/errors.st`, refusal texts exactly or through the narrow rows of `tests/interop/rc6_refusal_texts.tsv`
once it exists; decision P3-5), and `tests/interop/rc6_semantic_replay.sh` replays the recorded calls of the rc6
corpus. Its default, `--full`, replays every call kind over every space and checks the counts: the corpus's spaces,
kinds and records per space and kind are `counts.json`'s, and each selected space and kind's records are all
replayed but those of the two pinned hold-out lists of `docs/not-done.md` (gate Q4's, empty since its answer
gave the modules `library_model` and `erp_priced` Smalltalk test fixtures in `tests/fixtures/modules/`, decision
P3-30; and the calls over uncommitted writes that no probe names, decision P3-31, empty since phase 5, Task 17),
which no other bucket joins (decision P3-26). The calls of the corpus's group `pending` (the cases of
`tests/fixtures/pending_cases.json`, each a call that rc6's session made over a transaction after staging writes,
labelled `probe`) are replayed over a protoBaseST transaction that staged the same writes, not at a ref
(`tests/unit/_pendingreplay.st` runs the case and asks the same call at the same step; decision P5-44), and
`tests/interop/rc6_pending_replay.sh --mode standalone|group|cluster` replays them in the three modes. `--kind`, `--space` and `--keys` make a partial replay for a
task's own kinds; `--part i/n` takes part i of either. The runner runs the full replay as five parts
(`rc6_semantic_replay_part1.sh` to `part5.sh`, a partition of the spaces by construction, decision P3-18). Its
`RC6_CORPUS` variable, a developer shortcut the runner never sets, replays an earlier recording only when its
`semantic_counts.json` is the pinned `counts.json` and no corpus recorder or builder is newer than it.

### The catalog model and the composition: PBCatalogModel, PBComposition

`src/protobase/catalogmodel.st` and `src/protobase/compose.st` (phase 3, Task 8): `proto_db` v2.0.0rc6's neutral
catalog model (`catalog/model.py`) and its composition (`semantic/compose.py`). A model is a map with
`'module_set'` (an Array of module names), `'modules'` (name to Module item), `'entities'` (type name to composed
entity) and, when present, `'code_entities'`, `'enumerations'`, `'code_enumerations'` and `'ext'`; items are the
maps and Arrays `PBCatalogItems` reads. Refusals carry rc6's texts.

Every map the composition and the catalog items build is a `PBItemMap` (`src/protobase/itemmap.st`): a Dictionary
that keeps the order its keys were first put in (`at:put:` of a new key appends it, of a present key keeps its
place; `removeKey:` drops it; every enumerating selector follows the order, including those protoST's native
iteration primitives would answer in hash order (`asArray`, `inject:into:`, `detect:`, `anySatisfy:`, `valuesDo:`,
...: the class comment lists them, and `tests/unit/item_map.st` checks each); `=` compares contents only). They are
written in rc6's order, field by field, so a composed item, the model and `describe:`'s answer hold rc6's key order,
the fold of a redefinition takes its fields in the order it states them, and `check:` names the first failure rc6
names (decision P3-12). The declarations build their catalog items as `PBItemMap`s in the order of rc6's
`element()` and `_fields()`: a descriptor's `element` writes `name`, its fields, then its semantic fields;
`PBInvariant element:`, `PBIntent element`, `PBEnum item` and `PBValidity item` likewise.
`PBItemMap keysOf: aMap` answers a map's keys in its order: a `PBItemMap`'s, a `PBValueItemMap`'s or a
`PBFrozenDict`'s insertion order, a plain Dictionary's (which has none) code-point order.

The verified catalog model is a value (values phases 1 to 3, Task 13c, decision V-30; protoST 0.20.0). Once the
loading rule has verified it, `PBCatalogModel class >> valueOf: aModel` freezes it at every depth: each map a
`PBValueItemMap` (`itemmap.st`), each list a `ValueSequence`, each `PBEndIndex` part's sequences `ValueSequence`s.
Every selector that answers the model or a part of it answers that value, shared by every session over the key:
`PBSemanticStore class >> verifiedModelOf:`, `freshVerifiedModelOf:` and `memoIn:key:verify:`, a transaction's
pending model, the model in `PBSpaceRegistries >> verifiedEntries`, `PBSchema >> model`, `entities`,
`element:name:`, `lookup:name:`, `intent:name:`, `endIndexOf:end:` and `keyedEndsOf:attribute:role:`,
`PBEntityWriter >> model`. What a caller may do with what they answer:

- Read it as before: `at:`, `at:ifAbsent:`, `includesKey:`, `keys`, `values`, `keysAndValuesDo:`, `do:`,
  `detect:`, `inject:into:` and the other readers of a `PBItemMap`, in the same key order (the order the
  verification composed it in), and `size`, `first`, `at:`, `do:`, `collect:`, `includes:` on a list.
- Not write into it: `at:put:`, `removeKey:`, `add:`, `at:ifAbsentPut:` and the other writers of a map signal
  `ModificationForbidden` ("a PBValueItemMap is a value: at:put: cannot change it; send copy for a PBItemMap of
  its pairs"), and so do a `ValueSequence`'s `at:put:` and `add:` (protoST's text). Nothing is changed, so every
  later session reads the model a fresh verification reads.
- Ask for a copy to change: `copy` (also `asDictionary`, `collect:`, `select:`) answers a new `PBItemMap` of the
  pairs, a map the caller owns; its nested maps and lists are still the shared values (`PBCatalogItems copy:`
  copies at every depth, into `PBItemMap`s and Arrays). `asArray` of a `ValueSequence` answers a new Array.
- Compare with care: a `PBValueItemMap` is `=` only to another `PBValueItemMap` of the same pairs (never to a
  Dictionary or a `PBItemMap`), and a `ValueSequence` never `=` an Array (protoST 0.20.0); neither is a
  Dictionary or an Array for a kind test (isKindOf:). `PBStatements sameValue:with:` and the catalog's predicates
  (`PBCatalogModel pyTypeName:`, `PBCatalogItems plain:`, `PBSemanticJson`) read them as the dict and the list
  they stand for.

An expression's `'ast'`, and any field of kind `value`, is its stored form: the canonical value its wire form
decodes to (a `PBFrozenList`, `PBTuple` or `PBFrozenDict`, which have no writer), in a stored catalog and in a
transaction's pending model alike (Task 13c fix round 1: a pending model's trees were the Arrays the declarations
built, and a caller's write into one changed what the transaction enforced and committed). The schema's own parts
are values too: each `PBEndIndex` and element map is a value class, and the subtypes, aggregates, single ends,
invariants, operands, keyed relationship ends and retirements are `ValueSequence`s and `ValueMap`s. A `PBSchema` is a
value class itself (Task 13c fix round 2): its model, registry, retirements and closed aliases are fixed at birth, and
its one mutable cell is the Atom of its computed parts, a derived field born with each schema. What that cell holds
is a value too (Task 13c fix round 3): a value-class name map over a `ValueMap`, each update a whole new map, and
each part of a shared schema (one over a verified model) a value at every depth, checked before it is kept.

| Message | Meaning |
|---|---|
| `PBCatalogModel class >> fromAtoms: aSnapshotOrTransaction` | The model of the version's stored catalog (from_atoms), or nil without one: every part read with `PBCatalogItems`'s checks, then `check:`; a model `check:` refuses is `PBCorruptionError` "The stored semantic catalog is malformed: <detail>". `fromCatalog: aSemanticCatalog` is the same for a `PBSemanticCatalog`. |
| `PBCatalogModel class >> toAtoms: aModel` | to_atoms (phase 5, Task 8): the model checked (`check:`), then the `PBSemanticCatalog` record that writes it, its entities, attributes, roles, enumerations and modules as rc6's records, each at the format version its fields need. |
| `PBSemanticCommit class >> prepareInstall: aTransaction registry: aRegistryOrNil stored: aStoredOrNil` | At `installModule:`, outside every lock (phase 5, Task 8, decision P5-30): the Module items of the listed modules, the model the commit writes (`PBSemanticStore class >> mergedModel:names:code:contributes:statements:`, rc6 merged_model, its checks included) and `PBMigrations class >> auditInstall:stored:model:` over the stored entities, with the snapshot's tokens of the semantic roots; nil when nothing is to be written. A refusal leaves nothing staged. |
| `PBSemanticCommit class >> mergeCatalogUnderRoot: aCurrentObjects with: aPreparedOrNil names: aNames changes: isChanging` | The one entry point under the space root (F13): the prepared atoms when the semantic roots and the committed names are the prepared ones, else the committed modules recomposed over the current catalog from plain items computed outside the root for the committed list: the call's, or the commit's (it signals `_PBModuleItemsNeeded`, the commit computes them outside the root and runs its lock step again, decision P5-30). A recomposition that adds to a stored type what the call's audit did not read is a retryable `PBConflictError` (decision P5-31). Engine code only. |
| `PBSemanticCommit class >> checkInstalled: aTransaction model: aModel touched: anArray reader: aReader` | check_installed: each touched `{ cellName. record }` of a type an install of the transaction gave a required field or a value type is checked against the model, with rc6's texts; an enforced invariant the install adds is evaluated on each touched entity of its type family through aReader (since Task 11, decision P5-37). |
| `PBCatalogModel class >> check: aModel` | check_model: every part, item, field kind, name, value and record rule of the model; `PBValidationError` naming where ("Invalid catalog model at entities['t'].attributes[0]: ..."). Answers aModel. |
| `PBCatalogModel class >> canonicalBytes: aModel` | The canonical form (canonical_form): the model checked, expanded (defaults dropped, maps sorted by code point, names, values and parameters as tuples) and encoded as `PBCodec` encodes a value. Byte for byte rc6's (`tests/conformance/rc6_canonical.st`). |
| `PBComposition class >> composeModules: aDictionary` | The model of the Module items aDictionary (name to item), composed as compose_modules composes them: the load order of the depends, each type's own fold, C3 over the supertypes, the inverse ends, the subtype fold with its provenance, validity periods, lineage bindings, maintained aggregates, relationship keys, disjointness and the named enumerations, then `check:`. A refusal is `PBValidationError` "Semantic composition: <detail>". |
| `PBComposition class >> compose: aRegistry` | compose: the Module items of the registry's modules composed, then `checkEnforceable:names:`, the writer's refusal (`PBNotSupportedError`) of an enforced invariant this revision cannot enforce and of a rule at a checked level a commit cannot check. |
| `PBComposition class >> describe: aTypeName in: aModel` [`notes: aNotes conflicts: aConflicts`] | describe: the composed entity as neutral data with `'kind'`, `'value_type_enforced'`, `'values_enforced'`, each rule's `'level'` (and `'not_enforced'` or `'not_checked'`), the rules of the required fields and, when given, the notes and conflicts about the type. A type the model does not describe, or a retired one, is `PBValidationError`. The answer is a `PBItemMap` with rc6's keys, values and key order. |
| `PBComposition class >> describeEnumeration: aName in: aModel`, `linearizationOf: aTypeName in: aModel`, `subtypesOf: aTypeName in: aModel`, `is: aTypeName a: aSupertype in: aModel`, `indexPathsOf: aRole of: aTypeName in: aModel` | rc6's describe_enumeration, linearization (an Array, C3 order), subtypes (a Set), is_a and index_paths. |
| `PBComposition class >> effectiveLevel:`, `reportedLevel:of:`, `uncheckedReason:of:`, `unenforcedReason:of:`, `requiredConstraint:of:`, `valueTypeEnforced:element:`, `valuesEnforced:element:` | The rules describe reads (`rules.py`, `constraints.py`, `compose.py`). |

Tests: `tests/conformance/rc6_canonical.st` (the canonical vectors of `'catalog_database'`, `'uml'` and
`'keys_lifecycles'`, byte for byte, from a model, from the stored catalog and from a composition);
`tests/unit/catalog_model.st` (every call rc6's own tests make into the composition while they run, replayed
from `tests/conformance/vectors-compose/`, recorded by `tests/interop/py_rc6_compose_vectors.py`, and the demo
and a restated Field composed from their Smalltalk declarations); `tests/unit/item_map.st` (`PBItemMap`'s order
through every enumerating selector); `tests/unit/catalog_declarations.st` (the declarations' checks those rc6 tests make before anything is composed, each refusal compared whole with rc6's recorded one through decision P3-5's mappings, `tests/unit/_rc6refusal.st` and `tests/interop/rc6_refusal_texts.tsv`);
`tests/interop/rc6_compose_describe.sh` (every describe the semantic corpus records, answered by
`PBComposition describe:in:` over `PBCatalogModel fromAtoms:`).

### The statements of a version: PBStatements

`src/protobase/statements.st` (phase 3, Task 9): `proto_db` v2.0.0rc6's statements about the model
(`semantic/statements.py`; spec section 4, decisions D74, D76, D77, D78), read as of a version. A version's
statements are those its `__semanticStatements` root holds, a Dictionary from statement id to a `PBStatement`
record (alias 36). Every answer is a function of the items it is given, and nothing outlives a call (decision
P3-13: no statement cache). Items are `PBItemMap`s of a statement's fields in the record's order (`'id'`, `'kind'`,
`'subject'`, `'value'`, `'qualifiers'`, `'status'`, `'supersedes'`, `'reason'`, `'evidence'`, `'transaction'`, `'sequence'`,
`'attribution'`), as rc6's are dicts; a value that refers to an Extension or a Migration record is that record's
item. Every map answered holds rc6's keys in rc6's order (decision P3-12). Statements are written since phase 5,
Task 13, through a transaction's semantic session (the statement writes below; decision P5-39).

| Message | Meaning |
|---|---|
| `PBStatements class >> itemsIn: aSnapshotOrTransaction` | The statements of the version (statement_items over the checked root), in the root's order; `#()` without the root. A root that is not a Dictionary, an entry that is not a Statement, a malformed record, an entry whose key is not its statement's id, and a supersession of a statement not written before it are `PBCorruptionError` with rc6's texts. `itemsOf: aRoot` is the same over a root's value. |
| `PBStatements class >> inForce: items` | The statements in force, as copies, in commit order (transaction, then sequence; a pending statement, transaction nil, last): accepted, and not superseded by a statement that retires it (a retraction or a withdrawal always does; an acceptance or a replacement unless it was itself retracted). |
| `PBStatements class >> applicable: items qualifiers: aQualifiersOrNil` | `{ statements. conflicts }`: the statements in force that apply in the view (unqualified, or qualified by a scope the qualifiers hold), in composition order (fewer qualifiers first, then the commit order of the first acceptance of a migration's or defined concept's chain), without those of single-valued kinds whose values disagree at one level; each such disagreement not settled by a more specific level is a conflict `{subject, kind, statements}`. |
| `PBStatements class >> applicable: items subject: aSubject kind: aKind qualifiers: aQualifiersOrNil` | The same, both lists restricted to aSubject and aKind (nil: any). |
| `PBStatements class >> view: items qualifiers: aQualifiersOrNil codeModel: aModelOrNil` | The view: `'notes'` (subject to kind to value; a list for the multi-valued kinds), `'conflicts'`, `'hidden_labels'` and, given a code model, `'model'`, the catalog composed for the view. |
| `PBStatements class >> compose: items into: aCodeModel` [`qualifiers: aQualifiersOrNil`] | compose_statements: aCodeModel (unchanged) with the statements that apply folded in. Layer 2, the `'data_extension'` and `'data_type'` statements, composes first as data modules after the code modules (a refusal is `PBDataLayerRefusal`); then definitions, labels, defined concepts, rule levels and migrations (rename, change_type, relax, tighten, attribute_to_role, relation_to_relationship, promote_note, retire), each reaching an inherited copy only where no more specific type redefines it. `'code_entities'` (`'code_enumerations'`) holds the code layer when the composition differs from it. Byte for byte rc6's canonical vectors (`tests/conformance/rc6_canonical.st`). |
| `PBStatements class >> qualifiedConcepts: items` | The defined concepts in force that state qualifiers, statement id to subject. |
| `PBStatements class >> verifiedQueriesOf: aTypeName in: items` | The verified_query statements in force about the type, `{id, question, tree, parameters}` (parameters only when declared). |
| `PBStatements class >> checkStatement: aFieldMap` | The checks rc6 makes when a Statement record is built, in its order: a field the record does not have is `PBValidationError` "proto_db.catalog.Statement has no fields [...]; its fields are [...]", a missing required field is `PBValidationError` "proto_db.catalog.Statement lacks the required fields [...]", a field `statementProblem:` refuses is `PBValidationError` "Invalid statement: ...". For phase 5's writes; answers aFieldMap. |
| `PBStatements class >> sameValue: a with: b`, `plain: aValue`, `statementProblem: aFieldMap`, `checkSupersessions: items`, `resolveSubject: aSubject in: anEntities`, `isDefinedConcept:`, `isDataDeclared:`, `isCatalogComputed:`, `isStatementId:` | rc6's same_value (a bool equals only a bool; numbers by D28 equality; maps whatever their key order), plain, statement_problem, check_supersessions, resolve_subject and the element predicates. |

Tests: `tests/unit/statements_read.st` (every call rc6's own tests make into these functions while they run,
804 calls replayed from `tests/conformance/vectors-statements/`, recorded by `tests/interop/py_rc6_compose_vectors.py`'s
statements set, `tests/conformance/fetch_statement_vectors.sh`, with protoBaseST's own cases in rc6's test style,
`tests/interop/rc6_statement_cases.py`: hidden labels and every migration operation); `tests/conformance/rc6_canonical.st` (the
`'statements'`, `'promote_note'` and `'data_extensions'` canonical vectors); `tests/unit/semantic_as_of.st` (the
statement case: every corpus database whose statements change a type's notes or conflicts between versions,
described at each ref with that version's view, and the items of the model track's ERP database at versions 5,
8 and 9, compared with rc6's; every describe record of the corpus is counted by what became of it, and the counts
are pinned).

### Migrations at read time: PBMigrations, PBConversionReader

`src/protobase/migrations.st` (phase 3, Task 10): `proto_db` v2.0.0rc6's declared migrations
(`semantic/migrations.py`; decisions D78 and D82; spec section 4), applied when a record is read. A migration is a
`'migration'` statement whose value is a `PBMigration` record (alias 38), read as its item (a `PBItemMap` of `'op'`,
`'state'`, `'from'`, `'to'`, ...). A stored record is never rewritten here: a conversion answers a new, unsaved record
of the same type in the new shape, or the record itself when no migration applies (rc6's is), so converting a
converted record answers it unchanged. Writing the converted shape back, the backfill that moves a migration to
complete, is `PBDatabase >> backfill:attributedTo:batch:` (phase 5, Task 15). The record-level selectors depart from
the brief's field-level ones (decision P3-14).

| Message | Meaning |
|---|---|
| `PBMigrations class >> storedIn: aSnapshotOrTransaction` | The migration statements applicable in the version (stored_migrations: the statements that apply, without qualifiers, whose kind is `'migration'`), in composition order. `storedOf: aRoot` is the same over a statements root, `migrationItemsOf: items` over items already read. |
| `PBMigrations class >> applies: aStatementItem to: aTypeName in: aModel` | Whether the migration statement is about aTypeName: its subject's type (`subjectType:in:`) is aTypeName or a type aTypeName inherits from (the session's _migrations, over the linearization of aModel). |
| `PBMigrations class >> migrationsOf: aTypeName in: aModel migrationItems: items` | The migration items about the type, in order (the session's _migrations). `typeMigrations: aTypeName in: aModel items: items` is rc6's type_migrations over the applicable statements of all items. |
| `PBMigrations class >> describedMigrationsOf: aTypeName in: aModel migrationItems: items` | describe's `'migrations'` list: one `PBItemMap` of `'id'`, `'op'`, `'state'`, `'from'`, `'to'` per migration about the type (copies); empty when there are none, where describe leaves the key out. |
| `PBMigrations class >> subjectType: aSubject in: anEntities` | The type a migration's subject is about: the type itself, or the type of `'Type.name'` by its current name, an alias or a retired name; nil when anEntities (a composed catalog's `'entities'` map) has neither. |
| `PBMigrations class >> isRetired: anElement` | Whether a composed element (an attribute or role map) is retired; list_entities skips a retired type. |
| `PBMigrations class >> convert: aRecord migrations: migrationItems reader: aReader` | The record as the migrations make it, applied in order: a rename moves the value to the new name, change_type, attribute_to_role and relation_to_relationship convert the value to the new kind (checked: a value of another kind is `PBValidationError` with rc6's text), promote_note reads the note into the field. relax, tighten and reclassify convert nothing. The same record when none applies. An operation this revision does not convert is `PBNotSupportedError` "The conversion of a '...' migration is built by a later phase". |
| `PBMigrations class >> applies: aMigrationItem toRecord: aRecord reader: aReader` | Whether the migration changes the record (rc6's record-level applies). |
| `PBConversionReader class >> entity: aHandle model: aModel exists: aBlockOrNil notes: aBlockOrNil records: aBlockOrNil` | What a conversion reads beyond the record (rc6's `ConversionReader`): the entity's handle, the composed catalog, whether a cell exists (the exists block called with a cell name; a role's target), the entity's notes at the record's version (the notes block called with no argument; promote_note), and the record builder of a relationship type (the records block called with the type name answers a block from a `PBFrozenDict` state to a new unsaved record, or nil when the image has no class for the type: then a relation_to_relationship read is `PBNotSupportedError` "... has no class registered in this process; ...", where rc6 refuses a type with no Python class, decision P3-15). `new` reads nothing. Accessors: `entity`, `catalogModel`, `existsBlock`, `notesBlock`, `recordsBlock`. A `PBExpressionReader`: a default or absent value reads the moved name. Any other `PBExpressionReader` may be given to a conversion: it reads none of these, as rc6 reads its reader with `getattr(reader, name, None)`. |

A record type the conversion rebuilds answers `_pbRecordTypeName` and `_pbMigratedWithState:`; `PBAtom` answers its
class's type name and a new unsaved instance of its class with the state; a stored record of a type with no class
here (`PBOpaqueAtom`) answers a new `PBEntityRecord` of its type name and persisted parents (Task 12a, decision
P3-19). The entity reader converts the record it reads and reads an alias and the refusal of a retired name
(`PBEntityReader`, below); queries through a migration are Task 14a's and the front end's reads Task 19's.

Tests: `tests/unit/migrations_read.st` (the 455 calls rc6's own tests make into these functions while they run,
replayed from `tests/conformance/vectors-migrations/`, recorded by `tests/interop/py_rc6_compose_vectors.py`'s
migrations set, `tests/conformance/fetch_migration_vectors.sh`, with protoBaseST's own cases in rc6's test style,
`tests/interop/rc6_migration_cases.py`: rc6's property test over fixed examples, every refusal of a conversion, and
records with persisted parents and a legacy field; converted records compared strictly, parents included, with what
each conversion asked its reader, and refusals compared whole); `tests/conformance/rc6_migrations_read.st` (the `'migrations'` canonical vector in every order of its
statements, and the conversion cases of `migrations_model.json` and `promote_note_model.json`);
`tests/unit/semantic_as_of.st` (the migration case: every describe of the chapter-11 database, at the versions before
and after each migration, compared on its `'migrations'` key with rc6's).

### The loading rule and the semantic session: PBSemanticStore, PBSemanticSession

`src/protobase/semstore.st` and `src/protobase/semsession.st` (phase 3, Task 11): `proto_db` v2.0.0rc6's loading
rule (`semantic/store.py` verified_model, _checked_stored, the strength rules of D87 and the refusal of R263) and
the data form of its semantic session over a snapshot (`semantic/session.py` catalog, describe,
statement_view, verified_queries, list_entities, version, reports, write_reports; `rules.py`
rule_name). A session's answers are neutral data in rc6's key order (`PBItemMap`s, Arrays, Strings and canonical
values), what `PBSemanticJson` writes as rc6's JSON.

The loading rule, in rc6's order: the version's catalog is read (`PBCatalogModel fromAtoms:`, its corruption
refused first), then its statements (`PBStatements itemsIn:`), then the registry of its listed modules, built only
when the version lists some, so a database listing a module this image cannot load is refused here with the
registry's text, "Database '<name>' lists modules this process cannot load: ..." (decision P2-2). A version without
a catalog is `PBNotSupportedError` ("The database lists no modules, so it has no semantic catalog", or "The
database lists the modules [...] and has no semantic catalog; install a module to add it"). The stored catalog is
then checked without the code: every expression tree, the composition of its modules, its code layer against that
composition, and its entities against the code layer composed with the statements in force, each failure
`PBCorruptionError` with rc6's text (an operator the format reserves is `PBNotSupportedError`). A catalog that lacks
a listed module, or holds one the database does not list, is `PBNotSupportedError`. Last, each module's stored item
(without its install markers) is compared with the code of the module in this image (`PBCatalogItems
moduleItem:in:`): an item that differs only in how strongly it holds the data is accepted when it restates the
stored level or the install's record, and refused naming the path that changes the level (promote, an audit, an
accepted relax migration, a rule_level statement), as D87 states; any other difference is `PBValidationError`
"The code of the installed modules differs from the stored semantic catalog: <difference>.  The code is never
applied over a stored catalog silently; module evolution is designed, not built". The stored catalog is never
rewritten.

| Message | Meaning |
|---|---|
| `PBSemanticStore class >> verifiedModelOf: aSnapshot` | The version's catalog model verified by the loading rule above, or its refusal. A verified model is kept in the space (`PBSpaceRegistries`, at most 64, the oldest dropped) under `verifiedKeyOf:`, and a version of the same key answers it without reading the catalog again; a refusal is never kept (decision P3-18, amending P3-13). |
| `PBSemanticStore class >> freshVerifiedModelOf: aSnapshot` | The same verification without the memo. Both answer the model as a value (`PBCatalogModel valueOf:`, above): a write into it at any depth signals `ModificationForbidden` (Task 13c, V-30). |
| `PBSemanticStore class >> verifiedKeyOf: aSnapshot` | `{ the __semanticCatalog record's pointer. the __semanticStatements root's pointer, or nil. the space's module directory. the listed module names, sorted }`, or nil when the version has no key (no catalog record, a root without a pointer or of another type, a module list that is not registry state); compared by `key: aKey matches: anotherKey`. |
| `PBSemanticStore class >> memoIn: aSpaceRegistries key: aKey verify: aBlock` | The model kept for aKey, else aBlock's as a value (`PBCatalogModel valueOf:`; a value that is not a map is answered as it is), kept when it answers; a nil key keeps nothing and answers the value too. `aSpaceRegistries verifiedEntries` answers copies of the kept `{ key. model. schema or nil }` entries, newest first (new Arrays, the key and its module names copied too, so a caller's `at:put:` reaches no session; the model and schema are the shared ones); `schemaAt: aKey` the schema the sessions over aKey share, or nil (values phases 1-3, Task 8, decision V-23). The selectors that answer or keep a kept entry itself, the Array every session over its key reads, are engine selectors and not part of this API: `PBSemanticStore class >> _verifiedEntryOf:` and `_entryIn:key:verify:`, `PBSpaceRegistries >> _verifiedEntryAt:` and `_keepVerified:schema:at:` (what is kept first for a key stays; phase 2 review, Important 1). |
| `PBSemanticStore class >> verified: aModel listed: aNames code: aBlock statements: items` | The rule over its inputs: the stored model (nil: none), the listed module names, a block answering a module's item from the code, and the statement items. Answers aModel itself. |
| `aSnapshot semanticSession`, `aTransaction semanticSession`, `PBSemanticSession class >> on: aSnapshotOrTransaction` | A new session over the version, or over the transaction (phase 5, Task 6; rc6 `semantic(tr)`). Making it never refuses (pre-flight F27): the catalog is verified at the first call that reads it, kept by the session once verified, and never kept when refused (P2-17), so every call refuses again. Anything else is `PBUserError` with rc6's text, "A semantic session reads a read snapshot (a Transaction or a Snapshot), not a Database" for a `PBDatabase`. |
| `aSession snapshot`, `aSession transaction` | The version read (a `PBSnapshot`, or the version view of a transaction's session, `_PBTransactionVersion`), and the `PBTransaction` of a transaction's session (`nil` for a snapshot's). |
| `aSession validAt`, `aSession validAt: anInstantOrNil` | The session's date (plan Task 13, decision P3-22): `nil` for none; `validAt:` answers a new session over the same snapshot at a `CalendarDate`, a `DateTime` or `nil`, the receiver unchanged, sharing the verified model the receiver holds. Anything else is `PBValidationError` "A session's 'valid_at' is the instant it reads the world at: a date or a datetime, of the kind of the periods it reads, not <Python type name>" (rc6's text). |
| `aSession catalog` | A copy of the verified catalog model. |
| `aSession describe: aTypeName`, `describe: aTypeName qualifiers: aMapOrNil` | The composed type (`PBComposition describe:in:notes:conflicts:` over the view of the qualifiers) with the session's keys: `'migrations'` (the migrations in force about the type, a supertype or an element of one), `'key_level'` (a relationship with a key: `'structural'` when enforced, else `'not_enforced'`), `'reports'` and `'write_reports'` (constraint name to the stored report of its rule, `Type.constraint`), and in a qualified view `'not_computed'` on each attribute a qualified defined concept composed (D101). Qualifiers are a map from a non-empty String (else `PBValidationError` "qualifiers is a map from a non-empty str to a value, not ..."). An unknown type is `PBValidationError`. |
| `aSession statementView: aMapOrNil` | `'notes'`, `'conflicts'` and `'hidden_labels'` of the statements in force in that view. |
| `aSession verifiedQueriesOf: aTypeName` | The verified queries in force about the type (`PBStatements verifiedQueriesOf:in:`); an unknown type is `PBValidationError` "The semantic catalog describes no type '<name>'". |
| `aSession listEntities`, `listEntities: aFilter` | `'type_name'`, `'label'` and `'meaning'` of each type, by type name, retired types left out; with a filter, those whose name, meaning, labels or synonyms contain it, both folded as Python's `str.casefold` folds them (`PBSemanticSession class >> casefold:`, `PBCaseFolding casefold:`). A filter that is not a String is `PBUserError`. |
| `aSession version` | `'number'` and `'ref'`, the version's reference in base64, which `aDatabase snapshotAt:` takes. |
| `aSession commitReport` | The commit report of the session's version (`__commitReport`; D77, decision P5-40): the reports of the warned and audited rules the commit that wrote the version violated, each a map of `'rule'`, `'kind'` (`'commit'`), `'version'`, `'checked'`, `'conforming'`, `'exempted'`, `'violators'` (at most 20 cell names, in code-point order), in rule order; `#()` when it violated none. A transaction's session reads the version the transaction started from (its own commit's report is the next version's) and records nothing. A value that is not a List, or an element that is not a valid commit report, is `PBCorruptionError` naming the root and the element's position. |
| `aSession reports`, `aSession writeReports` | The stored audit reports (`__semanticReports`) and write reports (`__semanticWriteReports`), rule to `'rule'`, `'kind'`, `'version'`, `'checked'`, `'conforming'`, `'exempted'`, `'violators'`. A root that is not a Dictionary, or an entry that is not a valid report of the root's kind stored under its own rule, is `PBCorruptionError` naming the root and the rule. |
| `PBSemanticSession class >> ruleName: aTypeName constraint: aConstraint` | `Type.constraint`, the type being the one that declares the rule (its `'inherited_from'` on a subtype). |

**A session over a transaction** (phase 5, Task 6) reads the version the transaction started from, as rc6's does,
and records in the transaction's read set what rc6 records (`tests/unit/semantic_tx_reads.st`): every root whose
name starts with `__` (the semantic catalog, statements, reports, notes, the module list; reserved for the format,
R37) is read from that version outside the read set, so `describe:`, `catalog`, `listEntities`,
`verifiedQueriesOf:`, `statementView:`, `commitReport`, `reports`, `writeReports` and `version` record nothing; an entity a query
reaches is read through the transaction (`getMutable:`, `getRootObject:`), which records its `#cell`, or the whole
root a query from a root reads, as any read does (R22.semantic); the notes of an entity record the `#key` of its cell
in `__semanticNotes` with the base entry's token, or the root `__semanticNotes` absent while it does not exist (rc6
`_notes_unit`). Every read of a session over a transaction that is no longer active is `PBUserError` (the
transaction's text). The transaction's own pending statements, installs and notes are read by these calls from the
tasks that write them (7 and 13). What `describe:`, `query:`, `listEntities:`, `notes:` (through `PBEntityReader`)
and `catalog` answer over a transaction that staged writes, before its commit, is rc6's answer: 73 such calls of the
rc6 corpus are compared whole in the standalone, group and cluster modes (phase 5, Task 17; decision P5-44), and a
second transaction open at the same time reads none of those writes.

**The semantic writes (S5-W).** A session answers the write selectors of the plan's S5-W spelling: `create:with:`,
`update:with:`, `link:role:to:`, `unlink:role:from:`, `relate:with:`, `unrelate:with:`, `supersede:at:with:`,
`reclassify:as:`, `note:named:value:`, `invoke:on:with:`, `propose:about:value:` (and
`propose:about:value:qualifiers:evidence:reason:`), `accept:` (and `accept:reason:`), `replace:with:reason:`,
`retract:reason:`, `withdraw:reason:`, `proposeExtensionOf:elements:entity:` (and `...module:`),
`proposeType:supertypes:elements:entity:` (and `...module:`), `proposeMigration:about:to:conversion:reason:`,
`promote:reason:` (and `promote:reason:to:`), `audit:`. Through a snapshot's session each is `PBUserError` with rc6's
text, "A semantic session over Snapshot('<db>', version=<n>) is read-only; write in a transaction
(Database.new_transaction)". Through a transaction's session, after the transaction's active check, each passes the
write gate below; so do `PBTransaction >> installModule:`, `setCatalogObject:to:`, `PBDatabase >>
backfill:attributedTo:batch:` and `PBObjectSpace >> acceptPolicy:`. `PBBoundIntent >> invoke:` binds, then calls
the session that read the version (`invoke:on:with:`, as rc6's BoundIntent calls session.invoke): a snapshot's
version is the read-only `PBUserError`, a transaction's passes the gate.

**The statement writes and notes** (phase 5, Task 13; decision P5-39). `propose:about:value:qualifiers:evidence:reason:`
writes an open proposal and answers its id (`stmt#<32 hex digits>`). `accept:reason:` writes an accepted statement
that supersedes an open proposal, with its content. `replace:with:reason:` writes an accepted statement of a new
value that supersedes one in force. `retract:reason:` closes one in force, and `withdraw:reason:` closes an open
proposal. Each is checked as rc6's check_statement checks it (`PBStatements class >> checkWrite:model:`, over the
model the transaction's session composes), with rc6's texts. Accept, replace and retract change the in-force set:
they run the space's acceptance policy (`PBObjectSpace >> acceptPolicy`) with the item and the transaction's
attribution. The policy must answer `true`; anything else is `PBValidationError` "the acceptance policy refuses this
statement". A retraction of a defined concept that a statement in force or a rule still reads is refused (rc6
`_check_undescribed`). The transaction's session lists its own pending statements after the stored ones
(`statementsAbout:kind:status:`) and composes them into the catalog it reads. At commit, under the root, each
statement is stamped with the new version (the field transaction), its position in the transaction (the field sequence) and the
transaction's attribution (`PBSemanticCommit class >> stampStatements:version:attribution:`). The statements are
stored in `__semanticStatements`. `__semanticCatalog` is recomposed when the in-force set changes: code modules,
then layer 2, then statements, in the one entry point `mergeCatalogUnderRoot:with:names:changes:`. A commit whose
statement changes alter what a structural rule evaluates audits that rule over the stored data first, as rc6's
audit_transaction does (Task 15, below). `note:named:value:` (and `PBEntityVersion >>
note:value:`) sets a note of an entity (`nil` removes it), checked by rc6's `check_name` and `checked_value`
(`PBEntityWriter class >> checkNoteName:type:model:`, `checkedNoteValue:`). Notes are stored in `__semanticNotes`
(cell, then note name, then value), and the transaction's session reads its own pending notes.

**Rule levels, audits and reports** (phase 5, Task 12; decision P5-40). The statement kinds `'rule_level'`,
`'rule_exception'` and `'verified_query'` are written as every other kind, with rc6's checks: a rule statement names a
rule (`Type.constraint`), never a structural one when it states a value, an exception names the rule where it is
declared and its value is a pair (cell name, reason), a level is one of `'described'`, `'warned'`, `'audited'`, and a
checked level is refused on a rule a commit cannot check (`_check_rule_level_checkable`); a verified query's value is
`{question, tree, parameters?}`, its parameters declared as its tree reads them, its tree without `'since'`, a query
(`PBSemanticQueryEngine check:`), and not refused by every query over the catalog (rc6 check_verified_reads,
`PBSemanticDiagnosis refuseBeforeReading:session:`). At commit, outside the root and after the `#ending` claim, the
warned and audited rules of every entity the commit wrote are evaluated (`PBConstraints checkCommit:` answers
`PBRules commitReports:touched:items:reader:`), skipping the entities an exception in force exempts; a violation
never refuses the commit. Under the root, the commit writes the reports (`PBSemanticCommit class >>
reportsInto:current:state:version:writes:`, engine code): `__commitReport` the List of `ValidationReport` records of
the rules it violated, `__semanticWriteReports` each of them under its rule (D99), and, for an audit,
`__semanticReports` its report under its rule, the audited rule's write report removed. The tables are merged onto
the roots current at publication and record no precondition. `audit:` runs a rule over every stored entity of its
type family, over a snapshot of the version the transaction read, outside every lock, then reads the cell names and
each cell of the family through the transaction and records `#key` of the rule in `__semanticReports` (the root
absent while there is none), so a concurrent audit of the same rule, a new entity of the family or a change of a
cell it read conflicts its commit, and two audits of two rules compose.

| Message | Meaning |
|---|---|
| `aSession audit: aRule` | Audit the operational rule aRule (`Type.constraint`, `<relationship>.key` of a key not enforced, or `<type>.<field>.required`, D92) and answer its report: `'rule'`, `'kind'` (`'audit'`), `'version'` (the version the transaction read), `'checked'`, `'conforming'`, `'exempted'`, `'violators'` (at most 20 cell names). The commit stores it under aRule in `__semanticReports`. A rule the catalog does not hold, a structural one or one that cannot be audited is `PBValidationError` with rc6's text; through a snapshot's session it is the read-only `PBUserError`. The pending writes and statements of the transaction are not read. |
| `PBRules class >> auditAt: aSnapshot rule: aRule` | The report `audit:` answers in a transaction that reads aSnapshot's version; nothing is written (rc6 `semantic/rules.py:481` audit_at). |
| `PBRules class >> commitReports: aModel touched: anArray items: anItems reader: aReader` | The reports of the warned and audited rules the entities anArray (`{ cell name. record }` pairs) violate, without the version, in rule order; each rule evaluated through `PBConstraints evaluateRule:record:reader:what:`, refused with the space root held. |
| `PBSemanticCommit class >> reportsInto: anObjects current: aCurrentObjects state: aState version: aVersion writes: aWrites` | Engine only, under the root: the root map with the audit reports, the commit reports and `__commitReport` written, or `__commitReport` removed when the commit has none and did not write it. |

| Message | Meaning |
|---|---|
| `PBObjectSpace >> acceptPolicy: aBlock` | Set the space's acceptance policy: a block of two arguments (the statement item, the attribution map or nil), set once, before the space's first transaction (rc6 passes it to `ObjectSpace(accept_policy=)`). Another value is `PBValidationError` "accept_policy must be a callable (statement, attribution) -> bool, not ..."; a second policy, or one after a transaction began, is refused. |
| `PBObjectSpace >> acceptPolicy` | The policy in force: `PBStatements defaultAcceptPolicy` when none was set, which refuses a statement with no attribution or with an on_behalf_of field. |
| `PBStatements class >> runAcceptPolicy: aBlock statement: anItem attribution: aMapOrNil` | Run the policy outside every lock: with the space root held it is `PBUnexpectedError` (`PBPurity checkNotHoldingRoot:`) before the block runs. |
| `PBSemanticCommit class >> stampStatements: anArray version: anInteger attribution: aMapOrNil` | Engine only, under the root: the pending items as statements stamped with the version, their position and the attribution. |

**The write gate: PBSemanticWriteGate** (`src/protobase/semgate.st`; decision P5-2). rc6 checks a semantic write at
each operation and at commit (`transactions.py:3580` `_check_semantic_commit`, `semantic/constraints.py:211`
check_commit). protoBaseST ported those checks task by task in phase 5; until a task ported a check, every write it
guards was refused. Since Task 16 every key is enabled. The gate is one constant table, a
row `{ key. state. rc6 check. reason }` per key (the reason nil for an enabled key; a key left refused needs its
reason in `refusalReasons`, and its text is `PBNotSupportedError semanticGateText:reason:`): each S5-W operation (a Symbol: `#create`, `#installModule`, ...), each
statement operation by kind (`{ #propose. 'definition' }`, the five operations by the 19 kinds of rc6's
`STATEMENT_KINDS`), and each model feature a write reaches (`{ #invariants }`, ..., `{ #maintainedAggregate }`, `{ #endIndex }`: 20). An operation passes only when its
own key and every feature key are `#enabled` (decision P5-46: until Task 19 the gate computed the features each write
reached from the verified model; with every key enabled that computation could refuse nothing and was removed, so a
feature key turned `#refused` again would refuse every gated write, a safe over-approximation). Through the session,
a statement operation on an id that names no statement is refused with rc6's text ("There is no statement '<id>'")
before the gate; the gate's own `check:kind:` with a nil kind needs every kind of its operation enabled. Every row was `#refused` in Task 6; each later task
enables its own rows. Enabled: `#installModule` and `#setCatalogObject` (Task 7), and since Task 8 every install,
the semantic catalog written (`PBSemanticCommit`, decision P5-30); an install check that needs a later task's
evaluation refused under that feature's key until its task (`#keys` and `#identity`, Task 10; `#invariants` and
`#relationshipInvariants`, Task 11). Task 9
enables `#create`, `#update`, `#link`, `#unlink` and the feature `{ #maintainedAggregate }` (decision P5-32, the
entity writes below): a write over a type that reaches no other refused feature runs; one that reaches an invariant,
a bound, an enforced enumeration or another feature still refused is refused with that feature's text before it
runs (every write of erp_model reaches its invariants, Task 11). Task 10 enables `#relate`, `#unrelate`,
`#supersede` and the features `{ #keys }`, `{ #periods }`, `{ #identity }`, `{ #lineage }` and `{ #endIndex }`
(decision P5-33, the relationship writes below); the install audits of identity and keys over stored records are
ported with them. `{ #versionBinding }` moved to Task 11, whose direct-mode writes its rc6 tests exercise. Tasks 11 to 16 enable the
rest (see each task below); no key is refused.

**The entity writes (phase 5, Task 9; decision P5-32).** Through a transaction's session, after the gate:

| Message | Meaning |
|---|---|
| `create: aTypeName with: aFields` | Creates an entity of aTypeName (rc6 Operations.create, `entities.py:1578`) and answers its version (`PBEntityVersion`, read inside the same operation, decision P5-35), whose `entity` is the handle of its new cell `'<type>#<32 hex digits>'`. aFields is an Array of Associations (name -> value, in order) or a Dictionary: its fields and its one roles (handles or versions of the session), which are linked both ways. Refused with rc6's class and text: a type the catalog does not describe or retires, a relationship (its atoms are created with relate), a name that is no attribute or role, a computed or maintained attribute, a many end (linked after the creation), a target of another type, a one end of the target already linked, UNKNOWN or NO_VALUE where the field does not declare unknown_allowed (`PBValidationError`), a value of another kind where the value type is enforced, and a required field missing (`PBConstraintError`). An int is widened into a decimal or a float field (rc6 stored_form). A default is never stored; each maintained aggregate starts at 0. |
| `update: aHandle with: aChanges` | Changes fields of the entity (a handle or a version; rc6 Operations.update, `entities.py:1606`); answers nil. A role (changed with link and unlink), a computed or maintained attribute, an unknown name, absence and value-type refusals as create's; a required field given nil is `PBConstraintError`. Every maintained aggregate the entity is a member of moves by the change of its contribution, owner after owner (rc6 `_propagate`). |
| `link: aSource role: aRole to: aTarget` | Links the two ends (rc6 Operations.link, `entities.py:1717`); answers nil. A many end gains the member (a list when the end is ordered, else a set) and its maintained aggregates over that end move by the member's contribution; a one end already linked is refused ("unlink it first"), and so is a member already linked. |
| `unlink: aSource role: aRole from: aTarget` | Undoes a link; what is not linked is refused with rc6's text. |

**The relationship writes (phase 5, Task 10; decision P5-33).** Through a transaction's session, after the gate:

| Message | Meaning |
|---|---|
| `relate: aTypeName with: aRolesAndFields` | Creates an atom of the relationship aTypeName with every role and its fields (rc6 Operations.relate, `entities.py:1731`) and adds it to the end at each role's inverse; answers its version. An atom of a relationship without identity is a record the ends hold (its version has no entity); an atom of an identified relationship (D108) lives in a cell of its own `'<type>#<32 hex digits>'`, which each end holds and which is the version's entity. Refused with rc6's class and text: a type that is no relationship, a role missing, an end that is not a role, and every refusal of create's fields and targets. Each maintained aggregate over an end that gains the atom moves by its contribution. |
| `unrelate: anAtom with: aRolesAndFields` | Removes one atom from every end that holds it, its aggregates moved (rc6 Operations.unrelate, `entities.py:1877`); answers nil. anAtom is the atom's version (a relate or a read gave it; aRolesAndFields empty), the handle of an identified atom, or the relationship's type name with every role and, to tell atoms apart, some of its fields: exactly one atom must match. An identified atom's cell is removed; refused while one of its own ends holds something, and while it has successors in its lineage (the last member of a lineage is unrelated first); unrelating it removes it from its predecessors' successors (the undo of a supersede). |
| `supersede: anAtom at: anInstant with: aChanges` | A change in the world (D109): the identified atom anAtom (its handle or its version), whose relationship has a period, ends at anInstant and a successor holds from then on, with the atom's roles and its fields updated by aChanges (fields only: no role, no bound of the period), its start anInstant and its end the atom's end (rc6 Operations.supersede, `entities.py:1775`). The two are linked in their lineage (`~successors` on the atom, `~predecessors` on its successor, D111: written by supersede only, kept by every rewrite, never fields). anInstant is of the period's kind, after the atom's start and before its end when it has one. One operation; answers the successor's version. An entity is never superseded (its period is its existence: update its end field); a type without a period is refused. |

The many ends keep their storage (rc6 `_EndIndex`, `entities.py:371`; `PBEndIndex`): an ordered end is a list, any
other a set, each with a range index per index_by path; a path `role.attribute` through an identity role of the
member is a maintained key, whose entries `{member, key}` are re-keyed when the member's role is linked or unlinked
or the keyed attribute of its target is updated (rc6 `_rekey`, keyed_ends). The shapes rc6 refuses are refused
with its texts at the write (a many end bound by version, two maintained keys, a key beside member paths, a key
without the inverses it re-keys through, an index of member attributes over entity handles). The outermost operation
checks the period of every record it wrote (rc6 `_check_operation`, check_period: a start with a value, an end
later than it or absent; `PBConstraintError` `<type>.validity`). At commit, after the cardinality, every end a commit
changed that holds an atom it added is checked for the relationship's enforced key (rc6 check_relationship_keys:
with a period, unique at every instant, `PBConstraintError` `<relationship>.key`). When one commit adds several atoms that overlap on one key value, which atom the refusal names first and so its text follow the order the end's set holds its atoms in, a hash order of their cell names, as rc6's does: the order is not part of the contract. An install that makes a stored relationship identified while an end holds one of its atoms, or gives a stored
relationship a key two stored atoms of one owner share, is refused with rc6's texts (`_audit_identity`,
`_audit_keys`).

**Invariants and intents (phase 5, Task 11; decisions P5-37, P5-38).** The gate enables `#invoke` and the features
`{ #invariants }`, `{ #relationshipInvariants }` and `{ #versionBinding }`. The outermost operation checks, after the
periods, the enforced invariants of every entity it wrote whose operands changed (rc6 check_constraints,
`_check_invariants`: each operand read through the reader, `PBConstraintError` named by the invariant, its meaning,
the entity and the operands' values, the text the invariant's `message` rendered with them, or rc6's default; an
absent operand renders `<missing name>`; a value that is no boolean is `PBValidationError`); `relate:with:` checks the
new atom's structural invariants (rc6 check_atom). At commit, after the keys, the relationship invariants of every
atom a commit added (rc6 check_relationship_invariants), then `checkInstalled:model:touched:reader:` evaluates an
install's added invariants on the transaction's own writes. An install that adds a structural invariant to a stored
type or relationship evaluates it over the stored entities or atoms at the call (`PBMigrations
auditInvariants:transaction:stored:model:families:`, rc6 `_audit_invariants`, `_audit_atoms`), refused with rc6's
text while one does not satisfy it. Every evaluation is user code: `PBPurity checkNotHoldingRoot:` refuses it with the
space root held. A role whose binding is `version` stores `{entity, version}` of the target's bound version (rc6
`_bound`: the committed record while the fields equal it, else the kept record, else the record in view, recorded by
`setSemanticFieldVersion:expected:record:`, whose prior value a refused operation restores).
`invoke: aName on: aTarget with: aPBCall` (and `PBBoundIntent >> invoke:`, a keyword message to a version, `value`
for a parameterless intent) runs the intent as one operation (`PBEntityWriter >> invoke:on:call:`, rc6
`Operations.invoke`): an unknown intent or target, then the call's binding, are `PBValidationError` with rc6's texts;
the intent's `'requires'`, false or absent on the target's current version, is the `PBConstraintError`
`<type>.<intent>.requires` before anything runs; the block runs with a `PBIntentContext` (`src/protobase/intents.st`)
as its first argument and bound as the running one (a `ScopedValue`); a new record of the receiver's type it answers
(`aContext with: { 'state' -> 'confirmed' }`) updates the target with the fields it changed, and the call answers the
target's current version; any other answer is answered as it is.

| `PBIntentContext` message | Meaning (rc6 `SessionContext`, `IntentContext`) |
|---|---|
| `target`, `version`, `record`, `session`, `intent` | The target's handle, the version the intent runs on, its record, the session, the running `PBIntent`. |
| `create:with:`, `get:`, `update:with:`, `link:role:to:`, `unlink:role:from:`, `relate:with:`, `unrelate:with:` | The session's writes and `get:`, gated, run as part of the intent's operation; the context, its version or record names the target. |
| `with: aChanges`, `with: aChanges on: aRecord` | rc6 `self.with_(...)`: the record with the changes (answered, it updates the target); the same for a record the block holds. |
| `inherited: aPBCall` | rc6 `self._super().name(...)`: the next definition of the running intent's name (D62) run as part of this intent. |
| `PBIntentContext class >> running`, `checkNotRunning` | The context running on this thread, or nil; `PBUserError` naming the context while one runs. |

While an intent runs on a thread, the session's own `create:with:`, `update:with:`, `link:role:to:`,
`unlink:role:from:`, `relate:with:`, `unrelate:with:` and `supersede:at:with:` are `PBUserError` (rc6 `_writing`); an
intent invoked while one runs runs as part of it, in place; `installModule:` and `setCatalogObject:to:` inside an
operation are refused. Tests: `tests/unit/intents_run.st` and `tests/unit/semantic_commit_checks.st` (entity-write
cases of groups task11, task11_commit, task11_relations and task11_rules against rc6 step by step over its own
modules: `'acme_sales'`, `'acme_rush'`, `'acme_express'`, `'acme_uml'`, `'acme_rel_rules'`, the tutorial's `'erp_model'`),
`tests/unit/semantic_checks_crossed.st` (group task11_rows: extents, UNKNOWN, informative and value-type checks,
the restated relationship invariants, a database an earlier writer left), `tests/unit/semantic_rows_probed.st` (rc6
probes, `tests/interop/py_rc6_task11_probes.py`: cell names, snapshot sessions, ends inside an operation, the undo
log, raw access, the registry built before the operation's claim, two concurrency properties),
`tests/unit/purity_under_root.st` and `tests/interop/st_intent_writes_to_py.sh` (the task scenario
task11_intents_and_invariants, a space protoBaseST writes, checked by rc6).

Each write is one semantic operation of the transaction (`PBTransaction >> _semanticOperation:`, rc6
semantic_operation): all or nothing (a refusal restores every cell it wrote; its reads stay recorded), nested
writes of the same thread run in place (an operation of one transaction inside one of another too), and every call
of another thread while one runs (a write, a raw `setMutable:`, `newMutable:` or `removeMutable:`, a read, a session
read, a commit, an abort) is `PBUserError`: rc6 makes it wait, protoBaseST refuses it (decision P5-32), so the outcome
is rc6's or a refusal. A session read (every public read of `PBSemanticSession` and `PBEntityReader`) holds the
transaction for its whole call the same way: an operation, raw write, commit or abort of another thread is refused
until it returns. A commit or abort from inside an operation is refused with rc6's text; an error that leaves an
operation ends it before an outer handler runs, and a handler that resumes the error does not resume the operation.
A commit claims the transaction before its semantic checks, so no write lands between them and the commit.
`installModule:`, `catalogObject:` and `setCatalogObject:to:` stage under the same claim; an install inside an
operation is refused with rc6's text. Inside a `run:`, the handler of a `Warning` signalled by an operation may read
the transaction, not write it; an exception that leaves `run:`'s block aborts the transaction even while another
thread reads it, and reaches the caller unchanged.
On success its cells are touched for the commit and the catalog roots are recorded whole. At commit, every touched
entity must hold its one ends and a member of each `1..*` end (rc6 `_check_cardinality`, `PBConstraintError` "The
<type> <key or cell> has no <end> (cardinality one)"), then what the transaction's installs add (`checkInstalled:`).
A record of a catalog type is saved as rc6 saves one of its semantic class (the format-4 envelope; P5-4) and read
back as an opaque atom of its type name.

**Entity types as data and reclassification** (phase 5, Task 14; decisions D110, P5-14 to P5-17, P5-24, P5-41). A
type is a value of the model, the same for a type a module declares and one declared as data; no class is built for
a data type (P5-15, [deviations](deviations.md#transactions-and-storage)).

| Message | Meaning |
|---|---|
| `aSession proposeType: aTypeName supertypes: anArray elements: anArray entity: aMapOrNil` (and `...module: aName`) | rc6 declare_type: proposes a data_type statement about the free type name aTypeName whose value is the Extension item of the data module `data:<module>` (`'data'` when nil) declaring the type with its supertypes (entity types of the model, code or data), its elements (S1-D descriptors, intents and invariants, or items; an expression may be text) and the descriptive entity-level fields (meaning, label, help, synonyms); answers its id. `accept:` makes it compose; `replace:with:reason:` and `retract:reason:` of a data type are refused with rc6's texts. Refused with rc6's texts: a name that is taken, retired, an enumeration's, or not two dotted identifiers; a supertype unknown, retired or a relationship; an intent, a maintained aggregate, a default; qualifiers; a name a module class of the space's directory, or `PBTypeRegistry`, gives a type (P5-17). `propose: 'data_type' about: aTypeName value: aMap` is the same, its value `{supertypes, elements, entity, module}`. |
| `aSession typeNamed: aTypeName` | The `PBEntityType` of a current type of the session's composed catalog; `PBValidationError` "The semantic catalog describes no type '<name>'" (or "no current type '<name>': it is retired"). |
| `aSession typeOf: aVersionOrHandle` | The `PBEntityType` of the type of a version's record (or of the record a handle's cell holds, read as rc6's get reads it); rc6's `type(record).__type_name__` (P5-24). There is no unary `type` on a version: a version answers its catalog's field names. |
| `aType name`, `supertypes`, `linearization`, `isDeclaredAsData`, `provenance`, `describe`, `includes: aTypeName` | The type name; its declared supertypes; its C3 linearization, itself first; whether a data_type statement declared it; the composed entity's provenance; the session's `describe:` of it; whether aTypeName is the type or a subtype. Immutable; equal when the name and the verified model are the same. |
| `aSession reclassify: aHandle as: aTypeName` | rc6 reclassify: the cell gets a record of aTypeName holding the same state and persisted parents. aTypeName is an entity type the cell's type is, or a supertype of; the record holds only what it declares and every required field of it (a default does not count); each end of the current type with an inverse links a type aTypeName is; a link without an inverse into the entity whose declared target the current type satisfies and aTypeName does not refuses it, reading the cells that can hold such a link (their names and cells recorded, so a racing link conflicts it). The same type writes nothing. |

At commit, the rules of a type the transaction's statements declare are audited over its family in the version read
(empty: each report checks none and is stored in `__semanticReports`), and an exception in force to one of them is
refused with rc6's text; since Task 15 this is part of the audit of every statement change (below). A plain object view gives an entity record its type's implicit parents (its type name, then
a data type's supertypes) from the catalog rc6's record classes are built from (G4, P5-16, P5-41): a transaction's
view the catalog its session composes, its own accepted data types included; a snapshot's its version's; a space's
those of the current versions of the databases bound to its fallback's module set. The catalog a transaction's
pending installs and statements compose is verified once per pending state. Tests: `tests/unit/data_types_write.st`
(crossed with rc6 case by case, and a write over a data extension of a data type rc6 wrote, refused under
`{ #dataExtensions }`; `data_types_write_group.st`, `data_types_write_cluster.st`, `data_types_write_cluster_code_str.st`
and `data_types_write_cluster_code_int.st` the other modes, `data_types_write_p532.st` P5-32,
`data_types_one_transaction.st` an accept and creates in one transaction in a bounded time),
`tests/interop/st_data_type_to_py.sh` (rc6's verifier and sweeps over a space protoBaseST wrote, and a fresh rc6
process with no code for the data types reading them).

**Migrations, promotion, perennial names, backfill and data extensions** (phase 5, Task 15; decisions P5-39, P5-42).

| Message | Meaning |
|---|---|
| `aSession proposeMigration: anOp about: aSubject to: aTo conversion: aConversion reason: aReason` | rc6 declare_migration: checks the migration with `PBMigrations declared:op:subject:to:conversion:` (rc6 declared and check_declarable, with rc6's texts) and writes it as an open migration statement; answers its id. anOp is one of rc6's operations (`'rename'`, `'retire'`, `'change_type'`, `'relax'`, `'tighten'`, `'attribute_to_role'`, `'relation_to_relationship'`, `'promote_note'`); aTo and aConversion may be an Array of Associations, a Dictionary or a `PBItemMap`. `accept:`, `replace:with:reason:` and `withdraw:reason:` take it as any statement; `retract:reason:` refuses it, as rc6's. |
| `aSession promote: aRule reason: aReason`, `promote: aRule reason: aReason to: aTo` | rc6 promote: a tighten of aRule (a rule, `'<type>.<field>.required'` or a value type) proposed and accepted in this transaction; answers its id. The commit audits it over the stored data (below): a violating entity, or an exception in force, refuses it. |
| `aSession proposeExtensionOf: aTypeName elements: anElements entity: anEntity` (and `...module:`) | rc6 extend: a data_extension statement adding elements or descriptive fields to a type, checked by rc6's _check_data_extension; its acceptance marks it (mark_data_extension). Never replaced or retracted. |
| `aDatabase backfill:attributedTo:batch:`, `dryRun:`, `dryRun:asOf:sample:` | See `PBDatabase` above. |

A name a rename or a retirement leaves is perennial (rc6 check_free_name, `PBMigrations class >>
checkFreeName:...`): no later statement, install, data type or extension takes it. Until its rename is complete, a
write may still use the old name of a renamed field, read and written under the field's storage key; after, the old
name is refused. A write stores each field under its storage key (`PBEntityWriter >> _keys:fields:`, rc6
`Schema.keys`). At commit, first and outside the space root (`PBConstraints class >> checkCommit:`), `PBMigrations
class >> auditTransaction:` (rc6 audit_transaction) re-audits, over the stored data of the version read through the
transaction's final composition (`PBComposedEntityReader`), every rule a statement change makes structural or reads
in another shape, every value type a data extension or tighten enforces, and every conversion of a fallible migration
the transaction accepts; then `checkTightened:` and `checkReaudited:` check the transaction's own writes against them.
Tests: `tests/unit/migrations_write.st` and `migrations_write_2.st`, `backfill.st`, `backfill_b.st`, `backfill_c.st` and
`backfill_notes.st`, `promotion_write.st` and `promotion_write_2.st`, `concept_audit_write.st` and `concept_audit_write_2.st`,
`data_modules_write.st` and `promotion_concurrency.st` (the cases of `tests/fixtures/migration_cases.json`, crossed
with rc6 step by step), their group and cluster modes `migrations_modes_{group,cluster}_*.st`, and
`migration_writes_to_py.st` (rc6's verifier, dumps, sweeps and recomposition over a space protoBaseST wrote).

**The ER/UML additions on writes** (phase 5, Task 16; D84, decision P5-43). Every write checks the features declared
on its type and its ancestors, and a disjointness declared on either side:

| Check (`PBConstraints class >>`) | rc6 | What it refuses, with rc6's class and text |
|---|---|---|
| `checkInstantiable:entity:model:where:` | `entities.py` _check_instantiable | A create, relate or reclassification to a type declared abstract or complete (`PBValidationError`: "<where>: '<type>' is abstract: no entity is of the type itself; an entity is of one of its subtypes [...]", and the same with "complete: every entity is of one of its subtypes"). |
| `checkNotDisjoint:to:model:where:` | `entities.py` _check_not_disjoint | A reclassification between two types declared disjoint, the declaration on either side and on an ancestor (`PBValidationError`: "... are disjoint: no entity of one becomes one of the other"). |
| `checkBound:name:type:cell:record:value:model:reader:` | `constraints.py:519` _check_bound | At commit, an end of a bound `n..m` or `n..*` holding a number of members outside it (`PBConstraintError`, constraint `<type>.<end>.cardinality`); `one`, `0..1`, `1..*` and `many` keep their earlier checks. |
| `checkEnumeration:element:type:model:where:cell:` | `entities.py` _check_enumeration | A value of a field whose enumeration is enforced that is not one of its values (`PBConstraintError`, constraint `<type>.<field>.enumeration`); an operational enumeration never refuses; a field naming an undeclared enumeration is `PBCorruptionError`. |
| `checkTransition:to:element:type:where:cell:` | `entities.py` _check_transition | An update of a field with a lifecycle from a state to one that is not a transition from it (`PBConstraintError`, constraint `<type>.<field>.transitions`); writing the same state is no transition, and a create may set any declared state. |

A tighten of these features is audited over the stored data (`PBMigrations class >> checkPromotable:...`, rc6
check_promotable): a type made abstract or complete by its direct instances (`auditDirect:label:type:model:`, rc6
audit_direct), a narrower bound by `boundTree:cardinality:` (rc6 `_bound_tree`), and an enumeration enforced by
`memberTree:values:` over every field that names it, the reports summed; at commit `checkTightened:` refuses the
transaction's own writes that break them (an entity of the type itself, an end outside the bound,
`checkMembers:name:touched:reader:` for an enumeration, rc6 `_check_members`). `aSession describeEnumeration: aName`
answers rc6's describe_enumeration through the session. Tests: `tests/unit/uml_writes.st`,
`uml_writes_tighten.st`, `uml_writes_erp_1.st`, `uml_writes_erp_2.st`, `uml_writes_keys.st` and
`uml_writes_rows.st` (the cases of `tests/fixtures/uml_cases.json`, crossed with rc6 step by step), their group
and cluster modes `uml_modes_{group,cluster}_*.st`, and `uml_writes_to_py.st` (rc6's verifier, dumps, sweeps and
recomposition over a space protoBaseST wrote with these features).

**The semantic history verifier and experiment** (phase 5, Task 18; decision P5-45; test harness, not engine API).
`tests/unit/_credit_experiment.st` ports rc6's `benchmarks/semantic`. Its class CreditHistoryVerifier walks every
committed version of a database and recomputes each customer's committed amount from the raw order and line
records, answering a report of the versions walked, the violations and the aggregate mismatches. Its class
CreditExperiment is the command line of rc6's credit_experiment.py, with two arguments of its own (the commit path, standalone,
group or cluster, and a dump of the space), and answers the exit status (0 verified, 1 not, 2 a usage error).
`tests/unit/_task18modes.st` holds the semantic serial model, class SemanticSerialModel. It runs the seeded
histories of `tests/fixtures/semantic_history_cases.json` and answers three lists of differences: each step
against rc6, the history against its serial history (the committed transactions in commit order), and rc6's run
of the serial histories.
Tests: `tests/unit/semantic_history_verifier.st`, `semantic_history_{group,stale,cluster}_{1,2,3}.st`,
`semantic_history_plants.st` and `tests/interop/semantic_history_crossed.sh`.

| Key | Task | rc6 check |
|---|---|---|
| `#installModule`, `#setCatalogObject` (enabled) | 7 | `transactions.py:3694` install_module, `registry.py:1141`, `:1154`; `transactions.py:3922` set_catalog_object; the semantic catalog an install writes: Task 8 (`semantic/store.py:107` merged_model, `transactions.py:4146`) |
| `#create`, `#update`, `#link`, `#unlink` (enabled) | 9 | `semantic/entities.py:1578`, `:1606`, `:1717` (Operations) and `semantic/constraints.py:211` check_commit |
| `#relate`, `#unrelate`, `#supersede` (enabled) | 10 | `semantic/entities.py:1731`, `:1877`, `:1775` and `:1835` link_lineage |
| `#invoke` (enabled) | 11 | `semantic/entities.py:2113` Operations.invoke, `semantic/constraints.py:621` requires_error |
| `#audit` (enabled) | 12 | `semantic/rules.py:459` audit |
| `#note`, `#acceptPolicy` (enabled) | 13 | `semantic/session.py:399` note, `semantic/notes.py:53`, `:70`; `transactions.py:2497` accept_policy, `semantic/statements.py:1663` |
| `#proposeExtension` (enabled) | 15 (moved from 13, P5-39) | `session.py:340` extend |
| `#reclassify`, `#proposeType` (enabled) | 14 | `semantic/entities.py:2017`; `semantic/session.py:357` declare_type |
| `#proposeMigration`, `#promote`, `#backfill` (enabled) | 15 | `semantic/session.py:324`, `semantic/migrations.py:1389`; `session.py:1106`, `migrations.py:2072`; `migrations.py:1848` |
| `{ op. kind }`, op one of propose, accept, replace, retract, withdraw | 12 for rule_level, rule_exception, verified_query (enabled); 14 data_type (enabled); 15 migration and data_extension (enabled, P5-39, P5-42); 13 every other kind (enabled) | `semantic/session.py:1058`, `:1087`, `:1121`, `:1145`, `:1202`; `semantic/statements.py:1086` check_statement, `:1663` run_accept_policy |
| `{ #maintainedAggregate }` (enabled) | 9 | `semantic/entities.py:1254` _write and _propagate (computed_stored), `:609` |
| `{ #keys }`, `{ #periods }`, `{ #identity }`, `{ #lineage }`, `{ #endIndex }` (enabled) | 10 | `semantic/constraints.py:409`, `:149`; `entities.py:1731` (D108), `:1835`, `:1700-1706` (index_by) |
| `{ #invariants }`, `{ #relationshipInvariants }`, `{ #versionBinding }` (enabled) | 11 | `semantic/constraints.py:203`, `:610`; `semantic/entities.py:1266` |
| `{ #warnedRules }`, `{ #auditedRules }` (enabled) | 12 | `semantic/rules.py:162` commit_reports |
| `{ #dataExtensions }` (enabled) | 15 (moved from 13, P5-39) | `semantic/statements.py:626` |
| `{ #dataTypes }` (enabled) | 14 | `semantic/statements.py:609`; an entity a data module declares, and an element whose every statement is the declaring data_type statement of a data-declared entity; an element a data extension adds or changes reaches `{ #dataExtensions }` (P5-41) |
| `{ #migrations }` (enabled) | 15 | `semantic/entities.py:553` |
| `{ #abstract }`, `{ #complete }`, `{ #disjoint }`, `{ #bounds }`, `{ #enumerations }`, `{ #transitions }` (enabled) | 16 | `semantic/entities.py:2882`, `:2893`, `semantic/constraints.py:519`, `entities.py:2905`, `:2929` |

| Message | Meaning |
|---|---|
| `PBSemanticWriteGate class >> table` | The rows, operations then statement pairs then features. |
| `check: anOperation` | `PBNotSupportedError` with the first refused key's text: the operation's, then each feature key in table order (decision P5-46); every key is enabled, so it refuses nothing. An operation that passes is answered from a constant made when `semgate.st` loads (decision V-9), without the walk; every other argument takes the walk. |
| `check: aStatementOperation kind: aKind` | The same for `{ aStatementOperation. aKind }`; a nil kind, or one that is not one of rc6's kinds, checks every kind of the operation. |
| `textOf: aKey`, `keyName: aKey`, `statementKinds`, `statementOperations`, `refusalReasons` | The refusal text of a refused key; its name; rc6's 19 kinds; the five operations; the reasons of the keys left refused (none). |
| `table: aTable enabling: keys`, `table: aTable refusing: keysOrNil reason: aString`, `check:table:`, `check:kind:table:` | A test copy of the table with some keys enabled, or refused for a reason (nil: every key), and the checks over it. |
| `_passingOperations` | Test seam: a copy, as an Array, of the operations `check:` answers without the walk. |

Tests: `tests/unit/semantic_write_gate.st` (the table pinned against an independent list: the S5-W operations, rc6's
own `STATEMENT_KINDS` read from the venv, and P5-2's features, each enabled with no reason; every write refused through its
public selector with its row's text; the checks over test copies of the table with keys refused; plain writes
over an rc6 space); the refusal audit of Task 19: `tests/interop/rc6_refusal_map.sh` (every rc6 raise a write
reaches, mapped to what pins it: `tests/interop/rc6_refusal_map.tsv`) and `tests/interop/semantic_refusals_crossed_part<n>.sh`
(every recorded rc6 refusal of the phase's write cases, `tests/fixtures/refusal_cases.json`: protoBaseST refuses with
the same class and text and writes nothing); `tests/unit/semantic_tx_reads.st`; the relationship writes: `tests/unit/entity_relations_write.st`
and `tests/unit/lineage_write.st` (step by step against rc6 over its own acme modules) and
`tests/interop/st_relationship_writes_to_py.sh` (a space protoBaseST writes, checked by rc6).

Tests: `tests/unit/semantic_loading.st` (the 130 calls rc6's own tests make into the loading rule, the session's
describe, list_entities, verified_queries, reports and write_reports, effective_level and rule_name while they run,
child processes included, replayed from `tests/conformance/vectors-store/`, recorded by
`tests/interop/py_rc6_compose_vectors.py`'s store set, `tests/conformance/fetch_store_vectors.sh`; F27 over a corpus
database that lists a module with no Smalltalk version; the retire row over the chapter-11 database; the runner
runs it as `semantic_loading_part1.sh` to `part3.sh`, the calls in two parts and the corpus checks in the third,
decision P4-23);
`tests/unit/semantic_verified_memo.st` (the memo against fresh verifications, its keys and its refusals; `on:` a
database and `statementView:` against rc6 over `examples/model/build_erp.py`'s database);
`tests/unit/case_folding.st` and `case_folding_generated.sh` (Python's `str.casefold`);
`tests/interop/rc6_semantic_replay.sh --kind describe,describe_qualified,list_entities,catalog,version,verified_queries`
(every such call of the rc6 corpus, compared whole, the databases listing the modules `library_model` or
`erp_priced` through their Smalltalk test fixtures in `tests/fixtures/modules/`, decision P3-30; the runner
runs it as `rc6_semantic_replay_part1.sh` to `part5.sh`, `--part i/5`, each under its 600 s).

### Entity versions: PBEntityReader, PBEntityVersion, PBSchema, PBEntityRecord

`src/protobase/entities.st` (plan phase 3, Task 12a; decision P3-19): the semantic session's read of an entity, as
rc6's `Operations` reads it. A stored record of a type of the catalog decodes as an opaque atom; the reader gives it
its implicit parents when it resolves it.

| Message | Answer |
|---|---|
| `PBEntityReader on: aSemanticSession` | The entity operations of the session's version. Never refused when made: the first read verifies the catalog (P2-2). |
| `aReader versionAt: aCellName` | A `PBEntityVersion` of the cell's record, converted by the migrations in force (`PBMigrations convert:migrations:reader:`, with rc6's conversion reader: the entity, the composed catalog, the exists test, the entity's notes, and a `PBEntityRecord` builder for a type of the catalog). A cell that does not exist, or holds no record of a current type of the catalog, is `PBValidationError` with rc6's `get:` texts. |
| `aReader attribute: aName of: aVersion` | rc6's `Operations.attribute`: a retired name is `PBValidationError` naming its migration; an alias reads its element; an intent is a `PBBoundIntent` of the version (Task 19, P3-37) once the registry resolves it to a `PBIntent` (rc6's text otherwise); a role is navigated (`navigate:from:`); a computed attribute only the catalog declares (a defined concept, a data-declared one) is evaluated from its expression through the session's reader, in its expression's kind, a concept that reads itself refused with rc6's text; any other name is read through the registry with the record's implicit parents: the stored value (under its storage key when a migration moved it), the element's default, `nil` for a field without one and for a name nothing defines, a computed value evaluated (one defined in Python refused, P3-4). UNKNOWN and NO_VALUE are answered as themselves. |
| `aReader navigate: aRole from: aVersionOrHandle` | rc6's Operations.navigate (entities.py) (plan Task 12b, decision P3-20): a retired name is `PBValidationError` naming its migration (the operation named navigate); an alias navigates its element; a name that is no role of the type is `PBValidationError` "'<type>' has no role '<role>'". A one end answers `versionOf:` of its stored value; a many end answers a `PBMembers` (an end that holds nothing has none). A one end bound by lineage (D111) answers the version of the member of the lineage of the cell it stores whose period holds at the session's `validAt`, or now without one (plan Task 13; `PBLineage resolve:reader:schema:at:`), `nil` when none holds; two that hold are `PBValidationError` "The lineage of '<cell>' has <n> members whose period holds at <instant>: [<cells>]; a role bound by lineage follows one of them.  Read the lineage (SemanticSession.lineage) and name the member meant, or read at another date" (rc6's text), and a target type without a period is `PBValidationError` "The role bound by lineage designates '<cell>', a '<type>', which has no period; a lineage is read at a date". At a session date a many end's `PBMembers` gives only the members whose period holds then (`holding:schema:`). |
| `aReader lineageOf: aHandleOrVersion`, `aSession lineageOf: aHandleOrVersion` | rc6's `Operations.lineage` (plan Task 13, D111): every member reached from the entity through the links supersede writes (`'~predecessors'`, `'~successors'`), itself included, sorted by the order key of its start, then by cell name; each a `PBItemMap` `{entity, start, end, predecessors, successors}` (bounds `nil` when they hold no value, links Arrays of handles). A type without a period is `PBValidationError` "lineage: '<cell>' is a '<type>', which has no period, so it has no lineage (a lineage joins the records that succeed one another in the world)"; a cell a link names that no longer exists is left out. |
| `aReader versionOf: aStoredValue` | rc6's version_of (entities.py): `nil` for nothing linked (nil or absent) and for a handle whose cell is absent; a handle's current version (converted, with the entity's notes); a version-bound reference's bound version (`isBound` true, converted without notes, D82); a record's version (a relationship atom: no entity). Anything else is `PBValidationError` "A role holds records, identity handles or version-bound references, not <kind>". |
| `aReader notes: aHandleOrVersion` | The entity's notes, name to value (a `PBItemMap`, empty for none), from the root `__semanticNotes` (a value or an entry that is not a Dictionary is `PBCorruptionError`, rc6's text); the cell is checked as `versionAt:` checks it. |
| `aReader notesUsage: aTypeNameOrNil` | Type to note name to the number of entities that carry it, in code-point order; with a type, that type and its subtypes (`PBValidationError` for a type the catalog does not describe); a cell that no longer exists is not counted. |
| `aReader implicitParentsOf: aRecord`, `implicitBlock: aSchema [periods: aPeriodsOrNil]`, `PBEntityReader class >> codeImplicitBlock`, `read: aName of: aRecord registry: aRegistry` | The implicit parents of a record (its type name, or a data type's name and supertypes; `nil` for a value of no type of the catalog); `implicitBlock:` answers them with the session's snapshot as a `PBReadContext` for `PBResolution resolve:in:registry:implicit:` (so a computed value reads its cells there), aSchema its `migrated` schema (so a module's computed value reads a field a migration moved, as rc6's reader does; Task 22); `implicitBlock: aSchema periods: aPeriodsOrNil migrated: aSchemaOrNil` takes the hook apart (`nil`: none, the context a module method's body runs in, as rc6 runs it after `reading()` exits); the block of a record read with no catalog (its type name, no cells) and the read with it. |
| `aVersion record`, `entity`, `cell`, `isBound`, `typeName`, `notes`, `attribute: aName`, `at: aName`, `=`, `hash` | The record read (converted, P3-9), read as a record of its catalog type (P3-44): an attribute it does not hold reads `nil`, as rc6's record reads an undeclared name as `None`, and it answers `hasDefinedAttr:`; a stored record of a type with no class here (an opaque atom, D59) is answered as a `PBStoredEntityRecord` of it, the same pointer, oid and fields. The cell's handle (`nil` for a relationship atom without identity), the cell's name (a String, `nil` without one; Task 19, P3-39), whether a role bound it, its record's type name, its notes (refused without an entity, rc6's text), a read, a read of any name (an empty name, one that starts with `_` or what is not a String is `PBValidationError` "<name> is not an attribute name", rc6's text), and equality and hash by entity and stored record (P3-39): two reads of one migrated record are `=`, a bound version's stored record being the one its binding holds (two reads of one bound version are `=`); a bound version is not `=` to the entity's version read now unless it is the same record, though its `cell` is the same. `attribute: aName` checks the name as `at:` does (a Symbol reads as its String); the entity reader a version was read by is private (`_reader`), so that no field is shadowed by it. A field named like one of these messages, or like any other message of the class or of `Object` (a field `typeName`, `cell` or `notes`), is read with `at:` (`aVersion at: 'typeName'`): the unary message answers the version's own `typeName`, not the field. |
| `aVersion <name>` (a unary message), `respondsTo:` | S3-A, P3-27 (Task 19): a unary message the catalog names for the version's type (an attribute's or a role's name or alias, a retired one refused as `attribute:of:` refuses it, an intent's name) reads it as `attribute:of:` does; any other message, a misspelt name and a `_`-prefixed one included, raises `MessageNotUnderstood` "doesNotUnderstand: <selector> (receiver class: PBEntityVersion)". `respondsTo:` answers true for those names. A name that is also a message of the class or of `Object` (`record`, `value`, ...) reads with `at:`. A version adds no public message named stored (rc6 test_a_field_named_stored_reads_on_an_atom_version). A unary message the catalog does not name but the version's registry defines for its record (a module's method, a data default, a stored value), or a keyword message whose definition is a module's method, a method only at the arity its block takes (decision P3-46, rc6's `record[name]`; `PBExtensionMethod >> accepts:`), is answered as the record's registry view answers it, the record's type its implicit parent: a method runs with that view as its receiver (`deal label`, chapter M8), and `respondsTo:` answers true for such a name too; a name nothing defines is the `doesNotUnderstand:` error above. `respondsTo:` looks the name up in the registry, so a registry that cannot be built (a module this process cannot load) or a damaged record refuses there as a read would, as Python's hasattr lets every failure but `AttributeError` propagate: it never answers false for a corruption. A module method's body runs without the migrated-names hook, as rc6 runs it after `reading()` exits (finding L275). |
| `aVersion resolve: aName` | The `PBResolved` of aName in the version's record under the version's registry (its `module`, `kind` and `value`), as `PBObjectView >> resolve:` answers it: which module's definition a name sent to the version finds (decision P3-46). |
| `PBSchema on: aVerifiedModel registry: aRegistry [retiredBy: aDictionary]` | rc6's `Schema`: `element:name:`, `currentName:name:`, `lookup:name:`, `checkNotRetired:name:where:`, `moved:name:`, `intent:name:`, `computedKind:name:`, `termKind:type:` (rc6's term_kind, never refusing) and `is: aTypeName a: aSupertype` (rc6's is_a: a current type aSupertype, or one of its subtypes). `model`, `entities`, `element:name:`, `lookup:name:` and `intent:name:` answer the verified model and its maps, values a caller cannot change (`PBValueItemMap`, `ValueSequence`; Task 13c, V-30, above). `endIndexOf: anOwner end: anEnd` (rc6's end_index) answers the end's `PBEndIndex`, the part every session over the schema writes with: `owner`, `end`, `memberType`, `inverse`, `ordered`, `records`, `indexes` (a `ValueSequence` of `{ name. key }` `ValueSequence`s, the range indexes of the end's collection), `key` (a `ValueSequence`, or nil: role, attribute, path, index name, target) and `refusal` (nil, or the text `check` signals); `keyedEndsOf: aTypeName attribute: anAttributeOrNil role: aRoleOrNil` (rc6's keyed_ends) answers a `ValueSequence` of the end indexes whose maintained key a write of that attribute or role re-keys (Task 10, V-26; public since Task 13c). |
| `aMembers size`, `isEmpty`, `do:`, `first`, `at: anIndex`, `includes:`, `collect:`, `select:`, `detect:`, `detect:ifNone:`, `allSatisfy:`, `anySatisfy:`, `inject:into:`, `asArray`, `ordered`, `collection` | `PBMembers`, rc6's `Members`: the members of a many end as versions in the stored collection's traversal order (a `PBList` as stored, a `PBSet` by hash key); a maintained-key end stores entry records `{member, key}` and its members are the entries' members. `size` is the stored count; `at:` takes a 1-based index on an ordered end (decision P3-21: an index that is not an Integer is `PBValidationError` "A list position must be an int, not <Python type name>", one outside 1 to `size`, 0 and negative ones included, `PBValidationError` "List position <index as passed> out of range for a list of <size>", rc6's texts, also on an end that holds nothing), and on an unordered end is `PBUserError` "The members of an unordered end have no positions" (rc6's text); `first` on an end with none is `PBUserError`; `includes:` compares by identity (an entity's cell, a bound reference's cell and version, a record's oid), as rc6's in operator; `collect:` and `select:` answer an Array; `collection` is the stored `PBList` or `PBSet` (of entries), `nil` while the end holds nothing. Navigated by a session with a `validAt` (plan Task 13), an end whose member types have a period gives only the members whose period holds then: `size` counts them, `at:` indexes them (P3-21's texts with their count; rc6 raises `IndexError` past them), `includes:` is false for a member that does not hold, and `collection` stays the stored one, every period included. |
| `PBPeriods class >> boundsOf: aRecord period: aPeriod`, `period: aPeriod holds: aRecord at: anInstant owner: aTypeName`, `nowFor: aPeriod record: aRecord`; `PBPeriods instant: anInstantOrNil periods: aDictionary` (`holds:`) | Record periods (`src/protobase/validtime.st`, plan Task 13, D109): `boundsOf:period:` reads them as stored (`nil` for MISSING, UNKNOWN or NO_VALUE); `period:holds:at:owner:` is rc6's period_holds (expressions.py): the bounds hold at t when start <= t < end, an absent end open and an absent start never holding, with its refusals for an instant of the other kind; `nowFor:record:` is rc6's `_now` (today in UTC, or the UTC instant, naive when the record's start is). An instance is rc6's `Periods`, the periods of the types a read keeps records by: the one a `PBMembers` read at a date keeps its members by. |
| `PBLineage class >> resolve: aHandle reader: aReader schema: aSchema at: anInstantOrNil`, `linksOf: aRecord key: aKey`, `predecessorsKey`, `successorsKey`, `instantText:` | rc6's resolve_lineage (entities.py) and the lineage keys (`src/protobase/validtime.st`): `{handle. record}` of the member that holds, or `nil`; the search walks backward through predecessors while the instant is before a member's start, forward through successors otherwise. Refusals as `navigate:from:` above. |
| `PBReadContext implicit: aBlockOrNil source: aReaderOrNil [periods: aPeriodsOrNil [migrated: aSchemaOrNil]]`, `value: aNode`, `cells`, `periods`, `migrated`, `at: aName ifAbsent: aBlock`, `PBReadContext class >> cellsOf: aContextOrBlockOrNil`, `periodsOf: aContextOrBlockOrNil`, `migratedOf: aContextOrBlockOrNil` | What a resolution reads with beyond the record (`src/protobase/resolution.st`, decision P3-20): the implicit parents (`value:`, as the implicit block answers) and the cells of a snapshot or a transaction (`aReaderOrNil getMutable:`), read when an expression reaches them, never cached; `cells` is the object `PBExpressionReader cells:` takes, `nil` without a source. An object view (`aSnapshot view:`, a transaction's view) resolves with one whose source is its reader. With periods (a `PBPeriods`, the query's: rc6's reading_periods context variable), a computed value or an aggregate evaluated through the context reads only the records whose period holds and recomputes the maintained aggregates the query recomputes; `periodsOf:` answers `nil` for an implicit block or nil. With a schema (a `PBSchema`, `migrated`: rc6's migrated_read hook, plan Task 22), `PBResolution class >> expressionValueOf:in:registry:implicit:running:` reads a name the record does not hold through the schema's migrations first, before the registry's definitions, as rc6's `RegistryReader.default` consults migrated_read first: the value stored under the storage key a migration moved the name to, or for an alias its current name (an own value, then this same read, then the registry's definition); a retired name is refused (`moved:name:`); `migratedOf:` answers `nil` for an implicit block or nil, and the schema `nil` leaves the read as before. A query resolves registry-declared values with one (`aReader implicitBlock: aSchema periods: aPeriods`). |
| `PBEntityRecord typeName: aName state: aPBFrozenDict parents: aTupleOrNil` | An unsaved record of a type with no class here: `typeName`, `at:`, `hasDefinedAttr:`, `attributeNames`, `_pbMigratedWithState:`. Saved as any atom under its type name (phase 5, Task 9; decision P5-4). |
| `PBStoredEntityRecord of: anOpaqueAtom` | What `aVersion record` answers for a stored record of a type with no class here (Task 19 fix round 1, P3-44): a `PBOpaqueAtom` of the same pointer, storage, oid and loaded state (no second load), whose `at:` of a field it does not hold is `nil` and which answers `hasDefinedAttr:`. Every other message that needs the type's behaviour stays `PBNotSupportedError` (D59). Decoding never makes one: a stored record read by `getMutable:` stays an opaque atom, which refuses an absent field. |
| `PBResolution resolve: aName in: aRecord registry: aRegistry implicit: aBlockOrNil`, `resolve:in:registryFrom:implicit:`, `linearize:registry:implicit:`, `expressionValueOf:in:registry:implicit:running:` | The resolution with implicit parents: aBlockOrNil (a block or a `PBReadContext`), given each object node of the walk, answers the registry names added after its persisted parents (those already listed are not repeated); a `PBReadContext` also gives a computed value its cells and, with a `migrated` schema, the names a migration moved, read first (above). |

Tests: `tests/unit/entity_read_roles.st` (the 29 role reads of 5 rc6 tests, and the 80 lineage, valid-time and identity reads of 12, recorded and compared as below, with the
stored atoms, entries and aggregates those tests assert; the bound references, cells and `PBMembers` the model track
reads, over `examples/model/build_erp.py`'s database); `tests/unit/entity_read_fields.st` (the 36 field reads rc6's own tests make, recorded by
`tests/interop/py_rc6_entity_reads.py` through `_rc6_entity_reads.sh` and pinned by count and SHA-256, compared
strictly; the in-memory rows of `test_semantic_classes.py`); `tests/interop/rc6_corpus_implicit_parents.sh` (every
entity record of the corpus resolved with its implicit parents, compared with rc6's; the P2-2 guard over the
databases that list the module `library_model`); `tests/unit/semantic_as_of.st` (one cell read at two versions whose
definitions differ); `tests/unit/valid_time_read.st` (members, positions and lineages at dates over the ERP database
and an ordered end with periods, against rc6's answers recorded by `tests/interop/py_rc6_valid_time.py`); `tests/interop/rc6_python_computed.sh` (deal 1 of the Python-rule database).

### Semantic model (read side, 0.5.0): PBModelView, PBModelQuery, PBAttr, PBAggregate, PBModelAnswer, PBDescription

`src/protobase/model.st` and `src/protobase/modelquery.st` (plan phase 3, Task 19; the read API sketch; S3-A, S3-Q,
S3-R, S3-L, S3-D; decisions P3-6, P3-27, P3-32, P3-33 and P3-37 to P3-41): the semantic model of a version, read
with messages. A front end over the version's `PBSemanticSession`: every answer is the session's.

| Message | Answer |
|---|---|
| `aSnapshot model`, `PBModelView on: aSemanticSession` | A `PBModelView` over a new session of the version. `snapshot`, `session`, `instant` (the `validAt:` instant, `nil` for now). |
| `aView entities`, `entitiesMatching: aText` | rc6's `list_entities(filter)` rows ('type_name', `label`, `meaning`), each with `'cells'`, the cell names of entities of exactly that type in code-point order. |
| `aView describe: aTypeName`, `describe:qualifiers:` | A `PBDescription` of rc6's `describe`; a name the catalog does not describe is `PBValidationError` (P3-2). |
| `aView verifiedQueriesOf: aTypeName`, `version`, `versionRef` | rc6's verified queries; the version number (an Integer); the base64 text of its reference, which `aDatabase snapshotAt:` takes back. |
| `aView statements`, `statementsAbout: aSubject`, `statementsAbout:kind:` | rc6's `statements()`, `statements(subject=)`, `statements(subject=, kind=)` over the version: in commit order, each rc6's statement view (every field but 'ext'; 'qualifiers' a map and 'evidence' an Array when absent). `aSession statementsAbout:kind:status:` is the session's. |
| `aView entityAt: aCellName` | The cell's `PBEntityVersion` (rc6's get). |
| `aView lineageOf: anEntity` | An Array of `PBLineageMember` (S3-L): `entity` (a version read in the view), `start`, `end`, `predecessors`, `successors` (Arrays of versions), `asDictionary` (rc6's data form, each handle `{'cell': name}`). anEntity is a version, a cell name or a handle. |
| `aView validAt: anInstant` | A new `PBModelView` over `aSession validAt: anInstant`. |
| `aView extentOf: aTypeName`, `from: aSource via: aPath`, `fromRoot: aRoot`, `fromRoot:via:`, `query: aTree` | A `PBModelQuery` from `['extent', t]`, `['via', ['cell', name], step, ...]` (aSource a version or a cell name; aPath a dotted String or an Array of steps), `['root', r]`, `['via', ['root', r], step, ...]`, or rc6's tree as data. |
| `aQuery where: aPBAttr`, `orderBy:`, `orderBy:descending:`, `thenBy:`, `thenBy:descending:`, `take:`, `project:`, `ofType:`, `aggregate:`, `groupBy:`, `asOf:`, `since:`, `validAt:` | A new query with rc6's key ('where', 'order_by', 'limit', 'select', 'of_type', 'aggregate', 'group_by', 'as_of', 'since', 'valid_at'): a second `where:` ANDs; `orderBy:` puts its item first, `thenBy:` last; `orderBy: #aggregate` (a Symbol, told by isSymbol) gives `['aggregate', dir]`, a String is a path; a second `take:` keeps the smaller. Builders check only the form (`where:` of a non-`PBAttr` is `PBValidationError`); the session refuses the tree with rc6's texts (P3-38). |
| `aQuery asTree`, `answer`, `asArray`, `do:`, `first`, `firstOrNil`, `members` | rc6's tree (a copy); a `PBModelAnswer`; the rows (a `PBEntityVersion` each without 'select' or 'aggregate', else data); the first row (`PBUserError` for none) or `nil`; the versions the rows read (`PBUserError` with an aggregate). |
| `PBAttr named: aPath`, `value: aConstant`, `eq: ne: lt: le: gt: ge:`, `+ - * /`, `isIn:`, `isMissing`, `isUnknown`, `hasNoValue`, `&`, `|`, `not`, `asTree` | rc6's expression nodes (`['attr', ...]`, `['const', v]`, `'=='` ..., `'in'`, `'is_missing'` ..., `'and'`, `'or'`, `'not'`); an operand that is not a `PBAttr` is a constant. `=` is not overridden (IC4). |
| `PBAggregate count`, `sum: aTerm`, `min:`, `max:`, `avg:`, `asTree` | rc6's one aggregate (P3-6), its term a `PBAttr` or a path String. |
| `anAnswer rows`, `query`, `version`, `versionRef`, `diagnostics`, `caveats`, `explain`, `terms`, `asDictionary` | rc6's answer keys (an absent one an empty Array); `version` an Integer. A grouped row's `'group'` is an Array (an entity's value its handle, a missing one `nil`); its operation key is absent when nothing contributes (P3-40). |
| `aDescription attributeNamed:`, `roleNamed:`, `intentNamed:`, `attributes`, `roles`, `intents`, `constraints`, `typeName`, `kind`, `meaning`, `label`, `provenance`, `notes`, `migrations`, `at:`, `asDictionary` | rc6's describe, read by key (relations are among `attributes`, a relationship type's roles under `roles`); an absent key `nil`, `migrations` an empty Array; values are copies. |
| `anElement name`, `kind`, `unit`, `provenance`, `meaning`, `ast`, `at:`, `asDictionary` | One element: `ast` is `expression['ast']` (`nil` without an expression), an absent key `nil`. |
| `aVersion <intent name>` → `PBBoundIntent`: `name`, `version`, `intent`, `bind: aPBCall`, `invoke: aPBCall` | rc6's `BoundIntent` (P3-37): `bind:` binds a call's arguments with rc6's texts; `invoke:` binds, then invokes through the session that read the version (`PBSemanticSession >> invoke:on:with:`): over a snapshot rc6's read-only `PBUserError`, over a transaction it runs the intent (phase 5, Task 11; see Intents); a parameterless intent also runs by
`value`. |
| `AnExtensionClass describe: aSnapshot`, `describe` | The type declaration's `PBDescription` in that snapshot; anything but a `PBSnapshot` is `PBUserError` "<Class> describe: takes a read snapshot (a PBSnapshot): ..." (P3-41, a row of `rc6_refusal_texts.tsv`). |

Tests: `tests/unit/model_view.st` (the spelling's trees; the class side describe refusal compared whole; the reads of
three rc6 tests through the view, recorded with the rc6 venv and compared strictly; every selector over their spaces;
statements, a group by an entity, lineages and describes over `examples/model/build_erp.py`'s database, recorded by
`tests/interop/py_rc6_model_view.py`, pinned and compared strictly) and `tests/interop/rc6_query_spelling.sh` (the 229
query records of the rc6 corpus asked through the spelling, each `asTree` equal to its tree, through
`rc6_semantic_replay.sh --driver _st_rc6_query_spelling.st`).

### Semantic queries: PBSemanticQueryEngine

`src/protobase/semquery.st` (plan phase 3, Tasks 14a and 14b; decisions P3-23 and P3-24): rc6's
SemanticSession.query over the entity reads above, aggregates and grouping included.

| Message | Answer |
|---|---|
| `aSession query: aTree`, `aSession query: aTree members: aBoolean` | rc6's query: aTree (a Dictionary) checked (`PBSemanticQueryEngine check:`), then read at the session's version and date (a tree's own `'valid_at'` overrides the session's). `'from'` is `['root', name]`, `['cell', name]`, `['via', origin, role...]` (an origin `['root', name]` or `['cell', name]`; each role navigated from every member reached, a member reached twice kept once) or `['extent', typeName]` (D79: every entity of the type and its subtypes, in cell-name order, from the cells whose name, up to its last `#`, is the type or one of its supertypes: a cell whose name has no `#` is in no extent, as rc6's family_cells takes the prefix with rpartition). `'where'` keeps the members it holds for (on a stored end, the conjuncts the planner answers go to `PBQuery`; the rest are evaluated); `'of_type'` keeps the members of that type or a subtype; `'order_by'` sorts them stably by each term, ascending or descending, a member lacking the term last; `'limit'` keeps the first n. The answer is a `PBItemMap` `{rows, explain, version, query, terms}`: `'rows'` the `PBEntityVersion`s, or with `'select'` one `PBItemMap` per member, keyed by the selected names in their order (a name that reads nothing is left out of its row); `'explain'` `{from, plan, indexed, residual}`; `'version'` the session's `{number, ref}`; `'query'` the tree; `'terms'` the elements the query read (`{type_name, name, kind, certification}` each); then `'caveats'` (`'valid_time_unrestricted'` for each type with a period read with no date; `'skipped_unknown'`, below) and, with aBoolean true and no `'aggregate'`, `'members'` (what each row was read from). With `'aggregate'` (Task 14b, P3-24): `['count']` or `[op, term]`, op `'sum'`, `'min'`, `'max'` or `'avg'`; without `'group_by'` the rows are one `PBItemMap` holding the figure under the op's name (`row at: 'sum'`), none when min, max or avg has no contributing term; `'count'` counts the members; a sum adds exactly (`PBDecimalMath`, from the Integer 0), `'avg'` divides at 28 digits, and the figure is in the kind the catalog declares for the term (D89: a sum of decimals over no member is the `Decimal` 0). A term `PBUnknown` or `PBNoValue` contributes nothing, as an absent one. With `'group_by'` (a list of terms) one row per group, in the order the groups first appear: `{'group' -> anArray of the group values, op -> figure}`, a missing (or nil) group value `nil`, distinct from `PBNoValue default` and `PBUnknown default`, and no op key for a group none of whose terms contributes; `'order_by'` then orders the rows by group terms or by `'aggregate'` (the figure), and `'limit'` cuts after the order. `'skipped_unknown'` caveats `{kind, skipped, path}` say how many `PBUnknown` terms each aggregate skipped (D83), by the slash path of the term (`'/aggregate/1'`, or `<path of the aggregate node>/2` for one inside a where, group_by or order_by term). At a `'valid_at'`, a maintained aggregate over members with a period is computed over the members that hold then. A tree that names an attribute, a role or a type the catalog does not declare is `PBValidationError` with rc6's text; `'as_of'` other than the session's version is `PBUserError`. Task 15 (P3-25): before anything is read, a comparison or computation across kinds the catalog declares, a comparison with a value outside an enforced list that can never hold, and a unit check the query cannot make are `PBValidationError` with rc6's texts (`PBSemanticDiagnosis refuseBeforeReading:session:`); what does not refuse is answered under `'diagnostics'` (`{code, severity, path, message, repair}` each: 'wrong_kind', 'undeclared_value', 'mixed_units' and the rest of rc6's codes). `'caveats'` begin with the rule caveats (`{kind: 'rule', rule, element, level, enforced, statement}` for each rule not enforced that reads an element the query reads, through computed attributes, aggregates and roles, its subtypes and supertypes included). `'since'` (a version number or a reference of this database, no later than the version read; rc6's refusal texts) adds, after `'valid_time_unrestricted'`, a `'definition_changed'` caveat per element the query reads whose definition changed since then (`{kind, element, changed, paths, statements}`, the statements of the versions in between that changed it, with their act and attribution). A step refused as undeclared whose subject is defined only by a qualified defined concept says so (D101). |
| `aSession diagnose: aTree` | rc6's SemanticSession.diagnose: the diagnostics of aTree without reading it (the findings `query:` would refuse with, and those it would answer), an Array of `PBItemMap`s `{code, severity, path, message, repair}`. |
| `PBKinds class >> checkKinds: aTree schema: aSchema type: aTypeName` | rc6's kinds.query_refusals: the comparisons and computations of aTree, over members of aTypeName, that mix kinds the catalog declares, each `{path. why. repair. {owner. element}}` (P3-25: the plan's two-keyword spelling, without the members' type, gains `type:`). |
| `PBSemanticQueryEngine class >> check: aTree` | rc6's check_query: the shape of a query tree before anything is read (its keys, `'from'`, the trees through `PBExpressionText check:inQuery:`, `'select'` paths, `'of_type'`, `'order_by'` and `'limit'`, an `'aggregate'` with a `'group_by'`), `PBValidationError` with rc6's texts. Answers aTree. |
| `PBSchema >> plannable: aTypeName`, `periodRefusal: anAst type: aTypeName` | rc6's Schema.plannable (the elements a planner may answer for: stored fields without a default, under every subtype, not aliased or moved by a migration) and period_refusal (the text refusing a `'valid_at'` on a type with no period, or at an instant of the wrong kind; nil when it holds). |

Tests: `tests/unit/semantic_query_shape.st` (the 89 query, check_query and to_planner calls of 41 rc6 test runs,
recorded by `tests/interop/py_rc6_entity_reads.py` set query and compared strictly, plans and terms included; the
queries chapters M5 and M6 rely on, over `build_erp.py`'s database, against rc6's answers recorded by
`tests/interop/py_rc6_query_erp.py`; an extent over a cell whose name has no `#`, recorded by
`tests/interop/py_rc6_extent_prefix.py`; a computed attribute read under a query's periods, in memory);
`tests/unit/semantic_query_aggregate.st` (Task 14b: the 61 aggregate and grouped queries of 22 rc6 test runs,
recorded by `py_rc6_entity_reads.py` set aggregate, and the reads of set starting, compared strictly; the
aggregates chapters M4 and M5 rely on, over `build_erp.py`'s database, against rc6's answers recorded by
`tests/interop/py_rc6_query_aggregate.py`); `tests/interop/rc6_semantic_replay.sh --kind query` (the corpus's
queries, compared whole, diagnostics included); `tests/unit/semantic_query_checks.st`,
`semantic_query_diagnostics.st` and `semantic_query_enforced.st` (Task 15: the 131 query and diagnose calls of 123
rc6 test runs of diagnostics, audits, definition changes and caveats, recorded by `py_rc6_entity_reads.py` in three
pinned sets, checks, diagnostics and enforced, and compared strictly; three over a computed attribute defined in
Python held out and their definition caveats compared; rc6's direct calls of definition_changes and
query_caveats over the catalogs its tests built, the unit probe never reached, the refusal before the engine; the
zero-call checks in memory) and `semantic_query_checks_erp.st` (the
refusals, warnings and caveats chapters M5 and M6 rely on, over `build_erp.py`'s database, against rc6's answers
recorded by `tests/interop/py_rc6_query_checks.py`); `tests/interop/rc6_python_computed.sh` (a query that selects,
and one that sums, a computed attribute defined in Python).

### Reading JSON forms back: fromJson:kind:

`PBSemanticJson fromJson: data kind: aKind` (plan Task 18, decision P3-34) is the inverse of `toJson:` for what a
client writes. With `'query'` it reads a query tree's constants as rc6's from_json does: a one-key object
`{'decimal' | 'date' | 'time' | 'datetime' | 'bytes' | 'cell': text}` is that value (a `Decimal` that keeps its
exponent, a `CalendarDate`, a `TimeOfDay`, a `DateTime`, a `ByteArray`, a `PBMutableObject`), any other object a
`PBItemMap` in its key order, an array an `Array`. With `'record'` it also reads `{'unknown': true}` and
`{'no_value': true}`. A typed form whose value is not a text of its kind is `PBValidationError` with rc6's texts.

### The agent's read side: PBAgentRead

`src/protobase/agentread.st` (plan Task 18, decisions P3-29 and P3-35): the step-6 subset of `proto_db`'s agent
operations, in catalog mode, answering JSON-ready data (`PBSemanticJson writeJson:on:` writes it).

- `PBAgentRead on: aSemanticSession`: the agent over the version the session reads.
- `listEntities: aFilterOrNil` and `listEntities: aFilterOrNil limit: anInteger after: aTokenOrNil`:
  `{'entities': [{'type_name', 'label', 'meaning', 'cells'}], 'next'}`, the types the catalog describes with the names of the
  cells holding entities of each, at most 'limit' names (1 to 1000, default `PBAgentRead listLimit`, 100) in code
  point order; 'next' is the token for the next page (it reads the same version), nil when the listing is complete.
- `describe: aTypeName` and `describe: aTypeName qualifiers: aMapOrNil asOf: aRefOrNumberOrNil`: the session's
  description screened for the agent: the reports of a rule over a withheld attribute dropped, the note kinds an
  agent is shown only, a note about a withheld element redacted (`{'redacted': why}`), the verbalization, and the
  verified queries that read nothing withheld; with 'asOf' (a ref an answer gave, or a version number) that version's
  model, each sensitivity the stricter of then and now, and `version` `{'number', 'ref'}`.
- `query: aTree` and `query: aTree checked: aBoolean`: `{'rows', 'explain', 'version', 'query', 'terms',
  'caveats'?, 'diagnostics'?, 'trust'}`. The tree is screened before anything is read: a 'from', 'where', aggregate, 'group_by' or
  'order_by' that reads a personal or secret attribute, at any depth, is refused ("The query's 'where' reads the
  attribute 'name' of acme.sales.Customer, which is personal: personal and secret attributes are kept from
  agents"), and so is an absent root or cell. A row is `{'entity': {'cell': name} or nil, 'type_name', 'values'}`; without
  'select' its values are the attributes and one roles a row may show. A term carries its sensitivity and, when
  withheld, why. `checked: true` runs the diagnostics first and answers `{'ok': false, 'diagnostics', 'version'}` on an
  error. A tree `{'verified': id, 'parameters'?, 'as_of'?, 'since'?, 'valid_at'?}` runs the verified query in force with its
  parameters bound (the trust is `{'basis': 'verified', 'verified_query', 'verified_by', 'verified_in'}`).
- `checkQuery: aTree`: `{'ok', 'diagnostics', 'version'}`, no diagnostic about a withheld element.
- `verifiedQueries: aTypeName`: the verified queries in force about the type, `{'id', 'question', 'tree',
  'parameters'?}` each, without those that read a personal or secret attribute (rc6's `verified_queries`).
- `PBAgentRead toJson: aValue`: rc6's agent to_json (a record refused, a collection an array of its elements).

No stored value reaches the agent through an error: an evaluation failure is reported by the part of the query it
arose in, its kind and its operand's kind; any other `PBDBError` keeps its class, and its text names only the
operation and the kind. Raw mode, the baseline and the other agent operations are phase 6.

`PBSemanticQueryEngine class >> queryStored: aSnapshot tree: aTree` (decision P3-43) is the part of rc6's
stored-structure engine (`entities.query_stored`) two rc6 tests ask of it: over the snapshot's cells and roots
alone, with no catalog, an 'extent', 'since' or 'valid_at' is refused with rc6's texts, and a 'from' (a 'via' or a
root), a 'where' and the aggregate `['count']` answer `{'rows': [{'count': n}]}`; anything else is
`PBNotSupportedError` (the agent's raw mode, phase 6).

`PBSemanticSession >> verbalization: aTypeName` (and `verbalization:qualifiers:`) answers the English sentences of a
type's roles, lifecycles and rules ("Each Order has exactly one customer: a Customer."), derived on every call;
`PBSemanticSession verbalize: aModel type: aTypeName language: 'en'` does the same over a catalog model, and any
other language is `PBValidationError` (rc6's verbalize function).

`tools/step6.sh --path SPACE --database NAME --out FILE [--canonical FILE]` writes protoBaseST's step-6 output for
the demo's database, as `proto_db.agent.step6` writes it (the describe of every listed type and the answers of the
kit's step-6 queries), and the catalog's canonical form. Tests: `tests/unit/agent_replay.st` (the 1063 calls rc6's
tests of the subset make, catalog-mode agent calls and the session calls they are compared with, compared strictly,
in 16 parts at most 4 at once, P3-42), `tests/unit/agent_fail_closed.st` (the fail-closed paths and the
`queryStored:tree:` rows over stores rc6 builds), `tests/unit/agent_withholding.st` (a personal attribute
never reaches the agent, over the demo's database), `tests/unit/agent_internals.st` (the rc6 tests that call no
agent operation), and `tests/interop/rc6_step6.sh` (rc6's 11 cross-language tests and the demo's step 6 over
protoBaseST's output).

## The module and its files

`Import from: 'protobase'.` loads, in order, from `src/protobase.st`: `errors`, `floor`, `keys`, `values`,
`registry`, `format`, `catalog`, `codec`, `preconditions`, `keyspec`, `notation`, `framing`, `store`, `cluster/log`,
`cluster/members`, `cluster/rootlog`, `cluster/protocol`, `cluster/config`, `cluster/transport`, `cluster/lease`,
`cluster/core`, `cluster/acceptor`, `cluster/proposer`, `cluster/owner`, `cluster/holder`, `cluster/rejoin`,
`cluster/coordinator`, `avl`, `treediff`, `keygroups`, `collections`, `records`, `resolution`, `modreg`, `unicodeclasses`,
`casefolding`, `exprtext`, `catalogitems`, `extensions`, `declarations`, `modules/base`, `indexes`, `vectors`, `terms`, `plans`,
`planner`, `query`, `pager`, `roots`, `publisher`, `cluster/round`, `round`, `cluster/tier`, `binding`, `space`,
`transactions`, `semjson`, `decimalmath`, `evaluate`, `catalogmodel`, `compose`, `statements`, `migrations`,
`semstore`, `semsession` and `entities` (each `src/protobase/<name>.st`). Three files are imported by another file rather than by
`src/protobase.st`: the codec imports `zonekeys`, `space` imports `cluster/persister`, and `indexes` and `terms`
import `vectors` before `src/protobase.st` reaches it. `floor` checks the protoST floor when it loads, before any
module after it: on a protoST below 0.20.0 (with protoIO 0.8.0) the import signals `PBNotSupportedError` naming the floor and each
missing capability (`PBFloor check`, `missing`, `probes`, `requirement` and `refusalFor:`; the value collections and value
classes the verified model is frozen into, decision V-33, and the behaviour probes `ensureRunsOnce` and
`jsonFloatsRounded`, decision P5-50; see the README's Requirements). The protoST libraries it uses are `decimal`, `calendar`, `uuid` and `net`.

The files of the runtime registry (phase 2 of the rc6 parity programme), by what each holds:

| File | Holds |
|---|---|
| `format.st` | `PBFormat`: the format versions 5 to 8 and their features |
| `catalog.st` | the records of the registry and the semantic catalog (aliases 22 to 39), their construction, and `PBRegistryRoots` |
| `attribution.st` | the construction of an attribution (`PBAttribution agent:`, `fields:`) and its one check (`problemOf:`) |
| `resolution.st` | `PBResolution`, `PBResolved`: C3 over a record's parents, the walk, positions |
| `modreg.st` | module declarations and the registry built from them (`PBDefinition`, `PBExtensionDeclaration`, `PBModuleDeclaration`, `PBModuleDirectory`, `PBRegistry`, `PBChainLink`, `PBCall`) |
| `unicodeclasses.st` | `PBUnicodeClasses`: Python's character classes of Unicode 16.0.0, generated by `tools/gen_unicode_classes.py` (decision P2-20); do not edit |
| `casefolding.st` | `PBCaseFolding`: Python's `str.casefold` of Unicode 16.0.0 (1557 code points), generated by `tools/gen_case_folding.py`; do not edit |
| `exprtext.st` | `PBExpressionText`: the text form of `proto_db`'s expression language, and invariant names |
| `itemmap.st` | `PBItemMap`: a Dictionary that keeps the order its keys were first put in, the map of every catalog item (P3-12); `PBValueItemMap`, its value form, the map of the verified model (V-30) |
| `catalogitems.st` | `PBCatalogItems`: the stored `Module` items of a semantic catalog, read as `proto_db` reads them (P2-16) |
| `extensions.st` | the module spelling (`PBModule`, `PBExtension`, `PBModuleDirectory image`) and the object view (`PBObjectView`, `PBBoundMethod`) |
| `declarations.st` | the declarations of S1-D: descriptors, intents, invariants and type declarations |
| `binding.st` | the space binding of each database's module list, read side (`PBBinding`, `PBBindingTable`, `PBSpaceRegistries`) |
| `modules/base.st` | the registry module `base` (`PBBaseModule`, `PBDataFile`), loaded by `Import from: 'protobase'.` |

The files of the semantic layer (phase 3), in import order after `transactions`:

| File | Holds |
|---|---|
| `semjson.st` | `PBSemanticJson`: the JSON forms of the semantic layer's answers |
| `decimalmath.st` | `PBDecimalMath`, `PBDecimalTrap`: exact Decimal arithmetic in rc6's contexts |
| `evaluate.st` | `PBExpressionEvaluator`, `PBExpressionReader`, `PBKinds`: the evaluation of an expression tree |
| `catalogmodel.st` | `PBCatalogModel`: the neutral catalog model, its check (rc6's check_model) and its canonical form |
| `compose.st` | `PBComposition`: the composition of Module items into a model, and the reading of a composed model (`describe`) |

`src/protobase/modules/` also holds the Smalltalk versions of the registry modules of `proto_db`'s tutorial and
kit, which `Import from: 'protobase'.` does not load: a program loads the ones it needs, and loading a module's
file is what makes it known to every space of the process (decision P2-1): `erp_model.st`, `erp_sales.st`,
`erp_unknown.st`, `erp_labels.st`, `erp_crm.st`, `erp_forecast.st`, `erp_rules.st`, `erp_regions.st`,
`erp_regions_required.st`, `erp_positive.st`, `erp_positive_warned.st` and `erp_pricing.st` (from `proto_db`'s
`examples/tutorial/`), `acme_sales.st` and `acme_delivery.st` (from its `docs/kit/semantic/`). Each file imports
what it depends on, so one line loads a module with its dependencies:

```smalltalk
Import from: 'protobase'.
Import from: 'protobase/modules/erp_crm'.     "erp_crm, erp_labels and erp_model"
```

The path is resolved on `STPATH`, as `'protobase'` is (`STPATH=<repository>/src`); it does not depend on the
working directory. The test-only modules of the rc6 registry vector are in
`tests/conformance/_rc6_registry_fixture.st`.
