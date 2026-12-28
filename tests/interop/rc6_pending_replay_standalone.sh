#!/usr/bin/env bash
# The calls over uncommitted writes replayed over protoBaseST transactions in the standalone mode (phase 5, Task 17; see
# rc6_pending_replay.sh).
exec "$(dirname "${BASH_SOURCE[0]}")/rc6_pending_replay.sh" --mode standalone
