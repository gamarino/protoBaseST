"-- treediff.st: the structural diff of persistent AVL trees --

The diff delta validation runs (proto_db v2.0.0rc6 proto_db/collections/diff.py :48-228; rc6 spec
R65; plan phase 4, Task 7; decision P4-27). Two versions of a collection share every subtree a write
did not touch: path copying rebuilds only the nodes along the paths it changed (avl.st). The walks
here go down two trees together and skip every pair of subtrees that is the same subtree, the same
object or two saved nodes of one storage pointer, without loading it. Two subtrees equal by value
but not the same subtree are walked. The cost is bounded by the nodes that differ (O(changes x log n)
node visits), not by the size of the trees.

  PBTreeDiff sameSubtree: a as: b
                          whether a and b are the same subtree: the same object (nil and nil
                          included), or two saved atoms with equal PBAtomPointers (a stub is
                          compared by its pointer, never loaded); rc6 same_subtree
  PBTreeDiff changedKeysFrom: oldRoot to: newRoot
                          the keys present in one of the two keyed trees only, or whose stored
                          value differs by token (PBTokens: a PBValueBox or a nested atom by its
                          pointer, never loaded; 1 and 1.0 differ), an Array in key order;
                          rc6 changed_keys
  PBTreeDiff changedEntriesFrom: oldRoot to: newRoot
                          the same walk, an Array of { key. old stored value. new stored value },
                          PBTokens missing for the side that lacks the key; rc6 changed_entries
  PBTreeDiff changedBucketMembersFrom: oldRoot to: newRoot elementOf: aBlock
                          the members of a hash collection (a keyed tree from bucket hash to
                          bucket tuple) whose entry differs: present in one tree only, or stored
                          with another token (the exact member, its count or its value). Only the
                          buckets that changed are compared, member by member; aBlock answers the
                          member an entry holds, and members are identified by order key, as the
                          collection's own lookup identifies them; rc6 changed_bucket_members
  PBTreeDiff changedKeysIn: aRange from: oldRoot to: newRoot
                          the keys inside the PBKeyRange aRange whose entry differs between the two keyed
                          trees, each walked over the range only; rc6 range_holds
  PBTreeDiff changedPositionsFrom: oldRoot to: newRoot stop: anInteger
                          the positions 0 <= p < anInteger whose stored item differs by token
                          between two positional trees that both hold at least anInteger items,
                          an Array in order; rc6 changed_positions

The absent side of an entry is PBTokens missing, a private object, where rc6 has ABSENT: never the
Symbol #absent, which a stored String 'absent' equals in protoST (STATUS D35).

Engine code only (P-C): nodes are compared by order key (PBKeys) and stored values by token, never by
a user callback; the elementOf: block is the collection's own (_elementOf:). A node of another kind,
or a value that is not a node, is refused as the walks of avl.st refuse it (_PBTree)."

Import from: 'protobase/errors'.
Import from: 'protobase/keys'.
Import from: 'protobase/registry'.
Import from: 'protobase/preconditions'.
Import from: 'protobase/avl'.

"=== _PBDiffSide ============================================================="

"One side of a walk (rc6's stack of subtrees and entries): a stack whose top is last. An item is a
 subtree still to be expanded (a node), or an entry, a node visited for its own key, held as a
 one-element Array { node } (rc6 _Entry). Beside each item, the order key of the first key of that
 subtree once it is known (rc6 _FirstKeys): a subtree is pushed once and popped once, so the memo is
 per stack slot, and the left child of an expanded subtree inherits its parent's first key. keyed
 tells the kind of the nodes (PBKeyNode or PBPosNode), checked as each is reached. The side belongs
 to one walk and never outlives it."
Object subclass: #_PBDiffSide instanceVariableNames: 'items firsts keyed'.

_PBDiffSide class >> root: aRoot keyed: aBoolean
  ^ self basicNew _setRoot: aRoot keyed: aBoolean.

_PBDiffSide >> _setRoot: aRoot keyed: aBoolean
  | root |
  keyed := aBoolean.
  items := OrderedCollection new.
  firsts := OrderedCollection new.
  root := self _node: aRoot.
  root isNil ifFalse: [
    items addLast: root.
    firsts addLast: nil].

"aNode checked as a node of the walk's kind, or nil."
_PBDiffSide >> _node: aNode
  ^ keyed ifTrue: [aNode _pbKeyNodeIn: PBTreeDiff] ifFalse: [aNode _pbPosNodeIn: PBTreeDiff].

_PBDiffSide >> isEmpty
  ^ items isEmpty.

"The top item (a subtree or an entry), or nil when the side is exhausted."
_PBDiffSide >> top
  ^ items isEmpty ifTrue: [nil] ifFalse: [items last].

"Whether the top is a subtree still to be expanded."
_PBDiffSide >> topIsTree
  ^ items notEmpty and: [items last class ~~ Array].

"The node of the entry on top."
_PBDiffSide >> topEntryNode
  ^ items last at: 1.

_PBDiffSide >> pop
  firsts removeLast.
  ^ items removeLast.

"Replaces the subtree on top by its right subtree, its own entry and its left subtree, the left one on
 top: in order (rc6 _expand)."
_PBDiffSide >> expand
  | node first left right |
  first := firsts removeLast.
  node := items removeLast.
  left := self _node: node left.
  right := self _node: node right.
  right isNil ifFalse: [
    items addLast: right.
    firsts addLast: nil].
  items addLast: { node }.
  firsts addLast: nil.
  left isNil ifFalse: [
    items addLast: left.
    firsts addLast: first].

"The order key of the first key of the subtree on top (its leftmost node), computed once per slot."
_PBDiffSide >> topFirstOrderKey
  | first leftmost next |
  first := firsts last.
  first isNil ifFalse: [^ first].
  leftmost := items last.
  [(next := self _node: leftmost left) notNil] whileTrue: [leftmost := next].
  first := leftmost orderKey.
  firsts at: firsts size put: first.
  ^ first.

"=== PBTreeDiff ==============================================================="

"The diffs of the module comment: class side only."
Object subclass: #PBTreeDiff.

PBTreeDiff class >> sameSubtree: a as: b
  | pointer |
  a == b ifTrue: [^ true].
  "Engine reads, no message to a or b (P-C: the commit diffs root maps under the space root)."
  ((PBAtom _isAtom: a) and: [PBAtom _isAtom: b]) ifFalse: [^ false].
  pointer := PBAtom _pointerOf: a.
  ^ pointer notNil and: [pointer = (PBAtom _pointerOf: b)].

PBTreeDiff class >> changedKeysFrom: oldRoot to: newRoot
  | out |
  out := OrderedCollection new.
  self _keyedFrom: oldRoot to: newRoot do: [:key :old :new | out addLast: key].
  ^ out asArray.

PBTreeDiff class >> changedEntriesFrom: oldRoot to: newRoot
  | out |
  out := OrderedCollection new.
  self _keyedFrom: oldRoot to: newRoot do: [:key :old :new | out addLast: { key. old. new }].
  ^ out asArray.

PBTreeDiff class >> changedBucketMembersFrom: oldRoot to: newRoot elementOf: aBlock
  | out |
  out := OrderedCollection new.
  self _keyedFrom: oldRoot to: newRoot do: [:hash :oldBucket :newBucket |
    | olds news |
    olds := self _bucketEntries: oldBucket elementOf: aBlock.
    news := self _bucketEntries: newBucket elementOf: aBlock.
    (olds at: 1) do: [:okey |
      | entry other |
      "An entry may be nil (a nil member of a set): absence is PBTokens missing, never nil (P4-27)."
      entry := (olds at: 2) at: okey.
      other := (news at: 2) at: okey ifAbsent: [PBTokens missing].
      (other == PBTokens missing or: [(PBTokens same: (PBTokens of: other) as: (PBTokens of: entry)) not])
        ifTrue: [out addLast: (aBlock value: entry)]].
    (news at: 1) do: [:okey |
      ((olds at: 2) includesKey: okey) ifFalse: [out addLast: (aBlock value: ((news at: 2) at: okey))]]].
  ^ out asArray.

"The entries of a stored bucket by the order key of their member, as rc6's dict comprehension builds
 them: { the order keys, in bucket order. a Dictionary order key -> entry }, a later entry of one order
 key replacing an earlier one in its place (a valid bucket holds each order key once). A keyed lookup,
 so comparing two buckets of m members costs O(m), as rc6's; empty for PBTokens missing. The Dictionary
 belongs to one comparison and is never shared."
PBTreeDiff class >> _bucketEntries: aBucket elementOf: aBlock
  | order map |
  order := OrderedCollection new.
  map := Dictionary new.
  aBucket == PBTokens missing ifTrue: [^ { order. map }].
  (aBucket isKindOf: PBTuple) ifFalse: [
    ^ PBCorruptionError signal: 'PBTreeDiff: a hash collection holds a bucket that is not a tuple: '
      , (PBKeys _preview: aBucket)].
  aBucket asArray do: [:entry |
    | okey |
    okey := PBKeys orderKey: (aBlock value: entry).
    (map includesKey: okey) ifFalse: [order addLast: okey].
    map at: okey put: entry].
  ^ { order. map }.

"The keys inside aRange (a PBKeyRange) whose entry differs between the keyed trees oldRoot and newRoot: present
 in one only, or stored with another token (rc6 range_holds over changed_keys), an Array in key order. The same
 subtree (sameSubtree:as:) answers none at once; otherwise each tree is walked over the range only (PBAvl
 nodeDo:over:fromOrderKey:..., O(log n + k) nodes, k the entries inside the range) and the two key-ordered
 streams are merged by order key. The stored values are compared by token, never loaded (a PBValueBox or a
 members tree by its pointer)."
PBTreeDiff class >> changedKeysIn: aRange from: oldRoot to: newRoot
  | olds news out i j a b c |
  (self sameSubtree: oldRoot as: newRoot) ifTrue: [^ #()].
  olds := self _entriesOf: oldRoot in: aRange.
  news := self _entriesOf: newRoot in: aRange.
  out := OrderedCollection new.
  i := 1. j := 1.
  [i <= olds size or: [j <= news size]] whileTrue: [
    a := i <= olds size ifTrue: [olds at: i] ifFalse: [nil].
    b := j <= news size ifTrue: [news at: j] ifFalse: [nil].
    c := a isNil ifTrue: [1] ifFalse: [b isNil ifTrue: [-1] ifFalse: [(a at: 1) compareWith: (b at: 1)]].
    c < 0 ifTrue: [out addLast: (a at: 2). i := i + 1].
    c > 0 ifTrue: [out addLast: (b at: 2). j := j + 1].
    c = 0 ifTrue: [
      (PBTokens same: (a at: 3) as: (b at: 3)) ifFalse: [out addLast: (b at: 2)].
      i := i + 1. j := j + 1]].
  ^ out asArray.

"{ order key. key. token of the stored value } of every entry of the keyed tree aRoot inside aRange, in key
 order."
PBTreeDiff class >> _entriesOf: aRoot in: aRange
  | out |
  out := OrderedCollection new.
  PBAvl nodeDo: [:node | out addLast: { node orderKey. node key. PBTokens of: node storedValue }]
    over: (aRoot _pbKeyNodeIn: self) fromOrderKey: aRange low inclusive: aRange lowInclusive
    toOrderKey: aRange high inclusive: aRange highInclusive.
  ^ out asArray.

PBTreeDiff class >> changedPositionsFrom: oldRoot to: newRoot stop: anInteger
  | out old new position a b |
  out := OrderedCollection new.
  (self sameSubtree: oldRoot as: newRoot) ifTrue: [^ out asArray].
  old := _PBDiffSide root: oldRoot keyed: false.
  new := _PBDiffSide root: newRoot keyed: false.
  position := 0.
  [position < anInteger and: [old isEmpty not and: [new isEmpty not]]] whileTrue: [
    (old topIsTree and: [new topIsTree])
      ifTrue: [
        a := old top.
        b := new top.
        (self sameSubtree: a as: b)
          ifTrue: [
            old pop.
            new pop.
            position := position + a count]
          ifFalse: [a count >= b count ifTrue: [old expand] ifFalse: [new expand]]]
      ifFalse: [
        old topIsTree
          ifTrue: [old expand]
          ifFalse: [
            new topIsTree
              ifTrue: [new expand]
              ifFalse: [
                a := old pop at: 1.
                b := new pop at: 1.
                (PBTokens same: (PBTokens of: a storedValue) as: (PBTokens of: b storedValue))
                  ifFalse: [out addLast: position].
                position := position + 1]]]].
  ^ out asArray.

"Evaluates aBlock with the key, the old stored value and the new stored value of every key whose entry
 differs between the two keyed trees, in key order (rc6 _keyed_walk): one step of the walk per
 _keyedStep:."
PBTreeDiff class >> _keyedFrom: oldRoot to: newRoot do: aBlock
  | old new |
  old := _PBDiffSide root: oldRoot keyed: true.
  new := _PBDiffSide root: newRoot keyed: true.
  [old isEmpty and: [new isEmpty]] whileFalse: [self _keyedStep: old with: new do: aBlock].

"One step of the keyed walk: skips a pair of the same subtree, expands a subtree, or consumes an entry."
PBTreeDiff class >> _keyedStep: old with: new do: aBlock
  | a b c missing |
  missing := PBTokens missing.
  (old topIsTree and: [new topIsTree]) ifTrue: [
    (self sameSubtree: old top as: new top) ifTrue: [
      old pop.
      new pop.
      ^ self].
    c := old topFirstOrderKey compareWith: new topFirstOrderKey.
    "A subtree that holds a key the other's remainder cannot hold is not shared whole; with the same
     first key, the taller may contain the shorter."
    c < 0 ifTrue: [^ old expand].
    c > 0 ifTrue: [^ new expand].
    old top height >= new top height ifTrue: [^ old expand].
    ^ new expand].
  old topIsTree ifTrue: [
    "A key only the new tree holds, when the old remainder starts later."
    (new isEmpty not and: [(new topEntryNode orderKey compareWith: old topFirstOrderKey) < 0]) ifTrue: [
      b := new pop at: 1.
      ^ aBlock value: b key value: missing value: b storedValue].
    ^ old expand].
  new topIsTree ifTrue: [
    (old isEmpty not and: [(old topEntryNode orderKey compareWith: new topFirstOrderKey) < 0]) ifTrue: [
      a := old pop at: 1.
      ^ aBlock value: a key value: a storedValue value: missing].
    ^ new expand].
  new isEmpty ifTrue: [
    a := old pop at: 1.
    ^ aBlock value: a key value: a storedValue value: missing].
  old isEmpty ifTrue: [
    b := new pop at: 1.
    ^ aBlock value: b key value: missing value: b storedValue].
  c := old topEntryNode orderKey compareWith: new topEntryNode orderKey.
  c < 0 ifTrue: [
    a := old pop at: 1.
    ^ aBlock value: a key value: a storedValue value: missing].
  c > 0 ifTrue: [
    b := new pop at: 1.
    ^ aBlock value: b key value: missing value: b storedValue].
  a := old pop at: 1.
  b := new pop at: 1.
  (PBTokens same: (PBTokens of: a storedValue) as: (PBTokens of: b storedValue)) ifFalse: [
    aBlock value: b key value: a storedValue value: b storedValue].
