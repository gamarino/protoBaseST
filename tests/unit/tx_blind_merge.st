"EXPECT: ok 12"
"Blind writes of collections conflict (phase 4, Task 8; rc6 spec R1, R10, R11 and section 9, 'What is
 retired'; rewritten in place from the blind-write merge tests, decision P4-17). A collection assigned
 to a root with setRootObject:value: is an unlinked value (R11): the write is that of an object root, it
 records #root with the root's base value, and it replaces the root when the root is unchanged. Two
 transactions that each set the root 'tags' without reading it no longer merge: the later commit
 conflicts naming #root, for a PBDictionary, a PBHashDictionary, a PBSet and a PBList alike. Concurrent
 writers of one collection compose through linked copies (rc6 section 9, Task 9). A committed collection
 reused in a later write replaces the root (the D33 consumed mark is retired with the merge)."
Import from: 'protobase'.
Import from: '_check'.

| c base space db a b tags reused conflict unitOf root sorted |
c := Check new.
base := FileSystem temp / ('pbst-tx-blind-merge-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space newDatabase: 'db'.
root := [:n | PBUnit kind: #root root: n key: nil index: nil].
conflict := [:aTr | [aTr commit. nil] on: PBConflictError do: [:err | err return: err]].
unitOf := [:err | err isNil ifTrue: ['no conflict'] ifFalse: [err unit]].
sorted := [:anArray | (anArray asSortedCollection: [:p :q | p printString <= q printString]) asArray].

"Dictionaries, onto an absent root first: A creates it, B's creation of the same absent root conflicts."
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'tags' value: (a newDictionary setAt: 'urgent' value: true).
b setRootObject: 'tags' value: (b newDictionary setAt: 'paid' value: false).
a commit.
c that: 'a second creator of an absent root conflicts naming #root'
  is: (unitOf value: (conflict value: b)) equals: (root value: 'tags').
tags := db newTransaction getRootObject: 'tags'.
c that: 'the first creator''s dictionary is the root, unmerged' is: tags keys asArray equals: #('urgent').

"Onto an existing root: the later blind write conflicts, the earlier one replaced the root."
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'tags' value: ((a newDictionary setAt: 'late' value: 1) setAt: 'shared' value: 'A').
b setRootObject: 'tags' value: (b newDictionary setAt: 'shared' value: 'B').
b commit.
c that: 'a blind dictionary over a concurrent change conflicts'
  is: (unitOf value: (conflict value: a)) equals: (root value: 'tags').
tags := db newTransaction getRootObject: 'tags'.
c that: 'the committed write replaced the root (R11)' is: tags items equals: { 'shared' -> 'B' }.

"A blind write over an unchanged root replaces it: a removeAt: of a new dictionary removes nothing there."
db newTransactionDo: [:t | t setRootObject: 'tags' value: (t newDictionary removeAt: 'shared')].
c that: 'a blind write over an unchanged root replaces it'
  is: (db newTransaction getRootObject: 'tags') count equals: 0.

"PBHashDictionary and PBSet."
db newTransactionDo: [:t | t setRootObject: 'h' value: t newHashDictionary. t setRootObject: 's' value: t newSet].
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'h' value: (a newHashDictionary setAt: 1 value: 'one').
b setRootObject: 'h' value: (b newHashDictionary setAt: 2 value: 'two').
b commit.
c that: 'blind hash dictionaries conflict' is: (unitOf value: (conflict value: a)) equals: (root value: 'h').
c that: 'the committed hash dictionary is the root' is: (db newTransaction getRootObject: 'h') keys asArray
  equals: #(2).
a := db newTransaction.
b := db newTransaction.
a setRootObject: 's' value: (a newSet add: 'x').
b setRootObject: 's' value: (b newSet add: 'y').
b commit.
c that: 'blind sets conflict' is: (unitOf value: (conflict value: a)) equals: (root value: 's').
c that: 'the committed set is the root' is: (sorted value: (db newTransaction getRootObject: 's') elements asArray)
  equals: #('y').

"A blind PBList conflicts too: no last writer wins."
db newTransactionDo: [:t | t setRootObject: 'list' value: t newList].
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'list' value: (a newList appendLast: 'A').
b setRootObject: 'list' value: (b newList appendLast: 'B').
a commit.
c that: 'a blind list over a concurrent change conflicts' is: (unitOf value: (conflict value: b)) equals: (root value: 'list').
c that: 'the first committed list is the root' is: (db newTransaction getRootObject: 'list') elements asArray
  equals: #('A').

"A committed collection, reused in a later write, replaces the root (no consumed mark, no replay)."
a := db newTransaction.
reused := a newDictionary setAt: 'only' value: 1.
a setRootObject: 'd33' value: reused.
a commit.
db newTransactionDo: [:t | t setRootObject: 'd33' value: (t newDictionary setAt: 'other' value: 2)].
db newTransactionDo: [:t | t setRootObject: 'd33' value: (reused setAt: 'again' value: 3)].
c that: 'the reused value replaced the root' is: (db newTransaction getRootObject: 'd33') keys asArray
  equals: #('again' 'only').

space close.
c report displayNl.
