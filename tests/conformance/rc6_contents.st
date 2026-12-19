"EXPECT: rc6 contents ok (10 sections + frozen, 146 parts checked)"
"The contents of the rc6 vector spaces, dumped through PBNotation exactly as the manifest describes them
 (README 'Using the vectors', 7 and 10; rc6 tools/notation.py: _shape, _with_attrs). For each database
 section (database, legacy_database, polyglot_database, parents_database, registry_database,
 catalog_database, attribution_database, unknown_database, rules_database, reports_database) a copy of
 the space is opened through PBObjectSpace and every part of PBNotation describeDatabase: of a snapshot
 of the current version (each root, the mutables, the indexes, the origin) must be the manifest's
 contents, as JSON values; the frozen space rc6/frozen/v6-catalog is checked against v6-catalog.json's
 contents. The kinds that are new in rc6 are 'registry' (ModuleList, Catalog), 'catalog' (the 16 types
 of the semantic catalog) and 'parents' beside 'attrs' (a record with parents: its stored records
 described as objects, its registry names as str). The three roots of legacy_database that hold a
 format-3 zone datetime are the expected refusals of legacy_database.st (design 4.3), by root name.
 parents_database: the roots, each record's parents, and the history as the database API answers them
 (rc6_parents.st reads the same records through the storage, by pointer).
 attribution_database: the history entry of the listed version answers the manifest's attribution
 fields, every other version answers nil, and so does the snapshot of the version.
 rules_database and reports_database: the roots __commitReport, __semanticWriteReports and
 __semanticReports of the listed version read as the listed reports, field by field from the
 PBValidationReport records (no interpretation beyond reading), and are absent from the version the
 manifest says drops, keeps or replaces them (dropped_at, kept_at, replaced_at).
 Data types (D110): which types of a stored catalog proto_db builds a record class for, and a record of
 one described as an object (no vector holds one; built in memory); a catalog with a field of the wrong kind
 builds none and its database is still described; and the data types accumulate across the databases of a
 space in dumpSpace:to:, in sorted order."
Import from: 'protobase'.
Import from: '_vectors'.

"A notation whose dataTypesOf: also answers the data types a test names for a version holding the root
 'declares' (its value, an Array of type names): a space protoBaseST writes can hold no semantic catalog
 (the type is read only), so the accumulation of data types across databases in dumpSpace:to: is checked
 through this seam; dataTypesOfCatalog: is checked on catalogs built in memory."
PBNotation subclass: #DeclaringNotation.
DeclaringNotation class >> dataTypesOf: aSnapshotOrTransaction
  | types |
  types := super dataTypesOf: aSnapshotOrTransaction.
  (aSnapshotOrTransaction rootNames includes: 'declares') ifTrue: [
    types addAll: (aSnapshotOrTransaction getRootObject: 'declares') asArray].
  ^ types.

"A version of a database (rootNames, getRootObject:, mutableNames, getMutable:, _root) whose only root is
 aCatalog, under the name __semanticCatalog: what describeDatabase: reads."
Object subclass: #CatalogVersion instanceVariableNames: 'catalog'.
CatalogVersion class >> catalog: aCatalog
  ^ self basicNew setCatalog: aCatalog.
CatalogVersion >> setCatalog: aCatalog
  catalog := aCatalog.
CatalogVersion >> rootNames
  ^ #('__semanticCatalog').
CatalogVersion >> getRootObject: aName
  ^ catalog.
CatalogVersion >> mutableNames
  ^ #().
CatalogVersion >> getMutable: aName
  ^ nil.
CatalogVersion >> _root
  ^ CatalogVersion origin.
CatalogVersion class >> origin
  ^ PBNotationOriginless new.
Object subclass: #PBNotationOriginless.
PBNotationOriginless >> origin
  ^ nil.

(Vectors edition: 'rc6') edition.

| manifest failures checked fail check expectedRefusals openSpace describeParts dbNamed versionOf reportOf
  rootAt frozen frozenDir frozenSpace entity catalog visit visitAt malformed accumulated |
manifest := Vectors manifest.
failures := OrderedCollection new.
checked := 0.
fail := [:what | failures add: what].
check := [:what :actual :expected |
  checked := checked + 1.
  actual = expected ifFalse: [
    fail value: what , ' is ' , (Vectors json stringify: actual) , ', the manifest says ' , (Vectors json stringify: expected)]].
"The roots of legacy_database whose records hold a format-3 zone datetime: describing them needs the
 zone's rules (design 4.3), so PBNotation refuses them, naming the zone."
expectedRefusals := Dictionary new.
expectedRefusals at: 'invoice' put: 'America/New_York'; at: 'maps' put: 'America/New_York';
  at: 'numbers' put: 'America/New_York'.

dbNamed := [:space | space listDatabases asArray].
versionOf := [:db :n | db history detect: [:entry | entry version = n]].

"Every part of the description of the current version of the only database of space, against contents."
describeParts := [:label :space :contents |
  | db snap names |
  check value: label , ' databases' value: (dbNamed value: space) value: #('db').
  db := space openDatabase: 'db'.
  snap := db snapshotAt: db history first.
  names := (contents at: 'roots') collect: [:pair | pair at: 1].
  check value: label , ' root names' value: snap rootNames asArray value: names.
  (contents at: 'roots') do: [:pair |
    | name id refused |
    name := pair at: 1.
    id := label , ' root ' , name.
    refused := label = 'legacy_database' ifTrue: [expectedRefusals at: name ifAbsent: [nil]] ifFalse: [nil].
    refused isNil
      ifTrue: [check value: id value: (PBNotation describeObject: (snap getRootObject: name)) value: (pair at: 2)]
      ifFalse: [
        | text |
        text := [PBNotation describeObject: (snap getRootObject: name). nil] on: PBNotSupportedError do: [:e | e messageText].
        check value: id , ' is refused naming its zone' value: (text notNil and: [text includesSubstring: refused]) value: true]].
  check value: label , ' mutables' value: (PBNotation describeMutables: snap) value: (contents at: 'mutables').
  check value: label , ' indexes' value: (PBNotation describeIndexes: snap) value: (contents at: 'indexes').
  check value: label , ' origin' value: (PBNotation describeOrigin: snap) value: (contents at: 'origin').
  db].

"The fields of a PBValidationReport as the manifest lists them, read field by field: violators as a
 list of Strings, the other fields as stored."
reportOf := [:record |
  | out |
  out := Dictionary new.
  "Only the listed fields are read (atoms.py, as_dict of the reports): ext is not one of them."
  record fieldNames do: [:name | name = 'ext' ifFalse: [out at: name put: (name = 'violators'
    ifTrue: [(record at: name) asArray]
    ifFalse: [record at: name])]].
  "The manifest lists the violators of a report that has none as []: the record omits an empty field."
  (record hasField: 'violators') ifFalse: [out at: 'violators' put: #()].
  out].

"The value of root aName in version n of db, nil when the version has no such root."
rootAt := [:db :n :aName | (db snapshotAt: (versionOf value: db value: n)) getRootObject: aName].

openSpace := [:section |
  | dir space |
  dir := Vectors copySpace: section.
  space := PBObjectSpace storage: (PBFileStorage path: dir).
  { dir. space }].

#('database' 'legacy_database' 'polyglot_database' 'parents_database' 'registry_database' 'catalog_database'
  'attribution_database' 'unknown_database' 'rules_database' 'reports_database') do: [:section |
  | opened dir space contents db listed |
  opened := openSpace value: section.
  dir := opened at: 1. space := opened at: 2.
  contents := (manifest at: section) at: 'contents'.
  db := describeParts value: section value: space value: contents.

  "The history, as the database API answers it: versions newest first, down to 0."
  check value: section , ' history versions' value: (db history collect: [:e | e version]) asArray
    value: ((db history first version to: 0 by: -1) asArray).

  section = 'parents_database' ifTrue: [
    | snap named order |
    "The records with parents answer them through the database API: the registry name alone, then two
     stored records and the registry name, in order."
    snap := db snapshotAt: db history first.
    named := snap getRootObject: 'named'.
    order := snap getRootObject: 'order'.
    check value: 'parents_database named parents'
      value: (named parents asArray collect: [:each | PBNotation describe: each])
      value: { Dictionary new at: 'str' put: ((manifest at: section) at: 'registry_name'); yourself }.
    check value: 'parents_database order parents'
      value: (order parents asArray collect: [:each | PBNotation describeObject: each])
      value: ((((contents at: 'roots') detect: [:pair | (pair at: 1) = 'order']) at: 2) at: 'parents').
    check value: 'parents_database base has none' value: (snap getRootObject: 'base') parents value: nil].

  section = 'attribution_database' ifTrue: [
    | listed fields |
    listed := (manifest at: section) at: 'attribution'.
    fields := listed at: 'fields'.
    db history do: [:entry |
      | version expected |
      version := entry version.
      expected := version = (listed at: 'version') ifTrue: [fields] ifFalse: [nil].
      check value: section , ' attribution of the history entry of version ' , version printString
        value: entry attribution value: expected.
      check value: section , ' attribution of the snapshot of version ' , version printString
        value: (db snapshotAt: entry) attribution value: expected]].

  ('rules_database' = section or: ['reports_database' = section]) ifTrue: [
    | spec |
    "{ the manifest key, the root, whether its value is a List of reports or a Dictionary of reports }"
    spec := section = 'rules_database'
      ifTrue: [{ { 'commit_report'. '__commitReport'. true }. { 'write_reports'. '__semanticWriteReports'. false } }]
      ifFalse: [{ { 'audit_reports'. '__semanticReports'. false } }].
    spec do: [:each |
      | listed snap root reports |
      listed := (manifest at: section) at: (each at: 1).
      snap := db snapshotAt: (versionOf value: db value: (listed at: 'version')).
      root := snap getRootObject: (each at: 2).
      reports := (each at: 3)
        ifTrue: [(root elements asArray collect: [:r | reportOf value: r]) ]
        ifFalse: [
          | out |
          out := Dictionary new.
          root items do: [:assoc | out at: assoc key put: (reportOf value: assoc value)].
          out].
      check value: section , ' ' , (each at: 1) value: reports value: (listed at: 'reports')].
    "The version that drops, keeps or replaces the reports."
    (listed := (manifest at: section) at: 'commit_report' ifAbsent: [nil]) notNil ifTrue: [
      check value: section , ' __commitReport at version ' , (listed at: 'dropped_at') printString , ' (dropped)'
        value: (rootAt value: db value: (listed at: 'dropped_at') value: '__commitReport') value: nil.
      listed := (manifest at: section) at: 'write_reports'.
      check value: section , ' __semanticWriteReports at version ' , (listed at: 'kept_at') printString , ' (kept)'
        value: ((rootAt value: db value: (listed at: 'kept_at') value: '__semanticWriteReports') items size)
        value: (listed at: 'reports') size].
    (listed := (manifest at: section) at: 'audit_reports' ifAbsent: [nil]) notNil ifTrue: [
      | replaced |
      replaced := Dictionary new.
      (rootAt value: db value: (listed at: 'replaced_at') value: '__semanticReports') items do: [:assoc |
        replaced at: assoc key put: (reportOf value: assoc value)].
      check value: section , ' __semanticReports at version ' , (listed at: 'replaced_at') printString , ' (replaced)'
        value: replaced value: (listed at: 'replaced')]].

  space close.
  dir deleteAll].

"Data types (D110). No vector holds one: the rc6 corpus found the case (tests/interop/rc6_corpus_dumps.sh,
 examples/tutorial/semantic/12_data_modules_and_notes.py). proto_db builds a record class for a data type of
 the stored catalog when a transaction or a snapshot starts (semantic/classes.py catalog_data_classes), so its
 verifier describes such a record as an object; PBNotation dataTypesOfCatalog: names those types and
 describeObject:dataTypes: describes the record so. The catalog here is built in memory, as proto_db stores
 one: entities by name, provenance a tuple whose first item names the data module."
entity := [:name :provenance :supertypes |
  | fields |
  fields := OrderedCollection with: 'type_name' -> name with: 'provenance' -> (PBTuple withAll: provenance).
  supertypes isNil ifFalse: [fields add: 'supertypes' -> (PBTuple withAll: supertypes)].
  PBCatalogEntity _unsavedWithState: (PBFrozenDict withAssociations: fields asArray)].
catalog := [:entities :withCode |
  | fields dictionary |
  dictionary := PBDictionary new.
  entities do: [:e | dictionary := dictionary setAt: (e at: 'type_name') value: e].
  fields := OrderedCollection with: 'modules' -> PBDictionary new with: 'module_set' -> (PBTuple withAll: #())
    with: 'entities' -> dictionary.
  withCode ifTrue: [fields add: 'code_entities' -> PBDictionary new].
  PBSemanticCatalog _unsavedWithState: (PBFrozenDict withAssociations: fields asArray)].
check value: 'the data types of a catalog'
  value: (PBNotation dataTypesOfCatalog: (catalog value: {
    entity value: 'erp.Opportunity' value: #('erp_model' 'data:sales_q3') value: nil.
    entity value: 'erp.SiteVisit' value: #('data:field_ops' 'stmt#1') value: nil.
    entity value: 'erp.Inspection' value: #('data:field_ops') value: #('erp.SiteVisit').
    entity value: 'erp.Survey' value: #('data:field_ops') value: #('erp.Opportunity').
    entity value: 'erp.Loop' value: #('data:field_ops') value: #('erp.Loop') } value: true)) asArray sorted
  value: #('erp.Inspection' 'erp.SiteVisit').
check value: 'a catalog without code_entities builds no data class'
  value: (PBNotation dataTypesOfCatalog: (catalog value: {
    entity value: 'erp.SiteVisit' value: #('data:field_ops') value: nil } value: false)) size
  value: 0.
check value: 'a value that is not a catalog has no data types' value: (PBNotation dataTypesOfCatalog: 7) size value: 0.
"A catalog proto_db's from_atoms refuses (a field of the wrong kind, ProtoCorruptionError): rc6 catches the error
 in _data_type_classes, builds no class and still reads and describes the database. Each catalog below declares
 the data type erp.SiteVisit and is wrong in one field."
malformed := [:label :entities :changes |
  | fields |
  fields := Dictionary new.
  (catalog value: entities value: true) state associations do: [:a | fields at: a key put: a value].
  changes do: [:a | fields at: a key put: a value].
  label -> (PBSemanticCatalog _unsavedWithState: (PBFrozenDict withAssociations: fields associations asArray))].
{ malformed value: 'supertypes an Integer'
    value: { PBCatalogEntity _unsavedWithState: (PBFrozenDict withAssociations: {
      'type_name' -> 'erp.SiteVisit'. 'provenance' -> (PBTuple withAll: #('data:field_ops')). 'supertypes' -> 7 }) }
    value: #().
  malformed value: 'supertypes a list'
    value: { PBCatalogEntity _unsavedWithState: (PBFrozenDict withAssociations: {
      'type_name' -> 'erp.SiteVisit'. 'provenance' -> (PBTuple withAll: #('data:field_ops'))
      . 'supertypes' -> (PBFrozenList withAll: #()) }) }
    value: #().
  malformed value: 'supertypes held as None'
    value: { PBCatalogEntity _unsavedWithState: (PBFrozenDict withAssociations: {
      'type_name' -> 'erp.SiteVisit'. 'provenance' -> (PBTuple withAll: #('data:field_ops')). 'supertypes' -> nil }) }
    value: #().
  malformed value: 'provenance a str'
    value: { PBCatalogEntity _unsavedWithState: (PBFrozenDict withAssociations: {
      'type_name' -> 'erp.SiteVisit'. 'provenance' -> 'data:field_ops' }) }
    value: #().
  malformed value: 'an entity that is an Integer'
    value: { entity value: 'erp.SiteVisit' value: #('data:field_ops') value: nil }
    value: { 'entities' -> ((PBDictionary new setAt: 'erp.SiteVisit' value: (entity value: 'erp.SiteVisit' value: #('data:field_ops') value: nil))
      setAt: 'erp.Other' value: 7) }.
  malformed value: 'code_entities a str'
    value: { entity value: 'erp.SiteVisit' value: #('data:field_ops') value: nil }
    value: { 'code_entities' -> 'none' }.
  malformed value: 'modules holding an entity'
    value: { entity value: 'erp.SiteVisit' value: #('data:field_ops') value: nil }
    value: { 'modules' -> (PBDictionary new setAt: 'base' value: (entity value: 'erp.Base' value: #() value: nil)) }.
  malformed value: 'module_set a str'
    value: { entity value: 'erp.SiteVisit' value: #('data:field_ops') value: nil }
    value: { 'module_set' -> 'base' } } do: [:case |
  | described |
  check value: 'a catalog with ' , case key , ' builds no data class'
    value: ([(PBNotation dataTypesOfCatalog: case value) size] on: Error do: [:e | e class name , ': ' , e messageText])
    value: 0.
  described := [(PBNotation describeDatabase: (CatalogVersion catalog: case value)) at: 'roots'. true]
    on: Error do: [:e | e class name , ': ' , e messageText].
  check value: 'a database whose catalog has ' , case key , ' is described' value: described value: true].
check value: 'the same catalog, well formed, declares the type'
  value: (PBNotation dataTypesOfCatalog: (catalog value: { entity value: 'erp.SiteVisit' value: #('data:field_ops') value: nil }
    value: true)) asArray
  value: #('erp.SiteVisit').
visit := PBOpaqueAtom _unsaved: (PBOpaqueAtom basicNew _setReferencedName: 'erp.SiteVisit')
  withState: (PBFrozenDict withAssociations: { 'minutes' -> 90 }) tag: nil.
visitAt := [:types | (PBNotation describeObject: (PBTuple withAll: { visit }) dataTypes: types) at: 'tuple'].
check value: 'a record of a data type is an object'
  value: (visitAt value: #('erp.SiteVisit'))
  value: (Vectors json parse: '[{"object":"erp.SiteVisit","attrs":[["minutes",{"int":"90"}]]}]').
check value: 'a record of another type stays opaque'
  value: (visitAt value: #('erp.Inspection'))
  value: (Vectors json parse: '[{"opaque":"erp.SiteVisit","attrs":[["minutes",{"int":"90"}]]}]').

"The data types accumulate across the databases of a space (dumpSpace:to:, D110): proto_db's record classes are
 process-global, and its verifier describes the databases in sorted order, so a type declared by the catalog of an
 earlier database is an object in a later one, never in an earlier one. A copy of rc4's polyglot space (database 'db',
 whose root 'holder' references records of polyglot.st.Order, a type protoBaseST has no class for) gains a database
 that declares polyglot.st.Order (DeclaringNotation): named 'a', it sorts before 'db', and the records are objects
 in db's dump; named 'z', after it, and they stay opaque."
accumulated := [:name |
  | opened dir space declaring dump holder |
  "rc4's polyglot space (format 4), which protoBaseST writes; rc6's is format 7, read only."
  Vectors edition: 'rc4'.
  opened := [openSpace value: 'polyglot_database'] ensure: [Vectors edition: 'rc6'].
  dir := opened at: 1. space := opened at: 2.
  declaring := space newDatabase: name.
  declaring newTransactionDo: [:t | t setRootObject: 'declares' value: (PBTuple withAll: #('polyglot.st.Order'))].
  dump := DeclaringNotation dumpSpace: space to: dir / 'dump.json'.
  holder := (((dump at: 'databases') at: 'db') at: 'roots') detect: [:pair | (pair at: 1) = 'holder'].
  space close.
  dir deleteAll.
  { (dump at: 'databases') keys asSortedCollection asArray.
    (Vectors json stringify: (holder at: 2)) includesSubstring: '"object":"polyglot.st.Order"'.
    (Vectors json stringify: (holder at: 2)) includesSubstring: '"opaque":"polyglot.st.Order"' }].
check value: 'a data type of database a, which sorts first, in db (databases, object, opaque)'
  value: (accumulated value: 'a') value: { #('a' 'db'). true. false }.
check value: 'a data type of database z, which sorts last, in db (databases, object, opaque)'
  value: (accumulated value: 'z') value: { #('db' 'z'). false. true }.

"The frozen space of proto_db 2.0.0rc4 (format 6), v6-catalog.json's contents."
frozen := (Import from: 'json') JSON parse: 'rc6/frozen/v6-catalog.json' asFileReference contents.
frozenDir := FileSystem temp / ('pbst-copy-' , Smalltalk pid printString , '-contents-frozen').
frozenDir deleteAll.
frozenDir ensureCreateDirectory.
(frozen at: 'files') keys do: [:name |
  (frozenDir / name) binaryContents: ('rc6/frozen/v6-catalog/' , name) asFileReference binaryContents].
frozenSpace := PBObjectSpace storage: (PBFileStorage path: frozenDir).
describeParts value: 'frozen v6-catalog' value: frozenSpace value: (frozen at: 'contents').
frozenSpace close.
frozenDir deleteAll.

failures do: [:each | ('FAIL ' , each) displayNl].
failures isEmpty
  ifTrue: [('rc6 contents ok (10 sections + frozen, ' , checked printString , ' parts checked)') displayNl]
  ifFalse: [('FAILED ' , failures size printString , ' of ' , checked printString , ' parts') displayNl. Smalltalk exit: 1].
