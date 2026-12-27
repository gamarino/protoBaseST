"EXPECT: ok 41"
"The envelope key p (format 5, parents; proto_db atom.py _decode_parents and the _ENVELOPE_WITH_PARENTS
 check): the keys are exactly t, oid, s, or t, oid, s and p; p only on a type that may be parented (DBObject
 and its subclasses, opaque atoms); a non-empty tuple of registry names (non-empty Strings) or references to
 parented atoms, none twice. Read only: a record with parents does not encode; with:value: on it keeps
 its parents in memory (phase 2, Task 3) and saving that new version is refused. The texts of the parents refusals are _decode_parents's (with _describe_parent), and the state
 is decoded before the parents, as atom.py _load: a record bad in both reports the state's error first;
 p on a type that may not carry it is the envelope's refusal, before the type and the oid are checked
 (final review of phase 1, M5 and M6)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_payload_storage'.

PBObject subclass: #Order.
Order class >> typeName
  ^ 'acme.sales.Order'.

| c oid map seg tup ref withP env storage stub obj |
c := Check new.
PBTypeRegistry register: Order.
oid := ByteArray withAll: (1 to: 16) asArray.
seg := ByteArray withAll: (101 to: 116) asArray.
map := [:assocs | MessagePackMap withAll: assocs].
tup := [:items | map value: { '@tup' -> items }].
ref := [:offset :type | map value: { '@ref' -> { seg. offset. type } }].
withP := [:t :p | MessagePack encode: (map value: { 't' -> t. 'oid' -> oid. 's' -> (map value: { 'n' -> 1 }). 'p' -> p })].

"A DBObject with parents."
env := PBAtomEnvelope decode: (withP value: 19 value: (tup value: { 'acme.sales.Order' })) expecting: 19.
c that: 'parents is a tuple' isTrue: (env parents isKindOf: PBTuple).
c that: 'parents of a name' is: env parents asArray equals: #('acme.sales.Order').
c that: 'the state is unchanged' is: (env state at: 'n') equals: 1.
env := PBAtomEnvelope decode: (withP value: 'proto_db.core.dbobject.DBObject'
  value: (tup value: { 'a.B'. ref value: 30 value: 'proto_db.core.dbobject.DBObject' })) expecting: 19.
c that: 'parents of a name then a reference (unresolved)' is: (env parents at: 2) class equals: PBUnresolvedRef.
c that: 'the reference keeps its pointer' is: (env parents at: 2) pointer offset equals: 30.
env := PBAtomEnvelope decode: (withP value: 19 value: (tup value: { ref value: 30 value: 19. ref value: 40 value: 19 })) expecting: 19.
c that: 'two references' is: env parents size equals: 2.
env := PBAtomEnvelope decode: (MessagePack encode: (map value: { 'p' -> (tup value: { 'a.B' }). 's' -> (map value: #()). 'oid' -> oid. 't' -> 19 })) expecting: 19.
c that: 'keys in any order' is: env parents asArray equals: #('a.B').
env := PBAtomEnvelope decode: (MessagePack encode: (map value: { 't' -> 19. 'oid' -> oid. 's' -> (map value: #()) })) expecting: 19.
c that: 'no p, no parents' is: env parents equals: nil.
env := PBAtomEnvelope decode: (withP value: 'poly.st.Thing' value: (tup value: { 'a.B' })) expecting: 'poly.st.Thing'.
c that: 'an opaque record may carry parents' is: env parents asArray equals: #('a.B').
env := PBAtomEnvelope decode: (withP value: 'acme.sales.Order' value: (tup value: { 'a.B' })) expecting: 'acme.sales.Order'.
c that: 'a subclass of DBObject may carry parents' is: env parents asArray equals: #('a.B').

"Refusals."
c that: 'p empty tuple' signals: PBCorruptionError containing: 'a non-empty tuple is required' during: [
  PBAtomEnvelope decode: (withP value: 19 value: (tup value: #())) expecting: 19].
c that: 'p holding an empty name' signals: PBCorruptionError containing: 'a parent is a DBObject reference or a registry name' during: [
  PBAtomEnvelope decode: (withP value: 19 value: (tup value: { '' })) expecting: 19].
c that: 'p holding an int' signals: PBCorruptionError containing: 'Malformed parent in the payload: a parent is a DBObject reference or a registry name (a non-empty str), not a int' during: [
  PBAtomEnvelope decode: (withP value: 19 value: (tup value: { 7 })) expecting: 19].
c that: 'p holding an empty name: _describe_parent' signals: PBCorruptionError containing: 'not an empty str' during: [
  PBAtomEnvelope decode: (withP value: 19 value: (tup value: { '' })) expecting: 19].
c that: 'p holding a list: _describe_parent' signals: PBCorruptionError containing: 'not a FrozenList' during: [
  PBAtomEnvelope decode: (withP value: 19 value: (tup value: { #('a.B') })) expecting: 19].
c that: 'p holding the same name twice' signals: PBCorruptionError containing: 'Malformed parents in the payload: ''a.B'' appears more than once' during: [
  PBAtomEnvelope decode: (withP value: 19 value: (tup value: { 'a.B'. 'a.B' })) expecting: 19].
c that: 'p holding the same reference twice' signals: PBCorruptionError containing: 'more than once' during: [
  PBAtomEnvelope decode: (withP value: 19 value: (tup value: { ref value: 30 value: 19. ref value: 30 value: 19 })) expecting: 19].
c that: 'p holding a reference to a record that is not parented' signals: PBCorruptionError
  containing: 'not an atom of type ''proto_db.collections.List''' during: [
  PBAtomEnvelope decode: (withP value: 19 value: (tup value: { ref value: 30 value: 'proto_db.collections.List' })) expecting: 19].
c that: 'p that is a list, not a tuple' signals: PBCorruptionError during: [
  PBAtomEnvelope decode: (withP value: 19 value: { 'a.B' }) expecting: 19].
c that: 'p that is a string' signals: PBCorruptionError during: [
  PBAtomEnvelope decode: (withP value: 19 value: 'a.B') expecting: 19].
c that: 'p on a List record (not parented)' signals: PBCorruptionError containing: 'or t, oid, s and p (p only for a type that may be parented)' during: [
  PBAtomEnvelope decode: (withP value: 'proto_db.collections.List' value: (tup value: { 'a.B' })) expecting: 'proto_db.collections.List'].
c that: 'p on a List record is refused before its oid is checked' signals: PBCorruptionError containing: 'p only for a type that may be parented' during: [
  PBAtomEnvelope decode: (MessagePack encode: (map value: { 't' -> 'proto_db.collections.List'. 'oid' -> #[1 2]. 's' -> (map value: #()).
    'p' -> (tup value: { 'a.B' }) })) expecting: 'proto_db.collections.List'].
c that: 'p on a catalog record (not parented)' signals: PBCorruptionError during: [
  PBAtomEnvelope decode: (withP value: 25 value: (tup value: { 'a.B' })) expecting: 25].
c that: 'a state and parents both malformed: the state is reported first, as proto_db' is: ([
  PBAtomEnvelope decode: (MessagePack encode: (map value: { 't' -> 19. 'oid' -> oid.
    's' -> (map value: { 'n' -> (map value: { '@tup' -> 5 }) }). 'p' -> (tup value: #()) })) expecting: 19. 'no error']
  on: PBCorruptionError do: [:e | e return: ((e messageText includesSubstring: '@tup')
    and: [(e messageText includesSubstring: 'parents') not])]) equals: true.
c that: 'five keys' signals: PBCorruptionError containing: 'not exactly t, oid and s, or t, oid, s and p' during: [
  PBAtomEnvelope decode: (MessagePack encode: (map value: { 't' -> 19. 'oid' -> oid. 's' -> (map value: #()).
    'p' -> (tup value: { 'a.B' }). 'x' -> 1 })) expecting: 19].
c that: 'four keys without p' signals: PBCorruptionError during: [
  PBAtomEnvelope decode: (MessagePack encode: (map value: { 't' -> 19. 'oid' -> oid. 's' -> (map value: #()). 'x' -> 1 })) expecting: 19].
c that: 'p with t missing' signals: PBCorruptionError during: [
  PBAtomEnvelope decode: (MessagePack encode: (map value: { 'p' -> (tup value: { 'a.B' }). 'oid' -> oid. 's' -> (map value: #()). 'x' -> 1 })) expecting: 19].

"The classes."
c that: 'PBAtom is not parented' is: PBAtom isParented equals: false.
c that: 'PBObject is parented' is: PBObject isParented equals: true.
c that: 'a subclass is parented' is: Order isParented equals: true.
c that: 'PBOpaqueAtom is parented' is: PBOpaqueAtom isParented equals: true.
c that: 'a catalog class is not' is: PBStatement isParented equals: false.

"An atom loaded from such a record."
storage := OnePayloadStorage payload: (withP value: 'acme.sales.Order' value: (tup value: { 'a.B' })).
stub := Order unloadedAt: (PBAtomPointer segment: seg offset: 26) storage: storage.
c that: 'the atom answers its parents' is: stub parents asArray equals: #('a.B').
c that: 'the atom reads its field' is: (stub at: 'n') equals: 1.
c that: 'an atom without parents' is: (Order withAll: { 'n' -> 1 }) parents equals: nil.
c that: 'with:value: on a record with parents keeps them, in memory' is: ((stub with: 'n' value: 2) parents asArray) equals: #('a.B').
c that: 'a new version of a record with parents keeps them in its envelope (format 5)'
  is: [| newer | newer := stub withAll: { 'n' -> 2 }.
    { (PBAtomEnvelope _ofAtomTag: (PBAtom _tagOf: newer) oid: (ByteArray new: 16) state: newer state parents: newer _parentsToSave) formatVersion.
      newer _parentsToSave asArray }] value
  equals: { 5. #('a.B') }.
storage := OnePayloadStorage payload: (MessagePack encode: (map value: { 't' -> 19. 'oid' -> oid. 's' -> (map value: { 'n' -> 1 }) })).
stub := PBObject unloadedAt: (PBAtomPointer segment: seg offset: 26) storage: storage.
c that: 'a loaded atom without p answers nil' is: stub parents equals: nil.
c that: 'with:value: still works without parents' is: ((stub with: 'n' value: 2) at: 'n') equals: 2.

"Written since phase 5 (Task 5): the envelope that holds parents encodes as it was read, at format 5."
env := PBAtomEnvelope decode: (withP value: 19 value: (tup value: { 'a.B' })) expecting: 19.
c that: 'an envelope with parents encodes, byte for byte, at format 5'
  is: { env encode = (withP value: 19 value: (tup value: { 'a.B' })). env formatVersion } equals: #(true 5).

"The feature."
c that: 'the features of a record with parents' is: (PBFormat featuresOfTag: 19 state: env state hasParents: env parents notNil)
  equals: #('parents').

c report displayNl.
