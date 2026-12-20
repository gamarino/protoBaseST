#!/usr/bin/env bash
# The cost of a transaction start, measured with perf stat (phase 2 Task 16, Step 3b).
#
# Usage: bench/run_tx_start.sh <label> <src directory> <spaces directory> <number of starts> [read]
#   <src directory>     the protoBaseST sources to measure (this repository's src, or a worktree's at d33b298^)
#   <spaces directory>  holds plain/ and modules/, written once by bench/build_tx_start_spaces.py
#                       (with the rc6 venv: source tests/interop/env_rc6.sh;
#                       PROTOBASE_REPO=tests/interop/.venv-rc6/protobase "$PY_RC6" bench/build_tx_start_spaces.py <dir>)
# For each space (plain: the database lists no modules; modules: it lists four) it runs bench/tx_start.st with 0
# starts and with the given number, each under `perf stat -r 3 -e cycles,instructions,task-clock`, serially. Each
# of perf's three runs must print 'tx_start ok <n>' with the n asked for, else the script fails: a run that did not do the work is
# never reported. Each run must also print what the starts bound ('bound [...]', the space's binding of erp, and
# 'kept [...]', the last transaction's list in code-point order): at n > 0, for sources with the space binding
# (src/protobase/binding.st), [] for plain and the four modules of chapter M8 for modules; '[none]' otherwise. So
# the figures of every version are known to come from starts that read the list and bound it. It prints one line per run, then per space the cost of one start: (value at n - value at 0) / n,
# in cycles, instructions and nanoseconds of task-clock (the means of perf's three repetitions). With 'read', each
# transaction also reads one absent root (tx_start.st says why), and the figures are per start and read.
# Run it on an idle machine, one measurement at a time (the load average is printed before each run).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ $# -eq 4 || ( $# -eq 5 && "$5" == read ) ]] \
    || { echo "usage: $0 <label> <src directory> <spaces directory> <number of starts> [read]" >&2; exit 2; }
label="$1"; src="$(cd "$2" && pwd)"; spaces="$(cd "$3" && pwd)"; n="$4"; mode="${5:-}"
PROTOST="${PROTOST:-protost}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# One perf stat run: prints "cycles instructions task-clock-ms" (means), after checking the work done.
measure() {
    local space="$1" count="$2" out oks
    echo "load: $(cut -d' ' -f1-3 /proc/loadavg)" >&2
    out="$(LC_ALL=C STPATH="$src" perf stat -r 3 -x\; -o "$work/perf" -e cycles,instructions,task-clock \
        "$PROTOST" "$HERE/tx_start.st" "$spaces/$space" "$count" $mode 2>"$work/err")" \
        || { cat "$work/err" >&2; echo "FAIL: $label $space n=$count: protost failed" >&2; exit 1; }
    # perf runs the program three times: each run must report the starts asked for.
    oks="$(printf '%s\n' "$out" | grep -cx "tx_start ok $count")"
    [[ "$oks" -eq 3 ]] \
        || { printf '%s\n' "$out" >&2; echo "FAIL: $label $space n=$count: expected 3 lines 'tx_start ok $count', got $oks" >&2; exit 1; }
    local bound="[none]" kept="[none]"
    if [[ "$count" -gt 0 && -f "$src/protobase/binding.st" ]]; then
        case "$space" in
            plain) bound="[]"; kept="[]" ;;
            modules) bound="[base,erp_model,erp_labels,erp_crm]"; kept="[base,erp_crm,erp_labels,erp_model]" ;;
        esac
    fi
    oks="$(printf '%s\n' "$out" | grep -Fcx "bound $bound")"
    [[ "$oks" -eq 3 ]] \
        || { printf '%s\n' "$out" >&2; echo "FAIL: $label $space n=$count: expected 3 lines 'bound $bound', got $oks" >&2; exit 1; }
    oks="$(printf '%s\n' "$out" | grep -Fcx "kept $kept")"
    [[ "$oks" -eq 3 ]] \
        || { printf '%s\n' "$out" >&2; echo "FAIL: $label $space n=$count: expected 3 lines 'kept $kept', got $oks" >&2; exit 1; }
    # perf -x; lines (C locale): value;unit;event;...; the three repetitions are averaged by perf itself.
    awk -F';' '$3 ~ /^cycles/ {c=$1} $3 ~ /^instructions/ {i=$1} $3 ~ /^task-clock/ {t=$1}
             END {if (c=="" || i=="" || t=="") exit 1; printf "%s %s %s\n", c, i, t}' "$work/perf" \
        || { cat "$work/perf" >&2; echo "FAIL: perf gave no cycles, instructions or task-clock" >&2; exit 1; }
    printf '%s\n' "$out" | grep '^starts ' >&2
}

for space in plain modules; do
    read -r c0 i0 t0 < <(measure "$space" 0) || exit 1
    echo "$label $space n=0: cycles $c0 instructions $i0 task-clock ${t0} ms"
    read -r cn in tn < <(measure "$space" "$n") || exit 1
    echo "$label $space n=$n: cycles $cn instructions $in task-clock ${tn} ms"
    awk -v l="$label" -v s="$space" -v n="$n" -v c0="$c0" -v cn="$cn" -v i0="$i0" -v in_="$in" -v t0="$t0" -v tn="$tn" -v m="${mode:+ and read}" \
        'BEGIN {printf "%s %s per start%s: %.0f cycles, %.0f instructions, %.0f ns\n", l, s, m, (cn-c0)/n, (in_-i0)/n, (tn-t0)*1e6/n}'
done
