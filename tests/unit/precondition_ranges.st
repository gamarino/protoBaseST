"EXPECT: ok 162"
"Range invariants of the precondition model (phase 4, Task 15; proto_db v2.0.0rc6 spec section 14, R66, R67,
 R68, A-2; principle P-C), ported from tests/unit/test_precondition_ranges.py, with
 test_dictionary.py::test_keys_after_a_key_are_the_keys_strictly_after_it_in_order.

 Explicit interleavings only: open A, A reads, B commits, A commits. The transaction cases run in two modes:
 standalone (PBObjectSpace) and group (RangeGroupSpace: a filler commit first in every round, so each commit
 of the test is decided by the diff R0 -> R1 under the root, rc6 tests/support/modes.py), verifyDelta on in
 both (a delta check is re-run as a full validation and must agree).

 A query answered by a PBRangeIndex range scan records the range of index keys it scanned (a PBKeyRange
 naming the index), and a window read of PBDictionary keys (keysAfter:, keysAfter:do:, the planner's
 positional window) the range from its start to the last key it gave, or to the end when exhausted, instead
 of the whole collection. A range precondition fails when a key (PBDictionary) or an index group (range
 index) inside the range differs between the base and the current state.
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function."
Import from: 'protobase'.
Import from: '_check'.

"=== the group mode (as precondition_indexes.st) ==="
PBObjectSpace subclass: #RangeGroupSpace instanceVariableNames: 'fillers'.
RangeGroupSpace >> _newRunner
  fillers := Atom on: 0.
  ^ PBRoundRunner space: self publisher: (RangeGroupPublisher space: self).
RangeGroupSpace >> _nextFiller
  | n |
  fillers swap: [:old | n := old + 1. n].
  ^ n.
PBPublisher subclass: #RangeGroupPublisher.
RangeGroupPublisher >> publishGroup: entries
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

"The first anInteger keys keysAfter:do: gives, leaving the walk early (rc6: next(keys) anInteger times)."
Object subclass: #RangeReads.
RangeReads class >> first: anInteger of: aDictionary after: aKey
  | out |
  out := OrderedCollection new.
  out size = anInteger ifTrue: [^ out asArray].
  aDictionary keysAfter: aKey do: [:k |
    out addLast: k.
    out size = anInteger ifTrue: [^ out asArray]].
  ^ out asArray.

| c base n newSpace modes mode space db whole seed write report query byValue e okey range unit a d log
  events january letters plain mine other r previous limit bounds expected changed conflicts outcome reads
  sortedKeys rangeOf |
c := Check new.
base := FileSystem temp / ('pbst-precondition-ranges-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
n := Atom on: 0.
whole := [:root | PBUnit kind: #whole root: root key: nil index: nil].
okey := [:v | PBKeys orderKey: v].
range := [:root :index :low :high :li :hi | PBKeyRange root: root index: index low: low high: high
  lowInclusive: li highInclusive: hi].
unit := [:aRange | PBUnit kind: #range root: aRange root key: aRange index: aRange index].
"seed: the root aName, a PBDictionary of the pairs, with anIndexOrNil added after them (rc6 seed)."
seed := [:aDb :anIndexOrNil :pairs | aDb run: [:x | | dict |
  dict := x newDictionary.
  pairs do: [:p | dict := dict setAt: p key value: p value].
  anIndexOrNil isNil ifFalse: [dict := dict addIndex: anIndexOrNil].
  x setRootObject: 'd' value: dict]].
"write: commits the pairs into the root d, a nil value removing the key (rc6 write)."
write := [:aDb :pairs | aDb run: [:x | | dict |
  dict := x getRootObject: 'd'.
  pairs do: [:p | dict := p value isNil ifTrue: [dict removeAt: p key] ifFalse: [dict setAt: p key value: p value]].
  x setRootObject: 'd' value: dict]].
"A write of another root, so the reading transaction validates at commit (rc6 report)."
report := [:tr | tr setRootObject: 'report' value: (tr newObject: { 'done' -> true })].
sortedKeys := [:anArray | anArray asArray sort: [:x :y | (PBKeys compare: x with: y) <= 0]].
"The sorted elements of the planned query 'op value' over d (rc6 query)."
query := [:aCollection :op :value | sortedKeys value:
  (PBPlanner plan: aCollection where: (PBTerm path: nil op: op value: value) orderBy: nil limit: nil offset: 0) execute].
byValue := [PBRangeIndex name: 'by_value' keySpec: PBKeySpec element].
"The unit of the conflict aBlock's commit signals, or nil."
e := [:aBlock | [aBlock value. nil] on: PBConflictError do: [:err | err return: err unit]].
"The (low, high, low inclusive, high inclusive) of aRange."
rangeOf := [:aRange | { aRange low. aRange high. aRange lowInclusive. aRange highInclusive }].
modes := { 'standalone' -> [:dir | PBObjectSpace storage: (PBFileStorage path: dir pathString)].
  'group' -> [:dir | | s | s := RangeGroupSpace storage: (PBFileStorage path: dir pathString).
    s newDatabase: 'filler'. s] }.
newSpace := [:aMode | | i | n swap: [:old | i := old + 1. i].
  (modes detect: [:m | m key = aMode]) value value: base / (aMode , '-' , i printString)].
events := { 'e1' -> (CalendarDate year: 2026 month: 1 day: 5). 'e2' -> (CalendarDate year: 2026 month: 1 day: 20).
  'e3' -> (CalendarDate year: 2026 month: 2 day: 10). 'e4' -> (CalendarDate year: 2026 month: 3 day: 3) }.
january := { CalendarDate year: 2026 month: 1 day: 1. CalendarDate year: 2026 month: 1 day: 31 }.
letters := (1 to: 10) asArray collect: [:i | (String with: ('abcdefghij' at: i)) -> (i - 1)].

modes do: [:m |
  mode := m key.
  space := newSpace value: mode. db := space newDatabase: 'db'.
  db verifyDelta: true.

  "--- test_range_query_then_write_no_conflict_outside_range ---"
  seed value: db value: byValue value value: events.
  a := db newTransaction.
  d := a getRootObject: 'd'.
  c that: 'rc6 test_range_query_then_write_no_conflict_outside_range [' , mode , ']: the query answers January'
    is: (query value: d value: 'between[]' value: january) equals: { (events at: 1) value. (events at: 2) value }.
  log := a _readLog.
  c that: 'rc6 test_range_query_then_write_no_conflict_outside_range [' , mode , ']: no #whole, one range of by_value'
    is: { log includes: (whole value: 'd'). log ranges }
    equals: { false. { range value: 'd' value: 'by_value' value: (okey value: january first) value: (okey value: january last)
      value: true value: true } }.
  report value: a.
  write value: db value: { 'e5' -> (CalendarDate year: 2026 month: 3 day: 15). 'e3' -> nil }.
  c that: 'rc6 test_range_query_then_write_no_conflict_outside_range [' , mode , ']: A commits'
    is: (e value: [a commit]) equals: nil.
  c that: 'rc6 test_range_query_then_write_no_conflict_outside_range [' , mode , ']: the report landed'
    is: (db newTransactionDo: [:x | (x getRootObject: 'report') ifNotNil: [:o | o at: 'done']]) equals: true.

  "--- test_range_query_conflicts_with_change_inside_range ---"
  { { 'e5' -> (CalendarDate year: 2026 month: 1 day: 25) }. { 'e1' -> nil }. { 'e5' -> (CalendarDate year: 2026 month: 1 day: 20) } }
    doWithIndex: [:change :i |
      seed value: db value: byValue value value: events.
      a := db newTransaction.
      c that: 'rc6 test_range_query_conflicts_with_change_inside_range [' , mode , '] change ' , i printString , ': two rows'
        is: (query value: (a getRootObject: 'd') value: 'between[]' value: january) size equals: 2.
      report value: a.
      write value: db value: change.
      outcome := e value: [a commit].
      c that: 'rc6 test_range_query_conflicts_with_change_inside_range [' , mode , '] change ' , i printString
        , ': the conflict names the range read'
        is: (outcome isNil ifTrue: [nil] ifFalse: [{ outcome kind. outcome root. outcome index. outcome key }])
        equals: { #range. 'd'. 'by_value'. a _readLog ranges isEmpty ifTrue: ['no range'] ifFalse: [a _readLog ranges first] }].
  seed value: db value: byValue value value: events.
  a := db newTransaction.
  query value: (a getRootObject: 'd') value: 'between[]' value: january.
  report value: a.
  write value: db value: { 'e5' -> (CalendarDate year: 2026 month: 1 day: 25) }.
  c that: 'the range conflict text of an index range [' , mode , ']'
    is: ([a commit. nil] on: PBConflictError do: [:err | err return: err messageText])
    equals: 'The keys of index ''by_value'' of root ''d'' of database ''db'' in the range read were changed by a concurrent commit (unit RANGE)'.

  "--- test_range_bounds_inclusive_exclusive ---"
  { { '>'. 10. 10. false }. { '>'. 10. 11. true }. { '>='. 10. 10. true }. { '>='. 10. 9. false }.
    { '<'. 20. 20. false }. { '<'. 20. 19. true }. { '<='. 20. 20. true }. { '<='. 20. 21. false }.
    { '>'. 10. 'a string'. false } } do: [:row | | label op bound |
      op := row at: 1. bound := row at: 2. changed := row at: 3. conflicts := row at: 4.
      label := mode , '] ' , op , ' ' , bound printString , ' changed '
        , changed printString.
      seed value: db value: byValue value value: { 'a' -> 5. 'b' -> 15. 'c' -> 25 } ,
        ((0 to: 49) asArray collect: [:i | ('s' , i printString) -> ('text ' , i printString)]).
      a := db newTransaction.
      query value: (a getRootObject: 'd') value: op value: bound.
      bounds := PBKeyGroupIndex _rankBoundsOf: (okey value: bound).
      expected := op = '>' ifTrue: [{ okey value: bound. bounds at: 2. false. true }] ifFalse: [
        op = '>=' ifTrue: [{ okey value: bound. bounds at: 2. true. true }] ifFalse: [
        op = '<' ifTrue: [{ bounds at: 1. okey value: bound. true. false }] ifFalse: [
        { bounds at: 1. okey value: bound. true. true }]]].
      c that: 'rc6 test_range_bounds_inclusive_exclusive [' , label , ': one range, its bounds'
        is: (a _readLog ranges collect: [:each | rangeOf value: each]) equals: { expected }.
      report value: a.
      write value: db value: { 'x' -> changed }.
      outcome := e value: [a commit].
      c that: 'rc6 test_range_bounds_inclusive_exclusive [' , label , ': ' , (conflicts ifTrue: ['conflicts on the range'] ifFalse: ['commits'])
        is: (outcome isNil ifTrue: [nil] ifFalse: [outcome kind]) equals: (conflicts ifTrue: [#range] ifFalse: [nil])].

  "--- test_dictionary_window_conflicts_only_inside_window ---"
  { { 'f' -> 100. false }. { 'a' -> 100. false }. { 'z' -> 1. false }. { 'cc' -> 1. true }. { 'd' -> 100. true }.
    { 'e' -> nil. true } } do: [:row | | label |
      label := mode , '] ' , row first printString.
      seed value: db value: nil value: letters.
      a := db newTransaction.
      c that: 'rc6 test_dictionary_window_conflicts_only_inside_window [' , label , ': keysAfter: ''b'' left after three keys'
        is: (RangeReads first: 3 of: (a getRootObject: 'd') after: 'b') equals: #('c' 'd' 'e').
      log := a _readLog.
      c that: 'rc6 test_dictionary_window_conflicts_only_inside_window [' , label , ': no #whole, the range [b, e]'
        is: { log includes: (whole value: 'd'). log ranges }
        equals: { false. { range value: 'd' value: nil value: (okey value: 'b') value: (okey value: 'e') value: true value: true } }.
      report value: a.
      write value: db value: { row first }.
      outcome := e value: [a commit].
      c that: 'rc6 test_dictionary_window_conflicts_only_inside_window [' , label , ((row at: 2) ifTrue: [': conflicts on the range of the keys'] ifFalse: [': commits'])
        is: (outcome isNil ifTrue: [nil] ifFalse: [{ outcome kind. outcome root. outcome index }])
        equals: ((row at: 2) ifTrue: [{ #range. 'd'. nil }] ifFalse: [nil])].
  seed value: db value: nil value: letters.
  a := db newTransaction.
  RangeReads first: 3 of: (a getRootObject: 'd') after: 'b'.
  report value: a.
  write value: db value: { 'd' -> 100 }.
  c that: 'the range conflict text of a key range [' , mode , ']'
    is: ([a commit. nil] on: PBConflictError do: [:err | err return: err messageText])
    equals: 'The keys of root ''d'' of database ''db'' in the range read were changed by a concurrent commit (unit RANGE)'.

  "--- test_exhausted_window_covers_to_end ---"
  { { 'z' -> 1. true }. { 'a' -> 100. false } } do: [:row | | label |
    label := mode , '] ' , row first printString.
    seed value: db value: nil value: letters.
    a := db newTransaction.
    c that: 'rc6 test_exhausted_window_covers_to_end [' , label , ': keysAfter: ''h'''
      is: ((a getRootObject: 'd') keysAfter: 'h') equals: #('i' 'j').
    c that: 'rc6 test_exhausted_window_covers_to_end [' , label , ': the range from h to the end'
      is: a _readLog ranges equals: { range value: 'd' value: nil value: (okey value: 'h') value: nil value: true value: true }.
    report value: a.
    write value: db value: { row first }.
    c that: 'rc6 test_exhausted_window_covers_to_end [' , label , ((row at: 2) ifTrue: [': conflicts on the range'] ifFalse: [': commits'])
      is: ((e value: [a commit]) ifNotNil: [:u | u kind]) equals: ((row at: 2) ifTrue: [#range] ifFalse: [nil])].

  "--- test_window_on_own_writes_records_the_range_only ---"
  seed value: db value: nil value: letters.
  a := db newTransaction.
  d := (a getRootObject: 'd') setAt: 'cc' value: 7.
  c that: 'rc6 test_window_on_own_writes_records_the_range_only [' , mode , ']: the window sees the own write'
    is: (RangeReads first: 2 of: d after: 'b') equals: #('c' 'cc').
  c that: 'rc6 test_window_on_own_writes_records_the_range_only [' , mode , ']: one range [b, cc], no #whole'
    is: { a _readLog ranges. a _readLog includes: (whole value: 'd') }
    equals: { { range value: 'd' value: nil value: (okey value: 'b') value: (okey value: 'cc') value: true value: true }. false }.
  a setRootObject: 'd' value: d.
  write value: db value: { 'c' -> 100 }.
  c that: 'rc6 test_window_on_own_writes_records_the_range_only [' , mode , ']: a change inside conflicts'
    is: ((e value: [a commit]) ifNotNil: [:u | u kind]) equals: #range.

  "--- test_planner_window_records_range_from_the_start ---"
  { { 'z' -> 1. false }. { 'aa' -> 1. true }. { 'e' -> 100. false } } do: [:row | | label plan |
    label := mode , '] ' , row first printString.
    seed value: db value: nil value: letters.
    a := db newTransaction.
    plan := PBPlanner plan: (a getRootObject: 'd') where: nil orderBy: nil limit: 2 offset: 2.
    c that: 'rc6 test_planner_window_records_range_from_the_start [' , label , ': rows c and d' is: plan execute asArray equals: #(2 3).
    c that: 'rc6 test_planner_window_records_range_from_the_start [' , label , ': no #whole, the range from the first key to d'
      is: { a _readLog includes: (whole value: 'd'). a _readLog ranges }
      equals: { false. { range value: 'd' value: nil value: nil value: (okey value: 'd') value: true value: true } }.
    report value: a.
    write value: db value: { row first }.
    c that: 'rc6 test_planner_window_records_range_from_the_start [' , label , ((row at: 2) ifTrue: [': conflicts on the range'] ifFalse: [': commits'])
      is: ((e value: [a commit]) ifNotNil: [:u | u kind]) equals: ((row at: 2) ifTrue: [#range] ifFalse: [nil])].

  "--- test_planner_window_to_the_end_is_whole ---"
  seed value: db value: nil value: letters.
  a := db newTransaction.
  c that: 'rc6 test_planner_window_to_the_end_is_whole [' , mode , ']: rows 8 and 9'
    is: (PBPlanner plan: (a getRootObject: 'd') where: nil orderBy: nil limit: 5 offset: 8) execute asArray equals: #(8 9).
  c that: 'rc6 test_planner_window_to_the_end_is_whole [' , mode , ']: #whole, no range'
    is: { a _readLog includes: (whole value: 'd'). a _readLog ranges } equals: { true. #() }.
  a abort.

  "--- test_unbounded_scan_still_whole ---"
  seed value: db value: byValue value value: { 'a' -> 5. 'b' -> 15. 'c' -> 25 }.
  { 'keys' -> [:dd | dd keys].
    'a scan' -> [:dd | (PBPlanner plan: dd where: nil orderBy: nil limit: nil offset: 0) execute asArray].
    '!=' -> [:dd | query value: dd value: '!=' value: 15].
    '?!N' -> [:dd | (PBPlanner plan: dd where: (PBTerm path: nil op: '?!N') orderBy: nil limit: nil offset: 0) execute asArray].
    'an ordered index scan' -> [:dd | (PBPlanner plan: dd where: nil orderBy: { PBSortKey key: nil descending: false }
      limit: nil offset: 0) execute asArray] } do: [:read |
    a := db newTransaction.
    read value value: (a getRootObject: 'd').
    c that: 'rc6 test_unbounded_scan_still_whole [' , mode , '] ' , read key , ': #whole, no range'
      is: { a _readLog includes: (whole value: 'd'). a _readLog ranges } equals: { true. #() }.
    a abort].

  space close].

"--- test_range_violated_compares_by_order_key (PBKeyRange >> isViolatedBy:) ---"
r := range value: 'd' value: nil value: (okey value: 10) value: (okey value: 20) value: false value: true.
c that: 'rc6 test_range_violated_compares_by_order_key: no key' is: (r isViolatedBy: #()) equals: false.
c that: 'rc6 test_range_violated_compares_by_order_key: 10, 10.0, 21, ''15'' are outside (10, 20]'
  is: (r isViolatedBy: { 10. 10.0. 21. '15' }) equals: false.
c that: 'rc6 test_range_violated_compares_by_order_key: 20.0 is at the inclusive bound' is: (r isViolatedBy: #(20.0)) equals: true.
c that: 'rc6 test_range_violated_compares_by_order_key: 15 inside' is: (r isViolatedBy: #(3 15)) equals: true.
r := range value: 'd' value: nil value: (okey value: 'm') value: nil value: true value: true.
c that: 'rc6 test_range_violated_compares_by_order_key: open high'
  is: { r isViolatedBy: #('m'). r isViolatedBy: #('zzz'). r isViolatedBy: { 'a'. 5 } } equals: #(true true false).
r := range value: 'd' value: nil value: nil value: (okey value: 'm') value: true value: false.
c that: 'rc6 test_range_violated_compares_by_order_key: open low'
  is: { r isViolatedBy: #('a'). r isViolatedBy: #('m') } equals: #(true false).

"--- test_escalation_drops_the_ranges_of_that_root_only ---"
limit := PBReadLog escalationLimit.
log := PBReadLog empty.
mine := range value: 'd' value: nil value: (okey value: 1) value: (okey value: 5) value: true value: true.
other := range value: 'e' value: 'by_value' value: (okey value: 1) value: nil value: true value: true.
log := (log recordRange: mine) recordRange: other.
0 to: limit do: [:i | log := log record: (PBUnit kind: #key root: 'd' key: i index: nil) expected: i].
c that: 'rc6 test_escalation_drops_the_ranges_of_that_root_only: d whole, e not'
  is: { log isWhole: 'd'. log isWhole: 'e' } equals: #(true false).
c that: 'rc6 test_escalation_drops_the_ranges_of_that_root_only: only e''s range' is: log ranges equals: { other }.
c that: 'rc6 test_escalation_drops_the_ranges_of_that_root_only: d holds its #whole unit only'
  is: ((log preconditions select: [:p | p key root = 'd']) collect: [:p | p key]) equals: { whole value: 'd' }.

"--- test_ranges_count_toward_escalation ---"
log := PBReadLog empty.
previous := nil.
0 to: 3 * limit - 1 do: [:i |
  r := range value: 'd' value: nil value: (okey value: 0) value: (okey value: i) value: true value: true.
  log := log recordRange: r covers: previous.
  previous := r].
c that: 'rc6 test_ranges_count_toward_escalation: one window growing is one range'
  is: { log ranges. log isWhole: 'd' } equals: { { previous }. false }.
0 to: limit - 2 do: [:i | log := log record: (PBUnit kind: #key root: 'd' key: i index: nil) expected: i].
c that: 'rc6 test_ranges_count_toward_escalation: the limit not reached' is: (log isWhole: 'd') equals: false.
log := log recordRange: (range value: 'd' value: 'by_value' value: (okey value: 0) value: nil value: true value: true).
c that: 'rc6 test_ranges_count_toward_escalation: the range past the limit escalates'
  is: { log isWhole: 'd'. log ranges } equals: { true. #() }.

"--- test_dictionary.py::test_keys_after_a_key_are_the_keys_strictly_after_it_in_order (unlinked) ---"
plain := ((PBDictionary new setAt: 'b' value: 2) setAt: 'a' value: 1) setAt: 'd' value: 4.
plain := plain setAt: 3 value: 'x'.
c that: 'rc6 test_keys_after_a_key_are_the_keys_strictly_after_it_in_order: keys'
  is: plain keys equals: { 3. 'a'. 'b'. 'd' }.
c that: 'rc6 test_keys_after_a_key_are_the_keys_strictly_after_it_in_order: after a, c, d, 3, and on an empty one'
  is: { plain keysAfter: 'a'. plain keysAfter: 'c'. plain keysAfter: 'd'. plain keysAfter: 3. PBDictionary new keysAfter: 'a' }
  equals: { #('b' 'd'). #('d'). #(). #('a' 'b' 'd'). #() }.
reads := OrderedCollection new.
plain keysAfter: 'a' do: [:k | reads addLast: k].
c that: 'keysAfter:do: gives the keys keysAfter: answers, in order' is: reads asArray equals: #('b' 'd').
c that: 'keysAfter: of a key with no order (a list) is PBValidationError'
  signals: PBValidationError during: [plain keysAfter: (PBFrozenList withAll: #(1))].

c report displayNl.
