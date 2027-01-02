"-- transactions.st: PBTransaction --

proto_db's Transaction (proto_db/transactions.py at v2.0.0rc6; design spec 7.1 and 7.3; the precondition
model of phase 4, rc6 spec sections 4-6). A transaction declares what its logic depends on as
preconditions, pairs (unit, expected token) in its read log (PBReadLog, preconditions.st), the expected
token always the unit's in the transaction's base (R8, the first observation wins, R9). Reading:

  aDatabase newTransaction        a PBTransaction on the database's current
                                  version: the root record, the SpaceRoot and
                                  the DatabaseRoot are read once, here (a
                                  missing database is PBValidationError)
  aDatabase newTransactionAttributedTo: anAttribution
                                  the same, its commit declaring anAttribution
                                  (D75; checked as rc6 _checked_attribution)
                                  in the DatabaseRoot it builds
  aTransaction semanticSession    the semantic session over the transaction
                                  (semsession.st; phase 5, Task 6)
  aTransaction getRootObject: n   the root n (nil when absent): the
                                  transaction's own write first, recording
                                  nothing (R9); else the base's value, whose read
                                  records #root with its token (#absent for an
                                  absent root); a collection root records
                                  #rootPresence and answers the transaction's
                                  linked copy (linking.st)
  aTransaction rootNames          the names as the transaction sees them,
                                  sorted; records #rootNames with the token of
                                  the base's name tuple
  aTransaction getMutable: n      the mutable cell n (nil when absent): its own
                                  write, else the base's value, recording #cell
  aTransaction mutableNames       the cell names, sorted; records #cellNames
  aTransaction snapshotMutable: n the cell n in the base (nil when absent), never
                                  the transaction's own write, and not recorded
                                  (rc6 snapshot_mutable)
  aTransaction isActive           true until commit or abort
  aTransaction database           the PBDatabase
  aTransaction registry           the registry it resolves through: its
                                  binding's, taken at the start (the space
                                  binding, binding.st), nil when the version
                                  lists no module; the mismatch when the space
                                  never adopted its list
  aTransaction view: aRecord      a PBObjectView on that registry
  aMutableObject get: aTransaction
                                  aTransaction getMutable: its name

Writing (proto_db set_root_object, remove_root_object, new_mutable, set_mutable, remove_mutable and the
factories). Every write compares against the base: there is no blind write that lets the last writer
win, and no merge (decision P4-7, rc6 R11).

  aTransaction setRootObject: n value: v
                                  the root n is v at commit, replacing it; records
                                  #root with the base's token (absent included)
                                  unless it is recorded; a name starting with
                                  '__' is PBValidationError (reserved for the
                                  format)
  aTransaction removeRootObject: n
                                  n is removed at commit; records #root as a
                                  write does, so a concurrent change, removal or
                                  creation conflicts
  aTransaction newMutable: n value: v
                                  creates the cell n (present in the view:
                                  PBValidationError) and answers its
                                  PBMutableObject
  aTransaction setMutable: n value: v
                                  the existing cell n is v at commit (absent:
                                  PBValidationError); stored as written, never
                                  merged
  aTransaction removeMutable: n   the existing cell n is removed at commit
  aMutableObject set: aTransaction value: v
                                  aTransaction setMutable: its name value: v
  newList, newDictionary, newHashDictionary, newSet, newCountedSet,
  newObject: { name -> value. ... }
                                  new values built in this process; a collection
                                  assigned to a root replaces it, compared against
                                  the base (R11)
Each cell operation observes the cell first (rc6 _mutable_view): unless the transaction wrote it, its
first observation records #cell with the base's token, #absent for an absent cell, also when the
operation is then refused. So a set without a read, a set of the base value (R10), a creation and a
removal all compare against the base.

A written value passes PBCodec canonical:for: at once, with the holder
Root 'name' or Mutable 'name' (proto_db canonical_for), so a refusal (a
Symbol, a Dictionary, a value deeper than MAX_VALUE_DEPTH) names where the
value was going and the transaction stays active. The checks run in
proto_db's order: the name, then the value, then the state.

Ending:

  aTransaction commit             queues the commit on the space's round
                                  runner (round.st) and waits for its
                                  outcome;
                                  with no writes, publishes nothing and never
                                  conflicts (R23, plan call C16); the transaction
                                  ends either way: committed, or aborted after a
                                  failure
  aTransaction abort              ends the transaction; nothing is published
  aDatabase newTransactionDo: aBlock
                                  aBlock with a new transaction, committed when
                                  the block ends, normally or by ^ (if still
                                  active), aborted when an exception ends it
                                  (the exception goes on; one resumed by an
                                  enclosing handler does not end it); no
                                  retry; answers the block's value

After the end, every message but isActive, database, registry, view:, attribution and _readLog signals
PBUserError (proto_db's properties is_active, database and attribution answer in any state; _readLog, the read log, is the
test-visible diagnostic, rc6's tr._read_log). A name is checked before the state, as in proto_db: an
invalid name is PBValidationError in any state.

The commit (rc6 _commit_root, _prepass, _build_root and _applied_maps; see commit and
_buildOn:stamp:candidate:): the pre-pass, in the caller, validates the read log against the last published
root R0 and builds a candidate there (R31, R64); the publisher then builds under the root lock with
_buildOn:stamp:candidate:, on the root the previous commit of its group produced (group commit, proto_db
D52). When that root is the transaction's snapshot, nothing changed. Otherwise the database must still
exist (PBConflictError naming no unit), and every precondition of the read log must hold against the
current version: by the diff R0 -> current over the candidate's delta plan (_deltaCheck:on:, R65), or fully
when there is no candidate; the full validation checks the root units first, in recording order
(_rootViolation:expected:in:, rc6 _root_violation), then the ranges (_rangeViolation:in:), then the cell units
(_cellViolation:expected:in:, rc6 _cell_violation); the first that does not hold is the PBConflictError,
naming its unit and the database (R36), with rc6's text. The new version starts from the current objects and mutables: each
written root is set as written (a removed one removed if present), each written cell likewise; a leftover
__intentLog is dropped (R55) and so is a __commitReport, since protoBaseST writes no commit report (D77),
each unless the transaction itself wrote it. version + 1, previous the current version, origin carried,
committedAt max(now, previous committedAt) in UTC.

Tokens (R6): PBTokens of: (preconditions.st). An atom's token is its storage pointer (never loaded); a
plain value's is its exact token, so 1 and 1.0 differ; an absent name is #absent.

The bookkeeping is one immutable PBTxState in an Atom, replaced with swap: (design spec 7.1): the read
log, writes, mwrites and state (#active, #preparing, #committing, #committed, #aborted). writes and mwrites are
persistent _PBWriteMaps (a write costs O(log n)); the log is immutable too. A call reads the base outside
the swap (the base is immutable, so a value or a token read there is exact) and checks, records and
writes inside one swap; so two actors misusing one transaction still see each call happen entirely before
or after the other. The units a root or cell operation records are never fine (R66): recording one never
escalates, so no base read runs inside the swap. A fine unit (a linked collection's) is
recorded with PBReadLog record:expected:in:reading:writing:, which computes an escalation's base token
outside the compare-and-swap."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/keys'.
Import from: 'protobase/codec'.
Import from: 'protobase/preconditions'.
Import from: 'protobase/registry'.
Import from: 'protobase/collections'.
Import from: 'protobase/linking'.
Import from: 'protobase/commitplan'.
Import from: 'protobase/treediff'.
Import from: 'protobase/roots'.
Import from: 'protobase/space'.
Import from: 'protobase/round'.
Import from: 'protobase/binding'.

"=== _PBNameMap, _PBWriteMap ==================================================="

"A map from name to value, in first-insertion order, persistent. Adding a name
 answers a new map in O(log n) and leaves the receiver unchanged. It is a protoST
 value (values phases 1-3, Task 13c fix round 3, decision V-35): its one field,
 _entries, is a ValueMap from name to the ValueSequence { position. value }, fixed
 at birth, so a map held in a shared cell (a schema's parts, a transaction's
 bookkeeping) refuses a reflective write, and every publication into such a cell
 is a whole new map. The order is rebuilt in O(n) when the map is walked or
 answered as a PBFrozenDict (review M5 of plan Task 13: a PBFrozenDict rebuilt on
 every insertion made n insertions cost O(n^2)). _PBWriteMap holds the root
 writes and the cell writes: a later write of a name replaces its value and keeps
 its place, as a Python dict does. The generated constructor _entries: and the
 update with_entries: are engine selectors; initialize takes a Dictionary given to
 either as its ValueMap (no copy)."
Object valueSubclass: #_PBNameMap instanceVariableNames: '_entries'.

_PBNameMap class >> empty
  ^ self _entries: ValueMap new.

_PBNameMap >> initialize
  (_entries isKindOf: Dictionary) ifTrue: [_entries := _entries asValueMap].
  (_entries isKindOf: ValueMap) ifFalse: [
    PBUserError signal: 'A name map holds a ValueMap, not ' , _entries printString].

_PBNameMap >> size
  ^ _entries size.

_PBNameMap >> isEmpty
  ^ _entries isEmpty.

_PBNameMap >> includesKey: aName
  ^ _entries includesKey: aName.

"The value of aName; an absent name signals KeyNotFound."
_PBNameMap >> at: aName
  ^ (_entries at: aName) at: 2.

"A map of the receiver's class that also maps aName to aValue: a new name
 goes last, a known one keeps its place."
_PBNameMap >> _with: aName value: aValue
  | entry position |
  entry := _entries at: aName ifAbsent: [nil].
  position := entry isNil ifTrue: [_entries size + 1] ifFalse: [entry at: 1].
  ^ self with_entries: (_entries withAt: aName put: (ValueSequence with: position with: aValue)).

"A map of the receiver's class without aName (the receiver when it lacks it): the other names keep their order."
_PBNameMap >> _without: aName
  | copy position |
  (_entries includesKey: aName) ifFalse: [^ self].
  copy := Dictionary new.
  position := 0.
  self associations do: [:a |
    a key = aName ifFalse: [
      position := position + 1.
      copy at: a key put: (ValueSequence with: position with: a value)]].
  ^ self with_entries: copy asValueMap.

"name -> value Associations, in first-insertion order."
_PBNameMap >> associations
  | ordered |
  ordered := Array new: _entries size.
  _entries keysAndValuesDo: [:name :entry | ordered at: (entry at: 1) put: name -> (entry at: 2)].
  ^ ordered.

"Evaluates aBlock with each name and its value, in first-insertion order."
_PBNameMap >> keysAndValuesDo: aBlock
  self associations do: [:each | aBlock value: each key value: each value].

"The map as a PBFrozenDict, in first-insertion order."
_PBNameMap >> asFrozenDict
  ^ PBFrozenDict withAssociations: self associations.

"The writes of a transaction: name -> the value written (or PBTxState removed)."
_PBNameMap valueSubclass: #_PBWriteMap.

"A map that maps aName to aValue: last in order when aName is new, in its
 place otherwise."
_PBWriteMap >> with: aName value: aValue
  ^ self _with: aName value: aValue.

"=== PBTxState ================================================================"

"The bookkeeping of a transaction at one moment: immutable; every change
 answers a new PBTxState. log is the read log (a PBReadLog), writes and
 mwrites the root and cell writes (_PBWriteMaps)."
Object subclass: #PBTxState instanceVariableNames: 'log writes mwrites state claim'
  classVariableNames: 'Removed'.

"The removal mark, made once when the module loads. It is a private object,
 never a Symbol: a Symbol is the equal String in protoST (STATUS D35), so
 #removed could not be told from a root holding the string 'removed'."
PBTxState class >> _initializeMarks
  Removed isNil ifTrue: [Removed := Object new].

"What a lookup in the snapshot answers for an absent name (never a value):
 PBTokens missing, the mark whose token is #absent (preconditions.st)."
PBTxState class >> missing
  ^ PBTokens missing.

"The value of writes or mwrites for a removed name."
PBTxState class >> removed
  ^ Removed.

"The state of a new transaction whose read log is aLog: no write, #active."
PBTxState class >> initialWithLog: aLog
  | empty |
  empty := _PBWriteMap empty.
  ^ self basicNew _setLog: aLog writes: empty mwrites: empty state: #active.

"A new state with an empty read log."
PBTxState class >> initial
  ^ self initialWithLog: PBReadLog empty.

PBTxState class >> states
  ^ #(#active #preparing #committing #committed #aborted).

PBTxState >> _setLog: aLog writes: w mwrites: mw state: aSymbol
  "Runs once, on a fresh instance; no claim."
  ^ self _setLog: aLog writes: w mwrites: mw state: aSymbol claim: nil.

"Runs once, on a fresh instance. aClaim is nil or the claim of the transaction (PBTransaction, the semantic operations
 section): { #operation. its token. its undo, a _PBNameMap of cell -> { written before. value then }. nil or the
 name of the exception class whose handler it waits for. the run token of the thread that runs it. the undo of the
 field versions it bound, a _PBNameMap of cell -> { bound before. version then } }, { #reads. the tokens of the
 reads that run }, or #ending."
PBTxState >> _setLog: aLog writes: w mwrites: mw state: aSymbol claim: aClaim
  state isNil ifFalse: [^ PBUserError signal: 'PBTxState is immutable'].
  (PBTxState states includes: aSymbol) ifFalse: [
    ^ PBValidationError signal: 'PBTxState: the state is one of ' , PBTxState states printString , ', not '
      , aSymbol printString].
  log := aLog.
  writes := w.
  mwrites := mw.
  state := aSymbol.
  claim := aClaim.
  ^ self.

"The read log (a PBReadLog)."
PBTxState >> log
  ^ log.

"Root name -> the value written, or PBTxState removed (a _PBWriteMap)."
PBTxState >> writes
  ^ writes.

"Cell name -> the value written, or PBTxState removed (a _PBWriteMap)."
PBTxState >> mwrites
  ^ mwrites.

PBTxState >> state
  ^ state.

"The claim of the transaction (see _setLog:writes:mwrites:state:claim:), nil when none."
PBTxState >> claim
  ^ claim.

"A copy whose claim is aClaim."
PBTxState >> withClaim: aClaim
  ^ PBTxState basicNew _setLog: log writes: writes mwrites: mwrites state: state claim: aClaim.

PBTxState >> isActive
  ^ state == #active.

"The receiver; PBUserError unless it is active (proto_db _check_active)."
PBTxState >> checkActive
  state == #active ifFalse: [
    ^ PBUserError signal: 'The transaction is ' , state asString , '; start a new one'].
  ^ self.

"The receiver while the transaction may still record a precondition: active, or preparing its commit
 (the A-7 records of PBLinking recordPersisted:, rc6 _persisting_links); PBUserError otherwise."
PBTxState >> checkRecording
  (state == #active or: [state == #preparing]) ifFalse: [
    ^ PBUserError signal: 'The transaction is ' , state asString , '; start a new one'].
  ^ self.

"A copy whose read log is aLog."
PBTxState >> withLog: aLog
  ^ PBTxState basicNew _setLog: aLog writes: writes mwrites: mwrites state: state claim: claim.

"A copy whose log also holds the precondition (aUnit, aToken), unless aUnit is recorded (R9). aUnit is
 never fine (a root, presence, names or cell unit): its record never escalates, so it computes no base
 token here, inside a swap (module comment)."
PBTxState >> recording: aUnit expected: aToken
  aUnit isFine ifTrue: [
    ^ PBUserError signal: 'PBTxState recording:expected: takes no fine unit (' , aUnit printString
      , '); record it with PBReadLog record:expected:in:reading:writing:'].
  (log includes: aUnit) ifTrue: [^ self].
  ^ self withLog: (log record: aUnit expected: aToken).

"A copy whose writes map the root aName to aValue (a value, or PBTxState removed)."
PBTxState >> withWrite: aName value: aValue
  ^ PBTxState basicNew _setLog: log writes: (writes with: aName value: aValue) mwrites: mwrites state: state claim: claim.

"A copy whose mwrites map the cell aName to aValue (a value, or PBTxState removed)."
PBTxState >> withMutableWrite: aName value: aValue
  ^ PBTxState basicNew _setLog: log writes: writes mwrites: (mwrites with: aName value: aValue) state: state claim: claim.

"A copy whose mwrites no longer hold the cell aName (the undo of a failed semantic operation)."
PBTxState >> withoutMutableWrite: aName
  ^ PBTxState basicNew _setLog: log writes: writes mwrites: (mwrites _without: aName) state: state claim: claim.

"Whether the transaction has nothing to publish: no root and no cell written
 (proto_db _commit returns at once then, plan call C16)."
PBTxState >> hasNoWrites
  ^ writes isEmpty and: [mwrites isEmpty].

"A copy in the state aSymbol."
PBTxState >> withState: aSymbol
  ^ PBTxState basicNew _setLog: log writes: writes mwrites: mwrites state: aSymbol claim: claim.

PBTxState >> printOn: aStream
  aStream nextPutAll: 'PBTxState('; print: state; nextPutAll: ', '; print: log preconditions size;
    nextPutAll: ' preconditions)'.

PBTxState _initializeMarks.

"=== PBTransaction ============================================================="

Object subclass: #PBTransaction
  instanceVariableNames: 'database snapshotPointer spaceRoot dbRoot objects mutables bookkeeping retry listed key origin binding resolved links prepared built attribution semanticVersions installs installCommit semanticTouched statements reports pendingModel'
  classVariableNames: 'SemanticScope'.

"A transaction on aDatabase's current version (PBDatabase >> newTransaction)."
PBTransaction class >> _on: aDatabase
  ^ self _on: aDatabase attribution: nil.

"A transaction on aDatabase's current version whose commit declares anAttribution (nil: none; rc6
 new_transaction(attribution=), transactions.py:2816): checked first (checkedAttribution:), before the
 database is read."
PBTransaction class >> _on: aDatabase attribution: anAttribution
  | fields space record spaceRoot dbRoot listed order key binding |
  (aDatabase isKindOf: PBDatabase) ifFalse: [
    ^ PBValidationError signal: 'PBTransaction: a PBDatabase was expected, not ' , aDatabase printString].
  fields := self checkedAttribution: anAttribution.
  space := aDatabase space.
  record := space _snapshotRecord.
  spaceRoot := space _spaceRootAt: record.
  dbRoot := space _databaseRootNamed: aDatabase name in: spaceRoot.
  dbRoot isNil ifTrue: [
    ^ PBValidationError signal: 'Database ' , (PBCodec repr: aDatabase name) , ' does not exist'].
  "The space binding (binding.st; proto_db transactions.py:3136-3146): the list the version lists (nil when
   __currentModules is not registry state: its refusal comes at the first resolution; read once per version,
   PBSpaceRegistries >> _listedIn:database:, decision P2-25), the version's key { label. version } and the
   space root's origin (cluster mode); the space binds the database, building nothing, and answers the
   binding this transaction keeps, or nil (a mismatch)."
  listed := space registries _listedIn: dbRoot database: aDatabase name.
  order := space registries orderOf: spaceRoot record: record.
  key := { order first. dbRoot version }.
  binding := listed isNil ifTrue: [nil]
    ifFalse: [space registries started: aDatabase name names: listed key: key origin: order last].
  "The acceptance policy is set before the space's first transaction (G11; PBObjectSpace >> acceptPolicy:)."
  space _transactionBegins.
  ^ self basicNew _setDatabase: aDatabase record: record spaceRoot: spaceRoot root: dbRoot
    listed: listed key: key origin: order last binding: binding attribution: fields.

"The checked fields of the attribution anAttribution gives a transaction (rc6 _checked_attribution,
 transactions.py:598): nil for nil; a PBAttribution's fields (PBAttribution >> asDictionary); any other value
 checked as PBAttribution class >> fields: checks it (a Dictionary, or an Array of Associations), PBValidationError
 'Invalid attribution: <problem>' with rc6's texts otherwise. Answered as an immutable PBFrozenDict in the
 caller's order, as rc6's dict(attribution) keeps it (phase 5 fix wave, final review F8): the order of an Array or
 OrderedCollection of Associations, a PBItemMap or a PBFrozenDict. That order is written: it is the key order of
 the map 'attribution' of every statement the commit stamps (rc6 transactions.py:4167). A Dictionary has no order,
 and a PBAttribution (which rc6 does not take: it is not a mapping) answers its fields by name; both are answered
 in PBAttribution attributionFields order, the order of rc6's as_dict."
PBTransaction class >> checkedAttribution: anAttribution
  | record dict map names |
  anAttribution isNil ifTrue: [^ nil].
  (anAttribution isClassObject not and: [anAttribution isKindOf: PBAttribution])
    ifTrue: [record := anAttribution. map := nil]
    ifFalse: [map := PBAttribution _mapOf: anAttribution. record := PBAttribution fields: map].
  dict := record asDictionary.
  names := (map notNil and: [(map isKindOf: PBItemMap) or: [map isKindOf: PBFrozenDict]])
    ifTrue: [PBItemMap keysOf: map]
    ifFalse: [PBAttribution attributionFields select: [:name | dict includesKey: name]].
  ^ PBFrozenDict withAssociations: (names collect: [:name | name -> (dict at: name)]) asArray.

PBTransaction >> _setDatabase: aDatabase record: aRootRecord spaceRoot: aSpaceRoot root: aDatabaseRoot listed: aList key: aKey origin: anOrigin binding: aBinding attribution: aFieldsOrNil
  "Runs once, on a fresh instance. objects and mutables are read here, as
   ProtoBase's constructor reads them; the binding was taken just before (_on:)."
  bookkeeping isNil ifFalse: [^ PBUserError signal: 'PBTransaction is initialised once'].
  attribution := aFieldsOrNil.
  "The field versions the semantic layer binds (rc6 _semantic_versions): cell name -> record."
  semanticVersions := Atom on: _PBNameMap empty.
  "The cells the semantic operations wrote, in the order of their first write (rc6 _semantic_touched)."
  semanticTouched := Atom on: #().
  listed := aList.
  key := aKey.
  origin := anOrigin.
  binding := aBinding.
  database := aDatabase.
  snapshotPointer := aRootRecord isNil ifTrue: [nil] ifFalse: [aRootRecord pointer].
  spaceRoot := aSpaceRoot.
  dbRoot := aDatabaseRoot.
  objects := aDatabaseRoot objects.
  mutables := aDatabaseRoot mutables.
  "The read log's escalations expect the token of the root's base value (R8, rc6 _base_whole_token)."
  bookkeeping := Atom on: (PBTxState initialWithLog: (PBReadLog wholeToken: [:aRoot | self _baseWholeToken: aRoot])).
  retry := Atom on: nil.
  "The linked copies of the collection roots read (PBLinking; rc6 _linked): root name -> copy."
  links := Atom on: _PBNameMap empty.
  "The index keys the commit's preparation computed for each linked write (_prepareWrites, R24): root
   name -> _PBPreparedKeys."
  prepared := Atom on: _PBNameMap empty.
  "The version of the database root the last build of this transaction's commit made (_buildOn:..., rc6
   _committed_version): its place in the commit order once it is #committed (committedVersion)."
  built := Atom on: nil.
  "The installs and catalog changes the commit merges into the registry roots (install.st, _PBInstallState)."
  installs := Atom on: _PBInstallState empty.
  "What the commit's builds recorded for the space's adoption (rc6 _committed_modules, _committed_key,
   _committed_origin, _recorded): { { the committed list. its key. its origin } of the last build, or nil. the
   lists of every build, an Array }."
  installCommit := Atom on: { nil. #() }.
  "The statements and notes the commit writes (semcommit.st, _PBStatementState; rc6 _statements_pending,
   _statements_change, _notes_pending; phase 5, Task 13)."
  statements := Atom on: _PBStatementState empty.
  "The audits the commit writes and the reports of its commit (semcommit.st, _PBReportState; rc6 _audit_reports,
   _commit_reports; phase 5, Task 12)."
  reports := Atom on: _PBReportState empty.
  "The verified model the commit would write, kept for the pending state it was composed from
   (PBSemanticStore _pendingVerifiedModelOf:): { the _PBInstallState. the statement items. the model }, or nil."
  pendingModel := Atom on: nil.
  ^ self.

"Database.run's attempt this transaction is (cluster/round.st's held retries): aCaller, the one
 object of that run:, and whether a conflict will be retried. Set once, before the block runs."
PBTransaction >> _runAs: aCaller willRetry: aBoolean
  (retry value: { aCaller. aBoolean } ifCurrent: nil) ifFalse: [
    ^ PBUserError signal: 'PBTransaction: the attempt of a run: is set once'].

"The PBDatabase this transaction works on."
PBTransaction >> database
  ^ database.

"The version of the database root this transaction published, which is its place in the commit order (rc6
 committed_version, rc6 spec section 2), or nil when it did not commit or published nothing (a transaction
 without writes, R23). Within a group commit round several transactions share one published space root, but
 each builds its own database version."
PBTransaction >> committedVersion
  bookkeeping value state == #committed ifFalse: [^ nil].
  ^ built value.

"The attribution this transaction's commit declares (rc6 Transaction.attribution, D75): a new Dictionary of
 its fields at each call (agent, and on_behalf_of, activity, source when given), or nil. Answered in any
 state, as rc6's property is."
PBTransaction >> attribution
  | out |
  attribution isNil ifTrue: [^ nil].
  out := Dictionary new.
  attribution keysAndValuesDo: [:name :value | out at: name put: value].
  ^ out.

"=== the semantic layer's hooks (phase 5, Task 6) =============================="

"The field version the semantic layer bound for the entity of the cell aName in this transaction, nil when
 none (rc6 semantic_field_version, transactions.py:3596, under the transaction's lock). Read under a session read's
 claim (_reading:), taken in the swap that checks the transaction, so no operation of another thread starts between
 the check and the read: it never reads a binding an operation in progress may still undo (decision P5-32; Task 11
 fix round 1). PBUserError when the transaction is not active or another thread holds an operation or a staging
 claim on it."
PBTransaction >> semanticFieldVersion: aName
  ^ self _reading: [| map |
    self _activeState.
    map := semanticVersions value.
    (map includesKey: aName) ifTrue: [map at: aName] ifFalse: [nil]].

"Store aRecord as the field version of the cell aName when the one stored is anExpected (nil: none stored),
 compared by identity; answer the one stored afterwards (rc6 set_semantic_field_version, transactions.py:3607,
 a compare-and-set under the transaction's lock). PBUserError when the transaction is not active.

 The check of the claim and the compare-and-set are one step (decision P5-32; Task 11 fix round 1): inside a
 semantic operation of this thread they run under its claim, which excludes every other thread, and the version
 bound before is remembered in the claim, so the operation's undo restores it (rc6 _semantic_undo.versions);
 outside one, the call takes a staging claim for the compare-and-set (_underStagingClaim:), in the swap that checks
 the transaction as any write does. An operation of another thread is refused while it holds; it is never
 interleaved between the check and the set, where its undo would erase the binding."
PBTransaction >> setSemanticFieldVersion: aName expected: anExpected record: aRecord
  | mine |
  mine := self _scopeToken.
  (mine notNil and: [(mine at: 2) == #operation]) ifFalse: [
    ^ self _underStagingClaim: [
      self _betweenClaimAndBinding.
      self _bindFieldVersion: aName expected: anExpected record: aRecord]].
  bookkeeping swap: [:st | | claim undo |
    self _checkWrite: st.
    claim := st claim.
    undo := claim at: 6.
    (undo includesKey: aName)
      ifTrue: [st]
      ifFalse: [| map had |
        map := semanticVersions value.
        had := map includesKey: aName.
        st withClaim: { #operation. claim at: 2. claim at: 3. claim at: 4. claim at: 5.
          undo _with: aName value: { had. had ifTrue: [map at: aName] ifFalse: [nil] } }]].
  self _betweenClaimAndBinding.
  ^ self _bindFieldVersion: aName expected: anExpected record: aRecord.

"The compare-and-set of setSemanticFieldVersion:expected:record:, run under a claim of this thread."
PBTransaction >> _bindFieldVersion: aName expected: anExpected record: aRecord
  | answer |
  semanticVersions swap: [:map | | current |
    current := (map includesKey: aName) ifTrue: [map at: aName] ifFalse: [nil].
    current == anExpected
      ifTrue: [answer := aRecord. map _with: aName value: aRecord]
      ifFalse: [answer := current. map]].
  ^ answer.

"A seam between the claim a field-version binding holds and its compare-and-set: nothing here. A test subclass
 pauses in it to drive another thread's call into that window deterministically (tests/unit/semantic_tx_reads.st,
 Task 11 fix round 1); the claim makes that call a refusal."
PBTransaction >> _betweenClaimAndBinding
  ^ self.

"The value of the root aName, one whose name starts with '__' (reserved for the format: the semantic
 catalog, statements, reports, notes, the module list), in the version this transaction started from, nil
 when absent: read outside the read set (rc6 reads its semantic roots from the transaction's base
 _objects, R37: no application writes them). PBUserError when the transaction is not active."
PBTransaction >> _reservedRoot: aName
  self _activeState.
  ^ objects getAt: aName.

"Record the unit the notes of the entity of the cell aCellName depend on (rc6 _notes_unit,
 transactions.py:4008): the key aCellName of __semanticNotes with the base entry's token, or the root
 __semanticNotes absent while the root does not exist (a first note conflicts with another first note).
 PBUserError when the transaction is not active."
PBTransaction >> _recordNotesOf: aCellName
  | table unit |
  self _activeState.
  table := objects getAt: '__semanticNotes'.
  (table isClassObject not and: [table isKindOf: PBDictionary]) ifFalse: [
    table isNil ifFalse: [^ self].
    unit := self _rootUnit: '__semanticNotes'.
    ^ self _observe: unit token: [PBTokens of: PBTxState missing]].
  unit := PBUnit kind: #key root: '__semanticNotes' key: aCellName index: nil.
  (self _readLog includes: unit) ifTrue: [^ self].
  self _record: unit expected: (table _unitToken: #key key: aCellName).

"The semantic session over this transaction (PBSemanticSession on: self, semsession.st; rc6 semantic(tr)): a new
 session at each call."
PBTransaction >> semanticSession
  ^ PBSemanticSession on: self.

"The semantic model of this transaction (PBModelView, model.st): a view over a new semantic session."
PBTransaction >> model
  ^ PBModelView on: self semanticSession.

"=== semantic operations (phase 5, Task 9; rc6 semantic_operation, transactions.py :3469-3578) ===

 A semantic operation (PBEntityWriter, entitywrites.st) runs inside _semanticOperation:. The outermost one is all or
 nothing in the transaction: when its block signals, every cell write it made is undone (its reads stay in the read
 set: it observed the base, P-A); when it returns, the cells it wrote join semanticTouched (the cells the commit
 checks, PBConstraints checkCommit:) and the first operation that wrote records the catalog roots __currentModules,
 __catalog and __semanticCatalog whole, so a concurrent install makes the commit conflict and a retry checks the
 writes against the new catalog. An operation run inside another of the same thread is nested: it runs in place, and
 only the outermost is undone, as rc6's.

 rc6 holds the transaction's lock for an operation and for every other call of the transaction (a raw write, a read,
 a session read for its whole call, a commit, an abort), so a call of another thread waits for it. protoBaseST takes
 no lock (spec 4; decision P5-32): the claim is part of the transaction's state (PBTxState claim, in the bookkeeping
 Atom), and every call checks it in the same swap that reads or changes that state, so a call of another thread is
 refused with PBUserError, the transaction unchanged, never applied in the middle of the operation:
   - an operation claims the transaction alone ({ #operation. token. undo. handler }); while it runs, every call of
     another thread is refused: an operation, a raw write (setMutable:, newMutable:, removeMutable:, a root write),
     a read (getMutable:, getRootObject:, ...), a session read, a commit and an abort;
   - a session read claims it shared ({ #reads. tokens }) for its whole call: reads of other threads run, while an
     operation, a raw write, a commit or an abort of another thread is refused until every read has returned;
   - a commit claims it for good (#ending) before its semantic checks, so no write lands between the checks and the
     commit (an operation or a raw write after it is refused with the ending text).
 Which calls are this thread's is told by SemanticScope, a ScopedValue holding the tokens of the claims this thread
 holds, one per transaction; a call holding the claim's token runs, nested in place. So the outcome is rc6's, or a
 refusal; it never depends on timing, and no interleaving rc6's lock forbids is ever observed.

 An error that leaves the operation ends it (undone, released) before any outer handler runs (a handler runs before
 the stack unwinds, and with the ScopedValue unbound): run:'s abort, or the caller's own, finds the transaction as it
 was and unclaimed, as rc6's finally clause leaves it. A handler that resumes that error does not resume the
 operation: its next call of the transaction is refused (the ended text). A resumable exception that is not an error
 (a Warning) leaves the operation running while its handler decides: the claim names the exception class; the
 handler's resume resumes the operation, its return ends it. The handler, on the operation's thread, reads the
 transaction as rc6's reentrant lock lets it, when both run inside a run: of the transaction (the run token the
 operation's claim records; a handler sees only the bindings of its own on:do:, so outside a run: it cannot be told
 from another thread); its writes are refused, and so is every call of another thread, with a text that says so.

 Install and catalog staging is a write under the same claim (_stage:over:): the commit's #ending claim freezes it."

"Makes the nesting scope's ScopedValue, once, when the module loads (default nil: no claim held)."
PBTransaction class >> _initializeSemanticScope
  SemanticScope isNil ifTrue: [SemanticScope := ScopedValue default: nil].

PBTransaction _initializeSemanticScope.

"The claim on this transaction now (nil, #ending, { #reads. tokens } or an operation's { #operation. token. undo.
 handler. run token. versions undo }): read only, for the tests that check what a read's claim holds
 (tests/unit/semantic_rows_probed.st, the undo log)."
PBTransaction >> _bookkeepingClaim
  ^ bookkeeping value claim.

"The token of the claim this thread holds on this transaction ({ the transaction. #operation | #read }), or nil."
PBTransaction >> _scopeToken
  ^ (SemanticScope value ifNil: [#()])
    detect: [:token | token first == self and: [(token at: 2) ~~ #run]] ifNone: [nil].

"The token of the run: (or newTransactionDo:) of this transaction whose block this thread runs ({ the transaction.
 #run }), or nil. It claims nothing: it tells the handler of a Warning signalled inside an operation, which sees the
 bindings of its own on:do: only (protoST dynamic bindings, rule 4), from another thread, when both the operation and
 the handler run inside that block (see _check:writing:)."
PBTransaction >> _runToken
  ^ (SemanticScope value ifNil: [#()]) detect: [:token | token first == self and: [(token at: 2) == #run]] ifNone: [nil].

"aBlock's value as the block of a run: or newTransactionDo: of this transaction (PBDatabase >>
 _transactionDo:caller:willRetry:attribution:)."
PBTransaction >> _runDuring: aBlock
  ^ self _holding: { self. #run } during: aBlock.

"aBlock's value with aToken held by this thread too."
PBTransaction >> _holding: aToken during: aBlock
  ^ SemanticScope value: (SemanticScope value ifNil: [#()]) , { aToken } during: aBlock.

"Whether the running code is inside a semantic operation of this transaction, on this thread."
PBTransaction >> _inSemanticOperation
  | token |
  token := self _scopeToken.
  ^ token notNil and: [(token at: 2) == #operation].

"aState, after checking that this thread may read through it: active, and no operation of another thread holds the
 transaction (decision P5-32; see above). PBUserError otherwise."
PBTransaction >> _check: aState
  ^ self _check: aState writing: false.

"aState, after checking that this thread may change it: as _check:, and no session read of another thread runs."
PBTransaction >> _checkWrite: aState
  ^ self _check: aState writing: true.

PBTransaction >> _check: aState writing: isWrite
  | claim mine |
  aState checkActive.
  claim := aState claim.
  mine := self _scopeToken.
  (mine notNil and: [(mine at: 2) == #operation and: [claim isNil or: [claim == #ending or: [(claim at: 2) ~~ mine]]]])
    ifTrue: [^ PBUserError signal: 'The semantic operation of this transaction ended when an error left it; a handler'
      , ' that resumes the error does not resume the operation (decision P5-32)'].
  claim isNil ifTrue: [^ aState].
  claim == #ending ifTrue: [
    isWrite ifTrue: [^ PBUserError signal: 'The transaction is ending; start a new one'].
    ^ aState].
  (claim at: 1) == #staging ifTrue: [
    ^ PBUserError signal: 'Another thread stages an install or a catalog change of this transaction; protoBaseST '
      , 'refuses a concurrent call rather than waiting for it (decision P5-32)'].
  (claim at: 1) == #operation ifTrue: [
    (claim at: 2) == mine ifTrue: [^ aState].
    (claim at: 4) notNil ifTrue: [
      ((claim at: 5) notNil and: [(claim at: 5) == self _runToken]) ifTrue: [
        "The operation's own thread, in the handler of its exception (the operation waits for it): as rc6's
         reentrant lock, it reads; a change would escape the operation's undo, so it is refused."
        isWrite ifFalse: [^ aState].
        ^ PBUserError signal: 'A semantic operation of this transaction waits for its handler of a ' , (claim at: 4)
          , '; the handler may read the transaction, not change it (decision P5-32)'].
      ^ PBUserError signal: 'A semantic operation of this transaction waits for a handler of its ' , (claim at: 4)
        , '; the transaction refuses other calls until the handler returns (decision P5-32)'].
    ^ PBUserError signal: 'Another thread runs a semantic operation of this transaction; protoBaseST refuses a '
      , 'concurrent call rather than waiting for it (decision P5-32)'].
  (isWrite and: [((claim at: 2) allSatisfy: [:token | token == mine]) not]) ifTrue: [
    ^ PBUserError signal: 'Another thread runs a semantic read of this transaction; protoBaseST refuses a concurrent'
      , ' write rather than waiting for it (decision P5-32)'].
  ^ aState.

"aState, after checking that this thread may end the transaction (aVerb, commit or abort): refused with rc6's text
 inside one of its semantic operations of this thread (rc6 _check_can_end, the transaction stays active), and with
 PBUserError while another thread runs an operation or a read of it, or while its operation waits for a handler."
PBTransaction >> _checkEnd: aState verb: aVerb
  | claim mine |
  aState checkActive.
  claim := aState claim.
  mine := self _scopeToken.
  (mine notNil and: [(mine at: 2) == #operation]) ifTrue: [
    (claim notNil and: [claim ~~ #ending and: [(claim at: 2) == mine]]) ifFalse: [self _check: aState].
    ^ PBUserError signal: 'Cannot ' , aVerb , ' the transaction inside one of its semantic operations; ' , aVerb
      , ' after the operation returns'].
  claim isNil ifTrue: [^ aState].
  claim == #ending ifTrue: [^ PBUserError signal: 'The transaction is ending; start a new one'].
  (claim at: 1) == #staging ifTrue: [
    ^ PBUserError signal: 'Cannot ' , aVerb , ' the transaction while another thread stages an install or a catalog '
      , 'change of it; protoBaseST refuses rather than waiting for it (decision P5-32)'].
  (claim at: 1) == #operation ifTrue: [
    (claim at: 4) notNil ifTrue: [
      ^ PBUserError signal: 'Cannot ' , aVerb , ' the transaction while one of its semantic operations waits for a '
        , 'handler of its ' , (claim at: 4) , '; ' , aVerb , ' after the handler returns (decision P5-32)'].
    ^ PBUserError signal: 'Cannot ' , aVerb , ' the transaction while another thread runs one of its semantic '
      , 'operations; protoBaseST refuses rather than waiting for it (decision P5-32)'].
  ((claim at: 2) allSatisfy: [:token | token == mine]) ifTrue: [^ aState].
  ^ PBUserError signal: 'Cannot ' , aVerb , ' the transaction while another thread runs one of its semantic '
    , 'reads; protoBaseST refuses rather than waiting for it (decision P5-32)'.

"aBlock as a semantic operation of this transaction (see above); its value. PBUserError when the transaction is not
 active (its text), when another thread holds a claim on it, or inside a session read of this thread."
PBTransaction >> _semanticOperation: aBlock
  | mine token ok result runner |
  mine := self _scopeToken.
  mine notNil ifTrue: [
    (mine at: 2) == #operation ifTrue: [self _checkWrite: bookkeeping value. ^ aBlock value].
    ^ PBUserError signal: 'A semantic operation cannot start inside a semantic read of the same transaction '
      , '(decision P5-32)'].
  token := { self. #operation }.
  runner := self _runToken.
  bookkeeping swap: [:st | (self _checkWrite: st) withClaim: { #operation. token. _PBNameMap empty. nil. runner. _PBNameMap empty }].
  ok := false.
  [[result := self _holding: token during: [| value |
      value := aBlock value.
      "The success bookkeeping runs inside the operation: a failure in it takes the undo path."
      self _semanticSucceeded: token.
      value].
    ok := true]
     on: Exception do: [:e |
       ((e isKindOf: Error) or: [e isResumable not])
         ifTrue: [self _endSemanticOperation: token undo: true. e pass]
         ifFalse: [| answer |
           self _semanticOperation: token handling: e class name asString.
           [answer := e outer] ensure: [self _semanticOperation: token handling: nil].
           e resume: answer]]]
    ensure: [self _endSemanticOperation: token undo: ok not].
  ^ result.

"Mark the claim of the operation aToken as waiting for a handler of the exception class aNameOrNil (nil: running)."
PBTransaction >> _semanticOperation: aToken handling: aNameOrNil
  bookkeeping swap: [:st | | claim |
    claim := st claim.
    ((claim isKindOf: Array) and: [(claim at: 1) == #operation and: [(claim at: 2) == aToken]])
      ifTrue: [st withClaim: { #operation. aToken. claim at: 3. aNameOrNil. claim at: 5. claim at: 6 }]
      ifFalse: [st]].

"End the operation aToken claimed, once, in one swap: undo its writes when isUndo, then release the claim. Nothing
 when it already ended (the error handler ended it before the ensure block runs). The field versions it bound are
 restored first, while the claim still holds (no other thread binds one meanwhile: binding is a write of an
 operation), as rc6's _semantic_undo.versions restores them."
PBTransaction >> _endSemanticOperation: aToken undo: isUndo
  | held |
  held := bookkeeping value claim.
  (isUndo and: [(held isKindOf: Array) and: [(held at: 1) == #operation and: [(held at: 2) == aToken]]]) ifTrue: [
    (held at: 6) isEmpty ifFalse: [
      semanticVersions swap: [:map | | out |
        out := map.
        (held at: 6) keysAndValuesDo: [:name :undo |
          out := (undo at: 1) ifTrue: [out _with: name value: (undo at: 2)] ifFalse: [out _without: name]].
        out]]].
  bookkeeping swap: [:st | | claim current |
    claim := st claim.
    ((claim isKindOf: Array) and: [(claim at: 1) == #operation and: [(claim at: 2) == aToken]])
      ifTrue: [
        current := st.
        isUndo ifTrue: [
          (claim at: 3) keysAndValuesDo: [:name :undo |
            current := (undo at: 1)
              ifTrue: [current withMutableWrite: name value: (undo at: 2)]
              ifFalse: [current withoutMutableWrite: name]]].
        current withClaim: nil]
      ifFalse: [st]].

"Before the outermost semantic operation's first write of the cell aName: remember it as the transaction has it (rc6
 _note_undo). Nothing outside an operation."
PBTransaction >> _noteSemanticWrite: aName
  | mine |
  mine := self _scopeToken.
  (mine notNil and: [(mine at: 2) == #operation]) ifFalse: [^ self].
  bookkeeping swap: [:st | | claim undo |
    self _checkWrite: st.
    claim := st claim.
    undo := claim at: 3.
    (undo includesKey: aName)
      ifTrue: [st]
      ifFalse: [| had |
        had := st mwrites includesKey: aName.
        st withClaim: { #operation. claim at: 2.
          undo _with: aName value: { had. had ifTrue: [st mwrites at: aName] ifFalse: [nil] }. claim at: 4.
          claim at: 5. claim at: 6 }]].

"rc6 semantic_changes (transactions.py :3544): each cell the semantic operation this thread runs on the transaction
 wrote so far, with its value before the operation in the transaction's view: { name. record or nil (absent) }, in
 the order of the first write. The value a cell had in the base, when the operation's first write found no write of
 the transaction, is read from the base without a precondition (rc6 _mutables.get_at). #() outside an operation."
PBTransaction >> _semanticBefore
  | claim mine out |
  mine := self _scopeToken.
  (mine notNil and: [(mine at: 2) == #operation]) ifFalse: [^ #()].
  claim := bookkeeping value claim.
  ((claim isKindOf: Array) and: [(claim at: 1) == #operation and: [(claim at: 2) == mine]]) ifFalse: [^ #()].
  out := OrderedCollection new.
  (claim at: 3) keysAndValuesDo: [:name :undo | | previous |
    previous := (undo at: 1) ifTrue: [undo at: 2] ifFalse: [self snapshotMutable: name].
    out addLast: { name. previous == PBTxState missing ifTrue: [nil] ifFalse: [previous] }].
  ^ out asArray.

"The cells the outermost operation aToken wrote join semanticTouched, in the order of their first write; the first
 operation that wrote records the catalog roots whole (rc6 _read_catalog_roots). Runs inside the operation."
PBTransaction >> _semanticSucceeded: aToken
  | writes |
  writes := bookkeeping value claim at: 3.
  writes isEmpty ifTrue: [^ self].
  #('__currentModules' '__catalog' '__semanticCatalog') do: [:name |
    self _observe: (self _rootUnit: name) token: [PBTokens of: (objects getAt: name default: PBTxState missing)]].
  semanticTouched swap: [:names | | out |
    out := names asOrderedCollection.
    writes keysAndValuesDo: [:name :undo | (out includes: name) ifFalse: [out addLast: name]].
    out asArray].

"aBlock's value as a session read of this transaction (rc6 holds the transaction's lock for a session call): a
 shared claim for its whole call, so no operation, raw write, commit or abort of another thread runs in its middle;
 in place inside an operation or a read of this thread, and unclaimed once the transaction is ending."
PBTransaction >> _reading: aBlock
  | token claimed answer |
  self _scopeToken notNil ifTrue: [^ aBlock value].
  token := { self. #read }.
  bookkeeping swap: [:st | | claim |
    self _check: st.
    claim := st claim.
    claimed := claim isNil or: [claim ~~ #ending and: [(claim at: 1) == #reads]].
    claimed
      ifTrue: [st withClaim: { #reads. (claim isNil ifTrue: [#()] ifFalse: [claim at: 2]) , { token } }]
      ifFalse: [st]].
  claimed ifFalse: [^ aBlock value].
  [answer := self _holding: token during: aBlock] ensure: [
    bookkeeping swap: [:st | | claim rest |
      claim := st claim.
      ((claim isKindOf: Array) and: [(claim at: 1) == #reads])
        ifTrue: [
          rest := (claim at: 2) reject: [:each | each == token].
          st withClaim: (rest isEmpty ifTrue: [nil] ifFalse: [{ #reads. rest }])]
        ifFalse: [st]]].
  ^ answer.

"run:'s cleanup when an exception leaves its block (PBDatabase >> _transactionDo:caller:willRetry:attribution:;
 fix round 2): the transaction is aborted whatever claim another thread holds on it, so the exception reaches the
 caller unchanged and the transaction is never left active. abort refuses while another thread runs an operation or
 a session read of it (decision P5-32); this one does not wait for it either: that thread's next call is refused
 with the ended-transaction text, as any call after an abort. Nothing when the transaction already ended."
PBTransaction >> _abortLeaving
  "Never inside a semantic operation of this thread (ledger line 117): run: calls it from its cleanup, after the
   exception left the block and so every operation the block ran (_semanticOperation: ends its claim in its own
   ensure: first). It does not check the claim: another thread's claim does not stop it, by the rule above."
  bookkeeping swap: [:st | st state == #active ifTrue: [st withState: #aborted] ifFalse: [st]].

"The cells the transaction's semantic operations wrote, in the order of their first write (rc6 semantic_touched)."
PBTransaction >> semanticTouched
  ^ semanticTouched value.

"The semantic checks of the commit (rc6 _check_semantic_commit, :3580): while the transaction is still active,
 before it leaves that state and outside the root, when its semantic operations wrote cells: PBConstraints
 checkCommit: (constraints.st), whose answer, the reports of the warned and audited rules the commit violates
 (PBRules commitReports:touched:items:reader:, phase 5, Task 12), the build writes into __commitReport and
 __semanticWriteReports. What it reads is recorded as preconditions. A refusal aborts the transaction and is
 signalled. So does any other exit that leaves the checks unfinished (an Exception that is not an Error, a
 process terminated while they run): the transaction, which holds the commit's #ending claim here, is aborted
 rather than left active and claimed, where every later call, abort included, would be refused."
PBTransaction >> _checkSemanticCommit
  | checker |
  (semanticTouched value isEmpty and: [statements value changes not]) ifTrue: [^ self].
  self _activeState.
  checker := Smalltalk at: #PBConstraints.
  [[| found |
    "checkCommit: audits the statement changes first (rc6 check_commit calls audit_transaction before it reads the
     touched cells), then checks the touched entities, if any."
    found := checker checkCommit: self.
    semanticTouched value isEmpty ifFalse: [
      "Under the commit's #ending claim: no staging step of any thread runs here (decision P5-32)."
      reports swap: [:current | current withCommitReports: found]]] on: Error do: [:e |
     bookkeeping swap: [:current | current withState: #aborted].
     e pass]]
    ifCurtailed: [bookkeeping swap: [:current | current isActive ifTrue: [current withState: #aborted] ifFalse: [current]]].

"=== the runtime registry: installs and the catalog (phase 5, Task 7; install.st) ===

 rc6 transactions.py:3694-3961. The installs and catalog changes are kept in the transaction's Atom of a
 _PBInstallState and merged add-if-absent into the registry roots at commit (_mergedRegistryInto:current:,
 from _appliedOn:log:), against the roots current then, never through the read set."

"The install state staging reads (installModule:, catalogObject:, setCatalogObject:to:): the current one, or, once
 the commit froze it (_freezeInstalls, right after #preparing), the ended-transaction PBUserError. A staging step
 that read the state before the freeze fails its compare-and-set against the frozen one, reads again and is refused
 here: an install either is in the value the commit publishes or is refused, never lost (review fix round 1)."
PBTransaction >> _stagingState
  | state |
  state := installs value.
  "A frozen state is reached only once the commit left #active, so _activeState refuses first with the
   ended-transaction text; the PBUserError after it is a defence kept on purpose (ledger line 117): were the freeze
   ever moved before the #preparing swap, staging would still be refused, never lost."
  state isFrozen ifTrue: [self _activeState. ^ PBUserError signal: 'The transaction is committing; start a new one'].
  ^ state.

"Install aNext in place of aState, the install state this staging step read, under the claim (decision P5-32;
 fix round 2): true when installed, false when aState is no longer current (the step reads again). The step claims
 the transaction for the one compare-and-set ({ #staging. token. the claim it found }), in the swap that checks the
 claim as any write does, so it is refused while another thread runs an operation or a session read, and once a
 commit claimed the transaction (#ending): the commit's claim is the freeze of the installs, since no staging step
 starts after it, and one that started before makes the commit refuse. A session read of this thread keeps its
 claim, restored after the step. Inside an operation of this thread, whose claim already excludes every other
 thread, the compare-and-set runs under it."
PBTransaction >> _stage: aNext over: aState
  ^ self _stage: aNext over: aState in: installs.

"_stage:over: for the Atom anAtom (installs, or the statements of Task 13)."
PBTransaction >> _stage: aNext over: aState in: anAtom
  | mine |
  mine := self _scopeToken.
  (mine notNil and: [(mine at: 2) == #operation]) ifTrue: [
    self _checkWrite: bookkeeping value.
    ^ anAtom value: aNext ifCurrent: aState].
  ^ self _underStagingClaim: [anAtom value: aNext ifCurrent: aState].

"aBlock's value with this thread holding a staging claim on the transaction ({ #staging. token. the claim it
 found }), taken in the swap that checks the claim as any write does (_checkWrite:) and restored after aBlock: a
 session read of this thread keeps its claim. While it holds, every call of another thread is refused (decision
 P5-32). Outside an operation of this thread only."
PBTransaction >> _underStagingClaim: aBlock
  | token previous answer |
  token := { self. #staging }.
  bookkeeping swap: [:st | previous := (self _checkWrite: st) claim. st withClaim: { #staging. token. previous }].
  [answer := aBlock value] ensure: [
    bookkeeping swap: [:st | | claim |
      claim := st claim.
      ((claim isKindOf: Array) and: [(claim at: 1) == #staging and: [(claim at: 2) == token]])
        ifTrue: [st withClaim: previous]
        ifFalse: [st]]].
  ^ answer.

"The commit's start (_commitThrough:, after the #preparing swap): the install state is frozen, so every later read
 of it by the commit (the intention test, the pre-pass, the build, the written atoms, the adoption) reads one value,
 and staging is refused from here on."
PBTransaction >> _freezeInstalls
  installs swap: [:current | current frozen].
  statements swap: [:current | current frozen].
  reports swap: [:current | current frozen].

"=== statements and notes (phase 5, Task 13; rc6 transactions.py :3960-4060) ===

 A statement write or a note is staged in the transaction's _PBStatementState (semcommit.st) by compare-and-set
 inside a semantic operation of this thread (_semanticOperation:, the claim of decision P5-32: every call of another
 thread is refused while it holds), with the units it records; the commit stamps the statements and merges the notes
 under the root (_appliedOn:log:)."

"The statement state the commit writes: the current one (read without a claim: an immutable value)."
PBTransaction >> _statementState
  ^ statements value.

"The statement state a write stages over: refused once the commit froze it (_stagingState's text)."
PBTransaction >> _stagingStatements
  | state |
  state := statements value.
  state isFrozen ifTrue: [self _activeState. ^ PBUserError signal: 'The transaction is committing; start a new one'].
  ^ state.

"The verified model kept for this transaction's pending installs and statements, or nil when it was composed for
 another pending state (or never). Both states are immutable values replaced as a whole, so their identity names one
 composition: a function of the version read, the installs and the statements staged."
PBTransaction >> _pendingModelFor: anInstallState items: anItems
  | kept |
  kept := pendingModel value.
  kept isNil ifTrue: [^ nil].
  ((kept at: 1) == anInstallState and: [(kept at: 2) == anItems]) ifFalse: [^ nil].
  ^ kept at: 3.

"Keep aModel as the verified model of the pending state anInstallState and anItems (replacing what was kept)."
PBTransaction >> _keepPendingModel: aModel for: anInstallState items: anItems
  pendingModel swap: [:current | { anInstallState. anItems. aModel }].
  ^ aModel.

"The pending statement items as rc6's _pending_items gives them (transaction nil, sequence their position)."
PBTransaction >> _pendingStatementItems
  ^ statements value pendingItems.

"Add the checked statement anItem to the commit (rc6 _add_statement, :3966): refused when a pending statement of this
 transaction already supersedes the statement anItem supersedes; records the root __semanticStatements with its base
 token, and, when isChanging (the in-force set changes), __semanticCatalog too: a concurrent statement write conflicts
 the commit, and so does a concurrent catalog change of an acceptance. Runs as one semantic operation of this thread."
PBTransaction >> _addStatement: anItem changes: isChanging
  ^ self _semanticOperation: [| done |
    done := false.
    [done] whileFalse: [| state target |
      state := self _stagingStatements.
      target := anItem at: 'supersedes' ifAbsent: [nil].
      (target notNil and: [state items anySatisfy: [:each | (each at: 'supersedes' ifAbsent: [nil]) = target]]) ifTrue: [
        ^ PBValidationError signal: 'The statement ' , (PBCodec _pyRepr: target)
          , ' is already superseded in this transaction'].
      ({ PBStatements statementsRoot } , (isChanging ifTrue: [{ PBCatalogItems catalogRoot }] ifFalse: [#()])) do: [:name |
        self _observe: (self _rootUnit: name) token: [PBTokens of: (objects getAt: name default: PBTxState missing)]].
      done := self _stage: (state withItem: anItem changes: isChanging) over: state in: statements].
    anItem at: 'id'].

"Add to the commit the note aName of the entity of the cell aCellName with the checked canonical aValueOrNil (nil
 removes it; rc6 _add_note, :4038): records the entity's key in __semanticNotes (_recordNotesOf:) and the catalog
 roots, whole (R37): the note was checked against this version's catalog, so a concurrent declaration of its name
 conflicts the commit and its retry is refused. Inside a semantic operation of this thread."
PBTransaction >> _addNote: aCellName name: aName value: aValueOrNil
  ^ self _semanticOperation: [| done |
    self _recordNotesOf: aCellName.
    #('__currentModules' '__catalog' '__semanticCatalog') do: [:name |
      self _observe: (self _rootUnit: name) token: [PBTokens of: (objects getAt: name default: PBTxState missing)]].
    done := false.
    [done] whileFalse: [| state |
      state := self _stagingStatements.
      done := self _stage: (state withNote: aCellName name: aName value: aValueOrNil) over: state in: statements].
    nil].

"Add the audit report aReport (a PBItemMap of rc6's fields) of aRule to the commit, which stores it under aRule in
 __semanticReports, replacing the rule's earlier one (rc6 _add_audit_report, :3988): records the key aRule of
 __semanticReports with the base entry's token, so a concurrent audit of the same rule conflicts the commit, or the
 root absent while it does not exist (a first report conflicts with another first report); a root that is not a
 Dictionary is PBCorruptionError. Runs as one semantic operation of this thread (decision P5-32); the report is about
 the version the audit read, never recomputed."
PBTransaction >> _addAuditReport: aRule report: aReport
  ^ self _semanticOperation: [| table unit done |
    table := PBSemanticSession reportTableValue: (objects getAt: PBSemanticSession reportsRoot)
      root: PBSemanticSession reportsRoot.
    table isNil
      ifTrue: [
        unit := self _rootUnit: PBSemanticSession reportsRoot.
        self _observe: unit token: [PBTokens of: PBTxState missing]]
      ifFalse: [
        unit := PBUnit kind: #key root: PBSemanticSession reportsRoot key: aRule index: nil.
        (self _readLog includes: unit) ifFalse: [self _record: unit expected: (table _unitToken: #key key: aRule)]].
    done := false.
    [done] whileFalse: [| state |
      state := self _stagingReports.
      done := self _stage: (state withAudit: aRule report: aReport) over: state in: reports].
    nil].

"Stage the audit report aReport of aRule at commit (PBSemanticCommit auditTransaction:, the audit of a promoted or new
 type's rules; phase 5, Task 14), as _addAuditReport:report: does but under the commit's own #ending claim, where no
 semantic operation starts (decision P5-32): the key aRule of __semanticReports (or the absent root) is recorded, and
 the report staged before the commit freezes the reports."
PBTransaction >> _stageCommitAudit: aRule report: aReport
  | table unit |
  table := PBSemanticSession reportTableValue: (objects getAt: PBSemanticSession reportsRoot)
    root: PBSemanticSession reportsRoot.
  table isNil
    ifTrue: [
      unit := self _rootUnit: PBSemanticSession reportsRoot.
      self _observe: unit token: [PBTokens of: PBTxState missing]]
    ifFalse: [
      unit := PBUnit kind: #key root: PBSemanticSession reportsRoot key: aRule index: nil.
      (self _readLog includes: unit) ifFalse: [self _record: unit expected: (table _unitToken: #key key: aRule)]].
  "Under the commit's #ending claim: no staging step of any thread runs here (decision P5-32)."
  reports swap: [:current | current withAudit: aRule report: aReport].
  ^ nil.

"The report state an audit stages over: refused once the commit froze it (_stagingState's text)."
PBTransaction >> _stagingReports
  | state |
  state := reports value.
  state isFrozen ifTrue: [self _activeState. ^ PBUserError signal: 'The transaction is committing; start a new one'].
  ^ state.

"The notes of the entity of the cell aCellName this transaction writes, an Array of name -> value (nil: removed), in
 the order written (rc6 _semantic_notes overlays them on the base's)."
PBTransaction >> _pendingNotesOf: aCellName
  ^ statements value notesOf: aCellName.

"Install the registry module aName at commit, with the dependencies the list lacks (rc6 install_module,
 transactions.py:3694). The modules reachable from aName through their depends are looked up in the space's
 module directory (their declarations compiled now, outside every lock, and kept by the transaction for its
 commit); the modules the list lacks are added, base first when the list lacks it (R205), then dependencies
 before the modules that need them, and a catalog object (a PBObject whose parents are its registry name) is made
 for each registry name their extensions introduce that has none. The resulting list must build a registry. A
 module outside the space's allowed set (PBModuleDirectory >> allowing:) or a dependency cycle is
 PBValidationError, a module the directory has no Smalltalk version of PBNotSupportedError naming it; nothing of a
 refused install stays pending. Installing an installed module adds only what it lacks (idempotent); there is no
 uninstall. An install whose commit writes the semantic catalog (rc6 merged_model answers a model: the list
 contributes semantic declarations and the version has no catalog, or the version's catalog lacks a module of the
 list) composes it here, at the call, over the snapshot's catalog and statements, and audits what it adds to the
 stored types (PBSemanticCommit prepareInstall:registry:stored:, F9): every refusal of rc6's install signals here,
 before anything is staged, and the commit merges the catalog under the root (mergeCatalogUnderRoot:with:names:changes:).
 PBUserError when the transaction is not active; PBUnexpectedError with the space root held (no user code runs
 there, P-C)."
PBTransaction >> installModule: aName
  | directory preparedCatalog |
  PBPurity checkNotHoldingRoot: 'installModule:'.
  self _activeState.
  "rc6 install_module: its compilation runs user code (a module's class methods), never inside an operation."
  self _inSemanticOperation ifTrue: [
    ^ PBUserError signal: 'Cannot install a module inside a semantic operation of the transaction; install it before '
      , 'or after the operation'].
  PBSemanticWriteGate check: #installModule.
  directory := database space moduleDirectory.
  [true] whileTrue: [| state installed plan additions introduced candidate stored registry found catalog news |
    state := self _stagingState.
    installed := self _installedNamesIn: state.
    plan := PBInstallPlan for: aName installed: installed modules: directory.
    additions := plan first.
    introduced := plan last.
    candidate := installed , (additions collect: [:each | each key]).
    stored := PBCatalogModel fromAtoms: (_PBTransactionVersion on: self).
    found := state declarations.
    registry := nil.
    additions notEmpty
      ifTrue: [
        found := self _declarations: candidate in: directory over: found.
        registry := PBRegistry _build: (PBRegistry _checkList: candidate) declarations: found]
      ifFalse: [
        (stored notNil and: [(PBRegistry _sortByCodePoint: (stored at: 'module_set') asArray)
            ~= (PBRegistry _sortByCodePoint: installed asSet asArray)]) ifTrue: [
          found := self _declarations: installed in: directory over: found.
          registry := PBRegistry _build: (PBRegistry _checkList: installed) declarations: found]].
    "The audit's reads of the family's cells are preconditions of the commit (rc6 audit_install, D73). They stay when
     nothing is staged below (the stage fails and the loop plans again, or a later check refuses): rc6 reads them
     through the transaction before its lock step and leaves them too (ledger line 95); a precondition only makes a
     commit conflict, never lets one through."
    preparedCatalog := PBSemanticCommit prepareInstall: self registry: registry stored: stored.
    catalog := PBRegistryRoots catalogIn: objects.
    news := (introduced reject: [:name | (state newFor: name) notNil or: [catalog notNil and: [(catalog at: name) notNil]]])
      collect: [:name | name -> (PBObject withAll: #() parents: { name })].
    "Validated: from here only the claim's check signals, so a refused install leaves nothing pending."
    (self _stage: (state adding: additions catalog: news validated: candidate registry: registry declarations: found
          semantic: preparedCatalog)
        over: state)
      ifTrue: [^ self]].

"The declarations of the modules anArray, aDictionary's (module name -> declaration, the ones compiled before)
 completed from aModuleDirectory: a new Dictionary. Compiling a declaration runs the module's class methods
 (user code), so it is refused with the space root held (P-C)."
PBTransaction >> _declarations: anArray in: aModuleDirectory over: aDictionary
  | missing out |
  missing := anArray reject: [:each | aDictionary includesKey: each].
  missing isEmpty ifTrue: [^ aDictionary].
  PBPurity checkNotHoldingRoot: 'the compilation of a module declaration'.
  anArray do: [:each | aModuleDirectory checkAllowed: each explicit: false].
  out := Dictionary new.
  aDictionary keysAndValuesDo: [:name :declaration | out at: name put: declaration].
  (PBRegistry declarationsOf: missing in: aModuleDirectory) keysAndValuesDo: [:name :declaration |
    out at: name put: declaration].
  ^ out.

"The installed module names, in installation order, as this transaction sees them: its version's list (base
 first, R235), then its own installs (rc6 installed_modules, transactions.py:3801). Not recorded in the read set, so
 a concurrent install never makes this transaction conflict; getRootObject: '__currentModules' shows the same list,
 but as an ordinary read, which a concurrent install makes conflict (R241). A __currentModules that is not registry
 state is PBCorruptionError. PBUserError when the transaction is not active."
PBTransaction >> installedModules
  self _activeState.
  ^ self _installedNamesIn: installs value.

PBTransaction >> _installedNamesIn: aState
  ^ (PBRegistryRoots listedModulesIn: objects) , aState names.

"Whether this transaction installs modules (its own pending installs), read without a precondition (rc6
 installs_pending)."
PBTransaction >> installsPending
  ^ installs value additions notEmpty.

"The install state (a _PBInstallState) this transaction holds now: for the commit and the semantic session."
PBTransaction >> _installState
  ^ installs value.

"The catalog object of the registry name aName as this transaction sees it (its own update or new object
 included), or nil (rc6 catalog_object, transactions.py:3899). Not recorded in the read set: an entry is never
 removed, and is replaced only by a version of itself (R189). A catalog object this transaction's own install
 created is handed out here; if a concurrent install commits another one for the same name first, this commit then
 conflicts instead of leaving the object handed out unreachable from the catalog. A name that is not a non-empty
 String is PBValidationError; a __catalog that is not registry state PBCorruptionError. PBUserError when the
 transaction is not active."
PBTransaction >> catalogObject: aName
  | catalog |
  PBModuleDeclaration _checkName: aName what: 'A registry name'.
  self _activeState.
  [true] whileTrue: [| state new update |
    state := self _stagingState.
    new := state newFor: aName.
    new isNil
      ifTrue: [
        update := state updateFor: aName.
        update notNil ifTrue: [^ update last].
        catalog := PBRegistryRoots catalogIn: objects.
        ^ catalog isNil ifTrue: [nil] ifFalse: [catalog at: aName]]
      ifFalse: [(self _stage: (state giving: aName) over: state) ifTrue: [^ new]]].

"Replace the catalog object of the registry name aName with anObject at commit (rc6 set_catalog_object,
 transactions.py:3922; R189). anObject must be a PBObject (exactly that class, rc6's DBObject) with aName still
 among its persisted parents, typically (aTransaction catalogObject: aName) withAll: { ... }; otherwise
 PBValidationError with rc6's texts, and so is a name without a catalog object. A new version is a new atom with a
 new oid (D18): the entry's continuity is the root, not the object (R190). When the entry was changed by a
 concurrent commit since this transaction's snapshot, the commit is PBConflictError (the first updater wins), also
 for a name this transaction's own install introduces that a concurrent install adds first (review N-1): an update
 is never silently dropped. Installs that add other names never conflict with it. PBUserError when the transaction
 is not active."
PBTransaction >> setCatalogObject: aName to: anObject
  | parents |
  "A catalog change staged inside a semantic operation would not be undone by the operation's undo, and the only user
   code that runs inside one is an intent (or a handler of its warning): refused there, as installModule: is
   (decision P5-38 (b); rc6 allows it and keeps it when the operation is undone)."
  self _inSemanticOperation ifTrue: [
    ^ PBUserError signal: 'Cannot set a catalog object inside a semantic operation of the transaction (a running '
      , 'intent); set it before or after the operation'].
  PBSemanticWriteGate check: #setCatalogObject.
  PBModuleDeclaration _checkName: aName what: 'A registry name'.
  (anObject isClassObject not and: [anObject class == PBObject]) ifFalse: [
    ^ PBValidationError signal: 'The catalog object of ' , (PBCodec _pyRepr: aName) , ' must be a DBObject, not '
      , (PBRegistryRoots _pyTypeName: anObject)].
  parents := anObject _persistedParents.
  (parents notNil and: [parents asArray anySatisfy: [:each | (each isString and: [each isSymbol not]) and: [each = aName]]])
    ifFalse: [
      ^ PBValidationError signal: 'The catalog object of ' , (PBCodec _pyRepr: aName) , ' must keep '
        , (PBCodec _pyRepr: aName) , ' among its parents'].
  self _activeState.
  [true] whileTrue: [| state next |
    state := self _stagingState.
    (state newFor: aName) notNil
      ifTrue: [next := state replacingNew: aName with: anObject]
      ifFalse: [| catalog existing |
        catalog := PBRegistryRoots catalogIn: objects.
        existing := catalog isNil ifTrue: [nil] ifFalse: [catalog at: aName].
        existing isNil ifTrue: [
          ^ PBValidationError signal: (PBCodec _pyRepr: aName) , ' has no catalog object; install a module that extends it'].
        next := state updating: aName pointer: existing pointer with: anObject].
    (self _stage: next over: state) ifTrue: [^ self]].

"The registry root aName ('__currentModules' or '__catalog') as this transaction sees it: its version's, with this
 transaction's pending installs and catalog changes (rc6 _registry_view, review M-6). Unsaved; never the value
 written at commit."
PBTransaction >> _registryView: aName
  | state merged stored |
  state := installs value.
  aName = PBRegistryRoots modulesRoot ifTrue: [
    stored := PBRegistryRoots modulesIn: objects.
    merged := PBRegistryMerge mergedModuleList: stored additions: state additions.
    ^ merged ifNil: [stored]].
  merged := PBRegistryMerge mergedCatalog: (PBRegistryRoots catalogIn: objects) additions: state catalogNew given: #()
    updates: state updates.
  ^ merged ifNil: [PBRegistryRoots catalogIn: objects].

"A reference to the version this transaction reads (bytes; PBDatabase >> snapshotAt:, proto_db snapshot_ref)."
PBTransaction >> snapshotRef
  ^ PBSnapshotRef encodeKind: 'snapshot' database: database name root: dbRoot pointer origin: dbRoot origin.

"The pointer of the SpaceRoot the transaction started from."
PBTransaction >> _snapshotPointer
  ^ snapshotPointer.

"The PBSpaceRoot the transaction started from."
PBTransaction >> _spaceRoot
  ^ spaceRoot.

"The PBDatabaseRoot of the version the transaction reads."
PBTransaction >> _root
  ^ dbRoot.

"=== the registry ============================================================="

"The registry this transaction resolves through (proto_db Transaction.registry, transactions.py:3820-3858):
 nil when its version lists no module; the registry of the binding it kept at the start when that binding is
 for the version's list (built at the first call, shared by every transaction on that binding); otherwise
 the space's answer for the list (PBSpaceRegistries >> boundFor:names:key:origin:), which is the mismatch
 PBValidationError when the space never adopted the list (another process installed a module: call
 PBObjectSpace >> reloadRegistry:). A __currentModules that is not registry state is PBCorruptionError here,
 at the first resolution, never at the start; a listed module this image has no Smalltalk version of is
 PBNotSupportedError 'Database <db> lists modules this process cannot load: ...'. The registry found is kept
 for the transaction's life (a reload afterwards changes it for later transactions only); a refusal is not
 kept; a transaction that installs modules resolves through the registry of its pending list instead (built by
 installModule:, rc6 _resolution_registry). Usable after the transaction ended."
PBTransaction >> registry
  ^ self _registryFor: installs value.

"The registry this transaction resolves through when its pending installs are anInstallState (registry reads the
 current one; the pending model is composed for the state it is kept for, PBSemanticStore)."
PBTransaction >> _registryFor: anInstallState
  | names found |
  "A transaction that installs modules resolves through the registry of its own pending list, validated by its
   last install that added modules (rc6 _resolution_registry, keyed on the number of installs)."
  anInstallState additions isEmpty ifFalse: [^ anInstallState registry].
  found := resolved.
  found isNil ifFalse: [^ found].
  names := PBRegistryRoots listedModulesIn: objects.
  names isEmpty ifTrue: [^ nil].
  found := (binding notNil and: [binding _names = names])
    ifTrue: [database space registries registryOf: binding database: database name]
    ifFalse: [database space registries boundFor: database name names: names key: key origin: origin].
  ^ self _publishResolved: found.

"Keeps aRegistry as the registry this transaction resolves through unless one is kept, by a compare-and-swap
 from nil; answers the one kept."
PBTransaction >> _publishResolved: aRegistry
  self compareAndSet: #resolved from: nil to: aRegistry.
  ^ resolved.

"aRecord seen through this transaction's registry (a PBObjectView, extensions.st): Python's o.name of an
 object of the transaction, or inside with tr:. The registry is asked for at the first lookup that needs
 it, never here (decision P2-2)."
PBTransaction >> view: aRecord
  ^ PBObjectView record: aRecord reader: self.

"The registry a view made by this transaction reads through (the reader protocol of PBObjectView)."
PBTransaction >> _readerRegistry
  ^ self registry.

"What decides this transaction's registry, compared by PBObjectView >> = without building it, as PBSnapshot >>
 _registryKey: { the space's module directory. the module names the version lists, sorted by code point, or
 nil when the list is not registry state }; two readers of one key resolve with equal registries (R257).
 The key says which registry a reader resolves with once it can resolve, not that it can: a stale
 transaction (its list never adopted by the space) has the key of a snapshot of the same list, so their
 views of one record are equal, although the transaction's lookups raise the mismatch until
 PBObjectSpace >> reloadRegistry: adopts the list, and the snapshot's answer. After the reload the
 transaction resolves with a registry equal to the snapshot's, so = never relates views that would answer
 differently; a module the directory cannot load makes both raise alike."
PBTransaction >> _registryKey
  ^ { database space moduleDirectory. listed isNil ifTrue: [nil] ifFalse: [PBRegistry _sortByCodePoint: listed] }.

"True until the transaction is committed or aborted."
PBTransaction >> isActive
  ^ bookkeeping value isActive.

"The current PBTxState, after checking it is active (PBUserError otherwise)."
PBTransaction >> _activeState
  ^ self _check: bookkeeping value.

"The read log (a PBReadLog, preconditions.st): its preconditions answer unit -> token in
 first-observation order (rc6 tr._read_log). In any state: a test-visible diagnostic."
PBTransaction >> _readLog
  ^ bookkeeping value log.

"=== units ===================================================================="

PBTransaction >> _rootUnit: aName
  ^ PBUnit kind: #root root: aName key: nil index: nil.

PBTransaction >> _cellUnit: aName
  ^ PBUnit kind: #cell root: nil key: aName index: nil.

"Whether the root aName, whose base value is aValue, is a collection root (rc6 R1, N5): present, not
 reserved, and an instance of a fine-grained class (PBLinking isFineGrained:). A read of it records
 #rootPresence and answers a linked copy; any other root records #root (R37)."
PBTransaction >> _isCollectionRoot: aName value: aValue
  aValue == PBTxState missing ifTrue: [^ false].
  (aName beginsWith: '__') ifTrue: [^ false].
  (aValue isClassObject not and: [aValue isKindOf: PBIndexedCollection]) ifFalse: [^ false].
  ^ PBLinking isFineGrained: aValue class.

"The #rootPresence unit of aName."
PBTransaction >> _presenceUnit: aName
  ^ PBUnit kind: #rootPresence root: aName key: nil index: nil.

"The linked copy of the collection root aName whose base value is aValue (rc6 _linked_copy, R40, R41): one
 per root and transaction, the first made kept (a racing reader answers the copy the first installed). It
 is a new stub of aValue's record, outside every cache, carrying the PBLink; the atom of the base is never
 touched."
PBTransaction >> _linkedCopyOf: aValue root: aName
  | map copy link |
  map := links value.
  (map includesKey: aName) ifTrue: [^ map at: aName].
  link := PBLink transaction: self root: aName basePointer: aValue pointer.
  copy := aValue pointer isNil
    ifTrue: [aValue _versionWith: #()]
    ifFalse: [aValue class unloadedAt: aValue pointer storage: aValue _storage].
  copy _setLink: link intentions: nil whole: false.
  links swap: [:current |
    (current includesKey: aName) ifTrue: [copy := current at: aName. current]
      ifFalse: [current _with: aName value: copy]].
  ^ copy.

"The value of the root aRootName in the transaction's base (rc6 _base_root_value), PBTxState missing when
 absent: the source of a fine unit's expected token when the version's own value composes the base's with
 its changes (PBLinking recordKey:key:kind:fromBase:, R18)."
PBTransaction >> _baseRootValue: aRootName
  ^ objects getAt: aRootName default: PBTxState missing.

"The expected token of the #whole unit of aRootName: the token of its base value (R8, rc6
 _base_whole_token). The read log's escalations ask it, outside any compare-and-swap."
PBTransaction >> _baseWholeToken: aRootName
  ^ PBTokens of: (objects getAt: aRootName default: PBTxState missing).

"Records (aUnit, aToken) into the read log, unless aUnit is recorded, while the transaction is active:
 the record of a read of a linked collection (PBLinking, R44), fine units included (R66), whose
 escalation's base token PBReadLog computes outside the compare-and-swap. Once the transaction is not
 active (preparing its commit, committing, ended) it records nothing and signals nothing (rc6 R47: a read
 through a linked version after its transaction ended is a plain read; PBLink >> isValid answers the same
 before the record, and this state test closes the race between the two)."
PBTransaction >> _record: aUnit expected: aToken
  (self _plants: #unrecorded kind: aUnit kind) ifTrue: [^ self].
  PBReadLog record: aUnit expected: aToken in: bookkeeping
    reading: [:st | st state == #active ifTrue: [st log] ifFalse: [nil]]
    writing: [:st :aLog | st withLog: aLog].

"Records the range aRange (covering aCoveredOrNil, a range it contains: a window that grew) into the read log
 while the transaction is active, as _record:expected: records a unit (R47: nothing once it is not active;
 R66: a range counts toward the escalation of its root)."
PBTransaction >> _recordRange: aRange covers: aCoveredOrNil
  (self _plants: #unrecorded kind: #range) ifTrue: [^ self].
  PBReadLog recordRange: aRange covers: aCoveredOrNil in: bookkeeping
    reading: [:st | st state == #active ifTrue: [st log] ifFalse: [nil]]
    writing: [:st :aLog | st withLog: aLog].

"As _record:expected:, while the transaction is active or preparing its commit (A-7, PBLinking
 recordPersisted:)."
PBTransaction >> _recordPersisted: aUnit expected: aToken
  (self _plants: #unrecorded kind: aUnit kind) ifTrue: [^ self].
  PBReadLog record: aUnit expected: aToken in: bookkeeping
    reading: [:st | st checkRecording log] writing: [:st :aLog | st withLog: aLog].

"Records the non-fine aUnit, unless recorded, with the token aTokenBlock answers (evaluated outside the
 swap, only when the current state does not hold the unit), while the transaction is active."
PBTransaction >> _observe: aUnit token: aTokenBlock
  | token |
  (self _plants: #unrecorded kind: aUnit kind) ifTrue: [^ self].
  (bookkeeping value log includes: aUnit) ifTrue: [^ self].
  token := aTokenBlock value.
  bookkeeping swap: [:st | (self _check: st) recording: aUnit expected: token].

"=== roots ===================================================================="

"The value of the root aName (nil when absent; rc6 get_root_object). The transaction's own write comes
 first and records nothing (R9). A collection root (_isCollectionRoot:value:) records #rootPresence,
 expecting the type name of its class (a concurrent replacement by another class, or by a plain value,
 conflicts, R12), and answers its linked copy, whose reads record their own units (R40, R44). Any other
 root records #root with the token of its base value, #absent for an absent root (R37)."
PBTransaction >> getRootObject: aName
  | st value |
  PBPurity checkNotExtracting: 'getRootObject:'.
  _PBNameCheck check: aName what: 'root'.
  st := self _activeState.
  (st writes includesKey: aName) ifTrue: [^ self _written: (st writes at: aName)].
  value := objects getAt: aName default: PBTxState missing.
  (self _isCollectionRoot: aName value: value) ifTrue: [
    self _observe: (self _presenceUnit: aName) token: [value class typeName].
    ^ self _linkedCopyOf: value root: aName].
  self _observe: (self _rootUnit: aName) token: [PBTokens of: value].
  "A registry root read by a transaction that installs or changes the catalog: the read is recorded as any
   other, and the answer is the pending view (rc6 _registry_view, review M-6)."
  (((aName = PBRegistryRoots modulesRoot) or: [aName = PBRegistryRoots catalogRoot]) and: [installs value isPending])
    ifTrue: [^ self _registryView: aName].
  ^ value == PBTxState missing ifTrue: [nil] ifFalse: [value].

"The names of the roots as this transaction sees them, sorted. Records #rootNames with the token of the
 base's name tuple: a concurrent creation or removal of any root conflicts, a change of a root's value
 does not (rc6 root_names)."
PBTransaction >> rootNames
  PBPurity checkNotExtracting: 'rootNames'.
  self _activeState.
  self _observe: (PBUnit kind: #rootNames root: nil key: nil index: nil)
    token: [PBTokens of: (PBTuple withAll: objects keys)].
  ^ self _namesOf: objects written: self _activeState writes.

"=== mutable cells ============================================================"

"The value of the mutable cell aName (nil when absent): the transaction's own write, else the base's
 value, whose first observation records #cell (rc6 get_mutable)."
PBTransaction >> getMutable: aName
  | value seen |
  PBPurity checkNotExtracting: 'getMutable:'.
  _PBNameCheck check: aName what: 'mutable'.
  seen := self _cellObservation: aName.
  bookkeeping swap: [:st | | current |
    current := self _check: st.
    value := self _mutableView: aName in: current base: seen first.
    self _observeCell: aName in: current token: seen last].
  ^ value == PBTxState missing ifTrue: [nil] ifFalse: [value].

"The value of the mutable cell aName in the base (nil when absent): never the transaction's own write,
 and not recorded (rc6 snapshot_mutable). A caller that needs the read validated at commit reads the cell
 with getMutable: too."
PBTransaction >> snapshotMutable: aName
  PBPurity checkNotExtracting: 'snapshotMutable:'.
  _PBNameCheck check: aName what: 'mutable'.
  self _activeState.
  ^ mutables getAt: aName.

"The names of the mutable cells as this transaction sees them, sorted. Records #cellNames with the token
 of the base's name tuple (rc6 mutable_names)."
PBTransaction >> mutableNames
  PBPurity checkNotExtracting: 'mutableNames'.
  self _activeState.
  self _observe: (PBUnit kind: #cellNames root: nil key: nil index: nil)
    token: [PBTokens of: (PBTuple withAll: mutables keys)].
  ^ self _namesOf: mutables written: self _activeState mwrites.

"=== writes ==================================================================="

"PBValidationError when the root name aName starts with '__': those roots are reserved for
 the format (the runtime registry's, proto_db _check_not_reserved): an application never
 writes nor removes one."
PBTransaction >> _checkNotReserved: aName
  (aName beginsWith: '__') ifTrue: [
    ^ PBValidationError signal: 'Root names starting with ''__'' are reserved for the format, not ' , (PBCodec repr: aName)].

"Sets the root aName to aValue at commit (rc6 set_root_object): the root is replaced, and its #root unit
 records the base's token (absent included), also when the root was not read: at commit the root must
 still hold its base value, or the commit conflicts (R11: no last writer wins, no merge). A collection
 built separately replaces the root too. The checks come in proto_db's order: the name, the '__' prefix
 the format reserves, the value (PBCodec canonical:for: with the holder Root 'name'), and only then the
 state."
PBTransaction >> setRootObject: aName value: aValue
  | value |
  _PBNameCheck check: aName what: 'root'.
  self _checkNotReserved: aName.
  value := PBCodec canonical: aValue for: ['Root ' , (PBCodec repr: aName)].
  (self _isLinkedWrite: value root: aName) ifTrue: [^ self _linkedWrite: aName value: value].
  self _write: aName value: value.

"Whether aValue written to the root aName is a linked write (rc6 set_root_object, R45): a version linked
 to this transaction and to aName itself. A linked version of another root or of another transaction is
 a replacement like any value (#root). The test runs no code of the value's class (P-C: the build asks it
 under the root): the value must be of the class of this transaction's linked copy of aName (class
 identity), and then it carries that copy's PBLink, which every version made from the copy shares."
PBTransaction >> _isLinkedWrite: aValue root: aName
  | map copy |
  map := links value.
  (map includesKey: aName) ifFalse: [^ false].
  copy := map at: aName.
  aValue class == copy class ifFalse: [^ false].
  ^ aValue _link == copy _link.

"The linked write of aValue to the root aName (R45, R46): no #root unit (its intentions are reapplied on
 the current collection at commit, R34); a version marked whole (an unlisted operation, P-B) records the
 #whole unit of aName instead, expecting the base's token, and is published as is. A version that index
 definition changes alone made (definitions only, R69) records nothing here: its commit's preparation
 records the #whole unit and may catch it up (_prepareWrites)."
PBTransaction >> _linkedWrite: aName value: aValue
  (aValue _isWhole and: [aValue _isDefinitionsOnly not]) ifTrue: [
    self _activeState.
    (self _readLog isWhole: aName) ifFalse: [
      self _record: (PBLinking wholeUnitOf: aName) expected: (self _baseWholeToken: aName)]].
  bookkeeping swap: [:st | (self _checkWrite: st) withWrite: aName value: aValue].

"Removes the root aName at commit (rc6 remove_root_object): records #root with the base's token, so a
 concurrent change, removal or creation (when absent in the base) conflicts. The name is checked, then
 the '__' prefix the format reserves, then the state."
PBTransaction >> removeRootObject: aName
  _PBNameCheck check: aName what: 'root'.
  self _checkNotReserved: aName.
  self _write: aName value: PBTxState removed.

"Records the #root unit of aName (rc6 _observe_root) and the write of aValue (a value or PBTxState
 removed), in one swap."
PBTransaction >> _write: aName value: aValue
  | unit token |
  unit := self _rootUnit: aName.
  (bookkeeping value log includes: unit) ifFalse: [
    token := PBTokens of: (objects getAt: aName default: PBTxState missing)].
  bookkeeping swap: [:st | | current |
    current := self _checkWrite: st.
    ((current log includes: unit) or: [self _plants: #unrecorded kind: #root])
      ifFalse: [current := current recording: unit expected: token].
    current withWrite: aName value: aValue].

"Creates the mutable cell aName holding aValue at commit and answers its PBMutableObject (rc6
 new_mutable). The cell is observed first (its absence recorded, R8), so a concurrent creator makes one
 of the two commits conflict; an existing cell is PBValidationError, after its observation is recorded."
PBTransaction >> newMutable: aName value: aValue
  | value exists seen |
  _PBNameCheck check: aName what: 'mutable'.
  value := PBCodec canonical: aValue for: ['Mutable ' , (PBCodec repr: aName)].
  seen := self _cellObservation: aName.
  bookkeeping swap: [:st | | current |
    current := self _checkWrite: st.
    exists := (self _mutableView: aName in: current base: seen first) ~~ PBTxState missing.
    current := self _observeCell: aName in: current token: seen last.
    exists ifTrue: [current] ifFalse: [current withMutableWrite: aName value: value]].
  exists ifTrue: [^ PBValidationError signal: 'Mutable ' , (PBCodec repr: aName) , ' already exists'].
  ^ PBMutableObject name: aName.

"Sets the existing mutable cell aName to aValue at commit (rc6 set_mutable): stored as written, never
 merged. An absent cell is PBValidationError. The precondition is the cell's base value: any concurrent
 change or removal of the cell is a conflict, also for a set without a prior read, and also when aValue
 is the base value (R10)."
PBTransaction >> setMutable: aName value: aValue
  | value absent seen |
  _PBNameCheck check: aName what: 'mutable'.
  value := PBCodec canonical: aValue for: ['Mutable ' , (PBCodec repr: aName)].
  seen := self _cellObservation: aName.
  bookkeeping swap: [:st | | current |
    current := self _checkWrite: st.
    absent := (self _mutableView: aName in: current base: seen first) == PBTxState missing.
    current := self _observeCell: aName in: current token: seen last.
    absent ifTrue: [current] ifFalse: [current withMutableWrite: aName value: value]].
  absent ifTrue: [
    ^ PBValidationError signal: 'Mutable ' , (PBCodec repr: aName) , ' does not exist; create it with newMutable:value:'].

"Removes the existing mutable cell aName at commit (rc6 remove_mutable); an absent cell is
 PBValidationError. The precondition is the cell's base value: a cell changed or removed meanwhile by a
 concurrent commit is a conflict."
PBTransaction >> removeMutable: aName
  | absent seen |
  _PBNameCheck check: aName what: 'mutable'.
  seen := self _cellObservation: aName.
  bookkeeping swap: [:st | | current |
    current := self _checkWrite: st.
    absent := (self _mutableView: aName in: current base: seen first) == PBTxState missing.
    current := self _observeCell: aName in: current token: seen last.
    absent ifTrue: [current] ifFalse: [current withMutableWrite: aName value: PBTxState removed]].
  absent ifTrue: [^ PBValidationError signal: 'Mutable ' , (PBCodec repr: aName) , ' does not exist'].

"=== factories ================================================================"

"A new empty collection of aClass, while the transaction is active, bound to the space's storage
 (PBAtom >> _publishStorage:; rc6: its context is the transaction). Assigned to a root, it replaces it,
 compared against the base (R11)."
PBTransaction >> _new: aClass
  self _activeState.
  ^ aClass new _publishStorage: database space storage.

PBTransaction >> newList
  ^ self _new: PBList.

PBTransaction >> newDictionary
  ^ self _new: PBDictionary.

PBTransaction >> newHashDictionary
  ^ self _new: PBHashDictionary.

PBTransaction >> newSet
  ^ self _new: PBSet.

PBTransaction >> newCountedSet
  ^ self _new: PBCountedSet.

"A new PBObject with the attributes anArray (name -> value Associations), as
 proto_db's new_object(**attributes)."
PBTransaction >> newObject: anArray
  self _activeState.
  ^ (PBObject withAll: anArray) _publishStorage: database space storage.

"=== the end =================================================================="

"Discards the transaction: nothing is published. PBUserError when it already
 ended."
PBTransaction >> abort
  bookkeeping swap: [:st | (self _checkEnd: st verb: 'abort') withState: #aborted].

"Commits the writes (design spec 7.3; rc6 spec section 8, R31-R36): the transaction is closed
 (_prepareCommit: its linked collections' intentions sealed, its read log closed, R23), then the
 pre-pass runs here, in the caller, without the space root (_prepass, R31): the preconditions are
 validated against the last published root R0 (a failure is PBConflictError and nothing is queued) and the
 writes applied on it, as a candidate. The space's publisher then decides the commit under the root: a
 candidate built on the very root it finds is published as it is, with no validation and no storage read
 (R64); on any other root it is validated by the diff R0 -> R1 (R65) and its writes reapplied (R32, R34);
 with no candidate, the preconditions are validated fully against that root (pre-flight F31). This call queues
 the commit on the space's round runner as a PBCommitEntry (round.st) and
 waits for its Future (PBObjectSpace >> _commitEntry:): the runner decides
 the commits queued together as one group (proto_db D52) and, while the root
 lock is held by another holder, retries with timers until the commit's
 deadline, lockTimeout after it was queued (CC10); it never waits (ruling
 R19). Inside an actor the wait here is nested in ensure:, so it blocks the
 actor's worker, which helps other actors meanwhile; it does not suspend the
 actor. willRetry is false, and the entry its own caller, unless the
 transaction is an attempt of run: (the cluster round's held retries,
 cluster/round.st; the standalone round reads neither). A transaction with no writes publishes
 nothing and never conflicts (R23, plan call C16). PBConflictError when a precondition does not hold
 (the database removed included); PBTimeoutError when the root lock is not
 taken within the space's lockTimeout; PBOutcomeUnknownError when the
 publish failed and its outcome could not be decided. The transaction ends
 either way: committed, or aborted after a failure (proto_db commit)."
PBTransaction >> commit
  | space |
  space := database space.
  ^ self _commitThrough: [:entry | space _commitEntry: entry].

"commit, with aBlock given the PBCommitEntry in place of the space's queue: the space's commit sends it to
 _commitEntry:, which queues it on the round runner and waits; a test's group mode (tests/conformance
 _scenario_ops.st, rc6 tests/support/modes.py) publishes it from inside a round, as that round's first entry.
 The transaction is #committed when aBlock returns, #aborted when it signals."
PBTransaction >> _commitThrough: aBlock
  | st committed space unknown |
  "The commit claims the transaction for good before its semantic checks (decision P5-32): no operation and no
   write of any thread lands between the checks and the commit."
  bookkeeping swap: [:current | (self _checkEnd: current verb: 'commit') withClaim: #ending].
  self _checkSemanticCommit.
  bookkeeping swap: [:current | st := current checkActive. current withState: #preparing].
  self _freezeInstalls.
  committed := false.
  unknown := false.
  space := database space.
  [| catchUps |
   catchUps := self _prepareCommit.
   bookkeeping swap: [:current | st := current. current withState: #committing].
   "R23: no intention, nothing validated, nothing published; module installs and catalog changes count as
    intentions (rc6 N3)."
   (st hasNoWrites and: [installs value isPending not and: [statements value isEmpty and: [reports value hasAudits not]]])
     ifFalse: [
     [self _submitThrough: aBlock catchUps: catchUps space: space]
       on: PBOutcomeUnknownError do: [:e | unknown := true. e pass].
     self _rebindAfterCommit].
   committed := true]
    ensure: [
      self _endInstallCommit: (committed or: [unknown == true]).
      bookkeeping swap: [:current | current withState: (committed ifTrue: [#committed] ifFalse: [#aborted])]].

"The pre-pass and the submission of the commit (_commitThrough:), run again when a merge of the registry roots
 needs declarations this transaction never compiled (a module a concurrent commit installed, _PBDeclarationsNeeded),
 or the merge of the semantic catalog needs the Module items of a committed list (_PBModuleItemsNeeded): they are
 compiled and computed here, outside the root, and the lock step runs again on the root current then, at most
 PBTransaction importRounds times (rc6 _IMPORT_ROUNDS, review I-1), then PBConflictError with rc6's text."
PBTransaction >> _submitThrough: aBlock catchUps: catchUps space: space
  PBTransaction importRounds timesRepeat: [| needed |
    needed := nil.
    ["R31: the pre-pass, in the caller; a conflict here never takes the space root."
     | candidate |
     candidate := self _prepass: catchUps.
     aBlock value: (PBCommitEntry transaction: self
       willRetry: (retry value isNil ifTrue: [false] ifFalse: [retry value last])
       caller: (retry value isNil ifTrue: [nil] ifFalse: [retry value first])
       deadline: space _deadline candidate: candidate)]
      on: _PBDeclarationsNeeded do: [:e | needed := e. e return: nil].
    needed isNil ifTrue: [^ self].
    self _compileDeclarationsOfCurrentList.
    (needed isKindOf: _PBModuleItemsNeeded) ifTrue: [self _prepareItemsOfCurrentList]].
  ^ (PBConflictError text: 'Modules were installed concurrently through ' , PBTransaction importRounds printString
    , ' attempts of this commit; retry it' unit: nil database: database name) signal.

"The bound of the rounds of a commit whose merge needs declarations compiled outside the root (rc6 _IMPORT_ROUNDS)."
PBTransaction class >> importRounds
  ^ 64.

"Outside the root: the declarations of every module the database's last published root lists, compiled into the
 install state (rc6 _import_for_commit). A failure is the error of the union (_unionConflict:error:): the merged
 list cannot be built."
PBTransaction >> _compileDeclarationsOfCurrentList
  | record root names state found |
  record := database space _publishedRecordFor: self.
  record isNil ifTrue: [^ self].
  root := (self _publishedDatabase: record) last.
  names := PBRegistryRoots listedModulesIn: root objects.
  [state := installs value.
   found := [self _declarations: names in: database space moduleDirectory over: state declarations]
     on: PBDBError do: [:e | ^ (self _unionConflict: names error: e) signal].
   installs value: (state withDeclarations: found) ifCurrent: state] whileFalse.

"Outside the root (P-C, P5-6): the Module item of every module of the list the commit would publish over the
 database's last published root (that root's list with this transaction's additions it lacks, as the merge builds
 it, _mergedRegistryInto:current:), from the declarations compiled for it (_compileDeclarationsOfCurrentList), kept
 in the install state's prepared catalog (_PBPreparedInstall >> withMerged:items:) for the merge under the root. A
 list whose registry does not build is the error of the union (_unionConflict:error:). rc6 composes these items under
 its lock from the modules it imports there (_commit_registry); protoBaseST never reads a declaration under the root
 (decision P5-30)."
PBTransaction >> _prepareItemsOfCurrentList
  | record root currentList |
  record := database space _publishedRecordFor: self.
  "No root this node knows (ledger line 99): never on a standalone space, whose merge asked for the items of the list
   of the root it read; on a cluster node that knows no committed root yet. Nothing is computed, and the lock step
   runs again: _submitThrough:catchUps:space: bounds the rounds (importRounds), then refuses with a retryable
   PBConflictError, so this return can neither loop nor publish a list without its items."
  record isNil ifTrue: [^ self].
  root := (self _publishedDatabase: record) last.
  currentList := PBRegistryRoots modulesIn: root objects.
  PBPurity checkNotHoldingRoot: 'the Module items of a committed list'.
  [| state merged names found registry items semanticPrepared |
   state := installs value.
   merged := PBRegistryMerge mergedModuleList: currentList additions: state additions.
   names := merged notNil ifTrue: [merged names] ifFalse: [currentList isNil ifTrue: [#()] ifFalse: [currentList names]].
   "The declarations of exactly this list, read from the same published root: a commit published after
    _compileDeclarationsOfCurrentList read its own may list modules that call never compiled."
   registry := [found := self _declarations: names in: database space moduleDirectory over: state declarations.
       PBRegistry _build: (PBRegistry _checkList: names) declarations: found]
     on: PBDBError do: [:e | ^ (self _unionConflict: names error: e) signal].
   items := PBItemMap new.
   names do: [:name | items at: name put: (PBCatalogItems moduleItem: name in: registry)].
   semanticPrepared := (state semantic ifNil: [_PBPreparedInstall empty]) withMerged: names items: items.
   installs value: ((state withDeclarations: found) withSemantic: semanticPrepared) ifCurrent: state] whileFalse.

"After a published commit that installed modules: this space binds the database to the list it committed (the
 merged one), its registry built on need, so it never mismatches itself (rc6 rebind, spec 14 item 4)."
PBTransaction >> _rebindAfterCommit
  | committed |
  installs value additions isEmpty ifTrue: [^ self].
  committed := installCommit value first.
  committed isNil ifTrue: [^ self].
  database space registries rebind: database name names: (committed at: 1) registry: nil key: (committed at: 2)
    origin: (committed at: 3).

"The commit ended (aBoolean: published): every list its builds recorded is no longer pending, and the last one is
 adopted when the commit published it or its outcome is unknown (rc6 committed, transactions.py:4363)."
PBTransaction >> _endInstallCommit: aBoolean
  | recorded |
  recorded := installCommit value last.
  recorded isEmpty ifTrue: [^ self].
  database space registries committed: database name recorded: recorded published: (aBoolean ifTrue: [recorded last] ifFalse: [nil]).

"=== the pre-pass (in the caller) =============================================="

"The catch-up state of one collection root whose only operations in the transaction are index definition
 changes (rc6 _CatchUp, R69): the committed collection its written version was last brought to (the base,
 then each caught-up R0), that version, and the names of the indexes it adds (built over that collection's
 elements) and removes relative to the base. A value: a round answers a new one (previous:version:). It
 lives in one commit's pre-pass only (PBTransaction >> _commitThrough:)."
Object subclass: #_PBCatchUp instanceVariableNames: 'previous version added removed'.

_PBCatchUp class >> previous: aPrevious version: aVersion added: anAdded removed: aRemoved
  ^ self basicNew _setPrevious: aPrevious version: aVersion added: anAdded removed: aRemoved.

_PBCatchUp >> _setPrevious: aPrevious version: aVersion added: anAdded removed: aRemoved
  previous := aPrevious.
  version := aVersion.
  added := anAdded.
  removed := aRemoved.
  ^ self.

_PBCatchUp >> previous
  ^ previous.

_PBCatchUp >> version
  ^ version.

_PBCatchUp >> added
  ^ added.

_PBCatchUp >> removed
  ^ removed.

"The state after a round that brought the version to aPrevious, as aVersion."
_PBCatchUp >> previous: aPrevious version: aVersion
  ^ self class previous: aPrevious version: aVersion added: added removed: removed.

"Loads, here in the caller, what publishing a candidate on aSpaceRoot reads beyond what the pre-pass
 already walked: the round writes the new database root into the space root's database map, whose index
 set (empty: an engine map holds no index) that write consults. Loaded now, the round that publishes the
 candidate reads nothing from the storage (R64, R39)."
PBTransaction >> _preloadForCandidate: aSpaceRoot
  | set |
  set := aSpaceRoot databases _indexes.
  (set notNil and: [set isSaved]) ifTrue: [set _loaded].
  ^ self.

"The pre-pass (rc6 _prepass, R31, R64; commitplan.st), in the caller, without the space root: the last
 published root R0 (PBObjectSpace >> _publishedRecordFor:), every precondition validated against it (a
 failure signals PBConflictError before anything is queued: the root lock is never taken, R31), the writes
 applied on it (_appliedOn:, reapplying the linked writes when R0 is not the base, R34), answered as a
 PBCandidate with the PBDeltaPlan of the read log. The candidate's maps are unsaved: the space's round
 runner, the one writer of its storage, saves them before it takes the root lock (PBCommitEntry >>
 writtenAtoms; decision P4-47). nil when the space has no published root, or when R0 cannot be read here
 (_prepassUnavailable:, a cluster cause): the round then validates fully against R1 (rc6 F31). The database
 removed in R0 is PBConflictError naming no unit."
PBTransaction >> _prepass
  ^ self _prepass: nil.

"_prepass, with the catch-up states aCatchUps (a Dictionary from root name to _PBCatchUp, nil or empty for
 none; _prepareWrites): when there is one, the index catch-up of R69 runs first, here (_catchUp:from:), and
 the published root it ends on is R0."
PBTransaction >> _prepass: aCatchUps
  | record |
  record := database space _prepassRecordFor: self.
  record isNil ifTrue: [^ nil].
  ^ [self _prepass: aCatchUps on: record] on: PBUnexpectedError do: [:e |
    (self _prepassUnavailable: e) ifFalse: [e pass].
    database space isTracingCommits ifTrue: [database space _traceCommit: { #unavailable. self. e messageText }].
    database space _inform: 'The pre-pass of a commit to database ' , (PBCodec repr: database name)
      , ' could not read the last published root (' , (e messageText ifNil: ['(no message)'])
      , '); validating under the write permission only'.
    e return: nil].

"Whether the pre-pass failure anError means only that R0 is unavailable here (rc6 _prepass_unavailable,
 transactions.py 4449-4462): in cluster mode the pre-pass reads R0, the newest committed root this node knows,
 outside the write permission, so a read can fail where the same read under the permission would wait or
 succeed (rc6: a segment not uploaded while a peer is silent, exactly ProtoUnexpectedError, ruling R230). The
 commit then runs without a pre-pass: the full validation against the permission's base, under the permission
 (R65, 'R0 unavailable'). Never for a subclass (PBOutcomeUnknownError keeps its meaning), a failed storage (its
 error is its own, R231) or a standalone space (the storage's read error is the same with or without the root)."
PBTransaction >> _prepassUnavailable: anError
  | space |
  space := database space.
  ^ space coordinator notNil and: [anError class == PBUnexpectedError and: [space storage isFailed not]].

"The body of _prepass: on the published root aRecord (R0; rc6 _prepass_on)."
PBTransaction >> _prepass: aCatchUps on: aRecord
  | st record space pair r0space r0root maps |
  space := database space.
  record := aRecord.
  (aCatchUps notNil and: [aCatchUps notEmpty]) ifTrue: [record := self _catchUp: aCatchUps from: record].
  st := bookkeeping value.
  pair := self _publishedDatabase: record.
  r0space := pair first.
  r0root := pair last.
  record pointer = snapshotPointer ifFalse: [
    self _checkPreconditions: st log roots: r0root objects cells: r0root mutables].
  maps := self _appliedOn: r0root log: st log.
  self _preloadForCandidate: r0space.
  space isTracingCommits ifTrue: [space _traceCommit: { #prepass. self. record pointer }].
  ^ PBCandidate pointer: record pointer space: r0space root: r0root objects: maps first mutables: maps last
    plan: (PBDeltaPlan preconditions: st log preconditions ranges: st log ranges).

"{ space root. database root } of the published root aRecord (rc6 _published_database): the snapshot's own
 when it is the snapshot; PBConflictError naming no unit when the database no longer exists there."
PBTransaction >> _publishedDatabase: aRecord
  | space r0space r0root |
  aRecord pointer = snapshotPointer ifTrue: [^ { spaceRoot. dbRoot }].
  space := database space.
  r0space := space _spaceRootAt: aRecord.
  r0root := space _databaseRootNamed: database name in: r0space.
  r0root isNil ifTrue: [^ (PBConflictError text: 'Database ' , (PBCodec repr: database name) , ' no longer exists'
    unit: nil database: database name) signal].
  ^ { r0space. r0root }.

"=== the index catch-up (rc6 _catch_up, R69), in the pre-pass ================

 A transaction whose only operations on a collection root are addIndex: and removeIndex: (its version is
 definitions only, and it recorded no other read of the root than its presence and its index definitions)
 does not conflict with concurrent commits of that root: its pre-pass brings the indexes it built to the
 root's newest committed collection, outside the space root, applying the elements the diff from the
 collection it last caught up with reports changed (PBIndexedCollection >> _caughtUp:current:added:removed:
 root:), at most PBReadLog indexCatchUpRounds rounds. Each round writes the caught-up version and moves the
 #whole precondition to the collection it caught up with (PBReadLog >> caughtUp:expected:), so a commit
 landing after the pre-pass still conflicts, under the root, by the delta validation. The states are local
 to one commit (_commitThrough:): the transaction keeps none."

"Runs the catch-up of R69 from the published root aRecord: while a root of aCatchUps differs in that root from
 the collection its #whole precondition expects (_catchUpDue:state:root:), a round (_catchUpRound:states:root:)
 then the published root read again; answers the published root to validate against (R0). A commit that would
 need more than PBReadLog indexCatchUpRounds rounds is PBConflictError on the whole collection, rc6's text
 (PBDatabase >> run: retries it)."
PBTransaction >> _catchUp: aCatchUps from: aRecord
  | record rounds names space limit |
  space := database space.
  limit := PBReadLog indexCatchUpRounds.
  names := aCatchUps keys asArray sort: [:a :b | a <= b].
  record := aRecord.
  rounds := 0.
  [true] whileTrue: [| r0root due newer |
    r0root := (self _publishedDatabase: record) last.
    due := names select: [:name | self _catchUpDue: name state: (aCatchUps at: name) root: r0root].
    due isEmpty ifTrue: [^ record].
    rounds >= limit ifTrue: [
      ^ (self _conflict: 'Root ' , (PBCodec repr: due first) , ' of database ' , (PBCodec repr: database name)
        , ' was changed by concurrent commits through ' , limit printString
        , ' catch-up rounds of its index definition change' unit: (PBLinking wholeUnitOf: due first)) signal].
    rounds := rounds + 1.
    self _catchUpRound: due states: aCatchUps root: r0root.
    newer := space _publishedRecordFor: self.
    (newer isNil or: [newer pointer = record pointer]) ifTrue: [^ record].
    record := newer].

"Whether the root aName needs a catch-up round against the database root aRoot (rc6 _catch_up_due): its
 collection there is of the caught-up version's class (identity), has the index definitions of the
 collection last caught up with, and is not the collection the #whole precondition expects. Otherwise the
 validation reports the conflict, if any. Engine reads only."
PBTransaction >> _catchUpDue: aName state: aCatchUp root: aRoot
  | current expected |
  current := aRoot objects getAt: aName default: PBTxState missing.
  ((PBAtom _isAtom: current) and: [current class == aCatchUp version class]) ifFalse: [^ false].
  expected := self _readLog expectedFor: (PBLinking wholeUnitOf: aName) ifAbsent: [nil].
  (PBTokens same: expected as: (PBTokens of: current)) ifTrue: [^ false].
  ^ PBTokens same: aCatchUp previous _indexDefinitionsToken as: current _indexDefinitionsToken.

"One catch-up round (rc6 _catch_up_round, R69): each root of aNames brought to its collection in aRoot
 (the extractors of the indexes it built run here, in the caller, with the space root not held), that
 version written, the #whole precondition moved to that collection, and the state in aCatchUps advanced. A
 unique index that a concurrent commit's elements break (_PBIntentionConflict) is PBConflictError on the
 whole collection, rc6's text: the retry's addIndex: meets the duplicate (A-5). Traced as { #catchUp. the
 transaction. aNames. whether the space root is held } (PBObjectSpace >> _traceCommit:)."
PBTransaction >> _catchUpRound: aNames states: aCatchUps root: aRoot
  aNames do: [:name | | state current failure version unit token |
    state := aCatchUps at: name.
    current := aRoot objects getAt: name default: PBTxState missing.
    unit := PBLinking wholeUnitOf: name.
    failure := nil.
    version := [state version _caughtUp: state previous current: current added: state added removed: state removed root: name]
      on: _PBIntentionConflict do: [:e | failure := e. e return: nil].
    failure isNil ifFalse: [
      ^ (self _conflict: 'Root ' , (PBCodec repr: name) , ' of database ' , (PBCodec repr: database name)
        , ' was changed by a concurrent commit: ' , (failure detailWith: [:v | self _unitKeyText: v]) unit: unit) signal].
    token := PBTokens of: current.
    aCatchUps at: name put: (state previous: current version: version).
    bookkeeping swap: [:st | (st withWrite: name value: version) withLog: (st log caughtUp: unit expected: token)]].
  database space isTracingCommits ifTrue: [database space _traceCommit: { #catchUp. self. aNames. PBRootHeld isHeld }].

"The commit's preparation, in the caller, before the commit is queued (rc6 _prepare_writes and
 _record_linked_values; the state is #preparing, so nothing else changes the transaction):
  - A-7: every linked version of this transaction that a written root or cell holds, at any depth
    (PBLinking linkedVersionsIn:do:), other than the top-level linked write of its own root, publishes
    its whole content: the #whole unit of its source root is recorded (PBLinking recordPersisted:).
  - the linked writes of the roots: _prepareWrites (R24, R25, R26)."
PBTransaction >> _prepareCommit
  | st |
  st := bookkeeping value.
  st writes keysAndValuesDo: [:name :value |
    value == PBTxState removed ifFalse: [
      PBLinking linkedVersionsIn: value do: [:each | | link |
        link := each _link.
        (link transaction == self and: [(each == value and: [link root = name]) not]) ifTrue: [
          PBLinking recordPersisted: link]]]].
  st mwrites keysAndValuesDo: [:name :value |
    value == PBTxState removed ifFalse: [
      PBLinking linkedVersionsIn: value do: [:each |
        each _link transaction == self ifTrue: [PBLinking recordPersisted: each _link]]]].
  ^ self _prepareWrites.

"The preparation of the linked writes (rc6 _prepare_writes, spec section 8 phase 2), in the caller, before
 the space root is taken, in root name order:
  - a linked write marked whole (an index change, an unlisted operation) records the #whole unit of its
    root, expecting the base's token (P-B, R26);
  - a linked write with intentions whose root the transaction does not read whole: when its intentions can
    be reapplied from precomputed keys (_reappliesFromKeysOn: its base), the key of every element they
    touch in every index of the base is computed now, with the extractors, and kept for the commit's build
    (prepared; R24), and the #indexDefs unit is recorded, expecting the base's definitions, so a
    concurrent change of the index definitions conflicts (R25); otherwise (an index that cannot be
    maintained from keys, a vector index or a kind of the application's, an index written by format 3:
    R30, B7, B8) the write is replaced by its whole version, every format-3 index rebuilt now, and the
    #whole unit is recorded: it is published as is.
 Answers the catch-up states of R69 (_prepareWholeWrite:value:into:), a Dictionary from root name to
 _PBCatchUp, for the pre-pass: local to this commit."
PBTransaction >> _prepareWrites
  | writes names catchUps |
  writes := bookkeeping value writes.
  names := OrderedCollection new.
  writes keysAndValuesDo: [:name :value | (self _isLinkedWrite: value root: name) ifTrue: [names addLast: name]].
  names := names asArray sort: [:a :b | a <= b].
  catchUps := Dictionary new.
  names do: [:name | | value |
    value := writes at: name.
    value _isWhole ifTrue: [self _prepareWholeWrite: name value: value into: catchUps]].
  names do: [:name | | value base unit |
    value := writes at: name.
    ((value _isWhole or: [self _readLog isWhole: name]) or: [value _changes isEmpty]) ifFalse: [
      base := self _baseRootValue: name.
      (value _reappliesFromKeysOn: base)
        ifTrue: [| keys |
          keys := value _preparedKeysOn: base.
          prepared swap: [:map | map _with: name value: keys].
          unit := PBUnit kind: #indexDefs root: name key: nil index: nil.
          (self _readLog includes: unit) ifFalse: [
            self _recordPersisted: unit expected: base _indexDefinitionsToken]]
        ifFalse: [| whole |
          whole := value _wholeRebuilt.
          bookkeeping swap: [:st | st withWrite: name value: whole].
          self _recordPersisted: (PBLinking wholeUnitOf: name) expected: (self _baseWholeToken: name)]]].
  ^ catchUps.

"The preparation of the linked write aValue of the root aName, marked whole (rc6 _prepare_whole_write): the
 #whole unit recorded with the base's token, unless recorded (P-B, R26); and when the version is the base
 with index definition changes only (_definitionChanges:) and the transaction recorded no other read of the
 root (no #whole unit, no range, no unit of it but #rootPresence and #indexDefs), its _PBCatchUp put in
 aCatchUps for the catch-up of R69."
PBTransaction >> _prepareWholeWrite: aName value: aValue into: aCatchUps
  | log unit otherReads base changes |
  log := self _readLog.
  otherReads := (log isWhole: aName)
    or: [(log ranges anySatisfy: [:range | range root = aName])
    or: [log preconditions anySatisfy: [:p | p key root = aName and: [(#(#rootPresence #indexDefs) includes: p key kind) not]]]].
  unit := PBLinking wholeUnitOf: aName.
  (log includes: unit) ifFalse: [self _recordPersisted: unit expected: (self _baseWholeToken: aName)].
  (otherReads or: [aValue _isDefinitionsOnly not]) ifTrue: [^ self].
  base := self _baseRootValue: aName.
  changes := aValue _definitionChanges: base.
  changes isNil ifFalse: [
    aCatchUps at: aName put: (_PBCatchUp previous: base version: aValue added: changes first removed: changes last)].

"=== the build (on the publisher, under the root lock) ========================"

"The reserved root of an older release's intents mode, dropped by every commit (R55)."
PBTransaction class >> intentLogRoot
  ^ '__intentLog'.

"The reserved root of a commit report (rc6 D77): the reports of the commit that wrote the version, dropped by the
 next commit without reports (PBSemanticCommit reportsInto:current:state:version:writes:)."
PBTransaction class >> commitReportRoot
  ^ '__commitReport'.

"The new PBSpaceRoot of this transaction's commit on the root record
 aRootRecord, read under the root lock (nil: an empty space), unsaved, built
 after the validation of the preconditions (rc6 _build_root), with no pre-pass candidate: the full
 validation against R1. PBConflictError when a precondition does not hold or the database no longer
 exists."
PBTransaction >> _buildOn: aRootRecord
  ^ self _buildOn: aRootRecord stamp: nil candidate: nil.

PBTransaction >> _buildOn: aRootRecord stamp: aStampOrNil
  ^ self _buildOn: aRootRecord stamp: aStampOrNil candidate: nil.

"The new PBSpaceRoot of this transaction's commit on the root record aRootRecord, read under the root
 (rc6 _build_root, R64, R65): with aCandidateOrNil (the pre-pass's PBCandidate) built on R0 and aRootRecord
 that very root (by pointer, A-6), the candidate's maps are published as they are: no validation, no
 reapplication, no storage read (R64; only a round's first entry can find it, R32). Otherwise, on the root
 the transaction started from, nothing changed; on any other root R1, the database must still exist
 (PBConflictError naming no unit) and the preconditions must hold: by the diff R0 -> R1 after a pre-pass
 (_deltaCheck:on:, R65), fully without one (_checkPreconditions:roots:cells:); then the writes are applied
 on R1 (_appliedOn:log:, R34). The new version: version + 1, previous the current version, origin carried,
 committedAt max(now, previous committedAt) in UTC. aStampOrNil: nil for a standalone commit (the same root,
 byte for byte), { term. epoch } for a cluster commit, whose space root carries the stamp and the root it was
 built on as its previous (PBSpaceRoot databases:stamp:previous:, proto_db _build_root with a _ClusterStamp).
 Engine code only (P-C): the validation compares tokens, the application sets and removes entries."
PBTransaction >> _buildOn: aRootRecord stamp: aStampOrNil candidate: aCandidateOrNil
  | st space pointer current root newObjects cells maps newRoot version |
  st := bookkeeping value.
  st state == #committing ifFalse: [
    ^ PBUserError signal: 'PBTransaction: only a committing transaction is built, not a ' , st state asString , ' one'].
  space := database space.
  pointer := aRootRecord isNil ifTrue: [nil] ifFalse: [aRootRecord pointer].
  (aCandidateOrNil notNil and: [pointer = aCandidateOrNil pointer])
    ifTrue: [
      space isTracingCommits ifTrue: [space _traceCommit: { #candidate. self }].
      current := aCandidateOrNil space.
      root := aCandidateOrNil root.
      newObjects := aCandidateOrNil objects.
      cells := aCandidateOrNil mutables]
    ifFalse: [
      pointer = snapshotPointer
        ifTrue: [
          "The very root the transaction started from: nothing changed since."
          current := spaceRoot.
          root := dbRoot]
        ifFalse: [
          current := space _spaceRootAt: aRootRecord.
          root := space _databaseRootNamed: database name in: current.
          root isNil ifTrue: [^ (PBConflictError text: 'Database ' , (PBCodec repr: database name) , ' no longer exists'
            unit: nil database: database name) signal].
          aCandidateOrNil isNil
            ifTrue: [
              space isTracingCommits ifTrue: [space _traceCommit: { #full. self. PBRootHeld isHeld }].
              self _checkPreconditions: st log roots: root objects cells: root mutables]
            ifFalse: [self _deltaCheck: aCandidateOrNil on: root]].
      maps := self _appliedOn: root log: st log.
      newObjects := maps first.
      cells := maps last].
  version := root version + 1.
  built swap: [:old | version].
  installs value additions isEmpty ifFalse: [self _recordCommitting: newObjects version: version stamp: aStampOrNil].
  newRoot := PBDatabaseRoot objects: newObjects mutables: cells version: version
    committedAt: (PBDatabaseRoot committedAfter: root committedAt) origin: root origin
    attribution: self _attributionRecord previous: root.
  ^ PBSpaceRoot databases: (current databases _engineAt: database name put: newRoot) stamp: aStampOrNil previous: current.

"The Attribution record the new version carries (rc6 _build_root, transactions.py:4683: Attribution(context=self,
 **fields)), or nil when the transaction declares none: built under the root from the fields checked when the
 transaction began, plain Strings, so no application code runs (P-C). Traced as { #attribution. self. whether
 the space root is held }."
PBTransaction >> _attributionRecord
  attribution isNil ifTrue: [^ nil].
  database space isTracingCommits ifTrue: [database space _traceCommit: { #attribution. self. PBRootHeld isHeld }].
  ^ PBAttribution withFields: (Dictionary new addAll: attribution associations; yourself).

"{ the root map. the cell map } of the PBDatabaseRoot aRoot with this transaction's writes applied as aLog
 says (rc6 _applied_maps): each written root set as written or, a linked write, its intentions reapplied
 on the current collection (_published:root:current:log:fresh:, R34; fresh when aRoot is the base, whose
 linked writes already derive from it), a removed one removed if present; a leftover __intentLog dropped
 (R55) unless the transaction itself wrote it; the report roots written (PBSemanticCommit
 reportsInto:current:state:version:writes:: the audit reports, the commit's reports, and a __commitReport of an
 earlier commit dropped by a commit without reports, D77); the registry roots merged with the transaction's installs and catalog changes
 (_mergedRegistryInto:current:, R37); each written cell likewise. Run on R0 by the pre-pass, in the caller, and on
 R1 under the space root. Engine code only (P-C)."
PBTransaction >> _appliedOn: aRoot log: aLog
  | st currentObjects newObjects cells |
  st := bookkeeping value.
  currentObjects := aRoot objects.
  newObjects := currentObjects.
  st writes keysAndValuesDo: [:name :value |
    value == PBTxState removed
      ifTrue: [(newObjects has: name) ifTrue: [newObjects := newObjects _engineRemoveKey: name]]
      ifFalse: [newObjects := newObjects _engineAt: name put: (self _published: value root: name
        current: currentObjects log: aLog fresh: aRoot == dbRoot)]].
  "R55: a leftover __intentLog of an older release, unless this transaction wrote it."
  ((st writes includesKey: PBTransaction intentLogRoot) not and: [currentObjects has: PBTransaction intentLogRoot]) ifTrue: [
    newObjects := newObjects _engineRemoveKey: PBTransaction intentLogRoot].
  "Phase 5, Task 13: this commit's statements stamped into __semanticStatements and its notes merged into
   __semanticNotes, then the semantic catalog recomposed when the in-force set changes, over the roots current here
   (rc6 _merged_semantic_catalog, :4136; _notes_table, :4052)."
  (statements value isEmpty and: [installs value isPending not]) ifFalse: [
    newObjects := self _mergedStatementsInto: newObjects current: currentObjects version: aRoot version + 1].
  installs value isPending
    ifTrue: [newObjects := self _mergedRegistryInto: newObjects current: currentObjects]
    ifFalse: [statements value changes ifTrue: [
      newObjects := self _mergedSemanticCatalogInto: newObjects current: newObjects names: nil]].
  "Phase 5, Task 12 (D77, D99): the audit reports into __semanticReports, the commit's reports into
   __semanticWriteReports and __commitReport, which a commit without reports drops unless it wrote it itself."
  newObjects := PBSemanticCommit reportsInto: newObjects current: currentObjects state: reports value
    version: aRoot version + 1 writes: st writes.
  cells := aRoot mutables.
  st mwrites keysAndValuesDo: [:name :value |
    value == PBTxState removed
      ifTrue: [(cells has: name) ifTrue: [cells := cells _engineRemoveKey: name]]
      ifFalse: [cells := cells _engineAt: name put: value]].
  ^ { newObjects. cells }.

"anObjects (the root map being built) with this transaction's installs merged add-if-absent into the registry
 roots of aCurrentObjects, the roots current where the build runs (R0 in the pre-pass, R1 under the space root;
 never the snapshot's, never through the read set), and its catalog updates applied when their entries are
 unchanged (rc6 _merged_registry, transactions.py:4111). A __currentModules or __catalog that is not registry state
 is PBCorruptionError. A merged list other than the one the installs were validated against (a concurrent install
 committed first) is built again here, from declarations compiled outside the root (_commitRegistry:), so a union
 that cannot be built is refused, not committed. Then the semantic catalog (_mergedSemanticCatalogInto:current:names:).
 Engine code only (P-C)."
PBTransaction >> _mergedRegistryInto: anObjects current: aCurrentObjects
  | state out currentList merged committed catalog |
  state := installs value.
  out := anObjects.
  currentList := PBRegistryRoots modulesIn: aCurrentObjects.
  merged := PBRegistryMerge mergedModuleList: currentList additions: state additions.
  committed := merged notNil ifTrue: [merged] ifFalse: [currentList].
  merged isNil ifFalse: [| names |
    names := merged names.
    names = state validated ifFalse: [self _commitRegistry: names].
    out := out _engineAt: PBRegistryRoots modulesRoot put: merged].
  catalog := PBRegistryMerge mergedCatalog: (PBRegistryRoots catalogIn: aCurrentObjects) additions: state catalogNew
    given: state given updates: state updates.
  catalog isNil ifFalse: [out := out _engineAt: PBRegistryRoots catalogRoot put: catalog].
  (state additions notEmpty or: [state semantic notNil or: [statements value changes]]) ifTrue: [
    "The statements this commit stamped are in out's __semanticStatements: the merge composes over them."
    out := self _mergedSemanticCatalogInto: out current: out
      names: (committed isNil ifTrue: [#()] ifFalse: [committed names])].
  ^ out.

"anObjects with the semantic catalog of aCurrentObjects merged for the committed module list aNames (rc6
 _merged_semantic_catalog, transactions.py:4136-4185; F13): a version with no catalog whose installs write none
 gets none; otherwise the catalog current where the build runs gains the Module items the committed list lacks and
 is recomposed (PBSemanticCommit mergeCatalogUnderRoot:with:names:changes:), so a catalog a concurrent commit changed is
 never lost and the list published is always one the catalog covers. A union whose composition is refused is the
 error of the union (_unionConflict:error:), as a union that does not build. Engine code only: the Module items
 were computed from the declarations outside the root (PBSemanticCommit prepareInstall:registry:stored:), and the
 composition over them evaluates no expression and runs no user code (P5-6). Traced as { #semanticCatalog. self. whether
 the space root is held }."
PBTransaction >> _mergedSemanticCatalogInto: anObjects current: aCurrentObjects names: aNames
  | state written |
  state := installs value.
  database space isTracingCommits ifTrue: [database space _traceCommit: { #semanticCatalog. self. PBRootHeld isHeld }].
  aNames isNil ifTrue: [
    "A commit that installs nothing and changes the statements in force: its catalog recomposed (rc6
     recomposed_semantic_catalog); a refusal is the composition's own."
    written := PBSemanticCommit mergeCatalogUnderRoot: aCurrentObjects with: nil names: nil changes: true.
    ^ written isNil ifTrue: [anObjects] ifFalse: [anObjects _engineAt: PBCatalogItems catalogRoot put: written]].
  written := [PBSemanticCommit mergeCatalogUnderRoot: aCurrentObjects with: state semantic names: aNames
      changes: statements value changes]
    on: PBValidationError do: [:e | ^ (self _unionConflict: aNames error: e) signal].
  written isNil ifTrue: [^ anObjects].
  ^ anObjects _engineAt: PBCatalogItems catalogRoot put: written.

"anObjects (the root map being built over aCurrentObjects, the roots current where the build runs) with this
 commit's statements stamped for the version aVersion and written into __semanticStatements, and its notes merged
 into __semanticNotes (PBSemanticCommit stampStatements:version:attribution:, statementsRoot:with:, notesRoot:with:;
 rc6 _merged_semantic_catalog, :4167-4173, and _notes_table). Engine code only (P-C): the items and the values were
 checked and made canonical at the writes; the attribution is the fields checked when the transaction began."
PBTransaction >> _mergedStatementsInto: anObjects current: aCurrentObjects version: aVersion
  | state out stamped notes |
  state := statements value.
  out := anObjects.
  state items isEmpty ifFalse: [
    stamped := PBSemanticCommit stampStatements: state items version: aVersion attribution: attribution.
    out := out _engineAt: PBStatements statementsRoot put: (PBSemanticCommit
      statementsRoot: (PBStatements statementsValue: (aCurrentObjects getAt: PBStatements statementsRoot))
      with: stamped)].
  state notes isEmpty ifFalse: [
    notes := PBSemanticCommit notesRoot: (PBEntityReader notesValue: (aCurrentObjects getAt: PBEntityReader notesRoot)) with: state notes.
    notes isNil ifFalse: [out := out _engineAt: PBEntityReader notesRoot put: notes]].
  ^ out.

"Checks that the merged module list aNames builds a registry, from the declarations this transaction compiled
 (rc6 _commit_registry, imports=False): _PBDeclarationsNeeded when it lacks one (the commit compiles them outside
 the root and runs its lock step again); a list that does not build is the error of the union
 (_unionConflict:error:). Engine code: PBRegistry _build:declarations: reads compiled declarations only, and the
 module directory is never called here (a directory is replaceable, so its methods are not engine code): every
 declaration the install state holds was compiled by _declarations:in:over:, which checked its name against the
 allowed set outside the root."
PBTransaction >> _commitRegistry: aNames
  | found |
  found := installs value declarations.
  (aNames allSatisfy: [:each | found includesKey: each]) ifFalse: [^ _PBDeclarationsNeeded new signal: 'declarations needed'].
  [PBRegistry _build: (PBRegistry _checkList: aNames) declarations: found]
    on: PBDBError do: [:e | ^ (self _unionConflict: aNames error: e) signal].

"The error of a merged list aNames that cannot be built because of anError (rc6 _union_conflict, review N-4): a
 retryable PBConflictError naming the modules a concurrent commit installed, when there are some (retried, the
 install sees the list as it is now and states the real refusal); anError itself otherwise."
PBTransaction >> _unionConflict: aNames error: anError
  | own concurrent |
  own := installs value validated ifNil: [self _installedNamesIn: installs value].
  concurrent := aNames reject: [:each | own includes: each].
  concurrent isEmpty ifTrue: [^ anError].
  ^ PBConflictError text: 'The union of this transaction''s modules with the concurrently installed '
    , (', ' join: (concurrent collect: [:each | PBCodec _pyRepr: each])) , ' cannot be built: ' , anError messageText
    unit: nil database: database name.

"Under the space root, before the publish: a commit that installs modules builds the module list of the root map
 anObjects, the version aVersion (rc6 _build_root, transactions.py:4676-4680): the space counts it as pending until
 the commit ends (PBSpaceRegistries >> committing:names:), so a transaction that starts on it before the rebind
 treats it as adopted (review I1), and the commit keeps it, its key and its origin for the rebind. Engine code: an
 Atom swap of the space's table and of the transaction's."
PBTransaction >> _recordCommitting: anObjects version: aVersion stamp: aStampOrNil
  | names committedKey committedOrigin |
  names := PBRegistryRoots listedModulesIn: anObjects.
  committedKey := { aStampOrNil isNil ifTrue: [0] ifFalse: [aStampOrNil first]. aVersion }.
  committedOrigin := aStampOrNil isNil ifTrue: [nil] ifFalse: [{ aStampOrNil first. aStampOrNil last }].
  database space registries committing: database name names: names.
  installCommit swap: [:current | { { names. committedKey. committedOrigin }. current last , { names } }].

"The delta validation under the space root (rc6 _delta_check, R65): the PBConflictError the candidate's
 PBDeltaPlan finds over the diff of the candidate's root (R0) and aRoot (R1), signalled. With the space's
 verifyDelta seam on (PBDatabase >> verifyDelta:), the full validation against aRoot runs too, and an
 outcome that differs (no conflict against a conflict, or another unit or text) is PBUnexpectedError naming
 both (rc6 _verify_delta)."
PBTransaction >> _deltaCheck: aCandidate on: aRoot
  | space delta full |
  space := database space.
  space isTracingCommits ifTrue: [space _traceCommit: { #delta. self. aCandidate pointer. aRoot version. PBRootHeld isHeld }].
  delta := aCandidate plan checkFrom: aCandidate root to: aRoot for: self.
  (delta notNil and: [self _plants: #deltaBlind kind: (delta unit isNil ifTrue: [nil] ifFalse: [delta unit kind])])
    ifTrue: [delta := nil].
  space _verifiesDelta ifTrue: [
    full := self _violationIn: aRoot log: bookkeeping value log.
    ((full isNil and: [delta isNil]) or: [full notNil and: [delta notNil and: [full unit = delta unit
        and: [full messageText = delta messageText]]]])
      ifFalse: [
        ^ PBUnexpectedError signal: 'Delta validation gave ' , (self _describe: delta) , ' where full validation gives '
          , (self _describe: full)].
    space isTracingCommits ifTrue: [space _traceCommit: { #verified. self }]].
  delta isNil ifFalse: [^ delta signal].

"Whether the defect planted in this transaction's space (PBObjectSpace >> _plant:, a test seam of phase 4
 Task 16, pre-flight F14) is aSymbol on the unit kind aKindOrNil (nil for a plant that names no kind).
 Engine code: it reads the space's Atom and compares Symbols, so it may run under the space root (P-C)."
PBTransaction >> _plants: aSymbol kind: aKindOrNil
  | planted |
  planted := database space _planted.
  planted isNil ifTrue: [^ false].
  planted first == aSymbol ifFalse: [^ false].
  ^ planted size = 1 or: [planted last == aKindOrNil].

PBTransaction >> _describe: aConflictOrNil
  aConflictOrNil isNil ifTrue: [^ 'no conflict'].
  ^ aConflictOrNil messageText , ' (unit ' , aConflictOrNil unit printString , ')'.

"What the write of aValue to the root aName publishes (rc6 _write_plan, _applied_maps): a linked write
 that is not whole (neither its version nor its root in aLog) and whose base is not the current version
 (aBoolean false) is reapplied on the current collection (R34, R46): the net operations of its record of
 intentions, replayed with the collection's own mutators, every index key taken from the keys its
 preparation computed (_reappliedOn:keys:, R24, R49: no extractor runs under the root), and every unique
 index checked on the final state (R29). Any other value is published as written. The preconditions were
 checked first (R12: #rootPresence holds, so the current value is a collection of the type the transaction
 read; R25: #indexDefs holds, so the current indexes are those the keys were prepared for). An intention
 the keys cannot serve (_PBIntentionConflict) is a PBConflictError on its unit, rc6's text."
PBTransaction >> _published: aValue root: aName current: aCurrentObjects log: aLog fresh: aBoolean
  | current keys |
  (self _isLinkedWrite: aValue root: aName) ifFalse: [^ aValue].
  (aBoolean or: [aValue _isWhole or: [aLog isWhole: aName]]) ifTrue: [^ aValue].
  current := aCurrentObjects getAt: aName default: PBTxState missing.
  current class == aValue class ifFalse: [
    ^ (self _conflict: 'Root ' , (PBCodec repr: aName) , ' of database ' , (PBCodec repr: database name)
      , ' cannot take this transaction''s changes: it holds another type now' unit: (PBLinking wholeUnitOf: aName)) signal].
  database space _traceReapplication: self.
  (self _plants: #lostIntentions kind: nil) ifTrue: [^ current].
  keys := (prepared value includesKey: aName)
    ifTrue: [prepared value at: aName]
    ifFalse: [_PBPreparedKeys entries: #()].
  ^ [aValue _reappliedOn: current keys: keys]
    on: _PBIntentionConflict do: [:e | | unit |
      unit := e kind == #indexGroup
        ifTrue: [PBUnit kind: #indexGroup root: aName key: e key index: e index]
        ifFalse: [PBLinking wholeUnitOf: aName].
      ^ (self _conflict: 'Root ' , (PBCodec repr: aName) , ' of database ' , (PBCodec repr: database name)
        , ' cannot take this transaction''s changes: ' , (e detailWith: [:v | self _unitKeyText: v]) unit: unit) signal].

"The full validation of aLog against the current root map anObjects and mutable table aCells (rc6
 _check_roots, then _check_mutables): PBConflictError naming the first root unit, in recording order,
 whose precondition does not hold, then the first range that does not hold (_rangeViolation:in:), else the
 first cell unit."
PBTransaction >> _checkPreconditions: aLog roots: anObjects cells: aCells
  (self _violationIn: anObjects cells: aCells log: aLog) ifNotNil: [:error | ^ error signal].

"The PBConflictError the full validation of aLog against the PBDatabaseRoot aRoot finds, or nil."
PBTransaction >> _violationIn: aRoot log: aLog
  ^ self _violationIn: aRoot objects cells: aRoot mutables log: aLog.

PBTransaction >> _violationIn: anObjects cells: aCells log: aLog
  | pre |
  pre := aLog preconditions.
  pre do: [:each |
    (self _isCellKind: each key kind) ifFalse: [
      (self _rootViolation: each key expected: each value in: anObjects) ifNotNil: [:error | ^ error]]].
  aLog ranges do: [:range |
    (self _rangeViolation: range in: anObjects) ifNotNil: [:error | ^ error]].
  pre do: [:each |
    (self _isCellKind: each key kind) ifTrue: [
      (self _cellViolation: each key expected: each value in: aCells) ifNotNil: [:error | ^ error]]].
  ^ nil.

"The full validation of the range precondition aRange (rc6 _range_violation; R67, R68): nil when the keys
 inside it (the dictionary's own keys, or the groups of the index aRange names) and their stored values are
 the same in the root map anObjects as in the transaction's base, else the PBConflictError naming the
 range's #range unit. A root absent now, holding another class than the base's (class identity), or without
 the source (_rangeTree: nil) conflicts (R12). Engine data only (P-C): the two keyed trees are compared by
 pointer, then walked over the range only (PBTreeDiff changedKeysIn:from:to:: O(log n + k) nodes each, the
 stored values by token, never loaded); no message goes to an application object."
PBTransaction >> _rangeViolation: aRange in: anObjects
  | current base currentTree baseTree |
  database space _traceComparison: aRange unit.
  current := anObjects getAt: aRange root default: PBTxState missing.
  base := self _baseRootValue: aRange root.
  ((PBAtom _isAtom: current) and: [base ~~ PBTxState missing and: [current class == base class
      and: [PBLinking isFineGrained: current class]]]) ifTrue: [
    currentTree := current _rangeTree: aRange index.
    baseTree := base _rangeTree: aRange index.
    (currentTree notNil and: [baseTree notNil and: [
        (PBTreeDiff changedKeysIn: aRange from: baseTree first to: currentTree first) isEmpty]]) ifTrue: [^ nil]].
  ^ self _rangeError: aRange.

"The delta check of the range aRange (rc6 _delta_check check_range): the keys (or index keys) aKeys are exactly
 those whose entry differs between R0 and R1; the PBConflictError naming the range when one of them lies inside
 it (PBKeyRange >> isViolatedBy:, by order key), else nil."
PBTransaction >> _rangeViolation: aRange changedKeys: aKeys
  database space _traceComparison: aRange unit.
  ^ (aRange isViolatedBy: aKeys) ifTrue: [self _rangeError: aRange] ifFalse: [nil].

"The PBConflictError of the range aRange (rc6 _range_error, its text)."
PBTransaction >> _rangeError: aRange
  ^ self _conflict: 'The ' , (aRange index isNil ifTrue: ['keys'] ifFalse: ['keys of index ' , (PBCodec repr: aRange index)])
    , ' of root ' , (PBCodec repr: aRange root) , ' of database ' , (PBCodec repr: database name)
    , ' in the range read were changed by a concurrent commit' unit: aRange unit.

PBTransaction >> _isCellKind: aKind
  ^ aKind == #cell or: [aKind == #cellNames].

"The PBConflictError naming aUnit when its precondition anExpected does not hold against the root map
 anObjects, else nil (rc6 _root_violation, its texts): #root and #whole compare the token of the root's
 current value, #rootNames the token of the current name tuple, #rootPresence and the collection units
 (#key, #element, #count, #records, #position) as their own methods say. A kind this commit cannot validate yet
 is PBUnexpectedError: a precondition is never skipped."
PBTransaction >> _rootViolation: aUnit expected: anExpected in: anObjects
  | kind holds |
  database space _traceComparison: aUnit.
  kind := aUnit kind.
  kind == #rootPresence ifTrue: [^ self _presenceViolation: aUnit expected: anExpected in: anObjects].
  (PBTransaction collectionUnitNounOf: kind) isNil ifFalse: [
    ^ self _keyViolation: aUnit expected: anExpected in: anObjects].
  (kind == #indexDefs or: [kind == #indexGroup]) ifTrue: [
    ^ self _indexViolation: aUnit expected: anExpected in: anObjects].
  (kind == #root or: [kind == #whole])
    ifTrue: [holds := PBTokens same: anExpected as: (PBTokens of: (anObjects getAt: aUnit root default: PBTxState missing))]
    ifFalse: [
      kind == #rootNames ifFalse: [
        ^ PBUnexpectedError signal: 'PBTransaction: a ' , aUnit kindName
          , ' unit is not a root precondition; this is a defect of protoBaseST (' , aUnit printString , ')'].
      (PBTokens same: anExpected as: (PBTokens of: (PBTuple withAll: anObjects keys))) ifTrue: [^ nil].
      ^ self _conflict: 'The root names of database ' , (PBCodec repr: database name)
        , ' were changed by a concurrent commit' unit: aUnit].
  holds ifTrue: [^ nil].
  ^ self _conflict: 'Root ' , (PBCodec repr: aUnit root) , ' of database ' , (PBCodec repr: database name)
    , ' was changed by a concurrent commit' unit: aUnit.

"The #rootPresence unit (rc6 _root_violation): the root holds a value of the class of the transaction's
 base value, the collection it read; anything else (absent, a plain value, another class) conflicts. The
 test is class identity, and no message goes to the value or its class (P-C: this runs under the root): the
 recorded token, the type name, was computed when the root was read, and the class it names is the base's
 (a registered name belongs to one class)."
PBTransaction >> _presenceViolation: aUnit expected: anExpected in: anObjects
  | current base |
  current := anObjects getAt: aUnit root default: PBTxState missing.
  base := objects getAt: aUnit root default: PBTxState missing.
  (base ~~ PBTxState missing and: [current class == base class]) ifTrue: [^ nil].
  ^ self _conflict: 'Root ' , (PBCodec repr: aUnit root) , ' of database ' , (PBCodec repr: database name)
    , ' was changed by a concurrent commit' unit: aUnit.

"The #indexDefs or #indexGroup unit (rc6 _root_violation): the root holds a collection of a fine-grained
 class (PBLinking isFineGrained:, which sends nothing to the value: its listed engine reads cannot be
 redefined) whose definitions token (_indexDefinitionsToken) or token of the group of the unit's key in the
 unit's index (_indexGroupToken:key:) is anExpected; an absent root, another value, or a group that is no
 unit (nil) conflicts."
PBTransaction >> _indexViolation: aUnit expected: anExpected in: anObjects
  | current actual |
  current := anObjects getAt: aUnit root default: PBTxState missing.
  actual := nil.
  ((PBAtom _isAtom: current) and: [PBLinking isFineGrained: current class]) ifTrue: [
    actual := aUnit kind == #indexDefs
      ifTrue: [current _indexDefinitionsToken]
      ifFalse: [current _indexGroupToken: aUnit index key: aUnit key]].
  (actual notNil and: [anExpected notNil and: [PBTokens same: anExpected as: actual]]) ifTrue: [^ nil].
  aUnit kind == #indexDefs ifTrue: [
    ^ self _conflict: 'The index definitions of root ' , (PBCodec repr: aUnit root) , ' of database '
      , (PBCodec repr: database name) , ' was changed by a concurrent commit' unit: aUnit].
  ^ self _conflict: 'The group of key ' , (self _unitKeyText: aUnit key) , ' in index ' , (PBCodec repr: aUnit index)
    , ' of root ' , (PBCodec repr: aUnit root) , ' of database ' , (PBCodec repr: database name)
    , ' was changed by a concurrent commit' unit: aUnit.

"The noun of the collection unit kind aKind in a conflict's text (rc6 _UNIT_NOUNS), nil for a kind that is
 not a collection unit: #key of a Dictionary or a HashDictionary, #element of a Set, #count of a CountedSet,
 #records of a RepeatedKeysDictionary, #position of a List. Literal comparisons: nothing is built under the root."
PBTransaction class >> collectionUnitNounOf: aKind
  aKind == #key ifTrue: [^ 'Key'].
  aKind == #element ifTrue: [^ 'Element'].
  aKind == #count ifTrue: [^ 'The count of element'].
  aKind == #records ifTrue: [^ 'The records of key'].
  aKind == #position ifTrue: [^ 'Position'].
  ^ nil.

"A collection unit, #key, #element, #count, #records or #position (rc6 _root_violation): the root holds a collection
 of the class of the transaction's base value (class identity: a fine-grained class, classified when read,
 so no classification and no type test runs under the root) whose token for the unit is anExpected (the
 engine's _unitToken:key:; R12: another class, the root absent included, conflicts)."
PBTransaction >> _keyViolation: aUnit expected: anExpected in: anObjects
  | current base kind |
  kind := aUnit kind.
  current := anObjects getAt: aUnit root default: PBTxState missing.
  base := objects getAt: aUnit root default: PBTxState missing.
  (base ~~ PBTxState missing and: [current class == base class])
    ifTrue: [(PBTokens same: anExpected as: (current _unitToken: kind key: aUnit key)) ifTrue: [^ nil]].
  ^ self _conflict: (PBTransaction collectionUnitNounOf: kind) , ' ' , (self _unitKeyText: aUnit key) , ' of root '
    , (PBCodec repr: aUnit root) , ' of database ' , (PBCodec repr: database name)
    , ' was changed by a concurrent commit' unit: aUnit.

"Python's repr of the canonical key aKey of a collection unit, as PBCodec _pyRepr: shows it, built under the
 root (P-C): an atom, at any depth, is shown as _pyLeafRepr: shows one, <type name oid=...>, from the
 engine's reads of it (its tag, named by the registry, and its oid), and nothing is sent to it; the
 containers around it are engine values."
PBTransaction >> _unitKeyText: aKey
  ^ PBCodec _pyRepr: aKey.

"The PBConflictError naming the #cell or #cellNames aUnit when its precondition anExpected does not hold
 against the mutable table aCells, else nil (rc6 _cell_violation, its texts)."
PBTransaction >> _cellViolation: aUnit expected: anExpected in: aCells
  database space _traceComparison: aUnit.
  aUnit kind == #cell ifTrue: [
    (PBTokens same: anExpected as: (PBTokens of: (aCells getAt: aUnit key default: PBTxState missing))) ifTrue: [^ nil].
    ^ self _conflict: 'Mutable ' , (PBCodec repr: aUnit key) , ' of database ' , (PBCodec repr: database name)
      , ' was changed by a concurrent commit' unit: aUnit].
  (PBTokens same: anExpected as: (PBTokens of: (PBTuple withAll: aCells keys))) ifTrue: [^ nil].
  ^ self _conflict: 'The mutable cell names of database ' , (PBCodec repr: database name)
    , ' were changed by a concurrent commit' unit: aUnit.

"A PBConflictError of aText, rc6's '(unit KIND)' appended, naming aUnit and the database."
PBTransaction >> _conflict: aText unit: aUnit
  ^ PBConflictError text: aText , ' (unit ' , aUnit enumName , ')' unit: aUnit database: database name.

"The atoms written as roots or cells, and the catalog objects of the registry merges, which the publisher saves before it
 takes the root lock (proto_db _commit saves each written Atom before
 _commit_root); atoms nested in a plain value are saved with the new root."
PBTransaction >> _writtenAtoms
  | st out |
  st := bookkeeping value.
  out := OrderedCollection new.
  { st writes. st mwrites } do: [:map |
    map keysAndValuesDo: [:name :value | (value isKindOf: PBAtom) ifTrue: [out addLast: value]]].
  "The catalog objects the installs create and the catalog updates (rc6 _save_written)."
  installs value catalogNew do: [:each | out addLast: each value].
  installs value updates do: [:each | out addLast: each value last].
  ^ out asArray.

"=== helpers =================================================================="

PBTransaction >> _written: aValue
  ^ aValue == PBTxState removed ifTrue: [nil] ifFalse: [aValue].

"{ the base value of the cell aName (PBTxState missing when absent). the token its #cell unit expects,
 nil when the log holds the unit already }, read outside any swap: the base is immutable, so both are
 exact in every attempt of the swap that uses them."
PBTransaction >> _cellObservation: aName
  | value |
  value := mutables getAt: aName default: PBTxState missing.
  ^ { value. (bookkeeping value log includes: (self _cellUnit: aName)) ifTrue: [nil] ifFalse: [PBTokens of: value] }.

"The cell aName as aState's transaction sees it: its own write, else aBase, the base's value;
 PBTxState missing when absent (proto_db _mutable_view, the value part)."
PBTransaction >> _mutableView: aName in: aState base: aBase
  | value |
  (aState mwrites includesKey: aName) ifTrue: [
    value := aState mwrites at: aName.
    ^ value == PBTxState removed ifTrue: [PBTxState missing] ifFalse: [value]].
  ^ aBase.

"aState with the cell aName observed (proto_db _mutable_view, the record part): unless aState wrote the
 cell, its #cell unit records aToken, the base's token (_cellObservation:), once (R8, R9)."
PBTransaction >> _observeCell: aName in: aState token: aToken
  | unit |
  (aState mwrites includesKey: aName) ifTrue: [^ aState].
  (self _plants: #unrecorded kind: #cell) ifTrue: [^ aState].
  unit := self _cellUnit: aName.
  (aState log includes: unit) ifTrue: [^ aState].
  aToken isNil ifTrue: [
    ^ PBUnexpectedError signal: 'PBTransaction: the #cell unit of ' , (PBCodec repr: aName)
      , ' left the read log, which only grows by root and cell units'].
  ^ aState recording: unit expected: aToken.

"The sorted names of aDictionary (a PBDictionary) as changed by aWrites. A PBDictionary answers its keys in key order,
 the code-point order of names, so when every write replaces the value of a name it holds (the common case: a backfill
 batch rewrites its records), those keys are the answer, with no sort (phase 5 fix wave F5); a write that adds or
 removes a name merges as before."
PBTransaction >> _namesOf: aDictionary written: aWrites
  | names keys |
  keys := aDictionary keys asArray.
  (aWrites isEmpty or: [| same |
      same := true.
      aWrites keysAndValuesDo: [:name :value |
        (value ~~ PBTxState removed and: [aDictionary has: name]) ifFalse: [same := false]].
      same]) ifTrue: [^ keys].
  names := Set withAll: keys.
  aWrites keysAndValuesDo: [:name :value |
    value == PBTxState removed ifTrue: [names remove: name ifAbsent: []] ifFalse: [names add: name]].
  ^ _PBNames sorted: names.

PBTransaction >> printOn: aStream
  aStream nextPutAll: 'PBTransaction('; print: database name; nextPutAll: ', version '; print: dbRoot version;
    nextPutAll: ', '; print: bookkeeping value state; nextPut: $).

"=== entry points on other classes ============================================"

"A new PBTransaction on the database's current version."
PBDatabase >> newTransaction
  ^ self newTransactionAttributedTo: nil.

"A new PBTransaction on the database's current version whose commit declares anAttribution (rc6
 new_transaction(attribution=), D75): a PBAttribution, its fields (a Dictionary, or an Array of Associations,
 as PBAttribution class >> fields: takes them) or nil for none; anything else is PBValidationError 'Invalid
 attribution: <problem>' with rc6's texts (PBTransaction class >> checkedAttribution:)."
PBDatabase >> newTransactionAttributedTo: anAttribution
  space _checkOpen.
  ^ PBTransaction _on: self attribution: anAttribution.

"Backfill the data of the migration statement aStatementId (the first statement of its chain), in batches of aBatch,
 each an ordinary commit declaring anAttribution (rc6 migrations.backfill, semantic/migrations.py:1848; phase 5,
 Task 15): the records still in the migration's from shape are rewritten converted, each read through the batch's
 transaction, and the migration's state moves by replacements to backfilling, then complete once nothing is left
 (PBMigrations backfill:id:attributedTo:batch:). Answers a map {converted, remaining, state}. Gated first (P5-2)."
PBDatabase >> backfill: aStatementId attributedTo: anAttribution batch: aBatch
  space _checkOpen.
  PBSemanticWriteGate check: #backfill.
  ^ (Smalltalk at: #PBMigrations) backfill: self id: aStatementId attributedTo: anAttribution batch: aBatch.

PBDatabase >> backfill: aStatementId attributedTo: anAttribution
  ^ self backfill: aStatementId attributedTo: anAttribution batch: 100.

"Evaluate the migration whose chain starts at aStatementId (proposed or in force) over the snapshot of the version
 anAsOfOrNil names (nil: the current one), writing nothing and recording no precondition (rc6 migrations.dry_run,
 semantic/migrations.py:1916): a map {version, converted, failures: [{cell, error}], sample: [{cell, before,
 after}]}, at most aSample conversions shown."
PBDatabase >> dryRun: aStatementId asOf: anAsOfOrNil sample: aSample
  space _checkOpen.
  ^ (Smalltalk at: #PBMigrations) dryRun: self id: aStatementId asOf: anAsOfOrNil sample: aSample.

PBDatabase >> dryRun: aStatementId
  ^ self dryRun: aStatementId asOf: nil sample: 20.

"The value of this cell in aTransaction (ProtoBase MutableObject.get):
 aTransaction getMutable: name."
PBMutableObject >> get: aTransaction
  ^ aTransaction getMutable: self name.

"Runs aBlock with a new transaction and answers its value (ProtoBase's
 'with db.new_transaction() as tr:'). The transaction is committed when the
 block ends, normally or by a non-local return (^, Python's return inside the
 with block), if it is still active; a failure of that commit is signalled.
 It is aborted when an exception ends the block (ProtoBase's __exit__ aborts
 on any exception), and the exception goes on unchanged. There is no retry
 (run: retries).
 An exception that is not resumable can only end the block: it aborts at once
 and is passed. A resumable one, an Error such as ZeroDivide included (ruling
 R20b), is handed to the enclosing handlers with outer while inFlight is true:
 if they resume it, the block goes on from the signal with their value and
 nothing ends (an unhandled Warning or Notification resumes with nil); if they
 end it (return:, retry, falling off, ^) or it is unhandled and its default
 action ends the activation, the unwind passes through here with inFlight
 still true and the ensure: block aborts. So the transaction is aborted
 exactly when an exception unwinds the block, and committed otherwise,
 including a ^ taken after a resumed exception."
PBDatabase >> newTransactionDo: aBlock
  ^ self _transactionDo: aBlock caller: nil willRetry: false attribution: nil.

"newTransactionDo: aBlock as an attempt of run: by aCaller (nil: not one) that retries a conflict
 when aBoolean (PBTransaction >> _runAs:willRetry:), its commit declaring the checked attribution fields
 aFieldsOrNil."
PBDatabase >> _transactionDo: aBlock caller: aCaller willRetry: aBoolean attribution: aFieldsOrNil
  | tr inFlight result |
  tr := self newTransactionAttributedTo: aFieldsOrNil.
  aCaller isNil ifFalse: [tr _runAs: aCaller willRetry: aBoolean].
  inFlight := false.
  [[result := tr _runDuring: [aBlock value: tr]] on: Exception do: [:e | | answer |
       e isResumable ifFalse: [
         tr _abortLeaving.
         e pass].
       inFlight := true.
       answer := e outer.
       inFlight := false.
       e resume: answer]]
    ensure: [tr isActive ifTrue: [inFlight ifTrue: [tr _abortLeaving] ifFalse: [tr commit]]].
  ^ result.

"The milliseconds to wait after the failed attempt number anAttempt (from 0) of run:retries:backoff:
 (ProtoBase Database.run: uniform(d/2, d) seconds with d = min(high, low * 2^attempt)): d * (0.5 + r / 2)
 for r in [0, 1) drawn from aRandom, rounded to a whole number of milliseconds (a SmallInteger), never above the whole milliseconds of aHigh (so a fractional bound is not exceeded by rounding). The
 random source is a parameter so that the bounds are tested with a seeded Random, never by timing."
PBDatabase class >> backoffFor: anAttempt low: aLow high: aHigh random: aRandom
  | d |
  d := aHigh min: aLow * (2 raisedTo: anAttempt).
  ^ (d * (0.5 + (aRandom next / 2))) rounded min: aHigh floor.

"Runs aBlock with a new transaction and answers its value: run: aBlock retries: 10 backoff: #(1 200)."
PBDatabase >> run: aBlock
  ^ self run: aBlock retries: 10 backoff: #(1 200).

"run: aBlock retries: 10 backoff: #(1 200) attributedTo: anAttribution."
PBDatabase >> run: aBlock attributedTo: anAttribution
  ^ self run: aBlock retries: 10 backoff: #(1 200) attributedTo: anAttribution.

"run: aBlock retries: n backoff: #(1 200)."
PBDatabase >> run: aBlock retries: aCount
  ^ self run: aBlock retries: aCount backoff: #(1 200).

"Runs aBlock with a new transaction, as newTransactionDo: does, and answers its value (ProtoBase
 Database.run). A PBConflictError, signalled by the commit or by aBlock itself, aborts the
 attempt (newTransactionDo: aborts whenever an exception unwinds the block) and the block runs again with a
 fresh transaction, at most aCount more times, after waiting backoffFor:low:high:random: milliseconds
 ((Future after: d) wait; aBackoff is any two-element sequenceable collection (low high) in milliseconds, ProtoBase's seconds pair scaled). After
 the last retry the conflict is signalled again. Any other exception aborts the attempt and goes on
 unretried; notably PBOutcomeUnknownError, because the commit may have been applied. In cluster mode
 (cluster/round.st) every attempt commits as one caller, an Object made for this run:, with willRetry
 while retries are left; a conflict the commit round marks permitHeld (its permission kept for this
 retry, D50 held retries) is retried at once, without the backoff, and counts as an attempt; after
 any attempt that is not such a retry (success, another conflict, any error) the round is told that
 this caller's held retry is not coming (PBObjectSpace >> _dropKept:, proto_db _drop_kept). A block that ends its
 transaction itself is not committed again (newTransactionDo: commits only an active one). The checks of
 ProtoBase run first: aCount a non-negative Integer, aBackoff a pair of numbers 0 <= low <= high
 (PBValidationError). While the space traces its commits (PBObjectSpace >> _traceCommits:, a test seam), every
 conflicted attempt is recorded, { #attempt. the database name. the attempt number, from 0. permitHeld. the
 conflict's unit. its text }, so a run whose retries all conflicted tells whether they were held retries and
 on which unit."
PBDatabase >> run: aBlock retries: aCount backoff: aBackoff
  ^ self run: aBlock retries: aCount backoff: aBackoff attributedTo: nil.

"run: aBlock retries: aCount backoff: aBackoff, every attempt's commit declaring anAttribution (rc6
 Database.run(attribution=), transactions.py:2936-2955): the attribution is checked once, before the first
 attempt and after the checks of aCount and aBackoff (PBTransaction class >> checkedAttribution:), so an invalid
 one runs no attempt."
PBDatabase >> run: aBlock retries: aCount backoff: aBackoff attributedTo: anAttribution
  | low high random caller fields |
  (aCount isInteger and: [aCount >= 0]) ifFalse: [
    ^ PBValidationError signal: 'run: retries must be a non-negative Integer, not ' , aCount printString].
  ((aBackoff isKindOf: SequenceableCollection) and: [aBackoff size = 2]) ifFalse: [
    ^ PBValidationError signal: 'run: backoff must be a (low, high) pair of milliseconds, not '
      , aBackoff printString].
  low := aBackoff first.
  high := aBackoff last.
  ((low isNumber and: [high isNumber]) and: [low >= 0 and: [high >= low]]) ifFalse: [
    ^ PBValidationError signal: 'run: backoff must satisfy 0 <= low <= high, not ' , aBackoff printString].
  fields := PBTransaction checkedAttribution: anAttribution.
  random := Random new.
  caller := Object new.
  0 to: aCount do: [:attempt | | failed held value |
    failed := false.
    held := false.
    [value := [self _transactionDo: aBlock caller: caller willRetry: attempt < aCount attribution: fields] on: PBConflictError do: [:conflict |
        space isTracingCommits ifTrue: [space _traceCommit: { #attempt. self name. attempt. conflict permitHeld. conflict unit. conflict messageText }].
        attempt = aCount ifTrue: [conflict pass].
        failed := true.
        held := conflict permitHeld.
        nil]]
      ensure: [held ifFalse: [space _dropKept: caller]].
    failed ifFalse: [^ value].
    held ifFalse: [(Future after: (PBDatabase backoffFor: attempt low: low high: high random: random)) wait]].
  ^ PBUnexpectedError signal: 'run: the retry loop always answers or signals'.

"Sets this cell to aValue in aTransaction (ProtoBase MutableObject.set):
 aTransaction setMutable: name value: aValue."
PBMutableObject >> set: aTransaction value: aValue
  ^ aTransaction setMutable: self name value: aValue.
