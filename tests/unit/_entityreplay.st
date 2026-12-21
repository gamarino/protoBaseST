"-- _entityreplay.st: the replay of the entity reads rc6's own tests made (plan phase 3, Tasks 12a, 12b and 13) --

The protoBaseST half of ../interop/_rc6_entity_reads.sh, shared by entity_read_fields.st (the set fields) and
entity_read_roles.st (the set roles); never run as a test on its own (the runner skips files starting with '_').

  EntityReadReplay in: aDirectory
      a replay of the recording ../interop/_rc6_entity_reads.sh record wrote into aDirectory (requests.jsonl)
  aReplay requests
      the recorded reads, one Dictionary each (fn, space, database, ref, and cell, steps, name or role, or
      type_name)
  aReplay snapshotOf: aRequest
      the snapshot of the request's database at its ref (each space opened once, closed by close)
  aReplay sessionOf: aRequest
      that snapshot's semantic session, opened at the request's valid_at when it has one (validAt:, plan Task 13:
      {'date': ISO text} a CalendarDate, {'datetime': ISO text} a naive DateTime)
  aReplay readerOf: aRequest
      the entity reader of that session (PBEntityReader on:)
  aReplay versionOf: aRequest reader: aReader
      the version the request's path designates: the cell's version (versionAt:), then each step, [role, index],
      navigated (navigate:from:), the index-th member (0-based, in traversal order) of a many end, or the version
      a one end answers (index null)
  aReplay membersOf: aRequest reader: aReader
      the members the request's path designates, its last step a many end navigated (Task 13's size, includes and
      collection_count)
  aReplay answerOf: aRequest
      the read (fn attribute, navigate, notes, notes_usage; and, plan Task 13, lineage (lineageOf: of the cell, or of
      its version when version is true), size, includes (of the version item's path designates), collection_count
      (the count of the members' stored collection, nil while there is none) and valid_at (the session's validAt)),
      answered as compare_semantic.py reads it: {answer: PBSemanticJson toJson: of the answer} or
      {refusal: {class, text}} (a class that is not a PBDBError is written 'HARNESS: <class>', so that it differs)
  aReplay writeActual
      writes actual.jsonl, one answer per request, through PBSemanticJson writeJson:on:; answers the count
  aReplay close
      closes the spaces it opened"

Import from: 'protobase'.

Object subclass: #EntityReadReplay instanceVariableNames: 'tree spaces json'.

EntityReadReplay class >> in: aDirectory
  ^ self basicNew _setTree: aDirectory.

EntityReadReplay >> _setTree: aDirectory
  tree := aDirectory.
  spaces := Dictionary new.
  json := (Import from: 'json') JSON.
  ^ self.

EntityReadReplay >> lines: aName
  ^ ((FileReference path: tree , '/' , aName) contents lines reject: [:l | l isEmpty]) collect: [:l | json parse: l].

EntityReadReplay >> requests
  ^ self lines: 'requests.jsonl'.

EntityReadReplay >> snapshotOf: aRequest
  | space |
  space := spaces at: (aRequest at: 'space')
    ifAbsent: [spaces at: (aRequest at: 'space') put: (PBObjectSpace storage: (PBFileStorage path: (aRequest at: 'space')))].
  ^ (space openDatabase: (aRequest at: 'database')) snapshotAt: (aRequest at: 'ref').

EntityReadReplay >> sessionOf: aRequest
  | session instant |
  session := (self snapshotOf: aRequest) semanticSession.
  instant := aRequest at: 'valid_at' ifAbsent: [nil].
  instant isNil ifTrue: [^ session].
  ^ session validAt: (self class instantOf: instant).

"{'date': 'YYYY-MM-DD'} as a CalendarDate, {'datetime': 'YYYY-MM-DDTHH:MM:SS[.ffffff]'} as a naive DateTime (the
 forms py_rc6_entity_reads.py writes of a session's valid_at)."
EntityReadReplay class >> instantOf: aForm
  | text date |
  (aForm includesKey: 'date') ifTrue: [^ self dateOf: (aForm at: 'date')].
  text := aForm at: 'datetime'.
  date := self dateOf: (text copyFrom: 1 to: 10).
  ^ DateTime year: date year month: date month day: date day
    hour: (text copyFrom: 12 to: 13) asNumber minute: (text copyFrom: 15 to: 16) asNumber
    second: (text copyFrom: 18 to: 19) asNumber
    microsecond: (text size > 19 ifTrue: [(text copyFrom: 21 to: text size) asNumber] ifFalse: [0])
    fold: 0 zone: nil.

EntityReadReplay class >> dateOf: aText
  ^ CalendarDate year: (aText copyFrom: 1 to: 4) asNumber month: (aText copyFrom: 6 to: 7) asNumber
    day: (aText copyFrom: 9 to: 10) asNumber.

EntityReadReplay >> readerOf: aRequest
  ^ PBEntityReader on: (self sessionOf: aRequest).

EntityReadReplay >> membersOf: aRequest reader: aReader
  | steps found |
  steps := aRequest at: 'steps'.
  found := aReader versionAt: (aRequest at: 'cell').
  steps doWithIndex: [:step :i |
    | next |
    next := aReader navigate: (step at: 1) from: found.
    found := (i = steps size or: [(step at: 2) isNil]) ifTrue: [next] ifFalse: [next asArray at: (step at: 2) + 1]].
  ^ found.

EntityReadReplay >> versionOf: aRequest reader: aReader
  | current |
  current := aReader versionAt: (aRequest at: 'cell').
  (aRequest at: 'steps' ifAbsent: [#()]) do: [:step |
    | found |
    found := aReader navigate: (step at: 1) from: current.
    current := (step at: 2) isNil ifTrue: [found] ifFalse: [found asArray at: (step at: 2) + 1]].
  ^ current.

EntityReadReplay >> answerOf: aRequest
  ^ [| reader fn |
      reader := self readerOf: aRequest.
      fn := aRequest at: 'fn'.
      Dictionary new at: 'answer' put: (PBSemanticJson toJson: (
        fn = 'attribute'
          ifTrue: [reader attribute: (aRequest at: 'name') of: (self versionOf: aRequest reader: reader)]
          ifFalse: [fn = 'navigate'
            ifTrue: [reader navigate: (aRequest at: 'role') from: (self versionOf: aRequest reader: reader)]
            ifFalse: [fn = 'notes'
              ifTrue: [reader notes: (PBMutableObject name: (aRequest at: 'cell'))]
              ifFalse: [fn = 'notes_usage'
                ifTrue: [reader notesUsage: (aRequest at: 'type_name')]
                ifFalse: [self _task13: fn request: aRequest reader: reader]]]])); yourself]
    on: Error do: [:e |
      e return: (Dictionary new
        at: 'refusal' put: (Dictionary new
          at: 'class' put: ((e isKindOf: PBDBError) ifTrue: [e class name asString] ifFalse: ['HARNESS: ' , e class name asString]);
          at: 'text' put: e messageText;
          yourself);
        yourself)].

"The reads of plan Task 13: lineage, size, includes, collection_count and valid_at."
EntityReadReplay >> _task13: aFn request: aRequest reader: aReader
  | members |
  aFn = 'lineage' ifTrue: [
    ^ aReader session lineageOf: ((aRequest at: 'version' ifAbsent: [false]) == true
      ifTrue: [aReader versionAt: (aRequest at: 'cell')]
      ifFalse: [PBMutableObject name: (aRequest at: 'cell')])].
  aFn = 'valid_at' ifTrue: [^ aReader session validAt].
  members := self membersOf: aRequest reader: aReader.
  aFn = 'size' ifTrue: [^ members size].
  aFn = 'includes' ifTrue: [^ members includes: (self versionOf: (aRequest at: 'item') reader: aReader)].
  aFn = 'collection_count' ifTrue: [^ members collection isNil ifTrue: [nil] ifFalse: [members collection count]].
  ^ PBUnexpectedError signal: '_entityreplay.st: no replay of the read ' , aFn printString.

EntityReadReplay >> writeActual
  | actual requests |
  requests := self requests.
  actual := WriteStream on: String new.
  requests do: [:request |
    PBSemanticJson writeJson: (self answerOf: request) on: actual.
    actual nextPutAll: (String with: Character lf)].
  (FileReference path: tree , '/actual.jsonl') contents: actual contents.
  ^ actual contents lines size.

EntityReadReplay >> close
  spaces do: [:each | each close].
