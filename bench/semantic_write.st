"semantic_write.st: the semantic write path (plan phase 5, Task 23 Step 4), measured by bench/run_semantic_write.sh
 under perf stat. Indicative only: no comparison with proto_db is made or implied.

 Usage: STPATH=<repository>/src protost semantic_write.st <parent directory> <n>
   <parent directory>  an existing directory; the run writes a new space under it, named space-<pid>-<millis>, so
                       that each of perf's repetitions writes its own
   <n>                 the number of write transactions; 0 measures the fixed cost (start-up, loading, the space,
                       the install of acme_sales and the company), which the runner subtracts

 The database 'acme' installs acme_sales (the demo's module, docs/kit/semantic/acme_sales.py) and holds one company
 (ACME), written in one transaction. Then each of the n transactions runs, through aDatabase run: and a semantic
 session over the transaction, two writes: create:with: of the customer 'Customer <i>' with the credit limit i and
 the company, then update:with: of that customer to the credit limit i + 1. The checks proto_db runs at commit run
 too (the enforced invariant committed <= credit_limit among them). A write is counted only after run: answered,
 that is after its transaction committed; the block answers how many writes it made, counted from what they answer
 and leave (a version of acme.sales.Customer from the create, the new limit read back after the update), and a
 retried block answers again, so a write is never counted twice.

 After the space is closed, the run opens it again (a new PBObjectSpace over the same files) and reads, in a
 snapshot of the last version, every acme.sales.Customer through the model view: how many there are and the exact
 sum of their credit limits. It prints:
   SPACE <the space directory>
   WORK n=<n> created=<creates committed> updated=<updates committed> commits=<transactions committed>
     customers=<customers read back> total=<their credit limits, summed>     (one line)
   semantic_write ok <n>
 The runner checks the WORK line against the expected work (created = updated = commits = customers = n, total =
 the sum of i + 1 for i from 1 to n, n(n + 3)/2), and has proto_db v2.0.0rc6 read each space it wrote: the same
 count and total through rc6's own semantic session, and the space of the last run through rc6's verifier with
 identical dumps (tests/interop/_rc6_verify_dumps.sh). A run that did not do the work is never reported."
Import from: 'protobase'.
Import from: 'protobase/modules/acme_sales'.
| args parent n dir space db company created updated commits written back backDb view customers total |
args := Smalltalk arguments.
args size = 2 ifFalse: [Error signal: 'usage: protost semantic_write.st <parent directory> <n>'].
parent := args first.
n := (args at: 2) asNumber.
(n isInteger and: [n >= 0]) ifFalse: [Error signal: 'n is a non-negative integer, not ' , (args at: 2)].
dir := parent , '/space-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString.
dir asFileReference exists ifTrue: [Error signal: 'the space directory exists already: ' , dir].
created := 0.
updated := 0.
commits := 0.
space := PBObjectSpace storage: (PBFileStorage path: dir).
[db := space newDatabase: 'acme'.
 db run: [:tr | tr installModule: 'acme_sales'].
 company := db run: [:tr | (tr semanticSession create: 'acme.core.Company' with: { 'name' -> 'ACME' }) entity].
 1 to: n do: [:i |
   written := db run: [:tr | | s c |
     s := tr semanticSession.
     c := s create: 'acme.sales.Customer'
       with: { 'name' -> ('Customer ' , i printString). 'credit_limit' -> (Decimal fromString: i printString).
               'company' -> company }.
     s update: c with: { 'credit_limit' -> (Decimal fromString: (i + 1) printString) }.
     "The work is counted from what the writes answer and leave, never assumed: a create that answered a version
      of the type, and an update whose new limit the transaction reads back."
     { c typeName = 'acme.sales.Customer' ifTrue: [1] ifFalse: [0].
       ((tr getMutable: c entity name) _state at: 'credit_limit') = (Decimal fromString: (i + 1) printString)
         ifTrue: [1] ifFalse: [0] }].
   created := created + written first.
   updated := updated + written last.
   commits := commits + 1]]
  ensure: [space close].
"Read back from the files, through a new space."
back := PBObjectSpace storage: (PBFileStorage path: dir).
[backDb := back openDatabase: 'acme'.
 view := (backDb snapshotAt: backDb history first) model.
 customers := (view extentOf: 'acme.sales.Customer') members.
 total := 0.
 customers do: [:each | total := PBDecimalMath exactAdd: total to: (each at: 'credit_limit')]]
  ensure: [back close].
('SPACE ' , dir) displayNl.
('WORK n=' , n printString , ' created=' , created printString , ' updated=' , updated printString , ' commits='
  , commits printString , ' customers=' , customers size printString , ' total='
  , ([:text | text isString ifTrue: [text] ifFalse: [text printString]] value: (PBAgentRead toJson: total))) displayNl.
('semantic_write ok ' , n printString) displayNl.
