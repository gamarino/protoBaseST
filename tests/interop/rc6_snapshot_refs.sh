#!/usr/bin/env bash
# Snapshot references, protoBaseST against proto_db v2.0.0rc6 itself: rc6 writes a database with two
# versions and prints base64(Snapshot.ref) of each (py_rc6_snapshot_refs.py); protoBaseST opens the space
# (read only: rc6 wrote its root at version 7), opens each version by that text with snapshotAt:, and its
# version, rootNames and ref (as base64) equal rc6's, so the bytes are the same. Needs the rc6 venv,
# env_rc6.sh (written by phase 1 task 10): exit 77 without it. rc6 also prints, per version, the "ref" of
# semantic(snapshot).version() (asserted in Python to be that same base64): protoBaseST opens that text too.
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
"$PY" "$HERE/py_rc6_snapshot_refs.py" "$TMP/space" > "$TMP/py.txt" || fail "proto_db could not write the database"
[[ -s "$TMP/py.txt" ]] || fail "proto_db printed no version"
cat > "$TMP/st_refs.st" <<'ST'
Import from: 'protobase'.
| space db |
space := PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PBST_SPACE')).
db := space openDatabase: 'db'.
db history do: [:entry |
  | text snap line |
  text := (db snapshotAt: entry) ref base64Encoded.
  (text includes: (Character value: 10)) ifTrue: [PBUserError signal: 'base64Encoded holds a line break'].
  snap := db snapshotAt: text.
  line := snap version printString , ' ' , text , ' ' , ((snap rootNames inject: '' into: [:acc :n |
    acc isEmpty ifTrue: [n] ifFalse: [acc , ',' , n]])).
  line displayNl.
  line displayNl].
space close.
ST
# protoBaseST opens the text rc6 printed, not its own: first check it opens by rc6's text.
cat > "$TMP/st_open.st" <<'ST'
Import from: 'protobase'.
| space db |
space := PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PBST_SPACE')).
db := space openDatabase: 'db'.
(Smalltalk getenv: 'PBST_TEXTS') lines do: [:text |
  | snap |
  snap := db snapshotAt: text.
  (snap version printString , ' ' , text , ' ' , ((snap rootNames inject: '' into: [:acc :n |
    acc isEmpty ifTrue: [n] ifFalse: [acc , ',' , n]]))) displayNl].
space close.
ST
export PBST_SPACE="$TMP/space"
PBST_TEXTS="$(awk '{print $2}' "$TMP/py.txt")" "$PROTOST" "$TMP/st_open.st" > "$TMP/st_open.txt" \
    || fail "protoBaseST could not open rc6's reference text"
diff "$TMP/py.txt" "$TMP/st_open.txt" || fail "opening rc6's text: proto_db (<) and protoBaseST (>) differ"
"$PROTOST" "$TMP/st_refs.st" > "$TMP/st.txt" || fail "protoBaseST could not make the references"
diff "$TMP/py.txt" "$TMP/st.txt" || fail "proto_db (<) and protoBaseST (>) references differ"
echo "rc6 snapshot refs ok"
