#!/usr/bin/env bash
# Records the method-answer vectors of phase 2 (Task 11, fix rounds 1 and 2; decision P2-22): runs
# tests/interop/py_rc6_method_answer_vectors.py with proto_db v2.0.0rc6 (the rc6 interop venv,
# tests/interop/env_rc6.sh; the archive's examples/tutorial and docs/kit/semantic importable, where the erp_* and
# acme_* modules are) into a new
# directory under tests/conformance/out/method-answer-vectors (ignored by git), writes cases.sha256 beside
# cases.json, and copies both to tests/conformance/vectors-method-answers/. The answers are rc6's: erp_labels'
# label and erp_model's intent move_to called on records parented by erp.Opportunity, acme_sales' intents confirm
# and add_line on records parented by acme.sales.Order, well-formed and with bind errors (Task 12, fix round 1),
# erp_crm's label, which reads the computed expected (phase 3, Task 7), and
# Python's str() of one value per pyStr case (Task 11, fix round 2); see the recorder's docstring.
# tests/conformance/rc6_method_answers.st compares protoBaseST's.
#
# The recording is deterministic. When vectors-method-answers/ exists, the script records again and compares: the
# same bytes pass, different bytes fail and leave both copies; to replace the vectors, move the directory aside by
# hand and update the pins below. Nothing is removed.
#
# Pinned: 101 cases, cases.json SHA-256 c97c6d3cce529185b181e85322aa1ffd326d5d9edd432ed93c15249e91d1f9f1.
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_method_answer_vectors: $*" >&2; exit 1; }
PINNED_CASES=101
PINNED_SHA256=c97c6d3cce529185b181e85322aa1ffd326d5d9edd432ed93c15249e91d1f9f1
RECORDER="$REPO/tests/interop/py_rc6_method_answer_vectors.py"
ARCHIVE="$REPO/tests/interop/.venv-rc6/protobase"

DEST="$HERE/vectors-method-answers"
STAGE="$HERE/out/method-answer-vectors/run-$$-$(date +%s%N)"
mkdir -p "$STAGE" || fail "cannot create $STAGE"
(cd "$STAGE" && PYTHONPATH="$PYTHONPATH_RC6:$ARCHIVE/examples/tutorial:$ARCHIVE/docs/kit/semantic" "$PY_RC6" "$RECORDER" "$STAGE") >/dev/null \
    || fail "py_rc6_method_answer_vectors.py failed"
(cd "$STAGE" && sha256sum cases.json > cases.sha256) || fail "cannot write cases.sha256"
count="$(python3 -I -c 'import json, sys; print(len(json.load(open(sys.argv[1]))))' "$STAGE/cases.json")"
digest="$(cut -c1-64 "$STAGE/cases.sha256")"
[[ "$count" == "$PINNED_CASES" && "$digest" == "$PINNED_SHA256" ]] \
    || fail "recorded $count cases, digest $digest; pinned $PINNED_CASES, $PINNED_SHA256 (left in $STAGE)"
if [[ -e "$DEST" ]]; then
    cmp -s "$STAGE/cases.json" "$DEST/cases.json" && cmp -s "$STAGE/cases.sha256" "$DEST/cases.sha256" \
        || fail "$DEST differs from a new recording (left in $STAGE); move it aside by hand to replace it"
    (cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "$DEST does not match its cases.sha256"
    echo "method answer vectors: $count cases (unchanged, recorded again in $STAGE)"
    exit 0
fi
mkdir -p "$DEST" && cp -p "$STAGE/cases.json" "$STAGE/cases.sha256" "$DEST/" || fail "cannot copy to $DEST"
(cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "the copy in $DEST does not match its cases.sha256"
echo "method answer vectors: $count cases"
