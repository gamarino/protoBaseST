#!/usr/bin/env bash
# Vendors the RepeatedKeysDictionary seeds of phase 4, Task 11 (decision P4-10: PBRepeatedKeysDictionary stays
# read only in protoBaseST, so the multimaps its read tests open are written by proto_db v2.0.0rc6 itself) into
# tests/conformance/vectors-rkd/:
#
#   space/space.root, space/<segment>.seg   a file-storage space written by rc6's public API, the database 'db'
#                     holding, from two commits:
#                       'r'  rc6 test_precondition_sets.py's seed_rkd(db, ("k", "r0")): a new
#                            RepeatedKeysDictionary, set_at("k", "r0"), committed with db.run;
#                       'm'  rc6 test_repeated_keys_dictionary.py's make([("k", 1)]): set_at("k", 1);
#   SHA256SUMS        the SHA-256 of the space's files.
#
# The space is written with rc6's code only, through the phase's extraction recipe (rc6's tests/ extracted with
# git archive into a new mktemp -d directory, kept, never removed: the end-of-phase cleanup lists it) and the
# rc6 interop venv (tests/interop/env_rc6.sh). Its bytes are deterministic: uuid.uuid4 and the commit clock are
# patched with the sequences of rc6's own tests/conformance/generate.py (_Deterministic, seed 0x11000), so a
# second recording gives the same bytes. The lock file the storage keeps is not data and is not copied.
#
# Pinned below: the number of files and their SHA-256 digests. A second run records again and compares: the
# same bytes pass, different bytes fail and leave both copies; to replace the vendored files, move the
# directory aside by hand and update the pins. Nothing is removed. tests/unit/precondition_sets.st checks the
# count and the SHA256SUMS before it opens the space (on a copy: the vendored files are never written).
#
# Exit 77 without the rc6 venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
fail() { echo "fetch_rkd_seeds: $*" >&2; exit 1; }
PINNED_FILES=2
PINNED_SUMS_SHA256=92a307e8baf9ccd0166c9362babbfeb1e4f82110fdb365536ee63b3a22bda7c1
SRC="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$REPO/tests/interop/setup_venv_rc6.sh")"
[[ -d "$SRC" ]] || fail "proto_db repository not found: $SRC (set PROTOBASE_REPO)"
[[ -n "$TAG_COMMIT" ]] || fail "no TAG_COMMIT in setup_venv_rc6.sh"

ROOT="${WORK:+$WORK/scratch}"
ROOT="${ROOT:-$HERE/out}"
mkdir -p "$ROOT" || fail "cannot create $ROOT"
STAGE="$(mktemp -d "$ROOT/rkd-seeds.XXXXXX")" || fail "cannot create a work directory under $ROOT"
RC6_TESTS="$STAGE/rc6-tests"
mkdir -p "$RC6_TESTS" || fail "cannot create $RC6_TESTS"
git -C "$SRC" archive "$TAG_COMMIT" tests | tar -x -C "$RC6_TESTS" || fail "cannot extract tests/ at $TAG_COMMIT"

# The space, written by rc6 (the extraction recipe: rc6's interpreter, its tests on the path).
(cd "$STAGE" && PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6:$RC6_TESTS" "$PY_RC6" -c '
import datetime, sys, uuid
from unittest import mock
from proto_db.storage.file import FileStorage
from proto_db.transactions import ObjectSpace

class Deterministic:
    """rc6 tests/conformance/generate.py _Deterministic: uuid4 and the commit clock as sequences."""
    def __init__(self, seed):
        self.n = seed
        self.clock = datetime.datetime(2026, 11, 10, 12, 0, 0, tzinfo=datetime.timezone.utc)
    def uuid4(self):
        self.n += 1
        return uuid.UUID(int=(0x5EED << 112) | self.n, version=4)
    def now(self):
        self.clock += datetime.timedelta(seconds=1)
        return self.clock

d = Deterministic(0x11000)
with mock.patch("uuid.uuid4", d.uuid4), mock.patch("proto_db.transactions._utc_now", d.now):
    space = ObjectSpace(FileStorage(sys.argv[1]))
    db = space.new_database("db")
    def seed_rkd(tr):                       # test_precondition_sets.py seed_rkd(db, ("k", "r0"))
        r = tr.new_repeated_keys_dictionary()
        for k, record in (("k", "r0"),):
            r = r.set_at(k, record)
        tr.set_root_object("r", r)
    db.run(seed_rkd)
    def make(tr):                           # test_repeated_keys_dictionary.py make([("k", 1)])
        r = tr.new_repeated_keys_dictionary()
        for k, record in (("k", 1),):
            r = r.set_at(k, record)
        tr.set_root_object("m", r)
    db.run(make)
    space.close()
' "$STAGE/written") 2> "$STAGE/write.log" || { cat "$STAGE/write.log"; fail "rc6 could not write the space (left in $STAGE)"; }

mkdir -p "$STAGE/space" || fail "cannot create $STAGE/space"
cp -p "$STAGE/written/space.root" "$STAGE/written/"*.seg "$STAGE/space/" || fail "the written space has no space.root or segment"
files="$(cd "$STAGE/space" && ls | wc -l)"
[[ "$files" == "$PINNED_FILES" ]] || fail "the space holds $files files; pinned $PINNED_FILES (left in $STAGE)"
(cd "$STAGE" && find space -type f | LC_ALL=C sort | xargs sha256sum > SHA256SUMS) || fail "cannot write SHA256SUMS"
digest="$(sha256sum "$STAGE/SHA256SUMS" | cut -c1-64)"
[[ "$digest" == "$PINNED_SUMS_SHA256" ]] \
    || fail "SHA256SUMS digest $digest; pinned $PINNED_SUMS_SHA256 (left in $STAGE)"

DEST="$HERE/vectors-rkd"
if [[ -e "$DEST" ]]; then
    cmp -s "$STAGE/SHA256SUMS" "$DEST/SHA256SUMS" || fail "$DEST/SHA256SUMS differs from a new recording (left in $STAGE); move it aside by hand to replace it"
    (cd "$DEST" && sha256sum --quiet -c SHA256SUMS) || fail "$DEST does not match its SHA256SUMS"
    echo "rkd seeds: $files files (unchanged, recorded again in $STAGE)"
    exit 0
fi
mkdir -p "$DEST" && cp -pr "$STAGE/space" "$STAGE/SHA256SUMS" "$DEST/" || fail "cannot copy to $DEST"
(cd "$DEST" && sha256sum --quiet -c SHA256SUMS) || fail "the copy in $DEST does not match its SHA256SUMS"
echo "rkd seeds: $files files"
