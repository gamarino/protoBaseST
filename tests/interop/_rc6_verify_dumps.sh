#!/usr/bin/env bash
# Helper (never run as a test): the interop acceptance for one space protoBaseST wrote (spec section 6, phase 4:
# "spaces written by each side pass the other's verifier with identical dumps").
#   1. proto_db v2.0.0rc6's verifier (py_verify.py: proto_db.tools.verify, the ERP types registered) accepts the
#      space (exit 0: every record decoded, canonical and valid) and writes its dump;
#   2. protoBaseST dumps the space (_st_rc6_dump.st, PBNotation dumpSpace:to:);
#   3. the two dumps are equal as they are (compare_dumps.py --exact).
# Usage: _rc6_verify_dumps.sh <space directory> <output directory> [label]
# The output directory receives verify.json, verify.txt, st-dump.json, st-dump.txt and compare.txt; nothing is
# removed. Exit 0 when the three steps pass; otherwise one line "FAIL: <label>: <why>" on stdout and exit 1.
# Exit 77 without the rc6 interop venv (env_rc6.sh). The space is only read. VERIFY_REGISTER, when set, is a
# space-separated list of MODULE:FUNCTION that py_verify.py calls first (--register): the key extractors of the
# harness's own indexes, which the verifier needs to validate them.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
[[ $# -eq 2 || $# -eq 3 ]] || { echo "usage: _rc6_verify_dumps.sh <space> <output directory> [label]" >&2; exit 2; }
SPACE="$1"; OUT="$2"; LABEL="${3:-$1}"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
fail() { echo "FAIL: $LABEL: $* (files in $OUT)"; exit 1; }
mkdir -p "$OUT" || fail "cannot create $OUT"
[[ -f "$SPACE/space.root" ]] || fail "no space at $SPACE"
registrations=()
for r in ${VERIFY_REGISTER:-}; do registrations+=(--register "$r"); done
PYTHONPATH="$PYTHONPATH_RC6" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" "$HERE/py_verify.py" "$SPACE" --out "$OUT/verify.json" "${registrations[@]}" \
    > "$OUT/verify.txt" 2>&1 || fail "proto_db rc6's verifier exited $?: $(tail -n 3 "$OUT/verify.txt" | cut -c1-300)"
(cd "$HERE" && STPATH="$REPO/src" "$PROTOST" _st_rc6_dump.st "$SPACE" "$OUT/st-dump.json") > "$OUT/st-dump.txt" 2>&1 \
    || fail "_st_rc6_dump.st exited $?: $(tail -n 3 "$OUT/st-dump.txt" | cut -c1-300)"
PYTHONPATH="$PYTHONPATH_RC6" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" "$HERE/compare_dumps.py" "$OUT/verify.json" \
    "$OUT/st-dump.json" --exact > "$OUT/compare.txt" 2>&1 || fail "the dumps differ: $(head -n 3 "$OUT/compare.txt" | cut -c1-300)"
exit 0
