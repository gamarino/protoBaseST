#!/usr/bin/env bash
# Records the composition vectors of phase 3 (Task 8): takes rc6's tests/, docs/, examples/ and benchmarks/ with the extraction
# recipe (git archive of the pinned rc6 commit into a mktemp -d directory), and runs tests/interop/
# py_rc6_compose_vectors.py with proto_db v2.0.0rc6 (the rc6 interop venv, tests/interop/env_rc6.sh) over the rc6
# test functions the semantic and declarations checklists assign to Task 8, and protoBaseST's own cases in rc6's
# test style (tests/interop/rc6_compose_cases.py, lines 'interop/...'), listed in compose_tests.txt beside this
# script, one 'file::function' per line. The recorder runs each test and records every call it makes into the
# composition and what rc6 answered (compose_modules, check_enforceable, check_model, canonical_form, describe,
# describe_enumeration, linearization, subtypes, is_a, index_paths), and every refusal its pytest.raises catches;
# see its docstring. A listed test that fails, or a call that raises an exception not of proto_db, fails the run.
# The vectors go to a new directory under tests/conformance/out/compose-vectors (ignored by git), cases.sha256 is
# written beside cases.json, and both are copied to tests/conformance/vectors-compose/. tests/unit/catalog_model.st replays every call and
# compares protoBaseST's answers; tests/unit/catalog_declarations.st compares its refusals with the recorded ones.
#
# The recording is deterministic. When vectors-compose/ exists, the script records again and compares: the same bytes
# pass, different bytes fail and leave both copies; to replace the vectors, move the directory aside by hand and
# update the pins below. Nothing is removed. Every listed test must pass under rc6, or the recording fails.
#
# Pinned: 1270 calls, cases.json SHA-256 558aec2d... (PINNED_CALLS and PINNED_SHA256 below).
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_compose_vectors: $*" >&2; exit 1; }
PINNED_CALLS=1270
PINNED_SHA256=558aec2d63ae0f50f5010d114ce32e8627d26f9424c1ae0e118483fd920d89a1
RECORDER="$REPO/tests/interop/py_rc6_compose_vectors.py"
SRC="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$REPO/tests/interop/setup_venv_rc6.sh")"
[[ -d "$SRC" ]] || fail "proto_db repository not found: $SRC (set PROTOBASE_REPO)"
[[ -n "$TAG_COMMIT" ]] || fail "no TAG_COMMIT in setup_venv_rc6.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
git -C "$SRC" archive "$TAG_COMMIT" tests docs examples benchmarks | tar -x -C "$TMP" \
    || fail "cannot extract tests, docs, examples and benchmarks at $TAG_COMMIT"

DEST="$HERE/vectors-compose"
STAGE="$HERE/out/compose-vectors/run-$$-$(date +%s%N)"
mkdir -p "$STAGE" || fail "cannot create $STAGE"
(cd "$TMP" && PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$RECORDER" "$TMP" \
        "$HERE/compose_tests.txt" "$STAGE") > "$STAGE/recorder.log" 2>&1 \
    || { cat "$STAGE/recorder.log"; fail "py_rc6_compose_vectors.py failed"; }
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
    echo "compose vectors: $count calls (unchanged, recorded again in $STAGE)"
    exit 0
fi
mkdir -p "$DEST" && cp -p "$STAGE/cases.json" "$STAGE/cases.sha256" "$DEST/" || fail "cannot copy to $DEST"
(cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "the copy in $DEST does not match its cases.sha256"
echo "compose vectors: $count calls"
