#!/usr/bin/env bash
# Runs bench/runtime_alloc_slowdown.st twice on one protost binary: with the dropped writes, then as its control
# (the same Arrays created unwritten), and prints each run's rounds and its last/first ratio. Each run must report
# ROUNDS rounds, each of the same allocations and checksum, and end with 'runtime_alloc_slowdown ok'; anything else
# is a failure (exit 1). Timings are reported, never asserted. This is the reproduction of the runtime part of final
# review F1 (docs/deviations.md, Semantic writes), to be reported to the protoCore and protoST maintainers.
#
# Usage: bench/run_runtime_alloc_slowdown.sh [/path/to/protost]   (default $PROTOST, else protost on PATH)
#        ROUNDS (default 6) and PER (default 500000) set the work.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="${1:-${PROTOST:-protost}}"
ROUNDS="${ROUNDS:-6}"
PER="${PER:-500000}"
fail() { echo "FAIL: $*"; exit 1; }
for mode in write control; do
    out="$(cd "$HERE" && "$BIN" runtime_alloc_slowdown.st "$ROUNDS" "$PER" $([[ $mode == control ]] && echo control))" \
        || fail "$mode: the run failed: $(echo "$out" | tail -n 3)"
    [[ "$(echo "$out" | tail -n 1)" == "runtime_alloc_slowdown ok" ]] || fail "$mode: no closing line"
    rounds="$(echo "$out" | grep -c '^round	')"
    [[ "$rounds" == "$ROUNDS" ]] || fail "$mode: $rounds rounds reported, not $ROUNDS"
    [[ "$(echo "$out" | awk -F'\t' '/^round\t/ {print $4 " " $6}' | sort -u | wc -l)" == 1 ]] \
        || fail "$mode: the rounds did not all do the same work"
    echo "== $mode ($ROUNDS rounds of $PER first-phase Arrays; ms per 200 000 Array new: 4)"
    echo "$out" | awk -F'\t' '/^round\t/ {printf "  round %s  dropped writes %s  %s ms\n", $2, $3, $5}'
    echo "  $(echo "$out" | grep '^ratio' | tr '\t' ' ')"
done
