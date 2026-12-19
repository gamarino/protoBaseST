"EXPECT: ok 31"
"Snapshot references as bytes and as base64 text (rc6 parity, phase 1, task 9; proto_db query/pager.py
 encode_ref and decode_ref, transactions.py _ref_bytes and Database.snapshot_at): PBSnapshot >> ref and
 PBTransaction >> snapshotRef answer the msgpack map {v: 1, kind, db, origin, root: [segment, offset]} in that
 key order; snapshotAt: opens the same version from the bytes or from their base64 text; each malformed
 reference is PBReferenceError with proto_db's text. The spaces are version 4 (protoBaseST writes format 4
 only). Byte equality with proto_db's own refs is tests/interop/rc6_snapshot_refs.sh (rc6 venv)."
Import from: 'protobase'.
Import from: '_check'.

| c base space db other snap v1 ref refuse good pairsOf tx seg root16 |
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
  replacements do: [:p | m := m collect: [:a | a key = p key ifTrue: [p] ifFalse: [a]]].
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

"=== base64 strictness: b64decode(validate=True) accepts 'QQ==' and 'QR==' ==="
c that: 'QQ==' is: (PBSnapshotRef bytesOf: 'QQ==') equals: #[65].
c that: 'QR== (nonzero pad bits: proto_db accepts it, protoST refuses it) is PBReferenceError, a documented deviation'
  signals: PBReferenceError during: [PBSnapshotRef bytesOf: 'QR=='].
c that: 'whitespace is refused (validate=True)' signals: PBReferenceError during: [PBSnapshotRef bytesOf: 'QQ== '].
c that: 'an unpadded text is refused' signals: PBReferenceError during: [PBSnapshotRef bytesOf: 'QQ'].
space close.
base deleteAll.
c report displayNl.
