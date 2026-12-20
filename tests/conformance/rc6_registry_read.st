"EXPECT: rc6 registry read ok (23 checks)"
"The registry_database section of the rc6 manifest, read through the registry roots (plan phase 2,
 Task 6; the phase-2 row of rc6_sections.tsv): on a copy of the space, the newest version's
 __currentModules lists the manifest's installed names (PBModuleList >> names, its entries the pairs as
 written), its __catalog the manifest's catalog_names (PBRegistryCatalog >> names, key order), and each
 catalog object, answered by PBRegistryCatalog >> at: after its check, is a PBObject whose parents are
 its registry name alone. The registry of the version, built from the conformance modules declared as
 data (_rc6_registry_fixture.st: base, conformance.base, conformance.sales), has the key the manifest's
 installed list gives, and the snapshot keeps it: a second registryFrom: of the same directory answers
 the same registry, another directory a registry of its own. The conformance modules are module classes
 (the Smalltalk spelling, plan Task 9), loaded into this program by the fixture, so PBSnapshot >> registry,
 over the space's directory (PBModuleDirectory image), builds the same registry."
Import from: 'protobase'.
Import from: '_vectors'.
Import from: '_rc6_registry_fixture'.

(Vectors edition: 'rc6') edition.

| manifest section dir space db snap objects listed cat checks failures check dirA registry other |
manifest := Vectors manifest.
section := manifest at: 'registry_database'.
checks := 0.
failures := OrderedCollection new.
check := [:what :actual :expected |
  checks := checks + 1.
  actual = expected ifFalse: [
    failures add: what , ' is ' , actual printString , ', the manifest says ' , expected printString]].

dir := Vectors copySpace: 'registry_database'.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space openDatabase: 'db'.
snap := db snapshotAt: db history first.
objects := snap _root objects.

listed := PBRegistryRoots modulesIn: objects.
check value: 'the module list is a PBModuleList' value: (listed isKindOf: PBModuleList) value: true.
check value: 'the installed module names' value: listed names value: (section at: 'installed') asArray.
check value: 'the module list entries'
  value: (listed entries collect: [:each | { each key. each value }])
  value: { { 'base'. #() }. { 'conformance.base'. #() }. { 'conformance.sales'. #('conformance.base') } }.
check value: 'PBRegistryRoots listedModulesIn:' value: (PBRegistryRoots listedModulesIn: objects)
  value: (section at: 'installed') asArray.

cat := PBRegistryRoots catalogIn: objects.
check value: 'the catalog is a PBRegistryCatalog' value: (cat isKindOf: PBRegistryCatalog) value: true.
check value: 'the catalog names' value: cat names value: (section at: 'catalog_names') asArray.
(section at: 'catalog_names') do: [:name |
  | found |
  found := cat at: name.
  check value: 'the catalog object of ' , name , ' is a PBObject' value: found class value: PBObject.
  check value: 'the parents of the catalog object of ' , name value: found parents asArray value: { name }].
check value: 'a name the catalog lacks' value: (cat at: 'acme.Missing') value: nil.

dirA := Rc6RegistryFixture directory.
registry := snap registryFrom: dirA.
check value: 'the registry key' value: registry key value: #('base' 'conformance.base' 'conformance.sales').
check value: 'the registry key is the installed list' value: registry key value: (section at: 'installed') asArray.
check value: 'the parents of acme.sales.Order' value: (registry parentsOf: 'acme.sales.Order')
  value: #('acme.Partner' 'base').
check value: 'the snapshot keeps the registry' value: (snap registryFrom: dirA) == registry value: true.
other := snap registryFrom: Rc6RegistryFixture directory.
check value: 'another directory builds its own registry' value: other == registry value: false.
check value: 'of the same key' value: other key value: registry key.
check value: 'a new snapshot of the version builds again'
  value: ((db snapshotAt: db history first) registryFrom: dirA) == registry value: false.
check value: 'the space''s directory is the image''s' value: space moduleDirectory names
  value: #('base' 'conformance.base' 'conformance.sales').
check value: 'PBSnapshot >> registry: the installed list' value: (db snapshotAt: db history first) registry key
  value: (section at: 'installed') asArray.
check value: 'PBSnapshot >> registry equals the fixture directory''s registry'
  value: (db snapshotAt: db history first) registry = registry value: true.

space close.
dir deleteAll.
failures do: [:each | ('FAIL ' , each) displayNl].
failures isEmpty
  ifTrue: [('rc6 registry read ok (' , checks printString , ' checks)') displayNl]
  ifFalse: [('FAILED ' , failures size printString , ' check(s)') displayNl. Smalltalk exit: 1].
