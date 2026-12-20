"EXPECT: decimal math ok (2624 cases, 38 checks)"
"PBDecimalMath (plan phase 3, Task 6; decision P3-1): Decimal arithmetic in the two contexts of proto_db
 v2.0.0rc6's semantic layer (proto_db/semantic/expressions.py :90-95 at the tag): +, - and * exact (_EXACT:
 precision MAX_PREC, traps InvalidOperation, Overflow, Inexact and Rounded), / at 28 digits rounded half even
 (_DIVIDE: traps InvalidOperation, Overflow and Underflow), and the rounding into Python's default context
 (fixed:, negated:) that a unary minus in an expression text uses.

 Every case of ../conformance/vectors-decimal/cases.json (recorded from Python's decimal module by
 tests/interop/py_rc6_decimal_vectors.py and vendored by tests/conformance/fetch_decimal_vectors.sh with its
 pinned SHA-256) is run: the hand-picked cases and the batch drawn with the seed 20261220, 500 cases per
 operation. A result's printString equals Python's str(); a trap is a PBDecimalTrap whose kind and
 messageText equal the exception's class and str(), whole. The checks below then state the rules: Integer
 operands, the trap's class, the refusal of a non-finite operand, PBExpressionText _negated: answering what
 negated: answers, and the arithmetic of each rc6 test function whose row of
 tests/unit/declarations_checklist.tsv is ported here."
Import from: 'protobase'.
Import from: '_check'.

| c pinned bytes listed cases json run outcome failures byOp dec text trapOf report longText long |
c := Check new.
dec := [:aString | Decimal fromString: aString].
text := [:aDecimal | aDecimal printString].
pinned := '00033508ed7584842cc2f593b6b23fe6d0ce596f4824942dc873713f645f9cfc'.
bytes := '../conformance/vectors-decimal/cases.json' asFileReference binaryContents.
listed := '../conformance/vectors-decimal/cases.sha256' asFileReference contents copyFrom: 1 to: 64.
(bytes sha256 hex asLowercase = listed and: [listed = pinned]) ifFalse: [
  Error signal: 'vectors-decimal/cases.json does not match cases.sha256 and the pinned digest ' , pinned].
json := (Import from: 'json') JSON.
cases := json parse: '../conformance/vectors-decimal/cases.json' asFileReference contents.

"The answer of one operation over its operands: the result's printString, or the trap as 'kind: text'."
run := [:op :a :b |
  op = 'add' ifTrue: [PBDecimalMath exactAdd: a to: b] ifFalse: [
  op = 'subtract' ifTrue: [PBDecimalMath exactSubtract: b from: a] ifFalse: [
  op = 'multiply' ifTrue: [PBDecimalMath exactMultiply: a by: b] ifFalse: [
  op = 'divide' ifTrue: [PBDecimalMath divide: a by: b] ifFalse: [
  op = 'negate' ifTrue: [PBDecimalMath negated: a] ifFalse: [
  op = 'fixed' ifTrue: [PBDecimalMath fixed: a] ifFalse: [
  Error signal: 'unknown operation ' , op printString]]]]]]].
"The answer of aBlock: {#value. the Decimal} or {#trap. 'kind: text'}."
outcome := [:aBlock |
  [{ #value. aBlock value }] on: PBDecimalTrap do: [:e | { #trap. e kind , ': ' , e messageText }]].
"A result whose str() is longer than 4096 characters (an exact sum whose operands' exponents are far apart)
 is recorded as runs of one character (result_runs) and compared as the sign, coefficient and exponent that
 text denotes, which str() determines one to one (protoST prints an Integer in quadratic time): the text is
 plain (no exponent part), and its coefficient is built run by run with powers of ten. Answers
 {sign. coefficient. exponent}."
longText := [:runs |
  | sign value point length |
  sign := 0. value := 0. point := nil. length := 0.
  runs do: [:run |
    | ch n power |
    ch := run first first.
    n := run last.
    length := length + n.
    ch = $- ifTrue: [sign := 1] ifFalse: [
    ch = $. ifTrue: [point := length] ifFalse: [
    ('0123456789' includes: ch) ifFalse: [Error signal: 'a long result text holds ' , ch printString].
    power := 10 raisedTo: n.
    value := value * power + (ch digitValue * (power - 1) // 9)]]].
  { sign. value. point isNil ifTrue: [0] ifFalse: [point - length] }].
long := 0.
trapOf := [:aBlock | [aBlock value. nil] on: PBDecimalTrap do: [:e | e]].

failures := OrderedCollection new.
byOp := Dictionary new.
cases do: [:case |
  | op a b got expected |
  op := case at: 'op'.
  a := dec value: (case at: 'a').
  b := (case at: 'b') isNil ifTrue: [nil] ifFalse: [dec value: (case at: 'b')].
  got := [outcome value: [run value: op value: a value: b]] on: Error do: [:e |
    { #error. 'unexpected ' , e class name , ': ' , e messageText }].
  expected := (case includesKey: 'trap')
    ifTrue: [((case at: 'trap') at: 'kind') , ': ' , ((case at: 'trap') at: 'text')]
    ifFalse: [(case includesKey: 'result_runs') ifTrue: ['the runs ' , (case at: 'result_runs') printString] ifFalse: [case at: 'result']].
  got := got first = #value
    ifTrue: [
      ((case includesKey: 'result_runs') and: [got last isFinite])
        ifTrue: [
          long := long + 1.
          { got last sign. got last coefficient. got last exponent } = (longText value: (case at: 'result_runs'))
            ifTrue: [expected]
            ifFalse: ['a Decimal of exponent ' , got last exponent printString , ' and another coefficient']]
        ifFalse: [got last printString]]
    ifFalse: [got last].
  byOp at: op put: (byOp at: op ifAbsent: [0]) + 1.
  got = expected ifFalse: [
    failures add: (case at: 'id') , ' ' , (case at: 'a') , ' ' , op , ' ' , (case at: 'b') printString , ': '
      , got , ', Python says ' , expected]].
(failures first: (failures size min: 20)) do: [:each | ('FAIL ' , each) displayNl].
c that: 'every recorded case answers as Python does' is: failures size equals: 0.
c that: 'the long results are compared by value' is: long equals: 3.
c that: 'the vectors hold every operation' is: (byOp keys asArray sort: [:x :y | x <= y]) asArray
  equals: #('add' 'divide' 'fixed' 'multiply' 'negate' 'subtract').
c that: 'the seeded batch is 500 cases per operation' is: ((#('add' 'subtract' 'multiply' 'divide' 'negate')
  collect: [:op | (cases select: [:case | (case at: 'op') = op and: [((case at: 'id') copyFrom: 1 to: 5) = 'seed-']]) size])
  allSatisfy: [:n | n = 500]) equals: true.

"=== Integer operands, as Decimal(int) ==="
c that: 'an Integer operand is a Decimal of exponent 0' is: (text value: (PBDecimalMath exactAdd: 1 to: (dec value: '1.50'))) equals: '2.50'.
c that: 'two Integers answer a Decimal' is: ((PBDecimalMath exactAdd: 2 to: 3) isKindOf: Decimal) equals: true.
c that: 'a negative Integer keeps its sign' is: (text value: (PBDecimalMath exactMultiply: -3 by: (dec value: '0.10'))) equals: '-0.30'.
c that: 'an Integer quotient is a Decimal' is: (text value: (PBDecimalMath divide: 29 by: 3)) equals: '9.666666666666666666666666667'.

"=== the trap ==="
c that: 'a trap is a PBDecimalTrap' is: ((trapOf value: [PBDecimalMath divide: 0 by: 0]) isKindOf: PBDecimalTrap) equals: true.
c that: 'a trap is an Error, not a PBDBError' is: ((trapOf value: [PBDecimalMath divide: 0 by: 0]) isKindOf: PBDBError) equals: false.
c that: '0/0 is an invalid operation' is: (trapOf value: [PBDecimalMath divide: 0 by: 0]) kind equals: #invalidOperation.
c that: 'an exact product below Etiny is inexact' is: (trapOf value: [PBDecimalMath exactMultiply: (dec value: '1E-999999999999999999') by: (dec value: '1E-999999999999999999')]) kind equals: #inexact.
c that: 'a product that drops a zero below Etiny is rounded' is: (trapOf value: [PBDecimalMath exactMultiply: (dec value: '10E-999999999999999999') by: (dec value: '1E-999999999999999999')]) kind equals: #rounded.
c that: 'an exact sum above Emax overflows' is: (trapOf value: [PBDecimalMath exactAdd: (dec value: '9E+999999999999999999') to: (dec value: '1E+999999999999999999')]) messageText
  equals: '[<class ''decimal.Overflow''>, <class ''decimal.Inexact''>, <class ''decimal.Rounded''>]'.
c that: 'a quotient below the range underflows' is: (trapOf value: [PBDecimalMath divide: (dec value: '1E-999999999999999999') by: (dec value: '1E+999999999999999999')]) kind equals: #underflow.
c that: 'a negation above Emax overflows' is: (trapOf value: [PBDecimalMath negated: (dec value: '1E+1000000')]) kind equals: #overflow.
c that: 'a non-zero dividend over zero is an infinity: _DIVIDE does not trap DivisionByZero' is: (text value: (PBDecimalMath divide: (dec value: '1234.5') by: (dec value: '-0'))) equals: '-Infinity'.

"=== operands refused ==="
c that: 'an infinite operand is refused' signals: PBValidationError containing: 'finite' during: [PBDecimalMath exactAdd: (dec value: 'Infinity') to: 1].
c that: 'a NaN operand is refused' signals: PBValidationError containing: 'finite' during: [PBDecimalMath divide: (dec value: 'NaN') by: 1].
"Python's decimal constructs no exponent below MIN_ETINY and no adjusted exponent above MAX_EMAX (Decimal(text)
 is InvalidOperation; checked in the rc6 venv); the edges themselves are held (two vectors)."
c that: 'the construct range is libmpdec''s on 64 bits' is: { PBDecimalMath minEtiny. PBDecimalMath maxEmax }
  equals: #(-1999999999999999997 999999999999999999).
c that: 'an exponent below MIN_ETINY is refused' signals: PBValidationError containing: 'Python can hold' during: [PBDecimalMath exactMultiply: (dec value: '10E-1999999999999999998') by: 1].
c that: 'a zero below MIN_ETINY is refused' signals: PBValidationError containing: 'Python can hold' during: [PBDecimalMath fixed: (dec value: '0E-1999999999999999998')].
c that: 'an adjusted exponent above MAX_EMAX is refused' signals: PBValidationError containing: 'Python can hold' during: [PBDecimalMath divide: (dec value: '99E+999999999999999999') by: 1].
c that: 'a zero above MAX_EMAX is refused' signals: PBValidationError containing: 'Python can hold' during: [PBDecimalMath exactAdd: 1 to: (dec value: '0E+1000000000000000000')].
c that: 'a Float operand is refused' signals: PBValidationError containing: 'Float' during: [PBDecimalMath exactMultiply: 1.5 by: 2].
c that: 'the bound on an aligned coefficient is 2000000 digits (P3-10)' is: PBDecimalMath exactDigitsBound equals: 2000000.
c that: 'an exact sum building 2000001 digits is refused, never attempted' signals: PBNotSupportedError containing: '2000000 digits' during: [PBDecimalMath exactAdd: (dec value: '1E+2000000') to: 1].
c that: 'an exact sum Python cannot hold in memory is refused, never attempted' signals: PBNotSupportedError containing: 'digits' during: [PBDecimalMath exactSubtract: 1 from: (dec value: '1E+999999999999999999')].

"=== the division of large Integers (an estimate from the leading bits, then corrected) ==="
c that: 'a small quotient of large Integers equals protoST''s, the estimate corrected both ways' is: ([
    | b q |
    b := ((2 raisedTo: 192) - 1) * (2 raisedTo: 300) + ((2 raisedTo: 300) - 1).
    q := 2 raisedTo: 100.
    { q * b - 1. q * b. q * b + b - 1. (7 raisedTo: 400) + 12345. (10 raisedTo: 700) - 1 } allSatisfy: [:a |
      { b. (3 raisedTo: 350). (10 raisedTo: 650) + 1 } allSatisfy: [:d |
        (PBDecimalMath _quotientOf: a by: d) = (a // d)]]] value) equals: true.

"An exact product of a 100000-digit coefficient 50000 digits below Etiny: the exact context traps Rounded,
 so only whether a dropped digit is not zero is read, and nothing large is divided (the vectors hold the
 same three outcomes at 2000 digits)."
c that: 'a 100000-digit exact product below Etiny traps inexact without a large division' is: (trapOf value: [
    PBDecimalMath exactMultiply: (Decimal sign: 0 coefficient: (10 raisedTo: 100000) - 7 exponent: -999999999999999999)
      by: (Decimal sign: 0 coefficient: 1 exponent: -1000000000000049998)]) kind equals: #inexact.

"=== PBExpressionText _negated: is negated: (one rounding, F10) ==="
c that: '_negated: of a decimal is negated:' is: (#('1.0000000000000000000000000015' '-0' '0E-2000000' '15E-1000027' '987654321098765432109876543210987654321098765432109876543210')
  allSatisfy: [:t | (PBExpressionText _negated: (dec value: t)) printString = (PBDecimalMath negated: (dec value: t)) printString]) equals: true.
c that: '_negated: of an Integer stays an Integer' is: (PBExpressionText _negated: 12345678901234567890123456789012345) equals: -12345678901234567890123456789012345.
c that: '_negated: above Emax traps as Python''s -x does' is: (trapOf value: [PBExpressionText _negated: (dec value: '1E+1000000')]) kind equals: #overflow.
c that: 'fixed: keeps the sign of a zero' is: (text value: (PBDecimalMath fixed: (dec value: '-0E-2000000'))) equals: '-0E-1000026'.

"=== the arithmetic of the rc6 test functions (tests/unit/test_semantic_expressions.py at v2.0.0rc6) ===
 test_int_and_decimal_arithmetic_is_exact also asserts that an int times an int stays an int
 (10**30 * 10**30 == 10**60): that is the evaluator's branch (Task 7), so its row stays deferred there; its
 Decimal assertions are checked here."
c that: 'rc6 test_int_and_decimal_arithmetic_is_exact' is: {
    text value: (PBDecimalMath exactAdd: (dec value: '12345678901234567890.123456789012345678901') to: 1).
    text value: (PBDecimalMath exactMultiply: (dec value: '0.1') by: 3).
    text value: (PBDecimalMath exactMultiply: (dec value: '12345678901234567890.123456789012345678901')
      by: (dec value: '12345678901234567890.123456789012345678901')).
    (PBDecimalMath exactSubtract: (dec value: '2') from: (dec value: '2')) isKindOf: Decimal.
    (PBDecimalMath exactAdd: (dec value: '12345678901234567890.123456789012345678901') to: 1) isKindOf: Decimal.
    (PBDecimalMath exactMultiply: (dec value: '0.1') by: 3) isKindOf: Decimal }
  equals: { '12345678901234567891.123456789012345678901'. '0.3'.
    '152415787532388367504953515625666819450.078036934056089014530437433565526596567801'. true. true. true }.
"The last two are the aggregate's left fold from the int 0 (0 + 1E+1 + 2E+1, and 0 + 1E+1)."
c that: 'rc6 test_decimal_exponents_follow_the_general_decimal_arithmetic' is: {
    text value: (PBDecimalMath exactAdd: 1 to: (dec value: '1.50')).
    text value: (PBDecimalMath exactMultiply: (dec value: '1.50') by: 7).
    text value: (PBDecimalMath exactAdd: (dec value: '1E+1') to: 2).
    text value: (PBDecimalMath exactAdd: (dec value: '1E+1') to: (dec value: '1E+2')).
    text value: (PBDecimalMath exactMultiply: (dec value: '1E+1') by: (dec value: '1E+1')).
    text value: (PBDecimalMath exactSubtract: (dec value: '0.10') from: (dec value: '0.10')).
    text value: (PBDecimalMath exactAdd: (PBDecimalMath exactAdd: 0 to: (dec value: '1E+1')) to: (dec value: '2E+1')).
    text value: (PBDecimalMath exactAdd: 0 to: (dec value: '1E+1')) }
  equals: #('2.50' '10.50' '12' '1.1E+2' '1E+2' '0.00' '30' '10').
c that: 'rc6 test_division_is_exact_decimal_at_28_digits' is: {
    PBDecimalMath divide: 29 by: 3.
    text value: (PBDecimalMath divide: 6 by: 3).
    (PBDecimalMath divide: 6 by: 3) isKindOf: Decimal.
    PBDecimalMath divide: (dec value: '1') by: (dec value: '8').
    PBDecimalMath divide: 5 by: 2 }
  equals: { dec value: '9.666666666666666666666666667'. '2'. true. dec value: '0.125'. dec value: '2.5' }.
c that: 'rc6 test_division_rounds_half_even' is: {
    PBDecimalMath divide: (dec value: '1') by: (dec value: '3').
    PBDecimalMath divide: 2 by: 3.
    PBDecimalMath divide: (dec value: '1.00000000000000000000000000005') by: 1 }
  equals: { dec value: '0.' , (String new: 28 withAll: $3).
    dec value: '0.' , (String new: 27 withAll: $6) , '7'.
    dec value: '1.000000000000000000000000000' }.

report := c report.
(failures isEmpty and: [report = 'ok 38'])
  ifTrue: [('decimal math ok (' , cases size printString , ' cases, 38 checks)') displayNl]
  ifFalse: [('decimal math failed: ' , report) displayNl].
