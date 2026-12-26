"EXPECT: ok 98"
"Every read path of the upper layers records through the precondition model (phase 4, Task 15; proto_db
 v2.0.0rc6 spec R21, R22, R67, R68, A-2; Review Focus 1), ported from tests/unit/test_read_paths.py, with
 test_linked_collections.py::test_query_on_a_linked_collection_records_whole.

 Explicit interleavings only: open A, read through the path, B commits a change of what A read, A writes
 another root and commits: PBConflictError naming the expected unit or range. Where the path records finer
 than the whole collection, B changing something outside what it read lets A commit. One case per path:
 a planned query (PBPlanner, PBQuery), a pager (by rank over a scan, and over an indexed query), the
 planner's positional window, keysAfter:, keysAfter:do: left early, and rootNames. The cases run in two
 modes, standalone and group (a filler commit first in every round, so each commit of the test is decided by
 the diff R0 -> R1 under the root), verifyDelta on.

 What protoBaseST has no counterpart for is not here: the query result cache (ruling IQ3, its five rows n/a),
 Transaction pager (portable pager tokens, IQ3) and the semantic layer (phase 5).
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function."
Import from: 'protobase'.
Import from: '_check'.

"=== the group mode (as precondition_indexes.st) ==="
PBObjectSpace subclass: #PathGroupSpace instanceVariableNames: 'fillers'.
PathGroupSpace >> _newRunner
  fillers := Atom on: 0.
  ^ PBRoundRunner space: self publisher: (PathGroupPublisher space: self).
PathGroupSpace >> _nextFiller
  | n |
  fillers swap: [:old | n := old + 1. n].
  ^ n.
PBPublisher subclass: #PathGroupPublisher.
PathGroupPublisher >> publishGroup: entries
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

"The first anInteger keys keysAfter:do: gives, leaving the walk early."
Object subclass: #PathReads.
PathReads class >> first: anInteger of: aDictionary after: aKey
  | out |
  out := OrderedCollection new.
  aDictionary keysAfter: aKey do: [:k |
    out addLast: k.
    out size = anInteger ifTrue: [^ out asArray]].
  ^ out asArray.

| c base n newSpace modes mode space db whole group range seed write report one e conflictUnit commits reads a d
  plan before pager outcome paths |
c := Check new.
base := FileSystem temp / ('pbst-precondition-read-paths-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
n := Atom on: 0.
whole := [:root | PBUnit kind: #whole root: root key: nil index: nil].
group := [:root :index :key | PBUnit kind: #indexGroup root: root key: key index: index].
"Root aName: a PBDictionary of the pairs with the PBEqualityIndex e over its values (rc6 seed)."
seed := [:aDb :pairs | aDb run: [:x | | dict |
  dict := x newDictionary.
  pairs do: [:p | dict := dict setAt: p key value: p value].
  x setRootObject: 'd' value: (dict addIndex: (PBEqualityIndex name: 'e' keySpec: PBKeySpec element))]].
write := [:aDb :pairs | aDb run: [:x | | dict |
  dict := x getRootObject: 'd'.
  pairs do: [:p | dict := dict setAt: p key value: p value].
  x setRootObject: 'd' value: dict]].
report := [:tr | tr setRootObject: 'report' value: (tr newObject: { 'done' -> true })].
"The unit of the conflict of tr's commit after a write of another root, or nil (rc6 conflict_unit, commits)."
conflictUnit := [:tr | report value: tr. [tr commit. nil] on: PBConflictError do: [:err | err return: err unit]].
"What tr recorded: its units and its ranges (rc6 reads)."
reads := [:tr | { tr _readLog preconditions collect: [:p | p key]. tr _readLog ranges }].
one := PBTerm path: nil op: '==' value: 1.
modes := { 'standalone' -> [:dir | PBObjectSpace storage: (PBFileStorage path: dir pathString)].
  'group' -> [:dir | | s | s := PathGroupSpace storage: (PBFileStorage path: dir pathString).
    s newDatabase: 'filler'. s] }.
newSpace := [:aMode | | i | n swap: [:old | i := old + 1. i].
  (modes detect: [:m | m key = aMode]) value value: base / (aMode , '-' , i printString)].

modes do: [:m |
  mode := m key.
  space := newSpace value: mode. db := space newDatabase: 'db'.
  db verifyDelta: true.

  "--- test_query_read_then_concurrent_change_conflicts ---"
  seed value: db value: { 'a' -> 1. 'b' -> 2. 'c' -> 5 }.
  a := db newTransaction.
  c that: 'rc6 test_query_read_then_concurrent_change_conflicts [' , mode , ']: the lookup of 1'
    is: (PBPlanner plan: (a getRootObject: 'd') where: one orderBy: nil limit: nil offset: 0) execute asArray equals: #(1).
  write value: db value: { 'x' -> 1 }.
  c that: 'rc6 test_query_read_then_concurrent_change_conflicts [' , mode , ']: a change in the group conflicts on it'
    is: (conflictUnit value: a) equals: (group value: 'd' value: 'e' value: 1).
  a := db newTransaction.
  c that: 'rc6 test_query_read_then_concurrent_change_conflicts [' , mode , ']: the lookup of 1 again'
    is: (PBPlanner plan: (a getRootObject: 'd') where: one orderBy: nil limit: nil offset: 0) execute asArray equals: #(1 1).
  write value: db value: { 'c' -> 6 }.
  c that: 'rc6 test_query_read_then_concurrent_change_conflicts [' , mode , ']: a change outside the group commits'
    is: (conflictUnit value: a) equals: nil.
  a := db newTransaction.
  c that: 'rc6 test_query_read_then_concurrent_change_conflicts [' , mode , ']: a scan (!=) answers'
    is: (PBPlanner plan: (a getRootObject: 'd') where: (PBTerm path: nil op: '!=' value: 1) orderBy: nil limit: nil offset: 0)
      execute asArray notEmpty equals: true.
  write value: db value: { 'z' -> 9 }.
  c that: 'rc6 test_query_read_then_concurrent_change_conflicts [' , mode , ']: a scan reads the whole collection'
    is: (conflictUnit value: a) equals: (whole value: 'd').

  "--- test_plan_estimate_records_nothing ---"
  seed value: db value: { 'a' -> 1. 'b' -> 2. 'c' -> 3 }.
  a := db newTransaction.
  d := a getRootObject: 'd'.
  plan := PBPlanner plan: d where: nil orderBy: nil limit: 1 offset: 0.
  before := reads value: a.
  c that: 'rc6 test_plan_estimate_records_nothing [' , mode , ']: a planned window is no #whole read'
    is: (a _readLog includes: (whole value: 'd')) equals: false.
  plan estimate.
  (PBLimit source: (PBCollectionScan on: (a getRootObject: 'd')) limit: 1 offset: 0) estimate.
  c that: 'rc6 test_plan_estimate_records_nothing [' , mode , ']: estimates record nothing'
    is: (reads value: a) equals: before.
  plan explain.
  c that: 'rc6 test_plan_estimate_records_nothing [' , mode , ']: explain reads the row count, the whole collection'
    is: (a _readLog includes: (whole value: 'd')) equals: true.
  a abort.

  "--- test_pager_read_then_concurrent_change_conflicts (its by-rank half; the cache half is IQ3) ---"
  seed value: db value: { 'a' -> 1. 'b' -> 2. 'c' -> 1 }.
  a := db newTransaction.
  pager := PBPager on: (a getRootObject: 'd') asQueryPlan pageSize: 2.
  c that: 'rc6 test_pager_read_then_concurrent_change_conflicts [' , mode , ']: by rank, page 0'
    is: { pager byRank. pager page: 0 } equals: #(true #(1 2)).
  write value: db value: { 'z' -> 9 }.
  c that: 'rc6 test_pager_read_then_concurrent_change_conflicts [' , mode , ']: the pager read the whole collection'
    is: (conflictUnit value: a) equals: (whole value: 'd').

  "--- test_linq_pager_records_reads (PBQuery >> pagerSize:) ---"
  seed value: db value: { 'a' -> 1. 'b' -> 2. 'c' -> 5 }.
  a := db newTransaction.
  pager := ((PBQuery from: (a getRootObject: 'd')) where: one) pagerSize: 1.
  c that: 'rc6 test_linq_pager_records_reads [' , mode , ']: page 0' is: (pager page: 0) equals: #(1).
  c that: 'rc6 test_linq_pager_records_reads [' , mode , ']: the group of 1, not #whole'
    is: { a _readLog includes: (group value: 'd' value: 'e' value: 1). a _readLog includes: (whole value: 'd') }
    equals: #(true false).
  write value: db value: { 'x' -> 1 }.
  c that: 'rc6 test_linq_pager_records_reads [' , mode , ']: a change in the group conflicts on it'
    is: (conflictUnit value: a) equals: (group value: 'd' value: 'e' value: 1).
  a := db newTransaction.
  c that: 'rc6 test_linq_pager_records_reads [' , mode , ']: page 0 again'
    is: ((((PBQuery from: (a getRootObject: 'd')) where: one) pagerSize: 1) page: 0) equals: #(1).
  write value: db value: { 'c' -> 6 }.
  c that: 'rc6 test_linq_pager_records_reads [' , mode , ']: a change outside the group commits'
    is: (conflictUnit value: a) equals: nil.

  "--- test_linked_collections.py::test_query_on_a_linked_collection_records_whole (no query cache here: the
   query is planned and run, IQ3) ---"
  db run: [:x | x setRootObject: 'd' value: ((x newDictionary setAt: 'a' value: 1) setAt: 'b' value: 2)].
  a := db newTransaction.
  d := a getRootObject: 'd'.
  c that: 'rc6 test_query_on_a_linked_collection_records_whole [' , mode , ']: nothing read yet'
    is: (a _readLog includes: (whole value: 'd')) equals: false.
  c that: 'rc6 test_query_on_a_linked_collection_records_whole [' , mode , ']: the query answers every element'
    is: ((PBQuery from: d) asArray asArray sort: [:x :y | x <= y]) equals: #(1 2).
  c that: 'rc6 test_query_on_a_linked_collection_records_whole [' , mode , ']: #whole recorded'
    is: (a _readLog includes: (whole value: 'd')) equals: true.
  a abort.

  "--- Review Focus 1: one case per read path; a concurrent change of what was read conflicts naming the unit
   or the range, a change outside it commits. Each path: { name. the read. a change inside. the unit kind
   expected. a change outside, or nil when the path reads the whole collection. the unit expected }. The
   expected units are rc6's (dictionaries.py _record_window: KeyRange(root, None, None, last, True, True) for
   a window not reaching the end; keys(after=k): KeyRange(root, None, k, key, True, True) widened per key and
   to None when exhausted; the lookup's group of key 1 in index 'e'), so a range too wide or too narrow, or
   another group, fails here. ---"
  range := [:low :high | PBUnit kind: #range root: 'd'
    key: (PBKeyRange root: 'd' index: nil low: (low ifNotNil: [:k | PBKeys orderKey: k])
      high: (high ifNotNil: [:k | PBKeys orderKey: k]) lowInclusive: true highInclusive: true) index: nil].
  paths := {
    { 'a PBQuery lookup'. [:dd | ((PBQuery from: dd) where: one) asArray]. { 'x' -> 1 }. #indexGroup. { 'b' -> 7 }.
      group value: 'd' value: 'e' value: 1 }.
    { 'a pager over a scan'. [:dd | (PBPager on: dd pageSize: 2) page: 1]. { 'b' -> 7 }. #whole. nil. whole value: 'd' }.
    { 'a pager over a lookup'. [:dd | (((PBQuery from: dd) where: one) pagerSize: 1) page: 0]. { 'x' -> 1 }. #indexGroup. { 'b' -> 7 }.
      group value: 'd' value: 'e' value: 1 }.
    { 'a planner window'. [:dd | (PBPlanner plan: dd where: nil orderBy: nil limit: 1 offset: 1) execute asArray].
      { 'aa' -> 3 }. #range. { 'z' -> 4 }. range value: nil value: 'b' }.
    { 'a PBQuery window'. [:dd | (((PBQuery from: dd) skip: 1) take: 1) asArray]. { 'a' -> 8 }. #range. { 'z' -> 4 }.
      range value: nil value: 'b' }.
    { 'keysAfter:'. [:dd | dd keysAfter: 'b']. { 'z' -> 4 }. #range. { 'a' -> 8 }. range value: 'b' value: nil }.
    { 'keysAfter:do: left early'. [:dd | PathReads first: 1 of: dd after: 'a']. { 'b' -> 7 }. #range. { 'c' -> 8 }.
      range value: 'a' value: 'b' } }.
  paths do: [:path | | label |
    label := 'Review Focus 1, ' , (path at: 1) , ' [' , mode , ']'.
    seed value: db value: { 'a' -> 1. 'b' -> 2. 'c' -> 1 }.
    a := db newTransaction.
    (path at: 2) value: (a getRootObject: 'd').
    write value: db value: (path at: 3).
    outcome := conflictUnit value: a.
    c that: label , ': a change of what was read conflicts on its ' , (path at: 4)
      is: (outcome isNil ifTrue: [nil] ifFalse: [{ outcome kind. outcome root }]) equals: { path at: 4. 'd' }.
    c that: label , ': the conflict names the unit or range read, with its index, key and bounds'
      is: outcome equals: (path at: 6).
    (path at: 5) isNil ifFalse: [
      seed value: db value: { 'a' -> 1. 'b' -> 2. 'c' -> 1 }.
      a := db newTransaction.
      (path at: 2) value: (a getRootObject: 'd').
      write value: db value: (path at: 5).
      c that: label , ': a change outside what was read commits' is: (conflictUnit value: a) equals: nil]].

  "R20: what is reachable from a read value is covered by the read that answered it: navigating a record a
   recorded read answered records nothing more; a change of another key commits, of the key read conflicts."
  db run: [:x | x setRootObject: 'r' value: ((x newDictionary setAt: 'k' value: (x newObject: { 'n' -> 1 }))
    setAt: 'j' value: (x newObject: { 'n' -> 2 }))].
  a := db newTransaction.
  outcome := ((a getRootObject: 'r') getAt: 'k').
  before := reads value: a.
  c that: 'R20 [' , mode , ']: the record navigated' is: (outcome at: 'n') equals: 1.
  c that: 'R20 [' , mode , ']: navigating the read value records nothing more' is: (reads value: a) equals: before.
  db run: [:x | x setRootObject: 'r' value: ((x getRootObject: 'r') setAt: 'j' value: (x newObject: { 'n' -> 3 }))].
  c that: 'R20 [' , mode , ']: a change of another key commits' is: (conflictUnit value: a) equals: nil.
  a := db newTransaction.
  ((a getRootObject: 'r') getAt: 'k') at: 'n'.
  db run: [:x | x setRootObject: 'r' value: ((x getRootObject: 'r') setAt: 'k' value: (x newObject: { 'n' -> 4 }))].
  outcome := conflictUnit value: a.
  c that: 'R20 [' , mode , ']: a change of the key read conflicts on it'
    is: (outcome isNil ifTrue: [nil] ifFalse: [{ outcome kind. outcome key }]) equals: #(#key 'k').

  "R21: a read through a snapshot is outside the guarantee and records nothing: a query, a pager and a key
   window over a snapshot's collection leave the transaction's read log empty, and a concurrent change of what
   they read commits."
  seed value: db value: { 'a' -> 1. 'b' -> 2. 'c' -> 1 }.
  a := db newTransaction.
  d := (db snapshotAt: db history first) getRootObject: 'd'.
  c that: 'R21 [' , mode , ']: the snapshot reads answer'
    is: { (PBPlanner plan: d where: one orderBy: nil limit: nil offset: 0) execute asArray. (PBPager on: d pageSize: 2) page: 0.
      d keysAfter: 'a'. (PBPlanner plan: d where: nil orderBy: nil limit: 1 offset: 1) execute asArray }
    equals: #(#(1 1) #(1 2) #('b' 'c') #(2)).
  c that: 'R21 [' , mode , ']: nothing recorded' is: (reads value: a) equals: #(#() #()).
  write value: db value: { 'x' -> 1. 'b' -> 9 }.
  c that: 'R21 [' , mode , ']: a concurrent change of what the snapshot read commits' is: (conflictUnit value: a) equals: nil.

  "rootNames: a concurrent creation of a root conflicts on #rootNames; a change of an existing root's value
   does not (rc6 root_names; pre-flight F16: no rootNamesAfter: on a transaction)."
  seed value: db value: { 'a' -> 1 }.
  a := db newTransaction.
  c that: 'Review Focus 1, rootNames [' , mode , ']: the names' is: (a rootNames includes: 'd') equals: true.
  db run: [:x | x setRootObject: 'created' value: 1].
  outcome := conflictUnit value: a.
  c that: 'Review Focus 1, rootNames [' , mode , ']: a created root conflicts on #rootNames'
    is: (outcome isNil ifTrue: [nil] ifFalse: [outcome kind]) equals: #rootNames.
  a := db newTransaction.
  a rootNames.
  write value: db value: { 'a' -> 2 }.
  c that: 'Review Focus 1, rootNames [' , mode , ']: a changed root value commits' is: (conflictUnit value: a) equals: nil.
  space close].

c report displayNl.
