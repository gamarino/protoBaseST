"EXPECT: ok 71"
"Snapshot references as bytes and as base64 text (rc6 parity, phase 1, task 9; proto_db query/pager.py
 encode_ref and decode_ref, transactions.py _ref_bytes and Database.snapshot_at): PBSnapshot >> ref and
 PBTransaction >> snapshotRef answer the msgpack map {v: 1, kind, db, origin, root: [segment, offset]} in that
 key order; snapshotAt: opens the same version from the bytes or from their base64 text; each malformed
 reference is PBReferenceError with proto_db's text. The spaces are version 4 (their records are all of format
 4). Byte equality with proto_db's own refs is tests/interop/rc6_snapshot_refs.sh (rc6 venv)."
Import from: 'protobase'.
Import from: '_check'.

| c base space db other snap v1 ref refuse good pairsOf tx seg root16 refTo mapOf field tagOfRoot cpython |
c := Check new.
base := FileSystem temp / ('pbst-snapshot-refs-' , Smalltalk pid printString).
base deleteAll.
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space newDatabase: 'db'.
other := space newDatabase: 'other'.
db newTransactionDo: [:t | t setRootObject: 'x' value: 1].
v1 := db history first.
db newTransactionDo: [:t | t setRootObject: 'x' value: 2].
snap := db snapshotAt: v1.
ref := snap ref.
seg := v1 _root pointer segmentBytes.
root16 := #[7 7 7 7 7 7 7 7 7 7 7 7 7 7 7 7].
pairsOf := [:bytes | (MessagePack decodeOrdered: bytes strictKeys: false) associations].
refuse := [:aBlock | [aBlock value. nil] on: PBDBError do: [:e | e return: e class name , ': ' , e messageText]].
"A reference built by hand: the good fields, some replaced."
good := [:replacements |
  | m |
  m := OrderedCollection new.
  m add: 'v' -> 1; add: 'kind' -> 'snapshot'; add: 'db' -> 'db'; add: 'origin' -> db _currentRoot origin;
    add: 'root' -> { seg. v1 _root pointer offset }.
  replacements do: [:p |
    (m anySatisfy: [:a | a key = p key])
      ifTrue: [m := m collect: [:a | a key = p key ifTrue: [p] ifFalse: [a]]]
      ifFalse: [m add: p]].
  MessagePack encode: (MessagePackMap withAll: m asArray)].

"=== the wire form ==="
c that: 'ref is bytes' isTrue: (ref isKindOf: ByteArray).
c that: 'key order' is: ((pairsOf value: ref) collect: [:a | a key]) equals: #('v' 'kind' 'db' 'origin' 'root').
c that: 'v, kind, db' is: (((pairsOf value: ref) first: 3) collect: [:a | a value]) asArray equals: #(1 'snapshot' 'db').
c that: 'origin is the identity of the database' is: ((pairsOf value: ref) at: 4) value equals: db _currentRoot origin.
c that: 'root is [segment, offset]' is: (((pairsOf value: ref) at: 5) value size) equals: 2.
c that: 'root segment is 16 bytes' is: ((((pairsOf value: ref) at: 5) value) first size) equals: 16.
c that: 'the hand-built reference is the ref, byte for byte' is: (good value: #()) equals: ref.
c that: 'encodeKind:database:root:origin:' is: (PBSnapshotRef encodeKind: 'snapshot' database: 'db' root: v1 _root pointer origin: v1 _root origin)
  equals: ref.

"=== a transaction's reference ==="
tx := db newTransaction.
c that: 'snapshotRef is the ref of the version it reads' is: tx snapshotRef equals: (db snapshotAt: db history first) ref.
tx abort.

"=== opening ==="
c that: 'as bytes' is: ((db snapshotAt: ref) getRootObject: 'x') equals: 1.
c that: 'as base64 text' is: ((db snapshotAt: ref base64Encoded) getRootObject: 'x') equals: 1.
c that: 'the same version' is: (db snapshotAt: ref) version equals: snap version.
c that: 'a snapshot of the reference has the same ref' is: (db snapshotAt: ref) ref equals: ref.
c that: 'a kind pager opens its snapshot' is: ((db snapshotAt: (good value: { 'kind' -> 'pager' })) getRootObject: 'x') equals: 1.
c that: 'the newest version by its ref' is: ((db snapshotAt: (db snapshotAt: db history first) ref) getRootObject: 'x') equals: 2.

"=== malformed references ==="
c that: 'text that is not base64' is: (refuse value: [db snapshotAt: 'not base64!'])
  equals: 'PBReferenceError: Malformed snapshot reference: text that is not base64'.
c that: 'bytes that are not msgpack' is: ((refuse value: [db snapshotAt: #[193]]) beginsWith: 'PBReferenceError: Malformed snapshot reference: ') equals: true.
c that: 'msgpack that is no map' is: (refuse value: [db snapshotAt: (MessagePack encode: 5)])
  equals: 'PBReferenceError: Malformed snapshot reference (unknown version or kind)'.
c that: 'v 2' is: (refuse value: [db snapshotAt: (good value: { 'v' -> 2 })])
  equals: 'PBReferenceError: Malformed snapshot reference (unknown version or kind)'.
c that: 'kind other' is: (refuse value: [db snapshotAt: (good value: { 'kind' -> 'other' })])
  equals: 'PBReferenceError: Malformed snapshot reference (unknown version or kind)'.
c that: 'a segment of 15 bytes' is: (refuse value: [db snapshotAt: (good value: { 'root' -> { ByteArray new: 15. 0 } })])
  equals: 'PBReferenceError: Malformed snapshot reference (database, identity or root)'.
c that: 'a negative offset' is: (refuse value: [db snapshotAt: (good value: { 'root' -> { seg. -1 } })])
  equals: 'PBReferenceError: Malformed snapshot reference (database, identity or root)'.
c that: 'an origin of 15 bytes' is: (refuse value: [db snapshotAt: (good value: { 'origin' -> (ByteArray new: 15) })])
  equals: 'PBReferenceError: Malformed snapshot reference (database, identity or root)'.
c that: 'another database name' is: (refuse value: [other snapshotAt: ref])
  equals: 'PBReferenceError: The reference names the database ''db'', not ''other'''.
c that: 'another origin' is: (refuse value: [db snapshotAt: (good value: { 'origin' -> root16 })])
  equals: 'PBReferenceError: The reference names another database than ''db'' (another incarnation of the name, or another space)'.
c that: 'an offset that holds no version' is: ((refuse value: [db snapshotAt: (good value: { 'root' -> { seg. 3 } })])
  beginsWith: 'PBReferenceError: The reference names no version of ''db'' (') equals: true.
c that: 'another argument' is: (refuse value: [db snapshotAt: 42]) equals: 'PBReferenceError: A snapshot reference is bytes, not SmallInteger'.

"=== extra fields: every atom they name is loaded (proto_db _probe_atoms) ==="
tagOfRoot := PBTypeRegistry writerTag: v1 _root tag.
refTo := [:offset :tag | MessagePackMap withAll: { '@ref' -> { seg. offset. tag } }].
mapOf := [:key :value | MessagePackMap withAll: { '@map' -> { { key. value } } }].
field := [:wire | good value: { 'extra' -> wire }].
c that: 'a valid atom reference in an extra field opens' is:
  ((db snapshotAt: (field value: (refTo value: v1 _root pointer offset value: tagOfRoot))) getRootObject: 'x') equals: 1.
c that: 'a valid atom reference as the value of a map opens' is:
  ((db snapshotAt: (field value: (mapOf value: 'k' value: (refTo value: v1 _root pointer offset value: tagOfRoot)))) getRootObject: 'x') equals: 1.
c that: 'a dangling atom reference at top level' is:
  ((refuse value: [db snapshotAt: (field value: (refTo value: 99999999 value: tagOfRoot))]) beginsWith: 'PBReferenceError: Malformed snapshot reference (field ''extra'': ') equals: true.
c that: 'a dangling atom reference as a map value' is:
  ((refuse value: [db snapshotAt: (field value: (mapOf value: 'k' value: (refTo value: 99999999 value: tagOfRoot)))]) beginsWith: 'PBReferenceError: Malformed snapshot reference (field ''extra'': ') equals: true.
c that: 'a dangling atom reference as a map key' is:
  ((refuse value: [db snapshotAt: (field value: (mapOf value: (refTo value: 99999999 value: tagOfRoot) value: 1))]) beginsWith: 'PBReferenceError: Malformed snapshot reference (field ''extra'': ') equals: true.
c that: 'a forged atom reference (an offset inside a record) at top level' is:
  ((refuse value: [db snapshotAt: (field value: (refTo value: v1 _root pointer offset + 3 value: tagOfRoot))]) beginsWith: 'PBReferenceError: Malformed snapshot reference (field ''extra'': ') equals: true.
c that: 'a forged atom reference (another type) as a map value' is:
  ((refuse value: [db snapshotAt: (field value: (mapOf value: 'k' value: (refTo value: v1 _root pointer offset value: 2)))]) beginsWith: 'PBReferenceError: Malformed snapshot reference (field ''extra'': ') equals: true.
"proto_db's probe descends into lists and tuples too (FrozenList is a list): checked against rc6 by hand, a
 dangling reference inside a list, or inside a list that is a map's value, is 'Malformed snapshot reference
 (field ''extra'': ProtoCorruptionError)'."
c that: 'a valid atom reference inside a list opens' is:
  ((db snapshotAt: (field value: { refTo value: v1 _root pointer offset value: tagOfRoot })) getRootObject: 'x') equals: 1.
c that: 'a dangling atom reference inside a list' is:
  ((refuse value: [db snapshotAt: (field value: { refTo value: 99999999 value: tagOfRoot })]) beginsWith: 'PBReferenceError: Malformed snapshot reference (field ''extra'': ') equals: true.
c that: 'a dangling atom reference inside a tuple' is:
  ((refuse value: [db snapshotAt: (field value: (MessagePackMap withAll: { '@tup' -> { 1. refTo value: 99999999 value: tagOfRoot } }))]) beginsWith: 'PBReferenceError: Malformed snapshot reference (field ''extra'': ') equals: true.
c that: 'a dangling atom reference inside a list that is a map value' is:
  ((refuse value: [db snapshotAt: (field value: (mapOf value: 'k' value: { refTo value: 99999999 value: tagOfRoot }))]) beginsWith: 'PBReferenceError: Malformed snapshot reference (field ''extra'': ') equals: true.
"A bare msgpack map (not '@map') is no value: the decoder refuses it before any probe, as proto_db's does
 ('Malformed snapshot reference (field ''extra'': ProtoCorruptionError)'), with one key or two."
c that: 'a bare map of one key holding a valid reference' is:
  (refuse value: [db snapshotAt: (field value: (MessagePackMap withAll: { 'k' -> (refTo value: v1 _root pointer offset value: tagOfRoot) }))])
  equals: 'PBReferenceError: Malformed snapshot reference (field ''extra'': PBCorruptionError)'.
c that: 'a bare map of two keys' is:
  (refuse value: [db snapshotAt: (field value: (MessagePackMap withAll: { 'a' -> 1. 'b' -> 2 }))])
  equals: 'PBReferenceError: Malformed snapshot reference (field ''extra'': PBCorruptionError)'.

"A map key that is not a str or a bin anywhere in the reference: decode_ref unpacks with msgpack-python's default
 strict_map_key=True, so the whole reference is refused before any field is read ('Malformed snapshot reference:
 ValueError' in rc6; here the protoST class, the difference docs/deviations.md records), never as a field error."
c that: 'an extra field {1: 2} refuses the whole reference' is:
  ([:text | (text beginsWith: 'PBReferenceError: Malformed snapshot reference: ') and: [(text includesSubstring: '(field') not]]
    value: (refuse value: [db snapshotAt: (field value: (MessagePackMap withAll: { 1 -> 2 }))])) equals: true.
"The extra fields are decoded in wire order, as decode_ref's body.items(): of two malformed ones the first is named."
c that: 'two malformed fields, zz then aa: zz is named' is:
  (refuse value: [db snapshotAt: (good value: { 'zz' -> (MessagePackMap withAll: { 'k' -> 1 }). 'aa' -> (MessagePackMap withAll: { 'k' -> 1 }) })])
  equals: 'PBReferenceError: Malformed snapshot reference (field ''zz'': PBCorruptionError)'.
c that: 'two malformed fields, aa then zz: aa is named' is:
  (refuse value: [db snapshotAt: (good value: { 'aa' -> (MessagePackMap withAll: { 'k' -> 1 }). 'zz' -> (MessagePackMap withAll: { 'k' -> 1 }) })])
  equals: 'PBReferenceError: Malformed snapshot reference (field ''aa'': PBCorruptionError)'.
"A duplicated field: msgpack-python builds a dict, so decode_ref decodes the name once, its last value (checked in
 the rc6 venv: a malformed then a valid 'x' opens, as 'x': 5)."
c that: 'a duplicated field, malformed then valid, opens' is:
  ((db snapshotAt: (MessagePack encode: (MessagePackMap withAll: (pairsOf value: (good value: #())) asArray
    , { 'x' -> (MessagePackMap withAll: { 'k' -> 1 }). 'x' -> 5 }))) getRootObject: 'x') equals: 1.
c that: 'a duplicated field, valid then malformed, is refused' is:
  (refuse value: [db snapshotAt: (MessagePack encode: (MessagePackMap withAll: (pairsOf value: (good value: #())) asArray
    , { 'x' -> 5. 'x' -> (MessagePackMap withAll: { 'k' -> 1 }) }))])
  equals: 'PBReferenceError: Malformed snapshot reference (field ''x'': PBCorruptionError)'.
"v is tested as Python's body.get('v') != 1: true and 1.0 equal 1 there, so they are version 1; false and '1' are not."
c that: 'v true opens' is: ((db snapshotAt: (good value: { 'v' -> true })) getRootObject: 'x') equals: 1.
c that: 'v 1.0 opens' is: ((db snapshotAt: (good value: { 'v' -> 1.0 })) getRootObject: 'x') equals: 1.
c that: 'v false' is: (refuse value: [db snapshotAt: (good value: { 'v' -> false })])
  equals: 'PBReferenceError: Malformed snapshot reference (unknown version or kind)'.
c that: 'v ''1''' is: (refuse value: [db snapshotAt: (good value: { 'v' -> '1' })])
  equals: 'PBReferenceError: Malformed snapshot reference (unknown version or kind)'.

"=== base64 text as CPython's b64decode(validate=True) reads it (computed with python3 -I) ==="
cpython := { 'QQ==' -> #[65]. 'QR==' -> #[65]. 'QUI=' -> #[65 66]. 'QUJD' -> #[65 66 67]. '' -> #[].
  'QUJ=' -> #[65 66]. 'QUJDRA==' -> #[65 66 67 68]. 'Zm9v' -> #[102 111 111].
  'Q' -> nil. 'QQ=' -> nil. 'QQ===' -> nil. 'Q=Q=' -> nil. '****' -> nil. ('QUJD' , (String with: Character lf)) -> nil.
  'QUJD=' -> nil. 'QUJ==' -> nil. 'QQ=A' -> nil. 'QQ' -> nil. ' QQ==' -> nil. '=QQ=' -> nil. 'Q===' -> nil }.
cpython do: [:each |
  c that: 'base64 ' , each key printString
    is: ([PBSnapshotRef bytesOf: each key] on: PBReferenceError do: [:e | e return: e messageText])
    equals: (each value isNil ifTrue: ['Malformed snapshot reference: text that is not base64'] ifFalse: [each value])].
c that: 'snapshotAt: of a text CPython refuses is PBReferenceError' signals: PBReferenceError during: [db snapshotAt: 'QQ='].
space close.
base deleteAll.
c report displayNl.
