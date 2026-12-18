"EXPECT: ok 12"
"unlockRoot during a write that is not a publish (PBFileStorage >> _releaseBeside:, review round 1
 of fc9e1e2). The lock is taken from its cell, then the state is read again; a publish that may
 have passed its lock check meanwhile gets the lock back and owes the release. Every overlap is
 made deterministic by seams (a subclass overriding one method, the hook used once), never by
 timing:
 (a) a publish starts underneath: the hook of _releaseBeside: ends the foreign write and starts a
     publish on another actor, which waits inside its rename; the lock is put back, unlockRoot
     answers false, no other storage can take the lock during the publish, and the publish
     releases it when it ends.
 (b) as (a), the publish calling close inside its rename (the close drops nothing of the
     publish's state): the lock stays held through the rename, and the close the publish
     completes releases it.
 (c) unlockRoot during a publish while this storage holds no lock: 'not held' is logged and no
     release is owed.
 (d) unlockRoot while another unlockRoot of the storage is releasing: false, and the log names
     the other unlockRoot, not a write made beside the one writer."
Import from: 'protobase'.
Import from: '_check'.

PBFileStorage subclass: #Beside instanceVariableNames: 'besideHook renameHook releaseHook logs'.
Beside >> besideHook: aBlock
  besideHook := aBlock.
Beside >> renameHook: aBlock
  renameHook := aBlock.
Beside >> releaseHook: aBlock
  releaseHook := aBlock.
Beside >> logs
  ^ logs ifNil: [#()].
Beside >> _log: aString
  logs := self logs copyWith: aString.
Beside >> _releaseBeside: aFile
  besideHook isNil ifFalse: [ | b | b := besideHook. besideHook := nil. b value].
  ^ super _releaseBeside: aFile.
Beside >> _replaceRootFile
  renameHook isNil ifFalse: [ | b | b := renameHook. renameHook := nil. b value].
  ^ super _replaceRootFile.
Beside >> _releaseRootLock
  releaseHook isNil ifFalse: [ | b | b := releaseHook. releaseHook := nil. b value].
  ^ super _releaseRootLock.
"A write operation held open until aFuture resolves; started resolves once it is in progress."
Beside >> foreignWriteUntil: aFuture started: started
  ^ self _writeOperation: [started resolve: true. aFuture waitWithin: 20000. #ended].

Object subclass: #Writer.
Writer >> write: st until: aFuture started: started
  ^ [st foreignWriteUntil: aFuture started: started] on: Error do: [:e | e return: e class name].
Writer >> publish: st record: r
  ^ [(st replaceRoot: r) epoch] on: Error do: [:e | e return: e class name].

| c base sr scenario out st other p1 file |
c := Check new.
base := FileSystem temp / ('pbst-unlock-beside-' , Smalltalk pid printString).
base deleteAll.
sr := [:s | s save: (PBSpaceRoot _unsavedWithState: (PBFrozenDict withAssociations: { 'databases' -> PBDictionary new }))].

"One scenario: answers { unlockRoot's answer. holdsRootLock and other tryLockRoot inside the
 publish's rename. the publish's answer. other tryLockRoot after it. whether st is closed }."
scenario := [:name :closeInRename | | gW sW wF gP inRename pF u during after r |
  st := Beside path: (base / name) pathString.
  other := PBFileStorage path: (base / name) pathString.
  p1 := sr value: st.
  st tryLockRoot.
  gW := Future new. sW := Future new.
  wF := Writer new asActor write: st until: gW started: sW.
  sW waitWithin: 20000.
  gP := Future new. inRename := Future new.
  st renameHook: [closeInRename ifTrue: [st close]. inRename resolve: true. gP waitWithin: 20000].
  st besideHook: [
    gW resolve: true.
    wF waitWithin: 20000.
    pF := Writer new asActor publish: st record: (PBRootRecord segment: p1 segmentBytes offset: p1 offset epoch: 1).
    inRename waitWithin: 20000].
  u := st unlockRoot.
  during := { st holdsRootLock. other tryLockRoot }.
  gP resolve: true.
  r := pF waitWithin: 20000.
  after := [other tryLockRoot] on: Error do: [:e | e return: e class name].
  other close.
  { u. during. r. after. st isClosed }].

"(a)"
out := scenario value: 'a' value: false.
c that: '(a) a publish started underneath: the lock is put back, held through the publish, released at its end'
  is: out equals: { false. #(true false). 1. true. false }.
c that: '(a) the owed release was logged' isTrue: (st logs anySatisfy: [:l | l includesSubstring: 'released when it ends']).
c that: '(a) nothing logged a release under a write beside the writer' isTrue: (st logs noneSatisfy: [:l | l includesSubstring: 'beside']).
c that: '(a) the storage holds no lock afterwards' is: st holdsRootLock equals: false.
st close.

"(b)"
out := scenario value: 'b' value: true.
c that: '(b) a publish that closes the storage in its rename: the lock is held through it, the close releases it'
  is: out equals: { false. #(true false). 1. true. true }.
c that: '(b) nothing logged a release under a write beside the writer' isTrue: (st logs noneSatisfy: [:l | l includesSubstring: 'beside']).

"(c) unlockRoot during a publish while the lock cell is empty."
st := Beside path: (base / 'c') pathString.
p1 := sr value: st.
st tryLockRoot.
st renameHook: [
  file := (st instVarNamed: 'rootLock') value.
  (st instVarNamed: 'rootLock') swap: [:old | nil].
  out := { st unlockRoot. st _unlockOwed }.
  (st instVarNamed: 'rootLock') swap: [:old | file]].
c that: '(c) the publish completes' is: (st replaceRoot: (PBRootRecord segment: p1 segmentBytes offset: p1 offset epoch: 1)) epoch equals: 1.
c that: '(c) unlockRoot answers false and owes nothing' is: out equals: #(false false).
c that: '(c) and logs that the lock is not held' isTrue: (st logs anySatisfy: [:l | l includesSubstring: 'not held']).
c that: '(c) the lock is still held after the publish (nothing was owed)' is: st holdsRootLock equals: true.
st unlockRoot.
st close.

"(d) unlockRoot inside another unlockRoot's release."
st := Beside path: (base / 'd') pathString.
st tryLockRoot.
st releaseHook: [out := st unlockRoot].
c that: '(d) the outer unlockRoot releases' is: { st unlockRoot. st holdsRootLock } equals: #(true false).
c that: '(d) the inner one answers false and names the other unlockRoot'
  is: { out. st logs anySatisfy: [:l | l includesSubstring: 'another unlockRoot'] } equals: #(false true).
st close.
base deleteAll.
c report displayNl.
