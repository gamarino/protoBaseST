"EXPECT: ok 95"
"Indexes under the precondition model (phase 4, Task 13; proto_db v2.0.0rc6 spec section 7, R24-R26, R28,
 R29, R34, R49, B4, B5, B8; ported from tests/unit/test_precondition_indexes.py, with the rows of
 test_precondition_list.py, test_dictionary.py, test_hash_dictionary.py, test_set.py, test_counted_set.py,
 test_collection_base.py and test_collection_contract.py that need indexed reapplication).

 Explicit interleavings only: open A, open B, B commits, A commits. The transaction cases run in two modes:
 standalone (PBObjectSpace) and group (IdxGroupSpace: a filler commit first in every round, so each commit of
 the test is decided by the diff R0 -> R1 under the root and reapplied there, rc6 tests/support/modes.py).

 What is checked:
  - R25: a linked write with intentions records #indexDefs, expecting the base's index definitions: a
    concurrent addIndex: or removeIndex: conflicts on it; R26: an index change takes the whole collection;
  - R24, R49: the keys of every element a write's intentions touch are computed in the caller (prepared);
    the reapplication takes them from there and runs no extractor;
  - R28, B4: an equality lookup through the planner records the #indexGroup unit of each key it looks up
    (expecting the base's group, R18), and #indexDefs; a lookup no index answers records #whole;
  - B5: indexNames records #indexDefs only, getIndex: the #whole unit too;
  - B8: a collection whose base holds a format-3 index takes the whole collection, its index rebuilt in the
    preparation (outside the root);
  - the collection rows: _reappliedOn: keeps every index equal to its content (RecordingIndex, an index
    double that records its hooks: rc6 tests/support/recording_index.py), and the intention contract over
    every mergeable class with two indexes attached (rc6 tests/contracts/collection_contract.py).
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function."
Import from: 'protobase'.
Import from: '_check'.

"=== the group mode ==="
PBObjectSpace subclass: #IdxGroupSpace instanceVariableNames: 'fillers'.
IdxGroupSpace >> _newRunner
  fillers := Atom on: 0.
  ^ PBRoundRunner space: self publisher: (IdxGroupPublisher space: self).
IdxGroupSpace >> _nextFiller
  | n |
  fillers swap: [:old | n := old + 1. n].
  ^ n.
PBPublisher subclass: #IdxGroupPublisher.
IdxGroupPublisher >> publishGroup: entries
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

"=== RecordingIndex (rc6 tests/support/recording_index.py) ===
 An index double: every hook answers a new index whose events are the receiver's plus one: { 'build'.
 elements }, { 'add'. e }, { 'remove'. e }, { 'replace'. old. new }. build: keeps the receiver's events (a
 collection that forgets empty would show a stale index)."
PBIndex subclass: #RecordingIndex.
RecordingIndex class >> typeName
  ^ 'tests.precondition_indexes.RecordingIndex'.
RecordingIndex class >> requiredFields
  ^ #('name' 'key_spec' 'events').
RecordingIndex class >> persistedFields
  ^ #('name' 'key_spec' 'events').
RecordingIndex class >> named: aName
  ^ self named: aName events: #().
RecordingIndex class >> named: aName events: anArray
  ^ self _unsavedWithState: (PBFrozenDict withAssociations: {
    'name' -> aName. 'key_spec' -> PBKeySpec element asData. 'events' -> (PBTuple withAll: anArray) }).
RecordingIndex >> events
  ^ (self _stateAt: 'events') asArray.
RecordingIndex >> _plus: anEvent
  ^ RecordingIndex named: self name events: (self events copyWith: (PBTuple withAll: anEvent)).
RecordingIndex >> hasMemberTokens
  ^ true.
RecordingIndex >> empty
  ^ RecordingIndex named: self name.
RecordingIndex >> build: aCollection
  | out |
  out := OrderedCollection new.
  aCollection do: [:each | out addLast: each].
  ^ self _plus: { 'build'. PBTuple withAll: out asArray }.
RecordingIndex >> withAdded: anElement
  ^ self _plus: { 'add'. anElement }.
RecordingIndex >> withRemoved: anElement
  ^ self _plus: { 'remove'. anElement }.
RecordingIndex >> withReplaced: anOld with: aNew
  ^ self _plus: { 'replace'. anOld. aNew }.
RecordingIndex >> validate: aCollection
  ^ self.
"The events after those of anOlder, a prefix of this index's history (rc6 events_since)."
RecordingIndex >> eventsSince: anOlder
  | old |
  old := anOlder events.
  (self events copyFrom: 1 to: old size) = old ifFalse: [^ self error: 'index history was rewritten'].
  ^ self events copyFrom: old size + 1 to: self events size.
"The multiset (order key of the element -> count) the index believes is in the collection (rc6 live); nil
 when a remove or replace names an element it does not hold (a stale index)."
RecordingIndex >> live
  | live take |
  live := Dictionary new.
  take := [:e | | k | k := PBKeys orderKey: e. (live at: k ifAbsent: [0]) > 0 ifFalse: [^ nil].
    live at: k put: (live at: k) - 1. (live at: k) = 0 ifTrue: [live removeKey: k]].
  self events do: [:ev |
    (ev at: 1) = 'build' ifTrue: [(ev at: 2) do: [:e | | k | k := PBKeys orderKey: e. live at: k put: (live at: k ifAbsent: [0]) + 1]].
    (ev at: 1) = 'add' ifTrue: [| k | k := PBKeys orderKey: (ev at: 2). live at: k put: (live at: k ifAbsent: [0]) + 1].
    (ev at: 1) = 'remove' ifTrue: [take value: (ev at: 2)].
    (ev at: 1) = 'replace' ifTrue: [| k | take value: (ev at: 2). k := PBKeys orderKey: (ev at: 3).
      live at: k put: (live at: k ifAbsent: [0]) + 1]].
  ^ live.
RecordingIndex >> _explained
  ^ { 'index' -> self name. 'kind' -> 'RecordingIndex' }.
PBTypeRegistry register: RecordingIndex.

| c base n newSpace modes mode space db whole defs group seed content lookup a b e tr d idx plain counter
  calls extractor build stale outcome multiset snapshot mine theirs merged rng stored model factories factory
  mutate serial ok count names live expectedLive elementsOf kinds events |
c := Check new.
base := FileSystem temp / ('pbst-precondition-indexes-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
n := Atom on: 0.
whole := [:r | PBUnit kind: #whole root: r key: nil index: nil].
defs := [:r | PBUnit kind: #indexDefs root: r key: nil index: nil].
group := [:r :i :k | PBUnit kind: #indexGroup root: r key: k index: i].
"seed: the root d, a Dictionary of the pairs, with anIndexOrNil added after them."
seed := [:aDb :anIndexOrNil :pairs | aDb newTransactionDo: [:x | | dict |
  dict := x newDictionary.
  pairs do: [:p | dict := dict setAt: p key value: p value].
  anIndexOrNil isNil ifFalse: [dict := dict addIndex: anIndexOrNil].
  x setRootObject: 'd' value: dict]].
content := [:aDb | aDb newTransactionDo: [:x | | out |
  out := OrderedCollection new.
  (x getRootObject: 'd') keysAndValuesDo: [:k :v | out add: k -> v].
  out asArray sort: [:p :q | p key <= q key]]].
"The sorted elements an equality lookup of the values answers, planned on aCollection (rc6 lookup)."
lookup := [:aCollection :vals |
  ((PBPlanner plan: aCollection
      where: (vals size = 1 ifTrue: [PBTerm path: nil op: '==' value: vals first] ifFalse: [PBTerm path: nil op: 'in' value: vals])
      orderBy: nil limit: nil offset: 0) execute asArray) sort: [:x :y | x <= y]].
"The unit of the conflict aBlock's commit signals, or nil."
e := [:aBlock | [aBlock value. nil] on: PBConflictError do: [:err | err return: err unit]].
modes := { 'standalone' -> [:dir | PBObjectSpace storage: (PBFileStorage path: dir pathString)].
  'group' -> [:dir | | s | s := IdxGroupSpace storage: (PBFileStorage path: dir pathString).
    s newDatabase: 'filler'. s] }.
newSpace := [:aMode | | i | n swap: [:old | i := old + 1. i].
  (modes detect: [:m | m key = aMode]) value value: base / (aMode , '-' , i printString)].

modes do: [:m |
  mode := m key.

  "--- test_concurrent_add_index_conflicts_with_write ---"
  space := newSpace value: mode. db := space newDatabase: 'db'.
  db verifyDelta: true.
  seed value: db value: nil value: { 'a' -> 1. 'b' -> 2 }.
  a := db newTransaction. b := db newTransaction.
  a setRootObject: 'd' value: ((a getRootObject: 'd') setAt: 'a' value: 5).
  b setRootObject: 'd' value: ((b getRootObject: 'd') addIndex: (PBEqualityIndex name: 'e' keySpec: PBKeySpec element)).
  b commit.
  c that: 'rc6 test_concurrent_add_index_conflicts_with_write [' , mode , ']: a write conflicts on #indexDefs with a concurrent addIndex:'
    is: (e value: [a commit]) equals: (defs value: 'd').
  db run: [:x | x setRootObject: 'd' value: ((x getRootObject: 'd') setAt: 'a' value: 5)].
  c that: 'rc6 test_concurrent_add_index_conflicts_with_write [' , mode , ']: the retry maintains the index'
    is: (db newTransactionDo: [:x | | dd | dd := x getRootObject: 'd'.
      { lookup value: dd value: #(5). [(dd getIndex: 'e') validate: dd elements. true] on: Error do: [:err | err return: err messageText] }])
    equals: #(#(5) true).
  a := db newTransaction. b := db newTransaction.
  d := a getRootObject: 'd'.
  (d getAt: 'a') = 5 ifFalse: [c that: 'the read' is: (d getAt: 'a') equals: 5].
  a setRootObject: 'd' value: (d addIndex: (PBRangeIndex name: 'r' keySpec: PBKeySpec element)).
  b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'c' value: 3).
  b commit.
  c that: 'rc6 test_concurrent_add_index_conflicts_with_write [' , mode , ']: an index change that read the collection conflicts on #whole'
    is: (e value: [a commit]) equals: (whole value: 'd').
  a := db newTransaction. b := db newTransaction.
  a setRootObject: 'd' value: ((a getRootObject: 'd') setAt: 'z' value: 9).
  b setRootObject: 'd' value: ((b getRootObject: 'd') removeIndex: 'e').
  b commit.
  c that: 'rc6 test_concurrent_add_index_conflicts_with_write [' , mode , ']: a write conflicts with a concurrent removeIndex:'
    is: (e value: [a commit]) equals: (defs value: 'd').
  a := db newTransaction. b := db newTransaction.
  a setRootObject: 'd' value: ((a getRootObject: 'd') setAt: 'y' value: 8).
  b setRootObject: 'd' value: ((b getRootObject: 'd') addIndex: (PBEqualityIndex name: 'f' keySpec: PBKeySpec element)).
  b commit.
  c that: 'the #indexDefs conflict text is rc6''s [' , mode , ']'
    is: ([a commit. nil] on: PBConflictError do: [:err | err return: err messageText])
    equals: 'The index definitions of root ''d'' of database ''db'' was changed by a concurrent commit (unit INDEX_DEFS)'.
  space close.

  "--- test_write_records_index_definitions_and_composes_with_other_keys ---"
  space := newSpace value: mode. db := space newDatabase: 'db'.
  db verifyDelta: true.
  seed value: db value: (PBEqualityIndex name: 'e' keySpec: PBKeySpec element) value: { 'a' -> 1. 'b' -> 2 }.
  a := db newTransaction. b := db newTransaction.
  a setRootObject: 'd' value: ((a getRootObject: 'd') setAt: 'a' value: 7).
  b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'b' value: 7).
  b commit.
  c that: 'rc6 test_write_records_index_definitions_and_composes_with_other_keys [' , mode , ']: A commits'
    is: ([a commit. nil] on: Error do: [:err | err return: err messageText]) equals: nil.
  c that: 'rc6 test_write_records_index_definitions_and_composes_with_other_keys [' , mode , ']: #indexDefs recorded'
    is: (a _readLog includes: (defs value: 'd')) equals: true.
  c that: 'rc6 test_write_records_index_definitions_and_composes_with_other_keys [' , mode , ']: content and index'
    is: { content value: db. db newTransactionDo: [:x | | dd | dd := x getRootObject: 'd'.
      { lookup value: dd value: #(7). lookup value: dd value: #(1). lookup value: dd value: #(2) }] }
    equals: { { 'a' -> 7. 'b' -> 7 }. #(#(7 7) #() #()) }.
  space close.

  "--- test_equality_lookup_conflicts_only_same_group ---"
  space := newSpace value: mode. db := space newDatabase: 'db'.
  db verifyDelta: true.
  seed value: db value: (PBEqualityIndex name: 'e' keySpec: PBKeySpec element) value: { 'a' -> 5. 'b' -> 6 }.
  a := db newTransaction. b := db newTransaction.
  c that: 'rc6 test_equality_lookup_conflicts_only_same_group [' , mode , ']: the lookup records its group, not #whole'
    is: { lookup value: (a getRootObject: 'd') value: #(5). a _readLog includes: (group value: 'd' value: 'e' value: 5).
      a _readLog includes: (whole value: 'd'). a _readLog includes: (defs value: 'd') }
    equals: #(#(5) true false true).
  a setRootObject: 'other' value: (a newObject: { 'n' -> 1 }).
  b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'c' value: 7).
  b commit.
  c that: 'rc6 test_equality_lookup_conflicts_only_same_group [' , mode , ']: a change in another group composes'
    is: (e value: [a commit]) equals: nil.
  a := db newTransaction. b := db newTransaction.
  lookup value: (a getRootObject: 'd') value: #(5).
  a setRootObject: 'other' value: (a newObject: { 'n' -> 2 }).
  b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'z' value: 5).
  b commit.
  [a commit] on: PBConflictError do: [:err | outcome := err. err return: nil].
  c that: 'rc6 test_equality_lookup_conflicts_only_same_group [' , mode , ']: a change in the same group conflicts, naming it'
    is: outcome unit equals: (group value: 'd' value: 'e' value: 5).
  c that: 'the #indexGroup conflict text is rc6''s [' , mode , ']'
    is: outcome messageText
    equals: 'The group of key 5 in index ''e'' of root ''d'' of database ''db'' was changed by a concurrent commit (unit INDEX_GROUP)'.
  a := db newTransaction. b := db newTransaction.
  c that: 'rc6 test_equality_lookup_conflicts_only_same_group [' , mode , ']: an absent group is recorded'
    is: { lookup value: (a getRootObject: 'd') value: #(8 9). a _readLog includes: (group value: 'd' value: 'e' value: 8).
      a _readLog includes: (group value: 'd' value: 'e' value: 9) }
    equals: #(#() true true).
  a setRootObject: 'other' value: (a newObject: { 'n' -> 3 }).
  b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'y' value: 9).
  b commit.
  c that: 'rc6 test_equality_lookup_conflicts_only_same_group [' , mode , ']: a later insert under an absent key conflicts'
    is: (e value: [a commit]) equals: (group value: 'd' value: 'e' value: 9).
  space close.

  "--- test_lookup_on_a_written_version_expects_the_base_group ---"
  space := newSpace value: mode. db := space newDatabase: 'db'.
  db verifyDelta: true.
  seed value: db value: (PBEqualityIndex name: 'e' keySpec: PBKeySpec element) value: { 'a' -> 5 }.
  a := db newTransaction. b := db newTransaction.
  d := (a getRootObject: 'd') setAt: 'n' value: 5.
  c that: 'rc6 test_lookup_on_a_written_version_expects_the_base_group [' , mode , ']: the lookup sees the own write'
    is: (lookup value: d value: #(5)) equals: #(5 5).
  a setRootObject: 'd' value: d.
  b setRootObject: 'd' value: ((b getRootObject: 'd') removeAt: 'a').
  b commit.
  c that: 'rc6 test_lookup_on_a_written_version_expects_the_base_group [' , mode , ']'
    is: (e value: [a commit]) equals: (group value: 'd' value: 'e' value: 5).
  space close.

  "--- test_range_index_eq_lookup_records_group ---"
  space := newSpace value: mode. db := space newDatabase: 'db'.
  seed value: db value: (PBRangeIndex name: 'r' keySpec: PBKeySpec element) value: { 'a' -> 5. 'b' -> 6 }.
  tr := db newTransaction.
  c that: 'rc6 test_range_index_eq_lookup_records_group [' , mode , ']: == on a range index records its group and #indexDefs'
    is: { lookup value: (tr getRootObject: 'd') value: #(5). tr _readLog includes: (group value: 'd' value: 'r' value: 5).
      tr _readLog includes: (whole value: 'd'). tr _readLog includes: (defs value: 'd') }
    equals: #(#(5) true false true).
  c that: 'rc6 test_range_index_eq_lookup_records_group [' , mode , ']: a range scan reads the range it scanned (R68), not the whole collection'
    is: { (PBPlanner plan: (tr getRootObject: 'd') where: (PBTerm path: nil op: '>' value: 5) orderBy: nil limit: nil offset: 0)
        execute asArray.
      tr _readLog includes: (whole value: 'd'). tr _readLog ranges collect: [:each | { each root. each index }] }
    equals: { #(6). false. { { 'd'. 'r' } } }.
  tr abort.
  tr := db newTransaction.
  c that: 'rc6 test_range_index_eq_lookup_records_group [' , mode , ']: a scan reads the whole collection'
    is: { ((PBPlanner plan: (tr getRootObject: 'd') where: nil orderBy: nil limit: nil offset: 0) execute asArray sort: [:x :y | x <= y]).
      tr _readLog includes: (whole value: 'd') }
    equals: #(#(5 6) true).
  tr abort.

  "--- test_unindexed_lookup_records_whole ---"
  seed value: db value: nil value: { 'a' -> 5. 'b' -> 6 }.
  tr := db newTransaction.
  c that: 'rc6 test_unindexed_lookup_records_whole [' , mode , ']'
    is: { lookup value: (tr getRootObject: 'd') value: #(5). tr _readLog includes: (whole value: 'd') } equals: #(#(5) true).
  tr abort.
  space close.

  "--- test_get_index_records_whole (the brief: indexNames records #indexDefs; getIndex: #whole and #indexDefs) ---"
  space := newSpace value: mode. db := space newDatabase: 'db'.
  db verifyDelta: true.
  seed value: db value: (PBEqualityIndex name: 'e' keySpec: PBKeySpec element) value: { 'a' -> 5 }.
  tr := db newTransaction.
  d := tr getRootObject: 'd'.
  c that: 'rc6 test_get_index_records_whole [' , mode , ']: indexNames records #indexDefs only'
    is: { d indexNames. tr _readLog includes: (defs value: 'd'). tr _readLog includes: (whole value: 'd') }
    equals: #(#('e') true false).
  tr abort.
  tr := db newTransaction.
  d := tr getRootObject: 'd'.
  c that: 'rc6 test_get_index_records_whole [' , mode , ']: getIndex: records #whole and #indexDefs'
    is: { (d getIndex: 'e') notNil. tr _readLog includes: (whole value: 'd'). tr _readLog includes: (defs value: 'd') }
    equals: #(true true true).
  tr abort.
  a := db newTransaction. b := db newTransaction.
  (a getRootObject: 'd') getIndex: 'e'.
  a setRootObject: 'other' value: (a newObject: { 'n' -> 1 }).
  b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'q' value: 1).
  b commit.
  c that: 'rc6 test_get_index_records_whole [' , mode , ']: a concurrent write conflicts on #whole'
    is: (e value: [a commit]) equals: (whole value: 'd').
  space close.

  "--- test_stale_format3_index_rebuilt_in_preparation (B8) ---"
  calls := Atom on: #().
  PBKeySpec registerExtractor: 'tests.precondition_indexes.b8' block: [:x |
    calls swap: [:old | old copyWith: PBRootHeld isHeld]. x] version: nil.
  space := newSpace value: mode. db := space newDatabase: 'db'.
  build := [db newTransactionDo: [:x | | dd stale |
    dd := ((x newDictionary setAt: 'a' value: 1) setAt: 'b' value: 2)
      addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.precondition_indexes.b8')).
    stale := (dd _indexes get: 'e') _with: { 'member_tokens' -> 0 }.
    x setRootObject: 'd' value: (dd _versionWith: { 'indexes' -> ((dd _indexes without: 'e') withIndex: stale) })]].
  build value.
  c that: 'rc6 test_stale_format3_index_rebuilt_in_preparation [' , mode , ']: the stored index is stale'
    is: (db newTransactionDo: [:x | ((x getRootObject: 'd') getIndex: 'e') hasMemberTokens]) equals: false.
  a := db newTransaction. b := db newTransaction.
  a setRootObject: 'd' value: ((a getRootObject: 'd') removeAt: 'b').
  b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'c' value: 3).
  b commit.
  c that: 'rc6 test_stale_format3_index_rebuilt_in_preparation [' , mode , ']: the stale index makes A take the whole collection'
    is: { e value: [a commit]. calls value includes: true } equals: { whole value: 'd'. false }.
  build value.
  calls swap: [:old | #()].
  a := db newTransaction.
  a setRootObject: 'd' value: ((a getRootObject: 'd') removeAt: 'zz').
  c that: 'rc6 test_stale_format3_index_rebuilt_in_preparation [' , mode , ']: alone, the write publishes its version'
    is: { e value: [a commit]. a _readLog includes: (whole value: 'd'). calls value notEmpty. calls value includes: true }
    equals: #(nil true true false).
  c that: 'rc6 test_stale_format3_index_rebuilt_in_preparation [' , mode , ']: the index was rebuilt in the preparation'
    is: (db newTransactionDo: [:x | | dd ix | dd := x getRootObject: 'd'. ix := dd getIndex: 'e'.
      { ix hasMemberTokens. [ix validate: dd elements. true] on: Error do: [:err | err return: err messageText] }])
    equals: #(true true).
  PBKeySpec unregisterExtractor: 'tests.precondition_indexes.b8'.
  space close.

  "--- test_precondition_list.py test_reapplication_keeps_indexes_in_step ---"
  space := newSpace value: mode. db := space newDatabase: 'db'.
  db verifyDelta: true.
  db newTransactionDo: [:x | x setRootObject: 'l' value: ((x newList addIndex: (PBEqualityIndex name: 'by_v' keySpec: (PBKeySpec path: 'v')))
    extend: { x newObject: { 'v' -> 1 }. x newObject: { 'v' -> 2 } })].
  a := db newTransaction. b := db newTransaction.
  a setRootObject: 'l' value: (((a getRootObject: 'l') appendLast: (a newObject: { 'v' -> 3 })) setAt: 0 value: (a newObject: { 'v' -> 9 })).
  b setRootObject: 'l' value: ((b getRootObject: 'l') appendLast: (b newObject: { 'v' -> 4 })).
  b commit.
  c that: 'rc6 test_reapplication_keeps_indexes_in_step [' , mode , ']'
    is: ([a commit. db newTransactionDo: [:x | | l | l := x getRootObject: 'l'.
      { l elements collect: [:o | o at: 'v']. [(l getIndex: 'by_v') validate: l elements. true] on: Error do: [:err | err return: err messageText] }]]
      on: Error do: [:err | err return: err messageText])
    equals: #(#(9 2 4 3) true).
  space close.

  "--- read paths of a public PBCollectionScan (fix round 1 of Task 13, review I1; Task 15): a scan built with
   PBCollectionScan on: over a linked version, windowed through PBLimit (by rank, no do:), records what it
   reads: a PBDictionary window the range from its first key to the window's last one (rc6 _scan_window,
   _record_window, R68), a PBList window and exactRows #whole (rc6 _scan_window and exact_rows read count); a
   concurrent change of a key the window read conflicts. One case per seekable class and per path. ---"
  space := newSpace value: mode. db := space newDatabase: 'db'.
  db verifyDelta: true.
  db newTransactionDo: [:x | x setRootObject: 'd' value: ((x newDictionary setAt: 'a' value: 1) setAt: 'b' value: 2).
    x setRootObject: 'l' value: (x newList extend: #(1 2))].
  { { 'd'. [:x | x setRootObject: 'd' value: ((x getRootObject: 'd') setAt: 'a' value: 9)] }.
    { 'l'. [:x | x setRootObject: 'l' value: ((x getRootObject: 'l') setAt: 0 value: 9)] } } do: [:row |
    { 'execute' -> [:plan | plan execute asArray]. 'exactRows' -> [:plan | plan exactRows] } do: [:path | | read |
      a := db newTransaction.
      read := path value value: (PBLimit source: (PBCollectionScan on: (a getRootObject: row first)) limit: 1 offset: 0).
      a setRootObject: 'w' value: (PBTuple withAll: { read }).
      db newTransactionDo: [:x | (row at: 2) value: x].
      (row first = 'd' and: [path key = 'execute'])
        ifTrue: [
          c that: 'a windowed PBCollectionScan on: over a linked d records the range to its last key (execute) [' , mode , ']'
            is: (e value: [a commit]) equals: (PBKeyRange root: 'd' index: nil low: nil high: (PBKeys orderKey: 'a')
              lowInclusive: true highInclusive: true) unit]
        ifFalse: [
          c that: 'a windowed PBCollectionScan on: over a linked ' , row first , ' records #whole (' , path key , ') [' , mode , ']'
            is: (e value: [a commit]) equals: (whole value: row first)].
      db newTransactionDo: [:x | (row at: 2) value: x]]].
  space close.

  "--- B7, R30 (Task 14): vector indexes ---
   test_ivf_flat_write_takes_whole_collection: an ivf_flat index files an element under the current centroids
   and may retrain on an add, so it is never maintained under the space root: a write to a collection holding
   one takes the whole collection."
  space := newSpace value: mode. db := space newDatabase: 'db'.
  db verifyDelta: true.
  db run: [:x | | dd |
    dd := x newDictionary.
    0 to: 5 do: [:i | dd := dd setAt: 'k' , i printString value: (PBTuple withAll: { i asFloat. 1.0 })].
    x setRootObject: 'd' value: (dd addIndex: (PBVectorIndex name: 'v' keySpec: PBKeySpec element dim: 2 metric: 'l2'
      backend: 'ivf_flat' params: (Dictionary new at: 'nlist' put: 2; yourself)))].
  a := db newTransaction. b := db newTransaction.
  a setRootObject: 'd' value: ((a getRootObject: 'd') setAt: 'n' value: (PBTuple withAll: #(9.0 1.0))).
  b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'm' value: (PBTuple withAll: #(8.0 1.0))).
  b commit.
  c that: 'rc6 test_ivf_flat_write_takes_whole_collection [' , mode , ']: the write conflicts on #whole'
    is: { e value: [a commit]. a _readLog includes: (whole value: 'd') } equals: { whole value: 'd'. true }.
  db run: [:x | x setRootObject: 'd' value: ((x getRootObject: 'd') setAt: 'n' value: (PBTuple withAll: #(9.0 1.0)))].
  c that: 'rc6 test_ivf_flat_write_takes_whole_collection [' , mode , ']: the retry lands, the index validates'
    is: (db newTransactionDo: [:x | | dd | dd := x getRootObject: 'd'.
      { dd size. [(dd getIndex: 'v') validate: dd elements. true] on: Error do: [:err | err return: err messageText] }])
    equals: #(8 true).
  space close.

  "test_hnsw_and_exact_reapply_from_vector: exact and hnsw file an element by its vector alone, so a write is
   reapplied over a concurrent one from the vectors its preparation computed (R30): the extractor ran in the
   caller, never in the round nor with the space root held, and #whole is not recorded."
  #('exact' 'hnsw') do: [:backend |
    calls := Atom on: #().
    PBKeySpec registerExtractor: 'tests.precondition_indexes.vec' block: [:x |
      calls swap: [:old | old copyWith: { space _inRound. PBRootHeld isHeld }]. x] version: nil.
    space := newSpace value: mode. db := space newDatabase: 'db'.
    db verifyDelta: true.
    db run: [:x | x setRootObject: 'd' value: (((x newDictionary setAt: 'a' value: (PBTuple withAll: #(1.0 0.0)))
      setAt: 'b' value: (PBTuple withAll: #(0.0 1.0)))
      addIndex: (PBVectorIndex name: 'v' keySpec: (PBKeySpec extractor: 'tests.precondition_indexes.vec') dim: 2 metric: 'cosine'
        backend: backend params: nil))].
    a := db newTransaction. b := db newTransaction.
    a setRootObject: 'd' value: (((a getRootObject: 'd') setAt: 'a' value: (PBTuple withAll: #(2.0 0.0)))
      setAt: 'n' value: (PBTuple withAll: #(1.0 1.0))).
    b setRootObject: 'd' value: (((b getRootObject: 'd') setAt: 'b' value: (PBTuple withAll: #(0.0 3.0)))
      setAt: 'm' value: 'not a vector').
    b commit.
    calls swap: [:old | #()].
    c that: 'rc6 test_hnsw_and_exact_reapply_from_vector[' , backend , '] [' , mode , ']: reapplied over B, the extractor never under the root'
      is: { e value: [a commit]. calls value notEmpty. calls value anySatisfy: [:call | call first or: [call last]].
        a _readLog includes: (whole value: 'd') }
      equals: #(nil true false false).
    c that: 'rc6 test_hnsw_and_exact_reapply_from_vector[' , backend , '] [' , mode , ']: content and index'
      is: { content value: db. db newTransactionDo: [:x | | dd ix | dd := x getRootObject: 'd'. ix := dd getIndex: 'v'.
        { [ix validate: dd elements. true] on: Error do: [:err | err return: err messageText].
          ix explain at: 'invalid'. ix explain at: 'vectors' }] }
      equals: { { 'a' -> (PBTuple withAll: #(2.0 0.0)). 'b' -> (PBTuple withAll: #(0.0 3.0)). 'm' -> 'not a vector'.
        'n' -> (PBTuple withAll: #(1.0 1.0)) }. #(true 1 3) }.
    PBKeySpec unregisterExtractor: 'tests.precondition_indexes.vec'.
    space close]].

"=== the collection rows: _reappliedOn: with indexes (no transaction) ==="
"A version as loaded: the receiver's content without its record of intentions (rc6 reload)."
snapshot := [:coll | coll _withoutIntentions].
multiset := [:coll | | m | m := Dictionary new.
  coll do: [:each | | k | k := PBKeys orderKey: each. m at: k put: (m at: k ifAbsent: [0]) + 1]. m].
live := [:coll :name | (coll getIndex: name) live].

"test_dictionary.py test_reapply_keeps_indexes_consistent"
stored := snapshot value: (((PBDictionary new addIndex: (RecordingIndex named: 'i')) setAt: 'a' value: 1) setAt: 'b' value: 2).
theirs := (stored setAt: 'b' value: 20) setAt: 'c' value: 3.
mine := (stored setAt: 'b' value: 200) removeAt: 'a'.
merged := mine _reappliedOn: theirs.
c that: 'rc6 test_dictionary.py test_reapply_keeps_indexes_consistent'
  is: { merged keys asArray. merged values asArray. (live value: merged value: 'i') = (multiset value: merged) }
  equals: #(#('b' 'c') #(200 3) true).

"test_hash_dictionary.py test_reapply_per_key"
stored := snapshot value: (((PBHashDictionary new addIndex: (RecordingIndex named: 'i')) setAt: 'k' value: 1) setAt: 'j' value: 5).
theirs := (stored setAt: 'k' value: 2) setAt: 'x' value: 9.
mine := (((stored setAt: 'k' value: 3) removeAt: 'j') setAt: 'y' value: 4) removeAt: 'nope'.
merged := mine _reappliedOn: theirs.
c that: 'rc6 test_hash_dictionary.py test_reapply_per_key'
  is: { (merged items asArray collect: [:p | p key -> p value]) sort: [:p :q | p key <= q key]. (live value: merged value: 'i') = (multiset value: merged) }
  equals: { { 'k' -> 3. 'x' -> 9. 'y' -> 4 }. true }.

"test_set.py test_reapply_per_element_last_intent"
stored := snapshot value: ((((PBSet new addIndex: (RecordingIndex named: 'i')) add: 1) add: 2) add: 3).
theirs := ((stored remove: 1) add: 7) remove: 2.
mine := (((((stored add: 2) remove: 3) add: 8) remove: 8) add: 9) remove: 77.
merged := mine _reappliedOn: theirs.
c that: 'rc6 test_set.py test_reapply_per_element_last_intent'
  is: { merged elements asArray sort: [:x :y | x <= y]. (live value: merged value: 'i') = (multiset value: merged) }
  equals: #(#(2 7 9) true).

"test_counted_set.py test_concurrent_increments_both_count"
stored := snapshot value: ((PBCountedSet new addIndex: (RecordingIndex named: 'i')) add: 'a').
theirs := (stored add: 'a') add: 'b'.
mine := ((stored add: 'a') add: 'c') add: 'c'.
merged := mine _reappliedOn: theirs.
c that: 'rc6 test_counted_set.py test_concurrent_increments_both_count'
  is: { (merged items asArray collect: [:p | p key -> p value]) sort: [:p :q | p key <= q key]. merged totalCount.
    (live value: merged value: 'i') = (multiset value: merged) }
  equals: { { 'a' -> 3. 'b' -> 1. 'c' -> 2 }. 6. true }.

"test_counted_set.py test_replay_is_one_step_per_element (protoBaseST's reapplied version carries no record of
 intentions, so the logged-steps half has no counterpart: the index events show the one step per element)"
stored := snapshot value: ((((PBCountedSet new addIndex: (RecordingIndex named: 'i')) add: 'a') add: 'b') add: 'b').
theirs := stored add: 'c'.
mine := ((((stored remove: 'a') add: 'a') remove: 'b') add: 'b') add: 'b'.
merged := mine _reappliedOn: theirs.
c that: 'rc6 test_counted_set.py test_replay_is_one_step_per_element'
  is: { (merged getIndex: 'i') eventsSince: (theirs getIndex: 'i'). merged countOf: 'b'. merged countOf: 'a' }
  equals: #(#() 3 1).

"test_counted_set.py test_random_replay_emits_no_events_for_survivors (150 seeded cases)"
rng := Random seed: 3.
ok := true.
counter := [:start :ops | | m |
  m := Dictionary new.
  start keysAndValuesDo: [:k :v | m at: k put: v].
  ops do: [:op | | k |
    k := op at: 2.
    (op at: 1) = 'add' ifTrue: [m at: k put: (m at: k ifAbsent: [0]) + 1].
    (op at: 1) = 'remove' ifTrue: [(m at: k ifAbsent: [0]) > 0 ifTrue: [m at: k put: (m at: k) - 1]]].
  (m keys reject: [:k | (m at: k) = 0]) inject: Dictionary new into: [:acc :k | acc at: k put: (m at: k). acc]].
150 timesRepeat: [| start counts |
  start := (PBCountedSet new addIndex: (RecordingIndex named: 'i')).
  (rng next * 6) truncated timesRepeat: [start := start add: (rng next * 4) truncated].
  stored := snapshot value: start.
  theirs := stored. mine := stored.
  (rng next * 6) truncated timesRepeat: [| x | x := (rng next * 4) truncated.
    theirs := rng next < 0.5 ifTrue: [theirs add: x] ifFalse: [theirs remove: x]].
  (rng next * 10) truncated timesRepeat: [| x | x := (rng next * 4) truncated.
    mine := rng next < 0.5 ifTrue: [mine add: x] ifFalse: [mine remove: x]].
  merged := mine _reappliedOn: theirs.
  counts := [:cs | cs items inject: Dictionary new into: [:acc :p | acc at: p key put: p value. acc]].
  events := (merged getIndex: 'i') eventsSince: (theirs getIndex: 'i').
  ((counts value: merged) = (counter value: (counts value: theirs) value: mine _changes)
      and: [events size = (events collect: [:ev | ev at: 2]) asSet size
      and: [events allSatisfy: [:ev | ((ev at: 1) = 'add') = (((theirs has: (ev at: 2)) not) and: [merged has: (ev at: 2)])]]])
    ifFalse: [ok := false]].
c that: 'rc6 test_counted_set.py test_random_replay_emits_no_events_for_survivors' is: ok equals: true.

"test_collection_base.py (a PBSet in place of rc6's ToySet)"
stored := snapshot value: (PBSet new add: 1).
idx := (RecordingIndex named: 'i') build: #(1 99).
mine := stored addIndex: idx.
c that: 'rc6 test_collection_base.py test_index_change_is_whole_and_never_reapplied'
  is: { mine _isWhole. (mine getIndex: 'i') events. [mine _reappliedOn: (stored add: 2). nil] on: PBValidationError do: [:err | err return: #refused] }
  equals: { true. { PBTuple withAll: { 'build'. PBTuple withAll: #(1) } }. #refused }.
stored := snapshot value: ((PBSet new addIndex: (RecordingIndex named: 'i')) add: 1).
merged := (stored add: 1) _reappliedOn: (stored remove: 1).
c that: 'rc6 test_collection_base.py test_blind_add_wins_over_concurrent_discard'
  is: { merged elements asArray. (live value: merged value: 'i') = (multiset value: merged) } equals: #(#(1) true).
stored := snapshot value: (((PBSet new addIndex: (RecordingIndex named: 'i')) add: 1) add: 2).
merged := ((stored add: 5) remove: 1) _reappliedOn: (stored add: 7).
c that: 'rc6 test_collection_base.py test_reapply_maintains_indexes'
  is: { merged elements asArray sort: [:x :y | x <= y]. (live value: merged value: 'i') = (multiset value: merged) }
  equals: #(#(2 5 7) true).
stored := snapshot value: ((PBSet new addIndex: (RecordingIndex named: 'i')) add: 1).
{ 'add' -> [:s | s addIndex: (RecordingIndex named: 'k')]. 'remove' -> [:s | s removeIndex: 'i'].
  'redefine' -> [:s | (s removeIndex: 'i') addIndex: (RecordingIndex named: 'i')].
  'add_then_remove' -> [:s | (s addIndex: (RecordingIndex named: 'k')) removeIndex: 'k'] } do: [:pair |
  mine := (pair value value: stored) add: 3.
  c that: 'rc6 test_collection_base.py test_index_changes_are_whole_not_reapplied[' , pair key , ']'
    is: { mine _isWhole. [mine _reappliedOn: (stored add: 2). nil] on: PBValidationError do: [:err | err return: #refused] }
    equals: #(true #refused)].
ok := true.
0 to: 19 do: [:seedNumber | | start expected model2 |
  rng := Random seed: seedNumber.
  start := PBSet new addIndex: (RecordingIndex named: 'i').
  10 timesRepeat: [start := start add: (rng next * 30) truncated].
  stored := snapshot value: start.
  mine := stored. theirs := stored.
  model2 := Dictionary new.
  30 timesRepeat: [| x y |
    x := (rng next * 30) truncated.
    rng next < 0.5
      ifTrue: [model2 at: x put: true. mine := mine add: x]
      ifFalse: [model2 at: x put: false. mine := mine remove: x].
    y := (rng next * 30) truncated.
    theirs := rng next < 0.5 ifTrue: [theirs add: y] ifFalse: [theirs remove: y]].
  expected := Set new.
  theirs do: [:x | expected add: x].
  model2 keysAndValuesDo: [:x :present | present ifTrue: [expected add: x] ifFalse: [expected remove: x ifAbsent: [nil]]].
  merged := mine _reappliedOn: theirs.
  ((merged elements asArray sort: [:x :y | x <= y]) = (expected asArray sort: [:x :y | x <= y])
      and: [(live value: merged value: 'i') = (multiset value: merged)]) ifFalse: [ok := false]].
c that: 'rc6 test_collection_base.py test_reapply_random_against_model (20 seeds)' is: ok equals: true.

"test_collection_contract.py test_intention_contract: every mergeable class with two indexes attached (before
 or after populating), twelve seeds each. mine and theirs are mutated from one snapshot; a whole mine is
 refused; otherwise mine reapplied on theirs equals the serial execution of mine's operations on theirs
 through the public mutators (apply), with every index equal to the content, the index names theirs', and
 both versions unchanged."
elementsOf := [:coll | coll do: [:x | x]. coll elements asArray].
factories := {
  { 'Dictionary'. [PBDictionary new]. [:coll :r | | k | k := (r next * 20) truncated.
      (r next * 4) truncated = 0 ifTrue: [coll removeAt: k] ifFalse: [coll setAt: k value: (r next * 9) truncated]].
    [:coll :op | (op at: 1) = 'set' ifTrue: [coll setAt: (op at: 2) value: (op at: 3)] ifFalse: [coll removeAt: (op at: 2)]] }.
  { 'HashDictionary'. [PBHashDictionary new]. [:coll :r | | k | k := (r next * 20) truncated.
      (r next * 4) truncated = 0 ifTrue: [coll removeAt: k] ifFalse: [coll setAt: k value: (r next * 9) truncated]].
    [:coll :op | (op at: 1) = 'set' ifTrue: [coll setAt: (op at: 2) value: (op at: 3)] ifFalse: [coll removeAt: (op at: 2)]] }.
  { 'Set'. [PBSet new]. [:coll :r | | k x | k := (r next * 20) truncated. x := (r next * 10) truncated.
      x = 0 ifTrue: [coll intersection: #(1 2 3 4 5 6 7 8 9 10)] ifFalse: [
      x = 1 ifTrue: [coll union: { k. k + 1 }] ifFalse: [
      x = 2 ifTrue: [coll difference: { k }] ifFalse: [
      x < 6 ifTrue: [coll remove: k] ifFalse: [coll add: k]]]]].
    [:coll :op | (op at: 1) = 'add' ifTrue: [coll add: (op at: 2)] ifFalse: [coll remove: (op at: 2)]] }.
  { 'CountedSet'. [PBCountedSet new]. [:coll :r | | k | k := (r next * 12) truncated.
      (r next * 3) truncated = 0 ifTrue: [coll remove: k] ifFalse: [coll add: k]].
    [:coll :op | (op at: 1) = 'add' ifTrue: [coll add: (op at: 2)] ifFalse: [coll remove: (op at: 2)]] }.
  { 'List'. [PBList new]. [:coll :r | | x | x := (r next * 10) truncated.
      x = 0 ifTrue: [coll insertAt: 0 value: (r next * 9) truncated] ifFalse: [
      x < 4 ifTrue: [coll extend: { (r next * 9) truncated. (r next * 9) truncated }] ifFalse: [
      (x < 7 and: [coll _count - coll _appended > 0])
        ifTrue: [coll setAt: (r next * (coll _count - coll _appended)) truncated value: (r next * 9) truncated]
        ifFalse: [coll appendLast: (r next * 9) truncated]]]].
    [:coll :op | (op at: 1) = 'append' ifTrue: [coll extend: (op at: 2) asArray] ifFalse: [coll setAt: (op at: 2) value: (op at: 3)]] } }.
factories do: [:f |
  ok := true.
  0 to: 11 do: [:seedNumber | | r start mineState theirsState |
    r := Random seed: 7000 + seedNumber.
    start := (f at: 2) value.
    r next < 0.5
      ifTrue: [start := (start addIndex: (RecordingIndex named: 'idx_a')) addIndex: (RecordingIndex named: 'idx_b').
        (r next * 30) truncated timesRepeat: [start := (f at: 3) value: start value: r]]
      ifFalse: [(r next * 30) truncated timesRepeat: [start := (f at: 3) value: start value: r].
        start := (start addIndex: (RecordingIndex named: 'idx_a')) addIndex: (RecordingIndex named: 'idx_b')].
    stored := snapshot value: start.
    mutate := [| coll | coll := stored. (r next * 15) truncated timesRepeat: [coll := (f at: 3) value: coll value: r]. coll].
    mine := mutate value. theirs := mutate value.
    mineState := { elementsOf value: mine. mine _changes }.
    theirsState := { elementsOf value: theirs. theirs _changes }.
    mine _isWhole
      ifTrue: [
        ([mine _reappliedOn: theirs. false] on: PBValidationError do: [:err | err return: true]) ifFalse: [ok := false]]
      ifFalse: [
        merged := mine _reappliedOn: theirs.
        serial := theirs.
        mine _changes do: [:op | serial := (f at: 4) value: serial value: (op collect: [:v | _PBTree unboxed: v])].
        (((f at: 1) = 'List'
            ifTrue: [(elementsOf value: merged) = (elementsOf value: serial)]
            ifFalse: [(multiset value: merged) = (multiset value: serial)])
          and: [merged _count = (elementsOf value: merged) size
          and: [merged indexNames = theirs indexNames
          and: [(merged indexNames allSatisfy: [:name | (live value: merged value: name) = (multiset value: merged)])]]])
          ifFalse: [ok := false]].
    ({ elementsOf value: mine. mine _changes } = mineState and: [{ elementsOf value: theirs. theirs _changes } = theirsState])
      ifFalse: [ok := false]].
  c that: 'rc6 test_collection_contract.py test_intention_contract[' , (f at: 1) , ']' is: ok equals: true].

c report.
