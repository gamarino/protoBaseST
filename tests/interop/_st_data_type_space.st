"protoBaseST's side of st_data_type_to_py.sh (phase 5, Task 14; decision D110): protoBaseST proposes, accepts and fills
 data types in a new space, and prints what it reads of them.

 Usage: protost _st_data_type_space.st <space>

 The database 'dt' (ew_base installed, tests/fixtures/modules/entity_fixtures.st; rc6's module is
 tests/interop/rc6_entity_modules/ew_base.py) receives, each in a transaction attributed to 'ann':
   - the data types ew.Visit (minutes, an int, required; note, a str; a meaning), ew.LongVisit (a data subtype of
     ew.Visit with reason, a str) and ew.Kiosk (a data subtype of the code type ew.Shop), proposed then accepted;
   - a region and a shop of code types; a visit of 10 minutes, a visit of 90 minutes with a note, reclassified as a
     LongVisit and given a reason; a kiosk.
 Then it prints three lines:
   args: <the arguments of py_rc6_data_type_read.py after SPACE: dt, each type with the fields read, each cell>
   st: <one JSON object: what the same reads answer here, in py_rc6_data_type_read.py's shape, every row an object>
   st data type space ok"
Import from: 'protobase'.
Import from: 'entity_fixtures'.

| dir space db ann reads cells json out session rows types described |
dir := Smalltalk arguments at: 1.
ann := PBAttribution agent: 'ann'.
reads := { 'ew.Visit' -> #('minutes' 'note'). 'ew.LongVisit' -> #('minutes' 'reason'). 'ew.Kiosk' -> #('name' 'city') }.
"Python's json.dumps of a value read here (sort_keys, its separators): a map by its sorted keys, a sequence by its
 members, nil, a Boolean, an Integer or a String as they are, anything else as its printString."
json := nil.
json := [:v |
  v isNil ifTrue: ['null'] ifFalse: [
  v == true ifTrue: ['true'] ifFalse: [
  v == false ifTrue: ['false'] ifFalse: [
  v isInteger ifTrue: [v printString] ifFalse: [
  (v isString or: [v isSymbol]) ifTrue: ['"' , ((v asString copyReplaceAll: '\' with: '\\') copyReplaceAll: '"' with: '\"') , '"']
  ifFalse: [
  (v isClassObject not and: [(v isKindOf: PBItemMap) or: [(v isKindOf: PBFrozenDict) or: [v isKindOf: Dictionary]]])
    ifTrue: ['{' , (', ' join: ((PBItemMap keysOf: v) asArray asSortedCollection asArray
      collect: [:k | (json value: k) , ': ' , (json value: (v at: k))])) , '}']
    ifFalse: [
      (v isClassObject not and: [(v isKindOf: Array) or: [(v isKindOf: OrderedCollection) or: [v isKindOf: _PBSequence]]])
        ifTrue: ['[' , (', ' join: (v asArray collect: [:e | json value: e])) , ']']
        ifFalse: [json value: v printString]]]]]]]].

space := PBObjectSpace storage: (PBFileStorage path: dir).
[db := space newDatabase: 'dt'.
 db run: [:t | t installModule: 'ew_base'].
 db run: [:t | | s |
   s := t semanticSession.
   s accept: (s proposeType: 'ew.Visit' supertypes: #()
     elements: { PBFieldDescriptor named: 'minutes' type: 'int' with: { 'required' -> true }.
       PBFieldDescriptor named: 'note' type: 'str' }
     entity: { 'meaning' -> 'A visit to a shop' })] attributedTo: ann.
 db run: [:t | | s |
   s := t semanticSession.
   s accept: (s proposeType: 'ew.LongVisit' supertypes: #('ew.Visit')
     elements: { PBFieldDescriptor named: 'reason' type: 'str' } entity: nil).
   s accept: (s proposeType: 'ew.Kiosk' supertypes: #('ew.Shop') elements: #() entity: nil)] attributedTo: ann.
 cells := db run: [:t | | s region v1 v2 k1 |
   s := t semanticSession.
   region := s create: 'ew.Region' with: { 'name' -> 'North' }.
   s create: 'ew.Shop' with: { 'name' -> 'Main'. 'region' -> region }.
   v1 := s create: 'ew.Visit' with: { 'minutes' -> 10 }.
   v2 := s create: 'ew.Visit' with: { 'minutes' -> 90. 'note' -> 'long' }.
   k1 := s create: 'ew.Kiosk' with: { 'name' -> 'Corner'. 'city' -> 'Lyon'. 'region' -> region }.
   { v1 entity name. v2 entity name. k1 entity name }] attributedTo: ann.
 db run: [:t | | s |
   s := t semanticSession.
   s reclassify: (PBMutableObject name: (cells at: 2)) as: 'ew.LongVisit'.
   s update: (PBMutableObject name: (cells at: 2)) with: { 'reason' -> 'audit' }] attributedTo: ann.
 session := (db snapshotAt: db history first) semanticSession.
 rows := Dictionary new.
 described := Dictionary new.
 reads do: [:read | | d |
   rows at: read key put: ((session query: (PBItemMap new at: 'from' put: { 'extent'. read key };
     at: 'select' put: read value; yourself)) at: 'rows') asArray.
   d := session describe: read key.
   described at: read key put: (Dictionary new
     at: 'supertypes' put: ((d at: 'supertypes' ifAbsent: [#()]) ifNil: [#()]) asArray;
     at: 'provenance' put: (((d at: 'provenance' ifAbsent: [#()]) ifNil: [#()]) asArray collect: [:p |
       (PBStatements isStatementId: p) ifTrue: ['<stmt>'] ifFalse: [p]]);
     at: 'meaning' put: (d at: 'meaning' ifAbsent: [nil]);
     yourself)].
 types := Dictionary new.
 cells do: [:cell | types at: cell put: (session typeOf: (PBMutableObject name: cell)) name].
 out := WriteStream on: String new.
 out nextPutAll: 'args: dt'.
 reads do: [:read | out nextPutAll: ' '; nextPutAll: read key; nextPut: $:; nextPutAll: (',' join: read value)].
 cells do: [:cell | out nextPutAll: ' @'; nextPutAll: cell].
 out contents displayNl.
 ('st: ' , (json value: (Dictionary new at: 'rows' put: rows; at: 'types' put: types; at: 'describe' put: described;
   yourself))) displayNl]
  ensure: [space close].
'st data type space ok' displayNl.
