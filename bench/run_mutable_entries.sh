#!/usr/bin/env bash
# Mutable-table entries and atom pushes per commit of the bench transaction (decisions V-1, V-2).
#
# Usage: bench/run_mutable_entries.sh [warm] [n]        (default 20 10)
# Environment: PROTOST (default: protost). Needs gdb with Python.
#
# Runs bench/mutable_entries/count_mutables.st under gdb (entries per phase) and count_births.st (pushes), both
# with seeded oids, and checks each run's WORK line against the expected work before any figure is reported.
# Prints 'PHASE <name> raw=<total> per_commit=<total/n>' for each phase and 'PUSHES raw=<total> per_commit=<x>'.
# The raw outputs stay in a new directory under bench/out/mutable_entries/.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(cd "$here/.." && pwd)"
probes="$here/mutable_entries"
protost="${PROTOST:-protost}"
protost="$(command -v "$protost")" || { echo "run_mutable_entries: no protost binary" >&2; exit 1; }
warm="${1:-20}"
n="${2:-10}"
command -v gdb >/dev/null || { echo "run_mutable_entries: gdb is required" >&2; exit 1; }

mkdir -p "$here/out/mutable_entries"
out="$(mktemp -d "$here/out/mutable_entries/run.XXXXXX")"
mkdir "$out/mutables" "$out/births"

# The expected work: one customer per commit, warm-up included; customer i ends with the credit limit i + 1.
all=$((warm + n))
work="WORK commits $n customers $all total $((all * (all + 3) / 2))"

check_work() { # <output file> <ok line>
    if ! grep -qxF "$work" "$1" || ! grep -qxF "$2" "$1"; then
        echo "run_mutable_entries: the workload did not do its work; expected '$work' and '$2' in $1" >&2
        tail -n 15 "$1" >&2
        exit 1
    fi
}

cd "$probes"
STPATH="$repo/src" LC_ALL=C gdb -batch -nx -x "$probes/gdb_count.py" \
    --args "$protost" count_mutables.st "$out/mutables" "$warm" "$n" >"$out/count_mutables.txt" 2>&1 \
    || { echo "run_mutable_entries: gdb failed; see $out/count_mutables.txt" >&2; exit 1; }
check_work "$out/count_mutables.txt" "count_mutables ok"

STPATH="$repo/src" "$protost" count_births.st "$out/births" "$warm" "$n" >"$out/count_births.txt" 2>&1 \
    || { echo "run_mutable_entries: count_births.st failed; see $out/count_births.txt" >&2; exit 1; }
check_work "$out/count_births.txt" "count_births ok"

echo "$work"
total=0
for phase in 1begin 2create 3update 4commit 5between; do
    raw="$(awk -v p="$phase" '$1 == "PHASE" && $2 == p { print $3 }' "$out/count_mutables.txt")"
    [[ -n "$raw" ]] || { echo "run_mutable_entries: no count for phase $phase in $out/count_mutables.txt" >&2; exit 1; }
    total=$((total + raw))
    echo "PHASE $phase raw=$raw per_commit=$(LC_ALL=C awk -v r="$raw" -v n="$n" 'BEGIN { printf "%.1f", r / n }')"
done
# A phase may count 0; all of them at 0 means the breakpoint never counted.
(( total > 0 )) || { echo "run_mutable_entries: no entry counted in any phase; see $out/count_mutables.txt" >&2; exit 1; }
pushes="$(awk '$1 == "PUSHES" { print $2 }' "$out/count_births.txt")"
[[ -n "$pushes" && "$pushes" != 0 ]] || { echo "run_mutable_entries: no pushes in $out/count_births.txt" >&2; exit 1; }
echo "PUSHES raw=$pushes per_commit=$(LC_ALL=C awk -v r="$pushes" -v n="$n" 'BEGIN { printf "%.1f", r / n }')"
echo "OUTPUT $out"
