"EXPECT: ok 7"
"PBFileStorage >> replaceRoot:, the storage's public publish API, refuses to replace a space.root of
 version 5 to 8 (written by proto_db 2.0.0rc4 to rc6) with PBNotSupportedError and the text of
 PBFormat writeRefusalFor:, under the root lock, on the root it reads there (final review of phase 1,
 I1). The runtime paths check before they build (publisher.st, tier.st persist:); this check holds
 for any caller that does not. On a copy of the rc6 vector space registry (root version 7): a
 version-4 root record pointing at the current SpaceRoot, with the next epoch, is refused, and
 space.root is byte-identical afterwards. A version-4 space (a copy of the rc4 database vector) is
 still replaced by the same call."
Import from: 'protobase'.
Import from: '_check'.

| c base copy dir v7 storage cur rec v4 bytes |
c := Check new.
base := FileSystem temp / ('pbst-replace-root-refused-' , Smalltalk pid printString).
base deleteAll.
base ensureCreateDirectory.
copy := [:aName :aSource |
  | d |
  d := base / aName.
  d ensureCreateDirectory.
  aSource asFileReference files do: [:f | f copyTo: d / f basename].
  d].

dir := copy value: 'registry' value: '../conformance/rc6/vectors/registry'.
v7 := (dir / 'space.root') binaryContents.
storage := PBFileStorage path: dir pathString.
[cur := storage readRoot.
 c that: 'the root is version 7' is: cur version equals: 7.
 storage tryLockRoot.
 rec := PBRootRecord segment: cur segment offset: cur offset epoch: cur epoch + 1.
 c that: 'replaceRoot: over a version-7 root is refused with the write-refusal text'
   signals: PBNotSupportedError containing: (PBFormat writeRefusalFor: 7) during: [storage replaceRoot: rec].
 storage unlockRoot.
 c that: 'space.root is byte-identical' is: (dir / 'space.root') binaryContents equals: v7.
 c that: 'the root still reads version 7' is: storage readRoot version equals: 7]
  ensure: [storage close].

"A version-4 space is still replaced."
v4 := copy value: 'database' value: '../conformance/vectors/database'.
storage := PBFileStorage path: v4 pathString.
[cur := storage readRoot.
 c that: 'v4: the root is version 4' is: cur version equals: 4.
 bytes := (v4 / 'space.root') binaryContents.
 storage tryLockRoot.
 rec := PBRootRecord segment: cur segment offset: cur offset epoch: cur epoch + 1.
 c that: 'v4: replaceRoot: publishes the next epoch' is: (storage replaceRoot: rec) epoch equals: cur epoch + 1.
 storage unlockRoot.
 c that: 'v4: space.root changed' is: (v4 / 'space.root') binaryContents = bytes equals: false]
  ensure: [storage close].
base deleteAll.
c report displayNl.
