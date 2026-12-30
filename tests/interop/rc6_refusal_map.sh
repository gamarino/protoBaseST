#!/usr/bin/env bash
# The refusal map of phase 5, Task 19 (Step 1 and its pre-review round): tests/interop/rc6_refusal_map.tsv maps every
# raise of proto_db v2.0.0rc6 that a semantic write reaches to what pins it in protoBaseST. This test re-derives the
# sites from a git archive of the tag (py_rc6_raise_sites.py: rc6 read only, through the phase's extraction recipe),
# and the sites the graph still reaches without the read selectors (--cut rc6_read_selectors.txt); runs the probes of
# the 'unreachable' and 'read' rows over the same archive (py_rc6_refusal_probes.py); checks the rc6 suite capture
# (tests/fixtures/rc6_suite_capture.tsv, recorded by tests/fixtures/record_rc6_suite_capture.sh) against its pinned
# count and SHA-256; then checks that the map holds exactly the sites and every row's evidence
# (py_rc6_refusal_map.py), and pins the number of every status, so a later change cannot drop a mapping, settle a row
# without evidence or open a finding silently. Exit 0, 1, or 77 without the rc6 interop venv or the ProtoBase
# repository. Nothing is removed.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
PINNED_STATUSES="statuses: case 307 (7 by a probe step), n/a 99, pinned 24, ported 113, read 17, shadowed 12, unreachable 14; 586 sites"
PINNED_CAPTURE_PAIRS=136
PINNED_CAPTURE_SHA256=626702e45eff75e9a07e66c708f9705b1af748af8fa27b321a9bd981eb6a950c
fail() { echo "FAIL: $*"; exit 1; }
RC6_REPO="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
[[ -d "$RC6_REPO/.git" ]] || { echo "SKIP: no ProtoBase repository at $RC6_REPO"; exit 77; }
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$HERE/setup_venv_rc6.sh")"
CAPTURE="$REPO/tests/fixtures/rc6_suite_capture.tsv"
pairs="$(wc -l < "$CAPTURE")"; sha="$(sha256sum "$CAPTURE" | cut -d' ' -f1)"
[[ "$pairs" == "$PINNED_CAPTURE_PAIRS" && "$sha" == "$PINNED_CAPTURE_SHA256" ]] \
    || fail "the rc6 suite capture holds $pairs pairs, SHA-256 $sha, not the pinned $PINNED_CAPTURE_PAIRS, $PINNED_CAPTURE_SHA256"
BASE="${WORK:+$WORK/scratch}"; BASE="${BASE:-$HERE/out}"
mkdir -p "$BASE" || fail "cannot create $BASE"
DIR="$(mktemp -d "$BASE/refusal-map.XXXXXX")" || fail "cannot create a work directory"
git -C "$RC6_REPO" archive "$TAG_COMMIT" proto_db | tar -x -C "$DIR" || fail "cannot archive the tag $TAG_COMMIT"
"$PY_RC6" -I "$HERE/py_rc6_raise_sites.py" "$DIR" > "$DIR/sites.tsv" || fail "py_rc6_raise_sites.py failed"
"$PY_RC6" -I "$HERE/py_rc6_raise_sites.py" "$DIR" --cut "$HERE/rc6_read_selectors.txt" > "$DIR/cut.tsv" \
    || fail "py_rc6_raise_sites.py --cut failed"
(cd "$DIR" && PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" -P "$HERE/py_rc6_refusal_probes.py" "$DIR") \
    > "$DIR/probes.log" 2>&1
probes=$?
cat "$DIR/probes.log"
[[ $probes -eq 0 ]] || fail "a probe of the map does not hold (files in $DIR)"
python3 -I "$HERE/py_rc6_refusal_map.py" "$DIR/sites.tsv" "$DIR/cut.tsv" "$DIR/probes.log" "$REPO" > "$DIR/check.log" 2>&1
status=$?
cat "$DIR/check.log"
[[ $status -eq 0 ]] || fail "the map does not hold (files in $DIR)"
summary="$(grep '^statuses: ' "$DIR/check.log")"
[[ "$summary" == "$PINNED_STATUSES" ]] || fail "the map's statuses are '$summary', not the pinned '$PINNED_STATUSES'"
echo "ok: the refusal map holds every rc6 raise the writes reach, $summary"
