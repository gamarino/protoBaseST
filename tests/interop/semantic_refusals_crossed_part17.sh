#!/usr/bin/env bash
# Part 17 of 20 of the crossed refusal run of phase 5 (Task 19; Review Focus 1; semantic_refusals_crossed.sh --part
# 17/20): the recorded refusal cases do not fit the runner's 600 s per test in one process, so the runner runs them as
# twenty parts, a partition of the recorded cases by construction (each part about 200 s alone; sixteen until the
# fix wave, final review F4, when parts ran up to about 270 s).
exec "$(dirname "${BASH_SOURCE[0]}")/semantic_refusals_crossed.sh" --part 17/20
