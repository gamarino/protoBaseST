"-- catalog.st: the records of the registry and the semantic catalog (aliases 22 to 39) --

The built-in types proto_db 2.0.0rc6 adds after the 22 of format 4 (proto_db/core/atom.py:261-302,
proto_db/storage/format.py:97-113, proto_db/catalog/atoms.py, proto_db/registry.py), read since phase 1
of the rc6 parity programme and written since phase 5 (Task 5):

  22 PBModuleList          proto_db.registry.ModuleList            modules     (feature registry, format 5)
  23 PBRegistryCatalog     proto_db.registry.Catalog               entries     (feature registry, format 5)
  24 PBSemanticCatalog     proto_db.catalog.SemanticCatalog        (feature catalog, format 6)
  25 PBCatalogModule, 26 PBCatalogExtension, 27 PBCatalogEntity, 28 PBCatalogRelationship,
  29 PBCatalogAttribute, 30 PBCatalogRole, 31 PBCatalogIntent, 32 PBCatalogConstraint,
  33 PBCatalogExpression, 34 PBIntentRecord
  35 PBAttribution, 36 PBStatement, 37 PBValidationReport, 38 PBMigration, 39 PBEnumeration
                                                                   (feature semantic_evolution, format 8)

A catalog record of one of these types beside an evolved field (PBFormat evolvedFieldsOf:, an
Extension's generalization, a Role bound by lineage or by a bound) is format 8 too (PBFormat
featuresOf:).

The 16 catalog types share PBCatalogRecord: the record is its state as it was written, read through
at: aName (the stored value, or nil), hasField:, fieldNames (sorted) and state. A class answers
fieldOrder (the order proto_db's _fields lists, which is the order it writes them) and requiredFields
(its _required_fields: a stored record without one is PBCorruptionError when it is loaded, as
Atom._load does). The values of the fields are not checked beyond that when a record is read: a reader
that interprets a catalog is the semantic layer. The one exception is PBAttribution >> asDictionary,
which checks as proto_db's Attribution.as_dict does.

Building one (phase 5, Task 5), as rc6's constructors (_CatalogRecord.__init__, atoms.py:250-262, and the
checks of IntentRecord, Statement, ValidationReport and Migration):

  PBCatalogEntity withFields: { 'type_name' -> 't.x.T'. ... }
      the fields (Associations name -> value, or a Dictionary): a name the type does not list is
      PBValidationError '<type> has no fields [...]; its fields are [...]', a missing required field
      '<type> lacks the required fields [...]', then the type's own check (fieldsProblem:)
      'Invalid intent record: ...', 'Invalid statement: ...', 'Invalid validation report: ...' or
      'Invalid migration: ...'; the values are made canonical as a record attribute's (PBCodec
      canonical:forAttribute:) and kept in fieldOrder
  PBModuleList modules: { 'base' -> #(). 'acme' -> #('base') }    ModuleList(modules=...)
  PBRegistryCatalog entries: aPBDictionary                       Catalog(entries=...)
  PBAttribution agent: 'ann', PBAttribution fields: aCollection  (attribution.st)

new is withFields: #() (a type with required fields refuses it; PBModuleList new has no module). A
record is immutable: with:value: is PBUserError, the text of rc6's _Immutable (<Name> is immutable;
cannot set '<field>'). Saving one writes its record at its format (PBAtom >> _saveInto:,
PBAtomEnvelope >> formatVersion), in a segment of that version or above (PBFileStorage >>
_pushAtom:saving:state:, rc6 ruling R151).

The registry roots are read as registry state (rc6 parity phase 2, Task 6; registry.py:1034-1138):
PBModuleList >> entries and names, PBRegistryCatalog >> at: and names check what they answer, and
PBRegistryRoots reads __currentModules and __catalog from a version's roots, each refusal
PBCorruptionError with proto_db's text. PBSnapshot >> registryFrom: (space.st) builds on them."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/format'.
Import from: 'protobase/itemmap'.

"=== the construction shared by the types ======================================"

Object subclass: #_PBCatalogBuild.

"rc6's _Immutable: PBUserError '<Name> is immutable; cannot set <field repr>', <Name> the last part of the
 type name (Python's class name)."
_PBCatalogBuild class >> immutable: aTypeName field: aName
  ^ PBUserError signal: (aTypeName subStrings: '.') last , ' is immutable; cannot set '
    , (PBCodec _pyRepr: aName).

"The given fields of aCollection (Associations name -> value, or a Dictionary) as a Dictionary; a name that
 is not a String, or one given twice, is PBValidationError naming aTypeName (Python's keyword arguments
 cannot be either). A map of a verified catalog model (a PBValueItemMap, Task 13c) is given as the Dictionary it
 stands for, as it was when the model's maps were PBItemMaps."
_PBCatalogBuild class >> given: aCollection of: aTypeName
  | out pairs |
  pairs := (aCollection isClassObject not and: [(aCollection isKindOf: Dictionary) or: [aCollection isKindOf: PBValueItemMap]])
    ifTrue: [aCollection associations]
    ifFalse: [
      (aCollection isClassObject not and: [(aCollection isKindOf: Array) or: [aCollection isKindOf: OrderedCollection]]) ifFalse: [
        ^ PBValidationError signal: aTypeName , ': the fields are Associations name -> value or a Dictionary, not '
          , aCollection printString].
      aCollection asArray].
  out := Dictionary new.
  pairs do: [:each |
    (each isClassObject not and: [each isKindOf: Association]) ifFalse: [
      ^ PBValidationError signal: aTypeName , ': a field is an Association name -> value, not ' , each printString].
    (each key isString and: [each key isSymbol not]) ifFalse: [
      ^ PBValidationError signal: aTypeName , ': a field name is a String, not ' , each key printString].
    (out includesKey: each key) ifTrue: [
      ^ PBValidationError signal: aTypeName , ': the field ' , (PBCodec _pyRepr: each key) , ' is given twice'].
    out at: each key put: each value].
  ^ out.

"The record state of the fields aDictionary in the order anOrder, each value canonical as a record
 attribute's (UNKNOWN and NO_VALUE accepted; PBCodec canonical:forAttribute:)."
_PBCatalogBuild class >> state: aDictionary order: anOrder
  ^ PBFrozenDict withAssociations: ((anOrder select: [:name | aDictionary includesKey: name]) collect: [:name |
    name -> (PBCodec canonical: (aDictionary at: name) forAttribute: ['Attribute ' , (PBCodec repr: name)])]).

"Python's type(aValue).__name__ of a given value: a Dictionary is a dict, an Array or an OrderedCollection a
 list (what a Python caller passes); any other as PBRegistryRoots _pyTypeName: names it."
_PBCatalogBuild class >> pyTypeName: aValue
  aValue isClassObject ifFalse: [
    (aValue isKindOf: Dictionary) ifTrue: [^ 'dict'].
    ((aValue isKindOf: Array) or: [aValue isKindOf: OrderedCollection]) ifTrue: [^ 'list']].
  ^ PBRegistryRoots _pyTypeName: aValue.

"=== the registry's records (format 5) ========================================="

PBAtom subclass: #PBModuleList.

PBModuleList class >> typeName
  ^ 'proto_db.registry.ModuleList'.

PBModuleList class >> requiredFields
  ^ #('modules').

"A module list of no module (ModuleList(), modules=())."
PBModuleList class >> new
  ^ self modules: #().

"A module list of the (name, depends) pairs aCollection, in installation order (ModuleList(modules=...),
 registry.py:1044-1047: tuple((name, tuple(depends)) for name, depends in modules)): each pair an Association
 name -> depends or a two-item sequence { name. depends }, depends a sequence; stored as a tuple of tuples.
 What is stored is not checked further (rc6 checks it when it is read: entries); a pair that is not two
 items, or depends that is not a sequence, is PBValidationError (rc6's unpacking and tuple() refuse it)."
PBModuleList class >> modules: aCollection
  | pairs |
  (self _isSequence: aCollection) ifFalse: [
    ^ PBValidationError signal: self typeName , ': modules is a sequence of (name, depends) pairs, not ' , aCollection printString].
  pairs := aCollection asArray collect: [:each |
    | name depends |
    (each isClassObject not and: [each isKindOf: Association])
      ifTrue: [name := each key. depends := each value]
      ifFalse: [
        ((self _isSequence: each) and: [each size = 2]) ifFalse: [
          ^ PBValidationError signal: self typeName , ': ' , each printString , ' is not a (module name, dependencies) pair'].
        name := each asArray first.
        depends := each asArray last].
    (self _isSequence: depends) ifFalse: [
      ^ PBValidationError signal: self typeName , ': the dependencies of ' , name printString , ' are a sequence, not '
        , depends printString].
    PBTuple withAll: { name. PBTuple withAll: depends asArray }].
  ^ self _unsavedWithState: (_PBCatalogBuild state: (Dictionary new at: 'modules' put: (PBTuple withAll: pairs); yourself)
    order: #('modules')).

"An Array, an OrderedCollection, a PBTuple or a PBFrozenList (never a String)."
PBModuleList class >> _isSequence: aValue
  ^ aValue isClassObject not and: [aValue isString not and: [(aValue isKindOf: Array)
    or: [(aValue isKindOf: OrderedCollection) or: [aValue isKindOf: _PBSequence]]]].

PBModuleList >> with: aName value: aValue
  ^ _PBCatalogBuild immutable: self class typeName field: aName.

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

"Catalog(entries=...) is required (registry.py:1093): new is PBValidationError."
PBRegistryCatalog class >> new
  ^ PBValidationError signal: self typeName , ' lacks the required fields [''entries'']'.

"A registry catalog over the entries aDictionary (Catalog(entries=...), registry.py:1093-1096): a PBDictionary
 from registry name to its catalog object, kept as given (rc6 checks it when it is read: at:, names)."
PBRegistryCatalog class >> entries: aDictionary
  ^ self _unsavedWithState: (_PBCatalogBuild state: (Dictionary new at: 'entries' put: aDictionary; yourself)
    order: #('entries')).

PBRegistryCatalog >> with: aName value: aValue
  ^ _PBCatalogBuild immutable: self class typeName field: aName.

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

"withFields: #() (a type with a required field refuses it)."
PBCatalogRecord class >> new
  ^ self withFields: #().

"A new, unsaved record of this type holding the fields aCollection (Associations name -> value, or a
 Dictionary), checked as rc6's _CatalogRecord.__init__ (atoms.py:250-262) and the type's own constructor
 check (fieldsProblem:), in that order; the module comment lists the texts."
PBCatalogRecord class >> withFields: aCollection
  | given unknown missing problem |
  self typeName isNil ifTrue: [
    ^ PBValidationError signal: self name , ' is not a catalog record type'].
  given := _PBCatalogBuild given: aCollection of: self typeName.
  unknown := _PBNames sorted: (given keys reject: [:name | self fieldOrder includes: name]) asArray.
  unknown isEmpty ifFalse: [
    ^ PBValidationError signal: self typeName , ' has no fields ' , (PBCatalogModel repr: unknown asArray)
      , '; its fields are ' , (PBCatalogModel repr: self fieldOrder)].
  missing := self requiredFields reject: [:name | given includesKey: name].
  missing isEmpty ifFalse: [
    ^ PBValidationError signal: self typeName , ' lacks the required fields ' , (PBCatalogModel repr: missing asArray)].
  problem := self fieldsProblem: given.
  problem isNil ifFalse: [^ PBValidationError signal: self problemPrefix , problem].
  ^ self _unsavedWithState: (_PBCatalogBuild state: given order: self fieldOrder).

"What the type's own constructor refuses in the given fields aDictionary (the required ones present), or
 nil; most types check nothing more (rc6's constructors take the values as given)."
PBCatalogRecord class >> fieldsProblem: aDictionary
  ^ nil.

"The start of the text of a refusal of fieldsProblem:."
PBCatalogRecord class >> problemPrefix
  ^ 'Invalid ' , self typeName , ': '.

PBCatalogRecord >> with: aName value: aValue
  ^ _PBCatalogBuild immutable: (self class typeName ifNil: [self class name asString]) field: aName.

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

PBIntentRecord class >> problemPrefix
  ^ 'Invalid intent record: '.

"atoms.py _intent_record_problem (:735-750), over the given values: intent a tuple of two non-empty Strings,
 target a non-empty String, arguments a map from String, transaction a non-negative Integer (not a Boolean)."
PBIntentRecord class >> fieldsProblem: aDictionary
  | intent target arguments transaction |
  intent := aDictionary at: 'intent'.
  ((intent isClassObject not and: [intent isKindOf: PBTuple]) and: [intent size = 2
      and: [intent asArray allSatisfy: [:part | (PBCatalogModel _isText: part) and: [part notEmpty]]]]) ifFalse: [
    ^ 'intent is ' , (PBCatalogModel repr: intent) , ', not a pair of a type name and an intent name'].
  target := aDictionary at: 'target'.
  ((PBCatalogModel _isText: target) and: [target notEmpty]) ifFalse: [
    ^ 'target is ' , (PBCatalogModel repr: target) , ', not a cell name'].
  arguments := aDictionary at: 'arguments'.
  ((PBStatements _isMap: arguments) and: [(PBStatements _keysOf: arguments) allSatisfy: [:name | PBCatalogModel _isText: name]]) ifFalse: [
    ^ 'arguments is ' , (_PBCatalogBuild pyTypeName: arguments) , ', not a map from parameter name to value'].
  transaction := aDictionary at: 'transaction'.
  ((PBStatements _isBool: transaction) not and: [transaction isClassObject not and: [transaction isInteger and: [transaction >= 0]]]) ifFalse: [
    ^ 'transaction is ' , (PBCatalogModel repr: transaction) , ', not a database version number'].
  ^ nil.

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

PBStatement class >> problemPrefix
  ^ 'Invalid statement: '.

"atoms.py statement_problem (PBStatements statementProblem:)."
PBStatement class >> fieldsProblem: aDictionary
  ^ PBStatements statementProblem: aDictionary.

PBCatalogRecord subclass: #PBValidationReport.

PBValidationReport class >> typeName
  ^ 'proto_db.catalog.ValidationReport'.

PBValidationReport class >> fieldOrder
  ^ #('rule' 'kind' 'version' 'checked' 'conforming' 'exempted' 'violators' 'ext').

PBValidationReport class >> requiredFields
  ^ #('rule' 'kind' 'version' 'checked' 'conforming' 'exempted').

PBValidationReport class >> problemPrefix
  ^ 'Invalid validation report: '.

"atoms.py validation_report_problem (PBSemanticSession reportProblem:)."
PBValidationReport class >> fieldsProblem: aDictionary
  ^ PBSemanticSession reportProblem: aDictionary.

PBCatalogRecord subclass: #PBMigration.

PBMigration class >> typeName
  ^ 'proto_db.catalog.Migration'.

PBMigration class >> fieldOrder
  ^ #('op' 'from' 'to' 'conversion' 'state' 'ext').

PBMigration class >> requiredFields
  ^ #('op' 'state').

PBMigration class >> problemPrefix
  ^ 'Invalid migration: '.

"atoms.py migration_problem (:693-706): op one of PBCatalogModel migrationOps, state one of migrationStates,
 ext a map from String."
PBMigration class >> fieldsProblem: aDictionary
  | ext |
  (PBCatalogModel migrationOps includes: (aDictionary at: 'op')) ifFalse: [
    ^ 'op is ' , (PBCatalogModel repr: (aDictionary at: 'op')) , ', not one of ' , (PBCatalogModel repr: PBCatalogModel migrationOps)].
  (PBCatalogModel migrationStates includes: (aDictionary at: 'state')) ifFalse: [
    ^ 'state is ' , (PBCatalogModel repr: (aDictionary at: 'state')) , ', not one of '
      , (PBCatalogModel repr: PBCatalogModel migrationStates)].
  ext := aDictionary at: 'ext' ifAbsent: [PBItemMap new].
  ((PBStatements _isMap: ext) and: [(PBStatements _keysOf: ext) allSatisfy: [:key | PBCatalogModel _isText: key]]) ifFalse: [
    ^ 'ext is not a map from str to a value'].
  ^ nil.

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
 String, is PBCorruptionError, with the texts of proto_db's attribution_problem (PBAttribution class >>
 problemOf:, attribution.st: the one check of the construction and of this read)."
PBAttribution class >> attributionFields
  ^ #('agent' 'on_behalf_of' 'activity' 'source').

PBAttribution >> asDictionary
  | out problem |
  out := Dictionary new.
  self class attributionFields do: [:name |
    (self hasField: name) ifTrue: [out at: name put: (self at: name)]].
  problem := self class problemOf: out.
  problem isNil ifFalse: [^ self _attributionProblem: problem].
  ^ out.

PBAttribution >> _attributionProblem: aString
  ^ PBCorruptionError signal: self class typeName , ' at '
    , (self pointer isNil ifTrue: ['(unsaved)'] ifFalse: [self pointer pythonText]) , ': ' , aString.

"=== registration =============================================================="

{ PBModuleList. PBRegistryCatalog. PBSemanticCatalog. PBCatalogModule. PBCatalogExtension. PBCatalogEntity.
  PBCatalogRelationship. PBCatalogAttribute. PBCatalogRole. PBCatalogIntent. PBCatalogConstraint.
  PBCatalogExpression. PBIntentRecord. PBAttribution. PBStatement. PBValidationReport. PBMigration.
  PBEnumeration } do: [:each | PBTypeRegistry _registerReadOnlyBuiltin: each].
