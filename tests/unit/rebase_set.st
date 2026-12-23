"EXPECT: ok 7"
"PBSet written to a root replaces it (phase 4, Task 8; rewritten in place from PBSet rebaseOnto:,
 plan Task 16, decision P4-17; rc6 spec R1, R10, R11 and section 9, 'What is retired'; decision P4-22).
 The blind-write merge that replayed the last intent per element onto the current version is retired: a PBSet assigned with
 setRootObject:value: that does not derive from the root's base collection is written as an object root
 (R11). It replaces the root when the root is unchanged, and a concurrent change of the root conflicts,
 naming #root; a read of the root records #whole until linked collections record finer units (Task 9),
 so a read-modify-write over a concurrent change conflicts naming #whole. Two read-modify-writes in
 sequence compose, each on the version the other committed. The contents expected are those rc6 gives
 for the same calls (rc6 test_transactions: test_blind_writes_of_two_transactions_conflict and
 test_read_then_concurrent_remove_is_a_conflict, by collection)."
Import from: 'protobase'.
Import from: '_check'.

| c base space db a b e unit conflict read content |
c := Check new.
base := FileSystem temp / ('pbst-rebase-set-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space newDatabase: 'db'.
unit := [:k | PBUnit kind: k root: 'r' key: nil index: nil].
conflict := [:aTr | [aTr commit. 'no conflict'] on: PBConflictError do: [:err | err return: err unit]].
read := [db newTransaction getRootObject: 'r'].
content := [:aColl | (aColl elements asSortedCollection: [:p :q | p printString <= q printString]) asArray].
db newTransactionDo: [:t | t setRootObject: 'r' value: (t newSet add: 'old')].

"Written onto an unchanged root: it replaces it."
db newTransactionDo: [:t | t setRootObject: 'r' value: ((t newSet add: 1) add: 2)].
c that: 'a written set replaces the root' is: (content value: read value) equals: #(1 2).

"Two blind writes: the later commit conflicts, naming #root, and the earlier one stays."
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'r' value: (a newSet add: 'x').
b setRootObject: 'r' value: (b newSet add: 'y').
b commit.
c that: 'a blind set over a concurrent change conflicts' is: (conflict value: a) equals: (unit value: #root).
c that: 'the committed one is the root, unmerged' is: (content value: read value) equals: #('y').

"A read-modify-write over a concurrent change: a conflict naming #whole."
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'r' value: ((a getRootObject: 'r') add: 'k').
b setRootObject: 'r' value: ((b getRootObject: 'r') remove: 'y').
b commit.
c that: 'a read-modify-write over a concurrent change conflicts naming #whole' is: (conflict value: a) equals: (unit value: #whole).
c that: 'the concurrent change stays' is: (content value: read value) equals: #().

"Two read-modify-writes in sequence compose."
db newTransactionDo: [:t | t setRootObject: 'r' value: ((t getRootObject: 'r') add: 1)].
db newTransactionDo: [:t | t setRootObject: 'r' value: (((t getRootObject: 'r') add: 1.0) add: 'm')].
c that: 'read-modify-writes in sequence compose' is: (content value: read value) equals: { 'm'. 1 }.

"The merge is retired."
c that: 'rebaseOnto: is not understood' signals: MessageNotUnderstood during: [PBSet new rebaseOnto: PBSet new].
space close.
c report displayNl.
