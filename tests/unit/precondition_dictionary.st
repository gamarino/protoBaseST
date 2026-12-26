"EXPECT: ok 154"
"Dictionary and HashDictionary under the precondition model (phase 4, Task 9; proto_db v2.0.0rc6 spec
 sections 5 and 6, D51, R17, R34, R66; ported from tests/unit/test_precondition_dictionary.py, with the
 dictionary rows of test_precondition_sets.py, test_dictionary.py and test_transactions.py).

 One pair per row of the Dictionary and HashDictionary tables, for both classes: the operation against a
 concurrent change of the same key (a conflict naming the unit) and of another key (both published).
 Interleavings are explicit: open A, open B, commit B, commit A. A root read from the transaction is a
 linked copy (linked_collections.st): its key reads and writes record #key, every other read records
 #whole (pre-flight F19: the reads the spec does not list), and its record of intentions is reapplied per
 key on the current collection at commit (R34).
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function, in the standalone mode
 (rc6 runs them in its group and cluster modes too: Tasks 10 and 19)."
Import from: 'protobase'.
Import from: '_check'.

"A file storage that records the pointer of every atom it loads (rc6's CountingStorage)."
PBFileStorage subclass: #DictCountingStorage instanceVariableNames: 'reads'.
DictCountingStorage >> reads
  reads isNil ifTrue: [reads := OrderedCollection new].
  ^ reads.
DictCountingStorage >> reset
  reads := OrderedCollection new.
DictCountingStorage >> _pbLoad: aPointer into: anAtom within: aChain
  self reads addLast: aPointer.
  ^ super _pbLoad: aPointer into: anAtom within: aChain.

"Subclasses overriding a listed read (rc6 _DictionaryOverridingGet): object roots (N5)."
PBDictionary subclass: #DictOverridingGet.
DictOverridingGet class >> typeName
  ^ 'tests.precondition_dictionary.DictionaryOverridingGet'.
DictOverridingGet >> getAt: aKey default: aDefault
  ^ aDefault.
PBHashDictionary subclass: #HashDictOverridingGet.
HashDictOverridingGet class >> typeName
  ^ 'tests.precondition_dictionary.HashDictionaryOverridingGet'.
HashDictOverridingGet >> getAt: aKey default: aDefault
  ^ aDefault.

| c base space db classes key whole seed content write conflict a b d tr e stored large n fine typed moved
  storage sdb readers cases overriding snap |
c := Check new.
base := FileSystem temp / ('pbst-precondition-dictionary-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
space := PBObjectSpace storage: (PBFileStorage path: (base / 'main') pathString).
db := space newDatabase: 'db'.
"{ label. the factory selector of a transaction }: rc6's CLASSES."
classes := { { 'Dictionary'. #newDictionary }. { 'HashDictionary'. #newHashDictionary } }.
key := [:k | PBUnit kind: #key root: 'd' key: k index: nil].
whole := PBUnit kind: #whole root: 'd' key: nil index: nil.
"Sets the root d to a new collection made by aSelector holding the associations anArray."
seed := [:aSelector :anArray |
  db newTransactionDo: [:x | | coll |
    coll := x perform: aSelector.
    anArray do: [:each | coll := coll setAt: each key value: each value].
    x setRootObject: 'd' value: coll]].
"The content of d, as sorted 'key=value' Strings (a HashDictionary has no key order)."
content := [| out |
  out := OrderedCollection new.
  db newTransactionDo: [:x | (x getRootObject: 'd') items do: [:each |
    out add: each key printString , '=' , each value printString]].
  out asSortedCollection asArray].
write := [:aTr :aBlock | aTr setRootObject: 'd' value: (aBlock value: (aTr getRootObject: 'd'))].
"The unit of the conflict aTr's commit signals ({ unit. database }), or 'no conflict'."
conflict := [:aTr | [aTr commit. 'no conflict'] on: PBConflictError do: [:err | err return: { err unit. err database }]].

classes do: [:cls | | sel lbl |
  lbl := cls first.
  sel := cls last.

  "--- section 5: writes ---"

  seed value: sel value: { 'a' -> 0 }.
  a := db newTransaction. b := db newTransaction.
  write value: a value: [:x | x setAt: 'k' value: 1].
  write value: b value: [:x | x setAt: 'j' value: 2].
  b commit.
  c that: 'rc6 test_set_at_other_key_no_conflict_both_present' , '[' , lbl , ']'
    is: { conflict value: a. content value } equals: { 'no conflict'. #('''a''=0' '''j''=2' '''k''=1') }.

  seed value: sel value: { 'k' -> 0 }.
  a := db newTransaction. b := db newTransaction.
  write value: a value: [:x | x setAt: 'k' value: 1].
  write value: b value: [:x | x setAt: 'k' value: 2].
  b commit.
  c that: 'rc6 test_set_at_same_key_conflicts' , '[' , lbl , ']'
    is: { conflict value: a. content value } equals: { { key value: 'k'. 'db' }. #('''k''=2') }.

  seed value: sel value: { 'a' -> 0 }.
  a := db newTransaction. b := db newTransaction.
  write value: a value: [:x | x setAt: 'k' value: 1].
  write value: b value: [:x | x setAt: 'k' value: 1].
  b commit.
  c that: 'rc6 test_insert_same_new_key_conflicts_even_same_value' , '[' , lbl , ']'
    is: (conflict value: a) equals: { key value: 'k'. 'db' }.

  seed value: sel value: { 'k' -> 0. 'j' -> 0 }.
  a := db newTransaction. b := db newTransaction.
  write value: a value: [:x | x removeAt: 'k'].
  write value: b value: [:x | x setAt: 'j' value: 5].
  b commit.
  c that: 'rc6 test_remove_at_other_key_no_conflict' , '[' , lbl , ']'
    is: { conflict value: a. content value } equals: { 'no conflict'. #('''j''=5') }.

  seed value: sel value: { 'k' -> 0 }.
  a := db newTransaction. b := db newTransaction.
  write value: a value: [:x | x removeAt: 'k'].
  write value: b value: [:x | x setAt: 'k' value: 5].
  b commit.
  c that: 'rc6 test_remove_at_same_key_conflicts' , '[' , lbl , ']'
    is: { conflict value: a. content value } equals: { { key value: 'k'. 'db' }. #('''k''=5') }.

  seed value: sel value: { 'a' -> 0 }.
  a := db newTransaction. b := db newTransaction.
  write value: a value: [:x | x removeAt: 'k'].
  write value: b value: [:x | x setAt: 'k' value: 5].
  b commit.
  c that: 'rc6 test_remove_at_absent_key_conflicts_with_concurrent_insert' , '[' , lbl , ']'
    is: (conflict value: a) equals: { key value: 'k'. 'db' }.

  "--- section 6: reads ---"

  seed value: sel value: { 'k' -> 1. 'j' -> 1 }.
  a := db newTransaction. b := db newTransaction.
  d := a getRootObject: 'd'.
  a setRootObject: 'd' value: (d setAt: 'x' value: (d getAt: 'k') + 1).
  write value: b value: [:x | x setAt: 'j' value: 2].
  b commit.
  c that: 'rc6 test_get_at_then_other_key_change_no_conflict' , '[' , lbl , ']'
    is: { conflict value: a. content value } equals: { 'no conflict'. #('''j''=2' '''k''=1' '''x''=2') }.

  seed value: sel value: { 'k' -> 1 }.
  a := db newTransaction. b := db newTransaction.
  d := a getRootObject: 'd'.
  a setRootObject: 'd' value: (d setAt: 'x' value: (d getAt: 'k') + 1).
  write value: b value: [:x | x setAt: 'k' value: 2].
  b commit.
  e := conflict value: a.
  c that: 'rc6 test_get_at_same_key_change_conflicts' , '[' , lbl , ']' is: e equals: { key value: 'k'. 'db' }.

  seed value: sel value: { 'a' -> 0 }.
  a := db newTransaction. b := db newTransaction.
  d := a getRootObject: 'd'.
  c that: 'an absent key reads nil[' , lbl , ']' is: (d getAt: 'k') equals: nil.
  a setRootObject: 'd' value: (d setAt: 'x' value: 1).
  write value: b value: [:x | x setAt: 'k' value: 2].
  b commit.
  c that: 'rc6 test_get_at_absent_then_concurrent_insert_conflicts' , '[' , lbl , ']'
    is: (conflict value: a) equals: { key value: 'k'. 'db' }.

  "test_get_is_get_at_with_the_same_key_unit: rc6's get(k) is getAt:default: here."
  seed value: sel value: { 'k' -> 1. 'j' -> 1 }.
  a := db newTransaction. b := db newTransaction.
  d := a getRootObject: 'd'.
  c that: 'getAt:default: answers the value or the default[' , lbl , ']'
    is: { d getAt: 'k' default: nil. d getAt: 'absent' default: nil. d getAt: 'absent' default: 7 } equals: #(1 nil 7).
  c that: 'getAt:default: records the key units read, no other[' , lbl , ']'
    is: { a _readLog includes: (key value: 'k'). a _readLog includes: (key value: 'absent').
      a _readLog includes: (key value: 'j') } equals: #(true true false).
  a setRootObject: 'd' value: (d setAt: 'x' value: (d getAt: 'k' default: nil) + 1).
  write value: b value: [:x | x setAt: 'j' value: 2].
  b commit.
  c that: 'rc6 test_get_is_get_at_with_the_same_key_unit' , ', another key[' , lbl , ']'
    is: { conflict value: a. content value } equals: { 'no conflict'. #('''j''=2' '''k''=1' '''x''=2') }.
  a := db newTransaction. b := db newTransaction.
  d := a getRootObject: 'd'.
  a setRootObject: 'd' value: (d setAt: 'y' value: (d getAt: 'k' default: nil)).
  write value: b value: [:x | x setAt: 'k' value: 5].
  b commit.
  c that: 'rc6 test_get_is_get_at_with_the_same_key_unit' , ', the same key[' , lbl , ']'
    is: (conflict value: a) equals: { key value: 'k'. 'db' }.
  overriding := lbl = 'Dictionary' ifTrue: [DictOverridingGet] ifFalse: [HashDictOverridingGet].
  c that: 'rc6 test_get_is_get_at_with_the_same_key_unit' , ', an overriding subclass is no collection[' , lbl , ']'
    is: (PBLinking isFineGrained: overriding) equals: false.

  "test_has_same_pair (rc6's has and in are one message here: has:)"
  seed value: sel value: { 'k' -> 1. 'j' -> 1 }.
  a := db newTransaction. b := db newTransaction.
  d := a getRootObject: 'd'.
  c that: 'has: answers presence[' , lbl , ']' is: { d has: 'k'. d has: 'absent' } equals: #(true false).
  a setRootObject: 'd' value: (d setAt: 'x' value: 1).
  write value: b value: [:x | x setAt: 'j' value: 2].
  b commit.
  c that: 'rc6 test_has_same_pair' , ', another key[' , lbl , ']' is: (conflict value: a) equals: 'no conflict'.
  a := db newTransaction. b := db newTransaction.
  d := a getRootObject: 'd'.
  d has: 'absent'.
  a setRootObject: 'd' value: (d setAt: 'y' value: 1).
  write value: b value: [:x | x setAt: 'absent' value: 2].
  b commit.
  c that: 'rc6 test_has_same_pair' , ', the same key[' , lbl , ']'
    is: (conflict value: a) equals: { key value: 'absent'. 'db' }.

  "test_iteration_conflicts_with_any_change, with every read the spec does not list (F19): keysAndValuesDo:,
   isEmpty, notEmpty, indexes, getIndex:, asQueryPlan, validate. indexNames records #indexDefs only since Task 13
   (rc6 B5), checked in precondition_indexes.st."
  readers := {
    'items' -> [:x | x items]. 'keys' -> [:x | x keys]. 'values' -> [:x | x values]. 'elements' -> [:x | x elements].
    'do:' -> [:x | x do: [:v | v]]. 'size' -> [:x | x size]. 'count' -> [:x | x count].
    'keysAndValuesDo:' -> [:x | x keysAndValuesDo: [:k :v | k]]. 'isEmpty' -> [:x | x isEmpty].
    'notEmpty' -> [:x | x notEmpty]. 'indexes' -> [:x | x indexes].
    'getIndex:' -> [:x | x getIndex: 'none']. 'asQueryPlan' -> [:x | x asQueryPlan].
    'validate' -> [:x | x validate]. 'state' -> [:x | x state]. 'stateAt: count' -> [:x | x stateAt: 'count'].
    'stateAt: root' -> [:x | x stateAt: 'root'] }.
  readers do: [:reader |
    seed value: sel value: { 'k' -> 1. 'j' -> 1 }.
    a := db newTransaction. b := db newTransaction.
    d := a getRootObject: 'd'.
    reader value value: d.
    c that: reader key , ' records #whole[' , lbl , ']' is: (a _readLog includes: whole) equals: true.
    a setRootObject: 'd' value: (d setAt: 'x' value: 1).
    write value: b value: [:x | x setAt: 'other' value: 2].
    b commit.
    c that: 'rc6 test_iteration_conflicts_with_any_change' , '[' , reader key , '][' , lbl , ']'
      is: { conflict value: a. content value } equals: { { whole. 'db' }. #('''j''=1' '''k''=1' '''other''=2') }].

  "test_precondition_sets.py test_dictionary_invalid_key_raises_validation_error"
  seed value: sel value: { 'k' -> 1 }.
  tr := db newTransaction.
  d := tr getRootObject: 'd'.
  c that: 'rc6 test_dictionary_invalid_key_raises_validation_error' , '[getAt:][' , lbl , ']'
    isTrue: ([d getAt: #(1). false] on: PBValidationError do: [:err | err return: true]).
  c that: 'rc6 test_dictionary_invalid_key_raises_validation_error' , '[has:][' , lbl , ']'
    isTrue: ([d has: #(1). false] on: PBValidationError do: [:err | err return: true]).
  c that: 'rc6 test_dictionary_invalid_key_raises_validation_error' , '[setAt:value:][' , lbl , ']'
    isTrue: ([d setAt: #(1) value: 1. false] on: PBValidationError do: [:err | err return: true]).
  c that: 'an invalid key records no unit[' , lbl , ']'
    is: (tr _readLog preconditions collect: [:each | each key kind]) asArray equals: #(#rootPresence).
  tr abort.

  "test_reapplied_dictionary_keeps_the_exact_key_form (R34: 10 and 10.0 are one key of two forms)"
  moved := [db newTransactionDo: [:x | x setRootObject: 'other' value: ((x getRootObject: 'other') ifNil: [0]) + 1]].
  typed := [| out |
    out := OrderedCollection new.
    db newTransactionDo: [:x | (x getRootObject: 'd') items do: [:each |
      out add: each key class name , ' ' , each key printString , '=' , each value printString]].
    out asSortedCollection asArray].
  cases := {
    { 'remove_then_set'. { 10 -> 'a'. 'o' -> 0 }. [:x | (x removeAt: 10) setAt: 10.0 value: 'b'] }.
    { 'first_set_creates'. { 'o' -> 0 }. [:x | (x setAt: 10.0 value: 'a') setAt: 10 value: 'b'] }.
    { 'set_remove_set'. { 'o' -> 0 }. [:x | (((x setAt: 10 value: 'a') removeAt: 10) setAt: 10.0 value: 'b') setAt: 10 value: 'c'] }.
    { 'present_set_keeps'. { 10 -> 'a'. 'o' -> 0 }. [:x | x setAt: 10.0 value: 'b'] }.
    { 'remove_last'. { 10 -> 'a'. 'o' -> 0 }. [:x | (x setAt: 10.0 value: 'b') removeAt: 10] } }.
  cases do: [:case | | serial |
    "The serial outcome: the transaction's operations on the base, published as is."
    seed value: sel value: (case at: 2).
    db newTransactionDo: [:x | write value: x value: (case at: 3)].
    serial := typed value.
    seed value: sel value: (case at: 2).
    a := db newTransaction.
    write value: a value: (case at: 3).
    moved value.
    c that: 'rc6 test_reapplied_dictionary_keeps_the_exact_key_form' , '[' , (case at: 1) , '][' , lbl , ']'
      is: { conflict value: a. typed value } equals: { 'no conflict'. serial }].

  "test_escalation_past_the_limit_makes_the_reads_one_whole_collection_unit (R66)"
  { 'at the limit'. 'past the limit' } do: [:reads | | items |
    n := reads = 'at the limit' ifTrue: [PBReadLog escalationLimit] ifFalse: [PBReadLog escalationLimit + 1].
    items := (0 to: n - 1) collect: [:i | ('k' , (String new: 4 - i printString size withAll: $0) , i printString) -> i].
    seed value: sel value: (items asArray copyWith: 'other' -> 0).
    a := db newTransaction. b := db newTransaction.
    d := a getRootObject: 'd'.
    c that: 'every key reads its value[' , reads , '][' , lbl , ']'
      is: (items allSatisfy: [:each | (d getAt: each key) = each value]) equals: true.
    fine := (a _readLog preconditions select: [:each | each key root = 'd' and: [each key kind == #key]]) size.
    a setRootObject: 'w' value: n.
    write value: b value: [:x | x setAt: 'other' value: 1].
    b commit.
    reads = 'at the limit'
      ifTrue: [
        c that: 'rc6 test_escalation_past_the_limit_makes_the_reads_one_whole_collection_unit' , '[at the limit][' , lbl , ']'
          is: { fine. a _readLog isWhole: 'd'. conflict value: a. db newTransaction getRootObject: 'w' }
          equals: { PBReadLog escalationLimit. false. 'no conflict'. n }]
      ifFalse: [
        c that: 'rc6 test_escalation_past_the_limit_makes_the_reads_one_whole_collection_unit' , '[past the limit][' , lbl , ']'
          is: { fine. a _readLog isWhole: 'd'. conflict value: a. db newTransaction getRootObject: 'w' }
          equals: { 0. true. { whole. 'db' }. PBReadLog escalationLimit }]]].

"test_key_at_position_conflicts_with_any_change (R17; Dictionary only, F17)"
{ 'keyAtPosition:'. 'positionOf:' } do: [:read |
  seed value: #newDictionary value: { 'a' -> 1. 'b' -> 2. 'c' -> 3 }.
  a := db newTransaction. b := db newTransaction.
  d := a getRootObject: 'd'.
  read = 'keyAtPosition:'
    ifTrue: [c that: 'keyAtPosition: answers the keys' is: { d keyAtPosition: 0. d keyAtPosition: 1. d keyAtPosition: 2. d keyAtPosition: -1 }
      equals: #('a' 'b' 'c' 'c')]
    ifFalse: [c that: 'positionOf: answers the positions' is: { d positionOf: 'a'. d positionOf: 'b'. d positionOf: 'c' } equals: #(0 1 2)].
  c that: read , ' records #whole' is: (a _readLog includes: whole) equals: true.
  a setRootObject: 'd' value: (d setAt: 'x' value: 1).
  write value: b value: [:x | x setAt: 'zz' value: 2].
  b commit.
  c that: 'rc6 test_key_at_position_conflicts_with_any_change' , '[' , read , ']'
    is: (conflict value: a) equals: { whole. 'db' }].

"test_boxed_value_compared_by_box_pointer (D51): a Dictionary's large value is compared by its box's pointer,
 never read at commit; a HashDictionary's is inline, compared by its exact token."
storage := DictCountingStorage path: (base / 'counting') pathString atomCacheEntries: 0.
sdb := (PBObjectSpace storage: storage) newDatabase: 'db'.
large := String new: _PBTree valueBoxMin * 8 withAll: $x.
classes do: [:cls | | probe |
  sdb newTransactionDo: [:x | x setRootObject: 'd' value: (((x perform: cls last) setAt: 'big' value: large) setAt: 'j' value: 0)].
  probe := sdb newTransaction.
  stored := (probe getRootObject: 'd') _storedAt: 'big'.
  probe abort.
  a := sdb newTransaction. b := sdb newTransaction.
  d := a getRootObject: 'd'.
  c that: 'has: big[' , cls first , ']' is: (d has: 'big') equals: true.
  a setRootObject: 'd' value: (d setAt: 'x' value: 2).
  b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'j' value: 2).
  b commit.
  cls first = 'Dictionary'
    ifTrue: [c that: 'rc6 test_boxed_value_compared_by_box_pointer' , ', the box[Dictionary]'
      is: { stored class. a _readLog expectedFor: (key value: 'big') ifAbsent: [nil] } equals: { PBValueBox. stored pointer }]
    ifFalse: [c that: 'rc6 test_boxed_value_compared_by_box_pointer' , ', inline[HashDictionary]'
      is: { stored isString. (a _readLog expectedFor: (key value: 'big') ifAbsent: [nil]) = (PBTokens of: large) } equals: #(true true)].
  storage reset.
  c that: 'rc6 test_boxed_value_compared_by_box_pointer' , ', the commit[' , cls first , ']'
    is: (conflict value: a) equals: 'no conflict'.
  cls first = 'Dictionary' ifTrue: [
    c that: 'rc6 test_boxed_value_compared_by_box_pointer' , ', the box is not read[Dictionary]'
      is: (storage reads includes: stored pointer) equals: false].
  c that: 'rc6 test_boxed_value_compared_by_box_pointer' , ', the content[' , cls first , ']'
    is: (sdb newTransaction getRootObject: 'd') items size equals: 3].

"--- test_dictionary.py: the record of intentions ---"

"test_every_call_is_logged: every call logs, on an unlinked loaded dictionary too, also when nothing changes."
seed value: #newDictionary value: { 'a' -> 1 }.
d := (((((db snapshotAt: db history first) getRootObject: 'd') setAt: 'b' value: 2) removeAt: 'a') removeAt: 'q') setAt: 'b' value: 2.
c that: 'rc6 test_every_call_is_logged'
  is: d _changes equals: #(#('set' 'b' 2) #('remove' 'a') #('remove' 'q') #('set' 'b' 2)).

"test_reapply_per_key: on a loaded snapshot (k 1, j 5), theirs sets k 2 and x 9, mine sets k 3, removes j and
 sets y 4; mine reapplied on theirs."
seed value: #newDictionary value: { 'k' -> 1. 'j' -> 5 }.
snap := (db snapshotAt: db history first) getRootObject: 'd'.
e := (snap setAt: 'k' value: 2) setAt: 'x' value: 9.
d := ((snap setAt: 'k' value: 3) removeAt: 'j') setAt: 'y' value: 4.
c that: 'rc6 test_reapply_per_key'
  is: ((d _reappliedOn: e) items collect: [:each | each key -> each value]) asArray
  equals: { 'k' -> 3. 'x' -> 9. 'y' -> 4 }.

"test_blind_remove_wins_over_concurrent_insert: mine removes j, absent in the snapshot (a no-op logged as an
 intention); reapplied on theirs, which inserted j, it removes it."
seed value: #newDictionary value: { 'a' -> 1 }.
snap := (db snapshotAt: db history first) getRootObject: 'd'.
e := snap setAt: 'j' value: 5.
d := snap removeAt: 'j'.
c that: 'rc6 test_blind_remove_wins_over_concurrent_insert'
  is: ((d _reappliedOn: e) items collect: [:each | each key -> each value]) asArray equals: { 'a' -> 1 }.

"--- test_transactions.py: linked roots at commit ---"

"test_read_root_reapplies_its_changes_on_a_concurrent_replacement"
seed value: #newDictionary value: { 'a' -> 1 }.
a := db newTransaction.
a setRootObject: 'd' value: ((a getRootObject: 'd') setAt: 'b' value: 2).
db newTransactionDo: [:x | x setRootObject: 'd' value: (x newDictionary setAt: 'z' value: 1)].
e := conflict value: a.
c that: 'rc6 test_read_root_reapplies_its_changes_on_a_concurrent_replacement'
  is: { e. content value } equals: { 'no conflict'. #('''b''=2' '''z''=1') }.

"test_read_root_conflicts_when_a_concurrent_replacement_changes_a_read_key"
seed value: #newDictionary value: { 'a' -> 1 }.
a := db newTransaction.
d := a getRootObject: 'd'.
a setRootObject: 'd' value: (d setAt: 'b' value: (d getAt: 'a')).
db newTransactionDo: [:x | x setRootObject: 'd' value: (x newDictionary setAt: 'z' value: 1)].
c that: 'rc6 test_read_root_conflicts_when_a_concurrent_replacement_changes_a_read_key'
  is: { conflict value: a. content value } equals: { { key value: 'a'. 'db' }. #('''z''=1') }.

"test_unchanged_read_root_written_back_wins_as_written: a removal through the linked root, its snapshot
 current, is published as written."
seed value: #newDictionary value: { 'a' -> 1. 'b' -> 2 }.
db newTransactionDo: [:x | x setRootObject: 'd' value: ((x getRootObject: 'd') removeAt: 'a')].
c that: 'rc6 test_unchanged_read_root_written_back_wins_as_written'
  is: (db newTransaction getRootObject: 'd') keys equals: #('b').

"A linked root written back unchanged records #rootPresence only and publishes the same record."
seed value: #newDictionary value: { 'a' -> 1 }.
a := db newTransaction.
d := a getRootObject: 'd'.
a setRootObject: 'd' value: d.
c that: 'a linked root written back unchanged records #rootPresence only'
  is: { (a _readLog preconditions collect: [:each | each key kind]) asArray. conflict value: a. content value }
  equals: { #(#rootPresence). 'no conflict'. #('''a''=1') }.

"test_linked_writes_of_two_transactions_both_survive"
seed value: #newDictionary value: { 'a' -> 1 }.
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x setAt: 'x' value: 1].
write value: b value: [:x | x setAt: 'y' value: 2].
a commit.
c that: 'rc6 test_linked_writes_of_two_transactions_both_survive'
  is: { conflict value: b. content value } equals: { 'no conflict'. #('''a''=1' '''x''=1' '''y''=2') }.

"A linked write over a concurrent addIndex: conflicts on #indexDefs, the definitions of its base (phase 4,
 Task 13, rc6 R25, decision P4-41; it conflicts on its own unit, never on #whole)."
seed value: #newDictionary value: { 'a' -> 1 }.
a := db newTransaction.
write value: a value: [:x | x setAt: 'b' value: 2].
db newTransactionDo: [:x | x setRootObject: 'd' value: ((x getRootObject: 'd') addIndex: (PBEqualityIndex name: 'by' keySpec: PBKeySpec element))].
e := [a commit. nil] on: PBConflictError do: [:err | err return: err].
c that: 'a linked write over a concurrent addIndex: conflicts on #indexDefs'
  is: { e unit. e messageText }
  equals: { PBUnit kind: #indexDefs root: 'd' key: nil index: nil.
    'The index definitions of root ''d'' of database ''db'' was changed by a concurrent commit (unit INDEX_DEFS)' }.

c report
] ensure: [base deleteAll].
