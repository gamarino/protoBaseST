"-- extensions.st: the Smalltalk module spelling and the object view --

proto_db v2.0.0rc6 registry.py (module(), ModuleHandle.extends) and dbobject.py/resolution.py (o.name,
o[name], name in o, self._super()), in the Smalltalk spelling the maintainer approved (rc6 parity phase 2,
the spelling section S1, decision P2-1):

  PBModule         a registry module is a subclass; class side: moduleName (the registry module
                   name, a non-empty String), depends (an Array of module names, #() by default),
                   extensions (an Array of PBExtension subclasses in declaration order: the order
                   decides the chain; #() by default), dataDirectory (nil by default); declaration
                   compiles the class to its PBModuleDeclaration (source: the class name)
  PBExtension      an extension is a subclass; class side: extends (the registry name it extends),
                   parents (an Array of registry names, #() by default). Every other unary class-side
                   method the class defines itself is a definition named by its selector: one that
                   answers a block is a method, any other answer a data default (PBDefinition
                   data:module:registryName:definition:, evaluated when the class is compiled)
  PBExtensionMethod
                   the body of a method definition: the block, run with the argument rule; equal for
                   the same extension class and selector, so two compilations of one class answer
                   equal definitions (and two directories of the same classes equal registries)
  PBModuleDirectory modules: anArray, image
                   a directory of module classes (a PBModuleClassDirectory); image: every
                   PBModule subclass loaded when a build looks a name up. A class is compiled,
                   and refused, only when a build needs its module name (decision P2-2)
  PBObjectView     a record seen through a reader's registry (aSnapshot view: aRecord, aTransaction
                   view: aRecord, aSpace view: aRecord)
  PBInheritedView  what inherited answers: the lookup from the position after the running extension
  PBBoundMethod    a method definition bound to a view (view at: aMethodName)

The compiler of an extension class reads the selectors the class side defines itself (protoST's
aClass class selectors answers them, not inherited ones: checked in plan Task 9, Step 1), less the
reserved selectors of S1-D, extends parents typeName supertypes entity descriptors, in code-point order of the
selector (protoST keeps no declaration order of methods; Python's class-body order is not available, and the
order of the definitions of one extension changes no answer). The declarations of S1-D (declarations.st, plan
Task 9d) come first: the descriptors and intents of descriptors in that Array's order, a type declaration's
typeName and supertypes as its registry name and parents, its entity fields and invariants as the extension's
semantic declarations, and the two fields of a validity it does not declare after the selector definitions. A keyword or binary class-side selector, one
starting with _ and an API name of DBObject are refused with PBValidationError 'Module <m>, extension of
<r>: definition <selector>: ...', the texts of registry.py:484-492 where Python has one.

A method block takes the receiver first (written this by convention), then the message's arguments:
[:this | ...] answers a unary message, [:this :arg | ...] a message of one keyword, [:this :arg :keywords |
...] a message of one or more keywords, the first keyword's argument in arg and the others in a Dictionary
keyed by keyword without its colon (Python's keyword arguments). Any other message is PBValidationError
naming the definition. A block of another arity is refused when the class is compiled.

The receiver of a method is a PBObjectView (Python's self is the object): this name resolves name from the
start of the record's linearization every time (open recursion: a module loaded later overrides a
definition even when an earlier module's own method sends it), this inherited name from the position after
the running extension (Python's self._super().name), this record answers the PBObject, this at: 'name' reads
any name, the view's own selectors included. A view knows its running extension because the registry
passes it one: protoST has no thisContext, so a view made by a reader (aSnapshot view:) has none, and its
inherited is PBUserError. The view a method runs on (a frame) also knows the definition it runs and the view
the message was sent to (_invoked, _caller): the calling frames, which base's read_data_file walks to find
the module that asked (R208, src/protobase/modules/base.st). Neither takes part in =. A frame answers its
running extension (_running) only while its method is active: it is marked returned, once, in an ensure:
when the method returns or unwinds, so a receiver that escapes its method is no longer a registry method
(its inherited is PBUserError). A bound method (at:) holds a frame that never runs; each call runs on a fresh
copy (_activeCopy).

  aView record          the record (a PBAtom)
  aView registry        the reader's PBRegistry, or nil when the version lists no module (built at the
                        first call; a module the image lacks is PBNotSupportedError, decisions P2-2, P2-3)
  aView name            a unary send of a name the view does not understand: the definition's value (a
                        data default, an attribute), a method's answer, nil on a miss (o.name, R150;
                        decision P2-18); a name starting with _ or an API name of DBObject is not an
                        attribute name and is not understood (MessageNotUnderstood), as Python raises
                        AttributeError
  aView name: x ...     a keyword send: the method name called with the arguments (the argument rule); a
                        data default, an attribute or a miss called with arguments is PBValidationError
  aView at: aName       o[name]: aName checked as an attribute name (PBResolution resolveItem:...), then
                        the value, a PBBoundMethod for a method, nil on a miss. The only way to read a
                        definition whose name the view understands (value, copy, record, ...)
  aView includes: aName name in o: whether aName is defined (an own attribute, inherited, a definition);
                        false for anything that is not an attribute name
  aView resolve: aName  the PBResolved of aName (PBResolution resolve:in:registry: semantics)
  aView linearization   the record, then the C3 order of its parents' nodes
  aView inherited       a PBInheritedView: name, name: ..., at: aName resolve after the running extension;
                        includes: aName tells a definition there from a miss (name in self._super()); it
                        is not a value (= and hash are PBUserError)
  = and hash            two views are equal when their records are, their running extensions are, and
                        their registries are (told from the readers' module lists and directories,
                        never by building one)

The registry is asked for only when a lookup needs it, as proto_db's resolution does
(resolution.py _entry_and_registry, decision P2-2): an own attribute never needs it, nor a record whose
linearization holds no registry name. PBRegistry >> shadowedNames lists the definition names the view
understands, unary or with one keyword: those are reached only through at: (Python refuses a class member
that hides a definition, R240; the view has no application members, so the list is the whole conflict,
decision P2-19)."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/codec'.
Import from: 'protobase/records'.
Import from: 'protobase/resolution'.
Import from: 'protobase/modreg'.

"=== PBModule ===================================================================="

Object subclass: #PBModule.

"The registry module name; a module class defines it (nil here: refused by declaration)."
PBModule class >> moduleName
  ^ nil.

"The modules it depends on."
PBModule class >> depends
  ^ #().

"Its extension classes, in declaration order."
PBModule class >> extensions
  ^ #().

"The directory of its data files (a String or a FileReference; base's read_data_file reads there,
 src/protobase/modules/base.st), nil for none."
PBModule class >> dataDirectory
  ^ nil.

"The PBModuleDeclaration of this module class: its name, dependencies, data directory and the
 declaration of each extension class (PBExtension class >> declarationFor:), declared at the class name."
PBModule class >> declaration
  | name extensions |
  name := PBModuleDeclaration _checkName: self moduleName what: 'A module name'.
  extensions := self extensions.
  (extensions isClassObject not and: [extensions isKindOf: Array]) ifFalse: [
    ^ PBValidationError signal: 'The extensions of module ' , (PBCodec _pyRepr: name)
      , ' must be an Array of PBExtension subclasses, not ' , (PBModuleDeclaration _pyTypeName: extensions)].
  extensions doWithIndex: [:each :i |
    (PBExtension _isExtensionClass: each) ifFalse: [
      ^ PBValidationError signal: 'The extensions of module ' , (PBCodec _pyRepr: name)
        , ' must be PBExtension subclasses, not ' , each printString].
    ((extensions copyFrom: 1 to: i - 1) includes: each) ifTrue: [
      ^ PBValidationError signal: 'Module ' , (PBCodec _pyRepr: name) , ': its extension class ' , each name
        , ' is given twice; an extension class belongs to one module, once']].
  ^ PBModuleDeclaration name: name depends: self depends
    extensions: (extensions collect: [:each | each declarationFor: name])
    dataDirectory: self dataDirectory source: self name asString.

"What aClass answers to the unary aSelector, or nil when the answer signals an Error: how a lookup reads a
 class it is not compiling (another module's class, which proto_db would not import for this build). The
 class's own module is refused when a build compiles it, which sends aSelector again, unguarded."
PBModule class >> _answerOf: aClass to: aSelector
  ^ [aClass perform: aSelector] on: Error do: [:e | e return: nil].

"Whether aValue is a PBModule subclass (not PBModule itself)."
PBModule class >> _isModuleClass: aValue
  ^ aValue isClassObject and: [aValue ~~ PBModule and: [aValue inheritsFrom: PBModule]].

"=== PBExtension ================================================================="

Object subclass: #PBExtension.

"The registry name it extends; an extension class defines it (nil here: refused)."
PBExtension class >> extends
  ^ nil.

"The registry-name parents it adds."
PBExtension class >> parents
  ^ #().

"S1-D (declarations.st): the type name of a type declaration (nil: a plain extension, which answers extends)."
PBExtension class >> typeName
  ^ nil.

"S1-D: the supertypes of a type declaration (its registry parents)."
PBExtension class >> supertypes
  ^ #().

"S1-D: the entity fields (an Array of Associations or a Dictionary)."
PBExtension class >> entity
  ^ #().

"S1-D: the descriptors, intents and invariants, in declaration order."
PBExtension class >> descriptors
  ^ #().

"The class-side selectors that are not definitions: the protocol of an extension class (S1, and S1-D's
 declarations, decision P2-11)."
PBExtension class >> reservedSelectors
  ^ #('extends' 'parents' 'typeName' 'supertypes' 'entity' 'descriptors').

"The PBExtensionDeclaration of this extension class in the module aModuleName: its registry name (extends, or
 typeName for a type declaration), its parents (parents, or supertypes), its definitions (the descriptors and
 intents of descriptors, in their order; the class-side selectors it defines itself, less the reserved ones, by
 code point; the two fields of a validity it does not declare), its class name as qualname, and its semantic
 declarations (the entity fields, kind, supertypes and the invariants of descriptors as constraints): the
 compiler of S1-D, with the refusals of classes.py:249-293 (PBDeclarationChecks, declarations.st)."
PBExtension class >> declarationFor: aModuleName
  | typeName registryName parents supertypes where selectors definitions descriptorDefinitions constraints
    entity semantic participant isType relationship relationshipSupertype |
  (self superclass == PBExtension or: [self superclass == PBRelationship]) ifFalse: [
    ^ PBValidationError signal: 'Module ' , (PBCodec _pyRepr: aModuleName) , ', extension class ' , self name
      , ': an extension class is a direct subclass of PBExtension or PBRelationship, not of ' , self superclass name
      , '; a subclass would inherit its superclass''s declarations'
      , (self typeName isNil
        ifTrue: ['']
        ifFalse: ['; a type declaration names its supertypes with supertypes'
          , (self superclass typeName isNil
            ifTrue: ['']
            ifFalse: [' (here ' , self name , ' class >> supertypes ^ #(' , (PBCodec _pyRepr: self superclass typeName) , '))'])])].
  typeName := self typeName.
  isType := typeName notNil.
  (isType and: [self extends notNil]) ifTrue: [
    ^ PBValidationError signal: 'Module ' , (PBCodec _pyRepr: aModuleName) , ', extension class ' , self name
      , ': it answers both typeName (a type declaration) and extends (an extension); declare one'].
  (self isRelationship and: [isType not]) ifTrue: [
    ^ PBValidationError signal: 'Module ' , (PBCodec _pyRepr: aModuleName) , ', extension class ' , self name
      , ': a PBRelationship subclass declares a relationship type: it answers typeName, not extends'].
  registryName := PBModuleDeclaration _checkName: (isType ifTrue: [typeName] ifFalse: [self extends])
    what: 'The registry name of an extension in module ' , (PBCodec _pyRepr: aModuleName).
  where := isType
    ifTrue: ['Semantic class ' , self name , ' (module ' , (PBCodec _pyRepr: aModuleName) , ')']
    ifFalse: [PBModuleDeclaration _where: aModuleName registryName: registryName].
  supertypes := self supertypes.
  isType
    ifTrue: [
      (PBTypeRegistry isValidName: typeName) ifFalse: [
        ^ PBDeclarationChecks invalid: where detail: 'typeName is a type name such as ''acme.sales.Order'', not '
          , (PBCodec _pyRepr: typeName)].
      self parents isEmpty ifFalse: [
        ^ PBDeclarationChecks invalid: where detail: 'parents is refused on a type declaration: its supertypes are its '
          , 'registry parents (declare supertypes)'].
      supertypes := PBDeclarationChecks names: where , ': supertypes' value: supertypes.
      supertypes do: [:each |
        (PBTypeRegistry isValidName: each) ifFalse: [
          ^ PBDeclarationChecks invalid: where , ': supertypes' detail: (PBCodec _pyRepr: each) , ' is not a type name']].
      parents := supertypes]
    ifFalse: [
      (PBDeclarationChecks truthy: supertypes) ifTrue: [
        ^ PBDeclarationChecks invalid: where detail: 'supertypes belong to a type declaration (typeName); an extension '
          , 'declares registry parents with parents'].
      parents := self parents].
  selectors := PBRegistry _sortByCodePoint:
    ((self class selectors collect: [:each | each asString]) reject: [:each | self reservedSelectors includes: each]) asArray.
  descriptorDefinitions := OrderedCollection new.
  constraints := OrderedCollection new.
  self _descriptorsArray do: [:each |
    (each isClassObject not and: [each isKindOf: PBInvariant])
      ifTrue: [constraints addLast: each]
      ifFalse: [
        | here |
        ((each isClassObject not and: [(each isKindOf: PBDescriptor) or: [each isKindOf: PBIntent]])) ifFalse: [
          ^ PBDeclarationChecks invalid: where detail: 'descriptors holds descriptors, intents and invariants, not '
            , (PBCodec _pyRepr: each)].
        here := PBExtensionDeclaration _checkDefinitionName: each name
          where: (PBModuleDeclaration _where: aModuleName registryName: registryName).
        (self reservedSelectors includes: each name) ifTrue: [
          ^ PBValidationError signal: here , ': the name is a reserved selector of an extension class '
            , (PBCodec _pyRepr: self reservedSelectors)].
        ((descriptorDefinitions anySatisfy: [:d | d key = each name]) or: [selectors includes: each name]) ifTrue: [
          ^ PBValidationError signal: here , ': the name is defined more than once'].
        descriptorDefinitions addLast: each name -> ((each isKindOf: PBIntent)
          ifTrue: [PBDefinition intent: (each _declaredBy: self)]
          ifFalse: [PBDefinition descriptor: each])]].
  definitions := OrderedCollection withAll: descriptorDefinitions.
  selectors do: [:selector |
    definitions addLast: selector -> (self _definition: selector module: aModuleName registryName: registryName
      where: (PBModuleDeclaration _where: aModuleName registryName: registryName))].
  "classes.py prepare_semantic_class's order: the entity fields in their declared order and the constraints
   (_check_semantic), the period fields (_period_fields), then the intents' names (_check_elements)."
  entity := PBDeclarationChecks entityFields: where declared: self entity.
  PBDeclarationChecks constraints: where from: constraints asArray.
  PBDeclarationChecks periodFields: where validity: (entity at: 'validity' ifAbsent: [nil]) into: definitions
    module: aModuleName registryName: registryName.
  descriptorDefinitions do: [:each |
    (each value isIntent and: [PBDeclarationChecks reservedIntentNames includes: each key]) ifTrue: [
      ^ PBDeclarationChecks invalid: where detail: 'an intent may not be named ' , (PBCodec _pyRepr: each key)
        , ': the intent log records the session operation of that name, and the two would read alike']].
  participant := definitions anySatisfy: [:each | each value kind == #descriptor and: [each value value isParticipant]].
  isType ifTrue: [
    relationshipSupertype := supertypes anySatisfy: [:each | PBExtension _isRelationshipType: each seen: (Set with: typeName)].
    relationship := self isRelationship or: [relationshipSupertype].
    (participant and: [relationship not]) ifTrue: [
      ^ PBDeclarationChecks invalid: where detail: 'a PBRoleDescriptor is a role of a relationship; declare the class '
        , 'as a PBRelationship subclass, or use PBRelationDescriptor'].
    ((entity includesKey: 'identified') and: [relationship not]) ifTrue: [
      ^ PBDeclarationChecks invalid: where detail: 'identified gives the atoms of a relationship a cell of their own, and '
        , 'an entity has one already; declare the class as a PBRelationship subclass, or remove identified'].
    ((entity includesKey: 'validity') and: [relationship and: [(entity at: 'identified' ifAbsent: [false]) ~~ true
        and: [relationshipSupertype not]]]) ifTrue: [
      ^ PBDeclarationChecks invalid: where detail: 'validity gives the records of the type a period, and an atom of a '
        , 'relationship without identity never changes, so its period could never end; declare identified as true, so '
        , 'that each atom lives in a cell of its own, or remove validity']].
  semantic := PBItemMap new.
  entity keysAndValuesDo: [:k :v | semantic at: k put: v].
  constraints isEmpty ifFalse: [semantic at: 'constraints' put: constraints asArray].
  isType
    ifTrue: [
      semantic at: 'kind' put: (relationship ifTrue: ['relationship'] ifFalse: ['entity']).
      supertypes isEmpty ifFalse: [semantic at: 'supertypes' put: supertypes]]
    ifFalse: [participant ifTrue: [semantic at: 'kind' put: 'relationship']].
  ^ PBExtensionDeclaration registryName: registryName parents: parents definitions: definitions asArray
    qualname: self name asString semantic: semantic.

"Whether the type named aName is a relationship type, as far as the loaded extension classes tell (classes.py:265,
 issubclass(cls, Relationship), and :277, a base that is a Relationship subclass): some PBExtension subclass whose
 typeName is aName is a PBRelationship subclass, or names such a type among its supertypes. aSet holds the names
 already asked, so that a cycle of supertypes ends. A name no loaded class declares is not a relationship type: the
 conservative reading, since Python's bases are always classes it can test (decision P2-21). A class that
 signals answering typeName or supertypes tells nothing here: it is another module's class, which Python would not
 import for this build, and its own module's build meets the error (PBModule class >> _answerOf:to:)."
PBExtension class >> _isRelationshipType: aName seen: aSet
  (aName isString not or: [aSet includes: aName]) ifTrue: [^ false].
  aSet add: aName.
  ^ PBExtension allSubclasses anySatisfy: [:each |
    (PBModule _answerOf: each to: #typeName) = aName and: [each isRelationship or: [
      | names |
      names := PBModule _answerOf: each to: #supertypes.
      ((names isKindOf: Array) or: [names isKindOf: OrderedCollection])
        and: [names anySatisfy: [:name | self _isRelationshipType: name seen: aSet]]]]].

"The descriptors this class answers, an Array (PBValidationError otherwise)."
PBExtension class >> _descriptorsArray
  | found |
  found := self descriptors.
  (found isClassObject not and: [(found isKindOf: Array) or: [found isKindOf: OrderedCollection]]) ifFalse: [
    ^ PBValidationError signal: 'Extension class ' , self name , ': descriptors answers an Array of descriptors, '
      , 'intents and invariants, not ' , (PBCodec _pyRepr: found)].
  ^ found asArray.

"The PBDefinition of the class-side selector aSelector (a String)."
PBExtension class >> _definition: aSelector module: aModuleName registryName: aRegistryName where: aWhere
  | here answer |
  (aSelector includes: $:) ifTrue: [
    ^ PBValidationError signal: aWhere , ': definition ' , (PBCodec _pyRepr: aSelector)
      , ': a definition is a unary class-side selector, not a keyword selector (' , self name , ' class >> ' , aSelector , ')'].
  (aSelector first = $_ or: [aSelector first isLetter]) ifFalse: [
    ^ PBValidationError signal: aWhere , ': definition ' , (PBCodec _pyRepr: aSelector)
      , ': a definition is a unary class-side selector, not a binary selector (' , self name , ' class >> ' , aSelector , ')'].
  here := PBExtensionDeclaration _checkDefinitionName: aSelector where: aWhere.
  answer := self perform: aSelector asSymbol.
  (answer isClassObject not and: [((answer isKindOf: PBDescriptor) or: [answer isKindOf: PBIntent]) or: [answer isKindOf: PBInvariant]])
    ifTrue: [
      ^ PBValidationError signal: here , ': a descriptor, an intent or an invariant is declared in descriptors, not '
        , 'by a class-side method of its own (' , self name , ' class >> ' , aSelector , ')'].
  (answer isClassObject not and: [answer isKindOf: BlockClosure]) ifFalse: [
    ^ PBDefinition data: answer module: aModuleName registryName: aRegistryName definition: aSelector].
  (answer numArgs between: 1 and: 3) ifFalse: [
    ^ PBValidationError signal: here , ': a method block takes the receiver, then nothing (a unary message), an argument '
      , '(one keyword) or an argument and a Dictionary of the other keywords; this block takes '
      , answer numArgs printString , ' arguments'].
  ^ PBDefinition method: (PBExtensionMethod extension: self selector: aSelector block: answer where: here).

"Whether aValue is a PBExtension subclass (not PBExtension itself)."
PBExtension class >> _isExtensionClass: aValue
  ^ aValue isClassObject and: [aValue ~~ PBExtension and: [aValue inheritsFrom: PBExtension]].

"=== PBExtensionMethod ==========================================================="

Object subclass: #PBExtensionMethod instanceVariableNames: 'extension selector block where'.

"The method aSelector of the extension class anExtensionClass, whose class-side method answered aBlock;
 aWhere names the definition in refusals ('Module <m>, extension of <r>: definition <name>')."
PBExtensionMethod class >> extension: anExtensionClass selector: aSelector block: aBlock where: aWhere
  ^ self basicNew _setExtension: anExtensionClass selector: aSelector block: aBlock where: aWhere.

PBExtensionMethod >> _setExtension: anExtensionClass selector: aSelector block: aBlock where: aWhere
  "Runs once, on a fresh instance."
  block isNil ifFalse: [^ PBUserError signal: 'PBExtensionMethod is immutable'].
  extension := anExtensionClass.
  selector := aSelector.
  block := aBlock.
  where := aWhere.
  ^ self.

"Two, as PBDefinition method: wants: the receiver and a PBCall."
PBExtensionMethod >> numArgs
  ^ 2.

"Runs the block with aReceiver and the arguments of aPBCall, by the argument rule."
PBExtensionMethod >> value: aReceiver value: aPBCall
  | arguments name keywords |
  arguments := aPBCall arguments.
  name := aPBCall selector asString.
  block numArgs = 1 ifTrue: [
    arguments isEmpty ifFalse: [^ self _mismatch: name].
    ^ block value: aReceiver].
  block numArgs = 2 ifTrue: [
    arguments size = 1 ifFalse: [^ self _mismatch: name].
    ^ block value: aReceiver value: arguments first].
  arguments isEmpty ifTrue: [^ self _mismatch: name].
  keywords := Dictionary new.
  (name subStrings: ':') allButFirst doWithIndex: [:keyword :i |
    (keywords includesKey: keyword) ifTrue: [
      ^ PBValidationError signal: where , ': the keyword ' , (PBCodec _pyRepr: keyword) , ' is given twice in #' , name].
    keywords at: keyword put: (arguments at: i + 1)].
  ^ block value: aReceiver value: arguments first value: keywords.

"Whether a message aSelector names is one the block's argument rule takes (value:value: runs it): a unary message
 for a block of one argument, one keyword for two, one or more keywords for three (decision P3-46)."
PBExtensionMethod >> accepts: aSelector
  | keywords |
  keywords := aSelector asString occurrencesOf: $:.
  block numArgs = 1 ifTrue: [^ keywords = 0].
  block numArgs = 2 ifTrue: [^ keywords = 1].
  ^ keywords >= 1.

PBExtensionMethod >> _mismatch: aSelector
  | form |
  form := #('a unary message' 'a message of one keyword' 'a message of one or more keywords') at: block numArgs.
  ^ PBValidationError signal: where , ': the block answers ' , form , ', not the message #' , aSelector.

PBExtensionMethod >> extension
  ^ extension.

PBExtensionMethod >> selector
  ^ selector.

"The block the class-side method answered."
PBExtensionMethod >> block
  ^ block.

PBExtensionMethod >> = other
  ^ (other isKindOf: PBExtensionMethod) and: [extension == other extension and: [selector = other selector]].

PBExtensionMethod >> hash
  ^ selector hash.

PBExtensionMethod >> printOn: aStream
  aStream nextPutAll: 'PBExtensionMethod('; nextPutAll: extension name; nextPutAll: ' class >> '; nextPutAll: selector; nextPut: $).

"=== PBModuleDirectory modules:, image ============================================="

"The directory of the module classes anArray (PBModule subclasses, each once; PBValidationError
 otherwise): a PBModuleClassDirectory. Nothing is compiled here: a class is compiled when a build needs its
 module name (PBModuleClassDirectory >> declarationNamed:)."
PBModuleDirectory class >> modules: anArray
  (anArray isClassObject not and: [(anArray isKindOf: Array) or: [anArray isKindOf: OrderedCollection]]) ifFalse: [
    ^ PBValidationError signal: 'A module directory is built from an Array of PBModule subclasses, not '
      , anArray printString].
  anArray doWithIndex: [:each :i |
    (PBModule _isModuleClass: each) ifFalse: [
      ^ PBValidationError signal: 'A module directory is built from PBModule subclasses, not ' , each printString].
    ((anArray copyFrom: 1 to: i - 1) includes: each) ifTrue: [
      ^ PBValidationError signal: 'The module class ' , each name , ' is given twice']].
  ^ PBModuleClassDirectory basicNew _setClasses: (Array withAll: anArray).

"The image's directory: every PBModule subclass loaded when a build asks for a module name (loading a
 module's file with Import from: installs its code, and the next build finds it). Nothing is compiled
 here."
PBModuleDirectory class >> image
  ^ PBModuleClassDirectory basicNew _setClasses: nil.

"=== PBModuleClassDirectory ======================================================"

"A module directory over module classes, compiled lazily (proto_db's Registry.build imports a listed
 module, and checks its declarations, only when a build needs it, registry.py:664-745; decision P2-2): the
 classes given (PBModuleDirectory modules:), or, with nil, every PBModule subclass loaded at the time of
 the lookup (PBModuleDirectory image). A broken module class, two classes of one module name and one
 extension class in two modules are refused only by a lookup of a name concerned."
PBModuleDirectory subclass: #PBModuleClassDirectory instanceVariableNames: 'classes'.

PBModuleClassDirectory >> _setClasses: anArrayOrNil
  "Runs once, on a fresh instance (nil: the image's classes, read at each lookup)."
  declarations isNil ifFalse: [^ PBUserError signal: 'PBModuleClassDirectory is immutable'].
  declarations := #().
  classes := anArrayOrNil.
  ^ self.

"The classes given (PBModuleDirectory modules:), or nil for the image's directory."
PBModuleClassDirectory >> _givenClasses
  ^ classes.

"Equal when both answer the same declarations for every name at every moment: two image directories (each
 reads the loaded classes at each lookup), or two directories of the same module classes, in any order (a
 build visits them by class name). Two spaces opened with equal module sets therefore build equal registries
 for one module list (R257), and their views of one record compare equal. An image directory and a
 directory of given classes are never equal: the image's classes change as files load."
PBModuleClassDirectory >> = other
  | theirs |
  self == other ifTrue: [^ true].
  (other isClassObject not and: [other isKindOf: PBModuleClassDirectory]) ifFalse: [^ false].
  theirs := other _givenClasses.
  (classes isNil or: [theirs isNil]) ifTrue: [^ classes isNil and: [theirs isNil]].
  ^ classes size = theirs size and: [classes allSatisfy: [:each | theirs includes: each]].

PBModuleClassDirectory >> hash
  classes isNil ifTrue: [^ PBModuleClassDirectory name hash].
  ^ classes inject: classes size into: [:sum :each | sum bitXor: each name hash].

"The module classes, visited by class name: the classes given, or every loaded PBModule subclass."
PBModuleClassDirectory >> _classes
  | all |
  all := classes isNil ifTrue: [PBModule allSubclasses asArray] ifFalse: [classes].
  ^ (Array withAll: all) sort: [:a :b | PBRegistry _codePoints: a name asString notAfter: b name asString].

"The module name aClass declares, or nil when it declares none (an abstract module class) or cannot answer
 one (its moduleName signals: missingNoteFor: names it)."
PBModuleClassDirectory >> _nameOf: aClass
  | name |
  name := PBModule _answerOf: aClass to: #moduleName.
  ^ (PBRegistryRoots _isName: name) ifTrue: [name] ifFalse: [nil].

"What the refusal of the module aName, which no class declares, adds: the module classes whose moduleName
 signals, each with its error, any of which may be the module's class ('' when there is none). Such a class
 declares no name a lookup can find, so only a database that lists a module no class declares meets it."
PBModuleClassDirectory >> missingNoteFor: aName
  ^ String new: 0 streamContents: [:out |
    self _classes do: [:each |
      [each moduleName] on: Error do: [:e |
        out nextPutAll: '; the module class '; nextPutAll: each name asString
          ; nextPutAll: ' cannot answer its moduleName ('; nextPutAll: e class name asString; nextPutAll: ': '
          ; nextPutAll: e messageText asString; nextPutAll: ') and may be its class'.
        e return: nil]]].

"The declaration of the module aName, compiled from its module class now, or nil when no class declares
 it. Two classes declaring aName are PBValidationError naming both (registry.py:309-313; decision P2-8);
 an extension class of the module that another module class lists too is PBValidationError; a refusal of
 the compilation (PBModule class >> declaration) is signalled as it is. Any other Error the module's classes
 signal while compiled (a method referring to a global that did not load) is PBNotSupportedError 'Module
 <name> cannot be compiled from <class>: <error>', as proto_db refuses a module whose import raises
 (registry.py:732-745, 'Module <name> cannot be imported from <path>: <error>'); a reader wraps it in its
 'Database ... lists modules this process cannot load' refusal, as for a missing module."
PBModuleClassDirectory >> declarationNamed: aName
  | all found |
  all := self _classes.
  found := all select: [:each | (self _nameOf: each) = aName].
  found isEmpty ifTrue: [^ nil].
  found size > 1 ifTrue: [
    ^ PBValidationError signal: 'Module ' , (PBCodec _pyRepr: aName) , ' is already declared at '
      , (found at: 1) name , '; it cannot be declared again at ' , (found at: 2) name
      , ' (one registry module name has one declaration in a process)'].
  ^ [self _checkOwnExtensionsOf: found first among: all.
    found first declaration]
    on: Error do: [:e |
      (e isKindOf: PBDBError) ifTrue: [e pass].
      PBNotSupportedError signal: 'Module ' , (PBCodec _pyRepr: aName) , ' cannot be compiled from '
        , found first name asString , ': ' , e messageText asString].

"PBValidationError when an extension class of aModuleClass is listed by another module class of
 anArray (an extension class belongs to one module). Another class whose extensions signals lists nothing
 here (Python would not import it for this build); its own module's build meets the error."
PBModuleClassDirectory >> _checkOwnExtensionsOf: aModuleClass among: anArray
  | mine |
  mine := aModuleClass extensions.
  (mine isClassObject not and: [mine isKindOf: Array]) ifFalse: [^ self].
  anArray do: [:other |
    | theirs |
    other == aModuleClass ifFalse: [
      theirs := PBModule _answerOf: other to: #extensions.
      (theirs isClassObject not and: [theirs isKindOf: Array]) ifTrue: [
        mine do: [:extension |
          (theirs includes: extension) ifTrue: [
            ^ PBValidationError signal: 'Module ' , (PBCodec _pyRepr: aModuleClass moduleName) , ': its extension class '
              , extension name , ' is the extension class of module ' , (PBCodec _pyRepr: other moduleName)
              , ' too; an extension class belongs to one module, once']]]]].
  ^ self.

"The module names the classes declare, sorted by code point, each once; nothing is compiled."
PBModuleClassDirectory >> names
  | out |
  out := Set new.
  self _classes do: [:each | | name | name := self _nameOf: each. name isNil ifFalse: [out add: name]].
  ^ PBRegistry _sortByCodePoint: out asArray.

"=== PBRegistry >> shadowedNames ================================================="

"The definition names a PBObjectView understands (shadowedNamesFor: PBObjectView): reached only through
 at:."
PBRegistry >> shadowedNames
  ^ self shadowedNamesFor: PBObjectView.

"=== PBObjectView ================================================================"

Object subclass: #PBObjectView instanceVariableNames: 'record reader registry running invoked caller state context'.

PBObjectView class >> new
  ^ PBUserError signal: 'A PBObjectView is made by a reader: aSnapshot view: aRecord'.

"The view of aRecord read by aReader (a PBSnapshot, a PBTransaction or a PBObjectSpace: anything that
 answers _readerRegistry and _registryKey, Python's reader protocol). Readers call it."
PBObjectView class >> record: aRecord reader: aReader
  (aRecord isClassObject not and: [aRecord isKindOf: PBAtom]) ifFalse: [
    ^ PBValidationError signal: 'aSnapshot view: reads a record (a PBAtom), not ' , aRecord printString].
  ^ self record: aRecord reader: aReader context: nil.

"The view of aRecord read by aReader whose lookups take aReadContextOrNil (a PBReadContext: the implicit parents of
 a record and the cells a computed value reads; nil for a plain view). An entity version reads the names its
 registry defines through such a view, its record's type the implicit parent (phase 3, Task 20; decision P3-46);
 the frames of the methods it runs, and their inherited lookups, keep the context."
PBObjectView class >> record: aRecord reader: aReader context: aReadContextOrNil
  (aRecord isClassObject not and: [aRecord isKindOf: PBAtom]) ifFalse: [
    ^ PBValidationError signal: 'aSnapshot view: reads a record (a PBAtom), not ' , aRecord printString].
  ^ self basicNew _setRecord: aRecord reader: aReader registry: nil running: nil invoked: nil caller: nil
    context: aReadContextOrNil.

PBObjectView >> _setRecord: aRecord reader: aReader registry: aRegistryOrNil running: aChainLinkOrNil invoked: aNameOrNil caller: aViewOrNil
  ^ self _setRecord: aRecord reader: aReader registry: aRegistryOrNil running: aChainLinkOrNil invoked: aNameOrNil
    caller: aViewOrNil context: nil.

PBObjectView >> _setRecord: aRecord reader: aReader registry: aRegistryOrNil running: aChainLinkOrNil invoked: aNameOrNil caller: aViewOrNil context: aReadContextOrNil
  "Runs once, on a fresh instance. A view made by a reader has none of the four before the context; a view a
   method runs on (_frameFor:registry:name:) has all four, and the context of the view it was found from."
  record isNil ifFalse: [^ PBUserError signal: 'PBObjectView is immutable'].
  context := aReadContextOrNil.
  record := aRecord.
  reader := aReader.
  registry := aRegistryOrNil.
  running := aChainLinkOrNil.
  invoked := aNameOrNil.
  caller := aViewOrNil.
  state := aChainLinkOrNil isNil ifTrue: [nil] ifFalse: [#active].
  ^ self.

PBObjectView >> record
  ^ record.

"The registry the view reads through: the reader's (nil when the version lists no module; a transaction's
 is its binding's, a space's its fallback, binding.st)."
PBObjectView >> registry
  ^ registry isNil ifTrue: [reader _readerRegistry] ifFalse: [registry].

PBObjectView >> _reader
  ^ reader.

PBObjectView >> _running
  "The running extension while the method this view runs is active; nil for a view made by a reader and
   for a frame whose method has returned (or unwound): a receiver that escapes its method (a method that
   answers this, a bound method's receiver) is no longer a registry method, as in proto_db, whose frame walk
   (base.py _asking_module) and _super() see only live frames."
  ^ state == #active ifTrue: [running] ifFalse: [nil].

"The chain link the view's method was found at, whether or not the method is still active (nil for a view
 made by a reader): what = compares and what an inherited lookup made during the method continues from."
PBObjectView >> _link
  ^ running.

"Marks the method this frame runs as returned, once, by a compare-and-swap from #active (a runtime-only
 field: _invoke:registry:name:call: and PBBoundMethod call it in an ensure: when the method returns or
 unwinds)."
PBObjectView >> _publishReturned
  self compareAndSet: #state from: #active to: #returned.
  ^ self.

"A fresh, active frame with this frame's record, reader, registry, running extension, definition and caller:
 a bound method runs each call on one."
PBObjectView >> _activeCopy
  ^ PBObjectView basicNew _setRecord: record reader: reader registry: registry running: running
    invoked: invoked caller: caller context: context.

"The name of the definition the view's method runs (nil for a view made by a reader)."
PBObjectView >> _invoked
  ^ invoked.

"The view the message that runs the view's method was sent to (nil for a view made by a reader): the
 calling frame, which base's read_data_file walks to find the asking module (R208)."
PBObjectView >> _caller
  ^ caller.

"The PBResolved of aName (resolve:in:registry: semantics: no name is validated)."
PBObjectView >> resolve: aName
  ^ (self _lookup: aName) first.

"The record, then the C3 order of its parents' nodes."
PBObjectView >> linearization
  ^ PBResolution linearize: record registryFrom: [self registry].

"o[name]: the value of aName, a PBBoundMethod for a method, nil on a miss; aName must be an attribute
 name (PBValidationError otherwise)."
PBObjectView >> at: aName
  | found |
  PBResolution _checkItemName: aName.
  found := self _lookup: aName.
  found first kind == #method ifTrue: [
    ^ PBBoundMethod view: (self _boundFrameFor: found first registry: found last name: aName) resolved: found first name: aName].
  ^ found first value.

"name in o: whether aName is defined; false for anything that is not an attribute name."
PBObjectView >> includes: aName
  ([PBResolution _checkItemName: aName. true] on: PBValidationError do: [:e | e return: false]) ifFalse: [^ false].
  ^ (self _lookup: aName) first isMiss not.

"The lookup from the position after the running extension; PBUserError for a view made by a reader."
PBObjectView >> inherited
  state == #returned ifTrue: [
    ^ PBUserError signal: 'inherited outside a registry method: ' , self printString
      , ' ran a method that has returned, so it has no running extension'].
  running isNil ifTrue: [
    ^ PBUserError signal: 'inherited outside a registry method: ' , self printString
      , ' was made by a reader (aSnapshot view:), not passed to a method by its registry, so it has no running extension'].
  ^ PBInheritedView basicNew _setView: self.

"A message the view does not understand: a definition's name (unary) or a call of a method (keywords)."
PBObjectView >> doesNotUnderstand: aMessage
  | selector name found |
  selector := aMessage selector asString.
  name := PBObjectView _definitionNameOf: selector.
  name isNil ifTrue: [^ PBObjectView _notUnderstood: selector by: self].
  found := self _lookup: name.
  ^ self _invoke: found first registry: found last name: name
    call: (PBCall selector: selector asSymbol arguments: aMessage arguments).

"{ the PBResolved of aName. the registry it was found under, or nil }; the registry is asked for only
 when the lookup needs it (PBResolution resolve:in:registryFrom:)."
PBObjectView >> _lookup: aName
  | used resolved |
  used := nil.
  resolved := PBResolution resolve: aName in: record registryFrom: [used := self registry] implicit: self _readContext.
  ^ { resolved. used }.

"What a computed value the view reads reads its cells through (phase 3, Task 12b; decision P3-20): the view's
 reader when it reads cells (a snapshot or a transaction, rc6's reader in force: resolution.set_reader), none
 otherwise (a space)."
PBObjectView >> _readContext
  context isNil ifFalse: [^ context].
  ^ PBReadContext implicit: self _implicitBlock
    source: ((reader respondsTo: #getMutable:) ifTrue: [reader] ifFalse: [nil]).

"The implicit parents a plain view gives an entity record read outside a semantic session (decision P5-16, G4; rc6
 gives every instance of a semantic class its implicit parent in any read, its type name, then a data type's
 supertypes, classes.py data_class): an entity record (a PBEntityRecord, or a stored record of a type with no class
 here, a PBOpaqueAtom) whose type the verified catalog the view reads describes takes its type name, then, for a data
 type, its supertypes; a PBEntityRecord whose type no catalog describes takes its type name (a code type needs no
 catalog: PBEntityReader class >> codeImplicitBlock); any other record takes none. The catalogs are read only for an
 entity record, once per lookup (_verifiedModels); the first that describes the type decides."
PBObjectView >> _implicitBlock
  | models asked |
  asked := false.
  ^ [:aNode | | typeName entity opaque |
    opaque := aNode isClassObject not and: [aNode isKindOf: PBOpaqueAtom].
    (opaque or: [aNode isClassObject not and: [aNode isKindOf: (Smalltalk at: #PBEntityRecord)]])
      ifFalse: [nil]
      ifTrue: [
        typeName := aNode _pbRecordTypeName.
        asked ifFalse: [models := self _verifiedModels. asked := true].
        entity := nil.
        models do: [:model |
          entity isNil ifTrue: [entity := (model at: 'entities') at: typeName ifAbsent: [nil]]].
        entity isNil
          ifTrue: [opaque ifTrue: [nil] ifFalse: [{ typeName }]]
          ifFalse: [
            ((Smalltalk at: #PBStatements) isDataDeclared: entity)
              ifTrue: [{ typeName } , ((entity at: 'supertypes' ifAbsent: [#()]) ifNil: [#()]) asArray]
              ifFalse: [{ typeName }]]]].

"The verified catalogs the view reads, as rc6's record classes see them: a transaction's is the catalog its session
 composes, its own installs and statements included (rc6 _operations builds the data classes of the transaction's
 model, session.py:236), read outside its read set as the session reads it; a snapshot's is its version's; a
 space's are those of the current versions of the databases bound to its fallback's module set, the fallback
 registry's own first (PBObjectSpace >> _fallbackSnapshots; rc6's data classes are the process's, built for every
 version it reads). A catalog that is absent or cannot be verified is left out."
PBObjectView >> _verifiedModels
  | snapshots |
  snapshots := [(reader isKindOf: (Smalltalk at: #PBTransaction))
      ifTrue: [{ (Smalltalk at: #_PBTransactionVersion) on: reader }]
      ifFalse: [(reader isKindOf: (Smalltalk at: #PBSnapshot))
        ifTrue: [{ reader }]
        ifFalse: [(reader isKindOf: (Smalltalk at: #PBObjectSpace)) ifTrue: [reader _fallbackSnapshots] ifFalse: [#()]]]]
    on: PBDBError do: [:e | e return: #()].
  ^ (snapshots collect: [:each |
      [(Smalltalk at: #PBSemanticStore) verifiedModelOf: each] on: PBDBError do: [:e | e return: nil]])
    reject: [:each | each isNil].

"The context the view was made with (record:reader:context:), nil for a plain view: what its inherited lookups take
 as implicit parents (a plain view's take none, as before)."
PBObjectView >> _context
  ^ context.

"aResolved, the definition aName, invoked with aPBCall: a method runs with a view whose running extension
 is the link found."
PBObjectView >> _invoke: aResolved registry: aRegistry name: aName call: aPBCall
  aResolved kind == #method ifFalse: [^ PBResolution invoke: aResolved on: self call: aPBCall].
  ^ (self _frameFor: aResolved registry: aRegistry name: aName) _run: aResolved call: aPBCall.

"Runs the method aResolved with aPBCall on this frame, then marks the frame returned, also on an unwind."
PBObjectView >> _run: aResolved call: aPBCall
  | answer |
  [answer := PBResolution invoke: aResolved on: self call: aPBCall] ensure: [self _publishReturned].
  ^ answer.

"A frame for a bound method (at:): it records where the method was found, and is never active itself; each
 call runs on an _activeCopy."
PBObjectView >> _boundFrameFor: aResolved registry: aRegistry name: aName
  ^ (self _frameFor: aResolved registry: aRegistry name: aName) _publishReturned.

"The view of the record for running the method aResolved, the definition aName found under aRegistry: its
 running extension is the chain link at aResolved's position, and its caller this view (the frame the
 message was sent from, or the reader's view)."
PBObjectView >> _frameFor: aResolved registry: aRegistry name: aName
  | link |
  link := (aRegistry chainOf: aResolved registryName) at: (aResolved position at: 2) + 1.
  ^ PBObjectView basicNew _setRecord: record reader: reader registry: aRegistry running: link
    invoked: aName caller: self context: context.

"The definition name a message names: the selector of a unary message, the first keyword of a keyword
 message; nil for a binary selector, a name starting with _ and an API name of DBObject (not attribute
 names: Python's AttributeError)."
PBObjectView class >> _definitionNameOf: aSelector
  | name |
  aSelector isEmpty ifTrue: [^ nil].
  (aSelector first isLetter or: [aSelector first = $_]) ifFalse: [^ nil].
  name := (aSelector includes: $:) ifTrue: [(aSelector subStrings: ':') first] ifFalse: [aSelector].
  (name first = $_ or: [PBResolution apiNames includes: name]) ifTrue: [^ nil].
  ^ name.

PBObjectView class >> _notUnderstood: aSelector by: aReceiver
  ^ MessageNotUnderstood new signal: 'doesNotUnderstand: ' , aSelector , ' (receiver class: ' , aReceiver class name , ')'.

"Equal records, equal running extensions, and equal registries, told without building one: a view in a
 method holds the registry it runs under (compared with =); a view made by a reader compares the reader's
 registry key (_registryKey: its module directory and the set of modules its version lists), which decides
 the registry (R257), so equality never builds a registry and never signals."
PBObjectView >> = other
  (other isClassObject not and: [other isKindOf: PBObjectView]) ifFalse: [^ false].
  self == other ifTrue: [^ true].
  (record = other record and: [running = other _link]) ifFalse: [^ false].
  (registry notNil and: [other _heldRegistry notNil]) ifTrue: [^ registry = other _heldRegistry].
  reader == other _reader ifTrue: [^ true].
  ^ reader _registryKey = other _reader _registryKey.

"The registry a view in a method holds, nil for a view made by a reader."
PBObjectView >> _heldRegistry
  ^ registry.

PBObjectView >> hash
  ^ record hash.

PBObjectView >> printOn: aStream
  aStream nextPutAll: 'PBObjectView('; print: record.
  running isNil ifFalse: [aStream nextPutAll: ' in '; print: running].
  aStream nextPut: $).

"=== PBInheritedView ============================================================="

"The lookup from the position after the running extension of a view (Python's SuperProxy): a name, a
 call, at: or includes:. It is not a value: a record refuses it as any other unsupported value, and = and
 hash are PBUserError."
Object subclass: #PBInheritedView instanceVariableNames: 'view'.

PBInheritedView class >> new
  ^ PBUserError signal: 'A PBInheritedView is answered by inherited, inside a registry method'.

PBInheritedView >> _setView: aView
  "Runs once, on a fresh instance."
  view isNil ifFalse: [^ PBUserError signal: 'PBInheritedView is immutable'].
  view := aView.
  ^ self.

"The value of aName from the position after the running extension, a PBBoundMethod for a method, nil past
 the end."
PBInheritedView >> at: aName
  | found |
  found := self _resolve: aName.
  found kind == #method ifTrue: [
    ^ PBBoundMethod view: (view _boundFrameFor: found registry: view registry name: aName) resolved: found name: aName].
  ^ found value.

"name in proxy (SuperProxy.__contains__): whether a definition of aName is found from the position after
 the running extension; false for anything that is not an attribute name."
PBInheritedView >> includes: aName
  ^ PBResolution includes: aName in: view record registry: view registry after: view _link implicit: view _readContext.

"Not a value (SuperProxy.__eq__ raises, and __hash__ is None): it is never compared nor hashed."
PBInheritedView >> = other
  ^ PBUserError signal: 'A PBInheritedView is a transient lookup, not a value; it is never compared'.

PBInheritedView >> hash
  ^ PBUserError signal: 'A PBInheritedView is a transient lookup, not a value; it is never hashed'.

PBInheritedView >> doesNotUnderstand: aMessage
  | selector name |
  selector := aMessage selector asString.
  name := PBObjectView _definitionNameOf: selector.
  name isNil ifTrue: [^ PBObjectView _notUnderstood: selector by: self].
  ^ view _invoke: (self _resolve: name) registry: view registry name: name
    call: (PBCall selector: selector asSymbol arguments: aMessage arguments).

PBInheritedView >> _resolve: aName
  ^ PBResolution resolve: aName in: view record registry: view registry after: view _link implicit: view _readContext.

PBInheritedView >> printOn: aStream
  aStream nextPutAll: 'PBInheritedView('; print: view; nextPut: $).

"=== PBBoundMethod ==============================================================="

"A method definition bound to a view (Python's bound method, o[name] or o.name of a method): value runs it
 as a unary message, value: with one keyword, value:keywords: with the first argument and a Dictionary of
 the other keywords."
Object subclass: #PBBoundMethod instanceVariableNames: 'view resolved name'.

PBBoundMethod class >> view: aView resolved: aResolved name: aName
  ^ self basicNew _setView: aView resolved: aResolved name: aName.

PBBoundMethod >> _setView: aView resolved: aResolved name: aName
  "Runs once, on a fresh instance."
  view isNil ifFalse: [^ PBUserError signal: 'PBBoundMethod is immutable'].
  view := aView.
  resolved := aResolved.
  name := aName.
  ^ self.

"The view the method runs on (its receiver)."
PBBoundMethod >> receiver
  ^ view.

PBBoundMethod >> value
  ^ self _call: name asSymbol arguments: #().

PBBoundMethod >> value: anArgument
  ^ self _call: (name , ':') asSymbol arguments: { anArgument }.

"The method called with anArgument and the keywords aDictionary (keyword without its colon -> value)."
PBBoundMethod >> value: anArgument keywords: aDictionary
  | keys selector |
  keys := aDictionary keys asArray.
  keys do: [:each |
    ((each isString and: [each isSymbol not]) and: [each notEmpty and: [(each includes: $:) not]]) ifFalse: [
      ^ PBValidationError signal: 'A keyword of value:keywords: is a non-empty String without a colon, not '
        , each printString]].
  keys := PBRegistry _sortByCodePoint: keys.
  selector := name , ':'.
  keys do: [:each | selector := selector , each , ':'].
  ^ self _call: selector asSymbol arguments: { anArgument } , (keys collect: [:each | aDictionary at: each]).

PBBoundMethod >> _call: aSelector arguments: anArray
  ^ view _activeCopy _run: resolved call: (PBCall selector: aSelector arguments: anArray).

PBBoundMethod >> printOn: aStream
  aStream nextPutAll: 'PBBoundMethod('; nextPutAll: (PBCodec _pyRepr: name); nextPutAll: ' of '; print: view; nextPut: $).
