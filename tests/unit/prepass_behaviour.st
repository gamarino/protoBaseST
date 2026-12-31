"EXPECT: ok 12"
"The commit protocol's behaviour, measured through the storage only (phase 4, Task 10; rc6 spec section 8, R31,
 R39, R64, R65; review M1): no seam of the protocol is used, so the same file runs on a tree without the
 protocol and fails there (the red evidence of the task report). The storage counts the atoms it loads while
 it holds the root lock (no atom cache: every load is a read) and the root lock acquisitions; the space
 counts the commits queued and runs one action of the test after a commit is prepared and before it is
 queued (before:); its publisher answers #locked to a round until n commits are queued together (gate:), so
 they are decided in one round.

 The database root 'd' holds 1000 keys; a reader reads every one (1000 preconditions).
 (1) A commit whose preconditions fail against the published root never reaches the queue and takes no root
     lock (R31).
 (2) A commit on the root it started from reads nothing under the root lock (R64).
 (3) A commit on a root that moved after it was prepared, by an unrelated key, is validated by the diff:
     fewer than 200 loads under the lock, where checking the 1000 reads loads over 1000 (R65, R39); its
     write is reapplied on the current root, the concurrent write kept.
 (4) The same, when the concurrent change is a key it read late (k993, so a full check walks the tree): PBConflictError, and nothing of it published.
 (5) Two such readers queued together, one round: the second entry is validated by the diff of the root the
     first one built (R32), fewer than 200 loads under the lock for both, both published.
 (6) The commit trace (a test seam, values phase 1, Task 6, T13): off by default, isTracingCommits false and a
     commit traces nothing; with _traceCommits: true, isTracingCommits is true and a commit on the root it began
     on traces { #prepass. it. R0's pointer } then { #candidate. it }; _traceCommits: false stops it again.
 (8) The delta plan's tiers, through the protocol (Task 6, P1): a transaction reads the root 'o', a key window of
     'd' (a range) and the cell 'c'; a concurrent commit after its preparation changes the cell and a key inside
     the window: the delta validation names the range (it ranks before every cell); when it also changes 'o',
     the root unit (it ranks before every range). verifyDelta is on, so the full validation agrees.
 (7) The delta plan's rank (Task 6, P1) is one SmallInteger, tier * 2^32 + position: the last position of a tier
     ranks before the first of the next, and a position at or above 2^32 is PBUnexpectedError, never a wrap."
Import from: 'protobase'.
Import from: '_check'.

PBFileStorage subclass: #BehaviourStorage instanceVariableNames: 'held locks'.
BehaviourStorage >> reset
  held := Atom on: 0.
  locks := Atom on: 0.
BehaviourStorage >> held
  ^ held isNil ifTrue: [0] ifFalse: [held value].
BehaviourStorage >> locks
  ^ locks isNil ifTrue: [0] ifFalse: [locks value].
BehaviourStorage >> _pbLoad: aPointer into: anAtom within: aChain
  (held notNil and: [self holdsRootLock]) ifTrue: [held swap: [:n | n + 1]].
  ^ super _pbLoad: aPointer into: anAtom within: aChain.
BehaviourStorage >> tryLockRoot
  locks isNil ifFalse: [locks swap: [:n | n + 1]].
  ^ super tryLockRoot.

PBPublisher subclass: #BehaviourPublisher instanceVariableNames: 'gate'.
BehaviourPublisher >> gate: n
  gate := n.
BehaviourPublisher >> publishGroup: entries
  (gate notNil and: [(entries count: [:e | e transaction notNil]) < gate]) ifTrue: [
    ^ Array new: entries size withAll: #locked].
  gate := nil.
  ^ super publishGroup: entries.

PBObjectSpace subclass: #BehaviourSpace instanceVariableNames: 'pending queued gatePublisher'.
BehaviourSpace >> _newRunner
  gatePublisher := BehaviourPublisher space: self.
  ^ PBRoundRunner space: self publisher: gatePublisher.
BehaviourSpace >> publisher
  ^ gatePublisher.
BehaviourSpace >> before: aBlock
  pending isNil ifTrue: [pending := Atom on: nil].
  pending swap: [:old | aBlock].
BehaviourSpace >> queued
  ^ queued isNil ifTrue: [0] ifFalse: [queued value].
BehaviourSpace >> resetQueued
  queued := Atom on: 0.
BehaviourSpace >> _commitEntry: anEntry
  | action |
  anEntry transaction notNil ifTrue: [
    queued isNil ifFalse: [queued swap: [:n | n + 1]].
    pending isNil ifFalse: [
      action := nil.
      pending swap: [:old | action := old. nil].
      action isNil ifFalse: [action value]]].
  ^ super _commitEntry: anEntry.

Object subclass: #BehaviourCommitter.
BehaviourCommitter >> commit: aTransaction
  ^ [aTransaction commit. 'ok'] on: Error do: [:e | e class name].

| c base storage space db reader write conflict t t1 t2 results tracing events r0 ranked |
c := Check new.
base := FileSystem temp / ('pbst-prepass-behaviour-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
"A transaction that read the 1000 keys and writes aKey."
reader := [:aKey | | x d |
  x := db newTransaction.
  d := x getRootObject: 'd'.
  0 to: 999 do: [:i | d getAt: 'k' , i printString].
  x setRootObject: 'd' value: (d setAt: aKey value: 1).
  x].
write := [:aKey :aValue | db newTransactionDo: [:x | x setRootObject: 'd' value: ((x getRootObject: 'd') setAt: aKey value: aValue)]].
conflict := [:aTx | [aTx commit. 'no conflict'] on: PBConflictError do: [:e | e return: 'conflict']].
storage := BehaviourStorage path: (base / 'space') pathString atomCacheEntries: 0.
space := BehaviourSpace storage: storage lockTimeout: 600000.
db := space newDatabase: 'db'.
"The root 'd' holds k0..k999."
db newTransactionDo: [:x | | d | d := x newDictionary. 0 to: 999 do: [:i | d := d setAt: 'k' , i printString value: i].
  x setRootObject: 'd' value: d].

"(1)"
t := reader value: 'new1'.
write value: 'k1' value: -1.
storage reset. space resetQueued.
c that: 'a pre-pass conflict never enqueues and takes no root lock'
  is: { conflict value: t. space queued. storage locks } equals: #('conflict' 0 0).

"(2)"
t := reader value: 'new2'.
storage reset.
t commit.
c that: 'with the root unchanged, the round reads nothing under the root lock' is: storage held equals: 0.

"(3)"
t := reader value: 'new3'.
space before: [write value: 'other3' value: 3].
storage reset.
c that: 'with the root changed after the preparation, the round validates by the diff, the write reapplied on the current root'
  is: { conflict value: t. storage held < 200.
    db newTransactionDo: [:x | { (x getRootObject: 'd') getAt: 'new3'. (x getRootObject: 'd') getAt: 'other3' }] }
  equals: #('no conflict' true #(1 3)).

"(4)"
t := reader value: 'new4'.
space before: [write value: 'k993' value: -993].
storage reset.
c that: 'with a read key changed after the preparation, the round conflicts by the diff'
  is: { conflict value: t. storage held < 200. db newTransactionDo: [:x | (x getRootObject: 'd') has: 'new4'] }
  equals: #('conflict' true false).

"(5)"
t1 := reader value: 'g1'.
t2 := db newTransaction.
t2 getRootObject: 'd'.
0 to: 999 do: [:i | (t2 getRootObject: 'd') getAt: 'k' , i printString].
t2 setRootObject: 'e' value: 2.
space publisher gate: 2.
storage reset.
results := ({ t1. t2 } collect: [:x | BehaviourCommitter new asActor commit: x]) collect: [:f | f waitWithin: 120000].
c that: 'a group of two readers: the second validated by the diff of the first one''s root, both published'
  is: { results asArray. storage held < 200. storage locks.
    db newTransactionDo: [:x | { (x getRootObject: 'd') getAt: 'g1'. x getRootObject: 'e' }] }
  equals: #(#('ok' 'ok') true 1 #(1 2)).

"(6)"
c that: 'the commit trace is off by default, and a commit then traces nothing'
  is: { space isTracingCommits. db newTransactionDo: [:x | x setRootObject: 'f' value: 1. 1]. space _commitTrace }
  equals: #(false 1 nil).
space _traceCommits: true.
tracing := space isTracingCommits.
t := db newTransaction.
t setRootObject: 'f' value: 2.
r0 := space _snapshotRecord pointer.
t commit.
events := space _commitTrace.
space _traceCommits: false.
c that: 'with the trace on, a commit on its own root traces the pre-pass, then the candidate'
  is: { tracing. events collect: [:e | e first]. events collect: [:e | (e at: 2) == t].
    ((events at: 1) at: 3) = r0. (events at: 1) size. (events at: 2) size }
  equals: #(true #(#prepass #candidate) #(true true) true 3 2).
c that: 'with the trace stopped, isTracingCommits is false and nothing is kept'
  is: { space isTracingCommits. space _commitTrace } equals: #(false nil).

"(8)"
db verifyDelta: true.
db newTransactionDo: [:x | x newMutable: 'c' value: 0. x setRootObject: 'o' value: 0].
ranked := [:aConcurrent | | x |
  x := db newTransaction.
  x getRootObject: 'o'.
  (x getRootObject: 'd') keysAfter: 'k5'.
  x getMutable: 'c'.
  x setRootObject: 'w' value: 1.
  space before: [db newTransactionDo: aConcurrent].
  [x commit. 'no conflict'] on: Error do: [:e |
    e return: ((e isKindOf: PBConflictError) ifTrue: [e unit kind] ifFalse: [e class name , ': ' , e messageText])]].
c that: 'a range and a cell changed: the delta validation names the range'
  is: (ranked value: [:x | x setMutable: 'c' value: 1.
    x setRootObject: 'd' value: ((x getRootObject: 'd') setAt: 'k50' value: -50)])
  equals: #range.
c that: 'a root, a range and a cell changed: the delta validation names the root'
  is: (ranked value: [:x | x setMutable: 'c' value: 2. x setRootObject: 'o' value: 1.
    x setRootObject: 'd' value: ((x getRootObject: 'd') setAt: 'k51' value: -51)])
  equals: #root.
db verifyDelta: false.
space close.

"(7)"
c that: 'a rank orders by tier, then by position'
  is: { PBDeltaPlan _rankOfTier: 1 position: 1. (PBDeltaPlan _rankOfTier: 0 position: 4294967295) < (PBDeltaPlan _rankOfTier: 1 position: 1).
    (PBDeltaPlan _rankOfTier: 1 position: 4294967295) < (PBDeltaPlan _rankOfTier: 2 position: 1) }
  equals: #(4294967297 true true).
c that: 'a position at or above 2^32 is refused as an engine defect'
  is: ([PBDeltaPlan _rankOfTier: 2 position: 4294967296. 'no refusal'] on: PBUnexpectedError do: [:e |
    e return: ((e messageText includesSubstring: 'beyond the rank''s 32 bits') ifTrue: ['refused'] ifFalse: [e messageText])])
  equals: 'refused'.
c report displayNl
] ensure: [base deleteAll].
