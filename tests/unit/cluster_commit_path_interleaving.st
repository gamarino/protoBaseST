"EXPECT: ok 5"
"The interleaving that crashed check (9) of cluster_commit_path.st (phase 4, Task 1, loop-2 run 516:
 'doesNotUnderstand: isValidAt: (receiver: nil)'), made deterministic by its seams (phase 4 final review,
 Task 1 M5): n2's send is paused (SeamRound pauseSend), and its round is closed on its runner (a Future
 waited) before the test reads the permission. The permission the paused send would go out under is the one
 the seam recorded when it paused the send (seam paused), never read from the round's state, which the
 closed round has cleared; the closed round ends the commit in PBClosedError, and nothing is committed. Last,
 the #hung branch of (5) runs on a seam answer (settleRun: of a Future no one resolves)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_cluster_commit'.

| c base kit db seam before w1 out r st |
c := Check new.
base := FileSystem temp / ('pbst-cluster-commit-interleaving-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
base ensureCreateDirectory.
SeamRound setUp.
kit := CommitKit ids: #('n0' 'n1' 'n2') dir: base / 'three'
  options: (Dictionary new at: #leaseDuration put: 3000; at: #driftMargin put: 2000; at: #requestTimeout put: 300;
    at: #acquireTimeout put: 8000; yourself).
kit openAll.
kit ids do: [:id | (kit storage: id) trace: (SeamRound seamOf: id) trace].
db := kit space: 'n0'.
db := db newDatabase: 'db'.
db run: [:t | t setRootObject: 'counter' value: 0. t setRootObject: 'tokens' value: PBDictionary new].
seam := SeamRound resetSeamOf: 'n2'.
(kit storage: 'n2') trace: seam trace.
seam pauseSend swap: [:x | Future new].
before := seam pauseSend value.
w1 := Worker new asActor.
out := w1 once: (kit db: 'db' on: 'n2') block: (CommitKit incr: 'paused' tag: 'paused') retries: 0.
c that: 'the send paused' is: (kit waitUntil: [(seam calls: #('send paused')) notEmpty]) equals: true.
"The round ends (closed on its runner, a Future waited) before the test reads the permission."
(((kit space: 'n2') instVarNamed: 'runner') closeRound) wait.
st := [seam paused waitWithin: 60000] on: Error do: [:e | e return: nil].
c that: 'the paused send''s permission is the one the seam recorded, though the round that held it closed'
  is: (st isKindOf: PBPermission) equals: true.
c that: 'the recorded permission lapsed'
  is: (kit waitUntil: [(st isKindOf: PBPermission) and: [(st isValidAt: (kit node: 'n2') _now) not]]) equals: true.
before resolve: true.
r := kit settle: out.
c that: 'the commit of the closed round ends in PBClosedError, never resumes its send, and commits nothing'
  is: { r first. r at: 2. seam calls: #('send resumed' 'answered none' 'answered committed').
    db run: [:t | (t getRootObject: 'tokens') has: 'paused'] }
  equals: { #error. #PBClosedError. #(). false }.
"The #hung branch of cluster_commit_path.st (5), by a seam answer: a Future no worker resolves, settled
 within a 50 ms limit, is one other error naming #hung, never a crash of the check over the runs."
kit limit: 50.
r := kit settleRun: Future new.
kit limit: 60000.
c that: 'a run that never answers is one other error naming #hung (settleRun:)'
  is: { r first. r at: 2. (r at: 3) size. ((r at: 3) first includesSubstring: 'hung') } equals: { #(). #(). 1. true }.
kit shutdown.
c report
] ensure: [base deleteAll].
