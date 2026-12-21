#!/usr/bin/env bash
# Part 1 of 5 of the full semantic replay (rc6_semantic_replay.sh --part 1/5; decisions P3-18 and P3-26): the full
# replay is far over the runner's 600 s per test, so the runner runs it as five tests, each recording the corpus and
# replaying the spaces of its part (a partition of every space by construction), with the full replay's count checks.
# Extra options go to rc6_semantic_replay.sh.
exec "$(dirname "${BASH_SOURCE[0]}")/rc6_semantic_replay.sh" --part 1/5 "$@"
