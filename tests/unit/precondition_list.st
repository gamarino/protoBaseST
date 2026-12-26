"EXPECT: ok 99"
"List under the precondition model (phase 4, Task 12; proto_db v2.0.0rc6 spec sections 5 and 6, R9, R14-R16,
 R19, R48, A-1; ported from tests/unit/test_precondition_list.py, with the List part of
 test_precondition_roots.py test_reads_record_their_units).

 One pair per row of the List tables: the operation against a concurrent change of the same unit (a conflict
 naming the unit, or a composition) and of another one (both published). Interleavings are explicit: open A,
 open B, commit B, commit A. A root read from the transaction is a linked copy (linked_collections.st):
   - appendLast: and extend: record nothing; at commit their values are appended after the concurrent
     appends, in commit order;
   - setAt:value: and getAt: of a base position (0 <= i < the base length) record #position with the base's
     item; a negative position, a position at or past the base length (one this version appended) and a
     position outside the view record #whole (A-1: the answer depends on the length);
   - insertAt:value:, removeAt:, appendFirst:, sliceFrom:to:, head: and tail: record #whole and mark the
     version whole: it is published as is, and later reads record nothing (R14, R16, R19);
   - every other read (size, count, do:, elements, isEmpty, ...) records #whole (P-B, pre-flight F19).
 A linked version that is not whole is reapplied on the current list at commit (R34, R48): each base position
 it set, then its appended values in one extend:.

 Two rows differ in form from rc6's (decision P4-61): Python's `in` and content_equals have no protoBaseST
 selector, so they are read through do: and elements (what rc6's own __contains__ and content_equals
 iterate); rc6's repr text '<List count=3>' is Python's, so test_repr_records_nothing checks that printString
 records nothing. test_reapplication_keeps_indexes_in_step is Task 13's (indexed reapplication). Each check
 labelled 'rc6 <function>' is the assertion of that rc6 test function, in the standalone mode (rc6 runs them in
 its group and cluster modes too: the delta path is checked by linked_collections.st and
 delta_equivalence.st)."
Import from: 'protobase'.
Import from: '_check'.

"rc6 Stamped and Plain (test_subclass_overriding_a_listed_operation_is_an_object_root)."
PBList subclass: #ListStamped.
ListStamped class >> typeName
  ^ 'tests.unit.precondition_list.Stamped'.
ListStamped >> setAt: anIndex value: aValue
  ^ super setAt: anIndex value: aValue.
PBList subclass: #ListPlain.
ListPlain class >> typeName
  ^ 'tests.unit.precondition_list.Plain'.

"rc6 Rotating: a subclass method that changes content without a record of intentions."
PBList subclass: #ListRotating.
ListRotating class >> typeName
  ^ 'tests.unit.precondition_list.Rotating'.
ListRotating >> emptied
  ^ self _withChanges: { 'root' -> nil. 'count' -> 0 }.
{ ListStamped. ListPlain. ListRotating } do: [:each | PBTypeRegistry register: each].

"A publisher that publishes a round only once it holds gate entries (as prepass_behaviour.st's), so two
 commits queued together are one round: the second validated by the diff of the first's root and reapplied."
PBPublisher subclass: #ListGatePublisher instanceVariableNames: 'gate'.
ListGatePublisher >> gate: n
  gate := n.
ListGatePublisher >> publishGroup: entries
  (gate notNil and: [(entries count: [:e | e transaction notNil]) < gate]) ifTrue: [
    ^ Array new: entries size withAll: #locked].
  gate := nil.
  ^ super publishGroup: entries.
PBObjectSpace subclass: #ListGateSpace instanceVariableNames: 'gatePublisher'.
ListGateSpace >> _newRunner
  gatePublisher := ListGatePublisher space: self.
  ^ PBRoundRunner space: self publisher: gatePublisher.
ListGateSpace >> publisher
  ^ gatePublisher.
Object subclass: #ListCommitter.
ListCommitter >> commit: aTransaction
  ^ [aTransaction commit. 'ok'] on: Error do: [:e | e class name].

| c base space db position whole seed write content conflict pre fine a b l before e tr readers structurals
  o s pcoll |
c := Check new.
base := FileSystem temp / ('pbst-precondition-list-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
space := PBObjectSpace storage: (PBFileStorage path: (base / 'main') pathString).
db := space newDatabase: 'db'.
position := [:i | PBUnit kind: #position root: 'l' key: i index: nil].
whole := PBUnit kind: #whole root: 'l' key: nil index: nil.
"Sets the root l to a new list of the items anArray."
seed := [:anArray | db newTransactionDo: [:x | x setRootObject: 'l' value: (x newList extend: anArray)]].
write := [:aTr :aBlock | aTr setRootObject: 'l' value: (aBlock value: (aTr getRootObject: 'l'))].
"The items of the root aName, as an Array."
content := [:aName | db newTransactionDo: [:x | (x getRootObject: aName) elements]].
"The unit of the conflict aTr's commit signals ({ unit. database }), or 'no conflict'."
conflict := [:aTr | [aTr commit. 'no conflict'] on: PBConflictError do: [:err | err return: { err unit. err database }]].
"The token aTr's read log expects for aUnit, or 'none'."
pre := [:aTr :aUnit | aTr _readLog expectedFor: aUnit ifAbsent: ['none']].
"The units of l aTr recorded, but #rootPresence (rc6 fine_units), in recording order."
fine := [:aTr | ((aTr _readLog preconditions collect: [:each | each key])
  select: [:u | u root = 'l' and: [u kind ~~ #rootPresence]]) asArray].

"--- classification (R1, R48, N5) ---"

seed value: #(1 2 3).
tr := db newTransaction.
l := tr getRootObject: 'l'.
c that: 'rc6 test_list_is_fine_grained_and_linked'
  is: { PBLinking isFineGrained: PBList. (PBLinking linkOf: l) notNil. fine value: tr } equals: { true. true. #() }.
tr abort.

c that: 'rc6 test_subclass_overriding_a_listed_operation_is_an_object_root'
  is: { PBLinking isFineGrained: ListStamped. PBLinking isFineGrained: ListPlain } equals: #(false true).

db newTransactionDo: [:x | x setRootObject: 'l' value: ((x _new: ListRotating) extend: #(1 2))].
a := db newTransaction. b := db newTransaction.
e := (a getRootObject: 'l') emptied.
c that: 'rc6 test_unlogged_content_change_marks_the_version_whole, the version'
  is: e _isWhole equals: true.
a setRootObject: 'l' value: e.
c that: 'rc6 test_unlogged_content_change_marks_the_version_whole, the write records #whole'
  is: (a _readLog includes: whole) equals: true.
write value: b value: [:x | x appendLast: 3].
b commit.
c that: 'rc6 test_unlogged_content_change_marks_the_version_whole'
  is: (conflict value: a) equals: { whole. 'db' }.

"--- appendLast: / extend:: no precondition, appended in commit order (section 5) ---"

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x appendLast: 'a'].
write value: b value: [:x | x appendLast: 'b'].
c that: 'rc6 test_append_last_concurrent_both_kept_commit_order, no unit'
  is: { fine value: a. fine value: b } equals: #(#() #()).
b commit.
c that: 'rc6 test_append_last_concurrent_both_kept_commit_order'
  is: { conflict value: a. content value: 'l' } equals: #('no conflict' #(1 2 3 'b' 'a')).

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x extend: #('a1' 'a2')].
write value: b value: [:x | (x extend: #('b1' 'b2')) appendLast: 'b3'].
b commit.
c that: 'rc6 test_extend_concurrent_both_kept'
  is: { conflict value: a. content value: 'l' } equals: #('no conflict' #(1 2 3 'b1' 'b2' 'b3' 'a1' 'a2')).

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x appendLast: 4].
write value: b value: [:x | x setAt: 0 value: 10].
b commit.
c that: 'rc6 test_appends_compose_with_a_concurrent_set_at'
  is: { conflict value: a. content value: 'l' } equals: #('no conflict' #(10 2 3 4)).

seed value: #(1).
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x extend: #()].
write value: b value: [:x | x appendLast: 2].
b commit.
c that: 'rc6 test_empty_extend_records_nothing_and_publishes_the_base'
  is: { conflict value: a. content value: 'l' } equals: #('no conflict' #(1 2)).

"--- setAt:value:: position i exists and equals the base (section 5, R15) ---"

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x setAt: 0 value: 'a'].
write value: b value: [:x | x setAt: 1 value: 'b'].
c that: 'rc6 test_set_at_other_position_no_conflict, the base token'
  is: (pre value: a value: (position value: 0)) equals: (PBTokens of: 1).
b commit.
c that: 'rc6 test_set_at_other_position_no_conflict'
  is: { conflict value: a. content value: 'l' } equals: #('no conflict' #('a' 'b' 3)).

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x setAt: 2 value: 'a'].
write value: b value: [:x | x setAt: 2 value: 'b'].
b commit.
e := [a commit. 'no conflict'] on: PBConflictError do: [:err | err return: { err unit. err messageText }].
c that: 'rc6 test_set_at_same_position_conflicts'
  is: { e first. (e last includesSubstring: 'Position 2 of root ''l''') . content value: 'l' }
  equals: { position value: 2. true. #(1 2 'b') }.

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x setAt: 2 value: 'a'].
write value: b value: [:x | (x removeAt: 0) removeAt: 0].
b commit.
c that: 'rc6 test_set_at_position_removed_concurrently_conflicts'
  is: (conflict value: a) equals: { position value: 2. 'db' }.

seed value: #(1 2 3).
a := db newTransaction.
write value: a value: [:x | x setAt: 1 value: 'a'].
db newTransactionDo: [:x | write value: x value: [:y | y setAt: 1 value: 'x']].
db newTransactionDo: [:x | write value: x value: [:y | y setAt: 1 value: 2]].
c that: 'rc6 test_set_at_aba_by_value_holds'
  is: { conflict value: a. content value: 'l' } equals: #('no conflict' #(1 'a' 3)).

seed value: #(1 2 3).
a := db newTransaction.
write value: a value: [:x | x setAt: 0 value: 'a'].
db newTransactionDo: [:x | write value: x value: [:y | y setAt: 0 value: 1.0]].
c that: 'rc6 test_set_at_exact_token_tells_one_from_one_point_zero'
  is: (conflict value: a) equals: { position value: 0. 'db' }.

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
l := (a getRootObject: 'l') setAt: 1 value: 'x'.
before := a _readLog preconditions.
l := l setAt: 1 value: 'y'.
c that: 'rc6 test_set_at_twice_records_once_and_last_value_wins, R9'
  is: { l getAt: 1. a _readLog preconditions = before } equals: #('y' true).
a setRootObject: 'l' value: l.
write value: b value: [:x | x appendLast: 4].
b commit.
c that: 'rc6 test_set_at_twice_records_once_and_last_value_wins'
  is: { conflict value: a. content value: 'l' } equals: #('no conflict' #(1 'y' 3 4)).

"Controller ruling (P-A; D73 amendment 1): an index past the base length names 'my append' only for that
 length, so it records the whole list."
seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
l := ((a getRootObject: 'l') appendLast: 'x') setAt: 3 value: 'y'.
c that: 'rc6 test_set_at_on_own_append_conflicts_when_list_grew, #whole'
  is: { l getAt: 3. fine value: a } equals: { 'y'. { whole } }.
a setRootObject: 'l' value: l.
write value: b value: [:x | x appendLast: 'z'].
b commit.
c that: 'rc6 test_set_at_on_own_append_conflicts_when_list_grew'
  is: { conflict value: a. content value: 'l' } equals: { { whole. 'db' }. #(1 2 3 'z') }.
db newTransactionDo: [:x | write value: x value: [:y | (y appendLast: 'x') setAt: 4 value: 'y']].
c that: 'rc6 test_set_at_on_own_append_conflicts_when_list_grew, serial'
  is: (content value: 'l') equals: #(1 2 3 'z' 'y').

seed value: #(1).
a := db newTransaction. b := db newTransaction.
l := ((((a getRootObject: 'l') extend: #('p' 'q')) appendLast: 'r') setAt: 2 value: 'Q') setAt: 0 value: 10.
c that: 'rc6 test_set_at_on_one_of_several_own_appends, #whole'
  is: { l getAt: 2. a _readLog includes: whole } equals: #('Q' true).
a setRootObject: 'l' value: l.
write value: b value: [:x | x extend: #('z1' 'z2')].
b commit.
c that: 'rc6 test_set_at_on_one_of_several_own_appends'
  is: (conflict value: a) equals: { whole. 'db' }.
db newTransactionDo: [:x | write value: x value: [:y |
  ((((y extend: #('p' 'q')) appendLast: 'r') setAt: 4 value: 'Q') setAt: 0 value: 10)]].
c that: 'rc6 test_set_at_on_one_of_several_own_appends, serial'
  is: (content value: 'l') equals: #(10 'z1' 'z2' 'p' 'Q' 'r').

"--- getAt:: position i exists and equals the base (section 6) ---"

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
l := a getRootObject: 'l'.
c that: 'rc6 test_get_at_pair, the read'
  is: { l getAt: 1. pre value: a value: (position value: 1) } equals: { 2. PBTokens of: 2 }.
a setRootObject: 'l' value: (l appendLast: 4).
write value: b value: [:x | x setAt: 2 value: 'b'].
b commit.
c that: 'rc6 test_get_at_pair, another position'
  is: { conflict value: a. content value: 'l' } equals: #('no conflict' #(1 2 'b' 4)).
a := db newTransaction. b := db newTransaction.
l := a getRootObject: 'l'.
c that: 'rc6 test_get_at_pair, the read again' is: (l getAt: 1) equals: 2.
a setRootObject: 'l' value: (l appendLast: 5).
write value: b value: [:x | x setAt: 1 value: 'b'].
b commit.
c that: 'rc6 test_get_at_pair' is: (conflict value: a) equals: { position value: 1. 'db' }.

seed value: #(1 2 3).
a := db newTransaction.
l := (a getRootObject: 'l') setAt: 1 value: 'x'.
before := a _readLog preconditions.
c that: 'rc6 test_get_at_after_own_set_at_records_nothing'
  is: { l getAt: 1. a _readLog preconditions = before } equals: #('x' true).
a abort.

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
l := (a getRootObject: 'l') appendLast: 'x'.
c that: 'rc6 test_get_at_on_own_append_records_whole, #whole'
  is: { l getAt: 3. fine value: a } equals: { 'x'. { whole } }.
a setRootObject: 'l' value: l.
write value: b value: [:x | x appendLast: 'z'].
b commit.
c that: 'rc6 test_get_at_on_own_append_records_whole' is: (conflict value: a) equals: { whole. 'db' }.

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
l := (a getRootObject: 'l') appendLast: 4.
c that: 'rc6 test_negative_index_records_whole, the own view'
  is: { l getAt: -1. a _readLog includes: whole } equals: #(4 true).
a setRootObject: 'l' value: l.
write value: b value: [:x | x appendLast: 'b'].
b commit.
c that: 'rc6 test_negative_index_records_whole' is: (conflict value: a) equals: { whole. 'db' }.

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x setAt: -1 value: 'a'].
c that: 'rc6 test_negative_set_at_records_whole, #whole' is: (a _readLog includes: whole) equals: true.
write value: b value: [:x | x appendLast: 'b'].
b commit.
c that: 'rc6 test_negative_set_at_records_whole' is: (conflict value: a) equals: { whole. 'db' }.
db newTransactionDo: [:x | write value: x value: [:y | y setAt: -1 value: 'c']].
c that: 'rc6 test_negative_set_at_records_whole, serial' is: (content value: 'l') equals: #(1 2 3 'c').

{ '1'. 1.0. true. nil } do: [:bad |
  seed value: #(1 2 3).
  a := db newTransaction.
  l := a getRootObject: 'l'.
  c that: 'rc6 test_invalid_index_raises_before_recording' , '[' , bad printString , ']'
    is: { [l getAt: bad. 'no error'] on: PBValidationError do: [:err | err return: 'raised'].
      [l setAt: bad value: 1. 'no error'] on: PBValidationError do: [:err | err return: 'raised'].
      fine value: a }
    equals: #('raised' 'raised' #()).
  a abort].

seed value: #(1 2 3).
a := db newTransaction.
c that: 'rc6 test_set_at_invalid_value_raises_before_recording'
  is: { [(a getRootObject: 'l') setAt: 0 value: Object new. 'no error'] on: PBValidationError do: [:err | err return: 'raised'].
    fine value: a }
  equals: #('raised' #()).
a abort.

#(#get #set) do: [:op |
  seed value: #(1 2 3).
  a := db newTransaction. b := db newTransaction.
  l := a getRootObject: 'l'.
  e := [op == #get ifTrue: [l getAt: 3] ifFalse: [l setAt: 3 value: 'x']. 'no error']
    on: PBValidationError do: [:err | err return: ((err messageText includesSubstring: 'out of range') ifTrue: ['out of range'] ifFalse: [err messageText])].
  c that: 'rc6 test_out_of_range_raises_and_records_the_length' , '[' , op , '], the read'
    is: { e. a _readLog includes: whole } equals: #('out of range' true).
  a setRootObject: 'l' value: (l appendLast: 'a').
  write value: b value: [:x | x appendLast: 'b'].
  b commit.
  c that: 'rc6 test_out_of_range_raises_and_records_the_length' , '[' , op , ']'
    is: (conflict value: a) equals: { whole. 'db' }].

"--- structural operations: the whole list (R14, R16, R19) ---"

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x insertAt: 1 value: 'a'].
c that: 'rc6 test_insert_at_conflicts_with_concurrent_append, #whole' is: (a _readLog includes: whole) equals: true.
write value: b value: [:x | x appendLast: 'b'].
b commit.
c that: 'rc6 test_insert_at_conflicts_with_concurrent_append'
  is: { conflict value: a. content value: 'l' } equals: { { whole. 'db' }. #(1 2 3 'b') }.

structurals := {
  'removeAt:' -> [:x | x removeAt: 0]. 'appendFirst:' -> [:x | x appendFirst: 'a'].
  'sliceFrom:to:' -> [:x | x sliceFrom: 0 to: 2]. 'head:' -> [:x | x head: 1]. 'tail:' -> [:x | x tail: 1] }.
structurals do: [:op |
  seed value: #(1 2 3).
  a := db newTransaction. b := db newTransaction.
  write value: a value: op value.
  c that: 'rc6 test_structural_operation_conflicts_with_concurrent_set_at' , '[' , op key , '], #whole'
    is: (a _readLog includes: whole) equals: true.
  write value: b value: [:x | x setAt: 2 value: 'b'].
  b commit.
  c that: 'rc6 test_structural_operation_conflicts_with_concurrent_set_at' , '[' , op key , ']'
    is: (conflict value: a) equals: { whole. 'db' }].

seed value: #(1 2 3).
db newTransactionDo: [:x | write value: x value: [:y | ((((y appendLast: 4) insertAt: 0 value: 0) setAt: 2 value: 'x') removeAt: 1)]].
c that: 'rc6 test_structural_operation_published_as_is_without_concurrent_change'
  is: (content value: 'l') equals: #(0 'x' 3 4).

seed value: #(1 2 3).
a := db newTransaction.
l := (a getRootObject: 'l') insertAt: 0 value: 0.
before := a _readLog preconditions.
e := { l getAt: 1. l getAt: -1 }.
l := l setAt: 2 value: 'x'.
c that: 'rc6 test_reads_after_a_structural_operation_add_nothing'
  is: { e. l size. a _readLog preconditions = before. fine value: a } equals: { #(1 3). 4. true. { whole } }.
a abort.

"Python's len, list(), count, `in` and content_equals; `in` and content_equals are read through do: and
 elements (decision P4-61); then every other read the spec does not list (F19), but indexNames, which records
 #indexDefs only since Task 13 (rc6 B5; precondition_indexes.st)."
readers := {
  'size' -> [:x | x size]. 'elements' -> [:x | x elements]. 'count' -> [:x | x count].
  'contains' -> [:x | | found | found := false. x do: [:v | v = 2 ifTrue: [found := true]]. found].
  'content_equals' -> [:x | x elements = #(1 2 3)].
  'do:' -> [:x | x do: [:v | v]]. 'isEmpty' -> [:x | x isEmpty]. 'notEmpty' -> [:x | x notEmpty].
  'indexes' -> [:x | x indexes]. 'getIndex:' -> [:x | x getIndex: 'none'].
  'asQueryPlan' -> [:x | x asQueryPlan]. 'validate' -> [:x | x validate]. 'state' -> [:x | x state].
  'stateAt: root' -> [:x | x stateAt: 'root'] }.
readers do: [:reader |
  seed value: #(1 2 3).
  a := db newTransaction. b := db newTransaction.
  l := a getRootObject: 'l'.
  reader value value: l.
  c that: 'rc6 test_whole_reads_conflict_with_any_change' , '[' , reader key , '], #whole'
    is: (a _readLog includes: whole) equals: true.
  a setRootObject: 'l' value: (l appendLast: 'a').
  write value: b value: [:x | x setAt: 0 value: 'b'].
  b commit.
  c that: 'rc6 test_whole_reads_conflict_with_any_change' , '[' , reader key , ']'
    is: (conflict value: a) equals: { whole. 'db' }].

seed value: #(1 2 3).
a := db newTransaction.
l := a getRootObject: 'l'.
c that: 'rc6 test_repr_records_nothing'
  is: { l printString beginsWith: 'PBList('. fine value: a } equals: #(true #()).
a abort.

"--- records per version and per transaction (R43-R45) ---"

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
l := a getRootObject: 'l'.
l setAt: 0 value: 'dropped'.
a setRootObject: 'l' value: (l appendLast: 'kept').
write value: b value: [:x | x setAt: 1 value: 'b'].
b commit.
c that: 'rc6 test_unassigned_branch_publishes_nothing_but_its_reads_stay, another position'
  is: { conflict value: a. content value: 'l' } equals: #('no conflict' #(1 'b' 3 'kept')).
a := db newTransaction. b := db newTransaction.
l := a getRootObject: 'l'.
l setAt: 0 value: 'dropped'.
a setRootObject: 'l' value: (l appendLast: 'kept').
write value: b value: [:x | x setAt: 0 value: 'b'].
b commit.
c that: 'rc6 test_unassigned_branch_publishes_nothing_but_its_reads_stay'
  is: (conflict value: a) equals: { position value: 0. 'db' }.

db newTransactionDo: [:x | x setRootObject: 'l' value: ((x newList extend: #(1 2 3)) appendLast: 4)].
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x setAt: 0 value: 'a'].
c that: 'rc6 test_list_committed_with_appends_links_with_a_fresh_record, the base token'
  is: (pre value: a value: (position value: 0)) equals: (PBTokens of: 1).
write value: b value: [:x | x setAt: 0 value: 'b'].
b commit.
c that: 'rc6 test_list_committed_with_appends_links_with_a_fresh_record'
  is: (conflict value: a) equals: { position value: 0. 'db' }.

seed value: #(1 2).
a := db newTransaction.
a setRootObject: 'm' value: ((a getRootObject: 'l') appendLast: 3).
c that: 'rc6 test_set_root_object_of_another_root_replaces, #root of m'
  is: (a _readLog includes: (PBUnit kind: #root root: 'm' key: nil index: nil)) equals: true.
c that: 'rc6 test_set_root_object_of_another_root_replaces'
  is: { conflict value: a. content value: 'm' } equals: #('no conflict' #(1 2 3)).

"--- A-1: an own-appended position named by a set takes the whole list; the state published is serial ---"

seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | (x appendLast: 7) setAt: 3 value: 8].
c that: 'A-1: the set of an own-appended position records #whole' is: (fine value: a) equals: { whole }.
write value: b value: [:x | x appendLast: 9].
b commit.
c that: 'A-1: the commit conflicts on #whole and the published state is a serial one (B alone)'
  is: { conflict value: a. content value: 'l' } equals: { { whole. 'db' }. #(1 2 3 9) }.
db newTransactionDo: [:x | write value: x value: [:y | (y appendLast: 7) setAt: 4 value: 8]].
c that: 'A-1: A retried after B gives the serial state B then A'
  is: (content value: 'l') equals: #(1 2 3 9 8).

"--- rc6 test_precondition_roots.py test_reads_record_their_units, whole: an object root, a plain one, an absent
 one, the names, and the collection roots (a Dictionary, a Set, a List), which record #rootPresence only ---"

db newTransactionDo: [:x |
  x setRootObject: 'o' value: (x newObject: { 'v' -> 1 }). x setRootObject: 'plain' value: 3.
  x setRootObject: 'c' value: x newDictionary. x setRootObject: 's' value: x newSet. x setRootObject: 'l' value: x newList].
tr := db newTransaction.
o := tr getRootObject: 'o'.
pcoll := tr getRootObject: 'c'.
s := tr getRootObject: 's'.
tr getRootObject: 'plain'.
tr getRootObject: 'missing'.
tr rootNames.
l := tr getRootObject: 'l'.
c that: 'rc6 test_reads_record_their_units'
  is: {
    pre value: tr value: (PBUnit kind: #root root: 'o' key: nil index: nil).
    pre value: tr value: (PBUnit kind: #root root: 'plain' key: nil index: nil).
    pre value: tr value: (PBUnit kind: #root root: 'missing' key: nil index: nil).
    #('c' 's' 'l') collect: [:r | pre value: tr value: (PBUnit kind: #rootPresence root: r key: nil index: nil)].
    #('c' 's' 'l') collect: [:r | (tr _readLog includes: (PBUnit kind: #whole root: r key: nil index: nil))
      or: [tr _readLog includes: (PBUnit kind: #root root: r key: nil index: nil)]].
    (tr _readLog preconditions anySatisfy: [:each | each key kind == #rootNames]) }
  equals: {
    o pointer. PBKeys exactToken: 3. PBTokens absent.
    { pcoll class typeName. s class typeName. l class typeName }.
    #(false false false). true }.
tr abort.

space close.

"Two linked appends in one gated round (group mode): both commit, the second reapplied on the first's root,
 so the list holds the base items and both appended values, each once, in the round's order."
space := ListGateSpace storage: (PBFileStorage path: (base / 'group') pathString).
db := space newDatabase: 'db'.
seed value: #(1 2 3).
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x appendLast: 'a'].
write value: b value: [:x | x appendLast: 'b'].
space publisher gate: 2.
space _traceCommits: true.
l := ({ b. a } collect: [:x | ListCommitter new asActor commit: x]) collect: [:f | f waitWithin: 120000].
e := content value: 'l'.
c that: 'rc6 test_append_last_concurrent_both_kept_commit_order, in one group round: both appended after the base'
  is: { l asArray. e size. (e first: (e size min: 3)) asArray.
    ((e allButFirst: (e size min: 3)) asArray asSortedCollection: [:x :y | x printString <= y printString]) asArray.
    (space _commitTrace count: [:ev | ev first == #reapplied and: [ev last == true]]) >= 1 }
  equals: #(#('ok' 'ok') 5 #(1 2 3) #('a' 'b') true).
space close.
c report displayNl
] ensure: [base deleteAll].
