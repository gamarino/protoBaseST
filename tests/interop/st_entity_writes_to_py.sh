#!/usr/bin/env bash
# Entity writes both ways (plan phase 5, Task 9; decision P5-32): protoBaseST makes the writes of the task scenario
# task9_entity_writes (tests/interop/rc6_entity_modules/task9_scenario.py: create, update, link and unlink over
# ew_base, five refused writes, ew_late's maintained aggregates added to entities that exist
# and seeded by the first write that moves them, thirteen reads) through its semantic session (the writer of _st_semantic_scenario.st),
# and st_semantic_to_py.sh checks the space from the Python side against proto_db v2.0.0rc6's recording of the same
# scenario: check 1, rc6's verifier, the dumps, and the dump of the space rc6 wrote (ids mapped); check 2, rc6's
# sweeps answered by protoBaseST and the recorded ones, protoBaseST's own answers to the scenario's reads and its
# refusals of the five refused writes, with rc6's classes and texts (ids mapped); check 3, the catalog recomposed.
# Every check must pass, and the own answers and refusals must be among them. ew_base is imported by rc6 from
# tests/interop/rc6_entity_modules (PYTHONPATH). Needs the rc6 venv (env_rc6.sh): exit 77 without it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export PYTHONPATH="$HERE/rc6_entity_modules${PYTHONPATH:+:$PYTHONPATH}"
out="$("$HERE/st_semantic_to_py.sh" "$HERE/_st_semantic_scenario.st" task9_entity_writes 2>&1)"
status=$?
echo "$out"
[[ $status -eq 0 ]] || { echo "FAIL: st_semantic_to_py.sh task9_entity_writes exited $status"; exit 1; }
grep -q "^ok: check 2 mem-0: protoBaseST's own answers to the scenario's 13 calls equal the recording's" <<< "$out" \
    || { echo "FAIL: the own answers were not compared"; exit 1; }
grep -q "^ok: check 2 refusals: protoBaseST refuses the scenario's 5 refused writes with rc6's classes and texts" <<< "$out" \
    || { echo "FAIL: the own refusals were not compared"; exit 1; }
echo "st entity writes ok"
