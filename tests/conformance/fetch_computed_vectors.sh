#!/usr/bin/env bash
# Records the computed vectors of phase 3 (Task 7 fix round 1; review findings I1 and I3): runs
# tests/interop/py_rc6_computed_vectors.py with proto_db v2.0.0rc6 (the rc6 interop venv, tests/interop/env_rc6.sh;
# tests/interop/rc6_computed_modules importable, where the mirror modules res_model and res_label are) into a new
# directory under tests/conformance/out/computed-vectors (ignored by git), writes cases.sha256 beside cases.json,
# and copies both to tests/conformance/vectors-computed/. The answers are rc6's: res.Order's computed attributes
# read through resolution on two records, and aggregate folds whose terms include the String 'skip'; see the
# recorder's docstring. tests/unit/descriptor_resolution.st and tests/unit/expression_evaluate.st compare
# protoBaseST's.
#
# The recording is deterministic. When vectors-computed/ exists, the script records again and compares: the same
# bytes pass, different bytes fail and leave both copies; to replace the vectors, move the directory aside by hand
# and update the pins below. Nothing is removed.
#
# Pinned: 28 cases, cases.json SHA-256 4e121141dfa04ae02231944f8eece9641e35716c313f215a60378afe86e1b0ad.
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_computed_vectors: $*" >&2; exit 1; }
PINNED_CASES=28
PINNED_SHA256=4e121141dfa04ae02231944f8eece9641e35716c313f215a60378afe86e1b0ad
RECORDER="$REPO/tests/interop/py_rc6_computed_vectors.py"
MODULES="$REPO/tests/interop/rc6_computed_modules"

DEST="$HERE/vectors-computed"
STAGE="$HERE/out/computed-vectors/run-$$-$(date +%s%N)"
mkdir -p "$STAGE" || fail "cannot create $STAGE"
(cd "$STAGE" && PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6:$MODULES" "$PY_RC6" "$RECORDER" "$STAGE") >/dev/null \
    || fail "py_rc6_computed_vectors.py failed"
(cd "$STAGE" && sha256sum cases.json > cases.sha256) || fail "cannot write cases.sha256"
count="$(python3 -I -c 'import json, sys; print(len(json.load(open(sys.argv[1]))))' "$STAGE/cases.json")"
digest="$(cut -c1-64 "$STAGE/cases.sha256")"
[[ "$count" == "$PINNED_CASES" && "$digest" == "$PINNED_SHA256" ]] \
    || fail "recorded $count cases, digest $digest; pinned $PINNED_CASES, $PINNED_SHA256 (left in $STAGE)"
if [[ -e "$DEST" ]]; then
    cmp -s "$STAGE/cases.json" "$DEST/cases.json" && cmp -s "$STAGE/cases.sha256" "$DEST/cases.sha256" \
        || fail "$DEST differs from a new recording (left in $STAGE); move it aside by hand to replace it"
    (cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "$DEST does not match its cases.sha256"
    echo "computed vectors: $count cases (unchanged, recorded again in $STAGE)"
    exit 0
fi
mkdir -p "$DEST" && cp -p "$STAGE/cases.json" "$STAGE/cases.sha256" "$DEST/" || fail "cannot copy to $DEST"
(cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "the copy in $DEST does not match its cases.sha256"
echo "computed vectors: $count cases"
