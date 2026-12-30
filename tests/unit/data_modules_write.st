"EXPECT: ok 18"
"Data modules (phase 5, Task 15; decision P5-39): proto_db v2.0.0rc6 semantic/session.py extend :1046 (a
 data_extension statement), statements.py _check_data_statement :990 and the data layer of the composition
 (composition.py _data_layer), session.py mark_data_extension and the value-type audit of audit_transaction, retract
 and replace refusing a data extension.
 Each case of tests/fixtures/migration_cases.json runs on both sides (tests/unit/_entitycases.st and
 tests/interop/py_rc6_entity_writes.py) and every step's outcome (an answer, or a refusal's class and text) is
 compared exactly with rc6's; a check names the rc6 test the cases transcribe (a parametrized test is one case per
 parameter, all in one check). The group and cluster modes of every group are migrations_modes_group_*.st and
 migrations_modes_cluster_*.st (_task15modes.st).
 The group task15_data_modules is test_semantic_data_modules.py's rows: what a data module may declare, perennial
 names, a type of the model, entity fields, written with extend, an install that disagrees, an operational rule."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree cases mine theirs caseOf check |
c := Check new.
"The cases cross rc6's answers: without the rc6 venv nothing is run, and the runner counts the last line 'SKIP: ...'
 as a skip (semantic_write_gate.st)."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 18 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/data-modules-write.XXXXXX' }) output trimSeparators.
cases := '../fixtures/migration_cases.json'.
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases unorderedDifferences: { a } from: { b }].
"One check per rc6 test: every case that transcribes it (a parametrized test, a test over two databases) equal."
check := [:aLabel :aNames | c that: aLabel
  is: (aNames inject: #() into: [:all :name | all , (caseOf value: name) asArray]) equals: #()].

"=== data modules (crossed; group task15_data_modules) ==="
mine := EntityCases run: cases group: 'task15_data_modules' in: tree.
theirs := EntityCases rc6: cases group: 'task15_data_modules'.
c that: 'rc6 ran the cases of the group task15_data_modules' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_a_data_module_cannot_change_a_structural_field: every step answers or refuses as rc6''s does'
  value: #('a_data_module_cannot_change_a_structural_field').
check value: 'rc6 test_a_data_module_declares_no_behaviour: every step answers or refuses as rc6''s does'
  value: #('a_data_module_declares_no_behaviour').
check value: 'rc6 test_a_data_module_never_reuses_an_alias: every step answers or refuses as rc6''s does'
  value: #('a_data_module_never_reuses_an_alias').
check value: 'rc6 test_a_data_module_never_reuses_a_retired_name: every step answers or refuses as rc6''s does'
  value: #('a_data_module_never_reuses_a_retired_name').
check value: 'rc6 test_a_data_module_does_not_name_what_a_migration_renamed: every step answers or refuses as rc6''s does'
  value: #('a_data_module_does_not_name_what_a_migration_renamed').
check value: 'rc6 test_a_data_module_does_not_extend_a_retired_type: every step answers or refuses as rc6''s does'
  value: #('a_data_module_does_not_extend_a_retired_type').
check value: 'rc6 test_a_data_extension_is_never_retracted_or_replaced: every step answers or refuses as rc6''s does'
  value: #('a_data_extension_is_never_retracted_or_replaced').
check value: 'rc6 test_a_data_module_declares_only_what_needs_no_code_and_no_audit: every step answers or refuses as rc6''s does'
  value: #('a_data_module_declares_only_what_needs_no_code_and_no_audit_0' 'a_data_module_declares_only_what_needs_no_code_and_no_audit_1' 'a_data_module_declares_only_what_needs_no_code_and_no_audit_2' 'a_data_module_declares_only_what_needs_no_code_and_no_audit_3' 'a_data_module_declares_only_what_needs_no_code_and_no_audit_4' 'a_data_module_declares_only_what_needs_no_code_and_no_audit_5' 'a_data_module_declares_only_what_needs_no_code_and_no_audit_6' 'a_data_module_declares_only_what_needs_no_code_and_no_audit_7' 'a_data_module_declares_only_what_needs_no_code_and_no_audit_8' 'a_data_module_declares_only_what_needs_no_code_and_no_audit_9').
check value: 'rc6 test_a_data_module_does_not_redefine_a_code_expression: every step answers or refuses as rc6''s does'
  value: #('a_data_module_does_not_redefine_a_code_expression').
check value: 'rc6 test_a_data_module_extends_a_type_of_the_model: every step answers or refuses as rc6''s does'
  value: #('a_data_module_extends_a_type_of_the_model').
check value: 'rc6 test_a_data_module_states_free_entity_fields_only: every step answers or refuses as rc6''s does'
  value: #('a_data_module_states_free_entity_fields_only').
check value: 'rc6 test_a_data_extension_is_written_with_extend_not_propose: every step answers or refuses as rc6''s does'
  value: #('a_data_extension_is_written_with_extend_not_propose').
check value: 'rc6 test_an_install_that_disagrees_with_a_data_extension_is_refused: every step answers or refuses as rc6''s does'
  value: #('an_install_that_disagrees_with_a_data_extension_is_refused').
check value: 'rc6 test_a_data_operational_rule_is_reported_at_commit: every step answers or refuses as rc6''s does'
  value: #('a_data_operational_rule_is_reported_at_commit').
check value: 'rc6 test_a_data_module_changes_only_descriptive_fields_of_a_code_element: every step answers or refuses as rc6''s does'
  value: #('a_data_module_changes_only_descriptive_fields_of_a_code_element_0' 'a_data_module_changes_only_descriptive_fields_of_a_code_element_1' 'a_data_module_changes_only_descriptive_fields_of_a_code_element_2' 'a_data_module_changes_only_descriptive_fields_of_a_code_element_3' 'a_data_module_changes_only_descriptive_fields_of_a_code_element_4' 'a_data_module_changes_only_descriptive_fields_of_a_code_element_5').
check value: 'rc6 test_a_field_the_model_does_not_know_is_refused: every step answers or refuses as rc6''s does'
  value: #('a_field_the_model_does_not_know_is_refused').
check value: 'rc6 test_a_data_module_states_no_certification_of_a_type: every step answers or refuses as rc6''s does'
  value: #('a_data_module_states_no_certification_of_a_type').
c report displayNl.
