"EXPECT: ok 9"
"Indexed collections written to roots under the precondition model (phase 4, Task 8; rewritten in place
 from the merges onto indexed currents of indexed queries plan Task 4b, decision P4-17; rc6 spec R1, R11
 and section 9, 'What is retired'; decision P4-22; rc6 test_transactions.py
 test_concurrent_replacements_conflict_and_publish_nothing and test_blind_write_replaces_the_root, by
 indexed collection).

 (1)-(4) Two transactions blind-write one root (a new collection with one write, the root never read)
 whose current value is an indexed PBDictionary, PBSet, PBCountedSet or PBHashDictionary: the first
 commit replaces the root with its unlinked collection (R11), indexes and all, and the later one
 conflicts naming #root; no merge runs, so no extractor runs under the root lock (rc6 P-C). (5) Two
 transactions each write the root as a new dictionary with addIndex: of the same name: the later commit
 is PBConflictError naming the root, and it publishes nothing (rc6
 test_concurrent_replacements_conflict_and_publish_nothing). (6) A read-modify-write keeps the root's
 indexes, maintained by the mutators, every index equal to build: over the elements and validate
 passing; a concurrent read-modify-write of another key composes: its intentions are reapplied, every
 index maintained from keys computed in the caller (phase 4, Task 13; rc6 R24, R34; P4-41; before 0.6.0 it
 conflicted naming #whole).
 (7) A dictionary holding a vector index, written over an indexed root, replaces it with its own index
 (ruling IQ5a: the mutators maintain it as build:). (8) addIndex: and removeIndex: answer new versions
 and keep no log (the '@index_add' and '@index_remove' ops are retired with the merge). Spaces go to
 out/idx_merge (git ignores out/), a new directory per run."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_queries'.

| c dir space db entries agree person city age seed blind outcomes merged a b err before vector hnsw vspace emb
  root whole t |
c := Check new.
dir := 'out/idx_merge' asFileReference / ('run-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
dir ensureCreateDirectory.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'db'.
city := PBEqualityIndex name: 'by_city' path: 'city'.
age := PBRangeIndex name: 'by_age' path: 'age'.
root := [:n | PBUnit kind: #root root: n key: nil index: nil].
whole := [:n | PBUnit kind: #whole root: n key: nil index: nil].

"An index's entries in key order, a group's key as its order key (idx_collections.st)."
entries := [:index |
  | keys |
  keys := OrderedCollection new.
  PBAvl keysAndValuesDo: [:k :g | keys addLast: (PBKeys orderKey: k)] over: index groups.
  { keys asArray. (QData contents: index) collect: [:row |
    (row isArray and: [row first = 'group']) ifTrue: [{ row at: 2. row at: 4 }] ifFalse: [row]] }].
"true when every index of aCollection holds what build: of its elements holds and validate
 passes; otherwise what differs."
agree := [:aCollection |
  | problem |
  problem := nil.
  aCollection indexNames do: [:name |
    | index |
    index := aCollection getIndex: name.
    (entries value: index) = (entries value: (index empty build: aCollection)) ifFalse: [
      problem := name , ' differs from a rebuild']].
  problem isNil ifTrue: [
    problem := [aCollection validate. true] on: PBDBError do: [:e | e class name , ': ' , e messageText]].
  problem].
person := [:id :town :years | PBObject withAll: { 'id' -> id. 'city' -> town. 'age' -> years }].
seed := (1 to: 12) collect: [:i | person value: i value: (#('Oslo' 'Rome' 'Lima') at: i \\ 3 + 1) value: 20 + (i \\ 7)].

"The indexed roots, committed once."
db newTransactionDo: [:tr |
  | d s bag h |
  d := PBDictionary new. s := PBSet new. bag := PBCountedSet new. h := PBHashDictionary new.
  seed do: [:p |
    d := d setAt: (p at: 'id') value: p. s := s add: p. bag := (bag add: p) add: p. h := h setAt: (p at: 'id') value: p].
  { 'd' -> d. 's' -> s. 'b' -> bag. 'h' -> h } do: [:each |
    tr setRootObject: each key value: ((each value addIndex: city) addIndex: age)]].

"Two blind writers of root aName: aBlock value: transaction value: record answers the written
 value. Answers { outcome of A. outcome of B. the root read back }; B commits first."
blind := [:aName :aBlock |
  | ta tb ra rb |
  ta := db newTransaction.
  tb := db newTransaction.
  ta setRootObject: aName value: (aBlock value: ta value: (person value: 100 value: 'Kyiv' value: 41)).
  tb setRootObject: aName value: (aBlock value: tb value: (person value: 101 value: 'Oslo' value: 42)).
  rb := [tb commit. 'committed'] on: PBConflictError do: [:e | e return: e unit].
  ra := [ta commit. 'committed'] on: PBConflictError do: [:e | e return: e unit].
  { ra. rb. db newTransaction getRootObject: aName }].
outcomes := [:r | { r at: 1. r at: 2 }].

"(1)-(4)"
merged := blind value: 'd' value: [:tr :p | (tr newDictionary addIndex: city) setAt: (p at: 'id') value: p].
c that: 'blind writes onto an indexed PBDictionary: the later conflicts, the first replaced the root with its own indexes'
  is: { outcomes value: merged. (merged at: 3) keys asArray. (merged at: 3) indexNames. agree value: (merged at: 3) }
  equals: { { root value: 'd'. 'committed' }. #(101). #('by_city'). true }.
merged := blind value: 's' value: [:tr :p | tr newSet add: p].
c that: 'blind writes onto an indexed PBSet: the later conflicts, the first replaced the root'
  is: { outcomes value: merged. (merged at: 3) count. (merged at: 3) indexNames }
  equals: { { root value: 's'. 'committed' }. 1. #() }.
merged := blind value: 'b' value: [:tr :p | ((tr newCountedSet addIndex: age) add: p) add: p].
c that: 'blind writes onto an indexed PBCountedSet: the later conflicts, the first replaced the root'
  is: { outcomes value: merged. (merged at: 3) totalCount. (merged at: 3) indexNames. agree value: (merged at: 3) }
  equals: { { root value: 'b'. 'committed' }. 2. #('by_age'). true }.
merged := blind value: 'h' value: [:tr :p | tr newHashDictionary setAt: (p at: 'id') value: p].
c that: 'blind writes onto an indexed PBHashDictionary: the later conflicts, the first replaced the root'
  is: { outcomes value: merged. (merged at: 3) keys asArray. (merged at: 3) indexNames }
  equals: { { root value: 'h'. 'committed' }. #(101). #() }.

"(5) rc6 test_concurrent_replacements_conflict_and_publish_nothing."
db newTransactionDo: [:tr | tr setRootObject: 'r' value: tr newDictionary].
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'r' value: (a newDictionary addIndex: (PBEqualityIndex name: 'i' path: 'v')).
b setRootObject: 'r' value: (b newDictionary addIndex: (PBEqualityIndex name: 'i' path: 'v')).
a commit.
before := space storage readRoot pointer.
err := [b commit. nil] on: PBConflictError do: [:e | e return: e].
c that: 'rc6 test_concurrent_replacements_conflict_and_publish_nothing'
  is: { err isNil ifTrue: [nil] ifFalse: [err unit]. space storage readRoot pointer = before }
  equals: { root value: 'r'. true }.

"(6) A read-modify-write keeps the indexes; a concurrent one of another key composes."
db newTransactionDo: [:tr | tr setRootObject: 'p' value: (((seed inject: PBDictionary new into: [:acc :p |
  acc setAt: (p at: 'id') value: p]) addIndex: city) addIndex: age)].
db newTransactionDo: [:tr | tr setRootObject: 'p' value: (((tr getRootObject: 'p') setAt: 200 value: (person value: 200 value: 'Rome' value: 30)) removeAt: 1)].
merged := db newTransaction getRootObject: 'p'.
c that: 'a read-modify-write keeps the indexes, maintained by the mutators'
  is: { merged count. merged indexNames. (merged getIndex: 'by_city') count. agree value: merged }
  equals: { 12. #('by_age' 'by_city'). 12. true }.
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'p' value: ((a getRootObject: 'p') setAt: 300 value: (person value: 300 value: 'Oslo' value: 50)).
b setRootObject: 'p' value: ((b getRootObject: 'p') removeAt: 2).
b commit.
err := [a commit. nil] on: PBConflictError do: [:e | e return: e].
c that: 'a concurrent read-modify-write of another key of an indexed root composes, the indexes in step (Task 13)'
  is: { err isNil ifTrue: [nil] ifFalse: [err unit]. (db newTransaction getRootObject: 'p') count.
    agree value: (db newTransaction getRootObject: 'p') }
  equals: { nil. 12. true }.

"(7) A Dictionary indexed by the vector index of the conformance vector's 'hnsw' (its definition:
 addIndex: builds it over the dictionary's elements), written over the indexed root 'p'."
(dir / 'vector') ensureCreateDirectory.
'../conformance/vectors/database' asFileReference files do: [:f | f copyTo: dir / 'vector' / f basename].
vspace := PBObjectSpace storage: (PBFileStorage path: (dir / 'vector') pathString).
hnsw := ((vspace openDatabase: 'db') newTransaction getRootObject: 'hnsw') getIndex: 'hnsw'.
emb := [:anArray | PBObject withAll: { 'emb' -> (PBTuple withAll: anArray) }].
vector := ((((PBDictionary new addIndex: hnsw) setAt: 'a' value: (emb value: #(1 2))) setAt: 'b' value: (emb value: #(2 1)))
  setAt: 'c' value: (emb value: #(0.5 0.5))) setAt: 'd' value: (emb value: #(1 2 3)).
db newTransactionDo: [:tr | tr setRootObject: 'p' value: (vector removeAt: 'a')].
merged := db newTransaction getRootObject: 'p'.
c that: 'a dictionary holding a vector index replaces an indexed root, its index maintained as build: (ruling IQ5a)'
  is: { merged keys asArray. merged indexNames. (merged getIndex: 'hnsw') memberCount. (merged getIndex: 'hnsw') invalidCount.
    ((merged getIndex: 'hnsw') storeEntries collect: [:x | x key]) = (((merged getIndex: 'hnsw') empty build: merged) storeEntries collect: [:x | x key]).
    merged validate == merged }
  equals: { #('b' 'c' 'd'). #('hnsw'). 2. 1. true. true }.
vspace close.

"(8) Index definitions keep no log."
t := ((PBDictionary new addIndex: city) setAt: 1 value: (seed at: 1)) removeIndex: 'by_city'.
c that: 'addIndex: and removeIndex: answer new versions and keep no log'
  is: { t indexNames. t count. [t opLog. 'logged'] on: MessageNotUnderstood do: [:e | e return: 'no log'].
    [(PBList new addIndex: city) removeIndex: 'by_city'. 'ok'] value }
  equals: { #(). 1. 'no log'. 'ok' }.
space close.
c report displayNl.
