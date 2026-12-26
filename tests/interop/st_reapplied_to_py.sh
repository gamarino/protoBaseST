#!/usr/bin/env bash
# A space whose commits went through reapplication (rc6 R34) passes proto_db's verifier with identical dumps
# (phase 4, Task 24 fix round 1: the acceptance's "spaces written by each side pass the other's verifier with
# identical dumps" for the commit path phase 4 added). tests/unit/idx_weights_overlap.st writes it: six workers'
# changes in forced-overlap steps on an indexed PBDictionary and an indexed PBList, so every commit but a step's
# first meets a newer root and its linked writes are reapplied on it (the test prints how many; it must be more
# than 0), with retried conflicts in between. Then proto_db v2.0.0rc6's verifier (py_verify.py) must accept the
# space (exit 0: every record decoded, canonical and valid, collection.validate() on every collection, its
# indexes included) and its dump must equal protoBaseST's (_st_rc6_dump.st, PBNotation dumpSpace:to:;
# compare_dumps.py --exact). The run goes to a new directory under $ST_REAPPLIED_OUT (default
# tests/interop/out/st_reapplied, ignored by git); nothing is removed. Exit 77 without the interop venv.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env.sh
source "$HERE/env.sh" || exit $?
export STPATH="$REPO/src:$REPO/tests/unit${STPATH:+:$STPATH}"
OUT="${ST_REAPPLIED_OUT:-$HERE/out/st_reapplied}/run-$$-$(date +%s%N)"
mkdir -p "$OUT" || exit 1
fail() { echo "FAIL: $* (files in $OUT)"; exit 1; }

(cd "$OUT" && "$PROTOST" --print-last "$REPO/tests/unit/idx_weights_overlap.st" > "$OUT/write.txt" 2>&1) \
  || fail "idx_weights_overlap.st exited $?: $(tail -n 3 "$OUT/write.txt")"
[[ "$(tail -n 1 "$OUT/write.txt")" == "ok 3" ]] || fail "idx_weights_overlap.st did not pass: $(tail -n 3 "$OUT/write.txt")"
reapplied=$(sed -n 's/^NOTE: .* \([0-9][0-9]*\) reapplications$/\1/p' "$OUT/write.txt")
[[ -n "$reapplied" && "$reapplied" -gt 0 ]] || fail "no commit was reapplied: $(grep '^NOTE' "$OUT/write.txt")"
space=$(find "$OUT/out/idx_weights_overlap" -mindepth 1 -maxdepth 1 -type d | head -n 1)
[[ -n "$space" && -f "$space/space.root" ]] || fail "no space was written"
"$PY" "$HERE/py_verify.py" "$space" --out "$OUT/py.json" > "$OUT/verify.txt" 2>&1 \
  || fail "proto_db's verifier exited $? on protoBaseST's space: $(tail -n 3 "$OUT/verify.txt")"
(cd "$HERE" && "$PROTOST" _st_rc6_dump.st "$space" "$OUT/st.json" > "$OUT/dump.txt" 2>&1) \
  || fail "_st_rc6_dump.st exited $?: $(tail -n 3 "$OUT/dump.txt")"
"$PY" "$HERE/compare_dumps.py" "$OUT/py.json" "$OUT/st.json" --exact || fail "the dumps differ"
echo "NOTE: $reapplied reapplied commits; proto_db rc6's verifier accepts the space and its dump equals protoBaseST's"
exit 0
