"EXPECT: rc6 invalid 70/71 expected 1"
"The invalid section of the rc6 edition (proto_db 2.0.0rc6), every vector of every layer, read at
 its layer as proto_db's tests/conformance/test_conformance.py reads it (_read_layer) and refused
 with the listed error (corruption: PBCorruptionError, not_supported: PBNotSupportedError,
 protocol: PBClusterProtocolError, the refusal of a cluster receiver):
   value      PBCodec decode: of the file (the five vectors of D83 among them: UNKNOWN and NO_VALUE
              with a body other than 0, inside a list, a tuple, as a map key)
   record     PBRecordHeader decode: of the file, then the payload that follows the header
   segment    PBSegmentHeader decode: of the file
   root       PBRootRecord decode: of the file
   atom       the payload written as an ATOM record into one segment of a temporary space, then
              loaded as a reference to the entry's type (PBTypeRegistry unloadedAtomFor:at:storage:)
              and its state read
   log        PBFramedLog scan:kind:path: with the entry's kind
   roots_log  PBAcceptorLog decode:path: of the payloads of the scan of a ROOT log
   message    the frame as a receiver reads it: its 4-byte length (PBClusterFrame lengthFrom:, which
              refuses a length over 64 MiB), then the body (PBClusterMessage decode:)
 proto_db checks the class only. Where the refusal's text carries a fact of the vector, it is pinned
 as well: the version of root-version-9, segment-version-9 and log-version-4, and
 the reason of each roots_log vector (the reasons of rootlog.py, as rootlog.st pins them), and the
 fault of each message vector: they are written at protocol 17, the protocol protoBaseST speaks since
 phase 4 Task 20, so message-unknown-type, message-ill-typed, message-missing-field and message-not-a-map
 are refused for their own fault, and message-version, a message at 16, by its version (messages.st pins
 rc6's whole texts). A refusal with another
 class or without the pinned text is a FAIL, and so is a file that is accepted, unless it is an
 expected difference of the rc6 edition (_expected_differences.st): value-instant-wall-out-of-range
 (design 4.3). A layer this runner does not know is a FAIL. The checks of the rc4 runners and of
 rc6_values.st, rc6_framing.st and rc6_rootlog.st over parts of this section are kept: this file
 holds the section as a whole."
Import from: 'protobase'.
Import from: '_vectors'.

(Vectors edition: 'rc6') edition.
| manifest entries run classes readers texts base seg w pointers storage |
manifest := Vectors manifest.
entries := manifest at: 'invalid'.
classes := Dictionary new.
classes at: 'corruption' put: PBCorruptionError; at: 'not_supported' put: PBNotSupportedError;
  at: 'protocol' put: PBClusterProtocolError.

"The atom payloads, written as ATOM records into one segment of a temporary space."
base := FileSystem temp / ('pbst-rc6-invalid-' , Smalltalk pid printString).
base deleteAll.
base ensureCreateDirectory.
seg := ByteArray fromHex: '5eed00000000400080000000000a7012'.
w := WriteStream on: ByteArray new.
w nextPutAll: (PBSegmentHeader encodeSegment: seg).
pointers := Dictionary new.
(entries select: [:e | (e at: 'layer') = 'atom']) do: [:entry |
  pointers at: (entry at: 'id') put: (PBAtomPointer segment: seg offset: w contents size).
  w nextPutAll: (PBRecordHeader encodeKind: 1 payload: (Vectors bytesOf: (entry at: 'file')))].
(base / (seg hex asLowercase , '.seg')) binaryContents: w contents.
storage := PBFileStorage path: base.

readers := Dictionary new.
readers
  at: 'value' put: [:entry :bytes | PBCodec decode: bytes];
  at: 'record' put: [:entry :bytes | (PBRecordHeader decode: bytes) payloadOfRecord: bytes];
  at: 'segment' put: [:entry :bytes | PBSegmentHeader decode: bytes];
  at: 'root' put: [:entry :bytes | PBRootRecord decode: bytes];
  at: 'atom' put: [:entry :bytes |
    (PBTypeRegistry unloadedAtomFor: (entry at: 'type') at: (pointers at: (entry at: 'id')) storage: storage) state];
  at: 'log' put: [:entry :bytes | PBFramedLog scan: bytes kind: (entry at: 'kind') path: (entry at: 'file')];
  at: 'roots_log' put: [:entry :bytes |
    PBAcceptorLog decode: (PBFramedLog scan: bytes kind: 'ROOT' path: (entry at: 'file')) payloads
      path: (entry at: 'file')];
  at: 'message' put: [:entry :bytes |
    | length |
    length := PBClusterFrame lengthFrom: (bytes copyFrom: 1 to: (4 min: bytes size)).
    length = (bytes size - 4) ifFalse: [
      PBValidationError signal: 'the length prefix ' , length printString , ' is not the size of the body'].
    PBClusterMessage decode: (bytes copyFrom: 5 to: bytes size)].

"The texts pinned by the vectors' facts: the refusal must contain them."
texts := Dictionary new.
texts
  at: 'root-version-9' put: 'version 9';
  at: 'segment-version-9' put: 'version 9';
  at: 'log-version-4' put: 'format version 4';
  at: 'rootlog-unknown-flags' put: 'unknown flags 3';
  at: 'rootlog-range-reversed' put: 'inverted range';
  at: 'rootlog-same-label-epoch' put: 'two different roots carry label 7 and epoch 3';
  at: 'rootlog-short-entry' put: 'an entry of 40 bytes';
  at: 'rootlog-unknown-kind' put: 'unknown kind 9';
  at: 'message-version' put: 'Unsupported protocol version 16 (this node speaks version 17)';
  at: 'message-unknown-type' put: 'Unknown message type';
  at: 'message-ill-typed' put: 'must be a valid int';
  at: 'message-missing-field' put: 'lacks the field';
  at: 'message-not-a-map' put: 'must be a map, got list'.
(texts keys reject: [:id | entries anySatisfy: [:e | (e at: 'id') = id]]) do: [:id |
  ('FAIL ' , id , ': a pinned text names an id the manifest does not list') displayNl. Smalltalk exit: 1].

run := VectorRun section: 'invalid' ids: (entries collect: [:e | e at: 'id']).
entries do: [:entry |
  | id expectedClass reader text |
  id := entry at: 'id'.
  expectedClass := classes at: (entry at: 'error') ifAbsent: [nil].
  reader := readers at: (entry at: 'layer') ifAbsent: [nil].
  text := texts at: id ifAbsent: [nil].
  run begin.
  run vector: id stage: 'refusal' do: [
    | outcome |
    expectedClass isNil ifTrue: [PBValidationError signal: 'the manifest lists the unknown error ' , (entry at: 'error') printString].
    reader isNil ifTrue: [PBValidationError signal: 'the manifest lists the unknown layer ' , (entry at: 'layer') printString].
    outcome := [reader value: entry value: (Vectors bytesOf: (entry at: 'file')). nil]
      on: PBDBError do: [:e |
        ((e isKindOf: expectedClass) and: [text isNil or: [e messageText includesSubstring: text]])
          ifTrue: [#refused] ifFalse: [e class name , ': ' , e messageText]].
    outcome isNil
      ifTrue: [{ 'accepted'. 'accepted, but ' , (entry at: 'error') , ' was expected' }]
      ifFalse: [outcome == #refused ifTrue: [nil] ifFalse: [
        { 'refusal'. 'refused with ' , outcome , ', not ' , expectedClass name
          , (text isNil ifTrue: [''] ifFalse: [' naming ' , text printString]) }]]].
  run end: id].
storage close.
base deleteAll.
run failures > 0
  ifTrue: [('FAILED ' , run failures printString , ' vector(s)') displayNl. Smalltalk exit: 1]
  ifFalse: [('rc6 ' , (run summaryAs: 'invalid')) displayNl]
