#!/usr/bin/env bash
# The cluster protocol version is refused by its version, both ways (phase 4, Task 19; proto_db v2.0.0rc6 spec
# R51, R63: every node of a cluster must apply the same validation, so nodes of different protocol versions must
# not exchange messages). The readers are real ones, never simulated:
#   - protoBaseST at this tree speaks 16: it writes a 'want' message, and refuses the 'want' messages that
#     proto_db v2.0.0rc4 (protocol 14) and proto_db v2.0.0rc6 (protocol 17) write, by their version;
#   - proto_db v2.0.0rc4 (protocol 14, the rc4 venv: env_rc4.sh) and v2.0.0rc6 (protocol 17, env.sh) each refuse
#     protoBaseST's message of 16 with their ClusterProtocolError, naming 16 and the version they speak;
#   - protoBaseST v0.5.0 (protocol 14), extracted with `git archive v0.5.0 src`, refuses it too.
# A reader of protocol 15 has no released implementation; tests/unit/cluster_preconditions.st checks that a
# decode at 15 (PBClusterMessage decodeRecorded:protocol: 15) refuses 16. The work directory is a new
# mktemp -d under $WORK/scratch when WORK is set (the phase workspace), else under tests/interop/out; it is
# kept (nothing is deleted; the end-of-phase cleanup lists it). Every step is a process run
# to completion; nothing depends on timing. Exit 77 without a venv, the tag v0.5.0 or git.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
PROTOST="${PROTOST:-protost}"
fail() { echo "FAIL: $*"; exit 1; }
command -v git > /dev/null 2>&1 || { echo "SKIP: git not found"; exit 77; }
git -C "$REPO" rev-parse -q --verify refs/tags/v0.5.0 > /dev/null 2>&1 || { echo "SKIP: no tag v0.5.0"; exit 77; }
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
mkdir -p "$WORKDIR/v050" "$WORKDIR/run" || fail "cannot make $WORKDIR"
git -C "$REPO" archive v0.5.0 src | tar -x -C "$WORKDIR/v050" || fail "cannot extract v0.5.0 src"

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

# The three writers.
out="$(st "$REPO/src" write "$WORKDIR/st16.bin")"; [[ "$out" == "wrote protocol 16" ]] || fail "protoBaseST's write: $out"
out="$(py4 write "$WORKDIR/py14.bin")"; [[ "$out" == "wrote protocol 14" ]] || fail "proto_db rc4's write: $out"
out="$(py6 write "$WORKDIR/py17.bin")"; [[ "$out" == "wrote protocol 17" ]] || fail "proto_db rc6's write: $out"

# protoBaseST (16) refuses 14 and 17, and reads its own.
out="$(st "$REPO/src" read "$WORKDIR/st16.bin" "$WORKDIR/py14.bin" "$WORKDIR/py17.bin")"
expected="read want
refused PBClusterProtocolError: Unsupported protocol version 14 (this node speaks version 16)
refused PBClusterProtocolError: Unsupported protocol version 17 (this node speaks version 16)"
[[ "$out" == "$expected" ]] || fail "protoBaseST 16 reads: $(tr '\n' '|' <<< "$out")"

# The readers of 14 and 17 refuse 16 (and read their own).
out="$(py4 read "$WORKDIR/py14.bin")"; [[ "$out" == "read want" ]] || fail "proto_db rc4 reads its own: $out"
out="$(py4 read "$WORKDIR/st16.bin")"
[[ "$out" == "refused ClusterProtocolError: Unsupported protocol version 16 (this node speaks version 14)" ]] \
    || fail "proto_db rc4 (14) reads protoBaseST's 16: $out"
out="$(py6 read "$WORKDIR/py17.bin")"; [[ "$out" == "read want" ]] || fail "proto_db rc6 reads its own: $out"
out="$(py6 read "$WORKDIR/st16.bin")"
[[ "$out" == "refused ClusterProtocolError: Unsupported protocol version 16 (this node speaks version 17)" ]] \
    || fail "proto_db rc6 (17) reads protoBaseST's 16: $out"
out="$(st "$WORKDIR/v050/src" read "$WORKDIR/py14.bin" "$WORKDIR/st16.bin")"
expected="read want
refused PBClusterProtocolError: Unsupported protocol version 16 (this node speaks version 14)"
[[ "$out" == "$expected" ]] || fail "protoBaseST v0.5.0 (14) reads: $(tr '\n' '|' <<< "$out")"
echo "protocol refusal both ways ok"
