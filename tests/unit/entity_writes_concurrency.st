"EXPECT: ok 32"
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
 an actor, whose answer the main thread waits for: they are ordered by the wait, never by time.

 Last, the concurrency cases and the write cases run in the group and cluster modes, each compared with rc6's."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.
Import from: '_group_mode'.
Import from: '_cluster_commit'.

"The cases in the group mode (a filler commit first in every round, _group_mode.st) and in the cluster mode (node n0
 of a three-node in-process cluster, CommitKit of _cluster_commit.st, every transaction through n0): the same
 outcomes as in the standalone mode, which are rc6's."
GroupModeSpace subclass: #EntityGroupSpace.
EntityCases subclass: #EntityGroupCases.
EntityGroupCases >> _setDirectory: aPath database: aDatabaseName module: aModuleName
  space := EntityGroupSpace storage: (PBFileStorage path: aPath).
  space newDatabase: 'filler'.
  db := space newDatabase: aDatabaseName.
  db run: [:t | t installModule: aModuleName].
  txs := Dictionary new.
  labels := OrderedCollection new.
  ^ self.
EntityCases subclass: #EntityClusterCases instanceVariableNames: 'kit'.
EntityClusterCases >> _setDirectory: aPath database: aDatabaseName module: aModuleName
  aPath asFileReference ensureCreateDirectory.
  kit := CommitKit ids: #('n0' 'n1' 'n2') dir: aPath asFileReference
    options: (Dictionary new at: #leaseDuration put: 3000; at: #driftMargin put: 2000; at: #requestTimeout put: 300; yourself).
  kit openAll.
  space := kit space: 'n0'.
  db := space newDatabase: aDatabaseName.
  db run: [:t | t installModule: aModuleName].
  txs := Dictionary new.
  labels := OrderedCollection new.
  ^ self.
EntityClusterCases >> close
  kit shutdown.

Object subclass: #Competitor.

"The competing requests, each on the actor's own thread: { the refusal's class name. its text }, or 'no error'."
Competitor >> run: aBlock
  ^ [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }].

"The value of aBlock on the actor's thread, or { the refusal's class name. its text }."
Competitor >> answer: aBlock
  ^ [aBlock value] on: Error do: [:e | e return: { e class name. e messageText }].

"A transaction that runs a block once, on the thread of its first getMutable: (a hook in the middle of a read)."
PBTransaction subclass: #HookedTransaction instanceVariableNames: 'hook'.
HookedTransaction >> hook: aBlock
  hook := Atom on: aBlock.
HookedTransaction >> getMutable: aName
  | block |
  hook isNil ifFalse: [block := hook value. hook swap: [:old | nil]. block isNil ifFalse: [block value]].
  ^ super getMutable: aName.

"A transaction whose observation of a catalog root fails once, when armed (an injected failure in the success
 bookkeeping of a semantic operation: rc6 _read_catalog_roots, a storage read)."
PBTransaction subclass: #FailingObserveTransaction instanceVariableNames: 'armed'.
FailingObserveTransaction >> arm
  armed := Atom on: true.
FailingObserveTransaction >> _observe: aUnit token: aTokenBlock
  (armed notNil and: [armed value and: [aUnit root = '__semanticCatalog']]) ifTrue: [
    armed swap: [:old | false].
    ^ PBUnexpectedError signal: 'injected: the storage read of __semanticCatalog failed'].
  ^ super _observe: aUnit token: aTokenBlock.

"A transaction that runs a block once at the start of its commit's semantic checks (the window between the commit's
 claim and its #preparing state)."
PBTransaction subclass: #CheckHookTransaction instanceVariableNames: 'hook'.
CheckHookTransaction >> hook: aBlock
  hook := Atom on: aBlock.
CheckHookTransaction >> _checkSemanticCommit
  | block |
  hook isNil ifFalse: [block := hook value. hook swap: [:old | nil]. block isNil ifFalse: [block value]].
  ^ super _checkSemanticCommit.

"A resumable error (an application's own), resumed by an outer handler."
Error subclass: #ResumableProbe.
ResumableProbe >> isResumable
  ^ true.

| c scratch tree refusal cases mine theirs writes space db tr s other inner later opText readText x name rawRecord
  nameOf shop answer t1 t2 items readerOf hooked futures expected ask |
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
     equals: { #PBUserError. 'Another thread runs a semantic operation of this transaction; protoBaseST refuses a concurrent call rather than waiting for it (decision P5-32)' }.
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

"=== P5-32 over every transaction call (fix round 1): while an operation runs, another thread's raw writes, its
 reads and its session reads are refused in their own swap of the transaction's state, never applied in the middle
 of the operation and never lost by its undo; a session read holds the transaction for its whole call; the claim is
 always released; a resumed error does not resume an ended operation; operations of two transactions nest. The rc6
 rows (test_semantic_relations.py) make the other thread wait; protoBaseST refuses it (decision P5-32) ==="
opText := { #PBUserError. 'Another thread runs a semantic operation of this transaction; protoBaseST refuses a concurrent call rather than waiting for it (decision P5-32)' }.
readText := { #PBUserError. 'Another thread runs a semantic read of this transaction; protoBaseST refuses a concurrent write rather than waiting for it (decision P5-32)' }.
ask := [:aBlock | ((Competitor new asActor answer: aBlock) waitWithin: 60000)].
nameOf := [:aTr :aCell | | reader | reader := PBEntityReader on: aTr semanticSession.
  reader attribute: 'name' of: (reader versionAt: aCell)].
readerOf := [:aTr | PBEntityReader on: aTr semanticSession].
space := PBObjectSpace storage: (PBFileStorage path: tree , '/p5-32-calls').
[db := space newDatabase: 'ew'.
 db run: [:t | t installModule: 'ew_base'].
 db run: [:t | | ts r |
   ts := t semanticSession.
   x := ts create: 'ew.Tag' with: { 'name' -> 'committed' }.
   r := ts create: 'ew.Region' with: { 'name' -> 'North' }.
   shop := ts create: 'ew.Shop' with: { 'name' -> 'Main'. 'region' -> r }].
 name := x entity name.
 t2 := db newTransaction.
 rawRecord := t2 getMutable: ((t2 semanticSession create: 'ew.Tag' with: { 'name' -> 'raw' }) entity name).
 t2 abort.

 tr := db newTransaction.
 s := tr semanticSession.
 refusal value: [tr _semanticOperation: [
   s update: x with: { 'name' -> 'op' }.
   answer := { other value: [tr setMutable: name value: rawRecord].
     other value: [tr newMutable: 'ew.Tag#0000000000000000000000000000beef' value: rawRecord].
     other value: [tr removeMutable: name].
     other value: [tr setRootObject: 'raw' value: 1].
     other value: [tr getMutable: name].
     other value: [s describe: 'ew.Tag'] }.
   PBValidationError signal: 'the operation fails']].
 c that: 'rc6 test_a_raw_write_from_another_thread_waits_for_a_semantic_operation, refused (P5-32): another thread''s setMutable:, newMutable:, removeMutable:, setRootObject:, getMutable: and session read while an operation runs are refused, each in its own swap'
   is: answer equals: (Array new: 6 withAll: opText).
 c that: '... so the failed operation''s undo loses no write: the cell reads as the transaction had it'
   is: (nameOf value: tr value: name) equals: 'committed'.
 c that: '... and once the operation has returned, the other thread''s raw write is applied and read'
   is: { other value: [tr setMutable: name value: rawRecord]. nameOf value: tr value: name } equals: #('no error' 'raw').
 tr abort.

 tr := db newTransaction.
 s := tr semanticSession.
 tr _semanticOperation: [
   s create: 'ew.Item' with: { 'label' -> 'bolt'. 'shop' -> shop }.
   answer := { ask value: [((readerOf value: tr) navigate: 'items' from: shop entity) size]. other value: [tr commit]. other value: [tr abort].
     ask value: [((s query: ((Import from: 'json') JSON parse: '{"from": ["extent", "ew.Item"], "aggregate": ["count"]}')) at: 'rows') first at: 'count'] }].
 c that: 'rc6 test_a_read_from_another_thread_sees_a_semantic_operation_entirely_before_or_after, test_a_commit_from_another_thread_waits_for_a_semantic_operation, test_a_query_from_another_thread_sees_a_semantic_operation_entirely_before_or_after (refused, P5-32), and another thread''s abort: each refused while the operation runs'
   is: answer equals: { opText.
     { #PBUserError. 'Cannot commit the transaction while another thread runs one of its semantic operations; protoBaseST refuses rather than waiting for it (decision P5-32)' }.
     { #PBUserError. 'Cannot abort the transaction while another thread runs one of its semantic operations; protoBaseST refuses rather than waiting for it (decision P5-32)' }.
     opText }.
 c that: '... after the operation another thread reads it entirely, and its commit publishes both ends'
   is: { ask value: [((readerOf value: tr) navigate: 'items' from: shop entity) size]. other value: [tr commit].
     ((readerOf value: db newTransaction) navigate: 'items' from: shop entity) size.
     ((readerOf value: db newTransaction) navigate: 'items' from: shop entity) asArray
       collect: [:v | (v attribute: 'shop') entity = shop entity] }
   equals: { 1. 'no error'. 1. #(true) }.

 hooked := HookedTransaction _on: db.
 s := hooked semanticSession.
 hooked hook: [answer := other value: [s create: 'ew.Item' with: { 'label' -> 'nut'. 'shop' -> shop }]].
 c that: 'rc6 test_a_session_read_holds_the_transaction_for_its_whole_call, refused (P5-32): another thread''s write in the middle of a session read is refused, and the read answers the transaction as it was when it began'
   is: { ((readerOf value: hooked) navigate: 'items' from: shop entity) size. answer } equals: { 1. readText }.
 c that: '... after the read, the other thread''s write runs'
   is: (other value: [s create: 'ew.Item' with: { 'label' -> 'nut'. 'shop' -> shop }]) equals: 'no error'.
 hooked abort.

 tr := db newTransaction.
 s := tr semanticSession.
 futures := (1 to: 4) collect: [:n | Competitor new asActor run: [
   1 to: 10 do: [:i | | done |
     done := false.
     [done] whileFalse: [
       done := [s create: 'ew.Item' with: { 'label' -> (n printString , '-' , i printString). 'shop' -> shop }. true]
         on: PBUserError do: [:e | (e messageText includesSubstring: 'P5-32') ifFalse: [e pass]. e return: false]]]]].
 answer := futures collect: [:f | f waitWithin: 120000].
 expected := ((1 to: 4) inject: #('bolt') into: [:all :n | all , ((1 to: 10) collect: [:i | n printString , '-' , i printString])]) asSortedCollection asArray.
 items := (readerOf value: tr) navigate: 'items' from: shop entity.
 c that: 'rc6 test_semantic_operations_are_atomic_on_a_shared_transaction, under P5-32: four threads create forty items on one transaction, each refused call retried by its thread; every item is linked at both ends and the maintained count is exact'
   is: { answer asArray. (items asArray collect: [:v | v attribute: 'label']) asSortedCollection asArray.
     (items asArray allSatisfy: [:v | (v attribute: 'shop') entity = shop entity]).
     ((readerOf value: tr) attribute: 'count' of: ((readerOf value: tr) versionAt: shop entity name)) }
   equals: { Array new: 4 withAll: 'no error'. expected. true. 41 }.
 tr abort.

 tr := CheckHookTransaction _on: db.
 s := tr semanticSession.
 s create: 'ew.Tag' with: { 'name' -> 'checked' }.
 tr hook: [answer := { other value: [tr setMutable: name value: rawRecord].
   other value: [s create: 'ew.Tag' with: { 'name' -> 'late' }] }].
 c that: 'fix round 1, issue 1: a commit claims the transaction before its semantic checks, so another thread''s raw write or operation between the checks and the commit is refused, never committed unchecked'
   is: { refusal value: [tr commit]. answer. nameOf value: db newTransaction value: name }
   equals: { 'no error'. Array new: 2 withAll: #(#PBUserError 'The transaction is ending; start a new one'). 'committed' }.

 tr := FailingObserveTransaction _on: db.
 s := tr semanticSession.
 tr arm.
 c that: 'fix round 1, issue 2: a failure in an operation''s success bookkeeping (the catalog roots observed) takes the undo path, and the claim is released: the transaction aborts'
   is: { refusal value: [s create: 'ew.Tag' with: { 'name' -> 'lost' }]. tr semanticTouched. refusal value: [tr abort] }
   equals: { { #PBUnexpectedError. 'injected: the storage read of __semanticCatalog failed' }. #(). 'no error' }.

 tr := db newTransaction.
 s := tr semanticSession.
 answer := refusal value: [[tr _semanticOperation: [
     s create: 'ew.Tag' with: { 'name' -> 'first' }.
     ResumableProbe new signal: 'resumable'.
     s create: 'ew.Tag' with: { 'name' -> 'after the resume' }]]
   on: ResumableProbe do: [:e | e resume: nil]].
 c that: 'Minor 3: an error resumed by an outer handler does not resume the operation it ended: its next call is refused, nothing of it is left, and the transaction aborts'
   is: { answer. tr semanticTouched. refusal value: [tr abort] }
   equals: { { #PBUserError. 'The semantic operation of this transaction ended when an error left it; a handler that resumes the error does not resume the operation (decision P5-32)' }. #(). 'no error' }.

 t1 := db newTransaction.
 t2 := db newTransaction.
 answer := refusal value: [t1 _semanticOperation: [t2 _semanticOperation: [
   inner := t1 semanticSession create: 'ew.Tag' with: { 'name' -> 'nested' }.
   t2 semanticSession create: 'ew.Tag' with: { 'name' -> 'inside' }]]].
 c that: 'Minor 3: an operation of t1 inside one of t2 inside one of t1 runs in place in t1''s'
   is: { answer. (t1 mutableNames includes: inner entity name). t1 semanticTouched size. t2 semanticTouched size }
   equals: { 'no error'. true. 1. 1 }.
 t1 abort. t2 abort.

 tr := db newTransaction.
 s := tr semanticSession.
 answer := [tr _semanticOperation: [s create: 'ew.Tag' with: { 'name' -> 'warned' }. Warning signal: 'take care'. 'returned']]
   on: Warning do: [:e | e return: (refusal value: [tr abort])].
 c that: 'Minor 3: an abort from an outer Warning handler, which runs before the operation unwinds, is refused with a text that says so; the handler''s return ends the operation, and the transaction aborts'
   is: { answer. tr semanticTouched. refusal value: [tr abort] }
   equals: { { #PBUserError. 'Cannot abort the transaction while one of its semantic operations waits for a handler of its Warning; abort after the handler returns (decision P5-32)' }. #(). 'no error' }.
 answer := [tr := db newTransaction. s := tr semanticSession.
     tr _semanticOperation: [s create: 'ew.Tag' with: { 'name' -> 'warned' }. (Warning signal: 'take care') , ' resumed']]
   on: Warning do: [:e | e resume: 'the handler'].
 c that: '... and a Warning the handler resumes resumes the operation, which completes'
   is: { answer. tr semanticTouched size } equals: { 'the handler resumed'. 1 }.
 tr abort]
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
 tr abort.
 c that: 'a refused write inside run: reaches run:''s handler with the operation already ended, so its abort runs and the refusal is the write''s (an Error handler runs before the stack unwinds)'
   is: (refusal value: [db run: [:t | t semanticSession create: 'ew.Tag' with: { 'code' -> 1 }]])
   equals: { #PBConstraintError. 'create(''ew.Tag''): ''ew.Tag'' has the required fields [''name''] with no value; required fields are given at creation' }]
  ensure: [space close].

"Without the rc6 venv the rest is skipped, honestly: the runner counts a last line 'SKIP: ...' as a skip."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  c report = 'ok 24' ifFalse: [c report displayNl. Smalltalk exit: 1].
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 8 checks not run' displayNl.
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
"=== the concurrency cases and the write cases (entity_writes.st's group 'writes') in the group and cluster modes ==="
writes := EntityCases rc6: cases group: 'writes'.
{ 'group' -> EntityGroupCases. 'cluster' -> EntityClusterCases } do: [:mode |
  { 'concurrency' -> theirs. 'writes' -> writes } do: [:group | | modal |
    modal := mode value run: cases group: group key in: tree , '/' , mode key , '-' , group key.
    c that: 'every step of every ' , group key , ' case answers or refuses as rc6''s does [' , mode key , ']'
      is: ((group value notNil and: [group value size = modal size])
        ifTrue: [EntityCases differences: modal from: group value] ifFalse: [#('rc6 ran no cases')]) equals: #()]].
c report displayNl.
