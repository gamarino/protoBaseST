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

"PBFormat _featuresOfTag:state:hasParents:, the writer's path to the features (S12), 20 calls of each of five
 inputs: a PBKeyNode record, an entity record of an application type (its tag and state) with parents, a catalog Constraint with an evolved field, an Extension and a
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
    a := PBFormat _featuresOfTag: node state: nodeState hasParents: false.
    b := PBFormat _featuresOfTag: entity state: entityState hasParents: true.
    c := PBFormat _featuresOfTag: constraint state: constraintState hasParents: false.
    d := PBFormat _featuresOfTag: extension state: extensionState hasParents: false.
    e := PBFormat _featuresOfTag: role state: roleState hasParents: false].
  Smalltalk getenv: 'PBMARK_9end'.
  (a = #() and: [b = #('parents') and: [c = #('catalog' 'semantic_evolution') and: [
    d = #('catalog' 'semantic_evolution') and: [e = #('catalog' 'semantic_evolution')]]]])
    ifFalse: [^ Error signal: 'format-features: unexpected features ' , { a. b. c. d. e } printString].
  ^ self.

"PBRecordHeader encodeKind:payload: (S13) over a 300-byte payload, 100 calls."
Sites class >> recordHeader
  | payload record |
  payload := ByteArray withAll: ((1 to: 300) asArray collect: [:i | i \\ 256]).
  Smalltalk getenv: 'PBMARK_site-record-header'.
  1 to: 100 do: [:k | record := PBRecordHeader encodeKind: 1 payload: payload].
  Smalltalk getenv: 'PBMARK_9end'.
  (record size = 315 and: [(PBRecordHeader decode: record) length = 300
    and: [((PBRecordHeader decode: record) payloadOfRecord: record) = payload]])
    ifFalse: [^ Error signal: 'record-header: unexpected record'].
  ^ self.

"A save of a fresh one-node atom (S17, the push facts kept in the save): 100 PBObjects of one field, built and
 given their oids before the mark, each saved into a new PBFileStorage as a new record (walk, record, push, place
 and cache insertion)."
Sites class >> pushAndCache
  | dir st atoms ptrs |
  dir := (OSProcess run: 'mktemp' arguments: { '-d'. '../out/mutable_entries/push-and-cache.XXXXXX' }) output trimSeparators.
  st := PBFileStorage path: dir , '/space'.
  atoms := Array new: 100.
  1 to: 100 do: [:k | atoms at: k put: (PBObject withAll: { 'n' -> k })].
  1 to: 100 do: [:k | (atoms at: k) oid].
  ptrs := Array new: 100.
  st save: (PBObject withAll: { 'n' -> 0 }).
  Smalltalk getenv: 'PBMARK_site-push-and-cache'.
  1 to: 100 do: [:k | ptrs at: k put: (st save: (atoms at: k))].
  Smalltalk getenv: 'PBMARK_9end'.
  ((1 to: 100) allSatisfy: [:k | ((PBObject unloadedAt: (ptrs at: k) storage: st) stateAt: 'n') = k])
    ifFalse: [^ Error signal: 'push-and-cache: a saved record does not load back'].
  st atomCacheSize >= 100 ifFalse: [^ Error signal: 'push-and-cache: the saves were not cached'].
  st close.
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
          ifFalse: [
            name = 'record-header'
              ifTrue: [Sites recordHeader]
              ifFalse: [
                name = 'push-and-cache'
                  ifTrue: [Sites pushAndCache]
                  ifFalse: [Error signal: 'sites.st: no section ' , name]]]]].
('sites ok ' , name) displayNl.
