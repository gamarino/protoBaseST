"-- semjson.st: PBSemanticJson, the JSON forms of the semantic layer --

The one writer of the semantic layer's answers (plan phase 3, Task 2b; sketch point 3, S3-J): every
harness and step 6 write through it. Its forms are those of proto_db v2.0.0rc6's agent interface
(proto_db/agent/operations.py to_json and _flat) as the rc6 handoff lists them
(docs/kit/semantic/protoBaseST-handoff.md:52-60), and those of the recorder of Task 2
(tests/interop/py_rc6_semantic_record.py, answer_form), which tests/interop/compare_semantic.py compares
with strictly:

  PBSemanticJson toJson: aValue          JSON-ready data: Dictionaries (String keys), Arrays, Strings,
                                         Integers, Floats, Booleans and nil
  PBSemanticJson writeJson: data on: aStream
                                         writes such data as JSON text (compact, keys in the
                                         Dictionary's order); anything else is PBValidationError

The forms of toJson:
  nil, true, false, an Integer, a String  themselves
  a Float                                 itself; a NaN or an infinity is PBValidationError
  a Decimal                               its text, exponent kept: '2.00' (never '2'), '1E+3'; a NaN or an
                                          infinity is PBValidationError
  a CalendarDate, TimeOfDay, DateTime     ISO 8601 text (Python's isoformat): '2026-01-02',
                                          '13:05:09.000250+02:00', '2026-06-30T23:59:01'; a datetime in an
                                          IANA zone is PBNotSupportedError (its offset there needs a
                                          time-zone database, design 4.3)
  a ByteArray                             {'bytes': base64}
  a PBMutableObject                       {'cell': name}
  PBUnknown default, PBNoValue default    {'unknown': true}, {'no_value': true}
  a PBList, a PBSet                       {'collection': 'list' | 'set', 'count': n}
  a record (PBObject, PBOpaqueAtom)       {'record': its stored type name}
  a version-bound role                    {'entity': {'cell': name}, 'version': {'record': type name}}:
                                          a map (PBFrozenDict or Dictionary) of exactly the keys entity, a
                                          PBMutableObject, and version, an atom (operations._bound, _flat)
  an entity version                       {'entity': {'cell': name} or nil, 'type_name': its record's
                                          stored type, 'values': {each attribute of its record: its form}},
                                          plus 'bound': true when it is the version a role binds (the
                                          recorder's row form of a session Version, from the agent
                                          interface's rows in raw mode)
  the members of a many end               {'members': the form of each member, a version, in traversal
                                          order, 'ordered': whether the end is ordered} (an object that
                                          answers isPBMembers true, ordered and asArray: PBMembers, plan
                                          Task 12b; py_rc6_entity_reads.py's form)
  a map (PBFrozenDict, Dictionary)        an object, each key as operations._key writes it: a String
                                          itself; nil, a Boolean, a number, a Decimal, a UUID or a TimeSpan
                                          as Python's str (PBCodec pyStr:); a cell its name; any other key
                                          its form, or the JSON text Python's json.dumps(form,
                                          ensure_ascii=False, sort_keys=True) gives of it
  an Array, OrderedCollection, PBFrozenList, PBTuple
                                          an Array of the forms
Anything else (a UUID or a TimeSpan as a value, MISSING, a Symbol, a Smalltalk Set, an atom that is no
record, List or Set) is PBValidationError '<class> has no JSON form', as to_json refuses it.

An entity version is any object that answers isPBEntityVersion true, entity (a PBMutableObject, or nil for
a relationship atom, which has no cell), record (the record it reads, after the migrations that apply)
and isBound. The entity readers of Tasks 12a and 12b answer such objects.

Both selectors work at any depth (an explicit stack, never recursion: protoST bounds recursion at about
1,000 levels, and a stored value may nest 1,022 containers)."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/keys'.
Import from: 'protobase/codec'.
Import from: 'protobase/registry'.
Import from: 'protobase/collections'.
Import from: 'protobase/records'.
Import from: 'protobase/itemmap'.
Import from: 'decimal'.
Import from: 'calendar'.

Object subclass: #PBSemanticJson classVariableNames: 'JSONModule'.

PBSemanticJson class >> _setJSON: aModule
  JSONModule := aModule.

PBSemanticJson _setJSON: (Import from: 'json').

"The JSON reader the semantic layer parses JSON text with (the json module's JSON)."
PBSemanticJson class >> jsonModule
  ^ JSONModule JSON.

"=== toJson: ================================================================="

"aValue as JSON-ready data, in the forms of the module comment."
PBSemanticJson class >> toJson: aValue
  ^ _PBValueFrame fold: aValue
    children: [:v | self _childrenOf: v]
    leaf: [:v | self _leaf: v]
    node: [:v :results | self _node: v results: results].

"The values a container's form is made of, in order; nil for a value whose form is a leaf."
PBSemanticJson class >> _childrenOf: v
  (v isNil or: [v isString]) ifTrue: [^ nil].
  (self _isEntityVersion: v) ifTrue: [
    | record |
    record := v record.
    ^ (self _ownNamesOf: record) collect: [:name | record at: name]].
  (self _isMembers: v) ifTrue: [^ v asArray].
  (self _isMap: v) ifTrue: [
    | values |
    (self _isBound: v) ifTrue: [^ nil].
    values := OrderedCollection new.
    v keysAndValuesDo: [:k :x | values addLast: x].
    ^ values asArray].
  (self _isSequence: v) ifTrue: [^ v asArray].
  ^ nil.

"The form of a container from the forms of its children (_childrenOf:'s order)."
PBSemanticJson class >> _node: v results: anArray
  | out position |
  (self _isEntityVersion: v) ifTrue: [
    | values names |
    names := self _ownNamesOf: v record.
    values := Dictionary new.
    names doWithIndex: [:name :i | values at: name put: (anArray at: i)].
    out := Dictionary new.
    out at: 'entity' put: (v entity isNil ifTrue: [nil] ifFalse: [self _cell: v entity]).
    out at: 'type_name' put: (self _storedType: v record).
    out at: 'values' put: values.
    v isBound == true ifTrue: [out at: 'bound' put: true].
    ^ out].
  (self _isMembers: v) ifTrue: [
    out := Dictionary new.
    out at: 'members' put: anArray.
    out at: 'ordered' put: v ordered.
    ^ out].
  (self _isMap: v) ifTrue: [
    out := Dictionary new.
    position := 0.
    v keysAndValuesDo: [:k :x |
      position := position + 1.
      out at: (self _key: k) put: (anArray at: position)].
    ^ out].
  ^ anArray.

"The form of a value that holds no other form (_childrenOf: answered nil)."
PBSemanticJson class >> _leaf: v
  (v isNil or: [v == true or: [v == false]]) ifTrue: [^ v].
  v isString ifTrue: [
    v isSymbol ifTrue: [^ self _noForm: v].
    ^ v].
  v isInteger ifTrue: [^ v].
  v isFloat ifTrue: [
    (v isNaN or: [v isInfinite]) ifTrue: [
      ^ PBValidationError signal: 'A float that is not finite has no JSON form'].
    ^ v].
  v == PBUnknown default ifTrue: [^ self _one: 'unknown' value: true].
  v == PBNoValue default ifTrue: [^ self _one: 'no_value' value: true].
  (v isKindOf: Decimal) ifTrue: [
    v isFinite ifFalse: [^ PBValidationError signal: 'A Decimal that is not finite has no JSON form'].
    ^ v printString].
  (v isKindOf: DateTime) ifTrue: [^ self _isoDateTime: v].
  ((v isKindOf: CalendarDate) or: [v isKindOf: TimeOfDay]) ifTrue: [^ PBCodec pyStr: v].
  (v isKindOf: ByteArray) ifTrue: [^ self _one: 'bytes' value: v base64Encoded].
  (v isKindOf: PBMutableObject) ifTrue: [^ self _cell: v].
  (self _isBound: v) ifTrue: [
    | out |
    out := Dictionary new.
    out at: 'entity' put: (self _cell: (v at: 'entity')).
    out at: 'version' put: (self _one: 'record' value: (self _storedType: (v at: 'version'))).
    ^ out].
  (v isKindOf: PBList) ifTrue: [^ self _collection: 'list' count: v count].
  (v isKindOf: PBSet) ifTrue: [^ self _collection: 'set' count: v count].
  (self _isRecord: v) ifTrue: [^ self _one: 'record' value: (self _storedType: v)].
  ^ self _noForm: v.

"datetime.isoformat(): str(datetime) with 'T' between the date and the time (the year has four digits)."
PBSemanticJson class >> _isoDateTime: aDateTime
  | text |
  (aDateTime zone isKindOf: ZoneName) ifTrue: [
    ^ PBNotSupportedError signal: 'PBSemanticJson: the ISO 8601 form of a datetime in the IANA zone '
      , aDateTime zone key printString , ' shows its UTC offset there, which needs a time-zone database (design 4.3)'].
  text := PBCodec pyStr: aDateTime.
  ^ (text copyFrom: 1 to: 10) , 'T' , (text copyFrom: 12 to: text size).

"A map key as operations._key writes it (with _flat)."
PBSemanticJson class >> _key: aKey
  | written |
  (aKey isString and: [aKey isSymbol not]) ifTrue: [^ aKey].
  (aKey isNil or: [aKey == true or: [aKey == false or: [aKey isInteger or: [aKey isFloat
      or: [(aKey isKindOf: Decimal) or: [(aKey isKindOf: UUID) or: [aKey isKindOf: TimeSpan]]]]]]])
    ifTrue: [^ PBCodec pyStr: aKey].
  (aKey isKindOf: PBMutableObject) ifTrue: [^ aKey name].
  written := self toJson: aKey.
  written isString ifTrue: [^ written].
  ^ self _pyDumps: written.

"=== the parts ==="

PBSemanticJson class >> _isEntityVersion: v
  ^ (v respondsTo: #isPBEntityVersion) and: [v isPBEntityVersion == true].

PBSemanticJson class >> _isMembers: v
  ^ (v respondsTo: #isPBMembers) and: [v isPBMembers == true].

"A map: a PBFrozenDict, a Dictionary, or a PBValueItemMap (a map of a verified model, decision V-30)."
PBSemanticJson class >> _isMap: v
  ^ (v isKindOf: PBFrozenDict) or: [(v isKindOf: Dictionary) or: [v isKindOf: PBValueItemMap]].

"A sequence: an Array, an OrderedCollection, a PBFrozenList, a PBTuple, or a ValueSequence (a list of a verified
 model, decision V-30)."
PBSemanticJson class >> _isSequence: v
  ^ (v isKindOf: Array) or: [(v isKindOf: OrderedCollection) or: [(v isKindOf: PBFrozenList)
    or: [(v isKindOf: PBTuple) or: [v isKindOf: ValueSequence]]]].

"operations._bound: a map of exactly entity (a cell) and version (an atom)."
PBSemanticJson class >> _isBound: v
  (self _isMap: v) ifFalse: [^ false].
  (v size = 2 and: [(v includesKey: 'entity') and: [v includesKey: 'version']]) ifFalse: [^ false].
  ^ ((v at: 'entity') isKindOf: PBMutableObject) and: [(v at: 'version') isKindOf: PBAtom].

"operations._is_record: a DBObject or an OpaqueAtom."
PBSemanticJson class >> _isRecord: v
  ^ (v isKindOf: PBObject) or: [(v isKindOf: PBOpaqueAtom) or: [v isKindOf: PBEntityRecord]].

"operations._own: the names of a record's own attributes; a stored collection has none."
PBSemanticJson class >> _ownNamesOf: aRecord
  ^ (self _isRecord: aRecord) ifTrue: [aRecord attributeNames asArray] ifFalse: [#()].

"operations._stored_type: the type name an atom is stored under."
PBSemanticJson class >> _storedType: anAtom
  ^ (anAtom respondsTo: #typeName) ifTrue: [anAtom typeName] ifFalse: [anAtom class typeName].

PBSemanticJson class >> _cell: aCell
  ^ self _one: 'cell' value: aCell name.

PBSemanticJson class >> _collection: aKind count: anInteger
  ^ Dictionary new at: 'collection' put: aKind; at: 'count' put: anInteger; yourself.

PBSemanticJson class >> _one: aKey value: aValue
  ^ Dictionary new at: aKey put: aValue; yourself.

PBSemanticJson class >> _noForm: v
  ^ PBValidationError signal: v class name , ' has no JSON form'.

"=== fromJson:kind: (plan Task 18, decision P3-34) ==============================="

"The value JSON-ready data (parsed JSON: Dictionaries, Arrays, Strings, numbers, Booleans, nil) stands for, the
 inverse of toJson: for what a client writes. aKind 'query' reads it as rc6's from_json (operations.py :269) reads a
 query tree's constants: a one-key object {'decimal' | 'date' | 'time' | 'datetime' | 'bytes' | 'cell': text} is
 that typed value (a Decimal that keeps its exponent, a CalendarDate, a TimeOfDay, a DateTime, naive or with its
 UTC offset, a ByteArray, a PBMutableObject); any other object a PBItemMap of its keys (in their order) and read
 values; an Array an Array of read items; anything else itself. aKind 'record' reads the forms the recorders write
 of an argument (py_rc6_semantic_record.py arg_form): those of 'query', and {'unknown': true} as PBUnknown default
 and {'no_value': true} as PBNoValue default. A typed form whose value is not a String, or whose text is not of its
 kind, is PBValidationError with rc6's texts (A typed value {'date': text} holds a string, not 3; '2026-13-01' is
 not a date). The texts read are Python's isoformat forms (YYYY-MM-DD; HH:MM[:SS[.ffffff]]; a datetime with T or a
 space between them and an optional Z, +HH:MM or -HH:MM offset) and Python's Decimal text; base64 is strict (RFC
 4648 alphabet, padded). Works at any depth (an explicit stack)."
PBSemanticJson class >> fromJson: data kind: aKind
  (aKind = 'query' or: [aKind = 'record']) ifFalse: [
    ^ PBValidationError signal: 'PBSemanticJson fromJson:kind: reads the kinds ''query'' and ''record'', not '
      , aKind printString].
  ^ _PBValueFrame fold: data
    children: [:v | self _readChildrenOf: v kind: aKind]
    leaf: [:v | self _readLeaf: v kind: aKind]
    node: [:v :results | self _readNode: v results: results].

"The one key of a one-key object whose form is a typed value of aKind, else nil."
PBSemanticJson class >> _typedKeyOf: v kind: aKind
  | key |
  ((v isKindOf: Dictionary) and: [v size = 1]) ifFalse: [^ nil].
  key := v keys asArray first.
  (#('decimal' 'date' 'time' 'datetime' 'bytes' 'cell') includes: key) ifTrue: [^ key].
  (aKind = 'record' and: [(key = 'unknown' or: [key = 'no_value']) and: [(v at: key) == true]]) ifTrue: [^ key].
  ^ nil.

PBSemanticJson class >> _readChildrenOf: v kind: aKind
  (v isKindOf: Dictionary) ifTrue: [
    (self _typedKeyOf: v kind: aKind) notNil ifTrue: [^ nil].
    v isEmpty ifTrue: [^ nil].
    ^ (PBItemMap keysOf: v) asArray collect: [:key | v at: key]].
  ((v isKindOf: Array) or: [v isKindOf: OrderedCollection]) ifTrue: [
    v isEmpty ifTrue: [^ nil].
    ^ v asArray].
  ^ nil.

PBSemanticJson class >> _readNode: v results: anArray
  | out |
  (v isKindOf: Dictionary) ifFalse: [^ anArray].
  out := PBItemMap new.
  (PBItemMap keysOf: v) asArray doWithIndex: [:key :i | out at: key put: (anArray at: i)].
  ^ out.

PBSemanticJson class >> _readLeaf: v kind: aKind
  | key text |
  key := self _typedKeyOf: v kind: aKind.
  key isNil ifTrue: [
    (v isKindOf: Dictionary) ifTrue: [^ PBItemMap new].
    ((v isKindOf: Array) or: [v isKindOf: OrderedCollection]) ifTrue: [^ #()].
    ^ v].
  key = 'unknown' ifTrue: [^ PBUnknown default].
  key = 'no_value' ifTrue: [^ PBNoValue default].
  text := v at: key.
  (text isString and: [text isSymbol not]) ifFalse: [
    ^ PBValidationError signal: 'A typed value {' , (PBStatements repr: key) , ': text} holds a string, not '
      , (PBStatements repr: text)].
  ^ [self _typed: key text: text] on: Error do: [:e |
    e class == Error ifFalse: [e pass].
    e return: (PBValidationError signal: (PBStatements repr: text) , ' is not a ' , key)].

"The typed value of the kind aKey that aText spells; an Error (the class itself, as the parse and the date and time
 constructors signal it: rc6 catches ValueError, InvalidOperation and binascii.Error, operations.py:295) when it
 spells none. Any other failure passes (finding L202)."
PBSemanticJson class >> _typed: aKey text: aText
  | found |
  aKey = 'cell' ifTrue: [^ PBMutableObject name: aText].
  aKey = 'decimal' ifTrue: [
    found := Decimal fromString: aText trimSeparators.
    found isNil ifTrue: [^ self error: 'not a decimal'].
    ^ found].
  aKey = 'bytes' ifTrue: [
    ((aText size \\ 4) = 0 and: [aText allSatisfy: [:ch |
        (ch asInteger < 128 and: [ch isLetter or: [ch isDigit]]) or: ['+/=' includes: ch]]])
      ifFalse: [^ self error: 'not base64'].
    ^ aText base64Decoded].
  aKey = 'date' ifTrue: [^ self _readDate: aText].
  aKey = 'time' ifTrue: [^ self _readTime: aText].
  ^ self _readDateTime: aText.

PBSemanticJson class >> _digits: aText from: aStart to: anEnd
  | part |
  anEnd > aText size ifTrue: [^ self error: 'too short'].
  part := aText copyFrom: aStart to: anEnd.
  (part notEmpty and: [part allSatisfy: [:ch | ch isDigit]]) ifFalse: [^ self error: 'not digits'].
  ^ part asNumber.

PBSemanticJson class >> _readDate: aText
  (aText size = 10 and: [(aText at: 5) = $- and: [(aText at: 8) = $-]]) ifFalse: [^ self error: 'not a date'].
  ^ CalendarDate year: (self _digits: aText from: 1 to: 4) month: (self _digits: aText from: 6 to: 7)
    day: (self _digits: aText from: 9 to: 10).

"{ hour. minute. second. microsecond. the UTC offset in seconds, or nil } of
 HH:MM[:SS[.f{1,6}]][Z|+HH:MM|-HH:MM|+HHMM|-HHMM], as Python's fromisoformat reads them."
PBSemanticJson class >> _clock: aText
  | body offset at sign micro second fraction |
  body := aText.
  offset := nil.
  (body notEmpty and: [body last = $Z]) ifTrue: [offset := 0. body := body allButLast].
  at := (body size to: 1 by: -1) detect: [:i | (body at: i) = $+ or: [(body at: i) = $-]] ifNone: [0].
  at > 0 ifTrue: [
    | zone |
    zone := body copyFrom: at + 1 to: body size.
    ((zone size = 5 and: [(zone at: 3) = $:]) or: [zone size = 4]) ifFalse: [^ self error: 'not an offset'].
    sign := (body at: at) = $- ifTrue: [-1] ifFalse: [1].
    offset := sign * (((self _digits: zone from: 1 to: 2) * 3600)
      + ((self _digits: zone from: zone size - 1 to: zone size) * 60)).
    body := body copyFrom: 1 to: at - 1].
  (body size >= 5 and: [(body at: 3) = $:]) ifFalse: [^ self error: 'not a time'].
  second := 0. micro := 0.
  body size > 5 ifTrue: [
    (body size >= 8 and: [(body at: 6) = $:]) ifFalse: [^ self error: 'not a time'].
    second := self _digits: body from: 7 to: 8.
    body size > 8 ifTrue: [
      fraction := body copyFrom: 10 to: body size.
      ((body at: 9) = $. and: [fraction size between: 1 and: 6]) ifFalse: [^ self error: 'not a time'].
      micro := (self _digits: fraction from: 1 to: fraction size) * (10 raisedTo: 6 - fraction size)]].
  ^ { self _digits: body from: 1 to: 2. self _digits: body from: 4 to: 5. second. micro. offset }.

"A time, with its UTC offset when aText gives one (rc6's time.fromisoformat; finding L203)."
PBSemanticJson class >> _readTime: aText
  | clock |
  clock := self _clock: aText.
  ^ TimeOfDay hour: (clock at: 1) minute: (clock at: 2) second: (clock at: 3) microsecond: (clock at: 4)
    fold: 0 zone: ((clock at: 5) isNil ifTrue: [nil] ifFalse: [ZoneOffset microseconds: (clock at: 5) * 1000000]).

PBSemanticJson class >> _readDateTime: aText
  | date clock |
  (aText size >= 16 and: [(aText at: 11) = $T or: [(aText at: 11) = $ ]]) ifFalse: [^ self error: 'not a datetime'].
  date := self _readDate: (aText copyFrom: 1 to: 10).
  clock := self _clock: (aText copyFrom: 12 to: aText size).
  ^ DateTime year: date year month: date month day: date day
    hour: (clock at: 1) minute: (clock at: 2) second: (clock at: 3) microsecond: (clock at: 4)
    fold: 0 zone: ((clock at: 5) isNil ifTrue: [nil] ifFalse: [ZoneOffset microseconds: (clock at: 5) * 1000000]).

"=== writeJson:on: =============================================================="

"Writes data, JSON-ready data as toJson: answers it, as compact JSON text on aStream: keys in each
 Dictionary's order, a Float as Python's repr (so 1.0 stays 1.0 and 1 stays 1). A value that is not
 JSON-ready (a Decimal, a date, a non-String key, a non-finite Float, ...) is PBValidationError."
PBSemanticJson class >> writeJson: data on: aStream
  self _write: data on: aStream itemSeparator: ',' keySeparator: ':' sortKeys: false.

"Python's json.dumps(data, ensure_ascii=False, sort_keys=True): ', ' and ': ', keys by code point."
PBSemanticJson class >> _pyDumps: data
  | out |
  out := WriteStream on: String new.
  self _write: data on: out itemSeparator: ', ' keySeparator: ': ' sortKeys: true.
  ^ out contents.

"The writer: an explicit stack of frames { items. items written. closing bracket. whether the items are
 key -> value associations }."
PBSemanticJson class >> _write: data on: aStream itemSeparator: anItemSeparator keySeparator: aKeySeparator sortKeys: aBoolean
  | stack |
  stack := OrderedCollection new.
  self _open: data on: aStream stack: stack sortKeys: aBoolean.
  [stack isEmpty] whileFalse: [
    | frame items position |
    frame := stack last.
    items := frame at: 1.
    position := (frame at: 2) + 1.
    position > items size
      ifTrue: [
        stack removeLast.
        aStream nextPutAll: (frame at: 3)]
      ifFalse: [
        | item |
        frame at: 2 put: position.
        position > 1 ifTrue: [aStream nextPutAll: anItemSeparator].
        item := items at: position.
        (frame at: 4)
          ifTrue: [
            aStream nextPutAll: (JSONModule JSON stringifyString: item key); nextPutAll: aKeySeparator.
            self _open: item value on: aStream stack: stack sortKeys: aBoolean]
          ifFalse: [self _open: item on: aStream stack: stack sortKeys: aBoolean]]].

"Writes a scalar, or the opening bracket of a container and pushes its frame."
PBSemanticJson class >> _open: v on: aStream stack: aStack sortKeys: aBoolean
  v isNil ifTrue: [^ aStream nextPutAll: 'null'].
  v == true ifTrue: [^ aStream nextPutAll: 'true'].
  v == false ifTrue: [^ aStream nextPutAll: 'false'].
  (v isString and: [v isSymbol not]) ifTrue: [^ aStream nextPutAll: (JSONModule JSON stringifyString: v)].
  v isInteger ifTrue: [^ aStream nextPutAll: v printString].
  v isFloat ifTrue: [
    (v isNaN or: [v isInfinite]) ifTrue: [
      ^ PBValidationError signal: 'PBSemanticJson writeJson: a float that is not finite is not JSON'].
    ^ aStream nextPutAll: (PBCodec pyStr: v)].
  ((v isKindOf: Dictionary) or: [v isKindOf: PBValueItemMap]) ifTrue: [
    | items |
    items := OrderedCollection new.
    v keysAndValuesDo: [:k :x |
      (k isString and: [k isSymbol not]) ifFalse: [
        ^ PBValidationError signal: 'PBSemanticJson writeJson: a key that is not a String: ' , k printString].
      items addLast: k -> x].
    items := aBoolean
      ifTrue: [items asArray asSortedCollection: [:a :b | self _codePoints: a key notAfter: b key]]
      ifFalse: [items].
    aStream nextPutAll: '{'.
    ^ aStack addLast: { items asArray. 0. '}'. true }].
  ((v isKindOf: Array) or: [(v isKindOf: OrderedCollection) or: [v isKindOf: ValueSequence]]) ifTrue: [
    aStream nextPutAll: '['.
    ^ aStack addLast: { v asArray. 0. ']'. false }].
  ^ PBValidationError signal: 'PBSemanticJson writeJson: ' , v class name , ' is not JSON-ready data (convert it with toJson:)'.

"Whether aString orders before or equal to anotherString by code point (Python's str order)."
PBSemanticJson class >> _codePoints: aString notAfter: anotherString
  1 to: (aString size min: anotherString size) do: [:i |
    | a b |
    a := (aString at: i) asInteger.
    b := (anotherString at: i) asInteger.
    a = b ifFalse: [^ a < b]].
  ^ aString size <= anotherString size.
