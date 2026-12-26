#!/usr/bin/env bash
# The cluster protocol version is accepted between nodes of one version and refused by its version between
# nodes of different versions, both ways (phase 4, Tasks 19 and 20; proto_db v2.0.0rc6 spec R51, R63 and D75:
# every node of a cluster must apply the same validation and read the same records, so nodes of different
# protocol versions must not exchange messages). The readers and writers are real ones, never simulated:
#   - protoBaseST at this tree speaks 17, as proto_db v2.0.0rc6 (env.sh): each reads the other's 'want'
#     message (and its own);
#   - protoBaseST refuses, by their version, the 'want' messages of proto_db v2.0.0rc4 (14, the rc4 venv:
#     env_rc4.sh), of proto_db v2.0.0rc5 (16, its proto_db package extracted with `git archive v2.0.0rc5
#     proto_db` from $PROTOBASE_REPO and run with the rc6 venv's interpreter) and of protoBaseST at commit
#     8425931 (16, phase 4 Task 19, extracted with `git archive 8425931 src`);
#   - each of those (rc4, rc5, protoBaseST at 8425931) and protoBaseST v0.5.0 (14, `git archive v0.5.0 src`)
#     refuses protoBaseST's message of 17 with its own error text, naming 17 and the version it speaks.
# A reader or writer of protocol 15 has no released implementation; tests/unit/cluster_preconditions.st checks
# that a decode at 15 (PBClusterMessage decodeRecorded:protocol: 15) refuses 17, and that 15 is refused. The
# work directory is a new mktemp -d under $WORK/scratch when WORK is set (the phase workspace), else under
# tests/interop/out; it is kept (nothing is deleted; the end-of-phase cleanup lists it). Every step is a
# process run to completion; nothing depends on timing. Exit 77 without a venv, the tag v0.5.0 or git. Without
# the commit 8425931 (a squash merge makes it unreachable in a fresh clone) or the ProtoBase tag v2.0.0rc5, only
# that leg is skipped, named by a "SKIP:" line before the last line; the rc6, rc4 and v0.5.0 legs still run
# (final review M8).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
PROTOST="${PROTOST:-protost}"
fail() { echo "FAIL: $*"; exit 1; }
command -v git > /dev/null 2>&1 || { echo "SKIP: git not found"; exit 77; }
git -C "$REPO" rev-parse -q --verify refs/tags/v0.5.0 > /dev/null 2>&1 || { echo "SKIP: no tag v0.5.0"; exit 77; }
HAVE_ST16=1; HAVE_RC5=1; skips=()
git -C "$REPO" cat-file -e 8425931^{commit} 2> /dev/null \
    || { HAVE_ST16=0; skips+=("SKIP: no commit 8425931 (protoBaseST at protocol 16): its legs not run"); }
PROTOBASE_REPO="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
git -C "$PROTOBASE_REPO" rev-parse -q --verify refs/tags/v2.0.0rc5 > /dev/null 2>&1 \
    || { HAVE_RC5=0; skips+=("SKIP: no ProtoBase checkout with the tag v2.0.0rc5 at $PROTOBASE_REPO: its legs not run"); }
# The two venvs: env_rc4.sh and env.sh each set PY and PYTHONPATH (or skip, exit 77).
saved_pythonpath="${PYTHONPATH:-}"
# shellcheck source=env_rc4.sh
source "$HERE/env_rc4.sh"
PY4="$PY"; PP4="$PYTHONPATH"
export PYTHONPATH="$saved_pythonpath"
# shellcheck source=env.sh
source "$HERE/env.sh"
PY6="$PY"; PP6="$PYTHONPATH"
ROOT="${WORK:+$WORK/scratch}"
ROOT="${ROOT:-$HERE/out}"
mkdir -p "$ROOT" || fail "cannot create $ROOT"
WORKDIR="$(mktemp -d "$ROOT/protocol-refusal.XXXXXX")" || fail "cannot create a work directory under $ROOT"
mkdir -p "$WORKDIR/v050" "$WORKDIR/st16" "$WORKDIR/rc5" "$WORKDIR/run" || fail "cannot make $WORKDIR"
git -C "$REPO" archive v0.5.0 src | tar -x -C "$WORKDIR/v050" || fail "cannot extract v0.5.0 src"
[[ $HAVE_ST16 -eq 0 ]] || git -C "$REPO" archive 8425931 src | tar -x -C "$WORKDIR/st16" || fail "cannot extract protoBaseST 8425931 src"
[[ $HAVE_RC5 -eq 0 ]] || git -C "$PROTOBASE_REPO" archive v2.0.0rc5 proto_db | tar -x -C "$WORKDIR/rc5" || fail "cannot extract proto_db v2.0.0rc5"

cat > "$WORKDIR/run/st.st" <<'ST'
Import from: 'protobase'.
"st.st write <file>: a 'want' message of this tree's protocol. st.st read <file>...: each file decoded, its
 outcome printed (the protocol version read, or the refusal's class and text)."
| args |
args := Smalltalk arguments.
args first = 'write' ifTrue: [
  (FileReference path: (args at: 2)) binaryContents: (PBClusterMessage type: 'want' from: 'n0' fields: #()) encode.
  ('wrote protocol ' , PBClusterMessage protocolVersion printString) displayNl].
args first = 'read' ifTrue: [
  (args allButFirst) do: [:path |
    ([| m | m := PBClusterMessage decode: (FileReference path: path) binaryContents. 'read ' , m type]
      on: Error do: [:e | e return: 'refused ' , e class name , ': ' , e messageText]) displayNl]].
ST
cat > "$WORKDIR/run/py.py" <<'PY'
"""py.py write <file> | read <file>: a 'want' message of this proto_db's protocol, or the outcome of decoding one."""
import sys
from proto_db.cluster import protocol
if sys.argv[1] == "write":
    with open(sys.argv[2], "wb") as f:
        f.write(protocol.encode_message(protocol.make_message("want", "py")))
    print("wrote protocol %d" % protocol.PROTOCOL_VERSION)
else:
    with open(sys.argv[2], "rb") as f:
        data = f.read()
    try:
        print("read " + protocol.decode_message(data)["type"])
    except protocol.ClusterProtocolError as e:
        print("refused %s: %s" % (type(e).__name__, e))
PY

st() { (cd "$WORKDIR/run" && STPATH="$1" "$PROTOST" st.st "${@:2}" 2>&1); }
py4() { (cd "$WORKDIR/run" && PYTHONPATH="$PP4" "$PY4" py.py "$@" 2>&1); }
py6() { (cd "$WORKDIR/run" && PYTHONPATH="$PP6" "$PY6" py.py "$@" 2>&1); }
py5() { (cd "$WORKDIR/run" && PYTHONPATH="$WORKDIR/rc5" PYTHONDONTWRITEBYTECODE=1 "$PY6" py.py "$@" 2>&1); }

# The five writers.
out="$(st "$REPO/src" write "$WORKDIR/st17.bin")"; [[ "$out" == "wrote protocol 17" ]] || fail "protoBaseST's write: $out"
if [[ $HAVE_ST16 -eq 1 ]]; then
    out="$(st "$WORKDIR/st16/src" write "$WORKDIR/st16.bin")"; [[ "$out" == "wrote protocol 16" ]] || fail "protoBaseST 8425931's write: $out"
fi
out="$(py4 write "$WORKDIR/py14.bin")"; [[ "$out" == "wrote protocol 14" ]] || fail "proto_db rc4's write: $out"
if [[ $HAVE_RC5 -eq 1 ]]; then
    out="$(py5 write "$WORKDIR/py16.bin")"; [[ "$out" == "wrote protocol 16" ]] || fail "proto_db rc5's write: $out"
fi
out="$(py6 write "$WORKDIR/py17.bin")"; [[ "$out" == "wrote protocol 17" ]] || fail "proto_db rc6's write: $out"

# protoBaseST (17) reads its own and rc6's, and refuses 14 and 16.
files=("$WORKDIR/st17.bin" "$WORKDIR/py17.bin" "$WORKDIR/py14.bin")
expected="read want
read want
refused PBClusterProtocolError: Unsupported protocol version 14 (this node speaks version 17)"
refused16="refused PBClusterProtocolError: Unsupported protocol version 16 (this node speaks version 17)"
[[ $HAVE_RC5 -eq 0 ]] || { files+=("$WORKDIR/py16.bin"); expected+=$'\n'"$refused16"; }
[[ $HAVE_ST16 -eq 0 ]] || { files+=("$WORKDIR/st16.bin"); expected+=$'\n'"$refused16"; }
out="$(st "$REPO/src" read "${files[@]}")"
[[ "$out" == "$expected" ]] || fail "protoBaseST 17 reads: $(tr '\n' '|' <<< "$out")"

# proto_db rc6 (17) reads its own and protoBaseST's.
out="$(py6 read "$WORKDIR/py17.bin")"; [[ "$out" == "read want" ]] || fail "proto_db rc6 reads its own: $out"
out="$(py6 read "$WORKDIR/st17.bin")"; [[ "$out" == "read want" ]] || fail "proto_db rc6 (17) reads protoBaseST's 17: $out"

# The readers of 14 and 16 read their own and refuse 17.
out="$(py4 read "$WORKDIR/py14.bin")"; [[ "$out" == "read want" ]] || fail "proto_db rc4 reads its own: $out"
out="$(py4 read "$WORKDIR/st17.bin")"
[[ "$out" == "refused ClusterProtocolError: Unsupported protocol version 17 (this node speaks version 14)" ]] \
    || fail "proto_db rc4 (14) reads protoBaseST's 17: $out"
if [[ $HAVE_RC5 -eq 1 ]]; then
    out="$(py5 read "$WORKDIR/py16.bin")"; [[ "$out" == "read want" ]] || fail "proto_db rc5 reads its own: $out"
    out="$(py5 read "$WORKDIR/st17.bin")"
    [[ "$out" == "refused ClusterProtocolError: Unsupported protocol version 17 (this node speaks version 16)" ]] \
        || fail "proto_db rc5 (16) reads protoBaseST's 17: $out"
fi
if [[ $HAVE_ST16 -eq 1 ]]; then
    files=("$WORKDIR/st16.bin"); expected="read want"
    [[ $HAVE_RC5 -eq 0 ]] || { files+=("$WORKDIR/py16.bin"); expected+=$'\n'"read want"; }
    files+=("$WORKDIR/st17.bin")
    expected+=$'\n'"refused PBClusterProtocolError: Unsupported protocol version 17 (this node speaks version 16)"
    out="$(st "$WORKDIR/st16/src" read "${files[@]}")"
    [[ "$out" == "$expected" ]] || fail "protoBaseST 8425931 (16) reads: $(tr '\n' '|' <<< "$out")"
fi
out="$(st "$WORKDIR/v050/src" read "$WORKDIR/py14.bin" "$WORKDIR/st17.bin")"
expected="read want
refused PBClusterProtocolError: Unsupported protocol version 17 (this node speaks version 14)"
[[ "$out" == "$expected" ]] || fail "protoBaseST v0.5.0 (14) reads: $(tr '\n' '|' <<< "$out")"
for line in "${skips[@]}"; do echo "$line"; done
echo "protocol acceptance at 17 and refusal both ways ok"
