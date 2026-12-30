"-- _task13modes.st: Task 13's statement and note cases in the group and cluster modes (phase 5, Task 13) --

The cases of tests/fixtures/statement_write_cases.json run through the same interpreter as in the standalone mode
(_entitycases.st), with the case's acceptance policy, over a space in the group mode (a filler commit first in
every round, _group_mode.st, so the round reapplies each commit and recomposes the catalog under the root over a
root another commit changed) or over node n0 of a three-node in-process cluster (CommitKit of _cluster_commit.st,
every transaction through n0, on the held node clock of CommitKit heldClockOptions, so no outcome depends on the
machine's load); every step's outcome is compared with rc6's.
A case that starts from a space rc6 writes ('earlier' or 'seed_steps': a stored qualified concept, a stored clash
that only rc6's development build wrote) runs in the group mode over that space opened as a group-mode space. This
task's cluster files run a case over a new cluster directory and leave them out; they run under cluster commits in
seeded_modes_cluster.st, over the directory rc6 wrote, which the cluster converts (the first lease re-commits its
root as the first cluster root; StampClusterCases >> _seed:case:directory:database:, fix wave closing round, ledger
line 205). Never run as a test on its own (the runner skips
files starting with '_')."
Import from: 'protobase'.
Import from: '_entitycases'.
Import from: '_group_mode'.
Import from: '_cluster_commit'.

GroupModeSpace subclass: #StampGroupSpace.
EntityCases subclass: #StampGroupCases.
StampGroupCases >> _setDirectory: aPath database: aDatabaseName module: aModuleName
  space := StampGroupSpace storage: (PBFileStorage path: aPath).
  self _applyPolicy.
  space newDatabase: 'filler'.
  db := space newDatabase: aDatabaseName.
  db run: [:t | t installModule: aModuleName].
  ^ self _setSteps.
StampGroupCases >> _seed: aCasesPath case: aName directory: aPath database: aDatabaseName
  | done |
  done := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_writes.sh'. 'seed'. aCasesPath. aName. aPath }.
  done exitCode = 0 ifFalse: [^ Error signal: 'rc6 could not seed the case ' , aName , ': ' , done errorOutput].
  space := StampGroupSpace storage: (PBFileStorage path: aPath).
  space newDatabase: 'filler'.
  db := space openDatabase: aDatabaseName.
  ^ self _setSteps.

EntityCases subclass: #StampClusterCases instanceVariableNames: 'kit'.
StampClusterCases >> _setDirectory: aPath database: aDatabaseName module: aModuleName
  aPath asFileReference ensureCreateDirectory.
  kit := CommitKit ids: #('n0' 'n1' 'n2') dir: aPath asFileReference
    options: CommitKit heldClockOptions.
  kit openAll.
  space := kit space: 'n0'.
  self _applyPolicy.
  db := space newDatabase: aDatabaseName.
  db run: [:t | t installModule: aModuleName].
  ^ self _setSteps.
StampClusterCases >> close
  kit shutdown.
"A seeded case under cluster commits (fix wave closing round, re-review R7; ledger lines 205 and 254): rc6 writes
 the case's space as a standalone file space at aPath (as EntityCases >> _seed:case:directory:database:), and the
 three nodes open that directory with clusterPath:, the conversion of a standalone space (the first lease re-commits
 its root as the first cluster root; cluster_standalone_into_cluster.st); every transaction goes through n0."
StampClusterCases >> _seed: aCasesPath case: aName directory: aPath database: aDatabaseName
  | done |
  done := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_writes.sh'. 'seed'. aCasesPath. aName. aPath }.
  done exitCode = 0 ifFalse: [^ Error signal: 'rc6 could not seed the case ' , aName , ': ' , done errorOutput].
  path := aPath.
  kit := CommitKit ids: #('n0' 'n1' 'n2') dir: aPath asFileReference
    options: CommitKit heldClockOptions.
  kit openAll.
  space := kit space: 'n0'.
  self _applyPolicy.
  db := space openDatabase: aDatabaseName.
  ^ self _setSteps.

Object subclass: #Task13Modes.

Task13Modes class >> cases
  ^ '../fixtures/statement_write_cases.json'.

"Whether aCase starts from a space rc6 writes (in the cluster mode, seeded_modes_cluster.st runs it, above)."
Task13Modes class >> isSeeded: aCase
  ^ (aCase includesKey: 'earlier') or: [aCase includesKey: 'seed_steps'].

"The case that audits a concept change over the atoms of a relationship: refused with Task 15's gate text until Task
 15 ported audit_transaction (decision P5-39), compared with rc6's like every other case since."
Task13Modes class >> auditCase
  ^ 'a_concept_change_is_audited_over_the_atoms_of_a_relationship'.

"{ name. outcomes } of each case of aGroup that aFilter accepts, run by aRunnerClass under aDirectory."
Task13Modes class >> run: aRunnerClass group: aGroup in: aDirectory where: aFilter
  ^ (((EntityCases casesOf: self cases group: aGroup) select: aFilter) collect: [:case | | runner outcomes path |
    path := aDirectory , '/' , (case at: 'name').
    runner := (self isSeeded: case)
      ifTrue: [aRunnerClass new _seed: self cases case: (case at: 'name') directory: path
        database: (case at: 'database' ifAbsent: ['ew'])]
      ifFalse: [(aRunnerClass new _policy: (case at: 'policy' ifAbsent: [nil])) _setDirectory: path
        database: (case at: 'database' ifAbsent: ['ew']) module: (case at: 'module' ifAbsent: ['ew_base'])].
    [outcomes := { case at: 'name'. (runner run: (case at: 'steps')) collect: [:outcome | EntityCases canonical: outcome] }]
      ensure: [runner close].
    outcomes]) asArray.

"{ differences from rc6's of every case. number of cases run. whether the audit case (auditCase) was among them }."
Task13Modes class >> compare: aRunnerClass group: aGroup in: aDirectory where: aFilter
  | mine theirs |
  mine := self run: aRunnerClass group: aGroup in: aDirectory , '/' , aGroup where: aFilter.
  theirs := EntityCases rc6: self cases group: aGroup.
  theirs isNil ifTrue: [^ { #('<rc6 did not run>'). mine size. false }].
  theirs := theirs select: [:x | mine anySatisfy: [:y | y first = x first]].
  ^ { EntityCases differences: mine from: theirs. mine size. mine anySatisfy: [:x | x first = self auditCase] }.
