"-- framing.st: segment headers, records, root records and atom envelopes --

The byte frames of format 4 (format spec v2.0.0rc2, 'Segments and records',
'Root records' and 'Atom records'; ProtoBase proto_db/storage/format.py and
the envelope checks of proto_db/core/atom.py Atom._load):

  PBSegmentHeader   PDB2SEG\0 | version u16 LE | segment UUID (16 bytes)
  PBRecordHeader    C1 D2 | kind u8 | length u32 LE | payload CRC32 | header CRC32
  PBRootRecord      CRC32 u32 LE | msgpack {version, segment, offset, epoch}
  PBAtomEnvelope    the ATOM payload: msgpack {t, oid, s} or {t, oid, s, p}

Integers are little-endian; every CRC is zlib's CRC-32 (ByteArray crc32).
Readers accept the versions of PBFormat readableVersions (2 to 8). A segment is written at the version of
its first record (4 for a format-4 record, 5, 6 or 8 for a record of those formats: rc6 ruling R151,
PBAtomEnvelope >> formatVersion), a standalone root and a cluster root at PBFormat rootVersionOver: (7 or
above). Every integrity
failure is PBCorruptionError; another version is PBNotSupportedError. Every
object here is immutable: a class-side constructor checks its arguments and
a private initialiser sets the fields once.

The type registry and PBAtom are in registry.st (PBCodec, below this module,
needs the registry)."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/format'.
Import from: 'protobase/codec'.

"=== shared helpers ========================================================="

"The shared helpers of the frames. ByteTable is the 256 one-byte ByteArrays, the byte b at b + 1, made
 once when this module loads and read by u32le: and by _PBOidPool (registry.st, loaded earlier, which
 reads it when it draws a batch, never at load). ByteArrays are immutable, so the entries are shared."
Object subclass: #_PBFrame classVariableNames: 'ByteTable'.

_PBFrame class >> _initializeByteTable
  ByteTable := (0 to: 255) asArray collect: [:b | ByteArray withAll: { b }].

_PBFrame _initializeByteTable.

"The one-byte ByteArray of an Integer from 0 to 255; anything else is PBValidationError. Engine
 private."
_PBFrame class >> _byteAt: anInteger
  ((self isInt: anInteger) and: [anInteger >= 0 and: [anInteger <= 255]]) ifFalse: [
    ^ PBValidationError signal: '_PBFrame _byteAt: an Integer from 0 to 255 was expected, not '
      , anInteger printString].
  ^ ByteTable at: anInteger + 1.

"The 16 bytes of a UUID (anything answering bytes) or of a ByteArray of 16, or nil."
_PBFrame class >> uuidBytes: aUUID
  | bytes |
  bytes := (aUUID isKindOf: ByteArray)
    ifTrue: [aUUID]
    ifFalse: [(aUUID isClassObject not and: [aUUID respondsTo: #bytes]) ifTrue: [aUUID bytes] ifFalse: [nil]].
  ^ ((bytes isKindOf: ByteArray) and: [bytes size = 16]) ifTrue: [bytes] ifFalse: [nil].

"An Integer that is not a Boolean."
_PBFrame class >> isInt: x
  ^ x isInteger and: [x ~~ true and: [x ~~ false]].

"The four bytes of an Integer from 0 to 4294967295, little-endian, by concatenation (no stream, no
 mutable-table entry); anything else is PBValidationError."
_PBFrame class >> u32le: anInteger
  ((self isInt: anInteger) and: [anInteger >= 0 and: [anInteger <= 4294967295]]) ifFalse: [
    ^ PBValidationError signal: '_PBFrame u32le: an Integer from 0 to 4294967295 was expected, not '
      , anInteger printString].
  ^ (ByteTable at: (anInteger bitAnd: 255) + 1)
    , (ByteTable at: ((anInteger bitShift: -8) bitAnd: 255) + 1)
    , (ByteTable at: ((anInteger bitShift: -16) bitAnd: 255) + 1)
    , (ByteTable at: (anInteger bitShift: -24) + 1).

"msgpack data decoded in order, map keys of any type kept; malformed bytes
 are PBCorruptionError naming aWhat, and data deeper than protoST's
 MessagePack reads (1024 containers) is PBCodec tooDeepData: aWhat. For data
 that holds attribute values (an atom payload); a root record has its own
 refusal (PBRootRecord decode:)."
_PBFrame class >> decodeMsgpack: aByteArray what: aWhat
  ^ self decodeMsgpack: aByteArray what: aWhat strictKeys: false.

"As decodeMsgpack:what:, refusing (with strictKeys true) a map key that is not
 a str or a bin, as msgpack-python's strict_map_key."
_PBFrame class >> decodeMsgpack: aByteArray what: aWhat strictKeys: aBoolean
  ^ [MessagePack decodeOrdered: aByteArray strictKeys: aBoolean]
    on: Error do: [:e |
      (e isKindOf: MessageNotUnderstood) ifTrue: [e pass].
      (e isKindOf: MessagePackDepthExceeded) ifTrue: [PBCodec tooDeepData: aWhat].
      PBCorruptionError signal: aWhat , ': malformed msgpack: ' , e messageText].

"=== PBSegmentHeader ========================================================"

"The 26-byte header that starts every segment: the format version and the
 segment's UUID (as 16 bytes)."
Object subclass: #PBSegmentHeader instanceVariableNames: 'version segment'.

PBSegmentHeader class >> magic
  ^ #[80 68 66 50 83 69 71 0].

PBSegmentHeader class >> byteSize
  ^ 26.

"The header at the start of aByteArray (trailing bytes are ignored). A short
 header or another magic is PBCorruptionError; a version outside PBFormat readableVersions
 (2 to 8; 9 is the first refused) is PBNotSupportedError."
PBSegmentHeader class >> decode: aByteArray
  | version |
  (aByteArray isKindOf: ByteArray) ifFalse: [
    ^ PBValidationError signal: 'PBSegmentHeader decode: a ByteArray was expected, not ' , aByteArray class name].
  aByteArray size < 26 ifTrue: [^ PBCorruptionError signal: 'PBSegmentHeader: truncated segment header'].
  (aByteArray copyFrom: 1 to: 8) = self magic ifFalse: [
    ^ PBCorruptionError signal: 'PBSegmentHeader: bad segment magic ' , (aByteArray copyFrom: 1 to: 8) hex].
  version := aByteArray unsignedShortAt: 9 bigEndian: false.
  (PBFormat readableVersions includes: version) ifFalse: [
    ^ PBNotSupportedError signal: 'PBSegmentHeader: unsupported segment format version ' , version printString].
  ^ self basicNew _setVersion: version segment: (aByteArray copyFrom: 11 to: 26).

"The 26 header bytes of a new segment of version 4; aUUID is a UUID or its 16 bytes."
PBSegmentHeader class >> encodeSegment: aUUID
  ^ self encodeSegment: aUUID version: PBFormat writeVersion.

"The 26 header bytes of a new segment of the format version anInteger (a readable version: 4 for a
 segment of format-4 records, else the version of its first record, rc6 ruling R151)."
PBSegmentHeader class >> encodeSegment: aUUID version: anInteger
  | bytes w |
  bytes := _PBFrame uuidBytes: aUUID.
  bytes isNil ifTrue: [
    ^ PBValidationError signal: 'PBSegmentHeader encodeSegment: a UUID or 16 bytes was expected, not ' , aUUID printString].
  (anInteger isInteger and: [PBFormat readableVersions includes: anInteger]) ifFalse: [
    ^ PBValidationError signal: 'PBSegmentHeader encodeSegment: a readable format version was expected, not ' , anInteger printString].
  w := WriteStream on: ByteArray new.
  w nextPutAll: self magic.
  w nextPutUnsigned: anInteger width: 2 bigEndian: false.
  w nextPutAll: bytes.
  ^ w contents.

PBSegmentHeader >> _setVersion: anInteger segment: aByteArray
  "Runs once, on a fresh instance."
  segment isNil ifFalse: [^ PBUserError signal: 'PBSegmentHeader is immutable'].
  version := anInteger.
  segment := aByteArray.
  ^ self.

PBSegmentHeader >> version
  ^ version.

"The segment's UUID as 16 bytes (RFC 4122 order)."
PBSegmentHeader >> segment
  ^ segment.

PBSegmentHeader >> segmentHex
  ^ segment hex asLowercase.

"=== PBRecordHeader ========================================================="

"The 15-byte header of a record: kind (1 ATOM, 2 BLOB), payload length and
 payload CRC, trusted only when the magic, the kind and the header CRC hold."
Object subclass: #PBRecordHeader instanceVariableNames: 'kind length payloadCrc'.

PBRecordHeader class >> magic
  ^ #[193 210].

PBRecordHeader class >> byteSize
  ^ 15.

PBRecordHeader class >> atomKind
  ^ 1.

PBRecordHeader class >> blobKind
  ^ 2.

"The header in the first 15 bytes of aByteArray (the payload, if present, is
 not read). A short header, another magic, a header CRC mismatch or a kind
 other than 1 and 2 is PBCorruptionError."
PBRecordHeader class >> decode: aByteArray
  | k crc |
  (aByteArray isKindOf: ByteArray) ifFalse: [
    ^ PBValidationError signal: 'PBRecordHeader decode: a ByteArray was expected, not ' , aByteArray class name].
  aByteArray size < 15 ifTrue: [^ PBCorruptionError signal: 'PBRecordHeader: truncated record header'].
  (aByteArray copyFrom: 1 to: 2) = self magic ifFalse: [
    ^ PBCorruptionError signal: 'PBRecordHeader: bad record magic ' , (aByteArray copyFrom: 1 to: 2) hex].
  crc := aByteArray unsignedLongAt: 12 bigEndian: false.
  (aByteArray copyFrom: 1 to: 11) crc32 = crc ifFalse: [
    ^ PBCorruptionError signal: 'PBRecordHeader: header CRC mismatch'].
  k := aByteArray at: 3.
  (k = 1 or: [k = 2]) ifFalse: [
    ^ PBCorruptionError signal: 'PBRecordHeader: unknown record kind ' , k printString].
  ^ self basicNew _setKind: k
    length: (aByteArray unsignedLongAt: 4 bigEndian: false)
    payloadCrc: (aByteArray unsignedLongAt: 8 bigEndian: false).

"The record framing aByteArray as kind k: the 15 header bytes, then the payload. Built by ByteArray
 concatenation: no stream."
PBRecordHeader class >> encodeKind: k payload: aByteArray
  | head |
  (k = 1 or: [k = 2]) ifFalse: [^ PBValidationError signal: 'PBRecordHeader: unknown record kind ' , k printString].
  (aByteArray isKindOf: ByteArray) ifFalse: [
    ^ PBValidationError signal: 'PBRecordHeader: a record payload is a ByteArray, not a ' , aByteArray class name].
  aByteArray size > 4294967295 ifTrue: [^ PBValidationError signal: 'PBRecordHeader: record payload too large'].
  "A k that equals 1 or 2 without being an Integer (1.0) passes the check above and is no byte: the
   byte stream's own refusal. That line relies on nextPut: signalling for every non-Integer (were one
 accepted, _byteAt: below would still refuse it)."
  k isInteger ifFalse: [(WriteStream on: ByteArray new) nextPut: k].
  head := self magic , (_PBFrame _byteAt: k)
    , (_PBFrame u32le: aByteArray size) , (_PBFrame u32le: aByteArray crc32).
  ^ head , (_PBFrame u32le: head crc32) , aByteArray.

PBRecordHeader >> _setKind: k length: n payloadCrc: crc
  "Runs once, on a fresh instance."
  kind isNil ifFalse: [^ PBUserError signal: 'PBRecordHeader is immutable'].
  kind := k.
  length := n.
  payloadCrc := crc.
  ^ self.

PBRecordHeader >> kind
  ^ kind.

PBRecordHeader >> length
  ^ length.

PBRecordHeader >> payloadCrc
  ^ payloadCrc.

PBRecordHeader >> isAtom
  ^ kind = 1.

"The payload of this record, which starts at anIndex (1-based) of aByteArray:
 a truncated payload or a payload CRC mismatch is PBCorruptionError."
PBRecordHeader >> payloadIn: aByteArray at: anIndex
  | payload |
  (anIndex isInteger and: [anIndex >= 1]) ifFalse: [
    ^ PBValidationError signal: 'PBRecordHeader payloadIn:at: an index >= 1 was expected'].
  aByteArray size - anIndex + 1 < length ifTrue: [
    ^ PBCorruptionError signal: 'PBRecordHeader: truncated record payload'].
  payload := aByteArray copyFrom: anIndex to: anIndex + length - 1.
  payload crc32 = payloadCrc ifFalse: [^ PBCorruptionError signal: 'PBRecordHeader: payload CRC mismatch'].
  ^ payload.

"The payload of the record that aByteArray starts with (the header at 1, the
 payload right after it)."
PBRecordHeader >> payloadOfRecord: aByteArray
  ^ self payloadIn: aByteArray at: 16.

"=== PBRootRecord ==========================================================="

"The published root of a space: the pointer of its SpaceRoot record and the
 publication epoch (the compare-and-swap token)."
Object subclass: #PBRootRecord instanceVariableNames: 'version segment offset epoch'.

"A root record at version 4 (the base version: a root of a space written before the precondition model, and
 the tests that make one; every root protoBaseST publishes is made with version:segment:offset:epoch:)."
PBRootRecord class >> segment: aUUID offset: anOffset epoch: anEpoch
  ^ self _version: 4 segment: aUUID offset: anOffset epoch: anEpoch.

"A root record to write at aVersion, a version it encodes as given: a readable version (PBFormat readableVersions)
 of PBFormat writeVersion (4) or above. Versions 2 and 3 are read but never written (encode writes at least 4),
 so they are refused here, as any other, with PBValidationError naming the version: the standalone publisher's
 constructor, at PBFormat rootVersionOver: (publisher.st)."
PBRootRecord class >> version: aVersion segment: aUUID offset: anOffset epoch: anEpoch
  ((_PBFrame isInt: aVersion) and: [(PBFormat readableVersions includes: aVersion) and: [aVersion >= PBFormat writeVersion]]) ifFalse: [
    ^ PBValidationError signal: 'PBRootRecord: a root record is written at a format version from '
      , PBFormat writeVersion printString , ' to ' , PBFormat readableVersions last printString , ', not ' , aVersion printString].
  ^ self _version: aVersion segment: aUUID offset: anOffset epoch: anEpoch.

PBRootRecord class >> _version: v segment: aUUID offset: anOffset epoch: anEpoch
  | bytes |
  bytes := _PBFrame uuidBytes: aUUID.
  bytes isNil ifTrue: [^ PBValidationError signal: 'PBRootRecord: a segment UUID or 16 bytes was expected, not ' , aUUID printString].
  ((_PBFrame isInt: anOffset) and: [anOffset >= 0]) ifFalse: [
    ^ PBValidationError signal: 'PBRootRecord: an offset >= 0 was expected, not ' , anOffset printString].
  ((_PBFrame isInt: anEpoch) and: [anEpoch >= 0]) ifFalse: [
    ^ PBValidationError signal: 'PBRootRecord: an epoch >= 0 was expected, not ' , anEpoch printString].
  ^ self basicNew _setVersion: v segment: bytes offset: anOffset epoch: anEpoch.

"The root record of aByteArray (a space.root file). The CRC and the field types
 are checked (PBCorruptionError); a version outside PBFormat readableVersions
 (2 to 8) is PBNotSupportedError. Extra keys are ignored (those of the cloud and tiered
 root objects included). The version read is kept."
PBRootRecord class >> decode: aByteArray
  | body fields get version raw offset epoch |
  (aByteArray isKindOf: ByteArray) ifFalse: [
    ^ PBValidationError signal: 'PBRootRecord decode: a ByteArray was expected, not ' , aByteArray class name].
  aByteArray size <= 4 ifTrue: [^ PBCorruptionError signal: 'PBRootRecord: truncated root record'].
  body := aByteArray copyFrom: 5 to: aByteArray size.
  body crc32 = (aByteArray unsignedLongAt: 1 bigEndian: false) ifFalse: [
    ^ PBCorruptionError signal: 'PBRootRecord: CRC mismatch in root record'].
  "Strict keys, as msgpack-python's default in ProtoBase decode_root: a map key that
   is not a string (or bin) is corruption. A body MessagePack cannot read, malformed
   or nested deeper than 1024 containers, is decode_root's refusal word for word: a
   root record holds no value, so MAX_VALUE_DEPTH is not its reason."
  fields := [MessagePack decodeOrdered: body strictKeys: true]
    on: Error do: [:e |
      (e isKindOf: MessageNotUnderstood) ifTrue: [e pass].
      PBCorruptionError signal: 'Undecodable root record'].
  (fields isKindOf: MessagePackMap) ifFalse: [^ PBCorruptionError signal: 'PBRootRecord: the body is not a map'].
  get := [:key | fields at: key ifAbsent: [^ PBCorruptionError signal: 'PBRootRecord: malformed root record: no ' , key]].
  version := get value: 'version'.
  raw := get value: 'segment'.
  offset := get value: 'offset'.
  epoch := get value: 'epoch'.
  ((_PBFrame isInt: version) and: [(_PBFrame isInt: offset) and: [(_PBFrame isInt: epoch)
      and: [offset >= 0 and: [epoch >= 0 and: [(raw isKindOf: ByteArray) and: [raw size = 16]]]]]])
    ifFalse: [^ PBCorruptionError signal: 'PBRootRecord: malformed root record'].
  (PBFormat readableVersions includes: version) ifFalse: [
    ^ PBNotSupportedError signal: 'PBRootRecord: unsupported root format version ' , version printString].
  ^ self basicNew _setVersion: version segment: raw offset: offset epoch: epoch.

PBRootRecord >> _setVersion: v segment: aByteArray offset: anOffset epoch: anEpoch
  "Runs once, on a fresh instance."
  segment isNil ifFalse: [^ PBUserError signal: 'PBRootRecord is immutable'].
  version := v.
  segment := aByteArray.
  offset := anOffset.
  epoch := anEpoch.
  ^ self.

PBRootRecord >> version
  ^ version.

"The segment of the SpaceRoot record, as 16 bytes."
PBRootRecord >> segment
  ^ segment.

PBRootRecord >> segmentHex
  ^ segment hex asLowercase.

PBRootRecord >> offset
  ^ offset.

PBRootRecord >> epoch
  ^ epoch.

PBRootRecord >> pointer
  ^ PBAtomPointer segment: segment offset: offset.

"The bytes of a space.root file: CRC32, then the msgpack map with the keys
 version, segment, offset, epoch, in that order (rc6 encode_root). The version is the record's (4 to 8);
 a root read at 2 or 3 is written as 4, the lowest version this code writes."
PBRootRecord >> encode
  | body |
  body := MessagePack encode: (MessagePackMap withAll: {
    'version' -> (version max: 4). 'segment' -> segment. 'offset' -> offset. 'epoch' -> epoch }).
  ^ (_PBFrame u32le: body crc32) , body.

"=== PBAtomEnvelope ========================================================="

"The payload of an ATOM record: the type tag t, the 16-byte oid and the state
 s (attribute name to canonical value), with the checks of format spec 'Atom
 records'."
Object subclass: #PBAtomEnvelope instanceVariableNames: 'tag oid state slots size parents'.

"An envelope to write: aTag is an alias Integer or a type name (written in
 its canonical form; a name every reader refuses is PBValidationError), anOid 16 bytes (or a UUID), aState a PBFrozenDict of
 attribute names to values. Each value is made canonical (PBCodec canonical:for:,
 at most maxValueDepth containers deep, so a record holds at most 1024), and a
 value that cannot be stored is refused here, with PBValidationError naming
 its attribute."
PBAtomEnvelope class >> tag: aTag oid: anOid state: aState
  | bytes canonicalState |
  bytes := _PBFrame uuidBytes: anOid.
  bytes isNil ifTrue: [^ PBValidationError signal: 'PBAtomEnvelope: an oid of 16 bytes was expected, not ' , anOid printString].
  (aState isKindOf: PBFrozenDict) ifFalse: [
    ^ PBValidationError signal: 'PBAtomEnvelope: the state is a PBFrozenDict, not a ' , aState class name].
  aState keys do: [:name |
    | why |
    why := self _nameProblem: name.
    why isNil ifFalse: [^ PBValidationError signal: 'PBAtomEnvelope: ' , why]].
  canonicalState := PBFrozenDict withAssociations: (aState associations collect: [:each |
    each key -> (PBCodec canonical: each value forAttribute: ['Attribute ' , (PBCodec repr: each key)])]).
  ^ self basicNew _setTag: (PBTypeRegistry writerTag: aTag) oid: bytes state: canonicalState.

"The envelope that saves an atom: its tag (PBAtom >> tag), its oid (16 bytes)
 and its state. Nothing is checked or made canonical here: encode checks each
 attribute name and value as a writer must, so a value copied forward from a
 decoded record that may not be written is still refused at the save, before
 anything is written (tag:oid:state: is the constructor that checks and
 canonicalises when the envelope is built)."
PBAtomEnvelope class >> _ofAtomTag: aTag oid: aByteArray state: aPBFrozenDict
  ^ self basicNew _setTag: (PBTypeRegistry writerTag: aTag) oid: aByteArray state: aPBFrozenDict.

"As _ofAtomTag:oid:state:, with the record's parents (a PBTuple of registry names and atoms, or nil:
 none), written as the key p (format 5)."
PBAtomEnvelope class >> _ofAtomTag: aTag oid: aByteArray state: aPBFrozenDict parents: aTupleOrNil
  ^ self basicNew _setTag: (PBTypeRegistry writerTag: aTag) oid: aByteArray state: aPBFrozenDict slots: nil
    size: nil parents: aTupleOrNil.

"Why aName cannot be a persisted attribute name, or nil (the rule is the
 record shapes', which check their persisted names with it: _PBRecordShape
 nameProblem:)."
PBAtomEnvelope class >> _nameProblem: aName
  ^ _PBRecordShape nameProblem: aName.

"The envelope of an ATOM payload, loaded through a reference tagged aTypeTag;
 references in the state decode to PBUnresolvedRef."
PBAtomEnvelope class >> decode: aByteArray expecting: aTypeTag
  ^ self decode: aByteArray expecting: aTypeTag resolver: nil.

"As decode:expecting:, with aResolver for the references (PBCodec fromWire:resolver:).
 PBCorruptionError when the payload is not a map of exactly t, oid and s, the
 tag is malformed or names another type than aTypeTag, the oid is not 16
 bytes, the state is not a map of attribute names (non-empty strings, no
 leading _, not oid, atom_pointer or context, no name twice), or a value is
 not a canonical value."
PBAtomEnvelope class >> decode: aByteArray expecting: aTypeTag resolver: aResolver
  ^ self decode: aByteArray at: nil expecting: aTypeTag resolver: aResolver.

"As decode:expecting:resolver:, for the payload of the ATOM record at
 aPointer (nil when not known): a payload deeper than MessagePack reads is
 refused naming the record as ProtoBase does, 'Undecodable atom at
 AtomPointer(...): it nests deeper than 1024 MessagePack containers, ...'."
PBAtomEnvelope class >> decode: aByteArray at: aPointer expecting: aTypeTag resolver: aResolver
  | map t oid s p keys names pairs values shape fieldNames found parents |
  (aByteArray isKindOf: ByteArray) ifFalse: [
    ^ PBValidationError signal: 'PBAtomEnvelope decode: a ByteArray was expected, not ' , aByteArray class name].
  map := _PBFrame decodeMsgpack: aByteArray
    what: (aPointer isNil ifTrue: ['PBAtomEnvelope'] ifFalse: ['Undecodable atom at ' , aPointer pythonText]).
  (map isKindOf: MessagePackMap) ifFalse: [^ self _corrupt: 'the payload is not a map'].
  "Exactly the keys t, oid and s, or t, oid, s and p, each once, in any order (plan Task 12: read in
   one pass; the keys are listed only for the refusal)."
  pairs := map associations.
  found := 0.
  (pairs size = 3 or: [pairs size = 4]) ifTrue: [
    1 to: pairs size do: [:i |
      | k |
      k := (pairs at: i) key.
      k = 't' ifTrue: [t := (pairs at: i) value. found := found bitOr: 1].
      k = 'oid' ifTrue: [oid := (pairs at: i) value. found := found bitOr: 2].
      k = 's' ifTrue: [s := (pairs at: i) value. found := found bitOr: 4].
      k = 'p' ifTrue: [p := (pairs at: i) value. found := found bitOr: 8]]].
  "The key p only for a type that may be parented: the type expected, as proto_db's envelope check
   (atom.py _load: _ENVELOPE_WITH_PARENTS and type(self)._parented), one refusal for both, before the
   type and the oid are checked."
  ((found = 7 and: [pairs size = 3])
      or: [found = 15 and: [pairs size = 4 and: [PBTypeRegistry isParentedTag: aTypeTag]]]) ifFalse: [
    keys := pairs collect: [:each | each key].
    ^ self _corrupt: 'the payload has the keys ' , keys printString
      , ', not exactly t, oid and s, or t, oid, s and p (p only for a type that may be parented)'].
  self _checkTag: t expecting: aTypeTag.
  ((oid isKindOf: ByteArray) and: [oid size = 16]) ifFalse: [
    ^ self _corrupt: 'the oid is not 16 bytes: ' , oid printString].
  (s isKindOf: MessagePackMap) ifFalse: [^ self _corrupt: 'the state is not a map'].
  pairs := s associations.
  "A record in the persisted order of its class (ProtoBase writes the attributes
   in constructor order) shares the class's keys and index (_PBRecordShape): its
   names are distinct and, when the shape's names are all valid attribute names,
   need no check one by one; its values are decoded into one Array (plan Task 12).
   Any other record takes the checked path below, with its errors."
  shape := PBTypeRegistry recordShapeForTag: t.
  (shape notNil and: [shape persistedNamesValid and: [self _pairs: pairs haveNames: shape persisted]]) ifTrue: [
    values := pairs collect: [:each | PBCodec fromWireValue: each value resolver: aResolver].
    "The state first, then the parents, as proto_db's _load: the first error reported is the same."
    found = 15 ifTrue: [parents := self _decodeParents: p at: aPointer resolver: aResolver].
    ^ self basicNew _setTag: t oid: oid state: (PBFrozenDict _keys: shape persisted index: shape persistedIndex values: values)
      slots: nil size: aByteArray size parents: parents].
  "(A record whose names equal a shape's persisted names takes this path only
   when one of them is not a valid name, which is refused below.)"
  fieldNames := pairs collect: [:each | each key].
  names := Set new.
  values := pairs collect: [:each |
    | why |
    why := self _nameProblem: each key.
    why isNil ifFalse: [^ self _corrupt: why].
    (names includes: each key) ifTrue: [^ self _corrupt: 'the attribute ' , each key printString , ' appears twice'].
    names add: each key.
    PBCodec fromWireValue: each value resolver: aResolver].
  found = 15 ifTrue: [parents := self _decodeParents: p at: aPointer resolver: aResolver].
  ^ self basicNew _setTag: t oid: oid state: (PBFrozenDict withAssociations:
    ((1 to: fieldNames size) asArray collect: [:i | (fieldNames at: i) -> (values at: i)])) slots: nil size: aByteArray size
    parents: parents.

"The parents of the record at aPointer (nil when not known), decoded from its envelope key p
 (proto_db atom.py _decode_parents, with its texts): a non-empty PBTuple whose items are registry
 names (non-empty Strings) or references to atoms of a parented type, none twice (a reference by its
 pointer: no record is loaded); PBCorruptionError otherwise. Whether the type may carry p at all is
 the envelope's check (decode:at:expecting:resolver:)."
PBAtomEnvelope class >> _decodeParents: aRaw at: aPointer resolver: aResolver
  | where parents seen |
  where := aPointer isNil ifTrue: ['the payload'] ifFalse: ['the atom at ' , aPointer pythonText].
  parents := PBCodec fromWireValue: aRaw resolver: aResolver.
  ((parents isKindOf: PBTuple) and: [parents size > 0]) ifFalse: [
    ^ self _corrupt: 'Malformed parents in ' , where , ': a non-empty tuple is required'].
  seen := Set new.
  parents asArray do: [:parent |
    | key reference |
    key := nil.
    "A reference first, by class identity: no message goes to it (P-C)."
    reference := self _isReference: parent.
    reference
      ifTrue: [(PBTypeRegistry isParentedTag: (self _tagOfReference: parent)) ifTrue: [key := self _pointerOfReference: parent]]
      ifFalse: [((parent isKindOf: String) and: [parent isSymbol not and: [parent notEmpty]]) ifTrue: [key := parent]].
    key isNil ifTrue: [
      ^ self _corrupt: 'Malformed parent in ' , where , ': a parent is a DBObject reference or a registry name (a non-empty str), not '
        , (self _describeParent: parent)].
    (seen includes: key) ifTrue: [
      "A name as Python's repr; a reference by its pointer (proto_db prints the atom's repr, which would send the
       atom a message)."
      ^ self _corrupt: 'Malformed parents in ' , where , ': '
        , (reference ifTrue: ['the reference to ' , key pythonText] ifFalse: [PBCodec repr: parent]) , ' appears more than once'].
    seen add: key].
  ^ parents.

"Whether aValue, a decoded value, is a reference to an atom: an atom (a stub the resolver made) or a
 PBUnresolvedRef, by class identity. A record's parents are decoded when the record loads, and the delta
 validation loads a changed atom element or key under the space root (its oid, PBUnit _idOf:), so no message
 goes to the parent, whose class an application may define (rc6 P-C; phase 4, Task 17)."
PBAtomEnvelope class >> _isReference: aValue
  ^ (PBAtom _isAtom: aValue) or: [aValue class == PBUnresolvedRef].

"The tag and the pointer of aReference (_isReference:), read as the engine reads them: an atom's through
 PBAtom _tagOf: and _pointerOf:, a PBUnresolvedRef's (an engine class) from itself."
PBAtomEnvelope class >> _tagOfReference: aReference
  ^ (PBAtom _isAtom: aReference) ifTrue: [PBAtom _tagOf: aReference] ifFalse: [aReference tag].

PBAtomEnvelope class >> _pointerOfReference: aReference
  ^ (PBAtom _isAtom: aReference) ifTrue: [PBAtom _pointerOf: aReference] ifFalse: [aReference pointer].

"How proto_db's _describe_parent names a parent that is neither a registry name nor a reference to a
 parented atom: 'an atom of type <repr of its type name>', 'an empty str', or 'a <Python type name>'
 of the value as proto_db decodes it."
PBAtomEnvelope class >> _describeParent: aValue
  | kinds |
  (self _isReference: aValue) ifTrue: [
    ^ 'an atom of type ' , (PBCodec repr: (PBTypeRegistry nameOfTag: (self _tagOfReference: aValue)))].
  (aValue isKindOf: String) ifTrue: [^ 'an empty str'].
  aValue isNil ifTrue: [^ 'a NoneType'].
  (aValue == true or: [aValue == false]) ifTrue: [^ 'a bool'].
  aValue isInteger ifTrue: [^ 'a int'].
  aValue isFloat ifTrue: [^ 'a float'].
  kinds := { ByteArray -> 'bytes'. PBFrozenList -> 'FrozenList'. PBTuple -> 'tuple'. PBFrozenDict -> 'FrozenDict'.
    Decimal -> 'Decimal'. DateTime -> 'datetime'. CalendarDate -> 'date'. TimeOfDay -> 'time'.
    TimeSpan -> 'timedelta'. UUID -> 'UUID'. PBMutableObject -> 'MutableObject'. PBMissing -> '_Missing' }.
  kinds do: [:each | (aValue isKindOf: each key) ifTrue: [^ 'a ' , each value]].
  ^ 'a ' , aValue class name.

"Whether the keys of the Associations aPairs are aNameArray's elements, in
 order (equal Strings), without building an Array of them."
PBAtomEnvelope class >> _pairs: aPairs haveNames: aNameArray
  aPairs size = aNameArray size ifFalse: [^ false].
  1 to: aPairs size do: [:i | (aPairs at: i) key = (aNameArray at: i) ifFalse: [^ false]].
  ^ true.

PBAtomEnvelope class >> _corrupt: aString
  ^ PBCorruptionError signal: 'PBAtomEnvelope: ' , aString.

"The record's tag t and the reference's tag must name one type (format spec,
 'How a reader resolves a reference'): equal names once aliases are mapped; or,
 when neither name has a class here, t is a valid opaque name (the reference
 may spell an alias only the owning implementation knows)."
PBAtomEnvelope class >> _checkTag: t expecting: aTypeTag
  | stored expected |
  stored := PBTypeRegistry nameOfTag: t.
  expected := PBTypeRegistry nameOfTag: aTypeTag.
  stored = expected ifTrue: [
    (self _isKnown: stored) ifFalse: [PBTypeRegistry checkOpaqueName: stored].
    ^ self].
  ((self _isKnown: expected) or: [self _isKnown: stored]) ifFalse: [
    PBTypeRegistry checkOpaqueName: expected; checkOpaqueName: stored.
    ^ self].
  ^ self _corrupt: 'the record is a ' , stored printString , ', the reference expects a ' , expected printString.

"Whether aName is a type this reader knows: a built-in type or a registered class."
PBAtomEnvelope class >> _isKnown: aName
  ^ (PBTypeRegistry aliasOf: aName) notNil or: [PBTypeRegistry isRegistered: aName].

PBAtomEnvelope >> _setTag: aTag oid: aByteArray state: aState
  ^ self _setTag: aTag oid: aByteArray state: aState slots: nil.

"anArray: the slots of an atom of a class with a record shape (_PBRecordShape),
 derived from aState; nil for an envelope that is not an atom's state (one a
 storage decoded or one to write) or an atom of another class."
PBAtomEnvelope >> _setTag: aTag oid: aByteArray state: aState slots: anArray
  ^ self _setTag: aTag oid: aByteArray state: aState slots: anArray size: nil.

"As _setTag:oid:state:slots:, with the size in bytes of the ATOM payload the
 envelope was decoded from or encoded to (nil when not known): the weight of the
 envelope in a storage's atom cache."
PBAtomEnvelope >> _setTag: aTag oid: aByteArray state: aState slots: anArray size: anInteger
  ^ self _setTag: aTag oid: aByteArray state: aState slots: anArray size: anInteger parents: nil.

"As _setTag:oid:state:slots:size:, with the parents tuple of the record (nil: none)."
PBAtomEnvelope >> _setTag: aTag oid: aByteArray state: aState slots: anArray size: anInteger parents: aTuple
  "Runs once, on a fresh instance. The guard tests state, which every envelope
   holds (an envelope an atom builds in memory has no oid, and may have no tag)."
  state isNil ifFalse: [^ PBUserError signal: 'PBAtomEnvelope is immutable'].
  tag := aTag.
  oid := aByteArray.
  state := aState.
  slots := anArray.
  size := anInteger.
  parents := aTuple.
  ^ self.

"The size in bytes of the ATOM payload of the record, or nil when not known.
 Runtime-only: never encoded."
PBAtomEnvelope >> payloadSize
  ^ size.

"The type tag as read (an alias Integer or a name)."
PBAtomEnvelope >> tag
  ^ tag.

"The oid, 16 bytes."
PBAtomEnvelope >> oid
  ^ oid.

"The state, a PBFrozenDict in the record's order."
PBAtomEnvelope >> state
  ^ state.

"The parents of the record, a PBTuple of registry names and references (atoms, or PBUnresolvedRef read
 without a resolver), or nil when the envelope has no key p (format 5)."
PBAtomEnvelope >> parents
  ^ parents.

"The memo protocol of PBAtom: the parents of the record the memo is."
PBAtomEnvelope >> _pbParents
  ^ parents.

"The slots of the atom holding this envelope (see _setTag:oid:state:slots:),
 or nil. Runtime-only: never encoded."
PBAtomEnvelope >> slots
  ^ slots.

"The memo protocol of PBAtom (shared with _PBRecordShape): an atom whose memo
 is an envelope reads its state, whatever its slots."
PBAtomEnvelope >> _pbStateOver: aSlotArray
  ^ state.

PBAtomEnvelope >> _pbIndexOfField: aName
  ^ state _indexOfKey: aName.

PBAtomEnvelope >> _pbFieldAt: anIndex over: aSlotArray
  ^ state _valueAt: anIndex.

"The ATOM payload: the msgpack map t, oid, s, then p when the record has parents (rc6 Atom._save), in
 that order; t is written in canonical form, references as their pointers, every value two containers
 deep (so at most 1024 in all). Each attribute name, then each value, is checked as a writer must
 (PBAtomEnvelope _nameProblem:, PBCodec wireOf:atomRef:for:): a name or a value that cannot be written is
 refused here, before anything is written, with the text of tag:oid:state:. Every format is written:
 the record's version is formatVersion, and the storage writes it into a segment of that version or
 above (PBFileStorage >> _pushAtom:saving:state:)."
PBAtomEnvelope >> encode
  | writtenTag wireState ref ks |
  writtenTag := PBTypeRegistry writerTag: tag.
  ref := PBCodec pointerRef.
  ks := state keys.
  "The names first, as tag:oid:state: checks them before the values."
  ks do: [:name |
    | why |
    why := PBAtomEnvelope _nameProblem: name.
    why isNil ifFalse: [^ PBValidationError signal: 'PBAtomEnvelope: ' , why]].
  wireState := MessagePackMap withAll: ((1 to: ks size) asArray collect: [:i |
    | key |
    key := ks at: i.
    key -> (PBCodec wireOf: (state _valueAt: i) atomRef: ref for: ['Attribute ' , (PBCodec repr: key)])]).
  parents isNil ifTrue: [
    ^ MessagePack encode: (MessagePackMap withAll: {
      't' -> writtenTag. 'oid' -> oid. 's' -> wireState })].
  ^ MessagePack encode: (MessagePackMap withAll: {
    't' -> writtenTag. 'oid' -> oid. 's' -> wireState.
    'p' -> (PBCodec wireOf: parents atomRef: ref for: ['Parents'])}).

"TEST ONLY: encode, under the name the conformance tests of the reading phases use (it answered the
 bytes encode refused to write before the writers of formats 5 to 8)."
PBAtomEnvelope >> encodeForComparison
  ^ self encode.

"The features of this record (PBFormat featuresOfTag:state:hasParents:) and its format version, the
 version of the segment it may be written in at the least (rc6 format.record_version)."
PBAtomEnvelope >> features
  ^ PBFormat featuresOfTag: tag state: state hasParents: parents notNil.

PBAtomEnvelope >> formatVersion
  ^ PBFormat versionOfFeatures: (PBFormat _featuresOfTag: tag state: state hasParents: parents notNil).
