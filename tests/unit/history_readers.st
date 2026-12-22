"EXPECT: ok 3"
"Readers of an old root and of history while writers commit (plan phase 3, Task 15; rc6
 tests/concurrency/test_history_readers.py::test_readers_walk_history_while_writers_commit, cache 0 and 16).
 Three writer actors commit 60 times each (version v, counted from the setup commit, holds n = v, the dictionary
 entry d[v \\ 50] = v and the mutable cell m = v), while four reader actors, until the writers are done and for at
 least two rounds:

 - read again the transaction opened before the writers started: its root object never changes, and its root
   still holds its version's invariant;
 - walk previous back from a fresh transaction's root, up to 40 versions, checking each version's invariant and
   that each link loads the version before;
 - every fourth round, list the history and read the mutable cell of the ten newest versions.

 The writers acknowledge every commit; the final version holds n = 180 and a walk of 40 versions. With a cache of
 16 entries the storage holds at most 16 and its cache missed more than 50 times 16 lookups (PBFileStorage >>
 atomCacheMisses, rc6's atom_cache_stats()['misses']): the loaded forms the readers followed were evicted again and
 again; with no cache there are no statistics (nil, rc6's None). The sizes and misses are printed. A reader
 finishes when it reads n = 180 in a fresh transaction, which only the writers' last commit writes: rc6's 'done'
 event. The temporary directory is removed by the test's own ensure block."
Import from: 'protobase'.
Import from: '_check'.

Object subclass: #HistoryReaders.

"Version v of the workload, counted from aBase: n = v, d at v \\ 50 = v (or v = 0), m = v."
HistoryReaders class >> holds: aRoot base: aBase
  | v |
  v := aRoot version - aBase.
  ^ (aRoot objects getAt: 'n') = v
    and: [(v = 0 or: [((aRoot objects getAt: 'd') getAt: v \\ 50) = v])
      and: [(aRoot mutables getAt: 'm') = v]].

"aRoot and up to 40 predecessors down to aBase, each holding its invariant and linking the version before:
 { all held. count }."
HistoryReaders class >> walk: aRoot base: aBase
  | root seen ok |
  root := aRoot.
  seen := 0.
  ok := true.
  [root notNil and: [root version >= aBase and: [seen < 40]]] whileTrue: [ | previous |
    ok := ok and: [self holds: root base: aBase].
    previous := root previous.
    ok := ok and: [previous isNil or: [previous version = (root version - 1)]].
    root := previous.
    seen := seen + 1].
  ^ { ok. seen }.

"60 commits of the workload, retried: the number acknowledged."
HistoryReaders >> write: aDatabase
  | acked |
  acked := 0.
  60 timesRepeat: [
    aDatabase run: [:tr | | n |
      n := (tr getRootObject: 'n') + 1.
      tr setRootObject: 'n' value: n.
      tr setRootObject: 'd' value: ((tr getRootObject: 'd') setAt: n \\ 50 value: n).
      tr setMutable: 'm' value: n] retries: 10000.
    acked := acked + 1].
  ^ acked.

"Rounds until a fresh transaction reads aFinal (and at least two): { all checks held. rounds. versions checked }."
HistoryReaders >> read: aDatabase old: anOld oldRoot: anOldRoot oldValue: anOldValue base: aBase final: aFinal
  | ok rounds checked finished |
  ok := true.
  rounds := 0.
  checked := 0.
  finished := false.
  [finished not or: [rounds < 2]] whileTrue: [ | entry walk |
    ok := ok and: [(anOld getRootObject: 'n') = anOldValue and: [HistoryReaders holds: anOldRoot base: aBase]].
    aDatabase newTransactionDo: [:tr |
      finished := (tr getRootObject: 'n') = aFinal].
    entry := aDatabase history first.
    walk := HistoryReaders walk: entry _root base: aBase.
    ok := ok and: [walk first].
    checked := checked + walk last.
    rounds \\ 4 = 0 ifTrue: [
      | history |
      history := aDatabase history.
      (history first: (10 min: history size)) do: [:h |
        h version >= aBase ifTrue: [ok := ok and: [(h getMutable: 'm') = (h version - aBase)]]]].
    rounds := rounds + 1].
  ^ { ok. rounds. checked }.

| c base results |
c := Check new.
base := (OSProcess command: 'mktemp -d') trimSeparators.
results := OrderedCollection new.
[
#(0 16) do: [:cache | | storage space db first old oldRoot oldValue writers readers acked reads walk final |
  storage := PBFileStorage path: base , '/s' , cache printString atomCacheEntries: cache.
  space := PBObjectSpace storage: storage.
  db := space newDatabase: 'db'.
  db run: [:tr | tr setRootObject: 'n' value: 0. tr setRootObject: 'd' value: tr newDictionary. tr newMutable: 'm' value: 0].
  first := db history first version.
  old := db newTransaction.
  oldRoot := db history first _root.
  oldValue := old getRootObject: 'n'.
  writers := (1 to: 3) collect: [:i | HistoryReaders new asActor write: db].
  readers := (1 to: 4) collect: [:i |
    HistoryReaders new asActor read: db old: old oldRoot: oldRoot oldValue: oldValue base: first final: 180].
  acked := writers inject: 0 into: [:sum :f | sum + f wait].
  reads := readers collect: [:f | f wait].
  old abort.
  db newTransactionDo: [:tr |
    walk := HistoryReaders walk: db history first _root base: first.
    final := { tr getRootObject: 'n'. walk first. walk last }].
  results add: { { acked. reads allSatisfy: [:r | r first and: [(r at: 2) >= 2]] }. final. { storage atomCacheSize. storage atomCacheMisses } }.
  space close].
c that: 'rc6 test_readers_walk_history_while_writers_commit[0, 16]: every commit acknowledged; every reader''s checks held, each at least two rounds; the cache of 16 missed more than 50 times 16'
  is: { (results collect: [:r | r first]) asArray. ((results at: 2) last last ifNil: [0]) > (50 * 16) }
  equals: { #(#(180 true) #(180 true)). true }.
c that: 'rc6 test_readers_walk_history_while_writers_commit[0, 16]: the final version holds n = 180, and a walk reads 40 versions'
  is: (results collect: [:r | r at: 2]) asArray equals: #(#(180 true 40) #(180 true 40)).
('atom cache size and misses, cache 0 and 16: ' , (results collect: [:r | r last]) asArray printString) displayNl.
c that: 'rc6 test_readers_walk_history_while_writers_commit[0, 16]: no cache has no statistics; the cache of 16 holds at most 16 and missed more than 50 times 16'
  is: (results collect: [:r | | size misses |
    size := r last first.
    misses := r last last.
    misses isNil ifTrue: [{ size. nil }] ifFalse: [{ size <= 16. misses > (50 * 16) }]]) asArray
  equals: #(#(0 nil) #(true true)).
c report displayNl]
  ensure: [(FileReference path: base) deleteAll].
