"EXPECT: ok 12"
"A database that lists a module this image has no Smalltalk version of (plan phase 2, Task 6; proto_db
 v2.0.0rc6 transactions.py:736-745 and :1250-1263, registry.py:683; decisions P2-2, P2-3; rc6 tests
 tests/unit/test_registry_database.py, whose rows in registry_checklist.tsv name the checks below).

 On a copy of the rc6 registry vector (base, conformance.base, conformance.sales; read through snapshots
 only), PBSnapshot >> registryFrom: a directory that lacks a listed module is PBNotSupportedError
 'Database <db> lists modules this process cannot load: ' followed by the text of PBRegistry build:from:
 (decision P2-3), naming the first module the directory lacks in list order. Opening the space, the
 database and the snapshot, reading its roots and PBNotation dumpSpace:to: need no registry and keep
 working (P2-2: the refusal comes at the first use of the registry, never at open). No failure is
 remembered (deviation R202): a space made later over a directory that has the module (the image's, PBSnapshot
 >> registry, plan Task 9) builds it, and the text never carries proto_db's remembered suffix. A version that lists no module has no registry.
 SKIP without the rc6 vectors."
Import from: 'protobase'.
Import from: '_check'.
Import from: '../conformance/_rc6_registry_fixture'.

| c vector tmp copy space db snap textOf prefix missing dumped otherTmp otherSpace otherDb |
c := Check new.
vector := '../conformance/rc6/vectors/registry' asFileReference.
(vector / 'space.root') exists ifFalse: [
  'SKIP: the rc6 vectors are absent (run tests/conformance/fetch_vectors.sh rc6)' displayNl.
  Smalltalk exit: 0].
tmp := FileSystem temp / ('pbst-registry-missing-' , Smalltalk pid printString).
tmp deleteAll.
copy := tmp / 'space'.
copy ensureCreateDirectory.
vector files do: [:f | f copyTo: copy / f basename].

"'<error class>: <text>' of what aBlock signals, or 'no error'."
textOf := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
prefix := 'PBNotSupportedError: Database ''db'' lists modules this process cannot load: '.
missing := [:name | 'Module ''' , name
  , ''' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)'].

space := PBObjectSpace storage: (PBFileStorage path: copy pathString).
db := space openDatabase: 'db'.
snap := db snapshotAt: db history first.
c that: 'the space, the database and the snapshot open' is: snap version equals: 2.
c that: 'conformance.sales absent'
  is: (textOf value: [snap registryFrom: (Rc6RegistryFixture directoryWithout: #('conformance.sales'))])
  equals: prefix , (missing value: 'conformance.sales').
c that: 'both absent: the first in list order is named'
  is: (textOf value: [snap registryFrom: (Rc6RegistryFixture directoryWithout: #('conformance.sales' 'conformance.base'))])
  equals: prefix , (missing value: 'conformance.base').
c that: 'every module absent: base, first in the list, is named'
  is: (textOf value: [snap registryFrom: (PBModuleDirectory withAll: #())])
  equals: prefix , (missing value: 'base').
c that: 'the failure is not remembered: the same text again, no suffix'
  is: (textOf value: [snap registryFrom: (Rc6RegistryFixture directoryWithout: #('conformance.sales'))])
  equals: prefix , (missing value: 'conformance.sales').
c that: 'the roots still read' is: snap rootNames asArray equals: #('__catalog' '__currentModules' 'plain').
c that: 'a record still reads' is: ((snap getRootObject: 'plain') at: 'n') equals: 1.
dumped := tmp / 'dump.json'.
PBNotation dumpSpace: space to: dumped pathString.
c that: 'PBNotation dumpSpace:to: needs no registry' is: (dumped exists and: [dumped size > 0]) equals: true.
space close.
"A PBModuleDirectory is immutable and a space builds its directory once, when it is made, so 'a module
 loaded later' is a space made after it: one directory per space, never a second directory given to one
 snapshot. A space restricted to the module classes less conformance.sales (storage:modules:) refuses its
 snapshot's registry; a space made afterwards over the image's directory (storage:; this program has loaded
 the fixture's three module classes) finds it: the refusal kept nothing (R202)."
space := PBObjectSpace storage: (PBFileStorage path: copy pathString)
  modules: (Rc6RegistryFixture moduleClassesWithout: #('conformance.sales')).
db := space openDatabase: 'db'.
snap := db snapshotAt: db history first.
c that: 'a space without the module refuses its registry'
  is: (textOf value: [snap registry]) equals: prefix , (missing value: 'conformance.sales').
space close.
space := PBObjectSpace storage: (PBFileStorage path: copy pathString).
db := space openDatabase: 'db'.
snap := db snapshotAt: db history first.
c that: 'a module loaded later is found (R202: no remembered failure)'
  is: snap registry key equals: #('base' 'conformance.base' 'conformance.sales').
c that: 'the failures kept nothing; the registry built is kept' is: snap registry == snap registry
  equals: true.
space close.

"A version that lists no module has no registry, whatever the directory."
otherTmp := tmp / 'empty'.
otherTmp ensureCreateDirectory.
otherSpace := PBObjectSpace storage: (PBFileStorage path: otherTmp pathString).
otherDb := otherSpace newDatabase: 'db'.
c that: 'no module listed: nil' is: ((otherDb snapshotAt: otherDb history first) registryFrom: (PBModuleDirectory withAll: #()))
  equals: nil.
otherSpace close.
tmp deleteAll.

c report displayNl.
