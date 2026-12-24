"EXPECT: ok 33"
"Application catch-alls and the engine's resumable probes (phase 4, Task 13 fix round 1, review I2;
 decisions P4-73, P4-74). protoST's on: Exception do: catches every signal, the engine's PBExtractionProbe and
 PBRootHeld notifications included. What is checked, with the scope of P4-73 one case each:
  - commit, run: and newTransactionDo: inside a catch-all: the caller-side root-held probe is answered by the
    engine's own scope (PBRootHeld notHeldDuring:), so the commit lands;
  - a read the catch-all intercepts (around run:, around newTransactionDo:, around a read inside a
    transaction): the handler receives PBInterceptionError (a PBUserError) naming the catch-all and the safe
    idiom after the probe; the transaction is marked intercepted and cannot commit; nothing is published
    silently; a catch-all inside the block of newTransactionDo: or run: that swallows the error does not hide
    it: the caller receives it (fix round 2, hole 1);
  - a catch-all that retries unconditionally stops at its first attempt with PBInterceptionError (the probes
    refuse retry, fix round 2, hole 2), inside and around newTransactionDo: and run:, standalone and group;
  - a mutation and an index build inside a catch-all: the handler receives PBInterceptionError after
    PBRootHeld, and a mutation of a linked collection marks its transaction;
  - the safe idiom [:e | e isResumable ifTrue: [e pass]. ...] lets every probe through and still catches
    errors."
Import from: 'protobase'.
Import from: '_check'.

"The group mode (as tests/unit/precondition_indexes.st, rc6 tests/support/modes.py): a filler commit first in
 every round, so each commit of the test is decided under the root."
PBObjectSpace subclass: #CatchGroupSpace instanceVariableNames: 'fillers'.
CatchGroupSpace >> _newRunner
  fillers := Atom on: 0.
  ^ PBRoundRunner space: self publisher: (CatchGroupPublisher space: self).
CatchGroupSpace >> _nextFiller
  | n |
  fillers swap: [:old | n := old + 1. n].
  ^ n.
PBPublisher subclass: #CatchGroupPublisher.
CatchGroupPublisher >> publishGroup: entries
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

| c base n newSpace modes space db seen r tx attempts idiom d |
c := Check new.
base := FileSystem temp / ('pbst-catchall-probes-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
n := Atom on: 0.
newSpace := [| i | n swap: [:old | i := old + 1. i].
  PBObjectSpace storage: (PBFileStorage path: (base / ('s-' , i printString)) pathString)].
PBKeySpec registerExtractor: 'tests.catchall.id' block: [:e | e] version: nil.
modes := { 'standalone' -> [newSpace value].
  'group' -> [| i s | n swap: [:old | i := old + 1. i].
    s := CatchGroupSpace storage: (PBFileStorage path: (base / ('g-' , i printString)) pathString).
    s newDatabase: 'filler'. s] }.
idiom := [:e | e isResumable ifTrue: [e pass]. 'caught ' , e class name].

space := newSpace value. db := space newDatabase: 'db'.
db newTransactionDo: [:t | t setRootObject: 'x' value: 1.
  t setRootObject: 'd' value: ((t newDictionary setAt: 'a' value: 1)
    addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.catchall.id')))].

"--- commit inside a catch-all: the write to the extractor-indexed collection lands ---"
tx := db newTransaction.
tx setRootObject: 'd' value: ((tx getRootObject: 'd') setAt: 'b' value: 2).
seen := OrderedCollection new.
r := [tx commit. 'committed'] on: Exception do: [:e | seen add: e class name. 'caught'].
c that: 'commit inside a catch-all lands (P4-74)' is: { r. seen asArray } equals: #('committed' #()).
c that: 'the committed write is published'
  is: (db newTransactionDo: [:t | ((t getRootObject: 'd') keys asArray) sort]) equals: #('a' 'b').

"--- run: inside a catch-all, its block reading nothing: the extractor's root-held probe is answered by the
 engine's scope, the run: lands (a read would leak, the next case) ---"
seen := OrderedCollection new.
r := [db run: [:t | t setRootObject: 'd2' value: ((t newDictionary
      addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.catchall.id'))) setAt: 'c' value: 3). 'done']]
  on: Exception do: [:e | seen add: e class name. 'caught'].
c that: 'run: with a mutation of an indexed collection inside a catch-all lands' is: { r. seen asArray } equals: #('done' #()).

"--- a read intercepted around run:: loud, nothing published ---"
seen := OrderedCollection new.
r := [db run: [:t | t setRootObject: 'y' value: (t getRootObject: 'x') + 1. 'done']]
  on: Exception do: [:e | seen add: e class name. e messageText].
c that: 'a catch-all around run: receives the probe, then PBInterceptionError' is: seen asArray
  equals: #('PBExtractionProbe' 'PBInterceptionError').
c that: 'the PBUserError names the catch-all and the safe idiom'
  is: ((r includesSubstring: 'on: Exception do:') and: [r includesSubstring: 'e isResumable ifTrue: [e pass]'])
  equals: true.
c that: 'nothing was published by the intercepted run:' is: (db newTransactionDo: [:t | t getRootObject: 'y']) equals: nil.

"--- the same around newTransactionDo: ---"
seen := OrderedCollection new.
r := [db newTransactionDo: [:t | t setRootObject: 'y' value: (t getRootObject: 'x') + 1. 'done']]
  on: Exception do: [:e | seen add: e class name. 'caught'].
c that: 'a catch-all around newTransactionDo: receives the probe, then PBInterceptionError' is: seen asArray
  equals: #('PBExtractionProbe' 'PBInterceptionError').
c that: 'nothing was published by the intercepted newTransactionDo:' is: (db newTransactionDo: [:t | t getRootObject: 'y']) equals: nil.

"--- a read intercepted inside a transaction: the transaction is intercepted and cannot commit ---"
tx := db newTransaction.
seen := OrderedCollection new.
r := [tx getRootObject: 'x'] on: Exception do: [:e | seen add: e class name. nil].
c that: 'a catch-all around a read receives the probe, then PBInterceptionError' is: seen asArray
  equals: #('PBExtractionProbe' 'PBInterceptionError').
c that: 'the intercepted transaction refuses its next operation, naming the cause'
  is: ([tx setRootObject: 'y' value: r. 'written'] on: PBUserError do: [:e | e messageText includesSubstring: 'intercepted'])
  equals: true.
c that: 'the intercepted transaction refuses to commit, naming the cause'
  is: ([tx commit. 'committed'] on: PBUserError do: [:e | e messageText includesSubstring: 'intercepted'])
  equals: true.
c that: 'the intercepted transaction may still be aborted' is: [tx abort. tx isActive] value equals: false.
c that: 'nothing was published by the intercepted transaction' is: (db newTransactionDo: [:t | t getRootObject: 'y']) equals: nil.

"--- an index build of a plain collection inside a catch-all: loud ---"
seen := OrderedCollection new.
[(PBDictionary new setAt: 'a' value: 1) addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.catchall.id'))]
  on: Exception do: [:e | seen add: e class name. nil].
c that: 'a catch-all around an index build receives PBRootHeld, then PBInterceptionError'
  is: seen asArray equals: #('PBRootHeld' 'PBInterceptionError').
space close.

"--- in both modes (standalone; group: a filler commit first, so each commit is decided under the root):
 a catch-all inside the block of newTransactionDo: or run: that swallows the interception (fix round 2,
 hole 1), a catch-all that retries unconditionally (hole 2), and a mutation intercepted on the root-held
 path (it marks the transaction) ---"
modes do: [:m |
  space := m value value. db := space newDatabase: 'db'.
  db newTransactionDo: [:t | t setRootObject: 'x' value: 1.
    t setRootObject: 'd' value: ((t newDictionary setAt: 'a' value: 1)
      addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.catchall.id')))].
  { 'newTransactionDo:' -> [:aBlock | db newTransactionDo: aBlock]. 'run:' -> [:aBlock | db run: aBlock] } do: [:entry |
    r := [entry value value: [:t | t setRootObject: 'y' value: 1. [t getRootObject: 'x'] on: Exception do: [:e | 0]]. 'returned']
      on: PBInterceptionError do: [:e | e messageText includesSubstring: 'intercepted'].
    c that: 'a catch-all inside ' , entry key , ' that swallows the interception: the caller receives it [' , m key , ']'
      is: { r. db newTransactionDo: [:t | t getRootObject: 'y'] } equals: #(true nil).
    attempts := 0.
    r := [entry value value: [:t | t setRootObject: 'y' value: 2.
        [attempts := attempts + 1. t getRootObject: 'x'] on: Exception do: [:e | attempts >= 50 ifTrue: [e return: 'LOOPED']. e retry]]]
      on: PBInterceptionError do: [:e | e messageText includesSubstring: 'retried'].
    c that: 'an unconditional retrying catch-all around a read inside ' , entry key , ' stops at its first attempt with the named error [' , m key , ']'
      is: { r. attempts. db newTransactionDo: [:t | t getRootObject: 'y'] } equals: #(true 1 nil).
    attempts := 0.
    r := [[attempts := attempts + 1.
        entry value value: [:t | t setRootObject: 'y' value: (t getRootObject: 'x') + 1. 'done']]
          on: Exception do: [:e | attempts >= 50 ifTrue: [e return: 'LOOPED']. e retry]]
      on: PBInterceptionError do: [:e | e messageText includesSubstring: 'retried'].
    c that: 'an unconditional retrying catch-all around ' , entry key , ' stops at its first attempt with the named error [' , m key , ']'
      is: { r. attempts. db newTransactionDo: [:t | t getRootObject: 'y'] } equals: #(true 1 nil)].
  seen := OrderedCollection new.
  r := [db newTransactionDo: [:t | | d |
      d := t getRootObject: 'd'.
      t setRootObject: 'd' value: ([d setAt: 'z' value: 9] on: Exception do: [:e | seen add: e class name. d])]. 'returned']
    on: PBInterceptionError do: [:e | 'refused'].
  c that: 'a catch-all around a mutation of an indexed collection: PBRootHeld, then PBInterceptionError, and the transaction cannot commit [' , m key , ']'
    is: { seen asArray. r. db newTransactionDo: [:t | (t getRootObject: 'd') keys asArray] }
    equals: #(#('PBRootHeld' 'PBInterceptionError') 'refused' #('a')).
  tx := db newTransaction.
  d := tx getRootObject: 'd'.
  d := [d setAt: 'z' value: 9] on: Exception do: [:e | d].
  c that: 'an intercepted mutation marks an explicit transaction: its next write is refused [' , m key , ']'
    is: ([tx setRootObject: 'd' value: d. 'written'] on: PBInterceptionError do: [:e | 'refused']) equals: 'refused'.
  tx abort.
  space close].

space := newSpace value. db := space newDatabase: 'db'.
db newTransactionDo: [:t | t setRootObject: 'x' value: 1.
  t setRootObject: 'd' value: ((t newDictionary setAt: 'a' value: 1)
    addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.catchall.id')))].

"--- the safe idiom: probes pass through, errors are still caught ---"
r := [db run: [:t | | d | d := t getRootObject: 'd'.
    t setRootObject: 'd' value: (d setAt: 'q' value: 7).
    t setRootObject: 'y' value: (t getRootObject: 'x') + 1. 'done']] on: Exception do: idiom.
c that: 'the safe idiom lets the probes through: the run: lands' is: { r. db newTransactionDo: [:t | t getRootObject: 'y'] } equals: #('done' 2).
c that: 'the safe idiom still catches an error'
  is: ([db run: [:t | t getRootObject: 'x'. PBUserError signal: 'boom']] on: Exception do: idiom) equals: 'caught PBUserError'.
c that: 'the safe idiom around a read inside a transaction leaves it committable'
  is: (db newTransactionDo: [:t | [t getRootObject: 'x'] on: Exception do: idiom]) equals: 1.

space close.
c report.
