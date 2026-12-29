#!/usr/bin/env bash
# The refusal map of phase 5, Task 19 (Step 1): tests/interop/rc6_refusal_map.tsv maps every raise of proto_db
# v2.0.0rc6 that a semantic write reaches to what pins it in protoBaseST. This test re-derives the sites from a git
# archive of the tag (py_rc6_raise_sites.py: rc6 read only, through the phase's extraction recipe), checks that the
# map holds exactly them and every row's evidence (py_rc6_refusal_map.py), and pins the number of open findings
# (unreached rows) and of every status, so a later change cannot drop a mapping or open a finding silently.
# Exit 0, 1, or 77 without the rc6 interop venv or the ProtoBase repository. Nothing is removed.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
PINNED_STATUSES="statuses: case 259, n/a 98, pinned 24, ported 110, read 17, unreachable 5, unreached 73; 586 sites"
fail() { echo "FAIL: $*"; exit 1; }
RC6_REPO="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
[[ -d "$RC6_REPO/.git" ]] || { echo "SKIP: no ProtoBase repository at $RC6_REPO"; exit 77; }
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$HERE/setup_venv_rc6.sh")"
BASE="${WORK:+$WORK/scratch}"; BASE="${BASE:-$HERE/out}"
mkdir -p "$BASE" || fail "cannot create $BASE"
DIR="$(mktemp -d "$BASE/refusal-map.XXXXXX")" || fail "cannot create a work directory"
git -C "$RC6_REPO" archive "$TAG_COMMIT" proto_db | tar -x -C "$DIR" || fail "cannot archive the tag $TAG_COMMIT"
"$PY_RC6" -I "$HERE/py_rc6_raise_sites.py" "$DIR" > "$DIR/sites.tsv" || fail "py_rc6_raise_sites.py failed"
python3 -I "$HERE/py_rc6_refusal_map.py" "$DIR/sites.tsv" "$REPO" > "$DIR/check.log" 2>&1
status=$?
cat "$DIR/check.log"
[[ $status -eq 0 ]] || fail "the map does not hold (files in $DIR)"
summary="$(grep '^statuses: ' "$DIR/check.log")"
[[ "$summary" == "$PINNED_STATUSES" ]] || fail "the map's statuses are '$summary', not the pinned '$PINNED_STATUSES'"
echo "ok: the refusal map holds every rc6 raise the writes reach, $summary"
