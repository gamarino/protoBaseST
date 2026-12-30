"EXPECT: ok 6"
"The seeded cases (a space rc6 wrote: 'earlier', 'seed_steps', 'erp') and the case over a file space it reopens
 ('file'), under cluster commits (fix wave closing round, re-review R7; ledger lines 205 and 254): rc6 writes the
 case's space as a standalone file space, and a three-node in-process cluster opens that directory (the conversion
 of a standalone space: the first lease re-commits its root as the first cluster root; _task11modes.st and
 _task13modes.st _seed:case:directory:database:); every transaction goes through n0, on the held node clock of
 CommitKit heldClockOptions, and every step's outcome is compared with rc6's. A reopen is the whole cluster stopped
 and started again over its directory (_task15modes.st MigrationClusterCases >> _reopen:).
 This file: Task 11's seeded cases (entity_write_cases.json task11_rows, 'earlier'), Task 12's (rule_report_cases.json
 task12_required and task12_queries), Task 13's (statement_write_cases.json
 task13_concepts), Task 15's (migration_cases.json, four groups) and Task 16's file case (uml_cases.json task16_rows).
 Task 16's seeded ERP and key cases are seeded_modes_cluster_erp_1.st and seeded_modes_cluster_erp_2.st."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task11modes'.
Import from: '_task13modes'.
Import from: '_task12modes'.
Import from: '_task16modes'.

| c scratch tree r |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 6 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/seeded-modes-cluster.XXXXXX' }) output trimSeparators.
r := Task11Modes compare: Task11ClusterCases groups: #('task11_rows') in: tree where: [:case | case includesKey: 'earlier'].
c that: 'every step of every seeded task11_rows case answers or refuses as rc6''s does [cluster, seeded]'
  is: (r first last > 0 ifTrue: [r first at: 2] ifFalse: [#('no case ran')]) equals: #().
r := (#('task12_required' 'task12_queries') collect: [:group |
  Task12Modes compare: StampClusterCases group: group in: tree where: [:case | Task12Modes isSeeded: case]]) asArray.
c that: 'every step of every seeded Task 12 case answers or refuses as rc6''s does, one case of each group [cluster, seeded]'
  is: (r collect: [:x | { x first. x at: 2 }]) asArray equals: #(#(#() 1) #(#() 1)).
r := Task13Modes compare: StampClusterCases group: 'task13_concepts' in: tree where: [:case | Task13Modes isSeeded: case].
c that: 'every step of every seeded task13_concepts case answers or refuses as rc6''s does [cluster, seeded]'
  is: ((r at: 2) > 0 ifTrue: [r first] ifFalse: [#('no case ran')]) equals: #().
r := (#('task15_value_types' 'task15_relationship_rules' 'task15_concurrency' 'task15_seeds') collect: [:group |
  Task15Modes compare: MigrationClusterCases group: group in: tree where: [:case | Task15Modes isSeeded: case]]) asArray.
c that: 'every step of every seeded Task 15 case answers or refuses as rc6''s does [cluster, seeded]'
  is: (r collect: [:x | (x at: 2) > 0 ifTrue: [x first] ifFalse: [#('no case ran')]]) asArray equals: #(#() #() #() #()).
c that: 'the seeded Task 15 cases all ran: 7, 3, 3 and 1 [cluster, seeded]'
  is: (r collect: [:x | x at: 2]) asArray equals: #(7 3 3 1).
r := Task16Modes compare: MigrationClusterCases group: 'task16_rows' in: tree where: [:case | (case at: 'file' ifAbsent: [false]) == true].
c that: 'the case over a file space it reopens answers as rc6''s does, the cluster stopped and started again [cluster, file]'
  is: { r first. r at: 2 } equals: #(#() 1).
c report displayNl.
