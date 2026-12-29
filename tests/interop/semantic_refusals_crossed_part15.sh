#!/usr/bin/env bash
# Part 15 of 16 of the crossed refusal run of phase 5 (Task 19; Review Focus 1; semantic_refusals_crossed.sh --part
# 15/16): the recorded refusal cases do not fit the runner's 600 s per test in one process, so the runner runs them as
# sixteen parts, a partition of the recorded cases by construction (each part about 250 s).
exec "$(dirname "${BASH_SOURCE[0]}")/semantic_refusals_crossed.sh" --part 15/16
