"-- binding.st: the space binding of each database's module list, read side --

proto_db v2.0.0rc6 transactions.py:1088-1470 (_Binding, _SpaceRegistries; rulings R191-R203, R236, R257), the read
side (rc6 parity phase 2, Task 9a; decisions P2-10, P2-12, P2-13, P2-14), and the adoption of this space's
installs (committing, committed, rebind; phase 5, Task 7, decision P5-28).

  PBBinding        the module list one database is bound to in one space, and its registry once built:
                   names (an Array, base first), seq (orders the bindings of a space, the most recent
                   highest; 0 for a binding a transaction keeps for itself), key ({ label. version } of the
                   database version whose list it is), origin ({ label. epoch } of the space root it came
                   from in cluster mode, nil otherwise), registry (nil until built: _publishRegistry:
                   writes it once and answers the winner)
  PBBindingTable   what a space bound, immutable: bound (database name -> PBBinding), adopted (database
                   name -> the Array of lists the space adopted), stale (database name -> the list a
                   transaction saw, unlike the bound one), pending (database name -> an Array of { list.
                   count }: the lists install commits of this space are publishing), seq (the last seq given);
                   withBinding:for:, withStale:for:, withoutStale:, withAdopted:for:, withPending:for:by:
                   answer new tables
  PBSpaceRegistries
                   the bindings of one PBObjectSpace (made by its constructor: aSpace registries).
                   listedIn:database: (the list a version lists; a start reads it once per version),
                   schemaAt: and verifiedEntries (copies of the kept entries) read the verified
                   catalog models the space keeps (decision P3-18), each with the one schema shared by the
                   sessions over its key (values phases 1-3 Task 8, V-23); the engine selectors
                   _verifiedEntryAt: and _keepVerified:schema:at: answer the kept entry itself, the Array
                   every session over the key reads (semstore.st's PBSemanticStore _entryIn:key:verify: and
                   PBSemanticSession >> _schema use them; phase 2 review, Important 1),
                   started:names:key:origin: (a transaction starts), registryOf:database: (a binding's
                   registry, built on first need), boundFor:names:key:origin: (the registry of a
                   transaction that kept no binding, or the mismatch), fallback (the registry of a view
                   that names no database), reload: (PBObjectSpace >> reloadRegistry:), committedOrigin;
                   committing:names:, committed:recorded:published:, rebind:names:registry:key:origin: (an
                   install commit of this space, rc6 :1405-1445)

Binding. The first transaction of a database binds it to the module list of its snapshot, building
nothing (decision P2-2). The registry of a binding is built at the first lookup that needs it, from the
space's module directory, outside every table change, and published once in the binding; two actors that
build at once answer the one published. A transaction that starts on the bound list keeps that binding for
its life. One whose list the space never adopted (another process installed a module) gets no binding, and
its first resolution through the registry is the mismatch PBValidationError (P2-12): there is no automatic
rebuild.

Adopted lists. The space adopts, per database, the list bound at the first start, every list
reloadRegistry: bound, and every list an install commit of this space published (rebind:..., committed:...).
Between the build of such a commit under the root (committing:names:) and its end (committed:...), its list is
pending: a transaction whose snapshot lists it (the publish landed, the rebind has not run yet) treats it as
adopted, whatever the order of that commit's publish, its rebind and the start (rc6 R82, review I1); each build
is counted on its own, so overlapping commits never replace each other's. A transaction whose snapshot
lists an adopted list never mismatches: when its version orders after the bound one, the database is bound
to it; otherwise the transaction gets a binding of its own for its list. The lists are never pruned: they
are bounded by the space's reloads, never by its transactions.

The database's binding moves only forward in the order of the database's versions, { label. version } (label
0 outside cluster mode), except by reloadRegistry:, which rebinds to the version it reads also when that
orders below the bound one, unless a binding newer than what it read appeared meanwhile (then it reads
again). In cluster mode a binding whose origin orders above the node's committed root (forceRejoin on a
survivor dropped that root) is replaced by the next transaction whose origin is the committed root, and
marked stale by any other transaction on an earlier version. As-of reads (snapshots, history entries,
pagers) never bind, rebind or take part in the fallback (R196).

The fallback. A view the space itself makes (PBObjectSpace >> view:, which names no database: Python's
loaded object resolved outside any reader block) uses the one distinct non-empty module set the space
bound, the most recent binding's registry; a database that lists no modules is ignored, two orders of one
set are one list (R257). A stale database bound to another list is the mismatch, named first; several
distinct sets are PBUserError (P2-12).

There is no per-process registry cache (decision P2-17), so reloadRegistry: has nothing to invalidate: it
builds afresh, and that build is the new binding's registry (P2-13). The table lives in an Atom of the space's
PBSpaceRegistries. Every change of it is a value:ifCurrent: loop whose attempt computes the new table and the
answer from the table it read and does nothing else; a registry is built, and the root read, outside the
attempt. Nothing holds a lock.

Both refusals answer listedModules (PBDBError) where proto_db sets listed_modules: the list the
database lists (the mismatch) or the list this process cannot load (a failed build)."

Import from: 'protobase/errors'.
Import from: 'protobase/codec'.
Import from: 'protobase/catalog'.
Import from: 'protobase/modreg'.

"=== PBBinding =================================================================="

Object subclass: #PBBinding instanceVariableNames: 'names seq key origin registry'.

PBBinding class >> new
  ^ PBUserError signal: 'A PBBinding is made by PBSpaceRegistries'.

PBBinding class >> names: anArray seq: anInteger key: aKey origin: anOrigin registry: aRegistryOrNil
  ^ self basicNew _setNames: anArray seq: anInteger key: aKey origin: anOrigin registry: aRegistryOrNil.

PBBinding >> _setNames: anArray seq: anInteger key: aKey origin: anOrigin registry: aRegistryOrNil
  "Runs once, on a fresh instance."
  names isNil ifFalse: [^ PBUserError signal: 'PBBinding is initialised once'].
  names := anArray.
  seq := anInteger.
  key := aKey.
  origin := anOrigin.
  registry := aRegistryOrNil.
  ^ self.

"The module names, base first: a copy (an Array), so a caller that changes it changes nothing kept."
PBBinding >> names
  ^ names copy.

"The module names as kept, shared with the space's per-version list (PBSpaceRegistries >>
 _listedIn:database:) and the transactions started on it: read, never changed (binding.st only)."
PBBinding >> _names
  ^ names.

PBBinding >> seq
  ^ seq.

"{ label. version } of the database version whose list this is (nil when unknown)."
PBBinding >> key
  ^ key.

"{ label. epoch } of the space root it came from, in cluster mode; nil otherwise."
PBBinding >> origin
  ^ origin.

"The registry, nil until built (PBSpaceRegistries >> registryOf:database:)."
PBBinding >> registry
  ^ registry.

"Keeps aRegistry as this binding's registry unless one is kept, by a compare-and-swap from nil; answers
 the registry kept: the loser of a race answers the winner's."
PBBinding >> _publishRegistry: aRegistry
  self compareAndSet: #registry from: nil to: aRegistry.
  ^ registry.

PBBinding >> printOn: aStream
  aStream nextPutAll: 'PBBinding('; print: names; nextPutAll: ', seq '; print: seq; nextPutAll: ', key ';
    print: key; nextPut: $).

"=== PBBindingTable ============================================================="

Object subclass: #PBBindingTable instanceVariableNames: 'bound adopted stale pending seq'.

PBBindingTable class >> new
  ^ PBUserError signal: 'A PBBindingTable is made by PBBindingTable empty'.

PBBindingTable class >> empty
  ^ self basicNew _setBound: Dictionary new adopted: Dictionary new stale: Dictionary new pending: Dictionary new seq: 0.

PBBindingTable >> _setBound: aBound adopted: anAdopted stale: aStale pending: aPending seq: anInteger
  "Runs once, on a fresh instance. The Dictionaries are filled before and never changed afterwards."
  bound isNil ifFalse: [^ PBUserError signal: 'PBBindingTable is immutable'].
  bound := aBound.
  adopted := anAdopted.
  stale := aStale.
  pending := aPending.
  seq := anInteger.
  ^ self.

"Database name -> PBBinding, a copy."
PBBindingTable >> bound
  ^ bound copy.

"Database name -> the Array of the lists the space adopted, a copy."
PBBindingTable >> adopted
  ^ adopted copy.

"Database name -> the list a transaction saw, unlike the bound one, a copy."
PBBindingTable >> stale
  ^ stale copy.

"The last seq given."
PBBindingTable >> seq
  ^ seq.

"The binding of the database aName, or nil."
PBBindingTable >> boundFor: aName
  ^ bound at: aName ifAbsent: [nil].

"The lists the space adopted for the database aName (an Array, empty for none)."
PBBindingTable >> adoptedFor: aName
  ^ adopted at: aName ifAbsent: [#()].

"The stale list of the database aName, or nil."
PBBindingTable >> staleFor: aName
  ^ stale at: aName ifAbsent: [nil].

"A table that binds the database aName to aBinding (a new binding whose seq is above this table's): its
 list adopted, its stale mark cleared, seq the binding's."
PBBindingTable >> withBinding: aBinding for: aName
  | newBound newAdopted newStale lists |
  newBound := bound copy.
  newBound at: aName put: aBinding.
  lists := self adoptedFor: aName.
  newAdopted := adopted copy.
  (lists includes: aBinding _names) ifFalse: [newAdopted at: aName put: lists , { aBinding names }].
  newStale := stale copy.
  newStale removeKey: aName ifAbsent: [nil].
  ^ PBBindingTable basicNew _setBound: newBound adopted: newAdopted stale: newStale pending: pending seq: (seq max: aBinding seq).

"A table that marks aList stale for the database aName (a copy of aList is kept)."
PBBindingTable >> withStale: aList for: aName
  | newStale |
  newStale := stale copy.
  newStale at: aName put: aList copy.
  ^ PBBindingTable basicNew _setBound: bound adopted: adopted stale: newStale pending: pending seq: seq.

"A table without a stale mark for the database aName."
PBBindingTable >> withoutStale: aName
  | newStale |
  newStale := stale copy.
  newStale removeKey: aName ifAbsent: [nil].
  ^ PBBindingTable basicNew _setBound: bound adopted: adopted stale: newStale pending: pending seq: seq.

"The lists install commits of this space are publishing for the database aName: an Array of { list. count }."
PBBindingTable >> pendingFor: aName
  ^ pending at: aName ifAbsent: [#()].

"Whether aList is adopted for the database aName, or pending there."
PBBindingTable >> isAdopted: aList for: aName
  ((self adoptedFor: aName) includes: aList) ifTrue: [^ true].
  ^ (self pendingFor: aName) anySatisfy: [:each | each first = aList].

"A table that adopts aList for the database aName (a copy kept), unless it is adopted."
PBBindingTable >> withAdopted: aList for: aName
  | lists newAdopted |
  lists := self adoptedFor: aName.
  (lists includes: aList) ifTrue: [^ self].
  newAdopted := adopted copy.
  newAdopted at: aName put: lists , { aList copy }.
  ^ PBBindingTable basicNew _setBound: bound adopted: newAdopted stale: stale pending: pending seq: seq.

"A table whose pending count of aList for the database aName is changed by anInteger (+1 or -1); a count that
 reaches 0 drops the list."
PBBindingTable >> withPending: aList for: aName by: anInteger
  | entries found newPending |
  entries := self pendingFor: aName.
  found := entries detect: [:each | each first = aList] ifNone: [nil].
  entries := entries reject: [:each | each == found].
  ((found isNil ifTrue: [0] ifFalse: [found last]) + anInteger) > 0 ifTrue: [
    entries := entries , { { aList copy. (found isNil ifTrue: [0] ifFalse: [found last]) + anInteger } }].
  newPending := pending copy.
  entries isEmpty ifTrue: [newPending removeKey: aName ifAbsent: [nil]] ifFalse: [newPending at: aName put: entries].
  ^ PBBindingTable basicNew _setBound: bound adopted: adopted stale: stale pending: newPending seq: seq.

PBBindingTable >> printOn: aStream
  aStream nextPutAll: 'PBBindingTable('; print: bound size; nextPutAll: ' bound, seq '; print: seq; nextPut: $).

"=== PBSpaceRegistries =========================================================="

Object subclass: #PBSpaceRegistries instanceVariableNames: 'space table committedHook lists verified'.

PBSpaceRegistries class >> new
  ^ PBUserError signal: 'PBSpaceRegistries is made by PBSpaceRegistries space:'.

"The registries of aSpace (a PBObjectSpace): no database bound."
PBSpaceRegistries class >> space: aSpace
  ^ self basicNew _setSpace: aSpace.

PBSpaceRegistries >> _setSpace: aSpace
  "Runs once, on a fresh instance."
  space isNil ifFalse: [^ PBUserError signal: 'PBSpaceRegistries is initialised once'].
  space := aSpace.
  table := Atom on: PBBindingTable empty.
  lists := Atom on: Dictionary new.
  verified := Atom on: #().
  ^ self.

"The current PBBindingTable."
PBSpaceRegistries >> table
  ^ table value.

"The binding of the database aName, or nil."
PBSpaceRegistries >> bindingOf: aName
  ^ table value boundFor: aName.

"--- the order of versions ---"

"Whether the version aKey ({ label. version }) orders after anotherKey; nil orders before every key
 (proto_db _orders_after)."
PBSpaceRegistries class >> orders: aKey after: anotherKey
  aKey isNil ifTrue: [^ false].
  anotherKey isNil ifTrue: [^ true].
  ^ (self compare: aKey with: anotherKey) > 0.

"-1, 0 or 1: the two Arrays of Integers compared element by element (Python's tuple order)."
PBSpaceRegistries class >> compare: anArray with: anotherArray
  1 to: (anArray size min: anotherArray size) do: [:i |
    (anArray at: i) < (anotherArray at: i) ifTrue: [^ -1].
    (anArray at: i) > (anotherArray at: i) ifTrue: [^ 1]].
  anArray size < anotherArray size ifTrue: [^ -1].
  anArray size > anotherArray size ifTrue: [^ 1].
  ^ 0.

"{ label. origin } of the space root aSpaceRoot at the root record aRecord (proto_db _root_order): in cluster
 mode the label is the space root's cluster term (0 when it has none) and the origin { label. the record's
 epoch }; outside cluster mode { 0. nil } for every root."
PBSpaceRegistries >> orderOf: aSpaceRoot record: aRecord
  | label |
  (space coordinator isNil or: [aSpaceRoot isNil]) ifTrue: [^ { 0. nil }].
  label := aSpaceRoot clusterTerm ifNil: [0].
  ^ { label. { label. aRecord isNil ifTrue: [0] ifFalse: [aRecord epoch] } }.

"{ label. epoch } of the committed root the space's coordinator knows, nil when it knows none or the space
 has no coordinator (proto_db _committed_origin); the test hook's answer once _committedOrigin: set one."
PBSpaceRegistries >> committedOrigin
  | root |
  committedHook isNil ifFalse: [^ committedHook value].
  space coordinator isNil ifTrue: [^ nil].
  root := space coordinator committedRoot.
  root isNil ifTrue: [^ nil].
  ^ { root label. root record isNil ifTrue: [0] ifFalse: [root record epoch] }.

"A test hook: committedOrigin answers aBlock's value from now on. Set once."
PBSpaceRegistries >> _committedOrigin: aBlock
  self compareAndSet: #committedHook from: nil to: aBlock.
  committedHook == aBlock ifFalse: [^ PBUserError signal: 'PBSpaceRegistries: the committed-origin hook is set once'].

"--- building and the refusals ---"

"The PBRegistry of aList (base first) built from aModuleDirectory for the database aName. A module the
 directory lacks, or a dependency the list lacks, is PBNotSupportedError 'Database <db> lists modules this
 process cannot load: <the text of PBRegistry build:from:>' (transactions.py:1250-1263; decision P2-3); a
 module class the directory compiles to a refusal (a broken class, two classes of one module name) keeps
 its class, PBValidationError, with the same prefix. Either answers listedModules, the names of aList. Any
 other refusal of the build is signalled as it is. Nothing is kept (decision P2-17)."
PBSpaceRegistries class >> build: aList database: aName from: aModuleDirectory
  | names failure found built |
  names := PBRegistry _checkList: aList.
  "The allowed set (rc6 registry_for checks it before the build, unwrapped)."
  names do: [:each | aModuleDirectory checkAllowed: each explicit: false].
  failure := nil.
  "The listed modules' declarations: a module the directory lacks (PBNotSupportedError) or whose class
   compiles to a refusal (PBValidationError) is a module this process cannot load."
  found := [PBRegistry declarationsOf: names in: aModuleDirectory]
    on: PBNotSupportedError, PBValidationError do: [:e | failure := e. e return: nil].
  failure isNil ifTrue: [
    built := [PBRegistry _build: names declarations: found]
      on: PBNotSupportedError do: [:e | failure := e. e return: nil]].
  failure isNil ifFalse: [
    ^ failure class new _setListedModules: names asArray;
      signal: 'Database ' , (PBCodec _pyRepr: aName) , ' lists modules this process cannot load: ' , failure messageText].
  ^ built.

"The mismatch (P2-12; proto_db _mismatch, transactions.py:1098-1102): PBValidationError naming the
 database aName, the list aBoundList its registry was built for and the list aListedList the database
 lists, both in Python's list form, and the one recovery; listedModules answers aListedList."
PBSpaceRegistries class >> mismatch: aName bound: aBoundList listed: aListedList
  ^ PBValidationError new _setListedModules: aListedList asArray;
    signal: 'Database ' , (PBCodec _pyRepr: aName) , ': registry built for modules ' , (PBCodec _pyRepr: aBoundList asArray)
      , ' but the database lists ' , (PBCodec _pyRepr: aListedList asArray)
      , '; there is no automatic rebuild: call PBObjectSpace >> reloadRegistry: ' , (PBCodec _pyRepr: aName)
      , ' to rebuild it'.

"--- a transaction starts ---"

"The module names the version aDatabaseRoot of the database aName lists (PBRegistryRoots
 listedModulesOrNilIn: of its roots dictionary): #() when __currentModules is absent, nil when its read
 failed or it is not registry state. A copy: see _listedIn:database:."
PBSpaceRegistries >> listedIn: aDatabaseRoot database: aName
  | listed |
  listed := self _listedIn: aDatabaseRoot database: aName.
  ^ listed isNil ifTrue: [nil] ifFalse: [listed copy].

"listedIn:database: as a transaction start reads it (PBTransaction _on:), read once per version (decision
 P2-25): the space keeps, per database, the pointer of the last roots dictionary whose list was read and that
 list, and a start whose version has that pointer reads nothing. Only a list is kept: a read that answers nil
 (any PBCorruptionError of the read, a malformed __currentModules or a segment that could not be opened at
 that moment) keeps nothing and is read again at the next start, as proto_db reads at every start
 (_listed_modules, transactions.py:1079-1086). A list is a function of the stored record alone, and a stored
 record never changes and its pointer is never reused: protoBaseST's file storage never truncates or rewrites
 what it appended (store.st), proto_db's FileStorage writes each segment once, created exclusively, and never
 trims it (storage/file.py:25-31); only proto_db's TieredStorage trims, unpublished tails only, and this port
 runs no tiered node (cluster/tier.st, CC15). So a kept entry is right whenever it is read, whatever the order
 of the starts. A start on another version reads that version's list and keeps it in place of the entry by one
 compare-and-swap; the loser of a race keeps nothing and answers the list it read. The Array answered is the
 one kept, shared by every start on that version and the binding made from it: binding.st and transactions.st
 only read it, and every public edge answers a copy (listedIn:database:, PBBinding >> names, the error's
 listedModules, the table's stale and adopted lists). A roots dictionary with no pointer (never the case of a
 stored version) is read every time."
PBSpaceRegistries >> _listedIn: aDatabaseRoot database: aName
  | objects pointer current kept listed updated |
  objects := aDatabaseRoot objects.
  pointer := objects pointer.
  pointer isNil ifTrue: [^ self _readListed: objects].
  current := lists value.
  kept := current at: aName ifAbsent: [nil].
  (kept notNil and: [(kept at: 1) = pointer]) ifTrue: [^ kept at: 2].
  listed := self _readListed: objects.
  listed isNil ifTrue: [^ nil].
  updated := current copy.
  updated at: aName put: { pointer. listed }.
  lists value: updated ifCurrent: current.
  ^ listed.

"--- the verified catalog models (decision P3-18) and their schemas (values phases 1-3, Task 8) ---"

"The memo is an Array of entries, newest first, each an immutable { key. model. schema }: the key
 (PBSemanticStore verifiedKeyOf:), the catalog model verified for it, and the PBSchema the sessions over that key
 share (PBSemanticSession >> _schema), nil until a session first builds it. Keys are compared by PBSemanticStore
 key:matches:, in an index loop (idiom rules: no capture)."

"The index of the entry for aKey in anArray of entries, 0 when it has none."
PBSpaceRegistries >> _indexOfVerified: aKey in: anArray
  1 to: anArray size do: [:i | (PBSemanticStore key: ((anArray at: i) at: 1) matches: aKey) ifTrue: [^ i]].
  ^ 0.

"The entry { key. model. schema or nil } the space keeps for the key aKey, or nil. An engine selector: the entry
 is the memo's own Array, read by every session over the key."
PBSpaceRegistries >> _verifiedEntryAt: aKey
  | current i |
  current := verified value.
  i := self _indexOfVerified: aKey in: current.
  ^ i = 0 ifTrue: [nil] ifFalse: [current at: i].

"The schema the space keeps for the key aKey, or nil (no entry, or none built yet)."
PBSpaceRegistries >> schemaAt: aKey
  | entry |
  entry := self _verifiedEntryAt: aKey.
  ^ entry isNil ifTrue: [nil] ifFalse: [entry at: 3].

"Keeps aModel, verified for the key aKey, with aSchemaOrNil, the schema built from it, as the entry
 { aKey. aModel. aSchemaOrNil }, newest first, at most PBSemanticStore memoSize entries, the oldest dropped
 (store.py _VERIFIED_SIZE); answers the entry kept for the key. Only what was verified or built is ever kept: a
 refusal is derived again at every read (P2-17). What is kept first for a key stays: a second verification of a
 kept key (two threads that missed together) answers the kept entry, and so does a second schema, so every
 session over the key reads one model and one schema (V-23). A schema is added to the kept entry of its model,
 never to an entry of another model: when the entry for aKey holds another model (the key was dropped and verified
 again since aModel was), the answer is { aKey. aModel. aSchema }, not kept. The entry is replaced by
 compare-and-swap; a lost swap re-reads the memo and decides again over it. An engine selector: it answers the
 kept entry itself."
PBSpaceRegistries >> _keepVerified: aModel schema: aSchemaOrNil at: aKey
  | current i existing entry kept |
  [current := verified value.
   i := self _indexOfVerified: aKey in: current.
   existing := i = 0 ifTrue: [nil] ifFalse: [current at: i].
   existing notNil ifTrue: [
     (aSchemaOrNil notNil and: [(existing at: 2) ~~ aModel]) ifTrue: [^ { aKey. aModel. aSchemaOrNil }].
     (aSchemaOrNil isNil or: [(existing at: 3) notNil]) ifTrue: [^ existing]].
   entry := { aKey. aModel. aSchemaOrNil }.
   kept := Array new: ((i = 0 ifTrue: [current size + 1] ifFalse: [current size]) min: PBSemanticStore memoSize).
   kept at: 1 put: entry.
   self _copyVerified: current without: i into: kept.
   verified value: kept ifCurrent: current] whileFalse.
  ^ entry.

"Fills anArray from its second slot with the entries of aCurrent, in order, less the one at anIndex (0: none), as
 many as fit (the oldest are dropped)."
PBSpaceRegistries >> _copyVerified: aCurrent without: anIndex into: anArray
  | at |
  at := 1.
  1 to: aCurrent size do: [:k |
    (k ~= anIndex and: [at < anArray size]) ifTrue: [
      at := at + 1.
      anArray at: at put: (aCurrent at: k)]].
  ^ anArray.

"The memo's entries, newest first: a new Array of new { key. model. schema or nil } Arrays, each key a copy whose
 list of module names is a copy too (for tests and inspection). The kept entries and their keys are the Arrays every
 session over a key reads and matches, so a caller's at:put: on what this answers reaches no later session (phase 2
 review, Important 1). The model and the schema are the shared ones, as verifiedModelOf: and schemaAt: answer them."
PBSpaceRegistries >> verifiedEntries
  | current out entry key |
  current := verified value.
  out := Array new: current size.
  1 to: current size do: [:i |
    entry := current at: i.
    key := (entry at: 1) copy.
    key at: 4 put: (key at: 4) copy.
    out at: i put: { key. entry at: 2. entry at: 3 }].
  ^ out.

"The read of a roots dictionary's list (PBRegistryRoots listedModulesOrNilIn:), the one place
 _listedIn:database: reads; a test subclass overrides it to make a failed read or a race deterministic."
PBSpaceRegistries >> _readListed: aRootsDictionary
  ^ PBRegistryRoots listedModulesOrNilIn: aRootsDictionary.

"{ the pointer. a copy of the list } the space keeps for the database aName (_listedIn:database:), or nil."
PBSpaceRegistries >> _listedEntryOf: aName
  | kept |
  kept := lists value at: aName ifAbsent: [nil].
  ^ kept isNil ifTrue: [nil] ifFalse: [{ kept at: 1. (kept at: 2) copy }].

"A transaction of the database aName starts on the list anArray of the database's version aKey, in the
 space root anOrigin (cluster mode): binds the database when it is not bound yet; answers the binding the
 transaction keeps, or nil (a mismatch, marked stale for the fallback). Builds nothing (proto_db started,
 transactions.py:1338-1381, every branch)."
PBSpaceRegistries >> started: aName names: anArray key: aKey origin: anOrigin
  ^ (self _started: aName names: anArray key: aKey origin: anOrigin) first.

"{ the binding or nil. the list the database was bound to when the answer was decided }. The bound list is
 the one a start keeps (the fast path): a start whose list is the bound Array itself (_listedIn:database:
 answers one Array per version) compares nothing else. The loop answers through outcome, never by a return
 from inside its block."
PBSpaceRegistries >> _started: aName names: anArray key: aKey origin: anOrigin
  | current found committed outcome |
  [current := table value.
   found := current boundFor: aName.
   (found notNil and: [found _names == anArray or: [found _names = anArray]])
     ifTrue: [outcome := { nil. { found. anArray } }. true]
     ifFalse: [
       "The coordinator is read outside the attempt (a read of its committed root, no lock of ours)."
       committed := (found notNil and: [found origin notNil]) ifTrue: [self committedOrigin] ifFalse: [nil].
       outcome := self _whenStarted: aName names: anArray key: aKey origin: anOrigin in: current committed: committed.
       outcome first isNil or: [table value: outcome first ifCurrent: current]]] whileFalse.
  ^ outcome last.

"The attempt of _started:...: { the new table, or nil when it is unchanged. the answer }, computed from
 aTable and aCommitted (the committed origin, or nil) only."
PBSpaceRegistries >> _whenStarted: aName names: anArray key: aKey origin: anOrigin in: aTable committed: aCommitted
  | binding fresh newTable |
  binding := aTable boundFor: aName.
  fresh := [PBBinding names: anArray seq: aTable seq + 1 key: aKey origin: anOrigin registry: nil].
  binding isNil ifTrue: [| new | new := fresh value. ^ { aTable withBinding: new for: aName. { new. anArray } }].
  binding _names = anArray ifTrue: [^ { nil. { binding. anArray } }].
  newTable := nil.
  (aTable isAdopted: anArray for: aName) ifTrue: [
    (self class orders: aKey after: binding key) ifTrue: [
      | new | new := fresh value. ^ { aTable withBinding: new for: aName. { new. anArray } }].
    ((aCommitted notNil and: [binding origin notNil])
        and: [(self class compare: aCommitted with: binding origin) < 0]) ifTrue: [
      anOrigin = aCommitted ifTrue: [
        | new | new := fresh value. ^ { aTable withBinding: new for: aName. { new. anArray } }].
      (aTable staleFor: aName) = anArray ifFalse: [newTable := aTable withStale: anArray for: aName]].
    ^ { newTable. { PBBinding names: anArray seq: 0 key: aKey origin: anOrigin registry: nil. binding _names } }].
  (aTable staleFor: aName) = anArray ifFalse: [newTable := aTable withStale: anArray for: aName].
  ^ { newTable. { nil. binding _names } }.

"--- registries ---"

"The registry of aBinding, nil for an empty list, built on first need from the space's module directory
 (outside every table change) and published once in the binding (proto_db registry)."
PBSpaceRegistries >> registryOf: aBinding database: aName
  | found |
  found := aBinding registry.
  (found notNil or: [aBinding _names isEmpty]) ifTrue: [^ found].
  ^ aBinding _publishRegistry: (self class build: aBinding _names database: aName from: space moduleDirectory).

"The registry of the database aName for a transaction on the list anArray (of the version aKey, in the space
 root anOrigin) that kept no binding: the mismatch when the database is bound to another list that the
 space never adopted this one beside (proto_db bound_for)."
PBSpaceRegistries >> boundFor: aName names: anArray key: aKey origin: anOrigin
  | answer |
  answer := self _started: aName names: anArray key: aKey origin: anOrigin.
  answer first isNil ifTrue: [^ self class mismatch: aName bound: answer last listed: anArray].
  ^ self registryOf: answer first database: aName.

"The registry of a view that names no database (PBObjectSpace >> view:; proto_db fallback,
 transactions.py:1447-1470): nil when no database of the space is bound to a non-empty list; the mismatch
 of a stale database bound to another list (the first in code-point order of the names); PBUserError when
 the bound lists are of several module sets; else the most recent binding's registry."
PBSpaceRegistries >> fallback
  | newest |
  newest := self _fallbackBinding.
  newest isNil ifTrue: [^ nil].
  ^ self registryOf: newest value database: newest key.

"The names of the databases bound to the fallback's module set (fallback): the one whose binding the fallback
 registry is first, then the others in code-point order; empty when none is bound. The same refusals as fallback."
PBSpaceRegistries >> fallbackDatabaseNames
  | newest others |
  newest := self _fallbackBinding.
  newest isNil ifTrue: [^ #()].
  others := OrderedCollection new.
  table value bound keysAndValuesDo: [:name :binding |
    (binding names isEmpty or: [name = newest key]) ifFalse: [others add: name]].
  ^ { newest key } , (PBRegistry _sortByCodePoint: others asArray).

"The database name -> binding the fallback reads: the most recent binding of the one module set; nil when none."
PBSpaceRegistries >> _fallbackBinding
  | current bound sets newest |
  current := table value.
  bound := Dictionary new.
  current bound keysAndValuesDo: [:name :binding | binding names isEmpty ifFalse: [bound at: name put: binding]].
  (PBRegistry _sortByCodePoint: current stale keys asArray) do: [:name |
    (bound includesKey: name) ifTrue: [
      ^ self class mismatch: name bound: (bound at: name) names listed: (current staleFor: name)]].
  sets := OrderedCollection new.
  bound do: [:binding | | set |
    set := PBRegistry _sortByCodePoint: binding names.
    (sets includes: set) ifFalse: [sets add: set]].
  sets isEmpty ifTrue: [^ nil].
  sets size > 1 ifTrue: [
    ^ PBUserError signal: 'A record viewed through the space (PBObjectSpace >> view:, which names no database) needs a '
      , 'registry, and the databases of this space list different modules ('
      , (', ' join: ((PBRegistry _sortByCodePoint: bound keys asArray) collect: [:each | PBCodec _pyRepr: each]))
      , '): view it through a transaction or a snapshot of the intended database (PBTransaction >> view:, PBSnapshot >> view:)'].
  newest := nil.
  bound keysAndValuesDo: [:name :binding |
    (newest isNil or: [binding seq > newest value seq]) ifTrue: [newest := name -> binding]].
  ^ newest.

"--- reloadRegistry: ---"

"{ the list. the key. the origin } of the database aName's current version (the space's snapshot record:
 the storage's root, or the cluster's committed root); PBValidationError when the database does not exist."
PBSpaceRegistries >> _currentListOf: aName
  | record spaceRoot dbRoot order |
  record := space _snapshotRecord.
  spaceRoot := space _spaceRootAt: record.
  dbRoot := space _databaseRootNamed: aName in: spaceRoot.
  dbRoot isNil ifTrue: [^ PBValidationError signal: 'Database ' , (PBCodec repr: aName) , ' does not exist'].
  order := self orderOf: spaceRoot record: record.
  ^ { PBRegistryRoots listedModulesIn: dbRoot objects. { order first. dbRoot version }. order last }.

"PBObjectSpace >> reloadRegistry: (proto_db reload, transactions.py:1289-1316): reads the list the database
 aName lists now, builds a fresh registry of it (nil for an empty list) and binds the database to it, the
 list adopted. It rebinds whatever the bound version, unless a binding that orders after the version read
 appeared meanwhile: then it reads again, and rebinds to a binding that still orders after what it read
 only when it is the same binding (a lineage the database no longer follows). The new binding is a new
 object. Nothing changes when the build fails. Answers the registry."
PBSpaceRegistries >> reload: aName
  | read registry observed answer |
  read := self _currentListOf: aName.
  observed := nil.
  [true] whileTrue: [
   registry := (read at: 1) isEmpty ifTrue: [nil]
     ifFalse: [self class build: (read at: 1) database: aName from: space moduleDirectory].
   answer := self _rebind: aName to: read registry: registry unless: observed.
   answer == #done ifTrue: [^ registry].
   observed := answer.
   read := self _currentListOf: aName.
   (self class orders: observed key after: (read at: 2)) ifFalse: [observed := nil]].

"Binds the database aName to aRead ({ list. key. origin }) with aRegistry, unless its binding orders after
 aRead's key and is not anObserved: answers #done, or that binding."
PBSpaceRegistries >> _rebind: aName to: aRead registry: aRegistry unless: anObserved
  | current bound |
  [current := table value.
   bound := current boundFor: aName.
   (bound isNil or: [bound == anObserved or: [(self class orders: bound key after: (aRead at: 2)) not]])
     ifFalse: [^ bound].
   table value: (current withBinding: (PBBinding names: (aRead at: 1) seq: current seq + 1 key: (aRead at: 2)
       origin: (aRead at: 3) registry: aRegistry) for: aName)
     ifCurrent: current] whileFalse.
  ^ #done.

"--- the adoption of this space's installs (rc6 transactions.py:1405-1445) ---"

"Under the space root, before the publish: a commit of this space that installs modules builds the list anArray
 for the database aName. Until the commit ends (committed:recorded:published:), a transaction whose snapshot lists
 it treats it as adopted. Each build is counted on its own. Engine code: one table swap."
PBSpaceRegistries >> committing: aName names: anArray
  table swap: [:current | current withPending: anArray for: aName by: 1].

"A commit of the database aName ended: each list it recorded (anArray, one per build, committing:names:) is no
 longer pending, and aListOrNil (the last build's list when the commit published or its outcome is unknown, nil
 otherwise) is adopted. If an unknown outcome did not land, only a snapshot listing exactly those names, a list
 someone published, ever matches it."
PBSpaceRegistries >> committed: aName recorded: anArray published: aListOrNil
  table swap: [:current | | next |
    next := current.
    anArray do: [:each | next := next withPending: each for: aName by: -1].
    aListOrNil isNil ifFalse: [next := next withAdopted: aListOrNil for: aName].
    next].

"After a commit of this space that installed modules: adopt anArray, the list of the database aName's version
 aKeyOrNil, and bind the database to it (aRegistryOrNil, or nil to build it on need) when that version orders after
 the bound one. The commits of one space finish in any order, so the binding ends on the newest list, whichever
 rebinds last. Answers whether it bound; never fails."
PBSpaceRegistries >> rebind: aName names: anArray registry: aRegistryOrNil key: aKeyOrNil origin: anOriginOrNil
  | bound |
  [| current next |
   current := table value.
   next := current withAdopted: anArray for: aName.
   bound := current boundFor: aName.
   (bound notNil and: [(self class orders: aKeyOrNil after: bound key) not])
     ifTrue: [bound := false]
     ifFalse: [
       bound := true.
       next := next withBinding: (PBBinding names: anArray copy seq: next seq + 1 key: aKeyOrNil origin: anOriginOrNil
         registry: aRegistryOrNil) for: aName].
   table value: next ifCurrent: current] whileFalse.
  ^ bound.

PBSpaceRegistries >> printOn: aStream
  aStream nextPutAll: 'PBSpaceRegistries('; print: table value; nextPut: $).
