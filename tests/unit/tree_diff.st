"EXPECT: ok 31"
"The structural diff of persistent AVL trees (phase 4, Task 7; proto_db v2.0.0rc6
 proto_db/collections/diff.py :48-228; rc6 spec R65; Review Focus 2; decision P4-27). Ported from
 rc6 tests/unit/test_tree_diff.py (its 5 functions; test_changed_units_cover_every_changed_token since
 Task 12, for Dictionary, HashDictionary, Set, CountedSet and List: its RepeatedKeysDictionary case needs a
 multimap written, which protoBaseST keeps read only, P4-10).

 - PBTreeDiff sameSubtree: a as: b is true only for the same object, or two saved atoms with equal
   storage pointers: a stub is compared by its pointer, never loaded; two unsaved nodes equal by
   value are not the same subtree.
 - changedKeysFrom:to: answers, in key order, the keys present in one keyed tree only, or whose
   stored value differs by token (PBTokens): a PBValueBox by its pointer, so an equal large value
   put again is a change, and 1 against 1.0 is a change. Pairs of identical subtrees are skipped
   unloaded; subtrees equal by value but not the same subtree are walked.
 - changedEntriesFrom:to: answers { key. old stored value. new stored value }, with PBTokens missing
   (never #absent, which a String 'absent' equals) for the side that lacks the key.
 - changedPositionsFrom:to:stop: answers the positions below stop whose stored item differs.
 - changedBucketMembersFrom:to:elementOf: answers the members of a hash collection whose entry
   differs: an added or removed member, a changed count, an exact-form change (7 and 7.0).
 - changedUnitsTo:root: of every collection class names every unit whose token (_unitToken:key:)
   differs between a saved version and an edited one, and #whole only for a List that got shorter (rc6
   test_changed_units_cover_every_changed_token: 40 trials per class, drawn from protoST's Random seed 7,
   not Python's).
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function; every other
 check is a Review Focus 2 case. The random checks compare the diff with a full comparison of the
 two trees, key by key (rc6's _expected_changed)."
Import from: 'random'.
Import from: 'protobase'.
Import from: '_check'.

"A file storage that records the pointer of every atom it loads, cached or not (rc6's
 CountingStorage)."
PBFileStorage subclass: #CountingFileStorage instanceVariableNames: 'reads'.
CountingFileStorage >> reads
  reads isNil ifTrue: [reads := OrderedCollection new].
  ^ reads.
CountingFileStorage >> reset
  reads := OrderedCollection new.
CountingFileStorage >> _pbLoad: aPointer into: anAtom within: aChain
  self reads addLast: aPointer.
  ^ super _pbLoad: aPointer into: anAtom within: aChain.

"A set whose every element is filed in one bucket: a changed member is found inside a bucket."
PBSet subclass: #OneBucketSet.
OneBucketSet class >> typeName
  ^ 'acme.treediff.OneBucketSet'.
OneBucketSet >> _bucketHash: aCanonical
  ^ 0.

"An Integer in lo..hi from the high bits of aRandom (as AvlOps between:and:)."
Object subclass: #Draw.
Draw class >> from: aRandom between: lo and: hi
  ^ lo + (aRandom next * (hi - lo + 1)) truncated.

| c base n storages storage keyed pos ptr a b p q old new oldPtr newPtr rng failures keysOf
  stored expected got root newRoot model newModel items newItems trial put tree1 tree2 big
  entries set1 set2 counted1 counted2 members d1 d2 changed loads cases |
c := Check new.
PBTypeRegistry register: OneBucketSet.
base := FileSystem temp / ('pbst-tree-diff-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
base ensureCreateDirectory.
n := 0.
storages := OrderedCollection new.
"A new counting storage in a fresh directory, without an atom cache."
storage := [
  n := n + 1.
  storages addLast: (CountingFileStorage path: (base / ('s' , n printString)) pathString atomCacheEntries: 0).
  storages last].
"The keyed tree of the pairs anArray, built by puts."
keyed := [:anArray | | r |
  r := nil.
  anArray do: [:pair | r := (PBAvl keyPut: r key: (pair at: 1) value: (pair at: 2) nodeClass: PBKeyNode) at: 1].
  r].
"The changed keys as an Array, for the checks."
keysOf := [:x :y | (PBTreeDiff changedKeysFrom: x to: y) asArray].
"The stored value of aKey in aRoot, or PBTokens missing."
stored := [:aRoot :aKey | | node |
  node := PBAvl keyAt: aRoot key: aKey.
  node isNil ifTrue: [PBTokens missing] ifFalse: [node storedValue]].

"--- rc6 test_diff_equal_trees_yields_nothing_without_loading ---"
a := storage value.
oldPtr := a save: (keyed value: ((0 to: 499) collect: [:k | { k. 'v' , k printString }])).
ptr := a save: (PBAvl posFromArray: (0 to: 499) asArray).
a flushSegment.
a reset.
p := PBKeyNode unloadedAt: oldPtr storage: a.
q := PBKeyNode unloadedAt: oldPtr storage: a.
c that: 'rc6 test_diff_equal_trees_yields_nothing_without_loading' is: {
    p == q. (keysOf value: p value: q). (PBTreeDiff changedPositionsFrom: (PBPosNode unloadedAt: ptr storage: a)
      to: (PBPosNode unloadedAt: ptr storage: a) stop: 500) asArray. a reads size }
  equals: { false. #(). #(). 0 }.
c that: 'two stubs of one pointer are the same subtree, unloaded' is: {
    PBTreeDiff sameSubtree: p as: q. p isLoaded. q isLoaded } equals: { true. false. false }.

"--- rc6 test_diff_of_one_change_loads_only_the_changed_paths ---"
a := storage value.
old := keyed value: ((0 to: 4095) collect: [:k | { k. k }]).
oldPtr := a save: old.
newPtr := a save: ((PBAvl keyPut: old key: 1234 value: -1 nodeClass: PBKeyNode) at: 1).
a flushSegment.
a reset.
got := keysOf value: (PBKeyNode unloadedAt: oldPtr storage: a) value: (PBKeyNode unloadedAt: newPtr storage: a).
loads := a reads asSet size.
c that: 'rc6 test_diff_of_one_change_loads_only_the_changed_paths' is: { got. loads <= (4 * 2 * 14) }
  equals: { #(1234). true }.

"--- rc6 test_diff_yields_exactly_changed_keys ---"
"rc6's _expected_changed: the keys of either model whose stored values (PBTokens missing when
 absent) differ by token, by a full comparison."
expected := [:m1 :m2 :r1 :r2 | | out |
  out := OrderedCollection new.
  0 to: 399 do: [:k |
    ((m1 at: k + 1) notNil or: [(m2 at: k + 1) notNil]) ifTrue: [
      (PBTokens same: (PBTokens of: (stored value: r1 value: k)) as: (PBTokens of: (stored value: r2 value: k)))
        ifFalse: [out addLast: k]]].
  out asArray].
rng := Random seed: 7.
failures := OrderedCollection new.
a := storage value.
0 to: 59 do: [:t |
  | v op prior |
  model := Array new: 400.
  root := nil.
  (Draw from: rng between: 0 and: 299) timesRepeat: [
    | k |
    k := Draw from: rng between: 0 and: 399.
    v := (Draw from: rng between: 0 and: 1) = 0
      ifTrue: [Draw from: rng between: 0 and: 49]
      ifFalse: [String new: ((Draw from: rng between: 0 and: 1) = 0 ifTrue: [1] ifFalse: [300]) withAll: $x].
    root := (PBAvl keyPut: root key: k value: v nodeClass: PBKeyNode) at: 1.
    model at: k + 1 put: v].
  "A saved, lazily loaded old tree: pointer skips."
  (t odd and: [root notNil]) ifTrue: [
    ptr := a save: root.
    a flushSegment.
    root := PBKeyNode unloadedAt: ptr storage: a].
  newRoot := root.
  newModel := model copy.
  (Draw from: rng between: 0 and: 39) timesRepeat: [
    | k |
    k := Draw from: rng between: 0 and: 399.
    op := rng next.
    op < 0.4
      ifTrue: [
        newRoot := (PBAvl keyRemove: newRoot key: k) at: 1.
        newModel at: k + 1 put: nil]
      ifFalse: [
        "The same value again, an exact-form change (1 against 1.0) or a new value."
        prior := newModel at: k + 1.
        v := (prior notNil and: [op < 0.6])
          ifTrue: [prior]
          ifFalse: [(prior notNil and: [prior isInteger and: [op < 0.7]])
            ifTrue: [prior asFloat]
            ifFalse: [Draw from: rng between: 0 and: 49]].
        newRoot := (PBAvl keyPut: newRoot key: k value: v nodeClass: PBKeyNode) at: 1.
        newModel at: k + 1 put: v]].
  got := keysOf value: root value: newRoot.
  got = (expected value: model value: newModel value: root value: newRoot) ifFalse: [failures addLast: t].
  (keysOf value: newRoot value: root) = got ifFalse: [failures addLast: t negated]].
c that: 'rc6 test_diff_yields_exactly_changed_keys' is: failures asArray equals: #().

"--- rc6 test_diff_yields_exactly_changed_positions ---"
rng := Random seed: 7.
failures := OrderedCollection new.
0 to: 59 do: [:t |
  | out |
  items := ((1 to: (Draw from: rng between: 1 and: 299)) collect: [:i | Draw from: rng between: 0 and: 19]) asArray.
  root := PBAvl posFromArray: items.
  newRoot := root.
  newItems := items copy asOrderedCollection.
  (Draw from: rng between: 0 and: 19) timesRepeat: [
    | i v |
    rng next < 0.5
      ifTrue: [
        i := Draw from: rng between: 0 and: newItems size - 1.
        v := (Draw from: rng between: 0 and: 1) = 0 ifTrue: [newItems at: i + 1] ifFalse: [Draw from: rng between: 0 and: 19].
        newRoot := PBAvl posSet: newRoot at: i value: v.
        newItems at: i + 1 put: v]
      ifFalse: [
        v := Draw from: rng between: 0 and: 19.
        newRoot := PBAvl posInsert: newRoot at: newItems size value: v.
        newItems addLast: v]].
  out := OrderedCollection new.
  0 to: items size - 1 do: [:i |
    (PBTokens same: (PBTokens of: (items at: i + 1)) as: (PBTokens of: (newItems at: i + 1))) ifFalse: [out addLast: i]].
  (PBTreeDiff changedPositionsFrom: root to: newRoot stop: items size) asArray = out asArray
    ifFalse: [failures addLast: t]].
c that: 'rc6 test_diff_yields_exactly_changed_positions' is: failures asArray equals: #().

"--- Review Focus 2: shared subtrees by pointer only, equal-by-value subtrees walked ---"
tree1 := keyed value: ((0 to: 63) collect: [:k | { k. k * 2 }]).
tree2 := keyed value: ((0 to: 63) collect: [:k | { k. k * 2 }]).
c that: 'two unsaved trees equal by value are not the same subtree' is: (PBTreeDiff sameSubtree: tree1 as: tree2) equals: false.
c that: 'a tree is the same subtree as itself, nil as nil' is: { PBTreeDiff sameSubtree: tree1 as: tree1. PBTreeDiff sameSubtree: nil as: nil.
    PBTreeDiff sameSubtree: tree1 as: nil } equals: { true. true. false }.
c that: 'two trees equal by value, no shared node, plain values: walked, no change' is: (keysOf value: tree1 value: tree2) equals: #().
"Saved apart, their large values are boxes of other pointers: every key changes."
a := storage value.
big := [:k | String new: 300 withAll: (Character value: 97 + (k \\ 26))].
oldPtr := a save: (keyed value: ((0 to: 63) collect: [:k | { k. big value: k }])).
newPtr := a save: (keyed value: ((0 to: 63) collect: [:k | { k. big value: k }])).
a flushSegment.
a reset.
got := keysOf value: (PBKeyNode unloadedAt: oldPtr storage: a) value: (PBKeyNode unloadedAt: newPtr storage: a).
c that: 'two saved trees equal by value with no shared node give every key' is: got equals: (0 to: 63) asArray.
c that: 'and every node of both is loaded (walked, never skipped by value)' is: (a reads asSet size >= 128) equals: true.
"Saved apart with plain values: the trees are walked and give nothing."
oldPtr := a save: (keyed value: ((0 to: 63) collect: [:k | { k. k }])).
newPtr := a save: (keyed value: ((0 to: 63) collect: [:k | { k. k }])).
a flushSegment.
a reset.
got := keysOf value: (PBKeyNode unloadedAt: oldPtr storage: a) value: (PBKeyNode unloadedAt: newPtr storage: a).
c that: 'two saved trees equal by plain value give nothing, after a full walk' is: { got. a reads asSet size } equals: { #(). 128 }.

"A tree and its path-copied successor give exactly the changed keys."
old := keyed value: ((0 to: 199) collect: [:k | { k. k }]).
new := (PBAvl keyPut: old key: 17 value: 'seventeen' nodeClass: PBKeyNode) at: 1.
new := (PBAvl keyRemove: new key: 90) at: 1.
new := (PBAvl keyPut: new key: 250 value: 0 nodeClass: PBKeyNode) at: 1.
new := (PBAvl keyPut: new key: 120 value: 120 nodeClass: PBKeyNode) at: 1.
new := (PBAvl keyPut: new key: 121 value: 121.0 nodeClass: PBKeyNode) at: 1.
c that: 'a path-copied successor gives exactly the changed keys' is: (keysOf value: old value: new) equals: #(17 90 121 250).
c that: 'in both directions' is: (keysOf value: new value: old) equals: #(17 90 121 250).
a := storage value.
oldPtr := a save: old.
newPtr := a save: new.
a flushSegment.
c that: 'the same, saved and loaded lazily' is: (keysOf value: (PBKeyNode unloadedAt: oldPtr storage: a)
    value: (PBKeyNode unloadedAt: newPtr storage: a)) equals: #(17 90 121 250).
c that: 'a saved old tree against its unsaved successor' is: (keysOf value: (PBKeyNode unloadedAt: oldPtr storage: a)
    value: ((PBAvl keyPut: (PBKeyNode unloadedAt: oldPtr storage: a) key: 5 value: 6 nodeClass: PBKeyNode) at: 1)) equals: #(5).

"A PBValueBox change: an equal large value put again is a new box."
old := keyed value: { { 1. big value: 1 }. { 2. big value: 2 }. { 3. 3 } }.
new := (PBAvl keyPut: old key: 2 value: (big value: 2) nodeClass: PBKeyNode) at: 1.
a := storage value.
oldPtr := a save: old.
c that: 'a saved box against a new box of an equal value is a change' is: (keysOf value: (PBKeyNode unloadedAt: oldPtr storage: a)
    value: ((PBAvl keyPut: (PBKeyNode unloadedAt: oldPtr storage: a) key: 2 value: (big value: 2) nodeClass: PBKeyNode) at: 1))
  equals: #(2).
newPtr := a save: new.
a flushSegment.
c that: 'two saved boxes of an equal value are a change; a kept box is not' is: (keysOf value: (PBKeyNode unloadedAt: oldPtr storage: a)
    value: (PBKeyNode unloadedAt: newPtr storage: a)) equals: #(2).

"The empty tree."
tree1 := keyed value: { { 'a'. 1 }. { 'b'. 2 } }.
c that: 'the empty tree against the empty tree' is: { keysOf value: nil value: nil.
    (PBTreeDiff changedEntriesFrom: nil to: nil) asArray. (PBTreeDiff changedPositionsFrom: nil to: nil stop: 0) asArray }
  equals: { #(). #(). #() }.
c that: 'the empty tree against a tree gives every key, both ways' is: { keysOf value: nil value: tree1. keysOf value: tree1 value: nil }
  equals: { #('a' 'b'). #('a' 'b') }.

"Entries, and the absent side: PBTokens missing, never #absent ('absent' = #absent in protoST)."
tree1 := keyed value: { { 1. 'absent' }. { 2. 'absent' }. { 3. #absent } }.
tree2 := keyed value: { { 1. 'absent' }. { 3. #absent }. { 4. 'absent' } }.
entries := (PBTreeDiff changedEntriesFrom: tree1 to: tree2) asArray.
c that: 'the entries of two trees whose values are ''absent''' is: (entries collect: [:e |
    { e at: 1. (e at: 2) == PBTokens missing. (e at: 2) == PBTokens missing ifTrue: [nil] ifFalse: [e at: 2].
      (e at: 3) == PBTokens missing. (e at: 3) == PBTokens missing ifTrue: [nil] ifFalse: [e at: 3] }]) asArray
  equals: { { 2. false. 'absent'. true. nil }. { 4. true. nil. false. 'absent' } }.
entries := (PBTreeDiff changedEntriesFrom: (keyed value: { { 1. 1 } }) to: (keyed value: { { 1. 1.0 } })) asArray.
c that: 'an exact-form change of a value is an entry with both stored values' is: (entries collect: [:e |
    { e at: 1. (e at: 2) isFloat. (e at: 3) isFloat }]) asArray equals: { { 1. false. true } }.

"Buckets: a changed member inside a bucket, a changed count, an exact-form change."
set1 := (((OneBucketSet new add: 1) add: 2) add: 3).
set2 := (set1 add: 4) remove: 2.
members := [:x :y :block | (PBTreeDiff changedBucketMembersFrom: (x stateAt: 'root') to: (y stateAt: 'root') elementOf: block) asArray].
c that: 'one bucket: the added and the removed member only' is: ((members value: set1 value: set2 value: [:e | e]) asSortedCollection: [:x :y | x <= y]) asArray
  equals: #(2 4).
"A nil member, unchanged in a changed bucket, is no change (nil is a storable value, never the absent mark)."
set2 := (((OneBucketSet new add: nil) add: 1) add: 2) remove: 2.
c that: 'one bucket: an unchanged nil member is not a changed member' is:
  (members value: (((OneBucketSet new add: nil) add: 1) add: 2) value: set2 value: [:e | e]) equals: #(2).
d1 := (PBHashDictionary new setAt: 'k' value: nil) setAt: 'j' value: nil.
c that: 'a HashDictionary entry whose value stays nil is not a changed member' is:
  (members value: d1 value: (d1 setAt: 'j' value: 1) value: [:e | e at: 1]) equals: #('j').
set2 := (set1 remove: 3) add: 3.0.
changed := members value: set1 value: set2 value: [:e | e].
c that: 'an exact-form change of a member (3 then 3.0) is a changed member, the old exact form 3' is:
  (changed collect: [:e | PBTokens same: (PBTokens of: e) as: (PBTokens of: 3)]) asArray equals: { true }.
counted1 := ((PBCountedSet new add: 'x') add: 'y') add: 'y'.
counted2 := counted1 add: 'x'.
c that: 'a changed count is a changed member' is: (members value: counted1 value: counted2 value: [:e | e at: 1]) equals: #('x').
c that: 'no change, no member' is: (members value: counted1 value: counted1 value: [:e | e at: 1]) equals: #().
d1 := (PBHashDictionary new setAt: 'k' value: 1) setAt: 'j' value: 2.
d2 := d1 setAt: 'k' value: 1.0.
c that: 'a HashDictionary value change is a changed member' is: (members value: d1 value: d2 value: [:e | e at: 1]) equals: #('k').

"Positions: an exact-form change and a kept item."
old := PBAvl posFromArray: #(1 2 3 4).
new := PBAvl posSet: (PBAvl posSet: old at: 1 value: 2.0) at: 3 value: 4.
c that: 'positions: an exact-form change is a change, an equal value put again is not' is:
  (PBTreeDiff changedPositionsFrom: old to: new stop: 4) asArray equals: #(1).
new := PBAvl posInsert: old at: 4 value: 9.
c that: 'positions: an append changes nothing below stop' is: (PBTreeDiff changedPositionsFrom: old to: new stop: 4) asArray equals: #().

"--- rc6 test_changed_units_cover_every_changed_token ---"
"{ label. class. unit kind. build: rng -> collection. edit: rng, collection -> collection. units of: collection
 -> its unit keys } (rc6 CASES, its RepeatedKeysDictionary case left out: P4-10)."
cases := {
  { 'Dictionary'. PBDictionary. #key.
    [:r :cls | | d | d := cls new.
      (Draw from: r between: 0 and: 119) timesRepeat: [ | k v |
        k := Draw from: r between: 0 and: 149.
        v := { Draw from: r between: 0 and: 4. 1.0. 's' } at: (Draw from: r between: 1 and: 3).
        d := d setAt: k value: v].
      d].
    [:r :d0 | | d | d := d0.
      (Draw from: r between: 0 and: 14) timesRepeat: [ | k v |
        k := Draw from: r between: 0 and: 149.
        (r next < 0.3 and: [d has: k])
          ifTrue: [d := d removeAt: k]
          ifFalse: [
            v := { Draw from: r between: 0 and: 4. 1.0 } at: (Draw from: r between: 1 and: 2).
            d := d setAt: k value: v]].
      d].
    [:x | x keys] }.
  { 'HashDictionary'. PBHashDictionary. #key. nil. nil. [:x | x keys] }.
  { 'Set'. PBSet. #element.
    [:r :cls | | s | s := cls new.
      (Draw from: r between: 0 and: 119) timesRepeat: [
        s := s add: ({ Draw from: r between: 0 and: 149. 7.0 } at: (Draw from: r between: 1 and: 2))].
      s].
    [:r :s0 | | s | s := s0.
      (Draw from: r between: 0 and: 14) timesRepeat: [ | el |
        el := { Draw from: r between: 0 and: 149. 7. 7.0 } at: (Draw from: r between: 1 and: 3).
        s := r next < 0.4 ifTrue: [s remove: el] ifFalse: [s add: el]].
      s].
    [:x | x elements] }.
  { 'CountedSet'. PBCountedSet. #count. nil. nil. [:x | x elements] }.
  { 'List'. PBList. #position.
    [:r :cls | cls new extend: ((1 to: (Draw from: r between: 1 and: 119)) collect: [:i | Draw from: r between: 0 and: 8]) asArray].
    [:r :l0 | | l | l := l0.
      (Draw from: r between: 0 and: 9) timesRepeat: [
        l := r next < 0.5
          ifTrue: [l setAt: (Draw from: r between: 0 and: l count - 1) value: (Draw from: r between: 0 and: 8)]
          ifFalse: [l appendLast: (Draw from: r between: 0 and: 8)]].
      r next < 0.1 ifTrue: [l := l removeAt: 0].
      l].
    [:x | (0 to: x count - 1) asArray] } }.
"The HashDictionary and CountedSet cases use the Dictionary's and the Set's builders (rc6 CASES)."
cases at: 2 put: { 'HashDictionary'. PBHashDictionary. #key. (cases at: 1) at: 4. (cases at: 1) at: 5. [:x | x keys] }.
cases at: 4 put: { 'CountedSet'. PBCountedSet. #count. (cases at: 3) at: 4. (cases at: 3) at: 5. [:x | x elements] }.
failures := OrderedCollection new.
cases do: [:case | | kind cls unitsOf wholes |
  cls := case at: 2.
  kind := case at: 3.
  unitsOf := case at: 6.
  rng := Random seed: 7.
  a := storage value.
  wholes := 0.
  0 to: 39 do: [:t | | units named oldCount |
    ptr := a save: ((case at: 4) value: rng value: cls).
    a flushSegment.
    old := cls unloadedAt: ptr storage: a.
    new := (case at: 5) value: rng value: old.
    a save: new.
    a flushSegment.
    units := old changedUnitsTo: new root: 'r'.
    oldCount := old count.
    (units anySatisfy: [:u | u kind == #whole])
      ifTrue: [
        wholes := wholes + 1.
        (cls == PBList and: [new count < oldCount]) ifFalse: [failures addLast: { case first. t. 'a #whole unit' }]]
      ifFalse: [
        (units allSatisfy: [:u | u kind == kind and: [u root = 'r']]) ifFalse: [failures addLast: { case first. t. 'a unit of another kind' }].
        named := Set new.
        units do: [:u | named add: (PBKeys orderKey: u key)].
        ((unitsOf value: old) , (unitsOf value: new)) do: [:k |
          (cls == PBList and: [k >= oldCount]) ifFalse: [
            ((PBTokens same: (old _unitToken: kind key: k) as: (new _unitToken: kind key: k))
                or: [named includes: (PBKeys orderKey: k)])
              ifFalse: [failures addLast: { case first. t. k }]]]]].
  "A trial whose List lost its first item answers #whole (rc6: about one trial in ten)."
  (cls == PBList and: [wholes = 0]) ifTrue: [failures addLast: { case first. 'no shorter list drawn' }]].
c that: 'rc6 test_changed_units_cover_every_changed_token' is: failures asArray equals: #().

storages do: [:each | each close].
c report displayNl
] ensure: [base deleteAll].
