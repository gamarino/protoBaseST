"EXPECT: ok 6"
"A slice of the delta equivalence (phase 4, Task 16; decision P4-88): the generator of delta_equivalence.st
 (_delta_equivalence_gen.st) with the seed 20261224, 2200 pairs over every operation (#all: the reads and writes
 of Tasks 10 to 15, whole-collection reads, an object root, collections persisted elsewhere), each shape (c)
 a round of four entries (each entry after the first decided by the diff of the root the entry before it
 built), the shapes drawn 3 in 10 (a), 2 in 10 (b), 5 in 10 (c). With the space's verifyDelta on, every delta
 validation is checked against the full one: no mismatch, and at least 4000 delta checks (the floors of
 delta_equivalence.st, 2500, and of the two slices sum to 10 500, at least the 10 000 of the spec; rc6
 measured 11 492)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_delta_equivalence_gen'.

| c base r |
c := Check new.
base := FileSystem temp / ('pbst-delta-slice-1-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
r := (DeltaGen seed: 20261224 segments: { { #all. 2200 } } width: 4 cuts: #(3 5) in: base) run.
('slice 1, seed 20261224, pairs ' , (r at: #pairs) printString , ': delta checks ' , (r at: #deltas) printString
  , ', verified ' , (r at: #verified) printString , ', stale pre-passes ' , (r at: #stale) printString
  , ', four-entry rounds ' , (r at: #grouped) printString , ', conflicts ' , (r at: #conflicts) printString
  , ', clean ' , (r at: #clean) printString , ', transactions holding a range ' , (r at: #allRanges) printString
  , ', collections persisted elsewhere or object roots written ' , (r at: #persisted) printString
  , ', mismatches ' , (r at: #mismatches) size printString) displayNl.
('delta checks ' , (r at: #deltas) printString) displayNl.
c that: 'slice 1: delta validation verified against the full one, no mismatch' is: (r at: #mismatches) equals: #().
c that: 'slice 1: every delta validation was verified' is: (r at: #verified) = (r at: #deltas) equals: true.
c that: 'slice 1: at least 4000 delta checks (P4-88)' is: (r at: #deltas) >= 4000 equals: true.
c that: 'slice 1: every shape ran' is: { (r at: #stale) > 200. (r at: #grouped) > 500 } equals: #(true true).
c that: 'slice 1: ranges held and collections persisted elsewhere' is: { (r at: #allRanges) > 200. (r at: #persisted) > 200 } equals: #(true true).
c that: 'slice 1: both outcomes' is: { (r at: #conflicts) > 100. (r at: #clean) > 100 } equals: #(true true).
c report displayNl.
