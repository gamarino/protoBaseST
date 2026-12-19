"_rc6_registry_fixture.st: the registry modules of the rc6 registry vector, declared as data (a helper).

proto_db v2.0.0rc6 tests/conformance/registry_fixture.py declares the two modules the registry_database
vector installs: conformance.base extends acme.Partner with the data default kind = 'partner';
conformance.sales depends on conformance.base and extends acme.sales.Order, with the registry-name
parent acme.Partner and the data default status = 'draft'. They are declared here as PBModuleDeclarations
(plan phase 2 Task 6); Task 9 rewrites them as module and extension classes.

base is declared as data too, as preflight ruling R2 says, until Task 10 ships the module base: name
'base', no dependencies, one extension of 'base' whose one definition, read_data_file, is a method that
refuses with PBNotSupportedError 'read_data_file: phase 2 Task 10'. Its definition names are Python's.

  Rc6RegistryFixture base               the declaration of base
  Rc6RegistryFixture conformanceBase    the declaration of conformance.base
  Rc6RegistryFixture conformanceSales   the declaration of conformance.sales
  Rc6RegistryFixture declarations       the three, in that order
  Rc6RegistryFixture directory          a PBModuleDirectory of the three
  Rc6RegistryFixture directoryWithout: anArrayOfNames
                                        a PBModuleDirectory of the three less the modules named

Each call answers new declarations: a PBExtensionDeclaration belongs to one module of one directory."

Import from: 'protobase'.

Object subclass: #Rc6RegistryFixture.

"Where the declarations are declared (PBModuleDeclaration source:)."
Rc6RegistryFixture class >> source
  ^ 'tests/conformance/_rc6_registry_fixture.st'.

Rc6RegistryFixture class >> base
  ^ PBModuleDeclaration name: 'base' depends: #()
    extensions: {
      PBExtensionDeclaration registryName: 'base' parents: #()
        definitions: { 'read_data_file' -> (PBDefinition method: [:receiver :call |
          PBNotSupportedError signal: 'read_data_file: phase 2 Task 10']) }
        qualname: 'Base' }
    dataDirectory: nil source: self source.

Rc6RegistryFixture class >> conformanceBase
  ^ PBModuleDeclaration name: 'conformance.base' depends: #()
    extensions: {
      PBExtensionDeclaration registryName: 'acme.Partner' parents: #()
        definitions: { 'kind' -> (PBDefinition data: 'partner') }
        qualname: 'Partner' }
    dataDirectory: nil source: self source.

Rc6RegistryFixture class >> conformanceSales
  ^ PBModuleDeclaration name: 'conformance.sales' depends: #('conformance.base')
    extensions: {
      PBExtensionDeclaration registryName: 'acme.sales.Order' parents: #('acme.Partner')
        definitions: { 'status' -> (PBDefinition data: 'draft') }
        qualname: 'Order' }
    dataDirectory: nil source: self source.

Rc6RegistryFixture class >> declarations
  ^ { self base. self conformanceBase. self conformanceSales }.

Rc6RegistryFixture class >> directory
  ^ PBModuleDirectory withAll: self declarations.

Rc6RegistryFixture class >> directoryWithout: anArrayOfNames
  ^ PBModuleDirectory withAll: (self declarations reject: [:each | anArrayOfNames includes: each name]).
