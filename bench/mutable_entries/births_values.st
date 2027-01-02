"births_values.st: the Births counter of count_births.st and its counts of the births of the canonical containers.
 PBFrozenList, PBTuple and PBFrozenDict are protoST value classes (values phases 1-3, Task 13c fix round 2): their
 generated constructors cannot be redefined, and a value class's initialize must be compiled with the class in view,
 which a program's main file is not (it is compiled before its imports load), so the counts live in this module,
 compiled after protobase. Each concrete class's pre-birth initialize runs once per birth, after the inherited one;
 PBFrozenDict's repeats the library's body, with a count first."
Import from: 'protobase'.

Object subclass: #Births classVariableNames: 'Counts Phase'.
Births class >> reset
  Counts := Dictionary new.
Births class >> phase: aString
  Phase := aString.
Births class >> note: aName
  | k |
  Counts isNil ifTrue: [^ self].
  k := Phase , ' ' , aName.
  Counts at: k put: (Counts at: k ifAbsent: [0]) + 1.
Births class >> counts
  ^ Counts.

PBFrozenDict >> initialize
  Births note: 'PBFrozenDict'.
  _keys := _keys asValueSequence.
  _values := _values asValueSequence.
  (_index isKindOf: PBMapKeyIndex) ifFalse: [
    ^ PBValidationError signal: 'PBFrozenDict: its key index is a PBMapKeyIndex, not a ' , _index class name].
  _keys size = _values size ifFalse: [
    ^ PBValidationError signal: 'PBFrozenDict: ' , _keys size printString , ' keys and '
      , _values size printString , ' values'].

PBFrozenList >> initialize
  Births note: 'PBFrozenList'.

PBTuple >> initialize
  Births note: 'PBTuple'.

