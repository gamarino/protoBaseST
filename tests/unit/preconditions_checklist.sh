#!/usr/bin/env bash
# The checklist of proto_db's tests of the precondition model (rc6 parity programme, phase 4; plan
# docs/superpowers/plans/2026-12-23-phase4-preconditions-v7-writes.md, Task 2): every test function of
# the areas below, at the tag v2.0.0rc6, has one row in preconditions_checklist.tsv, and every row is
# one of:
#   ported    <protoBaseST .st/.sh test file, repo-relative>  <check label>   the file exists and the
#                                                    label is one of its check labels, whole (see
#                                                    tests/lib/checklist_rows.sh); "ported" means
#                                                    rc6's own assertions are checked there
#   deferred  <task 2..24 of the phase-5 plan>  <reason>
#                                                    the task of
#                                                    docs/superpowers/plans/2026-12-27-phase5-semantic-writes.md
#                                                    that ports it: the latest, in that plan's execution
#                                                    order (13 before 12), among the operations the rc6 body
#                                                    exercises (its Task 1, pre-flight F4)
#   deferred  <phase-6 | phase-7>  <reason>          a later phase of the programme ports it
#   n/a       <Python-only API | never had the intents mode | deviation: IQ3 | deviation: DV1 |
#              deviation: P<phase>-<n>>  <reason>           it does not apply to the port
# Columns are tab-separated: proto_db file::function, status, then the two fields above.
#
# Areas (pre-flight F9, F10):
#   - the files of the plan's "What the reference says" table, without test_cluster_transactions.py,
#     which cluster_checklist owns;
#   - the five tests/concurrency/test_cluster_* files rc6 modified (test_cluster_preconditions.py is
#     in the table);
#   - test_concurrency_scenarios.py, test_read_paths.py, test_format_v7.py,
#     test_no_user_code_under_lock.py, test_intents_removed.py, test_standalone_group_commit.py;
#   - of the collection, error, format and verifier files, only the functions v2.0.0rc4..v2.0.0rc6
#     added or changed (the function's source, decorators included, differs, or a module-level list
#     that parametrizes it does: test_errors.py).
#
# PHASE5_FINAL=1 (the
# phase-5 verification) makes a row deferred to phase-5 or to a task of that plan an error; rows deferred to
# phase-6 or phase-7 stay (decision P5-8). PHASE4_FINAL is not read here: a row deferred to a task of the
# phase-4 plan can no longer be written, since a numbered deferral now names a task of the phase-5 plan. The
# checkout is only read; without one at the
# default path, and none named, the check is skipped (exit 77). A .sh test names its check labels in
# lines `preconditions_check '<label>'`.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
TAG=v2.0.0rc4
source "$REPO/tests/lib/checklist_rows.sh"
checklist_prepare
TAG=v2.0.0rc6
checklist_prepare

# The functions added or changed between the two tags, as <path>::<function> arguments.
CHANGED="$(python3 -I - "$PB" \
    tests/unit/test_dictionary.py tests/unit/test_hash_dictionary.py tests/unit/test_list.py \
    tests/unit/test_set.py tests/unit/test_counted_set.py tests/unit/test_repeated_keys_dictionary.py \
    tests/unit/test_collection_base.py tests/unit/test_collection_contract.py tests/unit/test_errors.py \
    tests/unit/test_format.py tests/unit/test_format_features.py tests/unit/test_verify.py <<'PY'
import ast, subprocess, sys
pb = sys.argv[1]

def read(tag, path):
    return subprocess.run(["git", "-C", pb, "show", "%s:%s" % (tag, path)], check=True,
                          capture_output=True, text=True).stdout

def functions(source):
    lines, found = source.splitlines(), {}
    tree = ast.parse(source)
    lists = {t.id: ast.dump(n.value) for n in tree.body if isinstance(n, ast.Assign)
             for t in n.targets if isinstance(t, ast.Name)}
    for node in ast.walk(tree):
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)) and node.name.startswith("test_"):
            start = min([node.lineno] + [d.lineno for d in node.decorator_list])
            used = sorted(lists[n.id] for d in node.decorator_list for n in ast.walk(d)
                          if isinstance(n, ast.Name) and n.id in lists)
            found[node.name] = (start, "\n".join(lines[start - 1:node.end_lineno]), used)
    return found

for path in sys.argv[2:]:
    old, new = functions(read("v2.0.0rc4", path)), functions(read("v2.0.0rc6", path))
    for name, (start, text, used) in sorted(new.items(), key=lambda item: item[1][0]):
        if name not in old or old[name][1:] != (text, used):
            print("%s::%s" % (path, name))
PY
)" || { echo "FAIL: cannot compare the test files of the two tags"; exit 1; }
[[ -n "$CHANGED" ]] || { echo "FAIL: no changed test function found between the tags"; exit 1; }

U=tests/unit
C=tests/concurrency
checklist_list \
    $U/test_preconditions_core.py $U/test_precondition_roots.py $U/test_precondition_mutables.py \
    $U/test_precondition_dictionary.py $U/test_precondition_sets.py $U/test_precondition_list.py \
    $U/test_precondition_indexes.py $U/test_precondition_ranges.py $U/test_linked_collections.py \
    $U/test_tree_diff.py $U/test_prepass.py $U/test_extractor_purity.py $U/test_index_catch_up.py \
    $U/test_unique_index.py $U/test_transactions.py $U/test_mutable_object.py \
    $U/test_transaction_contract.py $U/test_transactions_snapshot_mutable.py \
    $C/test_serializability.py $C/test_cluster_preconditions.py $C/test_counters.py \
    $C/test_cluster_contention.py $C/test_cluster_overlapped_append.py $C/test_cluster_permit_hot_key.py \
    $C/test_cluster_records_with_roots.py $C/test_cluster_safety.py \
    tests/conformance/test_concurrency_scenarios.py $U/test_read_paths.py $U/test_format_v7.py \
    $U/test_no_user_code_under_lock.py $U/test_intents_removed.py $C/test_standalone_group_commit.py \
    $CHANGED

checklist_run_phase5 "$HERE/preconditions_checklist.tsv" preconditions_check
