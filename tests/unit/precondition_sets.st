"EXPECT: ok 161"
"Set, CountedSet and RepeatedKeysDictionary under the precondition model (phase 4, Task 11; proto_db
 v2.0.0rc6 spec sections 5 and 6, R5, R9, R18, R34, D26, N5; ported from tests/unit/test_precondition_sets.py,
 with the set, counted set and multimap rows of test_set.py, test_counted_set.py,
 test_repeated_keys_dictionary.py, test_collection_base.py, test_transactions.py,
 test_precondition_indexes.py and test_precondition_roots.py that the checklist routes here).

 One pair per row of the Set and CountedSet tables: the operation against a concurrent change of the same
 unit (a conflict naming the unit, or a composition) and of another one (both published). Interleavings are
 explicit: open A, open B, commit B, commit A. A Set's has: and remove: record #element (the presence the
 base holds, R9: nothing for an element the version itself wrote), add: records nothing, intersection:
 takes #whole; a CountedSet's countOf: and has: record #count with the base's count (R18), add: and
 remove: record nothing and compose (D26: max(c - removes, 0) + adds). A linked version's record of
 intentions is reapplied per element on the current collection at commit (R34).

 PBRepeatedKeysDictionary stays read only (decision P4-10): its reads run on a space proto_db v2.0.0rc6
 wrote, vendored by tests/conformance/fetch_rkd_seeds.sh (pinned by count and SHA-256, checked here, opened
 on a copy): getAt: and has: record #records with the token of the key's records in the base. The #records
 unit is validated in real commits, in four modes: before the commit, after its pre-pass, with no pre-pass,
 and in the group mode (review I1), on a space proto_db v2.0.0rc4 wrote (format 4; fetch_rkd_v4_seeds.sh,
 pinned the same way), whose 'r2' shares r's records of k, and, since phase 4 Task 17 lifted P4-53 (a commit
 over a version-7 root was refused until then), on a copy of the rc6 seeds themselves (root version 7). The rc6 functions that write a multimap are n/a (P4-10); so is the
 RepeatedKeysDictionary case of the unlinked collection functions.

 Two expectations differ in form from rc6's: test_reapply_matches_serial_replay draws its 200 logs from
 protoST's Random (seed 7), not Python's, and compares the counts of the elements 0 to 3 (its whole domain)
 rather than the dictionaries; the expected #records token of the read rows is taken from the base multimap
 the test opens (PBTokens of: its records of k), which proto_db wrote, not from a value rc6 records.

 The A-3 cases (an indexed collection's removal records its declared fine unit; phase 4, Task 14, pre-flight
 F20) are at the end, in the standalone and the group mode: test_reapplied_set_keeps_the_exact_form and
 test_reapplied_counted_set_keeps_the_exact_form, and test_precondition_indexes.py's
 counted_set_exact_form_concurrent_change, indexed_counted_set_concurrent_counts_compose and
 own_write_then_removal_against_exact_form_swap. Each check labelled 'rc6 <function>' is the assertion of that
 rc6 test function, in the standalone mode unless its label names the mode (rc6 runs them in its group and
 cluster modes too)."
Import from: 'protobase'.
Import from: '_check'.

"rc6's Colliding and CollidingHash (test_subclass_overriding_bucket_hash_is_an_object_root), and the
 CollidingSet and CollidingCountedSet of test_set.py and test_counted_set.py: every element in one bucket."
PBSet subclass: #SetsColliding.
SetsColliding class >> typeName
  ^ 'tests.unit.precondition_sets.Colliding'.
SetsColliding >> _bucketHash: anElement
  ^ 0.
PBHashDictionary subclass: #SetsCollidingHash.
SetsCollidingHash class >> typeName
  ^ 'tests.unit.precondition_sets.CollidingHash'.
SetsCollidingHash >> _bucketHash: aKey
  ^ 0.
PBCountedSet subclass: #SetsCollidingCounted.
SetsCollidingCounted class >> typeName
  ^ 'tests.unit.precondition_sets.CollidingCountedSet'.
SetsCollidingCounted >> _bucketHash: anElement
  ^ 0.
{ SetsColliding. SetsCollidingHash. SetsCollidingCounted } do: [:each | PBTypeRegistry register: each].

"The spaces of the #records commits (review I1 of Task 11), one class per mode, none changed once built.
 SetsRecordsSpace: before: aBlock runs aBlock once, after the next commit's pre-pass and before the commit is
 queued (rc6 before_lock_step; as tests/unit/prepass.st), so the commit is validated by the diff R0 -> R1
 under the root (R65). SetsRecordsFullSpace answers no published record to the pre-pass (pre-flight F31), so
 the commit is validated fully against R1 under the root. SetsRecordsGroupSpace holds a filler commit first in
 every round, so the commit is the round's second entry and validated by the diff (rc6 tests/support/modes.py
 group mode; as GroupModeSpace in tests/conformance/_scenario_ops.st)."
PBObjectSpace subclass: #SetsRecordsSpace instanceVariableNames: 'pending'.
SetsRecordsSpace >> before: aBlock
  pending isNil ifTrue: [pending := Atom on: nil].
  pending swap: [:old | aBlock].
SetsRecordsSpace >> _commitEntry: anEntry
  | action |
  (anEntry transaction notNil and: [pending notNil]) ifTrue: [
    action := nil.
    pending swap: [:old | action := old. nil].
    action isNil ifFalse: [action value]].
  ^ super _commitEntry: anEntry.
SetsRecordsSpace subclass: #SetsRecordsFullSpace.
SetsRecordsFullSpace >> _publishedRecordFor: aTransaction
  ^ nil.
SetsRecordsSpace subclass: #SetsRecordsGroupSpace instanceVariableNames: 'fillers'.
SetsRecordsGroupSpace >> _newRunner
  fillers := Atom on: 0.
  ^ PBRoundRunner space: self publisher: (SetsRecordsGroupPublisher space: self).
SetsRecordsGroupSpace >> fillers
  ^ fillers value.
SetsRecordsGroupSpace >> _nextFiller
  | n |
  fillers swap: [:old | n := old + 1. n].
  ^ n.
PBPublisher subclass: #SetsRecordsGroupPublisher.
SetsRecordsGroupPublisher >> publishGroup: entries
  | filler results |
  (entries anySatisfy: [:e | e transaction notNil]) ifFalse: [^ super publishGroup: entries].
  filler := (space openDatabase: 'filler') newTransaction.
  filler setRootObject: 'n' value: space _nextFiller.
  filler _commitThrough: [:entry |
    results := super publishGroup: { entry } , entries.
    (results first == true or: [results first == #locked]) ifFalse: [
      ^ (Array new: entries size) atAllPut: (PBUnexpectedError new messageText:
        'group mode: the filler commit did not land (' , results first printString , ')'); yourself]].
  ^ results allButFirst.

| c base space db element count records whole seedSet write members counts conflict pre a b s r tr before
  typed rkdDir rkdSpace rkdDb sums nested unlinked fresh bulk expected txs mine theirs snapshot rng start
  model ok merged idx loaded again hits v4Dir v4Open outcome decided rkdRead
  a3Spaces a3Db a3Write a3Moved a3Conflict a3Typed a3Valid a3Index |
c := Check new.
base := FileSystem temp / ('pbst-precondition-sets-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: (base / 'main') pathString).
db := space newDatabase: 'db'.
element := [:e | PBUnit kind: #element root: 's' key: e index: nil].
count := [:e | PBUnit kind: #count root: 's' key: e index: nil].
records := [:k | PBUnit kind: #records root: 'r' key: k index: nil].
whole := PBUnit kind: #whole root: 's' key: nil index: nil.
"Sets the root s to a new collection of aClass (a transaction's _new:) holding anArray, added in order."
seedSet := [:aClass :anArray |
  db newTransactionDo: [:t | | coll |
    coll := t _new: aClass.
    anArray do: [:each | coll := coll add: each].
    t setRootObject: 's' value: coll]].
write := [:aTr :aBlock | aTr setRootObject: 's' value: (aBlock value: (aTr getRootObject: 's'))].
"The members of s, as sorted printStrings; the counts of s, as sorted 'element=n' Strings."
members := [db newTransactionDo: [:t | ((t getRootObject: 's') elements collect: [:e | e printString]) asSortedCollection asArray]].
counts := [db newTransactionDo: [:t | ((t getRootObject: 's') items collect: [:e | e key printString , '=' , e value printString])
  asSortedCollection asArray]].
"The { unit. database } of the conflict aTr's commit signals, or 'no conflict'."
conflict := [:aTr | [aTr commit. 'no conflict'] on: PBConflictError do: [:err | err return: { err unit. err database }]].
"The expected token aTr's read log holds for aUnit, or #none."
pre := [:aTr :aUnit | (aTr _readLog preconditions detect: [:each | each key = aUnit] ifNone: [nil])
  ifNil: [#none] ifNotNil: [:assoc | assoc value]].
"{ is a Float. the value } of each element (count) of a counted set's items, sorted by printString."
typed := [:anItems | (anItems collect: [:e | { e key class == Float. e key. e value }]) asSortedCollection: [:p :q |
  p printString <= q printString]].

"--- classification (R1, N5) ---"

seedSet value: PBSet value: #('a').
tr := db newTransaction.
c that: 'rc6 test_sets_and_repeated_keys_dictionary_are_fine_grained'
  is: { PBLinking isFineGrained: PBSet. PBLinking isFineGrained: PBCountedSet.
    PBLinking isFineGrained: PBRepeatedKeysDictionary. (PBLinking linkOf: (tr getRootObject: 's')) notNil }
  equals: #(true true true true).
tr abort.
c that: 'rc6 test_subclass_overriding_bucket_hash_is_an_object_root'
  is: { PBLinking isFineGrained: SetsColliding. PBLinking isFineGrained: SetsCollidingHash } equals: #(false false).

"--- Set: section 5 ---"

seedSet value: PBSet value: #('e').
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x add: 'e'].
write value: b value: [:x | x remove: 'e'].
b commit.
c that: 'rc6 test_set_add_concurrent_remove_leaves_present'
  is: { conflict value: a. members value } equals: { 'no conflict'. #('''e''') }.

seedSet value: PBSet value: #('e' 'x').
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x remove: 'e'].
c that: 'rc6 test_set_remove_present_conflicts_with_concurrent_remove: the removal records the element'
  is: ((pre value: a value: (element value: 'e')) ~~ #none) equals: true.
write value: b value: [:x | x remove: 'e'].
b commit.
c that: 'rc6 test_set_remove_present_conflicts_with_concurrent_remove'
  is: { conflict value: a. members value } equals: { { element value: 'e'. 'db' }. #('''x''') }.

seedSet value: PBSet value: #('x').
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x remove: 'e'].
write value: b value: [:x | x add: 'e'].
b commit.
c that: 'rc6 test_set_remove_absent_conflicts_with_concurrent_add'
  is: { conflict value: a. members value } equals: { { element value: 'e'. 'db' }. #('''e''' '''x''') }.

seedSet value: PBSet value: #('e' 'x').
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x remove: 'e'].
write value: b value: [:x | (x remove: 'x') add: 'y'].
b commit.
c that: 'rc6 test_set_remove_other_element_no_conflict'
  is: { conflict value: a. members value } equals: { 'no conflict'. #('''y''') }.

seedSet value: PBSet value: #('a').
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x add: 'x'].
write value: b value: [:x | x add: 'y'].
b commit.
c that: 'rc6 test_set_add_different_elements_no_conflict'
  is: { conflict value: a. members value } equals: { 'no conflict'. #('''a''' '''x''' '''y''') }.

seedSet value: PBSet value: #('a' 'b').
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | (x union: #('x' 'y')) difference: #('a' 'z')].
c that: 'rc6 test_set_union_and_difference_are_adds_and_removes: the removals record their elements, the adds nothing'
  is: ((a _readLog preconditions select: [:each | each key kind == #element]) collect: [:each | each key key]) asSortedCollection asArray
  equals: #('a' 'z').
write value: b value: [:x | (x add: 'c') remove: 'b'].
b commit.
c that: 'rc6 test_set_union_and_difference_are_adds_and_removes'
  is: { conflict value: a. members value } equals: { 'no conflict'. #('''c''' '''x''' '''y''') }.

seedSet value: PBSet value: #('a').
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x difference: #('z')].
write value: b value: [:x | x add: 'z'].
b commit.
c that: 'rc6 test_set_difference_conflicts_with_concurrent_add_of_removed'
  is: (conflict value: a) equals: { element value: 'z'. 'db' }.

seedSet value: PBSet value: #('a' 'b').
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x intersection: #('a')].
write value: b value: [:x | x add: 'c'].
b commit.
c that: 'rc6 test_set_intersection_conflicts_with_any_change'
  is: { conflict value: a. members value } equals: { { whole. 'db' }. #('''a''' '''b''' '''c''') }.

seedSet value: PBSet value: #('a' 'b').
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x intersection: #('a')].
b setRootObject: 'other' value: 1.
b commit.
c that: 'rc6 test_set_intersection_without_concurrent_change_publishes'
  is: { conflict value: a. members value } equals: { 'no conflict'. #('''a''') }.

"--- Set: section 6 (rc6's has and in are one message here: has:) ---"

#(true false) do: [:same |
  seedSet value: PBSet value: #('e' 'x').
  a := db newTransaction. b := db newTransaction.
  s := a getRootObject: 's'.
  c that: 'has: answers presence[' , same printString , ']' is: (s has: 'e') equals: true.
  a newMutable: 'm' , same printString value: 1.
  write value: b value: [:x | x remove: (same ifTrue: ['e'] ifFalse: ['x'])].
  b commit.
  c that: 'rc6 test_set_has_pair' , '[' , (same ifTrue: ['same'] ifFalse: ['other']) , ']'
    is: (conflict value: a) equals: (same ifTrue: [{ element value: 'e'. 'db' }] ifFalse: ['no conflict'])].

seedSet value: PBSet value: #('x').
a := db newTransaction. b := db newTransaction.
c that: 'an absent element reads false' is: ((a getRootObject: 's') has: 'e') equals: false.
a newMutable: 'm3' value: 1.
write value: b value: [:x | x add: 'e'].
b commit.
c that: 'rc6 test_set_has_absent_records_absence' is: (conflict value: a) equals: { element value: 'e'. 'db' }.

seedSet value: PBSet value: #('e').
a := db newTransaction. b := db newTransaction.
s := (a getRootObject: 's') add: 'z'.
c that: 'rc6 test_set_read_of_an_element_written_records_nothing: the own add reads present' is: (s has: 'z') equals: true.
s := s remove: 'z'.
c that: 'rc6 test_set_read_of_an_element_written_records_nothing: the own remove reads absent, no unit recorded'
  is: { s has: 'z'. pre value: a value: (element value: 'z') } equals: #(false #none).
a setRootObject: 's' value: s.
write value: b value: [:x | x add: 'z'].
b commit.
c that: 'rc6 test_set_read_of_an_element_written_records_nothing'
  is: { conflict value: a. members value } equals: { 'no conflict'. #('''e''') }.

seedSet value: PBSet value: #('e').
a := db newTransaction.
s := a getRootObject: 's'.
s remove: 'e'.
c that: 'rc6 test_set_other_branch_read_records_base'
  is: { s has: 'e'. a _readLog includes: (element value: 'e') } equals: #(true true).
a abort.

seedSet value: PBSet value: #('a').
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x add: x size printString].
write value: b value: [:x | x add: 'x'].
b commit.
c that: 'rc6 test_set_len_records_whole' is: (conflict value: a) equals: { whole. 'db' }.

"--- CountedSet ---"

seedSet value: PBCountedSet value: #('e').
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x add: 'e'].
write value: b value: [:x | x add: 'e'].
b commit.
c that: 'rc6 test_counted_set_concurrent_increments_compose'
  is: { conflict value: a. counts value } equals: { 'no conflict'. #('''e''=3') }.

seedSet value: PBCountedSet value: #('e' 'x').
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x remove: 'e'].
write value: b value: [:x | x remove: 'e'].
b commit.
c that: 'rc6 test_counted_set_double_decrement_floor_zero'
  is: { conflict value: a. counts value. db newTransactionDo: [:t | | v | v := t getRootObject: 's'. { v count. v totalCount }] }
  equals: { 'no conflict'. #('''x''=1'). #(1 1) }.

#(#countOf: #has:) do: [:read |
  seedSet value: PBCountedSet value: #('e').
  a := db newTransaction. b := db newTransaction.
  s := a getRootObject: 's'.
  c that: 'the read answers the count or presence[' , read , ']' is: ((s perform: read with: 'e') = 1 or: [(s perform: read with: 'e') == true]) equals: true.
  a setRootObject: 's' value: (s add: 'y').
  write value: b value: [:x | x add: 'e'].
  b commit.
  c that: 'rc6 test_counted_set_count_of_conflicts_with_concurrent_increment' , '[' , read , ']'
    is: (conflict value: a) equals: { count value: 'e'. 'db' }].

seedSet value: PBCountedSet value: #('e').
a := db newTransaction. b := db newTransaction.
s := a getRootObject: 's'.
c that: 'countOf: answers the count' is: (s countOf: 'e') equals: 1.
a setRootObject: 's' value: (s add: 'e').
write value: b value: [:x | x add: 'x'].
b commit.
c that: 'rc6 test_counted_set_count_of_other_element_no_conflict'
  is: { conflict value: a. counts value } equals: { 'no conflict'. #('''e''=2' '''x''=1') }.

seedSet value: PBCountedSet value: #('e').
a := db newTransaction. b := db newTransaction.
s := (a getRootObject: 's') add: 'e'.
c that: 'rc6 test_counted_set_count_after_own_add_records_base_count: the count read'
  is: { s countOf: 'e'. pre value: a value: (count value: 'e') } equals: { 2. PBTokens of: 1 }.
a setRootObject: 's' value: s.
write value: b value: [:x | x add: 'e'].
b commit.
c that: 'rc6 test_counted_set_count_after_own_add_records_base_count'
  is: (conflict value: a) equals: { count value: 'e'. 'db' }.

"--- the conflict texts of the collection units (rc6 _root_violation, _UNIT_NOUNS) ---"

seedSet value: PBSet value: #('e').
a := db newTransaction. b := db newTransaction.
write value: a value: [:x | x remove: 'e'].
write value: b value: [:x | x remove: 'e'].
b commit.
c that: 'the text of an #element conflict is rc6''s'
  is: ([a commit. 'no conflict'] on: PBConflictError do: [:err | err return: err messageText])
  equals: 'Element ''e'' of root ''s'' of database ''db'' was changed by a concurrent commit (unit ELEMENT)'.
seedSet value: PBCountedSet value: #('e').
a := db newTransaction. b := db newTransaction.
(a getRootObject: 's') countOf: 'e'.
a setRootObject: 'o' value: 1.
write value: b value: [:x | x add: 'e'].
b commit.
c that: 'the text of a #count conflict is rc6''s'
  is: ([a commit. 'no conflict'] on: PBConflictError do: [:err | err return: err messageText])
  equals: 'The count of element ''e'' of root ''s'' of database ''db'' was changed by a concurrent commit (unit COUNT)'.

"--- RepeatedKeysDictionary: reads of a multimap proto_db wrote (P4-10) ---"

rkdDir := '../conformance/vectors-rkd' asFileReference.
sums := ((rkdDir / 'SHA256SUMS') contents lines reject: [:l | l isEmpty]) collect: [:l | { l copyFrom: 1 to: 64. l copyFrom: 67 to: l size }].
c that: 'the vendored multimap space: two files, each matching its pinned SHA-256'
  is: { sums size. ((rkdDir / 'SHA256SUMS') binaryContents sha256 hex asLowercase).
    sums allSatisfy: [:each | (rkdDir / each last) binaryContents sha256 hex asLowercase = each first] }
  equals: #(2 '92a307e8baf9ccd0166c9362babbfeb1e4f82110fdb365536ee63b3a22bda7c1' true).
(base / 'rkd') ensureCreateDirectory.
(rkdDir / 'space') children do: [:f | (base / 'rkd' / f basename) binaryContents: f binaryContents].
rkdSpace := PBObjectSpace storage: (PBFileStorage path: (base / 'rkd') pathString).
rkdDb := rkdSpace openDatabase: 'db'.

tr := rkdDb newTransaction.
r := tr getRootObject: 'r'.
nested := r getAt: 'k'.
before := tr _readLog preconditions.
c that: 'rc6 test_rkd_nested_set_has_no_units'
  is: { (PBLinking linkOf: nested) isNil. nested countOf: 'r0'. nested size. nested items. tr _readLog preconditions = before }
  equals: { true. 1. 1. { 'r0' -> 1 }. true }.
c that: 'getAt: and has: record #records of the key read, with the token of its records in the base (R18)'
  is: { pre value: tr value: (records value: 'k'). r has: 'j'. pre value: tr value: (records value: 'j') }
  equals: { PBTokens of: ((tr _root objects getAt: 'r' default: nil) getAt: 'k'). false. #absent }.
c that: 'a multimap read records #rootPresence and its key units, nothing whole'
  is: (tr _readLog preconditions collect: [:each | each key kind]) asArray equals: #(#rootPresence #records #records).
c that: 'a #records precondition holds against the base, and its conflict text is rc6''s'
  is: { tr _rootViolation: (records value: 'k') expected: (pre value: tr value: (records value: 'k')) in: tr _root objects.
    (tr _rootViolation: (records value: 'k') expected: #absent in: tr _root objects) messageText }
  equals: { nil. 'The records of key ''k'' of root ''r'' of database ''db'' was changed by a concurrent commit (unit RECORDS)' }.
tr abort.
#(#getAt: #has:) do: [:read |
  tr := rkdDb newTransaction.
  c that: 'rc6 test_rkd_invalid_key_raises_validation_error' , '[' , read , ']'
    signals: PBValidationError during: [(tr getRootObject: 'r') perform: read with: #(1)].
  tr abort].
tr := rkdDb newTransaction.
nested := (tr getRootObject: 'm') getAt: 'k'.
c that: 'rc6 test_get_at_returns_counted_set_without_log'
  is: { nested class == PBCountedSet. nested _changes. nested indexNames. nested items } equals: { true. #(). #(). { 1 -> 1 } }.
c that: 'the records of k differ between the two multimaps: the delta check sees #records of k'
  is: (((tr _root objects getAt: 'r' default: nil) changedUnitsTo: (tr _root objects getAt: 'm' default: nil) root: 'r')
    collect: [:u | u]) asArray
  equals: { records value: 'k' }.
tr abort.
rkdSpace close.

"--- RepeatedKeysDictionary #records in real commits (review I1 of Task 11; P4-56). These are written by proto_db
 v2.0.0rc4 (format 4), vendored by tests/conformance/fetch_rkd_v4_seeds.sh when a commit over the rc6 seeds above
 (space root version 7) was refused (P4-53, lifted by Task 17; the rc6 seeds' own cases follow these) (pinned by count and SHA-256, checked
 here, opened on a copy): 'r' = {k: r0}, 'm' = {k: 1}, and 'r2' = r set_at: j, derived from r in a later
 commit, so its records of k are r's (one stored CountedSet, one pointer). A transaction reads r and writes
 another root; a concurrent commit replaces r by another stored multimap (protoBaseST writes no multimap,
 P4-10: it sets a root to a multimap proto_db stored). Each case runs on a new copy, in four modes: the
 concurrent commit lands before the commit (the pre-pass validates against R0 in the caller), or after its
 pre-pass (SetsRecordsSpace: the diff under the root), with no pre-pass record (SetsRecordsFullSpace: the full
 validation under the root), or in the group mode (SetsRecordsGroupSpace: the diff, after a filler); the delta
 verification is on in every mode, so a diff that disagrees with the full validation fails the commit. ---"

v4Dir := '../conformance/vectors-rkd-v4' asFileReference.
sums := ((v4Dir / 'SHA256SUMS') contents lines reject: [:l | l isEmpty]) collect: [:l | { l copyFrom: 1 to: 64. l copyFrom: 67 to: l size }].
c that: 'the vendored writable multimap space: two files, each matching its pinned SHA-256'
  is: { sums size. ((v4Dir / 'SHA256SUMS') binaryContents sha256 hex asLowercase).
    sums allSatisfy: [:each | (v4Dir / each last) binaryContents sha256 hex asLowercase = each first] }
  equals: #(2 'd6ea5d1379de3f716f7c4d92cbc1c8972916f9e9162d63ebc0c7d9ef11b82c0c' true).
"A new space of aClass over a new copy of the vendored files (the database 'filler' created for the group
 mode, the delta verification and the trace on)."
v4Open := [:aClass :name | | dir sp |
  dir := base / name.
  dir ensureCreateDirectory.
  (v4Dir / 'space') children do: [:f | (dir / f basename) binaryContents: f binaryContents].
  sp := aClass storage: (PBFileStorage path: dir pathString).
  aClass == SetsRecordsGroupSpace ifTrue: [sp newDatabase: 'filler'].
  (sp openDatabase: 'db') verifyDelta: true.
  sp].
outcome := [:t | [t commit. 'no conflict'] on: Error do: [:err | err return: err messageText]].
"The validation events of aTransaction in the space's trace."
decided := [:sp :t | ((sp _commitTrace ifNil: [#()]) select: [:e | (e at: 2) == t and: [#(#full #delta #verified #candidate) includes: e first]])
  collect: [:e | e first]].
rkdRead := Dictionary new.
rkdRead at: #getAt: put: [:m :k | m getAt: k]; at: #has: put: [:m :k | m has: k].
{ 'before the commit' -> { SetsRecordsSpace. false. #(#candidate) }.
  'after the pre-pass' -> { SetsRecordsSpace. true. #(#delta #verified) }.
  'with no pre-pass' -> { SetsRecordsFullSpace. true. #(#full) }.
  'in the group mode' -> { SetsRecordsGroupSpace. true. #(#delta #verified) } } doWithIndex: [:mode :i |
  { { #getAt:. 'k'. 'm'. 'The records of key ''k'' of root ''r'' of database ''db'' was changed by a concurrent commit (unit RECORDS)' }.
    { #getAt:. 'k'. 'r2'. 'no conflict' }.
    { #has:. 'j'. 'r2'. 'The records of key ''j'' of root ''r'' of database ''db'' was changed by a concurrent commit (unit RECORDS)' }.
    { #has:. 'k'. 'r2'. 'no conflict' } } doWithIndex: [:row :j | | sp d t change |
    sp := v4Open value: mode value first value: 'rkd-v4-' , i printString , '-' , j printString.
    d := sp openDatabase: 'db'.
    t := d newTransaction.
    (rkdRead at: row first) value: (t getRootObject: 'r') value: (row at: 2).
    t setRootObject: 'w' value: j.
    change := [d newTransactionDo: [:y | y setRootObject: 'r' value: (y getRootObject: (row at: 3))]].
    (mode value at: 2) ifTrue: [sp before: change] ifFalse: [change value].
    sp _traceCommits: true.
    c that: 'a read of a stored multimap, ' , row first , ' ' , (row at: 2) , ', against r replaced by ' , (row at: 3)
        , ' ' , mode key , ': rc6''s #records outcome, decided where the mode decides'
      is: { outcome value: t.
        decided value: sp value: t.
        d newTransactionDo: [:y | { y getRootObject: 'w'. (y getRootObject: 'r') has: 'j' }] }
      equals: ((row at: 4) = 'no conflict'
        ifTrue: [{ 'no conflict'. mode value at: 3. { j. true } }]
        ifFalse: [{ row at: 4. (mode value at: 2) ifTrue: [mode value at: 3] ifFalse: [#()]. { nil. (row at: 3) = 'r2' } }]).
    sp close]].

"The same #records validation in real commits on a copy of the rc6 seeds (space root version 7; phase 4
 Task 17, P4-53 lifted): r = {k: r0} replaced by m = {k: 1}; a read of k conflicts, a read of the absent j
 does not (j is absent from both). The root published stays version 7."
{ 'before the commit' -> { SetsRecordsSpace. false. #(#candidate) }.
  'after the pre-pass' -> { SetsRecordsSpace. true. #(#delta #verified) }.
  'with no pre-pass' -> { SetsRecordsFullSpace. true. #(#full) }.
  'in the group mode' -> { SetsRecordsGroupSpace. true. #(#delta #verified) } } doWithIndex: [:mode :i |
  { { #getAt:. 'k'. 'The records of key ''k'' of root ''r'' of database ''db'' was changed by a concurrent commit (unit RECORDS)' }.
    { #has:. 'j'. 'no conflict' } } doWithIndex: [:row :j | | sp d t change dir |
    dir := base / ('rkd-rc6-' , i printString , '-' , j printString).
    dir ensureCreateDirectory.
    (rkdDir / 'space') children do: [:f | (dir / f basename) binaryContents: f binaryContents].
    sp := mode value first storage: (PBFileStorage path: dir pathString).
    mode value first == SetsRecordsGroupSpace ifTrue: [sp newDatabase: 'filler'].
    d := sp openDatabase: 'db'.
    d verifyDelta: true.
    t := d newTransaction.
    (rkdRead at: row first) value: (t getRootObject: 'r') value: (row at: 2).
    t setRootObject: 'w' value: j.
    change := [d newTransactionDo: [:y | y setRootObject: 'r' value: (y getRootObject: 'm')]].
    (mode value at: 2) ifTrue: [sp before: change] ifFalse: [change value].
    sp _traceCommits: true.
    c that: 'a read of an rc6-stored multimap, ' , row first , ' ' , (row at: 2) , ', against r replaced by m '
        , mode key , ': rc6''s #records outcome on the rc6 seeds (root version 7)'
      is: { outcome value: t.
        decided value: sp value: t.
        d newTransactionDo: [:y | y getRootObject: 'w'].
        sp storage readRoot version }
      equals: ((row at: 3) = 'no conflict'
        ifTrue: [{ 'no conflict'. mode value at: 3. j. 7 }]
        ifFalse: [{ row at: 3. (mode value at: 2) ifTrue: [mode value at: 3] ifFalse: [#()]. nil. 7 }]).
    sp close]].

"--- an unlinked value replaces (R11): Set, CountedSet, Dictionary, HashDictionary; the RepeatedKeysDictionary
 case is n/a (P4-10). A bulk value is built by fromIterable: for the sets; protoBaseST has no from_items for the
 dictionaries (decision P4-55): their bulk value is a new collection filled with setAt:value:, unlinked as rc6's. ---"

unlinked := {
  'CountedSet' -> { [:t | t newCountedSet add: 'a']. [PBCountedSet fromIterable: #('z' 'z')]. [:v | v items] }.
  'Dictionary' -> { [:t | t newDictionary setAt: 'a' value: 1]. [PBDictionary new setAt: 'z' value: 1]. [:v | v items] }.
  'HashDictionary' -> { [:t | t newHashDictionary setAt: 'a' value: 1]. [PBHashDictionary new setAt: 'z' value: 1]. [:v | v items] }.
  'Set' -> { [:t | t newSet add: 'a']. [PBSet fromIterable: #('z')]. [:v | v elements] } }.
unlinked do: [:entry |
  fresh := entry value first. bulk := entry value at: 2.
  #('bulk' 'other_root') do: [:source |
    db newTransactionDo: [:t | t setRootObject: 'x' value: (fresh value: t)].
    source = 'other_root' ifTrue: [db newTransactionDo: [:t | t setRootObject: 'src' value: bulk value]].
    expected := (entry value last value: bulk value) collect: [:e | e printString].
    db newTransactionDo: [:t | t setRootObject: 'x' value: (source = 'other_root' ifTrue: [t getRootObject: 'src'] ifFalse: [bulk value])].
    c that: 'rc6 test_unlinked_collection_is_stored_as_written' , '[' , entry key , '-' , source , ']'
      is: (db newTransactionDo: [:t | (entry value last value: (t getRootObject: 'x')) collect: [:e | e printString]])
      equals: expected].
  db newTransactionDo: [:t | t setRootObject: 'x' value: (fresh value: t)].
  a := db newTransaction. b := db newTransaction.
  a setRootObject: 'x' value: (fresh value: a).
  b setRootObject: 'x' value: bulk value.
  b commit.
  c that: 'rc6 test_unlinked_collection_conflicts_with_concurrent_change' , '[' , entry key , ']'
    is: (conflict value: a) equals: { PBUnit kind: #root root: 'x' key: nil index: nil. 'db' }].

"--- validation before recording ---"

seedSet value: PBSet value: #('a').
#(#has: #remove:) do: [:call |
  tr := db newTransaction.
  c that: 'rc6 test_set_invalid_element_raises_validation_error' , '[' , call , ']'
    signals: PBValidationError during: [(tr getRootObject: 's') perform: call with: #(1)].
  tr abort].
seedSet value: PBCountedSet value: #('a').
#(#countOf: #has:) do: [:call |
  tr := db newTransaction.
  c that: 'rc6 test_counted_set_invalid_element_raises_validation_error' , '[' , call , ']'
    signals: PBValidationError during: [(tr getRootObject: 's') perform: call with: #(1)].
  tr abort].

"--- the counter workloads, through linked roots (D26) ---"

seedSet value: PBCountedSet value: #('seed').
txs := (1 to: 5) collect: [:i | db newTransaction].
txs doWithIndex: [:t :i | write value: t value: [:v | (v add: 'hit') add: 't' , i printString]].
txs reverseDo: [:t | t commit].
c that: 'rc6 test_counted_set_linked_adds_from_many_transactions_compose'
  is: counts value equals: #('''hit''=5' '''seed''=1' '''t1''=1' '''t2''=1' '''t3''=1' '''t4''=1' '''t5''=1').

seedSet value: PBCountedSet value: #(10).
a := db newTransaction. b := db newTransaction.
write value: a value: [:v | (v remove: 10) add: 10.0].
write value: b value: [:v | v add: 10].
b commit.
c that: 'rc6 test_reapplied_counted_set_above_zero_keeps_the_current_form'
  is: { conflict value: a. db newTransactionDo: [:t | (typed value: (t getRootObject: 's') items) asArray] }
  equals: { 'no conflict'. #(#(false 10 2)) }.

"--- rows of test_transactions.py, test_precondition_indexes.py and test_precondition_roots.py ---"

db newTransactionDo: [:t | t setRootObject: 's' value: (t newSet add: 1). t setRootObject: 'c' value: (t newCountedSet add: 'x')].
a := db newTransaction. b := db newTransaction.
a setRootObject: 's' value: (((a getRootObject: 's') add: 2) remove: 1).
a setRootObject: 'c' value: ((a getRootObject: 'c') add: 'x').
b setRootObject: 's' value: ((b getRootObject: 's') add: 3).
b setRootObject: 'c' value: ((b getRootObject: 'c') add: 'x').
a commit.
c that: 'rc6 test_set_and_counted_set_writes_compose_through_linked_roots'
  is: { conflict value: b. members value. db newTransactionDo: [:t | (t getRootObject: 'c') countOf: 'x'] }
  equals: { 'no conflict'. #('2' '3'). 3 }.

db newTransactionDo: [:t | t setRootObject: 'c' value: (t newCountedSet add: 'x')].
a := db newTransaction. b := db newTransaction.
a setRootObject: 'c' value: (a newCountedSet add: 'y').
b setRootObject: 'c' value: (b newCountedSet add: 'z').
a commit.
c that: 'rc6 test_separately_built_sets_replace_and_conflict'
  is: { (conflict value: b) first kind. db newTransactionDo: [:t | (t getRootObject: 'c') items] }
  equals: { #root. { 'y' -> 1 } }.

db newTransactionDo: [:t | t setRootObject: 'c' value: t newCountedSet].
a := db newTransaction.
a setRootObject: 'c' value: ((a getRootObject: 'c') add: 'x').
3 timesRepeat: [db newTransactionDo: [:t | t setRootObject: 'c' value: ((t getRootObject: 'c') add: 'x')]].
a commit.
c that: 'rc6 test_reapplication_applies_the_original_intentions_once'
  is: (db newTransactionDo: [:t | (t getRootObject: 'c') countOf: 'x']) equals: 4.

db newTransactionDo: [:t | t setRootObject: 'x' value: ((t newSet add: 10) add: 20)].
a := db newTransaction. b := db newTransaction.
a setRootObject: 'x' value: (((a getRootObject: 'x') add: 10) remove: 10).
c that: 'rc6 test_unindexed_set_add_then_remove_keeps_r9: the removal after an own add records nothing'
  is: (a _readLog includes: (PBUnit kind: #element root: 'x' key: 10 index: nil)) equals: false.
b setRootObject: 'x' value: (((b getRootObject: 'x') remove: 10) add: 10.0).
b commit.
c that: 'rc6 test_unindexed_set_add_then_remove_keeps_r9'
  is: { conflict value: a. db newTransactionDo: [:t | (t getRootObject: 'x') elements] } equals: { 'no conflict'. #(20) }.

db newTransactionDo: [:t | t setRootObject: 'c' value: (t newSet add: 1)].
a := db newTransaction. b := db newTransaction.
a getRootObject: 'c'.
b removeRootObject: 'c'.
b commit.
a newMutable: 'm2' value: 1.
c that: 'rc6 test_removed_collection_root_conflicts_with_its_reader'
  is: (conflict value: a) equals: { PBUnit kind: #rootPresence root: 'c' key: nil index: nil. 'db' }.

"--- rows of test_set.py and test_counted_set.py (the collection alone) ---"

s := (((PBSet new add: 1) add: 2) add: 3) _withoutIntentions.
c that: 'rc6 test_algebra_logs_intent'
  is: { (s union: #(3 4)) _changes. (s difference: #(1 9)) _changes. (s intersection: #(2)) _changes }
  equals: { { #('add' 3). #('add' 4) }. { #('remove' 1). #('remove' 9) }.
    (s elements reject: [:e | e = 2]) collect: [:e | { 'remove'. e }] }.

{ PBSet. SetsColliding } do: [:aClass | | made |
  s := aClass fromIterable: { 3. 1. 1.0. true. 'a'. 3 }.
  made := (((aClass new add: 1) add: 3) add: true) add: 'a'.
  c that: 'rc6 test_from_iterable' , '[' , aClass name , ']'
    is: { s class == aClass. s count. (made elements allSatisfy: [:e | s has: e]). s _changes.
      [PBAvl check: (s _stateAt: 'root'). true] on: Error do: [:e | e return: e messageText].
      (aClass fromIterable: #()) count. (s has: 1.0). (s has: false) }
    equals: { true. 4. true. #(). true. 0. true. false }.
  c that: 'rc6 test_from_iterable' , '[' , aClass name , ']: an unorderable element is refused'
    signals: PBValidationError during: [aClass fromIterable: { #(1) }]].

{ PBCountedSet. SetsCollidingCounted } do: [:aClass |
  snapshot := ((aClass new add: 'a') add: 'a') _withoutIntentions.
  theirs := (snapshot remove: 'a') remove: 'a'.
  mine := snapshot remove: 'a'.
  c that: 'rc6 test_decrements_clamp_at_zero' , '[' , aClass name , ']' is: ((mine _reappliedOn: theirs) countOf: 'a') equals: 0.
  s := aClass fromIterable: { 'a'. 'b'. 'a'. 1. 1.0. true }.
  c that: 'rc6 test_from_iterable' , '[' , aClass name , ']'
    is: { s count. s totalCount. s _changes. s countOf: 'a'. s countOf: 1. s countOf: true.
      [PBAvl check: (s _stateAt: 'root'). true] on: Error do: [:e | e return: e messageText]. (aClass fromIterable: #()) count }
    equals: { 4. 6. #(). 2. 2. 1. true. 0 }].

snapshot := (PBCountedSet new add: 'a') _withoutIntentions.
mine := ((snapshot remove: 'a') remove: 'a') add: 'a'.
c that: 'rc6 test_removes_beyond_zero_then_add'
  is: { mine countOf: 'a'. (mine _reappliedOn: snapshot) countOf: 'a'. (mine _reappliedOn: (snapshot add: 'a')) countOf: 'a'.
    (mine _reappliedOn: ((snapshot add: 'a') add: 'a')) countOf: 'a'. (mine _reappliedOn: (snapshot remove: 'a')) countOf: 'a' }
  equals: #(1 1 1 2 1).

"test_reapply_matches_serial_replay: 200 random logs; the reapplication equals the ops of mine replayed one by
 one after theirs, on an independent model (counts clamped at zero)."
rng := Random seed: 7.
ok := 0.
200 timesRepeat: [| draw |
  draw := [:n | (rng next * n) truncated].
  start := (1 to: (draw value: 6)) collect: [:i | draw value: 4].
  snapshot := (start inject: PBCountedSet new into: [:acc :e | acc add: e]) _withoutIntentions.
  theirs := snapshot. mine := snapshot.
  (draw value: 8) timesRepeat: [| e | e := draw value: 4. theirs := rng next < 0.5 ifTrue: [theirs add: e] ifFalse: [theirs remove: e]].
  (draw value: 10) timesRepeat: [| e | e := draw value: 4. mine := rng next < 0.5 ifTrue: [mine add: e] ifFalse: [mine remove: e]].
  merged := mine _reappliedOn: theirs.
  model := Dictionary new.
  theirs items do: [:p | model at: p key put: p value].
  mine _changes do: [:op | | n |
    n := model at: (op at: 2) ifAbsent: [0].
    (op at: 1) = 'add' ifTrue: [model at: (op at: 2) put: n + 1] ifFalse: [n > 0 ifTrue: [model at: (op at: 2) put: n - 1]]].
  (((0 to: 3) allSatisfy: [:e | (merged countOf: e) = (model at: e ifAbsent: [0])])
      and: [merged totalCount = (merged items inject: 0 into: [:acc :p | acc + p value])])
    ifTrue: [ok := ok + 1]].
c that: 'rc6 test_reapply_matches_serial_replay' is: ok equals: 200.

"--- rows of test_collection_base.py, on a PBSet (rc6's ToySet: add is add:, discard is remove:) ---"

s := (PBSet new add: 1) add: 2.
idx := s addIndex: (PBEqualityIndex name: 'i' keySpec: PBKeySpec element).
c that: 'rc6 test_stub_has_no_changes_and_loads_lazily: a version made by mutators logs its intentions'
  is: idx _changes isEmpty equals: false.
db newTransactionDo: [:t | t setRootObject: 'ix' value: idx].
loaded := db newTransactionDo: [:t | | v | v := t getRootObject: 'ix'.
  { v _changes. v elements asSortedCollection asArray. (v getIndex: 'i') totalCount. [(v getIndex: 'i') validate: v elements. true]
    on: Error do: [:e | e return: e messageText] }].
c that: 'rc6 test_stub_has_no_changes_and_loads_lazily: a loaded version has no intentions and keeps its index'
  is: loaded equals: { #(). #(1 2). 2. true }.
db newTransactionDo: [:t | t setRootObject: 'ix' value: ((t getRootObject: 'ix') add: 3)].
again := db newTransactionDo: [:t | | v | v := t getRootObject: 'ix'.
  { v elements asSortedCollection asArray. (v getIndex: 'i') totalCount. [(v getIndex: 'i') validate: v elements. true]
    on: Error do: [:e | e return: e messageText] }].
c that: 'rc6 test_stub_has_no_changes_and_loads_lazily: a mutation of a loaded version persists again, its index maintained'
  is: again equals: #(#(1 2 3) 3 true).

s := PBSet new add: 1.
c that: 'rc6 test_logged_is_immutable_extension'
  is: { s _changes. (s add: 2) _changes. s _changes } equals: { { #('add' 1) }. { #('add' 1). #('add' 2) }. { #('add' 1) } }.

s := (PBSet new addIndex: (PBEqualityIndex name: 'i' keySpec: PBKeySpec element)) add: 1.
{ (s add: 1) -> #('add' 1). (s remove: 9) -> #('remove' 9) } do: [:pair | | new |
  new := pair key.
  c that: 'rc6 test_blind_writes_log_intent_without_index_work' , '[' , pair value first , ']'
    is: { new ~~ s. new _changes = (s _changes copyWith: pair value). new _indexes == s _indexes.
      (new _stateAt: 'root') == (s _stateAt: 'root'). new elements }
    equals: #(true true true true #(1))].
c that: 'rc6 test_blind_writes_log_intent_without_index_work: an index change is no op of the record, and marks the version whole'
  is: { s _changes. s _isWhole } equals: { { #('add' 1) }. true }.

snapshot := (PBSet new add: 1) _withoutIntentions.
c that: 'rc6 test_blind_discard_wins_over_concurrent_add'
  is: ((snapshot remove: 5) _reappliedOn: (snapshot add: 5)) elements equals: #(1).

snapshot := (((PBSet new add: 1) add: 2) add: 3) _withoutIntentions.
mine := (((((snapshot add: 10) remove: 1) add: 1) remove: 2) add: 11) remove: 11.
theirs := (snapshot add: 20) remove: 3.
c that: 'rc6 test_reapply_replays_net_effect'
  is: { (mine _reappliedOn: theirs) elements asSortedCollection asArray. theirs elements asSortedCollection asArray.
    mine elements asSortedCollection asArray }
  equals: #(#(1 10 20) #(1 2 20) #(1 3 10)).

c that: 'rc6 test_reapply_on_other_type_raises'
  signals: PBValidationError during: [(PBSet new add: 1) _reappliedOn: PBIndexSet new].

space close.

"--- A-3 (Task 14, pre-flight F20): indexed removals and the exact form ---
 The cases run in the standalone and the group mode (a filler commit first in every round, so the commit is
 decided by the diff under the root and reapplied there; rc6 runs them in its group mode too). a3Db answers a
 fresh database 'db' in a new space of the mode; a3Write sets the root x (or s) of aTr to aBlock of its value;
 a3Moved commits another root (rc6 _moved), so the reapplication runs on a root that moved. The two
 RepeatedKeysDictionary rows of test_own_write_then_removal_against_exact_form_swap write a multimap and are n/a
 here (P4-10)."
a3Spaces := Atom on: 0.
a3Db := [:aMode | | i dir s |
  a3Spaces swap: [:old | i := old + 1. i].
  dir := base / ('a3-' , aMode , '-' , i printString).
  aMode = 'group'
    ifTrue: [s := SetsRecordsGroupSpace storage: (PBFileStorage path: dir pathString). s newDatabase: 'filler']
    ifFalse: [s := PBObjectSpace storage: (PBFileStorage path: dir pathString)].
  s newDatabase: 'db'].
a3Write := [:aTr :aName :aBlock | aTr setRootObject: aName value: (aBlock value: (aTr getRootObject: aName))].
a3Moved := [:aDb | aDb newTransactionDo: [:t | t setRootObject: 'other' value: ((t getRootObject: 'other') ifNil: [0]) + 1]].
a3Conflict := [:aTr | [aTr commit. 'no conflict'] on: PBConflictError do: [:err | err return: { err unit. err messageText }]].
"{ is a Float. the value } of each element, sorted by printString; the same with the count for items."
a3Typed := [:anArray | (anArray collect: [:e | { e class == Float. e }]) asSortedCollection: [:p :q | p printString <= q printString]].
a3Valid := [:aColl | [(aColl getIndex: 'e') validate: aColl elements. true] on: Error do: [:err | err return: err messageText]].
a3Index := [PBEqualityIndex name: 'e' keySpec: PBKeySpec element].
#('standalone' 'group') do: [:aMode |
  "test_reapplied_set_keeps_the_exact_form (R34): the exact form the transaction's own sequence leaves."
  { { 'remove_then_add'. #(10 20). [:v | (v remove: 10) add: 10.0]. #(#(false 20) #(true 10.0)) }.
    { 'first_add_wins'. #(20). [:v | (v add: 10.0) add: 10]. #(#(false 20) #(true 10.0)) }.
    { 'add_remove_add'. #(20). [:v | ((v add: 10) remove: 10) add: 10.0]. #(#(false 20) #(true 10.0)) }.
    { 'present_add_keeps'. #(10 20). [:v | v add: 10.0]. #(#(false 10) #(false 20)) } } do: [:case |
    #(false true) do: [:indexed | | adb outcome |
      adb := a3Db value: aMode.
      adb newTransactionDo: [:t | | coll |
        coll := t newSet.
        (case at: 2) do: [:each | coll := coll add: each].
        t setRootObject: 's' value: (indexed ifTrue: [coll addIndex: a3Index value] ifFalse: [coll])].
      a := adb newTransaction.
      a3Write value: a value: 's' value: (case at: 3).
      a3Moved value: adb.
      outcome := a3Conflict value: a.
      c that: 'rc6 test_reapplied_set_keeps_the_exact_form[' , (case at: 1) , '-' , (indexed ifTrue: ['indexed'] ifFalse: ['plain'])
          , '] [' , aMode , ']'
        is: { outcome. adb newTransactionDo: [:t | | v | v := t getRootObject: 's'.
          { (a3Typed value: v elements) asArray. indexed ifTrue: [a3Valid value: v] ifFalse: [true] }] }
        equals: { 'no conflict'. { case at: 4. true } }.
      adb space close]].
  "test_reapplied_counted_set_keeps_the_exact_form: through zero, the re-adding member's form; above zero,
   the stored one."
  #(false true) do: [:indexed | | adb outcome |
    adb := a3Db value: aMode.
    adb newTransactionDo: [:t | | coll |
      coll := (((t newCountedSet add: 10) add: 20) add: 30) add: 30.
      t setRootObject: 's' value: (indexed ifTrue: [coll addIndex: a3Index value] ifFalse: [coll])].
    a := adb newTransaction.
    a3Write value: a value: 's' value: [:v | ((((v remove: 10) add: 10.0) add: 20.0) remove: 30) add: 30.0].
    a3Moved value: adb.
    outcome := a3Conflict value: a.
    c that: 'rc6 test_reapplied_counted_set_keeps_the_exact_form[' , (indexed ifTrue: ['indexed'] ifFalse: ['plain']) , '] [' , aMode , ']'
      is: { outcome. adb newTransactionDo: [:t | | v | v := t getRootObject: 's'.
        { (typed value: v items) asArray. indexed ifTrue: [a3Valid value: v] ifFalse: [true] }] }
      equals: { 'no conflict'. { #(#(false 20 2) #(false 30 2) #(true 10.0 1)). true } }.
    adb space close].
  "test_counted_set_exact_form_concurrent_change (test_precondition_indexes.py): a concurrent commit replaced
   the stored 10 by an equal 10.0 with the same count. Indexed: A's decrement would take 10.0 out of the
   index with a key never computed, so remove: recorded the #count unit whose token holds the exact stored
   member, a declared conflict. Unindexed: the decrement composes (D26)."
  #(true false) do: [:indexed | | adb outcome |
    adb := a3Db value: aMode.
    adb newTransactionDo: [:t | | coll |
      coll := (t newCountedSet add: 10) add: 20.
      t setRootObject: 'c' value: (indexed ifTrue: [coll addIndex: a3Index value] ifFalse: [coll])].
    a := adb newTransaction. b := adb newTransaction.
    a3Write value: a value: 'c' value: [:v | v remove: 10].
    a3Write value: b value: 'c' value: [:v | (v remove: 10) add: 10.0].
    b commit.
    outcome := a3Conflict value: a.
    c that: 'rc6 test_counted_set_exact_form_concurrent_change[' , (indexed ifTrue: ['indexed'] ifFalse: ['unindexed']) , '] [' , aMode , ']'
      is: { outcome isString ifTrue: [outcome] ifFalse: [outcome first].
        adb newTransactionDo: [:t | (typed value: (t getRootObject: 'c') items) asArray] }
      equals: (indexed
        ifTrue: [{ PBUnit kind: #count root: 'c' key: 10 index: nil. #(#(false 20 1) #(true 10.0 1)) }]
        ifFalse: [{ 'no conflict'. #(#(false 20 1)) }]).
    adb space close].
  "test_indexed_counted_set_concurrent_counts_compose: increments take no precondition and a decrement
   composes with concurrent changes of other elements; a concurrent change of the decremented element's count
   conflicts on its #count unit."
  [| adb outcome |
    adb := a3Db value: aMode.
    adb newTransactionDo: [:t | t setRootObject: 'c' value: ((((t newCountedSet add: 10) add: 10) add: 20) addIndex: a3Index value)].
    a := adb newTransaction. b := adb newTransaction.
    a3Write value: a value: 'c' value: [:v | (v remove: 10) add: 30].
    a3Write value: b value: 'c' value: [:v | (v add: 20) add: 30].
    b commit.
    outcome := a3Conflict value: a.
    c that: 'rc6 test_indexed_counted_set_concurrent_counts_compose: counts compose [' , aMode , ']'
      is: { outcome. adb newTransactionDo: [:t | | v | v := t getRootObject: 'c'. { (typed value: v items) asArray. a3Valid value: v }] }
      equals: { 'no conflict'. { #(#(false 10 1) #(false 20 2) #(false 30 2)). true } }.
    a := adb newTransaction. b := adb newTransaction.
    a3Write value: a value: 'c' value: [:v | v remove: 10].
    a3Write value: b value: 'c' value: [:v | v add: 10].
    b commit.
    outcome := a3Conflict value: a.
    c that: 'rc6 test_indexed_counted_set_concurrent_counts_compose: a decrement over a concurrent change of its count conflicts [' , aMode , ']'
      is: (outcome isString ifTrue: [outcome] ifFalse: [outcome first])
      equals: (PBUnit kind: #count root: 'c' key: 10 index: nil).
    adb space close] value.
  "test_own_write_then_removal_against_exact_form_swap: A writes a key or an element, then removes or replaces
   it (R9 would skip the second recording); B swaps the stored 10 for 10.0 (or adds an equal member of another
   form). The conflict is declared on the unit before any reapplication, never the reapplication's fail-closed
   #whole."
  { { 'Set'. [:t | (t newSet add: 10) add: 20]. [:v | (v add: 10) remove: 10]. [:v | (v remove: 10) add: 10.0]. #element. 10 }.
    { 'Set-union'. [:t | (t newSet add: 10) add: 20]. [:v | (v union: #(10)) remove: 10]. [:v | (v remove: 10) add: 10.0]. #element. 10 }.
    { 'Set-absent'. [:t | (t newSet add: 10) add: 20]. [:v | (v add: 30) remove: 30]. [:v | v add: 30.0]. #element. 30 }.
    { 'CountedSet'. [:t | (t newCountedSet add: 10) add: 20]. [:v | ((v add: 10) remove: 10) remove: 10]. [:v | (v remove: 10) add: 10.0]. #count. 10 }.
    { 'Dictionary'. [:t | t newDictionary setAt: 'a' value: 10]. [:v | (v setAt: 'a' value: 11) removeAt: 'a']. [:v | v setAt: 'a' value: 10.0]. #key. 'a' }.
    { 'Dictionary-replace'. [:t | t newDictionary setAt: 'a' value: 10]. [:v | (v setAt: 'a' value: 11) setAt: 'a' value: 12]. [:v | v setAt: 'a' value: 10.0]. #key. 'a' }.
    { 'HashDictionary'. [:t | t newHashDictionary setAt: 'a' value: 10]. [:v | (v setAt: 'a' value: 11) removeAt: 'a']. [:v | v setAt: 'a' value: 10.0]. #key. 'a' }.
    { 'HashDictionary-replace'. [:t | t newHashDictionary setAt: 'a' value: 10]. [:v | (v setAt: 'a' value: 11) setAt: 'a' value: 12]. [:v | v setAt: 'a' value: 10.0]. #key. 'a' }.
    { 'List'. [:t | t newList extend: #(10 20)]. [:v | (v setAt: 0 value: 11) setAt: 0 value: 12]. [:v | v setAt: 0 value: 10.0]. #position. 0 } } do: [:case |
    | adb outcome |
    adb := a3Db value: aMode.
    adb newTransactionDo: [:t | t setRootObject: 'x' value: (((case at: 2) value: t) addIndex: a3Index value)].
    a := adb newTransaction. b := adb newTransaction.
    a3Write value: a value: 'x' value: (case at: 3).
    a3Write value: b value: 'x' value: (case at: 4).
    b commit.
    outcome := a3Conflict value: a.
    c that: 'rc6 test_own_write_then_removal_against_exact_form_swap[' , (case at: 1) , '] [' , aMode , ']'
      is: (outcome isString ifTrue: [outcome] ifFalse: [{ outcome first. (outcome last includesSubstring: 'cannot take this transaction') }])
      equals: { PBUnit kind: (case at: 5) root: 'x' key: (case at: 6) index: nil. false }.
    adb space close]].
c report.
