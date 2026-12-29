#!/usr/bin/env bash
# The semantic write path, measured with perf stat (plan phase 5, Task 23 Step 4). Indicative figures only.
#
# Usage: bench/run_semantic_write.sh <new output directory> [n]   (default n = 200)
#
# bench/semantic_write.st writes a new space: the database 'acme' with acme_sales installed and one company, then n
# transactions of two writes each through a semantic session (create:with: of a customer, update:with: of its credit
# limit). It runs with 0 transactions, 1 and n, each under `perf stat -r 3 -e cycles,instructions,task-clock`,
# serially, one process at a time; each repetition writes its own space under <output directory>/spaces.
# The work is checked, never assumed (a run that did not do it fails the script, exit 1):
#   - each of perf's three runs prints 'semantic_write ok <n>' and the WORK line of the expected work:
#     created = updated = commits = customers read back = n, total = n(n + 3)/2 (the credit limits i + 1 summed);
#   - proto_db v2.0.0rc6 reads each space a run wrote (bench/py_semantic_write_check.py, the rc6 venv of
#     tests/interop/env_rc6.sh): version n + 2, n customers and the same total, through rc6's own session;
#   - the space of the last run with n transactions passes rc6's verifier with identical dumps
#     (tests/interop/_rc6_verify_dumps.sh).
# It prints the load average before each measurement and, in cycles, instructions and nanoseconds of task-clock
# (the means of perf's three repetitions): the first transaction, (value at 1 - value at 0), and one further
# transaction, (value at n - value at 1) / (n - 1). No comparison with proto_db is made or implied.
#
# The output directory must not exist (or be empty): the spaces and perf's outputs stay there, nothing is removed.
# Run it on an idle machine. Needs the rc6 venv (exit 77 without it) and perf.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
[[ $# -eq 1 || $# -eq 2 ]] || { echo "usage: $0 <new output directory> [n]" >&2; exit 2; }
out="$1"; n="${2:-200}"
[[ "$n" =~ ^[0-9]+$ && "$n" -ge 2 ]] || { echo "FAIL: n is an integer of at least 2, not $n" >&2; exit 2; }
PROTOST="${PROTOST:-protost}"
# shellcheck source=../tests/interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
command -v perf > /dev/null || { echo "FAIL: perf not found" >&2; exit 1; }
if [[ -e "$out" && -n "$(ls -A "$out" 2>/dev/null)" ]]; then
    echo "FAIL: $out is not empty" >&2; exit 1
fi
mkdir -p "$out/spaces" "$out/perf" "$out/verify" || { echo "FAIL: cannot create $out" >&2; exit 1; }
out="$(cd "$out" && pwd)"

# One perf stat run of $1 transactions: prints "cycles instructions task-clock-ms" (perf's means), after checking
# that each of its three runs did the work and that rc6 reads it back.
measure() {
    local count="$1" want stdout oks space total rc6 last=""
    total=$(( count * (count + 3) / 2 ))
    want="WORK n=$count created=$count updated=$count commits=$count customers=$count total=$total"
    echo "load: $(cut -d' ' -f1-3 /proc/loadavg) (before n=$count)" >&2
    stdout="$(cd "$HERE" && LC_ALL=C STPATH="$REPO/src" perf stat -r 3 -x\; -o "$out/perf/$count.perf" \
        -e cycles,instructions,task-clock "$PROTOST" semantic_write.st "$out/spaces" "$count" \
        2> "$out/perf/$count.err")" \
        || { cat "$out/perf/$count.err" >&2; echo "FAIL: n=$count: protost failed" >&2; exit 1; }
    printf '%s\n' "$stdout" > "$out/perf/$count.out"
    oks="$(printf '%s\n' "$stdout" | grep -Fcx "semantic_write ok $count")"
    [[ "$oks" -eq 3 ]] || { printf '%s\n' "$stdout" >&2; echo "FAIL: n=$count: $oks of 3 runs ended ok" >&2; exit 1; }
    oks="$(printf '%s\n' "$stdout" | grep -Fcx "$want")"
    [[ "$oks" -eq 3 ]] \
        || { printf '%s\n' "$stdout" >&2; echo "FAIL: n=$count: $oks of 3 runs printed '$want'" >&2; exit 1; }
    oks=0
    while IFS= read -r space; do
        rc6="$(cd "$REPO" && PYTHONPATH="$PYTHONPATH_RC6" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" \
            bench/py_semantic_write_check.py "$space" 2>&1)" \
            || { echo "$rc6" >&2; echo "FAIL: n=$count: rc6 cannot read $space" >&2; exit 1; }
        [[ "$rc6" == "RC6 version=$(( count + 2 )) customers=$count total=$total" ]] \
            || { echo "FAIL: n=$count: rc6 reads '$rc6' in $space" >&2; exit 1; }
        oks=$((oks + 1)); last="$space"
    done < <(printf '%s\n' "$stdout" | sed -n 's/^SPACE //p')
    [[ "$oks" -eq 3 ]] || { echo "FAIL: n=$count: $oks of 3 runs named a space rc6 read" >&2; exit 1; }
    echo "verified: $want; rc6 reads version $(( count + 2 )), $count customers, total $total in each of the 3 spaces" >&2
    if [[ "$count" -eq "$n" ]]; then
        "$REPO/tests/interop/_rc6_verify_dumps.sh" "$last" "$out/verify" "semantic_write n=$count" >&2 \
            || { echo "FAIL: n=$count: the space fails rc6's verifier or its dumps differ" >&2; exit 1; }
        echo "verified: rc6's verifier accepts $last, dumps identical" >&2
    fi
    awk -F';' '$3 ~ /^cycles/ {c=$1} $3 ~ /^instructions/ {i=$1} $3 ~ /^task-clock/ {t=$1}
             END {if (c=="" || i=="" || t=="") exit 1; printf "%s %s %s\n", c, i, t}' "$out/perf/$count.perf" \
        || { cat "$out/perf/$count.perf" >&2; echo "FAIL: perf gave no cycles, instructions or task-clock" >&2; exit 1; }
}

read -r c0 i0 t0 < <(measure 0) || exit 1
[[ -n "${c0:-}" ]] || exit 1
echo "n=0: cycles $c0 instructions $i0 task-clock $t0 ms"
read -r c1 i1 t1 < <(measure 1) || exit 1
[[ -n "${c1:-}" ]] || exit 1
echo "n=1: cycles $c1 instructions $i1 task-clock $t1 ms"
read -r cn in tn < <(measure "$n") || exit 1
[[ -n "${cn:-}" ]] || exit 1
echo "n=$n: cycles $cn instructions $in task-clock $tn ms"
awk -v n="$n" -v c0="$c0" -v c1="$c1" -v cn="$cn" -v i0="$i0" -v i1="$i1" -v in_="$in" \
    -v t0="$t0" -v t1="$t1" -v tn="$tn" 'BEGIN {
    printf "first transaction: %.0f cycles, %.0f instructions, %.0f ns\n", c1-c0, i1-i0, (t1-t0)*1e6
    printf "per further transaction (two writes, one commit): %.0f cycles, %.0f instructions, %.0f ns\n",
        (cn-c1)/(n-1), (in_-i1)/(n-1), (tn-t1)*1e6/(n-1)}'
echo "semantic_write verified"
