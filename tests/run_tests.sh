#!/usr/bin/env bash
# protoBaseST test runner.
#
# Usage: tests/run_tests.sh [--audit] [path...]     (default: tests/ and examples/, less tests/audit)
#
# tests/audit holds the cluster's timer audit (every timer row at 1/10, 10x and skewed, 3420
# simulator runs, some three hours serially): a run of its own. It runs only when a path names it
# or a file in it (tests/run_tests.sh tests/audit), or with --audit, which adds tests/audit to the
# paths run (the default set when no path is given). Every other run skips it; its index,
# tests/unit/sim_timer_audit.st, stays in the default run and fails when an audit file is missing,
# stale or extra. The audit's files run with tests/unit on STPATH (they import the simulator's
# helpers, _sim and _round, by name); by hand: cd tests/audit and
# STPATH=<repo>/src:<repo>/tests/unit protost --print-last <file>.
#
# Environment:
#   PROTOST         the protost binary (default: protost)
#   PROTOBASE_REPO  a ProtoBase checkout (default: ../ProtoBase), used by the vector fetch and by
#                   tests/unit/cluster_checklist.sh. The runner always exports it (the default
#                   when unset), and records in PROTOBASE_REPO_EXPLICIT whether the caller set it
#                   (1) or not (empty): a test that needs the checkout skips (exit 77) when the
#                   default path is missing and nobody named one, and fails when the checkout was
#                   named explicitly but is missing or wrong. A caller may set
#                   PROTOBASE_REPO_EXPLICIT itself; the runner keeps a value it is given.
#   PHASE2_FINAL, PHASE3_FINAL, PHASE4_FINAL, STRICT
#                   the final modes of the closed phases' checklists and rule map and of
#                   tests/conformance/rc6_sections.sh; 1 (on) unless the caller sets 0
#   PHASE5_FINAL    the final mode of phase 5 (its seven checklists and the rule map's deferred rows);
#                   off unless the caller sets 1, until the phase's verification
#   RUN_TIMEOUT     seconds allowed per test (default 600: the simulator tests of the cluster
#                   take up to about 4 minutes each on a loaded machine)
#
# Each *.st file is a protoST program run with its own directory as the working directory and
# STPATH=<repo>/src. Its first line (second after a "#!" line) is a directive:
#   "EXPECT: <text>"        exit 0, and the last non-empty stdout line equals <text>
#   "EXPECT-ERROR: <text>"  non-zero exit, and the error output contains <text> (text optional)
# A successful run whose last line starts with "SKIP: " counts as skipped. A passing test may also
# print justified per-item skips (lines starting with "SKIP: " before its last line): they are
# shown under its PASS line, so a skip is always visible where the run is read.
# A failed *.st test's stdout lines that start with "FAIL" (the checks it reported failed) are shown
# under its FAIL line, so a failure seen once names its check.
# Each *.sh file passes with exit 0, is skipped with exit 77, and fails otherwise. The lines of a
# passing *.sh file's output that start with "NOTE: " or "SKIP: " are shown under its PASS line (a workaround
# a test relies on is stated where the run is read, never hidden).
# "EXPECT-ERROR" needs a text (an error class or message): the bare form is a test failure, and so
# is a module parse error that the text does not name, so a broken import cannot pass.
# A path argument that does not exist, or a run that finds no test, fails.
# Files whose name starts with "_" are helpers. The tooling scripts tests/run_tests.sh,
# tests/interop/env.sh, tests/interop/env_rc4.sh, tests/interop/env_rc6.sh, tests/interop/setup_venv.sh, tests/interop/setup_venv_rc6.sh, tests/interop/setup_venv_numpy.sh and tests/conformance/fetch_vectors.sh, tests/conformance/fetch_query_vectors.sh, tests/conformance/fetch_vector_math_vectors.sh, tests/conformance/fetch_resolution_vectors.sh, tests/conformance/fetch_expression_text_vectors.sh, tests/conformance/fetch_method_answer_vectors.sh, tests/conformance/fetch_semantic_counts.sh, tests/conformance/fetch_decimal_vectors.sh,
# tests/interop/rc6_semantic_corpus.sh tests/interop/rc6_semantic_replay.sh (it takes the directory to fill as an argument),
# tests/interop/rc6_pending_replay.sh (it takes --mode; its tests are rc6_pending_replay_{group,cluster}.sh) and
# rc6_pending_replay_standalone.sh (a developer's check: the standalone run is the full replay's),
# tests/unit/pending_calls_{group,cluster}.st (retired in the fix wave, ledger line 280: rc6_pending_replay_{group,cluster}.sh
# run the same cases in the same modes and cross every step too; their removal, with _task17modes.st, is owed),
# tests/conformance/fetch_semantic_write_counts.sh, tests/interop/st_semantic_to_py.sh (it takes a program and a scenario, or --written and a space;
# st_semantic_to_py_selftest.sh is its test), tests/lib/checklist_rows.sh (exact
# paths) and the directories .venv, .venv-rc6, .venv-rc6.stale, .venv-numpy, out and fixtures are never run as tests. So are the step
# scripts of the ERP demo, examples/erp/{2_payments,3_tag,4_report}.st: they take the database
# directory as an argument and run, in order, under examples/erp/run_demo.sh (which is the test). So are
# the programs of model chapter M8 that read the database examples/model/build_modules.py writes with
# proto_db, examples/model/08_modules_and_extension_{1_simple,2_realistic,3_edge,exercises}.st: they run under
# examples/model/run_with_modules_database.sh (which is the test, and builds the database), example 2
# included since phase 3 removed its guard. So are the programs of model chapters M0 to M6,
# examples/model/0[0-6]_*.st, which read the databases examples/model/build_erp.py and build_python_rule.py
# write with proto_db: they run under examples/model/run_with_erp_database.sh (it builds both), which takes
# chapter numbers and so is excluded too; its two tests are examples/model/run_with_erp_database_00_03.sh and
# run_with_erp_database_04_06.sh, which run it for chapters 00 to 03 and 04 to 06.
# So is examples/model/g6_demo.st, the Smalltalk half of the G6 demonstration: it takes the space and a directory
# as arguments and runs under examples/model/g6_demo.sh (which is the test, and builds the database).
# tests/unit/semantic_loading.st is run in parts, by tests/unit/semantic_loading_part<n>.sh (whole, it is too long).
# tests/interop/concurrency_scenarios_crossed.sh is run in parts too, by concurrency_scenarios_crossed_part<n>.sh, and
# then by concurrency_scenarios_crossed_summary.sh, which reads the parts' results (it sorts after them).
# tests/interop/semantic_refusals_crossed.sh is run in parts too, by semantic_refusals_crossed_part<n>.sh (phase 5, Task 19).
# The lessons of examples/tutorial are ordinary tests (each .st ends with '<lesson> ok (N checks)',
# its EXPECT line); their helpers start with "_", and lesson 11 is a .sh test.
set -u

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROTOST="${PROTOST:-protost}"
case "$PROTOST" in
    */*) PROTOST="$(cd "$(dirname "$PROTOST")" && pwd)/$(basename "$PROTOST")" ;;
    *) PROTOST="$(command -v "$PROTOST" || echo "$PROTOST")" ;;
esac
if [[ ! -x "$PROTOST" ]]; then
    echo "FAIL: protost binary not executable: $PROTOST" >&2
    exit 1
fi
export PROTOST
export PROTOBASE_REPO_EXPLICIT="${PROTOBASE_REPO_EXPLICIT-${PROTOBASE_REPO:+1}}"
export PROTOBASE_REPO="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
export STPATH="$REPO/src${STPATH:+:$STPATH}"
# The closed phases' final modes are the default (finding N7 of the phase-3 final review): a checklist row
# re-deferred to a closed phase's task, or a 'planned:' row of rc6_sections.tsv, fails a default run. A caller
# may set any of them to 0, as a phase's own work in progress does for its rows.
export PHASE2_FINAL="${PHASE2_FINAL-1}" PHASE3_FINAL="${PHASE3_FINAL-1}" PHASE4_FINAL="${PHASE4_FINAL-1}" STRICT="${STRICT-1}"
TIMEOUT="${RUN_TIMEOUT:-600}"

AUDIT="$REPO/tests/audit"
with_audit=0
if [[ "${1:-}" == --audit ]]; then
    with_audit=1; shift
fi
if [[ $# -eq 0 ]]; then
    set -- "$REPO/tests"
    [[ -d "$REPO/examples" ]] && set -- "$@" "$REPO/examples"
fi
[[ $with_audit -eq 1 ]] && set -- "$@" "$AUDIT"

files=()
missing=0
for p in "$@"; do
    if [[ ! -e "$p" ]]; then
        echo "FAIL: no such path: $p"; missing=$((missing + 1)); continue
    fi
    p="$(cd "$(dirname "$p")" && pwd)/$(basename "$p")"
    p="${p%/.}"
    if [[ -d "$p" ]]; then
        # tests/audit only when this path is tests/audit or inside it (--audit adds it as a path).
        skip_audit="$AUDIT"
        [[ "$p" == "$AUDIT" || "$p" == "$AUDIT"/* ]] && skip_audit=""
        while IFS= read -r f; do files+=("$f"); done < <(
            find "$p" \( -name .venv -o -name .venv-rc6 -o -name .venv-rc6.stale -o -name .venv-numpy -o -name out -o -name fixtures -o -path "${skip_audit:-/nonexistent}" \) -prune -o -type f \
                \( -name '*.st' -o -name '*.sh' \) ! -name '_*' \
                -print | sort)
    else
        files+=("$p")
    fi
done
TOOLING=" tests/run_tests.sh tests/interop/env.sh tests/interop/env_rc4.sh tests/interop/env_rc6.sh tests/interop/setup_venv.sh tests/interop/setup_venv_rc6.sh tests/interop/setup_venv_numpy.sh tests/conformance/fetch_vectors.sh tests/conformance/fetch_query_vectors.sh tests/conformance/fetch_vector_math_vectors.sh tests/conformance/fetch_resolution_vectors.sh tests/conformance/fetch_catalog_resolution_vectors.sh tests/conformance/fetch_method_answer_vectors.sh tests/conformance/fetch_expression_text_vectors.sh tests/conformance/fetch_semantic_counts.sh tests/conformance/fetch_semantic_write_counts.sh tests/conformance/fetch_decimal_vectors.sh tests/conformance/fetch_computed_vectors.sh tests/conformance/fetch_compose_vectors.sh tests/conformance/fetch_statement_vectors.sh tests/conformance/fetch_migration_vectors.sh tests/conformance/fetch_store_vectors.sh tests/conformance/fetch_concurrency_scenarios.sh tests/conformance/fetch_rkd_seeds.sh tests/conformance/fetch_rkd_v4_seeds.sh tests/interop/rc6_semantic_corpus.sh tests/interop/rc6_semantic_replay.sh tests/interop/rc6_pending_replay.sh tests/interop/rc6_pending_replay_standalone.sh tests/unit/pending_calls_group.st tests/unit/pending_calls_cluster.st tests/interop/st_semantic_to_py.sh tests/interop/concurrency_scenarios_crossed.sh tests/interop/semantic_refusals_crossed.sh tests/lib/checklist_rows.sh tests/unit/semantic_loading.st examples/erp/2_payments.st examples/erp/3_tag.st examples/erp/4_report.st examples/model/run_with_erp_database.sh examples/model/00_why_a_model_1_simple.st examples/model/00_why_a_model_2_realistic.st examples/model/00_why_a_model_3_edge.st examples/model/00_why_a_model_exercises.st examples/model/01_ask_the_model_1_simple.st examples/model/01_ask_the_model_2_realistic.st examples/model/01_ask_the_model_3_edge.st examples/model/01_ask_the_model_exercises.st examples/model/02_things_and_kinds_1_simple.st examples/model/02_things_and_kinds_2_realistic.st examples/model/02_things_and_kinds_3_edge.st examples/model/02_things_and_kinds_exercises.st examples/model/03_relations_and_roles_1_simple.st examples/model/03_relations_and_roles_2_realistic.st examples/model/03_relations_and_roles_3_edge.st examples/model/03_relations_and_roles_exercises.st examples/model/04_what_is_computed_1_simple.st examples/model/04_what_is_computed_2_realistic.st examples/model/04_what_is_computed_3_edge.st examples/model/04_what_is_computed_exercises.st examples/model/05_asking_well_1_simple.st examples/model/05_asking_well_2_realistic.st examples/model/05_asking_well_3_edge.st examples/model/05_asking_well_exercises.st examples/model/06_history_1_simple.st examples/model/06_history_2_realistic.st examples/model/06_history_3_edge.st examples/model/06_history_exercises.st examples/model/08_modules_and_extension_1_simple.st examples/model/08_modules_and_extension_2_realistic.st examples/model/08_modules_and_extension_3_edge.st examples/model/08_modules_and_extension_exercises.st examples/model/g6_demo.st "
kept=()
for f in "${files[@]}"; do
    [[ "$TOOLING" == *" ${f#"$REPO"/} "* ]] || kept+=("$f")
done
files=()
for f in "${kept[@]}"; do
    # Each test once, in order, when paths overlap (--audit tests/audit).
    [[ " ${files[*]} " == *" $f "* ]] || files+=("$f")
done

passed=0; failed=0; skipped=0
rel() { printf '%s' "${1#"$REPO"/}"; }

run_st() {
    local file="$1" dir base line directive mode expected out err rc last
    dir="$(dirname "$file")"; base="$(basename "$file")"
    line="$(head -n 1 "$file")"
    [[ "$line" == '#!'* ]] && line="$(sed -n 2p "$file")"
    directive="${line#\"}"; directive="${directive%\"}"
    directive="${directive#"${directive%%[![:space:]]*}"}"
    directive="${directive%"${directive##*[![:space:]]}"}"
    case "$directive" in
        EXPECT-ERROR:*) mode=error; expected="${directive#EXPECT-ERROR:}"; expected="${expected# }"
            if [[ -z "$expected" ]]; then
                echo "FAIL: $(rel "$file"): EXPECT-ERROR needs the expected error text"; return 1
            fi ;;
        EXPECT-ERROR)   echo "FAIL: $(rel "$file"): EXPECT-ERROR needs the expected error text"; return 1 ;;
        EXPECT:*)       mode=value; expected="${directive#EXPECT:}"; expected="${expected# }" ;;
        *) echo "FAIL: $(rel "$file"): no directive on the first line"; return 1 ;;
    esac
    err="$(mktemp)"
    # The audit's files import the simulator's helpers by name from tests/unit (one name per
    # helper, so a module is loaded once).
    local path="$STPATH"
    [[ "$dir" == "$AUDIT" || "$dir" == "$AUDIT"/* ]] && path="$STPATH:$REPO/tests/unit"
    out="$(cd "$dir" && STPATH="$path" timeout "$TIMEOUT" "$PROTOST" --print-last "$base" </dev/null 2>"$err")"
    rc=$?
    local errtext; errtext="$(tr -d '\000' < "$err")"; rm -f "$err"
    last="$(printf '%s\n' "$out" | grep -v '^[[:space:]]*$' | tail -n 1)"
    if [[ $rc -eq 0 && "$last" == "SKIP: "* ]]; then
        echo "SKIP: $(rel "$file"): ${last#SKIP: }"; return 77
    fi
    if [[ $mode == value ]]; then
        if [[ $rc -eq 0 && "$last" == "$expected" ]]; then
            echo "PASS: $(rel "$file")"
            printf '%s\n' "$out" | grep '^SKIP: ' | sed 's/^/    /'
            return 0
        fi
        echo "FAIL: $(rel "$file"): expected [$expected], got exit=$rc last=[$last] stderr=[$errtext]"
        # The checks the test reported failed (_check.st 'FAIL <label>', _lesson.st 'FAIL - <label>'), so a
        # failure that happens once names its check in the log.
        printf '%s\n' "$out" | grep '^FAIL' | head -n 20 | sed 's/^/    /'
        return 1
    fi
    if [[ $rc -ge 124 ]]; then
        echo "FAIL: $(rel "$file"): crashed or timed out (exit=$rc)"; return 1
    fi
    if [[ "$errtext" == *"module parse errors"* && "$expected" != *"parse error"* ]]; then
        echo "FAIL: $(rel "$file"): a module parse error, not the expected error [$expected]: $errtext"; return 1
    fi
    if [[ $rc -ne 0 && "$errtext" == *"$expected"* ]]; then
        echo "PASS: $(rel "$file")"; return 0
    fi
    echo "FAIL: $(rel "$file"): expected an error containing [$expected], got exit=$rc stderr=[$errtext]"
    return 1
}

run_sh() {
    local file="$1" out rc
    out="$(cd "$(dirname "$file")" && timeout "$TIMEOUT" bash "$file" </dev/null 2>&1)"
    rc=$?
    case $rc in
        0)  echo "PASS: $(rel "$file")"
            printf '%s\n' "$out" | grep -E '^(NOTE|SKIP): ' | sed 's/^/    /'
            return 0 ;;
        77) echo "SKIP: $(rel "$file"): $(printf '%s\n' "$out" | grep -v '^[[:space:]]*$' | tail -n 1)"; return 77 ;;
        *)  echo "FAIL: $(rel "$file"): exit=$rc: $(printf '%s\n' "$out" | tail -n 3 | tr '\n' ' ')"; return 1 ;;
    esac
}

for f in "${files[@]}"; do
    case "$f" in
        *.st) run_st "$f" ;;
        *.sh) run_sh "$f" ;;
    esac
    case $? in
        0) passed=$((passed + 1)) ;;
        77) skipped=$((skipped + 1)) ;;
        *) failed=$((failed + 1)) ;;
    esac
done

failed=$((failed + missing))
if [[ $((passed + failed + skipped)) -eq 0 ]]; then
    echo "FAIL: no tests found"; failed=1
fi
echo "passed $passed, failed $failed, skipped $skipped"
[[ $failed -eq 0 ]]
