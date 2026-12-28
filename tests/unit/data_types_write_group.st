"EXPECT: ok 4"
"Task 14's data-type and reclassification cases (tests/fixtures/data_type_cases.json, every group) in the group mode,
 each step compared with rc6's (phase 5, Task 14; the standalone mode is data_types_write.st). See _task14modes.st."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task14modes'.

| c scratch tree |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 4 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/data-types-group.XXXXXX' }) output trimSeparators.
#('task14_types' 'task14_reclassify' 'task14_code_str' 'task14_code_int') do: [:group | | result |
  result := Task14Modes compare: TypeGroupCases group: group in: tree where: [:case | true].
  c that: 'every step of every ' , group , ' case answers or refuses as rc6''s does [group]'
    is: ((result at: 2) > 0 ifTrue: [result first] ifFalse: [#('no case ran')]) equals: #()].
c report displayNl.
