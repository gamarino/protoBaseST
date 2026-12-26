"EXPECT: ok 61"
"Object roots, absent roots and the root names under the precondition model (phase 4, Task 8; proto_db
 v2.0.0rc6 transactions.py get_root_object, set_root_object, remove_root_object, root_names,
 _record_root_read, _observe_root, _root_violation; ported from tests/unit/test_precondition_roots.py and the
 root rows of tests/unit/test_transactions.py; rc6 spec R1, R2, R7, R8, R9, R11, R36).

 Every root write compares against the root's value in the transaction's base: a blind write no longer
 lets the last writer win, and a collection assigned with setRootObject:value: replaces the root,
 compared against the base, instead of being merged (R11). Interleavings are explicit: open A, open B,
 commit B, commit A.
  - An object root's read or write records #root with the token of its base value (R2, R8); an absent
    root records #root #absent; a root the transaction wrote reads its own value and records nothing (R9).
  - A collection root's read records #rootPresence, expecting the type name of its class, and answers a
    linked copy whose reads record their own units (Task 9, linked_collections.st); a concurrent
    replacement by another class or by a plain value conflicts on #rootPresence (R12).
  - rootNames records #rootNames with the token of the base's name tuple: a concurrent creation or removal
    conflicts, a change of a value does not.
  - The conflict names its unit and the database (R36), with rc6's text (_root_violation).
  - rootNamesAfter: and mutableNamesAfter: are on the snapshot and the version view only (rc6
    iter_root_names(after=), pre-flight F16).
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function, in the standalone mode
 (rc6 runs them in its group and cluster modes too: Tasks 10 and 19)."
Import from: 'protobase'.
Import from: '_check'.

| c base space db a b t root read conflict outcome e o pre snap entry names before |
c := Check new.
base := FileSystem temp / ('pbst-precondition-roots-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space newDatabase: 'db'.
root := [:n | PBUnit kind: #root root: n key: nil index: nil].
read := [:n | db newTransaction getRootObject: n].
"The PBConflictError a commit signals, or nil."
conflict := [:aTr | [aTr commit. nil] on: PBConflictError do: [:err | err return: err]].
"{ unit. database } of a conflict, or 'no conflict'."
outcome := [:err | err isNil ifTrue: ['no conflict'] ifFalse: [{ err unit. err database }]].

"test_object_root_write_conflicts_with_concurrent_write"
db newTransactionDo: [:x | x setRootObject: 'o' value: (x newObject: { 'v' -> 0 })].
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'o' value: (a newObject: { 'v' -> 1 }).
b setRootObject: 'o' value: (b newObject: { 'v' -> 2 }).
b commit.
e := conflict value: a.
c that: 'rc6 test_object_root_write_conflicts_with_concurrent_write'
  is: { outcome value: e. (read value: 'o') at: 'v' } equals: { { root value: 'o'. 'db' }. 2 }.
c that: 'the text of a changed root is rc6''s'
  is: (e isNil ifTrue: [nil] ifFalse: [e messageText])
  equals: 'Root ''o'' of database ''db'' was changed by a concurrent commit (unit ROOT)'.
c that: 'the conflicting transaction is aborted' is: a isActive equals: false.

"test_object_roots_different_names_no_conflict"
db newTransactionDo: [:x | x setRootObject: 'o1' value: 0. x setRootObject: 'o2' value: 0].
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'o1' value: 1.
b setRootObject: 'o2' value: 2.
b commit.
e := conflict value: a.
c that: 'rc6 test_object_roots_different_names_no_conflict'
  is: { outcome value: e. read value: 'o1'. read value: 'o2' } equals: { 'no conflict'. 1. 2 }.

"test_object_root_attribute_writes_conflict (R2: no per-attribute merge)"
db newTransactionDo: [:x | x setRootObject: 'o' value: (x newObject: { 'x' -> 0. 'y' -> 0 })].
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'o' value: ((a getRootObject: 'o') with: 'x' value: 1).
b setRootObject: 'o' value: ((b getRootObject: 'o') with: 'y' value: 1).
b commit.
e := conflict value: a.
o := read value: 'o'.
c that: 'rc6 test_object_root_attribute_writes_conflict'
  is: { outcome value: e. o at: 'x'. o at: 'y' } equals: { { root value: 'o'. 'db' }. 0. 1 }.

"test_absent_root_create_conflicts_with_concurrent_create (blind: never read, compared with the absent base)"
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'n' value: 1.
b setRootObject: 'n' value: 2.
b commit.
e := conflict value: a.
c that: 'rc6 test_absent_root_create_conflicts_with_concurrent_create'
  is: { outcome value: e. read value: 'n' } equals: { { root value: 'n'. 'db' }. 2 }.

"test_remove_root_conflicts_with_concurrent_write"
db newTransactionDo: [:x | x setRootObject: 'x' value: 1].
a := db newTransaction.
b := db newTransaction.
a removeRootObject: 'x'.
b setRootObject: 'x' value: 2.
b commit.
e := conflict value: a.
c that: 'rc6 test_remove_root_conflicts_with_concurrent_write'
  is: { outcome value: e. read value: 'x' } equals: { { root value: 'x'. 'db' }. 2 }.

"test_remove_of_an_absent_root_conflicts_with_a_concurrent_create"
a := db newTransaction.
b := db newTransaction.
a removeRootObject: 'gone'.
c that: 'removing an absent root records #absent'
  is: (a _readLog expectedFor: (root value: 'gone') ifAbsent: ['none']) equals: PBTokens absent.
b setRootObject: 'gone' value: 2.
b commit.
c that: 'rc6 test_remove_of_an_absent_root_conflicts_with_a_concurrent_create'
  is: (outcome value: (conflict value: a)) equals: { root value: 'gone'. 'db' }.

"test_root_names_conflicts_on_concurrent_create"
space close.
space := PBObjectSpace storage: (PBFileStorage path: (base / 'names') pathString).
db := space newDatabase: 'db'.
read := [:n | db newTransaction getRootObject: n].
db newTransactionDo: [:x | x setRootObject: 'a' value: 1].
a := db newTransaction.
b := db newTransaction.
c that: 'A lists the root names' is: a rootNames asArray equals: #('a').
a setRootObject: 'count' value: a rootNames size.
b setRootObject: 'z' value: 1.
b commit.
e := conflict value: a.
c that: 'rc6 test_root_names_conflicts_on_concurrent_create'
  is: (outcome value: e) equals: { PBUnit kind: #rootNames root: nil key: nil index: nil. 'db' }.
c that: 'the text of changed root names is rc6''s'
  is: (e isNil ifTrue: [nil] ifFalse: [e messageText])
  equals: 'The root names of database ''db'' were changed by a concurrent commit (unit ROOT_NAMES)'.

"test_root_names_holds_when_only_values_change"
a := db newTransaction.
b := db newTransaction.
a rootNames.
a setRootObject: 'b' value: 1.
b setRootObject: 'a' value: 2.
b commit.
e := conflict value: a.
c that: 'rc6 test_root_names_holds_when_only_values_change'
  is: { outcome value: e. read value: 'a'. read value: 'b' } equals: { 'no conflict'. 2. 1 }.
t := db newTransaction.
t rootNames.
c that: 'rootNames records the base''s name tuple'
  is: (t _readLog expectedFor: (PBUnit kind: #rootNames root: nil key: nil index: nil) ifAbsent: ['none'])
  equals: (PBTokens of: (PBTuple withAll: #('a' 'b' 'z'))).
t abort.

"test_non_mergeable_collection_replaces_and_compares_base (a collection built outside the transaction)"
db newTransactionDo: [:x | x setRootObject: 'd' value: (x newDictionary setAt: 'a' value: 1)].
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'd' value: (PBDictionary new setAt: 'x' value: 1).
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'b' value: 2).
b commit.
e := conflict value: a.
c that: 'rc6 test_non_mergeable_collection_replaces_and_compares_base'
  is: { outcome value: e. (read value: 'd') items }
  equals: { { root value: 'd'. 'db' }. { 'a' -> 1. 'b' -> 2 } }.

"test_collection_over_a_concurrently_removed_root_conflicts"
db newTransactionDo: [:x | x setRootObject: 'd' value: (x newDictionary setAt: 'a' value: 1)].
a := db newTransaction.
a setRootObject: 'd' value: (a newDictionary setAt: 'x' value: 1).
db newTransactionDo: [:x | x removeRootObject: 'd'].
e := conflict value: a.
c that: 'rc6 test_collection_over_a_concurrently_removed_root_conflicts'
  is: { outcome value: e. read value: 'd' } equals: { { root value: 'd'. 'db' }. nil }.

"test_unlinked_collection_replaces_and_compares_base"
db newTransactionDo: [:x | x setRootObject: 'd' value: (x newDictionary setAt: 'a' value: 1)].
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'd' value: (a newDictionary setAt: 'x' value: 1).
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'b' value: 2).
b commit.
e := conflict value: a.
c that: 'a fresh dictionary over a concurrent change conflicts, nothing merged'
  is: { outcome value: e. (read value: 'd') items } equals: { { root value: 'd'. 'db' }. { 'a' -> 1. 'b' -> 2 } }.
db newTransactionDo: [:x | x setRootObject: 'd' value: (x newDictionary setAt: 'x' value: 1)].
c that: 'rc6 test_unlinked_collection_replaces_and_compares_base' is: (read value: 'd') items equals: { 'x' -> 1 }.

"test_set_root_object_rejects_replace_keyword (decision P4-22: no shim)"
t := db newTransaction.
c that: 'rc6 test_set_root_object_rejects_replace_keyword'
  isTrue: ([t setRootObject: 'x' value: 1 replace: true. false] on: MessageNotUnderstood do: [:err | err return: true]).
c that: 'and the transaction wrote nothing' is: t _readLog preconditions size equals: 0.
t abort.

"test_blind_object_root_writes_conflict (R2 without a read: the write alone declares #root)"
db newTransactionDo: [:x | x setRootObject: 'o' value: (x newObject: { 'x' -> 0. 'y' -> 0 })].
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'o' value: (a newObject: { 'x' -> 1. 'y' -> 0 }).
b setRootObject: 'o' value: (b newObject: { 'x' -> 0. 'y' -> 1 }).
c that: 'the write alone declares the precondition'
  is: (a _readLog preconditions collect: [:each | each key]) asArray equals: { root value: 'o' }.
b commit.
e := conflict value: a.
o := read value: 'o'.
c that: 'rc6 test_blind_object_root_writes_conflict'
  is: { outcome value: e. o at: 'x'. o at: 'y' } equals: { { root value: 'o'. 'db' }. 0. 1 }.

"test_reading_a_root_it_wrote_records_nothing (R9)"
t := db newTransaction.
t setRootObject: 'fresh' value: 1.
before := t _readLog preconditions.
c that: 'the write records #root #absent'
  is: (before collect: [:each | each key -> each value]) asArray equals: { (root value: 'fresh') -> PBTokens absent }.
c that: 'it reads its own write' is: (t getRootObject: 'fresh') equals: 1.
t setRootObject: 'fresh' value: 2.
c that: 'rc6 test_reading_a_root_it_wrote_records_nothing'
  is: (t _readLog preconditions collect: [:each | each key -> each value]) asArray
  equals: (before collect: [:each | each key -> each value]) asArray.
t abort.

"test_object_root_aba_by_value_holds (R7)"
db newTransactionDo: [:x | x setRootObject: 'aba' value: 1].
a := db newTransaction.
a setRootObject: 'aba' value: 10.
db newTransactionDo: [:x | x setRootObject: 'aba' value: 2].
db newTransactionDo: [:x | x setRootObject: 'aba' value: 1].
e := conflict value: a.
c that: 'rc6 test_object_root_aba_by_value_holds' is: { outcome value: e. read value: 'aba' } equals: { 'no conflict'. 10 }.

"The units reads record (rc6 test_reads_record_their_units, its object, plain, absent and names parts; its
 linked parts are in precondition_dictionary.st)."
db newTransactionDo: [:x | x setRootObject: 'obj' value: (x newObject: { 'v' -> 1 }). x setRootObject: 'plain' value: 3.
  x setRootObject: 'coll' value: x newSet].
t := db newTransaction.
o := t getRootObject: 'obj'.
t getRootObject: 'plain'.
t getRootObject: 'missing'.
t getRootObject: 'coll'.
pre := t _readLog.
c that: 'an object root records its storage pointer'
  is: (pre expectedFor: (root value: 'obj') ifAbsent: ['none']) equals: o pointer.
c that: 'a plain root records its exact token'
  is: (pre expectedFor: (root value: 'plain') ifAbsent: ['none']) equals: (PBKeys exactToken: 3).
c that: 'an absent root records #absent'
  is: (pre expectedFor: (root value: 'missing') ifAbsent: ['none']) equals: PBTokens absent.
c that: 'a collection root records #rootPresence with its type name, nothing else'
  is: { pre includes: (root value: 'coll').
        pre includes: (PBUnit kind: #whole root: 'coll' key: nil index: nil).
        pre expectedFor: (PBUnit kind: #rootPresence root: 'coll' key: nil index: nil) ifAbsent: ['none'] }
  equals: { false. false. 'proto_db.collections.Set' }.
t abort.

"The size of a linked collection read, then the collection changed concurrently, conflicts on #whole
 (R18: a count reveals the base)."
a := db newTransaction.
(a getRootObject: 'coll') size.
a setRootObject: 'other' value: 1.
db newTransactionDo: [:x | x setRootObject: 'coll' value: ((x getRootObject: 'coll') add: 1)].
e := conflict value: a.
c that: 'a read size of a collection changed concurrently conflicts on #whole'
  is: { outcome value: e. e isNil ifTrue: [nil] ifFalse: [e messageText] }
  equals: { { PBUnit kind: #whole root: 'coll' key: nil index: nil. 'db' }.
    'Root ''coll'' of database ''db'' was changed by a concurrent commit (unit WHOLE)' }.

"test_class_change_conflicts (R12)"
db newTransactionDo: [:x | x setRootObject: 'cc' value: (x newDictionary setAt: 'k' value: 1)].
a := db newTransaction.
b := db newTransaction.
c that: 'A reads the key' is: ((a getRootObject: 'cc') getAt: 'k') equals: 1.
b setRootObject: 'cc' value: (b newSet add: 1).
b commit.
a newMutable: 'mcc' value: 1.
e := conflict value: a.
c that: 'rc6 test_class_change_conflicts'
  is: (outcome value: e) equals: { PBUnit kind: #rootPresence root: 'cc' key: nil index: nil. 'db' }.
c that: 'the text of a class change is rc6''s'
  is: (e isNil ifTrue: [nil] ifFalse: [e messageText])
  equals: 'Root ''cc'' of database ''db'' was changed by a concurrent commit (unit ROOT_PRESENCE)'.

"test_class_change_to_a_plain_value_conflicts (R12, R36; parametrised 5 and 's')"
#(5 's') doWithIndex: [:plain :i | | n |
  n := 'cp' , i printString.
  db newTransactionDo: [:x | x setRootObject: n value: (x newDictionary setAt: 'k' value: 1)].
  a := db newTransaction.
  b := db newTransaction.
  a getRootObject: n.
  b setRootObject: n value: plain.
  b commit.
  a newMutable: 'm' , n value: 1.
  e := conflict value: a.
  c that: 'rc6 test_class_change_to_a_plain_value_conflicts' , '[' , plain printString , ']'
    is: (outcome value: e) equals: { PBUnit kind: #rootPresence root: n key: nil index: nil. 'db' }].

"test_transactions.py test_blind_writes_of_two_transactions_conflict and test_unlinked_set_compares_against_the_base"
db newTransactionDo: [:x | x setRootObject: 'u' value: (x newDictionary setAt: 'a' value: 1)].
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'u' value: (a newDictionary setAt: 'x' value: 1).
b setRootObject: 'u' value: (b newDictionary setAt: 'y' value: 2).
a commit.
e := conflict value: b.
c that: 'rc6 test_blind_writes_of_two_transactions_conflict'
  is: { outcome value: e. (read value: 'u') items } equals: { { root value: 'u'. 'db' }. { 'x' -> 1 } }.

"test_transactions.py test_blind_write_over_a_concurrent_change_conflicts"
db newTransactionDo: [:x | x setRootObject: 'w' value: (x newDictionary setAt: 'a' value: 1)].
a := db newTransaction.
a setRootObject: 'w' value: (a newDictionary removeAt: 'k').
db newTransactionDo: [:x | x setRootObject: 'w' value: ((x getRootObject: 'w') setAt: 'k' value: 5)].
e := conflict value: a.
c that: 'rc6 test_blind_write_over_a_concurrent_change_conflicts'
  is: { outcome value: e. (read value: 'w') items } equals: { { root value: 'w'. 'db' }. { 'a' -> 1. 'k' -> 5 } }.

"test_transactions.py test_blind_writes_of_a_non_mergeable_type_conflict"
db newTransactionDo: [:x | x setRootObject: 'l' value: (x newList appendLast: 1)].
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'l' value: (a newList appendLast: 2).
b setRootObject: 'l' value: (b newList appendLast: 3).
a commit.
e := conflict value: b.
c that: 'rc6 test_blind_writes_of_a_non_mergeable_type_conflict'
  is: { outcome value: e. (read value: 'l') elements } equals: { { root value: 'l'. 'db' }. #(2) }.

"test_transactions.py test_blind_remove_root_conflicts_with_a_concurrent_write"
db newTransactionDo: [:x | x setRootObject: 'r' value: 1].
a := db newTransaction.
db newTransactionDo: [:x | x setRootObject: 'r' value: 2].
a removeRootObject: 'r'.
e := conflict value: a.
c that: 'rc6 test_blind_remove_root_conflicts_with_a_concurrent_write'
  is: { outcome value: e. read value: 'r' } equals: { { root value: 'r'. 'db' }. 2 }.

"test_transactions.py test_two_creators_of_the_same_absent_root"
a := db newTransaction.
b := db newTransaction.
c that: 'both read the absent root' is: { a getRootObject: 'twice'. b getRootObject: 'twice' } equals: #(nil nil).
a setRootObject: 'twice' value: (a newDictionary setAt: 'who' value: 1).
b setRootObject: 'twice' value: (b newDictionary setAt: 'who' value: 2).
a commit.
before := space storage readRoot.
e := conflict value: b.
c that: 'rc6 test_two_creators_of_the_same_absent_root'
  is: { e notNil. space storage readRoot pointer = before pointer. (read value: 'twice') getAt: 'who' } equals: { true. true. 1 }.

"test_transactions.py test_read_then_concurrent_remove_is_a_conflict"
db newTransactionDo: [:x | x setRootObject: 'rm' value: 1].
a := db newTransaction.
c that: 'A reads rm' is: (a getRootObject: 'rm') equals: 1.
db newTransactionDo: [:x | x removeRootObject: 'rm'].
a setRootObject: 'y' value: 2.
c that: 'rc6 test_read_then_concurrent_remove_is_a_conflict'
  is: (outcome value: (conflict value: a)) equals: { root value: 'rm'. 'db' }.

"test_transactions.py test_concurrent_reader_of_an_unrelated_root_does_not_conflict"
a := db newTransaction.
a getRootObject: 'ua'.
db newTransactionDo: [:x | x setRootObject: 'ub' value: 1].
a setRootObject: 'uc' value: 1.
e := conflict value: a.
c that: 'rc6 test_concurrent_reader_of_an_unrelated_root_does_not_conflict'
  is: { outcome value: e. read value: 'ub'. read value: 'uc' } equals: { 'no conflict'. 1. 1 }.

"test_transactions.py test_exactly_different_plain_values_conflict (1 and 1.0, 0.0 and -0.0, true and 1,
 Decimal 1 and 1.00, a tuple holding 1 and 1.0)"
{ { 1. 1.0 }. { 0.0. -0.0 }. { true. 1 }. { Decimal fromString: '1'. Decimal fromString: '1.00' }.
  { PBTuple withAll: #(1 'a'). PBTuple withAll: #(1.0 'a') } } doWithIndex: [:pair :i |
  db newTransactionDo: [:x | x setRootObject: 'exact' value: pair first].
  a := db newTransaction.
  a getRootObject: 'exact'.
  db newTransactionDo: [:x | x setRootObject: 'exact' value: pair last].
  a setRootObject: 'y' value: 1.
  c that: 'rc6 test_exactly_different_plain_values_conflict ' , i printString
    is: (outcome value: (conflict value: a)) equals: { root value: 'exact'. 'db' }].

"test_transactions.py test_identical_plain_value_rewrite_is_not_a_conflict"
db newTransactionDo: [:x | x setRootObject: 'same' value: (PBTuple withAll: { 1. 'a'. Decimal fromString: '2.50' })].
a := db newTransaction.
a getRootObject: 'same'.
db newTransactionDo: [:x | x setRootObject: 'same' value: (PBTuple withAll: { 1. 'a'. Decimal fromString: '2.50' })].
a setRootObject: 'y' value: 1.
c that: 'rc6 test_identical_plain_value_rewrite_is_not_a_conflict' is: (outcome value: (conflict value: a)) equals: 'no conflict'.

"test_transactions.py test_tuple_holding_atoms_compares_atoms_by_pointer"
db newTransactionDo: [:x | x setRootObject: 'tup' value: (PBTuple withAll: { x newObject: { 'a' -> 1 } })].
a := db newTransaction.
a getRootObject: 'tup'.
db newTransactionDo: [:x | x setRootObject: 'tup' value: (PBTuple withAll: { x newObject: { 'a' -> 1 } })].
a setRootObject: 'y' value: 1.
c that: 'rc6 test_tuple_holding_atoms_compares_atoms_by_pointer'
  is: (outcome value: (conflict value: a)) equals: { root value: 'tup'. 'db' }.

"test_transactions.py test_commit_on_another_database_is_not_a_conflict"
a := (space newDatabase: 'other') newTransaction.
c that: 'the other database reads x absent' is: (a getRootObject: 'x') equals: nil.
db newTransactionDo: [:x | x setRootObject: 'x' value: 2].
a setRootObject: 'x' value: 1.
c that: 'rc6 test_commit_on_another_database_is_not_a_conflict'
  is: { outcome value: (conflict value: a). (space openDatabase: 'other') newTransaction getRootObject: 'x' }
  equals: { 'no conflict'. 1 }.

"rootNamesAfter: and mutableNamesAfter: (rc6 test_version_names_iterate_lazily_in_name_order_after_a_name)"
space close.
space := PBObjectSpace storage: (PBFileStorage path: (base / 'after') pathString).
db := space newDatabase: 'db'.
db newTransactionDo: [:x |
  #('b' 'a' 'c') do: [:n | x setRootObject: n value: 1].
  #('n2' 'n1') do: [:n | x newMutable: n value: 1]].
entry := db history first.
snap := db snapshotAt: entry.
names := [:view | {
  view rootNames asArray. view rootNamesAfter: 'a'. view rootNamesAfter: 'bb'. view rootNamesAfter: 'c'.
  view mutableNames asArray. view mutableNamesAfter: 'n1' }].
c that: 'rc6 test_version_names_iterate_lazily_in_name_order_after_a_name'
  is: { names value: snap. names value: entry }
  equals: { { #('a' 'b' 'c'). #('b' 'c'). #('c'). #(). #('n1' 'n2'). #('n2') }.
            { #('a' 'b' 'c'). #('b' 'c'). #('c'). #(). #('n1' 'n2'). #('n2') } }.
c that: 'a name before every name answers them all' is: (snap rootNamesAfter: '') equals: #('a' 'b' 'c').
c that: 'a transaction has no rootNamesAfter: (pre-flight F16)'
  isTrue: ([db newTransaction rootNamesAfter: 'a'. false] on: MessageNotUnderstood do: [:err | err return: true]).
c that: 'a transaction has no mutableNamesAfter: (pre-flight F16)'
  isTrue: ([db newTransaction mutableNamesAfter: 'a'. false] on: MessageNotUnderstood do: [:err | err return: true]).
c that: 'the name is a String' signals: PBValidationError during: [snap rootNamesAfter: 3].

"readSet and mutableReadSet are gone (decision P4-22)."
t := db newTransaction.
c that: 'readSet is not understood'
  isTrue: ([t readSet. false] on: MessageNotUnderstood do: [:err | err return: true]).
c that: 'mutableReadSet is not understood'
  isTrue: ([t mutableReadSet. false] on: MessageNotUnderstood do: [:err | err return: true]).
t abort.

space close.
c report displayNl
] ensure: [base deleteAll].
