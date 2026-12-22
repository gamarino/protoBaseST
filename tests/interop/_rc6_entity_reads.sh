#!/usr/bin/env bash
# The rc6 half of tests/unit/entity_read_fields.st and entity_read_roles.st (plan phase 3, Tasks 12a and 12b); never
# run as a test on its own (the runner skips files starting with '_').
#
#   _rc6_entity_reads.sh record OUT [SET]
#                                      extracts rc6's tests/, docs/, examples/ and benchmarks/ at the pinned commit (the extraction
#                                      recipe: git archive into OUT/rc6), runs py_rc6_entity_reads.py with the rc6
#                                      venv, which runs rc6's own test functions of the Task 12a rows (SET fields, the
#                                      default), of the Task 12b rows (SET roles), of the Task 13 rows (SET lineage:
#                                      valid time, lineage and relationship identity), of the Task 14a rows (SET
#                                      query: the queries, check_query and to_planner calls they make), of the Task
#                                      14b rows (SET aggregate: the same calls, queries with an aggregate or a
#                                      group_by among them) or of the two tests whose reads no other set holds (SET
#                                      starting, Task 14b: get, attribute, navigate and query reads, and a second rc6
#                                      process's output, OUT/outputs.json) or of the Task 15 rows (SETs checks,
#                                      diagnostics and enforced, split so that each replay fits the runner's time:
#                                      the session's query and diagnose calls; the agent's operations.query and
#                                      check_query are counted, unrecorded, for Task 18) or of the Task 18 rows
#                                      (SET agent: the agent's list_entities, describe, query, check_query and
#                                      verified_queries a test function calls itself, and the session's query,
#                                      check_query, to_planner, diagnose and verified_queries it compares them with;
#                                      raw-mode and baseline calls, and a call of any other function of the agent's
#                                      module, counted, unrecorded;
#                                      in the pinned form a row list is sorted and a pager token or version ref is
#                                      '<token>', since both vary between recordings) and records every entity
#                                      read they make
#                                      (OUT/out/run.json, OUT/out/calls.json, and the spaces under
#                                      OUT/out/spaces), and checks the recording against the set's pin: the count of
#                                      calls.json's lines and its SHA-256. It then writes OUT/requests.jsonl (one
#                                      read per line: fn, space, database, ref, valid_at (the session's date, when it
#                                      has one), and cell, steps (a path, when not empty) and name, role, version or
#                                      item, or type_name; tree and members, or ast and defaults, for the set query; tree for diagnose),
#                                      OUT/expected.jsonl (rc6's outcome of each, {answer} or {refusal}) and
#                                      OUT/labels.txt (the test and the read, for the comparator's messages) and
#                                      OUT/calls.txt (each read's fn: a query's explain and terms are compared for
#                                      presence only)
#   _rc6_entity_reads.sh compare OUT   compares OUT/actual.jsonl, which entity_read_fields.st writes through
#                                      PBSemanticJson, with OUT/expected.jsonl through compare_semantic.py --strict
#                                      (refusal texts through rc6_refusal_texts.tsv)
#
# The recording is deterministic: calls.json numbers the random part of every cell and statement name per test
# (py_rc6_entity_reads.py). A change of rc6, of the venv or of the recorder changes the count or the digest, and the
# recording stops here; update PINNED_CALLS and PINNED_SHA256 only after reading why it changed. Prints
# 'recorded N reads of T tests (P pending, U unrecorded)'. Every recorded call is replayed (Task 14b replays the
# queries with an aggregate that Task 14a held out). OUT/outputs.json maps each test that kept a second process's
# output (the set starting) to its stdout lines, {} when none did.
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
PINNED_CALLS_fields=75
PINNED_SHA256_fields=341c1b75b355f3de4cb8af2169cb3ee6274d7951d86c78ab8683c30c7fa69de6
PINNED_CALLS_roles=34
PINNED_SHA256_roles=b7abf7257216682de320f729ef6cade496f6e5d37392c8e7053be1a8d2eef4aa
PINNED_CALLS_lineage=92
PINNED_SHA256_lineage=8dcc9968a236fc54cc118658d65372f6c700950b83f7332184b49e8de1d3f4bf
PINNED_CALLS_query=130
PINNED_SHA256_query=e4af9e93834ab25e66e85270733be969ae8e056593674b1b20afb93d33cd17b3
PINNED_CALLS_aggregate=83
PINNED_SHA256_aggregate=303a7a799d38a64e3ca565acb32926d4a75eebf164a4c12bdaf5573796de8aea
PINNED_CALLS_starting=37
PINNED_SHA256_starting=71bc2a66fa0cf5ab387886b772cf294458150a8f1247ed93d5a092c95fec1bca
PINNED_CALLS_checks=154
PINNED_SHA256_checks=c6de4c3e6311cebe3ce6f1a85a89a1c998e15e7ddf959b6c922a668a3f1650f7
PINNED_CALLS_diagnostics=75
PINNED_SHA256_diagnostics=930908321f5da5ca8bff57a0fb546ed9826c5a67803d3267fdbe6fbd9b53663b
PINNED_CALLS_enforced=28
PINNED_SHA256_enforced=d15b13b35fbbe39d798ad7309f17cfb659f137ff6bdd8a7bbfa9548e8c8bc5b0
PINNED_CALLS_agent=1261
PINNED_SHA256_agent=efde58adc84c3cce57279b58755f900cb468040529261ea579a45292f65ded8e
PINNED_CALLS_front=17
PINNED_SHA256_front=4c9b4424c077eb246ac684f0a4a7f78e04103c9f6b2d112df23d0652a8596a15
fail() { echo "FAIL: $*"; exit 1; }

MODE="${1:-}"
OUT="${2:-}"
SET="${3:-fields}"
[[ -n "$OUT" && -d "$OUT" ]] || fail "usage: _rc6_entity_reads.sh record|compare OUT [fields|roles|lineage|query|aggregate|starting|checks|diagnostics|enforced|agent|front] (OUT an existing directory)"
case "$SET" in fields|roles|lineage|query|aggregate|starting|checks|diagnostics|enforced|agent|front) ;;
    *) fail "unknown set '$SET' (fields, roles, lineage, query, aggregate, starting, checks, diagnostics, enforced, agent or front)" ;; esac
PINNED_CALLS="PINNED_CALLS_$SET"; PINNED_CALLS="${!PINNED_CALLS}"
PINNED_SHA256="PINNED_SHA256_$SET"; PINNED_SHA256="${!PINNED_SHA256}"

case "$MODE" in
record)
    [[ -d "$SRC" ]] || fail "proto_db repository not found: $SRC (set PROTOBASE_REPO)"
    [[ -n "$TAG_COMMIT" ]] || fail "no TAG_COMMIT in setup_venv_rc6.sh"
    mkdir -p "$OUT/rc6" "$OUT/out-parent"
    git -C "$SRC" archive "$TAG_COMMIT" tests docs examples benchmarks | tar -x -C "$OUT/rc6" \
        || fail "cannot extract tests, docs, examples and benchmarks at $TAG_COMMIT"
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
requests, expected, labels, kinds = [], [], [], []
for call in run["calls"]:
    request = {k: call[k] for k in ("fn", "space", "database", "ref", "number") if k in call}
    for key in ("valid_at", "cell", "steps", "name", "role", "type_name", "qualifiers", "version", "item", "tree",
                "members", "ast", "defaults", "args"):
        if key in call:
            request[key] = call[key]
    requests.append(request)
    expected.append({k: call[k] for k in ("answer", "refusal") if k in call})
    steps = "".join(f".{role}" + ("" if index is None else f"[{index}]") for role, index in call.get("steps", []))
    dated = "" if "valid_at" not in call else " at " + next(iter(call["valid_at"].values()))
    item = "" if "item" not in call else ", " + call["item"]["cell"]
    kinds.append(call["fn"])
    labels.append(f"{call['test']} {call['fn']}({call.get('cell', call.get('type_name', ''))}{steps}"
                  f"{', ' + call['name'] if 'name' in call else ''}{', ' + call['role'] if 'role' in call else ''}"
                  f"{item}){dated}")
for name, rows in (("requests.jsonl", requests), ("expected.jsonl", expected)):
    with open(os.path.join(out, name), "w", encoding="utf-8") as f:
        f.write("".join(json.dumps(row, ensure_ascii=False) + "\n" for row in rows))
with open(os.path.join(out, "labels.txt"), "w", encoding="utf-8") as f:
    f.write("".join(label + "\n" for label in labels))
with open(os.path.join(out, "calls.txt"), "w", encoding="utf-8") as f:
    f.write("".join(kind + "\n" for kind in kinds))
tests = run["tests"]
if any(t["outcome"] != "passed" for t in tests):
    sys.exit("an rc6 test did not pass: " + str([t for t in tests if t["outcome"] != "passed"]))
pending = sum(t["pending"] for t in tests)
unrecorded = sum(sum(t["unrecorded"].values()) for t in tests)
with open(os.path.join(out, "outputs.json"), "w", encoding="utf-8") as f:
    json.dump({t["id"]: t["output"] for t in tests if "output" in t}, f, ensure_ascii=False)
print(f"recorded {len(requests)} reads of {len(tests)} tests ({pending} pending, {unrecorded} unrecorded)")
PY
    ;;
compare)
    "$PY_RC6" -I "$HERE/compare_semantic.py" "$OUT/expected.jsonl" "$OUT/actual.jsonl" --strict \
        --labels "$OUT/labels.txt" --calls "$OUT/calls.txt" || exit 1
    ;;
*)
    fail "usage: _rc6_entity_reads.sh record|compare OUT"
    ;;
esac
