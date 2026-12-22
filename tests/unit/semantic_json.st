"EXPECT: semantic json ok (98 checks)"
"PBSemanticJson (plan phase 3, Task 2b): toJson: answers the JSON-ready data of a value in the forms of the
 rc6 handoff (docs/kit/semantic/protoBaseST-handoff.md:52-60 at v2.0.0rc6) and of the recorder of Task 2
 (tests/interop/py_rc6_semantic_record.py, answer_form: the agent interface's _flat and to_json, and the row
 form of a session's entity version); writeJson:on: writes such data as JSON text. Every form is checked,
 as data and, for the scalars, as the text written: a decimal keeps its exponent ('2.00', '1E+3'), an
 integer is never a float and a float never an integer, dates and times are ISO 8601, a cell is
 {cell}, bytes {bytes}, UNKNOWN and NO_VALUE {unknown} and {no_value}, a record {record}, a List or a Set
 {collection, count}, a version-bound role {entity, version: {record}}, an entity version {entity,
 type_name, values} plus bound when bound. Map keys follow the agent interface's _key. The refusals of
 to_json (a non-finite float or decimal, a UUID, a timedelta, a Smalltalk Set, MISSING, an atom that is
 no record and no List or Set) are checked, and so are depths beyond protoST's recursion bound."
Import from: 'protobase'.
Import from: '_check'.

"A record type with a declared name, as an application or a semantic type has."
PBObject subclass: #SemJsonThing.
SemJsonThing class >> typeName
  ^ 'acme.Thing'.
PBObjectSpace registerAtomClass: SemJsonThing.

"An entity version as the session answers one (the protocol PBSemanticJson reads: isPBEntityVersion,
 entity, record, isBound)."
Object subclass: #SemJsonVersion instanceVariableNames: 'entity record bound'.
SemJsonVersion class >> entity: aCell record: aRecord bound: aBoolean
  ^ self new setEntity: aCell record: aRecord bound: aBoolean.
SemJsonVersion >> setEntity: aCell record: aRecord bound: aBoolean
  entity := aCell. record := aRecord. bound := aBoolean.
SemJsonVersion >> isPBEntityVersion
  ^ true.
SemJsonVersion >> entity
  ^ entity.
SemJsonVersion >> record
  ^ record.
SemJsonVersion >> isBound
  ^ bound.

| c json text j d cell thing list set bound version deep deepText parsed report utc plus2 r q tree |
c := Check new.
json := (Import from: 'json') JSON.
text := [:data | | s | s := WriteStream on: String new. PBSemanticJson writeJson: data on: s. s contents].
j := [:v | text value: (PBSemanticJson toJson: v)].
d := [:assocs | | out | out := Dictionary new. assocs do: [:a | out at: a key put: a value]. out].
cell := PBMutableObject name: 'acme.Product#0123456789abcdef0123456789abcdef'.
thing := SemJsonThing withAll: { 'name' -> 'widget'. 'price' -> (Decimal fromString: '2.00') }.
utc := ZoneOffset microseconds: 0.
plus2 := ZoneOffset microseconds: 7200000000.

"=== scalars ==="
c that: 'nil' is: (j value: nil) equals: 'null'.
c that: 'true' is: (j value: true) equals: 'true'.
c that: 'false' is: (j value: false) equals: 'false'.
c that: 'an integer' is: (j value: 7) equals: '7'.
c that: 'a negative large integer' is: (j value: -123456789012345678901234567890) equals: '-123456789012345678901234567890'.
c that: 'an integer stays an integer' isTrue: (PBSemanticJson toJson: 1) isFloat not.
c that: 'a float stays a float' isTrue: (PBSemanticJson toJson: 1.0) isFloat.
c that: 'a float is written as Python repr' is: (j value: 1.0) equals: '1.0'.
c that: 'a large float' is: (j value: 1.0e100) equals: '1e+100'.
c that: 'a small float' is: (j value: 1.5e-7) equals: '1.5e-07'.
c that: 'a string' is: (j value: 'a "b"') equals: '"a \"b\""'.
c that: 'a string with a newline' is: (j value: (String with: $a with: Character lf)) equals: '"a\n"'.
c that: 'a non-finite float is refused' signals: PBValidationError containing: 'not finite'
  during: [PBSemanticJson toJson: 1.0e308 * 10.0].

"=== decimals: the text, exponent kept ==="
c that: 'decimal 2.00' is: (j value: (Decimal fromString: '2.00')) equals: '"2.00"'.
c that: 'decimal 2.00 is not 2' isTrue: (PBSemanticJson toJson: (Decimal fromString: '2.00')) ~= '2'.
c that: 'decimal 771.00' is: (PBSemanticJson toJson: (Decimal fromString: '771.00')) equals: '771.00'.
c that: 'decimal 1E+3' is: (PBSemanticJson toJson: (Decimal fromString: '1E+3')) equals: '1E+3'.
c that: 'decimal -0.0' is: (PBSemanticJson toJson: (Decimal fromString: '-0.0')) equals: '-0.0'.
c that: 'decimal 1E-7' is: (PBSemanticJson toJson: (Decimal fromString: '0.0000001')) equals: '1E-7'.
c that: 'a NaN decimal is refused' signals: PBValidationError containing: 'not finite'
  during: [PBSemanticJson toJson: (Decimal fromString: 'NaN')].
c that: 'an infinite decimal is refused' signals: PBValidationError containing: 'not finite'
  during: [PBSemanticJson toJson: (Decimal fromString: '-Infinity')].

"=== dates and times: ISO 8601 (isoformat) ==="
c that: 'a date' is: (j value: (CalendarDate year: 2026 month: 1 day: 2)) equals: '"2026-01-02"'.
c that: 'a date before year 1000' is: (PBSemanticJson toJson: (CalendarDate year: 33 month: 12 day: 31)) equals: '0033-12-31'.
c that: 'a time' is: (PBSemanticJson toJson: (TimeOfDay hour: 13 minute: 5 second: 9 microsecond: 0 fold: 0 zone: nil))
  equals: '13:05:09'.
c that: 'a time with microseconds' is: (PBSemanticJson toJson: (TimeOfDay hour: 13 minute: 5 second: 9 microsecond: 250 fold: 0 zone: nil))
  equals: '13:05:09.000250'.
c that: 'a time with an offset' is: (PBSemanticJson toJson: (TimeOfDay hour: 13 minute: 5 second: 9 microsecond: 0 fold: 0 zone: plus2))
  equals: '13:05:09+02:00'.
c that: 'a naive datetime' is: (PBSemanticJson toJson: (DateTime year: 2026 month: 6 day: 30 hour: 23 minute: 59 second: 1
    microsecond: 0 fold: 0 zone: nil)) equals: '2026-06-30T23:59:01'.
c that: 'a UTC datetime' is: (PBSemanticJson toJson: (DateTime year: 2026 month: 6 day: 30 hour: 0 minute: 0 second: 0
    microsecond: 5 fold: 0 zone: utc)) equals: '2026-06-30T00:00:00.000005+00:00'.
c that: 'a datetime in an IANA zone is refused (its offset needs a time-zone database)'
  signals: PBNotSupportedError during: [PBSemanticJson toJson:
    (DateTime utcFields: #(2026 1 1 0 0 0 0) zoneName: (ZoneName key: 'Europe/Paris'))].

"=== cells, bytes, absence ==="
c that: 'a cell' is: (PBSemanticJson toJson: cell) equals: (d value: { 'cell' -> cell name }).
c that: 'a cell, written' is: (j value: cell) equals: '{"cell":"acme.Product#0123456789abcdef0123456789abcdef"}'.
c that: 'bytes' is: (j value: (ByteArray withAll: #(1 2 255))) equals: '{"bytes":"AQL/"}'.
c that: 'empty bytes' is: (j value: ByteArray new) equals: '{"bytes":""}'.
c that: 'UNKNOWN' is: (j value: PBUnknown default) equals: '{"unknown":true}'.
c that: 'NO_VALUE' is: (j value: PBNoValue default) equals: '{"no_value":true}'.

"=== records and collections ==="
c that: 'a record of a declared type' is: (j value: thing) equals: '{"record":"acme.Thing"}'.
c that: 'a plain record' is: (j value: (PBObject withAll: { 'a' -> 1 })) equals: '{"record":"proto_db.core.dbobject.DBObject"}'.
list := (PBList new appendLast: 1) appendLast: 2.
set := ((PBSet new add: 'a') add: 'b') add: 'c'.
c that: 'a List' is: (PBSemanticJson toJson: list) equals: (d value: { 'collection' -> 'list'. 'count' -> 2 }).
c that: 'a Set' is: (PBSemanticJson toJson: set) equals: (d value: { 'collection' -> 'set'. 'count' -> 3 }).
c that: 'an empty List' is: (PBSemanticJson toJson: PBList new) equals: (d value: { 'collection' -> 'list'. 'count' -> 0 }).
c that: 'another atom (a Dictionary) has no JSON form' signals: PBValidationError containing: 'no JSON form'
  during: [PBSemanticJson toJson: PBDictionary new].

"=== the version-bound role (operations._bound, _flat) ==="
bound := PBFrozenDict withAssociations: { 'entity' -> cell. 'version' -> thing }.
c that: 'a version-bound role' is: (PBSemanticJson toJson: bound)
  equals: (d value: { 'entity' -> (d value: { 'cell' -> cell name }). 'version' -> (d value: { 'record' -> 'acme.Thing' }) }).
c that: 'a version-bound role held in a Dictionary' is: (PBSemanticJson toJson: (d value: { 'version' -> thing. 'entity' -> cell }))
  equals: (PBSemanticJson toJson: bound).
c that: 'a map with entity and version that is no bound role stays a map'
  is: (PBSemanticJson toJson: (PBFrozenDict withAssociations: { 'entity' -> 'x'. 'version' -> 3 }))
  equals: (d value: { 'entity' -> 'x'. 'version' -> 3 }).
c that: 'a third key makes it a map' is: (PBSemanticJson toJson: (PBFrozenDict withAssociations: { 'entity' -> cell. 'version' -> thing. 'x' -> 1 }))
  equals: (d value: { 'entity' -> (d value: { 'cell' -> cell name }). 'version' -> (d value: { 'record' -> 'acme.Thing' }). 'x' -> 1 }).

"=== the entity version of a session (the row form of a query without select) ==="
version := SemJsonVersion entity: cell
  record: (SemJsonThing withAll: { 'price' -> (Decimal fromString: '771.00'). 'maker' -> (PBMutableObject name: 'acme.Company#00').
    'sold' -> bound. 'parts' -> list. 'spec' -> (PBObject withAll: { 'x' -> 1 }). 'note' -> PBUnknown default. 'gone' -> nil })
  bound: false.
c that: 'an entity version' is: (PBSemanticJson toJson: version) equals: (d value: {
  'entity' -> (d value: { 'cell' -> cell name }).
  'type_name' -> 'acme.Thing'.
  'values' -> (d value: {
    'price' -> '771.00'.
    'maker' -> (d value: { 'cell' -> 'acme.Company#00' }).
    'sold' -> (PBSemanticJson toJson: bound).
    'parts' -> (d value: { 'collection' -> 'list'. 'count' -> 2 }).
    'spec' -> (d value: { 'record' -> 'proto_db.core.dbobject.DBObject' }).
    'note' -> (d value: { 'unknown' -> true }).
    'gone' -> nil }) }).
c that: 'an unbound entity version has no bound key' isTrue: ((PBSemanticJson toJson: version) includesKey: 'bound') not.
c that: 'a bound entity version' is: ((PBSemanticJson toJson: (SemJsonVersion entity: cell record: thing bound: true)) at: 'bound')
  equals: true.
c that: 'a relationship atom has a null entity' is: (json parse: (j value: (SemJsonVersion entity: nil record: (PBObject withAll: #()) bound: false)))
  equals: (d value: { 'entity' -> nil. 'type_name' -> 'proto_db.core.dbobject.DBObject'. 'values' -> Dictionary new }).
c that: 'entity versions inside an answer' is: (PBSemanticJson toJson: (d value: { 'rows' -> { version. version } }))
  equals: (d value: { 'rows' -> { PBSemanticJson toJson: version. PBSemanticJson toJson: version } }).

"=== containers and keys (operations._key) ==="
c that: 'an Array' is: (j value: { 1. 'a'. nil }) equals: '[1,"a",null]'.
c that: 'an OrderedCollection' is: (j value: (OrderedCollection with: 1 with: 2.5)) equals: '[1,2.5]'.
c that: 'a PBFrozenList and a PBTuple' is: (j value: { PBFrozenList withAll: #(1). PBTuple withAll: #(2 3) }) equals: '[[1],[2,3]]'.
c that: 'an empty map' is: (j value: Dictionary new) equals: '{}'.
c that: 'a map of PBFrozenDict' is: (j value: (PBFrozenDict withAssociations: { 'k' -> (Decimal fromString: '1.5') })) equals: '{"k":"1.5"}'.
c that: 'an integer key' is: (j value: (PBFrozenDict withAssociations: { 1 -> 'a' })) equals: '{"1":"a"}'.
c that: 'a nil key' is: (j value: (PBFrozenDict withAssociations: { nil -> 'a' })) equals: '{"None":"a"}'.
c that: 'a boolean key' is: (j value: (PBFrozenDict withAssociations: { true -> 'a' })) equals: '{"True":"a"}'.
c that: 'a float key' is: (j value: (PBFrozenDict withAssociations: { 0.5 -> 'a' })) equals: '{"0.5":"a"}'.
c that: 'a decimal key' is: (j value: (PBFrozenDict withAssociations: { (Decimal fromString: '2.00') -> 'a' })) equals: '{"2.00":"a"}'.
c that: 'a cell key' is: (j value: (PBFrozenDict withAssociations: { cell -> 'a' })) equals: '{"' , cell name , '":"a"}'.
c that: 'a date key' is: (j value: (PBFrozenDict withAssociations: { (CalendarDate year: 2026 month: 1 day: 2) -> 'a' }))
  equals: '{"2026-01-02":"a"}'.
c that: 'a record key is its summary as JSON text' is: (j value: (PBFrozenDict withAssociations: { thing -> 'a' }))
  equals: '{"{\"record\": \"acme.Thing\"}":"a"}'.

"=== what to_json refuses ==="
c that: 'a UUID' signals: PBValidationError containing: 'no JSON form' during: [PBSemanticJson toJson: UUID new].
c that: 'a timedelta' signals: PBValidationError containing: 'no JSON form'
  during: [PBSemanticJson toJson: (TimeSpan microseconds: 5)].
c that: 'a Smalltalk Set' signals: PBValidationError containing: 'no JSON form' during: [PBSemanticJson toJson: (Set with: 1)].
c that: 'MISSING' signals: PBValidationError containing: 'no JSON form' during: [PBSemanticJson toJson: PBMissing default].
c that: 'a refused value inside a list' signals: PBValidationError containing: 'no JSON form'
  during: [PBSemanticJson toJson: { 1. { PBMissing default } }].

"=== writeJson:on: writes JSON-ready data only ==="
c that: 'writeJson: refuses a decimal not converted' signals: PBValidationError
  during: [text value: (Decimal fromString: '1')].
c that: 'writeJson: refuses a non-string key' signals: PBValidationError during: [text value: (d value: { 1 -> 2 })].
c that: 'writeJson: refuses a non-finite float' signals: PBValidationError during: [text value: { 1.0e308 * 10.0 }].
parsed := json parse: (j value: version).
c that: 'written text parses back to the data' is: parsed equals: (PBSemanticJson toJson: version).
c that: 'an integer parses back as an integer' isTrue: (((json parse: (j value: (d value: { 'n' -> 3 }))) at: 'n') isFloat not).

"=== fromJson:kind: (plan Task 18, decision P3-34): rc6's from_json, and the recorders' argument forms ==="
q := [:data | PBSemanticJson fromJson: data kind: 'query'].
r := [:data | PBSemanticJson fromJson: data kind: 'record'].
c that: 'a typed decimal reads as a Decimal that keeps its exponent' is: ((q value: (d value: { 'decimal' -> '771.00' })) printString) equals: '771.00'.
c that: 'and is a Decimal' isTrue: ((q value: (d value: { 'decimal' -> '2.5' })) isKindOf: Decimal).
c that: 'a typed decimal round-trips through toJson:' is: (PBSemanticJson toJson: (q value: (d value: { 'decimal' -> '1E+3' }))) equals: '1E+3'.
c that: 'a typed date reads as a CalendarDate' is: (q value: (d value: { 'date' -> '2026-06-01' })) equals: (CalendarDate year: 2026 month: 6 day: 1).
c that: 'a typed time reads as a TimeOfDay and writes back' is: (PBSemanticJson toJson: (q value: (d value: { 'time' -> '13:05:09.000250' }))) equals: '13:05:09.000250'.
c that: 'a naive typed datetime writes back as given' is: (PBSemanticJson toJson: (q value: (d value: { 'datetime' -> '2026-06-30T23:59:01' }))) equals: '2026-06-30T23:59:01'.
c that: 'a typed datetime with an offset keeps it' is: (PBSemanticJson toJson: (q value: (d value: { 'datetime' -> '2026-01-02T13:05:09+02:00' }))) equals: '2026-01-02T13:05:09+02:00'.
c that: 'typed bytes read as a ByteArray' is: (q value: (d value: { 'bytes' -> 'AAH/' })) equals: #[0 1 255].
c that: 'a typed cell reads as the identity handle' is: (q value: (d value: { 'cell' -> 'acme.sales.Order#00ff' })) name equals: 'acme.sales.Order#00ff'.
c that: 'and is a PBMutableObject' isTrue: ((q value: (d value: { 'cell' -> 'x#1' })) isKindOf: PBMutableObject).
tree := q value: (json parse: '{"from": ["via", ["cell", "acme.core.Company#1"], "products"], "where": ["==", ["attr", "price"], ["const", {"decimal": "10"}]], "limit": 1}').
c that: 'a query tree reads item by item: its constants typed, its lists Arrays, its objects maps' is: { ((tree at: 'where') at: 3) last printString. (((tree at: 'from') at: 2) isKindOf: Array). tree at: 'limit'. (tree isKindOf: Dictionary) } equals: { '10'. true. 1. true }.
c that: 'an object of two keys is an object' is: ((q value: (d value: { 'decimal' -> '1'. 'date' -> '2026-01-01' })) at: 'decimal') equals: '1'.
c that: 'an object of one key that names no typed form is an object' is: ((q value: (d value: { 'other' -> '1' })) at: 'other') equals: '1'.
c that: 'rc6''s from_json reads no unknown form: {unknown: true} stays an object' is: ((q value: (d value: { 'unknown' -> true })) at: 'unknown') equals: true.
c that: 'the recorders'' forms read {unknown: true} as UNKNOWN' is: (r value: (d value: { 'unknown' -> true })) equals: PBUnknown default.
c that: 'and {no_value: true} as NO_VALUE' is: (r value: (d value: { 'no_value' -> true })) equals: PBNoValue default.
c that: 'and the typed forms of rc6 alike' is: (r value: (d value: { 'date' -> '2026-06-01' })) equals: (CalendarDate year: 2026 month: 6 day: 1).
c that: 'scalars are themselves' is: { q value: 3. q value: 'x'. q value: nil. q value: true. q value: 1.5 } equals: { 3. 'x'. nil. true. 1.5 }.
c that: 'a typed value that holds no string is refused with rc6''s text' signals: PBValidationError containing: 'A typed value {''decimal'': text} holds a string, not 3' during: [q value: (d value: { 'decimal' -> 3 })].
c that: 'a malformed date is refused with rc6''s text' signals: PBValidationError containing: '''2026-13-01'' is not a date' during: [q value: (d value: { 'date' -> '2026-13-01' })].
c that: 'a malformed decimal is refused' signals: PBValidationError containing: '''ten'' is not a decimal' during: [q value: (d value: { 'decimal' -> 'ten' })].
c that: 'malformed base64 is refused' signals: PBValidationError containing: '''A*'' is not a bytes' during: [q value: (d value: { 'bytes' -> 'A*' })].
c that: 'a kind that is neither query nor record is refused' signals: PBValidationError containing: 'fromJson:kind:' during: [PBSemanticJson fromJson: 1 kind: 'other'].

"=== depth beyond protoST's recursion bound (about 1,000 levels) ==="
deep := 7.
2000 timesRepeat: [deep := { deep }].
deepText := j value: deep.
c that: 'a value 2000 levels deep converts and writes' is: deepText size equals: 4001.
c that: 'its text' isTrue: ((deepText copyFrom: 1 to: 3) = '[[[' and: [(deepText copyFrom: 2000 to: 2002) = '[7]']).

report := c report.
report = 'failed'
  ifTrue: [report displayNl]
  ifFalse: [('semantic json ok (' , (report copyFrom: 4 to: report size) , ' checks)') displayNl].
