#!/usr/bin/env bash
# The proto_db side of bench/run_tx.sh runs against the interop reference (proto_db v2.0.0rc6, tests/interop/env.sh)
# and does the work it reports: bench/py_tx_workload.py verifies every profile's count and checksum after the space
# is reopened, and its last line is 'tx_workload ok'. Found in phase 4, Task 24: the blind profile still passed
# rc4's replace=True to set_root_object, which rc6 removed (section 10; rc6 test
# test_set_root_object_rejects_replace_keyword), so run_tx.sh failed before it measured anything and no test noticed.
# A bench is not timed here: the script runs once at TX_SCALE=1 and only its outcome is checked.
# PY_TX_WORKLOAD names another copy of the script (to show this check failing on the old one). The spaces go to a new
# directory under $BENCH_PY_TX_OUT (default tests/interop/out/bench_py_tx_workload, ignored by git), never removed.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env.sh
source "$HERE/env.sh" || exit $?
SCRIPT="${PY_TX_WORKLOAD:-$REPO/bench/py_tx_workload.py}"
OUT="${BENCH_PY_TX_OUT:-$HERE/out/bench_py_tx_workload}/run-$$-$(date +%s%N)"
mkdir -p "$OUT" || exit 1
log="$OUT.log"
TX_DIR="$OUT" TX_SCALE=1 "$PY" "$SCRIPT" > "$log" 2>&1
rc=$?
if [ "$rc" -ne 0 ] || [ "$(tail -n 1 "$log")" != "tx_workload ok" ]; then
  echo "FAIL: bench/py_tx_workload.py on proto_db rc6 exited $rc without 'tx_workload ok' (log $log):"
  tail -n 5 "$log" | sed 's/^/    /'
  exit 1
fi
profiles=$(grep -c '^op' "$log")
if [ "$profiles" -ne 12 ]; then
  echo "FAIL: bench/py_tx_workload.py reported $profiles profiles, expected 12 (log $log)"
  exit 1
fi
echo "NOTE: bench/py_tx_workload.py ran its 12 profiles on proto_db rc6 and verified each"
exit 0
