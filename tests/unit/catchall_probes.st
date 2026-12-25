"EXPECT: ok 28"
"Application catch-alls and the engine's private scopes (phase 4, Task 21, decision P4-100; it supersedes
 the probe-by-signal of Task 13, P4-73 and P4-74). protoST's on: Exception do: catches every signal. The
 extractor purity scope (rc6 R27) and the root-held flag (P-C) are ScopedValue bindings that the engine reads
 without signalling, so an application handler sees nothing of them. What is checked, one case each where
 Task 13 had a probe reach a catch-all:
  - commit, run: and newTransactionDo: inside a catch-all: the handler sees nothing, the commit lands;
  - a read inside a catch-all (around run:, around newTransactionDo:, around a read inside a transaction):
    the handler sees nothing, the read answers the data, and the transaction commits;
  - a catch-all inside the block of newTransactionDo: or run:, and a catch-all that retries on every signal,
    in both modes (standalone; group, where each commit is decided under the root): nothing is seen, nothing
    is retried, the commit lands;
  - a mutation and an index build of an extractor-indexed collection inside a catch-all: nothing is seen, the
    mutation is kept and commits;
  - a catch-all can no longer swallow the purity check: inside an extractor, a transaction read is refused
    with PBUserError, which a handler can catch but not resume, so the read never answers, even under a
    handler that resumes every signal (Task 13 let such a handler resume the probe and read).
  The safe idiom of P4-73, [:e | e isResumable ifTrue: [e pass]. ...], is not needed any more; an error is
  still caught by a catch-all as before."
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

| c base n newSpace modes space db seen r tx attempts d reader readSeen x safe |
c := Check new.
"The value of aBlock, or the class name of the PBDBError it signals (so that a regression fails a check
 with a message instead of ending the program)."
safe := [:aBlock | [aBlock value] on: PBDBError do: [:e | e return: e class name]].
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

space := newSpace value. db := space newDatabase: 'db'.
db newTransactionDo: [:t | t setRootObject: 'x' value: 1.
  t setRootObject: 'd' value: ((t newDictionary setAt: 'a' value: 1)
    addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.catchall.id')))].

"--- commit inside a catch-all: the write to the extractor-indexed collection lands ---"
tx := db newTransaction.
tx setRootObject: 'd' value: ((tx getRootObject: 'd') setAt: 'b' value: 2).
seen := OrderedCollection new.
r := [tx commit. 'committed'] on: Exception do: [:e | seen add: e class name. 'caught'].
c that: 'commit inside a catch-all lands, the handler sees nothing' is: { r. seen asArray } equals: #('committed' #()).
c that: 'the committed write is published'
  is: (db newTransactionDo: [:t | ((t getRootObject: 'd') keys asArray) sort]) equals: #('a' 'b').

"--- run: inside a catch-all, its block mutating an indexed collection ---"
seen := OrderedCollection new.
r := [db run: [:t | t setRootObject: 'd2' value: ((t newDictionary
      addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.catchall.id'))) setAt: 'c' value: 3). 'done']]
  on: Exception do: [:e | seen add: e class name. 'caught'].
c that: 'run: with a mutation of an indexed collection inside a catch-all lands' is: { r. seen asArray } equals: #('done' #()).

"--- a read inside a catch-all around run:: nothing seen, the run: lands ---"
seen := OrderedCollection new.
r := [db run: [:t | t setRootObject: 'y' value: (t getRootObject: 'x') + 1. 'done']]
  on: Exception do: [:e | seen add: e class name. 'caught'].
c that: 'a catch-all around run: whose block reads sees nothing, and the run: lands'
  is: { r. seen asArray. db newTransactionDo: [:t | t getRootObject: 'y'] } equals: #('done' #() 2).

"--- the same around newTransactionDo: ---"
seen := OrderedCollection new.
r := [db newTransactionDo: [:t | t setRootObject: 'y' value: (t getRootObject: 'x') + 2. 'done']]
  on: Exception do: [:e | seen add: e class name. 'caught'].
c that: 'a catch-all around newTransactionDo: whose block reads sees nothing, and the commit lands'
  is: { r. seen asArray. db newTransactionDo: [:t | t getRootObject: 'y'] } equals: #('done' #() 3).

"--- a read inside a transaction, in a catch-all: it answers the data and loses nothing ---"
tx := db newTransaction.
seen := OrderedCollection new.
r := [tx getRootObject: 'x'] on: Exception do: [:e | seen add: e class name. nil].
c that: 'a catch-all around a read inside a transaction sees nothing and the read answers the data'
  is: { r. seen asArray } equals: #(1 #()).
c that: 'the transaction whose read a catch-all surrounded commits'
  is: { safe value: [tx setRootObject: 'y' value: 11. tx commit. 'committed']. db newTransactionDo: [:t | t getRootObject: 'y'] } equals: #('committed' 11).

"--- an index build of a plain collection inside a catch-all ---"
seen := OrderedCollection new.
r := [((PBDictionary new setAt: 'a' value: 1) addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.catchall.id'))) indexNames asArray]
  on: Exception do: [:e | seen add: e class name. nil].
c that: 'a catch-all around an index build sees nothing, and the index is built'
  is: { r. seen asArray } equals: #(#('e') #()).
space close.

"--- in both modes (standalone; group: a filler commit first, so each commit is decided under the root):
 a catch-all inside the block of newTransactionDo: or run:, a catch-all that retries on every signal, and a
 mutation of an indexed collection inside a catch-all ---"
modes do: [:m |
  space := m value value. db := space newDatabase: 'db'.
  db newTransactionDo: [:t | t setRootObject: 'x' value: 1.
    t setRootObject: 'd' value: ((t newDictionary setAt: 'a' value: 1)
      addIndex: (PBEqualityIndex name: 'e' keySpec: (PBKeySpec extractor: 'tests.catchall.id')))].
  { 'newTransactionDo:' -> [:aBlock | db newTransactionDo: aBlock]. 'run:' -> [:aBlock | db run: aBlock] } do: [:entry |
    r := safe value: [entry value value: [:t | t setRootObject: 'y' value: ([t getRootObject: 'x'] on: Exception do: [:e | 0]) + 5. 'returned']].
    c that: 'a catch-all inside ' , entry key , ' around a read: the read answers the data and the commit lands [' , m key , ']'
      is: { r. db newTransactionDo: [:t | t getRootObject: 'y'] } equals: #('returned' 6).
    attempts := 0.
    r := safe value: [entry value value: [:t | t setRootObject: 'y' value: 2.
        [attempts := attempts + 1. t getRootObject: 'x'] on: Exception do: [:e | attempts >= 50 ifTrue: [e return: 'LOOPED']. e retry]]].
    c that: 'a catch-all that retries on every signal around a read inside ' , entry key , ' runs once and lands [' , m key , ']'
      is: { r. attempts. db newTransactionDo: [:t | t getRootObject: 'y'] } equals: #(1 1 2).
    attempts := 0.
    r := safe value: [[attempts := attempts + 1.
        entry value value: [:t | t setRootObject: 'y' value: (t getRootObject: 'x') + 2. 'done']]
          on: Exception do: [:e | attempts >= 50 ifTrue: [e return: 'LOOPED']. e retry]].
    c that: 'a catch-all that retries on every signal around ' , entry key , ' runs once and lands [' , m key , ']'
      is: { r. attempts. db newTransactionDo: [:t | t getRootObject: 'y'] } equals: #('done' 1 3)].
  seen := OrderedCollection new.
  r := safe value: [db newTransactionDo: [:t | | dd |
      dd := t getRootObject: 'd'.
      t setRootObject: 'd' value: ([dd setAt: 'z' value: 9] on: Exception do: [:e | seen add: e class name. dd]). 'returned']].
  c that: 'a catch-all around a mutation of an indexed collection sees nothing, and the mutation commits [' , m key , ']'
    is: { seen asArray. r. (db newTransactionDo: [:t | (t getRootObject: 'd') keys asArray]) sort }
    equals: #(#() 'returned' #('a' 'z')).
  tx := db newTransaction.
  d := tx getRootObject: 'd'.
  d := [d setAt: 'w' value: 8] on: Exception do: [:e | nil].
  c that: 'a mutation inside a catch-all in an explicit transaction is kept and commits [' , m key , ']'
    is: { safe value: [tx setRootObject: 'd' value: d. tx commit. 'committed']. (db newTransactionDo: [:t | (t getRootObject: 'd') keys asArray]) sort }
    equals: #('committed' #('a' 'w' 'z')).
  tx isActive ifTrue: [tx abort].
  space close].

"--- a catch-all cannot swallow the purity check (R27): inside an extractor, a transaction read is refused
 with PBUserError; a handler there may catch it, never resume it, so the read never answers. Task 13's probe
 was resumable, and a handler that resumed every signal read the root. ---"
space := newSpace value. db := space newDatabase: 'db'.
db newTransactionDo: [:t | t setRootObject: 'x' value: 1].
reader := Atom on: nil.
readSeen := Atom on: #().
PBKeySpec registerExtractor: 'tests.catchall.reads' block: [:e |
  readSeen swap: [:old | old copyWith: ([reader value getRootObject: 'x'. 'read']
    on: Exception do: [:err | err isResumable ifTrue: [err resume: 99] ifFalse: [err return: err class name]])].
  e] version: nil.
PBKeySpec registerExtractor: 'tests.catchall.resumes' block: [:e |
  readSeen swap: [:old | old copyWith: ([reader value getRootObject: 'x'. 'read'] on: Exception do: [:err | err resume: 99])].
  e] version: nil.
tx := db newTransaction.
reader swap: [:old | tx].
x := (PBKeySpec extractor: 'tests.catchall.reads') extract: 5.
c that: 'a catch-all inside an extractor that resumes what it can receives the refusal, and the read never answers'
  is: { x. readSeen value } equals: #(5 #('PBUserError')).
readSeen swap: [:old | #()].
r := [(PBKeySpec extractor: 'tests.catchall.resumes') extract: 5. 'extracted'] on: IllegalResumeAttempt do: [:e | e return: e class name].
c that: 'a catch-all inside an extractor that resumes every signal cannot resume the refusal: the read never answers'
  is: { r. readSeen value } equals: #('IllegalResumeAttempt' #()).
c that: 'the same transaction reads outside the extractor' is: (tx getRootObject: 'x') equals: 1.
tx abort.

"--- an error is still caught by a catch-all ---"
c that: 'a catch-all still catches an error'
  is: ([db run: [:t | t getRootObject: 'x'. PBUserError signal: 'boom']] on: Exception do: [:e | 'caught ' , e class name])
  equals: 'caught PBUserError'.

space close.
c report.
