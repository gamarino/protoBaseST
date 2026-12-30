"EXPECT: ok 36"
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
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 36 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/promotion-write.XXXXXX' }) output trimSeparators.
cases := '../fixtures/migration_cases.json'.
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases unorderedDifferences: { a } from: { b }].
"One check per rc6 test: every case that transcribes it (a parametrized test, a test over two databases) equal."
check := [:aLabel :aNames | c that: aLabel
  is: (aNames inject: #() into: [:all :name | all , (caseOf value: name) asArray]) equals: #()].

"=== promotion (crossed; group task15_promotion) ==="
mine := EntityCases run: cases group: 'task15_promotion' in: tree.
theirs := EntityCases rc6: cases group: 'task15_promotion'.
c that: 'rc6 ran the cases of the group task15_promotion' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_promotion_is_refused_while_a_violation_exists: every step answers or refuses as rc6''s does'
  value: #('promotion_is_refused_while_a_violation_exists').
check value: 'rc6 test_promotion_is_refused_while_an_exception_is_in_force: every step answers or refuses as rc6''s does'
  value: #('promotion_is_refused_while_an_exception_is_in_force').
check value: 'rc6 test_after_promotion_the_rule_refuses_commits: every step answers or refuses as rc6''s does'
  value: #('after_promotion_the_rule_refuses_commits').
check value: 'rc6 test_promotion_writes_a_proposal_and_its_acceptance: every step answers or refuses as rc6''s does'
  value: #('promotion_writes_a_proposal_and_its_acceptance').
check value: 'rc6 test_the_promoted_rule_is_structural_with_no_level: every step answers or refuses as rc6''s does'
  value: #('the_promoted_rule_is_structural_with_no_level').
check value: 'rc6 test_the_promotion_stores_its_audit_report_in_the_same_commit: every step answers or refuses as rc6''s does'
  value: #('the_promotion_stores_its_audit_report_in_the_same_commit').
check value: 'rc6 test_a_structural_rule_admits_no_exception_after_promotion: every step answers or refuses as rc6''s does'
  value: #('a_structural_rule_admits_no_exception_after_promotion').
check value: 'rc6 test_a_structural_rule_is_not_promoted_again: every step answers or refuses as rc6''s does'
  value: #('a_structural_rule_is_not_promoted_again').
check value: 'rc6 test_an_agent_cannot_promote: every step answers or refuses as rc6''s does'
  value: #('an_agent_cannot_promote').
check value: 'rc6 test_accepting_a_declared_tighten_runs_the_audit: every step answers or refuses as rc6''s does'
  value: #('accepting_a_declared_tighten_runs_the_audit').
check value: 'rc6 test_an_agent_proposes_a_tighten_and_a_person_accepts_it: every step answers or refuses as rc6''s does'
  value: #('an_agent_proposes_a_tighten_and_a_person_accepts_it').
check value: 'rc6 test_a_tighten_only_tightens: every step answers or refuses as rc6''s does'
  value: #('a_tighten_only_tightens').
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

"=== value types (crossed; group task15_value_types) ==="
mine := EntityCases run: cases group: 'task15_value_types' in: tree.
theirs := EntityCases rc6: cases group: 'task15_value_types'.
c that: 'rc6 ran the cases of the group task15_value_types' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_a_promotion_accepts_an_int_stored_in_a_decimal_field: every step answers or refuses as rc6''s does'
  value: #('a_promotion_accepts_an_int_stored_in_a_decimal_field').
check value: 'rc6 test_a_stored_value_no_write_would_accept_is_refused_naming_the_rewrite: every step answers or refuses as rc6''s does'
  value: #('a_stored_value_no_write_would_accept_is_refused_naming_the_rewrite').
check value: 'rc6 test_a_field_a_data_extension_declares_is_enforced: every step answers or refuses as rc6''s does'
  value: #('a_field_a_data_extension_declares_is_enforced').
check value: 'rc6 test_accepting_a_data_extension_over_stored_violators_is_refused: every step answers or refuses as rc6''s does'
  value: #('accepting_a_data_extension_over_stored_violators_is_refused').
check value: 'rc6 test_an_old_catalog_refuses_nothing_until_a_promotion_audits_it: every step answers or refuses as rc6''s does'
  value: #('an_old_catalog_refuses_nothing_until_a_promotion_audits_it').
check value: 'rc6 test_a_promotion_checks_the_transactions_own_writes_at_commit: every step answers or refuses as rc6''s does'
  value: #('a_promotion_checks_the_transactions_own_writes_at_commit').
check value: 'rc6 test_what_a_value_type_promotion_takes: every step answers or refuses as rc6''s does'
  value: #('what_a_value_type_promotion_takes_on_an_old_catalog' 'what_a_value_type_promotion_takes_on_a_current_catalog').
check value: 'rc6 test_an_install_of_this_revision_marks_its_module_and_no_field: every step answers or refuses as rc6''s does'
  value: #('an_install_of_this_revision_marks_its_module_and_no_field' 'a_promotion_marks_its_field_and_no_module').

"=== what protoBaseST checks alone: the audits run outside the space root ==="
"rc6 test_promotion_audit_runs_outside_the_root_lock and test_the_audit_evaluates_outside_the_root_lock spy on
 rules.evaluate_rule (monkeypatch) and assert no evaluation held the root. protoBaseST has no monkeypatch: the audit
 of a transaction's statement changes (PBMigrations auditTransaction:, which every promotion and every concept change
 reaches) refuses before anything with the space root held (PBPurity checkNotHoldingRoot:, P-C), so a commit that
 audits commits outside it. Each world is a case of task15_seeds (EntityCases prepared:case:in:)."
ann := PBAttribution agent: 'ann'.
prepared := [:aCase :aName | EntityCases prepared: cases case: aCase in: ((OSProcess run: 'mktemp'
  arguments: { '-d'. scratch , '/promotion-write-' , aName , '.XXXXXX' }) output trimSeparators)].
refusedUnder := [:aBlock | [PBRootHeld during: aBlock. 'not refused'] on: PBUnexpectedError do: [:e |
  e return: ((e messageText includesSubstring: 'space root held') ifTrue: ['refused'] ifFalse: [e messageText])]].
[:runner | | tr answer |
 tr := runner db newTransactionAttributedTo: ann.
 tr semanticSession promote: 'acme.catalog.Product.positive_price' reason: 'clean'.
 answer := { refusedUnder value: [PBMigrations auditTransaction: tr]. ([tr commit. 'committed'] on: Error do: [:e | e return: e messageText]) }.
 runner close.
 c that: 'rc6 test_promotion_audit_runs_outside_the_root_lock: the promotion''s audit refuses with the space root held, and the promotion commits outside it'
   is: answer equals: #('refused' 'committed')] value: (prepared value: 'a_rules_world_for_a_schedule' value: 'promotion').
[:runner | | tr answer |
 tr := runner db newTransactionAttributedTo: ann.
 tr semanticSession replace: (runner sid: 'vip') with: #('>' #('attr' 'credit_limit') #('const' 2000)) reason: 'new threshold'.
 answer := { refusedUnder value: [PBMigrations auditTransaction: tr]. ([tr commit. 'committed'] on: Error do: [:e | e return: e messageText]) }.
 runner close.
 c that: 'rc6 test_the_audit_evaluates_outside_the_root_lock: the audit of a concept replacement refuses with the space root held, and the replacement commits outside it'
   is: answer equals: #('refused' 'committed')] value: (prepared value: 'a_structural_vip_for_a_schedule' value: 'replacement').
c report displayNl.
