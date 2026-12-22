"EXPECT: ok 20"
"What a semantic query is judged by before and beside its rows (plan phase 3, Task 15): the refusals before reading
 (a comparison or a computation across the kinds the catalog declares, a comparison with a value outside enforced
 values that can never hold), the diagnostics an answer carries (undeclared_value warnings, the mixed_units unit
 findings), rc6's diagnose, the rule caveats, the D101 reason of a refused step that only a qualified defined concept
 defines, and since with its definition_changed caveats (D105). Three parts.

 In memory, the rc6 tests that call the rules and diagnostics modules on models they build: the seven diagnostic
 codes; the rule caveat of an unchecked rule (its level described); a dependency shared by a chain of computed
 attributes walked once per query (depth 16: at most 68 walks, never 2**16); the fields definition_changes does not
 compare (an index, an on_delete, presentation and a rename) and those it does (a field it does not know, fail
 closed); and the module entries of a computed attribute implemented in Python only.

 Over spaces rc6's own tests built (the Task 15 rows of semantic_checklist.tsv and statements_checklist.tsv, but
 test_semantic_diagnostics.py's, which semantic_query_diagnostics.st and semantic_query_enforced.st replay so that
 each test fits the runner's 600 s): ../interop/_rc6_entity_reads.sh record OUT checks runs those rc6 test functions
 with the rc6 venv and records every SemanticSession.query and diagnostics.diagnose call they make themselves
 (py_rc6_entity_reads.py, the set checks, pinned by count and SHA-256; the agent's query and check_query calls they
 make are counted as unrecorded, the agent surface being plan Task 18's). Each call is replayed here
 (_entityreplay.st, _querychecks.st) and compared whole with rc6's through compare_semantic.py --strict (explain and
 terms for presence only, then as JSON values). Three recorded queries sum a computed attribute defined in Python,
 which protoBaseST refuses (P3-4): they are held out of the whole comparison, counted and pinned (3), and their
 definition_changed caveats, computed by the session without evaluating the attribute, are compared with rc6's.

 Then the direct calls rc6's tests make into rules over the catalogs of the spaces they built (QueryChecks
 catalogsOf:replay:, the version a test's since names and the version its query read): definition_changes in
 test_rc1_an_empty_subtype_removed_gives_no_caveat (the added test's catalogs, read the other way round),
 test_rc1_a_subtype_that_restates_amount_gives_a_caveat_on_the_subtype and both test_r2i1 tests (with the leaf's
 inherited copy of score), and query_caveats in test_caveats_follow_aggregates_and_roles_to_the_type_they_read.

 The ERP part (what chapters M5 and M6 assume) is semantic_query_checks_erp.st.

 SKIP of the parts over rc6 spaces without the rc6 interop venv."

Import from: 'protobase'.
Import from: '_check'.
Import from: 'decimal'.
Import from: '_entityreplay'.
Import from: '_querychecks'.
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
  checksTree replay made out request session models trees held changesOf r2i1 rule |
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
"rc6's rules.definition_changes(a, b, types, tree, {}, {}) over two verified models: { element. changed } each."
changesOf := [:a :b :aTypes :aTree |
  ((PBSemanticRules definitionChanges: a since: b types: aTypes tree: aTree qualified: Dictionary new
    sinceQualified: Dictionary new) collect: [:change | { change element. change changed asArray }]) asArray].
[
"--- the queries and diagnoses rc6's tests make (the set checks) ----------------------------------------------------"

made := QueryChecks record: checksTree set: 'checks'.
c that: 'rc6 recorded the queries and diagnoses of its tests, as pinned' is: made exitCode equals: 0.
c that: 'the checks recording: calls, tests, pending, unrecorded (the agent''s calls, plan Task 18)'
  is: (QueryChecks recordedLine: made) equals: 'recorded 80 reads of 74 tests (0 pending, 38 unrecorded)'.
c that: 'every recorded query and diagnose call is answered here' is: replay writeActual equals: replay requests size.
"Held out of the whole comparison, counted and pinned: the queries rc6 answers over a computed attribute defined in
 Python, which protoBaseST refuses (P3-4). Their definition_changed caveats, what the three rc6 tests assert of them
 beside the rows, are compared below, computed by the session without evaluating the attribute."
c that: 'held out (P3-4): the queries over a computed attribute defined in Python'
  is: (QueryChecks holdOutPython: checksTree) equals: 3.
c that: 'every query and diagnose call answers as rc6''s, refusals, diagnostics and caveats included (compare_semantic.py --strict)'
  is: (QueryChecks compare: checksTree) equals: 0.
c that: 'every checked query plan is rc6''s (explain, key order aside)'
  is: (QueryChecks sameJson: checksTree key: 'explain') equals: true.
c that: 'every checked query reads rc6''s terms (key order aside)'
  is: (QueryChecks sameJson: checksTree key: 'terms') equals: true.

"--- the direct rules calls of rc6's tests, over the catalogs of the spaces they built --------------------------------"

"rc6 test_rc1_an_empty_subtype_removed_gives_no_caveat: the two catalogs of the added test's space."
models := QueryChecks catalogsOf: (QueryChecks request:
  'unit/test_semantic_definition_changes.py::test_rc1_an_empty_subtype_added_gives_no_caveat' in: replay) replay: replay.
trees := { json parse: '{"from": ["extent", "dcn.Deal"], "aggregate": ["sum", ["attr", "amount"]]}'.
  json parse: '{"from": ["extent", "dcn.Deal"], "aggregate": ["sum", ["attr", "pyscore"]]}' }.
c that: 'rc6 test_rc1_an_empty_subtype_removed_gives_no_caveat: no change either way, for amount and pyscore'
  is: (trees collect: [:aTree |
    { (changesOf value: models first value: (models at: 2) value: #('dcn.Deal') value: aTree) size.
      (changesOf value: (models at: 2) value: models first value: #('dcn.Deal') value: aTree) size }])
  equals: #(#(0 0) #(0 0)).

"rc6 test_rc1_a_subtype_that_restates_amount_gives_a_caveat_on_the_subtype: [removed] = definition_changes(then, now)."
models := QueryChecks catalogsOf: (QueryChecks request:
  'unit/test_semantic_definition_changes.py::test_rc1_a_subtype_that_restates_amount_gives_a_caveat_on_the_subtype'
  in: replay) replay: replay.
c that: 'rc6 test_rc1_a_subtype_that_restates_amount_gives_a_caveat_on_the_subtype: definition_changes(then, now) is dcn.Rich.amount, unit'
  is: (changesOf value: models first value: (models at: 2) value: #('dcn.Deal') value: trees first)
  equals: #(#('dcn.Rich.amount' #('unit'))).

"rc6 test_r2i1_an_empty_subtype_under_a_restating_parent_gives_no_caveat[0..2] (dcm_leaf, dcm_mi1, dcm_mi2): the
 leaf's copy of score is B's (inherited from dcm.A, its expression B's * 10), and no change either way."
tree := json parse: '{"from": ["extent", "dcm.A"], "aggregate": ["sum", ["attr", "score"]]}'.
r2i1 := #(#('0' 'dcm.C') #('1' 'dcm.D') #('2' 'dcm.E')) collect: [:each | | copies |
  models := QueryChecks catalogsOf: (QueryChecks request:
    'unit/test_semantic_definition_changes.py::test_r2i1_an_empty_subtype_under_a_restating_parent_gives_no_caveat['
      , each first , ']' in: replay) replay: replay.
  copies := (((((models at: 2) at: 'entities') at: each last) at: 'attributes') select: [:e | (e at: 'name') = 'score'])
    asArray.
  { copies size. (copies first at: 'inherited_from').
    (PBStatements repr: (copies first at: 'expression')) includesSubstring: '10'.
    changesOf value: (models at: 2) value: models first value: #('dcm.A') value: tree.
    changesOf value: models first value: (models at: 2) value: #('dcm.A') value: tree }].
c that: 'rc6 test_r2i1_an_empty_subtype_under_a_restating_parent_gives_no_caveat[0, 1, 2]: B''s copy under A''s name, no change either way'
  is: r2i1 asArray equals: #(#(1 'dcm.A' true #() #()) #(1 'dcm.A' true #() #()) #(1 'dcm.A' true #() #())).

"rc6 test_r2i1_a_subtype_that_restates_again_under_a_restating_parent_gives_a_caveat (dcm_rich)."
models := QueryChecks catalogsOf: (QueryChecks request:
  'unit/test_semantic_definition_changes.py::test_r2i1_a_subtype_that_restates_again_under_a_restating_parent_gives_a_caveat'
  in: replay) replay: replay.
c that: 'rc6 test_r2i1_a_subtype_that_restates_again_under_a_restating_parent_gives_a_caveat: definition_changes(then, now) is dcm.F.score, expression'
  is: (changesOf value: models first value: (models at: 2) value: #('dcm.A') value: tree)
  equals: #(#('dcm.F.score' #('expression'))).

"rc6 test_caveats_follow_aggregates_and_roles_to_the_type_they_read: three direct query_caveats calls over the
 catalog of the space its query read (acme.core.Company)."
session := replay sessionOf: (QueryChecks request:
  'unit/test_semantic_audits.py::test_caveats_follow_aggregates_and_roles_to_the_type_they_read' in: replay).
rule := 'acme.catalog.Product.positive_price'.
caveats := #(
  '{"from": ["root", "x"], "where": [">", ["sum", "products", ["attr", "list_price"]], ["const", 0]]}'
  '{"from": ["root", "x"], "group_by": [["sum", ["via", ["self"], "products"], ["attr", "list_price"]]]}'
  '{"from": ["root", "x"], "where": [">", ["attr", "name"], ["const", "a"]]}') collect: [:aText |
    ((PBSemanticRules queryCaveats: session _verified types: #('acme.core.Company') tree: (json parse: aText)
      reports: [Dictionary new] writeReports: [Dictionary new])
      collect: [:each | { each at: 'rule'. (each at: 'paths') asArray }]) asArray].
c that: 'rc6 test_caveats_follow_aggregates_and_roles_to_the_type_they_read: query_caveats of a sum in a where, through a via in a group_by, and of no rule'
  is: caveats asArray equals: { { { rule. #('/where/1/2') } }. { { rule. #('/group_by/0/2') } }. #() }.

"The caveats of the three held-out queries (rc6 test_c1_a_new_default_and_i1_a_new_python_implementation_are_caveats,
 test_rc1_an_empty_subtype_added_gives_no_caveat and test_ri1_a_label_on_a_python_computed_gives_no_caveat): the
 session's definition caveats of the tree over the extent's type, since the version it names, compared whole with
 rc6's (compare_semantic.py --strict)."
held := replay lines: 'held.jsonl'.
"The types are derived as the engine derives them only for an extent origin, so every held-out query must read one."
c that: 'every held-out query reads an extent, whose type the caveats are taken over'
  is: (held allSatisfy: [:h | ((Rc6TypedArgs decode: ((h at: 'request') at: 'tree')) at: 'from') first = 'extent'])
  equals: true.
out := WriteStream on: String new.
held do: [:h |
  | heldTree line |
  session := replay sessionOf: (h at: 'request').
  heldTree := Rc6TypedArgs decode: ((h at: 'request') at: 'tree').
  line := Dictionary new.
  line at: 'answer' put: (Dictionary new
    at: 'caveats' put: (session _definitionCaveats: heldTree types: { (heldTree at: 'from') last } model: session _verified
      since: (session _sinceVersion: (heldTree at: 'since')));
    yourself).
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
