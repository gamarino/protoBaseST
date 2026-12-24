"EXPECT: ok 26"
"A space whose root is version 5 or above is read, never written (phase 1 of the rc6 parity
 programme; docs/deviations.md, Transactions and storage). On a copy of the rc6 vector spaces
 attribution (root version 8) and registry (root version 7): a transaction that sets a root fails at
 commit with PBNotSupportedError whose text is exactly PBFormat writeRefusalFor: of the root's version,
 and ends aborted; newDatabase: the same; a transaction that read and wrote nothing still commits
 (nothing is written); the directory's files are byte-identical afterwards (SHA-256 of every file: the
 refusal comes before the commit is queued, so no atom is saved and space.lock is never created). A
 version-4 space (a copy of the rc4 database vector) still commits and creates a database. The race of
 a root upgraded between the check and the publish is write_refused_race.st."
Import from: 'protobase'.
Import from: '_check'.

"A space whose commit pre-pass would conflict (phase 4 Task 10, review M6): its published-root seam signals
 PBConflictError, so a commit that reached the pre-pass would end in a conflict; the refusal of a version 5
 to 8 root comes first."
PBObjectSpace subclass: #PrepassConflictSpace.
PrepassConflictSpace >> _publishedRecordFor: aTransaction
  ^ (PBConflictError text: 'the pre-pass ran' unit: nil database: aTransaction database name) signal.

| c base copy digests refusal dir before space db tr name v4 |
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
"The SHA-256 of every file of aDir, by name."
digests := [:aDir |
  ((aDir files collect: [:f | f basename -> f binaryContents sha256 hex]) asSortedCollection: [:a :b | a key <= b key]) asArray].
"The text of the PBNotSupportedError aBlock signals, else a description of what it did."
refusal := [:aBlock |
  [aBlock value. 'no error'] on: Error do: [:e |
    e return: ((e isKindOf: PBNotSupportedError) ifTrue: [e messageText] ifFalse: [e class name , ': ' , e messageText printString])]].

{ 'attribution' -> { '../conformance/rc6/vectors/attribution/space'. 8 }.
  'registry' -> { '../conformance/rc6/vectors/registry'. 7 } } do: [:each |
  | label version |
  label := each key.
  version := each value last.
  dir := copy value: label value: each value first.
  before := digests value: dir.
  space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
  [c that: label , ': the root is version ' , version printString is: space storage readRoot version equals: version.
   name := space listDatabases first.
   db := space openDatabase: name.
   tr := db newTransaction.
   tr setRootObject: 'written' value: 1.
   c that: label , ': a commit that writes is refused with the Task-8 text'
     is: (refusal value: [tr commit]) equals: (PBFormat writeRefusalFor: version).
   c that: label , ': the refused transaction ended' is: tr isActive equals: false.
   c that: label , ': the text names phase 4' isTrue: ((PBFormat writeRefusalFor: version) includesSubstring: 'phase 4 of the rc6 parity programme').
   c that: label , ': the text spells the version protoBaseST 0.5.0' isTrue: ((PBFormat writeRefusalFor: version)
     includesSubstring: 'protoBaseST 0.5.0 reads it but writes only format-4 spaces').
   c that: label , ': newDatabase: is refused with the same text'
     is: (refusal value: [space newDatabase: 'x']) equals: (PBFormat writeRefusalFor: version).
   tr := db newTransaction.
   tr rootNames.
   c that: label , ': a transaction that wrote nothing commits' is: (tr commit; isActive) equals: false.
   c that: label , ': the refusal comes before the pre-pass (no conflict reported)'
     is: ([| s2 t2 | s2 := PrepassConflictSpace storage: (PBFileStorage path: dir pathString).
         [t2 := (s2 openDatabase: name) newTransaction.
          t2 rootNames.
          t2 setRootObject: 'written' value: 1.
          refusal value: [t2 commit]] ensure: [s2 close]] value)
     equals: (PBFormat writeRefusalFor: version).
   c that: label , ': nothing was committed' is: (space listDatabases includes: 'x') equals: false]
    ensure: [space close].
  c that: label , ': every file is byte-identical' is: (digests value: dir) equals: before.
  c that: label , ': no space.lock was created' is: (dir / 'space.lock') exists equals: false].

"A version-4 space still commits."
v4 := copy value: 'database' value: '../conformance/vectors/database'.
space := PBObjectSpace storage: (PBFileStorage path: v4 pathString).
[c that: 'v4: the root is version 4' is: space storage readRoot version equals: 4.
 db := space openDatabase: 'db'.
 tr := db newTransaction.
 tr setRootObject: 'written' value: 1.
 tr commit.
 c that: 'v4: the commit is published' is: (db newTransaction getRootObject: 'written') equals: 1.
 space newDatabase: 'x'.
 c that: 'v4: newDatabase: creates the database' is: (space listDatabases includes: 'x') equals: true.
 c that: 'v4: the root written is version 4' is: space storage readRoot version equals: 4]
  ensure: [space close].
base deleteAll.
c report displayNl.
