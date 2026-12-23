"EXPECT: ok 6"
"A root write substitutes; setRootObject:value:replace: is retired (phase 4, Task 8; rc6 spec R1, R11 and
 section 9, 'What is retired'; decision P4-22; rewritten in place from the replace: tests, decision
 P4-17). Every setRootObject:value: now does what replace: true did: the collection written is the
 root's new value, compared against the root's base value, never merged. setRootObject:value:replace:
 is not understood (no compatibility shim). A removal followed by a set of the same name in one
 transaction leaves the last write, and the transaction's own writes compare against its base once:
 a concurrent change of the root conflicts."
Import from: 'protobase'.
Import from: '_check'.

| c base space db a b t e |
c := Check new.
base := FileSystem temp / ('pbst-tx-replace-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space newDatabase: 'db'.
db newTransactionDo: [:x | x setRootObject: 'tags' value: (x newDictionary setAt: 'old' value: 0)].

c that: 'setRootObject:value:replace: is not understood' signals: MessageNotUnderstood
  during: [db newTransaction setRootObject: 'tags' value: 1 replace: true].

"A write substitutes: only its keys remain."
db newTransactionDo: [:x | x setRootObject: 'tags' value: (x newDictionary setAt: 'b' value: 2)].
c that: 'a written dictionary substitutes' is: (db newTransaction getRootObject: 'tags') keys asArray equals: #('b').

"A removal, then a set of the same name: the last write."
t := db newTransaction.
t removeRootObject: 'tags'.
t setRootObject: 'tags' value: (t newDictionary setAt: 'd' value: 4).
t setRootObject: 'tags' value: (t newDictionary setAt: 'e' value: 5).
t commit.
c that: 'remove then set: the last write' is: (db newTransaction getRootObject: 'tags') keys asArray equals: #('e').

"The same sequence over a concurrent change conflicts: the first write recorded the base value."
a := db newTransaction.
b := db newTransaction.
a removeRootObject: 'tags'.
a setRootObject: 'tags' value: (a newDictionary setAt: 'f' value: 6).
b setRootObject: 'tags' value: (b newDictionary setAt: 'g' value: 7).
b commit.
e := [a commit. nil] on: PBConflictError do: [:err | err return: err].
c that: 'over a concurrent change it conflicts naming #root'
  is: (e isNil ifTrue: [nil] ifFalse: [e unit]) equals: (PBUnit kind: #root root: 'tags' key: nil index: nil).
c that: 'and the concurrent write stays' is: (db newTransaction getRootObject: 'tags') keys asArray equals: #('g').
c that: 'the expected token is the base value''s, recorded by the first write'
  is: (a _readLog expectedFor: (PBUnit kind: #root root: 'tags' key: nil index: nil) ifAbsent: [nil]) notNil
  equals: true.

space close.
c report displayNl.
