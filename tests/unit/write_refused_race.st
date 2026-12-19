"EXPECT: ok 9"
"Review Focus 2 of phase 1: proto_db upgrades a version-4 space to version 7 between a protoBaseST
 transaction's start and its publish. The space is a copy of the rc4 database vector (version 4) beside
 the segments of the rc6 registry vector; the seam is UpgradingStorage, a PBFileStorage whose
 tryLockRoot (the publisher's step 1) first replaces space.root with the bytes of the registry vector's
 space.root (version 7, epoch 3, the epoch of the version-4 root), once, when armed: the commit has
 passed the check before queueing (the root was version 4 then) and has saved its atoms (step 0). The
 publish refuses under the root lock with the text of PBFormat writeRefusalFor: 7 and publishes
 nothing: space.root is still the version-7 bytes, never replaced by a version-4 root of epoch 4
 (whose epoch check alone would pass). The root lock is released, and the next commit is refused
 before it is queued."
Import from: 'protobase'.
Import from: '_check'.

"A PBFileStorage that, when armed with root bytes, writes them as space.root once, just before it
 takes the root lock (the publisher's step 1)."
PBFileStorage subclass: #UpgradingStorage instanceVariableNames: 'upgrade'.
UpgradingStorage >> armWith: aByteArray
  upgrade := aByteArray.
UpgradingStorage >> tryLockRoot
  upgrade isNil ifFalse: [
    (self directory / PBFileStorage rootFileName) binaryContents: upgrade.
    upgrade := nil].
  ^ super tryLockRoot.

| c base dir v7 storage space db tr outcome lock |
c := Check new.
base := FileSystem temp / ('pbst-write-refused-race-' , Smalltalk pid printString).
base deleteAll.
dir := base / 'space'.
dir ensureCreateDirectory.
'../conformance/vectors/database' asFileReference files do: [:f | f copyTo: dir / f basename].
('../conformance/rc6/vectors/registry' asFileReference files reject: [:f | f basename = 'space.root'])
  do: [:f | f copyTo: dir / f basename].
v7 := '../conformance/rc6/vectors/registry/space.root' asFileReference binaryContents.
c that: 'the prepared root is version 7 of the same epoch'
  is: { (PBRootRecord decode: v7) version. (PBRootRecord decode: v7) epoch }
  equals: { 7. (PBRootRecord decode: (dir / 'space.root') binaryContents) epoch }.

storage := UpgradingStorage path: dir pathString.
space := PBObjectSpace storage: storage.
[db := space openDatabase: 'db'.
 tr := db newTransaction.
 tr setRootObject: 'written' value: 1.
 c that: 'the root is version 4 when the transaction writes' is: storage readRoot version equals: 4.
 storage armWith: v7.
 outcome := [tr commit. 'committed'] on: Error do: [:e | e return: e class name , ': ' , e messageText].
 c that: 'the publish refuses with the Task-8 text' is: outcome
   equals: 'PBNotSupportedError: ' , (PBFormat writeRefusalFor: 7).
 c that: 'the transaction ended' is: tr isActive equals: false.
 c that: 'space.root is still the version-7 root' is: (dir / 'space.root') binaryContents equals: v7.
 c that: 'it reads as version 7' is: storage readRoot version equals: 7.
 lock := storage tryLockRoot.
 c that: 'the root lock was released' is: lock equals: true.
 lock ifTrue: [storage unlockRoot].
 tr := db newTransaction.
 tr setRootObject: 'again' value: 2.
 c that: 'the next commit is refused before it is queued' signals: PBNotSupportedError
   containing: (PBFormat writeRefusalFor: 7) during: [tr commit].
 c that: 'and the root is unchanged' is: (dir / 'space.root') binaryContents equals: v7]
  ensure: [space close].
base deleteAll.
c report displayNl.
