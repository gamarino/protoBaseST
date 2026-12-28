"-- _task14modes.st: Task 14's data-type and reclassification cases in the group and cluster modes (phase 5, Task 14) --

The cases of tests/fixtures/data_type_cases.json run through the same interpreter as in the standalone mode
(_entitycases.st, data_types_write.st) over a space in the group mode (a filler commit first in every round,
_group_mode.st: the round reapplies each commit and recomposes the catalog under the root over a root another commit
changed) or over node n0 of a three-node in-process cluster (CommitKit of _cluster_commit.st, every transaction
through n0, on the held node clock of CommitKit heldClockOptions, so no outcome depends on the machine's load);
every step's outcome is compared with rc6's.
The code-agreement cases (groups task14_code_str and task14_code_int) hold the code of acme_service back from the
space's module directory until the type is accepted, then open the space again over the image's directory
(EntityCases >> _source:, import-code): the group mode does it as the standalone mode does; a cluster node's space
is opened by the kit over the image's directory, where acme_service is already loaded once any case of the process
loaded it, so those cases run in the standalone and group modes only, and the cluster file names them. Never run as
a test on its own (the runner skips files starting with '_')."
Import from: 'protobase'.
Import from: '_entitycases'.
Import from: '_group_mode'.
Import from: '_cluster_commit'.
Import from: '_task13modes'.

EntityCases subclass: #TypeGroupCases.
TypeGroupCases >> _setDirectory: aPath database: aDatabaseName module: aModuleName
  path := aPath.
  space := held isNil
    ifTrue: [StampGroupSpace storage: (PBFileStorage path: aPath)]
    ifFalse: [StampGroupSpace storage: (PBFileStorage path: aPath) directory: self _withoutHeld].
  self _applyPolicy.
  space newDatabase: 'filler'.
  db := space newDatabase: aDatabaseName.
  aModuleName isNil ifFalse: [db run: [:t | t installModule: aModuleName]].
  ^ self _setSteps.

"The space opened again over the image's directory (import-code), in the group mode."
TypeGroupCases >> _reopen: aPath
  ^ StampGroupSpace storage: (PBFileStorage path: aPath) directory: PBModuleDirectory image.

StampClusterCases subclass: #TypeClusterCases.

Object subclass: #Task14Modes.

Task14Modes class >> cases
  ^ '../fixtures/data_type_cases.json'.

"Whether aCase needs a module held back from the space's directory (it cannot run in the cluster mode, above)."
Task14Modes class >> holdsCode: aCase
  ^ ((aCase at: 'source' ifAbsent: ['']) ifNil: ['']) beginsWith: 'lazy:'.

"{ name. outcomes } of each case of aGroup that aFilter accepts, run by aRunnerClass under aDirectory."
Task14Modes class >> run: aRunnerClass group: aGroup in: aDirectory where: aFilter
  ^ (((EntityCases casesOf: self cases group: aGroup) select: aFilter) collect: [:case | | runner outcomes path |
    path := aDirectory , '/' , (case at: 'name').
    runner := ((aRunnerClass new _policy: (case at: 'policy' ifAbsent: [nil])) _source: (case at: 'source' ifAbsent: [nil]))
      _setDirectory: path database: (case at: 'database' ifAbsent: ['ew']) module: (case at: 'module' ifAbsent: ['ew_base']).
    [outcomes := { case at: 'name'. (runner run: (case at: 'steps')) collect: [:outcome | EntityCases canonical: outcome] }]
      ensure: [runner close].
    outcomes]) asArray.

"{ differences from rc6's of the cases of aGroup that aFilter accepts. number of cases run }."
Task14Modes class >> compare: aRunnerClass group: aGroup in: aDirectory where: aFilter
  | mine theirs |
  mine := self run: aRunnerClass group: aGroup in: aDirectory , '/' , aGroup where: aFilter.
  theirs := EntityCases rc6: self cases group: aGroup.
  theirs isNil ifTrue: [^ { #('<rc6 did not run>'). mine size }].
  theirs := theirs select: [:x | mine anySatisfy: [:y | y first = x first]].
  ^ { EntityCases differences: mine from: theirs. mine size }.
