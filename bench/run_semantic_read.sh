#!/usr/bin/env bash
# The hot paths of the semantic read layer, measured with perf stat (plan phase 3, Task 22 Step 4).
#
# Usage: bench/run_semantic_read.sh <new output directory> [customers orders]   (default 500 customers, 2000 orders)
#
# bench/py_semantic_read_data.py (proto_db v2.0.0rc6, the rc6 venv of tests/interop/env_rc6.sh) writes a database of
# the demo's module acme_sales into <output directory>/data, with the work proto_db answers over its last version
# (expected.json). bench/semantic_read.st then runs each workload with 0 calls, 1 call and its number of calls n,
# each under `perf stat -r 3 -e cycles,instructions,task-clock`, serially, one process at a time:
#   a  10 000 entityAt: calls through the model view, each followed by three attribute reads
#   b  1 000 runs of QUESTIONS['widget_units_in_june'] (docs/kit/semantic/queries.py)
#   c  1 000 describe: calls (the five types of acme_sales in turn)
#   d  1 000 runs of two group_by queries over the orders, by state: a count, and the sum of total (finding L273)
# Each of perf's three runs must print the WORK line this script computes from expected.json (proto_db's answers,
# multiplied out over the calls: entities read and an exact Decimal total for a, rows and the exact Decimal sum of
# the rows' sums for b, descriptions with their attributes and constraints, counted and named, for c, per state the
# counts and the exact Decimal sums for d) and 'semantic_read ok <w> <n>';
# anything else fails the script (exit 1): a run that did not do the work is never reported. It prints the load
# average before each measurement and, per workload, in cycles, instructions and nanoseconds of task-clock (the
# means of perf's three repetitions): the first call, (value at 1 - value at 0), which holds the one-time work of the
# view's first use (the session verifies the catalog and builds the model of the version, once per snapshot), and
# the cost of one further call, (value at n - value at 1) / (n - 1). No comparison with proto_db is made or implied:
# proto_db answers the work, it is not timed.
#
# SEMANTIC_READ_SPECS overrides the workloads and their calls (default "a:10000 b:1000 c:1000 d:1000"), for a smoke
# run.
# The output directory must not exist (or be empty): the data and perf's outputs stay there, nothing is removed.
# Run it on an idle machine. Needs the rc6 venv (exit 77 without it) and perf.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
[[ $# -eq 1 || $# -eq 3 ]] || { echo "usage: $0 <new output directory> [customers orders]" >&2; exit 2; }
out="$1"; customers="${2:-500}"; orders="${3:-2000}"
# shellcheck source=../tests/interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
command -v perf > /dev/null || { echo "FAIL: perf not found" >&2; exit 1; }
if [[ -e "$out" && -n "$(ls -A "$out" 2>/dev/null)" ]]; then
    echo "FAIL: $out is not empty" >&2; exit 1
fi
mkdir -p "$out/data" "$out/perf" || { echo "FAIL: cannot create $out" >&2; exit 1; }
out="$(cd "$out" && pwd)"

(cd "$REPO" && PYTHONPATH="$PYTHONPATH_RC6" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" bench/py_semantic_read_data.py \
    "$out/data" "$customers" "$orders") || { echo "FAIL: py_semantic_read_data.py failed" >&2; exit 1; }

# The WORK line semantic_read.st must print for workload $1 with $2 calls, from proto_db's answers.
work_line() {
    python3 -I - "$out/data/expected.json" "$1" "$2" <<'PY'
import json, sys
from decimal import Decimal
expected, workload, n = json.load(open(sys.argv[1])), sys.argv[2], int(sys.argv[3])
if workload == "a":
    entity = expected["entity"]
    reads = [entity[i % len(entity)] for i in range(n)]
    total = sum((Decimal(r["limit_and_committed"]) for r in reads), Decimal(0))
    print(f"WORK a n={n} entities={n} names={sum(r['name_length'] for r in reads)} total={total}")
elif workload == "b":
    q = expected["query"]
    print(f"WORK b n={n} rows={q['rows'] * n} total={sum((Decimal(q['sum']) for _ in range(n)), Decimal(0))}")
elif workload == "c":
    import hashlib
    types = list(expected["describe"].values())
    picked = [types[i % len(types)] for i in range(n)]
    digest = hashlib.sha256("".join(",".join(t["names"]) + "\n" for t in picked).encode()).hexdigest()[:16]
    print(f"WORK c n={n} described={n} attributes={sum(t['attributes'] for t in picked)} "
          f"constraints={sum(t['constraints'] for t in picked)} names={digest}")
else:
    g = expected["grouped"]
    counts = " ".join(f"{k}:{g['counts'][k] * n}" for k in sorted(g["counts"])) if n else ""
    sums = " ".join(f"{k}:{sum((Decimal(g['sums'][k]) for _ in range(n)), Decimal(0))}" for k in sorted(g["sums"])) \
        if n else ""
    print(f"WORK d n={n} counts={counts or '-'} sums={sums or '-'}")
PY
}

# One perf stat run of workload $1 with $2 calls: prints "cycles instructions task-clock-ms" (perf's means), after
# checking that each of its three runs did the work.
measure() {
    local workload="$1" count="$2" tag="$1-$2" want stdout oks
    echo "load: $(cut -d' ' -f1-3 /proc/loadavg) (before $workload n=$count)" >&2
    want="$(work_line "$workload" "$count")" || { echo "FAIL: cannot compute the expected work" >&2; exit 1; }
    stdout="$(cd "$HERE" && LC_ALL=C STPATH="$REPO/src" perf stat -r 3 -x\; -o "$out/perf/$tag.perf" \
        -e cycles,instructions,task-clock "$PROTOST" semantic_read.st "$out/data" "$workload" "$count" \
        2> "$out/perf/$tag.err")" \
        || { cat "$out/perf/$tag.err" >&2; echo "FAIL: $workload n=$count: protost failed" >&2; exit 1; }
    printf '%s\n' "$stdout" > "$out/perf/$tag.out"
    oks="$(printf '%s\n' "$stdout" | grep -Fcx "semantic_read ok $workload $count")"
    [[ "$oks" -eq 3 ]] || { printf '%s\n' "$stdout" >&2; echo "FAIL: $workload n=$count: $oks of 3 runs ended ok" >&2; exit 1; }
    oks="$(printf '%s\n' "$stdout" | grep -Fcx "$want")"
    [[ "$oks" -eq 3 ]] \
        || { printf '%s\n' "$stdout" >&2; echo "FAIL: $workload n=$count: $oks of 3 runs printed '$want'" >&2; exit 1; }
    echo "verified: $want" >&2
    awk -F';' '$3 ~ /^cycles/ {c=$1} $3 ~ /^instructions/ {i=$1} $3 ~ /^task-clock/ {t=$1}
             END {if (c=="" || i=="" || t=="") exit 1; printf "%s %s %s\n", c, i, t}' "$out/perf/$tag.perf" \
        || { cat "$out/perf/$tag.perf" >&2; echo "FAIL: perf gave no cycles, instructions or task-clock" >&2; exit 1; }
}

for spec in ${SEMANTIC_READ_SPECS:-a:10000 b:1000 c:1000 d:1000}; do
    workload="${spec%%:*}"; n="${spec#*:}"
    read -r c0 i0 t0 < <(measure "$workload" 0) || exit 1
    [[ -n "${c0:-}" ]] || exit 1
    echo "$workload n=0: cycles $c0 instructions $i0 task-clock $t0 ms"
    read -r c1 i1 t1 < <(measure "$workload" 1) || exit 1
    [[ -n "${c1:-}" ]] || exit 1
    echo "$workload n=1: cycles $c1 instructions $i1 task-clock $t1 ms"
    read -r cn in tn < <(measure "$workload" "$n") || exit 1
    [[ -n "${cn:-}" ]] || exit 1
    echo "$workload n=$n: cycles $cn instructions $in task-clock $tn ms"
    awk -v w="$workload" -v n="$n" -v c0="$c0" -v c1="$c1" -v cn="$cn" -v i0="$i0" -v i1="$i1" -v in_="$in" \
        -v t0="$t0" -v t1="$t1" -v tn="$tn" 'BEGIN {
        printf "%s first call: %.0f cycles, %.0f instructions, %.0f ns\n", w, c1-c0, i1-i0, (t1-t0)*1e6
        printf "%s per further call: %.0f cycles, %.0f instructions, %.0f ns\n", w, (cn-c1)/(n-1), (in_-i1)/(n-1),
            (tn-t1)*1e6/(n-1)}'
done
echo "semantic_read verified"
