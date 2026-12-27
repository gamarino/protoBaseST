"-- errors.st: the protoBaseST error hierarchy --

Mirrors proto_db/errors.py at ProtoBase v2.0.0rc1 (plan call C14), with PB in place of Proto,
so that on: PBLockingError do: means the same in Smalltalk and in Python. ProtoBase classes
that are outside this prototype (pager tokens, authorization, backlog and refused writes) have no counterpart here.
Every error carries rc6's numeric code (code, code:, defaultCode); a message API is added, additively, when a task
needs one.

The class comments are load-bearing. tests/interop/compare_semantic.py parses each comment's
'Counterpart of ProtoBase <rc6 class>.' (or 'Counterpart of proto_db <rc6 class>') into the
error map it compares refusal classes through, one rc6 class to one protoBaseST class
(decision P3-5). Every class here must keep exactly one such phrase, on its comment's one line,
naming a different rc6 class; otherwise every semantic comparison stops (exit 2). A
many-to-one entry needs its own decision row when it arises. The rc6 v2.0.0rc6 classes with no
counterpart yet, which a semantic replay refuses to match until a class with that phrase is
added: ProtoAttributeNameError, ProtoStalePagerError,
ProtoNotAuthorizedError, ProtoBacklogFullError, ProtoWriteRefusedError (proto_db/errors.py)
and ModulesBeingImported (proto_db/registry.py)."

Error subclass: #PBDBError instanceVariableNames: 'listedModules marks code'.
PBDBError comment: 'Root of every error protoBaseST signals. Counterpart of ProtoBase ProtoDBError.'.

"Marks the error with anArray, the module list it is about (proto_db _listing: listed_modules): the list a
 database lists that the space's binding does not match, or a list this process cannot load
 (binding.st). Set once, before the error is signalled; answers the error."
PBDBError >> _setListedModules: anArray
  "A copy is kept: the list given may be one the space keeps (binding.st)."
  listedModules isNil ifFalse: [^ PBUserError signal: 'PBDBError: listedModules is set once'].
  listedModules := anArray copy.
  ^ self.

"rc6's numeric code (proto_db/errors.py, ProtoDBError.code): the code given with code:, an explicit 0 included,
 else the class's defaultCode. code: sets it once, before the error is signalled, and answers the error."
PBDBError >> code
  ^ code isNil ifTrue: [self class defaultCode] ifFalse: [code].

PBDBError >> code: anInteger
  code isNil ifFalse: [^ PBUserError signal: 'PBDBError: code is set once'].
  code := anInteger.
  ^ self.

"The module list the error is about (an Array of module names, base first), nil for an error about no
 module list (proto_db listed_modules). PBObjectSpace >> reloadRegistry: is what recovers from either error
 that carries one, once the module classes are loaded."
PBDBError >> listedModules
  ^ listedModules.

"The marks of an evaluation failure (proto_db entities.py _tag, expressions.py _operand_error and check_kinds: the
 attributes semantic_part, semantic_operand and semantic_plain), which the agent boundary reports instead of the
 message (PBAgentRead, plan phase 3 Task 18): the part of the query it arose in, the description of its operand
 (by kind, never by value) and whether its message holds no stored value. Each is set at most once: a part nearer
 to the failure is kept (rc6's _tag). Answers the error."
PBDBError >> _marks
  marks isNil ifTrue: [marks := Dictionary new].
  ^ marks.

PBDBError >> markPart: aString
  (self _marks includesKey: 'part') ifFalse: [self _marks at: 'part' put: aString].
  ^ self.

PBDBError >> markOperand: aString
  (self _marks includesKey: 'operand') ifFalse: [self _marks at: 'operand' put: aString].
  ^ self.

PBDBError >> markPlain
  self _marks at: 'plain' put: true.
  ^ self.

"The part of the query the failure arose in, nil when none was marked."
PBDBError >> semanticPart
  ^ marks isNil ifTrue: [nil] ifFalse: [marks at: 'part' ifAbsent: [nil]].

PBDBError >> semanticOperand
  ^ marks isNil ifTrue: [nil] ifFalse: [marks at: 'operand' ifAbsent: [nil]].

PBDBError >> semanticPlain
  ^ marks notNil and: [(marks at: 'plain' ifAbsent: [false]) == true].

PBDBError subclass: #PBValidationError.
PBValidationError comment: 'An invalid argument, schema or data shape. Counterpart of ProtoBase ProtoValidationError.'.

PBValidationError subclass: #PBConstraintError instanceVariableNames: 'constraint meaning entity values'.
PBConstraintError comment: 'A declared rule of the semantic catalog does not hold: a role''s cardinality, a required field, an enforced value type (phase 5, Task 9), and the rules later tasks enforce. Being a PBValidationError it is never retried by run:, and nothing of the commit or the operation it refuses is published. Counterpart of ProtoBase ProtoConstraintError.'.

"A PBConstraintError with aText about the rule aConstraint (its name: <type>.<role>.cardinality,
 <type>.<field>.required, <type>.<field>.value_type, ...), whose catalogued meaning is aMeaning, checked on the entity
 of the cell anEntityOrNil (nil: none yet, as a creation's), reading aValues (attribute path -> the operand read,
 PBMissing default for an absent one; an Array of Associations or a Dictionary): rc6 ProtoConstraintError(message,
 constraint=, meaning=, entity=, values=), errors.py :43."
PBConstraintError class >> text: aText constraint: aConstraint meaning: aMeaning entity: anEntityOrNil values: aValues
  ^ self new _setConstraint: aConstraint meaning: aMeaning entity: anEntityOrNil values: aValues text: aText.

PBConstraintError >> _setConstraint: aConstraint meaning: aMeaning entity: anEntityOrNil values: aValues text: aText
  "Runs once, on a fresh instance, before it is signalled."
  constraint isNil ifFalse: [^ PBUserError signal: 'PBConstraintError is initialised once'].
  constraint := aConstraint.
  meaning := aMeaning.
  entity := anEntityOrNil.
  values := Dictionary new.
  aValues isNil ifFalse: [
    (aValues isKindOf: Dictionary)
      ifTrue: [aValues keysAndValuesDo: [:k :v | values at: k put: v]]
      ifFalse: [aValues do: [:a | values at: a key put: a value]]].
  self messageText: aText.
  ^ self.

"The rule's name (rc6 constraint)."
PBConstraintError >> constraint
  ^ constraint.

"The rule's catalogued meaning (rc6 meaning)."
PBConstraintError >> meaning
  ^ meaning.

"The cell name of the entity the rule was checked on, nil when none (rc6 entity)."
PBConstraintError >> entity
  ^ entity.

"A new Dictionary of the operands the check read, by attribute path; PBMissing default for an absent one (rc6
 values)."
PBConstraintError >> values
  ^ values copy.

PBValidationError subclass: #PBDataLayerRefusal.
PBDataLayerRefusal comment: 'The data extensions and data types in force do not compose over the code layer (layer 2 of the composition of statements): an element a data module declares disagrees with the code, or declares what a data module may not (statements.st). Counterpart of proto_db DataLayerRefusal.'.

PBValidationError subclass: #PBReferenceError.
PBReferenceError comment: 'A reference to a database version that is malformed, names no version, or names a version of another database (a client error). Counterpart of ProtoBase ProtoReferenceError.'.

PBValidationError subclass: #PBClosedError.
PBClosedError comment: 'An operation on a closed database or storage, or a read of an object whose state was not loaded before the close. Counterpart of ProtoBase ProtoClosedError.'.

PBDBError subclass: #PBUserError.
PBUserError comment: 'An error caused by incorrect use of the API. Counterpart of ProtoBase ProtoUserError.'.

PBDBError subclass: #PBCorruptionError.
PBCorruptionError comment: 'Stored data failed an integrity check. Counterpart of ProtoBase ProtoCorruptionError.'.

PBCorruptionError subclass: #PBMisfiledError.
PBMisfiledError comment: 'A collection or index holds an entry where its own key does not place it. The known cause is format-3 data written through a built-in subclass''s own conversion (a (str, Enum) member written as ''Color.RED'' but filed as ''red''; proto_db decision D58): the entry cannot be found. Counterpart of proto_db ProtoMisfiledError.'.

PBCorruptionError subclass: #PBClusterProtocolError.
PBClusterProtocolError comment: 'Bytes received on a cluster connection that are not a valid message of protocol 17 (decision P4-97; protoBaseST 0.5.0 spoke 14): not one msgpack map, a key that is not a string, a missing v, type or from, another version, an unknown type, a missing or ill-typed field, an ill-typed optional field, a root of a format version this node does not read (above 8, or a malformed fifth item). The receiver drops the connection. Counterpart of proto_db ClusterProtocolError (proto_db/cluster/protocol.py).'.

PBDBError subclass: #PBNotSupportedError.
PBNotSupportedError comment: 'The requested value, type, version or operation is not supported. protoBaseST refuses explicitly instead of diverging from ProtoBase. Counterpart of ProtoBase ProtoNotSupportedError.'.

PBDBError subclass: #PBUnexpectedError.
PBUnexpectedError comment: 'An internal error that should not happen. Counterpart of ProtoBase ProtoUnexpectedError.'.

PBUnexpectedError subclass: #PBOutcomeUnknownError.
PBOutcomeUnknownError comment: 'The outcome of a write (typically a root publish) is unknown: it may or may not have been applied. Never a PBConflictError, so a retry loop must not retry it. Counterpart of ProtoBase ProtoOutcomeUnknownError.'.

PBDBError subclass: #PBLockingError.
PBLockingError comment: 'A failure to take a lock or to commit because of concurrent writers. Counterpart of ProtoBase ProtoLockingError.'.

PBLockingError subclass: #PBConflictError instanceVariableNames: 'permitHeld cause unit database'.
PBConflictError comment: 'A commit conflicts with a commit made after the transaction started. Retrying the whole transaction may succeed. Counterpart of ProtoBase ProtoConflictError.'.

"A PBConflictError with aText whose round keeps its write permission for the retry (proto_db
 ProtoConflictError.permit_held, D-LIVE-2): the caller's retry should start at once, from the
 root that permission committed."
PBConflictError class >> held: aText
  ^ self new _setPermitHeld: true text: aText cause: nil unit: nil database: nil.

"A PBConflictError with aText that anError caused (proto_db raise ProtoConflictError(...) from
 error: the error is the conflict's __cause__), not held."
PBConflictError class >> text: aText cause: anError
  ^ self new _setPermitHeld: false text: aText cause: anError unit: nil database: nil.

"A PBConflictError with aText about the unit aUnitOrNil (a PBUnit, preconditions.st: the unit whose
 precondition failed, nil when the conflict is not about one unit) of the database named
 aNameOrNil (rc6 ProtoConflictError(message, unit=, database=), R36; decision P4-6), not held."
PBConflictError class >> text: aText unit: aUnitOrNil database: aNameOrNil
  ^ self new _setPermitHeld: false text: aText cause: nil unit: aUnitOrNil database: aNameOrNil.

PBConflictError >> _setPermitHeld: aBoolean text: aText cause: anError unit: aUnitOrNil database: aNameOrNil
  "Runs once, on a fresh instance. PBUnit is looked up when this runs (preconditions.st loads later)."
  permitHeld isNil ifFalse: [^ PBUserError signal: 'PBConflictError: permitHeld is set once'].
  (aUnitOrNil isNil or: [aUnitOrNil isClassObject not and: [aUnitOrNil class == PBUnit]]) ifFalse: [
    ^ PBValidationError signal: 'PBConflictError: the unit is a PBUnit or nil, not ' , aUnitOrNil printString].
  (aNameOrNil isNil or: [aNameOrNil isString]) ifFalse: [
    ^ PBValidationError signal: 'PBConflictError: the database is a String or nil, not ' , aNameOrNil printString].
  permitHeld := aBoolean.
  cause := anError.
  unit := aUnitOrNil.
  database := aNameOrNil.
  self messageText: aText.
  ^ self.

"The error that caused this conflict (proto_db __cause__), nil unless made by text:cause:."
PBConflictError >> cause
  ^ cause.

"The unit whose precondition failed (a PBUnit: kind, root, key, index; rc6 ProtoConflictError.unit),
 nil when the conflict is not about one unit. An inspectable value: there is no hook to re-derive the
 transaction from it (decision P4-6)."
PBConflictError >> unit
  ^ unit.

"The name of the database the conflict is about (rc6 ProtoConflictError.database), nil when it names
 none."
PBConflictError >> database
  ^ database.

"This conflict as the round that answers it with its permission kept answers it (D-LIVE-2; rc6
 _permit_round sets permit_held on the same error): a new PBConflictError of the same text, cause, unit
 and database, permitHeld true (R36: a conflict keeps its unit and its database whatever path it takes)."
PBConflictError >> asHeld
  ^ self class new _setPermitHeld: true text: self messageText cause: cause unit: unit database: database.

"Whether the round that answered this conflict keeps its permission for the retry (D-LIVE-2);
 false unless made by held: or asHeld."
PBConflictError >> permitHeld
  ^ permitHeld == true.

PBLockingError subclass: #PBTimeoutError.
PBTimeoutError comment: 'A lock was not obtained within its timeout (milliseconds). It is not protoST TimeoutError, which signals a passed deadline of a Future. Counterpart of ProtoBase ProtoTimeoutError.'.

"rc6's default_code of the counterpart class (proto_db/errors.py; DataLayerRefusal and ClusterProtocolError
 inherit theirs)."
PBDBError class >> defaultCode ^ 1.
PBValidationError class >> defaultCode ^ 10000.
PBConstraintError class >> defaultCode ^ 10100.
PBUserError class >> defaultCode ^ 20000.
PBCorruptionError class >> defaultCode ^ 30000.
PBMisfiledError class >> defaultCode ^ 30100.
PBNotSupportedError class >> defaultCode ^ 40000.

PBUnexpectedError class >> defaultCode ^ 60000.
PBOutcomeUnknownError class >> defaultCode ^ 60100.
PBLockingError class >> defaultCode ^ 70000.
PBConflictError class >> defaultCode ^ 70100.
PBTimeoutError class >> defaultCode ^ 70200.

"The text of the write gate's refusal (PBSemanticWriteGate, semgate.st; decision P5-2, pre-flight F21): a write
 proto_db v2.0.0rc6 checks in its semantic layer, aCheck naming that check (its rc6 path:line). aTaskOrReason is
 the phase-5 task that ports the check (an Integer) or, for a key left refused at release (Task 19), the reason
 it stays refused (a String)."
PBNotSupportedError class >> semanticGateText: aCheck task: aTaskOrReason
  | head |
  head := 'This write is checked by the semantic layer in proto_db (' , aCheck , '); protoBaseST refuses it'.
  ^ aTaskOrReason isInteger
    ifTrue: [head , ' until phase 5, Task ' , aTaskOrReason printString , ', ports that check']
    ifFalse: [head , ': ' , aTaskOrReason].
