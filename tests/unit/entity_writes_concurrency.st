"EXPECT: ok 13"
"The entity writes of phase 5, Task 9 under concurrency: two transactions that write one cell conflict at commit as
 rc6's do (the conflict text and unit compared exactly), and a semantic operation records what rc6's records (the
 cells it reads and the three catalog roots whole, transactions.py semantic_operation :3469). The cases run on both
 sides (tests/fixtures/entity_write_cases.json, group 'concurrency'; _entitycases.st and
 tests/interop/py_rc6_entity_writes.py).

 Then what protoBaseST decides where rc6 takes a lock (decision P5-32): rc6 serialises the semantic operations of one
 transaction under its _semantic_lock (an RLock) and makes a commit or abort of another thread wait for it.
 protoBaseST takes no lock: an operation claims the transaction by compare-and-swap, and another thread's operation,
 commit or abort while it runs is refused (PBUserError) rather than made to wait; an operation nested in one of the
 same thread runs in place, and a commit or abort from inside an operation is refused with rc6's text, the
 transaction left active. These checks hold an operation open on the main thread and send the competing request from
 an actor, whose answer the main thread waits for: they are ordered by the wait, never by time."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

Object subclass: #Competitor.

"The competing requests, each on the actor's own thread: { the refusal's class name. its text }, or 'no error'."
Competitor >> run: aBlock
  ^ [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }].

| c scratch tree refusal cases mine theirs space db tr s other inner later |
c := Check new.
refusal := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }]].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/entity-writes-concurrency.XXXXXX' }) output trimSeparators.
cases := '../fixtures/entity_write_cases.json'.
other := [:aBlock | ((Competitor new asActor run: aBlock) waitWithin: 60000)].

"=== P5-32: one operation at a time per transaction, refused rather than waited for ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/p5-32').
[db := space newDatabase: 'ew'.
 db run: [:t | t installModule: 'ew_base'].
 tr := db newTransaction.
 s := tr semanticSession.
 tr _semanticOperation: [
   inner := s create: 'ew.Tag' with: { 'name' -> 'held' }.
   c that: 'another thread''s write while an operation of the transaction runs is refused, not waited for'
     is: (other value: [s create: 'ew.Tag' with: { 'name' -> 'racing' }])
     equals: { #PBUserError. 'Another thread runs a semantic operation of this transaction; protoBaseST refuses a concurrent one rather than waiting for it (decision P5-32)' }.
   c that: 'another thread''s commit while an operation runs is refused alike'
     is: (other value: [tr commit])
     equals: { #PBUserError. 'Cannot commit the transaction while another thread runs one of its semantic operations; protoBaseST refuses rather than waiting for it (decision P5-32)' }.
   c that: 'a commit from inside the operation is refused with rc6''s text'
     is: (refusal value: [tr commit])
     equals: { #PBUserError. 'Cannot commit the transaction inside one of its semantic operations; commit after the operation returns' }.
   c that: 'an abort from inside the operation is refused with rc6''s text'
     is: (refusal value: [tr abort])
     equals: { #PBUserError. 'Cannot abort the transaction inside one of its semantic operations; abort after the operation returns' }.
   c that: 'the transaction is still active after the refusals' is: tr isActive equals: true].
 c that: 'the nested create ran in place and its cell joined the transaction'
   is: (tr mutableNames includes: inner entity name) equals: true.
 later := s create: 'ew.Tag' with: { 'name' -> 'after' }.
 c that: 'the operation ended: a later write runs, and the commit writes both cells'
   is: (refusal value: [tr commit]) equals: 'no error'.
 c that: 'the committed cells are read back by a new transaction'
   is: ({ inner. later } collect: [:v | | reader |
     reader := PBEntityReader on: db newTransaction semanticSession.
     reader attribute: 'name' of: (reader versionAt: v entity name)])
   equals: #('held' 'after')]
  ensure: [space close].

"=== a failed operation is undone whole; a nested failure undoes the outer operation ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/undo').
[db := space newDatabase: 'ew'.
 db run: [:t | t installModule: 'ew_base'].
 tr := db newTransaction.
 s := tr semanticSession.
 c that: 'an operation that fails after a nested create leaves no cell'
   is: { refusal value: [tr _semanticOperation: [
       s create: 'ew.Tag' with: { 'name' -> 'gone' }.
       s create: 'ew.Tag' with: { 'code' -> 1 }]]. tr mutableNames size = db newTransaction mutableNames size }
   equals: { { #PBConstraintError. 'create(''ew.Tag''): ''ew.Tag'' has the required fields [''name''] with no value; required fields are given at creation' }. true }.
 tr abort]
  ensure: [space close].

"Without the rc6 venv the rest is skipped, honestly: the runner counts a last line 'SKIP: ...' as a skip."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  c report = 'ok 9' ifFalse: [c report displayNl. Smalltalk exit: 1].
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 4 checks not run' displayNl.
  Smalltalk exit: 0].

"=== the cases, each step's outcome compared with rc6's ==="
mine := EntityCases run: cases group: 'concurrency' in: tree.
theirs := EntityCases rc6: cases group: 'concurrency'.
c that: 'rc6 ran the cases of the group concurrency' is: (theirs notNil and: [theirs size = mine size]) equals: true.
#('concurrent_link_conflicts_on_the_shop' 'concurrent_creates_of_one_maker_end' 'semantic_operation_records') do: [:name |
  | a b |
  a := mine detect: [:x | x first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:x | x first = name] ifNone: [{ name. #('<missing>') }].
  c that: 'every step of the case ' , name , ' answers or refuses as rc6''s does'
    is: (EntityCases differences: { a } from: { b }) equals: #()].
c report displayNl.
