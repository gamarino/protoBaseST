#!/usr/bin/env bash
# Runs the programs of model chapters M0 to M6 (docs/tutorial/model/00-*.md to 06-*.md) against their databases.
#
# The programs read the database examples/model/build_erp.py writes with proto_db 2.0.0rc6, from the directory
# named by PROTOBASEST_MODEL_ERP; chapter M4's edge example also reads the database
# examples/model/build_python_rule.py writes, from PROTOBASEST_MODEL_PYTHON_RULE (decision P3-7).
# tests/run_tests.sh does not run these programs itself (they are on its exclusion list, as the M8 programs and
# the ERP demo's step scripts are): this script is their test.
#   1. It builds both databases in a fresh directory with the pinned rc6 venv (tests/interop/setup_venv_rc6.sh;
#      PROTOBASE_REPO is the venv's export of proto_db at the tag).
#   2. It runs every examples/model/0[0-6]_*.st program that carries no pending guard (a '"PENDING: ...' comment
#      on line 2), each with both variables set. Each must end with its EXPECT line; each result is a NOTE line.
#      Each of them must be on the runner's exclusion list, and a program that carries a guard must not be.
# The programs commit nothing, so they share one build of each database.
# Needs the rc6 venv (tests/interop/env_rc6.sh): exit 77 without it.
# The work directory comes from mktemp -d and is left in place (the phase-3 run deletes nothing, decision P3-45);
# its path is the first NOTE line.
# Run it: PROTOST=<the protost binary> examples/model/run_with_erp_database.sh [NN...]
# Optional arguments name chapters by number (00 to 06): only their programs run (a run of one chapter). Any other
# argument is refused with the usage line (finding L247). tests/run_tests.sh runs this script as two entries,
# run_with_erp_database_00_03.sh and run_with_erp_database_04_06.sh, so that each stays well inside its time
# limit (finding L248); it is on the runner's exclusion list itself.
set -u
for chapter in "$@"; do
    [[ "$chapter" =~ ^0[0-6]$ ]] || {
        echo "usage: examples/model/run_with_erp_database.sh [NN...]   (NN a chapter number, 00 to 06; not '$chapter')"
        exit 2
    }
done
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../../tests/interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
export STPATH="$REPO/src${STPATH:+:$STPATH}"
WORK="$(mktemp -d)"
fail() { echo "FAIL: $*"; exit 1; }
export PROTOBASE_REPO="$REPO/tests/interop/.venv-rc6/protobase"
echo "NOTE: work directory $WORK"

# 1. The databases.
for builder in build_erp build_python_rule; do
    PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" "$HERE/$builder.py" "$WORK/$builder" > "$WORK/$builder.log" 2>&1 \
        || { cat "$WORK/$builder.log"; fail "$builder.py could not write its database"; }
done

# 2. The programs.
excluded="$(sed -n 's/^TOOLING="\(.*\)"$/\1/p' "$REPO/tests/run_tests.sh")"
ran=0
for f in "$HERE"/0[0-6]_*.st; do
    if [[ $# -gt 0 ]]; then
        chapter="$(basename "$f" | cut -c1-2)"
        [[ " $* " == *" $chapter "* ]] || continue
    fi
    rel="examples/model/$(basename "$f")"
    if [[ "$(sed -n 2p "$f")" == '"PENDING:'* ]]; then
        [[ " $excluded " == *" $rel "* ]] && fail "$rel carries a pending guard but is on tests/run_tests.sh's exclusion list"
        continue
    fi
    [[ " $excluded " == *" $rel "* ]] \
        || fail "$rel runs here but is not on tests/run_tests.sh's exclusion list (a plain run would fail without the database)"
    expected="$(head -n 1 "$f" | sed 's/^"EXPECT: \(.*\)"$/\1/')"
    out="$(cd "$HERE" && PROTOBASEST_MODEL_ERP="$WORK/build_erp" PROTOBASEST_MODEL_PYTHON_RULE="$WORK/build_python_rule" \
        timeout 600 "$PROTOST" --print-last "$(basename "$f")" </dev/null 2>"$WORK/err")"
    rc=$?
    last="$(printf '%s\n' "$out" | grep -v '^[[:space:]]*$' | tail -n 1)"
    [[ $rc -eq 0 && "$last" == "$expected" ]] \
        || { printf '%s\n' "$out"; cat "$WORK/err"; fail "$rel: expected [$expected], got exit=$rc last=[$last]"; }
    echo "NOTE: PASS: $rel ($last)"
    ran=$((ran + 1))
done
[[ $ran -gt 0 ]] || fail "no M0-M6 program runs: every one carries a pending guard"
echo "the $ran M0-M6 programs that are not pending pass against build_erp.py's and build_python_rule.py's databases"
