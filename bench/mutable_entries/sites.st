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

"PBFormat featuresOfTag:state:hasParents: (S12), 20 calls of each of five inputs: a PBKeyNode record, a
 PBEntityRecord of an application type with parents, a catalog Constraint with an evolved field, an Extension and a
 Role whose states reach their own predicates."
Sites class >> formatFeatures
  | node entity constraint extension role nodeState entityState constraintState extensionState roleState a b c d e |
  node := PBTypeRegistry tagFor: PBKeyNode.
  entity := 'acme.sites.Thing'.
  constraint := 32.
  extension := 'proto_db.catalog.Extension'.
  role := 30.
  nodeState := PBFrozenDict withAssociations: { 'height' -> 1. 'key' -> 'k'. 'value' -> 1. 'left' -> nil. 'right' -> nil }.
  entityState := PBFrozenDict withAssociations: { 'name' -> 'x'. 'credit_limit' -> 1 }.
  constraintState := PBFrozenDict withAssociations: { 'name' -> 'c'. 'level' -> 'warned' }.
  extensionState := PBFrozenDict withAssociations: {
    'module' -> 'data:m'. 'entity' -> (PBFrozenDict withAssociations: { 'complete' -> true }) }.
  roleState := PBFrozenDict withAssociations: { 'name' -> 'r'. 'cardinality' -> 'one'. 'inverse_cardinality' -> '2..5' }.
  Smalltalk getenv: 'PBMARK_site-format-features'.
  1 to: 20 do: [:k |
    a := PBFormat featuresOfTag: node state: nodeState hasParents: false.
    b := PBFormat featuresOfTag: entity state: entityState hasParents: true.
    c := PBFormat featuresOfTag: constraint state: constraintState hasParents: false.
    d := PBFormat featuresOfTag: extension state: extensionState hasParents: false.
    e := PBFormat featuresOfTag: role state: roleState hasParents: false].
  Smalltalk getenv: 'PBMARK_9end'.
  (a = #() and: [b = #('parents') and: [c = #('catalog' 'semantic_evolution') and: [
    d = #('catalog' 'semantic_evolution') and: [e = #('catalog' 'semantic_evolution')]]]])
    ifFalse: [^ Error signal: 'format-features: unexpected features ' , { a. b. c. d. e } printString].
  ^ self.

args := Smalltalk arguments.
name := args first.
name = 'calibrate-brace'
  ifTrue: [Sites calibrateBrace]
  ifFalse: [
    name = 'writer-tag'
      ifTrue: [Sites writerTag]
      ifFalse: [
        name = 'format-features'
          ifTrue: [Sites formatFeatures]
          ifFalse: [Error signal: 'sites.st: no section ' , name]]].
('sites ok ' , name) displayNl.
