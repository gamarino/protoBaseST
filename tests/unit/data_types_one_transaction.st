"EXPECT: ok 3"
"A data type accepted and filled in one transaction, read through the transaction's object view, in a bounded time
 (phase 5, Task 14 fix round 1). The review's probe (accept a data_type, create records, read through tr view:, all
 in one transaction) did not finish in 300 s: every read of the transaction's catalog after its acceptance composed
 and verified the whole pending model again (about 1.1 s on this machine), and a create reads it many times, so the
 first create after the accept took about 16 s and the next ones longer. The verified model a transaction's pending
 installs and statements compose is now kept for those two immutable states (PBTransaction >> _pendingModelFor:items:,
 PBSemanticStore _pendingVerifiedModelOf:): composed once per pending state.
   - the scenario (an accept, then a company, a customer and eight orders of the data type and its code supertype,
     then a view read of each order and a session read) runs on an actor and must answer within 120 s; it prints
     the work done and its time;
   - the transaction's view of each order reads the code supertype's default 'open' (G4, rc6's data class);
   - two reads of the catalog of the same pending state answer the same model (it is kept, not composed again)."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.

Object subclass: #OneTransactionRun.
"The scenario in aDatabase, timed: { milliseconds. orders created. the view reads. the session read. whether two
 reads of the pending catalog answered one model }."
OneTransactionRun >> run: aDatabase
  | answer |
  answer := aDatabase run: [:t | | ts started company bob orders views kept |
    started := Time millisecondClockValue.
    ts := t semanticSession.
    ts accept: (ts proposeType: 'acme.sales.WebOrder' supertypes: #('acme.sales.Order') elements: #() entity: nil).
    company := ts create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
    bob := ts create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> (Decimal fromString: '1000').
      'company' -> company }.
    orders := (1 to: 8) collect: [:n |
      ts create: (n odd ifTrue: ['acme.sales.WebOrder'] ifFalse: ['acme.sales.Order']) with: { 'number' -> n.
        'date' -> (CalendarDate year: 2026 month: 1 day: n). 'company' -> company. 'customer' -> bob }].
    views := (orders collect: [:each | (t view: (t getMutable: each entity name)) at: 'state']) asArray.
    kept := (PBSemanticStore verifiedModelOf: (_PBTransactionVersion on: t))
      == (PBSemanticStore verifiedModelOf: (_PBTransactionVersion on: t)).
    { Time millisecondClockValue - started. orders size. views. (orders first at: 'state'). kept }]
    attributedTo: (PBAttribution agent: 'ann').
  ^ answer.

| c scratch tree space db answer |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/data-types-one-tx.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
[db := space newDatabase: 'dt'.
 db run: [:t | t installModule: 'acme_sales'].
 answer := [(OneTransactionRun new asActor run: db) waitWithin: 120000]
   on: Error do: [:e | e return: { #timedOut. e class name. e messageText }].
 ('one transaction: ' , answer printString) displayNl.
 c that: 'an accept, a company, a customer and eight orders of a data type and its code supertype, then a view read of each, in one transaction, answer within 120 s'
   is: ((answer at: 1) isNumber and: [(answer at: 2) = 8]) equals: true.
 c that: 'the transaction''s view of each order, of the data type or its code supertype, reads the code''s default (G4), and so does the session'
   is: ((answer at: 1) isNumber ifTrue: [{ answer at: 3. answer at: 4 }] ifFalse: [answer])
   equals: { Array new: 8 withAll: 'open'. 'open' }.
 c that: 'two reads of the catalog of one pending state answer one model: it is composed once per state'
   is: ((answer at: 1) isNumber ifTrue: [answer at: 5] ifFalse: [answer]) equals: true]
  ensure: [space close].
c report displayNl.
