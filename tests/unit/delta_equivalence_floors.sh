#!/usr/bin/env bash
# The delta equivalence must reach at least 10 000 delta checks over its files (phase 4, Task 16, controller
# ruling 1; decision P4-88). No single file can do that under the time limit, so the checks are split over
# the files pinned below, and each file asserts its own floor on the delta checks it made (a check
# `(r at: #deltas) >= N`). This test pins that set and holds the floors to the total:
#   - every pinned file exists under tests/unit, is a test the runner collects (a .st whose name does not
#     start with "_", not in run_tests.sh's TOOLING list), expects a pass ("EXPECT: ok N") and cannot skip
#     (no "SKIP" in it);
#   - each file asserts exactly one delta floor, and it is the floor pinned here (a lowered floor fails);
#   - every delta_equivalence*.st under tests/unit is pinned (a new or renamed slice must be listed);
#   - the pinned floors sum to at least 10 000.
# With these, the suite passing means at least 10 000 delta checks ran, each verified against the full
# validation (the files assert verified = deltas and no mismatch). An optional argument names another
# repository root (the red runs of this test use a scratch copy).
set -u
ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
TOTAL=10000
# file (repo-relative)                         floor
PINNED="
tests/unit/delta_equivalence.st                 1800
tests/unit/delta_equivalence_slice_1.st         2000
tests/unit/delta_equivalence_slice_2.st         2000
tests/unit/delta_equivalence_slice_3.st         2000
tests/unit/delta_equivalence_slice_4.st         2000
tests/unit/delta_equivalence_slice_5.st         700
"
fail=0
err() { echo "delta floors: $*"; fail=1; }
tooling="$(grep -m1 '^TOOLING=' "$ROOT/tests/run_tests.sh" 2>/dev/null)"
sum=0; n=0
pinned_names=" "
while read -r file floor; do
    [[ -z "$file" ]] && continue
    pinned_names+="$file "
    path="$ROOT/$file"
    base="$(basename "$file")"
    if [[ ! -f "$path" ]]; then err "$file is missing"; continue; fi
    [[ "$base" == _* ]] && err "$file starts with _ (the runner does not collect it)"
    [[ " $tooling " == *" $file "* ]] && err "$file is in run_tests.sh's TOOLING list (the runner does not run it)"
    head -1 "$path" | grep -Eq '^"EXPECT: ok [0-9]+"$' || err "$file does not expect a pass on its first line"
    grep -q 'SKIP' "$path" && err "$file can skip (it mentions SKIP)"
    # A floor counts only in code: the "..." comments (Smalltalk's) are stripped first, so a floor quoted in a
    # comment neither adds a floor nor hides a missing one.
    floors="$(python3 -I -c 'import re,sys; print(re.sub(r"\"[^\"]*\"", "", open(sys.argv[1]).read()))' "$path" \
        | grep -oE '\(r at: #deltas\) >= [0-9]+' | grep -oE '[0-9]+$')"
    count="$(printf '%s\n' "$floors" | grep -c .)"
    if [[ "$count" -ne 1 ]]; then err "$file asserts $count delta floors, not 1"; continue; fi
    [[ "$floors" -eq "$floor" ]] || err "$file asserts a floor of $floors delta checks, pinned $floor"
    sum=$((sum + floor)); n=$((n + 1))
done <<< "$PINNED"
for path in "$ROOT"/tests/unit/delta_equivalence*.st; do
    [[ -e "$path" ]] || continue
    file="tests/unit/$(basename "$path")"
    [[ "$pinned_names" == *" $file "* ]] || err "$file is not pinned in delta_equivalence_floors.sh"
done
[[ "$sum" -ge "$TOTAL" ]] || err "the pinned floors sum to $sum delta checks, under $TOTAL"
if [[ "$fail" -ne 0 ]]; then exit 1; fi
echo "NOTE: delta floors: $n files, floors sum to $sum >= $TOTAL delta checks"
