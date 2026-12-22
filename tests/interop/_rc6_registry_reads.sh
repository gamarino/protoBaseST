#!/usr/bin/env bash
# Helper of tests/unit/registry_method_reads.st (phase 3, final fix wave; a helper: the runner never runs files
# whose name starts with "_").
#
#   _rc6_registry_reads.sh OUT   extracts rc6's tests/ and docs/ at the pinned commit into OUT/rc6 and runs
#                                py_rc6_registry_reads.py, which writes the space OUT/out/space, OUT/out/cells.json
#                                and OUT/out/answers.jsonl, pinned below by line count and SHA-256
#
# The recording is deterministic (its lines name no cell). A change of rc6, of the venv or of the recorder changes
# the count or the digest, and the recording stops here; update the pins only after reading why it changed. Exits
# 0 when the recording holds, 1 otherwise, and 77 without the rc6 venv (env_rc6.sh). Takes a few seconds.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
SRC="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$HERE/setup_venv_rc6.sh")"
PINNED_LINES=19
PINNED_SHA256=20b14156e811692d319f8f5539a7937f0e2198e9f94ba0d66ab3e09146f15e76
fail() { echo "FAIL: $*"; exit 1; }

OUT="${1:-}"
[[ -n "$OUT" && -d "$OUT" ]] || fail "usage: _rc6_registry_reads.sh OUT (OUT an existing directory)"
[[ -d "$SRC" ]] || fail "proto_db repository not found: $SRC (set PROTOBASE_REPO)"
[[ -n "$TAG_COMMIT" ]] || fail "no TAG_COMMIT in setup_venv_rc6.sh"
mkdir -p "$OUT/rc6" "$OUT/out"
git -C "$SRC" archive "$TAG_COMMIT" tests docs examples | tar -x -C "$OUT/rc6" \
    || fail "cannot extract tests, docs and examples at $TAG_COMMIT"
(cd "$OUT/out" && PYTHONHASHSEED=0 PYTHONDONTWRITEBYTECODE=1 \
    PYTHONPATH="$PYTHONPATH_RC6:$OUT/rc6:$HERE/rc6_computed_modules" "$PY_RC6" \
    "$HERE/py_rc6_registry_reads.py" "$OUT/rc6" "$OUT/out") > "$OUT/py.log" 2>&1 \
    || { cat "$OUT/py.log"; fail "py_rc6_registry_reads.py failed"; }
lines="$(wc -l < "$OUT/out/answers.jsonl")"
digest="$(sha256sum "$OUT/out/answers.jsonl" | cut -d' ' -f1)"
[[ "$lines" == "$PINNED_LINES" ]] || fail "answers.jsonl holds $lines lines, pinned $PINNED_LINES"
[[ "$digest" == "$PINNED_SHA256" ]] || fail "answers.jsonl's SHA-256 is $digest, pinned $PINNED_SHA256"
cat "$OUT/py.log"
