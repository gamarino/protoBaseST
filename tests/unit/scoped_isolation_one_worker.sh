#!/usr/bin/env bash
# scoped_isolation.st with a pool of one worker (PROTOST_WORKERS=1): a message waited for inside a
# scope's block then runs on top of the waiting turn, on the very thread that holds the binding
# (protoST LANGUAGE.md 10.4), and must still run without it (LANGUAGE.md 8.8; decision P4-100). The
# test exits 1 when a check fails; protost replaces this script's shell (exec), so the runner's
# timeout ends protost itself and reports a hang as the failure it is.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROTOST="${PROTOST:-protost}"
export STPATH="$HERE/../../src${STPATH:+:$STPATH}"
cd "$HERE" || exit 1
PROTOST_WORKERS=1 exec "$PROTOST" --print-last scoped_isolation.st </dev/null
