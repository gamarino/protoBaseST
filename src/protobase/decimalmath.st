"-- decimalmath.st: PBDecimalMath, Decimal arithmetic in Python's contexts --

protoST's Decimal parses, compares and prints, but has no arithmetic (protoST STATUS D49). The semantic
layer of proto_db v2.0.0rc6 computes with Python's decimal module in two contexts
(proto_db/semantic/expressions.py :90-95 at the tag), and a unary minus in an expression text rounds in
Python's default context. PBDecimalMath is that arithmetic (plan phase 3, Task 6; decision P3-1), over
the coefficient and the exponent with Integer arithmetic only, as the General Decimal Arithmetic
specification that Python's decimal follows defines it:

  PBDecimalMath exactAdd: a to: b          a + b    in the exact context (_EXACT: precision MAX_PREC,
  PBDecimalMath exactSubtract: b from: a   a - b    Emax MAX_EMAX, Emin MIN_EMIN; traps InvalidOperation,
  PBDecimalMath exactMultiply: a by: b     a * b    Overflow, Inexact and Rounded)
  PBDecimalMath divide: a by: b            a / b    at 28 digits, half even (_DIVIDE: Emax MAX_EMAX, Emin
                                                    MIN_EMIN; traps InvalidOperation, Overflow, Underflow)
  PBDecimalMath fixed: aDecimal            aDecimal rounded into Python's default context (28 digits,
                                                    half even, Emax 999999, Emin -999999, so Etiny
                                                    -1000026; traps InvalidOperation, DivisionByZero,
                                                    Overflow), its sign kept (CPython's _fix)
  PBDecimalMath negated: aDecimal          Python's -aDecimal: a zero made positive, then fixed:

Every answer is a Decimal. An operand is a finite Decimal or an Integer (Python's Decimal(int)); a
non-finite Decimal, a Float or anything else is PBValidationError (the semantic layer refuses them before
it computes, so no context sees them). A condition the context traps signals PBDecimalTrap: its kind is
the class Python raises (#invalidOperation, #divisionByZero, #overflow, #underflow, #inexact, #rounded)
and its messageText is str() of that exception, the trapped conditions listed in CPython's order, as in
'[<class ''decimal.Overflow''>, <class ''decimal.Inexact''>, <class ''decimal.Rounded''>]'. A condition
the context does not trap is not reported, as in Python: _DIVIDE does not trap DivisionByZero, so a
non-zero dividend over a zero divisor answers an infinity, and 0/0 traps (DivisionUndefined).

One rounding exists: _fix:coefficient:exponent:context: (the specification's finalisation), which
fixed: (and so negated: and PBExpressionText _negated:), divide:by: and the exact operations call with
their context. tests/unit/decimal_math.st checks every operation against Python's answers
(tests/conformance/vectors-decimal/cases.json).

Bound: an exact sum or difference whose operands' exponents are more than 1000000 apart is
PBNotSupportedError, never attempted: aligning them would build a coefficient of over a million digits
(Python's decimal tries, and fails with MemoryError for exponents far apart; docs/deviations.md)."

Object subclass: #PBDecimalMath.
PBDecimalMath comment: 'Decimal arithmetic in the decimal contexts of proto_db''s semantic layer (decision P3-1). Class side only.'.

Error subclass: #PBDecimalTrap instanceVariableNames: 'kind'.
PBDecimalTrap comment: 'A condition a decimal context traps. kind names the exception class Python raises; messageText is its str().'.

"=== the trap =================================================================================="

"A trap of kind aSymbol with Python's text aString, not yet signalled."
PBDecimalTrap class >> kind: aSymbol text: aString
  ^ self new _setKind: aSymbol text: aString.

PBDecimalTrap >> _setKind: aSymbol text: aString
  "Runs once, on a fresh instance."
  kind isNil ifFalse: [^ PBUserError signal: 'PBDecimalTrap: kind is set once'].
  kind := aSymbol.
  self messageText: aString.
  ^ self.

"The exception class Python raises, first letter in lower case: #invalidOperation, #divisionByZero,
 #overflow, #underflow, #inexact or #rounded."
PBDecimalTrap >> kind
  ^ kind.

"=== the contexts ==============================================================================="

"A context is an Array: precision, Emax, Emin, the trapped signals. MAX_PREC, MAX_EMAX and MIN_EMIN are
 those of CPython's 64-bit decimal module."
PBDecimalMath class >> _exactContext
  ^ { 999999999999999999. 999999999999999999. -999999999999999999. #(#invalidOperation #overflow #inexact #rounded) }.

PBDecimalMath class >> _divisionContext
  ^ { 28. 999999999999999999. -999999999999999999. #(#invalidOperation #overflow #underflow) }.

PBDecimalMath class >> _defaultContext
  ^ { 28. 999999. -999999. #(#invalidOperation #divisionByZero #overflow) }.

"The largest gap between the exponents of an exact sum's operands (see the module comment)."
PBDecimalMath class >> alignmentBound
  ^ 1000000.

"=== operations ================================================================================"

PBDecimalMath class >> exactAdd: a to: b
  ^ self _add: (self _operand: a) to: (self _operand: b) negating: false.

PBDecimalMath class >> exactSubtract: b from: a
  ^ self _add: (self _operand: a) to: (self _operand: b) negating: true.

PBDecimalMath class >> exactMultiply: a by: b
  | x y |
  x := self _operand: a.
  y := self _operand: b.
  ^ self _finish: [:conditions |
      self _fix: (x sign bitXor: y sign) coefficient: x coefficient * y coefficient
        exponent: x exponent + y exponent context: self _exactContext conditions: conditions]
    context: self _exactContext.

"The quotient a / b (the specification's divide, as CPython's _pydecimal writes it): the coefficient
 computed to precision + 1 digits, a non-zero remainder recorded by making a last digit 0 or 5 odd (so
 the rounding sees it), an exact quotient brought as near the ideal exponent as its trailing zeros allow."
PBDecimalMath class >> divide: a by: b
  | x y context precision sign |
  x := self _operand: a.
  y := self _operand: b.
  context := self _divisionContext.
  precision := context at: 1.
  sign := x sign bitXor: y sign.
  ^ self _finish: [:conditions |
      y coefficient = 0
        ifTrue: [
          x coefficient = 0
            ifTrue: [conditions add: #divisionUndefined. Decimal nan: 0 signaling: false sign: 0]
            ifFalse: [conditions add: #divisionByZero. Decimal infinity: sign]]
        ifFalse: [
          x coefficient = 0
            ifTrue: [self _fix: sign coefficient: 0 exponent: x exponent - y exponent context: context conditions: conditions]
            ifFalse: [
              | shift exponent quotient remainder ideal |
              shift := (self _digits: y coefficient) - (self _digits: x coefficient) + precision + 1.
              exponent := x exponent - y exponent - shift.
              shift >= 0
                ifTrue: [
                  quotient := x coefficient * (10 raisedTo: shift) // y coefficient.
                  remainder := x coefficient * (10 raisedTo: shift) \\ y coefficient]
                ifFalse: [
                  quotient := x coefficient // (y coefficient * (10 raisedTo: shift negated)).
                  remainder := x coefficient \\ (y coefficient * (10 raisedTo: shift negated))].
              remainder = 0
                ifTrue: [
                  ideal := x exponent - y exponent.
                  [exponent < ideal and: [quotient \\ 10 = 0]] whileTrue: [
                    quotient := quotient // 10.
                    exponent := exponent + 1]]
                ifFalse: [quotient \\ 5 = 0 ifTrue: [quotient := quotient + 1]].
              self _fix: sign coefficient: quotient exponent: exponent context: context conditions: conditions]]]
    context: context.

"aDecimal (or an Integer) rounded into Python's default context, its sign kept (F10)."
PBDecimalMath class >> fixed: aDecimal
  | x |
  x := self _operand: aDecimal.
  ^ self _finish: [:conditions |
      self _fix: x sign coefficient: x coefficient exponent: x exponent context: self _defaultContext conditions: conditions]
    context: self _defaultContext.

"Python's -aDecimal in the default context (Decimal.__neg__): a zero is made positive (the rounding is
 not ROUND_FLOOR), any other value changes sign, then the value is fixed:."
PBDecimalMath class >> negated: aDecimal
  | x |
  x := self _operand: aDecimal.
  ^ self fixed: (Decimal
      sign: (x coefficient = 0 ifTrue: [0] ifFalse: [1 - x sign])
      coefficient: x coefficient exponent: x exponent).

"=== private ==================================================================================="

"anObject as a finite Decimal: an Integer is Decimal(int), exponent 0."
PBDecimalMath class >> _operand: anObject
  anObject isInteger ifTrue: [
    ^ Decimal sign: (anObject < 0 ifTrue: [1] ifFalse: [0]) coefficient: anObject abs exponent: 0].
  (anObject isKindOf: Decimal) ifTrue: [
    anObject isFinite ifTrue: [^ anObject].
    ^ PBValidationError signal: 'PBDecimalMath computes with finite decimals, not ' , anObject printString].
  ^ PBValidationError signal: 'PBDecimalMath computes with finite Decimals and Integers, not '
    , (anObject isNil ifTrue: ['nil'] ifFalse: [anObject class name , ' ' , anObject printString]).

"x + y, or x - y when aBoolean (Decimal.__add__ in the exact context): both coefficients aligned on the
 smaller exponent; a zero sum is positive unless both operands are negative zeros."
PBDecimalMath class >> _add: x to: y negating: aBoolean
  | ySign exponent sum sign |
  ySign := aBoolean ifTrue: [1 - y sign] ifFalse: [y sign].
  ((x exponent - y exponent) abs > self alignmentBound
      and: [x coefficient ~= 0 and: [y coefficient ~= 0]]) ifTrue: [
    ^ PBNotSupportedError signal: 'PBDecimalMath: an exact sum of decimals whose exponents are more than '
      , self alignmentBound printString , ' apart would need more digits than it computes'].
  exponent := x exponent min: y exponent.
  sum := (self _signed: x coefficient sign: x sign shift: x exponent - exponent)
    + (self _signed: y coefficient sign: ySign shift: y exponent - exponent).
  sign := sum < 0
    ifTrue: [1]
    ifFalse: [(sum = 0 and: [x coefficient = 0 and: [y coefficient = 0]]) ifTrue: [x sign min: ySign] ifFalse: [0]].
  ^ self _finish: [:conditions |
      self _fix: sign coefficient: sum abs exponent: exponent context: self _exactContext conditions: conditions]
    context: self _exactContext.

"The signed Integer aCoefficient * 10^aShift, negative for aSign 1 (a zero needs no power)."
PBDecimalMath class >> _signed: aCoefficient sign: aSign shift: aShift
  | magnitude |
  magnitude := aCoefficient = 0 ifTrue: [0] ifFalse: [aCoefficient * (10 raisedTo: aShift)].
  ^ aSign = 1 ifTrue: [magnitude negated] ifFalse: [magnitude].

"The number of decimal digits of the positive Integer anInteger."
PBDecimalMath class >> _digits: anInteger
  ^ anInteger printString size.

"The value aBlock answers (it is given the collection to add the raised conditions to); signals the
 PBDecimalTrap of the conditions aContext traps, if any."
PBDecimalMath class >> _finish: aBlock context: aContext
  | conditions result trapped |
  conditions := Set new.
  result := aBlock value: conditions.
  trapped := self _conditionOrder select: [:each |
    (conditions includes: each) and: [(aContext at: 4) includes: (self _signalOf: each)]].
  trapped isEmpty ifTrue: [^ result].
  ^ (PBDecimalTrap
      kind: (self _signalOf: trapped first)
      text: '[' , ((trapped collect: [:each | '<class ''decimal.' , (self _classNameOf: each) , '''>'])
        inject: '' into: [:all :each | all isEmpty ifTrue: [each] ifFalse: [all , ', ' , each]]) , ']')
    signal.

"The conditions in the order CPython lists them in a trap's text: the InvalidOperation conditions
 first, then the signals."
PBDecimalMath class >> _conditionOrder
  ^ #(#divisionUndefined #divisionByZero #overflow #underflow #subnormal #inexact #rounded #clamped).

"The signal a condition raises (DivisionUndefined is an InvalidOperation)."
PBDecimalMath class >> _signalOf: aCondition
  ^ aCondition == #divisionUndefined ifTrue: [#invalidOperation] ifFalse: [aCondition].

PBDecimalMath class >> _classNameOf: aCondition
  ^ (aCondition copyFrom: 1 to: 1) asUppercase , (aCondition copyFrom: 2 to: aCondition size).

"The finite value (-1)^aSign * aCoefficient * 10^anExponent made fit aContext (the specification's
 finalisation; CPython's Decimal._fix with clamp 0, rounding half even): a zero has its exponent clamped
 into [Etiny, Emax]; an adjusted exponent above Emax overflows; a value with more digits than the
 precision, or below Etiny, is rounded half even to the precision or to Etiny, and a carry that makes
 one digit too many drops a zero and raises the exponent. The conditions raised are added to
 aCollection; the answer is a Decimal (an infinity on overflow, which every context here traps)."
PBDecimalMath class >> _fix: aSign coefficient: aCoefficient exponent: anExponent context: aContext conditions: aCollection
  | precision emax etiny etop digits expMin subnormal |
  precision := aContext at: 1.
  emax := aContext at: 2.
  etiny := (aContext at: 3) - precision + 1.
  etop := emax - precision + 1.
  aCoefficient = 0 ifTrue: [
    | clamped |
    clamped := (anExponent max: etiny) min: emax.
    clamped = anExponent ifFalse: [aCollection add: #clamped].
    ^ Decimal sign: aSign coefficient: 0 exponent: clamped].
  digits := self _digits: aCoefficient.
  expMin := digits + anExponent - precision.
  expMin > etop ifTrue: [
    aCollection add: #overflow; add: #inexact; add: #rounded.
    ^ Decimal infinity: aSign].
  subnormal := expMin < etiny.
  subnormal ifTrue: [expMin := etiny].
  anExponent < expMin ifTrue: [
    | kept quotient changed |
    kept := digits + anExponent - expMin.
    kept < 0
      ifTrue: [
        "Every digit lies below the rounding position and more than one place below: less than half."
        quotient := 0.
        changed := true]
      ifFalse: [
        | power remainder |
        power := 10 raisedTo: expMin - anExponent.
        quotient := aCoefficient // power.
        remainder := aCoefficient \\ power.
        changed := remainder ~= 0.
        (remainder * 2 > power or: [remainder * 2 = power and: [quotient \\ 2 = 1]]) ifTrue: [
          quotient := quotient + 1.
          (self _digits: quotient) > precision ifTrue: [
            quotient := quotient // 10.
            expMin := expMin + 1]]].
    (changed and: [subnormal]) ifTrue: [aCollection add: #underflow].
    subnormal ifTrue: [aCollection add: #subnormal].
    changed ifTrue: [aCollection add: #inexact].
    aCollection add: #rounded.
    expMin > etop ifTrue: [
      aCollection add: #overflow.
      ^ Decimal infinity: aSign].
    quotient = 0 ifTrue: [aCollection add: #clamped].
    ^ Decimal sign: aSign coefficient: quotient exponent: expMin].
  subnormal ifTrue: [aCollection add: #subnormal].
  ^ Decimal sign: aSign coefficient: aCoefficient exponent: anExponent.
