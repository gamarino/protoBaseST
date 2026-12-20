"EXPECT: ok 46"
"The Smalltalk module spelling (plan phase 2, Task 9; the spelling section S1, approved as decision P2-1):
 a module is a PBModule subclass, each extension a PBExtension subclass whose own class-side unary
 methods are its definitions. PBModule class >> declaration compiles a module class to the
 PBModuleDeclaration Task 4 builds by hand; the samples of the spelling section (erp_labels, erp_crm; their
 classes take a Spell prefix here, so that no test class clashes with the shipped modules of Tasks 11 and 12)
 and the conformance fixture's module classes compile to declarations equal to the hand-built ones, their
 method definitions compared whole (a PBExtensionMethod is equal for one extension class and selector) and
 their blocks' arity checked. Each refusal names the module, the registry name and the selector
 (registry.py:455-536's texts where Python has them). PBModuleDirectory image holds every loaded PBModule
 subclass; it and PBModuleDirectory modules: compile nothing until a build looks a module name up, so the
 module classes this program defines to be refused (two classes of one name among them) refuse only the
 lookups of their names, and a space over this image opens (decision P2-2). PBObjectSpace storage:modules:
 restricts a space to the classes given."
Import from: 'protobase'.
Import from: '_check'.
Import from: '../conformance/_rc6_registry_fixture'.

"--- the samples of the spelling section, classes renamed (erp_model is a stub the registry needs) ---"
PBModule subclass: #SpellModelModule.
SpellModelModule class >> moduleName  ^ 'erp_model'.
SpellModelModule class >> extensions  ^ { SpellModelOpportunity }.
PBExtension subclass: #SpellModelOpportunity.
SpellModelOpportunity class >> extends ^ 'erp.Opportunity'.
SpellModelOpportunity class >> stage ^ 'new'.

PBModule subclass: #SpellLabelsModule.
SpellLabelsModule class >> moduleName  ^ 'erp_labels'.
SpellLabelsModule class >> depends     ^ #('erp_model').
SpellLabelsModule class >> extensions  ^ { SpellLabelsOpportunity }.

PBExtension subclass: #SpellLabelsOpportunity.
SpellLabelsOpportunity class >> extends  ^ 'erp.Opportunity'.
SpellLabelsOpportunity class >> currency ^ 'ARS'.
SpellLabelsOpportunity class >> label
  ^ [:this | '#' , (PBCodec pyStr: this number) , ' ' , (PBCodec pyStr: this title) , ' (' , (PBCodec pyStr: this stage) , ')'].

PBModule subclass: #SpellCrmModule.
SpellCrmModule class >> moduleName  ^ 'erp_crm'.
SpellCrmModule class >> depends     ^ #('erp_labels').
SpellCrmModule class >> extensions  ^ { SpellCrmOpportunity }.

PBExtension subclass: #SpellCrmOpportunity.
SpellCrmOpportunity class >> extends  ^ 'erp.Opportunity'.
SpellCrmOpportunity class >> currency ^ 'USD'.
SpellCrmOpportunity class >> label
  ^ [:this | (PBCodec pyStr: this inherited label) , ', expected ' , (PBCodec pyStr: this expected) , ' ' , (PBCodec pyStr: this currency)].

"--- the reserved selectors of S1-D are not definitions; parents are registry names (what the reserved
 selectors declare is checked by declarations.st and its test, tests/unit/declarations.st: here each answers
 what declares nothing for a plain extension) ---"
PBModule subclass: #SpellReservedModule.
SpellReservedModule class >> moduleName ^ 'spell.reserved'.
SpellReservedModule class >> extensions ^ { SpellReservedThing }.
PBExtension subclass: #SpellReservedThing.
SpellReservedThing class >> extends ^ 'spell.Thing'.
SpellReservedThing class >> parents ^ #('spell.Parent').
SpellReservedThing class >> typeName ^ nil.
SpellReservedThing class >> supertypes ^ #().
SpellReservedThing class >> entity ^ #().
SpellReservedThing class >> descriptors ^ #().
SpellReservedThing class >> note ^ 'kept'.

"--- refused declarations: one module class each ---"
PBModule subclass: #SpellKeywordModule.
SpellKeywordModule class >> moduleName ^ 'spell.keyword'.
SpellKeywordModule class >> extensions ^ { SpellKeywordThing }.
PBExtension subclass: #SpellKeywordThing.
SpellKeywordThing class >> extends ^ 'spell.Thing'.
SpellKeywordThing class >> scaled: aFactor ^ aFactor.

PBModule subclass: #SpellBinaryModule.
SpellBinaryModule class >> moduleName ^ 'spell.binary'.
SpellBinaryModule class >> extensions ^ { SpellBinaryThing }.
PBExtension subclass: #SpellBinaryThing.
SpellBinaryThing class >> extends ^ 'spell.Thing'.
SpellBinaryThing class >> + other ^ other.

PBModule subclass: #SpellUnderscoreModule.
SpellUnderscoreModule class >> moduleName ^ 'spell.underscore'.
SpellUnderscoreModule class >> extensions ^ { SpellUnderscoreThing }.
PBExtension subclass: #SpellUnderscoreThing.
SpellUnderscoreThing class >> extends ^ 'spell.Thing'.
SpellUnderscoreThing class >> _helper ^ 1.

PBModule subclass: #SpellApiModule.
SpellApiModule class >> moduleName ^ 'spell.api'.
SpellApiModule class >> extensions ^ { SpellApiThing }.
PBExtension subclass: #SpellApiThing.
SpellApiThing class >> extends ^ 'spell.Thing'.
SpellApiThing class >> oid ^ 1.

PBModule subclass: #SpellAtomModule.
SpellAtomModule class >> moduleName ^ 'spell.atom'.
SpellAtomModule class >> extensions ^ { SpellAtomThing }.
PBExtension subclass: #SpellAtomThing.
SpellAtomThing class >> extends ^ 'spell.Thing'.
SpellAtomThing class >> partner ^ PBObject withAll: { 'n' -> 1 }.

PBModule subclass: #SpellArityModule.
SpellArityModule class >> moduleName ^ 'spell.arity'.
SpellArityModule class >> extensions ^ { SpellArityThing }.
PBExtension subclass: #SpellArityThing.
SpellArityThing class >> extends ^ 'spell.Thing'.
SpellArityThing class >> four ^ [:this :a :b :c | a].

PBModule subclass: #SpellNoTargetModule.
SpellNoTargetModule class >> moduleName ^ 'spell.notarget'.
SpellNoTargetModule class >> extensions ^ { SpellNoTargetThing }.
PBExtension subclass: #SpellNoTargetThing.
SpellNoTargetThing class >> note ^ 1.

PBModule subclass: #SpellNotExtensionModule.
SpellNotExtensionModule class >> moduleName ^ 'spell.notextension'.
SpellNotExtensionModule class >> extensions ^ { Object }.

PBModule subclass: #SpellTwiceInModule.
SpellTwiceInModule class >> moduleName ^ 'spell.twicein'.
SpellTwiceInModule class >> extensions ^ { SpellReservedThing. SpellReservedThing }.

PBModule subclass: #SpellTwiceAModule.
SpellTwiceAModule class >> moduleName ^ 'spell.twice'.
PBModule subclass: #SpellTwiceBModule.
SpellTwiceBModule class >> moduleName ^ 'spell.twice'.

"An abstract module class: it declares no module name, so no lookup finds it."
PBModule subclass: #SpellZNamelessModule.

"--- module classes that signal (each refers to a global that did not load): a lookup that does not need its
 module never meets the error; the lookup of its module does (decision P2-2) ---"
PBModule subclass: #SpellBrokenNameModule.
SpellBrokenNameModule class >> moduleName ^ SpellNoSuchGlobalName.
PBModule subclass: #SpellBrokenExtModule.
SpellBrokenExtModule class >> moduleName ^ 'spell.brokenext'.
SpellBrokenExtModule class >> extensions ^ { SpellNoSuchGlobalExt }.
PBModule subclass: #SpellBrokenTypeModule.
SpellBrokenTypeModule class >> moduleName ^ 'spell.brokentype'.
SpellBrokenTypeModule class >> extensions ^ { SpellBrokenTypeThing }.
PBExtension subclass: #SpellBrokenTypeThing.
SpellBrokenTypeThing class >> typeName ^ SpellNoSuchGlobalType.
"A sound type with a supertype: its compilation asks every loaded extension class for its typeName (P2-21)."
PBModule subclass: #SpellTypedModule.
SpellTypedModule class >> moduleName ^ 'spell.typed'.
SpellTypedModule class >> extensions ^ { SpellTypedThing }.
PBExtension subclass: #SpellTypedThing.
SpellTypedThing class >> typeName ^ 'spell.Typed'.
SpellTypedThing class >> supertypes ^ #('spell.Base').

| c errorOf shape hand data method expected tmp space storage arities db listing |
c := Check new.
"'<error class>: <text>' of what aBlock signals, or 'no error'."
errorOf := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
"A declaration as nested Arrays: the name, depends, data directory, source, and per extension its
 registry name, parents, qualname and definitions (name -> PBDefinition, compared whole: a data default by
 its canonical value, a method by its PBExtensionMethod, equal for one extension class and selector)."
shape := [:decl | { decl name. decl depends. decl dataDirectory. decl source asString.
  decl extensions collect: [:ext | { ext registryName. ext parents. ext qualname. ext definitions }] }].
data := [:v | PBDefinition data: v].
"The method aSelector of the extension class aClass, as the compiler makes it (the block is not compared)."
method := [:aClass :aSelector | PBDefinition method: (PBExtensionMethod extension: aClass selector: aSelector
  block: [:this | nil] where: 'hand-built')].
"The arities of the method blocks of a declaration's first extension, name -> numArgs."
arities := [:decl | (decl extensions first definitions select: [:each | each value kind == #method])
  collect: [:each | each key -> each value value block numArgs]].
hand := [:name :deps :exts :src | PBModuleDeclaration name: name depends: deps extensions: exts dataDirectory: nil source: src].

"--- the samples compile to the declarations built by hand ---"
expected := hand value: 'erp_labels' value: #('erp_model') value: {
    PBExtensionDeclaration registryName: 'erp.Opportunity' parents: #()
      definitions: { 'currency' -> (data value: 'ARS'). 'label' -> (method value: SpellLabelsOpportunity value: 'label') } qualname: 'SpellLabelsOpportunity' }
  value: 'SpellLabelsModule'.
c that: 'the erp_labels sample compiles to its declaration' is: (shape value: SpellLabelsModule declaration)
  equals: (shape value: expected).
expected := hand value: 'erp_crm' value: #('erp_labels') value: {
    PBExtensionDeclaration registryName: 'erp.Opportunity' parents: #()
      definitions: { 'currency' -> (data value: 'USD'). 'label' -> (method value: SpellCrmOpportunity value: 'label') } qualname: 'SpellCrmOpportunity' }
  value: 'SpellCrmModule'.
c that: 'the erp_crm sample compiles to its declaration' is: (shape value: SpellCrmModule declaration)
  equals: (shape value: expected).
c that: 'the method blocks keep their arity' is: { arities value: SpellLabelsModule declaration. arities value: PBBaseModule declaration }
  equals: { { 'label' -> 1 }. { 'read_data_file' -> 3 } }.
c that: 'a block answer is a method, any other answer a data default'
  is: ((SpellCrmModule declaration extensions first definitions) collect: [:each | each key -> each value kind])
  equals: { 'currency' -> #data. 'label' -> #method }.
c that: 'two compilations of one class answer equal definitions'
  is: SpellCrmModule declaration extensions first definitions = SpellCrmModule declaration extensions first definitions
  equals: true.
c that: 'the defaults of PBModule: no dependencies, no extensions, no data directory'
  is: { SpellTwiceAModule depends. SpellTwiceAModule extensions. SpellTwiceAModule dataDirectory }
  equals: { #(). #(). nil }.
c that: 'the conformance.base module class compiles to the declaration of the vector'
  is: (shape value: Rc6RegistryFixture conformanceBase)
  equals: (shape value: (hand value: 'conformance.base' value: #() value: {
    PBExtensionDeclaration registryName: 'acme.Partner' parents: #()
      definitions: { 'kind' -> (data value: 'partner') } qualname: 'ConformanceBasePartner' }
    value: 'ConformanceBaseModule')).
c that: 'the conformance.sales module class compiles to the declaration of the vector'
  is: (shape value: Rc6RegistryFixture conformanceSales)
  equals: (shape value: (hand value: 'conformance.sales' value: #('conformance.base') value: {
    PBExtensionDeclaration registryName: 'acme.sales.Order' parents: #('acme.Partner')
      definitions: { 'status' -> (data value: 'draft') } qualname: 'ConformanceSalesOrder' }
    value: 'ConformanceSalesModule')).
c that: 'the reserved selectors of S1-D are not definitions; parents are the extension''s'
  is: (shape value: SpellReservedModule declaration)
  equals: (shape value: (hand value: 'spell.reserved' value: #() value: {
    PBExtensionDeclaration registryName: 'spell.Thing' parents: #('spell.Parent')
      definitions: { 'note' -> (data value: 'kept') } qualname: 'SpellReservedThing' }
    value: 'SpellReservedModule')).
c that: 'the registry of the samples: chains newest first, the method of erp_labels inherited by erp_crm'
  is: (((PBRegistry build: #('base' 'erp_model' 'erp_labels' 'erp_crm')
      from: (PBModuleDirectory modules: { PBBaseModule. SpellModelModule. SpellLabelsModule. SpellCrmModule }))
    chainOf: 'erp.Opportunity') collect: [:link | link module])
  equals: #('erp_crm' 'erp_labels' 'erp_model').

"--- each refusal names the module, the registry name and the selector ---"
c that: 'a keyword class-side selector is refused' is: (errorOf value: [SpellKeywordModule declaration])
  equals: 'PBValidationError: Module ''spell.keyword'', extension of ''spell.Thing'': definition ''scaled:'': a definition is a unary class-side selector, not a keyword selector (SpellKeywordThing class >> scaled:)'.
c that: 'a binary class-side selector is refused' is: (errorOf value: [SpellBinaryModule declaration])
  equals: 'PBValidationError: Module ''spell.binary'', extension of ''spell.Thing'': definition ''+'': a definition is a unary class-side selector, not a binary selector (SpellBinaryThing class >> +)'.
c that: 'a selector starting with _ is refused' is: (errorOf value: [SpellUnderscoreModule declaration])
  equals: 'PBValidationError: Module ''spell.underscore'', extension of ''spell.Thing'': definition ''_helper'': a name starting with ''_'' is not a definition'.
c that: 'an API name is refused' is: (errorOf value: [SpellApiModule declaration])
  equals: 'PBValidationError: Module ''spell.api'', extension of ''spell.Thing'': definition ''oid'': the name is part of the DBObject API'.
c that: 'a data default holding an atom is refused with the definition named' is: (errorOf value: [SpellAtomModule declaration])
  equals: 'PBValidationError: Module ''spell.atom'', extension of ''spell.Thing'': definition ''partner'': a data default may not hold an atom (found DBObject); a default is shared by every object that inherits it'.
c that: 'a block of four arguments is refused' is: (errorOf value: [SpellArityModule declaration])
  equals: 'PBValidationError: Module ''spell.arity'', extension of ''spell.Thing'': definition ''four'': a method block takes the receiver, then nothing (a unary message), an argument (one keyword) or an argument and a Dictionary of the other keywords; this block takes 4 arguments'.
c that: 'an extension class that extends nothing is refused' is: (errorOf value: [SpellNoTargetModule declaration])
  equals: 'PBValidationError: The registry name of an extension in module ''spell.notarget'' must be a non-empty str, not None'.
c that: 'an extension that is not a PBExtension subclass is refused' is: (errorOf value: [SpellNotExtensionModule declaration])
  equals: 'PBValidationError: The extensions of module ''spell.notextension'' must be PBExtension subclasses, not Object'.
c that: 'an extension class given twice in one module is refused' is: (errorOf value: [SpellTwiceInModule declaration])
  equals: 'PBValidationError: Module ''spell.twicein'': its extension class SpellReservedThing is given twice; an extension class belongs to one module, once'.
c that: 'a module class without a moduleName is refused' is: (errorOf value: [SpellZNamelessModule declaration])
  equals: 'PBValidationError: A module name must be a non-empty str, not None'.

"--- PBModuleDirectory modules: and image: nothing is compiled until a lookup ---"
c that: 'two classes of one module name are refused by a lookup of the name, both named'
  is: (errorOf value: [(PBModuleDirectory modules: { SpellTwiceAModule. SpellTwiceBModule }) declarationNamed: 'spell.twice'])
  equals: 'PBValidationError: Module ''spell.twice'' is already declared at SpellTwiceAModule; it cannot be declared again at SpellTwiceBModule (one registry module name has one declaration in a process)'.
c that: 'one extension class in two modules is refused by a lookup of either'
  is: (errorOf value: [(PBModuleDirectory modules: { SpellReservedModule. SpellTwiceInModule }) declarationNamed: 'spell.reserved'])
  equals: 'PBValidationError: Module ''spell.reserved'': its extension class SpellReservedThing is the extension class of module ''spell.twicein'' too; an extension class belongs to one module, once'.
c that: 'a module class given twice is refused'
  is: (errorOf value: [PBModuleDirectory modules: { SpellCrmModule. SpellCrmModule }])
  equals: 'PBValidationError: The module class SpellCrmModule is given twice'.
c that: 'something that is not a module class is refused'
  is: (errorOf value: [PBModuleDirectory modules: { SpellCrmModule. SpellCrmOpportunity }])
  equals: 'PBValidationError: A module directory is built from PBModule subclasses, not SpellCrmOpportunity'.
c that: 'the classes given, by module name'
  is: (PBModuleDirectory modules: { SpellCrmModule. SpellLabelsModule }) names equals: #('erp_crm' 'erp_labels').
c that: 'the source of a compiled declaration is its module class'
  is: ((PBModuleDirectory modules: { SpellCrmModule }) declarationNamed: 'erp_crm') source equals: 'SpellCrmModule'.
c that: 'the image''s directory names every module a loaded class declares, compiling nothing'
  is: PBModuleDirectory image names
  equals: #('base' 'conformance.base' 'conformance.sales' 'erp_crm' 'erp_labels' 'erp_model' 'spell.api' 'spell.arity'
    'spell.atom' 'spell.binary' 'spell.brokenext' 'spell.brokentype' 'spell.keyword' 'spell.notarget'
    'spell.notextension' 'spell.reserved' 'spell.twice' 'spell.twicein' 'spell.typed' 'spell.underscore').
c that: 'the image''s directory compiles a sound module although broken ones are loaded'
  is: (PBModuleDirectory image declarationNamed: 'erp_crm') source equals: 'SpellCrmModule'.
c that: 'the image''s directory refuses two classes of one module name when the name is looked up'
  is: (errorOf value: [PBModuleDirectory image declarationNamed: 'spell.twice'])
  equals: 'PBValidationError: Module ''spell.twice'' is already declared at SpellTwiceAModule; it cannot be declared again at SpellTwiceBModule (one registry module name has one declaration in a process)'.
c that: 'the image''s directory refuses a broken class when its name is looked up'
  is: (errorOf value: [PBModuleDirectory image declarationNamed: 'spell.underscore'])
  equals: 'PBValidationError: Module ''spell.underscore'', extension of ''spell.Thing'': definition ''_helper'': a name starting with ''_'' is not a definition'.
c that: 'a name no class declares' is: (PBModuleDirectory image declarationNamed: 'spell.nobody') equals: nil.
c that: 'a module class whose moduleName signals declares no name'
  is: (PBModuleDirectory image names includes: nil) equals: false.
c that: 'a module compiles although another module class''s extensions signals'
  is: (PBModuleDirectory image declarationNamed: 'erp_labels') source equals: 'SpellLabelsModule'.
c that: 'a type with a supertype compiles although another extension class''s typeName signals'
  is: (PBModuleDirectory image declarationNamed: 'spell.typed') source equals: 'SpellTypedModule'.
c that: 'the lookup of a module whose classes signal refuses it, as an import that raises'
  is: { errorOf value: [PBModuleDirectory image declarationNamed: 'spell.brokenext'].
    errorOf value: [PBModuleDirectory image declarationNamed: 'spell.brokentype'] }
  equals: { 'PBNotSupportedError: Module ''spell.brokenext'' cannot be compiled from SpellBrokenExtModule: undefined global: SpellNoSuchGlobalExt'.
    'PBNotSupportedError: Module ''spell.brokentype'' cannot be compiled from SpellBrokenTypeModule: undefined global: SpellNoSuchGlobalType' }.
c that: 'a listed module no class declares names the module class whose moduleName signals'
  is: (errorOf value: [PBRegistry build: #('base' 'spell.ghost') from: PBModuleDirectory image])
  equals: 'PBNotSupportedError: Module ''spell.ghost'' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:); the module class SpellBrokenNameModule cannot answer its moduleName (Error: undefined global: SpellNoSuchGlobalName) and may be its class'.
c that: 'a directory of given classes adds nothing when its classes answer'
  is: (errorOf value: [PBRegistry build: #('base' 'spell.ghost') from: (PBModuleDirectory modules: { PBBaseModule })])
  equals: 'PBNotSupportedError: Module ''spell.ghost'' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)'.

"--- PBObjectSpace storage:modules: restricts a space to the classes given ---"
tmp := FileSystem temp / ('pbst-module-spelling-' , Smalltalk pid printString).
tmp deleteAll.
tmp ensureCreateDirectory.
space := PBObjectSpace storage: (PBFileStorage path: tmp pathString)
  modules: { PBBaseModule. SpellModelModule. SpellLabelsModule }.
c that: 'storage:modules: restricts the space''s directory to the classes given'
  is: space moduleDirectory names equals: #('base' 'erp_labels' 'erp_model').
c that: 'the space''s directory is made once' is: space moduleDirectory == space moduleDirectory equals: true.
c that: 'a module the classes do not give is not in the space''s directory'
  is: (space moduleDirectory declarationNamed: 'erp_crm') equals: nil.
space close.
storage := PBFileStorage path: tmp pathString.
c that: 'storage:modules: refuses a class that is not a module class'
  is: (errorOf value: [PBObjectSpace storage: storage modules: { Object }])
  equals: 'PBValidationError: A module directory is built from PBModule subclasses, not Object'.
c that: 'storage:modules: refuses a collection that is not an Array'
  is: (errorOf value: [PBObjectSpace storage: storage modules: SpellCrmModule])
  equals: 'PBValidationError: A module directory is built from an Array of PBModule subclasses, not SpellCrmModule'.
storage close.
space := PBObjectSpace storage: (PBFileStorage path: tmp pathString).
c that: 'storage: over an image holding broken module classes opens (nothing is compiled at open)'
  is: space listDatabases equals: #().
"Three versions of one database over this image, built in memory as object_view.st builds them: one lists
 sound modules only, one a module whose class signals, one a module no class declares."
db := space newDatabase: 'db'.
listing := [:names | PBSnapshot basicNew
  _setRoot: (PBDatabaseRoot objects: (PBDictionary new setAt: '__currentModules'
      value: (PBModuleList _unsavedWithState: (PBFrozenDict withAssociations: { 'modules' -> (PBTuple withAll:
        (names collect: [:each | PBTuple withAll: { each. PBTuple withAll: #() }])) })))
    mutables: PBDictionary new version: 1 committedAt: db history first committedAt origin: nil previous: nil)
  database: db].
c that: 'a database that does not list a module whose class signals builds its registry'
  is: ((listing value: #('base' 'erp_model' 'spell.typed')) registry key) equals: #('base' 'erp_model' 'spell.typed').
c that: 'a database that lists the module whose class signals is refused at its first registry need'
  is: (errorOf value: [(listing value: #('base' 'spell.brokenext')) registry])
  equals: 'PBNotSupportedError: Database ''db'' lists modules this process cannot load: Module ''spell.brokenext'' cannot be compiled from SpellBrokenExtModule: undefined global: SpellNoSuchGlobalExt'.
c that: 'a database that lists a module no class declares is told of the module class whose moduleName signals'
  is: (errorOf value: [(listing value: #('base' 'spell.ghost')) registry])
  equals: 'PBNotSupportedError: Database ''db'' lists modules this process cannot load: Module ''spell.ghost'' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:); the module class SpellBrokenNameModule cannot answer its moduleName (Error: undefined global: SpellNoSuchGlobalName) and may be its class'.
space close.
tmp deleteAll.

c report displayNl.
