"EXPECT: ok 2"
"Task 14's data-type and reclassification cases (tests/fixtures/data_type_cases.json, groups task14_types and
 task14_reclassify) in the cluster mode, each step compared with rc6's (phase 5, Task 14; the standalone mode is
 data_types_write.st). See _task14modes.st. Not run here: the groups task14_code_str and task14_code_int (the code
 agreement), whose code must be held back from the space's module directory until the type is accepted, which a
 cluster node's space, opened by the kit over the image's directory, does not take; they run in the standalone and
 group modes."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task14modes'.

| c scratch tree |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 2 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/data-types-cluster.XXXXXX' }) output trimSeparators.
#('task14_types' 'task14_reclassify') do: [:group | | result |
  result := Task14Modes compare: TypeClusterCases group: group in: tree where: [:case | (Task14Modes holdsCode: case) not].
  c that: 'every step of every ' , group , ' case answers or refuses as rc6''s does [cluster]'
    is: ((result at: 2) > 0 ifTrue: [result first] ifFalse: [#('no case ran')]) equals: #()].
c report displayNl.
