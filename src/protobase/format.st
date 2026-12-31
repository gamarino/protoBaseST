"-- format.st: PBFormat, the format versions and the features of format 5 to 8 --

The storage format versions proto_db 2.0.0rc6 reads and writes (proto_db/storage/format.py, cited by
line below), and the features that raise a record's or a segment's version. protoBaseST reads
versions 2 to 8, writes a segment at the version of the records it holds (4 for format-4 records, 5, 6 or 8
for a record of a later feature: phase 5, Task 5, rc6 ruling R151), and publishes every root at version 7 or
above, standalone (phase 4, Task 17) and in a cluster (Task 19; spec R50, R63), over the highest segment
version the storage wrote:

  PBFormat readableVersions                  #(2 3 4 5 6 7 8)           (READABLE_FORMAT_VERSIONS, :291)
  PBFormat writeVersion                      4                          (WRITE_FORMAT_VERSION, :68): the
                                             version of a segment of format-4 records
  PBFormat rootWriteVersion                  7                          (ROOT_WRITE_VERSION, :93)
  PBFormat rootVersionOver: anArray          the version of a root published over the versions anArray
                                             (the replaced root's, 0 for none; the highest segment
                                             version written): their highest, never below 7
                                             (root_version and next_root_version, :246-262); one-way
  PBFormat featureVersions                   feature name -> version    (FEATURE_VERSIONS, :89)
  PBFormat featuresOfTag: aTag state: aPBFrozenDict hasParents: aBoolean
                                             the features a record uses, a sorted Array of names
                                             (payload_features, :171-205); the read side's. The answer is the
                                             caller's own Array (V-17); the writer (PBAtomEnvelope >>
                                             formatVersion) sends _featuresOfTag:state:hasParents:,
                                             which answers the shared one
  PBFormat featuresOf: anAtom                the same, of an atom's record (its tag, state and parents)
  PBFormat versionOfFeatures: anArray        the version a record of those features is written at
                                             (write_version, :166-168)
  PBFormat evolvedFieldsOf: aTypeName        the fields of a catalog type that make a record of it
                                             semantic_evolution (_EVOLVED_FIELDS; #() for another type)
  PBFormat featureOfTypeAlias: anInteger     the feature of a built-in type of alias 22 to 39
  PBFormat versionOfTypeAlias: anInteger     the version that feature introduced

A catalog record's fields are read from its state as it was written; the reference decides a
record's features from its payload alone, so a version never depends on anything but the bytes."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.

Object subclass: #PBFormat classVariableNames: 'FeatureVersions EvolvedFields RegistryAliases CatalogAliases
  EvolutionAliases ExtensionFields CardinalityFields LegacyCardinalities FeatureTable'.

"=== the versions ============================================================="

PBFormat class >> readableVersions
  ^ #(2 3 4 5 6 7 8).

PBFormat class >> writeVersion
  ^ 4.

"The lowest version of every root record a standalone space publishes (ROOT_WRITE_VERSION, format.py:93):
 the feature preconditions, the mark of the precondition model (R63)."
PBFormat class >> rootWriteVersion
  ^ FeatureVersions at: 'preconditions'.

"The version of a root record published over anArray of versions (format.py:246-262 root_version and
 next_root_version): the version of the root it replaces (0 for none) and the highest segment version its
 writer wrote; their highest, never below rootWriteVersion. A root is never lower than the one it replaces, so
 the upgrade is one-way. Each version must be 0 or readable (PBValidationError): the answer is a version this
 code reads."
PBFormat class >> rootVersionOver: anArray
  | version |
  version := self rootWriteVersion.
  anArray do: [:each |
    (each isInteger and: [each = 0 or: [self readableVersions includes: each]]) ifFalse: [
      ^ PBValidationError signal: 'PBFormat rootVersionOver: ' , each printString , ' is not a readable format version'].
    version := version max: each].
  ^ version.

"A fresh Dictionary: feature name -> the format version that introduced it (FEATURE_VERSIONS)."
PBFormat class >> featureVersions
  ^ FeatureVersions copy.

PBFormat class >> _initializeTables
  FeatureVersions := Dictionary new.
  FeatureVersions at: 'parents' put: 5; at: 'registry' put: 5; at: 'catalog' put: 6;
    at: 'preconditions' put: 7; at: 'semantic_evolution' put: 8.
  "_EVOLVED_FIELDS (format.py:137-149): by type name, the fields that put a record of a catalog
   type in semantic_evolution beside catalog."
  EvolvedFields := Dictionary new.
  EvolvedFields
    at: 'proto_db.catalog.Constraint' put: #('level' 'examples_conforming' 'examples_violating' 'atoms_enforced');
    at: 'proto_db.catalog.Attribute' put: #('unknown_allowed' 'aliases' 'retired' 'storage' 'enumeration'
      'transitions' 'value_type_enforced');
    at: 'proto_db.catalog.Role' put: #('aliases' 'retired' 'storage');
    at: 'proto_db.catalog.Entity' put: #('retired' 'abstract' 'disjoint_with' 'complete' 'key_enforced' 'validity');
    at: 'proto_db.catalog.Relationship' put: #('retired' 'abstract' 'disjoint_with' 'complete' 'key_enforced'
      'identified' 'validity');
    at: 'proto_db.catalog.SemanticCatalog' put: #('enumerations' 'code_enumerations');
    at: 'proto_db.catalog.Module' put: #('enumerations' 'keys_enforced' 'invariants_enforced' 'value_types_enforced');
    at: 'proto_db.catalog.Extension' put: #('value_types_enforced').
  "The constants of the feature rule (S12): a record's features are computed without a mutable-table entry."
  RegistryAliases := PBTypeRegistry registryAliases asSet.
  CatalogAliases := PBTypeRegistry catalogAliases asSet.
  EvolutionAliases := PBTypeRegistry evolutionAliases asSet.
  ExtensionFields := #('abstract' 'disjoint_with' 'complete' 'identified' 'validity').
  CardinalityFields := #('cardinality' 'inverse_cardinality').
  LegacyCardinalities := #('one' 'many' '0..1' '1..*').
  "The 16 answers of featuresOfTag:state:hasParents:, at 1 + the sum of the bits of their names: 'catalog' 1,
   'parents' 2, 'registry' 4, 'semantic_evolution' 8 (_featureBit:)."
  FeatureTable := (0 to: 15) asArray collect: [:mask |
    | names |
    names := #('catalog' 'parents' 'registry' 'semantic_evolution').
    _PBNames sorted: (((1 to: 4) asArray select: [:i | (mask bitAnd: (1 bitShift: i - 1)) > 0])
      collect: [:i | names at: i])].

"The bit of the type feature aName in the index of FeatureTable."
PBFormat class >> _featureBit: aName
  aName = 'catalog' ifTrue: [^ 1].
  aName = 'registry' ifTrue: [^ 4].
  ^ 8.

"The version a record or segment using the features anArray (names of featureVersions) is
 written at: the highest of writeVersion and theirs (format.py write_version)."
PBFormat class >> versionOfFeatures: anArray
  | version |
  version := self writeVersion.
  anArray do: [:name |
    version := version max: (FeatureVersions at: name ifAbsent: [
      ^ PBValidationError signal: 'PBFormat: ' , name printString , ' is not a feature of the format'])].
  ^ version.

"The fields of the catalog type aTypeName that put a record of it in semantic_evolution beside
 catalog, in rc6's order (format.py _EVOLVED_FIELDS, catalog/atoms.py evolved_fields); #() for a type
 that has none."
PBFormat class >> evolvedFieldsOf: aTypeName
  ^ (EvolvedFields at: aTypeName ifAbsent: [#()]) copy.

"=== the feature of a built-in type (_TAG_FEATURES, format.py:97-113) ============"

"The feature of the type of alias anInteger (22 to 39), or nil for another."
PBFormat class >> featureOfTypeAlias: anInteger
  (RegistryAliases includes: anInteger) ifTrue: [^ 'registry'].
  (CatalogAliases includes: anInteger) ifTrue: [^ 'catalog'].
  (EvolutionAliases includes: anInteger) ifTrue: [^ 'semantic_evolution'].
  ^ nil.

"The format version that introduced the feature of the type of alias anInteger, or nil."
PBFormat class >> versionOfTypeAlias: anInteger
  | feature |
  feature := self featureOfTypeAlias: anInteger.
  ^ feature isNil ifTrue: [nil] ifFalse: [FeatureVersions at: feature].

"=== the features of a record (payload_features, format.py:171-205) ==============="

"The features the record of type aTag (an alias Integer or a type name) holding aState (a
 PBFrozenDict) uses, a sorted Array of names; aBoolean says that its envelope has parents. The
 same rules, in the same order, as proto_db: the feature of the type; then, for a catalog type, one
 of its evolved fields, else for an Extension a generalization, identified or validity field in its
 entity map, else for a Role a lineage binding or a bound as a cardinality, else any attribute value
 that is @unknown or @novalue (an attribute value of PBUnknown or PBNoValue, phase 1 task 3).
 The answer is the caller's own Array (decision V-17)."
PBFormat class >> featuresOfTag: aTag state: aState hasParents: aBoolean
  ^ (self _featuresOfTag: aTag state: aState hasParents: aBoolean) copy.

"As featuresOfTag:state:hasParents:, for the engine's writer (PBAtomEnvelope >> formatVersion): the answer is
 a shared constant, one of the 16 Arrays made at load. Read it, never change it, and never hand it out."
PBFormat class >> _featuresOfTag: aTag state: aState hasParents: aBoolean
  | name alias feature mask |
  name := PBTypeRegistry nameOfTagOrNil: aTag.
  alias := name isNil ifTrue: [nil] ifFalse: [PBTypeRegistry aliasOf: name].
  mask := 0.
  alias isNil ifFalse: [
    feature := self featureOfTypeAlias: alias.
    feature isNil ifFalse: [mask := self _featureBit: feature]].
  (aState isKindOf: PBFrozenDict) ifTrue: [
    ((self _type: name holdsEvolvedField: aState)
      or: [(self _extension: name entityStates: aState) or: [
        (self _role: name bindsLineageOrBound: aState) or: [self _holdsAbsence: aState]]])
        ifTrue: [mask := mask bitOr: 8]].
  aBoolean ifTrue: [mask := mask bitOr: 2].
  ^ FeatureTable at: mask + 1.

"Whether aState holds one of the evolved fields of the catalog type aName (nil for a malformed tag)."
PBFormat class >> _type: aName holdsEvolvedField: aState
  | fields |
  aName isNil ifTrue: [^ false].
  fields := EvolvedFields at: aName ifAbsent: [nil].
  fields isNil ifTrue: [^ false].
  1 to: fields size do: [:i | (aState includesKey: (fields at: i)) ifTrue: [^ true]].
  ^ false.

"The features of the record of anAtom: featuresOfTag:state:hasParents: over its tag, its state and
 whether its save writes parents (PBAtom >> _savesParents, the writer's own predicate). The answer is
 the caller's own Array."
PBFormat class >> featuresOf: anAtom
  ^ self featuresOfTag: (PBAtom _tagOf: anAtom) state: anAtom _state hasParents: anAtom _savesParents.

"An Extension whose entity map has a generalization, identified or validity field (format.py :150-152)."
PBFormat class >> _extension: aName entityStates: aState
  | entity |
  aName = 'proto_db.catalog.Extension' ifFalse: [^ false].
  entity := aState at: 'entity' ifAbsent: [nil].
  (entity isKindOf: PBFrozenDict) ifFalse: [^ false].
  1 to: ExtensionFields size do: [:i | (entity includesKey: (ExtensionFields at: i)) ifTrue: [^ true]].
  ^ false.

"A Role whose binding is lineage or whose cardinality or inverse_cardinality is not one of the
 legacy four (format.py :153-159)."
PBFormat class >> _role: aName bindsLineageOrBound: aState
  aName = 'proto_db.catalog.Role' ifFalse: [^ false].
  (aState at: 'binding' ifAbsent: [nil]) = 'lineage' ifTrue: [^ true].
  1 to: CardinalityFields size do: [:i |
    | field |
    field := CardinalityFields at: i.
    (aState includesKey: field)
      ifTrue: [(self _isLegacyCardinality: (aState at: field ifAbsent: [nil])) ifFalse: [^ true]]].
  ^ false.

"Whether aValue is one of the four cardinalities of the format before lineages and bounds."
PBFormat class >> _isLegacyCardinality: aValue
  1 to: LegacyCardinalities size do: [:i | (LegacyCardinalities at: i) = aValue ifTrue: [^ true]].
  ^ false.

"Whether an attribute value of aState is the value kind @unknown or @novalue (format.py _ABSENCE_TAGS,
 :163): they are valid only as the direct value of an attribute, so the top-level values are all that is read."
PBFormat class >> _holdsAbsence: aState
  1 to: aState size do: [:i |
    | each |
    each := aState _valueAt: i.
    (each == PBUnknown default or: [each == PBNoValue default]) ifTrue: [^ true]].
  ^ false.

PBFormat _initializeTables.
