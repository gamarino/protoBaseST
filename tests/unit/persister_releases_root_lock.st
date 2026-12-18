"EXPECT: ok 7"
"The persister never retries while its node still holds the root lock of a failed write (the
 maintainer's decision, Dec 2026: the refusal stays a message on stderr, and the lock is released
 before the retry). A foreign write (a write operation made beside the storage's one writer, the
 round runner: a contract violation, as cluster_commit_path's check (2) once made) is held in
 progress on n0's storage by a seam, never by timing; n0's persister then writes its commit's
 root through the round runner: tryLockRoot takes the lock, replaceRoot: is refused (a write is
 in progress), and the unlockRoot of PBSharedTier persist:'s ensure: meets the foreign write.
 (1) Storage level: unlockRoot during a write that is not a publish releases the lock at once
 (another storage takes it), says so on stderr, and the write still ends normally.
 (2) The persister's retry is held by a seam once it is pending: the root lock is not held then,
 the persister counted the refusal (errors >= 1), and stderr carries the storage's message.
 (3) Once the foreign write ends and the retry is let go, the retry persists the newest committed
 root, and no root lock is left held.
 Every wait is a condition with a deadline of 20 s; no duration is asserted."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_cluster_commit'.
Import from: '_cluster_persist'.

"A GateStorage with a foreign write operation held in progress until a Future resolves, and the
 lines it writes to stderr noted (PersistSeams notes, 'log: <line>') as well as written."
GateStorage subclass: #ForeignStorage.

ForeignStorage >> foreignWriteUntil: aFuture
  ^ self _writeOperation: [
    PersistSeams note: 'foreign write in progress'.
    ([aFuture waitWithin: 20000. true] on: Error do: [:e | e return: false]) ifFalse: [
      PersistSeams note: 'foreign gate expired'].
    PersistSeams note: 'foreign write ends'.
    #ended].

ForeignStorage >> _log: aString
  PersistSeams note: 'log: ' , aString.
  ^ super _log: aString.

PersistKit subclass: #ForeignKit.

ForeignKit >> open: anId lockTimeout: milliseconds
  | st space |
  st := (ForeignStorage clusterPath: dir pathString segmentMaxBytes: PBFileStorage defaultSegmentMaxBytes) nodeId: anId; yourself.
  storages at: anId put: st.
  space := PersistSpace storage: st coordinator: (self node: anId) lockTimeout: milliseconds.
  spaces at: (ids indexOf: anId) put: space.
  ^ space.

ForeignKit >> open: anId segmentMaxBytes: n
  | st space |
  st := (ForeignStorage clusterPath: dir pathString segmentMaxBytes: n) nodeId: anId; yourself.
  storages at: anId put: st.
  space := PersistSpace storage: st coordinator: (self node: anId).
  spaces at: (ids indexOf: anId) put: space.
  ^ space.

"The actor the foreign write runs on (its turn waits inside the write operation)."
Object subclass: #Foreign.

Foreign >> write: aStorage until: aFuture
  ^ [aStorage foreignWriteUntil: aFuture] on: Error do: [:e | e return: e class name].

| c base kit st other gate foreign out mark hold retry p logged |
c := Check new.
base := FileSystem temp / ('pbst-persister-lock-' , Smalltalk pid printString).
base deleteAll.
base ensureCreateDirectory.
SeamRound setUp.
SeamSpace setUp.
PersistSeams setUp.

"--- (1) the storage alone ---"
st := ForeignStorage clusterPath: (base / 'plain') pathString.
st nodeId: 'plain'.
other := PBFileStorage clusterPath: (base / 'plain') pathString.
gate := Future new.
mark := PersistSeams notes size.
st tryLockRoot.
foreign := Foreign new asActor write: st until: gate.
out := { (ForeignKit ids: #() dir: base options: Dictionary new) limit: 20000; waitUntil: [PersistSeams noted: 'foreign write in progress' after: mark] }.
out := out , { st unlockRoot. st holdsRootLock. other tryLockRoot }.
other unlockRoot.
gate resolve: true.
out := out , { foreign waitWithin: 20000 }.
logged := (PersistSeams notes copyFrom: mark + 1 to: PersistSeams notes size) select: [:n | n beginsWith: 'log: '].
c that: 'unlockRoot during a write that is not a publish releases the lock at once, and the write ends'
  is: out equals: #(true true false true #ended).
c that: 'and says so on stderr'
  isTrue: (logged anySatisfy: [:n | (n includesSubstring: 'write is in progress') and: [n includesSubstring: 'the root lock is released']]).
st close.
other close.

"--- (2) and (3) the persister of a cluster node ---"
kit := ForeignKit ids: #('n0' 'n1' 'n2') dir: base / 'a' options: (Persist options: 600000).
kit limit: 20000.
kit openAll.
out := { Persist create: kit on: 'n0' counter: 0. Persist sync: (kit space: 'n0') within: 10000 }.
"n0's next persister write is held; n0 commits, so that write is of the newest root."
hold := Future new.
mark := PersistSeams notes size.
PersistSeams holdWritesOf: 'n0' until: hold.
out := out , { Persist run: (kit db: 'db' on: 'n0') retries: 3. kit waitUntil: [PersistSeams noted: 'n0 write held' after: mark] }.
"A foreign write is put in progress on n0's storage; the retry of the write is armed to be held."
gate := Future new.
foreign := Foreign new asActor write: (kit storage: 'n0') until: gate.
out := out , { kit waitUntil: [PersistSeams noted: 'foreign write in progress' after: mark] }.
retry := Future new.
PersistSeams holdWritesOf: 'n0' until: retry.
hold resolve: true.
p := (kit space: 'n0') _persister.
out := out , { kit waitUntil: [(PersistSeams count: 'n0 write held') >= 2].
  (kit storage: 'n0') holdsRootLock.
  (p stats at: 'errors') >= 1.
  PersistSeams noted: 'foreign write ends' after: mark }.
logged := (PersistSeams notes copyFrom: mark + 1 to: PersistSeams notes size) select: [:n | n beginsWith: 'log: '].
c that: 'the persister''s retry is pending while its node holds no root lock'
  is: out equals: #(#ok nil #ok true true true false true false).
c that: 'the storage said on stderr that the lock was released under the foreign write'
  isTrue: (logged anySatisfy: [:n | (n includesSubstring: 'write is in progress') and: [n includesSubstring: 'the root lock is released']]).
gate resolve: true.
out := { kit settle: foreign }.
retry resolve: true.
out := out , { kit waitUntil: [p persistedRoot key = (kit node: 'n0') committedRoot key].
  kit waitUntil: [(p instVarNamed: 'busy') value not].
  (kit space: 'n0') _tier readPersisted key = (kit node: 'n0') committedRoot key.
  Persist persistedCounterIn: base / 'a'.
  (kit storage: 'n0') holdsRootLock }.
c that: 'once the foreign write ends, the retry persists the newest committed root and leaves no lock'
  is: out equals: #(#ended true true true 1 false).
c that: 'the persister keeps running' isTrue: p isRunning.
c that: 'every refusal was a counted, retried error, never a failure' is: p failure equals: nil.
Persist within: 60000 do: [kit shutdown].
base deleteAll.
c report displayNl.
