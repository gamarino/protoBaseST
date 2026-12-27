"EXPECT: ok 21"
"A space whose root is version 5 or above is written (phase 4, Task 17; rc6 R50, R63). Before 0.6.0 such a
 space was read and never written (P4-53, lifted in 0.6.0; this file kept its name). On a copy of the rc6 vector spaces
 attribution (root version 8) and registry (root version 7): a transaction that sets a root commits, and the
 value reads back; newDatabase: creates a database; the root written keeps the space's version (never lower
 than 7 nor than the root it replaces: PBFormat rootVersionOver:); every file the space held is kept (each is a
 prefix of what it holds afterwards; space.root alone is replaced), so the rc6 atoms are never rewritten. A
 version-4 space (a copy of the rc4 database vector) commits, creates a database, and its root becomes
 version 7, its segments' headers kept. The race of a root upgraded between the read and the publish is
 write_refused_race.st."
Import from: 'protobase'.
Import from: '_check'.

| c base copy contents kept dir before space db tr name v4 |
c := Check new.
base := FileSystem temp / ('pbst-write-refused-' , Smalltalk pid printString).
base deleteAll.
base ensureCreateDirectory.
copy := [:aName :aSource |
  | d |
  d := base / aName.
  d ensureCreateDirectory.
  aSource asFileReference files do: [:f | f copyTo: d / f basename].
  d].
"The bytes of every file of aDir, by name."
contents := [:aDir | (aDir files collect: [:f | f basename -> f binaryContents]) asArray].
"Whether every file of aBefore but space.root is a prefix of the same file in aDir now."
kept := [:aDir :aBefore | aBefore allSatisfy: [:each |
  each key = 'space.root' or: [| now | now := (aDir / each key) binaryContents.
    now size >= each value size and: [(now copyFrom: 1 to: each value size) = each value]]]].

{ 'attribution' -> { '../conformance/rc6/vectors/attribution/space'. 8 }.
  'registry' -> { '../conformance/rc6/vectors/registry'. 7 } } do: [:each |
  | label version |
  label := each key.
  version := each value last.
  dir := copy value: label value: each value first.
  before := contents value: dir.
  space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
  [c that: label , ': the root is version ' , version printString is: space storage readRoot version equals: version.
   name := space listDatabases first.
   db := space openDatabase: name.
   tr := db newTransaction.
   tr setRootObject: 'written' value: 1.
   c that: label , ': a commit that writes is published' is: (tr commit; isActive) equals: false.
   c that: label , ': the value reads back' is: (db newTransaction getRootObject: 'written') equals: 1.
   c that: label , ': the root keeps version ' , version printString is: space storage readRoot version equals: version.
   space newDatabase: 'x'.
   c that: label , ': newDatabase: creates the database' is: (space listDatabases includes: 'x') equals: true.
   c that: label , ': the root still is version ' , version printString is: space storage readRoot version equals: version]
    ensure: [space close].
  c that: label , ': every file the space held is kept (rc6 atoms never rewritten)' is: (kept value: dir value: before) equals: true.
  c that: label , ': the root reads back on reopening' is: ([:s | | written | [written := (s openDatabase: name) newTransaction getRootObject: 'written']
    ensure: [s close]. written] value: (PBObjectSpace storage: (PBFileStorage path: dir pathString))) equals: 1].

"A version-4 space commits; its root becomes version 7."
v4 := copy value: 'database' value: '../conformance/vectors/database'.
before := contents value: v4.
space := PBObjectSpace storage: (PBFileStorage path: v4 pathString).
[c that: 'v4: the root is version 4' is: space storage readRoot version equals: 4.
 db := space openDatabase: 'db'.
 tr := db newTransaction.
 tr setRootObject: 'written' value: 1.
 tr commit.
 c that: 'v4: the commit is published' is: (db newTransaction getRootObject: 'written') equals: 1.
 c that: 'v4: the root written is version 7' is: space storage readRoot version equals: 7.
 space newDatabase: 'x'.
 c that: 'v4: newDatabase: creates the database' is: (space listDatabases includes: 'x') equals: true]
  ensure: [space close].
c that: 'v4: every file the space held is kept' is: (kept value: v4 value: before) equals: true.
base deleteAll.
c report displayNl.
