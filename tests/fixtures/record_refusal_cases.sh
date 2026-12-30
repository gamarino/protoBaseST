#!/usr/bin/env bash
# Records the refusal set of phase 5, Task 19 (tests/fixtures/refusal_cases.json) under proto_db v2.0.0rc6
# (tests/interop/py_rc6_refusal_cases.py: every step of the phase's write cases that rc6 refuses, its class, text
# and raise site) into a new mktemp -d directory under $WORK/scratch (or tests/interop/out, ignored by git), and
# compares: the recorded bytes must equal the committed set, hold PINNED_REFUSALS refusals and have the SHA-256
# PINNED_SHA256 (decision P5-3; tests/interop/semantic_refusals_crossed.sh pins them too). After a change to a case
# file, record over the set by hand (record_refusal_cases.sh --write) and update both pins. Nothing is removed.
# Prints 'ok: ...' or 'FAIL: ...'; exit 0, 1, or 77 without the rc6 venv. About 80 s.
# Not a test: the runner prunes tests/fixtures (tests/run_tests.sh), so it never runs this script.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
PINNED_REFUSALS=772
PINNED_SHA256=a211a46ff42352195b863145e7946263554c32357f1ac1a022a73bc12f2da262
fail() { echo "FAIL: $*"; exit 1; }
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
export PYTHONDONTWRITEBYTECODE=1
RC6_REPO="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
RC6_TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$REPO/tests/interop/setup_venv_rc6.sh")"
export RC6_REPO RC6_TAG_COMMIT
BASE="${WORK:+$WORK/scratch}"; BASE="${BASE:-$REPO/tests/interop/out}"
mkdir -p "$BASE" || fail "cannot create $BASE"
OUT="$(mktemp -d "$BASE/refusal-cases.XXXXXX")" || fail "cannot create a work directory"
# The refusal audit's own cases (refusal_audit_cases.json) are regenerated and pinned here first, as every other
# case file is by its record_*.sh (fix wave, ledger line 319).
PINNED_AUDIT_CASES=67
PINNED_AUDIT_SHA256=5f5aa80f91b361dd3e207c32d49726d69c6c0584698a62dfa4cdc3b2d54d692b
python3 -I "$HERE/refusal_audit_cases.py" "$OUT/refusal_audit_cases.json" > "$OUT/generate.log" 2>&1 \
    || fail "refusal_audit_cases.py exited $?: $(tail -n 3 "$OUT/generate.log")"
cmp -s "$OUT/refusal_audit_cases.json" "$HERE/refusal_audit_cases.json" \
    || fail "the regenerated audit cases differ from tests/fixtures/refusal_audit_cases.json (files in $OUT)"
audit_count="$(python3 -I -c 'import json, sys; print(len(json.load(open(sys.argv[1]))["cases"]))' "$OUT/refusal_audit_cases.json")"
audit_sha="$(sha256sum "$OUT/refusal_audit_cases.json" | cut -d' ' -f1)"
[[ "$audit_count" == "$PINNED_AUDIT_CASES" && "$audit_sha" == "$PINNED_AUDIT_SHA256" ]] \
    || fail "the audit cases hold $audit_count cases, SHA-256 $audit_sha, not the pinned $PINNED_AUDIT_CASES, $PINNED_AUDIT_SHA256"
PYTHONPATH="$PYTHONPATH_RC6:$REPO/tests/interop/rc6_entity_modules" "$PY_RC6" "$REPO/tests/interop/py_rc6_refusal_cases.py" \
    "$HERE" "$OUT/refusal_cases.json" > "$OUT/record.log" 2>&1 || fail "the recorder exited $?: $(tail -n 3 "$OUT/record.log")"
if [[ "${1:-}" == "--write" ]]; then
    cp "$OUT/refusal_cases.json" "$HERE/refusal_cases.json" || fail "cannot write tests/fixtures/refusal_cases.json"
fi
cmp -s "$OUT/refusal_cases.json" "$HERE/refusal_cases.json" \
    || fail "the recorded set differs from tests/fixtures/refusal_cases.json (files in $OUT)"
count="$(python3 -I -c 'import json, sys; print(len(json.load(open(sys.argv[1]))["refusals"]))' "$OUT/refusal_cases.json")"
sha="$(sha256sum "$OUT/refusal_cases.json" | cut -d' ' -f1)"
[[ "$count" == "$PINNED_REFUSALS" ]] || fail "$count refusals, not the pinned $PINNED_REFUSALS (SHA-256 $sha)"
[[ "$sha" == "$PINNED_SHA256" ]] || fail "SHA-256 $sha, not the pinned $PINNED_SHA256"
echo "ok: tests/fixtures/refusal_cases.json recorded byte for byte: $count refusals, SHA-256 $sha (files in $OUT)"
