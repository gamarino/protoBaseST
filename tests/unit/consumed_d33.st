"EXPECT: ok 11"
"Reused collections replace the root they are written to (phase 4, Task 8; rewritten in place from the
 D33 consumed marks of plan Task 16, decision P4-17; rc6 spec R11 and section 9, 'What is retired'). A
 collection written to a root that does not derive from that root's base collection through recorded
 operations is written as an object root: it replaces the root, compared against the root's base value.
 rc6 R11 names the sources: a collection created separately, obtained from another root, from another
 transaction or from a Snapshot. Each one below replaces, never merges, and conflicts over a concurrent
 change. The D33 consumed mark, which kept a committed collection from replaying its log twice, has
 nothing left to guard and is retired (decision P4-22): a commit leaves the collections it wrote
 unchanged."
Import from: 'protobase'.
Import from: '_check'.

| c base space db v kept a b e snap conflict root |
c := Check new.
base := FileSystem temp / ('pbst-consumed-d33-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space newDatabase: 'db'.
root := [:n | PBUnit kind: #root root: n key: nil index: nil].
conflict := [:aTr | [aTr commit. nil] on: PBConflictError do: [:err | err return: err unit]].
db newTransactionDo: [:t |
  t setRootObject: 'd' value: (t newDictionary setAt: 'base' value: 0).
  t setRootObject: 'other' value: (t newDictionary setAt: 'o' value: 1)].

"From another transaction: a committed collection reused later."
a := db newTransaction.
v := a newDictionary setAt: 'a' value: 1.
a setRootObject: 'kept' value: v.
a commit.
c that: 'a commit leaves the collection it wrote unchanged' is: v items equals: { 'a' -> 1 }.
db newTransactionDo: [:t | t setRootObject: 'd' value: (v setAt: 'b' value: 2)].
c that: 'from another transaction: it replaces' is: (db newTransaction getRootObject: 'd') items
  equals: { 'a' -> 1. 'b' -> 2 }.
db newTransactionDo: [:t | t setRootObject: 'd' value: (v setAt: 'c' value: 3)].
c that: 'and may be written again' is: (db newTransaction getRootObject: 'd') keys asArray equals: #('a' 'c').

"From another root."
db newTransactionDo: [:t | t setRootObject: 'd' value: ((t getRootObject: 'other') setAt: 'x' value: 9)].
c that: 'from another root: it replaces' is: (db newTransaction getRootObject: 'd') keys asArray equals: #('o' 'x').
c that: 'and the other root is unchanged' is: (db newTransaction getRootObject: 'other') keys asArray equals: #('o').

"From a snapshot."
snap := db snapshotAt: db history first.
db newTransactionDo: [:t | t setRootObject: 'd' value: (t newDictionary setAt: 'later' value: 1)].
db newTransactionDo: [:t | t setRootObject: 'd' value: ((snap getRootObject: 'd') setAt: 'y' value: 1)].
c that: 'from a snapshot: it replaces' is: (db newTransaction getRootObject: 'd') keys asArray equals: #('o' 'x' 'y').

"Created separately, over a concurrent change: a conflict naming #root."
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'd' value: (a newDictionary setAt: 'mine' value: 1).
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'theirs' value: 1).
b commit.
c that: 'a separately created collection over a concurrent change conflicts'
  is: (conflict value: a) equals: (root value: 'd').
c that: 'and the concurrent change stays' is: ((db newTransaction getRootObject: 'd') has: 'theirs') equals: true.

"Reused from another transaction, over a concurrent change: a conflict too."
kept := db newTransaction getRootObject: 'kept'.
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'd' value: (kept setAt: 'k' value: 1).
b setRootObject: 'd' value: (b newDictionary setAt: 'z' value: 1).
b commit.
c that: 'a reused collection over a concurrent change conflicts' is: (conflict value: a) equals: (root value: 'd').
c that: 'the consumed mark is retired' signals: MessageNotUnderstood during: [kept markConsumed].
c that: 'and so is the cell' signals: MessageNotUnderstood during: [kept consumed].
space close.
c report displayNl.
