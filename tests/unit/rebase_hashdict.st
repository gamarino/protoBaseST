"EXPECT: ok 9"
"PBHashDictionary written to a root replaces it (phase 4, Task 8; rewritten in place from PBHashDictionary rebaseOnto:,
 plan Task 16, decision P4-17; rc6 spec R1, R10, R11 and section 9, 'What is retired'; decision P4-22).
 The blind-write merge that replayed the net effect of its operation log onto the current version is retired: a PBHashDictionary assigned with
 setRootObject:value: that does not derive from the root's base collection is written as an object root
 (R11). It replaces the root when the root is unchanged, and a concurrent change of the root conflicts,
 naming #root. A read-modify-write goes through the transaction's linked copy (Task 9): over a concurrent
 change of another key it composes, its intentions reapplied on the current collection (R34), and over a
 concurrent change of the key it wrote it conflicts naming #key. Two read-modify-writes in sequence
 compose, each on the version the other committed. The contents expected are those rc6 gives
 for the same calls (rc6 test_transactions: test_blind_writes_of_two_transactions_conflict and
 test_read_then_concurrent_remove_is_a_conflict, by collection)."
Import from: 'protobase'.
Import from: '_check'.

| c base space db a b e unit conflict read content |
c := Check new.
base := FileSystem temp / ('pbst-rebase-hashdict-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space newDatabase: 'db'.
unit := [:k | PBUnit kind: k root: 'r' key: nil index: nil].
conflict := [:aTr | [aTr commit. 'no conflict'] on: PBConflictError do: [:err | err return: err unit]].
read := [db newTransaction getRootObject: 'r'].
content := [:aColl | (aColl items asSortedCollection: [:p :q | p key printString <= q key printString]) asArray collect: [:each | each key -> each value]].
db newTransactionDo: [:t | t setRootObject: 'r' value: (t newHashDictionary setAt: 'old' value: 0)].

"Written onto an unchanged root: it replaces it."
db newTransactionDo: [:t | t setRootObject: 'r' value: ((t newHashDictionary setAt: 'a' value: 1) setAt: 'b' value: 2)].
c that: 'a written hash dictionary replaces the root' is: (content value: read value) equals: { 'a' -> 1. 'b' -> 2 }.

"Two blind writes: the later commit conflicts, naming #root, and the earlier one stays."
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'r' value: (a newHashDictionary setAt: 'x' value: 'A').
b setRootObject: 'r' value: (b newHashDictionary setAt: 'y' value: 'B').
b commit.
c that: 'a blind hash dictionary over a concurrent change conflicts' is: (conflict value: a) equals: (unit value: #root).
c that: 'the committed one is the root, unmerged' is: (content value: read value) equals: { 'y' -> 'B' }.

"A read-modify-write over a concurrent change of another key composes (Task 9, R34)."
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'r' value: ((a getRootObject: 'r') setAt: 'k' value: 'A').
b setRootObject: 'r' value: ((b getRootObject: 'r') removeAt: 'y').
b commit.
c that: 'a read-modify-write over a concurrent change of another key composes' is: (conflict value: a) equals: 'no conflict'.
c that: 'both changes stay' is: (content value: read value) equals: { 'k' -> 'A' }.

"A read-modify-write over a concurrent change of the key it wrote conflicts naming #key."
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'r' value: ((a getRootObject: 'r') setAt: 'k' value: 'B').
b setRootObject: 'r' value: ((b getRootObject: 'r') setAt: 'k' value: 'C').
b commit.
c that: 'a read-modify-write over a concurrent change of its key conflicts naming #key'
  is: (conflict value: a) equals: (PBUnit kind: #key root: 'r' key: 'k' index: nil).
c that: 'the concurrent change stays' is: (content value: read value) equals: { 'k' -> 'C' }.

"Two read-modify-writes in sequence compose."
db newTransactionDo: [:t | t setRootObject: 'r' value: ((t getRootObject: 'r') setAt: 1 value: 'one')].
db newTransactionDo: [:t | t setRootObject: 'r' value: (((t getRootObject: 'r') setAt: 1.0 value: 'uno') setAt: 'm' value: 2)].
c that: 'read-modify-writes in sequence compose' is: (content value: read value) equals: { 'k' -> 'C'. 'm' -> 2. 1 -> 'uno' }.

"The merge is retired."
c that: 'rebaseOnto: is not understood' signals: MessageNotUnderstood during: [PBHashDictionary new rebaseOnto: PBHashDictionary new].
space close.
c report displayNl.
