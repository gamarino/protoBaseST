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
PINNED_REFUSALS=750
PINNED_SHA256=b8ec2923b45d6d83e27163ea5cac8b04e929d9791e14d1fc92c73ab0bcc59ddd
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
