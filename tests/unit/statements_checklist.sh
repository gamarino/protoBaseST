#!/usr/bin/env bash
# The checklist of proto_db's semantic statement, definition-change, data-module and note tests (rc6 parity programme, phase 3, the semantic layer's read
# side; plan docs/superpowers/plans/2026-12-20-phase3-semantic-read.md, Task 1): every test function of the
# 13 files listed below, at the tag v2.0.0rc6, has one row in statements_checklist.tsv, and every row is one of:
#   ported    <protoBaseST .st/.sh test file, repo-relative>  <check label>   the file exists and the
#                                                    label is one of its check labels, whole (see
#                                                    tests/lib/checklist_rows.sh)
#   deferred  <task 2..22 of the phase-3 plan, letters included (2b, 12a, 12b, 14a, 14b)>  <reason>
#                                                    the task that ports it (the plan has a
#                                                    '### Task <id>:' heading for it), assigned by subject
#                                                    as the plan's Task 1 states
#   deferred  <phase-5 | phase-6>  <reason>          a later phase of the programme ports it: phase 5 the
#                                                    writes of the semantic layer (create, update,
#                                                    install, promote, backfill, audit as a write,
#                                                    declare_type as a write, supersede, statement
#                                                    writes), phase 6 the agent beyond the step-6 subset,
#                                                    reports, coverage and MCP
#   n/a       <Python-only API | deviation: P2-<n> | deviation: P3-<n>>  <reason>   it does not apply to
#                                                    the port; a 'deviation: P<phase>-<n>' reason is
#                                                    accepted once docs/decisions.md has that row
# A test that writes only to set up a read is deferred to the read's task: its port reads a space built
# by Python. Columns are tab-separated: proto_db file::function, status, then the two fields above. Blank
# lines and lines starting with '#' are comments. The rules (missing row, unknown row, duplicate,
# malformed, missing file, label not a whole check label, reasons of at least six words) and the output
# are those of tests/lib/checklist_rows.sh. With PHASE3_FINAL=1 (the phase's verification, plan Task 22)
# a row still deferred to a task of this plan is an error; rows deferred to phase-5 or phase-6 stay.
#
# The checkout is only read; without one at the default path, and none named, the check is skipped
# (exit 77); a named one that is missing or lacks the tag is a failure. A .sh test names its check labels
# in lines `statements_check '<label>'`.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
TAG=v2.0.0rc6
source "$REPO/tests/lib/checklist_rows.sh"
checklist_prepare

checklist_list \
    tests/unit/test_semantic_statements.py tests/unit/test_semantic_statement_kinds.py tests/unit/test_semantic_statement_cache.py \
    tests/unit/test_semantic_definition_changes.py tests/unit/test_semantic_caveat_dependencies.py tests/unit/test_semantic_concept_names.py \
    tests/unit/test_semantic_concept_audit.py tests/unit/test_semantic_data_modules.py tests/unit/test_semantic_data_types.py \
    tests/unit/test_semantic_notes.py tests/concurrency/test_semantic_statements_concurrency.py tests/concurrency/test_semantic_data_modules_concurrency.py \
    tests/concurrency/test_semantic_concept_audit_concurrency.py

TABLE="$HERE/statements_checklist.tsv"
NA="Python-only API"
for row in $(grep -o -E '^\| *P[23]-[0-9]+ ' "$REPO/docs/decisions.md" 2>/dev/null | grep -o -E 'P[23]-[0-9]+' | sort -u); do
    NA="$NA|deviation: $row"
done
CHECKLIST_FINAL="${PHASE3_FINAL:-0}" CHECKLIST_FINAL_EXEMPT="phase-5 phase-6" \
    checklist_run "$TABLE" "$REPO/docs/superpowers/plans/2026-12-20-phase3-semantic-read.md" 2 22 1 \
    "$NA" statements_check "phase-5 phase-6" || exit 1
