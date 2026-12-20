"_st_rc6_semantic_replay.st --kinds | SPACE REQUESTS OUT: protoBaseST's answers to the semantic calls proto_db
 v2.0.0rc6 answered over one space of the rc6 corpus (the Smalltalk half of rc6_semantic_replay.sh, never run as
 a test; plan phase 3, Task 2b).

 --kinds prints 'kinds: k1,k2,...', the call kinds this driver answers (none yet), and nothing else.

 SPACE is the space's directory, REQUESTS a file of one JSON object per line, {database, ref, call, args}, taken
 from the space's answers.jsonl (tests/interop/py_rc6_semantic_record.py states the record format; args are in
 the typed forms from_json reads). For each request, in order, the call is answered on the version the record
 read, (space openDatabase: database) snapshotAt: ref, and one outcome line is written to OUT in the record's
 forms, through PBSemanticJson:
   - {answer, members}: the answer's toJson: form; members is null, or, for a query answer that holds
     members, those members (moved out of the answer, as the recorder moves them);
   - {refusal: {class, text}, members: null}: a PBDBError signalled while answering, its class as protoBaseST
     names it (compare_semantic.py maps rc6's class through the error map) and its messageText. Any other
     Error (a handler's doesNotUnderstand:, a protoST error) is a fault of the harness or of the library, never a
     refusal of protoBaseST's: its class is written 'HARNESS: <class>', which no rc6 class maps to, so the
     comparison fails and names it as such.
 A request whose call has no handler here is an error of the harness (rc6_semantic_replay.sh sends only the
 kinds --kinds lists). Prints 'st rc6 semantic replay ok'.

 The driver extension rule (plan, Task 2b): handlers maps each call kind this driver answers to a block
 [:aSnapshot :anArgs | the answer]. Tasks 11 to 15 add the kinds they make possible, and the module imports
 those kinds need."
Import from: 'protobase'.

| json args handlers kinds space databases requests out |
json := (Import from: 'json') JSON.
args := Smalltalk arguments.

"The call kinds answered here (none yet: Task 11 adds describe, describe_qualified, list_entities, catalog,
 version and verified_queries)."
handlers := Dictionary new.
kinds := (handlers keys asSortedCollection: [:a :b | a <= b]) asArray.

(args size = 1 and: [(args at: 1) = '--kinds'])
  ifTrue: [('kinds: ' , (',' join: kinds)) displayNl]
  ifFalse: [
    args size = 3 ifFalse: [
      'usage: _st_rc6_semantic_replay.st --kinds | <space directory> <requests.jsonl> <out.jsonl>' displayNl.
      Smalltalk exit: 2].
    requests := ((args at: 2) asFileReference contents lines reject: [:line | line isEmpty])
      collect: [:line | json parse: line].
    requests do: [:request |
      (handlers includesKey: (request at: 'call')) ifFalse: [
        PBUnexpectedError signal: '_st_rc6_semantic_replay.st: no handler for the call kind '
          , (request at: 'call') printString , ' (it lists ' , (',' join: kinds) , ')']].
    out := WriteStream on: String new.
    databases := Dictionary new.
    space := PBObjectSpace storage: (PBFileStorage path: (args at: 1)).
    [requests do: [:request |
      | outcome |
      outcome := [
          | db snapshot answer members result |
          db := databases at: (request at: 'database')
            ifAbsent: [databases at: (request at: 'database') put: (space openDatabase: (request at: 'database'))].
          snapshot := db snapshotAt: (request at: 'ref').
          answer := (handlers at: (request at: 'call')) value: snapshot value: (request at: 'args').
          members := nil.
          ((request at: 'call') = 'query' and: [(answer isKindOf: Dictionary) and: [answer includesKey: 'members']])
            ifTrue: [
              members := PBSemanticJson toJson: (answer at: 'members').
              answer := answer copy.
              answer removeKey: 'members'].
          result := Dictionary new.
          result at: 'answer' put: (PBSemanticJson toJson: answer).
          result at: 'members' put: members.
          result]
        on: Error do: [:e |
          | refusal |
          refusal := Dictionary new.
          refusal at: 'class' put: ((e isKindOf: PBDBError)
            ifTrue: [e class name asString]
            ifFalse: ['HARNESS: ' , e class name asString]).
          refusal at: 'text' put: e messageText.
          e return: (Dictionary new at: 'refusal' put: refusal; at: 'members' put: nil; yourself)].
      PBSemanticJson writeJson: outcome on: out.
      out nextPutAll: (String with: Character lf)]]
      ensure: [space close].
    (args at: 3) asFileReference contents: out contents.
    'st rc6 semantic replay ok' displayNl].
