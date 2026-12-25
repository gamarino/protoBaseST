#!/usr/bin/env bash
# Part 1 of 4 of proto_db v2.0.0rc6's concurrency scenarios across runtimes in both roles (phase 4, Task 18;
# concurrency_scenarios_crossed.sh --part 1/4): the 192 crossed runs do not fit the runner's 600 s per test in one
# process, so the runner runs them as four parts, then concurrency_scenarios_crossed_summary.sh, which reads the
# four parts' results and fails on a missing, failed or stale one. Extra options go to the harness.
exec "$(dirname "${BASH_SOURCE[0]}")/concurrency_scenarios_crossed.sh" --part 1/4 "$@"
