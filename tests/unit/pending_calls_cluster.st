"EXPECT: ok 1"
"Retired in the fix wave (ledger line 280): never run by tests/run_tests.sh (TOOLING), since
 tests/interop/rc6_pending_replay_cluster.sh runs the same cases in the same mode and crosses every step; its removal is
 owed (RESUME.md, Deletions owed)."
"Task 17's calls over uncommitted writes (tests/fixtures/pending_cases.json, task17_pending) in the cluster mode, each
 step compared with rc6's, the whole answer of every call over the transaction's staged writes included (phase 5,
 Task 17; the standalone run of the cases is the full corpus replay's, rc6_semantic_replay_part<i>.sh, through
 tests/unit/_pendingreplay.st; pending_calls.st checks the cases only). See _task17modes.st."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task17modes'.

| c scratch tree result |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 1 check not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/pending-calls-cluster.XXXXXX' }) output trimSeparators.
result := Task17Modes compare: MigrationClusterCases group: 'task17_pending' in: tree part: 1 of: 1 seeded: true.
c that: 'every step of every task17_pending case answers or refuses as rc6''s does [cluster]'
  is: ((result at: 2) = 10 ifTrue: [result first] ifFalse: [{ (result at: 2) printString , ' cases ran, not 10' }]) equals: #().
c report displayNl.
