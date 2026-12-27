#!/usr/bin/env bash
# Intents and invariants both ways (plan phase 5, Task 11; decisions P5-37, P5-38): protoBaseST makes the writes of
# the task scenario task11_intents_and_invariants (tests/interop/rc6_entity_modules/task11_scenario.py over the
# semantic kit's acme_sales: add_line and confirm run through a version and through invoke:on:with:, the credit
# invariant at the operation, the requires of confirm, a missing operand, the version binding of a line's product, a
# cancelled order leaving the customer's aggregate; five refused writes; eight reads) through its semantic session
# (the writer of _st_semantic_scenario.st), and st_semantic_to_py.sh checks the space from the Python side against
# proto_db v2.0.0rc6's recording of the same scenario: check 1, rc6's verifier, the dumps, and the dump of the space
# rc6 wrote (ids mapped); check 2, rc6's sweeps answered by protoBaseST and the recorded ones, protoBaseST's own
# answers to the scenario's reads and its refusals of the five refused writes, with rc6's classes and texts (ids
# mapped); check 3, the catalog recomposed. Every check must pass, and the own answers and refusals must be among
# them. acme_sales is imported by rc6 from the rc6 archive's docs/kit/semantic. Needs the rc6 venv (env_rc6.sh):
# exit 77 without it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export PYTHONPATH="$HERE/rc6_entity_modules${PYTHONPATH:+:$PYTHONPATH}"
out="$("$HERE/st_semantic_to_py.sh" "$HERE/_st_semantic_scenario.st" task11_intents_and_invariants 2>&1)"
status=$?
echo "$out"
[[ $status -eq 0 ]] || { echo "FAIL: st_semantic_to_py.sh task11_intents_and_invariants exited $status"; exit 1; }
grep -q "^ok: check 2 mem-0: protoBaseST's own answers to the scenario's 8 calls equal the recording's" <<< "$out" \
    || { echo "FAIL: the own answers were not compared"; exit 1; }
grep -q "^ok: check 2 refusals: protoBaseST refuses the scenario's 5 refused writes with rc6's classes and texts" <<< "$out" \
    || { echo "FAIL: the own refusals were not compared"; exit 1; }
echo "st intent writes ok"
