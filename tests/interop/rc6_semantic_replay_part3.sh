#!/usr/bin/env bash
# Part 3 of 5 of the semantic replay (rc6_semantic_replay.sh --part 3/5; decision P3-18): the whole replay is far
# over the runner's 600 s per test, so the runner runs it as five tests, each recording the corpus and replaying the
# spaces of its part (a partition of every space by construction). Extra options go to rc6_semantic_replay.sh.
exec "$(dirname "${BASH_SOURCE[0]}")/rc6_semantic_replay.sh" --part 3/5 "$@"
