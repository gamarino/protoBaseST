"EXPECT: ok 15"
"Counters from concurrent actors: no lost update (phase 4, Task 11; ported from proto_db v2.0.0rc6
 tests/concurrency/test_counters.py, Task 5.2 of rc6; D26, R34).

 Each test starts several CounterActor actors on one database and has each run its share of
 PBDatabase >> run:retries:backoff: increments; every actor counts its own attempts and commits and
 answers them, and the driver waits on every actor's Future (no shared mutable state, no clock: the
 commits are ordered by the space's round runner and the conflicts they meet; a bound of 300 s on each
 Future is a failure report, never an ordering). The shares come from a seeded Random (seed 11), so a run
 is reproducible in its totals, not in its interleaving, which the operating system decides.

 The workloads are rc6's: a plain Integer root read and rewritten (its #root precondition conflicts and
 retries), the key 'n' of a PBDictionary root read and rewritten (the key's precondition), a
 PBCountedSet root receiving adds through its linked root (no precondition: every commit composes, not one
 conflicts), and the plain counter again under a second actor count. Each checks the exact total, one
 commit per increment and the version chain (one version per commit).

 Differences from rc6, recorded (decision P4-57): protoBaseST has no MemoryStorage and no durability
 choice (its PBFileStorage always syncs, rc6's default 'fsync'), so every workload runs once, on a
 PBFileStorage, and the 32 threads x 200 increments of rc6 are 6 actors with 120 increments in all (rc6's
 fsync test runs 8 x 50: here 8 actors with 400 in all); the RepeatedKeysDictionary workload is n/a
 (P4-10: a multimap stays read only)."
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

| c base rng space db hammer total results commits attempts read |
c := Check new.
base := FileSystem temp / ('pbst-precondition-counters-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
rng := Random seed: 11.
"Runs aWorkload from anActors actors sharing aTotal increments (the shares drawn from rng, each at least
 one), answering { total. commits. attempts }."
hammer := [:aWorkload :anActors :aTotal | | shares futures answers |
  shares := (1 to: anActors) collect: [:i | 1].
  aTotal - anActors timesRepeat: [| i | i := (rng next * anActors) truncated + 1. shares at: i put: (shares at: i) + 1].
  futures := shares collect: [:n | CounterActor new asActor run: n of: aWorkload in: db].
  answers := futures collect: [:f | [f waitWithin: 300000] on: TimeoutError do: [:e | e return: #(0 0)]].
  { shares inject: 0 into: [:a :b | a + b].
    answers inject: 0 into: [:a :b | a + b first].
    answers inject: 0 into: [:a :b | a + b last] }].
read := [:aBlock | db newTransactionDo: aBlock].
total := 300.

"rc6 test_plain_int_counter"
space := PBObjectSpace storage: (PBFileStorage path: (base / 'int') pathString).
db := space newDatabase: 'db'.
db newTransactionDo: [:tr | tr setRootObject: 'n' value: 0].
results := hammer value: #int: value: 6 value: total.
c that: 'rc6 test_plain_int_counter: the shares add up' is: results first equals: total.
c that: 'rc6 test_plain_int_counter' is: (read value: [:tr | tr getRootObject: 'n']) equals: total.
c that: 'rc6 test_plain_int_counter: one commit per increment' is: (results at: 2) equals: total.
c that: 'rc6 test_plain_int_counter: one version per commit' is: db history first version equals: 1 + total.
space close.

"rc6 test_dictionary_key_counter"
space := PBObjectSpace storage: (PBFileStorage path: (base / 'dictionary') pathString).
db := space newDatabase: 'db'.
db newTransactionDo: [:tr | tr setRootObject: 'c' value: ((tr newDictionary setAt: 'n' value: 0) setAt: 'other' value: 'kept')].
results := hammer value: #dictionary: value: 6 value: total.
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
results := hammer value: #hit: value: 6 value: total.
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

"rc6 test_plain_int_counter_with_fsync_durability (8 actors, 400 increments)"
space := PBObjectSpace storage: (PBFileStorage path: (base / 'fsync') pathString).
db := space newDatabase: 'db'.
db newTransactionDo: [:tr | tr setRootObject: 'n' value: 0].
results := hammer value: #int: value: 8 value: 400.
c that: 'rc6 test_plain_int_counter_with_fsync_durability' is: (read value: [:tr | tr getRootObject: 'n']) equals: 400.
c that: 'rc6 test_plain_int_counter_with_fsync_durability: one commit per increment' is: (results at: 2) equals: 400.
c that: 'rc6 test_plain_int_counter_with_fsync_durability: one version per commit' is: db history first version equals: 401.
c that: 'rc6 test_plain_int_counter_with_fsync_durability: the shares add up' is: results first equals: 400.
space close.

c report displayNl.
