#!/usr/bin/env bash
# The per-site mutable-entry ceilings (decisions V-1, V-2). For each row of mutable_entries_sites.tsv, runs the
# section of bench/mutable_entries/sites.st under gdb and fails when its entries / 100 calls exceed the row's figure.
#
# Usage: mutable_entries_sites.sh [site...]      (default: every row of the installed protoST version)
#
# A row is { protost --version, site, at most, task }, as in mutable_entries_ceilings.tsv: only the rows of the
# installed version are read (V-32).
# The calibration section (calibrate-brace) runs first whatever the filter, and must count at least one entry per
# call: without that, a breakpoint that never resolved would pass every row with zero.
# Skips (exit 77) without gdb, when gdb cannot run a child, or when this protoST version has no ceilings.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
probes="$repo/bench/mutable_entries"
sites="${PB_SITES:-$here/mutable_entries_sites.tsv}"
ceilings="$here/mutable_entries_ceilings.tsv"
protost="${PROTOST:-protost}"
protost="$(command -v "$protost")" || { echo "FAIL: no protost binary"; exit 1; }

command -v gdb >/dev/null || { echo "SKIP: gdb is not installed"; exit 77; }
LC_ALL=C gdb -batch -nx -return-child-result -ex 'python import gdb' -ex run --args /bin/true >/dev/null 2>&1 \
    || { echo "SKIP: gdb cannot run a child process here (ptrace refused, or no Python support)"; exit 77; }
version="$("$protost" --version)" || { echo "FAIL: $protost --version failed"; exit 1; }
awk -F'\t' -v v="$version" '$1 == v { found = 1 } END { exit !found }' "$ceilings" \
    || { echo "SKIP: no ceilings for '$version' in $(basename "$ceilings")"; exit 77; }

mkdir -p "$repo/bench/out/mutable_entries"
out="$(mktemp -d "$repo/bench/out/mutable_entries/sites.XXXXXX")"

# measure <site>: sets 'raw' to the entries of the section's 100 calls; fails unless the section reported itself.
measure() {
    local log="$out/$1.txt"
    (cd "$probes" && STPATH="$repo/src" LC_ALL=C gdb -batch -nx -x "$probes/gdb_count.py" \
        --args "$protost" sites.st "$1") >"$log" 2>&1
    grep -qxF "sites ok $1" "$log" || { tail -n 8 "$log"; echo "FAIL: site $1: the section did not run"; return 1; }
    raw="$(awk -v p="site-$1" '$1 == "PHASE" && $2 == p { print $3 }' "$log")"
    [[ -n "$raw" ]] || { echo "FAIL: site $1: the section never marked 'PBMARK_site-$1'"; return 1; }
}

measure calibrate-brace || exit 1
(( raw >= 100 )) || { echo "FAIL: gdb counted $raw entries for 100 braces: the breakpoint does not count"; exit 1; }

fail=0
seen=" "
[[ -f "$sites" && -r "$sites" ]] || { echo "FAIL: cannot read the site rows: $sites"; exit 1; }
# The last row counts even without its newline.
rows=0
while IFS=$'\t' read -r of site most task || [[ -n "$of" ]]; do
    [[ "$of" == "$version" ]] || continue
    rows=$((rows + 1))
    seen+="$site "
    if [[ $# -gt 0 && " $* " != *" $site "* ]]; then continue; fi
    if ! measure "$site"; then fail=1; continue; fi
    per="$(LC_ALL=C awk -v r="$raw" 'BEGIN { printf "%.2f", r / 100 }')"
    echo "NOTE: site $site: $per entries per call (at most $most, $task)"
    if LC_ALL=C awk -v r="$raw" -v m="$most" 'BEGIN { exit !(r > m * 100) }'; then
        echo "FAIL: site $site: $per entries per call exceed $most"; fail=1
    fi
done <"$sites"
(( rows > 0 )) || { echo "FAIL: no site row for '$version' in $(basename "$sites")"; exit 1; }
for name in "$@"; do
    [[ "$seen" == *" $name "* ]] || { echo "FAIL: no row for site $name"; fail=1; }
done
exit $fail
