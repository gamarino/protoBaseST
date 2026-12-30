"-- _task11modes.st: Task 11's entity-write cases in the group and cluster modes (phase 5, Task 11 fix round 1) --

The plan's Task 11 Step 3 runs the task's tests in the three modes. The cases of the Task 11 groups
(tests/fixtures/entity_write_cases.json: task11, task11_commit, task11_relations, task11_rules, task11_rows,
task11_fr1) run here through the same interpreter as in the standalone mode (_entitycases.st), over a space in the
group mode (a filler commit first in every round, _group_mode.st) or over node n0 of a three-node in-process cluster
(CommitKit of _cluster_commit.st, every transaction through n0, on the held node clock of CommitKit
heldClockOptions since Task 12 fix round 1, so no outcome depends on the machine's load), and every step's outcome is
compared with rc6's.
A case that starts from a database an earlier writer left ('earlier': rc6 writes it in a standalone file space)
runs in the group mode over that space opened as a group-mode space. The cluster mode files of this task run a case
over a new cluster directory; the seeded cases run under cluster commits in seeded_modes_cluster.st, over the
directory rc6 wrote, which the cluster converts (the first lease re-commits its root as the first cluster root;
Task11ClusterCases >> _seed:case:directory:database:, fix wave closing round, ledger line 205). Never run as a test
on its own (the runner skips files starting with '_')."
Import from: 'protobase'.
Import from: '_entitycases'.
Import from: '_group_mode'.
Import from: '_cluster_commit'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/erp_model'.

"rc6 acme_ill_kinded.py's acme_decimal_ratio (the case decimal_division_installs_and_evaluates), declared here as
 semantic_checks_crossed.st declares it (semantic_fixtures.st also declares acme_unknown, which _acmefixtures.st
 declares too)."
PBModule subclass: #Task11DecimalRatioModule.
Task11DecimalRatioModule class >> moduleName ^ 'acme_decimal_ratio'.
Task11DecimalRatioModule class >> depends ^ #('acme_sales').
Task11DecimalRatioModule class >> extensions ^ { Task11DecimalRatio }.
PBExtension subclass: #Task11DecimalRatio.
Task11DecimalRatio class >> extends ^ 'acme.sales.Customer'.
Task11DecimalRatio class >> descriptors
  ^ { PBFieldDescriptor named: 'plot' type: 'decimal' with: { 'meaning' -> 'The floor area of the customer''s shop' }.
      PBFieldDescriptor named: 'beds' type: 'int' with: { 'meaning' -> 'How many shelf rows the shop has' }.
      PBComputedDescriptor named: 'per_bed' expression: 'plot / beds' with: { 'meaning' -> 'The floor area per row' } }.

GroupModeSpace subclass: #Task11GroupSpace.
EntityCases subclass: #Task11GroupCases.
Task11GroupCases >> _setDirectory: aPath database: aDatabaseName module: aModuleName
  space := Task11GroupSpace storage: (PBFileStorage path: aPath).
  space newDatabase: 'filler'.
  db := space newDatabase: aDatabaseName.
  aModuleName isNil ifFalse: [db run: [:t | t installModule: aModuleName]].
  ^ self _setSteps.
Task11GroupCases >> _seed: aCasesPath case: aName directory: aPath database: aDatabaseName
  | done |
  done := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_writes.sh'. 'seed'. aCasesPath. aName. aPath }.
  done exitCode = 0 ifFalse: [^ Error signal: 'rc6 could not seed the case ' , aName , ': ' , done errorOutput].
  space := Task11GroupSpace storage: (PBFileStorage path: aPath).
  space newDatabase: 'filler'.
  db := space openDatabase: aDatabaseName.
  ^ self _setSteps.

EntityCases subclass: #Task11ClusterCases instanceVariableNames: 'kit'.
Task11ClusterCases >> _setDirectory: aPath database: aDatabaseName module: aModuleName
  aPath asFileReference ensureCreateDirectory.
  kit := CommitKit ids: #('n0' 'n1' 'n2') dir: aPath asFileReference
    options: CommitKit heldClockOptions.
  kit openAll.
  space := kit space: 'n0'.
  db := space newDatabase: aDatabaseName.
  aModuleName isNil ifFalse: [db run: [:t | t installModule: aModuleName]].
  ^ self _setSteps.
Task11ClusterCases >> close
  kit shutdown.
"A seeded case under cluster commits (fix wave closing round, re-review R7; ledger lines 205 and 254): rc6 writes
 the case's space as a standalone file space at aPath (as EntityCases >> _seed:case:directory:database:), and the
 three nodes open that directory with clusterPath:, the conversion of a standalone space (the first lease re-commits
 its root as the first cluster root; cluster_standalone_into_cluster.st); every transaction goes through n0."
Task11ClusterCases >> _seed: aCasesPath case: aName directory: aPath database: aDatabaseName
  | done |
  done := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_writes.sh'. 'seed'. aCasesPath. aName. aPath }.
  done exitCode = 0 ifFalse: [^ Error signal: 'rc6 could not seed the case ' , aName , ': ' , done errorOutput].
  path := aPath.
  kit := CommitKit ids: #('n0' 'n1' 'n2') dir: aPath asFileReference
    options: CommitKit heldClockOptions.
  kit openAll.
  space := kit space: 'n0'.
  db := space openDatabase: aDatabaseName.
  ^ self _setSteps.

Object subclass: #Task11Modes.

"The groups whose cases are Task 11's."
Task11Modes class >> groups
  ^ #('task11' 'task11_commit' 'task11_relations' 'task11_rules' 'task11_rows' 'task11_fr1').

"{ name. outcomes } of each case of aGroup that aFilter accepts, run by aRunnerClass under aDirectory (as
 EntityCases class >> run:group:in:)."
Task11Modes class >> run: aRunnerClass cases: aCasesPath group: aGroup in: aDirectory where: aFilter
  ^ (((aRunnerClass casesOf: aCasesPath group: aGroup) select: aFilter) collect: [:case | | runner outcomes path |
    path := aDirectory , '/' , (case at: 'name').
    runner := (case includesKey: 'earlier')
      ifTrue: [aRunnerClass new _seed: aCasesPath case: (case at: 'name') directory: path
        database: (case at: 'database' ifAbsent: ['ew'])]
      ifFalse: [aRunnerClass new _setDirectory: path
        database: (case at: 'database' ifAbsent: ['ew']) module: (case at: 'module' ifAbsent: ['ew_base'])].
    [outcomes := { case at: 'name'. (runner run: (case at: 'steps')) collect: [:outcome | EntityCases canonical: outcome] }]
      ensure: [runner close].
    outcomes]) asArray.

"The differences of each group's cases that aFilter accepts, run by aRunnerClass, from rc6's: { group. differences.
 number of cases }, '<rc6 did not run>' as the differences when rc6 ran none."
Task11Modes class >> compare: aRunnerClass groups: aGroups in: aDirectory where: aFilter
  | cases |
  cases := '../fixtures/entity_write_cases.json'.
  ^ aGroups collect: [:group | | mine theirs |
    mine := self run: aRunnerClass cases: cases group: group in: aDirectory , '/' , group where: aFilter.
    theirs := EntityCases rc6: cases group: group.
    theirs isNil
      ifTrue: [{ group. #('<rc6 did not run>'). mine size }]
      ifFalse: [| differences |
        theirs := theirs select: [:x | mine anySatisfy: [:y | y first = x first]].
        differences := EntityCases differences: mine from: theirs.
        "every case run here has rc6's outcome beside it (ledger line 172): a case rc6 did not run is a difference"
        theirs size = mine size ifFalse: [
          differences := differences asArray , { 'rc6 ran ' , theirs size printString , ' of the ' , mine size printString
            , ' cases run here' }].
        { group. differences. mine size }]].
