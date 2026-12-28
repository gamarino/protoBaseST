"EXPECT: ok 4"
"Decision P5-32 over the statement and note writes (phase 5, Task 13 fix round 1): rc6 serialises the semantic
 operations of one transaction under its lock (transactions.py _semantic_operation), so another thread's propose,
 accept or note waits for the running operation; protoBaseST refuses it, never waits for it. The order is made by
 futures, not by timing: the operation itself sends the competing call to an actor and waits for its answer, so the
 call always runs while the operation holds (entity_writes_concurrency.st's pattern).
   - inside an operation of the transaction (_semanticOperation:), another thread's propose:about:value:,
     accept: and note:named:value: are refused with the P5-32 text, and none of them is recorded (the acceptance
     policy is not such a window: it runs before the accept claims the transaction, outside every lock);
   - once the operation has returned, the same calls from another thread run, and the commit stores them."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

Object subclass: #StatementCompetitor.
"The call aBlock on the actor's thread: 'no error', or { the refusal's class name. its text }."
StatementCompetitor >> run: aBlock
  ^ [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }].

| c scratch tree space db tr s shop p other opText answer stored |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/statement-writes-p532.XXXXXX' }) output trimSeparators.
other := [:aBlock | ((StatementCompetitor new asActor run: aBlock) waitWithin: 60000)].
opText := { #PBUserError. 'Another thread runs a semantic operation of this transaction; protoBaseST refuses a concurrent call rather than waiting for it (decision P5-32)' }.

space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
[db := space newDatabase: 'ew'.
 db run: [:t | t installModule: 'ew_base'].
 shop := db run: [:t | | ts |
   ts := t semanticSession.
   ts create: 'ew.Shop' with: { 'name' -> 'Main'. 'region' -> (ts create: 'ew.Region' with: { 'name' -> 'North' }) }].
 p := db run: [:t | t semanticSession propose: 'definition' about: 'ew.Shop' value: { 'en' -> 'A place that sells' }].

 "1. Inside an operation of the transaction."
 tr := db newTransaction.
 s := tr semanticSession.
 tr _semanticOperation: [
   answer := { other value: [s propose: 'scope_note' about: 'ew.Shop' value: { 'en' -> 'Racing' }].
     other value: [s accept: p].
     other value: [s note: shop named: 'grade' value: 'A'] }].
 c that: 'P5-32: another thread''s propose, accept and note while an operation of the transaction runs are each refused with the P5-32 text, never waited for'
   is: answer equals: (Array new: 3 withAll: opText).
 c that: '... and none of them is recorded: the transaction holds no pending statement and no note of the shop'
   is: { (s statementsAbout: 'ew.Shop' kind: nil status: nil) size. (PBEntityReader on: s) notes: shop entity }
   equals: { 1. Dictionary new }.
 tr abort.

 "2. After the operation has returned, the same calls from another thread run and the commit stores them."
 tr := db newTransactionAttributedTo: (PBAttribution agent: 'ann').
 s := tr semanticSession.
 tr _semanticOperation: [s statementsAbout: 'ew.Shop' kind: nil status: nil].
 answer := { other value: [s propose: 'scope_note' about: 'ew.Shop' value: { 'en' -> 'After' }].
   other value: [s accept: p].
   other value: [s note: shop named: 'grade' value: 'A'] }.
 c that: 'once the operation has returned, another thread''s propose, accept and note run'
   is: answer equals: #('no error' 'no error' 'no error').
 tr commit.
 stored := db run: [:t | | ts |
   ts := t semanticSession.
   { ((ts statementsAbout: 'ew.Shop' kind: nil status: nil) collect: [:i | i at: 'status']) asArray asSortedCollection asArray.
     ((PBEntityReader on: ts) notes: shop entity) at: 'grade' ifAbsent: [nil] }].
 c that: '... and the commit stores the three: the new proposal, an acceptance (it supersedes the stored proposal, whose record is kept as written) and the note'
   is: stored equals: #(#('accepted' 'proposed' 'proposed') 'A')]
  ensure: [space close].
c report displayNl.
