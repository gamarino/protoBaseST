"EXPECT: rc6 parents ok (27 records, 2 with parents)"
"The records of the parents_database section of the rc6 manifest (README 'Using the vectors', 10), both
 segments (format 4, then format 5): each record loads by its pointer through a real PBFileStorage over a
 copy of the segments (no space.root), and the record with the envelope key p answers its parents as the
 segment listing gives them (references as ref, registry names as str, in order). The atom is read too: an
 atom of the record's class loaded through the storage answers the same parents. The contents of the
 database (roots, the parents of each record through the database API) are rc6_contents.st's, which the
 rc6_sections.tsv row of parents_database names; that the segments and the
 root of every format 5 to 8 space are read is rc6_formats_read.st's."
Import from: 'protobase'.
Import from: '_vectors'.

(Vectors edition: 'rc6') edition.

| manifest section dir storage run mismatch total withParents |
manifest := Vectors manifest.
section := manifest at: 'parents_database'.
dir := Vectors copySegments: 'parents_database'.
storage := PBFileStorage path: dir pathString.
run := VectorRun section: 'parents_database' ids: (((Vectors segmentsOf: 'parents_database') collect: [:segment |
  (segment at: 'records') collect: [:record | ((segment at: 'segment') copyFrom: 1 to: 32) , ':' , (record at: 'offset') printString]])
  inject: #() into: [:all :each | all , each]).
mismatch := [:what :actual :expected |
  actual = expected ifTrue: [nil] ifFalse: [
    what , ' is ' , actual printString , ', the manifest says ' , expected printString]].
total := 0. withParents := 0.
(Vectors segmentsOf: 'parents_database') do: [:segment |
  | hex bytes |
  hex := (segment at: 'segment') copyFrom: 1 to: 32.
  bytes := ByteArray fromHex: hex.
  (segment at: 'records') do: [:record |
    | id pointer envelope listed |
    id := hex , ':' , (record at: 'offset') printString.
    pointer := PBAtomPointer segment: bytes offset: (record at: 'offset').
    total := total + 1.
    run begin.
    run stage: 'load' of: id do: [
      envelope := storage loadAt: pointer expecting: (record at: 'type').
      mismatch value: 'the oid' value: envelope oid hex asLowercase value: (record at: 'oid')].
    run stage: 'parents' of: id do: [
      listed := record at: 'parents' ifAbsent: [nil].
      listed isNil
        ifTrue: [mismatch value: 'the parents' value: envelope parents value: nil]
        ifFalse: [
          withParents := withParents + 1.
          mismatch value: 'the parents' value: (envelope parents asArray collect: [:each | PBNotation describe: each]) value: listed asArray]].
    listed notNil ifTrue: [
      run stage: 'atom' of: id do: [
        | atom |
        atom := (PBTypeRegistry classForTag: (record at: 'type')) unloadedAt: pointer storage: storage.
        mismatch value: 'the atom parents' value: (atom parents asArray collect: [:each | PBNotation describe: each]) value: listed asArray]].
    run end: id]].
storage close.
dir deleteAll.
run failures > 0
  ifTrue: [('FAILED ' , run failures printString , ' vector(s)') displayNl. Smalltalk exit: 1]
  ifFalse: [('rc6 parents ok (' , total printString , ' records, ' , withParents printString , ' with parents)') displayNl].
