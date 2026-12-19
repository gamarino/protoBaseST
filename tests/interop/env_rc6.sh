# Sourced by the rc6 interop tests. Exports PY_RC6, PYTHONPATH_RC6 and PROTOST, or skips (exit 77) without
# the venv; a venv that holds another proto_db than setup_venv_rc6.sh pins fails (exit 1). It does not touch
# PY or PYTHONPATH, so it can be sourced beside env.sh (the rc4 venv).
_interop_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ ! -x "$_interop_dir/.venv-rc6/bin/python" || ! -d "$_interop_dir/.venv-rc6/protobase/proto_db" ]]; then
    echo "SKIP: venv missing (run tests/interop/setup_venv_rc6.sh)"
    exit 77
fi
# The venv must hold the proto_db that setup_venv_rc6.sh pins: a stale one fails, never runs silently.
_pinned="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$_interop_dir/setup_venv_rc6.sh")"
_held="$(cat "$_interop_dir/.venv-rc6/protobase/.commit" 2>/dev/null || true)"
if [[ -z "$_pinned" || "$_held" != "$_pinned"* ]]; then
    echo "FAIL: the rc6 interop venv holds proto_db ${_held:-of unknown commit}, not $_pinned (run tests/interop/setup_venv_rc6.sh)"
    exit 1
fi
unset _pinned _held
# The corpus needs the standard library's sqlite3 (setup_venv_rc6.sh refuses an interpreter without it).
if ! "$_interop_dir/.venv-rc6/bin/python" -c 'import sqlite3' 2>/dev/null; then
    echo "FAIL: the rc6 interop venv's interpreter has no sqlite3 (run tests/interop/setup_venv_rc6.sh with a PYTHON that has it)"
    exit 1
fi
export PY_RC6="$_interop_dir/.venv-rc6/bin/python"
export PYTHONPATH_RC6="$_interop_dir/.venv-rc6/protobase${PYTHONPATH:+:$PYTHONPATH}"
export PROTOST="${PROTOST:-protost}"
unset _interop_dir
