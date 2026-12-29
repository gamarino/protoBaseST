"EXPECT: ok 3"
"A round lost on the held node clock of CommitKit heldClockOptions is retried (phase 5, Task 23). The node's timers
 fire in real time (Future after:) and most of what they wake is judged on the node's clock, but an acquisition
 attempt is closed by its timer: one whose grants are recorded later than requestTimeout of real time (machine load)
 is a lost round, which is the protocol's rule. Its back-off (proto_db _back_off) is judged on the node's clock, and
 a held clock never reaches its end: with the default back-off the node never retried, and every commit through it
 waited for ever (cluster_held_clock.st and cluster_kept_permit.st hung in the Task 23 suite under load). The held
 options set the back-off to (0, 0), so a lost round's next round starts at once; nothing else changes.
 Three nodes on the held options; every grant and reject sent to n0 is held by the test until it releases them
 (HoldTransport), so the round is lost by the order of events the test sets, never by the machine's load:
 (1) newDatabase: is asked while n0's grants are held: its attempt is lost once its timer fires (counted
 lost_attempts), and nothing is acquired; (2) the grants released, n0 retries and acquires: newDatabase: answers;
 (3) and the next commit through n0 commits."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_cluster_commit'.

"A transport that holds the grants and rejects addressed to its node while the hold Atom answers an Array (the
 messages held so far), and delivers them, in order, once release is sent."
Object subclass: #HoldTransport instanceVariableNames: 'inner hold handler'.
HoldTransport class >> on: aTransport hold: anAtom
  ^ self new setInner: aTransport hold: anAtom.
HoldTransport >> setInner: aTransport hold: anAtom
  inner := aTransport.
  hold := anAtom.
  handler := Atom on: nil.
HoldTransport >> start: aNodeId peers: aMembership key: aKeyOrNil handler: aBlock
  | h |
  handler swap: [:x | aBlock].
  h := hold.
  ^ inner start: aNodeId peers: aMembership key: aKeyOrNil handler: [:m | | held |
    held := false.
    (#('grant' 'reject') includes: m type) ifTrue: [
      h swap: [:old | old isNil ifTrue: [nil] ifFalse: [held := true. old copyWith: m]]].
    held ifFalse: [aBlock value: m]].
HoldTransport >> send: aMessage to: aNodeId
  ^ inner send: aMessage to: aNodeId.
HoldTransport >> stop
  ^ inner stop.
HoldTransport >> stats
  ^ inner stats.
HoldTransport >> release
  | msgs |
  msgs := nil.
  hold swap: [:old | msgs := old. nil].
  (msgs ifNil: [#()]) do: [:m | handler value value: m].

"A kit whose node n0 sends and receives through a HoldTransport over the kit's one hold Atom."
CommitKit subclass: #HoldKit instanceVariableNames: 'hold transport'.
HoldKit >> hold
  hold isNil ifTrue: [hold := Atom on: nil].
  ^ hold.
HoldKit >> endpointFor: anId
  anId = 'n0' ifFalse: [^ super endpointFor: anId].
  transport := HoldTransport on: (super endpointFor: anId) hold: self hold.
  ^ transport.
HoldKit >> holdTransport
  ^ transport.

"An actor that creates a database, so that the test waits on its Future, within the kit's bound."
Object subclass: #Creator.
Creator >> create: aSpace named: aName
  ^ [{ #ok. (aSpace newDatabase: aName) name }] on: Error do: [:e | e return: { #error. e class name. e messageText }].

| c scratch tree kit f stat waited r db |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/held-clock-lost.XXXXXX' }) output trimSeparators.
stat := [:anId :aName | ((kit node: anId) stats at: aName ifAbsent: [0]) ifNil: [0]].

kit := HoldKit ids: #('n0' 'n1' 'n2') dir: (tree , '/lost') asFileReference options: CommitKit heldClockOptions.
kit limit: 20000.
[waited := kit openAll.
 kit hold swap: [:x | #()].
 f := Creator new asActor create: (kit space: 'n0') named: 'db'.
 waited := waited and: [kit waitUntil: [(stat value: 'n0' value: 'lost_attempts') >= 1]].
 c that: 'the grants held past requestTimeout: n0''s attempt is lost, nothing acquired'
   is: { waited. (stat value: 'n0' value: 'lost_attempts') >= 1. stat value: 'n0' value: 'acquired' }
   equals: #(true true 0).
 kit holdTransport release.
 r := kit settle: f.
 c that: 'the grants released: n0 retries on the held clock and acquires, and newDatabase: answers'
   is: { r. (stat value: 'n0' value: 'acquired') >= 1 }
   equals: { #(#ok 'db'). true }.
 db := (kit space: 'n0') openDatabase: 'db'.
 r := kit settle: (Worker new asActor once: db block: [:t | t setRootObject: 'counter' value: 1] retries: 0).
 c that: 'and the next commit through n0 commits'
   is: { r first. db newTransaction getRootObject: 'counter' }
   equals: #(#ok 1)]
  ensure: [kit shutdown].
c report displayNl.
