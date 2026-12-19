#!/usr/bin/env bash
# The hash and order keys of the value kinds UNKNOWN and NO_VALUE (D83), protoBaseST against
# proto_db v2.0.0rc6 itself: PBKeys hashKey: and PBKeys orderKey: of PBUnknown default and
# PBNoValue default print the lines py_rc6_absence_hashes.py prints (name, hash key, rank, payload).
# The sections hashes and order of the rc6 manifest have no vector for them (their counts did not
# change), so this is the check that the constants pinned in tests/unit/absence_values.st are
# proto_db's. Needs the rc6 venv, env_rc6.sh (written by phase 1 task 10): exit 77 without it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
if [[ ! -f "$HERE/env_rc6.sh" ]]; then
    echo "SKIP: tests/interop/env_rc6.sh is absent (the rc6 venv is set up by phase 1 task 10)"
    exit 77
fi
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
PY="$PY_RC6"
export PYTHONPATH="$PYTHONPATH_RC6"
export STPATH="$REPO/src${STPATH:+:$STPATH}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }
cat > "$TMP/st_absence_hashes.st" <<'ST'
Import from: 'protobase'.
{ 'unknown' -> PBUnknown default. 'no_value' -> PBNoValue default } do: [:each |
  | key |
  key := PBKeys orderKey: each value.
  (each key , ' ' , (PBKeys hashKey: each value) printString , ' ' , key rank printString , ' '
    , key _payload printString) displayNl]
ST
"$PY" "$HERE/py_rc6_absence_hashes.py" > "$TMP/py.txt" || fail "proto_db could not compute the keys"
"$PROTOST" "$TMP/st_absence_hashes.st" > "$TMP/st.txt" || fail "protoBaseST could not compute the keys"
diff "$TMP/py.txt" "$TMP/st.txt" || fail "proto_db (<) and protoBaseST (>) differ"
grep -qx 'unknown 7810368509144874983 16 0' "$TMP/py.txt" || fail "proto_db's UNKNOWN is not the constant pinned in tests/unit/absence_values.st"
grep -qx 'no_value 6409188462211714775 17 0' "$TMP/py.txt" || fail "proto_db's NO_VALUE is not the constant pinned in tests/unit/absence_values.st"
echo "rc6 absence hashes ok"
