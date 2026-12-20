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

One rounding exists: _fix:coefficient:digits:exponent:context:conditions: (the specification's
finalisation), which fixed: (and so negated: and PBExpressionText _negated:), divide:by: and the exact
operations call with their context. tests/unit/decimal_math.st checks every operation against Python's
answers (tests/conformance/vectors-decimal/cases.json).

Large coefficients. protoST prints an Integer, and divides two large ones, slowly (the division runs out of
memory near 10^5 digits), so a digit count never prints a large one (_digits: estimates from the bit length
and settles with comparisons against powers of ten), a quotient is taken by long division in 1024-bit chunks
(_quotientOf:by:), and where Rounded is trapped only whether a dropped digit is not zero is read
(_hasNonZero:digitsBelow:). Every cost still scales with the input's size as one schoolbook multiplication
does, because protoCore multiplies large Integers schoolbook-style: _digits: and the rounding build a power of
ten the size of the coefficient (fixed: takes about 20 ms at 100000 digits, 3 s at 1000000). Only the
exponent gap is bounded, as it alone grows the work without growing the input: an exact sum of operands
whose exponents are far apart aligns one coefficient to the other's exponent, as Python does, and building
that power of ten grows with the square of the gap (measured on protoST 0.17.6:
1E+1000001 + 1 in 1.0 s, 1E+1500000 + 1 in 2.5 s, 1E+2000000 + 1 in 5.0 s, 1E+3000000 + 1 in 9.8 s;
rc6 answers each in under 5 ms). An aligned coefficient of more than exactDigitsBound (2000000) digits is
PBNotSupportedError, never attempted (decision P3-10): without a bound, 1E+999999999999999999 + 1 would
run until memory runs out, where Python fails with MemoryError."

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

"A context is an Array: precision, Emax, Emin, the trapped signals (read with _precisionOf:, _emaxOf:,
 _eminOf: and _trapsOf:). MAX_PREC, MAX_EMAX and MIN_EMIN are those of CPython's 64-bit decimal module."
PBDecimalMath class >> _exactContext
  ^ { 999999999999999999. 999999999999999999. -999999999999999999. #(#invalidOperation #overflow #inexact #rounded) }.

PBDecimalMath class >> _divisionContext
  ^ { 28. 999999999999999999. -999999999999999999. #(#invalidOperation #overflow #underflow) }.

PBDecimalMath class >> _defaultContext
  ^ { 28. 999999. -999999. #(#invalidOperation #divisionByZero #overflow) }.

"CPython's decimal.MAX_EMAX and decimal.MIN_ETINY on 64 bits (checked in the rc6 venv): the range of
 the decimals Python constructs."
PBDecimalMath class >> maxEmax
  ^ 999999999999999999.

PBDecimalMath class >> minEtiny
  ^ -1999999999999999997.

PBDecimalMath class >> _precisionOf: aContext
  ^ aContext at: 1.

PBDecimalMath class >> _emaxOf: aContext
  ^ aContext at: 2.

PBDecimalMath class >> _eminOf: aContext
  ^ aContext at: 3.

PBDecimalMath class >> _trapsOf: aContext
  ^ aContext at: 4.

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
      | product |
      product := x coefficient * y coefficient.
      self _fix: (x sign bitXor: y sign) coefficient: product digits: (self _digits: product)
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
  precision := self _precisionOf: context.
  sign := x sign bitXor: y sign.
  ^ self _finish: [:conditions |
      y coefficient = 0
        ifTrue: [
          x coefficient = 0
            ifTrue: [conditions add: #divisionUndefined. Decimal nan: 0 signaling: false sign: 0]
            ifFalse: [conditions add: #divisionByZero. Decimal infinity: sign]]
        ifFalse: [
          x coefficient = 0
            ifTrue: [self _fix: sign coefficient: 0 digits: 1 exponent: x exponent - y exponent context: context conditions: conditions]
            ifFalse: [
              | shift exponent dividend divisor quotient remainder ideal |
              shift := (self _digits: y coefficient) - (self _digits: x coefficient) + precision + 1.
              exponent := x exponent - y exponent - shift.
              dividend := x coefficient.
              divisor := y coefficient.
              shift >= 0
                ifTrue: [dividend := dividend * (self _pow10: shift)]
                ifFalse: [divisor := divisor * (self _pow10: shift negated)].
              quotient := self _quotientOf: dividend by: divisor.
              remainder := dividend - (quotient * divisor).
              remainder = 0
                ifTrue: [
                  ideal := x exponent - y exponent.
                  [exponent < ideal and: [quotient \\ 10 = 0]] whileTrue: [
                    quotient := quotient // 10.
                    exponent := exponent + 1]]
                ifFalse: [quotient \\ 5 = 0 ifTrue: [quotient := quotient + 1]].
              self _fix: sign coefficient: quotient digits: (self _digits: quotient) exponent: exponent
                context: context conditions: conditions]]]
    context: context.

"aDecimal (or an Integer) rounded into Python's default context, its sign kept (F10)."
PBDecimalMath class >> fixed: aDecimal
  | x |
  x := self _operand: aDecimal.
  ^ self _finish: [:conditions |
      self _fix: x sign coefficient: x coefficient digits: (self _digits: x coefficient) exponent: x exponent
        context: self _defaultContext conditions: conditions]
    context: self _defaultContext.

"The most digits an exact sum or difference builds when it aligns a coefficient (decision P3-10)."
PBDecimalMath class >> exactDigitsBound
  ^ 2000000.

"Python's -aDecimal in the default context (Decimal.__neg__): a zero is made positive (the rounding is
 not ROUND_FLOOR), any other value changes sign, then the value is fixed:."
PBDecimalMath class >> negated: aDecimal
  | x |
  x := self _operand: aDecimal.
  ^ self fixed: (Decimal
      sign: (x coefficient = 0 ifTrue: [0] ifFalse: [1 - x sign])
      coefficient: x coefficient exponent: x exponent).

"=== private ==================================================================================="

"anObject as a finite Decimal: an Integer is Decimal(int), exponent 0. A Decimal Python's decimal module
 cannot construct (libmpdec, 64 bits: an exponent below MIN_ETINY, or an adjusted exponent above MAX_EMAX;
 Decimal(text) signals InvalidOperation for it) is refused like a non-finite one: rc6 can never hold it
 (decision P3-10)."
PBDecimalMath class >> _operand: anObject
  anObject isInteger ifTrue: [
    ^ Decimal sign: (anObject < 0 ifTrue: [1] ifFalse: [0]) coefficient: anObject abs exponent: 0].
  (anObject isKindOf: Decimal) ifTrue: [
    anObject isFinite ifTrue: [
      "A coefficient has no more digits than bits, so the digits are counted only near MAX_EMAX."
      (anObject exponent < self minEtiny
          or: [anObject coefficient = 0
            ifTrue: [anObject exponent > self maxEmax]
            ifFalse: [anObject exponent + (self _bitLength: anObject coefficient) - 1 > self maxEmax
              and: [anObject exponent + (self _digits: anObject coefficient) - 1 > self maxEmax]]])
        ifTrue: [^ PBValidationError signal: 'PBDecimalMath computes with decimals Python can hold (an exponent of at least '
          , self minEtiny printString , ' and an adjusted exponent of at most ' , self maxEmax printString , '), not '
          , anObject printString].
      ^ anObject].
    ^ PBValidationError signal: 'PBDecimalMath computes with finite decimals, not ' , anObject printString].
  ^ PBValidationError signal: 'PBDecimalMath computes with finite Decimals and Integers, not '
    , (anObject isNil ifTrue: ['nil'] ifFalse: [anObject class name , ' ' , anObject printString]).

"x + y, or x - y when aBoolean (Decimal.__add__ in the exact context): the coefficient of the operand with
 the larger exponent is aligned on the smaller one (multiplied by 10^gap, the power kept to count the sum's
 digits cheaply); a zero sum is positive unless both operands are negative zeros. An aligned coefficient
 of more than exactDigitsBound digits is PBNotSupportedError (decision P3-10)."
PBDecimalMath class >> _add: x to: y negating: aBoolean
  | ySign high low highSign lowSign gap power exponent sum sign |
  ySign := aBoolean ifTrue: [1 - y sign] ifFalse: [y sign].
  x exponent >= y exponent
    ifTrue: [high := x. highSign := x sign. low := y. lowSign := ySign]
    ifFalse: [high := y. highSign := ySign. low := x. lowSign := x sign].
  exponent := low exponent.
  gap := high exponent - exponent.
  (gap > 0 and: [high coefficient ~= 0 and: [gap + (self _digits: high coefficient) > self exactDigitsBound]]) ifTrue: [
    ^ PBNotSupportedError signal: 'PBDecimalMath: this exact sum would build a coefficient of more than '
      , self exactDigitsBound printString , ' digits (its operands'' exponents are ' , gap printString , ' apart)'].
  power := high coefficient = 0 ifTrue: [1] ifFalse: [self _pow10: gap].
  sum := (self _signed: high coefficient * power sign: highSign) + (self _signed: low coefficient sign: lowSign).
  sign := sum < 0
    ifTrue: [1]
    ifFalse: [(sum = 0 and: [x coefficient = 0 and: [y coefficient = 0]]) ifTrue: [x sign min: ySign] ifFalse: [0]].
  ^ self _finish: [:conditions |
      self _fix: sign coefficient: sum abs
        digits: (sum = 0 ifTrue: [1] ifFalse: [self _digits: sum abs power: power exponent: (high coefficient = 0 ifTrue: [0] ifFalse: [gap])])
        exponent: exponent context: self _exactContext conditions: conditions]
    context: self _exactContext.

"anInteger, negated for aSign 1."
PBDecimalMath class >> _signed: anInteger sign: aSign
  ^ aSign = 1 ifTrue: [anInteger negated] ifFalse: [anInteger].

"The number of decimal digits of the positive Integer anInteger."
PBDecimalMath class >> _digits: anInteger
  ^ self _digits: anInteger power: 1 exponent: 0.

"The number of decimal digits of the positive Integer anInteger, given aPower = 10^anExponent to build
 powers of ten from. Below 10^38 its printString is cheap. Above, protoST prints in quadratic time, so the
 count starts from a lower bound taken from the bit length (log10 2 truncated to 19 digits) and is settled
 by comparing anInteger with 10^d, d counting up; 10^d is aPower times a small power when d is at least
 anExponent (an exact sum passes the power it aligned with), else _pow10: d."
PBDecimalMath class >> _digits: anInteger power: aPower exponent: anExponent
  | digits threshold |
  anInteger < 100000000000000000000000000000000000000 ifTrue: [^ anInteger printString size].
  digits := (self _bitLength: anInteger) - 1 * 3010299956639811952 // 10000000000000000000 + 1.
  threshold := digits >= anExponent
    ifTrue: [aPower * (self _pow10: digits - anExponent)]
    ifFalse: [self _pow10: digits].
  [anInteger >= threshold] whileTrue: [
    digits := digits + 1.
    threshold := threshold * 10].
  ^ digits.

"anInteger // aDivisor for positive Integers, never through protoST's // on two large Integers (protoST
 divides them in time quadratic in the bits and runs out of memory near 10^5 digits). A divisor of at most
 64 bits is protoST's (fast). Otherwise the division is long division by chunks of 1024 quotient bits, from
 the top: each chunk is _chunkOf:by:bits:, and the dividend's remainder shrinks by the chunk times the
 divisor shifted into place. The invariant is rest < aDivisor * 2^(shift + 1025)."
PBDecimalMath class >> _quotientOf: anInteger by: aDivisor
  | divisorBits shift quotient rest |
  anInteger < aDivisor ifTrue: [^ 0].
  divisorBits := self _bitLength: aDivisor.
  divisorBits <= 64 ifTrue: [^ anInteger // aDivisor].
  shift := (self _bitLength: anInteger) - divisorBits - 1024.
  quotient := 0.
  rest := anInteger.
  [shift > 0] whileTrue: [
    | chunk |
    chunk := self _chunkOf: (self _shift: rest right: shift) by: aDivisor bits: divisorBits.
    rest := rest - (self _shift: chunk * aDivisor left: shift).
    quotient := quotient + (self _shift: chunk left: shift).
    shift := shift - 1024].
  ^ quotient + (self _chunkOf: rest by: aDivisor bits: divisorBits).

"anInteger // aDivisor when the quotient is below 2^1026: estimated from the leading 1100 bits of the
 divisor (and the matching bits of anInteger) with protoST's // on numbers of about 2200 bits, which is off
 by a few units at most, then corrected with products and comparisons, so the answer is exact whatever the
 estimate. divisorBits is aDivisor's bit length."
PBDecimalMath class >> _chunkOf: anInteger by: aDivisor bits: divisorBits
  | drop estimate rest |
  anInteger < aDivisor ifTrue: [^ 0].
  drop := divisorBits - 1100 max: 0.
  estimate := (self _shift: anInteger right: drop) // (self _shift: aDivisor right: drop).
  rest := anInteger - (estimate * aDivisor).
  [rest < 0] whileTrue: [estimate := estimate - 1. rest := rest + aDivisor].
  [rest >= aDivisor] whileTrue: [estimate := estimate + 1. rest := rest - aDivisor].
  ^ estimate.

"Whether one of the aCount lowest decimal digits of the positive Integer anInteger is not zero, that is,
 whether 10^aCount does not divide it. A non-zero last digit, or fewer than aCount trailing zero bits,
 answers at once (a shift and a comparison); otherwise anInteger / 2^aCount is divided by 5^aCount with
 _quotientOf:by:, never with protoST's // on two large Integers."
PBDecimalMath class >> _hasNonZero: anInteger digitsBelow: aCount
  | odd power |
  anInteger \\ 10 = 0 ifFalse: [^ true].
  odd := self _shift: anInteger right: aCount.
  (self _shift: odd left: aCount) = anInteger ifFalse: [^ true].
  power := 5 raisedTo: aCount.
  ^ odd - ((self _quotientOf: odd by: power) * power) ~= 0.

"anInteger shifted left by aCount places, at most 2^19 at a time (protoST's bitShift: limit)."
PBDecimalMath class >> _shift: anInteger left: aCount
  | value rest |
  value := anInteger.
  rest := aCount.
  [rest > 524288] whileTrue: [
    value := value bitShift: 524288.
    rest := rest - 524288].
  ^ value bitShift: rest.

"anInteger shifted right by aCount places, at most 2^19 at a time (protoST's bitShift: limit)."
PBDecimalMath class >> _shift: anInteger right: aCount
  | value rest |
  value := anInteger.
  rest := aCount.
  [rest > 524288] whileTrue: [
    value := value bitShift: -524288.
    rest := rest - 524288].
  ^ value bitShift: rest negated.

"10^anInteger for anInteger >= 0, built as 5^anInteger shifted left by anInteger places: the power of five
 has under three quarters of the digits, which halves protoST's cost (multiplication is quadratic there).
 The shift goes by at most 2^19 places at a time (protoST's bitShift: limit)."
PBDecimalMath class >> _pow10: anInteger
  | power |
  anInteger < 64 ifTrue: [^ 10 raisedTo: anInteger].
  power := 5 raisedTo: anInteger.
  ^ self _shift: power left: anInteger.

"The number of bits of the positive Integer anInteger, by right shifts (protoST's highBit is slow on
 large Integers, and bitShift: takes at most about a million places at once, so the shifts go by 2^19)."
PBDecimalMath class >> _bitLength: anInteger
  | rest bits low high |
  rest := anInteger.
  bits := 0.
  [(rest bitShift: -524288) > 0] whileTrue: [
    rest := rest bitShift: -524288.
    bits := bits + 524288].
  low := 0.
  high := 524288.
  [high - low > 1] whileTrue: [
    | middle |
    middle := low + high // 2.
    (rest bitShift: middle negated) > 0 ifTrue: [low := middle] ifFalse: [high := middle]].
  ^ bits + high.

"The value aBlock answers (it is given the collection to add the raised conditions to); signals the
 PBDecimalTrap of the conditions aContext traps, if any."
PBDecimalMath class >> _finish: aBlock context: aContext
  | conditions result trapped |
  conditions := Set new.
  result := aBlock value: conditions.
  trapped := self _conditionOrder select: [:each |
    (conditions includes: each) and: [(self _trapsOf: aContext) includes: (self _signalOf: each)]].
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
 aCollection; the answer is a Decimal (an infinity on overflow, which every context here traps), or nil
 when the context traps Rounded and the value is rounded (the trap is signalled, so nothing is answered). aCount
 is the number of digits of aCoefficient (any value when it is zero)."
PBDecimalMath class >> _fix: aSign coefficient: aCoefficient digits: aCount exponent: anExponent context: aContext conditions: aCollection
  | precision emax etiny etop digits expMin subnormal |
  precision := self _precisionOf: aContext.
  emax := self _emaxOf: aContext.
  etiny := (self _eminOf: aContext) - precision + 1.
  etop := emax - precision + 1.
  aCoefficient = 0 ifTrue: [
    | clamped |
    clamped := (anExponent max: etiny) min: emax.
    clamped = anExponent ifFalse: [aCollection add: #clamped].
    ^ Decimal sign: aSign coefficient: 0 exponent: clamped].
  digits := aCount.
  expMin := digits + anExponent - precision.
  expMin > etop ifTrue: [
    aCollection add: #overflow; add: #inexact; add: #rounded.
    ^ Decimal infinity: aSign].
  subnormal := expMin < etiny.
  subnormal ifTrue: [expMin := etiny].
  anExponent < expMin ifTrue: [
    | kept quotient changed |
    kept := digits + anExponent - expMin.
    "A context that traps Rounded (the exact one) never answers a rounded value: only whether a dropped
     digit is not zero matters (Inexact). When every digit is dropped (kept <= 0) the coefficient, not zero
     here, is such a digit; otherwise _hasNonZero:digitsBelow: decides, with a 2-adic test and at most one
     long division by 5^k, whose size is bounded by the coefficient's. Rounding there happens only below
     Etiny (its precision is MAX_PREC), so the conditions are those of a subnormal value."
    ((self _trapsOf: aContext) includes: #rounded) ifTrue: [
      changed := kept <= 0 or: [self _hasNonZero: aCoefficient digitsBelow: expMin - anExponent].
      changed ifTrue: [aCollection add: #underflow; add: #inexact].
      aCollection add: #subnormal; add: #rounded.
      ^ nil].
    kept < 0
      ifTrue: [
        "Every digit lies below the rounding position and more than one place below: less than half."
        quotient := 0.
        changed := true]
      ifFalse: [
        | power remainder |
        power := self _pow10: expMin - anExponent.
        quotient := self _quotientOf: aCoefficient by: power.
        remainder := aCoefficient - (quotient * power).
        changed := remainder ~= 0.
        (remainder * 2 > power or: [remainder * 2 = power and: [quotient \\ 2 = 1]]) ifTrue: [
          quotient := quotient + 1.
          "A carry makes one digit more only when every kept digit was a 9: the quotient is then 10^kept."
          (kept = precision and: [quotient = (self _pow10: kept)]) ifTrue: [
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
