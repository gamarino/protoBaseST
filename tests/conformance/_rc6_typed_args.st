"-- _rc6_typed_args.st: the arguments of a recorded rc6 call, read back from their typed JSON forms --

The recorders of the rc6 corpus (tests/interop/py_rc6_semantic_record.py arg_form) and of rc6's own tests
(tests/interop/py_rc6_entity_reads.py, the set query) write an argument that JSON has no form for as a one-key
object: {'decimal': text}, {'date': ISO text}, {'datetime': ISO text, naive or with a UTC offset}, {'time': ISO
text}, {'bytes': base64 text}, {'cell': a cell name} (an identity handle), {'unknown': true} (UNKNOWN) and
{'no_value': true} (NO_VALUE). Rc6TypedArgs decode: aParsed answers the Smalltalk value of a parsed JSON value:
those forms as a Decimal, a CalendarDate, a DateTime, a TimeOfDay, a ByteArray, a PBMutableObject, PBUnknown
default and PBNoValue default; any other object as a Dictionary of its keys and decoded values; a list as an Array
of decoded items; anything else as it is. A one-key object whose key is one of those names but whose value is not
of the form's shape is decoded as an object, never guessed.

Never run as a test on its own (the runner skips files starting with '_'). It is harness code, not the library's:
reading an agent's JSON is phase 4's (Task 18)."

Import from: 'protobase'.
Import from: 'decimal'.
Import from: 'calendar'.

Object subclass: #Rc6TypedArgs.

Rc6TypedArgs class >> decode: aParsed
  | keys |
  aParsed isClassObject ifTrue: [^ aParsed].
  (aParsed isKindOf: Dictionary) ifTrue: [
    keys := aParsed keys asArray.
    keys size = 1 ifTrue: [
      | found |
      found := self _typed: keys first value: (aParsed at: keys first).
      found isNil ifFalse: [^ found first]].
    ^ aParsed keys inject: Dictionary new into: [:out :key | out at: key put: (self decode: (aParsed at: key)); yourself]].
  ((aParsed isKindOf: Array) or: [aParsed isKindOf: OrderedCollection]) ifTrue: [
    ^ aParsed asArray collect: [:each | self decode: each]].
  ^ aParsed.

"{ the value } of the typed form aKey -> aValue, or nil when it is no typed form."
Rc6TypedArgs class >> _typed: aKey value: aValue
  | text |
  (aKey = 'unknown' and: [aValue == true]) ifTrue: [^ { PBUnknown default }].
  (aKey = 'no_value' and: [aValue == true]) ifTrue: [^ { PBNoValue default }].
  (aValue isString and: [aValue isSymbol not]) ifFalse: [^ nil].
  text := aValue.
  aKey = 'decimal' ifTrue: [^ { Decimal fromString: text }].
  aKey = 'date' ifTrue: [^ { self dateOf: text }].
  aKey = 'datetime' ifTrue: [^ { self dateTimeOf: text }].
  aKey = 'time' ifTrue: [^ { self timeOf: text }].
  aKey = 'bytes' ifTrue: [^ { text base64Decoded }].
  aKey = 'cell' ifTrue: [^ { PBMutableObject name: text }].
  ^ nil.

Rc6TypedArgs class >> dateOf: aText
  ^ CalendarDate year: (aText copyFrom: 1 to: 4) asNumber month: (aText copyFrom: 6 to: 7) asNumber
    day: (aText copyFrom: 9 to: 10) asNumber.

"{ hour. minute. second. microsecond. the UTC offset in microseconds, or nil } of an ISO time 'HH:MM:SS[.ffffff]'
 with an optional offset '+HH:MM' or '-HH:MM' (Python's isoformat)."
Rc6TypedArgs class >> _clockOf: aText
  | body offset sign micro |
  body := aText.
  offset := nil.
  (body size > 8 and: [(body copyFrom: 9 to: body size) anySatisfy: [:ch | ch = $+ or: [ch = $-]]]) ifTrue: [
    | at |
    at := (9 to: body size) detect: [:i | (body at: i) = $+ or: [(body at: i) = $-]].
    sign := (body at: at) = $- ifTrue: [-1] ifFalse: [1].
    offset := sign * (((body copyFrom: at + 1 to: at + 2) asNumber * 3600)
      + ((body copyFrom: at + 4 to: at + 5) asNumber * 60)) * 1000000.
    body := body copyFrom: 1 to: at - 1].
  micro := body size > 8 ifTrue: [(body copyFrom: 10 to: body size) asNumber] ifFalse: [0].
  ^ { (body copyFrom: 1 to: 2) asNumber. (body copyFrom: 4 to: 5) asNumber. (body copyFrom: 7 to: 8) asNumber.
      micro. offset }.

Rc6TypedArgs class >> dateTimeOf: aText
  | date clock |
  date := self dateOf: (aText copyFrom: 1 to: 10).
  clock := self _clockOf: (aText copyFrom: 12 to: aText size).
  ^ DateTime year: date year month: date month day: date day
    hour: (clock at: 1) minute: (clock at: 2) second: (clock at: 3) microsecond: (clock at: 4)
    fold: 0 zone: ((clock at: 5) isNil ifTrue: [nil] ifFalse: [ZoneOffset microseconds: (clock at: 5) name: nil]).

Rc6TypedArgs class >> timeOf: aText
  | clock |
  clock := self _clockOf: aText.
  (clock at: 5) isNil ifFalse: [
    ^ PBUnexpectedError signal: '_rc6_typed_args.st: a time with a UTC offset has no recorded use: ' , aText].
  ^ TimeOfDay hour: (clock at: 1) minute: (clock at: 2) second: (clock at: 3) microsecond: (clock at: 4).
