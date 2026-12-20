"EXPECT: rc6 method answers ok (74 cases)"
"The method-answer vectors of phase 2 (Task 11, fix rounds 1 and 2; decision P2-22): proto_db v2.0.0rc6's answers of the
 tutorial's module methods, recorded from Python by tests/interop/py_rc6_method_answer_vectors.py (whose docstring
 states the case format) and vendored by tests/conformance/fetch_method_answer_vectors.sh with its pinned SHA-256:
 vectors-method-answers/cases.json is checked against cases.sha256 and the pinned digest first.

 For each case a record is built in memory (PBObject withAll:parents:, parented by erp.Opportunity, its attributes
 None, Booleans, Integers, Strings, Decimals or Floats), read through a snapshot whose version lists the case's
 modules, and the method is called through the view (label, move_to:): the answer (a String) or the refusal (its
 class in proto_db's name and its text) must equal the vector's exactly. The modules are the shipped files
 src/protobase/modules/erp_model.st and erp_labels.st (the image's directory). Nothing in phase 2 writes
 __currentModules, so the snapshot is built by its private initialiser over an in-memory PBDatabaseRoot, as
 tests/unit/object_view.st does; view: is the public method under test. Covered: erp_labels' label, erp_model's
 intent move_to refused off a semantic session. Not covered: erp_crm's label (it reads a Computed, phase 3).

 A pyStr case (call pyStr) holds one value in proto_db's notation (PBNotation build: turns it back into the value
 protoBaseST decodes) and Python's str() of it: PBCodec pyStr: must answer the same text, for every leaf kind the
 codec decodes and for a list, a tuple and a map."
Import from: 'protobase'.
Import from: '_vectors'.
Import from: 'protobase/modules/erp_labels'.

| pinned bytes listed cases t modules roots snapshots tmp space db failures valueOf errorOf answerOf |
pinned := '6556547e0725ccf71c20aec88ec078efcdf4a2fc2b71adfb8b2bfc12629edf83'.
bytes := 'vectors-method-answers/cases.json' asFileReference binaryContents.
listed := 'vectors-method-answers/cases.sha256' asFileReference contents copyFrom: 1 to: 64.
(bytes sha256 hex asLowercase = listed and: [listed = pinned]) ifFalse: [
  Error signal: 'vectors-method-answers/cases.json does not match cases.sha256 and the pinned digest ' , pinned].
cases := Vectors json parse: 'vectors-method-answers/cases.json' asFileReference contents.

t := [:items | PBTuple withAll: items].
modules := [:pairs | PBModuleList _unsavedWithState: (PBFrozenDict withAssociations: { 'modules' -> (t value: pairs) })].
roots := [:list | PBDictionary new setAt: '__currentModules' value: (modules value: list)].
failures := OrderedCollection new.

"A value from the recorder's form."
valueOf := [:v |
  (v includesKey: 'none') ifTrue: [nil] ifFalse: [
  (v includesKey: 'bool') ifTrue: [v at: 'bool'] ifFalse: [
  (v includesKey: 'int') ifTrue: [(v at: 'int') asInteger] ifFalse: [
  (v includesKey: 'str') ifTrue: [v at: 'str'] ifFalse: [
  (v includesKey: 'dec') ifTrue: [Decimal fromString: (v at: 'dec')] ifFalse: [
  (v includesKey: 'float') ifTrue: [(v at: 'float') asNumber asFloat] ifFalse: [
  Error signal: 'no value form: ' , v printString]]]]]]].
errorOf := [:e |
  Dictionary new
    at: 'error' put: ((e isKindOf: PBValidationError) ifTrue: ['ProtoValidationError'] ifFalse: [
      (e isKindOf: PBCorruptionError) ifTrue: ['ProtoCorruptionError'] ifFalse: [
      (e isKindOf: PBNotSupportedError) ifTrue: ['ProtoNotSupportedError'] ifFalse: [
      (e isKindOf: PBUserError) ifTrue: ['ProtoUserError'] ifFalse: [e class name asString]]]]);
    at: 'text' put: e messageText;
    yourself].

tmp := FileSystem temp / ('pbst-rc6-method-answers-' , Smalltalk pid printString).
tmp deleteAll.
tmp ensureCreateDirectory.
[space := PBObjectSpace storage: (PBFileStorage path: tmp pathString).
  db := space newDatabase: 'db'.
  snapshots := Dictionary new.
  "The answer of a case's call through the view of its record."
  answerOf := [:case |
    | snap record view call |
    snap := snapshots at: (case at: 'list') printString ifAbsentPut: [
      PBSnapshot basicNew
        _setRoot: (PBDatabaseRoot
          objects: (roots value: ((case at: 'list') asArray collect: [:name | t value: { name. t value: #() }]))
          mutables: PBDictionary new version: 1 committedAt: db history first committedAt origin: nil previous: nil)
        database: db].
    record := PBObject
      withAll: ((case at: 'attrs') collect: [:pair | (pair at: 1) -> (valueOf value: (pair at: 2))]) asArray
      parents: #('erp.Opportunity').
    view := snap view: record.
    call := (case at: 'call') asArray.
    [| answer |
      answer := call size = 1
        ifTrue: [view perform: (call at: 1) asSymbol]
        ifFalse: [view perform: ((call at: 1) , ':') asSymbol with: (call at: 2)].
      Dictionary new at: 'str' put: answer; yourself]
      on: Error do: [:e | e return: (errorOf value: e)]].
  cases do: [:case |
    | actual wanted |
    actual := ((case at: 'call') asArray = #('pyStr'))
      ifTrue: [Dictionary new at: 'str' put: (PBCodec pyStr: (PBNotation build: (case at: 'value'))); yourself]
      ifFalse: [answerOf value: case].
    wanted := case at: 'answer'.
    actual = wanted ifFalse: [
      failures add: (case at: 'id') , ': ' , actual printString , ', the vector says ' , wanted printString]]]
  ensure: [space isNil ifFalse: [space close]. tmp deleteAll].

failures isEmpty ifFalse: [
  failures do: [:each | each displayNl].
  Error signal: failures size printString , ' method answers differ from rc6'].
('rc6 method answers ok (' , cases size printString , ' cases)') displayNl.
