"-- semsession.st: PBSemanticSession, the semantic catalog of one database version in its data form --

Phase 3 of the rc6 parity programme, Task 11, and Task 13 for the session date (proto_db/semantic/session.py at
v2.0.0rc6: semantic :112, valid_at :146, catalog :451, describe
:457, _mark_not_computed :507, statement_view :533, _view :540, verified_queries :561, reports :596, write_reports
:604, list_entities :617, version :640; rules.py rule_name :112; catalog/atoms.py _report_table). A session reads one
version, a PBSnapshot; its answers are neutral data (PBItemMaps in rc6's key order, Arrays, Strings and canonical
values), what PBSemanticJson writes as rc6's JSON. Making a session never refuses (pre-flight F27): the catalog is
verified at the first call that needs it (PBSemanticStore verifiedModelOf:, the loading rule), so a database that
lists a module this process cannot load gives a session whose first describe: refuses with the registry's text
(decision P2-2). The verified model is kept in the space under the immutable pointers it was verified from
(PBSemanticStore, decision P3-18), with the one schema every session over that key shares (values phases 1-3,
Task 8, V-23), and the session keeps the space's entry once it has read it; never a refusal (P2-17).

  aSnapshot semanticSession            a new session over the version (space.st)
  aTransaction semanticSession         a new session over the transaction (phase 5, Task 6; transactions.st)
  PBSemanticSession on: aSnapshotOrTransaction
                                       the same; anything else is PBUserError with rc6's text 'A semantic session
                                       reads a read snapshot (a Transaction or a Snapshot), not a <Python type
                                       name>' (a PBDatabase is a Database, a PBObjectSpace an ObjectSpace)
  aSession snapshot                    the version read: the PBSnapshot, or for a transaction's session its
                                       version view (_PBTransactionVersion, below)
  aSession transaction                 the PBTransaction of a transaction's session, nil for a snapshot's
  aSession validAt                     the session's valid-time date (D111): a CalendarDate or a DateTime, nil for
                                       none
  aSession validAt: anInstantOrNil     a new session over the same version that reads the world at anInstantOrNil
                                       (session.py semantic(source, valid_at=...), plan Task 13, decision P3-22): a
                                       role bound by lineage follows the member that holds then, and navigating a
                                       many end keeps the members whose period holds then; nil reads without a date
                                       (a lineage role then reads now). The receiver is unchanged; the new session
                                       starts with the verified model the receiver holds, verified from the same
                                       snapshot. Anything but a date, a datetime or nil is PBValidationError with
                                       rc6's text ('A session''s ''valid_at'' is the instant it reads the world at:
                                       a date or a datetime, of the kind of the periods it reads, not <Python type
                                       name>')
  aSession lineageOf: aHandleOrVersion the members of the lineage (validtime.st, plan Task 13)
  aSession catalog                     a copy of the verified catalog model (module_set, modules, entities, ...)
  aSession describe: aTypeName
  aSession describe: aTypeName qualifiers: aMapOrNil
      the composed type (PBComposition describe:in:notes:conflicts:) with the session's keys, in rc6's order:
      notes and conflicts of the statements in force (the view of the qualifiers given), migrations (the
      migrations in force about the type, a supertype or an element of one, D78), key_level for a relationship
      with a key (structural when it is enforced, else not_enforced), reports and write_reports (constraint name
      -> the stored report of its rule, when there are any, D77 and D99) and, in a qualified view, not_computed
      on each attribute a qualified defined concept composed (D101). A type the catalog does not describe is
      PBValidationError. Qualifiers are a map from a non-empty String to a value (PBValidationError 'qualifiers
      is a map from a non-empty str to a value, not ...' otherwise); nil or an empty map is the unqualified view
  aSession describeEnumeration: aName
      the named enumeration aName of the version (session.py describe_enumeration :509, D84): {name, values,
      enforced, meaning?, level, fields}, level structural for an enforced enumeration and described otherwise
      (PBComposition describeEnumeration:in:); an unknown name is PBValidationError (phase 5, Task 16)
  aSession statementView: aMapOrNil    {notes, conflicts, hidden_labels} of the statements in force in that view
  aSession verifiedQueriesOf: aTypeName
      the verified_query statements in force about the type, in commit order: {id, question, tree,
      parameters when it declares some}; a type the catalog does not describe is PBValidationError 'The semantic
      catalog describes no type <name>'
  aSession verbalization: aTypeName
  aSession verbalization: aTypeName qualifiers: aMapOrNil
  PBSemanticSession verbalize: aModel type: aTypeName language: 'en'
      the English sentences of the type's roles, lifecycles and rules in that view (verbalize.py, spec section
      8.4): derived on every call, never stored (plan Task 18, F20)
  aSession listEntities                {type_name, label, meaning} of each type the catalog describes, by type
                                       name, retired types left out (D78)
  aSession listEntities: aFilter       those whose type name, meaning, labels or synonyms contain aFilter,
                                       case-folded; a filter that is not a String is PBUserError
  aSession version                     {number, ref}: the version number and its reference in base64, which
                                       aDatabase snapshotAt: takes
  aSession reports, writeReports       the stored audit reports of the version (__semanticReports) and the latest
                                       write report of each rule since its audit (__semanticWriteReports), rule ->
                                       {rule, kind, version, checked, conforming, exempted, violators}; a root that
                                       is not a Dictionary, or a malformed entry, is PBCorruptionError naming the
                                       root and the rule
  aSession ruleName: aTypeName constraint: aConstraint
                                       'Type.constraint', the type the one that declares the rule
                                       (its inherited_from on a subtype): rules.rule_name

A session over a transaction (phase 5, Task 6; session.py semantic :112 and _read :187 over a Transaction) reads
the version the transaction started from, as rc6's does, and records in the transaction's read set what rc6
records: the semantic roots (__semanticCatalog, __semanticStatements, __semanticReports, ... every root whose name
starts with '__', reserved for the format, R37) are read from the base outside the read set, so describe:, catalog,
listEntities, verifiedQueriesOf:, statementView:, reports and version record nothing; an entity a query reaches is
read through the transaction (getMutable:, getRootObject:), which records its cell or its root as any read does
(R22.semantic); the notes of an entity record its key in __semanticNotes (rc6 _notes_unit: the root when it is
absent). Every read of a session over a transaction that is no longer active is PBUserError (the transaction's
text). A transaction's pending statements, installs and notes are read by these calls once a task writes them
(Tasks 7 and 13); none exists in Task 6.

The semantic writes (S5-W): create:with:, update:with:, link:role:to:, unlink:role:from:, relate:with:,
unrelate:with:, supersede:at:with:, reclassify:as:, note:named:value:, invoke:on:with:, propose:about:value: (and
qualifiers:evidence:reason:), accept: (reason:), replace:with:reason:, retract:reason:, withdraw:reason:,
proposeExtensionOf:elements:entity: (module:), proposeType:supertypes:elements:entity: (module:),
proposeMigration:about:to:conversion:reason:, promote:reason: (to:), audit:. Through a snapshot's session each is
PBUserError with rc6's text ('A semantic session over Snapshot(<db>, version=<n>) is read-only; write in a
transaction (Database.new_transaction)'); through a transaction's session, after the transaction's active check,
each passes the write gate (PBSemanticWriteGate, semgate.st), whose keys are all enabled (decision P5-46)."

Import from: 'protobase/errors'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/catalogitems'.
Import from: 'protobase/catalogmodel'.
Import from: 'protobase/compose'.
Import from: 'protobase/statements'.
Import from: 'protobase/migrations'.
Import from: 'protobase/semstore'.

"snapshot and validAt: what the session reads. verified: the space's entry { key. model. schema or nil } for the
 version (PBSemanticStore _verifiedEntryOf:), published once. migrationItems and migrated: the session's own memos of
 the stored migration items and of a type's migrations, read only when no shared schema answers (a pending
 catalog, statements of its own, a version without a key, or before the schema of its key is built: V-24)."
Object subclass: #PBSemanticSession instanceVariableNames: 'snapshot verified validAt migrationItems migrated'.

"=== constants ======================================================================================="

PBSemanticSession class >> reportsRoot
  ^ '__semanticReports'.

PBSemanticSession class >> writeReportsRoot
  ^ '__semanticWriteReports'.

"What a qualified description says of an attribute a qualified defined concept composed (_NOT_COMPUTED, D101)."
PBSemanticSession class >> notComputed
  ^ 'stated under qualifiers, so no query computes this definition: queries read the model without '
    , 'qualifiers (describe without qualifiers shows what they compute); retract it and state it again '
    , 'without qualifiers.'.

"The kinds of a ValidationReport (atoms.py REPORT_KINDS)."
PBSemanticSession class >> reportKinds
  ^ #('audit' 'commit').

"=== making a session ================================================================================"

PBSemanticSession class >> new
  ^ PBUserError signal: 'A semantic session is made with PBSemanticSession on: aSnapshot (or aSnapshot semanticSession)'.

PBSemanticSession class >> on: aSnapshot
  (aSnapshot isClassObject not and: [aSnapshot isKindOf: PBSnapshot]) ifTrue: [
    ^ self basicNew _setSnapshot: aSnapshot validAt: nil verified: nil].
  "A session over a transaction reads through its version view (phase 5, Task 6)."
  (aSnapshot isClassObject not and: [aSnapshot isKindOf: PBTransaction]) ifTrue: [
    ^ self basicNew _setSnapshot: (_PBTransactionVersion on: aSnapshot) validAt: nil verified: nil].
  ^ PBUserError signal: 'A semantic session reads a read snapshot (a Transaction or a Snapshot), not a '
    , (self _sourceTypeName: aSnapshot).

"Python's type(source).__name__ of what on: refuses: proto_db's class name for a database and a space, else as
 PBCatalogModel pyTypeName: names a value."
PBSemanticSession class >> _sourceTypeName: anObject
  anObject isClassObject ifFalse: [
    (anObject isKindOf: PBDatabase) ifTrue: [^ 'Database'].
    (anObject isKindOf: PBObjectSpace) ifTrue: [^ 'ObjectSpace']].
  ^ PBCatalogModel pyTypeName: anObject.

PBSemanticSession >> _setSnapshot: aSnapshot validAt: anInstantOrNil verified: anEntryOrNil
  "Runs once, on a fresh instance: the snapshot, never nil once set, guards it, so a session at no date with no
   verified entry cannot be initialised again (finding 13 M5)."
  snapshot isNil ifFalse: [^ PBUserError signal: 'PBSemanticSession is initialised once'].
  snapshot := aSnapshot.
  validAt := anInstantOrNil.
  verified := anEntryOrNil.
  ^ self.

PBSemanticSession >> snapshot
  ^ snapshot.

"The PBTransaction this session reads and writes through, nil for a session over a snapshot."
PBSemanticSession >> transaction
  ^ snapshot _transactionOrNil.

"PBUserError (the transaction's text) when the session is over a transaction that is no longer active (rc6
 _check_active at each read of a transaction's session); nothing for a snapshot's."
PBSemanticSession >> _checkReadable
  | tr |
  tr := self transaction.
  tr isNil ifFalse: [tr _activeState].
  ^ self.

"aBlock's value as one session read (decision P5-32): over a transaction, a shared claim of it for the whole call
 (PBTransaction >> _reading:), so no operation, raw write, commit or abort of another thread runs in its middle, as
 rc6's transaction lock holds it for a session call; over a snapshot, aBlock's value.
 The pattern (ledger line 113): every public read of the session, and of PBEntityReader, is written
 '^ self _reading: [ ... ]'. It is kept as one visible line per read rather than hidden in a helper, so that a read
 that forgets it is seen in review. Many of those blocks end with a '^' (the method's answer, returned from inside the
 block): the claim is released all the same, in the ensure: of PBTransaction >> _reading:, which runs once on a
 non-local return (the protoST floor checks it: PBFloor ensureRunsOnce, decision P5-50)."
PBSemanticSession >> _reading: aBlock
  | tr |
  tr := self transaction.
  tr isNil ifTrue: [^ aBlock value].
  ^ tr _reading: aBlock.

"Record, in the read set of a transaction's session, the unit the notes of the entity of the cell aCellName
 depend on (rc6 _notes_unit; PBTransaction >> _recordNotesOf:); nothing for a snapshot's."
PBSemanticSession >> _recordNotesOf: aCellName
  | tr |
  tr := self transaction.
  tr isNil ifFalse: [tr _recordNotesOf: aCellName].
  ^ self.

"=== the session date (D111; session.py semantic :112, valid_at :146) ================================"

PBSemanticSession >> validAt
  ^ validAt.

"A new session over the receiver's snapshot at anInstantOrNil (see the class comment; decision P3-22). The verified
 model is the snapshot's whatever the date, so the new session starts with the one the receiver holds (nil when the
 receiver has not verified yet): the space's entry for the same immutable snapshot, never a new cache."
PBSemanticSession >> validAt: anInstantOrNil
  (anInstantOrNil isNil or: [anInstantOrNil isClassObject not
      and: [(anInstantOrNil isKindOf: CalendarDate) or: [anInstantOrNil isKindOf: DateTime]]]) ifFalse: [
    ^ PBValidationError signal: 'A session''s ''valid_at'' is the instant it reads the world at: a date or a datetime, '
      , 'of the kind of the periods it reads, not ' , (PBCatalogModel pyTypeName: anInstantOrNil)].
  ^ self class basicNew _setSnapshot: snapshot validAt: anInstantOrNil verified: verified.

PBSemanticSession >> printOn: aStream
  aStream nextPutAll: 'PBSemanticSession('; print: snapshot.
  validAt isNil ifFalse: [aStream nextPutAll: ' at '; print: validAt].
  aStream nextPut: $).

"=== the verified catalog ============================================================================="

"The verified model of the version: verified at the first call, then kept by this session as the space's entry
 (session.py _verified: the model is memoized per session; PBSemanticStore _verifiedEntryOf:). A refusal is signalled
 and never kept: the next call verifies again. A
 session over a transaction that stages module installs reads with the transaction's installed modules (rc6 _stamp
 keys its memo on them, session.py): it keeps nothing itself, and the space's memo, keyed on the listed names
 (PBSemanticStore verifiedKeyOf:), answers for the list it stages (decision P5-27's requirement; phase 5, Task 7);
 when its installs write the semantic catalog, the model its commit would write, never memoized (Task 8)."
PBSemanticSession >> _verified
  self _checkReadable.
  self _pendingCatalog ifTrue: [^ PBSemanticStore verifiedModelOf: snapshot].
  verified notNil ifTrue: [^ verified at: 2].
  ^ (self _publishVerified: (PBSemanticStore _verifiedEntryOf: snapshot)) at: 2.

"Whether the catalog the session reads is its transaction's own, not the stored catalog of the version it started
 from (session.py _pending_catalog): the transaction stages installs, or changes the statements in force (phase 5,
 Task 13)."
PBSemanticSession >> _pendingCatalog
  | transaction |
  transaction := snapshot _transactionOrNil.
  ^ transaction notNil and: [transaction _installState isPending or: [transaction _statementState changes]].

"Publish anEntry ({ key. model. schema or nil }) as the session's verified entry, once, by compare-and-swap from
 nil; the loser of a race (two threads reading one session) answers the winner's, so both read one model."
PBSemanticSession >> _publishVerified: anEntry
  self compareAndSet: #verified from: nil to: anEntry.
  ^ verified.

"Whether the session reads the catalog the version stores, so the schema its key shares: a snapshot's session, or a
 transaction's that stages no install and holds no statement of its own (none pending: _ownStatementItems is
 empty). A pending catalog (_pendingCatalog) implies false. Reads two immutable states, allocates nothing."
PBSemanticSession >> _readsStoredCatalog
  | tr |
  tr := self transaction.
  tr isNil ifTrue: [^ true].
  ^ tr _installState isPending not and: [tr _statementState items isEmpty].

"The schema the space keeps for the key of anEntry (the session's verified entry), or nil: the entry has no key
 (the version is verified at every read), or no schema was built for it yet, or the space's entry for the key holds
 another model (it was dropped and verified again since this session read it; V-23). A schema found in the space,
 not yet in the session's entry, is adopted (_adoptVerified:over:), so the session looks it up once."
PBSemanticSession >> _keptSchemaOf: anEntry
  | found |
  (anEntry at: 1) isNil ifTrue: [^ nil].
  found := anEntry at: 3.
  found isNil ifFalse: [^ found].
  found := snapshot database space registries _verifiedEntryAt: (anEntry at: 1).
  found isNil ifTrue: [^ nil].
  ^ (self _adoptVerified: found over: anEntry) at: 3.

"Replace the session's verified entry anEntry by aKeptEntry, the space's entry for the same key and the same model
 with its schema, by compare-and-swap from anEntry, and answer the session's entry then; an entry of another model,
 or one without a schema, is never adopted (the answer is then { key. model. nil }, anEntry's). The model the
 session answers is the same object before and after, so two threads reading one session still read one model
 (V-23)."
PBSemanticSession >> _adoptVerified: aKeptEntry over: anEntry
  ((aKeptEntry at: 2) == (anEntry at: 2) and: [(aKeptEntry at: 3) notNil]) ifFalse: [^ anEntry].
  self compareAndSet: #verified from: anEntry to: aKeptEntry.
  ^ verified.

"The shared schema when the session reads its stored catalog and the schema of its key is built, else nil. Never
 verifies: its callers read the verified model first."
PBSemanticSession >> _sharedSchemaOrNil
  | entry |
  self _readsStoredCatalog ifFalse: [^ nil].
  entry := verified.
  entry isNil ifTrue: [^ nil].
  ^ self _keptSchemaOf: entry.

"The items of the version's stored statements, read afresh (decision P3-13), then the pending ones of the session's
 transaction (transaction nil, sequence their position; rc6 _statement_items: stored + own; a snapshot has none).
 Read without entering a read set."
PBSemanticSession >> _statementItems
  ^ self _storedStatementItems , self _ownStatementItems.

PBSemanticSession >> _storedStatementItems
  ^ PBStatements itemsIn: snapshot.

PBSemanticSession >> _ownStatementItems
  | tr |
  tr := self transaction.
  ^ tr isNil ifTrue: [#()] ifFalse: [tr _pendingStatementItems].

"The items of the version's accepted migrations (PBMigrations storedIn:) and, in a transaction that wrote statements,
 its own ones. The stored items are a function of the version's statements root, whose pointer is in the verified
 key: a session that reads the stored catalog reads them as the part 'migrationItems' of the shared schema
 (values phases 1-3, Task 8), seeded when the schema is built. Without a shared schema (a pending catalog, a version
 without a key, or before the schema of the key is built) they are decoded at the first call and kept by this
 session (finding 12a M6; kept, not computed per call, so that a fresh schema build in an install transaction
 decodes no statement: V-24). Either way a function of the immutable snapshot, so the kept items equal a fresh
 decode (tests/unit/semantic_verified_memo.st). Published once by compare-and-swap from nil; a decode that refuses
 keeps nothing."
PBSemanticSession >> _migrationItems
  | shared found tr staged read items |
  shared := self _sharedSchemaOrNil.
  shared isNil ifFalse: [
    "Read first with a block that captures nothing (no table entry on a hit), then compute (idiom rules)."
    found := shared _part: 'migrationItems' ifAbsent: [nil].
    found isNil ifFalse: [^ found].
    ^ shared _part: 'migrationItems' ifAbsent: [PBMigrations storedIn: snapshot]].
  "With statements of this transaction's own, the migrations in force over the stored items and them (rc6
   session._migration_items; phase 5, Task 15): a function of the snapshot and the immutable statement state they
   are staged in, kept for that state in the migrated memo ({ model or nil. state. items. type -> values },
   _migrationsOf:model:), so a schema built afresh after the transaction ended reads no root (Task 8 fix round 1);
   another state (a statement written since) computes them again."
  tr := self transaction.
  staged := tr isNil ifTrue: [nil] ifFalse: [tr _statementState].
  (staged notNil and: [staged items isEmpty not]) ifTrue: [
    read := migrated.
    (read notNil and: [(read at: 2) == staged]) ifTrue: [^ read at: 3].
    items := PBMigrations migrationItemsOf: self _storedStatementItems , staged pendingItems.
    self compareAndSet: #migrated from: read to: { nil. staged. items. _PBNameMap empty }.
    ^ items].
  migrationItems isNil ifFalse: [^ migrationItems].
  self compareAndSet: #migrationItems from: nil to: (PBMigrations storedIn: snapshot).
  ^ migrationItems.

"The migration values that convert a stored record of aTypeName through the catalog aModel (rc6 session._migrations,
 session.py:251): PBMigrations migrationsOf:in:migrationItems: over this session's migration items, those about the
 type or a supertype, or an element of one, in composition order; #() when none. A session that reads the stored
 catalog, for the model of its shared schema, reads them as the schema's part 'migrations <type name>' (values
 phases 1-3, Task 8): a function of the key's model and stored statements, one per type for every session over the
 key, kept only for a type the catalog describes (any other type name is computed at every call, kept nowhere: the
 type name comes from a stored record, and records of types the catalog does not describe must not grow a shared
 schema; phase 2 review, Minor 1). Otherwise (a pending catalog, statements of its own, another model, no shared
 schema yet: pre-flight ruling C8, V-24) they are kept as rc6 keeps them
 (session._migrated, phase 5 fix wave F5): per type, for one model and one pending statement state, an immutable
 { model. statement state. items. type name -> values } replaced by compare-and-swap from the memo this call read,
 retried on a lost swap from the memo the winner left, so no thread's entry is dropped (re-review R3: the swap
 re-read the variable, an unconditional replace); another model or another statement state of the transaction (a
 statement this session wrote) starts a new one. The migration items are a function of the snapshot and that
 statement state, and a type's values a function of them and the model, so a kept value equals a fresh computation. Before it, every
 record a backfill batch or a read converted computed the linearization of its type and, in a transaction with
 statements of its own, decoded every stored statement again."
PBSemanticSession >> _migrationsOf: aTypeName model: aModel
  | shared key tr staged read memo found out |
  shared := self _sharedSchemaOrNil.
  (shared notNil and: [shared model == aModel]) ifTrue: [
    key := 'migrations ' , aTypeName.
    "Read first with a block that captures nothing (no table entry on a hit), then compute (idiom rules)."
    found := shared _part: key ifAbsent: [nil].
    found isNil ifFalse: [^ found].
    "Kept only for a type the catalog describes (V-25 to V-27): a record of a type the catalog does not describe
     (an opaque atom) computes and keeps nothing, so stored type names never grow a shared schema."
    (shared _entity: aTypeName) isNil ifTrue: [
      ^ PBMigrations migrationsOf: aTypeName in: aModel migrationItems: self _migrationItems].
    ^ shared _part: key ifAbsent: [PBMigrations migrationsOf: aTypeName in: aModel migrationItems: self _migrationItems]].
  tr := self transaction.
  staged := tr isNil ifTrue: [nil] ifFalse: [tr _statementState].
  [read := migrated.
   memo := read.
   (memo isNil or: [(memo at: 1) ~~ aModel or: [(memo at: 2) ~~ staged]]) ifTrue: [
     memo := { aModel. staged. self _migrationItems. _PBNameMap empty }].
   found := memo at: 4.
   (found includesKey: aTypeName) ifTrue: [^ found at: aTypeName].
   out := PBMigrations migrationsOf: aTypeName in: aModel migrationItems: (memo at: 3).
   self compareAndSet: #migrated from: read to: { aModel. staged. memo at: 3. found _with: aTypeName value: out }]
    whileFalse.
  ^ out.

"The session's schema (PBEntityReader >> schema). A session that reads the stored catalog (_readsStoredCatalog)
 reads the schema the space keeps for its verified key, shared by every session over that key, built by the first
 that needs it (PBSpaceRegistries _keepVerified:schema:at:; values phases 1-3, Task 8, M1, M2, V-23). Every other
 session builds the schema afresh at every call (PBEntityReader schemaOf:model:verified:): a pending catalog (installs it
 stages, or statement changes: its model is the one its commit would write, so a write after an install of the same
 transaction meets the installed elements; rc6 _operations keys its schema memo on the model, phase 5, Task 9),
 statements of its own (their migrations count), and a version without a key (verified at every read).

 Why the shared schema answers what a fresh build answers: a PBSchema is made of the verified model, the registry,
 the retirements and the closed aliases. In the stored case the model is the key's (P3-18: the key names one
 verification forever, P2-25); the retirements and closed aliases are functions of that model and of the stored
 migration items, a function of the version's statements root, whose pointer is in the key; the registry is a
 function of the space's module directory and the listed names, both in the key (two registries of one key are
 built equal, R257; a transaction's resolves through the space's binding for the same list). The parts the schema
 computes later are functions of these inputs. The registry is still read first, as a fresh build reads it, so a
 registry that refuses (a transaction's mismatch, P2-12) refuses at the same moment. No caller runs with the space
 root held (P-C, V-4): sessions, entity readers and PBConstraints checkCommit: run in the caller, outside the root.
 A build that refuses keeps nothing and refuses again at the next call (P2-17).

 The transaction is checked as before Task 8: a pending catalog reads its model through _verified at every call (it
 was never kept); every other session checks it only until it holds its verified entry, and then builds from the
 held model (statements of its own, no key) or reads the shared schema, so a version read before the transaction
 ended answers respondsTo: and resolve: after it, as the per-session memo did (Task 8 fix round 1)."
PBSemanticSession >> _schema
  | entry found model |
  self _pendingCatalog ifTrue: [
    model := self _verified.
    ^ PBEntityReader schemaOf: self model: model verified: model].
  "The session's entry, once it has read the model (a fresh build reads the model first too)."
  entry := verified.
  entry isNil ifTrue: [
    self _verified.
    entry := verified].
  entry isNil ifTrue: [
    model := self _verified.
    ^ PBEntityReader schemaOf: self model: model verified: model].
  model := entry at: 2.
  (self _readsStoredCatalog not or: [(entry at: 1) isNil]) ifTrue: [
    ^ PBEntityReader schemaOf: self model: model verified: model].
  snapshot registry.
  found := self _keptSchemaOf: entry.
  found isNil ifFalse: [^ found].
  found := PBEntityReader schemaOf: self model: model verified: model.
  "Seeded before the schema is shared: the items this build read (the session's own memo)."
  found _part: 'migrationItems' ifAbsent: [self _migrationItems].
  ^ (self _adoptVerified: (snapshot database space registries _keepVerified: (entry at: 2) schema: found
      at: (entry at: 1)) over: entry) at: 3.

"=== reading ========================================================================================="

PBSemanticSession >> catalog
  ^ self _reading: [
  ^ PBCatalogItems copy: self _verified.]

PBSemanticSession >> describe: aTypeName
  ^ self _reading: [
  ^ self describe: aTypeName qualifiers: nil.]

"The named enumeration aName of the version (session.py describe_enumeration :509, D84)."
PBSemanticSession >> describeEnumeration: aName
  ^ self _reading: [
  ^ PBComposition describeEnumeration: aName in: self _verified.]

PBSemanticSession >> describe: aTypeName qualifiers: aQualifiers
  ^ self _reading: [
  | found model view described lin migrations |
  found := self _view: aQualifiers.
  model := found first.
  view := found last.
  described := PBComposition describe: aTypeName in: model notes: (view at: 'notes') conflicts: (view at: 'conflicts').
  lin := (PBComposition linearizationOf: aTypeName in: model) asSet.
  migrations := self _migrationItems select: [:item |
    lin includes: (PBMigrations subjectType: (item at: 'subject') in: (model at: 'entities'))].
  migrations isEmpty ifFalse: [
    described at: 'migrations' put: (migrations collect: [:item |
      | value out |
      value := item at: 'value'.
      out := PBItemMap new.
      out at: 'id' put: (item at: 'id'); at: 'op' put: (value at: 'op'); at: 'state' put: (value at: 'state');
        at: 'from' put: (PBCatalogItems copy: (value at: 'from' ifAbsent: [nil]));
        at: 'to' put: (PBCatalogItems copy: (value at: 'to' ifAbsent: [nil])).
      out]) asArray].
  ((described includesKey: 'roles') and: [self _truthy: (described at: 'key' ifAbsent: [nil])]) ifTrue: [
    described at: 'key_level' put: ((self _truthy: (described at: 'key_enforced' ifAbsent: [nil]))
      ifTrue: ['structural'] ifFalse: ['not_enforced'])].
  { 'reports' -> self reports. 'write_reports' -> self writeReports } do: [:pair |
    | shown |
    shown := PBItemMap new.
    (described at: 'constraints' ifAbsent: [#()]) do: [:constraint |
      | rule |
      rule := self ruleName: aTypeName constraint: constraint.
      (pair value includesKey: rule) ifTrue: [shown at: (constraint at: 'name') put: (pair value at: rule)]].
    shown isEmpty ifFalse: [described at: pair key put: shown]].
  (self _truthy: aQualifiers) ifTrue: [self _markNotComputed: described].
  ^ described.]

"Mark, in the qualified description aDescribed, each attribute a qualified defined concept composed (one stored
 before such statements were refused, D101) with not_computed (_mark_not_computed)."
PBSemanticSession >> _markNotComputed: aDescribed
  | qualified |
  qualified := PBStatements qualifiedConcepts: self _statementItems.
  qualified isEmpty ifTrue: [^ aDescribed].
  (aDescribed at: 'attributes' ifAbsent: [#()]) do: [:element |
    ((element at: 'provenance' ifAbsent: [#()]) anySatisfy: [:origin | qualified includesKey: origin]) ifTrue: [
      element at: 'not_computed' put: self class notComputed]].
  ^ aDescribed.

"The subject 'Type.name' of a qualified defined concept in force that defines the name of anUndeclared ({ type.
 name }, a step the catalog does not declare on that type) on that type, one of its supertypes or one of its
 subtypes, or nil (session.py _qualified_subject, D101): the reason a query refusing that step gives."
PBSemanticSession >> qualifiedSubject: anUndeclared
  ^ self _reading: [
  | base name model entities related |
  anUndeclared isNil ifTrue: [^ nil].
  base := anUndeclared first.
  name := anUndeclared last.
  model := self _verified.
  entities := model at: 'entities'.
  related := (entities includesKey: base) ifTrue: [PBComposition subtypesOf: base in: model] ifFalse: [Set with: base].
  ((PBStatements qualifiedConcepts: self _statementItems) values asArray asSortedCollection: [:a :b | a <= b]) do: [:subject |
    | dot owner concept |
    dot := (subject size to: 1 by: -1) detect: [:i | (subject at: i) = $.] ifNone: [0].
    owner := dot = 0 ifTrue: [''] ifFalse: [subject copyFrom: 1 to: dot - 1].
    concept := subject copyFrom: dot + 1 to: subject size.
    (concept = name and: [(entities includesKey: owner) and: [(related includes: owner)
        or: [(PBComposition subtypesOf: owner in: model) includes: base]]]) ifTrue: [^ subject]].
  ^ nil.]

PBSemanticSession >> statementView: aQualifiers
  ^ self _reading: [
  ^ (self _view: aQualifiers) last.]

"{ the catalog model of the view aQualifiers (the verified catalog when there are none). what the statements say in
 it, notes, conflicts and hidden_labels } (_view)."
PBSemanticSession >> _view: aQualifiers
  | model items given found |
  model := self _verified.
  items := self _statementItems.
  (aQualifiers isNil or: [(PBStatements _isMap: aQualifiers) and: [aQualifiers isEmpty]]) ifTrue: [
    ^ { model. PBStatements view: items qualifiers: nil codeModel: nil }].
  ((PBStatements _isMap: aQualifiers) and: [
      (PBItemMap keysOf: aQualifiers) allSatisfy: [:key | (PBStatements _isText: key) and: [key notEmpty]]]) ifFalse: [
    ^ PBValidationError signal: 'qualifiers is a map from a non-empty str to a value, not '
      , (PBCatalogModel repr: aQualifiers)].
  given := PBItemMap new.
  (PBItemMap keysOf: aQualifiers) do: [:key | given at: key put: (PBCodec canonical: (aQualifiers at: key))].
  found := PBStatements view: items qualifiers: given codeModel: (PBSemanticStore codeModel: model).
  model := found at: 'model'.
  found removeKey: 'model'.
  ^ { model. found }.

"=== verbalization (session.py verbalization :548, verbalize.py; spec section 8.4, D81; plan Task 18, F20) ==="

"The English sentences that say what the roles, lifecycles and rules of aTypeName state in the view of the
 session's catalog (rc6's session.verbalization with no qualifiers): derived on every call, never stored."
PBSemanticSession >> verbalization: aTypeName
  ^ self _reading: [
  ^ self verbalization: aTypeName qualifiers: nil.]

"The same in the view aQualifiers (nil: none): verbalize.py verbalize over (_view: aQualifiers) first. The roles (the
 attributes with a target, then the roles), each 'Each <owner> has <quantity> <role>: <a|an> <target>.'; then each
 attribute with transitions, 'Each <owner>'s <field> changes from <steps><finals>.'; then each rule, 'Rule <name>
 (<effective level>): <meaning>.'. A type is named by its label (und, else en), else by the last component of its
 name. A role whose cardinality has no quantity is PBValidationError with rc6's text. English is the one language
 of rc6's templates; no other is offered."
PBSemanticSession >> verbalization: aTypeName qualifiers: aQualifiers
  ^ self _reading: [
  ^ self class verbalize: (self _view: aQualifiers) first type: aTypeName language: 'en'.]

"verbalize.py verbalize: the sentences of aTypeName in the catalog model aModel, in aLanguage; English ('en') is
 the one language of rc6's templates, any other PBValidationError with rc6's text."
PBSemanticSession class >> verbalize: aModel type: aTypeName language: aLanguage
  | model entity owner sentences roles |
  aLanguage = 'en' ifFalse: [
    ^ PBValidationError signal: 'There are no verbalization templates for the language '
      , (PBCatalogModel repr: aLanguage) , '; they exist for [''en'']'].
  model := aModel.
  entity := PBComposition describe: aTypeName in: model.
  owner := self _verbalName: aTypeName in: model.
  sentences := OrderedCollection new.
  roles := OrderedCollection new.
  roles addAll: ((entity at: 'attributes' ifAbsent: [#()]) asArray select: [:a | a includesKey: 'target']).
  roles addAll: (entity at: 'roles' ifAbsent: [#()]) asArray.
  roles do: [:role |
    | quantity target an |
    quantity := self _quantity: (role at: 'cardinality').
    quantity isNil ifTrue: [
      ^ PBValidationError signal: 'The role ' , (PBCatalogModel repr: (role at: 'name')) , ' of ' , aTypeName
        , ' has a cardinality (' , (PBCatalogModel repr: (role at: 'cardinality')) , ') that ''en'' has no quantity for'].
    target := self _verbalName: (role at: 'target') in: model.
    an := target notEmpty and: [('AEIOaeio' includes: target first)
      and: [(#('Eu' 'eu' 'One' 'one') anySatisfy: [:prefix | target beginsWith: prefix]) not]].
    sentences add: 'Each ' , owner , ' has ' , quantity , ' ' , (role at: 'name') , ': '
      , (an ifTrue: ['an'] ifFalse: ['a']) , ' ' , target , '.'].
  (entity at: 'attributes' ifAbsent: [#()]) do: [:field |
    (PBCatalogModel _isFalsy: (field at: 'transitions' ifAbsent: [nil])) not ifTrue: [
      sentences add: (self _lifecycle: field owner: owner)]].
  (entity at: 'constraints' ifAbsent: [#()]) do: [:constraint |
    | meaning |
    meaning := constraint at: 'meaning' ifAbsent: [nil].
    (PBCatalogModel _isFalsy: meaning) not ifFalse: [meaning := 'no meaning is declared'].
    sentences add: 'Rule ' , (constraint at: 'name') , ' (' , (PBComposition effectiveLevel: constraint) , '): '
      , meaning , '.'].
  ^ sentences asArray.

"verbalize.py _name: the label of the type (und, else en), else the last component of its name."
PBSemanticSession class >> _verbalName: aTypeName in: aModel
  | entity label found dot |
  entity := (aModel at: 'entities') at: aTypeName ifAbsent: [nil].
  label := entity isNil ifTrue: [nil] ifFalse: [entity at: 'label' ifAbsent: [nil]].
  (label notNil and: [(PBCatalogModel _isFalsy: label) not]) ifTrue: [
    found := label at: 'und' ifAbsent: [nil].
    (found notNil and: [(PBCatalogModel _isFalsy: found) not]) ifTrue: [^ found].
    found := label at: 'en' ifAbsent: [nil].
    (found notNil and: [(PBCatalogModel _isFalsy: found) not]) ifTrue: [^ found]].
  dot := (aTypeName size to: 1 by: -1) detect: [:i | (aTypeName at: i) = $.] ifNone: [0].
  ^ aTypeName copyFrom: dot + 1 to: aTypeName size.

"verbalize.py _quantity: the quantity of a cardinality (the four of format 6, or a bound, D84), or nil."
PBSemanticSession class >> _quantity: aCardinality
  | bounds |
  aCardinality = 'one' ifTrue: [^ 'exactly one'].
  aCardinality = '0..1' ifTrue: [^ 'at most one'].
  aCardinality = 'many' ifTrue: [^ 'any number of'].
  aCardinality = '1..*' ifTrue: [^ 'one or more'].
  bounds := PBDeclarationChecks boundsOf: aCardinality.
  bounds isNil ifTrue: [^ nil].
  (bounds at: 2) isNil ifTrue: [^ 'at least ' , (bounds at: 1) printString].
  ^ 'from ' , (bounds at: 1) printString , ' to ' , (bounds at: 2) printString.

"verbalize.py _listed: A, A or B, A, B or C."
PBSemanticSession class >> _listed: anItems word: aWord
  anItems size = 1 ifTrue: [^ anItems first].
  ^ (', ' join: (anItems allButLast collect: [:each | each asString])) , ' ' , aWord , ' ' , anItems last asString.

"verbalize.py _lifecycle: the sentence of the lifecycle of aField (an attribute with transitions)."
PBSemanticSession class >> _lifecycle: aField owner: anOwner
  | transitions values steps finals final |
  transitions := aField at: 'transitions'.
  values := (aField at: 'values' ifAbsent: [#()]) asArray.
  steps := (values select: [:state | transitions includesKey: state]) collect: [:state |
    state asString , ' to ' , (self _listed: (transitions at: state) asArray word: 'or')].
  finals := values reject: [:state | transitions includesKey: state].
  final := finals isEmpty
    ifTrue: ['']
    ifFalse: ['; ' , (self _listed: finals word: 'and') , (finals size = 1 ifTrue: [' is final'] ifFalse: [' are final'])].
  ^ 'Each ' , anOwner , '''s ' , (aField at: 'name') , ' changes from ' , (', and from ' join: steps) , final , '.'.

PBSemanticSession >> verifiedQueriesOf: aTypeName
  ^ self _reading: [
  ((self _verified at: 'entities') includesKey: aTypeName) ifFalse: [
    ^ PBValidationError signal: 'The semantic catalog describes no type ' , (PBCatalogModel repr: aTypeName)].
  ^ PBStatements verifiedQueriesOf: aTypeName in: self _statementItems.]

"rc6's statements(subject=, kind=, status=) (session.py :1215): the version's stored statements in commit order,
 then the pending ones of the session's transaction (transaction nil, sequence their position), those with the given
 subject, kind and status (nil for any), each rc6's statement view (statements.py statement_view :1814): every field
 of the record but ext, an absent one nil, qualifiers an empty map and evidence an empty Array when absent."
PBSemanticSession >> statementsAbout: aSubjectOrNil kind: aKindOrNil status: aStatusOrNil
  ^ self _reading: [
  | out |
  out := OrderedCollection new.
  ((PBStatements _sorted: self _storedStatementItems by: [:item | PBStatements _order: item]) , self _ownStatementItems)
    do: [:item |
    ((aSubjectOrNil isNil or: [(item at: 'subject' ifAbsent: [nil]) = aSubjectOrNil])
        and: [(aKindOrNil isNil or: [(item at: 'kind' ifAbsent: [nil]) = aKindOrNil])
        and: [aStatusOrNil isNil or: [(item at: 'status' ifAbsent: [nil]) = aStatusOrNil]]])
      ifTrue: [out add: (self class statementView: item)]].
  ^ out asArray.]

PBSemanticSession class >> statementView: anItem
  | view |
  view := PBItemMap new.
  PBStatements statementFields do: [:name |
    | value |
    value := anItem at: name ifAbsent: [
      name = 'qualifiers' ifTrue: [PBItemMap new] ifFalse: [name = 'evidence' ifTrue: [#()] ifFalse: [nil]]].
    (name = 'qualifiers' or: [name = 'attribution' and: [value notNil]]) ifTrue: [value := PBStatements _dictOf: value].
    name = 'evidence' ifTrue: [value := value asArray copy].
    view at: name put: value].
  ^ view.

PBSemanticSession >> listEntities
  ^ self _reading: [
  ^ self listEntities: nil.]

PBSemanticSession >> listEntities: aFilter
  ^ self _reading: [
  | needle entities out |
  (aFilter isNil or: [PBStatements _isText: aFilter]) ifFalse: [
    ^ PBUserError signal: 'The filter of list_entities is a str or None, not ' , (PBCatalogModel pyTypeName: aFilter)].
  needle := aFilter isNil ifTrue: [nil] ifFalse: [self class casefold: aFilter].
  entities := self _verified at: 'entities'.
  out := OrderedCollection new.
  (_PBNames sorted: entities keys asArray) do: [:typeName |
    | entity |
    entity := entities at: typeName.
    (PBMigrations isRetired: entity) ifFalse: [
      | label texts |
      texts := OrderedCollection with: typeName with: (entity at: 'meaning' ifAbsent: ['']).
      label := entity at: 'label' ifAbsent: [nil].
      label isNil ifFalse: [(PBItemMap keysOf: label) do: [:k | texts add: (label at: k)]].
      texts addAll: (entity at: 'synonyms' ifAbsent: [#()]) asArray.
      (needle isNil or: [texts anySatisfy: [:text | (self class casefold: text) includesSubstring: needle]])
        ifTrue: [
          | row |
          row := PBItemMap new.
          row at: 'type_name' put: typeName;
            at: 'label' put: (label isNil ifTrue: [nil] ifFalse: [PBStatements _dictOf: label]);
            at: 'meaning' put: (entity at: 'meaning' ifAbsent: [nil]).
          out add: row]]].
  ^ out asArray.]

"Python's str.casefold of aString, the full Unicode case folding of every code point (PBCaseFolding, a table
 generated from the rc6 venv's Python, casefolding.st): Greek, Cyrillic, Latin Extended and the foldings longer
 than one code point ('ß' to 'ss') fold as proto_db folds them."
PBSemanticSession class >> casefold: aString
  ^ PBCaseFolding casefold: aString.

PBSemanticSession >> version
  ^ self _reading: [
  | out |
  self _checkReadable.
  out := PBItemMap new.
  out at: 'number' put: snapshot version; at: 'ref' put: snapshot ref base64Encoded.
  ^ out.]

"=== the report roots (atoms.py audit_reports, write_reports, _report_table) ========================="

PBSemanticSession >> reports
  ^ self _reading: [
  self _checkReadable.
  ^ self class reportTable: (snapshot getRootObject: self class reportsRoot) root: self class reportsRoot kind: 'audit'.]

"The commit report of the session's version (session.py commit_report :570; decision D77): the reports of the
 warned and audited rules that the commit which wrote this version violated, each a PBItemMap {rule, kind 'commit',
 version, checked, conforming, exempted, violators (an Array of at most 20 cell names)}, in rule order; #() when it
 violated none. A transaction's session reads the version it started from (its own commit's report is the next
 version's), without entering a read set."
PBSemanticSession >> commitReport
  ^ self _reading: [
  self _checkReadable.
  ^ self class commitReports: (self class commitReportValue: (snapshot getRootObject: self class commitReportRoot)).]

PBSemanticSession class >> commitReportRoot
  ^ '__commitReport'.

"aValue, the value of __commitReport read from a version (nil: absent), checked: a value that is not a List is
 PBCorruptionError (atoms.py commit_report_value)."
PBSemanticSession class >> commitReportValue: aValue
  (aValue isNil or: [PBCatalogItems _is: aValue kindOf: PBList]) ifFalse: [
    ^ self _corrupt: self commitReportRoot detail: 'its value is a ' , (PBRegistryRoots _pyTypeName: aValue)
      , ', not a List'].
  ^ aValue.

"The reports of the commit report aList (nil: none), as PBItemMaps of their required fields and violators (an Array),
 ext left out, in order (atoms.py commit_reports). An element that is not a ValidationReport of kind 'commit', or a
 malformed one, is PBCorruptionError naming its position."
PBSemanticSession class >> commitReports: aList
  | out position |
  aList isNil ifTrue: [^ #()].
  out := OrderedCollection new.
  position := 0.
  aList do: [:record | | state problem report |
    (PBCatalogItems _is: record kindOf: PBValidationReport) ifFalse: [
      ^ self _corrupt: self commitReportRoot detail: 'element ' , position printString , ' is a '
        , (PBRegistryRoots _pyTypeName: record) , ', not a ' , PBValidationReport typeName].
    state := PBItemMap new.
    PBValidationReport fieldOrder do: [:name | (record hasField: name) ifTrue: [state at: name put: (record at: name)]].
    problem := self reportProblem: state.
    (problem isNil and: [(state at: 'kind') ~= 'commit']) ifTrue: [
      problem := 'kind is ' , (PBCatalogModel repr: (state at: 'kind')) , ', not ''commit'''].
    problem isNil ifFalse: [
      ^ self _corrupt: self commitReportRoot detail: 'element ' , position printString , ': ' , problem].
    report := PBItemMap new.
    PBValidationReport requiredFields do: [:name | report at: name put: (state at: name)].
    report at: 'violators' put: ((state includesKey: 'violators') ifTrue: [(state at: 'violators') asArray] ifFalse: [#()]).
    out addLast: report.
    position := position + 1].
  ^ out asArray.

"The table aValue of the report root aRoot read from a version (nil: absent), checked as a Dictionary
 (atoms.py _report_table_value): what the commit merges its reports onto, under the root."
PBSemanticSession class >> reportTableValue: aValue root: aRoot
  (aValue isNil or: [PBCatalogItems _is: aValue kindOf: PBDictionary]) ifFalse: [
    ^ self _corrupt: aRoot detail: 'its value is a ' , (PBRegistryRoots _pyTypeName: aValue) , ', not a Dictionary'].
  ^ aValue.

PBSemanticSession >> writeReports
  ^ self _reading: [
  self _checkReadable.
  ^ self class reportTable: (snapshot getRootObject: self class writeReportsRoot) root: self class writeReportsRoot
    kind: 'commit'.]

"The reports of aTable, the value of the report root aRoot (nil: none), as rule -> report, each a PBItemMap of its
 required fields and violators (an Array), ext left out (_report_table_value, _report_table). An entry that is not a
 ValidationReport of kind aKind stored under its own rule name, or a malformed one, is PBCorruptionError naming the
 root and the rule."
PBSemanticSession class >> reportTable: aTable root: aRoot kind: aKind
  | out |
  aTable isNil ifTrue: [^ PBItemMap new].
  (PBCatalogItems _is: aTable kindOf: PBDictionary) ifFalse: [
    ^ self _corrupt: aRoot detail: 'its value is a ' , (PBRegistryRoots _pyTypeName: aTable) , ', not a Dictionary'].
  out := PBItemMap new.
  aTable items do: [:assoc |
    | rule record state problem report |
    rule := assoc key.
    record := assoc value.
    (PBCatalogItems _is: record kindOf: PBValidationReport) ifFalse: [
      ^ self _corrupt: aRoot detail: 'entry ' , (PBCatalogModel repr: rule) , ' is a '
        , (PBRegistryRoots _pyTypeName: record) , ', not a ' , PBValidationReport typeName].
    state := PBItemMap new.
    PBValidationReport fieldOrder do: [:name | (record hasField: name) ifTrue: [state at: name put: (record at: name)]].
    problem := self reportProblem: state.
    (problem isNil and: [(state at: 'kind') ~= aKind]) ifTrue: [
      problem := 'kind is ' , (PBCatalogModel repr: (state at: 'kind')) , ', not ' , (PBCatalogModel repr: aKind)].
    (problem isNil and: [(state at: 'rule') ~= rule]) ifTrue: [
      problem := 'it is stored under ' , (PBCatalogModel repr: rule) , ' but reports ' , (PBCatalogModel repr: (state at: 'rule'))].
    problem isNil ifFalse: [^ self _corrupt: aRoot detail: 'entry ' , (PBCatalogModel repr: rule) , ': ' , problem].
    report := PBItemMap new.
    PBValidationReport requiredFields do: [:name | report at: name put: (state at: name)].
    report at: 'violators' put: ((state includesKey: 'violators') ifTrue: [(state at: 'violators') asArray] ifFalse: [#()]).
    out at: rule put: report].
  ^ out.

"What is wrong with aState (a ValidationReport's fields by name), or nil (validation_report_problem)."
PBSemanticSession class >> reportProblem: aState
  | missing count violators ext |
  missing := PBValidationReport requiredFields reject: [:name | aState includesKey: name].
  missing isEmpty ifFalse: [^ 'it lacks the required fields ' , (PBCatalogModel repr: missing asArray)].
  ((PBStatements _isText: (aState at: 'rule')) and: [(aState at: 'rule') notEmpty]) ifFalse: [
    ^ 'rule is ' , (PBCatalogModel repr: (aState at: 'rule')) , ', not a non-empty str'].
  (self reportKinds includes: (aState at: 'kind')) ifFalse: [
    ^ 'kind is ' , (PBCatalogModel repr: (aState at: 'kind')) , ', not one of ' , (PBCatalogModel repr: self reportKinds)].
  count := [:value | value isClassObject not and: [value isInteger and: [(PBStatements _isBool: value) not and: [value >= 0]]]].
  #('version' 'checked' 'conforming' 'exempted') do: [:name |
    (count value: (aState at: name)) ifFalse: [
      ^ name , ' is ' , (PBCatalogModel repr: (aState at: name)) , ', not a non-negative int']].
  (aState at: 'conforming') > (aState at: 'checked') ifTrue: [
    ^ 'conforming (' , (aState at: 'conforming') printString , ') exceeds checked (' , (aState at: 'checked') printString , ')'].
  (aState includesKey: 'violators') ifTrue: [
    violators := aState at: 'violators'.
    (violators isClassObject not and: [(violators isKindOf: PBTuple)
        and: [violators asArray allSatisfy: [:name | (PBStatements _isText: name) and: [name notEmpty]]]]) ifFalse: [
      ^ 'violators is not a tuple of cell names']].
  (aState includesKey: 'ext') ifTrue: [
    ext := aState at: 'ext'.
    ((PBStatements _isMap: ext) and: [(PBItemMap keysOf: ext) allSatisfy: [:key | PBStatements _isText: key]]) ifFalse: [
      ^ 'ext is not a map from str to a value']].
  ^ nil.

PBSemanticSession class >> _corrupt: aRoot detail: aDetail
  ^ PBCorruptionError signal: 'Semantic root ' , (PBCodec _pyRepr: aRoot) , ': ' , aDetail.

"=== rules ==========================================================================================="

PBSemanticSession >> ruleName: aTypeName constraint: aConstraint
  ^ self _reading: [
  ^ self class ruleName: aTypeName constraint: aConstraint.]

PBSemanticSession class >> ruleName: aTypeName constraint: aConstraint
  ^ (aConstraint at: 'inherited_from' ifAbsent: [aTypeName]) , '.' , (aConstraint at: 'name').

"=== the semantic writes (S5-W; plan phase 5, Task 6) ==================================================="

"The transaction a write of this session runs in, after its checks in rc6's order: a session over a snapshot is
 read-only (session.py _transaction, rc6's text naming the Snapshot as Python's repr shows it), then the
 transaction's active check."
PBSemanticSession >> _writingTransaction
  | tr |
  tr := self transaction.
  tr isNil ifTrue: [
    ^ PBUserError signal: 'A semantic session over Snapshot(' , (PBCodec repr: snapshot databaseName) , ', version='
      , snapshot version printString , ') is read-only; write in a transaction (Database.new_transaction)'].
  tr _activeState.
  ^ tr.

"The write gate of anOperation (PBSemanticWriteGate check:, decision P5-46), after rc6's own first checks of a write
 (_writingTransaction: a session over a snapshot is read-only, the transaction is active)."
PBSemanticSession >> _gate: anOperation
  self _writingTransaction.
  ^ PBSemanticWriteGate check: anOperation.

"The write gate of the statement operation anOperation of aKind (nil: unknown)."
PBSemanticSession >> _gateStatement: anOperation kind: aKind
  self _writingTransaction.
  ^ PBSemanticWriteGate check: anOperation kind: aKind.

"The kind of the statement aStatementId names in the version or among the transaction's pending ones (nil when it
 names none): what its accept, replace, retract or withdraw is gated by."
PBSemanticSession >> _kindOfStatement: aStatementId
  | found |
  found := self _statementItems detect: [:item | (item at: 'id' ifAbsent: [nil]) = aStatementId] ifNone: [nil].
  ^ found isNil ifTrue: [nil] ifFalse: [found at: 'kind' ifAbsent: [nil]].

"The gate of a statement operation anOperation on the statement aStatementId: the kind of the statement it names; an
 id that names no statement is refused first by rc6's own texts (_target:wanted:), which write nothing, so no kind
 of it needs to be known."
PBSemanticSession >> _gateStatement: anOperation on: aStatementId wanted: aWanted
  | kind |
  self _writingTransaction.
  kind := self _kindOfStatement: aStatementId.
  kind isNil ifTrue: [^ self _target: aStatementId wanted: aWanted].
  ^ self _gateStatement: anOperation kind: kind.

PBSemanticSession >> _typeOfRecord: aValue
  (aValue isClassObject not and: [aValue isKindOf: PBEntityVersion]) ifTrue: [^ self _typeOfRecord: aValue record].
  (aValue isClassObject not and: [aValue isKindOf: PBAtom]) ifTrue: [^ aValue _pbRecordTypeName].
  ^ nil.

"--- entities (session.py create :666, update :681, reclassify :690, link :700, unlink :706, relate :711,
 unrelate :720, supersede :732, invoke :745, note :399) ---"

"Create an entity of aTypeName (session.py create :666; phase 5, Task 9): aFields (an Array of Associations, or a
 Dictionary) are its fields and its one roles (handles or versions from the session), which are linked; answers the
 new entity's version (PBEntityVersion, plan S5-W), whose entity is the handle of its cell '<type>#<32 hex digits>'.
 Gated first (P5-2), then PBEntityWriter createVersion:given:, which reads the version inside the operation."
PBSemanticSession >> create: aTypeName with: aFields
  PBIntentContext checkNotRunning.
  self _gate: #create.
  ^ (PBEntityWriter on: self) createVersion: aTypeName given: (self class _pairs: aFields).

"Change fields of the entity aHandle (a handle or a version; session.py update :681): its maintained aggregates'
 owners move by deltas. Answers nil."
PBSemanticSession >> update: aHandle with: aChanges
  PBIntentContext checkNotRunning.
  self _gate: #update.
  ^ (PBEntityWriter on: self) update: aHandle changes: (self class _pairs: aChanges).

"Link aTarget to the role aRole of aSource (session.py link :700): both ends and every maintained aggregate along the
 inverses. A one end already linked is refused (unlink it first). Answers nil."
PBSemanticSession >> link: aSource role: aRole to: aTarget
  PBIntentContext checkNotRunning.
  self _gate: #link.
  ^ (PBEntityWriter on: self) link: aSource role: aRole target: aTarget add: true.

"Undo link:role:to: (session.py unlink :706). Answers nil."
PBSemanticSession >> unlink: aSource role: aRole from: aTarget
  PBIntentContext checkNotRunning.
  self _gate: #unlink.
  ^ (PBEntityWriter on: self) link: aSource role: aRole target: aTarget add: false.

"The name -> value Associations of a write's fields: anArray of Associations as given (its order is the order rc6's
 keyword arguments give), or a Dictionary's (PBItemMap keysOf: its order), or a PBItemMap's. A name given twice in
 an Array is PBValidationError (ledger line 108): rc6's keyword arguments cannot repeat a name, so neither value
 would be the one rc6 writes."
PBSemanticSession class >> _pairs: aFields
  | seen |
  aFields isNil ifTrue: [^ #()].
  ((aFields isKindOf: Array) or: [aFields isKindOf: OrderedCollection]) ifTrue: [
    (aFields allSatisfy: [:each | each isKindOf: Association]) ifFalse: [
      ^ PBValidationError signal: 'A write''s fields are Associations name -> value, not ' , aFields printString].
    seen := Set new.
    aFields do: [:each |
      (seen includes: each key) ifTrue: [
        ^ PBValidationError signal: 'A write''s fields name ' , (PBStatements repr: each key) , ' more than once'].
      seen add: each key].
    ^ aFields asArray].
  ((aFields isKindOf: Dictionary) or: [aFields isKindOf: PBItemMap]) ifTrue: [
    ^ ((PBItemMap keysOf: aFields) asArray collect: [:k | k -> (aFields at: k)])].
  ^ PBValidationError signal: 'A write''s fields are an Array of Associations or a Dictionary, not ' , aFields printString.

"Create an atom of the relationship aTypeName with every role and its fields aRolesAndFields (an Array of
 Associations, or a Dictionary), add it to the end at each role's inverse, and answer its version (session.py relate
 :711; phase 5, Task 10): an atom of an identified relationship (D108) lives in a cell of its own, which is the
 version's entity; an atom without identity is held by the ends, its version has no entity. Gated first (P5-2), then
 PBEntityWriter relate:given:."
PBSemanticSession >> relate: aTypeName with: aRolesAndFields
  PBIntentContext checkNotRunning.
  self _gate: #relate.
  ^ (PBEntityWriter on: self) relate: aTypeName given: (self class _pairs: aRolesAndFields).

"Undo relate:with: (session.py unrelate :720): anAtom is the atom's version (a relate or a read gave it; the
 identified atom's handle too) with no roles and fields, or the relationship's type name with every role and, to tell
 atoms apart, some of its fields: exactly one atom must match. An identified atom's cell is removed. Answers nil."
PBSemanticSession >> unrelate: anAtom with: aRolesAndFields
  PBIntentContext checkNotRunning.
  self _gate: #unrelate.
  ^ (PBEntityWriter on: self) unrelate: anAtom given: (self class _pairs: aRolesAndFields).

"A change in the world (session.py supersede :732, D109, D111): the identified atom anAtom (its handle or its
 version), whose relationship has a period, stops holding at anInstant and a successor holds from then on, its fields
 those of the atom updated by aChanges (fields only), linked to it in their lineage. One operation. Answers the
 successor's version."
PBSemanticSession >> supersede: anAtom at: anInstant with: aChanges
  PBIntentContext checkNotRunning.
  self _gate: #supersede.
  ^ (PBEntityWriter on: self) supersede: anAtom at: anInstant changes: (self class _pairs: aChanges).

"A reclassification (session.py reclassify): the entity aHandle takes the type aTypeName."
PBSemanticSession >> reclassify: aHandle as: aTypeName
  PBIntentContext checkNotRunning.
  self _gate: #reclassify.
  ^ (PBEntityWriter on: self) reclassify: aHandle as: aTypeName.

"--- types as values (decision D110 approach B, P5-24; entitytype.st) ---"

"The PBEntityType of the current type aTypeName of the session's composed catalog, code or data (rc6 Schema.entity's
 texts for a name that is no type, or a retired one)."
PBSemanticSession >> typeNamed: aTypeName
  ^ self _reading: [
  | model found |
  model := self _verified.
  found := (aTypeName isString and: [aTypeName isSymbol not])
    ifTrue: [(model at: 'entities') at: aTypeName ifAbsent: [nil]] ifFalse: [nil].
  found isNil ifTrue: [
    ^ PBValidationError signal: 'The semantic catalog describes no type ' , (PBStatements repr: aTypeName)].
  (PBMigrations isRetired: found) ifTrue: [
    ^ PBValidationError signal: 'The semantic catalog describes no current type ' , (PBStatements repr: aTypeName)
      , ': it is retired'].
  ^ PBEntityType named: aTypeName model: model session: self.]

"The PBEntityType of the type of aVersionOrHandle's record: a version read from the session (its record's type), or
 a handle (the record its cell holds in the version the session reads, read as get reads it). The rc6 counterpart
 is type(record).__type_name__ (decision P5-24: no unary #type on a version, which answers field names)."
PBSemanticSession >> typeOf: aVersionOrHandle
  ^ self _reading: [
  | typeName |
  typeName := (aVersionOrHandle isClassObject not and: [aVersionOrHandle isKindOf: PBMutableObject])
    ifTrue: [self _typeOfRecord: ((PBEntityReader on: self) versionAt: aVersionOrHandle name)]
    ifFalse: [self _typeOfRecord: aVersionOrHandle].
  typeName isNil ifTrue: [
    ^ PBValidationError signal: 'typeOf: takes an entity version read from the session, or a handle, not '
      , (PBRegistryRoots _pyTypeName: aVersionOrHandle)].
  ^ self typeNamed: typeName.]

"Set the note aName of the entity aHandle (a handle, or a version of an entity from the session) to aValue, a
 canonical value; nil removes it (session.py note :399; spec section 10.2, D82; phase 5, Task 13). A note lives in the
 root __semanticNotes, never in the entity's record: reading the record's field still answers nil. A name the type
 declares is refused (write the field), and so is a name a related type takes or a migration made perennial, a name
 that is not an identifier or starts with '_', and a link to an entity at any depth (PBEntityWriter
 checkNoteName:type:model:, checkedNoteValue:). The unit of the write is the entity's key in __semanticNotes; the
 catalog roots are preconditions of it too. Answers nil."
PBSemanticSession >> note: aHandle named: aName value: aValue
  PBIntentContext checkNotRunning.
  self _gate: #note.
  ^ (PBEntityWriter on: self) note: aHandle name: aName value: aValue.

"Invoke the intent anIntentName on the entity aTarget (a handle or a version from the session) with the arguments of
 aPBCall (session.py invoke :745; intents.st): its requires is checked on the target, its implementation runs with a
 PBIntentContext, and a result that is a new record of the receiver's type updates the target, whose current version
 is answered. Called while an intent runs on this thread, it runs as one operation nested in the running intent's."
PBSemanticSession >> invoke: anIntentName on: aTarget with: aPBCall
  PBIntentContext running isNil ifTrue: [self _writingTransaction].
  self _gate: #invoke.
  ^ (PBEntityWriter on: self) invoke: anIntentName on: aTarget call: aPBCall.

"--- statements (session.py propose :1058, accept :1087, replace :1121, retract :1145, withdraw :1202) ---"

PBSemanticSession >> propose: aKind about: aSubject value: aValue
  ^ self propose: aKind about: aSubject value: aValue qualifiers: nil evidence: nil reason: nil.

"Write a statement proposed about aSubject (an element path: Type, Type.name, Type.attr=value for a value_meaning)
 of aKind stating aValue (a canonical value of the kind's shape), scoped by aQualifiers (a map, or nil), supported by
 anEvidence (a sequence of references, or nil), with an optional reason; answer its id (session.py propose :1058). A
 proposal changes nothing anyone reads: the acceptance policy never sees it, and its commit writes only
 __semanticStatements. Gated by its kind first (P5-2), then rc6's checks (PBStatements checkWrite:model:)."
PBSemanticSession >> propose: aKind about: aSubject value: aValue qualifiers: aQualifiersOrAssociations evidence: anEvidence reason: aReason
  | item aQualifiers |
  PBIntentContext checkNotRunning.
  "Qualifiers spelled as an Array of Associations (S5-W) are the map they spell."
  aQualifiers := (PBStatements _isAssociations: aQualifiersOrAssociations)
    ifTrue: [PBStatements _frozenMaps: aQualifiersOrAssociations] ifFalse: [aQualifiersOrAssociations].
  "A kind rc6 does not know writes nothing: rc6's own check refuses it (unknown kind), after the value is made
   canonical, as rc6 orders them; a known kind is gated first."
  ((PBStatements _isText: aKind) and: [PBStatements statementKinds includes: aKind])
    ifTrue: [self _gateStatement: #propose kind: aKind]
    ifFalse: [self _writingTransaction].
  (anEvidence notNil and: [(PBStatements _isSequence: anEvidence) not]) ifTrue: [
    ^ PBValidationError signal: 'evidence is a sequence of references, each a str'].
  item := PBItemMap new.
  "The agent interface's spelling of proposeType: (D110): a data_type states {supertypes, elements, entity}."
  item at: 'id' put: PBStatements newStatementId; at: 'kind' put: aKind; at: 'subject' put: aSubject;
    at: 'value' put: (aKind = 'data_type'
      ifTrue: [PBStatements dataTypeValue: aSubject value: aValue]
      ifFalse: [PBStatements canonical: aValue]);
    at: 'status' put: 'proposed'.
  (PBStatements _isFalsy: aQualifiers) ifFalse: [| qualifiers |
    (PBStatements _isMap: aQualifiers) ifFalse: [
      ^ PBValidationError signal: 'qualifiers is a map, not a ' , (PBCatalogModel pyTypeName: aQualifiers)].
    qualifiers := PBItemMap new.
    (PBItemMap keysOf: aQualifiers) do: [:k | qualifiers at: k put: (PBStatements canonical: (aQualifiers at: k))].
    item at: 'qualifiers' put: qualifiers].
  (anEvidence notNil and: [anEvidence asArray notEmpty]) ifTrue: [item at: 'evidence' put: anEvidence asArray].
  aReason isNil ifFalse: [item at: 'reason' put: aReason].
  ^ self _writeStatement: item changes: false.

PBSemanticSession >> accept: aStatementId
  ^ self accept: aStatementId reason: nil.

"Accept the open proposal aStatementId: write a statement accepted with its content that supersedes it, and answer
 its id (session.py accept :1087). It changes the in-force set, so the space's acceptance policy is evaluated now
 (PBObjectSpace >> acceptPolicy)."
PBSemanticSession >> accept: aStatementId reason: aReason
  | target item |
  PBIntentContext checkNotRunning.
  self _gateStatement: #accept on: aStatementId wanted: 'proposed'.
  target := self _target: aStatementId wanted: 'proposed'.
  item := PBItemMap new.
  #('kind' 'subject' 'value' 'qualifiers' 'evidence') do: [:k | (target includesKey: k) ifTrue: [item at: k put: (target at: k)]].
  "The acceptance of a data statement enforces the value types of the stored fields it states (mark_data_extension)."
  (PBStatements dataKinds includes: (item at: 'kind')) ifTrue: [
    item at: 'value' put: (PBStatements markDataExtension: (PBStatements _plainItem: (item at: 'value') field: nil))].
  item at: 'id' put: PBStatements newStatementId; at: 'status' put: 'accepted'; at: 'supersedes' put: aStatementId.
  aReason isNil ifFalse: [item at: 'reason' put: aReason].
  ^ self _writeStatement: item changes: true.

"Replace the statement in force aStatementId with one accepted stating aValue that supersedes it, for aReason
 (required); answer its id (session.py replace :1121). The acceptance policy is evaluated as for accept:."
PBSemanticSession >> replace: aStatementId with: aValue reason: aReason
  | reason target item value |
  PBIntentContext checkNotRunning.
  self _writingTransaction.
  reason := self _reason: aReason what: 'A replacement'.
  self _gateStatement: #replace on: aStatementId wanted: 'in force'.
  target := self _target: aStatementId wanted: 'in force'.
  (target at: 'kind') = 'data_extension' ifTrue: [
    ^ PBValidationError signal: 'The data extension ' , (PBStatements repr: aStatementId) , ' is never replaced: what it '
      , 'declared stays declared; extend the type again, or declare a migration'].
  (target at: 'kind') = 'data_type' ifTrue: [
    ^ PBValidationError signal: 'The data type ' , (PBStatements repr: aStatementId) , ' is never replaced: the type '
      , 'and the names it declared stay declared; extend the type (extend), or declare a migration'].
  item := PBItemMap new.
  #('kind' 'subject' 'qualifiers') do: [:k | (target includesKey: k) ifTrue: [item at: k put: (target at: k)]].
  value := (target at: 'kind') = 'migration'
    ifTrue: [self class _stateChange: target value: aValue]
    ifFalse: [PBStatements canonical: aValue].
  ((target at: 'kind') = 'migration' and: [(value at: 'state') = 'complete']) ifTrue: [
    PBMigrations checkNothingLeft: self item: target].
  item at: 'id' put: PBStatements newStatementId; at: 'value' put: value;
    at: 'status' put: 'accepted'; at: 'supersedes' put: aStatementId; at: 'reason' put: reason.
  ^ self _writeStatement: item changes: true.

"_state_change (session.py :1217): the value of a replacement of the migration aTarget: aValue must be the migration
 with a later state and every other field unchanged (PBValidationError otherwise); a copy of the old value with the
 new state."
PBSemanticSession class >> _stateChange: aTarget value: aValue
  | old states value same out |
  old := aTarget at: 'value'.
  states := PBCatalogModel migrationStates.
  value := (PBStatements _isAssociations: aValue) ifTrue: [PBStatements plainItem: aValue] ifFalse: [aValue].
  ((PBStatements _isMap: value) and: [states includes: (value at: 'state' ifAbsent: [nil])]) ifFalse: [
    ^ PBValidationError signal: 'A migration is replaced by itself in a later state, one of ' , (PBStatements repr: states)
      , ', not ' , (PBStatements repr: aValue)].
  same := [:map | | copy |
    copy := PBItemMap new.
    (PBStatements _keysOf: map) do: [:k | k = 'state' ifFalse: [copy at: k put: (map at: k)]].
    copy].
  (PBStatements _pyEqual: (same value: value) to: (same value: old)) ifFalse: [
    ^ PBValidationError signal: 'A replacement of a migration changes its state only; its operation, ''from'', ''to'' and '
      , 'conversion stay as declared (declare another migration instead)'].
  (states indexOf: (value at: 'state')) <= (states indexOf: (old at: 'state')) ifTrue: [
    ^ PBValidationError signal: 'A migration''s state only advances (' , (' -> ' join: states) , '); it is '
      , (PBStatements repr: (old at: 'state')) , ', so it cannot become ' , (PBStatements repr: (value at: 'state'))].
  out := PBStatements plain: old.
  out at: 'state' put: (value at: 'state').
  ^ out.

"Retract the statement in force aStatementId: write a statement retracted that supersedes it, for aReason (required);
 answer its id (session.py retract :1145). A defined concept is retracted only once nothing in force describes it and
 no rule reads it (_checkUndescribed:)."
PBSemanticSession >> retract: aStatementId reason: aReason
  | reason target item |
  PBIntentContext checkNotRunning.
  self _writingTransaction.
  reason := self _reason: aReason what: 'A retraction'.
  self _gateStatement: #retract on: aStatementId wanted: 'in force'.
  target := self _target: aStatementId wanted: 'in force'.
  (target at: 'kind') = 'migration' ifTrue: [
    ^ PBValidationError signal: 'The migration ' , (PBStatements repr: aStatementId) , ' is never retracted: the names it '
      , 'made perennial stay so, and records already written in its new shape stay so; declare another migration instead'].
  (target at: 'kind') = 'data_extension' ifTrue: [
    ^ PBValidationError signal: 'The data extension ' , (PBStatements repr: aStatementId) , ' is never retracted: the names '
      , 'it declared are perennial; retire an element with a migration'].
  (target at: 'kind') = 'data_type' ifTrue: [
    ^ PBValidationError signal: 'The data type ' , (PBStatements repr: aStatementId) , ' is never retracted: its name '
      , 'and the names it declared are perennial; retire the type with a migration (declare_migration("retire", '
      , (PBStatements repr: (target at: 'subject')) , '))'].
  item := PBItemMap new.
  #('kind' 'subject' 'qualifiers') do: [:k | (target includesKey: k) ifTrue: [item at: k put: (target at: k)]].
  item at: 'id' put: PBStatements newStatementId; at: 'status' put: 'retracted'; at: 'supersedes' put: aStatementId;
    at: 'reason' put: reason.
  (target at: 'kind') = 'defined_concept' ifTrue: [self _checkUndescribed: item].
  ^ self _writeStatement: item changes: true.

"Close the open proposal aStatementId without accepting it: write a statement superseded that supersedes it, for
 aReason (required); answer its id (session.py withdraw :1202). The policy is not evaluated; the commit writes only
 __semanticStatements."
PBSemanticSession >> withdraw: aStatementId reason: aReason
  | reason target item |
  PBIntentContext checkNotRunning.
  self _writingTransaction.
  reason := self _reason: aReason what: 'A withdrawal'.
  self _gateStatement: #withdraw on: aStatementId wanted: 'proposed'.
  target := self _target: aStatementId wanted: 'proposed'.
  item := PBItemMap new.
  #('kind' 'subject' 'qualifiers') do: [:k | (target includesKey: k) ifTrue: [item at: k put: (target at: k)]].
  item at: 'id' put: PBStatements newStatementId; at: 'status' put: 'superseded'; at: 'supersedes' put: aStatementId;
    at: 'reason' put: reason.
  ^ self _writeStatement: item changes: false.

"session.py _reason: aReason, a non-empty String, or PBValidationError '<aWhat> states its reason, a non-empty str'."
PBSemanticSession >> _reason: aReason what: aWhat
  ((PBStatements _isText: aReason) and: [aReason notEmpty]) ifFalse: [
    ^ PBValidationError signal: aWhat , ' states its reason, a non-empty str'].
  ^ aReason.

"The statement aStatementId (stored or pending), which must be an open proposal (aWanted 'proposed') or in force
 ('in force'); PBValidationError with rc6's texts otherwise (session.py _target :1014)."
PBSemanticSession >> _target: aStatementId wanted: aWanted
  | everything found |
  (PBStatements isStatementId: aStatementId) ifFalse: [
    ^ PBValidationError signal: (PBStatements repr: aStatementId)
      , ' is not a statement id (''stmt#'' and 32 hexadecimal digits)'].
  everything := self _statementItems.
  found := everything detect: [:item | (item at: 'id') = aStatementId] ifNone: [nil].
  found isNil ifTrue: [^ PBValidationError signal: 'There is no statement ' , (PBStatements repr: aStatementId)].
  (aWanted = 'proposed' and: [(found at: 'status') ~= 'proposed'
      or: [everything anySatisfy: [:item | (item at: 'supersedes' ifAbsent: [nil]) = aStatementId]]]) ifTrue: [
    ^ PBValidationError signal: 'The statement ' , (PBStatements repr: aStatementId) , ' is not an open proposal (it is '
      , ((found at: 'status') = 'proposed' ifTrue: ['closed'] ifFalse: [found at: 'status'])
      , '); only a statement still proposed is accepted or withdrawn'].
  (aWanted = 'in force' and: [((PBStatements inForce: everything) anySatisfy: [:item | (item at: 'id') = aStatementId]) not])
    ifTrue: [
      ^ PBValidationError signal: 'The statement ' , (PBStatements repr: aStatementId)
        , ' is not in force; only an accepted statement that nothing supersedes is replaced or retracted'].
  ^ found.

"Check anItem against the catalog the transaction sees, evaluate the acceptance policy when it changes the in-force
 set (outside every lock: before the transaction is claimed), and add it to the transaction; answer its id
 (session.py _write_statement :1035). What the change makes stricter over stored data is audited once, by the commit
 (PBSemanticCommit auditTransaction:)."
PBSemanticSession >> _writeStatement: anItem changes: isChanging
  | tr |
  tr := self _writingTransaction.
  "A data statement is checked with the statements the writer sees (stored and its own), and against the module
   classes of the space's directory (decision P5-17)."
  (PBStatements dataKinds includes: (anItem at: 'kind' ifAbsent: [nil]))
    ifTrue: [PBStatements checkWrite: anItem model: self _verified
      statements: self _storedStatementItems , self _ownStatementItems directory: tr database space moduleDirectory]
    ifFalse: [PBStatements checkWrite: anItem model: self _verified].
  ((anItem at: 'kind') = 'verified_query' and: [#('proposed' 'accepted') includes: (anItem at: 'status')]) ifTrue: [
    self _checkVerifiedReads: (anItem at: 'value')].
  isChanging ifTrue: [
    PBStatements runAcceptPolicy: tr database space acceptPolicy statement: anItem attribution: tr attribution].
  ^ tr _addStatement: anItem changes: isChanging.

"check_verified_reads (statements.py:489): refuse a verified query's value whose tree every query over this
 session's catalog refuses before reading (PBSemanticDiagnosis refuseBeforeReading:session:: an operator over kinds it
 cannot take, a filter that can never hold over enforced values), with the query's own message; a parameter is a nil
 placeholder, judged when it is bound, at the run."
PBSemanticSession >> _checkVerifiedReads: aValue
  [(Smalltalk at: #PBSemanticDiagnosis) refuseBeforeReading:
      ((Smalltalk at: #PBAgentRead) withoutParameters: (PBStatements plain: (aValue at: 'tree'))) session: self]
    on: PBValidationError do: [:e |
      ^ PBStatements _invalid: 'the tree of a ''verified_query'' statement is refused as every query over the catalog '
        , 'refuses it: ' , e messageText].
  ^ self.

"Refuse the retraction aRetraction of a defined concept when it removes the element (no defined concept of its
 subject stays in force) while a statement in force describes that element (its subject is the element, or a value
 of it), or while a rule of the type or a subtype reads it, directly or through a computed attribute (session.py
 _check_undescribed :1166)."
PBSemanticSession >> _checkUndescribed: aRetraction
  | stored own path after describing model dot typeName name readers owners pending |
  stored := self _storedStatementItems.
  own := self _ownStatementItems.
  path := aRetraction at: 'subject'.
  pending := PBItemMap new.
  (PBItemMap keysOf: aRetraction) do: [:k | pending at: k put: (aRetraction at: k)].
  pending at: 'transaction' put: nil; at: 'sequence' put: own size.
  after := PBStatements inForce: stored , own , { pending }.
  (after anySatisfy: [:item | (item at: 'kind') = 'defined_concept' and: [(item at: 'subject') = path]]) ifTrue: [^ self].
  describing := (after select: [:item | (item at: 'subject') = path or: [(item at: 'subject') beginsWith: path , '=']])
    collect: [:item | item at: 'id'].
  describing isEmpty ifFalse: [
    ^ PBValidationError signal: 'The defined concept ' , (PBStatements repr: path)
      , ' is retracted only with the statements in force that describe it: ' , (', ' join: describing asArray)
      , '; retract them first, in this transaction or before'].
  model := self _verified.
  dot := PBStatements _lastDot: path.
  typeName := path copyFrom: 1 to: dot - 1.
  name := path copyFrom: dot + 1 to: path size.
  owners := Set new.
  owners addAll: (PBComposition subtypesOf: typeName in: model); add: typeName.
  readers := OrderedCollection new.
  (_PBNames sorted: owners asArray) do: [:owner |
    (((model at: 'entities') at: owner) at: 'constraints' ifAbsent: [#()]) do: [:constraint |
      ((constraint includesKey: 'inherited_from') not
          and: [(PBMigrations readShape: ((model at: 'entities') at: owner)
            tree: ((constraint at: 'expression') at: 'ast')) includesKey: name]) ifTrue: [
        readers add: (PBMigrations ruleName: owner constraint: constraint)]]].
  readers isEmpty ifFalse: [
    ^ PBValidationError signal: 'The defined concept ' , (PBStatements repr: path) , ' is read by the rule'
      , (readers size > 1 ifTrue: ['s'] ifFalse: ['']) , ' ' , (', ' join: readers asArray)
      , ': a rule never reads a name that does not exist, so change or retract the rule first'].
  ^ self.

"--- the model's own statements (session.py extend :340, declare_type :357, declare_migration :324, promote
 :1106, audit :616): each is its operation's key, then the statement it proposes ---"

PBSemanticSession >> proposeExtensionOf: aTypeName elements: anElements entity: anEntityOrNil
  ^ self proposeExtensionOf: aTypeName elements: anElements entity: anEntityOrNil module: nil.

"Propose a data extension of aTypeName (session.py extend :340; decision D76; phase 5, Task 15): a statement of the
 kind data_extension whose value is the Extension item of the data module data:<aModule> ('data' when nil) declaring
 anElements (fields and computed attributes, roles, operational rules; an expression may be given as text) and the
 free entity-level fields anEntity; answer its id. accept: makes it compose after the code modules and before every
 other statement. Refused: behaviour, a structural field changed without a migration, a name a migration made
 perennial. Never retracted nor replaced."
PBSemanticSession >> proposeExtensionOf: aTypeName elements: anElements entity: anEntityOrNil module: aModuleOrNil
  | value item |
  PBIntentContext checkNotRunning.
  self _gate: #proposeExtension.
  self _gateStatement: #propose kind: 'data_extension'.
  self _writingTransaction.
  value := PBStatements extensionItem: aTypeName elements: anElements entity: anEntityOrNil module: aModuleOrNil.
  item := PBItemMap new.
  item at: 'id' put: PBStatements newStatementId; at: 'kind' put: 'data_extension'; at: 'subject' put: aTypeName;
    at: 'value' put: value; at: 'status' put: 'proposed'.
  ^ self _writeStatement: item changes: false.

PBSemanticSession >> proposeType: aTypeName supertypes: aSupertypes elements: anElements entity: anEntityOrNil
  ^ self proposeType: aTypeName supertypes: aSupertypes elements: anElements entity: anEntityOrNil module: nil.

"Propose the new entity type aTypeName as data (session.py declare_type :357; decision D110, P5-14): a statement of
 the kind data_type about aTypeName whose value is the Extension item of the data module data:<aModule> ('data' when
 nil) declaring the type with aSupertypes (entity types of the model, code or data), anElements (S1-D descriptors,
 intents and invariants, or items of the neutral model; an expression may be given as text) and the descriptive
 entity-level fields anEntity (meaning, label, help, synonyms: a map or an Array of Associations); answer its id.
 accept: makes it compose in layer 2; its records are then created, read, queried, noted and reclassified through the
 session as a code type's (no class is built: decision P5-15). Refused: a name that is taken, perennial, or a type a
 module class of the space's directory declares (P5-17); a supertype unknown, retired or a relationship; behaviour
 (an intent), a maintained aggregate, a default. Never retracted nor replaced."
PBSemanticSession >> proposeType: aTypeName supertypes: aSupertypes elements: anElements entity: anEntityOrNil module: aModuleOrNil
  | value item |
  PBIntentContext checkNotRunning.
  self _gate: #proposeType.
  self _gateStatement: #propose kind: 'data_type'.
  value := PBStatements dataTypeItem: aTypeName supertypes: aSupertypes elements: anElements entity: anEntityOrNil
    module: aModuleOrNil.
  item := PBItemMap new.
  item at: 'id' put: PBStatements newStatementId; at: 'kind' put: 'data_type'; at: 'subject' put: aTypeName;
    at: 'value' put: value; at: 'status' put: 'proposed'.
  ^ self _writeStatement: item changes: false.

PBSemanticSession >> proposeMigration: anOperation about: aSubject to: aToOrNil conversion: aConversionOrNil reason: aReason
  | value |
  PBIntentContext checkNotRunning.
  self _gate: #proposeMigration.
  self _gateStatement: #propose kind: 'migration'.
  value := PBMigrations declared: self _verified op: anOperation subject: aSubject to: (self class _plainChange: aToOrNil)
    conversion: (self class _plainChange: aConversionOrNil).
  ^ self _proposeMigration: aSubject value: value reason: aReason.

"A change or a conversion map spelled as an Array of Associations (S5-W), a Dictionary or a PBItemMap, as an item (a
 PBItemMap); any other value as it is (a conversion's text or tree, for declared:... to check)."
PBSemanticSession class >> _plainChange: aValue
  aValue isNil ifTrue: [^ nil].
  ((PBStatements _isAssociations: aValue) or: [PBStatements _isMap: aValue]) ifTrue: [^ PBStatements plainItem: aValue].
  ^ aValue.

"Write the migration statement proposed about aSubject whose value is aValue (a declared Migration item); answer its
 id (session.py _propose_migration :373)."
PBSemanticSession >> _proposeMigration: aSubject value: aValue reason: aReason
  | item |
  item := PBItemMap new.
  item at: 'id' put: PBStatements newStatementId; at: 'kind' put: 'migration'; at: 'subject' put: aSubject;
    at: 'value' put: aValue; at: 'status' put: 'proposed'.
  aReason isNil ifFalse: [item at: 'reason' put: aReason].
  ^ self _writeStatement: item changes: false.

PBSemanticSession >> promote: aRule reason: aReason
  ^ self promote: aRule reason: aReason to: nil.

"Promote aRule to structural in this transaction (session.py promote :1106, migrations.py promote :2072): a tighten
 migration proposed and accepted here, audited at commit (PBMigrations auditTransaction:)."
PBSemanticSession >> promote: aRule reason: aReason to: aToOrNil
  PBIntentContext checkNotRunning.
  self _gate: #promote.
  ^ PBMigrations promote: self subject: aRule reason: aReason to: (self class _plainChange: aToOrNil).

"Audit the operational rule aRule ('Type.constraint', '<relationship>.key' or '<type>.<field>.required') over every
 stored entity of its type family in the session's transaction, and answer its report (session.py audit :616,
 rules.py audit :459; phase 5, Task 12): the commit stores it under aRule in __semanticReports. Gated first (P5-2);
 a session over a snapshot is read-only (PBUserError). See PBRules audit:in:."
PBSemanticSession >> audit: aRule
  self _gate: #audit.
  ^ (Smalltalk at: #PBRules) audit: aRule in: self.

"=== helpers ========================================================================================="

PBSemanticSession >> _truthy: aValue
  ^ (PBCatalogModel _isFalsy: aValue) not.

"=== the version a transaction's session reads (phase 5, Task 6) ======================================"

"The version view of a session over a PBTransaction: the snapshot protocol the session and its readers send
 (PBEntityReader, PBSemanticStore, PBStatements, PBMigrations, PBModelView), answered through the transaction. A
 root whose name starts with '__' (reserved for the format: the semantic catalog, statements, reports, notes,
 the module list) is read from the version the transaction started from, outside its read set (R37,
 PBTransaction >> _reservedRoot:); any other root and every cell is read through the transaction, which records
 it (R22.semantic). Every read checks that the transaction is active."
Object subclass: #_PBTransactionVersion instanceVariableNames: 'transaction'.

_PBTransactionVersion class >> on: aTransaction
  ^ self basicNew _setTransaction: aTransaction.

_PBTransactionVersion >> _setTransaction: aTransaction
  "Runs once, on a fresh instance."
  transaction isNil ifFalse: [^ PBUserError signal: '_PBTransactionVersion is initialised once'].
  transaction := aTransaction.
  ^ self.

_PBTransactionVersion >> transaction
  ^ transaction.

_PBTransactionVersion >> _transactionOrNil
  ^ transaction.

_PBTransactionVersion >> getRootObject: aName
  _PBNameCheck check: aName what: 'root'.
  (aName beginsWith: '__') ifTrue: [^ transaction _reservedRoot: aName].
  ^ transaction getRootObject: aName.

_PBTransactionVersion >> getMutable: aName
  ^ transaction getMutable: aName.

_PBTransactionVersion >> rootNames
  ^ transaction rootNames.

_PBTransactionVersion >> mutableNames
  ^ transaction mutableNames.

_PBTransactionVersion >> database
  ^ transaction database.

_PBTransactionVersion >> databaseName
  ^ transaction database name.

_PBTransactionVersion >> _root
  transaction _activeState.
  ^ transaction _root.

_PBTransactionVersion >> version
  ^ self _root version.

_PBTransactionVersion >> committedAt
  ^ self _root committedAt.

_PBTransactionVersion >> ref
  transaction _activeState.
  ^ transaction snapshotRef.

_PBTransactionVersion >> registry
  ^ transaction registry.

_PBTransactionVersion >> _registryKey
  ^ transaction _registryKey.

_PBTransactionVersion >> view: aRecord
  ^ transaction view: aRecord.

_PBTransactionVersion >> _readerRegistry
  ^ transaction _readerRegistry.

_PBTransactionVersion >> printOn: aStream
  aStream nextPutAll: '_PBTransactionVersion('; print: transaction; nextPut: $).
