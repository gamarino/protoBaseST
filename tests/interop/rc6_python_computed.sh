#!/usr/bin/env bash
# A computed value defined in Python, read case (plan phase 3, Task 7; pre-flight F5; spelling S3-P, decisions P3-4
# and P3-11). rc6's tests/unit/semantic_modules fixtures acme_lambda_total, acme_via_python and acme_deep_python,
# taken with the extraction recipe (git archive of the pinned rc6 commit into a temporary directory), each declare
# a Computed whose expression is a Python callable. py_rc6_python_computed_space.py builds with the rc6 venv the
# fixture space (one record of each type, under the roots item, part and thing) and records what rc6 answers:
# install_module of each fixture is refused at composition, and reading each computed attribute of a stored record
# under the fixture's registry answers the Python value.
#
# protoBaseST reads the same space. The program declares the three fixture modules in the Smalltalk spelling, the
# Python-only values with PBComputedDescriptor named:languages:with: (S3-P), opens the space, and reads each
# computed attribute of each stored record under the registry of its fixture's module list, twice: through
# PBResolution resolve:in:registry: (the read a view makes) and through PBExpressionEvaluator evaluating
# ['attr', name] on the record, with a reader block reading the registry's definitions. Each read must be
# PBNotSupportedError with P3-4's text, naming the computed attribute defined in Python and its type:
# doubled of acme.lambdas.Item, py of acme.via.Part, py of acme.deep.Thing for py, via_py ('py + 1') and
# via_via ('via_py * 2'), the last two refused when their expression reaches py. Where rc6 answers a value
# (6, 5, 5, 6, 12) protoBaseST refuses, by design (P3-4); the script checks that rc6 answers a value for every
# read and refuses every install, so a change of rc6's behaviour shows. The Smalltalk fixture modules' catalog
# Module items must equal rc6's (compose.module_contributions, fix round 1, M2). Then the module the model track
# installs, erp_python_rule, in the database examples/model/build_python_rule.py builds (see below; fix round 1,
# I4). The query-part case (plan Task 14a): a query that selects python_expected over the opportunities' extent is
# PBNotSupportedError with P3-4's text, where rc6 answers the rows (deal 1's 6000.0); the aggregate case (plan Task
# 14b): the sum of python_expected over that extent is refused the same way, where rc6 answers 6000.0.
# Needs the rc6 venv (env_rc6.sh): exit 77 without it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
SRC="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$HERE/setup_venv_rc6.sh")"
export STPATH="$REPO/src${STPATH:+:$STPATH}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

[[ -d "$SRC" ]] || fail "proto_db repository not found: $SRC (set PROTOBASE_REPO)"
[[ -n "$TAG_COMMIT" ]] || fail "no TAG_COMMIT in setup_venv_rc6.sh"
mkdir -p "$TMP/rc6" "$TMP/out"
git -C "$SRC" archive "$TAG_COMMIT" tests/unit/semantic_modules | tar -x -C "$TMP/rc6" \
    || fail "cannot extract tests/unit/semantic_modules at $TAG_COMMIT"
(cd "$TMP/out" && PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6:$TMP/rc6/tests/unit" "$PY_RC6" \
    "$HERE/py_rc6_python_computed_space.py" "$TMP/out") > "$TMP/py.log" 2>&1 \
    || { cat "$TMP/py.log"; fail "py_rc6_python_computed_space.py failed"; }

cat > "$TMP/st_read.st" <<'ST'
Import from: 'protobase'.

"acme_lambda_total (semantic_modules/acme_lambda_total.py)."
PBModule subclass: #FxLambdaModule.
FxLambdaModule class >> moduleName ^ 'acme_lambda_total'.
FxLambdaModule class >> extensions ^ { FxLambdaItem. FxLambdaBag }.
PBExtension subclass: #FxLambdaItem.
FxLambdaItem class >> typeName ^ 'acme.lambdas.Item'.
FxLambdaItem class >> descriptors
  ^ { PBFieldDescriptor named: 'price' type: 'int'.
      PBComputedDescriptor named: 'doubled' languages: #('python') with: #().
      PBRelationDescriptor named: 'bag' target: 'acme.lambdas.Bag' with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'items' } }.
PBExtension subclass: #FxLambdaBag.
FxLambdaBag class >> typeName ^ 'acme.lambdas.Bag'.
FxLambdaBag class >> descriptors
  ^ { PBRelationDescriptor named: 'items' target: 'acme.lambdas.Item' with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'bag' }.
      PBAggregateDescriptor named: 'total' with: { 'over' -> 'items'. 'sum' -> 'doubled'. 'maintained' -> true } }.

"acme_via_python (semantic_modules/acme_via_python.py)."
PBModule subclass: #FxViaModule.
FxViaModule class >> moduleName ^ 'acme_via_python'.
FxViaModule class >> extensions ^ { FxViaPart. FxViaThing. FxViaBox }.
PBExtension subclass: #FxViaPart.
FxViaPart class >> typeName ^ 'acme.via.Part'.
FxViaPart class >> descriptors
  ^ { PBComputedDescriptor named: 'py' languages: #('python') with: #().
      PBRelationDescriptor named: 'thing' target: 'acme.via.Thing' with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'parts' } }.
PBExtension subclass: #FxViaThing.
FxViaThing class >> typeName ^ 'acme.via.Thing'.
FxViaThing class >> descriptors
  ^ { PBRelationDescriptor named: 'parts' target: 'acme.via.Part' with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'thing' }.
      PBComputedDescriptor named: 'via_parts' expression: { 'sum'. { 'via'. { 'self' }. 'parts' }. { 'attr'. 'py' } }.
      PBRelationDescriptor named: 'owner' target: 'acme.via.Box' with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'things' } }.
PBExtension subclass: #FxViaBox.
FxViaBox class >> typeName ^ 'acme.via.Box'.
FxViaBox class >> descriptors
  ^ { PBRelationDescriptor named: 'things' target: 'acme.via.Thing' with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'owner' }.
      PBAggregateDescriptor named: 'total' with: { 'over' -> 'things'. 'sum' -> 'via_parts'. 'maintained' -> true } }.

"acme_deep_python (semantic_modules/acme_deep_python.py)."
PBModule subclass: #FxDeepModule.
FxDeepModule class >> moduleName ^ 'acme_deep_python'.
FxDeepModule class >> extensions ^ { FxDeepThing. FxDeepBox }.
PBExtension subclass: #FxDeepThing.
FxDeepThing class >> typeName ^ 'acme.deep.Thing'.
FxDeepThing class >> descriptors
  ^ { PBFieldDescriptor named: 'a' type: 'int'.
      PBComputedDescriptor named: 'py' languages: #('python') with: #().
      PBComputedDescriptor named: 'via_py' expression: 'py + 1'.
      PBComputedDescriptor named: 'via_via' expression: 'via_py * 2'.
      PBRelationDescriptor named: 'owner' target: 'acme.deep.Box' with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'things' } }.
PBExtension subclass: #FxDeepBox.
FxDeepBox class >> typeName ^ 'acme.deep.Box'.
FxDeepBox class >> descriptors
  ^ { PBRelationDescriptor named: 'things' target: 'acme.deep.Thing' with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'owner' }.
      PBAggregateDescriptor named: 'total' with: { 'over' -> 'things'. 'sum' -> 'via_via'. 'maintained' -> true } }.

"One line per read: root, attribute, way (resolve or evaluate), the error class and its text, or ok and the value."
| space db snap tab line items |
tab := String with: Character tab.
items := Dictionary new.
space := PBObjectSpace storage: (PBFileStorage path: (Smalltalk arguments at: 1))
  modules: { PBBaseModule. FxLambdaModule. FxViaModule. FxDeepModule }.
db := space openDatabase: 'fixtures'.
snap := db snapshotAt: db history first.
{ { 'item'. 'acme_lambda_total'. #('doubled') }. { 'part'. 'acme_via_python'. #('py') }.
  { 'thing'. 'acme_deep_python'. #('py' 'via_py' 'via_via') } } do: [:each |
  | record registry |
  record := snap getRootObject: (each at: 1).
  registry := PBRegistry build: { 'base'. each at: 2 } from: space moduleDirectory.
  (each at: 3) do: [:name |
    { 'resolve' -> [(PBResolution resolve: name in: record registry: registry) value].
      'evaluate' -> [PBExpressionEvaluator evaluate: { 'attr'. name } element: record cells: nil defaults: nil
        reader: [:aRecord :anAttribute |
          PBResolution expressionValueOf: anAttribute in: aRecord registry: registry running: #()]] } do: [:way |
      line := [| v | v := way value value. 'ok' , tab , v printString]
        on: PBDBError do: [:e | e class name asString , tab , e messageText].
      ((each at: 1) , tab , name , tab , way key , tab , line) displayNl]].
  items at: (each at: 2) put: (PBCatalogItems describe: (PBCatalogItems moduleItem: (each at: 2) in: registry))].
(Smalltalk arguments at: 2) asFileReference contents: (PBNotation jsonText: items) , (String with: Character lf).
space close.
ST

"$PROTOST" "$TMP/st_read.st" "$TMP/out/space" "$TMP/st_items.json" > "$TMP/st.tsv" 2> "$TMP/st.log" \
    || { cat "$TMP/st.log" "$TMP/st.tsv"; fail "protoBaseST could not read the fixture space"; }

python3 -I - "$TMP/out/expected.json" "$TMP/st.tsv" "$TMP/st_items.json" <<'PY' || fail "the reads differ (above)"
import json, sys
expected = json.load(open(sys.argv[1], encoding="utf-8"))
rows = [line.rstrip("\n").split("\t") for line in open(sys.argv[2], encoding="utf-8") if line.strip()]
items = json.load(open(sys.argv[3], encoding="utf-8"))
bad = []


def norm(value):
    """A map's pairs in key order (the order of a map is not compared, as rc6_corpus_module_items.sh does)."""
    if isinstance(value, dict):
        if list(value) == ["map"] and isinstance(value["map"], list):
            pairs = [[norm(k), norm(v)] for k, v in value["map"]]
            return {"map": sorted(pairs, key=lambda pair: json.dumps(pair[0], sort_keys=True))}
        return {k: norm(v) for k, v in value.items()}
    if isinstance(value, list):
        return [norm(v) for v in value]
    return value


if sorted(items) != sorted(expected["items"]):
    bad.append(f"protoBaseST described the modules {sorted(items)}, rc6 {sorted(expected['items'])}")
for module in sorted(expected["items"]):
    if norm(items.get(module)) != norm(expected["items"][module]):
        bad.append(f"the catalog item of {module} differs:\n  rc6         {json.dumps(norm(expected['items'][module]), sort_keys=True)}\n"
                   f"  protoBaseST {json.dumps(norm(items.get(module)), sort_keys=True)}")
for module in ("acme_lambda_total", "acme_via_python", "acme_deep_python"):
    got = expected["install"].get(module, {})
    if got.get("error") != "ProtoValidationError" or "a Python-only computed attribute" not in got.get("text", ""):
        bad.append(f"rc6 no longer refuses to install {module}: {got!r}")
#: The computed attribute defined in Python that each read reaches, and its type (P3-4's text names them).
REACHES = {("item", "doubled"): ("doubled", "acme.lambdas.Item"), ("part", "py"): ("py", "acme.via.Part"),
           ("thing", "py"): ("py", "acme.deep.Thing"), ("thing", "via_py"): ("py", "acme.deep.Thing"),
           ("thing", "via_via"): ("py", "acme.deep.Thing")}
seen = set()
for read in expected["reads"]:
    key = (read["root"], read["attr"])
    if "int" not in read["answer"]:
        bad.append(f"rc6 answers {read['answer']!r} for {key}, not a value")
    seen.add(key)
if seen != set(REACHES):
    bad.append(f"rc6 read {sorted(seen)}, expected {sorted(REACHES)}")
checked = 0
for root, attr in sorted(REACHES):
    name, type_name = REACHES[(root, attr)]
    text = (f"The computed attribute '{name}' of '{type_name}' is defined in Python; "
            "protoBaseST does not evaluate Python")
    for way in ("resolve", "evaluate"):
        found = [r[3:] for r in rows if r[:3] == [root, attr, way]]
        if found != [["PBNotSupportedError", text]]:
            bad.append(f"{root}.{attr} ({way}): protoBaseST answered {found!r}, not PBNotSupportedError {text!r}")
        checked += 1
if len(rows) != checked:
    bad.append(f"protoBaseST printed {len(rows)} reads, expected {checked}")
for line in bad:
    print("FAIL " + line)
if bad:
    sys.exit(1)
print(f"fixtures: {checked} reads refused, 3 installs refused by rc6")
PY

# The module the model track installs: examples/model/build_python_rule.py builds, with rc6, the database erp
# listing erp_model and erp_python_rule (rc6 installs both: no aggregate reads python_expected), and rc6 reads deal
# 1's python_expected (py_rc6_python_computed_space.py --python-rule). protoBaseST opens that space with the
# shipped Smalltalk version (examples/model/_erp_python_rule.st) and checks, through the phase-2 read APIs:
#   - the snapshot's registry is built from the stored module list (base, erp_model, erp_python_rule);
#   - the stored catalog Module item of erp_python_rule, as installed by rc6, matches the code item of the
#     Smalltalk version (PBCatalogItems stored:matches:), and its python_expected element is Python-only
#     (kind computed, languages ['python'], no expression);
#   - reading python_expected through a view of a record parented by erp.Opportunity, under that snapshot's
#     registry, is PBNotSupportedError with P3-4's text naming python_expected and erp.Opportunity, where rc6
#     answers deal 1's value.
#   - the full-database read (plan Task 12a): deal 1 itself, the cell rc6's recording names, read as an entity
#     version of the snapshot's semantic session (PBEntityReader versionAt:, attribute: 'python_expected' of:),
#     is PBNotSupportedError with the same P3-4 text, where rc6's session answers 6000.0;
#   - the query-part case (plan Task 14a): the session's query {"from": ["extent", "erp.Opportunity"], "select":
#     ["python_expected"]} is PBNotSupportedError with the same text, where rc6 answers one row, 6000.0;
#   - the aggregate case (plan Task 14b): the session's query {"from": ["extent", "erp.Opportunity"], "aggregate":
#     ["sum", ["attr", "python_expected"]]} is PBNotSupportedError with the same text, where rc6 answers one row,
#     {"sum": 6000.0}.
# The view's read is of a record built in memory with deal 1's amount and probability.
A="$HERE/.venv-rc6/protobase"
PROTOBASE_REPO="$A" PYTHONPATH= PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" "$REPO/examples/model/build_python_rule.py" \
    "$TMP/rule-space" > "$TMP/rule-build.log" 2>&1 || { cat "$TMP/rule-build.log"; fail "build_python_rule.py failed"; }
PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$A:$A/examples/tutorial:$REPO/examples/model" "$PY_RC6" \
    "$HERE/py_rc6_python_computed_space.py" --python-rule "$TMP/rule-space" "$TMP/rule.json" > "$TMP/rule-py.log" 2>&1 \
    || { cat "$TMP/rule-py.log"; fail "py_rc6_python_computed_space.py --python-rule failed"; }

cat > "$TMP/st_rule.st" <<'ST'
Import from: 'protobase'.
Import from: '_erp_python_rule'.
| space db snap stored element tab view line |
tab := String with: Character tab.
space := PBObjectSpace storage: (PBFileStorage path: (Smalltalk arguments at: 1)).
db := space openDatabase: 'erp'.
snap := db snapshotAt: db history first.
('modules' , tab , (' ' join: snap registry key)) displayNl.
stored := (PBCatalogItems moduleItemsIn: snap) at: 'erp_python_rule'.
('matches' , tab , (PBCatalogItems stored: stored matches: (PBCatalogItems moduleItem: 'erp_python_rule' in: snap registry)) printString) displayNl.
element := (((PBCatalogItems plain: stored) at: 'extensions') first at: 'elements')
  detect: [:each | (each at: 'name') = 'python_expected'].
('element' , tab , ((element keys asSortedCollection: [:a :b | a <= b]) asArray inject: '' into: [:acc :k | acc , k , ' '])
  , tab , (element at: 'kind') , tab , ((element at: 'languages') inject: '' into: [:acc :k | acc , k])) displayNl.
view := snap view: (PBObject withAll: { 'number' -> 1. 'amount' -> (Decimal fromString: '12000').
  'probability' -> (Decimal fromString: '0.5') } parents: #('erp.Opportunity')).
line := [view python_expected. 'ok'] on: PBDBError do: [:e | e class name asString , tab , e messageText].
('read' , tab , line) displayNl.
line := [| reader |
    reader := PBEntityReader on: snap semanticSession.
    (reader attribute: 'python_expected' of: (reader versionAt: (Smalltalk arguments at: 2))) printString]
  on: PBDBError do: [:e | e class name asString , tab , e messageText].
('entity' , tab , line) displayNl.
line := [(snap semanticSession query: (PBItemMap new at: 'from' put: #('extent' 'erp.Opportunity');
      at: 'select' put: #('python_expected'); yourself)) printString]
  on: PBDBError do: [:e | e class name asString , tab , e messageText].
('query' , tab , line) displayNl.
line := [(snap semanticSession query: (PBItemMap new at: 'from' put: #('extent' 'erp.Opportunity');
      at: 'aggregate' put: #('sum' #('attr' 'python_expected')); yourself)) printString]
  on: PBDBError do: [:e | e class name asString , tab , e messageText].
('aggregate' , tab , line) displayNl.
space close.
ST
DEAL="$(python3 -I -c 'import json, sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["cell"])' "$TMP/rule.json")" \
    || fail "rc6's recording names no cell for deal 1"
STPATH="$STPATH:$REPO/examples/model" "$PROTOST" "$TMP/st_rule.st" "$TMP/rule-space" "$DEAL" > "$TMP/st_rule.tsv" 2> "$TMP/st_rule.log" \
    || { cat "$TMP/st_rule.log" "$TMP/st_rule.tsv"; fail "protoBaseST could not read the python-rule space"; }

python3 -I - "$TMP/rule.json" "$TMP/st_rule.tsv" <<'PY' || fail "the python-rule read differs (above)"
import json, sys
rc6 = json.load(open(sys.argv[1], encoding="utf-8"))
rows = {r[0]: r[1:] for r in (line.rstrip("\n").split("\t") for line in open(sys.argv[2], encoding="utf-8") if line.strip())}
want = {
    "modules": ["base erp_model erp_python_rule"],
    "matches": ["true"],
    "element": ["kind languages meaning name unit ", "computed", "python"],
    "read": ["PBNotSupportedError", "The computed attribute 'python_expected' of 'erp.Opportunity' is defined in "
                                    "Python; protoBaseST does not evaluate Python"],
    "entity": ["PBNotSupportedError", "The computed attribute 'python_expected' of 'erp.Opportunity' is defined in "
                                      "Python; protoBaseST does not evaluate Python"],
    "query": ["PBNotSupportedError", "The computed attribute 'python_expected' of 'erp.Opportunity' is defined in "
                                     "Python; protoBaseST does not evaluate Python"],
    "aggregate": ["PBNotSupportedError", "The computed attribute 'python_expected' of 'erp.Opportunity' is defined "
                                         "in Python; protoBaseST does not evaluate Python"],
}
bad = []
if rc6["modules"] != ["base", "erp_model", "erp_python_rule"]:
    bad.append(f"rc6 lists {rc6['modules']!r} in the python-rule database")
if rc6["query_rows"] != [{"python_expected": {"dec": "6000.0"}}]:
    bad.append(f"rc6's query selects {rc6['query_rows']!r}, not one row of 6000.0")
if rc6["aggregate_rows"] != [{"sum": {"dec": "6000.0"}}]:
    bad.append(f"rc6's aggregate query answers {rc6['aggregate_rows']!r}, not one row of the sum 6000.0")
if rc6["python_expected"] != {"dec": "6000.0"}:
    bad.append(f"rc6 reads deal 1's python_expected as {rc6['python_expected']!r}, not 6000.0")
for key, value in want.items():
    if rows.get(key) != value:
        bad.append(f"{key}: protoBaseST printed {rows.get(key)!r}, expected {value!r}")
for line in bad:
    print("FAIL " + line)
sys.exit(1 if bad else 0)
PY
echo "rc6 python computed ok (fixtures: 10 reads refused; erp_python_rule: catalog item matches, view, entity, query and aggregate reads refused where rc6 answers 6000.0)"
