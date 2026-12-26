"EXPECT: ok 12"
"Group commit on a standalone storage under the commit protocol of phase 4 (Task 10): ported from rc6
 tests/concurrency/test_standalone_group_commit.py (4 functions) and rc6 tests/unit/test_transactions.py::
 test_a_group_commit_leader_building_another_threads_transaction_fails_fast_on_its_calls. Every commit is
 prepared and pre-passed in its own actor, then decided by the space's round runner: commits queued together
 are built in one round, each on the root the previous one built, published with one flush and one publish.

 The grouping is forced by a condition, never by a clock (rc6 delays the first flush by 0.2 s): GroupPublisher
 gate: n answers #locked (the root lock held, nothing decided) to every round until n commits are queued
 together, so the n commits are decided in one round; its #publish arm fails the next publish of the root
 (PBUnexpectedError 'injected publish failure'), its bad: set makes the build of those transactions fail with
 an error that is no PBError (rc6 TypeError 'a bug in one commit'), and its probe: block runs at every build
 with the entry (the leader test). The delta verification is on (PBDatabase >> verifyDelta:) throughout."
Import from: 'protobase'.
Import from: '_check'.

PBFileStorage subclass: #GroupStorage instanceVariableNames: 'armed replaces'.
GroupStorage >> arm: aSymbol
  armed := aSymbol.
GroupStorage >> replaces
  ^ replaces ifNil: [0].
GroupStorage >> replaceRoot: aRecord
  | mode |
  mode := armed.
  armed := nil.
  mode == #publish ifTrue: [^ PBUnexpectedError signal: 'injected publish failure'].
  replaces := self replaces + 1.
  ^ super replaceRoot: aRecord.
GroupStorage >> _log: aString
  ^ nil.

PBPublisher subclass: #GroupPublisher instanceVariableNames: 'gate bad probe'.
GroupPublisher >> gate: n
  gate := n.
GroupPublisher >> bad: aCollection
  bad := aCollection.
GroupPublisher >> probe: aBlock
  probe := aBlock.
GroupPublisher >> publishGroup: entries
  (gate notNil and: [(entries count: [:e | e transaction notNil]) < gate]) ifTrue: [
    ^ Array new: entries size withAll: #locked].
  gate := nil.
  ^ super publishGroup: entries.
GroupPublisher >> _build: anEntry on: aRecord stamp: aStamp
  probe isNil ifFalse: [probe value: anEntry].
  (bad notNil and: [bad anySatisfy: [:t | t == anEntry transaction]]) ifTrue: [
    ^ ZeroDivide new signal: 'a bug in one commit'].
  ^ super _build: anEntry on: aRecord stamp: aStamp.

PBObjectSpace subclass: #GroupSpace instanceVariableNames: 'groupPublisher'.
GroupSpace >> _newRunner
  groupPublisher := GroupPublisher space: self.
  ^ PBRoundRunner space: self publisher: groupPublisher.
GroupSpace >> publisher
  ^ groupPublisher.

Object subclass: #Committer.
Committer class >> settle: aFuture
  ^ [aFuture waitWithin: 120000] on: TimeoutError do: [:e | 'no outcome within 120 s'].
Committer >> commit: aTransaction
  ^ [aTransaction commit. 'ok'] on: Error do: [:e | { e class name. e messageText }].
"Commits n := n + 1 until it publishes, answering the number of conflicts it met (rc6 worker)."
Committer >> incrementIn: db
  | conflicts |
  conflicts := 0.
  [[| tr | tr := db newTransaction.
    tr setRootObject: 'n' value: (tr getRootObject: 'n') + 1.
    tr commit.
    true] on: PBConflictError do: [:e | conflicts := conflicts + 1. e return: false]] whileFalse.
  ^ conflicts.

| c base threads open storage space db epoch versions results txs values conflicts reopened seen cells |
c := Check new.
base := FileSystem temp / ('pbst-group-commit-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
threads := 8.
open := [:name |
  storage := GroupStorage path: (base / name) pathString.
  space := GroupSpace storage: storage lockTimeout: 600000.
  db := space newDatabase: 'db'.
  db verifyDelta: true].
values := [:x | (0 to: threads - 1) collect: [:i | x getRootObject: 'k' , i printString]].

"rc6 test_queued_commits_share_one_flush_and_one_publish"
open value: 'shared'.
epoch := storage readRoot epoch.
conflicts := storage replaces.
versions := db history size.
txs := (0 to: threads - 1) collect: [:i | | tr | tr := db newTransaction. tr setRootObject: 'k' , i printString value: i. tr].
space publisher gate: threads.
results := (txs collect: [:tr | Committer new asActor commit: tr]) collect: [:f | Committer settle: f].
c that: 'rc6 test_queued_commits_share_one_flush_and_one_publish: every commit succeeds'
  is: results asArray equals: (Array new: threads withAll: 'ok').
c that: 'rc6 test_queued_commits_share_one_flush_and_one_publish: one publish, one version per commit'
  is: { storage readRoot epoch - epoch. storage replaces - conflicts. db history size - versions }
  equals: { 1. 1. threads }.
c that: 'rc6 test_queued_commits_share_one_flush_and_one_publish: every value published'
  is: (db newTransactionDo: [:x | values value: x]) asArray equals: (0 to: threads - 1) asArray.
space close.
reopened := PBObjectSpace storage: (PBFileStorage path: (base / 'shared') pathString).
c that: 'rc6 test_queued_commits_share_one_flush_and_one_publish: every value read back after a reopen'
  is: ((reopened openDatabase: 'db') newTransactionDo: [:x | values value: x]) asArray equals: (0 to: threads - 1) asArray.
reopened close.

"rc6 test_a_conflict_inside_a_group_is_detected_and_retried"
open value: 'retried'.
db newTransactionDo: [:x | x setRootObject: 'n' value: 0].
space publisher gate: threads.
conflicts := ((1 to: threads) collect: [:i | Committer new asActor incrementIn: db]) collect: [:f | Committer settle: f].
c that: 'rc6 test_a_conflict_inside_a_group_is_detected_and_retried: no lost update'
  is: (db newTransactionDo: [:x | x getRootObject: 'n']) equals: threads.
c that: 'rc6 test_a_conflict_inside_a_group_is_detected_and_retried: all but one of the group conflict'
  is: { conflicts allSatisfy: [:n | n isInteger]. (conflicts inject: 0 into: [:a :b | a + b]) >= (threads - 1) }
  equals: #(true true).
space close.

"rc6 test_a_failed_publish_fails_every_commit_of_the_group"
open value: 'failed'.
epoch := storage readRoot epoch.
txs := (0 to: threads - 1) collect: [:i | | tr | tr := db newTransaction. tr setRootObject: 'k' , i printString value: i. tr].
space publisher gate: threads.
storage arm: #publish.
results := (txs collect: [:tr | Committer new asActor commit: tr]) collect: [:f | Committer settle: f].
c that: 'rc6 test_a_failed_publish_fails_every_commit_of_the_group: every commit gets the injected error'
  is: (results allSatisfy: [:r | r isArray and: [(r at: 2) includesSubstring: 'injected publish failure']]) equals: true.
c that: 'rc6 test_a_failed_publish_fails_every_commit_of_the_group: nothing of it is visible'
  is: { storage readRoot epoch - epoch. (db newTransactionDo: [:x | values value: x]) asArray asSet asArray }
  equals: { 0. #(nil) }.
db newTransactionDo: [:x | x setRootObject: 'after' value: 1].
c that: 'rc6 test_a_failed_publish_fails_every_commit_of_the_group: the storage still commits'
  is: (db newTransactionDo: [:x | x getRootObject: 'after']) equals: 1.
space close.

"rc6 test_an_unexpected_error_of_one_commit_fails_only_that_commit"
open value: 'bug'.
epoch := storage readRoot epoch.
txs := (1 to: 3) collect: [:i | | tr | tr := db newTransaction. tr setRootObject: 'g' , i printString value: i. tr].
space publisher bad: { txs at: 2 }.
space publisher gate: 3.
results := (txs collect: [:tr | Committer new asActor commit: tr]) collect: [:f | Committer settle: f].
c that: 'rc6 test_an_unexpected_error_of_one_commit_fails_only_that_commit'
  is: { results first. (results at: 2) first. results last. storage readRoot epoch - epoch.
    db newTransactionDo: [:x | { x getRootObject: 'g1'. x getRootObject: 'g2'. x getRootObject: 'g3' }] }
  equals: { 'ok'. 'ZeroDivide'. 'ok'. 1. #(1 nil 3) }.
space close.

"rc6 test_a_group_commit_leader_building_another_threads_transaction_fails_fast_on_its_calls: the round
 runner builds every commit while its caller waits for it; a call the build makes on the transaction fails
 fast ('committing'), it never waits for the caller (in rc6, which waits on that transaction's lock and
 deadlocks both threads)."
open value: 'leader'.
db newTransactionDo: [:x | #('a' 'b' 'c' 'z') do: [:n | x newMutable: n value: 0]].
seen := OrderedCollection new.
space publisher probe: [:entry |
  entry transaction isNil ifFalse: [
    seen add: ([entry transaction getMutable: 'c'. 'answered'] on: PBUserError do: [:e | e return: e messageText])]].
cells := #('z' 'a' 'b').
txs := cells collect: [:n | | tr | tr := db newTransaction. tr setMutable: n value: 1. tr].
space publisher gate: 3.
results := (txs collect: [:tr | Committer new asActor commit: tr]) collect: [:f | Committer settle: f].
c that: 'rc6 test_a_group_commit_leader_building_another_threads_transaction_fails_fast_on_its_calls: all commit'
  is: { results asArray. db newTransactionDo: [:x | cells collect: [:n | x getMutable: n]] }
  equals: { #('ok' 'ok' 'ok'). #(1 1 1) }.
c that: 'rc6 test_a_group_commit_leader_building_another_threads_transaction_fails_fast_on_its_calls: the calls fail fast'
  is: { seen size. seen allSatisfy: [:t | t isString and: [t includesSubstring: 'committing']] }
  equals: #(3 true).
space close.

c report displayNl
] ensure: [base deleteAll].
