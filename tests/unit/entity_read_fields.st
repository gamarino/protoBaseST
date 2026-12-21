"EXPECT: ok 18"
"Entity versions: fields, defaults, notes, UNKNOWN, D110 records and implicit parents (plan phase 3, Task 12a;
 decision P3-19). Two parts.

 In memory (rc6 test_semantic_classes.py, the rows of declarations_checklist.tsv routed to Task 12a). A record of a
 type with no class in this image is a PBEntityRecord; under a registry it is read with its type name as its
 implicit parent (rc6 resolution.py _parents_of), as rc6 reads an instance of a semantic class under using(registry):
 PBEntityReader read:of:registry: and PBResolution resolve:in:registry:implicit:. The fixture modules are rc6's
 tests/unit/semantic_modules, ported in _acmefixtures.st; the expected values are the rc6 tests' own assertions.

 Over spaces rc6 built (the rows of semantic_checklist.tsv, statements_checklist.tsv and migrations_checklist.tsv
 routed to Task 12a). ../interop/_rc6_entity_reads.sh records, with the rc6 venv, every entity read rc6's own test
 functions make (py_rc6_entity_reads.py: their MemoryStorage made a FileStorage in a mktemp -d directory this test
 removes; the recording pinned by count and SHA-256): Operations.attribute, SemanticSession.notes and notes_usage,
 each with the database, the version's ref, and the cell and name or the type. Each is read here at its own ref,
 through the entity reader of that version's semantic session (PBEntityReader versionAt:, attribute:of:, notes:,
 notesUsage:), and compare_semantic.py --strict compares every outcome with rc6's (a refusal text compared whole,
 through rc6_refusal_texts.tsv). A read through a transaction that holds writes of its own is counted by the
 recorder and left out (pending); a read whose answer has no JSON form (a version a role reaches, a bound intent:
 Tasks 12b and 19) is counted as unrecorded. Both counts are pinned below.

 SKIP of the second part only without the rc6 interop venv (checked before the temporary directory is made)."

Import from: 'protobase'.
Import from: '_check'.
Import from: '_acmefixtures'.
Import from: 'protobase/modules/acme_delivery'.

| c json t tree made registry read hit thing empty order line rush express plain d lin label linNames errorOf
  requests actual spaces compared lines |
c := Check new.
json := (Import from: 'json') JSON.
t := [:items | PBTuple withAll: items].
errorOf := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
read := [:aName :aRecord | PBEntityReader read: aName of: aRecord registry: registry].
lin := [:aRecord | ((PBResolution linearize: aRecord registry: registry implicit: PBEntityReader codeImplicitBlock)
  allButFirst collect: [:node | node]) asArray].
"The label of the first definition of aName past aRecord's own attributes (rc6's next(resolution.definitions(...)),
 which walks the definitions of the linearization): resolved on a record of the same type and parents holding none."
label := [:aRecord :aName | ((PBResolution resolve: aName
  in: (PBEntityRecord typeName: aRecord typeName state: (PBFrozenDict withAssociations: #()) parents: aRecord _persistedParents)
  registry: registry implicit: PBEntityReader codeImplicitBlock) descriptor element at: 'label') associations asArray].
thing := [:pairs | PBEntityRecord typeName: 'acme.reads.Thing' state: (PBFrozenDict withAssociations: pairs) parents: nil].

"--- the generic record class ---------------------------------------------------------------------------------"

c that: 'a PBEntityRecord holds its type name, state and parents, and converts to one of the same type and parents'
  is: ([| r m |
      r := PBEntityRecord typeName: 'acme.reads.Thing' state: (PBFrozenDict withAssociations: { 'a' -> 1 })
        parents: (t value: #('x.P')).
      m := r _pbMigratedWithState: (PBFrozenDict withAssociations: { 'b' -> 2 }).
      { r typeName. r _pbRecordTypeName. r at: 'a'. r at: 'zz'. r attributeNames. r _persistedParents asArray.
        m class name. m typeName. m state associations asArray. m _persistedParents asArray. m = r }]
    on: PBDBError do: [:e | e messageText])
  equals: { 'acme.reads.Thing'. 'acme.reads.Thing'. 1. nil. #('a'). #('x.P').
    #PBEntityRecord. 'acme.reads.Thing'. { 'b' -> 2 }. #('x.P'). false }.
c that: 'a PBEntityRecord type name is checked as an opaque atom''s'
  is: (errorOf value: [PBEntityRecord typeName: 'proto_db.semantic.Thing' state: (PBFrozenDict withAssociations: #()) parents: nil])
  equals: 'PBCorruptionError: PBTypeRegistry: unknown atom type ''proto_db.semantic.Thing'''.

"--- test_a_computed_reads_an_rc4_data_default and test_a_computed_reading_another_computed_sees_missing ---------"

registry := PBRegistry build: #('base' 'acme_reads') from: (PBModuleDirectory modules: { PBBaseModule. AcmeReadsFixture }).
c that: 'rc6 test_a_computed_reads_an_rc4_data_default'
  is: { read value: 'rate' value: (thing value: { 'a' -> 1 }).
    read value: 'plus_rate' value: (thing value: { 'a' -> 1 }).
    read value: 'plus_b' value: (thing value: { 'a' -> 1 }).
    read value: 'plus_rate' value: (thing value: { 'a' -> 1. 'rate' -> 5 }) }
  equals: #(3 4 11 6).
empty := thing value: #().
c that: 'rc6 test_a_computed_reading_another_computed_sees_missing: the reader''s default is MISSING, never nil'
  is: ((#('twice' 'a' 'b' 'rate') collect: [:name |
      PBResolution expressionValueOf: name in: empty registry: registry implicit: PBEntityReader codeImplicitBlock
        running: #()]) collect: [:v | v == PBMissing default ifTrue: [#missing] ifFalse: [v]])
  equals: #(#missing #missing 10 3).
c that: 'rc6 test_a_computed_reading_another_computed_sees_missing: nil only at the read'
  is: { read value: 'chained' value: empty. read value: 'direct' value: empty. read value: 'twice' value: empty.
    read value: 'chained' value: (thing value: { 'a' -> 2 }) }
  equals: #(nil nil nil 5).
c that: 'with no implicit parent a record of a classless type defines only its own fields'
  is: { (PBResolution resolve: 'rate' in: empty registry: registry) isMiss.
    (PBResolution linearize: empty registry: registry) size }
  equals: #(true 1).

"--- test_absent_field_resolves_to_its_default_or_none (acme_delivery; total is Task 12b's) ----------------------"

registry := PBRegistry build: #('base' 'acme_sales' 'acme_delivery')
  from: (PBModuleDirectory modules: { PBBaseModule. AcmeSalesModule. AcmeDeliveryModule }).
order := PBEntityRecord typeName: 'acme.sales.Order' state: (PBFrozenDict withAssociations: { 'number' -> 1 }) parents: nil.
c that: 'rc6 test_absent_field_resolves_to_its_default_or_none: defaults, nil, membership'
  is: { read value: 'state' value: order. read value: 'date' value: order. read value: 'delivery_date' value: order.
    #('delivery_date' 'state' 'nothing') collect: [:name |
      (PBResolution resolve: name in: order registry: registry implicit: PBEntityReader codeImplicitBlock) isMiss not].
    read value: 'nothing' value: order }
  equals: { 'open'. nil. nil. { true. true. false }. nil }.
line := PBEntityRecord typeName: 'acme.sales.OrderLine'
  state: (PBFrozenDict withAssociations: { 'quantity' -> (Decimal fromString: '2'). 'price' -> (Decimal fromString: '1.25') })
  parents: nil.
c that: 'rc6 test_absent_field_resolves_to_its_default_or_none: line.amount'
  is: (read value: 'amount' value: line) equals: (Decimal fromString: '2.50').
c that: 'rc6 test_absent_field_resolves_to_its_default_or_none: order.total, an aggregate, waits for Task 12b'
  is: ((errorOf value: [read value: 'total' value: order]) beginsWith: 'PBNotSupportedError') equals: true.

"--- test_supertype_extension_reaches_the_subtype --------------------------------------------------------------"

registry := PBRegistry build: #('base' 'acme_sales' 'acme_delivery' 'acme_rush')
  from: (PBModuleDirectory modules: { PBBaseModule. AcmeSalesModule. AcmeDeliveryModule. AcmeRushFixture }).
rush := PBEntityRecord typeName: 'acme.sales.RushOrder'
  state: (PBFrozenDict withAssociations: { 'number' -> 9. 'priority' -> 2 }) parents: nil.
c that: 'rc6 test_supertype_extension_reaches_the_subtype'
  is: { lin value: rush.
    (PBResolution resolve: 'delivery_date' in: rush registry: registry implicit: PBEntityReader codeImplicitBlock) isMiss.
    read value: 'delivery_date' value: rush. read value: 'state' value: rush.
    (PBResolution resolve: 'number' in: (PBEntityRecord typeName: 'acme.sales.RushOrder' state: (PBFrozenDict withAssociations: #())
      parents: nil) registry: registry implicit: PBEntityReader codeImplicitBlock) kind.
    label value: rush value: 'number'.
    read value: 'priority' value: rush.
    (registry parentsOf: 'acme.sales.RushOrder') includes: 'acme.sales.Order' }
  equals: { #('acme.sales.RushOrder' 'acme.sales.Order' 'base'). false. nil. 'open'. #descriptor. { 'und' -> 'Order no.' }.
    2. true }.

"--- test_subclass_presentation_wins_over_supertype_extensions_in_resolution -------------------------------------"

registry := PBRegistry build: #('base' 'acme_sales' 'acme_express' 'acme_zlate')
  from: (PBModuleDirectory modules: { PBBaseModule. AcmeSalesModule. AcmeExpressFixture. AcmeZlateFixture }).
express := PBEntityRecord typeName: 'acme.sales.ExpressOrder' state: (PBFrozenDict withAssociations: { 'number' -> 1 }) parents: nil.
plain := PBEntityRecord typeName: 'acme.sales.Order' state: (PBFrozenDict withAssociations: { 'number' -> 1 }) parents: nil.
c that: 'rc6 test_subclass_presentation_wins_over_supertype_extensions_in_resolution'
  is: { label value: express value: 'number'. label value: plain value: 'number' }
  equals: { { 'und' -> 'Express no.' }. { 'und' -> 'Late no.' } }.

"--- test_multiple_semantic_bases_follow_c3_in_resolution -------------------------------------------------------"

registry := PBRegistry build: #('base' 'acme_diamond') from: (PBModuleDirectory modules: { PBBaseModule. AcmeDiamondFixture }).
d := PBEntityRecord typeName: 'acme.diamond.D' state: (PBFrozenDict withAssociations: { 'z' -> true }) parents: nil.
c that: 'rc6 test_multiple_semantic_bases_follow_c3_in_resolution'
  is: { lin value: d. read value: 'z' value: d. label value: d value: 'x' }
  equals: { #('acme.diamond.D' 'acme.diamond.B' 'acme.diamond.C' 'acme.diamond.A' 'base'). true. { 'und' -> 'x of B' } }.
c that: 'own: persisted parents come first, and an implicit parent they list is not repeated (resolution.py _parents_of)'
  is: { lin value: (PBEntityRecord typeName: 'acme.diamond.D' state: (PBFrozenDict withAssociations: #()) parents: (t value: #('x.Unrelated'))).
    lin value: (PBEntityRecord typeName: 'acme.diamond.D' state: (PBFrozenDict withAssociations: #()) parents: (t value: #('acme.diamond.D'))) }
  equals: { #('x.Unrelated' 'acme.diamond.D' 'acme.diamond.B' 'acme.diamond.C' 'acme.diamond.A' 'base').
    #('acme.diamond.D' 'acme.diamond.B' 'acme.diamond.C' 'acme.diamond.A' 'base') }.

"--- test_semantic_relationship_rules.py::test_a_field_named_stored_reads_on_an_atom_version ----------------------"
c that: 'rc6 test_a_field_named_stored_reads_on_an_atom_version: a version adds no public message stored'
  is: (PBEntityVersion canUnderstand: #stored) equals: false.

"--- over the spaces rc6's tests built ---------------------------------------------------------------------------"

(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].
tree := (OSProcess command: 'mktemp -d') trimSeparators.
spaces := Dictionary new.
[made := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'record'. tree }.
made output displayNl.
made exitCode = 0 ifFalse: [made errorOutput displayNl].
c that: 'rc6 recorded the entity reads of its tests, as pinned' is: made exitCode equals: 0.
c that: 'the recording: reads, tests, pending, unrecorded'
  is: (made output lines detect: [:l | l beginsWith: 'recorded'] ifNone: [''])
  equals: 'recorded 34 reads of 24 tests (1 pending, 2 unrecorded)'.
lines := [:aName | ((FileReference path: tree , '/' , aName) contents lines reject: [:l | l isEmpty])
  collect: [:l | json parse: l]].
requests := lines value: 'requests.jsonl'.
actual := WriteStream on: String new.
requests do: [:request |
  | form |
  form := [| space snapshot reader |
      space := spaces at: (request at: 'space')
        ifAbsent: [spaces at: (request at: 'space') put: (PBObjectSpace storage: (PBFileStorage path: (request at: 'space')))].
      snapshot := (space openDatabase: (request at: 'database')) snapshotAt: (request at: 'ref').
      reader := PBEntityReader on: snapshot semanticSession.
      Dictionary new at: 'answer' put: (PBSemanticJson toJson: (
        (request at: 'fn') = 'attribute'
          ifTrue: [reader attribute: (request at: 'name') of: (reader versionAt: (request at: 'cell'))]
          ifFalse: [(request at: 'fn') = 'notes'
            ifTrue: [reader notes: (PBMutableObject name: (request at: 'cell'))]
            ifFalse: [reader notesUsage: (request at: 'type_name')]])); yourself]
    on: Error do: [:e |
      e return: (Dictionary new
        at: 'refusal' put: (Dictionary new
          at: 'class' put: ((e isKindOf: PBDBError) ifTrue: [e class name asString] ifFalse: ['HARNESS: ' , e class name asString]);
          at: 'text' put: e messageText;
          yourself);
        yourself)].
  PBSemanticJson writeJson: form on: actual.
  actual nextPutAll: (String with: Character lf)].
(FileReference path: tree , '/actual.jsonl') contents: actual contents.
c that: 'every recorded read is answered here' is: actual contents lines size equals: requests size.
compared := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'compare'. tree }.
compared output displayNl.
compared exitCode = 0 ifFalse: [compared errorOutput displayNl].
c that: 'every entity read answers as rc6''s (compare_semantic.py --strict)' is: compared exitCode equals: 0.
c report displayNl]
  ensure: [
    spaces do: [:each | each close].
    (FileReference path: tree) deleteAll].
