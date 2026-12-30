"EXPECT: ok 2"
"Task 12's rule, audit and report cases (tests/fixtures/rule_report_cases.json, groups task12_audits task12_queries) in the cluster mode, each
 step compared with rc6's (phase 5, Task 12; the standalone mode is rules_reports.st). See _task12modes.st.
 The case a_verified_query_that_can_never_hold_is_refused_when_accepted is not run here: it starts from a space rc6
 writes, and seeded_modes_cluster.st runs it under cluster commits (_task12modes.st)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task12modes'.

| c scratch tree result |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 2 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/rules-cluster-b.XXXXXX' }) output trimSeparators.
result := Task12Modes compare: StampClusterCases group: 'task12_audits' in: tree where: [:case | (Task12Modes isSeeded: case) not].
c that: 'every step of every task12_audits case that starts from no rc6 space answers or refuses as rc6''s does [cluster]'
  is: ((result at: 2) > 0 ifTrue: [result first] ifFalse: [#('no case ran')]) equals: #().
result := Task12Modes compare: StampClusterCases group: 'task12_queries' in: tree where: [:case | (Task12Modes isSeeded: case) not].
c that: 'every step of every task12_queries case that starts from no rc6 space answers or refuses as rc6''s does [cluster]'
  is: ((result at: 2) > 0 ifTrue: [result first] ifFalse: [#('no case ran')]) equals: #().
c report displayNl.
