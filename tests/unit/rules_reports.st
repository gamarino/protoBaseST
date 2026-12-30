"EXPECT: ok 46"
"Rule levels, audits, and commit and write reports (phase 5, Task 12; proto_db v2.0.0rc6 semantic/rules.py
 commit_reports :162, audit :459, audit_at :481; transactions.py _add_audit_report :3988 and the report part of
 _applied_maps :4737-4752; semantic/statements.py _check_rule_subject :276, _check_rule_level :396,
 _check_rule_exception :402, _check_verified_query :446, check_verified_reads :463; semantic/session.py
 commit_report :570).

 Each case of tests/fixtures/rule_report_cases.json runs on both sides (tests/unit/_entitycases.st and
 tests/interop/py_rc6_entity_writes.py) and every step's outcome (an answer, or a refusal's class and text, with
 the conflict's unit) is compared exactly with rc6's:
   task12_rules     a warned or an audited rule reports at commit and never refuses; a described rule is never
                    checked; an exception exempts one entity; the rule statements are checked (structural rules,
                    the value and the subject); the report adds no precondition; an exception accepted
                    concurrently conflicts the data write, a proposal does not; the next commit drops the report
                    (D77) and a raw commit too.
   task12_audits    an audit counts, samples, exempts, is stored and replaced, conflicts with a concurrent new
                    entity or a concurrent update of a cell it read, and records the cell names, each cell of the
                    type family and the report's key (or the absent root) as its only preconditions; two audits of
                    one rule conflict, of two rules compose (and two first audits conflict on the absent root);
                    refused for an unknown, a structural or a read-only audit; it describes the version the
                    transaction read, never its pending writes or statements; it reads the cells of subtypes; the
                    write reports (D99) are cleared by an audit and set again by a later violating write.
   task12_required  a stored nil required field (written by rc6 with the check off, as the rc6 test emulates the
                    earlier revision) is audited as acme.sales.Order.number.required.
   task12_queries   each kind checks its subject and value; a verified query's parameter declaration, its
                    'since', and its reads over the catalog (refused when it can never hold, proposed or
                    accepted; written when it depends on the data; a parameter not judged).
   task12_values    the format version of a record with and without UNKNOWN; UNKNOWN and NO_VALUE where a field
                    opts in; a refusal never quotes a personal or secret value.
 This file is the standalone mode; the group and cluster modes are rules_reports_group_a.st,
 rules_reports_group_b.st, rules_reports_cluster_a.st and rules_reports_cluster_b.st (_task12modes.st). A space protoBaseST writes with these operations is read back by rc6 in
 rules_reports_to_py.st.

 Then: rc6's check_statement over a model whose operational rule reads another entity (_far_model) refuses a checked
 level with protoBaseST's text (py_rc6_rule_level_far.py), and the evaluation of a rule at commit and in an audit
 runs through the guarded entry point (PBConstraints evaluateRule:...), which refuses with the space root held: a
 commit that reports and an audit that answers evaluated outside the root (rc6 spy_on_evaluation's assertion)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree cases mine theirs caseOf check group far rc6far space db model reader session pair refusedUnder |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 46 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/rules-reports.XXXXXX' }) output trimSeparators.
cases := '../fixtures/rule_report_cases.json'.
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases differences: { a } from: { b }].
check := [:aLabel :aName | c that: aLabel , ': every step answers or refuses as rc6''s does' is: (caseOf value: aName) equals: #()].
group := [:aGroup |
  mine := EntityCases run: cases group: aGroup in: tree , '/' , aGroup.
  theirs := EntityCases rc6: cases group: aGroup.
  c that: 'rc6 ran the cases of the group ' , aGroup is: (theirs notNil and: [theirs size = mine size]) equals: true].

"=== rule levels and commit reports (crossed) ==="
group value: 'task12_rules'.
check value: 'rc6 test_a_warned_rule_never_refuses_and_reports_the_violation' value: 'a_warned_rule_never_refuses_and_reports_the_violation'.
check value: 'rc6 test_a_described_rule_is_never_checked' value: 'a_described_rule_is_never_checked'.
check value: 'rc6 test_an_exception_exempts_one_entity' value: 'an_exception_exempts_one_entity'.
check value: 'rc6 test_a_structural_rule_admits_no_exception_and_no_level' value: 'a_structural_rule_admits_no_exception_and_no_level'.
check value: 'rc6 test_warned_rules_run_outside_the_root_lock (the report; the guard below)' value: 'warned_rules_run_outside_the_root_lock'.
check value: 'rc6 test_an_audited_rule_is_checked_at_commit_too' value: 'an_audited_rule_is_checked_at_commit_too'.
check value: 'rc6 test_a_rule_level_statement_on_a_checkable_rule_is_accepted' value: 'a_rule_level_statement_on_a_checkable_rule_is_accepted'.
check value: 'rc6 test_rule_statements_are_checked (five parameters)' value: 'rule_statements_are_checked'.
check value: 'rc6 test_the_report_adds_no_precondition' value: 'the_report_adds_no_precondition'.
check value: 'rc6 test_an_exception_accepted_concurrently_conflicts_the_data_write' value: 'an_exception_accepted_concurrently_conflicts_the_data_write'.
check value: 'rc6 test_a_proposal_concurrent_with_a_data_write_does_not_conflict_it' value: 'a_proposal_concurrent_with_a_data_write_does_not_conflict_it'.
check value: 'rc6 test_a_database_without_reports_keeps_its_roots' value: 'a_database_without_reports_keeps_its_roots'.
check value: 'the next commit drops the report, a raw commit too, and two rules report in rule order (D77)' value: 'the_next_commit_drops_the_report_and_two_rules_report_in_rule_order'.

"=== audits and write reports (crossed) ==="
group value: 'task12_audits'.
check value: 'rc6 test_an_audit_counts_and_samples' value: 'an_audit_counts_and_samples'.
check value: 'rc6 test_an_audit_skips_exempted_entities_and_counts_them' value: 'an_audit_skips_exempted_entities_and_counts_them'.
check value: 'rc6 test_the_audit_is_stored_and_replaced_by_the_next_one' value: 'the_audit_is_stored_and_replaced_by_the_next_one'.
check value: 'rc6 test_an_audit_conflicts_with_a_concurrent_new_entity' value: 'an_audit_conflicts_with_a_concurrent_new_entity'.
check value: 'rc6 test_two_audits_of_one_rule_conflict_and_of_two_rules_do_not' value: 'two_audits_of_one_rule_conflict_and_of_two_rules_do_not'.
check value: 'two first audits of two rules conflict on the absent __semanticReports (rc6 _add_audit_report)' value: 'two_first_audits_of_two_rules_conflict_on_the_absent_root'.
check value: 'rc6 test_an_audit_runs_outside_the_root_lock_and_records_no_precondition_through_its_evaluation (the units; the guard below)' value: 'an_audit_records_no_precondition_through_its_evaluation'.
check value: 'rc6 test_an_audit_of_a_structural_unknown_or_unauditable_rule_is_refused' value: 'an_audit_of_a_structural_unknown_or_unauditable_rule_is_refused'.
check value: 'rc6 test_an_audit_in_a_read_only_session_is_refused' value: 'an_audit_in_a_read_only_session_is_refused'.
check value: 'rc6 test_an_audit_in_a_writing_transaction_describes_the_version_it_read_only' value: 'an_audit_in_a_writing_transaction_describes_the_version_it_read_only'.
check value: 'rc6 test_an_audit_ignores_the_pending_statements_of_its_transaction' value: 'an_audit_ignores_the_pending_statements_of_its_transaction'.
check value: 'rc6 test_an_audit_covers_the_cells_of_subtypes (as the audit it serves: its count and its units)' value: 'an_audit_covers_the_cells_of_subtypes'.
check value: 'rc6 test_a_concurrent_update_of_an_audited_cell_conflicts_the_audit' value: 'a_concurrent_update_of_an_audited_cell_conflicts_the_audit'.
check value: 'rc6 test_an_audit_clears_the_write_report_and_a_later_violating_write_sets_it_again' value: 'an_audit_clears_the_write_report_and_a_later_violating_write_sets_it_again'.
check value: 'rc6 test_a_transaction_that_audits_and_violates_keeps_both' value: 'a_transaction_that_audits_and_violates_keeps_both'.
check value: 'rc6 test_two_concurrent_violating_writes_do_not_conflict_and_the_later_version_is_kept' value: 'two_concurrent_violating_writes_do_not_conflict_and_the_later_version_is_kept'.

"=== a stored nil required field (crossed; the seed is rc6's) ==="
group value: 'task12_required'.
check value: 'rc6 test_a_required_field_judges_what_the_write_does_not_stored_data' value: 'a_required_field_judges_what_the_write_does_not_stored_data'.

"=== statement kinds and verified queries (crossed) ==="
group value: 'task12_queries'.
check value: 'rc6 test_each_kind_checks_its_subject_and_value (ten parameters)' value: 'each_kind_checks_its_subject_and_value'.
check value: 'rc6 test_a_parameter_declaration_is_checked_when_proposed (six parameters)' value: 'a_parameter_declaration_is_checked_when_proposed'.
check value: 'rc6 test_m3_a_verified_query_does_not_fix_since' value: 'a_verified_query_does_not_fix_since'.
check value: 'rc6 test_a_verified_query_that_can_never_hold_is_refused_when_written_with_the_query_message [proposed], test_a_verified_query_that_depends_on_the_data_is_written and test_a_parameter_is_not_judged_when_written' value: 'a_verified_query_refused_proposed_written_and_a_parameter_not_judged'.
check value: 'rc6 test_a_verified_query_that_can_never_hold_is_refused_when_written_with_the_query_message [accepted]' value: 'a_verified_query_that_can_never_hold_is_refused_when_accepted'.

"=== value kinds and format versions (crossed) ==="
group value: 'task12_values'.
check value: 'rc6 test_a_record_without_unknown_stays_format_4 and test_a_record_holding_unknown_is_version_8' value: 'the_format_version_of_a_record_with_and_without_unknown'.
check value: 'rc6 test_unknown_and_no_value_stay_allowed_where_the_field_opts_in' value: 'unknown_and_no_value_stay_allowed_where_the_field_opts_in'.
check value: 'rc6 test_a_refusal_never_quotes_the_value_of_a_personal_or_secret_field' value: 'a_refusal_never_quotes_the_value_of_a_personal_or_secret_field'.

"=== rc6 test_a_rule_level_statement_cannot_raise_an_uncheckable_rule_to_a_checked_level (crossed) ==="
far := PBItemMap new.
far at: 'modules' put: PBItemMap new; at: 'module_set' put: #();
  at: 'entities' put: (PBItemMap new at: 't.T' put: (PBItemMap new
    at: 'type_name' put: 't.T';
    at: 'attributes' put: { PBItemMap new at: 'name' put: 'other'; at: 'target' put: 't.T'; at: 'cardinality' put: '0..1'; yourself };
    at: 'constraints' put: { PBItemMap new at: 'name' put: 'far'; at: 'scope' put: 'entity';
      at: 'meaning' put: 'The other one is positive';
      at: 'expression' put: (PBItemMap new at: 'ast' put: #('>' #('attr' 'other' 'n') #('const' 0)); yourself);
      at: 'enforced' put: false; at: 'level' put: 'described'; yourself };
    yourself); yourself); yourself.
rc6far := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && PYTHONPATH="$PYTHONPATH_RC6" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" ../interop/py_rc6_rule_level_far.py' }.
c that: 'rc6 test_a_rule_level_statement_cannot_raise_an_uncheckable_rule_to_a_checked_level: protoBaseST refuses (proposed, accepted) and accepts (described, a retraction) as rc6''s check_statement does, with its texts'
  is: ((#(#('warned' 'proposed' nil) #('warned' 'accepted' nil) #('audited' 'proposed' nil) #('audited' 'accepted' nil)
      #('described' 'proposed' nil) #('warned' 'retracted' 'a retraction needs the rule only')
      #('audited' 'retracted' 'a retraction needs the rule only')) collect: [:row | | item outcome |
    item := PBItemMap new.
    item at: 'kind' put: 'rule_level'; at: 'subject' put: 't.T.far'; at: 'value' put: row first; at: 'status' put: (row at: 2).
    (row at: 3) isNil ifFalse: [item at: 'reason' put: (row at: 3)].
    outcome := [PBStatements checkWrite: item model: far. nil] on: Error do: [:e |
      e return: ((e isKindOf: PBValidationError) ifTrue: [e messageText] ifFalse: [e class name , ': ' , e messageText])].
    EntityCases canonical: { row first. row at: 2. outcome }]) asArray)
  equals: (rc6far output lines select: [:l | l beginsWith: '[']) asArray.

"=== the evaluation runs through the guarded entry point (P-C) ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/guard').
[[db := space newDatabase: 'db'.
 db run: [:t | t installModule: 'acme_sales'].
 db run: [:t | t installModule: 'acme_rules'].
 pair := db run: [:t | | s co bob |
   s := t semanticSession.
   co := s create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
   bob := s create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> (Decimal fromString: '9000'). 'company' -> co }.
   bob entity name].
 "refused by the rule guard itself (PBConstraints evaluateRule:..., PBPurity checkNotHoldingRoot:), its whole text,
  never any other refusal that mentions the root (ledger line 204)"
 refusedUnder := [:aBlock | [PBRootHeld during: aBlock. 'not refused'] on: PBUnexpectedError do: [:e |
   e return: (e messageText = ('An operational rule was reached with the space root held: no user code runs there '
     , '(P-C); this is a defect of proto_db, please report it') ifTrue: ['refused'] ifFalse: [e messageText])]].
 session := db newTransaction semanticSession.
 model := session _verified.
 reader := (PBEntityReader on: session) conceptReader: (PBEntityReader on: session) schema.
 c that: 'the commit reports evaluate each rule through PBConstraints evaluateRule:..., which refuses with the space root held; the commit above reported outside it'
   is: { refusedUnder value: [PBRules commitReports: model touched: { { pair. session snapshot getMutable: pair } }
       items: #() reader: reader].
     (db newTransaction semanticSession commitReport collect: [:r | r at: 'rule']) asArray }
   equals: #('refused' #('acme.sales.Customer.limit_cap')).
 c that: 'an audit evaluates through the same guarded entry point: refused with the space root held, answered outside it'
   is: { refusedUnder value: [db newTransaction semanticSession audit: 'acme.sales.Customer.limit_cap'].
     (db newTransaction semanticSession audit: 'acme.sales.Customer.limit_cap') at: 'violators' }
   equals: { 'refused'. { pair } }]
  on: Error do: [:e | c that: 'the guard section runs to its end' is: e class name , ': ' , e messageText equals: nil]]
  ensure: [space close].
c report displayNl.
