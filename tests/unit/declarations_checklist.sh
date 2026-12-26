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
#   deferred  <task 2..24 of the phase-5 plan>  <reason>
#                                                    the task of
#                                                    docs/superpowers/plans/2026-12-27-phase5-semantic-writes.md
#                                                    that ports it: the latest, in that plan's execution
#                                                    order (13 before 12), among the operations the rc6 body
#                                                    exercises (its Task 1, pre-flight F4)
#   deferred  <phase-6 | phase-7>  <reason>          a later phase of the programme ports it
#   n/a       <Python-only API | deviation: P<2..5>-<n>>  <reason>   it does not apply to
#                                                    the port (Python callables, functools, str
#                                                    subclasses, inspect signatures, Python class
#                                                    machinery); a 'deviation: P<phase>-<n>' reason is
#                                                    accepted once docs/decisions.md has that row
# Columns are tab-separated: proto_db file::function, status, then the two fields above. Blank lines and
# lines starting with '#' are comments. The rules (missing row, unknown row, duplicate, malformed, missing
# file, label not a whole check label, reasons of at least six words) and the output are those of
# tests/lib/checklist_rows.sh. With PHASE5_FINAL=1 (the phase-5
# verification) a row still deferred to phase-5 or to a task of that plan is an error; rows deferred to
# phase-6 or phase-7 stay (decision P5-8).
# PHASE2_FINAL and PHASE3_FINAL (the verifications of closed phases) are not read: a numbered deferral
# now names a task of the phase-5 plan.
#
# The expression text vectors (tests/conformance/vectors-expression-text/cases.json, recorded by
# tests/interop/py_rc6_expression_text_vectors.py) are checked against this table too: every case whose
# source is a test function names one whose row is ported or deferred to a task of the phase-5 plan (a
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
checklist_run_phase5 "$TABLE" declarations_check || exit 1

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
        errors.append("case %s: %s is %s %s, not ported or deferred to a task of the phase-5 plan" % ((case["id"], key) + status))
for e in errors:
    print("FAIL: " + e)
print("expression text vectors: %d test functions recorded" % len(sources))
sys.exit(1 if errors else 0)
PY
