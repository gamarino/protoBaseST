#!/usr/bin/env bash
# The crossed refusal run of phase 5 (Task 19; Review Focus 1, "a write rc6 refuses that protoBaseST accepts").
# The recorded set, tests/fixtures/refusal_cases.json, holds every step of the phase's write cases (the case files
# of tests/fixtures that tests/interop/py_rc6_entity_writes.py and tests/unit/_entitycases.st interpret) that
# proto_db v2.0.0rc6 refuses, with rc6's class and text: tests/interop/py_rc6_refusal_cases.py records it under rc6
# (tests/fixtures/record_refusal_cases.sh re-records it and compares the bytes), and it is pinned here by count and
# SHA-256 (decision P5-3). protoBaseST runs every case that holds a recorded refusal (_st_refusals.st) and, at each
# recorded step, must refuse with the counterpart class and rc6's text (through rc6_refusal_texts.tsv) and write
# nothing: the space's dump and the transaction's writes are the same after the step as before it.
#
# Usage: semantic_refusals_crossed.sh --part i/n
#   the cases whose 0-based index k in the recorded set's order has k mod n = i - 1 (a partition by construction;
#   the runner runs the n parts as semantic_refusals_crossed_part<i>.sh, each under its 600 s: all the cases in one
#   process would not fit). The script checks that n part files exist, so that no case is left out of the run.
# Prints the helper's lines ('ok: ...' or 'FAIL: ...' per recorded step) and exits 0 when every step of the part
# passed, 1 otherwise, 77 without the rc6 interop venv (env_rc6.sh). Its work directory is a new mktemp -d under
# $WORK/scratch (or tests/interop/out, ignored by git); nothing is removed.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
PINNED_REFUSALS=743
PINNED_SHA256=cf64cf1e5b4fc43b347a151de59a1d1862cfcc31218a17766904750b2add1427
SET="$REPO/tests/fixtures/refusal_cases.json"
fail() { echo "FAIL: $*"; exit 1; }
[[ $# -eq 2 && "$1" == "--part" && "$2" =~ ^[0-9]+/[0-9]+$ ]] || { echo "usage: semantic_refusals_crossed.sh --part i/n" >&2; exit 2; }
n="${2#*/}"
parts=("$HERE"/semantic_refusals_crossed_part*.sh)
[[ "${#parts[@]}" == "$n" ]] || fail "${#parts[@]} part files, not $n: a case would be left out"
count="$(python3 -I -c 'import json, sys; print(len(json.load(open(sys.argv[1]))["refusals"]))' "$SET")" \
    || fail "cannot read $SET"
sha="$(sha256sum "$SET" | cut -d' ' -f1)"
[[ "$count" == "$PINNED_REFUSALS" ]] || fail "the recorded set holds $count refusals, not the pinned $PINNED_REFUSALS"
[[ "$sha" == "$PINNED_SHA256" ]] || fail "the recorded set's SHA-256 is $sha, not the pinned $PINNED_SHA256"
BASE="${WORK:+$WORK/scratch}"; BASE="${BASE:-$HERE/out}"
mkdir -p "$BASE" || fail "cannot create $BASE"
DIR="$(mktemp -d "$BASE/semantic-refusals.XXXXXX")" || fail "cannot create a work directory"
cd "$REPO/tests/unit" || fail "no tests/unit"
STPATH="$REPO/src:$REPO/tests/unit" "$PROTOST" ../interop/_st_refusals.st "$SET" "$2" "$DIR" > "$DIR/run.log" 2>&1
status=$?
cat "$DIR/run.log"
summary="$(grep '^refusal points: ' "$DIR/run.log" | tail -n 1)"
[[ -n "$summary" ]] || fail "part $2: the helper ended without its summary (exit $status; files in $DIR)"
[[ "$summary" != "refusal points: 0 checked"* ]] || fail "part $2 checked no refusal (files in $DIR)"
[[ $status -eq 0 ]] || fail "part $2: $summary (files in $DIR)"
echo "ok: part $2 of the crossed refusal run: $summary, the recorded set pinned at $count refusals"
