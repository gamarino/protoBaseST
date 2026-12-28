"EXPECT: ok 1"
"Task 14's code-agreement group task14_code_str (tests/fixtures/data_type_cases.json) in the cluster mode, each step
 compared with rc6's (phase 5, Task 14 fix round 1; the standalone mode is data_types_write.st, the group mode
 data_types_write_group.st). A process of its own: the kit opens node n0's space over the image's directory, which
 is read at each lookup, and this process loads acme_service's code (_acmeservice.st) only at the case's import-code
 step, after the type is accepted; from then on n0's space finds it (TypeClusterCases >> _codeLoaded).
 rc6's side runs the group in a process of its own too. See _task14modes.st."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task14modes'.

| c scratch tree result |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 1 check not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/data-types-cluster-code-str.XXXXXX' }) output trimSeparators.
result := Task14Modes compare: TypeClusterCases group: 'task14_code_str' in: tree where: [:case | true].
c that: 'rc6 test_code_installed_over_a_data_type_must_state_the_same_type (str): every step of every task14_code_str case answers or refuses as rc6''s does, the code held back until import-code [cluster]'
  is: ((result at: 2) > 0 ifTrue: [result first] ifFalse: [#('no case ran')]) equals: #().
c report displayNl.
