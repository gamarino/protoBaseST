"-- entities.st: entity versions, the semantic session's read of a record --

Phase 3 of the rc6 parity programme, Tasks 12a, 12b and 13 (proto_db v2.0.0rc6 semantic/entities.py: Schema :437,
Version, the session reader _ConceptReader :915, evaluate_concept :896, Operations.get :1286, attribute :1293,
navigate :1319, _holding :1340, lineage :1847, version_of :1236, record :1223, handle :1211, _EndIndex :371,
Members :807, _computed_in_kind :2216; semantic/session.py _conversion_reader :286, _converted :300, _notes_of :390,
notes :415, notes_usage :425; catalog/atoms.py notes_value :929, entity_notes :937; semantic/notes.py usage :92;
semantic/kinds.py term_kind :228 and in_kind :238; resolution.py _parents_of :585).

  PBEntityRecord typeName: aName state: aPBFrozenDict parents: aTupleOrNil
      the generic record class of a type this process has no class for (decision P3-19): an unsaved record of the
      type aName (checked as an opaque atom's name), holding aPBFrozenDict, with the persisted parents aTupleOrNil.
      It is what a conversion of a stored record of such a type answers (PBOpaqueAtom >> _pbMigratedWithState:,
      migrations.st) and the record a test builds in memory. It answers typeName, _pbRecordTypeName, at: (nil for a
      field it does not hold), attributeNames and _pbMigratedWithState: (a new record of the same type and persisted
      parents). It is saved as any atom (below). A stored record is never
      one: it decodes as a PBOpaqueAtom (F3, catalog-free decoding), and the session gives both the implicit
      parents of their type (below)
  PBSchema on: aVerifiedModel registry: aRegistry [retiredBy: aDictionary]
      rc6's Schema: the composed catalog of a session, read for its operations. Nothing is indexed when it is
      made; its element questions read one map per type (_PBElementMap), a part of the schema built at the type's
      first question (values phases 1-3, Task 9), and the end index of a many end (endIndexOf:end:) and the
      maintained-key ends a write re-keys (keyedEndsOf:attribute:role:) are parts too (Task 10), rc6's end_index
      and keyed_ends: public since the model is a value (Task 13c, V-26, V-30), their sequences ValueSequences. The
      model it reads is a value too: every map of it a PBValueItemMap, every list a ValueSequence (PBCatalogModel
      valueOf:), so model, entities, element:name:, lookup:name: and intent:name: answer values a caller cannot
      change. The rules a write and a
      commit's check read are parts as well (Task 11, V-27): a type's subtypes, maintained aggregates, single ends
      with an inverse, enforced invariants with each one's operands, and keyed ends of its atom relationships,
      through engine selectors (_subtypesOf:, _aggregatesOf:over:, _singleEndsOf:, _invariantsOf:,
      _operandsOf:at:, _relKeysOf:), which is:a: reads too. A check reads them when its reader's schema is over
      the model object it checks (PBExpressionReader >> _schemaFor:), else computes. A retired
      element is not an element; an alias reads its element's current name;
      moved: answers { current name. storage key } when a record stores the element under another key than the
      name it is read by. retiredBy maps { owner. element name } to the op that retired it (a retire or an
      attribute_to_role migration: rc6's session _retirements); the engine reads it through _retiredBy, and no
      public selector answers it (a shared schema's Dictionary; phase 2 review, Important 2)
    _part: aKey ifAbsent: aBlock
        the part of the schema kept under the String aKey ('<part> <type>[ <name>...]', built by concatenation),
        else aBlock's value, computed outside any compare-and-swap and kept by one compare-and-swap into the
        map current then (values phases 1-3, Task 8, decisions V-7, V-23). A schema of a stored version is shared
        by every session over that version (PBSpaceRegistries, one per verified key), so its parts are too: a
        lost swap keeps the winner's value and answers it, and every caller of one key sees one value. A block
        that signals, or that answers nil, keeps nothing (P2-17); a part is never nil
  PBEntityReader on: aSession
      the entity operations of a semantic session (PBSemanticSession, a snapshot's): never refused when it is
      made; its first read verifies the session's catalog (PBSemanticStore's loading rule, decision P2-2)
    versionAt: aCellName
        the version of the entity aCellName names (rc6's Operations.get): a PBEntityVersion of the cell's record
        converted by the migrations in force (PBMigrations convert:migrations:reader:, the reader rc6's
        _conversion_reader gives: the entity, the composed catalog, whether a cell exists, the entity's notes,
        and the record builder of a catalog type). A cell that does not exist, or that holds no record of a type
        of the catalog, is PBValidationError with rc6's text ('get: ...')
    attribute: aName of: aVersion
        what reading aName of the version answers, in rc6's order: a retired name is refused naming its migration;
        an alias reads its element; an intent resolved through the registry must be one (else rc6's text) and
        answers a PBBoundIntent of the version (decision P3-37; a transaction's session runs it); a role is navigated
        (navigate:from:); a computed
        attribute only the catalog declares (a defined concept or a data-declared one) is evaluated from its
        expression through the session's reader, in its expression's kind (a defined concept that reads itself is
        PBValidationError, rc6's text); anything else is read through the registry with the record's implicit
        parents (PBResolution resolve:in:registry:implicit:): the stored value, the element's default, nil for a
        field with none and for a name nothing defines (a note's name included), a computed attribute evaluated
        (one defined in Python is refused, P3-4). UNKNOWN and NO_VALUE are answered as themselves (D83). A value an
        element's expression declares is given in its kind (a decimal sum over no member is the decimal 0)
    navigate: aRole from: aVersionOrHandle
        rc6's Operations.navigate (Task 12b, decision P3-20): a one end answers the version its stored value
        designates (versionOf:) or nil; a one end bound by lineage (D111, Task 13) the version of the member of the
        lineage of the cell it stores that holds at the session's validAt (now without one), nil when none holds,
        PBValidationError (rc6's text) when two do (PBLineage resolve:reader:schema:at:); a many end its PBMembers,
        at a session date the members whose period holds then (holding:schema:); a name that is no role is
        PBValidationError (rc6's text)
    lineageOf: aHandleOrVersion
        rc6's Operations.lineage (Task 13, D111): every member that precedes or succeeds the entity through the
        links supersede writes, itself included, in the order of their periods (start, by order key), then by cell
        name; each a PBItemMap {entity: its handle, start, end (nil when open), predecessors, successors (Arrays of
        handles)}. A record never superseded is a lineage of one; an entity of a type without a period is
        PBValidationError (rc6's text); a cell a link names that no longer exists is left out
    holding: aMemberType schema: aSchema
        rc6's Operations._holding: the PBPeriods PBMembers keeps a member's record by at the session's validAt (whether
        its period holds then), nil when the session has no date or no type of the members (aMemberType and its
        subtypes) has a period
    versionOf: aStoredValue
        rc6's version_of: a handle's current version (nil for an absent cell), a version-bound reference's bound
        version (isBound, converted without the entity's notes, D82), a record's version (a relationship atom),
        nil for nothing linked; anything else is PBValidationError (rc6's text)
    notes: aHandleOrVersion
        the notes of the entity, name -> value (a PBItemMap, empty for none), read from the root
        __semanticNotes of the version (rc6's catalog/atoms.py entity_notes: a value or an entry that is not a
        Dictionary is PBCorruptionError); a version with no identity is refused (rc6's text)
    notesUsage: aTypeNameOrNil
        { type -> { note name -> number of entities that carry it } }, types and names in code-point order; with a
        type, that type and its subtypes only (a type the catalog does not describe is PBValidationError); the
        notes of a cell that no longer exists, or that holds no record, are not counted
    implicitParentsOf: aRecord
        the registry names the session gives the record after its persisted parents (rc6 resolution.py
        _parents_of): for a record of a type of the catalog, its type name; for a data type's record (D110), its
        type name and then its supertypes; nil for any other value
  PBEntityVersion
      what versionAt: answers: reader, record (the record converted, read as a record of its catalog type: an
      absent attribute reads nil, P3-44), entity (its cell's handle; nil for a
      relationship atom without identity), cell (the cell's name, Task 19), _storedAtom and isBound (a bound version,
      Task 12b), notes, at:, = and hash (the same entity and stored record, P3-39), and its catalog's names as unary
      messages through doesNotUnderstand: (S3-A, P3-27; an intent's name answers a PBBoundIntent, P3-37). It answers
      isPBEntityVersion, as PBSemanticJson reads it.
  PBMembers
      what navigating a many end answers (rc6's Members): the members as versions in the stored collection's
      traversal order (its own comment, below)

Nothing else is cached (decision P3-13): every answer reads the session's verified model (PBSemanticStore's memo,
P3-18), the schema the space keeps for that model's key and the sessions over it share (values phases 1-3, Task 8,
V-23; a pending catalog or statements of the session's own build their own, as P3-50's session did), the migration
items and the snapshot. The implicit parents of a record that is itself reached as a parent of another record are given
too: the session's block is asked for every object node of the walk.

What protoBaseST answers differently (docs/deviations.md): a bound intent runs only through a transaction's session; PBMembers answers
Smalltalk's collection messages, its positions 1-based (P3-21).

PBSemanticSession >> lineageOf: aHandleOrVersion is defined here: the session's lineage, (PBEntityReader on: aSession)
lineageOf:."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/codec'.
Import from: 'protobase/catalog'.
Import from: 'protobase/collections'.
Import from: 'protobase/records'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/resolution'.
Import from: 'protobase/declarations'.
Import from: 'protobase/evaluate'.
Import from: 'protobase/compose'.
Import from: 'protobase/statements'.
Import from: 'protobase/migrations'.
Import from: 'protobase/semsession'.
Import from: 'protobase/validtime'.

PBAtom subclass: #PBEntityRecord instanceVariableNames: 'recordTypeName' classVariableNames: 'RecordTypeNameIndex'.

"The index of recordTypeName, computed once when the module loads (PBAtom _tagOf: reads it)."
PBEntityRecord class >> _recordTypeNameIndex
  ^ RecordTypeNameIndex.

PBEntityRecord class >> _initializeFieldIndexes
  RecordTypeNameIndex isNil ifTrue: [RecordTypeNameIndex := PBEntityRecord allInstVarNames indexOf: 'recordTypeName'].

PBEntityRecord _initializeFieldIndexes.
PBOpaqueAtom subclass: #PBStoredEntityRecord.
Object valueSubclass: #PBSchema instanceVariableNames: 'model registry _retiredBy _closed'
  derivedNames: '_parts'
  classVariableNames: 'NoPairs'.
Object valueSubclass: #_PBElementMap instanceVariableNames: 'members named aliased retired moved'.
Object subclass: #PBEntityReader instanceVariableNames: 'session'.

"The entity reader of a session over a snapshot with another composition in place of the snapshot's (rc6
 rules.composition_operations, Task 22d): the stored records of that version read as the catalog the composition
 describes. What the commit's audit of a transaction (PBMigrations auditTransaction:) evaluates with, through the
 final composition the transaction will commit (phase 5, Task 15)."
PBEntityReader subclass: #PBComposedEntityReader instanceVariableNames: 'fixed'.
Object subclass: #PBEntityVersion instanceVariableNames: 'reader record entity stored bound'.
Error subclass: #PBPeriodRefusal.
PBExpressionReader subclass: #PBEntityConceptReader instanceVariableNames: 'entityReader schema'
  classVariableNames: 'Evaluating'.
PBEntityConceptReader subclass: #PBCompositionReader.

"=== PBEntityRecord =================================================================================="

"A record of a type with no class may carry parents, and may be named as a parent."
PBEntityRecord class >> isParented
  ^ true.

PBEntityRecord class >> typeName: aName state: aPBFrozenDict parents: aTupleOrNil
  | name |
  name := PBTypeRegistry checkOpaqueName: aName.
  ^ (self _unsavedWithState: aPBFrozenDict parents: aTupleOrNil) _setRecordTypeName: name.

PBEntityRecord >> _setRecordTypeName: aString
  "Runs once, on a fresh instance."
  recordTypeName isNil ifFalse: [^ PBUserError signal: 'PBEntityRecord is initialised once'].
  recordTypeName := aString.
  ^ self.

"The record's type name (its class's __type_name__ in rc6)."
PBEntityRecord >> typeName
  ^ recordTypeName.

PBEntityRecord >> tag
  ^ recordTypeName.

PBEntityRecord >> _pbRecordTypeName
  ^ recordTypeName.

"A new unsaved record of the same type, with the receiver's persisted parents, holding aPBFrozenDict (rc6's
 _from_state and _carry)."
PBEntityRecord >> _pbMigratedWithState: aPBFrozenDict
  ^ (PBEntityRecord typeName: recordTypeName state: aPBFrozenDict parents: self _persistedParents)
    _publishStorage: self _storage.

"The value of the field aName, nil for a field the record does not hold."
PBEntityRecord >> at: aName
  ^ self stateAt: aName.

"Whether the record holds the field aName, even as nil (ProtoBase has_defined_attr, as PBObject's)."
PBEntityRecord >> hasDefinedAttr: aName
  (PBAtomEnvelope _nameProblem: aName) isNil ifFalse: [^ false].
  ^ self state includesKey: aName.

"The names of the fields the record holds, sorted."
PBEntityRecord >> attributeNames
  ^ _PBNames sorted: self state keys.

PBEntityRecord >> printOn: aStream
  aStream nextPutAll: 'PBEntityRecord('; nextPutAll: recordTypeName; nextPut: $).

"A record of a type of the catalog is saved as any atom (PBAtom >> _saveInto:, decision P5-4; phase 5, Task 9): its
 envelope's tag is its type name (PBAtom _tagOf: reads recordTypeName), so its bytes are those rc6 writes for a
 record of the type's semantic class (rc6 test_semantic_classes.py)."

"A saved record is read back as a decode of its reference reads it (F3, catalog-free decoding): an opaque atom of its
 type name, the same pointer and storage, never a PBEntityRecord stub (whose type name only a fresh record carries)."
PBEntityRecord >> _pbStubIn: aStorage
  ^ PBOpaqueAtom named: recordTypeName unloadedAt: (self _pointerIn: aStorage) storage: aStorage.

PBEntityRecord >> unloadedCopy
  | ptr |
  ptr := self pointer.
  ptr isNil ifTrue: [^ self].
  ^ PBOpaqueAtom named: recordTypeName unloadedAt: ptr storage: self _storage.

PBEntityRecord >> _decodedTwin
  ^ (self _pbStubIn: self _storage) _decodedTwin.

"=== PBStoredEntityRecord ============================================================================

A stored record of a type of the catalog as an entity version answers it (PBEntityVersion >> record; decision P3-44):
the opaque atom the session read (D59), the same pointer, storage, oid and loaded state, which reads an attribute it
does not hold as nil, as rc6's record (a DBObject of the type's semantic class) reads an undeclared name as None
(test_absent_still_reads_none_without_the_opt_in). It answers hasDefinedAttr: as PBEntityRecord does. Every other
message that needs the type's behaviour stays PBNotSupportedError (PBOpaqueAtom >> doesNotUnderstand:). Decoding
never makes one (F3, catalog-free decoding): an opaque atom keeps D59's refusal of an absent field."

"A PBStoredEntityRecord of anOpaqueAtom: a stub of its pointer and storage holding its loaded state, published as a
 load publishes it (no second load: an opaque atom's record is immutable, so both share it)."
PBStoredEntityRecord class >> of: anOpaqueAtom
  | memo read |
  memo := anOpaqueAtom _loaded.
  read := self named: anOpaqueAtom tag unloadedAt: anOpaqueAtom pointer storage: anOpaqueAtom _storage.
  (memo isKindOf: PBAtomEnvelope)
    ifTrue: [read _publishEnvelope: memo]
    ifFalse: [read _publishOid: anOpaqueAtom oid slots: anOpaqueAtom _slots memo: memo].
  ^ read.

"An attribute the record does not hold reads nil (rc6's record.<undeclared name> is None)."
PBStoredEntityRecord >> _absentField: aName
  ^ nil.

"Whether the record holds the field aName, even as nil (ProtoBase has_defined_attr, as PBObject's)."
PBStoredEntityRecord >> hasDefinedAttr: aName
  (PBAtomEnvelope _nameProblem: aName) isNil ifFalse: [^ false].
  ^ self state includesKey: aName.

PBStoredEntityRecord >> printOn: aStream
  aStream nextPutAll: 'PBStoredEntityRecord('; nextPutAll: self typeName; nextPutAll: ', '; print: self pointer;
    nextPut: $).

"=== _PBElementMap ===================================================================================

 The elements of one type of a schema (values phases 1-3, Task 9, M5, decision V-25): the members (attributes, then
 roles, retired ones included, in the catalog's order), the current element by name, the current name by alias, the
 retired element by name or alias, and by name or alias the element a record stores under another key than it.
 Built by PBSchema >> _computeElements: as a protoST value (Object valueSubclass:, Task 13c fix round 1): the
 members a ValueSequence and the four maps ValueMaps, given to the generated constructor
 members:named:aliased:retired:moved: at birth, so no write reaches one (a value shared by the sessions over a
 schema)."

_PBElementMap >> members
  ^ members.

"The current element aName, nil when there is none."
_PBElementMap >> elementNamed: aName
  ^ named at: aName ifAbsent: [nil].

"The current name of the element that keeps aName as an alias, else aName."
_PBElementMap >> currentName: aName
  (aliased includesKey: aName) ifTrue: [^ aliased at: aName].
  ^ aName.

"The retired element of the name or alias aName, nil when there is none."
_PBElementMap >> retiredNamed: aName
  ^ retired at: aName ifAbsent: [nil].

"The current element of the name or alias aName that a record stores under another key than aName, else nil."
_PBElementMap >> movedNamed: aName
  ^ moved at: aName ifAbsent: [nil].

"Whether aName is the name or an alias of an element of the type, current or retired."
_PBElementMap >> includesName: aName
  ^ (named includesKey: aName) or: [(aliased includesKey: aName) or: [retired includesKey: aName]].

"=== PBSchema (entities.py Schema, :437) ============================================================="

"NoPairs: the empty ValueSequence _aggregatesOf:over: answers for an end with no aggregate, made once when the module
 loads: a value, as every part of the schema is (Task 13c fix round 1)."
PBSchema class >> _initializeConstants
  NoPairs := ValueSequence new.

PBSchema _initializeConstants.

PBSchema class >> on: aVerifiedModel registry: aRegistry
  ^ self on: aVerifiedModel registry: aRegistry retiredBy: Dictionary new.

PBSchema class >> on: aVerifiedModel registry: aRegistry retiredBy: aDictionary
  ^ self on: aVerifiedModel registry: aRegistry retiredBy: aDictionary closed: #().

"closed: the { type. alias } pairs whose rename is complete (rc6 Schema's closed, session.py _closed_aliases): an
 alias a write refuses (writtenName:name:where:)."
PBSchema class >> on: aVerifiedModel registry: aRegistry retiredBy: aDictionary closed: anArray
  ^ self model: aVerifiedModel registry: aRegistry _retiredBy: aDictionary _closed: anArray.

"A schema is a value class (Task 13c fix round 2): its model, registry, retirements and closed aliases are fixed at
 birth and a reflective write into any field (instVarNamed:put:, instVarAt:put:) signals ModificationForbidden.
 initialize keeps the retirements as a ValueMap keyed by ValueSequences and the closed aliases as a ValueSequence of
 pairs, whatever the constructor or a generated update was given. _parts is a derived field: the parts computed on
 first use (_part:ifAbsent:), an Atom over an immutable String -> part map, the one mutable cell of a schema (a
 cross-thread compare-and-swap cell, a C site: the schema is shared across threads), born with each schema, so a
 schema an update answers (withModel:, with_closed: and the others) never shares another schema's parts. The
 retirements, the closed aliases and the parts are underscored fields, so their generated readers are engine
 selectors, as rc6 keeps them private (_retired_by); model and registry are public, as before."
PBSchema >> initialize
  _retiredBy := PBSchema _retiredValue: (_retiredBy isNil ifTrue: [Dictionary new] ifFalse: [_retiredBy]).
  _closed := PBSchema _closedValue: (_closed isNil ifTrue: [#()] ifFalse: [_closed]).
  _parts := Atom on: _PBNameMap empty.

"The closed aliases aCollection ({ type. alias } pairs) as a ValueSequence of ValueSequences."
PBSchema class >> _closedValue: aCollection
  | out |
  out := ValueSequence new.
  aCollection do: [:pair | out := out copyWith: (ValueSequence withAll: pair asArray)].
  ^ out.

"The retirements aMap ({ type. element name } -> op, a Dictionary) as the value a schema keeps: a ValueMap keyed by
 ValueSequences (Task 13c fix round 1: the Dictionary every session over a schema read was a mutable); a ValueMap
 (another schema's _retiredBy) as it is."
PBSchema class >> _retiredValue: aMap
  | out |
  (aMap isClassObject not and: [aMap isKindOf: ValueMap]) ifTrue: [^ aMap].
  out := ValueMap new.
  aMap keysAndValuesDo: [:k :v | out := out withAt: (ValueSequence withAll: k asArray) put: v].
  ^ out.

"The list aValue as a ValueSequence, each Array or OrderedCollection in it (at any depth) a ValueSequence too; any
 other element (a model's map, a String, a tree in its stored form) as it is. The form of a part of the schema."
PBSchema class >> _sequenceValue: aValue
  aValue isClassObject ifTrue: [^ aValue].
  ((aValue isKindOf: Array) or: [(aValue isKindOf: OrderedCollection) or: [aValue isKindOf: ValueSequence]])
    ifFalse: [^ aValue].
  ^ ValueSequence withAll: (aValue asArray collect: [:each | self _sequenceValue: each]).

"aValue, a part about to be kept under aKey, checked to be a value at every depth (Task 13c fix round 3, decision
 V-35: the content of a shared cell is a value, never changed in place): nil, a Boolean, a number, a String or
 Symbol, a Character, a ByteArray, a class, a ValueSequence, ValueMap or ValueSet of values, an instance of a value
 class whose fields are values, or one of protoST's library values of the format (Decimal, CalendarDate, TimeOfDay,
 DateTime, TimeSpan, UUID), which protoST 0.20.1 makes as ordinary objects that no protoBaseST code writes (V-35
 records it). Anything else is PBUserError naming the key: a part that is not a value would be a writable path into
 state every session over the schema reads. _part:ifAbsent: gives it the value form first (PBCatalogModel
 _valueTree:: each Dictionary a PBValueItemMap, each Array or OrderedCollection a ValueSequence, at every depth).
 It does so for a schema over a verified model (a PBValueItemMap, decision V-30), the only schema that is kept and
 shared (PBSemanticSession >> _schema); a schema over a plain model (a pending catalog's) is built for one call of one
 session, never kept, and its parts answer that model's own maps, as they did."
PBSchema class >> _checkPart: aValue key: aKey
  | stack |
  stack := OrderedCollection with: aValue.
  [stack isEmpty] whileFalse: [
    | item |
    item := stack removeLast.
    (item isNil or: [item == true or: [item == false]]) ifFalse: [
      (item isClassObject or: [item isNumber or: [item isString or: [(item isKindOf: Character)
          or: [(item isKindOf: ByteArray) or: [PBSchema _isLibraryValue: item]]]]]) ifFalse: [
        ((item isKindOf: ValueSequence) or: [item isKindOf: ValueSet])
          ifTrue: [item do: [:each | stack addLast: each]]
          ifFalse: [
            (item isKindOf: ValueMap)
              ifTrue: [item keysAndValuesDo: [:k :v | stack addLast: k; addLast: v]]
              ifFalse: [
                item class isValueClass ifFalse: [
                  ^ PBUserError signal: 'A part of the schema (' , aKey printString , ') must be a value, not '
                    , item class name].
                1 to: item class allInstVarNames size do: [:i | stack addLast: (item instVarAt: i)]]]]]].
  ^ aValue.

"Whether anObject is one of protoST's library values of the format (see _checkPart:key:)."
PBSchema class >> _isLibraryValue: anObject
  ^ (anObject isKindOf: Decimal) or: [(anObject isKindOf: CalendarDate) or: [(anObject isKindOf: TimeOfDay)
    or: [(anObject isKindOf: DateTime) or: [(anObject isKindOf: TimeSpan) or: [anObject isKindOf: UUID]]]]].

"The part kept under aKey, else aBlock's value, kept (see the class comment). The block runs outside the swap, so a
 part that reads the catalog never holds anything while it computes; a lost swap re-reads the current map, and
 answers the winner's value when the winner kept this key, else retries its own install over the new map."
PBSchema >> _part: aKey ifAbsent: aBlock
  | current value |
  current := _parts value.
  (current includesKey: aKey) ifTrue: [^ current at: aKey].
  value := aBlock value.
  value isNil ifTrue: [^ nil].
  (model isKindOf: PBValueItemMap) ifTrue: [value := PBSchema _checkPart: (PBCatalogModel _valueTree: value) key: aKey].
  [_parts value: (current _with: aKey value: value) ifCurrent: current] whileFalse: [
    current := _parts value.
    (current includesKey: aKey) ifTrue: [^ current at: aKey]].
  ^ value.

"The name a write by aName writes on aTypeName (rc6 Schema.written_name): the current name of an alias while its
 rename is not complete; PBValidationError for a retired element and for an alias whose rename is complete."
PBSchema >> writtenName: aTypeName name: aName where: aWhere
  | current |
  self checkNotRetired: aTypeName name: aName where: aWhere.
  current := self currentName: aTypeName name: aName.
  current = aName ifTrue: [^ aName].
  ((PBComposition linearizationOf: aTypeName in: model) anySatisfy: [:owner |
      _closed anySatisfy: [:pair | pair first = owner and: [pair last = aName]]]) ifTrue: [
    ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: aName) , ' is an alias of '
      , (PBStatements repr: current) , ' of ' , (PBStatements repr: aTypeName)
      , ', and its rename is complete: an alias is read, never written; write ' , (PBStatements repr: current)].
  ^ current.

PBSchema >> model
  ^ model.

PBSchema >> registry
  ^ registry.

"{ type. name } -> the migration op that retired it (checkNotRetired:name:where:), a ValueMap keyed by ValueSequences
 (a value since Task 13c fix round 1). An engine selector: a schema of a stored version is shared by every session
 over it, so this is the map they all read (rc6's Schema keeps it
 private too, _retired_by; phase 2 review, Important 2). A composed schema of the install audit is made over it."
PBSchema >> _retiredBy
  ^ _retiredBy.

PBSchema >> entities
  ^ model at: 'entities'.

"The composed entity aTypeName, nil when the catalog does not describe it."
PBSchema >> _entity: aTypeName
  (aTypeName isString and: [aTypeName isSymbol not]) ifFalse: [^ nil].
  ^ self entities at: aTypeName ifAbsent: [nil].

"Whether aTypeName is a current type of the catalog (described, and not retired)."
PBSchema >> has: aTypeName
  | entity |
  entity := self _entity: aTypeName.
  ^ entity notNil and: [(PBSchema _isTrue: (entity at: 'retired' ifAbsent: [false])) not].

PBSchema class >> _isTrue: aValue
  ^ aValue == true.

"The attributes and roles of aTypeName, retired ones included, in the catalog's order: the element map's own
 ValueSequence, a value."
PBSchema >> _members: aTypeName
  ^ (self _elementMapOf: aTypeName) members.

"The element map of aTypeName (_PBElementMap), a part of the schema (values phases 1-3, Task 9, M5, decision V-25):
 built once per type the catalog describes. A name that is no type of the catalog has an empty map, not kept, so a
 caller's text never grows the parts of a shared schema. The kept map is found without making the block that
 builds it: a block over a method's arguments costs a mutable-table entry."
PBSchema >> _elementMapOf: aTypeName
  | key kept |
  (aTypeName isString and: [aTypeName isSymbol not]) ifFalse: [^ self _computeElements: aTypeName].
  key := 'elements ' , aTypeName.
  kept := _parts value.
  (kept includesKey: key) ifTrue: [^ kept at: key].
  (self _entity: aTypeName) isNil ifTrue: [^ self _computeElements: aTypeName].
  ^ self _keepElementsOf: aTypeName key: key.

PBSchema >> _keepElementsOf: aTypeName key: aKey
  ^ self _part: aKey ifAbsent: [self _computeElements: aTypeName].

"The element map of aTypeName read from the model. Where several elements answer one name, the first in the
 catalog's order is the one kept, for each of the four questions on its own."
PBSchema >> _computeElements: aTypeName
  | entity members named aliased retired moved |
  entity := self _entity: aTypeName.
  members := entity isNil
    ifTrue: [#()]
    ifFalse: [(entity at: 'attributes' ifAbsent: [#()]) asArray , (entity at: 'roles' ifAbsent: [#()]) asArray].
  named := ValueMap new.
  aliased := ValueMap new.
  retired := ValueMap new.
  moved := ValueMap new.
  1 to: members size do: [:i |
    | element name names |
    element := members at: i.
    name := element at: 'name'.
    names := { name } , (self _aliasesOf: element) asArray.
    (self _isRetired: element)
      ifTrue: [names do: [:each | (retired includesKey: each) ifFalse: [retired := retired withAt: each put: element]]]
      ifFalse: [
        | key |
        (named includesKey: name) ifFalse: [named := named withAt: name put: element].
        (self _aliasesOf: element) do: [:each |
          (aliased includesKey: each) ifFalse: [aliased := aliased withAt: each put: name]].
        key := element at: 'storage' ifAbsent: [name].
        names do: [:each |
          (each ~= key and: [(moved includesKey: each) not]) ifTrue: [moved := moved withAt: each put: element]]]].
  ^ _PBElementMap members: (ValueSequence withAll: members) named: named aliased: aliased retired: retired
    moved: moved.

PBSchema >> _isRetired: anElement
  ^ PBSchema _isTrue: (anElement at: 'retired' ifAbsent: [false]).

PBSchema >> _aliasesOf: anElement
  ^ (anElement at: 'aliases' ifAbsent: [nil]) ifNil: [#()].

"The current element aName of aTypeName, nil when there is none (a retired one included)."
PBSchema >> element: aTypeName name: aName
  ^ (self _elementMapOf: aTypeName) elementNamed: aName.

"The current name of the element aName of aTypeName: aName itself unless it is an alias."
PBSchema >> currentName: aTypeName name: aName
  ^ (self _elementMapOf: aTypeName) currentName: aName.

"The element aName of aTypeName by its current name or an alias, nil when there is none."
PBSchema >> lookup: aTypeName name: aName
  ^ self element: aTypeName name: (self currentName: aTypeName name: aName).

"PBValidationError when aName names a retired element of aTypeName (by its name or an alias), naming the migration
 that retired it (rc6's text, where aWhere is the operation)."
PBSchema >> checkNotRetired: aTypeName name: aName where: aWhere
  | element owner op |
  element := (self _elementMapOf: aTypeName) retiredNamed: aName.
  element isNil ifTrue: [^ self].
  owner := element at: 'inherited_from' ifAbsent: [aTypeName].
  op := _retiredBy at: (ValueSequence with: owner with: (element at: 'name')) ifAbsent: ['retire'].
  ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: aName) , ' of ' , (PBStatements repr: aTypeName)
    , ' is retired (the ' , (PBStatements repr: op) , ' migration of ' , owner , '.' , (element at: 'name')
    , '); a current read or write refuses it, it is not an absent attribute (a snapshot of an earlier version still reads it)'.

"{ current name. storage key } when a record of aTypeName stores the element aName (current name or alias) under
 another key than aName; nil otherwise. A retired name is refused (checkNotRetired:name:where:)."
PBSchema >> moved: aTypeName name: aName
  | element name |
  self checkNotRetired: aTypeName name: aName where: 'read'.
  element := (self _elementMapOf: aTypeName) movedNamed: aName.
  element isNil ifTrue: [^ nil].
  name := element at: 'name'.
  "A new pair at every call: the kept map is shared and never answers a mutable value."
  ^ { name. (element includesKey: 'storage') ifTrue: [element at: 'storage'] ifFalse: [name] }.

"Whether aTypeName is aSupertype or one of its subtypes (rc6 is_a, R280)."
PBSchema >> is: aTypeName a: aSupertype
  | subtypes i n |
  (self has: aSupertype) ifFalse: [^ false].
  "An index loop over the kept Array: includes: on an Array costs a mutable-table entry."
  subtypes := self _subtypesOf: aSupertype.
  i := 1.
  n := subtypes size.
  [i <= n] whileTrue: [
    (subtypes at: i) = aTypeName ifTrue: [^ true].
    i := i + 1].
  ^ false.

"=== the rules of a type, parts of the schema (values phases 1-3, Task 11, M13, M21, M22, decision V-27) ===

 The selectors of this section are engine selectors: each answers the shared part itself, which its readers walk
 and never change, so no public selector answers it. A part is kept only for a type the catalog describes (a
 caller's text never grows a shared schema); any other question is computed as before and not kept. The kept part
 is read before the block that builds it is made (a block over a method's arguments costs a mutable-table entry)."

"The subtypes of aTypeName, itself included (PBComposition subtypesOf:in:, rc6 _subtypes), a ValueSequence: the part
 'subtypes <type>'. A name that is no type of the catalog is refused as subtypesOf:in: refuses it."
PBSchema >> _subtypesOf: aTypeName
  | key kept |
  (self _entity: aTypeName) isNil ifTrue: [^ self _computeSubtypes: aTypeName].
  key := 'subtypes ' , aTypeName.
  kept := _parts value.
  (kept includesKey: key) ifTrue: [^ kept at: key].
  ^ self _keepSubtypes: aTypeName key: key.

PBSchema >> _keepSubtypes: aTypeName key: aKey
  ^ self _part: aKey ifAbsent: [self _computeSubtypes: aTypeName].

PBSchema >> _computeSubtypes: aTypeName
  ^ ValueSequence withAll: (PBComposition subtypesOf: aTypeName in: model) asArray.

"The maintained aggregates of aTypeName over its end anEnd, { name. tree } pairs in the catalog's order (rc6
 aggregates_over), a ValueSequence of ValueSequences. The part 'aggregates <type>' holds them for every end of the type, by end, so that the
 key holds all the answer depends on. An end with none is absent from the part and answers NoPairs: whatever a
 model names as an end is a key of the part, so no value of it can stand for 'no end'. A value that is no String
 is no key to look up: on protoST 0.20.0, the floor, the empty String answers '' = 7 (and = nil, = false) with
 true (STATUS S55, fixed in 0.20.1), so which ends match such a value is decided end by end, stored end first, and
 nothing is kept for it (no write asks one)."
PBSchema >> _aggregatesOf: aTypeName over: anEnd
  | byEnd |
  anEnd isString ifFalse: [^ self _computeAggregates: aTypeName matching: anEnd].
  byEnd := self _aggregatesByEnd: aTypeName.
  (byEnd includesKey: anEnd) ifTrue: [^ byEnd at: anEnd].
  ^ NoPairs.

PBSchema >> _aggregatesByEnd: aTypeName
  | key kept |
  (self _entity: aTypeName) isNil ifTrue: [^ self _computeAggregates: aTypeName].
  key := 'aggregates ' , aTypeName.
  kept := _parts value.
  (kept includesKey: key) ifTrue: [^ kept at: key].
  ^ self _keepAggregates: aTypeName key: key.

PBSchema >> _keepAggregates: aTypeName key: aKey
  ^ self _part: aKey ifAbsent: [self _computeAggregates: aTypeName].

"The pairs over an end that = anEnd, the stored end asked first. A method of its own: the block in the caller
 would cost a mutable-table entry at every question."
PBSchema >> _computeAggregates: aTypeName matching: anEnd
  ^ self _aggregatePairs: ((self _maintainedAggregates: aTypeName) select: [:element |
    (((element at: 'expression') at: 'ast') at: 2) = anEnd]).

"end -> the { name. tree } pairs of the current computed_stored attributes of aTypeName over that end, a ValueMap."
PBSchema >> _computeAggregates: aTypeName
  | elements byEnd |
  elements := self _maintainedAggregates: aTypeName.
  byEnd := ValueMap new.
  1 to: elements size do: [:i |
    | element end |
    element := elements at: i.
    end := ((element at: 'expression') at: 'ast') at: 2.
    byEnd := byEnd withAt: end put: (byEnd at: end ifAbsent: [NoPairs]) , (self _aggregatePairs: { element })].
  ^ byEnd.

"The current computed_stored attributes of aTypeName, in the catalog's order."
PBSchema >> _maintainedAggregates: aTypeName
  ^ (self _members: aTypeName) select: [:element |
    (self _isRetired: element) not and: [(element at: 'kind' ifAbsent: [nil]) = 'computed_stored']].

"The { name. tree } pair of each of aElements."
PBSchema >> _aggregatePairs: aElements
  ^ ValueSequence withAll: (aElements asArray collect: [:element |
    ValueSequence with: (element at: 'name') with: ((element at: 'expression') at: 'ast')]).

"The one ends of aTypeName that have an inverse, its elements in the catalog's order (rc6 single_ends), a ValueSequence:
 the part 'singleEnds <type>'."
PBSchema >> _singleEndsOf: aTypeName
  | key kept |
  (self _entity: aTypeName) isNil ifTrue: [^ self _computeSingleEnds: aTypeName].
  key := 'singleEnds ' , aTypeName.
  kept := _parts value.
  (kept includesKey: key) ifTrue: [^ kept at: key].
  ^ self _keepSingleEnds: aTypeName key: key.

PBSchema >> _keepSingleEnds: aTypeName key: aKey
  ^ self _part: aKey ifAbsent: [self _computeSingleEnds: aTypeName].

PBSchema >> _computeSingleEnds: aTypeName
  ^ (self _members: aTypeName) select: [:element |
    (self _isRetired: element) not and: [(element includesKey: 'target')
      and: [(PBEntityReader isSingleEnd: element) and: [(element at: 'inverse' ifAbsent: [nil]) notNil]]]].

"The enforced invariants of aTypeName (PBConstraints enforcedInvariants:), a ValueSequence: the part
 'invariants <type>'. A name that is no type of the catalog has none."
PBSchema >> _invariantsOf: aTypeName
  | key kept |
  (self _entity: aTypeName) isNil ifTrue: [^ NoPairs].
  key := 'invariants ' , aTypeName.
  kept := _parts value.
  (kept includesKey: key) ifTrue: [^ kept at: key].
  ^ self _keepInvariantsOf: aTypeName key: key.

PBSchema >> _keepInvariantsOf: aTypeName key: aKey
  ^ self _part: aKey ifAbsent: [PBSchema _sequenceValue: (PBConstraints enforcedInvariants: (self _entity: aTypeName))].

"The stored keys the invariant at aPosition of _invariantsOf: aTypeName reads (PBMigrations operandsOf:tree:), a
 ValueSequence: the part 'operands <type> <position>'. The position names the invariant: a value, not an identity, and the
 list it indexes is itself a part of this schema. Kept only for a type the catalog describes, as every part reader
 of this section (V-27): for any other name the answer is computed and nothing is kept, so a caller's text never
 grows a shared schema."
PBSchema >> _operandsOf: aTypeName at: aPosition
  | key kept |
  (self _entity: aTypeName) isNil ifTrue: [^ self _computeOperandsOf: aTypeName at: aPosition].
  key := 'operands ' , aTypeName , ' ' , aPosition printString.
  kept := _parts value.
  (kept includesKey: key) ifTrue: [^ kept at: key].
  ^ self _keepOperandsOf: aTypeName at: aPosition key: key.

PBSchema >> _keepOperandsOf: aTypeName at: aPosition key: aKey
  ^ self _part: aKey ifAbsent: [self _computeOperandsOf: aTypeName at: aPosition].

PBSchema >> _computeOperandsOf: aTypeName at: aPosition
  ^ PBSchema _sequenceValue: (PBMigrations operandsOf: (self _entity: aTypeName)
    tree: ((((self _invariantsOf: aTypeName) at: aPosition) at: 'expression') at: 'ast')) asArray.

"The keyed ends of the entity type aTypeName ({ element. relationship. key } triples, PBConstraints
 keyedEnds:type:), a ValueSequence of ValueSequences: the part 'relKeys <type>'."
PBSchema >> _relKeysOf: aTypeName
  | key kept |
  (self _entity: aTypeName) isNil ifTrue: [^ PBSchema _sequenceValue: (PBConstraints keyedEnds: model type: aTypeName)].
  key := 'relKeys ' , aTypeName.
  kept := _parts value.
  (kept includesKey: key) ifTrue: [^ kept at: key].
  ^ self _keepRelKeysOf: aTypeName key: key.

PBSchema >> _keepRelKeysOf: aTypeName key: aKey
  ^ self _part: aKey ifAbsent: [PBSchema _sequenceValue: (PBConstraints keyedEnds: model type: aTypeName)].

"=== the many ends, parts of the schema (values phases 1-3, Task 10, M3, M4, decision V-26) ==="

"The end index of the many end anEnd of anOwner (PBEndIndex, entitywrites.st; rc6 Schema.end_index), a part of the
 schema: built once per (owner, end), the part 'end <owner> <end>'. Its fields read the schema alone, so every
 session over the schema reads one value. Public, as rc6's end_index (Task 13c, V-26 and V-30): the shared part
 has no writer, and its sequences (indexes, key) are ValueSequences, so a caller's write into them signals
 ModificationForbidden and reaches no other session. An end that is no current element of anOwner is built and
 not kept, and refuses as before (a caller's text never grows a shared schema), as is a name the part key could
 not tell apart (_isPartName:). The kept part is found without making the block that builds it: a block over a
 method's arguments costs a mutable-table entry."
PBSchema >> endIndexOf: anOwner end: anEnd
  | element key kept |
  element := self element: anOwner name: anEnd.
  (element isNil or: [(self _isPartName: anOwner) not or: [(self _isPartName: anEnd) not]]) ifTrue: [
    ^ PBEndIndex schema: self owner: anOwner end: anEnd element: element].
  key := 'end ' , anOwner , ' ' , anEnd.
  kept := _parts value.
  (kept includesKey: key) ifTrue: [^ kept at: key].
  ^ self _keepEndIndexOf: anOwner end: anEnd element: element key: key.

PBSchema >> _keepEndIndexOf: anOwner end: anEnd element: anElement key: aKey
  ^ self _part: aKey ifAbsent: [PBEndIndex schema: self owner: anOwner end: anEnd element: anElement].

"The maintained-key ends (PBEndIndex) whose key reads the attribute anAttributeOrNil of an entity of aTypeName (the
 key's target), or whose key goes through the role aRoleOrNil of a member of aTypeName (rc6 Schema.keyed_ends,
 kept as rc6's _keyed): the current many ends of the current types of the catalog, in its order. A part of the
 schema, 'keyed <type> <attribute|-> <role|->', built once for a type the catalog describes and names of its
 elements (or nil); any other question is computed and not kept. Public, as rc6's keyed_ends (Task 13c, V-26 and
 V-30): the answer is a ValueSequence of end indexes, a value every session over the schema reads."
PBSchema >> keyedEndsOf: aTypeName attribute: anAttributeOrNil role: aRoleOrNil
  | map key kept |
  ((self _entity: aTypeName) isNil or: [(self _isPartName: aTypeName) not]) ifTrue: [
    ^ self _computeKeyedEnds: aTypeName attribute: anAttributeOrNil role: aRoleOrNil].
  map := self _elementMapOf: aTypeName.
  ((self _isKeyedName: anAttributeOrNil in: map) and: [self _isKeyedName: aRoleOrNil in: map]) ifFalse: [
    ^ self _computeKeyedEnds: aTypeName attribute: anAttributeOrNil role: aRoleOrNil].
  key := 'keyed ' , aTypeName , ' ' , (anAttributeOrNil isNil ifTrue: ['-'] ifFalse: [anAttributeOrNil]) , ' '
    , (aRoleOrNil isNil ifTrue: ['-'] ifFalse: [aRoleOrNil]).
  kept := _parts value.
  (kept includesKey: key) ifTrue: [^ kept at: key].
  ^ self _keepKeyedEnds: aTypeName attribute: anAttributeOrNil role: aRoleOrNil key: key.

PBSchema >> _keepKeyedEnds: aTypeName attribute: anAttributeOrNil role: aRoleOrNil key: aKey
  ^ self _part: aKey ifAbsent: [self _computeKeyedEnds: aTypeName attribute: anAttributeOrNil role: aRoleOrNil].

PBSchema >> _computeKeyedEnds: aTypeName attribute: anAttributeOrNil role: aRoleOrNil
  | out |
  out := OrderedCollection new.
  (PBCatalogModel _keysOf: self entities) do: [:ownerName |
    (self has: ownerName) ifTrue: [
      (self _members: ownerName) do: [:element |
        ((self _isRetired: element) not and: [(element includesKey: 'target')
            and: [(PBEntityReader isSingleEnd: element) not]]) ifTrue: [| info |
          info := self endIndexOf: ownerName end: (element at: 'name').
          (info refusal isNil and: [info key notNil]) ifTrue: [
            ((anAttributeOrNil notNil and: [(info key at: 2) = anAttributeOrNil
                and: [self is: aTypeName a: (info key at: 5)]])
              or: [aRoleOrNil notNil and: [(info key at: 1) = aRoleOrNil and: [self is: aTypeName a: info memberType]]])
              ifTrue: [out addLast: info]]]]]].
  ^ ValueSequence withAll: out.

"Whether aName can be one word of a part key: a String (not a long Symbol, whose repr differs from its String's),
 neither '-' (the key's nil) nor holding a space (the key's separator), so that the key tells its words apart."
PBSchema >> _isPartName: aName
  | i n |
  (aName isString and: [aName isSymbol not]) ifFalse: [^ false].
  aName = '-' ifTrue: [^ false].
  i := 1.
  n := aName size.
  [i <= n] whileTrue: [
    (aName at: i) = $  ifTrue: [^ false].
    i := i + 1].
  ^ true.

"Whether aNameOrNil may key a keyed-ends part of a type whose element map is aMap: nil, or a part name that names
 an element of the type."
PBSchema >> _isKeyedName: aNameOrNil in: aMap
  aNameOrNil isNil ifTrue: [^ true].
  ^ (self _isPartName: aNameOrNil) and: [aMap includesName: aNameOrNil].

"Whether aName is a name of aTypeName's catalog an entity version answers as a message (S3-A, P3-9, P3-27): an
 attribute's or a role's name or alias, a retired one included (its read is refused as rc6 refuses it), or an
 intent's name; never a name that starts with '_'."
PBSchema >> answers: aTypeName name: aName
  | entity |
  (aName isEmpty or: [aName first = $_]) ifTrue: [^ false].
  ((self _members: aTypeName) anySatisfy: [:each |
    (each at: 'name') = aName or: [(self _aliasesOf: each) includes: aName]]) ifTrue: [^ true].
  entity := self _entity: aTypeName.
  entity isNil ifTrue: [^ false].
  ^ (entity at: 'intents' ifAbsent: [#()]) anySatisfy: [:each | (each at: 'name') = aName].

"The composed intent aName of aTypeName, or nil."
PBSchema >> intent: aTypeName name: aName
  | entity |
  entity := self _entity: aTypeName.
  entity isNil ifTrue: [^ nil].
  ^ (entity at: 'intents' ifAbsent: [#()]) detect: [:each | (each at: 'name') = aName] ifNone: [nil].

"The kind of the value of the computed attribute (or aggregate, or defined concept) aName of aTypeName: the kind of
 its expression, or nil (computed_kind, :581)."
PBSchema >> computedKind: aTypeName name: aName
  | element |
  element := self element: aTypeName name: aName.
  (element isNil or: [(element includesKey: 'expression') not]) ifTrue: [^ nil].
  ^ self termKind: ((element at: 'expression') at: 'ast') type: aTypeName.

"The attribute names of aTypeName whose evaluation is their stored value in every subtype (Schema.plannable, :645):
 fields without a catalogued default and maintained aggregates, none a migration renamed or moved (an alias, or a
 storage key that is not its name)."
PBSchema >> plannable: aTypeName
  | names |
  names := nil.
  (PBComposition subtypesOf: aTypeName in: model) do: [:sub |
    | here |
    here := Set new.
    ((self _members: sub) reject: [:e | self _isRetired: e]) do: [:e |
      | kind |
      kind := (e includesKey: 'target') ifTrue: ['role'] ifFalse: [e at: 'kind' ifAbsent: ['field']].
      (((e at: 'kind' ifAbsent: [nil]) = 'computed_stored' or: [kind = 'field' and: [(e includesKey: 'default') not]])
          and: [(self _aliasesOf: e) isEmpty and: [(e at: 'storage' ifAbsent: [e at: 'name']) = (e at: 'name')]])
        ifTrue: [here add: (e at: 'name')]].
    names := names isNil ifTrue: [here] ifFalse: [names select: [:n | here includes: n]]].
  ^ names ifNil: [Set new].

"=== the kind of a term (kinds.py term_kind :228, _Kinds :74 without strictness) ===================="

"The kind of the term aNode evaluated on an entity of aTypeName ('int', 'decimal', 'bool' or another value kind
 of the catalog), nil when the catalog does not say. Never refuses: the failures rc6's term_kind reads as None
 (TypeError, KeyError, IndexError, AttributeError) answer nil, any other passes (finding 12a M7)."
PBSchema >> termKind: aNode type: aTypeName
  ^ [self _kindOf: aNode type: aTypeName active: OrderedCollection new]
    on: Error do: [:e | (PBSchema _isShapeFailure: e) ifFalse: [e pass]. e return: nil].

"Whether anError is one of the failures rc6's kinds.py reads as 'the catalog does not say' (TypeError, KeyError,
 IndexError, AttributeError): a message not understood, a missing key, an index out of range, or the class Error
 itself, which protoST's primitives signal for an argument of the wrong type."
PBSchema class >> _isShapeFailure: anError
  ^ anError class == Error or: [(anError isKindOf: MessageNotUnderstood) or: [(anError isKindOf: KeyNotFound)
    or: [anError isKindOf: SubscriptOutOfBounds]]].

"kinds.py period_refusal (:218): the refusal, a message with its repair, of the operator valid_at (D109) in the term
 aNode over records of aTypeName: on records whose type declares no period, or at an instant of another kind than
 the period's; nil when there is none or the catalog does not say. Static: nothing is read."
PBSchema >> periodRefusal: aNode type: aTypeName
  ^ [self _kindOf: aNode type: aTypeName active: OrderedCollection new periods: true. nil]
    on: Error do: [:e |
      (e isKindOf: PBPeriodRefusal) ifTrue: [e return: e messageText].
      (PBSchema _isShapeFailure: e) ifFalse: [e pass].
      e return: nil].

"What to write instead of a valid_at on records without a period (kinds.py _PERIOD_REPAIR)."
PBSchema class >> periodRepair
  ^ 'apply ''valid_at'' to the records of a type that declares a period (__validity__ = Validity(...)), or leave it out'.

"The name a refusal gives the kind aKind (kinds.py _shown): its rank's (a str is a text), a float by its own name."
PBSchema class >> shownKind: aKind
  | ranks |
  aKind = 'float' ifTrue: [^ 'float'].
  ranks := Dictionary new.
  #(#('int' 'number') #('decimal' 'number') #('bool' 'boolean') #('str' 'text') #('bytes' 'bytes') #('date' 'date')
    #('time' 'time') #('datetime' 'datetime') #('timedelta' 'duration') #('uuid' 'uuid'))
    do: [:pair | ranks at: pair first put: pair last].
  ^ ranks at: aKind ifAbsent: [aKind].

PBSchema >> _stepElement: aTypeName step: aStep
  | entity |
  entity := aTypeName isNil ifTrue: [nil] ifFalse: [self _entity: aTypeName].
  (entity isNil or: [(aStep isString and: [aStep isSymbol not]) not]) ifTrue: [^ nil].
  ^ ((entity at: 'attributes' ifAbsent: [#()]) asArray , (entity at: 'roles' ifAbsent: [#()]) asArray)
    detect: [:each | (each at: 'name' ifAbsent: [nil]) = aStep] ifNone: [nil].

PBSchema >> _elementKind: aTypeName element: anElement active: anActive
  ^ self _elementKind: aTypeName element: anElement active: anActive periods: false.

PBSchema >> _elementKind: aTypeName element: anElement active: anActive periods: isPeriods
  | key answer |
  (anElement includesKey: 'expression') ifTrue: [
    key := { aTypeName. anElement at: 'name' }.
    (anActive includes: key) ifTrue: [^ nil].
    anActive addLast: key.
    [answer := self _kindOf: ((anElement at: 'expression') at: 'ast') type: aTypeName active: anActive periods: isPeriods]
      ensure: [anActive remove: key].
    ^ answer].
  (anElement includesKey: 'target') ifTrue: [^ nil].
  ^ anElement at: 'value_type' ifAbsent: [nil].

"A node of an expression tree as an Array: a catalog's tree is made of PBFrozenLists (Task 12b), a parsed one of
 Arrays. Any other value as it is."
PBSchema class >> _plainNode: aNode
  ^ (aNode isClassObject not and: [aNode isKindOf: PBFrozenList]) ifTrue: [aNode asArray] ifFalse: [aNode].

PBSchema >> _membersType: anOverTerm type: aTypeName
  | anOver steps typeName |
  anOver := PBSchema _plainNode: anOverTerm.
  steps := (anOver isString and: [anOver isSymbol not])
    ifTrue: [{ anOver }]
    ifFalse: [((anOver isKindOf: Array) and: [anOver size >= 2 and: [(anOver at: 1) = 'via'
        and: [(PBSchema _plainNode: (anOver at: 2)) = #('self')]]])
      ifTrue: [anOver copyFrom: 3 to: anOver size]
      ifFalse: [nil]].
  steps isNil ifTrue: [^ nil].
  typeName := aTypeName.
  steps do: [:step |
    | element |
    element := self _stepElement: typeName step: step.
    (element isNil or: [(self _entity: (element at: 'target' ifAbsent: [nil])) isNil]) ifTrue: [^ nil].
    typeName := element at: 'target'].
  ^ typeName.

PBSchema >> _kindOf: aTerm type: aTypeName active: anActive
  ^ self _kindOf: aTerm type: aTypeName active: anActive periods: false.

"_Kinds.of without strictness; with isPeriods, every operand is walked as rc6's _Kinds walks it, and a valid_at on
 records whose type declares no period, or at an instant of another kind, signals PBPeriodRefusal (rc6's texts,
 _IllKinded with its repair)."
PBSchema >> _kindOf: aTerm type: aTypeName active: anActive periods: isPeriods
  | aNode op args walk |
  aNode := PBSchema _plainNode: aTerm.
  ((aNode isKindOf: Array) and: [aNode notEmpty and: [(aNode at: 1) isString]]) ifFalse: [^ nil].
  op := aNode at: 1.
  args := aNode allButFirst.
  op = 'const' ifTrue: [^ args isEmpty ifTrue: [nil] ifFalse: [PBKinds kindOf: args first]].
  op = 'attr' ifTrue: [
    | typeName element |
    args isEmpty ifTrue: [^ nil].
    typeName := aTypeName.
    1 to: args size - 1 do: [:i |
      element := self _stepElement: typeName step: (args at: i).
      (element isNil or: [(self _entity: (element at: 'target' ifAbsent: [nil])) isNil]) ifTrue: [^ nil].
      typeName := element at: 'target'].
    element := self _stepElement: typeName step: args last.
    ^ element isNil ifTrue: [nil] ifFalse: [self _elementKind: typeName element: element active: anActive periods: isPeriods]].
  (#('+' '-' '*' '/') includes: op) ifTrue: [
    | kinds |
    kinds := args collect: [:arg |
      | kind |
      kind := self _kindOf: arg type: aTypeName active: anActive periods: isPeriods.
      (kind notNil and: [(#('int' 'decimal') includes: kind) not]) ifTrue: [nil] ifFalse: [kind]].
    op = '/' ifTrue: [^ 'decimal'].
    (kinds includes: nil) ifTrue: [^ nil].
    ^ (kinds allSatisfy: [:kind | kind = 'int']) ifTrue: ['int'] ifFalse: ['decimal']].
  walk := [:anArgs :aType | isPeriods ifTrue: [anArgs do: [:arg | self _kindOf: arg type: aType active: anActive periods: true]]].
  op = 'valid_at' ifTrue: [
    | instant period |
    instant := (isPeriods and: [args notEmpty]) ifTrue: [self _kindOf: args first type: aTypeName active: anActive periods: true] ifFalse: [nil].
    (isPeriods and: [aTypeName notNil and: [(self _entity: aTypeName) notNil]]) ifTrue: [
      period := (self _entity: aTypeName) at: 'validity' ifAbsent: [nil].
      (PBCatalogModel _isFalsy: period) ifTrue: [
        ^ PBPeriodRefusal signal: 'operator ''valid_at'' reads the period of the record, and '
          , (PBStatements repr: aTypeName) , ' has no period: ' , PBSchema periodRepair].
      (instant notNil and: [instant ~= (period at: 'kind')]) ifTrue: [
        ^ PBPeriodRefusal signal: 'operator ''valid_at'' reads the period of ' , (PBStatements repr: aTypeName)
          , ', which is of ' , (period at: 'kind') , 's, at a ' , (PBSchema shownKind: instant) , ': give the instant as a '
          , (period at: 'kind')]].
    ^ 'bool'].
  (#('==' '!=' '<' '<=' '>' '>=' 'and' 'or' 'not' 'is_missing' 'is_unknown' 'has_no_value' 'in') includes: op)
    ifTrue: [walk value: args value: aTypeName. ^ 'bool'].
  ((#('sum' 'count' 'min' 'max' 'avg') includes: op) and: [args notEmpty]) ifTrue: [
    | members term |
    members := self _membersType: args first type: aTypeName.
    op = 'count' ifTrue: [walk value: args allButFirst value: members. ^ 'int'].
    term := args size > 1 ifTrue: [self _kindOf: (args at: 2) type: members active: anActive periods: isPeriods] ifFalse: [nil].
    walk value: (args size > 2 ifTrue: [args copyFrom: 3 to: args size] ifFalse: [#()]) value: members.
    (op = 'sum' or: [op = 'avg']) ifTrue: [
      (term notNil and: [(#('int' 'decimal') includes: term) not]) ifTrue: [term := nil].
      ^ op = 'avg' ifTrue: ['decimal'] ifFalse: [term]].
    ^ term].
  ^ nil.

"=== PBEntityReader ================================================================================="

PBEntityReader class >> new
  ^ PBUserError signal: 'An entity reader is made with PBEntityReader on: aSemanticSession'.

PBEntityReader class >> on: aSession
  (aSession isClassObject not and: [aSession isKindOf: PBSemanticSession]) ifFalse: [
    ^ PBValidationError signal: 'PBEntityReader on: needs a PBSemanticSession, not ' , aSession printString].
  ^ self basicNew _setSession: aSession.

PBEntityReader >> _setSession: aSession
  "Runs once, on a fresh instance."
  session isNil ifFalse: [^ PBUserError signal: 'PBEntityReader is immutable'].
  session := aSession.
  ^ self.

PBEntityReader >> session
  ^ session.

"aBlock's value as one read of the session (PBSemanticSession >> _reading:, decision P5-32)."
PBEntityReader >> _reading: aBlock
  ^ session _reading: aBlock.

PBEntityReader >> snapshot
  ^ session snapshot.

PBEntityReader >> printOn: aStream
  aStream nextPutAll: 'PBEntityReader('; print: session snapshot; nextPut: $).

"The session's schema: its verified model, the snapshot's registry and the elements its migrations retired (rc6's
 _retirements: a retire, or the field an attribute_to_role replaced, by the element's name where it was declared).
 For a session that reads the stored catalog, the one schema of its verified key, shared by every session over it
 (PBSemanticSession >> _schema; values phases 1-3, Task 8)."
PBEntityReader >> schema
  ^ session _schema.

"The schema of aSession's records read as aModel describes them: aModel, the snapshot's registry, and the retirements
 and closed aliases of aSession's migrations over aVerifiedModel, the session's verified model (rc6 Schema(model,
 session._closed_aliases(), session._retirements())). The one fresh build: PBSemanticSession >> _schema and
 PBComposedEntityReader on:model: call it. The models are given, never read here, so a session that already holds
 its verified entry does not check its transaction again (values phases 1-3, Task 8 fix round 1, as the per-session
 memo answered before Task 8). The registry is read first, then the migration items, once."
PBEntityReader class >> schemaOf: aSession model: aModel verified: aVerifiedModel
  | registry verified items |
  registry := aSession snapshot registry.
  verified := aVerifiedModel.
  items := aSession _migrationItems.
  ^ PBSchema on: aModel registry: registry
    retiredBy: (self retirements: verified items: items)
    closed: (self closedAliases: verified items: items).

"rc6 session._retirements: { type. name } -> op of every element a migration retired (a retire, or the field an
 attribute_to_role replaced), by the element's name where it was declared."
PBEntityReader class >> retirements: aModel items: aMigrationItems
  | retired |
  retired := Dictionary new.
  aMigrationItems do: [:item |
    | value op from |
    value := item at: 'value'.
    op := value at: 'op'.
    from := value at: 'from' ifAbsent: [nil].
    ((#('retire' 'attribute_to_role') includes: op) and: [from notNil and: [from includesKey: 'name']]) ifTrue: [
      retired at: { PBMigrations subjectType: (item at: 'subject') in: (aModel at: 'entities'). from at: 'name' } put: op]].
  ^ retired.

"rc6 session._closed_aliases: the { type. alias } pairs whose rename is complete (an alias written no more, D78)."
PBEntityReader class >> closedAliases: aModel items: aMigrationItems
  ^ ((aMigrationItems select: [:item | ((item at: 'value') at: 'op') = 'rename'
      and: [((item at: 'value') at: 'state') = 'complete']])
    collect: [:item | { PBMigrations subjectType: (item at: 'subject') in: (aModel at: 'entities').
      ((item at: 'value') at: 'from') at: 'name' }]) asArray.

"The registry names the session gives aRecord after its persisted parents, or nil (see the class comment)."
PBEntityReader >> implicitParentsOf: aRecord
  ^ self implicitParentsOf: aRecord in: self schema.

PBEntityReader >> implicitParentsOf: aRecord in: aSchema
  | typeName entity |
  typeName := PBMigrations typeNameOf: aRecord.
  typeName isNil ifTrue: [^ nil].
  entity := aSchema _entity: typeName.
  entity isNil ifTrue: [^ nil].
  (PBStatements isDataDeclared: entity) ifTrue: [
    ^ { typeName } , (entity at: 'supertypes' ifAbsent: [#()]) asArray].
  ^ { typeName }.

"What PBResolution resolve:in:registry:implicit: reads with over aSchema: the implicit parents of a record and
 the cells of the session's snapshot (a PBReadContext; a computed value's path through a role reads them,
 decision P3-20)."
PBEntityReader >> implicitBlock: aSchema
  ^ self implicitBlock: aSchema periods: nil.

"The same read context under aPeriodsOrNil, the periods of the query the read runs in (plan Task 14a fix round 1),
 with aSchema as its migrated-names hook (rc6's session reads under resolution.reading_migrated(schema.python_read):
 a computed value a module defines reads a name a migration moved under its storage key; plan Task 22)."
PBEntityReader >> implicitBlock: aSchema periods: aPeriodsOrNil
  ^ self implicitBlock: aSchema periods: aPeriodsOrNil migrated: aSchema.

"The same read context with aSchemaOrNil as its migrated-names hook (nil: none, as a module method's body reads in
 rc6, PBEntityVersion >> _methodView)."
PBEntityReader >> implicitBlock: aSchema periods: aPeriodsOrNil migrated: aSchemaOrNil
  ^ PBReadContext implicit: [:aNode | self implicitParentsOf: aNode in: aSchema] source: session snapshot
    periods: aPeriodsOrNil migrated: aSchemaOrNil.

"The implicit-parents block of a record read with no catalog (a record built in memory under a registry): its type
 name, rc6's implicit parent of a semantic class's instance."
PBEntityReader class >> codeImplicitBlock
  ^ [:aNode | | typeName | typeName := PBMigrations typeNameOf: aNode. typeName isNil ifTrue: [nil] ifFalse: [{ typeName }]].

"What reading aName of aRecord answers under aRegistry with no session (rc6's record.name under using(registry)):
 the registry resolution with the record's type name as its implicit parent; nil for a miss."
PBEntityReader class >> read: aName of: aRecord registry: aRegistry
  ^ (PBResolution resolve: aName in: aRecord registry: aRegistry implicit: self codeImplicitBlock) value.

"--- get (:1286), record (:1223), conversion (session.py _converted :300) ---"

PBEntityReader >> versionAt: aCellName
  ^ self _reading: [
  | schema handle record |
  schema := self schema.
  handle := PBMutableObject name: aCellName.
  record := self _record: handle where: 'get' schema: schema.
  ^ PBEntityVersion reader: self record: (self convert: record entity: handle schema: schema) entity: handle
    stored: nil bound: false.]

"The stored record of the entity aHandle, checked to be a record of a type of the catalog."
PBEntityReader >> _record: aHandle where: aWhere schema: aSchema
  | record typeName |
  record := session snapshot getMutable: aHandle name.
  record isNil ifTrue: [
    ^ PBValidationError signal: aWhere , ': the cell ' , (PBStatements repr: aHandle name) , ' does not exist'].
  typeName := PBMigrations typeNameOf: record.
  (aSchema has: typeName) ifFalse: [
    ^ PBValidationError signal: aWhere , ': the cell ' , (PBStatements repr: aHandle name)
      , ' holds no entity of the semantic catalog (' , (self _pyTypeName: record) , ')'].
  ^ record.

PBEntityReader >> _pyTypeName: aValue
  (aValue isClassObject not and: [(aValue isKindOf: PBEntityRecord) or: [aValue isKindOf: PBOpaqueAtom]])
    ifTrue: [^ self class _lastSegment: aValue typeName].
  ^ PBRegistryRoots _pyTypeName: aValue.

"The text of aName after its last '.' (the whole name when it has none): the class name rc6 shows for a record of a
 type (type(record).__name__). protoST's String has no copyAfterLast: (phase 5, Task 17: the refusal of a record of
 a retired type raised doesNotUnderstand: instead of rc6's text)."
PBEntityReader class >> _lastSegment: aName
  | i |
  i := aName size.
  [i > 0 and: [(aName at: i) ~= $.]] whileTrue: [i := i - 1].
  ^ aName copyFrom: i + 1 to: aName size.

"aRecord as the migrations of its type describe it (session.py _converted): aRecord itself when none applies.
 aHandle is its identity (nil: not known); with a handle the conversion reads the entity's notes."
PBEntityReader >> convert: aRecord entity: aHandleOrNil schema: aSchema
  ^ self convert: aRecord entity: aHandleOrNil schema: aSchema notes: true.

"As convert:entity:schema:, the entity's notes read only when readNotes is true (false for a version a role binds:
 its record carries no version, so the notes of that version cannot be resolved; D82)."
PBEntityReader >> convert: aRecord entity: aHandleOrNil schema: aSchema notes: readNotes
  | typeName migrations |
  typeName := PBMigrations typeNameOf: aRecord.
  typeName isNil ifTrue: [^ aRecord].
  migrations := session _migrationsOf: typeName model: aSchema model.
  migrations isEmpty ifTrue: [^ aRecord].
  ^ PBMigrations convert: aRecord migrations: migrations
    reader: (self conversionReader: aHandleOrNil schema: aSchema notes: readNotes).

"rc6's _conversion_reader: the entity, the composed catalog, whether a cell exists in the version, the entity's
 notes (with a handle), and the record builder of a type of the catalog (PBEntityRecord)."
PBEntityReader >> conversionReader: aHandleOrNil schema: aSchema
  ^ self conversionReader: aHandleOrNil schema: aSchema notes: true.

PBEntityReader >> conversionReader: aHandleOrNil schema: aSchema notes: readNotes
  | snapshot |
  snapshot := session snapshot.
  ^ PBConversionReader entity: aHandleOrNil model: aSchema model
    exists: [:aName | (snapshot getMutable: aName) notNil]
    notes: ((aHandleOrNil isNil or: [readNotes not]) ifTrue: [nil] ifFalse: [[self _notesOf: aHandleOrNil name]])
    records: [:aTypeName |
      (aSchema has: aTypeName)
        ifTrue: [[:aState | PBEntityRecord typeName: aTypeName state: aState parents: nil]]
        ifFalse: [nil]].

"--- attribute (:1293) ---"

PBEntityReader >> attribute: aName of: aVersion
  ^ self _reading: [
  | schema record typeName name element found |
  (aVersion isClassObject not and: [aVersion isKindOf: PBEntityVersion]) ifFalse: [
    ^ PBValidationError signal: 'read: a version obtained from the session is read, not ' , aVersion printString].
  schema := self schema.
  record := aVersion _convertedRecord.
  typeName := PBMigrations typeNameOf: record.
  schema checkNotRetired: typeName name: aName where: 'read'.
  name := schema currentName: typeName name: aName.
  (schema intent: typeName name: name) notNil ifTrue: [
    ^ self _intent: name of: aVersion type: typeName schema: schema].
  element := schema element: typeName name: name.
  (element notNil and: [element includesKey: 'target']) ifTrue: [^ self navigate: name from: aVersion].
  (element notNil and: [PBStatements isCatalogComputed: element]) ifTrue: [
    found := self evaluateConcept: element record: record name: name reader: (self conceptReader: schema).
    found == PBMissing default ifTrue: [^ nil].
    ^ PBKinds inKind: (schema computedKind: typeName name: name) value: found].
  found := self _read: name of: record type: typeName schema: schema.
  (element isNil or: [found isNil]) ifTrue: [^ found].
  (element includesKey: 'expression') ifFalse: [^ found].
  ^ PBKinds inKind: (schema computedKind: typeName name: name) value: found.]

"record[name] under the session (resolution.py reading_migrated with Schema.python_read): a name the record stores
 under another key is read there, else through the registry with the record's implicit parents."
PBEntityReader >> _read: aName of: aRecord type: aTypeName schema: aSchema
  | moved |
  (PBResolution _probe: aRecord name: aName) == PBResolution _absent ifTrue: [
    moved := aSchema moved: aTypeName name: aName.
    moved isNil ifFalse: [
      | stored |
      stored := aRecord _stateAt: moved last ifAbsent: [PBResolution _absent].
      stored == PBResolution _absent ifFalse: [^ stored]]].
  ^ (PBResolution resolve: aName in: aRecord registry: aSchema registry implicit: (self implicitBlock: aSchema)) value.

"An intent read off a version (rc6 BoundIntent, entities.py :742; decision P3-37): the registry must resolve the
 name to an intent (rc6's text otherwise); the answer is a PBBoundIntent of aVersion (model.st), whose bind: binds a
 call's arguments as rc6 binds them, and whose invoke: runs it through a transaction's session."
PBEntityReader >> _intent: aName of: aVersion type: aTypeName schema: aSchema
  | found |
  found := (PBResolution resolve: aName in: aVersion _convertedRecord registry: aSchema registry
    implicit: (self implicitBlock: aSchema)) value.
  (found isClassObject not and: [found isKindOf: PBIntent]) ifFalse: [
    ^ PBValidationError signal: 'The catalog describes the intent ' , (PBStatements repr: aName) , ' of '
      , (PBStatements repr: aTypeName) , ', and the registry resolves ' , (PBStatements repr: aName) , ' to '
      , (PBExpressionEvaluator _pyTypeName: found) , ', not an intent'].
  ^ PBBoundIntent version: aVersion intent: found.

"--- navigate (:1319), version_of (:1236), the stored end (_EndIndex :371), Members (:807) ---"

"What navigating the role aRole from aVersionOrHandle answers (rc6's Operations.navigate): a one end the version its
 stored value designates (versionOf:), or nil; a one end bound by lineage (D111) the member of the lineage that
 holds at the session's validAt, or now (PBLineage resolve:reader:schema:at:, read through the session's reader);
 a many end its PBMembers in the stored collection's order (empty for an end that holds nothing), at a session date
 the members whose period holds then. A retired name is refused naming its migration, an alias navigates its
 element, and a name that is no role of the type is PBValidationError (rc6's texts)."
PBEntityReader >> navigate: aRole from: aVersionOrHandle
  ^ self _reading: [
  | schema record typeName role element value |
  schema := self schema.
  (aVersionOrHandle isClassObject not and: [aVersionOrHandle isKindOf: PBEntityVersion])
    ifTrue: [record := aVersionOrHandle _convertedRecord]
    ifFalse: [
      | handle |
      handle := self _handle: aVersionOrHandle where: 'navigate'.
      record := self convert: (self _record: handle where: 'navigate' schema: schema) entity: handle schema: schema].
  typeName := PBMigrations typeNameOf: record.
  schema checkNotRetired: typeName name: aRole where: 'navigate'.
  role := schema currentName: typeName name: aRole.
  element := schema element: typeName name: role.
  (element isNil or: [(element includesKey: 'target') not]) ifTrue: [
    ^ PBValidationError signal: (PBStatements repr: typeName) , ' has no role ' , (PBStatements repr: role)].
  value := PBExpressionEvaluator storedStep: record name: role.
  (PBEntityReader isSingleEnd: element) ifTrue: [
    ((element at: 'binding' ifAbsent: ['identity']) = 'lineage'
        and: [value isClassObject not and: [value isKindOf: PBMutableObject]]) ifTrue: [
      | found |
      found := PBLineage resolve: value reader: (self conceptReader: schema) schema: schema at: session validAt.
      ^ found isNil
        ifTrue: [nil]
        ifFalse: [PBEntityVersion reader: self record: found last entity: found first stored: nil bound: false]].
    ^ self versionOf: value].
  ^ PBMembers reader: self collection: ((PBEntityReader _isUnset: value) ifTrue: [nil] ifFalse: [value])
    ordered: (element at: 'ordered' ifAbsent: [false]) == true
    entries: (self _endHoldsEntries: element owner: typeName schema: schema)
    holds: (self holding: (element at: 'target') schema: schema).]

"rc6's Operations._holding (:1340): the PBPeriods PBMembers keeps a member's record by when the session reads at a date
 (D111), whether its period holds at the session's validAt; nil when the session has no date or no type of the
 members (aMemberType or a subtype) declares a period."
PBEntityReader >> holding: aMemberType schema: aSchema
  | instant periods |
  instant := session validAt.
  instant isNil ifTrue: [^ nil].
  periods := Dictionary new.
  (PBComposition subtypesOf: aMemberType in: aSchema model) do: [:typeName |
    | period |
    period := (aSchema has: typeName) ifTrue: [(aSchema _entity: typeName) at: 'validity' ifAbsent: [nil]] ifFalse: [nil].
    (PBLineage _isPeriod: period) ifTrue: [periods at: typeName put: period]].
  periods isEmpty ifTrue: [^ nil].
  ^ PBPeriods instant: instant periods: periods.

"--- lineage (:1847) ---"

"The members of the lineage of aHandleOrVersion (rc6's Operations.lineage; see the class comment)."
PBEntityReader >> lineageOf: aHandleOrVersion
  ^ self _reading: [
  | schema handle record typeName period members pending out |
  schema := self schema.
  handle := self _handle: aHandleOrVersion where: 'lineage'.
  record := self convert: (self _record: handle where: 'lineage' schema: schema) entity: handle schema: schema.
  typeName := PBMigrations typeNameOf: record.
  period := (schema _entity: typeName) at: 'validity' ifAbsent: [nil].
  (PBLineage _isPeriod: period) ifFalse: [
    ^ PBValidationError signal: 'lineage: ' , (PBStatements repr: handle name) , ' is a ' , (PBStatements repr: typeName)
      , ', which has no period, so it has no lineage (a lineage joins the records that succeed one another in the world)'].
  members := Dictionary new.
  members at: handle name put: { handle. record }.
  pending := OrderedCollection new.
  PBLineage keys do: [:key | pending addLast: { handle. record. key }].
  [pending isEmpty] whileFalse: [
    | entry |
    entry := pending removeLast.
    (PBLineage linksOf: (entry at: 2) key: (entry at: 3)) do: [:link |
      (members includesKey: link name) ifFalse: [
        | found |
        found := session snapshot getMutable: link name.
        found isNil ifFalse: [
          found := self convert: found entity: link schema: schema.
          members at: link name put: { link. found }.
          pending addLast: { link. found. entry at: 3 }]]]].
  out := members values asArray collect: [:pair |
    | bounds member |
    bounds := PBPeriods boundsOf: pair last period: period.
    member := PBItemMap new.
    member at: 'entity' put: pair first; at: 'start' put: bounds first; at: 'end' put: bounds last;
      at: 'predecessors' put: (PBLineage linksOf: pair last key: PBLineage predecessorsKey);
      at: 'successors' put: (PBLineage linksOf: pair last key: PBLineage successorsKey).
    member].
  ^ (out asSortedCollection: [:a :b |
      | order |
      order := (PBKeys orderKey: (a at: 'start')) compareWith: (PBKeys orderKey: (b at: 'start')).
      order < 0 or: [order = 0 and: [(a at: 'entity') name <= (b at: 'entity') name]]]) asArray.]

"rc6's SemanticSession.lineage (session.py :764)."
PBSemanticSession >> lineageOf: aHandleOrVersion
  ^ self _reading: [
  ^ (PBEntityReader on: self) lineageOf: aHandleOrVersion.]

"Whether anElement (a role or a relation item) is a one end, holding one target (cardinality one or 0..1)."
PBEntityReader class >> isSingleEnd: anElement
  ^ #('one' '0..1') includes: (anElement at: 'cardinality' ifAbsent: [nil]).

PBEntityReader class >> _isUnset: aValue
  ^ aValue isNil or: [aValue == PBMissing default].

"The version a stored role value designates (rc6's version_of): a handle's current version (nil when its cell is
 absent), a version-bound reference's bound version (converted without the entity's notes, isBound), a record's
 version (a relationship atom: no entity, the stored atom kept); nil for nothing linked. Anything else is
 PBValidationError (rc6's text)."
PBEntityReader >> versionOf: aRaw
  | schema found |
  (PBEntityReader _isUnset: aRaw) ifTrue: [^ nil].
  schema := self schema.
  (aRaw isClassObject not and: [aRaw isKindOf: PBMutableObject]) ifTrue: [
    found := session snapshot getMutable: aRaw name.
    found isNil ifTrue: [^ nil].
    ^ PBEntityVersion reader: self record: (self convert: found entity: aRaw schema: schema) entity: aRaw
      stored: nil bound: false].
  (PBExpressionEvaluator _isBoundReference: aRaw) ifTrue: [
    ^ PBEntityVersion reader: self
      record: (self convert: (aRaw at: 'version') entity: (aRaw at: 'entity') schema: schema notes: false)
      entity: (aRaw at: 'entity') stored: (aRaw at: 'version') bound: true].
  (PBExpressionEvaluator _isAtom: aRaw) ifTrue: [
    ^ PBEntityVersion reader: self record: (self convert: aRaw entity: nil schema: schema) entity: nil
      stored: aRaw bound: false].
  ^ PBExpressionEvaluator _operandError: 'A role holds records, identity handles or version-bound references, not '
    , (PBExpressionEvaluator describeOperand: aRaw) value: aRaw.

"Whether the many end anElement of anOwner stores entry records {member, key} (rc6's _EndIndex.entries: it declares
 a maintained key, a path role.attribute through an identity role of the member, on itself or on its inverse one
 end). The key is the first such path met before any shape rc6 refuses when the end is written; the refusals
 themselves are writes' (PBEntityWriter, entitywrites.st)."
PBEntityReader >> _endHoldsEntries: anElement owner: anOwner schema: aSchema
  | memberType inverse paths key |
  (anElement at: 'binding' ifAbsent: ['identity']) = 'identity' ifFalse: [^ false].
  memberType := anElement at: 'target'.
  inverse := (anElement at: 'inverse' ifAbsent: [nil]) isNil
    ifTrue: [nil]
    ifFalse: [aSchema element: memberType name: (anElement at: 'inverse')].
  paths := ((anElement at: 'index_by' ifAbsent: [nil]) ifNil: [#()]) asOrderedCollection.
  (inverse notNil and: [(inverse includesKey: 'target') and: [PBEntityReader isSingleEnd: inverse]]) ifTrue: [
    ((inverse at: 'index_by' ifAbsent: [nil]) ifNil: [#()]) do: [:path | (paths includes: path) ifFalse: [paths addLast: path]]].
  key := nil.
  paths do: [:path |
    | steps |
    steps := (path subStrings: '.') asArray.
    steps size = 1 ifFalse: [
      | role target |
      role := aSchema lookup: memberType name: steps first.
      target := (role isNil or: [(role includesKey: 'target') not])
        ifTrue: [nil]
        ifFalse: [steps size < 2 ifTrue: [nil] ifFalse: [aSchema lookup: (role at: 'target') name: (steps at: 2)]].
      (steps size ~= 2 or: [role isNil or: [(role includesKey: 'target') not or: [(PBEntityReader isSingleEnd: role) not
          or: [(role at: 'binding' ifAbsent: ['identity']) ~= 'identity' or: [target isNil
          or: [(target includesKey: 'target') or: [(target at: 'kind' ifAbsent: ['field']) ~= 'field']]]]]]])
        ifTrue: [^ key notNil].
      key notNil ifTrue: [^ true].
      key := path]].
  ^ key notNil.

"--- the session's reader (_ConceptReader :915) and defined concepts (evaluate_concept :896) ---"

PBEntityReader >> conceptReader: aSchema
  ^ PBEntityConceptReader basicNew
    _setCells: nil defaults: nil element: nil fallback: nil agentRules: false;
    _setEntityReader: self schema: aSchema.

"The value of the computed attribute anElement that only the catalog declares, named aName, on aRecord: its
 expression evaluated with aRecord as the current element, through aReader. One that reads itself, directly or
 through another, is PBValidationError (rc6's text)."
PBEntityReader >> evaluateConcept: anElement record: aRecord name: aName reader: aReader
  ^ aReader concept: aName of: aRecord during: [
    PBExpressionEvaluator evaluate: ((anElement at: 'expression') at: 'ast') element: aRecord reader: aReader].

"--- notes (session.py notes :415, _notes_of :390, notes_usage :425) ---"

PBEntityReader >> notes: aHandleOrVersion
  ^ self _reading: [
  | handle |
  handle := self _handle: aHandleOrVersion where: 'notes'.
  self _record: handle where: 'notes(' , (PBStatements repr: handle name) , ')' schema: self schema.
  ^ self _notesOf: handle name.]

"The identity handle of aValue: a handle, or a version of an entity (entities.py handle :1211)."
PBEntityReader >> _handle: aValue where: aWhere
  (aValue isClassObject not and: [aValue isKindOf: PBMutableObject]) ifTrue: [^ aValue].
  (aValue isClassObject not and: [aValue isKindOf: PBEntityVersion]) ifTrue: [
    aValue entity notNil ifTrue: [^ aValue entity].
    ^ PBValidationError signal: aWhere , ': a relationship atom has no identity; name an entity, or declare the '
      , 'relationship __identified__ = True so that its atoms live in cells of their own'].
  ^ PBValidationError signal: aWhere , ': an entity is given by its handle (MutableObject) or a version obtained from '
    , 'the session, not ' , (PBRegistryRoots _pyTypeName: aValue).

"The root __semanticNotes of the version: a PBDictionary, or nil when it is absent (notes_value)."
PBEntityReader >> _notesTable
  ^ self class notesValue: (session snapshot getRootObject: self class notesRoot).

"rc6 notes_value (catalog/atoms.py :929): aValue, the value of __semanticNotes read from a version (nil: absent),
 checked: a value that is not a PBDictionary is PBCorruptionError. Every reader of the root goes through it, the
 commit's merge of the pending notes included (PBTransaction, ledger line 187)."
PBEntityReader class >> notesValue: aValue
  (aValue isNil or: [aValue isClassObject not and: [aValue isKindOf: PBDictionary]]) ifTrue: [^ aValue].
  ^ PBSemanticSession _corrupt: self notesRoot
    detail: 'its value is a ' , (PBRegistryRoots _pyTypeName: aValue) , ', not a Dictionary'.

PBEntityReader class >> notesRoot
  ^ '__semanticNotes'.

"The notes of the entity of the cell aCellName, with the pending notes of the session's transaction over them.
 Through a transaction's session the read records the entity's key in __semanticNotes first (rc6 _semantic_notes and
 _notes_unit: reading is declaring, P-E)."
PBEntityReader >> _notesOf: aCellName
  | out tr |
  session _recordNotesOf: aCellName.
  out := self _notesIn: self _notesTable cell: aCellName.
  "A transaction's session sees its own notes (rc6 _semantic_notes: nil removes; phase 5, Task 13)."
  tr := session transaction.
  tr isNil ifFalse: [
    (tr _pendingNotesOf: aCellName) do: [:change |
      change value isNil ifTrue: [out removeKey: change key ifAbsent: [nil]] ifFalse: [out at: change key put: change value]]].
  ^ out.

"The notes of the entity of the cell aCellName in aTable (entity_notes), name -> value."
PBEntityReader >> _notesIn: aTable cell: aCellName
  | entry out |
  out := PBItemMap new.
  aTable isNil ifTrue: [^ out].
  entry := aTable getAt: aCellName.
  entry isNil ifTrue: [^ out].
  (entry isClassObject not and: [entry isKindOf: PBDictionary]) ifFalse: [
    ^ PBSemanticSession _corrupt: self class notesRoot
      detail: 'entry ' , (PBStatements repr: aCellName) , ' is a ' , (PBRegistryRoots _pyTypeName: entry)
        , ', not a Dictionary'].
  entry keysAndValuesDo: [:name :value |
    ((name isString and: [name isSymbol not and: [name notEmpty]]) and: [value notNil]) ifFalse: [
      ^ PBSemanticSession _corrupt: self class notesRoot
        detail: 'entry ' , (PBStatements repr: aCellName) , ' holds ' , (PBCodec _pyRepr: name) , ': '
          , (PBCodec _pyRepr: value) , ', not a note name and a value'].
    out at: name put: value].
  ^ out.

PBEntityReader >> notesUsage: aTypeNameOrNil
  ^ self _reading: [
  | model table wanted counts out snapshot |
  model := session _verified.
  (aTypeNameOrNil notNil and: [((model at: 'entities') includesKey: aTypeNameOrNil) not]) ifTrue: [
    ^ PBValidationError signal: 'The semantic catalog describes no type ' , (PBStatements repr: aTypeNameOrNil)].
  wanted := aTypeNameOrNil isNil ifTrue: [nil] ifFalse: [PBComposition subtypesOf: aTypeNameOrNil in: model].
  snapshot := session snapshot.
  table := self _notesTable.
  counts := Dictionary new.
  table isNil ifFalse: [
    table keysAndValuesDo: [:cell :entry |
      | notes found |
      notes := self _notesIn: table cell: cell.
      notes isEmpty ifFalse: [
        found := snapshot getMutable: cell.
        found := found isNil ifTrue: [nil] ifFalse: [PBMigrations typeNameOf: found].
        (found isNil or: [wanted notNil and: [(wanted includes: found) not]]) ifFalse: [
          | names |
          names := counts at: found ifAbsentPut: [Dictionary new].
          notes keysDo: [:name | names at: name put: (names at: name ifAbsent: [0]) + 1]]]]].
  out := PBItemMap new.
  (counts keys asSortedCollection: [:a :b | a <= b]) do: [:typeName |
    | names sorted |
    names := counts at: typeName.
    sorted := PBItemMap new.
    (names keys asSortedCollection: [:a :b | a <= b]) do: [:name | sorted at: name put: (names at: name)].
    out at: typeName put: sorted].
  ^ out.]

"=== PBEntityConceptReader (entities.py _ConceptReader :915) ======================================="

PBEntityConceptReader class >> _initializeEvaluating
  Evaluating isNil ifTrue: [Evaluating := ScopedValue default: #()].

PBEntityConceptReader _initializeEvaluating.

"The reader's schema when it is over aModel, the model object a check reads (PBExpressionReader >> _schemaFor:):
 the check reads the schema's parts, else computes (decision V-27)."
PBEntityConceptReader >> _schemaFor: aModel
  ^ schema model == aModel ifTrue: [schema] ifFalse: [nil].

PBEntityConceptReader >> _setEntityReader: anEntityReader schema: aSchema
  "Runs once, on a fresh instance."
  entityReader isNil ifFalse: [^ PBUserError signal: 'PBEntityConceptReader is initialised once'].
  entityReader := anEntityReader.
  schema := aSchema.
  ^ self.

"aBlock's value while the defined concept aName of aRecord is evaluated; PBValidationError when it is already being
 evaluated (rc6's _EVALUATING, a ContextVar holding a frozenset, semantic/entities.py:893-912). The keys being
 evaluated are the value of the ScopedValue Evaluating, an Array that is never changed once bound, a key two
 elements of it (the record, then the name): the block runs under a longer Array, bound for its dynamic extent on
 the thread that runs it, so every reader of that thread sees the keys and the binding ends with the block however
 it ends (decision V-10). A record is told by identity. The longer Array is built by at:put: rather than copyWith:,
 which costs three mutable-table entries on protoST 0.19.3, Array new: one."
PBEntityConceptReader >> concept: aName of: aRecord during: aBlock
  | active size longer i |
  active := Evaluating value.
  size := active size.
  i := 1.
  [i < size] whileTrue: [
    ((active at: i) == aRecord and: [(active at: i + 1) = aName]) ifTrue: [
      ^ PBValidationError signal: 'The defined concept ' , (PBStatements repr: aName) , ' of '
        , (PBStatements repr: (PBMigrations typeNameOf: aRecord)) , ' reads itself'].
    i := i + 2].
  longer := Array new: size + 2.
  1 to: size do: [:k | longer at: k put: (active at: k)].
  longer at: size + 1 put: aRecord.
  longer at: size + 2 put: aName.
  ^ Evaluating value: longer during: aBlock.

"The record of the cell aName, converted; nil when there is no such cell."
PBEntityConceptReader >> cell: aName
  | found |
  found := entityReader snapshot getMutable: aName.
  found isNil ifTrue: [^ nil].
  ^ entityReader convert: found entity: (PBMutableObject name: aName) schema: schema.

PBEntityConceptReader >> root: aName
  ^ entityReader snapshot getRootObject: aName.

"A handle's cell (converted by cell:); an atom or a bound version converted, without the notes of a version a role
 binds."
PBEntityConceptReader >> follow: aValue
  | found |
  found := super follow: aValue.
  ((aValue isClassObject not and: [aValue isKindOf: PBMutableObject]) not
      and: [found isClassObject not and: [found isKindOf: PBAtom]]) ifTrue: [
    ^ entityReader convert: found entity: nil schema: schema].
  ^ found.

"The instant a role bound by lineage is read at (rc6's reading_instant): the session's validAt, nil for now. A
 query's reader (PBQueryReader, semquery.st) answers the query's valid_at when it gives one."
PBEntityConceptReader >> readingInstant
  ^ entityReader session validAt.

"What follow: gives, except through a role bound by lineage (D111): the record of the member of the lineage of the
 cell aValue names whose period holds at readingInstant, or now when it is nil (rc6's _ConceptReader.follow_role
 :937), MISSING when none does."
PBEntityConceptReader >> followRole: aHolder step: aStep value: aValue
  | typeName declared found |
  ((aValue isClassObject not and: [aValue isKindOf: PBMutableObject]) and: [PBExpressionEvaluator _isAtom: aHolder])
    ifTrue: [
      typeName := PBMigrations typeNameOf: aHolder.
      declared := (schema has: typeName) ifTrue: [schema lookup: typeName name: aStep] ifFalse: [nil].
      (declared notNil and: [(declared at: 'binding' ifAbsent: [nil]) = 'lineage']) ifTrue: [
        found := PBLineage resolve: aValue reader: self schema: schema at: self readingInstant.
        ^ found isNil ifTrue: [PBMissing default] ifFalse: [found last]]].
  ^ self follow: aValue.

PBEntityConceptReader >> period: aRecord
  | typeName |
  typeName := PBMigrations typeNameOf: aRecord.
  (schema has: typeName) ifFalse: [^ nil].
  ^ (schema _entity: typeName) at: 'validity' ifAbsent: [nil].

"{ value. current name }: what aRecord stores for aName under its storage key, or { missing. aName }."
PBEntityConceptReader >> _moved: aRecord name: aName
  | found |
  found := schema moved: (PBMigrations typeNameOf: aRecord) name: aName.
  found isNil ifTrue: [^ { PBMissing default. aName }].
  ^ { PBExpressionEvaluator storedStep: aRecord name: found last. found first }.

PBEntityConceptReader >> absent: aRecord name: aName
  | moved |
  moved := self _moved: aRecord name: aName.
  moved first == PBMissing default ifFalse: [^ moved first].
  ^ super absent: aRecord name: aName.

PBEntityConceptReader >> default: aRecord name: aName
  | moved typeName declared found |
  moved := self _moved: aRecord name: aName.
  moved first == PBMissing default ifFalse: [^ moved first].
  typeName := PBMigrations typeNameOf: aRecord.
  declared := schema element: typeName name: aName.
  found := (declared notNil and: [PBStatements isCatalogComputed: declared])
    ifTrue: [entityReader evaluateConcept: declared record: aRecord name: aName reader: self]
    ifFalse: [self _registryDefault: aRecord name: aName].
  (declared notNil and: [declared includesKey: 'expression']) ifTrue: [
    found := PBKinds inKind: (schema computedKind: typeName name: aName) value: found].
  ^ found.

"What the code registry resolves for aRecord's aName (a computed attribute or aggregate a module declares), under
 the session's read context; a query's reader reads it under the query's periods (PBQueryReader, plan Task 14b:
 a maintained aggregate over members with a period, read at a query's valid_at, is computed at that date)."
PBEntityConceptReader >> _registryDefault: aRecord name: aName
  ^ PBResolution expressionValueOf: aName in: aRecord registry: schema registry
    implicit: (entityReader implicitBlock: schema) running: #().

"=== PBCompositionReader (entities.py CompositionReader :984) ======================================

The reader of the install audit of an invariant (PBMigrations auditInvariants:...): the concept reader of a session
over a snapshot (anEntityReader), with the composition the install would commit (aSchema), whose defaults and
catalog-expression computed attributes are those of the composition when the snapshot's registry, which lacks the
modules being installed, declares none. An invariant over a field the same install adds then reads the field's
default, as it will after the commit."

PBCompositionReader class >> on: anEntityReader schema: aSchema
  ^ self basicNew
    _setCells: nil defaults: nil element: nil fallback: nil agentRules: false;
    _setEntityReader: anEntityReader schema: aSchema.

PBCompositionReader >> default: aRecord name: aName
  | found declared |
  found := super default: aRecord name: aName.
  found == PBMissing default ifFalse: [^ found].
  declared := schema lookup: (PBMigrations typeNameOf: aRecord) name: aName.
  declared isNil ifTrue: [^ PBMissing default].
  (declared includesKey: 'default') ifTrue: [^ declared at: 'default'].
  ((declared at: 'kind' ifAbsent: [nil]) = 'computed' and: [declared includesKey: 'expression']) ifTrue: [
    ^ entityReader evaluateConcept: declared record: aRecord name: aName reader: self].
  ^ PBMissing default.

"=== PBEntityVersion (entities.py Version) =========================================================="

PBEntityVersion class >> reader: aReader record: aRecord entity: aHandleOrNil stored: aStoredOrNil bound: aBoolean
  ^ self basicNew _setReader: aReader record: aRecord entity: aHandleOrNil stored: aStoredOrNil bound: aBoolean.

PBEntityVersion >> _setReader: aReader record: aRecord entity: aHandleOrNil stored: aStoredOrNil bound: aBoolean
  "Runs once, on a fresh instance."
  reader isNil ifFalse: [^ PBUserError signal: 'PBEntityVersion is immutable'].
  reader := aReader.
  record := aRecord.
  entity := aHandleOrNil.
  stored := aStoredOrNil.
  bound := aBoolean.
  ^ self.

PBEntityVersion >> isPBEntityVersion
  ^ true.

"The entity reader this version was read by. Private (finding 12a M9): a version adds no public message a field
 could be named."
PBEntityVersion >> _reader
  ^ reader.

"The record read, as rc6's Version.record answers it (the stored record as the migrations in force convert it, P3-9),
 read as a record of its catalog type: an attribute it does not hold reads nil, as rc6's record reads an undeclared
 name as None (test_absent_still_reads_none_without_the_opt_in; decision P3-44). A stored record of a type with no
 class here is an opaque atom (D59), which refuses such a read: it is answered as a PBStoredEntityRecord of it (the
 same pointer, oid and fields). A converted record (a PBEntityRecord) and a record of a registered class read an
 absent attribute as nil already and are answered as they are. The session reads the converted record itself
 (_convertedRecord)."
PBEntityVersion >> record
  (record isClassObject not and: [record isKindOf: PBOpaqueAtom]) ifTrue: [^ PBStoredEntityRecord of: record].
  ^ record.

"The converted record as the reader holds it (an opaque atom stays one): what the session's own reads, the period
 test of PBMembers and the identity of a relationship atom read."
PBEntityVersion >> _convertedRecord
  ^ record.

"The entity's identity handle; nil for a relationship atom without identity."
PBEntityVersion >> entity
  ^ entity.

"The atom a role stored, for a version of a relationship atom (Task 12b); nil otherwise. Private: a version adds
 no public message a field could be named (rc6 test_a_field_named_stored_reads_on_an_atom_version)."
PBEntityVersion >> _storedAtom
  ^ bound == true ifTrue: [nil] ifFalse: [stored].

PBEntityVersion >> isBound
  ^ bound == true.

PBEntityVersion >> typeName
  ^ PBMigrations typeNameOf: record.

"As at: (finding N5 of the phase-final review: the same check of the name as rc6's __getitem__)."
PBEntityVersion >> attribute: aName
  ^ self at: aName.

"The entity's notes in the session's version; a relationship atom without identity has none (rc6's text)."
PBEntityVersion >> notes
  entity isNil ifTrue: [
    ^ PBValidationError signal: 'notes: a relationship atom has no identity, so it carries no notes; name an '
      , 'entity, or declare the relationship __identified__ = True so that its atoms live in cells of their own'].
  ^ reader notes: entity.

"Set the note aName of this version's entity to aValue (nil removes it): what the session's note:named:value:
 does (rc6 Version.note, entities.py:701, decision D82); a relationship atom without identity has none (rc6's text).
 An attribute named note reads as at: 'note' (phase 5, Task 13)."
PBEntityVersion >> note: aName value: aValue
  entity isNil ifTrue: [
    ^ PBValidationError signal: 'note: a relationship atom has no identity, so it carries no notes; name an '
      , 'entity, or declare the relationship __identified__ = True so that its atoms live in cells of their own'].
  ^ reader session note: entity named: aName value: aValue.

"The stored record this version reads (rc6's _stored): the atom a role stored for a relationship atom or the
 version a version-bound reference holds (finding L214), else the cell's record in the session's version for an
 entity (record is its conversion when a migration applies, a new record each read), else the record read."
PBEntityVersion >> _storedRecord
  | found |
  stored isNil ifFalse: [^ stored].
  (entity notNil and: [bound ~~ true]) ifTrue: [
    found := reader snapshot getMutable: entity name.
    found isNil ifFalse: [^ found]].
  ^ record.

"Equal when of the same entity and the same stored record (the read API sketch's row get). rc6's Version.__eq__
 compares the conversion's oid, _record.oid, which its session's conversion memo makes the same object on every
 read of one saved record within a session (session.py:300-322); protoBaseST converts at every read and keeps no
 memo, so it compares the stored record's oid, which names the same version within a session (P3-39)."
PBEntityVersion >> = anObject
  self == anObject ifTrue: [^ true].
  (anObject isClassObject not and: [anObject isKindOf: PBEntityVersion]) ifFalse: [^ false].
  ^ entity = anObject entity and: [self _storedRecord oid = anObject _storedRecord oid].

PBEntityVersion >> hash
  ^ self _storedRecord oid hash.

PBEntityVersion >> printOn: aStream
  aStream nextPutAll: 'PBEntityVersion('; print: (entity isNil ifTrue: [nil] ifFalse: [entity name]);
    nextPutAll: ', '; nextPutAll: (self typeName ifNil: ['?']); nextPut: $).

"The name of the cell of the entity this is a version of, a String; nil for a relationship atom without identity
 (D108). The read API sketch's cell (plan Task 19); the handle is entity."
PBEntityVersion >> cell
  ^ entity isNil ifTrue: [nil] ifFalse: [entity name].

"The attribute aName, any name the catalog gives (one named like a message of this class too, such as record or
 entity), as rc6's version[name] (entities.py __getitem__ :720): an empty name, one that starts with '_', or what is
 not a String is refused with rc6's text."
PBEntityVersion >> at: aName
  | name |
  "A Symbol is read as its String: rc6's str check has no counterpart for a Symbol (finding L216)."
  name := (aName isString and: [aName isSymbol]) ifTrue: [aName asString] ifFalse: [aName].
  ((name isString and: [name isSymbol not]) and: [name notEmpty and: [name first ~= $_]]) ifFalse: [
    ^ PBValidationError signal: (PBStatements repr: name) , ' is not an attribute name'].
  ^ reader attribute: name of: self.

"Whether the catalog of the version's model gives aSelector as a name this version answers (S3-A): unary, not
 '_'-prefixed, an attribute's or a role's name or alias, or an intent's name (PBSchema answers:name:)."
PBEntityVersion >> _answers: aSelector
  | name |
  name := aSelector asString.
  (name isEmpty or: [name first = $_ or: [(name includes: $:) or: [name first isLetter not]]]) ifTrue: [^ false].
  ^ reader schema answers: self typeName name: name.

"S3-A, decision P3-27 (gate Q1): a unary message the catalog names reads the attribute, the role or the intent so
 named (attribute:of:, an alias as its element's current name, P3-9; a retired name refused as rc6 refuses it). Any
 other message, a misspelt name included, is the normal doesNotUnderstand: error (MessageNotUnderstood, naming the
 selector), never nil: this departs from P2-18's views on purpose, since a version's names are closed by its
 catalog. Names are verbatim (credit_limit); a name that starts with '_' is never an accessor. A name that is also
 a message of this class or of Object (record, entity, cell, notes, value, ...) reads with at:.
 Decision P3-46 (phase 3, Task 20; follows rc6, whose attribute reads record[name] for a name the catalog does not
 describe): a message the catalog does not name but the version's registry defines for the record is sent to the
 record's registry view (_registryView), as a view answers it: a unary message any definition (a module's method,
 its data default, a stored value), a keyword message a method only (a keyword message is never an accessor,
 S3-A), and a method only to a message of the arity its block takes (PBExtensionMethod accepts:; Task 20 fix
 round 1: label: or a keyword method sent unary is doesNotUnderstand:, where rc6 raises TypeError). A method runs with that view as this, so this inherited and this's own names resolve through the record's
 type. Any other message is still the doesNotUnderstand: error."
PBEntityVersion >> doesNotUnderstand: aMessage
  | view found |
  (aMessage arguments isEmpty and: [self _answers: aMessage selector]) ifTrue: [
    ^ reader attribute: aMessage selector asString of: self].
  found := self _registryDefinitionOf: aMessage selector.
  found isNil ifFalse: [
    "An intent sent to a version is invoked through the session that read it (rc6 BoundIntent.__call__; Task 11)."
    (found first value isClassObject not and: [found first value isKindOf: PBIntent]) ifTrue: [
      ^ (PBBoundIntent version: self intent: found first value)
        invoke: (PBCall selector: aMessage selector asSymbol arguments: aMessage arguments)].
    view := found first kind == #method ifTrue: [self _methodView] ifFalse: [found at: 3].
    ^ view _invoke: found first registry: (found at: 2) name: (found at: 4)
      call: (PBCall selector: aMessage selector asSymbol arguments: aMessage arguments)].
  ^ PBObjectView _notUnderstood: aMessage selector by: self.

"True for the messages of this class, for the catalog's names it answers (S3-A) and for the messages its registry
 answers for the record (decision P3-46)."
PBEntityVersion >> respondsTo: aSelector
  (super respondsTo: aSelector) ifTrue: [^ true].
  (self _answers: aSelector) ifTrue: [^ true].
  ^ (self _registryDefinitionOf: aSelector) notNil.

"{ the PBResolved. the registry it was found under. the registry view. the definition name } of the message
 aSelector names in the record's registry (decision P3-46), or nil: for a binary selector or a '_' name, on a miss,
 for a keyword selector whose definition is not a method, and for a method whose block does not take aSelector's
 arity."
PBEntityVersion >> _registryDefinitionOf: aSelector
  | name view found |
  name := PBObjectView _definitionNameOf: aSelector asString.
  name isNil ifTrue: [^ nil].
  view := self _registryView.
  found := view _lookup: name.
  found first isMiss ifTrue: [^ nil].
  found first kind == #method
    ifTrue: [
      | method |
      method := found first value.
      ((method respondsTo: #accepts:) and: [(method accepts: aSelector) not]) ifTrue: [^ nil]]
    ifFalse: [(aSelector asString includes: $:) ifTrue: [^ nil]].
  ^ { found first. found last. view. name }.

"The PBResolved of aName in the version's record under its registry, as a view's resolve: answers it (its module,
 kind and value; a miss past every definition): which module's definition a name sent to the version finds
 (decision P3-46)."
PBEntityVersion >> resolve: aName
  ^ self _registryView resolve: aName.

"The registry view of the record read (the conversion, as attribute reads take it), made by the session's snapshot
 with the session's read context: the record's type, and for a type stated as data its supertypes, are its
 implicit parents (rc6 resolution._parents_of, D110), and a computed value reads the snapshot's cells. A new view
 each time; it holds nothing a later read could find stale."
PBEntityVersion >> _registryView
  ^ PBObjectView record: self _convertedRecord reader: reader snapshot context: (reader implicitBlock: reader schema).

"The registry view a module method of the record runs on: the registry view's, without the migrated-names hook.
 rc6's Operations.attribute finds the method inside reading(), where the hook is installed, and the caller runs it
 after reading() has exited, so a name a migration moved reads in the method's body as the record holds it (finding
 L275 of the phase-final review; tests/unit/registry_method_reads.st)."
PBEntityVersion >> _methodView
  ^ PBObjectView record: self _convertedRecord reader: reader snapshot
    context: (reader implicitBlock: reader schema periods: nil migrated: nil).

"=== PBMembers (entities.py Members :807) ==========================================================

The members of a many end, as versions, in the stored collection's traversal order (a PBList as stored, a PBSet by
its hash keys); an end that holds nothing has none. A maintained-key end stores entry records {member, key}: its
members are the entries' members, never the entries (rc6 row 44). Each member is read when it is reached
(PBEntityReader versionOf:): a handle whose cell is absent gives no member, though size counts it, as rc6's len
does. Navigated by a session with a validAt (D111, plan Task 13), an end whose members have a period gives only those
whose period holds then (holds, a PBPeriods: PBEntityReader holding:schema:, rc6's Members._holds);
its size, positions and membership are then those of the members it gives, and collection stays the stored one.

  aMembers collection        the stored PBList or PBSet (of entries, for a maintained-key end), nil while empty,
                             every period included also when the members are read at a date
  aMembers ordered           whether the end is ordered (a PBList) or not (a PBSet)
  aMembers size, isEmpty     the stored collection's count; at a date, the number of members that hold (rc6
                             sum(1 for _ in self))
  aMembers do: aBlock        each member version, in traversal order (at a date, each that holds)
  aMembers first             the first member; PBUserError when there is none
  aMembers at: anIndex       the member at the 1-based anIndex of an ordered end, refused with rc6's
                             texts (P3-21); an unordered end has no positions (PBUserError, rc6's text). At a
                             date the position counts the members that hold (rc6 list(self)[index]), and the
                             refusal past them names their count
  aMembers includes: aValue  whether aValue (a version, or a stored value) is a member, by its identity: an
                             entity's cell, a bound reference's cell and version, a record's oid (rc6 _identity);
                             at a date, false for a member whose period does not hold
  aMembers collect: aBlock, select: aBlock, detect:, detect:ifNone:, allSatisfy:, anySatisfy:, inject:into:,
                             asArray
                             as a Smalltalk collection's, over the members in traversal order (collect: and
                             select: answer an Array)"
Object subclass: #PBMembers instanceVariableNames: 'reader collection ordered entries holds'.

PBMembers class >> reader: anEntityReader collection: aCollectionOrNil ordered: isOrdered entries: holdsEntries
  ^ self reader: anEntityReader collection: aCollectionOrNil ordered: isOrdered entries: holdsEntries holds: nil.

"aHoldsOrNil: the PBPeriods whose holds: answers whether a member's record is given (rc6's holds), or nil for every
 member."
PBMembers class >> reader: anEntityReader collection: aCollectionOrNil ordered: isOrdered entries: holdsEntries holds: aHoldsOrNil
  ^ self basicNew _setReader: anEntityReader collection: aCollectionOrNil ordered: isOrdered entries: holdsEntries
    holds: aHoldsOrNil.

PBMembers >> _setReader: anEntityReader collection: aCollectionOrNil ordered: isOrdered entries: holdsEntries holds: aHoldsOrNil
  "Runs once, on a fresh instance."
  reader isNil ifFalse: [^ PBUserError signal: 'PBMembers is immutable'].
  reader := anEntityReader.
  collection := aCollectionOrNil.
  ordered := isOrdered == true.
  entries := holdsEntries == true.
  holds := aHoldsOrNil.
  ^ self.

"Whether the version aVersion (nil: an absent cell) is given: it exists and, at a date, its period holds."
PBMembers >> _gives: aVersion
  ^ aVersion notNil and: [holds isNil or: [holds holds: aVersion _convertedRecord]].

PBMembers >> isPBMembers
  ^ true.

PBMembers >> collection
  ^ collection.

PBMembers >> ordered
  ^ ordered.

"The member a stored element designates: an entry's member for a maintained-key end, the element otherwise."
PBMembers >> _raw: anElement
  ^ entries ifTrue: [anElement state at: 'member' ifAbsent: [nil]] ifFalse: [anElement].

PBMembers >> size
  | count |
  collection isNil ifTrue: [^ 0].
  holds isNil ifTrue: [^ collection count].
  count := 0.
  self do: [:each | count := count + 1].
  ^ count.

PBMembers >> isEmpty
  ^ self size = 0.

PBMembers >> notEmpty
  ^ self isEmpty not.

PBMembers >> do: aBlock
  collection isNil ifTrue: [^ self].
  collection do: [:each |
    | found |
    found := reader versionOf: (self _raw: each).
    (self _gives: found) ifTrue: [aBlock value: found]].

PBMembers >> first
  self do: [:each | ^ each].
  ^ PBUserError signal: 'The end holds no members'.

"The member at the 1-based anIndex of an ordered end (decision P3-21): rc6's refusals, with the index as passed. An
 index that is not an Integer is PBValidationError 'A list position must be an int, not <Python type name>'; one
 outside 1..size (0 and negative ones included: no position counts from the end) is PBValidationError 'List position
 <anIndex> out of range for a list of <size>', also on an end that holds nothing (rc6 raises a Python IndexError
 there, which has no counterpart). At a session date the positions are those of the members that hold, and size
 their count (rc6's list(self)[index], whose IndexError past them has no counterpart either)."
PBMembers >> at: anIndex
  | count given |
  ordered ifFalse: [^ PBUserError signal: 'The members of an unordered end have no positions'].
  (anIndex isClassObject not and: [anIndex isInteger]) ifFalse: [
    ^ PBValidationError signal: 'A list position must be an int, not ' , (PBExpressionEvaluator _pyTypeName: anIndex)].
  given := holds isNil ifTrue: [nil] ifFalse: [self asArray].
  count := given isNil ifTrue: [self size] ifFalse: [given size].
  (anIndex < 1 or: [anIndex > count]) ifTrue: [
    ^ PBValidationError signal: 'List position ' , anIndex printString , ' out of range for a list of '
      , count printString].
  given isNil ifFalse: [^ given at: anIndex].
  ^ reader versionOf: (self _raw: (collection getAt: anIndex - 1)).

PBMembers >> includes: aValue
  | raw wanted |
  raw := (aValue isClassObject not and: [aValue isKindOf: PBEntityVersion])
    ifTrue: [aValue entity notNil ifTrue: [aValue entity] ifFalse: [aValue _convertedRecord]]
    ifFalse: [aValue].
  wanted := [PBExpressionEvaluator _identity: raw] on: PBValidationError do: [:e | e return: nil].
  (wanted isNil or: [collection isNil]) ifTrue: [^ false].
  collection do: [:each |
    (PBExpressionEvaluator _identity: (self _raw: each)) = wanted ifTrue: [
      holds isNil ifTrue: [^ true].
      ^ self _gives: (reader versionOf: (self _raw: each))]].
  ^ false.

PBMembers >> asArray
  | out |
  out := OrderedCollection new.
  self do: [:each | out addLast: each].
  ^ out asArray.

PBMembers >> collect: aBlock
  ^ self asArray collect: aBlock.

PBMembers >> select: aBlock
  ^ self asArray select: aBlock.

"A fold over the members in traversal order, as a Smalltalk collection's inject:into: (rc6's Members is iterable, so
 sum(...) over it adds them; chapter M1 sums an order's invoices this way, plan Task 20)."
PBMembers >> inject: anInitialValue into: aBlock
  | acc |
  acc := anInitialValue.
  self do: [:each | acc := aBlock value: acc value: each].
  ^ acc.

"The first member aBlock answers true for; PBUserError when there is none (as a Smalltalk collection's detect:,
 which an M6 example reads; plan Task 19)."
PBMembers >> detect: aBlock
  ^ self detect: aBlock ifNone: [PBUserError signal: 'detect: no member satisfies the block'].

PBMembers >> detect: aBlock ifNone: anAbsentBlock
  self do: [:each | (aBlock value: each) ifTrue: [^ each]].
  ^ anAbsentBlock value.

PBMembers >> allSatisfy: aBlock
  self do: [:each | (aBlock value: each) ifFalse: [^ false]].
  ^ true.

PBMembers >> anySatisfy: aBlock
  self do: [:each | (aBlock value: each) ifTrue: [^ true]].
  ^ false.

PBMembers >> printOn: aStream
  aStream nextPutAll: 'PBMembers('; nextPutAll: (ordered ifTrue: ['ordered'] ifFalse: ['unordered']);
    nextPutAll: ', '; print: self size; nextPut: $).

"=== PBComposedEntityReader (phase 5, Task 15) ==="

PBComposedEntityReader class >> on: aSession model: aModel
  (aSession isClassObject not and: [aSession isKindOf: PBSemanticSession]) ifFalse: [
    ^ PBValidationError signal: 'PBComposedEntityReader on: needs a PBSemanticSession, not ' , aSession printString].
  ^ self basicNew _setSession: aSession schema: (PBEntityReader schemaOf: aSession model: aModel
    verified: aSession _verified).

PBComposedEntityReader >> _setSession: aSession schema: aSchema
  "Runs once, on a fresh instance."
  session isNil ifFalse: [^ PBUserError signal: 'PBComposedEntityReader is immutable'].
  session := aSession.
  fixed := aSchema.
  ^ self.

"The composition's schema, never the session's own (nothing memoized on the session)."
PBComposedEntityReader >> schema
  ^ fixed.

