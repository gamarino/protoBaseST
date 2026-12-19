#!/usr/bin/env bash
# Records the resolution vectors of phase 2 (plan docs/superpowers/plans/2026-12-19-phase2-registry-read.md,
# Task 1): runs tests/interop/py_rc6_resolution_vectors.py with proto_db v2.0.0rc6 (the rc6 interop venv,
# tests/interop/env_rc6.sh) into a new directory under tests/conformance/out/resolution-vectors (ignored by
# git), writes cases.sha256 beside cases.json, and copies both to tests/conformance/vectors-resolution/.
# proto_db ships no resolution vectors at the tag (its manifest has no resolution section), so these answers
# are recorded from Python itself; see the recorder's docstring for the cases and their conventions.
#
# The recording is deterministic. When vectors-resolution/ exists, the script records again and compares:
# the same bytes pass (the check that the recording is reproducible), different bytes fail and leave both
# copies; to replace the vectors, move vectors-resolution/ aside by hand and update the pins below. Nothing is
# removed. With the protoBase checkout (PROTOBASE_REPO, default ../ProtoBase), the recorder's copy of the
# conformance modules is compared with tests/conformance/registry_fixture.py at the tag first.
#
# Pinned: 65 cases, cases.json SHA-256 ffcd927413269872dfd3e010ee0caabfea2d636583754e0a22cbebe820f0200f.
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_resolution_vectors: $*" >&2; exit 1; }
PINNED_CASES=65
PINNED_SHA256=ffcd927413269872dfd3e010ee0caabfea2d636583754e0a22cbebe820f0200f
RECORDER="$REPO/tests/interop/py_rc6_resolution_vectors.py"

PB="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
if git -C "$PB" rev-parse -q --verify refs/tags/v2.0.0rc6 >/dev/null 2>&1; then
    diff <(git -C "$PB" show v2.0.0rc6:tests/conformance/registry_fixture.py) \
         <(PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" -c 'import runpy, sys; sys.stdout.write(runpy.run_path(sys.argv[1])["CONFORMANCE_FIXTURE"])' "$RECORDER") \
        >/dev/null || fail "the recorder's CONFORMANCE_FIXTURE is not tests/conformance/registry_fixture.py at v2.0.0rc6"
else
    echo "NOTE: no protoBase checkout at $PB: the conformance modules are not compared with the tag"
fi

DEST="$HERE/vectors-resolution"
STAGE="$HERE/out/resolution-vectors/run-$$-$(date +%s%N)"
mkdir -p "$STAGE" || fail "cannot create $STAGE"
PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$RECORDER" "$STAGE" >/dev/null || fail "py_rc6_resolution_vectors.py failed"
(cd "$STAGE" && sha256sum cases.json > cases.sha256) || fail "cannot write cases.sha256"
count="$(python3 -I -c 'import json, sys; print(len(json.load(open(sys.argv[1]))))' "$STAGE/cases.json")"
digest="$(cut -c1-64 "$STAGE/cases.sha256")"
[[ "$count" == "$PINNED_CASES" && "$digest" == "$PINNED_SHA256" ]] \
    || fail "recorded $count cases, digest $digest; pinned $PINNED_CASES, $PINNED_SHA256 (left in $STAGE)"
if [[ -e "$DEST" ]]; then
    cmp -s "$STAGE/cases.json" "$DEST/cases.json" && cmp -s "$STAGE/cases.sha256" "$DEST/cases.sha256" \
        || fail "$DEST differs from a new recording (left in $STAGE); move it aside by hand to replace it"
    (cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "$DEST does not match its cases.sha256"
    echo "resolution vectors: $count cases (unchanged, recorded again in $STAGE)"
    exit 0
fi
mkdir -p "$DEST" && cp -p "$STAGE/cases.json" "$STAGE/cases.sha256" "$DEST/" || fail "cannot copy to $DEST"
(cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "the copy in $DEST does not match its cases.sha256"
echo "resolution vectors: $count cases"
