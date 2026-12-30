"EXPECT: ok 5"
"Part 2 of 2 of the serializability checker's port, split from serializability.st in the fix wave (final review F4:
 the file ran 279 s alone, over the 250 s a file may take): rc6 test_serializability_with_delta_verification, the
 published and the stale R0, over the same seeded programs (seed 20261124, four actors of 400) and the same run
 block. See serializability.st for the whole port's comment."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_serial_model'.
Import from: '_serial_runs'.

| c counter base seed threads perThread run r |
c := Check new.
counter := Atom on: #(0 0).
SerialIndexes register: counter.
base := FileSystem temp / ('pbst-serializability-delta-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
seed := 20261124.
threads := 4.
perThread := 400.
run := [:label :mix :verify :stale | | out |
  out := ((SerialRun seed: seed threads: threads perThread: perThread mix: mix)
    counter: counter; verifyDelta: verify; stale: stale; yourself) runIn: base / label.
  (out includesKey: #records) ifTrue: [(SerialReport line: out label: label) displayNl].
  (out at: #failure) isNil ifFalse: [(out at: #failure) displayNl].
  out].

"rc6 test_serializability_with_delta_verification[published]"
r := run value: 'serializability with delta verification (published R0)' value: SerialRun mix value: true value: false.
c that: 'rc6 test_serializability_with_delta_verification, published R0: serializable, the delta validation agreeing with the full one'
  is: (r at: #failure) equals: nil.
c that: 'rc6 test_serializability_with_delta_verification, published R0: the extractor never ran with the space root held (P-C)'
  is: (r at: #extractor) last equals: 0.

"rc6 test_serializability_with_delta_verification[stale]"
r := run value: 'serializability with delta verification (stale R0)' value: SerialRun mix value: true value: true.
c that: 'rc6 test_serializability_with_delta_verification, stale R0: serializable, the delta validation agreeing with the full one'
  is: (r at: #failure) equals: nil.
c that: 'rc6 test_serializability_with_delta_verification, stale R0: pre-passes forced onto their snapshot and delta validations under the root'
  is: { (r at: #forced) > 0. (r at: #deltaChecks) > 0 } equals: #(true true).
c that: 'rc6 test_serializability_with_delta_verification, stale R0: the extractor never ran with the space root held (P-C)'
  is: (r at: #extractor) last equals: 0.

c report displayNl
] ensure: [base deleteAll].
