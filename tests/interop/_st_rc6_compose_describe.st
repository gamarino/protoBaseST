"_st_rc6_compose_describe.st SPACE REQUESTS OUT: protoBaseST's composition describe of each type proto_db
 v2.0.0rc6's semantic session described over one space of the rc6 corpus (the Smalltalk half of
 rc6_compose_describe.sh, never run as a test; plan phase 3, Task 8 Step 4).

 SPACE is the space's directory; REQUESTS a file of one JSON object per line, {database, ref, type_name}, taken from
 the space's answers.jsonl. For each request, in order, the catalog the version stores is read,
 PBCatalogModel fromAtoms: ((space openDatabase: database) snapshotAt: ref), once per database and ref, and the
 type is described by PBComposition describe:in: (rc6's compose.describe, without the statements' notes and
 conflicts: Task 9's). One outcome line is written to OUT through PBSemanticJson: {answer, members: null}, or
 {refusal: {class, text}, members: null} for a PBDBError, its class as protoBaseST names it. Any other Error is a
 fault of the harness or of the library: its class is written 'HARNESS: <class>', which no rc6 class maps to, so
 the comparison fails and names it. Prints 'st rc6 compose describe ok'."
Import from: 'protobase'.

| json args space requests out databases models |
json := (Import from: 'json') JSON.
args := Smalltalk arguments.
args size = 3 ifFalse: [
  'usage: _st_rc6_compose_describe.st <space directory> <requests.jsonl> <out.jsonl>' displayNl.
  Smalltalk exit: 2].
requests := ((args at: 2) asFileReference contents lines reject: [:line | line isEmpty])
  collect: [:line | json parse: line].
out := WriteStream on: String new.
databases := Dictionary new.
models := Dictionary new.
space := PBObjectSpace storage: (PBFileStorage path: (args at: 1)).
[requests do: [:request |
  | outcome |
  outcome := [
      | db key model |
      db := databases at: (request at: 'database')
        ifAbsent: [databases at: (request at: 'database') put: (space openDatabase: (request at: 'database'))].
      key := (request at: 'database') , ' ' , (request at: 'ref').
      model := models at: key ifAbsent: [
        models at: key put: (PBCatalogModel fromAtoms: (db snapshotAt: (request at: 'ref')))].
      Dictionary new
        at: 'answer' put: (PBSemanticJson toJson: (PBComposition describe: (request at: 'type_name') in: model));
        at: 'members' put: nil;
        yourself]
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
'st rc6 compose describe ok' displayNl.
