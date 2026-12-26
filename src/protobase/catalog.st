"-- catalog.st: the read-only records of the registry and the semantic catalog (aliases 22 to 39) --

The built-in types proto_db 2.0.0rc6 adds after the 22 of format 4 (proto_db/core/atom.py:261-302,
proto_db/storage/format.py:97-113, proto_db/catalog/atoms.py, proto_db/registry.py), read here and
never written (phase 1 of the rc6 parity programme; writing them is phase 5):

  22 PBModuleList          proto_db.registry.ModuleList            modules     (feature registry, format 5)
  23 PBRegistryCatalog     proto_db.registry.Catalog               entries     (feature registry, format 5)
  24 PBSemanticCatalog     proto_db.catalog.SemanticCatalog        (feature catalog, format 6)
  25 PBCatalogModule, 26 PBCatalogExtension, 27 PBCatalogEntity, 28 PBCatalogRelationship,
  29 PBCatalogAttribute, 30 PBCatalogRole, 31 PBCatalogIntent, 32 PBCatalogConstraint,
  33 PBCatalogExpression, 34 PBIntentRecord
  35 PBAttribution, 36 PBStatement, 37 PBValidationReport, 38 PBMigration, 39 PBEnumeration
                                                                   (feature semantic_evolution, format 8)

The 16 catalog types share PBCatalogRecord: the record is its state as it was written, read through
at: aName (the stored value, or nil), hasField:, fieldNames (sorted) and state. A class answers
fieldOrder (the order proto_db's _fields lists, which is the order it writes them) and requiredFields
(its _required_fields: a stored record without one is PBCorruptionError when it is loaded, as
Atom._load does; building one checks them too in proto_db, which this phase cannot do). The values
of the fields are not checked beyond that: a reader that interprets a catalog is the semantic layer
of a later phase. The one exception is PBAttribution >> asDictionary, which checks as proto_db's
Attribution.as_dict does.

None of these can be built or saved: new and with:value: are PBNotSupportedError, and a record of one
of the types does not encode (PBAtomEnvelope >> encode), so a format-4 space never holds one.

The registry roots are read as registry state (rc6 parity phase 2, Task 6; registry.py:1034-1138):
PBModuleList >> entries and names, PBRegistryCatalog >> at: and names check what they answer, and
PBRegistryRoots reads __currentModules and __catalog from a version's roots, each refusal
PBCorruptionError with proto_db's text. PBSnapshot >> registryFrom: (space.st) builds on them."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/format'.

"=== the refusal =============================================================="

Object subclass: #_PBReadOnlyType.

"The text of the refusal to build or to write a record of the type aTypeName."
_PBReadOnlyType class >> refusalFor: aTypeName
  ^ PBNotSupportedError signal: aTypeName , ' is read only in protoBaseST 0.6.0; writing it waits for phase 5'
    , ' of the rc6 parity programme'.

"=== the registry's records (format 5) ========================================="

PBAtom subclass: #PBModuleList.

PBModuleList class >> typeName
  ^ 'proto_db.registry.ModuleList'.

PBModuleList class >> requiredFields
  ^ #('modules').

PBModuleList class >> new
  ^ _PBReadOnlyType refusalFor: self typeName.

PBModuleList >> with: aName value: aValue
  ^ _PBReadOnlyType refusalFor: self class typeName.

"The stored tuple of (name, depends) pairs, in installation order, as it was written (not checked:
 entries checks it)."
PBModuleList >> modules
  ^ self _stateAt: 'modules'.

"The (name, depends) pairs, in installation order, checked (ModuleList.entries, registry.py:1049-1065):
 an Array of name -> depends Associations, depends an Array. A stored value that is not a tuple of pairs
 of a non-empty String and a tuple of non-empty Strings, or a name listed twice, is PBCorruptionError
 with proto_db's text."
PBModuleList >> entries
  | modules out seen |
  modules := self modules.
  (modules isClassObject not and: [modules isKindOf: PBTuple]) ifFalse: [
    ^ PBRegistryRoots _corrupt: PBRegistryRoots modulesRoot
      detail: 'modules is a ' , (PBRegistryRoots _pyTypeName: modules) , ', not a tuple'].
  out := OrderedCollection new.
  seen := Set new.
  modules asArray do: [:entry |
    (self _isPair: entry) ifFalse: [
      ^ PBRegistryRoots _corrupt: PBRegistryRoots modulesRoot
        detail: (PBCodec _pyRepr: entry) , ' is not a (module name, dependencies) pair'].
    (seen includes: (entry at: 1)) ifTrue: [
      ^ PBRegistryRoots _corrupt: PBRegistryRoots modulesRoot
        detail: 'module ' , (PBCodec _pyRepr: (entry at: 1)) , ' is listed twice'].
    seen add: (entry at: 1).
    out addLast: (entry at: 1) -> (entry at: 2) asArray].
  ^ out asArray.

"The installed module names, in installation order, base first (ModuleList.names, registry.py:1067-1081):
 a list that does not start with base (another writer's) is read as if base preceded it (R235): base is
 moved first when it is listed later, and added when it is absent; an empty list stays empty."
PBModuleList >> names
  | names |
  names := self entries collect: [:each | each key].
  (names isEmpty or: [names first = PBRegistryRoots baseModule]) ifTrue: [^ names].
  ^ { PBRegistryRoots baseModule } , (names reject: [:each | each = PBRegistryRoots baseModule]).

"Whether anEntry is a pair of a non-empty String and a tuple of non-empty Strings (Python's tuple of
 a str and a tuple of str)."
PBModuleList >> _isPair: anEntry
  | depends |
  (anEntry isClassObject not and: [anEntry isKindOf: PBTuple]) ifFalse: [^ false].
  anEntry size = 2 ifFalse: [^ false].
  (PBRegistryRoots _isName: (anEntry at: 1)) ifFalse: [^ false].
  depends := anEntry at: 2.
  (depends isClassObject not and: [depends isKindOf: PBTuple]) ifFalse: [^ false].
  ^ (depends asArray anySatisfy: [:each | (PBRegistryRoots _isName: each) not]) not.

PBAtom subclass: #PBRegistryCatalog.

PBRegistryCatalog class >> typeName
  ^ 'proto_db.registry.Catalog'.

PBRegistryCatalog class >> requiredFields
  ^ #('entries').

PBRegistryCatalog class >> new
  ^ _PBReadOnlyType refusalFor: self typeName.

PBRegistryCatalog >> with: aName value: aValue
  ^ _PBReadOnlyType refusalFor: self class typeName.

"The stored Dictionary from registry name to catalog object, as it was written (not checked: at: and
 names check it)."
PBRegistryCatalog >> entries
  ^ self _stateAt: 'entries'.

"The catalog object of the registry name aName, or nil (Catalog.get, registry.py:1104-1115). An entry
 that is not a plain PBObject (exactly that class: proto_db's DBObject, no subclass) with aName among its
 persisted parents is PBCorruptionError with proto_db's text."
PBRegistryCatalog >> at: aName
  | found parents |
  found := self _entries getAt: aName.
  found isNil ifTrue: [^ nil].
  parents := (found isClassObject not and: [found class == PBObject])
    ifTrue: [found _persistedParents]
    ifFalse: [nil].
  (parents notNil and: [parents asArray anySatisfy: [:each |
      (each isString and: [each isSymbol not]) and: [each = aName]]]) ifFalse: [
    ^ PBRegistryRoots _corrupt: PBRegistryRoots catalogRoot
      detail: 'the entry of ' , (PBCodec _pyRepr: aName) , ' is not a DBObject with that registry name among its parents'].
  ^ found.

"The registry names that have a catalog object, in key order (Catalog.names, registry.py:1117-1119)."
PBRegistryCatalog >> names
  ^ self _entries keys.

"The entries, a PBDictionary; any other stored value is PBCorruptionError (Catalog._entries)."
PBRegistryCatalog >> _entries
  | entries |
  entries := self entries.
  (entries isClassObject not and: [entries isKindOf: PBDictionary]) ifFalse: [
    ^ PBRegistryRoots _corrupt: PBRegistryRoots catalogRoot
      detail: 'entries is a ' , (PBRegistryRoots _pyTypeName: entries) , ', not a Dictionary'].
  ^ entries.

"=== the registry roots of a version (registry.py:1034-1138) ===================="

"The two registry roots of a version's roots dictionary, read (proto_db registry_root, listed_modules,
 and transactions._listed_modules):

  PBRegistryRoots modulesIn: aRoots             the PBModuleList of __currentModules, or nil
  PBRegistryRoots catalogIn: aRoots             the PBRegistryCatalog of __catalog, or nil
  PBRegistryRoots root: aName in: aRoots class: aClass
                                                the value of the root aName, or nil when it is absent
  PBRegistryRoots listedModulesIn: aRoots       the module names __currentModules lists, base first
                                                (PBModuleList >> names), #() when the root is absent
  PBRegistryRoots listedModulesOrNilIn: aRoots  the same, or nil when the root is not registry state
                                                (any PBCorruptionError of the read)

 A root whose value is not of its class is PBCorruptionError 'Registry root <name>: its value is a
 <type>, not a <type name>: it is not registry state', <type> Python's type(value).__name__."
Object subclass: #PBRegistryRoots.

PBRegistryRoots class >> modulesRoot
  ^ '__currentModules'.

PBRegistryRoots class >> catalogRoot
  ^ '__catalog'.

"The registry module base (registry.py BASE; PBRegistry base)."
PBRegistryRoots class >> baseModule
  ^ 'base'.

PBRegistryRoots class >> root: aName in: aRootsDictionary class: aClass
  | value |
  value := aRootsDictionary getAt: aName.
  (value isNil or: [value isClassObject not and: [value isKindOf: aClass]]) ifTrue: [^ value].
  ^ self _corrupt: aName detail: 'its value is a ' , (self _pyTypeName: value) , ', not a ' , aClass typeName
    , ': it is not registry state'.

PBRegistryRoots class >> modulesIn: aRootsDictionary
  ^ self root: self modulesRoot in: aRootsDictionary class: PBModuleList.

PBRegistryRoots class >> catalogIn: aRootsDictionary
  ^ self root: self catalogRoot in: aRootsDictionary class: PBRegistryCatalog.

PBRegistryRoots class >> listedModulesIn: aRootsDictionary
  | listed |
  listed := self modulesIn: aRootsDictionary.
  ^ listed isNil ifTrue: [#()] ifFalse: [listed names].

PBRegistryRoots class >> listedModulesOrNilIn: aRootsDictionary
  ^ [self listedModulesIn: aRootsDictionary] on: PBCorruptionError do: [:e | e return: nil].

"PBCorruptionError 'Registry root <aRootName>: <aDetail>' (registry.py _corrupt)."
PBRegistryRoots class >> _corrupt: aRootName detail: aDetail
  ^ PBCorruptionError signal: 'Registry root ' , (PBCodec _pyRepr: aRootName) , ': ' , aDetail.

"Whether aValue is a non-empty String (Python's non-empty str)."
PBRegistryRoots class >> _isName: aValue
  ^ aValue isClassObject not and: [(aValue isString and: [aValue isSymbol not]) and: [aValue notEmpty]].

"Python's type(aValue).__name__ for a decoded value (the names were read from rc6: FrozenList and
 FrozenDict are what proto_db decodes a list and a map to); an atom is named as PBDefinition names it
 (the last segment of its type name: DBObject, ModuleList, Catalog, Dictionary)."
PBRegistryRoots class >> _pyTypeName: aValue
  aValue isNil ifTrue: [^ 'NoneType'].
  (aValue == true or: [aValue == false]) ifTrue: [^ 'bool'].
  aValue isClassObject ifTrue: [^ 'type'].
  (aValue isString and: [aValue isSymbol not]) ifTrue: [^ 'str'].
  aValue isInteger ifTrue: [^ 'int'].
  aValue isFloat ifTrue: [^ 'float'].
  (aValue isKindOf: PBTuple) ifTrue: [^ 'tuple'].
  (aValue isKindOf: PBFrozenList) ifTrue: [^ 'FrozenList'].
  (aValue isKindOf: PBFrozenDict) ifTrue: [^ 'FrozenDict'].
  (aValue isKindOf: ByteArray) ifTrue: [^ 'bytes'].
  (aValue isKindOf: Decimal) ifTrue: [^ 'Decimal'].
  (aValue isKindOf: DateTime) ifTrue: [^ 'datetime'].
  aValue == PBMissing default ifTrue: [^ '_Missing'].
  aValue == PBUnknown default ifTrue: [^ '_Unknown'].
  aValue == PBNoValue default ifTrue: [^ '_NoValue'].
  ((aValue isKindOf: PBAtom) or: [aValue isKindOf: PBUnresolvedRef]) ifTrue: [^ PBDefinition _pyTypeNameOfAtom: aValue].
  ^ aValue class name asString.

"=== the catalog's records (formats 6 and 8) ===================================="

PBAtom subclass: #PBCatalogRecord.

"The field names in the order proto_db writes them (the keys of its _fields); an abstract class has none."
PBCatalogRecord class >> fieldOrder
  ^ #().

PBCatalogRecord class >> new
  ^ _PBReadOnlyType refusalFor: (self typeName ifNil: [self name]).

PBCatalogRecord >> with: aName value: aValue
  ^ _PBReadOnlyType refusalFor: (self class typeName ifNil: [self class name]).

"The stored value of the field aName, or nil when the record does not hold it."
PBCatalogRecord >> at: aName
  ^ self _stateAt: aName.

PBCatalogRecord >> hasField: aName
  ^ self state includesKey: aName.

"The names of the fields the record holds, sorted by code point."
PBCatalogRecord >> fieldNames
  ^ _PBNames sorted: self state keys.

PBCatalogRecord subclass: #PBSemanticCatalog.

PBSemanticCatalog class >> typeName
  ^ 'proto_db.catalog.SemanticCatalog'.

PBSemanticCatalog class >> fieldOrder
  ^ #('modules' 'module_set' 'entities' 'code_entities' 'enumerations' 'code_enumerations'
      'ext').

PBSemanticCatalog class >> requiredFields
  ^ #('modules' 'module_set' 'entities').

PBCatalogRecord subclass: #PBCatalogModule.

PBCatalogModule class >> typeName
  ^ 'proto_db.catalog.Module'.

PBCatalogModule class >> fieldOrder
  ^ #('name' 'version' 'depends' 'extensions' 'enumerations' 'keys_enforced'
      'invariants_enforced' 'value_types_enforced' 'ext').

PBCatalogModule class >> requiredFields
  ^ #('name' 'version').

PBCatalogRecord subclass: #PBCatalogExtension.

PBCatalogExtension class >> typeName
  ^ 'proto_db.catalog.Extension'.

PBCatalogExtension class >> fieldOrder
  ^ #('module' 'extends' 'entity' 'elements' 'value_types_enforced' 'ext').

PBCatalogExtension class >> requiredFields
  ^ #('module' 'extends').

PBCatalogRecord subclass: #PBCatalogEntity.

PBCatalogEntity class >> typeName
  ^ 'proto_db.catalog.Entity'.

PBCatalogEntity class >> fieldOrder
  ^ #('type_name' 'supertypes' 'meaning' 'label' 'help' 'synonyms' 'key' 'attributes'
      'intents' 'constraints' 'certification' 'provenance' 'retired' 'abstract'
      'disjoint_with' 'complete' 'key_enforced' 'validity' 'ext').

PBCatalogEntity class >> requiredFields
  ^ #('type_name').

PBCatalogRecord subclass: #PBCatalogRelationship.

PBCatalogRelationship class >> typeName
  ^ 'proto_db.catalog.Relationship'.

PBCatalogRelationship class >> fieldOrder
  ^ #('type_name' 'supertypes' 'meaning' 'label' 'help' 'synonyms' 'key' 'attributes' 'roles'
      'intents' 'constraints' 'certification' 'provenance' 'retired' 'abstract'
      'disjoint_with' 'complete' 'key_enforced' 'identified' 'validity' 'ext').

PBCatalogRelationship class >> requiredFields
  ^ #('type_name' 'roles').

PBCatalogRecord subclass: #PBCatalogAttribute.

PBCatalogAttribute class >> typeName
  ^ 'proto_db.catalog.Attribute'.

PBCatalogAttribute class >> fieldOrder
  ^ #('name' 'inherited_from' 'kind' 'value_type' 'values' 'enumeration' 'transitions'
      'required' 'default' 'unit' 'indexed' 'unknown_allowed' 'expression' 'languages'
      'meaning' 'label' 'help' 'group' 'order' 'synonyms' 'examples' 'caveats' 'sensitivity'
      'certification' 'deprecated' 'provenance' 'aliases' 'retired' 'storage'
      'value_type_enforced' 'ext').

PBCatalogAttribute class >> requiredFields
  ^ #('name' 'kind').

PBCatalogRecord subclass: #PBCatalogRole.

PBCatalogRole class >> typeName
  ^ 'proto_db.catalog.Role'.

PBCatalogRole class >> fieldOrder
  ^ #('name' 'inherited_from' 'target' 'inverse' 'cardinality' 'inverse_cardinality'
      'participant' 'ordered' 'index_by' 'binding' 'on_delete' 'required' 'indexed'
      'languages' 'meaning' 'label' 'help' 'group' 'order' 'synonyms' 'examples' 'caveats'
      'sensitivity' 'certification' 'deprecated' 'provenance' 'aliases' 'retired' 'storage'
      'ext').

PBCatalogRole class >> requiredFields
  ^ #('name' 'target' 'cardinality').

PBCatalogRecord subclass: #PBCatalogIntent.

PBCatalogIntent class >> typeName
  ^ 'proto_db.catalog.Intent'.

PBCatalogIntent class >> fieldOrder
  ^ #('name' 'inherited_from' 'meaning' 'parameters' 'requires' 'commutes_with' 'effects'
      'languages' 'provenance' 'ext').

PBCatalogIntent class >> requiredFields
  ^ #('name').

PBCatalogRecord subclass: #PBCatalogConstraint.

PBCatalogConstraint class >> typeName
  ^ 'proto_db.catalog.Constraint'.

PBCatalogConstraint class >> fieldOrder
  ^ #('name' 'inherited_from' 'scope' 'expression' 'enforced' 'level' 'meaning' 'message'
      'examples_conforming' 'examples_violating' 'atoms_enforced' 'provenance' 'ext').

PBCatalogConstraint class >> requiredFields
  ^ #('name' 'scope' 'expression').

PBCatalogRecord subclass: #PBCatalogExpression.

PBCatalogExpression class >> typeName
  ^ 'proto_db.catalog.Expression'.

PBCatalogExpression class >> fieldOrder
  ^ #('ast' 'ext').

PBCatalogExpression class >> requiredFields
  ^ #('ast').

PBCatalogRecord subclass: #PBIntentRecord.

PBIntentRecord class >> typeName
  ^ 'proto_db.catalog.IntentRecord'.

PBIntentRecord class >> fieldOrder
  ^ #('intent' 'target' 'arguments' 'transaction' 'ext').

PBIntentRecord class >> requiredFields
  ^ #('intent' 'target' 'arguments' 'transaction').

PBCatalogRecord subclass: #PBAttribution.

PBAttribution class >> typeName
  ^ 'proto_db.catalog.Attribution'.

PBAttribution class >> fieldOrder
  ^ #('agent' 'on_behalf_of' 'activity' 'source' 'ext').

PBAttribution class >> requiredFields
  ^ #('agent').

PBCatalogRecord subclass: #PBStatement.

PBStatement class >> typeName
  ^ 'proto_db.catalog.Statement'.

PBStatement class >> fieldOrder
  ^ #('id' 'kind' 'subject' 'value' 'qualifiers' 'status' 'supersedes' 'reason' 'evidence'
      'transaction' 'sequence' 'attribution' 'ext').

PBStatement class >> requiredFields
  ^ #('id' 'kind' 'subject' 'status' 'transaction' 'sequence').

PBCatalogRecord subclass: #PBValidationReport.

PBValidationReport class >> typeName
  ^ 'proto_db.catalog.ValidationReport'.

PBValidationReport class >> fieldOrder
  ^ #('rule' 'kind' 'version' 'checked' 'conforming' 'exempted' 'violators' 'ext').

PBValidationReport class >> requiredFields
  ^ #('rule' 'kind' 'version' 'checked' 'conforming' 'exempted').

PBCatalogRecord subclass: #PBMigration.

PBMigration class >> typeName
  ^ 'proto_db.catalog.Migration'.

PBMigration class >> fieldOrder
  ^ #('op' 'from' 'to' 'conversion' 'state' 'ext').

PBMigration class >> requiredFields
  ^ #('op' 'state').

PBCatalogRecord subclass: #PBEnumeration.

PBEnumeration class >> typeName
  ^ 'proto_db.catalog.Enumeration'.

PBEnumeration class >> fieldOrder
  ^ #('name' 'values' 'enforced' 'meaning' 'provenance' 'ext').

PBEnumeration class >> requiredFields
  ^ #('name' 'values').

"=== Attribution.as_dict (atoms.py:506-532) ===================================="

"The fields of agent, on_behalf_of, activity and source this record holds, by name (ext is kept in
 the record, never answered). A record without agent, or with one of them that is not a non-empty
 String, is PBCorruptionError, with the texts of proto_db's attribution_problem."
PBAttribution class >> attributionFields
  ^ #('agent' 'on_behalf_of' 'activity' 'source').

PBAttribution >> asDictionary
  | out bad |
  out := Dictionary new.
  self class attributionFields do: [:name |
    (self hasField: name) ifTrue: [out at: name put: (self at: name)]].
  (out includesKey: 'agent') ifFalse: [^ self _attributionProblem: 'an attribution names its agent'].
  bad := self class attributionFields select: [:name |
    (out includesKey: name) and: [
      | value |
      value := out at: name.
      (value isString and: [value isSymbol not and: [value notEmpty]]) not]].
  bad isEmpty ifFalse: [
    ^ self _attributionProblem: 'the attribution fields ['
      , (self _listText: bad) , '] are not non-empty text'].
  ^ out.

PBAttribution >> _attributionProblem: aString
  ^ PBCorruptionError signal: self class typeName , ' at '
    , (self pointer isNil ifTrue: ['(unsaved)'] ifFalse: [self pointer pythonText]) , ': ' , aString.

"The names as the items of a Python list repr: 'agent', 'source'."
PBAttribution >> _listText: aNameArray
  | out |
  out := WriteStream on: String new.
  aNameArray doWithIndex: [:name :i |
    i > 1 ifTrue: [out nextPutAll: ', '].
    out nextPut: $'; nextPutAll: name; nextPut: $'].
  ^ out contents.

"=== registration =============================================================="

{ PBModuleList. PBRegistryCatalog. PBSemanticCatalog. PBCatalogModule. PBCatalogExtension. PBCatalogEntity.
  PBCatalogRelationship. PBCatalogAttribute. PBCatalogRole. PBCatalogIntent. PBCatalogConstraint.
  PBCatalogExpression. PBIntentRecord. PBAttribution. PBStatement. PBValidationReport. PBMigration.
  PBEnumeration } do: [:each | PBTypeRegistry _registerReadOnlyBuiltin: each].
