"EXPECT: ok 32"
"The Smalltalk module spelling (plan phase 2, Task 9; the spelling section S1, approved as decision P2-1):
 a module is a PBModule subclass, each extension a PBExtension subclass whose own class-side unary
 methods are its definitions. PBModule class >> declaration compiles a module class to the
 PBModuleDeclaration Task 4 builds by hand; the samples of the spelling section (erp_labels, erp_crm) and
 the conformance fixture's module classes compile to declarations equal to the hand-built ones. Each
 refusal names the module, the registry name and the selector (registry.py:455-536's texts where Python
 has them). PBModuleDirectory image holds every loaded PBModule subclass and refuses two classes of one
 module name, naming both; PBObjectSpace storage:modules: restricts a space to the classes given.

 This program defines module classes that are refused on purpose, so the image's directory of this
 program is refused: the duplicate pair SpellTwiceAModule / SpellTwiceBModule is found first (the classes
 are visited by name and every module name is read before any extension is compiled)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '../conformance/_rc6_registry_fixture'.

"--- the samples of the spelling section, verbatim (erp_model is a stub the registry needs) ---"
PBModule subclass: #ErpModelStubModule.
ErpModelStubModule class >> moduleName  ^ 'erp_model'.
ErpModelStubModule class >> extensions  ^ { ErpModelStubOpportunity }.
PBExtension subclass: #ErpModelStubOpportunity.
ErpModelStubOpportunity class >> extends ^ 'erp.Opportunity'.
ErpModelStubOpportunity class >> stage ^ 'new'.

PBModule subclass: #ErpLabelsModule.
ErpLabelsModule class >> moduleName  ^ 'erp_labels'.
ErpLabelsModule class >> depends     ^ #('erp_model').
ErpLabelsModule class >> extensions  ^ { ErpLabelsOpportunity }.

PBExtension subclass: #ErpLabelsOpportunity.
ErpLabelsOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpLabelsOpportunity class >> currency ^ 'ARS'.
ErpLabelsOpportunity class >> label
  ^ [:this | '#' , this number printString , ' ' , this title , ' (' , this stage , ')'].

PBModule subclass: #ErpCrmModule.
ErpCrmModule class >> moduleName  ^ 'erp_crm'.
ErpCrmModule class >> depends     ^ #('erp_labels').
ErpCrmModule class >> extensions  ^ { ErpCrmOpportunity }.

PBExtension subclass: #ErpCrmOpportunity.
ErpCrmOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpCrmOpportunity class >> currency ^ 'USD'.
ErpCrmOpportunity class >> label
  ^ [:this | this inherited label , ', expected ' , this expected printString , ' ' , this currency].

"--- the reserved selectors of S1-D are not definitions; parents are registry names ---"
PBModule subclass: #SpellReservedModule.
SpellReservedModule class >> moduleName ^ 'spell.reserved'.
SpellReservedModule class >> extensions ^ { SpellReservedThing }.
PBExtension subclass: #SpellReservedThing.
SpellReservedThing class >> extends ^ 'spell.Thing'.
SpellReservedThing class >> parents ^ #('spell.Parent').
SpellReservedThing class >> typeName ^ 'spell.Thing'.
SpellReservedThing class >> supertypes ^ #().
SpellReservedThing class >> entity ^ true.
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

"Named to be visited after the duplicate pair (the image's directory reads module names by class name)."
PBModule subclass: #SpellZNamelessModule.

| c errorOf shape hand data method expected tmp space spaced |
c := Check new.
"'<error class>: <text>' of what aBlock signals, or 'no error'."
errorOf := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
"A declaration as nested Arrays: the name, depends, data directory, source, and per extension its
 registry name, parents, qualname and definitions (name, kind, and the value of a data default): the
 blocks of two compilations are different objects, so a method is compared by its kind."
shape := [:decl | { decl name. decl depends. decl dataDirectory. decl source asString.
  decl extensions collect: [:ext | { ext registryName. ext parents. ext qualname.
    ext definitions collect: [:each | { each key. each value kind.
      each value kind == #data ifTrue: [each value value] ifFalse: [nil] }] }] }].
data := [:v | PBDefinition data: v].
method := PBDefinition method: [:receiver :call | nil].
hand := [:name :deps :exts :src | PBModuleDeclaration name: name depends: deps extensions: exts dataDirectory: nil source: src].

"--- the samples compile to the declarations built by hand ---"
expected := hand value: 'erp_labels' value: #('erp_model') value: {
    PBExtensionDeclaration registryName: 'erp.Opportunity' parents: #()
      definitions: { 'currency' -> (data value: 'ARS'). 'label' -> method } qualname: 'ErpLabelsOpportunity' }
  value: 'ErpLabelsModule'.
c that: 'the erp_labels sample compiles to its declaration' is: (shape value: ErpLabelsModule declaration)
  equals: (shape value: expected).
expected := hand value: 'erp_crm' value: #('erp_labels') value: {
    PBExtensionDeclaration registryName: 'erp.Opportunity' parents: #()
      definitions: { 'currency' -> (data value: 'USD'). 'label' -> method } qualname: 'ErpCrmOpportunity' }
  value: 'ErpCrmModule'.
c that: 'the erp_crm sample compiles to its declaration' is: (shape value: ErpCrmModule declaration)
  equals: (shape value: expected).
c that: 'a block answer is a method, any other answer a data default'
  is: ((ErpCrmModule declaration extensions first definitions) collect: [:each | each key -> each value kind])
  equals: { 'currency' -> #data. 'label' -> #method }.
c that: 'two compilations of one class answer equal definitions'
  is: ErpCrmModule declaration extensions first definitions = ErpCrmModule declaration extensions first definitions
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
      from: (PBModuleDirectory modules: { Rc6RegistryFixture baseModuleClass. ErpModelStubModule. ErpLabelsModule. ErpCrmModule }))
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

"--- PBModuleDirectory modules: and image ---"
c that: 'two classes of one module name are refused, both named'
  is: (errorOf value: [PBModuleDirectory modules: { SpellTwiceAModule. SpellTwiceBModule }])
  equals: 'PBValidationError: Module ''spell.twice'' is already declared at SpellTwiceAModule; it cannot be declared again at SpellTwiceBModule (one registry module name has one declaration in a process)'.
c that: 'one extension class in two modules is refused'
  is: (errorOf value: [PBModuleDirectory modules: { SpellReservedModule. SpellTwiceInModule }])
  equals: 'PBValidationError: Module ''spell.twicein'': its extension class SpellReservedThing is the extension class of module ''spell.reserved'' too; an extension class belongs to one module, once'.
c that: 'a module class given twice is refused'
  is: (errorOf value: [PBModuleDirectory modules: { ErpCrmModule. ErpCrmModule }])
  equals: 'PBValidationError: The module class ErpCrmModule is given twice'.
c that: 'something that is not a module class is refused'
  is: (errorOf value: [PBModuleDirectory modules: { ErpCrmModule. ErpCrmOpportunity }])
  equals: 'PBValidationError: A module directory is built from PBModule subclasses, not ErpCrmOpportunity'.
c that: 'the classes given, by module name'
  is: (PBModuleDirectory modules: { ErpCrmModule. ErpLabelsModule }) names equals: #('erp_crm' 'erp_labels').
c that: 'the source of a compiled declaration is its module class'
  is: ((PBModuleDirectory modules: { ErpCrmModule }) declarationNamed: 'erp_crm') source equals: 'ErpCrmModule'.
c that: 'the image''s directory refuses two classes of one module name, both named'
  is: (errorOf value: [PBModuleDirectory image])
  equals: 'PBValidationError: Module ''spell.twice'' is already declared at SpellTwiceAModule; it cannot be declared again at SpellTwiceBModule (one registry module name has one declaration in a process)'.

"--- PBObjectSpace storage:modules: restricts a space to the classes given ---"
tmp := FileSystem temp / ('pbst-module-spelling-' , Smalltalk pid printString).
tmp deleteAll.
tmp ensureCreateDirectory.
space := PBObjectSpace storage: (PBFileStorage path: tmp pathString)
  modules: { Rc6RegistryFixture baseModuleClass. ErpModelStubModule. ErpLabelsModule }.
c that: 'storage:modules: restricts the space''s directory to the classes given'
  is: space moduleDirectory names equals: #('base' 'erp_labels' 'erp_model').
c that: 'the space''s directory is built once' is: space moduleDirectory == space moduleDirectory equals: true.
c that: 'a module the classes do not give is not in the space''s directory'
  is: (space moduleDirectory declarationNamed: 'erp_crm') equals: nil.
space close.
c that: 'storage:modules: refuses a class that is not a module class'
  is: (errorOf value: [PBObjectSpace storage: (PBFileStorage path: tmp pathString) modules: { Object }])
  equals: 'PBValidationError: A module directory is built from PBModule subclasses, not Object'.
c that: 'storage:modules: refuses a collection that is not an Array'
  is: (errorOf value: [PBObjectSpace storage: (PBFileStorage path: tmp pathString) modules: ErpCrmModule])
  equals: 'PBValidationError: A module directory is built from an Array of PBModule subclasses, not ErpCrmModule'.
c that: 'storage: over this image is refused: its directory has two classes of one module name'
  is: (errorOf value: [spaced := PBObjectSpace storage: (PBFileStorage path: tmp pathString)])
  equals: 'PBValidationError: Module ''spell.twice'' is already declared at SpellTwiceAModule; it cannot be declared again at SpellTwiceBModule (one registry module name has one declaration in a process)'.
tmp deleteAll.

c report displayNl.
