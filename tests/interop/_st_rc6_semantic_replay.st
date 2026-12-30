"_st_rc6_semantic_replay.st --kinds | SPACE REQUESTS OUT: protoBaseST's answers to the semantic calls proto_db
 v2.0.0rc6 answered over one space of the rc6 corpus (the Smalltalk half of rc6_semantic_replay.sh, never run as
 a test; plan phase 3, Task 2b).

 --kinds prints 'kinds: k1,k2,...', the call kinds this driver answers (every kind of the recorder since Task 14a),
 and nothing else.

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

 A fourth argument names extra module files, comma-separated, each imported before the space is opened (phase 5 fix
 wave, final review F6): the Smalltalk declarations of a module that exists only inside the program that wrote the
 space, such as the copies under tests/interop/model_modules/ of the modules M7 and M8 declare inline
 (st_semantic_to_py.sh passes $ST_EXTRA_MODULES).

 The driver extension rule (plan, Task 2b): handlers maps each call kind this driver answers to a block
 [:aSession :anArgs | the answer], aSession the PBSemanticSession of the version the record read (aSnapshot
 semanticSession, one per database and ref, as a session of rc6 reads one version: its verified catalog is kept
 by the session, never a refusal). Tasks 11 to 15 add the kinds they make possible, and the module imports those
 kinds need.

 The kinds of Task 11: describe (describe: type_name), describe_qualified (describe: type_name qualifiers:),
 list_entities (listEntities: filter), catalog, version and verified_queries (verifiedQueriesOf: type_name). The
 kind of Task 13: lineage (lineageOf: the handle, {cell: name}). The kind of Task 14a: query (query: the tree
 members: the members flag, the tree's typed forms read back by Rc6TypedArgs, tests/conformance/_rc6_typed_args.st;
 a record of a session opened with a valid_at, session_valid_at, is answered on aSession validAt: that instant).
 The kind of phase 5, Task 17: notes ((PBEntityReader on: aSession) notes: the handle, {cell: name}; pre-flight F20).

 The modules: the space is opened with PBObjectSpace storage:, so its directory is the image's (PBModuleDirectory
 image): every PBModule subclass this program loaded, the modules rc6_corpus_modules.tsv gives a Smalltalk version,
 as _st_rc6_resolution.st loads them: src/protobase/modules/base.st, the registry and catalog fixtures of
 tests/conformance, the module files src/protobase/modules/erp_*.st and acme_*.st the corpus lists, and
 examples/model/_erp_python_rule.st, and the two modules the corpus declares inside chapter scripts, library_model and
 erp_priced, from their test fixtures tests/fixtures/modules/library_model.st and erp_priced.st (gate answer Q4,
 decision P3-30; not shipped: no file of src/ imports them), and rc6's plain registry fixtures reg7_* and reg8_*
 (tests/fixtures/modules/reg_fixtures.st, phase 5 Task 7: the spaces st_install_to_py.sh writes list them), and rc6's
 ER/UML and lifecycle fixtures acme_uml and acme_lc (tests/fixtures/modules/uml_fixtures.st, phase 5 Task 16: the space
 tests/unit/uml_writes_to_py.st writes lists them), and rc6's registry fixture modules of tests/unit/_acmefixtures.st
 (acme_qty, acme_rules and the others; phase 5, Task 17: the spaces of the corpus's pending group list them)."
Import from: 'protobase'.
Import from: '_rc6_registry_fixture'.
Import from: '_rc6_catalog_fixture'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_labels'.
Import from: 'protobase/modules/erp_crm'.
Import from: 'protobase/modules/erp_forecast'.
Import from: 'protobase/modules/erp_rules'.
Import from: 'protobase/modules/erp_regions'.
Import from: 'protobase/modules/erp_positive_warned'.
Import from: 'protobase/modules/erp_pricing'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.
Import from: '_erp_python_rule'.
Import from: 'library_model'.
Import from: 'erp_priced'.
Import from: 'reg_fixtures'.
Import from: '_rc6_typed_args'.
Import from: 'entity_fixtures'.
Import from: 'uml_fixtures'.
Import from: '_acmefixtures'.

| json args handlers kinds space databases sessions requests out |
json := (Import from: 'json') JSON.
args := Smalltalk arguments.

"The call kinds answered here."
handlers := Dictionary new.
handlers at: 'describe' put: [:session :callArgs | session describe: (callArgs at: 'type_name')].
handlers at: 'describe_qualified' put: [:session :callArgs |
  session describe: (callArgs at: 'type_name') qualifiers: (callArgs at: 'qualifiers')].
handlers at: 'list_entities' put: [:session :callArgs | session listEntities: (callArgs at: 'filter' ifAbsent: [nil])].
handlers at: 'catalog' put: [:session :callArgs | session catalog].
handlers at: 'version' put: [:session :callArgs | session version].
handlers at: 'verified_queries' put: [:session :callArgs | session verifiedQueriesOf: (callArgs at: 'type_name')].
handlers at: 'lineage' put: [:session :callArgs |
  session lineageOf: (PBMutableObject name: ((callArgs at: 'handle') at: 'cell'))].
handlers at: 'notes' put: [:session :callArgs |
  (PBEntityReader on: session) notes: (PBMutableObject name: ((callArgs at: 'handle') at: 'cell'))].
handlers at: 'query' put: [:session :callArgs |
  | dated |
  dated := (callArgs includesKey: 'session_valid_at')
    ifTrue: [session validAt: (Rc6TypedArgs decode: (callArgs at: 'session_valid_at'))]
    ifFalse: [session].
  dated query: (Rc6TypedArgs decode: (callArgs at: 'tree')) members: (callArgs at: 'members' ifAbsent: [false]) == true].
kinds := (handlers keys asSortedCollection: [:a :b | a <= b]) asArray.

(args size = 1 and: [(args at: 1) = '--kinds'])
  ifTrue: [('kinds: ' , (',' join: kinds)) displayNl]
  ifFalse: [
    (args size between: 3 and: 4) ifFalse: [
      'usage: _st_rc6_semantic_replay.st --kinds | <space directory> <requests.jsonl> <out.jsonl> [<module files>]' displayNl.
      Smalltalk exit: 2].
    "The extra module files (phase 5 fix wave, F6): a space whose modules exist only inside the program that wrote it
     (tests/interop/model_modules/) is answered with that program's declarations imported here."
    args size = 4 ifTrue: [
      ((args at: 4) subStrings: ',') do: [:file |
        Import from: ((file endsWith: '.st') ifTrue: [file copyFrom: 1 to: file size - 3] ifFalse: [file])]].
    requests := ((args at: 2) asFileReference contents lines reject: [:line | line isEmpty])
      collect: [:line | json parse: line].
    requests do: [:request |
      (handlers includesKey: (request at: 'call')) ifFalse: [
        PBUnexpectedError signal: '_st_rc6_semantic_replay.st: no handler for the call kind '
          , (request at: 'call') printString , ' (it lists ' , (',' join: kinds) , ')']].
    out := WriteStream on: String new.
    databases := Dictionary new.
    sessions := Dictionary new.
    space := PBObjectSpace storage: (PBFileStorage path: (args at: 1)).
    [requests do: [:request |
      | outcome |
      outcome := [
          | db session answer members result |
          db := databases at: (request at: 'database')
            ifAbsent: [databases at: (request at: 'database') put: (space openDatabase: (request at: 'database'))].
          session := sessions at: (request at: 'database') , ' ' , (request at: 'ref') ifAbsent: [
            sessions at: (request at: 'database') , ' ' , (request at: 'ref')
              put: (db snapshotAt: (request at: 'ref')) semanticSession].
          answer := (handlers at: (request at: 'call')) value: session value: (request at: 'args').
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
