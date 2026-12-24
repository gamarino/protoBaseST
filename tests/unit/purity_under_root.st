"EXPECT: ok 36"
"No user code under the space root (phase 4, Task 13; proto_db v2.0.0rc6 spec P-C, R24, R49, section 12 item
 3; ported from tests/unit/test_no_user_code_under_lock.py).

 A key extractor (PurityRecorder) records, at every call, whether the commit's round is running
 (space _inRound) and whether the space root is held (PBRootHeld isHeld). Each case runs an explicit
 interleaving -- open A, open B, B writes another unit of the same indexed root and commits, A commits --
 so A's intentions are reapplied over a changed current root (the commit trace shows #reapplied, under the
 root in the group mode): the
 extractor must have run (the preparation computed A's keys in the caller, R24) and never inside the round
 nor with the root held. The reapplied index must hold exactly what a fresh build over the final elements
 holds. Every case runs standalone (PBObjectSpace) and in the group mode (PurityGroupSpace: a filler commit
 first in every round, so A's commit is decided by the diff and reapplied under the root).
 protoBaseST's RepeatedKeysDictionary is no mergeable collection (P4-10): its rc6 case has no counterpart.
 test_element_without_precomputed_key_conflicts is Task 14's (A-3); test_user_code_entry_points_refuse_to_run
 _with_the_space_root_held asserts the semantic layer's entry points (phase 5) and its extractor half is in
 tests/unit/extractor_purity.st.
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function."
Import from: 'protobase'.
Import from: '_check'.

"=== the group mode ==="
PBObjectSpace subclass: #PurityGroupSpace instanceVariableNames: 'fillers'.
PurityGroupSpace >> _newRunner
  fillers := Atom on: 0.
  ^ PBRoundRunner space: self publisher: (PurityGroupPublisher space: self).
PurityGroupSpace >> _nextFiller
  | n |
  fillers swap: [:old | n := old + 1. n].
  ^ n.
PBPublisher subclass: #PurityGroupPublisher.
PurityGroupPublisher >> publishGroup: entries
  | filler results |
  (entries anySatisfy: [:e | e transaction notNil]) ifFalse: [^ super publishGroup: entries].
  filler := (space openDatabase: 'filler') newTransaction.
  filler setRootObject: 'n' value: space _nextFiller.
  filler _commitThrough: [:entry |
    results := super publishGroup: { entry } , entries.
    (results first == true or: [results first == #locked]) ifFalse: [
      ^ (Array new: entries size) atAllPut: (PBUnexpectedError new messageText:
        'group mode: the filler commit did not land (' , results first printString , ')'); yourself]].
  ^ results allButFirst.

"=== a simulated regression: the build calls an extractor with the space root held ==="
PBTransaction subclass: #RegressedTransaction.
RegressedTransaction >> _buildOn: aRootRecord stamp: aStampOrNil candidate: aCandidateOrNil
  PBRootHeld isHeld ifFalse: [^ self error: 'the build ran without the space root held'].
  (PBKeySpec extractor: 'tests.purity_under_root.guard') extract: 'under the root'.
  ^ super _buildOn: aRootRecord stamp: aStampOrNil candidate: aCandidateOrNil.

| c base n newSpace modes space db calls current cases tr a b trace content ok guard |
c := Check new.
base := FileSystem temp / ('pbst-purity-under-root-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
n := Atom on: 0.
modes := { 'standalone' -> [:dir | PBObjectSpace storage: (PBFileStorage path: dir pathString)].
  'group' -> [:dir | | s | s := PurityGroupSpace storage: (PBFileStorage path: dir pathString).
    s newDatabase: 'filler'. s] }.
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
    m key = 'group' ifTrue: [db verifyDelta: true].
    current swap: [:old | space].
    db run: [:x | x setRootObject: 'r' value: (((case at: 2) value: x)
      addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.purity_under_root.tens')))].
    a := db newTransaction. b := db newTransaction.
    a setRootObject: 'r' value: ((case at: 3) value: (a getRootObject: 'r')).
    b setRootObject: 'r' value: ((case at: 4) value: (b getRootObject: 'r')).
    b commit.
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
      equals: { true. true. m key = 'group' }.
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
PBKeySpec unregisterExtractor: 'tests.purity_under_root.tens'.
c report.
