"count_mutables.st: the bench workload (bench/semantic_write.st's transaction), with each phase marked by a
 getenv of PBMARK_<phase>, for gdb_count.py, which counts protoCore's generate_mutable_ref calls (one per new entry
 in the global mutable table) per phase. No counting code runs in Smalltalk. The oids are seeded. After the
 measured commits it prints 'WORK commits <n> customers <c> total <t>' and 'count_mutables ok'.
 Usage: STPATH=<repo>/src protost count_mutables.st <parent dir> <warm-up commits> <measured commits>"
Import from: 'protobase'.
Import from: 'protobase/modules/acme_sales'.
| args parent warm n dir space db company step mark |
"Seeded oids (decision V-1): a probe-only redefinition of _PBOidPool class >> _batch, a linear congruential
 generator with the seed 12345. _mark: still sets the version and variant bits. Without it the counts are not
 deterministic: random oids change the shape of the trees, so the length of every path copy. Never in src/."
Object subclass: #SeededOids classVariableNames: 'N'.
SeededOids class >> bytes: count
  | a |
  a := Array new: count.
  1 to: count do: [:i | N := ((N ifNil: [12345]) * 1103515245 + 12345) \\ 2147483648. a at: i put: (N bitShift: -16) \\ 256].
  ^ ByteArray withAll: a.
_PBOidPool class >> _batch
  ^ self _mark: (SeededOids bytes: self batchSize * 16).

"The workload's self-report, read back from the files through a new space, in a snapshot of the last version,
 after every counted phase. A measured commit is one whose customer is read back with the updated credit limit."
Object subclass: #WorkReport.
WorkReport class >> report: aDirectory warm: warm
  | back backDb view customers commits total |
  back := PBObjectSpace storage: (PBFileStorage path: aDirectory).
  commits := 0.
  total := 0.
  [backDb := back openDatabase: 'acme'.
   view := (backDb snapshotAt: backDb history first) model.
   customers := (view extentOf: 'acme.sales.Customer') members.
   customers do: [:each | | name i limit |
     name := each at: 'name'.
     i := (name copyFrom: 10 to: name size) asNumber.
     limit := each at: 'credit_limit'.
     (i > warm and: [limit = (Decimal fromString: (i + 1) printString)]) ifTrue: [commits := commits + 1].
     total := PBDecimalMath exactAdd: total to: limit]]
    ensure: [back close].
  ('WORK commits ' , commits printString , ' customers ' , customers size printString , ' total '
    , ([:text | text isString ifTrue: [text] ifFalse: [text printString]] value: (PBAgentRead toJson: total))) displayNl.

args := Smalltalk arguments.
parent := args first.
warm := (args at: 2) asNumber.
n := (args at: 3) asNumber.
dir := parent , '/space-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString.
space := PBObjectSpace storage: (PBFileStorage path: dir).
mark := [:name :on | on ifTrue: [Smalltalk getenv: 'PBMARK_' , name]].
step := [:i :on | db run: [:tr | | s c |
  mark value: '1begin' value: on.
  s := tr semanticSession.
  mark value: '2create' value: on.
  c := s create: 'acme.sales.Customer'
    with: { 'name' -> ('Customer ' , i printString). 'credit_limit' -> (Decimal fromString: i printString).
            'company' -> company }.
  mark value: '3update' value: on.
  s update: c with: { 'credit_limit' -> (Decimal fromString: (i + 1) printString) }.
  mark value: '4commit' value: on.
  1].
  mark value: '5between' value: on].
[db := space newDatabase: 'acme'.
 db run: [:tr | tr installModule: 'acme_sales'].
 company := db run: [:tr | (tr semanticSession create: 'acme.core.Company' with: { 'name' -> 'ACME' }) entity].
 1 to: warm do: [:i | step value: i value: false].
 warm + 1 to: warm + n do: [:i | step value: i value: true].
 Smalltalk getenv: 'PBMARK_9end']
  ensure: [space close].
WorkReport report: dir warm: warm.
('measured commits ' , n printString) displayNl.
'count_mutables ok' displayNl.
