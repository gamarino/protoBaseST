"_rc6_registry_fixture.st: the registry modules of the rc6 registry vector, as module classes (a helper).

proto_db v2.0.0rc6 tests/conformance/registry_fixture.py declares the two modules the registry_database
vector installs: conformance.base extends acme.Partner with the data default kind = 'partner';
conformance.sales depends on conformance.base and extends acme.sales.Order, with the registry-name
parent acme.Partner and the data default status = 'draft'. They are written here in the Smalltalk module
spelling (plan phase 2, Task 9; decision P2-1): two module classes and two extension classes, whose
declarations (PBModule class >> declaration) equal the hand-built ones of Task 6
(tests/unit/module_spelling.st compares them).

base is a test version until Task 10 ships the module base (preflight ruling R2): module class
Rc6FixtureBaseModule, name 'base', no dependencies, one extension of 'base' whose one definition,
read_data_file, is a method that refuses with PBNotSupportedError 'read_data_file: phase 2 Task 10'. Task 10
deletes it, since two loaded classes of one module name are refused (PBModuleDirectory image).

A program that imports this file has these three module classes in its image, so PBModuleDirectory image
(the directory of a space opened with PBObjectSpace storage:) declares base, conformance.base and
conformance.sales.

  Rc6RegistryFixture moduleClasses      the three module classes: base, conformance.base, conformance.sales
  Rc6RegistryFixture baseModuleClass    the module class of the test version of base
  Rc6RegistryFixture base               the declaration of base
  Rc6RegistryFixture conformanceBase    the declaration of conformance.base
  Rc6RegistryFixture conformanceSales   the declaration of conformance.sales
  Rc6RegistryFixture declarations       the three, in that order
  Rc6RegistryFixture directory          a PBModuleDirectory of the three (PBModuleDirectory modules:)
  Rc6RegistryFixture directoryWithout: anArrayOfNames
                                        a PBModuleDirectory of the three less the modules named
  Rc6RegistryFixture moduleClassesWithout: anArrayOfNames
                                        the module classes less those of the modules named

Each call compiles the classes again: a PBModuleDirectory is immutable and holds declarations of its own."

Import from: 'protobase'.

"--- base, a test version until Task 10 ---"
PBModule subclass: #Rc6FixtureBaseModule.
Rc6FixtureBaseModule class >> moduleName  ^ 'base'.
Rc6FixtureBaseModule class >> extensions  ^ { Rc6FixtureBaseModuleBase }.

PBExtension subclass: #Rc6FixtureBaseModuleBase.
Rc6FixtureBaseModuleBase class >> extends ^ 'base'.
Rc6FixtureBaseModuleBase class >> read_data_file
  ^ [:this :path :keywords | PBNotSupportedError signal: 'read_data_file: phase 2 Task 10'].

"--- conformance.base (registry_fixture.py) ---"
PBModule subclass: #ConformanceBaseModule.
ConformanceBaseModule class >> moduleName  ^ 'conformance.base'.
ConformanceBaseModule class >> extensions  ^ { ConformanceBasePartner }.

PBExtension subclass: #ConformanceBasePartner.
ConformanceBasePartner class >> extends ^ 'acme.Partner'.
ConformanceBasePartner class >> kind    ^ 'partner'.

"--- conformance.sales (registry_fixture.py) ---"
PBModule subclass: #ConformanceSalesModule.
ConformanceSalesModule class >> moduleName  ^ 'conformance.sales'.
ConformanceSalesModule class >> depends     ^ #('conformance.base').
ConformanceSalesModule class >> extensions  ^ { ConformanceSalesOrder }.

PBExtension subclass: #ConformanceSalesOrder.
ConformanceSalesOrder class >> extends ^ 'acme.sales.Order'.
ConformanceSalesOrder class >> parents ^ #('acme.Partner').
ConformanceSalesOrder class >> status  ^ 'draft'.

Object subclass: #Rc6RegistryFixture.

Rc6RegistryFixture class >> baseModuleClass
  ^ Rc6FixtureBaseModule.

Rc6RegistryFixture class >> moduleClasses
  ^ { Rc6FixtureBaseModule. ConformanceBaseModule. ConformanceSalesModule }.

Rc6RegistryFixture class >> moduleClassesWithout: anArrayOfNames
  ^ self moduleClasses reject: [:each | anArrayOfNames includes: each moduleName].

Rc6RegistryFixture class >> base
  ^ Rc6FixtureBaseModule declaration.

Rc6RegistryFixture class >> conformanceBase
  ^ ConformanceBaseModule declaration.

Rc6RegistryFixture class >> conformanceSales
  ^ ConformanceSalesModule declaration.

Rc6RegistryFixture class >> declarations
  ^ { self base. self conformanceBase. self conformanceSales }.

Rc6RegistryFixture class >> directory
  ^ PBModuleDirectory modules: self moduleClasses.

Rc6RegistryFixture class >> directoryWithout: anArrayOfNames
  ^ PBModuleDirectory modules: (self moduleClassesWithout: anArrayOfNames).
