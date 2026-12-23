"EXPECT: ok 7"
"PBCountedSet written to a root replaces it (phase 4, Task 8; rewritten in place from PBCountedSet rebaseOnto:,
 plan Task 22, D26, decision P4-17; rc6 spec R1, R10, R11 and section 9, 'What is retired'; decision P4-22).
 The blind-write merge that replayed the composed counter transform per element onto the current version is retired: a PBCountedSet assigned with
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
base := FileSystem temp / ('pbst-rebase-counted-set-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space newDatabase: 'db'.
unit := [:k | PBUnit kind: k root: 'r' key: nil index: nil].
conflict := [:aTr | [aTr commit. 'no conflict'] on: PBConflictError do: [:err | err return: err unit]].
read := [db newTransaction getRootObject: 'r'].
content := [:aColl | (aColl items collect: [:each | each key printString , '=' , each value printString]) asSortedCollection asArray].
db newTransactionDo: [:t | t setRootObject: 'r' value: (((t newCountedSet add: 'x') add: 'x') add: 'x')].

"Written onto an unchanged root: it replaces it."
db newTransactionDo: [:t | t setRootObject: 'r' value: ((((((t newCountedSet add: 'x') add: 'x') add: 'x') add: 'x') add: 'x'))].
c that: 'a written counted set replaces the root' is: (content value: read value) equals: #('''x''=5').

"Two blind writes: the later commit conflicts, naming #root, and the earlier one stays."
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'r' value: (a newCountedSet add: 'x').
b setRootObject: 'r' value: ((b newCountedSet add: 'y') add: 'y').
b commit.
c that: 'a blind counted set over a concurrent change conflicts' is: (conflict value: a) equals: (unit value: #root).
c that: 'the committed one is the root, unmerged' is: (content value: read value) equals: #('''y''=2').

"A read-modify-write over a concurrent change: a conflict naming #whole."
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'r' value: ((a getRootObject: 'r') add: 'y').
b setRootObject: 'r' value: ((b getRootObject: 'r') remove: 'y').
b commit.
c that: 'a read-modify-write over a concurrent change conflicts naming #whole' is: (conflict value: a) equals: (unit value: #whole).
c that: 'the concurrent change stays' is: (content value: read value) equals: #('''y''=1').

"Two read-modify-writes in sequence compose."
db newTransactionDo: [:t | t setRootObject: 'r' value: (((t getRootObject: 'r') add: 'y') add: 1)].
db newTransactionDo: [:t | t setRootObject: 'r' value: ((((t getRootObject: 'r') remove: 'y') remove: 'y') add: 1.0)].
c that: 'read-modify-writes in sequence compose' is: (content value: read value) equals: #('1=2').

"The merge is retired."
c that: 'rebaseOnto: is not understood' signals: MessageNotUnderstood during: [PBCountedSet new rebaseOnto: PBCountedSet new].
space close.
c report displayNl.
