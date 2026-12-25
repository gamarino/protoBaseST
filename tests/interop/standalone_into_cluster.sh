#!/usr/bin/env bash
# Final review I3: an existing standalone space is brought into a protoBaseST cluster, for a space
# written by protoBaseST and one written by proto_db (py_standalone_space.py write). For each:
# proto_db reads the pointer of the plain root (label 0, no predecessor); _st_into_cluster.st
# convert opens the directory on three in-process nodes with clusterPath:, reads the old data on
# every node, commits on n1 and sync:s; then proto_db's verifier accepts the directory and
# py_standalone_space.py check reads it: space.root is a cluster root whose cluster_previous chain
# ends at that plain root, and the data holds the commit and the old token. The one-way refusal of
# PBFileStorage path: is in tests/unit/cluster_standalone_into_cluster.st. Every step is ordered
# by the processes' own output, never by time.
# Since phase 4 Task 17 a standalone root is version 7 (protoBaseST's and proto_db rc6's), and a protoBaseST
# cluster refuses a space above version 4 until Task 19 (pre-flight F7). So each case first checks that
# refusal on its version-7 space; the conversion then runs on a version-4 space: protoBaseST's root marked
# version 4 (as 0.5.0 wrote it, _st_into_cluster.st mark-v4), and proto_db's written by v2.0.0rc4 (env_rc4.sh,
# kept on rc4 as a legacy write until Task 19, decision P4-92). Reading, verifying and checking run under
# rc6 (env.sh). Exit 77 without either interop venv.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env.sh
source "$HERE/env.sh"
export STPATH="$REPO/src${STPATH:+:$STPATH}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

# convert <case> <expected token>: the space $TMP/<case> is standalone; it is converted and checked.
convert() {
    local space="$TMP/$1" plain out
    plain="$("$PY" "$HERE/py_standalone_space.py" pointer "$space")" || fail "$1: proto_db could not read the standalone root: $plain"
    out="$(cd "$HERE" && "$PROTOST" _st_into_cluster.st convert "$space" 2>&1)" || fail "$1: _st_into_cluster.st convert: $out"
    [[ "$(printf '%s\n' "$out" | tail -n 1)" == "converted $2" ]] || fail "$1: the cluster read another token: $out"
    "$PY" "$HERE/py_verify.py" "$space" --out "$TMP/$1.json" > /dev/null || fail "$1: proto_db's verifier exited $?"
    "$PY" "$HERE/py_standalone_space.py" check "$space" "$plain" "$2" || fail "$1: proto_db's reading of the converted space"
}

# The rc4 interpreter and path, for the legacy write (env_rc4.sh run in a subshell: it skips with 77).
rc4="$(unset PYTHONPATH; source "$HERE/env_rc4.sh" > /dev/null && printf '%s\n%s' "$PY" "$PYTHONPATH")"
status=$?
[[ $status -eq 0 ]] || { echo "SKIP: the rc4 interop venv (env_rc4.sh exited $status)"; exit 77; }
PY_RC4="$(printf '%s\n' "$rc4" | sed -n 1p)"
PYTHONPATH_RC4="$(printf '%s\n' "$rc4" | sed -n 2p)"
# refused <case>: a cluster refuses the version-7 standalone space $TMP/<case>-v7.
refused() {
    out="$(cd "$HERE" && "$PROTOST" _st_into_cluster.st refused "$TMP/$1-v7" 2>&1)" || fail "$1: refused: $out"
    [[ "$out" == "refused 7" ]] || fail "$1: a cluster opened a version-7 standalone space: $out"
}

out="$(cd "$HERE" && "$PROTOST" _st_into_cluster.st write-standalone "$TMP/st-v7" 2>&1)" || fail "write-standalone: $out"
[[ "$out" == "written 7" ]] || fail "protoBaseST wrote a standalone root that is not version 7: $out"
refused st
out="$(cd "$HERE" && "$PROTOST" _st_into_cluster.st write-standalone "$TMP/st" 2>&1)" || fail "write-standalone: $out"
out="$(cd "$HERE" && "$PROTOST" _st_into_cluster.st mark-v4 "$TMP/st" 2>&1)" || fail "mark-v4: $out"
[[ "$out" == "marked 4" ]] || fail "mark-v4 printed: $out"
convert st standalone
"$PY" "$HERE/py_standalone_space.py" write "$TMP/py-v7" || fail "rc6: py_standalone_space.py write exited $?"
refused py
PYTHONPATH="$PYTHONPATH_RC4" "$PY_RC4" "$HERE/py_standalone_space.py" write "$TMP/py" || fail "rc4: py_standalone_space.py write exited $?"
convert py proto_db
echo "standalone into cluster ok"
