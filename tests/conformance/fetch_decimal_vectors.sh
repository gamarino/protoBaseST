#!/usr/bin/env bash
# Records the Decimal vectors of phase 3 (plan docs/superpowers/plans/2026-12-20-phase3-semantic-read.md, Task 6;
# decision P3-1): runs tests/interop/py_rc6_decimal_vectors.py with proto_db v2.0.0rc6 (the rc6 interop venv,
# tests/interop/env_rc6.sh) into a new directory under tests/conformance/out/decimal-vectors (ignored by git),
# writes cases.sha256 beside cases.json, and copies both to tests/conformance/vectors-decimal/. The answers are
# Python's decimal module through rc6's own contexts (_EXACT and _DIVIDE of proto_db/semantic/expressions.py)
# and Python's default context: the hand-picked cases and the batch drawn with the pinned seed 20261220, 500
# cases per operation. See the recorder's docstring for the cases and their form.
#
# The recording is deterministic Python output (unlike the semantic corpus): when vectors-decimal/ exists, the
# script records again and compares; the same bytes pass, different bytes fail and leave both copies. To
# replace the vectors, move vectors-decimal/ aside by hand and update the pins below. Nothing is removed.
#
# Pinned: 2620 cases, cases.json SHA-256 e2b6ac05431ed8fa0155b9b91eca460a69a0c8f73084f30df3290e2cfa3e1232.
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_decimal_vectors: $*" >&2; exit 1; }
PINNED_CASES=2620
PINNED_SHA256=e2b6ac05431ed8fa0155b9b91eca460a69a0c8f73084f30df3290e2cfa3e1232
RECORDER="$REPO/tests/interop/py_rc6_decimal_vectors.py"

DEST="$HERE/vectors-decimal"
STAGE="$HERE/out/decimal-vectors/run-$$-$(date +%s%N)"
mkdir -p "$STAGE" || fail "cannot create $STAGE"
PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$RECORDER" "$STAGE" >/dev/null || fail "py_rc6_decimal_vectors.py failed"
(cd "$STAGE" && sha256sum cases.json > cases.sha256) || fail "cannot write cases.sha256"
count="$(python3 -I -c 'import json, sys; print(len(json.load(open(sys.argv[1]))))' "$STAGE/cases.json")"
digest="$(cut -c1-64 "$STAGE/cases.sha256")"
[[ "$count" == "$PINNED_CASES" && "$digest" == "$PINNED_SHA256" ]] \
    || fail "recorded $count cases, digest $digest; pinned $PINNED_CASES, $PINNED_SHA256 (left in $STAGE)"
if [[ -e "$DEST" ]]; then
    cmp -s "$STAGE/cases.json" "$DEST/cases.json" && cmp -s "$STAGE/cases.sha256" "$DEST/cases.sha256" \
        || fail "$DEST differs from a new recording (left in $STAGE); move it aside by hand to replace it"
    (cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "$DEST does not match its cases.sha256"
    echo "decimal vectors: $count cases (unchanged, recorded again in $STAGE)"
    exit 0
fi
mkdir -p "$DEST" && cp -p "$STAGE/cases.json" "$STAGE/cases.sha256" "$DEST/" || fail "cannot copy to $DEST"
(cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "the copy in $DEST does not match its cases.sha256"
echo "decimal vectors: $count cases"
