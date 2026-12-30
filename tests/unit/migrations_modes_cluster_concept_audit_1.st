"EXPECT: ok 1"
"Task 15's cases (tests/fixtures/migration_cases.json, task15_concept_audit; part 1 of 2 (the cases at positions p with p \\ 2 = 1)) in the cluster mode, each step
 compared with rc6's (phase 5, Task 15; the standalone mode is concept_audit_write.st and _2.st). See _task15modes.st.
 The seeded cases (a space rc6 writes) run under cluster commits in seeded_modes_cluster.st (_task15modes.st)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task15modes'.

| c scratch tree |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 1 check not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/migrations-cluster-concept_audit_1.XXXXXX' }) output trimSeparators.
#('task15_concept_audit') do: [:group | | result |
  result := Task15Modes compare: MigrationClusterCases group: group in: tree part: 1 of: 2 seeded: false.
  c that: 'every step of every ' , group , ' case of part 1 of 2 but the seeded ones answers or refuses as rc6''s does [cluster]'
    is: ((result at: 2) > 0 ifTrue: [result first] ifFalse: [#('no case ran')]) equals: #()].
c report displayNl.
