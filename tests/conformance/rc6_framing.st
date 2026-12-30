"EXPECT: rc6 framing 10/10, invalid 2/2, versions 2-8 read 14/14, 9 refused 2/2, roots of 5-8 re-encoded byte for byte, rc6-written root 7 re-encoded byte for byte"
"The framing section of the rc6 edition (the same ten ids as rc4's; framing.st reads rc4's) and the two
 invalid vectors of the framing layers, root-version-9 and segment-version-9: each is
 PBNotSupportedError whose text names 9 (a segment or root of version 9 is refused, the readable
 versions being 2 to 8). rc6_invalid.st reads the whole invalid section again. Run as framing.st does
 (README, 'Using the vectors', 6): each
 header, record and root decodes to the listed fields and re-encodes to the
 same bytes.
   segment_header*   PBSegmentHeader decode: gives the version and segment; the
                     version-4 header re-encodes (encodeSegment:), the format-3 and
                     format-2 ones are decoded only (writers write 4)
   atom_record       PBRecordHeader decode: gives kind 1; the payload describes
                     (describeRaw:) as the listed payload; the record re-encodes
                     (encodeKind:payload:), and so does its envelope
                     (PBAtomEnvelope decode:expecting: then encode)
   blob_record       kind 2 and the listed payload bytes; the record re-encodes
   root*             PBRootRecord decode: gives the listed fields; the version-4
                     root re-encodes, the format-3 and format-2 ones are decoded only
   cloud_root, tiered_root   only their file-storage fields are checked: the file
                     decoder ignores the extra keys (recent, term), each storage
                     validates its own (format spec, Root records)
 Every id of the section is run, and an id the runner does not know is a FAIL."
Import from: 'protobase'.
Import from: '_vectors'.

(Vectors edition: 'rc6') edition.
| manifest framing run known mismatch checkRoot checkHeader invalid refused versions written refused9 rc6Root rc6Written |
manifest := Vectors manifest.
framing := manifest at: 'framing'.
known := #('segment_header' 'segment_header_v3' 'segment_header_v2' 'atom_record' 'blob_record'
  'root' 'root_v2' 'root_v3' 'cloud_root' 'tiered_root').
run := VectorRun section: 'framing' ids: framing keys asArray.
mismatch := [:what :actual :expected |
  actual = expected ifTrue: [nil] ifFalse: [
    what , ' is ' , actual printString , ', the manifest says ' , expected printString]].
checkHeader := [:id :entry |
  | bytes header |
  bytes := Vectors bytesOf: (entry at: 'file').
  run stage: 'decode' of: id do: [
    header := PBSegmentHeader decode: bytes.
    (mismatch value: 'the version' value: header version value: (entry at: 'version'))
      ifNil: [mismatch value: 'the segment' value: header segmentHex value: (entry at: 'segment')]].
  header version = 4 ifTrue: [
    run stage: 'encode' of: id do: [
      mismatch value: 'the re-encoded header' value: (PBSegmentHeader encodeSegment: header segment) hex
        value: bytes hex]]].
checkRoot := [:id :entry :reencode |
  | bytes root fields |
  bytes := Vectors bytesOf: (entry at: 'file').
  fields := entry at: 'fields'.
  run stage: 'decode' of: id do: [
    root := PBRootRecord decode: bytes.
    (mismatch value: 'the version' value: root version value: (fields at: 'version'))
      ifNil: [(mismatch value: 'the segment' value: root segmentHex value: (fields at: 'segment'))
        ifNil: [(mismatch value: 'the offset' value: root offset value: (fields at: 'offset'))
          ifNil: [mismatch value: 'the epoch' value: root epoch value: (fields at: 'epoch')]]]].
  reencode ifTrue: [
    run stage: 'encode' of: id do: [
      mismatch value: 'the re-encoded root' value: root encode hex value: bytes hex]]].
framing keys asArray do: [:id |
  | entry |
  entry := framing at: id.
  run begin.
  (known includes: id) ifFalse: [
    run stage: 'decode' of: id do: ['an entry this runner does not know']].
  (id beginsWith: 'segment_header') ifTrue: [checkHeader value: id value: entry].
  id = 'root' ifTrue: [checkRoot value: id value: entry value: true].
  (#('root_v2' 'root_v3' 'cloud_root' 'tiered_root') includes: id) ifTrue: [
    checkRoot value: id value: entry value: false].
  (id = 'atom_record' or: [id = 'blob_record']) ifTrue: [
    | bytes header payload |
    bytes := Vectors bytesOf: (entry at: 'file').
    run stage: 'decode' of: id do: [
      header := PBRecordHeader decode: bytes.
      payload := header payloadOfRecord: bytes.
      (mismatch value: 'the kind' value: header kind value: (entry at: 'kind'))
        ifNil: [(mismatch value: 'the record size' value: bytes size value: 15 + header length)
          ifNil: [id = 'atom_record'
            ifTrue: [mismatch value: 'the payload' value: (PBNotation describeRaw: (MessagePack decodeOrdered: payload strictKeys: false))
              value: (entry at: 'payload')]
            ifFalse: [mismatch value: 'the payload' value: payload hex value: (entry at: 'payload_hex')]]]].
    run stage: 'encode' of: id do: [
      mismatch value: 'the re-encoded record' value: (PBRecordHeader encodeKind: header kind payload: payload) hex
        value: bytes hex].
    id = 'atom_record' ifTrue: [
      run stage: 'envelope' of: id do: [
        | envelope |
        envelope := PBAtomEnvelope decode: payload expecting: 'proto_db.core.dbobject.DBObject'.
        mismatch value: 'the re-encoded envelope' value: envelope encode hex value: payload hex]]].
  run end: id].
(framing includesKey: 'cloud_root') | (framing includesKey: 'tiered_root') ifTrue: [
  'NOTE: cloud/tiered extra keys ignored' displayNl].
"The two framing-layer invalid vectors, refused as not supported with the version in the text."
invalid := (manifest at: 'invalid') select: [:each | #('root-version-9' 'segment-version-9') includes: (each at: 'id')].
invalid size = 2 ifFalse: [
  'FAIL the invalid section lacks root-version-9 or segment-version-9' displayNl. Smalltalk exit: 1].
refused := 0.
invalid do: [:entry |
  | bytes outcome |
  bytes := Vectors bytesOf: (entry at: 'file').
  outcome := [(entry at: 'layer') = 'root' ifTrue: [PBRootRecord decode: bytes] ifFalse: [PBSegmentHeader decode: bytes].
    'accepted']
    on: PBDBError do: [:e |
      ((e isKindOf: PBNotSupportedError) and: [e messageText includesSubstring: '9'])
        ifTrue: [#refused] ifFalse: [e class name , ': ' , e messageText]].
  outcome == #refused
    ifTrue: [refused := refused + 1]
    ifFalse: [('FAIL ' , (entry at: 'id') , ': ' , outcome printString) displayNl. Smalltalk exit: 1]].
"Every readable version: the header from the vectors' bytes with its version set, the root built here
 (protoBaseST's MessagePack); 9 refused; a root read at 5 to 8 is written back byte for byte, its version kept (rc6 encode_root; phase 4, Task 17: every standalone root
 protoBaseST publishes is version 7 or above)."
versions := 0. refused9 := 0. written := 0.
(2 to: 9) do: [:v |
  | header rootBytes body w ok |
  header := Vectors bytesOf: ((framing at: 'segment_header') at: 'file').
  header := (header copyFrom: 1 to: 8) , (ByteArray withAll: { v. 0 }) , (header copyFrom: 11 to: header size).
  body := MessagePack encode: (MessagePackMap withAll: {
    'version' -> v. 'segment' -> (ByteArray new: 16). 'offset' -> 26. 'epoch' -> 7 }).
  w := WriteStream on: ByteArray new.
  w nextPutAll: (_PBFrame u32le: body crc32).
  w nextPutAll: body.
  rootBytes := w contents.
  ok := [{ (PBSegmentHeader decode: header) version. (PBRootRecord decode: rootBytes) version }]
    on: PBNotSupportedError do: [:e | (e messageText includesSubstring: '9') ifTrue: [#refused] ifFalse: [#wrong]].
  v = 9
    ifTrue: [ok == #refused ifTrue: [refused9 := refused9 + 2]]
    ifFalse: [ok = { v. v } ifTrue: [versions := versions + 2]].
  (v between: 5 and: 8) ifTrue: [
    ((PBRootRecord decode: rootBytes) encode = rootBytes)
      ifTrue: [written := written + 1]]].
"A root rc6 wrote (the vendored rc6 seeds of tests/conformance/vectors-rkd, root version 7), decoded and
 re-encoded: rc6's own bytes, byte for byte (final review M13)."
rc6Root := 'vectors-rkd/space/space.root' asFileReference binaryContents.
rc6Written := [| r | r := PBRootRecord decode: rc6Root. r version = 7 and: [r encode = rc6Root]] on: Error do: [:e | false].
rc6Written ifFalse: [('FAIL the rc6-written root of version 7 does not re-encode byte for byte') displayNl. Smalltalk exit: 1].
(versions = 14 and: [refused9 = 2 and: [written = 4]]) ifFalse: [
  ('FAIL versions: read ' , versions printString , '/14, 9 refused ' , refused9 printString , '/2, roots of 5-8 re-encoded '
    , written printString , '/4') displayNl. Smalltalk exit: 1].
run failures > 0
  ifTrue: [('FAILED ' , run failures printString , ' vector(s)') displayNl. Smalltalk exit: 1]
  ifFalse: [('rc6 ' , (run summaryAs: 'framing') , ', invalid ' , refused printString , '/2, versions 2-8 read ' , versions printString , '/14, 9 refused ' , refused9 printString , '/2, roots of 5-8 re-encoded byte for byte, rc6-written root 7 re-encoded byte for byte') displayNl]
