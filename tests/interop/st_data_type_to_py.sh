#!/usr/bin/env bash
# Entity types as data both ways (plan phase 5, Task 14; decision D110), over Task 2's harness:
#   1. protoBaseST proposes, accepts and fills data types in a new space (_st_data_type_space.st: ew.Visit, its data
#      subtype ew.LongVisit, ew.Kiosk a data subtype of the code type ew.Shop; a record reclassified between them);
#   2. st_semantic_to_py.sh --written checks the space: rc6's verifier accepts it and its dump equals protoBaseST's,
#      rc6's sweeps of the database are answered alike by protoBaseST, and rc6 recomposes every version's catalog;
#   3. what this script adds: a fresh rc6 process, which imports the code module the database lists (ew_base) and no
#      code for the data types (there is none: rc6 builds their classes from the catalog), reads them
#      (py_rc6_data_type_read.py): each type's extent queried, its describe (supertypes, provenance, meaning), and the
#      type of each record; the answers equal protoBaseST's over the same space.
# Prints 'ok: ...' or 'FAIL: ...' per step, then 'st_data_type_to_py: <steps> steps, <failed> failed (files in <dir>)';
# exit 0 when none failed, 1 otherwise. Needs the rc6 venv (env_rc6.sh): exit 77 without it. The work directory is a
# new mktemp -d under $WORK/scratch when WORK is set, else under tests/interop/out; it is kept.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export PYTHONDONTWRITEBYTECODE=1
fail() { echo "FAIL: $*"; exit 1; }
ROOT="${WORK:+$WORK/scratch}"
ROOT="${ROOT:-$HERE/out}"
mkdir -p "$ROOT" || fail "cannot create $ROOT"
TMP="$(mktemp -d "$ROOT/st-data-type.XXXXXX")" || fail "cannot create a work directory under $ROOT"
MODULES="$HERE/rc6_entity_modules"
STPATH_ALL="$REPO/src:$REPO/tests/fixtures/modules${STPATH:+:$STPATH}"

steps=0
failed=0
ok() { steps=$((steps + 1)); echo "ok: $*"; }
bad() { steps=$((steps + 1)); failed=$((failed + 1)); echo "FAIL: $*"; }

# 1. protoBaseST writes the space and reads it.
(cd "$HERE" && STPATH="$STPATH_ALL" "$PROTOST" _st_data_type_space.st "$TMP/space") > "$TMP/st.log" 2>&1
if [[ $? -ne 0 || "$(tail -n 1 "$TMP/st.log")" != "st data type space ok" ]]; then
    fail "protoBaseST did not write the space: $(tail -n 3 "$TMP/st.log" | cut -c1-300 | tr '\n' ' ')"
fi
ok "protoBaseST proposes, accepts and fills the data types"
read -r -a ARGS <<< "$(grep -m 1 '^args: ' "$TMP/st.log" | cut -c7-)"
grep -m 1 '^st: ' "$TMP/st.log" | cut -c5- > "$TMP/st.json"

# 2. Task 2's harness over the written space.
PYTHONPATH="$MODULES" bash "$HERE/st_semantic_to_py.sh" --written "$TMP/space" data-types > "$TMP/harness.log" 2>&1
if [[ $? -eq 0 ]]; then
    ok "st_semantic_to_py.sh --written: $(tail -n 1 "$TMP/harness.log" | cut -c1-200)"
else
    bad "st_semantic_to_py.sh --written: $(grep -m 3 '^FAIL' "$TMP/harness.log" | cut -c1-300 | tr '\n' ' ')"
fi

# 3. A fresh rc6 process with no code for the data types reads them; the answers equal protoBaseST's.
PYTHONPATH="$PYTHONPATH_RC6:$MODULES" "$PY_RC6" "$HERE/py_rc6_data_type_read.py" "$TMP/space" "${ARGS[@]}" \
    > "$TMP/rc6.json" 2> "$TMP/rc6.err"
if [[ $? -ne 0 ]]; then
    bad "a fresh rc6 process reads the data types: $(tail -n 3 "$TMP/rc6.err" | cut -c1-300 | tr '\n' ' ')"
else
    "$PY_RC6" -I - "$TMP/st.json" "$TMP/rc6.json" > "$TMP/compare.log" 2>&1 <<'PY'
import json, sys
mine = json.load(open(sys.argv[1]))
theirs = json.loads(open(sys.argv[2]).read().strip().splitlines()[-1])
mine["rows"] = {t: sorted(json.dumps(r, sort_keys=True) for r in rows) for t, rows in mine["rows"].items()}
for key in ("rows", "describe", "types"):
    if mine[key] != theirs[key]:
        print(f"DIFF {key}: protoBaseST {json.dumps(mine[key], sort_keys=True)} rc6 {json.dumps(theirs[key], sort_keys=True)}")
        sys.exit(1)
print("same: " + json.dumps(theirs, sort_keys=True))
PY
    if [[ $? -eq 0 ]]; then
        ok "a fresh rc6 process with no code for the data types reads their extents, describes and record types as protoBaseST does"
    else
        bad "a fresh rc6 process reads the data types otherwise: $(head -n 1 "$TMP/compare.log" | cut -c1-600)"
    fi
fi
echo "st_data_type_to_py: $steps steps, $failed failed (files in $TMP)"
[[ $failed -eq 0 ]]
