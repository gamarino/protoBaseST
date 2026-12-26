"_delta_equivalence_gen.st: the seeded generator of transaction pairs that delta_equivalence.st and its slices
 run (a helper: the runner never runs files whose name starts with _). Phase 4, Tasks 10-16; the pairs, their
 shapes and the reads and writes they draw are described in delta_equivalence.st, whose own 2000 + 600 draws
 this generator draws (decision P4-88; the files and their seeds are pinned in delta_equivalence_floors.sh).
 DeltaSlice runs one slice of pairs over every operation and asserts what every slice holds; the slice's file
 asserts its own floor of delta checks.

  DeltaGen seed: aSeed segments: aSegments width: aWidth cuts: aCuts in: aDirectory
      a generator; aSegments an Array of { kind. count } run in order, kind one of
        #plain      a transaction reads 1 to 4 of reads, then writes one of writes (Task 10 to 14);
        #range      1 to 3 reads of rangeReads, one in four of reads (Task 15);
        #fallback   one range pair per kind in turn that drives the delta validation of a range down its
                    two fallback branches (Task 16): its root replaced by another class or removed (the
                    whole root validated fully) and its index removed (the index groups unknown); the
                    concurrent commit lands after the pre-pass, and the root is restored afterwards;
        #all        1 to 4 reads of allReads (reads, rangeReads and the reads of Task 16: whole-collection
                    reads, an object root, negative list positions, copies), then one write of allWrites
                    (writes and an object root written, a collection copied into another root, nested in an
                    object, wrapped in a cell's tuple: rc6 PERSIST_OPS);
      aWidth the entries of a round of shape (c) (2: rc6's two-entry round); aCuts { a. b }: a pair draws 1
      to 10, shape (a) up to a, (b) up to b, (c) above.
  aGen run
      runs the pairs with the space's verifyDelta on and answers a Dictionary of what they did (see the
      keys at the end of run), the space closed."

Import from: 'protobase'.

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

"The first anInteger keys keysAfter:do: gives, leaving the walk early (Task 15)."
Object subclass: #DeltaRangeReads.
DeltaRangeReads class >> first: anInteger of: aDictionary after: aKey
  | out |
  out := OrderedCollection new.
  aDictionary keysAfter: aKey do: [:k |
    out addLast: k.
    out size = anInteger ifTrue: [^ out asArray]].
  ^ out asArray.

"Commits a transaction from an actor (the group pairs): #clean, #conflict, or { #mismatch. text }."
Object subclass: #DeltaCommitter.
DeltaCommitter >> commit: aTransaction
  ^ [aTransaction commit. #clean]
    on: PBConflictError do: [:e | e return: #conflict]
    on: PBUnexpectedError do: [:e | e return: { #mismatch. e messageText }].

Object subclass: #DeltaGen instanceVariableNames: 'seed segments width cuts base'.

DeltaGen class >> seed: aSeed segments: aSegments width: aWidth cuts: aCuts in: aDirectory
  ^ self basicNew setSeed: aSeed segments: aSegments width: aWidth cuts: aCuts in: aDirectory.

DeltaGen >> setSeed: aSeed segments: aSegments width: aWidth cuts: aCuts in: aDirectory
  seed := aSeed.
  segments := aSegments.
  width := aWidth.
  cuts := aCuts.
  base := aDirectory.

DeltaGen >> run
  | space db rng pick any reads writes mismatches deltas verified conflicts clean t outcome
    keys values modes stale grouped settle record atoms atomic nested value keyed setUnits listUnits
    listed position indexUnits small lookup indexed vectors vexed vecWrites catchUps catchUp caught rangeReads
    rangeUnits rangeConflicts rangeTransactions allReads allWrites extraReads extraWrites theWrites allRanges
    freshIx fallbacks fallbackDeltas pairCount segmentDeltas persisted objects vxValid result |
  space := DeltaSpace storage: (PBFileStorage path: (base / 'pairs') pathString) lockTimeout: 600000.
  db := space newDatabase: 'db'.
  db verifyDelta: true.
  rng := Random seed: seed.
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
    "A base position read (#position) once more, so the list positions keep a margin over their floor (final review)."
    [:x | (listed value: x) ifNotNil: [:l | l _count > 0 ifTrue: [l getAt: (pick value: 0 value: l _count - 1)]]].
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
   their reads from reads; the pairs over every operation (Task 16) draw 1 to 4 reads from allReads."
  modes := [:theReads | | x |
    x := db newTransaction.
    caught := (pick value: 1 value: 6) = 1.
    caught
      ifTrue: [catchUp value: x]
      ifFalse: [
        (theReads == reads or: [theReads == allReads])
          ifTrue: [(pick value: 1 value: 4) timesRepeat: [(any value: theReads) value: x]]
          ifFalse: [(pick value: 1 value: 3) timesRepeat: [(any value: ((pick value: 1 value: 4) = 1 ifTrue: [reads] ifFalse: [theReads])) value: x]].
        (any value: theWrites) value: x].
    (x _readLog preconditions anySatisfy: [:p | #(#element #count) includes: p key kind]) ifTrue: [setUnits := setUnits + 1].
    (x _readLog preconditions anySatisfy: [:p | p key kind = #position]) ifTrue: [listUnits := listUnits + 1].
    (x _readLog preconditions anySatisfy: [:p | #(#indexGroup #indexDefs) includes: p key kind]) ifTrue: [indexUnits := indexUnits + 1].
    (theReads == rangeReads and: [x _readLog ranges notEmpty]) ifTrue: [rangeUnits := rangeUnits + 1].
    (theReads == allReads and: [x _readLog ranges notEmpty]) ifTrue: [allRanges := allRanges + 1].
    x].
  "A concurrent commit of 1 to 3 writes."
  settle := [db newTransactionDo: [:x | (pick value: 1 value: 3) timesRepeat: [(any value: theWrites) value: x]]].
  "--- Task 16: the reads and writes of every operation (#all), and the fallback writes (#fallback) ---"
  "The reads of Task 16: whole-collection reads (a size, the items of a Dictionary, of a CountedSet), an object
   root's attribute, negative list positions, the roots a collection was copied or nested into, the cell a
   collection was wrapped in."
  extraReads := {
    [:x | (x getRootObject: 'd') size].
    [:x | | out | out := OrderedCollection new. (x getRootObject: 'd') keysAndValuesDo: [:k :v | out addLast: k]. out size].
    [:x | (x getRootObject: 'h') ifNotNil: [:h | h size]].
    [:x | (x getRootObject: 's') ifNotNil: [:s | s size]].
    [:x | | cs n | cs := x getRootObject: 'cs'. n := 0.
      ((PBAtom _isAtom: cs) and: [cs class == PBCountedSet]) ifTrue: [cs keysAndValuesDo: [:k :v | n := n + v]]. n].
    [:x | (x getRootObject: 'ob') ifNotNil: [:o | (o isKindOf: PBObject) ifTrue: [o at: (any value: #('a' 'b' 'c'))]]].
    [:x | (listed value: x) ifNotNil: [:l | [l getAt: (pick value: -3 value: -1)] on: PBValidationError do: [:e | e return: nil]]].
    [:x | (x getRootObject: 'cp') ifNotNil: [:v | (PBAtom _isAtom: v) ifTrue: [v size]]].
    [:x | (x getRootObject: 'nest') ifNotNil: [:o | (o at: 'held') ifNotNil: [:v | v size]]].
    [:x | x getMutable: 'wrap'] }.
  allReads := reads , rangeReads , extraReads.
  "The writes of Task 16: an object root set or changed, a collection root persisted elsewhere (rc6 p_copy,
   p_nest, p_wrap): its linked copy, or a version derived from it, written into another root, nested in a new
   object, or held in a cell's tuple (A-7: the whole source root becomes a precondition)."
  extraWrites := {
    [:x | | o | o := x getRootObject: 'ob'.
      persisted := persisted + 1.
      x setRootObject: 'ob' value: ((o isKindOf: PBObject)
        ifTrue: [o with: (any value: #('a' 'b' 'c')) value: (value value)]
        ifFalse: [x newObject: { 'a' -> (value value) }])].
    [:x | persisted := persisted + 1.
      x setRootObject: 'cp' value: ((x getRootObject: (any value: #('d' 's' 'l' 'h'))) ifNil: [0])].
    [:x | persisted := persisted + 1.
      x setRootObject: 'cp' value: ((x getRootObject: 'd') setAt: (keyed value) value: (value value))].
    [:x | (x getRootObject: (any value: #('s' 'd' 'l'))) ifNotNil: [:v | persisted := persisted + 1.
      x setRootObject: 'nest' value: (x newObject: { 'held' -> v })]].
    [:x | (x getRootObject: (any value: #('s' 'cs' 'd'))) ifNotNil: [:v | | w |
      persisted := persisted + 1.
      w := PBTuple withAll: { 'w'. v }.
      (x getMutable: 'wrap') isNil ifTrue: [x newMutable: 'wrap' value: w] ifFalse: [x setMutable: 'wrap' value: w]]] }.
  allWrites := writes , extraWrites.
  "The fallback writes, each { the root. what it does. the write. the restore }: 'd' replaced by a
   HashDictionary or removed, 'ix' replaced by a plain value (the whole root validated fully) or its range
   index 'r' removed (the index groups unknown: changedIndexGroups:index: answers nil)."
  freshIx := [:x | (((keys copyFrom: 1 to: 6) inject: x newDictionary into: [:acc :k | acc setAt: k value: (any value: small)])
    addIndex: (PBEqualityIndex name: 'e' keySpec: PBKeySpec element)) addIndex: (PBRangeIndex name: 'r' keySpec: PBKeySpec element)].
  fallbacks := {
    { 'd'. #replaced. [:x | x setRootObject: 'd' value: (x newHashDictionary setAt: 'k0' value: 1)].
      [:x | x setRootObject: 'd' value: (keys inject: x newDictionary into: [:acc :k | acc setAt: k value: (any value: values)])] }.
    { 'd'. #replaced. [:x | x removeRootObject: 'd'].
      [:x | x setRootObject: 'd' value: (keys inject: x newDictionary into: [:acc :k | acc setAt: k value: (any value: values)])] }.
    { 'ix'. #replaced. [:x | x setRootObject: 'ix' value: 0]. [:x | x setRootObject: 'ix' value: (freshIx value: x)] }.
    { 'ix'. #ungrouped. [:x | x setRootObject: 'ix' value: ((indexed value: x) removeIndex: 'r')].
      [:x | x setRootObject: 'ix' value: ((indexed value: x) addIndex: (PBRangeIndex name: 'r' keySpec: PBKeySpec element))] } }.
  fallbackDeltas := Dictionary new.
  fallbackDeltas at: #replaced put: 0. fallbackDeltas at: #ungrouped put: 0.
  allRanges := 0.
  persisted := 0.
  rangeTransactions := 0.
  mismatches := OrderedCollection new.
  segmentDeltas := OrderedCollection new.
  deltas := 0. verified := 0. conflicts := 0. clean := 0. stale := 0. grouped := 0.
  pairCount := 0.
  segments do: [:segment | | kind before |
    kind := segment first.
    before := deltas.
    1 to: segment last do: [:i | | mode outcomes drawn round |
      pairCount := pairCount + 1.
      kind = #fallback
        ifTrue: [| fb held |
          "A range pair down a fallback branch: t reads ranges of the root the concurrent commit (landing after
           t's pre-pass) replaces, removes, or strips of its range index, then writes; the root is restored."
          fb := fallbacks at: (i - 1) \\ fallbacks size + 1.
          theWrites := writes.
          t := db newTransaction.
          (pick value: 1 value: 3) timesRepeat: [
            (fb first = 'd'
              ifTrue: [rangeReads at: (pick value: 1 value: 3)]
              ifFalse: [rangeReads at: (pick value: 4 value: 5)]) value: t].
          (any value: writes) value: t.
          held := t _readLog ranges anySatisfy: [:r | r root = fb first
            and: [(fb at: 2) == #replaced or: [r index = 'r']]].
          round := { t }.
          space _traceCommits: true.
          space before: [db newTransactionDo: [:x | (fb at: 3) value: x]].
          outcomes := { DeltaCommitter new commit: t }.
          held ifTrue: [
            fallbackDeltas at: (fb at: 2) put: (fallbackDeltas at: (fb at: 2))
              + (space _commitTrace count: [:ev | ev first == #verified and: [(ev at: 2) == t]])].
          rangeTransactions := rangeTransactions + 1]
        ifFalse: [
          drawn := kind = #plain ifTrue: [reads] ifFalse: [kind = #range ifTrue: [rangeReads] ifFalse: [allReads]].
          theWrites := kind = #all ifTrue: [allWrites] ifFalse: [writes].
          mode := pick value: 1 value: 10.
          t := modes value: drawn.
          round := { t }.
          space _traceCommits: true.
          mode <= cuts first ifTrue: [
            "The concurrent commit lands after t's pre-pass: R0 is t's snapshot, R1 is not."
            space before: settle.
            outcomes := { DeltaCommitter new commit: t }].
          (mode > cuts first and: [mode <= cuts last]) ifTrue: [
            "A stale pre-pass: one concurrent commit before t's pre-pass (R0 is not t's snapshot: the pre-pass
             validates and reapplies in the caller), one after it (the round decides by the diff R0 -> R1)."
            stale := stale + 1.
            "A catch-up transaction meets a concurrent write of its root before its pre-pass (R69)."
            caught ifTrue: [db newTransactionDo: [:x | (indexed value: x) ifNotNil: [:v |
              x setRootObject: 'ix' value: (v setAt: (any value: (keys copyFrom: 1 to: 8)) value: (any value: small))]]].
            settle value.
            space before: settle.
            outcomes := { DeltaCommitter new commit: t }].
          mode > cuts last ifTrue: [
            "A round of width entries: t and width - 1 other transactions queued together; each entry after the
             first is decided by the diff of the root the entry before it built."
            grouped := grouped + 1.
            round := { t } , ((2 to: width) collect: [:j | modes value: drawn]) asArray.
            space publisher gate: width.
            outcomes := (round collect: [:x | DeltaCommitter new asActor commit: x]) collect: [:f | f waitWithin: 120000]].
          kind = #range ifTrue: [rangeTransactions := rangeTransactions + outcomes size]].
      outcomes do: [:o |
        o == #clean ifTrue: [clean := clean + 1].
        o == #conflict ifTrue: [conflicts := conflicts + 1. kind = #range ifTrue: [rangeConflicts := rangeConflicts + 1]].
        o isArray ifTrue: [mismatches add: { kind. i. o last }]].
      deltas := deltas + (space _commitTrace count: [:ev | ev first == #delta and: [round anySatisfy: [:x | x == (ev at: 2)]]]).
      verified := verified + (space _commitTrace count: [:ev | ev first == #verified and: [round anySatisfy: [:x | x == (ev at: 2)]]]).
      catchUps := catchUps + (space _commitTrace count: [:ev | ev first == #catchUp]).
      space before: nil.
      space _traceCommits: false.
      kind = #fallback ifTrue: [| fb |
        fb := fallbacks at: (i - 1) \\ fallbacks size + 1.
        db newTransactionDo: [:x | (fb at: 4) value: x]]].
    segmentDeltas addLast: { kind. segment last. deltas - before }].
  vxValid := db newTransactionDo: [:x | | v | v := x getRootObject: 'vx'.
    [(v getIndex: 'x') validate: v elements. (v getIndex: 'h') validate: v elements. true] on: Error do: [:err | err return: err messageText]].
  space close.
  result := Dictionary new.
  result at: #pairs put: pairCount.
  result at: #deltas put: deltas.
  result at: #verified put: verified.
  result at: #stale put: stale.
  result at: #grouped put: grouped.
  result at: #conflicts put: conflicts.
  result at: #clean put: clean.
  result at: #nested put: nested.
  result at: #setUnits put: setUnits.
  result at: #listUnits put: listUnits.
  result at: #indexUnits put: indexUnits.
  result at: #vecWrites put: vecWrites.
  result at: #catchUps put: catchUps.
  result at: #rangeUnits put: rangeUnits.
  result at: #rangeConflicts put: rangeConflicts.
  result at: #rangeTransactions put: rangeTransactions.
  result at: #allRanges put: allRanges.
  result at: #persisted put: persisted.
  result at: #fallbackReplaced put: (fallbackDeltas at: #replaced).
  result at: #fallbackUngrouped put: (fallbackDeltas at: #ungrouped).
  result at: #segmentDeltas put: segmentDeltas asArray.
  result at: #mismatches put: mismatches asArray.
  result at: #vxValid put: vxValid.
  ^ result.

"=== a slice over every operation (delta_equivalence_slice_<n>.st) ============================================"

"One slice: n pairs over every operation (#all) with the seed aSeed, each shape (c) a round of four entries, the
 shapes drawn 3 in 10 (a), 2 in 10 (b), 5 in 10 (c), in aDirectory. Prints the counts, asserts with aCheck
 what every slice holds (no mismatch, every delta validation verified, each shape and outcome reached in the
 proportions of a 2200-pair slice: more than n / 11 stale pre-passes, n * 5 / 22 four-entry rounds, n / 11
 transactions holding a range and as many persisting a collection elsewhere, n / 22 conflicts and clean
 commits), and answers the run's Dictionary. The floor of delta checks is the file's own (one literal per
 file, delta_equivalence_floors.sh)."
Object subclass: #DeltaSlice.
DeltaSlice class >> run: aLabel seed: aSeed pairs: n check: aCheck in: aDirectory
  | r label |
  r := (DeltaGen seed: aSeed segments: { { #all. n } } width: 4 cuts: #(3 5) in: aDirectory) run.
  label := 'slice ' , aLabel printString.
  (label , ', seed ' , aSeed printString , ', pairs ' , (r at: #pairs) printString , ': delta checks ' , (r at: #deltas) printString
    , ', verified ' , (r at: #verified) printString , ', stale pre-passes ' , (r at: #stale) printString
    , ', four-entry rounds ' , (r at: #grouped) printString , ', conflicts ' , (r at: #conflicts) printString
    , ', clean ' , (r at: #clean) printString , ', transactions holding a range ' , (r at: #allRanges) printString
    , ', collections persisted elsewhere or object roots written ' , (r at: #persisted) printString
    , ', mismatches ' , (r at: #mismatches) size printString) displayNl.
  ('delta checks ' , (r at: #deltas) printString) displayNl.
  aCheck that: label , ': delta validation verified against the full one, no mismatch' is: (r at: #mismatches) equals: #().
  aCheck that: label , ': every delta validation was verified' is: (r at: #verified) = (r at: #deltas) equals: true.
  aCheck that: label , ': every shape ran' is: { (r at: #stale) > (n // 11). (r at: #grouped) > (n * 5 // 22) } equals: #(true true).
  aCheck that: label , ': ranges held and collections persisted elsewhere'
    is: { (r at: #allRanges) > (n // 11). (r at: #persisted) > (n // 11) } equals: #(true true).
  aCheck that: label , ': both outcomes' is: { (r at: #conflicts) > (n // 22). (r at: #clean) > (n // 22) } equals: #(true true).
  ^ r.
