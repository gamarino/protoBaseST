#!/usr/bin/env bash
# concurrency_scenarios.st in the group mode (phase 4, Task 10; rc6 tests/support/modes.py): every round holds
# a filler commit first (GroupModeSpace, _scenario_ops.st), so every commit of a scenario is the second entry
# of its round and is validated by the diff R0 -> R1 (R65), with the delta verification on; the run fails when
# a commit of a scenario was not. The pending rows are the 'group' rows of concurrency_scenarios_pending.tsv.
# Passes with exit 0 when the last line is the pinned summary; exits 1 otherwise.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROTOST="${PROTOST:-protost}"
export STPATH="$HERE/../../src:$HERE${STPATH:+:$STPATH}"
cd "$HERE" || exit 1
want="concurrency scenarios group: ran 91, pending 12, n/a 5 of 96"
out="$("$PROTOST" --print-last concurrency_scenarios.st --mode group </dev/null 2>&1)"
status=$?
last="$(printf '%s\n' "$out" | tail -n 1)"
if [[ $status -ne 0 || "$last" != "$want" ]]; then
    printf '%s\n' "$out" | tail -n 40
    echo "FAIL: expected [$want], got exit=$status last=[$last]"
    exit 1
fi
exit 0
