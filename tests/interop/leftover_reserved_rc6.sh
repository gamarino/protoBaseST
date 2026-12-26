#!/usr/bin/env bash
# A protoBaseST commit drops a leftover __intentLog (rc6 R55) and a __commitReport it does not write
# (rc6 D77), read back by proto_db v2.0.0rc6 in the format-4 space protoBaseST writes (phase 4, Task 8;
# rc6 transactions.py _applied_maps :4734-4751; tests/unit/precondition_leftovers.st is the same in
# protoBaseST alone). protoBaseST plants both roots by a commit through a test-only extension of
# PBTransaction (as a writer that holds them would leave them); rc6 lists the database's root names
# (tests/support/roots.py reserved_root_names: the objects map, reserved names included) and finds both;
# protoBaseST commits a write of x; rc6 lists the names again and finds neither, x included, and reads
# x and the plain root. After each protoBaseST write, rc6's verifier accepts the space and its dump equals
# protoBaseST's (_rc6_verify_dumps.sh). Needs the rc6 venv, env_rc6.sh: exit 77 without the venv. The work directory is
# a new mktemp -d under $WORK/scratch when WORK is set (the phase workspace), else under
# tests/interop/out; it is kept (the end-of-phase cleanup lists it).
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
TMP="$(mktemp -d "$ROOT/leftover-reserved.XXXXXX")" || fail "cannot create a work directory under $ROOT"

cat > "$TMP/st_write.st" <<'ST'
Import from: 'protobase'.
PBTransaction >> _plantReserved: aName value: aValue
  bookkeeping swap: [:st | st checkActive withWrite: aName value: aValue].
| space db |
space := PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PBST_SPACE')).
(Smalltalk getenv: 'PBST_STEP') = 'plant'
  ifTrue: [
    db := space newDatabase: 'db'.
    db newTransactionDo: [:x |
      x setRootObject: 'plain' value: 1.
      x _plantReserved: '__intentLog' value: (x newList appendLast: 'an intent').
      x _plantReserved: '__commitReport' value: (x newList appendLast: 'a report')]]
  ifFalse: [
    db := space openDatabase: 'db'.
    db newTransactionDo: [:x | x setRootObject: 'x' value: 1]].
space close.
'written' displayNl.
ST
cat > "$TMP/py_read.py" <<'PY'
import sys
from proto_db.storage.file import FileStorage
from proto_db.transactions import ObjectSpace

space = ObjectSpace(FileStorage(sys.argv[1]))
try:
    db = space.open_database("db")
    tr = db.new_transaction()
    try:
        names = sorted(tr._objects.keys())
        print(" ".join(names), tr.get_root_object("plain"), tr.get_root_object("x"))
    finally:
        tr.abort()
finally:
    space.close()
PY

PBST_SPACE="$TMP/space" PBST_STEP=plant "$PROTOST" "$TMP/st_write.st" > "$TMP/st1.txt" 2> "$TMP/st1.err" \
    || fail "protoBaseST could not plant the leftovers: $(head -c 600 "$TMP/st1.err")"
PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$TMP/py_read.py" "$TMP/space" > "$TMP/py1.txt" 2> "$TMP/py1.err" \
    || fail "proto_db could not read the planted space: $(head -c 600 "$TMP/py1.err")"
[[ "$(cat "$TMP/py1.txt")" == "__commitReport __intentLog plain 1 None" ]] \
    || fail "proto_db reads the planted space as '$(cat "$TMP/py1.txt")', not both leftovers and plain"
"$HERE/_rc6_verify_dumps.sh" "$TMP/space" "$TMP/verify-planted" "the planted space" || exit 1
PBST_SPACE="$TMP/space" PBST_STEP=commit "$PROTOST" "$TMP/st_write.st" > "$TMP/st2.txt" 2> "$TMP/st2.err" \
    || fail "protoBaseST could not commit over the leftovers: $(head -c 600 "$TMP/st2.err")"
PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$TMP/py_read.py" "$TMP/space" > "$TMP/py2.txt" 2> "$TMP/py2.err" \
    || fail "proto_db could not read the space after the commit: $(head -c 600 "$TMP/py2.err")"
[[ "$(cat "$TMP/py2.txt")" == "plain x 1 1" ]] \
    || fail "proto_db reads the space after the commit as '$(cat "$TMP/py2.txt")', not 'plain x 1 1' (the leftovers dropped)"
"$HERE/_rc6_verify_dumps.sh" "$TMP/space" "$TMP/verify-committed" "the space after the commit" || exit 1
echo "leftover __intentLog and __commitReport dropped by the next commit, read back by proto_db rc6; rc6's verifier accepts both spaces protoBaseST wrote, with identical dumps"
