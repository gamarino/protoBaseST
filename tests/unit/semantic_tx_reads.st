"EXPECT: ok 39"
"A semantic session over a transaction (phase 5, Task 6; plan S5-W 'semantic(tr)'; proto_db v2.0.0rc6
 semantic/session.py semantic :112, _read :187, _notes_of :390, version :653; transactions.py _notes_unit :4008,
 _semantic_notes :4020, semantic_field_version :3596, set_semantic_field_version :3607, new_transaction :2816,
 run :2936, _checked_attribution :598, the attributed DatabaseRoot :4683). The units rc6 records for the semantic
 reads (test_read_paths.py's semantic rows): what a query reads through a transaction is recorded as the
 transaction reads it, a cell per entity it reaches and the root a bare root query reads; describe, the catalog,
 list_entities, version, the statements and the reports read the version the transaction started from outside its
 read set (rc6 R37: the semantic catalog is a reserved root); the notes of an entity record its key in
 __semanticNotes. A session over an ended transaction refuses. Attribution: a transaction begun with one writes it in
 the DatabaseRoot its commit builds, and rc6 reads it back (HistoryEntry.attribution); the attributed space is
 checked by st_semantic_to_py.sh --written (rc6's verifier and identical dumps, rc6's sweeps answered alike by
 protoBaseST, rc6's recomposition of the catalog).

 Two spaces proto_db v2.0.0rc6 wrote (../interop/_rc6_gate_space.sh write: database erp, erp_model installed, a
 user, a person and two opportunities of that user created through rc6's semantic session, the first
 opportunity's note 'priority', the root 'deals' holding its handle): 'reads' for the read units and their
 conflicts, the concurrent changes committed by rc6 itself over the open space (_rc6_gate_space.sh update), and
 'attributed' for the attributed commits and the crossed checks. rc6's tests build their data and make their
 concurrent changes through semantic creates and updates (Tasks 9 and 10 here); the reads and the units they
 check are the same over the data rc6 wrote. Without the rc6 interop venv the file ends with a SKIP line. Each
 check labelled 'rc6 <function>' is the assertion of that rc6 test function; R22.semantic
 (tests/conformance/precondition_rules.tsv) is the semantic read path of rule R22."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/erp_model'.
Import from: '_entitycases'.

Object subclass: #SeamCompetitor.
"The value of aBlock on the actor's own thread, or { the refusal's class name. its text }."
SeamCompetitor >> answer: aBlock
  ^ [aBlock value] on: Error do: [:e | e return: { e class name. e messageText }].

"A transaction that runs a block once, on the binding thread, in the window between the claim a field-version
 binding holds and its compare-and-set (PBTransaction >> _betweenClaimAndBinding; Task 11 fix round 1)."
PBTransaction subclass: #BindingSeamTransaction instanceVariableNames: 'hook'.
BindingSeamTransaction >> hook: aBlock
  hook := Atom on: aBlock.
BindingSeamTransaction >> _betweenClaimAndBinding
  | block |
  hook isNil ifFalse: [block := hook value. hook swap: [:old | nil]. block isNil ifFalse: [block value]].
  ^ super _betweenClaimAndBinding.

| c json refusal scratch tree made written deal ann pat space db tr s snap sn units report conflictUnit b a first
  second cas seam recorded go inside other row read readBack history attribution tutorial crossed ran support bump viaAnn names |
c := Check new.
json := (Import from: 'json') JSON.
"The class and text of what aBlock signals, or 'no error'."
refusal := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }]].
"The units tr recorded, in recording order."
units := [:aTr | aTr _readLog preconditions collect: [:p | p key]].
report := [:aTr | aTr setRootObject: 'report' value: 1].
"The unit of the conflict of aTr's commit after a write of another root, or nil (rc6 conflict_unit, commits)."
conflictUnit := [:aTr | report value: aTr. [aTr commit. nil] on: PBConflictError do: [:err | err return: err unit]].
"The work directory: a new mktemp -d under $WORK/scratch when WORK is set (the phase workspace), else under
 tests/interop/out (ignored by git); it is kept."
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/semantic-tx-reads.XXXXXX' }) output trimSeparators.

"=== the semantic field version (rc6 test_transactions_snapshot_mutable.py; no rc6 space needed) ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/plain').
[db := space newDatabase: 'db'.
 tr := db newTransaction.
 first := Object new.
 second := Object new.
 cas := { tr semanticFieldVersion: 'x'.
   (tr setSemanticFieldVersion: 'x' expected: nil record: first) == first.
   (tr setSemanticFieldVersion: 'x' expected: nil record: second) == first.
   (tr setSemanticFieldVersion: 'x' expected: first record: second) == second.
   (tr semanticFieldVersion: 'x') == second }.
 c that: 'rc6 test_semantic_field_version_compare_and_set' is: cas equals: { nil. true. true. true. true }.
 tr abort.
 "P5-32, Task 11 fix round 1: the claim check and the compare-and-set of a binding are one step. In the window
  between them (the seam), another thread starts an operation that remembers 'x' unbound in its undo, waits there
  and then fails. Were the window open, the operation would start, the binding would land, and the operation's undo
  would erase it; the claim refuses the operation at its start instead (rc6 holds its lock for the check and the
  set, transactions.py:3607-3625). No timing: the window is a hook, each step waits for the one before it."
 seam := BindingSeamTransaction _on: db.
 recorded := Future new. go := Future new.
 seam hook: [
   other := SeamCompetitor new asActor answer: [| entered answer |
     entered := false.
     answer := [seam _semanticOperation: [
         seam setSemanticFieldVersion: 'x' expected: second record: second.
         entered := true. recorded resolve: #entered.
         go waitWithin: 60000.
         Error signal: 'the operation fails after the binding landed']]
       on: Error do: [:e | e return: { e class name. e messageText }].
     entered ifFalse: [recorded resolve: #refused].
     answer].
   "The operation either remembered 'x' and waits (the window open), or was refused at its start."
   inside := recorded waitWithin: 60000].
 cas := seam setSemanticFieldVersion: 'x' expected: nil record: first.
 go resolve: true.
 c that: 'a field-version binding holds the transaction from its check to its compare-and-set: another thread''s operation started in that window is refused (P5-32)'
   is: { (other waitWithin: 60000) first. ((other waitWithin: 60000) last includesSubstring: 'P5-32'). inside }
   equals: { #PBUserError. true. #refused }.
 c that: '... and the binding stays: no operation''s undo erased it'
   is: { cas == first. (seam semanticFieldVersion: 'x') == first } equals: #(true true).
 seam abort.
 c that: 'semantic_field_version on an ended transaction is PBUserError (rc6 _check_active)'
   is: (refusal value: [tr semanticFieldVersion: 'x']) first equals: #PBUserError.
 c that: 'set_semantic_field_version on an ended transaction is PBUserError'
   is: (refusal value: [tr setSemanticFieldVersion: 'x' expected: nil record: first]) first equals: #PBUserError.
 "rc6 test_catalog_atoms.py::test_applications_cannot_write_semantic_roots (pre-flight F27): every '__' root is
  reserved, the semantic catalog and the intent log among them."
 tr := db newTransaction.
 c that: 'rc6 test_applications_cannot_write_semantic_roots'
   is: (#('__semanticCatalog' '__intentLog') collect: [:name |
     { (refusal value: [tr setRootObject: name value: 1]) first.
       ((refusal value: [tr setRootObject: name value: 1]) last includesSubstring: 'reserved').
       (refusal value: [tr removeRootObject: name]) first.
       ((refusal value: [tr removeRootObject: name]) last includesSubstring: 'reserved') }])
   equals: #(#(#PBValidationError true #PBValidationError true) #(#PBValidationError true #PBValidationError true)).
 tr abort.
 "A session over a transaction is made, never refused (it was the P4-19 gate's until phase 5, Task 6)."
 tr := db newTransaction.
 c that: 'a session over a transaction is made: PBSemanticSession on:, semanticSession, model'
   is: { (PBSemanticSession on: tr) class name. tr semanticSession class name. tr model class name.
     tr semanticSession transaction == tr }
   equals: #(#PBSemanticSession #PBSemanticSession #PBModelView true).
 c that: 'a database with no catalog refuses the session''s first read, as a snapshot''s does'
   is: (refusal value: [tr semanticSession catalog])
   equals: (refusal value: [(db snapshotAt: tr snapshotRef) semanticSession catalog]).
 tr abort.
 "Attributions refused with rc6's texts (_checked_attribution), before any transaction or attempt."
 c that: 'newTransactionAttributedTo: a String is refused with rc6''s text'
   is: (refusal value: [db newTransactionAttributedTo: 'ann'])
   equals: #(#PBValidationError 'Invalid attribution: an attribution is a mapping of [''agent'', ''on_behalf_of'', ''activity'', ''source''], not a str').
 c that: 'newTransactionAttributedTo: a mapping without an agent is refused with rc6''s text'
   is: (refusal value: [db newTransactionAttributedTo: (Dictionary new at: 'activity' put: 'import'; yourself)])
   equals: #(#PBValidationError 'Invalid attribution: an attribution names its agent').
 ran := false.
 c that: 'run:attributedTo: checks the attribution before the first attempt'
   is: { refusal value: [db run: [:t | ran := true] attributedTo: 3]. ran }
   equals: { #(#PBValidationError 'Invalid attribution: an attribution is a mapping of [''agent'', ''on_behalf_of'', ''activity'', ''source''], not a int'). false }.
 tr := db newTransactionAttributedTo: nil.
 c that: 'newTransactionAttributedTo: nil is a transaction without attribution' is: tr attribution equals: nil.
 tr abort]
  ensure: [space close].

"Without the rc6 venv the rest is skipped, honestly: the runner counts a last line 'SKIP: ...' as a skip."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  c report = 'ok 10' ifFalse: [c report displayNl. Smalltalk exit: 1].
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 27 checks not run' displayNl.
  Smalltalk exit: 0].
written := Dictionary new.
#('reads' 'attributed') do: [:name |
  made := OSProcess run: 'bash' arguments: { '../interop/_rc6_gate_space.sh'. 'write'. tree , '/' , name }.
  made exitCode = 0 ifFalse: [made errorOutput displayNl. c report displayNl. Smalltalk exit: 1].
  written at: name put: (json parse: made output trimSeparators)].
c that: 'rc6 wrote the two spaces' is: written size equals: 2.

"=== the reads of a session over a transaction, and the units they record ('reads') ==="
deal := PBMutableObject name: ((written at: 'reads') at: 'opportunity').
support := PBMutableObject name: ((written at: 'reads') at: 'support').
ann := PBMutableObject name: ((written at: 'reads') at: 'user').
pat := PBMutableObject name: ((written at: 'reads') at: 'person').
"A concurrent change of the cell aCellName alone, committed by proto_db v2.0.0rc6 over the space this process
 holds open (../interop/_rc6_gate_space.sh update: a new version of its record, a plain write). rc6's tests change
 the entity with a semantic update (a write of Task 9 here); rc6's update of an opportunity also rewrites its
 owner's cell, so the plain write is what tells which cells a query read. The transaction under test then commits
 against the root rc6 published."
bump := [:aCellName | | done |
  done := OSProcess run: 'bash' arguments: { '../interop/_rc6_gate_space.sh'. 'update'. tree , '/reads'. aCellName }.
  done exitCode = 0 ifFalse: [done errorOutput displayNl. Error signal: 'rc6 could not update ' , aCellName]].
viaAnn := [:aMap | | tree | tree := Dictionary new at: 'from' put: { 'via'. { 'cell'. ann name }. 'opportunities' }; yourself.
  aMap do: [:a | tree at: a key put: a value]. tree].
names := [:anAnswer | ((anAnswer at: 'rows') collect: [:v | v entity name]) asArray].
space := PBObjectSpace storage: (PBFileStorage path: tree , '/reads').
[db := space openDatabase: 'erp'.
 tr := db newTransaction.
 s := tr semanticSession.
 sn := (db snapshotAt: tr snapshotRef) semanticSession.
 c that: 'describe, catalog, list_entities, verified queries, statement view and reports answer as the snapshot''s'
   is: { s describe: 'erp.Opportunity'. s catalog. s listEntities. s verifiedQueriesOf: 'erp.Opportunity'.
     s statementView: nil. s reports. s writeReports }
   equals: { sn describe: 'erp.Opportunity'. sn catalog. sn listEntities. sn verifiedQueriesOf: 'erp.Opportunity'.
     sn statementView: nil. sn reports. sn writeReports }.
 c that: 'version answers the number and the reference of the version the transaction started from'
   is: s version equals: sn version.
 c that: 'the catalog, statements and reports of a transaction''s own session are reserved roots, read outside the model (R37): no unit and no range recorded'
   is: { units value: tr. tr _readLog ranges isEmpty } equals: { #(). true }.
 tr abort.
 "rc6 test_semantic_describe_from_snapshot_records_nothing: a snapshot's describe and query, then the describe of
  A's own session, record nothing in A, neither a unit nor a range (rc6 reads(a) == (frozenset(), frozenset())); a concurrent change of an entity the snapshot's query reached lets A commit."
 tr := db newTransaction.
 sn := (db snapshotAt: tr snapshotRef) semanticSession.
 c that: 'rc6 test_semantic_describe_from_snapshot_records_nothing'
   is: { (sn describe: 'erp.Opportunity') notNil. (names value: (sn query: (viaAnn value: #()))) size.
     (tr semanticSession describe: 'erp.Opportunity') notNil. units value: tr. tr _readLog ranges isEmpty.
     bump value: support name. conflictUnit value: tr }
   equals: { true. 2. true. #(). true. nil. nil }.
 "rc6 test_semantic_query_read_then_concurrent_change_conflicts (R22.semantic): a query through A's session reads
  the user's cell and the cell of every opportunity it follows; a change of the one it answers conflicts on that
  cell; a change of a cell it did not reach (the person) lets A commit."
 tr := db newTransaction.
 row := tr semanticSession query: (viaAnn value: { 'where' -> #('==' #('attr' 'title') #('const' 'Support')) }).
 first := { names value: row.
   (units value: tr) includes: (PBUnit kind: #cell root: nil key: support name index: nil).
   (units value: tr) includes: (PBUnit kind: #cell root: nil key: deal name index: nil).
   (units value: tr) includes: (PBUnit kind: #cell root: nil key: ann name index: nil) }.
 bump value: support name.
 first := first , { conflictUnit value: tr }.
 tr := db newTransaction.
 row := tr semanticSession query: (viaAnn value: { 'where' -> #('==' #('attr' 'title') #('const' 'Support')) }).
 bump value: pat name.
 c that: 'rc6 test_semantic_query_read_then_concurrent_change_conflicts'
   is: first , { names value: row. (units value: tr) includes: (PBUnit kind: #cell root: nil key: pat name index: nil).
     conflictUnit value: tr }
   equals: { { support name }. true. true. true. PBUnit kind: #cell root: nil key: support name index: nil.
     { support name }. false. nil }.
 "rc6 test_semantic_query_keys.py: a limit still reads every member, with an order and without one; the change of
  a member that is not the row conflicts."
 c that: 'rc6 test_a_limit_still_reads_every_member'
   is: ([:t | | answer |
     answer := t semanticSession query: (viaAnn value: { 'order_by' -> #(#(#('attr' 'title') 'asc')). 'limit' -> 1 }).
     bump value: support name.
     { names value: answer. conflictUnit value: t }] value: db newTransaction)
   equals: { { deal name }. PBUnit kind: #cell root: nil key: support name index: nil }.
 c that: 'rc6 test_limit_without_an_order_still_reads_every_member'
   is: ([:t | | answer other |
     answer := t semanticSession query: (viaAnn value: { 'limit' -> 1 }).
     other := (names value: answer) first = deal name ifTrue: [support] ifFalse: [deal].
     bump value: other name.
     { (names value: answer) size. (conflictUnit value: t) = (PBUnit kind: #cell root: nil key: other name index: nil) }]
     value: db newTransaction)
   equals: #(1 true).
 "rc6 test_semantic_root_query_records_the_whole_root: a query from a root records the whole root; a change of
  the root conflicts on it."
 tr := db newTransaction.
 row := tr semanticSession query: (Dictionary new at: 'from' put: #('root' 'deals'); yourself).
 first := { (row at: 'rows') size. (units value: tr) includes: (PBUnit kind: #whole root: 'deals' key: nil index: nil) }.
 db run: [:t | t setRootObject: 'deals' value: ((t getRootObject: 'deals') appendLast: support)].
 c that: 'rc6 test_semantic_root_query_records_the_whole_root'
   is: first , { conflictUnit value: tr }
   equals: { 1. true. PBUnit kind: #whole root: 'deals' key: nil index: nil }.
 "--- notes: the read records the entity's key in __semanticNotes (rc6 _notes_unit) ---"
 tr := db newTransaction.
 s := tr semanticSession.
 c that: 'the notes of an entity through a transaction''s session are rc6''s'
   is: ((PBEntityReader on: s) notes: ann) isEmpty equals: true.
 c that: 'reading notes records the entity''s key in __semanticNotes, with the base entry''s token'
   is: (tr _readLog preconditions detect: [:p | p key kind == #key] ifNone: [nil]) key
   equals: (PBUnit kind: #key root: '__semanticNotes' key: ann name index: nil).
 tr abort.
 "--- a session over an ended transaction refuses ---"
 tr := db newTransaction.
 s := tr semanticSession.
 s listEntities.
 tr abort.
 c that: 'a session over an ended transaction refuses its reads (rc6 _check_active)'
   is: { (refusal value: [s describe: 'erp.Opportunity']) first. (refusal value: [s version]) first.
     (refusal value: [s query: (viaAnn value: #())]) first }
   equals: #(#PBUserError #PBUserError #PBUserError)]
  ensure: [space close].

"=== the notes of an entity, and attributed commits ('attributed') ==="
deal := PBMutableObject name: ((written at: 'attributed') at: 'opportunity').
space := PBObjectSpace storage: (PBFileStorage path: tree , '/attributed').
[db := space openDatabase: 'erp'.
 b := db history first version.
 tr := db newTransaction.
 s := tr semanticSession.
 c that: 'the note rc6 wrote reads through a transaction''s session'
   is: (((PBEntityReader on: s) notes: deal) at: 'priority') equals: 'high'.
 c that: 'the notes read recorded the entity''s key in __semanticNotes, with the base entry''s token'
   is: ((tr _readLog preconditions select: [:p | p key kind == #key]) collect: [:p | { p key. p value }]) asArray
   equals: { { PBUnit kind: #key root: '__semanticNotes' key: deal name index: nil.
     (tr _root objects getAt: '__semanticNotes') _unitToken: #key key: deal name } }.
 tr abort.
 tr := db newTransactionAttributedTo: (PBAttribution fields: { 'agent' -> 'ann'. 'activity' -> 'import' }).
 c that: 'a transaction answers the attribution it was begun with'
   is: { tr attribution at: 'agent'. tr attribution at: 'activity'. tr attribution size }
   equals: #('ann' 'import' 2).
 tr setRootObject: 'attributed' value: 1.
 c that: 'an attributed commit commits' is: (refusal value: [tr commit]) equals: 'no error'.
 c that: 'run:attributedTo: commits under its attribution'
   is: (db run: [:t | t setRootObject: 'run' value: 2. 7] attributedTo: (PBAttribution agent: 'bob')) equals: 7.
 db run: [:t | t setRootObject: 'plain2' value: 3].
 history := db history.
 c that: 'protoBaseST reads each version''s attribution back, newest first'
   is: ((history first: 4) collect: [:entry | { entry version. entry attribution isNil ifTrue: [nil]
     ifFalse: [(entry attribution keys asArray asSortedCollection: [:x :y | x <= y]) asArray collect: [:k |
       k -> (entry attribution at: k)]] }]) asArray
   equals: { { b + 3. nil }. { b + 2. { 'agent' -> 'bob' } }. { b + 1. { 'activity' -> 'import'. 'agent' -> 'ann' } }. { b. nil } }]
  ensure: [space close].
readBack := OSProcess run: 'bash' arguments: { '../interop/_rc6_gate_space.sh'. 'read'. tree , '/attributed'. deal name }.
c that: 'rc6 reads the attributed space back' is: readBack exitCode equals: 0.
readBack exitCode = 0 ifFalse: [readBack errorOutput displayNl. c report displayNl. Smalltalk exit: 1].
read := json parse: (readBack output lines detect: [:l | l beginsWith: '{']).
c that: 'rc6 reads each version''s attribution (HistoryEntry.attribution), newest first'
  is: (((read at: 'history') first: 4) collect: [:entry | { entry at: 'version'. entry at: 'attribution' }]) asArray
  equals: { { b + 3. nil }. { b + 2. Dictionary new at: 'agent' put: 'bob'; yourself }.
    { b + 1. Dictionary new at: 'agent' put: 'ann'; at: 'activity' put: 'import'; yourself }. { b. nil } }.
c that: 'rc6''s verifier accepts the attributed space' is: (read at: 'verify') equals: 0.
"st_semantic_to_py.sh over the attributed space: checks 1 to 3 without a recorded scenario (--written)."
tutorial := (FileReference path: '../interop/.venv-rc6/protobase/examples/tutorial') fullName.
crossed := OSProcess run: 'bash' arguments: { '-c'. 'PYTHONPATH="$1" bash ../interop/st_semantic_to_py.sh --written "$2" attributed'.
  'crossed'. tutorial. tree , '/attributed' }.
crossed exitCode = 0 ifFalse: [crossed output displayNl].
c that: 'st_semantic_to_py.sh --written over the attributed space: rc6''s verifier, identical dumps, rc6''s sweeps answered alike, the catalog recomposed'
  is: { crossed exitCode. (crossed output lines select: [:l | l beginsWith: 'ok: check']) size } equals: #(0 3).

"=== the semantic-update variant (phase 5, Task 9): the rows above with their data made and changed by protoBaseST ===
 rc6's tests make their data and their concurrent change through semantic creates and updates; the rows above read
 spaces rc6 wrote and change them with rc6's own writes. Here protoBaseST makes the data with create:with: and
 the concurrent change with update:with:, and every step's outcome (the rows, the units recorded, the conflict and
 its unit) is compared exactly with rc6 running the same steps (tests/fixtures/entity_write_cases.json, group
 'txreads'; tests/unit/_entitycases.st, tests/interop/py_rc6_entity_writes.py). The model is ew_base, not
 erp_model: every write of erp_model reaches its enforced invariants, refused until Task 11 (P5-2) when these rows
 were written; ew_base keeps the rows free of invariants, so they isolate the reads."
ran := EntityCases run: '../fixtures/entity_write_cases.json' group: 'txreads' in: tree.
read := EntityCases rc6: '../fixtures/entity_write_cases.json' group: 'txreads'.
c that: 'rc6 ran the txreads cases' is: (read notNil and: [read size = ran size]) equals: true.
#(#('txreads_snapshot_records_nothing' 'a query through a snapshot''s session records nothing (rc6 test_semantic_describe_from_snapshot_records_nothing''s snapshot half), the change made by update:with:')
  #('txreads_query_then_concurrent_update' 'rc6 test_semantic_query_read_then_concurrent_change_conflicts, the change made by update:with:')
  #('txreads_limit_reads_every_member' 'rc6 test_a_limit_still_reads_every_member and test_limit_without_an_order_still_reads_every_member, the changes made by update:with:')
  #('txreads_root_query_records_the_whole_root' 'rc6 test_semantic_root_query_records_the_whole_root, its entities made by create:with:')) do: [:pair |
  | mineCase theirCase |
  mineCase := ran detect: [:x | x first = pair first] ifNone: [{ pair first. #() }].
  theirCase := (read ifNil: [#()]) detect: [:x | x first = pair first] ifNone: [{ pair first. #('<missing>') }].
  c that: pair last is: (EntityCases differences: { mineCase } from: { theirCase }) equals: #()].
c report displayNl.
