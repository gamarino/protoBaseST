"EXPECT: ok 39"
"Backfill and dry run (phase 5, Task 15): proto_db v2.0.0rc6 semantic/migrations.py backfill_batch :1812,
 backfill :1849 (one commit per batch, a cursor held by the call, the state replaced by the acceptance policy),
 check_nothing_left (complete only when nothing is left to convert), dry_run :1947 (writes nothing, records no
 precondition), and the fallible conversions audited at acceptance (audit_transaction :2263); notes promoted to a field
 (promote_note).
 Each case of tests/fixtures/migration_cases.json runs on both sides (tests/unit/_entitycases.st and
 tests/interop/py_rc6_entity_writes.py) and every step's outcome (an answer, or a refusal's class and text) is
 compared exactly with rc6's; a check names the rc6 test the cases transcribe (a parametrized test is one case per
 parameter, all in one check). The group and cluster modes of every group are migrations_write_group_*.st and
 migrations_write_cluster_*.st (_task15modes.st).
 The groups:
   task15_backfill     test_semantic_backfill.py: an interrupted backfill resumes, idempotence, the acceptance policy,
                       a batch conflicting with a concurrent change, a batch's reads, completion, history, dry runs,
                       fallible conversions at acceptance, attribute_to_role, relation_to_relationship, relax
   task15_notes        test_semantic_notes.py rows: a perennial name is no note, a read converted by a note, a
                       promote_note migration written, backfilled, refused and dry run"
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree cases mine theirs caseOf check |
c := Check new.
"The cases cross rc6's answers: without the rc6 venv nothing is run, and the runner counts the last line 'SKIP: ...'
 as a skip (semantic_write_gate.st)."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 39 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/backfill-write.XXXXXX' }) output trimSeparators.
cases := '../fixtures/migration_cases.json'.
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases differences: { a } from: { b }].
"One check per rc6 test: every case that transcribes it (a parametrized test, a test over two databases) equal."
check := [:aLabel :aNames | c that: aLabel
  is: (aNames inject: #() into: [:all :name | all , (caseOf value: name) asArray]) equals: #()].

"=== backfill and dry run (crossed; group task15_backfill) ==="
mine := EntityCases run: cases group: 'task15_backfill' in: tree.
theirs := EntityCases rc6: cases group: 'task15_backfill'.
c that: 'rc6 ran the cases of the group task15_backfill' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_an_interrupted_backfill_resumes_and_converges: every step answers or refuses as rc6''s does'
  value: #('an_interrupted_backfill_resumes_and_converges').
check value: 'rc6 test_a_backfill_is_idempotent: every step answers or refuses as rc6''s does'
  value: #('a_backfill_is_idempotent').
check value: 'rc6 test_a_backfill_on_behalf_of_someone_is_refused: every step answers or refuses as rc6''s does'
  value: #('a_backfill_on_behalf_of_someone_is_refused').
check value: 'rc6 test_a_backfill_batch_conflicts_with_a_concurrent_change_and_retries: every step answers or refuses as rc6''s does'
  value: #('a_backfill_batch_conflicts_with_a_concurrent_change_and_retries').
check value: 'rc6 test_a_backfill_batch_records_its_reads: every step answers or refuses as rc6''s does'
  value: #('a_backfill_batch_records_its_reads').
check value: 'rc6 test_a_migration_is_complete_only_when_nothing_is_left_to_convert: every step answers or refuses as rc6''s does'
  value: #('a_migration_is_complete_only_when_nothing_is_left_to_convert').
check value: 'rc6 test_a_snapshot_before_the_backfill_still_reads_the_old_shape: every step answers or refuses as rc6''s does'
  value: #('a_snapshot_before_the_backfill_still_reads_the_old_shape').
check value: 'rc6 test_a_dry_run_writes_nothing: every step answers or refuses as rc6''s does'
  value: #('a_dry_run_writes_nothing').
check value: 'rc6 test_a_dry_run_reports_the_failures: every step answers or refuses as rc6''s does'
  value: #('a_dry_run_reports_the_failures').
check value: 'rc6 test_a_migration_whose_conversion_fails_is_not_accepted: every step answers or refuses as rc6''s does'
  value: #('a_migration_whose_conversion_fails_is_not_accepted').
check value: 'rc6 test_a_migration_whose_conversion_converts_every_record_is_accepted: every step answers or refuses as rc6''s does'
  value: #('a_migration_whose_conversion_converts_every_record_is_accepted').
check value: 'rc6 test_a_record_written_before_the_acceptance_conflicts_it: every step answers or refuses as rc6''s does'
  value: #('a_record_written_before_the_acceptance_conflicts_it').
check value: 'rc6 test_an_earlier_failing_migration_does_not_block_a_later_one: every step answers or refuses as rc6''s does'
  value: #('an_earlier_failing_migration_does_not_block_a_later_one').
check value: 'rc6 test_a_dry_run_as_of_an_earlier_version: every step answers or refuses as rc6''s does'
  value: #('a_dry_run_as_of_an_earlier_version').
check value: 'rc6 test_attribute_to_role_links_the_target: every step answers or refuses as rc6''s does'
  value: #('attribute_to_role_links_the_target').
check value: 'rc6 test_attribute_to_role_refuses_a_target_of_another_type: every step answers or refuses as rc6''s does'
  value: #('attribute_to_role_refuses_a_target_of_another_type').
check value: 'rc6 test_attribute_to_role_backfills_and_links_after: every step answers or refuses as rc6''s does'
  value: #('attribute_to_role_backfills_and_links_after').
check value: 'rc6 test_relation_to_relationship_reads_transient_atoms: every step answers or refuses as rc6''s does'
  value: #('relation_to_relationship_reads_transient_atoms').
check value: 'rc6 test_relation_to_relationship_backfills_atoms_and_relates_after: every step answers or refuses as rc6''s does'
  value: #('relation_to_relationship_backfills_atoms_and_relates_after').
check value: 'rc6 test_relation_to_relationship_conversion_reads_constants_only: every step answers or refuses as rc6''s does'
  value: #('relation_to_relationship_conversion_reads_constants_only').
check value: 'rc6 test_relax_makes_a_required_field_optional: every step answers or refuses as rc6''s does'
  value: #('relax_makes_a_required_field_optional').
check value: 'rc6 test_relax_never_tightens: every step answers or refuses as rc6''s does'
  value: #('relax_never_tightens').
check value: 'rc6 test_complete_is_never_set_over_a_record_in_a_cell_of_another_supertype: every step answers or refuses as rc6''s does'
  value: #('complete_is_never_set_over_a_record_in_a_cell_of_another_supertype').
check value: 'rc6 test_complete_is_never_set_while_a_record_still_needs_conversion: every step answers or refuses as rc6''s does'
  value: #('complete_is_never_set_while_a_record_still_needs_conversion').
check value: 'rc6 test_a_record_written_in_the_old_shape_during_the_completing_batch_conflicts_it: every step answers or refuses as rc6''s does'
  value: #('a_record_written_in_the_old_shape_during_the_completing_batch_conflicts_it').
check value: 'rc6 test_batches_visit_each_cell_once: every step answers or refuses as rc6''s does'
  value: #('batches_visit_each_cell_once').
check value: 'rc6 test_a_conversion_never_creates_a_dangling_link: every step answers or refuses as rc6''s does'
  value: #('a_conversion_never_creates_a_dangling_link').
check value: 'rc6 test_a_target_removed_before_the_backfill_blocks_completion_until_the_record_is_repaired: every step answers or refuses as rc6''s does'
  value: #('a_target_removed_before_the_backfill_blocks_completion_until_the_record_is_repaired').
check value: 'rc6 test_a_removal_racing_a_converting_batch_conflicts_it: every step answers or refuses as rc6''s does'
  value: #('a_removal_racing_a_converting_batch_conflicts_it').
check value: 'rc6 test_read_time_conversion_equals_backfill: every step answers or refuses as rc6''s does'
  value: #('read_time_conversion_equals_backfill').

"=== notes promoted to fields (crossed; group task15_notes) ==="
mine := EntityCases run: cases group: 'task15_notes' in: tree.
theirs := EntityCases rc6: cases group: 'task15_notes'.
c that: 'rc6 ran the cases of the group task15_notes' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_a_name_a_migration_made_perennial_is_no_note: every step answers or refuses as rc6''s does'
  value: #('a_name_a_migration_made_perennial_is_no_note').
check value: 'rc6 test_a_read_converted_by_a_note_conflicts_with_a_change_of_the_notes: every step answers or refuses as rc6''s does'
  value: #('a_read_converted_by_a_note_conflicts_with_a_change_of_the_notes').
check value: 'rc6 test_a_write_after_the_promotion_stores_the_field_and_keeps_the_note: every step answers or refuses as rc6''s does'
  value: #('a_write_after_the_promotion_stores_the_field_and_keeps_the_note').
check value: 'rc6 test_a_backfill_writes_the_field_leaves_the_note_and_completes: every step answers or refuses as rc6''s does'
  value: #('a_backfill_writes_the_field_leaves_the_note_and_completes').
check value: 'rc6 test_a_note_of_another_kind_is_refused_on_read_and_reported_by_a_dry_run: every step answers or refuses as rc6''s does'
  value: #('a_note_of_another_kind_is_refused_on_read_and_reported_by_a_dry_run').
check value: 'rc6 test_a_promotion_takes_a_stored_field: every step answers or refuses as rc6''s does'
  value: #('a_promotion_takes_a_stored_field').
check value: 'rc6 test_a_promotion_conversion_reads_the_note_and_constants_only: every step answers or refuses as rc6''s does'
  value: #('a_promotion_conversion_reads_the_note_and_constants_only').
c report displayNl.
