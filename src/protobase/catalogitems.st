"-- catalogitems.st: PBCatalogItems, the stored Module items of a semantic catalog, read as proto_db reads them --

Phase 2 of the rc6 parity programme, Task 9c (decisions P2-9, P2-16). proto_db v2.0.0rc6 reads a stored catalog
into its neutral model with catalog/model.py from_atoms: every record becomes an item, a dict of its fields by
catalog name, through _read_dictionary, _read and _read_value (model.py:615-684). This class reads the modules
of that model, the Module items, with the same checks and the same omissions:

  PBCatalogItems moduleItemsIn: aSnapshotOrTransaction
      nil when the version holds no __semanticCatalog; a value of another type is PBCorruptionError
      'Semantic root ''__semanticCatalog'': its value is a <type>, not a proto_db.catalog.SemanticCatalog'
      (catalog/atoms.py:755-768); otherwise a Dictionary from module name to its item
  PBCatalogItems moduleItemsOf: aSemanticCatalog
      the same for a PBSemanticCatalog, every part of it read (from_atoms, model.py:542-560: anything but a
      PBSemanticCatalog is PBCorruptionError 'A semantic catalog is a proto_db.catalog.SemanticCatalog, not a
      <type>')
  PBCatalogItems catalogValue: aValue
      aValue when it is nil or a PBSemanticCatalog, else the refusal of moduleItemsIn:
  PBCatalogItems withoutInstallMarkers: anItem
      a copy of a Module item without keys_enforced, invariants_enforced and value_types_enforced, the markers
      an install writes (semantic/store.py:569-570)
  PBCatalogItems describe: anItemOrValue
      the PBNotation description of an item or of one of its values (a Dictionary is a map, its keys sorted
      when they are all Strings, an Array a list), as proto_db.tools.notation.describe describes a model item

An item is a Dictionary of the fields the record holds, in the record type's field list (_fields; a field of a
later revision, which the type does not list, is skipped). A field that is not required is omitted at its
default (_is_default, model.py:151-170): an empty collection (names, elements, maps, ext, ...), the value
FIELD_DEFAULTS gives it (false for the flags, 'internal' for sensitivity, 'identity' for binding, 'restrict' for
on_delete, true for a Constraint's enforced, false for an Enumeration's), compared by type and value (a
required of 0 is not false), and an Extension's entity map whose every field is at its default. A field of
kind elements holds the items of its records (an Array), an expression the item of its Expression record
({'ast' -> tree}), a @tup of names, values or parameters an Array (a parameter an Array of its two Strings),
a map (label, help, ext, entity, transitions, each map of examples_*) a Dictionary; every other value (text,
bool, int, a canonical value, a tree) is the stored value as it is. A malformed record is PBCorruptionError
'Malformed semantic catalog record at <path>: <detail>' (model.py:615-616) with proto_db's details and paths
(modules['erp_model'].extensions[0].elements[2].expression).

moduleItemsOf: reads every part from_atoms reads, in its order and with the same checks (module_set, modules,
entities, code_entities, the enumerations, ext; model.py:545-560), so a malformed part is refused with
proto_db's text, and answers the modules. What it does not do (P2-16): from_atoms then runs check_model on the
whole model (:561-564, ProtoCorruptionError 'The stored semantic catalog is malformed: ...'); that check and the
loading rule are phase 3, whose session trusts a catalog."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/codec'.
Import from: 'protobase/catalog'.
Import from: 'protobase/collections'.
Import from: 'protobase/notation'.

Object subclass: #PBCatalogItems.

PBCatalogItems class >> catalogRoot
  ^ '__semanticCatalog'.

"The fields an install writes on a Module record (store.py:569-570)."
PBCatalogItems class >> installMarkers
  ^ #('keys_enforced' 'invariants_enforced' 'value_types_enforced').

"=== reading ==================================================================="

PBCatalogItems class >> moduleItemsIn: aSnapshotOrTransaction
  | catalog |
  catalog := self catalogValue: (aSnapshotOrTransaction getRootObject: self catalogRoot).
  catalog isNil ifTrue: [^ nil].
  ^ self moduleItemsOf: catalog.

PBCatalogItems class >> catalogValue: aValue
  (aValue isNil or: [self _is: aValue kindOf: PBSemanticCatalog]) ifTrue: [^ aValue].
  ^ PBCorruptionError signal: 'Semantic root ' , (PBCodec _pyRepr: self catalogRoot) , ': its value is a '
    , (PBRegistryRoots _pyTypeName: aValue) , ', not a ' , PBSemanticCatalog typeName.

PBCatalogItems class >> moduleItemsOf: aCatalog
  (self _is: aCatalog kindOf: PBSemanticCatalog) ifFalse: [
    ^ PBCorruptionError signal: 'A semantic catalog is a ' , PBSemanticCatalog typeName , ', not a '
      , (PBRegistryRoots _pyTypeName: aCatalog)].
  ^ (self _readParts: aCatalog) at: 'modules'.

"The parts of aCatalog from_atoms reads, in its order (model.py:545-560), with _read's checks: module_set,
 modules, entities, then code_entities, enumerations, code_enumerations and ext when the record holds them; a
 Dictionary from part name to what was read (the empty enumerations and ext dropped, as from_atoms drops them).
 check_model, which from_atoms runs next (:561-564), is phase 3 (P2-16)."
PBCatalogItems class >> _readParts: aCatalog
  | entityTypes model |
  entityTypes := { PBCatalogEntity. PBCatalogRelationship }.
  model := Dictionary new.
  model at: 'module_set' put: (self _readValue: (aCatalog at: 'module_set') class: PBSemanticCatalog
    name: 'module_set' kind: 'names' path: 'module_set').
  model at: 'modules' put: (self _readDictionary: (aCatalog at: 'modules') types: { PBCatalogModule } path: 'modules').
  model at: 'entities' put: (self _readDictionary: (aCatalog at: 'entities') types: entityTypes path: 'entities').
  (aCatalog hasField: 'code_entities') ifTrue: [
    model at: 'code_entities'
      put: (self _readDictionary: (aCatalog at: 'code_entities') types: entityTypes path: 'code_entities')].
  #('enumerations' 'code_enumerations') do: [:top |
    (aCatalog hasField: top) ifTrue: [
      | enumerations |
      enumerations := self _readDictionary: (aCatalog at: top) types: { PBEnumeration } path: top.
      enumerations isEmpty ifFalse: [model at: top put: enumerations]]].
  (aCatalog hasField: 'ext') ifTrue: [
    | ext |
    ext := self _readValue: (aCatalog at: 'ext') class: PBSemanticCatalog name: 'ext' kind: 'ext' path: 'ext'.
    ext isEmpty ifFalse: [model at: 'ext' put: ext]].
  ^ model.

PBCatalogItems class >> withoutInstallMarkers: anItem
  | out |
  out := Dictionary new.
  anItem keysAndValuesDo: [:name :value |
    (self installMarkers includes: name) ifFalse: [out at: name put: value]].
  ^ out.

"=== describing ================================================================"

PBCatalogItems class >> describe: aValue
  ^ PBNotation describe: (self _canonical: aValue).

"aValue with its Dictionaries as PBFrozenDicts (the keys sorted when they are all Strings) and its Arrays as
 PBFrozenLists, at any depth of items; the values inside are canonical already."
PBCatalogItems class >> _canonical: aValue
  aValue isClassObject ifTrue: [^ aValue].
  (aValue isKindOf: Dictionary) ifTrue: [
    | keys |
    keys := aValue keys asArray.
    (keys allSatisfy: [:k | k isString and: [k isSymbol not]]) ifTrue: [keys := _PBNames sorted: keys].
    ^ PBFrozenDict withAssociations: (keys collect: [:k | k -> (self _canonical: (aValue at: k))])].
  (aValue isKindOf: Array) ifTrue: [^ PBFrozenList withAll: (aValue collect: [:each | self _canonical: each])].
  ^ aValue.

"=== the field kinds (catalog/atoms.py) ========================================="

"The value kinds of the fields of aClass, in its field order: name, kind, name, kind, ... The names and their
 order are aClass fieldOrder (catalog.st, atoms.py _fields), the kinds _kindTableOf:'s (atoms.py:145-190); a
 field without a kind, or a class without a table, is PBValidationError. Only the record types the model of a
 catalog reaches have one: Module, Extension, Enumeration, Attribute, Role, Constraint, Intent, Expression,
 Entity and Relationship."
PBCatalogItems class >> fieldKindsOf: aClass
  | table out |
  table := self _kindTableOf: aClass.
  table isNil ifTrue: [^ PBValidationError signal: 'PBCatalogItems: no field kinds for ' , aClass printString].
  out := OrderedCollection new.
  aClass fieldOrder do: [:name |
    out add: name; add: (table at: name ifAbsent: [
      ^ PBValidationError signal: 'PBCatalogItems: no kind for the field ' , name , ' of ' , aClass typeName])].
  ^ out asArray.

"A Dictionary from field name to value kind of aClass, or nil for a class without a table. The order of the
 pairs below is not used (fieldKindsOf: takes catalog.st's fieldOrder); catalog_module_items.st checks that
 each table names exactly the fields of its class's fieldOrder."
PBCatalogItems class >> _kindTableOf: aClass
  | flat out |
  flat := self _kindPairsOf: aClass.
  flat isNil ifTrue: [^ nil].
  out := Dictionary new.
  1 to: flat size by: 2 do: [:i | out at: (flat at: i) put: (flat at: i + 1)].
  ^ out.

PBCatalogItems class >> _kindPairsOf: aClass
  aClass == PBCatalogModule ifTrue: [^ #('name' 'text' 'version' 'text' 'depends' 'names' 'extensions' 'elements'
    'enumerations' 'elements' 'keys_enforced' 'bool' 'invariants_enforced' 'bool' 'value_types_enforced' 'bool'
    'ext' 'ext')].
  aClass == PBCatalogExtension ifTrue: [^ #('module' 'text' 'extends' 'text' 'entity' 'entity_map'
    'elements' 'elements' 'value_types_enforced' 'bool' 'ext' 'ext')].
  aClass == PBEnumeration ifTrue: [^ #('name' 'text' 'values' 'names' 'enforced' 'bool' 'meaning' 'text'
    'provenance' 'names' 'ext' 'ext')].
  aClass == PBCatalogAttribute ifTrue: [^ #('name' 'text' 'inherited_from' 'text' 'kind' 'text'
    'value_type' 'text' 'values' 'names' 'enumeration' 'text' 'transitions' 'transitions' 'required' 'bool'
    'default' 'value' 'unit' 'text' 'indexed' 'bool' 'unknown_allowed' 'bool' 'expression' 'expression'
    'languages' 'names' 'meaning' 'text' 'label' 'language_map' 'help' 'language_map' 'group' 'text'
    'order' 'int' 'synonyms' 'names' 'examples' 'values' 'caveats' 'text' 'sensitivity' 'text'
    'certification' 'text' 'deprecated' 'bool' 'provenance' 'names' 'aliases' 'names' 'retired' 'bool'
    'storage' 'text' 'value_type_enforced' 'bool' 'ext' 'ext')].
  aClass == PBCatalogRole ifTrue: [^ #('name' 'text' 'inherited_from' 'text' 'target' 'text' 'inverse' 'text'
    'cardinality' 'text' 'inverse_cardinality' 'text' 'participant' 'bool' 'ordered' 'bool' 'index_by' 'names'
    'binding' 'text' 'on_delete' 'text' 'required' 'bool' 'indexed' 'bool' 'languages' 'names' 'meaning' 'text'
    'label' 'language_map' 'help' 'language_map' 'group' 'text' 'order' 'int' 'synonyms' 'names'
    'examples' 'values' 'caveats' 'text' 'sensitivity' 'text' 'certification' 'text' 'deprecated' 'bool'
    'provenance' 'names' 'aliases' 'names' 'retired' 'bool' 'storage' 'text' 'ext' 'ext')].
  aClass == PBCatalogIntent ifTrue: [^ #('name' 'text' 'inherited_from' 'text' 'meaning' 'text'
    'parameters' 'parameters' 'requires' 'expression' 'commutes_with' 'names' 'effects' 'names'
    'languages' 'names' 'provenance' 'names' 'ext' 'ext')].
  aClass == PBCatalogConstraint ifTrue: [^ #('name' 'text' 'inherited_from' 'text' 'scope' 'text'
    'expression' 'expression' 'enforced' 'bool' 'level' 'text' 'meaning' 'text' 'message' 'text'
    'examples_conforming' 'maps' 'examples_violating' 'maps' 'atoms_enforced' 'bool' 'provenance' 'names'
    'ext' 'ext')].
  aClass == PBCatalogExpression ifTrue: [^ #('ast' 'ast' 'ext' 'ext')].
  aClass == PBCatalogEntity ifTrue: [^ #('type_name' 'text' 'supertypes' 'names' 'meaning' 'text'
    'label' 'language_map' 'help' 'language_map' 'synonyms' 'names' 'key' 'names' 'attributes' 'elements'
    'intents' 'elements' 'constraints' 'elements' 'certification' 'text' 'provenance' 'names' 'retired' 'bool'
    'abstract' 'bool' 'disjoint_with' 'names' 'complete' 'bool' 'key_enforced' 'bool' 'validity' 'map'
    'ext' 'ext')].
  aClass == PBCatalogRelationship ifTrue: [^ #('type_name' 'text' 'supertypes' 'names' 'meaning' 'text'
    'label' 'language_map' 'help' 'language_map' 'synonyms' 'names' 'key' 'names' 'attributes' 'elements'
    'roles' 'elements' 'intents' 'elements' 'constraints' 'elements' 'certification' 'text'
    'provenance' 'names' 'retired' 'bool' 'abstract' 'bool' 'disjoint_with' 'names' 'complete' 'bool'
    'key_enforced' 'bool' 'identified' 'bool' 'validity' 'map' 'ext' 'ext')].
  ^ nil.

"The fields an Extension's entity map may state, with their kinds (model.py _ENTITY_MAP_FIELDS: kind, then
 the Entity fields, identified as a Relationship's, validity)."
PBCatalogItems class >> entityMapKinds
  ^ #('kind' 'text' 'meaning' 'text' 'label' 'language_map' 'help' 'language_map' 'synonyms' 'names'
      'key' 'names' 'supertypes' 'names' 'certification' 'text' 'abstract' 'bool' 'disjoint_with' 'names'
      'complete' 'bool' 'identified' 'bool' 'validity' 'map').

"The kinds whose empty value is the default (atoms.py COLLECTION_KINDS)."
PBCatalogItems class >> collectionKinds
  ^ #('names' 'elements' 'language_map' 'values' 'parameters' 'entity_map' 'ext' 'map' 'maps' 'transitions').

"The fields that have a default other than absent or empty (atoms.py FIELD_DEFAULTS), name, default, ..."
PBCatalogItems class >> fieldDefaults
  ^ { 'required'. false. 'indexed'. false. 'unknown_allowed'. false. 'ordered'. false. 'deprecated'. false.
      'enforced'. true. 'retired'. false. 'abstract'. false. 'complete'. false. 'key_enforced'. false.
      'keys_enforced'. false. 'atoms_enforced'. false. 'invariants_enforced'. false.
      'value_type_enforced'. false. 'value_types_enforced'. false. 'participant'. false. 'identified'. false.
      'sensitivity'. 'internal'. 'binding'. 'identity'. 'on_delete'. 'restrict' }.

"{ the default } of the field aName of aClass (atoms.py field_default, with _TYPE_DEFAULTS: an Enumeration's
 enforced is false), or nil when it has none."
PBCatalogItems class >> _defaultOf: aName class: aClass
  | defaults |
  (aClass == PBEnumeration and: [aName = 'enforced']) ifTrue: [^ { false }].
  defaults := self fieldDefaults.
  1 to: defaults size by: 2 do: [:i | (defaults at: i) = aName ifTrue: [^ { defaults at: i + 1 }]].
  ^ nil.

"The kind of aName in the flat name, kind Array aKinds, or nil."
PBCatalogItems class >> _kindOf: aName in: aKinds
  1 to: aKinds size by: 2 do: [:i | (aKinds at: i) = aName ifTrue: [^ aKinds at: i + 1]].
  ^ nil.

"The record types an element of the field aName of aClass may be (model.py _element_types, :99-107)."
PBCatalogItems class >> _elementTypesOf: aClass name: aName
  aClass == PBCatalogModule ifTrue: [
    ^ aName = 'enumerations' ifTrue: [{ PBEnumeration }] ifFalse: [{ PBCatalogExtension }]].
  aClass == PBCatalogExtension ifTrue: [
    ^ { PBCatalogAttribute. PBCatalogRole. PBCatalogConstraint. PBCatalogIntent }].
  aName = 'attributes' ifTrue: [^ { PBCatalogAttribute. PBCatalogRole }].
  aName = 'intents' ifTrue: [^ { PBCatalogIntent }].
  aName = 'constraints' ifTrue: [^ { PBCatalogConstraint }].
  ^ { PBCatalogRole }.

"=== _read_dictionary, _read, _read_value (model.py:619-684) ===================="

PBCatalogItems class >> _readDictionary: aValue types: aClassArray path: aPath
  | out |
  (self _is: aValue kindOf: PBDictionary) ifFalse: [
    ^ self _malformed: aPath detail: 'a Dictionary, not a ' , (PBRegistryRoots _pyTypeName: aValue)].
  out := Dictionary new.
  aValue items do: [:assoc |
    out at: assoc key
      put: (self _read: assoc value types: aClassArray path: aPath , '[' , (PBCodec _pyRepr: assoc key) , ']')].
  ^ out.

"The item of aRecord, whose class must be one of aClassArray (exactly: type(record) in types)."
PBCatalogItems class >> _read: aRecord types: aClassArray path: aPath
  | cls kinds out |
  cls := aRecord isClassObject ifTrue: [nil] ifFalse: [aRecord class].
  (aClassArray anySatisfy: [:each | each == cls]) ifFalse: [
    ^ self _malformed: aPath detail: 'a ' , (self _typeNames: aClassArray) , ', not a '
      , (PBRegistryRoots _pyTypeName: aRecord)].
  kinds := self fieldKindsOf: cls.
  out := Dictionary new.
  1 to: kinds size by: 2 do: [:i |
    | name kind |
    name := kinds at: i.
    kind := kinds at: i + 1.
    (aRecord hasField: name) ifTrue: [
      | value |
      value := self _readValue: (aRecord at: name) class: cls name: name kind: kind path: aPath , '.' , name.
      ((cls requiredFields includes: name) not and: [self _isDefault: value name: name kind: kind class: cls])
        ifFalse: [out at: name put: value]]].
  ^ out.

PBCatalogItems class >> _readValue: aValue class: aClass name: aName kind: aKind path: aPath
  (#('names' 'values' 'elements' 'parameters' 'maps') includes: aKind) ifTrue: [
    | items |
    (self _is: aValue kindOf: PBTuple) ifFalse: [
      ^ self _malformed: aPath detail: 'a tuple, not a ' , (PBRegistryRoots _pyTypeName: aValue)].
    items := aValue asArray.
    aKind = 'maps' ifTrue: [
      (items anySatisfy: [:one | (self _is: one kindOf: PBFrozenDict) not]) ifTrue: [
        ^ self _malformed: aPath detail: 'a tuple of maps'].
      ^ items collect: [:one | self _dictionaryOf: one]].
    aKind = 'elements' ifTrue: [
      | allowed |
      allowed := self _elementTypesOf: aClass name: aName.
      ^ (1 to: items size) asArray collect: [:i |
        self _read: (items at: i) types: allowed path: aPath , '[' , (i - 1) printString , ']']].
    aKind = 'parameters' ifTrue: [
      (items anySatisfy: [:pair | (self _is: pair kindOf: PBTuple) not]) ifTrue: [
        ^ self _malformed: aPath detail: 'a tuple of (name, value_type) tuples'].
      ^ items collect: [:pair | pair asArray]].
    ^ items].
  (#('language_map' 'ext' 'map' 'entity_map') includes: aKind) ifTrue: [
    (self _is: aValue kindOf: PBFrozenDict) ifFalse: [
      ^ self _malformed: aPath detail: 'a map, not a ' , (PBRegistryRoots _pyTypeName: aValue)].
    aKind = 'entity_map' ifTrue: [^ self _readEntityMap: aValue path: aPath].
    ^ self _dictionaryOf: aValue].
  aKind = 'transitions' ifTrue: [
    | out |
    ((self _is: aValue kindOf: PBFrozenDict)
        and: [aValue associations allSatisfy: [:assoc | self _is: assoc value kindOf: PBTuple]]) ifFalse: [
      ^ self _malformed: aPath detail: 'a map from a state to a tuple of states'].
    out := Dictionary new.
    aValue keysAndValuesDo: [:state :successors | out at: state put: successors asArray].
    ^ out].
  aKind = 'expression' ifTrue: [^ self _read: aValue types: { PBCatalogExpression } path: aPath].
  "text, bool, int, value, ast: as stored (checked by check_model, phase 3)."
  ^ aValue.

"An Extension's entity map: each field read with the kind of the Entity field, kept when it is not at its
 default (model.py:663-672)."
PBCatalogItems class >> _readEntityMap: aFrozenDict path: aPath
  | out |
  out := Dictionary new.
  aFrozenDict keysAndValuesDo: [:key :value |
    | kind read |
    kind := (key isString and: [key isSymbol not]) ifTrue: [self _kindOf: key in: self entityMapKinds] ifFalse: [nil].
    kind isNil ifTrue: [
      ^ self _malformed: aPath detail: (PBCodec _pyRepr: key) , ' is not an entity-level field'].
    read := self _readValue: value class: PBCatalogEntity name: key kind: kind
      path: aPath , '[' , (PBCodec _pyRepr: key) , ']'.
    (self _isEntityMapDefault: read key: key) ifFalse: [out at: key put: read]].
  ^ out.

"=== defaults (model.py:151-170) ================================================"

PBCatalogItems class >> _isDefault: aValue name: aName kind: aKind class: aClass
  | default |
  aKind = 'entity_map' ifTrue: [
    ^ aValue associations allSatisfy: [:assoc | self _isEntityMapDefault: assoc value key: assoc key]].
  (self collectionKinds includes: aKind) ifTrue: [^ aValue isEmpty].
  default := self _defaultOf: aName class: aClass.
  default isNil ifTrue: [^ false].
  ^ self _is: aValue sameAs: default first.

PBCatalogItems class >> _isEntityMapDefault: aValue key: aKey
  aKey = 'kind' ifTrue: [^ aValue isString and: [aValue isSymbol not and: [aValue = 'entity']]].
  ^ self _isDefault: aValue name: aKey kind: (self _kindOf: aKey in: self entityMapKinds) class: PBCatalogEntity.

"Python's type(value) is type(default) and value == default, for a default that is a bool or a str."
PBCatalogItems class >> _is: aValue sameAs: aDefault
  (aDefault == true or: [aDefault == false]) ifTrue: [^ aValue == aDefault].
  ^ (aValue isString and: [aValue isSymbol not]) and: [aValue = aDefault].

"=== helpers ===================================================================="

PBCatalogItems class >> _is: aValue kindOf: aClass
  ^ aValue isClassObject not and: [aValue isKindOf: aClass].

"A Dictionary of the pairs of aFrozenDict (Python's dict(value))."
PBCatalogItems class >> _dictionaryOf: aFrozenDict
  | out |
  out := Dictionary new.
  aFrozenDict keysAndValuesDo: [:k :v | out at: k put: v].
  ^ out.

"'proto_db.catalog.Attribute or proto_db.catalog.Role or ...' (model.py:631)."
PBCatalogItems class >> _typeNames: aClassArray
  | out |
  out := WriteStream on: String new.
  aClassArray doWithIndex: [:each :i |
    i > 1 ifTrue: [out nextPutAll: ' or '].
    out nextPutAll: each typeName].
  ^ out contents.

PBCatalogItems class >> _malformed: aPath detail: aDetail
  ^ PBCorruptionError signal: 'Malformed semantic catalog record at ' , aPath , ': ' , aDetail.
