"EXPECT: ok 21"
"Extractor purity (phase 4, Task 13; proto_db v2.0.0rc6 spec R27, N4, P-C; ported from
 tests/unit/test_extractor_purity.py, with the brief's cases).

 A key extractor is a pure function of the value it is given. While one runs (PBPurity extracting:, the
 scope PBKeySpec >> extract: opens around every extractor call), every read of a transaction
 (getRootObject:, rootNames, getMutable:, snapshotMutable:, mutableNames; PBMutableObject >> get: reads
 through getMutable:)
 signals PBUserError naming the read (PBPurity checkNotExtracting:, rc6 check_not_extracting). The scope
 is a ScopedValue binding made by PBPurity extracting: (decision P4-100; rc6's ContextVar): a dynamic scope,
 read without a signal, seen by no other actor or thread, ended by every exit of the extractor. And no
 user code runs with the space root held (P-C): every extractor call is preceded by PBPurity
 checkNotHoldingRoot: (rc6 check_not_holding_root), so an extractor reached inside PBRootHeld during:
 signals PBUnexpectedError with rc6's text before it runs.
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function. protoBaseST has no
 public load of an atom by pointer on a transaction (rc6 Transaction.load): the snapshot_mutable half of
 test_extractor_calling_load_or_snapshot_mutable_fails is ported, the load half has no counterpart."
Import from: 'protobase'.
Import from: '_check'.

| c base space db box calls spec purityText rootText items tx obj storage space2 fresh outcome |
c := Check new.
base := FileSystem temp / ('pbst-extractor-purity-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
space := PBObjectSpace storage: (PBFileStorage path: (base / 'main') pathString).
db := space newDatabase: 'db'.
"The transaction an extractor reads through: a test-local holder, set before the extractor runs."
box := Atom on: nil.
purityText := [:what | what , ' was called from inside a key extractor: extractors must be pure functions of '
  , 'the value they are given and may not read through a transaction'].
rootText := [:name | 'The key extractor ' , (PBCodec repr: name) , ' was reached with the space root held: '
  , 'no user code runs there (P-C); this is a defect of proto_db, please report it'].

"test_extractor_reading_transaction_fails_at_mutation"
PBKeySpec registerExtractor: 'tests.purity.reads_root' block: [:e | box value getRootObject: 'other'] version: nil.
tx := db newTransaction.
box swap: [:old | tx].
items := tx newList addIndex: (PBEqualityIndex name: 'by' keySpec: (PBKeySpec extractor: 'tests.purity.reads_root')).
c that: 'rc6 test_extractor_reading_transaction_fails_at_mutation: the mutation signals PBUserError naming getRootObject:'
  signals: PBUserError containing: (purityText value: 'getRootObject:')
  during: [items appendLast: (PBFrozenDict withAssociations: { 'k' -> 1 })].
c that: 'rc6 test_extractor_reading_transaction_fails_at_mutation: the scope was left'
  is: ([PBPurity checkNotExtracting: 'after'. true] on: Error do: [:e | e return: e messageText]) equals: true.
c that: 'the transaction itself still reads outside the extractor'
  is: (tx getRootObject: 'other') equals: nil.
tx abort.

"test_extractor_resolving_mutable_fails"
db newTransactionDo: [:x | x newMutable: 'c' value: 1].
PBKeySpec registerExtractor: 'tests.purity.mut' block: [:e | (PBMutableObject name: 'c') get: box value] version: nil.
tx := db newTransaction.
box swap: [:old | tx].
c that: 'rc6 test_extractor_resolving_mutable_fails: PBMutableObject get: signals PBUserError (it reads through getMutable:)'
  signals: PBUserError containing: (purityText value: 'getMutable:')
  during: [(PBKeySpec extractor: 'tests.purity.mut') extract: (PBFrozenDict withAssociations: { 'k' -> 1 })].
tx abort.
{ 'rootNames' -> [:x | x rootNames]. 'mutableNames' -> [:x | x mutableNames] } do: [:pair |
  PBKeySpec registerExtractor: 'tests.purity.' , pair key block: [:e | pair value value: box value] version: nil.
  tx := db newTransaction.
  box swap: [:old | tx].
  c that: 'rc6 test_extractor_resolving_mutable_fails: ' , pair key , ' signals PBUserError'
    signals: PBUserError containing: (purityText value: pair key)
    during: [(PBKeySpec extractor: 'tests.purity.' , pair key) extract: 1].
  tx abort].

"test_extractor_reading_transaction_fails_in_query"
PBKeySpec registerExtractor: 'tests.purity.q' block: [:e | box value getMutable: 'c'] version: nil.
tx := db newTransaction.
box swap: [:old | tx].
c that: 'rc6 test_extractor_reading_transaction_fails_in_query: a term matching through the extractor signals PBUserError'
  signals: PBUserError containing: (purityText value: 'getMutable:')
  during: [(PBTerm path: '@tests.purity.q' op: '==' value: 1) matches: (PBFrozenDict withAssociations: { 'k' -> 1 })].
tx abort.

"test_pure_extractor_unaffected"
PBKeySpec registerExtractor: 'tests.purity.pure' block: [:e | (e at: 'k') * 2] version: nil.
c that: 'rc6 test_pure_extractor_unaffected: a pure extractor matches'
  is: ((PBTerm path: '@tests.purity.pure' op: '==' value: 4) matches: (PBFrozenDict withAssociations: { 'k' -> 2 }))
  equals: true.
outcome := db newTransactionDo: [:x | | l |
  l := (x newList addIndex: (PBEqualityIndex name: 'by' keySpec: (PBKeySpec extractor: 'tests.purity.pure')))
    appendLast: (PBFrozenDict withAssociations: { 'k' -> 1 }).
  x setRootObject: 'items' value: l.
  { (x getRootObject: 'items') notNil. x getMutable: 'nothing'. ((x getRootObject: 'items') getIndex: 'by') countOfKey: 2 }].
c that: 'rc6 test_pure_extractor_unaffected: reads work outside extractors, the index holds the key'
  is: outcome equals: #(true nil 1).

"test_extracting_nests_and_unwinds"
c that: 'rc6 test_extracting_nests_and_unwinds: inside, after a nested scope ended, a read is refused'
  signals: PBUserError containing: (purityText value: 'x')
  during: [PBPurity extracting: [PBPurity extracting: [nil]. PBPurity checkNotExtracting: 'x']].
c that: 'rc6 test_extracting_nests_and_unwinds: outside, nothing is refused'
  is: ([PBPurity checkNotExtracting: 'x'. true] on: Error do: [:e | e return: e messageText]) equals: true.
c that: 'the scope is left when the block signals'
  is: { [PBPurity extracting: [Error signal: 'inside']] on: Error do: [:e | e return: e messageText].
    PBPurity isExtracting } equals: #('inside' false).

"test_extractor_calling_load_or_snapshot_mutable_fails (the snapshot_mutable half)"
PBKeySpec registerExtractor: 'tests.purity.snap' block: [:e | box value snapshotMutable: 'c'] version: nil.
db newTransactionDo: [:x | x setRootObject: 'o' value: (x newObject: { 'v' -> 1 })].
tx := db newTransaction.
box swap: [:old | tx].
obj := tx getRootObject: 'o'.
c that: 'rc6 test_extractor_calling_load_or_snapshot_mutable_fails: snapshotMutable: signals PBUserError'
  signals: PBUserError containing: (purityText value: 'snapshotMutable:')
  during: [(PBKeySpec extractor: 'tests.purity.snap') extract: obj].
tx abort.

"test_pure_extractor_walks_cold_nested_stub: a fresh space over the same storage, with and without an atom
 cache: the extractor resolves the stubs its own value references (the engine's decoding is no
 transaction read)."
storage := base / 'cold'.
space2 := PBObjectSpace storage: (PBFileStorage path: storage pathString).
(space2 newDatabase: 'db') newTransactionDo: [:x |
  x setRootObject: 'o' value: (x newObject: { 'child' -> (x newObject: { 'v' -> 7 }). 'n' -> 1 })].
space2 close.
PBKeySpec registerExtractor: 'tests.purity.child' block: [:e | (e at: 'child') at: 'v'] version: nil.
{ PBFileStorage path: storage pathString. PBFileStorage path: storage pathString atomCacheEntries: 0 } do: [:each |
  fresh := PBObjectSpace storage: each.
  outcome := (fresh openDatabase: 'db') newTransactionDo: [:x |
    (PBKeySpec extractor: 'tests.purity.child') extract: (x getRootObject: 'o')].
  fresh close.
  c that: 'rc6 test_pure_extractor_walks_cold_nested_stub' is: outcome equals: 7].

"The brief: an extractor reading through a transaction fails with PBUserError, at commit too: the commit's
 preparation computes the keys of the intentions in the caller (R24), inside the extractor scope."
PBKeySpec registerExtractor: 'tests.purity.commit' block: [:e |
  (box value notNil and: [e = 99]) ifTrue: [box value getRootObject: 'other'].
  e] version: nil.
box swap: [:old | nil].
db newTransactionDo: [:x | x setRootObject: 'd' value: ((x newDictionary setAt: 'a' value: 1)
  addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.purity.commit')))].
tx := db newTransaction.
tx setRootObject: 'd' value: ((tx getRootObject: 'd') setAt: 'b' value: 2).
box swap: [:old | tx].
"The base is changed concurrently, so the commit reapplies the intentions: the keys are prepared first."
db newTransactionDo: [:x | x setRootObject: 'd' value: ((x getRootObject: 'd') setAt: 'z' value: 3)].
c that: 'a commit whose preparation runs a pure extractor reapplies the intentions'
  is: ([tx commit. db newTransactionDo: [:x | ((x getRootObject: 'd') keys) asArray]]
    on: Error do: [:e | e return: e messageText]) equals: #('a' 'b' 'z').
box swap: [:old | nil].
tx := db newTransaction.
tx setRootObject: 'd' value: ((tx getRootObject: 'd') setAt: 'c' value: 99).
box swap: [:old | tx].
c that: 'an extractor reading through the transaction during the commit fails it with PBUserError'
  signals: PBUserError containing: (purityText value: 'getRootObject:') during: [tx commit].
c that: 'the failed commit published nothing'
  is: (db newTransactionDo: [:x | ((x getRootObject: 'd') has: 'c')]) equals: false.
box swap: [:old | nil].

"The brief: an extractor called while the space root is held signals PBUnexpectedError with rc6's text,
 before it runs; engine key specs (a path, the element) still extract there."
calls := Atom on: 0.
PBKeySpec registerExtractor: 'tests.purity.held' block: [:e | calls swap: [:n | n + 1]. e] version: nil.
spec := PBKeySpec extractor: 'tests.purity.held'.
c that: 'an extractor reached with the space root held signals PBUnexpectedError, rc6 text'
  signals: PBUnexpectedError containing: (rootText value: 'tests.purity.held')
  during: [PBRootHeld during: [spec extract: 1]].
c that: 'the extractor never ran under the root, and runs outside it'
  is: { calls value. spec extract: 5. calls value } equals: #(0 5 1).
c that: 'the element and a path extract under the root (engine code)'
  is: (PBRootHeld during: [{ PBKeySpec element extract: 3. (PBKeySpec path: 'k') extract: (PBFrozenDict withAssociations: { 'k' -> 4 }) }])
  equals: #(3 4).

#('tests.purity.reads_root' 'tests.purity.mut' 'tests.purity.rootNames' 'tests.purity.mutableNames' 'tests.purity.q'
  'tests.purity.pure' 'tests.purity.snap' 'tests.purity.child' 'tests.purity.commit' 'tests.purity.held') do: [:name |
  PBKeySpec unregisterExtractor: name].
space close.
c report
] ensure: [base deleteAll].
