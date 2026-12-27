"EXPECT: ok 43"
"Constraints and invariants at the operation, at commit and at install (phase 5, Task 11; proto_db v2.0.0rc6
 semantic/constraints.py check_constraints :113, _check_invariants :740, _violation :883; semantic/entities.py
 _check_operation :2170, check_commit :2210; migrations.py _audit_invariants :1150, check_installed :1302).

 The crossed half runs as entity-write cases (tests/fixtures/entity_write_cases.json, group 'task11_commit'): one
 interpreter on each side (_entitycases.st, tests/interop/py_rc6_entity_writes.py) runs the same steps, and the
 outcome of every step is compared exactly (the answer, or the refusal's rc6 class and text, with a
 ProtoConstraintError's constraint, meaning, entity, value names and the forms of its values). The cases port, each
 with rc6's own steps:
   test_semantic_uml.py: the install audit of an added structural invariant (refused over a stored violator,
     counting every violator, accepted over conforming entities, reading a default the same install adds; an entity
     written before the install in its transaction meets it; a concurrent violating write, or a concurrent write that
     breaks a stored entity, conflicts the install);
   test_semantic_constraints.py: concurrent orders within the limit (the retry commits), the cardinality one at
     commit, and the inherited invariant over a subtype's instances (acme_rush).
 Group 'task11_relations' ports rows of test_semantic_relations.py and test_semantic_value_types.py over acme_sales,
 whose enforced invariant held every one of its writes until Task 11: the direct-mode writes and their refusals, the
 version binding of a role (I1: a bindings step reads, for each member of an end, the bound version's field and
 whether its oid is the committed record's or one met before), the maintained aggregates by deltas, the conflicts of
 concurrent writes, the required fields and the value types. Group 'task11_rules' ports rows of
 test_semantic_relationship_rules.py over acme_rel and acme_rel_base: the structural invariant of a relationship
 atom at relate and at install, unrelate, and an intent that unrelates through its context.
 Then the install audit of an invariant refuses to run with the space root held (rc6
 test_no_user_code_under_lock.py): rc6 refuses at the audit ('The install audit of the invariant ...'); protoBaseST
 refuses earlier, at the installModule: call, whose compilation of the module's declaration is user code as well
 (P-C), and the audit's own guarded entry point (PBConstraints evaluateRule:...) names the audit as rc6's does."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree cases mine theirs caseOf space db tr outcome |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/commit-checks.XXXXXX' }) output trimSeparators.
cases := '../fixtures/entity_write_cases.json'.

"=== the gate: Task 11 enables #invariants, #relationshipInvariants and #versionBinding ==="
c that: 'the gate enables the invariants, the relationship invariants and the version binding (Task 11)'
  is: (#(#invariants #relationshipInvariants #versionBinding) collect: [:k |
    (PBSemanticWriteGate rowOf: { k } in: PBSemanticWriteGate table) at: 2])
  equals: #(#enabled #enabled #enabled).

"=== rc6 test_the_install_audit_of_an_invariant_refuses_to_run_with_the_space_root_held ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/guard').
[db := space newDatabase: 'guard'.
 db run: [:t | t installModule: 'acme_uml'].
 db run: [:t | t semanticSession create: 'acme.uml.Wheel' with: { 'size' -> 1 }].
 tr := db newTransaction.
 outcome := PBRootHeld during: [[tr installModule: 'acme_uml_positive'. 'no error']
   on: Error do: [:e | e return: { e class name. e messageText }]].
 tr abort.
 c that: 'rc6 test_the_install_audit_of_an_invariant_refuses_to_run_with_the_space_root_held: PBUnexpectedError before anything runs (here at the call: the compilation is user code too)'
   is: { outcome first. (outcome last includesSubstring: 'space root held') }
   equals: #(#PBUnexpectedError true).
 c that: 'the audit''s own entry point, the evaluation of a rule, refuses with the space root held naming the audit as rc6 does'
   is: ([PBRootHeld during: [PBConstraints evaluateRule: nil record: nil reader: nil
       what: 'The install audit of the invariant ''acme.uml.Wheel.size_positive''']]
     on: PBUnexpectedError do: [:e | e return: (e messageText includesSubstring: 'install audit of the invariant ''acme.uml.Wheel.size_positive''')])
   equals: true.
 db run: [:t | t installModule: 'acme_uml_positive'].
 c that: 'the same install outside the root is audited and installed'
   is: (db newTransactionDo: [:t | (t installedModules collect: [:m | m asString]) includes: 'acme_uml_positive'])
   equals: true]
  ensure: [space close].

"=== the crossed cases (group task11_commit) ==="
mine := EntityCases run: cases group: 'task11_commit' in: tree.
theirs := EntityCases rc6: cases group: 'task11_commit'.
c that: 'rc6 ran the cases of the group task11_commit' is: (theirs notNil and: [theirs size = mine size]) equals: true.
caseOf := [:name | | a b |
  a := mine detect: [:x | x first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:x | x first = name] ifNone: [{ name. #('<missing>') }].
  EntityCases differences: { a } from: { b }].
c that: 'rc6 test_an_install_adding_a_structural_invariant_is_refused_over_a_stored_violator: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'uml_invariant_install_refused_over_a_stored_violator') equals: #().
c that: 'rc6 test_the_refusal_counts_every_violator: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'uml_invariant_refusal_counts_every_violator') equals: #().
c that: 'rc6 test_an_install_adding_a_structural_invariant_is_accepted_over_conforming_entities: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'uml_invariant_install_accepted_over_conforming') equals: #().
c that: 'rc6 test_the_audit_reads_a_default_the_same_install_adds: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'uml_invariant_audit_reads_a_default_the_install_adds') equals: #().
c that: 'rc6 test_an_entity_written_before_the_install_in_its_transaction_meets_the_added_invariant: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'uml_invariant_written_before_the_install_meets_it') equals: #().
c that: 'rc6 test_a_concurrent_violating_write_conflicts_the_install_of_an_invariant: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'uml_invariant_concurrent_violating_write_conflicts_the_install') equals: #().
c that: 'rc6 test_a_concurrent_write_that_breaks_a_stored_entity_conflicts_the_install: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'uml_invariant_concurrent_write_breaking_a_stored_entity_conflicts_the_install') equals: #().
c that: 'rc6 test_concurrent_orders_within_the_limit_both_commit_through_run: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'credit_concurrent_orders_within_the_limit') equals: #().
c that: 'rc6 test_cardinality_one_is_enforced: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'cardinality_one_is_enforced_at_commit') equals: #().
c that: 'rc6 test_inherited_invariant_binds_subtype_instances: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'credit_inherited_invariant_binds_subtype_instances') equals: #().
"=== the crossed cases (group task11_relations): rc6 test_semantic_relations.py over acme_sales, whose enforced
 invariant held every one of its writes until Task 11; the version binding (I1) observed by a bindings step ==="
mine := EntityCases run: cases group: 'task11_relations' in: tree.
theirs := EntityCases rc6: cases group: 'task11_relations'.
c that: 'rc6 ran the cases of the group task11_relations' is: (theirs notNil and: [theirs size = mine size]) equals: true.
caseOf := [:name | | a b |
  a := mine detect: [:x | x first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:x | x first = name] ifNone: [{ name. #('<missing>') }].
  EntityCases differences: { a } from: { b }].
c that: 'rc6 test_required_field_missing_is_refused: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'required_field_missing_is_refused') equals: #().
c that: 'rc6 test_link_maintains_both_ends: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'link_maintains_both_ends') equals: #().
c that: 'rc6 test_link_of_an_unrelated_type_is_refused: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'link_of_an_unrelated_type_is_refused') equals: #().
c that: 'rc6 test_bindings_of_one_product_in_one_transaction_share_one_version: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'bindings_of_one_product_share_one_version') equals: #().
c that: 'rc6 test_relate_then_update_keeps_the_old_price: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'relate_then_update_keeps_the_old_price') equals: #().
c that: 'rc6 test_an_update_to_the_same_value_keeps_the_committed_record_bound: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'update_to_the_same_value_keeps_the_committed_record_bound') equals: #().
c that: 'rc6 test_a_raw_write_of_fields_binds_the_record_seen_at_the_first_binding: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'raw_write_of_fields_binds_the_record_seen_at_the_first_binding') equals: #().
c that: 'rc6 test_fields_back_to_a_kept_state_rebind_the_kept_record: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'fields_back_to_a_kept_state_rebind_the_kept_record') equals: #().
c that: 'rc6 test_writer_forms_of_ends: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'writer_forms_of_ends') equals: #().
c that: 'rc6 test_changing_an_order_date_rekeys_its_lines: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'changing_an_order_date_rekeys_its_lines') equals: #().
c that: 'rc6 test_order_total_and_customer_committed_are_maintained_by_deltas: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'order_total_and_customer_committed_are_maintained_by_deltas') equals: #().
c that: 'rc6 test_direct_mode_concurrent_lines_on_one_order_conflict: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'direct_mode_concurrent_lines_on_one_order_conflict') equals: #().
c that: 'rc6 test_concurrent_link_and_unlink_from_both_ends_of_an_inverse: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'concurrent_link_and_unlink_from_both_ends_of_an_inverse') equals: #().
c that: 'rc6 test_a_missing_required_field_is_a_constraint_error_named_by_its_rule: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'missing_required_field_is_a_constraint_error_named_by_its_rule') equals: #().
c that: 'rc6 test_a_required_field_is_required_on_every_write: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'required_field_is_required_on_every_write') equals: #().
c that: 'rc6 test_a_value_of_another_kind_is_refused_at_creation: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'value_of_another_kind_refused_at_creation') equals: #().
c that: 'rc6 test_a_value_of_another_kind_is_refused_at_update_and_relate: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'value_of_another_kind_refused_at_update_and_relate') equals: #().
c that: 'rc6 test_nil_and_unset_stay_allowed: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'nil_and_unset_stay_allowed') equals: #().
"=== the crossed cases (group task11_rules): rc6 test_semantic_relationship_rules.py over acme_rel and acme_rel_base
 (rc6 acme_rel_rules.py; _acmefixtures.st), the structural invariants of relationship atoms and the intents that
 unrelate through their context ==="
mine := EntityCases run: cases group: 'task11_rules' in: tree.
theirs := EntityCases rc6: cases group: 'task11_rules'.
c that: 'rc6 ran the cases of the group task11_rules' is: (theirs notNil and: [theirs size = mine size]) equals: true.
c that: 'rc6 test_relate_refuses_an_atom_that_violates_a_structural_invariant: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'relate_refuses_an_atom_that_violates_a_structural_invariant') equals: #().
c that: 'rc6 test_an_atom_cannot_be_updated_so_a_valid_atom_stays_valid: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'atom_cannot_be_updated') equals: #().
c that: 'rc6 test_unrelate_removes_an_atom_from_every_end_by_its_version: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'unrelate_removes_an_atom_from_every_end_by_its_version') equals: #().
c that: 'rc6 test_unrelate_names_an_atom_by_its_roles_and_fields: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'unrelate_names_an_atom_by_its_roles_and_fields') equals: #().
c that: 'rc6 test_concurrent_relate_and_unrelate_of_one_owner_conflict: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'concurrent_relate_and_unrelate_of_one_owner_conflict') equals: #().
c that: 'rc6 test_an_intent_unrelates_through_its_context: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'an_intent_unrelates_through_its_context') equals: #().
c that: 'rc6 test_the_refused_install_is_repaired_with_unrelate: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'refused_install_is_repaired_with_unrelate') equals: #().
c that: 'rc6 test_an_install_adding_a_structural_invariant_audits_the_stored_atoms: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'install_adding_a_structural_invariant_audits_the_stored_atoms') equals: #().
c report displayNl.
