"EXPECT: ok 53"
"The registry roots read (plan phase 2, Task 6; proto_db v2.0.0rc6 registry.py:1034-1138 and
 transactions.py:1079-1086; rc6 tests tests/unit/test_registry_roots.py, whose rows in
 registry_checklist.tsv name the checks below).

 PBModuleList >> entries checks the stored pairs (ModuleList.entries), names reads a list that does not
 start with base as if base came first (R235, Review Focus 1); PBRegistryCatalog >> at: checks the entry
 it answers (Catalog.get) and names answers the registry names in key order; PBRegistryRoots answers a
 registry root of its class or nil (registry_root), the listed module names (listed_modules) and nil for a
 module-list root that is not registry state (transactions._listed_modules). Every refusal is
 PBCorruptionError with proto_db's text, compared whole: the texts were read from rc6 in its venv
 (tests/interop/env_rc6.sh), on payloads built by hand as here. A Review Focus 1 list also builds its
 registry through a snapshot (registryFrom:), with no error."
Import from: 'protobase'.
Import from: '_check'.

"A DBObject subclass: Catalog.get answers a plain DBObject only."
PBObject subclass: #RegistryRootsSubObject.
RegistryRootsSubObject class >> typeName
  ^ 'test.registry_roots.Sub'.
PBObjectSpace registerAtomClass: RegistryRootsSubObject.

| both c t l modules catalog errorOf entriesOf roots objectIn base erpModel dir tmp space db snap sub entries parented |
c := Check new.
t := [:items | PBTuple withAll: items].
l := [:items | PBFrozenList withAll: items].
modules := [:value | PBModuleList _unsavedWithState: (PBFrozenDict withAssociations: { 'modules' -> value })].
catalog := [:value | PBRegistryCatalog _unsavedWithState: (PBFrozenDict withAssociations: { 'entries' -> value })].
"'<error class>: <text>' of what aBlock signals, or 'no error'."
errorOf := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
entriesOf := [:value | errorOf value: [(modules value: value) entries]].

"--- ModuleList.entries: the stored value checked (registry.py:1049-1065) ---"
c that: 'modules a list'
  is: (entriesOf value: (l value: { t value: { 'base'. t value: #() } }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': modules is a FrozenList, not a tuple'.
c that: 'modules a str' is: (entriesOf value: 'x')
  equals: 'PBCorruptionError: Registry root ''__currentModules'': modules is a str, not a tuple'.
c that: 'modules None' is: (entriesOf value: nil)
  equals: 'PBCorruptionError: Registry root ''__currentModules'': modules is a NoneType, not a tuple'.
c that: 'modules an int' is: (entriesOf value: 3)
  equals: 'PBCorruptionError: Registry root ''__currentModules'': modules is a int, not a tuple'.
c that: 'a pair that is a list' is: (entriesOf value: (t value: { l value: { 'base'. t value: #() } }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': [''base'', ()] is not a (module name, dependencies) pair'.
c that: 'a pair of three' is: (entriesOf value: (t value: { t value: { 'base'. t value: #(). 1 } }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': (''base'', (), 1) is not a (module name, dependencies) pair'.
c that: 'a pair of one' is: (entriesOf value: (t value: { t value: { 'base' } }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': (''base'',) is not a (module name, dependencies) pair'.
c that: 'an entry that is a str' is: (entriesOf value: (t value: { 'base' }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': ''base'' is not a (module name, dependencies) pair'.
c that: 'an entry that is None' is: (entriesOf value: (t value: { nil }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': None is not a (module name, dependencies) pair'.
c that: 'an empty name' is: (entriesOf value: (t value: { t value: { ''. t value: #() } }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': ('''', ()) is not a (module name, dependencies) pair'.
c that: 'a name that is an int' is: (entriesOf value: (t value: { t value: { 1. t value: #() } }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': (1, ()) is not a (module name, dependencies) pair'.
c that: 'depends a list' is: (entriesOf value: (t value: { t value: { 'a'. l value: #('b') } }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': (''a'', [''b'']) is not a (module name, dependencies) pair'.
c that: 'an empty dependency' is: (entriesOf value: (t value: { t value: { 'a'. t value: #('') } }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': (''a'', ('''',)) is not a (module name, dependencies) pair'.
c that: 'an empty dependency after a good one' is: (entriesOf value: (t value: { t value: { 'a'. t value: #('b' '') } }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': (''a'', (''b'', '''')) is not a (module name, dependencies) pair'.
c that: 'a dependency that is an int' is: (entriesOf value: (t value: { t value: { 'a'. t value: #(1) } }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': (''a'', (1,)) is not a (module name, dependencies) pair'.
c that: 'a name listed twice' is: (entriesOf value: (t value: {
    t value: { 'base'. t value: #() }. t value: { 'base'. t value: #() } }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': module ''base'' is listed twice'.
c that: 'the entries of a well-formed list, name -> depends in installation order'
  is: ((modules value: (t value: { t value: { 'base'. t value: #() }. t value: { 'a'. t value: #('base') } })) entries
    collect: [:each | { each key. each value }])
  equals: { { 'base'. #() }. { 'a'. #('base') } }.
c that: 'an empty list has no entries' is: (modules value: (t value: #())) entries equals: #().

c that: 'test_malformed_module_list_is_corrupt'
  is: ({ t value: { t value: { 'reg7_base' } }.
      t value: { t value: { 'reg7_base'. t value: #() }. t value: { 'reg7_base'. t value: #() } }.
      t value: { t value: { ''. t value: #() } }.
      t value: { t value: { 'reg7_base'. t value: #('') } }.
      t value: { t value: { 'reg7_base'. 'reg7_x' } }.
      t value: { t value: { 1. t value: #() } } } collect: [:each | entriesOf value: each])
  equals: ({ '(''reg7_base'',) is not a (module name, dependencies) pair'.
      'module ''reg7_base'' is listed twice'.
      '('''', ()) is not a (module name, dependencies) pair'.
      '(''reg7_base'', ('''',)) is not a (module name, dependencies) pair'.
      '(''reg7_base'', ''reg7_x'') is not a (module name, dependencies) pair'.
      '(1, ()) is not a (module name, dependencies) pair' }
    collect: [:each | 'PBCorruptionError: Registry root ''__currentModules'': ' , each]).

"--- ModuleList.names: base first (R235) ---"
c that: 'names of an empty list' is: (modules value: (t value: #())) names equals: #().
c that: 'Review Focus 1: another writer''s list that does not start with base'
  is: (modules value: (t value: { t value: { 'erp_model'. t value: #() }. t value: { 'base'. t value: #() } })) names
  equals: #('base' 'erp_model').
c that: 'a list without base reads as if base preceded it'
  is: (modules value: (t value: { t value: { 'erp_model'. t value: #() } })) names
  equals: #('base' 'erp_model').
c that: 'a list that starts with base reads as it is'
  is: (modules value: (t value: { t value: { 'base'. t value: #() }. t value: { 'a'. t value: #('base') } })) names
  equals: #('base' 'a').
c that: 'names checks the entries first'
  is: (errorOf value: [(modules value: (t value: { t value: { 'a'. t value: #('') } })) names])
  equals: 'PBCorruptionError: Registry root ''__currentModules'': (''a'', ('''',)) is not a (module name, dependencies) pair'.

"--- Catalog: entries a Dictionary; get checks the entry (registry.py:1102-1119) ---"
c that: 'entries a FrozenDict (names)' is: (errorOf value: [(catalog value: (PBFrozenDict withAssociations: #())) names])
  equals: 'PBCorruptionError: Registry root ''__catalog'': entries is a FrozenDict, not a Dictionary'.
c that: 'entries None (at:)' is: (errorOf value: [(catalog value: nil) at: 'a'])
  equals: 'PBCorruptionError: Registry root ''__catalog'': entries is a NoneType, not a Dictionary'.
c that: 'entries a str (at:)' is: (errorOf value: [(catalog value: 'x') at: 'a'])
  equals: 'PBCorruptionError: Registry root ''__catalog'': entries is a str, not a Dictionary'.
parented := PBObject withAll: #() parents: #('y' 'e').
entries := PBDictionary new.
{ 'a' -> (PBObject withAll: #()).
  'b' -> (PBObject withAll: #() parents: #('x')).
  'c' -> (RegistryRootsSubObject withAll: #() parents: #('c')).
  'd' -> 3.
  'e' -> parented.
  'f' -> (modules value: (t value: #())) } do: [:each | entries := entries setAt: each key value: each value].
sub := catalog value: entries.
#('a' 'b' 'c' 'd' 'f') do: [:name |
  c that: 'a catalog entry that is not a plain PBObject listing its name: ' , name is: (errorOf value: [sub at: name])
    equals: 'PBCorruptionError: Registry root ''__catalog'': the entry of ''' , name
      , ''' is not a DBObject with that registry name among its parents'].
c that: 'test_a_catalog_entry_must_be_a_plain_dbobject_with_persisted_parents'
  is: ({ RegistryRootsSubObject withAll: #(). PBObject withAll: #() parents: #('reg7.Other') } collect: [:entry |
    errorOf value: [(catalog value: (PBDictionary new setAt: 'reg7.Partner' value: entry)) at: 'reg7.Partner']])
  equals: (Array new: 2 withAll: 'PBCorruptionError: Registry root ''__catalog'': the entry of ''reg7.Partner'' is not a DBObject with that registry name among its parents').
c that: 'an entry with its name among other parents is answered' is: (sub at: 'e') == parented equals: true.
c that: 'an absent name answers nil' is: (sub at: 'z') equals: nil.
c that: 'the catalog names, in key order' is: sub names equals: #('a' 'b' 'c' 'd' 'e' 'f').

"--- registry_root and listed_modules (registry.py:1122-1138, transactions.py:1079-1086) ---"
roots := [:name :value | PBDictionary new setAt: name value: value].
objectIn := [:name :value | errorOf value: [PBRegistryRoots listedModulesIn: (roots value: name value: value)]].
c that: 'a __currentModules holding a PBObject'
  is: (objectIn value: '__currentModules' value: (PBObject withAll: { 'n' -> 1 }))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': its value is a DBObject, not a proto_db.registry.ModuleList: it is not registry state'.
c that: 'a __currentModules holding a Catalog'
  is: (objectIn value: '__currentModules' value: (catalog value: PBDictionary new))
  equals: 'PBCorruptionError: Registry root ''__currentModules'': its value is a Catalog, not a proto_db.registry.ModuleList: it is not registry state'.
c that: 'a __currentModules holding an int' is: (objectIn value: '__currentModules' value: 3)
  equals: 'PBCorruptionError: Registry root ''__currentModules'': its value is a int, not a proto_db.registry.ModuleList: it is not registry state'.
c that: 'a __catalog holding a ModuleList'
  is: (errorOf value: [PBRegistryRoots catalogIn: (roots value: '__catalog' value: (modules value: (t value: #())))])
  equals: 'PBCorruptionError: Registry root ''__catalog'': its value is a ModuleList, not a proto_db.registry.Catalog: it is not registry state'.
both := (PBDictionary new setAt: '__currentModules' value: 5)
  setAt: '__catalog' value: (PBObject withAll: { 'kind' -> 'not a catalog' }).
c that: 'test_wrong_typed_registry_root_is_corrupt'
  is: { errorOf value: [PBRegistryRoots listedModulesIn: both]. errorOf value: [PBRegistryRoots catalogIn: both] }
  equals: { 'PBCorruptionError: Registry root ''__currentModules'': its value is a int, not a proto_db.registry.ModuleList: it is not registry state'.
    'PBCorruptionError: Registry root ''__catalog'': its value is a DBObject, not a proto_db.registry.Catalog: it is not registry state' }.
c that: 'no __currentModules lists no module' is: (PBRegistryRoots listedModulesIn: PBDictionary new) equals: #().
c that: 'a __currentModules of None lists no module' is: (PBRegistryRoots listedModulesIn: (roots value: '__currentModules' value: nil)) equals: #().
c that: 'no __catalog answers nil' is: (PBRegistryRoots catalogIn: PBDictionary new) equals: nil.
c that: 'the listed modules, base first (Review Focus 1)'
  is: (PBRegistryRoots listedModulesIn: (roots value: '__currentModules'
    value: (modules value: (t value: { t value: { 'erp_model'. t value: #() }. t value: { 'base'. t value: #() } }))))
  equals: #('base' 'erp_model').
c that: 'listedModulesOrNilIn: a PBObject root is nil'
  is: (PBRegistryRoots listedModulesOrNilIn: (roots value: '__currentModules' value: (PBObject withAll: #()))) equals: nil.
c that: 'listedModulesOrNilIn: a malformed list is nil'
  is: (PBRegistryRoots listedModulesOrNilIn: (roots value: '__currentModules' value: (modules value: 'x'))) equals: nil.
c that: 'listedModulesOrNilIn: no root is an empty list'
  is: (PBRegistryRoots listedModulesOrNilIn: PBDictionary new) equals: #().
c that: 'listedModulesOrNilIn: a list, base first'
  is: (PBRegistryRoots listedModulesOrNilIn: (roots value: '__currentModules'
    value: (modules value: (t value: { t value: { 'erp_model'. t value: #() } })))) equals: #('base' 'erp_model').

"--- Review Focus 1 through a snapshot: another writer's list builds its registry, no error ---"
base := PBModuleDeclaration name: 'base' depends: #() extensions: #() dataDirectory: nil source: 'registry_roots.st'.
erpModel := PBModuleDeclaration name: 'erp_model' depends: #()
  extensions: { PBExtensionDeclaration registryName: 'erp.Opportunity' parents: #()
    definitions: { 'currency' -> (PBDefinition data: 'ARS') } qualname: 'Opportunity' }
  dataDirectory: nil source: 'registry_roots.st'.
dir := PBModuleDirectory withAll: { base. erpModel }.
tmp := FileSystem temp / ('pbst-registry-roots-' , Smalltalk pid printString).
tmp deleteAll.
tmp ensureCreateDirectory.
space := PBObjectSpace storage: (PBFileStorage path: tmp pathString).
db := space newDatabase: 'db'.
"The snapshot is built by its private initialiser over an in-memory PBDatabaseRoot on purpose: nothing in
 phase 2 writes __currentModules (installing is phase 5), and the rc6 vectors hold no list that does not
 start with base, so there is no stored version to open. registryFrom: is the public method under test."
snap := PBSnapshot basicNew
  _setRoot: (PBDatabaseRoot objects: (roots value: '__currentModules'
      value: (modules value: (t value: { t value: { 'erp_model'. t value: #() }. t value: { 'base'. t value: #() } })))
    mutables: PBDictionary new version: 1 committedAt: db history first committedAt origin: nil previous: nil)
  database: db.
c that: 'Review Focus 1: the registry of a list that does not start with base'
  is: ([(snap registryFrom: dir) key] on: PBDBError do: [:e | e messageText]) equals: #('base' 'erp_model').
c that: 'Review Focus 1: its chain' is: ((snap registryFrom: dir) chainOf: 'erp.Opportunity') size equals: 1.
c that: 'Review Focus 1: the list order plays no part (R253)'
  is: (snap registryFrom: dir) = (PBRegistry build: #('base' 'erp_model') from: dir) equals: true.
c that: 'a version that lists no module has no registry'
  is: ((db snapshotAt: db history first) registryFrom: dir) equals: nil.
space close.
tmp deleteAll.

c report displayNl.
