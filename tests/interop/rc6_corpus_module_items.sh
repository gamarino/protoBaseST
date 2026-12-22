#!/usr/bin/env bash
# The catalog Module items of the rc6 corpus, stored and from code, read by proto_db and by protoBaseST (plan phase
# 2, Tasks 9c and 9d; decisions P2-15 and P2-16). py_rc6_corpus.py writes the corpus (every space proto_db
# v2.0.0rc6's own examples write, as rc6_corpus_dumps.sh and rc6_corpus_resolution.sh have it) into a fresh
# directory. For each space, py_rc6_module_items.py (proto_db) and _st_rc6_module_items.st (protoBaseST) read the
# newest version of every database whose roots hold __semanticCatalog or that lists modules (both state the
# format):
#   stored     the stored items (proto_db: catalog.model.from_atoms(...)["modules"]; protoBaseST: PBCatalogItems
#              moduleItemsIn:), only with a catalog;
#   code       the items of the code modules (proto_db: compose.module_contributions; protoBaseST: PBCatalogItems
#              moduleItem:in:) of the version's list over the snapshot's registry, or, for a version that lists
#              none, of the catalog's module_set over a registry built from it (code_from 'listed' or 'catalog');
#   matches    for each stored module, whether the stored item less its install markers equals the code item,
#              both plain (store.py:568-571).
# Each item is in PBNotation's JSON form, and the two answers are compared exactly, a map's pairs in key order (an
# item is a dict in Python and a Dictionary here: neither order is part of the value). A refusal is compared by
# its class and whole text, with one named rule: MISSING_MODULE (compare_resolution.py's, the same function): a
# code answer refused because the version lists a module that is 'none' in rc6_corpus_modules.tsv is proto_db's
# import refusal on one side and protoBaseST's P2-3 refusal on the other, naming the same database and module.
# Since Task 11 the erp_* modules, and since Task 12 the acme_* modules, have Smalltalk versions and their code
# items are compared; since phase 3 Task 22 so are those of library_model and erp_priced, whose rc6 texts proto_db's
# side imports (py_rc6_chapter_modules.py) and whose test fixtures protoBaseST's side loads (tests/fixtures/modules). proto_db also runs check_model, which protoBaseST does not (P2-16), so a corpus catalog
# check_model refused would fail here.
# The spaces are read PBST_RC6_JOBS at a time (default 4). Prints 'NOTE: N databases, M stored module items',
# 'NOTE: R refused catalogs', 'NOTE: C code module items (T stored items match their code, F do not), K code answers
# refused (MISSING_MODULE)', and checks: the catalog vector space (vectors/catalog/space) was compared with its three
# modules, stored and from code ('catalog'), each stored item matching its code; every module the TSV gives a
# Smalltalk version has a code item compared somewhere in the corpus; the comparison fails a tampered stored item
# and a tampered code item; and rc6_catalog_fixture.py is proto_db's tests/conformance/catalog_fixture.py at the
# tag (when the protoBase checkout is there: PROTOBASE_REPO, default ../ProtoBase; otherwise a NOTE says so, and
# py_rc6_module_items.py's SHA-256 pin still holds it). Exits 1 on the first difference in corpus order, naming the
# space, the database and the module. Needs the rc6 venv (env_rc6.sh): exit 77 without it. Wall time: about the
# resolution harness's, well under the runner's 600 s.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
PY="$PY_RC6"
# examples/tutorial holds the erp_* modules, importable by their names as the corpus runs them (Task 11: they
# have Smalltalk versions; the 'none' modules stay refused by the scripts' import finder).
# examples/model holds erp_python_rule (phase 3, Task 7), whose Smalltalk version is examples/model/_erp_python_rule.st.
export PYTHONPATH="$PYTHONPATH_RC6:$HERE/.venv-rc6/protobase/examples/tutorial:$REPO/examples/model"
export STPATH="$REPO/src:$REPO/tests/conformance:$REPO/examples/model:$REPO/tests/fixtures/modules${STPATH:+:$STPATH}"
TSV="$HERE/rc6_corpus_modules.tsv"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }
# library_model and erp_priced, the two modules rc6's chapter scripts declare inside the script, written from their
# rc6 texts (py_rc6_chapter_modules.py) into a directory on proto_db's PYTHONPATH: both sides hold them (plan phase 3,
# Task 22; protoBaseST loads their test fixtures, tests/fixtures/modules, gate answer Q4, decision P3-30).
mkdir "$TMP/chapter-modules" && "$PY" -I "$HERE/py_rc6_chapter_modules.py" "$HERE/.venv-rc6/protobase" "$TMP/chapter-modules" \
    > "$TMP/chapter-modules.log" 2>&1 || { cat "$TMP/chapter-modules.log"; fail "could not write the chapter modules"; }
export PYTHONPATH="$PYTHONPATH:$TMP/chapter-modules"

# The vendored catalog fixture is proto_db's at the tag.
PB="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
if git -C "$PB" rev-parse -q --verify 'v2.0.0rc6^{commit}' > /dev/null 2>&1; then
    git -C "$PB" show v2.0.0rc6:tests/conformance/catalog_fixture.py > "$TMP/catalog_fixture.py" \
        || fail "could not read catalog_fixture.py at v2.0.0rc6 from $PB"
    cmp -s "$TMP/catalog_fixture.py" "$HERE/rc6_catalog_fixture.py" \
        || fail "rc6_catalog_fixture.py is not proto_db's tests/conformance/catalog_fixture.py at v2.0.0rc6"
else
    echo "NOTE: no protoBase checkout with v2.0.0rc6 at $PB: rc6_catalog_fixture.py is held by its SHA-256 pin only"
fi

"$PY" "$HERE/py_rc6_corpus.py" "$TMP/corpus" > "$TMP/corpus.log" 2>&1 \
    || { cat "$TMP/corpus.log"; fail "py_rc6_corpus.py could not write the corpus"; }

# One "space<TAB>mapping (JSON)" line per space, in corpus order (an empty space is not read).
"$PY" -c '
import json, sys
for e in json.load(open(sys.argv[1])):
    if not e.get("empty"):
        print(e["space"] + "\t" + json.dumps(e["mapping"], sort_keys=True))
' "$TMP/corpus/corpus.json" > "$TMP/spaces.txt" || fail "corpus.json is not readable"
[[ -s "$TMP/spaces.txt" ]] || fail "the corpus holds no space"

# The comparison of two answers (py.json st.json [space] [modules.tsv]): exit 1 and a 'DIFFERENCE: ' line on the
# first difference; otherwise prints 'counts: <databases> <stored items> <refused catalogs> <code items>
# <code refusals under MISSING_MODULE> <stored items matching their code> <stored items not matching>' and
# 'code: <module>...' (the modules with a code item compared).
cat > "$TMP/compare.py" <<PY
import json, sys
sys.path.insert(0, "$HERE")
from compare_resolution import missing_module, read_modules
PY
cat >> "$TMP/compare.py" <<'PY'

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

class Difference(Exception):
    pass

def answers(p, s, where, what):
    """Compares two answers ({"modules": ...} or {"refused": ...}); returns the number of items compared."""
    if sorted(p) not in (["modules"], ["refused"]) or sorted(s) not in (["modules"], ["refused"]):
        raise Difference(f"{where}: a {what} answer is neither modules nor refused")
    if "refused" in p or "refused" in s:
        if p != s:
            raise Difference(f"{where}: {what}: proto_db {p}, protoBaseST {s}")
        return 0
    p, s = p["modules"], s["modules"]
    if sorted(p) != sorted(s):
        raise Difference(f"{where}: the {what} modules: proto_db {sorted(p)}, protoBaseST {sorted(s)}")
    for name in sorted(p):
        if norm(p[name]) != norm(s[name]):
            raise Difference(f"{where}: {what} module {name!r}:\n  proto_db    {json.dumps(norm(p[name]), sort_keys=True)}\n"
                             f"  protoBaseST {json.dumps(norm(s[name]), sort_keys=True)}")
    return len(p)

py, st = load(sys.argv[1]), load(sys.argv[2])
space = sys.argv[3] if len(sys.argv) > 3 else "?"
modules = read_modules(sys.argv[4]) if len(sys.argv) > 4 else {}
counts = [0] * 7
coded = set()
try:
    if sorted(py) != sorted(st):
        raise Difference(f"{space}: the databases read: proto_db {sorted(py)}, protoBaseST {sorted(st)}")
    for db in sorted(py):
        p, s = py[db], st[db]
        where = f"{space}: database {db!r}"
        if sorted(p) != sorted(s):
            raise Difference(f"{where}: the parts: proto_db {sorted(p)}, protoBaseST {sorted(s)}")
        counts[0] += 1
        if "stored" in p:
            n = answers(p["stored"], s["stored"], where, "stored")
            counts[1] += n
            counts[2] += "refused" in p["stored"]
        if "code" in p:
            if p["code_from"] != s["code_from"]:
                raise Difference(f"{where}: the code is read from {p['code_from']} in proto_db, {s['code_from']} in protoBaseST")
            pc, sc = p["code"], s["code"]
            if "refused" in pc and "refused" in sc and pc != sc \
                    and missing_module(db, pc["refused"], sc["refused"], modules) is not None:
                counts[4] += 1
            else:
                counts[3] += answers(pc, sc, where, "code")
                if "modules" in pc:
                    coded.update(pc["modules"])
        if "matches" in p:
            if p["matches"] != s["matches"]:
                raise Difference(f"{where}: matches: proto_db {p['matches']}, protoBaseST {s['matches']}")
            counts[5] += sum(1 for v in p["matches"].values() if v)
            counts[6] += sum(1 for v in p["matches"].values() if not v)
except Difference as e:
    print(f"DIFFERENCE: {e}")
    sys.exit(1)
print("counts: " + " ".join(str(n) for n in counts))
print("code: " + " ".join(sorted(coded)))
PY

# One space: both answers and their comparison; writes out/<space>/status ("ok" or the failure) and the logs.
read_one() {
    local space mapping out
    IFS=$'\t' read -r space mapping <<< "$1"
    out="$TMP/out/$space"
    mkdir -p "$out"
    if ! "$PY" "$HERE/py_rc6_module_items.py" "$TMP/corpus/$space" "$mapping" "$TSV" "$out/py.json" > "$out/py.log" 2>&1; then
        echo "proto_db's read failed" > "$out/status"; return 1
    fi
    if ! "$PROTOST" "$HERE/_st_rc6_module_items.st" "$TMP/corpus/$space" "$out/st.json" > "$out/st.log" 2>&1; then
        echo "protoBaseST's read failed" > "$out/status"; return 1
    fi
    if [[ "$(cat "$out/st.log")" != "st rc6 module items ok" ]]; then
        echo "_st_rc6_module_items.st printed more" > "$out/status"; return 1
    fi
    if ! python3 -I "$TMP/compare.py" "$out/py.json" "$out/st.json" "$space" "$TSV" > "$out/compare.log" 2>&1; then
        echo "proto_db's and protoBaseST's items differ" > "$out/status"; return 1
    fi
    echo ok > "$out/status"
}
export -f read_one
export TMP HERE PY TSV

xargs -d '\n' -P "${PBST_RC6_JOBS:-4}" -I{} bash -c 'read_one "$1"' _ {} < "$TMP/spaces.txt"

databases=0; items=0; refused=0; code=0; coderefused=0; match=0; nomatch=0
: > "$TMP/coded.txt"
while IFS=$'\t' read -r space _; do
    out="$TMP/out/$space"
    status="$(cat "$out/status" 2>/dev/null || echo "not read")"
    if [[ "$status" != ok ]]; then
        for log in py.log st.log compare.log; do
            [[ -s "$out/$log" ]] && { echo "--- $log"; cat "$out/$log"; }
        done
        fail "$space: $status"
    fi
    read -r d m r c k t f <<< "$(sed -n 's/^counts: //p' "$out/compare.log")"
    databases=$((databases + d)); items=$((items + m)); refused=$((refused + r)); code=$((code + c))
    coderefused=$((coderefused + k)); match=$((match + t)); nomatch=$((nomatch + f))
    sed -n 's/^code: //p' "$out/compare.log" | tr ' ' '\n' | sed '/^$/d' >> "$TMP/coded.txt"
done < "$TMP/spaces.txt"

# The catalog vector space was compared in full: one database, its three modules stored and from code, each
# stored item matching its code.
vec="$TMP/out/vectors/catalog/space"
[[ "$(sed -n 's/^counts: //p' "$vec/compare.log" 2>/dev/null)" == "1 3 0 3 0 3 0" ]] \
    || fail "vectors/catalog/space was not compared with its three modules, stored and from code ($(cat "$vec/compare.log" 2>/dev/null))"
grep -q '"code_from": "catalog"' "$vec/py.json" || fail "vectors/catalog/space's code was not read from its catalog"

# Every module the TSV gives a Smalltalk version has a code item compared somewhere in the corpus (the guard
# against a stale row; rc6_corpus_resolution.sh relies on it and does not repeat it).
uncoded="$(awk -F'\t' '$2 ~ /^smalltalk / {print $1}' "$TSV" | sort | comm -23 - <(sort -u "$TMP/coded.txt"))"
[[ -z "$uncoded" ]] || fail "modules with a Smalltalk version whose code item no space compares: $(echo $uncoded)"
echo "NOTE: code items compared, by module: $(sort -u "$TMP/coded.txt" | tr '\n' ' ')"
# The model track's python-rule database (phase 3, Task 7; decision P3-11): erp_python_rule's stored item, as rc6
# installed it, and its code item from the Smalltalk version are both compared (counts as above).
rule="$TMP/out/model/python_rule/space/compare.log"
[[ -f "$rule" ]] || fail "model/python_rule/space was not compared"
grep -qE '^code: (.* )?erp_python_rule( |$)' "$rule" || fail "model/python_rule/space compared no code item of erp_python_rule"
read -r _ rule_stored _ _ _ rule_match rule_nomatch <<< "$(sed -n 's/^counts: //p' "$rule")"
[[ "$rule_stored" -gt 0 && "$rule_nomatch" == 0 && "$rule_match" == "$rule_stored" ]] \
    || fail "model/python_rule/space: not every stored item matches its code ($(sed -n 's/^counts: //p' "$rule"))"
echo "NOTE: model/python_rule/space: $(sed -n 's/^counts: /counts /p; s/^code: /code /p' "$rule" | tr '\n' ' ')"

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
python3 -I - "$vec/st.json" "$TMP/st-tampered-code.json" <<'TAMPER' || fail "could not write the tampered code answer"
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    st = json.load(f)
item = st["databases"]["db"]["code"]["modules"]["conformance.catalog_sales"]
item["map"] = [pair for pair in item["map"] if pair[0] != {"str": "depends"}]
with open(sys.argv[2], "w", encoding="utf-8") as f:
    json.dump(st, f)
TAMPER
for tampered in st-tampered st-tampered-code; do
    if python3 -I "$TMP/compare.py" "$vec/py.json" "$TMP/$tampered.json" vectors/catalog/space "$TSV" > "$TMP/tamper.log" 2>&1; then
        fail "the comparison let a tampered item compare equal ($tampered)"
    fi
    grep -q '^DIFFERENCE: ' "$TMP/tamper.log" || { cat "$TMP/tamper.log"; fail "the comparison failed a tampered item without naming a difference ($tampered)"; }
done

echo "NOTE: $databases databases, $items stored module items"
echo "NOTE: $refused refused catalogs"
echo "NOTE: $code code module items ($match stored items match their code, $nomatch do not), $coderefused code answers refused (MISSING_MODULE)"
echo "rc6 corpus module items compared ($(wc -l < "$TMP/spaces.txt") spaces)"
