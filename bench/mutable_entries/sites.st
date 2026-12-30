"sites.st: one section per site row of tests/unit/mutable_entries_sites.tsv. Each section calls its site 100 times
 on fixed inputs between getenv: 'PBMARK_site-<name>' and getenv: 'PBMARK_9end', for gdb_count.py, checks what the
 calls answered, and the program then prints 'sites ok <name>'. The oids are seeded.
 Usage: STPATH=<repo>/src protost sites.st <section>"
Import from: 'protobase'.

| args name |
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

Object subclass: #Sites.

"The harness's own check that gdb counts: a two-element brace is born with one mutable-table entry."
Sites class >> calibrateBrace
  | last |
  Smalltalk getenv: 'PBMARK_site-calibrate-brace'.
  1 to: 100 do: [:k | last := { k. k }].
  Smalltalk getenv: 'PBMARK_9end'.
  (last at: 1) = 100 ifFalse: [^ Error signal: 'calibrate-brace: the loop did not run'].
  ^ self.

args := Smalltalk arguments.
name := args first.
name = 'calibrate-brace'
  ifTrue: [Sites calibrateBrace]
  ifFalse: [Error signal: 'sites.st: no section ' , name].
('sites ok ' , name) displayNl.
