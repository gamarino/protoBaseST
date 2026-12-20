#!/usr/bin/env bash
# Hand-built semantic catalogs read by proto_db v2.0.0rc6 and by protoBaseST (plan phase 2, Task 9c, fix round 1;
# decision P2-16). py_rc6_catalog_items.py builds each case's catalog in rc6, in memory, and records what
# from_atoms reads before check_model: the modules (each item described by proto_db.tools.notation) or the
# refusal; for every refusal it checks that from_atoms itself raises the same text. _st_rc6_catalog_items.st
# builds the same catalogs from the recorded trees and answers with PBCatalogItems moduleItemsOf:. The answers
# are compared exactly, a map's pairs in key order (an item is a dict in Python and a Dictionary here). The cases
# are the malformed records and defaults of tests/unit/catalog_module_items.st and one malformed case of each
# other part of the catalog (module_set, entities, code_entities, the enumerations, ext) with the order cases;
# every refusal text rc6 gives must also appear in catalog_module_items.st, so the unit test's hard-coded texts
# are rc6's. Prints 'NOTE: N cases (R refused, M answered)'. Needs the rc6 venv (env_rc6.sh): exit 77 without it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export STPATH="$REPO/src${STPATH:+:$STPATH}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/py_rc6_catalog_items.py" "$TMP/py.json" > "$TMP/py.log" 2>&1 \
    || { cat "$TMP/py.log"; fail "py_rc6_catalog_items.py failed"; }
"$PROTOST" "$HERE/_st_rc6_catalog_items.st" "$TMP/py.json" "$TMP/st.json" > "$TMP/st.log" 2>&1 \
    || { cat "$TMP/st.log"; fail "_st_rc6_catalog_items.st failed"; }
[[ "$(cat "$TMP/st.log")" == "st rc6 catalog items ok" ]] || { cat "$TMP/st.log"; fail "_st_rc6_catalog_items.st printed more"; }

# The comparison of two answers (py.json st.json unit-test): exit 1 and a 'DIFFERENCE: ' or 'FAIL: ' line on the
# first difference; otherwise the NOTE line.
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

with open(sys.argv[1], encoding="utf-8") as f:
    py = json.load(f)["cases"]
with open(sys.argv[2], encoding="utf-8") as f:
    st = json.load(f)["cases"]
with open(sys.argv[3], encoding="utf-8") as f:
    unit = f.read()
if [c["name"] for c in py] != [c["name"] for c in st]:
    print("FAIL: the two sides answered different cases")
    sys.exit(1)
prefix = "Malformed semantic catalog record "
refused = 0
for p, s in zip(py, st):
    if norm(p["answer"]) != norm(s["answer"]):
        print(f"DIFFERENCE: {p['name']}:\n  proto_db    {json.dumps(norm(p['answer']), sort_keys=True)}\n"
              f"  protoBaseST {json.dumps(norm(s['answer']), sort_keys=True)}")
        sys.exit(1)
    if "refused" in p["answer"]:
        refused += 1
        text = p["answer"]["refused"]["text"]
        if not text.startswith(prefix) or "'" + text[len(prefix):].replace("'", "''") + "'" not in unit:
            print(f"FAIL: rc6's text for {p['name']!r} is not in catalog_module_items.st: {text}")
            sys.exit(1)
print(f"NOTE: {len(py)} cases ({refused} refused, {len(py) - refused} answered)")
PY
UNIT="$REPO/tests/unit/catalog_module_items.st"
python3 -I "$TMP/compare.py" "$TMP/py.json" "$TMP/st.json" "$UNIT" > "$TMP/compare.log" 2>&1 \
    || { cat "$TMP/compare.log"; fail "proto_db's and protoBaseST's answers differ"; }

# The comparison lets nothing else through: a refusal text and an answered item, each tampered, must fail it.
python3 -I - "$TMP/st.json" "$TMP" <<'TAMPER' || fail "could not write the tampered answers"
import json, os, sys
with open(sys.argv[1], encoding="utf-8") as f:
    st = json.load(f)
refused = next(c for c in st["cases"] if "refused" in c["answer"])
refused["answer"]["refused"]["text"] += "."
with open(os.path.join(sys.argv[2], "st-text.json"), "w", encoding="utf-8") as f:
    json.dump(st, f)
with open(sys.argv[1], encoding="utf-8") as f:
    st = json.load(f)
answered = next(c for c in st["cases"] if "modules" in c["answer"])
answered["answer"]["modules"]["m"]["map"].append([{"str": "zz"}, {"int": "1"}])
with open(os.path.join(sys.argv[2], "st-item.json"), "w", encoding="utf-8") as f:
    json.dump(st, f)
TAMPER
for tampered in st-text st-item; do
    if python3 -I "$TMP/compare.py" "$TMP/py.json" "$TMP/$tampered.json" "$UNIT" > "$TMP/tamper.log" 2>&1; then
        fail "the comparison let a tampered answer ($tampered) compare equal"
    fi
    grep -q '^DIFFERENCE: ' "$TMP/tamper.log" || { cat "$TMP/tamper.log"; fail "the comparison failed $tampered without naming a difference"; }
done
cat "$TMP/compare.log"
