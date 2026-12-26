"EXPECT: ok 52"
"Spaces, databases and transactions under the precondition model (phase 4, Task 8; ported from proto_db
 v2.0.0rc6 tests/unit/test_transactions.py and tests/unit/test_transaction_contract.py, the functions the
 phase-4 checklist routes here; rc6 spec R8, R9, R11, R13, D9, D34).

 A collection assigned with setRootObject:value: replaces the root, compared with the base, whether it
 was built from new, separately, or read from another root (R11): nothing is merged, and a value is
 stored exactly as written, also when it was committed before or belonged to a failed commit. A read
 root is checked at commit by its token, without loading it (D34). run: retries a conflict in a new
 transaction and nothing else. The publish failures are in tx_outcome.st, the run: waits in
 run_backoff_bounds.st.
 Each check labelled 'rc6 <function>' holds the assertions of that rc6 test function (a parametrized
 one: every parameter); rc6's threads are actors here, and its fault-injecting file system is the
 SeamStorage of _seams.st."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_seams'.

"A creator actor: creates the database aName in aSpace, retrying a conflict (rc6 retries 1000 times)."
Object subclass: #DatabaseCreator.
DatabaseCreator >> create: aName in: aSpace
  1 to: 1000 do: [:i |
    [aSpace newDatabase: aName. ^ aName] on: PBConflictError do: [:e | e return: nil]].
  ^ nil.

"A writer actor: writes 200 roots named aPrefix, i into the shared transaction aTransaction."
Object subclass: #SharedWriter.
SharedWriter >> write: aPrefix into: aTransaction
  0 to: 199 do: [:i | aTransaction setRootObject: aPrefix , i printString value: i].
  ^ aPrefix.

"A finisher actor: ends aTransaction started elsewhere."
Object subclass: #Finisher.
Finisher >> finish: aTransaction
  aTransaction setRootObject: 'b' value: 2.
  aTransaction commit.
  ^ true.

| c base n fresh space db x tr t1 t2 other v d held calls attempts r before lst ptr st reopened holder
  writers futures names sp dir items |
c := Check new.
base := FileSystem temp / ('pbst-precondition-transactions-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
n := 0.
"A new space in a directory of its own, on aStorageClass: { space. its directory. its storage }."
fresh := [:aStorageClass | | dir2 storage |
  n := n + 1.
  dir2 := base / n printString.
  storage := aStorageClass path: dir2 pathString.
  { PBObjectSpace storage: storage. dir2. storage }].
"The items of a dictionary root as a sorted Array of Associations' printStrings."
items := [:aDb :aName | ((aDb newTransaction getRootObject: aName) items collect: [:a | a key -> a value]) asArray].

"=== a dictionary root committed as written (rc6 TestDictionaryCommitMerge) ==="
x := fresh value: PBFileStorage.
db := (x at: 1) newDatabase: 'MergeDB'.
db newTransactionDo: [:t | t setRootObject: 'd' value: (((((t newDictionary setAt: 'a' value: 1) setAt: 'b' value: 5)
  setAt: 'flag' value: false) setAt: 'gone' value: 7) setAt: 's' value: 'x')].
v := [:aBlock | db newTransactionDo: [:t | t setRootObject: 'd' value: (aBlock value: (t getRootObject: 'd'))]].
r := [:k | (db newTransaction getRootObject: 'd') getAt: k].
0 to: 2 do: [:i | v value: [:dd | dd setAt: 's' value: 'y' , i printString]].
c that: 'rc6 test_untouched_keys_keep_their_values' is: { r value: 'a'. r value: 'b'. r value: 'flag' } equals: #(1 5 false).
v value: [:dd | dd setAt: 'a' value: 0].
before := r value: 'a'.
v value: [:dd | dd setAt: 'b' value: 70].
c that: 'rc6 test_integer_write_stores_the_written_value' is: { before. r value: 'b' } equals: #(0 70).
v value: [:dd | dd removeAt: 'gone'].
c that: 'rc6 test_removal_is_persisted' is: { r value: 'gone'. r value: 'a' } equals: #(nil 0).
v value: [:dd | dd setAt: 'a' value: 10].
db newTransactionDo: [:t | t setRootObject: 'd' value: (t newDictionary setAt: 'c' value: 3)].
c that: 'rc6 test_blind_write_replaces_the_root' is: (items value: db value: 'd') equals: { 'c' -> 3 }.
(x at: 1) close.

"=== spaces and databases ==="
x := fresh value: PBFileStorage.
space := x at: 1.
v := OrderedCollection new.
v add: space listDatabases asArray.
space newDatabase: 'b'.
space newDatabase: 'a'.
v add: space listDatabases asArray; add: ((space openDatabase: 'a') isKindOf: PBDatabase).
v add: ([space newDatabase: 'a'. 'created'] on: PBValidationError do: [:e | 'refused']).
v add: ([space openDatabase: 'missing'. 'opened'] on: PBValidationError do: [:e | 'refused']).
v add: ([space newDatabase: ''. 'created'] on: PBValidationError do: [:e | 'refused']).
c that: 'rc6 test_databases_are_created_listed_and_opened' is: v asArray
  equals: #(#() #('a' 'b') true 'refused' 'refused' 'refused').
(space openDatabase: 'a') newTransactionDo: [:t | t setRootObject: 'x' value: 1].
(space openDatabase: 'b') newTransactionDo: [:t | t setRootObject: 'x' value: 2].
c that: 'rc6 test_databases_are_independent' is: {
  (space openDatabase: 'a') newTransaction getRootObject: 'x'. (space openDatabase: 'b') newTransaction getRootObject: 'x' }
  equals: #(1 2).
db := space openDatabase: 'a'.
space close.
space close.
c that: 'rc6 test_closed_space_refuses_work' is: {
  [db newTransaction. 'started'] on: PBValidationError do: [:e | 'refused'].
  [space listDatabases. 'listed'] on: PBValidationError do: [:e | 'refused'] } equals: #('refused' 'refused').

"=== roots ==="
x := fresh value: PBFileStorage.
space := x at: 1.
db := space newDatabase: 'db'.
"rc6 writes a RepeatedKeysDictionary root too: PBRepeatedKeysDictionary stays read only (R58, P4-10)."
db newTransactionDo: [:t |
  t setRootObject: 'list' value: ((t newList appendLast: 1) appendLast: 2).
  t setRootObject: 'dict' value: (t newDictionary setAt: 'k' value: 'v').
  t setRootObject: 'hdict' value: (t newHashDictionary setAt: (PBTuple withAll: { 't'. 1 }) value: 2).
  t setRootObject: 'set' value: (t newSet add: 'x').
  t setRootObject: 'cset' value: ((t newCountedSet add: 'x') add: 'x').
  t setRootObject: 'obj' value: (t newObject: { 'name' -> 'ann'. 'age' -> 3 }).
  t setRootObject: 'int' value: 42].
tr := db newTransaction.
c that: 'rc6 test_roots_round_trip_with_every_factory' is: {
  (tr getRootObject: 'list') elements. (tr getRootObject: 'dict') getAt: 'k'.
  (tr getRootObject: 'hdict') getAt: (PBTuple withAll: { 't'. 1 }). (tr getRootObject: 'set') has: 'x'.
  (tr getRootObject: 'cset') countOf: 'x'. (tr getRootObject: 'obj') isKindOf: PBObject.
  (tr getRootObject: 'obj') at: 'name'. (tr getRootObject: 'obj') at: 'age'. tr getRootObject: 'int'. tr rootNames }
  equals: { #(1 2). 'v'. 2. true. 2. true. 'ann'. 3. 42. #('cset' 'dict' 'hdict' 'int' 'list' 'obj' 'set') }.
tr abort.

db newTransactionDo: [:t | t setRootObject: 'x' value: 1].
t1 := db newTransaction.
db newTransactionDo: [:t | t setRootObject: 'x' value: 2. t setRootObject: 'y' value: 3].
c that: 'rc6 test_snapshot_isolation' is: { t1 getRootObject: 'x'. t1 getRootObject: 'y'. (t1 rootNames includes: 'y') }
  equals: #(1 nil false).
t1 abort.

x := fresh value: PBFileStorage.
space := x at: 1.
db := space newDatabase: 'db'.
db newTransactionDo: [:t | t setRootObject: 'x' value: 1. t setRootObject: 'y' value: 2].
tr := db newTransaction.
tr setRootObject: 'x' value: 10.
tr removeRootObject: 'y'.
tr setRootObject: 'z' value: 5.
v := { tr getRootObject: 'x'. tr getRootObject: 'y'. tr rootNames }.
tr commit.
t1 := db newTransaction.
c that: 'rc6 test_read_your_writes_and_remove' is: v , { t1 getRootObject: 'y'. t1 getRootObject: 'x'. t1 getRootObject: 'z' }
  equals: { 10. nil. #('x' 'z'). nil. 10. 5 }.
t1 abort.

tr := db newTransaction.
c that: 'rc6 test_invalid_root_names_and_values' is: (({ ''. 3. nil } inject: OrderedCollection new into: [:acc :bad |
    acc add: ([tr setRootObject: bad value: 1. 'set'] on: PBValidationError do: [:e | 'refused']);
      add: ([tr getRootObject: bad. 'read'] on: PBValidationError do: [:e | 'refused']); yourself]) asArray ,
  { [tr setRootObject: 'x' value: Object new. 'set'] on: PBValidationError do: [:e | 'refused'] }) asSet asArray
  equals: #('refused').
tr abort.

before := (x at: 3) readRoot.
tr := db newTransaction.
v := tr getRootObject: 'x'.
tr commit.
c that: 'rc6 test_read_only_transaction_publishes_nothing' is: { v. (x at: 3) readRoot pointer = before pointer. (x at: 3) readRoot epoch = before epoch }
  equals: #(10 true true).

"R23: a transaction without writes neither validates nor publishes, so it never conflicts."
tr := db newTransaction.
tr getRootObject: 'x'.
tr rootNames.
db newTransactionDo: [:t | t setRootObject: 'x' value: 11. t setRootObject: 'w' value: 1].
before := (x at: 3) readRoot epoch.
c that: 'a transaction without writes never conflicts (R23)'
  is: { [tr commit. 'committed'] on: PBConflictError do: [:e | 'conflict']. (x at: 3) readRoot epoch = before }
  equals: #('committed' true).
db newTransactionDo: [:t | t setRootObject: 'x' value: 10. t removeRootObject: 'w'].

c that: 'rc6 test_transaction_unusable_after_commit_or_abort' is: (#(#commit #abort) collect: [:end | | t |
  t := db newTransaction.
  t perform: end.
  { t isActive. ({ [t getRootObject: 'x']. [t setRootObject: 'x' value: 1]. [t removeRootObject: 'x']. [t rootNames].
      [t commit]. [t abort]. [t newList]. [t newDictionary]. [t newObject: { 'a' -> 1 }] } collect: [:call |
        [call value. 'answered'] on: PBUserError do: [:e | 'refused']]) asSet asArray }])
  equals: #(#(false #('refused')) #(false #('refused'))).

db newTransactionDo: [:t | t setRootObject: 'x' value: 1].
tr := db newTransaction.
tr getRootObject: 'x'.
db newTransactionDo: [:t | t setRootObject: 'x' value: 2].
tr setRootObject: 'x' value: 3.
v := { [tr commit. 'committed'] on: PBConflictError do: [:e | 'conflict']. tr isActive.
  [tr commit. 'committed'] on: PBUserError do: [:e | 'refused'] }.
c that: 'rc6 test_failed_commit_leaves_the_transaction_aborted' is: v equals: #('conflict' false 'refused').

v := OrderedCollection new.
db newTransactionDo: [:t | tr := t. t setRootObject: 'x' value: 1].
v add: tr isActive; add: (db newTransaction getRootObject: 'x').
before := (x at: 3) readRoot epoch.
v add: ([db newTransactionDo: [:t | tr := t. t setRootObject: 'x' value: 2. KeyNotFound signal: 'boom']. 'none']
  on: KeyNotFound do: [:e | 'boom']).
v add: tr isActive; add: (db newTransaction getRootObject: 'x'); add: (x at: 3) readRoot epoch = before.
c that: 'rc6 test_context_manager_commits_on_success_and_aborts_on_exception' is: v asArray equals: #(false 1 'boom' false 1 true).

db newTransactionDo: [:t | t setRootObject: 'x' value: 1. t commit].
db newTransactionDo: [:t | t abort].
c that: 'rc6 test_context_manager_tolerates_explicit_end' is: (db newTransaction getRootObject: 'x') equals: 1.

db newTransactionDo: [:t | t setRootObject: 'd' value: (t newDictionary setAt: 'a' value: (t newList appendLast: 1))].
t1 := db newTransaction.
d := t1 getRootObject: 'd'.
t1 abort.
v := { (d getAt: 'a') elements }.
t2 := db newTransaction.
t2 setRootObject: 'copy' value: (d setAt: 'b' value: 2).
t2 commit.
d := db newTransaction getRootObject: 'copy'.
c that: 'rc6 test_values_survive_the_transaction_that_loaded_them' is: v , { (d getAt: 'a') elements. d getAt: 'b' }
  equals: #(#(1) #(1) 2).

"D34: the read token of an object root is its pointer; the check under the root lock never loads it (rc6
 patches get_atom: here the stub's isLoaded)."
x := fresh value: PBFileStorage.
db := (x at: 1) newDatabase: 'db'.
db newTransactionDo: [:t | t setRootObject: 'l' value: (t newObject: { 'v' -> 1 }). t setRootObject: 'x' value: 0].
(x at: 1) close.
sp := PBObjectSpace storage: (PBFileStorage path: (x at: 2) pathString).
db := sp openDatabase: 'db'.
tr := db newTransaction.
lst := tr getRootObject: 'l'.
v := { lst isLoaded }.
db newTransactionDo: [:t | t setRootObject: 'x' value: 1].
tr setRootObject: 'y' value: 2.
tr commit.
c that: 'rc6 test_reading_a_root_and_checking_it_at_commit_do_not_load_it'
  is: v , { lst isLoaded. (db newTransaction getRootObject: 'l') at: 'v'. db newTransaction getRootObject: 'y' }
  equals: #(false false 1 2).
sp close.

x := fresh value: PBFileStorage.
db := (x at: 1) newDatabase: 'db'.
db newTransactionDo: [:t | t setRootObject: 'd' value: (t newDictionary setAt: 'a' value: 1)].
tr := db newTransaction.
d := tr getRootObject: 'd'.
db newTransactionDo: [:t | t setRootObject: 'd' value: ((t getRootObject: 'd') setAt: 'a' value: 2)].
before := (x at: 3) readRoot.
tr setRootObject: 'd' value: (d setAt: 'b' value: (d getAt: 'a') + 8).
tr setRootObject: 'other' value: 5.
v := { [tr commit. 'committed'] on: PBConflictError do: [:e | 'conflict'] }.
t1 := db newTransaction.
c that: 'rc6 test_conflict_leaves_nothing_published' is: v , {
  (x at: 3) readRoot pointer = before pointer. (t1 getRootObject: 'd') getAt: 'a'. (t1 getRootObject: 'd') getAt: 'b'.
  t1 getRootObject: 'other'. db history first version }
  equals: #('conflict' true 2 nil nil 2).
t1 abort.

"=== R11: a collection assigned to a root replaces it ==="
x := fresh value: PBFileStorage.
db := (x at: 1) newDatabase: 'db'.
db newTransactionDo: [:t | t setRootObject: 'd' value: (t newDictionary setAt: 'a' value: 1)].
c that: 'rc6 test_blind_write_of_a_new_root_stores_it_as_written' is: (items value: db value: 'd') equals: { 'a' -> 1 }.

"rc6 bulk-builds with Dictionary.from_items: here a dictionary built outside any transaction."
db newTransactionDo: [:t | t setRootObject: 'src' value: (PBDictionary new setAt: 'z' value: 26)].
db newTransactionDo: [:t | t setRootObject: 'd' value: (t getRootObject: 'src')].
v := { items value: db value: 'd' }.
db newTransactionDo: [:t | t setRootObject: 'd' value: (PBDictionary new setAt: 'q' value: 1)].
c that: 'rc6 test_blind_write_of_a_value_whose_log_is_incomplete_replaces' is: v , { items value: db value: 'd' }
  equals: { { 'z' -> 26 }. { 'q' -> 1 } }.

db newTransactionDo: [:t | t setRootObject: 'e' value: (t newList appendLast: 1)].
db newTransactionDo: [:t | t setRootObject: 'e' value: (t newDictionary setAt: 'a' value: 1)].
c that: 'rc6 test_blind_write_over_a_different_type_replaces' is: (items value: db value: 'e') equals: { 'a' -> 1 }.

db newTransactionDo: [:t | t setRootObject: 'f' value: (t newDictionary setAt: 'a' value: 1)].
v := OrderedCollection new.
db newTransactionDo: [:t |
  v add: ((t getRootObject: 'f') getAt: 'a').
  t setRootObject: 'f' value: (t newDictionary setAt: 'b' value: 2)].
c that: 'rc6 test_read_root_replaced_by_a_fresh_collection_is_stored_as_written' is: v asArray , { items value: db value: 'f' }
  equals: { 1. { 'b' -> 2 } }.

db newTransactionDo: [:t | t setRootObject: 'g' value: ((t newDictionary setAt: 'a' value: 1) setAt: 'b' value: 2)].
db newTransactionDo: [:t | t removeRootObject: 'g'. t setRootObject: 'g' value: (t newDictionary setAt: 'c' value: 3)].
c that: 'rc6 test_remove_then_set_replaces' is: (items value: db value: 'g') equals: { 'c' -> 3 }.

db newTransactionDo: [:t | t setRootObject: 'h' value: (t newDictionary setAt: 'a' value: 1)].
t1 := db newTransaction.
t2 := db newTransaction.
t1 setRootObject: 'h' value: (t1 newDictionary setAt: 'b' value: 2).
t2 setRootObject: 'h' value: (t2 newDictionary setAt: 'c' value: 3).
t1 commit.
c that: 'rc6 test_unlinked_set_compares_against_the_base' is: {
  [t2 commit. 'committed'] on: PBConflictError do: [:e | 'conflict']. items value: db value: 'h' }
  equals: { 'conflict'. { 'b' -> 2 } }.

db newTransactionDo: [:t | t setRootObject: 'i' value: (t newDictionary setAt: 'a' value: 1)].
db newTransactionDo: [:t |
  t setRootObject: 'i' value: (t newDictionary setAt: 'b' value: 2).
  t setRootObject: 'i' value: (t newDictionary setAt: 'c' value: 3)].
c that: 'rc6 test_second_set_of_a_root_in_one_transaction_wins' is: (items value: db value: 'i') equals: { 'c' -> 3 }.

db newTransactionDo: [:t | t setRootObject: 'j' value: (t newDictionary setAt: 'a' value: 1)].
db newTransactionDo: [:t | t setRootObject: 'j' value: (t newDictionary setAt: 'c' value: 3)].
c that: 'rc6 test_set_replaces_an_unlinked_dictionary' is: (items value: db value: 'j') equals: { 'c' -> 3 }.

db newTransactionDo: [:t | t setRootObject: 'k' value: (t newDictionary setAt: 'a' value: 1)].
tr := db newTransaction.
held := tr newDictionary setAt: 'k' value: 1.
tr setRootObject: 'k' value: held.
tr commit.
v := OrderedCollection with: (items value: db value: 'k').
db newTransactionDo: [:t | t setRootObject: 'k' value: ((t getRootObject: 'k') removeAt: 'k')].
db newTransactionDo: [:t | t setRootObject: 'other' value: held].
v add: (items value: db value: 'k').
db newTransactionDo: [:t | t setRootObject: 'k' value: (held setAt: 'z' value: 9)].
v add: (items value: db value: 'k').
c that: 'rc6 test_committed_value_reused_later_does_not_replay_its_ops' is: v asArray
  equals: { { 'k' -> 1 }. #(). { 'k' -> 1. 'z' -> 9 } }.

db newTransactionDo: [:t | t setRootObject: 'm' value: (t newDictionary setAt: 'a' value: 1)].
tr := db newTransaction.
(tr getRootObject: 'm') getAt: 'a'.
held := tr newDictionary setAt: 'k' value: 1.
tr setRootObject: 'm2' value: held.
db newTransactionDo: [:t | t setRootObject: 'm' value: ((t getRootObject: 'm') setAt: 'a' value: 2)].
v := { [tr commit. 'committed'] on: PBConflictError do: [:e | 'conflict'] }.
db newTransactionDo: [:t | t setRootObject: 'm2' value: held].
c that: 'rc6 test_a_value_of_a_failed_commit_is_committed_by_a_later_transaction' is: v , { items value: db value: 'm2' }
  equals: { 'conflict'. { 'k' -> 1 } }.

"rc6's six parameters: 1 and 1.0, Decimal 1 and 1.00, one instant in two offsets, 0.0 and -0.0, (1, 'a')
 and (1.0, 'a'), true and 1."
c that: 'rc6 test_exactly_different_plain_values_conflict' is: ({
  { 1. 1.0 }. { Decimal fromString: '1'. Decimal fromString: '1.00' }.
  { DateTime year: 2026 month: 1 day: 1 hour: 12 minute: 0 second: 0 microsecond: 0 fold: 0 zone: ZoneOffset utc.
    DateTime year: 2026 month: 1 day: 1 hour: 13 minute: 0 second: 0 microsecond: 0 fold: 0 zone: (ZoneOffset microseconds: 3600000000) }.
  { 0.0. -0.0 }. { PBTuple withAll: { 1. 'a' }. PBTuple withAll: { 1.0. 'a' } }. { true. 1 } } collect: [:pair | | t |
    db newTransactionDo: [:s | s setRootObject: 'p' value: pair first].
    t := db newTransaction.
    t getRootObject: 'p'.
    db newTransactionDo: [:s | s setRootObject: 'p' value: pair last].
    t setRootObject: 'q' value: 1.
    [t commit. 'committed'] on: PBConflictError do: [:e | 'conflict']]) asSet asArray
  equals: #('conflict').

x := fresh value: PBFileStorage.
db := (x at: 1) newDatabase: 'db'.
v := { db history collect: [:e | e version] }.
0 to: 2 do: [:i | db newTransactionDo: [:t | t setRootObject: 'x' value: i]].
before := db history.
c that: 'rc6 test_history_lists_versions_newest_first' is: v , {
  (before collect: [:e | e version]) asArray.
  ((1 to: before size - 1) allSatisfy: [:i | ((before at: i) committedAt < (before at: i + 1) committedAt) not]).
  before first rootNames. before last rootNames }
  equals: { #(0). #(3 2 1 0). true. #('x'). #() }.

"=== run: ==="
c that: 'rc6 test_run_returns_the_result_and_commits' is: {
  db run: [:t | t setRootObject: 'x' value: 1. 'done']. db newTransaction getRootObject: 'x' } equals: #('done' 1).

db newTransactionDo: [:t | t setRootObject: 'n' value: 0].
attempts := OrderedCollection new.
r := db run: [:t | | k |
  attempts add: t.
  k := t getRootObject: 'n'.
  attempts size < 3 ifTrue: [
    db newTransactionDo: [:o | o setRootObject: 'n' value: (o getRootObject: 'n') + 100]].
  t setRootObject: 'n' value: k + 1.
  attempts size] retries: 10 backoff: #(0 0).
c that: 'rc6 test_run_retries_conflicts_then_succeeds' is: {
  r. db newTransaction getRootObject: 'n'. (attempts collect: [:t | t identityHash]) asSet size. attempts anySatisfy: [:t | t isActive] }
  equals: #(3 201 3 false).

calls := 0.
v := { [db run: [:t |
    calls := calls + 1.
    t getRootObject: 'n2'.
    db newTransactionDo: [:o | o setRootObject: 'n2' value: calls].
    t setRootObject: 'n2' value: -1] retries: 2 backoff: #(0 0). 'committed'] on: PBConflictError do: [:e | 'conflict'] }.
c that: 'rc6 test_run_exhausts_retries_and_reraises_the_conflict' is: v , { calls. db newTransaction getRootObject: 'n2' }
  equals: #('conflict' 3 3).

db newTransactionDo: [:t | t setRootObject: 'ix' value: t newDictionary].
calls := 0.
db run: [:t |
  calls := calls + 1.
  calls = 1 ifTrue: [
    db newTransactionDo: [:o | o setRootObject: 'ix' value: (o newDictionary addIndex: (PBEqualityIndex name: 'i' path: 'v'))]].
  t setRootObject: 'ix' value: (t newDictionary addIndex: (PBEqualityIndex name: 'i' path: 'v'))] retries: 1 backoff: #(0 0).
c that: 'rc6 test_run_retries_a_conflicting_blind_write' is: { calls. (db newTransaction getRootObject: 'ix') indexNames }
  equals: #(2 #('i')).

before := (x at: 3) readRoot epoch.
attempts := OrderedCollection new.
v := { [db run: [:t | attempts add: t. t setRootObject: 'x' value: 1. KeyNotFound signal: 'not a conflict']. 'none']
  on: KeyNotFound do: [:e | 'raised'] }.
c that: 'rc6 test_run_does_not_retry_other_errors' is: v , { attempts size. attempts first isActive. (x at: 3) readRoot epoch = before }
  equals: #('raised' 1 false true).

c that: 'rc6 test_run_validates_arguments' is: ({ #(-1 #(1 2)). { 1. #(500 100) }. { 1. #(-1 100) } } collect: [:args |
  [db run: [:t | nil] retries: args first backoff: args last. 'ran'] on: PBValidationError do: [:e | 'refused']]) asArray
  equals: #('refused' 'refused' 'refused').

c that: 'rc6 test_run_respects_a_transaction_ended_by_fn' is: {
  db run: [:t | t setRootObject: 'x' value: 7. t commit. 'ok']. db newTransaction getRootObject: 'x' } equals: #('ok' 7).

"=== the root lock and the storage ==="
x := fresh value: PBFileStorage.
space := PBObjectSpace storage: (x at: 3) lockTimeout: 50.
db := space newDatabase: 'db'.
tr := db newTransaction.
tr setRootObject: 'x' value: 1.
holder := PBFileStorage path: (x at: 2) pathString.
holder tryLockRoot.
before := (x at: 3) readRoot.
v := { [tr commit. 'committed'] on: PBTimeoutError do: [:e | 'timeout'] }.
holder unlockRoot.
holder close.
c that: 'rc6 test_root_lock_timeout_raises_and_publishes_nothing' is: v , { (x at: 3) readRoot pointer = before pointer. tr isActive }
  equals: #('timeout' true false).
space close.

x := fresh value: SeamStorage.
space := x at: 1.
db := space newDatabase: 'db'.
db newTransactionDo: [:t | t setRootObject: 'x' value: 0].
before := (x at: 3) readRoot.
(x at: 3) writer beforeAppend: [FileSystemError signal: 'injected failure in append:'].
tr := db newTransaction.
tr setRootObject: 'x' value: 1.
v := OrderedCollection new.
v add: ([tr commit. 'committed'] on: PBDBError do: [:e | 'refused']); add: tr isActive; add: (x at: 3) readRoot pointer = before pointer.
tr := db newTransaction.
tr setRootObject: 'x' value: 2.
v add: ([tr commit. 'committed'] on: PBUnexpectedError do: [:e | 'refused']).
space close.
reopened := PBObjectSpace storage: (PBFileStorage path: (x at: 2) pathString).
v add: ((reopened openDatabase: 'db') newTransaction getRootObject: 'x').
reopened close.
c that: 'rc6 test_segment_write_failure_aborts_and_disables_storage' is: v asArray equals: #('refused' false true 'refused' 0).

x := fresh value: SeamStorage.
space := x at: 1.
db := space newDatabase: 'db'.
db newTransactionDo: [:t | t setRootObject: 'x' value: 0].
(x at: 3) failOn: #_replaceRootFile call: 1.
tr := db newTransaction.
tr setRootObject: 'x' value: 1.
v := { [tr commit. 'committed'] on: PBUnexpectedError do: [:e | 'refused']. tr isActive }.
space close.
reopened := PBObjectSpace storage: (PBFileStorage path: (x at: 2) pathString).
c that: 'rc6 test_rename_failure_is_not_a_commit' is: v , { (reopened openDatabase: 'db') newTransaction getRootObject: 'x' }
  equals: #('refused' false 0).
reopened close.

x := fresh value: SeamStorage.
space := x at: 1.
db := space newDatabase: 'db'.
db newTransactionDo: [:t | t setRootObject: 'x' value: 0].
(x at: 3) failOn: #_syncDirectory call: 1.
tr := db newTransaction.
tr setRootObject: 'x' value: 1.
v := { [tr commit. 'committed'] on: PBDBError do: [:e | e messageText]. tr isActive }.
space close.
reopened := PBObjectSpace storage: (PBFileStorage path: (x at: 2) pathString).
c that: 'rc6 test_directory_fsync_failure_after_rename_is_a_commit' is: v , { (reopened openDatabase: 'db') newTransaction getRootObject: 'x' }
  equals: #('committed' false 1).
reopened close.

x := fresh value: PBFileStorage.
space := x at: 1.
names := (0 to: 7) collect: [:i | 'db' , i printString].
writers := names collect: [:each | DatabaseCreator new asActor].
futures := (1 to: names size) collect: [:i | (writers at: i) create: (names at: i) in: space].
v := (futures collect: [:f | f wait]) asArray.
c that: 'rc6 test_concurrent_creators_of_distinct_databases' is: { v. space listDatabases asArray } equals: { names asArray. names asArray }.

"=== the transaction contract (test_transaction_contract.py) ==="
db := space openDatabase: 'db0'.
tr := db newTransaction.
tr setRootObject: 'a' value: 1.
v := (Finisher new asActor finish: tr) wait.
c that: 'rc6 test_a_transaction_started_in_one_thread_commits_in_another' is: {
  v. db newTransaction getRootObject: 'a'. db newTransaction getRootObject: 'b' } equals: #(true 1 2).

db run: [:t | t setRootObject: 'n' value: 0].
t1 := db newTransaction.
t2 := db newTransaction.
tr := db newTransaction.
t1 setRootObject: 'x' value: 1.
t2 setRootObject: 'y' value: 2.
tr setRootObject: 'n' value: (tr getRootObject: 'n') + 1.
tr commit.
t1 commit.
t2 commit.
v := { db newTransaction getRootObject: 'x'. db newTransaction getRootObject: 'y'. db newTransaction getRootObject: 'n' }.
tr := db newTransaction.
tr getRootObject: 'n'.
db run: [:t | t setRootObject: 'n' value: 5].
tr setRootObject: 'n' value: 99.
c that: 'rc6 test_one_thread_keeps_several_transactions_open' is: v , { [tr commit. 'committed'] on: PBConflictError do: [:e | 'conflict'] }
  equals: #(1 2 1 'conflict').

tr := db newTransaction.
futures := #('a' 'b') collect: [:p | SharedWriter new asActor write: p into: tr].
futures do: [:f | f wait].
tr commit.
t1 := db newTransaction.
c that: 'rc6 test_one_transaction_used_from_two_threads_keeps_every_write' is:
  (#('a' 'b') allSatisfy: [:p | (0 to: 199) allSatisfy: [:i | (t1 getRootObject: p , i printString) = i]]) equals: true.
t1 abort.

db run: [:t | t setRootObject: 'n' value: 0].
attempts := OrderedCollection new.
v := OrderedCollection new.
db run: [:t | | k |
  attempts add: t.
  k := t getRootObject: 'n'.
  v add: k.
  v size = 1 ifTrue: [db run: [:o | o setRootObject: 'n' value: 10]].
  t setRootObject: 'n' value: k + 1] retries: 3.
c that: 'rc6 test_run_retries_in_a_fresh_transaction_after_a_conflict' is: {
  v asArray. (attempts at: 1) == (attempts at: 2). db newTransaction getRootObject: 'n' } equals: #(#(0 10) false 11).
space close.

"=== atoms of another space (rc6 _save_atom: an atom a transaction made belongs to its storage) ==="
x := fresh value: PBFileStorage.
db := (x at: 1) newDatabase: 'db'.
sp := fresh value: PBFileStorage.
tr := db newTransaction.
"rc6's context is the transaction; what its refusal compares is the context's storage, the one an
 atom carries here (decision P4-34)."
c that: 'rc6 test_atoms_created_in_a_transaction_carry_it_as_context' is: {
  tr newList isKindOf: PBList. tr newList _storage == (x at: 1) storage.
  (tr newObject: { 'a' -> 1 }) _storage == (x at: 1) storage.
  (tr newList appendLast: 1) _storage == (x at: 1) storage.
  ((tr newObject: { 'a' -> 1 }) with: 'b' value: 2) _storage == (x at: 1) storage.
  (x at: 1) storage == db space storage } equals: #(true true true true true true).
c that: 'a migrated record and a new index set belong to the storage of the atom they derive from (P4-34)' is: {
  ((tr newObject: { 'a' -> 1 }) _pbMigratedWithState: (PBFrozenDict withAssociations: { 'a' -> 2 })) _storage
    == (x at: 1) storage.
  ((PBIndexSet _unsavedWithState: (PBFrozenDict withAssociations: { 'root' -> nil }))
    _publishStorage: (x at: 1) storage; _withRoot: nil) _storage == (x at: 1) storage } equals: #(true true).
tr abort.
t1 := ((sp at: 1) newDatabase: 'o') newTransaction.
lst := t1 newList appendLast: 1.
tr := db newTransaction.
tr setRootObject: 'x' value: lst.
v := [tr commit. #committed] on: PBUserError do: [:e | e messageText].
c that: 'rc6 test_atom_from_another_space_is_rejected' is: {
  v isString and: [v endsWith: 'belongs to another storage; atoms cannot move between spaces'].
  tr isActive. db newTransaction getRootObject: 'x' } equals: #(true false nil).
t1 abort.
"An atom built with no transaction is adopted by the storage that saves it; one a transaction of
 the same storage made commits (rc6 _save_atom binds an atom with no context, and compares storages)."
t2 := db newTransaction.
db newTransactionDo: [:t | t setRootObject: 'y' value: ((PBList new appendLast: 2) appendLast: (t2 newList appendLast: 3))].
t2 abort.
lst := db newTransaction getRootObject: 'y'.
c that: 'an atom with no transaction, or of a transaction of the same storage, commits' is:
  { lst getAt: 0. (lst getAt: 1) getAt: 0 } equals: #(2 3).
(x at: 1) close.
(sp at: 1) close.

c report
] ensure: [base deleteAll].
