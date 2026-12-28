#!/usr/bin/env bash
# The calls over uncommitted writes, replayed over protoBaseST transactions (plan phase 5, Task 17; decisions P3-31,
# P5-10 and P5-44):
#   rc6_pending_replay.sh --mode standalone|group|cluster
# Records the write scenario task17_pending_calls with proto_db v2.0.0rc6 (py_rc6_semantic_writes.py, seeded: every
# case of tests/fixtures/pending_cases.json run by rc6_entity_modules/task17_scenario.py under the semantic recorder)
# into a new mktemp -d directory under $WORK/scratch (tests/interop/out without WORK; never removed), takes its probe
# records (the calls describe, query, list_entities, notes and catalog that rc6's session answered over a transaction
# after staging writes and before the commit, and over a second transaction that reads none of them), and answers each
# over a protoBaseST transaction in the given mode (_rc6_pending.sh: tests/unit/_pendingreplay.st and
# compare_semantic.py --strict --map-ids), and the same run is crossed step by step with rc6's case interpreter
# (every step's outcome, the writes included; _pendingreplay.st). The number of probe records and of those that are pending_writes (their
# answer differs from the same call on the version the transaction started from) are pinned below: a scenario set
# that loses a call, or whose calls stop reading staged writes, fails; so is the recording's SHA-256. The full corpus replay answers the same records
# in the standalone mode (rc6_semantic_replay.sh, the corpus group pending): that is the suite's one standalone run
# of the cases (Task 17 fix round 1), so the runner runs this script as rc6_pending_replay_group.sh and
# _cluster.sh only (each about a minute and a half on DEV12 at low load). rc6_pending_replay_standalone.sh, and this
# script, are in TOOLING: the standalone wrapper is a developer's quick check (a 4 s recording, no corpus) of what
# the full replay checks. Exits 0 when every record compares equal and the pins hold, 1 otherwise, 2 on a usage error; 77
# without the rc6 venv.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
PINNED_PROBES=132
PINNED_PENDING=73
# The seeded recording is byte-identical from run to run (py_rc6_semantic_writes.py, "Seeding"): its SHA-256 is pinned.
PINNED_SHA256=b9f8a0ef38fcb354776e4dd8fb3c2224d8d28d078736edfb264f81a5bae6600a
[[ $# -eq 2 && "$1" == --mode && "$2" =~ ^(standalone|group|cluster)$ ]] \
    || { echo "usage: rc6_pending_replay.sh --mode standalone|group|cluster"; exit 2; }
MODE="$2"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
# shellcheck source=_rc6_pending.sh
source "$HERE/_rc6_pending.sh"
fail() { echo "FAIL: $*"; exit 1; }
if [[ -n "${WORK:-}" ]]; then BASE="$WORK/scratch"; else BASE="$HERE/out"; fi
mkdir -p "$BASE" || fail "cannot create $BASE"
TMP="$(mktemp -d "$BASE/pending-replay-$MODE.XXXXXX")" || fail "cannot create a work directory"
PYTHONPATH="$PYTHONPATH_RC6" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" "$HERE/py_rc6_semantic_writes.py" \
        task17_pending_calls "$TMP/recording" > "$TMP/record.log" 2>&1 \
    || { cat "$TMP/record.log"; fail "rc6 could not record task17_pending_calls"; }
sed 's/^/NOTE: rc6: /' "$TMP/record.log"
sha="$(sha256sum "$TMP/recording/recording.json" | cut -d' ' -f1)"
[[ "$sha" == "$PINNED_SHA256" ]] || fail "the recording's SHA-256 is $sha, not the pinned $PINNED_SHA256 (files in $TMP)"
"$PY_RC6" -I - "$TMP/recording/recording.json" "$TMP/probes.jsonl" <<'PY' || fail "the probe records could not be taken"
import json, sys
recording = json.load(open(sys.argv[1], encoding="utf-8"))
with open(sys.argv[2], "w", encoding="utf-8") as out:
    for space in sorted(recording["answers"], key=lambda name: int(name.split("-")[1])):
        for row in recording["answers"][space]:
            if row["pending_writes"] and "probe" not in row:
                sys.exit(f"{space}: a call over uncommitted writes that is no probe ({row['source']} {row['call']})")
            if "probe" in row:
                out.write(json.dumps(row, ensure_ascii=False) + "\n")
PY
rc6_pending_replay "$TMP/probes.jsonl" "$MODE" "$TMP/$MODE" || fail "the calls over uncommitted writes differ from rc6's ($MODE; files in $TMP)"
read -r n pending < "$TMP/$MODE/counts.txt"
[[ "$n" == "$PINNED_PROBES" && "$pending" == "$PINNED_PENDING" ]] \
    || fail "$n probe records ($pending pending_writes); pinned $PINNED_PROBES ($PINNED_PENDING)"
echo "rc6 pending replay ok ($MODE)"
