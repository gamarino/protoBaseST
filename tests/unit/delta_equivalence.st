"EXPECT: ok 14"
"The delta validation decides as the full validation does (phase 4, Task 10; rc6 _verify_delta, R65): with
 the space's verifyDelta on (PBDatabase >> verifyDelta:), every delta validation is checked against a full
 validation of the same root under the root, and a difference (a conflict against none, or another unit or
 text) fails the commit with PBUnexpectedError. 2000 seeded pairs: a transaction reads (getAt:, has:,
 keyAtPosition:, positionOf: of a Dictionary; getAt:, has: of a HashDictionary; a list's size; a nested
 dictionary's key; has: of a Set, countOf: and has: of a CountedSet (Task 11); getAt: of a list's base,
 negative, own-appended and out-of-range positions (Task 12); scalar roots, cells, the root and cell names) and
 writes at random (setAt:, removeAt: of both dictionaries, appendLast:, add:, remove:, union:, difference: and
 intersection: of a Set, add: and remove: of a CountedSet, setAt:value: of a list's base, negative and
 own-appended positions, extend:, insertAt:value:, removeAt:, appendFirst: and sliceFrom:to: of a list (Task
 12), roots and cells set, added and removed, a collection root replaced by one of another class or a plain
 value, a root removed). Keys mix the forms that are one key (10 and 10.0, 'ab' and
 #ab); values mix 1 and 1.0, short Strings and Symbols, 300-byte Strings (boxed) and nested PBTuples. Each
 pair is one of three shapes: (a) a concurrent commit lands after the transaction's pre-pass and before its
 commit is queued (DeltaSpace before:, rc6 before_lock_step), so R0 is its snapshot and the round decides by
 the diff R0 -> R1; (b) a stale pre-pass: one concurrent commit before the pre-pass (R0 is not the snapshot:
 the pre-pass validates and reapplies in the caller) and one after it; (c) a round of two entries (two
 transactions queued together, DeltaPublisher gate:), the second decided by the diff of the root the first
 built. Checks: no mismatch; every delta validation verified (the space's trace counts both, per pair), and
 more than 1500 of them, more than 200 pairs of each of (b) and (c); more than 200 transactions holding a
 Set's #element or a CountedSet's #count unit, and more than 200 holding a List's #position unit; both
 outcomes occurred; and the
 key-form change of review focus 4: a key read as 10, then removed and set again as 10.0 by a concurrent commit, is no conflict
 when the value is the same and a conflict on the read key when it is not, with the delta and the full
 validation alike (probed on rc6: tests/conformance rows R65; the stored key is 10.0 afterwards).
 Task 13 adds an indexed root 'ix' (a Dictionary with a PBEqualityIndex and a PBRangeIndex on the element
 over small numbers): reads by the planner (== and in lookups, recording #indexGroup and #indexDefs),
 indexNames and getIndex:; writes setAt:value: and removeAt: (reapplied from prepared keys) and, now and
 then, addIndex: or removeIndex: of a third index (the whole root); more than 200 transactions hold an
 #indexGroup or #indexDefs unit.
 Task 14 adds a vector-indexed root 'vx' (a Dictionary with an exact and an hnsw PBVectorIndex on the element,
 values drawn among four vectors and a non-vector), written by setAt:value: and removeAt: (reapplied from the
 vectors the preparation computed), and catch-up transactions: one in six reads nothing but writes an
 addIndex: or removeIndex: of 'q' on 'ix' alone; in a stale pre-pass pair a concurrent write of 'ix' lands
 before its pre-pass, which catches the new index up (the trace's #catchUp); more than 100 transactions write
 'vx' and more than 20 catch-up rounds ran.
 Task 15 adds 600 range pairs after the 2000 (drawn from the same generator, so the 2000 keep their draws):
 each transaction reads one to three key windows and range scans (keysAfter: of 'd', keysAfter:do: of 'd' left
 early, a planner window by limit and offset over 'd', a '<', '>' or between scan of 'ix''s PBRangeIndex), one
 of the reads above now and then, then writes; the concurrent writes change keys inside and outside the
 ranges. More than 400 transactions hold a range, and the delta validation of every range is verified."
Import from: 'protobase'.
Import from: '_check'.

PBPublisher subclass: #DeltaPublisher instanceVariableNames: 'gate'.
DeltaPublisher >> gate: n
  gate := n.
DeltaPublisher >> publishGroup: entries
  (gate notNil and: [(entries count: [:e | e transaction notNil]) < gate]) ifTrue: [
    ^ Array new: entries size withAll: #locked].
  gate := nil.
  ^ super publishGroup: entries.

PBObjectSpace subclass: #DeltaSpace instanceVariableNames: 'pending gatePublisher'.
DeltaSpace >> _newRunner
  gatePublisher := DeltaPublisher space: self.
  ^ PBRoundRunner space: self publisher: gatePublisher.
DeltaSpace >> publisher
  ^ gatePublisher.
DeltaSpace >> before: aBlock
  pending isNil ifTrue: [pending := Atom on: nil].
  pending swap: [:old | aBlock].
DeltaSpace >> _commitEntry: anEntry
  | action |
  (anEntry transaction notNil and: [pending notNil]) ifTrue: [
    action := nil.
    pending swap: [:old | action := old. nil].
    action isNil ifFalse: [action value]].
  ^ super _commitEntry: anEntry.

Object subclass: #Draw.
Draw class >> from: aRandom between: lo and: hi
  ^ lo + (aRandom next * (hi - lo + 1)) truncated.

"Commits a transaction from an actor (the group pairs): #clean, #conflict, or { #mismatch. text }."
"The first anInteger keys keysAfter:do: gives, leaving the walk early (Task 15)."
Object subclass: #DeltaRangeReads.
DeltaRangeReads class >> first: anInteger of: aDictionary after: aKey
  | out |
  out := OrderedCollection new.
  aDictionary keysAfter: aKey do: [:k |
    out addLast: k.
    out size = anInteger ifTrue: [^ out asArray]].
  ^ out asArray.

Object subclass: #DeltaCommitter.
DeltaCommitter >> commit: aTransaction
  ^ [aTransaction commit. #clean]
    on: PBConflictError do: [:e | e return: #conflict]
    on: PBUnexpectedError do: [:e | e return: { #mismatch. e messageText }].

| c base space db rng pick any reads writes pairs mismatches deltas verified conflicts clean t t2 outcome
  focus key keys values modes stale grouped settle record atoms atomic nested value keyed setUnits listUnits
  listed position indexUnits small lookup indexed vectors vexed vecWrites catchUps catchUp caught rangeReads
  rangePairs rangeUnits rangeConflicts |
c := Check new.
base := FileSystem temp / ('pbst-delta-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
space := DeltaSpace storage: (PBFileStorage path: (base / 'pairs') pathString) lockTimeout: 600000.
db := space newDatabase: 'db'.
db verifyDelta: true.
rng := Random seed: 20261223.
pick := [:lo :hi | Draw from: rng between: lo and: hi].
any := [:anArray | anArray at: (pick value: 1 value: anArray size)].
"The key forms (an Integer and the Float of the same value are one key, a String of 6 bytes or less is
 the Symbol of its bytes) and the values: Integers and Floats of one value, short Strings and Symbols, a
 String large enough to be boxed (300 bytes), a nested PBTuple."
keys := { 'k0'. 'k1'. 'k2'. 'k3'. 'k4'. 'k5'. 10. 10.0. 11. 11.0. 'ab'. #ab. 'long-key-1' }.
values := { 0. 1. 1.0. 2. 2.0. 'ab'. #ab. 'xy'. String new: 300 withAll: $x. String new: 300 withAll: $y.
  PBTuple withAll: #(1 2). PBTuple withAll: { 1. 'ab' } }.
"Atoms held inside values, and atoms as keys: two stored atoms, nested in a PBTuple, a PBFrozenList and a
 PBFrozenDict (as a value and inside a key), so the tokens, the diff and the reapplied saves meet references
 at depth."
db newTransactionDo: [:x | x setRootObject: 'a0' value: (x newDictionary setAt: 'z' value: 0).
  x setRootObject: 'a1' value: (x newDictionary setAt: 'z' value: 1)].
atoms := db newTransactionDo: [:x | { x getRootObject: 'a0'. x getRootObject: 'a1' }].
keys := keys , { atoms first. PBTuple withAll: { atoms last. 1 } }.
atomic := OrderedCollection new.
atomic addAll: (keys copyFrom: keys size - 1 to: keys size).
values := values , {
  PBTuple withAll: { atoms first. 1 }. PBTuple withAll: { atoms last. 1 }.
  PBFrozenList withAll: { atoms first }. PBFrozenList withAll: { 2. atoms last }.
  PBFrozenDict withAssociations: { 'a' -> (PBTuple withAll: { atoms first }) }.
  PBFrozenDict withAssociations: { (PBTuple withAll: { atoms last. 2 }) -> 'b' } }.
atomic addAll: (values copyFrom: values size - 5 to: values size).
nested := 0.
setUnits := 0.
listUnits := 0.
indexUnits := 0.
"The indexed root 'ix': its values and lookups draw small numbers (10 and 10.0 are one key)."
small := #(0 1 2 3 4 1.0 2.0).
"The vector-indexed root 'vx': its values are four vectors and a non-vector (filed as invalid)."
vectors := { PBTuple withAll: #(1.0 0.0). PBTuple withAll: #(0.0 1.0). PBTuple withAll: #(1.0 1.0). PBTuple withAll: #(2.0 0.5). 'nv' }.
vexed := [:x | | v | v := x getRootObject: 'vx'. ((PBAtom _isAtom: v) and: [v class == PBDictionary]) ifTrue: [v] ifFalse: [nil]].
vecWrites := 0.
catchUps := 0.
caught := false.
indexed := [:x | | v | v := x getRootObject: 'ix'. ((PBAtom _isAtom: v) and: [v class == PBDictionary]) ifTrue: [v] ifFalse: [nil]].
lookup := [:x :aTerm | (indexed value: x) ifNotNil: [:v |
  (PBPlanner plan: v where: aTerm orderBy: nil limit: nil offset: 0) execute]].
"The list root 'l', or nil when it holds another value; a position of it drawn: a base one mostly, else -1,
 the count (one past the end) or a position past it (a read records #whole, an out-of-range one raises)."
listed := [:x | | l | l := x getRootObject: 'l'. ((PBAtom _isAtom: l) and: [l class == PBList]) ifTrue: [l] ifFalse: [nil]].
position := [:l | | n | n := l _count.
  (n > 0 and: [(pick value: 1 value: 5) > 1]) ifTrue: [pick value: 0 value: n - 1] ifFalse: [any value: { -1. n. n + 1 }]].
db newTransactionDo: [:x | | d h l |
  d := x newDictionary. h := x newHashDictionary. l := x newList.
  keys do: [:k | d := d setAt: k value: (any value: values). h := h setAt: k value: (any value: values)].
  0 to: 4 do: [:i | l := l appendLast: i].
  x setRootObject: 'd' value: d. x setRootObject: 'h' value: h. x setRootObject: 'l' value: l.
  x setRootObject: 'n' value: (x newDictionary setAt: 'inner' value: 1).
  x setRootObject: 'r' value: x newDictionary.
  x setRootObject: 's' value: ((keys copyFrom: 1 to: 6) inject: x newSet into: [:acc :k | acc add: k]).
  x setRootObject: 'cs' value: ((keys copyFrom: 1 to: 6) inject: x newCountedSet into: [:acc :k | acc add: k]).
  x setRootObject: 'ix' value: ((((keys copyFrom: 1 to: 6) inject: x newDictionary into: [:acc :k | acc setAt: k value: (any value: small)])
    addIndex: (PBEqualityIndex name: 'e' keySpec: PBKeySpec element)) addIndex: (PBRangeIndex name: 'r' keySpec: PBKeySpec element)).
  x setRootObject: 'vx' value: ((((keys copyFrom: 1 to: 6) inject: x newDictionary into: [:acc :k | acc setAt: k value: (any value: vectors)])
    addIndex: (PBVectorIndex name: 'x' keySpec: PBKeySpec element dim: 2 metric: 'cosine' backend: 'exact' params: nil))
    addIndex: (PBVectorIndex name: 'h' keySpec: PBKeySpec element dim: 2 metric: 'l2' backend: 'hnsw' params: nil)).
  0 to: 2 do: [:i | x setRootObject: 'o' , i printString value: i. x newMutable: 'c' , i printString value: i]].
"A value and a key drawn; those holding an atom are counted."
value := [| v | v := any value: values. ((atomic detect: [:e | e == v] ifNone: [nil]) notNil) ifTrue: [nested := nested + 1]. v].
keyed := [| k | k := any value: keys. ((atomic detect: [:e | e == k] ifNone: [nil]) notNil) ifTrue: [nested := nested + 1]. k].
"A collection root of a class drawn: a Dictionary, a HashDictionary, a List or a plain value (the root
 replaced by another class)."
record := [:x | | k |
  k := pick value: 1 value: 4.
  k = 1 ifTrue: [x newDictionary setAt: (keyed value) value: (value value)] ifFalse: [
  k = 2 ifTrue: [x newHashDictionary setAt: (keyed value) value: (value value)] ifFalse: [
  k = 3 ifTrue: [x newList appendLast: (value value)] ifFalse: [any value: values]]]].
"A read, drawn."
reads := {
  [:x | (x getRootObject: 'd') getAt: (keyed value) default: nil].
  [:x | (x getRootObject: 'd') has: (keyed value)].
  [:x | | d | d := x getRootObject: 'd'. d size > 2 ifTrue: [d keyAtPosition: (pick value: 0 value: 2)]].
  [:x | | d | d := x getRootObject: 'd'. d size > 0 ifTrue: [d positionOf: (d keyAtPosition: 0)]].
  [:x | (x getRootObject: 'h') ifNotNil: [:h | h getAt: (keyed value) default: nil]].
  [:x | (x getRootObject: 'h') ifNotNil: [:h | h has: (keyed value)]].
  [:x | (x getRootObject: 'l') ifNotNil: [:l | l size]].
  [:x | (listed value: x) ifNotNil: [:l | [l getAt: (position value: l)] on: PBValidationError do: [:e | e return: nil]]].
  [:x | (listed value: x) ifNotNil: [:l | [(l appendLast: (value value)) getAt: l _count] on: PBValidationError do: [:e | e return: nil]]].
  [:x | (x getRootObject: 'n') ifNotNil: [:n | n getAt: 'inner' default: nil]].
  [:x | | r | r := x getRootObject: 'r'. ((PBAtom _isAtom: r) and: [r class == PBDictionary]) ifTrue: [r getAt: (keyed value) default: nil]].
  [:x | x getRootObject: 'o' , (pick value: 0 value: 3) printString].
  [:x | x getMutable: 'c' , (pick value: 0 value: 3) printString].
  [:x | x rootNames].
  [:x | x mutableNames].
  [:x | (x getRootObject: 's') ifNotNil: [:s | s has: (keyed value)]].
  [:x | | cs | cs := x getRootObject: 'cs'. ((PBAtom _isAtom: cs) and: [cs class == PBCountedSet]) ifTrue: [cs countOf: (keyed value)]].
  [:x | | cs | cs := x getRootObject: 'cs'. ((PBAtom _isAtom: cs) and: [cs class == PBCountedSet]) ifTrue: [cs has: (keyed value)]].
  [:x | lookup value: x value: (PBTerm path: nil op: '==' value: (any value: small))].
  [:x | lookup value: x value: (PBTerm path: nil op: 'in' value: { any value: small. any value: small })].
  [:x | lookup value: x value: (PBTerm path: nil op: '>=' value: (any value: small))].
  [:x | (indexed value: x) ifNotNil: [:v | v indexNames]].
  [:x | (indexed value: x) ifNotNil: [:v | v getIndex: 'e']].
  [:x | (vexed value: x) ifNotNil: [:v | v getAt: (any value: (keys copyFrom: 1 to: 8)) default: nil]] }.
"A write, drawn: as the transaction's own write and as the concurrent one; each writes something."
writes := {
  [:x | x setRootObject: 'd' value: ((x getRootObject: 'd') setAt: (keyed value) value: (value value))].
  [:x | | d k | d := x getRootObject: 'd'. k := any value: keys.
    x setRootObject: 'd' value: ((d has: k) ifTrue: [d removeAt: k] ifFalse: [d setAt: k value: (value value)])].
  [:x | x setRootObject: 'h' value: (((x getRootObject: 'h') ifNil: [x newHashDictionary])
    setAt: (keyed value) value: (value value))].
  [:x | | h k | h := (x getRootObject: 'h') ifNil: [x newHashDictionary]. k := any value: keys.
    x setRootObject: 'h' value: ((h has: k) ifTrue: [h removeAt: k] ifFalse: [h setAt: k value: (value value)])].
  [:x | x setRootObject: 'l' value: (((x getRootObject: 'l') ifNil: [x newList]) appendLast: (value value))].
  [:x | (listed value: x) ifNotNil: [:l |
    x setRootObject: 'l' value: ([l setAt: (position value: l) value: (value value)] on: PBValidationError do: [:e | e return: l])]].
  [:x | (listed value: x) ifNotNil: [:l | | v |
    v := ([l getAt: 0] on: PBValidationError do: [:e | e return: nil]).
    x setRootObject: 'l' value: ((l setAt: (l _count > 0 ifTrue: [pick value: 0 value: l _count - 1] ifFalse: [0])
      value: (value value)) extend: { value value. v })]].
  [:x | (listed value: x) ifNotNil: [:l | | own |
    own := (l appendLast: (value value)) extend: { value value }.
    x setRootObject: 'l' value: (own setAt: own _count - 1 value: (value value))]].
  [:x | (listed value: x) ifNotNil: [:l | | k |
    k := pick value: 1 value: 5.
    x setRootObject: 'l' value: (l _count > 30
      ifTrue: [l sliceFrom: 0 to: 12]
      ifFalse: [k = 1 ifTrue: [l insertAt: (pick value: 0 value: l _count) value: (value value)] ifFalse: [
        k = 2 ifTrue: [l _count > 0 ifTrue: [l removeAt: (pick value: 0 value: l _count - 1)] ifFalse: [l appendFirst: 0]] ifFalse: [
        k = 3 ifTrue: [l appendFirst: (value value)] ifFalse: [
        k = 4 ifTrue: [l sliceFrom: 1 to: nil] ifFalse: [l tail: -3]]]]])]].
  [:x | x setRootObject: 'n' value: (((x getRootObject: 'n') ifNil: [x newDictionary]) setAt: 'inner' value: (value value))].
  [:x | x setRootObject: 'r' value: (record value: x)].
  [:x | x setRootObject: 'o' , (pick value: 0 value: 3) printString value: (value value)].
  [:x | | n | n := 'o' , (pick value: 0 value: 3) printString.
    (x getRootObject: n) isNil ifTrue: [x setRootObject: n value: 0] ifFalse: [x removeRootObject: n]].
  [:x | | n | n := 'c' , (pick value: 0 value: 3) printString.
    (x getMutable: n) isNil
      ifTrue: [x newMutable: n value: (value value)]
      ifFalse: [x setMutable: n value: (value value)]].
  [:x | | n | n := 'c' , (pick value: 0 value: 3) printString.
    (x getMutable: n) isNil ifTrue: [x newMutable: n value: 0] ifFalse: [x removeMutable: n]].
  [:x | x setRootObject: 'w' , (pick value: 0 value: 5) printString value: 1].
  [:x | (x getRootObject: 'h') isNil
      ifTrue: [x setRootObject: 'h' value: (x newHashDictionary setAt: 'k1' value: 1)]
      ifFalse: [x removeRootObject: 'h']].
  [:x | x setRootObject: 's' value: (((x getRootObject: 's') ifNil: [x newSet]) add: (keyed value))].
  [:x | x setRootObject: 's' value: (((x getRootObject: 's') ifNil: [x newSet]) remove: (keyed value))].
  [:x | x setRootObject: 's' value: ((((x getRootObject: 's') ifNil: [x newSet]) union: { keyed value })
    difference: { keyed value })].
  [:x | (pick value: 1 value: 4) = 1
    ifTrue: [x setRootObject: 's' value: (x newSet add: (keyed value))]
    ifFalse: [x setRootObject: 's' value: (((x getRootObject: 's') ifNil: [x newSet]) intersection: (keys copyFrom: 1 to: 8))]].
  [:x | | cs | cs := x getRootObject: 'cs'. ((PBAtom _isAtom: cs) and: [cs class == PBCountedSet]) ifFalse: [cs := x newCountedSet].
    x setRootObject: 'cs' value: (cs add: (keyed value))].
  [:x | | cs | cs := x getRootObject: 'cs'. ((PBAtom _isAtom: cs) and: [cs class == PBCountedSet]) ifFalse: [cs := x newCountedSet].
    x setRootObject: 'cs' value: ((cs remove: (keyed value)) remove: (keyed value))].
  [:x | x setRootObject: 'cs' value: ((pick value: 1 value: 3) = 1 ifTrue: [x newSet add: 1] ifFalse: [x newCountedSet add: (keyed value)])].
  [:x | (indexed value: x) ifNotNil: [:v | x setRootObject: 'ix' value: (v setAt: (any value: (keys copyFrom: 1 to: 8)) value: (any value: small))]].
  [:x | (indexed value: x) ifNotNil: [:v | x setRootObject: 'ix' value: (v removeAt: (any value: (keys copyFrom: 1 to: 8)))]].
  [:x | (indexed value: x) ifNotNil: [:v | x setRootObject: 'ix' value: ((pick value: 1 value: 4) = 1
    ifTrue: [(v indexNames includes: 'q')
      ifTrue: [v removeIndex: 'q']
      ifFalse: [v addIndex: (PBEqualityIndex name: 'q' keySpec: PBKeySpec element)]]
    ifFalse: [v setAt: (any value: (keys copyFrom: 1 to: 8)) value: (any value: small)])]].
  [:x | (vexed value: x) ifNotNil: [:v | vecWrites := vecWrites + 1.
    x setRootObject: 'vx' value: (v setAt: (any value: (keys copyFrom: 1 to: 8)) value: (any value: vectors))]].
  [:x | (vexed value: x) ifNotNil: [:v | vecWrites := vecWrites + 1.
    x setRootObject: 'vx' value: (v removeAt: (any value: (keys copyFrom: 1 to: 8)))]] }.
"A catch-up transaction: no read, an addIndex: or removeIndex: of 'q' on 'ix' alone."
catchUp := [:x | (indexed value: x) ifNotNil: [:v | x setRootObject: 'ix' value: ((v _indexes names includes: 'q')
    ifTrue: [v removeIndex: 'q']
    ifFalse: [v addIndex: (PBEqualityIndex name: 'q' keySpec: PBKeySpec element)])]].
"A range read, drawn (Task 15): key windows of 'd' and range scans of 'ix'."
rangeReads := {
  [:x | (x getRootObject: 'd') keysAfter: (any value: (keys copyFrom: 1 to: 12))].
  [:x | DeltaRangeReads first: (pick value: 1 value: 3) of: (x getRootObject: 'd') after: (keyed value)].
  [:x | (PBPlanner plan: (x getRootObject: 'd') where: nil orderBy: nil limit: (pick value: 1 value: 3)
    offset: (pick value: 0 value: 4)) execute asArray].
  [:x | lookup value: x value: (PBTerm path: nil op: (any value: #('<' '<=' '>' '>=')) value: (any value: small))].
  [:x | lookup value: x value: (PBTerm path: nil op: (any value: #('between[]' 'between()'))
    value: { any value: #(0 1 1.0). any value: #(2 2.0 3) })] }.
rangeUnits := 0.
rangeConflicts := 0.
"A transaction drawn: 1 to 4 reads, then one write; the range pairs draw from rangeReads, and one in four of
 their reads from reads."
modes := [:theReads | | x |
  x := db newTransaction.
  caught := (pick value: 1 value: 6) = 1.
  caught
    ifTrue: [catchUp value: x]
    ifFalse: [
      theReads == reads
        ifTrue: [(pick value: 1 value: 4) timesRepeat: [(any value: reads) value: x]]
        ifFalse: [(pick value: 1 value: 3) timesRepeat: [(any value: ((pick value: 1 value: 4) = 1 ifTrue: [reads] ifFalse: [theReads])) value: x]].
      (any value: writes) value: x].
  (x _readLog preconditions anySatisfy: [:p | #(#element #count) includes: p key kind]) ifTrue: [setUnits := setUnits + 1].
  (x _readLog preconditions anySatisfy: [:p | p key kind == #position]) ifTrue: [listUnits := listUnits + 1].
  (x _readLog preconditions anySatisfy: [:p | #(#indexGroup #indexDefs) includes: p key kind]) ifTrue: [indexUnits := indexUnits + 1].
  (theReads == rangeReads and: [x _readLog ranges notEmpty]) ifTrue: [rangeUnits := rangeUnits + 1].
  x].
"A concurrent commit of 1 to 3 writes."
settle := [db newTransactionDo: [:x | (pick value: 1 value: 3) timesRepeat: [(any value: writes) value: x]]].
pairs := 2000.
rangePairs := 600.
mismatches := OrderedCollection new.
deltas := 0. verified := 0. conflicts := 0. clean := 0. stale := 0. grouped := 0.
1 to: pairs + rangePairs do: [:i | | mode outcomes drawn |
  drawn := i <= pairs ifTrue: [reads] ifFalse: [rangeReads].
  mode := pick value: 1 value: 10.
  t := modes value: drawn.
  space _traceCommits: true.
  mode <= 6 ifTrue: [
    "The concurrent commit lands after t's pre-pass: R0 is t's snapshot, R1 is not."
    space before: settle.
    outcomes := { [t commit. #clean] on: PBConflictError do: [:e | e return: #conflict]
      on: PBUnexpectedError do: [:e | e return: { #mismatch. e messageText }] }].
  (mode between: 7 and: 8) ifTrue: [
    "A stale pre-pass: one concurrent commit before t's pre-pass (R0 is not t's snapshot: the pre-pass
     validates and reapplies in the caller), one after it (the round decides by the diff R0 -> R1)."
    stale := stale + 1.
    "A catch-up transaction meets a concurrent write of its root before its pre-pass (R69)."
    caught ifTrue: [db newTransactionDo: [:x | (indexed value: x) ifNotNil: [:v |
      x setRootObject: 'ix' value: (v setAt: (any value: (keys copyFrom: 1 to: 8)) value: (any value: small))]]].
    settle value.
    space before: settle.
    outcomes := { [t commit. #clean] on: PBConflictError do: [:e | e return: #conflict]
      on: PBUnexpectedError do: [:e | e return: { #mismatch. e messageText }] }].
  mode >= 9 ifTrue: [
    "A round of two entries: t and another transaction t2 queued together; the second built is decided by
     the diff of the root the first built."
    grouped := grouped + 1.
    t2 := modes value: drawn.
    space publisher gate: 2.
    outcomes := ({ t. t2 } collect: [:x | DeltaCommitter new asActor commit: x]) collect: [:f | f waitWithin: 120000]].
  outcomes do: [:o |
    o == #clean ifTrue: [clean := clean + 1].
    o == #conflict ifTrue: [conflicts := conflicts + 1. i > pairs ifTrue: [rangeConflicts := rangeConflicts + 1]].
    o isArray ifTrue: [mismatches add: { i. o last }]].
  deltas := deltas + (space _commitTrace count: [:ev | ev first == #delta and: [(ev at: 2) == t or: [(ev at: 2) == t2]]]).
  verified := verified + (space _commitTrace count: [:ev | ev first == #verified and: [(ev at: 2) == t or: [(ev at: 2) == t2]]]).
  catchUps := catchUps + (space _commitTrace count: [:ev | ev first == #catchUp]).
  space before: nil.
  space _traceCommits: false].
('pairs ' , pairs printString , ': delta validations ' , deltas printString , ', verified ' , verified printString
  , ', stale pre-passes ' , stale printString , ', two-entry rounds ' , grouped printString , ', conflicts '
  , conflicts printString , ', clean ' , clean printString , ', atoms drawn inside values or keys ' , nested printString
  , ', transactions holding a set or counted set unit ' , setUnits printString
  , ', transactions holding a list position unit ' , listUnits printString
  , ', transactions holding an index unit ' , indexUnits printString
  , ', transactions writing the vector-indexed root ' , vecWrites printString
  , ', catch-up rounds ' , catchUps printString
  , ', range pairs ' , rangePairs printString , ', range-pair transactions holding a range ' , rangeUnits printString
  , ', range-pair conflicts ' , rangeConflicts printString
  , ', mismatches ' , mismatches size printString) displayNl.
c that: '2000 seeded pairs and 600 range pairs, delta validation verified against the full one: no mismatch'
  is: mismatches asArray equals: #().
c that: 'every delta validation was verified, and the pairs reached the delta path'
  is: { verified = deltas. deltas > 1500. stale > 200. grouped > 200. nested > 500 } equals: #(true true true true true).
c that: 'the pairs read the units of a set and a counted set (#element, #count): more than 200 transactions'
  is: setUnits > 200 equals: true.
c that: 'the pairs read and write the positions of a list (#position): more than 200 transactions'
  is: listUnits > 200 equals: true.
c that: 'the pairs read the index definitions and groups of an indexed root (#indexDefs, #indexGroup): more than 200 transactions'
  is: indexUnits > 200 equals: true.
c that: 'the pairs write the vector-indexed root (more than 100 transactions) and catch indexes up (more than 20 rounds)'
  is: { vecWrites > 100. catchUps > 20 } equals: #(true true).
c that: 'the vector-indexed root validates against its elements'
  is: (db newTransactionDo: [:x | | v | v := x getRootObject: 'vx'.
    [(v getIndex: 'x') validate: v elements. (v getIndex: 'h') validate: v elements. true] on: Error do: [:err | err return: err messageText]])
  equals: true.
c that: 'the range pairs read key windows and range scans (a range): more than 400 transactions, both outcomes'
  is: { rangeUnits > 400. rangeConflicts > 50. rangeConflicts < (rangePairs * 3 // 2 - 50) } equals: #(true true true).
c that: 'the pairs reach both outcomes'
  is: { conflicts > 100. clean > 100 } equals: #(true true).
space close.

"Review focus 4: { the case. where the concurrent commit lands } -> outcome (nil: no conflict), and the
 key stored afterwards; mirrors the rc6 probe (same value, another value, a has: read; before the
 pre-pass: the full validation; between pre-pass and queue: the delta one)."
focus := [:case :stage | | s d0 r out after |
  s := DeltaSpace storage: (PBFileStorage path: (base / (case , stage)) pathString) lockTimeout: 600000.
  d0 := s newDatabase: 'db'.
  d0 verifyDelta: true.
  d0 newTransactionDo: [:x | x setRootObject: 'd' value: ((x newDictionary setAt: 10 value: 'v') setAt: 11 value: 'w')].
  t := d0 newTransaction.
  r := case = 'has' ifTrue: [(t getRootObject: 'd') has: 10] ifFalse: [(t getRootObject: 'd') getAt: 10].
  t setRootObject: 'x' value: 1.
  key := [d0 newTransactionDo: [:x |
    x setRootObject: 'd' value: (((x getRootObject: 'd') removeAt: 10) setAt: 10.0 value: (case = 'value' ifTrue: ['other'] ifFalse: ['v']))]].
  stage = 'full' ifTrue: [key value] ifFalse: [s before: key].
  s _traceCommits: true.
  out := [t commit. nil] on: PBConflictError do: [:e | e return: e unit].
  after := OrderedCollection new.
  d0 newTransactionDo: [:x | (x getRootObject: 'd') keysAndValuesDo: [:k :v | after add: { k class == Float. v }]].
  verified := s _commitTrace count: [:ev | ev first == #verified].
  s close.
  { r. out. after asArray. verified }].
c that: 'focus 4: the same value under 10.0 is no conflict (full validation)' is: (focus value: 'same' value: 'full')
  equals: { 'v'. nil. #(#(true 'v') #(false 'w')). 0 }.
c that: 'focus 4: the same value under 10.0 is no conflict (delta validation, verified)' is: (focus value: 'same' value: 'delta')
  equals: { 'v'. nil. #(#(true 'v') #(false 'w')). 1 }.
c that: 'focus 4: another value under 10.0 conflicts on the read key (full validation)' is: (focus value: 'value' value: 'full')
  equals: { 'v'. PBUnit kind: #key root: 'd' key: 10 index: nil. #(#(true 'other') #(false 'w')). 0 }.
c that: 'focus 4: another value under 10.0 conflicts on the read key (delta validation, verified)' is: (focus value: 'value' value: 'delta')
  equals: { 'v'. PBUnit kind: #key root: 'd' key: 10 index: nil. #(#(true 'other') #(false 'w')). 1 }.
c that: 'focus 4: a has: read is no conflict (full and delta)'
  is: { (focus value: 'has' value: 'full') copyFrom: 1 to: 2. (focus value: 'has' value: 'delta') copyFrom: 1 to: 2 }
  equals: #(#(true nil) #(true nil)).
c report displayNl.
