#!/usr/bin/env bash
# The rc6 half of tests/unit/entity_read_fields.st and entity_read_roles.st (plan phase 3, Tasks 12a and 12b); never
# run as a test on its own (the runner skips files starting with '_').
#
#   _rc6_entity_reads.sh record OUT [SET]
#                                      extracts rc6's tests/, docs/ and examples/ at the pinned commit (the extraction
#                                      recipe: git archive into OUT/rc6), runs py_rc6_entity_reads.py with the rc6
#                                      venv, which runs rc6's own test functions of the Task 12a rows (SET fields, the
#                                      default), of the Task 12b rows (SET roles) or of the Task 13 rows (SET lineage:
#                                      valid time, lineage and relationship identity) and records every entity
#                                      read they make (OUT/out/run.json, OUT/out/calls.json, and the spaces under
#                                      OUT/out/spaces), and checks the recording against the set's pin: the count of
#                                      calls.json's lines and its SHA-256. It then writes OUT/requests.jsonl (one
#                                      read per line: fn, space, database, ref, valid_at (the session's date, when it
#                                      has one), and cell, steps (a path, when not empty) and name, role, version or
#                                      item, or type_name),
#                                      OUT/expected.jsonl (rc6's outcome of each, {answer} or {refusal}) and
#                                      OUT/labels.txt (the test and the read, for the comparator's messages)
#   _rc6_entity_reads.sh compare OUT   compares OUT/actual.jsonl, which entity_read_fields.st writes through
#                                      PBSemanticJson, with OUT/expected.jsonl through compare_semantic.py --strict
#                                      (refusal texts through rc6_refusal_texts.tsv)
#
# The recording is deterministic: calls.json numbers the random part of every cell and statement name per test
# (py_rc6_entity_reads.py). A change of rc6, of the venv or of the recorder changes the count or the digest, and the
# recording stops here; update PINNED_CALLS and PINNED_SHA256 only after reading why it changed. Prints
# 'recorded N reads of T tests (P pending, U unrecorded)'.
#
# Both modes exit 0 when everything holds, 1 otherwise, and 77 without the rc6 venv (env_rc6.sh). record takes a few
# seconds.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
SRC="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$HERE/setup_venv_rc6.sh")"
# The pins of OUT/out/calls.json, per set: its line count (the reads, then one line per test) and its SHA-256.
PINNED_CALLS_fields=60
PINNED_SHA256_fields=6b7121dbd944147b141977f8eadef1f32436fc79131204975542ef10e5a30484
PINNED_CALLS_roles=34
PINNED_SHA256_roles=b7abf7257216682de320f729ef6cade496f6e5d37392c8e7053be1a8d2eef4aa
PINNED_CALLS_lineage=92
PINNED_SHA256_lineage=8dcc9968a236fc54cc118658d65372f6c700950b83f7332184b49e8de1d3f4bf
fail() { echo "FAIL: $*"; exit 1; }

MODE="${1:-}"
OUT="${2:-}"
SET="${3:-fields}"
[[ -n "$OUT" && -d "$OUT" ]] || fail "usage: _rc6_entity_reads.sh record|compare OUT [fields|roles|lineage] (OUT an existing directory)"
case "$SET" in fields|roles|lineage) ;; *) fail "unknown set '$SET' (fields, roles or lineage)" ;; esac
PINNED_CALLS="PINNED_CALLS_$SET"; PINNED_CALLS="${!PINNED_CALLS}"
PINNED_SHA256="PINNED_SHA256_$SET"; PINNED_SHA256="${!PINNED_SHA256}"

case "$MODE" in
record)
    [[ -d "$SRC" ]] || fail "proto_db repository not found: $SRC (set PROTOBASE_REPO)"
    [[ -n "$TAG_COMMIT" ]] || fail "no TAG_COMMIT in setup_venv_rc6.sh"
    mkdir -p "$OUT/rc6" "$OUT/out-parent"
    git -C "$SRC" archive "$TAG_COMMIT" tests docs examples | tar -x -C "$OUT/rc6" \
        || fail "cannot extract tests, docs and examples at $TAG_COMMIT"
    (cd "$OUT/out-parent" && PYTHONHASHSEED=0 PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" \
        "$HERE/py_rc6_entity_reads.py" "$OUT/rc6" "$OUT/out" "$SET") > "$OUT/py.log" 2>&1 \
        || { cat "$OUT/py.log"; fail "py_rc6_entity_reads.py failed"; }
    lines="$(wc -l < "$OUT/out/calls.json")"
    digest="$(sha256sum "$OUT/out/calls.json" | cut -d' ' -f1)"
    [[ "$lines" == "$PINNED_CALLS" ]] || fail "calls.json holds $lines lines, pinned $PINNED_CALLS"
    [[ "$digest" == "$PINNED_SHA256" ]] || fail "calls.json's SHA-256 is $digest, pinned $PINNED_SHA256"
    "$PY_RC6" -I - "$OUT" <<'PY' || exit 1
import json, os, sys
out = sys.argv[1]
with open(os.path.join(out, "out", "run.json"), encoding="utf-8") as f:
    run = json.load(f)
requests, expected, labels = [], [], []
for call in run["calls"]:
    request = {k: call[k] for k in ("fn", "space", "database", "ref", "number")}
    for key in ("valid_at", "cell", "steps", "name", "role", "type_name", "version", "item"):
        if key in call:
            request[key] = call[key]
    requests.append(request)
    expected.append({k: call[k] for k in ("answer", "refusal") if k in call})
    steps = "".join(f".{role}" + ("" if index is None else f"[{index}]") for role, index in call.get("steps", []))
    dated = "" if "valid_at" not in call else " at " + next(iter(call["valid_at"].values()))
    item = "" if "item" not in call else ", " + call["item"]["cell"]
    labels.append(f"{call['test']} {call['fn']}({call.get('cell', call.get('type_name', ''))}{steps}"
                  f"{', ' + call['name'] if 'name' in call else ''}{', ' + call['role'] if 'role' in call else ''}"
                  f"{item}){dated}")
for name, rows in (("requests.jsonl", requests), ("expected.jsonl", expected)):
    with open(os.path.join(out, name), "w", encoding="utf-8") as f:
        f.write("".join(json.dumps(row, ensure_ascii=False) + "\n" for row in rows))
with open(os.path.join(out, "labels.txt"), "w", encoding="utf-8") as f:
    f.write("".join(label + "\n" for label in labels))
tests = run["tests"]
if any(t["outcome"] != "passed" for t in tests):
    sys.exit("an rc6 test did not pass: " + str([t for t in tests if t["outcome"] != "passed"]))
pending = sum(t["pending"] for t in tests)
unrecorded = sum(sum(t["unrecorded"].values()) for t in tests)
print(f"recorded {len(requests)} reads of {len(tests)} tests ({pending} pending, {unrecorded} unrecorded)")
PY
    ;;
compare)
    "$PY_RC6" -I "$HERE/compare_semantic.py" "$OUT/expected.jsonl" "$OUT/actual.jsonl" --strict \
        --labels "$OUT/labels.txt" || exit 1
    ;;
*)
    fail "usage: _rc6_entity_reads.sh record|compare OUT"
    ;;
esac
