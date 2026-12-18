"EXPECT: rc6 parents ok (27 records, 2 with parents)"
"The records of the parents_database section of the rc6 manifest (README 'Using the vectors', 10), both
 segments (format 4, then format 5): each record loads by its pointer, and the record with the envelope key
 p answers its parents as the segment listing gives them (references as ref, registry names as str, in
 order). Until the segment headers of formats 5 to 8 are read (phase 1 task 5), a PBFileStorage refuses the
 format-5 segment, so the records are read from the segment bytes by a storage double that answers
 loadAt:expecting:within: and refTo:offset:tag: as PBFileStorage does (PBRecordHeader, then
 PBAtomEnvelope decode:at:expecting:resolver: with the same resolver). The atom is read too: an atom of the
 record's class loaded through the double answers the same parents. The contents of the database (roots,
 parents of each record) are the contents runner's (task 6)."
Import from: 'protobase'.
Import from: '_vectors'.

(Vectors edition: 'rc6') edition.

"A storage double over the segment files of the section."
Object subclass: #SegmentBytesStorage instanceVariableNames: 'segments'.
SegmentBytesStorage class >> segments: aDictionary
  ^ self new setSegments: aDictionary.
SegmentBytesStorage >> setSegments: aDictionary
  segments := aDictionary.
SegmentBytesStorage >> loadAt: aPointer expecting: aTag
  ^ self loadAt: aPointer expecting: aTag within: { aPointer }.
SegmentBytesStorage >> loadAt: aPointer expecting: aTag within: aChain
  | bytes header |
  bytes := segments at: aPointer segmentHex.
  header := PBRecordHeader decode: (bytes copyFrom: aPointer offset + 1 to: aPointer offset + PBRecordHeader byteSize).
  ^ PBAtomEnvelope decode: (header payloadOfRecord: (bytes copyFrom: aPointer offset + 1 to: bytes size)) at: aPointer expecting: aTag
    resolver: (_PBLoadResolver storage: self chain: aChain).
SegmentBytesStorage >> refTo: aSegmentBytes offset: anOffset tag: aTag
  ^ PBTypeRegistry unloadedAtomFor: aTag at: (PBAtomPointer segment: aSegmentBytes offset: anOffset) storage: self.

| manifest section files storage run mismatch total withParents |
manifest := Vectors manifest.
section := manifest at: 'parents_database'.
files := Dictionary new.
(Vectors segmentsOf: 'parents_database') do: [:segment |
  files at: ((segment at: 'segment') copyFrom: 1 to: 32)
    put: (Vectors bytesOf: (section at: 'dir') , '/' , (segment at: 'segment'))].
storage := SegmentBytesStorage segments: files.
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
run failures > 0
  ifTrue: [('FAILED ' , run failures printString , ' vector(s)') displayNl. Smalltalk exit: 1]
  ifFalse: [('rc6 parents ok (' , total printString , ' records, ' , withParents printString , ' with parents)') displayNl].
