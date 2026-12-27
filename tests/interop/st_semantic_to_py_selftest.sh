#!/usr/bin/env bash
# The both-ways harness's own test (plan phase 5, Task 2, Step 2): st_semantic_to_py.sh must pass a space that
# proto_db v2.0.0rc6 wrote for a write scenario, and must fail, naming the check, on each planted difference:
#   - a statement's sequence off by one (py_rc6_semantic_writes.py --plant sequence): check 1, the space's dump
#     differs from the scenario's recorded dump;
#   - a catalog field reordered (--plant catalog: the attributes of a type of the stored __semanticCatalog in reverse
#     order): check 3, rc6's recomposition of the catalog from the space's modules and statements differs from the
#     stored catalog;
#   - one answer changed (the recording's first describe answer of sweep:head given another meaning): check 2, the
#     answers rc6 gives over the space differ from the scenario's recorded answers;
#   - a dump that differs while the verifier passes (--plant value: a valid commit of a plain root): check 1 fails on
#     the dumps while its verifier step passes (F15: the verifier alone would not see it).
# Beside them, the rc6-against-rc6 controls (fix round 1): for chapters 9 and 13 and the kit demo, the space of an
# unseeded rc6 recording (the same writes under other ids, py_rc6_semantic_writes.py --unseeded) passes against the
# seeded recording: the id mapping must not depend on the order of the ids (a dump lists mutables and the statements
# root's items by cell name and statement id).
# No protoBaseST write path exists yet (semantic writes are refused), so the program is _st_semantic_scenario.st
# over spaces rc6 wrote (--space-from): the program reads them and writes nothing. The scenario is chapter 9's
# (09_statements_and_attribution: statements, attribution and a catalog the statements recompose), recorded once
# under rc6 for every case. Needs the rc6 venv (env_rc6.sh): exit 77 without it. The cases run as separate processes, at most
# SELFTEST_JOBS (default 4; a whole number of at least 1, else exit 2) at once (each harness run has its own work directory), and are judged once all have
# completed. The work directory is a new
# mktemp -d under $WORK/scratch when WORK is set (the phase workspace), else under tests/interop/out; it is kept
# (the end-of-phase cleanup lists it).
set -u
JOBS="${SELFTEST_JOBS:-4}"
if ! [[ "$JOBS" =~ ^[1-9][0-9]*$ ]]; then      # 0 would never start a case (fix round 2)
    echo "st_semantic_to_py_selftest.sh: SELFTEST_JOBS must be a whole number of at least 1, not '$JOBS'" >&2; exit 2
fi
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export PYTHONDONTWRITEBYTECODE=1
fail() { echo "FAIL: $*"; exit 1; }
ROOT="${WORK:+$WORK/scratch}"
ROOT="${ROOT:-$HERE/out}"
mkdir -p "$ROOT" || fail "cannot create $ROOT"
TMP="$(mktemp -d "$ROOT/st-semantic-selftest.XXXXXX")" || fail "cannot create a work directory under $ROOT"
SCENARIO=09_statements_and_attribution
HARNESS="$HERE/st_semantic_to_py.sh"
PROGRAM="$HERE/_st_semantic_scenario.st"
[[ -x "$HARNESS" ]] || fail "st_semantic_to_py.sh does not exist (or is not executable)"
[[ -f "$PROGRAM" ]] || fail "_st_semantic_scenario.st does not exist"
writes() { PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/py_rc6_semantic_writes.py" "$@"; }

# The scenario recorded once; every case reuses it (RC6_WRITES).
writes "$SCENARIO" "$TMP/rc6/$SCENARIO" > "$TMP/record.log" 2>&1 || fail "the rc6 recording failed: $(tail -n 5 "$TMP/record.log")"
failures=0
cases=0

# start_case LABEL RC6_WRITES SPACES [SCENARIO]: the harness over SPACES (a directory of the scenario's spaces), run as
# a process of its own (at most JOBS at once; each harness run has its own work directory): output in $TMP/LABEL.log,
# exit status in $TMP/LABEL.status. The cases are judged once every process has completed (wait).
start_case() {
    local label="$1" recordings="$2" spaces="$3" scenario="${4:-$SCENARIO}"
    cases=$((cases + 1))
    while [[ $(jobs -rp | wc -l) -ge $JOBS ]]; do wait -n; done
    ( RC6_WRITES="$recordings" "$HARNESS" --space-from "$spaces" "$PROGRAM" "$scenario" > "$TMP/$label.log" 2>&1
      echo $? > "$TMP/$label.status" ) &
}
status_of() { cat "$TMP/$1.status" 2>/dev/null || echo "none"; }

# expect_pass LABEL
expect_pass() {
    local status; status="$(status_of "$1")"
    if [[ "$status" != 0 ]]; then
        echo "FAIL: $1: expected a pass, got exit $status:"; tail -n 20 "$TMP/$1.log"; failures=$((failures + 1))
    else
        echo "ok: $1 passes"
    fi
}

# expect_fail LABEL PATTERN [MUST_ALSO]: exit 1, a line matching PATTERN (grep -E), and MUST_ALSO (a second pattern)
# when given.
expect_fail() {
    local label="$1" pattern="$2" also="${3:-}" status
    status="$(status_of "$label")"
    if [[ "$status" != 1 ]]; then
        echo "FAIL: $label: expected exit 1, got exit $status:"; tail -n 20 "$TMP/$label.log"; failures=$((failures + 1))
    elif ! grep -Eq "$pattern" "$TMP/$label.log"; then
        echo "FAIL: $label: no line matches [$pattern]:"; tail -n 20 "$TMP/$label.log"; failures=$((failures + 1))
    elif [[ -n "$also" ]] && ! grep -Eq "$also" "$TMP/$label.log"; then
        echo "FAIL: $label: no line matches [$also]:"; tail -n 20 "$TMP/$label.log"; failures=$((failures + 1))
    else
        echo "ok: $label caught: $(grep -E "$pattern" "$TMP/$label.log" | head -n 1 | cut -c1-200)"
    fi
}

# planted KIND: a copy of the recorded spaces with KIND planted in each that has it; prints the copy's path.
planted() {
    local copy="$TMP/planted-$1"
    cp -a "$TMP/rc6/$SCENARIO/spaces" "$copy" || return 1
    local space planted_any=0
    for space in "$copy"/*/; do
        writes --plant "$1" "${space%/}" >> "$TMP/plant-$1.log" 2>&1 && planted_any=1
    done
    [[ $planted_any -eq 1 ]] || return 1
    echo "$copy"
}

# The inputs, prepared first.
CONTROLS=("$SCENARIO" 13_richer_models kit_semantic_demo)
for scenario in "${CONTROLS[@]}"; do
    if [[ ! -d "$TMP/rc6/$scenario" ]]; then
        writes "$scenario" "$TMP/rc6/$scenario" >> "$TMP/record.log" 2>&1 \
            || fail "the rc6 recording of $scenario failed: $(tail -n 5 "$TMP/record.log")"
    fi
    writes "$scenario" "$TMP/unseeded/$scenario" --unseeded >> "$TMP/record.log" 2>&1 \
        || fail "the unseeded rc6 recording of $scenario failed: $(tail -n 5 "$TMP/record.log")"
done
for kind in sequence catalog value; do
    planted "$kind" > "$TMP/planted-$kind.path" || fail "cannot plant $kind: $(tail -n 5 "$TMP/plant-$kind.log")"
done
# One answer changed (in the recording: the answers rc6 gives over the space no longer equal it).
mkdir -p "$TMP/rc6-changed" && cp -a "$TMP/rc6/$SCENARIO" "$TMP/rc6-changed/$SCENARIO" || fail "cannot copy the recording"
"$PY_RC6" -I - "$TMP/rc6-changed/$SCENARIO/recording.json" <<'PY' || fail "cannot change one answer"
import json, sys
path = sys.argv[1]
recording = json.load(open(path, encoding="utf-8"))
for records in recording["answers"].values():
    for record in records:
        if record["source"] == "sweep:head" and record["call"] == "describe" and "answer" in record:
            record["answer"]["meaning"] = f"{record['answer'].get('meaning')} (changed)"
            break
    else:
        continue
    break
else:
    sys.exit("no describe answer of sweep:head to change")
with open(path, "w", encoding="utf-8") as f:
    f.write(json.dumps(recording, ensure_ascii=False, sort_keys=True, indent=1) + "\n")
PY

# The cases.
start_case control "$TMP/rc6" "$TMP/rc6/$SCENARIO/spaces"
for scenario in "${CONTROLS[@]}"; do
    start_case "unseeded-$scenario" "$TMP/rc6" "$TMP/unseeded/$scenario/spaces" "$scenario"
done
for kind in sequence catalog value; do
    start_case "$kind" "$TMP/rc6" "$(cat "$TMP/planted-$kind.path")"
done
start_case answer "$TMP/rc6-changed" "$TMP/rc6/$SCENARIO/spaces"
wait

# The control: rc6's own space passes the three checks.
expect_pass control
# The rc6-against-rc6 controls: an unseeded recording's spaces against the seeded recording.
for scenario in "${CONTROLS[@]}"; do expect_pass "unseeded-$scenario"; done
# A statement's sequence off by one.
expect_fail sequence '^FAIL: check 1 .*dump'
# A catalog field reordered.
expect_fail catalog '^FAIL: check 3 '
# One answer changed.
expect_fail answer '^FAIL: check 2 .*recorded'
# A dump that differs while the verifier passes.
expect_fail value '^FAIL: check 1 .*dump' '^ok: check 1 .*verifier'

echo "st_semantic_to_py selftest: $cases cases, $failures failed (files in $TMP)"
[[ $failures -eq 0 ]]
