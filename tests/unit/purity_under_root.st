"EXPECT: ok 102"
"No user code under the space root (phase 4, Task 13; proto_db v2.0.0rc6 spec P-C, R24, R49, section 12 item
 3; ported from tests/unit/test_no_user_code_under_lock.py).

 A key extractor (PurityRecorder) records, at every call, whether the commit's round is running
 (space _inRound) and whether the space root is held (PBRootHeld isHeld). Each case runs an explicit
 interleaving -- open A, open B, B writes another unit of the same indexed root and commits, A commits --
 so A's intentions are reapplied over a changed current root (the commit trace shows #reapplied, under the
 root in the group mode): the
 extractor must have run (the preparation computed A's keys in the caller, R24) and never inside the round
 nor with the root held. The reapplied index must hold exactly what a fresh build over the final elements
 holds. Every case runs standalone (PBObjectSpace), in the group mode (PurityGroupSpace: a filler commit
 first in every round, so A's commit is decided by the diff and reapplied under the root) and, since phase 4
 Task 19, in the cluster mode (PurityClusterSpace: n0 of a three-node in-process cluster; B commits on n1, and
 each commit to 'db' on n0 is preceded, after its pre-pass, by a filler commit on n1, so n0's round validates
 by the diff and reapplies, on a base another node built, under its write permission with the root held).
 protoBaseST's RepeatedKeysDictionary is no mergeable collection (P4-10): its rc6 case has no counterpart.
 test_user_code_entry_points_refuse_to_run_with_the_space_root_held asserts the semantic layer's entry points
 (phase 5) and its extractor half is in tests/unit/extractor_purity.st.
 Task 14 adds, in both modes: test_element_without_precomputed_key_conflicts (A-3); a vector-indexed case
 (exact and hnsw indexes reapplied from the vectors the preparation computed, R30); an index catch-up case (the
 extractor of the index under construction runs in the pre-pass, never in the round nor under the root,
 R69); and the engine's row identity of the set plans (_PBSetPlan keyOf:) sends nothing to an application
 atom, even with the space root held.
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_group_mode'.
Import from: '_cluster_commit'.
Import from: 'protobase/modules/acme_sales'.

"=== a module whose descriptor overrides what the composition reads (rc6 acme_overrides, test_read_paths.py) ===
 PurityRecordingField >> element records, at every call, whether the space root is held (a test-local holder,
 PurityRecordingField calls), then answers the engine's element."
PBFieldDescriptor subclass: #PurityRecordingField.
PurityRecordingField class >> calls
  ^ PurityRecordedModule callsHolder value.
PurityRecordingField >> element
  PurityRecordedModule callsHolder swap: [:old | old copyWith: PBRootHeld isHeld].
  ^ super element.
PBModule subclass: #PurityRecordedModule instanceVariableNames: '' classVariableNames: 'Calls'.
PurityRecordedModule class >> callsHolder
  Calls isNil ifTrue: [Calls := Atom on: #()].
  ^ Calls.
PurityRecordedModule class >> moduleName ^ 'purity_recorded'.
PurityRecordedModule class >> depends ^ #().
PurityRecordedModule class >> extensions ^ { PurityRecordedNote }.
PBExtension subclass: #PurityRecordedNote.
PurityRecordedNote class >> typeName ^ 'purity.Note'.
PurityRecordedNote class >> descriptors ^ { PurityRecordingField named: 'text' type: 'str' }.

"A transaction that runs a block once, after its pre-pass (a concurrent commit before its lock step)."
PBTransaction subclass: #PurityRacedInstall instanceVariableNames: 'after'.
PurityRacedInstall >> after: aBlock
  after := Atom on: aBlock.
PurityRacedInstall >> _prepass: aCatchUps
  | candidate block |
  candidate := super _prepass: aCatchUps.
  block := after value.
  after swap: [:old | nil].
  block isNil ifFalse: [block value].
  ^ candidate.

"=== the group mode ==="
"The group mode: _group_mode.st."
GroupModeSpace subclass: #PurityGroupSpace.

"=== the cluster mode ===
 A three-node in-process cluster (CommitKit, _cluster_commit.st: three coordinators over one
 PBInProcessNetwork and one space directory, each node over its own storage); the space under test is n0's.
 B, the concurrent commit of each case, runs on n1 (PurityClusterSpace >> peerDatabase:), and every commit of
 database 'db' on n0 is preceded, after its pre-pass and before its lock step, by a commit to database 'filler'
 on n1 (PurityClusterSpace >> _commitEntry:), so n0's round builds it on a base (R1) another node built, other
 than the root its pre-pass read (R0), and validates and reapplies it there, under its write permission with
 the space root held (phase 4, Task 19; R38, R65). Before A commits, n0 has learnt B (learnPeer: a condition,
 waited with CommitKit's deadline), so its pre-pass reapplies over B and the round over the filler."
SeamSpace subclass: #PurityClusterSpace instanceVariableNames: 'kit fillers'.
PurityClusterSpace class >> in: aDirectory
  | k space |
  k := PurityKit ids: #('n0' 'n1' 'n2') dir: aDirectory
    options: (Dictionary new at: #leaseDuration put: 3000; at: #driftMargin put: 2000; at: #requestTimeout put: 300; yourself).
  k openAll.
  space := k space: 'n0'.
  space _setKit: k.
  space newDatabase: 'filler'.
  ^ space.
PurityClusterSpace >> _setKit: aKit
  kit := aKit.
  fillers := Atom on: 0.
"The database aName on n1, once n1 knows it and has learnt n0's committed root."
PurityClusterSpace >> peerDatabase: aName
  | db |
  db := kit db: aName on: 'n1'.
  self learnPeer.
  ^ db.
"True once n0 and n1 know the same committed root (waited with the kit's deadline); else the test stops, named."
PurityClusterSpace >> learnPeer
  (kit waitUntil: [| r0 r1 | r0 := (kit node: 'n0') committedRoot. r1 := (kit node: 'n1') committedRoot.
    r0 notNil and: [r1 notNil and: [r0 key = r1 key]]])
    ifFalse: [^ Error signal: 'n0 and n1 did not learn the same committed root within the kit''s deadline'].
  ^ true.
PurityClusterSpace >> _commitEntry: anEntry
  | k |
  (kit notNil and: [anEntry transaction notNil and: [anEntry transaction database name = 'db']]) ifTrue: [
    fillers swap: [:old | k := old + 1. k].
    (kit db: 'filler' on: 'n1') run: [:x | x setRootObject: 'n' value: k] retries: 50].
  ^ super _commitEntry: anEntry.
"Closing n0's space shuts the whole kit down (every space closed, every node stopped, waited)."
PurityClusterSpace >> close
  | k |
  kit isNil ifTrue: [^ super close].
  k := kit.
  kit := nil.
  ^ k shutdown.
CommitKit subclass: #PurityKit.
PurityKit >> open: anId
  | st space |
  anId = 'n0' ifFalse: [^ super open: anId].
  st := TraceStorage clusterPath: dir pathString segmentMaxBytes: PBFileStorage defaultSegmentMaxBytes.
  storages at: anId put: st.
  space := PurityClusterSpace storage: st coordinator: (self node: anId).
  spaces at: (ids indexOf: anId) put: space.
  ^ space.

"=== a simulated regression: the build calls an extractor with the space root held ==="
PBTransaction subclass: #RegressedTransaction.
RegressedTransaction >> _buildOn: aRootRecord stamp: aStampOrNil candidate: aCandidateOrNil
  PBRootHeld isHeld ifFalse: [^ self error: 'the build ran without the space root held'].
  (PBKeySpec extractor: 'tests.purity_under_root.guard') extract: 'under the root'.
  ^ super _buildOn: aRootRecord stamp: aStampOrNil candidate: aCandidateOrNil.

"An application atom whose messages the engine must not send under the root record when they are sent with
 the space root held (PurityProbed sends)."
PBObject subclass: #PurityProbed classVariableNames: 'Sends'.
PurityProbed class >> typeName
  ^ 'tests.purity_under_root.Probed'.
PurityProbed class >> sends
  ^ Sends isNil ifTrue: [#()] ifFalse: [Sends value].
PurityProbed class >> reset
  Sends isNil ifTrue: [Sends := Atom on: #()].
  Sends swap: [:old | #()].
PurityProbed class >> sent: aSelector
  (Sends notNil and: [PBRootHeld isHeld]) ifTrue: [Sends swap: [:old | old copyWith: aSelector]].
PurityProbed >> isKindOf: aClass
  PurityProbed sent: #isKindOf:.
  ^ super isKindOf: aClass.
PurityProbed >> isClassObject
  PurityProbed sent: #isClassObject.
  ^ super isClassObject.
PurityProbed >> isPBReference
  PurityProbed sent: #isPBReference.
  ^ super isPBReference.
PurityProbed >> oid
  PurityProbed sent: #oid.
  ^ super oid.
PurityProbed >> respondsTo: aSelector
  PurityProbed sent: #respondsTo:.
  ^ super respondsTo: aSelector.
PurityProbed >> printOn: aStream
  PurityProbed sent: #printOn:.
  ^ super printOn: aStream.
PurityProbed >> printString
  PurityProbed sent: #printString.
  ^ super printString.
PurityProbed >> displayString
  PurityProbed sent: #displayString.
  ^ super displayString.
PurityProbed >> = anObject
  PurityProbed sent: #=.
  ^ super = anObject.
PurityProbed >> hash
  PurityProbed sent: #hash.
  ^ super hash.
PBTypeRegistry register: PurityProbed.

| c base n newSpace modes space db calls current cases tr a b trace content ok guard outcome probed keys peerDb learn |
c := Check new.
base := FileSystem temp / ('pbst-purity-under-root-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
n := Atom on: 0.
modes := { 'standalone' -> [:dir | PBObjectSpace storage: (PBFileStorage path: dir pathString)].
  'group' -> [:dir | | s | s := PurityGroupSpace storage: (PBFileStorage path: dir pathString).
    s newDatabase: 'filler'. s].
  'cluster' -> [:dir | PurityClusterSpace in: dir] }.
"The database B commits through: n1's in the cluster mode, the space's own otherwise; learn: n0 has learnt
 n1's last commit (the cluster mode only)."
peerDb := [:aSpace :aDb | (aSpace isKindOf: PurityClusterSpace) ifTrue: [aSpace peerDatabase: aDb name] ifFalse: [aDb]].
learn := [:aSpace | (aSpace isKindOf: PurityClusterSpace) ifTrue: [aSpace learnPeer] ifFalse: [true]].
newSpace := [:aMode | | i | n swap: [:old | i := old + 1. i].
  (modes detect: [:m | m key = aMode]) value value: base / (aMode , '-' , i printString)].
"The calls of the extractor: { inRound. rootHeld } per call (a test-local holder)."
calls := Atom on: #().
current := Atom on: nil.
PBKeySpec registerExtractor: 'tests.purity_under_root.tens' block: [:e |
  calls swap: [:old | old copyWith: { current value _inRound. PBRootHeld isHeld }].
  e // 10] version: nil.
"Each case: the seed, A's write, B's write (another unit), the expected content."
content := [:coll | | out |
  (coll isKindOf: PBDictionary) | (coll isKindOf: PBHashDictionary)
    ifTrue: [out := coll items asArray collect: [:p | p key -> p value]. out sort: [:p :q | p key <= q key]]
    ifFalse: [(coll isKindOf: PBCountedSet)
      ifTrue: [out := coll items asArray collect: [:p | p key -> p value]. out sort: [:p :q | p key <= q key]]
      ifFalse: [(coll isKindOf: PBList)
        ifTrue: [coll elements asArray]
        ifFalse: [coll elements asArray sort: [:x :y | x <= y]]]]].
cases := {
  { 'Dictionary'. [:x | (x newDictionary setAt: 'a' value: 11) setAt: 'b' value: 21].
    [:coll | (coll setAt: 'a' value: 12) setAt: 'n' value: 35]. [:coll | coll setAt: 'b' value: 22].
    { 'a' -> 12. 'b' -> 22. 'n' -> 35 } }.
  { 'HashDictionary'. [:x | (x newHashDictionary setAt: 'a' value: 11) setAt: 'b' value: 21].
    [:coll | (coll removeAt: 'a') setAt: 'n' value: 35]. [:coll | coll setAt: 'b' value: 22].
    { 'b' -> 22. 'n' -> 35 } }.
  { 'Set'. [:x | (x newSet add: 11) add: 21]. [:coll | (coll add: 35) remove: 11]. [:coll | coll add: 47].
    #(21 35 47) }.
  { 'CountedSet'. [:x | ((x newCountedSet add: 11) add: 11) add: 21]. [:coll | (coll remove: 11) add: 35].
    [:coll | coll add: 21]. { 11 -> 1. 21 -> 2. 35 -> 1 } }.
  { 'List'. [:x | x newList extend: #(11 21)]. [:coll | (coll setAt: 0 value: 12) appendLast: 35].
    [:coll | coll appendLast: 47]. #(12 21 47 35) } }.

modes do: [:m |
  cases do: [:case |
    space := newSpace value: m key. db := space newDatabase: 'db'.
    m key = 'standalone' ifFalse: [db verifyDelta: true].
    current swap: [:old | space].
    db run: [:x | x setRootObject: 'r' value: (((case at: 2) value: x)
      addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.purity_under_root.tens')))].
    a := db newTransaction. b := (peerDb value: space value: db) newTransaction.
    a setRootObject: 'r' value: ((case at: 3) value: (a getRootObject: 'r')).
    b setRootObject: 'r' value: ((case at: 4) value: (b getRootObject: 'r')).
    b commit.
    learn value: space.
    calls swap: [:old | #()].
    space _traceCommits: true.
    ok := [a commit. true] on: Error do: [:err | err return: err messageText].
    trace := space _commitTrace.
    space _traceCommits: false.
    "Reapplied: in the caller by the pre-pass (standalone: the round then publishes the candidate), and
     in the group mode under the space root too, over the filler's root."
    c that: 'rc6 test_index_keys_precomputed_no_extractor_under_lock[' , (case at: 1) , '] [' , m key , ']: A commits, reapplied'
      is: { ok. trace anySatisfy: [:t | t first == #reapplied].
        trace anySatisfy: [:t | t first == #reapplied and: [t last == true]] }
      equals: { true. true. m key ~= 'standalone' }.
    c that: 'rc6 test_index_keys_precomputed_no_extractor_under_lock[' , (case at: 1) , '] [' , m key , ']: the preparation ran the extractor, never in the round nor under the root'
      is: { calls value notEmpty. calls value anySatisfy: [:call | call first or: [call last]] } equals: #(true false).
    c that: 'rc6 test_index_keys_precomputed_no_extractor_under_lock[' , (case at: 1) , '] [' , m key , ']: content and index'
      is: (db newTransactionDo: [:x | | coll | coll := x getRootObject: 'r'.
        { content value: coll. [(coll getIndex: 'e') validate: coll elements. true] on: Error do: [:err | err return: err messageText] }])
      equals: { case at: 5. true }.
    space close]].

"test_reapplication_without_a_concurrent_change_needs_no_extractor_under_lock"
modes do: [:m |
  space := newSpace value: m key. db := space newDatabase: 'db'.
  current swap: [:old | space].
  db run: [:x | x setRootObject: 'r' value: (x newDictionary
    addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.purity_under_root.tens')))].
  calls swap: [:old | #()].
  db newTransactionDo: [:x | x setRootObject: 'r' value: ((x getRootObject: 'r') setAt: 'a' value: 11)].
  c that: 'rc6 test_reapplication_without_a_concurrent_change_needs_no_extractor_under_lock [' , m key , ']'
    is: { calls value notEmpty. calls value anySatisfy: [:call | call first or: [call last]] } equals: #(true false).
  space close].

"test_an_extractor_reached_under_the_root_fails_the_commit"
guard := Atom on: #().
PBKeySpec registerExtractor: 'tests.purity_under_root.guard' block: [:e | guard swap: [:old | old copyWith: e]. e] version: nil.
modes do: [:m |
  space := newSpace value: m key. db := space newDatabase: 'db'.
  tr := RegressedTransaction _on: db.
  tr setRootObject: 'r' value: 1.
  c that: 'rc6 test_an_extractor_reached_under_the_root_fails_the_commit [' , m key , ']: PBUnexpectedError'
    signals: PBUnexpectedError containing: 'space root held' during: [tr commit].
  c that: 'rc6 test_an_extractor_reached_under_the_root_fails_the_commit [' , m key , ']: the extractor never ran, nothing published'
    is: { guard value. db run: [:x | x getRootObject: 'r'] } equals: #(#() nil).
  space close].
PBKeySpec unregisterExtractor: 'tests.purity_under_root.guard'.

"test_element_without_precomputed_key_conflicts (A-3): a concurrent commit replaced a Set member by an equal
 member of another exact value (10 by 10.0): A's removal would take the stored 10.0 out of the index, whose key
 A never computed. On an indexed set the #element token holds the exact stored member, so the commit conflicts
 on the declared unit before any reapplication, and the retry succeeds."
modes do: [:m |
  space := newSpace value: m key. db := space newDatabase: 'db'.
  db verifyDelta: true.
  current swap: [:old | space].
  db run: [:x | x setRootObject: 's' value: (((x newSet add: 10) add: 20)
    addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.purity_under_root.tens')))].
  a := db newTransaction. b := (peerDb value: space value: db) newTransaction.
  a setRootObject: 's' value: ((a getRootObject: 's') remove: 10).
  b setRootObject: 's' value: (((b getRootObject: 's') remove: 10) add: 10.0).
  b commit.
  learn value: space.
  calls swap: [:old | #()].
  outcome := [a commit. 'no conflict'] on: PBConflictError do: [:err | err return: err unit].
  c that: 'rc6 test_element_without_precomputed_key_conflicts [' , m key , ']: the declared #element unit, no extractor under the root'
    is: { outcome. calls value anySatisfy: [:call | call first or: [call last]] }
    equals: { PBUnit kind: #element root: 's' key: 10 index: nil. false }.
  db run: [:x | x setRootObject: 's' value: ((x getRootObject: 's') remove: 10)].
  c that: 'rc6 test_element_without_precomputed_key_conflicts [' , m key , ']: the retry lands, the index rebuilt equal'
    is: (db newTransactionDo: [:x | | s | s := x getRootObject: 's'.
      { s elements. [(s getIndex: 'e') validate: s elements. true] on: Error do: [:err | err return: err messageText] }])
    equals: #(#(20) true).
  space close].

"The vector-indexed case (R30): A and B write other keys of a root holding an exact and an hnsw index on an
 extractor that records its calls; A's intentions are reapplied over B's root (under the root in the group
 mode) from the vectors its preparation computed: the extractor ran in the caller, never in the round nor
 with the root held, and both indexes hold what a fresh build holds."
PBKeySpec registerExtractor: 'tests.purity_under_root.vec' block: [:e |
  calls swap: [:old | old copyWith: { current value _inRound. PBRootHeld isHeld }].
  e] version: nil.
modes do: [:m |
  space := newSpace value: m key. db := space newDatabase: 'db'.
  db verifyDelta: true.
  current swap: [:old | space].
  db run: [:x | x setRootObject: 'r' value: ((((x newDictionary setAt: 'a' value: (PBTuple withAll: #(1.0 0.0)))
    setAt: 'b' value: (PBTuple withAll: #(0.0 1.0)))
    addIndex: (PBVectorIndex name: 'exact' keySpec: (PBKeySpec extractor: 'tests.purity_under_root.vec') dim: 2
      metric: 'cosine' backend: 'exact' params: nil))
    addIndex: (PBVectorIndex name: 'hnsw' keySpec: (PBKeySpec extractor: 'tests.purity_under_root.vec') dim: 2
      metric: 'l2' backend: 'hnsw' params: nil))].
  a := db newTransaction. b := (peerDb value: space value: db) newTransaction.
  a setRootObject: 'r' value: (((a getRootObject: 'r') setAt: 'a' value: (PBTuple withAll: #(2.0 0.0)))
    setAt: 'n' value: 'not a vector').
  b setRootObject: 'r' value: ((b getRootObject: 'r') setAt: 'b' value: (PBTuple withAll: #(0.0 3.0))).
  b commit.
  learn value: space.
  calls swap: [:old | #()].
  space _traceCommits: true.
  ok := [a commit. true] on: Error do: [:err | err return: err messageText].
  trace := space _commitTrace.
  space _traceCommits: false.
  c that: 'vector-indexed reapplication [' , m key , ']: A commits, reapplied (under the root in the group mode)'
    is: { ok. trace anySatisfy: [:t | t first == #reapplied].
      trace anySatisfy: [:t | t first == #reapplied and: [t last == true]] }
    equals: { true. true. m key ~= 'standalone' }.
  c that: 'vector-indexed reapplication [' , m key , ']: the preparation ran the extractor, never in the round nor under the root'
    is: { calls value notEmpty. calls value anySatisfy: [:call | call first or: [call last]] } equals: #(true false).
  c that: 'vector-indexed reapplication [' , m key , ']: both indexes hold what a build holds'
    is: (db newTransactionDo: [:x | | r | r := x getRootObject: 'r'.
      #('exact' 'hnsw') collect: [:name | | ix | ix := r getIndex: name.
        [ix validate: r elements. { ix totalCount. ix memberCount. ix invalidCount }] on: Error do: [:err | err return: err messageText]]])
    equals: #(#(3 2 1) #(3 2 1)).
  space close].
PBKeySpec unregisterExtractor: 'tests.purity_under_root.vec'.

"The catch-up case (R69): a transaction that only adds an index on an extractor, over three concurrent
 writes: its pre-pass catches the index up, running the extractor there, in the caller; nothing runs in the
 round or under the root."
modes do: [:m |
  space := newSpace value: m key. db := space newDatabase: 'db'.
  db verifyDelta: true.
  current swap: [:old | space].
  db run: [:x | x setRootObject: 'r' value: ((x newDictionary setAt: 'a' value: 11) setAt: 'b' value: 21)].
  a := db newTransaction.
  a setRootObject: 'r' value: ((a getRootObject: 'r')
    addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.purity_under_root.tens'))).
  (peerDb value: space value: db) run: [:x | x setRootObject: 'r' value: ((x getRootObject: 'r') setAt: 'n' value: 45)].
  (peerDb value: space value: db) run: [:x | x setRootObject: 'r' value: ((x getRootObject: 'r') setAt: 'a' value: 12)].
  (peerDb value: space value: db) run: [:x | x setRootObject: 'r' value: ((x getRootObject: 'r') removeAt: 'b')].
  learn value: space.
  calls swap: [:old | #()].
  space _traceCommits: true.
  ok := [a commit. true] on: Error do: [:err | err return: err messageText].
  trace := space _commitTrace.
  space _traceCommits: false.
  c that: 'index catch-up [' , m key , ']: A commits, caught up in the pre-pass with the root not held'
    is: { ok. (trace select: [:t | t first == #catchUp]) collect: [:t | t last] } equals: #(true #(false)).
  c that: 'index catch-up [' , m key , ']: the extractor ran, never in the round nor under the root'
    is: { calls value notEmpty. calls value anySatisfy: [:call | call first or: [call last]] } equals: #(true false).
  c that: 'index catch-up [' , m key , ']: content and index'
    is: (db newTransactionDo: [:x | | coll | coll := x getRootObject: 'r'.
      { content value: coll. [(coll getIndex: 'e') validate: coll elements. true] on: Error do: [:err | err return: err messageText] }])
    equals: { { 'a' -> 12. 'n' -> 45 }. true }.
  space close].
PBKeySpec unregisterExtractor: 'tests.purity_under_root.tens'.

"An attributed commit (phase 5, Task 6; rc6 transactions.py:4683): the attribution was checked when the
 transaction began (its fields are plain values), and the build, with the space root held, makes the
 Attribution record from those fields and writes it in the new DatabaseRoot; it runs no application code. In
 each mode the committed root carries it, and an unattributed commit after it carries none."
modes do: [:m |
  space := newSpace value: m key. db := space newDatabase: 'db'.
  space _traceCommits: true.
  tr := db newTransactionAttributedTo: (PBAttribution fields: { 'agent' -> 'ann'. 'source' -> 'purity' }).
  tr setRootObject: 'r' value: 1.
  ok := [tr commit. true] on: Error do: [:err | err return: err messageText].
  trace := space _commitTrace.
  space _traceCommits: false.
  db run: [:x | x setRootObject: 'r' value: 2].
  c that: 'attributed commit [' , m key , ']: it commits, its Attribution record built with the space root held (traced #attribution)'
    is: { ok. (trace select: [:t | t first == #attribution]) collect: [:t | t last] } equals: #(true #(true)).
  c that: 'attributed commit [' , m key , ']: the committed root carries the attribution, the next none'
    is: { ((db history at: 2) attribution) at: 'agent'. ((db history at: 2) attribution) at: 'source'.
      (db history at: 1) attribution }
    equals: #('ann' 'purity' nil).
  space close].

"The row identity of the set plans (_PBSetPlan keyOf:, plans.st; Union, Intersect, Distinct): an application
 atom is identified by the engine's reads (class identity, its oid by the engine's selector), so nothing is sent
 to it, even with the space root held (P-C; carried from the reviews of Tasks 9 and 10)."
PurityProbed reset.
probed := PurityProbed withAll: { 'n' -> 1 }.
keys := PBRootHeld during: [{ _PBSetPlan keyOf: probed. _PBSetPlan keyOf: probed }].
c that: '_PBSetPlan keyOf: an application atom sends it nothing under the root'
  is: { PurityProbed sends. keys first = keys last. keys first = (PBKeys _oidBytes: probed _oid) } equals: #(#() true true).
PurityProbed reset.
outcome := { PBCollectionScan on: (PBList new extend: { probed. 1 }). PBCollectionScan on: (PBList new extend: { probed. 2 }) }.
PurityProbed reset.
outcome := PBRootHeld during: [| out | out := OrderedCollection new.
  (PBUnion withAll: outcome) do: [:row | out add: row]. out size].
c that: 'a Union over application atoms sends them nothing under the root'
  is: { outcome. PurityProbed sends } equals: #(3 #()).

"The error texts the engine builds under the root (P-C): an atom, alone or nested in a value, is described by
 the engine's reads (its type name and oid), never by its printString. PBKeys _preview: is the text of the
 refusals reached on corrupt data under the root (an index removing an element it does not hold, a bucket
 that is not a tuple); PBCodec _pyRepr: and the conflict key text name a key; _storedElsewhere: is the refusal of
 an atom of another storage met by the save under the root."
PurityProbed reset.
outcome := PBRootHeld during: [{
  PBKeys _preview: probed.
  PBKeys _preview: (PBTuple withAll: { 1. probed }).
  PBCodec _pyRepr: (PBTuple withAll: { probed. 'k' }).
  [probed _storedElsewhere: nil. nil] on: PBUserError do: [:e | e return: e messageText] }].
c that: 'the error texts built under the root name an application atom by type and oid'
  is: (outcome collect: [:text | (text ifNil: ['']) includesSubstring: '<tests.purity_under_root.Probed oid='])
  equals: #(true true true true).
c that: 'the error texts built under the root send nothing to an application atom'
  is: PurityProbed sends equals: #().
"rc6 test_semantic_catalog_merge_runs_no_user_code and test_semantic_catalog_merge_under_the_root_runs_no_user_code
 (test_read_paths.py; phase 5, Task 8): an install of a module whose descriptor overrides element. Its Module item
 is computed at the installModule: call, outside the root; the commit merges the catalog in its pre-pass and, when
 the root changed meanwhile (B commits after the pre-pass, PurityRacedInstall), again under
 the space root (traced #semanticCatalog), from the items computed at the call: the override never runs with the
 root held, and the stored catalog holds the engine's reading of the declaration."
modes do: [:m | | held |
  space := newSpace value: m key. db := space newDatabase: 'db'.
  PurityRecordedModule callsHolder swap: [:old | #()].
  space _traceCommits: true.
  tr := PurityRacedInstall _on: db.
  tr installModule: 'purity_recorded'.
  b := (peerDb value: space value: db) newTransaction.
  b setRootObject: 'unrelated' value: 1.
  tr after: [b commit. learn value: space].
  ok := [tr commit. true] on: Error do: [:err | err return: err messageText].
  trace := space _commitTrace.
  space _traceCommits: false.
  held := ((trace select: [:t | t first == #semanticCatalog]) collect: [:t | t last]) asArray.
  c that: 'rc6 test_semantic_catalog_merge_runs_no_user_code [' , m key , ']: the override ran at the call, never with the root held'
    is: { ok. PurityRecordingField calls notEmpty. PurityRecordingField calls includes: true } equals: #(true true false).
  c that: 'rc6 test_semantic_catalog_merge_under_the_root_runs_no_user_code [' , m key , ']: merged again under the root, the stored catalog the engine''s reading'
    is: { held includes: true. held includes: false.
      db newTransactionDo: [:x | ((((PBCatalogModel fromAtoms: x) at: 'entities') at: 'purity.Note') at: 'attributes') first at: 'name'] }
    equals: #(true true 'text').
  space close].
"The user code of the semantic layer's writes (phase 5, Task 11, decision P5-38 (d); rc6
 test_user_code_entry_points_refuse_to_run_with_the_space_root_held, its intent and rule halves): an intent, invoked
 through the session or through a version, and the evaluation of an invariant or a rule (PBConstraints
 evaluateRule:..., checkInvariants:...) refuse to run with the space root held, before anything runs; the same intent
 outside the root runs. In the three modes (Task 11 fix round 1): the confirmed order's commit, whose invariant
 checks run before the round, commits in each."
modes do: [:m |
space := newSpace value: m key.
[| order tx refused |
 db := space newDatabase: 'db'.
 db run: [:t | t installModule: 'acme_sales'].
 order := db run: [:t | | ss company bob |
   ss := t semanticSession.
   company := ss create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
   bob := ss create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> 100. 'company' -> company }.
   (ss create: 'acme.sales.Order' with: { 'number' -> 1. 'company' -> company. 'customer' -> bob }) entity].
 tx := db newTransaction.
 refused := [:aBlock | PBRootHeld during: [[aBlock value. 'no error']
   on: PBUnexpectedError do: [:e | e return: (e messageText includesSubstring: 'space root held')]]].
 c that: 'an intent invoked through the session, through a version, and a rule''s evaluation refuse to run with the space root held [' , m key , ']'
   is: {
     refused value: [tx semanticSession invoke: 'confirm' on: order with: (PBCall selector: #value arguments: #())].
     refused value: [| v | v := (PBEntityReader on: tx semanticSession) versionAt: order name. v confirm value].
     refused value: [PBConstraints evaluateRule: nil record: nil reader: nil what: 'The rule ''r'''] }
   equals: #(true true true).
 c that: 'nothing ran under the root: the order is still open, confirm runs outside it, and its commit checks the enforced invariants outside the root [' , m key , ']'
   is: { ((PBEntityReader on: tx semanticSession) versionAt: order name) state.
     (tx semanticSession invoke: 'confirm' on: order with: (PBCall selector: #value arguments: #())) state.
     [tx commit. true] on: PBUnexpectedError do: [:e | e return: e messageText].
     ((PBEntityReader on: db newTransaction semanticSession) versionAt: order name) state }
   equals: #('open' 'confirmed' true 'confirmed')]
  ensure: [space close]].
"The acceptance policy (phase 5, Task 13; rc6 test_user_code_entry_points_refuse_to_run_with_the_space_root_held, its
 run_accept_policy half, and test_the_acceptance_policy_refuses_to_run_with_the_space_root_held, D74): user code, so
 PBStatements runAcceptPolicy:statement:attribution:, its one entry point, refuses to run with the space root held,
 before the policy runs; outside the root the same policy runs and its answer decides."
[:calls | | refusedText |
 refusedText := PBRootHeld during: [[PBStatements runAcceptPolicy: [:st :at | calls swap: [:old | old + 1]. true]
     statement: PBItemMap new attribution: nil. 'no error']
   on: PBUnexpectedError do: [:e | e return: e messageText]].
 c that: 'the acceptance policy refuses to run with the space root held, with rc6''s text, and the policy never ran'
   is: { refusedText. calls value }
   equals: { 'The acceptance policy was reached with the space root held: no user code runs there (P-C); this is a defect of proto_db, please report it'. 0 }.
 c that: 'outside the root the policy runs: true accepts, anything else refuses with rc6''s text'
   is: { [PBStatements runAcceptPolicy: [:st :at | calls swap: [:old | old + 1]. true] statement: PBItemMap new
       attribution: nil. 'accepted'] on: PBValidationError do: [:e | e return: e messageText].
     [PBStatements runAcceptPolicy: [:st :at | 1] statement: PBItemMap new attribution: nil. 'accepted']
       on: PBValidationError do: [:e | e return: e messageText].
     calls value }
   equals: #('accepted' 'the acceptance policy refuses this statement' 1)] value: (Atom on: 0).
c report
] ensure: [base deleteAll].
