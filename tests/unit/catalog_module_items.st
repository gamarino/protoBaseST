"EXPECT: ok 82"
"The stored Module items of a semantic catalog, read as proto_db reads them (plan phase 2, Task 9c; decision
 P2-16; proto_db v2.0.0rc6 catalog/model.py from_atoms's _read_dictionary, _read and _read_value, :615-684,
 the defaults of :151-170, and catalog/atoms.py semantic_catalog_value, :755-768; semantic/store.py:569-570 for
 the install markers).

 A hand-built space (_spaces.st, SpaceBuilder; the payloads of aliases 24 to 33 and 39 written raw, as no
 protoBaseST writer encodes them) holds three databases: 'db' with a catalog whose records carry fields at
 their defaults, nested records, @tup fields and maps; 'none' without __semanticCatalog; 'bad' whose
 __semanticCatalog is a str. PBCatalogItems moduleItemsIn: reads them through a snapshot and a transaction.
 Each malformed kind is then read from a catalog built in memory, its PBCorruptionError compared whole, first
 in a Module record, then in each other part of the catalog that from_atoms reads (module_set, entities,
 code_entities, the enumerations, ext), in its order. The texts and the default items are rc6's: the interop
 test tests/interop/rc6_catalog_items.sh builds the same catalogs in rc6 (py_rc6_catalog_items.py), compares
 its answers with PBCatalogItems's, and checks that each of its refusal texts appears in this file. Last, the
 field-kind tables of PBCatalogItems name exactly the fields of catalog.st's fieldOrder, for every class."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_spaces'.

| c t l fd bytes b counter parts partsText next rec dict expr tree catalogRef dbRef noneRef badRef root tmp space db snap tr
  items m ext attr computed role constraint intent dictOf textOf memCatalog memModule memExt memAttr expected
  marked plain |
c := Check new.
t := [:items | PBTuple withAll: items].
l := [:items | PBFrozenList withAll: items].
fd := [:assocs | PBFrozenDict withAssociations: assocs].
bytes := [:n | ByteArray withAll: ((1 to: 16) asArray collect: [:i | n])].
dictOf := [:assocs | | d | d := Dictionary new. assocs do: [:each | d at: each key put: each value]. d].
"'<error class>: <text>' of what aBlock signals, or 'no error'."
textOf := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].

"--- a stored catalog ---"
b := SpaceBuilder segment: (bytes value: 90).
counter := 0.
next := [counter := counter + 1. counter].
"A catalog record: format 6, which no protoBaseST writer encodes, so its payload is written raw."
rec := [:tag :assocs | b addPayload: (b payloadOf: tag oidBytes: (bytes value: next value) state: assocs parents: #()) tag: tag].
dict := [:assocs | b _dictionary: assocs indexes: (b add: 3 oid: next value state: { 'root' -> nil }) oids: next].
tree := l value: { '*'. l value: { 'attr'. 'size' }. l value: { 'const'. 2 } }.
expr := [:aTree | rec value: 33 value: { 'ast' -> aTree. 'ext' -> (fd value: #()) }].
catalogRef := rec value: 24 value: {
  'modules' -> (dict value: {
    'base' -> (rec value: 25 value: { 'name' -> 'base'. 'version' -> '1' }).
    'm' -> (rec value: 25 value: {
      'name' -> 'm'. 'version' -> '2'. 'depends' -> (t value: #('base')).
      'extensions' -> (t value: { rec value: 26 value: {
        'module' -> 'm'. 'extends' -> 'm.Thing'.
        'entity' -> (fd value: { 'kind' -> 'entity'. 'meaning' -> 'A thing'. 'synonyms' -> (t value: #()).
          'abstract' -> false. 'label' -> (fd value: #()) }).
        'elements' -> (t value: {
          rec value: 29 value: { 'name' -> 'size'. 'kind' -> 'field'. 'value_type' -> 'int'. 'required' -> false.
            'sensitivity' -> 'internal'. 'label' -> (fd value: { 'und' -> 'Size' }). 'synonyms' -> (t value: #()).
            'default' -> 0. 'examples' -> (t value: #(1 2)). 'unknown_allowed' -> false.
            'transitions' -> (fd value: #()). 'zz_later' -> 'a later revision''s field' }.
          rec value: 29 value: { 'name' -> 'state'. 'kind' -> 'field'. 'values' -> (t value: #('draft' 'sent')).
            'transitions' -> (fd value: { 'draft' -> (t value: #('sent')). 'sent' -> (t value: #()) }) }.
          rec value: 29 value: { 'name' -> 'double'. 'kind' -> 'computed'. 'expression' -> (expr value: tree) }.
          rec value: 30 value: { 'name' -> 'owner'. 'target' -> 'm.Person'. 'cardinality' -> 'one'.
            'participant' -> false. 'ordered' -> false. 'binding' -> 'identity'. 'on_delete' -> 'restrict'.
            'sensitivity' -> 'personal' }.
          rec value: 32 value: { 'name' -> 'positive'. 'scope' -> 'attribute'.
            'expression' -> (expr value: (l value: { '>'. l value: { 'attr'. 'size' }. l value: { 'const'. 0 } })).
            'enforced' -> true. 'examples_conforming' -> (t value: { fd value: { 'size' -> 1 } }).
            'examples_violating' -> (t value: #()). 'atoms_enforced' -> false }.
          rec value: 31 value: { 'name' -> 'grow'. 'parameters' -> (t value: { t value: #('by' 'int') }).
            'requires' -> (expr value: (l value: { 'attr'. 'size' })). 'effects' -> (t value: #()) } }).
        'value_types_enforced' -> false } }).
      'enumerations' -> (t value: {
        rec value: 39 value: { 'name' -> 'Colour'. 'values' -> (t value: #('red' 'green')). 'enforced' -> false }.
        rec value: 39 value: { 'name' -> 'Size'. 'values' -> (t value: #('s')). 'enforced' -> true } }).
      'keys_enforced' -> true. 'invariants_enforced' -> false. 'ext' -> (fd value: { 'ui.order' -> 3 }) }) }).
  'module_set' -> (t value: #('base' 'm')).
  'entities' -> (dict value: #()) }.
dbRef := b databaseRoot: { '__semanticCatalog' -> catalogRef } mutables: #() version: 0 previous: nil oids: next.
noneRef := b databaseRoot: { 'x' -> 1 } mutables: #() version: 0 previous: nil oids: next.
badRef := b databaseRoot: { '__semanticCatalog' -> 'not a catalog' } mutables: #() version: 0 previous: nil oids: next.
root := b spaceRoot: { 'db' -> dbRef. 'none' -> noneRef. 'bad' -> badRef } oids: next.
tmp := FileSystem temp / ('pbst-catalog-module-items-' , Smalltalk pid printString).
tmp deleteAll.
b writeTo: tmp root: root.
space := PBObjectSpace storage: (PBFileStorage path: tmp pathString).

db := space openDatabase: 'db'.
snap := db snapshotAt: db history first.
items := PBCatalogItems moduleItemsIn: snap.
c that: 'the module names' is: (_PBNames sorted: items keys) equals: #('base' 'm').
c that: 'base: name and version' is: (items at: 'base') equals: (dictOf value: { 'name' -> 'base'. 'version' -> '1' }).
m := items at: 'm'.
c that: 'm: its fields, without those at their default (invariants_enforced false)'
  is: (_PBNames sorted: m keys) equals: #('depends' 'enumerations' 'ext' 'extensions' 'keys_enforced' 'name' 'version').
c that: 'a @tup of names is an Array' is: (m at: 'depends') equals: #('base').
c that: 'keys_enforced true is kept' is: (m at: 'keys_enforced') equals: true.
c that: 'ext is a Dictionary' is: (m at: 'ext') equals: (dictOf value: { 'ui.order' -> 3 }).
c that: 'enforced false omitted from an Enumeration (its default), enforced true kept'
  is: (m at: 'enumerations') equals: {
    dictOf value: { 'name' -> 'Colour'. 'values' -> #('red' 'green') }.
    dictOf value: { 'name' -> 'Size'. 'values' -> #('s'). 'enforced' -> true } }.
c that: 'one extension' is: (m at: 'extensions') size equals: 1.
ext := (m at: 'extensions') first.
c that: 'the extension: entity keeps only meaning (kind entity, empty synonyms and label, abstract false omitted)'
  is: ext equals: (dictOf value: { 'module' -> 'm'. 'extends' -> 'm.Thing'.
    'entity' -> (dictOf value: { 'meaning' -> 'A thing' }). 'elements' -> (ext at: 'elements') }).
c that: 'six elements, in order' is: ((ext at: 'elements') collect: [:each | each at: 'name'])
  equals: #('size' 'state' 'double' 'owner' 'positive' 'grow').
attr := (ext at: 'elements') at: 1.
c that: 'an Attribute: sensitivity internal, required false, empty synonyms and transitions omitted; a later field ignored'
  is: attr equals: (dictOf value: { 'name' -> 'size'. 'kind' -> 'field'. 'value_type' -> 'int'.
    'label' -> (dictOf value: { 'und' -> 'Size' }). 'default' -> 0. 'examples' -> #(1 2) }).
c that: 'transitions: a Dictionary from a state to an Array of states'
  is: (((ext at: 'elements') at: 2) at: 'transitions')
  equals: (dictOf value: { 'draft' -> #('sent'). 'sent' -> #() }).
computed := (ext at: 'elements') at: 3.
c that: 'an Expression record read as {ast -> tree}, its empty ext omitted'
  is: (computed at: 'expression') equals: (dictOf value: { 'ast' -> tree }).
c that: 'the tree is the stored value' is: (((computed at: 'expression') at: 'ast') isKindOf: PBFrozenList) equals: true.
role := (ext at: 'elements') at: 4.
c that: 'a Role: on_delete restrict, binding identity, participant and ordered false omitted'
  is: role equals: (dictOf value: { 'name' -> 'owner'. 'target' -> 'm.Person'. 'cardinality' -> 'one'.
    'sensitivity' -> 'personal' }).
constraint := (ext at: 'elements') at: 5.
c that: 'a Constraint: enforced true omitted (its default), examples_conforming an Array of Dictionaries'
  is: (_PBNames sorted: constraint keys) equals: #('examples_conforming' 'expression' 'name' 'scope').
c that: 'examples_conforming' is: (constraint at: 'examples_conforming') equals: { dictOf value: { 'size' -> 1 } }.
intent := (ext at: 'elements') at: 6.
c that: 'an Intent: parameters an Array of Arrays, requires an item, empty effects omitted'
  is: intent equals: (dictOf value: { 'name' -> 'grow'. 'parameters' -> #(#('by' 'int')).
    'requires' -> (dictOf value: { 'ast' -> (l value: { 'attr'. 'size' }) }) }).
tr := db newTransaction.
c that: 'a transaction reads the same items' is: (PBCatalogItems moduleItemsIn: tr) equals: items.
tr abort.
c that: 'no __semanticCatalog: nil'
  is: (PBCatalogItems moduleItemsIn: ((space openDatabase: 'none') snapshotAt: (space openDatabase: 'none') history first))
  equals: nil.
c that: 'a __semanticCatalog of another type (atoms.py:755-768)'
  is: (textOf value: [PBCatalogItems moduleItemsIn: ((space openDatabase: 'bad') snapshotAt: (space openDatabase: 'bad') history first)])
  equals: 'PBCorruptionError: Semantic root ''__semanticCatalog'': its value is a str, not a proto_db.catalog.SemanticCatalog'.
c that: 'catalogValue: of a str'
  is: (textOf value: [PBCatalogItems catalogValue: 'x'])
  equals: 'PBCorruptionError: Semantic root ''__semanticCatalog'': its value is a str, not a proto_db.catalog.SemanticCatalog'.
c that: 'moduleItemsOf: refuses what is not a catalog (from_atoms, model.py:542-544)'
  is: (textOf value: [PBCatalogItems moduleItemsOf: 'x'])
  equals: 'PBCorruptionError: A semantic catalog is a proto_db.catalog.SemanticCatalog, not a str'.
space close.
tmp deleteAll.

"--- the install markers (store.py:569-570) ---"
marked := dictOf value: { 'name' -> 'm'. 'version' -> '1'. 'keys_enforced' -> true. 'invariants_enforced' -> true.
  'value_types_enforced' -> true. 'depends' -> #('base') }.
plain := PBCatalogItems withoutInstallMarkers: marked.
c that: 'withoutInstallMarkers: removes the three markers'
  is: plain equals: (dictOf value: { 'name' -> 'm'. 'version' -> '1'. 'depends' -> #('base') }).
c that: 'withoutInstallMarkers: leaves its argument as it was' is: marked size equals: 6.

"--- malformed records, read from catalogs built in memory ---"
memModule := [:assocs | PBCatalogModule _unsavedWithState: (fd value: { 'name' -> 'm'. 'version' -> '1' } , assocs)].
memExt := [:assocs | PBCatalogExtension _unsavedWithState: (fd value: { 'module' -> 'm'. 'extends' -> 'm.Thing' } , assocs)].
memAttr := [:assocs | PBCatalogAttribute _unsavedWithState: (fd value: { 'name' -> 'size'. 'kind' -> 'field' } , assocs)].
memCatalog := [:modules | PBSemanticCatalog _unsavedWithState: (fd value: {
  'modules' -> modules. 'module_set' -> (t value: #('m')). 'entities' -> PBDictionary new })].
"The text of reading a catalog whose module 'm' is aRecord."
expected := [:aRecord | textOf value: [PBCatalogItems moduleItemsOf: (memCatalog value: (PBDictionary new setAt: 'm' value: aRecord))]].
{ 'modules a str' -> [textOf value: [PBCatalogItems moduleItemsOf: (memCatalog value: 'x')]]
    -> 'at modules: a Dictionary, not a str'.
  'an entry that is not a Module' -> [expected value: (memExt value: #())]
    -> 'at modules[''m'']: a proto_db.catalog.Module, not a Extension'.
  'depends a list' -> [expected value: (memModule value: { 'depends' -> (l value: #('base')) })]
    -> 'at modules[''m''].depends: a tuple, not a FrozenList'.
  'depends held as None' -> [expected value: (memModule value: { 'depends' -> nil })]
    -> 'at modules[''m''].depends: a tuple, not a NoneType'.
  'an extension that is a str' -> [expected value: (memModule value: { 'extensions' -> (t value: #('x')) })]
    -> 'at modules[''m''].extensions[0]: a proto_db.catalog.Extension, not a str'.
  'an enumeration that is an Extension' -> [expected value: (memModule value: { 'enumerations' -> (t value: { memExt value: #() }) })]
    -> 'at modules[''m''].enumerations[0]: a proto_db.catalog.Enumeration, not a Extension'.
  'an element that is a Module' -> [expected value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'elements' -> (t value: { memModule value: #() }) } }) })]
    -> 'at modules[''m''].extensions[0].elements[0]: a proto_db.catalog.Attribute or proto_db.catalog.Role or proto_db.catalog.Constraint or proto_db.catalog.Intent, not a Module'.
  'an entity that is a tuple' -> [expected value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'entity' -> (t value: #('a')) } }) })]
    -> 'at modules[''m''].extensions[0].entity: a map, not a tuple'.
  'an entity field that is unknown' -> [expected value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'entity' -> (fd value: { 'colour' -> 'red' }) } }) })]
    -> 'at modules[''m''].extensions[0].entity: ''colour'' is not an entity-level field'.
  'entity synonyms a str' -> [expected value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'entity' -> (fd value: { 'synonyms' -> 'x' }) } }) })]
    -> 'at modules[''m''].extensions[0].entity[''synonyms'']: a tuple, not a str'.
  'a label that is a tuple' -> [expected value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'elements' -> (t value: { memAttr value: { 'label' -> (t value: #('x')) } }) } }) })]
    -> 'at modules[''m''].extensions[0].elements[0].label: a map, not a tuple'.
  'transitions to a list' -> [expected value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'elements' -> (t value: { memAttr value: { 'transitions' -> (fd value: { 'a' -> (l value: #('b')) }) } }) } }) })]
    -> 'at modules[''m''].extensions[0].elements[0].transitions: a map from a state to a tuple of states'.
  'an expression that is a str' -> [expected value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'elements' -> (t value: { memAttr value: { 'expression' -> 'x' } }) } }) })]
    -> 'at modules[''m''].extensions[0].elements[0].expression: a proto_db.catalog.Expression, not a str'.
  'examples that are not maps' -> [expected value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'elements' -> (t value: {
      PBCatalogConstraint _unsavedWithState: (fd value: { 'name' -> 'c'. 'scope' -> 'attribute'.
        'expression' -> (PBCatalogExpression _unsavedWithState: (fd value: { 'ast' -> (l value: #('attr' 'x')) })).
        'examples_conforming' -> (t value: #(1)) }) }) } }) })]
    -> 'at modules[''m''].extensions[0].elements[0].examples_conforming: a tuple of maps'.
  'parameters that are lists' -> [expected value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'elements' -> (t value: {
      PBCatalogIntent _unsavedWithState: (fd value: { 'name' -> 'i'. 'parameters' -> (t value: { l value: #('a' 'int') }) }) }) } }) })]
    -> 'at modules[''m''].extensions[0].elements[0].parameters: a tuple of (name, value_type) tuples'.
  'requires a str' -> [expected value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'elements' -> (t value: {
      PBCatalogIntent _unsavedWithState: (fd value: { 'name' -> 'i'. 'requires' -> 'x' }) }) } }) })]
    -> 'at modules[''m''].extensions[0].elements[0].requires: a proto_db.catalog.Expression, not a str'.
  'ext a str' -> [expected value: (memModule value: { 'ext' -> 'x' })]
    -> 'at modules[''m''].ext: a map, not a str' } do: [:each |
  c that: each key key is: each key value value
    equals: 'PBCorruptionError: Malformed semantic catalog record ' , each value].

"--- the other parts of the catalog, read in from_atoms's order (model.py:545-560) ---"
"A catalog whose module 'm' is well formed, with the parts of anArray (Associations) replacing or adding to
 module_set, modules and entities; the text of reading its module items."
parts := [:anArray |
  | d |
  d := Dictionary new.
  d at: 'modules' put: (PBDictionary new setAt: 'm' value: (memModule value: #()));
    at: 'module_set' put: (t value: #('m')); at: 'entities' put: PBDictionary new.
  anArray do: [:each | d at: each key put: each value].
  PBSemanticCatalog _unsavedWithState: (fd value: (d associations asArray))].
partsText := [:anArray | textOf value: [PBCatalogItems moduleItemsOf: (parts value: anArray)]].
"A required part absent from an in-memory catalog reads as one holding nil, where rc6's from_atoms raises
 KeyError (state['module_set']); a stored catalog cannot lack one (deviations.md, the stored catalog)."
c that: 'an in-memory catalog without module_set or modules reads them as nil'
  is: { textOf value: [PBCatalogItems moduleItemsOf: (PBSemanticCatalog _unsavedWithState: (fd value: {
        'modules' -> (PBDictionary new setAt: 'm' value: (memModule value: #())). 'entities' -> PBDictionary new }))].
    textOf value: [PBCatalogItems moduleItemsOf: (PBSemanticCatalog _unsavedWithState: (fd value: {
        'module_set' -> (t value: #('m')). 'entities' -> PBDictionary new }))] }
  equals: { 'PBCorruptionError: Malformed semantic catalog record at module_set: a tuple, not a NoneType'.
    'PBCorruptionError: Malformed semantic catalog record at modules: a Dictionary, not a NoneType' }.
{ 'module_set a list' -> { 'module_set' -> (l value: #('m')) }
    -> 'at module_set: a tuple, not a FrozenList'.
  'module_set read before modules' -> { 'module_set' -> nil. 'modules' -> (PBDictionary new setAt: 'm' value: (memExt value: #())) }
    -> 'at module_set: a tuple, not a NoneType'.
  'entities a str' -> { 'entities' -> 'x' }
    -> 'at entities: a Dictionary, not a str'.
  'an entity that is a Module' -> { 'entities' -> (PBDictionary new setAt: 't' value: (memModule value: #())) }
    -> 'at entities[''t'']: a proto_db.catalog.Entity or proto_db.catalog.Relationship, not a Module'.
  'an entity attribute that is an Intent' -> { 'entities' -> (PBDictionary new setAt: 't' value: (PBCatalogEntity
      _unsavedWithState: (fd value: { 'type_name' -> 't'. 'attributes' -> (t value: { PBCatalogIntent _unsavedWithState: (fd value: { 'name' -> 'i' }) }) }))) }
    -> 'at entities[''t''].attributes[0]: a proto_db.catalog.Attribute or proto_db.catalog.Role, not a Intent'.
  'a relationship role that is an Attribute' -> { 'entities' -> (PBDictionary new setAt: 't' value: (PBCatalogRelationship
      _unsavedWithState: (fd value: { 'type_name' -> 't'. 'roles' -> (t value: { memAttr value: #() }) }))) }
    -> 'at entities[''t''].roles[0]: a proto_db.catalog.Role, not a Attribute'.
  'entities read after modules' -> { 'modules' -> (PBDictionary new setAt: 'm' value: (memExt value: #())). 'entities' -> 'x' }
    -> 'at modules[''m'']: a proto_db.catalog.Module, not a Extension'.
  'code_entities a str' -> { 'code_entities' -> 'x' }
    -> 'at code_entities: a Dictionary, not a str'.
  'code_entities validity a tuple' -> { 'code_entities' -> (PBDictionary new setAt: 't' value: (PBCatalogEntity
      _unsavedWithState: (fd value: { 'type_name' -> 't'. 'validity' -> (t value: #('a')) }))) }
    -> 'at code_entities[''t''].validity: a map, not a tuple'.
  'enumerations a str' -> { 'enumerations' -> 'x' }
    -> 'at enumerations: a Dictionary, not a str'.
  'an enumeration of the catalog that is a Module' -> { 'enumerations' -> (PBDictionary new setAt: 'E' value: (memModule value: #())) }
    -> 'at enumerations[''E'']: a proto_db.catalog.Enumeration, not a Module'.
  'code_enumerations a str' -> { 'code_enumerations' -> 'x' }
    -> 'at code_enumerations: a Dictionary, not a str'.
  'ext of the catalog a str' -> { 'ext' -> 'x' }
    -> 'at ext: a map, not a str'.
  'ext read last' -> { 'ext' -> 'x'. 'code_entities' -> 'y' }
    -> 'at code_entities: a Dictionary, not a str' } do: [:each |
  c that: each key key is: (partsText value: each key value)
    equals: 'PBCorruptionError: Malformed semantic catalog record ' , each value].
c that: 'every other part well formed: the modules are answered'
  is: ((PBCatalogItems moduleItemsOf: (parts value: {
      'entities' -> ((PBDictionary new setAt: 't' value: (PBCatalogEntity _unsavedWithState: (fd value: {
          'type_name' -> 't'. 'attributes' -> (t value: { memAttr value: #() }). 'validity' -> (fd value: { 'start' -> 'a' }) })))
        setAt: 'r' value: (PBCatalogRelationship _unsavedWithState: (fd value: { 'type_name' -> 'r'.
          'roles' -> (t value: { PBCatalogRole _unsavedWithState: (fd value: { 'name' -> 'x'. 'target' -> 't'. 'cardinality' -> 'one' }) }) }))).
      'code_entities' -> PBDictionary new.
      'enumerations' -> (PBDictionary new setAt: 'E' value: (PBEnumeration _unsavedWithState: (fd value: { 'name' -> 'E'. 'values' -> (t value: #('a')) }))).
      'code_enumerations' -> PBDictionary new. 'ext' -> (fd value: { 'k' -> 1 }) })) at: 'm')
  equals: (dictOf value: { 'name' -> 'm'. 'version' -> '1' }).

"--- the field kinds follow catalog.st's field order (no second list of names to drift) ---"
{ PBCatalogModule. PBCatalogExtension. PBEnumeration. PBCatalogAttribute. PBCatalogRole. PBCatalogIntent.
  PBCatalogConstraint. PBCatalogExpression. PBCatalogEntity. PBCatalogRelationship } do: [:cls |
  | kinds names |
  kinds := PBCatalogItems fieldKindsOf: cls.
  names := (1 to: kinds size by: 2) asArray collect: [:i | kinds at: i].
  c that: cls name , ': fieldKindsOf: names fieldOrder, in order' is: names equals: cls fieldOrder.
  c that: cls name , ': its kind table names no other field'
    is: (_PBNames sorted: (PBCatalogItems _kindTableOf: cls) keys) equals: (_PBNames sorted: cls fieldOrder)].

"--- defaults, as rc6 answers them on the same records ---"
items := [:aRecord | (PBCatalogItems moduleItemsOf: (memCatalog value: (PBDictionary new setAt: 'm' value: aRecord))) at: 'm'].
c that: 'required 0 is not the default false (types are compared), sensitivity internal and indexed false are'
  is: (items value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'elements' -> (t value: {
    memAttr value: { 'required' -> 0. 'sensitivity' -> 'internal'. 'indexed' -> false } }) } }) }))
  equals: (dictOf value: { 'name' -> 'm'. 'version' -> '1'. 'extensions' -> { dictOf value: { 'module' -> 'm'.
    'extends' -> 'm.Thing'. 'elements' -> { dictOf value: { 'name' -> 'size'. 'kind' -> 'field'. 'required' -> 0 } } } } }).
c that: 'an entity map at its defaults is omitted'
  is: (items value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'entity' -> (fd value: {
    'kind' -> 'entity'. 'abstract' -> false. 'synonyms' -> (t value: #()) }) } }) }))
  equals: (dictOf value: { 'name' -> 'm'. 'version' -> '1'. 'extensions' -> { dictOf value: { 'module' -> 'm'. 'extends' -> 'm.Thing' } } }).
c that: 'an entity map stating kind relationship keeps it'
  is: ((((items value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'entity' -> (fd value: {
    'kind' -> 'relationship' }) } }) })) at: 'extensions') first) at: 'entity')
  equals: (dictOf value: { 'kind' -> 'relationship' }).
m := items value: (memModule value: { 'extensions' -> (t value: { memExt value: { 'elements' -> (t value: {
  PBCatalogConstraint _unsavedWithState: (fd value: { 'name' -> 'c'. 'scope' -> 'attribute'. 'enforced' -> false.
    'expression' -> (PBCatalogExpression _unsavedWithState: (fd value: { 'ast' -> (l value: #('attr' 'x')) })) }) }) } }) }).
c that: 'a Constraint enforced false is kept'
  is: (((m at: 'extensions') first at: 'elements') first at: 'enforced')
  equals: false.
c report displayNl.
