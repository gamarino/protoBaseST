"EXPECT: ok 8"
"A new PBCountedSet or PBRepeatedKeysDictionary written to a root replaces it (phase 4, Task 8; rewritten
 in place from the rebase of their empty logs, Task 16 review I1, decision P4-17; rc6 spec R11 and
 section 9, 'What is retired'; decision P4-22). Before, a fresh empty one written as an unread root kept
 the committed content, because its rebase onto the current value answered that value unchanged; now it
 is an unlinked collection written as an object root, so it replaces the root, compared against the
 root's base value. The currents are the roots 'bag' (a CountedSet) and 'multi' (a
 RepeatedKeysDictionary) of a copy of the database vector."
Import from: 'protobase'.
Import from: '_check'.

| c base dir space db bag multi a b e |
c := Check new.
base := FileSystem temp / ('pbst-rebase-counters-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
dir := base / 'database'.
dir ensureCreateDirectory.
'../conformance/vectors/database' asFileReference files do: [:f | f copyTo: dir / f basename].
space := PBObjectSpace storage: (PBFileStorage path: dir).
db := space openDatabase: 'db'.
bag := db newTransaction getRootObject: 'bag'.
multi := db newTransaction getRootObject: 'multi'.
c that: 'the current bag holds elements' isTrue: bag count > 0.
c that: 'the current multimap holds keys' isTrue: multi count > 0.
db newTransactionDo: [:t | t setRootObject: 'bag' value: t newCountedSet].
c that: 'an empty PBCountedSet written to the bag replaces it' is: (db newTransaction getRootObject: 'bag') count equals: 0.
db newTransactionDo: [:t | t setRootObject: 'multi' value: PBRepeatedKeysDictionary new].
c that: 'an empty PBRepeatedKeysDictionary written to the multimap replaces it'
  is: (db newTransaction getRootObject: 'multi') count equals: 0.
"Over a concurrent change: a conflict naming #root."
a := db newTransaction.
b := db newTransaction.
a setRootObject: 'bag' value: (a newCountedSet add: 'a').
b setRootObject: 'bag' value: ((b getRootObject: 'bag') add: 'b').
b commit.
e := [a commit. nil] on: PBConflictError do: [:err | err return: err].
c that: 'a new counted set over a concurrent change conflicts'
  is: (e isNil ifTrue: [nil] ifFalse: [e unit]) equals: (PBUnit kind: #root root: 'bag' key: nil index: nil).
c that: 'the concurrent change stays' is: ((db newTransaction getRootObject: 'bag') countOf: 'b') equals: 1.
c that: 'rebaseOnto: is not understood' signals: MessageNotUnderstood during: [PBCountedSet new rebaseOnto: bag].
c that: 'nor by a multimap' signals: MessageNotUnderstood during: [PBRepeatedKeysDictionary new rebaseOnto: multi].
space close.
c report displayNl.
