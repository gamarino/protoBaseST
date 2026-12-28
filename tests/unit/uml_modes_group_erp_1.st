"EXPECT: ok 1"
"Task 16's cases (tests/fixtures/uml_cases.json, task16_erp; part 1 of 3 (the cases at positions p with p \\ 3 = 1)) in the group mode,
 each step compared with rc6's (phase 5, Task 16; the standalone mode is uml_writes_erp_1.st and uml_writes_erp_2.st). See _task16modes.st."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task16modes'.

| c scratch tree |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 1 check not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/uml-modes-group_erp_1.XXXXXX' }) output trimSeparators.
#('task16_erp') do: [:group | | result |
  result := Task16Modes compare: MigrationGroupCases group: group in: tree part: 1 of: 3 seeded: true.
  c that: 'every step of every ' , group , ' case of part 1 of 3 answers or refuses as rc6''s does [group]'
    is: ((result at: 2) > 0 ifTrue: [result first] ifFalse: [#('no case ran')]) equals: #()].
c report displayNl.
