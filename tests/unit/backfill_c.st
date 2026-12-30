"EXPECT: ok 11"
"Backfill and dry run, the last third (phase 5, Task 15): as backfill.st and backfill_b.st.
 Each case of tests/fixtures/migration_cases.json runs on both sides (tests/unit/_entitycases.st and
 tests/interop/py_rc6_entity_writes.py) and every step's outcome (an answer, or a refusal's class and text) is
 compared exactly with rc6's; a check names the rc6 test the cases transcribe (a parametrized test is one case per
 parameter, all in one check). The group and cluster modes of every group are migrations_modes_group_*.st and
 migrations_modes_cluster_*.st (_task15modes.st).
 The group:
   task15_backfill     its last third"
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree cases mine theirs caseOf check |
c := Check new.
"The cases cross rc6's answers: without the rc6 venv nothing is run, and the runner counts the last line 'SKIP: ...'
 as a skip (semantic_write_gate.st)."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 11 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/backfill-c-write.XXXXXX' }) output trimSeparators.
cases := '../fixtures/migration_cases.json'.
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases unorderedDifferences: { a } from: { b }].
"One check per rc6 test: every case that transcribes it (a parametrized test, a test over two databases) equal."
check := [:aLabel :aNames | c that: aLabel
  is: (aNames inject: #() into: [:all :name | all , (caseOf value: name) asArray]) equals: #()].

"=== backfill and dry run (crossed; group task15_backfill, part 3 of 3: the rc6 tests in order, split in 3) ==="
mine := EntityCases run: cases group: 'task15_backfill' in: tree only: #('relax_makes_a_required_field_optional' 'relax_never_tightens' 'complete_is_never_set_over_a_record_in_a_cell_of_another_supertype' 'complete_is_never_set_while_a_record_still_needs_conversion' 'a_record_written_in_the_old_shape_during_the_completing_batch_conflicts_it' 'batches_visit_each_cell_once' 'a_conversion_never_creates_a_dangling_link' 'a_target_removed_before_the_backfill_blocks_completion_until_the_record_is_repaired' 'a_removal_racing_a_converting_batch_conflicts_it' 'read_time_conversion_equals_backfill').
theirs := EntityCases rc6: cases group: 'task15_backfill' only: #('relax_makes_a_required_field_optional' 'relax_never_tightens' 'complete_is_never_set_over_a_record_in_a_cell_of_another_supertype' 'complete_is_never_set_while_a_record_still_needs_conversion' 'a_record_written_in_the_old_shape_during_the_completing_batch_conflicts_it' 'batches_visit_each_cell_once' 'a_conversion_never_creates_a_dangling_link' 'a_target_removed_before_the_backfill_blocks_completion_until_the_record_is_repaired' 'a_removal_racing_a_converting_batch_conflicts_it' 'read_time_conversion_equals_backfill').
c that: 'rc6 ran the cases of part 3 of 3 of the group task15_backfill' is: (theirs notNil and: [theirs size = mine size]) equals: true.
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
check value: 'rc6 test_read_time_conversion_equals_backfill over one fixed example (12 rows, 4 of them updated; rc6 draws 60 examples with hypothesis, tests/property/test_semantic_migration_property.py): every step answers or refuses as rc6''s does'
  value: #('read_time_conversion_equals_backfill').
c report displayNl.
