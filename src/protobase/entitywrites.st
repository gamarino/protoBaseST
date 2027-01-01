"-- entitywrites.st: PBEntityWriter, the entity writes of a semantic session (phase 5, Task 9) --

proto_db v2.0.0rc6 semantic/entities.py Operations: create :1578, update :1606, link :1717 (unlink is link with add
false), and what they call: _fields :1524, _role :1513, _target :1503, _initial_aggregates :1563, _check_end :1661,
_set_end :1685, _apply_link :1709, _write :1254, _propagate :1400, _moved :1378, _contribution :1366, _with_member
:1453, _find :1427, handle :1211, record :1223; session.py _new_cell :171. The checks of a field's value are
constraints.st's (PBConstraints checkAbsence:..., checkValueType:..., requiredMissing:..., missingRequired:...), the
commit's checks PBConstraints checkCommit:, and the all-or-nothing operation PBTransaction >> _semanticOperation:.

  PBEntityWriter on: aSemanticSession
  aWriter create: aTypeName given: anArrayOfAssociations     the handle (PBMutableObject) of the new entity
  aWriter update: aHandleOrVersion changes: anArrayOfAssociations
  aWriter link: aSource role: aName target: aTarget add: aBoolean

Each is one semantic operation of the session's transaction (PBTransaction >> _semanticOperation:): a refusal leaves
the transaction as it was. The session (semsession.st, S5-W) passes each write through the gate first
(PBSemanticWriteGate, every key enabled since phase 5, Task 16). The writer carries the whole of rc6's operations: the
version binding (_bound:record:type:, rc6 _bound), the end indexes and the maintained keys (PBEndIndex, _rekey:...,
rc6 _EndIndex and _rekey), the invariants of the operation (_checkOperation, rc6 _check_operation). The ER/UML additions of D84 are checked here (phase 5, Task 16; PBConstraints): an abstract or
complete type (_check_instantiable, at create, relate and reclassify), a disjoint one (_check_not_disjoint, at
reclassify), an enforced enumeration (_check_enumeration, at create and update) and a lifecycle (_check_transition,
at update); a bound is the commit's (PBConstraints checkBound:...). The migrations' storage keys and aliases (rc6 Schema.keys and
written_name) are Task 15's: a write names an element by its current name or an alias and stores it under its
storage key (_keys:fields:).

A record is a PBEntityRecord of the type's name (D110 approach B, decision P5-24): rc6 needs the semantic class of the
type in the process (_semantic_class, NotSupported otherwise); protoBaseST makes the record of the type from the
catalog, which needs no class (decision P5-32, deviations.md). Its state holds the fields given, in their order,
then each maintained aggregate of the type at the integer 0; a write keeps the order of the fields a record holds and
adds the new ones after them, as rc6's with_ does. The cell of a creation is named '<type>#<32 hexadecimal digits>'
(R260), from a fresh version-4 UUID."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/codec'.
Import from: 'protobase/collections'.
Import from: 'protobase/compose'.
Import from: 'protobase/statements'.
Import from: 'protobase/migrations'.
Import from: 'protobase/evaluate'.
Import from: 'protobase/entities'.
Import from: 'protobase/constraints'.
Import from: 'protobase/semsession'.

Object subclass: #PBEntityWriter instanceVariableNames: 'session reader'.

PBEntityWriter class >> new
  ^ PBUserError signal: 'An entity writer is made with PBEntityWriter on: aSemanticSession'.

PBEntityWriter class >> on: aSession
  (aSession isClassObject not and: [aSession isKindOf: PBSemanticSession]) ifFalse: [
    ^ PBValidationError signal: 'PBEntityWriter on: needs a PBSemanticSession, not ' , aSession printString].
  ^ self basicNew _setSession: aSession.

PBEntityWriter >> _setSession: aSession
  "Runs once, on a fresh instance."
  session isNil ifFalse: [^ PBUserError signal: 'PBEntityWriter is immutable'].
  session := aSession.
  reader := PBEntityReader on: aSession.
  ^ self.

PBEntityWriter >> session
  ^ session.

PBEntityWriter >> reader
  ^ reader.

PBEntityWriter >> schema
  ^ reader schema.

PBEntityWriter >> model
  ^ self schema model.

PBEntityWriter >> printOn: aStream
  aStream nextPutAll: 'PBEntityWriter('; print: session snapshot; nextPut: $).

"aBlock as one semantic operation of the session's transaction (rc6 _atomic): a session over a snapshot is refused
 first (read-only), then the transaction's state. The transaction's registry is resolved before the operation
 claims the transaction, as rc6's _atomic runs session._store() before its guard (rc6
 test_the_first_registry_build_of_a_transaction_holds_no_transaction_lock): building it may load module code, which
 never runs under a claim (phase 5, Task 11). The outermost operation checks the cells it wrote before it returns,
 still inside it (_checkOperation), so a refusal there undoes it."
PBEntityWriter >> _atomic: aBlock
  | tr outermost |
  tr := session _writingTransaction.
  outermost := tr _inSemanticOperation not.
  outermost ifTrue: [tr registry].
  ^ tr _semanticOperation: [| value |
    value := aBlock value.
    outermost ifTrue: [self _checkOperation].
    value].

"rc6 _check_operation (entities.py :2170): the entities whose cells the outermost operation wrote, read through the
 transaction, checked as check_constraints checks them with invariants and without cardinality (PBConstraints
 checkConstraints:...): the period of each record of a type with one (phase 5, Task 10) and the enforced invariants
 whose operands it changed, against each cell's value before the operation (PBTransaction _semanticBefore; phase 5,
 Task 11). The records are the stored ones, as rc6 reads them (tr.get_mutable)."
PBEntityWriter >> _checkOperation
  | tr before touched |
  tr := self _transaction.
  before := Dictionary new.
  touched := OrderedCollection new.
  tr _semanticBefore do: [:pair | | record |
    before at: pair first put: pair last.
    record := tr getMutable: pair first.
    record isNil ifFalse: [touched addLast: { pair first. record }]].
  touched isEmpty ifTrue: [^ self].
  PBConstraints checkConstraints: touched asArray model: self model reader: (reader conceptReader: self schema)
    before: before cardinality: false invariants: true.

PBEntityWriter >> _transaction
  ^ session _writingTransaction.

"Write the entity aHandle's record converted (a backfill, entities.py rewrite; phase 5, Task 15): read through the
 transaction (a CELL precondition), written when a migration converted it. Not a semantic operation (rc6 runs it
 outside _atomic): a raw write of the converted record. Answers whether it wrote."
PBEntityWriter >> rewrite: aHandle
  | tr stored record |
  tr := self _transaction.
  stored := tr getMutable: aHandle name.
  record := (self _record: aHandle where: 'backfill') first.
  record == stored ifTrue: [^ false].
  tr setMutable: aHandle name value: record.
  ^ true.

"=== the catalog, read for writes ==="

"The composed entity aTypeName (rc6 Schema.entity, with its texts)."
PBEntityWriter >> _entity: aTypeName
  | entity |
  entity := self schema _entity: aTypeName.
  entity isNil ifTrue: [
    ^ PBValidationError signal: 'The semantic catalog describes no type ' , (PBStatements repr: aTypeName)].
  (entity at: 'retired' ifAbsent: [false]) == true ifTrue: [
    ^ PBValidationError signal: 'The semantic catalog describes no current type ' , (PBStatements repr: aTypeName)
      , ': it is retired'].
  ^ entity.

"The current elements of aTypeName (attributes and roles, not retired), in the catalog's order (rc6 elements)."
PBEntityWriter >> _elementsOf: aTypeName
  ^ (self schema _members: aTypeName) reject: [:each | (each at: 'retired' ifAbsent: [false]) == true].

PBEntityWriter >> _element: aTypeName name: aName
  ^ self schema element: aTypeName name: aName.

"rc6 _kind: 'role', or the attribute's kind ('field', 'computed', 'computed_stored')."
PBEntityWriter >> _kindOf: anElement
  (anElement includesKey: 'target') ifTrue: [^ 'role'].
  ^ anElement at: 'kind' ifAbsent: ['field'].

PBEntityWriter >> _isRelationship: aTypeName
  | entity |
  entity := self schema _entity: aTypeName.
  ^ entity notNil and: [entity includesKey: 'roles'].

"Whether aTypeName is aSupertype or one of its subtypes (rc6 is_a, R280; PBSchema is:a:)."
PBEntityWriter >> _is: aTypeName a: aSupertype
  ^ self schema is: aTypeName a: aSupertype.

"The name a write by aName writes on aTypeName (rc6 written_name): a retired name is refused; an alias names its
 element while its rename is not complete, and is refused after (PBSchema writtenName:name:where:)."
PBEntityWriter >> _writtenName: aName type: aTypeName where: aWhere
  ^ self schema writtenName: aTypeName name: aName where: aWhere.

"aFields (Associations, current name -> value) keyed by storage key, as a record of aTypeName stores them (rc6
 Schema.keys): a migration may have moved an element off its name (an indexed rename keeps the old key, a change of
 value type moves it to a new one; D78)."
PBEntityWriter >> _keys: aTypeName fields: aFields
  ^ aFields collect: [:pair | (PBEndIndex storageKey: self schema type: aTypeName name: pair key) -> pair value].

"The maintained aggregates of aTypeName over its end anEnd: { name. tree } pairs (rc6 aggregates_over). The
 schema's part (PBSchema _aggregatesOf:over:, values phases 1-3, Task 11): an Array its readers never change."
PBEntityWriter >> _aggregatesOf: aTypeName over: anEnd
  ^ self schema _aggregatesOf: aTypeName over: anEnd.

"Whether aTypeName or one of its subtypes maintains an aggregate over its end anEnd (rc6 has_aggregates_over)."
PBEntityWriter >> _hasAggregates: aTypeName over: anEnd
  | schema subtypes i n |
  schema := self schema.
  (schema has: aTypeName) ifFalse: [^ false].
  subtypes := schema _subtypesOf: aTypeName.
  i := 1.
  n := subtypes size.
  [i <= n] whileTrue: [
    (schema _aggregatesOf: (subtypes at: i) over: anEnd) isEmpty ifFalse: [^ true].
    i := i + 1].
  ^ false.

"The one ends of aTypeName that have an inverse: where its versions are members (rc6 single_ends). The schema's
 part (PBSchema _singleEndsOf:): an Array its readers never change."
PBEntityWriter >> _singleEnds: aTypeName
  ^ self schema _singleEndsOf: aTypeName.

"=== cells ==="

"The identity handle of aValue (rc6 handle, its texts)."
PBEntityWriter >> _handle: aValue where: aWhere
  ^ reader _handle: aValue where: aWhere.

"{ the record of the entity aHandle, converted. its type name } in the transaction's view (rc6 record): the read
 records the cell's precondition."
PBEntityWriter >> _record: aHandle where: aWhere
  | schema record |
  schema := self schema.
  record := reader _record: aHandle where: aWhere schema: schema.
  record := reader convert: record entity: aHandle schema: schema.
  ^ { record. PBMigrations typeNameOf: record }.

"The value aRecord stores under aName, PBMissing default when it holds none (rc6 _stored_step)."
PBEntityWriter >> _stored: aName in: aRecord
  ^ aRecord _stateAt: aName ifAbsent: [PBMissing default].

"The identity handle a one end's stored value designates, or nil (rc6 _handle_of)."
PBEntityWriter >> _handleOf: aValue
  (aValue isClassObject not and: [aValue isKindOf: PBMutableObject]) ifTrue: [^ aValue].
  (PBExpressionEvaluator _isBoundReference: aValue) ifTrue: [^ aValue at: 'entity'].
  ^ nil.

"aRecord with aChanges (an Array of Associations): a new record of the same type and persisted parents, its fields in
 the record's order and the new ones after them (rc6 with_)."
PBEntityWriter >> _with: aRecord changes: aChanges
  | state out |
  state := aRecord state.
  out := OrderedCollection new.
  state keysAndValuesDo: [:name :value | out add: name -> value].
  aChanges do: [:change | | at |
    at := 0.
    1 to: out size do: [:i | (at = 0 and: [(out at: i) key = change key]) ifTrue: [at := i]].
    at = 0 ifTrue: [out add: change key -> change value] ifFalse: [out at: at put: change key -> change value]].
  ^ aRecord _pbMigratedWithState: (PBFrozenDict withAssociations: out asArray).

"The name of the cell a creation of aTypeName makes: '<type>#<32 hexadecimal digits>' of a fresh version-4 UUID
 (session.py _new_cell, R260)."
PBEntityWriter >> _newCell: aTypeName
  | out |
  out := WriteStream on: String new.
  out nextPutAll: aTypeName; nextPut: $#.
  _PBOidPool next do: [:byte |
    out nextPut: ('0123456789abcdef' at: byte // 16 + 1); nextPut: ('0123456789abcdef' at: byte \\ 16 + 1)].
  ^ out contents.

"Set the cell aHandle to aRecord in the transaction, remembered for the operation's undo first."
PBEntityWriter >> _set: aHandle record: aRecord
  | tr |
  tr := self _transaction.
  tr _noteSemanticWrite: aHandle name.
  tr setMutable: aHandle name value: aRecord.

"Write aNew in aHandle's cell and move the aggregates anOld contributed to (rc6 _write)."
PBEntityWriter >> _write: aHandle old: anOld new: aNew
  self _set: aHandle record: aNew.
  self _propagate: anOld new: aNew.

"=== maintained aggregates ==="

"aTree evaluated over aRecord through the session's reader (rc6 _evaluate)."
PBEntityWriter >> _evaluate: aTree on: aRecord
  ^ PBExpressionEvaluator evaluate: aTree element: aRecord reader: (reader conceptReader: self schema).

"What the member aRecord adds to the maintained aggregate aTree: its term where its where holds (1 for a count),
 else the int 0 (rc6 _contribution)."
PBEntityWriter >> _contribution: aTree member: aRecord
  | op where value |
  op := aTree at: 1.
  where := (op = 'sum' and: [aTree size > 3])
    ifTrue: [aTree at: 4]
    ifFalse: [(op = 'count' and: [aTree size > 2]) ifTrue: [aTree at: 3] ifFalse: [nil]].
  (where notNil and: [(PBExpressionEvaluator _truth: op value: (self _evaluate: where on: aRecord) what: 'its where') not])
    ifTrue: [^ 0].
  op = 'count' ifTrue: [^ 1].
  value := PBExpressionEvaluator _number: op value: (self _evaluate: (aTree at: 3) on: aRecord).
  ^ value == PBMissing default ifTrue: [0] ifFalse: [value].

"Whether aDelta is the zero of rc6's delta == 0 (an int or a decimal zero)."
PBEntityWriter >> _isZero: aDelta
  aDelta isClassObject ifTrue: [^ false].
  aDelta isInteger ifTrue: [^ aDelta = 0].
  (aDelta isKindOf: Decimal) ifTrue: [^ aDelta isFinite and: [aDelta coefficient = 0]].
  ^ false.

"The changes of aRecord's maintained aggregates over anEnd by aDeltaBlock value: tree (rc6 _moved): an aggregate the
 record does not store is seeded by one evaluation, plus the delta, or alone when isSettled."
PBEntityWriter >> _moved: aRecord type: aTypeName end: anEnd delta: aDeltaBlock settled: isSettled
  | changes |
  changes := OrderedCollection new.
  (self _aggregatesOf: aTypeName over: anEnd) do: [:pair | | delta stored |
    delta := aDeltaBlock value: pair last.
    (self _isZero: delta) ifFalse: [
      stored := self _stored: pair first in: aRecord.
      stored == PBMissing default
        ifTrue: [| seed |
          seed := PBExpressionEvaluator _number: (pair last at: 1) value: (self _evaluate: pair last on: aRecord).
          seed == PBMissing default ifTrue: [seed := 0].
          changes add: pair first -> (isSettled
            ifTrue: [seed]
            ifFalse: [PBExpressionEvaluator _arithmetic: '+' left: seed right: delta])]
        ifFalse: [changes add: pair first -> (PBExpressionEvaluator _arithmetic: '+' left: stored right: delta)]]].
  ^ changes asArray.

"An entity changed from anOld to aNew with the same roles: every maintained aggregate it is a member of moves by the
 change of its contribution, along its one ends (rc6 _propagate)."
PBEntityWriter >> _propagate: anOld new: aNew
  | typeName |
  typeName := PBMigrations typeNameOf: aNew.
  (self _singleEnds: typeName) do: [:element | | ownerHandle |
    ownerHandle := self _handleOf: (self _stored: (element at: 'name') in: aNew).
    (ownerHandle notNil and: [self _hasAggregates: (element at: 'target') over: (element at: 'inverse')]) ifTrue: [
      | found owner ownerType changes |
      found := self _record: ownerHandle where: (PBStatements repr: typeName) , '.' , (element at: 'name').
      owner := found first.
      ownerType := found last.
      changes := self _moved: owner type: ownerType end: (element at: 'inverse')
        delta: [:tree | PBExpressionEvaluator _arithmetic: '-'
          left: (self _contribution: tree member: aNew) right: (self _contribution: tree member: anOld)]
        settled: true.
      changes notEmpty ifTrue: [self _write: ownerHandle old: owner new: (self _with: owner changes: changes)]]].

"=== the many ends and their indexes ==="

"How the many end anEnd of aTypeName stores its members (rc6 Schema.end_index): the schema's part, built once per
 (owner, end) (PBSchema endIndexOf:end:, values phases 1-3, Task 10)."
PBEntityWriter >> _endIndex: aTypeName end: anEnd
  ^ self schema endIndexOf: aTypeName end: anEnd.

"The maintained-key ends (PBEndIndex) whose key reads the attribute anAttributeOrNil of an entity of aTypeName (the
 key's target), or whose key goes through the role aRoleOrNil of a member of aTypeName (rc6 Schema.keyed_ends); the
 types of the catalog in its order. The schema's part, built once per question (PBSchema
 keyedEndsOf:attribute:role:, values phases 1-3, Task 10): a ValueSequence, a value (Task 13c)."
PBEntityWriter >> _keyedEnds: aTypeName attribute: anAttributeOrNil role: aRoleOrNil
  ^ self schema keyedEndsOf: aTypeName attribute: anAttributeOrNil role: aRoleOrNil.

"A new collection for the end anInfo: a List when it is ordered, else a Set, with its indexes (rc6 _new_collection:
 a RangeIndex each)."
PBEntityWriter >> _newCollection: anInfo
  | collection |
  collection := anInfo ordered ifTrue: [self _transaction newList] ifFalse: [self _transaction newSet].
  anInfo indexes do: [:pair | collection := collection addIndex: (PBRangeIndex name: pair first path: pair last)].
  ^ collection.

"The maintained key of the member aRecord in the end anInfo (rc6 _key): role.attribute evaluated; an unknown or no
 value is no key (PBMissing default), as an index sees it (D83)."
PBEntityWriter >> _key: anInfo member: aRecord
  ^ self _asKey: (self _evaluate: { 'attr'. anInfo key first. anInfo key at: 2 } on: aRecord).

"rc6 _as_key."
PBEntityWriter >> _asKey: aValue
  (aValue == PBUnknown default or: [aValue == PBNoValue default]) ifTrue: [^ PBMissing default].
  ^ aValue.

"rc6 _same_key: both missing, or values of one kind that are equal (D28)."
PBEntityWriter >> _sameKey: anOld as: aNew
  (anOld == PBMissing default or: [aNew == PBMissing default]) ifTrue: [^ anOld == aNew].
  (PBRegistryRoots _pyTypeName: anOld) = (PBRegistryRoots _pyTypeName: aNew) ifFalse: [^ false].
  ^ [(PBKeys compare: anOld with: aNew) = 0] on: PBValidationError do: [:e | e return: anOld = aNew].

"The entry record of aRaw keyed aKey (rc6 _entry: a plain record of member, and key unless it is missing)."
PBEntityWriter >> _entry: aRaw key: aKey
  aKey == PBMissing default ifTrue: [^ self _transaction newObject: { 'member' -> aRaw }].
  ^ self _transaction newObject: { 'member' -> aRaw. 'key' -> aKey }.

"{ position (0-based, nil in a Set). the stored element } of the member aRaw in aCollection of the end anInfo, or nil
 (rc6 _find). An entry is compared by its member; rc6 looks an entry of a Set up through the key index when its key is
 known, which finds the same element (a member is in an end once)."
PBEntityWriter >> _find: aCollection info: anInfo raw: aRaw
  | position |
  aCollection isNil ifTrue: [^ nil].
  (anInfo entries not and: [(aCollection isKindOf: PBList) not]) ifTrue: [
    ^ (aCollection has: aRaw) ifTrue: [{ nil. aRaw }] ifFalse: [nil]].
  position := 0.
  aCollection do: [:element |
    (self _sameMember: (anInfo entries ifTrue: [element state at: 'member' ifAbsent: [nil]] ifFalse: [element]) as: aRaw)
      ifTrue: [^ { (aCollection isKindOf: PBList) ifTrue: [position] ifFalse: [nil]. element }].
    position := position + 1].
  ^ nil.

"Whether the stored member anElement is the member aRaw (rc6 _identity: a handle by its cell name, a record by its
 oid)."
PBEntityWriter >> _sameMember: anElement as: aRaw
  | one other |
  one := self _handleOf: anElement.
  other := self _handleOf: aRaw.
  (one notNil and: [other notNil]) ifTrue: [^ one name = other name].
  (one notNil or: [other notNil]) ifTrue: [^ false].
  ^ anElement = aRaw.

"aRecord with the member aRaw (whose record is aMember) added to or removed from its many end anEnd, and its
 aggregates over that end moved by the member's contribution (rc6 _with_member). A fresh member (an atom just
 created) is known not to be there."
PBEntityWriter >> _withMember: aRecord type: aTypeName end: anEnd raw: aRaw member: aMember add: isAdd
  ^ self _withMember: aRecord type: aTypeName end: anEnd raw: aRaw member: aMember add: isAdd fresh: false.

PBEntityWriter >> _withMember: aRecord type: aTypeName end: anEnd raw: aRaw member: aMember add: isAdd fresh: isFresh
  | info collection key found where sign changes |
  info := self _endIndex: aTypeName end: anEnd.
  info check.
  collection := self _stored: anEnd in: aRecord.
  (PBEntityReader _isUnset: collection) ifTrue: [collection := nil].
  key := info entries ifTrue: [self _key: info member: aMember] ifFalse: [PBMissing default].
  found := isFresh ifTrue: [nil] ifFalse: [self _find: collection info: info raw: aRaw].
  where := 'The end ' , (PBStatements repr: anEnd) , ' of ' , (PBStatements repr: aTypeName).
  isAdd
    ifTrue: [| element |
      found notNil ifTrue: [
        ^ PBValidationError signal: where , ' already holds ' , (PBExpressionEvaluator describeOperand: aRaw)].
      collection isNil ifTrue: [collection := self _newCollection: info].
      element := info entries ifTrue: [self _entry: aRaw key: key] ifFalse: [aRaw].
      collection := info ordered
        ifTrue: [collection appendLast: element]
        ifFalse: [collection add: element]]
    ifFalse: [
      found isNil ifTrue: [
        ^ PBValidationError signal: where , ': ' , (PBExpressionEvaluator describeOperand: aRaw)
          , ' is not linked to it'].
      collection := info ordered
        ifTrue: [collection removeAt: found first]
        ifFalse: [collection remove: found last]].
  sign := isAdd ifTrue: ['+'] ifFalse: ['-'].
  changes := self _moved: aRecord type: aTypeName end: anEnd
    delta: [:tree | PBExpressionEvaluator _arithmetic: sign left: 0 right: (self _contribution: tree member: aMember)]
    settled: false.
  ^ self _with: aRecord changes: { anEnd -> collection } , changes.

"Replace the entry of aRaw in anOwnerHandle's end anInfo keyed anOldKey by one keyed aNewKey (rc6 _rekey)."
PBEntityWriter >> _rekey: anOwnerHandle info: anInfo raw: aRaw old: anOldKey new: aNewKey
  | found owner collection entry |
  (self _sameKey: anOldKey as: aNewKey) ifTrue: [^ self].
  found := self _record: anOwnerHandle where: 're-key of ' , (PBStatements repr: anInfo owner) , '.' , anInfo end.
  owner := found first.
  collection := self _stored: anInfo end in: owner.
  found := self _find: ((PBEntityReader _isUnset: collection) ifTrue: [nil] ifFalse: [collection]) info: anInfo raw: aRaw.
  found isNil ifTrue: [
    ^ PBCorruptionError signal: 'The end ' , (PBStatements repr: anInfo end) , ' of ' , (PBStatements repr: anOwnerHandle name)
      , ' lacks the entry of ' , (PBExpressionEvaluator describeOperand: aRaw) , ', which its inverse end holds'].
  entry := self _entry: aRaw key: aNewKey.
  collection := anInfo ordered
    ifTrue: [collection setAt: found first value: entry]
    ifFalse: [(collection remove: found last) add: entry].
  self _set: anOwnerHandle record: (self _with: owner changes: { anInfo end -> collection }).

"The handle of the entity whose end anInfo holds the member aRecord, through the inverse (rc6 _owner_of)."
PBEntityWriter >> _ownerOf: anInfo member: aRecord
  ^ self _handleOf: (self _stored: anInfo inverse in: aRecord).

"=== writing ==="

"{ handle. record. type name } of the target aValue of the role anElement, checked with is_a (rc6 _target, R280)."
PBEntityWriter >> _target: anElement value: aValue where: aWhere
  | handle found |
  handle := self _handle: aValue where: aWhere.
  found := self _record: handle where: aWhere.
  (self _is: found last a: (anElement at: 'target')) ifFalse: [
    ^ PBValidationError signal: aWhere , ': the target ' , (PBStatements repr: handle name) , ' is a '
      , (PBStatements repr: found last) , ', not a ' , (PBStatements repr: (anElement at: 'target'))
      , ' (or one of its subtypes)'].
  ^ { handle. found first. found last }.

"The role aName of aTypeName that link and create write (rc6 _role, its texts)."
PBEntityWriter >> _role: aTypeName name: aName where: aWhere
  | element |
  element := self _element: aTypeName name: aName.
  (element isNil or: [(element includesKey: 'target') not]) ifTrue: [
    ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: aTypeName) , ' has no role '
      , (PBStatements repr: aName)].
  (element at: 'participant' ifAbsent: [false]) == true ifTrue: [
    ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: aName) , ' is a role of the relationship '
      , (PBStatements repr: aTypeName) , '; it is set by relate'].
  (self _isRelationship: (element at: 'target')) ifTrue: [
    ^ PBValidationError signal: aWhere , ': the end ' , (PBStatements repr: aName) , ' of '
      , (PBStatements repr: aTypeName) , ' holds atoms of the relationship '
      , (PBStatements repr: (element at: 'target')) , '; create them with relate'].
  ^ element.

"{ the fields (Associations, in the given order). the roles ({ name. element. value }) } of aPairs given to a creation
 of aTypeName; what is never written and a missing required field are refused (rc6 _fields)."
PBEntityWriter >> _fields: aTypeName given: aPairs where: aWhere
  | fields linked givenNames missing |
  fields := OrderedCollection new.
  linked := OrderedCollection new.
  givenNames := aPairs collect: [:pair | pair key].
  aPairs do: [:pair | | name element kind value |
    name := self _writtenName: pair key type: aTypeName where: aWhere.
    (name ~= pair key and: [givenNames includes: name]) ifTrue: [
      ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: pair key) , ' is an alias of '
        , (PBStatements repr: name) , '; give one of them'].
    element := self _element: aTypeName name: name.
    element isNil ifTrue: [
      ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: aTypeName) , ' has no attribute or role '
        , (PBStatements repr: name)].
    kind := self _kindOf: element.
    kind = 'role' ifTrue: [linked add: { name. element. pair value }].
    kind = 'field' ifTrue: [
      value := pair value.
      PBConstraints checkAbsence: value element: element type: aTypeName where: aWhere.
      value := PBConstraints checkValueType: value element: element type: aTypeName model: self model
        where: aWhere cell: nil.
      PBConstraints checkEnumeration: value element: element type: aTypeName model: self model where: aWhere cell: nil.
      fields add: name -> value].
    kind = 'computed_stored' ifTrue: [
      ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: name) , ' of ' , (PBStatements repr: aTypeName)
        , ' is a maintained aggregate; it is never written'].
    (#('role' 'field' 'computed_stored') includes: kind) ifFalse: [
      ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: name) , ' of ' , (PBStatements repr: aTypeName)
        , ' is computed; it is never written']].
  missing := PBConstraints requiredMissing: (self _elementsOf: aTypeName)
    values: [:name | | found |
      found := fields detect: [:a | a key = name] ifNone: [nil].
      found isNil ifTrue: [PBMissing default] ifFalse: [found value]]
    names: nil.
  missing notEmpty ifTrue: [
    ^ PBConstraints missingRequired: missing type: aTypeName
      text: aWhere , ': ' , (PBStatements repr: aTypeName) , ' has the required fields '
        , (PBConstraints pyNames: missing) , ' with no value; required fields are given at creation'
      cell: nil].
  ^ { fields asArray. linked asArray }.

"The maintained aggregates of a new record of aTypeName, each the integer 0 (rc6 _initial_aggregates)."
PBEntityWriter >> _initialAggregates: aTypeName where: aWhere
  | out |
  out := OrderedCollection new.
  (self _elementsOf: aTypeName) do: [:element |
    (element at: 'kind' ifAbsent: [nil]) = 'computed_stored' ifTrue: [| over |
      over := self _element: aTypeName name: (((element at: 'expression') at: 'ast') at: 2).
      (((self _isRelationship: aTypeName) and: [((self schema _entity: aTypeName) at: 'identified' ifAbsent: [false]) ~~ true])
          or: [over isNil or: [PBEntityReader isSingleEnd: over]]) ifTrue: [
        ^ PBNotSupportedError signal: aWhere , ': the maintained aggregate ' , (PBStatements repr: (element at: 'name'))
          , ' of ' , (PBStatements repr: aTypeName) , ' is maintained over a many end of an entity or of an identified '
          , 'relationship only (the atoms of another relationship never change)'].
      out add: (element at: 'name') -> 0]].
  ^ out asArray.

"Refuse a link that would overwrite a one end, or that is already there; an unlink of what is not linked (rc6
 _check_end). anOtherOrNil nil is the new entity being created (never linked yet)."
PBEntityWriter >> _checkEnd: aRecord type: aTypeName element: anElement other: anOtherOrNil add: isAdd where: aWhere
  | name current found info |
  name := anElement at: 'name'.
  current := self _stored: name in: aRecord.
  (PBEntityReader isSingleEnd: anElement) ifTrue: [| linked |
    linked := self _handleOf: current.
    (isAdd and: [linked notNil]) ifTrue: [
      ^ PBValidationError signal: aWhere , ': the end ' , (PBStatements repr: name) , ' of ' , (PBStatements repr: aTypeName)
        , ' is linked to ' , (PBStatements repr: linked name) , '; unlink it first'].
    (isAdd not and: [linked isNil or: [linked name ~= anOtherOrNil name]]) ifTrue: [
      ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: anOtherOrNil name) , ' is not linked to the end '
        , (PBStatements repr: name) , ' of ' , (PBStatements repr: aTypeName)].
    ^ self].
  info := self _endIndex: aTypeName end: name.
  info check.
  anOtherOrNil isNil ifTrue: [^ self].
  found := self _find: ((PBEntityReader _isUnset: current) ifTrue: [nil] ifFalse: [current]) info: info raw: anOtherOrNil.
  (isAdd and: [found notNil]) ifTrue: [
    ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: anOtherOrNil name) , ' is already linked to the end '
      , (PBStatements repr: name) , ' of ' , (PBStatements repr: aTypeName)].
  (isAdd not and: [found isNil]) ifTrue: [
    ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: anOtherOrNil name) , ' is not linked to the end '
      , (PBStatements repr: name) , ' of ' , (PBStatements repr: aTypeName)].

"Set (isAdd) or clear the end anElement of aHandle to anOther (rc6 _set_end). A one end is written in place and the
 maintained keys that go through it are re-keyed (keyed_ends by role); a role bound by version records the bound
 version of the other end (_bound:record:type:, rc6 _bound); a many end through _withMember:, whose aggregates move."
PBEntityWriter >> _setEnd: aHandle element: anElement other: anOther add: isAdd
  | found record typeName name new rekeys |
  found := self _record: aHandle where: 'link'.
  record := found first.
  typeName := found last.
  name := anElement at: 'name'.
  (PBEntityReader isSingleEnd: anElement) ifFalse: [| member |
    member := (self _record: anOther where: 'link') first.
    ^ self _write: aHandle old: record
      new: (self _withMember: record type: typeName end: name raw: anOther member: member add: isAdd)].
  new := self _with: record changes: { name -> (isAdd
    ifTrue: [(anElement at: 'binding' ifAbsent: ['identity']) = 'version'
      ifTrue: [| other | other := self _record: anOther where: 'link'. self _bound: anOther record: other first type: other last]
      ifFalse: [anOther]]
    ifFalse: [nil]) }.
  rekeys := OrderedCollection new.
  (self _keyedEnds: typeName attribute: nil role: name) do: [:info |
    "the membership itself changes: the add or remove keys it"
    info inverse = name ifFalse: [| owner |
      owner := self _ownerOf: info member: new.
      owner notNil ifTrue: [rekeys addLast: { owner. info. self _key: info member: record. self _key: info member: new }]]].
  self _set: aHandle record: new.
  rekeys do: [:each | self _rekey: (each at: 1) info: (each at: 2) raw: aHandle old: (each at: 3) new: (each at: 4)].

"rc6 _same_fields: whether the records aOne and anOther of aTypeName hold equal fields (values_equal over the storage
 key of each current field; roles, ends and maintained aggregates are not fields)."
PBEntityWriter >> _sameFields: aTypeName of: aOne and: anOther
  ^ ((self _elementsOf: aTypeName) select: [:e | (self _kindOf: e) = 'field']) allSatisfy: [:e | | key |
    key := PBEndIndex storageKey: self schema type: aTypeName name: (e at: 'name').
    (PBKeys compare: (PBExpressionEvaluator storedStep: aOne name: key)
      with: (PBExpressionEvaluator storedStep: anOther name: key)) = 0].

"rc6 _bound (entities.py :1266): the value a version-bound role stores for aHandle, whose record in the transaction's
 view is aRecord (read with getMutable:, so its precondition validates the committed record at commit): a bound
 reference { entity. version }. The rule is history-free: the committed record while the fields equal it; otherwise
 the record kept for the transaction while the fields equal it; otherwise aRecord, kept from then on (a
 compare-and-set of the transaction's field version, undone with the operation)."
PBEntityWriter >> _bound: aHandle record: aRecord type: aTypeName
  | tr committed |
  tr := self _transaction.
  committed := tr snapshotMutable: aHandle name.
  (committed notNil and: [self _sameFields: aTypeName of: (reader convert: committed entity: nil schema: self schema) and: aRecord])
    ifTrue: [^ self _reference: aHandle version: committed].
  [| kept |
   kept := tr semanticFieldVersion: aHandle name.
   (kept notNil and: [self _sameFields: aTypeName of: kept and: aRecord]) ifTrue: [^ self _reference: aHandle version: kept].
   (tr setSemanticFieldVersion: aHandle name expected: kept record: aRecord) == aRecord ifTrue: [
     ^ self _reference: aHandle version: aRecord]] repeat.

PBEntityWriter >> _reference: aHandle version: aRecord
  ^ PBFrozenDict withAssociations: { 'entity' -> aHandle. 'version' -> aRecord }.

"Both ends of a link (rc6 _apply_link)."
PBEntityWriter >> _applyLink: aSource element: anElement target: aTarget add: isAdd
  | inverse |
  self _setEnd: aSource element: anElement other: aTarget add: isAdd.
  inverse := anElement at: 'inverse' ifAbsent: [nil].
  inverse isNil ifTrue: [^ self].
  self _setEnd: aTarget
    element: (self _element: (self _record: aTarget where: 'link') last name: inverse)
    other: aSource add: isAdd.

"=== the operations ==="

"Create an entity of aTypeName with the fields and one roles aPairs (Associations, in order) and answer its handle
 (rc6 Operations.create)."
PBEntityWriter >> create: aTypeName given: aPairs
  ^ self _atomic: [self _create: aTypeName given: aPairs asArray].

"create:given:, answering the new entity's version, read inside the same operation (decision P5-32): read after the
 operation, another thread's operation could refuse the read after the create had happened, and a caller that retries
 a refused call would create the entity twice."
PBEntityWriter >> createVersion: aTypeName given: aPairs
  ^ self _atomic: [reader versionAt: (self _create: aTypeName given: aPairs asArray) name].

PBEntityWriter >> _create: aTypeName given: aPairs
  | where entity split links state handle |
  where := 'create(' , (PBStatements repr: aTypeName) , ')'.
  entity := self _entity: aTypeName.
  (entity includesKey: 'roles') ifTrue: [
    ^ PBValidationError signal: where , ': ' , (PBStatements repr: aTypeName)
      , ' is a relationship; its atoms are created with relate'].
  PBConstraints checkInstantiable: aTypeName entity: entity model: self model where: where.
  "rc6 _semantic_class needs the type's class in the process: protoBaseST needs none (decision P5-32)."
  split := self _fields: aTypeName given: aPairs where: where.
  links := split last collect: [:each | | element |
    element := self _role: aTypeName name: each first where: where.
    (PBEntityReader isSingleEnd: element) ifFalse: [
      ^ PBValidationError signal: where , ': ' , (PBStatements repr: each first)
        , ' is a many end; link its members after the creation'].
    { element. self _target: element value: (each at: 3) where: where , ', ' , each first }].
  links do: [:each | | element target inverse |
    element := each first.
    target := each last.
    inverse := element at: 'inverse' ifAbsent: [nil].
    inverse isNil ifFalse: [
      self _checkEnd: (target at: 2) type: (target at: 3) element: (self _element: (target at: 3) name: inverse)
        other: nil add: true where: where , ', ' , (element at: 'name')]].
  state := (self _keys: aTypeName fields: split first) , (self _initialAggregates: aTypeName where: where).
  handle := PBMutableObject name: (self _newCell: aTypeName).
  self _transaction _noteSemanticWrite: handle name.
  self _transaction newMutable: handle name
    value: (PBEntityRecord typeName: aTypeName state: (PBFrozenDict withAssociations: state) parents: nil).
  links do: [:each | self _applyLink: handle element: each first target: each last first add: true].
  ^ handle.

"Change fields of the entity aHandleOrVersion (rc6 Operations.update): its maintained aggregates' owners move by
 deltas."
PBEntityWriter >> update: aHandleOrVersion changes: aPairs
  ^ self _atomic: [self _update: aHandleOrVersion changes: aPairs asArray].

PBEntityWriter >> _update: aHandleOrVersion changes: aPairs
  | handle where found old typeName changes missing new rekeys |
  handle := self _handle: aHandleOrVersion where: 'update'.
  where := 'update(' , (PBStatements repr: handle name) , ')'.
  found := self _record: handle where: where.
  old := found first.
  typeName := found last.
  changes := OrderedCollection new.
  aPairs do: [:pair | | name |
    name := self _writtenName: pair key type: typeName where: where.
    (changes anySatisfy: [:a | a key = name]) ifTrue: [
      ^ PBValidationError signal: where , ': ' , (PBStatements repr: pair key) , ' and ' , (PBStatements repr: name)
        , ' name one attribute; give one of them'].
    changes add: name -> pair value].
  1 to: changes size do: [:i | | name element kind value |
    name := (changes at: i) key.
    element := self _element: typeName name: name.
    element isNil ifTrue: [
      ^ PBValidationError signal: where , ': ' , (PBStatements repr: typeName) , ' has no attribute or role '
        , (PBStatements repr: name)].
    kind := self _kindOf: element.
    (kind = 'role' and: [(element at: 'participant' ifAbsent: [false]) == true]) ifTrue: [
      ^ PBValidationError signal: where , ': ' , (PBStatements repr: name) , ' is a role of the relationship '
        , (PBStatements repr: typeName) , ', and an atom keeps its roles (a new one would move it between ends): '
        , 'unrelate it and relate a new atom'].
    kind = 'role' ifTrue: [
      ^ PBValidationError signal: where , ': ' , (PBStatements repr: name) , ' is a role of '
        , (PBStatements repr: typeName) , '; change it with link and unlink'].
    kind = 'field' ifFalse: [
      ^ PBValidationError signal: where , ': ' , (PBStatements repr: name) , ' of ' , (PBStatements repr: typeName)
        , ' is ' , (kind = 'computed_stored' ifTrue: ['a maintained aggregate'] ifFalse: ['computed'])
        , '; it is never written'].
    value := (changes at: i) value.
    PBConstraints checkAbsence: value element: element type: typeName where: where.
    value := PBConstraints checkValueType: value element: element type: typeName model: self model
      where: where cell: handle name.
    PBConstraints checkEnumeration: value element: element type: typeName model: self model where: where
      cell: handle name.
    (PBStatements _truthy: (element at: 'transitions' ifAbsent: [nil])) ifTrue: [
      PBConstraints checkTransition: (self _evaluate: { 'attr'. name } on: old) to: value element: element
        type: typeName where: where cell: handle name].
    changes at: i put: name -> value].
  changes isEmpty ifTrue: [^ nil].
  missing := PBConstraints requiredMissing: (self _elementsOf: typeName)
    values: [:name | (changes detect: [:a | a key = name]) value]
    names: (changes collect: [:a | a key]) asArray.
  missing notEmpty ifTrue: [
    ^ PBConstraints missingRequired: missing type: typeName
      text: where , ': ' , (PBConstraints pyNames: missing) , ' of ' , (PBStatements repr: typeName)
        , ' are required; a write cannot leave them without a value'
      cell: handle name].
  new := self _with: old changes: (self _keys: typeName fields: changes asArray).
  rekeys := OrderedCollection new.
  changes do: [:change | | name |
    name := change key.
    (self _keyedEnds: typeName attribute: name role: nil) do: [:info | | back members backInfo oldKey newKey |
      back := (self _element: info memberType name: info key first) at: 'inverse'.
      members := self _stored: back in: old.
      backInfo := self _endIndex: typeName end: back.
      oldKey := self _asKey: (self _evaluate: { 'attr'. name } on: old).
      newKey := self _asKey: (self _evaluate: { 'attr'. name } on: new).
      (PBEntityReader _isUnset: members) ifFalse: [
        members do: [:element | | raw member owner |
          raw := backInfo entries ifTrue: [element state at: 'member'] ifFalse: [element].
          member := (PBExpressionEvaluator _isAtom: raw) ifTrue: [raw] ifFalse: [(self _record: raw where: where) first].
          owner := self _ownerOf: info member: member.
          owner notNil ifTrue: [rekeys addLast: { owner. info. raw. oldKey. newKey }]]]]].
  self _write: handle old: old new: new.
  rekeys do: [:each | self _rekey: (each at: 1) info: (each at: 2) raw: (each at: 3) old: (each at: 4) new: (each at: 5)].
  ^ nil.

"Reclassify the entity aHandleOrVersion as aTypeName (rc6 Operations.reclassify, entities.py :2017; phase 5, Task
 14): a new record of aTypeName in the same cell holding the same state and persisted parents. aTypeName is an entity
 type the cell's type is, or a supertype of (the cell is named for a type and holds an entity of it or of a subtype);
 the record holds only what aTypeName declares, and every required field of it (a default does not count: a
 reclassification keeps only what the record stores); each end of the current type with an inverse links a type
 aTypeName is; a link without an inverse into the entity whose declared target the current type satisfies and
 aTypeName does not refuses it (_checkInbound:...). The same type writes nothing. An abstract or complete aTypeName, and one disjoint with a type of the current
 type's linearization, are refused (rc6 _check_instantiable and _check_not_disjoint; phase 5, Task 16)."
PBEntityWriter >> reclassify: aHandleOrVersion as: aTypeName
  ^ self _atomic: [self _reclassify: aHandleOrVersion as: aTypeName].

PBEntityWriter >> _reclassify: aHandleOrVersion as: aTypeName
  | handle where found record current entity cellType declared state stray missing new schema |
  handle := self _handle: aHandleOrVersion where: 'reclassify'.
  where := 'reclassify(' , (PBStatements repr: handle name) , ', ' , (PBStatements repr: aTypeName) , ')'.
  found := self _record: handle where: where.
  record := found first.
  current := found last.
  schema := self schema.
  entity := self _entity: aTypeName.
  (entity includesKey: 'roles') ifTrue: [
    ^ PBValidationError signal: where , ': ' , (PBStatements repr: aTypeName)
      , ' is a relationship; an entity is reclassified as an entity type'].
  cellType := (PBMigrations cellTypeName: handle name) ifNil: [''].
  (self _is: aTypeName a: cellType) ifFalse: [
    ^ PBValidationError signal: where , ': the cell is named for ' , (PBStatements repr: cellType)
      , ', and holds an entity of that type or one of its subtypes; ' , (PBStatements repr: aTypeName) , ' is not one'].
  aTypeName = current ifTrue: [^ nil].
  PBConstraints checkInstantiable: aTypeName entity: entity model: self model where: where.
  PBConstraints checkNotDisjoint: current to: aTypeName model: self model where: where.
  declared := Set new.
  (self _elementsOf: aTypeName) do: [:element |
    declared add: (PBEndIndex storageKey: schema type: aTypeName name: (element at: 'name'))].
  state := record state.
  stray := (state keys asArray reject: [:key |
    (declared includes: key) or: [(self class lineageKeys includes: key) or: [PBObject parentsApiNames includes: key]]]).
  stray isEmpty ifFalse: [
    ^ PBValidationError signal: where , ': the record holds ' , (PBConstraints pyNames: (_PBNames sorted: stray))
      , ', which ' , (PBStatements repr: aTypeName) , ' does not declare; a reclassification keeps every stored value'].
  missing := ((self _elementsOf: aTypeName) select: [:element | | value |
    ((element includesKey: 'target') not and: [(element at: 'kind' ifAbsent: ['field']) = 'field'
      and: [(element at: 'required' ifAbsent: [false]) == true]])
      and: [value := self _stored: (PBEndIndex storageKey: schema type: aTypeName name: (element at: 'name')) in: record.
        PBEntityReader _isUnset: value]]) collect: [:element | element at: 'name'].
  missing isEmpty ifFalse: [
    missing := _PBNames sorted: missing asArray.
    ^ PBConstraints missingRequired: missing type: aTypeName
      text: where , ': ' , (PBStatements repr: aTypeName) , ' requires ' , (PBConstraints pyNames: missing)
        , ', which the record does not hold'
      cell: handle name].
  (self _elementsOf: current) do: [:element | | inverse back |
    inverse := (element includesKey: 'target') ifTrue: [element at: 'inverse' ifAbsent: [nil]] ifFalse: [nil].
    back := inverse isNil ifTrue: [nil] ifFalse: [self _element: (element at: 'target') name: inverse].
    (back notNil and: [(self _is: aTypeName a: (back at: 'target')) not]) ifTrue: [
      ^ PBValidationError signal: where , ': the end ' , (PBStatements repr: (element at: 'name'))
        , ' is the inverse of ' , (element at: 'target') , '.' , inverse , ', which links a '
        , (PBStatements repr: (back at: 'target')) , '; ' , (PBStatements repr: aTypeName) , ' is not one']].
  (self _is: aTypeName a: current) ifFalse: [
    self _checkInbound: handle current: current type: aTypeName where: where].
  new := (PBEntityRecord typeName: aTypeName state: state parents: record _persistedParents)
    _publishStorage: record _storage.
  self _set: handle record: new.
  ^ nil.

"LINEAGE_KEYS (entities.py :1072): the keys a record holds its lineage links under (validtime.st)."
PBEntityWriter class >> lineageKeys
  ^ #('~predecessors' '~successors').

"Whether an entity of aCurrent satisfies the declared target aTarget and one of aTypeName does not (rc6 _stops)."
PBEntityWriter >> _stops: aCurrent type: aTypeName target: aTarget
  ^ (self _is: aCurrent a: aTarget) and: [(self _is: aTypeName a: aTarget) not].

"rc6 _check_inbound (entities.py :2060): refuse the reclassification of aHandle from aCurrent to aTypeName (not a
 subtype of aCurrent) while a link without an inverse designates it through an end or a role whose declared target
 aCurrent satisfies and aTypeName does not (the links with an inverse are checked through the entity's own ends).
 Only the cells that can hold such a link are read, each through the transaction (a CELL precondition), with the
 cell names (CELL_NAMES): a link committed concurrently conflicts the reclassification."
PBEntityWriter >> _checkInbound: aHandle current: aCurrent type: aTypeName where: aWhere
  | entities broken tr names schema |
  schema := self schema.
  entities := self model at: 'entities'.
  broken := OrderedCollection new.
  (PBCatalogModel _keysOf: entities) do: [:owner | | entity |
    entity := entities at: owner.
    (((entity at: 'retired' ifAbsent: [false]) == true) or: [PBComposition atomsInEnds: entity]) ifFalse: [
      (self _elementsOf: owner) do: [:element | | target |
        ((element includesKey: 'target') and: [(PBStatements _truthy: (element at: 'inherited_from' ifAbsent: [nil])) not])
          ifTrue: [
            target := element at: 'target'.
            ((self _isRelationship: target) and: [(PBComposition atomsInEnds: (entities at: target))])
              ifTrue: [
                ((entities at: target) at: 'roles' ifAbsent: [#()]) do: [:role |
                  ((PBStatements _truthy: (role at: 'inverse' ifAbsent: [nil]))
                      or: [(role at: 'name') = (element at: 'inverse' ifAbsent: [nil])]) ifFalse: [
                    (self _stops: aCurrent type: aTypeName target: (role at: 'target')) ifTrue: [
                      broken addLast: { owner. element at: 'name'. role at: 'name'. role at: 'target' }]]]]
              ifFalse: [
                ((PBStatements _truthy: (element at: 'inverse' ifAbsent: [nil])) not
                    and: [self _stops: aCurrent type: aTypeName target: target]) ifTrue: [
                  broken addLast: { owner. element at: 'name'. nil. target }]]]]]].
  broken isEmpty ifTrue: [^ self].
  tr := self _transaction.
  names := tr mutableNames.
  broken do: [:each | | owner end role target holders prefixes |
    owner := each at: 1. end := each at: 2. role := each at: 3. target := each at: 4.
    holders := self schema _subtypesOf: owner.
    prefixes := Set new.
    holders do: [:kind | prefixes addAll: (PBComposition linearizationOf: kind in: self model)].
    names do: [:name | | stored record |
      (prefixes includes: (PBMigrations cellTypeName: name)) ifTrue: [
        stored := tr getMutable: name.
        (self _holders: holders include: (PBMigrations typeNameOf: stored)) ifTrue: [
          record := reader convert: stored entity: (PBMutableObject name: name) schema: schema.
          ((self _linked: (self _stored: (PBEndIndex storageKey: schema type: owner name: end) in: record) role: role)
              anySatisfy: [:found | found name = aHandle name]) ifTrue: [
            ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: name) , ' links it through ' , owner , '.'
              , end , (role isNil ifTrue: [''] ifFalse: ['.' , role]) , ', which designates a '
              , (PBStatements repr: target) , ', and ' , (PBStatements repr: aTypeName) , ' is not one; unlink it first']]]]].
  ^ self.

"Whether the Array aHolders (the owner's subtypes, the schema's shared part 'subtypes <type>') holds aTypeName, by
 equality, as includes: answers: an index loop, since includes: on an Array costs a mutable-table entry per call
 (V-27). Not is:a:, whose has: test would refuse a retired owner (phase 2 review, deferred item 9)."
PBEntityWriter >> _holders: aHolders include: aTypeName
  | i n |
  i := 1.
  n := aHolders size.
  [i <= n] whileTrue: [
    (aHolders at: i) = aTypeName ifTrue: [^ true].
    i := i + 1].
  ^ false.

"The handles a stored end value designates (rc6 _linked): the handle of a one end (bound or not), the members of a
 collection (entries unwrapped); with aRoleOrNil, the value of that role of each relationship atom it holds."
PBEntityWriter >> _linked: aValue role: aRoleOrNil
  | members |
  (PBEntityReader _isUnset: aValue) ifTrue: [^ #()].
  members := (aValue isClassObject not and: [(aValue isKindOf: PBList) or: [(aValue isKindOf: PBSet)
      or: [aValue isKindOf: PBIndexedCollection]]])
    ifTrue: [| out | out := OrderedCollection new. aValue do: [:e | out addLast: (PBExpressionEvaluator unwrapEntry: e)]. out asArray]
    ifFalse: [{ aValue }].
  aRoleOrNil isNil ifFalse: [
    members := (members select: [:m | PBExpressionEvaluator _isAtom: m]) collect: [:m | self _stored: aRoleOrNil in: m]].
  ^ (members collect: [:m | self _handleOf: m]) reject: [:h | h isNil].

"Link (isAdd) or unlink aTarget to the role aRole of aSource: both ends and every maintained aggregate along the
 inverses (rc6 Operations.link)."
PBEntityWriter >> link: aSource role: aRole target: aTarget add: isAdd
  ^ self _atomic: [self _link: aSource role: aRole target: aTarget add: isAdd].

PBEntityWriter >> _link: aSource role: aRole target: aTarget add: isAdd
  | verb handle where found record typeName element other inverse |
  verb := isAdd ifTrue: ['link'] ifFalse: ['unlink'].
  handle := self _handle: aSource where: verb.
  where := verb , '(' , (PBStatements repr: handle name) , ', ' , (PBStatements repr: aRole) , ')'.
  found := self _record: handle where: where.
  record := found first.
  typeName := found last.
  element := self _role: typeName name: (self _writtenName: aRole type: typeName where: where) where: where.
  other := self _target: element value: aTarget where: where.
  self _checkEnd: record type: typeName element: element other: other first add: isAdd where: where.
  inverse := element at: 'inverse' ifAbsent: [nil].
  inverse isNil ifFalse: [
    self _checkEnd: (other at: 2) type: (other at: 3) element: (self _element: (other at: 3) name: inverse)
      other: handle add: isAdd where: where].
  self _applyLink: handle element: element target: other first add: isAdd.
  ^ nil.

"=== relationships, identity, valid time and lineage (phase 5, Task 10) ===

 proto_db v2.0.0rc6 semantic/entities.py Operations.relate :1731, supersede :1775, link_lineage :1835, unrelate
 :1877, _unrelate_identified :1953, _atom_ends :1989; lineage_links :1075, with_links :1082. A relationship atom
 without identity is a record held in the ends of its roles' targets (the inverse end of each role); an atom of an
 identified relationship (D108) lives in a cell of its own, which the ends hold the handle of. The invariants of an
 atom are checked here (PBConstraints checkAtom:..., rc6 check_atom), a role bound by version records its bound version
 (_bound:record:type:, rc6 _bound), and an abstract or complete relationship is refused (_check_instantiable)."

"Create an atom of the relationship aTypeName with every role and its fields aPairs (Associations, in order), add it
 to the end at each role's inverse, and answer its version (rc6 Operations.relate): an identified atom's version has
 the handle of its new cell as its entity."
PBEntityWriter >> relate: aTypeName given: aPairs
  ^ self _atomic: [self _relate: aTypeName given: aPairs asArray].

PBEntityWriter >> _relate: aTypeName given: aPairs
  | where entity split fields linked roles missing stray identified aggregates values owners holders atom member handle |
  where := 'relate(' , (PBStatements repr: aTypeName) , ')'.
  entity := self _entity: aTypeName.
  (entity includesKey: 'roles') ifFalse: [
    ^ PBValidationError signal: where , ': ' , (PBStatements repr: aTypeName)
      , ' is not a relationship; create it with create'].
  PBConstraints checkInstantiable: aTypeName entity: entity model: self model where: where.
  "rc6 _semantic_class needs the type's class in the process: protoBaseST needs none (decision P5-32)."
  split := self _fields: aTypeName given: aPairs where: where.
  fields := split first.
  linked := split last.
  roles := ((entity at: 'roles') asArray collect: [:role | role at: 'name']) asArray.
  missing := roles reject: [:name | linked anySatisfy: [:each | each first = name]].
  missing notEmpty ifTrue: [
    ^ PBValidationError signal: where , ': every role of a relationship is given; ' , (PBConstraints pyNames: missing)
      , ' are missing'].
  stray := (linked collect: [:each | each first]) reject: [:name | roles includes: name].
  stray notEmpty ifTrue: [
    ^ PBValidationError signal: where , ': ' , (PBConstraints pyNames: stray asArray) , ' are ends of '
      , (PBStatements repr: aTypeName) , ', not its roles; a relationship atom is created with its roles and fields'].
  identified := (entity at: 'identified' ifAbsent: [false]) == true.
  aggregates := self _initialAggregates: aTypeName where: where.
  values := OrderedCollection new.
  owners := OrderedCollection new.
  holders := OrderedCollection new.
  roles do: [:name | | element target inverse |
    element := self _element: aTypeName name: name.
    target := self _target: element value: ((linked detect: [:each | each first = name]) at: 3)
      where: where , ', ' , name.
    holders addLast: target first.
    values addLast: name -> ((element at: 'binding' ifAbsent: [nil]) = 'version'
      ifTrue: [self _bound: target first record: (target at: 2) type: (target at: 3)]
      ifFalse: [target first]).
    inverse := element at: 'inverse' ifAbsent: [nil].
    inverse isNil ifFalse: [
      (self _endIndex: (target at: 3) end: inverse) check.
      owners addLast: { target first. inverse }]].
  atom := PBEntityRecord typeName: aTypeName
    state: (PBFrozenDict withAssociations: (self _keys: aTypeName fields: fields) , values asArray
      , (identified ifTrue: [aggregates] ifFalse: [#()]))
    parents: nil.
  "A rule the model calls structural holds on every atom: an atom never changes, so its invariants are checked here,
   where it is created, and again at the commit that adds it (PBConstraints checkRelationshipInvariants:). The error
   names the entity of the atom's first role (an atom has no identity of its own). An identified atom is a cell: the
   operation checks it as it checks an entity it writes (D108)."
  identified ifFalse: [
    PBConstraints checkAtom: atom relationship: aTypeName cell: holders first name
      model: self model reader: (reader conceptReader: self schema)].
  identified
    ifTrue: [
      handle := PBMutableObject name: (self _newCell: aTypeName).
      self _transaction _noteSemanticWrite: handle name.
      self _transaction newMutable: handle name value: atom.
      member := handle]
    ifFalse: [member := atom].
  owners do: [:pair | | found |
    found := self _record: pair first where: where.
    self _write: pair first old: found first
      new: (self _withMember: found first type: found last end: pair last raw: member member: atom add: true fresh: true)].
  ^ PBEntityVersion reader: reader record: atom entity: handle stored: (identified ifTrue: [nil] ifFalse: [atom])
    bound: false.

"rc6's is_atom(atom) and not a Version: a stored atom record given where a version is expected is taken as its
 version (an intent's receiver reads its ends as records)."
PBEntityWriter >> _asVersion: anAtom
  (anAtom isClassObject not and: [(anAtom isKindOf: PBAtom) and: [(anAtom isKindOf: PBMutableObject) not]]) ifTrue: [
    ^ PBEntityVersion reader: reader record: anAtom entity: nil stored: anAtom bound: false].
  ^ anAtom.

"End the period of the identified atom anAtom (its handle or its version) at anInstant and relate its successor from
 then with aPairs (fields only), linking the two in their lineage; answer the successor's version (rc6
 Operations.supersede, D109, D111)."
PBEntityWriter >> supersede: anAtom at: anInstant changes: aPairs
  ^ self _atomic: [self _supersede: anAtom at: anInstant changes: aPairs asArray].

PBEntityWriter >> _supersede: anAtom at: anInstant changes: aPairs
  | where handle found record typeName entity period bounds start end inside roles written fields successor |
  where := 'supersede'.
  handle := self _handle: (self _asVersion: anAtom) where: where.
  found := self _record: handle where: where.
  record := found first.
  typeName := found last.
  entity := self _entity: typeName.
  period := entity at: 'validity' ifAbsent: [nil].
  (PBLineage _isPeriod: period) ifFalse: [
    ^ PBValidationError signal: where , ': ' , (PBStatements repr: typeName) , ' has no period, so nothing of it starts '
      , 'or ends in the world; declare __validity__ = Validity(...) on it, or change it with update'].
  (entity includesKey: 'roles') ifFalse: [
    ^ PBValidationError signal: where , ': ' , (PBStatements repr: typeName) , ' is an entity type, and an entity''s '
      , 'period is its existence: it is never superseded by another entity.  End it with an update of its end field '
      , '(update(handle, ' , (period at: 'end') , '=...)); a change of its values is an update'].
  bounds := self _periodOf: entity record: record.
  start := bounds first.
  end := bounds last.
  (PBExpressionEvaluator instant: anInstant ofKind: (period at: 'kind')) ifFalse: [
    ^ PBValidationError signal: where , ': the period of ' , (PBStatements repr: typeName) , ' is of ' , (period at: 'kind')
      , 's, so the instant of the change is a ' , (period at: 'kind') , ', not '
      , (PBExpressionEvaluator describeOperand: anInstant)].
  inside := (start ~~ PBMissing default and: [start notNil
    and: [(PBPeriods _compare: start with: anInstant) < 0
    and: [end == PBMissing default or: [end isNil or: [(PBPeriods _compare: anInstant with: end) < 0]]]]]).
  inside ifFalse: [
    ^ PBValidationError signal: where , ': the change happens at an instant inside the period of the atom (after its '
      , (period at: 'start') , ' and before its ' , (period at: 'end') , ', when it has one), so that the atom holds '
      , 'until then and its successor from then on'].
  roles := ((entity at: 'roles') asArray collect: [:role | role at: 'name']) asArray.
  written := OrderedCollection new.
  aPairs do: [:pair | | name |
    name := self _writtenName: pair key type: typeName where: where.
    (roles includes: name) ifTrue: [
      ^ PBValidationError signal: where , ': ' , (PBStatements repr: name) , ' is one of the roles of '
        , (PBStatements repr: typeName) , '; the successor keeps the roles of the atom it supersedes (unrelate the atom '
        , 'and relate a new one to change them)'].
    (name = (period at: 'start') or: [name = (period at: 'end')]) ifTrue: [
      ^ PBValidationError signal: where , ': ' , (PBStatements repr: name) , ' bounds the period, which supersede sets: '
        , 'the atom ends at the instant given and its successor starts there; correct a period with update'].
    written addLast: name -> pair value].
  fields := OrderedCollection new.
  (self _elementsOf: typeName) do: [:element |
    (self _kindOf: element) = 'field' ifTrue: [| value |
      value := self _stored: (PBEndIndex storageKey: self schema type: typeName name: (element at: 'name')) in: record.
      value == PBMissing default ifFalse: [fields addLast: (element at: 'name') -> value]]].
  written do: [:pair | self _put: pair in: fields].
  self _put: (period at: 'start') -> anInstant in: fields.
  fields := fields reject: [:pair | pair key = (period at: 'end')].
  (end ~~ PBMissing default and: [end notNil]) ifTrue: [fields addLast: (period at: 'end') -> end].
  roles do: [:name |
    fields addLast: name -> (self _handleOf: (self _stored: (PBEndIndex storageKey: self schema type: typeName name: name) in: record))].
  self _update: handle changes: { (period at: 'end') -> anInstant }.
  successor := (self _relate: typeName given: fields asArray) entity.
  self _linkLineage: handle to: successor.
  ^ reader versionAt: successor name.

"aPair's value under its name in aFields (an OrderedCollection of Associations): in place when the name is there, as
 a Python dict's update keeps the key's place, else after them."
PBEntityWriter >> _put: aPair in: aFields
  1 to: aFields size do: [:i | (aFields at: i) key = aPair key ifTrue: [^ aFields at: i put: aPair]].
  aFields addLast: aPair.

"{ start. end } of aRecord's period, of the composed entity anEntity: each the value its field reads (PBMissing
 default or nil when it has none; rc6 constraints.period_of)."
PBEntityWriter >> _periodOf: anEntity record: aRecord
  | period |
  period := anEntity at: 'validity' ifAbsent: [nil].
  (PBLineage _isPeriod: period) ifFalse: [^ { PBMissing default. PBMissing default }].
  ^ #('start' 'end') collect: [:bound | self _evaluate: { 'attr'. period at: bound } on: aRecord].

"Record that the cell aSuccessor succeeds the cell aPredecessor (rc6 link_lineage, D111), inside supersede's
 operation (rc6 reaches link_lineage only through supersede): each record gains the other's handle at the end of its
 ~successors and ~predecessors; its fields, roles and aggregates are unchanged."
PBEntityWriter >> _linkLineage: aPredecessor to: aSuccessor
  { { aPredecessor. PBLineage successorsKey. aSuccessor }. { aSuccessor. PBLineage predecessorsKey. aPredecessor } }
    do: [:each | | record held |
      record := (self _record: each first where: 'lineage') first.
      held := PBLineage linksOf: record key: (each at: 2).
      (held anySatisfy: [:h | h name = (each at: 3) name]) ifFalse: [
        self _set: each first record: (self _with: record links: (each at: 2) handles: held , { each at: 3 })]].
  ^ nil.

"A new version of aRecord holding aHandles under the lineage key aKey (a tuple), or not holding the key when aHandles
 is empty (rc6 with_links: a record outside every lineage stores neither key)."
PBEntityWriter >> _with: aRecord links: aKey handles: aHandles
  | state |
  aHandles isEmpty ifFalse: [^ self _with: aRecord changes: { aKey -> (PBTuple withAll: aHandles asArray) }].
  (aRecord state includesKey: aKey) ifFalse: [^ aRecord].
  state := OrderedCollection new.
  aRecord state keysAndValuesDo: [:name :value | name = aKey ifFalse: [state addLast: name -> value]].
  ^ aRecord _pbMigratedWithState: (PBFrozenDict withAssociations: state asArray).

"Remove one relationship atom from every end that holds it (rc6 Operations.unrelate): anAtom is its version (or a
 stored atom record, or the handle of an identified atom; aPairs then empty), or the relationship's type name with
 every role and, to tell atoms apart, some of its fields in aPairs: exactly one atom must match."
PBEntityWriter >> unrelate: anAtom given: aPairs
  ^ self _atomic: [self _unrelate: anAtom given: aPairs asArray].

PBEntityWriter >> _unrelate: anAtom given: aPairs
  | atom where ends wanted |
  atom := self _asVersion: anAtom.
  (atom isClassObject not and: [atom isKindOf: PBMutableObject]) ifTrue: [atom := reader versionAt: atom name].
  (atom isClassObject not and: [atom isKindOf: PBEntityVersion])
    ifTrue: [| record typeName entity |
      where := 'unrelate'.
      aPairs isEmpty ifFalse: [^ PBValidationError signal: where , ': an atom given by its version takes nothing else'].
      atom entity notNil ifTrue: [| found |
        found := self _record: atom entity where: where.
        ((self _entity: found last) at: 'identified' ifAbsent: [false]) == true ifFalse: [
          ^ PBValidationError signal: where , ': ' , (PBStatements repr: atom entity name)
            , ' is an entity, not a relationship atom'].
        ^ self _unrelateIdentified: atom entity record: found first type: found last where: where].
      record := atom _convertedRecord.
      typeName := PBMigrations typeNameOf: record.
      entity := (typeName notNil and: [self schema has: typeName]) ifTrue: [self schema _entity: typeName] ifFalse: [nil].
      (entity isNil or: [(entity includesKey: 'roles') not]) ifTrue: [
        ^ PBValidationError signal: where , ': the version is not an atom of a relationship of the catalog'].
      ends := self _atomEnds: typeName entity: entity
        targets: ((entity at: 'roles') asArray collect: [:role |
          (role at: 'name') -> (self _handleOf: (self _stored: (role at: 'name') in: record))]) asArray
        where: where.
      "the stored atom, not its conversion (a new record)"
      wanted := atom _storedAtom ifNil: [record]]
    ifFalse: [
      (anAtom isString and: [anAtom isSymbol not]) ifFalse: [
        ^ PBValidationError signal: 'unrelate takes the version of a relationship atom or a relationship''s type name, not '
          , (PBRegistryRoots _pyTypeName: anAtom)].
      ^ self _unrelateNamed: anAtom given: aPairs].
  ^ self _removeAtom: wanted ends: ends where: where.

"rc6 unrelate of a type name: the one atom aPairs (every role, and some fields) names."
PBEntityWriter >> _unrelateNamed: aTypeName given: aPairs
  | where entity written roles missing targets fields ends owner element matches found |
  where := 'unrelate(' , (PBStatements repr: aTypeName) , ')'.
  entity := self _entity: aTypeName.
  (entity includesKey: 'roles') ifFalse: [
    ^ PBValidationError signal: where , ': ' , (PBStatements repr: aTypeName)
      , ' is not a relationship; unlink an entity''s end instead'].
  written := aPairs collect: [:pair | (self _writtenName: pair key type: aTypeName where: where) -> pair value].
  roles := ((entity at: 'roles') asArray collect: [:role | role at: 'name']) asArray.
  missing := roles reject: [:name | written anySatisfy: [:pair | pair key = name]].
  missing notEmpty ifTrue: [
    ^ PBValidationError signal: where , ': an atom is named by every role of its relationship; '
      , (PBConstraints pyNames: missing asArray) , ' are missing'].
  targets := roles collect: [:name |
    name -> (self _target: (self _element: aTypeName name: name)
      value: (written detect: [:pair | pair key = name]) value where: where , ', ' , name) first].
  fields := written reject: [:pair | roles includes: pair key].
  fields do: [:pair | | el |
    el := self _element: aTypeName name: pair key.
    (el isNil or: [(self _kindOf: el) ~= 'field']) ifTrue: [
      ^ PBValidationError signal: where , ': ' , (PBStatements repr: aTypeName) , ' has no field '
        , (PBStatements repr: pair key)]].
  ends := self _atomEnds: aTypeName entity: entity targets: targets asArray where: where.
  ends isEmpty ifTrue: [
    ^ PBValidationError signal: where , ': no end holds the atoms of ' , (PBStatements repr: aTypeName)
      , ' (no role has an inverse)'].
  owner := ends first.
  element := self _element: (owner at: 3) name: (owner at: 4).
  matches := (self _endMembers: (owner at: 2) element: element) select: [:pair | | a |
    a := pair last.
    (roles allSatisfy: [:r | | h |
      h := self _handleOf: (self _stored: r in: a).
      h notNil and: [h name = (targets detect: [:t | t key = r]) value name]])
      and: [fields allSatisfy: [:f | self _sameValue: (self _evaluate: { 'attr'. f key } on: a) as: f value]]].
  matches size = 1 ifFalse: [
    ^ PBValidationError signal: where , ': ' , matches size printString , ' atoms of ' , (PBStatements repr: aTypeName)
      , ' match the roles and fields given; exactly one must (give more fields, or the atom''s version)'].
  found := matches first.
  found first notNil ifTrue: [
    "an identified atom, read from its cell (D108)"
    ^ self _unrelateIdentified: (PBMutableObject name: found first) record: found last
      type: (PBMigrations typeNameOf: found last) where: where].
  ^ self _removeAtom: found last ends: ends where: where.

"Whether the field value aStored (read from an atom) is the value aGiven (rc6 _same_value, constraints._same): the
 same object, or plain values of one exact token (true is not 1, the Decimal 1 is not 1); absent is none."
PBEntityWriter >> _sameValue: aStored as: aGiven
  | plain |
  aStored == PBMissing default ifTrue: [^ false].
  aStored == aGiven ifTrue: [^ true].
  plain := [:v | (PBExpressionEvaluator _isAtom: v) not and: [v isClassObject or: [((v isKindOf: PBList) or: [v isKindOf: PBSet]) not]]].
  ((plain value: aStored) and: [plain value: aGiven]) ifFalse: [^ false].
  ^ [(PBKeys exactToken: aStored) = (PBKeys exactToken: aGiven)] on: Error do: [:e | e return: false].

"Take the atom aWanted (compared by its oid) out of each end of anEnds ({ owner handle. owner record. owner type. end
 name }), its aggregates moved (rc6 unrelate's last loop)."
PBEntityWriter >> _removeAtom: aWanted ends: anEnds where: aWhere
  anEnds do: [:each | | element found |
    element := self _element: (each at: 3) name: (each at: 4).
    found := ((self _endMembers: (each at: 2) element: element) detect: [:pair |
      pair first isNil and: [pair last = aWanted]] ifNone: [nil]).
    found isNil ifTrue: [
      ^ PBValidationError signal: aWhere , ': the end ' , (PBStatements repr: (each at: 4)) , ' of '
        , (PBStatements repr: (each at: 1) name) , ' does not hold the atom (it was unrelated, or never related)'].
    self _write: (each at: 1) old: (each at: 2)
      new: (self _withMember: (each at: 2) type: (each at: 3) end: (each at: 4) raw: found last member: found last add: false)].
  ^ nil.

"{ cell name or nil. atom } of each relationship atom the end anElement holds in aRecord, entries unwrapped: an atom
 held in the end with nil, the atom of an identified relationship whose handle the end holds read from its cell with
 its name (rc6 constraints._end_members, with the transaction's reader)."
PBEntityWriter >> _endMembers: aRecord element: anElement
  | value out |
  value := self _stored: (PBEndIndex storageKey: self schema type: (PBMigrations typeNameOf: aRecord) name: (anElement at: 'name'))
    in: aRecord.
  (value isClassObject not and: [(value isKindOf: PBList) or: [value isKindOf: PBSet]]) ifFalse: [^ #()].
  out := OrderedCollection new.
  value do: [:element | | raw |
    raw := PBExpressionEvaluator unwrapEntry: element.
    (raw isClassObject not and: [raw isKindOf: PBMutableObject])
      ifTrue: [| atom |
        atom := self _transaction getMutable: raw name.
        (atom notNil and: [PBExpressionEvaluator _isAtom: atom]) ifTrue: [
          out addLast: { raw name. reader convert: atom entity: raw schema: self schema }]]
      ifFalse: [(PBExpressionEvaluator _isAtom: raw) ifTrue: [out addLast: { nil. raw }]]].
  ^ out asArray.

"{ owner handle. owner record. owner type. end name } of each end that holds the atoms of aTypeName: the inverse end of
 each role, on that role's target in aTargets (Associations role name -> handle), read through the transaction (rc6
 _atom_ends)."
PBEntityWriter >> _atomEnds: aTypeName entity: anEntity targets: aTargets where: aWhere
  | out |
  out := OrderedCollection new.
  (anEntity at: 'roles') do: [:role | | inverse handle found |
    inverse := role at: 'inverse' ifAbsent: [nil].
    inverse isNil ifFalse: [
      handle := (aTargets detect: [:pair | pair key = (role at: 'name')] ifNone: [nil -> nil]) value.
      handle isNil ifTrue: [
        ^ PBValidationError signal: aWhere , ': the atom''s role ' , (PBStatements repr: (role at: 'name'))
          , ' holds no entity'].
      found := self _record: handle where: aWhere.
      out addLast: { handle. found first. found last. inverse }]].
  ^ out asArray.

"Remove the identified atom aHandle (aRecord, of aTypeName) from every end that holds it, its aggregates moved, and
 remove its cell (rc6 _unrelate_identified): refused while one of its own ends holds something, and while it has
 successors in its lineage; it leaves the successors of its predecessors (the undo of a supersede)."
PBEntityWriter >> _unrelateIdentified: aHandle record: aRecord type: aTypeName where: aWhere
  | successors entity ends |
  (self _elementsOf: aTypeName) do: [:element |
    ((element includesKey: 'target') and: [(element at: 'participant' ifAbsent: [false]) ~~ true]) ifTrue: [| value held |
      value := self _stored: (PBEndIndex storageKey: self schema type: aTypeName name: (element at: 'name')) in: aRecord.
      held := (PBEntityReader _isUnset: value) not
        and: [(PBEntityReader isSingleEnd: element) or: [value count > 0]].
      held ifTrue: [
        ^ PBValidationError signal: aWhere , ': the end ' , (PBStatements repr: (element at: 'name')) , ' of '
          , (PBStatements repr: aHandle name) , ' holds '
          , ((self _isRelationship: (element at: 'target'))
            ifTrue: ['the atoms of a relationship that names it'] ifFalse: ['links to it'])
          , '; unrelate or unlink them first, then unrelate the atom']]].
  successors := PBLineage linksOf: aRecord key: PBLineage successorsKey.
  successors notEmpty ifTrue: [
    ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: aHandle name) , ' has the successors '
      , (PBConstraints pyNames: (successors collect: [:s | s name]) asArray) , ' in its lineage, which would be left '
      , 'succeeding nothing; unrelate them first (the last member of a lineage is unrelated first), or correct the atom '
      , 'with update'].
  (PBLineage linksOf: aRecord key: PBLineage predecessorsKey) do: [:predecessor | | found |
    found := self _transaction getMutable: predecessor name.
    found isNil ifFalse: [| kept |
      found := reader convert: found entity: predecessor schema: self schema.
      kept := (PBLineage linksOf: found key: PBLineage successorsKey) reject: [:s | s name = aHandle name].
      self _set: predecessor record: (self _with: found links: PBLineage successorsKey handles: kept)]].
  entity := self schema _entity: aTypeName.
  ends := self _atomEnds: aTypeName entity: entity
    targets: ((entity at: 'roles') asArray collect: [:role |
      (role at: 'name') -> (self _handleOf: (self _stored: (role at: 'name') in: aRecord))]) asArray
    where: aWhere.
  ends do: [:each |
    self _write: (each at: 1) old: (each at: 2)
      new: (self _withMember: (each at: 2) type: (each at: 3) end: (each at: 4) raw: aHandle member: aRecord add: false)].
  self _transaction _noteSemanticWrite: aHandle name.
  self _transaction removeMutable: aHandle name.
  ^ nil.

"=== PBEndIndex (rc6 _Key :361, _EndIndex :371, Schema.end_index :617; phase 5, Task 10) ===

How the many end anEnd of anOwner stores its members: the member type, its inverse, whether it is ordered, whether
it holds relationship atoms (records), the indexes its new collection gets ({ name. key } pairs: a RangeIndex each),
its maintained key (R262: { role. attribute. path. index name. target }, nil when it declares none) and the refusal of
a shape this release does not write (rc6's texts; nil when it writes it). The query engine reads the same declaration
for its plans (PBQueryEnd, semquery.st), which never refuses. Its fields are the catalog's alone (no session, no
transaction, no version): it is a part of the schema (PBSchema endIndexOf:end:, values phases 1-3, Task 10, V-26),
shared by every session over that schema. The sequences it answers (indexes, a ValueSequence of { name. key }
ValueSequences, and key, a ValueSequence) are values (Task 13c, V-30): a write into one signals ModificationForbidden,
so no caller can change what another session writes with. It is itself a protoST value (Object valueSubclass:,
Task 13c fix round 1): its fields are computed from the declaration, then given to the generated constructor at
birth, so no write reaches one, reflective ones (instVarNamed:put:) included. The engine builds one with
schema:owner:end:element: only."
Object valueSubclass: #PBEndIndex instanceVariableNames: 'owner end memberType inverse ordered records indexes key refusal'.

PBEndIndex class >> schema: aSchema owner: anOwner end: anEnd element: anElement
  | memberType inverse ordered records indexes key refusal entity where inverseElement paths plain identified build |
  build := [self owner: anOwner end: anEnd memberType: memberType inverse: inverse ordered: ordered records: records
    indexes: indexes key: key refusal: refusal].
  memberType := anElement at: 'target'.
  inverse := anElement at: 'inverse' ifAbsent: [nil].
  ordered := (anElement at: 'ordered' ifAbsent: [false]) == true.
  entity := aSchema _entity: memberType.
  identified := entity notNil and: [(entity at: 'identified' ifAbsent: [false]) == true].
  records := entity notNil and: [(entity includesKey: 'roles') and: [identified not]].
  indexes := ValueSequence new.
  key := nil.
  refusal := nil.
  where := 'The end ' , (PBStatements repr: anEnd) , ' of ' , (PBStatements repr: anOwner).
  (anElement at: 'binding' ifAbsent: ['identity']) = 'identity' ifFalse: [
    refusal := where , ' is a many end bound by version; this release binds a one end only'.
    ^ build value].
  inverseElement := inverse isNil ifTrue: [nil] ifFalse: [aSchema element: memberType name: inverse].
  paths := ((anElement at: 'index_by' ifAbsent: [nil]) ifNil: [#()]) asOrderedCollection.
  (inverseElement notNil and: [(inverseElement includesKey: 'target') and: [PBEntityReader isSingleEnd: inverseElement]])
    ifTrue: [((inverseElement at: 'index_by' ifAbsent: [nil]) ifNil: [#()]) do: [:path |
      (paths includes: path) ifFalse: [paths addLast: path]]].
  plain := OrderedCollection new.
  paths do: [:path | | steps name role target |
    steps := (path subStrings: '.') asArray.
    name := 'by_' , ('_' join: steps).
    steps size = 1
      ifTrue: [plain addLast: { name. self storageKey: aSchema type: memberType name: path. path }]
      ifFalse: [
        role := aSchema lookup: memberType name: steps first.
        target := (role isNil or: [(role includesKey: 'target') not])
          ifTrue: [nil]
          ifFalse: [aSchema lookup: (role at: 'target') name: (steps at: 2)].
        (steps size ~= 2 or: [role isNil or: [(role includesKey: 'target') not or: [(PBEntityReader isSingleEnd: role) not
            or: [(role at: 'binding' ifAbsent: ['identity']) ~= 'identity' or: [target isNil
            or: [(target includesKey: 'target') or: [(target at: 'kind' ifAbsent: ['field']) ~= 'field']]]]]]])
          ifTrue: [
            refusal := where , ': the index path ' , (PBStatements repr: path) , ' is neither a member attribute nor an '
              , 'identity role followed by a stored field of its target'.
            ^ build value].
        key notNil ifTrue: [
          refusal := where , ' declares two maintained keys (' , (PBStatements repr: (key at: 3)) , ', '
            , (PBStatements repr: path) , '); an entry has one key'.
          ^ build value].
        key := ValueSequence with: steps first with: (steps at: 2) with: path with: name with: (role at: 'target')]].
  (key notNil and: [plain notEmpty]) ifTrue: [
    refusal := where , ' declares a maintained key (' , (PBStatements repr: (key at: 3)) , ') beside member paths ('
      , (PBConstraints pyNames: (plain collect: [:p | p at: 3]) asArray) , '); its entries index the key only'.
    ^ build value].
  (key notNil and: [inverseElement isNil
      or: [((aSchema element: memberType name: key first) at: 'inverse' ifAbsent: [nil]) isNil]]) ifTrue: [
    refusal := where , ' declares the maintained key ' , (PBStatements repr: (key at: 3)) , ', and a re-key finds its '
      , 'entries through the inverses of this end and of the member''s role ' , (PBStatements repr: key first)
      , ', which one of them lacks'.
    ^ build value].
  (plain notEmpty and: [records not]) ifTrue: [
    refusal := where , ': the index paths ' , (PBConstraints pyNames: (plain collect: [:p | p at: 3]) asArray)
      , ' index stored attributes of records, and this end holds '
      , (identified ifTrue: ['the handles of the identified relationship''s atoms'] ifFalse: ['entity handles']).
    ^ build value].
  indexes := key notNil
    ifTrue: [ValueSequence with: (ValueSequence with: (key at: 4) with: 'key')]
    ifFalse: [ValueSequence withAll: (plain collect: [:p | ValueSequence with: p first with: (p at: 2)])].
  ^ build value.

"The key aName of aTypeName is stored under (rc6 Schema.key): its storage key when a migration moved it."
PBEndIndex class >> storageKey: aSchema type: aTypeName name: aName
  | moved |
  moved := [aSchema moved: aTypeName name: aName] on: PBValidationError do: [:e | e return: nil].
  ^ moved isNil ifTrue: [aName] ifFalse: [moved last].

PBEndIndex >> owner
  ^ owner.

PBEndIndex >> end
  ^ end.

PBEndIndex >> memberType
  ^ memberType.

PBEndIndex >> inverse
  ^ inverse.

PBEndIndex >> ordered
  ^ ordered.

PBEndIndex >> records
  ^ records.

PBEndIndex >> indexes
  ^ indexes.

"{ role. attribute. path. index name. target } of the maintained key, nil when the end declares none."
PBEndIndex >> key
  ^ key.

PBEndIndex >> refusal
  ^ refusal.

"Whether the end stores entry records {member, key} (rc6 entries)."
PBEndIndex >> entries
  ^ key notNil.

"rc6 _EndIndex.check: PBNotSupportedError with the refusal of a shape this release does not write."
PBEndIndex >> check
  refusal isNil ifFalse: [^ PBNotSupportedError signal: refusal].

PBEndIndex >> printOn: aStream
  aStream nextPutAll: 'PBEndIndex('; nextPutAll: owner; nextPut: $.; nextPutAll: end; nextPut: $).

"=== notes (session.py note :399; semantic/notes.py check_name :53, checked_value :70; phase 5, Task 13) ==="

"Set the note aName of the entity aHandle to aValue (nil removes it), as one semantic operation: the handle, the
 record (its cell must exist; the read records it), the name checked against the record's type in the composed
 catalog, the value made canonical and checked, then the transaction's _addNote:name:value:."
PBEntityWriter >> note: aHandle name: aName value: aValue
  ^ self _atomic: [| handle typeName value |
    handle := self _handle: aHandle where: 'note'.
    typeName := (self _record: handle where: 'note(' , (PBStatements repr: handle name) , ')') last.
    self class checkNoteName: aName type: typeName model: self model.
    value := self class checkedNoteValue: aValue.
    self _transaction _addNote: handle name name: aName value: value].

"notes.py _invalid: PBValidationError 'Invalid note: <detail>'."
PBEntityWriter class >> _invalidNote: aDetail
  ^ PBValidationError signal: 'Invalid note: ' , aDetail.

"check_name: aName is an identifier not starting with '_', no element of aTypeName (not retired) holds it, and it is
 free on the type, its supertypes and its subtypes (PBMigrations checkFreeName:type:name:, rc6 check_free_name: not
 perennial, not taken)."
PBEntityWriter class >> checkNoteName: aName type: aTypeName model: aModel
  | entities entity detail |
  ((PBStatements _isText: aName) and: [aName notEmpty and: [aName first ~= $_
      and: [PBExpressionText _isIdentifier: (aName asArray collect: [:ch | ch asInteger]) from: 1 to: aName size]]])
    ifFalse: [^ self _invalidNote: 'a note name is an identifier that does not start with ''_'', not '
      , (PBStatements repr: aName)].
  entities := aModel at: 'entities'.
  entity := entities at: aTypeName.
  PBStatements elementFields do: [:field |
    (entity at: field ifAbsent: [#()]) do: [:element |
      ((element at: 'name') = aName and: [(PBMigrations isRetired: element) not]) ifTrue: [
        ^ self _invalidNote: (PBStatements repr: aTypeName) , ' declares ' , (PBStatements repr: aName)
          , '; write the field, not a note']]].
  [PBMigrations checkFreeName: aModel type: aTypeName name: aName] on: PBValidationError do: [:e | | text cut |
    "rc6: str(error).split(': ', 1)[-1], the detail after 'Invalid migration: '."
    text := e messageText.
    cut := text findString: ': '.
    detail := cut = 0 ifTrue: [text] ifFalse: [text copyFrom: cut + 2 to: text size].
    e return: nil].
  detail isNil ifFalse: [
    ^ self _invalidNote: (PBStatements repr: aName) , ' is not free on ' , (PBStatements repr: aTypeName) , ': '
      , detail].
  ^ self.

"checked_value: aValue as a note stores it, its canonical form (an entity's version is its handle first), or nil (the
 note is removed). A handle at any depth is refused: a link is a role the model declares."
PBEntityWriter class >> checkedNoteValue: aValue
  | value out stack |
  aValue isNil ifTrue: [^ nil].
  value := (aValue isClassObject not and: [aValue isKindOf: PBEntityVersion]) ifTrue: [aValue entity] ifFalse: [aValue].
  "A map (a Dictionary, a PBItemMap, the S5-W Array of Associations) is stored frozen, in its key order (rc6 canonical)."
  out := PBStatements canonical: value.
  stack := OrderedCollection with: out.
  [stack isEmpty] whileFalse: [| item |
    item := stack removeLast.
    (item isClassObject not and: [item isKindOf: PBMutableObject]) ifTrue: [
      ^ self _invalidNote: 'a note holds a value, not a link to an entity: a link is a role, which the model declares'].
    (item isClassObject not and: [(item isKindOf: PBFrozenDict) or: [item isKindOf: Dictionary]])
      ifTrue: [item keysAndValuesDo: [:k :v | stack add: k; add: v]]
      ifFalse: [
        (item isClassObject not and: [item isString not and: [(item isKindOf: _PBSequence) or: [
            (item isKindOf: Array) or: [(item isKindOf: OrderedCollection) or: [item isKindOf: Set]]]]])
          ifTrue: [stack addAll: item asArray]]].
  ^ out.
