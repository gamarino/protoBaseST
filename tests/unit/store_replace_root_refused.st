"EXPECT: ok 10"
"PBFileStorage >> replaceRoot:, the storage's public publish API, keeps the upgrade one way (phase 4, Task 17;
 rc6 R63, format.py:246-262): it refuses, with PBValidationError and nothing written, a record whose version is
 below the current root's, under the root lock, on the root it reads there; so the rule holds for any caller,
 not only for the publisher that computes the version (PBFormat rootVersionOver:). Before 0.6.0 it refused
 any replacement of a root of version 5 to 8 (final review of phase 1, I1; P4-53, lifted in 0.6.0). On a copy of the
 rc6 vector space registry (root version 7): a version-4 record pointing at the current SpaceRoot, with the
 next epoch, is refused and space.root is byte-identical afterwards; a version-7 record is published, and so
 is a version-8 one (never lower than 7 is the only rule). A version-4 space (a copy of the rc4 database
 vector) is replaced by a version-4 record (the rule is the storage's; the publisher writes 7)."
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
 c that: 'replaceRoot: of a version-4 record over a version-7 root is refused (one way)'
   signals: PBValidationError containing: 'below the current root''s version 7' during: [storage replaceRoot: rec].
 c that: 'space.root is byte-identical' is: (dir / 'space.root') binaryContents equals: v7.
 c that: 'replaceRoot: of a version-7 record is published' is: (storage replaceRoot: (PBRootRecord version: 7
   segment: cur segment offset: cur offset epoch: cur epoch + 1)) epoch equals: cur epoch + 1.
 c that: 'replaceRoot: of a version-8 record is published' is: (storage replaceRoot: (PBRootRecord version: 8
   segment: cur segment offset: cur offset epoch: cur epoch + 2)) version equals: 8.
 c that: 'after which a version-7 record is refused' signals: PBValidationError containing: 'below the current root''s version 8'
   during: [storage replaceRoot: (PBRootRecord version: 7 segment: cur segment offset: cur offset epoch: cur epoch + 3)].
 storage unlockRoot.
 c that: 'the root reads version 8' is: storage readRoot version equals: 8]
  ensure: [storage close].

"A version-4 space is replaced by a version-4 record."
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
