#!/usr/bin/env bash
# The acceptor log of log format 3 both ways (phase 4, Task 19; proto_db v2.0.0rc6 cluster/rootlog.py
# _versioned, _unwrap, _write, _decode; pre-flight F7). Each side writes one acceptor log with the same entries,
# in the same order, through its own log class (protoBaseST PBAcceptorLog, rc6 RootsLog): a promise, a plain
# committed root of version 4, an accepted and a committed root of version 7, a committed root of version 8 and
# the rejoined marker. The version-7 and version-8 roots are versioned entries (kind 7), and the first of them
# raises the header to log format 3. Then each side reads the other's log, entry for entry: the kind, the label,
# the epoch, the segment, the offset and the storage format version of every entry, the header version, and the
# accepted and committed roots with their versions, printed in one shared notation; the two readings of each log
# must be equal and equal to the expected listing. The two files must also be identical byte for byte. The work
# directory is made with mktemp -d under $WORK/scratch when WORK is set (the phase workspace), else under
# tests/interop/out (the one scratch convention of tests/interop, final review M6), and left in place (nothing is deleted). Every
# step is a process run to completion; nothing depends on timing. rc6 runs from the venv (env_rc6.sh, exit 77
# without it).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
source "$HERE/env_rc6.sh"
fail() { echo "FAIL: $*"; exit 1; }
ROOT="${WORK:+$WORK/scratch}"
ROOT="${ROOT:-$HERE/out}"
mkdir -p "$ROOT" || fail "cannot create $ROOT"
WORKDIR="$(mktemp -d "$ROOT/rootlog-v3-both-ways.XXXXXX")" || fail "mktemp -d under $ROOT"
mkdir -p "$WORKDIR/run" "$WORKDIR/st" "$WORKDIR/py" || fail "cannot make $WORKDIR"
SEG=000102030405060708090a0b0c0d0e0f

cat > "$WORKDIR/run/write.st" <<'ST'
Import from: 'protobase'.
| log seg |
seg := #[0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15].
log := PBAcceptorLog path: Smalltalk arguments first.
[log promise: 3.
 log append: #committed label: 3 root: (PBRootRecord segment: seg offset: 26 epoch: 9).
 log append: #accepted label: 3 root: (PBRootRecord version: 7 segment: seg offset: 40 epoch: 10).
 log append: #committed label: 3 root: (PBRootRecord version: 7 segment: seg offset: 40 epoch: 10).
 log append: #committed label: 4 root: (PBRootRecord version: 8 segment: seg offset: 60 epoch: 11).
 log markRejoined] ensure: [log close].
'written' displayNl.
ST
cat > "$WORKDIR/run/read.st" <<'ST'
Import from: 'protobase'.
| path scan roots root |
path := Smalltalk arguments first.
scan := PBFramedLog read: path kind: 'ROOT'.
roots := PBAcceptorLog decode: scan payloads path: path.
('header ' , scan version printString) displayNl.
roots entries do: [:e |
  ('entry ' , e kind printString , ' ' , e label printString , ' '
    , (e root isNil ifTrue: ['0 - 0'] ifFalse: [e root epoch printString , ' ' , e root segmentHex , ' ' , e root offset printString])
    , ' ' , e version printString) displayNl].
root := [:aLabeledRoot | aLabeledRoot isNil ifTrue: ['none'] ifFalse: [aLabeledRoot label printString , ' '
  , (aLabeledRoot record isNil ifTrue: ['0'] ifFalse: [aLabeledRoot record epoch printString , ' v'
    , aLabeledRoot record version printString])]].
('accepted ' , (root value: roots accepted)) displayNl.
('committed ' , (root value: roots committed)) displayNl.
('promise ' , roots promise printString , ' rejoined ' , roots isRejoined printString) displayNl.
ST
cat > "$WORKDIR/run/rootlog.py" <<'PY'
import sys
import uuid

from proto_db.cluster import rootlog
from proto_db.storage.format import RootRecord
from proto_db.storage.logfile import HEADER_SIZE, header_version, read_log

mode, path = sys.argv[1], sys.argv[2]
seg = uuid.UUID(bytes=bytes(range(16)))
if mode == "write":
    log = rootlog.RootsLog(path)
    try:
        log.promise(3)
        log.append("committed", 3, RootRecord(4, seg, 26, 9))
        log.append("accepted", 3, RootRecord(7, seg, 40, 10))
        log.append("committed", 3, RootRecord(7, seg, 40, 10))
        log.append("committed", 4, RootRecord(8, seg, 60, 11))
        log.mark_rejoined()
    finally:
        log.close()
    print("written")
else:
    with open(path, "rb") as f:
        print("header", header_version(f.read(HEADER_SIZE)))
    payloads = read_log(path, rootlog.LOG_KIND)
    for payload in payloads:
        version, inner = rootlog._unwrap(payload, path)
        code, label, epoch, segment, offset = rootlog._ENTRY.unpack(inner)
        where = "0 - 0" if epoch == 0 else "%d %s %d" % (epoch, segment.hex(), offset)
        print("entry %d %d %s %d" % (code, label, where, version))
    roots = rootlog._decode(payloads, path)

    def root(pair):
        if pair is None:
            return "none"
        label, record = pair
        return "%d %s" % (label, "0" if record is None else "%d v%d" % (record.epoch, record.version))
    print("accepted", root(roots.accepted))
    print("committed", root(roots.committed))
    print("promise %d rejoined %s" % (roots.promised, "true" if not roots.empty else "false"))
PY

expected="$(cat <<EOF
header 3
entry 3 3 0 - 0 4
entry 2 3 9 $SEG 26 4
entry 1 3 10 $SEG 40 7
entry 2 3 10 $SEG 40 7
entry 2 4 11 $SEG 60 8
entry 4 0 0 - 0 4
accepted 3 10 v7
committed 4 11 v8
promise 3 rejoined true
EOF
)"
st_read() { (cd "$WORKDIR/run" && STPATH="$REPO/src" "$PROTOST" read.st "$1" 2>&1); }
py_read() { (cd "$WORKDIR/run" && PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" rootlog.py read "$1" 2>&1); }

out="$(cd "$WORKDIR/run" && STPATH="$REPO/src" "$PROTOST" write.st "$WORKDIR/st/n0.roots" 2>&1)" || fail "protoBaseST's write: $out"
[[ "$out" == "written" ]] || fail "protoBaseST's write: $out"
out="$(cd "$WORKDIR/run" && PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" rootlog.py write "$WORKDIR/py/n0.roots" 2>&1)" \
    || fail "rc6's write: $out"
[[ "$out" == "written" ]] || fail "rc6's write: $out"

for side in st py; do
    log="$WORKDIR/$side/n0.roots"
    a="$(st_read "$log")" || fail "protoBaseST reading the $side log: $a"
    b="$(py_read "$log")" || fail "rc6 reading the $side log: $b"
    [[ "$a" == "$expected" ]] || fail "protoBaseST reads the $side log as:"$'\n'"$a"$'\n'"expected:"$'\n'"$expected"
    [[ "$b" == "$expected" ]] || fail "rc6 reads the $side log as:"$'\n'"$b"$'\n'"expected:"$'\n'"$expected"
done
cmp -s "$WORKDIR/st/n0.roots" "$WORKDIR/py/n0.roots" \
    || fail "the two logs differ byte for byte ($(sha256sum "$WORKDIR/st/n0.roots" "$WORKDIR/py/n0.roots" | tr '\n' ' '))"
echo "acceptor log format 3 both ways ok"
