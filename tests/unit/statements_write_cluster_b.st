"EXPECT: ok 2"
"Task 13's statement cases (tests/fixtures/statement_write_cases.json, group task13_concepts) in the cluster mode, each step
 compared with rc6's (phase 5, Task 13 fix round 1; the standalone mode is statements_write.st). See _task13modes.st.
 The seeded cases (a_stored_qualified_defined_concept_is_retracted_but_never_accepted_or_replaced and
 a_database_that_already_holds_the_clash_still_opens_and_installs) start from a standalone space rc6 writes, which
 the cluster mode does not take as its storage: they run in the standalone and group modes only."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task13modes'.

| c scratch tree result |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 2 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/statements-cluster-b.XXXXXX' }) output trimSeparators.
result := Task13Modes compare: StampClusterCases group: 'task13_concepts' in: tree where: [:case | (Task13Modes isSeeded: case) not].
c that: 'every step of every task13_concepts case but the two seeded ones answers or refuses as rc6''s does [cluster]'
  is: ((result at: 2) > 0 ifTrue: [result first] ifFalse: [#('no case ran')]) equals: #().
c that: 'the concept-change audit case: only its two commits differ from rc6''s, refused with the gate text naming Task 15 [cluster]'
  is: (result at: 3) equals: { true. #(17 20). #(true true). true }.
c report displayNl.
