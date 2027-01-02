"EXPECT: ok 23"
"Mutable cells and their handles (phase 4, Task 8; ported from proto_db v2.0.0rc6
 tests/unit/test_mutable_object.py, the functions the precondition model changed or that the phase-4
 checklist routes here; rc6 spec R8, R9, R10, R13, D18, D34, D35).

 A PBMutableObject is a value: a handle that names a cell of the database's mutable table, equal by
 name, canonical, orderable after the atoms, encoded as '@mut'. A transaction creates, reads, sets and
 removes cells; a written value is stored exactly as written, a collection included (never merged);
 roots and cells are separate namespaces; a commit that only reads publishes nothing.
 Each check labelled 'rc6 <function>' holds the assertions of that rc6 test function (a parametrized
 one: every parameter). Where rc6 asserts a Python mechanism (attribute assignment, a monkeypatched
 storage method) the check asserts the protoBaseST equivalent, named in a comment."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_queries'.

"An incrementer actor: aCount read-modify-writes of the cell aHandle, each retried by run:."
Object subclass: #CellIncrementer.
CellIncrementer >> increment: aHandle on: aDatabase times: aCount
  aCount timesRepeat: [
    aDatabase run: [:t | aHandle set: t value: (aHandle get: t) + 1] retries: 2000 backoff: #(0 2)].
  ^ aCount.


| c base n space db reopen tr h a b x v lst obj hist names elements built folded queries plans
  account order current counter workers futures stale |
c := Check new.
base := FileSystem temp / ('pbst-precondition-mutable-object-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
n := 0.
"A new space in a directory of its own: { space. database 'db' }."
space := [ | dir s |
  n := n + 1.
  dir := base / n printString.
  s := PBObjectSpace storage: (PBFileStorage path: dir pathString).
  { s. s newDatabase: 'db'. dir }].
reopen := [:aDir | PBObjectSpace storage: (PBFileStorage path: aDir pathString)].

"test_handle_equality_hash_and_immutability (rc6 sets and deletes attributes: here a handle is a protoST value,
 values phases 1-3 Task 13c fix round 3, and a reflective write into its name signals ModificationForbidden)"
a := PBMutableObject name: 'acct'.
b := PBMutableObject name: 'acct'.
x := PBMutableObject name: 'other'.
c that: 'rc6 test_handle_equality_hash_and_immutability' is: {
  a = b. a hash = b hash. a = x. a name. a = 'acct'. (Set withAll: { a. b. x }) size.
  [a instVarAt: 1 put: 'x'. 'changed'] on: ModificationForbidden do: [:e | 'refused'].
  ({ ''. nil. 3. #[120] } collect: [:bad |
    [PBMutableObject name: bad. 'accepted'] on: PBValidationError do: [:e | 'refused']]) asSet asArray.
  a printString includesSubstring: 'acct' }
  equals: { true. true. false. 'acct'. false. 2. 'refused'. #('refused'). true }.

"test_handle_is_a_canonical_orderable_value"
h := PBMutableObject name: 'n'.
c that: 'rc6 test_handle_is_a_canonical_orderable_value' is: {
  (PBCodec canonical: h) == h.
  ((PBCodec canonical: (PBTuple withAll: { h. { h } })) at: 1) == h.
  (PBKeys compare: (PBMutableObject name: 'a') with: (PBMutableObject name: 'b')) < 0.
  (PBKeys compare: (PBTuple withAll: #('z')) with: h) < 0.
  h = (PBMutableObject name: 'n'). h = 'n'.
  (PBKeys hashKey: h) = (PBKeys hashKey: (PBMutableObject name: 'n')). (PBKeys hashKey: h) = (PBKeys hashKey: 'n').
  (PBKeys exactToken: h) = (PBKeys exactToken: (PBMutableObject name: 'n')). (PBKeys exactToken: h) = (PBKeys exactToken: 'n') }
  equals: { true. true. true. true. true. false. true. false. true. false }.

"test_handle_is_orderable_for_the_term_model"
h := PBMutableObject name: 'x'.
obj := PBObject withAll: { 'owner' -> h }.
c that: 'rc6 test_handle_is_orderable_for_the_term_model' is: {
  PBKeys isOrderable: h. PBKeys isOrderable: (PBTuple withAll: { 1. h }). PBKeys isOrderable: (PBTuple withAll: { h. #(1) }).
  (PBTerm path: 'owner' op: '==' value: h) matches: obj.
  (PBTerm path: 'owner' op: 'in' value: { PBMutableObject name: 'y'. h }) matches: obj.
  (PBTerm path: 'owner' op: '<' value: (PBMutableObject name: 'z')) matches: obj.
  (PBTerm path: 'owner' op: '>' value: (PBMutableObject name: 'z')) matches: obj.
  (PBTerm path: 'owner' op: '==' value: 'x') matches: obj }
  equals: { true. true. false. true. true. true. false. false }.

"test_indexes_file_handles_in_the_ordered_tree, both parameters (equality and range)"
names := #('a' 'b' 'b' 'c' 'd').
elements := (names collect: [:each | PBObject withAll: { 'owner' -> (PBMutableObject name: each) }]) ,
  { PBObject withAll: { 'owner' -> 'b' }. PBObject withAll: { 'owner' -> 1 }. PBObject withAll: {} }.
plans := { PBEqualityIndex. PBRangeIndex } collect: [:cls | | ok |
  built := (cls name: 'by_owner' path: 'owner') build: elements.
  folded := elements inject: (cls name: 'by_owner' path: 'owner') into: [:acc :e | acc withAdded: e].
  queries := OrderedCollection new.
  queries add: (PBTerm path: 'owner' op: '==' value: (PBMutableObject name: 'b'));
    add: (PBTerm path: 'owner' op: 'in' value: { PBMutableObject name: 'a'. PBMutableObject name: 'd'. 'b' });
    add: (PBTerm path: 'owner' op: '!=' value: (PBMutableObject name: 'b')).
  cls == PBRangeIndex ifTrue: [
    queries add: (PBTerm path: 'owner' op: '<' value: (PBMutableObject name: 'c'));
      add: (PBTerm path: 'owner' op: '>=' value: (PBMutableObject name: 'b'));
      add: (PBTerm path: 'owner' op: 'between[]' value: { PBMutableObject name: 'b'. PBMutableObject name: 'd' })].
  ok := { built. folded } allSatisfy: [:index | | info |
    info := index explain.
    index validate: elements.
    (info at: 'unorderable') = 0 and: [(info at: 'keys') = 7 and: [
      queries allSatisfy: [:term |
        (QData bagOf: (index plan: term) execute) = (QData bagOf: (elements select: [:e | term matches: e]))]]]].
  { ok. ((built plan: queries first) execute) size }].
c that: 'rc6 test_indexes_file_handles_in_the_ordered_tree' is: plans asArray equals: #(#(true 2) #(true 2)).

"test_handle_codec_round_trip (rc6 encode_value / decode_state: here the wire form and a record's state
 through the codec)"
h := PBMutableObject name: 'acct'.
v := PBCodec toWire: h atomRef: [:atom | nil].
obj := PBCodec decode: (PBCodec encode: (PBCodec canonical: (PBFrozenDict withAssociations: {
  'owner' -> h. 'both' -> (PBTuple withAll: { h. 1 }) }))).
(obj isKindOf: PBFrozenDict) ifFalse: [obj := PBCodec fromWire: obj resolver: [:ref | nil]].
c that: 'rc6 test_handle_codec_round_trip' is: {
  v = (MessagePackMap withAll: { '@mut' -> 'acct' }). (PBCodec fromWire: v resolver: [:ref | nil]) = h.
  (obj at: 'owner') = h. (obj at: 'owner') class. (obj at: 'both') = (PBTuple withAll: { h. 1 }) }
  equals: { true. true. true. PBMutableObject. true }.

"test_malformed_handle_is_corruption, every parameter of rc6 (an empty name, a non-string name)"
c that: 'rc6 test_malformed_handle_is_corruption' is: ({ ''. 3. nil. #('a') } collect: [:bad |
  [PBCodec fromWire: (MessagePackMap withAll: { '@mut' -> bad }) resolver: [:ref | nil]. 'decoded']
    on: PBCorruptionError do: [:e | 'corrupt']]) asSet asArray equals: #('corrupt').

"test_handle_resolves_through_a_transaction"
x := space value.
db := x at: 2.
v := OrderedCollection new.
db newTransactionDo: [:t |
  h := t newMutable: 'acct' value: 10.
  v add: (h isKindOf: PBMutableObject); add: h = (PBMutableObject name: 'acct'); add: (h get: t).
  h set: t value: 11.
  v add: (t getMutable: 'acct')].
v add: (db newTransaction getMutable: 'acct').
c that: 'rc6 test_handle_resolves_through_a_transaction' is: v asArray equals: #(true true 10 11 11).

"test_create_get_set_remove"
v := OrderedCollection new.
db newTransactionDo: [:t |
  t newMutable: 'a' value: 1.
  t newMutable: 'b' value: #(1 2).
  v add: t mutableNames].
db newTransactionDo: [:t |
  v add: (t getMutable: 'a'); add: (t getMutable: 'b') asArray.
  t setMutable: 'a' value: 2.
  t removeMutable: 'b'.
  v add: (t getMutable: 'b'); add: t mutableNames].
tr := db newTransaction.
v add: (tr getMutable: 'a'); add: (tr getMutable: 'b'); add: tr mutableNames.
tr abort.
c that: 'rc6 test_create_get_set_remove' is: v asArray
  equals: { #('acct' 'a' 'b') asSortedCollection asArray. 1. #(1 2). nil. #('a' 'acct'). 2. nil. #('a' 'acct') }.

"test_absent_mutable_reads_none"
c that: 'rc6 test_absent_mutable_reads_none' is: (db newTransaction getMutable: 'nope') equals: nil.

"test_new_mutable_on_existing_name_raises"
v := OrderedCollection new.
db newTransactionDo: [:t |
  t newMutable: 'e' value: 1.
  v add: ([t newMutable: 'e' value: 2. 'created'] on: PBValidationError do: [:e | 'refused'])].
tr := db newTransaction.
v add: ([tr newMutable: 'e' value: 3. 'created'] on: PBValidationError do: [:e | 'refused']).
tr abort.
c that: 'rc6 test_new_mutable_on_existing_name_raises' is: v asArray equals: #('refused' 'refused').

"test_set_and_remove_of_absent_mutable_raise"
tr := db newTransaction.
c that: 'rc6 test_set_and_remove_of_absent_mutable_raise' is: {
  [tr setMutable: 'absent' value: 1. 'set'] on: PBValidationError do: [:e | 'refused'].
  [tr removeMutable: 'absent'. 'removed'] on: PBValidationError do: [:e | 'refused'] }
  equals: #('refused' 'refused').
tr abort.

"test_remove_then_new_in_one_transaction"
db newTransactionDo: [:t | t newMutable: 'r' value: 1].
db newTransactionDo: [:t | t removeMutable: 'r'. t newMutable: 'r' value: 'again'].
c that: 'rc6 test_remove_then_new_in_one_transaction' is: (db newTransaction getMutable: 'r') equals: 'again'.

"test_values_are_canonical_and_validated (rc6's stored list is a FrozenList: here a PBFrozenList, which
 has no add:)"
v := OrderedCollection new.
db newTransactionDo: [:t |
  t newMutable: 'l' value: { 1. PBFrozenDict withAssociations: { 'k' -> 2 } }.
  v add: ([t newMutable: 'bad' value: Object new. 'created'] on: PBValidationError do: [:e | 'refused']).
  v add: ([t newMutable: '' value: 1. 'created'] on: PBValidationError do: [:e | 'refused']).
  v add: ([t getMutable: 3. 'read'] on: PBValidationError do: [:e | 'refused'])].
lst := db newTransaction getMutable: 'l'.
v add: lst class; add: (lst respondsTo: #add:).
c that: 'rc6 test_values_are_canonical_and_validated' is: v asArray equals: { 'refused'. 'refused'. 'refused'. PBFrozenList. false }.

"test_atoms_are_stored_by_pointer"
db newTransactionDo: [:t |
  t newMutable: 'obj' value: (t newObject: { 'x' -> 1 }).
  t newMutable: 'coll' value: (t newDictionary setAt: 'k' value: 'v')].
tr := db newTransaction.
obj := tr getMutable: 'obj'.
c that: 'rc6 test_atoms_are_stored_by_pointer' is: {
  obj isKindOf: PBObject. obj at: 'x'. obj pointer notNil. (tr getMutable: 'coll') getAt: 'k' }
  equals: { true. 1. true. 'v' }.
tr abort.

"test_mutables_and_roots_are_separate_namespaces"
v := OrderedCollection new.
x := space value.
db := x at: 2.
db newTransactionDo: [:t |
  t setRootObject: 'x' value: 'root'.
  t newMutable: 'x' value: 'mutable'.
  v add: t rootNames; add: t mutableNames].
db newTransactionDo: [:t |
  v add: (t getRootObject: 'x'); add: (t getMutable: 'x').
  t removeRootObject: 'x'].
v add: (db newTransaction getMutable: 'x').
c that: 'rc6 test_mutables_and_roots_are_separate_namespaces' is: v asArray
  equals: #(#('x') #('x') 'root' 'mutable' 'mutable').

"test_ended_transaction_refuses_mutable_calls"
tr := db newTransaction.
tr abort.
c that: 'rc6 test_ended_transaction_refuses_mutable_calls' is: ({
  [tr getMutable: 'a']. [tr newMutable: 'a' value: 1]. [tr setMutable: 'a' value: 1].
  [tr removeMutable: 'a']. [tr mutableNames] } collect: [:call |
    [call value. 'answered'] on: PBUserError do: [:e | 'refused']]) asSet asArray equals: #('refused').

"test_only_mutable_writes_publish_a_version"
x := space value.
db := x at: 2.
db newTransactionDo: [:t | t newMutable: 'a' value: 1].
v := { db history first version }.
tr := db newTransaction.
tr getMutable: 'a'.
tr commit.
c that: 'rc6 test_only_mutable_writes_publish_a_version' is: v , { db history first version } equals: #(1 1).

"test_written_collection_is_never_merged"
db newTransactionDo: [:t | t newMutable: 'd' value: (t newDictionary setAt: 'a' value: 1)].
db newTransactionDo: [:t | t setMutable: 'd' value: (t newDictionary setAt: 'b' value: 2)].
c that: 'rc6 test_written_collection_is_never_merged' is: (db newTransaction getMutable: 'd') keys equals: #('b').

"test_mutables_survive_reopen"
x := space value.
db := x at: 2.
db newTransactionDo: [:t |
  t newMutable: 'n' value: 41.
  t newMutable: 'obj' value: (t newObject: { 'label' -> 'x' })].
db newTransactionDo: [:t | t setMutable: 'n' value: 42].
(x at: 1) close.
a := reopen value: (x at: 3).
tr := (a openDatabase: 'db') newTransaction.
c that: 'rc6 test_mutables_survive_reopen' is: { tr getMutable: 'n'. (tr getMutable: 'obj') at: 'label'. tr mutableNames }
  equals: #(42 'x' #('n' 'obj')).
tr abort.
a close.

"test_handle_inside_a_dbobject_resolves_after_reload (D18)"
x := space value.
db := x at: 2.
db newTransactionDo: [:t |
  account := t newMutable: 'account:1' value: (t newObject: { 'balance' -> 100 }).
  t setRootObject: 'order' value: (t newObject: { 'item' -> 'book'. 'account' -> account })].
(x at: 1) close.
a := reopen value: (x at: 3).
db := a openDatabase: 'db'.
v := OrderedCollection new.
db newTransactionDo: [:t | | handle |
  handle := (t getRootObject: 'order') at: 'account'.
  v add: handle class; add: handle = (PBMutableObject name: 'account:1').
  current := handle get: t.
  handle set: t value: (current with: 'balance' value: (current at: 'balance') - 30)].
tr := db newTransaction.
v add: ((((tr getRootObject: 'order') at: 'account') get: tr) at: 'balance').
tr abort.
a close.
c that: 'rc6 test_handle_inside_a_dbobject_resolves_after_reload' is: v asArray equals: { PBMutableObject. true. 70 }.

"test_history_shows_mutable_changes"
x := space value.
db := x at: 2.
db newTransactionDo: [:t | t newMutable: 'm' value: 'v1'].
db newTransactionDo: [:t | t setMutable: 'm' value: 'v2'].
db newTransactionDo: [:t | t removeMutable: 'm'].
hist := db history.
c that: 'rc6 test_history_shows_mutable_changes' is: {
  (hist collect: [:e | e version]) asArray. (hist collect: [:e | e mutableNames]) asArray.
  (hist collect: [:e | e getMutable: 'm']) asArray. hist allSatisfy: [:e | e rootNames isEmpty] }
  equals: { #(3 2 1 0). #(#() #('m') #('m') #()). { nil. 'v2'. 'v1'. nil }. true }.

"test_read_mutable_atom_check_does_not_load_it (D34; rc6 patches get_atom: here the stub's isLoaded)"
x := space value.
db := x at: 2.
db newTransactionDo: [:t | t newMutable: 'l' value: (t newList appendLast: 1)].
(x at: 1) close.
a := reopen value: (x at: 3).
db := a openDatabase: 'db'.
tr := db newTransaction.
lst := tr getMutable: 'l'.
v := { lst isLoaded }.
db newTransactionDo: [:t | t setRootObject: 'x' value: 1].
tr setRootObject: 'y' value: 2.
tr commit.
c that: 'rc6 test_read_mutable_atom_check_does_not_load_it' is: v , { lst isLoaded. db newTransaction getRootObject: 'y' }
  equals: #(false false 2).
a close.

"test_sixteen_threads_increment_a_mutable_counter_exactly (rc6's threads are actors here)"
x := space value.
db := x at: 2.
db newTransactionDo: [:t | counter := t newMutable: 'hits' value: 0].
workers := (1 to: 16) collect: [:i | CellIncrementer new asActor].
futures := workers collect: [:w | w increment: counter on: db times: 10].
futures do: [:f | f wait].
c that: 'rc6 test_sixteen_threads_increment_a_mutable_counter_exactly' is: {
  db newTransaction getMutable: 'hits'. db history first version } equals: #(160 161).

c report
] ensure: [base deleteAll].
