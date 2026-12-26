"EXPECT: ok 6"
"A slice of the delta equivalence (phase 4, Task 16; decision P4-88; split into four slices of 1100 pairs at the
 final review, so each file stays well under the runner's limit): DeltaSlice (_delta_equivalence_gen.st) with
 the seed 20261225, 1100 pairs over every operation (#all: the reads and writes of Tasks 10 to 15,
 whole-collection reads, an object root, collections persisted elsewhere), each shape (c) a round of four
 entries (each entry after the first decided by the diff of the root the entry before it built). With the
 space's verifyDelta on, every delta validation is checked against the full one: no mismatch, and at least
 2000 delta checks (the floors of the pinned files sum to at least the 10 000 of the spec,
 delta_equivalence_floors.sh; rc6 measured 11 492)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_delta_equivalence_gen'.

| c base r |
c := Check new.
base := FileSystem temp / ('pbst-delta-slice-2-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
r := DeltaSlice run: 2 seed: 20261225 pairs: 1100 check: c in: base.
c that: 'slice 2: at least 2000 delta checks (P4-88)' is: (r at: #deltas) >= 2000 equals: true.
c report displayNl
] ensure: [base deleteAll].
