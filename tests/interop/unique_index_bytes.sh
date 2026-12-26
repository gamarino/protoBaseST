#!/usr/bin/env bash
# A unique equality index crosses between proto_db v2.0.0rc6 and protoBaseST in both directions (phase 4,
# Task 13; rc6 spec R29; rc6 proto_db/indexing/equality.py: unique is persisted only when true, as the
# attribute after member_tokens, and an index without it reads as not unique).
#   1. protoBaseST writes a space (a version-7 root, phase 4 Task 17) holding the Dictionary d, with the unique index u and the
#      plain index p on the element; rc6 reads it: u is unique, p is not, a duplicate of u is refused
#      (ProtoValidationError), a new key is committed and read back. Before that, rc6's verifier accepts the space
#      and its dump equals protoBaseST's (compare_dumps.py --exact; Task 24 fix round 1).
#   2. rc6 writes the same space (a version-7 root); protoBaseST reads it: u is unique and holds unique as its
#      last state field, p holds none, a duplicate is refused (PBValidationError) in its own view; then
#      protoBaseST commits a new key over it (P4-53, which refused that commit until Task 17, is lifted), the
#      root stays version 7, and rc6 reads the key back with u still unique.
# Needs the rc6 venv, env_rc6.sh: exit 77 without the venv. The work directory is a new mktemp -d under
# $WORK/scratch when WORK is set (the phase workspace), else under tests/interop/out; it is kept.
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
TMP="$(mktemp -d "$ROOT/unique-index-bytes.XXXXXX")" || fail "cannot create a work directory under $ROOT"

cat > "$TMP/st.st" <<'ST'
Import from: 'protobase'.
| space db step out |
step := Smalltalk getenv: 'PBST_STEP'.
space := PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PBST_SPACE')).
step = 'write' ifTrue: [
  db := space newDatabase: 'db'.
  db newTransactionDo: [:x | x setRootObject: 'd' value: ((((x newDictionary setAt: 'a' value: 1) setAt: 'b' value: 2)
    addIndex: (PBEqualityIndex name: 'u' keySpec: PBKeySpec element unique: true))
    addIndex: (PBEqualityIndex name: 'p' keySpec: PBKeySpec element))].
  out := 'written version ' , space storage readRoot version printString].
(step = 'read' or: [step = 'view']) ifTrue: [
  db := space openDatabase: 'db'.
  out := db newTransactionDo: [:x | | d u p refused |
    d := x getRootObject: 'd'.
    u := d getIndex: 'u'. p := d getIndex: 'p'.
    refused := [d setAt: 'z' value: 1. 'accepted'] on: PBValidationError do: [:e | e return: 'refused'].
    step = 'read' ifTrue: [x setRootObject: 'd' value: (d setAt: 'c' value: 3)].
    'u ' , u isUnique printString , ' ' , (u _state keys asArray inject: '' into: [:acc :k | acc , k , ',']) ,
    ' p ' , p isUnique printString , ' ' , (p _state includesKey: 'unique') printString , ' duplicate ' , refused].
  out := out , ' version ' , space storage readRoot version printString].
space close.
out displayNl.
ST
cat > "$TMP/py.py" <<'PY'
import sys
from proto_db.errors import ProtoValidationError
from proto_db.indexing import EqualityIndex, KeySpec
from proto_db.storage.file import FileStorage
from proto_db.transactions import ObjectSpace

step, path = sys.argv[1], sys.argv[2]
space = ObjectSpace(FileStorage(path))
try:
    if step == "write":
        db = space.new_database("db")
        with db.new_transaction() as tr:
            d = tr.new_dictionary().set_at("a", 1).set_at("b", 2)
            d = d.add_index(EqualityIndex("u", KeySpec.element(), unique=True))
            d = d.add_index(EqualityIndex("p", KeySpec.element()))
            tr.set_root_object("d", d)
        print("written")
    else:
        db = space.open_database("db")
        with db.new_transaction() as tr:
            d = tr.get_root_object("d")
            u, p = d.get_index("u"), d.get_index("p")
            try:
                d.set_at("z", 1)
                refused = "accepted"
            except ProtoValidationError:
                refused = "refused"
            if step == "read":
                tr.set_root_object("d", d.set_at("c", 3))
            # The persisted fields of u in the order the space holds them (final review M21): as direction 2
            # checks protoBaseST's reading of rc6's record, this checks rc6's reading of protoBaseST's.
            print("u", u._is_unique(), "p", p._is_unique(), "duplicate", refused,
                  "keys", ",".join(sorted(str(k) for k in d.keys())), "fields", ",".join(u._state().keys()))
finally:
    space.close()
PY

st() { PBST_SPACE="$1" PBST_STEP="$2" "$PROTOST" "$TMP/st.st" 2> "$TMP/st-$2.err" | tail -n 1; }
py() { PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$TMP/py.py" "$2" "$1" 2> "$TMP/py-$2.err"; }

# 1. protoBaseST writes, rc6 reads and commits.
got="$(st "$TMP/st-space" write)"
[[ "$got" == "written version 7" ]] || fail "protoBaseST wrote '$got', not a version-7 root: $(head -c 600 "$TMP/st-write.err")"
PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/py_verify.py" "$TMP/st-space" --out "$TMP/st-space.py.json" > "$TMP/verify.out" 2>&1 \
    || fail "rc6's verifier refused protoBaseST's space: $(tail -n 3 "$TMP/verify.out")"
(cd "$HERE" && "$PROTOST" _st_rc6_dump.st "$TMP/st-space" "$TMP/st-space.st.json" > "$TMP/st-dump.out" 2>&1) \
    || fail "_st_rc6_dump.st exited $?: $(tail -n 3 "$TMP/st-dump.out")"
PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/compare_dumps.py" "$TMP/st-space.py.json" "$TMP/st-space.st.json" --exact \
    || fail "rc6's dump of protoBaseST's space differs from protoBaseST's"
got="$(py "$TMP/st-space" read)"
[[ "$got" == "u True p False duplicate refused keys a,b fields name,key_spec,groups,side,total_count,member_tokens,unique" ]] \
    || fail "rc6 reads protoBaseST's unique index as '$got': $(head -c 600 "$TMP/py-read.err")"
got="$(py "$TMP/st-space" check)"
[[ "$got" == "u True p False duplicate refused keys a,b,c fields name,key_spec,groups,side,total_count,member_tokens,unique" ]] \
    || fail "rc6 reads its commit over protoBaseST's space as '$got': $(head -c 600 "$TMP/py-check.err")"

# 2. rc6 writes, protoBaseST reads and commits, rc6 reads the commit.
got="$(py "$TMP/py-space" write)"
[[ "$got" == "written" ]] || fail "rc6 could not write: $(head -c 600 "$TMP/py-write.err")"
got="$(st "$TMP/py-space" view)"
[[ "$got" == "u true name,key_spec,groups,side,total_count,member_tokens,unique, p false false duplicate refused version 7" ]] \
    || fail "protoBaseST reads rc6's unique index as '$got': $(head -c 600 "$TMP/st-view.err")"
got="$(st "$TMP/py-space" read)"
[[ "$got" == "u true name,key_spec,groups,side,total_count,member_tokens,unique, p false false duplicate refused version 7" ]] \
    || fail "protoBaseST commits over rc6's unique index as '$got': $(head -c 600 "$TMP/st-read.err")"
got="$(py "$TMP/py-space" check)"
[[ "$got" == "u True p False duplicate refused keys a,b,c fields name,key_spec,groups,side,total_count,member_tokens,unique" ]] \
    || fail "rc6 reads protoBaseST's commit over its space as '$got': $(head -c 600 "$TMP/py-check.err")"
echo "a unique equality index crosses rc6 and protoBaseST in both directions (unique persisted only when true)"
