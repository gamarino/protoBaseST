"EXPECT: ok 28"
"Mutable cells under the precondition model (phase 4, Task 8; rewritten from plan Task 18's blind-write
 rules, decision P4-17; rc6 new_mutable, set_mutable, remove_mutable, _mutable_view and _cell_violation),
 step by step in one process. Every cell operation records #cell with the cell's base value, a blind
 write included (rc6 R1, R10):
  - two newMutable: of one name: the second commit conflicts (the absence was recorded);
  - a blind setMutable: of a cell the other removed: conflict naming #cell;
  - a blind removeMutable: of a cell already removed: conflict (it was not a no-op);
  - a blind setMutable: concurrent with another set: conflict, the first value stays (no last
    writer wins);
  - a cell read, then changed by a concurrent commit: conflict;
  - cells are never merged: a dictionary in a cell is replaced.
 The rules in one transaction: newMutable: of an existing cell, setMutable: and
 removeMutable: of an absent one are PBValidationError; a transaction reads its own cell
 writes; mutableNames shows them; a refused newMutable: still records the read."
Import from: 'protobase'.
Import from: '_check'.

| c base space db a b t cell expected conflictOf |
c := Check new.
base := FileSystem temp / ('pbst-tx-mutables-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space newDatabase: 'db'.
cell := [:n | PBUnit kind: #cell root: nil key: n index: nil].
expected := [:aTr :n | aTr _readLog expectedFor: (cell value: n) ifAbsent: ['not recorded']].
"The unit and database a commit's conflict names, or what the commit did instead."
conflictOf := [:aTr | [aTr commit. #committed] on: PBConflictError do: [:e | e return: { e unit. e database }]].

"Two newMutable: of one name."
a := db newTransaction.
b := db newTransaction.
a newMutable: 'm' value: 'A'.
b newMutable: 'm' value: 'B'.
c that: 'newMutable: records the absence' is: (expected value: b value: 'm') == #absent equals: true.
b commit.
c that: 'the second newMutable: conflicts on #cell m of db' is: (conflictOf value: a) equals: { cell value: 'm'. 'db' }.
c that: 'the first one''s value' is: (db newTransaction getMutable: 'm') equals: 'B'.

"A blind setMutable: of a cell the other removed."
a := db newTransaction.
b := db newTransaction.
a setMutable: 'm' value: 'A'.
c that: 'a blind set records the base value' is: (expected value: a value: 'm') equals: (PBTokens of: 'B').
b removeMutable: 'm'.
b commit.
c that: 'the cell is gone' is: (db newTransaction getMutable: 'm') equals: nil.
c that: 'a blind set of a removed cell conflicts' signals: PBConflictError
  containing: 'Mutable ''m'' of database ''db'' was changed by a concurrent commit (unit CELL)' during: [a commit].
c that: 'it stays removed' is: db newTransaction mutableNames asArray equals: #().

"A blind removeMutable: of a cell already removed: the later one conflicts."
db newTransactionDo: [:x | x newMutable: 'r' value: 1].
a := db newTransaction.
b := db newTransaction.
a removeMutable: 'r'.
b removeMutable: 'r'.
b commit.
c that: 'a removal of a removed cell conflicts' signals: PBConflictError containing: 'unit CELL' during: [a commit].
c that: 'the cell is removed' is: { a isActive. b isActive. db newTransaction mutableNames asArray } equals: { false. false. #() }.
c that: 'and A published no version' is: db _currentRoot version equals: 4.

"A blind set concurrent with another set: the later commit conflicts."
db newTransactionDo: [:x | x newMutable: 'n' value: 0].
a := db newTransaction.
b := db newTransaction.
a setMutable: 'n' value: 'A'.
b setMutable: 'n' value: 'B'.
a commit.
c that: 'blind sets conflict' signals: PBConflictError containing: 'unit CELL' during: [b commit].
c that: 'no last writer wins: the first value stays' is: (db newTransaction getMutable: 'n') equals: 'A'.

"A cell read, then changed concurrently."
a := db newTransaction.
b := db newTransaction.
c that: 'A reads n' is: (a getMutable: 'n') equals: 'A'.
b setMutable: 'n' value: 'C'.
b commit.
a setMutable: 'n' value: 'D'.
c that: 'a read cell changed: conflict on #cell n of db' is: (conflictOf value: a) equals: { cell value: 'n'. 'db' }.
c that: 'C stays' is: (db newTransaction getMutable: 'n') equals: 'C'.

"Cells are never merged."
db newTransactionDo: [:x | x newMutable: 'd' value: (x newDictionary setAt: 'k1' value: 1)].
db newTransactionDo: [:x | x setMutable: 'd' value: (x newDictionary setAt: 'k2' value: 2)].
c that: 'a dictionary in a cell is replaced' is: (db newTransaction getMutable: 'd') keys asArray equals: #('k2').

"The rules in one transaction."
t := db newTransaction.
c that: 'newMutable: of an existing cell' signals: PBValidationError containing: 'already exists' during: [
  t newMutable: 'n' value: 1].
c that: 'the refused newMutable: recorded the read' is: (t _readLog includes: (cell value: 'n')) equals: true.
c that: 'setMutable: of an absent cell' signals: PBValidationError containing: 'does not exist' during: [
  t setMutable: 'none' value: 1].
c that: 'removeMutable: of an absent cell' signals: PBValidationError containing: 'does not exist' during: [
  t removeMutable: 'none'].
c that: 'still active' is: t isActive equals: true.
t newMutable: 'fresh' value: 10.
c that: 'reads its own new cell' is: (t getMutable: 'fresh') equals: 10.
t setMutable: 'fresh' value: 11.
c that: 'a set after a new in one transaction' is: (t getMutable: 'fresh') equals: 11.
t removeMutable: 'n'.
c that: 'a removed cell reads nil' is: (t getMutable: 'n') equals: nil.
c that: 'setMutable: of a cell removed in the transaction' signals: PBValidationError during: [t setMutable: 'n' value: 1].
t newMutable: 'n' value: 'again'.
c that: 'newMutable: after a removal in the transaction' is: (t getMutable: 'n') equals: 'again'.
c that: 'mutableNames' is: t mutableNames asArray equals: #('d' 'fresh' 'n').
t commit.
c that: 'committed cells' is: { db newTransaction getMutable: 'fresh'. db newTransaction getMutable: 'n' } equals: #(11 'again').

space close.
c report displayNl.
