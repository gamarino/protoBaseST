#!/usr/bin/env bash
# Installs of registry modules both ways (plan phase 5, Task 7; decision P5-28): protoBaseST installs rc6's plain
# fixture modules (reg7_*, tests/fixtures/modules/reg_fixtures.st) into a new space and on top of a space proto_db
# v2.0.0rc6 wrote, and rc6 installs on top of a space protoBaseST wrote; each space is checked by both sides.
#   1. new-<order>: protoBaseST installs reg7_contacts, then reg7_crm and reg7_a in two transactions, in the order
#      crm-a or a-crm, and writes a record whose parents are the catalog object of reg7.Lead. rc6 reads it (the
#      installed list, the catalog objects, the record through the registry); st_semantic_to_py.sh --written checks
#      it (rc6's verifier, the dumps, rc6's sweeps answered by protoBaseST, the catalog recomposition); rc6 installs
#      reg7_b on top, and protoBaseST reads the list rc6 merged and the space is checked again.
#   2. over-rc6: rc6 writes a space (reg7_crm, the record); protoBaseST reads it and installs reg7_a on top; rc6 reads
#      it, and st_semantic_to_py.sh --written checks it.
#   3. raced: rc6 installs erp_model (writing the semantic catalog) between a protoBaseST commit's pre-pass and its
#      lock step; the commit conflicts on __semanticCatalog (the catalog checked at publication), the retry's install
#      is refused naming Task 8, and rc6 reads the database.
#   4. semantic: the installs of erp_crm, acme_sales and acme_delivery (modules with semantic contributions) are
#      refused naming Task 8 (F11: Task 7 writes no semantic catalog), nothing written.
# rc6's fixture modules are read from ../ProtoBase at the tag (git archive, read only) into the work directory, and
# imported by their top-level names. Prints 'ok: ...' or 'FAIL: ...' per step, then a summary; exit 0 when none
# failed, 1 otherwise. Needs the rc6 venv (env_rc6.sh): exit 77 without it. The work directory is a new mktemp -d
# under $WORK/scratch when WORK is set, else under tests/interop/out; it is kept.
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
TMP="$(mktemp -d "$ROOT/st-install.XXXXXX")" || fail "cannot create a work directory under $ROOT"
REFERENCE="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
mkdir -p "$TMP/rc6" || fail "cannot create $TMP/rc6"
git -C "$REFERENCE" archive v2.0.0rc6 tests/unit/registry_modules | tar -x -C "$TMP/rc6" \
    || fail "cannot read rc6's fixture modules from $REFERENCE at v2.0.0rc6"
MODULES="$TMP/rc6/tests/unit/registry_modules"
[[ -f "$MODULES/reg7_crm.py" ]] || fail "rc6's fixture modules have no reg7_crm.py"
export PYTHONPATH="$MODULES${PYTHONPATH:+:$PYTHONPATH}"
PYRC6() { PYTHONPATH="$PYTHONPATH_RC6:$MODULES" "$PY_RC6" "$HERE/py_rc6_install.py" "$@"; }
STPATH_ALL="$REPO/src:$REPO/tests/fixtures/modules${STPATH:+:$STPATH}"
ST() { (cd "$HERE" && STPATH="$STPATH_ALL" "$PROTOST" _st_install_space.st "$@"); }

steps=0
failed=0
step() {  # label command...: one step, ok when its last line is the side's ok line
    local label="$1"; shift
    local log="$TMP/step-$steps.log"
    steps=$((steps + 1))
    "$@" > "$log" 2>&1
    local status=$? last
    last="$(tail -n 1 "$log")"
    if [[ $status -eq 0 && ( "$last" == "st install ok" || "$last" == "rc6 install ok" || "$last" == *", 0 failed (files in "* ) ]]; then
        echo "ok: $label"
    else
        failed=$((failed + 1))
        echo "FAIL: $label: exit $status: $(grep -m 3 'FAIL' "$log" | cut -c1-300 | tr '\n' ' ')$(tail -n 2 "$log" | cut -c1-300 | tr '\n' ' ')"
    fi
}
written() {  # space label: st_semantic_to_py.sh --written over a copy of the space, checks 1 and 2 (rc6's verifier
    # and the dumps; rc6's sweeps answered by protoBaseST). Check 3 recomposes a stored semantic catalog: a plain
    # install writes none (rc6's test_a_database_without_semantic_modules_writes_no_v6_segment), so its one answer
    # here is rc6's 'no version of the space holds a semantic catalog', which this step requires.
    local log="$TMP/written-$2.log"
    "$HERE/st_semantic_to_py.sh" --written "$1" "$2" > "$log" 2>&1
    grep '^FAIL' "$log" | grep -v '^FAIL: check 3 .*no version of the space holds a semantic catalog: nothing to recompose' \
        && return 1
    grep -q '^FAIL: check 3 .*no version of the space holds a semantic catalog' "$log" \
        || { echo "FAIL: check 3 found a semantic catalog in a space of plain installs"; return 1; }
    [[ "$(grep -c '^ok: check 1 ' "$log")" -ge 1 && "$(grep -c '^ok: check 2 ' "$log")" -ge 1 ]] || { echo "FAIL: checks 1 and 2 did not all run"; tail -n 3 "$log"; return 1; }
    echo "st install ok"
}

for order in crm-a a-crm; do
    space="$TMP/new-$order"
    if [[ "$order" == crm-a ]]; then later=(reg7_crm reg7_a); else later=(reg7_a reg7_crm); fi
    step "new-$order: protoBaseST installs reg7_contacts, ${later[0]}, ${later[1]}" ST write "$space" "$order"
    step "new-$order: protoBaseST reads its space" ST check "$space" base reg7_base reg7_contacts "${later[@]}"
    step "new-$order: rc6 reads protoBaseST's installs" PYRC6 check "$space" base reg7_base reg7_contacts "${later[@]}"
    step "new-$order: rc6's verifier, the dumps and the sweeps; no semantic catalog" written "$space" "new-$order"
    step "new-$order: rc6 installs reg7_b on top" PYRC6 extend "$space" reg7_b
    step "new-$order: protoBaseST reads the list rc6 merged" ST check "$space" base reg7_base reg7_contacts "${later[@]}" reg7_b
    step "new-$order: rc6's verifier and the checks after rc6's install" written "$space" "new-$order-rc6"
done

space="$TMP/over-rc6"
step "over-rc6: rc6 installs reg7_crm and writes the record" PYRC6 write "$space"
step "over-rc6: protoBaseST reads rc6's space and installs reg7_a on top" ST over "$space"
step "over-rc6: protoBaseST reads its install" ST check "$space" base reg7_base reg7_contacts reg7_crm reg7_a
step "over-rc6: rc6 reads protoBaseST's install" PYRC6 check "$space" base reg7_base reg7_contacts reg7_crm reg7_a
step "over-rc6: rc6's verifier, the dumps and the sweeps; no semantic catalog" written "$space" over-rc6

# The catalog checked at publication (review fix round 1): rc6 installs a module with semantic declarations
# between protoBaseST's pre-pass and its lock step; the commit conflicts, and rc6 still reads the database.
space="$TMP/raced"
TUTORIAL="$HERE/.venv-rc6/protobase/examples/tutorial"
step "raced: rc6 writes the semantic catalog between protoBaseST's pre-pass and lock step: a conflict, then Task 8" \
    ST raced "$space" env "PYTHONPATH=$PYTHONPATH_RC6:$MODULES:$TUTORIAL" "$PY_RC6" "$HERE/py_rc6_install.py" semantic-install "$space"
step "raced: rc6 reads the database, its catalog covering the list" \
    env PYTHONPATH="$PYTHONPATH_RC6:$MODULES:$TUTORIAL" "$PY_RC6" "$HERE/py_rc6_install.py" semantic-check "$space" base erp_model

step "semantic: the installs of erp_crm, acme_sales and acme_delivery are refused naming Task 8" ST semantic "$TMP/semantic"

echo "st_install_to_py: $steps steps, $failed failed (files in $TMP)"
[[ $failed -eq 0 ]]
