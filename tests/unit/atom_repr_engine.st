"EXPECT: ok 15"
"The text that names an atom in an error built with the space root or the write permission held
 (P4-101, PBCodec _pyAtomRepr:) is rc6's Atom.__repr__ / OpaqueAtom.__repr__ (core/atom.py), built by the
 engine's reads only: nothing is sent to the atom, and naming an atom changes no state of it (an atom with no
 oid yet prints oid=None and is not given one). The refusal of a reference to an unsaved atom
 (PBCodec _pointerRefOf:, which encodes references under the space root) names it the same way."
Import from: 'protobase'.
Import from: '_check'.

"An application atom that records every message an application class may redefine."
PBObject subclass: #ReprProbed classVariableNames: 'Sends'.
ReprProbed class >> typeName
  ^ 'tests.atom_repr_engine.Probed'.
ReprProbed class >> sends
  ^ Sends isNil ifTrue: [#()] ifFalse: [Sends value].
ReprProbed class >> reset
  Sends isNil ifTrue: [Sends := Atom on: #()].
  Sends swap: [:old | #()].
ReprProbed class >> sent: aSelector
  Sends isNil ifFalse: [Sends swap: [:old | old copyWith: aSelector]].
ReprProbed >> printOn: aStream
  ReprProbed sent: #printOn:.
  ^ super printOn: aStream.
ReprProbed >> printString
  ReprProbed sent: #printString.
  ^ super printString.
ReprProbed >> displayString
  ReprProbed sent: #displayString.
  ^ super displayString.
ReprProbed >> = anObject
  ReprProbed sent: #=.
  ^ super = anObject.
ReprProbed >> hash
  ReprProbed sent: #hash.
  ^ super hash.
ReprProbed >> oid
  ReprProbed sent: #oid.
  ^ super oid.
ReprProbed >> pointer
  ReprProbed sent: #pointer.
  ^ super pointer.
ReprProbed >> tag
  ReprProbed sent: #tag.
  ^ super tag.
PBTypeRegistry register: ReprProbed.

| c oidIndex a text ptr opaque |
c := Check new.
oidIndex := PBAtom allInstVarNames indexOf: 'oid'.

"An atom with no oid yet: rc6 prints oid=None (Atom.__repr__ reads the attribute, it draws none)."
a := ReprProbed new.
ReprProbed reset.
text := PBCodec _pyAtomRepr: a.
c that: 'an atom with no oid is named as rc6 names it, oid=None' is: text equals: '<tests.atom_repr_engine.Probed oid=None>'.
c that: 'naming it draws no oid' is: (a instVarAt: oidIndex) equals: nil.
c that: 'naming it sends nothing to the atom' is: ReprProbed sends equals: #().

"An atom with an oid: the oid, unchanged."
a _oid.
ReprProbed reset.
c that: 'an atom with an oid is named by it' is: ((PBCodec _pyAtomRepr: a) beginsWith: '<tests.atom_repr_engine.Probed oid=') & ((PBCodec _pyAtomRepr: a) ~= '<tests.atom_repr_engine.Probed oid=None>') equals: true.
c that: 'and nothing is sent to it' is: ReprProbed sends equals: #().

"An opaque atom: rc6 OpaqueAtom.__repr__, '<OpaqueAtom {type} at {pointer}>'."
ptr := PBAtomPointer segment: (ByteArray new: 16) offset: 26.
"Any non-nil storage: the stub is never loaded here."
opaque := PBOpaqueAtom named: 'app.Missing' unloadedAt: ptr storage: Object new.
c that: 'an opaque atom is named as rc6 names it' is: (PBCodec _pyAtomRepr: opaque) equals: '<OpaqueAtom app.Missing at ' , ptr printString , '>'.

"A reference to an unsaved atom, refused while the references of a build are encoded (under the root)."
a := ReprProbed new.
ReprProbed reset.
c that: 'a reference to an unsaved atom is refused, the atom named by the engine''s reads' signals: PBValidationError
  containing: 'PBCodec: <tests.atom_repr_engine.Probed oid=None> is not saved' during: [PBCodec _pointerRefOf: a].
c that: 'the refusal sends nothing to the atom' is: ReprProbed sends equals: #().
c that: 'and draws no oid' is: (a instVarAt: oidIndex) equals: nil.

"The defect paths a reapplication or a load may meet under the root name the collection that holds the bad
 value by the engine's reads too (P4-101 sweep): the tree and bucket refusals, and an intention conflict's
 own text."
a := ReprProbed new.
ReprProbed reset.
c that: 'a tree refusal names its owner by the engine''s reads' signals: PBCorruptionError
  containing: '<tests.atom_repr_engine.Probed oid=None> holds' during: [_PBTree notNode: 42 kind: PBPosNode in: a].
c that: 'a bucket refusal names its owner by the engine''s reads' signals: PBCorruptionError
  containing: '<tests.atom_repr_engine.Probed oid=None> holds a bucket' during: [_PBBuckets entriesOf: 42 pairs: false in: a].
c that: 'a missing required field names its owner by the engine''s reads' signals: PBCorruptionError
  containing: 'the left of <tests.atom_repr_engine.Probed oid=None> is nil' during: [_PBTree required: nil kind: PBPosNode field: 'left' in: a].
c that: 'an intention conflict''s own text names an atom value by the engine''s reads'
  is: ((_PBIntentionConflict kind: #key index: nil key: nil detail: [:repr | 'value ' , (repr value: a)]) messageText)
  equals: 'value <tests.atom_repr_engine.Probed oid=None>'.
c that: 'none of them sends anything to the atom' is: ReprProbed sends equals: #().
c that: 'nor draws an oid' is: (a instVarAt: oidIndex) equals: nil.
c report
