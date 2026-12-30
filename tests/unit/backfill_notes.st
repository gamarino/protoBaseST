"EXPECT: ok 8"
"Notes promoted to a field (phase 5, Task 15): proto_db v2.0.0rc6 semantic/migrations.py promote_note, read,
 written, backfilled, refused and dry run. Split from backfill.st in the fix wave (final review F4: backfill.st ran
 269 s alone, over the 250 s a file may take); the cases, the comparison and the checks are unchanged.
 Each case of tests/fixtures/migration_cases.json's group task15_notes runs on both sides (tests/unit/_entitycases.st
 and tests/interop/py_rc6_entity_writes.py) and every step's outcome (an answer, or a refusal's class and text) is
 compared exactly with rc6's; a check names the rc6 test the case transcribes. The group and cluster modes of the
 group are migrations_modes_{group,cluster}_names_notes.st (_task15modes.st).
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
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 8 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/backfill-notes.XXXXXX' }) output trimSeparators.
cases := '../fixtures/migration_cases.json'.
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases unorderedDifferences: { a } from: { b }].
"One check per rc6 test: every case that transcribes it (a parametrized test, a test over two databases) equal."
check := [:aLabel :aNames | c that: aLabel
  is: (aNames inject: #() into: [:all :name | all , (caseOf value: name) asArray]) equals: #()].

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
