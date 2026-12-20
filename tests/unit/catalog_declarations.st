"EXPECT: ok 44"
"The declarations of S1-D that the composition's rc6 tests check before anything is composed (plan phase 3,
 Task 8): rc6 refuses these in its Python declarations (descriptors.py, semantic/__init__.py), so no call into the
 composition records them; each rc6 test is ported here in the Smalltalk spelling, and each refusal is compared
 whole with the one rc6 gave while its test ran (the compose vectors record it), through decision P3-5's class
 and text mappings (_rc6refusal.st; the element name P2-21 (d) adds is a row of rc6_refusal_texts.tsv). The labels are 'rc6 <function>'; the parametrized
 tests check every parameter under one label. Also the field tables of a Role record and the key and the
 presentation a subtype inherits in the catalog vector (catalog_model.json)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_rc6refusal'.

| c period relation fields entities order rush attributeFields roleFields recorded check |
c := Check new.

"What rc6 refused while its test ran: the test's 'raises' in the compose vectors (py_rc6_compose_vectors.py records
 every refusal a pytest.raises catches, in order). check value: label value: test id value: blocks (check) checks that
 the test refused as many times as there are blocks, and that the i-th block signals the i-th refusal, its class
 the counterpart and its text whole (Rc6Refusal, decision P3-5)."
recorded := Dictionary new.
(((Import from: 'json') JSON parse: '../conformance/vectors-compose/cases.json' asFileReference contents) at: 'tests')
  do: [:test | recorded at: (test at: 'id') put: (test at: 'raises')].
check := [:label :id :blocks |
  | raises |
  raises := recorded at: id ifAbsent: [#()].
  c that: label , ' (refusals recorded)' is: raises size equals: blocks size.
  blocks doWithIndex: [:block :i |
    c that: label
      is: (i > raises size ifTrue: ['no recorded refusal'] ifFalse: [Rc6Refusal differenceDuring: block from: (raises at: i)])
      equals: nil]].

"--- test_semantic_valid_time.py::test_the_validity_descriptor_checks_its_arguments ---"
period := PBValidity default.
c that: 'rc6 test_the_validity_descriptor_checks_its_arguments'
  is: { period kind. period start. period end } equals: #('date' 'valid_from' 'valid_to').
check value: 'rc6 test_the_validity_descriptor_checks_its_arguments'
  value: 'unit/test_semantic_valid_time.py::test_the_validity_descriptor_checks_its_arguments' value: {
    [PBValidity with: { 'kind' -> 'time' }].
    [PBValidity with: { 'start' -> 'at'. 'end' -> 'at' }].
    [PBValidity with: { 'start' -> '' }] }.

"--- test_semantic_rules.py: a level ---"
check value: 'rc6 test_a_level_on_an_enforced_invariant_is_refused'
  value: 'unit/test_semantic_rules.py::test_a_level_on_an_enforced_invariant_is_refused' value: {
    [PBInvariant expression: 'x > 0' with: { 'meaning' -> 'm'. 'enforced' -> true. 'level' -> 'warned' }] }.
check value: 'rc6 test_a_level_is_one_of_the_levels'
  value: 'unit/test_semantic_rules.py::test_a_level_is_one_of_the_levels' value: {
    [PBInvariant expression: 'x > 0' with: { 'meaning' -> 'm'. 'enforced' -> false. 'level' -> 'refused' }] }.
c that: 'rc6 test_a_level_is_one_of_the_levels'
  is: (((PBInvariant expression: 'x > 0' with: { 'meaning' -> 'm'. 'enforced' -> false. 'level' -> 'audited' })
    element: 'entity') at: 'level')
  equals: 'audited'.
c that: 'rc6 test_a_level_is_one_of_the_levels'
  is: ((((PBInvariant expression: 'x > 0' with: { 'meaning' -> 'm'. 'enforced' -> false }) element: 'entity')
    includesKey: 'level'))
  equals: false.

"--- test_semantic_uml.py: bounds (the parameters in rc6's order) ---"
check value: 'rc6 test_a_malformed_bound_is_refused'
  value: 'unit/test_semantic_uml.py::test_a_malformed_bound_is_refused'
  value: (#('5..2' '1..1' '0..0' '1..x' '-1..3' 'one-to-many-to-one' '2..5-to' '02..5' '1..* ') collect: [:cardinality |
    [PBRelationDescriptor named: 'wheels' target: 'acme.uml.Wheel' with: { 'cardinality' -> cardinality }]]).
{ { 'many-to-2..5'. '2..5'. 'many' }. { 'one-to-1..20'. '1..20'. 'one' }. { '3..*'. '3..*'. nil }.
  { '0..4'. '0..4'. nil }. { '1..*-to-0..1'. '0..1'. '1..*' } } do: [:case |
  relation := PBRelationDescriptor named: 'wheels' target: 'acme.uml.Wheel'
    with: (((case at: 1) includesSubstring: '-to-')
      ifTrue: [{ 'cardinality' -> (case at: 1). 'inverse' -> 'x' }]
      ifFalse: [{ 'cardinality' -> (case at: 1) }]).
  fields := relation element.
  c that: 'rc6 test_the_bound_spellings'
    is: { fields at: 'cardinality' ifAbsent: [nil]. fields at: 'inverse_cardinality' ifAbsent: [nil] }
    equals: { case at: 2. case at: 3 }].

"--- test_semantic_uml.py: enumerations and lifecycles ---"
check value: 'rc6 test_an_enforced_enumeration_is_named'
  value: 'unit/test_semantic_uml.py::test_an_enforced_enumeration_is_named' value: {
    [PBEnum values: #('a' 'b') with: { 'enforced' -> true }].
    [PBEnum values: #('a' 'b') with: { 'name' -> 'Priority' }] }.
check value: 'rc6 test_an_enforced_enumeration_refuses_a_default_outside_it'
  value: 'unit/test_semantic_uml.py::test_an_enforced_enumeration_refuses_a_default_outside_it' value: {
    [PBFieldDescriptor named: 'p' type: (PBEnum values: #('a' 'b') with: { 'name' -> 'x.E'. 'enforced' -> true })
      with: { 'default' -> 'c' }] }.
check value: 'rc6 test_a_malformed_lifecycle_is_refused'
  value: 'unit/test_semantic_uml.py::test_a_malformed_lifecycle_is_refused'
  value: ({ { 'A' -> #('Z') }. { 'Z' -> #('A') }. { 'A' -> #() }. { 'A' -> #('H' 'H') }. { 'A' -> 'H' } } collect: [:transitions |
    [PBFieldDescriptor named: 's' type: (PBEnum values: #('A' 'H')) with: { 'transitions' -> transitions }]]).
check value: 'rc6 test_a_lifecycle_needs_declared_values'
  value: 'unit/test_semantic_uml.py::test_a_lifecycle_needs_declared_values' value: {
    [PBFieldDescriptor named: 's' type: 'str' with: { 'transitions' -> { 'a' -> #('b') } }] }.

"--- test_semantic_lineage.py::test_the_descriptors_take_the_lineage_binding ---"
c that: 'rc6 test_the_descriptors_take_the_lineage_binding'
  is: { ((PBRoleDescriptor named: 'price' target: 'acme.ln.Price' with: { 'binding' -> 'lineage' }) element) at: 'binding'.
    ((PBRelationDescriptor named: 'price' target: 'acme.ln.Price' with: { 'cardinality' -> '0..1'. 'binding' -> 'lineage' })
      element) at: 'binding' }
  equals: #('lineage' 'lineage').
check value: 'rc6 test_the_descriptors_take_the_lineage_binding'
  value: 'unit/test_semantic_lineage.py::test_the_descriptors_take_the_lineage_binding' value: {
    [PBRoleDescriptor named: 'price' target: 'acme.ln.Price' with: { 'binding' -> 'successor' }] }.

"--- test_catalog_atoms.py::test_role_fields_are_the_attribute_fields_minus_the_value_ones_plus_its_own ---"
attributeFields := PBCatalogAttribute fieldOrder asSet.
roleFields := PBCatalogRole fieldOrder asSet.
c that: 'rc6 test_role_fields_are_the_attribute_fields_minus_the_value_ones_plus_its_own'
  is: roleFields
  equals: ((attributeFields reject: [:f | #('kind' 'value_type' 'values' 'default' 'unit' 'expression' 'unknown_allowed'
      'enumeration' 'transitions' 'value_type_enforced') includes: f])
    addAll: #('target' 'inverse' 'cardinality' 'inverse_cardinality' 'participant' 'ordered' 'index_by' 'binding'
      'on_delete');
    yourself).

"--- test_catalog_atoms.py::test_a_subtype_inherits_the_key_but_not_the_presentation (catalog_model.json) ---"
entities := ((Import from: 'json') JSON parse: '../conformance/rc6/catalog_model.json' asFileReference contents) at: 'entities'.
order := entities at: 'conformance.sales.Order'.
rush := entities at: 'conformance.sales.RushOrder'.
c that: 'rc6 test_a_subtype_inherits_the_key_but_not_the_presentation'
  is: { (rush at: 'key') = (order at: 'key'). rush includesKey: 'synonyms'. (rush at: 'label') = (order at: 'label').
    (rush at: 'meaning') = (order at: 'meaning') }
  equals: { true. false. false. false }.
c report displayNl.
