"EXPECT: ok 8"
"Reading a version with that version's statements, migrations and definitions (plan phase 3, Review Focus 3:
 'reading with the wrong version's definitions'). One case per owner task: the statement case (Task 9) is here;
 the migration case (Task 10) and the one-cell-at-two-versions case (Task 12a) join it.

 The statement case. ../interop/_rc6_statements_as_of.sh records the rc6 corpus (rc6_semantic_corpus.sh, in a
 mktemp -d directory this test removes) and selects every database and type that rc6's semantic session described
 at two or more versions with different notes or conflicts: the database's statements root changed between them.
 Each of those describe records is answered here at its own ref: the snapshot's statements
 (PBStatements itemsIn:), their view (view:qualifiers:codeModel:, as the session's _view), and the type described
 with that view's notes and conflicts over the catalog the version stores (PBComposition describe:in:notes:conflicts:
 over PBCatalogModel fromAtoms:). compare_semantic.py --strict compares the keys notes and conflicts with rc6's,
 record by record (the session's other keys are Task 11's).

 The M5/M6 assumptions on the database examples/model/build_erp.py builds (the corpus space model/erp/space): the
 glossary review's statements (version 9) are absent from the items of versions 5 and 8, and the qualified
 definitions of erp.SalesOrder.total differ between versions 5 and 9. The items of each version and the
 definitions in force about erp.SalesOrder.total are compared whole with what rc6 reads at the same versions.

 Every describe record of the corpus is counted by what became of it (selected, of a type whose notes and
 conflicts do not change, held out, read after writes, refused, and those of the selected types left out), and the
 counts are pinned.

 SKIP without the rc6 interop venv (checked before the temporary directory is made)."
Import from: 'protobase'.
Import from: '_check'.

| c json tree made sh lines requests spaces outcome writeLines actual erpRequests erpActual compared itemsAt totalAt
  snapshotOf |
json := (Import from: 'json') JSON.
"The venv is checked before the temporary directory exists, so a skip leaves nothing behind."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  Smalltalk exit: 0].
tree := (OSProcess command: 'mktemp -d') trimSeparators.
spaces := Dictionary new.
[made := OSProcess run: 'bash' arguments: { '../interop/_rc6_statements_as_of.sh'. 'record'. tree }.
c := Check new.
c that: 'rc6 recorded the corpus and the statement case' is: made exitCode equals: 0.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].
made output displayNl.

lines := [:aName | ((FileReference path: tree , '/' , aName) contents lines reject: [:line | line isEmpty])
  collect: [:line | json parse: line]].
writeLines := [:aName :outcomes |
  | out |
  out := WriteStream on: String new.
  outcomes do: [:each | PBSemanticJson writeJson: each on: out. out nextPutAll: (String with: Character lf)].
  (FileReference path: tree , '/' , aName) contents: out contents].
snapshotOf := [:request |
  | space |
  space := spaces at: (request at: 'space')
    ifAbsent: [spaces at: (request at: 'space') put: (PBObjectSpace storage: (PBFileStorage path: (request at: 'space')))].
  (space openDatabase: (request at: 'database')) snapshotAt: (request at: 'ref')].
outcome := [:aBlock |
  [Dictionary new at: 'answer' put: (PBSemanticJson toJson: aBlock value); at: 'members' put: nil; yourself]
    on: Error do: [:e |
      e return: (Dictionary new
        at: 'refusal' put: (Dictionary new
          at: 'class' put: ((e isKindOf: PBDBError) ifTrue: [e class name asString] ifFalse: ['HARNESS: ' , e class name asString]);
          at: 'text' put: e messageText;
          yourself);
        at: 'members' put: nil;
        yourself)]].

"--- the describes at both refs, with each version's notes and conflicts ----------------------------------------"
requests := lines value: 'requests.jsonl'.
('describes selected: ' , requests size printString) displayNl.
"Every describe record of the corpus, counted by what became of it (_rc6_statements_as_of.sh): the selection and
 everything left out of it are pinned, so a selection that shrinks or a record held out anew fails here."
c that: 'the describe records of the corpus, selected and left out, are the pinned counts'
  is: (json parse: (FileReference path: tree , '/counts.json') contents)
  equals: (Dictionary new
    at: 'corpus_describes' put: 1634; at: 'selected' put: 89; at: 'types' put: 7; at: 'spaces' put: 7;
    at: 'databases' put: 7; at: 'unchanged' put: 1515; at: 'held_out_q4' put: 30;
    yourself).
c that: 'the selected describes are the requests, at two refs or more'
  is: { requests size. (requests collect: [:each | each at: 'ref']) asSet size >= 2 } equals: { 89. true }.
actual := requests collect: [:request |
  outcome value: [
    | snapshot view |
    snapshot := snapshotOf value: request.
    view := PBStatements view: (PBStatements itemsIn: snapshot) qualifiers: nil codeModel: nil.
    PBComposition describe: (request at: 'type_name') in: (PBCatalogModel fromAtoms: snapshot)
      notes: (view at: 'notes') conflicts: (view at: 'conflicts')]].
writeLines value: 'actual.jsonl' value: actual.

"--- the ERP database at versions 5, 8 and 9 (the M5/M6 assumptions) ---------------------------------------------"
erpRequests := lines value: 'erp_requests.jsonl'.
c that: 'the ERP versions read are 5, 8 and 9' is: (erpRequests collect: [:each | each at: 'version']) asArray equals: #(5 8 9).
itemsAt := Dictionary new.
totalAt := Dictionary new.
erpActual := erpRequests collect: [:request |
  outcome value: [
    | items total |
    items := PBStatements itemsIn: (snapshotOf value: request).
    total := (PBStatements inForce: items) select: [:item |
      (item at: 'kind') = 'definition' and: [(item at: 'subject') = 'erp.SalesOrder.total']].
    itemsAt at: (request at: 'version') put: items.
    totalAt at: (request at: 'version') put: total.
    PBItemMap new at: 'items' put: items; at: 'total_definitions' put: total; yourself]].
writeLines value: 'erp_actual.jsonl' value: erpActual.
c that: 'the glossary review''s statements are absent from the items of versions 5 and 8'
  is: { (itemsAt at: 5 ifAbsent: [nil]) size. (itemsAt at: 8 ifAbsent: [nil]) size.
    ((itemsAt at: 9 ifAbsent: [#()]) allSatisfy: [:item | (item at: 'transaction') = 9]) }
  equals: { 0. 0. true }.
c that: 'version 9 holds the glossary review''s statements' is: (itemsAt at: 9 ifAbsent: [#()]) isEmpty equals: false.
c that: 'the qualified definitions of erp.SalesOrder.total differ between versions 5 and 9'
  is: { (totalAt at: 5 ifAbsent: [nil]) size.
    (totalAt at: 9 ifAbsent: [#()]) notEmpty and: [(totalAt at: 9) allSatisfy: [:item | (item at: 'qualifiers' ifAbsent: [nil]) notNil]] }
  equals: { 0. true }.

"--- rc6's answers, compared strictly --------------------------------------------------------------------------"
compared := OSProcess run: 'bash' arguments: { '../interop/_rc6_statements_as_of.sh'. 'compare'. tree }.
compared output displayNl.
compared exitCode = 0 ifFalse: [compared errorOutput displayNl].
c that: 'notes and conflicts at every ref, and the ERP items of versions 5, 8 and 9, are rc6''s'
  is: compared exitCode equals: 0.
c report displayNl]
  ensure: [
    spaces do: [:each | each close].
    (FileReference path: tree) deleteAll].
