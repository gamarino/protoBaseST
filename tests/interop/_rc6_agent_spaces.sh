#!/usr/bin/env bash
# The rc6 half of tests/unit/agent_fail_closed.st (plan phase 3, Task 18 fix round 1); never run as a test on its
# own (the runner skips files starting with '_').
#
#   _rc6_agent_spaces.sh record OUT    extracts rc6's tests/ at the pinned commit into OUT/rc6 (the extraction
#                                      recipe), runs py_rc6_agent_spaces.py with the rc6 venv, which builds the
#                                      stores of the fail-closed, audit, relationship-rule and raw-engine cases over
#                                      FileStorages under OUT/spaces and records rc6's answer to each call those
#                                      tests make in catalog mode (OUT/requests.jsonl, expected.jsonl, labels.txt,
#                                      calls.txt), and checks OUT/pinned.jsonl against the pin: its line count and
#                                      its SHA-256.
#   _rc6_agent_spaces.sh compare OUT   compares OUT/actual.jsonl with OUT/expected.jsonl through
#                                      compare_semantic.py --strict (refusal texts through rc6_refusal_texts.tsv)
#
# A change of rc6, of the venv or of the builder changes the count or the digest, and the recording stops here;
# update the pins only after reading why it changed. Exits 0 when everything holds, 1 otherwise, and 77 without the
# rc6 venv (env_rc6.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
SRC="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$HERE/setup_venv_rc6.sh")"
PINNED_CALLS=33
PINNED_SHA256=042a57dfede631dd3464f54aee7fa32eedfb265df4c1874bd1332030e5eb94c5
fail() { echo "FAIL: $*"; exit 1; }

MODE="${1:-}"
OUT="${2:-}"
[[ -n "$OUT" && -d "$OUT" ]] || fail "usage: _rc6_agent_spaces.sh record|compare OUT (OUT an existing directory)"
case "$MODE" in
record)
    [[ -d "$SRC" ]] || fail "proto_db repository not found: $SRC (set PROTOBASE_REPO)"
    [[ -n "$TAG_COMMIT" ]] || fail "no TAG_COMMIT in setup_venv_rc6.sh"
    mkdir -p "$OUT/rc6" "$OUT/run"
    git -C "$SRC" archive "$TAG_COMMIT" tests | tar -x -C "$OUT/rc6" || fail "cannot extract tests at $TAG_COMMIT"
    (cd "$OUT/run" && PYTHONHASHSEED=0 PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" \
        "$HERE/py_rc6_agent_spaces.py" "$OUT/rc6" "$OUT") > "$OUT/py.log" 2>&1 \
        || { cat "$OUT/py.log"; fail "py_rc6_agent_spaces.py failed"; }
    lines="$(wc -l < "$OUT/pinned.jsonl")"; lines="${lines// /}"
    digest="$(sha256sum "$OUT/pinned.jsonl" | cut -d' ' -f1)"
    tail -n 1 "$OUT/py.log"
    [[ "$lines" == "$PINNED_CALLS" ]] || fail "pinned.jsonl holds $lines lines, pinned $PINNED_CALLS"
    [[ "$digest" == "$PINNED_SHA256" ]] || fail "pinned.jsonl's SHA-256 is $digest, pinned $PINNED_SHA256"
    ;;
compare)
    "$PY_RC6" -I "$HERE/compare_semantic.py" "$OUT/expected.jsonl" "$OUT/actual.jsonl" --strict \
        --labels "$OUT/labels.txt" --calls "$OUT/calls.txt" || exit 1
    ;;
*)
    fail "usage: _rc6_agent_spaces.sh record|compare OUT"
    ;;
esac
