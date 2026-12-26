#!/usr/bin/env bash
# Vendors the writable RepeatedKeysDictionary seeds of phase 4, Task 11 (fix round 1, review I1) into
# tests/conformance/vectors-rkd-v4/. Decision P4-10 keeps PBRepeatedKeysDictionary read only in protoBaseST, and
# P4-53 refused a commit over a space root of version 5 or later until phase 4 Task 17, so the rc6 seeds of
# fetch_rkd_seeds.sh could be read but not committed over. These seeds are written by proto_db v2.0.0rc4 (the
# rc4 interop venv, tests/interop/env_rc4.sh), whose space root is of format 4: protoBaseST commits over it, so
# a transaction that read a multimap is validated against a concurrent change of it by a real commit (P4-56).
# They stay after Task 17 for their 'r2' (derived from 'r', sharing its records of k), which the rc6 seeds lack;
# precondition_sets.st now commits over the rc6 seeds too. Kept on rc4 as a legacy recorder (P4-92).
#
#   space/space.root, space/<segment>.seg   a file-storage space written by rc4's public API, the database 'db'
#                     holding, from two commits:
#                       'r'   a new RepeatedKeysDictionary, set_at("k", "r0")            (first commit)
#                       'm'   a new RepeatedKeysDictionary, set_at("k", 1)               (first commit)
#                       'r2'  r.set_at("j", "j0"), derived from 'r' as stored             (second commit):
#                             its records of k are r's records of k, the same stored CountedSet (one pointer);
#                             its records of j are new
#   SHA256SUMS        the SHA-256 of the space's files.
#
# Its bytes are deterministic: uuid.uuid4 and the commit clock (proto_db.transactions._utc_now, rc4's name too)
# are patched with the sequences of rc6's tests/conformance/generate.py (_Deterministic), seed 0x11100, so a
# second recording gives the same bytes. The lock file the storage keeps is not data and is not copied.
#
# Pinned below: the number of files and their SHA-256 digests. A second run records again and compares: the
# same bytes pass, different bytes fail and leave both copies; to replace the vendored files, move the
# directory aside by hand and update the pins. Nothing is removed. tests/unit/precondition_sets.st and
# tests/unit/linked_collections.st check the count and the SHA256SUMS before they open the space (on a copy:
# the vendored files are never written).
#
# Exit 77 without the interop venv. Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../interop/env_rc4.sh
source "$REPO/tests/interop/env_rc4.sh"
fail() { echo "fetch_rkd_v4_seeds: $*" >&2; exit 1; }
PINNED_FILES=2
PINNED_SUMS_SHA256=d6ea5d1379de3f716f7c4d92cbc1c8972916f9e9162d63ebc0c7d9ef11b82c0c

ROOT="${WORK:+$WORK/scratch}"
ROOT="${ROOT:-$HERE/out}"
mkdir -p "$ROOT" || fail "cannot create $ROOT"
STAGE="$(mktemp -d "$ROOT/rkd-v4-seeds.XXXXXX")" || fail "cannot create a work directory under $ROOT"

# The space, written by rc4 (the interop venv's interpreter, its proto_db on the path). Deterministic below is a
# hand copy of rc6 tests/conformance/generate.py _Deterministic, not the extracted module: it patches rc4's module
# names (proto_db's uuid4 and clock as rc4 imports them), which generate.py, written for rc6's, does not name.
(cd "$STAGE" && PYTHONDONTWRITEBYTECODE=1 "$PY" -c '
import datetime, sys, uuid
from unittest import mock
from proto_db import FileStorage, ObjectSpace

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

d = Deterministic(0x11100)
with mock.patch("uuid.uuid4", d.uuid4), mock.patch("proto_db.transactions._utc_now", d.now):
    space = ObjectSpace(FileStorage(sys.argv[1]))
    db = space.new_database("db")
    def seed(tr):
        tr.set_root_object("r", tr.new_repeated_keys_dictionary().set_at("k", "r0"))
        tr.set_root_object("m", tr.new_repeated_keys_dictionary().set_at("k", 1))
    db.run(seed)
    def derive(tr):
        tr.set_root_object("r2", tr.get_root_object("r").set_at("j", "j0"))
    db.run(derive)
    def check(tr):
        r, m, r2 = (tr.get_root_object(n) for n in ("r", "m", "r2"))
        assert type(r).__name__ == "RepeatedKeysDictionary"
        assert [r.get_at("k").count_of("r0"), m.get_at("k").count_of(1), r2.get_at("k").count_of("r0"),
                r2.get_at("j").count_of("j0"), r.has("j")] == [1, 1, 1, 1, False]
    db.run(check)
    space.close()
' "$STAGE/written") 2> "$STAGE/write.log" || { cat "$STAGE/write.log"; fail "rc4 could not write the space (left in $STAGE)"; }

mkdir -p "$STAGE/space" || fail "cannot create $STAGE/space"
cp -p "$STAGE/written/space.root" "$STAGE/written/"*.seg "$STAGE/space/" || fail "the written space has no space.root or segment"
files="$(cd "$STAGE/space" && ls | wc -l)"
[[ "$files" == "$PINNED_FILES" ]] || fail "the space holds $files files; pinned $PINNED_FILES (left in $STAGE)"
(cd "$STAGE" && find space -type f | LC_ALL=C sort | xargs sha256sum > SHA256SUMS) || fail "cannot write SHA256SUMS"
digest="$(sha256sum "$STAGE/SHA256SUMS" | cut -c1-64)"
[[ "$digest" == "$PINNED_SUMS_SHA256" ]] \
    || fail "SHA256SUMS digest $digest; pinned $PINNED_SUMS_SHA256 (left in $STAGE)"

DEST="$HERE/vectors-rkd-v4"
if [[ -e "$DEST" ]]; then
    cmp -s "$STAGE/SHA256SUMS" "$DEST/SHA256SUMS" || fail "$DEST/SHA256SUMS differs from a new recording (left in $STAGE); move it aside by hand to replace it"
    (cd "$DEST" && sha256sum --quiet -c SHA256SUMS) || fail "$DEST does not match its SHA256SUMS"
    echo "rkd v4 seeds: $files files (unchanged, recorded again in $STAGE)"
    exit 0
fi
mkdir -p "$DEST" && cp -pr "$STAGE/space" "$STAGE/SHA256SUMS" "$DEST/" || fail "cannot copy to $DEST"
(cd "$DEST" && sha256sum --quiet -c SHA256SUMS) || fail "the copy in $DEST does not match its SHA256SUMS"
echo "rkd v4 seeds: $files files"
