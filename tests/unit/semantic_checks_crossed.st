"EXPECT: ok 26"
"The rows of Task 11's deferred-rows round crossed as entity-write cases (phase 5, Task 11; the coordinator's ruling:
 no row stays deferred 11). The cases (tests/fixtures/entity_write_cases.json, group 'task11_rows') run on both sides
 (_entitycases.st, tests/interop/py_rc6_entity_writes.py) and the outcome of every step is compared exactly. They
 port, each with rc6's own steps over rc6's own modules:
   test_semantic_extent.py and test_semantic_extent_concurrency.py (over acme_sales and acme_rush): an extent sees the
     transaction's own new entities, and a commit that relied on the extent conflicts with a concurrent creation of
     the type or a subtype, or a change of a member, never with a change outside the family;
   test_semantic_unknown.py and test_semantic_notes.py: UNKNOWN without the opt-in, an undeclared name;
   test_semantic_expression_kinds.py: a decimal division installs and evaluates;
   test_semantic_constraints.py: an informative invariant is not enforced; a direct write conflicts with a
     concurrent install that adds an invariant and its retry is refused, a read-only transaction does not conflict;
   test_semantic_uml.py, test_semantic_value_types.py, test_semantic_value_types_concurrency.py and
     test_semantic_relationship_rules.py: the install audits and value-type checks, several over a database an
     earlier writer left (its Module items unmarked: rc6 writes it, py_rc6_entity_writes.py seed, since no install
     of this revision leaves them unmarked; the case's steps then run over it on both sides).
 The rows whose observation is no step of the case language are crossed in tests/unit/semantic_rows_probed.st.
 Group 'task11_fr1' (fix round 1, module ew_intents): an intent whose result is its receiver (rc6's return self:
 here the context or its record) or a record of its type answers the target's current version, as rc6's
 Operations.invoke does (entities.py:2132), through the session and through a version."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

"rc6 acme_ill_kinded.py's acme_decimal_ratio, as tests/fixtures/modules/semantic_fixtures.st declares it. That file
 also declares acme_unknown, which _acmefixtures.st (imported by _entitycases.st) declares too, and a registry module
 name has one declaration in a process: this test declares the one module it needs instead of importing the file."
PBModule subclass: #CrossedDecimalRatioModule.
CrossedDecimalRatioModule class >> moduleName ^ 'acme_decimal_ratio'.
CrossedDecimalRatioModule class >> depends ^ #('acme_sales').
CrossedDecimalRatioModule class >> extensions ^ { CrossedDecimalRatio }.
PBExtension subclass: #CrossedDecimalRatio.
CrossedDecimalRatio class >> extends ^ 'acme.sales.Customer'.
CrossedDecimalRatio class >> descriptors
  ^ { PBFieldDescriptor named: 'plot' type: 'decimal' with: { 'meaning' -> 'The floor area of the customer''s shop' }.
      PBFieldDescriptor named: 'beds' type: 'int' with: { 'meaning' -> 'How many shelf rows the shop has' }.
      PBComputedDescriptor named: 'per_bed' expression: 'plot / beds' with: { 'meaning' -> 'The floor area per row' } }.

| c scratch tree cases mine theirs caseOf |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/checks-crossed.XXXXXX' }) output trimSeparators.
cases := '../fixtures/entity_write_cases.json'.
mine := EntityCases run: cases group: 'task11_rows' in: tree.
theirs := EntityCases rc6: cases group: 'task11_rows'.
c that: 'rc6 ran the cases of the group task11_rows' is: (theirs notNil and: [theirs size = mine size]) equals: true.
caseOf := [:name | | a b |
  a := mine detect: [:x | x first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:x | x first = name] ifNone: [{ name. #('<missing>') }].
  EntityCases differences: { a } from: { b }].
c that: 'rc6 test_an_extent_inside_a_transaction_sees_its_own_new_entities: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'extent_inside_a_transaction_sees_its_own_new_entities') equals: #().
c that: 'rc6 test_a_new_entity_of_the_type_conflicts_a_commit_that_relied_on_the_extent: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'extent_new_entity_of_the_type_conflicts_a_commit_that_relied_on_it') equals: #().
c that: 'rc6 test_a_new_entity_of_a_subtype_conflicts_it_too: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'extent_new_entity_of_a_subtype_conflicts_it_too') equals: #().
c that: 'rc6 test_a_change_of_a_member_conflicts_it: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'extent_change_of_a_member_conflicts_it') equals: #().
c that: 'rc6 test_a_change_outside_the_family_does_not_conflict_it: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'extent_change_outside_the_family_does_not_conflict_it') equals: #().
c that: 'rc6 test_unknown_without_the_opt_in_is_refused: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'unknown_without_the_opt_in_is_refused') equals: #().
c that: 'rc6 test_a_plain_write_of_an_undeclared_name_is_still_refused: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'plain_write_of_an_undeclared_name_is_still_refused') equals: #().
c that: 'rc6 test_the_same_division_over_a_decimal_field_installs_and_evaluates: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'decimal_division_installs_and_evaluates') equals: #().
c that: 'rc6 test_informative_constraint_is_not_enforced: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'informative_constraint_is_not_enforced') equals: #().
c that: 'rc6 test_a_direct_write_conflicts_with_a_concurrent_install_that_adds_an_invariant: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'direct_write_conflicts_with_a_concurrent_install_that_adds_an_invariant') equals: #().
c that: 'rc6 test_a_direct_read_only_transaction_does_not_conflict_with_an_install: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'direct_read_only_transaction_does_not_conflict_with_an_install') equals: #().
c that: 'rc6 test_an_invariant_whose_evaluation_is_refused_counts_the_entity_as_a_violator: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'uml_invariant_whose_evaluation_is_refused_counts_the_entity') equals: #().
c that: 'rc6 test_an_int_is_widened_losslessly_into_a_decimal_or_a_float_field: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'value_int_widened_into_a_decimal_or_a_float_field') equals: #().
c that: 'rc6 test_a_lossy_or_cross_kind_value_is_refused: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'value_lossy_or_cross_kind_refused') equals: #().
c that: 'rc6 test_a_described_field_widens_an_int_too_and_stores_any_other_value: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'value_described_field_widens_an_int_and_stores_any_other_value') equals: #().
c that: 'rc6 test_a_huge_int_into_a_float_field_is_a_value_type_refusal: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'value_huge_int_into_a_float_field_refused') equals: #().
c that: 'rc6 test_an_install_that_enforces_a_stored_value_type_audits_the_stored_entities: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'value_install_enforcing_a_stored_value_type_audits_the_stored_entities') equals: #().
c that: 'rc6 test_an_install_checks_the_transactions_own_writes_at_commit: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'value_install_checks_the_transactions_own_writes_at_commit') equals: #().
c that: 'rc6 test_an_install_of_a_new_field_over_stored_entities_is_audited_too: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'value_install_of_a_new_field_over_stored_entities_is_audited_too') equals: #().
c that: 'rc6 test_a_write_of_another_kind_committed_first_conflicts_the_install: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'value_write_of_another_kind_committed_first_conflicts_the_install') equals: #().
c that: 'rc6 test_an_upgrade_never_enforces_a_stored_relationship_invariant: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'rules_upgrade_never_enforces_a_stored_relationship_invariant') equals: #().
c that: 'rc6 test_an_install_restating_a_stored_unmarked_invariant_audits_the_atoms: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'rules_install_restating_a_stored_unmarked_invariant_audits_the_atoms') equals: #().
c that: 'rc6 test_a_restating_install_binds_the_atoms_its_transaction_relates: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'rules_restating_install_binds_the_atoms_its_transaction_relates') equals: #().
c that: 'rc6 test_a_concurrent_violating_relate_conflicts_the_restating_install: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'rules_concurrent_violating_relate_conflicts_the_restating_install') equals: #().
mine := EntityCases run: cases group: 'task11_fr1' in: tree.
theirs := EntityCases rc6: cases group: 'task11_fr1'.
c that: 'rc6 Operations.invoke: an intent answering its receiver or a record of its class answers the target''s current version, every step as rc6''s'
  is: (EntityCases differences: mine from: (theirs ifNil: [#()])) equals: #().
c report displayNl.
