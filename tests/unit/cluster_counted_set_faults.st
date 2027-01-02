"EXPECT: ok 14"
"Blind CountedSet adds from three nodes under seeded faults (phase 4, Task 19; proto_db v2.0.0rc6
 tests/concurrency/test_cluster_safety.py test_random_fault_schedules_keep_the_lease_and_the_data_safe, its
 invariants 1 and 2 over the in-process tier).

 Three coordinators over one seeded PBInProcessNetwork (FaultKit, over CommitKit of _cluster_commit.st) share one
 space directory. Each pinned seed draws a schedule: a drop rate and a duplicate rate (PBInProcessNetwork
 drop:duplicate:), and the node a partition cuts off. Two actors per node add their own tokens to the CountedSet
 'ids' of database 'db' (rc6 add_blind_token: the first add creates it) in three phases: (a) under the drops and
 duplicates, (b) with one node partitioned away as well, (c) healed, the drops and duplicates still on. The
 phases are ordered by the actors' futures (each phase starts once every actor of the one before answered),
 never by time. Then the faults stop, every node commits one more add (progress on the newest lineage), and:

  1. the lease: at most one node believed it held a valid lease at any instant. Every node's rules are a
     LeaseCore, which notes, for each dispatch that changed the node's ownership, the term it won (with the
     dispatch's time and the lease's validUntil), a renewal that moved validUntil, and the dispatch that
     abandoned or dropped the term. A belief is [won, min(validUntil, dropped)]; the beliefs of distinct
     (node, term) pairs never overlap (rc6 invariant 1). Every node reads the same process clock (no config
     clock), so the instants compare.
  2. the data: on every node's committed root, every acknowledged add is present exactly once, an add whose
     commit failed with a definite error is absent, an add whose outcome is unknown (PBOutcomeUnknownError) is
     present at most once and alike on every node, no other element appears, and the total count is the sum
     of the counts (rc6 invariant 2, assert_outcomes_resolved).
  3. durability: every node is stopped and started again (new incarnations over the same acceptor logs and
     space directory), and each one reads, in a transaction, the same set: every acknowledged add survives.

 The checkers are shown to catch what they look for: a planted worker adds one of its tokens twice in one
 transaction (an add applied twice), a token is reported acknowledged that no commit carried (an add lost),
 and two overlapping beliefs are handed to the lease checker.

 The counts of every schedule (acknowledged, unknown and failed adds, the beliefs noted) are printed on
 stderr; the faults are drawn from the seeded generator, but which frame takes which draw depends on the
 threads, so the counts may differ between runs while the invariants may not."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_cluster_commit'.

"=== the seams of this file ==="

"The product rules, noting the lease beliefs of each node in Log: { #won. node. term. t. validUntil },
 { #valid. node. term. validUntil } and { #dropped. node. term. t }."
PBCoordinatorCore subclass: #LeaseCore instanceVariableNames: '' classVariableNames: 'Log'.
LeaseCore class >> reset
  Log := Atom on: #().
LeaseCore class >> log ^ Log value.
LeaseCore class >> note: anArray
  Log swap: [:old | old copyWith: anArray].
LeaseCore >> dispatch: anEvent in: aNodeState now: t
  | step o n id |
  step := super dispatch: anEvent in: aNodeState now: t.
  o := aNodeState ownership.
  n := step state ownership.
  (o notNil and: [o isAbandoned]) ifTrue: [o := nil].
  (n notNil and: [n isAbandoned]) ifTrue: [n := nil].
  id := aNodeState config nodeId.
  (o notNil and: [n isNil or: [n term ~= o term]]) ifTrue: [LeaseCore note: { #dropped. id. o term. t }].
  (n notNil and: [o isNil or: [o term ~= n term]]) ifTrue: [LeaseCore note: { #won. id. n term. t. n lease validUntil }].
  (n notNil and: [o notNil and: [o term = n term and: [o lease validUntil ~= n lease validUntil]]]) ifTrue: [
    LeaseCore note: { #valid. id. n term. n lease validUntil }].
  ^ step.

"A CommitKit whose network is seeded with Seed (set before the kit is made) and whose rules are LeaseCores."
CommitKit subclass: #FaultKit instanceVariableNames: '' classVariableNames: 'Seed'.
FaultKit class >> seed: anInteger
  Seed := anInteger.
FaultKit >> start
  network := PBInProcessNetwork seed: Seed.
  peers := (1 to: ids size) asArray collect: [:i | PBPeer nodeId: (ids at: i) host: '127.0.0.1' port: 7300 + i].
  nodes := ids collect: [:id | self newNode: id].
  nodes do: [:x | x start].
  spaces := Array new: ids size.
FaultKit >> rules
  ^ LeaseCore new.

"An actor adding each token of anArray to the CountedSet 'ids' in its own transaction (run:retries:); the token
 aPlantOrNil is added twice in its transaction (the plant). It answers { acknowledged. unknown (the commit
 ended with PBOutcomeUnknownError). failed (any other error) }."
Object subclass: #FaultWorker instanceVariableNames: '' classVariableNames: 'Errors'.
FaultWorker class >> reset
  Errors := Atom on: Bag new.
FaultWorker class >> note: aName
  Errors swap: [:b | b copy add: aName; yourself].
FaultWorker class >> errors
  ^ Errors value asSet asArray sort collect: [:k | k , ' ' , (Errors value occurrencesOf: k) printString].
FaultWorker >> adds: aDatabase tokens: anArray retries: r twice: aPlantOrNil
  | acked unknown failed |
  acked := OrderedCollection new.
  unknown := OrderedCollection new.
  failed := OrderedCollection new.
  anArray do: [:token |
    [aDatabase run: [:t | | s |
        s := ((t getRootObject: 'ids') ifNil: [t newCountedSet]) add: token.
        token = aPlantOrNil ifTrue: [s := s add: token].
        t setRootObject: 'ids' value: s] retries: r.
     acked add: token]
      on: Error do: [:e |
        (e isKindOf: PBOutcomeUnknownError) ifTrue: [unknown add: token] ifFalse: [failed add: token.
          FaultWorker note: e class name].
        e return: nil]].
  ^ { acked asArray. unknown asArray. failed asArray }.

"A stand-in for a CountedSet holding each element of anArray once (the checker's own checks)."
Object subclass: #Counts instanceVariableNames: 'd'.
Counts class >> of: anArray
  ^ self new setUp: anArray.
Counts >> setUp: anArray
  d := Dictionary new.
  anArray do: [:x | d at: x put: (d at: x ifAbsent: [0]) + 1].
Counts >> countOf: x ^ d at: x ifAbsent: [0].
Counts >> totalCount ^ d values inject: 0 into: [:a :b | a + b].
Counts >> keysAndValuesDo: aBlock d keysAndValuesDo: aBlock.

| c base ids opts note beliefs overlaps contents problems schedule rows plant row |
c := Check new.
base := FileSystem temp / ('pbst-cluster-counted-set-faults-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
base ensureCreateDirectory.
ids := #('n0' 'n1' 'n2').
opts := Dictionary new at: #leaseDuration put: 600; at: #driftMargin put: 400; at: #requestTimeout put: 100;
  at: #acquireTimeout put: 1500; yourself.
note := [:aString | [Stdio stderr nextPutAll: 'cluster_counted_set_faults ' , aString; lf; flush] on: Error do: [:e | nil]].

"The beliefs of a lease log: { node. term. from. to }, sorted by from."
beliefs := [:log | | d out |
  d := Dictionary new.
  log do: [:e | | k |
    k := (e at: 2) , '/' , (e at: 3) printString.
    e first == #won ifTrue: [d at: k put: { e at: 2. e at: 3. e at: 4. e at: 5. nil }].
    e first == #valid ifTrue: [(d at: k ifAbsent: [nil]) ifNotNil: [:b | b at: 4 put: ((b at: 4) max: (e at: 4))]].
    e first == #dropped ifTrue: [(d at: k ifAbsent: [nil]) ifNotNil: [:b | (b at: 5) isNil ifTrue: [b at: 5 put: (e at: 4)]]]].
  out := d values asArray collect: [:b | { b at: 1. b at: 2. b at: 3. (b at: 5) isNil ifTrue: [b at: 4] ifFalse: [(b at: 4) min: (b at: 5)] }].
  out sort: [:p :q | (p at: 3) <= (q at: 3)]].
"The pairs of beliefs that overlap (rc6: e1 <= s2 for every pair in start order): each one as text."
overlaps := [:bs | | out last |
  out := OrderedCollection new.
  last := nil.
  bs do: [:b |
    (last notNil and: [(last at: 4) > (b at: 3)]) ifTrue: [
      out add: (last at: 1) , '/' , (last at: 2) printString , ' until ' , (last at: 4) printString , ' overlaps '
        , (b at: 1) , '/' , (b at: 2) printString , ' from ' , (b at: 3) printString].
    (last isNil or: [(b at: 4) > (last at: 4)]) ifTrue: [last := b]].
  out asArray].
"The content of a CountedSet as sorted { element. count } pairs (nil for nil)."
contents := [:cs | cs isNil ifTrue: [nil] ifFalse: [| out |
  out := OrderedCollection new.
  cs keysAndValuesDo: [:k :v | out add: { k. v }].
  out asArray sort: [:p :q | p first <= q first]]].
"The problems of a CountedSet against the outcomes { acked. unknown. failed }: each one as text."
problems := [:cs :outcomes | | out known total |
  out := OrderedCollection new.
  cs isNil
    ifTrue: [out add: 'no CountedSet']
    ifFalse: [
      (outcomes at: 1) do: [:tk | | k | k := cs countOf: tk.
        k = 0 ifTrue: [out add: 'acknowledged ' , tk , ' lost'].
        k > 1 ifTrue: [out add: 'acknowledged ' , tk , ' applied ' , k printString , ' times']].
      (outcomes at: 2) do: [:tk | (cs countOf: tk) > 1 ifTrue: [out add: 'unknown ' , tk , ' applied ' , (cs countOf: tk) printString , ' times']].
      (outcomes at: 3) do: [:tk | (cs countOf: tk) > 0 ifTrue: [out add: 'failed ' , tk , ' applied']].
      known := (outcomes at: 1) , (outcomes at: 2) , (outcomes at: 3).
      total := 0.
      cs keysAndValuesDo: [:k :v | total := total + v.
        (known includes: k) ifFalse: [out add: 'stray element ' , k printString]].
      total = cs totalCount ifFalse: [out add: 'totalCount ' , cs totalCount printString , ' is not ' , total printString]].
  out asArray].

"One schedule of seed s, the token aPlantOrNil (or nil) added twice: { the lease overlaps. whether every final
 add was acknowledged. whether every node holds one content. the problems on the committed roots. whether the
 restarted nodes read that content. the problems after the restart. the outcomes }."
schedule := [:s :aPlantOrNil | | kit dbs drop dup cut phase outcomes finals agree sets after bs out pre post failures hung created tries backoff |
  LeaseCore reset.
  FaultWorker reset.
  FaultKit seed: s.
  kit := FaultKit ids: ids dir: base / ('s' , s printString , (aPlantOrNil isNil ifTrue: [''] ifFalse: ['-plant'])) options: opts.
  kit openAll.
  "The setup commit is retried as the workers' commits are (run:retries: 100, backoff 1 to 200 ms): a build slower
   than the lease's send reserve leaves it a definite PBConflictError, nothing replicated (the engine refuses
   conservatively), which a loaded machine meets; the test's progress, not its safety, depended on the timing. The
   backoff's Random is seeded by the schedule's seed, as the rest of the schedule is."
  created := false.
  backoff := Random seed: s.
  tries := 0.
  [created] whileFalse: [
    [(kit space: 'n0') newDatabase: 'db'. created := true]
      on: PBConflictError do: [:e |
        tries := tries + 1.
        tries > 100 ifTrue: [e pass].
        (Future after: (PBDatabase backoffFor: tries - 1 low: 1 high: 200 random: backoff)) wait.
        e return: nil]].
  dbs := ids collect: [:id | kit db: 'db' on: id].
  drop := #(0.05 0.1 0.15) at: s \\ 3 + 1.
  dup := #(0.1 0.2 0.05) at: s // 3 \\ 3 + 1.
  cut := ids at: s // 9 \\ 3 + 1.
  outcomes := { OrderedCollection new. OrderedCollection new. OrderedCollection new }.
  hung := 0.
  "Two actors per node, each adding 3 tokens; answered once every actor answered."
  phase := [:tag | | workers futures |
    workers := (1 to: 6) collect: [:i | FaultWorker new asActor].
    futures := (1 to: 6) collect: [:i | (workers at: i)
      adds: (dbs at: i + 1 // 2)
      tokens: ((1 to: 3) asArray collect: [:j | tag , '-' , (ids at: i + 1 // 2) , '-' , i printString , '-' , j printString])
      retries: 20 twice: aPlantOrNil].
    futures do: [:f | | x | x := kit settle: f.
      (x isArray and: [x size = 3]) ifTrue: [1 to: 3 do: [:j | (outcomes at: j) addAll: (x at: j)]]
        ifFalse: [hung := hung + 1. (outcomes at: 3) add: 'worker answered ' , x printString]]].
  kit network drop: drop duplicate: dup.
  phase value: 'a'.
  kit network partition: { { cut }. ids reject: [:id | id = cut] }.
  phase value: 'b'.
  kit network heal.
  phase value: 'c'.
  kit network drop: 0 duplicate: 0.
  finals := ids collect: [:id | [(kit db: 'db' on: id) run: [:t |
      t setRootObject: 'ids' value: (((t getRootObject: 'ids') ifNil: [t newCountedSet]) add: 'final-' , id)] retries: 100.
    (outcomes at: 1) add: 'final-' , id. true] on: Error do: [:e | (outcomes at: 3) add: 'final-' , id. e return: false]].
  outcomes := outcomes collect: [:x | x asArray].
  agree := kit waitUntil: [| keys | keys := ids collect: [:id | (kit node: id) committedRoot ifNotNil: [:r | r key]].
    keys first notNil and: [keys allSatisfy: [:k | k = keys first]]].
  sets := ids collect: [:id | (kit committedSpaceRoot: id) ifNotNil: [:r | kit root: 'ids' of: 'db' in: r]].
  "Read now: a set loads its nodes from its node's storage, closed once the node stops."
  pre := { sets collect: [:x | contents value: x]. sets inject: #() into: [:all :x | all , (problems value: x value: outcomes)] }.
  "Durability: every node stopped, then every node started again over its log, each one reading in a transaction."
  ids do: [:id | kit down: id].
  ids do: [:id | kit up: id].
  ids do: [:id | kit open: id].
  (kit waitUntil: [kit nodes allSatisfy: [:x | (x stats at: 'rejoining') not]])
    ifFalse: [Error signal: 'a restarted node was still rejoining at the kit''s deadline'].
  after := ids collect: [:id | [(kit db: 'db' on: id) run: [:t | t getRootObject: 'ids'] retries: 100]
    on: Error do: [:e | e return: nil]].
  post := { after collect: [:x | contents value: x]. after inject: #() into: [:all :x | all , (problems value: x value: outcomes)] }.
  bs := beliefs value: LeaseCore log.
  note value: 'seed ' , s printString , ' drop ' , drop printString , ' duplicate ' , dup printString , ' cut ' , cut
    , (aPlantOrNil isNil ifTrue: [''] ifFalse: [' plant ' , aPlantOrNil])
    , ': acknowledged ' , (outcomes at: 1) size printString , ' unknown ' , (outcomes at: 2) size printString
    , ' failed ' , (outcomes at: 3) size printString , ' beliefs ' , bs size printString
    , ' ' , FaultWorker errors printString , ' terms won ' , ((LeaseCore log select: [:e | e first == #won]) collect: [:e | e at: 2]) asArray printString.
  kit shutdown.
  out := { overlaps value: bs.
    finals asArray = #(true true true).
    agree and: [(pre at: 1) asSet size = 1].
    pre at: 2.
    (post at: 1) asArray = (pre at: 1) asArray.
    post at: 2.
    outcomes.
    "8: the workers that did not answer; 9: the classes of the errors that failed an add; 10: the nodes that won
     a term (beliefs recorded); 11: the adds the faults made unknown or failed."
    hung.
    (FaultWorker errors collect: [:x | (x subStrings: ' ') first]).
    (bs collect: [:b | b at: 1]) asSet size.
    (outcomes at: 2) size + (outcomes at: 3) size }.
  out].

"=== the schedules (seeds pinned) ==="
rows := #(3 14 25) collect: [:s | schedule value: s value: nil].
c that: 'rc6 test_random_fault_schedules_keep_the_lease_and_the_data_safe: at most one node believed it held a valid lease at any instant, on every schedule'
  is: (rows collect: [:r | r at: 1]) equals: #(#() #() #()).
c that: 'rc6 test_random_fault_schedules_keep_the_lease_and_the_data_safe: once the faults stop every node commits (progress)'
  is: (rows collect: [:r | r at: 2]) equals: #(true true true).
c that: 'rc6 test_random_fault_schedules_keep_the_lease_and_the_data_safe: every node learnt one committed root, holding one content'
  is: (rows collect: [:r | r at: 3]) equals: #(true true true).
c that: 'rc6 test_random_fault_schedules_keep_the_lease_and_the_data_safe: no add lost or applied twice, failed adds absent, unknown adds at most once, nothing else'
  is: (rows collect: [:r | r at: 4]) equals: #(#() #() #()).
c that: 'rc6 test_random_fault_schedules_keep_the_lease_and_the_data_safe: every acknowledged add is durable (every node restarted reads the same set)'
  is: (rows collect: [:r | { r at: 5. r at: 6 }]) equals: #(#(true #()) #(true #()) #(true #())).
c that: 'every worker answered, and every add that failed failed as rc6 allows (PBConflictError or PBTimeoutError; an unknown outcome is PBOutcomeUnknownError, counted apart), and some add failed with an error class to check (not vacuous: the classes are on the stderr line of each seed)'
  is: { rows collect: [:r | { r at: 8. (r at: 9) reject: [:n | #('PBConflictError' 'PBTimeoutError') includes: n] }].
    rows anySatisfy: [:r | (r at: 9) notEmpty] }
  equals: #(#(#(0 #()) #(0 #()) #(0 #())) true).
c that: 'the schedules exercised the checkers: every schedule recorded beliefs of at least two nodes, and the faults changed an outcome (unknown or failed adds) on at least one'
  is: { rows allSatisfy: [:r | (r at: 10) >= 2]. rows anySatisfy: [:r | (r at: 11) > 0] } equals: #(true true).
c that: 'every schedule acknowledged adds of every phase (the faults did not stop all work)'
  is: (rows collect: [:r | #('a-' 'b-' 'c-') allSatisfy: [:p | ((r at: 7) at: 1) anySatisfy: [:tk | tk beginsWith: p]]])
  equals: #(true true true).

"=== the checkers catch what they look for ==="
plant := 'a-n0-1-1'.
row := schedule value: 3 value: plant.
c that: 'the plant: an add applied twice in one transaction is caught as applied twice, on every node (P4-95)'
  is: ((row at: 4) count: [:p | (p includesSubstring: plant) and: [p includesSubstring: 'applied 2 times']])
  equals: 3.
c that: 'the plant: the other adds are not reported'
  is: ((row at: 4) reject: [:p | p includesSubstring: plant]) equals: #().
c that: 'a CountedSet missing an acknowledged add is caught as lost'
  is: (problems value: nil value: #(#('x') #() #())) , (problems value: (Counts of: #('y')) value: #(#('x' 'y') #() #()))
  equals: #('no CountedSet' 'acknowledged x lost').
c that: 'an element no commit carried is caught as stray'
  is: (problems value: (Counts of: #('z')) value: #(#() #() #()))
  equals: #('stray element ''z''').
c that: 'two overlapping beliefs are caught by the lease checker'
  is: (overlaps value: (beliefs value: { { #won. 'n0'. 1. 10. 50 }. { #won. 'n1'. 2. 40. 90 } }))
  equals: #('n0/1 until 50 overlaps n1/2 from 40').
c that: 'a belief ends at its drop, so a released lease does not overlap the next'
  is: (overlaps value: (beliefs value: { { #won. 'n0'. 1. 10. 50 }. { #dropped. 'n0'. 1. 30 }. { #won. 'n1'. 2. 40. 90 } }))
  equals: #().

c report
] ensure: [base deleteAll].
