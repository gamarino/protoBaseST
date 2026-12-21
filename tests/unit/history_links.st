"EXPECT: ok 7"
"History reads through the links a root keeps to the root it replaced (plan phase 3, Task 15; rc6
 tests/unit/test_history_links.py, the three tests that read a stored history rather than Python's live objects).
 A database root links its predecessor by pointer (PBDatabaseRoot >> previous answers a fresh unloaded stub on
 each call, D53), so history lives in the segments, never in memory; these checks read it back through a file
 storage whose atom cache holds no entry, or 50, under 600 and 500 commits, as rc6's do:

 - test_the_stored_form_is_unchanged: a root's stored state holds exactly objects, mutables, previous, version,
   committed_at and origin; previous is a reference to the predecessor's pointer; origin is 16 bytes, the same in
   the predecessor.
 - test_a_reader_holding_an_old_root_reads_it_after_eviction: a transaction opened before 593 further commits and a
   change of the dictionary it holds still reads its own version's root object, every entry of its dictionary and
   its mutable cell; a new transaction reads the change.
 - test_as_of_reads_walk_previous_after_eviction: from the newest root, the walk of previous down to version 1
   reads at each version the root object and the mutable cell that version wrote (500 versions), and the history
   lists versions 501 to 0, each with its mutable cell.

 The temporary directory is removed by the test's own ensure block."
Import from: 'protobase'.
Import from: '_check'.

| c base spaceAt commit space db root state previous old d entries seen walked oldReads newReads walks histories |
c := Check new.
base := (OSProcess command: 'mktemp -d') trimSeparators.
"A space over a file storage in base/aName with an atom cache of aCache entries, its database 'db' created and its
 mutable cell 'm' set to 0 (rc6 _space, kind file)."
spaceAt := [:aName :aCache | | s |
  s := PBObjectSpace storage: (PBFileStorage path: base , '/' , aName atomCacheEntries: aCache).
  s newDatabase: 'db'.
  (s openDatabase: 'db') run: [:tr | tr newMutable: 'm' value: 0].
  s].
"rc6 _commit: the root object 'n' set to i and the mutable cell 'm' to i * 10."
commit := [:aDatabase :i | aDatabase run: [:tr | tr setRootObject: 'n' value: i. tr setMutable: 'm' value: i * 10]].
[
"--- test_the_stored_form_is_unchanged ---"
space := spaceAt value: 'stored' value: 1000.
db := space openDatabase: 'db'.
commit value: db value: 1.
root := db history first _root.
state := root state.
previous := root previous.
c that: 'rc6 test_the_stored_form_is_unchanged: the stored fields of a database root'
  is: (state keys asArray collect: [:k | k asString]) asSortedCollection asArray
  equals: #('committed_at' 'mutables' 'objects' 'origin' 'previous' 'version').
c that: 'rc6 test_the_stored_form_is_unchanged: previous is a reference to the predecessor''s pointer'
  is: { (state at: 'previous') pointer = previous pointer. previous version } equals: { true. root version - 1 }.
c that: 'rc6 test_the_stored_form_is_unchanged: origin is 16 bytes, carried unchanged into the predecessor'
  is: { root origin class. root origin size. previous origin = root origin } equals: { ByteArray. 16. true }.
space close.

"--- test_a_reader_holding_an_old_root_reads_it_after_eviction, the atom cache at 0 and at 50 ---"
oldReads := OrderedCollection new.
newReads := OrderedCollection new.
#(0 50) do: [:cache |
  space := spaceAt value: 'reader' , cache printString value: cache.
  db := space openDatabase: 'db'.
  db run: [:tr | | dict |
    dict := tr newDictionary.
    0 to: 299 do: [:k | dict := dict setAt: k value: k].
    tr setRootObject: 'd' value: dict].
  commit value: db value: 7.
  old := db newTransaction.
  8 to: 599 do: [:i | commit value: db value: i].
  db run: [:tr | tr setRootObject: 'd' value: ((tr getRootObject: 'd') setAt: 5 value: 'changed')].
  d := old getRootObject: 'd'.
  oldReads add: { old getRootObject: 'n'. ((0 to: 299) collect: [:k | d getAt: k]) asArray = (0 to: 299) asArray.
    old getMutable: 'm' }.
  old abort.
  db newTransactionDo: [:tr | newReads add: ((tr getRootObject: 'd') getAt: 5)].
  space close].
c that: 'rc6 test_a_reader_holding_an_old_root_reads_it_after_eviction[0, 50]: its root object, every entry of its dictionary and its mutable cell'
  is: oldReads asArray equals: #(#(7 true 70) #(7 true 70)).
c that: 'rc6 test_a_reader_holding_an_old_root_reads_it_after_eviction[0, 50]: a new transaction reads the change'
  is: newReads asArray equals: #('changed' 'changed').

"--- test_as_of_reads_walk_previous_after_eviction, the atom cache at 0 and at 50 ---"
walks := OrderedCollection new.
histories := OrderedCollection new.
#(0 50) do: [:cache |
  space := spaceAt value: 'asof' , cache printString value: cache.
  db := space openDatabase: 'db'.
  1 to: 500 do: [:i | commit value: db value: i].
  root := db history first _root.
  seen := 0.
  walked := true.
  [root version > 1] whileTrue: [
    walked := walked and: [(root objects getAt: 'n') = (root version - 1)
      and: [(root mutables getAt: 'm') = ((root version - 1) * 10)]].
    root := root previous.
    seen := seen + 1].
  walks add: { walked. seen }.
  entries := db history.
  histories add: { (entries collect: [:e | e version]) asArray = (501 to: 0 by: -1) asArray.
    ((entries allButLast collect: [:e | e getMutable: 'm']) asArray) = ((500 to: 0 by: -1) collect: [:v | v * 10]) asArray }.
  space close].
c that: 'rc6 test_as_of_reads_walk_previous_after_eviction[0, 50]: each version''s root object and mutable cell, down to version 1'
  is: walks asArray equals: #(#(true 500) #(true 500)).
c that: 'rc6 test_as_of_reads_walk_previous_after_eviction[0, 50]: the history lists versions 501 to 0, each with its mutable cell'
  is: histories asArray equals: #(#(true true) #(true true)).
c report displayNl]
  ensure: [(FileReference path: base) deleteAll].
