"EXPECT: ok 6"
"A slice of the delta equivalence (phase 4, Tasks 15 and 16; decision P4-88; its own file since the final
 review): 600 range pairs, then 200 pairs over every operation, with the seed 20261228, width 2 and cuts 6 and
 8 (the shapes of delta_equivalence.st). In a range pair each transaction reads one to three key windows and
 range scans (keysAfter: of 'd', keysAfter:do: of 'd' left early, a planner window by limit and offset over
 'd', a '<', '>' or between scan of 'ix''s PBRangeIndex), one of the plain reads now and then, then writes; the
 concurrent writes change keys inside and outside the ranges. More than 400 transactions hold a range, both
 outcomes are reached, and the delta validation of every range is verified against the full one. The pairs
 over every operation read whole collections, an object root and negative list positions, write an object
 root, and copy a collection root into another root, nest it in an object and wrap it in a cell's tuple (rc6
 PERSIST_OPS). At least 700 delta checks (delta_equivalence_floors.sh)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_delta_equivalence_gen'.

| c base r rangePairs |
c := Check new.
base := FileSystem temp / ('pbst-delta-slice-5-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
rangePairs := 600.
r := (DeltaGen seed: 20261228 segments: { { #range. rangePairs }. { #all. 200 } } width: 2 cuts: #(6 8) in: base) run.
('slice 5, seed 20261228, range pairs ' , rangePairs printString , ' and 200 pairs over every operation: delta checks '
  , (r at: #deltas) printString , ', verified ' , (r at: #verified) printString
  , ', range-pair transactions ' , (r at: #rangeTransactions) printString
  , ', range-pair transactions holding a range (rangeUnits) ' , (r at: #rangeUnits) printString
  , ', range-pair conflicts ' , (r at: #rangeConflicts) printString
  , ', every-operation transactions holding a range ' , (r at: #allRanges) printString
  , ', collections persisted elsewhere or object roots written ' , (r at: #persisted) printString
  , ', delta checks by segment ' , (r at: #segmentDeltas) printString
  , ', mismatches ' , (r at: #mismatches) size printString) displayNl.
('delta checks ' , (r at: #deltas) printString) displayNl.
c that: 'slice 5: 600 range pairs and 200 pairs over every operation, delta validation verified against the full one: no mismatch'
  is: (r at: #mismatches) equals: #().
c that: 'slice 5: every delta validation was verified' is: (r at: #verified) = (r at: #deltas) equals: true.
c that: 'slice 5: at least 700 delta checks (P4-88)' is: (r at: #deltas) >= 700 equals: true.
"Both outcomes among the range pairs. Each range pair commits one transaction, or width (2) in a two-entry
 round, so the range-pair transactions number between rangePairs and 2 * rangePairs (720 or so: a round is
 one pair in five); the bound rangePairs * 3 // 2 - 50 (850) keeps the conflicts below that with a margin of 50
 as long as fewer than half the pairs are rounds. The last element states it directly: at least 50 range-pair
 transactions commit."
c that: 'the range pairs read key windows and range scans (a range): more than 400 transactions, both outcomes'
  is: { (r at: #rangeUnits) > 400. (r at: #rangeConflicts) > 50. (r at: #rangeConflicts) < (rangePairs * 3 // 2 - 50).
    (r at: #rangeConflicts) < ((r at: #rangeTransactions) - 50) } equals: #(true true true true).
c that: 'the pairs over every operation hold ranges and persist collections elsewhere'
  is: { (r at: #allRanges) > 20. (r at: #persisted) > 20 } equals: #(true true).
c that: 'slice 5: both outcomes' is: { (r at: #conflicts) > 50. (r at: #clean) > 50 } equals: #(true true).
c report displayNl
] ensure: [base deleteAll].
