"EXPECT: ok 77"
"The version mark of the precondition model (phase 4, Task 17; proto_db v2.0.0rc6 spec R50, R52, R59, R63;
 Review Focus 5; ported from rc6 tests/unit/test_format_v7.py, test_format.py and test_format_features.py).

 Every root protoBaseST publishes is version max(7, the replaced root's version, the highest segment version
 it wrote) (PBFormat rootVersionOver:, rc6 format.py:246-262 root_version and next_root_version); protoBaseST
 writes a segment at the version of its first record (R151), so a segment header stays 4 for format-4 records
 (the spaces of this file; records of formats 5 to 8 are tests/conformance/rc6_record_writers.st's).
 The upgrade is one-way: a root is never lower than the root it replaces, and PBFileStorage replaceRoot:
 refuses a record below the current root's version. Cases: a new space (its first root and a commit: 7, the
 segment headers 4); a version-4 space (SpaceBuilder, written by hand as protoBaseST 0.5.0 and rc4 write
 one) committed to: 7, its segments' bytes unchanged; a version-7 space (rc6's catalog vector): a second
 commit is accepted (pre-flight F6), 7; a version-8 space (rc6's attribution vector): 8, never lowered;
 replaceRoot: of a lower version refused; the frozen version-6 space of rc6 (written by rc4) opens without
 migration and its first commit publishes 7 (R52); a cluster round's root is version 7 on a version-4 or
 version-7 base (Task 19; it stayed 4 until then, pre-flight F7). The patched-constant cases of rc6 (a reader limited to versions 2 to 6, the root floor
 lowered to 4) redefine the PBFormat methods for the check and restore them (as rc6's mock.patch and
 monkeypatch do)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_spaces'.

"The cluster round's build, with stubs (as round_build_refused.st): a base record, an entry, a stamp."
Object subclass: #F7StubStorage.
F7StubStorage >> save: aRoot
  ^ PBAtomPointer segment: (ByteArray withAll: ((1 to: 16) collect: [:i | 1])) offset: 26.
"A stub writes no segment: the version of a segment of format-4 records (the round's read, PBFileStorage >>
 _pbWrittenVersion)."
F7StubStorage >> _pbWrittenVersion
  ^ PBFormat writeVersion.
Object subclass: #F7StubPublisher.
F7StubPublisher >> _build: aToken on: aRecord stamp: aStamp
  ^ nil.
Object subclass: #F7StubBuild instanceVariableNames: 'record'.
F7StubBuild >> record: aRecord
  record := aRecord.
F7StubBuild >> record
  ^ record.
F7StubBuild >> entry
  ^ self.
F7StubBuild >> token
  ^ self.
F7StubBuild >> isConfirmation
  ^ false.
F7StubBuild >> stamp
  ^ { 7. 3 }.
F7StubBuild >> base
  ^ self.
Object subclass: #F7StubCoordinator.
F7StubCoordinator >> _writeRefusal
  ^ nil.
PBClusterRound subclass: #F7StubRound instanceVariableNames: 'stubStorage'.
F7StubRound >> setStorage: aStorage publisher: aPublisher coordinator: aCoordinator
  stubStorage := aStorage.
  publisher := aPublisher.
  coordinator := aCoordinator.
F7StubRound >> storage
  ^ stubStorage.

| c base n fresh copy rootVersion headers prefixes unchanged space db dir tr b ref v6 v6dir describe
  contents read written frozenRoot round labeled rec seg data storage cur aliases pair |
c := Check new.
base := FileSystem temp / ('pbst-root-format7-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
base ensureCreateDirectory.
n := 0.
fresh := [n := n + 1. (base / ('d' , n printString)) ensureCreateDirectory; yourself].
copy := [:aSource | | d | d := fresh value. aSource asFileReference files do: [:f | f copyTo: d / f basename]. d].
"The version written in the bytes of space.root (PBRootRecord decode: keeps the version read)."
rootVersion := [:aDir | (PBRootRecord decode: (aDir / 'space.root') binaryContents) version].
"The versions of the segment headers of aDir, as a sorted Array without repeats."
headers := [:aDir | ((aDir files select: [:f | f basename endsWith: '.seg'])
  collect: [:f | (PBSegmentHeader decode: f binaryContents) version]) asSet asArray sorted: [:x :y | x <= y]].
"The bytes of every segment of aDir, by name; unchanged: whether each segment of aPrefixes still starts with them."
prefixes := [:aDir | (aDir files select: [:f | f basename endsWith: '.seg']) collect: [:f | f basename -> f binaryContents]].
unchanged := [:aDir :aPrefixes | aPrefixes allSatisfy: [:each |
  | now |
  now := (aDir / each key) binaryContents.
  now size >= each value size and: [(now copyFrom: 1 to: each value size) = each value]]].

"=== the constants (rc6 test_format_v7 test_constants, test_format test_constants, test_format_features
 test_the_parents_feature_is_version_5_and_plain_data_stays_4) ==="
c that: 'rc6 test_constants: FORMAT_VERSION 8 (the highest version read)' is: PBFormat readableVersions last equals: 8.
c that: 'rc6 test_constants: FEATURE_VERSIONS preconditions is 7' is: (PBFormat featureVersions at: 'preconditions') equals: 7.
c that: 'rc6 test_constants: ROOT_WRITE_VERSION 7' is: PBFormat rootWriteVersion equals: 7.
c that: 'rc6 test_constants: READABLE_FORMAT_VERSIONS 2 to 8' is: PBFormat readableVersions equals: #(2 3 4 5 6 7 8).
c that: 'rc6 test_constants: WRITE_FORMAT_VERSION 4 (segments keep their lowest sufficient version)'
  is: PBFormat writeVersion equals: 4.
c that: 'rc6 test_format test_constants: SEGMENT_MAGIC' is: PBSegmentHeader magic equals: #[80 68 66 50 83 69 71 0].
c that: 'rc6 test_format test_constants: RECORD_MAGIC and RECORD_HEADER_SIZE 15'
  is: { PBRecordHeader magic. PBRecordHeader byteSize } equals: { #[16rC1 16rD2]. 15 }.
c that: 'rc6 test_format test_constants: RecordKind ATOM 1 and BLOB 2'
  is: { PBRecordHeader atomKind. PBRecordHeader blobKind } equals: #(1 2).
c that: 'rc6 test_the_parents_feature_is_version_5_and_plain_data_stays_4: FEATURE_VERSIONS'
  is: ((PBFormat featureVersions associations collect: [:a | a key -> a value]) asArray sorted: [:x :y | x key <= y key])
  equals: { 'catalog' -> 6. 'parents' -> 5. 'preconditions' -> 7. 'registry' -> 5. 'semantic_evolution' -> 8 }.
c that: 'rc6 test_the_parents_feature_is_version_5_and_plain_data_stays_4: write_version'
  is: ({ #(). #('parents'). #('registry'). #('catalog'). #('catalog' 'parents') } collect: [:f | PBFormat versionOfFeatures: f])
  equals: #(4 5 5 6 6).

"=== rc6 test_the_registry_types_of_the_format_are_the_builtin_aliases ==="
aliases := [:feature :types | { types collect: [:t | { PBTypeRegistry nameOfTag: t value. PBTypeRegistry aliasOf: t key. PBFormat featureOfTypeAlias: t value }].
  types collect: [:t | { t key. t value. feature }] }].
pair := aliases value: 'registry' value: { 'proto_db.registry.ModuleList' -> 22. 'proto_db.registry.Catalog' -> 23 }.
c that: 'rc6 test_the_registry_types_of_the_format_are_the_builtin_aliases: registry' is: pair first equals: pair last.
pair := aliases value: 'catalog' value: { 'proto_db.catalog.SemanticCatalog' -> 24. 'proto_db.catalog.Module' -> 25.
  'proto_db.catalog.Extension' -> 26. 'proto_db.catalog.Entity' -> 27. 'proto_db.catalog.Relationship' -> 28.
  'proto_db.catalog.Attribute' -> 29. 'proto_db.catalog.Role' -> 30. 'proto_db.catalog.Intent' -> 31.
  'proto_db.catalog.Constraint' -> 32. 'proto_db.catalog.Expression' -> 33. 'proto_db.catalog.IntentRecord' -> 34 }.
c that: 'rc6 test_the_registry_types_of_the_format_are_the_builtin_aliases: catalog' is: pair first equals: pair last.
pair := aliases value: 'semantic_evolution' value: { 'proto_db.catalog.Attribution' -> 35. 'proto_db.catalog.Statement' -> 36.
  'proto_db.catalog.ValidationReport' -> 37. 'proto_db.catalog.Migration' -> 38. 'proto_db.catalog.Enumeration' -> 39 }.
c that: 'rc6 test_the_registry_types_of_the_format_are_the_builtin_aliases: semantic_evolution' is: pair first equals: pair last.

"=== the features of a record (rc6 test_format_features) ==="
{ PBUnknown default. PBNoValue default } do: [:absence |
  | state |
  state := PBFrozenDict withAssociations: { 'name' -> 'Ann'. 'score' -> absence }.
  c that: 'rc6 test_a_record_holding_an_unknown_kind_uses_semantic_evolution: payload_features and atom_version'
    is: { PBFormat featuresOfTag: 'app.Customer' state: state hasParents: false.
      PBFormat versionOfFeatures: (PBFormat featuresOfTag: 'app.Customer' state: state hasParents: false) }
    equals: { #('semantic_evolution'). 8 }.
  c that: 'rc6 test_a_record_holding_an_unknown_kind_uses_semantic_evolution: with parents'
    is: (PBFormat featuresOfTag: 'app.Customer' state: state hasParents: true) equals: #('parents' 'semantic_evolution')].
c that: 'rc6 test_only_a_top_level_attribute_value_counts_and_other_records_keep_their_version'
  is: ([:features | { features. PBFormat versionOfFeatures: features }] value: (PBFormat featuresOfTag: 'app.Customer'
    state: (PBFrozenDict withAssociations: { 'name' -> 'Ann'. 'score' -> PBMissing default.
      'tags' -> (PBFrozenList withAll: { PBUnknown default }) }) hasParents: false))
  equals: { #(). 4 }.
c that: 'rc6 test_an_attribute_record_that_opts_in_is_version_8'
  is: { PBFormat featuresOfTag: 29 state: (PBFrozenDict withAssociations: { 'name' -> 'tax_id'. 'kind' -> 'field'.
      'value_type' -> 'str'. 'unknown_allowed' -> true }) hasParents: false.
    PBFormat featuresOfTag: 29 state: (PBFrozenDict withAssociations: { 'name' -> 'tax_id'. 'kind' -> 'field'.
      'value_type' -> 'str' }) hasParents: false }
  equals: { #('catalog' 'semantic_evolution'). #('catalog') }.

"=== rc6 test_root_version_is_never_lower_than_7 ==="
c that: 'rc6 test_root_version_is_never_lower_than_7: no previous root' is: (PBFormat rootVersionOver: { 0. 4 }) equals: 7.
c that: 'rc6 test_root_version_is_never_lower_than_7: over a version-4 root' is: (PBFormat rootVersionOver: { 4. 4 }) equals: 7.
c that: 'the root version over a version-8 root is 8 (never lowered)' is: (PBFormat rootVersionOver: { 8. 4 }) equals: 8.
c that: 'the root version over written version-5 segments is 7' is: (PBFormat rootVersionOver: { 4. 5 }) equals: 7.
c that: 'a version outside the readable ones is refused' signals: PBValidationError during: [PBFormat rootVersionOver: { 9 }].

"=== rc6 test_new_root_is_version_7 ==="
dir := fresh value.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
[db := space newDatabase: 'db'.
 c that: 'rc6 test_new_root_is_version_7: the first root (new_database) is 7' is: (rootVersion value: dir) equals: 7.
 db run: [:t | t setRootObject: 'n' value: 1].
 c that: 'rc6 test_new_root_is_version_7: a commit publishes 7' is: (rootVersion value: dir) equals: 7.
 db run: [:t | t setRootObject: 'n' value: 2].
 c that: 'a second commit on the new space publishes 7' is: (rootVersion value: dir) equals: 7.
 c that: 'and reads back' is: (db newTransaction getRootObject: 'n') equals: 2]
  ensure: [space close].
c that: 'rc6 test_new_root_is_version_7: every segment header is 4' is: (headers value: dir) equals: #(4).

"=== a version-4 space (written by hand, as protoBaseST 0.5.0 and proto_db rc4 write one) ==="
dir := fresh value.
b := SpaceBuilder segment: (ByteArray withAll: ((1 to: 16) collect: [:i | 16r4a])).
ref := b spaceWithDatabase: 'db' roots: { 'kept' -> 'v4' } mutables: #() oids: 100.
b writeTo: dir root: ref.
c that: 'the hand-written space is version 4' is: { rootVersion value: dir. headers value: dir } equals: #(4 #(4)).
data := prefixes value: dir.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
[db := space openDatabase: 'db'.
 db run: [:t | t setRootObject: 'n' value: 1].
 c that: 'v4: the first commit publishes 7 (one-way upgrade)' is: (rootVersion value: dir) equals: 7.
 db run: [:t | t setRootObject: 'n' value: 2].
 c that: 'v4: the next commit stays 7' is: (rootVersion value: dir) equals: 7.
 tr := db newTransaction.
 c that: 'v4: the data reads back' is: { tr getRootObject: 'kept'. tr getRootObject: 'n' } equals: #('v4' 2)]
  ensure: [space close].
c that: 'v4: every segment header is still 4' is: (headers value: dir) equals: #(4).
c that: 'v4: the existing segment bytes are unchanged (no migration)' isTrue: (unchanged value: dir value: data).

"=== a version-7 space written by proto_db v2.0.0rc6 (pre-flight F6: the second commit) ==="
dir := copy value: '../conformance/rc6/vectors/catalog/space'.
c that: 'v7: the rc6 catalog space is version 7' is: (rootVersion value: dir) equals: 7.
data := prefixes value: dir.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
[db := space openDatabase: space listDatabases first.
 db run: [:t | t setRootObject: 'first' value: 1].
 c that: 'v7: the first commit is accepted and publishes 7' is: (rootVersion value: dir) equals: 7.
 db run: [:t | t setRootObject: 'second' value: 2].
 c that: 'v7: a second commit on a v7 space is accepted (pre-flight F6)' is: (rootVersion value: dir) equals: 7.
 tr := db newTransaction.
 c that: 'v7: both commits read back' is: { tr getRootObject: 'first'. tr getRootObject: 'second' } equals: #(1 2)]
  ensure: [space close].
"Only the segments protoBaseST added are checked: the rc6 space already holds a version-4 segment (and a
 version-6 one), so a check over every header could not see a new segment written at the root's version."
c that: 'v7: the segments protoBaseST added are version 4 (at least one)'
  is: ([:names | ((dir files select: [:f | (f basename endsWith: '.seg') and: [(names includes: f basename) not]])
      collect: [:f | (PBSegmentHeader decode: f binaryContents) version]) asSet asArray]
    value: (data collect: [:p | p key]))
  equals: #(4).
c that: 'v7: the existing segment bytes are unchanged' isTrue: (unchanged value: dir value: data).

"=== a version-8 space written by proto_db v2.0.0rc6: its root is never lowered ==="
dir := copy value: '../conformance/rc6/vectors/attribution/space'.
c that: 'v8: the rc6 attribution space is version 8' is: (rootVersion value: dir) equals: 8.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
[db := space openDatabase: space listDatabases first.
 db run: [:t | t setRootObject: 'written' value: 1].
 c that: 'v8: a commit publishes 8, never 7 or 4' is: (rootVersion value: dir) equals: 8.
 space newDatabase: 'other'.
 c that: 'v8: newDatabase: publishes 8 too' is: (rootVersion value: dir) equals: 8.
 c that: 'v8: the commit reads back' is: (db newTransaction getRootObject: 'written') equals: 1]
  ensure: [space close].

"=== the one-way rule at the storage: replaceRoot: refuses a record below the current version ==="
storage := PBFileStorage path: dir pathString.
[cur := storage readRoot.
 storage tryLockRoot.
 data := (dir / 'space.root') binaryContents.
 c that: 'replaceRoot: of a version-7 record over a version-8 root is refused' signals: PBValidationError
   containing: 'version 7' during: [storage replaceRoot: (PBRootRecord version: 7 segment: cur segment offset: cur offset epoch: cur epoch + 1)].
 c that: 'replaceRoot: of a version-4 record over a version-8 root is refused' signals: PBValidationError
   containing: 'version 4' during: [storage replaceRoot: (PBRootRecord segment: cur segment offset: cur offset epoch: cur epoch + 1)].
 c that: 'space.root is byte-identical after the refusals' is: (dir / 'space.root') binaryContents equals: data.
 c that: 'replaceRoot: of the same version is published' is: (storage replaceRoot: (PBRootRecord version: 8
   segment: cur segment offset: cur offset epoch: cur epoch + 1)) version equals: 8.
 storage unlockRoot]
  ensure: [storage close].
c that: 'PBRootRecord version:segment:offset:epoch: refuses a version outside the readable ones'
  signals: PBValidationError during: [PBRootRecord version: 9 segment: (ByteArray new: 16) offset: 26 epoch: 1].
c that: 'PBRootRecord version:segment:offset:epoch: refuses version 2, which it cannot encode (encode writes at least 4)'
  signals: PBValidationError containing: 'not 2' during: [PBRootRecord version: 2 segment: (ByteArray new: 16) offset: 26 epoch: 1].
c that: 'PBRootRecord version:segment:offset:epoch: refuses version 3, which it cannot encode'
  signals: PBValidationError containing: 'not 3' during: [PBRootRecord version: 3 segment: (ByteArray new: 16) offset: 26 epoch: 1].
c that: 'PBRootRecord version:segment:offset:epoch: encodes version 4 as given'
  is: (PBRootRecord decode: (PBRootRecord version: 4 segment: (ByteArray new: 16) offset: 26 epoch: 1) encode) version equals: 4.
c that: 'PBRootRecord version:segment:offset:epoch: encodes the version given'
  is: (PBRootRecord decode: (PBRootRecord version: 7 segment: (ByteArray new: 16) offset: 26 epoch: 1) encode) version equals: 7.

"=== rc6 test_frozen_v6_fixture_is_unchanged and test_space_written_by_rc4_opens_without_migration (R52) ==="
v6 := (Import from: 'json') JSON parse: '../conformance/rc6/frozen/v6-catalog.json' asFileReference contents.
v6dir := '../conformance/rc6/frozen/v6-catalog' asFileReference.
c that: 'rc6 test_frozen_v6_fixture_is_unchanged: the file digests'
  is: ((v6dir files collect: [:f | f basename -> f binaryContents sha256 hex asLowercase]) asArray sorted: [:x :y | x key <= y key])
  equals: (((v6 at: 'files') associations collect: [:a | a key -> a value]) asArray sorted: [:x :y | x key <= y key]).
c that: 'rc6 test_frozen_v6_fixture_is_unchanged: the root version is 6'
  is: { rootVersion value: v6dir. v6 at: 'root_version' } equals: #(6 6).
contents := v6 at: 'contents'.
"The parts of PBNotation describeDatabase: (rc6 describe_database) of the current version of db in aSpace:
 { roots (name -> description, by name). mutables. indexes. origin }."
describe := [:aSpace |
  | snap |
  snap := (aSpace openDatabase: 'db') newTransaction.
  { (snap rootNames asArray collect: [:name | { name. PBNotation describeObject: (snap getRootObject: name) }]).
    PBNotation describeMutables: snap. PBNotation describeIndexes: snap. PBNotation describeOrigin: snap }].
dir := copy value: v6dir pathString.
data := prefixes value: dir.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
[read := describe value: space.
 c that: 'rc6 test_space_written_by_rc4_opens_without_migration: the contents read as written'
   is: read equals: { contents at: 'roots'. contents at: 'mutables'. contents at: 'indexes'. contents at: 'origin' }.
 c that: 'rc6 test_space_written_by_rc4_opens_without_migration: a read publishes nothing' is: (rootVersion value: dir) equals: 6.
 db := space openDatabase: 'db'.
 db run: [:t | t setRootObject: 'v7_mark' value: 1].
 c that: 'rc6 test_space_written_by_rc4_opens_without_migration: the first commit publishes 7' is: (rootVersion value: dir) equals: 7.
 c that: 'rc6 test_space_written_by_rc4_opens_without_migration: the mark reads back'
   is: (db newTransaction getRootObject: 'v7_mark') equals: 1]
  ensure: [space close].
c that: 'rc6 test_space_written_by_rc4_opens_without_migration: no segment was rewritten' isTrue: (unchanged value: dir value: data).
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
[read := describe value: space.
 c that: 'rc6 test_space_written_by_rc4_opens_without_migration: the mark reads back after a reopen'
   is: ((space openDatabase: 'db') newTransaction getRootObject: 'v7_mark') equals: 1]
  ensure: [space close].
written := (contents at: 'roots') reject: [:pair | (pair at: 1) = '__intentLog'].
c that: 'rc6 test_space_written_by_rc4_opens_without_migration: every root reads back as written but the leftover __intentLog (R55)'
  is: ((read at: 1) reject: [:pair | (pair at: 1) = 'v7_mark']) equals: written.
c that: 'rc6 test_space_written_by_rc4_opens_without_migration: the mutables, indexes and origin are unchanged'
  is: (read copyFrom: 2 to: 4) equals: { contents at: 'mutables'. contents at: 'indexes'. contents at: 'origin' }.

"=== rc6 test_writer_without_version_7_rejected: a reader of versions 2 to 6 refuses a version-7 root ==="
dir := fresh value.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
[(space newDatabase: 'db') run: [:t | t setRootObject: 'n' value: 1]] ensure: [space close].
data := (dir / 'space.root') binaryContents.
frozenRoot := (v6dir / 'space.root') binaryContents.
PBFormat class >> readableVersions
  ^ #(2 3 4 5 6).
c that: 'rc6 test_writer_without_version_7_rejected: decode_root refuses' signals: PBNotSupportedError during: [PBRootRecord decode: data].
c that: 'rc6 test_writer_without_version_7_rejected: the storage refuses the space it opens' signals: PBNotSupportedError during: [
  | st | st := PBFileStorage path: dir pathString. [st readRoot] ensure: [st close]].
c that: 'rc6 test_writer_without_version_7_rejected: a version-6 root still opens' is: (PBRootRecord decode: frozenRoot) version equals: 6.
PBFormat class >> readableVersions
  ^ #(2 3 4 5 6 7 8).
c that: 'rc6 test_writer_without_version_7_rejected: the root decodes as 7' is: (PBRootRecord decode: data) version equals: 7.

"=== rc6 test_a_root_is_v4_until_the_space_writes_v5_and_stays_v5_after and
 test_the_next_root_version_is_the_space_version: the rule below the root floor (the floor patched to 4) ==="
PBFormat class >> rootWriteVersion
  ^ 4.
c that: 'rc6 test_the_next_root_version_is_the_space_version: no previous root' is: (PBFormat rootVersionOver: { 0. 4 }) equals: 4.
c that: 'rc6 test_the_next_root_version_is_the_space_version: never lower than the base' is: (PBFormat rootVersionOver: { 5. 4 }) equals: 5.
c that: 'rc6 test_the_next_root_version_is_the_space_version: the space written version' is: (PBFormat rootVersionOver: { 4. 5 }) equals: 5.
dir := fresh value.
b := SpaceBuilder segment: (ByteArray withAll: ((1 to: 16) collect: [:i | 16r4b])).
ref := b spaceWithDatabase: 'db' roots: #() mutables: #() oids: 120.
b writeTo: dir root: ref.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
[db := space openDatabase: 'db'.
 db run: [:t | t setRootObject: 'plain' value: 1].
 c that: 'rc6 test_a_root_is_v4_until_the_space_writes_v5_and_stays_v5_after: a featureless root is 4' is: (rootVersion value: dir) equals: 4]
  ensure: [space close].
rec := PBRootRecord decode: (dir / 'space.root') binaryContents.
(dir / 'space.root') binaryContents: (PBRootRecord _version: 5 segment: rec segment offset: rec offset epoch: rec epoch) encode.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
[(space openDatabase: 'db') run: [:t | t setRootObject: 'after' value: 3].
 c that: 'rc6 test_a_root_is_v4_until_the_space_writes_v5_and_stays_v5_after: another writer, featureless: never lower' is: (rootVersion value: dir) equals: 5]
  ensure: [space close].
PBFormat class >> readableVersions
  ^ #(2 3 4).
c that: 'rc6 test_a_root_is_v4_until_the_space_writes_v5_and_stays_v5_after: a reader of 2 to 4 refuses it' signals: PBNotSupportedError during: [
  | st | st := PBFileStorage path: dir pathString. [st readRoot] ensure: [st close]].
PBFormat class >> readableVersions
  ^ #(2 3 4 5 6 7 8).
PBFormat class >> rootWriteVersion
  ^ PBFormat featureVersions at: 'preconditions'.
c that: 'the patched methods are restored' is: { PBFormat rootWriteVersion. PBFormat readableVersions } equals: #(7 #(2 3 4 5 6 7 8)).

"=== a cluster root is version 7 or above since Task 19 (pre-flight F7; cluster/round.st _build:, _versionOver:) ==="
round := F7StubRound basicNew.
round setStorage: F7StubStorage new publisher: F7StubPublisher new coordinator: F7StubCoordinator new.
seg := ByteArray withAll: ((1 to: 16) collect: [:i | 2]).
labeled := round _build: (F7StubBuild new record: (PBRootRecord segment: seg offset: 26 epoch: 3); yourself).
c that: 'a cluster round builds a version-7 root on a version-4 base (Task 19)' is: labeled record version equals: 7.
labeled := round _build: (F7StubBuild new record: (PBRootRecord version: 7 segment: seg offset: 26 epoch: 3); yourself).
c that: 'a cluster round builds on a base of version 7, at 7 (Task 19 lifted the F7 refusal)' is: labeled record version equals: 7.
"The test's own directory is removed here, not in an ensure: block (the tests/unit convention): the file patches
 PBFormat's methods with top-level definitions, which a block cannot hold."
base deleteAll.
c report displayNl.
