"_cluster_commit.st: helpers of the cluster commit tests (cluster_commit_path.st,
 cluster_close_inflight.st; a helper: the runner never runs files whose name starts with _).
 Test support, not product: each seam is a subclass overriding one shell method.

  TraceStorage  a PBFileStorage (cluster mode) that notes 'push', 'flush' and 'publish' in its
                trace (an Atom over an Array) when one is set; poison: true makes the next
                segment it creates fail with a FileSystemError, which leaves the storage failed
                (store.st's failure policy). Opened with a small segmentMaxBytes when it is to
                be poisoned, so that a build creates a segment.
  RoundSeam     the seams of one node's round, every field an Atom the test sets: trace (the
                calls of the shell: 'permit', 'done', 'base held', 'send held', 'replicate',
                'answer held', 'paused <outcome>'), permitGate and answerGate (a Future: the
                permit, or the replicate's answer, is handed on only once it resolves),
                holdBase, holdSend, holdAnswer (the base, the send or the answer withheld for
                ever), pauseSend (the send deferred until the Future it holds resolves),
                paused (a Future resolved with the permission of the replicate pauseSend
                deferred, when it defers it: what that send would go out under, recorded at
                the pause, so a test never reads the round's state after the round may end),
                buildDelay (milliseconds a build sleeps first), poison (a TraceStorage poisoned
                after that sleep), hideTier (the HidesTierFailure plant: the shell reports the
                tier never failed), held (the permitHeld conflicts settled), settles (for each
                commit settled true, whether the node's readers already held the root of the
                round's last #committed replicate, noted in committing: the publish runs before
                the settle, Task 24), built (the keys of the roots its builds answered,
                hasBuilt:), doneGate (a Future: the next done of the round, the end of its permission,
                is sent to the coordinator only once it resolves: rc6's finish that hangs, R82).
  SeamRound     a PBClusterRound that applies the RoundSeam of its node (Seams, by node id);
                Rounds keeps the last round made for each node.
  SeamSpace     a PBObjectSpace whose cluster round is a SeamRound.
  Worker        an actor client: once:block:retries: answers { #ok. value } or { #error. class
                name. text }; increments:... runs a counter workload with a token per commit.
  SeamSpace     also notes, in SeamSpace notes, each confirmation it starts ('<id> confirm'),
                each warning it writes ('<id> warn <text>') and each information line
                ('<id> info <text>'), for the cluster read tests; holdConfirmationOf:until:
                holds a node's next confirmation commit (after the coordinator recorded that
                it started) until a Future resolves. quietPersisters: true keeps the persister of
                every space opened afterwards from starting (Task 25).
  CommitKit     a cluster of coordinators over one PBInProcessNetwork and one space directory
                each node opens with its own TraceStorage; waits are conditions with a
                deadline of 60 s (waitUntil:; settle: 120 s; limit: sets another), never a
                duration asserted; open:lockTimeout: opens with an explicit lockTimeout. restart:
                closes a node's space, stops it and starts a new coordinator of that id (a new
                incarnation) over the same acceptor log, then reopens its space. Seams of a
                subclass: endpointFor: (the transport of a node), rules and acceptorClass."
Import from: 'protobase'.

PBFileStorage subclass: #TraceStorage instanceVariableNames: 'trace poison published'.

TraceStorage >> trace: anAtom
  trace := anAtom.

TraceStorage >> poison: aBoolean
  poison := aBoolean.

TraceStorage >> note: aString
  trace isNil ifFalse: [trace swap: [:old | old copyWith: aString]].

TraceStorage >> _pushAtom: anEnvelope saving: anAtomOrNil state: aStateOrNil
  self note: 'push'.
  ^ super _pushAtom: anEnvelope saving: anAtomOrNil state: aStateOrNil.

TraceStorage >> flushSegment
  self note: 'flush'.
  ^ super flushSegment.

TraceStorage >> replaceRoot: aRecord
  self note: 'publish'.
  published isNil ifTrue: [published := Atom on: 0].
  published swap: [:n | n + 1].
  ^ super replaceRoot: aRecord.

"How many replaceRoot: this storage was sent since it opened (a count trace: never resets; every
 replaceRoot: of a cluster node runs on its round runner, one at a time)."
TraceStorage >> publishes
  ^ published isNil ifTrue: [0] ifFalse: [published value].

TraceStorage >> readRoot
  self note: 'read root'.
  ^ super readRoot.

TraceStorage >> _newSegmentWriter: aByteArray version: anInteger
  poison == true ifTrue: [^ FileSystemError signal: 'injected failure: the disk is gone'].
  ^ super _newSegmentWriter: aByteArray version: anInteger.

Object subclass: #RoundSeam instanceVariableNames: 'trace permitGate answerGate holdBase holdSend holdAnswer pauseSend buildDelay poison hideTier held settles committing built paused doneGate'.

RoundSeam class >> new
  ^ self basicNew setUp.

RoundSeam >> setUp
  trace := Atom on: #().
  permitGate := Atom on: nil.
  answerGate := Atom on: nil.
  holdBase := Atom on: false.
  holdSend := Atom on: false.
  holdAnswer := Atom on: false.
  pauseSend := Atom on: nil.
  buildDelay := Atom on: nil.
  poison := Atom on: nil.
  hideTier := Atom on: false.
  held := Atom on: 0.
  settles := Atom on: #().
  committing := Atom on: nil.
  built := Atom on: #().
  paused := Future new.
  doneGate := Atom on: nil.

RoundSeam >> trace ^ trace.
RoundSeam >> permitGate ^ permitGate.
RoundSeam >> answerGate ^ answerGate.
RoundSeam >> holdBase ^ holdBase.
RoundSeam >> holdSend ^ holdSend.
RoundSeam >> holdAnswer ^ holdAnswer.
RoundSeam >> pauseSend ^ pauseSend.
RoundSeam >> buildDelay ^ buildDelay.
RoundSeam >> poison ^ poison.
RoundSeam >> hideTier ^ hideTier.
RoundSeam >> held ^ held.
RoundSeam >> settles ^ settles.
RoundSeam >> committing ^ committing.
RoundSeam >> built ^ built.
RoundSeam >> paused ^ paused.
RoundSeam >> doneGate ^ doneGate.

"Whether aLabeledRoot is one this node's round built (its key among built's)."
RoundSeam >> hasBuilt: aLabeledRoot
  ^ aLabeledRoot notNil and: [built value includes: aLabeledRoot key].

RoundSeam >> note: aString
  trace swap: [:old | old copyWith: aString].

"The calls of trace that are one of someNames, in order."
RoundSeam >> calls: someNames
  ^ trace value select: [:x | someNames includes: x].

"A Future that settles as aFuture does, once aGate has resolved."
RoundSeam >> after: aGate pipe: aFuture
  | out |
  out := Future new.
  aGate thenDo: [:x | aFuture thenDo: [:v | out resolve: v]; catch: [:e | out rejectWith: e]].
  ^ out.

"Whether every 'replicate' of the trace follows a 'flush' made after the replicate before it."
RoundSeam >> flushedBeforeEachReplicate
  | flushed |
  flushed := false.
  trace value do: [:x |
    x = 'flush' ifTrue: [flushed := true].
    x = 'replicate' ifTrue: [flushed ifFalse: [^ false]. flushed := false]].
  ^ true.

"Whether the n-th 'permit' of the trace (n > 1) follows at least n - 1 'done' (R148: a
 permission's done reaches the node before the next permit asks)."
RoundSeam >> doneBeforeEachPermit
  | dones permits |
  dones := 0.
  permits := 0.
  trace value do: [:x |
    x = 'done' ifTrue: [dones := dones + 1].
    x = 'permit' ifTrue: [
      permits := permits + 1.
      dones < (permits - 1) ifTrue: [^ false]]].
  ^ true.

PBClusterRound subclass: #SeamRound instanceVariableNames: '' classVariableNames: 'Seams Rounds'.

SeamRound class >> setUp
  Seams := Atom on: Dictionary new.
  Rounds := Atom on: Dictionary new.

"The RoundSeam of the node anId (made on first use)."
SeamRound class >> seamOf: anId
  | found |
  found := Seams value at: anId ifAbsent: [nil].
  found notNil ifTrue: [^ found].
  found := RoundSeam new.
  Seams swap: [:d | | copy | copy := d copy. copy at: anId put: found. copy].
  ^ Seams value at: anId.

"A fresh RoundSeam for anId, replacing its old one."
SeamRound class >> resetSeamOf: anId
  Seams swap: [:d | | copy | copy := d copy. copy at: anId put: RoundSeam new. copy].
  ^ Seams value at: anId.

SeamRound class >> roundOf: anId
  ^ Rounds value at: anId ifAbsent: [nil].

SeamRound class >> space: aSpace publisher: aPublisher proxy: aCell
  | round |
  round := super space: aSpace publisher: aPublisher proxy: aCell.
  Rounds swap: [:d | | copy | copy := d copy. copy at: aSpace coordinator nodeId put: round. copy].
  ^ round.

SeamRound >> seam
  ^ SeamRound seamOf: self coordinator nodeId.

SeamRound >> _askPermit
  | gate |
  self seam note: 'permit'.
  gate := self seam permitGate value.
  gate isNil ifTrue: [^ super _askPermit].
  self seam permitGate swap: [:x | nil].
  ^ self seam after: gate pipe: super _askPermit.

SeamRound >> _sendDone: aPermission outcome: anOutcome root: aRoot
  | gate sent |
  self seam note: 'done'.
  gate := self seam doneGate value.
  gate isNil ifTrue: [^ super _sendDone: aPermission outcome: anOutcome root: aRoot].
  self seam doneGate swap: [:x | nil].
  self seam note: 'done held'.
  sent := Future new.
  gate thenDo: [:x | (self _heldDone: aPermission outcome: anOutcome root: aRoot)
    thenDo: [:v | sent resolve: v]; catch: [:e | sent rejectWith: e]].
  ^ sent.

"The done doneGate deferred, sent once the gate resolved (on the worker that resolves it, as the coordinator's
 interface is a Future: posting to its dispatcher needs no runner)."
SeamRound >> _heldDone: aPermission outcome: anOutcome root: aRoot
  self seam note: 'done sent'.
  ^ super _sendDone: aPermission outcome: anOutcome root: aRoot.

SeamRound >> _askBase: aPermission
  self seam holdBase value ifTrue: [self seam note: 'base held'. ^ Future new].
  ^ super _askBase: aPermission.

SeamRound >> _build: aBuild
  | ms root |
  ms := self seam buildDelay value.
  ms isNil ifFalse: [(Future after: ms) wait].
  self seam poison value isNil ifFalse: [self seam poison value poison: true].
  root := super _build: aBuild.
  root isNil ifFalse: [self seam built swap: [:old | old copyWith: root key]].
  ^ root.

SeamRound >> _tierFailed
  self seam hideTier value ifTrue: [^ false].
  ^ super _tierFailed.

SeamRound >> _send: aReplicate
  | gate |
  self seam holdSend value ifTrue: [self seam note: 'send held'. ^ self].
  gate := self seam pauseSend value.
  gate isNil ifTrue: [^ super _send: aReplicate].
  self seam pauseSend swap: [:x | nil].
  self seam paused resolve: aReplicate permission.
  self seam note: 'send paused'.
  gate thenDo: [:x | self _later: [self _pausedSend: aReplicate]].

SeamRound >> _pausedSend: aReplicate
  self seam note: 'send resumed'.
  ^ self _sendNow: aReplicate.

SeamRound >> _replicate: aRoot under: aPermission
  | f gate |
  self seam note: 'replicate'.
  f := super _replicate: aRoot under: aPermission.
  f thenDo: [:v | self seam note: 'answered ' , (v isString ifTrue: [v asString] ifFalse: [v class name])];
    catch: [:e | self seam note: 'answered ' , e class name].
  self seam holdAnswer value ifTrue: [self seam note: 'answer held'. ^ Future new].
  gate := self seam answerGate value.
  gate isNil ifTrue: [^ f].
  ^ self seam after: gate pipe: f.

SeamRound >> _step: anEvent
  ((anEvent isKindOf: PBReplicated) and: [anEvent outcome = #committed]) ifTrue: [
    self seam committing swap: [:old | self roundState current]].
  ^ super _step: anEvent.

SeamRound >> applySettle: aSettle
  | current committed |
  ((aSettle outcome isKindOf: PBConflictError) and: [aSettle outcome permitHeld]) ifTrue: [
    self seam held swap: [:n | n + 1]].
  current := self seam committing value.
  (aSettle outcome == true and: [current notNil]) ifTrue: [
    committed := self coordinator committedRoot.
    self seam settles swap: [:old | old copyWith: (committed notNil and: [(PBRootOrder compare: committed with: current) >= 0])]].
  ^ super applySettle: aSettle.

SeamRound setUp.

PBObjectSpace subclass: #SeamSpace instanceVariableNames: '' classVariableNames: 'Notes ConfirmGates Quiet'.

SeamSpace class >> setUp
  Notes := Atom on: #().
  ConfirmGates := Atom on: Dictionary new.
  Quiet := Atom on: false.

"With true, the spaces opened afterwards never start their persister (Task 25): space.root then
 holds only what the test writes, as before the persister existed (the read tests of Task 24 whose
 scenario needs a root that is not persisted)."
SeamSpace class >> quietPersisters: aBoolean
  Quiet swap: [:old | aBoolean].

SeamSpace >> _startPersister
  Quiet value == true ifTrue: [^ self].
  ^ super _startPersister.

"The confirmation commit of anId's next space waits for aFuture first (20 s at most; an expired
 gate is noted '<id> confirm gate expired'). The gate is used once."
SeamSpace class >> holdConfirmationOf: anId until: aFuture
  ConfirmGates swap: [:d | | copy | copy := d copy. copy at: anId put: aFuture. copy].

SeamSpace class >> note: aString
  Notes swap: [:old | old copyWith: aString].

"Every note so far, in order."
SeamSpace class >> notes
  ^ Notes value.

SeamSpace >> _newClusterRound: aPublisher proxy: aCell
  ^ SeamRound space: self publisher: aPublisher proxy: aCell.

SeamSpace >> _confirm
  SeamSpace note: self coordinator nodeId , ' confirm'.
  ^ super _confirm.

SeamSpace >> _commitEntry: anEntry
  | id gate |
  anEntry isConfirmation ifTrue: [
    id := self coordinator nodeId.
    gate := ConfirmGates value at: id ifAbsent: [nil].
    gate isNil ifFalse: [
      ConfirmGates swap: [:d | | copy | copy := d copy. copy removeKey: id ifAbsent: [nil]. copy].
      SeamSpace note: id , ' confirm held'.
      ([gate waitWithin: 20000. true] on: Error do: [:e | e return: false]) ifFalse: [
        SeamSpace note: id , ' confirm gate expired']]].
  ^ super _commitEntry: anEntry.

SeamSpace >> _warn: aString
  SeamSpace note: self coordinator nodeId , ' warn ' , aString.
  ^ super _warn: aString.

SeamSpace >> _inform: aString
  SeamSpace note: self coordinator nodeId , ' info ' , aString.
  ^ super _inform: aString.

SeamSpace setUp.

Object subclass: #Worker.

"{ #ok. the value of aDatabase run: aBlock retries: n } or { #error. class name. text }."
Worker >> once: aDatabase block: aBlock retries: n
  ^ [{ #ok. aDatabase run: aBlock retries: n }] on: Error do: [:e | e return: { #error. e class name. e messageText }].

"n increments of the root 'counter' of aDatabase, each writing its own token (aPrefix-i ->
 aPrefix) into the dictionary 'tokens', with run: retries: r: { acknowledged tokens. unknown
 tokens. other errors }."
Worker >> increments: aDatabase count: n prefix: aPrefix retries: r
  | acked unknown other |
  acked := OrderedCollection new.
  unknown := OrderedCollection new.
  other := OrderedCollection new.
  1 to: n do: [:i | | token |
    token := aPrefix , '-' , i printString.
    [aDatabase run: [:t |
        t setRootObject: 'counter' value: (t getRootObject: 'counter') + 1.
        t setRootObject: 'tokens' value: ((t getRootObject: 'tokens') setAt: token value: aPrefix)] retries: r.
     acked add: token]
      on: Error do: [:e |
        (e isKindOf: PBOutcomeUnknownError)
          ifTrue: [unknown add: token]
          ifFalse: [other add: token , ': ' , e class name , ': ' , (e messageText ifNil: [''])].
        e return: nil]].
  ^ { acked asArray. unknown asArray. other asArray }.

"aSpace closed: true, or the error class name."
Worker >> close: aSpace
  ^ [aSpace close. true] on: Error do: [:e | e return: e class name].

Object subclass: #CommitKit instanceVariableNames: 'ids dir network nodes spaces options storages peers restarts limit'.

"The nodes anArray over the space directory aDirectory, with extra options."
CommitKit class >> ids: anArray dir: aDirectory options: aDictionary
  ^ self basicNew setIds: anArray dir: aDirectory options: aDictionary.

"The options of a kit whose verdicts must not depend on the machine's load (phase 5, Task 12 fix round 1): the
 entity-case suites of the cluster mode (_task11modes.st, _task13modes.st, statement_stamping.st) compare each
 step's outcome with rc6's, and a commit that the real clock lets run short of its permission (R121: less than
 sendReserve left, a truthful retryable PBConflictError) changes that outcome under load. Every node reads the
 #clock seam (PBClusterConfig, coordinator.st _PBNodeCells >> now), here a block answering one instant taken when
 the options are made: the node clock does not advance, so a permission always has its whole belief left and
 R121, still checked at every send, never refuses; no lease, promise or attempt deadline passes, and timers still
 fire in real time (Future after:) and are judged on the held clock. startupGrace is 0, which a cluster's first
 start accepts (L17; every kit here starts fresh): a grace measured on a held clock would never end. The lease
 durations are the suites' (3000/2000/300 ms). The back-off is (0, 0) (phase 5, Task 23): an acquisition attempt is
 closed by its timer, in real time, so one whose grants are recorded later than requestTimeout (machine load) is a
 lost round, and the back-off after it is judged on the node clock, whose end a held clock never reaches; with no
 back-off the next round starts at once. tests/unit/cluster_held_clock.st shows a build longer than the whole lease
 committing on this clock; tests/unit/cluster_held_clock_lost_round.st a lost round retried on it."
CommitKit class >> heldClockOptions
  | held |
  held := Time microsecondClockValue.
  ^ Dictionary new at: #leaseDuration put: 3000; at: #driftMargin put: 2000; at: #requestTimeout put: 300;
    at: #startupGrace put: 0; at: #backoff put: #(0 0); at: #clock put: [held]; yourself.

CommitKit >> setIds: anArray dir: aDirectory options: aDictionary
  ids := anArray.
  dir := aDirectory.
  options := aDictionary.
  storages := Dictionary new.
  restarts := Dictionary new.
  limit := 60000.
  self start.

"New coordinators (a new network), started, nothing attached."
CommitKit >> start
  network := PBInProcessNetwork new.
  peers := (1 to: ids size) asArray collect: [:i | PBPeer nodeId: (ids at: i) host: '127.0.0.1' port: 7300 + i].
  nodes := ids collect: [:id | self newNode: id].
  nodes do: [:n | n start].
  spaces := Array new: ids size.

"A new, unstarted coordinator anId on the kit's network; each one draws its own incarnation."
CommitKit >> newNode: anId
  | o n |
  n := restarts at: anId ifAbsent: [0].
  restarts at: anId put: n + 1.
  o := Dictionary new
    at: #leaseDuration put: 600; at: #driftMargin put: 400; at: #requestTimeout put: 100;
    at: #seed put: (ids indexOf: anId) + 11 + (100 * n); yourself.
  options keysAndValuesDo: [:k :v | o at: k put: v].
  o at: #transport put: (self endpointFor: anId).
  ^ PBClusterCoordinator nodeId: anId peers: peers options: o rules: self rules acceptorClass: self acceptorClass.

"The transport of the node anId (a seam)."
CommitKit >> endpointFor: anId
  ^ network endpoint.

"The rules of every node (a seam): a new PBCoordinatorCore for each coordinator."
CommitKit >> rules
  ^ PBCoordinatorCore new.

"The acceptor class of every node (a seam)."
CommitKit >> acceptorClass
  ^ _PBAcceptor.

CommitKit >> network ^ network.

"anId restarted: its space closed, its node stopped, a new coordinator of that id started over
 the same acceptor log, and its space opened again (answered)."
CommitKit >> restart: anId
  | i |
  i := ids indexOf: anId.
  (spaces at: i) isNil ifFalse: [[(spaces at: i) close] on: Error do: [:e | e return: nil]].
  (nodes at: i) stop waitWithin: 60000.
  nodes at: i put: (self newNode: anId).
  (nodes at: i) start.
  ^ self open: anId.

"anId's space closed and its node stopped (its log kept)."
CommitKit >> down: anId
  | i |
  i := ids indexOf: anId.
  (spaces at: i) isNil ifFalse: [[(spaces at: i) close] on: Error do: [:e | e return: nil]].
  spaces at: i put: nil.
  (nodes at: i) stop waitWithin: 60000.

"A new coordinator of anId started (after down:), nothing attached."
CommitKit >> up: anId
  | i |
  i := ids indexOf: anId.
  nodes at: i put: (self newNode: anId).
  (nodes at: i) start.
  ^ nodes at: i.

CommitKit >> dir ^ dir.

CommitKit >> ids ^ ids.
CommitKit >> nodes ^ nodes.
CommitKit >> spaces ^ spaces.

CommitKit >> node: anId
  ^ nodes at: (ids indexOf: anId).

CommitKit >> space: anId
  ^ spaces at: (ids indexOf: anId).

CommitKit >> storage: anId
  ^ storages at: anId.

"The deadline of waitUntil: (milliseconds, 60000 unless set); settle: waits twice as long."
CommitKit >> limit: milliseconds
  limit := milliseconds.

"Opens the space of anId (a SeamSpace over a new TraceStorage of the directory) and answers it."
CommitKit >> open: anId
  ^ self open: anId segmentMaxBytes: PBFileStorage defaultSegmentMaxBytes.

"As open:, the space opened with storage:coordinator:lockTimeout: milliseconds."
CommitKit >> open: anId lockTimeout: milliseconds
  | st space |
  st := TraceStorage clusterPath: dir pathString segmentMaxBytes: PBFileStorage defaultSegmentMaxBytes.
  storages at: anId put: st.
  space := SeamSpace storage: st coordinator: (self node: anId) lockTimeout: milliseconds.
  spaces at: (ids indexOf: anId) put: space.
  ^ space.

CommitKit >> open: anId segmentMaxBytes: n
  | st space |
  st := TraceStorage clusterPath: dir pathString segmentMaxBytes: n.
  storages at: anId put: st.
  space := SeamSpace storage: st coordinator: (self node: anId).
  spaces at: (ids indexOf: anId) put: space.
  ^ space.

CommitKit >> openAll
  ids do: [:id | self open: id].
  ^ self waitUntil: [nodes allSatisfy: [:n | (n stats at: 'rejoining') not]].

"Whether aBlock answers true within the limit (60 s unless set), polled every 10 ms."
CommitKit >> waitUntil: aBlock
  | deadline |
  deadline := Time millisecondClockValue + limit.
  [aBlock value] whileFalse: [
    Time millisecondClockValue > deadline ifTrue: [^ false].
    (Future after: 10) wait].
  ^ true.

"The value of aFuture within twice the limit (120 s unless set), or { #hung. the error's class name }."
CommitKit >> settle: aFuture
  ^ [aFuture waitWithin: limit * 2] on: Error do: [:e | e return: { #hung. e class name }].

"The answer of a Worker increments: run (aFuture) as { acknowledged. unknown. other errors }: a worker that did not
 answer within settle:'s bound ({ #hung. aClassName }), or answered another shape, is one other error naming that
 answer, so a check over the runs fails with it and never crashes on a missing element (phase 4 Task 1, loop 2)."
CommitKit >> settleRun: aFuture
  | x |
  x := self settle: aFuture.
  (x isArray and: [x size = 3 and: [x first isArray]]) ifTrue: [^ x].
  ^ { #(). #(). { 'a worker of (5) answered ' , x printString } }.

"The database aName of anId's space, once its node knows it (nil after 60 s)."
CommitKit >> db: aName on: anId
  | space |
  space := self space: anId.
  (self waitUntil: [[space listDatabases includes: aName] on: Error do: [:e | e return: false]]) ifFalse: [^ nil].
  ^ space openDatabase: aName.

"Every open space closed, every node stopped (waited)."
CommitKit >> shutdown
  spaces do: [:s | s isNil ifFalse: [[s close] on: Error do: [:e | e return: nil]]].
  nodes do: [:n | [n stop waitWithin: 60000] on: Error do: [:e | e return: nil]].

"The PBSpaceRoot of the committed root anId's node knows, nil when none."
CommitKit >> committedSpaceRoot: anId
  | root |
  root := (self node: anId) committedRoot.
  (root isNil or: [root record isNil]) ifTrue: [^ nil].
  ^ (self space: anId) _spaceRootAt: root record.

"The value of the root aName of the database aDb in aSpaceRoot."
CommitKit >> root: aName of: aDb in: aSpaceRoot
  ^ ((aSpaceRoot databases getAt: aDb) objects) getAt: aName.

"The incrementing block of one token: counter + 1 and tokens at: aToken put: aTag."
CommitKit class >> incr: aToken tag: aTag
  ^ [:t |
    t setRootObject: 'counter' value: (t getRootObject: 'counter') + 1.
    t setRootObject: 'tokens' value: ((t getRootObject: 'tokens') setAt: aToken value: aTag)].
