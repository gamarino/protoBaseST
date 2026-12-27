"EXPECT: catalog records ok (93 checks)"
"The built-in types of aliases 22 to 39 (proto_db 2.0.0rc6): the 40-name table, one read-only class
 per alias, building and writing one (phase 5, Task 5), the feature rules of PBFormat (format.py
 payload_features) and Attribution.as_dict. The 'DBObject state holding @unknown' feature is the
 check of phase 1 task 3."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_payload_storage'.

| c names classes state absent loadStatement |
c := Check new.
names := PBTypeRegistry builtinNames.
c that: 'builtinNames size' is: names size equals: 40.
c that: 'builtinCount' is: PBTypeRegistry builtinCount equals: 40.
c that: 'alias 21 stays' is: (names at: 22) equals: 'proto_db.avl.CountedKeyNode'.
classes := Dictionary new.
classes at: 22 put: PBModuleList; at: 23 put: PBRegistryCatalog; at: 24 put: PBSemanticCatalog;
  at: 25 put: PBCatalogModule; at: 26 put: PBCatalogExtension; at: 27 put: PBCatalogEntity;
  at: 28 put: PBCatalogRelationship; at: 29 put: PBCatalogAttribute; at: 30 put: PBCatalogRole;
  at: 31 put: PBCatalogIntent; at: 32 put: PBCatalogConstraint; at: 33 put: PBCatalogExpression;
  at: 34 put: PBIntentRecord; at: 35 put: PBAttribution; at: 36 put: PBStatement;
  at: 37 put: PBValidationReport; at: 38 put: PBMigration; at: 39 put: PBEnumeration.
c that: 'every alias 22 to 39 maps to its class and name'
  is: ((22 to: 39) asArray reject: [:alias |
    | cls |
    cls := PBTypeRegistry classForTag: alias.
    cls == (classes at: alias) and: [cls typeName = (names at: alias + 1)
      and: [(PBTypeRegistry classForTag: cls typeName) == cls and: [(PBTypeRegistry tagFor: cls) = alias]]]])
  equals: #().
c that: 'classForTag: 36' is: (PBTypeRegistry classForTag: 36) equals: PBStatement.
c that: 'alias 40' signals: PBCorruptionError during: [PBTypeRegistry classForTag: 40].
c that: 'the alias groups' is: { PBTypeRegistry registryAliases. PBTypeRegistry catalogAliases. PBTypeRegistry evolutionAliases }
  equals: { #(22 23). (24 to: 34) asArray. (35 to: 39) asArray }.
c that: 'register: refuses a name of the later formats'
  signals: PBValidationError during: [PBTypeRegistry register: PBCatalogEntity].
c that: 'the required fields of Role' is: PBCatalogRole requiredFields equals: #('name' 'target' 'cardinality').
c that: 'the field order of Statement starts with id'
  is: (PBStatement fieldOrder copyFrom: 1 to: 4) equals: #('id' 'kind' 'subject' 'value').
c that: 'Role carries no kind' isTrue: ((PBCatalogRole fieldOrder includes: 'kind') not).
c that: 'Role field order' is: (PBCatalogRole fieldOrder copyFrom: 1 to: 4) equals: #('name' 'inherited_from' 'target' 'inverse').
c that: 'Relationship has validity before ext'
  is: (PBCatalogRelationship fieldOrder copyFrom: PBCatalogRelationship fieldOrder size - 2 to: PBCatalogRelationship fieldOrder size)
  equals: #('identified' 'validity' 'ext').

"Built and written since phase 5 (Task 5; rc6's texts of the constructors are checked against rc6 itself in
 attribution_write.st): new is withFields: #(), which every catalog type refuses (each has a required field);
 a record is immutable; an envelope of every alias 22 to 39 encodes, at the version of its type's feature."
c that: 'PBCatalogEntity new' signals: PBValidationError containing: 'proto_db.catalog.Entity lacks the required fields [''type_name'']'
  during: [PBCatalogEntity new].
((classes values reject: [:cls | cls == PBModuleList]) collect: [:cls |
  c that: cls name , ' new' signals: PBValidationError containing: ' lacks the required fields [' during: [cls new]]).
c that: 'PBModuleList new lists no module (ModuleList(), modules=())' is: PBModuleList new entries equals: #().
state := PBFrozenDict withAssociations: { 'type_name' -> 'acme.sales.Order' }.
c that: 'with:value:' signals: PBUserError containing: 'Entity is immutable; cannot set ''type_name'''
  during: [(PBCatalogEntity withFields: { 'type_name' -> 'acme.sales.Order' }) with: 'type_name' value: 'x'].
c that: 'withFields: keeps fieldOrder and makes the values canonical'
  is: [| r | r := PBCatalogEntity withFields: { 'meaning' -> 'An order'. 'type_name' -> 'acme.sales.Order'. 'synonyms' -> #('po') }.
    { r state keys asArray. (r at: 'synonyms') class }] value
  equals: { #('type_name' 'meaning' 'synonyms'). PBFrozenList }.
c that: 'an envelope of tag 27 encodes at format 6'
  is: [| env | env := PBAtomEnvelope tag: 27 oid: (ByteArray new: 16) state: state. { env encode notEmpty. env formatVersion }] value
  equals: #(true 6).
c that: 'an envelope of tag 36 encodes at format 8'
  is: (PBAtomEnvelope tag: 36 oid: (ByteArray new: 16) state: state) formatVersion equals: 8.
c that: 'an envelope of a type name of the catalog encodes at format 6'
  is: (PBAtomEnvelope tag: 'proto_db.catalog.Module' oid: (ByteArray new: 16) state: state) formatVersion equals: 6.
c that: 'an envelope of tag 23 encodes at format 5'
  is: (PBAtomEnvelope tag: 23 oid: (ByteArray new: 16) state: state) formatVersion equals: 5.
"Every alias 22 to 39 encodes, at its feature's version."
(22 to: 39) do: [:alias |
  c that: 'an envelope of tag ' , alias printString , ' encodes at format ' , (PBFormat versionOfTypeAlias: alias) printString
    is: [| env | env := PBAtomEnvelope tag: alias oid: (ByteArray new: 16) state: state.
      { env encode notEmpty. env formatVersion }] value
    equals: { true. PBFormat versionOfTypeAlias: alias }].
c that: 'every built-in alias has a class' is: ((0 to: 39) asArray reject: [:alias |
    [(PBTypeRegistry classForTag: alias) notNil] on: Error do: [:e | false]]) equals: #().
c that: 'the abstract PBCatalogRecord new' signals: PBValidationError containing: 'PBCatalogRecord is not a catalog record type'
  during: [PBCatalogRecord new].
c that: 'with:value: on an abstract PBCatalogRecord' signals: PBUserError containing: 'PBCatalogRecord is immutable'
  during: [(PBCatalogRecord _unsavedWithState: state) with: 'a' value: 1].
c that: 'an envelope of tag 17 still encodes'
  is: ((PBAtomEnvelope tag: 17 oid: (ByteArray new: 16) state: (PBFrozenDict withAssociations: #())) encode) notEmpty
  equals: true.

"PBFormat."
c that: 'readableVersions' is: PBFormat readableVersions equals: #(2 3 4 5 6 7 8).
c that: 'writeVersion' is: PBFormat writeVersion equals: 4.
c that: 'featureVersions' is: PBFormat featureVersions associations asSet
  equals: { 'parents' -> 5. 'registry' -> 5. 'catalog' -> 6. 'preconditions' -> 7. 'semantic_evolution' -> 8 } asSet.
c that: 'versionOfFeatures: none' is: (PBFormat versionOfFeatures: #()) equals: 4.
c that: 'versionOfFeatures: catalog' is: (PBFormat versionOfFeatures: #('catalog')) equals: 6.
c that: 'versionOfFeatures: catalog and semantic_evolution'
  is: (PBFormat versionOfFeatures: #('catalog' 'semantic_evolution')) equals: 8.
c that: 'versionOfFeatures: parents and preconditions' is: (PBFormat versionOfFeatures: #('parents' 'preconditions')) equals: 7.
c that: 'versionOfFeatures: an unknown feature' signals: PBValidationError during: [PBFormat versionOfFeatures: #('nope')].
absent := PBFrozenDict withAssociations: #().
c that: 'a format-4 type uses no feature' is: (PBFormat featuresOfTag: 18 state: absent hasParents: false) equals: #().
c that: 'parents' is: (PBFormat featuresOfTag: 18 state: absent hasParents: true) equals: #('parents').
c that: 'registry' is: (PBFormat featuresOfTag: 22 state: absent hasParents: false) equals: #('registry').
c that: 'registry by name' is: (PBFormat featuresOfTag: 'proto_db.registry.Catalog' state: absent hasParents: false) equals: #('registry').
c that: 'tag 35' is: (PBFormat featuresOfTag: 35 state: absent hasParents: false) equals: #('semantic_evolution').
c that: 'a Constraint' is: (PBFormat featuresOfTag: 32 state: (PBFrozenDict withAssociations: { 'name' -> 'x' }) hasParents: false)
  equals: #('catalog').
c that: 'a Constraint with level'
  is: (PBFormat featuresOfTag: 32 state: (PBFrozenDict withAssociations: { 'name' -> 'x'. 'level' -> 'warned' }) hasParents: false)
  equals: #('catalog' 'semantic_evolution').
c that: 'a Constraint with level, by name'
  is: (PBFormat featuresOfTag: 'proto_db.catalog.Constraint' state: (PBFrozenDict withAssociations: { 'level' -> 'warned' }) hasParents: false)
  equals: #('catalog' 'semantic_evolution').
c that: 'an Attribute with transitions'
  is: (PBFormat featuresOfTag: 29 state: (PBFrozenDict withAssociations: { 'transitions' -> 1 }) hasParents: false)
  equals: #('catalog' 'semantic_evolution').
c that: 'an Entity with validity'
  is: (PBFormat featuresOfTag: 27 state: (PBFrozenDict withAssociations: { 'validity' -> 1 }) hasParents: false)
  equals: #('catalog' 'semantic_evolution').
c that: 'an Entity with identified is still catalog (not an Entity field)'
  is: (PBFormat featuresOfTag: 27 state: (PBFrozenDict withAssociations: { 'identified' -> true }) hasParents: false)
  equals: #('catalog').
c that: 'a Relationship with identified'
  is: (PBFormat featuresOfTag: 28 state: (PBFrozenDict withAssociations: { 'identified' -> true }) hasParents: false)
  equals: #('catalog' 'semantic_evolution').
c that: 'a Role with cardinality one'
  is: (PBFormat featuresOfTag: 30 state: (PBFrozenDict withAssociations: { 'cardinality' -> 'one' }) hasParents: false)
  equals: #('catalog').
c that: 'a Role with cardinality 2..5'
  is: (PBFormat featuresOfTag: 30 state: (PBFrozenDict withAssociations: { 'cardinality' -> '2..5' }) hasParents: false)
  equals: #('catalog' 'semantic_evolution').
c that: 'a Role with inverse_cardinality 0..*'
  is: (PBFormat featuresOfTag: 30 state: (PBFrozenDict withAssociations: { 'cardinality' -> 'one'. 'inverse_cardinality' -> '0..*' }) hasParents: false)
  equals: #('catalog' 'semantic_evolution').
c that: 'a Role with binding lineage'
  is: (PBFormat featuresOfTag: 30 state: (PBFrozenDict withAssociations: { 'cardinality' -> 'one'. 'binding' -> 'lineage' }) hasParents: false)
  equals: #('catalog' 'semantic_evolution').
c that: 'an Extension whose entity map has identified'
  is: (PBFormat featuresOfTag: 26 state: (PBFrozenDict withAssociations: {
      'entity' -> (PBFrozenDict withAssociations: { 'identified' -> true }) }) hasParents: false)
  equals: #('catalog' 'semantic_evolution').
c that: 'an Extension whose entity map has a label'
  is: (PBFormat featuresOfTag: 26 state: (PBFrozenDict withAssociations: {
      'entity' -> (PBFrozenDict withAssociations: { 'label' -> 1 }) }) hasParents: false)
  equals: #('catalog').
c that: 'catalog with parents' is: (PBFormat featuresOfTag: 25 state: absent hasParents: true) equals: #('catalog' 'parents').

"Required fields are checked when a catalog record is loaded, as proto_db's Atom load does."
loadStatement := [:fields |
  | storage |
  storage := OnePayloadStorage payload: (MessagePack encode: (MessagePackMap withAll: {
    't' -> 36. 'oid' -> (ByteArray withAll: (1 to: 16) asArray).
    's' -> (MessagePackMap withAll: fields) })).
  (PBStatement unloadedAt: (PBAtomPointer segment: (ByteArray withAll: (101 to: 116) asArray) offset: 26) storage: storage) state].
c that: 'a Statement lacking its required fields' signals: PBCorruptionError containing: 'lacks the required fields'
  during: [loadStatement value: { 'id' -> 'x'. 'kind' -> 'k' }].
c that: 'a Statement with its required fields loads'
  is: (loadStatement value: { 'id' -> 'x'. 'kind' -> 'k'. 'subject' -> 's'. 'status' -> 'open'. 'transaction' -> 1. 'sequence' -> 2 }) keys size
  equals: 6.

"Attribution.as_dict."
c that: 'asDictionary of a full record'
  is: ((PBAttribution _unsavedWithState: (PBFrozenDict withAssociations: {
        'agent' -> 'ann'. 'activity' -> 'review'. 'ext' -> 1 })) asDictionary associations asSet)
  equals: { 'agent' -> 'ann'. 'activity' -> 'review' } asSet.
c that: 'an attribution without agent'
  signals: PBCorruptionError containing: 'proto_db.catalog.Attribution at (unsaved): an attribution names its agent'
  during: [(PBAttribution _unsavedWithState: (PBFrozenDict withAssociations: { 'activity' -> 'x' })) asDictionary].
c that: 'an attribution with an empty source'
  signals: PBCorruptionError containing: 'the attribution fields [''source''] are not non-empty text'
  during: [(PBAttribution _unsavedWithState: (PBFrozenDict withAssociations: { 'agent' -> 'a'. 'source' -> '' })) asDictionary].
c that: 'an attribution with a number as agent'
  signals: PBCorruptionError containing: 'the attribution fields [''agent''] are not non-empty text'
  during: [(PBAttribution _unsavedWithState: (PBFrozenDict withAssociations: { 'agent' -> 7 })) asDictionary].

| report |
report := c report.
report = 'failed'
  ifTrue: [report displayNl]
  ifFalse: [('catalog records ok (' , (report copyFrom: 4 to: report size) , ' checks)') displayNl].
