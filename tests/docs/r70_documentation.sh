#!/usr/bin/env bash
# Rule R70 of proto_db's precondition specification (v2.0.0rc6,
# docs/superpowers/specs/2026-11-24-precondition-concurrency-model-design.md, "Documentation additions"):
# the model's documentation must also cover six things. The concept page docs/concepts/08-preconditions.md
# carries them, and this guard fails when one of the six goes missing from it:
#   1. identifiers generated without a shared counter (a UUID);
#   2. the "verify reference" pattern beside "verify and add";
#   3. reading from a snapshot as the deliberate escape (the analogue of READ COMMITTED);
#   4. a block given to run: may run several times, so external effects go after the commit;
#   5. lock cells carrying an owner and an expiry;
#   6. any future storage compaction must keep the base of every open transaction readable.
# Each item is a pair of texts that must both occur in the page (case ignored). Mapped by
# tests/conformance/precondition_rules.tsv (R70, phase 4 Task 24).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PAGE="$HERE/../../docs/concepts/08-preconditions.md"
[[ -f "$PAGE" ]] || { echo "FAIL: no $PAGE"; exit 1; }
bad=0
item() {  # item <n> <what> <text> <text>
    if grep -qiF -- "$3" "$PAGE" && grep -qiF -- "$4" "$PAGE"; then
        echo "ok: R70 item $1: $2"
    else
        echo "FAIL: R70 item $1 ($2): the concept page lacks \"$3\" or \"$4\""; bad=1
    fi
}
item 1 "identifiers without a shared counter" "Identifiers without a shared counter" "UUID"
item 2 "verify reference beside verify and add" "Verify a reference" "Verify and add"
item 3 "the snapshot as the escape" "The snapshot is the escape" "READ COMMITTED"
item 4 "a run: block may run several times" "may run several times" "after it returns"
item 5 "lock cells with an owner and an expiry" "**owner**" "**expiry**"
item 6 "compaction keeps every open base readable" "compaction" "base of every open transaction"
exit $bad
