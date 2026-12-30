"EXPECT: ok 11"
"Backfill and dry run, the second third (phase 5, Task 15): as backfill.st, which runs the
 first third of the group task15_backfill and task15_notes; backfill_c.st runs the last third (one file runs in well
 under the runner's ten minutes, not the group).
 Each case of tests/fixtures/migration_cases.json runs on both sides (tests/unit/_entitycases.st and
 tests/interop/py_rc6_entity_writes.py) and every step's outcome (an answer, or a refusal's class and text) is
 compared exactly with rc6's; a check names the rc6 test the cases transcribe (a parametrized test is one case per
 parameter, all in one check). The group and cluster modes of every group are migrations_modes_group_*.st and
 migrations_modes_cluster_*.st (_task15modes.st).
 The group:
   task15_backfill     its second third"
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
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/backfill-b-write.XXXXXX' }) output trimSeparators.
cases := '../fixtures/migration_cases.json'.
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases unorderedDifferences: { a } from: { b }].
"One check per rc6 test: every case that transcribes it (a parametrized test, a test over two databases) equal."
check := [:aLabel :aNames | c that: aLabel
  is: (aNames inject: #() into: [:all :name | all , (caseOf value: name) asArray]) equals: #()].

"=== backfill and dry run (crossed; group task15_backfill, part 2 of 3: the rc6 tests in order, split in 3) ==="
mine := EntityCases run: cases group: 'task15_backfill' in: tree only: #('a_migration_whose_conversion_converts_every_record_is_accepted' 'a_record_written_before_the_acceptance_conflicts_it' 'an_earlier_failing_migration_does_not_block_a_later_one' 'a_dry_run_as_of_an_earlier_version' 'attribute_to_role_links_the_target' 'attribute_to_role_refuses_a_target_of_another_type' 'attribute_to_role_backfills_and_links_after' 'relation_to_relationship_reads_transient_atoms' 'relation_to_relationship_backfills_atoms_and_relates_after' 'relation_to_relationship_conversion_reads_constants_only').
theirs := EntityCases rc6: cases group: 'task15_backfill' only: #('a_migration_whose_conversion_converts_every_record_is_accepted' 'a_record_written_before_the_acceptance_conflicts_it' 'an_earlier_failing_migration_does_not_block_a_later_one' 'a_dry_run_as_of_an_earlier_version' 'attribute_to_role_links_the_target' 'attribute_to_role_refuses_a_target_of_another_type' 'attribute_to_role_backfills_and_links_after' 'relation_to_relationship_reads_transient_atoms' 'relation_to_relationship_backfills_atoms_and_relates_after' 'relation_to_relationship_conversion_reads_constants_only').
c that: 'rc6 ran the cases of part 2 of 3 of the group task15_backfill' is: (theirs notNil and: [theirs size = mine size]) equals: true.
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
c report displayNl.
