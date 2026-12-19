#!/usr/bin/env bash
# The checklist of proto_db's runtime-registry tests (rc6 parity programme, phase 2, the registry read
# side; plan docs/superpowers/plans/2026-12-19-phase2-registry-read.md, Task 1): every test function of
# the eleven files listed below, at the tag v2.0.0rc6, has one row in registry_checklist.tsv, and every
# row is one of:
#   ported    <protoBaseST .st/.sh test file, repo-relative>  <check label>   the file exists and the
#                                                    label is one of its check labels, whole (see
#                                                    tests/lib/checklist_rows.sh)
#   deferred  <task 1..16 of the phase-2 plan>  <reason>   the task that ports it (the plan has a
#                                                    '### Task <n>:' heading for it)
#   deferred  <protost-fd>  <reason>           the open file's real path, type and identity, which protoST must provide first (P2-4); stays deferred under PHASE2_FINAL
#   deferred  <phase-3 | phase-5>  <reason>          a later phase of the programme ports it:
#                                                    phase 3 the semantic layer (descriptors, implicit
#                                                    parents of semantic classes), phase 5 installs,
#                                                    merges, commits with registry state, binding,
#                                                    the mismatch, reload_registry, concurrency
#   n/a       <Python-only API | deviation: P2-<n>>  <reason>   it does not apply to the port; a
#                                                    'deviation: P2-<n>' reason is accepted once
#                                                    docs/decisions.md has the row P2-<n>
# Columns are tab-separated: proto_db file::function, status, then the two fields above. Blank lines
# and lines starting with '#' are comments. The rules (missing row, unknown row, duplicate, malformed,
# missing file, label not a whole check label, reasons of at least six words) and the output are those
# of tests/lib/checklist_rows.sh. With PHASE2_FINAL=1 (the phase's verification, plan Task 16) a row
# still deferred to a numbered task of this plan is an error; rows deferred to phase-3 or phase-5 stay.
#
# The resolution vectors (tests/conformance/vectors-resolution/cases.json, recorded by
# tests/interop/py_rc6_resolution_vectors.py) are checked against this table too, when they exist:
# every case whose source is a test function names one whose row is deferred to Task 3, 4 or 5 (the
# tasks whose subjects are linearization, lookup and super positions) or ported.
#
# The checkout is only read; without one at the default path, and none named, the check is skipped
# (exit 77); a named one that is missing or lacks the tag is a failure. A .sh test names its check
# labels in lines `registry_check '<label>'`.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
TAG=v2.0.0rc6
source "$REPO/tests/lib/checklist_rows.sh"
checklist_prepare

checklist_list \
    tests/unit/test_resolution.py tests/unit/test_dbobject_parents.py tests/unit/test_registry_resolution.py \
    tests/unit/test_registry_load_order.py tests/unit/test_registry_modules.py tests/unit/test_registry_roots.py \
    tests/unit/test_registry_database.py tests/unit/test_base_module.py tests/unit/test_atom_type_modules.py \
    tests/concurrency/test_registry_database_concurrency.py tests/concurrency/test_registry_install_concurrency.py

TABLE="$HERE/registry_checklist.tsv"
NA="Python-only API"
for row in $(grep -o -E '^\| *P2-[0-9]+ ' "$REPO/docs/decisions.md" 2>/dev/null | grep -o -E 'P2-[0-9]+' | sort -u); do
    NA="$NA|deviation: $row"
done
CHECKLIST_FINAL="${PHASE2_FINAL:-0}" CHECKLIST_FINAL_EXEMPT="phase-3 phase-5 protost-fd" \
    checklist_run "$TABLE" "$REPO/docs/superpowers/plans/2026-12-19-phase2-registry-read.md" 2 16 1 \
    "$NA" registry_check "phase-3 phase-5 protost-fd" || exit 1

CASES="$REPO/tests/conformance/vectors-resolution/cases.json"
[[ -f "$CASES" ]] || { echo "NOTE: no resolution vectors yet ($CASES)"; exit 0; }
python3 -I - "$TABLE" "$CASES" <<'PY'
import json, sys
table, cases = sys.argv[1], sys.argv[2]
rows = {}
for line in open(table, encoding="utf-8"):
    if line.strip() and not line.startswith("#"):
        key, status, a, _ = line.rstrip("\n").split("\t")
        rows[key] = (status, a)
errors, sources = [], set()
for case in json.load(open(cases, encoding="utf-8")):
    source = case["source"]
    if "::" not in source:
        continue                                    # a vector space, not a test function
    key = source.split("/")[-1]
    sources.add(key)
    status = rows.get(key)
    if status is None:
        errors.append("case %s: %s has no row" % (case["id"], key))
    elif not (status[0] == "ported" or (status[0] == "deferred" and status[1] in ("3", "4", "5"))):
        errors.append("case %s: %s is %s %s, not deferred to Task 3, 4 or 5" % ((case["id"], key) + status))
for e in errors:
    print("FAIL: " + e)
print("resolution vectors: %d test functions recorded" % len(sources))
sys.exit(1 if errors else 0)
PY
