"EXPECT: ok 13"
"Part 2 of 2, split from promotion_write.st in the fix wave (final review F4: the file ran 263 s alone, over the
 250 s a file may take); the comment below is the whole file's."
"Promotion (phase 5, Task 15): proto_db v2.0.0rc6 semantic/session.py promote :1203 (a tighten proposed and
 accepted in one transaction), semantic/migrations.py check_promotable and the commit's audit_transaction :2263 (the
 audit of each tighten over the stored data, outside the root; the report stored with the commit), check_tightened
 and check_reaudited (the transaction's own writes checked at commit); a value type promoted (value_type_enforced).
 Each case of tests/fixtures/migration_cases.json runs on both sides (tests/unit/_entitycases.st and
 tests/interop/py_rc6_entity_writes.py) and every step's outcome (an answer, or a refusal's class and text) is
 compared exactly with rc6's; a check names the rc6 test the cases transcribe (a parametrized test is one case per
 parameter, all in one check). The group and cluster modes of every group are migrations_modes_group_*.st and
 migrations_modes_cluster_*.st (_task15modes.st).
 The groups:
   task15_promotion    test_semantic_promotion.py: refused while a violator or an exception is in force, what the
                       promotion writes and composes, an agent's proposal accepted by a person, the transaction's own
                       writes, a renamed field, a field made required
   task15_value_types  test_semantic_value_types.py rows: a value type promoted over an old catalog, a data extension's
                       value types enforced and audited, the records a promotion marks"
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree cases mine theirs caseOf check ann prepared refusedUnder |
c := Check new.
"The cases cross rc6's answers: without the rc6 venv nothing is run, and the runner counts the last line 'SKIP: ...'
 as a skip (semantic_write_gate.st)."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 13 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/promotion-write-2.XXXXXX' }) output trimSeparators.
cases := '../fixtures/migration_cases.json'.
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases unorderedDifferences: { a } from: { b }].
"One check per rc6 test: every case that transcribes it (a parametrized test, a test over two databases) equal."
check := [:aLabel :aNames | c that: aLabel
  is: (aNames inject: #() into: [:all :name | all , (caseOf value: name) asArray]) equals: #()].

"=== promotion (crossed; group task15_promotion) ==="
mine := EntityCases run: cases group: 'task15_promotion' in: tree only: #('retracting_the_only_exception_and_promoting_in_one_transaction_is_refused' 'accepting_a_tighten_while_retracting_the_only_exception_is_refused' 'an_exempted_entity_that_conforms_still_blocks_promotion_until_the_exception_is_retracted' 'a_violation_written_by_the_promoting_transaction_is_refused_at_commit' 'a_violation_written_after_the_promotion_in_the_same_transaction_is_refused' 'a_promoted_rule_over_a_renamed_field_refuses_commits' 'promotion_needs_a_reason' 'an_unknown_rule_is_not_promoted' 'a_field_promotion_is_refused_while_an_entity_lacks_it' 'a_field_promotion_makes_the_field_required' 'a_field_promotion_sees_an_entity_reclassified_from_another_cell_type' 'a_field_written_without_value_by_the_promoting_transaction_is_refused_at_commit').
theirs := EntityCases rc6: cases group: 'task15_promotion' only: #('retracting_the_only_exception_and_promoting_in_one_transaction_is_refused' 'accepting_a_tighten_while_retracting_the_only_exception_is_refused' 'an_exempted_entity_that_conforms_still_blocks_promotion_until_the_exception_is_retracted' 'a_violation_written_by_the_promoting_transaction_is_refused_at_commit' 'a_violation_written_after_the_promotion_in_the_same_transaction_is_refused' 'a_promoted_rule_over_a_renamed_field_refuses_commits' 'promotion_needs_a_reason' 'an_unknown_rule_is_not_promoted' 'a_field_promotion_is_refused_while_an_entity_lacks_it' 'a_field_promotion_makes_the_field_required' 'a_field_promotion_sees_an_entity_reclassified_from_another_cell_type' 'a_field_written_without_value_by_the_promoting_transaction_is_refused_at_commit').
c that: 'rc6 ran the cases of part 2 of 2 of the group task15_promotion' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_retracting_the_only_exception_and_promoting_in_one_transaction_is_refused: every step answers or refuses as rc6''s does'
  value: #('retracting_the_only_exception_and_promoting_in_one_transaction_is_refused').
check value: 'rc6 test_accepting_a_tighten_while_retracting_the_only_exception_is_refused: every step answers or refuses as rc6''s does'
  value: #('accepting_a_tighten_while_retracting_the_only_exception_is_refused').
check value: 'rc6 test_an_exempted_entity_that_conforms_still_blocks_promotion_until_the_exception_is_retracted: every step answers or refuses as rc6''s does'
  value: #('an_exempted_entity_that_conforms_still_blocks_promotion_until_the_exception_is_retracted').
check value: 'rc6 test_a_violation_written_by_the_promoting_transaction_is_refused_at_commit: every step answers or refuses as rc6''s does'
  value: #('a_violation_written_by_the_promoting_transaction_is_refused_at_commit').
check value: 'rc6 test_a_violation_written_after_the_promotion_in_the_same_transaction_is_refused: every step answers or refuses as rc6''s does'
  value: #('a_violation_written_after_the_promotion_in_the_same_transaction_is_refused').
check value: 'rc6 test_a_promoted_rule_over_a_renamed_field_refuses_commits: every step answers or refuses as rc6''s does'
  value: #('a_promoted_rule_over_a_renamed_field_refuses_commits').
check value: 'rc6 test_promotion_needs_a_reason: every step answers or refuses as rc6''s does'
  value: #('promotion_needs_a_reason').
check value: 'rc6 test_an_unknown_rule_is_not_promoted: every step answers or refuses as rc6''s does'
  value: #('an_unknown_rule_is_not_promoted').
check value: 'rc6 test_a_field_promotion_is_refused_while_an_entity_lacks_it: every step answers or refuses as rc6''s does'
  value: #('a_field_promotion_is_refused_while_an_entity_lacks_it').
check value: 'rc6 test_a_field_promotion_makes_the_field_required: every step answers or refuses as rc6''s does'
  value: #('a_field_promotion_makes_the_field_required').
check value: 'rc6 test_a_field_promotion_sees_an_entity_reclassified_from_another_cell_type: every step answers or refuses as rc6''s does'
  value: #('a_field_promotion_sees_an_entity_reclassified_from_another_cell_type').
check value: 'rc6 test_a_field_written_without_value_by_the_promoting_transaction_is_refused_at_commit: every step answers or refuses as rc6''s does'
  value: #('a_field_written_without_value_by_the_promoting_transaction_is_refused_at_commit').
c report displayNl.
