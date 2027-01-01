#!/usr/bin/env bash
# The BASE-vs-HEAD differential of the values work (Task 13c, decisions V-30 and V-33; in tests/ since Task 13c fix
# round 1). _schema_readers_dump.st asks every reader of the verified catalog model and of the schema's parts (the
# element maps, the end indexes and keyed ends, the subtypes, aggregates, single ends, invariants, operands and keyed
# relationship ends, the retirements, the JSON and text writers) over the ERP and kit catalogs, before and after
# four migrations and in a pending install, plus 400 seeded questions each, and renders each answer without its
# classes. The answers recorded at BASE 0a874a8 (schema_readers_base.txt.gz, the same program run over BASE's src
# and normalized by _schema_readers_normalize.py) are compared with HEAD's: the difference must be exactly
# schema_readers_expected.diff, the printString of the value forms themselves in the predicate section (a
# PBValueItemMap and a ValueSequence name their class where a PBItemMap, a Dictionary and an Array did).
#
# To re-record after a deliberate change of an answer, run the dump over BASE's src
# (git archive 0a874a8 src | tar -x -C <dir>; STPATH=<dir>/src:tests/unit protost _schema_readers_dump.st <work>),
# normalize it, and gzip it here; say why in the commit.
# Usage: schema_readers_differential.sh         (about 3 minutes)
# The work directory is a new mktemp -d under $WORK/scratch when WORK is set, else under ../interop/out; it is left
# in place.
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
protost="${PROTOST:-protost}"
scratch="${WORK:+$WORK/scratch}"
scratch="${scratch:-$here/../interop/out}"
mkdir -p "$scratch"
work="$(mktemp -d "$scratch/schema-readers.XXXXXX")"
(cd "$here" && STPATH="$repo/src:$here" "$protost" _schema_readers_dump.st "$work" > "$work/head.txt" 2> "$work/head.err") || {
    echo "FAIL: the dump did not run: $(head -c 2000 "$work/head.err")"; exit 1; }
[[ -s "$work/head.txt" ]] || { echo "FAIL: the dump answered nothing"; exit 1; }
python3 "$here/_schema_readers_normalize.py" "$work/head.txt" > "$work/head.n.txt" || { echo "FAIL: normalize"; exit 1; }
gzip -dc "$here/schema_readers_base.txt.gz" > "$work/base.n.txt" || { echo "FAIL: cannot read the recorded answers"; exit 1; }
diff "$work/base.n.txt" "$work/head.n.txt" > "$work/diff.txt"
if cmp -s "$work/diff.txt" "$here/schema_readers_expected.diff"; then
    echo "NOTE: $(wc -l < "$work/base.n.txt") answers compared with BASE 0a874a8; only the expected $(grep -c '^<' "$here/schema_readers_expected.diff") differ"
    echo "ok 1"
    exit 0
fi
echo "FAIL: the answers differ from BASE 0a874a8 other than expected (work: $work)"
diff "$here/schema_readers_expected.diff" "$work/diff.txt" | head -40
exit 1
