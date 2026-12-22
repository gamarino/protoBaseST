#!/usr/bin/env bash
# The step-6 acceptance of the rc6 handoff (docs/kit/semantic/protoBaseST-handoff.md :100-136 at v2.0.0rc6; plan
# phase 3, Task 18; Review Focus 5), in the handoff's order:
#
#   1. builds the demo's database with rc6 (python docs/kit/semantic/semantic_demo.py --workdir DIR, the kit of the
#      venv archive), under one mktemp -d;
#   2. runs tools/step6.sh on it: protoBaseST's step-6 output (st-step6.json) and canonical form
#      (st-canonical.msgpack);
#   3. extracts rc6's tests/ at the pinned commit with the extraction recipe (pre-flight F12: git archive into the
#      same mktemp -d; docs/kit is extracted beside it, because the test file loads the demo from
#      <its repository root>/docs/kit/semantic/semantic_demo.py) and runs rc6's own
#      tests/conformance/test_catalog_cross_language.py with pytest (pinned by setup_venv_rc6.sh), with
#      PROTODB_ST_STEP6_DB, PROTODB_ST_STEP6_OUTPUT and PROTODB_ST_CANONICAL set, PYTHONDONTWRITEBYTECODE=1,
#      -p no:cacheprovider, --basetemp and --rootdir under the extraction: all 11 tests must pass (none skipped:
#      the two cross-language tests skip only without those variables);
#   4. runs the demo again with PROTOBASEST_STEP6_CMD=tools/step6.sh (absolute: the demo runs it from the kit's
#      repository root), which compares protoBaseST's output with Python's and stops on a difference.
#
# Nothing runs from the ProtoBase checkout, which stays read only (it is read with git archive only). Exits 0 when
# every step holds, 1 otherwise, and 77 without the rc6 venv (env_rc6.sh). Environment: PROTOST (default protost),
# PROTOBASE_REPO (default ../ProtoBase).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
SRC="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$HERE/setup_venv_rc6.sh")"
KIT="$HERE/.venv-rc6/protobase/docs/kit/semantic"
fail() { echo "FAIL: $*"; exit 1; }
semantic_check() { :; }   # names a ported check of tests/unit/semantic_checklist.tsv

[[ -d "$SRC" ]] || fail "proto_db repository not found: $SRC (set PROTOBASE_REPO)"
if ! "$PY_RC6" -c "import pytest" 2>/dev/null; then
    echo "SKIP: the rc6 venv has no pytest (run tests/interop/setup_venv_rc6.sh)"; exit 77
fi
WORK="$(mktemp -d)"
trap 'rm -r -- "$WORK"' EXIT
export PYTHONDONTWRITEBYTECODE=1

# 1. The demo's database (steps 1 to 5, step 6 external).
PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$KIT/semantic_demo.py" --workdir "$WORK/demo" > "$WORK/demo.log" 2>&1 \
    || { cat "$WORK/demo.log"; fail "the rc6 demo did not build its database"; }
grep -q "external" "$WORK/demo.log" || { cat "$WORK/demo.log"; fail "the rc6 demo did not reach its step 6"; }

# 2. protoBaseST's step-6 output.
"$REPO/tools/step6.sh" --path "$WORK/demo/space" --database acme --out "$WORK/st-step6.json" \
    --canonical "$WORK/st-canonical.msgpack" > "$WORK/st.log" 2>&1 \
    || { cat "$WORK/st.log"; fail "tools/step6.sh failed"; }

# 3. rc6's cross-language tests over that output (the extraction recipe).
RC6_TESTS="$WORK/rc6"
mkdir -p "$RC6_TESTS"
git -C "$SRC" archive "$TAG_COMMIT" tests docs/kit | tar -x -C "$RC6_TESTS" \
    || fail "cannot extract tests and docs/kit at $TAG_COMMIT"
(cd "$RC6_TESTS" && PROTODB_ST_STEP6_DB="$WORK/demo/space" PROTODB_ST_STEP6_OUTPUT="$WORK/st-step6.json" \
    PROTODB_ST_CANONICAL="$WORK/st-canonical.msgpack" PYTHONPATH="$PYTHONPATH_RC6" \
    "$PY_RC6" -m pytest -p no:cacheprovider --basetemp "$RC6_TESTS/pytest" --rootdir "$RC6_TESTS" -rA \
    "$RC6_TESTS/tests/conformance/test_catalog_cross_language.py") > "$WORK/pytest.log" 2>&1
status=$?
tail -n 20 "$WORK/pytest.log"
[[ $status -eq 0 ]] || fail "rc6's test_catalog_cross_language.py failed over protoBaseST's step-6 output"
passed="$(grep -cE '^PASSED ' "$WORK/pytest.log")"
skipped="$(grep -cE '^SKIPPED ' "$WORK/pytest.log")"
[[ "$passed" == 11 && "$skipped" == 0 ]] || fail "rc6's cross-language file: $passed passed, $skipped skipped (11 and 0 expected)"
semantic_check 'rc6 test_catalog_cross_language.py: its 11 tests pass over the step-6 output of protoBaseST'

# 4. The demo's step 6 running protoBaseST's command.
PROTOBASEST_STEP6_CMD="$REPO/tools/step6.sh" PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$KIT/semantic_demo.py" \
    --workdir "$WORK/demo2" > "$WORK/demo2.log" 2>&1 \
    || { cat "$WORK/demo2.log"; fail "the rc6 demo's step 6 failed over protoBaseST's command"; }
grep -q "protoBaseST's step-6 output equals the expected output" "$WORK/demo2.log" \
    || { cat "$WORK/demo2.log"; fail "the rc6 demo did not compare protoBaseST's step-6 output"; }
grep -E "every check passed" "$WORK/demo2.log"
echo "rc6 step 6 ok: 11 cross-language tests passed, the demo's step 6 equal"
