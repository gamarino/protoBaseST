"EXPECT: ok 189"
"Linked collections (phase 4, Task 9; proto_db v2.0.0rc6 spec section 9, R40-R47, and R5, R11, R13, R18,
 N5, A-7; ported from tests/unit/test_linked_collections.py).

 getRootObject: on a collection root answers a linked copy: a new stub of the base collection's record,
 carrying the link (the transaction, the root name, the base pointer). Every version a mutator derives
 from it inherits the link and carries its own record of intentions (_changes); its reads are recorded in
 the transaction. A linked version persisted anywhere but as the top-level linked write of its own root
 publishes its whole content, so the transaction depends on the whole source root (A-7). Interleavings are
 explicit: open A, open B, commit B, commit A.
 The P-C probes of the delta validation, the reapplication, the save and the index catch-up also run in a
 three-node in-process cluster (phase 4, Task 19), each concurrent change committed on another node.
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function, in the standalone mode."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_spaces'.
Import from: '_cluster_commit'.

"An application subclass that defines a listed operation (N5): an object root."
PBDictionary subclass: #LinkedOverridingDictionary.
LinkedOverridingDictionary class >> typeName
  ^ 'tests.linked.OverridingDictionary'.
LinkedOverridingDictionary >> setAt: aKey value: aValue
  ^ super setAt: aKey value: aValue.

"An application subclass that defines none of the listed operations: fine-grained (N5)."
PBDictionary subclass: #LinkedPlainSubclass.
LinkedPlainSubclass class >> typeName
  ^ 'tests.linked.PlainSubclass'.

"A fine-grained subclass whose own method builds a version without logging an operation (rc6
 ClearingDictionary): the version is whole (P-B)."
PBDictionary subclass: #LinkedClearingDictionary.
LinkedClearingDictionary class >> typeName
  ^ 'tests.linked.ClearingDictionary'.
LinkedClearingDictionary >> clear
  ^ self _withChanges: { 'root' -> nil. 'count' -> 0 }.

"rc6 _CountingMeta: class sides whose messages would show. The classification may meet a class under the
 space root (P-C), so it sends it no message its class side defines."
PBDictionary subclass: #LinkedMetaPlain.
LinkedMetaPlain class >> typeName
  ^ 'tests.linked.MetaPlain'.
LinkedMetaPlain class >> lookups
  ^ 0.
PBDictionary subclass: #LinkedMetaOverriding.
LinkedMetaOverriding class >> typeName
  ^ 'tests.linked.MetaOverriding'.
LinkedMetaOverriding >> getAt: aKey default: aDefault
  ^ aDefault.
"A class side that redefines the reflection the classification would use: its code must never run."
PBDictionary subclass: #LinkedMetaReflective.
LinkedMetaReflective class >> typeName
  ^ 'tests.linked.MetaReflective'.
LinkedMetaReflective class >> includesSelector: aSelector
  ^ self error: 'the classification ran includesSelector: of the class side'.
LinkedMetaReflective class >> superclass
  ^ self error: 'the classification ran superclass of the class side'.

"P-C probe. A storage that marks its window under the space root: from the read of the root under the root
 lock (PBPublisher step 2) to the release of the lock, so it holds the validation and the build
 (PBTransaction >> _buildOn:stamp:candidate:), the save of every built root (whose encoding writes the tag of
 each record's class, PBTypeRegistry tagFor:) and the publish (phase 4 Task 10 extends it past the save,
 where Task 9 closed it). The mark is the storage's own (one per space), an Atom the publisher's actor sets
 and clears."
PBFileStorage subclass: #LinkedProbeStorage instanceVariableNames: 'building'.
LinkedProbeStorage >> building
  ^ building notNil and: [building value].
LinkedProbeStorage >> sawWindow
  ^ building notNil.
LinkedProbeStorage >> readRoot
  | answer |
  answer := super readRoot.
  self holdsRootLock ifTrue: [
    building isNil ifTrue: [building := Atom on: false].
    building swap: [:old | true]].
  ^ answer.
LinkedProbeStorage >> unlockRoot
  building isNil ifFalse: [building swap: [:old | false]].
  ^ super unlockRoot.

"A fine-grained subclass whose class-side typeName and instance-side isKindOf: fail when sent while the
 storage it watches is validating (the probe above): the commit's validation must send neither. The
 storage watched is the probe test's own, set once below."
PBDictionary subclass: #LinkedProbedDictionary instanceVariableNames: '' classVariableNames: 'ProbeStorage'.
LinkedProbedDictionary class >> probe: aStorage
  ProbeStorage := aStorage.
LinkedProbedDictionary class >> validating
  ^ ProbeStorage notNil and: [ProbeStorage building].
LinkedProbedDictionary class >> typeName
  self validating ifTrue: [^ self error: 'typeName ran in the validation, under the space root'].
  ^ 'tests.linked.ProbedDictionary'.
LinkedProbedDictionary >> isKindOf: aClass
  self class validating ifTrue: [^ self error: 'isKindOf: ran in the validation, under the space root'].
  ^ super isKindOf: aClass.
LinkedProbedDictionary >> isClassObject
  self class validating ifTrue: [^ self error: 'isClassObject ran in the validation, under the space root'].
  ^ super isClassObject.
LinkedProbedDictionary >> tag
  self class validating ifTrue: [^ self error: 'tag ran in the validation, under the space root'].
  ^ super tag.
LinkedProbedDictionary >> _pbIsLargeNodeValue
  self class validating ifTrue: [^ self error: '_pbIsLargeNodeValue ran in the validation, under the space root'].
  ^ false.
LinkedProbedDictionary >> = anObject
  self class validating ifTrue: [^ self error: '= ran in the validation, under the space root'].
  ^ super = anObject.
LinkedProbedDictionary >> hash
  self class validating ifTrue: [^ self error: 'hash ran in the validation, under the space root'].
  ^ super hash.
LinkedProbedDictionary >> printOn: aStream
  self class validating ifTrue: [^ self error: 'printOn: ran in the validation, under the space root'].
  ^ super printOn: aStream.

"An object root (it redefines pointer, a listed operation: N5) whose pointer, tag, isKindOf:, isClassObject,
 respondsTo: and isPBReference fail under the root:
 the save of a root map that refers to it, under the root, must read neither (P-C)."
PBDictionary subclass: #LinkedProbedRoot.
LinkedProbedRoot class >> typeName
  ^ 'tests.linked.ProbedRoot'.
LinkedProbedRoot >> pointer
  LinkedProbedDictionary validating ifTrue: [^ self error: 'pointer ran under the space root'].
  ^ super pointer.
LinkedProbedRoot >> tag
  LinkedProbedDictionary validating ifTrue: [^ self error: 'tag ran under the space root'].
  ^ super tag.
LinkedProbedRoot >> isKindOf: aClass
  LinkedProbedDictionary validating ifTrue: [^ self error: 'isKindOf: ran under the space root'].
  ^ super isKindOf: aClass.
LinkedProbedRoot >> isClassObject
  LinkedProbedDictionary validating ifTrue: [^ self error: 'isClassObject ran under the space root'].
  ^ super isClassObject.
LinkedProbedRoot >> respondsTo: aSelector
  LinkedProbedDictionary validating ifTrue: [^ self error: 'respondsTo: ran under the space root'].
  ^ super respondsTo: aSelector.
LinkedProbedRoot >> isPBReference
  LinkedProbedDictionary validating ifTrue: [^ self error: 'isPBReference ran under the space root'].
  ^ super isPBReference.

"A parented record (format 5, written by hand: protoBaseST writes none) whose parent is a record of
 LinkedProbedParent, whose messages fail under the root (Task 17): the delta validation loads a changed atom
 element under the root (its oid, PBUnit _idOf:), and the load decodes the record's parents
 (PBAtomEnvelope _decodeParents:), which must recognise the parent by class identity and send it nothing."
PBObject subclass: #LinkedParentedChild.
LinkedParentedChild class >> typeName
  ^ 'tests.linked.ParentedChild'.
PBObject subclass: #LinkedProbedParent.
LinkedProbedParent class >> typeName
  ^ 'tests.linked.ProbedParent'.
LinkedProbedParent >> isKindOf: aClass
  self linkedProbeWindow ifTrue: [^ self error: 'a parent''s isKindOf: ran under the space root'].
  ^ super isKindOf: aClass.
LinkedProbedParent >> isClassObject
  self linkedProbeWindow ifTrue: [^ self error: 'a parent''s isClassObject ran under the space root'].
  ^ super isClassObject.
LinkedProbedParent >> respondsTo: aSelector
  self linkedProbeWindow ifTrue: [^ self error: 'a parent''s respondsTo: ran under the space root'].
  ^ super respondsTo: aSelector.
LinkedProbedParent >> isPBReference
  self linkedProbeWindow ifTrue: [^ self error: 'a parent''s isPBReference ran under the space root'].
  ^ super isPBReference.
LinkedProbedParent >> tag
  self linkedProbeWindow ifTrue: [^ self error: 'a parent''s tag ran under the space root'].
  ^ super tag.
LinkedProbedParent >> pointer
  self linkedProbeWindow ifTrue: [^ self error: 'a parent''s pointer ran under the space root'].
  ^ super pointer.
LinkedProbedParent >> printOn: aStream
  self linkedProbeWindow ifTrue: [^ self error: 'a parent''s printOn: ran under the space root'].
  ^ super printOn: aStream.

"The probe's space: before: aBlock runs aBlock once, after the next commit's pre-pass and before the commit
 is queued (rc6 before_lock_step; tests/unit/prepass.st), so the commit is decided on a root that moved:
 validated by the diff, reapplied and saved under the root (phase 4 Task 10)."
PBObjectSpace subclass: #LinkedProbeSpace instanceVariableNames: 'pending'.
LinkedProbeSpace >> before: aBlock
  pending isNil ifTrue: [pending := Atom on: nil].
  pending swap: [:old | aBlock].
LinkedProbeSpace >> _commitEntry: anEntry
  | action |
  (anEntry transaction notNil and: [pending notNil]) ifTrue: [
    action := nil.
    pending swap: [:old | action := old. nil].
    action isNil ifFalse: [action value]].
  ^ super _commitEntry: anEntry.

"P-C in a cluster (phase 4, Task 19): n0's storage of a three-node in-process cluster (CommitKit,
 _cluster_commit.st). A cluster round builds and saves every root inside PBRootHeld during: (round.st), with
 no root lock of the storage, so the window watched is PBRootHeld isHeld; sawWindow records that a save
 (_pushAtom:saving:state:) ran inside it, so the probes below did watch a window."
PBFileStorage subclass: #LinkedClusterProbeStorage instanceVariableNames: 'saw'.
LinkedClusterProbeStorage >> building
  ^ PBRootHeld isHeld.
LinkedClusterProbeStorage >> sawWindow
  ^ saw notNil and: [saw value].
LinkedClusterProbeStorage >> _pushAtom: anEnvelope saving: anAtomOrNil state: aStateOrNil
  PBRootHeld isHeld ifTrue: [
    saw isNil ifTrue: [saw := Atom on: false].
    saw swap: [:old | true]].
  ^ super _pushAtom: anEnvelope saving: anAtomOrNil state: aStateOrNil.
"n0's space: before: aBlock runs aBlock once, after the next commit's pre-pass and before the commit is
 queued, as LinkedProbeSpace's; the blocks the cluster section gives it commit on n1."
SeamSpace subclass: #LinkedClusterSpace instanceVariableNames: 'pending'.
LinkedClusterSpace >> before: aBlock
  pending isNil ifTrue: [pending := Atom on: nil].
  pending swap: [:old | aBlock].
LinkedClusterSpace >> _commitEntry: anEntry
  | action |
  (anEntry transaction notNil and: [pending notNil]) ifTrue: [
    action := nil.
    pending swap: [:old | action := old. nil].
    action isNil ifFalse: [action value]].
  ^ super _commitEntry: anEntry.
CommitKit subclass: #LinkedClusterKit.
LinkedClusterKit >> open: anId
  | st space |
  anId = 'n0' ifFalse: [^ super open: anId].
  st := LinkedClusterProbeStorage clusterPath: dir pathString segmentMaxBytes: PBFileStorage defaultSegmentMaxBytes.
  storages at: anId put: st.
  space := LinkedClusterSpace storage: st coordinator: (self node: anId).
  spaces at: (ids indexOf: anId) put: space.
  ^ space.

"The probe of the #records path (review I1 of Task 11): a stored multimap and its records are engine classes
 (PBRepeatedKeysDictionary, PBCountedSet; P4-10), so they are watched by guards on the messages the engine
 must not send to an atom under the root. Each guard answers super's answer (none of these classes defines
 the selector itself) unless the atom's own storage is a probe storage in its window: the state watched is
 the atom's storage, not a variable of the process."
PBAtom >> linkedProbeWindow
  | s |
  s := self _storage.
  ^ (s class == LinkedProbeStorage or: [s class == LinkedClusterProbeStorage]) and: [s building].
PBRepeatedKeysDictionary >> isKindOf: aClass
  self linkedProbeWindow ifTrue: [^ self error: 'isKindOf: ran under the space root'].
  ^ super isKindOf: aClass.
PBRepeatedKeysDictionary >> isClassObject
  self linkedProbeWindow ifTrue: [^ self error: 'isClassObject ran under the space root'].
  ^ super isClassObject.
PBRepeatedKeysDictionary >> respondsTo: aSelector
  self linkedProbeWindow ifTrue: [^ self error: 'respondsTo: ran under the space root'].
  ^ super respondsTo: aSelector.
PBRepeatedKeysDictionary >> isPBReference
  self linkedProbeWindow ifTrue: [^ self error: 'isPBReference ran under the space root'].
  ^ super isPBReference.
PBRepeatedKeysDictionary >> tag
  self linkedProbeWindow ifTrue: [^ self error: 'tag ran under the space root'].
  ^ super tag.
PBRepeatedKeysDictionary >> pointer
  self linkedProbeWindow ifTrue: [^ self error: 'pointer ran under the space root'].
  ^ super pointer.
PBRepeatedKeysDictionary >> = anObject
  self linkedProbeWindow ifTrue: [^ self error: '= ran under the space root'].
  ^ super = anObject.
PBRepeatedKeysDictionary >> hash
  self linkedProbeWindow ifTrue: [^ self error: 'hash ran under the space root'].
  ^ super hash.
PBRepeatedKeysDictionary >> printOn: aStream
  self linkedProbeWindow ifTrue: [^ self error: 'printOn: ran under the space root'].
  ^ super printOn: aStream.
PBCountedSet >> isKindOf: aClass
  self linkedProbeWindow ifTrue: [^ self error: 'isKindOf: ran under the space root'].
  ^ super isKindOf: aClass.
PBCountedSet >> isClassObject
  self linkedProbeWindow ifTrue: [^ self error: 'isClassObject ran under the space root'].
  ^ super isClassObject.
PBCountedSet >> respondsTo: aSelector
  self linkedProbeWindow ifTrue: [^ self error: 'respondsTo: ran under the space root'].
  ^ super respondsTo: aSelector.
PBCountedSet >> isPBReference
  self linkedProbeWindow ifTrue: [^ self error: 'isPBReference ran under the space root'].
  ^ super isPBReference.
PBCountedSet >> tag
  self linkedProbeWindow ifTrue: [^ self error: 'tag ran under the space root'].
  ^ super tag.
PBCountedSet >> pointer
  self linkedProbeWindow ifTrue: [^ self error: 'pointer ran under the space root'].
  ^ super pointer.
PBCountedSet >> = anObject
  self linkedProbeWindow ifTrue: [^ self error: '= ran under the space root'].
  ^ super = anObject.
PBCountedSet >> hash
  self linkedProbeWindow ifTrue: [^ self error: 'hash ran under the space root'].
  ^ super hash.
PBCountedSet >> printOn: aStream
  self linkedProbeWindow ifTrue: [^ self error: 'printOn: ran under the space root'].
  ^ super printOn: aStream.

"A fine-grained subclass whose own method answers a version of the same content without logging an
 operation: the port of rc6's Dictionary.rebuilt (protoBaseST has no rebuilt, docs/not-done.md; decision
 P4-62), for test_slice_result_assigned_takes_whole_collection."
PBDictionary subclass: #LinkedRebuildingDictionary.
LinkedRebuildingDictionary class >> typeName
  ^ 'tests.linked.RebuildingDictionary'.
LinkedRebuildingDictionary >> rebuilt
  ^ self _withChanges: { 'root' -> (self _stateAt: 'root') }.

"The List of the P-C probe (Task 12): a fine-grained subclass (it defines none of the listed operations)
 whose class-side typeName and instance-side isKindOf:, isClassObject, tag, respondsTo:, isPBReference,
 _pbIsLargeNodeValue, =, hash and printOn: fail while the probe's storage is validating (=, hash and printOn:
 since the final review, ledger 125). pointer is not guarded here: it is a listed operation, so a class that
 redefines it is an object root, not a fine-grained collection (N5); LinkedProbedRoot guards it as one."
PBList subclass: #LinkedProbedList.
LinkedProbedList class >> typeName
  LinkedProbedDictionary validating ifTrue: [^ self error: 'typeName ran in the validation, under the space root'].
  ^ 'tests.linked.ProbedList'.
LinkedProbedList >> isKindOf: aClass
  LinkedProbedDictionary validating ifTrue: [^ self error: 'isKindOf: ran in the validation, under the space root'].
  ^ super isKindOf: aClass.
LinkedProbedList >> isClassObject
  LinkedProbedDictionary validating ifTrue: [^ self error: 'isClassObject ran in the validation, under the space root'].
  ^ super isClassObject.
LinkedProbedList >> tag
  LinkedProbedDictionary validating ifTrue: [^ self error: 'tag ran in the validation, under the space root'].
  ^ super tag.
LinkedProbedList >> respondsTo: aSelector
  LinkedProbedDictionary validating ifTrue: [^ self error: 'respondsTo: ran in the validation, under the space root'].
  ^ super respondsTo: aSelector.
LinkedProbedList >> isPBReference
  LinkedProbedDictionary validating ifTrue: [^ self error: 'isPBReference ran in the validation, under the space root'].
  ^ super isPBReference.
LinkedProbedList >> _pbIsLargeNodeValue
  LinkedProbedDictionary validating ifTrue: [^ self error: '_pbIsLargeNodeValue ran in the validation, under the space root'].
  ^ false.
LinkedProbedList >> = anObject
  LinkedProbedDictionary validating ifTrue: [^ self error: '= ran in the validation, under the space root'].
  ^ super = anObject.
LinkedProbedList >> hash
  LinkedProbedDictionary validating ifTrue: [^ self error: 'hash ran in the validation, under the space root'].
  ^ super hash.
LinkedProbedList >> printOn: aStream
  LinkedProbedDictionary validating ifTrue: [^ self error: 'printOn: ran in the validation, under the space root'].
  ^ super printOn: aStream.

"The first anInteger keys keysAfter:do: gives, leaving the walk early (the range P-C cases, Task 15)."
Object subclass: #LinkedRangeReads.
LinkedRangeReads class >> first: anInteger of: aDictionary after: aKey
  | out |
  out := OrderedCollection new.
  aDictionary keysAfter: aKey do: [:k |
    out addLast: k.
    out size = anInteger ifTrue: [^ out asArray]].
  ^ out asArray.

{ LinkedOverridingDictionary. LinkedPlainSubclass. LinkedClearingDictionary. LinkedProbedDictionary. LinkedProbedRoot.
  LinkedRebuildingDictionary. LinkedProbedList } do: [:each |
  PBTypeRegistry register: each].

| c base space db key whole rootUnit seed content conflict tr x link cached a b t e value foreign branch d2 d3 heldCalls indexCase vecCase catchCase
  before d cleared persist variants seedA tr2 pspace pdb held rkdDir listCase rebuilt rangeCase atomNames
  ckit cspace cdb ndb cheld learnt onPeer outcome |
c := Check new.
base := FileSystem temp / ('pbst-linked-collections-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space newDatabase: 'db'.
key := [:r :k | PBUnit kind: #key root: r key: k index: nil].
whole := [:r | PBUnit kind: #whole root: r key: nil index: nil].
rootUnit := [:r | PBUnit kind: #root root: r key: nil index: nil].
seed := [:name :anArray | db newTransactionDo: [:y | | coll |
  coll := y newDictionary.
  anArray do: [:each | coll := coll setAt: each key value: each value].
  y setRootObject: name value: coll]].
content := [:name | | out |
  out := OrderedCollection new.
  db newTransactionDo: [:y | (y getRootObject: name) items do: [:each | out add: each key -> each value]].
  out asArray].
conflict := [:aTr | [aTr commit. 'no conflict'] on: PBConflictError do: [:err | err return: err unit]].

"test_get_root_object_returns_linked_copy_not_cached_atom"
seed value: 'd' value: { 'a' -> 1 }.
tr := db newTransaction.
x := tr getRootObject: 'd'.
cached := tr _root objects getAt: 'd'.
link := PBLinking linkOf: x.
c that: 'rc6 test_get_root_object_returns_linked_copy_not_cached_atom'
  is: { x == cached. x pointer = cached pointer. x pointer notNil. PBLinking linkOf: cached. cached _link.
    link class. link root. link transaction == tr. link basePointer = cached pointer. (tr getRootObject: 'd') == x }
  equals: { false. true. true. nil. nil. PBLink. 'd'. true. true. true }.
tr abort.

"test_link_inherited_by_mutators"
seed value: 'd' value: { 'a' -> 1 }.
tr := db newTransaction.
x := tr getRootObject: 'd'.
d2 := x setAt: 'b' value: 2.
d3 := d2 removeAt: 'a'.
c that: 'rc6 test_link_inherited_by_mutators'
  is: { (PBLinking linkOf: d2) == (PBLinking linkOf: x). (PBLinking linkOf: d3) == (PBLinking linkOf: x).
    d3 _changes. x _changes. d3 items }
  equals: { true. true. #(#('set' 'b' 2) #('remove' 'a')). #(). { 'b' -> 2 } }.
tr abort.

"test_link_invalid_after_commit_and_abort"
#(#commit #abort) do: [:end | | other |
  seed value: 'd' value: { 'a' -> 1 }.
  tr := db newTransaction.
  x := tr getRootObject: 'd'.
  tr setRootObject: 'd' value: (x setAt: 'b' value: 2).
  c that: 'the link is valid while active[' , end , ']' is: (PBLinking linkOf: x) notNil equals: true.
  tr perform: end.
  other := db newTransaction.
  other setRootObject: 'd' value: (x setAt: 'c' value: 3).
  c that: 'rc6 test_link_invalid_after_commit_and_abort' , '[' , end , ']'
    is: { PBLinking linkOf: x. other _readLog includes: (rootUnit value: 'd') } equals: { nil. true }.
  other abort].

"test_collection_from_other_root_is_unlinked"
seed value: 'd' value: { 'a' -> 1 }.
seed value: 'e' value: { 'z' -> 0 }.
a := db newTransaction. b := db newTransaction.
value := (a getRootObject: 'd') setAt: 'b' value: 2.
a setRootObject: 'd' value: value.
a setRootObject: 'e' value: value.
c that: 'a version stored under another root records that root''s #root, not its own'
  is: { a _readLog includes: (rootUnit value: 'e'). a _readLog includes: (rootUnit value: 'd') } equals: #(true false).
b setRootObject: 'e' value: ((b getRootObject: 'e') setAt: 'y' value: 1).
b commit.
c that: 'rc6 test_collection_from_other_root_is_unlinked' is: (conflict value: a) equals: (rootUnit value: 'e').

"test_collection_from_other_transaction_is_unlinked"
seed value: 'd' value: { 'a' -> 1 }.
a := db newTransaction. b := db newTransaction. t := db newTransaction.
foreign := (a getRootObject: 'd') setAt: 'x' value: 1.
b setRootObject: 'd' value: foreign.
c that: 'a foreign linked version records #root' is: (b _readLog includes: (rootUnit value: 'd')) equals: true.
t setRootObject: 'd' value: ((t getRootObject: 'd') setAt: 'y' value: 2).
t commit.
c that: 'rc6 test_collection_from_other_transaction_is_unlinked' is: (conflict value: b) equals: (rootUnit value: 'd').
a abort.

"test_unassigned_version_reads_still_validated"
seed value: 'd' value: { 'k' -> 1. 'j' -> 1 }.
a := db newTransaction. b := db newTransaction.
branch := (a getRootObject: 'd') setAt: 'x' value: 1.
c that: 'an unassigned branch reads the base' is: (branch getAt: 'k') equals: 1.
a setRootObject: 'other' value: 5.
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'k' value: 2).
b commit.
c that: 'rc6 test_unassigned_version_reads_still_validated'
  is: { conflict value: a. content value: 'd' } equals: { key value: 'd' value: 'k'. { 'j' -> 1. 'k' -> 2 } }.

"test_two_branches_only_assigned_published"
seed value: 'd' value: { 'a' -> 1 }.
a := db newTransaction. b := db newTransaction.
x := a getRootObject: 'd'.
x setAt: 'x' value: 1.
a setRootObject: 'd' value: (x setAt: 'y' value: 2).
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'z' value: 3).
b commit.
c that: 'rc6 test_two_branches_only_assigned_published'
  is: { conflict value: a. content value: 'd' } equals: { 'no conflict'. { 'a' -> 1. 'y' -> 2. 'z' -> 3 } }.

"Two derived branches, one assigned: only its intentions publish, the other's reads still count."
seed value: 'd' value: { 'a' -> 1. 'k' -> 1 }.
a := db newTransaction. b := db newTransaction.
x := a getRootObject: 'd'.
branch := (x setAt: 'p' value: 1) removeAt: 'a'.
a setRootObject: 'd' value: ((x setAt: 'q' value: 2) setAt: 'k' value: 5).
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'z' value: 3).
b commit.
c that: 'two derived branches, one assigned: only its intentions publish'
  is: { branch _changes size. conflict value: a. content value: 'd' }
  equals: { 2. 'no conflict'. { 'a' -> 1. 'k' -> 5. 'q' -> 2. 'z' -> 3 } }.

"test_count_read_on_modified_version_records_whole (R18)"
seed value: 'd' value: { 'a' -> 1 }.
a := db newTransaction. b := db newTransaction.
d2 := (a getRootObject: 'd') setAt: 'x' value: 1.
before := a _readLog includes: (whole value: 'd').
c that: 'count of a changed version' is: { before. d2 count. a _readLog includes: (whole value: 'd') } equals: { false. 2. true }.
a setRootObject: 'd' value: d2.
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'z' value: 3).
b commit.
c that: 'rc6 test_count_read_on_modified_version_records_whole' is: (conflict value: a) equals: (whole value: 'd').

"test_read_of_own_written_key_records_nothing (R9)"
seed value: 'd' value: { 'k' -> 1 }.
tr := db newTransaction.
d2 := (tr getRootObject: 'd') setAt: 'k' value: 5.
before := tr _readLog preconditions collect: [:each | each key -> each value].
c that: 'the write records the key' is: (tr _readLog includes: (key value: 'd' value: 'k')) equals: true.
c that: 'rc6 test_read_of_own_written_key_records_nothing'
  is: { d2 getAt: 'k'. d2 has: 'k'. (tr _readLog preconditions collect: [:each | each key -> each value]) = before }
  equals: { 5. true. true }.
tr abort.

"test_subclass_overriding_set_at_is_object_root"
c that: 'the classification of the subclasses'
  is: { PBLinking isFineGrained: PBDictionary. PBLinking isFineGrained: LinkedPlainSubclass.
    PBLinking isFineGrained: LinkedOverridingDictionary } equals: #(true true false).
db newTransactionDo: [:y | y setRootObject: 'd' value: (((y _new: LinkedOverridingDictionary)) setAt: 'a' value: 1)].
a := db newTransaction. b := db newTransaction.
x := a getRootObject: 'd'.
c that: 'an overriding subclass is an object root'
  is: { x class. PBLinking linkOf: x. a _readLog includes: (rootUnit value: 'd') } equals: { LinkedOverridingDictionary. nil. true }.
a setRootObject: 'd' value: (x setAt: 'x' value: 1).
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'y' value: 2).
b commit.
c that: 'rc6 test_subclass_overriding_set_at_is_object_root' is: (conflict value: a) equals: (rootUnit value: 'd').

"test_unlogged_content_change_takes_whole_collection (P-B)"
#('none' 'other root' 'same root') do: [:concurrent |
  c that: 'the clearing subclass is fine-grained' is: (PBLinking isFineGrained: LinkedClearingDictionary) equals: true.
  db newTransactionDo: [:y |
    y setRootObject: 'd' value: (((y _new: LinkedClearingDictionary) setAt: 'a' value: 1) setAt: 'b' value: 2).
    y setRootObject: 'e' value: 0].
  a := db newTransaction.
  cleared := (a getRootObject: 'd') clear.
  c that: 'an unlogged change is whole and linked[' , concurrent , ']'
    is: { cleared _isWhole. (PBLinking linkOf: cleared) notNil } equals: #(true true).
  a setRootObject: 'd' value: cleared.
  c that: 'its write records #whole[' , concurrent , ']' is: (a _readLog includes: (whole value: 'd')) equals: true.
  concurrent = 'other root' ifTrue: [db newTransactionDo: [:y | y setRootObject: 'e' value: 1]].
  concurrent = 'same root' ifTrue: [db newTransactionDo: [:y | y setRootObject: 'd' value: ((y getRootObject: 'd') setAt: 'z' value: 3)]].
  concurrent = 'same root'
    ifTrue: [c that: 'rc6 test_unlogged_content_change_takes_whole_collection' , '[same root]'
      is: { conflict value: a. content value: 'd' } equals: { whole value: 'd'. { 'a' -> 1. 'b' -> 2. 'z' -> 3 } }]
    ifFalse: [c that: 'rc6 test_unlogged_content_change_takes_whole_collection' , '[' , concurrent , ']'
      is: { conflict value: a. content value: 'd' } equals: { 'no conflict'. #() }]].

"--- A-7: a linked collection persisted anywhere but as its own root's linked write ---"

"Persists the linked copy aCopy of root a (or a version of it) in aTr as aVariant says (rc6 _persist). rc6's
 'saved early' variant needs a transaction save, which protoBaseST has not (decision P4-44)."
persist := [:aVariant :aTr :aCopy | | v |
  aVariant = 'other root' ifTrue: [aTr setRootObject: 'b' value: aCopy].
  aVariant = 'derived version in other root' ifTrue: [aTr setRootObject: 'b' value: (aCopy setAt: 'z' value: 3)].
  aVariant = 'object attribute' ifTrue: [aTr setRootObject: 'b' value: (aTr newObject: { 'copy' -> aCopy })].
  aVariant = 'dictionary value' ifTrue: [aTr setRootObject: 'b' value: (aTr newDictionary setAt: 'k' value: aCopy)].
  aVariant = 'list element' ifTrue: [aTr setRootObject: 'b' value: (aTr newList appendLast: (aCopy setAt: 'z' value: 3))].
  aVariant = 'deep inside an unlinked value' ifTrue: [aTr setRootObject: 'b' value: (aTr newObject: {
    'holder' -> (aTr newDictionary setAt: 'k' value: (aTr newObject: { 'x' -> aCopy })) })].
  aVariant = 'new mutable cell' ifTrue: [aTr newMutable: 'm' value: aCopy].
  aVariant = 'set mutable cell' ifTrue: [aTr setMutable: 'cell' value: (aCopy setAt: 'z' value: 3)].
  aVariant = 'own root and elsewhere' ifTrue: [
    aTr setRootObject: 'a' value: (aCopy setAt: 'y' value: 2).
    aTr setRootObject: 'b' value: (aTr newObject: { 'copy' -> aCopy })].
  aVariant = 'same version in own root and elsewhere' ifTrue: [
    v := aCopy setAt: 'y' value: 2.
    aTr setRootObject: 'a' value: v.
    aTr setRootObject: 'b' value: v].
  aVariant = 'value of its own root''s write' ifTrue: [
    aTr setRootObject: 'a' value: (aCopy setAt: 'self' value: (aTr newObject: { 'copy' -> aCopy }))].
  aVariant = 'tuple in other root' ifTrue: [aTr setRootObject: 'b' value: (PBTuple withAll: { aCopy })].
  aVariant = 'dict in other root' ifTrue: [
    aTr setRootObject: 'b' value: (PBFrozenDict withAssociations: { 'k' -> (aCopy setAt: 'z' value: 3) })].
  aVariant = 'nested list in other root' ifTrue: [aTr setRootObject: 'b' value: { 1. { aCopy } }].
  aVariant = 'tuple in its own root''s linked write' ifTrue: [
    aTr setRootObject: 'a' value: (aCopy setAt: 'self' value: (PBTuple withAll: { aCopy setAt: 'y' value: 2 }))].
  aVariant = 'tuple in new mutable cell' ifTrue: [aTr newMutable: 'm' value: (PBTuple withAll: { aCopy })].
  aVariant = 'tuple in set mutable cell' ifTrue: [aTr setMutable: 'cell' value: (PBTuple withAll: { aCopy. 1 })].
  aVariant = 'nested dict in set mutable cell' ifTrue: [aTr setMutable: 'cell' value: (PBFrozenDict withAssociations: {
    'k' -> { PBFrozenDict withAssociations: { 'j' -> (aCopy setAt: 'z' value: 3) } } })]].
variants := #('other root' 'derived version in other root' 'object attribute' 'dictionary value' 'list element'
  'deep inside an unlinked value' 'new mutable cell' 'set mutable cell' 'own root and elsewhere'
  'same version in own root and elsewhere' 'value of its own root''s write' 'tuple in other root'
  'dict in other root' 'nested list in other root' 'tuple in its own root''s linked write' 'tuple in new mutable cell'
  'tuple in set mutable cell' 'nested dict in set mutable cell').
seedA := [db newTransactionDo: [:y |
  y setRootObject: 'a' value: (y newDictionary setAt: 'x' value: 1).
  (y mutableNames includes: 'cell')
    ifTrue: [y setMutable: 'cell' value: 0]
    ifFalse: [y newMutable: 'cell' value: 0].
  (y mutableNames includes: 'm') ifTrue: [y removeMutable: 'm'].
  (y rootNames includes: 'b') ifTrue: [y removeRootObject: 'b']]].

"test_linked_collection_persisted_elsewhere_depends_on_its_whole_root"
variants do: [:variant |
  seedA value.
  t := db newTransaction.
  persist value: variant value: t value: (t getRootObject: 'a').
  db newTransactionDo: [:y | y setRootObject: 'a' value: ((y getRootObject: 'a') setAt: 'x' value: 100)].
  c that: 'rc6 test_linked_collection_persisted_elsewhere_depends_on_its_whole_root' , '[' , variant , ']'
    is: { conflict value: t. content value: 'a' } equals: { whole value: 'a'. { 'x' -> 100 } }].

"test_linked_collection_persisted_elsewhere_commits_without_a_concurrent_change"
variants do: [:variant |
  seedA value.
  t := db newTransaction.
  persist value: variant value: t value: (t getRootObject: 'a').
  db newTransactionDo: [:y | y setRootObject: 'other' value: 1].
  c that: 'rc6 test_linked_collection_persisted_elsewhere_commits_without_a_concurrent_change' , '[' , variant , ']'
    is: { conflict value: t. t _readLog isWhole: 'a' } equals: { 'no conflict'. true }].

"A linked version written to another root, a cell, a record field and inside a tuple records #whole of its
 source (A-7), at the commit's preparation, not before."
seedA value.
t := db newTransaction.
x := t getRootObject: 'a'.
t setRootObject: 'b' value: x.
t setMutable: 'cell' value: x.
t setRootObject: 'r' value: (t newObject: { 'f' -> x }).
t setRootObject: 's' value: (PBTuple withAll: { x }).
before := t _readLog isWhole: 'a'.
c that: 'a linked version persisted elsewhere records #whole of its source at the commit'
  is: { before. conflict value: t. t _readLog isWhole: 'a'.
    (t _readLog expectedFor: (whole value: 'a') ifAbsent: [nil]) = (PBTokens of: (db newTransaction _root objects getAt: 'a')) }
  equals: { false. 'no conflict'. true. true }.

"test_linked_collection_persisted_elsewhere_has_a_serial_order"
db newTransactionDo: [:y | y setRootObject: 'a' value: ((y newDictionary setAt: 'x' value: 1) setAt: 'y' value: 2).
  (y rootNames includes: 'b') ifTrue: [y removeRootObject: 'b']].
t := db newTransaction. tr2 := db newTransaction.
t setRootObject: 'b' value: ((t getRootObject: 'a') setAt: 'z' value: 3).
tr2 setRootObject: 'a' value: ((tr2 getRootObject: 'a') setAt: 'x' value: 100).
tr2 setRootObject: 'c' value: (tr2 getRootObject: 'b') isNil.
tr2 commit.
c that: 'rc6 test_linked_collection_persisted_elsewhere_has_a_serial_order'
  is: { conflict value: t. db newTransaction getRootObject: 'b' } equals: { whole value: 'a'. nil }.

"test_own_root_linked_write_alone_stays_fine_grained"
seedA value.
t := db newTransaction.
t setRootObject: 'a' value: ((t getRootObject: 'a') setAt: 'y' value: 2).
db newTransactionDo: [:y | y setRootObject: 'a' value: ((y getRootObject: 'a') setAt: 'x' value: 100)].
c that: 'rc6 test_own_root_linked_write_alone_stays_fine_grained'
  is: { conflict value: t. t _readLog isWhole: 'a'. content value: 'a' } equals: { 'no conflict'. false. { 'x' -> 100. 'y' -> 2 } }.

"test_linked_collection_of_another_transaction_records_nothing_in_the_writer: a linked copy of another
 transaction stored here records #root only."
seedA value.
a := db newTransaction. b := db newTransaction.
b setRootObject: 'b' value: (b newObject: { 'copy' -> (a getRootObject: 'a') }).
c that: 'a linked copy of another transaction stored here records #root only'
  is: (b _readLog preconditions collect: [:each | each key]) asArray equals: { rootUnit value: 'b' }.
c that: 'rc6 test_linked_collection_of_another_transaction_records_nothing_in_the_writer'
  is: { conflict value: b. b _readLog isWhole: 'a'. a _readLog isWhole: 'a' } equals: { 'no conflict'. false. false }.
a abort.

"test_classification_runs_no_code_of_the_class_or_its_metaclass: a class side that redefines the reflection
 the classification relies on is an object root, and that code never runs."
c that: 'rc6 test_classification_runs_no_code_of_the_class_or_its_metaclass'
  is: { PBLinking isFineGrained: LinkedMetaPlain. PBLinking isFineGrained: LinkedMetaOverriding.
    [PBLinking isFineGrained: LinkedMetaReflective] on: Error do: [:err | err return: err messageText] }
  equals: #(true false false).

"test_preparation_save_of_plain_values_leaves_removals_alone"
seedA value.
db newTransactionDo: [:y | y setRootObject: 'b' value: (PBTuple withAll: #(1 2))].
db newTransactionDo: [:y |
  y removeRootObject: 'b'.
  y removeMutable: 'cell'.
  y setRootObject: 'c' value: (PBTuple withAll: { y getRootObject: 'a' })].
c that: 'rc6 test_preparation_save_of_plain_values_leaves_removals_alone'
  is: { db newTransaction getRootObject: 'b'. db newTransaction getMutable: 'cell'. content value: 'a' }
  equals: { nil. nil. { 'x' -> 1 } }.

"test_slice_result_assigned_takes_whole_collection (P-B): a version from an unlisted operation (a List's
 slice, which records #whole as it reads the whole list, R14; a Dictionary's rebuilt, here the subclass method
 LinkedRebuildingDictionary >> rebuilt, P4-62) is published under the #whole unit of its root."
db newTransactionDo: [:y | y setRootObject: 'l' value: (y newList extend: #(1 2 3)).
  y setRootObject: 'd' value: ((y _new: LinkedRebuildingDictionary) setAt: 'a' value: 1)].
a := db newTransaction. b := db newTransaction.
a setRootObject: 'l' value: ((a getRootObject: 'l') sliceFrom: 0 to: 2).
rebuilt := (a getRootObject: 'd') rebuilt.
c that: 'rc6 test_slice_result_assigned_takes_whole_collection, the rebuilt version'
  is: { rebuilt _isWhole. (PBLinking linkOf: rebuilt) notNil } equals: #(true true).
a setRootObject: 'd' value: rebuilt.
c that: 'rc6 test_slice_result_assigned_takes_whole_collection, the units'
  is: { a _readLog includes: (whole value: 'd'). a _readLog includes: (whole value: 'l') } equals: #(true true).
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'z' value: 1).
b commit.
c that: 'rc6 test_slice_result_assigned_takes_whole_collection' is: (conflict value: a) equals: (whole value: 'd').
db newTransactionDo: [:y | y setRootObject: 'd' value: (((y getRootObject: 'd') removeAt: 'z') rebuilt)].
c that: 'rc6 test_slice_result_assigned_takes_whole_collection, published as is' is: (content value: 'd') equals: { 'a' -> 1 }.

"P-C: the validation of #rootPresence and #key, the reapplication and the save of what it built run no code
 of a fine-grained subclass (its class-side typeName, its isKindOf:, isClassObject, tag, pointer) while the
 root is held. Each concurrent change lands after the commit's pre-pass (LinkedProbeSpace before:), so the
 commit is decided under the root: the space's trace shows #delta, and #reapplied with the root held (Task 10;
 before it, a change committed first made the pre-pass decide in the caller)."
pspace := LinkedProbeSpace storage: (LinkedProbeStorage path: (base / 'probe') pathString).
pdb := pspace newDatabase: 'db'.
LinkedProbedDictionary probe: pspace storage.
held := [:kind | (pspace _commitTrace ifNil: [#()]) count: [:e | e first == kind and: [kind ~~ #reapplied or: [e last == true]]]].
c that: 'the probed subclass is fine-grained' is: (PBLinking isFineGrained: LinkedProbedDictionary) equals: true.
pdb newTransactionDo: [:y | y setRootObject: 'pd' value: (((y _new: LinkedProbedDictionary) setAt: 'k' value: 1) setAt: 'j' value: 1)].
a := pdb newTransaction.
c that: 'a reads a key of the probed root' is: ((a getRootObject: 'pd') getAt: 'k') equals: 1.
a setRootObject: 'o' value: 1.
pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'pd' value: ((y getRootObject: 'pd') setAt: 'j' value: 2)]].
pspace _traceCommits: true.
c that: 'validating #rootPresence and #key by the diff runs no subclass code under the root'
  is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #delta }
  equals: #('no conflict' 1).
a := pdb newTransaction.
a setRootObject: 'pd' value: ((a getRootObject: 'pd') setAt: 'x' value: 3).
pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'pd' value: ((y getRootObject: 'pd') setAt: 'j' value: 5)]].
pspace _traceCommits: true.
c that: 'reapplying on the probed subclass and saving it under the root runs no subclass code'
  is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #delta. held value: #reapplied.
    pdb newTransactionDo: [:y | { (y getRootObject: 'pd') getAt: 'x'. (y getRootObject: 'pd') getAt: 'j' }] }
  equals: #('no conflict' 1 1 #(3 5)).
c that: 'the probe saw a validation window, now closed' is: { pspace storage sawWindow. pspace storage building } equals: #(true false).
"Task 16: the planted defects of the serializability checker (PBObjectSpace >> _plant:) run under the root
 too, in the delta validation and the reapplication: engine code only, no subclass code; and the version a
 commit built (committedVersion) is recorded there."
a := pdb newTransaction.
a getRootObject: 'pd'.
((a getRootObject: 'pd') getAt: 'k').
a setRootObject: 'o' value: 2.
pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'pd' value: ((y getRootObject: 'pd') setAt: 'k' value: 4)]].
pspace _plant: #(#deltaBlind #key).
pspace _traceCommits: true.
c that: 'Task 16: a key conflict the planted delta blindness drops, under the root, runs no subclass code'
  is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #delta.
    a committedVersion = (pdb newTransactionDo: [:y | y _root version]) }
  equals: #('no conflict' 1 true).
a := pdb newTransaction.
a setRootObject: 'pd' value: ((a getRootObject: 'pd') setAt: 'y' value: 6).
pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'pd' value: ((y getRootObject: 'pd') setAt: 'j' value: 7)]].
pspace _plant: #(#lostIntentions).
pspace _traceCommits: true.
c that: 'Task 16: the planted loss of intentions, under the root, runs no subclass code (the write is lost)'
  is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #reapplied.
    pdb newTransactionDo: [:y | { (y getRootObject: 'pd') getAt: 'y' default: nil. (y getRootObject: 'pd') getAt: 'j' }] }
  equals: #('no conflict' 1 #(nil 7)).
pspace _plant: nil.
a := pdb newTransaction.
a setRootObject: 'pe' value: ((a _new: LinkedProbedDictionary) setAt: 'k' value: 7).
pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'other' value: 1]].
pspace _traceCommits: true.
c that: 'saving a new probed root under the root, after the diff, runs no subclass code'
  is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #delta.
    pdb newTransactionDo: [:y | (y getRootObject: 'pe') ifNotNil: [:pd | pd getAt: 'k']] }
  equals: #('no conflict' 1 7).
a := pdb newTransaction.
a setRootObject: 'pf' value: ((a _new: LinkedProbedDictionary) setAt: 'k' value: 8).
pspace _traceCommits: true.
c that: 'publishing a new probed root as its candidate runs no subclass code under the root'
  is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #candidate.
    pdb newTransactionDo: [:y | (y getRootObject: 'pf') ifNotNil: [:pd | pd getAt: 'k']] }
  equals: #('no conflict' 1 8).
a := pdb newTransaction.
a getRootObject: 'other'.
a setRootObject: 'pr' value: ((a _new: LinkedProbedRoot) setAt: 'k' value: 9).
pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'more' value: 1]].
pspace _traceCommits: true.
c that: 'saving a root map that refers to an object root under the root reads neither its pointer nor its tag'
  is: { (PBLinking isFineGrained: LinkedProbedRoot). [conflict value: a] on: Error do: [:err | err return: err messageText].
    held value: #delta. pdb newTransactionDo: [:y | (y getRootObject: 'pr') ifNotNil: [:pd | pd getAt: 'k']] }
  equals: #(false 'no conflict' 1 9).
c that: 'the window closed with the lock' is: pspace storage building equals: false.
pdb newTransactionDo: [:y | y setRootObject: 'pd' value: (y newDictionary setAt: 'k' value: 1)].
a := pdb newTransaction.
a getRootObject: 'pd'.
a setRootObject: 'o' value: 2.
pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'pd' value: ((y _new: LinkedProbedDictionary) setAt: 'k' value: 1)]].
pspace _traceCommits: true.
c that: 'a replacement by another class conflicts on #rootPresence by the diff, running no subclass code'
  is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #delta }
  equals: { PBUnit kind: #rootPresence root: 'pd' key: nil index: nil. 1 }.
"P-C, atoms held inside values: an atom nested in a PBTuple, a PBFrozenList or a PBFrozenDict is read by the
 engine (class identity, instance variables, the class-to-tag map) in the canonical and wire walks, both in
 the save of a reapplied node holding the value and in the validation token of a root or cell holding it.
 LinkedProbedRoot's tag and pointer fail under the root."
pdb newTransactionDo: [:y | y setRootObject: 'np' value: (y newDictionary setAt: 'j' value: 1)].
{ 'tuple' -> [:atom | PBTuple withAll: { atom. 1 }].
  'frozen list' -> [:atom | PBFrozenList withAll: { 1. atom }].
  'frozen dict' -> [:atom | PBFrozenDict withAssociations: { 'a' -> (PBTuple withAll: { atom }) }].
  'frozen dict key' -> [:atom | PBFrozenDict withAssociations: { (PBTuple withAll: { atom. 1 }) -> 2 }] } do: [:form |
  a := pdb newTransaction.
  a setRootObject: 'np' value: ((a getRootObject: 'np') setAt: form key value: (form value value: (a getRootObject: 'pr'))).
  pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'np' value: ((y getRootObject: 'np') setAt: 'j' value: form key size)]].
  pspace _traceCommits: true.
  c that: 'reapplying a value whose ' , form key , ' holds an atom, and saving it under the root, sends the atom nothing'
    is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #delta. held value: #reapplied.
      pdb newTransactionDo: [:y | (y getRootObject: 'np') ifNotNil: [:np |
        { (PBTokens of: (np getAt: form key)) = (PBTokens of: (form value value: (y getRootObject: 'pr'))). np getAt: 'j' }]] }
    equals: { 'no conflict'. 1. 1. { true. form key size } }].
"An atom as a key of the reapplied dictionary: its order key is computed under the root, from its oid."
a := pdb newTransaction.
a setRootObject: 'np' value: ((a getRootObject: 'np') setAt: (a getRootObject: 'pr') value: 'by atom').
pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'np' value: ((y getRootObject: 'np') setAt: 'j' value: 20)]].
pspace _traceCommits: true.
c that: 'reapplying a write under an atom key, and saving it under the root, sends the atom nothing'
  is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #delta. held value: #reapplied.
    pdb newTransactionDo: [:y | (y getRootObject: 'np') ifNotNil: [:np | { np getAt: (y getRootObject: 'pr'). np getAt: 'j' }]] }
  equals: #('no conflict' 1 1 #('by atom' 20)).
"A read of an atom key, its value changed concurrently after the pre-pass: the diff builds the #key unit of
 the atom under the root, and the conflict's text shows it, sending it nothing (Task 11: the unit's key id
 and the text are taken by class identity and the engine's reads of the atom)."
a := pdb newTransaction.
(a getRootObject: 'np') getAt: (a getRootObject: 'pr').
a setRootObject: 'w' value: 'atom key'.
pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'np' value: ((y getRootObject: 'np') setAt: (y getRootObject: 'pr') value: 'changed')]].
pspace _traceCommits: true.
c that: 'a concurrent change of a read atom key conflicts on #key by the diff, sending the atom nothing'
  is: { ([conflict value: a] on: Error do: [:err | err return: err messageText]) ifNotNil: [:r | (r isKindOf: PBUnit) ifTrue: [r kind] ifFalse: [r]].
    held value: #delta }
  equals: #(#key 1).
"An atom, and a tuple holding one, added to a set saved under the root after the diff (a set is validated
 whole, so another root changes concurrently): their hash keys and the set's encoding meet the atom there."
pdb newTransactionDo: [:y | y setRootObject: 'ns' value: (y newSet add: 0)].
{ 'atom' -> [:atom | atom]. 'tuple' -> [:atom | PBTuple withAll: { atom. 1 }] } do: [:form |
  a := pdb newTransaction.
  a setRootObject: 'ns' value: ((a getRootObject: 'ns') add: (form value value: (a getRootObject: 'pr'))).
  pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'nso' value: form key size]].
  pspace _traceCommits: true.
  c that: 'saving a set holding an element that is or holds an atom (' , form key , ') under the root, after the diff, sends the atom nothing'
    is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #delta.
      pdb newTransactionDo: [:y | (y getRootObject: 'ns') ifNotNil: [:ns |
        { ns has: (form value value: (y getRootObject: 'pr')). ns has: 0. y getRootObject: 'nso' }]] }
    equals: { 'no conflict'. 1. { true. true. form key size } }].
"P-C on the reapplication path of the sets (Task 11): a Set and a CountedSet whose elements are, or hold, the
 object root, changed concurrently after the pre-pass, so that the commit is validated by the diff (#element,
 #count) and its record of intentions reapplied per element under the root. Element equality there is by
 order key (an atom's comes from its oid), never a message to the element."
{ 'atom' -> [:atom | atom]. 'tuple' -> [:atom | PBTuple withAll: { atom. 1 }] } do: [:form | | elementOf |
  elementOf := [:t | form value value: (t getRootObject: 'pr')].
  "an add composes with a concurrent add of another element: reapplied under the root"
  pdb newTransactionDo: [:y | y setRootObject: 'ns' value: (y newSet add: 0)].
  a := pdb newTransaction.
  a setRootObject: 'ns' value: ((a getRootObject: 'ns') add: (elementOf value: a)).
  pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'ns' value: ((y getRootObject: 'ns') add: 5)]].
  pspace _traceCommits: true.
  c that: 'reapplying an add of an element that is or holds an atom (' , form key , ') under the root sends the atom nothing'
    is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #delta. held value: #reapplied.
      pdb newTransactionDo: [:y | | ns | ns := y getRootObject: 'ns'. { ns has: (elementOf value: y). ns has: 5. ns size }] }
    equals: #('no conflict' 1 1 #(true true 3)).
  "the removal of a present element records #element: a concurrent change of another element composes"
  a := pdb newTransaction.
  a setRootObject: 'ns' value: ((a getRootObject: 'ns') remove: (elementOf value: a)).
  pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'ns' value: ((y getRootObject: 'ns') remove: 5)]].
  pspace _traceCommits: true.
  c that: 'validating #element of an element that is or holds an atom (' , form key , ') by the diff, and reapplying its removal, sends the atom nothing'
    is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #delta. held value: #reapplied.
      pdb newTransactionDo: [:y | | ns | ns := y getRootObject: 'ns'. { ns has: (elementOf value: y). ns size }] }
    equals: #('no conflict' 1 1 #(false 1)).
  "the removal of an absent element records its absence: a concurrent add of it conflicts on #element"
  a := pdb newTransaction.
  a setRootObject: 'ns' value: ((a getRootObject: 'ns') remove: (elementOf value: a)).
  pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'ns' value: ((y getRootObject: 'ns') add: (elementOf value: y))]].
  pspace _traceCommits: true.
  c that: 'a concurrent add of the removed element (' , form key , ') conflicts on #element by the diff, sending the atom nothing'
    is: { ([conflict value: a] on: Error do: [:err | err return: err messageText]) ifNotNil: [:r | (r isKindOf: PBUnit) ifTrue: [r kind] ifFalse: [r]].
      held value: #delta. held value: #reapplied }
    equals: #(#element 1 0).
  "counted adds and removes compose per element (D26), reapplied under the root"
  pdb newTransactionDo: [:y | y setRootObject: 'ncs' value: ((y newCountedSet add: 0) add: (elementOf value: y))].
  a := pdb newTransaction.
  a setRootObject: 'ncs' value: (((a getRootObject: 'ncs') add: (elementOf value: a)) add: (elementOf value: a)).
  pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'ncs' value: ((y getRootObject: 'ncs') add: (elementOf value: y))]].
  pspace _traceCommits: true.
  c that: 'reapplying counted adds of an element that is or holds an atom (' , form key , ') under the root sends the atom nothing'
    is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #delta. held value: #reapplied.
      pdb newTransactionDo: [:y | | cs | cs := y getRootObject: 'ncs'. { cs countOf: (elementOf value: y). cs totalCount }] }
    equals: #('no conflict' 1 1 #(4 5)).
  a := pdb newTransaction.
  a setRootObject: 'ncs' value: (((((a getRootObject: 'ncs') remove: (elementOf value: a)) remove: (elementOf value: a))
    remove: (elementOf value: a)) add: (elementOf value: a)).
  pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'ncs' value: (((((y getRootObject: 'ncs') remove: (elementOf value: y))
    remove: (elementOf value: y)) remove: (elementOf value: y)) remove: (elementOf value: y))]].
  pspace _traceCommits: true.
  c that: 'reapplying counted removes then an add of an element (' , form key , ') on a count that reached zero recreates it, sending the atom nothing'
    is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. held value: #delta. held value: #reapplied.
      pdb newTransactionDo: [:y | | cs | cs := y getRootObject: 'ncs'. { cs countOf: (elementOf value: y). cs count. cs totalCount }] }
    equals: #('no conflict' 1 1 #(1 2 2)).
  "countOf: records #count with the base count: a concurrent increment conflicts, by the diff"
  a := pdb newTransaction.
  (a getRootObject: 'ncs') countOf: (elementOf value: a).
  a setRootObject: 'w' value: form key.
  pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'ncs' value: ((y getRootObject: 'ncs') add: (elementOf value: y))]].
  pspace _traceCommits: true.
  c that: 'validating #count of an element that is or holds an atom (' , form key , ') by the diff sends the atom nothing'
    is: { ([conflict value: a] on: Error do: [:err | err return: err messageText]) ifNotNil: [:r | (r isKindOf: PBUnit) ifTrue: [r kind] ifFalse: [r]].
      held value: #delta }
    equals: #(#count 1)].
"A read root, and a read cell, whose value is a tuple holding the atom, changed after the pre-pass: their
 validation tokens are computed under the root."
pdb newTransactionDo: [:y | y setRootObject: 'nt' value: (PBTuple withAll: { y getRootObject: 'pr'. 1 }).
  y newMutable: 'ncell' value: (PBTuple withAll: { y getRootObject: 'pr'. 1 })].
#(#('the same tuple' 1 'no conflict') #('another tuple' 2 #conflict)) do: [:shape |
  a := pdb newTransaction.
  a getRootObject: 'nt'.
  a setRootObject: 'w' value: shape second.
  pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'nt' value: (PBTuple withAll: { y getRootObject: 'pr'. shape second })]].
  pspace _traceCommits: true.
  c that: 'validating a read root holding a tuple with an atom, changed to ' , shape first , ', sends the atom nothing'
    is: { ([conflict value: a] on: Error do: [:err | err return: err messageText]) ifNotNil: [:r | (r isKindOf: PBUnit) ifTrue: [#conflict] ifFalse: [r]].
      held value: #delta }
    equals: { shape at: 3. 1 }.
  a := pdb newTransaction.
  a getMutable: 'ncell'.
  a setRootObject: 'w' value: shape second + 2.
  pspace before: [pdb newTransactionDo: [:y | y setMutable: 'ncell' value: (PBTuple withAll: { y getRootObject: 'pr'. shape second })]].
  pspace _traceCommits: true.
  c that: 'validating a read cell holding a tuple with an atom, changed to ' , shape first , ', sends the atom nothing'
    is: { ([conflict value: a] on: Error do: [:err | err return: err messageText]) ifNotNil: [:r | (r isKindOf: PBUnit) ifTrue: [#conflict] ifFalse: [r]].
      held value: #delta }
    equals: { shape at: 3. 1 }].
"P-C on the decode of a record's parents under the root (Task 17: a commit over a space of format 5 or above is
 written, so a set may hold a record with parents). In a probe space of its own, without an atom cache (so a
 record is decoded at each load), a segment written by hand holds a LinkedProbedParent P and a
 LinkedParentedChild E whose envelope key p holds a reference to P; the set 'nps' holds E (kept by pointer).
 A reads has: E and writes another root; after A's pre-pass E is removed concurrently, so the diff meets E's
 node under the root and builds the #element unit of a fresh stub of E: its oid loads E, which decodes its
 parents. The commit conflicts on #element, and P is sent nothing."
PBTypeRegistry register: LinkedParentedChild.
PBTypeRegistry register: LinkedProbedParent.
[| sb parentRef childRef seg stub qspace qdb qheld |
  qspace := LinkedProbeSpace storage: (LinkedProbeStorage path: (base / 'probe-parents') pathString atomCacheEntries: 0).
  qdb := qspace newDatabase: 'db'.
  qheld := [:kind | (qspace _commitTrace ifNil: [#()]) count: [:e | e first == kind]].
  seg := ByteArray withAll: ((1 to: 16) collect: [:i | 16r5c]).
  sb := SpaceBuilder segment: seg.
  parentRef := sb add: 'tests.linked.ProbedParent' oid: 201 state: { 'n' -> 1 }.
  childRef := sb add: 'tests.linked.ParentedChild' oidBytes: (ByteArray withAll: ((1 to: 16) collect: [:i | 202]))
    state: { 'n' -> 2 } parents: { parentRef }.
  ((base / 'probe-parents') / (seg hex asLowercase , '.seg')) binaryContents: sb segmentBytes.
  stub := PBTypeRegistry unloadedAtomFor: 'tests.linked.ParentedChild' at: childRef pointer storage: qspace storage.
  qdb newTransactionDo: [:y | y setRootObject: 'nps' value: ((y newSet add: 0) add: stub)].
  a := qdb newTransaction.
  c that: 'A reads the parented record in the set' is: ((a getRootObject: 'nps') has: stub unloadedCopy) equals: true.
  a setRootObject: 'w' value: 'parented'.
  qspace before: [qdb newTransactionDo: [:y | y setRootObject: 'nps' value: ((y getRootObject: 'nps') remove: stub unloadedCopy)]].
  qspace _traceCommits: true.
  c that: 'a concurrent removal of a parented record conflicts on #element by the diff, its parent sent nothing (Task 17)'
    is: { ([conflict value: a] on: Error do: [:err | err return: err messageText]) ifNotNil: [:r | (r isKindOf: PBUnit) ifTrue: [r kind] ifFalse: [r]].
      qheld value: #delta. qspace storage sawWindow }
    equals: #(#element 1 true).
  qspace close] value.
"P-C on the reapplication path of the lists (Task 12): a LinkedProbedList, and lists whose items are or hold
 the object root, changed concurrently after the pre-pass, so that the commit is validated under the root by
 the diff (#position, and #whole when the list got shorter) and its record of intentions reapplied there by
 position and by append. Each case runs with the delta verification off and on (verifyDelta: true: the full
 validation runs under the root too, and the trace shows #verified). listCase: { label. the base items. A's
 step. B's step (after A's pre-pass). the outcome expected (a unit kind or 'no conflict'). whether A is
 reapplied. the content expected (as tokens, nil: not checked) }."
listCase := [:row :verify | | out |
  pdb verifyDelta: verify.
  pdb newTransactionDo: [:y | y setRootObject: 'pl' value: ((y _new: LinkedProbedList) extend: ((row at: 2) value: y))].
  a := pdb newTransaction.
  (row at: 3) value: a.
  pspace before: [pdb newTransactionDo: [:y | (row at: 4) value: y]].
  pspace _traceCommits: true.
  out := ([conflict value: a] on: Error do: [:err | err return: err messageText])
    ifNotNil: [:r | (r isKindOf: PBUnit) ifTrue: [r kind] ifFalse: [r]].
  c that: 'P-C, lists (' , (row at: 1) , ', verifyDelta: ' , verify printString , '): decided under the root by the diff, sending the list and its items nothing'
    is: { out. held value: #delta. held value: #reapplied. held value: #verified.
      (row at: 7) isNil ifTrue: [nil] ifFalse: [pdb newTransactionDo: [:y |
        (y getRootObject: 'pl') elements asArray collect: [:v | PBTokens of: v]]] }
    equals: { row at: 5. 1. (row at: 6) ifTrue: [1] ifFalse: [0]. verify ifTrue: [1] ifFalse: [0].
      (row at: 7) isNil ifTrue: [nil] ifFalse: [pdb newTransactionDo: [:y | ((row at: 7) value: y) collect: [:v | PBTokens of: v]]] }.
  pdb verifyDelta: false].
c that: 'the probed list subclass is fine-grained' is: (PBLinking isFineGrained: LinkedProbedList) equals: true.
{ { 'setAt:value: of two positions compose'. [:y | #(1 2 3)].
    [:x | x setRootObject: 'pl' value: ((x getRootObject: 'pl') setAt: 0 value: 'a')].
    [:y | y setRootObject: 'pl' value: ((y getRootObject: 'pl') setAt: 1 value: 'b')].
    'no conflict'. true. [:y | #('a' 'b' 3)] }.
  { 'appends compose in commit order'. [:y | #(1 2 3)].
    [:x | x setRootObject: 'pl' value: ((x getRootObject: 'pl') appendLast: 'x')].
    [:y | y setRootObject: 'pl' value: ((y getRootObject: 'pl') extend: #('y' 'z'))].
    'no conflict'. true. [:y | #(1 2 3 'y' 'z' 'x')] }.
  { 'a read position changed conflicts on #position'. [:y | #(1 2 3)].
    [:x | (x getRootObject: 'pl') getAt: 0. x setRootObject: 'w' value: 1].
    [:y | y setRootObject: 'pl' value: ((y getRootObject: 'pl') setAt: 0 value: 9)].
    #position. false. nil }.
  { 'a set position removed concurrently conflicts on #position'. [:y | #(1 2 3)].
    [:x | x setRootObject: 'pl' value: ((x getRootObject: 'pl') setAt: 2 value: 'a')].
    [:y | y setRootObject: 'pl' value: ((y getRootObject: 'pl') removeAt: 0)].
    #position. false. nil }.
  { 'a structural write conflicts on #whole'. [:y | #(1 2 3)].
    [:x | x setRootObject: 'pl' value: ((x getRootObject: 'pl') insertAt: 0 value: 0)].
    [:y | y setRootObject: 'pl' value: ((y getRootObject: 'pl') appendLast: 4)].
    #whole. false. nil }.
  { 'items that are or hold an atom, set and appended, reapplied'. [:y | #(1 2 3)].
    [:x | x setRootObject: 'pl' value: (((x getRootObject: 'pl') setAt: 0 value: (x getRootObject: 'pr'))
      appendLast: (PBTuple withAll: { x getRootObject: 'pr'. 1 }))].
    [:y | y setRootObject: 'pl' value: ((y getRootObject: 'pl') setAt: 1 value: (PBFrozenList withAll: { y getRootObject: 'pr' }))].
    'no conflict'. true.
    [:y | { y getRootObject: 'pr'. PBFrozenList withAll: { y getRootObject: 'pr' }. 3. PBTuple withAll: { y getRootObject: 'pr'. 1 } }] }.
  { 'a read atom item changed conflicts on #position'. [:y | { y getRootObject: 'pr'. 2 }].
    [:x | (x getRootObject: 'pl') getAt: 0. x setRootObject: 'w' value: 2].
    [:y | y setRootObject: 'pl' value: ((y getRootObject: 'pl') setAt: 0 value: (PBTuple withAll: { y getRootObject: 'pr' }))].
    #position. false. nil }.
  { 'a read atom item kept composes with another position'. [:y | { y getRootObject: 'pr'. 2 }].
    [:x | (x getRootObject: 'pl') getAt: 0. x setRootObject: 'pl' value: ((x getRootObject: 'pl') appendLast: 'x')].
    [:y | y setRootObject: 'pl' value: ((y getRootObject: 'pl') setAt: 1 value: (y getRootObject: 'pr'))].
    'no conflict'. true. [:y | { y getRootObject: 'pr'. y getRootObject: 'pr'. 'x' }] } } do: [:row |
  #(false true) do: [:verify | listCase value: row value: verify]].
c that: 'the window closed with the lock, after the list cases' is: pspace storage building equals: false.
"P-C on the indexed reapplication (Task 13): a LinkedProbedDictionary holding a PBEqualityIndex on the element
 and one on an extractor that records whether the root is held at each call, changed concurrently after the
 pre-pass, so the commit is decided under the root by the diff (#indexDefs, #indexGroup, #key) and its
 intentions reapplied there from the keys its preparation computed (R24, R49). Each case runs with the
 delta verification off and on. indexCase: { label. A's step. B's step (after A's pre-pass). the outcome
 expected. whether A is reapplied. the content expected (key -> value, sorted) or nil }."
heldCalls := Atom on: #().
PBKeySpec registerExtractor: 'tests.linked.held' block: [:v | heldCalls swap: [:old | old copyWith: PBRootHeld isHeld]. v] version: nil.
indexCase := [:row :verify | | out |
  pdb verifyDelta: verify.
  pdb newTransactionDo: [:y | y setRootObject: 'pi' value: (((((y _new: LinkedProbedDictionary) setAt: 'a' value: 5)
    setAt: 'b' value: 6) addIndex: (PBEqualityIndex name: 'e' keySpec: PBKeySpec element))
    addIndex: (PBEqualityIndex name: 'h' keySpec: (PBKeySpec extractor: 'tests.linked.held')))].
  a := pdb newTransaction.
  (row at: 2) value: a.
  pspace before: [pdb newTransactionDo: [:y | (row at: 3) value: y]].
  heldCalls swap: [:old | #()].
  pspace _traceCommits: true.
  out := ([conflict value: a] on: Error do: [:err | err return: err messageText])
    ifNotNil: [:r | (r isKindOf: PBUnit) ifTrue: [r kind] ifFalse: [r]].
  c that: 'P-C, indexes (' , (row at: 1) , ', verifyDelta: ' , verify printString , '): decided under the root by the diff, no extractor there'
    is: { out. held value: #delta. held value: #reapplied. held value: #verified. heldCalls value includes: true.
      (row at: 6) isNil ifTrue: [nil] ifFalse: [pdb newTransactionDo: [:y | | d pairs |
        d := y getRootObject: 'pi'.
        pairs := OrderedCollection new.
        d keysAndValuesDo: [:k :v | pairs add: k -> v].
        { pairs asArray. [(d getIndex: 'e') validate: d elements. (d getIndex: 'h') validate: d elements. true]
          on: Error do: [:err | err return: err messageText] }]] }
    equals: { row at: 4. 1. (row at: 5) ifTrue: [1] ifFalse: [0]. verify ifTrue: [1] ifFalse: [0]. false.
      (row at: 6) isNil ifTrue: [nil] ifFalse: [{ row at: 6. true }] }.
  pdb verifyDelta: false].
{ { 'writers of two keys compose, the indexes from prepared keys'.
    [:x | x setRootObject: 'pi' value: (((x getRootObject: 'pi') setAt: 'a' value: 7) setAt: 'n' value: 8)].
    [:y | y setRootObject: 'pi' value: ((y getRootObject: 'pi') setAt: 'b' value: 9)].
    'no conflict'. true. { 'a' -> 7. 'b' -> 9. 'n' -> 8 } }.
  { 'a lookup of another group composes'.
    [:x | (PBPlanner plan: (x getRootObject: 'pi') where: (PBTerm path: nil op: '==' value: 5) orderBy: nil limit: nil offset: 0) execute.
      x setRootObject: 'w' value: 1].
    [:y | y setRootObject: 'pi' value: ((y getRootObject: 'pi') setAt: 'c' value: 7)].
    'no conflict'. false. nil }.
  { 'a lookup of a changed group conflicts on #indexGroup'.
    [:x | (PBPlanner plan: (x getRootObject: 'pi') where: (PBTerm path: nil op: '==' value: 5) orderBy: nil limit: nil offset: 0) execute.
      x setRootObject: 'w' value: 2].
    [:y | y setRootObject: 'pi' value: ((y getRootObject: 'pi') setAt: 'c' value: 5)].
    #indexGroup. false. nil }.
  { 'a write over a concurrent addIndex: conflicts on #indexDefs'.
    [:x | x setRootObject: 'pi' value: ((x getRootObject: 'pi') setAt: 'n' value: 1)].
    [:y | y setRootObject: 'pi' value: ((y getRootObject: 'pi') addIndex: (PBRangeIndex name: 'r' keySpec: PBKeySpec element))].
    #indexDefs. false. nil }.
  { 'writers of atom-valued elements compose, the atoms sent nothing under the root'.
    [:x | x setRootObject: 'pi' value: ((x getRootObject: 'pi') setAt: 'p' value: (x getRootObject: 'pr'))].
    [:y | y setRootObject: 'pi' value: ((y getRootObject: 'pi') setAt: 'q' value: (y getRootObject: 'pr'))].
    'no conflict'. true. nil } } do: [:row |
  #(false true) do: [:verify | indexCase value: row value: verify]].
c that: 'the window closed with the lock, after the index cases' is: pspace storage building equals: false.

"P-C on the range validation (Task 15, R67, R68): a LinkedProbedDictionary whose keys are Strings and two object
 roots (LinkedProbedRoot atoms, whose pointer, tag, isKindOf:, isClassObject, respondsTo: and isPBReference fail
 under the root), with a PBRangeIndex on its values. A reads a key window (keysAfter:do:, left early) or a range
 index scan; B changes a key or a value inside or outside what A read after A's pre-pass, so the range is
 decided under the root by the diff (the changed keys against the range, by order key: an atom's from its oid);
 with verifyDelta on, the full validation walks the two key trees over the range under the root too. The trace
 shows #delta, #verified when on, and a #compared of the #range unit with the root held. rangeCase: { label. A's
 step. B's step. the outcome expected }."
pdb newTransactionDo: [:y | y setRootObject: 'pr2' value: ((y _new: LinkedProbedRoot) setAt: 'k' value: 10)].
atomNames := pdb newTransactionDo: [:y |
  (PBKeys compare: (y getRootObject: 'pr') with: (y getRootObject: 'pr2')) <= 0
    ifTrue: [#('pr' 'pr2')] ifFalse: [#('pr2' 'pr')]].
rangeCase := [:row :verify | | out |
  pdb verifyDelta: verify.
  pdb newTransactionDo: [:y | y setRootObject: 'pk' value: ((((((((y _new: LinkedProbedDictionary) setAt: 'a' value: 1)
    setAt: 'b' value: 2) setAt: 'c' value: 3) setAt: (y getRootObject: atomNames first) value: 4)
    setAt: (y getRootObject: atomNames last) value: 5) addIndex: (PBRangeIndex name: 'r' keySpec: PBKeySpec element)))].
  a := pdb newTransaction.
  (row at: 2) value: a.
  pspace before: [pdb newTransactionDo: [:y | (row at: 3) value: y]].
  pspace _traceCommits: true.
  out := ([conflict value: a] on: Error do: [:err | err return: err messageText])
    ifNotNil: [:r | (r isKindOf: PBUnit) ifTrue: [{ r kind. r index }] ifFalse: [r]].
  c that: 'P-C, ranges (' , (row at: 1) , ', verifyDelta: ' , verify printString , '): decided under the root by the diff, sending the keys nothing'
    is: { out. held value: #delta. held value: #verified.
      (pspace _commitTrace ifNil: [#()]) anySatisfy: [:e | e first == #compared and: [e last kind == #range]] }
    equals: { row at: 4. 1. verify ifTrue: [1] ifFalse: [0]. true }.
  pdb verifyDelta: false].
{ { 'a key window over atom keys conflicts on a change inside it'.
    [:x | LinkedRangeReads first: 2 of: (x getRootObject: 'pk') after: 'b'. x setRootObject: 'w' value: 3].
    [:y | y setRootObject: 'pk' value: ((y getRootObject: 'pk') setAt: (y getRootObject: atomNames first) value: 40)].
    { #range. nil } }.
  { 'a key window over atom keys composes with a change after it'.
    [:x | LinkedRangeReads first: 2 of: (x getRootObject: 'pk') after: 'b'. x setRootObject: 'w' value: 4].
    [:y | y setRootObject: 'pk' value: ((y getRootObject: 'pk') setAt: (y getRootObject: atomNames last) value: 50)].
    'no conflict' }.
  { 'a range index scan conflicts on a change inside its range'.
    [:x | (PBPlanner plan: (x getRootObject: 'pk') where: (PBTerm path: nil op: '>=' value: 4) orderBy: nil limit: nil offset: 0)
      execute. x setRootObject: 'w' value: 5].
    [:y | y setRootObject: 'pk' value: ((y getRootObject: 'pk') setAt: 'z' value: 6)].
    { #range. 'r' } }.
  { 'a range index scan composes with a change outside its range'.
    [:x | (PBPlanner plan: (x getRootObject: 'pk') where: (PBTerm path: nil op: '>=' value: 4) orderBy: nil limit: nil offset: 0)
      execute. x setRootObject: 'w' value: 6].
    [:y | y setRootObject: 'pk' value: ((y getRootObject: 'pk') setAt: 'c' value: 0)].
    'no conflict' } } do: [:row |
  #(false true) do: [:verify | rangeCase value: row value: verify]].
c that: 'the window closed with the lock, after the range cases' is: pspace storage building equals: false.

"P-C on the vector-indexed reapplication (Task 14, R30): a LinkedProbedDictionary holding an exact and an hnsw
 PBVectorIndex on an extractor that records whether the root is held at each call (it answers a tuple as it is
 and the vector (1.0, 1.0) for an atom, so an application atom is an indexed element), changed concurrently
 after the pre-pass, so the commit is decided under the root by the diff and its intentions reapplied there
 from the vectors its preparation computed. vecCase: { label. A's step. B's step (after A's pre-pass). the
 outcome expected. whether A is reapplied }; with the delta verification off and on."
PBKeySpec registerExtractor: 'tests.linked.vec' block: [:v | heldCalls swap: [:old | old copyWith: PBRootHeld isHeld].
  (PBAtom _isAtom: v) ifTrue: [PBTuple withAll: #(1.0 1.0)] ifFalse: [v]] version: nil.
vecCase := [:row :verify | | out |
  pdb verifyDelta: verify.
  pdb newTransactionDo: [:y | y setRootObject: 'pv' value: (((((y _new: LinkedProbedDictionary)
      setAt: 'a' value: (PBTuple withAll: #(1.0 0.0))) setAt: 'b' value: (y getRootObject: 'pr'))
    addIndex: (PBVectorIndex name: 'x' keySpec: (PBKeySpec extractor: 'tests.linked.vec') dim: 2 metric: 'cosine' backend: 'exact' params: nil))
    addIndex: (PBVectorIndex name: 'h' keySpec: (PBKeySpec extractor: 'tests.linked.vec') dim: 2 metric: 'l2' backend: 'hnsw' params: nil))].
  a := pdb newTransaction.
  (row at: 2) value: a.
  pspace before: [pdb newTransactionDo: [:y | (row at: 3) value: y]].
  heldCalls swap: [:old | #()].
  pspace _traceCommits: true.
  out := ([conflict value: a] on: Error do: [:err | err return: err messageText])
    ifNotNil: [:r | (r isKindOf: PBUnit) ifTrue: [r kind] ifFalse: [r]].
  c that: 'P-C, vector indexes (' , (row at: 1) , ', verifyDelta: ' , verify printString , '): decided under the root by the diff, no extractor there'
    is: { out. held value: #delta. held value: #reapplied. held value: #verified. heldCalls value includes: true.
      pdb newTransactionDo: [:y | | d |
        d := y getRootObject: 'pv'.
        [(d getIndex: 'x') validate: d elements. (d getIndex: 'h') validate: d elements. true]
          on: Error do: [:err | err return: err messageText]] }
    equals: { row at: 4. 1. (row at: 5) ifTrue: [1] ifFalse: [0]. verify ifTrue: [1] ifFalse: [0]. false. true }.
  pdb verifyDelta: false].
{ { 'writers of two keys compose, an atom element included, the vectors prepared'.
    [:x | x setRootObject: 'pv' value: (((x getRootObject: 'pv') setAt: 'a' value: (PBTuple withAll: #(2.0 0.0)))
      setAt: 'n' value: (x getRootObject: 'pr'))].
    [:y | y setRootObject: 'pv' value: ((y getRootObject: 'pv') setAt: 'c' value: (y getRootObject: 'pr'))].
    'no conflict'. true }.
  { 'a removal of the atom element composes with a write of another key'.
    [:x | x setRootObject: 'pv' value: ((x getRootObject: 'pv') removeAt: 'b')].
    [:y | y setRootObject: 'pv' value: ((y getRootObject: 'pv') setAt: 'c' value: 'not a vector')].
    'no conflict'. true }.
  { 'a write of a key changed concurrently conflicts on #key'.
    [:x | x setRootObject: 'pv' value: ((x getRootObject: 'pv') setAt: 'b' value: (PBTuple withAll: #(0.0 2.0)))].
    [:y | y setRootObject: 'pv' value: ((y getRootObject: 'pv') setAt: 'b' value: (PBTuple withAll: #(0.0 5.0)))].
    #key. false } } do: [:row |
  #(false true) do: [:verify | vecCase value: row value: verify]].
c that: 'the window closed with the lock, after the vector cases' is: pspace storage building equals: false.

"P-C on the index catch-up (Task 14, R69): A only adds an index on the extractor that records whether the root
 is held, over a LinkedProbedDictionary holding application atoms; a concurrent commit changes the root before
 A commits, so A's pre-pass catches the index up (the trace's #catchUp, with the root not held), and a second
 commit after the pre-pass changes another root (A composes, decided by the diff under the root) or the same
 one (A conflicts on #whole: no catch-up under the root). catchCase: { label. the concurrent step before the
 commit. the step after its pre-pass. the outcome expected }; with the delta verification off and on."
catchCase := [:row :verify | | out |
  pdb verifyDelta: verify.
  pdb newTransactionDo: [:y | y setRootObject: 'pc' value: (((y _new: LinkedProbedDictionary) setAt: 'a' value: 5)
    setAt: 'b' value: (y getRootObject: 'pr'))].
  a := pdb newTransaction.
  a setRootObject: 'pc' value: ((a getRootObject: 'pc') addIndex: (PBEqualityIndex name: 'h' keySpec: (PBKeySpec extractor: 'tests.linked.held'))).
  pdb newTransactionDo: [:y | (row at: 2) value: y].
  pspace before: [pdb newTransactionDo: [:y | (row at: 3) value: y]].
  heldCalls swap: [:old | #()].
  pspace _traceCommits: true.
  out := ([conflict value: a] on: Error do: [:err | err return: err messageText])
    ifNotNil: [:r | (r isKindOf: PBUnit) ifTrue: [r kind] ifFalse: [r]].
  "A pre-pass that failed left its step unrun: it must not run at a later commit."
  pspace before: nil.
  c that: 'P-C, catch-up (' , (row at: 1) , ', verifyDelta: ' , verify printString , '): caught up outside the root, decided under it by the diff'
    is: { out. ((pspace _commitTrace ifNil: [#()]) select: [:t | t first == #catchUp]) collect: [:t | t last].
      held value: #delta. held value: #verified. heldCalls value notEmpty. heldCalls value includes: true.
      pdb newTransactionDo: [:y | | d |
        d := y getRootObject: 'pc'.
        { d indexNames. (d getIndex: 'h') isNil
          ifTrue: [nil]
          ifFalse: [[(d getIndex: 'h') validate: d elements. true] on: Error do: [:err | err return: err messageText]] }] }
    equals: { row at: 4. #(false). 1. verify ifTrue: [1] ifFalse: [0]. true. false.
      (row at: 4) = 'no conflict' ifTrue: [#(#('h') true)] ifFalse: [#(#() nil)] }.
  pdb verifyDelta: false].
{ { 'an addIndex: catches up with a write of an atom element, then composes with another root'.
    [:y | y setRootObject: 'pc' value: (((y getRootObject: 'pc') setAt: 'c' value: (y getRootObject: 'pr')) removeAt: 'a')].
    [:y | y setRootObject: 'w' value: 3].
    'no conflict' }.
  { 'a caught-up root changed after the pre-pass conflicts on #whole'.
    [:y | y setRootObject: 'pc' value: ((y getRootObject: 'pc') setAt: 'c' value: 7)].
    [:y | y setRootObject: 'pc' value: ((y getRootObject: 'pc') setAt: 'd' value: (y getRootObject: 'pr'))].
    #whole } } do: [:row |
  #(false true) do: [:verify | catchCase value: row value: verify]].
PBKeySpec unregisterExtractor: 'tests.linked.vec'.
PBKeySpec unregisterExtractor: 'tests.linked.held'.
c that: 'the window closed with the lock, after the catch-up cases' is: pspace storage building equals: false.
pspace close.

"P-C on the #records path (review I1 of Task 11): a transaction reads a stored multimap (written by proto_db
 v2.0.0rc4, tests/conformance/fetch_rkd_v4_seeds.sh, pinned; P4-10), and a concurrent commit after its pre-pass
 replaces it by another stored multimap, so the #records unit is validated by the diff under the root, and the
 reapplication and the save of the new root map meet the multimaps and their records there. The guards above
 fail when the engine sends the multimap or its records a message it must not. Each row runs with the delta
 verification off and on, as the list, index and range probes do (verifyDelta: true: the full validation runs
 under the root too)."
rkdDir := Check repo / 'tests' / 'conformance' / 'vectors-rkd-v4'.
c that: 'the vendored writable multimap space matches its pinned SHA-256'
  is: { (rkdDir / 'SHA256SUMS') binaryContents sha256 hex asLowercase.
    ((rkdDir / 'SHA256SUMS') contents lines reject: [:l | l isEmpty]) allSatisfy: [:l |
      (rkdDir / (l copyFrom: 67 to: l size)) binaryContents sha256 hex asLowercase = (l copyFrom: 1 to: 64)] }
  equals: #('d6ea5d1379de3f716f7c4d92cbc1c8972916f9e9162d63ebc0c7d9ef11b82c0c' true).
#(false true) do: [:verify |
{ { #getAt:. 'k'. 'r2'. 'no conflict' }. { #has:. 'k'. 'r2'. 'no conflict' }.
  { #getAt:. 'k'. 'm'. #records }. { #has:. 'j'. 'r2'. #records } } doWithIndex: [:row :i | | dir |
  "a new copy of the vendored space for each row"
  dir := base / ('probe-rkd-' , i printString , '-' , verify printString).
  dir ensureCreateDirectory.
  (rkdDir / 'space') children do: [:f | (dir / f basename) binaryContents: f binaryContents].
  pspace := LinkedProbeSpace storage: (LinkedProbeStorage path: dir pathString).
  pdb := pspace openDatabase: 'db'.
  pdb verifyDelta: verify.
  a := pdb newTransaction.
  row first == #getAt:
    ifTrue: [(a getRootObject: 'r') getAt: (row at: 2)]
    ifFalse: [(a getRootObject: 'r') has: (row at: 2)].
  a setRootObject: 'w' value: row first.
  pspace before: [pdb newTransactionDo: [:y | y setRootObject: 'r' value: (y getRootObject: (row at: 3))]].
  pspace _traceCommits: true.
  c that: 'validating #records of a read multimap (' , row first , ' ' , (row at: 2) , ', r replaced by ' , (row at: 3)
      , ', verifyDelta: ' , verify printString , ') by the diff, and saving the new root map under the root, sends the multimap and its records nothing'
    is: { ([conflict value: a] on: Error do: [:err | err return: err messageText]) ifNotNil: [:r | (r isKindOf: PBUnit) ifTrue: [r kind] ifFalse: [r]].
      held value: #delta. held value: #verified.
      pdb newTransactionDo: [:y | | r |
        r := y getRootObject: 'r'.
        { (y getRootObject: 'w') ifNotNil: [:w | w asSymbol]. r has: 'j'. (r getAt: 'k') items }].
      { pspace storage sawWindow. pspace storage building } }
    equals: { row at: 4. 1. verify ifTrue: [1] ifFalse: [0].
      { (row at: 4) = 'no conflict' ifTrue: [row first] ifFalse: [nil]. (row at: 3) = 'r2'.
        (row at: 3) = 'r2' ifTrue: [{ 'r0' -> 1 }] ifFalse: [{ 1 -> 1 }] }.
      #(true false) }.
  pspace close]].

"P-C in a cluster (phase 4, Task 19; R38, R65): the delta validation, the reapplication, the save and the index
 catch-up of a commit on n0 of a three-node in-process cluster, each concurrent change committed on n1 after
 n0's pre-pass (LinkedClusterSpace before:), so n0's round validates by the diff and reapplies on a base n1
 built, with the space root held (PBRootHeld). The guards are the standalone probes' (LinkedProbedDictionary,
 LinkedProbedRoot, the engine-class guards of PBAtom >> linkedProbeWindow), watching n0's storage. Before each
 step n1 has learnt n0's last root, and after it n0 has learnt n1's (learnt: conditions waited with
 CommitKit's deadline), so every step runs on the newest root and nothing depends on time."
ckit := LinkedClusterKit ids: #('n0' 'n1' 'n2') dir: FileSystem temp / ('pbst-linked-collections-cluster-' , Smalltalk pid printString , '-'
    , Time microsecondClockValue printString)
  options: CommitKit heldClockOptions.
ckit openAll.
cspace := ckit space: 'n0'.
cdb := cspace newDatabase: 'db'.
LinkedProbedDictionary probe: cspace storage.
cheld := [:kind | (cspace _commitTrace ifNil: [#()]) count: [:e | e first == kind and: [kind ~~ #reapplied or: [e last == true]]]].
learnt := [(ckit waitUntil: [| r0 r1 | r0 := (ckit node: 'n0') committedRoot. r1 := (ckit node: 'n1') committedRoot.
  r0 notNil and: [r1 notNil and: [r0 key = r1 key]]]) ifFalse: [Error signal: 'n0 and n1 did not learn the same committed root within the kit''s deadline']].
ndb := ckit db: 'db' on: 'n1'.
"aBlock committed on n1 (run: with retries), n1 having learnt n0's root first and n0 learning n1's after."
onPeer := [:aBlock | learnt value. ndb run: aBlock retries: 50. learnt value].
cdb newTransactionDo: [:y | y setRootObject: 'pd' value: (((y _new: LinkedProbedDictionary) setAt: 'k' value: 1) setAt: 'j' value: 1).
  y setRootObject: 'pr' value: ((y _new: LinkedProbedRoot) setAt: 'k' value: 9)].
cdb newTransactionDo: [:y | y setRootObject: 'np' value: (y newDictionary setAt: 'j' value: 1).
  y setRootObject: 'ncs' value: ((y newCountedSet add: 0) add: (y getRootObject: 'pr'))].
learnt value.
a := cdb newTransaction.
(a getRootObject: 'pd') getAt: 'k'.
a setRootObject: 'o' value: 1.
cspace before: [onPeer value: [:y | y setRootObject: 'pd' value: ((y getRootObject: 'pd') setAt: 'j' value: 2)]].
cspace _traceCommits: true.
c that: 'cluster: validating #rootPresence and #key by the diff, on a base n1 built, runs no subclass code under the root'
  is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. cheld value: #delta }
  equals: #('no conflict' 1).
learnt value.
a := cdb newTransaction.
a setRootObject: 'pd' value: ((a getRootObject: 'pd') setAt: 'x' value: 3).
cspace before: [onPeer value: [:y | y setRootObject: 'pd' value: ((y getRootObject: 'pd') setAt: 'j' value: 5)]].
cspace _traceCommits: true.
c that: 'cluster: reapplying on the probed subclass over n1''s root and saving it under the root runs no subclass code'
  is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. cheld value: #delta. cheld value: #reapplied.
    cdb newTransactionDo: [:y | { (y getRootObject: 'pd') getAt: 'x'. (y getRootObject: 'pd') getAt: 'j' }] }
  equals: #('no conflict' 1 1 #(3 5)).
c that: 'cluster: the probe saw saves inside the root-held window, now closed'
  is: { cspace storage sawWindow. cspace storage building } equals: #(true false).
learnt value.
a := cdb newTransaction.
a setRootObject: 'np' value: ((a getRootObject: 'np') setAt: (a getRootObject: 'pr') value: 'by atom').
cspace before: [onPeer value: [:y | y setRootObject: 'np' value: ((y getRootObject: 'np') setAt: 'j' value: 20)]].
cspace _traceCommits: true.
c that: 'cluster: reapplying a write under an atom key over n1''s root, and saving it under the root, sends the atom nothing'
  is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. cheld value: #delta. cheld value: #reapplied.
    cdb newTransactionDo: [:y | (y getRootObject: 'np') ifNotNil: [:np | { np getAt: (y getRootObject: 'pr'). np getAt: 'j' }]] }
  equals: #('no conflict' 1 1 #('by atom' 20)).
learnt value.
a := cdb newTransaction.
a setRootObject: 'ncs' value: (((a getRootObject: 'ncs') add: (a getRootObject: 'pr')) add: (a getRootObject: 'pr')).
cspace before: [onPeer value: [:y | y setRootObject: 'ncs' value: ((y getRootObject: 'ncs') add: (y getRootObject: 'pr'))]].
cspace _traceCommits: true.
c that: 'cluster: counted adds of an atom compose with n1''s add, reapplied under the root sending the atom nothing'
  is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. cheld value: #delta. cheld value: #reapplied.
    cdb newTransactionDo: [:y | | cs | cs := y getRootObject: 'ncs'. { cs countOf: (y getRootObject: 'pr'). cs totalCount }] }
  equals: #('no conflict' 1 1 #(4 5)).
"The indexed reapplication (the first indexCase row) and the index catch-up (the first catchCase row), in the cluster."
PBKeySpec registerExtractor: 'tests.linked.cheld' block: [:v | heldCalls swap: [:old | old copyWith: PBRootHeld isHeld]. v] version: nil.
cdb newTransactionDo: [:y | y setRootObject: 'pi' value: (((((y _new: LinkedProbedDictionary) setAt: 'a' value: 5)
  setAt: 'b' value: 6) addIndex: (PBEqualityIndex name: 'e' keySpec: PBKeySpec element))
  addIndex: (PBEqualityIndex name: 'h' keySpec: (PBKeySpec extractor: 'tests.linked.cheld')))].
learnt value.
a := cdb newTransaction.
a setRootObject: 'pi' value: (((a getRootObject: 'pi') setAt: 'a' value: 7) setAt: 'n' value: 8).
cspace before: [onPeer value: [:y | y setRootObject: 'pi' value: ((y getRootObject: 'pi') setAt: 'b' value: 9)]].
heldCalls swap: [:old | #()].
cspace _traceCommits: true.
c that: 'cluster: indexed writers of two keys compose over n1''s root, the indexes reapplied from prepared keys, no extractor under the root'
  is: { [conflict value: a] on: Error do: [:err | err return: err messageText]. cheld value: #delta. cheld value: #reapplied.
    heldCalls value includes: true.
    cdb newTransactionDo: [:y | | dd pairs |
      dd := y getRootObject: 'pi'.
      pairs := OrderedCollection new.
      dd keysAndValuesDo: [:k :v | pairs add: k -> v].
      { pairs asArray. [(dd getIndex: 'e') validate: dd elements. (dd getIndex: 'h') validate: dd elements. true]
        on: Error do: [:err | err return: err messageText] }] }
  equals: { 'no conflict'. 1. 1. false. { { 'a' -> 7. 'b' -> 9. 'n' -> 8 }. true } }.
cdb newTransactionDo: [:y | y setRootObject: 'pc' value: (((y _new: LinkedProbedDictionary) setAt: 'a' value: 5)
  setAt: 'b' value: (y getRootObject: 'pr'))].
learnt value.
a := cdb newTransaction.
a setRootObject: 'pc' value: ((a getRootObject: 'pc') addIndex: (PBEqualityIndex name: 'h' keySpec: (PBKeySpec extractor: 'tests.linked.cheld'))).
onPeer value: [:y | y setRootObject: 'pc' value: (((y getRootObject: 'pc') setAt: 'c' value: (y getRootObject: 'pr')) removeAt: 'a')].
cspace before: [onPeer value: [:y | y setRootObject: 'w' value: 3]].
heldCalls swap: [:old | #()].
cspace _traceCommits: true.
outcome := [conflict value: a] on: Error do: [:err | err return: err messageText].
c that: 'cluster: an addIndex: over n1''s write of an atom element is caught up in the pre-pass, outside the root, and composes by the diff'
  is: { outcome. ((cspace _commitTrace ifNil: [#()]) select: [:t | t first == #catchUp]) collect: [:t | t last].
    cheld value: #delta. heldCalls value notEmpty. heldCalls value includes: true.
    cdb newTransactionDo: [:y | | dd |
      dd := y getRootObject: 'pc'.
      { dd indexNames. [(dd getIndex: 'h') validate: dd elements. true] on: Error do: [:err | err return: err messageText] }] }
  equals: { 'no conflict'. #(false). 1. true. false. #(#('h') true) }.
PBKeySpec unregisterExtractor: 'tests.linked.cheld'.
c that: 'cluster: the window closed' is: cspace storage building equals: false.
ckit shutdown.

"R47: a read through a linked version after its transaction ended records nothing and signals nothing."
#(#commit #abort) do: [:end | | logged |
  seed value: 'd' value: { 'a' -> 1 }.
  tr := db newTransaction.
  x := tr getRootObject: 'd'.
  tr perform: end.
  logged := tr _readLog preconditions size.
  c that: 'a read after the transaction ended records nothing and signals nothing'
    is: ([{ x getAt: 'a'. x has: 'zz'. x size. x keys. tr _readLog preconditions size = logged }]
      on: Error do: [:err | err return: err messageText])
    equals: { 1. false. 1. #('a'). true }].
"The engine's record itself (the read that raced the end of its transaction past the link's validity
 test): it records nothing and signals nothing once the transaction is not active, preparing included."
#(#commit #abort) do: [:end | | logged |
  tr := db newTransaction.
  tr getRootObject: 'd'.
  tr perform: end.
  logged := tr _readLog preconditions size.
  c that: 'rc6 R47' , '[' , end , '] a record after the end is dropped'
    is: ([tr _record: (key value: 'd' value: 'late') expected: PBTokens missing. tr _readLog preconditions size = logged]
      on: Error do: [:err | err return: err messageText])
    equals: true].

c report
] ensure: [base deleteAll].
