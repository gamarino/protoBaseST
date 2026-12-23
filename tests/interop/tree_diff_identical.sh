#!/usr/bin/env bash
# The structural diff of keyed trees, protoBaseST against proto_db v2.0.0rc6 itself (phase 4, Task 7;
# rc6 proto_db/collections/diff.py changed_keys; rc6 spec R65; Review Focus 2). py_tree_diff.py builds 200
# seeded pairs of Dictionaries with rc6, writes them to a space and prints rc6's changed keys of each pair,
# computed on the trees read back from the space; protoBaseST opens the same space and prints
# PBTreeDiff changedKeysFrom:to: of the same pairs (both directions must agree). The lines must be
# identical. rc6's output is pinned: 200 pairs, 2457 changed keys, 9 pairs without a change, and its
# SHA-256, so a change of the generator or of rc6 shows here before a comparison passes on other data.
# Needs the rc6 venv, env_rc6.sh: exit 77 without the venv. The work directory is a new mktemp -d under
# $WORK/scratch when WORK is set (the phase workspace), else under tests/interop/out; it is kept (the
# end-of-phase cleanup lists it).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export PYTHONDONTWRITEBYTECODE=1
export STPATH="$REPO/src${STPATH:+:$STPATH}"
fail() { echo "FAIL: $*"; exit 1; }
ROOT="${WORK:+$WORK/scratch}"
ROOT="${ROOT:-$HERE/out}"
mkdir -p "$ROOT" || fail "cannot create $ROOT"
TMP="$(mktemp -d "$ROOT/tree-diff.XXXXXX")" || fail "cannot create a work directory under $ROOT"

PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/py_tree_diff.py" "$TMP/space" > "$TMP/py.txt" \
    || fail "proto_db could not write the pairs"
[[ "$(wc -l < "$TMP/py.txt")" -eq 200 ]] || fail "proto_db printed $(wc -l < "$TMP/py.txt") pairs, not 200"
[[ "$(awk '{s += $2} END {print s}' "$TMP/py.txt")" -eq 2457 ]] \
    || fail "proto_db's pairs hold $(awk '{s += $2} END {print s}' "$TMP/py.txt") changed keys, not the pinned 2457"
[[ "$(awk '$2 == 0' "$TMP/py.txt" | wc -l)" -eq 9 ]] || fail "proto_db's pairs without a change are not the pinned 9"
[[ "$(sha256sum < "$TMP/py.txt" | cut -d' ' -f1)" == 0d32bc84c5358f9206ddf4c7bbd5f684b085fece084cd5a7a51eded3edf1eeb0 ]] \
    || fail "proto_db's output is not the pinned one (SHA-256)"

cat > "$TMP/st_tree_diff.st" <<'ST'
Import from: 'protobase'.
| space db snap |
space := PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PBST_SPACE')).
db := space openDatabase: 'db'.
snap := db snapshotAt: db history first.
0 to: 199 do: [:i |
  | old new keys line |
  old := (snap getRootObject: 'o' , i printString) stateAt: 'root'.
  new := (snap getRootObject: 'n' , i printString) stateAt: 'root'.
  keys := (PBTreeDiff changedKeysFrom: old to: new) asArray.
  (PBTreeDiff changedKeysFrom: new to: old) asArray = keys ifFalse: [
    PBUserError signal: 'pair ' , i printString , ': the two directions differ'].
  line := WriteStream on: String new.
  line nextPutAll: i printString; nextPutAll: ' '; nextPutAll: keys size printString.
  keys do: [:k | line nextPutAll: ' '; nextPutAll: (PBCodec _pyRepr: k)].
  line contents displayNl].
space close.
ST
PBST_SPACE="$TMP/space" "$PROTOST" "$TMP/st_tree_diff.st" > "$TMP/st.txt" 2> "$TMP/st.err" \
    || fail "protoBaseST could not diff the pairs: $(head -c 600 "$TMP/st.err")"
diff "$TMP/py.txt" "$TMP/st.txt" > "$TMP/diff.txt" || fail "proto_db (<) and protoBaseST (>) differ: $(head -c 1200 "$TMP/diff.txt")"
echo "tree diff identical to proto_db on 200 pairs (2457 changed keys)"
