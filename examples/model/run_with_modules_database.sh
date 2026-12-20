#!/usr/bin/env bash
# Runs the programs of model chapter M8 (docs/tutorial/model/08-modules-and-extension.md) against their database.
#
# The M8 programs read the database examples/model/build_modules.py writes with proto_db 2.0.0rc6, from the
# directory named by PROTOBASEST_MODEL_MODULES, and skip when it is not set (so a plain run of the test runner
# skips them). This script builds that database in a fresh directory with the pinned rc6 venv
# (tests/interop/setup_venv_rc6.sh; PROTOBASE_REPO is the venv's export of proto_db at the tag), sets the
# variable, and runs with tests/run_tests.sh every examples/model/08_*.st program that carries no pending guard
# (a '"PENDING: ...' comment on line 2): today the simple and edge examples and the exercises; example 2 waits
# for phase 3 and joins when its guard goes. It passes when each of them passes, none skips and at least one
# ran. Each program's result is shown as a NOTE line.
# Needs the rc6 venv (tests/interop/env_rc6.sh): exit 77 without it.
# Run it: PROTOST=<the protost binary> examples/model/run_with_modules_database.sh
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../../tests/interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

PROTOBASE_REPO="$REPO/tests/interop/.venv-rc6/protobase" "$PY_RC6" "$HERE/build_modules.py" "$WORK/space" \
    > "$WORK/build.log" 2>&1 || { cat "$WORK/build.log"; fail "build_modules.py could not write the database"; }

programs=()
for f in "$HERE"/08_*.st; do
    [[ "$(sed -n 2p "$f")" == '"PENDING:'* ]] || programs+=("$f")
done
[[ ${#programs[@]} -gt 0 ]] || fail "no M8 program runs: every one carries a pending guard"

out="$(PROTOBASEST_MODEL_MODULES="$WORK/space" "$REPO/tests/run_tests.sh" "${programs[@]}" 2>&1)"
rc=$?
printf '%s\n' "$out" | grep -E '^(PASS|FAIL|SKIP): ' | sed 's/^/NOTE: /'
summary="$(printf '%s\n' "$out" | tail -n 1)"
[[ $rc -eq 0 && "$summary" == "passed ${#programs[@]}, failed 0, skipped 0" ]] \
    || { printf '%s\n' "$out"; fail "the M8 programs did not all pass: $summary"; }
echo "the ${#programs[@]} M8 programs that are not pending pass against build_modules.py's database"
