"EXPECT: ok 25"
"The purity and root-held scopes do not cross a concurrency boundary (phase 4, Task 24; decision P4-100; spec
 P-C, R27; protoST 0.19.0 LANGUAGE.md 8.8).

 PBPurity extracting: and PBRootHeld during: bind a ScopedValue for the dynamic extent of their block, on the
 thread and in the turn that runs it. Nothing they bind may be seen elsewhere: a probe that leaked would refuse
 a read of another actor that runs while an extractor runs (a false PBUserError), or, worse, hide a real one;
 and a concurrent reader that saw isHeld would take the space root as held by itself. This test checks, for
 each of the two scopes:
 (1) inside the block the scope answers true, and after it false (the control);
 (2) a message sent from inside the block to an actor runs with the scope false;
 (3) a thenDo: callback of a Future settled inside the block, and the callback of a timer Future that fires
     while the block still runs, see it false;
 (4) a message to the reader actor that, waited inside the block, runs on a worker while the binding is live
     sees it false;
 and, through the engine:
 (5) an extractor running for a mutation (PBKeySpec extract:) asks a reader actor to read through the same
     transaction: the actor's read is not refused and the actor does not see isExtracting, while the
     extractor's own read is refused (the control);
 (6) while a commit round holds the space root (HeldProbeStorage >> save:, which the publisher calls inside
     PBRootHeld during: for the build), a reader actor asked and waited for there does not see isHeld; the
     control is that the round did save there; the commit lands.
 Every wait is on a Future the reader settles; nothing is ordered by time.

 Sensitivity: the battery (1)-(4) also runs over LeakyScope, a deliberately process-wide variant (one Atom
 shared by every thread, set for the extent of the block), defined here only. It must be seen leaking in (2),
 (3) and (4); so a binding that crossed a boundary would fail this test, not pass it silently. Cases (5) and
 (6) were seen red against a copy of src whose two scopes were made process-wide the same way (Task 24
 report, ruling B).

 tests/unit/scoped_isolation_one_worker.sh runs this file with PROTOST_WORKERS=1, where a waited message runs
 on top of the waiting turn, on the thread that holds the binding (LANGUAGE.md 10.4)."
Import from: 'protobase'.
Import from: '_check'.

"A scope under test: its name, a block that opens it around a block, and a block that reads it."
Object subclass: #ScopeUnderTest instanceVariableNames: 'name opener reader'.
ScopeUnderTest class >> name: aString opener: anOpener reader: aReader
  ^ self basicNew setName: aString opener: anOpener reader: aReader.
ScopeUnderTest >> setName: aString opener: anOpener reader: aReader
  name := aString.
  opener := anOpener.
  reader := aReader.
ScopeUnderTest >> name
  ^ name.
ScopeUnderTest >> during: aBlock
  ^ opener value: aBlock.
ScopeUnderTest >> value
  ^ reader value.

"The deliberately process-wide variant (this test only): one Atom every thread reads."
Object subclass: #LeakyScope instanceVariableNames: 'flag'.
LeakyScope class >> new
  ^ self basicNew setFlag.
LeakyScope >> setFlag
  flag := Atom on: false.
LeakyScope >> during: aBlock
  | answer |
  flag swap: [:old | true].
  [answer := aBlock value] ensure: [flag swap: [:old | false]].
  ^ answer.
LeakyScope >> value
  ^ flag value.

"The reader, made an actor: what a scope answers in its turn, and a read through a transaction."
Object subclass: #ScopeReader.
ScopeReader >> read: aScope
  ^ aScope value.
ScopeReader >> extractingAndReadThrough: aTransaction
  | seen outcome |
  seen := PBPurity isExtracting.
  outcome := [aTransaction getRootObject: 'other'. 'read'] on: PBUserError do: [:e | e return: 'refused'].
  ^ { seen. outcome }.
ScopeReader >> held
  ^ PBRootHeld isHeld.

"The storage of case (6): records, at every save made while PBRootHeld isHeld (the round's build), what the
 reader actor sees, asked and waited for there; saves made before the root lock (the written atoms, step 0) are
 not probed."
PBFileStorage subclass: #HeldProbeStorage instanceVariableNames: 'probe seen'.
HeldProbeStorage >> probeWith: aReader
  probe := aReader.
  seen := Atom on: #().
HeldProbeStorage >> seen
  ^ seen value.
HeldProbeStorage >> save: anAtom
  | remote |
  (probe notNil and: [PBRootHeld isHeld]) ifTrue: [
    remote := probe held wait.
    seen swap: [:old | old copyWith: remote]].
  ^ super save: anAtom.

"The battery (1)-(4) over aScope: { inside. after. actor. callback. timer. waited }."
| battery c reader scopes leaky results base space db tx items box seenByActor ownRead storage db2 tx2 trace |
reader := ScopeReader new asActor.
"Every answer is settled before the block ends: the reader runs its messages in order, so the first has run
 when the second is answered; the callbacks are waited for inside the block."
battery := [:aScope | | inside actorAnswer callback settled seenByCallback timer timerDone waited after |
  callback := Future new.
  timerDone := Future new.
  inside := aScope during: [
    actorAnswer := reader read: aScope.
    settled := Future new.
    settled thenDo: [:v | callback resolve: aScope value].
    settled resolve: 1.
    seenByCallback := callback wait.
    (Future after: 1) thenDo: [:v | timerDone resolve: aScope value].
    timer := timerDone wait.
    waited := (reader read: aScope) wait.
    aScope value].
  after := aScope value.
  { inside. after. actorAnswer wait. seenByCallback. timer. waited }].

c := Check new.
scopes := {
  ScopeUnderTest name: 'PBPurity extracting:' opener: [:b | PBPurity extracting: b] reader: [PBPurity isExtracting].
  ScopeUnderTest name: 'PBRootHeld during:' opener: [:b | PBRootHeld during: b] reader: [PBRootHeld isHeld] }.
scopes do: [:s | | r |
  r := battery value: s.
  c that: s name , ' (1): true inside its block' is: (r at: 1) equals: true.
  c that: s name , ' (1): false after its block' is: (r at: 2) equals: false.
  c that: s name , ' (2): an actor message sent from inside runs without it' is: (r at: 3) equals: false.
  c that: s name , ' (3): a thenDo: callback settled inside runs without it' is: (r at: 4) equals: false.
  c that: s name , ' (3): a timer callback that fires inside runs without it' is: (r at: 5) equals: false.
  c that: s name , ' (4): a waited actor message runs without it while it is live' is: (r at: 6) equals: false].

"Sensitivity: the process-wide variant is seen leaking by the same battery."
Smalltalk at: #Leak put: LeakyScope new.
leaky := battery value: (ScopeUnderTest name: 'LeakyScope' opener: [:b | (Smalltalk at: #Leak) during: b]
  reader: [(Smalltalk at: #Leak) value]).
c that: 'control: the process-wide variant is true inside and false after' is: { leaky at: 1. leaky at: 2 }
  equals: #(true false).
c that: 'control: the process-wide variant is seen by the actor message (2)' is: (leaky at: 3) equals: true.
c that: 'control: the process-wide variant is seen by the thenDo: callback (3)' is: (leaky at: 4) equals: true.
c that: 'control: the process-wide variant is seen by the timer callback (3)' is: (leaky at: 5) equals: true.
c that: 'control: the process-wide variant is seen by the waited actor message (4)' is: (leaky at: 6) equals: true.

"(5) An extractor asks the reader actor to read through the transaction it was given."
base := FileSystem temp / ('pbst-scoped-isolation-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
space := PBObjectSpace storage: (PBFileStorage path: (base / 'extract') pathString).
db := space newDatabase: 'db'.
box := Atom on: nil.
seenByActor := Atom on: #().
ownRead := Atom on: #().
PBKeySpec registerExtractor: 'tests.scoped.asks_actor' block: [:e |
  seenByActor swap: [:old | old copyWith: (reader extractingAndReadThrough: box value) wait].
  ownRead swap: [:old | old copyWith: ([box value getRootObject: 'other'. 'read']
    on: PBUserError do: [:err | err return: 'refused'])].
  e] version: nil.
tx := db newTransaction.
tx setRootObject: 'other' value: 7.
box swap: [:old | tx].
items := tx newList addIndex: (PBEqualityIndex name: 'by' keySpec: (PBKeySpec extractor: 'tests.scoped.asks_actor')).
items := items appendLast: 41.
items := items appendLast: 42.
c that: '(5) the extractor ran for the mutations' isTrue: seenByActor value size >= 2.
c that: '(5) control: the extractor''s own read through the transaction is refused'
  isTrue: (ownRead value notEmpty and: [ownRead value allSatisfy: [:o | o = 'refused']]).
c that: '(5) the actor asked from inside the extractor does not see isExtracting'
  isTrue: (seenByActor value allSatisfy: [:pair | pair first = false]).
c that: '(5) the actor''s read through the same transaction is not refused'
  isTrue: (seenByActor value allSatisfy: [:pair | pair last = 'read']).
space close.

"(6) The reader actor, asked while the commit round holds the space root."
storage := HeldProbeStorage path: (base / 'held') pathString.
space := PBObjectSpace storage: storage.
db2 := space newDatabase: 'db'.
storage probeWith: reader.
tx2 := db2 newTransaction.
tx2 setRootObject: 'r' value: 'v'.
tx2 commit.
trace := storage seen.
c that: '(6) control: the round saved with the space root held, under the probe' isTrue: trace notEmpty.
c that: '(6) a concurrent reader actor does not see isHeld while the round holds the root'
  isTrue: (trace allSatisfy: [:seenThere | seenThere = false]).
c that: '(6) the commit landed' is: (db2 newTransaction getRootObject: 'r') equals: 'v'.
c that: '(6) nothing is held after the round' is: PBRootHeld isHeld equals: false.
space close.

results := c report.
results displayNl.
(results beginsWith: 'ok') ifFalse: [Smalltalk exit: 1].
results
] ensure: [base deleteAll].
