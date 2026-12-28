#!/usr/bin/env bash
# The calls over uncommitted writes replayed over protoBaseST transactions in the standalone mode (phase 5, Task 17; see
# rc6_pending_replay.sh). Not a test since Task 17 fix round 1 (TOOLING in tests/run_tests.sh): the suite's
# standalone run of these cases is the full corpus replay's (rc6_semantic_replay_part<i>.sh); this is a developer's
# quick check of the same, from the 4 s write recording.
exec "$(dirname "${BASH_SOURCE[0]}")/rc6_pending_replay.sh" --mode standalone
