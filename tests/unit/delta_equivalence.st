"EXPECT: ok 17"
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
 ranges. More than 400 transactions hold a range, and the delta validation of every range is verified.
 Task 16: the generator lives in _delta_equivalence_gen.st (decision P4-88), and the 2000 + 600 keep their
 draws (seed 20261223, the same segments first). After them come 40 fallback pairs (one per kind in turn): a
 transaction holding ranges of 'd' or 'ix' meets, after its pre-pass, a commit that replaces the root by
 another class, removes it, or removes the range index 'r' (the delta validation's two fallback branches:
 the whole root validated fully, and the index groups unknown), each reached and verified at least once; then
 200 pairs over every operation (reads of whole collections, of an object root, of negative list positions;
 an object root written; a collection root copied into another root, nested in an object and wrapped in a
 cell's tuple, rc6 PERSIST_OPS). This file holds at least 2500 delta checks; with the slices
 delta_equivalence_slice_1.st and _2.st (other seeds, every operation, 4000 each) the floors sum to 10 500, at least 10 000
 (rc6 measured 11 492; a delta check is one delta validation under the space root, the trace's #delta, as
 rc6's stale_prepass counts the calls of _delta_check)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_delta_equivalence_gen'.

| c base r t key verified focus rangePairs |
c := Check new.
base := FileSystem temp / ('pbst-delta-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
rangePairs := 600.
r := (DeltaGen seed: 20261223
  segments: { { #plain. 2000 }. { #range. rangePairs }. { #fallback. 40 }. { #all. 200 } }
  width: 2 cuts: #(6 8) in: base) run.
('pairs 2000: delta validations ' , (r at: #deltas) printString , ', verified ' , (r at: #verified) printString
  , ', stale pre-passes ' , (r at: #stale) printString , ', two-entry rounds ' , (r at: #grouped) printString
  , ', conflicts ' , (r at: #conflicts) printString , ', clean ' , (r at: #clean) printString
  , ', atoms drawn inside values or keys ' , (r at: #nested) printString
  , ', transactions holding a set or counted set unit ' , (r at: #setUnits) printString
  , ', transactions holding a list position unit ' , (r at: #listUnits) printString
  , ', transactions holding an index unit ' , (r at: #indexUnits) printString
  , ', transactions writing the vector-indexed root ' , (r at: #vecWrites) printString
  , ', catch-up rounds ' , (r at: #catchUps) printString
  , ', range pairs ' , rangePairs printString , ', range-pair transactions ' , (r at: #rangeTransactions) printString
  , ', range-pair transactions holding a range (rangeUnits) ' , (r at: #rangeUnits) printString
  , ', range-pair conflicts ' , (r at: #rangeConflicts) printString
  , ', fallback delta checks (root replaced, index groups unknown) ' , (r at: #fallbackReplaced) printString
  , ' ' , (r at: #fallbackUngrouped) printString
  , ', every-operation transactions holding a range ' , (r at: #allRanges) printString
  , ', collections persisted elsewhere or object roots written ' , (r at: #persisted) printString
  , ', delta checks by segment ' , (r at: #segmentDeltas) printString
  , ', mismatches ' , (r at: #mismatches) size printString) displayNl.
('delta checks ' , (r at: #deltas) printString) displayNl.
c that: '2000 seeded pairs, 600 range pairs, 40 fallback pairs and 200 pairs over every operation, delta validation verified against the full one: no mismatch'
  is: (r at: #mismatches) equals: #().
c that: 'every delta validation was verified, and the pairs reached the delta path'
  is: { (r at: #verified) = (r at: #deltas). (r at: #deltas) > 1500. (r at: #stale) > 200. (r at: #grouped) > 200. (r at: #nested) > 500 }
  equals: #(true true true true true).
"The floor of this slice (P4-88): with the three slices' floors, at least 10 000 delta checks (rc6 measured 11 492)."
c that: 'this file holds at least 2500 delta checks (P4-88: with the slices, at least 10 000)'
  is: (r at: #deltas) >= 2500 equals: true.
c that: 'the pairs read the units of a set and a counted set (#element, #count): more than 200 transactions'
  is: (r at: #setUnits) > 200 equals: true.
c that: 'the pairs read and write the positions of a list (#position): more than 200 transactions'
  is: (r at: #listUnits) > 200 equals: true.
c that: 'the pairs read the index definitions and groups of an indexed root (#indexDefs, #indexGroup): more than 200 transactions'
  is: (r at: #indexUnits) > 200 equals: true.
c that: 'the pairs write the vector-indexed root (more than 100 transactions) and catch indexes up (more than 20 rounds)'
  is: { (r at: #vecWrites) > 100. (r at: #catchUps) > 20 } equals: #(true true).
c that: 'the vector-indexed root validates against its elements'
  is: (r at: #vxValid) equals: true.
"Both outcomes among the range pairs. Each range pair commits one transaction, or width (2) in a two-entry
 round, so the range-pair transactions number between rangePairs and 2 * rangePairs (720 or so: a round is
 one pair in five); the bound of Task 15, rangePairs * 3 // 2 - 50 (850), keeps the conflicts below that with
 a margin of 50 as long as fewer than half the pairs are rounds. The second check states it directly (Task 16):
 at least 50 range-pair transactions commit."
c that: 'the range pairs read key windows and range scans (a range): more than 400 transactions, both outcomes'
  is: { (r at: #rangeUnits) > 400. (r at: #rangeConflicts) > 50. (r at: #rangeConflicts) < (rangePairs * 3 // 2 - 50).
    (r at: #rangeConflicts) < ((r at: #rangeTransactions) - 50) } equals: #(true true true true).
c that: 'a range meets its root replaced or removed, and its index removed (the two fallback branches), each verified'
  is: { (r at: #fallbackReplaced) > 0. (r at: #fallbackUngrouped) > 0 } equals: #(true true).
c that: 'the pairs over every operation hold ranges and persist collections elsewhere'
  is: { (r at: #allRanges) > 20. (r at: #persisted) > 20 } equals: #(true true).
c that: 'the pairs reach both outcomes'
  is: { (r at: #conflicts) > 100. (r at: #clean) > 100 } equals: #(true true).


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
