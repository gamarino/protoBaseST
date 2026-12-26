"EXPECT: ok 16"
"Counters from concurrent actors: no lost update (phase 4, Task 11; ported from proto_db v2.0.0rc6
 tests/concurrency/test_counters.py, Task 5.2 of rc6; D26, R34).

 Each test starts several CounterActor actors on one database and has each run its share of
 PBDatabase >> run:retries:backoff: increments; every actor counts its own attempts and commits and
 answers them, and the driver waits on every actor's Future (no shared mutable state, no clock: the
 commits are ordered by the space's round runner and the conflicts they meet; a bound of 300 s on each
 Future is a failure report, never an ordering). Every actor runs the same share, as rc6's threads do
 (PER_THREAD), so a run is reproducible in its totals, not in its interleaving, which the operating system
 decides.

 The workloads are rc6's: a plain Integer root read and rewritten (its #root precondition conflicts and
 retries), the key 'n' of a PBDictionary root read and rewritten (the key's precondition), a
 PBCountedSet root receiving adds through its linked root (no precondition: every commit composes, not one
 conflicts), and the plain counter again under a second actor count. Each checks the exact total, one
 commit per increment and the version chain (one version per commit).

 Differences from rc6, recorded (decision P4-57): protoBaseST has no MemoryStorage and no durability
 choice (its PBFileStorage always syncs, rc6's default 'fsync'), so every workload runs once, on a
 PBFileStorage, and the 32 threads x 200 increments of rc6 are 32 actors x 10 (rc6's thread count, a
 smaller share: every commit syncs); rc6's fsync test runs at its own size, 8 actors x 50. The
 RepeatedKeysDictionary workload is n/a (P4-10: a multimap stays read only). rc6 test_transactions.py
 test_concurrent_counters_lose_no_update runs here too, at rc6's size and in its shape: 8 actors x 15 rounds,
 each round an Integer increment run then a counted set add run."
Import from: 'protobase'.
Import from: '_check'.

Object subclass: #CounterActor.
"Runs anInteger increments of aWorkload in aDatabase, each through run:retries:backoff:, answering
 { commits. attempts }."
CounterActor >> run: anInteger of: aWorkload in: aDatabase
  | attempts commits |
  attempts := 0.
  commits := 0.
  anInteger timesRepeat: [
    aDatabase run: [:tr |
      attempts := attempts + 1.
      self perform: aWorkload with: tr]
      retries: 100000 backoff: #(1 20).
    commits := commits + 1].
  ^ { commits. attempts }.
CounterActor >> int: tr
  tr setRootObject: 'n' value: (tr getRootObject: 'n') + 1.
CounterActor >> dictionary: tr
  | d |
  d := tr getRootObject: 'c'.
  tr setRootObject: 'c' value: (d setAt: 'n' value: (d getAt: 'n') + 1).
CounterActor >> hit: tr
  tr setRootObject: 'hits' value: ((tr getRootObject: 'hits') add: 'hit').
CounterActor >> hitC: tr
  tr setRootObject: 'c' value: ((tr getRootObject: 'c') add: 'hit').
"rc6 test_transactions.py test_concurrent_counters_lose_no_update: anInteger rounds, each an increment of the
 Integer root 'n' (int:) then an add to the counted set 'c' (hitC:), each its own run:, interleaved within the
 round as rc6's worker does; answers { commits. attempts }."
CounterActor >> rounds: anInteger in: aDatabase
  | commits attempts |
  commits := 0.
  attempts := 0.
  anInteger timesRepeat: [
    #(#int: #hitC:) do: [:workload | | r |
      r := self run: 1 of: workload in: aDatabase.
      commits := commits + r first.
      attempts := attempts + r last]].
  ^ { commits. attempts }.

| c base space db hammer actors share total results commits attempts read |
c := Check new.
base := FileSystem temp / ('pbst-precondition-counters-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
"Runs aWorkload from anActors actors, each running aShare increments (rc6's PER_THREAD), answering
 { total. commits. attempts }."
hammer := [:aWorkload :anActors :aShare | | shares futures answers |
  shares := (1 to: anActors) collect: [:i | aShare].
  futures := shares collect: [:n | CounterActor new asActor run: n of: aWorkload in: db].
  answers := futures collect: [:f | [f waitWithin: 300000] on: TimeoutError do: [:e | e return: #(0 0)]].
  { shares inject: 0 into: [:a :b | a + b].
    answers inject: 0 into: [:a :b | a + b first].
    answers inject: 0 into: [:a :b | a + b last] }].
read := [:aBlock | db newTransactionDo: aBlock].
actors := 32.
share := 10.
total := actors * share.

"rc6 test_plain_int_counter"
space := PBObjectSpace storage: (PBFileStorage path: (base / 'int') pathString).
db := space newDatabase: 'db'.
db newTransactionDo: [:tr | tr setRootObject: 'n' value: 0].
results := hammer value: #int: value: actors value: share.
c that: 'rc6 test_plain_int_counter: the shares add up' is: results first equals: total.
c that: 'rc6 test_plain_int_counter' is: (read value: [:tr | tr getRootObject: 'n']) equals: total.
c that: 'rc6 test_plain_int_counter: one commit per increment' is: (results at: 2) equals: total.
c that: 'rc6 test_plain_int_counter: one version per commit' is: db history first version equals: 1 + total.
space close.

"rc6 test_dictionary_key_counter"
space := PBObjectSpace storage: (PBFileStorage path: (base / 'dictionary') pathString).
db := space newDatabase: 'db'.
db newTransactionDo: [:tr | tr setRootObject: 'c' value: ((tr newDictionary setAt: 'n' value: 0) setAt: 'other' value: 'kept')].
results := hammer value: #dictionary: value: actors value: share.
c that: 'rc6 test_dictionary_key_counter'
  is: (read value: [:tr | ((tr getRootObject: 'c') items collect: [:p | p key -> p value]) asSortedCollection: [:p :q | p key <= q key]]) asArray
  equals: { 'n' -> total. 'other' -> 'kept' }.
c that: 'rc6 test_dictionary_key_counter: one commit per increment' is: (results at: 2) equals: total.
c that: 'rc6 test_dictionary_key_counter: one version per commit' is: db history first version equals: 1 + total.
space close.

"rc6 test_counted_set_linked_adds_compose_without_conflicts"
space := PBObjectSpace storage: (PBFileStorage path: (base / 'counted') pathString).
db := space newDatabase: 'db'.
db newTransactionDo: [:tr | tr setRootObject: 'hits' value: (tr newCountedSet add: 'seed')].
results := hammer value: #hit: value: actors value: share.
c that: 'rc6 test_counted_set_linked_adds_compose_without_conflicts'
  is: (read value: [:tr | | hits | hits := tr getRootObject: 'hits'.
    { hits countOf: 'hit'. hits countOf: 'seed'. hits totalCount. hits count }])
  equals: { total. 1. total + 1. 2 }.
c that: 'rc6 test_counted_set_linked_adds_compose_without_conflicts: one commit per increment' is: (results at: 2) equals: total.
c that: 'rc6 test_counted_set_linked_adds_compose_without_conflicts: no attempt conflicts'
  is: (results at: 3) - (results at: 2) equals: 0.
c that: 'rc6 test_counted_set_linked_adds_compose_without_conflicts: one version per commit'
  is: db history first version equals: 1 + total.
space close.

"rc6 test_plain_int_counter_with_fsync_durability (8 actors x 50, as rc6)"
space := PBObjectSpace storage: (PBFileStorage path: (base / 'fsync') pathString).
db := space newDatabase: 'db'.
db newTransactionDo: [:tr | tr setRootObject: 'n' value: 0].
results := hammer value: #int: value: 8 value: 50.
c that: 'rc6 test_plain_int_counter_with_fsync_durability' is: (read value: [:tr | tr getRootObject: 'n']) equals: 400.
c that: 'rc6 test_plain_int_counter_with_fsync_durability: one commit per increment' is: (results at: 2) equals: 400.
c that: 'rc6 test_plain_int_counter_with_fsync_durability: one version per commit' is: db history first version equals: 401.
c that: 'rc6 test_plain_int_counter_with_fsync_durability: the shares add up' is: results first equals: 400.
space close.

"rc6 test_transactions.py test_concurrent_counters_lose_no_update (8 actors x 15 rounds, as rc6)"
space := PBObjectSpace storage: (PBFileStorage path: (base / 'both') pathString).
db := space newDatabase: 'db'.
db newTransactionDo: [:tr | tr setRootObject: 'n' value: 0. tr setRootObject: 'c' value: tr newCountedSet].
results := ((1 to: 8) collect: [:i | CounterActor new asActor rounds: 15 in: db])
  collect: [:f | [f waitWithin: 300000] on: TimeoutError do: [:e | e return: #(0 0)]].
c that: 'rc6 test_concurrent_counters_lose_no_update'
  is: { read value: [:tr | tr getRootObject: 'n']. read value: [:tr | (tr getRootObject: 'c') countOf: 'hit'].
    results inject: 0 into: [:a :b | a + b first]. db history first version }
  equals: { 120. 120. 240. 241 }.
space close.

c report displayNl
] ensure: [base deleteAll].
