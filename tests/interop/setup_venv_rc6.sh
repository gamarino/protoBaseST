#!/usr/bin/env bash
# Creates the second Python side of the interop tests: proto_db pinned at v2.0.0rc6, for the rc6 read
# corpus (rc6_snapshot_refs.sh, rc6_absence_hashes.sh and their successors). Idempotent. The first venv
# (setup_venv.sh, rc4) stays the one the write round trips use.
#
#   tests/interop/.venv-rc6/            venv made with --system-site-packages
#   tests/interop/.venv-rc6/protobase/  proto_db, docs/kit and examples/tutorial extracted with
#                                       `git archive v2.0.0rc6`
#
# msgpack==1.2.4 (proto_db needs msgpack >= 1.2.0 and its C extension), mcp==1.30.0 (the MCP SDK of the
# chapters 15 and 15a; rc6's pyproject names 1.30.0 as the tested version of its "agent" extra) and pytest==9.2.0
# (rc6's "dev" extra names pytest unpinned; tests/interop/rc6_step6.sh runs rc6's own
# tests/conformance/test_catalog_cross_language.py with it, plan phase 3 Task 18) are each installed only when the
# import is missing or another version. No other package is installed; those three installs are the only use of the
# network. proto_db v2.0.0rc6 requires Python 3.12 or newer, and the corpus needs the
# standard library's sqlite3 (chapter semantic/14a): an interpreter built without it is refused, and an existing venv
# whose interpreter lacks it is moved aside (to .venv-rc6.stale/<time>, never deleted) and made again. Environment:
# PYTHON (default python3), PROTOBASE_REPO (default ../ProtoBase).
set -euo pipefail

TAG="v2.0.0rc6"
TAG_COMMIT="3b81342"
MSGPACK_VERSION="1.2.4"
MCP_VERSION="1.30.0"
PYTEST_VERSION="9.2.0"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="${PROTOBASE_REPO:-$HERE/../../../ProtoBase}"
VENV="$HERE/.venv-rc6"
PYTHON="${PYTHON:-python3}"

die() { echo "setup_venv_rc6: $*" >&2; exit 1; }

command -v "$PYTHON" >/dev/null 2>&1 || die "Python not found: $PYTHON (set PYTHON)"
"$PYTHON" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 12) else 1)' \
    || die "Python 3.12 or newer is required ($("$PYTHON" -V 2>&1))"
"$PYTHON" -c 'import sqlite3' 2>/dev/null \
    || die "$PYTHON ($(command -v "$PYTHON")) was built without the standard library's sqlite3, which the rc6 corpus needs; set PYTHON to an interpreter that has it (python -c 'import sqlite3')"

[[ -d "$SRC" ]] || die "proto_db repository not found: $SRC (set PROTOBASE_REPO)"
full="$(git -C "$SRC" rev-parse --verify --quiet "$TAG^{commit}")" || die "tag $TAG not found in $SRC"
[[ "$full" == "$TAG_COMMIT"* ]] || die "$TAG resolves to ${full:0:7}, expected $TAG_COMMIT"

# A venv made on an interpreter without sqlite3 (before this check existed) is moved aside, never deleted.
if [[ -x "$VENV/bin/python" ]] && ! "$VENV/bin/python" -c 'import sqlite3' 2>/dev/null; then
    mkdir -p "$HERE/.venv-rc6.stale"
    stale="$HERE/.venv-rc6.stale/$(date +%s)"
    mv "$VENV" "$stale"
    echo "setup_venv_rc6: the venv's interpreter has no sqlite3: moved aside to $stale"
fi
if [[ ! -x "$VENV/bin/python" ]]; then
    "$PYTHON" -m venv --system-site-packages "$VENV"
fi
PY="$VENV/bin/python"

if ! "$PY" -c "import msgpack, sys; sys.exit(0 if msgpack.version == tuple(int(p) for p in '$MSGPACK_VERSION'.split('.')) else 1)" 2>/dev/null; then
    "$PY" -m pip install --quiet "msgpack==$MSGPACK_VERSION"
fi

if ! "$PY" -c "import importlib.metadata as m, mcp, sys; sys.exit(0 if m.version('mcp') == '$MCP_VERSION' else 1)" 2>/dev/null; then
    "$PY" -m pip install --quiet "mcp==$MCP_VERSION"
fi

if ! "$PY" -c "import importlib.metadata as m, pytest, sys; sys.exit(0 if m.version('pytest') == '$PYTEST_VERSION' else 1)" 2>/dev/null; then
    "$PY" -m pip install --quiet "pytest==$PYTEST_VERSION"
fi

if [[ "$(cat "$VENV/protobase/.commit" 2>/dev/null || true)" != "$full" ]]; then
    # A stale tree is moved aside, never deleted, so a re-pin leaves the old one for inspection.
    if [[ -e "$VENV/protobase" ]]; then
        mv "$VENV/protobase" "$VENV/protobase.stale.$(date +%s)"
    fi
    mkdir -p "$VENV/protobase"
    git -C "$SRC" archive "$TAG" proto_db docs/kit examples/tutorial | tar -x -C "$VENV/protobase"
    echo "$full" > "$VENV/protobase/.commit"
fi

"$PY" -c "import msgpack._cmsgpack" 2>/dev/null || die "msgpack's C extension does not import (proto_db needs it)"
"$PY" -c "import sqlite3" || die "the venv's interpreter has no sqlite3"
PYTHONPATH="$VENV/protobase" "$PY" -c "import importlib.metadata as m, proto_db, msgpack, mcp, pytest; print('venv ok: msgpack', msgpack.version, 'mcp', m.version('mcp'), 'pytest', m.version('pytest'), 'proto_db from', proto_db.__file__)"
