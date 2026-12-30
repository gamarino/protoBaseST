"EXPECT: ok 2"
"The seeded cases (a space rc6 wrote: 'earlier', 'seed_steps', 'erp') and the case over a file space it reopens
 ('file'), under cluster commits (fix wave closing round, re-review R7; ledger lines 205 and 254): rc6 writes the
 case's space as a standalone file space, and a three-node in-process cluster opens that directory (the conversion
 of a standalone space: the first lease re-commits its root as the first cluster root; _task11modes.st and
 _task13modes.st _seed:case:directory:database:); every transaction goes through n0, on the held node clock of
 CommitKit heldClockOptions, and every step's outcome is compared with rc6's. A reopen is the whole cluster stopped
 and started again over its directory (_task15modes.st MigrationClusterCases >> _reopen:).
 This file: Task 16's seeded ERP cases (uml_cases.json task16_erp, rc6's erp_db) at the odd positions of the group (part 2 of 2: the even positions), and its seeded key cases (task16_keys)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task16modes'.

| c scratch tree r names |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 2 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/seeded-modes-cluster-erp-2.XXXXXX' }) output trimSeparators.
names := (EntityCases casesOf: Task16Modes cases group: 'task16_erp') asArray collect: [:case | case at: 'name'].
r := Task16Modes compare: MigrationClusterCases group: 'task16_erp' in: tree where: [:case |
  (Task16Modes isSeeded: case) and: [(names indexOf: (case at: 'name')) \\ 2 = 0]].
c that: 'every step of every seeded task16_erp case of part 2 answers or refuses as rc6''s does [cluster, seeded]'
  is: { r first. r at: 2 } equals: { #(). 11 }.
r := Task16Modes compare: MigrationClusterCases group: 'task16_keys' in: tree where: [:case | Task16Modes isSeeded: case].
c that: 'every step of every seeded task16_keys case answers or refuses as rc6''s does [cluster, seeded]'
  is: { r first. r at: 2 } equals: #(#() 5).
c report displayNl.
