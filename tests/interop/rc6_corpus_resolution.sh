#!/usr/bin/env bash
# The rc6 corpus, resolved by proto_db and by protoBaseST (plan phase 2, Task 7). py_rc6_corpus.py writes the
# corpus (every space proto_db v2.0.0rc6's own examples write, as rc6_corpus_dumps.sh has it) into a fresh
# directory. For each space, py_rc6_resolution.py (proto_db, the space's modules_mapping from corpus.json) and
# _st_rc6_resolution.st (protoBaseST, the Smalltalk directory of this phase) resolve every object with persisted
# parents reachable from the roots and mutables of every database: its linearization and its answer for its own
# attributes, its parents' attributes, every definition name of the registry and zz_missing, all through
# snapshots. compare_resolution.py compares the two exactly, with two named rules (its docstring):
# PYTHON_COMPUTED (a descriptor hit is compared with its value, a Computed's and an Aggregate's included since phase 3
# Task 12b, decision P3-20; a Computed defined in Python is protoBaseST's P3-4 refusal) and MISSING_MODULE (a database listing a module that is 'none' in rc6_corpus_modules.tsv is refused by both, naming
# the same database and module). Both sides hold the same modules: proto_db cannot import a 'none' module,
# protoBaseST declares exactly the 'smalltalk' ones. The TSV must name every module the corpus lists; a module it
# names that no version lists is a 'smalltalk' one whose code item rc6_corpus_module_items.sh computes from a
# stored catalog (the catalog fixture's two modules). This harness accepts such a row without checking that it is
# still used: the guard against a stale row (every 'smalltalk' module has a code item compared) is
# rc6_corpus_module_items.sh's alone, so a change to the TSV is checked by running both harnesses (a dependency
# Task 9d's review names, M6).
# compare_resolution.py's computed comparison is also checked on a synthetic pair (computed values compared, and the
# rule PYTHON_COMPUTED).
# Since phase 3 Task 22 both sides hold library_model and erp_priced (proto_db imports their rc6 texts, written by
# py_rc6_chapter_modules.py; protoBaseST loads their test fixtures), and the refused pair of MISSING_MODULE's tamper
# cases is one space resolved again with both withheld (a NOTE line names it).
# Since Task 13 it also ports rc6's test_two_databases_installing_in_opposite_orders_compose_the_same_registry over
# the corpus (check_orders below; one NOTE line counts the database pairs and objects compared).
# RC6_CORPUS names a corpus py_rc6_corpus.py already wrote (reused as it is, never changed: the speed rule of the
# phase-3 plan); without it the corpus is written into the temporary directory.
# The spaces are resolved PBST_RC6_JOBS at a time (default 4). Prints one NOTE line per group, 'NOTE: <group>:
# N objects (L linearizations compared), M names compared, K names refused (MISSING_MODULE), D computed names
# (compared with their value, or under PYTHON_COMPUTED), R refused databases, S refusals with R202's remembered suffix' (compare_resolution.py's counts: a
# name or linearization matched by MISSING_MODULE is counted as refused, never as compared), and exits 1 on the
# first difference in corpus order, naming the space, the database, the oid and the name. Needs the rc6 venv (env_rc6.sh): exit
# 77 without it.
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
registry_check() { :; }   # names a ported check of tests/unit/registry_checklist.tsv

if [[ -n "${RC6_CORPUS:-}" ]]; then
    [[ -f "$RC6_CORPUS/corpus.json" ]] || fail "RC6_CORPUS=$RC6_CORPUS holds no corpus.json"
    CORPUS="$RC6_CORPUS"
else
    CORPUS="$TMP/corpus"
    "$PY" "$HERE/py_rc6_corpus.py" "$CORPUS" > "$TMP/corpus.log" 2>&1 \
        || { cat "$TMP/corpus.log"; fail "py_rc6_corpus.py could not write the corpus"; }
fi

# One "group<TAB>space<TAB>mapping (JSON)" line per space, in corpus order (an empty space is not resolved).
"$PY" -c '
import json, sys
for e in json.load(open(sys.argv[1])):
    if not e.get("empty"):
        print(e["group"] + "\t" + e["space"] + "\t" + json.dumps(e["mapping"], sort_keys=True))
'  "$CORPUS/corpus.json" > "$TMP/spaces.tsv" || fail "corpus.json is not readable"
[[ -s "$TMP/spaces.tsv" ]] || fail "the corpus holds no space"

# One space: both answers and their comparison; writes out/<space>/status ("ok" or the failure) and the logs.
resolve_one() {
    local group space mapping out
    IFS=$'\t' read -r group space mapping <<< "$1"
    out="$TMP/out/$space"
    mkdir -p "$out"
    if ! "$PY" "$HERE/py_rc6_resolution.py" "$CORPUS/$space" "$mapping" "$TSV" "$out/py.json" > "$out/py.log" 2>&1; then
        echo "proto_db's resolution failed" > "$out/status"; return 1
    fi
    if ! "$PROTOST" "$HERE/_st_rc6_resolution.st" "$out/py.json" "$CORPUS/$space" "$out/st.json" > "$out/st.log" 2>&1; then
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
export TMP HERE PY TSV CORPUS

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
rows = [line.rstrip("\n").split("\t", 1) for line in open(tsv, encoding="utf-8") if line.strip() and not line.startswith("#")]
named = {name for name, _ in rows}
unlisted = sorted(name for name, status in rows if name not in listed and not status.startswith("smalltalk "))
if not listed <= named or unlisted:
    print(f"FAIL: rc6_corpus_modules.tsv names {sorted(named)}; the corpus lists {sorted(listed)} "
          f"(a name no version lists must have a Smalltalk version: {unlisted})")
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
TSV_REFUSED="$TSV"
if [[ -z "$refused_space" ]]; then
    # Since plan phase 3 Task 22 every module the corpus lists has a Smalltalk version on both sides, so no corpus
    # database is refused. The refused pair the tamper cases need is made by resolving one space that lists
    # library_model again with both chapter modules withheld from both sides: 'none' in a copy of the TSV, which
    # py_rc6_resolution.py's import finder refuses, and _st_rc6_resolution.st's argument 'withheld', which loads
    # neither chapter fixture. The pair must compare equal under MISSING_MODULE before it is tampered with.
    withheld_space="$(while IFS=$'\t' read -r _ space _; do
        python3 -I -c 'import json, sys
sys.exit(0 if any("library_model" in d["list"] for d in json.load(open(sys.argv[1]))["databases"].values()) else 1)' \
            "$TMP/out/$space/py.json" && { echo "$space"; break; }
    done < "$TMP/spaces.tsv")"
    [[ -n "$withheld_space" ]] || fail "no space of the corpus lists library_model, for the refused pair"
    refused_space="withheld/$withheld_space"
    wout="$TMP/out/$refused_space"
    mkdir -p "$wout"
    sed -e 's/^library_model\t.*/library_model\tnone withheld for the tamper cases of MISSING_MODULE/' \
        -e 's/^erp_priced\t.*/erp_priced\tnone withheld for the tamper cases of MISSING_MODULE/' "$TSV" > "$wout/modules.tsv"
    mapping="$(awk -F'\t' -v s="$withheld_space" '$2 == s {print $3}' "$TMP/spaces.tsv")"
    "$PY" "$HERE/py_rc6_resolution.py" "$CORPUS/$withheld_space" "$mapping" "$wout/modules.tsv" "$wout/py.json" \
        > "$wout/py.log" 2>&1 || { cat "$wout/py.log"; fail "$refused_space: proto_db's resolution failed"; }
    "$PROTOST" "$HERE/_st_rc6_resolution.st" "$wout/py.json" "$CORPUS/$withheld_space" "$wout/st.json" withheld \
        > "$wout/st.log" 2>&1 || { cat "$wout/st.log"; fail "$refused_space: protoBaseST's resolution failed"; }
    python3 -I "$HERE/compare_resolution.py" "$wout/py.json" "$wout/st.json" --space "$refused_space" \
            --modules "$wout/modules.tsv" > "$wout/compare.log" 2>&1 \
        || { cat "$wout/compare.log"; fail "$refused_space: the withheld pair does not compare under MISSING_MODULE"; }
    echo "NOTE: refused pair: $withheld_space resolved again with the chapter modules withheld ($(sed -n 's/^counts: //p' "$wout/compare.log"))"
    TSV_REFUSED="$wout/modules.tsv"
fi
"$PY" - "$reg" "$TMP/out/$refused_space" "$TSV_REFUSED" "$TMP/tamper" <<'TAMPER' || fail "could not write the tampered answers"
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
            "$TMP/out/$refused_space/py.json $TMP/tamper/st-other-db.json $TSV_REFUSED" \
            "$TMP/out/$refused_space/py.json $TMP/tamper/st-module.json $TMP/tamper/modules.tsv" \
            "$TMP/tamper/py-ending.json $TMP/out/$refused_space/st.json $TSV_REFUSED"; do
    set -- $case
    if python3 -I "$HERE/compare_resolution.py" "$1" "$2" --modules "$3" > "$TMP/tamper/log" 2>&1; then
        fail "compare_resolution.py let a tampered pair compare equal ($1 against $2, modules $3)"
    fi
    grep -q '^DIFFERENCE: ' "$TMP/tamper/log" || { cat "$TMP/tamper/log"; fail "compare_resolution.py failed a tampered pair without naming a difference"; }
done

# The computed comparison: a synthetic pair of answers (one object, five descriptor names) compares equal, and each
# tampered copy fails: a computed hit at another position, a computed hit without its value, another computed value,
# a Field's value, a Computed defined in Python answered with a value instead of P3-4's refusal, and that refusal
# naming another type.
python3 -I - "$TMP/computed" <<'SYNTH' || fail "could not write the synthetic COMPUTED pair"
import copy, json, os, sys
out = sys.argv[1]
os.makedirs(out)
hit = lambda d, pos, **more: {"position": pos, "kind": "descriptor", "descriptor": d, "module": "m",
                              "registry_name": "acme.T", **more}
names = {"amount": hit("Computed", [1, 0], value={"int": "18"}), "total": hit("Aggregate", [1, 1], value={"int": "0"}),
         "state": hit("Field", [1, 1], value={"str": "open"}), "customer": hit("Relation", [1, 0], value=None),
         "shout": hit("Computed", [1, 0], python=True)}
answer = {"databases": {"db": {"list": [], "registry": None,
                               "objects": {"00": {"linearization": [{"oid": "00"}, {"name": "acme.T"}], "names": names}}}}}
refusal = {"error": "ProtoNotSupportedError", "text": "The computed attribute 'shout' of 'acme.T' is defined in Python; "
                                                      "protoBaseST does not evaluate Python"}
def save(value, name):
    with open(os.path.join(out, name), "w", encoding="utf-8") as f:
        json.dump(value, f)
def st_answer():
    st = copy.deepcopy(dict(answer, directory=[]))
    st["databases"]["db"]["objects"]["00"]["names"]["shout"] = copy.deepcopy(refusal)
    return st
save(answer, "py.json")
save(st_answer(), "st.json")
for label, (name, key, value) in {"position": ("amount", "position", [1, 1]), "value": ("total", "value", {"int": "1"}),
                                  "field": ("state", "value", {"str": "closed"}),
                                  "python": ("shout", None, hit("Computed", [1, 0], value={"str": "OPEN"})),
                                  "python-type": ("shout", "text", refusal["text"].replace("'acme.T'", "'acme.U'"))}.items():
    st = st_answer()
    names = st["databases"]["db"]["objects"]["00"]["names"]
    if key is None:
        names[name] = value
    else:
        names[name][key] = value
    save(st, f"st-{label}.json")
st = st_answer()
del st["databases"]["db"]["objects"]["00"]["names"]["amount"]["value"]
save(st, "st-no-value.json")
SYNTH
printf 'x\tnone synthetic\n' > "$TMP/computed/modules.tsv"
python3 -I "$HERE/compare_resolution.py" "$TMP/computed/py.json" "$TMP/computed/st.json" --modules "$TMP/computed/modules.tsv" \
    > "$TMP/computed/log" 2>&1 || { cat "$TMP/computed/log"; fail "the synthetic COMPUTED pair does not compare equal"; }
[[ "$(cat "$TMP/computed/log")" == "counts: 1 1 2 0 3 0 0" ]] \
    || fail "the synthetic COMPUTED pair counts $(cat "$TMP/computed/log"), not 1 1 2 0 3 0 0"
for label in position value field python python-type no-value; do
    if python3 -I "$HERE/compare_resolution.py" "$TMP/computed/py.json" "$TMP/computed/st-$label.json" \
            --modules "$TMP/computed/modules.tsv" > "$TMP/computed/log" 2>&1; then
        fail "compare_resolution.py let a tampered COMPUTED pair ($label) compare equal"
    fi
    grep -q '^DIFFERENCE: ' "$TMP/computed/log" || { cat "$TMP/computed/log"; fail "a tampered COMPUTED pair ($label) failed without naming a difference"; }
done

# Two databases listing one module set in two orders compose the same registry (R253, R256, R257; rc6's
# test_registry_load_order.py::test_two_databases_installing_in_opposite_orders_compose_the_same_registry, plan
# Task 13): the corpus holds such a pair (semantic/05_modules_and_composition and 07_history list the same five
# modules in two orders). On each side, every database whose set another database lists in another order builds
# a registry, all of them with the same key (the load order), and their objects answer alike: the same
# linearizations (an object node masked, as the rc6 test masks it) and the same answer for every name.
check_orders() {
    python3 -I - "$1" <<'ORDERS'
import json, os, sys
out = sys.argv[1]
def masked(o):
    lin = o["linearization"]
    if isinstance(lin, list):
        lin = [n if "name" in n else "<object>" for n in lin]
    return json.dumps({"linearization": lin, "names": o["names"]}, sort_keys=True)
pairs = objects = 0
for side in ("py.json", "st.json"):
    sets = {}
    for root, _, files in os.walk(out):
        if side in files:
            with open(os.path.join(root, side), encoding="utf-8") as f:
                for name, db in json.load(f)["databases"].items():
                    sets.setdefault(frozenset(db["list"]), []).append((os.path.relpath(root, out), name, db))
    found = 0
    for members in sets.values():
        if len({tuple(db["list"]) for _, _, db in members}) < 2:
            continue
        found += 1
        for space, name, db in members:
            if not (isinstance(db["registry"], dict) and "key" in db["registry"]):
                print(f"DIFFERENCE: {side}: {space} {name!r} lists {db['list']} and builds no registry: {db['registry']}")
                sys.exit(1)
        first_space, first_name, first = members[0]
        answers = sorted(masked(o) for o in first["objects"].values())
        for space, name, db in members[1:]:
            if db["registry"] != first["registry"]:
                print(f"DIFFERENCE: {side}: {space} {name!r} lists {db['list']}, registry {db['registry']}; "
                      f"{first_space} {first_name!r} lists {first['list']}, registry {first['registry']}")
                sys.exit(1)
            if sorted(masked(o) for o in db["objects"].values()) != answers:
                print(f"DIFFERENCE: {side}: the objects of {space} {name!r} (list {db['list']}) do not answer as "
                      f"those of {first_space} {first_name!r} (list {first['list']})")
                sys.exit(1)
            if side == "py.json":
                pairs += 1
                objects += len(answers)
    if found == 0:
        print(f"FAIL: {side}: no module set of the corpus is listed in two orders")
        sys.exit(1)
print(f"NOTE: {pairs} database pairs list one module set in two orders ({objects} objects answer alike on both sides)")
ORDERS
}
check_orders "$TMP/out" || fail "two databases listing one module set in two orders do not compose the same registry"
registry_check 'two databases listing one module set in two orders compose the same registry'
# Negative controls, one per branch of check_orders: a tampered copy of the pair's two spaces (the st.json of the
# 05_modules_and_composition database changed as the control says, or the 07_history space left out) must fail
# with the named line: an answer changed, a registry key changed, a registry refused, no pair left.
orders_control() {     # orders_control <label> <expected first line, a grep -E pattern>
    local dir="$TMP/orders-$1"
    mkdir -p "$dir"
    cp -r "$TMP/out/tutorial" "$dir/"
    python3 -I - "$dir" "$1" <<'TAMPER' || fail "could not write the order control $1"
import json, os, shutil, sys
top, label = sys.argv[1:3]
for root, dirs, files in os.walk(top):
    if label == "no-pair" and root.endswith("semantic/07_history"):
        shutil.rmtree(root)
        dirs[:] = []
        sys.exit(0)
    if label != "no-pair" and root.endswith("05_modules_and_composition/mem-0") and "st.json" in files:
        path = os.path.join(root, "st.json")
        with open(path, encoding="utf-8") as f:
            st = json.load(f)
        db = st["databases"]["erp"]
        if label == "answer":
            obj = next(iter(db["objects"].values()))
            name = next(n for n, a in obj["names"].items() if a.get("kind") == "miss")
            obj["names"][name] = {"error": "ProtoUserError", "text": "tampered"}
        elif label == "key":
            db["registry"]["key"] = list(reversed(db["registry"]["key"]))
        elif label == "no-registry":
            db["registry"] = {"error": "ProtoNotSupportedError", "text": "tampered"}
        with open(path, "w", encoding="utf-8") as f:
            json.dump(st, f)
        sys.exit(0)
sys.exit(1)
TAMPER
    if check_orders "$dir" > "$dir/log" 2>&1; then
        fail "the order check let the control $1 pass"
    fi
    head -1 "$dir/log" | grep -Eq "$2" || { cat "$dir/log"; fail "the order control $1 failed without the line /$2/"; }
    echo "NOTE: order control $1 fails: $(head -1 "$dir/log")"
}
orders_control answer '^DIFFERENCE: st\.json: the objects of .* do not answer as those of '
orders_control key '^DIFFERENCE: st\.json: .* registry \{.*; .* registry \{'
orders_control no-registry '^DIFFERENCE: st\.json: .* and builds no registry: '
orders_control no-pair '^FAIL: py\.json: no module set of the corpus is listed in two orders$'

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
          f"{refusals} names refused (MISSING_MODULE), {descriptors} computed names (compared with their value, or under PYTHON_COMPUTED), "
          f"{refused} refused databases, {remembered} refusals with R202's remembered suffix")
PY
echo "rc6 corpus resolution compared ($(wc -l < "$TMP/spaces.tsv") spaces)"
