#!/usr/bin/env bash
# The summary of proto_db v2.0.0rc6's concurrency scenarios across runtimes (phase 4, Task 18; rc6 spec R60 and
# R61; concurrency_scenarios_crossed.sh --summary --parts 4). The runner runs it after the four parts
# (concurrency_scenarios_crossed_part<i>.sh: the file names sort so). It reads their results and fails on a missing,
# failed or stale part (one that ran other code than the current), on a scenario or role missing or reported twice,
# or on per-role counts other than the pinned ones (run 1, Python A and protoBaseST B: 92; run 2, protoBaseST A and
# Python B: 94; 6 roles excluded by P4-10); it prints them and, per unit class (the 14 kinds), the crossed scenarios
# that exercise it, and fails when a kind has none (R61). Run alone, before the parts, it fails: the parts are missing.
exec "$(dirname "${BASH_SOURCE[0]}")/concurrency_scenarios_crossed.sh" --summary --parts 4 "$@"
