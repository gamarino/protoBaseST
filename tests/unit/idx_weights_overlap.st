"EXPECT: ok 3"
"Index weights stay exact when commits are forced to overlap and reapply (phase 4, Task 24 fix round 1):
 proto_db's tests/concurrency/test_index_weights_concurrency.py::
 test_weights_are_exact_after_concurrent_merges_and_retries at v2.0.0rc6 (lines 35-109), with rc6's
 tests/support/forced_overlap.py rule made a sequence of steps, as tests/unit/_serial_runs.st does for the
 serializability checker.

 Six workers (seeds 0 to 5), each with 20 changes drawn from its seeded Random (rc6: 6 threads, 60 changes;
 protoBaseST's index writes are slower, docs/deviations.md M1), on a PBDictionary 'd' and a PBList 'l', each
 indexed on 'k' (a PBRangeIndex). A change is rc6's: an odd seed sets two keys of 'd' and reads nothing else
 (a linked root: its intentions are reapplied on the newest root at commit, R34); an even seed reads 'd' and
 inserts, updates the indexed field of, or removes an entry, and every fourth change appends to 'l' (and may
 remove a position, which makes the list version whole: a conflict retried).

 The overlap is forced, never left to the scheduler (rc6's reason: a run can end with no reapplication at
 all). In each step every worker with a change left opens a transaction on the current version and makes its
 change; only then do all of them commit at once, each from its own actor. Every transaction of a step but the
 first to publish therefore meets a root published after its snapshot: its linked writes are reapplied, or it
 conflicts and its change is retried in the next step (rc6 Database.run's retry). The commits' reapplications
 are counted with the space's commit trace (PBObjectSpace >> _traceCommits:, the #reapplied events
 PBTransaction >> _published:root:current:log:fresh: records).

 Checks: (1) every change committed, and the reapplication path ran (rc6: replayed[0] > 0), with the
 overlap's counts; (2) on snapshots taken during the run and at the end, every index's weights are exact (rc6
 assert_exact_weights: each group's total equals its members' recount and its members tree's weight, the
 groups tree's weight plus the side group equals the index's total), the index validates against the
 elements, and the plans of rc6's _check (both ordered scans, '>= 5' and '== 3') answer exactRows as their row
 count and windowFrom:to: as the slice of execute; (3) both roots are not empty, and every key an odd writer
 set last is in the final dictionary with the value it wrote (a reapplication that lost intentions loses
 them). Spaces go to out/idx_weights_overlap (git ignores out/), a new directory per run."
Import from: 'random'.
Import from: 'protobase'.
Import from: '_check'.
Import from: '_queries'.

"Commits one transaction of a step from its own actor (rc6 CommitOverlap releases the waiting members
 together): #committed, { #conflict. unit } or { #error. text }."
Object subclass: #OverlapCommitter.

OverlapCommitter >> commit: aTransaction
  ^ [aTransaction commit. #committed]
    on: PBConflictError do: [:e | e return: { #conflict. e unit }]
    on: Error do: [:e | e return: { #error. e class name , ': ' , e messageText }].

"rc6's worker, its draws made once per change (a retried change repeats them): seed, i, key, roll and three
 values of 'k' drawn in rc6's order."
Object subclass: #WeightsChange instanceVariableNames: 'seed i key roll k1 k2 pos'.

WeightsChange class >> seed: aSeed i: anI random: aRandom
  ^ self basicNew setSeed: aSeed i: anI random: aRandom.

WeightsChange >> setSeed: aSeed i: anI random: aRandom
  seed := aSeed.
  i := anI.
  key := aRandom nextInt: 40.
  roll := aRandom next.
  k1 := aRandom nextInt: 10.
  k2 := aRandom nextInt: 10.
  pos := aRandom next.

WeightsChange >> seed
  ^ seed.

WeightsChange >> i
  ^ i.

WeightsChange >> key
  ^ key.

WeightsChange >> k2
  ^ k2.

"The change made in aTransaction (rc6 change(tx))."
WeightsChange >> applyIn: tr
  | d lst |
  seed odd ifTrue: [
    ^ tr setRootObject: 'd' value: (((tr getRootObject: 'd')
      setAt: key value: (PBObject withAll: { 'k' -> k1. 'w' -> seed. 'i' -> i }))
      setAt: 2000 + (100 * seed) + i value: (PBObject withAll: { 'k' -> k2 }))].
  d := tr getRootObject: 'd'.
  roll < 0.5
    ifTrue: [d := d setAt: key value: (PBObject withAll: { 'k' -> k1. 'w' -> seed. 'i' -> i })]
    ifFalse: [
      (roll < 0.7 and: [d has: key])
        ifTrue: [d := d removeAt: key]
        ifFalse: [d := d setAt: 1000 * seed + i
          value: (PBObject withAll: { 'k' -> (roll > 0.95 ifTrue: [nil] ifFalse: [k1]) })]].
  tr setRootObject: 'd' value: d.
  i \\ 4 = 0 ifTrue: [
    lst := (tr getRootObject: 'l') appendLast: (PBObject withAll: { 'k' -> k2. 'w' -> seed }).
    (lst count > 5 and: [roll < 0.3]) ifTrue: [lst := lst removeAt: (pos * lst count) floor].
    tr setRootObject: 'l' value: lst].

| c dir space db workers perWorker changes next steps attempts conflicts reapplied snaps exact windows final
  lastOdd d problems errors |
c := Check new.
dir := 'out/idx_weights_overlap' asFileReference / ('run-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
dir ensureCreateDirectory.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString) lockTimeout: 600000.
db := space newDatabase: 'db'.
db run: [:tr |
  tr setRootObject: 'd' value: (tr newDictionary addIndex: (PBRangeIndex name: 'k' path: 'k')).
  tr setRootObject: 'l' value: (tr newList addIndex: (PBRangeIndex name: 'k' path: 'k'))].

workers := 6.
perWorker := 20.
changes := (0 to: workers - 1) collect: [:s | | rnd |
  rnd := QData random: s.
  (0 to: perWorker - 1) collect: [:i | WeightsChange seed: s i: i random: rnd]].
next := Array new: workers withAll: 1.
steps := 0.
attempts := 0.
conflicts := 0.
reapplied := 0.
errors := OrderedCollection new.
snaps := OrderedCollection new.
"The own keys of the odd writers (2000 + 100 * seed + i, each written once), with the change that wrote it."
lastOdd := Dictionary new.
space _traceCommits: true.
[steps < 2000 and: [(1 to: workers) anySatisfy: [:w | (next at: w) <= perWorker]]] whileTrue: [| batch answers |
  steps := steps + 1.
  batch := OrderedCollection new.
  (1 to: workers) do: [:w | (next at: w) <= perWorker ifTrue: [| change tx |
    change := (changes at: w) at: (next at: w).
    attempts := attempts + 1.
    tx := db newTransaction.
    [change applyIn: tx. batch addLast: { w. change. tx }]
      on: PBConflictError do: [:e | conflicts := conflicts + 1. tx abort. e return: nil]]].
  answers := (batch collect: [:b | OverlapCommitter new asActor commit: (b at: 3)]) asArray
    collect: [:f | [f waitWithin: 600000] on: TimeoutError do: [:e | e return: { #error. 'no answer within 600 s' }]].
  batch asArray with: answers do: [:b :a |
    a == #committed
      ifTrue: [| change |
        change := b at: 2.
        change seed odd ifTrue: [lastOdd at: 2000 + (100 * change seed) + change i put: change].
        next at: (b at: 1) put: (next at: (b at: 1)) + 1]
      ifFalse: [
        a first == #error ifTrue: [errors addLast: a last].
        conflicts := conflicts + 1]].
  "rc6 takes snapshots during the run: here after every fifth step."
  steps \\ 5 = 0 ifTrue: [| tr |
    tr := db newTransaction.
    snaps addLast: { tr getRootObject: 'd'. tr getRootObject: 'l' }.
    tr abort]].
reapplied := (space _commitTrace ifNil: [#()]) count: [:ev | ev first == #reapplied].
space _traceCommits: false.
('NOTE: ' , steps printString , ' steps, ' , attempts printString , ' attempts for '
  , (workers * perWorker) printString , ' changes, ' , conflicts printString , ' conflicts retried, '
  , reapplied printString , ' reapplications') displayNl.

c that: 'every change of the six workers committed under forced overlap, and the reapplication path ran (rc6 replayed > 0)'
  is: { errors asArray. (next allSatisfy: [:n | n = (perWorker + 1)]). attempts >= (workers * perWorker). reapplied > 0 }
  equals: { #(). true. true. true }.

final := db newTransaction.
snaps addLast: { final getRootObject: 'd'. final getRootObject: 'l' }.
"nil when anIndex's weights are exact (rc6 tests/support/index_weights.py assert_exact_weights) and it
 validates against aCollection's elements; otherwise what differs."
exact := [:aCollection | | index recount problem side sideN |
  index := aCollection getIndex: 'k'.
  problem := nil.
  recount := 0.
  PBAvl keysAndValuesDo: [:key :group | | n |
    n := 0.
    PBKeyGroups group: group do: [:e :k | n := n + k].
    (n = (group at: 2) and: [n = (PBAvl keyWeight: (group at: 1))]) ifFalse: [problem := 'group ' , key printString].
    recount := recount + n] over: index groups.
  (PBAvl keyWeight: index groups) = recount ifFalse: [problem := 'groups weight'].
  side := index side.
  sideN := 0.
  PBKeyGroups group: side do: [:e :k | sideN := sideN + k].
  (sideN = (side at: 2) and: [sideN = (PBAvl keyWeight: (side at: 1))]) ifFalse: [problem := 'side group'].
  recount + sideN = index count ifFalse: [problem := 'total'].
  [index validate: aCollection elements] on: PBDBError do: [:e | problem := e class name , ': ' , e messageText].
  problem].
"nil when every plan of rc6's _check answers exactRows and the windows of 7 rows as execute does."
windows := [:aCollection | | index problem |
  index := aCollection getIndex: 'k'.
  problem := nil.
  { index orderedPlan: (PBKeySpec path: 'k') descending: false. index orderedPlan: (PBKeySpec path: 'k') descending: true.
    index plan: (PBTerm path: 'k' op: '>=' value: 5). index plan: (PBTerm path: 'k' op: '==' value: 3) } do: [:plan | | rows |
    rows := plan execute.
    plan exactRows = rows size ifFalse: [problem := 'exactRows of ' , (plan explain at: 'plan')].
    { 0. rows size // 3. rows size - 1 } do: [:start | | a |
      a := start max: 0.
      (plan windowFrom: a to: a + 7) = (rows copyFrom: (a + 1 min: rows size + 1) to: (a + 7 min: rows size)) ifFalse: [
        problem := 'window ' , a printString , ' of ' , (plan explain at: 'plan')]]].
  problem].
c that: 'index weights are exact, the indexes validate and rank windows equal execution on every snapshot of the overlapped run'
  is: { snaps size > 2. (snaps collect: [:pair | { exact value: (pair at: 1). exact value: (pair at: 2).
      windows value: (pair at: 1). windows value: (pair at: 2) }]) asSet asArray }
  equals: { true. { #(nil nil nil nil) } }.

"Each own key of an odd writer (nobody else writes it) holds the value its change wrote."
d := final getRootObject: 'd'.
problems := OrderedCollection new.
lastOdd keysAndValuesDo: [:k :change |
  ((d has: k) and: [((d getAt: k) at: 'k') = change k2]) ifFalse: [problems addLast: k]].
c that: 'both roots hold elements, and every own key of the odd writers (written only through reapplied intentions when overlapped) is in the final dictionary'
  is: { d count > 0. (final getRootObject: 'l') count > 0. problems asArray.
    lastOdd size = (3 * perWorker) }
  equals: { true. true. #(). true }.
final abort.
space close.
c report displayNl.
