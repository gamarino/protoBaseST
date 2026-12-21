"EXPECT: ok 18"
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
     version without a catalog (version 0) is refused every time, with rc6's text.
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

| c tree made space db at s0 s5 s8 s9 k5 k8 k9 fresh5 fresh9 m5 m8 m9 registries runs refusal before refusalOf
  outcome out compared |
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
c that: 'on: a transaction is phase 5''s'
  is: (refusalOf value: [| tr | tr := db newTransaction. [PBSemanticSession on: tr] ensure: [tr abort]])
  equals: { PBNotSupportedError. 'A semantic session over a transaction is not built yet (phase 5); open it on a snapshot of the version' }.
c report displayNl]
  ensure: [
    space isNil ifFalse: [space close].
    (FileReference path: tree) deleteAll].
