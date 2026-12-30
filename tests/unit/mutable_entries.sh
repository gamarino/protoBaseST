#!/usr/bin/env bash
# The mutable-entry ceilings of the bench transaction (decisions V-1, V-2), seeded, at 20 warm-up + 10 commits.
# Each phase's raw total must not exceed its ceiling in mutable_entries_ceilings.tsv, and the raw pushes of the 10
# commits must equal the pinned value. The workload's self-report is checked first (bench/run_mutable_entries.sh).
# Skips (exit 77) without gdb, when gdb cannot run a child, or when this protoST version has no ceilings.
# Counts only: nothing here reads a time.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
ceilings="${PB_CEILINGS:-$here/mutable_entries_ceilings.tsv}"
protost="${PROTOST:-protost}"

command -v gdb >/dev/null || { echo "SKIP: gdb is not installed"; exit 77; }
# Decided by gdb's exit status alone: its messages are localised.
LC_ALL=C gdb -batch -nx -return-child-result -ex 'python import gdb' -ex run --args /bin/true >/dev/null 2>&1 \
    || { echo "SKIP: gdb cannot run a child process here (ptrace refused, or no Python support)"; exit 77; }
version="$("$protost" --version)" || { echo "FAIL: $protost --version failed"; exit 1; }
rows="$(awk -F'\t' -v v="$version" '$1 == v' "$ceilings")"
[[ -n "$rows" ]] || { echo "SKIP: no ceilings for '$version' in $(basename "$ceilings")"; exit 77; }

result="$(PROTOST="$protost" bash "$repo/bench/run_mutable_entries.sh" 20 10 2>&1)" \
    || { printf '%s\n' "$result"; echo "FAIL: the probes did not run"; exit 1; }
echo "NOTE: $(grep '^WORK ' <<<"$result")"

fail=0
for phase in 1begin 2create 3update 4commit 5between; do
    ceiling="$(awk -F'\t' -v p="$phase" '$2 == p { print $3 }' <<<"$rows")"
    raw="$(sed -n "s/^PHASE $phase raw=\([0-9]*\) .*/\1/p" <<<"$result")"
    if [[ -z "$ceiling" || -z "$raw" ]]; then
        echo "FAIL: phase $phase: ceiling '$ceiling', measured '$raw'"; fail=1; continue
    fi
    echo "NOTE: phase $phase: $raw entries per 10 commits (ceiling $ceiling)"
    if (( raw > ceiling )); then
        echo "FAIL: phase $phase: $raw entries per 10 commits exceed the ceiling $ceiling"; fail=1
    fi
done
pinned="$(awk -F'\t' '$2 == "pushes" { print $3 }' <<<"$rows")"
pushes="$(sed -n 's/^PUSHES raw=\([0-9]*\) .*/\1/p' <<<"$result")"
echo "NOTE: pushes: $pushes per 10 commits (pinned $pinned)"
[[ -n "$pinned" && "$pushes" == "$pinned" ]] \
    || { echo "FAIL: pushes: $pushes per 10 commits differ from the pinned $pinned"; fail=1; }
exit $fail
