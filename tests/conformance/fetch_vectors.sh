#!/usr/bin/env bash
# Vendors ProtoBase's conformance vectors (plan call C8).
#
# Extracts tests/conformance/ of $PROTOBASE_REPO (default ../ProtoBase) at the tag v2.0.0rc4
# into this directory, keeping manifest.json, vectors.sha256, vectors/**, README.md and
# .gitattributes. The Python files (generate.py, test_conformance.py, test_regeneration.py,
# registry_fixture.py, model.py, typed.py, __init__.py) are not vendored. Refuses unless sha256sum of vectors.sha256 equals the pinned
# digest and every listed file matches, and no vector file is unlisted.
#
# An optional first argument selects the edition:
#   fetch_vectors.sh        v2.0.0rc4 into this directory (protocol 14, format-4 writes)
#   fetch_vectors.sh rc6    v2.0.0rc6 into rc6/ (formats 5 to 8, protocol 17), beside the rc4 copy:
#                           the rc6 files differ from rc4's, so the rc4 copy cannot be replaced.
#                           Also checks the ../ paths vectors.sha256 lists (../manifest.json,
#                           ../concurrency_scenarios.json, ../frozen/...), copies the
#                           concurrency scenarios, frozen/ and the *_model.json inputs of the
#                           canonical-form vectors (not listed by vectors.sha256: their SHA-256 is
#                           printed, and rc6_vectors_listed.st pins them).
set -euo pipefail

EDITION="${1:-rc4}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
case "$EDITION" in
  rc4) TAG="v2.0.0rc4"
       PINNED="37b286fd97df098769aee26c222f76d295bf747b1a02f9441e52bd54e1ca1695"
       DEST="$HERE" ;;
  rc6) TAG="v2.0.0rc6"
       PINNED="dbba65a25816e0da5a5b462f673868c5b36077fa052ccadaff0733cb28f357dd"
       DEST="$HERE/rc6" ;;
  *) echo "usage: fetch_vectors.sh [rc6]" >&2; exit 2 ;;
esac
SRC="${PROTOBASE_REPO:-$HERE/../../../ProtoBase}"

die() { echo "fetch_vectors: $*" >&2; exit 1; }

[[ -d "$SRC" ]] || die "ProtoBase repository not found: $SRC (set PROTOBASE_REPO)"
git -C "$SRC" rev-parse --verify --quiet "$TAG^{commit}" >/dev/null || die "tag $TAG not found in $SRC"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
git -C "$SRC" archive "$TAG" tests/conformance | tar -x -C "$STAGE"
CONF="$STAGE/tests/conformance"

actual="$(sha256sum "$CONF/vectors.sha256" | cut -d' ' -f1)"
[[ "$actual" == "$PINNED" ]] || die "vectors.sha256 digest is $actual, expected $PINNED"
(cd "$CONF/vectors" && sha256sum --quiet -c ../vectors.sha256) || die "a vector file does not match vectors.sha256"
if [[ "$EDITION" == rc6 ]]; then
  # every listed path, the ../ ones included, is read from CONF (paths are relative to vectors/)
  (cd "$CONF/vectors" && sha256sum --quiet -c ../vectors.sha256) || die "a listed file does not match vectors.sha256"
  listed="$(cut -c67- "$CONF/vectors.sha256" | grep -v '^\.\./' | sort)"
else
  listed="$(cut -c67- "$CONF/vectors.sha256" | grep -vx "../manifest.json" | sort)"
fi
present="$(cd "$CONF/vectors" && find . -type f | sed 's|^\./||' | sort)"
[[ "$listed" == "$present" ]] || die "vectors/ and vectors.sha256 list different files"

mkdir -p "$DEST"
rm -rf "$DEST/vectors"
cp -p "$CONF/manifest.json" "$CONF/vectors.sha256" "$CONF/README.md" "$CONF/.gitattributes" "$DEST/"
cp -rp "$CONF/vectors" "$DEST/vectors"
if [[ "$EDITION" == rc6 ]]; then
  rm -rf "$DEST/frozen"
  cp -p "$CONF/concurrency_scenarios.json" "$CONF"/*_model.json "$DEST/"
  cp -rp "$CONF/frozen" "$DEST/frozen"
  (cd "$CONF" && sha256sum *_model.json | sed 's/^/model digest: /')
fi
echo "digest ok ($(echo "$present" | wc -l) vector files)"
