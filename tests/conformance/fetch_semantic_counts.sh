#!/usr/bin/env bash
# Pins the counts of the rc6 semantic records (plan phase 3, Task 2; pre-flight F2): runs
# tests/interop/rc6_semantic_corpus.sh (the rc6 corpus and what proto_db v2.0.0rc6's semantic session answers over
# it, recorded in the same run) into a new directory under tests/conformance/out/semantic-counts (ignored by git), and
# copies its semantic_counts.json to tests/conformance/vectors-semantic-answers/counts.json: the calls per space and
# kind, the totals per kind, the refusals, the pending_writes count (input to gate Q5) and the Q4 hold-out count
# (input to gate Q4), and the step-6 output's type and query counts. No answer is vendored: two runs give different
# cells and refs (uuid4 cells, a new origin per database), so every semantic harness records and replays in one run;
# only these counts are the same from run to run, and a count that varies is a recorder bug, never a field to drop.
#
# When counts.json exists, the script records again and compares: the same bytes pass, different bytes fail and leave
# the new recording; to replace the pins, move counts.json aside by hand and update the pins below. Nothing is removed.
#
# Pinned: 1952 calls, 45 refusals, 0 pending_writes, 56 held out (q4).
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_semantic_counts: $*" >&2; exit 1; }
PINNED="1952 45 0 56"

DEST="$HERE/vectors-semantic-answers"
STAGE="$HERE/out/semantic-counts/run-$$-$(date +%s%N)"
mkdir -p "$(dirname "$STAGE")" || fail "cannot create $(dirname "$STAGE")"
"$REPO/tests/interop/rc6_semantic_corpus.sh" "$STAGE" || fail "rc6_semantic_corpus.sh failed (left in $STAGE)"
counts="$STAGE/semantic_counts.json"
measured="$(python3 -I -c '
import json, sys
c = json.load(open(sys.argv[1]))
print(c["total"], c["refusals"], c["pending_writes"], c["held_out_q4"])' "$counts")" || fail "cannot read $counts"
[[ "$measured" == "$PINNED" ]] \
    || fail "recorded calls, refusals, pending_writes, held out: $measured; pinned $PINNED (left in $STAGE)"
if [[ -e "$DEST/counts.json" ]]; then
    cmp -s "$counts" "$DEST/counts.json" \
        || fail "$DEST/counts.json differs from a new recording (left in $counts); move it aside by hand to replace it"
    echo "semantic counts: $measured (calls, refusals, pending_writes, held out q4; unchanged, recorded again in $STAGE)"
    exit 0
fi
mkdir -p "$DEST" && cp -p "$counts" "$DEST/counts.json" || fail "cannot copy to $DEST"
echo "semantic counts: $measured (calls, refusals, pending_writes, held out q4)"
