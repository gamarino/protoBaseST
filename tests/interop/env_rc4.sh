# Sourced by what stays on proto_db v2.0.0rc4 after phase 4 Task 17 moved the interop harnesses to v2.0.0rc6
# (env.sh; P4-20, decision P4-92), each a legacy read or write of a version-4 space: rc4_space_to_rc6.sh (rc4
# writes the space rc6 reads), standalone_into_cluster.sh (rc4 writes the standalone space a cluster converts,
# until Task 19 brings version-7 spaces into a cluster), and the recorders of rc4 vectors
# (tests/conformance/fetch_query_vectors.sh, fetch_vector_math_vectors.sh, fetch_rkd_v4_seeds.sh). Sets PY,
# PYTHONPATH and PROTOST, or skips (exit 77) without the venv; a venv that holds another ProtoBase than
# setup_venv.sh pins fails (exit 1).
_interop_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ ! -x "$_interop_dir/.venv/bin/python" || ! -d "$_interop_dir/.venv/protobase/proto_db" ]]; then
    echo "SKIP: venv missing (run tests/interop/setup_venv.sh)"
    exit 77
fi
# The venv must hold the ProtoBase that setup_venv.sh pins: a stale one fails, never runs silently.
_pinned="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$_interop_dir/setup_venv.sh")"
_held="$(cat "$_interop_dir/.venv/protobase/.commit" 2>/dev/null || true)"
if [[ -z "$_pinned" || "$_held" != "$_pinned"* ]]; then
    echo "FAIL: the interop venv holds ProtoBase ${_held:-of unknown commit}, not $_pinned (run tests/interop/setup_venv.sh)"
    exit 1
fi
unset _pinned _held
export PY="$_interop_dir/.venv/bin/python"
export PYTHONPATH="$_interop_dir/.venv/protobase${PYTHONPATH:+:$PYTHONPATH}"
export PROTOST="${PROTOST:-protost}"
unset _interop_dir
