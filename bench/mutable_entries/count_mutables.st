"count_mutables.st: the bench workload (bench/semantic_write.st's transaction), with each phase marked by a
 getenv of PBMARK_<phase>, for gdb_count.py, which counts protoCore's generate_mutable_ref calls (one per new entry
 in the global mutable table) per phase. No counting code runs in Smalltalk. The oids are seeded. After the
 measured commits it prints 'WORK commits <n> customers <c> total <t>' and 'count_mutables ok'.
 Usage: STPATH=<repo>/src protost count_mutables.st <parent dir> <warm-up commits> <measured commits>"
Import from: 'protobase'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'probe_common'.
| args parent warm n dir space db company step mark |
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
