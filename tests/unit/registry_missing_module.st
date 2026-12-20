"EXPECT: ok 18"
"A database that lists a module this image has no Smalltalk version of (plan phase 2, Task 6; proto_db
 v2.0.0rc6 transactions.py:736-745 and :1250-1263, registry.py:683; decisions P2-2, P2-3; rc6 tests
 tests/unit/test_registry_database.py, whose rows in registry_checklist.tsv name the checks below).

 On a copy of the rc6 registry vector (base, conformance.base, conformance.sales; read through snapshots
 only), PBSnapshot >> registryFrom: a directory that lacks a listed module is PBNotSupportedError
 'Database <db> lists modules this process cannot load: ' followed by the text of PBRegistry build:from:
 (decision P2-3), naming the first module the directory lacks in list order. Opening the space, the
 database and the snapshot, reading its roots and PBNotation dumpSpace:to: need no registry and keep
 working (P2-2: the refusal comes at the first use of the registry, never at open). A version that lists
 no module has no registry.

 The image's directory (PBModuleDirectory image, a space opened with storage:; plan Task 9) compiles a
 module class only when a build needs its name, as proto_db imports a listed module only when it builds a
 registry (registry.py:664-745). This program loads three broken module classes (two declaring
 'broken.dup', one 'broken.def' with a definition named _helper): a phase-1 space still opens, writes and
 dumps; the registry vector's database, which lists none of them, resolves; a version that lists one is
 refused at the first lookup that needs the registry, its refusal (PBValidationError) prefixed as a
 missing module's.

 No failure is remembered (deviation R202), and a module loaded later is found: a version listing
 'late.module' is refused, then a file declaring that module class is written to a temporary directory
 and loaded with Import from:, and the same snapshot, and a space opened afterwards, build the registry;
 the text never carries proto_db's remembered suffix. Versions that list modules nothing in phase 2 can
 write are built in memory by PBSnapshot's private initialiser, as registry_roots.st does.
 SKIP without the rc6 vectors."
Import from: 'protobase'.
Import from: '_check'.
Import from: '../conformance/_rc6_registry_fixture'.

"Broken module classes: refused only by a build whose list names their module."
PBModule subclass: #BrokenDupAModule.
BrokenDupAModule class >> moduleName ^ 'broken.dup'.
PBModule subclass: #BrokenDupBModule.
BrokenDupBModule class >> moduleName ^ 'broken.dup'.
PBModule subclass: #BrokenDefModule.
BrokenDefModule class >> moduleName ^ 'broken.def'.
BrokenDefModule class >> extensions ^ { BrokenDefThing }.
PBExtension subclass: #BrokenDefThing.
BrokenDefThing class >> extends ^ 'broken.Thing'.
BrokenDefThing class >> _helper ^ 1.

| c vector tmp copy space db snap textOf prefix missing dumped otherTmp otherSpace otherDb t modules listing
  rec lateDir lateSnap tx |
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
t := [:items | PBTuple withAll: items].
modules := [:pairs | PBModuleList _unsavedWithState: (PBFrozenDict withAssociations: { 'modules' -> (t value: pairs) })].
"A snapshot of aDatabase whose version lists base and aName (built in memory, see the header)."
listing := [:aDatabase :aName | PBSnapshot basicNew
  _setRoot: (PBDatabaseRoot objects: (PBDictionary new setAt: '__currentModules'
      value: (modules value: { t value: { 'base'. t value: #() }. t value: { aName. t value: #() } }))
    mutables: PBDictionary new version: 1 committedAt: aDatabase history first committedAt origin: nil previous: nil)
  database: aDatabase].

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
"--- broken module classes in the image: refused only where a build needs them ---"
c that: 'a database that lists no broken module resolves normally'
  is: { snap registry key. (snap view: ((snap getRootObject: '__catalog') at: 'acme.sales.Order')) status }
  equals: { #('base' 'conformance.base' 'conformance.sales'). 'draft' }.
rec := PBObject withAll: { 'n' -> 1 } parents: { 'broken.Thing' }.
c that: 'a version listing a broken module: an own attribute needs no registry'
  is: ((listing value: db value: 'broken.def') view: rec) n equals: 1.
c that: 'a version listing a broken module is refused at the first lookup that needs the registry'
  is: (textOf value: [((listing value: db value: 'broken.def') view: rec) note])
  equals: 'PBValidationError: Database ''db'' lists modules this process cannot load: Module ''broken.def'', extension of ''broken.Thing'': definition ''_helper'': a name starting with ''_'' is not a definition'.
c that: 'a version listing a module two classes declare is refused, both named'
  is: (textOf value: [(listing value: db value: 'broken.dup') registry])
  equals: 'PBValidationError: Database ''db'' lists modules this process cannot load: Module ''broken.dup'' is already declared at BrokenDupAModule; it cannot be declared again at BrokenDupBModule (one registry module name has one declaration in a process)'.

"--- a module loaded later is found (R202: no remembered failure) ---"
lateSnap := listing value: db value: 'late.module'.
c that: 'before the module is loaded: refused'
  is: (textOf value: [lateSnap registry]) equals: prefix , (missing value: 'late.module').
lateDir := tmp / 'late'.
lateDir ensureCreateDirectory.
(lateDir / 'late_module.st') contents: 'PBModule subclass: #LateModuleModule.
LateModuleModule class >> moduleName ^ ''late.module''.
LateModuleModule class >> extensions ^ { LateModuleThing }.
PBExtension subclass: #LateModuleThing.
LateModuleThing class >> extends ^ ''late.Thing''.
LateModuleThing class >> note ^ ''loaded late''.
'.
Import from: (lateDir / 'late_module') pathString.
c that: 'after Import from: the same snapshot builds the registry (the failure kept nothing)'
  is: lateSnap registry key equals: #('base' 'late.module').
space close.
space := PBObjectSpace storage: (PBFileStorage path: copy pathString).
db := space openDatabase: 'db'.
c that: 'a space opened afterwards finds the module'
  is: ((listing value: db value: 'late.module') view: (PBObject withAll: #() parents: { 'late.Thing' })) note
  equals: 'loaded late'.
space close.

"A version that lists no module has no registry, whatever the directory."
otherTmp := tmp / 'empty'.
otherTmp ensureCreateDirectory.
otherSpace := PBObjectSpace storage: (PBFileStorage path: otherTmp pathString).
otherDb := otherSpace newDatabase: 'db'.
tx := otherDb newTransaction.
tx setRootObject: 'plain' value: (PBObject withAll: { 'n' -> 1 }).
tx commit.
c that: 'a broken module class in the image: a phase-1 space opens, writes and reads'
  is: (((otherDb snapshotAt: otherDb history first) getRootObject: 'plain') at: 'n') equals: 1.
PBNotation dumpSpace: otherSpace to: (tmp / 'empty.json') pathString.
c that: 'a broken module class in the image: a phase-1 space dumps' is: (tmp / 'empty.json') exists equals: true.
c that: 'no module listed: nil' is: ((otherDb snapshotAt: otherDb history first) registryFrom: (PBModuleDirectory withAll: #()))
  equals: nil.
otherSpace close.
tmp deleteAll.

c report displayNl.
