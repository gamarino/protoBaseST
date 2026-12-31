"EXPECT: ok 58"
"The bytes of PBRecordHeader encodeKind:payload: and of PBRootRecord >> encode (S13: built by ByteArray
 concatenation) against the stream-built bodies they replace, copied here as the oracles; the refusals of
 encodeKind:payload:, and _PBFrame u32le:."
Import from: 'protobase'.
Import from: '_check'.

Object subclass: #OracleFrame.

OracleFrame class >> u32: anInteger on: aStream
  aStream nextPutUnsigned: anInteger width: 4 bigEndian: false.

OracleFrame class >> encodeKind: k payload: aByteArray
  | w body |
  w := WriteStream on: ByteArray new.
  w nextPutAll: PBRecordHeader magic.
  w nextPut: k.
  self u32: aByteArray size on: w.
  self u32: aByteArray crc32 on: w.
  body := w contents.
  w := WriteStream on: ByteArray new.
  w nextPutAll: body.
  self u32: body crc32 on: w.
  w nextPutAll: aByteArray.
  ^ w contents.

OracleFrame class >> root: aRoot
  | body w |
  body := MessagePack encode: (MessagePackMap withAll: {
    'version' -> (aRoot version max: 4). 'segment' -> aRoot segment. 'offset' -> aRoot offset. 'epoch' -> aRoot epoch }).
  w := WriteStream on: ByteArray new.
  self u32: body crc32 on: w.
  w nextPutAll: body.
  ^ w contents.

| c payloads segment |
c := Check new.
payloads := (#(0 1 255 256 65535 65536) collect: [:n |
  ByteArray withAll: ((1 to: n) asArray collect: [:i | (i * 7) \\ 256])])
  , { ByteArray randomBytes: 100003 }.
#(1 2) do: [:k |
  payloads do: [:p |
    c that: 'kind ' , k printString , ', payload of ' , p size printString
      is: (PBRecordHeader encodeKind: k payload: p) equals: (OracleFrame encodeKind: k payload: p)]].

"The refusals."
c that: 'kind 3' signals: PBValidationError containing: 'PBRecordHeader: unknown record kind 3'
  during: [PBRecordHeader encodeKind: 3 payload: #[1]].
c that: 'kind 0 before the payload check' signals: PBValidationError containing: 'PBRecordHeader: unknown record kind 0'
  during: [PBRecordHeader encodeKind: 0 payload: 'x'].
c that: 'a String payload' signals: PBValidationError
  containing: 'PBRecordHeader: a record payload is a ByteArray, not a String'
  during: [PBRecordHeader encodeKind: 1 payload: 'abc'].
"A Float equal to a kind passes the kind check and is refused as a byte, with protoST's Error."
#(1.0 2.0) do: [:k |
  c that: 'a Float kind ' , k printString signals: Error containing: k printString , ' is not a byte'
    during: [PBRecordHeader encodeKind: k payload: #[1]]].

"The root record: every written version, and a root read at 2 or 3."
segment := ByteArray withAll: (101 to: 116) asArray.
(4 to: 8) do: [:v |
  { 0. 26. 4294967296 } do: [:offset |
    | root |
    root := PBRootRecord _version: v segment: segment offset: offset epoch: offset + 1.
    c that: 'root version ' , v printString , ', offset ' , offset printString
      is: root encode equals: (OracleFrame root: root)]].
#(2 3) do: [:v |
  | root |
  root := PBRootRecord _version: v segment: segment offset: 26 epoch: 1.
  c that: 'root read at ' , v printString is: root encode equals: (OracleFrame root: root)].

"u32le:, the encoder of the u32 fields."
#(0 1 255 256 65535 65536 16777216 2147483647 4294967295) do: [:n |
  | w |
  w := WriteStream on: ByteArray new.
  OracleFrame u32: n on: w.
  c that: 'u32le: ' , n printString is: (_PBFrame u32le: n) equals: w contents].
{ -1. 4294967296. 1.0. '1'. true. nil } do: [:bad |
  c that: 'u32le: refuses ' , bad printString signals: PBValidationError
    containing: '_PBFrame u32le: an Integer from 0 to 4294967295 was expected, not ' , bad printString
    during: [_PBFrame u32le: bad]].

"_byteAt:, the one-byte table read: the two ends, and a refusal outside 0 to 255."
c that: '_byteAt: 0' is: (_PBFrame _byteAt: 0) equals: #[0].
c that: '_byteAt: 255' is: (_PBFrame _byteAt: 255) equals: #[255].
{ -1. 256. 1.0. true. nil } do: [:bad |
  c that: '_byteAt: refuses ' , bad printString signals: PBValidationError
    containing: '_PBFrame _byteAt: an Integer from 0 to 255 was expected, not ' , bad printString
    during: [_PBFrame _byteAt: bad]].

c report displayNl.
