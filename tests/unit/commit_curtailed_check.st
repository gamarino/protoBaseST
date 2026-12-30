"EXPECT: ok 4"
"A commit whose semantic checks are left by an exit other than an Error is aborted, never left claimed (phase 5
 fix wave, final review F9). PBTransaction >> _commitThrough: takes the commit's #ending claim, then runs the semantic
 checks (_checkSemanticCommit). An Error there aborts the transaction and is signalled. Any other exit (an
 Exception that is not an Error, a process terminated while the checks run) used to leave the transaction active and
 claimed #ending, where every later call, abort included, was refused with 'The transaction is ending'. Here the
 checks signal an Exception that is not an Error (PBConstraints checkCommit:, redefined in this process only), the
 caller handles it with return:, and the transaction is aborted: its state is aborted and abort says so, as after
 any refusal. An Error keeps its old behaviour: the transaction is aborted and the Error reaches the caller. No rc6
 space is needed: the commit's own state machine is under test, and no write reaches the storage."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.

"The semantic checks of every commit in this process: an Exception that is not an Error, or an Error, as the case asks."
PBConstraints class >> checkCommit: aTransaction
  (aTransaction getRootObject: 'mode') = 'error' ifTrue: [^ PBUnexpectedError signal: 'the checks failed'].
  ^ Exception new signal: 'the checks left by an Exception that is not an Error'.

| c scratch tree space db attempt |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/commit-curtailed.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
"One commit attempt with the checks in aMode: { what reached the caller. the state after. what abort says }."
attempt := [:aMode | | tr seen |
  tr := db newTransaction.
  tr setRootObject: 'mode' value: aMode.
  tr semanticSession create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
  seen := [tr commit. 'committed'] on: Exception do: [:e | e return: e class name].
  { seen. tr isActive. [tr abort. 'aborted again'] on: PBUserError do: [:e | e return: e messageText] }].
[db := space newDatabase: 'acme'.
 db run: [:t | t installModule: 'acme_sales'].
 c that: 'checks left by an Exception that is not an Error: the transaction is aborted, not left ending'
   is: (attempt value: 'exception')
   equals: #(#Exception false 'The transaction is aborted; start a new one').
 c that: 'checks that fail with an Error: the transaction is aborted and the Error reaches the caller, as before'
   is: (attempt value: 'error')
   equals: #(#PBUnexpectedError false 'The transaction is aborted; start a new one').
 c that: 'nothing of either commit was published (the database holds no mode root)'
   is: (db run: [:t | t getRootObject: 'mode']) equals: nil.
 c that: 'a commit after them runs (nothing is left claimed in the database)'
   is: (db run: [:t | t setRootObject: 'after' value: 1. 'done']) equals: 'done']
  ensure: [space close].
c report displayNl.
