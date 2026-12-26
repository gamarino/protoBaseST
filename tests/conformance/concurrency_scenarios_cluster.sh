#!/usr/bin/env bash
# concurrency_scenarios.st in the cluster mode (phase 4, Task 20; rc6 tests/support/modes.py 'cluster' and
# tests/conformance/test_concurrency_scenarios.py:262-284): every scenario runs on node n0 of three in-process
# coordinators over one space directory, on a frozen clock (ScenarioCluster, _scenario_ops.st), so every commit
# is built under n0's write permission (R38); the run fails when a scenario step ran a recovery round or no
# commit was replicated. The pending rows are the 'cluster' rows of concurrency_scenarios_pending.tsv. Passes
# with exit 0 when the last line is the pinned summary; exits 1 otherwise. The 91 scenarios take about 40 s
# (P4-97), one command (no parts).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROTOST="${PROTOST:-protost}"
export STPATH="$HERE/../../src:$HERE${STPATH:+:$STPATH}"
cd "$HERE" || exit 1
want="concurrency scenarios cluster: ran 91, pending 0, n/a 5 of 96"
# Bounded at 300 s (the 91 take about 40 s), under the runner's RUN_TIMEOUT, so a lost reply on the frozen clock
# ends here with the output kept; its last 'cluster scenario: <name>' line on stderr names the scenario it hung
# in (final review M7.2).
out="$(timeout 300 "$PROTOST" --print-last concurrency_scenarios.st --mode cluster </dev/null 2>&1)"
status=$?
last="$(printf '%s\n' "$out" | tail -n 1)"
if [[ $status -ne 0 || "$last" != "$want" ]]; then
    printf '%s\n' "$out" | tail -n 40
    echo "FAIL: expected [$want], got exit=$status last=[$last]"
    exit 1
fi
# preconditions_check '<label>': the check <label> of tests/unit/preconditions_checklist.tsv passed (the checklist
# reads the lines that are exactly preconditions_check '<label>').
preconditions_check() { echo "NOTE: check passed: $1"; }
preconditions_check 'rc6 test_concurrency_scenarios: every scenario of the mode this run names (standalone: concurrency_scenarios.st; group: concurrency_scenarios_group.sh; cluster: concurrency_scenarios_cluster.sh)'
exit 0
