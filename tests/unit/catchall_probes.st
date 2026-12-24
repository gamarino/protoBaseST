"EXPECT: ok 21"
"Application catch-alls and the engine's resumable probes (phase 4, Task 13 fix round 1, review I2;
 decisions P4-73, P4-74). protoST's on: Exception do: catches every signal, the engine's PBExtractionProbe and
 PBRootHeld notifications included. What is checked, with the scope of P4-73 one case each:
  - commit, run: and newTransactionDo: inside a catch-all: the caller-side root-held probe is answered by the
    engine's own scope (PBRootHeld notHeldDuring:), so the commit lands;
  - a read the catch-all intercepts (around run:, around newTransactionDo:, around a read inside a
    transaction): the handler receives PBUserError naming the catch-all and the safe idiom after the probe;
    the transaction is marked intercepted and cannot commit; nothing is published silently;
  - a retrying catch-all with a bound terminates, each attempt loud;
  - a mutation and an index build inside a catch-all: the handler receives PBUserError after PBRootHeld;
  - the safe idiom [:e | e isResumable ifTrue: [e pass]. ...] lets every probe through and still catches
    errors."
Import from: 'protobase'.
Import from: '_check'.

| c base n newSpace space db seen r tx attempts idiom |
c := Check new.
base := FileSystem temp / ('pbst-catchall-probes-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
n := Atom on: 0.
newSpace := [| i | n swap: [:old | i := old + 1. i].
  PBObjectSpace storage: (PBFileStorage path: (base / ('s-' , i printString)) pathString)].
PBKeySpec registerExtractor: 'tests.catchall.id' block: [:e | e] version: nil.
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
c that: 'a catch-all around run: receives the probe, then PBUserError' is: seen asArray
  equals: #('PBExtractionProbe' 'PBUserError').
c that: 'the PBUserError names the catch-all and the safe idiom'
  is: ((r includesSubstring: 'on: Exception do:') and: [r includesSubstring: 'e isResumable ifTrue: [e pass]'])
  equals: true.
c that: 'nothing was published by the intercepted run:' is: (db newTransactionDo: [:t | t getRootObject: 'y']) equals: nil.

"--- the same around newTransactionDo: ---"
seen := OrderedCollection new.
r := [db newTransactionDo: [:t | t setRootObject: 'y' value: (t getRootObject: 'x') + 1. 'done']]
  on: Exception do: [:e | seen add: e class name. 'caught'].
c that: 'a catch-all around newTransactionDo: receives the probe, then PBUserError' is: seen asArray
  equals: #('PBExtractionProbe' 'PBUserError').
c that: 'nothing was published by the intercepted newTransactionDo:' is: (db newTransactionDo: [:t | t getRootObject: 'y']) equals: nil.

"--- a read intercepted inside a transaction: the transaction is intercepted and cannot commit ---"
tx := db newTransaction.
seen := OrderedCollection new.
r := [tx getRootObject: 'x'] on: Exception do: [:e | seen add: e class name. nil].
c that: 'a catch-all around a read receives the probe, then PBUserError' is: seen asArray
  equals: #('PBExtractionProbe' 'PBUserError').
c that: 'the intercepted transaction refuses its next operation, naming the cause'
  is: ([tx setRootObject: 'y' value: r. 'written'] on: PBUserError do: [:e | e messageText includesSubstring: 'intercepted'])
  equals: true.
c that: 'the intercepted transaction refuses to commit, naming the cause'
  is: ([tx commit. 'committed'] on: PBUserError do: [:e | e messageText includesSubstring: 'intercepted'])
  equals: true.
c that: 'the intercepted transaction may still be aborted' is: [tx abort. tx isActive] value equals: false.
c that: 'nothing was published by the intercepted transaction' is: (db newTransactionDo: [:t | t getRootObject: 'y']) equals: nil.

"--- a retrying catch-all with a bound terminates; every attempt is loud ---"
attempts := 0. seen := OrderedCollection new.
r := [attempts := attempts + 1. db run: [:t | t setRootObject: 'y' value: (t getRootObject: 'x') + 1. 'done']]
  on: Exception do: [:e | seen add: e class name. attempts < 3 ifTrue: [e retry]. 'gave up'].
c that: 'a bounded retrying catch-all terminates' is: { r. attempts } equals: #('gave up' 3).
c that: 'each retried attempt is loud' is: (seen asArray select: [:each | each = 'PBUserError']) size equals: 3.
c that: 'nothing was published by the retried attempts' is: (db newTransactionDo: [:t | t getRootObject: 'y']) equals: nil.

"--- a mutation and an index build inside a catch-all: loud ---"
seen := OrderedCollection new.
db newTransactionDo: [:t | | d |
  d := t getRootObject: 'd'.
  [d setAt: 'z' value: 9] on: Exception do: [:e | seen add: e class name. d]].
c that: 'a catch-all around a mutation of an indexed collection receives PBRootHeld, then PBUserError'
  is: seen asArray equals: #('PBRootHeld' 'PBUserError').
seen := OrderedCollection new.
[(PBDictionary new setAt: 'a' value: 1) addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.catchall.id'))]
  on: Exception do: [:e | seen add: e class name. nil].
c that: 'a catch-all around an index build receives PBRootHeld, then PBUserError'
  is: seen asArray equals: #('PBRootHeld' 'PBUserError').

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
