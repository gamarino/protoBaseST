"-- _task15modes.st: Task 15's migration, promotion and backfill cases in the group and cluster modes (phase 5, Task 15) --

The cases of tests/fixtures/migration_cases.json run through the same interpreter as in the standalone mode
(_entitycases.st; migrations_write{,_2}.st, backfill.st, backfill_notes.st, promotion_write{,_2}.st,
concept_audit_write{,_2}.st, data_modules_write.st, promotion_concurrency.st) over a space in the group mode (a filler commit first in every
round, _group_mode.st: the round reapplies each commit and recomposes the catalog under the root over a root another
commit changed) or over node n0 of a three-node in-process cluster (CommitKit of _cluster_commit.st, every
transaction through n0, on the held node clock of CommitKit heldClockOptions, so no outcome depends on the machine's
load); every step's outcome is compared with rc6's.
A case that starts from a space rc6 writes ('earlier' or 'seed_steps': a catalog an earlier writer installed, a
record only rc6 can write) runs in the group mode over that space opened as a group-mode space. The cluster mode
does not run them (the cluster mode runs a case over a new cluster directory, and a space rc6 wrote enters a cluster
only through the conversion of a standalone space (the first lease re-commits its root as the first cluster root),
which cluster_standalone_into_cluster.st and tests/interop/standalone_into_cluster.sh test on their own; these cases
are not run through that conversion, so a seeded case under cluster commits is untested (docs/not-done.md, ledger
line 205)), so those cases run in the standalone and group modes only, as Task 13's do
(_task13modes.st). A group too long for one file runs in parts (compare:group:in:part:of:, the cases whose position in
the group is the part modulo the number of parts). Never run as a test on its own (the runner skips files starting
with '_')."
Import from: 'protobase'.
Import from: 'protobase/modules/acme_delivery'.
Import from: '_entitycases'.
Import from: '_group_mode'.
Import from: '_cluster_commit'.
Import from: '_task13modes'.
Import from: '_task14modes'.

"The group mode, over a new space or over the space rc6 seeds."
TypeGroupCases subclass: #MigrationGroupCases.
MigrationGroupCases >> _seed: aCasesPath case: aName directory: aPath database: aDatabaseName
  | done |
  done := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_writes.sh'. 'seed'. aCasesPath. aName. aPath }.
  done exitCode = 0 ifFalse: [^ Error signal: 'rc6 could not seed the case ' , aName , ': ' , done errorOutput].
  space := StampGroupSpace storage: (PBFileStorage path: aPath).
  space newDatabase: 'filler'.
  db := space openDatabase: aDatabaseName.
  ^ self _setSteps.

"The cluster mode: a case with no module installs none (its steps install what it needs)."
TypeClusterCases subclass: #MigrationClusterCases.
MigrationClusterCases >> _setDirectory: aPath database: aDatabaseName module: aModuleName
  aPath asFileReference ensureCreateDirectory.
  kit := CommitKit ids: #('n0' 'n1' 'n2') dir: aPath asFileReference
    options: CommitKit heldClockOptions.
  kit openAll.
  space := kit space: 'n0'.
  self _applyPolicy.
  db := space newDatabase: aDatabaseName.
  aModuleName isNil ifFalse: [db run: [:t | t installModule: aModuleName]].
  ^ self _setSteps.

Object subclass: #Task15Modes.

Task15Modes class >> cases
  ^ '../fixtures/migration_cases.json'.

"Whether aCase starts from a space rc6 writes (it cannot run in the cluster mode, above)."
Task15Modes class >> isSeeded: aCase
  ^ (aCase includesKey: 'earlier') or: [aCase includesKey: 'seed_steps'].

"{ name. outcomes } of each case of aGroup that aFilter accepts, run by aRunnerClass under aDirectory."
Task15Modes class >> run: aRunnerClass group: aGroup in: aDirectory where: aFilter
  ^ (((EntityCases casesOf: self cases group: aGroup) select: aFilter) collect: [:case | | runner outcomes path |
    path := aDirectory , '/' , (case at: 'name').
    runner := (self isSeeded: case)
      ifTrue: [aRunnerClass new _seed: self cases case: (case at: 'name') directory: path
        database: (case at: 'database' ifAbsent: ['ew'])]
      ifFalse: [((aRunnerClass new _policy: (case at: 'policy' ifAbsent: [nil])) _source: (case at: 'source' ifAbsent: [nil]))
        _setDirectory: path database: (case at: 'database' ifAbsent: ['ew']) module: (case at: 'module' ifAbsent: ['ew_base'])].
    [outcomes := { case at: 'name'. (runner run: (case at: 'steps')) collect: [:outcome | EntityCases canonical: outcome] }]
      ensure: [runner close].
    outcomes]) asArray.

"{ differences from rc6's of the cases of aGroup that aFilter accepts. number of cases run }."
Task15Modes class >> compare: aRunnerClass group: aGroup in: aDirectory where: aFilter
  | mine theirs |
  mine := self run: aRunnerClass group: aGroup in: aDirectory , '/' , aGroup where: aFilter.
  theirs := EntityCases rc6: self cases group: aGroup.
  theirs isNil ifTrue: [^ { #('<rc6 did not run>'). mine size }].
  theirs := theirs select: [:x | mine anySatisfy: [:y | y first = x first]].
  ^ { EntityCases unorderedDifferences: mine from: theirs. mine size }.

"As compare:group:in:where:, over the part aPart (1 to aCount) of the group: the cases at the positions p with
 p \\ aCount = aPart \\ aCount; in the cluster mode (aSeeded false) the seeded cases left out."
Task15Modes class >> compare: aRunnerClass group: aGroup in: aDirectory part: aPart of: aCount seeded: aSeeded
  | names |
  names := (EntityCases casesOf: self cases group: aGroup) asArray collect: [:case | case at: 'name'].
  ^ self compare: aRunnerClass group: aGroup in: aDirectory where: [:case | | p |
    p := names indexOf: (case at: 'name').
    p \\ aCount = (aPart \\ aCount) and: [aSeeded or: [(self isSeeded: case) not]]].
