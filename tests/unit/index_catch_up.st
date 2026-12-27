"EXPECT: ok 68"
"The catch-up of an index definition change (phase 4, Task 14; proto_db v2.0.0rc6 spec R69, R26, R29, A-5,
 R64, R65, P-C; ported from tests/unit/test_index_catch_up.py).

 A transaction whose only operations on a collection root are addIndex: and removeIndex:, and that recorded
 no other read of it, does not fail because the collection changed: the commit's pre-pass diffs the base
 against the last published root R0, applies the changed elements to the index under construction (the
 extractors run there, in the caller, outside the space root), expects R0's collection in the #whole unit,
 and repeats with a newer published root at most PBReadLog indexCatchUpRounds (3) times. Under the space
 root the #whole unit compares against the last caught-up value: any change since is a conflict (no
 catch-up under the root).

 Interleavings are forced with seams (CatchUpSpace: an action before each read of the published root the
 pre-pass makes, PBObjectSpace >> _publishedRecordFor:, and an action after the next commit's pre-pass and
 before it is queued; CatchUpDatabase: actions before the next transaction starts), never with clocks.
 Every case runs with the delta verification on (rc6 _VERIFY_DELTA, PBDatabase >> verifyDelta: true), in the
 standalone mode (rc6's own fixture is a standalone space).

 protoBaseST's RepeatedKeysDictionary stays read only (P4-10): the RepeatedKeysDictionary case of
 test_catch_up_every_collection_kind has no counterpart (the six other kinds are ported). The cost check of
 test_catch_up_applies_the_diff_not_a_rebuild counts the extractor's calls in the commit, as rc6 does.
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function."
Import from: 'protobase'.
Import from: '_check'.

"=== the seams ===
 onPublished: aBlock runs aBlock before each read of the published root a commit's pre-pass makes, while
 armed (aBlock's own commits read it unhooked: the hook is disarmed while it runs); publishedCalls counts
 the actions run; stopPublished ends the hook. before: aBlock runs aBlock once, after the next commit's
 pre-pass and before that commit is queued (rc6 before_lock_step). The state is the space's own Atoms."
PBObjectSpace subclass: #CatchUpSpace instanceVariableNames: 'hook pending'.
CatchUpSpace >> onPublished: aBlock
  hook isNil ifTrue: [hook := Atom on: nil].
  hook swap: [:old | { aBlock. true. 0 }].
CatchUpSpace >> publishedCalls
  ^ (hook isNil or: [hook value isNil]) ifTrue: [0] ifFalse: [hook value at: 3].
CatchUpSpace >> stopPublished
  hook isNil ifFalse: [hook swap: [:old | nil]].
CatchUpSpace >> _publishedRecordFor: aTransaction
  | state run |
  run := false.
  hook isNil ifFalse: [
    hook swap: [:old |
      state := old.
      (old notNil and: [old at: 2]) ifTrue: [run := true. { old first. false. (old at: 3) + 1 }] ifFalse: [old]]].
  run ifTrue: [[state first value] ensure: [
    hook swap: [:old | old isNil ifTrue: [nil] ifFalse: [{ old first. true. old at: 3 }]]]].
  ^ super _publishedRecordFor: aTransaction.
CatchUpSpace >> before: aBlock
  pending isNil ifTrue: [pending := Atom on: nil].
  pending swap: [:old | aBlock].
CatchUpSpace >> _commitEntry: anEntry
  | action |
  (anEntry transaction notNil and: [pending notNil]) ifTrue: [
    action := nil.
    pending swap: [:old | action := old. nil].
    action isNil ifFalse: [action value]].
  ^ super _commitEntry: anEntry.

"A database whose next transaction runs the actions queued by beforeNext: first (rc6 replaces
 db.new_transaction, which Database.run calls with the run's attribution, D75): the retry of a run: starts
 after them. The seam is newTransactionAttributedTo:, the one entry every transaction starts through
 (newTransaction and run: both call it, P5-27 (4)), as rc6's replaced new_transaction(**kwargs) is."
PBDatabase subclass: #CatchUpDatabase instanceVariableNames: 'queued'.
CatchUpDatabase >> beforeNext: aBlock
  queued isNil ifTrue: [queued := Atom on: #()].
  queued swap: [:old | old copyWith: aBlock].
CatchUpDatabase >> newTransactionAttributedTo: anAttribution
  | actions |
  queued isNil ifFalse: [
    actions := #().
    queued swap: [:old | actions := old. #()].
    actions do: [:each | each value]].
  ^ super newTransactionAttributedTo: anAttribution.

| c base n newSpace space db whole defs elementIndex uniqueIndex seed committed read lookup indexMatches
  conflict a e calls tens writes rounds left trace attempts kinds outcome swaps vectorIndexes vectorKinds vector
  fresh ok heldFree inLock tr bad keeps names catchUps |
c := Check new.
base := FileSystem temp / ('pbst-index-catch-up-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
n := Atom on: 0.
"A new standalone space with the database db (a CatchUpDatabase), the delta verification on."
newSpace := [| i s |
  n swap: [:old | i := old + 1. i].
  s := CatchUpSpace storage: (PBFileStorage path: (base / ('s' , i printString)) pathString).
  s newDatabase: 'db'.
  space := s.
  db := CatchUpDatabase basicNew _setSpace: s name: 'db'.
  db verifyDelta: true.
  s].
whole := [:r | PBUnit kind: #whole root: r key: nil index: nil].
defs := [:r | PBUnit kind: #indexDefs root: r key: nil index: nil].
elementIndex := [:name | PBEqualityIndex name: name keySpec: PBKeySpec element].
uniqueIndex := [PBEqualityIndex name: 'u' keySpec: PBKeySpec element unique: true].
"seed: the root d, a Dictionary of the pairs, with anIndexOrNil added after them."
seed := [:anIndexOrNil :pairs | db run: [:x | | d |
  d := x newDictionary.
  pairs do: [:p | d := d setAt: p key value: p value].
  anIndexOrNil isNil ifFalse: [d := d addIndex: anIndexOrNil].
  x setRootObject: 'd' value: d]].
"committed: aBlock (collection -> new version) on the root aName in a transaction of its own."
committed := [:aName :aBlock | db run: [:x | x setRootObject: aName value: (aBlock value: (x getRootObject: aName))]].
read := [:aName :aBlock | db newTransactionDo: [:x | aBlock value: (x getRootObject: aName)]].
"The sorted elements an equality lookup of aValue answers, planned on aCollection (rc6 lookup)."
lookup := [:aCollection :aValue |
  ((PBPlanner plan: aCollection where: (PBTerm path: nil op: '==' value: aValue) orderBy: nil limit: nil offset: 0)
    execute asArray) sort: [:x :y | x printString <= y printString]].
"rc6 assert_index_matches: the index validates against the elements and finds each one."
indexMatches := [:aCollection :aName | | elements |
  elements := aCollection elements.
  [(aCollection getIndex: aName) validate: elements.
   elements allSatisfy: [:each | (lookup value: aCollection value: each) includes: each]]
    on: Error do: [:err | err return: err messageText]].
"The unit of the conflict aTr's commit signals, or 'no conflict'."
conflict := [:aTr | [aTr commit. 'no conflict'] on: PBConflictError do: [:err | err return: err unit]].
"The calls of the extractor 'tests.index_catch_up.tens': { in a round. the space root held } per call."
calls := Atom on: #().
PBKeySpec registerExtractor: 'tests.index_catch_up.tens' block: [:v |
  calls swap: [:old | old copyWith: { space _inRound. PBRootHeld isHeld }].
  v // 10] version: nil.
tens := [:name | PBEqualityIndex name: name keySpec: (PBKeySpec extractor: 'tests.index_catch_up.tens')].
heldFree := [calls value notEmpty and: [(calls value anySatisfy: [:call | call first or: [call last]]) not]].
"The catch-up rounds a trace holds, and whether any ran with the space root held."
catchUps := [:aTrace | (aTrace ifNil: [#()]) select: [:t | t first == #catchUp]].
inLock := [:aTrace | (catchUps value: aTrace) anySatisfy: [:t | t last ~~ false]].

"--- the brief's tests ---"

"test_add_index_survives_concurrent_writes"
newSpace value.
seed value: nil value: { 'a' -> 1. 'b' -> 2. 'c' -> 3 }.
a := db newTransaction.
a setRootObject: 'd' value: ((a getRootObject: 'd') addIndex: (elementIndex value: 'e')).
committed value: 'd' value: [:d | d setAt: 'x' value: 10].
committed value: 'd' value: [:d | d setAt: 'a' value: 11].
committed value: 'd' value: [:d | d removeAt: 'b'].
space _traceCommits: true.
c that: 'rc6 test_add_index_survives_concurrent_writes: the commit catches up' is: (conflict value: a) equals: 'no conflict'.
trace := space _commitTrace.
space _traceCommits: false.
c that: 'rc6 test_add_index_survives_concurrent_writes: the catch-up ran in the pre-pass, outside the space root'
  is: { (catchUps value: trace) size. inLock value: trace. trace anySatisfy: [:t | t first == #candidate] }
  equals: #(1 false true).
c that: 'rc6 test_add_index_survives_concurrent_writes: the content'
  is: (read value: 'd' value: [:d | | out | out := OrderedCollection new. d keysAndValuesDo: [:k :v | out add: k -> v]. out asArray])
  equals: { 'a' -> 11. 'c' -> 3. 'x' -> 10 }.
c that: 'rc6 test_add_index_survives_concurrent_writes: the index'
  is: (read value: 'd' value: [:d | { d indexNames. indexMatches value: d value: 'e'. lookup value: d value: 1.
    lookup value: d value: 2 }])
  equals: { #('e'). true. #(). #() }.
space close.

"test_add_index_with_prior_read_does_not_catch_up"
newSpace value.
seed value: nil value: { 'a' -> 1. 'b' -> 2 }.
a := db newTransaction.
e := a getRootObject: 'd'.
c that: 'rc6 test_add_index_with_prior_read_does_not_catch_up: the read' is: (e getAt: 'a') equals: 1.
a setRootObject: 'd' value: (e addIndex: (elementIndex value: 'e')).
committed value: 'd' value: [:d | d setAt: 'x' value: 10].
c that: 'rc6 test_add_index_with_prior_read_does_not_catch_up: the whole collection conflicts'
  is: (conflict value: a) equals: (whole value: 'd').
c that: 'rc6 test_add_index_with_prior_read_does_not_catch_up: no index published'
  is: (read value: 'd' value: [:d | d indexNames]) equals: #().
space close.

"test_catch_up_round_limit_then_conflict: every read of the published root by the pre-pass finds a newer
 commit; after three rounds the commit conflicts on the whole collection."
newSpace value.
seed value: nil value: { 'a' -> 1 }.
a := db newTransaction.
a setRootObject: 'd' value: ((a getRootObject: 'd') addIndex: (elementIndex value: 'e')).
writes := Atom on: 0.
space onPublished: [| w | writes swap: [:old | w := old. old + 1].
  committed value: 'd' value: [:d | d setAt: 'w' , w printString value: 5]].
space _traceCommits: true.
outcome := [a commit. 'no conflict'] on: PBConflictError do: [:err | err return: { err unit. err messageText }].
trace := space _commitTrace.
space _traceCommits: false.
c that: 'rc6 test_catch_up_round_limit_then_conflict: the whole collection conflicts, rc6''s text'
  is: outcome
  equals: { whole value: 'd'. 'Root ''d'' of database ''db'' was changed by concurrent commits through 3 catch-up rounds of its index definition change (unit WHOLE)' }.
c that: 'rc6 test_catch_up_round_limit_then_conflict: INDEX_CATCH_UP_ROUNDS rounds, INDEX_CATCH_UP_ROUNDS + 1 reads of the published root'
  is: { PBReadLog indexCatchUpRounds. (catchUps value: trace) size. space publishedCalls. inLock value: trace }
  equals: #(3 3 4 false).
space stopPublished.
c that: 'rc6 test_catch_up_round_limit_then_conflict: no index published'
  is: (read value: 'd' value: [:d | d indexNames]) equals: #().
space close.

"--- R69 beyond the brief's names ---"

"test_catch_up_round_limit_not_reached_commits"
newSpace value.
seed value: nil value: { 'a' -> 1 }.
a := db newTransaction.
a setRootObject: 'd' value: ((a getRootObject: 'd') addIndex: (elementIndex value: 'e')).
left := Atom on: #('w0' 'w1' 'w2').
space onPublished: [| name |
  left swap: [:old | old isEmpty ifTrue: [name := nil. old] ifFalse: [name := old last. old allButLast]].
  name isNil ifFalse: [committed value: 'd' value: [:d | d setAt: name value: 5]]].
c that: 'rc6 test_catch_up_round_limit_not_reached_commits: the commit catches up' is: (conflict value: a) equals: 'no conflict'.
space stopPublished.
c that: 'rc6 test_catch_up_round_limit_not_reached_commits: the keys and the index'
  is: (read value: 'd' value: [:d | { d keys asArray. indexMatches value: d value: 'e' }])
  equals: { #('a' 'w0' 'w1' 'w2'). true }.
space close.

"test_add_index_with_prior_write_does_not_catch_up"
newSpace value.
seed value: nil value: { 'a' -> 1. 'b' -> 2 }.
a := db newTransaction.
a setRootObject: 'd' value: (((a getRootObject: 'd') setAt: 'n' value: 7) addIndex: (elementIndex value: 'e')).
committed value: 'd' value: [:d | d setAt: 'x' value: 10].
c that: 'rc6 test_add_index_with_prior_write_does_not_catch_up' is: (conflict value: a) equals: (whole value: 'd').
space close.

"test_read_after_add_index_does_not_catch_up"
newSpace value.
seed value: nil value: { 'a' -> 1. 'b' -> 2 }.
a := db newTransaction.
e := a getRootObject: 'd'.
a setRootObject: 'd' value: (e addIndex: (elementIndex value: 'e')).
c that: 'rc6 test_read_after_add_index_does_not_catch_up: the read' is: (e elements asArray sort: [:x :y | x <= y]) equals: #(1 2).
committed value: 'd' value: [:d | d setAt: 'x' value: 10].
c that: 'rc6 test_read_after_add_index_does_not_catch_up' is: (conflict value: a) equals: (whole value: 'd').
space close.

"test_remove_index_survives_concurrent_writes"
newSpace value.
seed value: (elementIndex value: 'e') value: { 'a' -> 1. 'b' -> 2 }.
a := db newTransaction.
a setRootObject: 'd' value: ((a getRootObject: 'd') removeIndex: 'e').
committed value: 'd' value: [:d | (d setAt: 'x' value: 10) removeAt: 'a'].
c that: 'rc6 test_remove_index_survives_concurrent_writes: the commit catches up' is: (conflict value: a) equals: 'no conflict'.
c that: 'rc6 test_remove_index_survives_concurrent_writes'
  is: (read value: 'd' value: [:d | | out | out := OrderedCollection new. d keysAndValuesDo: [:k :v | out add: k -> v].
    { out asArray. d indexNames }])
  equals: { { 'b' -> 2. 'x' -> 10 }. #() }.
space close.

"test_catch_up_keeps_other_indexes_of_the_newer_state"
newSpace value.
seed value: (elementIndex value: 'old') value: { 'a' -> 1. 'b' -> 2 }.
a := db newTransaction.
a setRootObject: 'd' value: ((((a getRootObject: 'd') addIndex: (elementIndex value: 'e')) removeIndex: 'old')
  addIndex: (elementIndex value: 'old')).
committed value: 'd' value: [:d | (d setAt: 'x' value: 10) removeAt: 'a'].
c that: 'rc6 test_catch_up_keeps_other_indexes_of_the_newer_state: the commit catches up' is: (conflict value: a) equals: 'no conflict'.
c that: 'rc6 test_catch_up_keeps_other_indexes_of_the_newer_state'
  is: (read value: 'd' value: [:d | { d indexNames. indexMatches value: d value: 'e'. indexMatches value: d value: 'old' }])
  equals: { #('e' 'old'). true. true }.
space close.

"test_catch_up_conflicts_on_a_concurrent_index_definition_change"
newSpace value.
seed value: nil value: { 'a' -> 1 }.
a := db newTransaction.
a setRootObject: 'd' value: ((a getRootObject: 'd') addIndex: (elementIndex value: 'e')).
committed value: 'd' value: [:d | d addIndex: (elementIndex value: 'other')].
c that: 'rc6 test_catch_up_conflicts_on_a_concurrent_index_definition_change' is: (conflict value: a) equals: (defs value: 'd').
space close.

"test_catch_up_root_changed_under_the_lock_conflicts: the catch-up runs in the pre-pass only; a change of
 the collection between the pre-pass and the lock step fails the #whole unit by delta validation."
newSpace value.
seed value: nil value: { 'a' -> 1 }.
a := db newTransaction.
a setRootObject: 'd' value: ((a getRootObject: 'd') addIndex: (elementIndex value: 'e')).
committed value: 'd' value: [:d | d setAt: 'x' value: 10].
space before: [committed value: 'd' value: [:d | d setAt: 'y' value: 11]].
space _traceCommits: true.
c that: 'rc6 test_catch_up_root_changed_under_the_lock_conflicts' is: (conflict value: a) equals: (whole value: 'd').
trace := space _commitTrace.
space _traceCommits: false.
c that: 'rc6 test_catch_up_root_changed_under_the_lock_conflicts: caught up in the pre-pass, decided by the diff, no catch-up under the root'
  is: { (catchUps value: trace) size. inLock value: trace. trace anySatisfy: [:t | t first == #delta] }
  equals: #(1 false true).
c that: 'rc6 test_catch_up_root_changed_under_the_lock_conflicts: no index published'
  is: (read value: 'd' value: [:d | d indexNames]) equals: #().
space close.

"test_catch_up_other_root_changed_under_the_lock_commits"
newSpace value.
seed value: nil value: { 'a' -> 1 }.
db run: [:x | x setRootObject: 'other' value: x newDictionary].
a := db newTransaction.
a setRootObject: 'd' value: ((a getRootObject: 'd') addIndex: (elementIndex value: 'e')).
committed value: 'd' value: [:d | d setAt: 'x' value: 10].
space before: [committed value: 'other' value: [:o | o setAt: 'k' value: 1]].
c that: 'rc6 test_catch_up_other_root_changed_under_the_lock_commits: the commit lands' is: (conflict value: a) equals: 'no conflict'.
c that: 'rc6 test_catch_up_other_root_changed_under_the_lock_commits'
  is: (db newTransactionDo: [:x | | d o pairs |
    d := x getRootObject: 'd'. o := x getRootObject: 'other'.
    pairs := [:coll | | out | out := OrderedCollection new. coll keysAndValuesDo: [:k :v | out add: k -> v]. out asArray].
    { pairs value: d. indexMatches value: d value: 'e'. pairs value: o }])
  equals: { { 'a' -> 1. 'x' -> 10 }. true. { 'k' -> 1 } }.
space close.

"test_finished_transaction_keeps_no_candidate: a finished commit, successful or not, keeps neither the
 pre-pass candidate nor a catch-up state (protoBaseST keeps both local to the commit: no instance variable
 of the ended transaction, nor any Atom it holds, refers to one)."
newSpace value.
seed value: nil value: { 'a' -> 1 }.
keeps := [:aTr | | found |
  found := false.
  1 to: aTr class allInstVarNames size do: [:i | | v |
    v := aTr instVarAt: i.
    (v isKindOf: Atom) ifTrue: [v := v value].
    ((v isKindOf: PBCandidate) or: [(Smalltalk at: #_PBCatchUp ifAbsent: [nil]) notNil
        and: [v isKindOf: (Smalltalk at: #_PBCatchUp)]]) ifTrue: [found := true]].
  found].
tr := db newTransaction.
tr setRootObject: 'd' value: ((tr getRootObject: 'd') setAt: 'b' value: 2).
tr commit.
c that: 'rc6 test_finished_transaction_keeps_no_candidate: after a commit' is: (keeps value: tr) equals: false.
bad := db newTransaction.
c that: 'rc6 test_finished_transaction_keeps_no_candidate: the read' is: ((bad getRootObject: 'd') getAt: 'a') equals: 1.
bad setRootObject: 'd' value: ((bad getRootObject: 'd') setAt: 'c' value: 3).
committed value: 'd' value: [:d | d setAt: 'a' value: 5].
c that: 'rc6 test_finished_transaction_keeps_no_candidate: the conflict' is: ((conflict value: bad) isKindOf: PBUnit) equals: true.
c that: 'rc6 test_finished_transaction_keeps_no_candidate: after a conflict' is: (keeps value: bad) equals: false.
tr := db newTransaction.
tr setRootObject: 'd' value: ((tr getRootObject: 'd') addIndex: (elementIndex value: 'e')).
committed value: 'd' value: [:d | d setAt: 'z' value: 9].
c that: 'rc6 test_finished_transaction_keeps_no_candidate: the catch-up commits' is: (conflict value: tr) equals: 'no conflict'.
c that: 'rc6 test_finished_transaction_keeps_no_candidate: after a catch-up' is: (keeps value: tr) equals: false.
space close.

"--- every collection kind (the RepeatedKeysDictionary is read only here, P4-10) ---
 Each case: the seeded collection, and three concurrent writes (an addition, a change, a removal)."
kinds := {
  { 'Dictionary'. [:x | ((x newDictionary setAt: 'a' value: 11) setAt: 'b' value: 21) setAt: 'c' value: 31].
    { [:coll | coll setAt: 'n' value: 45]. [:coll | coll setAt: 'a' value: 12]. [:coll | coll removeAt: 'b'] } }.
  { 'HashDictionary'. [:x | ((x newHashDictionary setAt: 'a' value: 11) setAt: 'b' value: 21) setAt: 'c' value: 31].
    { [:coll | coll setAt: 'n' value: 45]. [:coll | coll setAt: 'a' value: 12]. [:coll | coll removeAt: 'b'] } }.
  { 'Set'. [:x | ((x newSet add: 11) add: 21) add: 31].
    { [:coll | coll add: 45]. [:coll | (coll remove: 21) add: 22]. [:coll | coll remove: 11] } }.
  { 'CountedSet'. [:x | ((x newCountedSet add: 11) add: 11) add: 21].
    { [:coll | coll add: 45]. [:coll | coll add: 21]. [:coll | coll remove: 11] } }.
  { 'List'. [:x | x newList extend: #(11 21 31)].
    { [:coll | coll appendLast: 45]. [:coll | coll setAt: 1 value: 22]. [:coll | coll appendLast: 11] } }.
  { 'List shrinking'. [:x | x newList extend: #(11 21 31)].
    { [:coll | coll appendLast: 45]. [:coll | coll removeAt: 0]. [:coll | coll setAt: 0 value: 23] } } }.
kinds do: [:kind |
  newSpace value.
  db run: [:x | x setRootObject: 'c' value: ((kind at: 2) value: x)].
  a := db newTransaction.
  a setRootObject: 'c' value: ((a getRootObject: 'c') addIndex: (tens value: 'e')).
  (kind at: 3) do: [:write | committed value: 'c' value: write].
  calls swap: [:old | #()].
  space _traceCommits: true.
  outcome := conflict value: a.
  trace := space _commitTrace.
  space _traceCommits: false.
  c that: 'rc6 test_catch_up_every_collection_kind[' , (kind at: 1) , ']: caught up outside the space root (P-C)'
    is: { outcome. heldFree value. (catchUps value: trace) size. inLock value: trace }
    equals: #('no conflict' true 1 false).
  c that: 'rc6 test_catch_up_every_collection_kind[' , (kind at: 1) , ']: the index'
    is: (read value: 'c' value: [:coll | { coll indexNames. [(coll getIndex: 'e') validate: coll elements. true]
      on: Error do: [:err | err return: err messageText] }])
    equals: #(#('e') true).
  space close].

"test_catch_up_applies_the_diff_not_a_rebuild: one replaced value of 100 runs the extractor twice."
newSpace value.
db run: [:x | | d |
  d := x newDictionary.
  0 to: 99 do: [:i | d := d setAt: 'k' , i printString value: i].
  x setRootObject: 'c' value: d].
a := db newTransaction.
a setRootObject: 'c' value: ((a getRootObject: 'c') addIndex: (tens value: 'e')).
committed value: 'c' value: [:coll | coll setAt: 'k5' value: 1000].
calls swap: [:old | #()].
c that: 'rc6 test_catch_up_applies_the_diff_not_a_rebuild: the commit catches up' is: (conflict value: a) equals: 'no conflict'.
c that: 'rc6 test_catch_up_applies_the_diff_not_a_rebuild: two extractor calls, none under the root'
  is: { calls value size. heldFree value } equals: #(2 true).
c that: 'rc6 test_catch_up_applies_the_diff_not_a_rebuild: the index and the value'
  is: (read value: 'c' value: [:coll | { [(coll getIndex: 'e') validate: coll elements. true]
    on: Error do: [:err | err return: err messageText]. coll getAt: 'k5' }])
  equals: #(true 1000).
space close.

"test_unique_index_catch_up_refuses_a_concurrent_duplicate (R29, A-5): a commit that stored a duplicate key
 since the base makes the unique index's catch-up a conflict on the whole collection; run: retries, and the
 retry's addIndex: meets the duplicate itself (PBValidationError, not retried)."
newSpace value.
seed value: nil value: { 'a' -> 1. 'b' -> 2 }.
a := db newTransaction.
a setRootObject: 'd' value: ((a getRootObject: 'd') addIndex: uniqueIndex value).
committed value: 'd' value: [:d | d setAt: 'c' value: 1].
outcome := [a commit. 'no conflict'] on: PBConflictError do: [:err | err return: { err unit. err messageText }].
c that: 'rc6 test_unique_index_catch_up_refuses_a_concurrent_duplicate: the whole collection conflicts'
  is: outcome first equals: (whole value: 'd').
c that: 'rc6 test_unique_index_catch_up_refuses_a_concurrent_duplicate: the conflict names the unique index'
  is: ((outcome last includesSubstring: 'the unique index ''u'' cannot take a concurrent commit''s elements')
    and: [outcome last endsWith: '(unit WHOLE)']) equals: true.
committed value: 'd' value: [:d | d removeAt: 'c'].
attempts := Atom on: 0.
outcome := [db run: [:x | | k |
    attempts swap: [:old | k := old + 1. k].
    x setRootObject: 'd' value: ((x getRootObject: 'd') addIndex: uniqueIndex value).
    k = 1 ifTrue: [committed value: 'd' value: [:d | d setAt: 'e' value: 2]]]
    retries: 10 backoff: #(0 0). 'committed']
  on: PBValidationError do: [:err | err return: { 'PBValidationError'. err messageText includesSubstring: 'unique' }].
c that: 'rc6 test_unique_index_catch_up_refuses_a_concurrent_duplicate: the retry fails with PBValidationError, unretried'
  is: { outcome. attempts value } equals: #(#('PBValidationError' true) 2).
c that: 'rc6 test_unique_index_catch_up_refuses_a_concurrent_duplicate: no index published'
  is: (read value: 'd' value: [:d | d indexNames]) equals: #().
space close.

"test_unique_index_retry_succeeds_once_the_duplicate_is_gone"
newSpace value.
seed value: nil value: { 'a' -> 1. 'b' -> 2 }.
attempts := Atom on: 0.
db run: [:x | | k |
    attempts swap: [:old | k := old + 1. k].
    x setRootObject: 'd' value: ((x getRootObject: 'd') addIndex: uniqueIndex value).
    k = 1 ifTrue: [
      committed value: 'd' value: [:d | d setAt: 'c' value: 1].
      db beforeNext: [committed value: 'd' value: [:d | d removeAt: 'c']]]]
  retries: 10 backoff: #(0 0).
c that: 'rc6 test_unique_index_retry_succeeds_once_the_duplicate_is_gone: two attempts' is: attempts value equals: 2.
c that: 'rc6 test_unique_index_retry_succeeds_once_the_duplicate_is_gone'
  is: (read value: 'd' value: [:d | | out | out := OrderedCollection new. d keysAndValuesDo: [:k :v | out add: k -> v].
    { out asArray. d indexNames. indexMatches value: d value: 'u' }])
  equals: { { 'a' -> 1. 'b' -> 2 }. #('u'). true }.
space close.

"test_unique_index_catch_up_over_a_swap: two units swap their elements; every removal runs before any
 addition (A-5), so the unique index never meets the moved element twice."
swaps := {
  { 'Dictionary'. [:x | (x newDictionary setAt: 'k1' value: 'b') setAt: 'k2' value: 'a'].
    [:coll | (coll setAt: 'k1' value: 'a') setAt: 'k2' value: 'b'].
    [:coll | | out | out := OrderedCollection new. coll keysAndValuesDo: [:k :v | out add: k -> v]. out asArray].
    { 'k1' -> 'a'. 'k2' -> 'b' } }.
  { 'List'. [:x | (x newList appendLast: 'b') appendLast: 'a'].
    [:coll | (coll setAt: 0 value: 'a') setAt: 1 value: 'b'].
    [:coll | coll elements asArray]. #('a' 'b') } }.
swaps do: [:case |
  newSpace value.
  db run: [:x | x setRootObject: 'c' value: ((case at: 2) value: x)].
  a := db newTransaction.
  a setRootObject: 'c' value: ((a getRootObject: 'c') addIndex: uniqueIndex value).
  committed value: 'c' value: (case at: 3).
  c that: 'rc6 test_unique_index_catch_up_over_a_swap[' , (case at: 1) , ']: the commit catches up'
    is: (conflict value: a) equals: 'no conflict'.
  c that: 'rc6 test_unique_index_catch_up_over_a_swap[' , (case at: 1) , ']'
    is: (read value: 'c' value: [:coll | { (case at: 4) value: coll. coll indexNames.
      [(coll getIndex: 'u') validate: coll elements. true] on: Error do: [:err | err return: err messageText] }])
    equals: { case at: 5. #('u'). true }.
  space close].

"test_vector_index_catch_up: per backend and per kind; the caught-up index validates and holds the total a
 fresh build holds."
vector := [:i | PBFrozenDict withAssociations: {
  'vec' -> (PBTuple withAll: { ((i * 7) \\ 11) asFloat + 0.5. ((i * 3) \\ 5) asFloat + 1.0 }). 'n' -> i }].
vectorIndexes := {
  'exact' -> [PBVectorIndex name: 'v' keySpec: (PBKeySpec path: 'vec') dim: 2 metric: 'cosine' backend: 'exact' params: nil].
  'hnsw' -> [PBVectorIndex name: 'v' keySpec: (PBKeySpec path: 'vec') dim: 2 metric: 'cosine' backend: 'hnsw' params: nil].
  'ivf_flat' -> [PBVectorIndex name: 'v' keySpec: (PBKeySpec path: 'vec') dim: 2 metric: 'cosine' backend: 'ivf_flat'
    params: (Dictionary new at: 'nlist' put: 4; at: 'nprobe' put: 4; yourself)] }.
vectorKinds := {
  { 'Dictionary'. [:x | | d | d := x newDictionary. 0 to: 11 do: [:i | d := d setAt: 'k' , i printString value: (vector value: i)]. d].
    { [:coll | coll setAt: 'n' value: (vector value: 40)]. [:coll | coll setAt: 'k1' value: (vector value: 41)].
      [:coll | coll removeAt: 'k2'] } }.
  { 'List'. [:x | x newList extend: ((0 to: 11) collect: [:i | vector value: i]) asArray].
    { [:coll | coll appendLast: (vector value: 40)]. [:coll | coll setAt: 1 value: (vector value: 41)].
      [:coll | coll removeAt: 2] } } }.
vectorKinds do: [:kind |
  vectorIndexes do: [:backend |
    newSpace value.
    db run: [:x | x setRootObject: 'c' value: ((kind at: 2) value: x)].
    a := db newTransaction.
    a setRootObject: 'c' value: ((a getRootObject: 'c') addIndex: backend value value).
    (kind at: 3) do: [:write | committed value: 'c' value: write].
    c that: 'rc6 test_vector_index_catch_up[' , backend key , '-' , (kind at: 1) , ']: the commit catches up'
      is: (conflict value: a) equals: 'no conflict'.
    c that: 'rc6 test_vector_index_catch_up[' , backend key , '-' , (kind at: 1) , ']'
      is: (read value: 'c' value: [:coll | | index elements |
        elements := coll elements.
        index := coll getIndex: 'v'.
        index isNil
          ifTrue: [{ coll indexNames. coll size. 'no index'. nil }]
          ifFalse: [{ coll indexNames. coll size. [index validate: elements. true] on: Error do: [:err | err return: err messageText].
            index totalCount = (backend value value build: elements) totalCount }]])
      equals: #(#('v') 12 true true).
    space close]].

PBKeySpec unregisterExtractor: 'tests.index_catch_up.tens'.
c report
] ensure: [base deleteAll].
