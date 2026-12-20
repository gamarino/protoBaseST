#!/usr/bin/env bash
# Records the statement vectors of phase 3 (Task 9): takes rc6's tests/, docs/, examples/ and benchmarks/ with the
# extraction recipe (git archive of the pinned rc6 commit into a mktemp -d directory), and runs
# tests/interop/py_rc6_compose_vectors.py's statements set with proto_db v2.0.0rc6 (the rc6 interop venv,
# tests/interop/env_rc6.sh) over the rc6 test functions the statements and semantic checklists assign to Task 9,
# listed in statement_tests.txt beside this script, one 'file::function' per line, and protoBaseST's own cases in rc6's
# test style (tests/interop/rc6_statement_cases.py, lines 'interop/rc6_statement_cases.py::...': hidden labels and the
# migration operations no rc6 statement test composes). The recorder runs each test and
# records every call it makes into proto_db/semantic/statements.py's statement_items, check_supersessions,
# in_force, qualified_concepts, applicable, view, compose_statements and same_value, into compose.describe, and into
# the session's verified_queries, with what rc6 answered, and every refusal its pytest.raises catches; see its
# docstring. A listed test that fails, or a call that raises an exception not of proto_db, fails the run.
# The vectors go to a new directory under tests/conformance/out/statement-vectors (ignored by git), cases.sha256 is
# written beside cases.json, and both are copied to tests/conformance/vectors-statements/. tests/unit/
# statements_read.st replays every call and compares protoBaseST's answers.
#
# The recording is deterministic (statement ids and entity cell names are numbered per test). When
# vectors-statements/ exists, the script records again and compares: the same bytes pass, different bytes fail and
# leave both copies; to replace the vectors, move the directory aside by hand and update the pins below. Nothing is
# removed. Every listed test must pass under rc6, or the recording fails.
#
# Pinned: PINNED_CALLS calls, cases.json SHA-256 PINNED_SHA256 (below; tests/unit/statements_read.st pins them too).
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_statement_vectors: $*" >&2; exit 1; }
PINNED_CALLS=804
PINNED_SHA256=111828aa98ade85dda9f09fb4546ff2e3de25fe8fbc1cee1335663f0768eaf1d
RECORDER="$REPO/tests/interop/py_rc6_compose_vectors.py"
SRC="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$REPO/tests/interop/setup_venv_rc6.sh")"
[[ -d "$SRC" ]] || fail "proto_db repository not found: $SRC (set PROTOBASE_REPO)"
[[ -n "$TAG_COMMIT" ]] || fail "no TAG_COMMIT in setup_venv_rc6.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
git -C "$SRC" archive "$TAG_COMMIT" tests docs examples benchmarks | tar -x -C "$TMP" \
    || fail "cannot extract tests, docs, examples and benchmarks at $TAG_COMMIT"

DEST="$HERE/vectors-statements"
STAGE="$HERE/out/statement-vectors/run-$$-$(date +%s%N)"
mkdir -p "$STAGE" || fail "cannot create $STAGE"
(cd "$TMP" && PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$RECORDER" "$TMP" \
        "$HERE/statement_tests.txt" "$STAGE" statements) > "$STAGE/recorder.log" 2>&1 \
    || { cat "$STAGE/recorder.log"; fail "py_rc6_compose_vectors.py (statements) failed"; }
grep -q ', 0 not passed, 0 exceptions not of proto_db$' "$STAGE/recorder.log" \
    || { cat "$STAGE/recorder.log"; fail "a listed test did not pass, or raised an exception not of proto_db"; }
(cd "$STAGE" && sha256sum cases.json > cases.sha256) || fail "cannot write cases.sha256"
count="$(python3 -I -c 'import json, sys; print(len(json.load(open(sys.argv[1]))["calls"]))' "$STAGE/cases.json")"
digest="$(cut -c1-64 "$STAGE/cases.sha256")"
[[ "$count" == "$PINNED_CALLS" && "$digest" == "$PINNED_SHA256" ]] \
    || fail "recorded $count calls, digest $digest; pinned $PINNED_CALLS, $PINNED_SHA256 (left in $STAGE)"
if [[ -e "$DEST" ]]; then
    cmp -s "$STAGE/cases.json" "$DEST/cases.json" && cmp -s "$STAGE/cases.sha256" "$DEST/cases.sha256" \
        || fail "$DEST differs from a new recording (left in $STAGE); move it aside by hand to replace it"
    (cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "$DEST does not match its cases.sha256"
    echo "statement vectors: $count calls (unchanged, recorded again in $STAGE)"
    exit 0
fi
mkdir -p "$DEST" && cp -p "$STAGE/cases.json" "$STAGE/cases.sha256" "$DEST/" || fail "cannot copy to $DEST"
(cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "the copy in $DEST does not match its cases.sha256"
echo "statement vectors: $count calls"
