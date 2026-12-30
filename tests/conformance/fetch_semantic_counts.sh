#!/usr/bin/env bash
# Pins the counts of the rc6 semantic records (plan phase 3, Task 2; pre-flight F2): runs
# tests/interop/rc6_semantic_corpus.sh (the rc6 corpus and what proto_db v2.0.0rc6's semantic session answers over
# it, recorded in the same run) into a mktemp -d directory, which its trap removes (a corpus is about 120 MB), and
# copies its semantic_counts.json to tests/conformance/vectors-semantic-answers/counts.json: the calls per space and
# kind, the totals per kind, the refusals, the pending_writes count (the calls over uncommitted writes: since phase 5,
# Task 17, those of the corpus's pending group, which rc6_semantic_replay.sh replays over protoBaseST transactions,
# decision P5-44), the pending_writes_held_out count (those no probe names, held out on a pinned list: 0), the
# after_writes count (calls made on a transaction after its own semantic writes, informational)
# and the Q4 hold-out count (pinned at 0 since gate Q4's answer, P3-30), and the step-6 output's type and query
# counts. No answer is vendored: two runs give different
# cells and refs (uuid4 cells, a new origin per database), so every semantic harness records and replays in one run;
# only these counts are the same from run to run, and a count that varies is a recorder bug, never a field to drop.
#
# When counts.json exists, the script records again and compares: the same bytes pass, different bytes fail and print
# the difference; to replace the pins, move counts.json aside by hand and update the pins below. Nothing vendored is
# removed.
#
# Pinned: 2576 calls, 89 refusals, 73 pending_writes, 0 of them held out (pinned since the fix wave, ledger line 272;
# 55 after writes), 0 held out (q4; 62 until gate
# answer Q4, decision P3-30, gave library_model and erp_priced Smalltalk test fixtures). Until Task 17 the corpus held
# no call over uncommitted writes (2279 calls, 82 refusals, 0 pending_writes); its pending group added 294 calls in 10
# spaces (279 before Task 17's fix round 1 added the promotion's query probes and an abstract tighten), and the
# notes kind 3 calls of rc6's tutorial chapters 12 and 13a.
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_semantic_counts: $*" >&2; exit 1; }
PINNED="2576 89 73 0 0"

DEST="$HERE/vectors-semantic-answers"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
STAGE="$TMP/corpus"
"$REPO/tests/interop/rc6_semantic_corpus.sh" "$STAGE" || fail "rc6_semantic_corpus.sh failed"
counts="$STAGE/semantic_counts.json"
measured="$(python3 -I -c '
import json, sys
c = json.load(open(sys.argv[1]))
print(c["total"], c["refusals"], c["pending_writes"], c["pending_writes_held_out"], c["held_out_q4"])' "$counts")" \
    || fail "cannot read $counts"
[[ "$measured" == "$PINNED" ]] \
    || fail "recorded calls, refusals, pending_writes, pending_writes held out, held out q4: $measured; pinned $PINNED"
if [[ -e "$DEST/counts.json" ]]; then
    diff "$DEST/counts.json" "$counts" \
        || fail "$DEST/counts.json differs from a new recording (above); move it aside by hand to replace it"
    echo "semantic counts: $measured (calls, refusals, pending_writes, pending_writes held out, held out q4; unchanged, recorded again)"
    exit 0
fi
mkdir -p "$DEST" && cp -p "$counts" "$DEST/counts.json" || fail "cannot copy to $DEST"
echo "semantic counts: $measured (calls, refusals, pending_writes, held out q4)"
