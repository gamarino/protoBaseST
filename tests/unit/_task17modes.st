"-- _task17modes.st: Task 17's calls over uncommitted writes in the group and cluster modes (phase 5, Task 17) --

The cases of tests/fixtures/pending_cases.json run through the same interpreter as in the standalone mode
(_entitycases.st; the standalone run is _pendingreplay.st under the full corpus replay) over a space in the group
mode (a filler commit first in every round,
_group_mode.st) or over node n0 of a three-node in-process cluster (CommitKit of _cluster_commit.st, every
transaction through n0, on the held node clock of CommitKit heldClockOptions), with Task 15's runners
(_task15modes.st MigrationGroupCases and MigrationClusterCases); every step's outcome, the whole answer of each call
over the transaction's staged writes included, is compared with rc6's. No case starts from a space rc6 writes, so
every case runs in all three modes. Never run as a test on its own (the runner skips files starting with '_')."
Import from: 'protobase'.
Import from: '_entitycases'.
Import from: '_task15modes'.

Task15Modes subclass: #Task17Modes.

Task17Modes class >> cases
  ^ '../fixtures/pending_cases.json'.
