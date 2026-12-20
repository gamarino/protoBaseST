#!/usr/bin/env bash
# The stored catalog Module items of the rc6 corpus, read by proto_db and by protoBaseST (plan phase 2, Task 9c;
# decision P2-16). py_rc6_corpus.py writes the corpus (every space proto_db v2.0.0rc6's own examples write, as
# rc6_corpus_dumps.sh and rc6_corpus_resolution.sh have it) into a fresh directory. For each space,
# py_rc6_module_items.py (proto_db: catalog.model.from_atoms(...)["modules"]) and _st_rc6_module_items.st
# (protoBaseST: PBCatalogItems moduleItemsIn:) read the newest version of every database whose roots hold
# __semanticCatalog, each item in PBNotation's JSON form, and the two are compared exactly, a map's pairs in key
# order (an item is a dict in Python and a Dictionary here: neither order is part of the value). A database's
# answer is {"modules": ...} or {"refused": {error, text}}, the refusal compared by its class and whole text. No
# rule lets anything through: proto_db also runs check_model, which protoBaseST does not (P2-16), so a corpus
# catalog check_model refused would fail here.
# The spaces are read PBST_RC6_JOBS at a time (default 4). Prints 'NOTE: N databases, M module items' and
# 'NOTE: R refused catalogs', checks that the catalog vector space (vectors/catalog/space) was compared with its
# three modules and that the comparison fails a tampered item, and exits 1 on the first difference in corpus
# order, naming the space, the database and the module. Needs the rc6 venv (env_rc6.sh): exit 77 without it.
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

# One space path per line, in corpus order (an empty space is not read).
"$PY" -c '
import json, sys
for e in json.load(open(sys.argv[1])):
    if not e.get("empty"):
        print(e["space"])
' "$TMP/corpus/corpus.json" > "$TMP/spaces.txt" || fail "corpus.json is not readable"
[[ -s "$TMP/spaces.txt" ]] || fail "the corpus holds no space"

# The comparison of two answers (py.json st.json): exit 1 and a 'DIFFERENCE: ' line on the first difference;
# otherwise prints 'counts: <databases> <module items> <refused catalogs>'.
cat > "$TMP/compare.py" <<'PY'
import json, sys

def norm(value):
    if isinstance(value, dict):
        if list(value) == ["map"] and isinstance(value["map"], list):
            pairs = [[norm(k), norm(v)] for k, v in value["map"]]
            return {"map": sorted(pairs, key=lambda pair: json.dumps(pair[0], sort_keys=True))}
        return {k: norm(v) for k, v in value.items()}
    if isinstance(value, list):
        return [norm(v) for v in value]
    return value

def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)["databases"]

py, st = load(sys.argv[1]), load(sys.argv[2])
space = sys.argv[3] if len(sys.argv) > 3 else "?"
if sorted(py) != sorted(st):
    print(f"DIFFERENCE: {space}: the databases with a catalog: proto_db {sorted(py)}, protoBaseST {sorted(st)}")
    sys.exit(1)
items = refused = 0
for db in sorted(py):
    p, s = py[db]["stored"], st[db]["stored"]
    if sorted(p) not in (["modules"], ["refused"]) or sorted(s) not in (["modules"], ["refused"]):
        print(f"DIFFERENCE: {space}: database {db!r}: a stored answer is neither modules nor refused")
        sys.exit(1)
    if "refused" in p or "refused" in s:
        if p != s:
            print(f"DIFFERENCE: {space}: database {db!r}: proto_db {p}, protoBaseST {s}")
            sys.exit(1)
        refused += 1
        continue
    p, s = p["modules"], s["modules"]
    if sorted(p) != sorted(s):
        print(f"DIFFERENCE: {space}: database {db!r}: the modules: proto_db {sorted(p)}, protoBaseST {sorted(s)}")
        sys.exit(1)
    for name in sorted(p):
        if norm(p[name]) != norm(s[name]):
            print(f"DIFFERENCE: {space}: database {db!r}: module {name!r}:\n  proto_db    {json.dumps(norm(p[name]), sort_keys=True)}\n"
                  f"  protoBaseST {json.dumps(norm(s[name]), sort_keys=True)}")
            sys.exit(1)
        items += 1
print(f"counts: {len(py)} {items} {refused}")
PY

# One space: both answers and their comparison; writes out/<space>/status ("ok" or the failure) and the logs.
read_one() {
    local space="$1" out="$TMP/out/$1"
    mkdir -p "$out"
    if ! "$PY" "$HERE/py_rc6_module_items.py" "$TMP/corpus/$space" "$out/py.json" > "$out/py.log" 2>&1; then
        echo "proto_db's read failed" > "$out/status"; return 1
    fi
    if ! "$PROTOST" "$HERE/_st_rc6_module_items.st" "$TMP/corpus/$space" "$out/st.json" > "$out/st.log" 2>&1; then
        echo "protoBaseST's read failed" > "$out/status"; return 1
    fi
    if [[ "$(cat "$out/st.log")" != "st rc6 module items ok" ]]; then
        echo "_st_rc6_module_items.st printed more" > "$out/status"; return 1
    fi
    if ! python3 -I "$TMP/compare.py" "$out/py.json" "$out/st.json" "$space" > "$out/compare.log" 2>&1; then
        echo "proto_db's and protoBaseST's items differ" > "$out/status"; return 1
    fi
    echo ok > "$out/status"
}
export -f read_one
export TMP HERE PY

xargs -d '\n' -P "${PBST_RC6_JOBS:-4}" -I{} bash -c 'read_one "$1"' _ {} < "$TMP/spaces.txt"

databases=0; items=0; refused=0
while IFS= read -r space; do
    out="$TMP/out/$space"
    status="$(cat "$out/status" 2>/dev/null || echo "not read")"
    if [[ "$status" != ok ]]; then
        for log in py.log st.log compare.log; do
            [[ -s "$out/$log" ]] && { echo "--- $log"; cat "$out/$log"; }
        done
        fail "$space: $status"
    fi
    read -r d m r <<< "$(sed -n 's/^counts: //p' "$out/compare.log")"
    databases=$((databases + d)); items=$((items + m)); refused=$((refused + r))
done < "$TMP/spaces.txt"

# The catalog vector space was compared in full: one database, its three modules.
vec="$TMP/out/vectors/catalog/space"
[[ "$(sed -n 's/^counts: //p' "$vec/compare.log" 2>/dev/null)" == "1 3 0" ]] \
    || fail "vectors/catalog/space was not compared with its three modules ($(cat "$vec/compare.log" 2>/dev/null))"

# The comparison lets nothing else through: a tampered item of the vector space must fail it.
python3 -I - "$vec/st.json" "$TMP/st-tampered.json" <<'TAMPER' || fail "could not write the tampered answer"
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    st = json.load(f)
item = st["databases"]["db"]["stored"]["modules"]["base"]
item["map"] = [pair for pair in item["map"] if pair[0] != {"str": "version"}] + [[{"str": "version"}, {"str": "2"}]]
with open(sys.argv[2], "w", encoding="utf-8") as f:
    json.dump(st, f)
TAMPER
if python3 -I "$TMP/compare.py" "$vec/py.json" "$TMP/st-tampered.json" > "$TMP/tamper.log" 2>&1; then
    fail "the comparison let a tampered item compare equal"
fi
grep -q '^DIFFERENCE: ' "$TMP/tamper.log" || { cat "$TMP/tamper.log"; fail "the comparison failed a tampered item without naming a difference"; }

echo "NOTE: $databases databases, $items module items"
echo "NOTE: $refused refused catalogs"
echo "rc6 corpus module items compared ($(wc -l < "$TMP/spaces.txt") spaces)"
