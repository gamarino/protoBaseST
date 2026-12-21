#!/usr/bin/env bash
# Records the migration vectors of phase 3 (Task 10): takes rc6's tests/, docs/, examples/ and benchmarks/ with the
# extraction recipe (git archive of the pinned rc6 commit into a mktemp -d directory), and runs
# tests/interop/py_rc6_compose_vectors.py's migrations set with proto_db v2.0.0rc6 (the rc6 interop venv,
# tests/interop/env_rc6.sh) over the rc6 test functions the migrations checklist assigns to Task 10, listed in
# migration_tests.txt beside this script, one 'file::function' per line, and protoBaseST's own case in rc6's test style
# (tests/interop/rc6_migration_cases.py: the read-time-equals-backfill property over fixed examples, since hypothesis is
# not in the venv). The recorder runs each test and records every call it makes into
# proto_db/semantic/migrations.py's convert, applies, type_migrations, subject_type and is_retired, into
# statements.py's stored_migrations, into the session's _migrations and into the migrations key of the session's
# describe, with what rc6 answered, and every refusal its pytest.raises catches; see its docstring. A listed test that
# fails, or a call that raises an exception not of proto_db, fails the run.
# The vectors go to a new directory under tests/conformance/out/migration-vectors (ignored by git), cases.sha256 is
# written beside cases.json, and both are copied to tests/conformance/vectors-migrations/. tests/unit/
# migrations_read.st replays every call and compares protoBaseST's answers.
#
# The recording is deterministic (statement ids and entity cell names are numbered per test). When
# vectors-migrations/ exists, the script records again and compares: the same bytes pass, different bytes fail and
# leave both copies; to replace the vectors, move the directory aside by hand and update the pins below. Nothing is
# removed. Every listed test must pass under rc6, or the recording fails.
#
# Pinned: PINNED_CALLS calls, cases.json SHA-256 PINNED_SHA256 (below; tests/unit/migrations_read.st pins them too).
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_migration_vectors: $*" >&2; exit 1; }
PINNED_CALLS=455
PINNED_SHA256=402ee6ecdfe0f945ab026a9fd1d3aefbf3c345eac29d666966f7f8f0910169b6
RECORDER="$REPO/tests/interop/py_rc6_compose_vectors.py"
SRC="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$REPO/tests/interop/setup_venv_rc6.sh")"
[[ -d "$SRC" ]] || fail "proto_db repository not found: $SRC (set PROTOBASE_REPO)"
[[ -n "$TAG_COMMIT" ]] || fail "no TAG_COMMIT in setup_venv_rc6.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
git -C "$SRC" archive "$TAG_COMMIT" tests docs examples benchmarks | tar -x -C "$TMP" \
    || fail "cannot extract tests, docs, examples and benchmarks at $TAG_COMMIT"

DEST="$HERE/vectors-migrations"
STAGE="$HERE/out/migration-vectors/run-$$-$(date +%s%N)"
mkdir -p "$STAGE" || fail "cannot create $STAGE"
(cd "$TMP" && PYTHONHASHSEED=0 PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$RECORDER" "$TMP" \
        "$HERE/migration_tests.txt" "$STAGE" migrations) > "$STAGE/recorder.log" 2>&1 \
    || { cat "$STAGE/recorder.log"; fail "py_rc6_compose_vectors.py (migrations) failed"; }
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
    echo "migration vectors: $count calls (unchanged, recorded again in $STAGE)"
    exit 0
fi
mkdir -p "$DEST" && cp -p "$STAGE/cases.json" "$STAGE/cases.sha256" "$DEST/" || fail "cannot copy to $DEST"
(cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "the copy in $DEST does not match its cases.sha256"
echo "migration vectors: $count calls"
