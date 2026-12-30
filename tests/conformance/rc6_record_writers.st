"EXPECT: rc6 record writers ok"
"The writers of the records of formats 5 to 8 (plan phase 5, Task 5; decision P5-5; Review Focus 2): byte parity
 with proto_db v2.0.0rc6, checked by bytes, never by decoding.

   A. the segments    every segment of the rc6 spaces parents_database, registry_database, catalog_database,
                      attribution_database, unknown_database, rules_database and reports_database is written again
                      by PBFileStorage pushAtom: from its records as decoded (references left unresolved), the
                      segment names injected (newSegmentId): each record lands at its listed offset, and each
                      segment is byte-identical to rc6's, header included: a segment's version is the version of its
                      first record and a record of a higher version starts a new segment (rc6 ruling R151, format
                      4 then 5, 6 or 8). This is rc6's test_a_space_without_catalog_keeps_v4_and_v5_bytes for the
                      parents and registry vectors (their bytes regenerate with formats 6 to 8 in the code)
   B. the records     every record of those spaces of a type of alias 22 to 39, and every DBObject record holding
                      parents, UNKNOWN or NO_VALUE, is rebuilt from its decoded value through the public
                      constructors (withFields:, PBObject withAll:parents:, PBAttribution fields:), given the
                      record's oid, and saved (PBFileStorage save:, PBAtom >> _saveInto:) into a copy of the space,
                      its references the stored records: the record written is byte-identical to rc6's; so is
                      every single-record vector of the catalog (statements, migrations, uml, keys and lifecycles,
                      identity and validity, lineage, rule levels, report examples), saved into a new space; the
                      segment that receives a record is at or above the record's version
   C. the features    rc6's payload_features and record_version of the bytes of every record written in A and B
                      equal PBFormat's (PBFormat featuresOf: an atom, featuresOfTag:state:hasParents: an envelope)
   D. the format rows rc6's parametrized feature cases of test_semantic_uml.py, test_semantic_value_types.py,
                      test_semantic_lineage.py, test_semantic_rules.py and test_semantic_migrations.py, each written
                      by protoBaseST and its bytes classified by rc6; the evolved fields of every catalog type equal
                      rc6's three lists (catalog.atoms.evolved_fields, format._EVOLVED_FIELDS by name and by alias)
   E. the spaces      spaces protoBaseST writes, each checked by rc6 (its verifier and identical dumps,
                      ../interop/_rc6_verify_dumps.sh, and its reading of every root, ../interop/_rc6_record_writers.sh
                      read): a DBObject holding UNKNOWN or NO_VALUE after a plain one (segments [4, 8], root 8, a
                      reader of format 7 refuses each with ProtoNotSupportedError, never ProtoCorruptionError); a space
                      without them (segments [4], root 7); a catalog record after a plain one (segments [4, 6], root
                      7, a reader of format 5 refuses it); a record with parents, a registry name and a stored record
                      (segments [4, 5]); a module list, a registry catalog and an attribution (segments [4, 5, 8],
                      root 8)

 A and B need only the vendored vectors; C, D and E need the rc6 interop venv: without it they are skipped, and the
 run ends with a SKIP line once A and B passed. Work directories are new mktemp -d trees under $WORK/scratch (the
 phase workspace) or ../interop/out, kept."
Import from: 'protobase'.
Import from: '_vectors'.

Object subclass: #FixedNames instanceVariableNames: 'names'.
FixedNames class >> on: anArray
  ^ self basicNew setNames: anArray.
FixedNames >> setNames: anArray
  names := Atom on: anArray.
FixedNames >> next
  | n |
  n := names value.
  names value: (n copyFrom: 2 to: n size) ifCurrent: n.
  ^ n first.

"A file storage whose new segments take the names it is given, in order (the seam newSegmentId)."
PBFileStorage subclass: #NamedSegmentsStorage instanceVariableNames: 'fixed'.
NamedSegmentsStorage >> useNames: anArray
  fixed := FixedNames on: anArray.
NamedSegmentsStorage >> newSegmentId
  ^ UUID fromBytes: fixed next.

(Vectors edition: 'rc6') edition.

| manifest failures checks check fail ran rowOk json scratch newDir rc6 venv sections copyOf recordBytes written
  segmentsOf payloadOf decode crossed rebuilt fileVectors stateOf featuresOfEnvelope versionOf entriesOf
  writeSpace rc6Read rc6Refuse verifyDumps segmentVersions oidOf hexList |
manifest := Vectors manifest.
failures := OrderedCollection new.
checks := 0.
ran := OrderedCollection new.
check := [:label :actual :expected |
  checks := checks + 1.
  ran add: label.
  actual = expected ifFalse: [failures add: label , ': expected ' , expected printString , ', got ' , actual printString]].
fail := [:label | checks := checks + 1. ran add: label. failures add: label].
"Whether every check whose label starts with one of the prefixes anArray passed, and at least one ran: the check of
 an rc6 test function this file ports (its checklist row), made of those checks."
rowOk := [:anArray |
  | mine |
  mine := [:label | anArray anySatisfy: [:prefix | label beginsWith: prefix]].
  (ran anySatisfy: mine) and: [(failures anySatisfy: mine) not]].
json := (Import from: 'json') JSON.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
newDir := [:label | (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/record-writers-' , label , '.XXXXXX' }) output trimSeparators].
venv := (OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode ~= 77.
rc6 := [:args | OSProcess run: 'bash' arguments: { '../interop/_rc6_record_writers.sh' } , args].
sections := #('parents_database' 'registry_database' 'catalog_database' 'attribution_database'
  'unknown_database' 'rules_database' 'reports_database').
"A copy of the space of aSection (its segments and space.root) in a new directory."
copyOf := [:aSection |
  | section dir |
  section := manifest at: aSection.
  dir := newDir value: ((section at: 'dir') asString copyReplaceAll: '/' with: '-').
  (((Vectors segmentsOf: aSection) collect: [:each | each at: 'segment']) copyWith: 'space.root') do: [:name |
    (FileReference path: dir , '/' , name) binaryContents: (Vectors bytesOf: (section at: 'dir') , '/' , name)].
  dir].
segmentsOf := [:aSection | Vectors segmentsOf: aSection].
"The framed bytes of the record anEntry lists in the segment bytes aByteArray."
recordBytes := [:aByteArray :anEntry | aByteArray copyFrom: (anEntry at: 'offset') + 1 to: (anEntry at: 'offset') + (anEntry at: 'size')].
"The ATOM payload of framed record bytes."
payloadOf := [:framed | framed copyFrom: PBRecordHeader byteSize + 1 to: framed size].
decode := [:payload :type | PBAtomEnvelope decode: payload expecting: type].
featuresOfEnvelope := [:envelope | PBFormat featuresOfTag: envelope tag state: envelope state hasParents: envelope parents notNil].
versionOf := [:features | PBFormat versionOfFeatures: features].
"The payloads written, for rc6's classification (C): { label. payload. PBFormat's features }."
crossed := OrderedCollection new.
hexList := [:aCollection | '[' , (',' join: (aCollection collect: [:each | '"' , (each at: 2) hex asLowercase , '"'])) , ']'].

"=== A. the segments, written again ============================================================"
sections do: [:name |
  | section dir storage names |
  section := manifest at: name.
  dir := newDir value: 'replay'.
  names := (segmentsOf value: name) collect: [:segment | ByteArray fromHex: ((segment at: 'segment') copyFrom: 1 to: 32)].
  storage := NamedSegmentsStorage path: dir.
  storage useNames: names.
  [(segmentsOf value: name) do: [:segment |
     | bytes |
     bytes := Vectors bytesOf: (section at: 'dir') , '/' , (segment at: 'segment').
     (segment at: 'records') do: [:entry |
       | framed envelope ptr |
       framed := recordBytes value: bytes value: entry.
       envelope := decode value: (payloadOf value: framed) value: (entry at: 'type').
       ptr := [storage pushAtom: envelope] on: Error do: [:e | e return: e class name , ': ' , e messageText].
       (ptr isKindOf: PBAtomPointer)
         ifFalse: [fail value: name , ' ' , (segment at: 'segment') , ':' , (entry at: 'offset') printString , ' push: ' , ptr]
         ifTrue: [
           check value: name , ' ' , (entry at: 'type') , ' at ' , (entry at: 'offset') printString , ' lands where rc6 wrote it'
             value: { ptr segmentHex. ptr offset } value: { (segment at: 'segment') copyFrom: 1 to: 32. entry at: 'offset' }.
           crossed add: { name , ' ' , (entry at: 'offset') printString. payloadOf value: framed. featuresOfEnvelope value: envelope }]]]]
    ensure: [storage flushSegment; close].
  (segmentsOf value: name) do: [:segment |
    | file |
    file := FileReference path: dir , '/' , (segment at: 'segment').
    file exists
      ifFalse: [fail value: name , ' segment ' , (segment at: 'segment') , ' was not written']
      ifTrue: [
        check value: name , ' segment ' , (segment at: 'segment') , ' is byte-identical to rc6''s (header and records)'
          value: file binaryContents sha256 hex
          value: (Vectors bytesOf: (section at: 'dir') , '/' , (segment at: 'segment')) sha256 hex.
        check value: name , ' segment ' , (segment at: 'segment') , ' header version'
          value: (PBSegmentHeader decode: file binaryContents) version value: (segment at: 'format')]]].

"=== B. the records, rebuilt from their decoded value and saved ================================="
"The atom rebuilt from the decoded envelope through the public constructors, given the record's oid."
rebuilt := [:envelope |
  | cls atom |
  cls := PBTypeRegistry classForTag: envelope tag.
  atom := cls == PBObject
    ifTrue: [PBObject withAll: envelope state associations parents: (envelope parents ifNil: [#()])]
    ifFalse: [
      cls == PBModuleList
        ifTrue: [PBModuleList modules: (envelope state at: 'modules')]
        ifFalse: [
          cls == PBRegistryCatalog
            ifTrue: [PBRegistryCatalog entries: (envelope state at: 'entries')]
            ifFalse: [cls withFields: envelope state associations]]].
  atom _publishOid: envelope oid.
  atom].
"Whether a record of anEntry is one the writers of this task write: a type of alias 22 to 39, or a DBObject
 holding parents or UNKNOWN or NO_VALUE."
written := [:envelope |
  | alias |
  alias := PBTypeRegistry aliasOf: (PBTypeRegistry nameOfTag: envelope tag).
  (alias notNil and: [alias between: 22 and: 39])
    or: [(PBTypeRegistry nameOfTag: envelope tag) = PBObject typeName
      and: [envelope parents notNil or: [envelope state associations anySatisfy: [:a | PBCodec _isAbsence: a value]]]]].
sections do: [:name |
  | section dir storage |
  section := manifest at: name.
  dir := copyOf value: name.
  storage := PBFileStorage path: dir.
  [(segmentsOf value: name) do: [:segment |
     | bytes |
     bytes := Vectors bytesOf: (section at: 'dir') , '/' , (segment at: 'segment').
     (segment at: 'records') do: [:entry |
       | framed pointer loaded atom ptr label |
       framed := recordBytes value: bytes value: entry.
       pointer := PBAtomPointer segment: (ByteArray fromHex: ((segment at: 'segment') copyFrom: 1 to: 32)) offset: (entry at: 'offset').
       loaded := storage loadAt: pointer expecting: (entry at: 'tag').
       (written value: loaded) ifTrue: [
         label := name , ' ' , (entry at: 'type') , ' at ' , (entry at: 'offset') printString.
         atom := [rebuilt value: loaded] on: Error do: [:e | fail value: label , ' rebuilt: ' , e class name , ': ' , e messageText. nil].
         atom notNil ifTrue: [
           ptr := [storage save: atom] on: Error do: [:e | e return: e class name , ': ' , e messageText].
           (ptr isKindOf: PBAtomPointer)
             ifFalse: [fail value: label , ' save: ' , ptr]
             ifTrue: [
               | segmentBytes again |
               storage flushSegment.
               segmentBytes := (FileReference path: dir , '/' , ptr segmentHex , '.seg') binaryContents.
               again := segmentBytes copyFrom: ptr offset + 1 to: (ptr offset + framed size min: segmentBytes size).
               check value: label , ' is written byte for byte as rc6 wrote it' value: again hex value: framed hex.
               check value: label , ': its segment is at or above its version'
                 value: (PBSegmentHeader decode: segmentBytes) version >= (versionOf value: (PBFormat featuresOf: atom)) value: true.
               crossed add: { label , ' (rebuilt)'. payloadOf value: again. PBFormat featuresOf: atom }]]]]]]
    ensure: [storage close]].
"The single-record vectors: references unresolved, saved into a new space."
fileVectors := OrderedCollection new.
{ 'statements' -> #('record_value'). 'migrations' -> #('record'). 'uml' -> #('record').
  'keys_lifecycles' -> #('record'). 'identity_validity' -> #('identified_relationship' 'validity_entity').
  'lineage' -> #('lineage_role'). 'rules_database' -> #('constraint_level').
  'reports_database' -> #('constraint_examples') } do: [:each |
  each value do: [:key | fileVectors add: { each key , '.' , key. (manifest at: each key) at: key }]].
[| dir storage |
 dir := newDir value: 'files'.
 storage := PBFileStorage path: dir.
 [fileVectors do: [:each |
    | entry payload envelope atom ptr |
    entry := each last.
    payload := Vectors bytesOf: (entry at: 'file').
    envelope := decode value: payload value: (entry at: 'type').
    atom := [rebuilt value: envelope] on: Error do: [:e | fail value: each first , ' rebuilt: ' , e class name , ': ' , e messageText. nil].
    atom notNil ifTrue: [
      ptr := [storage save: atom] on: Error do: [:e | e return: e class name , ': ' , e messageText].
      (ptr isKindOf: PBAtomPointer)
        ifFalse: [fail value: each first , ' save: ' , ptr]
        ifTrue: [
          | segmentBytes record |
          storage flushSegment.
          segmentBytes := (FileReference path: dir , '/' , ptr segmentHex , '.seg') binaryContents.
          record := (storage recordsOfSegment: ptr segmentHex) detect: [:r | (r at: 1) = ptr offset].
          check value: each first , ' is written byte for byte as the vector' value: (record at: 3) hex value: payload hex.
          check value: each first , ': its segment is at or above its version'
            value: (PBSegmentHeader decode: segmentBytes) version >= (versionOf value: (PBFormat featuresOf: atom)) value: true.
          crossed add: { each first. record at: 3. PBFormat featuresOf: atom }]]]]
   ensure: [storage close]] value.

venv ifFalse: [
  failures do: [:each | ('FAIL ' , each) displayNl].
  failures isEmpty ifFalse: ['failed' displayNl. Smalltalk exit: 1].
  ('ok ' , checks printString , ' (A and B)') displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); C, D and E not run' displayNl.
  Smalltalk exit: 0].

"=== D. the format rows: each case written by protoBaseST, classified by rc6 ======================"
"{ label. the envelope's tag. its state (Associations). what rc6's test asserts: #evolved (semantic_evolution among the
 features) or #catalog (the features are exactly catalog) }."
[| zero cases |
 zero := ByteArray new: 16.
 cases := {
   "test_semantic_uml.py::test_a_record_that_carries_an_addition_is_version_8"
   { 'uml addition 24 enumerations'. 24. { 'enumerations' -> 1 }. #evolved }.
   { 'uml addition 24 code_enumerations'. 24. { 'code_enumerations' -> 1 }. #evolved }.
   { 'uml addition 25 enumerations'. 25. { 'enumerations' -> (PBTuple withAll: #()) }. #evolved }.
   { 'uml addition 27 abstract'. 27. { 'abstract' -> true }. #evolved }.
   { 'uml addition 28 complete'. 28. { 'complete' -> true }. #evolved }.
   { 'uml addition 27 disjoint_with'. 27. { 'disjoint_with' -> (PBTuple withAll: #('x.Y')) }. #evolved }.
   { 'uml addition 29 enumeration'. 29. { 'enumeration' -> 'x.E' }. #evolved }.
   { 'uml addition 30 cardinality'. 30. { 'cardinality' -> '2..5' }. #evolved }.
   { 'uml addition 30 inverse_cardinality'. 30. { 'inverse_cardinality' -> '1..20' }. #evolved }.
   { 'uml addition 26 entity abstract'. 26. { 'entity' -> (PBFrozenDict withAssociations: { 'abstract' -> true }) }. #evolved }.
   "test_semantic_uml.py::test_a_record_without_the_additions_keeps_its_feature"
   { 'uml plain 30 legacy cardinalities'. 30. { 'cardinality' -> '1..*'. 'inverse_cardinality' -> 'many' }. #catalog }.
   { 'uml plain 26 entity meaning'. 26. { 'entity' -> (PBFrozenDict withAssociations: { 'meaning' -> 'm' }) }. #catalog }.
   { 'uml plain 27 type_name'. 27. { 'type_name' -> 'x.Y' }. #catalog }.
   "test_semantic_uml.py::test_a_record_that_carries_an_enforced_key_or_a_lifecycle_is_version_8"
   { 'uml lifecycle 29 transitions'. 29. { 'transitions' -> (PBFrozenDict withAssociations: { 'A' -> (PBTuple withAll: #('H')) }) }. #evolved }.
   { 'uml key 28 key_enforced'. 28. { 'key' -> (PBTuple withAll: #('order' 'product')). 'key_enforced' -> true }. #evolved }.
   { 'uml key 25 keys_enforced'. 25. { 'name' -> 'm'. 'version' -> '1'. 'keys_enforced' -> true }. #evolved }.
   "test_semantic_uml.py::test_a_described_key_keeps_its_feature"
   { 'uml described key 27'. 27. { 'key' -> (PBTuple withAll: #('name')) }. #catalog }.
   { 'uml described key 28'. 28. { 'key' -> (PBTuple withAll: #('order' 'product')) }. #catalog }.
   { 'uml described key 26 entity'. 26. { 'entity' -> (PBFrozenDict withAssociations: { 'kind' -> 'relationship'. 'key' -> (PBTuple withAll: #('n')) }) }. #catalog }.
   "test_semantic_value_types.py::test_a_record_that_carries_a_value_type_marker_is_version_8"
   { 'value type 29 value_type_enforced'. 29. { 'name' -> 'n'. 'kind' -> 'field'. 'value_type' -> 'int'. 'value_type_enforced' -> true }. #evolved }.
   { 'value type 25 value_types_enforced'. 25. { 'name' -> 'm'. 'version' -> '1'. 'value_types_enforced' -> true }. #evolved }.
   { 'value type 26 value_types_enforced'. 26. { 'module' -> 'data:m'. 'extends' -> 'a.T'. 'value_types_enforced' -> true }. #evolved } }.
 cases do: [:case |
   [| envelope features |
    envelope := PBAtomEnvelope tag: (case at: 2) oid: zero state: (PBFrozenDict withAssociations: (case at: 3)).
    features := PBFormat featuresOfTag: envelope tag state: envelope state hasParents: false.
    (case at: 4) == #evolved
      ifTrue: [check value: (case at: 1) , ': semantic_evolution is a feature' value: (features includes: 'semantic_evolution') value: true]
      ifFalse: [check value: (case at: 1) , ': the features are exactly catalog' value: features asArray value: #('catalog')].
    crossed add: { (case at: 1). envelope encode. features }]
     on: Error do: [:e | fail value: (case at: 1) , ': ' , e class name , ': ' , e messageText. e return: nil]]] value.

"test_semantic_lineage.py::test_a_role_bound_by_lineage_uses_semantic_evolution"
check value: 'a Role state bound by lineage is evolved'
  value: ((PBFormat featuresOfTag: 'proto_db.catalog.Role' state: (PBFrozenDict withAssociations: { 'binding' -> 'lineage' }) hasParents: false)
    includes: 'semantic_evolution') value: true.
check value: 'a Role state bound by version is not'
  value: ((PBFormat featuresOfTag: 'proto_db.catalog.Role' state: (PBFrozenDict withAssociations: { 'binding' -> 'version' }) hasParents: false)
    includes: 'semantic_evolution') value: false.
[[| lineage plain |
 lineage := PBCatalogRole withFields: { 'name' -> 'standing'. 'target' -> 'acme.ln.Price'. 'cardinality' -> 'one'. 'binding' -> 'lineage' }.
 plain := PBCatalogRole withFields: { 'name' -> 'quoted'. 'target' -> 'acme.ln.Price'. 'cardinality' -> 'one' }.
 check value: 'a Role bound by lineage: catalog and semantic_evolution' value: (PBFormat featuresOf: lineage) asArray value: #('catalog' 'semantic_evolution').
 check value: 'a plain Role: catalog' value: (PBFormat featuresOf: plain) asArray value: #('catalog').
 { 'lineage role' -> lineage. 'plain role' -> plain } do: [:each |
   crossed add: { each key. (PBAtomEnvelope _ofAtomTag: (PBAtom _tagOf: each value) oid: (ByteArray new: 16) state: each value state) encode.
     PBFormat featuresOf: each value }]] on: Error do: [:e | fail value: 'the lineage Role: ' , e class name , ': ' , e messageText. e return: nil]] value.

"test_semantic_rules.py::test_a_constraint_with_a_level_and_a_report_use_the_feature_semantic_evolution and
 test_semantic_migrations.py::test_a_migration_and_an_aliased_attribute_use_the_feature_semantic_evolution: the record's
 features, and those of a payload holding 0 in each of its fields (rc6's payload {name: 0 for name in record._state()})."
[[| expression plainConstraint levelled attribute plainAttribute migration zeroed |
 zeroed := [:record | PBAtomEnvelope _ofAtomTag: (PBAtom _tagOf: record) oid: (ByteArray new: 16)
   state: (PBFrozenDict withAssociations: (record state keys collect: [:k | k -> 0]))].
 expression := PBCatalogExpression withFields: { 'ast' -> { '>'. { 'attr'. 'n' }. { 'const'. 0 } } }.
 plainConstraint := PBCatalogConstraint withFields: { 'name' -> 'c'. 'scope' -> 'entity'. 'expression' -> expression. 'enforced' -> false }.
 levelled := PBCatalogConstraint withFields: { 'name' -> 'c'. 'scope' -> 'entity'. 'expression' -> expression. 'enforced' -> false. 'level' -> 'warned' }.
 attribute := PBCatalogAttribute withFields: { 'name' -> 'title'. 'kind' -> 'field'. 'value_type' -> 'str'. 'aliases' -> (PBTuple withAll: #('label')) }.
 plainAttribute := PBCatalogAttribute withFields: { 'name' -> 'label'. 'kind' -> 'field'. 'value_type' -> 'str' }.
 migration := PBMigration withFields: { 'op' -> 'rename'. 'state' -> 'declared'. 'from' -> plainAttribute. 'to' -> attribute.
   'conversion' -> (PBCatalogExpression withFields: { 'ast' -> #('attr' 'label') }) }.
 { { 'plain constraint'. plainConstraint. #('catalog'). 6 }. { 'levelled constraint'. levelled. #('catalog' 'semantic_evolution'). 8 }.
   { 'migration'. migration. #('semantic_evolution'). 8 }. { 'aliased attribute'. attribute. #('catalog' 'semantic_evolution'). 8 }.
   { 'plain attribute'. plainAttribute. #('catalog'). 6 } } do: [:case |
   | record envelope |
   record := case at: 2.
   check value: (case at: 1) , ': the record''s features' value: (PBFormat featuresOf: record) asArray value: (case at: 3).
   envelope := zeroed value: record.
   check value: (case at: 1) , ': the features of its zeroed payload' value: (featuresOfEnvelope value: envelope) asArray value: (case at: 3).
   check value: (case at: 1) , ': its version' value: (versionOf value: (featuresOfEnvelope value: envelope)) value: (case at: 4).
   crossed add: { (case at: 1) , ' (zeroed)'. envelope encode. featuresOfEnvelope value: envelope }]]
   on: Error do: [:e | fail value: 'the constraint and migration records: ' , e class name , ': ' , e messageText. e return: nil]] value.

"C and D: rc6 classifies the bytes protoBaseST wrote."
[| file out answers |
 file := (newDir value: 'features') , '/payloads.json'.
 (FileReference path: file) contents: (hexList value: crossed).
 out := rc6 value: { 'features'. file }.
 out exitCode = 0
   ifFalse: [fail value: 'rc6 features exited ' , out exitCode printString , ': ' , out errorOutput]
   ifTrue: [
     answers := json parse: out output trimSeparators.
     check value: 'rc6 classified every payload' value: answers size value: crossed size.
     (1 to: (answers size min: crossed size)) do: [:i |
       | mine |
       mine := (crossed at: i) at: 3.
       check value: ((crossed at: i) at: 1) , ': rc6''s features and version of the bytes'
         value: { mine asArray. versionOf value: mine } value: { ((answers at: i) at: 1) asArray. (answers at: i) at: 2 }]]] value.

"test_semantic_unknown.py::test_the_format_layer_and_the_catalog_name_the_same_attribute_fields and
 test_semantic_value_types.py::test_the_markers_agree_with_the_format: one list per catalog type, rc6's three."
[[| out answers |
 out := rc6 value: #('evolved').
 out exitCode = 0
   ifFalse: [fail value: 'rc6 evolved exited ' , out exitCode printString]
   ifTrue: [
     answers := json parse: out output trimSeparators.
     check value: 'rc6 lists every catalog type' value: answers size value: 16.
     answers keysAndValuesDo: [:typeName :lists |
       | sorted |
       "rc6's own lists name the same fields in two orders (atoms.evolved_fields and format._EVOLVED_FIELDS of an
        Entity and a Relationship): the fields are compared, sorted."
       sorted := [:anArray | (anArray asArray asSortedCollection: [:a :b | a <= b]) asArray].
       check value: typeName , ': PBFormat''s evolved fields are rc6''s three lists'
         value: { sorted value: (PBFormat evolvedFieldsOf: typeName). sorted value: (PBFormat evolvedFieldsOf: typeName). sorted value: (PBFormat evolvedFieldsOf: typeName) }
         value: { sorted value: (lists at: 'atoms'). sorted value: (lists at: 'format_name'). sorted value: (lists at: 'format_alias') }.
       check value: typeName , ': PBFormat''s evolved fields are in format._EVOLVED_FIELDS''s order'
         value: (PBFormat evolvedFieldsOf: typeName) value: (lists at: 'format_name') asArray]]]
  on: Error do: [:e | fail value: 'the evolved fields: ' , e class name , ': ' , e messageText. e return: nil]] value.

"=== E. spaces protoBaseST writes, checked by rc6 ================================================="
"Writes, in the space directory aDir, database 'db', one commit per block of aBlocks (each block given the transaction);
 answers aDir."
writeSpace := [:aDir :aBlocks |
  | space db |
  space := PBObjectSpace storage: (PBFileStorage path: aDir).
  [db := space newDatabase: 'db'.
   aBlocks do: [:block | db newTransactionDo: [:tr | block value: tr]]]
    ensure: [space close].
  aDir].
segmentVersions := [:aDir | ((aDir asFileReference files select: [:f | f basename endsWith: '.seg'])
  collect: [:f | (PBSegmentHeader decode: f binaryContents) version]) asArray sorted: [:a :b | a <= b]].
rc6Read := [:aDir :aLabel |
  | out |
  out := rc6 value: { 'read'. aDir. 'db' }.
  out exitCode = 0 ifTrue: [json parse: out output trimSeparators] ifFalse: [
    fail value: aLabel , ': rc6 read of ' , aDir , ' exited ' , out exitCode printString , ': ' , out errorOutput. nil]].
verifyDumps := [:aDir :aLabel |
  | out |
  out := OSProcess run: 'bash' arguments: { '../interop/_rc6_verify_dumps.sh'. aDir. aDir , '-verify'. aLabel }.
  check value: aLabel , ': rc6''s verifier accepts the space and its dump equals protoBaseST''s'
    value: { out exitCode. out output trimSeparators } value: { 0. '' }].
"A reader of format 7 (or 5) refuses: each read is ProtoNotSupportedError and never ProtoCorruptionError."
rc6Refuse := [:aDir :aVersion :aLabel |
  | answer |
  answer := (rc6 value: { 'refuse'. aDir. aVersion printString }).
  answer exitCode = 0
    ifFalse: [fail value: aLabel , ': rc6 refuse exited ' , answer exitCode printString , ': ' , answer errorOutput]
    ifTrue: [
      answer := json parse: answer output trimSeparators.
      ({ answer at: 'decode_root'. answer at: 'read_root' } , (answer at: 'headers') asArray) doWithIndex: [:each :i |
        check value: aLabel , ': a reader of format ' , aVersion printString , ' refuses read ' , i printString , ' cleanly'
          value: (each isNil ifTrue: [nil] ifFalse: [{ each at: 2. each at: 3 }]) value: #(true false)].
      check value: aLabel , ': the segments above ' , aVersion printString , ' are refused' value: (answer at: 'headers') size > 0 value: true]].

"test_semantic_unknown.py::test_a_version_7_reader_refuses_each_kind_cleanly"
{ 'unknown' -> PBUnknown default. 'novalue' -> PBNoValue default } do: [:each |
  [| dir read storage |
  dir := writeSpace value: (newDir value: each key) , '/space' value: {
    [:tr | tr setRootObject: 'plain' value: (PBObject withAll: { 'n' -> 1 })].
    [:tr | tr setRootObject: 'held' value: (PBObject withAll: { 'n' -> 2. 'v' -> each value })] }.
  check value: each key , ': the segments are 4 then 8' value: (segmentVersions value: dir) value: #(4 8).
  check value: each key , ': the root is version 8' value: (PBRootRecord decode: (FileReference path: dir , '/space.root') binaryContents) version value: 8.
  rc6Refuse value: dir value: 7 value: each key.
  read := rc6Read value: dir value: each key.
  read notNil ifTrue: [
    check value: each key , ': rc6 reads the value back as itself' value: ((read at: 'absent') at: 'held') value: (Dictionary new at: 'v' put: (each value == PBUnknown default ifTrue: ['UNKNOWN'] ifFalse: ['NO_VALUE']); yourself).
    check value: each key , ': rc6''s root version' value: (read at: 'root_version') value: 8.
    check value: each key , ': rc6''s verifier' value: (read at: 'verify') value: 0].
  verifyDumps value: dir value: each key.
  storage := PBObjectSpace storage: (PBFileStorage path: dir).
  [check value: each key , ': protoBaseST reads it back' value: (((storage openDatabase: 'db') newTransaction getRootObject: 'held') at: 'v') == each value value: true]
    ensure: [storage close]]
    on: Error do: [:e | fail value: each key , ': ' , e class name , ': ' , e messageText. e return: nil]].

"test_semantic_unknown.py::test_a_space_without_them_stays_below_version_8"
[[| dir |
 dir := writeSpace value: (newDir value: 'plain') , '/space' value: { [:tr | tr setRootObject: 'plain' value: (PBObject withAll: { 'n' -> 1. 'v' -> nil })] }.
 check value: 'a space without them: one segment of version 4' value: (segmentVersions value: dir) value: #(4).
 check value: 'a space without them: root 7' value: (PBRootRecord decode: (FileReference path: dir , '/space.root') binaryContents) version value: 7.
 verifyDumps value: dir value: 'plain']
  on: Error do: [:e | fail value: 'plain: ' , e class name , ': ' , e messageText. e return: nil]] value.

"test_catalog_atoms.py::test_a_v5_reader_refuses_a_v6_segment (the catalog record under a plain root: writing
 __semanticCatalog is the semantic layer's, Task 8)"
[[| dir read |
 dir := writeSpace value: (newDir value: 'catalog') , '/space' value: {
   [:tr | tr setRootObject: 'plain' value: (PBObject withAll: { 'n' -> 1 })].
   [:tr |
     | entity entities modules |
     entity := PBCatalogEntity withFields: { 'type_name' -> 't.x.T'. 'meaning' -> 'T'.
       'attributes' -> (PBTuple withAll: { PBCatalogAttribute withFields: { 'name' -> 'a'. 'kind' -> 'field'. 'value_type' -> 'str' } }) }.
     entities := tr newDictionary setAt: 't.x.T' value: entity.
     modules := tr newDictionary setAt: 'base' value: (PBCatalogModule withFields: { 'name' -> 'base'. 'version' -> '1' }).
     tr setRootObject: 'catalog' value: (PBSemanticCatalog withFields: { 'modules' -> modules. 'module_set' -> (PBTuple withAll: #('base')). 'entities' -> entities })] }.
 check value: 'a catalog record: segments 4 then 6' value: (segmentVersions value: dir) value: #(4 6).
 check value: 'a catalog record: root 7' value: (PBRootRecord decode: (FileReference path: dir , '/space.root') binaryContents) version value: 7.
 rc6Refuse value: dir value: 5 value: 'catalog'.
 read := rc6Read value: dir value: 'catalog'.
 read notNil ifTrue: [
   check value: 'catalog: rc6 reads a SemanticCatalog' value: (((read at: 'roots') at: 'catalog') at: 'catalog') value: 'proto_db.catalog.SemanticCatalog'.
   check value: 'catalog: rc6''s verifier' value: (read at: 'verify') value: 0].
 verifyDumps value: dir value: 'catalog']
  on: Error do: [:e | fail value: 'catalog: ' , e class name , ': ' , e messageText. e return: nil]] value.

"A record with parents: a registry name and a stored record."
[[| dir read |
 dir := writeSpace value: (newDir value: 'parents') , '/space' value: {
   [:tr | tr setRootObject: 'base' value: (PBObject withAll: { 'kind' -> 'base' })].
   [:tr | tr setRootObject: 'child' value: (PBObject withAll: { 'n' -> 1 } parents: { 'acme.sales.Order'. tr getRootObject: 'base' })] }.
 check value: 'parents: segments 4 then 5' value: (segmentVersions value: dir) value: #(4 5).
 read := rc6Read value: dir value: 'parents'.
 read notNil ifTrue: [
   | parents |
   parents := ((read at: 'roots') at: 'child') at: 'parents' ifAbsent: [#()].
   check value: 'parents: rc6 reads two parents, the name first' value: { parents size. parents first } value: { 2. Dictionary new at: 'str' put: 'acme.sales.Order'; yourself }.
   check value: 'parents: the second is the stored record' value: (((parents at: 2) at: 'object' ifAbsent: [nil])) value: PBObject typeName.
   check value: 'parents: rc6''s verifier' value: (read at: 'verify') value: 0].
 verifyDumps value: dir value: 'parents']
  on: Error do: [:e | fail value: 'parents: ' , e class name , ': ' , e messageText. e return: nil]] value.

"A module list, a registry catalog and an attribution, under plain roots (installs and the commit's attribution are
 Tasks 6 and 7)."
[[| dir read |
 dir := writeSpace value: (newDir value: 'registry') , '/space' value: {
   [:tr | tr setRootObject: 'plain' value: (PBObject withAll: { 'n' -> 1 })].
   [:tr |
     tr setRootObject: 'modules' value: (PBModuleList modules: { #('base' #()). { 'acme_sales'. #('base') } }).
     tr setRootObject: 'entries' value: (PBRegistryCatalog entries: (tr newDictionary setAt: 'acme.sales.Order'
       value: (PBObject withAll: { 'label' -> 'Order' } parents: #('acme.sales.Order'))))].
   [:tr | tr setRootObject: 'who' value: (PBAttribution fields: { 'source' -> 'crm:lead/4411'. 'agent' -> 'ann'. 'activity' -> 'load' })] }.
 check value: 'registry and attribution: segments 4, 5 and 8' value: (segmentVersions value: dir) value: #(4 5 8).
 check value: 'registry and attribution: root 8' value: (PBRootRecord decode: (FileReference path: dir , '/space.root') binaryContents) version value: 8.
 read := rc6Read value: dir value: 'registry and attribution'.
 read notNil ifTrue: [
   check value: 'rc6 reads the attribution' value: ((read at: 'attribution') at: 'who')
     value: (Dictionary new at: 'agent' put: 'ann'; at: 'activity' put: 'load'; at: 'source' put: 'crm:lead/4411'; yourself).
   check value: 'rc6 reads a ModuleList' value: (((read at: 'roots') at: 'modules') at: 'registry') value: 'proto_db.registry.ModuleList'.
   check value: 'rc6 reads a Catalog' value: (((read at: 'roots') at: 'entries') at: 'registry') value: 'proto_db.registry.Catalog'.
   check value: 'registry and attribution: rc6''s verifier' value: (read at: 'verify') value: 0].
 verifyDumps value: dir value: 'registry']
  on: Error do: [:e | fail value: 'registry and attribution: ' , e class name , ': ' , e messageText. e return: nil]] value.

"=== the rc6 test functions this file ports (tests/unit/semantic_checklist.tsv, migrations_checklist.tsv): each passes
 when every check it is made of passed ==="
check value: 'rc6 test_a_space_without_catalog_keeps_v4_and_v5_bytes' value: (rowOk value: #('parents_database' 'registry_database')) value: true.
check value: 'rc6 test_a_v5_reader_refuses_a_v6_segment' value: (rowOk value: #('catalog:' 'a catalog record')) value: true.
check value: 'rc6 test_a_version_7_reader_refuses_each_kind_cleanly' value: (rowOk value: #('unknown:' 'novalue:')) value: true.
check value: 'rc6 test_a_space_without_them_stays_below_version_8' value: (rowOk value: #('a space without them' 'plain:')) value: true.
check value: 'rc6 test_the_format_layer_and_the_catalog_name_the_same_attribute_fields'
  value: (rowOk value: #('proto_db.catalog.Attribute:' 'rc6 lists every catalog type')) value: true.
check value: 'rc6 test_the_markers_agree_with_the_format' value: (rowOk value: #('proto_db.catalog.' 'rc6 lists every catalog type')) value: true.
check value: 'rc6 test_a_role_bound_by_lineage_uses_semantic_evolution'
  value: (rowOk value: #('a Role state bound by' 'a Role bound by lineage' 'a plain Role' 'lineage role' 'plain role')) value: true.
check value: 'rc6 test_a_constraint_with_a_level_and_a_report_use_the_feature_semantic_evolution'
  value: (rowOk value: #('plain constraint' 'levelled constraint')) value: true.
check value: 'rc6 test_a_migration_and_an_aliased_attribute_use_the_feature_semantic_evolution'
  value: (rowOk value: #('migration' 'aliased attribute' 'plain attribute')) value: true.
check value: 'rc6 test_a_record_that_carries_an_addition_is_version_8' value: (rowOk value: #('uml addition')) value: true.
check value: 'rc6 test_a_record_without_the_additions_keeps_its_feature' value: (rowOk value: #('uml plain')) value: true.
check value: 'rc6 test_a_record_that_carries_an_enforced_key_or_a_lifecycle_is_version_8' value: (rowOk value: #('uml lifecycle' 'uml key')) value: true.
check value: 'rc6 test_a_described_key_keeps_its_feature' value: (rowOk value: #('uml described key')) value: true.
check value: 'rc6 test_a_record_that_carries_a_value_type_marker_is_version_8' value: (rowOk value: #('value type')) value: true.

failures do: [:each | ('FAIL ' , each) displayNl].
failures isEmpty
  ifTrue: [('rc6 record writers: ' , checks printString , ' checks') displayNl. 'rc6 record writers ok' displayNl]
  ifFalse: ['failed' displayNl]
