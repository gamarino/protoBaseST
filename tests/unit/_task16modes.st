"-- _task16modes.st: Task 16's ER/UML cases in the group and cluster modes (phase 5, Task 16) --

The cases of tests/fixtures/uml_cases.json run through the same interpreter as in the standalone mode
(_entitycases.st; uml_writes.st, uml_writes_tighten.st, uml_writes_erp_1.st, uml_writes_erp_2.st,
uml_writes_keys.st, uml_writes_rows.st) over a space in the group mode (a filler commit first in every round,
_group_mode.st) or over node n0 of a three-node in-process cluster (CommitKit of _cluster_commit.st, every
transaction through n0, on the held node clock of CommitKit heldClockOptions), with Task 15's runners
(_task15modes.st MigrationGroupCases and MigrationClusterCases); every step's outcome is compared with rc6's.
A case that starts from a space rc6 writes ('earlier', 'seed_steps', or 'erp': rc6's erp_db) runs in the group mode
over that space opened as a group-mode space; the cluster mode does not run them (the cluster mode runs a case over
a new cluster directory, and a space rc6 wrote enters a cluster only through the conversion of a standalone space
(the first lease re-commits its root as the first cluster root), which cluster_standalone_into_cluster.st and
tests/interop/standalone_into_cluster.sh test on their own; these cases are not run through that conversion, so a
seeded case under cluster commits is untested (docs/not-done.md, ledger line 205)), so those cases, and a case over
a file space it closes and opens again ('file': the cluster's node keeps
its space, L17), run in the standalone and group modes only, as Task 15's seeded cases do. The cases that name the
key_token patch need _keytokenpatch.st, imported here: the method stays patched for the process, which runs only
these cases. Never run as a test on its own (the runner skips files starting with '_')."
Import from: 'protobase'.
Import from: '_entitycases'.
Import from: '_task15modes'.
Import from: '_keytokenpatch'.

Task15Modes subclass: #Task16Modes.

Task16Modes class >> cases
  ^ '../fixtures/uml_cases.json'.

"Whether aCase starts from a space rc6 writes (Task 15's seeds, and rc6's erp_db)."
Task16Modes class >> isSeeded: aCase
  ^ (super isSeeded: aCase) or: [(aCase at: 'erp' ifAbsent: [false]) == true].

"Whether aCase runs in the standalone and group modes only: a seeded case, or one over a file space it reopens."
Task16Modes class >> isClusterless: aCase
  ^ (self isSeeded: aCase) or: [(aCase at: 'file' ifAbsent: [false]) == true].

"As Task15Modes', the cluster mode (aSeeded false) leaving out the clusterless cases."
Task16Modes class >> compare: aRunnerClass group: aGroup in: aDirectory part: aPart of: aCount seeded: aSeeded
  | names |
  names := (EntityCases casesOf: self cases group: aGroup) asArray collect: [:case | case at: 'name'].
  ^ self compare: aRunnerClass group: aGroup in: aDirectory where: [:case | | p |
    p := names indexOf: (case at: 'name').
    p \\ aCount = (aPart \\ aCount) and: [aSeeded or: [(self isClusterless: case) not]]].
