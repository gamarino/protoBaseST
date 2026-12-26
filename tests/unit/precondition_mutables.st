"EXPECT: ok 41"
"Mutable cells under the precondition model (phase 4, Task 8; proto_db v2.0.0rc6 transactions.py
 _mutable_view, new_mutable, get_mutable, set_mutable, remove_mutable, mutable_names, snapshot_mutable,
 _cell_violation; ported from tests/unit/test_precondition_mutables.py, the conflict rows of
 tests/unit/test_mutable_object.py and tests/unit/test_transactions_snapshot_mutable.py; rc6 spec R3,
 R6-R10, R35, R36).

 Every operation on a cell observes it: the first one that sees the base records #cell with the base's
 token (R8), #absent for an absent cell; a cell the transaction already wrote reads its own value and
 records nothing more (R9). So a blind setMutable:value: no longer lets the last writer win, writing the
 base value is still a write (R10), and removing a cell another transaction removed is a conflict.
 mutableNames records #cellNames with the token of the base's name tuple. snapshotMutable: reads the base
 and records nothing. Interleavings are explicit: open A, open B, commit B, commit A. Each check labelled
 'rc6 <function>' is the assertion of that rc6 test function, in the standalone mode."
Import from: 'protobase'.
Import from: '_check'.

| c base space db a b t cell read conflict outcome e attempts first second pre blind reader |
c := Check new.
base := FileSystem temp / ('pbst-precondition-mutables-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space newDatabase: 'db'.
cell := [:n | PBUnit kind: #cell root: nil key: n index: nil].
read := [:n | db newTransaction getMutable: n].
conflict := [:aTr | [aTr commit. nil] on: PBConflictError do: [:err | err return: err]].
outcome := [:err | err isNil ifTrue: ['no conflict'] ifFalse: [{ err unit. err database }]].

"test_blind_set_mutable_conflicts_with_concurrent_set"
db newTransactionDo: [:x | x newMutable: 'c' value: 0].
a := db newTransaction.
b := db newTransaction.
a setMutable: 'c' value: 1.
b setMutable: 'c' value: 2.
b commit.
e := conflict value: a.
c that: 'rc6 test_blind_set_mutable_conflicts_with_concurrent_set'
  is: { outcome value: e. read value: 'c' } equals: { { cell value: 'c'. 'db' }. 2 }.
c that: 'the text of a changed cell is rc6''s'
  is: (e isNil ifTrue: [nil] ifFalse: [e messageText])
  equals: 'Mutable ''c'' of database ''db'' was changed by a concurrent commit (unit CELL)'.

"test_set_mutable_other_cell_no_conflict"
db newTransactionDo: [:x | x newMutable: 'c1' value: 0. x newMutable: 'c2' value: 0].
a := db newTransaction.
b := db newTransaction.
a setMutable: 'c1' value: 1.
b setMutable: 'c2' value: 2.
b commit.
e := conflict value: a.
c that: 'rc6 test_set_mutable_other_cell_no_conflict'
  is: { outcome value: e. read value: 'c1'. read value: 'c2' } equals: { 'no conflict'. 1. 2 }.

"test_remove_mutable_of_cell_removed_by_other_conflicts"
db newTransactionDo: [:x | x newMutable: 'r' value: 0].
a := db newTransaction.
b := db newTransaction.
a removeMutable: 'r'.
b removeMutable: 'r'.
b commit.
c that: 'rc6 test_remove_mutable_of_cell_removed_by_other_conflicts'
  is: (outcome value: (conflict value: a)) equals: { cell value: 'r'. 'db' }.

"test_new_mutable_conflicts_when_other_created_it"
a := db newTransaction.
b := db newTransaction.
a newMutable: 'n' value: 1.
b newMutable: 'n' value: 2.
b commit.
e := conflict value: a.
c that: 'rc6 test_new_mutable_conflicts_when_other_created_it'
  is: { outcome value: e. read value: 'n' } equals: { { cell value: 'n'. 'db' }. 2 }.

"test_mutable_names_conflicts_on_concurrent_create"
space close.
space := PBObjectSpace storage: (PBFileStorage path: (base / 'names') pathString).
db := space newDatabase: 'db'.
read := [:n | db newTransaction getMutable: n].
db newTransactionDo: [:x | x newMutable: 'c' value: 0].
a := db newTransaction.
b := db newTransaction.
c that: 'A lists the cell names' is: a mutableNames asArray equals: #('c').
a setRootObject: 'r' value: 1.
b newMutable: 'd' value: 1.
b commit.
e := conflict value: a.
c that: 'rc6 test_mutable_names_conflicts_on_concurrent_create'
  is: (outcome value: e) equals: { PBUnit kind: #cellNames root: nil key: nil index: nil. 'db' }.
c that: 'the text of changed cell names is rc6''s'
  is: (e isNil ifTrue: [nil] ifFalse: [e messageText])
  equals: 'The mutable cell names of database ''db'' were changed by a concurrent commit (unit CELL_NAMES)'.

"test_mutable_names_no_conflict_on_value_change"
a := db newTransaction.
b := db newTransaction.
c that: 'A lists the cell names again' is: a mutableNames asArray equals: #('c' 'd').
a setRootObject: 'r' value: 2.
b setMutable: 'c' value: 5.
b commit.
e := conflict value: a.
c that: 'rc6 test_mutable_names_no_conflict_on_value_change'
  is: { outcome value: e. read value: 'c' } equals: { 'no conflict'. 5 }.
t := db newTransaction.
t mutableNames.
c that: 'mutableNames records the base''s name tuple'
  is: (t _readLog expectedFor: (PBUnit kind: #cellNames root: nil key: nil index: nil) ifAbsent: ['none'])
  equals: (PBTokens of: (PBTuple withAll: #('c' 'd'))).
t abort.

"test_writing_base_value_keeps_precondition (R10)"
db newTransactionDo: [:x | x newMutable: 'base' value: 0].
a := db newTransaction.
b := db newTransaction.
a setMutable: 'base' value: 0.
b setMutable: 'base' value: 9.
b commit.
c that: 'rc6 test_writing_base_value_keeps_precondition'
  is: (outcome value: (conflict value: a)) equals: { cell value: 'base'. 'db' }.

"test_retry_starts_with_fresh_log"
db newTransactionDo: [:x | x newMutable: 'ra' value: 0. x newMutable: 'rb' value: 0].
attempts := OrderedCollection new.
db run: [:x |
  attempts add: { x. x _readLog preconditions size }.
  attempts size = 1
    ifTrue: [
      x setMutable: 'ra' value: (x getMutable: 'ra') + 1.
      db run: [:other | other setMutable: 'ra' value: 100]]
    ifFalse: [x setMutable: 'rb' value: (x getMutable: 'rb') + 1]]
  retries: 3 backoff: #(0 0).
first := attempts first.
second := attempts last.
c that: 'rc6 test_retry_starts_with_fresh_log'
  is: { attempts size. first first == second first. first last. second last.
        (second first _readLog preconditions collect: [:each | each key]) asArray.
        read value: 'ra'. read value: 'rb' }
  equals: { 2. false. 0. 0. { cell value: 'rb' }. 100. 1 }.

"test_get_mutable_records_the_base_token"
db newTransactionDo: [:x | x newMutable: 'g' value: 1].
a := db newTransaction.
a getMutable: 'g'.
a getMutable: 'missing'.
pre := a _readLog.
c that: 'rc6 test_get_mutable_records_the_base_token'
  is: { pre expectedFor: (cell value: 'missing') ifAbsent: ['none'].
        pre expectedFor: (cell value: 'g') ifAbsent: ['none'] }
  equals: { PBTokens absent. PBKeys exactToken: 1 }.
a abort.

"test_read_of_own_write_adds_no_precondition (R9)"
a := db newTransaction.
a newMutable: 'own' value: 1.
a setMutable: 'own' value: 2.
c that: 'it reads its own write' is: (a getMutable: 'own') equals: 2.
c that: 'rc6 test_read_of_own_write_adds_no_precondition'
  is: (a _readLog preconditions collect: [:each | each key -> each value]) asArray
  equals: { (cell value: 'own') -> PBTokens absent }.
a commit.

"test_set_after_remove_and_create_keeps_the_base_precondition (R8)"
db newTransactionDo: [:x | x newMutable: 'k' value: 0].
a := db newTransaction.
b := db newTransaction.
a removeMutable: 'k'.
a newMutable: 'k' value: 3.
b setMutable: 'k' value: 4.
b commit.
c that: 'rc6 test_set_after_remove_and_create_keeps_the_base_precondition'
  is: (outcome value: (conflict value: a)) equals: { cell value: 'k'. 'db' }.

"test_aba_by_value_holds (R7)"
db newTransactionDo: [:x | x newMutable: 'aba' value: 0].
a := db newTransaction.
a setMutable: 'aba' value: 1.
db newTransactionDo: [:x | x setMutable: 'aba' value: 5].
db newTransactionDo: [:x | x setMutable: 'aba' value: 0].
e := conflict value: a.
c that: 'rc6 test_aba_by_value_holds' is: { outcome value: e. read value: 'aba' } equals: { 'no conflict'. 1 }.

"test_exact_token_distinguishes_equal_values (R6)"
db newTransactionDo: [:x | x newMutable: 'ex' value: 1].
a := db newTransaction.
a setMutable: 'ex' value: 2.
db newTransactionDo: [:x | x setMutable: 'ex' value: 1.0].
c that: 'rc6 test_exact_token_distinguishes_equal_values'
  is: (outcome value: (conflict value: a)) equals: { cell value: 'ex'. 'db' }.

"test_intentions_apply_on_the_current_map (R35)"
db newTransactionDo: [:x | x newMutable: 'im' value: 0].
a := db newTransaction.
b := db newTransaction.
a setMutable: 'im' value: 1.
b newMutable: 'im2' value: 2.
b commit.
e := conflict value: a.
c that: 'rc6 test_intentions_apply_on_the_current_map'
  is: { outcome value: e. read value: 'im'. read value: 'im2' } equals: { 'no conflict'. 1. 2 }.

"test_mutable_object.py: test_concurrent_read_modify_write_conflicts"
db newTransactionDo: [:x | x newMutable: 'rmw' value: 0].
a := db newTransaction.
b := db newTransaction.
a setMutable: 'rmw' value: (a getMutable: 'rmw') + 1.
b setMutable: 'rmw' value: (b getMutable: 'rmw') + 1.
a commit.
first := space storage readRoot.
e := conflict value: b.
c that: 'rc6 test_concurrent_read_modify_write_conflicts'
  is: { e notNil. b isActive. space storage readRoot pointer = first pointer. read value: 'rmw' } equals: { true. false. true. 1 }.

"test_mutable_object.py: test_exact_token_rewrite_conflicts_for_a_reader"
db newTransactionDo: [:x | x newMutable: 'er' value: 1].
a := db newTransaction.
a getMutable: 'er'.
db newTransactionDo: [:x | x setMutable: 'er' value: 1.0].
a setRootObject: 'other' value: 1.
c that: 'rc6 test_exact_token_rewrite_conflicts_for_a_reader'
  is: (outcome value: (conflict value: a)) equals: { cell value: 'er'. 'db' }.

"test_mutable_object.py: test_blind_writes_conflict"
db newTransactionDo: [:x | x newMutable: 'bw' value: 0].
a := db newTransaction.
b := db newTransaction.
a setMutable: 'bw' value: 'first'.
b setMutable: 'bw' value: 'second'.
a commit.
e := conflict value: b.
c that: 'rc6 test_blind_writes_conflict' is: { outcome value: e. read value: 'bw' } equals: { { cell value: 'bw'. 'db' }. 'first' }.

"test_mutable_object.py: test_concurrent_creators_conflict"
a := db newTransaction.
b := db newTransaction.
a newMutable: 'cc' value: 1.
b newMutable: 'cc' value: 2.
a commit.
e := conflict value: b.
c that: 'rc6 test_concurrent_creators_conflict' is: { e notNil. read value: 'cc' } equals: { true. 1 }.

"test_mutable_object.py: test_blind_set_of_a_concurrently_removed_mutable_conflicts"
db newTransactionDo: [:x | x newMutable: 'bs' value: 1].
a := db newTransaction.
a setMutable: 'bs' value: 2.
db newTransactionDo: [:x | x removeMutable: 'bs'].
e := conflict value: a.
c that: 'rc6 test_blind_set_of_a_concurrently_removed_mutable_conflicts'
  is: { outcome value: e. read value: 'bs' } equals: { { cell value: 'bs'. 'db' }. nil }.

"test_mutable_object.py: test_blind_set_over_a_concurrently_recreated_mutable_conflicts"
db newTransactionDo: [:x | x newMutable: 'rc' value: 1].
blind := db newTransaction.
reader := db newTransaction.
blind setMutable: 'rc' value: 'blind'.
reader setMutable: 'rc' value: (reader getMutable: 'rc') + 1.
db newTransactionDo: [:x | x removeMutable: 'rc'].
db newTransactionDo: [:x | x newMutable: 'rc' value: 'recreated'].
c that: 'rc6 test_blind_set_over_a_concurrently_recreated_mutable_conflicts'
  is: { (conflict value: blind) notNil. (conflict value: reader) notNil. read value: 'rc' } equals: { true. true. 'recreated' }.

"test_mutable_object.py: test_blind_set_over_a_cell_recreated_with_the_base_value_holds (R7)"
db newTransactionDo: [:x | x newMutable: 'rb1' value: 1].
blind := db newTransaction.
blind setMutable: 'rb1' value: 'blind'.
db newTransactionDo: [:x | x removeMutable: 'rb1'].
db newTransactionDo: [:x | x newMutable: 'rb1' value: 1].
e := conflict value: blind.
c that: 'rc6 test_blind_set_over_a_cell_recreated_with_the_base_value_holds'
  is: { outcome value: e. read value: 'rb1' } equals: { 'no conflict'. 'blind' }.

"test_mutable_object.py: test_remove_of_a_concurrently_removed_mutable_conflicts"
db newTransactionDo: [:x | x newMutable: 'rr' value: 1].
a := db newTransaction.
a removeMutable: 'rr'.
db newTransactionDo: [:x | x removeMutable: 'rr'].
e := conflict value: a.
c that: 'rc6 test_remove_of_a_concurrently_removed_mutable_conflicts'
  is: { outcome value: e. read value: 'rr' } equals: { { cell value: 'rr'. 'db' }. nil }.

"test_mutable_object.py: test_read_then_concurrent_remove_conflicts"
db newTransactionDo: [:x | x newMutable: 'rt' value: 1].
a := db newTransaction.
a getMutable: 'rt'.
a setRootObject: 'r' value: 1.
db newTransactionDo: [:x | x removeMutable: 'rt'].
c that: 'rc6 test_read_then_concurrent_remove_conflicts'
  is: (outcome value: (conflict value: a)) equals: { cell value: 'rt'. 'db' }.

"test_mutable_object.py: test_absent_read_then_concurrent_create_conflicts"
a := db newTransaction.
c that: 'an absent cell reads nil' is: (a getMutable: 'ar') equals: nil.
a setRootObject: 'r' value: 1.
db newTransactionDo: [:x | x newMutable: 'ar' value: 1].
c that: 'rc6 test_absent_read_then_concurrent_create_conflicts'
  is: (outcome value: (conflict value: a)) equals: { cell value: 'ar'. 'db' }.

"test_mutable_object.py: test_mutable_reads_do_not_conflict_with_root_writes"
db newTransactionDo: [:x | x newMutable: 'ns' value: 1. x setRootObject: 'ns' value: 1].
a := db newTransaction.
a setMutable: 'ns' value: (a getMutable: 'ns') + 1.
db newTransactionDo: [:x | x setRootObject: 'ns' value: 100].
e := conflict value: a.
c that: 'rc6 test_mutable_reads_do_not_conflict_with_root_writes'
  is: { outcome value: e. read value: 'ns' } equals: { 'no conflict'. 2 }.

"test_mutable_object.py: test_root_reads_do_not_conflict_with_mutable_writes"
a := db newTransaction.
a setRootObject: 'ns' value: (a getRootObject: 'ns') + 1.
db newTransactionDo: [:x | x setMutable: 'ns' value: 100].
e := conflict value: a.
t := db newTransaction.
c that: 'rc6 test_root_reads_do_not_conflict_with_mutable_writes'
  is: { outcome value: e. t getRootObject: 'ns'. t getMutable: 'ns' } equals: { 'no conflict'. 101. 100 }.

"test_transactions_snapshot_mutable.py: snapshotMutable: answers the base, records nothing."
db newTransactionDo: [:x | x newMutable: 'sx' value: 1. x newMutable: 'sother' value: 0].
t := db newTransaction.
t setMutable: 'sx' value: 2.
t newMutable: 'sy' value: 3.
c that: 'rc6 test_snapshot_mutable_never_shows_the_transactions_own_writes'
  is: { t snapshotMutable: 'sx'. t snapshotMutable: 'sy'. t getMutable: 'sx' } equals: #(1 nil 2).
t abort.
t := db newTransaction.
c that: 'snapshotMutable: reads the base' is: (t snapshotMutable: 'sx') equals: 1.
c that: 'snapshotMutable: records nothing' is: t _readLog preconditions size equals: 0.
db newTransactionDo: [:x | x setMutable: 'sx' value: 5].
t setMutable: 'sother' value: 1.
e := conflict value: t.
c that: 'rc6 test_snapshot_mutable_is_not_recorded_in_the_read_set'
  is: { outcome value: e. read value: 'sx'. read value: 'sother' } equals: { 'no conflict'. 5. 1 }.
t := db newTransaction.
t abort.
c that: 'rc6 test_snapshot_mutable_on_a_finished_transaction_raises'
  signals: PBUserError during: [t snapshotMutable: 'sx'].
c that: 'snapshotMutable: checks the name' signals: PBValidationError during: [db newTransaction snapshotMutable: ''].

"A refused newMutable: records its read (rc6 _mutable_view runs before the refusal)."
t := db newTransaction.
c that: 'newMutable: of an existing cell' signals: PBValidationError containing: 'already exists' during: [
  t newMutable: 'sx' value: 1].
c that: 'the refused newMutable: recorded the cell'
  is: (t _readLog expectedFor: (cell value: 'sx') ifAbsent: ['none']) equals: (PBKeys exactToken: 5).
t abort.

space close.
c report displayNl
] ensure: [base deleteAll].
