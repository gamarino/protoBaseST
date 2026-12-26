#!/usr/bin/env bash
# The concurrency table across languages (design spec 10.4, plan Task 21 and call C12), re-recorded against
# proto_db v2.0.0rc6 (phase 4, Task 3; decision P4-9). For every case of concurrency_cases.json, each on a new
# space made by py_case.py setup:
#   1. reference: py_case.py both runs A and B in proto_db rc6 (start A, start B, commit B, commit A);
#      its outcome line and dump must be the ones the JSON records;
#   2. protoST as A: _st_case.st a starts A, runs py_case.py b to completion as a subprocess, then
#      commits A; proto_db's own dump of the space must equal the one protoST printed;
#   3. Python as A: py_case.py a starts A, runs _st_case.st b to completion, then commits A;
#      protoST's dump of the space must equal the one Python printed.
# After runs 2 and 3, whose spaces protoBaseST wrote (A or B), proto_db rc6's verifier accepts the space and its
# dump equals protoBaseST's (_rc6_verify_dumps.sh): 62 spaces.
# The recorded outcomes are pinned: 31 cases, and the SHA-256 of every case's 'py_case.py expected' text
# in order (PINNED_* below).
# Runs 2 and 3 (the crossed runs) were held until protoBaseST published version-7 roots (P4-11); phase 4
# Task 17 made it publish them and removed the hold, so all 31 cases run in both roles. Every step is a
# process run to completion, so nothing depends on timing. Exit 77 without the rc6 interop venv (env_rc6.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export STPATH="$REPO/src${STPATH:+:$STPATH}"
# py_case.py runs under rc6 (its own interpreter and path), and _st_case.st under $PROTOST.
PY="$PY_RC6"
export PYTHONPATH="$PYTHONPATH_RC6" PYTHONDONTWRITEBYTECODE=1
export PY PROTOST
PINNED_CASES=31
PINNED_OUTCOMES_SHA256=1d6fb598736618181d7e2ee2e9cec740f1a0111d4e8c85cf568e56147dd05105
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# Failures go to stderr, so that one inside a command substitution is still shown.
fail() { echo "FAIL: $*" >&2; exit 1; }
cd "$HERE" || fail "no directory $HERE"

# Runs one step, failing the test when it exits non-zero; prints its output.
step() {
    local out
    out="$("$@" 2>&1)" || fail "$* exited $?: $out"
    printf '%s' "$out"
}
# The output of a run without its first line (the outcome line): its dump.
dump_of() { printf '%s\n' "$1" | tail -n +2; }

ids="$(step "$PY" -c 'import json; print(" ".join(c["id"] for c in json.load(open("concurrency_cases.json"))["cases"]))')" || exit 1

# The recorded outcomes, pinned by count and digest; kept per case for the runs below (one read each).
declare -A expected
recorded=""
for id in $ids; do
    reference="$(step "$PY" py_case.py expected "$id" reference)" || exit 1
    expected[$id]="$reference"
    recorded+="$reference"$'\n'
done
digest="$(printf '%s' "$recorded" | sha256sum | cut -c1-64)"
[[ "$(wc -w <<< "$ids")" -eq "$PINNED_CASES" ]] || fail "concurrency_cases.json holds $(wc -w <<< "$ids") cases, not $PINNED_CASES"
[[ "$digest" == "$PINNED_OUTCOMES_SHA256" ]] || fail "the recorded outcomes' SHA-256 is $digest, pinned $PINNED_OUTCOMES_SHA256"

count=0
verified=0
for id in $ids; do
    reference="${expected[$id]}"

    space="$TMP/$id-reference"
    step "$PY" py_case.py setup "$id" "$space" > /dev/null
    out="$(step "$PY" py_case.py both "$id" "$space")" || exit 1
    [[ "$out" == "$reference" ]] || fail "$id: proto_db's outcome is not the one recorded:"$'\n'"$out"$'\n'"recorded:"$'\n'"$reference"
    count=$((count + 1))

    space="$TMP/$id-st-as-a"
    step "$PY" py_case.py setup "$id" "$space" > /dev/null
    out="$(step "$PROTOST" _st_case.st a "$id" "$space")" || exit 1
    [[ "$out" == "$reference" ]] || fail "$id, protoST as A:"$'\n'"$out"$'\n'"expected:"$'\n'"$reference"
    other="$(step "$PY" py_case.py dump "$id" "$space")" || exit 1
    [[ "$other" == "$(dump_of "$out")" ]] || fail "$id, protoST as A: proto_db reads"$'\n'"$other"
    "$HERE/_rc6_verify_dumps.sh" "$space" "$space.verify" "$id, protoST as A" >&2 || exit 1

    space="$TMP/$id-py-as-a"
    step "$PY" py_case.py setup "$id" "$space" > /dev/null
    out="$(step "$PY" py_case.py a "$id" "$space")" || exit 1
    [[ "$out" == "$reference" ]] || fail "$id, Python as A:"$'\n'"$out"$'\n'"expected:"$'\n'"$reference"
    other="$(step "$PROTOST" _st_case.st dump "$id" "$space")" || exit 1
    [[ "$other" == "$(dump_of "$out")" ]] || fail "$id, Python as A: protoBaseST reads"$'\n'"$other"
    "$HERE/_rc6_verify_dumps.sh" "$space" "$space.verify" "$id, Python as A" >&2 || exit 1
    verified=$((verified + 2))
done
# The 13 rows of design spec 10.4, row 7 with its roles swapped (fix round 1), the counted set
# blind adds and the 12 further counted set cases (plan Task 22 and its review), the two
# concurrent addIndex: cases (indexed queries plan Task 4b) and the two vector-indexed roots
# (vectors phase V5).
[[ "$count" -eq 31 ]] || fail "expected the 13 rows of design spec 10.4, the swapped row 7, the 13 counted set cases, the 2 addIndex: cases and the 2 vector-indexed roots, ran $count"
echo "NOTE: py_case.py ran with $(step "$PY" py_case.py mode)"
echo "concurrency table: $count cases, proto_db rc6's outcomes in both assignments ($((count * 2)) crossed runs); rc6's verifier accepts the $verified spaces protoBaseST wrote, with identical dumps"
