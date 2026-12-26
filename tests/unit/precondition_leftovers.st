"EXPECT: ok 7"
"A commit drops a leftover __intentLog (rc6 R55) and a __commitReport it does not write (rc6 D77)
 (phase 4, Task 8; proto_db v2.0.0rc6 transactions.py _applied_maps :4734-4751; ported from
 tests/unit/test_intents_removed.py test_space_with_intent_log_root_opens_and_reads and
 test_leftover_intent_log_dropped_on_next_commit).

 protoBaseST never had the intents mode and writes no commit report: both roots reach a protoBaseST space
 only from another writer. Here they are planted by a commit through a test-only extension of
 PBTransaction (this file's _plantReserved:value:, which bypasses the '__' refusal), as a writer that
 holds them would leave them. The space opens and reads with them; the next commit that writes drops
 both, and a root it writes is kept. tests/interop/leftover_reserved_rc6.sh reads the same space back with
 proto_db rc6."
Import from: 'protobase'.
Import from: '_check'.

"Test only: records aValue as a write of the reserved root aName, as a writer of an older release would
 have written it."
PBTransaction >> _plantReserved: aName value: aValue
  bookkeeping swap: [:st | st checkActive withWrite: aName value: aValue].

| c base space db t names |
c := Check new.
base := FileSystem temp / ('pbst-precondition-leftovers-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space newDatabase: 'db'.
names := [db _currentRoot objects keys asArray].
db newTransactionDo: [:x |
  x setRootObject: 'plain' value: 1.
  x _plantReserved: '__intentLog' value: (x newList appendLast: 'an intent').
  x _plantReserved: '__commitReport' value: (x newList appendLast: 'a report')].
c that: 'both leftovers are stored' is: names value equals: #('__commitReport' '__intentLog' 'plain').
space close.

"test_space_with_intent_log_root_opens_and_reads"
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space openDatabase: 'db'.
t := db newTransaction.
c that: 'rc6 test_space_with_intent_log_root_opens_and_reads'
  is: { (names value includes: '__intentLog'). t getRootObject: 'plain' } equals: { true. 1 }.
t abort.

"A commit with nothing to publish leaves them (it publishes nothing)."
db newTransactionDo: [:x | x getRootObject: 'plain'].
c that: 'a read-only commit drops nothing' is: names value equals: #('__commitReport' '__intentLog' 'plain').

"test_leftover_intent_log_dropped_on_next_commit, and __commitReport (D77)"
db newTransactionDo: [:x | x setRootObject: 'x' value: 1].
c that: 'rc6 test_leftover_intent_log_dropped_on_next_commit'
  is: { (names value includes: '__intentLog'). names value includes: 'x' } equals: { false. true }.
c that: 'a commit without a report drops __commitReport' is: (names value includes: '__commitReport') equals: false.
c that: 'the other roots stay' is: names value equals: #('plain' 'x').
space close.

space := PBObjectSpace storage: (PBFileStorage path: base pathString).
c that: 'the space reopens after the drop' is: ((space openDatabase: 'db') newTransaction getRootObject: 'x') equals: 1.
space close.
c report displayNl
] ensure: [base deleteAll].
