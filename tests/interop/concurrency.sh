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
# The recorded outcomes are pinned: 31 cases, and the SHA-256 of every case's 'py_case.py expected' text
# in order (PINNED_* below).
# Runs 2 and 3 (the crossed runs) are held until protoBaseST publishes version-7 roots, that is until
# PBFormat answers rootWriteVersion and it is 7 or more (pre-flight F1: writeVersion stays 4, so it cannot key
# the hold; P4-11): rc6 publishes version-7 roots, which the protoBaseST of this phase does not yet write
# (Task 17). While held, the script prints the held count as a NOTE and fails
# when it is not 62 (31 cases x 2 roles). Task 17 removes the hold. Every step is a process run to
# completion, so nothing depends on timing. Exit 77 without the rc6 interop venv (env_rc6.sh).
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

# The recorded outcomes, pinned by count and digest.
recorded=""
for id in $ids; do
    reference="$(step "$PY" py_case.py expected "$id" reference)" || exit 1
    recorded+="$reference"$'\n'
done
digest="$(printf '%s' "$recorded" | sha256sum | cut -c1-64)"
[[ "$(wc -w <<< "$ids")" -eq "$PINNED_CASES" ]] || fail "concurrency_cases.json holds $(wc -w <<< "$ids") cases, not $PINNED_CASES"
[[ "$digest" == "$PINNED_OUTCOMES_SHA256" ]] || fail "the recorded outcomes' SHA-256 is $digest, pinned $PINNED_OUTCOMES_SHA256"

# The hold of the crossed runs (P4-11, pre-flight F1): keyed on the root version protoBaseST publishes.
printf '%s\n' "Import from: 'protobase'." \
    "((PBFormat respondsTo: #rootWriteVersion) and: [PBFormat rootWriteVersion >= 7]) printString displayNl." > "$TMP/_root_version.st"
published="$(cd "$TMP" && step "$PROTOST" _root_version.st)" || exit 1
case "$published" in
    true) crossed=1 ;;
    false) crossed=0 ;;
    *) fail "cannot tell whether protoBaseST publishes version-7 roots: $published" ;;
esac

count=0
held=0
for id in $ids; do
    reference="$(step "$PY" py_case.py expected "$id" reference)" || exit 1

    space="$TMP/$id-reference"
    step "$PY" py_case.py setup "$id" "$space" > /dev/null
    out="$(step "$PY" py_case.py both "$id" "$space")" || exit 1
    [[ "$out" == "$reference" ]] || fail "$id: proto_db's outcome is not the one recorded:"$'\n'"$out"$'\n'"recorded:"$'\n'"$reference"
    count=$((count + 1))

    if [[ $crossed -eq 0 ]]; then
        held=$((held + 2))
        continue
    fi

    space="$TMP/$id-st-as-a"
    step "$PY" py_case.py setup "$id" "$space" > /dev/null
    out="$(step "$PROTOST" _st_case.st a "$id" "$space")" || exit 1
    [[ "$out" == "$reference" ]] || fail "$id, protoST as A:"$'\n'"$out"$'\n'"expected:"$'\n'"$reference"
    other="$(step "$PY" py_case.py dump "$id" "$space")" || exit 1
    [[ "$other" == "$(dump_of "$out")" ]] || fail "$id, protoST as A: proto_db reads"$'\n'"$other"

    space="$TMP/$id-py-as-a"
    step "$PY" py_case.py setup "$id" "$space" > /dev/null
    out="$(step "$PY" py_case.py a "$id" "$space")" || exit 1
    [[ "$out" == "$reference" ]] || fail "$id, Python as A:"$'\n'"$out"$'\n'"expected:"$'\n'"$reference"
    other="$(step "$PROTOST" _st_case.st dump "$id" "$space")" || exit 1
    [[ "$other" == "$(dump_of "$out")" ]] || fail "$id, Python as A: protoBaseST reads"$'\n'"$other"
done
# The 13 rows of design spec 10.4, row 7 with its roles swapped (fix round 1), the counted set
# blind adds and the 12 further counted set cases (plan Task 22 and its review), the two
# concurrent addIndex: cases (indexed queries plan Task 4b) and the two vector-indexed roots
# (vectors phase V5).
[[ "$count" -eq 31 ]] || fail "expected the 13 rows of design spec 10.4, the swapped row 7, the 13 counted set cases, the 2 addIndex: cases and the 2 vector-indexed roots, ran $count"
echo "NOTE: py_case.py ran with $(step "$PY" py_case.py mode)"
if [[ $crossed -eq 0 ]]; then
    [[ "$held" -eq 62 ]] || fail "held $held crossed runs, not 62 (31 cases x 2 roles)"
    echo "NOTE: held until Task 17: $held crossed runs (31 cases x 2 roles)"
    echo "concurrency table: $count cases, proto_db rc6's recorded outcomes reproduced; crossed runs held"
else
    echo "concurrency table: $count cases, proto_db rc6's outcomes in both assignments"
fi
