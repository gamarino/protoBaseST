"EXPECT: absence values ok (54 checks)"
"The value kinds UNKNOWN and NO_VALUE (PBUnknown default, PBNoValue default; proto_db 2.0.0rc6, D83):
 the singletons, the rank order (MISSING < nil < ... < a mutable handle < UNKNOWN < NO_VALUE, ranks 16
 and 17, payload 0), each equal only to itself, the hash keys, the wire form and where it is valid
 (only as the direct value of a record attribute: refused inside a list, tuple or map, as a root, a
 cell or an element), a record attribute holding one written as {'@unknown': 0} or {'@novalue': 0} in a
 segment of version 8 under a root of version 8 (phase 5, Task 5; rc6 checks of those bytes are in
 tests/conformance/rc6_record_writers.st), the feature rule of PBFormat, the description and the keys of the
 notation.

 The two hash constants were computed once, by hand, from the definition (values.py _feed_hash,
 hash_key): blake2b with an 8-byte digest of bytes([rank]) + (1).to_bytes(8, 'little') + b'\\x00'
 (the payload 0 as one byte, preceded by its length), read as a little-endian signed 64-bit integer,
 with the system python3 -I; and re-checked against the proto_db v2.0.0rc6 sources (hash_key of
 UNKNOWN and NO_VALUE). tests/interop/rc6_absence_hashes.sh re-checks them against proto_db itself
 (it needs the rc6 venv: exit 77 without it)."
Import from: 'protobase'.
Import from: '_check'.

| c unknown noValue wire refuse dir space db before after |
c := Check new.
unknown := PBUnknown default.
noValue := PBNoValue default.
wire := [:tag | MessagePackMap withAll: { tag -> 0 }].
refuse := [:aBlock | [aBlock value. nil] on: PBDBError do: [:e | e return: e class name , ': ' , e messageText]].

"=== the singletons ==="
c that: 'new answers the singleton' isTrue: (PBUnknown new == unknown and: [PBNoValue new == noValue]).
c that: 'two kinds, two objects' isTrue: unknown ~~ noValue.
c that: 'printOn:' is: { unknown printString. noValue printString } equals: { 'PBUnknown default'. 'PBNoValue default' }.
c that: 'describe' is: { PBNotation describe: unknown. PBNotation describe: noValue }
  equals: { Dictionary new at: 'unknown' put: true; yourself. Dictionary new at: 'no_value' put: true; yourself }.
c that: 'build' isTrue: ((PBNotation build: (PBNotation describe: unknown)) == unknown
  and: [(PBNotation build: (PBNotation describe: noValue)) == noValue]).

"=== order: ranks 16 and 17, payload 0 ==="
c that: 'ranks' is: { (PBKeys orderKey: unknown) rank. (PBKeys orderKey: noValue) rank } equals: #(16 17).
c that: 'PBOrderKey accepts ranks 0 to 17' is: [(PBOrderKey rank: 17 payload: 0) rank] value equals: 17.
c that: 'PBOrderKey refuses rank 18' signals: PBValidationError during: [PBOrderKey rank: 18 payload: 0].
c that: 'every value orders below UNKNOWN, which orders below NO_VALUE'
  is: ({ PBMissing default. nil. false. 1. 'a'. #[1]. PBTuple withAll: #(1). PBMutableObject name: 'cell'.
      PBObject new } collect: [:v | { PBKeys compare: v with: unknown. PBKeys compare: v with: noValue.
        PBKeys compare: unknown with: v }])
  equals: ((1 to: 9) asArray collect: [:i | #(-1 -1 1)]).
c that: 'UNKNOWN < NO_VALUE' is: { PBKeys compare: unknown with: noValue. PBKeys compare: noValue with: unknown }
  equals: #(-1 1).
c that: 'each equals only itself' is: { PBKeys compare: unknown with: unknown. PBKeys compare: noValue with: noValue }
  equals: #(0 0).
c that: 'order keys' isTrue: ((PBKeys orderKey: unknown) = (PBKeys orderKey: unknown)
  and: [(PBKeys orderKey: unknown) ~= (PBKeys orderKey: noValue)]).
c that: 'both are orderable' isTrue: ((PBKeys isOrderable: unknown) and: [PBKeys isOrderable: noValue]).

"=== hash keys (see the comment above) ==="
c that: 'hash key of UNKNOWN' is: (PBKeys hashKey: unknown) equals: 7810368509144874983.
c that: 'hash key of NO_VALUE' is: (PBKeys hashKey: noValue) equals: 6409188462211714775.
c that: 'the feed' is: { (PBKeys feed: (PBKeys orderKey: unknown)) hex. (PBKeys feed: (PBKeys orderKey: noValue)) hex }
  equals: { '10' , '0100000000000000' , '00'. '11' , '0100000000000000' , '00' }.

"=== the wire form ==="
c that: 'UNKNOWN encodes' is: (PBCodec encode: unknown) hex equals: '81a84' , '0756e6b6e6f776e00'.
c that: 'NO_VALUE encodes' is: (PBCodec encode: noValue) hex equals: '81a84' , '06e6f76616c756500'.
c that: 'UNKNOWN round trips' isTrue: ((PBCodec decode: (PBCodec encode: unknown)) == unknown).
c that: 'NO_VALUE round trips' isTrue: ((PBCodec decode: (PBCodec encode: noValue)) == noValue).
c that: 'canonical: of a root value is the value' isTrue: ((PBCodec canonical: unknown) == unknown).
c that: 'exactToken' is: (PBKeys exactToken: unknown) hex equals: '81a840756e6b6e6f776e00'.

"=== valid only as the direct value of an attribute ==="
{ unknown. noValue } do: [:v |
  | name |
  name := v == unknown ifTrue: ['UNKNOWN'] ifFalse: ['NO_VALUE'].
  c that: name , ' in a list' signals: PBValidationError containing: 'valid only as the direct value of a record attribute'
    during: [PBCodec encode: (PBFrozenList withAll: { 1. v })].
  c that: name , ' in an Array' signals: PBValidationError during: [PBCodec canonical: { v }].
  c that: name , ' in a tuple' signals: PBValidationError during: [PBCodec encode: (PBTuple withAll: { v })].
  c that: name , ' as a map value' signals: PBValidationError during: [
    PBCodec encode: (PBFrozenDict withAssociations: { 'k' -> v })].
  c that: name , ' as a map key' signals: PBValidationError during: [
    PBCodec encode: (PBFrozenDict withAssociations: { v -> 1 })].
  c that: name , ' as a root, a cell or an element (canonical:for:)' signals: PBValidationError
    containing: 'Root ''r'': ' , name , ' is valid only' during: [PBCodec canonical: v for: 'Root ''r''']].
c that: 'a refusal inside a nested container' signals: PBValidationError during: [
  PBCodec canonical: (PBFrozenList withAll: { PBTuple withAll: { 1. unknown } })].
c that: '@unknown inside a list is corruption' signals: PBCorruptionError containing: 'direct value of an attribute' during: [
  PBCodec decode: (MessagePack encode: { wire value: '@unknown' })].
c that: '@novalue inside a tuple is corruption' signals: PBCorruptionError during: [
  PBCodec decode: (MessagePack encode: (MessagePackMap withAll: { '@tup' -> { wire value: '@novalue' } }))].
c that: '@unknown as a map value is corruption' signals: PBCorruptionError during: [
  PBCodec decode: (MessagePack encode: (MessagePackMap withAll: { '@map' -> { { 'k'. wire value: '@unknown' } } }))].
c that: '@unknown with a body other than 0' signals: PBCorruptionError during: [
  PBCodec decode: (MessagePack encode: (MessagePackMap withAll: { '@unknown' -> 1 }))].
c that: '@novalue with a text body' signals: PBCorruptionError during: [
  PBCodec decode: (MessagePack encode: (MessagePackMap withAll: { '@novalue' -> '0' }))].

"=== a record attribute: held in memory and written, its record format 8 (phase 5, Task 5) ==="
c that: 'a record holds UNKNOWN and NO_VALUE' is: [| r | r := PBObject withAll: { 'tax' -> unknown. 'score' -> noValue }.
  { (r at: 'tax') == unknown. (r at: 'score') == noValue }] value equals: #(true true).
c that: 'a record attribute inside a list stays refused' signals: PBValidationError during: [
  PBObject withAll: { 'x' -> (PBFrozenList withAll: { unknown }) }].
c that: 'the envelope encodes UNKNOWN as {''@unknown'': 0}' is: [| env |
  env := PBAtomEnvelope tag: 'proto_db.core.dbobject.DBObject' oid: (ByteArray withAll: ((1 to: 16) asArray collect: [:i | 1]))
    state: (PBFrozenDict withAssociations: { 'tax' -> unknown }).
  { ((MessagePack decodeOrdered: env encode strictKeys: false) at: 's' ifAbsent: [nil]) at: 'tax' ifAbsent: [nil]. env formatVersion }] value
  equals: { wire value: '@unknown'. 8 }.
c that: 'the envelope encodes NO_VALUE as {''@novalue'': 0}' is: [| env |
  env := PBAtomEnvelope tag: 'proto_db.core.dbobject.DBObject' oid: (ByteArray withAll: ((1 to: 16) asArray collect: [:i | 1]))
    state: (PBFrozenDict withAssociations: { 'score' -> noValue }).
  { ((MessagePack decodeOrdered: env encode strictKeys: false) at: 's' ifAbsent: [nil]) at: 'score' ifAbsent: [nil]. env formatVersion }] value
  equals: { wire value: '@novalue'. 8 }.
dir := FileSystem temp / ('pbst-absence-' , Smalltalk pid printString).
dir deleteAll.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
[| versions |
 versions := [((dir files select: [:f | f basename endsWith: '.seg']) collect: [:f | (PBSegmentHeader decode: f binaryContents) version])
   asSortedCollection asArray].
 db := space newDatabase: 'a'.
 db newTransactionDo: [:tr | tr setRootObject: 'plain' value: (tr newObject: { 'n' -> 1 })].
 c that: 'a space of format-4 records: one segment of version 4' is: versions value equals: #(4).
 db newTransactionDo: [:tr | tr setRootObject: 'held' value: (tr newObject: { 'n' -> 3. 'tax_id' -> unknown })].
 db newTransactionDo: [:tr | tr setRootObject: 'held2' value: (tr newObject: { 'score' -> noValue })].
 c that: 'saving a record with UNKNOWN starts a segment of version 8 (R151)' is: versions value equals: #(4 8).
 c that: 'the root is version 8' is: (PBRootRecord decode: (dir / 'space.root') binaryContents) version equals: 8.
 c that: 'they read back' isTrue: ([| tr | tr := db newTransaction.
   ((tr getRootObject: 'held') at: 'tax_id') == unknown and: [((tr getRootObject: 'held2') at: 'score') == noValue]] value).
 c that: 'the space still reads' is: [(db newTransaction getRootObject: 'plain') at: 'n'] value equals: 1]
  ensure: [space close. dir deleteAll].

"=== the feature rule (format.py _ABSENCE_TAGS, payload_features) ==="
c that: 'DBObject holding UNKNOWN' is: (PBFormat featuresOfTag: 19 state: (PBFrozenDict withAssociations: { 'a' -> unknown }) hasParents: false)
  equals: #('semantic_evolution').
c that: 'DBObject holding NO_VALUE, by name' is: (PBFormat featuresOfTag: 'proto_db.core.dbobject.DBObject'
  state: (PBFrozenDict withAssociations: { 'n' -> 1. 'b' -> noValue }) hasParents: false) equals: #('semantic_evolution').
c that: 'with parents' is: (PBFormat featuresOfTag: 19 state: (PBFrozenDict withAssociations: { 'a' -> unknown }) hasParents: true)
  equals: #('parents' 'semantic_evolution').
c that: 'DBObject without them' is: (PBFormat featuresOfTag: 19 state: (PBFrozenDict withAssociations: { 'a' -> nil. 'b' -> PBMissing default })
  hasParents: false) equals: #().
c that: 'the version those features give' is: (PBFormat versionOfFeatures: #('semantic_evolution')) equals: 8.
| report |
report := c report.
report = 'failed'
  ifTrue: [report displayNl]
  ifFalse: [('absence values ok (' , (report copyFrom: 4 to: report size) , ' checks)') displayNl].
