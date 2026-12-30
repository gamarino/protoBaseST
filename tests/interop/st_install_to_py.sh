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
#      lock step; the commit lands (phase 5, Task 8): its list is the union and the catalog merged under the root
#      covers it, which rc6 reads.
#   4. semantic-<order>: protoBaseST installs erp_crm, acme_sales and acme_delivery (modules with semantic
#      contributions; moved here from Task 7, decision P5-29) into a new space, in two orders of the two independent
#      chains (erp_crm's, through erp_labels and erp_model, and the kit's, acme_sales then acme_delivery): crm-kit lists
#      erp_crm's chain first, kit-crm the kit's; within a chain the dependency order is the same in both, as it must
#      be (a module follows the modules it depends on), so the orders differ in the chains' interleaving only; both sides read the
#      catalog, st_semantic_to_py.sh --written checks the space (check 3 recomposes the catalog), and rc6 installs
#      erp_rules on top. semantic-over-rc6: rc6 writes a space with erp_model, protoBaseST installs the three on
#      top, and the space is checked alike.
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

# The catalog merged at publication (Task 8, replacing Task 7's conflict): rc6 installs a module with semantic
# declarations between protoBaseST's pre-pass and its lock step; the commit lands with the union, covered.
space="$TMP/raced"
TUTORIAL="$HERE/.venv-rc6/protobase/examples/tutorial"
KIT="$HERE/.venv-rc6/protobase/docs/kit/semantic"
SEMPATH="$PYTHONPATH_RC6:$MODULES:$TUTORIAL:$KIT"
step "raced: rc6 writes the semantic catalog between protoBaseST's pre-pass and lock step: the union lands, covered" \
    ST raced "$space" env "PYTHONPATH=$SEMPATH" "$PY_RC6" "$HERE/py_rc6_install.py" semantic-install "$space"
step "raced: rc6 reads the database, its catalog covering the list" \
    env PYTHONPATH="$SEMPATH" "$PY_RC6" "$HERE/py_rc6_install.py" semantic-check "$space" base erp_model reg7_a

semantic_written() {  # space label: st_semantic_to_py.sh --written, every check ok (check 3 recomposes the catalog)
    local log="$TMP/written-$2.log"
    PYTHONPATH="$TUTORIAL:$KIT" "$HERE/st_semantic_to_py.sh" --written "$1" "$2" > "$log" 2>&1
    grep '^FAIL' "$log" && return 1
    [[ "$(grep -c '^ok: check 1 ' "$log")" -ge 1 && "$(grep -c '^ok: check 2 ' "$log")" -ge 1 \
        && "$(grep -c '^ok: check 3 ' "$log")" -ge 1 ]] || { echo "FAIL: checks 1, 2 and 3 did not all run"; tail -n 3 "$log"; return 1; }
    echo "st install ok"
}
SEMRC6() { PYTHONPATH="$SEMPATH" "$PY_RC6" "$HERE/py_rc6_install.py" "$@"; }

for order in crm-kit kit-crm; do
    space="$TMP/semantic-$order"
    if [[ "$order" == crm-kit ]]; then
        names=(erp_crm acme_sales acme_delivery); listed=(base erp_model erp_labels erp_crm acme_sales acme_delivery)
    else
        names=(acme_delivery erp_crm); listed=(base acme_sales acme_delivery erp_model erp_labels erp_crm)
    fi
    step "semantic-$order: protoBaseST installs ${names[*]}" ST semantic "$space" "${names[@]}"
    step "semantic-$order: protoBaseST reads its catalog" ST semantic-check "$space" "${listed[@]}"
    step "semantic-$order: rc6 reads protoBaseST's catalog" SEMRC6 semantic-check "$space" "${listed[@]}"
    step "semantic-$order: rc6's verifier, the dumps, the sweeps and the recomposition" semantic_written "$space" "semantic-$order"
    step "semantic-$order: rc6 installs erp_rules on top" SEMRC6 extend "$space" erp_rules
    step "semantic-$order: protoBaseST reads rc6's merged catalog" ST semantic-check "$space" "${listed[@]}" erp_rules
done

space="$TMP/semantic-over-rc6"
step "semantic-over-rc6: rc6 installs erp_model" SEMRC6 semantic-write "$space" erp_model
step "semantic-over-rc6: protoBaseST installs erp_crm, acme_sales and acme_delivery on top" \
    ST semantic-over "$space" erp_crm acme_sales acme_delivery
step "semantic-over-rc6: protoBaseST reads its catalog" \
    ST semantic-check "$space" base erp_model erp_labels erp_crm acme_sales acme_delivery
step "semantic-over-rc6: rc6 reads protoBaseST's catalog" \
    SEMRC6 semantic-check "$space" base erp_model erp_labels erp_crm acme_sales acme_delivery
step "semantic-over-rc6: rc6's verifier, the dumps, the sweeps and the recomposition" semantic_written "$space" semantic-over-rc6

echo "st_install_to_py: $steps steps, $failed failed (files in $TMP)"
[[ $failed -eq 0 ]]
