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
of the types does not encode (PBAtomEnvelope >> encode), so a format-4 space never holds one."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/format'.

"=== the refusal =============================================================="

Object subclass: #_PBReadOnlyType.

"The text of the refusal to build or to write a record of the type aTypeName."
_PBReadOnlyType class >> refusalFor: aTypeName
  ^ PBNotSupportedError signal: aTypeName , ' is read only in protoBaseST 0.5.0; writing it waits for phase 5'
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
 proto_db's entries checks it)."
PBModuleList >> modules
  ^ self stateAt: 'modules'.

PBAtom subclass: #PBRegistryCatalog.

PBRegistryCatalog class >> typeName
  ^ 'proto_db.registry.Catalog'.

PBRegistryCatalog class >> requiredFields
  ^ #('entries').

PBRegistryCatalog class >> new
  ^ _PBReadOnlyType refusalFor: self typeName.

PBRegistryCatalog >> with: aName value: aValue
  ^ _PBReadOnlyType refusalFor: self class typeName.

"The stored Dictionary from registry name to catalog object, as it was written."
PBRegistryCatalog >> entries
  ^ self stateAt: 'entries'.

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
  ^ self stateAt: aName.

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
