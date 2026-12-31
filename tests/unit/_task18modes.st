"-- _task18modes.st: the semantic history experiment over every enabled write, in the group and cluster modes (phase 5,
 Task 18; decision P5-45) --

The cases of tests/fixtures/semantic_history_cases.json (generator semantic_history_cases.py, pinned by
record_semantic_history_cases.sh) are seeded concurrent histories, one family of enabled writes each: entity create and
update, relate under a key, reclassify, an intent and a lifecycle, statements and accept with data extensions, notes, a
rule's promotion, data types, a migration's backfill batch and a declaration, the D84 bounds and enumerations. Each runs
through the case interpreter (_entitycases.st) over a space in the group mode (Task 15's MigrationGroupCases: a filler
commit first in every round, so every commit reapplies over a root another commit changed) or over node n0 of a
three-node in-process cluster (MigrationClusterCases, CommitKit heldClockOptions). Every transaction of a schedule is
labelled and the case's own steps order them, so no outcome depends on timing.

Three judgments, each answered as a list of differences (empty when it holds):
  1. rc6 (EntityCases rc6:group:): every step of the history answers or refuses as proto_db v2.0.0rc6's does;
  2. the semantic serial model (SemanticSerialModel serialOf:outcomes:): the transactions of the schedule that
     committed, run one after the other in commit order over a new standalone space (the world before and the
     observation after unchanged), give the same outcome at every step the serial history keeps: each committed
     transaction's own reads, writes and commit, and the final observation (an audit report's read version aside,
     comparable:). A lost update or a stale read that commits
     shows as a read or an observation the serial history does not give;
  3. rc6 runs the same serial histories, and they answer as protoBaseST's (the serial model crossed).
A plant (PBObjectSpace >> _plant:, on the run's own space) must turn the first two red (semantic_history_plants.st).

  SemanticSerialModel check: aRunnerClass in: aDirectory part: aPart of: aCount
      the three judgments over the cases at the positions p with p \\ aCount = aPart \\ aCount: a Dictionary with
      #rc6, #serial and #serialRc6 (the differences), #cases (the names), #committed (per case, the labels that
      committed, in commit order) and #refused (per case, the labels whose commit was refused).
  SemanticSerialModel run: aRunnerClass cases: aCases in: aDirectory prepare: aBlockOrNil
      runs aCases through EntityCases run:cases:in:prepare: (aRunnerClass's), aBlockOrNil given each runner after its
      space is open (a plant).
Never run as a test on its own (the runner skips files starting with '_')."
Import from: 'protobase'.
Import from: '_entitycases'.
Import from: '_group_mode'.
Import from: '_cluster_commit'.
Import from: '_task13modes'.
Import from: '_task14modes'.
Import from: '_task15modes'.

Object subclass: #SemanticSerialModel.

SemanticSerialModel class >> cases
  ^ '../fixtures/semantic_history_cases.json'.

SemanticSerialModel class >> group
  ^ 'task18_history'.

SemanticSerialModel class >> serialGroup
  ^ 'task18_serial'.

SemanticSerialModel class >> committed
  ^ EntityCases canonical: (Dictionary new at: 'answer' put: 'committed'; yourself).

"{ name. canonical outcomes } of each case of aCases, run by aRunnerClass under aDirectory; aBlockOrNil is given each
 runner after its space is open and before the case's steps run."
SemanticSerialModel class >> run: aRunnerClass cases: aCases in: aDirectory prepare: aBlockOrNil
  ^ aRunnerClass run: self cases cases: aCases in: aDirectory prepare: aBlockOrNil.

"The labels of aCase's transactions whose commit answered, in commit order (anOutcomes: its canonical outcomes)."
SemanticSerialModel class >> commitOrderOf: aCase outcomes: anOutcomes
  | steps out |
  steps := aCase at: 'steps'.
  out := OrderedCollection new.
  ((aCase at: 'schedule') first + 1) to: (aCase at: 'schedule') last do: [:i |
    (((steps at: i) at: 'op') = 'commit' and: [(anOutcomes at: i) = self committed])
      ifTrue: [out add: ((steps at: i) at: 'tx')]].
  ^ out asArray.

"The labels of aCase's transactions whose commit was refused."
SemanticSerialModel class >> refusedOf: aCase outcomes: anOutcomes
  | done |
  done := self commitOrderOf: aCase outcomes: anOutcomes.
  ^ ((aCase at: 'txs') reject: [:tx | done includes: tx]) asArray.

"The serial history of aCase given its outcomes: { its steps. the pairs { step of the history. step of the serial
 history } it is compared at }: the world, then each transaction that committed, whole, in commit order, then the
 observation."
SemanticSerialModel class >> serialOf: aCase outcomes: anOutcomes
  | steps first end out pairs |
  steps := aCase at: 'steps'.
  first := (aCase at: 'schedule') first.
  end := (aCase at: 'schedule') last.
  out := OrderedCollection new.
  pairs := OrderedCollection new.
  1 to: first do: [:i | out add: (steps at: i). pairs add: { i. out size }].
  (self commitOrderOf: aCase outcomes: anOutcomes) do: [:tx |
    first + 1 to: end do: [:i |
      ((steps at: i) at: 'tx' ifAbsent: [nil]) = tx ifTrue: [out add: (steps at: i). pairs add: { i. out size }]]].
  end + 1 to: steps size do: [:i | out add: (steps at: i). pairs add: { i. out size }].
  ^ { out asArray. pairs asArray }.

"The steps where the history and its serial history differ, as texts naming the case, the step (counted from 0, as
 the fixture's 'schedule'), its transaction and both outcomes."
SemanticSerialModel class >> violationsOf: aCase history: anOutcomes serial: aSerialOutcomes pairs: aPairs
  | out |
  out := OrderedCollection new.
  anOutcomes size = (aCase at: 'steps') size ifFalse: [
    ^ { (aCase at: 'name') , ': the history answered ' , anOutcomes size printString , ' steps of '
      , (aCase at: 'steps') size printString }].
  aPairs do: [:pair | | mine serial step |
    mine := anOutcomes at: pair first.
    serial := pair last <= aSerialOutcomes size ifTrue: [aSerialOutcomes at: pair last] ifFalse: ['<no step>'].
    (EntityCases _unordered: (self comparable: mine)) = (EntityCases _unordered: (self comparable: serial)) ifFalse: [
      step := (aCase at: 'steps') at: pair first.
      out add: (aCase at: 'name') , ' step ' , (pair first - 1) printString , ' (' , (step at: 'tx' ifAbsent: ['main'])
        , ' ' , (step at: 'op') , '): history ' , mine , String lf , '    serial ' , serial]].
  ^ out asArray.

"aCanonical (an outcome's canonical text) with the version of every audit report in it written 'read': a report
 names the version its audit read (rc6 RuleReport.version), and a serial history moves every transaction's snapshot
 to its predecessor's commit by construction, so the version an audit read is the one value of an outcome that
 differs between a history and its serial history without any read differing; the rest of the report (what was
 checked, the violators, the exemptions) is compared."
SemanticSerialModel class >> comparable: aCanonical
  | parsed |
  (aCanonical includesSubstring: '"kind": "audit"') ifFalse: [^ aCanonical].
  parsed := EntityCases json parse: aCanonical.
  ^ EntityCases canonical: (self _readVersion: parsed).

SemanticSerialModel class >> _readVersion: aValue
  (aValue isKindOf: Dictionary) ifTrue: [| out |
    out := Dictionary new.
    aValue keysAndValuesDo: [:k :v |
      out at: k put: ((k = 'version' and: [(aValue at: 'kind' ifAbsent: [nil]) = 'audit']) ifTrue: ['read'] ifFalse: [self _readVersion: v])].
    ^ out].
  ((aValue isKindOf: Array) or: [aValue isKindOf: OrderedCollection]) ifTrue: [^ aValue asArray collect: [:x | self _readVersion: x]].
  ^ aValue.

SemanticSerialModel class >> casesPart: aPart of: aCount
  | all |
  all := (EntityCases casesOf: self cases group: self group) asArray.
  ^ ((1 to: all size) select: [:p | p \\ aCount = (aPart \\ aCount)]) collect: [:p | all at: p].

SemanticSerialModel class >> check: aRunnerClass in: aDirectory part: aPart of: aCount
  ^ self check: aRunnerClass cases: (self casesPart: aPart of: aCount) in: aDirectory prepare: nil.

"The three judgments over aCases (see the module comment)."
SemanticSerialModel class >> check: aRunnerClass cases: aCases in: aDirectory prepare: aBlockOrNil
  | mine theirs serialCases serialPath serialMine serialTheirs violations result names committed refused |
  mine := self run: aRunnerClass cases: aCases in: aDirectory , '/history' prepare: aBlockOrNil.
  names := mine collect: [:x | x first].
  theirs := EntityCases rc6: self cases group: self group only: names.
  serialCases := OrderedCollection new.
  violations := OrderedCollection new.
  committed := Dictionary new.
  refused := Dictionary new.
  aCases with: mine do: [:case :run | | serial copy |
    serial := self serialOf: case outcomes: run last.
    committed at: (case at: 'name') put: (self commitOrderOf: case outcomes: run last).
    refused at: (case at: 'name') put: (self refusedOf: case outcomes: run last).
    copy := Dictionary new.
    case keysAndValuesDo: [:k :v | copy at: k put: v].
    copy at: 'group' put: self serialGroup; at: 'steps' put: serial first; at: 'pairs' put: serial last.
    serialCases add: copy].
  serialPath := aDirectory , '/serial_cases.json'.
  serialPath asFileReference contents: (EntityCases json stringify: (Dictionary new
    at: 'about' put: 'The serial histories of the cases of tests/fixtures/semantic_history_cases.json (Task 18), written by tests/unit/_task18modes.st';
    at: 'cases' put: serialCases asArray; yourself)).
  serialMine := EntityCases run: serialPath group: self serialGroup in: aDirectory , '/serial'.
  serialTheirs := EntityCases rc6: serialPath group: self serialGroup.
  serialCases with: (aCases with: mine collect: [:case :run | { case. run }]) do: [:serial :pair | | found |
    found := serialMine detect: [:x | x first = (serial at: 'name')] ifNone: [nil].
    found isNil
      ifTrue: [violations add: (serial at: 'name') , ': the serial history did not run']
      ifFalse: [violations addAll: (self violationsOf: pair first history: pair last last serial: found last
        pairs: (serial at: 'pairs'))]].
  result := Dictionary new.
  result at: #rc6 put: (EntityCases unorderedDifferences: mine from: theirs);
    at: #serial put: violations asArray;
    at: #serialRc6 put: (EntityCases unorderedDifferences: serialMine from: serialTheirs);
    at: #cases put: names;
    at: #committed put: committed;
    at: #refused put: refused.
  ^ result.

"A line per case for the test's output: its name, the labels committed in commit order and those refused."
SemanticSerialModel class >> summaryOf: aResult
  ^ (aResult at: #cases) collect: [:name |
    name , ': committed ' , (' ' join: ((aResult at: #committed) at: name)) , '; refused '
      , (' ' join: ((aResult at: #refused) at: name))].

"The group mode with a defect planted in the run's own space (PBObjectSpace >> _plant:, an Atom of that space; the
 phase-4 plants of serializability_plants.st), for semantic_history_plants.st: SemanticSerialModel's prepare block
 sends it plant: once the space is open."
MigrationGroupCases subclass: #PlantedHistoryGroupCases.
PlantedHistoryGroupCases >> plant: aPlantOrNil
  space _plant: aPlantOrNil.

"The group mode with the stale pre-pass (rc6 tests/support/stale_prepass.py, as _serial_runs.st's SerialSpace):
 every commit's pre-pass reads the transaction's own snapshot as R0, so it validates nothing another transaction
 committed since; the conflict reaches the round, which validates the commit by the diff R0 -> R1 (R1 the filler's
 root, which holds every commit since the snapshot) under the space root, and reapplies it on R1. With the steps of
 a history in their order, a transaction that read a unit another one committed after its snapshot meets that
 commit in its round's delta validation, never in the pre-pass: the group mode's own conflict check runs on every
 history, with no thread and no timing (semantic_history_stale_*.st; the plant {#deltaBlind. #cell} of
 semantic_history_plants.st blinds exactly that check). forced answers how many pre-passes were made stale."
StampGroupSpace subclass: #StaleHistoryGroupSpace instanceVariableNames: 'forced stalePrepasses overtakenDeltas'.
StaleHistoryGroupSpace >> _newRunner
  forced := Atom on: 0.
  stalePrepasses := Atom on: #().
  overtakenDeltas := Atom on: 0.
  ^ super _newRunner.
StaleHistoryGroupSpace >> forced
  ^ forced isNil ifTrue: [0] ifFalse: [forced value].
"How many delta validations in a round checked a commit whose pre-pass read its stale snapshot: the in-round
 conflict checks of overtaken commits, counted from the engine's own trace events (#prepass, then #delta, of one
 transaction), not from the reads of the published root."
StaleHistoryGroupSpace >> overtakenDeltas
  ^ overtakenDeltas isNil ifTrue: [0] ifFalse: [overtakenDeltas value].
"Only the pre-pass's own read of R0 is stale, as rc6's patch makes it (its first read; fix wave, ledger line 303): the
 catch-up rounds and the reads outside the root of _compileDeclarationsOfCurrentList and _prepareItemsOfCurrentList
 read the published root (_publishedRecordFor:), so a concurrent install is caught up, never retried to 64 rounds."
StaleHistoryGroupSpace >> _prepassRecordFor: aTransaction
  | p |
  aTransaction _snapshotPointer isNil ifTrue: [^ super _prepassRecordFor: aTransaction].
  p := aTransaction _snapshotPointer.
  p = (super _prepassRecordFor: aTransaction) pointer ifTrue: [^ super _prepassRecordFor: aTransaction].
  forced swap: [:n | n + 1].
  ^ PBRootRecord segment: p segmentBytes offset: p offset epoch: 0.
"The engine traces a pre-pass with the root it read ({ #prepass. transaction. pointer }) and, under the space root, a
 delta validation ({ #delta. transaction. ... }). A pre-pass is stale when the root it read is the transaction's own
 snapshot while a newer root is published; a delta validation of such a transaction is counted. Only atom swaps run
 here (the #delta event comes with the space root held)."
"An observer of the engine's events: the engine hands events to _traceCommit: only when isTracingCommits answers
 true (values phase 1, Task 6), so this space answers true; the inherited _traceCommit: still records nothing
 while the trace is off."
StaleHistoryGroupSpace >> isTracingCommits
  ^ true.

StaleHistoryGroupSpace >> _traceCommit: anEvent
  | tx |
  super _traceCommit: anEvent.
  stalePrepasses isNil ifTrue: [^ self].
  tx := anEvent at: 2.
  (anEvent first = #prepass and: [(anEvent at: 3) = tx _snapshotPointer
      and: [(anEvent at: 3) ~= storage readRoot pointer]])
    ifTrue: [stalePrepasses swap: [:all | all copyWith: tx]. ^ self].
  (anEvent first = #delta and: [stalePrepasses value includes: tx])
    ifTrue: [overtakenDeltas swap: [:n | n + 1]].

PlantedHistoryGroupCases subclass: #StaleHistoryGroupCases.
StaleHistoryGroupCases >> _setDirectory: aPath database: aDatabaseName module: aModuleName
  path := aPath.
  space := StaleHistoryGroupSpace storage: (PBFileStorage path: aPath).
  self _applyPolicy.
  space newDatabase: 'filler'.
  db := space newDatabase: aDatabaseName.
  aModuleName isNil ifFalse: [db run: [:t | t installModule: aModuleName]].
  ^ self _setSteps.
StaleHistoryGroupCases >> forced
  ^ space forced.
"How many in-round delta validations checked a commit another transaction had overtaken (StaleHistoryGroupSpace)."
StaleHistoryGroupCases >> overtakenDeltas
  ^ space overtakenDeltas.
