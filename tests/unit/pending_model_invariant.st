"EXPECT: ok 3"
"A transaction's pending model enforces the invariants it commits (Task 13c fix round 1, decision V-33). A
 transaction that installs acme_sales reads its pending model through the public PBSemanticStore verifiedModelOf:,
 and the Customer invariant 'committed <= credit_limit' is the expression tree of that model. Up to the fix the tree
 was the Array the declaration built: a caller's at:put: into it ran, the next read answered the planted tree, and
 the transaction's writes were checked against it. Swapping the operands made a valid Customer (credit_limit 1000)
 refused, and let a Customer with credit_limit -5, which the invariant refuses, be created and committed, so the
 shared database held data that breaks an enforced invariant of its stored catalog. Now the tree is its stored form
 (a PBFrozenList, as a stored model holds it), which has no writer: the plant is not understood, and the
 transaction enforces the declared invariant. Red at 0a874a8 (the 3 checks: 'written', a refused valid create, a
 committed -5). The work directory is a new mktemp -d under $WORK/scratch when WORK is set, else under
 ../interop/out; it is left in place."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.

| c scratch tree space db plant astOf attempt planted created committed |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/pending-model-invariant.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
"The Customer invariant's expression tree in the pending model of the transaction aTransaction."
astOf := [:aTransaction |
  (((((PBSemanticStore verifiedModelOf: aTransaction semanticSession snapshot) at: 'entities')
    at: 'acme.sales.Customer') at: 'constraints') first at: 'expression') at: 'ast'].
"Swap the operands of the tree: 'committed <= credit_limit' becomes 'credit_limit <= committed'. 'no writer' when
 at:put: is not understood, 'written' when it ran."
plant := [:anAst |
  [anAst at: 2 put: (anAst at: 3) copy; at: 3 put: #('attr' 'committed'). 'written']
    on: MessageNotUnderstood do: [:e |
      e message selector asString = 'at:put:' ifTrue: [e return: 'no writer'] ifFalse: [e pass]]].
"In a new transaction that installs acme_sales: try the plant, then create a Customer of credit limit aString and,
 when aBoolean, commit. Answers { the plant's answer. 'created' or 'committed', or the refusal's class and text }."
attempt := [:aString :aBoolean |
  | t ts company answer |
  t := db newTransaction.
  t installModule: 'acme_sales'.
  ts := t semanticSession.
  answer := plant value: (astOf value: t).
  { answer.
    [company := ts create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
     ts create: 'acme.sales.Customer' with: {
       'name' -> 'Bob'. 'credit_limit' -> (Decimal fromString: aString). 'company' -> company }.
     aBoolean ifTrue: [t commit. 'committed'] ifFalse: [t abort. 'created']]
      on: PBConstraintError do: [:e | t abort. e return: e class name , ': ' , e messageText] }].
[db := space newDatabase: 'acme'.
 planted := attempt value: '1000' value: false.
 c that: 'a write into the pending model''s expression tree is not understood (the tree has no writer)'
   is: planted first equals: 'no writer'.
 c that: 'a valid Customer is created: the transaction enforces the declared invariant, not a planted one'
   is: planted last equals: 'created'.
 committed := attempt value: '-5' value: true.
 created := db newTransaction installedModules.
 c that: 'a Customer that breaks the invariant is refused and nothing of the transaction is committed'
   is: { committed first. (committed last beginsWith: 'PBConstraintError: ')
     and: [committed last includesSubstring: 'exceeds the credit limit of Bob by 5']. created isEmpty }
   equals: { 'no writer'. true. true }]
  ensure: [space close].
c report displayNl.
