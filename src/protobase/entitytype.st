"protoBaseST: entity types as values (phase 5, Task 14; decision D110 approach B, P5-14 to P5-17, P5-24).

 proto_db v2.0.0rc6 builds a record class for a data type from the catalog (semantic/classes.py data_class) and
 answers a record's type by its class (type(record).__type_name__). protoBaseST builds no class (decision P5-15,
 docs/deviations.md): every entity record is a PBEntityRecord written under its type name (stored records decode
 catalog-free as PBOpaqueAtom, P3-19), and everything about a type is answered by a value of the model,
 PBEntityType, read from one session's verified catalog. A code type and a data type are the same kind of value;
 the only difference is isDeclaredAsData.

  aSession typeNamed: aTypeName     the PBEntityType of a current type of the session's composed catalog, code or
                                    data; PBValidationError with rc6's Schema.entity texts for a name that is no
                                    type, or a retired one
  aSession typeOf: aVersion         the PBEntityType of the type of aVersion's record (a version or a handle read
                                    from the session); a unary #type on the version would shadow a field named
                                    type (PBEntityVersion answers field names, decision P5-24)

  aType name               the type name ('acme.service.Visit')
  aType supertypes         its declared supertypes, an Array of type names (#() for none)
  aType linearization      its C3 linearization in the catalog, itself first (PBComposition linearizationOf:in:)
  aType isDeclaredAsData   whether a data_type statement declares it (its provenance starts with data:<module>)
  aType provenance         the composed entity's provenance: its modules, or data:<module> then statement ids
  aType describe           the session's describe of the type (rc6 SemanticSession.describe), computed when asked
  aType includes: aName    whether aName is the type or one of its subtypes (rc6 is_a: the subtype test)
  aType = other            the same name read from the same verified model

 A PBEntityType is immutable (its one setter runs once, on a fresh instance) and belongs to the verified model it
 was read from (decision P3-18: kept per space under immutable roots), never to the process: two databases that
 declare one name with different shapes answer two different values in one image."
Object subclass: #PBEntityType instanceVariableNames: 'name model session sealed'.

PBEntityType class >> new
  ^ PBUserError signal: 'A PBEntityType is answered by a semantic session: aSession typeNamed: aTypeName'.

"The type aTypeName of aModel (a verified model), read through aSession. The caller has checked the name."
PBEntityType class >> named: aTypeName model: aModel session: aSession
  ^ self basicNew _setName: aTypeName model: aModel session: aSession.

PBEntityType >> _setName: aTypeName model: aModel session: aSession
  "Runs once, on a fresh instance."
  sealed == true ifTrue: [^ PBUserError signal: 'PBEntityType is immutable'].
  sealed := true.
  name := aTypeName.
  model := aModel.
  session := aSession.
  ^ self.

PBEntityType >> name
  ^ name.

PBEntityType >> _entity
  ^ (model at: 'entities') at: name.

PBEntityType >> supertypes
  ^ ((self _entity at: 'supertypes' ifAbsent: [#()]) ifNil: [#()]) asArray copy.

PBEntityType >> linearization
  ^ (PBComposition linearizationOf: name in: model) asArray copy.

PBEntityType >> isDeclaredAsData
  ^ PBStatements isDataDeclared: self _entity.

PBEntityType >> provenance
  ^ ((self _entity at: 'provenance' ifAbsent: [#()]) ifNil: [#()]) asArray copy.

PBEntityType >> describe
  ^ session describe: name.

PBEntityType >> includes: aTypeName
  ^ (aTypeName isString and: [((model at: 'entities') includesKey: aTypeName)])
    and: [(PBComposition subtypesOf: name in: model) includes: aTypeName].

PBEntityType >> _model
  ^ model.

PBEntityType >> = other
  (other isClassObject not and: [other isKindOf: PBEntityType]) ifFalse: [^ false].
  ^ name = other name and: [model == other _model].

PBEntityType >> hash
  ^ name hash.

PBEntityType >> printOn: aStream
  aStream nextPutAll: 'PBEntityType('; nextPutAll: name.
  self isDeclaredAsData ifTrue: [aStream nextPutAll: ', data'].
  aStream nextPut: $).
