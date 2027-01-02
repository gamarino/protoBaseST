"-- modreg.st: module declarations and the registry built from them --

proto_db v2.0.0rc6 registry.py (spec sections 6 and 7), the read side: the declarations of registry
modules as plain data, and the immutable registry a module list builds from them. The Smalltalk
spelling of modules (module and extension classes, extensions.st, plan phase 2 Task 9) compiles to
these declarations (PBModule class >> declaration); tests and the resolution vectors also build them
by hand.

  PBCall                   a message sent to a definition: selector, arguments
  PBDefinition             one definition of an extension: data: aValue (the canonical form; an
                           atom at any depth refused), method: aBlock (a block of two arguments,
                           the receiver and a PBCall, or a PBExtensionMethod), descriptor: a
                           descriptor of S1-D (declarations.st) or intent: a PBIntent (a method,
                           as Python's intent is a function); kind #data, #method or
                           #descriptor, value
  PBExtensionDeclaration   registryName:parents:definitions:qualname:[semantic:] one extension as
                           declared: the registry name it extends, the registry-name parents it
                           adds, its definitions (an Array of name -> PBDefinition, in declaration
                           order) and its semantic declarations (a Dictionary: the entity fields,
                           kind, supertypes and constraints of S1-D; empty for none)
  PBModuleDeclaration      name:depends:extensions:dataDirectory:source: one registry module
                           (registry.py module(), ModuleHandle): its name, the modules it depends
                           on, its extensions in declaration order, the directory its data files
                           live in (nil for none) and where it is declared (a text, for messages)
  PBModuleDirectory        withAll: the declarations a registry is built from, one per name
                           (modules: and image, from module classes: extensions.st)
  PBRegistry               build: aList from: aDirectory, and installPlanFor:over:from:
  PBChainLink              one extension placed in a registry (registry.py Extension)

The checks of a declaration keep proto_db's texts. PBModuleDeclaration checks its name and depends
(registry.py:301-303) and every extension it is given (registry.py:438-448, the registry name and
parents; :484-492, each definition name: a name starting with _ and a DBObject API name, the
names atom_pointer context has_defined_attr oid parents with_ with_parents, are refused). Those
texts name the module, so the extension's checks run when its module is declared, not when the
PBExtensionDeclaration is built (Python checks them in ModuleHandle.extends, which also knows the
module). Four refusals have no Python text, since Python cannot express the input: a definition
name that is not a non-empty String, a definition name given twice in one extension, a definition
that is not a PBDefinition, and one PBExtensionDeclaration given twice (in one module, or in two
modules of one PBModuleDirectory: an extension belongs to one module). Names and depends are
Arrays or OrderedCollections (Python's tuples and lists); the module list is an Array (a tuple).
PBDefinition data: refuses an atom with the text of registry.py:533-535 without its 'Module ...,
extension of ...: definition ...: ' prefix; data:module:registryName:definition: checks the
definition name first and then adds the prefix to a refusal of the value, as registry.py
_check_definition_name and _definition do. With plain data: the value is refused before any name is
known, so a definition wrong in both its name and its value reports the value.

PBRegistry build: aList from: aDirectory (Registry.build, registry.py:664-715) checks the list
(:718-729: an Array of non-empty Strings, each once, starting with base when not empty), finds every
listed module in aDirectory, the first missing one in list order refused with PBNotSupportedError
'Module <name> has no Smalltalk version in this image: no PBModule subclass declares it (load its
file with Import from:)' (decision P2-3; Python's 'Module <name> cannot be imported from ...'),
followed, for a directory of module classes, by each class whose moduleName signals (it may be the
module's class), then refuses base with dependencies and a dependency the list lacks, in list order. The load order
(R253-R255, :805-821) is base first, then repeatedly the smallest name by code point whose
dependencies are placed: the list's order plays no part, so two orders of one set build equal
registries (=, R257). A dependency cycle is 'Module dependency cycle: a -> b -> a'. Chains are newest
first (the module loaded last first, within a module the extension declared last first), positions
from 0; the parents of a registry name are the union of its extensions' parents in load order, each
once, then base last when the registry has base (R204); a registry-name parent cycle is
'Registry-name parent cycle: ...'. No registry is cached and no failure is remembered (spec 4: no
mutable process-wide state): every build builds again.

PBRegistry installPlanFor: aName over: aList from: aDirectory (install_plan, registry.py:1190-1239)
answers { additions. introduced }: additions the Array of name -> depends of the modules to add,
dependencies first (a depth-first walk in depends order, base first when aList lacks it), and
introduced the registry names the walked modules' extensions declare, each once.

Every walk (the load order, the cycle search, the assembly and the install plan) is iterative."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/codec'.
Import from: 'protobase/records'.

"=== PBCall ======================================================================"

Object subclass: #PBCall instanceVariableNames: 'selector arguments'.

"A message sent to a method definition: aSymbol with the arguments anArray (copied)."
PBCall class >> selector: aSymbol arguments: anArray
  ^ self basicNew _setSelector: aSymbol arguments: (Array withAll: anArray).

PBCall >> _setSelector: aSymbol arguments: anArray
  "Runs once, on a fresh instance."
  arguments isNil ifFalse: [^ PBUserError signal: 'PBCall is immutable'].
  selector := aSymbol.
  arguments := anArray.
  ^ self.

PBCall >> selector
  ^ selector.

"The arguments, a fresh Array."
PBCall >> arguments
  ^ arguments copy.

"=== PBDefinition ================================================================"

"A definition is a protoST value (values phases 1-3, Task 13c fix round 3, decision V-35): its kind and value are
 fixed at birth, since every registry over its module shares it; the generated constructor _kind:_value: is an engine
 selector, the class-side data:, method:, descriptor: and intent: check what they are given."
Object valueSubclass: #PBDefinition instanceVariableNames: '_kind _value'.

"A data default: the canonical form of aValue (PBCodec canonical:), which may hold no atom at any
 depth (registry.py:533-535: a default is shared by every object that inherits it)."
PBDefinition class >> data: aValue
  | canonical found |
  canonical := PBCodec canonical: aValue.
  found := self _atomIn: canonical.
  found isNil ifFalse: [
    ^ PBValidationError signal: 'a data default may not hold an atom (found ' , (self _pyTypeNameOfAtom: found)
      , '); a default is shared by every object that inherits it'].
  ^ self _kind: #data _value: canonical.

"As data:, after the definition name aName is checked (registry.py _check_definition_name, which
 runs before the value is looked at); a PBValidationError of data:'s own (canonical:'s, or the atom
 refusal) signalled again with the definition named in front, as registry.py _definition does:
 'Module <m>, extension of <r>: definition <name>: ...'."
PBDefinition class >> data: aValue module: aModuleName registryName: aRegistryName definition: aName
  PBExtensionDeclaration _checkDefinitionName: aName
    where: (PBModuleDeclaration _where: aModuleName registryName: aRegistryName).
  ^ [self data: aValue] on: PBValidationError do: [:e |
    e class == PBValidationError ifFalse: [e pass].
    PBValidationError signal: (PBModuleDeclaration _where: aModuleName registryName: aRegistryName)
      , ': definition ' , (PBCodec _pyRepr: aName) , ': ' , e messageText].

"A method: aBlock, a block of two arguments (the receiver and a PBCall), the PBExtensionMethod the
 module spelling compiles a class-side method to (extensions.st) or a PBIntent (declarations.st), which
 answer value:value: as such a block does."
PBDefinition class >> method: aBlock
  ((aBlock isClassObject not and: [((aBlock isKindOf: BlockClosure) or: [aBlock isKindOf: PBExtensionMethod])
      or: [aBlock isKindOf: PBIntent]])
    and: [aBlock numArgs = 2]) ifFalse: [
    ^ PBValidationError signal: 'A method definition is a block of two arguments (the receiver and a PBCall), not '
      , aBlock printString].
  ^ self _kind: #method _value: aBlock.

"A descriptor of S1-D (declarations.st: PBFieldDescriptor, PBComputedDescriptor, ...): kind #descriptor,
 resolved by PBResolution through its valueFor: (registry.py DESCRIPTOR)."
PBDefinition class >> descriptor: aDescriptor
  (aDescriptor isClassObject not and: [aDescriptor isKindOf: PBDescriptor]) ifFalse: [
    ^ PBValidationError signal: 'A descriptor definition is a PBDescriptor (PBFieldDescriptor, ...), not '
      , aDescriptor printString].
  ^ self _kind: #descriptor _value: aDescriptor.

"An intent (a PBIntent): a method definition, as Python's intent is a function (registry.py METHOD), which a
 view refuses to run (declarations.st)."
PBDefinition class >> intent: anIntent
  (anIntent isClassObject not and: [anIntent isKindOf: PBIntent]) ifFalse: [
    ^ PBValidationError signal: 'An intent definition is a PBIntent, not ' , anIntent printString].
  ^ self method: anIntent.

"The first atom in the canonical value aValue (itself, or inside its lists, tuples and maps, keys
 included, at any depth), or nil; iterative (registry.py _atom_in)."
PBDefinition class >> _atomIn: aValue
  | stack |
  stack := OrderedCollection with: aValue.
  [stack isEmpty] whileFalse: [
    | item |
    item := stack removeLast.
    (item isClassObject not and: [(item isKindOf: PBAtom) or: [item isKindOf: PBUnresolvedRef]]) ifTrue: [^ item].
    (item isClassObject not and: [item isKindOf: _PBSequence]) ifTrue: [stack addAll: item asArray].
    (item isClassObject not and: [item isKindOf: PBFrozenDict]) ifTrue: [
      item keysAndValuesDo: [:k :v | stack add: k; add: v]]].
  ^ nil.

"Python's type(atom).__name__: 'Opaque[<type name>]' for an opaque atom (core/atom.py:1465), else
 the last segment of the atom's type name ('DBObject' for a PBObject), which names the application's
 class only when its type name ends with it (docs/deviations.md)."
PBDefinition class >> _pyTypeNameOfAtom: anAtom
  | name |
  (anAtom isKindOf: PBOpaqueAtom) ifTrue: [^ 'Opaque[' , anAtom typeName , ']'].
  name := (anAtom isKindOf: PBAtom) ifTrue: [anAtom class typeName] ifFalse: [anAtom class name asString].
  ^ (name subStrings: '.') last.

"#data, #method or #descriptor."
PBDefinition >> kind
  ^ _kind.

"The canonical default (#data), the block (#method) or the descriptor (#descriptor)."
PBDefinition >> value
  ^ _value.

PBDefinition >> isMethod
  ^ _kind == #method.

"Whether it is an intent (a method whose value is a PBIntent)."
PBDefinition >> isIntent
  ^ _kind == #method and: [_value isClassObject not and: [_value isKindOf: PBIntent]].

"Whether it makes a semantic declaration (compose.py _semantic_extension): a descriptor or an intent."
PBDefinition >> isSemantic
  ^ _kind == #descriptor or: [self isIntent].

PBDefinition >> = other
  ^ (other isKindOf: PBDefinition) and: [_kind == other kind and: [_value = other value]].

PBDefinition >> hash
  ^ _kind hash.

PBDefinition >> printOn: aStream
  aStream nextPutAll: 'PBDefinition('; print: _kind.
  _kind == #data ifTrue: [aStream nextPutAll: ' '; print: _value].
  aStream nextPut: $).

"=== PBExtensionDeclaration ======================================================"

Object subclass: #PBExtensionDeclaration instanceVariableNames: 'registryName parents definitions qualname semantic'.

"One extension as declared: aString extended with the registry-name parents anArray and the
 definitions anArrayOfAssociations (name -> PBDefinition, in declaration order); aQualname names
 its declaration in messages. Checked when its module is declared (PBModuleDeclaration)."
PBExtensionDeclaration class >> registryName: aString parents: anArray definitions: anArrayOfAssociations qualname: aQualname
  ^ self registryName: aString parents: anArray definitions: anArrayOfAssociations qualname: aQualname
    semantic: PBItemMap new.

"As registryName:parents:definitions:qualname:, with the semantic declarations aDictionary (the entity fields,
 kind, supertypes and constraints the compiler of S1-D gives it; registry.py _Declared.semantic)."
PBExtensionDeclaration class >> registryName: aString parents: anArray definitions: anArrayOfAssociations qualname: aQualname semantic: aDictionary
  | defs |
  defs := (anArrayOfAssociations isKindOf: Array)
    ifTrue: [anArrayOfAssociations collect: [:each |
      (each isKindOf: Association) ifTrue: [each key -> each value] ifFalse: [each]]]
    ifFalse: [anArrayOfAssociations].
  ^ self basicNew _setRegistryName: aString
    parents: (((anArray isKindOf: Array) or: [anArray isKindOf: OrderedCollection])
      ifTrue: [Array withAll: anArray] ifFalse: [anArray])
    definitions: defs qualname: aQualname semantic: (PBCatalogItems copy: aDictionary).

PBExtensionDeclaration >> _setRegistryName: aString parents: anArray definitions: anArrayOfAssociations qualname: aQualname semantic: aDictionary
  "Runs once, on a fresh instance."
  definitions isNil ifFalse: [^ PBUserError signal: 'PBExtensionDeclaration is immutable'].
  registryName := aString.
  parents := anArray.
  definitions := anArrayOfAssociations.
  qualname := aQualname.
  semantic := aDictionary.
  ^ self.

PBExtensionDeclaration >> registryName
  ^ registryName.

"The registry-name parents, a fresh Array."
PBExtensionDeclaration >> parents
  ^ parents copy.

"The definitions, a fresh Array of fresh name -> PBDefinition Associations."
PBExtensionDeclaration >> definitions
  ^ definitions collect: [:each | each key -> each value].

PBExtensionDeclaration >> qualname
  ^ qualname.

"The semantic declarations, a fresh deep copy (PBCatalogItems copy:; empty for none)."
PBExtensionDeclaration >> semantic
  ^ PBCatalogItems copy: semantic.

"The checks of registry.py _checked_target (:438-448) and _check_definition_name (:484-492), for
 the module aModuleName; answers self."
PBExtensionDeclaration >> _checkFor: aModuleName
  | where seen |
  PBModuleDeclaration _checkName: registryName
    what: 'The registry name of an extension in module ' , (PBCodec _pyRepr: aModuleName).
  PBModuleDeclaration _checkNames: parents
    what: 'The parents of ' , (PBCodec _pyRepr: registryName) , ' in module ' , (PBCodec _pyRepr: aModuleName)
    exclude: registryName itself: (PBCodec _pyRepr: registryName) , ' cannot be its own parent'.
  (registryName = PBRegistry base and: [parents notEmpty]) ifTrue: [
    ^ PBValidationError signal: 'Module ' , (PBCodec _pyRepr: aModuleName) , ': an extension of '
      , (PBCodec _pyRepr: PBRegistry base) , ' may not declare parents (' , (PBCodec _pyRepr: parents) , '): '
      , (PBCodec _pyRepr: PBRegistry base) , ' is the implicit last parent of every other registry name'].
  where := PBModuleDeclaration _where: aModuleName registryName: registryName.
  (definitions isKindOf: Array) ifFalse: [
    ^ PBValidationError signal: where , ': the definitions must be an Array of name -> PBDefinition, not '
      , (PBModuleDeclaration _pyTypeName: definitions)].
  (semantic isClassObject not and: [semantic isKindOf: Dictionary]) ifFalse: [
    ^ PBValidationError signal: where , ': the semantic declarations must be a Dictionary, not '
      , (PBModuleDeclaration _pyTypeName: semantic)].
  seen := Set new.
  definitions do: [:each |
    | name here |
    (each isKindOf: Association) ifFalse: [
      ^ PBValidationError signal: where , ': a definition is a name -> PBDefinition Association, not '
        , each printString].
    name := each key.
    here := PBExtensionDeclaration _checkDefinitionName: name where: where.
    (seen includes: name) ifTrue: [
      ^ PBValidationError signal: here , ': the name is defined more than once'].
    seen add: name.
    (each value isKindOf: PBDefinition) ifFalse: [
      ^ PBValidationError signal: here , ': a definition is a PBDefinition (data: or method:), not '
        , each value printString]].
  ^ self.

"registry.py _check_definition_name: '<where>: definition <name>' for aName, or PBValidationError
 for a name that is not a non-empty String, starts with _ or is a DBObject API name."
PBExtensionDeclaration class >> _checkDefinitionName: aName where: aWhere
  | here |
  PBModuleDeclaration _checkName: aName what: aWhere , ': a definition name'.
  here := aWhere , ': definition ' , (PBCodec _pyRepr: aName).
  aName first = $_ ifTrue: [
    ^ PBValidationError signal: here , ': a name starting with ''_'' is not a definition'].
  (PBRegistry apiNames includes: aName) ifTrue: [
    ^ PBValidationError signal: here , ': the name is part of the DBObject API'].
  ^ here.

"=== PBModuleDeclaration ========================================================="

Object subclass: #PBModuleDeclaration instanceVariableNames: 'name depends extensions dataDirectory source'.

"The registry module aString, which depends on the modules anArray, with the extensions
 anArrayOfExtensions (PBExtensionDeclarations, in declaration order), its data files in
 aDirectoryOrNil, declared at aSource (a text for messages: a file, a class name). The name and
 depends are checked (registry.py:301-303), then every extension (PBExtensionDeclaration)."
PBModuleDeclaration class >> name: aString depends: anArray extensions: anArrayOfExtensions dataDirectory: aDirectoryOrNil source: aSource
  | deps exts |
  self _checkName: aString what: 'A module name'.
  deps := self _checkNames: anArray what: 'The dependencies of module ' , (PBCodec _pyRepr: aString)
    exclude: aString itself: 'Module ' , (PBCodec _pyRepr: aString) , ' cannot depend on itself'.
  (anArrayOfExtensions isKindOf: Array) ifFalse: [
    ^ PBValidationError signal: 'The extensions of module ' , (PBCodec _pyRepr: aString)
      , ' must be an Array of PBExtensionDeclaration, not ' , (self _pyTypeName: anArrayOfExtensions)].
  exts := Array withAll: anArrayOfExtensions.
  exts doWithIndex: [:each :i |
    (each isKindOf: PBExtensionDeclaration) ifFalse: [
      ^ PBValidationError signal: 'The extensions of module ' , (PBCodec _pyRepr: aString)
        , ' must be PBExtensionDeclarations, not ' , each printString].
    ((exts copyFrom: 1 to: i - 1) anySatisfy: [:earlier | earlier == each]) ifTrue: [
      ^ PBValidationError signal: 'Module ' , (PBCodec _pyRepr: aString) , ': its extension of '
        , (PBCodec _pyRepr: each registryName)
        , ' is given twice; a PBExtensionDeclaration belongs to one module, once'].
    each _checkFor: aString].
  ^ self basicNew _setName: aString depends: deps extensions: exts dataDirectory: aDirectoryOrNil source: aSource.

"registry.py _check_name: aName, a non-empty String (not a Symbol), or PBValidationError
 '<what> must be a non-empty str, not <repr>'."
PBModuleDeclaration class >> _checkName: aName what: aWhat
  ((aName isClassObject not and: [aName isString and: [aName isSymbol not]]) and: [aName notEmpty]) ifFalse: [
    ^ PBValidationError signal: aWhat , ' must be a non-empty str, not ' , (PBCodec _pyRepr: aName)].
  ^ aName.

"registry.py _check_names: aNames, an Array or an OrderedCollection (Python's tuple or list) of
 names, each once, as a fresh Array; anExcluded
 among them is PBValidationError anItselfText."
PBModuleDeclaration class >> _checkNames: aNames what: aWhat exclude: anExcluded itself: anItselfText
  | seen |
  (aNames isClassObject not and: [(aNames isKindOf: Array) or: [aNames isKindOf: OrderedCollection]]) ifFalse: [
    ^ PBValidationError signal: aWhat , ' must be a tuple of names, not ' , (self _pyTypeName: aNames)].
  seen := Set new.
  aNames do: [:each |
    self _checkName: each what: 'Each of ' , aWhat.
    (seen includes: each) ifTrue: [
      ^ PBValidationError signal: aWhat , ': ' , (PBCodec _pyRepr: each) , ' appears more than once'].
    seen add: each].
  (anExcluded notNil and: [seen includes: anExcluded]) ifTrue: [^ PBValidationError signal: anItselfText].
  ^ Array withAll: aNames.

"'Module <m>, extension of <r>' (registry.py's where of a definition)."
PBModuleDeclaration class >> _where: aModuleName registryName: aRegistryName
  ^ 'Module ' , (PBCodec _pyRepr: aModuleName) , ', extension of ' , (PBCodec _pyRepr: aRegistryName).

"Python's type(aValue).__name__ for the values a declaration may be given by mistake."
PBModuleDeclaration class >> _pyTypeName: aValue
  aValue isNil ifTrue: [^ 'NoneType'].
  aValue isClassObject ifTrue: [^ 'type'].
  (aValue == true or: [aValue == false]) ifTrue: [^ 'bool'].
  (aValue isString and: [aValue isSymbol not]) ifTrue: [^ 'str'].
  aValue isInteger ifTrue: [^ 'int'].
  ^ aValue class name asString.

PBModuleDeclaration >> _setName: aString depends: anArray extensions: anArrayOfExtensions dataDirectory: aDirectoryOrNil source: aSource
  "Runs once, on a fresh instance."
  name isNil ifFalse: [^ PBUserError signal: 'PBModuleDeclaration is immutable'].
  name := aString.
  depends := anArray.
  extensions := anArrayOfExtensions.
  dataDirectory := aDirectoryOrNil.
  source := aSource.
  ^ self.

PBModuleDeclaration >> name
  ^ name.

"The modules it depends on, a fresh Array."
PBModuleDeclaration >> depends
  ^ depends copy.

"Its extensions in declaration order, a fresh Array."
PBModuleDeclaration >> extensions
  ^ extensions copy.

PBModuleDeclaration >> dataDirectory
  ^ dataDirectory.

PBModuleDeclaration >> source
  ^ source.

PBModuleDeclaration >> printOn: aStream
  aStream nextPutAll: 'PBModuleDeclaration('; nextPutAll: (PBCodec _pyRepr: name); nextPut: $).

"=== PBModuleDirectory ==========================================================="

Object subclass: #PBModuleDirectory instanceVariableNames: 'declarations'.

"The declarations anArray (PBModuleDeclarations), one per module name: a second declaration of a
 name is PBValidationError with registry.py module()'s text, naming both sources (decision P2-8).
 One PBExtensionDeclaration in two modules is PBValidationError: an extension belongs to one module,
 and the registry places each declaration once."
PBModuleDirectory class >> withAll: anArray
  | byName owners |
  byName := Dictionary new.
  "{ extension. its module's name } for every extension met so far; extensions compare by identity."
  owners := OrderedCollection new.
  anArray do: [:each |
    | earlier |
    (each isKindOf: PBModuleDeclaration) ifFalse: [
      ^ PBValidationError signal: 'A module directory holds PBModuleDeclarations, not ' , each printString].
    earlier := byName at: each name ifAbsent: [nil].
    earlier isNil ifFalse: [
      ^ PBValidationError signal: 'Module ' , (PBCodec _pyRepr: each name) , ' is already declared at '
        , earlier source asString , '; it cannot be declared again at ' , each source asString
        , ' (one registry module name has one declaration in a process)'].
    byName at: each name put: each.
    each extensions do: [:extension |
      | owner |
      owner := owners detect: [:pair | pair first == extension] ifNone: [nil].
      owner isNil ifFalse: [
        ^ PBValidationError signal: 'Module ' , (PBCodec _pyRepr: each name) , ': its extension of '
          , (PBCodec _pyRepr: extension registryName) , ' is the PBExtensionDeclaration of module '
          , (PBCodec _pyRepr: owner last) , ' too; a PBExtensionDeclaration belongs to one module, once']].
    each extensions do: [:extension | owners addLast: { extension. each name }]].
  ^ self basicNew _setDeclarations: byName.

PBModuleDirectory >> _setDeclarations: aDictionary
  "Runs once, on a fresh instance."
  declarations isNil ifFalse: [^ PBUserError signal: 'PBModuleDirectory is immutable'].
  declarations := aDictionary.
  ^ self.

"The declaration of the module aName, or nil."
PBModuleDirectory >> declarationNamed: aName
  ^ declarations at: aName ifAbsent: [nil].

"What the refusal of the module aName, which the directory does not declare, adds to its text: nothing here
 (PBModuleClassDirectory names the module classes it could not ask)."
PBModuleDirectory >> missingNoteFor: aName
  ^ ''.

"The declared module names, sorted by code point."
PBModuleDirectory >> names
  ^ PBRegistry _sortByCodePoint: declarations keys asArray.

"=== PBChainLink ================================================================="

"A link is a protoST value (Task 13c fix round 3, decision V-35): every session over a registry reads it. Its
 definitions are a ValueSequence of { name. PBDefinition } ValueSequences and its semantic declarations their value
 form (PBCatalogModel _valueTree:, PBValueItemMaps and ValueSequences at every depth); the readers answer fresh
 Associations and a fresh PBItemMap copy, as before. The generated constructor is an engine selector."
Object valueSubclass: #PBChainLink instanceVariableNames: '_registryName _module _position _definitions _qualname _semantic'.

"The extension of aRegistryName declared by the module aModuleName, at aPosition (0 for the newest)
 in its chain, with the definitions anArray (name -> PBDefinition)."
PBChainLink class >> registryName: aRegistryName module: aModuleName position: anInteger definitions: anArray qualname: aQualname
  ^ self registryName: aRegistryName module: aModuleName position: anInteger definitions: anArray
    qualname: aQualname semantic: PBItemMap new.

"As registryName:module:position:definitions:qualname:, with the semantic declarations aDictionary."
PBChainLink class >> registryName: aRegistryName module: aModuleName position: anInteger definitions: anArray qualname: aQualname semantic: aDictionary
  ^ self _registryName: aRegistryName _module: aModuleName _position: anInteger
    _definitions: (ValueSequence withAll: (anArray asArray collect: [:each | ValueSequence with: each key with: each value]))
    _qualname: aQualname _semantic: (PBCatalogModel _valueTree: (PBCatalogItems copy: aDictionary)).

PBChainLink >> registryName
  ^ _registryName.

"The registry module that declares it."
PBChainLink >> module
  ^ _module.

"Its index in the chain of its registry name, 0 for the newest."
PBChainLink >> position
  ^ _position.

"Its definitions in declaration order, a fresh Array of fresh name -> PBDefinition Associations."
PBChainLink >> definitions
  ^ _definitions asArray collect: [:each | (each at: 1) -> (each at: 2)].

"The PBDefinition of aName, or nil."
PBChainLink >> definitionNamed: aName
  _definitions do: [:each | (each at: 1) = aName ifTrue: [^ each at: 2]].
  ^ nil.

PBChainLink >> qualname
  ^ _qualname.

"The semantic declarations of the extension (registry.py Extension.semantic), a fresh deep copy (PBCatalogItems copy:)."
PBChainLink >> semantic
  ^ PBCatalogItems copy: _semantic.

PBChainLink >> = other
  ^ (other isKindOf: PBChainLink)
    and: [_registryName = other registryName and: [_module = other module and: [_position = other position
    and: [_qualname = other qualname and: [self definitions = other definitions and: [self semantic = other semantic]]]]]].

PBChainLink >> hash
  ^ _registryName hash bitXor: _position hash.

PBChainLink >> printOn: aStream
  aStream nextPutAll: 'PBChainLink('; nextPutAll: (PBCodec _pyRepr: _registryName); nextPutAll: ' of module ';
    nextPutAll: (PBCodec _pyRepr: _module); nextPutAll: ' at '; print: _position; nextPut: $).

"=== PBRegistry =================================================================="

"A registry is a protoST value (values phases 1-3, Task 13c fix round 3, decision V-35): one registry is shared by
 every session over a module list, so each field is a value fixed at birth: the load order, the extensions and the
 registry names ValueSequences, the chains and parents ValueMaps of ValueSequences, and of each module its
 dependencies (a ValueMap of ValueSequences) and its data directory (a ValueMap). The links are PBChainLinks, a
 value class. A reflective write signals ModificationForbidden. The generated constructor is an engine selector."
Object valueSubclass: #PBRegistry instanceVariableNames: '_key _extensions _names _chains _parents _depends _dataDirectories'.

"The registry module and registry name base (registry.py BASE)."
PBRegistry class >> base
  ^ 'base'.

"The names of the DBObject API a definition may not take (registry.py _api_names at the tag)."
PBRegistry class >> apiNames
  ^ #('atom_pointer' 'context' 'has_defined_attr' 'oid' 'parents' 'with_' 'with_parents').

"The registry of the module list anArrayOfNames, its modules found in aModuleDirectory
 (Registry.build); the list's order does not change the result (R253)."
PBRegistry class >> build: anArrayOfNames from: aModuleDirectory
  | names |
  names := self _checkList: anArrayOfNames.
  "rc6 Registry.build checks the allowed set for every listed name before it imports (base implied)."
  names do: [:each | aModuleDirectory checkAllowed: each explicit: false].
  ^ self _build: names declarations: (self declarationsOf: names in: aModuleDirectory).

"The declarations of the modules anArrayOfNames in aModuleDirectory, a Dictionary name -> declaration, asked
 for in list order (registry.py Registry.build imports the listed modules in list order): the first module
 the directory lacks is PBNotSupportedError naming it (decision P2-3); a module class the directory compiles
 to a refusal (PBModuleDirectory image, modules:) signals that refusal. The part of a build a reader wraps in
 'Database <db> lists modules this process cannot load: ' (PBSnapshot >> registryFrom:)."
PBRegistry class >> declarationsOf: anArrayOfNames in: aModuleDirectory
  | found |
  found := Dictionary new.
  anArrayOfNames do: [:each | found at: each put: (self _declarationOf: each in: aModuleDirectory)].
  ^ found.

"The registry of the checked list names from their declarations aDictionary (name -> PBModuleDeclaration):
 the dependency checks in list order, the load order, the assembly."
PBRegistry class >> _build: names declarations: aDictionary
  | found depends order |
  found := aDictionary.
  names do: [:each |
    | declaration |
    declaration := found at: each.
    (each = self base and: [declaration depends notEmpty]) ifTrue: [
      ^ PBValidationError signal: 'Module ' , (PBCodec _pyRepr: self base) , ' has no dependencies; the declaration at '
        , declaration source asString , ' declares ' , (PBCodec _pyRepr: declaration depends)].
    declaration depends do: [:dependency |
      (found includesKey: dependency) ifFalse: [
        ^ PBNotSupportedError signal: 'Module ' , (PBCodec _pyRepr: each) , ' depends on '
          , (PBCodec _pyRepr: dependency) , ', which is not installed']]].
  depends := Dictionary new.
  names do: [:each | depends at: each put: (found at: each) depends].
  order := self _loadOrder: names depends: depends.
  ^ self _assemble: order modules: found.

"(additions, introduced) for installing the module aName over the module list anArrayOfNames
 (install_plan, registry.py:1190-1239): { an Array of name -> depends, dependencies first, base
 first when the list lacks it. an Array of the registry names the walked modules declare, each
 once }. An install of base itself obeys aModuleDirectory's allowed set (review M8); every other
 module walked is checked by the directory's lookup, base implied (PBModuleDirectory >> allowing:)."
PBRegistry class >> installPlanFor: aName over: anArrayOfNames from: aModuleDirectory
  | present found order state path stack roots additions introduced |
  PBModuleDeclaration _checkName: aName what: 'A module name'.
  aName = self base ifTrue: [aModuleDirectory checkAllowed: aName explicit: true].
  present := Set withAll: anArrayOfNames.
  found := Dictionary new.
  order := OrderedCollection new.
  state := Dictionary new.
  path := OrderedCollection new.
  "A frame is { the depends of the module entered. the index of the next one }."
  stack := OrderedCollection new.
  roots := ((present includes: self base) or: [aName = self base])
    ifTrue: [OrderedCollection with: aName]
    ifFalse: [OrderedCollection with: self base with: aName].
  [stack notEmpty or: [roots notEmpty]] whileTrue: [
    stack isEmpty
      ifTrue: [
        | root |
        root := roots removeFirst.
        (state includesKey: root) ifFalse: [
          found at: root put: (self _declarationOf: root in: aModuleDirectory).
          state at: root put: 1.
          path addLast: root.
          stack addLast: { (found at: root) depends. 0 }]]
      ifFalse: [
        | frame child |
        frame := stack last.
        child := nil.
        [child isNil and: [(frame at: 2) < (frame at: 1) size]] whileTrue: [
          | candidate |
          frame at: 2 put: (frame at: 2) + 1.
          candidate := (frame at: 1) at: (frame at: 2).
          (state at: candidate ifAbsent: [0]) = 2 ifFalse: [child := candidate]].
        child isNil
          ifTrue: [
            | done |
            done := path removeLast.
            stack removeLast.
            state at: done put: 2.
            order addLast: done]
          ifFalse: [
            (state at: child ifAbsent: [0]) = 1 ifTrue: [
              ^ PBValidationError signal: 'Module dependency cycle: '
                , (self _arrow: ((path copyFrom: (path indexOf: child) to: path size) asArray , { child }))].
            found at: child put: (self _declarationOf: child in: aModuleDirectory).
            state at: child put: 1.
            path addLast: child.
            stack addLast: { (found at: child) depends. 0 }]]].
  additions := (order reject: [:each | present includes: each]) collect: [:each | each -> (found at: each) depends].
  introduced := OrderedCollection new.
  order do: [:each |
    (found at: each) extensions do: [:extension |
      (introduced includes: extension registryName) ifFalse: [introduced addLast: extension registryName]]].
  ^ { additions asArray. introduced asArray }.

"registry.py _check_list: anArray, an Array of names, each once, starting with base when not
 empty; a fresh Array."
PBRegistry class >> _checkList: anArray
  | names |
  (anArray isClassObject not and: [anArray isKindOf: Array]) ifFalse: [
    ^ PBValidationError signal: 'module_names must be a tuple of module names, not '
      , (PBModuleDeclaration _pyTypeName: anArray)].
  names := PBModuleDeclaration _checkNames: anArray what: 'The module list' exclude: nil itself: nil.
  (names notEmpty and: [names first ~= self base]) ifTrue: [
    ^ PBValidationError signal: 'The module list ' , (PBCodec _pyRepr: names) , ' must start with the module '
      , (PBCodec _pyRepr: self base) , ' (it is installed first in every database that installs a module)'].
  ^ names.

"The declaration of the module aName in aModuleDirectory; PBNotSupportedError naming it when the
 directory has none (decision P2-3), followed by what the directory adds (missingNoteFor:)."
PBRegistry class >> _declarationOf: aName in: aModuleDirectory
  | found |
  found := aModuleDirectory declarationNamed: aName.
  found isNil ifTrue: [
    ^ PBNotSupportedError signal: 'Module ' , (PBCodec _pyRepr: aName)
      , ' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)'
      , (aModuleDirectory missingNoteFor: aName)].
  ^ found.

"aNames in load order (R253-R255, registry.py _load_order): base first when listed, then
 repeatedly the smallest name by code point whose dependencies (aDictionary) are all placed."
PBRegistry class >> _loadOrder: aNames depends: aDictionary
  | order placed pending |
  order := OrderedCollection new.
  (aNames includes: self base) ifTrue: [order addLast: self base].
  placed := Set withAll: order.
  pending := OrderedCollection withAll: (self _sortByCodePoint: (aNames reject: [:each | each = self base])).
  [pending isEmpty] whileFalse: [
    | ready |
    ready := pending detect: [:each | (aDictionary at: each) allSatisfy: [:d | placed includes: d]] ifNone: [nil].
    ready isNil ifTrue: [
      ^ PBValidationError signal: 'Module dependency cycle: '
        , (self _arrow: (self _cycle: pending asArray edges: aDictionary))].
    pending remove: ready.
    placed add: ready.
    order addLast: ready].
  ^ order asArray.

"A cycle of anEdges (a Dictionary node -> Array of nodes) among aNodes, as { a. b. ... a }, or nil;
 an iterative depth-first walk, nodes in the order given; edges leaving aNodes are ignored
 (registry.py _cycle)."
PBRegistry class >> _cycle: aNodes edges: anEdges
  | inside state |
  inside := Set withAll: aNodes.
  state := Dictionary new.
  aNodes do: [:root |
    (state includesKey: root) ifFalse: [
      | path stack |
      path := OrderedCollection with: root.
      stack := OrderedCollection with: { anEdges at: root ifAbsent: [#()]. 0 }.
      state at: root put: 1.
      [stack isEmpty] whileFalse: [
        | frame child |
        frame := stack last.
        child := nil.
        [child isNil and: [(frame at: 2) < (frame at: 1) size]] whileTrue: [
          | candidate |
          frame at: 2 put: (frame at: 2) + 1.
          candidate := (frame at: 1) at: (frame at: 2).
          ((inside includes: candidate) and: [(state at: candidate ifAbsent: [0]) ~= 2]) ifTrue: [child := candidate]].
        child isNil
          ifTrue: [
            state at: path removeLast put: 2.
            stack removeLast]
          ifFalse: [
            (state at: child ifAbsent: [0]) = 1 ifTrue: [
              ^ (path copyFrom: (path indexOf: child) to: path size) asArray , { child }].
            state at: child put: 1.
            path addLast: child.
            stack addLast: { anEdges at: child ifAbsent: [#()]. 0 }]]]].
  ^ nil.

"The registry of the modules aDictionary (name -> PBModuleDeclaration) in the load order anOrder
 (registry.py _assemble)."
PBRegistry class >> _assemble: anOrder modules: aDictionary
  | byName names chains parents extensions placed cycle |
  byName := Dictionary new.
  names := OrderedCollection new.
  anOrder do: [:moduleName |
    (aDictionary at: moduleName) extensions do: [:item |
      (byName includesKey: item registryName) ifFalse: [
        names addLast: item registryName.
        byName at: item registryName put: OrderedCollection new].
      (byName at: item registryName) addLast: moduleName -> item]].
  chains := Dictionary new.
  parents := Dictionary new.
  "Keyed by the declaration itself: PBExtensionDeclaration compares by identity."
  placed := Dictionary new.
  names do: [:registryName |
    | items chain union |
    items := byName at: registryName.
    chain := (1 to: items size) asArray collect: [:i |
      | pair link |
      pair := items at: items size + 1 - i.
      link := PBChainLink registryName: registryName module: pair key position: i - 1
        definitions: pair value definitions qualname: pair value qualname semantic: pair value semantic.
      placed at: pair value put: link.
      link].
    chains at: registryName put: chain.
    union := OrderedCollection new.
    items do: [:pair |
      pair value parents do: [:p | (union includes: p) ifFalse: [union addLast: p]]].
    ((anOrder includes: self base) and: [registryName ~= self base]) ifTrue: [
      union remove: self base ifAbsent: [nil].
      union addLast: self base].
    parents at: registryName put: union asArray].
  extensions := OrderedCollection new.
  anOrder do: [:moduleName |
    (aDictionary at: moduleName) extensions do: [:item | extensions addLast: (placed at: item)]].
  cycle := self _cycle: names asArray edges: parents.
  cycle isNil ifFalse: [^ PBValidationError signal: 'Registry-name parent cycle: ' , (self _arrow: cycle)].
  ^ self _key: (ValueSequence withAll: anOrder asArray) _extensions: (ValueSequence withAll: extensions asArray)
    _names: (ValueSequence withAll: names asArray)
    _chains: (self _valueMap: chains) _parents: (self _valueMap: parents)
    _depends: (self _valueMap: (self _modules: aDictionary collect: [:m | m depends]))
    _dataDirectories: (self _modules: aDictionary collect: [:m | m dataDirectory]) asValueMap.

"aDictionary (name -> a list) as a ValueMap of ValueSequences."
PBRegistry class >> _valueMap: aDictionary
  | out |
  out := Dictionary new.
  aDictionary keysAndValuesDo: [:k :v | out at: k put: (ValueSequence withAll: v asArray)].
  ^ out asValueMap.

"A Dictionary of the module name -> aBlock's answer to its declaration, for every module of aDictionary."
PBRegistry class >> _modules: aDictionary collect: aBlock
  | out |
  out := Dictionary new.
  aDictionary keysAndValuesDo: [:k :v | out at: k put: (aBlock value: v)].
  ^ out.

"'a -> b -> a'."
PBRegistry class >> _arrow: anArray
  | out |
  out := WriteStream on: String new.
  anArray doWithIndex: [:each :i |
    i > 1 ifTrue: [out nextPutAll: ' -> '].
    out nextPutAll: each].
  ^ out contents.

"anArray's Strings sorted by code point (Python's sorted of str), a fresh Array."
PBRegistry class >> _sortByCodePoint: anArray
  ^ (Array withAll: anArray) sort: [:a :b | self _codePoints: a notAfter: b].

"Whether aString sorts before or equal to anotherString by code point (Python's str order, no locale)."
PBRegistry class >> _codePoints: aString notAfter: anotherString
  1 to: (aString size min: anotherString size) do: [:i | | x y |
    x := (aString at: i) asInteger.
    y := (anotherString at: i) asInteger.
    x = y ifFalse: [^ x < y]].
  ^ aString size <= anotherString size.

"The module names in load order, a fresh Array."
PBRegistry >> key
  ^ _key asArray.

"Every extension (PBChainLink) in load order: by module, then by declaration; a fresh Array."
PBRegistry >> extensions
  ^ _extensions asArray.

"The extensions of aName, newest first (a fresh Array; empty for a name no module extends)."
PBRegistry >> chainOf: aName
  ^ (_chains at: aName ifAbsent: [#()]) asArray.

"The registry-name parents of aName: the union of its extensions' parents in load order, each
 once, then base (R204); a name no module extends has base alone, or nothing in a registry without
 base, and base has none (Registry.parents_of)."
PBRegistry >> parentsOf: aName
  ^ (_parents at: aName ifAbsent: [
    ((_key includes: PBRegistry base) and: [aName ~= PBRegistry base]) ifTrue: [{ PBRegistry base }] ifFalse: [#()]]) asArray.

"The names of anArray (in the order given, each once) that no module of this registry extends."
PBRegistry >> unknownNames: anArray
  | out |
  out := OrderedCollection new.
  anArray do: [:each |
    ((_chains includesKey: each) or: [out includes: each]) ifFalse: [out addLast: each]].
  ^ out asArray.

"The definition names of this registry (in load order, each once) that aClass understands as a unary
 selector or as a selector of one keyword (name:): the members of aClass that would hide a definition
 (resolution.py:522-546). PBRegistry >> shadowedNames (extensions.st) asks it for PBObjectView."
PBRegistry >> shadowedNamesFor: aClass
  | out |
  out := OrderedCollection new.
  _extensions do: [:link |
    link definitions do: [:each |
      ((out includes: each key) not and: [(aClass canUnderstand: each key asSymbol)
        or: [aClass canUnderstand: (each key , ':') asSymbol]]) ifTrue: [out addLast: each key]]].
  ^ out asArray.

"The dependencies the declaration of the module aModuleName declares (empty when the registry
 does not contain it), a fresh Array."
PBRegistry >> dependsOf: aModuleName
  ^ (_depends at: aModuleName ifAbsent: [^ #()]) asArray.

"The data directory of the module aModuleName (nil when it has none or the registry does not
 contain it)."
PBRegistry >> dataDirectoryOf: aModuleName
  ^ _dataDirectories at: aModuleName ifAbsent: [nil].

"Two registries are equal when every answer is: the load order, the extensions and the parents
 of every name, the dependencies and data directory of every module."
PBRegistry >> = other
  (other isKindOf: PBRegistry) ifFalse: [^ false].
  self == other ifTrue: [^ true].
  (self key = other key and: [self extensions = other extensions]) ifFalse: [^ false].
  _names do: [:each | (self parentsOf: each) = (other parentsOf: each) ifFalse: [^ false]].
  _key do: [:each |
    ((self dependsOf: each) = (other dependsOf: each)
      and: [(self dataDirectoryOf: each) = (other dataDirectoryOf: each)]) ifFalse: [^ false]].
  ^ true.

PBRegistry >> hash
  ^ self key hash.

PBRegistry >> printOn: aStream
  aStream nextPutAll: 'PBRegistry('; nextPutAll: (PBCodec _pyRepr: self key); nextPut: $).
