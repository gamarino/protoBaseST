"EXPECT: ok 14"
"The serializability checker over the closed set of operations (phase 4, Task 16): the port of proto_db's
 tests/concurrency/test_serializability.py at v2.0.0rc6 (spec section 12 item 2), over the model of
 _serial_model.st and the runs of _serial_runs.st. Four actors run randomly generated programs (seed 20261124,
 400 each) on a small state: an object root, a Dictionary, a HashDictionary, a Set, a CountedSet and a List
 root (no RepeatedKeysDictionary: P4-10), the keys k0 to k5 shared by all, and mutable cells. A root's kind
 changes too (root_reset, obj_set, the creating collection writes), so linked collection writes meet
 concurrent class changes (R12); every dictionary carries an equality index over an extractor and a range
 index (lookups record #indexGroup, range reads and windows a range). Each actor retries a conflicting
 program in a fresh transaction (no sleep). For each committed transaction the run records the version it
 published (PBTransaction >> committedVersion, its place in the commit order), its program and every value it
 read; a transaction that published nothing (R23) records the version it read. SerialChecker then re-runs the
 programs in commit order on the serial model: every value read and the final state must match. The
 interleaving is not deterministic; the assertion is: whatever order the commits took, the history must be
 serializable in that order (rc6 spec section 2).

 Ported: test_serializability_over_the_closed_operation_set (with rc6's deterministic exposure floors:
 lookups and same-group writes of other threads, range reads and the writes inside their ranges, counted on the
 seeded programs; and P-C: the index extractor never ran with the space root held),
 test_serializability_with_delta_verification (published and stale R0: the space's verifyDelta on; stale,
 every pre-pass forced onto its snapshot and every commit overlapping the others', so the delta validation
 runs under the space root, at least once, whatever the scheduler does), test_checker_rejects_a_lost_update
 and test_random_program_rejects_undrawable_names. test_serializability_of_collections_persisted_elsewhere
 is serializability_persist.st; the planted defects that make the checker fail are serializability_plants.st
 (decision P4-89). The report lines print the counts: transactions committed, conflicts, reads checked."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_serial_model'.
Import from: '_serial_runs'.

| c counter base seed threads perThread run r exposure ranges initial seen records after failure names |
c := Check new.
counter := Atom on: #(0 0).
SerialIndexes register: counter.
base := FileSystem temp / ('pbst-serializability-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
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

c that: 'the operation set is closed: every operation has a real and a model implementation'
  is: SerialModel missingImplementations equals: nil.

"rc6 test_serializability_over_the_closed_operation_set"
r := run value: 'serializability collections+cells' value: SerialRun mix value: false value: false.
"Deterministic: the seeded programs give lookups and same-group writes of other threads enough chances to meet
 (rc6 B4), and range reads and writes inside their ranges (rc6 R67, R68); how many actually meet depends on the
 interleaving (reported). rc6's floors, measured on its own seeded programs (decision P4-90)."
exposure := SerialExposure groups: (r at: #programs).
ranges := SerialExposure ranges: (r at: #programs) initial: (r at: #initial).
('group exposure (lookup programs, group writers, pairs) ' , exposure printString
  , ', range exposure (range programs, range writers, pairs, window pairs) ' , ranges printString) displayNl.
c that: 'rc6 test_serializability_over_the_closed_operation_set: the history is serializable in commit order'
  is: (r at: #failure) equals: nil.
c that: 'rc6 test_serializability_over_the_closed_operation_set: lookups and same-group writes of other threads meet (rc6 >= 100, 50, 1000)'
  is: { exposure first >= 100. (exposure at: 2) >= 50. exposure last >= 1000 } equals: #(true true true).
c that: 'rc6 test_serializability_over_the_closed_operation_set: range reads and writes inside their ranges meet (rc6 >= 300, 350, 22000, 20000)'
  is: { ranges first >= 300. (ranges at: 2) >= 350. (ranges at: 3) >= 22000. ranges last >= 20000 }
  equals: #(true true true true).
c that: 'rc6 test_serializability_over_the_closed_operation_set: the index extractor ran, never with the space root held (P-C)'
  is: { (r at: #extractor) first > 0. (r at: #extractor) last } equals: #(true 0).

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

"rc6 test_checker_rejects_a_lost_update: the checker itself; two increments of one cell that both read the same
 value (a lost update) are not serializable in any order."
initial := ((SerialRun seed: seed threads: 1 perThread: 0 mix: #('c_inc')) counter: counter; yourself) runIn: base / 'lost-update'.
initial := initial at: #initial.
seen := initial cells at: 'c0' ifAbsent: [nil].
records := { SerialRecord version: initial version + 1 program: { SerialOp kind: 'c_inc' target: 'c0' key: nil value: nil }
    reads: { seen } readOnly: false thread: 0 base: initial version.
  SerialRecord version: initial version + 2 program: { SerialOp kind: 'c_inc' target: 'c0' key: nil value: nil }
    reads: { seen } readOnly: false thread: 1 base: initial version }.
after := initial copy.
after cells at: 'c0' put: (seen isNil ifTrue: [1] ifFalse: [seen + 1]).
failure := SerialChecker check: records initial: initial final: after label: 'seed ' , seed printString.
c that: 'rc6 test_checker_rejects_a_lost_update: not serializable, naming the seed'
  is: { failure notNil. failure notNil and: [failure includesSubstring: 'not serializable']. failure notNil and: [failure beginsWith: 'seed 20261124'] }
  equals: #(true true true).
c that: 'the checker rejects a commit left out of the history (versions not consecutive)'
  is: ((SerialChecker check: { records last } initial: initial final: after label: 'seed') includesSubstring: 'not consecutive')
  equals: true.

"rc6 test_random_program_rejects_undrawable_names: no operation of the mix has a target, a clear error, not an
 endless draw."
names := SerialNames roots: #() keys: #() cells: #().
c that: 'rc6 test_random_program_rejects_undrawable_names: no operation has a target'
  signals: Error containing: 'No operation'
  during: [SerialPrograms random: (SerialRandom seed: seed) names: names mix: #('d_get' 'c_get')].
c that: 'rc6 test_random_program_rejects_undrawable_names: an unknown operation'
  signals: Error containing: 'Unknown operation'
  during: [SerialPrograms random: (SerialRandom seed: seed) names: SerialRun names mix: #('no_such_op')].
c report displayNl
] ensure: [base deleteAll].
