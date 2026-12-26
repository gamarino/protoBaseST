"EXPECT: ok 5"
"The serializability checker over collections persisted elsewhere (phase 4, Task 16): the port of proto_db's
 test_serializability_of_collections_persisted_elsewhere (rc6 tests/concurrency/test_serializability.py, the
 final review's C1), split from serializability.st for its time (decision P4-89). A root's linked collection,
 or a version derived from it, written into another root (p_copy), nested in a new object (p_nest) or held in
 a cell's tuple (p_wrap) publishes its whole content, so the transaction must depend on the whole source root
 (A-7). Four actors, 400 programs each of rc6's PERSIST_MIX (seed 20261124), with the space's verifyDelta on:
 with the published R0 (free actors), and with a stale one (every pre-pass forced onto its snapshot, every
 commit overlapping the others': every concurrent change decided by the delta validation under the space
 root). The report lines print the counts: transactions committed, conflicts, reads checked."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_serial_model'.
Import from: '_serial_runs'.

| c counter base seed run r persisting |
c := Check new.
counter := Atom on: #(0 0).
SerialIndexes register: counter.
base := FileSystem temp / ('pbst-serializability-persist-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
seed := 20261124.
run := [:label :stale | | out |
  out := ((SerialRun seed: seed threads: 4 perThread: 400 mix: SerialRun persistMix)
    counter: counter; verifyDelta: true; stale: stale; yourself) runIn: base / label.
  (out includesKey: #records) ifTrue: [(SerialReport line: out label: label) displayNl].
  (out at: #failure) isNil ifFalse: [(out at: #failure) displayNl].
  out].

"rc6 test_serializability_of_collections_persisted_elsewhere[published]"
r := run value: 'serializability, collections persisted elsewhere (published R0)' value: false.
persisting := r at: #persisting.
('persisting operations in the seeded programs ' , persisting printString) displayNl.
c that: 'rc6 test_serializability_of_collections_persisted_elsewhere: the seeded programs persist collections (rc6 PERSIST_OPS_MIN 1000)'
  is: persisting >= 1000 equals: true.
c that: 'rc6 test_serializability_of_collections_persisted_elsewhere, published R0: serializable'
  is: (r at: #failure) equals: nil.

"rc6 test_serializability_of_collections_persisted_elsewhere[stale]"
r := run value: 'serializability, collections persisted elsewhere (stale R0)' value: true.
c that: 'rc6 test_serializability_of_collections_persisted_elsewhere, stale R0: serializable'
  is: (r at: #failure) equals: nil.
c that: 'rc6 test_serializability_of_collections_persisted_elsewhere, stale R0: pre-passes forced onto their snapshot and delta validations under the root'
  is: { (r at: #forced) > 0. (r at: #deltaChecks) > 0 } equals: #(true true).
c that: 'rc6 test_serializability_of_collections_persisted_elsewhere: the extractor never ran with the space root held (P-C)'
  is: (r at: #extractor) last equals: 0.
c report displayNl
] ensure: [base deleteAll].
