"probe_common.st: what the probes of this directory share: the seeded oids and the workload's self-report. A probe
 imports it from this directory, which is its working directory."
Import from: 'protobase'.
Import from: 'protobase/modules/acme_sales'.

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
