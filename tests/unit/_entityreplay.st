"-- _entityreplay.st: the replay of the entity reads rc6's own tests made (plan phase 3, Tasks 12a and 12b) --

The protoBaseST half of ../interop/_rc6_entity_reads.sh, shared by entity_read_fields.st (the set fields) and
entity_read_roles.st (the set roles); never run as a test on its own (the runner skips files starting with '_').

  EntityReadReplay in: aDirectory
      a replay of the recording ../interop/_rc6_entity_reads.sh record wrote into aDirectory (requests.jsonl)
  aReplay requests
      the recorded reads, one Dictionary each (fn, space, database, ref, and cell, steps, name or role, or
      type_name)
  aReplay snapshotOf: aRequest
      the snapshot of the request's database at its ref (each space opened once, closed by close)
  aReplay readerOf: aRequest
      the entity reader of that snapshot's semantic session (PBEntityReader on:)
  aReplay versionOf: aRequest reader: aReader
      the version the request's path designates: the cell's version (versionAt:), then each step, [role, index],
      navigated (navigate:from:), the index-th member (0-based, in traversal order) of a many end, or the version
      a one end answers (index null)
  aReplay answerOf: aRequest
      the read, answered as compare_semantic.py reads it: {answer: PBSemanticJson toJson: of the answer} or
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

EntityReadReplay >> readerOf: aRequest
  ^ PBEntityReader on: (self snapshotOf: aRequest) semanticSession.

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
              ifFalse: [reader notesUsage: (aRequest at: 'type_name')]]])); yourself]
    on: Error do: [:e |
      e return: (Dictionary new
        at: 'refusal' put: (Dictionary new
          at: 'class' put: ((e isKindOf: PBDBError) ifTrue: [e class name asString] ifFalse: ['HARNESS: ' , e class name asString]);
          at: 'text' put: e messageText;
          yourself);
        yourself)].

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
