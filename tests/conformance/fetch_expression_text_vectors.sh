#!/usr/bin/env bash
# Records the expression text vectors of phase 2 (plan docs/superpowers/plans/2026-12-19-phase2-registry-read.md,
# Task 9b): runs tests/interop/py_rc6_expression_text_vectors.py with proto_db v2.0.0rc6 (the rc6 interop venv,
# tests/interop/env_rc6.sh) into a new directory under tests/conformance/out/expression-text-vectors (ignored by
# git), writes cases.sha256 beside cases.json, and copies both to tests/conformance/vectors-expression-text/.
# proto_db ships no expression text vectors at the tag, so these answers (parse, check_ast, dependencies and
# invariant_name) are recorded from Python itself; the recorder reads the corpus modules and the tests at the tag
# from the protoBase checkout (PROTOBASE_REPO, default ../ProtoBase), which it needs. See the recorder's
# docstring for the cases and their conventions.
#
# The recording is deterministic. When vectors-expression-text/ exists, the script records again and compares:
# the same bytes pass (the check that the recording is reproducible), different bytes fail and leave both
# copies; to replace the vectors, move vectors-expression-text/ aside by hand and update the pins below. Nothing
# is removed.
#
# Pinned: 251 cases, cases.json SHA-256 522155b604e3449e6652610c9cd01c81a6b6e63aae24e7387548d4dd5a95ce1a.
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_expression_text_vectors: $*" >&2; exit 1; }
PINNED_CASES=251
PINNED_SHA256=522155b604e3449e6652610c9cd01c81a6b6e63aae24e7387548d4dd5a95ce1a
RECORDER="$REPO/tests/interop/py_rc6_expression_text_vectors.py"

export PROTOBASE_REPO="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
git -C "$PROTOBASE_REPO" rev-parse -q --verify refs/tags/v2.0.0rc6 >/dev/null 2>&1 \
    || fail "no protoBase checkout holding v2.0.0rc6 at $PROTOBASE_REPO: the recorder reads the sources at the tag"

DEST="$HERE/vectors-expression-text"
STAGE="$HERE/out/expression-text-vectors/run-$$-$(date +%s%N)"
mkdir -p "$STAGE" || fail "cannot create $STAGE"
PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$RECORDER" "$STAGE" >/dev/null || fail "py_rc6_expression_text_vectors.py failed"
(cd "$STAGE" && sha256sum cases.json > cases.sha256) || fail "cannot write cases.sha256"
count="$(python3 -I -c 'import json, sys; print(len(json.load(open(sys.argv[1]))))' "$STAGE/cases.json")"
digest="$(cut -c1-64 "$STAGE/cases.sha256")"
[[ "$count" == "$PINNED_CASES" && "$digest" == "$PINNED_SHA256" ]] \
    || fail "recorded $count cases, digest $digest; pinned $PINNED_CASES, $PINNED_SHA256 (left in $STAGE)"
if [[ -e "$DEST" ]]; then
    cmp -s "$STAGE/cases.json" "$DEST/cases.json" && cmp -s "$STAGE/cases.sha256" "$DEST/cases.sha256" \
        || fail "$DEST differs from a new recording (left in $STAGE); move it aside by hand to replace it"
    (cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "$DEST does not match its cases.sha256"
    echo "expression text vectors: $count cases (unchanged, recorded again in $STAGE)"
    exit 0
fi
mkdir -p "$DEST" && cp -p "$STAGE/cases.json" "$STAGE/cases.sha256" "$DEST/" || fail "cannot copy to $DEST"
(cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "the copy in $DEST does not match its cases.sha256"
echo "expression text vectors: $count cases"
