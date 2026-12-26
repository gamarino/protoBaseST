"EXPECT: ok 4"
"An extractor runs in the caller, never under the root lock (phase 4, Task 8; rewritten in place from
 indexed queries plan Task 4b, ruling IQ1, decision P4-17; rc6 spec P-C, R11 and section 9, 'What is
 retired'; rc6 test_no_user_code_under_lock.py's rule, whose rows are Task 10's). The blind-write merge
 that ran an extractor inside the commit's build is retired: a collection written to a root replaces it
 (R11), so a build compares tokens and sets entries, engine code only. An extractor runs when a mutator
 of an indexed collection runs, in the transaction that calls it: its exception, of whatever class,
 passes through unchanged (never wrapped) and fails that transaction alone, before its commit, standalone,
 in a group commit and in a cluster round.

 The extractor 'flaky' raises ZeroDivide for a record whose 'bad' is true (the exception it raised is
 kept, to compare with the one each writer reports) and answers the id otherwise. Unchanged means the
 class and the text the block raised, never a wrapper: protoST's Future wait signals an equal exception
 (same class and text), not the same object.
 (a) Standalone: a read-modify-write of the indexed root 'd' that adds a bad record fails with
 ZeroDivide, the class and text the block raised; nothing of it is in the root; then the next commit
 succeeds, and its record is indexed (two checks). (b) Group commit (D52): three writers, each writing its
 own root as a new indexed dictionary holding one record, on a storage that holds the root lock until
 the two good ones have saved their atoms: the middle one fails in its caller with the block's
 ZeroDivide and never reaches the queue; the first and the third commit in one publish. (c) The cluster
 round of a one-node cluster (PBClusterRound over an in-process coordinator, not the simulator; its first
 permit is held until the two good commits are queued, so they join one round; the lease is 20 s with
 the least drift margin R78b allows, so a permission is believed for 6.6 s and the send reserve cannot
 split the round (R121); the startup grace is 3 s, since its default, lease plus margin, would outlast
 the 30 s permit wait): only the middle writer fails, with ZeroDivide (class and text); the first and the
 third commit; the trace shows one permit and one replicate (one round); and the round runner still
 serves the next round: a fourth commit succeeds. Spaces go to out/idx_merge_extractor (git ignores
 out/), a new directory per run."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_cluster_commit'.

"gate: n, the number of distinct indexed dictionaries step 0 must have saved before the root lock can be
 taken (step 0 also saves each commit's pre-pass maps, unindexed dictionaries, phase 4 Task 10); saved, how
 many it has seen; replaces, the publishes."
PBFileStorage subclass: #GroupGate instanceVariableNames: 'gate seen replaces'.
GroupGate >> gate: n
  gate := n.
  seen := Atom on: #().
GroupGate >> saved
  ^ seen isNil ifTrue: [0] ifFalse: [seen value size].
GroupGate >> replaces
  ^ replaces ifNil: [0].
GroupGate >> save: anAtom
  ((anAtom isKindOf: PBDictionary) and: [seen notNil and: [anAtom indexNames notEmpty]])
    ifTrue: [seen swap: [:old | (old anySatisfy: [:each | each == anAtom]) ifTrue: [old] ifFalse: [old copyWith: anAtom]]].
  ^ super save: anAtom.
GroupGate >> tryLockRoot
  (gate notNil and: [self saved < gate]) ifTrue: [^ false].
  gate := nil.
  ^ super tryLockRoot.
GroupGate >> replaceRoot: aRecord
  replaces := self replaces + 1.
  ^ super replaceRoot: aRecord.
GroupGate >> _log: aString
  ^ nil.

Object subclass: #Writer instanceVariableNames: 'index'.
Writer >> index: anIndex
  index := anIndex.
"Adds aRecord to the root 'd' of aDatabase, a read-modify-write, and commits: 'ok' or { class name. text }."
Writer >> write: aRecord in: aDatabase
  ^ [aDatabase newTransactionDo: [:t |
      t setRootObject: 'd' value: ((t getRootObject: 'd') setAt: (aRecord at: 'id') value: aRecord)]. 'ok']
    on: Error do: [:e | e return: { e class name asString. e messageText }].
"Writes aRecord into a root of its own, a new dictionary indexed by the extractor, and commits."
Writer >> writeOwn: aRecord in: aDatabase
  ^ [aDatabase newTransactionDo: [:t |
      t setRootObject: 'r' , (aRecord at: 'id') printString
        value: ((t newDictionary addIndex: index) setAt: (aRecord at: 'id') value: aRecord)]. 'ok']
    on: Error do: [:e | e return: { e class name asString. e messageText }].

| c dir raised record index space db storage outcome results root writers waitFor kit seam w f before ok trace roots bad |
c := Check new.
dir := 'out/idx_merge_extractor' asFileReference / ('run-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
dir ensureCreateDirectory.
raised := Atom on: nil.
PBKeySpec registerExtractor: 'flaky' block: [:r |
    ((PBKeySpec path: 'bad') extract: r) == true ifTrue: [
      [1 / 0] on: ZeroDivide do: [:e | raised swap: [:old | e]. e pass]].
    (PBKeySpec path: 'id') extract: r]
  version: '1'.
record := [:id :bad | PBObject withAll: { 'id' -> id. 'bad' -> bad }].
index := PBEqualityIndex name: 'by_flaky' keySpec: (PBKeySpec extractor: 'flaky').
"The root of aDb: five good records, indexed."
root := [:aDb | aDb newTransactionDo: [:t | | d |
  d := PBDictionary new.
  1 to: 5 do: [:i | d := d setAt: i value: (record value: i value: false)].
  t setRootObject: 'd' value: (d addIndex: index)]].
"{ count. the ids. the index's count. validate } of the root 'd' read in a new transaction."
outcome := [:aDb | | d |
  d := aDb newTransaction getRootObject: 'd'.
  { d count. d keys asArray. (d getIndex: 'by_flaky') count. [d validate. true] on: PBDBError do: [:e | e return: e class name] }].
"What the block raised last, as a Writer reports an error: { class name. text }; nil when it raised
 nothing since it was cleared."
ok := [raised value isNil ifTrue: [nil] ifFalse: [{ raised value class name asString. raised value messageText }]].
"The own roots of aDb, 'r<id>', each { id. its index's count }."
roots := [:aDb | | t |
  t := aDb newTransaction.
  ((t rootNames select: [:n | n first = $r]) asArray collect: [:n | | d |
    d := t getRootObject: n. { d keys first. (d getIndex: 'by_flaky') count }])].

"(a) and (b) standalone."
space := PBObjectSpace storage: (PBFileStorage path: (dir / 'standalone') pathString).
db := space newDatabase: 'db'.
root value: db.
results := { Writer new write: (record value: 6 value: true) in: db }.
c that: 'standalone: the writer whose mutator runs the failing extractor fails with the block''s own exception, unchanged'
  is: { results first. results first = ok value. outcome value: db }
  equals: { #('ZeroDivide' 'ZeroDivide'). true. { 5. #(1 2 3 4 5). 5. true } }.
results := { Writer new write: (record value: 7 value: false) in: db }.
c that: 'standalone: then the next commit succeeds and is indexed'
  is: { results first. outcome value: db } equals: { 'ok'. { 6. #(1 2 3 4 5 7). 6. true } }.
space close.

"(b) group commit: the writers run one after the other (a good one once the previous good one's step 0
 has saved its dictionary; the bad one until its caller failed), the root lock held until the two good
 ones have saved theirs."
storage := GroupGate path: (dir / 'group') pathString.
space := PBObjectSpace storage: storage lockTimeout: 600000.
db := space newDatabase: 'db'.
root value: db.
raised swap: [:old | nil].
before := storage replaces.
storage gate: 2.
waitFor := [:n | | deadline |
  deadline := Time millisecondClockValue + 120000.
  [storage saved >= n or: [Time millisecondClockValue > deadline]] whileFalse: [(Future after: 5) wait]].
writers := OrderedCollection new.
writers addLast: ((Writer new index: index; yourself) asActor writeOwn: (record value: 10 value: false) in: db).
waitFor value: 1.
bad := (Writer new index: index; yourself) asActor writeOwn: (record value: 11 value: true) in: db.
writers addLast: bad.
[bad waitWithin: 120000] on: TimeoutError do: [:e | e return: nil].
writers addLast: ((Writer new index: index; yourself) asActor writeOwn: (record value: 12 value: false) in: db).
waitFor value: 2.
results := writers asArray collect: [:fut | [fut waitWithin: 120000] on: TimeoutError do: [:e | e return: 'no outcome within 120 s']].
c that: 'group commit: one extractor fails in its caller: only that writer fails, with its exception; the others commit in one publish'
  is: { results. (results at: 2) = ok value. roots value: db. storage replaces - before }
  equals: { { 'ok'. #('ZeroDivide' 'ZeroDivide'). 'ok' }. true. #(#(10 1) #(12 1)). 1 }.
space close.

"(c) the cluster round of a one-node cluster: only the failing commit fails (maintainer, 2026-11-19)."
SeamRound setUp.
kit := CommitKit ids: #('s0') dir: dir / 'cluster'
  options: (Dictionary new at: #leaseDuration put: 20000; at: #driftMargin put: 13400; at: #startupGrace put: 3000; at: #requestTimeout put: 300; yourself).
space := kit open: 's0'.
(kit waitUntil: [((kit node: 's0') stats at: 'rejoining') not])
  ifFalse: [Error signal: 's0 was still rejoining at the kit''s deadline'].
db := space newDatabase: 'db'.
root value: db.
raised swap: [:old | nil].
seam := SeamRound resetSeamOf: 's0'.
seam permitGate swap: [:x | Future new].
before := seam permitGate value.
writers := OrderedCollection new.
writers addLast: ((Writer new index: index; yourself) asActor writeOwn: (record value: 20 value: false) in: db).
(kit waitUntil: [| rs | rs := (SeamRound roundOf: 's0') roundState. rs batch size + rs queue size = 1])
  ifFalse: [Error signal: 'the first commit did not join the gated round within the kit''s deadline'].
bad := (Writer new index: index; yourself) asActor writeOwn: (record value: 21 value: true) in: db.
writers addLast: bad.
kit settle: bad.
writers addLast: ((Writer new index: index; yourself) asActor writeOwn: (record value: 22 value: false) in: db).
(kit waitUntil: [| rs | rs := (SeamRound roundOf: 's0') roundState. rs batch size + rs queue size = 2])
  ifFalse: [Error signal: 'the second commit did not join the gated round within the kit''s deadline'].
before resolve: true.
results := writers asArray collect: [:fut | kit settle: fut].
trace := seam calls: #('permit' 'replicate').
w := Writer new asActor.
f := kit settle: (w write: (record value: 23 value: false) in: db).
c that: 'cluster round: only the writer whose mutator ran the failing extractor fails, with its class and text; the others commit in one round; the next round is served'
  is: { results. (results at: 2) = ok value. trace. f. roots value: db. outcome value: db }
  equals: { { 'ok'. #('ZeroDivide' 'ZeroDivide'). 'ok' }. true. #('permit' 'replicate').
    'ok'. #(#(20 1) #(22 1)). { 6. #(1 2 3 4 5 23). 6. true } }.
kit shutdown.
c report displayNl.
