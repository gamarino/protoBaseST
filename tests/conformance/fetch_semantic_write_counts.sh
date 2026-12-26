#!/usr/bin/env bash
# Pins the write scenarios recorded under proto_db v2.0.0rc6 (plan phase 5, Task 2; decision P5-3): records every
# scenario of tests/interop/py_rc6_semantic_writes.py (--list: chapters 09 to 13a of the semantic tutorial and the
# kit demo) into a new mktemp -d directory, seeded (decision P5-25), and writes
# tests/conformance/vectors-semantic-writes/counts.json: per scenario, the number of answers (the semantic session
# calls the scenario's process made, its sweeps included), of refusals among them, of calls over uncommitted writes
# (pending_writes, P3-31; after_writes beside it), of writes and of refused writes, the writes per name, the spaces,
# and the SHA-256 of the scenario's recording.json (answers, dump, refusals, writes), which the seeding makes the
# same at every run. No recording is vendored: the harness records again (st_semantic_to_py.sh), and the pins say
# it recorded the same.
#
# When counts.json exists, the script records again and compares: the same bytes pass, different bytes fail and print
# the difference; to replace the pins, move counts.json aside by hand and update PINNED below. Nothing is removed:
# the work directory is kept under $WORK/scratch when WORK is set (the phase workspace), else under
# tests/conformance/out.
#
# Pinned (totals over the 7 scenarios): 792 answers, 0 refusals, 0 pending_writes, 325 writes, 24 refused writes.
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_semantic_write_counts: $*" >&2; exit 1; }
PINNED="7 792 0 0 325 24"

DEST="$HERE/vectors-semantic-writes"
ROOT="${WORK:+$WORK/scratch}"
ROOT="${ROOT:-$HERE/out}"
mkdir -p "$ROOT" || fail "cannot create $ROOT"
TMP="$(mktemp -d "$ROOT/semantic-write-counts.XXXXXX")" || fail "cannot create a work directory under $ROOT"
WRITES=(env PYTHONPATH="$PYTHONPATH_RC6" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" "$REPO/tests/interop/py_rc6_semantic_writes.py")
mapfile -t SCENARIOS < <("${WRITES[@]}" --list | cut -f1) || fail "cannot list the scenarios"
[[ ${#SCENARIOS[@]} -ge 1 ]] || fail "no scenario"
for scenario in "${SCENARIOS[@]}"; do
    "${WRITES[@]}" "$scenario" "$TMP/$scenario" >> "$TMP/record.log" 2>&1 \
        || { tail -n 20 "$TMP/record.log"; fail "the recording of $scenario failed"; }
done
"$PY_RC6" -I - "$TMP" "${SCENARIOS[@]}" > "$TMP/counts.json" <<'PY' || fail "cannot count the recordings"
import hashlib, json, os, sys
root, scenarios = sys.argv[1], sys.argv[2:]
counts = {}
for scenario in scenarios:
    path = os.path.join(root, scenario, "recording.json")
    raw = open(path, "rb").read()
    recording = json.loads(raw)
    if recording["scenario"] != scenario or not recording["seeded"]:
        sys.exit(f"{path}: not the seeded recording of {scenario}")
    counts[scenario] = {**recording["counts"], "writes_by_name": recording["writes"],
                        "spaces": sorted(recording["spaces"]), "source": recording["source"],
                        "sha256": hashlib.sha256(raw).hexdigest()}
print(json.dumps(counts, indent=1, sort_keys=True))
PY
measured="$("$PY_RC6" -I -c '
import json, sys
c = json.load(open(sys.argv[1]))
total = lambda key: sum(s[key] for s in c.values())
print(len(c), total("answers"), total("refusals"), total("pending_writes"), total("writes"), total("write_refusals"))' \
    "$TMP/counts.json")" || fail "cannot read $TMP/counts.json"
[[ "$measured" == "$PINNED" ]] \
    || fail "scenarios, answers, refusals, pending_writes, writes, refused writes: $measured; pinned $PINNED"
if [[ -e "$DEST/counts.json" ]]; then
    diff "$DEST/counts.json" "$TMP/counts.json" \
        || fail "$DEST/counts.json differs from a new recording (above); move it aside by hand to replace it"
    echo "semantic write counts: $measured (scenarios, answers, refusals, pending_writes, writes, refused writes;" \
        "unchanged, recorded again in $TMP)"
    exit 0
fi
mkdir -p "$DEST" && cp -p "$TMP/counts.json" "$DEST/counts.json" || fail "cannot copy to $DEST"
echo "semantic write counts: $measured (scenarios, answers, refusals, pending_writes, writes, refused writes;" \
    "recorded in $TMP)"
