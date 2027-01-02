"-- keys.st: order keys, hash keys, exact tokens and the map-key rule --

The functions of the value model that keyed structures place their keys by
(ProtoBase format spec v2.0.0rc2, 'Order, equality and hashing' and 'Map
keys'; ProtoBase proto_db/values.py):

  PBKeys orderKey: aValue          a PBOrderKey (rank, payload); a NaN, a list,
                                   a map, or a tuple holding one: PBValidationError
  PBKeys compare: a with: b        -1, 0 or 1, by order key
  PBKeys isOrderable: aValue       whether orderKey: accepts aValue
  PBKeys hashKey: aValue           the signed 64-bit BLAKE2b-8 of feed(rank, payload)
  PBKeys exactToken: aValue        the canonical msgpack bytes, every atom {'@ref': nil}
  PBKeys checkMapKeys: aDict       the writer's map-key rule (PBValidationError)
  PBKeys checkMapKeys: keys reading: aBoolean
                                   the writer's or the reader's rule over an Array of keys

aValue is a canonical value, as PBCodec canonical: or decode: answers it: a
host object outside the format (a Fraction, a Symbol, an Array) is refused.

Ranks: 0 missing, 1 nil, 2 bool, 3 number, 4 str, 5 bytes, 6 date, 7 naive
time and time in an IANA zone, 8 fixed-offset time, 9 naive datetime, 10
aware datetime, 11 timedelta, 12 uuid, 13 tuple, 14 atom, 15 mutable handle.

The payload of rank 3 is an Integer or a Fraction (a float's exact value), a
finite Decimal, or PBOrderKey negInf / posInf. A decimal stays a Decimal: its exact
value may be a power of ten too large to build (an untrusted 1E+999999999), so
it is compared by Decimal's own exact comparison, which never expands a large
exponent, and hashed through its residue modulo 2^61 - 1, derived from
protoST's numeric hash (CPython's, R3), which takes the power of ten modulo
2^61 - 1 (residue:). A naive and an aware datetime are ranks 9 and 10, never compared
with < between them; aware instants come from utcOrdinalMicroseconds.

Map keys. Each key has a map-key id: its order key with every bool read as the
number 0 or 1 (true, 1, 1.0 and Decimal 1.00 are one key). Two keys of one map
conflict when their ids are equal: keys are bucketed in a Dictionary by id, in
linear time, never compared pairwise. A NaN key is identified by its exact
token when written (two NaNs of one encoding conflict) and by its identity when
read (format 3 kept such keys as two; a tuple holding a NaN is identified by
its items, the NaN by identity, as Python's tuple equality). A format-3 zone
datetime (PBLegacyZoneDateTime) can be read as a key: it is identified by its
zone and wall clock, and keys whose conflict would need the zone's offsets
signal PBNotSupportedError (checkDecidableKeys:, design 4.3). PBMapKeyIndex is
the index of a PBFrozenDict: its construction is the reader's rule, its
lookups the same ids.

Atoms. An atom is identified by its oid, as ProtoBase's map_key_ids and
Atom.__eq__ do: a stub loads its record to read it, so a map holding
references to two records of one oid is refused, and an atom's key does not
change when it is saved. An atom that is not stored draws its oid in memory
on first need (ProtoBase D21), so it is a key like any other. A PBUnresolvedRef
(decoded without a resolver) has no known oid: as a map key it is identified
by its pointer, a weaker rule than the format's (two references to two records
of one oid are two keys there), and it has no order key.

This module needs no other protoBaseST module when it loads: the value classes
(values.st, which imports it) and PBCodec are looked up when a method runs."

Import from: 'protobase/errors'.
Import from: 'decimal'.
Import from: 'calendar'.
Import from: 'uuid'.

"=== walks ===================================================================="

"One open container of a walk over a value (the explicit stacks of PBCodec and
 PBKeys): its kind, the container (or the wire data) it came from, its items,
 the results of the items walked so far, and the depth its items sit at.
 Private to one walk, which is its only user; never a value. The walk hands
 out the items in order and adds one result per item before it asks for the
 next, so the count of results is the cursor: no field changes after the
 initialiser (only the results collection grows)."
Object subclass: #_PBValueFrame instanceVariableNames: 'kind source items results depth'.

_PBValueFrame class >> kind: aSymbol source: anObject items: anArray depth: anInteger
  ^ self basicNew _setKind: aSymbol source: anObject items: anArray depth: anInteger.

_PBValueFrame >> _setKind: aSymbol source: anObject items: anArray depth: anInteger
  "Runs once, on a fresh instance."
  kind isNil ifFalse: [^ PBUserError signal: '_PBValueFrame is initialised once'].
  kind := aSymbol.
  source := anObject.
  items := anArray.
  results := OrderedCollection new.
  depth := anInteger.

_PBValueFrame >> kind
  ^ kind.

_PBValueFrame >> source
  ^ source.

_PBValueFrame >> items
  ^ items.

_PBValueFrame >> depth
  ^ depth.

"Whether every item has been handed out."
_PBValueFrame >> atEnd
  ^ results size >= items size.

"The next item to walk: the one after those that have a result."
_PBValueFrame >> next
  ^ items at: results size + 1.

"The 1-based position of the item whose result was added last."
_PBValueFrame >> position
  ^ results size.

_PBValueFrame >> add: aResult
  results addLast: aResult.

"The results of the items walked, in order, as an Array."
_PBValueFrame >> results
  ^ results asArray.

"The bottom-up fold of aValue with an explicit stack, never by recursion
 (ProtoBase values.fold): aChildrenBlock value: v answers the Array of v's
 children, or nil for a leaf; aLeafBlock value: v the result of a leaf;
 aNodeBlock value: v value: anArray the result of a node from its children's
 results, in order. Children are expanded in order, depth first."
_PBValueFrame class >> fold: aValue children: aChildrenBlock leaf: aLeafBlock node: aNodeBlock
  | kids stack result |
  kids := aChildrenBlock value: aValue.
  kids isNil ifTrue: [^ aLeafBlock value: aValue].
  stack := OrderedCollection with: (self kind: #node source: aValue items: kids depth: 0).
  [stack isEmpty] whileFalse: [
    | frame r |
    frame := stack last.
    frame atEnd
      ifTrue: [
        stack removeLast.
        r := aNodeBlock value: frame source value: frame results.
        stack isEmpty ifTrue: [result := r] ifFalse: [stack last add: r]]
      ifFalse: [
        | child |
        child := frame next.
        kids := aChildrenBlock value: child.
        kids isNil
          ifTrue: [frame add: (aLeafBlock value: child)]
          ifFalse: [stack addLast: (self kind: #node source: child items: kids depth: 0)]]].
  ^ result.

"=== PBOrderKey ==============================================================="

"An order key: a rank (0 to 17) and a payload of that rank. Keys compare by
 rank, then by payload; = and hash agree, and hash never hashes a Decimal. A
 value class (Task 13c fix round 2): an order key is a map key's id in the index
 of a PBFrozenDict and the key of a stored tree's node, so a reflective write
 into one is refused; a tuple's payload, its items' order keys, is a
 ValueSequence (initialize makes an Array one). The generated constructor
 _rank:_payload: does not check the rank (rank:payload: does; the rank bounds of
 the key-group index are fractions)."
Object valueSubclass: #PBOrderKey instanceVariableNames: '_rank _payload' classVariableNames: 'PosInf NegInf'.

PBOrderKey >> initialize
  ((_payload isKindOf: Array) or: [_payload isKindOf: OrderedCollection]) ifTrue: [
    _payload := _payload asValueSequence].

"The rank-3 payloads of the two infinities, made once when the module loads:
 private objects compared with ==, never Symbols (a short Symbol is the equal
 String in protoST, STATUS D35, so a Symbol mark was neither a Symbol nor a
 number to the code that tested it, and an infinite key could not be hashed)."
PBOrderKey class >> _initializeInfinities
  PosInf isNil ifTrue: [PosInf := Object new].
  NegInf isNil ifTrue: [NegInf := Object new].

PBOrderKey class >> posInf
  ^ PosInf.

PBOrderKey class >> negInf
  ^ NegInf.

PBOrderKey class >> rank: anInteger payload: anObject
  ((anInteger isInteger) and: [anInteger between: 0 and: 17]) ifFalse: [
    ^ PBValidationError signal: 'PBOrderKey: a rank from 0 to 17 was expected, not ' , anInteger printString].
  ^ self _rank: anInteger _payload: anObject.

PBOrderKey >> rank
  ^ _rank.

"The payload (a tuple's is a fresh Array of the items' order keys)."
PBOrderKey >> payload
  ^ _rank = 13 ifTrue: [_payload asArray] ifFalse: [_payload].

"-1, 0 or 1."
PBOrderKey >> compareWith: other
  _rank = other rank ifFalse: [^ _rank < other rank ifTrue: [-1] ifFalse: [1]].
  ^ PBKeys _comparePayload: _payload with: other _payload rank: _rank.

PBOrderKey >> < other
  ^ (self compareWith: other) < 0.

PBOrderKey >> <= other
  ^ (self compareWith: other) <= 0.

PBOrderKey >> > other
  ^ (self compareWith: other) > 0.

PBOrderKey >> >= other
  ^ (self compareWith: other) >= 0.

PBOrderKey >> = anObject
  (anObject isClassObject not and: [anObject class == PBOrderKey]) ifFalse: [^ false].
  ^ (self compareWith: anObject) = 0.

"Equal keys have equal hashes: a number hashes by its residue modulo 2^61 - 1,
 so 1, 1.0 and Decimal 1.00 agree, and a huge decimal costs a modular power."
PBOrderKey >> hash
  | h |
  _rank = 3 ifTrue: [
    h := _payload == PosInf ifTrue: [314159] ifFalse: [
      _payload == NegInf ifTrue: [314158] ifFalse: [PBKeys residue: _payload]].
    ^ (h bitXor: _rank) \\ 1073741824].
  _rank = 13 ifTrue: [
    "A tuple's key hashes its items' hashes, folded with an explicit stack."
    ^ _PBValueFrame fold: self
      children: [:k | k rank = 13 ifTrue: [k _payload] ifFalse: [nil]]
      leaf: [:k | k hash]
      node: [:k :hashes |
        h := hashes size.
        1 to: hashes size do: [:i | h := (h * 31 + (hashes at: i)) \\ 1073741824].
        (h bitXor: 13) \\ 1073741824]].
  "A rank bound (PBKeyGroupIndex class >> _rankBoundsOf:, a rank between two integers) hashes its doubled rank
   truncated (3.5 gives 7), a value's rank as itself: the two may collide (7 is also a value's rank), and = tells
   them apart."
  ^ (_payload hash bitXor: (_rank isInteger ifTrue: [_rank] ifFalse: [(_rank * 2) truncated])) \\ 1073741824.

PBOrderKey >> printOn: aStream
  aStream nextPutAll: 'PBOrderKey('; print: _rank; nextPutAll: ', '; print: _payload; nextPut: $).

"=== PBKeys ==================================================================="

PBOrderKey _initializeInfinities.

Object subclass: #PBKeys classVariableNames: 'AtomToken'.

"The modulus of the numeric hash, the Mersenne prime 2^61 - 1."
PBKeys class >> modulus
  ^ 2305843009213693951.

"=== order keys ==============================================================="

"The order key of aValue (FS 'Order keys'). A NaN, a list, a map, a tuple
 holding one, or an object outside the format signals PBValidationError; a
 format-3 zone datetime, or a reference decoded without a resolver (its oid
 is unknown), signals PBNotSupportedError."
PBKeys class >> orderKey: aValue
  ^ self _orderKey: aValue.

PBKeys class >> compare: a with: b
  ^ (self orderKey: a) compareWith: (self orderKey: b).

"True when orderKey: accepts aValue, false when it signals PBValidationError
 (PBNotSupportedError passes: whether a format-3 zone datetime orders is not
 known without its zone's rules)."
PBKeys class >> isOrderable: aValue
  ^ [self orderKey: aValue. true] on: PBValidationError do: [:e | e return: false].

PBKeys class >> _key: aRank payload: aPayload
  ^ PBOrderKey rank: aRank payload: aPayload.

PBKeys class >> _refuse: aValue because: aString
  ^ PBValidationError signal: 'PBKeys: ' , aString , ': ' , (self _preview: aValue).

"A short text of anObject for an error message. A value that is or holds an atom, at any depth, is rendered by
 PBCodec _pyRepr:, which names each atom by the engine's reads: these texts are also built with the space root
 held (a key refused while a reapplication computes it, an index removing an element it does not hold, a
 bucket that is not a tuple), where no message goes to an application atom (P-C, P4-101). Any other value is
 its printString, as before."
PBKeys class >> _preview: anObject
  | text |
  text := (self _holdsAtom: anObject)
    ifTrue: [PBCodec _pyRepr: anObject]
    ifFalse: [[anObject printString] on: Error do: [:e | e return: 'a ' , anObject class name]].
  ^ text size <= 80 ifTrue: [text] ifFalse: [(text copyFrom: 1 to: 77) , '...'].

"Whether aValue is an atom or a container (PBCodec _pyItems:) holding one at any depth; atoms are recognised
 by class identity, before any message is sent to them."
PBKeys class >> _holdsAtom: aValue
  ^ _PBValueFrame fold: aValue
    children: [:v | (PBAtom _isAtom: v) ifTrue: [nil] ifFalse: [PBCodec _pyItems: v]]
    leaf: [:v | PBAtom _isAtom: v]
    node: [:v :found | found anySatisfy: [:each | each]].

PBKeys class >> _orderKey: aValue
  "A tuple's key is the tuple of its items' keys, folded with an explicit stack."
  ^ _PBValueFrame fold: aValue
    children: [:v | self _tupleItems: v]
    leaf: [:v | self _orderKeyLeaf: v]
    node: [:v :keys | self _key: 13 payload: keys].

"The items of v when it is a tuple, else nil. An atom is recognised first, by class identity (PBAtom
 _isAtom:): keys are computed under the space root when a commit is reapplied and saved, where no message
 goes to an application atom (P-C, P4-46)."
PBKeys class >> _tupleItems: v
  (PBAtom _isAtom: v) ifTrue: [^ nil].
  (v isClassObject not and: [v isKindOf: PBTuple]) ifTrue: [^ v asArray].
  ^ nil.

"The order key of v, which is not a tuple."
PBKeys class >> _orderKeyLeaf: v
  (PBAtom _isAtom: v) ifTrue: [^ self _key: 14 payload: (self _unsignedBigEndian: (self _oidBytes: (self _oidOf: v)))].
  v isNil ifTrue: [^ self _key: 1 payload: 0].
  v == false ifTrue: [^ self _key: 2 payload: 0].
  v == true ifTrue: [^ self _key: 2 payload: 1].
  v isClassObject ifTrue: [^ self _refuse: v because: 'a class is not a value'].
  v isInteger ifTrue: [^ self _key: 3 payload: v].
  v isFloat ifTrue: [
    v isNaN ifTrue: [^ self _refuse: v because: 'a NaN cannot be used as a key'].
    v isInfinite ifTrue: [^ self _key: 3 payload: (v > 0 ifTrue: [PBOrderKey posInf] ifFalse: [PBOrderKey negInf])].
    ^ self _key: 3 payload: v asExactFraction].
  (v isKindOf: Decimal) ifTrue: [
    v isNaN ifTrue: [^ self _refuse: v because: 'a NaN cannot be used as a key'].
    v isInfinite ifTrue: [^ self _key: 3 payload: (v sign = 0 ifTrue: [PBOrderKey posInf] ifFalse: [PBOrderKey negInf])].
    ^ self _key: 3 payload: v].
  v isSymbol ifTrue: [^ self _refuse: v because: 'a Symbol is not a value of format 4 (the @sym kind is reserved)'].
  v isString ifTrue: [^ self _key: 4 payload: v].
  (v isKindOf: ByteArray) ifTrue: [^ self _key: 5 payload: v].
  (v isKindOf: DateTime) ifTrue: [
    v isLegacyZone ifTrue: [^ v _unsupported: 'order key'].
    v isNaive ifTrue: [^ self _key: 9 payload: v localOrdinalMicroseconds].
    ^ self _key: 10 payload: v utcOrdinalMicroseconds].
  (v isKindOf: CalendarDate) ifTrue: [^ self _key: 6 payload: v ordinal].
  (v isKindOf: TimeOfDay) ifTrue: [
    v _offset isNil ifTrue: [^ self _key: 7 payload: v microsecondsSinceMidnight].
    ^ self _key: 8 payload: v microsecondsSinceMidnight - v _offset].
  (v isKindOf: TimeSpan) ifTrue: [^ self _key: 11 payload: v totalMicroseconds].
  v == PBMissing default ifTrue: [^ self _key: 0 payload: 0].
  v == PBUnknown default ifTrue: [^ self _key: 16 payload: 0].
  v == PBNoValue default ifTrue: [^ self _key: 17 payload: 0].
  (v isKindOf: UUID) ifTrue: [^ self _key: 12 payload: (self _unsignedBigEndian: (PBCodec _uuidBytes: v))].
  (v isKindOf: PBMutableObject) ifTrue: [^ self _key: 15 payload: v name].
  (v isKindOf: PBUnresolvedRef) ifTrue: [
    ^ PBNotSupportedError signal: 'PBKeys: ' , v printString
      , ' was decoded without a resolver: its oid, which is its order key, is not known'].
  ((v isKindOf: PBFrozenList) or: [(v isKindOf: Array) or: [v isKindOf: OrderedCollection]]) ifTrue: [
    ^ self _refuse: v because: 'a list is not an orderable key'].
  ((v isKindOf: PBFrozenDict) or: [v isKindOf: Dictionary]) ifTrue: [
    ^ self _refuse: v because: 'a map is not an orderable key'].
  ^ self _refuse: v because: 'a ' , v class name , ' is not a value of format 4'.

"The oid of anAtom: its record's (a stub loads it), or, for an atom that is
 not stored, the one it draws on first need (PBAtom >> oid, ProtoBase D21)."
PBKeys class >> _oidOf: anAtom
  ^ anAtom _oid.

PBKeys class >> _oidBytes: anOid
  (anOid isKindOf: ByteArray) ifTrue: [^ anOid].
  ^ anOid bytes.

PBKeys class >> _unsignedBigEndian: aByteArray
  "The unsigned Integer the bytes spell, most significant byte first, in one protoST
   primitive (every order key of an atom comes here, an oid being 16 bytes)."
  ^ aByteArray unsignedIntegerFrom: 1 to: aByteArray size bigEndian: true.

"Payloads of one rank."
PBKeys class >> _comparePayload: a with: b rank: aRank
  aRank = 3 ifTrue: [^ self _compareNumber: a with: b].
  (aRank = 4 or: [aRank = 15]) ifTrue: [^ self _compareString: a with: b].
  aRank = 5 ifTrue: [^ self _compareBytes: a with: b].
  aRank = 13 ifTrue: [^ self _compareTuple: a with: b].
  a = b ifTrue: [^ 0].
  ^ a < b ifTrue: [-1] ifFalse: [1].

"Exact: an Integer, a Fraction, a finite Decimal; the infinities at the ends.
 A Decimal is compared from its own side (Decimal _orderWith:), which never
 expands a large exponent."
PBKeys class >> _compareNumber: a with: b
  a == b ifTrue: [^ 0].
  "Two Integers, the most common number keys (hash keys among them), compare
   directly, before the tests for the infinities and Decimals."
  a isInteger ifTrue: [b isInteger ifTrue: [
    a = b ifTrue: [^ 0].
    ^ a < b ifTrue: [-1] ifFalse: [1]]].
  a == PBOrderKey negInf ifTrue: [^ -1].
  b == PBOrderKey negInf ifTrue: [^ 1].
  a == PBOrderKey posInf ifTrue: [^ 1].
  b == PBOrderKey posInf ifTrue: [^ -1].
  (a isKindOf: Decimal) ifTrue: [^ a _orderWith: b].
  (b isKindOf: Decimal) ifTrue: [^ (b _orderWith: a) negated].
  a = b ifTrue: [^ 0].
  ^ a < b ifTrue: [-1] ifFalse: [1].

"Code point order."
PBKeys class >> _compareString: a with: b
  | n |
  n := a size min: b size.
  1 to: n do: [:i |
    | x y |
    x := (a at: i) asInteger.
    y := (b at: i) asInteger.
    x = y ifFalse: [^ x < y ifTrue: [-1] ifFalse: [1]]].
  ^ (a size - b size) sign.

"Unsigned lexicographic order."
PBKeys class >> _compareBytes: a with: b
  | n |
  n := a size min: b size.
  1 to: n do: [:i |
    | x y |
    x := a at: i.
    y := b at: i.
    x = y ifFalse: [^ x < y ifTrue: [-1] ifFalse: [1]]].
  ^ (a size - b size) sign.

"Lexicographic over the items' order keys; a shorter prefix orders first.
 Tuples inside tuples are compared with an explicit stack of { a. b. i }."
PBKeys class >> _compareTuple: a with: b
  | stack |
  stack := OrderedCollection with: (Array with: a with: b with: 0).
  [stack isEmpty] whileFalse: [
    | f x y i |
    f := stack last.
    x := f at: 1.
    y := f at: 2.
    i := (f at: 3) + 1.
    i > (x size min: y size)
      ifTrue: [
        stack removeLast.
        x size = y size ifFalse: [^ (x size - y size) sign]]
      ifFalse: [
        | p q |
        f at: 3 put: i.
        p := x at: i.
        q := y at: i.
        (p rank = 13 and: [q rank = 13])
          ifTrue: [stack addLast: (Array with: p _payload with: q _payload with: 0)]
          ifFalse: [
            | c |
            c := p compareWith: q.
            c = 0 ifFalse: [^ c]]]].
  ^ 0.

"=== hash keys ================================================================"

"The hash key of aValue (FS 'Hash keys'): BLAKE2b with an 8-byte digest over
 feed(rank, payload), read as a signed little-endian 64-bit Integer. Equal
 keys have equal hashes; an unorderable value signals as orderKey: does."
PBKeys class >> hashKey: aValue
  | digest u |
  digest := (self feed: (self orderKey: aValue)) blake2b: 8.
  u := 0.
  8 to: 1 by: -1 do: [:i | u := u * 256 + (digest at: i)].
  u >= (1 bitShift: 63) ifTrue: [u := u - (1 bitShift: 64)].
  ^ u.

"The bytes the hash of anOrderKey is computed over."
PBKeys class >> feed: anOrderKey
  | w |
  w := WriteStream on: ByteArray new.
  self _feed: anOrderKey on: w.
  ^ w bytesContents.

"The feed of aKey written on w, depth first in the items' order, with an
 explicit stack (a tuple's items follow its rank and size)."
PBKeys class >> _feed: aKey on: w
  | stack |
  stack := OrderedCollection with: aKey.
  [stack isEmpty] whileFalse: [
    | key payload |
    key := stack removeLast.
    payload := key _payload.
    key rank = 13
      ifTrue: [
        w putByte: 13.
        w nextPutUnsigned: payload size width: 8 bigEndian: false.
        payload size to: 1 by: -1 do: [:i | stack addLast: (payload at: i)]]
      ifFalse: [self _feedScalar: key on: w]].

PBKeys class >> _feedScalar: aKey on: w
  | rank payload |
  rank := aKey rank.
  payload := aKey _payload.
  w putByte: rank.
  rank = 3 ifTrue: [
    payload == PBOrderKey posInf ifTrue: [^ w putBytes: '+inf' utf8Encoded].
    payload == PBOrderKey negInf ifTrue: [^ w putBytes: '-inf' utf8Encoded].
    ^ w nextPutUnsigned: (self residue: payload) width: 8 bigEndian: false].
  (rank = 4 or: [rank = 15]) ifTrue: [^ self _feedData: payload utf8Encoded on: w].
  rank = 5 ifTrue: [^ self _feedData: payload on: w].
  ^ self _feedData: (self signedBytes: payload) on: w.

PBKeys class >> _feedData: aByteArray on: w
  w nextPutUnsigned: aByteArray size width: 8 bigEndian: false.
  aByteArray isEmpty ifFalse: [
    w putBytes: (aByteArray class == ByteArray ifTrue: [aByteArray] ifFalse: [ByteArray withAll: aByteArray asArray])].

"The number of bits of |anInteger| without its leading zeros (Python's
 int.bit_length): 0 for 0, 1 for -1, 8 for -128. Never highBit of a negative."
PBKeys class >> bitLength: anInteger
  ^ anInteger abs highBit.

"anInteger in two's complement, little-endian, in bitLength // 8 + 1 bytes:
 0 is 00, 255 is ff 00, -1 is ff, -128 is 80 ff."
PBKeys class >> signedBytes: anInteger
  | n u |
  n := (self bitLength: anInteger) // 8 + 1.
  u := anInteger < 0 ifTrue: [anInteger + (1 bitShift: 8 * n)] ifFalse: [anInteger].
  ^ ByteArray withAll: ((0 to: n - 1) asArray collect: [:i | (u bitShift: -8 * i) bitAnd: 255]).

"The residue modulo P = 2^61 - 1 of an exact number, in 0 .. P - 1 (FS 'Hash
 keys'). An Integer is n mod P. A Fraction or a finite Decimal goes through
 protoST's native numeric hash, which is CPython's (R3): sign * (|x| mod P),
 the power of ten taken modulo P, so no power of ten is ever built, -1
 becoming -2. Modulo P that is x mod P, the residue ProtoBase computes
 (proto_db/values.py _number_residue), except where -1 became -2: a hash of
 -2 is that of a negative number, told apart by the hash of its magnitude
 (1 when x = -1 mod P, 2 when x = -2 mod P). A Fraction whose denominator
 is a multiple of P has no inverse modulo P (CPython hashes it as infinity,
 314159) and is PBValidationError: ProtoBase has no such value (a float's
 denominator is a power of two, and format 4 has no fractions), so it
 defines no residue for it."
PBKeys class >> residue: aNumber
  | p h |
  p := self modulus.
  aNumber isInteger ifTrue: [^ aNumber \\ p].
  ((aNumber isKindOf: Fraction) and: [aNumber denominator \\ p = 0]) ifTrue: [
    ^ PBValidationError signal: 'PBKeys residue: the denominator of ' , (self _preview: aNumber)
      , ' is a multiple of 2^61 - 1, so the number has no residue modulo it'].
  ((aNumber isKindOf: Fraction) or: [(aNumber isKindOf: Decimal) and: [aNumber isFinite]]) ifTrue: [
    h := aNumber hash.
    h = -2 ifTrue: [
      | magnitude |
      magnitude := (aNumber isKindOf: Fraction)
        ifTrue: [aNumber abs]
        ifFalse: [Decimal sign: 0 coefficient: aNumber coefficient exponent: aNumber exponent].
      ^ magnitude hash = 1 ifTrue: [p - 1] ifFalse: [p - 2]].
    ^ h \\ p].
  ^ PBValidationError signal: 'PBKeys residue: an Integer, a Fraction or a finite Decimal was expected, not '
    , (self _preview: aNumber).

"=== exact tokens ============================================================="

"The exact token of aValue (FS 'Exact tokens'): the msgpack bytes of its
 canonical encoding, with every atom, at any depth, written {'@ref': nil}.
 An atom's token is the 7 bytes 81 a4 40 72 65 66 c0."
PBKeys class >> exactToken: aValue
  "An atom's token is a constant: answered without encoding, after the one check canonical:
   makes of a reference (PBCodec _checkReference:, the UTF-8 of its tag). PBMutableObject is
   not an atom; a PBUnresolvedRef takes the general path."
  (PBAtom _isAtom: aValue) ifTrue: [
    PBCodec _checkReference: aValue.
    ^ self atomToken].
  ^ MessagePack encode: (PBCodec toWire: aValue atomRef: PBCodec tokenRef).

"The exact token of every atom: the msgpack bytes of {'@ref': nil}, one ByteArray made when the
 module loads and shared (ByteArrays are immutable), so a caller may recognise it by identity."
PBKeys class >> atomToken
  ^ AtomToken.

PBKeys class >> _initializeAtomToken
  AtomToken isNil ifTrue: [AtomToken := #[16r81 16rA4 16r40 16r72 16r65 16r66 16rC0]].

"=== map keys ================================================================="

"The writer's rule over the keys of aPBFrozenDict (PBValidationError)."
PBKeys class >> checkMapKeys: aPBFrozenDict
  ^ self checkMapKeys: aPBFrozenDict keys reading: false.

"The map-key rule over anArray of keys (FS 'Map keys'). A writer (aBoolean
 false) refuses a key that can never be a map key (a list, a map, a
 signaling NaN, a datetime in an IANA zone, a tuple holding one) and two keys
 that conflict, NaNs of one encoding included. A reader (true) is the rule a
 PBFrozenDict is built under (PBMapKeyIndex): NaN keys are distinct and
 format-3 zone datetimes are accepted. Both signal PBValidationError; a
 conflict that needs a zone's offsets signals PBNotSupportedError."
PBKeys class >> checkMapKeys: anArray reading: aBoolean
  | ids |
  aBoolean ifTrue: [PBMapKeyIndex on: anArray asArray. ^ self].
  ids := Dictionary new.
  anArray do: [:k |
    | id |
    id := self _keyId: k mode: #write.
    (ids includesKey: id) ifTrue: [
      ^ PBValidationError signal: 'PBCodec: the map keys ' , (self _preview: (ids at: id)) , ' and '
        , (self _preview: k) , ' conflict (format spec, ''Map keys'')'].
    ids at: id put: k].

"The map-key id of k. aMode is:
   #write  the writer's rule: a key that can never be a map key signals
           PBValidationError; a NaN is identified by its exact token
   #read   the reader's rule, and lookups: a NaN is its identity
           (PBIdentityKey); a format-3 zone datetime is its zone and wall
           clock; an object outside the format (a Symbol, a Fraction) is kept
           apart by its own =
   #coarse as #read, but every aware or format-3 datetime is one id: keys
           equal everywhere except at datetime positions share an id
           (checkDecidableKeys:)."
PBKeys class >> _keyId: aKey mode: aMode
  | reason |
  aMode == #write ifTrue: [
    reason := self _unkeyableReason: aKey legacyAllowed: false.
    reason isNil ifFalse: [^ PBValidationError signal: 'PBCodec: ' , reason]].
  "A tuple is { 'tuple' } and its items' ids, folded with an explicit stack."
  ^ _PBValueFrame fold: aKey
    children: [:k | self _tupleItems: k]
    leaf: [:k | self _scalarKeyId: k mode: aMode]
    node: [:k :ids | { 'tuple' } , ids].

"The map-key id of k, which is not a tuple (_keyId:mode:)."
PBKeys class >> _scalarKeyId: k mode: aMode
  (PBAtom _isAtom: k) ifTrue: [^ self _orderKeyLeaf: k].
  k isClassObject ifTrue: [^ { 'other'. k }].
  k == true ifTrue: [^ self _key: 3 payload: 1].
  k == false ifTrue: [^ self _key: 3 payload: 0].
  ((k isFloat or: [k isKindOf: Decimal]) and: [k isNaN]) ifTrue: [
    ^ aMode == #write ifTrue: [{ 'nan'. self exactToken: k }] ifFalse: [PBIdentityKey on: k]].
  (k isKindOf: DateTime) ifTrue: [
    (aMode == #coarse and: [k isNaive not]) ifTrue: [^ #('zoned')].
    k isLegacyZone ifTrue: [^ { 'format-3'. k zone key. k localOrdinalMicroseconds }]].
  "An atom is its oid (its order key, through the next lines); a reference
   decoded without a resolver, whose oid is unknown, its pointer."
  (k isKindOf: PBUnresolvedRef) ifTrue: [^ { 'pointer'. k pointer }].
  aMode == #write ifTrue: [^ self _orderKey: k].
  ^ [self _orderKey: k] on: PBValidationError do: [:e | e return: { 'other'. k }].

"Why k can never be a map key (FS 'Map keys'), or nil. With aBoolean true (a
 reader), a format-3 zone datetime is accepted: format 3 wrote such keys. An
 Array or OrderedCollection is a list (PBCodec canonical: makes it one), a
 Dictionary a map."
PBKeys class >> _unkeyableReason: aKey legacyAllowed: aBoolean
  | stack |
  "Depth first, in the key's order, with an explicit stack of { value. tuples
   around it }; the first reason found, followed by ' (inside a tuple)' once
   for each tuple around the value."
  stack := OrderedCollection with: (Array with: aKey with: 0).
  [stack isEmpty] whileFalse: [
    | entry k n reason |
    entry := stack removeLast.
    k := entry at: 1.
    n := entry at: 2.
    (self _tupleItems: k) notNil
      ifTrue: [
        | items |
        items := k asArray.
        items size to: 1 by: -1 do: [:i | stack addLast: (Array with: (items at: i) with: n + 1)]]
      ifFalse: [
        reason := self _scalarUnkeyableReason: k legacyAllowed: aBoolean.
        reason isNil ifFalse: [
          n timesRepeat: [reason := reason , ' (inside a tuple)'].
          ^ reason]]].
  ^ nil.

"Why k, which is not a tuple, can never be a map key, or nil."
PBKeys class >> _scalarUnkeyableReason: k legacyAllowed: aBoolean
  (PBAtom _isAtom: k) ifTrue: [^ nil].
  k isClassObject ifTrue: [^ nil].
  ((k isKindOf: PBFrozenList) or: [(k isKindOf: Array) or: [k isKindOf: OrderedCollection]]) ifTrue: [
    ^ 'a list cannot be a map key'].
  ((k isKindOf: PBFrozenDict) or: [k isKindOf: Dictionary]) ifTrue: [^ 'a map cannot be a map key'].
  ((k isKindOf: Decimal) and: [k isSignaling]) ifTrue: [^ 'a signaling decimal NaN cannot be a map key'].
  ((k isKindOf: DateTime) and: [k isLegacyZone]) ifTrue: [
    ^ aBoolean ifTrue: [nil] ifFalse: ['a datetime in an IANA time zone cannot be a map key']].
  ((k isKindOf: DateTime) and: [k isInstantForm]) ifTrue: [
    ^ 'a datetime in an IANA time zone cannot be a map key: use its UTC or fixed-offset form'].
  ^ nil.

"=== format-3 zone keys (design 4.3) ========================================="

"The most a fixed offset or a zone's offset moves a wall clock from its
 instant (|offset| < 24 h, format spec 'Canonical values')."
PBKeys class >> offsetWindow
  ^ 86399999999.

"Signals PBNotSupportedError when two keys of aKeyArray could conflict and
 only the zone's offsets can tell (format spec, 'Map keys' and 'Known gaps').
 That is exactly when the two keys are equal under the map-key rule at every
 position (the key itself, or each item of a tuple key) except positions
 holding datetimes, and at one such position one key holds a format-3 zone
 datetime and the other either an aware datetime whose instant lies within
 24 h of its wall clock, or a format-3 datetime of another zone whose wall
 clock lies within 48 h. Format-3 datetimes of one zone conflict exactly when
 their wall clocks are equal (fold ignored), which needs no offset and is the
 id's business. Linear apart from a sort per datetime position: keys are
 bucketed by their coarse map-key id, in which every aware or format-3
 datetime is one token."
PBKeys class >> checkDecidableKeys: aKeyArray
  | buckets |
  (aKeyArray anySatisfy: [:k | self _holdsLegacy: k]) ifFalse: [^ self].
  buckets := Dictionary new.
  aKeyArray do: [:k |
    (buckets at: (self _keyId: k mode: #coarse) ifAbsentPut: [OrderedCollection new]) add: k].
  buckets keysAndValuesDo: [:id :bucket |
    bucket size > 1 ifTrue: [
      (self _zonedPathsOf: bucket first prefix: #()) do: [:path |
        self _checkDateTimes: (bucket collect: [:k | self _at: path in: k])]]].

"True when k is, or a tuple k holds, a format-3 zone datetime."
PBKeys class >> _holdsLegacy: k
  ^ self _holds: k satisfying: [:each | (each isKindOf: DateTime) and: [each isLegacyZone]].

"True when k, or a value in the tuples of k, satisfies aBlock (never sent a
 class or a tuple): an explicit stack, no recursion."
PBKeys class >> _holds: k satisfying: aBlock
  | stack |
  stack := OrderedCollection with: k.
  [stack isEmpty] whileFalse: [
    | each |
    each := stack removeLast.
    "An atom is never a datetime and never a tuple: skipped by class identity (P-C)."
    ((PBAtom _isAtom: each) or: [each isClassObject]) ifFalse: [
      (each isKindOf: PBTuple)
        ifTrue: [
          | items |
          items := each asArray.
          1 to: items size do: [:i | stack addLast: (items at: i)]]
        ifFalse: [(aBlock value: each) ifTrue: [^ true]]]].
  ^ false.

"True when k is, or a tuple k holds, an aware or format-3 datetime (no
 allocation: most keys hold none)."
PBKeys class >> _holdsZoned: k
  (self _isZoned: k) ifTrue: [^ true].
  (self _tupleItems: k) isNil ifTrue: [^ false].
  ^ self _holds: k satisfying: [:each | self _isZoned: each].

PBKeys class >> _isZoned: k
  (PBAtom _isAtom: k) ifTrue: [^ false].
  ^ k isClassObject not and: [(k isKindOf: DateTime) and: [k isNaive not]].

"The index paths, within k, of its aware and format-3 datetimes."
PBKeys class >> _zonedPathsOf: k prefix: anArray
  | out stack |
  "Depth first, in the key's order, with an explicit stack of { value. path }."
  out := OrderedCollection new.
  stack := OrderedCollection with: (Array with: k with: anArray).
  [stack isEmpty] whileFalse: [
    | entry each path |
    entry := stack removeLast.
    each := entry at: 1.
    path := entry at: 2.
    (self _isZoned: each)
      ifTrue: [out add: path]
      ifFalse: [(self _tupleItems: each) notNil ifTrue: [
        | items |
        items := each asArray.
        items size to: 1 by: -1 do: [:i | stack addLast: (Array with: (items at: i) with: path , { i })]]]].
  ^ out.

PBKeys class >> _at: aPath in: k
  | v |
  v := k.
  aPath do: [:i | v := v at: i].
  ^ v.

"Datetimes at one position of keys that match everywhere else."
PBKeys class >> _checkDateTimes: aCollection
  | w legacy aware utcs sorted n next |
  w := self offsetWindow.
  legacy := (aCollection select: [:each | each isLegacyZone]) asArray.
  legacy isEmpty ifTrue: [^ self].
  aware := ((aCollection reject: [:each | each isLegacyZone]) asArray)
    sort: [:a :b | a utcOrdinalMicroseconds <= b utcOrdinalMicroseconds].
  utcs := aware collect: [:each | each utcOrdinalMicroseconds].
  legacy do: [:l |
    | i |
    i := self _firstIndexIn: utcs atLeast: l localOrdinalMicroseconds - w.
    (i <= utcs size and: [(utcs at: i) <= (l localOrdinalMicroseconds + w)]) ifTrue: [
      ^ self _undecidable: l and: (aware at: i)]].
  sorted := legacy copy sort: [:a :b | a localOrdinalMicroseconds <= b localOrdinalMicroseconds].
  n := sorted size.
  next := Array new: n.
  n - 1 to: 1 by: -1 do: [:i |
    next at: i put: (((sorted at: i + 1) zone = (sorted at: i) zone)
      ifTrue: [next at: i + 1] ifFalse: [i + 1])].
  1 to: n - 1 do: [:i |
    | j |
    j := next at: i.
    (j notNil and: [(sorted at: j) localOrdinalMicroseconds - (sorted at: i) localOrdinalMicroseconds <= (2 * w)])
      ifTrue: [^ self _undecidable: (sorted at: i) and: (sorted at: j)]].

"The first index of aSortedArray whose element is >= x (size + 1 if none)."
PBKeys class >> _firstIndexIn: aSortedArray atLeast: x
  | lo hi |
  lo := 1. hi := aSortedArray size + 1.
  [lo < hi] whileTrue: [
    | mid |
    mid := (lo + hi) // 2.
    (aSortedArray at: mid) < x ifTrue: [lo := mid + 1] ifFalse: [hi := mid]].
  ^ lo.

PBKeys class >> _undecidable: aLegacy and: other
  ^ PBNotSupportedError signal: 'A map whose keys hold the format-3 zone datetime ' , aLegacy printString
    , ' and ' , other printString , ' at the same position: whether they conflict needs the offsets of '
    , aLegacy zone key , ', and protoBaseST has no time-zone database (design 4.3)'.

"=== PBIdentityKey ============================================================"

"The id of a key identified by identity (a NaN, when read): = is ==, hash is
 the identity hash. A value class (Task 13c fix round 2), as every id a
 PBMapKeyIndex keeps; the generated reader _object answers the object."
Object valueSubclass: #PBIdentityKey instanceVariableNames: '_object'.

PBIdentityKey class >> on: anObject
  ^ self _object: anObject.

PBIdentityKey >> = anObject
  ^ (anObject isClassObject not and: [anObject class == PBIdentityKey]) and: [_object == anObject _object].

PBIdentityKey >> hash
  ^ _object identityHash.

"=== PBMapKeyIndex ============================================================"

"The key index of a PBFrozenDict, built once with it: map-key id -> position
 (the reader's rule, PBKeys _keyId:mode: #read). Building it refuses a key
 that can never be a map key (a list, a map, a signaling NaN, an instant-form
 datetime), and two keys of one id (one object twice included), with
 PBValidationError ('appears twice': a map is never collapsed); it runs
 checkDecidableKeys: when a key holds a format-3 zone datetime.

 When a key holds an aware or format-3 datetime, the index also keeps, per
 coarse id (PBKeys _keyId:mode: #coarse) and per datetime position, the aware
 datetimes sorted by instant and the format-3 ones sorted by wall clock, with
 for each the next one of another zone. A lookup then checks only its probe:
 a probe holding no such datetime needs no check (the keys were proved
 pairwise decidable when the map was built), and a probe holding one is placed
 by binary search. Never exposed. A value class (Task 13c fix round 2): the ids
 are a ValueMap whose keys are values (a String, a value-class order or
 identity key, a ValueSequence for an id that is a list: _idOf: answers the
 same form for a probe), and the zoned columns ValueMaps of ValueSequences, so
 nothing a reflective read reaches can be written. initialize makes a
 Dictionary of ids a ValueMap; the generated constructor _ids:_zoned: is
 private (on: is the builder)."
Object valueSubclass: #PBMapKeyIndex instanceVariableNames: '_ids _zoned'.

PBMapKeyIndex >> initialize
  (_ids isKindOf: Dictionary) ifTrue: [_ids := _ids asValueMap].
  (_ids isKindOf: ValueMap) ifFalse: [
    ^ PBValidationError signal: 'PBMapKeyIndex: its ids are a ValueMap, not a ' , _ids class name].

PBMapKeyIndex class >> on: aKeyArray
  | ids plain |
  plain := aKeyArray allSatisfy: [:k | self _isPlainString: k].
  plain ifFalse: [
    aKeyArray do: [:k |
      | reason |
      reason := PBKeys _unkeyableReason: k legacyAllowed: true.
      reason isNil ifFalse: [^ PBValidationError signal: 'PBFrozenDict: ' , reason]].
    PBKeys checkDecidableKeys: aKeyArray].
  ids := Dictionary new.
  1 to: aKeyArray size do: [:i |
    | k id |
    k := aKeyArray at: i.
    id := self _idOf: k.
    (ids includesKey: id) ifTrue: [^ self _twice: k as: (aKeyArray at: (ids at: id))].
    ids at: id put: i].
  ^ self _ids: ids _zoned: (plain ifTrue: [nil] ifFalse: [self _zonedColumnsOf: aKeyArray]).

"Whether k is a String that is not a Symbol: the attribute names of every
 record state, the most common map."
PBMapKeyIndex class >> _isPlainString: k
  "Written with ifTrue:, which the compiler inlines (and: evaluates a block): this
   runs on every attribute read."
  k isString ifFalse: [^ false].
  ^ k isSymbol not.

"The id the index files k under: PBKeys _keyId: k mode: #read, except that a
 plain String is its own id. That is the same rule: the #read id of a plain
 String is the order key (rank 4, the String), equal exactly to the id of an
 equal String, and no other id is a String (they are PBOrderKeys, Arrays and
 PBIdentityKeys), so no other key can be confused with it; it only skips the
 type tests. A plain String key is never unkeyable and holds no datetime, so a
 map of plain String keys also skips those checks and has no zoned columns."
PBMapKeyIndex class >> _idOf: k
  (self _isPlainString: k) ifTrue: [^ k].
  ^ self _valueId: (PBKeys _keyId: k mode: #read).

"anId as the index keeps it: a list id (an Array or an OrderedCollection, a
 tuple's { 'tuple' } and its items' ids) a ValueSequence of its items' value
 ids, at any depth; any other id (a String, a value-class key, a number) as it
 is."
PBMapKeyIndex class >> _valueId: anId
  | out |
  anId isClassObject ifTrue: [^ anId].
  ((anId isKindOf: Array) or: [anId isKindOf: OrderedCollection]) ifFalse: [^ anId].
  out := ValueSequence new.
  anId do: [:each | out := out copyWith: (self _valueId: each)].
  ^ out.

PBMapKeyIndex class >> _twice: aKey as: anEarlierKey
  | text earlier |
  text := PBKeys _preview: aKey.
  earlier := PBKeys _preview: anEarlierKey.
  ^ PBValidationError signal: 'PBFrozenDict: the key ' , text , ' appears twice'
    , (earlier = text ifTrue: [''] ifFalse: [' (it conflicts with the key ' , earlier , ', format spec ''Map keys'')']).

"nil when no key holds an aware or format-3 datetime; else coarse id ->
 (index path -> column). A column is { aware sorted by instant. their
 instants. format-3 sorted by wall clock. their wall clocks. next }, next at i
 the first later position whose zone differs from the one at i (or nil)."
PBMapKeyIndex class >> _zonedColumnsOf: aKeyArray
  | groups out |
  (aKeyArray anySatisfy: [:k | PBKeys _holdsZoned: k]) ifFalse: [^ nil].
  groups := Dictionary new.
  aKeyArray do: [:k |
    | paths |
    paths := PBKeys _zonedPathsOf: k prefix: #().
    paths isEmpty ifFalse: [
      | byPath |
      byPath := groups at: (PBKeys _keyId: k mode: #coarse) ifAbsentPut: [Dictionary new].
      paths do: [:path | (byPath at: path ifAbsentPut: [OrderedCollection new]) add: (PBKeys _at: path in: k)]]].
  groups isEmpty ifTrue: [^ nil].
  out := ValueMap new.
  groups keysAndValuesDo: [:id :byPath |
    | columns |
    columns := ValueMap new.
    byPath keysAndValuesDo: [:path :datetimes |
      columns := columns withAt: (self _valueId: path) put: (self _columnOf: datetimes)].
    out := out withAt: (self _valueId: id) put: columns].
  ^ out.

PBMapKeyIndex class >> _columnOf: aCollection
  | aware legacy n next |
  aware := (aCollection reject: [:each | each isLegacyZone]) asArray
    sort: [:a :b | a utcOrdinalMicroseconds <= b utcOrdinalMicroseconds].
  legacy := (aCollection select: [:each | each isLegacyZone]) asArray
    sort: [:a :b | a localOrdinalMicroseconds <= b localOrdinalMicroseconds].
  n := legacy size.
  next := Array new: n.
  n - 1 to: 1 by: -1 do: [:i |
    next at: i put: (((legacy at: i + 1) zone = (legacy at: i) zone)
      ifTrue: [next at: i + 1] ifFalse: [i + 1])].
  ^ ValueSequence withAll: {
      aware asValueSequence. (aware collect: [:each | each utcOrdinalMicroseconds]) asValueSequence.
      legacy asValueSequence. (legacy collect: [:each | each localOrdinalMicroseconds]) asValueSequence.
      next asValueSequence }.

"The position of aKey (1-based), or 0. A lookup that needs a zone's offsets
 to answer signals PBNotSupportedError."
PBMapKeyIndex >> indexOf: aKey
  "ifAbsent: nil (nil value is nil) creates no block: this runs on every
   attribute read."
  | i |
  _zoned isNil ifFalse: [self _checkProbe: aKey].
  i := _ids at: (PBMapKeyIndex _idOf: aKey) ifAbsent: nil.
  ^ i isNil ifTrue: [0] ifFalse: [i].

"Signals PBNotSupportedError when aKey and a key of the map could conflict
 and only a zone's offsets can tell (the rule of checkDecidableKeys:)."
PBMapKeyIndex >> _checkProbe: aKey
  | paths columns |
  (PBKeys _holdsZoned: aKey) ifFalse: [^ self].
  paths := PBKeys _zonedPathsOf: aKey prefix: #().
  paths isEmpty ifTrue: [^ self].
  columns := _zoned at: (PBMapKeyIndex _valueId: (PBKeys _keyId: aKey mode: #coarse)) ifAbsent: [^ self].
  paths do: [:path |
    | column |
    column := columns at: (PBMapKeyIndex _valueId: path) ifAbsent: [nil].
    column isNil ifFalse: [self _check: (PBKeys _at: path in: aKey) against: column]].

PBMapKeyIndex >> _check: aDateTime against: aColumn
  | w aware utcs legacy locals next i |
  w := PBKeys offsetWindow.
  aware := aColumn at: 1. utcs := aColumn at: 2.
  legacy := aColumn at: 3. locals := aColumn at: 4. next := aColumn at: 5.
  aDateTime isLegacyZone
    ifTrue: [
      | l j |
      l := aDateTime localOrdinalMicroseconds.
      i := PBKeys _firstIndexIn: utcs atLeast: l - w.
      (i <= utcs size and: [(utcs at: i) <= (l + w)]) ifTrue: [
        ^ PBKeys _undecidable: aDateTime and: (aware at: i)].
      i := PBKeys _firstIndexIn: locals atLeast: l - (2 * w).
      i <= locals size ifTrue: [
        j := (legacy at: i) zone = aDateTime zone ifTrue: [next at: i] ifFalse: [i].
        (j notNil and: [(locals at: j) <= (l + (2 * w))]) ifTrue: [
          ^ PBKeys _undecidable: aDateTime and: (legacy at: j)]]]
    ifFalse: [
      | u |
      u := aDateTime utcOrdinalMicroseconds.
      i := PBKeys _firstIndexIn: locals atLeast: u - w.
      (i <= locals size and: [(locals at: i) <= (u + w)]) ifTrue: [
        ^ PBKeys _undecidable: (legacy at: i) and: aDateTime]].

PBKeys _initializeAtomToken.
