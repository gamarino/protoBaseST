"sites.st: one section per site row of tests/unit/mutable_entries_sites.tsv. Each section calls its site 100 times
 on fixed inputs between getenv: 'PBMARK_site-<name>' and getenv: 'PBMARK_9end', for gdb_count.py, checks what the
 calls answered, and the program then prints 'sites ok <name>'. The oids are seeded.
 Usage: STPATH=<repo>/src protost sites.st <section>"
Import from: 'protobase'.
Import from: 'probe_common'.

| args name |
"The registered application class of the writer-tag section."
PBAtom subclass: #SiteInvoice.
SiteInvoice class >> typeName
  ^ 'acme.sites.Invoice'.

Object subclass: #Sites.

"The harness's own check that gdb counts: a two-element brace is born with one mutable-table entry."
Sites class >> calibrateBrace
  | last |
  Smalltalk getenv: 'PBMARK_site-calibrate-brace'.
  1 to: 100 do: [:k | last := { k. k }].
  Smalltalk getenv: 'PBMARK_9end'.
  (last at: 1) = 100 ifFalse: [^ Error signal: 'calibrate-brace: the loop did not run'].
  ^ self.

"PBTypeRegistry writerTag: (S10): the alias of PBKeyNode and a registered application name, 50 each."
Sites class >> writerTag
  | alias name a b |
  PBTypeRegistry register: SiteInvoice.
  alias := PBTypeRegistry tagFor: PBKeyNode.
  name := 'acme.sites.Invoice'.
  Smalltalk getenv: 'PBMARK_site-writer-tag'.
  1 to: 50 do: [:k |
    a := PBTypeRegistry writerTag: alias.
    b := PBTypeRegistry writerTag: name].
  Smalltalk getenv: 'PBMARK_9end'.
  (a == alias and: [b = name]) ifFalse: [^ Error signal: 'writer-tag: unexpected tags'].
  ^ self.

args := Smalltalk arguments.
name := args first.
name = 'calibrate-brace'
  ifTrue: [Sites calibrateBrace]
  ifFalse: [
    name = 'writer-tag'
      ifTrue: [Sites writerTag]
      ifFalse: [Error signal: 'sites.st: no section ' , name]].
('sites ok ' , name) displayNl.
