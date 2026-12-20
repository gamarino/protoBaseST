#!/usr/bin/env bash
# The rc6 corpus, resolved by proto_db and by protoBaseST (plan phase 2, Task 7). py_rc6_corpus.py writes the
# corpus (every space proto_db v2.0.0rc6's own examples write, as rc6_corpus_dumps.sh has it) into a fresh
# directory. For each space, py_rc6_resolution.py (proto_db, the space's modules_mapping from corpus.json) and
# _st_rc6_resolution.st (protoBaseST, the Smalltalk directory of this phase) resolve every object with persisted
# parents reachable from the roots and mutables of every database: its linearization and its answer for its own
# attributes, its parents' attributes, every definition name of the registry and zz_missing, all through
# snapshots. compare_resolution.py compares the two exactly, with two named rules (its docstring):
# DESCRIPTOR (a descriptor hit is counted, not compared: phase 3) and MISSING_MODULE (a database listing a
# module that is 'none' in rc6_corpus_modules.tsv is refused by both, naming the same database and module).
# Both sides hold the same modules: proto_db cannot import a 'none' module, protoBaseST declares exactly the
# 'smalltalk' ones. The TSV must name exactly the modules the corpus lists.
# The spaces are resolved PBST_RC6_JOBS at a time (default 4). Prints one NOTE line per group, 'NOTE: <group>:
# N objects (L linearizations compared), M names compared, K names refused (MISSING_MODULE), D descriptor names
# (phase 3), R refused databases, S refusals with R202's remembered suffix' (compare_resolution.py's counts: a
# name or linearization matched by MISSING_MODULE is counted as refused, never as compared), and exits 1 on the
# first difference in corpus order, naming the space, the database, the oid and the name. Needs the rc6 venv (env_rc6.sh): exit
# 77 without it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
PY="$PY_RC6"
export PYTHONPATH="$PYTHONPATH_RC6"
export STPATH="$REPO/src:$REPO/tests/conformance${STPATH:+:$STPATH}"
TSV="$HERE/rc6_corpus_modules.tsv"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

"$PY" "$HERE/py_rc6_corpus.py" "$TMP/corpus" > "$TMP/corpus.log" 2>&1 \
    || { cat "$TMP/corpus.log"; fail "py_rc6_corpus.py could not write the corpus"; }

# One "group<TAB>space<TAB>mapping (JSON)" line per space, in corpus order (an empty space is not resolved).
"$PY" -c '
import json, sys
for e in json.load(open(sys.argv[1])):
    if not e.get("empty"):
        print(e["group"] + "\t" + e["space"] + "\t" + json.dumps(e["mapping"], sort_keys=True))
' "$TMP/corpus/corpus.json" > "$TMP/spaces.tsv" || fail "corpus.json is not readable"
[[ -s "$TMP/spaces.tsv" ]] || fail "the corpus holds no space"

# One space: both answers and their comparison; writes out/<space>/status ("ok" or the failure) and the logs.
resolve_one() {
    local group space mapping out
    IFS=$'\t' read -r group space mapping <<< "$1"
    out="$TMP/out/$space"
    mkdir -p "$out"
    if ! "$PY" "$HERE/py_rc6_resolution.py" "$TMP/corpus/$space" "$mapping" "$TSV" "$out/py.json" > "$out/py.log" 2>&1; then
        echo "proto_db's resolution failed" > "$out/status"; return 1
    fi
    if ! "$PROTOST" "$HERE/_st_rc6_resolution.st" "$out/py.json" "$TMP/corpus/$space" "$out/st.json" > "$out/st.log" 2>&1; then
        echo "protoBaseST's resolution failed" > "$out/status"; return 1
    fi
    if [[ "$(cat "$out/st.log")" != "st rc6 resolution ok" ]]; then
        echo "_st_rc6_resolution.st printed more" > "$out/status"; return 1
    fi
    if ! python3 -I "$HERE/compare_resolution.py" "$out/py.json" "$out/st.json" --space "$space" --modules "$TSV" \
            > "$out/compare.log" 2>&1; then
        echo "proto_db's and protoBaseST's resolutions differ" > "$out/status"; return 1
    fi
    echo ok > "$out/status"
}
export -f resolve_one
export TMP HERE PY TSV

xargs -d '\n' -P "${PBST_RC6_JOBS:-4}" -I{} bash -c 'resolve_one "$1"' _ {} < "$TMP/spaces.tsv"

: > "$TMP/counts.tsv"
while IFS=$'\t' read -r group space _; do
    out="$TMP/out/$space"
    status="$(cat "$out/status" 2>/dev/null || echo "not resolved")"
    if [[ "$status" != ok ]]; then
        for log in py.log st.log compare.log; do
            [[ -s "$out/$log" ]] && { echo "--- $log"; cat "$out/$log"; }
        done
        fail "$space: $status"
    fi
    printf '%s\t%s\t%s\n' "$group" "$space" "$(sed -n 's/^counts: //p' "$out/compare.log")" >> "$TMP/counts.tsv"
done < "$TMP/spaces.tsv"

# The TSV names exactly the modules the corpus lists; the two vector spaces with parented records are compared
# in full (objects resolved, no database refused).
python3 -I - "$TMP/out" "$TSV" "$TMP/counts.tsv" <<'PY' || exit 1
import json, os, sys
out, tsv, counts = sys.argv[1:4]
listed = set()
for root, _, files in os.walk(out):
    if "py.json" in files:
        with open(os.path.join(root, "py.json"), encoding="utf-8") as f:
            for db in json.load(f)["databases"].values():
                listed.update(db["list"])
named = {line.split("\t", 1)[0] for line in open(tsv, encoding="utf-8") if line.strip() and not line.startswith("#")}
if listed != named:
    print(f"FAIL: rc6_corpus_modules.tsv names {sorted(named)}; the corpus lists {sorted(listed)}")
    sys.exit(1)
rows = {space: [int(n) for n in rest.split()] for _, space, rest in (l.rstrip("\n").split("\t") for l in open(counts))}
for space in ("vectors/parents", "vectors/registry"):
    objects, linearizations, names, refusals, descriptors, refused, remembered = rows[space]
    if objects == 0 or linearizations != objects or names == 0 or refusals != 0 or refused != 0:
        print(f"FAIL: {space} was not compared in full: {objects} objects, {linearizations} linearizations "
              f"compared, {names} names compared, {refusals} names refused, {refused} refused databases")
        sys.exit(1)
PY

# The rules let nothing else through: each tampered copy of a compared pair must fail the comparison (a value
# of the registry vector, the refusal of another database, a refused module that has a Smalltalk version, a
# proto_db refusal with another ending than the import cause and R202's suffix).
reg="$TMP/out/vectors/registry"
refused_space="$(awk -F'\t' '{split($3, c, " ")} c[6] > 0 {print $2; exit}' "$TMP/counts.tsv")"
[[ -n "$refused_space" ]] || fail "no space of the corpus has a refused database"
"$PY" - "$reg" "$TMP/out/$refused_space" "$TSV" "$TMP/tamper" <<'TAMPER' || fail "could not write the tampered answers"
import json, os, sys
reg, refused, tsv, tamper = sys.argv[1:5]
os.makedirs(tamper)
def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)
def save(value, name):
    with open(os.path.join(tamper, name), "w", encoding="utf-8") as f:
        json.dump(value, f)
st = load(os.path.join(reg, "st.json"))
obj = next(o for o in st["databases"]["db"]["objects"].values() if o["names"]["kind"]["kind"] == "data")
obj["names"]["kind"]["value"] = {"str": "tampered"}
save(st, "st-value.json")
st = load(os.path.join(refused, "st.json"))
db = next(d for d in st["databases"].values() if isinstance(d["registry"], dict) and "error" in d["registry"])
text = db["registry"]["text"]
db["registry"]["text"] = text.replace("Database '", "Database 'other", 1)
save(st, "st-other-db.json")
# The refused module marked as a module with a Smalltalk version (the directory too, so that only the rule
# MISSING_MODULE decides).
module = text.split("Module '", 1)[1].split("'", 1)[0]
st = load(os.path.join(refused, "st.json"))
st["directory"] = st["directory"] + [module]
save(st, "st-module.json")
with open(os.path.join(tamper, "modules.tsv"), "w", encoding="utf-8") as f:
    for line in open(tsv, encoding="utf-8"):
        f.write(f"{module}\tsmalltalk tampered\n" if line.startswith(module + "\t") else line)
py = load(os.path.join(refused, "py.json"))
db = next(d for d in py["databases"].values() if isinstance(d["registry"], dict) and "error" in d["registry"])
db["registry"]["text"] += " and something else"
save(py, "py-ending.json")
TAMPER
for case in "$reg/py.json $TMP/tamper/st-value.json $TSV" \
            "$TMP/out/$refused_space/py.json $TMP/tamper/st-other-db.json $TSV" \
            "$TMP/out/$refused_space/py.json $TMP/tamper/st-module.json $TMP/tamper/modules.tsv" \
            "$TMP/tamper/py-ending.json $TMP/out/$refused_space/st.json $TSV"; do
    set -- $case
    if python3 -I "$HERE/compare_resolution.py" "$1" "$2" --modules "$3" > "$TMP/tamper/log" 2>&1; then
        fail "compare_resolution.py let a tampered pair compare equal ($1 against $2, modules $3)"
    fi
    grep -q '^DIFFERENCE: ' "$TMP/tamper/log" || { cat "$TMP/tamper/log"; fail "compare_resolution.py failed a tampered pair without naming a difference"; }
done

python3 -I - "$TMP/counts.tsv" <<'PY'
import sys
totals = {}
for line in open(sys.argv[1], encoding="utf-8"):
    group, _, rest = line.rstrip("\n").split("\t")
    t = totals.setdefault(group, [0] * 7)
    for i, n in enumerate(rest.split()):
        t[i] += int(n)
for group, (objects, lins, names, refusals, descriptors, refused, remembered) in totals.items():
    print(f"NOTE: {group}: {objects} objects ({lins} linearizations compared), {names} names compared, "
          f"{refusals} names refused (MISSING_MODULE), {descriptors} descriptor names (phase 3), "
          f"{refused} refused databases, {remembered} refusals with R202's remembered suffix")
PY
echo "rc6 corpus resolution compared ($(wc -l < "$TMP/spaces.tsv") spaces)"
