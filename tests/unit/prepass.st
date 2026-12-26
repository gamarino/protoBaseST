"EXPECT: ok 29"
"The commit protocol of the precondition model (phase 4, Task 10; proto_db v2.0.0rc6 spec section 8, R31-R36,
 R64, R65, A-6): preparation and pre-pass in the caller, delta validation under the space root. Ported from rc6
 tests/unit/test_prepass.py (9 functions), with the plan's required cases: the round does no storage read and no
 reapplication when the root did not move (rc6 required test 8), a pre-pass conflict never reaches the round
 runner, the full check against R1 when there is no candidate (pre-flight F31), and the round flag of P4-14.

 Interleavings are forced with seams, never with clocks (rc6's hooks):
  - PrepassSpace before: aBlock runs aBlock once, after the next commit's pre-pass and before the commit is
    queued (rc6 before_lock_step patches _commit_root); stale: true makes every pre-pass read its transaction's
    snapshot as R0 (rc6 tests/support/stale_prepass.py); noRecord: true answers no published root (no candidate);
    queued counts the commits queued on the round runner;
  - PrepassPublisher gate: n holds the round (answers #locked, nothing decided) until n commits are queued, so
    they are decided in one round (rc6's held round and group queue); it records, at each build, the space's
    round flag and PBRootHeld isHeld;
  - PrepassStorage counts the atoms loaded while the space root is held (PBRootHeld isHeld; rc6 LockStorage
    held_reads; no atom cache, so every load is a read) and the root lock acquisitions (rc6 root_locks);
  - the space's commit trace (PBObjectSpace >> _traceCommits:) gives the pre-passes, the delta validations
    ({ #delta. transaction. R0 pointer. R1 version }), the reapplications with whether the root was held, and
    the comparisons made under the root.
 Every case runs with the space's verifyDelta: true but the cost case (rc6 ruling 2 of its Task 12): each
 delta validation is checked against a full validation of the same root."
Import from: 'protobase'.
Import from: '_check'.

PBFileStorage subclass: #PrepassStorage instanceVariableNames: 'heldReads rootLocks'.
PrepassStorage >> reset
  heldReads := Atom on: 0.
  rootLocks := Atom on: 0.
PrepassStorage >> heldReads
  ^ heldReads isNil ifTrue: [0] ifFalse: [heldReads value].
PrepassStorage >> rootLocks
  ^ rootLocks isNil ifTrue: [0] ifFalse: [rootLocks value].
PrepassStorage >> _pbLoad: aPointer into: anAtom within: aChain
  (heldReads notNil and: [PBRootHeld isHeld]) ifTrue: [heldReads swap: [:n | n + 1]].
  ^ super _pbLoad: aPointer into: anAtom within: aChain.
PrepassStorage >> tryLockRoot
  rootLocks isNil ifFalse: [rootLocks swap: [:n | n + 1]].
  ^ super tryLockRoot.

PBPublisher subclass: #PrepassPublisher instanceVariableNames: 'gate seen'.
PrepassPublisher >> gate: n
  gate := n.
PrepassPublisher >> seen
  ^ seen ifNil: [#()].
PrepassPublisher >> publishGroup: entries
  (gate notNil and: [(entries count: [:e | e transaction notNil]) < gate]) ifTrue: [
    ^ Array new: entries size withAll: #locked].
  gate := nil.
  ^ super publishGroup: entries.
PrepassPublisher >> _build: anEntry on: aRecord stamp: aStamp
  seen := self seen copyWith: { space _inRound. PBRootHeld isHeld }.
  ^ super _build: anEntry on: aRecord stamp: aStamp.

PBObjectSpace subclass: #PrepassSpace instanceVariableNames: 'pending queued mode gatePublisher'.
PrepassSpace >> _newRunner
  gatePublisher := PrepassPublisher space: self.
  ^ PBRoundRunner space: self publisher: gatePublisher.
PrepassSpace >> publisher
  ^ gatePublisher.
PrepassSpace >> before: aBlock
  pending isNil ifTrue: [pending := Atom on: nil].
  pending swap: [:old | aBlock].
PrepassSpace >> stale: aBoolean
  mode := aBoolean ifTrue: [#stale] ifFalse: [nil].
PrepassSpace >> noRecord: aBoolean
  mode := aBoolean ifTrue: [#none] ifFalse: [nil].
PrepassSpace >> queued
  ^ queued isNil ifTrue: [0] ifFalse: [queued value].
PrepassSpace >> resetQueued
  queued := Atom on: 0.
PrepassSpace >> _publishedRecordFor: aTransaction
  | p |
  mode == #none ifTrue: [^ nil].
  (mode == #stale and: [aTransaction _snapshotPointer notNil]) ifTrue: [
    p := aTransaction _snapshotPointer.
    ^ PBRootRecord segment: p segmentBytes offset: p offset epoch: 0].
  ^ super _publishedRecordFor: aTransaction.
PrepassSpace >> _commitEntry: anEntry
  | action |
  anEntry transaction notNil ifTrue: [
    queued isNil ifFalse: [queued swap: [:n | n + 1]].
    pending isNil ifFalse: [
      action := nil.
      pending swap: [:old | action := old. nil].
      action isNil ifFalse: [action value]]].
  ^ super _commitEntry: anEntry.

Object subclass: #Committer.
Committer class >> settle: aFuture
  ^ [aFuture waitWithin: 120000] on: TimeoutError do: [:e | 'no outcome within 120 s'].
Committer >> commit: aTransaction
  ^ [aTransaction commit. 'ok'] on: Error do: [:e | { e class name. e messageText }].

| c base n storage space db seed content write committed conflict events reapplied deltas key t a d r0 epoch
  scenarios t1 t2 results version cellUnit outcome |
c := Check new.
base := FileSystem temp / ('pbst-prepass-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
n := 0.
"A new space (verifyDelta on, trace on) over a new PrepassStorage."
storage := nil. space := nil. db := nil.
seed := [:count |
  n := n + 1.
  storage := PrepassStorage path: (base / n printString) pathString atomCacheEntries: 0.
  space := PrepassSpace storage: storage lockTimeout: 600000.
  db := space newDatabase: 'db'.
  db verifyDelta: true.
  db newTransactionDo: [:x | | dd |
    dd := x newDictionary.
    0 to: count - 1 do: [:i | dd := dd setAt: 'k' , i printString value: i].
    x setRootObject: 'd' value: dd]].
content := [| out |
  out := Dictionary new.
  db newTransactionDo: [:x | (x getRootObject: 'd') items do: [:each | out at: each key put: each value]].
  out].
write := [:aTx :aKey :aValue | aTx setRootObject: 'd' value: ((aTx getRootObject: 'd') setAt: aKey value: aValue)].
committed := [:aKey :aValue | | x | x := db newTransaction. write value: x value: aKey value: aValue. x commit].
conflict := [:aTx | [aTx commit. 'no conflict'] on: PBConflictError do: [:err | err return: err unit]].
key := [:k | PBUnit kind: #key root: 'd' key: k index: nil].
events := [:kind | (space _commitTrace ifNil: [#()]) select: [:e | e first == kind]].
reapplied := [{ (events value: #reapplied) count: [:e | e last == true]. (events value: #reapplied) count: [:e | e last ~~ true] }].
deltas := [events value: #delta].

"rc6 test_prepass_unchanged_root_no_storage_reads_under_lock"
seed value: 100.
t := db newTransaction.
c that: 't reads k1' is: ((t getRootObject: 'd') getAt: 'k1') equals: 1.
write value: t value: 'new' value: 1.
committed value: 'k2' value: -2.
storage reset.
space _traceCommits: true.
t commit.
c that: 'rc6 test_prepass_unchanged_root_no_storage_reads_under_lock'
  is: { storage heldReads. reapplied value. (content value) at: 'new'. (content value) at: 'k2' }
  equals: { 0. #(0 1). 1. -2 }.
c that: 'the candidate was published (A-6, R64)' is: (events value: #candidate) size equals: 1.

"rc6 required test 8: with the root unchanged, the round does no storage read and no reapplication."
seed value: 100.
t := db newTransaction.
(t getRootObject: 'd') getAt: 'k1'.
write value: t value: 'new' value: 1.
storage reset.
space _traceCommits: true.
t commit.
c that: 'with the root unchanged, the round does no storage read and no reapplication'
  is: { storage heldReads. reapplied value. (events value: #candidate) size. deltas value size. (events value: #full) size }
  equals: { 0. #(0 0). 1. 0. 0 }.

"rc6 test_prepass_changed_root_validates_and_reapplies_once"
seed value: 100.
t := db newTransaction.
c that: 't reads k1 (changed)' is: ((t getRootObject: 'd') getAt: 'k1') equals: 1.
write value: t value: 'new' value: 1.
version := t _root version.
space before: [committed value: 'k2' value: -2].
space _traceCommits: true.
t commit.
c that: 'rc6 test_prepass_changed_root_validates_and_reapplies_once'
  is: { reapplied value. deltas value size. (deltas value collect: [:e | e at: 4]) asArray. (content value) at: 'new'. (content value) at: 'k2' }
  equals: { #(1 0). 1. { version + 1 }. 1. -2 }.
c that: 'with the root changed, it validates by diff (verified against the full check) and reapplies once'
  is: { (events value: #verified) size. (events value: #full) size } equals: #(1 0).

"rc6 test_prepass_changed_root_conflict_names_the_first_unit"
seed value: 100.
t := db newTransaction.
d := t getRootObject: 'd'.
c that: 't reads k1, k2, k3' is: { d getAt: 'k1'. d getAt: 'k2'. d getAt: 'k3' } equals: #(1 2 3).
t newMutable: 'cell' value: 0.
space before: [db newTransactionDo: [:x |
  x setRootObject: 'd' value: (((x getRootObject: 'd') setAt: 'k3' value: -3) setAt: 'k2' value: -2).
  x newMutable: 'cell' value: 5]].
c that: 'rc6 test_prepass_changed_root_conflict_names_the_first_unit' is: (conflict value: t) equals: (key value: 'k2').

"rc6 test_prepass_conflict_raised_without_taking_lock; a pre-pass conflict never reaches the round runner."
seed value: 100.
t := db newTransaction.
(t getRootObject: 'd') getAt: 'k1'.
write value: t value: 'new' value: 1.
committed value: 'k1' value: -1.
storage reset.
space resetQueued.
c that: 'rc6 test_prepass_conflict_raised_without_taking_lock'
  is: { conflict value: t. storage rootLocks. space queued. (content value) includesKey: 'new' }
  equals: { key value: 'k1'. 0. 0. false }.
c that: 'a pre-pass conflict ends the transaction' is: t isActive equals: false.

"rc6 test_delta_validation_cost_independent_of_read_set (verifyDelta off: it compares everything)"
seed value: 1000.
db verifyDelta: false.
a := db newTransaction.
d := a getRootObject: 'd'.
c that: 'a reads the 1000 keys' is: ((0 to: 999) inject: 0 into: [:sum :i | sum + (d getAt: 'k' , i printString)])
  equals: ((0 to: 999) inject: 0 into: [:sum :i | sum + i]).
c that: 'a records at least 1000 preconditions' is: a _readLog preconditions size >= 1000 equals: true.
a setRootObject: 'x' value: 1.
space before: [committed value: 'unrelated' value: 1].
space _traceCommits: true.
a commit.
c that: 'rc6 test_delta_validation_cost_independent_of_read_set: at most the diff size compared under the root'
  is: { (events value: #compared) size <= 2. (content value) at: 'unrelated' } equals: { true. 1 }.

"rc6 test_group_commit_second_entry_builds_on_first: two commits pre-passed on R0, decided in one round."
seed value: 100.
r0 := storage readRoot.
t1 := db newTransaction. t2 := db newTransaction.
write value: t1 value: 'a' value: 1.
write value: t2 value: 'b' value: 2.
space publisher gate: 2.
space _traceCommits: true.
results := ({ t1. t2 } collect: [:x | Committer new asActor commit: x]) collect: [:f | Committer settle: f].
c that: 'both commits of the group succeed' is: results asArray equals: #('ok' 'ok').
c that: 'rc6 test_group_commit_second_entry_builds_on_first'
  is: { storage readRoot epoch - r0 epoch. reapplied value. deltas value size.
    (deltas value collect: [:e | (e at: 2) == t1 or: [(e at: 2) == t2]]) asArray.
    (deltas value collect: [:e | (e at: 3) = r0 pointer]) asArray. (content value) at: 'a'. (content value) at: 'b' }
  equals: { 1. #(1 0). 1. #(true). #(true). 1. 2 }.
c that: 'the first entry published its candidate' is: (events value: #candidate) size equals: 1.
c that: 'P4-14: every build ran with the round flag set and the root held' is: (space publisher seen allSatisfy: [:e | e = #(true true)])
  equals: true.
c that: 'P4-14: the round flag is down between rounds' is: space _inRound equals: false.

"rc6 test_read_only_transaction_never_conflicts (R23)"
seed value: 100.
db newTransactionDo: [:x | x newMutable: 'cell' value: 0].
t := db newTransaction.
c that: 'the read-only transaction reads' is: { (t getRootObject: 'd') getAt: 'k1'. (t getMutable: 'cell') notNil } equals: #(1 true).
db newTransactionDo: [:x |
  x setRootObject: 'd' value: ((x getRootObject: 'd') setAt: 'k1' value: -1).
  x setMutable: 'cell' value: 9].
epoch := storage readRoot epoch.
storage reset.
space resetQueued.
t commit.
c that: 'rc6 test_read_only_transaction_never_conflicts' is: { storage rootLocks. storage readRoot epoch. space queued }
  equals: { 0. epoch. 0 }.

"rc6 test_delta_validation_of_root_and_cell_units: { name. read. concurrent. unit (nil: no conflict) }"
cellUnit := [:k | PBUnit kind: #cell root: nil key: k index: nil].
scenarios := {
  { 'cell'. [:x | x getMutable: 'c']. [:x | x setMutable: 'c' value: 9]. cellUnit value: 'c' }.
  { 'cell_names'. [:x | x mutableNames]. [:x | x newMutable: 'z' value: 1]. PBUnit kind: #cellNames root: nil key: nil index: nil }.
  { 'object_root'. [:x | x getRootObject: 'obj']. [:x | x setRootObject: 'obj' value: 2]. PBUnit kind: #root root: 'obj' key: nil index: nil }.
  { 'other_cell'. [:x | x getMutable: 'c']. [:x | x setMutable: 'other' value: 9]. nil }.
  { 'root_names'. [:x | x rootNames]. [:x | x setRootObject: 'zz' value: 1]. PBUnit kind: #rootNames root: nil key: nil index: nil } }.
results := scenarios collect: [:s |
  seed value: 1.
  db newTransactionDo: [:x | x newMutable: 'c' value: 0. x newMutable: 'other' value: 0. x setRootObject: 'obj' value: 1].
  t := db newTransaction.
  (s at: 2) value: t.
  t setRootObject: 'x' value: 1.
  space before: [db newTransactionDo: [:x | (s at: 3) value: x]].
  space _traceCommits: true.
  { s at: 1. conflict value: t. deltas value size. (events value: #verified) size }].
c that: 'rc6 test_delta_validation_of_root_and_cell_units'
  is: results asArray
  equals: (scenarios collect: [:s | { s at: 1. (s at: 4) ifNil: ['no conflict']. 1. 1 }]) asArray.

"rc6 test_stale_prepass_delta_validation_decides_under_the_lock"
seed value: 100.
space stale: true.
t := db newTransaction.
(t getRootObject: 'd') getAt: 'k1'.
write value: t value: 'new' value: 1.
committed value: 'k2' value: -2.
space _traceCommits: true.
t commit.
c that: 'rc6 test_stale_prepass_delta_validation_decides_under_the_lock[composes]'
  is: { deltas value size. (events value: #verified) size. (content value) at: 'new'. (content value) at: 'k2' }
  equals: #(1 1 1 -2).
t := db newTransaction.
(t getRootObject: 'd') getAt: 'k1'.
write value: t value: 'other' value: 1.
committed value: 'k1' value: -1.
storage reset.
space _traceCommits: true.
c that: 'rc6 test_stale_prepass_delta_validation_decides_under_the_lock[conflicts]'
  is: { conflict value: t. deltas value size. storage rootLocks. (content value) includesKey: 'other' }
  equals: { key value: 'k1'. 1. 1. false }.
space stale: false.

"Pre-flight F31: with no candidate (no published root the pre-pass can read), the full check runs against R1."
seed value: 100.
space noRecord: true.
t := db newTransaction.
(t getRootObject: 'd') getAt: 'k1'.
write value: t value: 'new' value: 1.
space before: [committed value: 'k1' value: -1].
space _traceCommits: true.
c that: 'with no candidate, the full check runs against R1 and finds the conflict'
  is: { conflict value: t. (events value: #full) size. deltas value size. (events value: #prepass) size }
  equals: { key value: 'k1'. 1. 0. 0 }.
t := db newTransaction.
(t getRootObject: 'd') getAt: 'k1'.
write value: t value: 'new' value: 1.
space before: [committed value: 'k2' value: -2].
space _traceCommits: true.
c that: 'with no candidate, the full check runs against R1, then the writes are reapplied on it'
  is: { conflict value: t. (events value: #full) size. reapplied value. (content value) at: 'new'. (content value) at: 'k2' }
  equals: { 'no conflict'. 1. #(1 0). 1. -2 }.
space noRecord: false.

"Without the seams, a plain space: the pre-pass candidate is published (the default _publishedRecordFor:)."
space := PBObjectSpace storage: (PBFileStorage path: (base / 'plain') pathString).
db := space newDatabase: 'db'.
db newTransactionDo: [:x | x setRootObject: 'd' value: (x newDictionary setAt: 'k' value: 1)].
space _traceCommits: true.
db newTransactionDo: [:x | write value: x value: 'j' value: 2].
c that: 'a plain space publishes the candidate' is: { (events value: #prepass) size. (events value: #candidate) size }
  equals: #(1 1).
c that: 'the delta verification is off by default' is: space _verifiesDelta equals: false.
"run:retries: records each conflicted attempt while the commits are traced (phase 4, Task 19, carried from
 Task 10): the database, the attempt, permitHeld, the unit and the text."
outcome := 0.
outcome := [db run: [:x | | t |
    t := x getRootObject: 'd'.
    outcome < 2 ifTrue: [
      outcome := outcome + 1.
      db newTransactionDo: [:y | write value: y value: 'k' value: 10 + outcome]].
    x setRootObject: 'd' value: (t setAt: 'k' value: (t getAt: 'k') + 1)] retries: 3 backoff: #(0 0). 'ok']
  on: Error do: [:e | e return: e class name , ': ' , e messageText].
c that: 'run: records each conflicted attempt, with its unit'
  is: { outcome. (events value: #attempt) collect: [:e | { e at: 2. e at: 3. e at: 4. (e at: 5) key } ] }
  equals: { 'ok'. { { 'db'. 0. false. 'k' }. { 'db'. 1. false. 'k' } } }.
space close.

c report displayNl
] ensure: [base deleteAll].
