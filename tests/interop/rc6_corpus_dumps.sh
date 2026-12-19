#!/usr/bin/env bash
# The rc6 read corpus (design spec 6, phase 1 task 11): every space proto_db v2.0.0rc6's own examples write
# dumps identically from proto_db and from protoBaseST. py_rc6_corpus.py writes the corpus (the rc6 conformance
# spaces, the kit databases, examples/model/build_erp.py's database and the spaces of every chapter script of
# examples/tutorial, its queries/ and its semantic/ chapters, as rc6_corpus_scripts.tsv lists them). For each
# space, py_rc6_dump.py (proto_db's verifier: any FAILED line fails) and _st_rc6_dump.st (PBNotation
# dumpSpace:to:, read only: the SHA-256 of every file of the space is the same before and after) dump it, and
# compare_dumps.py --exact compares the two; the legacy space's deliberate differences are named rules (below).
# The verifier validates the collections of the current versions only (py_rc6_dump.py, decision CC14: the default
# run fits the runner's 600 s); PBST_RC6_CORPUS_FULL=1 validates those of every version (about 20 minutes more).
# The spaces are dumped PBST_RC6_JOBS at a time (default 4: a protoST dump of the largest takes about 1 GB).
# Prints one NOTE line per group with its space count and one on the validation; exits 1 on the first difference
# in corpus order, naming the space. Needs the rc6 venv (env_rc6.sh): exit 77 without it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
PY="$PY_RC6"
export PYTHONPATH="$PYTHONPATH_RC6"
export STPATH="$REPO/src${STPATH:+:$STPATH}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

"$PY" "$HERE/py_rc6_corpus.py" "$TMP/corpus" > "$TMP/corpus.log" 2>&1 \
    || { cat "$TMP/corpus.log"; fail "py_rc6_corpus.py could not write the corpus"; }
grep '^py_rc6_corpus: NOTE' "$TMP/corpus.log"

# The deliberate differences, by space, each a named rule (docs/deviations.md, 'The rc6 read corpus'): the
# legacy conformance space holds collections format 3 misfiled (proto_db's verifier reports them) and format-3
# zone datetimes, which protoBaseST does not describe (design 4.3). No other space has an allowance.
declare -A PY_ALLOW=([vectors/legacy]="--allow FORMAT3_MISFILED")
declare -A ST_ALLOW=([vectors/legacy]="FORMAT3_ZONE_DATETIME")
declare -A CMP_ALLOW=([vectors/legacy]="--allow FORMAT3_ZONE_DATETIME")
HISTORY=""
[[ "${PBST_RC6_CORPUS_FULL:-}" == 1 ]] && HISTORY="--validate-history"

# The spaces to dump, one "group<TAB>space<TAB>py_rc6_dump arguments<TAB>_st_rc6_dump arguments<TAB>compare_dumps
# arguments" line each, in corpus order (an empty space is not dumped).
"$PY" -c '
import json, sys
for e in json.load(open(sys.argv[1])):
    if not e.get("empty"):
        extractors = " ".join(f"--extractor {n}={v}" for n, v in sorted(e.get("extractors", {}).items()))
        print(e["group"] + "\t" + e["space"] + "\t" + extractors)
' "$TMP/corpus/corpus.json" > "$TMP/listed.tsv" || fail "corpus.json is not readable"
[[ -s "$TMP/listed.tsv" ]] || fail "the corpus holds no space"
while IFS=$'\t' read -r group space extractors; do
    printf '%s\t%s\t%s\t%s\t%s\n' "$group" "$space" "$extractors ${PY_ALLOW[$space]:-} $HISTORY" \
        "${ST_ALLOW[$space]:-}" "${CMP_ALLOW[$space]:-}"
done < "$TMP/listed.tsv" > "$TMP/spaces.tsv"

# One space: both dumps and their comparison; writes dumps/<space>/status ("ok" or the failure) and the logs.
dump_one() {
    local group space py_args st_args cmp_args dir out before
    IFS=$'\t' read -r group space py_args st_args cmp_args <<< "$1"
    dir="$TMP/corpus/$space"
    out="$TMP/dumps/$space"
    mkdir -p "$out"
    # shellcheck disable=SC2086 # the arguments are words
    if ! "$PY" "$HERE/py_rc6_dump.py" "$dir" "$out/py.json" $py_args > "$out/py.log" 2>&1; then
        echo "proto_db's verifier failed" > "$out/status"; return 1
    fi
    before="$(digest "$dir")"
    # shellcheck disable=SC2086
    if ! "$PROTOST" "$HERE/_st_rc6_dump.st" "$dir" "$out/st.json" $st_args > "$out/st.log" 2>&1; then
        echo "protoBaseST could not dump the space" > "$out/status"; return 1
    fi
    if [[ "$(cat "$out/st.log")" != "st rc6 dump ok" ]]; then
        echo "_st_rc6_dump.st printed more" > "$out/status"; return 1
    fi
    if [[ "$(digest "$dir")" != "$before" ]]; then
        echo "protoBaseST changed the space's files" > "$out/status"; return 1
    fi
    # shellcheck disable=SC2086
    if ! "$PY" "$HERE/compare_dumps.py" "$out/py.json" "$out/st.json" --exact $cmp_args > "$out/compare.log" 2>&1; then
        echo "proto_db's and protoBaseST's dumps differ" > "$out/status"; return 1
    fi
    echo ok > "$out/status"
}
digest() { (cd "$1" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum); }
export -f dump_one digest
export TMP HERE PY

xargs -d '\n' -P "${PBST_RC6_JOBS:-4}" -I{} bash -c 'dump_one "$1"' _ {} < "$TMP/spaces.tsv"

n=0
while IFS=$'\t' read -r group space _; do
    out="$TMP/dumps/$space"
    status="$(cat "$out/status" 2>/dev/null || echo "not dumped")"
    if [[ "$status" != ok ]]; then
        for log in py.log st.log compare.log; do
            [[ -s "$out/$log" ]] && { echo "--- $log"; cat "$out/$log"; }
        done
        fail "$space: $status"
    fi
    n=$((n + 1))
done < "$TMP/spaces.tsv"

cut -f1 "$TMP/spaces.tsv" | uniq -c | while read -r count group; do
    if [[ "$count" == 1 ]]; then echo "NOTE: $group: 1 space"; else echo "NOTE: $group: $count spaces"; fi
done
find "$TMP/dumps" -name py.log -exec cat {} + | "$PY" -c '
import re, sys
current = older = every = 0
for line in sys.stdin:
    m = re.match(r"py_rc6_dump: validated (\d+) collections of current versions, (\d+) of older", line)
    if m:
        current, older = current + int(m.group(1)), older + int(m.group(2))
    m = re.match(r"py_rc6_dump: validated (\d+) collections, every version", line)
    if m:
        every += int(m.group(1))
if every:
    print(f"NOTE: the verifier validated {every} collections, of every version (PBST_RC6_CORPUS_FULL=1)")
else:
    print(f"NOTE: the verifier validated the {current} collections of current versions, not the {older} of older "
          "versions (PBST_RC6_CORPUS_FULL=1 validates them)")
'
echo "rc6 corpus dumps identical ($n spaces)"
