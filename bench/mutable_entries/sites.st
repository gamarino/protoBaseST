"sites.st: one section per site row of tests/unit/mutable_entries_sites.tsv. Each section calls its site 100 times
 on fixed inputs between getenv: 'PBMARK_site-<name>' and getenv: 'PBMARK_9end', for gdb_count.py, checks what the
 calls answered, and the program then prints 'sites ok <name>'. The oids are seeded.
 Usage: STPATH=<repo>/src protost sites.st <section>"
Import from: 'protobase'.
Import from: 'probe_common'.

| args name |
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
