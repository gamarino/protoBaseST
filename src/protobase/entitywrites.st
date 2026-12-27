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
the transaction as it was. The session (semsession.st, S5-W) gates each write first (PBSemanticWriteGate): the
features a write reaches that a later task ports are refused before the writer runs, so the parts of rc6's operations
that serve them are not here, and each place they would be is named: the abstract and complete types (Task 16,
_check_instantiable), enforced enumerations and lifecycles (Task 16, _check_enumeration and _check_transition), the
version binding (Task 10, _bound), the end indexes and maintained keys (Task 10, _EndIndex, _rekey), the migrations'
storage keys and aliases (schema keys, written_name: the gate refuses a type with any), the invariants of the
operation (Task 11, _check_operation).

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
 first (read-only), then the transaction's state."
PBEntityWriter >> _atomic: aBlock
  ^ session _writingTransaction _semanticOperation: aBlock.

PBEntityWriter >> _transaction
  ^ session _writingTransaction.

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

"Whether aTypeName is aSupertype or one of its subtypes (rc6 is_a, R280)."
PBEntityWriter >> _is: aTypeName a: aSupertype
  ^ (self schema has: aSupertype) and: [(PBComposition subtypesOf: aSupertype in: self model) includes: aTypeName].

"The name a write by aName writes on aTypeName (rc6 written_name): a retired name is refused; an alias names its
 element (the gate refuses a type whose elements have aliases, so this is the name itself in this release)."
PBEntityWriter >> _writtenName: aName type: aTypeName where: aWhere
  self schema checkNotRetired: aTypeName name: aName where: aWhere.
  ^ self schema currentName: aTypeName name: aName.

"The maintained aggregates of aTypeName over its end anEnd: { name. tree } pairs (rc6 aggregates_over)."
PBEntityWriter >> _aggregatesOf: aTypeName over: anEnd
  ^ ((self _elementsOf: aTypeName) select: [:element |
      (element at: 'kind' ifAbsent: [nil]) = 'computed_stored'
        and: [(((element at: 'expression') at: 'ast') at: 2) = anEnd]])
    collect: [:element | { element at: 'name'. (element at: 'expression') at: 'ast' }].

"Whether aTypeName or one of its subtypes maintains an aggregate over its end anEnd (rc6 has_aggregates_over)."
PBEntityWriter >> _hasAggregates: aTypeName over: anEnd
  (self schema has: aTypeName) ifFalse: [^ false].
  ^ (PBComposition subtypesOf: aTypeName in: self model) anySatisfy: [:sub |
    (self _aggregatesOf: sub over: anEnd) notEmpty].

"The one ends of aTypeName that have an inverse: where its versions are members (rc6 single_ends)."
PBEntityWriter >> _singleEnds: aTypeName
  ^ (self _elementsOf: aTypeName) select: [:element |
    (element includesKey: 'target') and: [(PBEntityReader isSingleEnd: element)
      and: [(element at: 'inverse' ifAbsent: [nil]) notNil]]].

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

"=== the many ends ==="

"{ position (0-based, nil in a Set). the stored element } of the member aRaw (a handle) in aCollection, or nil
 (rc6 _find, for an end without entries: the gate refuses the end indexes that store entries)."
PBEntityWriter >> _find: aRaw in: aCollection
  | position |
  aCollection isNil ifTrue: [^ nil].
  (aCollection isKindOf: PBList) ifFalse: [
    ^ (aCollection has: aRaw) ifTrue: [{ nil. aRaw }] ifFalse: [nil]].
  position := 0.
  aCollection do: [:element |
    (self _sameMember: element as: aRaw) ifTrue: [^ { position. element }].
    position := position + 1].
  ^ nil.

"Whether the stored member anElement is the member aRaw (rc6 _identity: a handle by its cell name)."
PBEntityWriter >> _sameMember: anElement as: aRaw
  | one other |
  one := self _handleOf: anElement.
  other := self _handleOf: aRaw.
  (one notNil and: [other notNil]) ifTrue: [^ one name = other name].
  ^ anElement = aRaw.

"aRecord with the member aRaw (whose record is aMember) added to or removed from its many end anEnd, and its
 aggregates over that end moved by the member's contribution (rc6 _with_member)."
PBEntityWriter >> _withMember: aRecord type: aTypeName end: anEnd raw: aRaw member: aMember add: isAdd
  | element collection found where sign changes |
  element := self _element: aTypeName name: anEnd.
  collection := self _stored: anEnd in: aRecord.
  (PBEntityReader _isUnset: collection) ifTrue: [collection := nil].
  found := self _find: aRaw in: collection.
  where := 'The end ' , (PBStatements repr: anEnd) , ' of ' , (PBStatements repr: aTypeName).
  isAdd
    ifTrue: [
      found notNil ifTrue: [
        ^ PBValidationError signal: where , ' already holds ' , (PBExpressionEvaluator describeOperand: aRaw)].
      collection isNil ifTrue: [
        collection := (element at: 'ordered' ifAbsent: [false]) == true
          ifTrue: [self _transaction newList]
          ifFalse: [self _transaction newSet]].
      collection := (collection isKindOf: PBList)
        ifTrue: [collection appendLast: aRaw]
        ifFalse: [collection add: aRaw]]
    ifFalse: [
      found isNil ifTrue: [
        ^ PBValidationError signal: where , ': ' , (PBExpressionEvaluator describeOperand: aRaw)
          , ' is not linked to it'].
      collection := (collection isKindOf: PBList)
        ifTrue: [collection removeAt: found first]
        ifFalse: [collection remove: found last]].
  sign := isAdd ifTrue: ['+'] ifFalse: ['-'].
  changes := self _moved: aRecord type: aTypeName end: anEnd
    delta: [:tree | PBExpressionEvaluator _arithmetic: sign left: 0 right: (self _contribution: tree member: aMember)]
    settled: false.
  ^ self _with: aRecord changes: { anEnd -> collection } , changes.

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
      "rc6 _check_enumeration: a no-op unless the enumeration is enforced, which the gate refuses (Task 16)."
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
  | name current found |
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
  "rc6 _EndIndex.check: its refusals are the version-bound many ends and the index paths, which the gate refuses
   (Task 10)."
  anOtherOrNil isNil ifTrue: [^ self].
  found := self _find: anOtherOrNil in: ((PBEntityReader _isUnset: current) ifTrue: [nil] ifFalse: [current]).
  (isAdd and: [found notNil]) ifTrue: [
    ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: anOtherOrNil name) , ' is already linked to the end '
      , (PBStatements repr: name) , ' of ' , (PBStatements repr: aTypeName)].
  (isAdd not and: [found isNil]) ifTrue: [
    ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: anOtherOrNil name) , ' is not linked to the end '
      , (PBStatements repr: name) , ' of ' , (PBStatements repr: aTypeName)].

"Set (isAdd) or clear the end anElement of aHandle to anOther (rc6 _set_end). A one end is written in place (the
 version binding is Task 10's; the maintained keys it re-keys are Task 10's); a many end through _withMember:, whose
 aggregates move."
PBEntityWriter >> _setEnd: aHandle element: anElement other: anOther add: isAdd
  | found record typeName name |
  found := self _record: aHandle where: 'link'.
  record := found first.
  typeName := found last.
  name := anElement at: 'name'.
  (PBEntityReader isSingleEnd: anElement) ifFalse: [| member |
    member := (self _record: anOther where: 'link') first.
    ^ self _write: aHandle old: record
      new: (self _withMember: record type: typeName end: name raw: anOther member: member add: isAdd)].
  self _set: aHandle record: (self _with: record changes: { name -> (isAdd ifTrue: [anOther] ifFalse: [nil]) }).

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

PBEntityWriter >> _create: aTypeName given: aPairs
  | where entity split links state handle |
  where := 'create(' , (PBStatements repr: aTypeName) , ')'.
  entity := self _entity: aTypeName.
  (entity includesKey: 'roles') ifTrue: [
    ^ PBValidationError signal: where , ': ' , (PBStatements repr: aTypeName)
      , ' is a relationship; its atoms are created with relate'].
  "rc6 _check_instantiable refuses an abstract or a complete type: the gate refuses both (Task 16). rc6
   _semantic_class needs the type's class in the process: protoBaseST needs none (decision P5-32)."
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
  state := split first , (self _initialAggregates: aTypeName where: where).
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
  | handle where found old typeName changes missing |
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
    "rc6 _check_enumeration and _check_transition: the gate refuses an enforced enumeration and a lifecycle (Task 16)."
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
  "rc6 re-keys the maintained keys over the changed fields (keyed_ends): the gate refuses the end indexes (Task 10)."
  self _write: handle old: old new: (self _with: old changes: changes asArray).
  ^ nil.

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
