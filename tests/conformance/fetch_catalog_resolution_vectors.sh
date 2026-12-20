#!/usr/bin/env bash
# Records the catalog resolution vectors of phase 2 (Task 9d, decision P2-15): runs
# tests/interop/py_rc6_catalog_resolution_vectors.py with proto_db v2.0.0rc6 (the rc6 interop venv,
# tests/interop/env_rc6.sh) into a new directory under tests/conformance/out/catalog-resolution-vectors (ignored by
# git), writes cases.sha256 beside cases.json, and copies both to tests/conformance/vectors-catalog-resolution/.
# The answers are rc6's resolution of the descriptors the catalog fixture declares (tests/conformance/catalog_fixture.py
# at the tag, vendored as tests/interop/rc6_catalog_fixture.py) and of one more module the recorder declares; see the
# recorder's docstring for the cases. tests/conformance/rc6_catalog_resolution.st compares protoBaseST's answers.
#
# The recording is deterministic. When vectors-catalog-resolution/ exists, the script records again and compares:
# the same bytes pass, different bytes fail and leave both copies; to replace the vectors, move the directory aside
# by hand and update the pins below. Nothing is removed. With the protoBase checkout (PROTOBASE_REPO, default
# ../ProtoBase), the vendored catalog fixture is compared with the tag first.
#
# Pinned: 7 cases, cases.json SHA-256 29fe398a13c5183cf8abe106c58dd70f89089f8ffa6015c0dede67731e813c49.
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_catalog_resolution_vectors: $*" >&2; exit 1; }
PINNED_CASES=7
PINNED_SHA256=29fe398a13c5183cf8abe106c58dd70f89089f8ffa6015c0dede67731e813c49
RECORDER="$REPO/tests/interop/py_rc6_catalog_resolution_vectors.py"
FIXTURE="$REPO/tests/interop/rc6_catalog_fixture.py"

PB="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
if git -C "$PB" rev-parse -q --verify refs/tags/v2.0.0rc6 >/dev/null 2>&1; then
    cmp -s <(git -C "$PB" show v2.0.0rc6:tests/conformance/catalog_fixture.py) "$FIXTURE" \
        || fail "tests/interop/rc6_catalog_fixture.py is not tests/conformance/catalog_fixture.py at v2.0.0rc6"
else
    echo "NOTE: no protoBase checkout at $PB: the catalog fixture is not compared with the tag"
fi

DEST="$HERE/vectors-catalog-resolution"
STAGE="$HERE/out/catalog-resolution-vectors/run-$$-$(date +%s%N)"
mkdir -p "$STAGE" || fail "cannot create $STAGE"
PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$RECORDER" "$STAGE" >/dev/null || fail "py_rc6_catalog_resolution_vectors.py failed"
(cd "$STAGE" && sha256sum cases.json > cases.sha256) || fail "cannot write cases.sha256"
count="$(python3 -I -c 'import json, sys; print(len(json.load(open(sys.argv[1]))))' "$STAGE/cases.json")"
digest="$(cut -c1-64 "$STAGE/cases.sha256")"
[[ "$count" == "$PINNED_CASES" && "$digest" == "$PINNED_SHA256" ]] \
    || fail "recorded $count cases, digest $digest; pinned $PINNED_CASES, $PINNED_SHA256 (left in $STAGE)"
if [[ -e "$DEST" ]]; then
    cmp -s "$STAGE/cases.json" "$DEST/cases.json" && cmp -s "$STAGE/cases.sha256" "$DEST/cases.sha256" \
        || fail "$DEST differs from a new recording (left in $STAGE); move it aside by hand to replace it"
    (cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "$DEST does not match its cases.sha256"
    echo "catalog resolution vectors: $count cases (unchanged, recorded again in $STAGE)"
    exit 0
fi
mkdir -p "$DEST" && cp -p "$STAGE/cases.json" "$STAGE/cases.sha256" "$DEST/" || fail "cannot copy to $DEST"
(cd "$DEST" && sha256sum --quiet -c cases.sha256) || fail "the copy in $DEST does not match its cases.sha256"
echo "catalog resolution vectors: $count cases"
