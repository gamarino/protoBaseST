#!/usr/bin/env bash
# The module records of the tutorial's erp_* registry modules and the semantic kit's acme_* modules, from proto_db
# v2.0.0rc6 and from protoBaseST's Smalltalk versions (plan phase 2, Tasks 11 and 12). For each module of MODULES
# below, both sides state what installing it into a database that lists no module plans and writes, and what the
# registry of the resulting list holds:
#   install_plan     additions (name, depends) and the registry names introduced (registry.py:1190-1239)
#   module_list      the __currentModules an install writes (merged_module_list over an empty list)
#   catalog          the __catalog an install writes: each introduced name with its parents, in key order
#   registry         key, every extension (registry name, module, position, each definition's kind: data,
#                    method, intent or descriptor) and the parents of each registry name extended
#   catalog_module   the semantic catalog's Module item of the module (compose.module_contributions;
#                    PBCatalogItems moduleItem:in:), in PBNotation's JSON form
# py_rc6_module_records.py (proto_db, examples/tutorial and docs/kit/semantic importable: the acme_* modules by
# their names, as a modules_mapping would import them by their dotted paths) and _st_rc6_module_records.st
# (protoBaseST, the image's directory: base, src/protobase/modules/erp_*.st and acme_*.st) write them; the two are
# compared as decoded JSON, whole, the only normalization being the order of a described map's pairs (a dict in
# Python, a Dictionary here: neither order is part of the value). A tampered Smalltalk record must fail the
# comparison. Prints 'NOTE: N modules compared (E extensions, D definitions)' and exits 1 on the first difference,
# naming the module and the path. Needs the rc6 venv (env_rc6.sh): exit 77 without it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
PY="$PY_RC6"
ARCHIVE="$HERE/.venv-rc6/protobase"
export STPATH="$REPO/src${STPATH:+:$STPATH}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

MODULES=(erp_model erp_sales erp_unknown erp_labels erp_crm erp_forecast erp_rules erp_regions erp_regions_required
         erp_positive erp_positive_warned erp_pricing acme_sales acme_delivery)

(cd "$TMP" && PYTHONPATH="$ARCHIVE:$ARCHIVE/examples/tutorial:$ARCHIVE/docs/kit/semantic" "$PY" "$HERE/py_rc6_module_records.py" "${MODULES[@]}") \
    > "$TMP/py.json" 2> "$TMP/py.log" || { cat "$TMP/py.log"; fail "py_rc6_module_records.py failed"; }
"$PROTOST" "$HERE/_st_rc6_module_records.st" "$TMP/st.json" "${MODULES[@]}" > "$TMP/st.log" 2>&1 \
    || { cat "$TMP/st.log"; fail "_st_rc6_module_records.st failed"; }
[[ "$(cat "$TMP/st.log")" == "st rc6 module records ok" ]] || { cat "$TMP/st.log"; fail "_st_rc6_module_records.st printed more"; }

cat > "$TMP/compare.py" <<'PY'
import json, sys

def norm(value):
    """A described map's pairs sorted by key (PBNotation's and notation.describe's {"map": [[k, v]...]})."""
    if isinstance(value, dict):
        if list(value) == ["map"] and isinstance(value["map"], list):
            pairs = [[norm(k), norm(v)] for k, v in value["map"]]
            return {"map": sorted(pairs, key=lambda pair: json.dumps(pair[0], sort_keys=True))}
        return {k: norm(v) for k, v in value.items()}
    if isinstance(value, list):
        return [norm(v) for v in value]
    return value

def first_difference(p, s, path):
    if type(p) is not type(s):
        return path, p, s
    if isinstance(p, dict):
        if sorted(p) != sorted(s):
            return path + "/{keys}", sorted(p), sorted(s)
        for k in sorted(p):
            found = first_difference(p[k], s[k], f"{path}/{k}")
            if found:
                return found
        return None
    if isinstance(p, list):
        if len(p) != len(s):
            return path + "/{length}", p, s
        for i, (a, b) in enumerate(zip(p, s)):
            found = first_difference(a, b, f"{path}/{i}")
            if found:
                return found
        return None
    return None if p == s else (path, p, s)

py = json.load(open(sys.argv[1], encoding="utf-8"))
st = json.load(open(sys.argv[2], encoding="utf-8"))
if sorted(py) != sorted(st):
    print(f"DIFFERENCE: the modules: proto_db {sorted(py)}, protoBaseST {sorted(st)}"); sys.exit(1)
extensions = definitions = 0
for name in sorted(py):
    found = first_difference(norm(py[name]), norm(st[name]), name)
    if found:
        path, a, b = found
        print(f"DIFFERENCE: {path}:\n  proto_db    {json.dumps(a, sort_keys=True)}\n  protoBaseST {json.dumps(b, sort_keys=True)}")
        sys.exit(1)
    extensions += len(py[name]["registry"]["extensions"])
    definitions += sum(len(e["definitions"]) for e in py[name]["registry"]["extensions"])
print(f"counts: {len(py)} {extensions} {definitions}")
PY

python3 -I "$TMP/compare.py" "$TMP/py.json" "$TMP/st.json" > "$TMP/compare.log" 2>&1 \
    || { cat "$TMP/compare.log"; fail "proto_db's and protoBaseST's module records differ"; }
read -r n e d <<< "$(sed -n 's/^counts: //p' "$TMP/compare.log")"
[[ "$n" == "${#MODULES[@]}" ]] || fail "compared $n modules, not ${#MODULES[@]}"

# The comparison lets nothing else through: a tampered record (a definition's kind, a catalog module item's
# pair) must fail it.
python3 -I - "$TMP/st.json" "$TMP" <<'TAMPER' || fail "could not write the tampered records"
import json, sys
st = json.load(open(sys.argv[1], encoding="utf-8"))
first = json.loads(json.dumps(st))
ext = next(e for e in first["erp_crm"]["registry"]["extensions"] if e["module"] == "erp_crm")
ext["definitions"]["label"] = "data"
json.dump(first, open(sys.argv[2] + "/tampered-1.json", "w", encoding="utf-8"))
second = json.loads(json.dumps(st))
item = second["erp_model"]["catalog_module"]
item["map"] = [pair for pair in item["map"] if pair[0] != {"str": "version"}] + [[{"str": "version"}, {"str": "2"}]]
json.dump(second, open(sys.argv[2] + "/tampered-2.json", "w", encoding="utf-8"))
TAMPER
for tampered in tampered-1 tampered-2; do
    if python3 -I "$TMP/compare.py" "$TMP/py.json" "$TMP/$tampered.json" > "$TMP/tamper.log" 2>&1; then
        fail "the comparison let a tampered record compare equal ($tampered)"
    fi
    grep -q '^DIFFERENCE: ' "$TMP/tamper.log" || { cat "$TMP/tamper.log"; fail "the comparison failed a tampered record without naming a difference ($tampered)"; }
done

echo "NOTE: $n modules compared ($e extensions, $d definitions)"
echo "rc6 module records ok"
