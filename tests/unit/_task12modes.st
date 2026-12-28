"-- _task12modes.st: Task 12's rule, audit, report and verified-query cases in the group and cluster modes (phase 5,
Task 12) --

The cases of tests/fixtures/rule_report_cases.json run as Task 13's run (_task13modes.st, whose runners this file
reuses): through the interpreter of the standalone mode (_entitycases.st), over a space in the group mode (a filler
commit first in every round, _group_mode.st, so every round reapplies each commit and builds the report roots under
the root over a root another commit changed) or over node n0 of a three-node in-process cluster (CommitKit of
_cluster_commit.st, every transaction through n0); every step's outcome is compared with rc6's. A case that starts
from a space rc6 writes ('seed_steps': the stored nil required field, the stored never-holding verified query) runs in
the standalone and group modes only: the cluster mode does not take a standalone space's files as its own storage (a
standalone space joins a cluster by the cluster's own import, outside these tests; Tasks 11 and 13 did the same), and
the cluster files name those cases. No case of this file is an audit case (auditCase is empty). Never run as a test
on its own (the runner skips files starting with '_')."
Import from: 'protobase'.
Import from: '_task13modes'.

Task13Modes subclass: #Task12Modes.

Task12Modes class >> cases
  ^ '../fixtures/rule_report_cases.json'.

Task12Modes class >> auditCase
  ^ ''.
