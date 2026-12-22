"-- _entityreplay.st: the replay of the entity reads rc6's own tests made (plan phase 3, Tasks 12a to 14b) --

The protoBaseST half of ../interop/_rc6_entity_reads.sh, shared by entity_read_fields.st (the set fields),
entity_read_roles.st (the sets roles and lineage), semantic_query_shape.st (the set query, plan Task 14a) and
semantic_query_aggregate.st (the sets aggregate and starting, plan Task 14b); never run as a test on its own (the
runner skips files starting with '_').

  EntityReadReplay in: aDirectory
      a replay of the recording ../interop/_rc6_entity_reads.sh record wrote into aDirectory (requests.jsonl)
  aReplay requests
      the recorded reads, one Dictionary each (fn, space, database, ref, and cell, steps, name or role, or
      type_name)
  aReplay snapshotOf: aRequest
      the snapshot of the request's database at its ref (each space opened once, closed by close; one snapshot per
      space, database and ref, shared by the requests at that version)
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
      {refusal: {class, text}} (a class that is not a PBDBError is written 'HARNESS: <class>', so that it differs);
      and, plan Task 14a, query (the session's query:members: of the request's tree, in the corpus recorder's typed
      forms, Rc6TypedArgs), check_query (PBSemanticQueryEngine check: of the tree, answering nil) and to_planner
      (PBExpressionEvaluator toPlanner:defaults: of the ast, answered as its describe, nil for none), the last two
      with no space; and, plan Task 14b, get (the version of the cell, versionAt:)
  aReplay writeActual
      writes actual.jsonl, one answer per request, through PBSemanticJson writeJson:on:; answers the count
  aReplay close
      closes the spaces it opened"

Import from: 'protobase'.
Import from: '../conformance/_rc6_typed_args'.

Object subclass: #EntityReadReplay instanceVariableNames: 'tree spaces snapshots json'.

EntityReadReplay class >> in: aDirectory
  ^ self basicNew _setTree: aDirectory.

EntityReadReplay >> _setTree: aDirectory
  tree := aDirectory.
  spaces := Dictionary new.
  snapshots := Dictionary new.
  json := (Import from: 'json') JSON.
  ^ self.

"The directory of the recording."
EntityReadReplay >> tree
  ^ tree.

EntityReadReplay >> lines: aName
  "subStrings: and not lines: String >> lines is quadratic in the length of the text on protoST 0.17 (a 360 KB
   recording took longer than the 600 s cap), subStrings: is linear. A JSONL line holds no raw line feed."
  ^ ((FileReference path: tree , '/' , aName) contents subStrings: (String with: Character lf)) collect: [:l | json parse: l].

EntityReadReplay >> requests
  ^ self lines: 'requests.jsonl'.

"One snapshot per space, database and ref: a snapshot is immutable, so the requests at one version share it (and
 the registry it builds once, P2-17), while each read still opens a session of its own (sessionOf:)."
EntityReadReplay >> snapshotOf: aRequest
  | space key |
  key := { aRequest at: 'space'. aRequest at: 'database'. aRequest at: 'ref' }.
  ^ snapshots at: key ifAbsent: [
    space := spaces at: (aRequest at: 'space')
      ifAbsent: [spaces at: (aRequest at: 'space') put: (PBObjectSpace storage: (PBFileStorage path: (aRequest at: 'space')))].
    snapshots at: key put: ((space openDatabase: (aRequest at: 'database')) snapshotAt: (aRequest at: 'ref'))].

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
      fn := aRequest at: 'fn'.
      (fn beginsWith: 'agent_') ifTrue: [^ self agentAnswerOf: aRequest].
      reader := (#('check_query' 'to_planner') includes: fn) ifTrue: [nil] ifFalse: [self readerOf: aRequest].
      Dictionary new at: 'answer' put: (PBSemanticJson toJson: (
        fn = 'get'
          ifTrue: [self versionOf: aRequest reader: reader]
          ifFalse: [fn = 'attribute'
          ifTrue: [reader attribute: (aRequest at: 'name') of: (self versionOf: aRequest reader: reader)]
          ifFalse: [fn = 'navigate'
            ifTrue: [reader navigate: (aRequest at: 'role') from: (self versionOf: aRequest reader: reader)]
            ifFalse: [fn = 'notes'
              ifTrue: [reader notes: (PBMutableObject name: (aRequest at: 'cell'))]
              ifFalse: [fn = 'notes_usage'
                ifTrue: [reader notesUsage: (aRequest at: 'type_name')]
                ifFalse: [self _task13: fn request: aRequest reader: reader]]]]])); yourself]
    on: Error do: [:e |
      e return: (Dictionary new
        at: 'refusal' put: (Dictionary new
          at: 'class' put: ((e isKindOf: PBDBError) ifTrue: [e class name asString] ifFalse: ['HARNESS: ' , e class name asString]);
          at: 'text' put: e messageText;
          yourself);
        yourself)].

"The reads of plan Task 13: lineage, size, includes, collection_count and valid_at; those of plan Task 14a;
 diagnose (rc6's diagnostics.diagnose over the session, plan Task 15); and the session's describe with qualifiers
 (the set agent, final fix wave, finding L230)."
EntityReadReplay >> _task13: aFn request: aRequest reader: aReader
  | members planned |
  aFn = 'query' ifTrue: [
    ^ aReader session query: (Rc6TypedArgs decode: (aRequest at: 'tree')) members: (aRequest at: 'members') == true].
  aFn = 'check_query' ifTrue: [PBSemanticQueryEngine check: (Rc6TypedArgs decode: (aRequest at: 'tree')). ^ nil].
  aFn = 'diagnose' ifTrue: [^ aReader session diagnose: (Rc6TypedArgs decode: (aRequest at: 'tree'))].
  aFn = 'to_planner' ifTrue: [
    planned := PBExpressionEvaluator toPlanner: (Rc6TypedArgs decode: (aRequest at: 'ast'))
      defaults: (aRequest at: 'defaults').
    ^ planned isNil ifTrue: [nil] ifFalse: [planned describe]].
  aFn = 'lineage' ifTrue: [
    ^ aReader session lineageOf: ((aRequest at: 'version' ifAbsent: [false]) == true
      ifTrue: [aReader versionAt: (aRequest at: 'cell')]
      ifFalse: [PBMutableObject name: (aRequest at: 'cell')])].
  aFn = 'valid_at' ifTrue: [^ aReader session validAt].
  aFn = 'verified_queries' ifTrue: [^ aReader session verifiedQueriesOf: (aRequest at: 'type_name')].
  aFn = 'describe' ifTrue: [
    ^ aReader session describe: (aRequest at: 'type_name')
      qualifiers: (Rc6TypedArgs decode: (aRequest at: 'qualifiers'))].
  members := self membersOf: aRequest reader: aReader.
  aFn = 'size' ifTrue: [^ members size].
  aFn = 'includes' ifTrue: [^ members includes: (self versionOf: (aRequest at: 'item') reader: aReader)].
  aFn = 'collection_count' ifTrue: [^ members collection isNil ifTrue: [nil] ifFalse: [members collection count]].
  ^ PBUnexpectedError signal: '_entityreplay.st: no replay of the read ' , aFn printString.

"The agent operations of the set agent (plan Task 18): PBAgentRead on: the request's session (its version the
 current one the call read), its arguments read back with PBSemanticJson fromJson:kind: 'record'. The answer is
 JSON-ready already; a refusal is written as answerOf: writes one."
EntityReadReplay >> agentAnswerOf: aRequest
  ^ [| fn args agent |
      fn := aRequest at: 'fn'.
      args := PBSemanticJson fromJson: (aRequest at: 'args') kind: 'record'.
      agent := PBAgentRead on: (self sessionOf: aRequest).
      Dictionary new at: 'answer' put: (
        fn = 'agent_describe'
          ifTrue: [agent describe: (args at: 'type_name') qualifiers: (args at: 'qualifiers' ifAbsent: [nil])
            asOf: (args at: 'as_of' ifAbsent: [nil])]
          ifFalse: [fn = 'agent_list_entities'
            ifTrue: [agent listEntities: (args at: 'filter' ifAbsent: [nil])
              limit: (args at: 'limit' ifAbsent: [PBAgentRead listLimit]) after: (args at: 'after' ifAbsent: [nil])]
            ifFalse: [fn = 'agent_query'
              ifTrue: [agent query: (args at: 'tree') checked: (args at: 'checked' ifAbsent: [false]) == true]
              ifFalse: [fn = 'agent_check_query'
                ifTrue: [agent checkQuery: (args at: 'tree')]
                ifFalse: [fn = 'agent_verified_queries'
                  ifTrue: [agent verifiedQueries: (args at: 'type_name')]
                  ifFalse: [PBUnexpectedError signal: '_entityreplay.st: no replay of the agent call ' , fn printString]]]]]);
        yourself]
    on: Error do: [:e |
      e return: (Dictionary new
        at: 'refusal' put: (Dictionary new
          at: 'class' put: ((e isKindOf: PBDBError) ifTrue: [e class name asString] ifFalse: ['HARNESS: ' , e class name asString]);
          at: 'text' put: e messageText;
          yourself);
        yourself)].

"Each answer is written to a stream of its own and the lines joined once: appending every answer to one stream
 copies the text written so far at each append, which made a large replay take minutes."
EntityReadReplay >> writeActual
  ^ self writeActualFrom: 1 to: self requests size into: tree , '/actual.jsonl'.

"The answers of the requests aFirst to aLast (1-based) as JSON lines in the file aPath; their number. A space is
 closed once no later request of the range reads it (_release:)."
EntityReadReplay >> writeActualFrom: aFirst to: aLast into: aPath
  | requests last lines |
  requests := self requests.
  last := Dictionary new.
  aFirst to: aLast do: [:i | last at: ((requests at: i) at: 'space' ifAbsent: [nil]) put: i].
  lines := (aFirst to: aLast) asArray collect: [:i |
    | request space one |
    request := requests at: i.
    space := request at: 'space' ifAbsent: [nil].
    one := WriteStream on: String new.
    PBSemanticJson writeJson: (self answerOf: request) on: one.
    (space notNil and: [(last at: space) = i]) ifTrue: [self _release: space].
    one contents].
  (FileReference path: aPath) contents: ((String with: Character lf) join: lines)
    , (lines isEmpty ifTrue: [''] ifFalse: [String with: Character lf]).
  ^ lines size.

"Close the space at aPath and forget its snapshots once no later request reads it: a replay of a thousand reads
 over a hundred and fifty spaces that kept every one open slowed down tenfold as it went."
EntityReadReplay >> _release: aPath
  | space |
  space := spaces removeKey: aPath ifAbsent: [nil].
  space isNil ifFalse: [space close].
  (snapshots keys select: [:key | key first = aPath]) do: [:key | snapshots removeKey: key].

EntityReadReplay >> close
  spaces do: [:each | each close].
