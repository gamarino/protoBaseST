"-- evaluate.st: PBExpressionEvaluator, PBExpressionReader and PBKinds, the evaluation of the expression language --

proto_db v2.0.0rc6 semantic/expressions.py (evaluate :483-523, _read_path :537-554, describe_operand :557-583,
_number, _divide and _arithmetic :594-646, _contains, _truth, _identity, _reach and _members_of :649-723,
unwrap_entry :726-737, _aggregate and fold_terms :740-797, _orderable and _extreme :822-833, check_kinds :318-341,
period_holds :207-228, the Reader :98-161) and semantic/kinds.py (_constant_kind :41-51, in_kind :238-244), plan
phase 3, Task 7. The text form, the static check and the dependencies are exprtext.st's (PBExpressionText);
Decimal arithmetic is decimalmath.st's (PBDecimalMath, decision P3-1).

  PBExpressionEvaluator evaluate: aTree element: anElement cells: aCellsOrNil defaults: aDefaultsOrNil
      reader: aBlockOrNil
        evaluate(ast, element, reader=...): aTree evaluated with anElement as the current element. aCellsOrNil
        holds what identity handles designate (anything answering at:ifAbsent:, from a cell name to its record;
        nil reads no cell, and reaching a handle is PBUserError); aDefaultsOrNil the catalogued defaults of
        anElement's own type (attribute name -> value; the other records reached have none); aBlockOrNil, called
        with a record and a name, answers what that record reads for an attribute it does not hold, after
        aDefaultsOrNil (rc6's RegistryReader.default over a registry's definitions), or nil for none
  PBExpressionEvaluator evaluate: aTree element: anElement reader: aReader
        the same over a PBExpressionReader (or a subclass that reads roots, periods, ...)
  PBExpressionEvaluator foldTerms: anOperator values: aCollection
  PBExpressionEvaluator foldTerms: anOperator values: aCollection skipped: aBlockOrNil
        fold_terms: the aggregate anOperator (sum, count, min, max, avg) of the terms aCollection, as an
        aggregate folds them; aBlockOrNil is called with the number of PBUnknown terms skipped, when some are
  PBExpressionEvaluator describeOperand: aValue
        how a refusal names an operand: by its kind, never its value ('an int', 'a record of type T', ...)
  PBExpressionEvaluator toPlanner: anAst [defaults: aCollection]
        to_planner: the PBTerm, PBAnd, PBOr or PBNot condition the planner answers with indexes that is
        equivalent to anAst, or nil when anAst must run as a residual (decision P3-23)
  PBKinds kindOf: aValue         the catalog's value kind of a constant ('bool', 'int', 'decimal', 'float',
                                 'str', 'bytes', 'datetime', 'date', 'time', 'timedelta', 'uuid'), or nil
  PBKinds inKind: aKind value: aValue
                                 aValue given in the numeric kind it is declared to have: an Integer of a
                                 'decimal' term is the same number as a Decimal, anything else itself

The answer is a canonical value, PBMissing default (absent), PBUnknown default or PBNoValue default, a Boolean,
or a PBTuple of the members reached (a via, a bare root), in first-reached order. As in rc6, evaluate does not
check the whole tree first: each node is checked as evaluation reaches it (PBExpressionText's own check, as in a
query, so the origins root and cell are evaluated), and a node past MAX_EXPRESSION_DEPTH is refused there; a
reader checks the whole tree with PBExpressionText check: before evaluating it.

The semantics are rc6's, refusal texts included:
  - arithmetic (+ - * /) takes Integers and finite Decimals: +, - and * of two Integers stay Integers, any other
    pair computes exactly in rc6's _EXACT context (PBDecimalMath), and / is always the Decimal quotient at 28
    digits; a zero divisor (any numeric zero, 0, 0.00 or -0) is 'division by zero in ''/''', checked before
    dividing, so no infinity is ever answered; an operand PBUnknown gives PBUnknown, else PBNoValue gives
    PBNoValue, else an absent one gives absent, but an operand of a wrong kind is refused whatever the other is;
  - a comparison is D28's (proto_db query.terms.compare): absent, unknown and no value are never equal or ordered,
    '!=' included; '==' is order-key equality; an ordering holds only within one type rank, so a comparison
    across kinds is false;
  - and, or and not take Booleans, an absent, unknown or no-value operand counting as false; and and or stop at
    the first operand that decides;
  - an attribute path reads the stored own attribute of its last step, then the catalogued default, else
    absent; every earlier step follows a role (a handle through the cells, a version-bound reference to its
    version);
  - a via, a bare root and an aggregate's 'over' reach each member once (a handle by its cell name, a
    version-bound reference by its entity and its version's oid, a record by its oid); an entry record
    {member, key} stands for its member; an absent root or role has no members (R265);
  - sum folds + from the Integer 0, count counts members, min and max keep the first least or greatest term by
    order key, avg is the quotient of the sum by the number of terms; a term absent, unknown or with no value
    contributes nothing, and min, max and avg of nothing are absent.

PBExpressionReader is rc6's Reader with the vector reader's cells and defaults (tests/conformance/generate.py
_vector_reader). With agentRules true (rc6's agent_rules, R283), a comparison of two present orderable operands
of different type ranks is PBValidationError instead of false, as is min or max over terms of different ranks; a
catalog-declared expression evaluated meanwhile (a computed attribute) runs with a reader of its own, without them,
as rc6's total_rules has it."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/keys'.
Import from: 'protobase/codec'.
Import from: 'protobase/catalog'.
Import from: 'protobase/collections'.
Import from: 'protobase/records'.
Import from: 'protobase/exprtext'.
Import from: 'protobase/terms'.
Import from: 'protobase/decimalmath'.
Import from: 'decimal'.
Import from: 'calendar'.
Import from: 'uuid'.

Object subclass: #PBExpressionReader instanceVariableNames: 'cells defaults element fallback agentRules readPeriods'.
Object subclass: #PBExpressionEvaluator.
Object subclass: #PBKinds.

"=== PBExpressionReader (expressions.py Reader, :98-161) ==========================================="

"A reader of aCellsOrNil (cell name -> record) and of the catalogued defaults aDefaultsOrNil of anElement's
 type, with aBlockOrNil answering what any record reads for an attribute it does not hold, after those
 defaults; agentRules false."
PBExpressionReader class >> cells: aCellsOrNil defaults: aDefaultsOrNil element: anElement fallback: aBlockOrNil
  ^ self basicNew _setCells: aCellsOrNil defaults: aDefaultsOrNil element: anElement fallback: aBlockOrNil agentRules: false.

"The same, reading under aPeriodsOrNil (a PBPeriods, nil for none): the periods of the query a computed value is
 evaluated in (rc6's reading_periods; plan Task 14a fix round 1). inPeriod: and recomputed:name: answer by them."
PBExpressionReader class >> cells: aCellsOrNil defaults: aDefaultsOrNil element: anElement fallback: aBlockOrNil periods: aPeriodsOrNil
  ^ (self cells: aCellsOrNil defaults: aDefaultsOrNil element: anElement fallback: aBlockOrNil)
    _setReadPeriods: aPeriodsOrNil.

"The schema over aModel whose parts a check through this reader may read; nil: a reader with no schema."
PBExpressionReader >> _schemaFor: aModel
  ^ nil.

PBExpressionReader >> _setReadPeriods: aPeriodsOrNil
  "Runs once, on a fresh instance, after _setCells:defaults:element:fallback:agentRules:."
  readPeriods isNil ifFalse: [^ PBUserError signal: 'PBExpressionReader is immutable'].
  readPeriods := aPeriodsOrNil.
  ^ self.

"A reader of no cell, no root and no default (rc6's _NO_READER)."
PBExpressionReader class >> new
  ^ self cells: nil defaults: nil element: nil fallback: nil.

PBExpressionReader >> _setCells: aCellsOrNil defaults: aDefaultsOrNil element: anElement fallback: aBlockOrNil agentRules: aBoolean
  "Runs once, on a fresh instance."
  agentRules isNil ifFalse: [^ PBUserError signal: 'PBExpressionReader is immutable'].
  cells := aCellsOrNil.
  defaults := aDefaultsOrNil.
  element := anElement.
  fallback := aBlockOrNil.
  agentRules := aBoolean.
  ^ self.

"The same reader under the agent-query rules (R283): a comparison across type ranks is refused."
PBExpressionReader >> withAgentRules
  ^ (self class basicNew _setCells: cells defaults: defaults element: element fallback: fallback agentRules: true)
    _setReadPeriods: readPeriods.

"Whether the agent-query rules hold (rc6's refusing())."
PBExpressionReader >> agentRules
  ^ agentRules == true.

"The value of the cell aName (a record), or nil when there is no such cell; PBUserError without cells."
PBExpressionReader >> cell: aName
  cells isNil ifTrue: [
    ^ PBUserError signal: 'Evaluating this expression reaches the identity handle ' , (PBExpressionText _repr: aName)
      , ': pass a reader that reads cells'].
  ^ cells at: aName ifAbsent: [nil].

"The value of the root aName, or nil when there is no such root: this reader reads none (PBUserError); a
 query's reader reads them."
PBExpressionReader >> root: aName
  ^ PBUserError signal: 'Evaluating this expression reads the root ' , (PBExpressionText _repr: aName)
    , ': pass a reader that reads roots'.

"The catalogued default of the attribute aName for aRecord, which does not hold it, or PBMissing default."
PBExpressionReader >> default: aRecord name: aName
  (defaults notNil and: [aRecord == element and: [defaults includesKey: aName]]) ifTrue: [^ defaults at: aName].
  fallback isNil ifTrue: [^ PBMissing default].
  ^ fallback value: aRecord value: aName.

"What a path step aName that is not the last reads when aRecord does not hold it: absent."
PBExpressionReader >> absent: aRecord name: aName
  ^ PBMissing default.

"The element a role's stored value designates: a handle's cell (absent when the cell is), a version-bound
 reference's version, anything else itself."
PBExpressionReader >> follow: aValue
  | found |
  (aValue isClassObject not and: [aValue isKindOf: PBMutableObject]) ifTrue: [
    found := self cell: aValue name.
    ^ found isNil ifTrue: [PBMissing default] ifFalse: [found]].
  (PBExpressionEvaluator _isBoundReference: aValue) ifTrue: [^ aValue at: 'version'].
  ^ aValue.

"The element the value aValue of the role aStep of aHolder designates (a lineage binding is the catalog
 reader's, D111): follow:."
PBExpressionReader >> followRole: aHolder step: aStep value: aValue
  ^ self follow: aValue.

"The period (a Dictionary start, end, kind) of the type of aRecord, or nil: this reader knows none."
PBExpressionReader >> period: aRecord
  ^ nil.

"Whether the query being run keeps aRecord (valid time, D109): by the periods it reads under, always without."
PBExpressionReader >> inPeriod: aRecord
  ^ readPeriods isNil or: [readPeriods holds: aRecord].

"Whether the query computes the maintained aggregate aName of aRecord at its date (D109): by the periods it reads
 under, never without."
PBExpressionReader >> recomputed: aRecord name: aName
  (readPeriods notNil and: [readPeriods instant notNil]) ifFalse: [^ false].
  (aRecord isClassObject not and: [aRecord isKindOf: PBAtom]) ifFalse: [^ false].
  ^ readPeriods recomputes: (PBMigrations typeNameOf: aRecord) name: aName.

"A member aMember reached through aStep of aHolder (nil for a cell origin): the agent's check of reached
 members (checking_reached) is the agent reader's; nothing here."
PBExpressionReader >> reached: aHolder step: aStep member: aMember
  ^ self.

"Whether a check of reached members is held (rc6's checking()): the agent's query reader holds one."
PBExpressionReader >> checksReached
  ^ false.

"aCount UNKNOWN terms an aggregate skipped, counted under its term node aTermNode (rc6's _note_skipped, D83): a
 query's reader counts them (PBQueryReader, plan Task 14b); this one does not."
PBExpressionReader >> noteSkipped: aCount term: aTermNode
  ^ self.

"The members a role's stored value holds, not yet followed: a PBList's or a PBSet's elements in their order,
 the single target of a one end, none for an absent or nil value."
PBExpressionReader >> members: aValue
  (aValue isNil or: [aValue == PBMissing default]) ifTrue: [^ #()].
  (aValue isClassObject not and: [(aValue isKindOf: PBList) or: [aValue isKindOf: PBSet]]) ifTrue: [^ aValue elements].
  ^ { aValue }.

"=== PBExpressionEvaluator: entry points ==========================================================="

PBExpressionEvaluator class >> evaluate: aTree element: anElement
  ^ self evaluate: aTree element: anElement reader: PBExpressionReader new.

PBExpressionEvaluator class >> evaluate: aTree element: anElement cells: aCellsOrNil defaults: aDefaultsOrNil reader: aBlockOrNil
  ^ self evaluate: aTree element: anElement
    reader: (PBExpressionReader cells: aCellsOrNil defaults: aDefaultsOrNil element: anElement fallback: aBlockOrNil).

"evaluate (:483): aTree evaluated on anElement followed through aReader."
PBExpressionEvaluator class >> evaluate: aTree element: anElement reader: aReader
  ^ self _eval: aTree element: (aReader follow: anElement) reader: aReader depth: 1.

PBExpressionEvaluator class >> _missing
  ^ PBMissing default.

PBExpressionEvaluator class >> _isAbsent: aValue
  ^ aValue == PBMissing default or: [aValue == PBUnknown default or: [aValue == PBNoValue default]].

"_eval (:498): one node at aDepth."
PBExpressionEvaluator class >> _eval: aNode element: anElement reader: aReader depth: aDepth
  | operands node op below |
  aDepth > PBExpressionText maxExpressionDepth ifTrue: [^ PBExpressionText _tooDeep].
  operands := PBExpressionText _children: aNode inQuery: true.
  node := aNode asArray.
  op := node first.
  below := aDepth + 1.
  op = 'const' ifTrue: [^ self _constant: (node at: 2)].
  op = 'attr' ifTrue: [^ self _readPath: anElement steps: node allButFirst reader: aReader].
  (PBExpressionText arithmeticOperators includes: op) ifTrue: [
    | left |
    left := self _eval: (operands at: 1) element: anElement reader: aReader depth: below.
    ^ self _arithmetic: op left: left
      right: (self _eval: (operands at: 2) element: anElement reader: aReader depth: below)].
  (PBExpressionText comparisonOperators includes: op) ifTrue: [
    | left right |
    left := self _eval: (operands at: 1) element: anElement reader: aReader depth: below.
    right := self _eval: (operands at: 2) element: anElement reader: aReader depth: below.
    self _checkKinds: op left: left right: right reader: aReader.
    ^ self compare: left op: op with: right].
  op = 'and' ifTrue: [
    operands do: [:operand |
      (self _truth: op value: (self _eval: operand element: anElement reader: aReader depth: below) what: 'an operand')
        ifFalse: [^ false]].
    ^ true].
  op = 'or' ifTrue: [
    operands do: [:operand |
      (self _truth: op value: (self _eval: operand element: anElement reader: aReader depth: below) what: 'an operand')
        ifTrue: [^ true]].
    ^ false].
  op = 'not' ifTrue: [
    ^ (self _truth: op value: (self _eval: (operands at: 1) element: anElement reader: aReader depth: below)
      what: 'an operand') not].
  (PBExpressionText predicateOperators includes: op) ifTrue: [
    ^ (self _eval: (operands at: 1) element: anElement reader: aReader depth: below) == (self _predicateValue: op)].
  op = 'valid_at' ifTrue: [
    ^ self _validAt: anElement
      instant: (self _eval: (operands at: 1) element: anElement reader: aReader depth: below) reader: aReader].
  op = 'in' ifTrue: [
    | value |
    value := self _eval: (operands at: 1) element: anElement reader: aReader depth: below.
    ^ self _contains: value in: (self _eval: (operands at: 2) element: anElement reader: aReader depth: below)].
  (op = 'via' or: [op = 'root']) ifTrue: [^ self _membersOf: node element: anElement reader: aReader].
  ^ self _aggregate: op args: node allButFirst element: anElement reader: aReader depth: aDepth.

"canonical(node[1]): a constant's value; PBUnknown and PBNoValue are constants as they are (D83)."
PBExpressionEvaluator class >> _constant: aValue
  ((PBCodec _isAbsence: aValue) or: [aValue == PBMissing default]) ifTrue: [^ aValue].
  ^ PBCodec canonical: aValue.

PBExpressionEvaluator class >> _predicateValue: anOperator
  anOperator = 'is_missing' ifTrue: [^ PBMissing default].
  anOperator = 'is_unknown' ifTrue: [^ PBUnknown default].
  ^ PBNoValue default.

"=== paths (_read_path :537, keyspec.py _step) ====================================================="

"One path step (proto_db keyspec._step): the key aName of a map, the attribute aName of an atom (a record's
 own ones; a name no record may carry is absent), else absent."
PBExpressionEvaluator class >> storedStep: aValue name: aName
  aValue isClassObject ifTrue: [^ PBMissing default].
  ((aValue isKindOf: PBFrozenDict) or: [aValue isKindOf: Dictionary]) ifTrue: [
    ^ aValue at: aName ifAbsent: [PBMissing default]].
  (aValue isKindOf: PBAtom) ifTrue: [
    (PBAtomEnvelope _nameProblem: aName) isNil ifFalse: [^ PBMissing default].
    ^ aValue _stateAt: aName ifAbsent: [PBMissing default]].
  ^ PBMissing default.

PBExpressionEvaluator class >> _isAtom: aValue
  ^ aValue isClassObject not and: [aValue isKindOf: PBAtom].

"['attr', step...]: every step but the last follows a one role; the last reads the stored own attribute, then
 the catalogued default, else absent (preflight F15)."
PBExpressionEvaluator class >> _readPath: anElement steps: aSteps reader: aReader
  | value last found |
  value := anElement.
  1 to: aSteps size - 1 do: [:i |
    | step stored holder |
    step := aSteps at: i.
    stored := self storedStep: value name: step.
    (stored == PBMissing default and: [self _isAtom: value]) ifTrue: [stored := aReader absent: value name: step].
    holder := value.
    value := aReader followRole: holder step: step value: stored.
    value == PBMissing default ifTrue: [^ value].
    aReader reached: holder step: step member: value.
    (aReader inPeriod: value) ifFalse: [^ PBMissing default]].
  last := aSteps last.
  found := self storedStep: value name: last.
  (found ~~ PBMissing default and: [aReader recomputed: value name: last]) ifTrue: [found := PBMissing default].
  ^ (found == PBMissing default and: [self _isAtom: value])
    ifTrue: [aReader default: value name: last]
    ifFalse: [found].

"=== describing an operand (describe_operand :557) ================================================"

"Python's type(aValue).__name__ for a value an operand may hold."
PBExpressionEvaluator class >> _pyTypeName: aValue
  aValue isClassObject ifTrue: [^ 'type'].
  (aValue isKindOf: DateTime) ifTrue: [^ 'datetime'].
  (aValue isKindOf: CalendarDate) ifTrue: [^ 'date'].
  (aValue isKindOf: TimeOfDay) ifTrue: [^ 'time'].
  (aValue isKindOf: TimeSpan) ifTrue: [^ 'timedelta'].
  (aValue isKindOf: UUID) ifTrue: [^ 'UUID'].
  ((aValue isKindOf: Array) or: [aValue isKindOf: OrderedCollection]) ifTrue: [^ 'list'].
  (aValue isKindOf: Dictionary) ifTrue: [^ 'dict'].
  ^ PBRegistryRoots _pyTypeName: aValue.

"Whether aValue is a version-bound reference {entity: handle, version: record} (R260)."
PBExpressionEvaluator class >> _isBoundReference: aValue
  | keys |
  aValue isClassObject ifTrue: [^ false].
  ((aValue isKindOf: PBFrozenDict) or: [aValue isKindOf: Dictionary]) ifFalse: [^ false].
  keys := aValue keys asArray.
  keys size = 2 ifFalse: [^ false].
  ((keys includes: 'entity') and: [keys includes: 'version']) ifFalse: [^ false].
  ^ (aValue at: 'entity') isClassObject not and: [(aValue at: 'entity') isKindOf: PBMutableObject].

"How a refusal names aValue: by its kind, never by its value or contents (a scalar may be a personal value)."
PBExpressionEvaluator class >> describeOperand: aValue
  | name |
  aValue == PBMissing default ifTrue: [^ 'a missing value'].
  aValue == PBUnknown default ifTrue: [^ 'an unknown value'].
  aValue == PBNoValue default ifTrue: [^ 'a value known not to exist'].
  aValue isNil ifTrue: [^ 'None'].
  (aValue isClassObject not and: [aValue isKindOf: PBMutableObject]) ifTrue: [^ 'an identity handle'].
  (aValue isClassObject not and: [((aValue isKindOf: PBFrozenDict) or: [aValue isKindOf: Dictionary])
      and: [(aValue keys asArray size = 2) and: [(aValue includesKey: 'entity') and: [aValue includesKey: 'version']]]])
    ifTrue: [^ 'a version-bound reference'].
  name := self _pyTypeName: aValue.
  (aValue isClassObject not and: [(aValue isKindOf: PBIndexedCollection) or: [
      (aValue isKindOf: PBTuple) or: [(aValue isKindOf: PBFrozenList) or: [(aValue isKindOf: PBFrozenDict) or: [
      (aValue isKindOf: Array) or: [(aValue isKindOf: OrderedCollection) or: [aValue isKindOf: Dictionary]]]]]]])
    ifTrue: [^ 'a collection (' , name , ')'].
  (self _isAtom: aValue) ifTrue: [
    | typeName |
    "A record of a type with no class (a PBOpaqueAtom, a converted PBEntityRecord; P3-19) is named by its own type
     name, as rc6 names an opaque atom by the per-name class it makes for it (core/atom.py opaque_class)."
    typeName := ((aValue isKindOf: PBOpaqueAtom) or: [aValue isKindOf: PBEntityRecord])
      ifTrue: [aValue typeName]
      ifFalse: [aValue class typeName].
    ^ 'a record of type ' , ((typeName isString and: [typeName isSymbol not]) ifTrue: [typeName] ifFalse: [name])].
  ^ (('aeiou' includes: name first asLowercase) ifTrue: ['an '] ifFalse: ['a ']) , name.

"rc6's _operand_error: a PBValidationError whose message names aValue by describeOperand:, carrying that description
 as its operand mark (the agent boundary reports it without the message)."
PBExpressionEvaluator class >> _operandError: aMessage value: aValue
  ^ (PBValidationError new markOperand: (self describeOperand: aValue)) signal: aMessage.

PBExpressionEvaluator class >> _repr: anOperator
  ^ PBExpressionText _repr: anOperator.

"=== arithmetic (_number, _divide, _arithmetic :594-646) ==========================================="

PBExpressionEvaluator class >> _number: anOperator value: aValue
  ((self _isAbsent: aValue) or: [aValue isClassObject not and: [aValue isInteger]]) ifTrue: [^ aValue].
  (aValue isClassObject not and: [aValue isKindOf: Decimal]) ifTrue: [
    aValue isFinite ifFalse: [
      ^ self _operandError: 'Operator ' , (self _repr: anOperator) , ' needs a finite decimal, not an infinite or NaN one'
        value: aValue].
    ^ aValue].
  ^ self _operandError: 'Operator ' , (self _repr: anOperator) , ' takes int and decimal operands only, not '
    , (self describeOperand: aValue) value: aValue.

"Whether aNumber (an Integer or a finite Decimal) is a zero: Python's right == 0, true for 0, 0.00 and -0."
PBExpressionEvaluator class >> _isZero: aNumber
  aNumber isInteger ifTrue: [^ aNumber = 0].
  ^ aNumber coefficient = 0.

"left / right for two present numbers: the Decimal quotient at 28 digits rounded half even (an Integer over an
 Integer gives a Decimal); a zero divisor is refused before dividing, naming no value."
PBExpressionEvaluator class >> _divide: aLeft by: aRight
  (self _isZero: aRight) ifTrue: [^ PBValidationError signal: 'division by zero in ''/'''].
  ^ [PBDecimalMath divide: aLeft by: aRight] on: PBDecimalTrap do: [:e |
    e return: (PBValidationError signal: 'Operator ''/'' cannot give its result: it is outside the range of decimals')].

"+, -, * or / (R264): PBUnknown wins, then PBNoValue, then absent; an operand of a wrong kind is refused first."
PBExpressionEvaluator class >> _arithmetic: anOperator left: aLeft right: aRight
  | left right |
  left := self _number: anOperator value: aLeft.
  right := self _number: anOperator value: aRight.
  (left == PBUnknown default or: [right == PBUnknown default]) ifTrue: [^ PBUnknown default].
  (left == PBNoValue default or: [right == PBNoValue default]) ifTrue: [^ PBNoValue default].
  (left == PBMissing default or: [right == PBMissing default]) ifTrue: [^ PBMissing default].
  anOperator = '/' ifTrue: [^ self _divide: left by: right].
  (left isInteger and: [right isInteger]) ifTrue: [
    anOperator = '+' ifTrue: [^ left + right].
    anOperator = '-' ifTrue: [^ left - right].
    ^ left * right].
  ^ [anOperator = '+'
      ifTrue: [PBDecimalMath exactAdd: left to: right]
      ifFalse: [anOperator = '-'
        ifTrue: [PBDecimalMath exactSubtract: right from: left]
        ifFalse: [PBDecimalMath exactMultiply: left by: right]]]
    on: PBDecimalTrap do: [:e |
      e return: (PBValidationError signal: 'Operator ' , (self _repr: anOperator)
        , ' cannot give its result exactly: it needs more digits than exact decimal arithmetic keeps')].

"=== comparison (query.terms.compare, D28; check_kinds :318) ======================================="

PBExpressionEvaluator class >> _isOrderable: aValue
  ^ PBKeys isOrderable: aValue.

PBExpressionEvaluator class >> _mirrored: anOperator
  anOperator = '<' ifTrue: [^ '>'].
  anOperator = '<=' ifTrue: [^ '>='].
  anOperator = '>' ifTrue: [^ '<'].
  anOperator = '>=' ifTrue: [^ '<='].
  ^ anOperator.

"The scalar comparison aLeft anOperator aRight of D28, as proto_db's query.terms.compare (the code a planner
 Term matches with): absent, unknown and no value make every comparison false; '==' is order-key equality and
 '!=' its negation between orderable values; an unorderable operand equals nothing; an ordering holds only
 within one type rank."
PBExpressionEvaluator class >> compare: aLeft op: anOperator with: aRight
  | left right op k v |
  ((self _isAbsent: aLeft) or: [self _isAbsent: aRight]) ifTrue: [^ false].
  left := aLeft. right := aRight. op := anOperator.
  (self _isOrderable: right) ifFalse: [
    (self _isOrderable: left) ifFalse: [^ op = '!='].
    left := aRight. right := aLeft. op := self _mirrored: anOperator].
  op = '!=' ifTrue: [^ ((self _isOrderable: left) and: [(PBKeys orderKey: left) = (PBKeys orderKey: right)]) not].
  (self _isOrderable: left) ifFalse: [^ false].
  k := PBKeys orderKey: left.
  v := PBKeys orderKey: right.
  op = '==' ifTrue: [^ k = v].
  k rank = v rank ifFalse: [^ false].
  op = '<' ifTrue: [^ k < v].
  op = '<=' ifTrue: [^ k <= v].
  op = '>' ifTrue: [^ k > v].
  ^ k >= v.

"The name of each D28 type rank, as a refusal names an operand's kind (_RANK_NAMES)."
PBExpressionEvaluator class >> _rankNames
  ^ #('missing' 'nil' 'boolean' 'number' 'text' 'bytes' 'date' 'time' 'time with a time zone' 'datetime'
    'datetime with a time zone' 'duration' 'uuid' 'tuple' 'record' 'identity handle' 'unknown value'
    'value known not to exist').

"check_kinds: under the agent rules, a comparison of two present orderable operands of different type ranks
 is refused (D28 would make it false for every value)."
PBExpressionEvaluator class >> _checkKinds: anOperator left: aLeft right: aRight reader: aReader
  | lrank rrank |
  aReader agentRules ifFalse: [^ self].
  ((self _isAbsent: aLeft) or: [(self _isAbsent: aRight) or: [aLeft isNil or: [aRight isNil]]]) ifTrue: [^ self].
  ((self _isOrderable: aLeft) and: [self _isOrderable: aRight]) ifFalse: [^ self].
  lrank := (PBKeys orderKey: aLeft) rank.
  rrank := (PBKeys orderKey: aRight) rank.
  lrank = rrank ifTrue: [^ self].
  ^ PBValidationError new markPlain; signal: 'Operator ' , (self _repr: anOperator) , ' compares a ' , (self _rankNames at: lrank + 1)
    , ' with a ' , (self _rankNames at: rrank + 1)
    , ': values of different kinds are never equal or ordered, so an agent query refuses the comparison instead of answering it as false'.

"=== in, truth, valid_at ============================================================================="

"['in', a, b]: whether some item of the list or tuple aCollection equals aValue by order key; an absent,
 unknown or no-value aValue is in nothing (D83); any other aCollection is refused."
PBExpressionEvaluator class >> _contains: aValue in: aCollection
  (aCollection isClassObject not and: [(aCollection isKindOf: PBFrozenList) or: [(aCollection isKindOf: PBTuple)
      or: [(aCollection isKindOf: Array) or: [aCollection isKindOf: OrderedCollection]]]]) ifFalse: [
    ^ self _operandError: 'Operator ''in'' needs a list or a tuple as its second operand, not '
      , (self describeOperand: aCollection) value: aCollection].
  (self _isAbsent: aValue) ifTrue: [^ false].
  aCollection asArray do: [:item | (PBKeys orderKey: aValue) = (PBKeys orderKey: item) ifTrue: [^ true]].
  ^ false.

"A logic operand of anOperator: a Boolean, or absent, unknown or no value, each false (D83)."
PBExpressionEvaluator class >> _truth: anOperator value: aValue what: aWhat
  (aValue == true or: [aValue == false]) ifTrue: [^ aValue].
  (self _isAbsent: aValue) ifTrue: [^ false].
  ^ self _operandError: 'Operator ' , (self _repr: anOperator) , ' needs a boolean as ' , aWhat , ', not '
    , (self describeOperand: aValue) value: aValue.

"['valid_at', instant]: whether the period of the record anElement holds at anInstant (D109)."
PBExpressionEvaluator class >> _validAt: anElement instant: anInstant reader: aReader
  | period |
  period := (self _isAtom: anElement) ifTrue: [aReader period: anElement] ifFalse: [nil].
  period isNil ifTrue: [
    ^ self _operandError: 'Operator ''valid_at'' reads the period of the record, and ' , (self describeOperand: anElement)
      , ' has no period (its type declares no __validity__)' value: anElement].
  ^ self periodHolds: period record: anElement instant: anInstant owner: anElement class typeName.

"Whether anInstant is an instant of the period kind aKind: a date that is not a datetime for 'date', a datetime
 for 'datetime'."
PBExpressionEvaluator class >> instant: anInstant ofKind: aKind
  aKind = 'datetime' ifTrue: [^ anInstant isClassObject not and: [anInstant isKindOf: DateTime]].
  ^ anInstant isClassObject not and: [(anInstant isKindOf: CalendarDate) and: [(anInstant isKindOf: DateTime) not]].

"period_holds (:207): whether aRecord of the type anOwner, whose period is aPeriod (a Dictionary start, end,
 kind), holds at anInstant: start <= anInstant < end (an absent or nil end is open; a record without a start
 never holds). An instant of another kind than the period's, or bounds that do not compare with it, are
 PBValidationError."
PBExpressionEvaluator class >> periodHolds: aPeriod record: aRecord instant: anInstant owner: anOwner
  | kind start end absent before |
  kind := aPeriod at: 'kind'.
  (self instant: anInstant ofKind: kind) ifFalse: [
    ^ PBValidationError new markPlain; signal: 'The period of ' , (self _repr: anOwner) , ' is of ' , kind , 's, and the instant it is read at is '
      , (self describeOperand: anInstant) , ': give the instant as a ' , kind].
  start := self storedStep: aRecord name: (aPeriod at: 'start').
  end := self storedStep: aRecord name: (aPeriod at: 'end').
  absent := [:v | v isNil or: [self _isAbsent: v]].
  (absent value: start) ifTrue: [^ false].
  "Python compares the stored bounds with the instant directly: values of different ranks (a date with a
   datetime, a naive datetime with an aware one) raise TypeError, refused here with rc6's text."
  before := [:a :b |
    | ka kb |
    ka := [PBKeys orderKey: a] on: PBValidationError do: [:e | e return: nil].
    kb := PBKeys orderKey: b.
    (ka isNil or: [ka rank ~= kb rank]) ifTrue: [
      ^ PBValidationError new markPlain; signal: 'The period of ' , (self _repr: anOwner)
        , ' and the instant it is read at do not compare (one has a time zone and the other has none): give the instant as the period''s values are stored'].
    ka compareWith: kb].
  (before value: start value: anInstant) <= 0 ifFalse: [^ false].
  (absent value: end) ifTrue: [^ true].
  ^ (before value: end value: anInstant) > 0.

"=== members (_identity, _reach, _members_of, unwrap_entry :649-737) ================================"

"What makes two reached members one member: a handle by its cell name, a version-bound reference by its
 entity's cell name and its version's oid, a record by its oid; anything else is refused."
PBExpressionEvaluator class >> _identity: aMember
  (aMember isClassObject not and: [aMember isKindOf: PBMutableObject]) ifTrue: [^ { #handle. aMember name }].
  ((self _isBoundReference: aMember) and: [self _isAtom: (aMember at: 'version')]) ifTrue: [
    ^ { #version. (aMember at: 'entity') name. (aMember at: 'version') oid }].
  (self _isAtom: aMember) ifTrue: [^ { #record. aMember oid }].
  ^ self _operandError: 'A role holds records, identity handles or version-bound references, not '
    , (self describeOperand: aMember) value: aMember.

"Adds to aFound each member of aRaws not yet in aSeen, followed; a handle whose cell is absent contributes
 nothing. With a holder, every member is reported as reached through aStep."
PBExpressionEvaluator class >> _reach: aRaws into: aFound seen: aSeen reader: aReader holder: aHolder step: aStep
  aRaws do: [:raw |
    | key followed |
    key := self _identity: raw.
    (aSeen includesKey: key)
      ifTrue: [followed := aSeen at: key]
      ifFalse: [
        followed := aHolder isNil
          ifTrue: [aReader follow: raw]
          ifFalse: [aReader followRole: aHolder step: aStep value: raw].
        aSeen at: key put: followed.
        (followed ~~ PBMissing default and: [aReader inPeriod: followed]) ifTrue: [aFound addLast: followed]].
    (aHolder notNil and: [followed ~~ PBMissing default]) ifTrue: [
      aReader reached: aHolder step: aStep member: followed]].

"The members a via or a bare root gives, from its origin through each role in turn, each once, in
 first-reached order (a PBTuple)."
PBExpressionEvaluator class >> _membersOf: aNode element: anElement reader: aReader
  | node origin roles kind current |
  node := aNode asArray.
  node first = 'root'
    ifTrue: [origin := node. roles := #()]
    ifFalse: [origin := (node at: 2) asArray. roles := node copyFrom: 3 to: node size].
  kind := origin first.
  current := OrderedCollection new.
  kind = 'self'
    ifTrue: [current addLast: anElement]
    ifFalse: [
      kind = 'cell'
        ifTrue: [
          | found |
          found := aReader cell: (origin at: 2).
          found isNil ifFalse: [
            current addLast: found.
            aReader reached: nil step: (origin at: 2) member: found]]
        ifFalse: [
          self _reach: (aReader members: (aReader root: (origin at: 2))) into: current seen: Dictionary new
            reader: aReader holder: nil step: nil]].
  roles do: [:role |
    | hop seen |
    hop := OrderedCollection new.
    seen := Dictionary new.
    current do: [:member |
      self _reach: ((aReader members: (self storedStep: member name: role)) collect: [:raw | self unwrapEntry: raw])
        into: hop seen: seen reader: aReader holder: member step: role].
    current := hop].
  ^ PBTuple _trustedOn: current asArray.

"The member an element of a role's collection stands for: an entry record (a plain PBObject without parents
 whose fields are member and optionally key, R262) stands for its member; any other element for itself."
PBExpressionEvaluator class >> unwrapEntry: aRaw
  | names |
  (aRaw isClassObject not and: [aRaw class == PBObject]) ifFalse: [^ aRaw].
  aRaw _persistedParents isNil ifFalse: [^ aRaw].
  names := aRaw state keys asArray.
  ((names includes: 'member') and: [names allSatisfy: [:each | each = 'member' or: [each = 'key']]]) ifFalse: [^ aRaw].
  ^ aRaw state at: 'member'.

"=== aggregates (_aggregate, fold_terms :740-797) ================================================="

"['sum', over, term, where?], ['count', over, where?], ['min' | 'max' | 'avg', over, term, where?]."
PBExpressionEvaluator class >> _aggregate: anOperator args: anArgs element: anElement reader: aReader depth: aDepth
  | over below members term where |
  over := anArgs first.
  below := aDepth + 1.
  (PBExpressionText _isText: over)
    ifTrue: [members := self _membersOf: { 'via'. { 'self' }. over } element: anElement reader: aReader]
    ifFalse: [
      below > PBExpressionText maxExpressionDepth ifTrue: [^ PBExpressionText _tooDeep].
      PBExpressionText _children: over inQuery: true.
      members := self _membersOf: over element: anElement reader: aReader].
  anOperator = 'count'
    ifTrue: [term := nil. where := anArgs size > 1 ifTrue: [anArgs at: 2] ifFalse: [nil]]
    ifFalse: [term := anArgs at: 2. where := anArgs size > 2 ifTrue: [anArgs at: 3] ifFalse: [nil]].
  "rc6 folds a generator: a member's where and term are evaluated as the fold reaches it, so a refusal of the
   fold (a term of a wrong kind) stops before later members are read."
  ^ self _fold: anOperator over: members
    term: [:member |
      (where notNil and: [(self _truth: anOperator
          value: (self _eval: where element: member reader: aReader depth: below) what: 'its where') not])
        ifTrue: [#()]
        ifFalse: [{ term isNil ifTrue: [1] ifFalse: [self _eval: term element: member reader: aReader depth: below] }]]
    reader: aReader skipped: [:count | aReader noteSkipped: count term: term].

PBExpressionEvaluator class >> foldTerms: anOperator values: aCollection
  ^ self foldTerms: anOperator values: aCollection skipped: nil.

"fold_terms (:760): the aggregate anOperator of the terms aCollection (each a value or PBMissing default);
 count counts every value; a PBUnknown or PBNoValue term is skipped, and aBlockOrNil is called with the number
 of PBUnknown terms skipped, when there are some."
PBExpressionEvaluator class >> foldTerms: anOperator values: aCollection skipped: aBlockOrNil
  ^ self _fold: anOperator over: aCollection term: [:value | { value }] reader: PBExpressionReader new skipped: aBlockOrNil.

"The fold of anOperator over the items of aCollection, aTermBlock answering each item's terms: an Array of
 one term, or an empty Array for an item its where excludes. The wrapper, not a marker value, tells the two
 apart, so no term (a String 'skip' included: protoST makes a short String identical to the Symbol of the same
 characters) is ever taken for an exclusion."
PBExpressionEvaluator class >> _fold: anOperator over: aCollection term: aTermBlock reader: aReader skipped: aBlockOrNil
  | total count best skipped |
  total := 0. count := 0. best := PBMissing default. skipped := 0.
  aCollection do: [:item |
    | terms value |
    terms := aTermBlock value: item.
    terms isEmpty ifFalse: [
      value := terms first.
      anOperator = 'count'
        ifTrue: [count := count + 1]
        ifFalse: [
          (value == PBUnknown default or: [value == PBNoValue default])
            ifTrue: [value == PBUnknown default ifTrue: [skipped := skipped + 1]]
            ifFalse: [
              (anOperator = 'min' or: [anOperator = 'max'])
                ifTrue: [
                  value == PBMissing default ifFalse: [
                    self _orderable: anOperator value: value.
                    best := best == PBMissing default
                      ifTrue: [value]
                      ifFalse: [self _extreme: anOperator best: best value: value reader: aReader]]]
                ifFalse: [
                  value := self _number: anOperator value: value.
                  value == PBMissing default ifFalse: [
                    count := count + 1.
                    total := self _arithmetic: '+' left: total right: value]]]]]].
  (skipped > 0 and: [aBlockOrNil notNil]) ifTrue: [aBlockOrNil value: skipped].
  anOperator = 'count' ifTrue: [^ count].
  anOperator = 'avg' ifTrue: [^ count = 0 ifTrue: [PBMissing default] ifFalse: [self _divide: total by: count]].
  ^ (anOperator = 'min' or: [anOperator = 'max']) ifTrue: [best] ifFalse: [total].

"A min or max term without an order key (a list, a map, NaN) is refused, whatever the member count."
PBExpressionEvaluator class >> _orderable: anOperator value: aValue
  (self _isOrderable: aValue) ifFalse: [
    ^ self _operandError: 'Operator ' , (self _repr: anOperator) , ' needs terms that have an order, not '
      , (self describeOperand: aValue) value: aValue].

"The one of aBest and aValue that min or max keeps: aValue only when it orders strictly before (min) or after
 (max) aBest, so the first of equal terms stays."
PBExpressionEvaluator class >> _extreme: anOperator best: aBest value: aValue reader: aReader
  | low high |
  self _checkKinds: anOperator left: aBest right: aValue reader: aReader.
  low := PBKeys orderKey: aValue.
  high := PBKeys orderKey: aBest.
  ^ (anOperator = 'min' ifTrue: [low < high] ifFalse: [low > high]) ifTrue: [aValue] ifFalse: [aBest].

"=== translation to the planner (to_planner :831, _single_attr :846, _translate :852) ==============="

PBExpressionEvaluator class >> toPlanner: anAst
  ^ self toPlanner: anAst defaults: #().

"to_planner: the planner condition equivalent to anAst, or nil when it must run as a residual (decision P3-23).
 [cmp, ['attr', name], ['const', v]] (or mirrored) becomes PBTerm path: name op: cmp value: v, and and/or/not of
 such become PBAnd/PBOr/PBNot; anything else (two attributes, a path, arithmetic, an operand no index orders, a
 constant MISSING, UNKNOWN or NO_VALUE) is nil. aDefaults names the fields that declare a catalogued default: a
 predicate on one is nil, because an index sees MISSING where evaluation sees the default (preflight F16). The tree
 is checked first, as in a query (PBExpressionText check:inQuery:)."
PBExpressionEvaluator class >> toPlanner: anAst defaults: aDefaults
  PBExpressionText check: anAst inQuery: true.
  ^ self _translate: anAst defaults: aDefaults asArray.

"The name of a one-step attr node that is no dotted path and no '@' name, or nil."
PBExpressionEvaluator class >> _singleAttr: aNode
  | node |
  node := aNode asArray.
  (node first = 'attr' and: [node size = 2 and: [((node at: 2) includes: $.) not and: [((node at: 2) beginsWith: '@') not]]])
    ifTrue: [^ node at: 2].
  ^ nil.

PBExpressionEvaluator class >> _translate: aNode defaults: aDefaults
  | node op |
  node := aNode asArray.
  op := node first.
  (PBExpressionText comparisonOperators includes: op) ifTrue: [
    | left right name value |
    left := (node at: 2) asArray.
    right := (node at: 3) asArray.
    (right first = 'const' and: [(self _singleAttr: left) notNil])
      ifTrue: [name := self _singleAttr: left. value := right at: 2]
      ifFalse: [
        (left first = 'const' and: [(self _singleAttr: right) notNil]) ifFalse: [^ nil].
        name := self _singleAttr: right. value := left at: 2. op := self _mirrored: op].
    (aDefaults includes: name) ifTrue: [^ nil].
    ^ [PBTerm path: name op: op value: value] on: PBValidationError do: [:e | e return: nil]].
  (op = 'and' or: [op = 'or']) ifTrue: [
    | parts |
    parts := node allButFirst collect: [:operand | self _translate: operand defaults: aDefaults].
    (parts includes: nil) ifTrue: [^ nil].
    parts size = 1 ifTrue: [^ parts first].
    ^ (op = 'and' ifTrue: [PBAnd] ifFalse: [PBOr]) withAll: parts].
  op = 'not' ifTrue: [
    | inner |
    inner := self _translate: (node at: 2) defaults: aDefaults.
    ^ inner isNil ifTrue: [nil] ifFalse: [PBNot of: inner]].
  ^ nil.

"=== PBKinds (kinds.py _constant_kind :41, in_kind :238) =========================================="

"The catalog's value kind of the constant aValue, or nil when it is none of them."
PBKinds class >> kindOf: aValue
  aValue isClassObject ifTrue: [^ nil].
  (aValue == true or: [aValue == false]) ifTrue: [^ 'bool'].
  aValue isInteger ifTrue: [^ 'int'].
  (aValue isKindOf: Decimal) ifTrue: [^ 'decimal'].
  aValue isFloat ifTrue: [^ 'float'].
  (aValue isString and: [aValue isSymbol not]) ifTrue: [^ 'str'].
  (aValue isKindOf: ByteArray) ifTrue: [^ 'bytes'].
  (aValue isKindOf: DateTime) ifTrue: [^ 'datetime'].
  (aValue isKindOf: CalendarDate) ifTrue: [^ 'date'].
  (aValue isKindOf: TimeOfDay) ifTrue: [^ 'time'].
  (aValue isKindOf: TimeSpan) ifTrue: [^ 'timedelta'].
  (aValue isKindOf: UUID) ifTrue: [^ 'uuid'].
  ^ nil.

"aValue given in the numeric kind aKind it is declared to have: an Integer (never a Boolean) of a 'decimal'
 term is the same number as a Decimal of exponent 0 (a sum over no member, or over Integers an earlier writer
 stored); anything else is aValue itself."
PBKinds class >> inKind: aKind value: aValue
  (aKind = 'decimal' and: [aValue isClassObject not and: [aValue isInteger]]) ifTrue: [
    ^ Decimal sign: (aValue < 0 ifTrue: [1] ifFalse: [0]) coefficient: aValue abs exponent: 0].
  ^ aValue.

"=== PBKinds checkKinds (kinds.py query_refusals :395 and _Judge :297; plan Task 15, decision P3-25) ========"

"kinds.py _RANKS: the D28 type rank of the values of each declared kind, by the name a refusal gives it."
PBKinds class >> rankOf: aKind
  aKind isNil ifTrue: [^ nil].
  #(#('int' 'number') #('decimal' 'number') #('float' 'number') #('bool' 'boolean') #('str' 'text')
    #('bytes' 'bytes') #('date' 'date') #('time' 'time') #('datetime' 'datetime') #('timedelta' 'duration')
    #('uuid' 'uuid')) do: [:pair | pair first = aKind ifTrue: [^ pair last]].
  ^ nil.

"kinds.py _SPELLED: how the agent's JSON spells a constant of a kind JSON has no literal for, or nil."
PBKinds class >> spelledOf: aKind
  #(#('date' '{"date": "YYYY-MM-DD"}') #('datetime' '{"datetime": "YYYY-MM-DDTHH:MM:SS"}')
    #('time' '{"time": "HH:MM:SS"}') #('decimal' '{"decimal": "10.50"}') #('bytes' '{"bytes": base64}'))
    do: [:pair | pair first = aKind ifTrue: [^ pair last]].
  ^ nil.

"kinds.py _BOOLEAN_REPAIR."
PBKinds class >> booleanRepair
  ^ 'make a boolean of the value first, with a comparison (for instance ''x != 0'' or ''x == "yes"'')'.

"Whether aNode is an expression node: a non-empty list whose first item is a String."
PBKinds class >> _isNode: aNode
  ^ (aNode isClassObject not and: [aNode isKindOf: Array]) and: [aNode notEmpty and: [PBCatalogModel _isText: aNode first]].

"kinds.py _what: how a refusal names the term aNode, an attribute by its path, a constant by its kind, anything else
 as a term (never a value)."
PBKinds class >> whatOf: aTerm
  | node |
  node := PBSchema _plainNode: aTerm.
  ((self _isNode: node) and: [node first = 'attr']) ifTrue: [
    ^ PBStatements repr: ('.' join: (node allButFirst collect: [:step |
      (PBCatalogModel _isText: step) ifTrue: [step] ifFalse: [step printString]]))].
  ((self _isNode: node) and: [node first = 'const']) ifTrue: [^ 'a constant'].
  ^ 'a term'.

"PBKinds checkKinds: aTree schema: aSchema type: aTypeName (kinds.py query_refusals): an Array of { path. why.
 repair. { owner type. element } }, one per operator of the query tree aTree, over members of aTypeName in the
 catalog of aSchema, applied to declared kinds it cannot take: a comparison of two kinds whose values are never
 equal or ordered (false for every value by D28), arithmetic, sum or avg over a kind other than int and decimal,
 and, or or not over a value that is not a boolean, an in whose list of constants holds a kind of another rank
 than its term's. path is the slash path of the operator in the tree ('/aggregate' for the query's own sum or
 avg), why names the operator, the terms (an attribute by its path, a constant by its kind, never its value) and
 their kinds, repair what to write instead, and the element is the catalog element the refused term reads. Only
 kinds the catalog declares are judged. Static: nothing is read. The tree is well formed (checked before)."
PBKinds class >> checkKinds: aTree schema: aSchema type: aTypeName
  | found aggregate |
  found := OrderedCollection new.
  (aTree at: 'where' ifAbsent: [nil]) isNil ifFalse: [
    self _visit: (aTree at: 'where') schema: aSchema type: aTypeName path: '/where' into: found].
  aggregate := PBSchema _plainNode: (aTree at: 'aggregate' ifAbsent: [nil]).
  (aggregate notNil and: [aggregate size > 1]) ifTrue: [
    (#('sum' 'avg') includes: aggregate first) ifTrue: [
      self _number: '/aggregate' op: aggregate first term: (aggregate at: 2) schema: aSchema type: aTypeName
        into: found].
    self _visit: (aggregate at: 2) schema: aSchema type: aTypeName path: '/aggregate/1' into: found].
  ((aTree at: 'group_by' ifAbsent: [nil]) ifNil: [#()]) asArray doWithIndex: [:term :i |
    self _visit: term schema: aSchema type: aTypeName path: '/group_by/' , (i - 1) printString into: found].
  ((aTree at: 'order_by' ifAbsent: [nil]) ifNil: [#()]) asArray doWithIndex: [:entry :i |
    | item |
    item := PBSchema _plainNode: entry.
    ((item isClassObject not and: [item isKindOf: Array]) and: [item notEmpty
        and: [(PBSemanticQueryEngine _isAggregateMarker: item first) not]]) ifTrue: [
      self _visit: item first schema: aSchema type: aTypeName path: '/order_by/' , (i - 1) printString , '/0'
        into: found]].
  ^ found asArray.

"_Judge.subject: { owner type. element } of the catalog element the term aTerm reads, by which a refusal is
 reported: an attribute's, an aggregate's term's (or its role's), an arithmetic operand's; nil for a constant."
PBKinds class >> _subject: aTerm schema: aSchema type: aTypeName
  | node op args |
  node := PBSchema _plainNode: aTerm.
  (self _isNode: node) ifFalse: [^ nil].
  op := node first.
  args := node allButFirst.
  (op = 'attr' and: [args notEmpty]) ifTrue: [^ self _path: args schema: aSchema type: aTypeName].
  ((PBExpressionText aggregateOperators includes: op) and: [args notEmpty]) ifTrue: [
    | element |
    args size > 1 ifTrue: [
      | found |
      found := self _subject: (args at: 2) schema: aSchema
        type: (aSchema _membersType: args first type: aTypeName).
      found isNil ifFalse: [^ found]].
    element := (PBCatalogModel _isText: (PBSchema _plainNode: args first))
      ifTrue: [aSchema _stepElement: aTypeName step: (PBSchema _plainNode: args first)]
      ifFalse: [nil].
    ^ element isNil ifTrue: [nil] ifFalse: [{ aTypeName. element }]].
  (PBExpressionText arithmeticOperators includes: op) ifTrue: [
    args do: [:arg |
      | found |
      found := self _subject: arg schema: aSchema type: aTypeName.
      found isNil ifFalse: [^ found]]].
  ^ nil.

"_Kinds._path: { owner type. element } the attr path aSteps reads on aTypeName, or nil."
PBKinds class >> _path: aSteps schema: aSchema type: aTypeName
  | typeName element |
  typeName := aTypeName.
  1 to: aSteps size - 1 do: [:i |
    element := aSchema _stepElement: typeName step: (aSteps at: i).
    (element isNil or: [(aSchema _entity: (element at: 'target' ifAbsent: [nil])) isNil]) ifTrue: [^ nil].
    typeName := element at: 'target'].
  element := aSchema _stepElement: typeName step: aSteps last.
  ^ element isNil ifTrue: [nil] ifFalse: [{ typeName. element }].

PBKinds class >> _refuse: aPath term: aTerm schema: aSchema type: aTypeName why: aWhy repair: aRepair into: aFound
  | subject |
  subject := self _subject: aTerm schema: aSchema type: aTypeName.
  subject isNil ifFalse: [aFound add: { aPath. aWhy. aRepair. subject }].

PBKinds class >> _number: aPath op: anOperator term: aTerm schema: aSchema type: aTypeName into: aFound
  | kind |
  kind := aSchema termKind: aTerm type: aTypeName.
  (kind notNil and: [(#('int' 'decimal') includes: kind) not]) ifTrue: [
    self _refuse: aPath term: aTerm schema: aSchema type: aTypeName
      why: 'operator ' , (PBStatements repr: anOperator) , ' takes int and decimal operands only, and '
        , (self whatOf: aTerm) , ' is a ' , (PBSchema shownKind: kind)
      repair: 'compute over int and decimal terms only' into: aFound].

PBKinds class >> _isConst: aTerm
  | node |
  node := PBSchema _plainNode: aTerm.
  ^ (node isClassObject not and: [node isKindOf: Array]) and: [node notEmpty and: [node first = 'const']].

PBKinds class >> _compare: aPath op: anOperator left: aLeft right: aRight schema: aSchema type: aTypeName into: aFound
  | kinds ranks why repair |
  kinds := { aSchema termKind: aLeft type: aTypeName. aSchema termKind: aRight type: aTypeName }.
  ranks := kinds collect: [:kind | self rankOf: kind].
  ((ranks includes: nil) or: [ranks first = ranks last]) ifTrue: [^ self].
  why := 'operator ' , (PBStatements repr: anOperator) , ' compares ' , (self whatOf: aLeft) , ', a ' , ranks first
    , ', with ' , (self whatOf: aRight) , ', a ' , ranks last
    , ': values of different kinds are never equal or ordered, so the comparison is false for every value'.
  (self _isConst: aLeft) ~= (self _isConst: aRight)
    ifTrue: [
      | kind spelled |
      kind := (self _isConst: aLeft) ifTrue: [kinds last] ifFalse: [kinds first].
      spelled := (self spelledOf: kind) isNil ifTrue: [''] ifFalse: [' (in JSON, ' , (self spelledOf: kind) , ')'].
      repair := 'write the constant as a ' , (PBSchema shownKind: kind) , spelled]
    ifFalse: [repair := 'compare terms of one kind'].
  self _refuse: aPath
    term: ((self _subject: aLeft schema: aSchema type: aTypeName) notNil ifTrue: [aLeft] ifFalse: [aRight])
    schema: aSchema type: aTypeName why: why repair: repair into: aFound.

PBKinds class >> _among: aPath term: aTerm constants: aConstants schema: aSchema type: aTypeName into: aFound
  | kind rank others spelled |
  kind := aSchema termKind: aTerm type: aTypeName.
  rank := self rankOf: kind.
  rank isNil ifTrue: [^ self].
  others := Set new.
  aConstants asArray do: [:value |
    | other |
    other := self rankOf: (self kindOf: value).
    (other notNil and: [other ~= rank]) ifTrue: [others add: other]].
  others isEmpty ifTrue: [^ self].
  spelled := (self spelledOf: kind) isNil ifTrue: [''] ifFalse: [' (in JSON, ' , (self spelledOf: kind) , ')'].
  self _refuse: aPath term: aTerm schema: aSchema type: aTypeName
    why: 'operator ''in'' looks for ' , (self whatOf: aTerm) , ', a ' , rank
      , ', in a list of constants that holds a ' , (' and a ' join: (_PBNames sorted: others asArray))
      , ': values of different kinds are never equal, so those constants never match'
    repair: 'write the list''s constants as a ' , (PBSchema shownKind: kind) , spelled into: aFound.

"_Judge.visit: the operators of aTerm, at aPath, over members of aTypeName."
PBKinds class >> _visit: aTerm schema: aSchema type: aTypeName path: aPath into: aFound
  | node op args |
  node := PBSchema _plainNode: aTerm.
  (self _isNode: node) ifFalse: [^ self].
  op := node first.
  (op = 'const' or: [op = 'attr']) ifTrue: [^ self].
  args := node allButFirst.
  ((PBExpressionText comparisonOperators includes: op) and: [args size = 2])
    ifTrue: [self _compare: aPath op: op left: args first right: args last schema: aSchema type: aTypeName into: aFound]
    ifFalse: [(PBExpressionText arithmeticOperators includes: op)
      ifTrue: [args do: [:arg | self _number: aPath op: op term: arg schema: aSchema type: aTypeName into: aFound]]
      ifFalse: [
        | list |
        list := args size = 2 ifTrue: [PBSchema _plainNode: args last] ifFalse: [nil].
        ((op = 'in' and: [self _isConst: list]) and: [list size > 1 and: [PBStatements _isSequence: (list at: 2)]])
          ifTrue: [self _among: aPath term: args first constants: (list at: 2) schema: aSchema type: aTypeName
            into: aFound]
          ifFalse: [(#('and' 'or' 'not') includes: op) ifTrue: [
            args do: [:arg |
              | kind |
              kind := aSchema termKind: arg type: aTypeName.
              (kind notNil and: [kind ~= 'bool']) ifTrue: [
                self _refuse: aPath term: arg schema: aSchema type: aTypeName
                  why: 'operator ' , (PBStatements repr: op) , ' takes booleans, and ' , (self whatOf: arg) , ' is a '
                    , (PBSchema shownKind: kind)
                  repair: self booleanRepair into: aFound]]]]]].
  ((PBExpressionText aggregateOperators includes: op) and: [args notEmpty])
    ifTrue: [
      | members |
      members := aSchema _membersType: args first type: aTypeName.
      ((#('sum' 'avg') includes: op) and: [args size > 1]) ifTrue: [
        self _number: aPath op: op term: (args at: 2) schema: aSchema type: members into: aFound].
      2 to: args size do: [:i |
        self _visit: (args at: i) schema: aSchema type: members path: aPath , '/' , i printString into: aFound]]
    ifFalse: [(#('via' 'root' 'cell' 'extent') includes: op) ifFalse: [
      args doWithIndex: [:arg :i |
        self _visit: arg schema: aSchema type: aTypeName path: aPath , '/' , i printString into: aFound]]].
