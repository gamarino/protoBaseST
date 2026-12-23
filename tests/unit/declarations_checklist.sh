#!/usr/bin/env bash
# The checklist of proto_db's semantic declaration and expression tests (rc6 parity programme; written in
# phase 2, plan docs/superpowers/plans/2026-12-19-phase2-registry-read.md, Task 9b, decisions P2-9 and
# P2-11, which brought the declaration side forward from phase 3; switched to the phase-3 plan
# docs/superpowers/plans/2026-12-20-phase3-semantic-read.md by its Task 1, pre-flight F14): every test
# function of the four files listed below, at the tag v2.0.0rc6, has one row in declarations_checklist.tsv,
# and every row is one of:
#   ported    <protoBaseST .st/.sh test file, repo-relative>  <check label>   the file exists and the
#                                                    label is one of its check labels, whole (see
#                                                    tests/lib/checklist_rows.sh)
#   deferred  <task 2..22 of the phase-3 plan, letters included (2b, 12a, 12b, 14a, 14b)>  <reason>
#                                                    the task that ports it (the plan has a
#                                                    '### Task <id>:' heading for it), by subject: 6
#                                                    Decimal, 7 evaluation and kinds, 8 composition and
#                                                    compose.describe, 12a fields and implicit parents,
#                                                    12b members, 14a to_planner and query checks
#   deferred  <phase-5 | phase-6>  <reason>          a later phase of the programme ports it: phase 5
#                                                    intents run in a session and the other writes,
#                                                    phase 6 the agent beyond the step-6 subset
#   deferred  <phase4:n>  <reason>                   a row phase 4 re-routes to a task of its plan
#                                                    (PHASE4_FINAL=1 makes it an error)
#   n/a       <Python-only API | deviation: P2-<n> | deviation: P3-<n>>  <reason>   it does not apply to
#                                                    the port (Python callables, functools, str
#                                                    subclasses, inspect signatures, Python class
#                                                    machinery); a 'deviation: P<phase>-<n>' reason is
#                                                    accepted once docs/decisions.md has that row
# Columns are tab-separated: proto_db file::function, status, then the two fields above. Blank lines and
# lines starting with '#' are comments. The rules (missing row, unknown row, duplicate, malformed, missing
# file, label not a whole check label, reasons of at least six words) and the output are those of
# tests/lib/checklist_rows.sh. With PHASE3_FINAL=1 (the phase-3 verification, plan Task 22) a row still
# deferred to a task of the phase-3 plan is an error; rows deferred to phase-5 or phase-6 stay.
# PHASE2_FINAL=1 (the phase-2 verification) is accepted and ignored: the script never reads it. The
# phase-2 condition, no row deferred to a phase-2 task, is satisfied by construction, since a numbered
# deferral now names a task of the phase-3 plan.
#
# The expression text vectors (tests/conformance/vectors-expression-text/cases.json, recorded by
# tests/interop/py_rc6_expression_text_vectors.py) are checked against this table too: every case whose
# source is a test function names one whose row is ported or deferred to a task of the phase-3 plan (a
# test that also evaluates, whose static part the vectors record).
#
# The checkout is only read; without one at the default path, and none named, the check is skipped
# (exit 77); a named one that is missing or lacks the tag is a failure. A .sh test names its check labels
# in lines `declarations_check '<label>'`.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
TAG=v2.0.0rc6
source "$REPO/tests/lib/checklist_rows.sh"
checklist_prepare

checklist_list \
    tests/unit/test_semantic_expressions.py tests/unit/test_semantic_descriptors.py \
    tests/unit/test_semantic_classes.py tests/unit/test_semantic_compose.py

TABLE="$HERE/declarations_checklist.tsv"
# A row whose subject phase 4 replaces is re-routed to a task of the phase-4 plan ("phase4:<n>"); it is
# an error only under PHASE4_FINAL=1 (none is re-routed today).
CHECKLIST_EXTRA_NAMED="$(checklist_phase4_ids)"
CHECKLIST_EXTRA_EXEMPT="$CHECKLIST_EXTRA_NAMED"
if [[ "${PHASE4_FINAL:-0}" == 1 ]]; then CHECKLIST_EXTRA_EXEMPT=""; PHASE3_FINAL=1; fi
checklist_run_phase3 "$TABLE" declarations_check || exit 1

CASES="$REPO/tests/conformance/vectors-expression-text/cases.json"
[[ -f "$CASES" ]] || { echo "FAIL: no expression text vectors ($CASES)"; exit 1; }
python3 -I - "$TABLE" "$CASES" <<'PY'
import json, re, sys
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
        continue                                    # a corpus module or protoBaseST's own cases
    key = source.split("/")[-1]
    sources.add(key)
    status = rows.get(key)
    if status is None:
        errors.append("case %s: %s has no row" % (case["id"], key))
    elif not (status[0] == "ported" or (status[0] == "deferred" and re.fullmatch(r"[0-9]+[a-z]?", status[1]))):
        errors.append("case %s: %s is %s %s, not ported or deferred to a task of the phase-3 plan" % ((case["id"], key) + status))
for e in errors:
    print("FAIL: " + e)
print("expression text vectors: %d test functions recorded" % len(sources))
sys.exit(1 if errors else 0)
PY
