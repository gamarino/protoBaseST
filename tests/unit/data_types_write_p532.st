"EXPECT: ok 4"
"Decision P5-32 over proposeType: and reclassify:as: (phase 5, Task 14): rc6 serialises the semantic operations of
 one transaction under its lock (transactions.py _semantic_operation), so another thread's declare_type or
 reclassify waits for the running operation; protoBaseST refuses it, never waits for it. The order is made by
 futures, not by timing: the operation itself sends the competing call to an actor and waits for its answer, so the
 call always runs while the operation holds (statement_writes_p532.st's pattern).
   - inside an operation of the transaction (_semanticOperation:), another thread's proposeType:... and
     reclassify:as: are refused with the P5-32 text, and neither is recorded;
   - once the operation has returned, the same calls from another thread run, and the commit stores them."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.

Object subclass: #TypeCompetitor.
"The call aBlock on the actor's thread: 'no error', or { the refusal's class name. its text }."
TypeCompetitor >> run: aBlock
  ^ [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }].

| c scratch tree space db tr s order other opText answer stored ann day |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/data-types-p532.XXXXXX' }) output trimSeparators.
other := [:aBlock | ((TypeCompetitor new asActor run: aBlock) waitWithin: 60000)].
opText := { #PBUserError. 'Another thread runs a semantic operation of this transaction; protoBaseST refuses a concurrent call rather than waiting for it (decision P5-32)' }.
ann := PBAttribution agent: 'ann'.
day := CalendarDate year: 2026 month: 1 day: 1.

space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
[db := space newDatabase: 'dt'.
 db run: [:t | t installModule: 'acme_sales'].
 db run: [:t | | ts |
   ts := t semanticSession.
   ts accept: (ts proposeType: 'acme.sales.RushOrder' supertypes: #('acme.sales.Order') elements: #() entity: nil)]
   attributedTo: ann.
 order := db run: [:t | | ts company bob |
   ts := t semanticSession.
   company := ts create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
   bob := ts create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> (Decimal fromString: '1000').
     'company' -> company }.
   (ts create: 'acme.sales.Order' with: { 'number' -> 1. 'date' -> day. 'company' -> company. 'customer' -> bob })
     entity].

 "1. Inside an operation of the transaction."
 tr := db newTransactionAttributedTo: ann.
 s := tr semanticSession.
 tr _semanticOperation: [
   answer := { other value: [s proposeType: 'acme.sales.PhoneOrder' supertypes: #('acme.sales.Order') elements: #()
       entity: nil].
     other value: [s reclassify: order as: 'acme.sales.RushOrder'] }].
 c that: 'P5-32: another thread''s proposeType: and reclassify:as: while an operation of the transaction runs are each refused with the P5-32 text, never waited for'
   is: answer equals: (Array new: 2 withAll: opText).
 c that: '... and neither is recorded: no proposal of the new type is pending, and the order is still an Order'
   is: { (s statementsAbout: 'acme.sales.PhoneOrder' kind: nil status: nil) size. (s typeOf: order) name }
   equals: { 0. 'acme.sales.Order' }.
 tr abort.

 "2. After the operation has returned, the same calls from another thread run and the commit stores them."
 tr := db newTransactionAttributedTo: ann.
 s := tr semanticSession.
 tr _semanticOperation: [s statementsAbout: 'acme.sales.Order' kind: nil status: nil].
 answer := { other value: [s proposeType: 'acme.sales.PhoneOrder' supertypes: #('acme.sales.Order') elements: #()
     entity: nil].
   other value: [s reclassify: order as: 'acme.sales.RushOrder'] }.
 c that: 'once the operation has returned, another thread''s proposeType: and reclassify:as: run'
   is: answer equals: #('no error' 'no error').
 tr commit.
 stored := db run: [:t | | ts |
   ts := t semanticSession.
   { ((ts statementsAbout: 'acme.sales.PhoneOrder' kind: nil status: nil) collect: [:i | i at: 'status']) asArray.
     (ts typeOf: order) name }].
 c that: '... and the commit stores both: the proposal, and the order reclassified as a RushOrder'
   is: stored equals: #(#('proposed') 'acme.sales.RushOrder')]
  ensure: [space close].
c report displayNl.
