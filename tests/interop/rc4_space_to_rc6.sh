#!/usr/bin/env bash
# R52 (proto_db v2.0.0rc6 spec: a space the previous software wrote opens without data migration) across the three
# writers (phase 4, Task 17). proto_db v2.0.0rc4 writes the space of design spec 10.2 (py_write_space.py, the
# legacy venv: env_rc4.sh); its root is version 4. protoBaseST opens it, commits (a root 'st_mark' and a change
# of 'settings' read first) and dumps the space (PBNotation dumpSpace:to:): its root is version 7, and every byte
# of every segment rc4 wrote is unchanged (a prefix of the file now). Then proto_db v2.0.0rc6 reads it: its verifier accepts the space (exit 0: every record
# decoded, canonical and valid) and its dump equals protoBaseST's (compare_dumps.py, both under rc6).
# Every step is a process run to completion. The work directory is made with mktemp -d under
# $WORK/scratch when WORK is set (the phase workspace), else under tests/interop/out (the
# one scratch convention of tests/interop, final review M6) and left in place. Exit 77 without either venv.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc4.sh
source "$HERE/env_rc4.sh"
PY_RC4="$PY" PYTHONPATH_RC4="$PYTHONPATH"
unset PYTHONPATH
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export STPATH="$REPO/src:$REPO/examples/erp${STPATH:+:$STPATH}"
export PYTHONDONTWRITEBYTECODE=1
fail() { echo "FAIL: $*"; exit 1; }
ROOT="${WORK:+$WORK/scratch}"
ROOT="${ROOT:-$HERE/out}"
mkdir -p "$ROOT" || fail "cannot create $ROOT"
WORKDIR="$(mktemp -d "$ROOT/rc4-space-to-rc6.XXXXXX")" || fail "mktemp -d under $ROOT"
SPACE="$WORKDIR/space"
root_version() { "$PY_RC6" -c 'import sys, msgpack; print(msgpack.unpackb(open(sys.argv[1], "rb").read()[4:])["version"])' "$SPACE/space.root"; }

PYTHONPATH="$PYTHONPATH_RC4" "$PY_RC4" "$HERE/py_write_space.py" "$SPACE" || fail "rc4's py_write_space.py"
[[ "$(root_version)" == 4 ]] || fail "rc4 wrote a root of version $(root_version), not 4"
mkdir -p "$WORKDIR/before" "$WORKDIR/run"
cp -p "$SPACE"/*.seg "$WORKDIR/before/" || fail "cannot keep rc4's segments"

cat > "$WORKDIR/run/commit.st" <<'ST'
Import from: 'protobase'.
Import from: 'erp_model'.
| space db |
space := PBObjectSpace storage: (PBFileStorage path: Smalltalk arguments first).
[db := space openDatabase: 'erp'.
 db run: [:t |
   | settings |
   settings := t getRootObject: 'settings'.
   t setRootObject: 'settings' value: (settings withAll: { 'by' -> 'protoBaseST' }).
   t setRootObject: 'st_mark' value: 1].
 ('committed version ' , space storage readRoot version printString) displayNl.
 PBNotation dumpSpace: space to: (Smalltalk arguments at: 2)] ensure: [space close].
ST
out="$(cd "$WORKDIR/run" && "$PROTOST" commit.st "$SPACE" "$WORKDIR/st.json" 2>&1)" || fail "protoBaseST's commit: $out"
[[ "$out" == "committed version 7" ]] || fail "protoBaseST's commit: $out"
for seg in "$WORKDIR/before"/*.seg; do
    name="$(basename "$seg")"
    size="$(stat -c %s "$seg")"
    cmp -s -n "$size" "$seg" "$SPACE/$name" || fail "the segment $name rc4 wrote was rewritten"
done

PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/py_verify.py" "$SPACE" --out "$WORKDIR/py.json" > /dev/null \
    || fail "rc6's verifier exited $?"
PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/compare_dumps.py" "$WORKDIR/py.json" "$WORKDIR/st.json" \
    || fail "rc6's dump and protoBaseST's differ"
echo "rc4 space committed by protoBaseST and read by rc6 ok"
