"EXPECT: ok 3"
"Task 11's entity-write cases in the group mode (part b: the groups ('task11_relations' 'task11_rules' 'task11_rows'); the six
 groups in one file outgrew the runner's 600 s on a loaded machine, Task 23), each step compared with rc6's (phase 5, Task 11 fix round 1;
 the plan's Task 11 Step 3, the three modes; the standalone mode is intents_run.st, semantic_commit_checks.st and
 semantic_checks_crossed.st). See _task11modes.st."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task11modes'.

| c scratch tree results |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/task11-group-b.XXXXXX' }) output trimSeparators.
results := Task11Modes compare: Task11GroupCases groups: #('task11_relations' 'task11_rules' 'task11_rows') in: tree where: [:case | true].
results do: [:r |
  c that: 'every step of every ' , r first , ' case answers or refuses as rc6''s does [group]'
    is: ((r at: 3) > 0 ifTrue: [r at: 2] ifFalse: [#('no case ran')]) equals: #()].
c report displayNl.
