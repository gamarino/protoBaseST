"EXPECT: ok 3"
"Task 15's cases (tests/fixtures/migration_cases.json, task15_value_types, task15_uml, task15_relationship_rules; every case) in the cluster mode, each step
 compared with rc6's (phase 5, Task 15; the standalone mode is migrations_write_2.st, promotion_write.st). See _task15modes.st.
 The seeded cases (a space rc6 writes) run under cluster commits in seeded_modes_cluster.st (_task15modes.st)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task15modes'.

| c scratch tree |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 3 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/migrations-cluster-types_uml_rules.XXXXXX' }) output trimSeparators.
#('task15_value_types' 'task15_uml' 'task15_relationship_rules') do: [:group | | result |
  result := Task15Modes compare: MigrationClusterCases group: group in: tree part: 1 of: 1 seeded: false.
  c that: 'every step of every ' , group , ' case but the seeded ones answers or refuses as rc6''s does [cluster]'
    is: ((result at: 2) > 0 ifTrue: [result first] ifFalse: [#('no case ran')]) equals: #()].
c report displayNl.
