"EXPECT: ok 15"
"What a semantic query is judged by before and beside its rows (plan phase 3, Task 15): the refusals before reading
 (a comparison or a computation across the kinds the catalog declares, a comparison with a value outside enforced
 values that can never hold), the diagnostics an answer carries (undeclared_value warnings, the mixed_units unit
 findings), rc6's diagnose, the rule caveats, the D101 reason of a refused step that only a qualified defined concept
 defines, and since with its definition_changed caveats (D105). Two parts.

 In memory, the rc6 tests that call the rules and diagnostics modules on models they build: the seven diagnostic
 codes; the rule caveat of an unchecked rule (its level described); a dependency shared by a chain of computed
 attributes walked once per query (depth 16: at most 68 walks, never 2**16); the fields definition_changes does not
 compare (an index, an on_delete, presentation and a rename) and those it does (a field it does not know, fail
 closed); and the module entries of a computed attribute implemented in Python only.

 Over spaces rc6's own tests built (the Task 15 rows of semantic_checklist.tsv and statements_checklist.tsv):
 ../interop/_rc6_entity_reads.sh record OUT checks runs those rc6 test functions with the rc6 venv and records every
 SemanticSession.query and diagnostics.diagnose call they make themselves (py_rc6_entity_reads.py, the set checks,
 pinned by count and SHA-256; the agent's query and check_query calls they make are counted as unrecorded, the agent
 surface being plan Task 18's). Each call is replayed here (_entityreplay.st) and compared whole with rc6's through
 compare_semantic.py --strict (explain and terms for presence only, then as JSON values). Then rc6's
 test_rc1_an_empty_subtype_removed_gives_no_caveat, which compares two catalogs read the other way round: the two
 versions of the space of test_rc1_an_empty_subtype_added_gives_no_caveat (before and after the install of dcn_sub),
 their verified models compared by PBSemanticRules definitionChanges both ways. Three recorded queries sum a computed
 attribute defined in Python, which protoBaseST refuses (P3-4): they are held out of the whole comparison, counted
 and pinned (3), and their definition_changed caveats, computed by the session without evaluating the attribute,
 are compared with rc6's.

 The ERP part (what chapters M5 and M6 assume) is semantic_query_checks_erp.st, a test of its own so that each
 fits the runner's 600 s.

 SKIP of the parts over rc6 spaces without the rc6 interop venv."

Import from: 'protobase'.
Import from: '_check'.
Import from: 'decimal'.
Import from: '_entityreplay'.
Import from: '_acmefixtures'.
Import from: '../conformance/_rc6_typed_args'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: 'protobase/modules/erp_rules'.

| c json model far tree caveats diamond reads a0 stage owner before after unknown element renamed computed
  checksTree replay made compared sameJson out labels request
  session older models trees caveat statements diagnostics held heldOut |
c := Check new.
json := (Import from: 'json') JSON.

"--- in memory -----------------------------------------------------------------------------------------------------"

c that: 'rc6 test_the_codes_are_the_five_of_the_spec_wrong_kind_and_not_computed: the diagnostic codes'
  is: PBSemanticDiagnosis codes
  equals: #('mixed_units' 'undeclared_value' 'wrong_direction' 'many_step' 'caveat' 'wrong_kind' 'not_computed').

"rc6 test_semantic_audits.py _far: a rule over the other record's n, its enforcement keys given."
far := [:aKeys | json parse: '{"modules": {}, "module_set": [], "entities": {"t.T": {"type_name": "t.T",
  "attributes": [{"name": "other", "target": "t.T", "cardinality": "0..1"}, {"name": "n", "value_type": "int"}],
  "constraints": [{"name": "far", "scope": "entity", "meaning": "The other one is positive",
    "expression": {"ast": [">", ["attr", "other", "n"], ["const", 0]]}' , aKeys , '}]}}}'].
tree := json parse: '{"from": ["root", "x"], "where": ["==", ["attr", "other"], ["const", null]]}'.
caveats := { far value: ', "enforced": false, "level": "warned"'. far value: '' } collect: [:aModel |
  (PBSemanticRules queryCaveats: aModel types: #('t.T') tree: tree reports: [Dictionary new]
    writeReports: [Dictionary new]) collect: [:each | { each at: 'level'. each at: 'paths' }]].
c that: 'rc6 test_caveats_never_present_an_unchecked_rule_as_checked: a warned rule and an enforced one this revision cannot enforce are described'
  is: caveats equals: #(#(#('described' #('/where/1'))) #(#('described' #('/where/1')))).

"rc6 test_semantic_caveat_dependencies.py _diamond(16): a<i> adds a<i-1> to itself, 16 levels over the field a0."
diamond := WriteStream on: String new.
diamond nextPutAll: '{"entities": {"t.T": {"attributes": [{"name": "a0", "value_type": "int"}'.
1 to: 16 do: [:i |
  diamond nextPutAll: ', {"name": "a' , i printString , '", "computed": true, "expression": {"ast": ["+", ["attr", "a'
    , (i - 1) printString , '"], ["attr", "a' , (i - 1) printString , '"]]}}'].
diamond nextPutAll: ']}}}'.
reads := PBTermReads on: ((json parse: diamond contents) at: 'entities').
reads walk: #('attr' 'a16') path: '/where' on: 't.T' prefix: #().
a0 := reads found select: [:read | read step = 'a0'].
c that: 'rc6 test_a_shared_dependency_is_walked_once_per_query: walks, the a0 reads under /where through a16, the steps read'
  is: { reads walks <= (4 * 16 + 4). a0 notEmpty.
    a0 allSatisfy: [:read | read path = '/where' and: [(read through last at: 'name') = 'a16']].
    (reads found collect: [:read | read step]) asSet = ((0 to: 16) collect: [:i | 'a' , i printString]) asSet }
  equals: #(true true true true).

"rc6 test_governance_an_index_and_an_on_delete_give_no_caveat: two catalogs that differ only there."
stage := '{"name": "stage", "kind": "field", "value_type": "str", "values": ["open", "won"]'.
owner := '{"name": "owner", "target": "t.R", "cardinality": "one", "inverse_cardinality": "many"'.
before := json parse: '{"entities": {"t.T": {"attributes": [' , stage , '}, ' , owner , '}]}, "t.R": {"attributes": []}}}'.
after := json parse: '{"entities": {"t.T": {"attributes": [' , stage , ', "indexed": true}, ' , owner
  , ', "on_delete": "cascade"}]}, "t.R": {"attributes": []}}}'.
unknown := json parse: '{"entities": {"t.T": {"attributes": [' , stage , ', "unknown_allowed": true}, ' , owner
  , '}]}, "t.R": {"attributes": []}}}'.
tree := json parse: '{"from": ["extent", "t.T"], "where": ["==", ["attr", "stage"], ["const", "open"]],
  "group_by": [["attr", "owner"]], "aggregate": ["count"]}'.
c that: 'rc6 test_governance_an_index_and_an_on_delete_give_no_caveat: none for an index and an on_delete, one for unknown_allowed'
  is: { (PBSemanticRules definitionChanges: after since: before types: #('t.T') tree: tree qualified: Dictionary new
      sinceQualified: Dictionary new) size.
    (PBSemanticRules definitionChanges: unknown since: before types: #('t.T') tree: tree qualified: Dictionary new
      sinceQualified: Dictionary new) collect: [:change | change changed] }
  equals: #(0 #(#('unknown_allowed'))).

"rc6 test_c1_a_presentation_change_and_a_rename_give_no_caveat."
element := '"kind": "field", "value_type": "decimal", "meaning": "m"'.
renamed := '{"name": "total", ' , element , ', "aliases": ["amount"], "storage": "amount", "label": {"en": "Total"},
  "help": {"en": "h"}, "synonyms": ["sum"], "examples": [1], "group": "g", "order": 1, "provenance": ["a", "b"]'.
before := json parse: '{"entities": {"t.T": {"attributes": [{"name": "amount", ' , element , ', "provenance": ["a"]}]}}}'.
after := json parse: '{"entities": {"t.T": {"attributes": [' , renamed , '}]}}}'.
unknown := json parse: '{"entities": {"t.T": {"attributes": [' , renamed , ', "future_field": true}]}}}'.
tree := json parse: '{"from": ["extent", "t.T"], "aggregate": ["sum", ["attr", "total"]]}'.
c that: 'rc6 test_c1_a_presentation_change_and_a_rename_give_no_caveat: none, then future_field (fail closed)'
  is: { (PBSemanticRules definitionChanges: after since: before types: #('t.T') tree: tree qualified: Dictionary new
      sinceQualified: Dictionary new) size.
    (PBSemanticRules definitionChanges: unknown since: before types: #('t.T') tree: tree qualified: Dictionary new
      sinceQualified: Dictionary new) collect: [:change | change changed] }
  equals: #(0 #(#('future_field'))).

"rc6 test_ri1_a_python_computed_still_compares_its_module_entries."
computed := [:aProvenance | PBSemanticRules definitionOf: (json parse:
  '{"name": "x", "kind": "computed", "languages": ["python"], "provenance": ' , aProvenance , '}')].
c that: 'rc6 test_ri1_a_python_computed_still_compares_its_module_entries: a statement id is no module entry, a module is'
  is: { PBSemanticRules same: (computed value: '["m1", "stmt#' , (String new: 32 withAll: $0) , '"]')
      as: (computed value: '["m1"]').
    PBSemanticRules same: (computed value: '["m1", "m2"]') as: (computed value: '["m1"]') }
  equals: #(true false).

(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].
checksTree := (OSProcess command: 'mktemp -d') trimSeparators.
replay := EntityReadReplay in: checksTree.
"Whether the key of each query answer of OUT/expected.jsonl and OUT/actual.jsonl is the same JSON value, key order
 aside (semantic_query_shape.st's check)."
sameJson := [:aDirectory :aKey |
  (OSProcess run: 'bash' arguments: { '-c'.
    'source ../interop/env_rc6.sh && "$PY_RC6" -I -c "$0" "$1" "$2"'.
    'import json, os, sys
d, key = sys.argv[1], sys.argv[2]
kinds = open(os.path.join(d, "calls.txt")).read().split() if os.path.exists(os.path.join(d, "calls.txt")) else None
pairs = zip(open(os.path.join(d, "expected.jsonl")), open(os.path.join(d, "actual.jsonl")))
bad = [i for i, (e, a) in enumerate(pairs) if (kinds is None or kinds[i] == "query") and "answer" in json.loads(e)
       and json.loads(e)["answer"][key] != json.loads(a)["answer"][key]]
print(bad)
sys.exit(1 if bad else 0)'.
    aDirectory. aKey }) exitCode = 0].
compared := [:aDirectory |
  | run |
  run := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'compare'. aDirectory }.
  run output displayNl.
  run exitCode = 0 ifFalse: [run errorOutput displayNl].
  run exitCode].
[
"--- the queries and diagnoses rc6's tests make (the set checks) ----------------------------------------------------"

made := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'record'. checksTree. 'checks' }.
made output displayNl.
made exitCode = 0 ifFalse: [made errorOutput displayNl].
c that: 'rc6 recorded the queries and diagnoses of its tests, as pinned' is: made exitCode equals: 0.
c that: 'the checks recording: calls, tests, pending, unrecorded (the agent''s calls, plan Task 18)'
  is: (made output lines detect: [:l | l beginsWith: 'recorded'] ifNone: [''])
  equals: 'recorded 131 reads of 123 tests (0 pending, 102 unrecorded)'.
c that: 'every recorded query and diagnose call is answered here' is: replay writeActual equals: replay requests size.
"Held out of the whole comparison, counted and pinned: the queries rc6 answers over a computed attribute defined in
 Python, which protoBaseST refuses (P3-4). Their definition_changed caveats, what the three rc6 tests assert of them
 beside the rows, are compared below, computed by the session without evaluating the attribute."
heldOut := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && "$PY_RC6" -I -c "$0" "$1"'.
  'import json, os, sys
d = sys.argv[1]
names = ("requests.jsonl", "expected.jsonl", "actual.jsonl", "labels.txt", "calls.txt")
rows = {n: open(os.path.join(d, n), encoding="utf-8").read().splitlines() for n in names}
held = [i for i, line in enumerate(rows["actual.jsonl"]) if "defined in Python; protoBaseST does not evaluate Python"
        in json.loads(line).get("refusal", {}).get("text", "") and "answer" in json.loads(rows["expected.jsonl"][i])]
with open(os.path.join(d, "held.jsonl"), "w", encoding="utf-8") as f:
    for i in held:
        caveats = json.loads(rows["expected.jsonl"][i])["answer"].get("caveats", [])
        f.write(json.dumps({"request": json.loads(rows["requests.jsonl"][i]), "label": rows["labels.txt"][i],
                            "expected": {"answer": {"caveats": caveats}}}, ensure_ascii=False) + "\n")
for n in names:
    open(os.path.join(d, n), "w", encoding="utf-8").write(
        "".join(line + "\n" for i, line in enumerate(rows[n]) if i not in held))
print(len(held))'.
  checksTree }.
c that: 'held out (P3-4): the queries over a computed attribute defined in Python'
  is: heldOut output trimSeparators equals: '3'.
c that: 'every query and diagnose call answers as rc6''s, refusals, diagnostics and caveats included (compare_semantic.py --strict)'
  is: (compared value: checksTree) equals: 0.
c that: 'every checked query plan is rc6''s (explain, key order aside)' is: (sameJson value: checksTree value: 'explain')
  equals: true.
c that: 'every checked query reads rc6''s terms (key order aside)' is: (sameJson value: checksTree value: 'terms')
  equals: true.

"rc6 test_rc1_an_empty_subtype_removed_gives_no_caveat: the two catalogs of the added test's space."
labels := (FileReference path: checksTree , '/labels.txt') contents lines.
request := (replay lines: 'requests.jsonl') at: (((1 to: labels size) detect: [:i | ((labels at: i) 
  beginsWith: 'unit/test_semantic_definition_changes.py::test_rc1_an_empty_subtype_added_gives_no_caveat')])).
session := replay sessionOf: request.
older := PBSemanticSession on: (session snapshot database snapshotAt: ((session snapshot database history)
  detect: [:entry | entry version = ((Rc6TypedArgs decode: (request at: 'tree')) at: 'since')])).
models := { older _verified. session _verified }.
trees := { json parse: '{"from": ["extent", "dcn.Deal"], "aggregate": ["sum", ["attr", "amount"]]}'.
  json parse: '{"from": ["extent", "dcn.Deal"], "aggregate": ["sum", ["attr", "pyscore"]]}' }.
c that: 'rc6 test_rc1_an_empty_subtype_removed_gives_no_caveat: no change either way, for amount and pyscore'
  is: (trees collect: [:aTree |
    { (PBSemanticRules definitionChanges: models first since: models last types: #('dcn.Deal') tree: aTree
        qualified: Dictionary new sinceQualified: Dictionary new) size.
      (PBSemanticRules definitionChanges: models last since: models first types: #('dcn.Deal') tree: aTree
        qualified: Dictionary new sinceQualified: Dictionary new) size }])
  equals: #(#(0 0) #(0 0)).

"The caveats of the three held-out queries (rc6 test_c1_a_new_default_and_i1_a_new_python_implementation_are_caveats,
 test_rc1_an_empty_subtype_added_gives_no_caveat and test_ri1_a_label_on_a_python_computed_gives_no_caveat): the
 session's definition caveats of the tree over the extent's type, since the version it names, compared whole with
 rc6's (compare_semantic.py --strict)."
held := replay lines: 'held.jsonl'.
out := WriteStream on: String new.
held do: [:h |
  | tree caveats line |
  session := replay sessionOf: (h at: 'request').
  tree := Rc6TypedArgs decode: ((h at: 'request') at: 'tree').
  caveats := session _definitionCaveats: tree types: { (tree at: 'from') last } model: session _verified
    since: (session _sinceVersion: (tree at: 'since')).
  line := Dictionary new.
  line at: 'answer' put: (Dictionary new at: 'caveats' put: caveats; yourself).
  PBSemanticJson writeJson: (PBSemanticJson toJson: line) on: out.
  out nextPutAll: (String with: Character lf)].
(FileReference path: checksTree , '/held-actual.jsonl') contents: out contents.
out := WriteStream on: String new.
held do: [:h | PBSemanticJson writeJson: (h at: 'expected') on: out. out nextPutAll: (String with: Character lf)].
(FileReference path: checksTree , '/held-expected.jsonl') contents: out contents.
made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && "$PY_RC6" -I ../interop/compare_semantic.py "$1/held-expected.jsonl" "$1/held-actual.jsonl" --strict'.
  'compare'. checksTree }.
made output displayNl.
c that: 'the definition caveats of the queries over a computed attribute defined in Python are rc6''s'
  is: { held size. made exitCode } equals: #(3 0).

c report displayNl]
  ensure: [
    replay close.
    (FileReference path: checksTree) deleteAll].
