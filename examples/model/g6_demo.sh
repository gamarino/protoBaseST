#!/usr/bin/env bash
# The G6 demonstration, end to end (phase 5, Task 20; the talk script is examples/model/G6.md): one ERP database,
# written by proto_db in Python, is opened, described, queried, extended, filled and evolved from Smalltalk, and read
# back by proto_db, which needs no new code to read the extension or the evolution.
#   1. examples/model/build_erp.py writes the ERP database with proto_db v2.0.0rc6 (the pinned interop venv's
#      export of proto_db at the tag; the database the model track's chapters read);
#   2. examples/model/g6_demo.st (protoBaseST) opens it, describes erp.Person and erp.Opportunity, answers two
#      questions about Ann's pipeline; in a transaction attributed to Ann it proposes the data type
#      erp.SupportTicket and a data extension of erp.Person (a phone field); in a second, attributed to the model's
#      reviewer, it accepts both, creates three tickets and gives one contact a phone; then it describes the new
#      type and the extended one and queries the tickets; in a third, it evolves the model (a migration renames
#      the ticket's subject to title) and asks again. It records every question with the version it read
#      (requests.jsonl) and its answers (st.jsonl);
#   3. examples/model/g6_python_reads_back.py (proto_db, no new code: the extension is data in the database) asks
#      the same questions of the same versions, prints both answer sets, and writes its answers (py.jsonl);
#   4. the two answer sets are compared strictly (tests/interop/compare_semantic.py --strict: same keys, same JSON
#      types, same order; a query's explain and terms by presence only, as for every rc6 comparison), proto_db's
#      verifier accepts the space (tests/interop/_verify_space.sh), and its dump of the space equals protoBaseST's
#      (tests/interop/_rc6_verify_dumps.sh).
# Each program checks what it prints. Prints each step's output and time, then 'g6 demo: every answer identical,
# verifier identical'; exit 0 when every step passed, 1 otherwise (a 'FAIL: ...' line names the step).
# Needs the rc6 interop venv (tests/interop/setup_venv_rc6.sh, through env_rc6.sh): exit 77 without it.
# The work directory is a new mktemp -d, under $WORK/scratch when WORK is set; it is kept (nothing is deleted), and
# its path is the first NOTE line.
# Run it: PROTOST=<the protost binary> examples/model/g6_demo.sh
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../../tests/interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
export PYTHONDONTWRITEBYTECODE=1
export STPATH="$REPO/src${STPATH:+:$STPATH}"
PROTOBASE="$REPO/tests/interop/.venv-rc6/protobase"
fail() { echo "FAIL: $*"; exit 1; }
if [[ -n "${WORK:-}" ]]; then
    mkdir -p "$WORK/scratch" || fail "cannot create $WORK/scratch"
    TMP="$(mktemp -d "$WORK/scratch/g6-demo.XXXXXX")" || fail "cannot create a work directory under $WORK/scratch"
else
    TMP="$(mktemp -d)" || fail "cannot create a work directory"
fi
echo "NOTE: work directory $TMP"
step() { echo; echo "== $* =="; started=$SECONDS; }
took() { echo "NOTE: $1 took $((SECONDS - started)) s"; }

step "1. proto_db (Python) writes the ERP database"
PROTOBASE_REPO="$PROTOBASE" timeout 600 "$PY_RC6" "$HERE/build_erp.py" "$TMP/space" > "$TMP/build.log" 2>&1 \
    || { cat "$TMP/build.log"; fail "step 1: build_erp.py could not write the database"; }
cat "$TMP/build.log"
took "step 1"

step "2. protoBaseST (Smalltalk) reads, extends, fills and evolves it"
(cd "$HERE" && timeout 600 "$PROTOST" g6_demo.st "$TMP/space" "$TMP" </dev/null 2>&1) | tee "$TMP/st.log"
rc=${PIPESTATUS[0]}
last="$(grep -v '^[[:space:]]*$' "$TMP/st.log" | tail -n 1)"
[[ $rc -eq 0 && "$last" == "g6 demo ok ("* ]] || fail "step 2: g6_demo.st: exit $rc, last line [$last]"
took "step 2"

step "3. proto_db (Python) reads back what protoBaseST wrote"
# PYTHONPATH: proto_db at the tag, and the ERP's own code modules (proto_db's examples/tutorial at the tag, which
# step 1 installed). Nothing else: the new type and the extension are statements in the database.
PYTHONPATH="$PYTHONPATH_RC6:$PROTOBASE/examples/tutorial" timeout 600 "$PY_RC6" "$HERE/g6_python_reads_back.py" \
    "$TMP/space" "$TMP" 2>&1 | tee "$TMP/py.log"
rc=${PIPESTATUS[0]}
last="$(grep -v '^[[:space:]]*$' "$TMP/py.log" | tail -n 1)"
[[ $rc -eq 0 && "$last" == "g6 python reads back ok ("* ]] || fail "step 3: g6_python_reads_back.py: exit $rc, last line [$last]"
took "step 3"

step "4. The two answer sets compared, and proto_db's verifier over the space"
"$PY_RC6" -I "$REPO/tests/interop/compare_semantic.py" "$TMP/py.jsonl" "$TMP/st.jsonl" --strict \
    --calls "$TMP/calls.txt" 2>&1 | tee "$TMP/compare.txt"
[[ ${PIPESTATUS[0]} -eq 0 ]] || fail "step 4: the answers differ (compare_semantic.py, files in $TMP)"
"$REPO/tests/interop/_verify_space.sh" "$TMP/space" > "$TMP/verify.txt" 2>&1 \
    || { tail -n 5 "$TMP/verify.txt"; fail "step 4: proto_db's verifier refused the space (files in $TMP)"; }
# The verifier prints its dump, then its verdict on the same line as the dump's last brace.
grep -v '^[[:space:]]*$' "$TMP/verify.txt" | tail -n 1 | grep -o 'OK: .*' || fail "step 4: proto_db's verifier printed no OK line (files in $TMP)"
"$REPO/tests/interop/_rc6_verify_dumps.sh" "$TMP/space" "$TMP/dumps" g6 || fail "step 4: the dumps differ"
cat "$TMP/dumps/compare.txt"
took "step 4"

echo
echo "g6 demo: every answer identical, verifier identical"
