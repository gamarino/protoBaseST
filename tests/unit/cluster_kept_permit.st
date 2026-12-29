"EXPECT: ok 3"
"The end of a node's write permission bounds the node's next runner (proto_db v2.0.0rc6
 tests/unit/test_kept_permit_window.py, rulings R148 and R82; phase 5, Task 19 fix round 1). rc6 ends a kept
 permission with coordinator.finish outside the group's lock, so a runner can find it being ended (the _Ending
 marker) and waits for it, bounded by its permit timeout (transactions.py _take_kept, :1852). Here the end of a
 permission is the round's done (cluster/round.st PBReportDone), posted to the coordinator's dispatcher, which
 issues the next permit only once the done freed the node's permission (R148, carry-over (h)); a permit asked
 meanwhile waits at the node's ownership, with the one deadline of its timeout. The doneGate seam
 (_cluster_commit.st) holds a done until the test resolves its gate: rc6's finish that hangs (its test delays
 _end_permission). One node over CommitKit heldClockOptions with a clock the test advances: the timeout comes when
 the test moves the clock past it, never by a duration, whatever the machine's load.
 (1) A done that does not arrive bounds the next runner with the permit timeout
 (test_a_finish_that_hangs_bounds_the_next_runner_with_the_permit_timeout): the next run: (retries: 0) waits at the
 ownership and, once the clock passed its 500 ms (the space's lockTimeout, rc6's permit timeout), ends in
 PBTimeoutError naming that bound; the whole wait is counted against the one bound, and the error names it, never
 0 ms (test_the_permit_gets_what_the_wait_for_an_ending_kept_permission_left,
 test_a_wait_that_leaves_no_budget_names_the_configured_bound); nothing of it is committed, and once the done is
 sent the node commits again.
 (2) The same for a space opened without a lockTimeout: the bound is the coordinator's acquireTimeout, 400 ms
 (test_a_finish_that_hangs_bounds_a_runner_without_lock_timeout_by_acquire_timeout).
 (3) A commit asked while the done is held waits for it and commits once it is sent, with no retry
 (test_a_commit_inside_the_end_of_a_kept_permission_waits_for_it_and_commits): never PBUserError, never a
 conflict."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_cluster_commit'.

| c scratch tree queued scenario now options r texts |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/kept-permit.XXXXXX' }) output trimSeparators.
SeamRound setUp.

"Whether the ownership of aKit's node s0 has a local waiter queued: the next runner waits for the done."
queued := [:aKit | | own |
  own := (aKit node: 's0') nodeState ownership.
  own notNil and: [own queue anySatisfy: [:e | (e at: 4) notNil]]].

"One node s0 over aDirectory (node options someOptions, whose clock is anAtom; aBlock opens its space): a commit
 whose done the seam holds, then a run: (retries: 0) asked while it is held. With expire, the clock moves 600 ms
 once that run: waits, and its answer is taken before the done is sent; otherwise the done is sent while it waits.
 Answers { that run:'s answer. the counter then. a later run:'s answer (expire only). the counter at the end.
 whether the held done was sent. the tokens at the end. whether every wait met its condition (a wait that did not
 skips the later ones, so a broken premise fails the labels within one deadline) }."
scenario := [:aDirectory :anAtom :someOptions :aBlock :expire | | k sp d sm gate wk res mid counterMid next out waited wait |
  k := CommitKit ids: #('s0') dir: aDirectory options: someOptions.
  waited := true.
  wait := [:aCondition | waited := waited and: [k waitUntil: aCondition]].
  sp := aBlock value: k.
  k waitUntil: [((k node: 's0') stats at: 'rejoining') not].
  d := sp newDatabase: 'db'.
  d run: [:t | t setRootObject: 'counter' value: 0. t setRootObject: 'tokens' value: PBDictionary new].
  "The done of that commit (and of newDatabase:'s) is sent after run: answered: the gate below must hold the
   held commit's done, never theirs, so it is set once the owner has retired every permission it issued
   (phase 5, Task 23: under load the gate caught the earlier done, and the held run: waited for ever)."
  wait value: [| own | own := (k node: 's0') nodeState ownership. own isNil or: [own pipeline isEmpty]].
  sm := SeamRound resetSeamOf: 's0'.
  gate := Future new.
  sm doneGate swap: [:x | gate].
  d run: (CommitKit incr: 'held' tag: 's0') retries: 0.
  wait value: [sm trace value includes: 'done held'].
  wk := Worker new asActor.
  res := wk once: d block: (CommitKit incr: 'waiting' tag: 's0') retries: 0.
  wait value: [queued value: k].
  expire ifTrue: [
    anAtom swap: [:t | t + 600000].
    mid := k settle: res.
    counterMid := d newTransaction getRootObject: 'counter'].
  gate resolve: true.
  wait value: [sm trace value includes: 'done sent'].
  expire
    ifTrue: [next := k settle: (wk once: d block: (CommitKit incr: 'next' tag: 's0') retries: 0)]
    ifFalse: [mid := k settle: res. counterMid := nil].
  out := { mid. counterMid. next. d newTransaction getRootObject: 'counter'. sm trace value includes: 'done sent'.
    ((d newTransaction getRootObject: 'tokens') keys asArray collect: [:each | each asString])
      sort: [:a :b | a <= b]. waited }.
  k shutdown.
  out].

"The text of an answer { #error. class name. text }, else nil."
texts := [:anAnswer | (anAnswer first = #error) ifTrue: [anAnswer at: 3] ifFalse: [nil]].

"(1) the space's lockTimeout, 500 ms"
now := Atom on: Time microsecondClockValue.
options := CommitKit heldClockOptions.
options at: #clock put: [now value].
r := scenario value: (tree , '/lock') asFileReference value: now value: options
  value: [:k | k open: 's0' lockTimeout: 500] value: true.
c that: 'a done that does not arrive bounds the next runner with the permit timeout: PBTimeoutError naming the 500 ms lockTimeout, the whole wait counted once, nothing committed; the node commits once the done is sent'
  is: { (r at: 1) first. ((r at: 1) at: 2) asString. ((texts value: (r at: 1)) ifNil: ['']) includesSubstring: 'within 500 ms'.
    ((texts value: (r at: 1)) ifNil: ['']) includesSubstring: 'within 0 ms'. r at: 2. (r at: 3) first. r at: 4. r at: 5. r at: 6. r at: 7 }
  equals: { #error. 'PBTimeoutError'. true. false. 1. #ok. 2. true. #('held' 'next'). true }.

"(2) no lockTimeout: the coordinator's acquireTimeout, 400 ms"
now := Atom on: Time microsecondClockValue.
options := CommitKit heldClockOptions.
options at: #clock put: [now value]; at: #acquireTimeout put: 400.
r := scenario value: (tree , '/acquire') asFileReference value: now value: options
  value: [:k | k open: 's0'] value: true.
c that: 'without a lockTimeout the wait for a done that does not arrive is bounded by acquireTimeout: PBTimeoutError naming its 400 ms'
  is: { (r at: 1) first. ((r at: 1) at: 2) asString. ((texts value: (r at: 1)) ifNil: ['']) includesSubstring: 'within 400 ms'.
    r at: 2. (r at: 3) first. r at: 4. r at: 7 }
  equals: { #error. 'PBTimeoutError'. true. 1. #ok. 2. true }.

"(3) the done sent while the next run: waits"
now := Atom on: Time microsecondClockValue.
options := CommitKit heldClockOptions.
options at: #clock put: [now value].
r := scenario value: (tree , '/inside') asFileReference value: now value: options
  value: [:k | k open: 's0' lockTimeout: 500] value: false.
c that: 'a commit asked while the done is held waits for it and commits once it is sent, with no retry'
  is: { (r at: 1) first. r at: 4. r at: 5. r at: 6. r at: 7 }
  equals: { #ok. 2. true. #('held' 'waiting'). true }.

c report displayNl.
