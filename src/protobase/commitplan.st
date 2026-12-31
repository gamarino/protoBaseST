"-- commitplan.st: the pre-pass candidate, the delta plan and the root-held scope --

The data of the commit protocol of proto_db's precondition model (proto_db v2.0.0rc6 transactions.py
_DeltaPlan :287, _Candidate :346, _delta_check :4942, _delta_check_collection :5003, _verify_delta :5045;
collections/base.py changed_units :734; rc6 spec section 8, R31-R36, R64, R65, A-6; plan phase 4, Task 10).
A commit runs in its caller's actor: close, preparation, pre-pass (PBTransaction >> commit). The pre-pass
reads the last published root R0, validates every precondition against it, applies the writes on it and
answers a PBCandidate. Under the space root, the round builds on the candidate when the root it reads (R1)
is R0 by pointer (A-6, R64); otherwise it validates by the diff R0 -> R1 (PBDeltaPlan, R65) and applies the
writes on R1 (R34).

  PBCandidate pointer: p space: s root: r objects: o mutables: m plan: aPlan
                          the pre-pass result: R0's PBAtomPointer, its PBSpaceRoot and the database's
                          PBDatabaseRoot there, the root and cell maps with the writes applied (unsaved:
                          the round runner saves them before it takes the root lock, PBCommitEntry >>
                          writtenAtoms), and the PBDeltaPlan of the transaction's read log
  PBDeltaPlan preconditions: anArray ranges: aRanges
                          the read log's preconditions (unit -> token Associations in recording order)
                          and ranges, arranged so that each changed unit of a diff finds the
                          preconditions it covers by dictionary lookups, in time independent of the
                          read set (rc6 _DeltaPlan)
  aPlan checkFrom: r0 to: r1 for: aTransaction
                          the PBConflictError of the violated precondition of lowest rank (the one the
                          full validation reports first: the root units in recording order, then the
                          cells, R33, R36) among those the diff of the PBDatabaseRoots r0 -> r1 covers,
                          or nil (rc6 _delta_check); the violations are aTransaction's own
                          (_rootViolation:expected:in:, _cellViolation:expected:in:), which name its
                          database
  aCollection changedUnitsTo: anOther root: aName
                          the units of the root aName whose token may differ between aCollection and
                          anOther, a saved version of the same class (rc6 changed_units): the #whole
                          unit for a class without a structural diff; PBDictionary and PBHashDictionary
                          answer the #key unit of every key whose stored entry differs (PBTreeDiff), the
                          sets their members' #element or #count, PBList the #position of every position
                          whose item differs (#whole when the list got shorter)
  PBRootHeld during: aBlock
                          aBlock, inside which PBRootHeld isHeld answers true: the round runner's lock
                          region (PBPublisher) and the cluster round's build run inside it
  PBRootHeld isHeld       whether the running code is inside such a region (rc6
                          Transaction._holding_root_lock, a thread-local there; a ScopedValue binding
                          here, P4-100, so no state is shared between actors and no handler sees it)

The delta check (R65). The pre-pass proved every precondition against R0, so one holds against R1 exactly
when its unit did not change between them. The engine diffs the two root maps and the two cell maps
(PBTreeDiff changedEntriesFrom:to:, shared subtrees skipped by pointer, never loaded) and checks only the
preconditions the changes cover:
  - a changed root entry checks the root-level units of that root (#root, #whole, #rootPresence; rc6
    _ROOT_LEVEL_KINDS), and #rootNames when the name appeared or disappeared;
  - a changed root with fine units (#key, ...) is diffed itself: the two collections, of one class, answer
    changedUnitsTo:root:, and the fine units recorded under each changed key are checked; a root that is
    absent on one side, holds another class on each, answers #whole, or holds a fine unit of a kind no
    diff answers (one outside diffedKinds) has every unit of it checked;
  - a changed root with #indexGroup units: per index they name, the two collections answer
    changedIndexGroups:index: (the keys whose group changed, nil when they cannot tell: then every
    #indexGroup unit of that index is checked);
  - a changed cell entry checks its #cell unit, and #cellNames when the name appeared or disappeared.
Each check is the full validation's own method on R1 (aTransaction's violations), so delta and full
validation agree by construction on every unit checked; the diff decides which ones. A range (R67, R68, Task 15)
is checked against the keys the diff of its source changed: the changed keys of the dictionary for a range of
its own keys, the keys whose group changed for a range of an index (PBKeyRange >> isViolatedBy:, by order key);
a range whose source cannot be diffed is validated fully against R1 (PBTransaction >> _rangeViolation:in:). A
range ranks after every root unit and before every cell, as the full validation checks them (rc6 _RANK_RANGES).

The keyed units are found by the identity PBUnit gives their key (PBUnit _idOf:, decision P4-24): 10 and
10.0 are one unit, so a change of the key's form finds the unit recorded under either form, and the unit's
expected token decides.

Engine code only (P-C): everything runs on format data (tokens, order keys, units) and the engine's
private reads; changedUnitsTo:root: is a listed operation of the fine-grained classes, so a class that
redefines it is an object root, whose fine units are never recorded."

Import from: 'protobase/errors'.
Import from: 'protobase/keys'.
Import from: 'protobase/preconditions'.
Import from: 'protobase/avl'.
Import from: 'protobase/treediff'.
Import from: 'protobase/collections'.

"PBRootHeld, the root-held scope, is in preconditions.st (beside PBPurity, which consults it)."

"=== PBCandidate ================================================================"

Object subclass: #PBCandidate instanceVariableNames: 'pointer space root objects mutables plan'.

PBCandidate class >> pointer: aPointer space: aSpaceRoot root: aDatabaseRoot objects: anObjects mutables: aMutables plan: aPlan
  ^ self basicNew _setPointer: aPointer space: aSpaceRoot root: aDatabaseRoot objects: anObjects mutables: aMutables plan: aPlan.

PBCandidate >> _setPointer: aPointer space: aSpaceRoot root: aDatabaseRoot objects: anObjects mutables: aMutables plan: aPlan
  "Runs once, on a fresh instance."
  plan isNil ifFalse: [^ PBUserError signal: 'PBCandidate is immutable'].
  (aPlan isKindOf: PBDeltaPlan) ifFalse: [
    ^ PBValidationError signal: 'PBCandidate: a PBDeltaPlan was expected, not ' , aPlan printString].
  pointer := aPointer.
  space := aSpaceRoot.
  root := aDatabaseRoot.
  objects := anObjects.
  mutables := aMutables.
  plan := aPlan.
  ^ self.

"R0's PBAtomPointer: the round builds on the candidate when the root it reads is this one."
PBCandidate >> pointer
  ^ pointer.

"R0's PBSpaceRoot."
PBCandidate >> space
  ^ space.

"The database's PBDatabaseRoot in R0."
PBCandidate >> root
  ^ root.

"The root map of R0 with the writes applied."
PBCandidate >> objects
  ^ objects.

"The cell map of R0 with the writes applied."
PBCandidate >> mutables
  ^ mutables.

PBCandidate >> plan
  ^ plan.

"The maps the round runner saves before it takes the root lock (they hold the new nodes the pre-pass
 made; a saved map writes nothing)."
PBCandidate >> atomsToSave
  ^ { objects. mutables }.

PBCandidate >> printOn: aStream
  aStream nextPutAll: 'PBCandidate('; print: pointer; nextPut: $).

"=== PBDeltaPlan ================================================================"

"expected: unit -> token; rank: unit -> its rank, one SmallInteger tier * 2^32 + its recording position (tier 0 a
 root unit, 2 a cell unit; _rankOfTier:position:);
 byRoot: root -> its units in recording order; rootLevel: root -> its #root #whole #rootPresence
 #indexDefs units; keyed: { kind. root. index. key id } -> units; fineRoots: the roots with a fine unit
 (every fine kind is a diffed kind: a plan meeting another is an engine defect, PBUnexpectedError); groupIndexes: root -> the names of the
 indexes its #indexGroup units and its ranges name (rc6 group_indexes); rootNames, cellNames: the name units or
 nil; cells: cell name -> its #cell unit; rangesBySource: { root. index or nil } -> its ranges, rangesByRoot:
 root -> its ranges, each range as { its rank (tier 1). the range } (rc6 ranges, ranges_by_root: a range ranks
 after every root unit and before every cell, as the full validation checks them). A map the log gives no
 entry is the shared empty Dictionary Empty (fineRoots, a Set, the shared empty Set EmptySet), made once at load and never written (P1, V-4): the plan is built in
 the pre-pass, outside the space root, and its readers only look up."
Object subclass: #PBDeltaPlan
  instanceVariableNames: 'preconditions ranges expected rank byRoot rootLevel keyed fineRoots groupIndexes rootNames cellNames cells rangesBySource rangesByRoot'
  classVariableNames: 'DiffedKinds RootLevelKinds Empty EmptySet'.

"The fine kinds a structural diff answers: the units of a Dictionary, a HashDictionary, a Set, a CountedSet
 and a RepeatedKeysDictionary (Tasks 10 and 11), and a List's positions (Task 12), by changedUnitsTo:root:;
 the index groups (Task 13) by changedIndexGroups:index:."
PBDeltaPlan class >> diffedKinds
  ^ #(#key #element #count #records #position #indexGroup).

"The kinds checked once per changed root, whatever changed inside it (rc6 _ROOT_LEVEL_KINDS)."
PBDeltaPlan class >> rootLevelKinds
  ^ #(#root #whole #rootPresence #indexDefs).

"The plan's constants, made once when the module loads: the two kind tables as Sets (from diffedKinds and
 rootLevelKinds, their one source) and the shared empty map and Set of the kinds a log does not use. None of them is
 ever written, and none is answered to a caller."
PBDeltaPlan class >> _initializeTables
  DiffedKinds := self diffedKinds asSet.
  RootLevelKinds := self rootLevelKinds asSet.
  Empty := Dictionary new.
  EmptySet := Set new.

"The rank of the entry at aPosition (1-based, its recording position) of the tier aTier (0 the root units, 1 the
 ranges, 2 the cells): one SmallInteger, aTier * 2^32 + aPosition, so that ranks compare as integers, by tier and
 then by position. A position at or above 2^32 would wrap into the next tier: an engine defect, refused."
PBDeltaPlan class >> _rankOfTier: aTier position: aPosition
  aPosition >= 4294967296 ifTrue: [
    ^ PBUnexpectedError signal: 'PBDeltaPlan: the recording position ' , aPosition printString
      , ' is beyond the rank''s 32 bits; this is a defect of protoBaseST'].
  ^ aTier * 4294967296 + aPosition.

PBDeltaPlan class >> preconditions: anArray ranges: aRanges
  ^ self basicNew _setPreconditions: anArray ranges: aRanges.

PBDeltaPlan >> _setPreconditions: anArray ranges: aRanges
  "Runs once, on a fresh instance. Each map is made at its first entry; a map left without one is Empty (EmptySet for fineRoots)."
  | e r br rl k fr cl gi bs bt |
  expected isNil ifFalse: [^ PBUserError signal: 'PBDeltaPlan is immutable'].
  anArray isEmpty ifFalse: [e := Dictionary new. r := Dictionary new].
  1 to: anArray size do: [:i | | assoc unit kind |
    assoc := anArray at: i.
    unit := assoc key.
    kind := unit kind.
    e at: unit put: assoc value.
    (kind == #cell or: [kind == #cellNames])
      ifTrue: [
        r at: unit put: (PBDeltaPlan _rankOfTier: 2 position: i).
        kind == #cell
          ifTrue: [
            cl isNil ifTrue: [cl := Dictionary new].
            cl at: unit key put: unit]
          ifFalse: [cellNames := unit]]
      ifFalse: [
        r at: unit put: (PBDeltaPlan _rankOfTier: 0 position: i).
        kind == #rootNames
          ifTrue: [rootNames := unit]
          ifFalse: [
            br isNil ifTrue: [br := Dictionary new].
            (br at: unit root ifAbsentPut: [OrderedCollection new]) addLast: unit.
            (RootLevelKinds includes: kind)
              ifTrue: [
                rl isNil ifTrue: [rl := Dictionary new].
                (rl at: unit root ifAbsentPut: [OrderedCollection new]) addLast: unit]
              ifFalse: [
                fr isNil ifTrue: [fr := Set new].
                fr add: unit root.
                (DiffedKinds includes: kind) ifFalse: [
                  ^ PBUnexpectedError signal: 'PBDeltaPlan: the fine unit kind ' , unit kindName
                    , ' has no structural diff; this is a defect of protoBaseST'].
                kind == #indexGroup ifTrue: [
                  gi isNil ifTrue: [gi := Dictionary new].
                  (gi at: unit root ifAbsentPut: [Set new]) add: unit index].
                k isNil ifTrue: [k := Dictionary new].
                (k at: { kind. unit root. unit index. unit _keyId } ifAbsentPut: [OrderedCollection new])
                  addLast: unit]]]].
  aRanges isEmpty ifFalse: [
    bs := Dictionary new.
    bt := Dictionary new.
    fr isNil ifTrue: [fr := Set new]].
  1 to: aRanges size do: [:j | | range entry |
    range := aRanges at: j.
    entry := { PBDeltaPlan _rankOfTier: 1 position: j. range }.
    (bs at: { range root. range index } ifAbsentPut: [OrderedCollection new]) addLast: entry.
    (bt at: range root ifAbsentPut: [OrderedCollection new]) addLast: entry.
    fr add: range root.
    range index isNil ifFalse: [
      gi isNil ifTrue: [gi := Dictionary new].
      (gi at: range root ifAbsentPut: [Set new]) add: range index]].
  preconditions := anArray.
  ranges := aRanges.
  expected := e ifNil: [Empty].
  rank := r ifNil: [Empty].
  byRoot := br ifNil: [Empty].
  rootLevel := rl ifNil: [Empty].
  keyed := k ifNil: [Empty].
  fineRoots := fr ifNil: [EmptySet].
  groupIndexes := gi ifNil: [Empty].
  cells := cl ifNil: [Empty].
  rangesBySource := bs ifNil: [Empty].
  rangesByRoot := bt ifNil: [Empty].
  ^ self.

PBDeltaPlan >> preconditions
  ^ preconditions.

PBDeltaPlan >> ranges
  ^ ranges.

"The PBConflictError of the violated precondition of lowest rank that the diff of the PBDatabaseRoots
 r0 -> r1 covers, or nil (module comment)."
PBDeltaPlan >> checkFrom: r0 to: r1 for: aTransaction
  | seen bestRank best check checkRange missing |
  seen := Set new.
  bestRank := nil.
  best := nil.
  missing := PBTokens missing.
  "A unit's rank is tier * 2^32 + position (_rankOfTier:position:): tier 2, a cell, is a rank at or above 2 * 2^32."
  check := [:unit | | position error |
    (seen includes: unit) ifFalse: [
      seen add: unit.
      position := rank at: unit.
      error := position >= 8589934592
        ifTrue: [aTransaction _cellViolation: unit expected: (expected at: unit) in: r1 mutables]
        ifFalse: [aTransaction _rootViolation: unit expected: (expected at: unit) in: r1 objects].
      (error notNil and: [bestRank isNil or: [position < bestRank]]) ifTrue: [
        bestRank := position.
        best := error]]].
  "A range entry { rank. range } against aKeys, exactly the keys (or index keys) whose entry differs between R0
   and R1, or nil when the source could not be diffed: then the range is validated fully against R1 (rc6
   check_range)."
  checkRange := [:entry :aKeys | | error |
    error := aKeys isNil
      ifTrue: [aTransaction _rangeViolation: (entry at: 2) in: r1 objects]
      ifFalse: [aTransaction _rangeViolation: (entry at: 2) changedKeys: aKeys].
    (error notNil and: [bestRank isNil or: [(entry at: 1) < bestRank]]) ifTrue: [
      bestRank := entry at: 1.
      best := error]].
  (PBTreeDiff changedEntriesFrom: (r0 objects _stateAt: 'root') to: (r1 objects _stateAt: 'root')) do: [:entry |
    | name |
    name := entry at: 1.
    (rootLevel at: name ifAbsent: [#()]) do: check.
    (rootNames notNil and: [((entry at: 2) == missing) ~~ ((entry at: 3) == missing)]) ifTrue: [
      check value: rootNames].
    (fineRoots includes: name) ifTrue: [
      self _checkCollection: name from: (entry at: 2) to: (entry at: 3) with: check ranges: checkRange]].
  (PBTreeDiff changedEntriesFrom: (r0 mutables _stateAt: 'root') to: (r1 mutables _stateAt: 'root')) do: [:entry |
    (cells at: (entry at: 1) ifAbsent: [nil]) ifNotNil: [:unit | check value: unit].
    (cellNames notNil and: [((entry at: 2) == missing) ~~ ((entry at: 3) == missing)]) ifTrue: [
      check value: cellNames]].
  ^ best.

"The fine units and ranges of the changed root aName that the diff of its two collections covers (rc6
 _delta_check_collection), the stored entries anOld and aNew (PBTokens missing for an absent side): the units
 under each changed key, the ranges of the dictionary's own keys against the changed keys, the #indexGroup
 units and the ranges of each index they name against the index keys whose group changed; or every unit and
 range of the root, validated fully, when the two cannot be diffed (absent on one side, of another class) or
 the class answers #whole. A collection is stored as itself (an atom is never boxed); the class test is
 identity, no message to the value."
PBDeltaPlan >> _checkCollection: aName from: anOld to: aNew with: aCheck ranges: aRangeCheck
  | missing whole old new keys |
  missing := PBTokens missing.
  whole := anOld == missing or: [aNew == missing or: [anOld class ~~ aNew class]].
  keys := OrderedCollection new.
  whole ifFalse: [
    old := _PBTree unboxed: anOld.
    new := _PBTree unboxed: aNew.
    (old changedUnitsTo: new root: aName) do: [:unit |
      whole ifFalse: [
        unit kind == #whole
          ifTrue: [whole := true]
          ifFalse: [
            keys addLast: unit key.
            (keyed at: { unit kind. aName. unit index. unit _keyId } ifAbsent: [#()]) do: aCheck]]]].
  whole ifTrue: [
    (byRoot at: aName ifAbsent: [#()]) do: aCheck.
    (rangesByRoot at: aName ifAbsent: [#()]) do: [:entry | aRangeCheck value: entry value: nil].
    ^ self].
  (rangesBySource at: { aName. nil } ifAbsent: [#()]) do: [:entry | aRangeCheck value: entry value: keys asArray].
  "The #indexGroup units and the index ranges (rc6 _delta_check_collection): per index they name, the keys whose
   group changed (changedIndexGroups:index:), or every #indexGroup unit and range of that index, validated
   fully, when the two cannot be diffed (nil, rc6 EVERYTHING)."
  (groupIndexes at: aName ifAbsent: [#()]) do: [:index | | groups |
    groups := old changedIndexGroups: new index: index.
    groups isNil
      ifTrue: [
        (byRoot at: aName ifAbsent: [#()]) do: [:unit |
          (unit kind == #indexGroup and: [unit index = index]) ifTrue: [aCheck value: unit]].
        (rangesBySource at: { aName. index } ifAbsent: [#()]) do: [:entry | aRangeCheck value: entry value: nil]]
      ifFalse: [
        groups do: [:k |
          (keyed at: { #indexGroup. aName. index. PBUnit _idOf: k } ifAbsent: [#()]) do: aCheck].
        (rangesBySource at: { aName. index } ifAbsent: [#()]) do: [:entry | aRangeCheck value: entry value: groups]]].

PBDeltaPlan >> printOn: aStream
  aStream nextPutAll: 'PBDeltaPlan('; print: preconditions size; nextPutAll: ' preconditions)'.

PBDeltaPlan _initializeTables.

"=== changedUnitsTo:root: ======================================================"

"The units of the root aName whose token may differ between this version and anOther (rc6
 IndexedCollection.changed_units): every unit, for a class without a structural diff."
PBIndexedCollection >> changedUnitsTo: anOther root: aName
  ^ { PBLinking wholeUnitOf: aName }.

"The #key unit of every key whose stored value differs between the two key trees (rc6
 Dictionary.changed_units); #whole for anOther of another class."
PBDictionary >> changedUnitsTo: anOther root: aName
  anOther class == self class ifFalse: [^ { PBLinking wholeUnitOf: aName }].
  ^ (PBTreeDiff changedKeysFrom: (self _stateAt: 'root') to: (anOther _stateAt: 'root')) asArray
    collect: [:k | PBUnit kind: #key root: aName key: k index: nil].

"The #key unit of every key whose entry differs in a bucket that changed between the two bucket trees
 (rc6 HashDictionary.changed_units); #whole for anOther of another class."
PBHashDictionary >> changedUnitsTo: anOther root: aName
  anOther class == self class ifFalse: [^ { PBLinking wholeUnitOf: aName }].
  ^ (PBTreeDiff changedBucketMembersFrom: (self _stateAt: 'root') to: (anOther _stateAt: 'root')
      elementOf: [:entry | entry at: 1]) asArray
    collect: [:k | PBUnit kind: #key root: aName key: k index: nil].

"The member unit (#element of a Set, #count of a CountedSet: _memberUnitKind) of every member whose entry
 (the exact member, and its count) differs in a bucket that changed between the two bucket trees (rc6
 _HashBuckets.changed_units, R65); #whole for anOther of another class, or when one version holds an index
 and the other does not (a member's token has another form then: the stored member is part of it only on
 an indexed collection)."
PBHashBuckets >> changedUnitsTo: anOther root: aName
  | kind |
  (anOther class == self class and: [self _holdsIndexes == anOther _holdsIndexes]) ifFalse: [
    ^ { PBLinking wholeUnitOf: aName }].
  kind := self _memberUnitKind.
  ^ (PBTreeDiff changedBucketMembersFrom: (self _stateAt: 'root') to: (anOther _stateAt: 'root')
      elementOf: [:entry | self _elementOf: entry]) asArray
    collect: [:e | PBUnit kind: kind root: aName key: e index: nil].

"The #records unit of every key whose records (the pointer of its PBCountedSet) differ between the two key
 trees (rc6 RepeatedKeysDictionary.changed_units); #whole for anOther of another class."
PBRepeatedKeysDictionary >> changedUnitsTo: anOther root: aName
  anOther class == self class ifFalse: [^ { PBLinking wholeUnitOf: aName }].
  ^ (PBTreeDiff changedKeysFrom: (self _stateAt: 'root') to: (anOther _stateAt: 'root')) asArray
    collect: [:k | PBUnit kind: #records root: aName key: k index: nil].

"The #position unit of every position of this version whose stored item differs in anOther when anOther is
 at least as long (appends, replacements: the shared prefix is skipped unloaded, PBTreeDiff
 changedPositionsFrom:to:stop:); the #whole unit when anOther is shorter (an item was removed: positions
 moved, R14) or of another class (rc6 List.changed_units). The positions anOther appended past this
 version's end name no unit: no precondition holds there (R65)."
PBList >> changedUnitsTo: anOther root: aName
  | count |
  anOther class == self class ifFalse: [^ { PBLinking wholeUnitOf: aName }].
  count := self _count.
  anOther _count < count ifTrue: [^ { PBLinking wholeUnitOf: aName }].
  ^ (PBTreeDiff changedPositionsFrom: (self _stateAt: 'root') to: (anOther _stateAt: 'root') stop: count) asArray
    collect: [:p | PBUnit kind: #position root: aName key: p index: nil].
