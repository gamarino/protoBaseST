#!/usr/bin/env bash
# proto_db v2.0.0rc6's 96 concurrency scenarios across runtimes, in both roles (phase 4, Task 18; rc6 spec R60 and
# R61). The scenarios are rc6's data, vendored and pinned in tests/conformance/vectors-concurrency/ (scenarios.json,
# SHA256SUMS; fetch_concurrency_scenarios.sh). For every scenario, on a new directory whose space, database 'db' and
# base rc6 builds (py_scenario.py setup: rc6's new_database_once and seed), two crossed runs:
#   run 1 (py-a-st-b): Python A, protoBaseST B;
#   run 2 (st-a-py-b): protoBaseST A, Python B.
# Every scenario's order is B then A, so A is the outer process: it opens A and runs A's operations, runs B to
# completion as a subprocess (B opens, runs its operations and commits), runs rc6's state of the space after that
# first commit to completion (py_scenario.py state), then commits A (py_scenario.py a or _st_scenario.st a). Then
# py_scenario.py check, run to completion, compares with rc6's own notation: the first commit published; a conflict
# names the expected fields of the unit as exact JSON text (10 is not 10.0) and the database 'db', and the state rc6
# reads is still the one after the first commit; an expected state is the state rc6 reads, as exact JSON text. Then
# the space, which protoBaseST wrote (B in run 1, A in run 2), passes proto_db rc6's verifier and its dump equals
# protoBaseST's (_rc6_verify_dumps.sh: py_verify.py, _st_rc6_dump.st, compare_dumps.py --exact).
# Every step is a process run to completion, so nothing depends on timing (the discipline of concurrency.sh).
# rc6's test code (test_concurrency_scenarios.py's build, seed, run_op, state, _unit and _text; new_database_once)
# runs only through the phase's extraction recipe: rc6's tests/ extracted with git archive into a new mktemp -d
# directory, kept (the end-of-phase cleanup lists it), first on PYTHONPATH after the rc6 venv; py_scenario.py verify
# checks that the vendored scenario file is byte for byte the one rc6's runner loads.
#
# Excluded, by P4-10 (protoBaseST keeps PBRepeatedKeysDictionary read only, R58): the roles where protoBaseST would
# write a RepeatedKeysDictionary, that is where its side's operations write a root whose base is one. They are
# computed from the data and pinned (EXCLUDED below): rkd_records_compose in both roles,
# rkd_key_recreated_keeps_the_exact_form with protoBaseST as A, and rkd_get_at_conflicts_with_record_change,
# rkd_get_conflicts_with_record_removal and rkd_has_other_key_composes with protoBaseST as B. --measure-excluded
# runs exactly those roles and passes when each fails because protoBaseST cannot write the RepeatedKeysDictionary.
# Pinned per role: run 1 92 crossed runs, run 2 94 (96 x 2 = 192, less the 6 excluded: 186).
#
# Usage:
#   concurrency_scenarios_crossed.sh --part i/n [--results DIR]
#       runs part i of n (the scenarios whose 0-based index k has k mod n = i - 1: a partition by construction), both
#       roles, and writes DIR/part-<i>-of-<n>.tsv: the fingerprint of the code under test and every run's role,
#       scenario and outcome ('passed' or 'excluded'), or 'failed' when a run of the part failed. The runner runs the
#       4 parts as concurrency_scenarios_crossed_part<i>.sh, each well under its 600 s (all 192 runs in one process
#       would not fit).
#   concurrency_scenarios_crossed.sh --summary [--parts n] [--results DIR]
#       reads the n parts (default 4; concurrency_scenarios_crossed_summary.sh, which the runner runs after the parts:
#       the files sort so) and fails on a missing, failed or stale part (a fingerprint other than the current one: the
#       sources under src/, these harness files, the scenario file, the protost binary and the rc6 venv's commit), on
#       a scenario or role missing or seen twice, or on counts other than the pinned ones (a part writes 'status
#       running' before its first run, so a part killed mid-run is a failed part, never its previous result); prints
#       the counts per role
#       and, per unit class (the 14 kinds of the conflict notation), the crossed scenarios that exercise it: those
#       whose expected conflict names that kind, with the roles they ran in. A kind with none fails (R61).
#   concurrency_scenarios_crossed.sh --all [--results DIR]
#       every part, then the summary, in one command (by hand, in the background: over the 10 minutes of a
#       foreground command).
#   concurrency_scenarios_crossed.sh --seam
#       the red seam (Task 18 step 1): a scratch copy of the scenario file in which two scenarios' expectations are
#       wrong in their exact form only (equal for ==, another JSON text): dictionary_set_at_other_keys_compose's
#       expected state (0 replaced by 0.0) and set_remove_present_conflicts_with_concurrent_remove's expected
#       conflict key (10 replaced by 10.0), each run in both roles. Each run must fail for that reason (the state
#       check, 'the state is', and the conflict-unit check, 'the conflict unit is'); it always exits 1 and writes
#       no part.
#   concurrency_scenarios_crossed.sh --scenario NAME
#       both roles of one scenario (an excluded role is reported, not run); writes no part.
#   concurrency_scenarios_crossed.sh --measure-excluded
#       runs the 6 excluded roles; passes when each fails in protoBaseST's side on a write the read-only
#       PBRepeatedKeysDictionary does not understand (setAt:value:, removeAt:, removeRecord:value:, removeKey:): the
#       measurement behind EXCLUDED. It runs by hand, outside the suite (docs/not-done.md says when to re-run it).
# DIR defaults to tests/interop/out/concurrency-scenarios-crossed (ignored by git). The spaces and the extracted rc6
# tests go under a new mktemp -d directory under $SCRATCH_ROOT, else $WORK/scratch, else tests/interop/out; nothing
# is removed. Exit 77 without the rc6 interop venv (env_rc6.sh). Not a test itself (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
fail() { echo "FAIL: $*" >&2; exit 1; }
cd "$HERE" || fail "no directory $HERE"

PINNED_SCENARIOS=96
PINNED_SCENARIOS_SHA256=62cf5a12776ff5ed0ee024a84f4f725cdb84b0e97f1c81cb50d3725ba6dacd33
PINNED_RUN1=92
PINNED_RUN2=94
PARTS=4
EXCLUDED="py-a-st-b:rkd_get_at_conflicts_with_record_change py-a-st-b:rkd_get_conflicts_with_record_removal py-a-st-b:rkd_has_other_key_composes py-a-st-b:rkd_records_compose st-a-py-b:rkd_key_recreated_keeps_the_exact_form st-a-py-b:rkd_records_compose"
KINDS="root root_presence root_names cell cell_names key element count records position whole index_defs index_group range"
SEAM_SCENARIO=dictionary_set_at_other_keys_compose
SEAM_CONFLICT_SCENARIO=set_remove_present_conflicts_with_concurrent_remove
VENDORED="$REPO/tests/conformance/vectors-concurrency/scenarios.json"

action=""; part=""; parts="$PARTS"; results="$HERE/out/concurrency-scenarios-crossed"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --part) action=part; part="${2:-}"; shift 2 || fail "--part needs i/n" ;;
        --summary) action=summary; shift ;;
        --parts) parts="${2:-}"; shift 2 || fail "--parts needs a number" ;;
        --all) action=all; shift ;;
        --seam) action=seam; shift ;;
        --measure-excluded) action=measure; shift ;;
        --scenario) action=one; one="${2:-}"; shift 2 || fail "--scenario needs a name" ;;
        --results) results="${2:-}"; shift 2 || fail "--results needs a directory" ;;
        *) echo "usage: $0 --part i/n | --summary [--parts n] | --all | --seam | --measure-excluded [--results DIR]" >&2; exit 2 ;;
    esac
done
[[ -n "$action" ]] || { echo "usage: $0 --part i/n | --summary [--parts n] | --all | --seam | --measure-excluded [--results DIR]" >&2; exit 2; }
[[ "$parts" =~ ^[1-9][0-9]*$ ]] || fail "--parts: not a positive number: $parts"

# The vendored file, pinned by count and digest.
[[ "$(sha256sum "$VENDORED" | cut -c1-64)" == "$PINNED_SCENARIOS_SHA256" ]] \
    || fail "$VENDORED is not the pinned scenario file (SHA-256 $PINNED_SCENARIOS_SHA256)"

# The fingerprint of the code under test: a part's results count only for the code they ran.
fingerprint() {
    {
        (cd "$REPO" && find src -type f | LC_ALL=C sort | xargs sha256sum)
        (cd "$REPO" && sha256sum tests/interop/concurrency_scenarios_crossed.sh tests/interop/py_scenario.py \
            tests/interop/_st_scenario.st tests/conformance/_scenario_ops.st tests/conformance/vectors-concurrency/scenarios.json \
            tests/interop/_rc6_verify_dumps.sh tests/interop/py_verify.py tests/interop/compare_dumps.py \
            tests/interop/_st_rc6_dump.st tests/interop/env_rc6.sh tests/interop/setup_venv_rc6.sh)
        sha256sum < "$(command -v "$PROTOST")"
        # The shared libraries protost loads (libprotoCore) and its standard library's sources.
        ldd "$(command -v "$PROTOST")" | awk '$2 == "=>" && $3 ~ /^\// {print $3}' | LC_ALL=C sort | xargs -r sha256sum
        local lib
        lib="$(protost_library)"
        if [[ -n "$lib" ]]; then (cd "$lib" && find . -type f | LC_ALL=C sort | xargs sha256sum); else echo "no library"; fi
        cat "$HERE/.venv-rc6/protobase/.commit"
    } | sha256sum | cut -c1-64
}

# protoST's standard-library directory, where protost looks for it (PROTOST_LIB, else share/protoST/lib or lib next
# to the binary), or nothing.
protost_library() {
    local bin dir c
    bin="$(readlink -f "$(command -v "$PROTOST")")"; dir="$(dirname "$bin")"
    for c in "${PROTOST_LIB:-}" "$dir/../share/protoST/lib" "$dir/lib"; do
        [[ -n "$c" && -f "$c/kernel/00-manifest.txt" ]] && { readlink -f "$c"; return; }
    done
}

# The plan: one line per scenario, '<index> <TAB> <name> <TAB> <expected conflict kind or state> <TAB> <run 1>
# <TAB> <run 2>', a run 'run' or 'excluded': excluded where protoBaseST's side (B in run 1, A in run 2) writes a root
# whose base is a RepeatedKeysDictionary (a 'write' on it, a 'copy' of it through a write, or a 'set_root' of one).
plan_of() {
    python3 -I -c '
import json, sys
data = json.load(open(sys.argv[1]))
def writes_rkd(s, side):
    rkd = {n for n, d in s["base"].get("roots", {}).items() if "rkd" in d}
    for op in s[side]:
        if op[0] == "write" and op[1] in rkd:
            return True
        if op[0] == "copy" and op[1] in rkd and len(op) > 3:
            return True
        if op[0] == "set_root" and "rkd" in op[2]:
            return True
    return False
for k, s in enumerate(data["scenarios"]):
    assert s["order"] == ["b", "a"], "%s: the order is %r, not B then A (the harness runs A as the outer process)" % (s["name"], s["order"])
    e = s["expect"]
    kind = e["conflict"]["kind"] if "conflict" in e else "state"
    runs = ["excluded" if writes_rkd(s, side) else "run" for side in ("b", "a")]
    print("\t".join([str(k), s["name"], kind] + runs))
' "$1"
}

PLAN="$(plan_of "$VENDORED")" || fail "cannot read $VENDORED"
[[ "$(wc -l <<< "$PLAN")" -eq "$PINNED_SCENARIOS" ]] || fail "the scenario file holds $(wc -l <<< "$PLAN") scenarios, not $PINNED_SCENARIOS"
measured="$(awk -F'\t' '$4 == "excluded" {print "py-a-st-b:" $2} $5 == "excluded" {print "st-a-py-b:" $2}' <<< "$PLAN" | LC_ALL=C sort | tr '\n' ' ')"
[[ "$measured" == "$EXCLUDED " ]] || fail "the roles where protoBaseST would write a RepeatedKeysDictionary are [$measured], pinned [$EXCLUDED] (P4-10)"

# --- the summary -------------------------------------------------------------------------------------------------
summary() {
    local current i file problems=0 rows=""
    current="$(fingerprint)"
    for ((i = 1; i <= parts; i++)); do
        file="$results/part-$i-of-$parts.tsv"
        if [[ ! -f "$file" ]]; then echo "FAIL: part $i/$parts has not run (no $file)"; problems=1; continue; fi
        if [[ "$(sed -n 1p "$file")" != "fingerprint	$current" ]]; then
            echo "FAIL: part $i/$parts ran other code (its fingerprint is not the current one): run it again"; problems=1; continue
        fi
        if [[ "$(sed -n 2p "$file")" != "status	passed" ]]; then echo "FAIL: part $i/$parts failed"; problems=1; continue; fi
        rows+="$(tail -n +3 "$file")"$'\n'
    done
    [[ $problems -eq 0 ]] || fail "the summary needs every part, passed, on the current code"
    STAGE="$(mktemp -d "$ROOT/concurrency-scenarios-crossed-summary.XXXXXX")" || fail "cannot create a work directory under $ROOT"
    printf '%s' "$rows" > "$STAGE/rows.tsv"
    printf '%s\n' "$PLAN" > "$STAGE/plan.tsv"
    python3 -I -c '
import sys
plan_file, rows_file, run1, run2, kinds = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5].split()
names = {"root": "#root", "root_presence": "#rootPresence", "root_names": "#rootNames", "cell": "#cell",
         "cell_names": "#cellNames", "key": "#key", "element": "#element", "count": "#count", "records": "#records",
         "position": "#position", "whole": "#whole", "index_defs": "#indexDefs", "index_group": "#indexGroup",
         "range": "the range (PBKeyRange)"}
plan = {}
for line in open(plan_file):
    k, name, kind, r1, r2 = line.rstrip("\n").split("\t")
    plan[name] = (int(k), kind, {"py-a-st-b": r1, "st-a-py-b": r2})
seen, errors = {}, []
for line in open(rows_file):
    if not line.strip():
        continue
    role, name, outcome = line.rstrip("\n").split("\t")
    if (role, name) in seen:
        errors.append("%s %s: reported twice" % (role, name))
    seen[(role, name)] = outcome
    if name not in plan or role not in ("py-a-st-b", "st-a-py-b"):
        errors.append("%s %s: not a scenario role of the plan" % (role, name))
        continue
    want = "passed" if plan[name][2][role] == "run" else "excluded"
    if outcome != want:
        errors.append("%s %s: %s, the plan says %s" % (role, name, outcome, want))
for name in plan:
    for role in ("py-a-st-b", "st-a-py-b"):
        if (role, name) not in seen:
            errors.append("%s %s: no part reported it" % (role, name))
count = {r: sum(1 for (role, _), o in seen.items() if role == r and o == "passed") for r in ("py-a-st-b", "st-a-py-b")}
excluded = sum(1 for o in seen.values() if o == "excluded")
print("NOTE: run 1, Python A and protoBaseST B (py-a-st-b): %d crossed runs passed, pinned %d" % (count["py-a-st-b"], run1))
print("NOTE: run 2, protoBaseST A and Python B (st-a-py-b): %d crossed runs passed, pinned %d" % (count["st-a-py-b"], run2))
print("NOTE: excluded by P4-10 (protoBaseST would write a RepeatedKeysDictionary): %d roles" % excluded)
if count["py-a-st-b"] != run1 or count["st-a-py-b"] != run2:
    errors.append("the counts per role are not the pinned ones")
print("NOTE: R61, the crossed scenarios per unit class (the expected conflict names it; the roles it ran in):")
for kind in kinds:
    exercised = []
    for name, (k, expected, roles) in sorted(plan.items(), key=lambda p: p[1][0]):
        if expected != kind:
            continue
        ran = [r for r in ("py-a-st-b", "st-a-py-b") if seen.get((r, name)) == "passed"]
        if ran:
            exercised.append("%s (%s)" % (name, "both roles" if len(ran) == 2 else ran[0]))
    print("NOTE:   %s %s: %d: %s" % (kind, names[kind], len(exercised), ", ".join(exercised) if exercised else "NONE"))
    if not exercised:
        errors.append("the unit class %s has no crossed scenario (R61)" % kind)
composes = sum(1 for n, (k, e, roles) in plan.items() if e == "state"
               and any(seen.get((r, n)) == "passed" for r in roles))
print("NOTE:   and %d scenarios that expect a state (the units compose), crossed in at least one role" % composes)
for e in errors:
    print("FAIL: " + e)
sys.exit(1 if errors else 0)
' "$STAGE/plan.tsv" "$STAGE/rows.tsv" "$PINNED_RUN1" "$PINNED_RUN2" "$KINDS" || fail "the crossed scenarios' summary"
    echo "concurrency scenarios across runtimes: $((PINNED_RUN1 + PINNED_RUN2)) crossed runs of $((PINNED_SCENARIOS * 2)) (96 scenarios x 2 roles, 6 excluded by P4-10), every unit class exercised"
}

# --- the work directory and rc6's tests (the extraction recipe) ----------------------------------------------------
ROOT="${SCRATCH_ROOT:-${WORK:+$WORK/scratch}}"
ROOT="${ROOT:-$HERE/out}"
mkdir -p "$ROOT" || fail "cannot create $ROOT"

if [[ "$action" == summary ]]; then
    summary
    exit 0
fi
STAGE="$(mktemp -d "$ROOT/concurrency-scenarios-crossed.XXXXXX")" || fail "cannot create a work directory under $ROOT"

SRC="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$HERE/setup_venv_rc6.sh")"
[[ -d "$SRC" ]] || fail "proto_db repository not found: $SRC (set PROTOBASE_REPO)"
[[ -n "$TAG_COMMIT" ]] || fail "no TAG_COMMIT in setup_venv_rc6.sh"
RC6_TESTS="$STAGE/rc6-tests"
mkdir -p "$RC6_TESTS" || fail "cannot create $RC6_TESTS"
git -C "$SRC" archive "$TAG_COMMIT" tests | tar -x -C "$RC6_TESTS" || fail "cannot extract tests/ at $TAG_COMMIT"

export STPATH="$REPO/src${STPATH:+:$STPATH}"
export PY="$PY_RC6" PYTHONPATH="$PYTHONPATH_RC6:$RC6_TESTS" PYTHONDONTWRITEBYTECODE=1 PROTOST
export SCENARIOS_FILE="$VENDORED"
verified="$("$PY" py_scenario.py verify "$VENDORED" 2>&1)" || fail "rc6's runner does not read the vendored scenario file: $verified"

# One crossed run: 0 when the check passes; otherwise prints why and answers 1. Every step runs to completion.
crossed() {
    local role="$1" name="$2" dir out
    dir="$(mktemp -d "$STAGE/$role-$name.XXXXXX")" || { echo "FAIL $role $name: no work directory"; return 1; }
    out="$("$PY" py_scenario.py setup "$name" "$dir/space" 2>&1)" || { echo "FAIL $role $name: rc6's setup: $out"; return 1; }
    if [[ "$role" == py-a-st-b ]]; then
        "$PY" py_scenario.py a "$name" "$dir/space" > "$dir/a.out" 2> "$dir/a.err"
    else
        "$PROTOST" _st_scenario.st a "$name" "$dir/space" > "$dir/a.out" 2> "$dir/a.err"
    fi || { echo "FAIL $role $name: A's process exited $?: $(cat "$dir/a.out" "$dir/a.err")"; return 1; }
    out="$("$PY" py_scenario.py check "$name" "$dir/space" "$dir/a.out" 2>&1)" || { echo "FAIL $role $name: $out"; return 1; }
    out="$("$HERE/_rc6_verify_dumps.sh" "$dir/space" "$dir/verify" "$role $name")" || { echo "FAIL $role $name: $out"; return 1; }
    echo "ok $role $name"
}

case "$action" in
    one)
        line="$(awk -F'\t' -v n="$one" '$2 == n' <<< "$PLAN")"
        [[ -n "$line" ]] || fail "--scenario: no scenario $one"
        IFS=$'\t' read -r k name kind r1 r2 <<< "$line"
        failures=0
        [[ "$r1" == excluded ]] && echo "excluded py-a-st-b $name (P4-10)" || crossed py-a-st-b "$name" || failures=$((failures + 1))
        [[ "$r2" == excluded ]] && echo "excluded st-a-py-b $name (P4-10)" || crossed st-a-py-b "$name" || failures=$((failures + 1))
        [[ $failures -eq 0 ]] || fail "$name: $failures role(s) failed"
        exit 0
        ;;
    seam)
        SEAMED="$STAGE/scenarios-seam.json"
        python3 -I -c '
import json, sys
data = json.load(open(sys.argv[1]))
s = next(s for s in data["scenarios"] if s["name"] == sys.argv[3])
roots = s["expect"]["state"]["roots"]
d = next(iter(roots.values()))["dictionary"]
k = next(k for k, v in d.items() if type(v) is int)
d[k] = float(d[k])
s = next(s for s in data["scenarios"] if s["name"] == sys.argv[4])
c = s["expect"]["conflict"]
assert type(c["key"]) is int
c["key"] = float(c["key"])
json.dump(data, open(sys.argv[2], "w"))
' "$VENDORED" "$SEAMED" "$SEAM_SCENARIO" "$SEAM_CONFLICT_SCENARIO" || fail "cannot write the seam copy"
        echo "SEAM: $SEAM_SCENARIO's expected state and $SEAM_CONFLICT_SCENARIO's expected conflict key, each with one value in another exact form ($SEAMED); every run must fail for that reason"
        export SCENARIOS_FILE="$SEAMED"
        failures=0; reasoned=0
        for pair in "$SEAM_SCENARIO:the state is" "$SEAM_CONFLICT_SCENARIO:the conflict unit is"; do
            seamed="${pair%%:*}"; reason="${pair#*:}"
            for role in py-a-st-b st-a-py-b; do
                out="$(crossed "$role" "$seamed")" && continue
                failures=$((failures + 1))
                if grep -q "FAIL $seamed: $reason" <<< "$out"; then reasoned=$((reasoned + 1)); else echo "SEAM: $role $seamed failed for another reason: $out"; fi
            done
        done
        [[ $failures -eq 4 && $reasoned -eq 4 ]] && fail "the seam: both seamed scenarios failed in both roles, each on its exact-form check, as they must (the seam is never a pass)"
        fail "the seam: $failures of 4 runs failed, $reasoned for the seamed reason (4 and 4 expected)"
        ;;
    measure)
        failures=0; refused=0
        while IFS=$'\t' read -r k name kind r1 r2; do
            for role in py-a-st-b st-a-py-b; do
                [[ "$role" == py-a-st-b && "$r1" == excluded ]] || [[ "$role" == st-a-py-b && "$r2" == excluded ]] || continue
                out="$(crossed "$role" "$name")" && { echo "FAIL $role $name: an excluded role passed: P4-10's measurement is wrong"; failures=$((failures + 1)); continue; }
                refusal="$(grep -oE 'doesNotUnderstand: (setAt:value:|removeAt:|removeRecord:value:|removeKey:) \(receiver class: PBRepeatedKeysDictionary\)' <<< "$out" | head -n 1)"
                if [[ -n "$refusal" ]]; then
                    echo "measured $role $name: protoBaseST cannot write the RepeatedKeysDictionary: $refusal"
                    refused=$((refused + 1))
                else
                    echo "FAIL $role $name: failed for another reason: $out"; failures=$((failures + 1))
                fi
            done
        done <<< "$PLAN"
        [[ $failures -eq 0 && $refused -eq 6 ]] || fail "the measurement of the excluded roles: $refused refused, $failures otherwise"
        echo "excluded roles measured: 6 of 6 fail in protoBaseST's side on the RepeatedKeysDictionary write (P4-10)"
        exit 0
        ;;
esac

# --- the parts --------------------------------------------------------------------------------------------------
run_part() {
    local i="$1" n="$2" file failures=0 ran1=0 ran2=0 excluded=0 rows="" k name kind r1 r2 role mark
    mkdir -p "$results" || fail "cannot create $results"
    file="$results/part-$i-of-$n.tsv"
    # A part killed mid-run must not leave its previous result: it is marked running until it ends.
    printf 'fingerprint\t%s\nstatus\trunning\n' "$FINGERPRINT" > "$file" || fail "cannot write $file"
    while IFS=$'\t' read -r k name kind r1 r2; do
        (( k % n == i - 1 )) || continue
        for role in py-a-st-b st-a-py-b; do
            mark="$r1"; [[ "$role" == st-a-py-b ]] && mark="$r2"
            if [[ "$mark" == excluded ]]; then
                echo "excluded $role $name (P4-10: protoBaseST would write a RepeatedKeysDictionary)"
                rows+="$role	$name	excluded"$'\n'; excluded=$((excluded + 1)); continue
            fi
            if crossed "$role" "$name"; then
                rows+="$role	$name	passed"$'\n'
                [[ "$role" == py-a-st-b ]] && ran1=$((ran1 + 1)) || ran2=$((ran2 + 1))
            else
                failures=$((failures + 1))
            fi
        done
    done <<< "$PLAN"
    if [[ $failures -ne 0 ]]; then
        printf 'fingerprint\t%s\nstatus\tfailed\n' "$FINGERPRINT" > "$file"
        fail "part $i/$n: $failures crossed run(s) failed"
    fi
    printf 'fingerprint\t%s\nstatus\tpassed\n%s' "$FINGERPRINT" "$rows" > "$file" || fail "cannot write $file"
    echo "part $i/$n: run 1 (Python A, protoBaseST B) $ran1 passed; run 2 (protoBaseST A, Python B) $ran2 passed; excluded by P4-10 $excluded"
}

FINGERPRINT="$(fingerprint)"
case "$action" in
    part)
        [[ "$part" =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]] || fail "--part: not i/n: $part"
        i="${BASH_REMATCH[1]}"; n="${BASH_REMATCH[2]}"
        (( i <= n )) || fail "--part: $i is past $n"
        run_part "$i" "$n"
        ;;
    all)
        for ((p = 1; p <= parts; p++)); do run_part "$p" "$parts"; done
        summary
        ;;
esac
exit 0
