"EXPECT: ok 33"
"The space's memo of verified catalog models (decision P3-18, amending P3-13; semstore.st verifiedModelOf:,
 binding.st PBSpaceRegistries). proto_db memoizes a successful verification in _VERIFIED, keyed by the catalog
 record's pointer, the statements root's pointer and the registry (store.py verified_model, session.py _read); a
 refusal is never kept. protoBaseST keeps the same memo as an entry of the space, keyed by { the catalog record's
 pointer. the statements root's pointer. the space's module directory. the listed module names, sorted }.

 The database is examples/model/build_erp.py's, built here by rc6 (the venv's proto_db) into a mktemp -d directory
 this test removes: nine commits, the four modules installed at versions 1 to 4, data at 5 to 8 (the catalog and
 the statements untouched), the glossary review's statements at 9. Checked:
   - versions 5 and 8 share one key; version 9 (new statements) has another; a key with another module directory
     or another module list is another key;
   - the cached answer of a version is the very model the miss verified, and it equals, by canonical bytes, a
     fresh verification of that version without the memo; version 9 is verified and kept on its own;
   - a refusal is never kept: a verification that refuses runs again at the next read and leaves no entry, and a
     version without a catalog (version 0) is refused every time, with rc6's text;
   - one schema per verified key, kept beside the model and shared by every session over the key (values phases
     1-3, Task 8, M1, M2, V-23): two sessions over one version, and two sessions over two transactions of it, read
     one schema (==); it equals the pre-change build (OracleSchemaBuild below: model, registry, retirements,
     closed aliases, migration items and each type's migrations); a new statement commit (another statements
     pointer) has another schema; a session over a transaction that stages an install, and one with statements
     of its own, build a fresh schema at every call, and so does one over a version without a key (made in the state
     PBSemanticStore _entryIn:key:verify: answers for a nil key, { nil. model. nil }); a refused verification keeps
     nothing;
   - after reloadRegistry: the kept model still answers; keys that differ only in the catalog pointer are two;
     past memoSize (64) keys the oldest is dropped (finding L95).
 The session's edges over the same database, against what rc6 answered there (../interop/_rc6_session_edges.py, run
 with the venv's Python; compare_semantic.py --strict compares the outcomes whole, refusal texts included):
 PBSemanticSession on: a PBDatabase (rc6's semantic(db), the first assertion of test_semantic_takes_a_transaction_
 or_a_snapshot), and statementView: at version 5, at version 9 unqualified and qualified, and with a qualifier that
 is not a non-empty String.
 SKIP without the rc6 interop venv."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: 'protobase/modules/acme_sales'.

"The oracle of the shared schema: the pre-change build (entities.st PBEntityReader class >> schemaOf:model: at
 e91f771), with the migration items a session over a stored version read then (PBSemanticSession >> _migrationItems:
 PBMigrations storedIn:), and the pre-change _migrationsOf:model: without its memo. Copies, never called by src/."
Object subclass: #OracleSchemaBuild.
OracleSchemaBuild class >> items: aSession
  ^ PBMigrations storedIn: aSession snapshot.
OracleSchemaBuild class >> schemaOf: aSession model: aModel
  ^ PBSchema on: aModel registry: aSession snapshot registry
    retiredBy: (PBEntityReader retirements: aSession _verified items: (self items: aSession))
    closed: (PBEntityReader closedAliases: aSession _verified items: (self items: aSession)).
OracleSchemaBuild class >> migrationsOf: aTypeName session: aSession model: aModel
  ^ PBMigrations migrationsOf: aTypeName in: aModel migrationItems: (self items: aSession).

| c tree made space db at s0 s5 s8 s9 k5 k8 k9 fresh5 fresh9 m5 m8 m9 registries runs refusal before refusalOf
  outcome out compared memoSession memoReader shared oracle types other t1 t2 tr fresh nilEntry keyless |
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  Smalltalk exit: 0].
tree := (OSProcess command: 'mktemp -d') trimSeparators.
space := nil.
[made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && PROTOBASE_REPO=../interop/.venv-rc6/protobase PYTHONPATH= PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" ../../examples/model/build_erp.py "$1"'.
  'build'. tree , '/space' }.
c := Check new.
c that: 'rc6 built the ERP database' is: made exitCode equals: 0.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
db := space openDatabase: 'erp'.
at := [:n | db snapshotAt: (db history detect: [:entry | entry version = n])].
s0 := at value: 0. s5 := at value: 5. s8 := at value: 8. s9 := at value: 9.
registries := space registries.
refusalOf := [:aBlock | [aBlock value. nil] on: PBDBError do: [:e | e return: { e class. e messageText }]].

"--- the keys ------------------------------------------------------------------------------------------------"
k5 := PBSemanticStore verifiedKeyOf: s5.
k8 := PBSemanticStore verifiedKeyOf: s8.
k9 := PBSemanticStore verifiedKeyOf: s9.
c that: 'a stored version has a key' is: k5 notNil equals: true.
c that: 'two versions over one catalog record and one statements root share a key'
  is: (PBSemanticStore key: k5 matches: k8) equals: true.
c that: 'a version with other statements has another key' is: (PBSemanticStore key: k5 matches: k9) equals: false.
c that: 'another module directory is another key'
  is: (PBSemanticStore key: k5 matches: { k5 at: 1. k5 at: 2. PBModuleDirectory modules: #(). k5 at: 4 }) equals: false.
c that: 'another module list is another key'
  is: (PBSemanticStore key: k5 matches: { k5 at: 1. k5 at: 2. k5 at: 3. (k5 at: 4) allButLast }) equals: false.
c that: 'a version without a catalog has no key' is: (PBSemanticStore verifiedKeyOf: s0) isNil equals: true.

"--- a cached answer is a fresh verification ------------------------------------------------------------------"
fresh5 := PBSemanticStore freshVerifiedModelOf: s5.
fresh9 := PBSemanticStore freshVerifiedModelOf: s9.
c that: 'the memo is empty before a session reads' is: registries verifiedEntries size equals: 0.
m5 := PBSemanticStore verifiedModelOf: s5.
c that: 'a verified model is kept' is: registries verifiedEntries size equals: 1.
m8 := PBSemanticStore verifiedModelOf: s8.
c that: 'the version of the same key answers the kept model' is: m8 == m5 equals: true.
c that: 'the kept model equals a fresh verification'
  is: (PBCatalogModel canonicalBytes: m8) equals: (PBCatalogModel canonicalBytes: fresh5).
m9 := PBSemanticStore verifiedModelOf: s9.
c that: 'another key is verified and kept on its own'
  is: { m9 == m5. registries verifiedEntries size. (PBCatalogModel canonicalBytes: m9) = (PBCatalogModel canonicalBytes: fresh9) }
  equals: { false. 2. true }.

"--- a refusal is never kept ----------------------------------------------------------------------------------"
runs := 0.
before := registries verifiedEntries size.
refusal := [PBSemanticStore memoIn: registries key: k5 allButLast , { #('base') } verify: [
  runs := runs + 1. PBValidationError signal: 'refused']].
c that: 'a refusing verification refuses' is: (refusalOf value: refusal) equals: { PBValidationError. 'refused' }.
c that: 'a refusing verification runs again, and leaves no entry'
  is: { refusalOf value: refusal. runs. registries verifiedEntries size }
  equals: { { PBValidationError. 'refused' }. 2. before }.
c that: 'a version without a catalog is refused every time, with rc6''s text, and keeps nothing'
  is: { refusalOf value: [PBSemanticStore verifiedModelOf: s0]. refusalOf value: [PBSemanticStore verifiedModelOf: s0].
    registries verifiedEntries size }
  equals: { { PBNotSupportedError. 'The database lists no modules, so it has no semantic catalog' }.
    { PBNotSupportedError. 'The database lists no modules, so it has no semantic catalog' }. before }.

"--- one schema per verified key, shared by the sessions over it (values phases 1-3, Task 8, M1, M2) ---------"
"Before the schema of its key is built, a session decodes the migration items once and keeps them; the schema it
 then builds is the space's, seeded with those very items, and every session over the key reads them from it."
memoSession := s9 semanticSession.
memoReader := PBEntityReader on: memoSession.
c that: 'a session keeps its migration items, equal to a fresh decode'
  is: { memoSession _migrationItems == memoSession _migrationItems.
    memoSession _migrationItems = (PBMigrations storedIn: s9). memoSession _migrationItems notEmpty }
  equals: #(true true true).
shared := memoReader schema.
oracle := OracleSchemaBuild schemaOf: memoSession model: memoSession _verified.
c that: 'the shared schema equals the pre-change build: model, registry, retirements, closed aliases, items (compared plain: a shared part is a value since Task 13c fix round 3); another session that read the model reads its items'
  is: { shared model == oracle model. shared registry == oracle registry.
    (shared instVarAt: 3) = (oracle instVarAt: 3). (shared instVarAt: 4) = (oracle instVarAt: 4).
    (PBCatalogItems plain: (shared _part: 'migrationItems' ifAbsent: [nil]))
      = (PBCatalogItems plain: (OracleSchemaBuild items: memoSession)).
    ([:session | session _verified. session _migrationItems] value: s9 semanticSession)
      == (shared _part: 'migrationItems' ifAbsent: [nil]).
    registries schemaAt: k9 }
  equals: { true. true. true. true. true. true. shared }.
types := ((memoSession _verified at: 'entities') keys asArray) sorted: [:a :b | a <= b].
"A session reads the migrations of a type after its verified model, as every caller does (convert:, the backfill)."
other := s9 semanticSession.
other _verified.
c that: 'each type''s migrations equal the pre-change computation, and a second session reads the same values'
  is: { types allSatisfy: [:t | (PBCatalogItems plain: (memoSession _migrationsOf: t model: shared model))
      = (PBCatalogItems plain: (OracleSchemaBuild migrationsOf: t session: memoSession model: shared model))].
    types allSatisfy: [:t | (other _migrationsOf: t model: shared model) == (memoSession _migrationsOf: t model: shared model)].
    (memoSession _migrationsOf: 'erp.Product' model: shared model) notEmpty }
  equals: #(true true true).
c that: 'another session over the same version reads the same schema'
  is: { memoReader schema == shared. (PBEntityReader on: s9 semanticSession) schema == shared } equals: #(true true).
t1 := db newTransaction.
t2 := db newTransaction.
[c that: 'two sessions over two transactions of one version share one schema, the version''s'
   is: { (PBEntityReader on: t1 semanticSession) schema == (PBEntityReader on: t2 semanticSession) schema.
     (PBEntityReader on: t1 semanticSession) schema == shared }
   equals: #(true true)]
  ensure: [t1 abort. t2 abort].
c that: 'a new statement commit (another statements pointer) has another schema; one key, one schema'
  is: { (PBEntityReader on: s5 semanticSession) schema == (PBEntityReader on: s8 semanticSession) schema.
    (PBEntityReader on: s5 semanticSession) schema == shared.
    (PBEntityReader on: s5 semanticSession) schema model == m5.
    (registries schemaAt: k5) == (PBEntityReader on: s8 semanticSession) schema }
  equals: #(true false true true).
tr := db newTransaction.
[tr installModule: 'acme_sales'.
 fresh := PBEntityReader on: tr semanticSession.
 c that: 'a session over a transaction that stages an install builds a fresh schema at every call'
   is: { fresh schema == shared. fresh schema == fresh schema. fresh schema has: 'acme.sales.Customer'.
     shared has: 'acme.sales.Customer' }
   equals: #(false false true false)]
  ensure: [tr abort].
tr := db newTransaction.
[tr semanticSession propose: 'scope_note' about: 'erp.User' value: { 'en' -> 'People who sign in' }.
 fresh := PBEntityReader on: tr semanticSession.
 c that: 'a session over a transaction with statements of its own builds a fresh schema at every call'
   is: { fresh schema == shared. fresh schema == fresh schema. fresh schema model == shared model }
   equals: #(false false true)]
  ensure: [tr abort].
before := registries verifiedEntries size.
c that: 'a refused verification keeps nothing: the schema refuses as the model does, every time'
  is: { refusalOf value: [(PBEntityReader on: s0 semanticSession) schema].
    refusalOf value: [(PBEntityReader on: s0 semanticSession) schema]. registries verifiedEntries size }
  equals: { { PBNotSupportedError. 'The database lists no modules, so it has no semantic catalog' }.
    { PBNotSupportedError. 'The database lists no modules, so it has no semantic catalog' }. before }.

"A version without a key: the memo keeps nothing and answers { nil. model. nil }; a session in that state builds its
 schema from the model it holds at every call, equal to the pre-change build, and the space keeps no schema."
before := registries verifiedEntries size.
nilEntry := PBSemanticStore _entryIn: registries key: nil verify: [m9].
keyless := PBSemanticSession basicNew _setSnapshot: s9 validAt: nil verified: nilEntry.
fresh := PBEntityReader on: keyless.
oracle := OracleSchemaBuild schemaOf: keyless model: m9.
c that: 'a session over a version without a key builds a fresh schema at every call, as the pre-change build'
  is: { nilEntry first. nilEntry last. (nilEntry at: 2) == m9. fresh schema == fresh schema. fresh schema == shared.
    fresh schema model == m9. (fresh schema instVarAt: 3) = (oracle instVarAt: 3).
    (fresh schema instVarAt: 4) = (oracle instVarAt: 4). fresh schema registry == oracle registry.
    registries verifiedEntries size }
  equals: { nil. nil. true. false. false. true. true. true. true. before }.

"--- reloadRegistry:, the catalog pointer and the bound (finding L95) ------------------------------------------"
"reloadRegistry: builds a fresh registry of the same list from the same module directory: the key is unchanged,
 so the kept model still answers (rc6 keys _VERIFIED by the registry object and so verifies again after a reload,
 to the same model: P3-18)."
space reloadRegistry: 'erp'.
c that: 'after reloadRegistry: the kept model still answers, equal to a fresh verification'
  is: { (PBSemanticStore verifiedModelOf: s5) == m5. (PBCatalogModel canonicalBytes: m5) = (PBCatalogModel canonicalBytes: fresh5) }
  equals: #(true true).
c that: 'keys that differ only in the catalog record''s pointer are two keys'
  is: (PBSemanticStore key: k5 matches: { #otherPointer. k5 at: 2. k5 at: 3. k5 at: 4 }) equals: false.
"memoSize + 1 keys, each differing from the others only in its catalog pointer: the oldest is dropped, so its
 verification runs again, and the space keeps memoSize models."
runs := Dictionary new.
(1 to: PBSemanticStore memoSize + 1) do: [:i |
  PBSemanticStore memoIn: registries key: { i. k5 at: 2. k5 at: 3. k5 at: 4 }
    verify: [runs at: i put: (runs at: i ifAbsent: [0]) + 1. i]].
c that: 'the memo keeps memoSize models' is: registries verifiedEntries size equals: PBSemanticStore memoSize.
c that: 'the newest key answers its kept model without verifying again'
  is: { PBSemanticStore memoIn: registries key: { PBSemanticStore memoSize + 1. k5 at: 2. k5 at: 3. k5 at: 4 }
      verify: [#again]. runs at: PBSemanticStore memoSize + 1 }
  equals: { PBSemanticStore memoSize + 1. 1 }.
c that: 'the key past the bound, the oldest, is dropped: it verifies again'
  is: (PBSemanticStore memoIn: registries key: { 1. k5 at: 2. k5 at: 3. k5 at: 4 } verify: [#again])
  equals: #again.

"--- the session's edges, against rc6 ------------------------------------------------------------------------"
made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && PROTOBASE_REPO=../interop/.venv-rc6/protobase PYTHONPATH= PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" -I ../interop/_rc6_session_edges.py "$1" "$2"'.
  'edges'. tree , '/space'. tree , '/expected.jsonl' }.
c that: 'rc6 answered the session''s edges' is: made exitCode equals: 0.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].
outcome := [:aBlock |
  [Dictionary new at: 'answer' put: (PBSemanticJson toJson: aBlock value); at: 'members' put: nil; yourself]
    on: PBDBError do: [:e |
      e return: (Dictionary new
        at: 'refusal' put: (Dictionary new at: 'class' put: e class name asString; at: 'text' put: e messageText; yourself);
        at: 'members' put: nil;
        yourself)]].
out := WriteStream on: String new.
{ [PBSemanticSession on: db].
  [s5 semanticSession statementView: nil].
  [s9 semanticSession statementView: nil].
  [s9 semanticSession statementView: (PBItemMap new at: 'business_unit' put: 'Retail'; yourself)].
  [s9 semanticSession statementView: (PBItemMap new at: '' put: 1; yourself)] } do: [:each |
    PBSemanticJson writeJson: (outcome value: each) on: out.
    out nextPutAll: (String with: Character lf)].
(FileReference path: tree , '/actual.jsonl') contents: out contents.
compared := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && "$PY_RC6" -I ../interop/compare_semantic.py "$1" "$2" --strict'.
  'compare'. tree , '/expected.jsonl'. tree , '/actual.jsonl' }.
compared output displayNl.
compared exitCode = 0 ifFalse: [compared errorOutput displayNl].
c that: 'on: a database, and statementView: at versions 5 and 9, are rc6''s, compared whole'
  is: compared exitCode equals: 0.
c that: 'on: a transaction answers a session over it (phase 5, Task 6: semantic_tx_reads.st reads through it)'
  is: ([:tr | | same | [same := (PBSemanticSession on: tr) transaction == tr] ensure: [tr abort]. same] value: db newTransaction)
  equals: true.
c report displayNl]
  ensure: [
    space isNil ifFalse: [space close].
    (FileReference path: tree) deleteAll].
