"EXPECT: ok 9"
"Review Focus 2 of phase 1, under the rule of phase 4 Task 17 (rc6 R63; P4-53, lifted): proto_db upgrades a
 version-4 space to version 7 between a protoBaseST transaction's start and its publish. The space is a copy
 of the rc4 database vector (version 4) beside the segments of the rc6 registry vector; the seam is
 UpgradingStorage, a PBFileStorage whose tryLockRoot (the publisher's step 1) first replaces space.root with
 the bytes of the registry vector's space.root (version 7, epoch 3, the epoch of the version-4 root), once,
 when armed: the commit has passed its pre-pass on the version-4 root and saved its atoms (step 0). Under the
 root lock the publisher reads the upgraded root and builds on it (the transaction wrote one root blind, so
 the write composes): it publishes a version-7 root of epoch 4 holding the upgraded space's roots and the
 write, never a version-4 root (whose epoch check alone would pass) and never the stale content. The root
 lock is released, and the next commit is published at version 7 too."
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
 c that: 'the commit is published on the upgraded root' is: outcome equals: 'committed'.
 c that: 'the transaction ended' is: tr isActive equals: false.
 c that: 'the root published is version 7 of the next epoch, never lowered'
   is: { storage readRoot version. storage readRoot epoch } equals: { 7. (PBRootRecord decode: v7) epoch + 1 }.
 c that: 'it holds the upgraded space''s roots and the write, not the stale content'
   is: (db newTransaction rootNames asArray asSortedCollection: [:a :b | a <= b]) asArray
   equals: #('__catalog' '__currentModules' 'plain' 'written').
 c that: 'the written value reads back' is: (db newTransaction getRootObject: 'written') equals: 1.
 lock := storage tryLockRoot.
 c that: 'the root lock was released' is: lock equals: true.
 lock ifTrue: [storage unlockRoot].
 tr := db newTransaction.
 tr setRootObject: 'again' value: 2.
 tr commit.
 c that: 'the next commit is published at version 7'
   is: { storage readRoot version. storage readRoot epoch. db newTransaction getRootObject: 'again' }
   equals: { 7. (PBRootRecord decode: v7) epoch + 2. 2 }]
  ensure: [space close].
base deleteAll.
c report displayNl.
