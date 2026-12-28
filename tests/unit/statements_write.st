"EXPECT: ok 41"
"The statement writes of phase 5, Task 13 (proto_db v2.0.0rc6 semantic/session.py propose :1058, accept :1087,
 replace :1121, retract :1145, withdraw :1202, statements :1215; semantic/statements.py check_statement :1086,
 default_accept_policy :1655, run_accept_policy :1663; transactions.py ObjectSpace(accept_policy=) :2497).

 Each case of tests/fixtures/statement_write_cases.json, groups task13_statements and task13_concepts, runs on both
 sides (tests/unit/_entitycases.st and tests/interop/py_rc6_entity_writes.py) and every step's outcome (an answer, or
 a refusal's class and text) is compared exactly with rc6's: the lifecycle (an open proposal is accepted or
 withdrawn, a statement in force is replaced or retracted, each with rc6's refusals), the default acceptance policy
 (no attribution, or an agent acting on behalf of someone, refused) and a custom one (it sees a copy of the statement
 and the attribution, and runs outside the space root), the value and subject checks of every kind this task ports,
 the listing with the pending statements, and the defined concepts (read on a version, refused on a taken name, an
 expression that reads a cell or a root, qualifiers, and a retraction while something describes it; an install that
 takes a concept's name, in the same transaction, before, and racing the acceptance at commit; an install that adds a
 structural rule and an acceptance in one transaction, which commits). This file is the standalone mode; the group
 and cluster modes are statements_write_group_{a,b}.st and statements_write_cluster_{a,b}.st (_task13modes.st):

   group               standalone  group  cluster
   task13_statements   all         all    all
   task13_concepts     all         all    all but the two seeded cases (they start from a standalone space rc6
                                          writes, which a cluster does not take as its storage)

 A space protoBaseST writes with these operations is read back by rc6 in statement_writes_to_py.st, and P5-32 over
 propose, accept and note is statement_writes_p532.st.

 Then what protoBaseST checks alone: a statement of a kind still refused (migration and data_extension, Task 15's;
 rule_level, rule_exception and verified_query were Task 12's, data_type Task 14's, enabled since) is refused with the
 gate text naming its task, and the acceptance policy is set once, before the space's first transaction (G11)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree cases mine theirs caseOf space db tr s refused gate kinds ann check |
c := Check new.
"The cases cross rc6's answers: without the rc6 venv nothing is run, and the runner counts the last line 'SKIP: ...'
 as a skip (semantic_write_gate.st)."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 41 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/statements-write.XXXXXX' }) output trimSeparators.
cases := '../fixtures/statement_write_cases.json'.
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases differences: { a } from: { b }].
"Each case crossed with rc6's outcomes, under a label naming the rc6 tests it ports."
check := [:aLabel :aName | c that: aLabel is: (caseOf value: aName) equals: #()].

"=== the lifecycle, the policy and the kinds (crossed) ==="
mine := EntityCases run: cases group: 'task13_statements' in: tree.
theirs := EntityCases rc6: cases group: 'task13_statements'.
c that: 'rc6 ran the cases of the group task13_statements' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_the_default_policy_refuses_acceptance_by_an_agent: every step answers or refuses as rc6''s does'
  value: 'default_policy_refuses_acceptance_by_an_agent'.
check value: 'rc6 test_acceptance_without_attribution_is_refused: every step answers or refuses as rc6''s does'
  value: 'acceptance_without_attribution_is_refused'.
check value: 'rc6 test_a_custom_policy_runs_outside_the_root_lock: every step answers or refuses as rc6''s does'
  value: 'a_custom_policy_runs_outside_the_root_lock'.
check value: 'rc6 test_retraction_needs_a_reason: every step answers or refuses as rc6''s does'
  value: 'retraction_needs_a_reason'.
check value: 'rc6 test_withdraw_closes_only_a_proposal_and_needs_no_policy: every step answers or refuses as rc6''s does'
  value: 'withdraw_closes_only_a_proposal_and_needs_no_policy'.
check value: 'rc6 test_the_statements_listing_shows_the_pending_ones: every step answers or refuses as rc6''s does'
  value: 'the_statements_listing_shows_the_pending_ones'.
check value: 'rc6 test_a_proposal_is_checked_against_the_model (six parameters): every step answers or refuses as rc6''s does'
  value: 'a_proposal_is_checked_against_the_model'.
check value: 'rc6 test_only_an_open_proposal_is_accepted_and_only_a_statement_in_force_is_retracted: every step answers or refuses as rc6''s does'
  value: 'only_an_open_proposal_is_accepted_and_only_a_statement_in_force_is_retracted'.
check value: 'rc6 test_a_session_over_a_snapshot_cannot_write_statements: every step answers or refuses as rc6''s does'
  value: 'a_session_over_a_snapshot_cannot_write_statements'.
check value: 'rc6 test_the_policy_sees_the_statement_and_the_attribution: every step answers or refuses as rc6''s does'
  value: 'the_policy_sees_the_statement_and_the_attribution'.
check value: 'rc6 run_accept_policy (a policy that answers anything but true refuses; propose and withdraw never meet it): every step answers or refuses as rc6''s does'
  value: 'a_refusing_policy_refuses_and_a_proposal_never_meets_it'.
check value: 'rc6 test_the_acceptance_policy_refuses_to_run_with_the_space_root_held: every step answers or refuses as rc6''s does'
  value: 'the_acceptance_policy_refuses_to_run_with_the_space_root_held'.
check value: 'rc6 test_a_value_meaning_of_an_undeclared_value_is_refused, test_a_mapping_has_a_relation_and_a_term (three parameters), the element-path, origin, label-subject, qualifiers, evidence and reason checks: every step answers or refuses as rc6''s does'
  value: 'the_value_checks_of_the_kinds'.
check value: 'rc6 test_equal_maps_stored_and_pending_are_the_same_value: every step answers or refuses as rc6''s does'
  value: 'equal_maps_stored_and_pending_are_the_same_value'.
check value: 'rc6 pref_label, alt_label, a replacement and two retractions composed (compose_statements over the in-force set): every step answers or refuses as rc6''s does'
  value: 'labels_and_replacements_compose'.
check value: 'rc6 _add_statement (a statement already superseded in the transaction): every step answers or refuses as rc6''s does'
  value: 'one_statement_is_closed_once_in_a_transaction'.

mine := EntityCases run: cases group: 'task13_concepts' in: tree.
theirs := EntityCases rc6: cases group: 'task13_concepts'.
c that: 'rc6 ran the cases of the group task13_concepts' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_a_defined_concept_is_read_on_a_version: every step answers or refuses as rc6''s does'
  value: 'a_defined_concept_is_read_on_a_version'.
check value: 'rc6 test_a_defined_concept_names_a_free_name_with_an_expression (four parameters), test_a_defined_concept_reads_no_cell, test_a_qualified_defined_concept_is_refused_with_the_reason_and_the_alternative: every step answers or refuses as rc6''s does'
  value: 'a_defined_concept_names_a_free_name_with_an_expression'.
check value: 'rc6 test_a_described_defined_concept_is_retracted_only_with_what_describes_it: every step answers or refuses as rc6''s does'
  value: 'a_described_defined_concept_is_retracted_only_with_what_describes_it'.
check value: 'rc6 a replaced defined concept evaluates the replacement, and retracting the replacement restores the first: every step answers or refuses as rc6''s does'
  value: 'retracting_a_replaced_concept_restores_the_first'.
check value: 'rc6 test_an_install_that_takes_a_defined_concepts_name_is_refused_naming_both_and_the_ways_out, test_a_subtype_a_module_adds_cannot_take_the_name_of_its_supertypes_concept: every step answers or refuses as rc6''s does'
  value: 'an_install_that_takes_a_defined_concepts_name_is_refused'.
check value: 'rc6 test_one_transaction_that_accepts_the_concept_then_installs_the_module_is_refused: every step answers or refuses as rc6''s does'
  value: 'one_transaction_that_accepts_the_concept_then_installs_is_refused'.
check value: 'rc6 test_one_transaction_that_installs_the_module_then_accepts_the_concept_is_refused: every step answers or refuses as rc6''s does'
  value: 'one_transaction_that_installs_then_accepts_the_concept_is_refused'.
check value: 'rc6 test_an_install_racing_the_acceptance_of_the_concept_is_refused_at_commit: every step answers or refuses as rc6''s does'
  value: 'an_install_racing_the_acceptance_of_the_concept_is_refused_at_commit'.
check value: 'rc6 test_after_the_concept_is_retracted_the_install_goes_through: every step answers or refuses as rc6''s does'
  value: 'after_the_concept_is_retracted_the_install_goes_through'.
check value: 'rc6 test_a_stored_qualified_defined_concept_is_retracted_but_never_accepted_or_replaced (rc6 writes the stored_qualified seed): every step answers or refuses as rc6''s does'
  value: 'a_stored_qualified_defined_concept_is_retracted_but_never_accepted_or_replaced'.
check value: 'rc6 test_a_database_that_already_holds_the_clash_still_opens_and_installs (rc6 writes the clash with concept_names off): every step answers or refuses as rc6''s does'
  value: 'a_database_that_already_holds_the_clash_still_opens_and_installs'.
check value: 'rc6 test_a_defined_concept_over_a_float_field_is_refused_when_proposed: every step answers or refuses as rc6''s does'
  value: 'a_defined_concept_over_a_float_field_is_refused_when_proposed'.
check value: 'rc6 test_the_valid_at_operator_in_a_defined_concept, its propose refusal: every step answers or refuses as rc6''s does'
  value: 'the_valid_at_operator_in_a_defined_concept'.
check value: 'rc6 an install that adds a structural rule and an acceptance in one transaction commit (fix round 1: the install''s rule is audit_install''s): every step answers or refuses as rc6''s does'
  value: 'an_install_with_a_structural_rule_and_an_acceptance_in_one_transaction_commit'.
"rc6 test_a_concept_change_is_audited_over_the_atoms_of_a_relationship (statements_checklist :159, re-targeted to
 Task 15 by decision P5-39): rc6 audits each replacement over the stored atoms of acme.rel.Lot, refusing the one an
 atom breaks and committing the one they satisfy; protoBaseST has not ported audit_transaction, so it refuses both at
 commit with the gate text naming Task 15. Every other step answers as rc6's."
[| a b differing |
 a := (mine detect: [:each | each first = 'a_concept_change_is_audited_over_the_atoms_of_a_relationship']) last.
 b := (theirs detect: [:each | each first = 'a_concept_change_is_audited_over_the_atoms_of_a_relationship']) last.
 differing := ((1 to: (a size min: b size)) reject: [:i | (a at: i) = (b at: i)]) asArray.
 c that: 'a concept change re-auditing a structural rule: the two commits differ from rc6''s, and refuse with the gate text naming Task 15'
   is: { a size = b size. differing.
     (differing collect: [:i | ((a at: i) includesSubstring: 'NotSupportedError')
       and: [(a at: i) includesSubstring: 'until phase 5, Task 15, ports that check']]) asArray.
     (b at: 17) includesSubstring: 'small_only' }
   equals: { true. #(17 20). #(true true). true }] value.

"=== what protoBaseST checks alone ==="
refused := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e return: e messageText]].
gate := [:aKey | PBSemanticWriteGate textOf: aKey].
ann := { 'agent' -> 'ann' }.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/alone').
[db := space newDatabase: 'db'.
 db run: [:t | t installModule: 'acme_sales'].
 tr := db newTransactionAttributedTo: ann.
 s := tr semanticSession.
 "migration and data_extension (Task 15): refused at propose, before rc6's own checks run, with the text of their
  (operation, kind) key (Task 12 enabled rule_level, rule_exception and verified_query: tests/unit/rules_reports.st;
  Task 14 data_type: tests/unit/data_types_write.st)."
 kinds := #('migration' 'data_extension').
 c that: 'a proposal of a kind still refused is refused with the gate text naming its task'
   is: (kinds collect: [:k | (refused value: [s propose: k about: 'acme.sales.Customer' value: 'v']) = (gate value: { #propose. k })])
   equals: (kinds collect: [:k | true]).
 c that: 'the gate texts name Task 15'
   is: (kinds collect: [:k | (PBSemanticWriteGate rowOf: { #propose. k } in: PBSemanticWriteGate table) at: 4])
   equals: #(15 15).
 c that: 'every operation of a kind Tasks 13, 12 and 14 port is enabled, and every operation of the refused kinds is refused'
   is: { (PBSemanticWriteGate statementOperations allSatisfy: [:op |
       (#('definition' 'scope_note' 'example' 'history_note' 'editorial_note' 'pref_label' 'alt_label' 'hidden_label'
         'value_meaning' 'not_to_confuse_with' 'mapping' 'defined_concept' 'origin' 'verified_query' 'rule_level'
         'rule_exception' 'data_type') allSatisfy: [:k |
         ((PBSemanticWriteGate rowOf: { op asSymbol. k } in: PBSemanticWriteGate table) at: 2) == #enabled])]).
     (PBSemanticWriteGate statementOperations allSatisfy: [:op | kinds allSatisfy: [:k |
       ((PBSemanticWriteGate rowOf: { op asSymbol. k } in: PBSemanticWriteGate table) at: 2) == #refused]]) }
   equals: #(true true).
 c that: 'an extension proposal stays refused (Task 15 ports mark_data_extension with the audit of its acceptance)'
   is: (refused value: [s proposeExtensionOf: 'acme.sales.Customer' elements: #() entity: nil])
   equals: (gate value: #proposeExtension).
 "An accept of an id the transaction does not hold is refused by rc6's own text (_target): every kind it could be is
  known to be enabled or not only once the statement is found."
 c that: 'an accept of an id that names no statement is refused with rc6''s text'
   is: (refused value: [s accept: 'stmt#' , (String new: 32 withAll: $9)])
   equals: 'There is no statement ''stmt#99999999999999999999999999999999'''.
 tr abort.
 "G11: the acceptance policy is set once, before the space's first transaction."
 c that: 'the acceptance policy of a space that began a transaction is refused'
   is: (refused value: [space acceptPolicy: [:st :at | true]])
   equals: 'The acceptance policy is set before the space''s first transaction (rc6 takes it with the space: ObjectSpace(accept_policy=))']
  ensure: [space close].
space := PBObjectSpace storage: (PBFileStorage path: tree , '/policy-once').
[space acceptPolicy: [:st :at | true].
 c that: 'the acceptance policy is set once'
   is: (refused value: [space acceptPolicy: [:st :at | false]])
   equals: 'The acceptance policy of the space is set once'.
 c that: 'a policy that is not a block of two arguments is refused with rc6''s text'
   is: { refused value: [space acceptPolicy: [:st | true]]. refused value: [space acceptPolicy: 3] }
   equals: #('accept_policy must be a callable (statement, attribution) -> bool, not a block of 1 argument'
     'accept_policy must be a callable (statement, attribution) -> bool, not int')]
  ensure: [space close].
c report displayNl.
