"-- intents.st: running an intent (phase 5, Task 11) --

proto_db v2.0.0rc6 semantic/classes.py IntentContext :368, intent_context :400, IntentInvoker :409, _invoke :454 and
the module docstring's 'Intents'; semantic/entities.py Operations.invoke :2113, _check_requires :2136 and
SessionContext :769; semantic/session.py invoke :745 and _writing :175; semantic/constraints.py requires_error :621.

An intent is a method of the model (spec sections 4 and 9; R278): it changes entities through the context of the
running intent, never through the semantic session (G8, decision P5-20). Invoked on an entity version of a semantic
session over a transaction (aVersion add_line: p quantity: q price: r, or aBoundIntent invoke: aPBCall, or aSession
invoke: anIntentName on: aTarget with: aPBCall), it runs as one semantic operation of the transaction
(PBEntityWriter invoke:on:call:):
  1. the target is read (its current version in the transaction's view) and its type must catalog the intent;
  2. the intent's requires is evaluated on that version: false (or absent) is PBConstraintError named
     <type>.<intent>.requires (PBConstraints requiresError:...), before anything runs;
  3. the implementation is found by the registry's resolution of the intent's name on the record (D62: a later
     module overrides it, and the override reaches the earlier one through its context's inherited), and its block
     runs with a PBIntentContext, its first argument (S1's argument rule: [:this | ], [:this :arg | ],
     [:this :arg :keywords | ]);
  4. a result that is a new record of the receiver's type (this with: { 'state' -> 'confirmed' }) updates the
     target with the fields it changed, and the target's current version is answered; any other result is answered
     as it is;
  5. the outermost operation then checks the enforced invariants of every entity it changed, so a violation undoes
     the whole intent.

  aContext target       the handle (PBMutableObject) of the entity the intent was invoked on
  aContext version      its version (PBEntityVersion) as the intent started: what the block reads
  aContext record       that version's record (a PBEntityRecord)
  aContext with: aChanges  the record with aChanges (rc6 self.with_(...)): answered by the block, it updates the
                        target
  aContext with: aChanges on: aRecord   aRecord with aChanges (rc6 record.with_(...)), for a record the block holds
  aContext session      the semantic session the intent runs in (its reads; its writes are refused while the
                        intent runs)
  aContext create: aTypeName with: aFields            the new entity's version
  aContext get: aHandle                               the entity's current version
  aContext update: aHandle with: aChanges
  aContext link: aSource role: aRole to: aTarget
  aContext unlink: aSource role: aRole from: aTarget
  aContext relate: aTypeName with: aRolesAndFields    the atom's version
  aContext unrelate: anAtom with: aRolesAndFields
  aContext inherited: aPBCall                         the running intent's next definition in the record's
                                                      linearization (rc6 self._super().name(...)), run as part of
                                                      this intent

Wherever an entity is expected, the context itself, its version and its record name the target (rc6 SessionContext
_entity: the receiver names the target). Each write is the session's (gated by PBSemanticWriteGate) and runs nested
in the intent's operation, in place (decision P5-32): an intent invoked while an intent runs on this thread runs as
part of the running one, through the running context, without a claim of its own and without its requires (rc6
IntentInvoker.__call__). While an intent runs on a thread, the session's own writes (create:with:, update:with:,
link:role:to:, ..., invoke:on:with: from outside a version) are PBUserError naming the context (rc6 _writing). Which
intent runs is told by the ScopedValue Running (protoST 0.19.0): bound for the block's dynamic extent on the thread that
runs it, never seen by another thread; the ScopedValue itself is immutable and shared (no mutable process-wide state).
An intent is user code: it never runs with the space root held (PBPurity checkNotHoldingRoot:, P-C)."

Import from: 'protobase/errors'.
Import from: 'protobase/entities'.
Import from: 'protobase/entitywrites'.
Import from: 'protobase/constraints'.

Object subclass: #PBIntentContext
  instanceVariableNames: 'writer target version resolved'
  classVariableNames: 'Running'.

PBIntentContext class >> _initializeRunning
  Running isNil ifTrue: [Running := ScopedValue default: nil].

PBIntentContext _initializeRunning.

PBIntentContext class >> new
  ^ PBUserError signal: 'A PBIntentContext is made by the semantic session that runs an intent'.

"The context of the intent running on this thread, or nil."
PBIntentContext class >> running
  ^ Running value.

"rc6 _writing: PBUserError while an intent runs on this thread: its effects go through its context."
PBIntentContext class >> checkNotRunning
  Running value isNil ifFalse: [
    ^ PBUserError signal: 'A running intent changes entities through its context (the intent_context() of '
      , 'proto_db), not through the semantic session'].

PBIntentContext class >> writer: aWriter target: aHandle version: aVersion resolved: aPBResolved
  ^ self basicNew _setWriter: aWriter target: aHandle version: aVersion resolved: aPBResolved.

PBIntentContext >> _setWriter: aWriter target: aHandle version: aVersion resolved: aPBResolved
  "Runs once, on a fresh instance. aPBResolved is the hit of the running intent's name (its value a PBIntent)."
  writer isNil ifFalse: [^ PBUserError signal: 'PBIntentContext is immutable'].
  writer := aWriter.
  target := aHandle.
  version := aVersion.
  resolved := aPBResolved.
  ^ self.

PBIntentContext >> intent
  ^ resolved value.

PBIntentContext >> target
  ^ target.

PBIntentContext >> version
  ^ version.

PBIntentContext >> record
  ^ version record.

PBIntentContext >> session
  ^ writer session.

"rc6 self.with_(**changes): the receiver's record with aChanges (Associations name -> value, or a Dictionary), the
 fields it holds kept in their order and the new ones after them; answered by the block, it updates the target."
PBIntentContext >> with: aChanges
  ^ writer _with: version record changes: (PBSemanticSession _pairs: aChanges).

"rc6 record.with_(**changes) on a record the block holds (one an inherited definition answered, say): aRecord with
 aChanges, as with: makes it of the receiver's record (protoBaseST's records answer no with_ of their own)."
PBIntentContext >> with: aChanges on: aRecord
  ^ writer _with: aRecord changes: (PBSemanticSession _pairs: aChanges).

PBIntentContext >> printOn: aStream
  aStream nextPutAll: 'PBIntentContext('; print: resolved value name; nextPutAll: ' on '; print: target name; nextPut: $).

"=== running (rc6 classes._invoke :454) ==="

"Run aPBIntent, found for the name of the call on aVersion's record, with the arguments aPBCall binds, this context
 bound as the running one; answer the block's result, after a new record of the receiver's type has updated the
 target with the fields it changed."
PBIntentContext >> _run: aPBIntent call: aPBCall
  | arguments result |
  arguments := aPBIntent bind: aPBCall.
  result := Running value: self during: [self _value: aPBIntent arguments: arguments].
  (self _isNewRecord: result) ifTrue: [| changes |
    changes := self _changesOf: result.
    changes isEmpty ifFalse: [self update: target with: changes]].
  ^ result.

"The block of aPBIntent run with this context and the arguments by parameter name (S1's argument rule)."
PBIntentContext >> _value: aPBIntent arguments: anArguments
  | names block keywords |
  block := aPBIntent block.
  names := ((aPBIntent element at: 'parameters' ifAbsent: [#()]) collect: [:each | each first]) asArray.
  names isEmpty ifTrue: [^ block value: self].
  block numArgs = 2 ifTrue: [^ block value: self value: (anArguments at: names first)].
  keywords := Dictionary new.
  names allButFirst do: [:each | keywords at: each put: (anArguments at: each)].
  ^ block value: self value: (anArguments at: names first) value: keywords.

"Whether invoke answers the target's current version for aResult (rc6 Operations.invoke: a DBObject of the
 receiver's class, the receiver included, entities.py:2132): the receiver itself, this context (the intent's
 receiver here, rc6's self) or its version, or a record of the receiver's type (Task 11 fix round 1)."
PBIntentContext >> _answersTheTarget: aResult
  aResult isClassObject ifTrue: [^ false].
  (aResult == self or: [aResult == version]) ifTrue: [^ true].
  (aResult isKindOf: PBEntityRecord) ifFalse: [^ false].
  ^ aResult typeName = version record typeName.

"Whether aResult is a new record of the receiver's type: a record, not the receiver's, of the same type."
PBIntentContext >> _isNewRecord: aResult
  aResult isClassObject ifTrue: [^ false].
  (aResult isKindOf: PBEntityRecord) ifFalse: [^ false].
  aResult == version record ifTrue: [^ false].
  ^ aResult typeName = version record typeName.

"The fields aRecord holds that the receiver does not hold, or holds with another value (values_equal), in the order
 aRecord holds them (rc6: key for key in result._own)."
PBIntentContext >> _changesOf: aRecord
  | receiver out |
  receiver := version record.
  out := OrderedCollection new.
  aRecord state keysAndValuesDo: [:key :value |
    ((receiver hasDefinedAttr: key) not
        or: [((PBKeys compare: (receiver at: key) with: value) = 0) not])
      ifTrue: [out addLast: key -> value]].
  ^ out asArray.

"rc6 SessionContext._entity: the context, its version and its record name the target; anything else is itself."
PBIntentContext >> _entity: aValue
  (aValue == self or: [aValue == version or: [aValue == version record]]) ifTrue: [^ target].
  ^ aValue.

PBIntentContext >> _given: aFields
  ^ (PBSemanticSession _pairs: aFields) collect: [:pair | pair key -> (self _entity: pair value)].

"=== the writes (rc6 SessionContext :785-804), the session's, gated, nested in the intent's operation ==="

PBIntentContext >> create: aTypeName with: aFields
  writer session _gate: #create for: aTypeName.
  ^ writer createVersion: aTypeName given: (self _given: aFields).

PBIntentContext >> get: aHandle
  ^ writer reader versionAt: (writer _handle: (self _entity: aHandle) where: 'get') name.

PBIntentContext >> update: aHandle with: aChanges
  writer session _gate: #update about: (self _entity: aHandle).
  ^ writer update: (self _entity: aHandle) changes: (PBSemanticSession _pairs: aChanges).

PBIntentContext >> link: aSource role: aRole to: aTarget
  writer session _gate: #link about: (self _entity: aSource).
  ^ writer link: (self _entity: aSource) role: aRole target: (self _entity: aTarget) add: true.

PBIntentContext >> unlink: aSource role: aRole from: aTarget
  writer session _gate: #unlink about: (self _entity: aSource).
  ^ writer link: (self _entity: aSource) role: aRole target: (self _entity: aTarget) add: false.

PBIntentContext >> relate: aTypeName with: aRolesAndFields
  writer session _gate: #relate for: aTypeName.
  ^ writer relate: aTypeName given: (self _given: aRolesAndFields).

PBIntentContext >> unrelate: anAtom with: aRolesAndFields
  (anAtom isString and: [anAtom isSymbol not])
    ifTrue: [writer session _gate: #unrelate for: anAtom]
    ifFalse: [writer session _gate: #unrelate about: anAtom].
  ^ writer unrelate: anAtom given: (self _given: aRolesAndFields).

"rc6 self._super().name(...): the definition of the running intent's name after the module whose definition runs
 (D62), run on the same receiver as part of this intent (its requires is not checked again, and a new record it
 answers is answered as it is). A next definition that is not an intent is PBValidationError."
PBIntentContext >> inherited: aPBCall
  | schema registry chain link next |
  schema := writer schema.
  registry := schema registry.
  chain := registry chainOf: resolved registryName.
  link := chain detect: [:each | each position = (resolved position at: 2)] ifNone: [nil].
  next := PBResolution resolve: resolved value name in: version _convertedRecord registry: registry after: link
    implicit: (writer reader implicitBlock: schema).
  (next isMiss not and: [next value isClassObject not and: [next value isKindOf: PBIntent]]) ifFalse: [
    ^ PBValidationError signal: 'The intent ' , (PBStatements repr: resolved value name) , ' of '
      , (PBStatements repr: version record typeName) , ' has no inherited intent of that name'].
  ^ (PBIntentContext writer: writer target: target version: version resolved: next) _runNested: aPBCall.

"An intent run as part of the running one (rc6 IntentInvoker.__call__ under _RUNNING): its block, with this context,
 the running binding unchanged; no requires, no claim of its own, its answer as it is."
PBIntentContext >> _runNested: aPBCall
  PBPurity checkNotHoldingRoot: 'The intent ' , (PBStatements repr: resolved value name).
  ^ self _value: resolved value arguments: (resolved value bind: aPBCall).

"=== the writer's invoke (rc6 Operations.invoke :2113, _check_requires :2136) ==="

"Invoke the intent aName on the entity aTarget (a handle or a version) with the arguments of aPBCall, as one semantic
 operation (see the file comment); answer the target's current version when the block answers a new record of its
 type, else the block's answer."
PBEntityWriter >> invoke: aName on: aTarget call: aPBCall
  ^ self _atomic: [self _invoke: aName on: aTarget call: aPBCall].

PBEntityWriter >> _invoke: aName on: aTarget call: aPBCall
  | handle where found record typeName element version hit result context |
  ((aName isString and: [aName isSymbol not]) and: [aName notEmpty]) ifFalse: [
    ^ PBValidationError signal: 'An intent is named by a non-empty str, not ' , (PBStatements repr: aName)].
  handle := self _handle: aTarget where: 'invoke(' , (PBStatements repr: aName) , ')'.
  where := 'The intent ' , (PBStatements repr: aName) , ' of ' , (PBStatements repr: handle name).
  found := self _record: handle where: where.
  record := found first.
  typeName := found last.
  element := self schema intent: typeName name: aName.
  element isNil ifTrue: [
    ^ PBValidationError signal: where , ': ' , (PBStatements repr: typeName) , ' has no intent named '
      , (PBStatements repr: aName)].
  self _checkRequires: element handle: handle record: record type: typeName.
  "rc6 classes._invoke"
  PBPurity checkNotHoldingRoot: 'The intent ' , (PBStatements repr: aName) , ' of ' , (PBStatements repr: typeName).
  version := PBEntityVersion reader: reader record: record entity: handle stored: nil bound: false.
  hit := PBResolution resolve: aName in: version _convertedRecord registry: self schema registry
    implicit: (reader implicitBlock: self schema).
  (hit isMiss not and: [hit value isClassObject not and: [hit value isKindOf: PBIntent]]) ifFalse: [
    ^ PBValidationError signal: 'The intent ' , (PBStatements repr: aName) , ' of ' , (PBStatements repr: typeName)
      , ': ' , (PBStatements repr: typeName) , ' has no intent named ' , (PBStatements repr: aName)].
  context := PBIntentContext writer: self target: handle version: version resolved: hit.
  result := context _run: hit value call: aPBCall.
  (context _answersTheTarget: result) ifTrue: [^ reader versionAt: handle name].
  ^ result.

"rc6 _check_requires: the intent's requires on aRecord, the target's current version: false (absent counts false) is
 the PBConstraintError named <type>.<intent>.requires (PBConstraints requiresError:...); a value that is no boolean
 is refused as the expression language refuses it."
PBEntityWriter >> _checkRequires: anElement handle: aHandle record: aRecord type: aTypeName
  | requires |
  requires := anElement at: 'requires' ifAbsent: [nil].
  requires isNil ifTrue: [^ self].
  (PBExpressionEvaluator _truth: 'requires' value: (self _evaluate: (requires at: 'ast') on: aRecord)
    what: 'the requires of an intent') ifTrue: [^ self].
  ^ (PBConstraints requiresError: anElement type: aTypeName cell: aHandle name record: aRecord
    reader: (reader conceptReader: self schema)) signal.
