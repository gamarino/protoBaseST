"EXPECT: ok 8"
"Part 2 of 2, split from concept_audit_write.st in the fix wave (final review F4: the file ran 306 s alone, over the
 250 s a file may take); the comment below is the whole file's."
"The audit of a statement change over the stored data (phase 5, Task 15): proto_db v2.0.0rc6
 semantic/migrations.py audit_transaction :2263 and rules_reaudited (a replacement, retraction or acceptance that
 changes what a structural rule evaluates, audited through the transaction's final composition), check_reaudited (the
 transaction's own writes checked against the new expression).
 Each case of tests/fixtures/migration_cases.json runs on both sides (tests/unit/_entitycases.st and
 tests/interop/py_rc6_entity_writes.py) and every step's outcome (an answer, or a refusal's class and text) is
 compared exactly with rc6's; a check names the rc6 test the cases transcribe (a parametrized test is one case per
 parameter, all in one check). The group and cluster modes of every group are migrations_modes_group_*.st and
 migrations_modes_cluster_*.st (_task15modes.st).
 The group task15_concept_audit is test_semantic_concept_audit.py: a replacement refused or accepted over the stored
 data, a retraction or a conflicting acceptance of a concept a rule reads, an operational rule reported, a promotion
 and a concept change audited together, a reclassification and a promotion, an install and a concept change."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree cases mine theirs caseOf check |
c := Check new.
"The cases cross rc6's answers: without the rc6 venv nothing is run, and the runner counts the last line 'SKIP: ...'
 as a skip (semantic_write_gate.st)."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 8 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/concept-audit-write-2.XXXXXX' }) output trimSeparators.
cases := '../fixtures/migration_cases.json'.
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases unorderedDifferences: { a } from: { b }].
"One check per rc6 test: every case that transcribes it (a parametrized test, a test over two databases) equal."
check := [:aLabel :aNames | c that: aLabel
  is: (aNames inject: #() into: [:all :name | all , (caseOf value: name) asArray]) equals: #()].

"=== the concept audit (crossed; group task15_concept_audit) ==="
mine := EntityCases run: cases group: 'task15_concept_audit' in: tree only: #('a_change_no_structural_rule_reads_runs_no_audit' 'a_promotion_and_a_concept_change_in_one_transaction_are_audited_together_promote_first' 'a_promotion_and_a_concept_change_in_one_transaction_are_audited_together_replace_first' 'a_promotion_and_a_concept_change_that_together_hold_are_accepted_promote_first' 'a_promotion_and_a_concept_change_that_together_hold_are_accepted_replace_first' 'a_replacement_that_fixes_the_concept_lets_a_promotion_through_in_one_transaction' 'retracting_a_concept_any_rule_reads_is_refused_naming_the_rule' 'a_violating_entity_reclassified_into_the_type_and_a_promotion_in_one_transaction_are_refused_reclassify_first' 'a_violating_entity_reclassified_into_the_type_and_a_promotion_in_one_transaction_are_refused_promote_first' 'an_install_adding_a_structural_rule_and_a_change_of_the_concept_it_reads_are_refused_install_first' 'an_install_adding_a_structural_rule_and_a_change_of_the_concept_it_reads_are_refused_replace_first').
theirs := EntityCases rc6: cases group: 'task15_concept_audit' only: #('a_change_no_structural_rule_reads_runs_no_audit' 'a_promotion_and_a_concept_change_in_one_transaction_are_audited_together_promote_first' 'a_promotion_and_a_concept_change_in_one_transaction_are_audited_together_replace_first' 'a_promotion_and_a_concept_change_that_together_hold_are_accepted_promote_first' 'a_promotion_and_a_concept_change_that_together_hold_are_accepted_replace_first' 'a_replacement_that_fixes_the_concept_lets_a_promotion_through_in_one_transaction' 'retracting_a_concept_any_rule_reads_is_refused_naming_the_rule' 'a_violating_entity_reclassified_into_the_type_and_a_promotion_in_one_transaction_are_refused_reclassify_first' 'a_violating_entity_reclassified_into_the_type_and_a_promotion_in_one_transaction_are_refused_promote_first' 'an_install_adding_a_structural_rule_and_a_change_of_the_concept_it_reads_are_refused_install_first' 'an_install_adding_a_structural_rule_and_a_change_of_the_concept_it_reads_are_refused_replace_first').
c that: 'rc6 ran the cases of part 2 of 2 of the group task15_concept_audit' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_a_change_no_structural_rule_reads_runs_no_audit: every step answers or refuses as rc6''s does'
  value: #('a_change_no_structural_rule_reads_runs_no_audit').
check value: 'rc6 test_a_promotion_and_a_concept_change_in_one_transaction_are_audited_together: every step answers or refuses as rc6''s does'
  value: #('a_promotion_and_a_concept_change_in_one_transaction_are_audited_together_promote_first' 'a_promotion_and_a_concept_change_in_one_transaction_are_audited_together_replace_first').
check value: 'rc6 test_a_promotion_and_a_concept_change_that_together_hold_are_accepted: every step answers or refuses as rc6''s does'
  value: #('a_promotion_and_a_concept_change_that_together_hold_are_accepted_promote_first' 'a_promotion_and_a_concept_change_that_together_hold_are_accepted_replace_first').
check value: 'rc6 test_a_replacement_that_fixes_the_concept_lets_a_promotion_through_in_one_transaction: every step answers or refuses as rc6''s does'
  value: #('a_replacement_that_fixes_the_concept_lets_a_promotion_through_in_one_transaction').
check value: 'rc6 test_retracting_a_concept_any_rule_reads_is_refused_naming_the_rule: every step answers or refuses as rc6''s does'
  value: #('retracting_a_concept_any_rule_reads_is_refused_naming_the_rule').
check value: 'rc6 test_a_violating_entity_reclassified_into_the_type_and_a_promotion_in_one_transaction_are_refused: every step answers or refuses as rc6''s does'
  value: #('a_violating_entity_reclassified_into_the_type_and_a_promotion_in_one_transaction_are_refused_reclassify_first' 'a_violating_entity_reclassified_into_the_type_and_a_promotion_in_one_transaction_are_refused_promote_first').
check value: 'rc6 test_an_install_adding_a_structural_rule_and_a_change_of_the_concept_it_reads_are_refused: every step answers or refuses as rc6''s does'
  value: #('an_install_adding_a_structural_rule_and_a_change_of_the_concept_it_reads_are_refused_install_first' 'an_install_adding_a_structural_rule_and_a_change_of_the_concept_it_reads_are_refused_replace_first').
c report displayNl.
