"EXPECT: ok 10"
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

 The migration case. Every describe record of the chapter-11 spaces (tutorial/semantic/11_*, the database
 examples/tutorial/semantic/11_migrations.py builds, read before and after each of its migrations) is answered at its
 own ref with that version's migrations (PBMigrations storedIn:, describedMigrationsOf:in:migrationItems: over the
 composed catalog): describe's key migrations must be present exactly when rc6's is, and equal to it. On the ERP
 database, erp.Product at versions 8 and 9 and the widget's conversion are compared with rc6's (the M5/M6
 assumptions: sku at 8; code, aliased sku, and one declared rename at 9; the widget stored with sku and read with
 code 'WID-01').

 Every describe record of the corpus is counted by what became of it (selected, of a type whose notes and
 conflicts do not change, held out, read after writes, refused, and those of the selected types left out), and the
 counts are pinned.

 SKIP without the rc6 interop venv (checked before the temporary directory is made)."
Import from: 'protobase'.
Import from: '_check'.
"The modules of the ERP database (examples/model/build_erp.py), which its semantic session's catalog needs."
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.

| c json tree made sh lines requests spaces outcome writeLines actual erpRequests erpActual compared itemsAt totalAt
  snapshotOf migrationRequests migrationActual productRequests productActual formOf read storedAt composedAt |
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
"What a version reads, read once per version: its stored catalog model (PBCatalogModel fromAtoms:), and that model
 composed with its statements (PBStatements compose:into: over a model of its own). A version is immutable, so every
 record at one ref is answered over the same reads; nothing is kept across versions or runs."
read := [:aTable :request :aBlock |
  | key |
  key := (request at: 'space') , ' ' , (request at: 'database') , ' ' , (request at: 'ref').
  aTable at: key ifAbsent: [aTable at: key put: (aBlock value: (snapshotOf value: request))]].
storedAt := Dictionary new.
composedAt := Dictionary new.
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
    at: 'corpus_describes' put: 1823; at: 'selected' put: 89; at: 'types' put: 7; at: 'spaces' put: 7;
    at: 'databases' put: 7; at: 'unchanged' put: 1711;
    "the describes of the corpus's pending group (phase 5, Task 17, decision P5-44): 20 over uncommitted writes,
     answered over protoBaseST transactions by rc6_semantic_replay.sh, and 3 refused (a retired type, an unknown
     one); 1646 describes, 1557 unchanged and neither key before Task 17"
    at: 'pending_writes' put: 20; at: 'refusals' put: 3;
    at: 'migration_describes' put: 183; at: 'migration_selected' put: 183; at: 'migration_with_key' put: 18;
    at: 'migration_refs' put: 17;
    yourself).
c that: 'the selected describes are the requests, at two refs or more'
  is: { requests size. (requests collect: [:each | each at: 'ref']) asSet size >= 2 } equals: { 89. true }.
actual := requests collect: [:request |
  outcome value: [
    | snapshot view |
    snapshot := snapshotOf value: request.
    view := PBStatements view: (PBStatements itemsIn: snapshot) qualifiers: nil codeModel: nil.
    PBComposition describe: (request at: 'type_name')
      in: (read value: storedAt value: request value: [:aSnapshot | PBCatalogModel fromAtoms: aSnapshot])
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

"--- the migration case (Task 10): the chapter-11 database at the versions before and after its migrations -------
 Every describe record of tutorial/semantic/11_* that rc6 answered is answered here at its own ref, under the key
 migrations only: the snapshot's migration statements in force (PBMigrations storedIn:), described over the
 catalog the version composes from its stored catalog and its statements (PBStatements compose:into: over
 PBCatalogModel fromAtoms:), the key left out when there are none, as describe leaves it out."
migrationRequests := lines value: 'migration_requests.jsonl'.
('migration describes selected: ' , migrationRequests size printString) displayNl.
migrationActual := migrationRequests collect: [:request |
  outcome value: [
    | snapshot model found answer |
    snapshot := snapshotOf value: request.
    model := read value: composedAt value: request value: [:aSnapshot |
      PBStatements compose: (PBStatements itemsIn: aSnapshot) into: (PBCatalogModel fromAtoms: aSnapshot)].
    found := PBMigrations describedMigrationsOf: (request at: 'type_name') in: model
      migrationItems: (PBMigrations storedIn: snapshot).
    answer := PBItemMap new.
    found isEmpty ifFalse: [answer at: 'migrations' put: found].
    answer]].
writeLines value: 'migration_actual.jsonl' value: migrationActual.
c that: 'the migration case reads the chapter-11 describes at several refs, with and without migrations'
  is: { migrationRequests size. (migrationRequests collect: [:each | each at: 'ref']) asSet size >= 2.
    (migrationActual select: [:each | (each includesKey: 'answer') and: [(each at: 'answer') includesKey: 'migrations']]) size }
  equals: { 183. true. 18 }.

"The M5/M6 assumptions of the migration case, on the ERP database: erp.Product at versions 8 and 9 (its sku and code
 elements with their aliases, and describe's migrations) and the widget's record, stored and as read, each compared
 with rc6's (_rc6_statements_as_of.sh checks the assumptions on rc6's answers when it records them). The widget's
 stored record is of a type with no class here (an opaque atom); it is converted itself (its conversion a
 PBEntityRecord, decision P3-19).

 The one-cell-at-two-versions case (Task 12a). The widget's cell is read at versions 8 and 9, whose definitions of
 erp.Product differ (sku at 8; code, aliased sku, at 9), through the entity reader of each version's semantic
 session (PBEntityReader versionAt:, attribute:of:): sku, code and name, compared with what rc6's session reads
 (Operations.attribute). At 8 code is no element and reads nil; at 9 the stored sku is read as code, and the alias
 sku reads the same value."
productRequests := lines value: 'erp_product.jsonl'.
formOf := [:aRecord |
  | strings |
  strings := PBItemMap new.
  aRecord state associations do: [:each | (each value isKindOf: String) ifTrue: [strings at: each key put: each value]].
  PBItemMap new at: 'keys' put: (aRecord state associations collect: [:each | each key]) asArray;
    at: 'strings' put: strings; yourself].
productActual := productRequests collect: [:request |
  outcome value: [
    | snapshot model stored record converted migrations |
    snapshot := snapshotOf value: request.
    model := PBStatements compose: (PBStatements itemsIn: snapshot) into: (PBCatalogModel fromAtoms: snapshot).
    migrations := PBMigrations storedIn: snapshot.
    stored := snapshot getMutable: (request at: 'cell').
    record := stored.
    converted := PBMigrations convert: record
      migrations: (PBMigrations migrationsOf: 'erp.Product' in: model migrationItems: migrations)
      reader: (PBConversionReader entity: (PBMutableObject name: (request at: 'cell')) model: model exists: nil
        notes: nil records: nil).
    PBItemMap new
      at: 'migrations' put: (PBMigrations describedMigrationsOf: 'erp.Product' in: model migrationItems: migrations);
      at: 'elements' put: (((((model at: 'entities') at: 'erp.Product') at: 'attributes')
        select: [:each | #('sku' 'code') includes: (each at: 'name')]) asArray
        collect: [:each | PBItemMap new at: 'name' put: (each at: 'name');
          at: 'aliases' put: (each at: 'aliases' ifAbsent: [nil]); yourself]);
      at: 'stored' put: (formOf value: record);
      at: 'converted' put: (formOf value: converted);
      at: 'same' put: converted == record;
      at: 'reads' put: ([| reads reader version |
        reads := PBItemMap new.
        reader := PBEntityReader on: snapshot semanticSession.
        version := reader versionAt: (request at: 'cell').
        #('sku' 'code' 'name') do: [:name |
          reads at: name put: (PBItemMap new at: 'answer' put: (reader attribute: name of: version); yourself)].
        reads] value);
      yourself]].
writeLines value: 'erp_product_actual.jsonl' value: productActual.
c that: 'erp.Product is read at versions 8 and 9, and answered at both'
  is: { (productRequests collect: [:each | each at: 'version']) asArray.
    productActual collect: [:each | each includesKey: 'answer'] }
  equals: { #(8 9). { true. true } }.

"--- rc6's answers, compared strictly --------------------------------------------------------------------------"
compared := OSProcess run: 'bash' arguments: { '../interop/_rc6_statements_as_of.sh'. 'compare'. tree }.
compared output displayNl.
compared exitCode = 0 ifFalse: [compared errorOutput displayNl].
c that: 'notes and conflicts at every ref, the ERP items of versions 5, 8 and 9, and the chapter-11 migrations are rc6''s'
  is: compared exitCode equals: 0.
c report displayNl]
  ensure: [
    spaces do: [:each | each close].
    (FileReference path: tree) deleteAll].
