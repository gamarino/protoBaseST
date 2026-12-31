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
 inputs: a PBKeyNode record, an entity record of an application type (its tag and state) with parents, a catalog
 Constraint with an evolved field, an Extension and a Role whose states reach their own predicates."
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

"PBDeltaPlan preconditions:ranges: (P1) over a fixed log of 12 units, 100 plans: 2 root units ('d', 'e'), 3 keys and
 1 index group of 'd', 4 cells, and 2 ranges of 'd' (its own keys, and the index 'r')."
Sites class >> deltaPlan
  | unit log ranges plan |
  unit := [:kind :root :key :index | (PBUnit kind: kind root: root key: key index: index) -> key printString].
  log := {
    unit value: #root value: 'd' value: nil value: nil.
    unit value: #key value: 'd' value: 'k1' value: nil.
    unit value: #key value: 'd' value: 'k2' value: nil.
    unit value: #indexGroup value: 'd' value: 'g' value: 'r'.
    unit value: #root value: 'e' value: nil value: nil.
    unit value: #key value: 'd' value: 'k3' value: nil.
    unit value: #cell value: nil value: 'c1' value: nil.
    unit value: #cell value: nil value: 'c2' value: nil.
    unit value: #cell value: nil value: 'c3' value: nil.
    unit value: #cell value: nil value: 'c4' value: nil }.
  ranges := {
    PBKeyRange root: 'd' index: nil low: (PBKeys orderKey: 'a') high: (PBKeys orderKey: 'm')
      lowInclusive: true highInclusive: false.
    PBKeyRange root: 'd' index: 'r' low: (PBKeys orderKey: 1) high: nil lowInclusive: true highInclusive: false }.
  Smalltalk getenv: 'PBMARK_site-delta-plan'.
  1 to: 100 do: [:k | plan := PBDeltaPlan preconditions: log ranges: ranges].
  Smalltalk getenv: 'PBMARK_9end'.
  (plan preconditions == log and: [plan ranges == ranges]) ifFalse: [^ Error signal: 'delta-plan: unexpected plan'].
  ^ self.

"A commit with the commit trace off (T13): 100 transactions, each writing the root 'r' of a database of a new
 space, committed on the root they began on (the pre-pass, then the round's candidate path). The mark covers the
 commit only; the space's last version holds the last value."
Sites class >> traceOff
  | dir space db x |
  dir := (OSProcess run: 'mktemp' arguments: { '-d'. '../out/mutable_entries/trace-off.XXXXXX' }) output trimSeparators.
  space := PBObjectSpace storage: (PBFileStorage path: dir , '/space').
  [db := space newDatabase: 'db'.
   db newTransactionDo: [:t | t setRootObject: 'r' value: 0].
   space _commitTrace isNil ifFalse: [^ Error signal: 'trace-off: the trace is on'].
   1 to: 100 do: [:k |
     x := db newTransaction.
     x setRootObject: 'r' value: k.
     Smalltalk getenv: 'PBMARK_site-trace-off'.
     x commit.
     Smalltalk getenv: 'PBMARK_9end'].
   (db newTransactionDo: [:t | t getRootObject: 'r']) = 100 ifFalse: [^ Error signal: 'trace-off: the commits were lost'].
   space _commitTrace isNil ifFalse: [^ Error signal: 'trace-off: events were traced']]
    ensure: [space close].
  ^ self.

"The second session of a commit (M1, M2): PBConstraints checkCommit: makes a session over the transaction, reads its
 verified model and its entity reader's schema. 100 such sessions over one transaction of a database that installed
 acme_sales and holds one customer, after one warm-up session (the version's catalog verified, and, after Task 8,
 the schema of its key built)."
Sites class >> secondSession
  | dir space db tr session model schema |
  dir := (OSProcess run: 'mktemp' arguments: { '-d'. '../out/mutable_entries/second-session.XXXXXX' }) output trimSeparators.
  space := PBObjectSpace storage: (PBFileStorage path: dir , '/space').
  [db := space newDatabase: 'acme'.
   db run: [:t | t installModule: 'acme_sales'].
   db run: [:t | | company |
     company := (t semanticSession create: 'acme.core.Company' with: { 'name' -> 'ACME' }) entity.
     t semanticSession create: 'acme.sales.Customer' with: { 'name' -> 'Customer 1'.
       'credit_limit' -> (Decimal fromString: '1'). 'company' -> company }].
   tr := db newTransaction.
   [session := tr semanticSession.
    session _verified.
    (PBEntityReader on: session) schema.
    Smalltalk getenv: 'PBMARK_site-second-session'.
    1 to: 100 do: [:k |
      session := tr semanticSession.
      model := session _verified.
      schema := (PBEntityReader on: session) schema].
    Smalltalk getenv: 'PBMARK_9end'.
    ((schema has: 'acme.sales.Customer') and: [schema model == model])
      ifFalse: [^ Error signal: 'second-session: the schema does not describe the model']]
     ensure: [tr abort]]
    ensure: [space close].
  ^ self.

"The element questions of the schema (M5): PBSchema element:name: and currentName:name:, 50 each, on the schema of
 a database that installed acme_sales, after one warm-up of each (the type's element map built)."
Sites class >> elementLookup
  | dir space db tr schema element current |
  dir := (OSProcess run: 'mktemp' arguments: { '-d'. '../out/mutable_entries/element-lookup.XXXXXX' }) output trimSeparators.
  space := PBObjectSpace storage: (PBFileStorage path: dir , '/space').
  [db := space newDatabase: 'acme'.
   db run: [:t | t installModule: 'acme_sales'].
   tr := db newTransaction.
   [schema := (PBEntityReader on: tr semanticSession) schema.
    schema element: 'acme.sales.Customer' name: 'credit_limit'.
    schema currentName: 'acme.sales.Customer' name: 'credit_limit'.
    Smalltalk getenv: 'PBMARK_site-element-lookup'.
    1 to: 50 do: [:k |
      element := schema element: 'acme.sales.Customer' name: 'credit_limit'.
      current := schema currentName: 'acme.sales.Customer' name: 'credit_limit'].
    Smalltalk getenv: 'PBMARK_9end'.
    ((element at: 'name') = 'credit_limit' and: [current = 'credit_limit'])
      ifFalse: [^ Error signal: 'element-lookup: unexpected answers']]
     ensure: [tr abort]]
    ensure: [space close].
  ^ self.

"The end index of a many end (M3): PBEntityWriter _endIndex:end: of acme.sales.Order's lines, 100 calls, on the
 writer of a database that installed acme_sales, after one warm-up (the part built)."
Sites class >> endIndex
  | dir space db tr writer info |
  dir := (OSProcess run: 'mktemp' arguments: { '-d'. '../out/mutable_entries/end-index.XXXXXX' }) output trimSeparators.
  space := PBObjectSpace storage: (PBFileStorage path: dir , '/space').
  [db := space newDatabase: 'acme'.
   db run: [:t | t installModule: 'acme_sales'].
   tr := db newTransaction.
   [writer := PBEntityWriter on: tr semanticSession.
    writer _endIndex: 'acme.sales.Order' end: 'lines'.
    Smalltalk getenv: 'PBMARK_site-end-index'.
    1 to: 100 do: [:k | info := writer _endIndex: 'acme.sales.Order' end: 'lines'].
    Smalltalk getenv: 'PBMARK_9end'.
    (info memberType = 'acme.sales.OrderLine' and: [info ordered and: [info refusal isNil]])
      ifFalse: [^ Error signal: 'end-index: unexpected end index ' , info printString]]
     ensure: [tr abort]]
    ensure: [space close].
  ^ self.

"The maintained-key ends a write of an attribute re-keys (M4): PBEntityWriter _keyedEnds:attribute:role: for
 acme.sales.Order's date (acme.catalog.Product's order_lines, keyed by order.date), 100 calls, on the writer of a
 database that installed acme_sales, after one warm-up (the part built)."
Sites class >> keyedEnds
  | dir space db tr writer ends |
  dir := (OSProcess run: 'mktemp' arguments: { '-d'. '../out/mutable_entries/keyed-ends.XXXXXX' }) output trimSeparators.
  space := PBObjectSpace storage: (PBFileStorage path: dir , '/space').
  [db := space newDatabase: 'acme'.
   db run: [:t | t installModule: 'acme_sales'].
   tr := db newTransaction.
   [writer := PBEntityWriter on: tr semanticSession.
    writer _keyedEnds: 'acme.sales.Order' attribute: 'date' role: nil.
    Smalltalk getenv: 'PBMARK_site-keyed-ends'.
    1 to: 100 do: [:k | ends := writer _keyedEnds: 'acme.sales.Order' attribute: 'date' role: nil].
    Smalltalk getenv: 'PBMARK_9end'.
    (ends size = 1 and: [ends first owner = 'acme.catalog.Product' and: [ends first end = 'order_lines']])
      ifFalse: [^ Error signal: 'keyed-ends: unexpected ends ' , ends printString]]
     ensure: [tr abort]]
    ensure: [space close].
  ^ self.

"The subtypes and aggregates a write asks (M13): PBEntityWriter _aggregatesOf:over:, _hasAggregates:over: and
 _singleEnds:, and PBSchema is:a:, 100 calls of each, on the writer of a database that installed acme_sales, after one
 warm-up of each (the parts built)."
Sites class >> subtypesAggregates
  | dir space db tr writer schema pairs has ends is |
  dir := (OSProcess run: 'mktemp' arguments: { '-d'. '../out/mutable_entries/subtypes-aggregates.XXXXXX' }) output trimSeparators.
  space := PBObjectSpace storage: (PBFileStorage path: dir , '/space').
  [db := space newDatabase: 'acme'.
   db run: [:t | t installModule: 'acme_sales'].
   tr := db newTransaction.
   [writer := PBEntityWriter on: tr semanticSession.
    schema := writer schema.
    writer _aggregatesOf: 'acme.sales.Order' over: 'lines'.
    writer _hasAggregates: 'acme.sales.Order' over: 'lines'.
    writer _singleEnds: 'acme.sales.OrderLine'.
    schema is: 'acme.sales.Order' a: 'acme.sales.Order'.
    Smalltalk getenv: 'PBMARK_site-subtypes-aggregates'.
    1 to: 100 do: [:k |
      pairs := writer _aggregatesOf: 'acme.sales.Order' over: 'lines'.
      has := writer _hasAggregates: 'acme.sales.Order' over: 'lines'.
      ends := writer _singleEnds: 'acme.sales.OrderLine'.
      is := schema is: 'acme.sales.Order' a: 'acme.sales.Order'].
    Smalltalk getenv: 'PBMARK_9end'.
    ((has == (pairs size > 0)) and: [ends size > 0 and: [is]])
      ifFalse: [^ Error signal: 'subtypes-aggregates: unexpected answers ' , { pairs. has. ends. is } printString]]
     ensure: [tr abort]]
    ensure: [space close].
  ^ self.

"The invariants, operands and keyed ends a check reads (M21, M22): the schema of a concept reader (PBConstraints
 _schemaOf:model:type:), the enforced invariants of acme.sales.Customer, the operands of its first one and the keyed
 ends of acme.sales.Order (PBConstraints _keyedEnds:type:reader:), 100 calls of each, after one warm-up of each."
Sites class >> invariantsOperands
  | dir space db tr session reader schema model found rules names keyed |
  dir := (OSProcess run: 'mktemp' arguments: { '-d'. '../out/mutable_entries/invariants-operands.XXXXXX' }) output trimSeparators.
  space := PBObjectSpace storage: (PBFileStorage path: dir , '/space').
  [db := space newDatabase: 'acme'.
   db run: [:t | t installModule: 'acme_sales'].
   tr := db newTransaction.
   [session := tr semanticSession.
    reader := (PBEntityReader on: session) conceptReader: (PBEntityReader on: session) schema.
    model := session _verified.
    found := PBConstraints _schemaOf: reader model: model type: 'acme.sales.Customer'.
    found _invariantsOf: 'acme.sales.Customer'.
    found _operandsOf: 'acme.sales.Customer' at: 1.
    PBConstraints _keyedEnds: model type: 'acme.sales.Order' reader: reader.
    Smalltalk getenv: 'PBMARK_site-invariants-operands'.
    1 to: 100 do: [:k |
      schema := PBConstraints _schemaOf: reader model: model type: 'acme.sales.Customer'.
      rules := schema _invariantsOf: 'acme.sales.Customer'.
      names := schema _operandsOf: 'acme.sales.Customer' at: 1.
      keyed := PBConstraints _keyedEnds: model type: 'acme.sales.Order' reader: reader].
    Smalltalk getenv: 'PBMARK_9end'.
    (schema == found and: [rules size = 1 and: [names includes: 'credit_limit']])
      ifFalse: [^ Error signal: 'invariants-operands: unexpected answers ' , { rules size. names. keyed } printString]]
     ensure: [tr abort]]
    ensure: [space close].
  ^ self.

"The write gate (M15): PBSemanticWriteGate check: of a passing operation, 100 calls."
Sites class >> gate
  | last |
  PBSemanticWriteGate check: #create.
  Smalltalk getenv: 'PBMARK_site-gate'.
  1 to: 100 do: [:k | last := PBSemanticWriteGate check: #create].
  Smalltalk getenv: 'PBMARK_9end'.
  last == true ifFalse: [^ Error signal: 'gate: #create did not pass'].
  ^ self.

"The concept reader's cycle stack (M7): a reader of a session's schema (PBEntityReader conceptReader:) and one
 evaluation through it, concept:of:during: with a block made before the count, 100 times."
Sites class >> conceptReader
  | dir space db tr entities schema record body last |
  dir := (OSProcess run: 'mktemp' arguments: { '-d'. '../out/mutable_entries/concept-reader.XXXXXX' }) output trimSeparators.
  space := PBObjectSpace storage: (PBFileStorage path: dir , '/space').
  [db := space newDatabase: 'acme'.
   db run: [:t | t installModule: 'acme_sales'].
   tr := db newTransaction.
   [entities := PBEntityReader on: tr semanticSession.
    schema := entities schema.
    record := PBEntityRecord typeName: 'acme.sales.Order' state: (PBFrozenDict withAssociations: {}) parents: nil.
    body := [7].
    (entities conceptReader: schema) concept: 'big' of: record during: body.
    Smalltalk getenv: 'PBMARK_site-concept-reader'.
    1 to: 100 do: [:k | last := (entities conceptReader: schema) concept: 'big' of: record during: body].
    Smalltalk getenv: 'PBMARK_9end'.
    last = 7 ifFalse: [^ Error signal: 'concept-reader: unexpected answer ' , last printString]]
     ensure: [tr abort]]
    ensure: [space close].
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
                  ifFalse: [
                    name = 'delta-plan'
                      ifTrue: [Sites deltaPlan]
                      ifFalse: [
                        name = 'trace-off'
                          ifTrue: [Sites traceOff]
                          ifFalse: [
                            name = 'second-session'
                              ifTrue: [Sites secondSession]
                              ifFalse: [
                                name = 'element-lookup'
                                  ifTrue: [Sites elementLookup]
                                  ifFalse: [
                                    name = 'end-index'
                                      ifTrue: [Sites endIndex]
                                      ifFalse: [
                                        name = 'keyed-ends'
                                          ifTrue: [Sites keyedEnds]
                                      ifFalse: [
                                        name = 'subtypes-aggregates'
                                          ifTrue: [Sites subtypesAggregates]
                                          ifFalse: [
                                            name = 'invariants-operands'
                                              ifTrue: [Sites invariantsOperands]
                                              ifFalse: [
                                                name = 'gate'
                                                  ifTrue: [Sites gate]
                                                  ifFalse: [
                                                    name = 'concept-reader'
                                                      ifTrue: [Sites conceptReader]
                                                      ifFalse: [Error signal: 'sites.st: no section ' , name]]]]]]]]]]]]]]].
('sites ok ' , name) displayNl.
