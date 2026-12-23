#!/usr/bin/env bash
# Vendors proto_db v2.0.0rc6's concurrency contract (phase 4, Task 3; rc6 spec R60): the scenario file
# tests/conformance/concurrency_scenarios.json, taken with git show at the pinned rc6 commit, and the exact
# state texts rc6's runner compares (pre-flight F11), into tests/conformance/vectors-concurrency/:
#
#   scenarios.json    the file as rc6 holds it, byte for byte: 96 scenarios over 37 table rows (56 expect a
#                     conflict, 40 a state);
#   state_texts.tsv   rc6's own text of every expected state: test_concurrency_scenarios.py's _text (json.dumps
#                     with sort_keys=True: the ', ' and ': ' separators, ensure_ascii, Python's float repr) of
#                     each scenario's expect.state, one row 'state <TAB> <name> <TAB> <text>'; then rows
#                     'probe <TAB> <name> <TAB> <text>', rc6's _text of values the scenarios do not hold (floats in
#                     exponent form, characters past ASCII, escapes, key order by code point), so that the port of
#                     _text in _scenario_ops.st is checked where the scenario data cannot reach;
#   SHA256SUMS        the SHA-256 of both files.
#
# The texts are written by rc6's test code itself, run only through the phase's extraction recipe: rc6's tests/
# extracted with git archive into a new mktemp -d directory (kept, never removed: the end-of-phase cleanup lists
# it), imported with the rc6 interop venv (tests/interop/env_rc6.sh). The work directory is under $WORK/scratch
# when WORK is set (the phase workspace), else under tests/conformance/out (ignored by git).
#
# Pinned below: the counts and both SHA-256 digests. A second run records again and compares: the same bytes
# pass, different bytes fail and leave both copies; to replace the vendored files, move the directory aside by
# hand and update the pins. Nothing is removed. tests/conformance/concurrency_scenarios.st checks the counts and
# the SHA256SUMS before it runs.
#
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_concurrency_scenarios: $*" >&2; exit 1; }
PINNED_SCENARIOS=96
PINNED_ROWS=37
PINNED_STATES=40
PINNED_CONFLICTS=56
PINNED_PROBES=10
PINNED_SCENARIOS_SHA256=62cf5a12776ff5ed0ee024a84f4f725cdb84b0e97f1c81cb50d3725ba6dacd33
PINNED_TEXTS_SHA256=4b8f86df2ae32843319f93073eff8288706556bfad4a5759c39a7bab0dbd26e7
SRC="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$REPO/tests/interop/setup_venv_rc6.sh")"
[[ -d "$SRC" ]] || fail "proto_db repository not found: $SRC (set PROTOBASE_REPO)"
[[ -n "$TAG_COMMIT" ]] || fail "no TAG_COMMIT in setup_venv_rc6.sh"

ROOT="${WORK:+$WORK/scratch}"
ROOT="${ROOT:-$HERE/out}"
mkdir -p "$ROOT" || fail "cannot create $ROOT"
STAGE="$(mktemp -d "$ROOT/concurrency-scenarios.XXXXXX")" || fail "cannot create a work directory under $ROOT"
RC6_TESTS="$STAGE/rc6-tests"
mkdir -p "$RC6_TESTS" || fail "cannot create $RC6_TESTS"
git -C "$SRC" archive "$TAG_COMMIT" tests | tar -x -C "$RC6_TESTS" || fail "cannot extract tests/ at $TAG_COMMIT"
git -C "$SRC" show "$TAG_COMMIT:tests/conformance/concurrency_scenarios.json" > "$STAGE/scenarios.json" \
    || fail "cannot read tests/conformance/concurrency_scenarios.json at $TAG_COMMIT"
cmp -s "$STAGE/scenarios.json" "$RC6_TESTS/tests/conformance/concurrency_scenarios.json" \
    || fail "git show and git archive give different scenario files (left in $STAGE)"

# The counts, read with the system interpreter in isolated mode (the file is data).
counts="$(python3 -I -c '
import json, sys
d = json.load(open(sys.argv[1]))
s = d["scenarios"]
print(len(s), len(d["rows"]), sum("state" in x["expect"] for x in s), sum("conflict" in x["expect"] for x in s))
' "$STAGE/scenarios.json")" || fail "cannot read $STAGE/scenarios.json"
[[ "$counts" == "$PINNED_SCENARIOS $PINNED_ROWS $PINNED_STATES $PINNED_CONFLICTS" ]] \
    || fail "scenarios, rows, states, conflicts: $counts; pinned $PINNED_SCENARIOS $PINNED_ROWS $PINNED_STATES $PINNED_CONFLICTS"

# rc6's _text, from rc6's own runner module (the extraction recipe). The probes are values, not texts: rc6
# writes them.
(cd "$STAGE" && PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6:$RC6_TESTS" "$PY_RC6" -c '
import sys
from tests.conformance.test_concurrency_scenarios import SCENARIOS, _text
probes = [
    ("float_exponent_forms", [1e16, 1e22, 1e-05, 0.1, 123.456, 2.5, 10.0, -7.25]),
    ("integers_and_constants", [0, -1, 12345678901234567890, True, False, None]),
    ("past_ascii", ["\u00e9", "\u2603", "\U0001F600", "a\u00e9b"]),
    ("escapes", ["q\"b\\s/", "\n\r\t\b\f", "\x01\x1f\x7f"]),
    ("key_order_by_code_point", {"b": 1, "a": 2, "Z": 3, "\u00e9": 4, "aa": 5, "": 6, "A": 7}),
    ("nested_containers", {"x": [[1, [2, {"k": [3]}]], {}], "y": [], "z": {"n": None}}),
    ("int_and_float_keys_as_pairs", [[10, "a"], [10.0, "b"]]),
    ("empty_object", {}),
    ("empty_list", []),
    ("plain_string", "o"),
]
out = []
for s in SCENARIOS["scenarios"]:
    if "state" in s["expect"]:
        out.append("state\t%s\t%s" % (s["name"], _text(s["expect"]["state"])))
for name, value in probes:
    out.append("probe\t%s\t%s" % (name, _text(value)))
for line in out:
    if line.count("\t") != 2 or "\n" in line:
        sys.exit("a text holds a tab or a newline: %r" % line)
sys.stdout.write("\n".join(out) + "\n")
' > state_texts.tsv) 2> "$STAGE/texts.log" || { cat "$STAGE/texts.log"; fail "rc6's _text failed (left in $STAGE)"; }
states="$(grep -c '^state	' "$STAGE/state_texts.tsv")"
probes="$(grep -c '^probe	' "$STAGE/state_texts.tsv")"
[[ "$states" == "$PINNED_STATES" && "$probes" == "$PINNED_PROBES" ]] \
    || fail "state_texts.tsv holds $states states and $probes probes; pinned $PINNED_STATES, $PINNED_PROBES"

(cd "$STAGE" && sha256sum scenarios.json state_texts.tsv > SHA256SUMS) || fail "cannot write SHA256SUMS"
digest_scenarios="$(sed -n 's/^\([0-9a-f]\{64\}\)  scenarios.json$/\1/p' "$STAGE/SHA256SUMS")"
digest_texts="$(sed -n 's/^\([0-9a-f]\{64\}\)  state_texts.tsv$/\1/p' "$STAGE/SHA256SUMS")"
[[ "$digest_scenarios" == "$PINNED_SCENARIOS_SHA256" && "$digest_texts" == "$PINNED_TEXTS_SHA256" ]] \
    || fail "digests scenarios.json $digest_scenarios, state_texts.tsv $digest_texts; pinned $PINNED_SCENARIOS_SHA256, $PINNED_TEXTS_SHA256 (left in $STAGE)"

DEST="$HERE/vectors-concurrency"
if [[ -e "$DEST" ]]; then
    for f in scenarios.json state_texts.tsv SHA256SUMS; do
        cmp -s "$STAGE/$f" "$DEST/$f" || fail "$DEST/$f differs from a new recording (left in $STAGE); move it aside by hand to replace it"
    done
    (cd "$DEST" && sha256sum --quiet -c SHA256SUMS) || fail "$DEST does not match its SHA256SUMS"
    echo "concurrency scenarios: $PINNED_SCENARIOS scenarios, $PINNED_ROWS rows, $states state texts, $probes probes (unchanged, recorded again in $STAGE)"
    exit 0
fi
mkdir -p "$DEST" && cp -p "$STAGE/scenarios.json" "$STAGE/state_texts.tsv" "$STAGE/SHA256SUMS" "$DEST/" \
    || fail "cannot copy to $DEST"
(cd "$DEST" && sha256sum --quiet -c SHA256SUMS) || fail "the copy in $DEST does not match its SHA256SUMS"
echo "concurrency scenarios: $PINNED_SCENARIOS scenarios, $PINNED_ROWS rows, $states state texts, $probes probes"
