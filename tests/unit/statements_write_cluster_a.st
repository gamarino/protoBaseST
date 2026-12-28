"EXPECT: ok 1"
"Task 13's statement cases (tests/fixtures/statement_write_cases.json, group task13_statements) in the cluster mode, each step
 compared with rc6's (phase 5, Task 13 fix round 1; the standalone mode is statements_write.st). See _task13modes.st.
 "
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task13modes'.

| c scratch tree result |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 1 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/statements-cluster-a.XXXXXX' }) output trimSeparators.
result := Task13Modes compare: StampClusterCases group: 'task13_statements' in: tree where: [:case | true].
c that: 'every step of every task13_statements case answers or refuses as rc6''s does [cluster]'
  is: ((result at: 2) > 0 ifTrue: [result first] ifFalse: [#('no case ran')]) equals: #().
c report displayNl.
