"-- declarations.st: the declarations of S1-D, descriptors, intents, invariants and type declarations --

proto_db v2.0.0rc6 semantic/descriptors.py (Field, Enum, Computed, Aggregate, Relation, Role, RelationTo,
Invariant, intent, Validity: :176-219, :342-834) and semantic/classes.py (the checks of a semantic class and of an
Extension, :104-192, :249-293), in the Smalltalk declaration spelling the maintainer approved (rc6 parity phase 2,
spelling section S1-D, decision P2-11). A computed attribute whose expression reads only its record's own
fields is evaluated when read (evaluate.st, phase 3 Task 7); one that navigates a role, and an aggregate, are
refused until phase 3 Task 12b (P2-15); a computed value defined in Python is refused (P3-4).

A module's extension class answers, beside S1's extends and parents (extensions.st):

  typeName      instead of extends: a type declaration (Python's semantic class); a subclass of PBRelationship
                declares a relationship type. Its registry name is the type name
  supertypes    an Array of type names, a type declaration's supertypes and registry parents
  entity        an Array of Associations (or a Dictionary) of the entity fields, keyed by the catalog's names of
                Python's dunders: meaning label help synonyms key certification abstract disjoint_with complete
                identified validity (a PBValidity); a String label or help means {'und' -> text} (R267)
  descriptors   an Array, in declaration order, of descriptors, intents (PBIntent) and invariants (PBInvariant):
                the descriptors and intents give the catalog's elements in that order, the invariants follow
                in their own order (Python's __constraints__)

The classes, each validated when it is built, as Python validates the same arguments, with Python's texts
('<where>: <detail>'; the where names the descriptor as Python's own _where names a named one, Field 'number',
since a Smalltalk descriptor is named when it is built):

  PBFieldDescriptor named: aName type: aKindOrEnum [with: options]      Field (a stored attribute)
  PBComputedDescriptor named: aName expression: aTextOrTree [with: ...]  Computed (a text or a tree; a block is
                                                                        refused: proto_db's callable Computed
                                                                        is Python-only, R276)
  PBComputedDescriptor named: aName languages: #('python') with: options a Computed defined in Python: its catalog
                                                                        item, not its value (S3-P, P3-11)
  PBAggregateDescriptor named: aName with: options (over is required)   Aggregate
  PBRelationDescriptor named: aName target: aType with: options          Relation (cardinality is required)
  PBRoleDescriptor named: aName target: aType [with: options]            Role
  PBRelationToDescriptor named: aName target: aType with: options        RelationTo (role is required)
  PBEnum values: anArray [with: options]                                 Enum (name, enforced, meaning)
  PBValidity default | start:end:kind: | with: options                   Validity
  PBInvariant expression: aTextOrTree with: options                      Invariant (meaning is required)
  PBIntent named: aName with: options do: aBlock                         intent (meaning is required)

Options are an Array of Associations (or a Dictionary), keyed by Python's keyword names ('unknown_allowed',
'index_by', 'commutes_with', ...); a keyword given twice is refused. A value type is the catalog's value kind
('decimal', 'date', ..., R268) or a PBEnum; a target is a type name or a type declaration class (an extension
class answering typeName). A map value (a label, help, ext, an example) is a Dictionary or a non-empty Array of
Associations; a canonical value inside one (a default, an ext value) is a canonical value of PBCodec (a map in it
is a PBFrozenDict).

  aDescriptor element              the catalog item it contributes (a PBItemMap in rc6's order): its name, the
                                   fields it states, none at its default, then its semantic fields
                                   (descriptors.py _Descriptor.element)
  aDescriptor valueFor: aRecord    what a lookup that reaches it answers (descriptors.py value, resolution.py
                                   _bound): a Field's default, or PBResolution undeclared when it states none (the
                                   lookup goes on, R150); nil for the three ends; a computed or an aggregate
                                   refuses with PBNotSupportedError (P2-15)
  aDescriptor valueFor: aRecord registryName: aName registry: aRegistry running: anArray
                                   what reading it answers: valueFor:, but a computed attribute reading only
                                   aRecord's own fields is evaluated (Task 7; a cycle is PBValidationError), one
                                   defined in Python refuses (P3-4), the others refuse (P2-15)
  anInvariant element: aScope      the Constraint item with the scope its module's composition infers
  anIntent element                 the Intent item

An intent is a method whose block follows S1's argument rule: [:this | ...] for no parameter, [:this :arg | ...]
or [:this :arg :keywords | ...] for one, [:this :arg :keywords | ...] for more (the first parameter's argument in
arg, the others in the Dictionary). Through a view its arguments are bound first (PBIntent >> bind:, proto_db's
inspect.Signature.bind with its texts, classes.py:441-451), then it is refused as proto_db refuses a call off a
semantic session (classes.py:454-466): PBUserError 'The intent <name> of <type name> is invoked on a version obtained from a
SemanticSession; this version was not'. Running an intent is phase 5.

PBInvariant is first declared by exprtext.st for nameOf:. It is declared again here with its instance variables,
and its class-side nameOf: is defined again after that declaration, since protoST drops a class's methods when a
declaration changes its superclass (tests/unit/invariant_redeclaration.st).

PBDeclarationChecks holds the checks the compiler of extension classes (extensions.st, PBExtension class >>
declarationFor:) applies to the parts of S1-D: the entity fields (classes.py _check_semantic), the period fields
of validity (_period_fields), the element names (_check_elements) and the refusals of a semantic class
(prepare_semantic_class)."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/codec'.
Import from: 'protobase/records'.
Import from: 'protobase/resolution'.
Import from: 'protobase/modreg'.
Import from: 'protobase/exprtext'.
Import from: 'protobase/extensions'.

Object subclass: #PBDeclarationChecks.
Object subclass: #PBDescriptor instanceVariableNames: 'name semantic fields extra'.
PBDescriptor subclass: #PBFieldDescriptor.
PBDescriptor subclass: #PBComputedDescriptor.
PBComputedDescriptor subclass: #PBAggregateDescriptor.
PBDescriptor subclass: #PBEndDescriptor.
PBEndDescriptor subclass: #PBRelationDescriptor.
PBEndDescriptor subclass: #PBRoleDescriptor.
PBEndDescriptor subclass: #PBRelationToDescriptor.
Object subclass: #PBEnum instanceVariableNames: 'values name enforced meaning'.
Object subclass: #PBValidity instanceVariableNames: 'start end kind'.
Object subclass: #PBInvariant instanceVariableNames: 'name tree spec'.
Object subclass: #PBIntent instanceVariableNames: 'name spec block origin'.
PBExtension subclass: #PBRelationship.

"The name of an unnamed invariant (exprtext.st PBExpressionText invariantNameOf:), defined again after the
 declaration above."
PBInvariant class >> nameOf: aTree
  ^ PBExpressionText invariantNameOf: aTree.

"=== PBDeclarationChecks: the shared checks (descriptors.py :73-245) ================================="

"The catalog's value kinds a Field's value_type names, in the order of descriptors.py VALUE_TYPES (R268)."
PBDeclarationChecks class >> valueKinds
  ^ #('bool' 'int' 'decimal' 'str' 'bytes' 'float' 'date' 'time' 'datetime' 'timedelta' 'uuid' 'list' 'tuple' 'map').

"descriptors.py _SEMANTIC_KEYS: the semantic keywords of a descriptor, in the catalog's order."
PBDeclarationChecks class >> semanticKeys
  ^ #('meaning' 'label' 'help' 'group' 'order' 'synonyms' 'examples' 'caveats' 'sensitivity' 'certification'
      'deprecated' 'ext').

PBDeclarationChecks class >> sensitivities
  ^ #('internal' 'personal' 'public' 'secret').

PBDeclarationChecks class >> bindings
  ^ #('identity' 'lineage' 'version').

PBDeclarationChecks class >> onDelete
  ^ #('cascade' 'restrict' 'unlink').

PBDeclarationChecks class >> ruleLevels
  ^ #('described' 'warned' 'audited').

"descriptors.py PAIR_CARDINALITIES: a relation spelling -> { this end. the inverse end }."
PBDeclarationChecks class >> pairCardinalities
  ^ { 'many-to-many' -> #('many' 'many'). 'many-to-one' -> #('one' 'many').
      'one-to-many' -> #('many' 'one'). 'one-to-one' -> #('one' 'one') }.

PBDeclarationChecks class >> cardinalityForms
  ^ '''one'', ''many'', ''0..1'', ''1..*'', ''n..m'' (0 <= n <= m, m >= 2) or ''n..*'' (n >= 2)'.

"classes.py PRIMITIVES (catalog/atoms.py RESERVED_INTENT_NAMES): no intent takes these names."
PBDeclarationChecks class >> reservedIntentNames
  ^ #('create' 'link' 'relate' 'unlink' 'update').

"The entity fields an extension class's entity may state (classes.py _check_semantic's dunders, by their
 catalog names), in the catalog's order (compose.py _DUNDER_FIELDS)."
PBDeclarationChecks class >> entityKeys
  ^ #('meaning' 'label' 'help' 'synonyms' 'key' 'certification' 'abstract' 'disjoint_with' 'complete'
      'identified' 'validity').

"The entity fields stated only when true or non-empty (compose.py _STATED_WHEN_SET)."
PBDeclarationChecks class >> statedWhenSet
  ^ #('abstract' 'disjoint_with' 'complete' 'identified').

"Certified (descriptors.py:221-224): the certification text 'certified by <by> on <on>' (the catalog's
 certification is a text)."
PBDeclarationChecks class >> certifiedBy: aName on: aDate
  ^ 'certified by ' , (self text: 'Certified, by' value: aName) , ' on ' , (self text: 'Certified, on' value: aDate).

PBDeclarationChecks class >> invalid: aWhere detail: aDetail
  ^ PBValidationError signal: aWhere , ': ' , aDetail.

PBDeclarationChecks class >> repr: aValue
  ^ PBCodec _pyRepr: aValue.

PBDeclarationChecks class >> isText: aValue
  ^ aValue isClassObject not and: [aValue isString and: [aValue isSymbol not]].

PBDeclarationChecks class >> isBool: aValue
  ^ aValue == true or: [aValue == false].

PBDeclarationChecks class >> isInt: aValue
  ^ aValue isClassObject not and: [aValue isInteger].

"Python's list or tuple: an Array or an OrderedCollection."
PBDeclarationChecks class >> isList: aValue
  ^ aValue isClassObject not and: [(aValue isKindOf: Array) or: [aValue isKindOf: OrderedCollection]].

"A map: a Dictionary, or a non-empty Array of Associations."
PBDeclarationChecks class >> isMap: aValue
  aValue isClassObject ifTrue: [^ false].
  (aValue isKindOf: Dictionary) ifTrue: [^ true].
  ^ (aValue isKindOf: Array) and: [aValue notEmpty and: [aValue allSatisfy: [:each | each isClassObject not and: [each isKindOf: Association]]]].

"The pairs of the map aMap, in order, as an Array of fresh Associations: an Array of Associations in its order, a
 PBItemMap in its own, a plain Dictionary (which has none) in code-point order of its keys (PBItemMap keysOf:,
 decision P3-12)."
PBDeclarationChecks class >> pairsOf: aMap
  (aMap isKindOf: Dictionary) ifTrue: [^ (PBItemMap keysOf: aMap) asArray collect: [:each | each -> (aMap at: each)]].
  ^ aMap collect: [:each | each key -> each value].

"Python's truth value: nil, false, 0, an empty String or collection are false."
PBDeclarationChecks class >> truthy: aValue
  aValue isNil ifTrue: [^ false].
  aValue == false ifTrue: [^ false].
  aValue isClassObject ifTrue: [^ true].
  aValue isNumber ifTrue: [^ aValue ~= 0].
  (aValue isString or: [aValue isKindOf: Collection]) ifTrue: [^ aValue notEmpty].
  (aValue isKindOf: Association) ifTrue: [^ true].
  ((aValue isKindOf: PBFrozenDict) or: [aValue isKindOf: _PBSequence]) ifTrue: [^ aValue size > 0].
  ^ true.

"_text: aValue when it is a non-empty String, else '<where>: a non-empty str, not <repr>'."
PBDeclarationChecks class >> text: aWhere value: aValue
  ((self isText: aValue) and: [aValue notEmpty]) ifFalse: [
    ^ self invalid: aWhere detail: 'a non-empty str, not ' , (self repr: aValue)].
  ^ aValue.

PBDeclarationChecks class >> bool: aWhere value: aValue
  (self isBool: aValue) ifFalse: [^ self invalid: aWhere detail: 'a bool, not ' , (self repr: aValue)].
  ^ aValue.

"_names: a list of non-empty Strings, each once, as a fresh Array."
PBDeclarationChecks class >> names: aWhere value: aValue
  | out |
  (self isList: aValue) ifFalse: [^ self invalid: aWhere detail: 'a list of names, not ' , (self repr: aValue)].
  out := (1 to: aValue size) asArray collect: [:i |
    self text: aWhere , '[' , (i - 1) printString , ']' value: (aValue asArray at: i)].
  out asSet size = out size ifFalse: [
    ^ self invalid: aWhere detail: (self repr: out) , ' names one item twice'].
  ^ out.

"language_map: a String is {'und' -> text} (R267); a map gives its languages."
PBDeclarationChecks class >> languageMap: aWhere value: aValue
  | out |
  (self isText: aValue) ifTrue: [
    out := PBItemMap new.
    out at: 'und' put: (self text: aWhere value: aValue).
    ^ out].
  ((self isMap: aValue) and: [(self pairsOf: aValue) notEmpty]) ifFalse: [
    ^ self invalid: aWhere detail: 'a str or a dict from language tag to text, not ' , (self repr: aValue)].
  out := PBItemMap new.
  (self pairsOf: aValue) do: [:pair |
    out at: (self text: aWhere , ' (a language tag)' value: pair key)
      put: (self text: aWhere , '[' , (self repr: pair key) , ']' value: pair value)].
  ^ out.

"_canonical: the canonical form of aValue, which may not be UNKNOWN or NO_VALUE nor hold an atom."
PBDeclarationChecks class >> canonical: aWhere value: aValue
  | value |
  (aValue == PBUnknown default or: [aValue == PBNoValue default]) ifTrue: [
    ^ self invalid: aWhere detail: 'a catalogued value is never ' , (self repr: aValue)
      , ': a writer stores it in a field that declares unknown_allowed'].
  value := [PBCodec canonical: aValue] on: PBValidationError do: [:e |
    e class == PBValidationError ifFalse: [e pass].
    self invalid: aWhere detail: e messageText].
  (self holdsAtom: value) ifTrue: [
    ^ self invalid: aWhere detail: 'a catalogued value holds no atoms or identity handles'].
  ^ value.

PBDeclarationChecks class >> holdsAtom: aValue
  | stack |
  (PBDefinition _atomIn: aValue) isNil ifFalse: [^ true].
  stack := OrderedCollection with: aValue.
  [stack isEmpty] whileFalse: [
    | item |
    item := stack removeLast.
    (item isClassObject not and: [item isKindOf: PBMutableObject]) ifTrue: [^ true].
    (item isClassObject not and: [item isKindOf: _PBSequence]) ifTrue: [stack addAll: item asArray].
    (item isClassObject not and: [item isKindOf: PBFrozenDict]) ifTrue: [
      item keysAndValuesDo: [:k :v | stack add: k; add: v]]].
  ^ false.

"The options anArray (an Array of Associations, a Dictionary or nil) as a Dictionary; aWhere names the
 declaration in a refusal (an option that is not an Association, or a keyword given twice)."
PBDeclarationChecks class >> options: anOptions where: aWhere
  | out |
  out := PBItemMap new.
  anOptions isNil ifTrue: [^ out].
  (anOptions isClassObject not and: [anOptions isKindOf: Dictionary]) ifTrue: [
    anOptions keysAndValuesDo: [:k :v | out at: k put: v].
    ^ out].
  ((self isList: anOptions) and: [anOptions allSatisfy: [:each | each isClassObject not and: [each isKindOf: Association]]])
    ifFalse: [
      ^ self invalid: aWhere detail: 'the options are an Array of Associations (keyword -> value), not '
        , (self repr: anOptions)].
  anOptions do: [:each |
    (out includesKey: each key) ifTrue: [
      ^ self invalid: aWhere detail: 'the keyword ' , (self repr: each key) , ' is given twice'].
    out at: each key put: each value].
  ^ out.

"The keys of aDictionary not among anArray (the keywords a declaration takes), sorted by code point."
PBDeclarationChecks class >> unknownKeysOf: aDictionary among: anArray
  ^ PBRegistry _sortByCodePoint: ((aDictionary keys asArray reject: [:each | anArray includes: each])
    collect: [:each | (self isText: each) ifTrue: [each] ifFalse: [each printString]]).

"semantic_fields (descriptors.py:176-218): the catalog fields of the semantic keywords of anOptions (the keys
 not in ownKeys), checked, without those at their default; an unknown keyword is refused."
PBDeclarationChecks class >> semanticFields: aWhere from: anOptions own: ownKeys
  | unknown out |
  unknown := self unknownKeysOf: anOptions among: ownKeys , self semanticKeys.
  unknown isEmpty ifFalse: [
    ^ self invalid: aWhere detail: 'unknown semantic keywords ' , (self repr: unknown) , '; they are '
      , (self repr: self semanticKeys)].
  out := PBItemMap new.
  self semanticKeys do: [:key |
    (anOptions includesKey: key) ifTrue: [
      | value here |
      value := anOptions at: key.
      here := aWhere , ', ' , key.
      (#('meaning' 'group' 'caveats' 'certification') includes: key) ifTrue: [
        out at: key put: (self text: here value: value)].
      (#('label' 'help') includes: key) ifTrue: [out at: key put: (self languageMap: here value: value)].
      key = 'order' ifTrue: [
        ((self isInt: value) and: [(self isBool: value) not]) ifFalse: [
          ^ self invalid: here detail: 'an int, not ' , (self repr: value)].
        out at: key put: value].
      key = 'synonyms' ifTrue: [
        (self truthy: value) ifTrue: [out at: key put: (self names: here value: value)]].
      key = 'examples' ifTrue: [
        (self isList: value) ifFalse: [
          ^ self invalid: here detail: 'a list of values, not ' , (self repr: value)].
        value isEmpty ifFalse: [
          out at: key put: ((1 to: value size) asArray collect: [:i |
            self canonical: here , '[' , (i - 1) printString , ']' value: (value asArray at: i)])]].
      key = 'sensitivity' ifTrue: [
        ((self isText: value) and: [self sensitivities includes: value]) ifFalse: [
          ^ self invalid: here detail: (self repr: value) , ' is not one of ' , (self repr: self sensitivities)].
        value = 'internal' ifFalse: [out at: key put: value]].
      key = 'deprecated' ifTrue: [
        (self bool: here value: value) ifTrue: [out at: key put: true]].
      key = 'ext' ifTrue: [
        | pairs map |
        (value isClassObject not and: [(value isKindOf: Dictionary) or: [(self isMap: value)
            or: [(value isKindOf: Array) and: [value isEmpty]]]]) ifFalse: [
          ^ self invalid: here detail: 'a dict from str to a value, not ' , (self repr: value)].
        pairs := (value isKindOf: Array) & value isEmpty ifTrue: [#()] ifFalse: [self pairsOf: value].
        (pairs allSatisfy: [:pair | self isText: pair key]) ifFalse: [
          ^ self invalid: here detail: 'a dict from str to a value, not ' , (self repr: value)].
        pairs isEmpty ifFalse: [
          map := PBItemMap new.
          pairs do: [:pair |
            map at: pair key put: (self canonical: here , '[' , (self repr: pair key) , ']' value: pair value)].
          out at: key put: map]]]].
  ^ out.

"expression_tree (descriptors.py:227-244): a text parsed (R277), a tree checked and copied; a block is refused
 (proto_db's callable Computed is Python-only, R276), and so is anything else."
PBDeclarationChecks class >> expressionTree: aWhere value: anExpression
  (self isText: anExpression) ifTrue: [
    ^ [PBExpressionText parse: anExpression] on: PBValidationError do: [:e |
      self invalid: aWhere detail: e messageText]].
  (self isList: anExpression) ifTrue: [
    [PBExpressionText check: anExpression] on: PBValidationError do: [:e |
      ^ self invalid: aWhere detail: e messageText].
    ^ self copyTree: anExpression].
  (anExpression isClassObject not and: [anExpression isKindOf: BlockClosure]) ifTrue: [
    ^ self invalid: aWhere detail: 'an expression text or tree, not a block: a block is not catalogued (proto_db '
      , 'catalogues a callable Computed as Python-only, R276), so a computed value is an expression text or tree'].
  ^ self invalid: aWhere detail: 'an expression text or tree, not ' , (self repr: anExpression).

"A copy of the checked tree aTree, every node a fresh Array (a const node's value is kept)."
PBDeclarationChecks class >> copyTree: aTree
  | root stack |
  root := Array withAll: aTree.
  stack := OrderedCollection with: root.
  [stack isEmpty] whileFalse: [
    | node |
    node := stack removeLast.
    node first = 'const' ifFalse: [
      2 to: node size do: [:k |
        | child |
        child := node at: k.
        (self isList: child) ifTrue: [
          child := Array withAll: child.
          node at: k put: child.
          stack addLast: child]]]].
  ^ root.

"aString split on aCharacter, empty parts kept (Python's str.split)."
PBDeclarationChecks class >> split: aString on: aCharacter
  | out current |
  out := OrderedCollection new.
  current := WriteStream on: String new.
  aString do: [:ch |
    ch = aCharacter
      ifTrue: [out addLast: current contents. current := WriteStream on: String new]
      ifFalse: [current nextPut: ch]].
  out addLast: current contents.
  ^ out asArray.

"catalog/model.py cardinality_bounds: { lower. upper or nil } of a cardinality spelling, or nil."
PBDeclarationChecks class >> boundsOf: aValue
  | parts lower upper |
  (self isText: aValue) ifFalse: [^ nil].
  aValue = 'one' ifTrue: [^ #(1 1)].
  aValue = '0..1' ifTrue: [^ #(0 1)].
  aValue = 'many' ifTrue: [^ { 0. nil }].
  aValue = '1..*' ifTrue: [^ { 1. nil }].
  parts := self split: aValue on: $..
  (parts size = 3 and: [(parts at: 2) isEmpty]) ifFalse: [^ nil].
  lower := self _boundNumber: parts first.
  lower isNil ifTrue: [^ nil].
  parts last = '*' ifTrue: [^ lower >= 2 ifTrue: [{ lower. nil }] ifFalse: [nil]].
  upper := self _boundNumber: parts last.
  upper isNil ifTrue: [^ nil].
  ^ (lower <= upper and: [upper >= 2]) ifTrue: [{ lower. upper }] ifFalse: [nil].

"An integer written 0 or [1-9][0-9]* (ASCII digits), or nil."
PBDeclarationChecks class >> _boundNumber: aString
  aString isEmpty ifTrue: [^ nil].
  (aString allSatisfy: [:ch | ch asInteger between: 48 and: 57]) ifFalse: [^ nil].
  (aString size > 1 and: [aString first = $0]) ifTrue: [^ nil].
  ^ aString asNumber.

"end_cardinality and collection_cardinality (descriptors.py:73-86)."
PBDeclarationChecks class >> collectionCardinality: aWhere value: aValue
  | bounds |
  bounds := self boundsOf: aValue.
  bounds isNil ifTrue: [
    ^ self invalid: aWhere detail: (self repr: aValue) , ' is not an end cardinality: ' , self cardinalityForms].
  bounds last = 1 ifTrue: [
    ^ self invalid: aWhere detail: (self repr: aValue)
      , ' holds one target; this end holds a collection (''many'', ''1..*'' or a bound)'].
  ^ aValue.

"pair_cardinalities: { this end. the inverse end } of '<inverse>-to-<this>', or nil."
PBDeclarationChecks class >> pairOf: aValue
  | index other this |
  (self isText: aValue) ifFalse: [^ nil].
  (aValue occurrencesOfString: '-to-') = 1 ifFalse: [^ nil].
  index := aValue findString: '-to-'.
  other := aValue copyFrom: 1 to: index - 1.
  this := aValue copyFrom: index + 4 to: aValue size.
  ((self boundsOf: other) isNil or: [(self boundsOf: this) isNil]) ifTrue: [^ nil].
  ^ { this. other }.

"_type_name: a type name, or the typeName of a type declaration class."
PBDeclarationChecks class >> typeName: aWhere value: aTarget
  aTarget isClassObject ifTrue: [
    ((PBExtension _isExtensionClass: aTarget) and: [PBTypeRegistry isValidName: aTarget typeName]) ifFalse: [
      ^ self invalid: aWhere detail: 'the class ' , aTarget name
        , ' is not a type declaration (an extension class answering typeName)'].
    ^ aTarget typeName].
  (PBTypeRegistry isValidName: aTarget) ifFalse: [
    ^ self invalid: aWhere detail: 'a type name such as ''acme.sales.Order'' or a type declaration class, not '
      , (self repr: aTarget)].
  ^ aTarget.

"=== the entity fields, validity and elements of an extension class (classes.py) ==================="

"_check_semantic (classes.py:104-142): the entity fields anEntity (an Array of Associations or a Dictionary, as an
 extension class's entity answers them) checked and normalized into a Dictionary: texts, language maps (R267),
 Arrays of names, booleans, the validity item; an unknown key is refused."
PBDeclarationChecks class >> entityFields: aWhere declared: anEntity
  | anOptions order unknown out |
  anOptions := self options: anEntity where: aWhere , ': entity'.
  "Checked in the order they are declared (an Array of Associations), as _check_semantic checks the class dict's;
   a Dictionary has no declared order, and is checked in entityKeys order."
  order := (anEntity isClassObject not and: [anEntity isKindOf: Dictionary])
    ifTrue: [self entityKeys]
    ifFalse: [(anEntity ifNil: [#()]) collect: [:each | each key]].
  unknown := self unknownKeysOf: anOptions among: self entityKeys.
  unknown isEmpty ifFalse: [
    ^ self invalid: aWhere detail: 'unknown entity keywords ' , (self repr: unknown) , '; they are '
      , (self repr: self entityKeys)].
  out := PBItemMap new.
  order do: [:key |
    (anOptions includesKey: key) ifTrue: [
      | value here |
      value := anOptions at: key.
      here := aWhere , ': ' , key.
      (#('meaning' 'certification') includes: key) ifTrue: [out at: key put: (self text: here value: value)].
      (#('label' 'help') includes: key) ifTrue: [out at: key put: (self languageMap: here value: value)].
      (#('synonyms' 'key') includes: key) ifTrue: [out at: key put: (self names: here value: value)].
      (#('abstract' 'complete' 'identified') includes: key) ifTrue: [out at: key put: (self bool: here value: value)].
      key = 'validity' ifTrue: [
        (value isClassObject not and: [value isKindOf: PBValidity]) ifFalse: [
          ^ self invalid: here detail: 'a PBValidity (PBValidity start:end:kind:), not ' , (self repr: value)].
        out at: key put: value item].
      key = 'disjoint_with' ifTrue: [
        | names |
        names := self names: here value: value.
        names do: [:each |
          (PBTypeRegistry isValidName: each) ifFalse: [
            ^ self invalid: here detail: (self repr: each) , ' is not a type name']].
        out at: key put: names]]].
  ^ out.

"The constraints anArray (PBInvariants), checked: no two named alike (classes.py:130-139)."
PBDeclarationChecks class >> constraints: aWhere from: anArray
  | names |
  names := anArray collect: [:each | each name].
  names asSet size = names size ifFalse: [
    ^ self invalid: aWhere , ': constraints' detail: 'two constraints are named alike (' , (self repr: names) , ')'].
  ^ anArray.

"_period_fields (classes.py:145-165): aDefinitions (an OrderedCollection of name -> PBDefinition) gains the two
 stored fields of aValidityItem unless it declares them, each a Field of the period's kind."
PBDeclarationChecks class >> periodFields: aWhere validity: aValidityItem into: aDefinitions module: aModuleName registryName: aRegistryName
  | kind created |
  aValidityItem isNil ifTrue: [^ aDefinitions].
  kind := aValidityItem at: 'kind'.
  created := (PBValidity start: (aValidityItem at: 'start') end: (aValidityItem at: 'end') kind: kind) fields.
  { aValidityItem at: 'start'. aValidityItem at: 'end' } do: [:fieldName |
    | found |
    found := aDefinitions detect: [:each | each key = fieldName] ifNone: [nil].
    found isNil
      ifTrue: [
        PBExtensionDeclaration _checkDefinitionName: fieldName
          where: (PBModuleDeclaration _where: aModuleName registryName: aRegistryName).
        aDefinitions addLast: fieldName -> (PBDefinition descriptor: (created at: fieldName))]
      ifFalse: [
        | value |
        value := found value value.
        (found value kind == #descriptor and: [(value isKindOf: PBFieldDescriptor) and: [value valueType = kind]])
          ifFalse: [
            ^ self invalid: aWhere detail: 'validity names ' , (self repr: fieldName)
              , ' as a bound of its period, a field of kind ' , (self repr: kind) , ' (a ' , kind , '), and the class declares '
              , (self repr: fieldName) , ' otherwise (' , (self repr: value) , '); declare it as PBFieldDescriptor named: '
              , (self repr: fieldName) , ' type: ' , (self repr: kind) , ', or leave it out and PBValidity declares it']]].
  ^ aDefinitions.

"=== PBDescriptor ============================================================"

"The shared part of the descriptors (descriptors.py _Descriptor): a name, the checked semantic fields, the
 fields of the catalog item the descriptor states, and the state its kind keeps (extra)."
PBDescriptor class >> new
  ^ PBUserError signal: 'A descriptor is built by its class-side constructor (PBFieldDescriptor named:type:, ...)'.

"Python's name of the descriptor class (Field, Computed, ...): the where of its refusals and the class a
 resolution hit names."
PBDescriptor class >> pythonName
  ^ self subclassResponsibility.

"The where of a descriptor named aName: 'Field ''number''' (descriptors.py _where)."
PBDescriptor class >> where: aName
  ^ self pythonName , ' ' , (PBDeclarationChecks repr: aName).

"aName checked as the name of a descriptor: a non-empty String."
PBDescriptor class >> _checkName: aName
  ((PBDeclarationChecks isText: aName) and: [aName notEmpty]) ifFalse: [
    ^ PBDeclarationChecks invalid: self pythonName
      detail: 'a descriptor is named by named:, a non-empty str, not ' , (PBDeclarationChecks repr: aName)].
  ^ aName.

PBDescriptor class >> _name: aName semantic: aSemantic fields: aFields extra: anExtra
  ^ self basicNew _setName: aName semantic: aSemantic fields: aFields extra: anExtra.

PBDescriptor >> _setName: aName semantic: aSemantic fields: aFields extra: anExtra
  "Runs once, on a fresh instance."
  name isNil ifFalse: [^ PBUserError signal: 'A descriptor is immutable'].
  name := aName.
  semantic := aSemantic.
  fields := aFields.
  extra := anExtra.
  ^ self.

PBDescriptor >> name
  ^ name.

PBDescriptor >> pythonName
  ^ self class pythonName.

"The catalog item (descriptors.py element): name, the fields it states, then the semantic fields; a fresh
 PBItemMap in that order (decision P3-12)."
PBDescriptor >> element
  | out |
  out := PBItemMap new.
  out at: 'name' put: name.
  fields keysAndValuesDo: [:k :v | out at: k put: (PBCatalogItems copy: v)].
  semantic keysAndValuesDo: [:k :v | out at: k put: (PBCatalogItems copy: v)].
  ^ out.

"What a lookup that reaches it answers for aRecord, which does not hold the attribute."
PBDescriptor >> valueFor: aRecord
  ^ self subclassResponsibility.

"What reading it answers for aRecord, found for aRegistryName under aRegistry, while the computed attributes
 aRunning lists (pairs { record. name }) are being evaluated: valueFor:, but for a descriptor that evaluates."
PBDescriptor >> valueFor: aRecord registryName: aRegistryName registry: aRegistry running: aRunning
  ^ self valueFor: aRecord.

"As valueFor:registryName:registry:running:, the attributes the expression reads resolved with the implicit
 parents aBlockOrNil (PBResolution resolve:in:registry:implicit:)."
PBDescriptor >> valueFor: aRecord registryName: aRegistryName registry: aRegistry implicit: aBlockOrNil running: aRunning
  ^ self valueFor: aRecord registryName: aRegistryName registry: aRegistry running: aRunning.

"Whether reading its value evaluates an expression (a computed attribute or an aggregate: phase 3, P2-15)."
PBDescriptor >> evaluates
  ^ false.

"Whether it is a participant role (descriptors.py Role)."
PBDescriptor >> isParticipant
  ^ false.

"Whether it is a maintained aggregate (compose.py _maintained)."
PBDescriptor >> isMaintainedAggregate
  ^ false.

"The named enumeration item its Field declares (a Dictionary), or nil."
PBDescriptor >> enumerationItem
  ^ nil.

PBDescriptor >> = other
  ^ (other isClassObject not and: [other class == self class]) and: [self element = other element].

PBDescriptor >> hash
  ^ name hash.

PBDescriptor >> printOn: aStream
  aStream nextPutAll: self class name; nextPut: $(; nextPutAll: (PBDeclarationChecks repr: name); nextPut: $).

"=== PBFieldDescriptor (descriptors.py Field, :413-469) ==========================="

PBFieldDescriptor class >> pythonName
  ^ 'Field'.

PBFieldDescriptor class >> named: aName type: aType
  ^ self named: aName type: aType with: nil.

"A stored attribute of the value type aType (a value kind or a PBEnum), with the options required default unit
 indexed unknown_allowed transitions and the semantic keywords."
PBFieldDescriptor class >> named: aName type: aType with: anOptions
  | where options semantic out extra enumeration values default |
  where := self where: (self _checkName: aName).
  options := PBDeclarationChecks options: anOptions where: where.
  semantic := PBDeclarationChecks semanticFields: where from: options
    own: #('required' 'default' 'unit' 'indexed' 'unknown_allowed' 'transitions').
  out := PBItemMap new.
  out at: 'kind' put: 'field'.
  extra := PBItemMap new.
  enumeration := nil.
  values := nil.
  (aType isClassObject not and: [aType isKindOf: PBEnum])
    ifTrue: [
      out at: 'value_type' put: 'str'.
      values := aType values.
      enumeration := aType item]
    ifFalse: [
      ((PBDeclarationChecks isText: aType) and: [PBDeclarationChecks valueKinds includes: aType]) ifFalse: [
        ^ PBDeclarationChecks invalid: where detail: 'value_type is one of '
          , (PBDeclarationChecks repr: PBDeclarationChecks valueKinds) , ' or a PBEnum, not '
          , (PBDeclarationChecks repr: aType)].
      out at: 'value_type' put: aType].
  #('required' 'indexed' 'unknown_allowed') do: [:flag |
    PBDeclarationChecks bool: where , ', ' , flag value: (options at: flag ifAbsent: [false])].
  (options includesKey: 'unit') ifTrue: [
    PBDeclarationChecks text: where , ', unit' value: (options at: 'unit')].
  default := (options includesKey: 'default')
    ifTrue: [{ PBDeclarationChecks canonical: where , ', default' value: (options at: 'default') }]
    ifFalse: [nil].
  ((enumeration notNil and: [(enumeration at: 'enforced' ifAbsent: [false]) == true])
      and: [default notNil and: [(values includes: default first) not]]) ifTrue: [
    ^ PBDeclarationChecks invalid: where , ', default' detail: (PBDeclarationChecks repr: default first)
      , ' is not a value of the enforced enumeration ' , (PBDeclarationChecks repr: (enumeration at: 'name'))
      , ' ' , (PBDeclarationChecks repr: values)].
  values isNil ifFalse: [out at: 'values' put: values].
  enumeration isNil ifFalse: [out at: 'enumeration' put: (enumeration at: 'name')].
  (options at: 'transitions' ifAbsent: [nil]) notNil ifTrue: [
    out at: 'transitions' put: (self _lifecycle: where , ', transitions' value: (options at: 'transitions') values: values)].
  (options at: 'required' ifAbsent: [false]) ifTrue: [out at: 'required' put: true].
  default isNil ifFalse: [out at: 'default' put: default first].
  (options includesKey: 'unit') ifTrue: [out at: 'unit' put: (options at: 'unit')].
  (options at: 'indexed' ifAbsent: [false]) ifTrue: [out at: 'indexed' put: true].
  (options at: 'unknown_allowed' ifAbsent: [false]) ifTrue: [out at: 'unknown_allowed' put: true].
  extra at: 'default' put: default.
  extra at: 'enumeration' put: enumeration.
  ^ self _name: aName semantic: semantic fields: out extra: extra.

"_lifecycle and transitions_problem (descriptors.py:385-401, catalog/model.py:304-325): a Dictionary from a state
 to its successors, both in the order of the values."
PBFieldDescriptor class >> _lifecycle: aWhere value: aTransitions values: aValues
  | pairs rank out |
  (aValues isNil or: [aValues isEmpty]) ifTrue: [
    ^ PBDeclarationChecks invalid: aWhere
      detail: 'a lifecycle belongs to a stored field that declares its values (Enum(...))'].
  ((PBDeclarationChecks isMap: aTransitions) and: [(PBDeclarationChecks pairsOf: aTransitions) notEmpty]) ifFalse: [
    ^ PBDeclarationChecks invalid: aWhere
      detail: 'a lifecycle is a non-empty dict from a state to the list of the states an update may move it to'].
  pairs := PBDeclarationChecks pairsOf: aTransitions.
  pairs do: [:pair |
    | state successors |
    state := pair key.
    successors := pair value.
    ((PBDeclarationChecks isText: state) and: [aValues includes: state]) ifFalse: [
      ^ PBDeclarationChecks invalid: aWhere detail: 'the state ' , (PBDeclarationChecks repr: state)
        , ' is not a declared value ' , (PBDeclarationChecks repr: aValues)].
    (PBDeclarationChecks isList: successors) ifFalse: [
      ^ PBDeclarationChecks invalid: aWhere detail: 'the transitions of ' , (PBDeclarationChecks repr: state)
        , ' are a list of states, not ' , (PBDeclarationChecks repr: successors)].
    successors isEmpty ifTrue: [
      ^ PBDeclarationChecks invalid: aWhere detail: (PBDeclarationChecks repr: state)
        , ' lists no transition: a final state is one that is not a key of the lifecycle'].
    successors do: [:successor |
      ((PBDeclarationChecks isText: successor) and: [aValues includes: successor]) ifFalse: [
        ^ PBDeclarationChecks invalid: aWhere detail: (PBDeclarationChecks repr: state) , ' moves to '
          , (PBDeclarationChecks repr: successor) , ', which is not a declared value '
          , (PBDeclarationChecks repr: aValues)]].
    successors asSet size = successors size ifFalse: [
      ^ PBDeclarationChecks invalid: aWhere detail: (PBDeclarationChecks repr: state) , ' lists a state twice']].
  rank := [:v | aValues indexOf: v].
  "The states, then each state's transitions, in the order of the values (descriptors.py _lifecycle)."
  out := PBItemMap new.
  ((Array withAll: pairs) sorted: [:a :b | (rank value: a key) <= (rank value: b key)]) do: [:pair |
    out at: pair key put: ((Array withAll: pair value) sorted: [:a :b | (rank value: a) <= (rank value: b)]) asArray].
  ^ out.

"Its catalogued value type ('str' for a PBEnum)."
PBFieldDescriptor >> valueType
  ^ fields at: 'value_type'.

"{ the default } when it states one, else nil."
PBFieldDescriptor >> default
  ^ extra at: 'default'.

PBFieldDescriptor >> enumerationItem
  | item |
  item := extra at: 'enumeration'.
  ^ PBCatalogItems copy: item.

"Its default, or PBResolution undeclared when it states none (descriptors.py Field.value: the lookup goes on to
 the previous declaration's default, R150)."
PBFieldDescriptor >> valueFor: aRecord
  | default |
  default := extra at: 'default'.
  ^ default isNil ifTrue: [PBResolution undeclared] ifFalse: [default first].

"=== PBComputedDescriptor (descriptors.py Computed, :526-555) ======================"

PBComputedDescriptor class >> pythonName
  ^ 'Computed'.

PBComputedDescriptor class >> named: aName expression: anExpression
  ^ self named: aName expression: anExpression with: nil.

"A computed attribute: anExpression, a text or a tree, with the option unit and the semantic keywords."
PBComputedDescriptor class >> named: aName expression: anExpression with: anOptions
  | where options semantic tree out |
  where := self where: (self _checkName: aName).
  options := PBDeclarationChecks options: anOptions where: where.
  semantic := PBDeclarationChecks semanticFields: where from: options own: #('unit').
  tree := PBDeclarationChecks expressionTree: where , ', expression' value: anExpression.
  out := PBItemMap new.
  out at: 'kind' put: 'computed'.
  out at: 'expression' put: (PBItemMap new at: 'ast' put: tree; yourself).
  (options includesKey: 'unit') ifTrue: [
    out at: 'unit' put: (PBDeclarationChecks text: where , ', unit' value: (options at: 'unit'))].
  ^ self _name: aName semantic: semantic fields: out extra: (PBItemMap new at: 'tree' put: tree; yourself).

"A computed value defined in another language (spelling S3-P, decision P3-11): proto_db catalogues a Computed
 whose expression is a Python callable with languages ['python'] and no expression (descriptors.py Computed
 _fields, R276), and that item is what this declaration states, so a module whose Python version declares
 such a value has a Smalltalk version with the same catalog item. anArray names the languages and is exactly
 #('python'): proto_db defines no other. The options are unit and the semantic keywords. Reading the value is
 refused at evaluation (P3-4); describing it shows it as rc6 does."
PBComputedDescriptor class >> named: aName languages: anArray with: anOptions
  | where options semantic out |
  where := self where: (self _checkName: aName).
  options := PBDeclarationChecks options: anOptions where: where.
  semantic := PBDeclarationChecks semanticFields: where from: options own: #('unit').
  ((PBDeclarationChecks isList: anArray) and: [anArray asArray = #('python')]) ifFalse: [
    ^ PBDeclarationChecks invalid: where , ', languages'
      detail: 'a computed value defined in another language is catalogued with the languages [''python''], not '
        , (PBDeclarationChecks repr: anArray)].
  out := PBItemMap new.
  out at: 'kind' put: 'computed'.
  out at: 'languages' put: #('python').
  (options includesKey: 'unit') ifTrue: [
    out at: 'unit' put: (PBDeclarationChecks text: where , ', unit' value: (options at: 'unit'))].
  ^ self _name: aName semantic: semantic fields: out extra: (PBItemMap new at: 'tree' put: nil; yourself).

PBComputedDescriptor >> evaluates
  ^ true.

"The expression's tree (a copy), or nil for a computed value defined in Python."
PBComputedDescriptor >> tree
  | tree |
  tree := extra at: 'tree'.
  ^ tree isNil ifTrue: [nil] ifFalse: [PBDeclarationChecks copyTree: tree].

"Whether its value is defined in Python (catalogued with languages, no expression; S3-P)."
PBComputedDescriptor >> isPython
  ^ (extra at: 'tree') isNil.

"Whether its expression reads only fields of its own element: every attr a single step, and no aggregate, via,
 root or valid_at (which reach members or a period). The others wait for the reader of members (Task 12b)."
PBComputedDescriptor >> isElementLocal
  | stack |
  stack := OrderedCollection with: (extra at: 'tree').
  [stack isEmpty] whileFalse: [
    | node op |
    node := stack removeLast asArray.
    op := node first.
    op = 'attr' ifTrue: [node size = 2 ifFalse: [^ false]] ifFalse: [
    op = 'const' ifFalse: [
      ((PBExpressionText aggregateOperators includes: op) or: [#('via' 'root' 'valid_at') includes: op]) ifTrue: [^ false].
      stack addAll: node allButFirst]]].
  ^ true.

"Reading the value through a resolution without its record: refused (P2-15)."
PBComputedDescriptor >> valueFor: aRecord
  ^ self refuseEvaluationFor: nil.

"The value for aRecord (descriptors.py Computed.value): a computed value defined in Python is refused (P3-4); an
 expression that reads only aRecord's own fields is evaluated (rc6's _evaluate_guarded), an attribute aRecord
 does not hold read through aRegistry's definitions (PBResolution expressionValueOf:in:registry:running:); any
 other expression is refused until phase 3 Task 12b (P2-15). A computed attribute that reads itself, directly
 or through others, is PBValidationError, as rc6 has it."
PBComputedDescriptor >> valueFor: aRecord registryName: aRegistryName registry: aRegistry running: aRunning
  ^ self valueFor: aRecord registryName: aRegistryName registry: aRegistry implicit: nil running: aRunning.

"As valueFor:registryName:registry:running:, an attribute aRecord does not hold read with the implicit parents
 aBlockOrNil (PBResolution expressionValueOf:in:registry:implicit:running:)."
PBComputedDescriptor >> valueFor: aRecord registryName: aRegistryName registry: aRegistry implicit: aBlockOrNil running: aRunning
  | running |
  self isPython ifTrue: [
    ^ PBNotSupportedError signal: 'The computed attribute ' , (PBDeclarationChecks repr: name) , ' of '
      , (PBDeclarationChecks repr: aRegistryName) , ' is defined in Python; protoBaseST does not evaluate Python'].
  self isElementLocal ifFalse: [^ self refuseEvaluationFor: aRegistryName].
  (aRunning anySatisfy: [:each | (each at: 1) == aRecord and: [(each at: 2) = name]]) ifTrue: [
    ^ PBValidationError signal: 'The computed attribute ' , (PBDeclarationChecks repr: name)
      , ' reads itself, directly or through other computed attributes'].
  running := aRunning , { { aRecord. name } }.
  ^ PBExpressionEvaluator evaluate: (extra at: 'tree') element: aRecord
    reader: (PBExpressionReader cells: nil defaults: nil element: aRecord
      fallback: [:aHolder :anAttribute |
        PBResolution expressionValueOf: anAttribute in: aHolder registry: aRegistry implicit: aBlockOrNil
          running: running]).

"PBNotSupportedError naming the attribute and aRegistryName (the type it was found for; nil, read off a resolution
 by valueFor:, names none)."
PBComputedDescriptor >> refuseEvaluationFor: aRegistryName
  ^ PBNotSupportedError signal: 'The computed attribute ' , (PBDeclarationChecks repr: name)
    , (aRegistryName isNil ifTrue: [''] ifFalse: [' of ' , (PBDeclarationChecks repr: aRegistryName)])
    , ': evaluating an expression is not implemented in this version (not-done.md)'.

"=== PBAggregateDescriptor (descriptors.py Aggregate, :573-610) ======================"

PBAggregateDescriptor class >> pythonName
  ^ 'Aggregate'.

"An aggregate over a role: the options over (required), sum or count (exactly one), where, maintained, unit and
 the semantic keywords; the tree ['sum', over, ['attr', path...], where] or ['count', over, where]."
PBAggregateDescriptor class >> named: aName with: anOptions
  | here options semantic over count maintained sum condition tree out |
  here := self where: (self _checkName: aName).
  options := PBDeclarationChecks options: anOptions where: here.
  semantic := PBDeclarationChecks semanticFields: here from: options
    own: #('over' 'sum' 'count' 'where' 'maintained' 'unit').
  over := PBDeclarationChecks text: here , ', over' value: (options at: 'over' ifAbsent: [nil]).
  count := options at: 'count' ifAbsent: [false].
  maintained := options at: 'maintained' ifAbsent: [false].
  ((PBDeclarationChecks isBool: count) and: [PBDeclarationChecks isBool: maintained]) ifFalse: [
    ^ PBDeclarationChecks invalid: here detail: 'count and maintained are bool'].
  sum := options at: 'sum' ifAbsent: [nil].
  sum isNil = count not ifTrue: [
    ^ PBDeclarationChecks invalid: here detail: 'state exactly one of sum=<attribute> and count=True'].
  condition := (options at: 'where' ifAbsent: [nil]) isNil
    ifTrue: [nil]
    ifFalse: [PBDeclarationChecks expressionTree: here , ', where' value: (options at: 'where')].
  sum isNil
    ifFalse: [
      | path |
      path := PBDeclarationChecks split: (PBDeclarationChecks text: here , ', sum' value: sum) on: $..
      (path allSatisfy: [:each | each notEmpty]) ifFalse: [
        ^ PBDeclarationChecks invalid: here , ', sum' detail: (PBDeclarationChecks repr: sum) , ' is not an attribute path'].
      tree := { 'sum'. over. { 'attr' } , path }]
    ifTrue: [tree := { 'count'. over }].
  condition isNil ifFalse: [tree := tree , { condition }].
  tree := PBDeclarationChecks expressionTree: here value: tree.
  out := PBItemMap new.
  out at: 'kind' put: (maintained ifTrue: ['computed_stored'] ifFalse: ['computed']).
  out at: 'expression' put: (PBItemMap new at: 'ast' put: tree; yourself).
  (options includesKey: 'unit') ifTrue: [
    out at: 'unit' put: (PBDeclarationChecks text: here , ', unit' value: (options at: 'unit'))].
  ^ self _name: aName semantic: semantic fields: out
    extra: (PBItemMap new at: 'tree' put: tree; at: 'maintained' put: maintained; yourself).

PBAggregateDescriptor >> isMaintainedAggregate
  ^ (extra at: 'maintained') == true.

"An aggregate reads the members of a role: refused until phase 3 Task 12b (P2-15)."
PBAggregateDescriptor >> valueFor: aRecord registryName: aRegistryName registry: aRegistry running: aRunning
  ^ self refuseEvaluationFor: aRegistryName.

"=== the ends (descriptors.py _End, Relation, Role, RelationTo, :613-742) ==============="

"The role fields of an end (_End._role): target, inverse, ordered, index_by, binding, on_delete; answers a
 PBItemMap of the checked values."
PBEndDescriptor class >> _role: aWhere target: aTarget inverse: anInverse ordered: anOrdered indexBy: anIndexBy binding: aBinding onDelete: anOnDelete
  | out paths |
  out := PBItemMap new.
  out at: 'target' put: (PBDeclarationChecks typeName: aWhere , ', target' value: aTarget).
  out at: 'inverse' put: (anInverse isNil ifTrue: [nil] ifFalse: [PBDeclarationChecks text: aWhere , ', inverse' value: anInverse]).
  out at: 'ordered' put: (PBDeclarationChecks bool: aWhere , ', ordered' value: anOrdered).
  (PBDeclarationChecks isList: anIndexBy) ifFalse: [
    ^ PBDeclarationChecks invalid: aWhere , ', index_by'
      detail: 'a list of attribute paths, not ' , (PBDeclarationChecks repr: anIndexBy)].
  paths := PBDeclarationChecks names: aWhere , ', index_by' value: anIndexBy.
  paths do: [:path |
    ((PBDeclarationChecks split: path on: $.) allSatisfy: [:each | each notEmpty]) ifFalse: [
      ^ PBDeclarationChecks invalid: aWhere , ', index_by' detail: (PBDeclarationChecks repr: path) , ' is not an attribute path']].
  out at: 'index_by' put: paths.
  ((PBDeclarationChecks isText: aBinding) and: [PBDeclarationChecks bindings includes: aBinding]) ifFalse: [
    ^ PBDeclarationChecks invalid: aWhere , ', binding' detail: (PBDeclarationChecks repr: aBinding)
      , ' is not one of ' , (PBDeclarationChecks repr: PBDeclarationChecks bindings)].
  out at: 'binding' put: aBinding.
  ((PBDeclarationChecks isText: anOnDelete) and: [PBDeclarationChecks onDelete includes: anOnDelete]) ifFalse: [
    ^ PBDeclarationChecks invalid: aWhere , ', on_delete' detail: (PBDeclarationChecks repr: anOnDelete)
      , ' is not one of ' , (PBDeclarationChecks repr: PBDeclarationChecks onDelete)].
  out at: 'on_delete' put: anOnDelete.
  ^ out.

"The fields of an end's item (_End._fields) from aRole (_role:'s answer), its cardinalities and whether it is a
 participant."
PBEndDescriptor class >> _fields: aRole cardinality: aCardinality inverseCardinality: anInverseCardinality participant: aBoolean
  | out |
  out := PBItemMap new.
  out at: 'target' put: (aRole at: 'target').
  (aRole at: 'inverse') isNil ifFalse: [out at: 'inverse' put: (aRole at: 'inverse')].
  out at: 'cardinality' put: aCardinality.
  anInverseCardinality isNil ifFalse: [out at: 'inverse_cardinality' put: anInverseCardinality].
  aBoolean ifTrue: [out at: 'participant' put: true].
  (aRole at: 'ordered') ifTrue: [out at: 'ordered' put: true].
  (aRole at: 'index_by') isEmpty ifFalse: [out at: 'index_by' put: (aRole at: 'index_by')].
  (aRole at: 'binding') = 'identity' ifFalse: [out at: 'binding' put: (aRole at: 'binding')].
  (aRole at: 'on_delete') = 'restrict' ifFalse: [out at: 'on_delete' put: (aRole at: 'on_delete')].
  ^ out.

"Nothing is linked: a stored role is an own attribute, found before the descriptor (descriptors.py _End.value);
 the read answers nil."
PBEndDescriptor >> valueFor: aRecord
  ^ nil.

PBRelationDescriptor class >> pythonName
  ^ 'Relation'.

"A simple link without data to aTarget: the options cardinality (required: a relation spelling, stored as its
 two ends, or an end spelling for a relation without an inverse), inverse, ordered, index_by, binding,
 on_delete and the semantic keywords."
PBRelationDescriptor class >> named: aName target: aTarget with: anOptions
  | where options semantic role here cardinality pair this inverse |
  where := self where: (self _checkName: aName).
  options := PBDeclarationChecks options: anOptions where: where.
  semantic := PBDeclarationChecks semanticFields: where from: options
    own: #('cardinality' 'inverse' 'ordered' 'index_by' 'binding' 'on_delete').
  role := self _role: where target: aTarget inverse: (options at: 'inverse' ifAbsent: [nil])
    ordered: (options at: 'ordered' ifAbsent: [false]) indexBy: (options at: 'index_by' ifAbsent: [#()])
    binding: (options at: 'binding' ifAbsent: ['identity']) onDelete: (options at: 'on_delete' ifAbsent: ['restrict']).
  here := where , ', cardinality'.
  cardinality := options at: 'cardinality' ifAbsent: [nil].
  pair := PBDeclarationChecks pairCardinalities detect: [:each | each key = cardinality] ifNone: [nil].
  pair := pair isNil ifTrue: [PBDeclarationChecks pairOf: cardinality] ifFalse: [pair value].
  pair isNil
    ifFalse: [this := pair first. inverse := pair last]
    ifTrue: [
      (PBDeclarationChecks boundsOf: cardinality) isNil ifTrue: [
        ^ PBDeclarationChecks invalid: here detail: (PBDeclarationChecks repr: cardinality) , ' is not one of '
          , (PBDeclarationChecks repr: self _pairNames) , ', ''<inverse end>-to-<this end>'' or an end, '
          , PBDeclarationChecks cardinalityForms].
      (role at: 'inverse') isNil ifFalse: [
        ^ PBDeclarationChecks invalid: here detail: (PBDeclarationChecks repr: cardinality)
          , ' gives one end only; a relation with an inverse is declared with a relation spelling '
          , (PBDeclarationChecks repr: self _pairNames) , ' or ''<inverse end>-to-<this end>'''].
      this := cardinality.
      inverse := nil].
  ^ self _name: aName semantic: semantic
    fields: (self _fields: role cardinality: this inverseCardinality: inverse participant: false) extra: PBItemMap new.

PBRelationDescriptor class >> _pairNames
  ^ PBDeclarationChecks pairCardinalities collect: [:each | each key].

PBRoleDescriptor class >> pythonName
  ^ 'Role'.

PBRoleDescriptor class >> named: aName target: aTarget
  ^ self named: aName target: aTarget with: nil.

"A role of a relationship: one at its end; its inverse, when named, many unless inverse_cardinality bounds it.
 The options inverse, ordered, index_by, binding, on_delete, inverse_cardinality and the semantic keywords."
PBRoleDescriptor class >> named: aName target: aTarget with: anOptions
  | where options semantic role inverseCardinality |
  where := self where: (self _checkName: aName).
  options := PBDeclarationChecks options: anOptions where: where.
  semantic := PBDeclarationChecks semanticFields: where from: options
    own: #('inverse' 'ordered' 'index_by' 'binding' 'on_delete' 'inverse_cardinality').
  role := self _role: where target: aTarget inverse: (options at: 'inverse' ifAbsent: [nil])
    ordered: (options at: 'ordered' ifAbsent: [false]) indexBy: (options at: 'index_by' ifAbsent: [#()])
    binding: (options at: 'binding' ifAbsent: ['identity']) onDelete: (options at: 'on_delete' ifAbsent: ['restrict']).
  inverseCardinality := PBDeclarationChecks collectionCardinality: where , ', inverse_cardinality'
    value: (options at: 'inverse_cardinality' ifAbsent: ['many']).
  ((role at: 'inverse') isNil and: [inverseCardinality ~= 'many']) ifTrue: [
    ^ PBDeclarationChecks invalid: where , ', inverse_cardinality' detail: 'an inverse end is named (inverse=...) to bound it'].
  ^ self _name: aName semantic: semantic
    fields: (self _fields: role cardinality: 'one'
      inverseCardinality: ((role at: 'inverse') isNil ifTrue: [nil] ifFalse: [inverseCardinality]) participant: true)
    extra: PBItemMap new.

PBRoleDescriptor >> isParticipant
  ^ true.

PBRelationToDescriptor class >> pythonName
  ^ 'RelationTo'.

"The inverse end of the role role (required) of the relationship aTarget, declared on the other entity: many
 unless cardinality bounds it. The options role, ordered, cardinality and the semantic keywords."
PBRelationToDescriptor class >> named: aName target: aTarget with: anOptions
  | where options semantic role cardinality |
  where := self where: (self _checkName: aName).
  options := PBDeclarationChecks options: anOptions where: where.
  semantic := PBDeclarationChecks semanticFields: where from: options own: #('role' 'ordered' 'cardinality').
  role := self _role: where target: aTarget
    inverse: (PBDeclarationChecks text: where , ', role' value: (options at: 'role' ifAbsent: [nil]))
    ordered: (options at: 'ordered' ifAbsent: [false]) indexBy: #() binding: 'identity' onDelete: 'restrict'.
  cardinality := PBDeclarationChecks collectionCardinality: where , ', cardinality'
    value: (options at: 'cardinality' ifAbsent: ['many']).
  ^ self _name: aName semantic: semantic
    fields: (self _fields: role cardinality: cardinality inverseCardinality: 'one' participant: false)
    extra: PBItemMap new.

"=== PBEnum (descriptors.py Enum, :342-382) ======================================="

PBEnum class >> values: anArray
  ^ self values: anArray with: nil.

"The values anArray of a str field, with the options name (a dotted name: a named enumeration), enforced and
 meaning."
PBEnum class >> values: anArray with: anOptions
  | options unknown values name enforced meaning |
  options := PBDeclarationChecks options: anOptions where: 'Enum'.
  unknown := PBDeclarationChecks unknownKeysOf: options among: #('name' 'enforced' 'meaning').
  unknown isEmpty ifFalse: [
    ^ PBDeclarationChecks invalid: 'Enum' detail: 'unknown keywords ' , (PBDeclarationChecks repr: unknown)
      , '; they are [''name'', ''enforced'', ''meaning'']'].
  ((PBDeclarationChecks isList: anArray) and: [anArray isEmpty]) ifTrue: [
    ^ PBValidationError signal: 'Enum needs at least one value'].
  values := PBDeclarationChecks names: 'Enum' value: anArray.
  enforced := PBDeclarationChecks bool: 'Enum, enforced' value: (options at: 'enforced' ifAbsent: [false]).
  name := options at: 'name' ifAbsent: [nil].
  (name notNil and: [(PBTypeRegistry isValidName: name) not]) ifTrue: [
    ^ PBDeclarationChecks invalid: 'Enum, name'
      detail: 'a dotted name, like a type''s (''erp.OrderState''), not ' , (PBDeclarationChecks repr: name)].
  (enforced and: [name isNil]) ifTrue: [
    ^ PBDeclarationChecks invalid: 'Enum' detail: 'an enforced enumeration is named (name=''module.Name''): its rule '
      , 'is stated once, in one place, for every field that uses it'].
  meaning := options at: 'meaning' ifAbsent: [nil].
  (meaning notNil and: [name isNil]) ifTrue: [
    ^ PBDeclarationChecks invalid: 'Enum, meaning' detail: 'the meaning of an enumeration belongs to a named one'].
  meaning isNil ifFalse: [meaning := PBDeclarationChecks text: 'Enum, meaning' value: meaning].
  ^ self basicNew _setValues: values name: name enforced: enforced meaning: meaning.

PBEnum >> _setValues: anArray name: aName enforced: aBoolean meaning: aMeaning
  "Runs once, on a fresh instance."
  values isNil ifFalse: [^ PBUserError signal: 'PBEnum is immutable'].
  values := anArray.
  name := aName.
  enforced := aBoolean.
  meaning := aMeaning.
  ^ self.

PBEnum >> values
  ^ values copy.

PBEnum >> name
  ^ name.

"The Enumeration item of a named enumeration (a Dictionary), nil for an unnamed one."
PBEnum >> item
  | out |
  name isNil ifTrue: [^ nil].
  out := PBItemMap new.
  out at: 'name' put: name; at: 'values' put: values copy.
  enforced ifTrue: [out at: 'enforced' put: true].
  meaning isNil ifFalse: [out at: 'meaning' put: meaning].
  ^ out.

PBEnum >> printOn: aStream
  aStream nextPutAll: 'PBEnum('; nextPutAll: (PBDeclarationChecks repr: values); nextPut: $).

"=== PBValidity (descriptors.py Validity, :476-523) ================================"

PBValidity class >> default
  ^ self start: 'valid_from' end: 'valid_to' kind: 'date'.

"The options start, end and kind, each at its default when absent."
PBValidity class >> with: anOptions
  | options unknown |
  options := PBDeclarationChecks options: anOptions where: 'Validity'.
  unknown := PBDeclarationChecks unknownKeysOf: options among: #('start' 'end' 'kind').
  unknown isEmpty ifFalse: [
    ^ PBDeclarationChecks invalid: 'Validity' detail: 'unknown keywords ' , (PBDeclarationChecks repr: unknown)
      , '; they are [''start'', ''end'', ''kind'']'].
  ^ self start: (options at: 'start' ifAbsent: ['valid_from']) end: (options at: 'end' ifAbsent: ['valid_to'])
    kind: (options at: 'kind' ifAbsent: ['date']).

"The record period [aStart, anEnd) of kind 'date' or 'datetime' (D109)."
PBValidity class >> start: aStart end: anEnd kind: aKind
  { 'start' -> aStart. 'end' -> anEnd } do: [:pair |
    ((PBDeclarationChecks isText: pair value) and: [pair value notEmpty
        and: [pair value first ~= $_ and: [PBExpressionText _isIdentifier: (pair value asArray collect: [:ch | ch asInteger])
          from: 1 to: pair value size]]]) ifFalse: [
      ^ PBDeclarationChecks invalid: 'Validity, ' , pair key
        detail: 'the name of a field (an identifier not starting with ''_''), not ' , (PBDeclarationChecks repr: pair value)]].
  aStart = anEnd ifTrue: [
    ^ PBDeclarationChecks invalid: 'Validity' detail: 'a period has two different fields, its start and its end, not '
      , (PBDeclarationChecks repr: aStart) , ' twice'].
  ((PBDeclarationChecks isText: aKind) and: [#('date' 'datetime') includes: aKind]) ifFalse: [
    ^ PBDeclarationChecks invalid: 'Validity, kind' detail: '''date'' or ''datetime'', not ' , (PBDeclarationChecks repr: aKind)].
  ^ self basicNew _setStart: aStart end: anEnd kind: aKind.

PBValidity >> _setStart: aStart end: anEnd kind: aKind
  "Runs once, on a fresh instance."
  start isNil ifFalse: [^ PBUserError signal: 'PBValidity is immutable'].
  start := aStart.
  end := anEnd.
  kind := aKind.
  ^ self.

PBValidity >> start
  ^ start.

PBValidity >> end
  ^ end.

PBValidity >> kind
  ^ kind.

"The catalog's validity of the type: start, end, kind."
PBValidity >> item
  ^ PBItemMap new at: 'start' put: start; at: 'end' put: end; at: 'kind' put: kind; yourself.

"The two stored fields the declaration gives a type that does not declare them: a Dictionary name ->
 PBFieldDescriptor, the start required (Validity.fields)."
PBValidity >> fields
  | out |
  out := PBItemMap new.
  out at: start put: (PBFieldDescriptor named: start type: kind with: {
    'required' -> true.
    'meaning' -> 'The start of the record''s period (valid time): the first instant it is true in the world' }).
  out at: end put: (PBFieldDescriptor named: end type: kind with: {
    'meaning' -> ('The end of the record''s period (valid time): the first instant it is no longer true in the world; '
      , 'absent while it holds') }).
  ^ out.

PBValidity >> = other
  ^ (other isClassObject not and: [other isKindOf: PBValidity]) and: [self item = other item].

PBValidity >> hash
  ^ start hash.

PBValidity >> printOn: aStream
  aStream nextPutAll: 'PBValidity(start='; nextPutAll: (PBDeclarationChecks repr: start);
    nextPutAll: ', end='; nextPutAll: (PBDeclarationChecks repr: end);
    nextPutAll: ', kind='; nextPutAll: (PBDeclarationChecks repr: kind); nextPut: $).

"=== PBInvariant (descriptors.py Invariant, :770-832) ============================="

PBInvariant class >> new
  ^ PBUserError signal: 'A PBInvariant is built by PBInvariant expression:with:'.

"An entity-level constraint: anExpression (a text or a tree) with the options meaning (required), enforced,
 message, name, level, examples_conforming and examples_violating. Unnamed, it is named by nameOf: (R279)."
PBInvariant class >> expression: anExpression with: anOptions
  | options givenName where unknown tree meaning enforced level message spec invariantName |
  options := PBDeclarationChecks options: anOptions where: 'Invariant'.
  givenName := options at: 'name' ifAbsent: [nil].
  where := 'Invariant' , ((PBDeclarationChecks truthy: givenName) ifTrue: [' ' , (PBDeclarationChecks repr: givenName)] ifFalse: ['']).
  unknown := PBDeclarationChecks unknownKeysOf: options
    among: #('meaning' 'enforced' 'message' 'name' 'level' 'examples_conforming' 'examples_violating').
  unknown isEmpty ifFalse: [
    ^ PBDeclarationChecks invalid: where detail: 'unknown keywords ' , (PBDeclarationChecks repr: unknown)
      , '; they are [''meaning'', ''enforced'', ''message'', ''name'', ''level'', ''examples_conforming'', ''examples_violating'']'].
  tree := PBDeclarationChecks expressionTree: where , ', expression' value: anExpression.
  meaning := PBDeclarationChecks text: where , ', meaning' value: (options at: 'meaning' ifAbsent: [nil]).
  enforced := PBDeclarationChecks bool: where , ', enforced' value: (options at: 'enforced' ifAbsent: [true]).
  level := options at: 'level' ifAbsent: [nil].
  level isNil ifFalse: [
    ((PBDeclarationChecks isText: level) and: [PBDeclarationChecks ruleLevels includes: level]) ifFalse: [
      ^ PBDeclarationChecks invalid: where , ', level' detail: 'one of ' , (PBDeclarationChecks repr: PBDeclarationChecks ruleLevels)
        , ', not ' , (PBDeclarationChecks repr: level)].
    enforced ifTrue: [
      ^ PBDeclarationChecks invalid: where , ', level' detail: 'a level is the level of an operational rule '
        , '(enforced=False); an enforced invariant is structural and has no other level']].
  message := options at: 'message' ifAbsent: [''].
  (PBDeclarationChecks isText: message) ifFalse: [
    ^ PBDeclarationChecks invalid: where , ', message' detail: 'a str, not ' , (PBDeclarationChecks repr: message)].
  invariantName := givenName isNil
    ifTrue: [self nameOf: tree]
    ifFalse: [PBDeclarationChecks text: where , ', name' value: givenName].
  spec := PBItemMap new.
  enforced ifFalse: [spec at: 'enforced' put: false].
  level isNil ifFalse: [spec at: 'level' put: level].
  spec at: 'meaning' put: meaning.
  message isEmpty ifFalse: [spec at: 'message' put: message].
  #('examples_conforming' 'examples_violating') do: [:key |
    | examples |
    examples := self _examples: where , ', ' , key value: (options at: key ifAbsent: [#()]).
    examples isEmpty ifFalse: [spec at: key put: examples]].
  ^ self basicNew _setName: invariantName tree: tree spec: spec.

"_examples (descriptors.py:758-767): a list of maps from an attribute name to a canonical value, as an Array of
 Dictionaries."
PBInvariant class >> _examples: aWhere value: aValue
  (PBDeclarationChecks isList: aValue) ifFalse: [
    ^ PBDeclarationChecks invalid: aWhere
      detail: 'a list of maps from an attribute name to a value, not ' , (PBDeclarationChecks repr: aValue)].
  ^ (1 to: aValue size) asArray collect: [:position |
    | example out |
    example := aValue asArray at: position.
    ((PBDeclarationChecks isMap: example) and: [(PBDeclarationChecks pairsOf: example) allSatisfy: [:pair |
        (PBDeclarationChecks isText: pair key) and: [pair key notEmpty]]]) ifFalse: [
      ^ PBDeclarationChecks invalid: aWhere , '[' , (position - 1) printString , ']'
        detail: 'a map from an attribute name to a value, not ' , (PBDeclarationChecks repr: example)].
    out := PBItemMap new.
    (PBDeclarationChecks pairsOf: example) do: [:pair | out at: pair key put: (PBCodec canonical: pair value)].
    out].

PBInvariant >> _setName: aName tree: aTree spec: aSpec
  "Runs once, on a fresh instance."
  name isNil ifFalse: [^ PBUserError signal: 'PBInvariant is immutable'].
  name := aName.
  tree := aTree.
  spec := aSpec.
  ^ self.

PBInvariant >> name
  ^ name.

PBInvariant >> tree
  ^ PBDeclarationChecks copyTree: tree.

"The attribute and role names the expression reads from its own element (Invariant.reads)."
PBInvariant >> reads
  ^ PBExpressionText dependencies: tree.

"The Constraint item, with the scope aScope the composition inferred (Invariant.element)."
PBInvariant >> element: aScope
  | out |
  out := PBItemMap new.
  out at: 'name' put: name; at: 'scope' put: aScope.
  out at: 'expression' put: (PBItemMap new at: 'ast' put: (PBCatalogItems copy: tree); yourself).
  spec keysAndValuesDo: [:k :v | out at: k put: (PBCatalogItems copy: v)].
  ^ out.

PBInvariant >> = other
  ^ (other isClassObject not and: [other isKindOf: PBInvariant]) and: [(self element: nil) = (other element: nil)].

PBInvariant >> hash
  ^ name hash.

PBInvariant >> printOn: aStream
  aStream nextPutAll: 'PBInvariant('; nextPutAll: (PBDeclarationChecks repr: name); nextPut: $).

"=== PBIntent (descriptors.py intent and IntentSpec, :837-933; classes.py _invoke) ===================="

PBIntent class >> new
  ^ PBUserError signal: 'A PBIntent is built by PBIntent named:with:do:'.

"The intent aName, with the options meaning (required), requires (an expression), commutes_with (names) and
 parameters (an Array of Associations parameter name -> value type: a value kind, a type name, a type
 declaration class or nil, an explicit unknown), implemented by aBlock (S1's argument rule)."
PBIntent class >> named: aName with: anOptions do: aBlock
  | options unknown meaning requires commutes where parameters numArgs spec |
  options := PBDeclarationChecks options: anOptions where: 'intent'.
  unknown := PBDeclarationChecks unknownKeysOf: options among: #('meaning' 'requires' 'commutes_with' 'parameters').
  unknown isEmpty ifFalse: [
    ^ PBDeclarationChecks invalid: 'intent' detail: 'unknown keywords ' , (PBDeclarationChecks repr: unknown)
      , '; they are [''meaning'', ''requires'', ''commutes_with'', ''parameters'']'].
  meaning := PBDeclarationChecks text: 'intent, meaning' value: (options at: 'meaning' ifAbsent: [nil]).
  requires := (options at: 'requires' ifAbsent: [nil]) isNil
    ifTrue: [nil]
    ifFalse: [PBDeclarationChecks expressionTree: 'intent, requires' value: (options at: 'requires')].
  commutes := PBDeclarationChecks names: 'intent, commutes_with' value: (options at: 'commutes_with' ifAbsent: [#()]).
  parameters := options at: 'parameters' ifAbsent: [#()].
  (((parameters isClassObject not and: [parameters isKindOf: Array]) and: [parameters isEmpty])
      or: [PBDeclarationChecks isMap: parameters]) ifFalse: [
    ^ PBDeclarationChecks invalid: 'intent, parameters'
      detail: 'a mapping from parameter name to value type, not ' , (PBDeclarationChecks repr: parameters)].
  where := 'intent ' , (PBDeclarationChecks repr: (PBDeclarationChecks text: 'intent, name' value: aName)).
  (aBlock isClassObject not and: [aBlock isKindOf: BlockClosure]) ifFalse: [
    ^ PBDeclarationChecks invalid: where detail: 'an intent is implemented by a block, not ' , (PBDeclarationChecks repr: aBlock)].
  parameters := parameters isEmpty ifTrue: [#()] ifFalse: [PBDeclarationChecks pairsOf: parameters].
  parameters := self _parameters: where pairs: parameters.
  numArgs := aBlock numArgs.
  ((parameters isEmpty and: [numArgs = 1]) or: [(parameters size = 1 and: [numArgs between: 2 and: 3])
      or: [parameters size > 1 and: [numArgs = 3]]]) ifFalse: [
    ^ PBDeclarationChecks invalid: where detail: 'the block takes ' , numArgs printString , ' arguments; an intent of '
      , parameters size printString , ' parameters takes '
      , (parameters isEmpty
        ifTrue: ['[:this | ...]']
        ifFalse: [parameters size = 1 ifTrue: ['[:this :arg | ...] or [:this :arg :keywords | ...]'] ifFalse: ['[:this :arg :keywords | ...]']])].
  spec := PBItemMap new.
  spec at: 'meaning' put: meaning.
  parameters isEmpty ifFalse: [spec at: 'parameters' put: parameters].
  requires isNil ifFalse: [spec at: 'requires' put: (PBItemMap new at: 'ast' put: requires; yourself)].
  commutes isEmpty ifFalse: [spec at: 'commutes_with' put: commutes].
  ^ self basicNew _setName: aName spec: spec block: aBlock origin: nil.

"The parameters aPairs (name -> type), checked (_parameter_type, descriptors.py:879-891): an Array of
 { name. type or nil }."
PBIntent class >> _parameters: aWhere pairs: aPairs
  | names |
  names := aPairs collect: [:pair | PBDeclarationChecks text: aWhere , ', a parameter name' value: pair key].
  names asSet size = names size ifFalse: [
    ^ PBDeclarationChecks invalid: aWhere detail: (PBDeclarationChecks repr: names) , ' names one parameter twice'].
  ^ aPairs collect: [:pair |
    | here type |
    here := aWhere , ', parameter ' , (PBDeclarationChecks repr: pair key).
    type := pair value.
    { pair key. type isNil
      ifTrue: [nil]
      ifFalse: [
        type isClassObject
          ifTrue: [PBDeclarationChecks typeName: here value: type]
          ifFalse: [
            ((PBDeclarationChecks isText: type) and: [(PBDeclarationChecks valueKinds includes: type)
                or: [PBTypeRegistry isValidName: type]]) ifFalse: [
              ^ PBDeclarationChecks invalid: here detail: (PBDeclarationChecks repr: type) , ' is neither a value kind '
                , (PBDeclarationChecks repr: (PBRegistry _sortByCodePoint: PBDeclarationChecks valueKinds))
                , ', a type declaration class nor an entity type name'].
            type]] }].

PBIntent >> _setName: aName spec: aSpec block: aBlock origin: anExtensionClassOrNil
  "Runs once, on a fresh instance."
  name isNil ifFalse: [^ PBUserError signal: 'PBIntent is immutable'].
  name := aName.
  spec := aSpec.
  block := aBlock.
  origin := anExtensionClassOrNil.
  ^ self.

"This intent as declared by the extension class anExtensionClass (in its descriptors): a new PBIntent with the
 same name, spec and block whose origin is anExtensionClass. PBExtension class >> declarationFor: calls it."
PBIntent >> _declaredBy: anExtensionClass
  ^ self class basicNew _setName: name spec: spec block: block origin: anExtensionClass.

"The extension class whose descriptors declared it, or nil for an intent no extension class declared."
PBIntent >> origin
  ^ origin.

PBIntent >> name
  ^ name.

"The block that implements it (run in phase 5)."
PBIntent >> block
  ^ block.

"The Intent item (IntentSpec.element)."
PBIntent >> element
  | out |
  out := PBItemMap new.
  out at: 'name' put: name.
  spec keysAndValuesDo: [:k :v | out at: k put: (PBCatalogItems copy: v)].
  ^ out.

"Two, as PBDefinition method: wants: the receiver and a PBCall."
PBIntent >> numArgs
  ^ 2.

"An intent reached through a view: its arguments are bound first, as proto_db's IntentInvoker binds them before
 it invokes the intent (classes.py:425-430), so a call that does not bind is refused with the bind error (see
 bind:); a call that binds is refused as proto_db refuses a call on a version no semantic session gave
 (classes.py:454-466). Running an intent is phase 5."
PBIntent >> value: aReceiver value: aPBCall
  self bind: aPBCall.
  ^ PBUserError signal: 'The intent ' , (PBDeclarationChecks repr: name) , ' of '
    , (PBDeclarationChecks repr: (self _typeNameOf: aReceiver))
    , ' is invoked on a version obtained from a SemanticSession; this version was not'.

"The arguments of aPBCall by parameter name (a Dictionary), bound to the intent's parameters as proto_db binds
 them (classes.py _arguments, :441-451: inspect.Signature.bind over the receiver and the call's arguments). By
 S1's argument rule the message's first argument is positional and its other keywords are keyword arguments, in
 the selector's order; every parameter is required and may be given positionally or by keyword. A call that does
 not bind is PBValidationError 'Intent <name>: <bind error>' with inspect.Signature.bind's texts, checked in its
 order: a positional argument with no parameter left ('too many positional arguments') or whose parameter is also
 given as a keyword ('multiple values for argument <p>'), then each parameter left in order ('missing a required
 argument: <p>'), then the first keyword left ('got an unexpected keyword argument <k>'). A keyword given twice in
 one selector, which a Python call cannot express, is refused with its own text."
PBIntent >> bind: aPBCall
  | where parts arguments keywords names bound next |
  where := 'Intent ' , (PBDeclarationChecks repr: name) , ': '.
  arguments := aPBCall arguments.
  parts := (aPBCall selector asString subStrings: ':') asArray.
  keywords := OrderedCollection new.
  (parts allButFirst) doWithIndex: [:keyword :i |
    (keywords anySatisfy: [:each | each key = keyword]) ifTrue: [
      ^ PBValidationError signal: where , 'the keyword ' , (PBDeclarationChecks repr: keyword) , ' is given twice in #'
        , aPBCall selector asString].
    keywords add: keyword -> (arguments at: i + 1)].
  names := ((spec at: 'parameters' ifAbsent: [#()]) collect: [:each | each first]) asOrderedCollection.
  bound := PBItemMap new.
  arguments isEmpty ifFalse: [
    names isEmpty ifTrue: [^ PBValidationError signal: where , 'too many positional arguments'].
    next := names removeFirst.
    (keywords anySatisfy: [:each | each key = next]) ifTrue: [
      ^ PBValidationError signal: where , 'multiple values for argument ' , (PBDeclarationChecks repr: next)].
    bound at: next put: arguments first].
  names do: [:each |
    | given |
    given := keywords detect: [:pair | pair key = each] ifNone: [nil].
    given isNil ifTrue: [
      ^ PBValidationError signal: where , 'missing a required argument: ' , (PBDeclarationChecks repr: each)].
    keywords remove: given.
    bound at: each put: given value].
  keywords isEmpty ifFalse: [
    ^ PBValidationError signal: where , 'got an unexpected keyword argument '
      , (PBDeclarationChecks repr: keywords first key)].
  ^ bound.

"The type name of the record aReceiver is (a view's record, or the record itself): Python's
 type(version).__type_name__."
PBIntent >> _typeNameOf: aReceiver
  | record |
  record := (aReceiver isClassObject not and: [aReceiver isKindOf: PBObjectView]) ifTrue: [aReceiver record] ifFalse: [aReceiver].
  (record isClassObject not and: [(record isKindOf: PBOpaqueAtom) or: [record isKindOf: PBEntityRecord]]) ifTrue: [
    ^ record typeName].
  ^ record class typeName.

"Two intents are equal when they are one declaration (decision P2-24): the same name and element (its spec), and
 the same declaring extension class when either has one, else the same block. An extension class's descriptors are
 evaluated again on every registry build, so each build holds a fresh closure over the same block literal; protoST
 tells two closures apart only by identity, and the class, which defines descriptors itself (an extension class is
 a direct subclass of PBExtension or PBRelationship), pins the literal, as PBExtensionMethod's class and selector
 do. proto_db compares an intent by identity (it is the decorated function), and one process imports a module
 once, so the same declaration is always one function and two declarations are never equal: both hold here. An
 intent no extension class declared is told by its block, and never equals one a class declared, so = is an
 equivalence."
PBIntent >> = other
  (other isClassObject not and: [other isKindOf: PBIntent]) ifFalse: [^ false].
  (origin == other origin and: [origin notNil or: [block == other block]]) ifFalse: [^ false].
  ^ name = other name and: [self element = other element].

PBIntent >> hash
  ^ name hash.

PBIntent >> printOn: aStream
  aStream nextPutAll: 'PBIntent('; nextPutAll: (PBDeclarationChecks repr: name); nextPut: $).

"=== PBRelationship =============================================================="

"The superclass of a relationship type's declaration (classes.py Relationship): a subclass answers typeName and
 may declare PBRoleDescriptors."
PBRelationship class >> isRelationship
  ^ true.

"Whether the extension class declares a relationship type (a PBRelationship subclass)."
PBExtension class >> isRelationship
  ^ false.
