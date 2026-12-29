#!/usr/bin/env bash
# Records the evidence of the refusal map's 'ported' rows (phase 5, Task 19): the rc6 tests those rows name
# (tests/interop/rc6_refusal_map.tsv, column 5, and the rc6 tests of its 'shadowed' rows) run under proto_db v2.0.0rc6's pytest with the capture plugin
# tests/interop/py_rc6_suite_capture.py, which records the raise site of every proto_db exception a frame of rc6's
# test code handles. rc6's tests run only through the phase's extraction recipe: git archive of the tag (tests,
# docs, examples, benchmarks) into a new mktemp -d directory under $WORK/scratch (or tests/interop/out), kept.
# Writes the sorted, unique 'site<TAB>rc6 test' pairs of the map's sites and shadowing sites (a site any proto_db frame of a handled
# exception's traceback stands at: the raise, or a re-raise on the way out) (a parametrized test without its
# parameters) and compares them with tests/fixtures/rc6_suite_capture.tsv byte for byte, with PINNED_PAIRS lines and
# SHA-256 PINNED_SHA256 (tests/interop/rc6_refusal_map.sh pins them too). --write copies over the fixture. Not a
# test (the runner prunes tests/fixtures). Prints 'ok: ...' or 'FAIL: ...'; exit 0, 1, or 77 without the rc6 venv.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
PINNED_PAIRS=136
PINNED_SHA256=626702e45eff75e9a07e66c708f9705b1af748af8fa27b321a9bd981eb6a950c
fail() { echo "FAIL: $*"; exit 1; }
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
export PYTHONDONTWRITEBYTECODE=1
RC6_REPO="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$REPO/tests/interop/setup_venv_rc6.sh")"
BASE="${WORK:+$WORK/scratch}"; BASE="${BASE:-$REPO/tests/interop/out}"
mkdir -p "$BASE" || fail "cannot create $BASE"
OUT="$(mktemp -d "$BASE/rc6-suite-capture.XXXXXX")" || fail "cannot create a work directory"
mkdir "$OUT/rc6" && git -C "$RC6_REPO" archive "$TAG_COMMIT" tests docs examples benchmarks | tar -x -C "$OUT/rc6" \
    || fail "cannot archive the tag $TAG_COMMIT"
# The rc6 tests of the 'ported' rows, and of the 'shadowed' rows whose evidence is an rc6 test ('rc6 <test>; ...').
awk -F'\t' '!/^#/ && $4 == "ported" {print "tests/unit/" $5}
             !/^#/ && $4 == "shadowed" && $6 ~ /^rc6 / {split($6, w, "[ ;]"); print "tests/unit/" w[2]}' \
    "$REPO/tests/interop/rc6_refusal_map.tsv" | sort -u > "$OUT/tests.txt"
export RC6_CAPTURE_OUT="$OUT/capture.jsonl" RC6_TESTS_ROOT="$OUT/rc6"
: > "$RC6_CAPTURE_OUT"
(cd "$OUT/rc6" && PYTHONPATH="$PYTHONPATH_RC6:$OUT/rc6:$REPO/tests/interop" "$PY_RC6" -m pytest -q -p no:cacheprovider \
    -p py_rc6_suite_capture --basetemp "$OUT/pytest" --rootdir "$OUT/rc6" $(cat "$OUT/tests.txt")) > "$OUT/pytest.log" 2>&1 \
    || fail "rc6's tests failed under the capture: $(tail -n 3 "$OUT/pytest.log")"
"$PY_RC6" -I - "$OUT/capture.jsonl" "$REPO/tests/interop/rc6_refusal_map.tsv" > "$OUT/rc6_suite_capture.tsv" <<'PY' \
    || fail "cannot reduce the capture"
import json, re, sys
rows = [line.rstrip("\n").split("\t") for line in open(sys.argv[2], encoding="utf-8") if line.strip() and line[0] != "#"]
sites = {row[0] for row in rows} | {row[4] for row in rows if row[3] == "shadowed"}   # and the shadowing sites
pairs = set()
for line in open(sys.argv[1], encoding="utf-8"):
    r = json.loads(line)
    for frame in r["frames"]:          # a frame at a raise line of the map: that raise ran (or re-raised)
        site = frame.removeprefix("proto_db/")
        if site in sites:
            pairs.add((site, re.sub(r"\[.*\]$", "", r["test"].removeprefix("tests/unit/"))))
for site, test in sorted(pairs):
    print(f"{site}\t{test}")
PY
if [[ "${1:-}" == "--write" ]]; then
    cp "$OUT/rc6_suite_capture.tsv" "$HERE/rc6_suite_capture.tsv" || fail "cannot write the fixture"
fi
cmp -s "$OUT/rc6_suite_capture.tsv" "$HERE/rc6_suite_capture.tsv" || fail "the capture differs from the fixture (files in $OUT)"
count="$(wc -l < "$HERE/rc6_suite_capture.tsv")"; sha="$(sha256sum "$HERE/rc6_suite_capture.tsv" | cut -d' ' -f1)"
[[ "$count" == "$PINNED_PAIRS" ]] || fail "$count pairs, not the pinned $PINNED_PAIRS (SHA-256 $sha)"
[[ "$sha" == "$PINNED_SHA256" ]] || fail "SHA-256 $sha, not the pinned $PINNED_SHA256"
echo "ok: tests/fixtures/rc6_suite_capture.tsv recorded byte for byte: $count pairs, SHA-256 $sha (files in $OUT)"
