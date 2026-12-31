"-- space.st: PBObjectSpace, PBDatabase, PBSnapshot and PBHistoryEntry, read side --

ProtoBase's ObjectSpace, Database, Snapshot and HistoryEntry
(proto_db/transactions.py at v2.0.0rc1; design spec 5.2 and 6), reading:

  PBObjectSpace registerAtomClass: aClass   PBTypeRegistry register: aClass
  PBObjectSpace storage: aStorage           a space over aStorage (it owns it:
                                            close closes it); lockTimeout 30000 ms
  PBObjectSpace storage: s lockTimeout: ms  ms, a positive SmallInteger (the root
                                            lock wait of a commit)
  PBObjectSpace storage: s coordinator: c   a space of the cluster node c over s, a
                                            storage in cluster mode (PBFileStorage
                                            clusterPath:, CC20); the node's tier
                                            (PBSharedTier) attached to c; its
                                            commits wait for a write permission
                                            up to c's acquireTimeout; also
                                            storage:coordinator:lockTimeout: ms,
                                            whose commits wait up to ms
  aSpace coordinator                        c, or nil without a cluster
  aSpace committedEpoch, persistedEpoch     the epoch of the newest root the node
                                            knows committed, and persisted in
                                            space.root (its persister,
                                            cluster/persister.st); without a
                                            cluster both the storage's
  aSpace sync: ms                           (also aDatabase sync: ms) nil once
                                            persistedEpoch reaches committedEpoch,
                                            PBTimeoutError after ms (nil: no
                                            deadline); a durability barrier, not
                                            a visibility barrier
  aSpace listDatabases                      the database names, sorted
  aSpace newDatabase: aName                 creates the database (version 0)
                                            through the space's round runner and
                                            answers it; an existing name is
                                            PBValidationError; its root is
                                            published at PBFormat rootVersionOver:
                                            (7, or the version above it of the
                                            root it replaces), as every commit's
  aSpace openDatabase: aName                the PBDatabase; an absent name is
                                            PBValidationError
  aSpace close                              idempotent; later calls: PBClosedError
  aDatabase name, history                   history: PBHistoryEntry objects, newest
                                            first, through previous
  aDatabase snapshotAt: aVersion            the PBSnapshot of that version: a PBHistoryEntry, a
                                            PBSnapshot, a reference (a ByteArray) or its base64 text
  aSnapshot ref                             the reference of that version (bytes, as proto_db's)
  aDatabase newTransaction                  a PBTransaction (transactions.st)
  aSnapshot version, committedAt, rootNames, getRootObject:, mutableNames,
            getMutable:                     names sorted; an absent name reads nil
  anEntry   version, committedAt, rootNames, mutableNames, getMutable: (no
            getRootObject:, as in ProtoBase: open the version with snapshotAt:)
  aSnapshot or anEntry rootNamesAfter: aName, mutableNamesAfter: aName
                                            the sorted names strictly after aName (rc6
                                            iter_root_names(after=)); a transaction has
                                            neither
  aSnapshot registryFrom: aModuleDirectory
                                            the PBRegistry of the module list the
                                            version lists, nil for none; built at
                                            the first call and kept (rc6 parity
                                            phase 2, Task 6; see the method)
  aSnapshot registry                        registryFrom: the space's directory
  aSnapshot view: aRecord                   a PBObjectView: the record read
                                            through the registry (extensions.st)
  aSnapshot semanticSession                 a PBSemanticSession over the version
                                            (semsession.st), its catalog verified
                                            at its first use
  PBObjectSpace storage: s modules: anArray a space whose module directory holds
                                            the module classes anArray only
  aSpace moduleDirectory                    PBModuleDirectory image (every loaded
                                            PBModule subclass), or the classes
                                            storage:modules: was given; nothing is
                                            compiled until a build needs a module
  aSpace registries                         the space binding of each database's
                                            module list (a PBSpaceRegistries,
                                            binding.st; rc6 parity phase 2, Task 9a)
  aSpace reloadRegistry: aName              rebuilds the registry of the list the
                                            database lists now and binds it: the
                                            recovery from the mismatch
  aSpace fallbackRegistry                   the registry of a view that names no
                                            database: the space's one bound module
                                            set, nil for none
  aSpace view: aRecord                      a PBObjectView on the fallback registry

Every read goes to the storage's current root: there is no cache of roots. A
space without a coordinator whose SpaceRoot carries cluster_term was committed
by a cluster node and is PBNotSupportedError, like a directory holding
cluster/ (PBFileStorage path:). storage: refuses a storage in cluster mode and
storage:coordinator: one that is not (PBValidationError); close detaches the
node's tier from the coordinator and closes its acceptor log, and leaves the
coordinator running (proto_db: the caller owns it). snapshotAt:
checks that the version is one of this database: the name its entry or
snapshot records, and its origin (DatabaseRoot origin), must be this
database's, else PBReferenceError (ProtoBase Database._check_owned); a
reference (bytes) or its base64 text is decoded as proto_db's decode_ref does
(PBSnapshotRef), any other argument is PBReferenceError. PBDatabase >> newTransaction is in transactions.st."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/codec'.
Import from: 'protobase/avl'.
Import from: 'protobase/collections'.
Import from: 'protobase/records'.
Import from: 'protobase/roots'.
Import from: 'protobase/format'.
Import from: 'protobase/round'.
Import from: 'protobase/commitplan'.
Import from: 'protobase/cluster/tier'.
Import from: 'protobase/cluster/persister'.
Import from: 'protobase/modreg'.
Import from: 'protobase/extensions'.
Import from: 'protobase/binding'.

Object subclass: #_PBNameCheck.

"aName, a non-empty String; PBValidationError otherwise (ProtoBase _check_name)."
_PBNameCheck class >> check: aName what: aWhat
  ((aName isString and: [aName isSymbol not]) and: [aName notEmpty]) ifTrue: [^ aName].
  ^ PBValidationError signal: 'A ' , aWhat , ' name must be a non-empty String, not ' , aName printString.

"=== PBObjectSpace ============================================================"

Object subclass: #PBObjectSpace instanceVariableNames: 'storage lockTimeout closed runner coordinator tier permitTimeout persister moduleDirectory registries inRound verifyDelta commitTrace plant acceptPolicy fallbackMemo'.

PBObjectSpace class >> registerAtomClass: aClass
  ^ PBTypeRegistry register: aClass.

PBObjectSpace class >> defaultLockTimeout
  ^ 30000.

PBObjectSpace class >> storage: aStorage
  ^ self storage: aStorage lockTimeout: self defaultLockTimeout.

PBObjectSpace class >> storage: aStorage lockTimeout: milliseconds
  ^ self _storage: aStorage lockTimeout: milliseconds directory: PBModuleDirectory image.

"A space over aStorage (as storage:) whose module directory holds the module classes anArray only, not
 every loaded PBModule subclass (the role of proto_db's modules_mapping; PBModuleDirectory modules:)."
PBObjectSpace class >> storage: aStorage modules: anArray
  ^ self _storage: aStorage lockTimeout: self defaultLockTimeout directory: (PBModuleDirectory modules: anArray).

"A space over aStorage (as storage:) whose module directory is aModuleDirectory: PBModuleDirectory image, modules:,
 withAll:, or one of them allowing: an allowed set (rc6 ObjectSpace(modules_mapping=, modules_allowed=); phase 5,
 Task 7). A value that is not a PBModuleDirectory is PBValidationError."
PBObjectSpace class >> storage: aStorage directory: aModuleDirectory
  (aModuleDirectory isClassObject not and: [aModuleDirectory isKindOf: PBModuleDirectory]) ifFalse: [
    ^ PBValidationError signal: 'PBObjectSpace storage:directory: a PBModuleDirectory was expected, not '
      , aModuleDirectory printString].
  ^ self _storage: aStorage lockTimeout: self defaultLockTimeout directory: aModuleDirectory.

PBObjectSpace class >> _storage: aStorage lockTimeout: milliseconds directory: aModuleDirectory
  self _checkStorage: aStorage lockTimeout: milliseconds.
  ((aStorage respondsTo: #isClusterMode) and: [aStorage isClusterMode]) ifTrue: [
    ^ PBValidationError signal: 'PBObjectSpace storage: ' , aStorage printString
      , ' was opened in cluster mode (PBFileStorage clusterPath:): it is written only through a coordinator, PBObjectSpace storage:coordinator:'].
  ^ self basicNew _setStorage: aStorage lockTimeout: milliseconds coordinator: nil tier: nil permitTimeout: nil
    moduleDirectory: aModuleDirectory.

"A space of the cluster node aCoordinator (a started PBClusterCoordinator) over aClusterStorage,
 a storage opened in cluster mode (PBFileStorage clusterPath:, CC20), with the default lock
 timeout. The node's tier (PBSharedTier storage:nodeId:) is attached to the coordinator before
 the space is answered (proto_db ObjectSpace(coordinator=)); a refused attach closes the tier
 and is signalled. The caller owns the coordinator: close detaches it, never stops it. Its
 commits, the confirmation among them, wait for a write permission up to the coordinator's
 acquireTimeout (proto_db ObjectSpace(lock_timeout=None))."
PBObjectSpace class >> storage: aClusterStorage coordinator: aCoordinator
  ^ self _storage: aClusterStorage coordinator: aCoordinator lockTimeout: self defaultLockTimeout permitTimeout: nil.

"As storage:coordinator:, its commits, the confirmation among them, waiting for a write permission
 up to milliseconds instead (proto_db ObjectSpace(lock_timeout=), the bound of _run_round's
 permit and of its timeout's text)."
PBObjectSpace class >> storage: aClusterStorage coordinator: aCoordinator lockTimeout: milliseconds
  ^ self _storage: aClusterStorage coordinator: aCoordinator lockTimeout: milliseconds permitTimeout: milliseconds.

PBObjectSpace class >> _storage: aClusterStorage coordinator: aCoordinator lockTimeout: milliseconds permitTimeout: aBound
  | aTier ok directory |
  self _checkStorage: aClusterStorage lockTimeout: milliseconds.
  directory := PBModuleDirectory image.
  "A storage not in cluster mode is refused by PBSharedTier storage:nodeId: (PBValidationError)."
  (aCoordinator isKindOf: PBClusterCoordinator) ifFalse: [
    ^ PBValidationError signal: 'PBObjectSpace storage:coordinator: a PBClusterCoordinator was expected, not ' , aCoordinator printString].
  aTier := PBSharedTier storage: aClusterStorage nodeId: aCoordinator nodeId.
  ok := false.
  [(aCoordinator _attach: aTier) wait. ok := true] ensure: [ok ifFalse: [aTier close]].
  ^ (self basicNew _setStorage: aClusterStorage lockTimeout: milliseconds coordinator: aCoordinator tier: aTier
    permitTimeout: aBound moduleDirectory: directory) _startPersister.

PBObjectSpace class >> _checkStorage: aStorage lockTimeout: milliseconds
  (aStorage isNil or: [aStorage isClassObject]) ifTrue: [
    ^ PBValidationError signal: 'PBObjectSpace storage: a storage was expected, not ' , aStorage printString].
  ((milliseconds isKindOf: SmallInteger) and: [milliseconds > 0]) ifFalse: [
    ^ PBValidationError signal: 'PBObjectSpace: lockTimeout is a positive SmallInteger of milliseconds, not '
      , milliseconds printString].

PBObjectSpace >> _setStorage: aStorage lockTimeout: milliseconds coordinator: aCoordinator tier: aTier permitTimeout: aBound moduleDirectory: aModuleDirectory
  "Runs once, on a fresh instance."
  storage isNil ifFalse: [^ PBUserError signal: 'PBObjectSpace is initialised once'].
  storage := aStorage.
  moduleDirectory := aModuleDirectory.
  registries := PBSpaceRegistries space: self.
  lockTimeout := milliseconds.
  permitTimeout := aBound.
  coordinator := aCoordinator.
  tier := aTier.
  closed := Atom on: false.
  "The test seams of the commit protocol (pre-flight F14: per space, never process-wide): the round
   flag the round runner keeps (P4-14, PBRoundRunner >> _inRound), the delta verification
   (PBDatabase >> verifyDelta:), the commit trace (_traceCommits:) and the planted defect of the
   serializability checker (_plant:, phase 4 Task 16), each off by default."
  inRound := Atom on: false.
  verifyDelta := Atom on: false.
  commitTrace := Atom on: nil.
  plant := Atom on: nil.
  "{ the acceptance policy of the space's statements (acceptPolicy:, nil: the default). whether a transaction of the
   space has begun (_transactionBegins) }: one value, so the policy is set before the first transaction or not at
   all, whatever the interleaving. Phase 5, Task 13."
  acceptPolicy := Atom on: { nil. false }.
  "{ the pointer of the space root. the fallback's database names. their snapshots } of the last _fallbackSnapshots,
   so a lookup over an unchanged space reuses them (ledger line 222); a value, swapped whole."
  fallbackMemo := Atom on: nil.
  runner := self _newRunner.
  persister := aCoordinator isNil ifTrue: [nil] ifFalse: [self _newPersister].
  ^ self.

"The persister of a space with a coordinator (cluster/persister.st), made once by the
 initialiser: its writer is the space's round runner, the actor that makes every write of the
 storage. A seam: a test subclass answers a subclass of PBPersister."
PBObjectSpace >> _newPersister
  ^ PBPersister tier: tier coordinator: coordinator writer: runner.

"Starts the persister (proto_db attach starts it); answers self."
PBObjectSpace >> _startPersister
  persister start.

"The persister, nil without a coordinator."
PBObjectSpace >> _persister
  ^ persister.

"The persister's counters (proto_db coordinator.persister.stats()): a fresh Dictionary of
 cycles, roots_written, roots_behind, roots_busy, errors, refreshes, persisted_epoch and
 last_error; nil for a space without a coordinator, which has no persister (review M2)."
PBObjectSpace >> persisterStats
  ^ persister isNil ifTrue: [nil] ifFalse: [persister stats].

"The space's round runner (an actor proxy), made once by the initialiser. A
 seam: a test subclass answers a runner over its own publisher
 (PBRoundRunner space:publisher:)."
PBObjectSpace >> _newRunner
  ^ PBRoundRunner space: self.

"The cluster round of the runner (a space with a coordinator), over aPublisher, posting its
 answers to the runner's proxy in aCell. A seam: a test subclass answers a subclass of
 PBClusterRound."
PBObjectSpace >> _newClusterRound: aPublisher proxy: aCell
  ^ PBClusterRound space: self publisher: aPublisher proxy: aCell.

"The node's tier (a PBSharedTier), nil without a coordinator."
PBObjectSpace >> _tier
  ^ tier.

"Database.run's held retry for aCaller is not coming (cluster/round.st PBDropKept); nothing
 without a coordinator. Posted, never waited."
PBObjectSpace >> _dropKept: aCaller
  coordinator isNil ifTrue: [^ self].
  closed value ifTrue: [^ self].
  runner dropKept: aCaller.

"Set the acceptance policy of the space's statements (rc6 ObjectSpace(accept_policy=), transactions.py:2497, run by
 semantic/statements.py:1663 run_accept_policy when a statement's status changes: an acceptance, a replacement, a
 retraction; spec section 4.8, D74; phase 5, Task 13): aBlock is user code, a block of two arguments (the statement
 and the attribution, copies, the attribution nil when the commit declares none) answering true to accept; anything
 else refuses the status change (PBValidationError 'the acceptance policy refuses this statement'). It runs outside
 every lock and never under the space root (PBStatements runAcceptPolicy:statement:attribution:). rc6 takes the
 policy with the space; protoBaseST sets it once, before the space's first transaction begins (deviation G11): a
 policy set while transactions run would decide some of their changes and not others. Refused (PBValidationError)
 when aBlock is not a block of two arguments (rc6's text), when a transaction of the space has begun, and when a
 policy was set already. The default (none set) is PBStatements defaultAcceptPolicy: a commit attributed to someone
 acting for themselves."
PBObjectSpace >> acceptPolicy: aBlock
  self _checkOpen.
  PBSemanticWriteGate check: #acceptPolicy.
  (aBlock isClassObject not and: [aBlock isKindOf: BlockClosure]) ifTrue: [
    aBlock numArgs = 2 ifFalse: [
      ^ PBValidationError signal: 'accept_policy must be a callable (statement, attribution) -> bool, not a block of '
        , aBlock numArgs printString , (aBlock numArgs = 1 ifTrue: [' argument'] ifFalse: [' arguments'])]].
  (aBlock isClassObject not and: [aBlock isKindOf: BlockClosure]) ifFalse: [
    ^ PBValidationError signal: 'accept_policy must be a callable (statement, attribution) -> bool, not '
      , (PBCatalogModel pyTypeName: aBlock)].
  [| current |
   current := acceptPolicy value.
   current last ifTrue: [
     ^ PBValidationError signal: 'The acceptance policy is set before the space''s first transaction (rc6 takes it '
       , 'with the space: ObjectSpace(accept_policy=))'].
   current first notNil ifTrue: [^ PBValidationError signal: 'The acceptance policy of the space is set once'].
   acceptPolicy value: { aBlock. false } ifCurrent: current] whileFalse.
  ^ self.

"The acceptance policy of the space's statements: the one acceptPolicy: set, else PBStatements defaultAcceptPolicy."
PBObjectSpace >> acceptPolicy
  ^ acceptPolicy value first ifNil: [PBStatements defaultAcceptPolicy].

"A transaction of the space begins (PBTransaction class >> _on:attribution:): from now on the acceptance policy is
 fixed. Write-once, by compare-and-set from false."
PBObjectSpace >> _transactionBegins
  acceptPolicy value last ifTrue: [^ self].
  acceptPolicy swap: [:current | current last ifTrue: [current] ifFalse: [{ current first. true }]].

"The PBModuleDirectory the space's readers build their registries from: PBModuleDirectory image, or the
 module classes storage:modules: was given; made once, when the space is made, and compiling nothing then:
 a module class is compiled, and refused, only when a build needs its module name (decision P2-2), and the
 image's directory finds a class loaded later (rc6 parity phase 2, Task 9)."
PBObjectSpace >> moduleDirectory
  ^ moduleDirectory.

"The space binding of each database's module list (a PBSpaceRegistries, binding.st), made once by the
 initialiser: per space, never per process (decision P2-17). Opening the space binds and builds nothing; the
 first transaction of a database binds it (decision P2-2)."
PBObjectSpace >> registries
  ^ registries.

"Rebuilds the registry of the module list the database aName lists now, from the space's module directory,
 and binds the database to it in this space (proto_db ObjectSpace.reload_registry): the explicit rebuild the
 mismatch names, since a mismatch is never rebuilt automatically. The build is fresh; there is no process
 cache to invalidate (decision P2-13), so a later transaction on that list resolves with the registry
 answered here. Transactions that started before keep the registry they had. The list is adopted, and the
 database is rebound to it even when its version orders below the bound one, unless a binding of a newer
 version appeared meanwhile (PBSpaceRegistries >> reload:). Answers the registry, or nil when the database
 lists no modules. A name that is not a non-empty String, or a database that does not exist, is
 PBValidationError; a listed module this image has no Smalltalk version of is PBNotSupportedError 'Database
 <db> lists modules this process cannot load: ...' (nothing is rebound)."
PBObjectSpace >> reloadRegistry: aName
  _PBNameCheck check: aName what: 'database'.
  self _checkOpen.
  ^ registries reload: aName.

"The registry of a view that names no database (view:; proto_db _SpaceRegistries.fallback): the one distinct
 non-empty module set the space's databases are bound to (a database listing no modules is ignored; two
 orders of one set are one), the most recent binding's registry; nil when none is bound. A database whose
 transaction saw another list than its binding's is the mismatch (PBValidationError); several sets are
 PBUserError (PBSpaceRegistries >> fallback)."
PBObjectSpace >> fallbackRegistry
  ^ registries fallback.

"aRecord seen through the fallback registry (a PBObjectView): Python's loaded object resolved outside any
 reader block. The registry is asked for at the first lookup that needs it, never here."
PBObjectSpace >> view: aRecord
  ^ PBObjectView record: aRecord reader: self.

"The registry a view made by the space reads through (the reader protocol of PBObjectView)."
PBObjectSpace >> _readerRegistry
  ^ self fallbackRegistry.

"The snapshots of the current versions of the databases bound to the fallback's module set, the fallback
 registry's own first (PBSpaceRegistries >> fallbackDatabaseNames): the versions whose catalogs a view the space
 makes reads for an entity record's implicit parents (decision P5-16, G4; PBObjectView >> _verifiedModels), as
 rc6's record classes are built for the data types of every version the process reads. The space root is read once
 per call, and the snapshots are kept while it and the names are unchanged (ledger line 222: before, every lookup
 opened every bound database). Two catalogs that declare one data type: the first in this order decides, the
 fallback registry's own database first (PBObjectView >> _verifiedModels: the first that describes the type)."
PBObjectSpace >> _fallbackSnapshots
  | record names memo spaceRoot snapshots |
  record := self _snapshotRecord.
  names := registries fallbackDatabaseNames.
  memo := fallbackMemo value.
  (memo notNil and: [(memo at: 1) = (record isNil ifTrue: [nil] ifFalse: [record pointer]) and: [(memo at: 2) = names]])
    ifTrue: [^ memo at: 3].
  spaceRoot := self _spaceRootAt: record.
  snapshots := names collect: [:name | | root |
    _PBNameCheck check: name what: 'database'.
    root := self _databaseRootNamed: name in: spaceRoot.
    root isNil ifTrue: [^ PBValidationError signal: 'Database ' , (PBCodec repr: name) , ' does not exist'].
    PBSnapshot basicNew _setRoot: root database: (PBDatabase basicNew _setSpace: self name: name)].
  fallbackMemo swap: [:old | { record isNil ifTrue: [nil] ifFalse: [record pointer]. names. snapshots }].
  ^ snapshots.

"What decides the registry of a view made by the space, compared by PBObjectView >> = without building it:
 the space itself, since its fallback changes with the bindings (two views of one space are equal when their
 records are)."
PBObjectSpace >> _registryKey
  ^ { self }.

"The cluster coordinator of the space, nil for a space opened without one (proto_db coordinator)."
PBObjectSpace >> coordinator
  ^ coordinator.

PBObjectSpace >> storage
  ^ storage.

"Milliseconds a commit waits for the root lock."
PBObjectSpace >> lockTimeout
  ^ lockTimeout.

"Milliseconds a cluster commit waits for a write permission (the lockTimeout given to
 storage:coordinator:lockTimeout:), nil for the coordinator's acquireTimeout (storage:coordinator:,
 proto_db lock_timeout None); nil without a coordinator."
PBObjectSpace >> _permitTimeout
  ^ permitTimeout.

PBObjectSpace >> isClosed
  ^ closed value.

"The first wait between two attempts to take the root lock, and the longest,
 in milliseconds: the round runner's (PBRoundRunner firstLockDelay and
 longestLockDelay; proto_db FileStorage._acquire_process_lock: 0.001 s
 doubling up to 0.05 s)."
PBObjectSpace class >> firstLockDelay
  ^ PBRoundRunner firstLockDelay.

PBObjectSpace class >> longestLockDelay
  ^ PBRoundRunner longestLockDelay.

"The deadline of a commit queued now: lockTimeout milliseconds later on the
 monotonic clock, in microseconds (CC10: each queued commit keeps its own
 deadline from the moment it was queued)."
PBObjectSpace >> _deadline
  ^ Time microsecondClockValue + (lockTimeout * 1000).

"Queues anEntry (a PBCommitEntry) on the space's round runner and waits for
 its outcome: true when published; the entry's error otherwise
 (PBTimeoutError when the root lock was not taken by its deadline). A space.root
 of any readable version is written (phase 4, Task 17: the refusal of versions 5
 to 8, P4-53, is lifted; the publisher marks every root it publishes, PBFormat
 rootVersionOver:). A cluster node reads the committed root, never space.root,
 per commit (proto_db current_root; tests/unit/cluster_reads.st counts the
 storage reads); its round marks every root it builds the same way
 (PBClusterRound >> _build:, phase 4 Task 19). The
 runner owns the lock retry and never waits (round.st, CC10); this wait is
 the caller's only one. Inside an actor it is nested in blocks
 (PBTransaction >> commit), so it blocks the caller's worker, which helps
 other actors meanwhile. A failure of the enqueue itself rejects the entry's
 Future, so this wait always ends."
PBObjectSpace >> _commitEntry: anEntry
  (runner enqueue: anEntry) catch: [:e | anEntry future rejectWith: e].
  ^ anEntry future wait.

"The last published root a commit's pre-pass validates against (R0; rc6 _published_record), for
 aTransaction: the storage's root record, nil for an empty space. A space with a coordinator answers the
 newest committed root this node knows (rc6 coordinator.current_root(): _committedRecord, recovered from the
 peers or read from the persisted root when the node knows none), without the confirmation a new
 transaction's snapshot may run: the pre-pass reads it outside the write permission, and a read that fails
 there with PBUnexpectedError makes the commit validate fully under the permission (PBTransaction >>
 _prepassUnavailable:). A seam: a test subclass answers another record (the transaction's snapshot: rc6
 tests/support/stale_prepass.py; the pre-pass's read alone has its own seam, _prepassRecordFor:)."
PBObjectSpace >> _publishedRecordFor: aTransaction
  coordinator isNil ifFalse: [
    self _checkOpen.
    ^ self _committedRecord].
  ^ storage readRoot.

"The record a pre-pass reads as R0 (PBTransaction >> _prepass:): the published one, _publishedRecordFor:. A seam of
 its own (fix wave, ledger line 303): rc6 tests/support/stale_prepass.py stales this first read of a pre-pass only,
 never the catch-up rounds' re-reads nor the reads of the declarations and items compiled outside the root."
PBObjectSpace >> _prepassRecordFor: aTransaction
  ^ self _publishedRecordFor: aTransaction.

"--- the test seams of the commit protocol (pre-flight F14, P4-14; each an Atom of this space) ---"

"The Atom of the round flag: true while the round runner runs a round (its own copy of this Atom,
 PBRoundRunner >> _inRound, P4-14); read here by a test, which cannot wait on the runner's proxy from
 inside a round."
PBObjectSpace >> _roundFlag
  ^ inRound.

"Whether the round runner is in a round now (P4-14)."
PBObjectSpace >> _inRound
  ^ inRound value.

"Turns the verification of every delta validation against the full one on or off (rc6 _VERIFY_DELTA,
 for this space only; PBTransaction >> _deltaCheck:on:)."
PBObjectSpace >> _verifyDelta: aBoolean
  (aBoolean == true or: [aBoolean == false]) ifFalse: [
    ^ PBValidationError signal: 'verifyDelta: takes a Boolean, not ' , aBoolean printString].
  verifyDelta swap: [:old | aBoolean].

PBObjectSpace >> _verifiesDelta
  ^ verifyDelta value.

"The defects a test plants in this space's commits, to show that the serializability checker and the
 delta equivalence fail when the engine is wrong (rc6 tests/support/plant_defects.py: each plant must make
 its target test fail; phase 4 Task 16, pre-flight F14: per space, never process-wide). aPlantOrNil: nil
 (no plant, the default), or one of
   { #unrecorded. aKind }    the read log never records a unit of kind aKind (#range: a range): the read
                             or write it stood for is not validated at commit (a lost update, a stale read);
   { #lostIntentions }       a linked write reapplied on a newer collection publishes that collection as
                             it is: the transaction's intentions are dropped;
   { #deltaBlind. aKind }    a conflict the delta validation finds on a unit of kind aKind (#range: a
                             range) is dropped, as if the diff had missed the change.
 Anything else is PBValidationError. Read by PBTransaction >> _plants:kind:."
PBObjectSpace >> _plant: aPlantOrNil
  | kinds |
  kinds := #(#root #rootPresence #rootNames #cell #cellNames #key #whole #element #count #records #position
    #indexGroup #indexDefs #range).
  (aPlantOrNil isNil
    or: [(aPlantOrNil isArray and: [aPlantOrNil size = 1 and: [aPlantOrNil first == #lostIntentions]])
    or: [aPlantOrNil isArray and: [aPlantOrNil size = 2
      and: [(#(#unrecorded #deltaBlind) includes: aPlantOrNil first) and: [kinds includes: aPlantOrNil last]]]]])
    ifFalse: [^ PBValidationError signal: '_plant: takes nil, { #unrecorded. aKind }, { #lostIntentions } or '
      , '{ #deltaBlind. aKind }, not ' , aPlantOrNil printString].
  plant swap: [:old | aPlantOrNil].

"The defect planted in this space (_plant:), nil for none."
PBObjectSpace >> _planted
  ^ plant value.

"Starts (true: an empty trace) or stops (false) the trace of this space's commits: the events of the
 pre-pass and of the build (#prepass, #candidate, #full, #delta, #verified, #reapplied with whether the
 root was held, #compared with the unit a violation method compared under the root), in order."
PBObjectSpace >> _traceCommits: aBoolean
  commitTrace swap: [:old | aBoolean ifTrue: [#()] ifFalse: [nil]].

"The events traced since _traceCommits: true (an Array), nil when the trace is off."
PBObjectSpace >> _commitTrace
  ^ commitTrace value.

"Whether the commit trace is on (_traceCommits: true). Every engine site that traces an event asks it first,
 so that with the trace off no event is built and PBRootHeld isHeld is not evaluated (T13)."
PBObjectSpace >> isTracingCommits
  ^ commitTrace value notNil.

"Appends anEvent to the trace, when the trace is on. The engine's sites send it only when isTracingCommits
 answers true; the test here covers a trace stopped between the two."
PBObjectSpace >> _traceCommit: anEvent
  commitTrace value isNil ifTrue: [^ self].
  commitTrace swap: [:events | events isNil ifTrue: [nil] ifFalse: [events copyWith: anEvent]].

"Traces a reapplication by aTransaction, with whether the space root was held (rc6 test_prepass counts
 the reapplications made with and without it)."
PBObjectSpace >> _traceReapplication: aTransaction
  self isTracingCommits ifFalse: [^ self].
  self _traceCommit: { #reapplied. aTransaction. PBRootHeld isHeld }.

"Traces the comparison of aUnit under the root (rc6 test_delta_validation_cost_independent_of_read_set
 counts the violation calls made while the root is held)."
PBObjectSpace >> _traceComparison: aUnit
  self isTracingCommits ifFalse: [^ self].
  PBRootHeld isHeld ifTrue: [self _traceCommit: { #compared. aUnit }].

PBObjectSpace >> _checkOpen
  closed value ifTrue: [^ PBClosedError signal: 'PBObjectSpace is closed'].

"The PBSpaceRoot the storage's root record points to now, or nil (an empty
 space)."
PBObjectSpace >> _currentSpaceRoot
  ^ self _spaceRootAt: self _snapshotRecord.

"The root record a new transaction starts from (a PBRootRecord), or nil for an
 empty space (proto_db _snapshot_record and _read_storage_root). Without
 a coordinator, the storage's current root. With one, the newest committed
 root this node knows (the coordinator's committedRoot; when it knows none,
 the peers' recovered root, else the persisted root: _committedRecord), after a
 confirmation when the node needs one: on the first snapshot after the attach,
 and on any snapshot after forceRejoin on a survivor asked for one again, since
 needsConfirmation is read on every snapshot (L18; Task 16, review I2)."
PBObjectSpace >> _snapshotRecord
  self _checkOpen.
  coordinator isNil ifTrue: [^ storage readRoot].
  coordinator needsConfirmation ifTrue: [self _confirm].
  ^ self _committedRecord.

"The confirmation (proto_db _read_storage_root): the coordinator records that it started
 (_confirmed, one attempt per attach, as proto_db's confirmed() before the commit), then a commit
 that writes nothing goes through the round runner (PBCommitEntry confirmationDeadline:): it
 obtains a write permission and, when the base the lease names is not the committed root this
 node knows, commits it first (proto_db _commit_base), so the node learns the newest root a
 majority committed, also those made while it was down. A PBTimeoutError, PBConflictError or
 PBOutcomeUnknownError of it is written to stderr (_warn:) and the read goes on from the committed
 root this node knows: its logged one keeps reads from going backwards across a crash, and an
 older committed root is still a committed state, never a wrong one. So is a PBNotSupportedError:
 the base commit is a write, refused on a node whose writes are refused (a space.root or a segment of
 a version above 8 that the persister found, PBClusterRound >> _build:), and a read never depends on it
 (tests/unit/cluster_reads_refused.st).
 Any other error (the space or the node closed, the node fenced) is signalled."
PBObjectSpace >> _confirm
  coordinator _confirmed wait.
  [self _commitEntry: (PBCommitEntry confirmationDeadline: self _deadline)]
    on: PBTimeoutError, PBConflictError, PBOutcomeUnknownError, PBNotSupportedError
    do: [:e | self _warn: 'Confirming the committed root under the cluster lease failed: ' , e class name , ': '
      , (e messageText ifNil: ['(no message)']). e return: nil].

"The record of the newest committed root this node knows (proto_db current_root), nil for the
 empty space. When the node knows none (a node that never learnt one, or one that forgot it: a
 log whose committed entry was lost, forceRejoin on a survivor, its confirmation in progress or
 failed), it recovers it from the peers first (PBClusterCoordinator >> _recover: the highest
 committed root a majority of witnesses reports, published to the readers before the recovery
 answers); a PBConflictError of the recovery is written to stderr (_inform:) and only then, if
 the node still knows none, the persisted root is read and taken as committed
 (_observePersisted:from:: the empty space too, so the next snapshot neither recovers nor reads
 the storage again). A fenced node's recovery is refused at once (PBUnexpectedError); it reads
 the persisted root too, as proto_db's fenced node, whose recovery query goes unanswered and ends
 in ProtoConflictError. A persisted root read but not learnt (the tier detached meanwhile, or a
 fence that landed before the acceptor learnt it: a fenced acceptor learns nothing) is answered
 as it was read, never as the empty space (review M5)."
PBObjectSpace >> _committedRecord
  | root persisted |
  root := coordinator committedRoot.
  root isNil ifTrue: [
    [coordinator _recover wait]
      on: PBConflictError, PBUnexpectedError
      do: [:e |
        ((e isKindOf: PBUnexpectedError) and: [coordinator isFenced not]) ifTrue: [e pass].
        self _inform: 'Node ' , coordinator nodeId , ': recovery from the peers failed ('
          , (e messageText ifNil: ['(no message)']) , '); reading the persisted root'.
        e return: nil].
    root := coordinator committedRoot].
  root isNil ifTrue: [
    persisted := tier readPersisted.
    (coordinator _observePersisted: persisted from: tier) wait.
    root := coordinator committedRoot.
    "Read but not learnt (the tier detached meanwhile, or the node fenced before its acceptor
     learnt it): the persisted root is still a committed root, never the empty space (review M5)."
    (root isNil and: [persisted notNil]) ifTrue: [^ persisted record]].
  root isNil ifTrue: [^ nil].
  ^ root record.

"aString on stderr, prefixed with the space; never signals (proto_db logger.warning)."
PBObjectSpace >> _warn: aString
  [Stdio stderr nextPutAll: self printString , ': ' , aString; lf; flush] on: Error do: [:e | nil].

"aString on stderr, prefixed with the space; never signals (proto_db logger.info)."
PBObjectSpace >> _inform: aString
  [Stdio stderr nextPutAll: self printString , ': ' , aString; lf; flush] on: Error do: [:e | nil].

"The epoch of the newest root this node knows persisted in space.root (proto_db persisted_epoch:
 the persister's), 0 when none; without a coordinator, committedEpoch (every commit is persisted
 when it returns)."
PBObjectSpace >> persistedEpoch
  self _checkOpen.
  coordinator isNil ifTrue: [^ self committedEpoch].
  ^ persister persistedEpoch.

"Waits until every commit this node knows is persisted in space.root (proto_db sync): nil once
 the persisted root orders at or above the newest committed root this node knows, so that
 persistedEpoch >= committedEpoch; PBTimeoutError after milliseconds (a SmallInteger >= 0, or nil
 for no deadline); PBUnexpectedError at once when the persister failed. Nil at once when the node
 knows no committed root, and without a coordinator (commits are persisted when they return).
 A durability barrier, not a visibility barrier: it says nothing about commits this node has not
 learnt yet. A commit another member acknowledged reaches this node asynchronously, so a
 transaction started right after sync: can still miss it. To read every commit acknowledged
 anywhere before the read starts, commit on this node first something that writes (a run: that
 sets a root, such as '_read_barrier') and start the read after it returns normally: a commit
 that writes nothing, or one that ends in an error, is no barrier."
PBObjectSpace >> sync: milliseconds
  | root |
  (milliseconds isNil or: [(milliseconds isKindOf: SmallInteger) and: [milliseconds >= 0]]) ifFalse: [
    ^ PBValidationError signal: 'sync: takes milliseconds, a SmallInteger >= 0, or nil, not ' , milliseconds printString].
  self _checkOpen.
  coordinator isNil ifTrue: [^ nil].
  root := coordinator committedRoot.
  root isNil ifTrue: [^ nil].
  (persister waitFor: root within: milliseconds) wait.
  ^ nil.

"The epoch of the newest committed root this node knows (proto_db committed_epoch), 0 when none;
 without a coordinator, the storage's root epoch (0 for an empty space). It never goes backwards,
 forceRejoin on a survivor aside (PBClusterCoordinator >> committedRoot)."
PBObjectSpace >> committedEpoch
  | record |
  self _checkOpen.
  coordinator isNil ifFalse: [^ coordinator committedEpoch].
  record := storage readRoot.
  ^ record isNil ifTrue: [0] ifFalse: [record epoch].

"The PBSpaceRoot aRootRecord points to, nil for nil. A space root committed by
 a cluster node is PBNotSupportedError, unless the space has a coordinator."
PBObjectSpace >> _spaceRootAt: aRootRecord
  | record root |
  record := aRootRecord.
  record isNil ifTrue: [^ nil].
  root := PBTypeRegistry unloadedAtomFor: (PBTypeRegistry aliasOf: PBSpaceRoot typeName)
    at: record pointer storage: storage.
  (coordinator isNil and: [root clusterTerm notNil]) ifTrue: [
    ^ PBNotSupportedError signal: 'PBObjectSpace: the space root at ' , record pointer printString
      , ' was committed by a cluster node (cluster_term ' , root clusterTerm printString
      , '): it is read only by a cluster node, PBObjectSpace storage:coordinator:'].
  ^ root.

"The current PBDatabaseRoot of the database aName, or nil."
PBObjectSpace >> _databaseRootNamed: aName
  ^ self _databaseRootNamed: aName in: self _currentSpaceRoot.

"The PBDatabaseRoot of the database aName in aSpaceRoot (nil: an empty
 space), or nil."
PBObjectSpace >> _databaseRootNamed: aName in: aSpaceRoot
  | found |
  aSpaceRoot isNil ifTrue: [^ nil].
  found := aSpaceRoot databases getAt: aName.
  ^ _PBTree node: found kind: PBDatabaseRoot in: aSpaceRoot databases.

PBObjectSpace >> listDatabases
  | root |
  root := self _currentSpaceRoot.
  root isNil ifTrue: [^ #()].
  ^ _PBNames sorted: root databases keys.

"Creates the database aName and answers it (ProtoBase new_database): the
 round runner commits its version 0 (a PBCommitEntry createDatabase:,
 PBPublisher >> _newDatabase:on:). An existing name is PBValidationError."
PBObjectSpace >> newDatabase: aName
  _PBNameCheck check: aName what: 'database'.
  self _checkOpen.
  self _commitEntry: (PBCommitEntry createDatabase: aName deadline: self _deadline).
  ^ PBDatabase basicNew _setSpace: self name: aName.

PBObjectSpace >> openDatabase: aName
  _PBNameCheck check: aName what: 'database'.
  (self _databaseRootNamed: aName) isNil ifTrue: [
    ^ PBValidationError signal: 'Database ' , (PBCodec repr: aName) , ' does not exist'].
  ^ PBDatabase basicNew _setSpace: self name: aName.

"Closes the space and its storage. Idempotent. With a coordinator, its cluster
 round is closed first (every commit in it settled: PBClosedError when nothing
 of it left the node, PBOutcomeUnknownError once its root's replicate left),
 then its persister is stopped (a sync: waiting fails with PBTimeoutError; a
 write in flight finishes first, proto_db detach stops the persister), then its tier is detached and the node's acceptor log closed (proto_db close); the
 coordinator keeps running. The storage is closed by the round runner, after a
 round of the commits queued before (store.st: a close never interrupts a
 publish)."
PBObjectSpace >> close
  (closed value: true ifCurrent: false) ifFalse: [^ self].
  [[[coordinator isNil ifFalse: [runner closeRound wait]]
      ensure: [persister isNil ifFalse: [persister stop wait]]]
     ensure: [tier isNil ifFalse: [[(coordinator _detach: tier) wait] ensure: [tier close]]]]
    ensure: [runner closeStorage wait].

PBObjectSpace >> printOn: aStream
  aStream nextPutAll: 'PBObjectSpace('; print: storage; nextPut: $).

"=== PBSnapshotRef ============================================================"

"A reference to a version of a database as bytes (proto_db query/pager.py encode_ref and decode_ref):
 the msgpack map {v: 1, kind, db, origin, root: [segment (16 bytes), offset]} in that key order, plus
 any extra field of a pager token (decoded here and its atoms loaded, not made: protoBaseST makes no pager token, IQ7).
   PBSnapshotRef encodeKind: 'snapshot' database: aName root: aPointer origin: aByteArrayOrNil   the bytes
   PBSnapshotRef decode: aByteArray loadingWith: aSpace   a Dictionary kind, db, origin (a ByteArray or nil),
        root (a PBAtomPointer) and the extra fields; PBReferenceError, with proto_db's texts, when malformed
   PBSnapshotRef bytesOf: aByteArrayOrText   the bytes of a reference or of its base64 text
        (proto_db _ref_bytes: not base64 is PBReferenceError)"
Object subclass: #PBSnapshotRef.

PBSnapshotRef class >> version
  ^ 1.

PBSnapshotRef class >> encodeKind: aKind database: aName root: aPointer origin: anOrigin
  ^ MessagePack encode: (MessagePackMap withAll: {
    'v' -> self version. 'kind' -> aKind. 'db' -> aName. 'origin' -> anOrigin.
    'root' -> { aPointer segmentBytes. aPointer offset } }).

PBSnapshotRef class >> bytesOf: aReference
  (aReference isString and: [aReference isSymbol not]) ifFalse: [^ aReference].
  ^ self decodeBase64: aReference.

"The bytes of the base64 text aText, as CPython's base64.b64decode(aText, validate=True) decodes it (proto_db
 _ref_bytes): the alphabet A-Z a-z 0-9 + / with at most two = at the end, no other character (a line break
 included), a data length of 0, 2 or 3 modulo 4 completed by exactly 0, 2 or 1 padding characters, the pad bits
 of the last group ignored. Anything else is PBReferenceError 'Malformed snapshot reference: text that is not
 base64'."
PBSnapshotRef class >> decodeBase64: aText
  | alphabet data pads bits count out last |
  alphabet := 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'.
  data := OrderedCollection new.
  pads := 0.
  aText do: [:ch |
    | index |
    index := ch = $= ifTrue: [0] ifFalse: [alphabet indexOf: ch].
    (index = 0 and: [ch ~= $=]) ifTrue: [^ self _notBase64].
    ch = $=
      ifTrue: [pads := pads + 1]
      ifFalse: [
        pads > 0 ifTrue: [^ self _notBase64].
        data add: index - 1]].
  ((data size \\ 4 = 0 and: [pads = 0]) or: [
    (data size \\ 4 = 2 and: [pads = 2]) or: [data size \\ 4 = 3 and: [pads = 1]]]) ifFalse: [^ self _notBase64].
  out := OrderedCollection new.
  bits := 0.
  count := 0.
  data do: [:v |
    bits := (bits bitShift: 6) + v.
    count := count + 6.
    count >= 8 ifTrue: [
      count := count - 8.
      last := bits bitShift: count negated.
      out add: last.
      bits := bits bitAnd: (1 bitShift: count) - 1]].
  ^ ByteArray withAll: out.

PBSnapshotRef class >> _notBase64
  ^ PBReferenceError signal: 'Malformed snapshot reference: text that is not base64'.

"proto_db _probe_atoms (query/pager.py): loads every atom a decoded extra field names, so a forged or
 dangling reference fails here as a client error: the value itself if it is an atom, the keys and values
 of a map, the elements of a list or a tuple (proto_db decodes them as FrozenDict, a dict, FrozenList, a
 list, and tuple, the three kinds its probe descends into), at any depth. A map is always the decoded
 '@map' form, a PBFrozenDict: a bare msgpack map is no value, and PBCodec fromWire:resolver: refuses it
 (PBCorruptionError), as proto_db's decoder does."
PBSnapshotRef class >> _probeAtoms: aValue
  | stack item |
  stack := OrderedCollection with: aValue.
  [stack isEmpty] whileFalse: [
    item := stack removeLast.
    (item isKindOf: PBAtom) ifTrue: [item _loaded].
    (item isKindOf: PBFrozenDict) ifTrue: [item keysAndValuesDo: [:k :v | stack add: k; add: v]].
    ((item isKindOf: PBFrozenList) or: [item isKindOf: PBTuple]) ifTrue: [item do: [:each | stack add: each]]].

"Whether aValue is a reference version decode_ref accepts: its test is Python's body.get('v') != REF_VERSION,
 and in Python 1 == 1.0 == True, so 1, 1.0 and true are all version 1."
PBSnapshotRef class >> _isVersion: aValue
  aValue == true ifTrue: [^ self version = 1].
  ^ aValue isNumber and: [aValue = self version].

PBSnapshotRef class >> decode: aReference loadingWith: aSpace
  | body map root origin out names |
  (aReference isKindOf: ByteArray) ifFalse: [
    ^ PBReferenceError signal: 'A snapshot reference is bytes, not ' , aReference class name].
  "strictKeys: true is msgpack-python's default strict_map_key, which decode_ref keeps: a map key that is not
   a str or a bin anywhere in the reference refuses the whole reference here, before any field is read."
  body := [MessagePack decodeOrdered: aReference strictKeys: true]
    on: Error do: [:e |
      (e isKindOf: MessageNotUnderstood) ifTrue: [e pass].
      ^ PBReferenceError signal: 'Malformed snapshot reference: ' , e class name].
  (body isKindOf: MessagePackMap) ifFalse: [
    ^ PBReferenceError signal: 'Malformed snapshot reference (unknown version or kind)'].
  map := Dictionary new.
  body associations do: [:a | map at: a key put: a value].
  ((self _isVersion: (map at: 'v' ifAbsent: [nil])) and: [
    #('snapshot' 'pager') includes: (map at: 'kind' ifAbsent: [nil])]) ifFalse: [
    ^ PBReferenceError signal: 'Malformed snapshot reference (unknown version or kind)'].
  root := map at: 'root' ifAbsent: [nil].
  origin := map at: 'origin' ifAbsent: [nil].
  (((map at: 'db' ifAbsent: [nil]) isString and: [(map at: 'db') isSymbol not])
    and: [(root isKindOf: Array) and: [root size = 2
      and: [(root first isKindOf: ByteArray) and: [root first size = 16
        and: [root last isInteger and: [root last >= 0
          and: [origin isNil or: [(origin isKindOf: ByteArray) and: [origin size = 16]]]]]]]]]) ifFalse: [
    ^ PBReferenceError signal: 'Malformed snapshot reference (database, identity or root)'].
  out := Dictionary new.
  out at: 'kind' put: (map at: 'kind'); at: 'db' put: (map at: 'db'); at: 'origin' put: origin;
    at: 'root' put: (PBAtomPointer segment: root first offset: root last).
  "As decode_ref's body.items() over the dict msgpack-python builds: each distinct name once, at the place it first
   appears in the wire (decodeOrdered: keeps it), with the last value given for it (map, built in wire order). Of
   two malformed fields, the first is named; a duplicated field is decoded once, its last value."
  names := OrderedCollection new.
  body associations do: [:assoc | (names includes: assoc key) ifFalse: [names add: assoc key]].
  names do: [:name |
    | value |
    value := map at: name.
    (#('v' 'kind' 'db' 'origin' 'root') includes: name) ifFalse: [
      out at: name put: ([| decoded |
          decoded := PBCodec fromWire: value resolver: (_PBLoadResolver storage: aSpace storage chain: #()).
          self _probeAtoms: decoded.
          decoded]
        on: Error do: [:e |
          (e isKindOf: MessageNotUnderstood) ifTrue: [e pass].
          ^ PBReferenceError signal: 'Malformed snapshot reference (field ' , (PBCodec repr: name) , ': '
            , e class name , ')'])]].
  ^ out.

"=== PBDatabase ==============================================================="

"A handle on a named database of a space: cheap and stateless, as ProtoBase's."
Object subclass: #PBDatabase instanceVariableNames: 'space dbName'.

PBDatabase >> _setSpace: aSpace name: aName
  "Runs once, on a fresh instance."
  space isNil ifFalse: [^ PBUserError signal: 'PBDatabase is initialised once'].
  space := aSpace.
  dbName := aName.
  ^ self.

PBDatabase >> space
  ^ space.

"The database name."
PBDatabase >> name
  ^ dbName.

"A test seam (rc6 _VERIFY_DELTA; pre-flight F14): with aBoolean true, every delta validation of a
 commit of this database's space is checked against the full validation of the same root
 (PBTransaction >> _deltaCheck:on:); a difference fails the commit with PBUnexpectedError. Per space,
 off by default."
PBDatabase >> verifyDelta: aBoolean
  space _verifyDelta: aBoolean.

"The current PBDatabaseRoot; PBValidationError when the database is gone."
PBDatabase >> _currentRoot
  | root |
  root := space _databaseRootNamed: dbName.
  root isNil ifTrue: [^ PBValidationError signal: 'Database ' , (PBCodec repr: dbName) , ' does not exist'].
  ^ root.

"The committed versions, newest first, as PBHistoryEntry objects."
PBDatabase >> history
  | root entries |
  root := self _currentRoot.
  entries := OrderedCollection new.
  [root notNil] whileTrue: [
    entries add: (PBHistoryEntry basicNew _setRoot: root database: dbName).
    root := root previous].
  ^ entries asArray.

"The read-only PBSnapshot of the version aReference names, after the identity checks
 (module comment): a PBHistoryEntry, a PBSnapshot, a snapshot reference (a ByteArray, PBSnapshot >> ref,
 PBTransaction >> snapshotRef) or its base64 text (a String), as proto_db Database.snapshot_at does."
PBDatabase >> snapshotAt: aReference
  | recordedName root |
  space _checkOpen.
  ((aReference isClassObject not and: [aReference isKindOf: PBSnapshot]) or: [
    aReference isClassObject not and: [aReference isKindOf: PBHistoryEntry]]) ifFalse: [
    ^ self _snapshotOfRef: aReference].
  recordedName := aReference databaseName.
  root := aReference _root.
  recordedName = dbName ifFalse: [
    ^ PBReferenceError signal: 'The reference names the database ' , recordedName printString , ', not '
      , (PBCodec repr: dbName)].
  root origin = self _currentRoot origin ifFalse: [
    ^ PBReferenceError signal: 'The reference names a version of another database, not of ' , (PBCodec repr: dbName)
      , ' (another incarnation of the name, or another space)'].
  ^ PBSnapshot basicNew _setRoot: root database: self.

"The snapshot a reference (bytes or base64 text) names (proto_db _snapshot_of): the name and the origin it
 records are this database's, its root loads as a DatabaseRoot of this database."
PBDatabase >> _snapshotOfRef: aReference
  | fields root |
  fields := PBSnapshotRef decode: (PBSnapshotRef bytesOf: aReference) loadingWith: space.
  (fields at: 'db') = dbName ifFalse: [
    ^ PBReferenceError signal: 'The reference names the database ' , (PBCodec repr: (fields at: 'db')) , ', not '
      , (PBCodec repr: dbName)].
  (fields at: 'origin') = self _currentRoot origin ifFalse: [
    ^ PBReferenceError signal: 'The reference names another database than ' , (PBCodec repr: dbName)
      , ' (another incarnation of the name, or another space)'].
  root := PBDatabaseRoot unloadedAt: (fields at: 'root') storage: space storage.
  [root _loaded. root origin. root version]
    on: PBCorruptionError, PBValidationError do: [:e |
      ^ PBReferenceError signal: 'The reference names no version of ' , (PBCodec repr: dbName) , ' ('
        , e class name , ')'].
  root origin = self _currentRoot origin ifFalse: [
    ^ PBReferenceError signal: 'The reference names a version of another database, not of ' , (PBCodec repr: dbName)
      , ' (another incarnation of the name, or another space)'].
  ^ PBSnapshot basicNew _setRoot: root database: self.

"The space's sync: (proto_db Database.sync): a durability barrier, not a visibility one."
PBDatabase >> sync: milliseconds
  ^ space sync: milliseconds.

PBDatabase >> printOn: aStream
  aStream nextPutAll: 'PBDatabase('; print: dbName; nextPut: $).

"=== the versions ============================================================="

"The read messages of one version (a PBDatabaseRoot): PBHistoryEntry and
 PBSnapshot."
Object subclass: #_PBVersionView instanceVariableNames: 'root'.

_PBVersionView >> _root
  ^ root.

_PBVersionView >> version
  ^ root version.

"When the version was committed: an aware UTC DateTime."
_PBVersionView >> committedAt
  ^ root committedAt.

"Who made this version, as its writer declared it (not authenticated): a Dictionary from 'agent' (always)
 and 'on_behalf_of', 'activity', 'source' (when given) to Strings, or nil when the version carries none
 (proto_db's _attribution_of: PBAttribution >> asDictionary, which refuses a malformed record with
 PBCorruptionError)."
_PBVersionView >> attribution
  | record |
  record := root attribution.
  ^ record isNil ifTrue: [nil] ifFalse: [record asDictionary].

"The names of the roots of this version, sorted."
_PBVersionView >> rootNames
  ^ _PBNames sorted: root objects keys.

"The names of the mutable cells of this version, sorted."
_PBVersionView >> mutableNames
  ^ _PBNames sorted: root mutables keys.

"The names of the roots of this version strictly after aName, sorted by code point (rc6
 iter_root_names(after=): a cursor over the names; a transaction has none, pre-flight F16)."
_PBVersionView >> rootNamesAfter: aName
  ^ self _names: root objects after: aName.

"The names of the mutable cells of this version strictly after aName, sorted (rc6
 iter_mutable_names(after=))."
_PBVersionView >> mutableNamesAfter: aName
  ^ self _names: root mutables after: aName.

_PBVersionView >> _names: aDictionary after: aName
  (aName isString and: [aName isSymbol not]) ifFalse: [
    ^ PBValidationError signal: 'A name to list after must be a String, not ' , aName printString].
  ^ (_PBNames sorted: aDictionary keys) select: [:each | (PBKeys compare: each with: aName) > 0].

"The value of the mutable cell aName in this version, nil when absent."
_PBVersionView >> getMutable: aName
  ^ root mutables getAt: (_PBNameCheck check: aName what: 'mutable').

_PBVersionView subclass: #PBHistoryEntry instanceVariableNames: 'databaseName'.

PBHistoryEntry >> _setRoot: aDatabaseRoot database: aName
  "Runs once, on a fresh instance."
  root isNil ifFalse: [^ PBUserError signal: 'PBHistoryEntry is initialised once'].
  root := aDatabaseRoot.
  databaseName := aName.
  ^ self.

"The name of the database this version belongs to."
PBHistoryEntry >> databaseName
  ^ databaseName.

PBHistoryEntry >> printOn: aStream
  aStream nextPutAll: 'PBHistoryEntry(version '; print: root version; nextPut: $).

_PBVersionView subclass: #PBSnapshot instanceVariableNames: 'database kept'.

PBSnapshot >> _setRoot: aDatabaseRoot database: aDatabase
  "Runs once, on a fresh instance."
  root isNil ifFalse: [^ PBUserError signal: 'PBSnapshot is initialised once'].
  root := aDatabaseRoot.
  database := aDatabase.
  ^ self.

"A reference to this version, valid in any process of the space (bytes; proto_db Snapshot.ref)."
PBSnapshot >> ref
  ^ PBSnapshotRef encodeKind: 'snapshot' database: database name root: root pointer origin: root origin.

"A snapshot is no transaction (PBSemanticSession >> transaction: a snapshot's session is read-only)."
PBSnapshot >> _transactionOrNil
  ^ nil.

"The PBDatabase this version belongs to."
PBSnapshot >> database
  ^ database.

PBSnapshot >> databaseName
  ^ database name.

"The value of the root aName in this version, nil when absent."
PBSnapshot >> getRootObject: aName
  ^ root objects getAt: (_PBNameCheck check: aName what: 'root').

"The registry of the module list this version lists (__currentModules, read by PBRegistryRoots
 listedModulesIn:, base first), built from aModuleDirectory with PBRegistry build:from:, or nil when the
 version lists no module (proto_db Snapshot.registry, transactions.py:736-745: an as-of read is never a
 module-list mismatch). Built at the first call, not when the snapshot is made (decision P2-2), and kept by
 the snapshot with its directory: a later call with the same directory (identical) answers the same
 registry; another directory builds one of its own, not kept. A module the directory lacks, or a
 dependency the list lacks, is PBNotSupportedError 'Database <db> lists modules this process cannot load:
 <the text of PBRegistry build:from:>' (transactions.py:1250-1263; decision P2-3); any other refusal of the
 build is signalled as it is. A module class the directory compiles to a refusal (PBModuleDirectory image or
 modules:, a broken class or two classes of one module name) is refused at the same point, with the same
 prefix and its own class (PBValidationError): the directory compiles a module class only when a build
 needs its name, so a broken class refuses only the databases that list its module, as proto_db imports a
 listed module only when it builds a registry (registry.py:664-745). A failure is not kept (deviation
 R202): the next call builds again. Both refusals answer listedModules, the version's list (PBSpaceRegistries
 build:database:from:). A snapshot never binds, rebinds or takes part in the space's fallback (R196): an
 as-of read is never a mismatch. PBSnapshot >> registry is registryFrom: the space's own directory."
PBSnapshot >> registryFrom: aModuleDirectory
  | held names built |
  held := kept.
  (held notNil and: [held first == aModuleDirectory]) ifTrue: [^ held last].
  names := PBRegistryRoots listedModulesIn: root objects.
  names isEmpty ifTrue: [^ nil].
  built := PBSpaceRegistries build: names database: database name from: aModuleDirectory.
  held := self _publishRegistry: { aModuleDirectory. built }.
  ^ held first == aModuleDirectory ifTrue: [held last] ifFalse: [built].

"Keeps { aModuleDirectory. aRegistry } as this snapshot's registry unless one is kept, by a
 compare-and-swap from nil (the house's write-once publishers, decisions.md section 5 ruling 11);
 answers the pair kept: the loser of a race answers the winner's."
PBSnapshot >> _publishRegistry: aPair
  self compareAndSet: #kept from: nil to: aPair.
  ^ kept.

"The registry of the module list this version lists, from the space's directory (PBObjectSpace >>
 moduleDirectory; registryFrom:), or nil when the version lists no module (proto_db Snapshot.registry)."
PBSnapshot >> registry
  ^ self registryFrom: database space moduleDirectory.

"What decides this snapshot's registry, compared by object views without building it: { the space's module
 directory. the module names the version lists, sorted by code point, or nil when the list is not registry
 state }; two snapshots of one key build equal registries (R257)."
PBSnapshot >> _registryKey
  | names |
  names := PBRegistryRoots listedModulesOrNilIn: root objects.
  ^ { database space moduleDirectory. names isNil ifTrue: [nil] ifFalse: [PBRegistry _sortByCodePoint: names] }.

"The semantic session of this version (PBSemanticSession on: self, semsession.st; proto_db semantic(snapshot)): a new
 session at each call. Making it reads nothing and never refuses (pre-flight F27): the catalog is verified at the
 session's first use."
PBSnapshot >> semanticSession
  ^ PBSemanticSession on: self.

"The semantic model of this version (PBModelView, model.st; the read API sketch's semantic(snapshot)): a view over a
 new semantic session. The selector is the snapshot's own: PBSchema >> model and PBAgentWithholding >> model are
 other classes' (plan Task 19)."
PBSnapshot >> model
  ^ PBModelView on: self semanticSession.

"aRecord seen through this snapshot's registry (a PBObjectView, extensions.st): Python's o.name inside
 with snapshot:. The registry is built at the first lookup that needs it, never here (decision P2-2)."
PBSnapshot >> view: aRecord
  ^ PBObjectView record: aRecord reader: self.

"The registry a view made by this snapshot reads through (the reader protocol of PBObjectView)."
PBSnapshot >> _readerRegistry
  ^ self registry.

PBSnapshot >> printOn: aStream
  aStream nextPutAll: 'PBSnapshot('; print: database name; nextPutAll: ', version '; print: root version; nextPut: $).
