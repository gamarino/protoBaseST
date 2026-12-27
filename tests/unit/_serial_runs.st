"_serial_runs.st: the runs of the serializability checker (a helper: the runner never runs files whose name
 starts with _). The harness of proto_db's tests/concurrency/test_serializability.py at v2.0.0rc6 (phase 4,
 Task 16), over the model of _serial_model.st: the seeded state and programs, the actors that run them, the
 forced overlap, the deterministic exposure counts, and the report.

  SerialRun seed: aSeed threads: n perThread: m mix: aMix
      a run of n actors, each with m programs drawn from aMix (rc6 THREADS 4, PER_THREAD 400).
  aRun verifyDelta: aBoolean       the space's verifyDelta (rc6 _VERIFY_DELTA), off by default
  aRun stale: aBoolean             rc6 r0 'stale': every pre-pass reads its transaction's snapshot as R0
                                   (rc6 stale_prepass) and every commit overlaps the others' (rc6
                                   overlap_commits), so a concurrent change reaches the delta validation
                                   under the space root whatever the scheduler does
  aRun ordered: aBoolean           with stale: each step's commits run in thread order, one after the other,
                                   from the run's own process (no actor): the whole run is deterministic, as
                                   the plants' runs need (serializability_plants.st)
  aRun plant: aPlantOrNil          the defect planted in the run's space (PBObjectSpace >> _plant:)
  aRun runIn: aDirectory           runs it: answers a Dictionary (#failure: nil when the history is
                                   serializable, else the checker's text, which names the seed; and the
                                   counts of the report)

 Two ways to run the actors, ordered by futures and completed processes, never by time:
  - free (rc6's threads): each actor runs its programs in turn, retrying a conflicting program in a fresh
    transaction (no sleep), and answers its records; the run waits for the four Futures;
  - overlapped (stale): in steps; in each step every actor with a program left opens a transaction on the
    current version and runs its program (the step waits for them all: every transaction of a step starts
    after every commit of the step before), then all of them commit at once, each from its own actor; a
    conflicting program is retried in the next step. Every transaction of a step but the first to publish
    meets a root published after its snapshot: with the stale R0, its delta validation runs under the space
    root (rc6 CommitOverlap releases the waiting members together the same way)."

Import from: 'protobase'.
Import from: '_serial_model'.

"rc6 tests/support/stale_prepass.py: the pre-pass reads the transaction's snapshot as R0 when stale; counts
 the pre-passes so forced."
PBObjectSpace subclass: #SerialSpace instanceVariableNames: 'stale forced'.

SerialSpace >> stale: aBoolean
  stale := aBoolean.
  forced := Atom on: 0.

SerialSpace >> forced
  ^ forced isNil ifTrue: [0] ifFalse: [forced value].

SerialSpace >> _publishedRecordFor: aTransaction
  | p |
  (stale == true and: [aTransaction _snapshotPointer notNil]) ifTrue: [
    forced swap: [:n | n + 1].
    p := aTransaction _snapshotPointer.
    ^ PBRootRecord segment: p segmentBytes offset: p offset epoch: 0].
  ^ super _publishedRecordFor: aTransaction.

"An actor's work. run:on:names:thread: is one free actor (rc6 _worker and _run); commit: commits one
 transaction of an overlapped step."
Object subclass: #SerialWorker.

SerialWorker class >> maxAttempts
  ^ 100000.

SerialWorker >> run: aPrograms on: aDatabase names: aNames thread: aThread
  | ex records attempts conflicts |
  ex := SerialExecutor names: aNames.
  records := OrderedCollection new.
  attempts := 0.
  conflicts := OrderedCollection new.
  ^ [aPrograms do: [:program | | done tries |
      done := false.
      tries := 0.
      [done] whileFalse: [| tx reads |
        tries := tries + 1.
        tries > SerialWorker maxAttempts ifTrue: [
          ^ { #error. 'program ' , program printString , ' did not commit in ' , SerialWorker maxAttempts printString , ' attempts' }].
        attempts := attempts + 1.
        tx := aDatabase newTransaction.
        [reads := ex execute: program in: tx.
         tx commit.
         done := true]
          on: PBConflictError do: [:e | conflicts addLast: { e unit. tx _root version. program }. e return: nil].
        tx isActive ifTrue: [tx abort].
        done ifTrue: [records addLast: (SerialRecord version: (tx committedVersion ifNil: [tx _root version])
          program: program reads: reads readOnly: tx committedVersion isNil thread: aThread base: tx _root version)]]].
    { #ok. records asArray. attempts. conflicts asArray. ex rangeReads }]
    on: Error do: [:e | e return: { #error. e class name , ': ' , e messageText }].

SerialWorker >> commit: aTransaction
  ^ [aTransaction commit. #committed]
    on: PBConflictError do: [:e | e return: { #conflict. e unit }]
    on: Error do: [:e | e return: { #error. e class name , ': ' , e messageText }].

"=== the run ================================================================="

Object subclass: #SerialRun instanceVariableNames: 'seed threads perThread mix verify stale ordered plant names counter'.

SerialRun class >> seed: aSeed threads: n perThread: m mix: aMix
  ^ self basicNew setSeed: aSeed threads: n perThread: m mix: aMix.

SerialRun class >> names
  ^ SerialNames roots: { 'obj' -> SerialOps object. 'dict' -> 'Dictionary'. 'hdict' -> 'HashDictionary'.
      'set' -> 'Set'. 'cset' -> 'CountedSet'. 'list' -> 'List' }
    keys: #('k0' 'k1' 'k2' 'k3' 'k4' 'k5') cells: #('c0' 'c1' 'c2' 'c3').

SerialRun class >> times: aCount of: anArray
  | out |
  out := OrderedCollection new.
  aCount timesRepeat: [out addAll: anArray].
  ^ out asArray.

"rc6 MIX: every operation, with the fine-unit operations and the name-set reads drawn more often, the
 Dictionary windows more often, and d_set more often than d_remove (no r_* operation: P4-10)."
SerialRun class >> mix
  ^ SerialOps dictionaryAndCellOps , (self times: 2 of: #('root_names' 'c_names'))
    , (self times: 4 of: #('d_get' 'd_has' 'd_set' 'd_remove'))
    , SerialOps setOps , (self times: 3 of: #('s_has' 's_add' 's_remove'))
    , SerialOps countedSetOps , (self times: 4 of: #('cs_count' 'cs_has' 'cs_add' 'cs_remove'))
    , SerialOps listOps , (self times: 3 of: #('l_get' 'l_set' 'l_append' 'l_extend'))
    , (self times: 4 of: SerialOps lookupOps)
    , (self times: 3 of: SerialOps rangeOps) , (self times: 8 of: #('w_after' 'w_window')) , (self times: 8 of: #('d_set')).

"rc6 PERSIST_MIX: a root's value persisted elsewhere among the reads and writes of the roots it is copied
 from and to."
SerialRun class >> persistMix
  ^ SerialOps dictionaryAndCellOps , (self times: 3 of: #('d_get' 'd_set' 'd_remove' 'd_items' 'obj_get'))
    , SerialOps setOps , SerialOps listOps , (self times: 6 of: SerialOps persistOps).

SerialRun >> setSeed: aSeed threads: n perThread: m mix: aMix
  seed := aSeed.
  threads := n.
  perThread := m.
  mix := aMix.
  verify := false.
  stale := false.
  ordered := false.
  plant := nil.
  names := SerialRun names.

SerialRun >> verifyDelta: aBoolean
  verify := aBoolean.

SerialRun >> stale: aBoolean
  stale := aBoolean.

SerialRun >> ordered: aBoolean
  ordered := aBoolean.

SerialRun >> plant: aPlantOrNil
  plant := aPlantOrNil.

"The extractor's counter (SerialIndexes register:): an Atom over { calls. calls with the space root held }."
SerialRun >> counter: anAtom
  counter := anAtom.

SerialRun >> names
  ^ names.

"The initial state (rc6 _seed_state): every root present with some keys, three of the four cells."
SerialRun >> seedState: aDatabase with: rng
  aDatabase newTransactionDo: [:tr | | attrs c |
    attrs := (names keys copyFrom: 1 to: 3) collect: [:k | k -> (rng choice: names values)].
    tr setRootObject: 'obj' value: (tr newObject: attrs).
    #('dict' 'hdict') do: [:name | | d |
      d := name = 'dict' ifTrue: [tr newDictionary] ifFalse: [tr newHashDictionary].
      (rng sample: names keys count: 3) do: [:k | d := d setAt: k value: (rng choice: names values)].
      tr setRootObject: name value: (SerialIndexes with: d)].
    tr setRootObject: 'set' value: ((rng sample: names keys count: 3) inject: tr newSet into: [:acc :k | acc add: k]).
    c := tr newCountedSet.
    (rng sample: names keys count: 3) do: [:k | (rng randint: 1 to: 2) timesRepeat: [c := c add: k]].
    tr setRootObject: 'cset' value: c.
    tr setRootObject: 'list' value: (tr newList extend: ((1 to: 3) asArray collect: [:i | rng choice: names values])).
    (names cells copyFrom: 1 to: 3) do: [:cell | tr newMutable: cell value: (rng choice: names values)]].

SerialRun >> capture: aDatabase
  | tr answer |
  tr := aDatabase newTransaction.
  [answer := SerialModel capture: tr names: names] ensure: [tr isActive ifTrue: [tr abort]].
  ^ answer.

SerialRun >> label
  ^ 'seed ' , seed printString.

SerialRun >> runIn: aDirectory
  | rng space db initial programs result before outcome records attempts conflicts rangeReads final failure
    persisting deltas |
  rng := SerialRandom seed: seed.
  space := SerialSpace storage: (PBFileStorage path: aDirectory pathString) lockTimeout: 600000.
  space stale: false.
  db := space newDatabase: 'db'.
  self seedState: db with: rng.
  initial := self capture: db.
  programs := (1 to: threads) asArray collect: [:t |
    (1 to: perThread) asArray collect: [:i | SerialPrograms random: rng names: names mix: mix]].
  result := Dictionary new.
  result at: #label put: self label.
  result at: #programs put: programs.
  result at: #initial put: initial.
  persisting := 0.
  programs do: [:thread | thread do: [:program | program do: [:op |
    (SerialOps persistOps includes: op kind) ifTrue: [persisting := persisting + 1]]]].
  result at: #persisting put: persisting.
  db verifyDelta: verify.
  space _plant: plant.
  space stale: stale.
  before := counter value.
  outcome := stale ifTrue: [self overlapped: programs on: db space: space] ifFalse: [self free: programs on: db].
  result at: #forced put: space forced.
  space _plant: nil.
  space stale: false.
  outcome first == #error ifTrue: [
    space close.
    result at: #failure put: self label , ': ' , outcome last.
    ^ result].
  records := outcome at: 2.
  attempts := outcome at: 3.
  conflicts := outcome at: 4.
  rangeReads := outcome at: 5.
  deltas := outcome at: 6.
  final := self capture: db.
  space close.
  failure := records size = (threads * perThread)
    ifTrue: [SerialChecker check: records initial: initial final: final label: self label]
    ifFalse: [self label , ': ' , records size printString , ' records for ' , (threads * perThread) printString , ' programs'].
  result at: #failure put: failure.
  result at: #records put: records.
  result at: #attempts put: attempts.
  result at: #conflicts put: conflicts.
  result at: #rangeReads put: rangeReads.
  result at: #deltaChecks put: deltas.
  result at: #extractor put: { counter value first - before first. counter value last - before last }.
  ^ result.

"The free actors (rc6 run_threads over _worker): { #ok. records. attempts. conflicts. rangeReads. nil }."
SerialRun >> free: aPrograms on: aDatabase
  | futures answers |
  futures := (1 to: threads) asArray collect: [:t |
    SerialWorker new asActor run: (aPrograms at: t) on: aDatabase names: names thread: t - 1].
  answers := futures collect: [:f | [f waitWithin: 600000] on: TimeoutError do: [:e | e return: { #error. 'no answer within 600 s' }]].
  (answers detect: [:a | a first == #error] ifNone: [nil]) ifNotNil: [:a | ^ a].
  ^ { #ok.
    answers inject: #() into: [:acc :a | acc , (a at: 2)].
    answers inject: 0 into: [:acc :a | acc + (a at: 3)].
    answers inject: #() into: [:acc :a | acc , (a at: 4)].
    self mergeRanges: (answers collect: [:a | a at: 5]).
    nil }.

SerialRun >> mergeRanges: aDictionaries
  | out |
  out := Dictionary new.
  aDictionaries do: [:d | d keysAndValuesDo: [:kind :counts | | had |
    had := out at: kind ifAbsent: [#(0 0)].
    out at: kind put: { had first + counts first. had last + counts last }]].
  ^ out.

"The overlapped steps (rc6 overlap_commits): { #ok. records. attempts. conflicts. rangeReads. delta checks }."
SerialRun >> overlapped: aPrograms on: aDatabase space: aSpace
  | ex next records attempts conflicts deltas |
  ex := SerialExecutor names: names.
  next := Array new: threads withAll: 1.
  records := OrderedCollection new.
  conflicts := OrderedCollection new.
  attempts := 0.
  deltas := 0.
  [(1 to: threads) anySatisfy: [:t | (next at: t) <= perThread]] whileTrue: [| batch answers |
    batch := OrderedCollection new.
    (1 to: threads) do: [:t | (next at: t) <= perThread ifTrue: [| program tx reads |
      program := (aPrograms at: t) at: (next at: t).
      attempts := attempts + 1.
      tx := aDatabase newTransaction.
      reads := [ex execute: program in: tx] on: PBConflictError do: [:e |
        conflicts addLast: { e unit. tx _root version. program }. tx abort. e return: nil].
      tx isActive ifTrue: [batch addLast: { t. program. tx. reads }]]].
    aSpace _traceCommits: true.
    answers := ordered
      ifTrue: [(batch collect: [:b | SerialWorker new commit: (b at: 3)]) asArray]
      ifFalse: [(batch collect: [:b | SerialWorker new asActor commit: (b at: 3)]) asArray
        collect: [:f | [f waitWithin: 600000] on: TimeoutError do: [:e | e return: { #error. 'no answer within 600 s' }]]].
    deltas := deltas + (aSpace _commitTrace count: [:ev | ev first == #delta]).
    aSpace _traceCommits: false.
    batch asArray with: answers do: [:b :a | | tx |
      tx := b at: 3.
      a == #committed
        ifTrue: [
          records addLast: (SerialRecord version: (tx committedVersion ifNil: [tx _root version]) program: (b at: 2)
            reads: (b at: 4) readOnly: tx committedVersion isNil thread: (b at: 1) - 1 base: tx _root version).
          next at: (b at: 1) put: (next at: (b at: 1)) + 1]
        ifFalse: [
          a first == #error ifTrue: [^ a].
          conflicts addLast: { a last. tx _root version. b at: 2 }]]].
  ^ { #ok. records asArray. attempts. conflicts asArray. ex rangeReads. deltas }.

"=== the exposure counts (deterministic: the seeded programs alone) ==========="

Object subclass: #SerialExposure.

"rc6 group_exposure: lookup_programs, group_writers, pairs."
SerialExposure class >> groups: aPrograms
  | looked written looks writes lookupPrograms writers pairs |
  looked := [:program | | out |
    out := Set new.
    program do: [:op |
      op kind = 'x_eq' ifTrue: [out add: { op target. op key }].
      op kind = 'x_in' ifTrue: [op key do: [:g | out add: { op target. g }]]].
    out].
  written := [:program | | out |
    out := Set new.
    program do: [:op | op kind = 'd_set' ifTrue: [out add: { op target. SerialOps groupOf: op value }]].
    out].
  looks := aPrograms collect: [:thread | thread collect: [:p | looked value: p]].
  writes := aPrograms collect: [:thread | thread collect: [:p | written value: p]].
  lookupPrograms := 0.
  looks do: [:thread | thread do: [:g | g notEmpty ifTrue: [lookupPrograms := lookupPrograms + 1]]].
  writers := 0.
  pairs := 0.
  writes keysAndValuesDo: [:t :thread | | others |
    others := Set new.
    looks keysAndValuesDo: [:u :th | u = t ifFalse: [th do: [:g | others addAll: g]]].
    thread do: [:groups | (groups anySatisfy: [:g | others includes: g]) ifTrue: [writers := writers + 1]]].
  looks keysAndValuesDo: [:t :thread |
    thread do: [:groups | groups notEmpty ifTrue: [
      writes keysAndValuesDo: [:u :th | u = t ifFalse: [
        th do: [:w | (groups anySatisfy: [:g | w includes: g]) ifTrue: [pairs := pairs + 1]]]]]]].
  ^ { lookupPrograms. writers. pairs }.

"What a range read anOp covers when it runs on aModel, if it records a range there: a block on a d_set or
 d_remove of the same root that may change what it read; nil when it records no range there (rc6 _range_read)."
SerialExposure class >> rangeRead: anOp on: aModel
  | pair keys after last stop |
  pair := aModel roots at: anOp target ifAbsent: [{ nil. nil }].
  anOp kind = 'x_range' ifTrue: [
    (SerialOps dictionaries includes: pair first) ifFalse: [^ nil].
    ^ [:w | w kind = 'd_set' and: [w value between: anOp key first and: anOp key last]]].
  pair first = 'Dictionary' ifFalse: [^ nil].
  keys := pair last keys asArray sort: [:a :b | a <= b].
  anOp kind = 'w_after' ifTrue: [
    after := keys select: [:k | k > anOp key].
    (anOp value isNil or: [anOp value >= after size]) ifTrue: [^ [:w | w key > anOp key]].
    last := after at: anOp value.
    ^ [:w | w key > anOp key and: [w key <= last]]].
  stop := anOp key + anOp value.
  stop >= keys size ifTrue: [^ nil].
  last := keys at: stop.
  ^ [:w | w key <= last].

"rc6 range_exposure: range_programs, range_writers, pairs, window_pairs, from a round-robin serial replay of
 the programs on the model from anInitial."
SerialExposure class >> ranges: aPrograms initial: anInitial
  | model covered meets rangePrograms writers pairs windowPairs longest |
  model := anInitial copy.
  covered := aPrograms collect: [:thread | thread collect: [:p | OrderedCollection new]].
  longest := aPrograms inject: 0 into: [:acc :thread | acc max: thread size].
  1 to: longest do: [:i |
    aPrograms keysAndValuesDo: [:t :thread | i <= thread size ifTrue: [
      (thread at: i) do: [:op |
        (SerialOps rangeOps includes: op kind) ifTrue: [
          (self rangeRead: op on: model) ifNotNil: [:predicate |
            ((covered at: t) at: i) addLast: { op kind. op target. predicate }]].
        model apply: op]]]].
  meets := [:reads :writer | | out |
    out := OrderedCollection new.
    reads do: [:r | writer do: [:w |
      ((w target = (r at: 2)) and: [(#('d_set' 'd_remove') includes: w kind) and: [(r at: 3) value: w]])
        ifTrue: [out addLast: r first]]].
    out].
  rangePrograms := 0.
  covered do: [:thread | thread do: [:reads | reads notEmpty ifTrue: [rangePrograms := rangePrograms + 1]]].
  writers := 0. pairs := 0. windowPairs := 0.
  aPrograms keysAndValuesDo: [:t :thread |
    thread do: [:program |
      ((1 to: covered size) anySatisfy: [:u | u ~= t and: [(covered at: u) anySatisfy: [:reads |
          reads notEmpty and: [(meets value: reads value: program) notEmpty]]]])
        ifTrue: [writers := writers + 1]]].
  covered keysAndValuesDo: [:t :thread |
    thread do: [:reads | reads notEmpty ifTrue: [
      aPrograms keysAndValuesDo: [:u :th | u = t ifFalse: [
        th do: [:writer | | met |
          met := meets value: reads value: writer.
          met notEmpty ifTrue: [
            pairs := pairs + 1.
            (met anySatisfy: [:kind | kind ~= 'x_range']) ifTrue: [windowPairs := windowPairs + 1]]]]]]]].
  ^ { rangePrograms. writers. pairs. windowPairs }.

"=== the report ================================================================"

Object subclass: #SerialReport.

"The report line of aResult (rc6 report): transactions committed, attempts, conflicts, published and read-only,
 reads checked, conflicts by unit, lookups, range reads, class changes and R12 conflicts."
SerialReport class >> line: aResult label: aLabel
  | records conflicts byUnit readOnly reads lookups out |
  records := aResult at: #records.
  conflicts := aResult at: #conflicts.
  byUnit := Dictionary new.
  conflicts do: [:c | | k |
    k := c first isNil ifTrue: ['none'] ifFalse: [c first kind asString].
    byUnit at: k put: (byUnit at: k ifAbsent: [0]) + 1].
  readOnly := (records select: [:r | r isReadOnly]) size.
  reads := records inject: 0 into: [:acc :r | acc + r reads size].
  lookups := Dictionary new.
  records do: [:r | r program do: [:op | (SerialOps lookupOps includes: op kind) ifTrue: [
    lookups at: op kind put: (lookups at: op kind ifAbsent: [0]) + 1]]].
  out := String new writeStream.
  out nextPutAll: aLabel; nextPutAll: ' ('; nextPutAll: (aResult at: #label); nextPutAll: '): transactions committed ';
    print: records size; nextPutAll: ', attempts '; print: (aResult at: #attempts);
    nextPutAll: ', conflicts '; print: conflicts size;
    nextPutAll: ', reads checked '; print: reads;
    nextPutAll: ', published '; print: records size - readOnly; nextPutAll: ', read-only '; print: readOnly;
    nextPutAll: ', conflicts by unit '; print: (SerialValues sortedPairs: byUnit);
    nextPutAll: ', lookups '; print: (SerialValues sortedPairs: lookups);
    nextPutAll: ', index group conflicts '; print: (byUnit at: 'indexGroup' ifAbsent: [0]);
    nextPutAll: ', index definition conflicts '; print: (byUnit at: 'indexDefs' ifAbsent: [0]);
    nextPutAll: ', extractor calls (all, root held) '; print: (aResult at: #extractor);
    nextPutAll: ', range reads (ranged, not) '; print: (SerialValues sortedPairs: (aResult at: #rangeReads));
    nextPutAll: ', range conflicts '; print: (byUnit at: 'range' ifAbsent: [0]);
    nextPutAll: ', '; nextPutAll: (self classChanges: aResult).
  (aResult at: #deltaChecks) isNil ifFalse: [
    out nextPutAll: ', forced pre-passes '; print: (aResult at: #forced);
      nextPutAll: ', delta checks '; print: (aResult at: #deltaChecks)].
  ^ out contents.

"rc6 class_change_counts: the commits that left a root present with another kind than before, and the
 #rootPresence conflicts whose root, after the attempt's base, next changed kind."
SerialReport class >> classChanges: aResult
  | kinds versions changes r12 |
  kinds := SerialChecker kindsByVersion: (aResult at: #records) initial: (aResult at: #initial).
  versions := kinds keys asArray sort: [:a :b | a <= b].
  changes := 0.
  1 to: versions size - 1 do: [:i | | before after |
    before := kinds at: (versions at: i).
    after := kinds at: (versions at: i + 1).
    (after keys anySatisfy: [:name | (before includesKey: name) and: [(before at: name) ~= (after at: name)]])
      ifTrue: [changes := changes + 1]].
  r12 := 0.
  (aResult at: #conflicts) do: [:c | | unit held nxt |
    unit := c first.
    (unit notNil and: [unit kind == #rootPresence]) ifTrue: [
      held := (kinds at: (c at: 2) ifAbsent: [Dictionary new]) at: unit root ifAbsent: [nil].
      nxt := nil.
      versions do: [:v | (nxt isNil and: [v > (c at: 2)]) ifTrue: [| k |
        k := (kinds at: v) at: unit root ifAbsent: [nil].
        k ~= held ifTrue: [nxt := k]]].
      (held notNil and: [nxt notNil]) ifTrue: [r12 := r12 + 1]]].
  ^ 'class changes ' , changes printString , ', R12 conflicts ' , r12 printString.
