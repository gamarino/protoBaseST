"EXPECT: ok 35"
"The declarations of S1-D that the composition's rc6 tests check before anything is composed (plan phase 3,
 Task 8): rc6 refuses these in its Python declarations (descriptors.py, semantic/__init__.py) and the recorded
 compose vectors (catalog_model.st) never see them, so each rc6 test is ported here in the Smalltalk spelling, its
 refusal PBValidationError holding the text rc6's test matches. The labels are 'rc6 <function>'; the parametrized
 tests check every parameter under one label. Also the field tables of a Role record and the key and the
 presentation a subtype inherits in the catalog vector (catalog_model.json)."
Import from: 'protobase'.
Import from: '_check'.

| c period relation fields entities order rush attributeFields roleFields |
c := Check new.

"--- test_semantic_valid_time.py::test_the_validity_descriptor_checks_its_arguments ---"
period := PBValidity default.
c that: 'rc6 test_the_validity_descriptor_checks_its_arguments'
  is: { period kind. period start. period end } equals: #('date' 'valid_from' 'valid_to').
c that: 'rc6 test_the_validity_descriptor_checks_its_arguments' signals: PBValidationError
  containing: '''date'' or ''datetime''' during: [PBValidity with: { 'kind' -> 'time' }].
c that: 'rc6 test_the_validity_descriptor_checks_its_arguments' signals: PBValidationError
  containing: 'two different fields' during: [PBValidity with: { 'start' -> 'at'. 'end' -> 'at' }].
c that: 'rc6 test_the_validity_descriptor_checks_its_arguments' signals: PBValidationError
  containing: 'name' during: [PBValidity with: { 'start' -> '' }].

"--- test_semantic_rules.py: a level ---"
c that: 'rc6 test_a_level_on_an_enforced_invariant_is_refused' signals: PBValidationError during: [
  PBInvariant expression: 'x > 0' with: { 'meaning' -> 'm'. 'enforced' -> true. 'level' -> 'warned' }].
c that: 'rc6 test_a_level_is_one_of_the_levels' signals: PBValidationError containing: 'level' during: [
  PBInvariant expression: 'x > 0' with: { 'meaning' -> 'm'. 'enforced' -> false. 'level' -> 'refused' }].
c that: 'rc6 test_a_level_is_one_of_the_levels'
  is: (((PBInvariant expression: 'x > 0' with: { 'meaning' -> 'm'. 'enforced' -> false. 'level' -> 'audited' })
    element: 'entity') at: 'level')
  equals: 'audited'.
c that: 'rc6 test_a_level_is_one_of_the_levels'
  is: ((((PBInvariant expression: 'x > 0' with: { 'meaning' -> 'm'. 'enforced' -> false }) element: 'entity')
    includesKey: 'level'))
  equals: false.

"--- test_semantic_uml.py: bounds ---"
#('5..2' '1..1' '0..0' '1..x' '-1..3' 'one-to-many-to-one' '2..5-to' '02..5' '1..* ') do: [:cardinality |
  c that: 'rc6 test_a_malformed_bound_is_refused' signals: PBValidationError containing: 'cardinality' during: [
    PBRelationDescriptor named: 'wheels' target: 'acme.uml.Wheel' with: { 'cardinality' -> cardinality }]].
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
c that: 'rc6 test_an_enforced_enumeration_is_named' signals: PBValidationError containing: 'named' during: [
  PBEnum values: #('a' 'b') with: { 'enforced' -> true }].
c that: 'rc6 test_an_enforced_enumeration_is_named' signals: PBValidationError containing: 'name' during: [
  PBEnum values: #('a' 'b') with: { 'name' -> 'Priority' }].
c that: 'rc6 test_an_enforced_enumeration_refuses_a_default_outside_it' signals: PBValidationError
  containing: 'default' during: [
    PBFieldDescriptor named: 'p' type: (PBEnum values: #('a' 'b') with: { 'name' -> 'x.E'. 'enforced' -> true })
      with: { 'default' -> 'c' }].
{ { { 'A' -> #('Z') }. '''Z''' }. { { 'Z' -> #('A') }. '''Z''' }. { { 'A' -> #() }. 'final' }.
  { { 'A' -> #('H' 'H') }. 'twice' }. { { 'A' -> 'H' }. 'list' } } do: [:case |
  c that: 'rc6 test_a_malformed_lifecycle_is_refused' signals: PBValidationError containing: case last during: [
    PBFieldDescriptor named: 's' type: (PBEnum values: #('A' 'H')) with: { 'transitions' -> case first }]].
c that: 'rc6 test_a_lifecycle_needs_declared_values' signals: PBValidationError containing: 'Enum' during: [
  PBFieldDescriptor named: 's' type: 'str' with: { 'transitions' -> { 'a' -> #('b') } }].

"--- test_semantic_lineage.py::test_the_descriptors_take_the_lineage_binding ---"
c that: 'rc6 test_the_descriptors_take_the_lineage_binding'
  is: { ((PBRoleDescriptor named: 'price' target: 'acme.ln.Price' with: { 'binding' -> 'lineage' }) element) at: 'binding'.
    ((PBRelationDescriptor named: 'price' target: 'acme.ln.Price' with: { 'cardinality' -> '0..1'. 'binding' -> 'lineage' })
      element) at: 'binding' }
  equals: #('lineage' 'lineage').
c that: 'rc6 test_the_descriptors_take_the_lineage_binding' signals: PBValidationError containing: 'lineage' during: [
  PBRoleDescriptor named: 'price' target: 'acme.ln.Price' with: { 'binding' -> 'successor' }].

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
