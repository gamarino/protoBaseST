"-- catalogmodel.st: PBCatalogModel, the neutral model of a semantic catalog, its check and its canonical form --

Phase 3 of the rc6 parity programme, Task 8. proto_db v2.0.0rc6 reads a stored semantic catalog into its neutral
model, checks a model and writes its canonical form in catalog/model.py (from_atoms :537, check_model :182,
canonical_form :687). PBCatalogModel is that module's read side:

  PBCatalogModel fromAtoms: aSnapshotOrTransaction
      the model of the catalog the version stores (the root __semanticCatalog), or nil when it holds none; a
      root of another type is PBCorruptionError, as PBCatalogItems moduleItemsIn: refuses it
  PBCatalogModel fromCatalog: aSemanticCatalog
      from_atoms: every part read as PBCatalogItems reads it (its texts and paths for a malformed record), then
      the whole model checked; a model check: refuses is PBCorruptionError 'The stored semantic catalog is
      malformed: <the check's text>'
  PBCatalogModel check: aModel
      check_model: nil, or PBValidationError 'Invalid catalog model at <path>: <detail>' naming the path of the
      first invalid item (entities['acme.sales.Order'].attributes[2].cardinality), with rc6's texts
  PBCatalogModel canonicalBytes: aModel
      canonical_form: the msgpack bytes of the canonical encoding of the checked, expanded model: every item a
      map of its fields without the defaults, every map (the model, items, modules, entities, code_entities,
      enumerations, label, help, entity, transitions, ext, each map of examples_*) sorted by key in code-point
      order; names, values, elements, maps and parameters tuples; no atoms. Two implementations conform when
      their canonical forms are equal byte for byte (ruling R258)

The model is plain data, as rc6's: a Dictionary for each map ({'module_set': [names], 'modules': {name: Module
item}, 'entities': {type name: Entity or Relationship item}}, plus code_entities, enumerations,
code_enumerations and ext when present), an Array for each list, and the stored canonical values as they are.
The type of an item is told from its place and its required fields (an element with kind is an Attribute, one
with target a Role, one with scope a Constraint, any other an Intent), as in rc6.

Python types and Smalltalk classes. The check states rc6's type tests: a dict is a Dictionary, a list an Array
or an OrderedCollection, a tuple a PBTuple, an expression tree a list or a PBFrozenList (isinstance list), a str
a String that is not a Symbol, a bool true or false, an int an Integer. A type named in a text is Python's (dict,
list, str, ...). Invariant (finding 12b #2): the lists of a model's own structure are Arrays (or OrderedCollections);
a PBFrozenList reaches the check only inside a stored canonical value or as an expression tree. So _isList:, rc6's
type(value) is list, answers false for it, as rc6's does for its FrozenList (a list subclass), and pyTypeName:
names it FrozenList, rc6's type name; only the expression-tree check, rc6's isinstance(value, list), accepts it.

Order (decision P3-12). rc6's dicts keep their insertion order, so a check that finds two invalid items names
the first it meets, and Python's repr of a dict shows its keys in that order. The check walks every map of a
model (modules, entities, enumerations, an item's fields) in its order, and repr: and frozen: keep it: a
PBItemMap's (itemmap.st, the map every item protoBaseST builds is) and a PBFrozenDict's insertion order. A plain
Dictionary has no order and is read in code-point order of its keys (_keysOf:). The canonical form sorts the maps
canonical_form sorts, as rc6 does."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/codec'.
Import from: 'protobase/catalog'.
Import from: 'protobase/collections'.
Import from: 'protobase/declarations'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/catalogitems'.

Object subclass: #PBCatalogModel.

"=== constants (catalog/model.py, catalog/atoms.py) ============================="

"The canonical value kinds a value_type names (VALUE_KINDS, ruling R268)."
PBCatalogModel class >> valueKinds
  ^ #('bool' 'bytes' 'date' 'datetime' 'decimal' 'float' 'int' 'list' 'map' 'str' 'time' 'timedelta' 'tuple' 'uuid').

"The levels of an operational rule, in increasing cost (RULE_LEVELS)."
PBCatalogModel class >> ruleLevels
  ^ #('described' 'warned' 'audited').

"The names an intent may not have: the primitive operations the intent log names (RESERVED_INTENT_NAMES)."
PBCatalogModel class >> reservedIntentNames
  ^ #('create' 'link' 'relate' 'unlink' 'update').

PBCatalogModel class >> topFields
  ^ #('module_set' 'modules' 'entities').

PBCatalogModel class >> topOptional
  ^ #('code_entities' 'enumerations' 'code_enumerations' 'ext').

"CARDINALITY_FORMS: the spellings of a cardinality, as rc6's texts list them."
PBCatalogModel class >> cardinalityForms
  ^ '''one'', ''many'', ''0..1'', ''1..*'', ''n..m'' (0 <= n <= m, m >= 2) or ''n..*'' (n >= 2)'.

"The values of an enumerated text field, by field name (_ENUMERATIONS), or nil."
PBCatalogModel class >> _enumerationOf: aName
  aName = 'kind' ifTrue: [^ #('computed' 'computed_stored' 'field')].
  aName = 'scope' ifTrue: [^ #('aggregate' 'attribute' 'entity' 'relation')].
  aName = 'binding' ifTrue: [^ #('identity' 'lineage' 'version')].
  aName = 'value_type' ifTrue: [^ self valueKinds].
  aName = 'sensitivity' ifTrue: [^ #('internal' 'personal' 'public' 'secret')].
  aName = 'on_delete' ifTrue: [^ #('cascade' 'restrict' 'unlink')].
  aName = 'level' ifTrue: [^ #('audited' 'described' 'warned')].
  ^ nil.

"=== reading (from_atoms) ======================================================="

PBCatalogModel class >> fromAtoms: aSnapshotOrTransaction
  | catalog |
  catalog := PBCatalogItems catalogValue: (aSnapshotOrTransaction getRootObject: PBCatalogItems catalogRoot).
  catalog isNil ifTrue: [^ nil].
  ^ self fromCatalog: catalog.

PBCatalogModel class >> fromCatalog: aCatalog
  | model text |
  (PBCatalogItems _is: aCatalog kindOf: PBSemanticCatalog) ifFalse: [
    ^ PBCorruptionError signal: 'A semantic catalog is a ' , PBSemanticCatalog typeName , ', not a '
      , (PBRegistryRoots _pyTypeName: aCatalog)].
  model := PBCatalogItems _readParts: aCatalog.
  text := nil.
  [self check: model] on: PBValidationError do: [:e | text := e messageText. e return: nil].
  text isNil ifFalse: [^ PBCorruptionError signal: 'The stored semantic catalog is malformed: ' , text].
  ^ model.

"=== the model as a value (values phases 1-3, Task 13c, decision V-30) ==========================================

 The verified model is shared by every session over a key (PBSemanticStore's memo, P3-18), so it is made a value
 when its verification ends: valueOf: answers the same model with each of its maps a PBValueItemMap (itemmap.st) in
 the same order and each of its lists a ValueSequence, at any depth of items (the parts, the items, an item's
 elements, names, maps, transitions, parameters, its expression, an Extension's entity map). A write into any of
 them signals ModificationForbidden. A field of kind value or ast holds its decoded canonical value (PBFrozenList,
 PBTuple, PBFrozenDict, which have no writer): a stored model holds it so already, and a transaction's pending model,
 composed from the code's declarations, has each expression tree and default written to its wire form and decoded
 (_storedForm:), so no Array its declaration built is reachable: what the transaction enforces is what it commits
 (decision V-33). A model that is a value already
 answers itself, and so does anything that is not a Dictionary (nil, the answer of a test's verification block).
 Every predicate of this class (_isDict:, _isList:, pyTypeName:, repr:, frozen:, _isFalsy:) reads a value model as it reads the plain one, so check:, expanded:, canonicalBytes: and toAtoms: answer the same
 for both."

PBCatalogModel class >> valueOf: aModel
  (aModel isClassObject or: [(aModel isKindOf: Dictionary) not]) ifTrue: [^ aModel].
  ^ PBValueItemMap on: aModel collect: [:name :part | self _valuePart: name value: part].

PBCatalogModel class >> _valuePart: aName value: aValue
  aName = 'module_set' ifTrue: [^ self _valueSequence: aValue].
  aName = 'modules' ifTrue: [^ PBValueItemMap on: aValue collect: [:k :item | self _value: PBCatalogModule item: item]].
  (aName = 'entities' or: [aName = 'code_entities']) ifTrue: [
    ^ PBValueItemMap on: aValue collect: [:k :item |
      self _value: ((item includesKey: 'roles') ifTrue: [PBCatalogRelationship] ifFalse: [PBCatalogEntity]) item: item]].
  (aName = 'enumerations' or: [aName = 'code_enumerations']) ifTrue: [
    ^ PBValueItemMap on: aValue collect: [:k :item | self _value: PBEnumeration item: item]].
  aName = 'ext' ifTrue: [^ self _valueMap: aValue].
  ^ aValue.

"The item anItem of aClass as a value: each field by its kind (PBCatalogItems fieldKindsOf:); a field the class does
 not list (none in a checked model) as it is."
PBCatalogModel class >> _value: aClass item: anItem
  | kinds |
  kinds := PBCatalogItems fieldKindsOf: aClass.
  ^ PBValueItemMap on: anItem collect: [:name :value |
    self _value: aClass name: name kind: (PBCatalogItems _kindOf: name in: kinds) value: value].

PBCatalogModel class >> _value: aClass name: aName kind: aKind value: aValue
  aKind isNil ifTrue: [^ aValue].
  (aKind = 'names' or: [aKind = 'values']) ifTrue: [^ self _valueSequence: aValue].
  aKind = 'maps' ifTrue: [^ ValueSequence withAll: (aValue asArray collect: [:one | self _valueMap: one])].
  (aKind = 'language_map' or: [aKind = 'ext' or: [aKind = 'map']]) ifTrue: [^ self _valueMap: aValue].
  aKind = 'transitions' ifTrue: [^ PBValueItemMap on: aValue collect: [:state :successors | self _valueSequence: successors]].
  aKind = 'parameters' ifTrue: [
    ^ ValueSequence withAll: (aValue asArray collect: [:pair | self _valueSequence: pair])].
  aKind = 'expression' ifTrue: [^ self _value: PBCatalogExpression item: aValue].
  aKind = 'record' ifTrue: [
    | found |
    found := self _recordType: aName item: aValue.
    found isNil ifTrue: [^ aValue].
    ^ self _value: found item: aValue].
  aKind = 'entity_map' ifTrue: [
    ^ PBValueItemMap on: aValue collect: [:key :value |
      self _value: PBCatalogEntity name: key kind: (PBCatalogItems _kindOf: key in: PBCatalogItems entityMapKinds)
        value: value]].
  aKind = 'elements' ifTrue: [
    | allowed |
    allowed := PBCatalogItems _elementTypesOf: aClass name: aName.
    ^ ValueSequence withAll: (aValue asArray collect: [:item |
      self _value: (allowed size = 1 ifTrue: [allowed first] ifFalse: [self itemType: item allowed: allowed]) item: item])].
  (aKind = 'value' or: [aKind = 'ast']) ifTrue: [^ self _storedForm: aValue].
  "text, bool, int"
  ^ aValue.

"aValue, a field of kind value or ast, in the form a stored model holds it: the canonical value its wire form decodes
 to (PBFrozenList, PBTuple, PBFrozenDict, scalars), the form every reader of an expression tree or a default already
 reads in a stored model. A value in that form already (a stored model's) is answered as it is; any other (a pending
 model's tree, the Arrays its declaration built) is written to its wire form and decoded, as a commit and a later
 load would."
PBCatalogModel class >> _storedForm: aValue
  (self _isStoredForm: aValue) ifTrue: [^ aValue].
  ^ PBCodec fromWire: (self _wire: aValue) resolver: nil.

"Whether aValue is a decoded canonical value at every depth: nil, a Boolean, a number, a String, or a PBFrozenList,
 PBTuple or PBFrozenDict of such values (keys included). Any other value (a Dictionary, an Array, an
 OrderedCollection, a value collection, a Set, a temporal value) answers false, and _storedForm: decodes its wire
 form, which is the same value when it already was one."
PBCatalogModel class >> _isStoredForm: aValue
  aValue isClassObject ifTrue: [^ false].
  (aValue isNil or: [aValue == true or: [aValue == false]]) ifTrue: [^ true].
  (aValue isNumber or: [aValue isString and: [aValue isSymbol not]]) ifTrue: [^ true].
  (aValue isKindOf: _PBSequence) ifTrue: [
    aValue do: [:each | (self _isStoredForm: each) ifFalse: [^ false]].
    ^ true].
  (aValue isKindOf: PBFrozenDict) ifTrue: [
    aValue keysAndValuesDo: [:k :v | ((self _isStoredForm: k) and: [self _isStoredForm: v]) ifFalse: [^ false]].
    ^ true].
  ^ false.

"The map aMap (a PBItemMap, a Dictionary or a PBFrozenDict: an ext map, a language map, a map of a list of maps) as
 a PBValueItemMap, each of its values a value at every depth (_valueTree:)."
PBCatalogModel class >> _valueMap: aMap
  ^ PBValueItemMap on: aMap collect: [:k :v | self _valueTree: v].

"A free-form value inside such a map as a value at every depth: each Dictionary a PBValueItemMap, each Array or
 OrderedCollection a ValueSequence; any other value (a canonical one, which has no writer, a PBValueItemMap or a
 ValueSequence already) as it is."
PBCatalogModel class >> _valueTree: aValue
  aValue isClassObject ifTrue: [^ aValue].
  aValue isString ifTrue: [^ aValue].
  (aValue isKindOf: Dictionary) ifTrue: [^ PBValueItemMap on: aValue collect: [:k :v | self _valueTree: v]].
  ((aValue isKindOf: Array) or: [aValue isKindOf: OrderedCollection]) ifTrue: [
    ^ ValueSequence withAll: (aValue asArray collect: [:each | self _valueTree: each])].
  ^ aValue.

"The list aValue (an Array, an OrderedCollection, a PBTuple, a PBFrozenList or a ValueSequence) as a ValueSequence of
 its elements, as they are."
PBCatalogModel class >> _valueSequence: aValue
  (aValue isKindOf: ValueSequence) ifTrue: [^ aValue].
  ^ ValueSequence withAll: aValue asArray.

"=== checking (check_model) ===================================================="

PBCatalogModel class >> _invalid: aPath detail: aDetail
  ^ PBValidationError signal: 'Invalid catalog model at ' , aPath , ': ' , aDetail.

PBCatalogModel class >> check: aModel
  | unknown missing moduleSet modules |
  (self _isDict: aModel) ifFalse: [
    ^ self _invalid: 'the model' detail: 'a model is a dict, not a ' , (self pyTypeName: aModel)].
  unknown := _PBNames sorted: (aModel keys asArray reject: [:k |
    (self topFields includes: k) or: [self topOptional includes: k]]).
  unknown isEmpty ifFalse: [
    ^ self _invalid: 'the model' detail: 'unknown keys ' , (self repr: (unknown collect: [:k | PBCodec pyStr: k]))
      , '; a model has ' , (self repr: self topFields , self topOptional)].
  (aModel includesKey: 'ext') ifTrue: [
    self _checkField: PBSemanticCatalog name: 'ext' kind: 'ext' value: (aModel at: 'ext') path: 'ext'].
  missing := self topFields reject: [:k | aModel includesKey: k].
  missing isEmpty ifFalse: [^ self _invalid: 'the model' detail: 'it lacks ' , (self repr: missing)].
  moduleSet := aModel at: 'module_set'.
  self _checkNames: 'module_set' value: moduleSet.
  moduleSet asArray = (_PBNames sorted: moduleSet asSet asArray) ifFalse: [
    ^ self _invalid: 'module_set' detail: 'the module names must be distinct and in code-point order'].
  modules := aModel at: 'modules'.
  self _checkDictionary: 'modules' value: modules class: PBCatalogModule keyField: 'name'.
  modules keys asSet = moduleSet asSet ifFalse: [
    ^ self _invalid: 'modules' detail: 'the modules ' , (self repr: (_PBNames sorted: modules keys asArray))
      , ' are not those of module_set ' , (self repr: moduleSet asArray)].
  #('entities' 'code_entities') do: [:top |
    (aModel includesKey: top) ifTrue: [self _checkEntities: top value: (aModel at: top)]].
  #('enumerations' 'code_enumerations') do: [:top |
    (aModel includesKey: top) ifTrue: [
      self _checkDictionary: top value: (aModel at: top) class: PBEnumeration keyField: 'name']].
  (aModel includesKey: 'code_enumerations') ifTrue: [
    (_PBNames sorted: (aModel at: 'code_enumerations') keys asArray)
        = (_PBNames sorted: (aModel at: 'enumerations' ifAbsent: [PBItemMap new]) keys asArray) ifFalse: [
      ^ self _invalid: 'code_enumerations' detail: 'the code layer names the enumerations of the full composition']].
  self _checkRelationshipExtensions: modules entities: (aModel at: 'entities').
  ^ nil.

PBCatalogModel class >> _checkEntities: aTop value: anEntities
  (self _isDict: anEntities) ifFalse: [
    ^ self _invalid: aTop detail: 'a dict from type name to entity, not a ' , (self pyTypeName: anEntities)].
  (self _keysOf: anEntities) do: [:key |
    | path item cls |
    item := anEntities at: key.
    path := aTop , '[' , (self repr: key) , ']'.
    cls := ((self _isDict: item) and: [item includesKey: 'roles']) ifTrue: [PBCatalogRelationship] ifFalse: [PBCatalogEntity].
    self _checkRecord: cls item: item path: path.
    (item at: 'type_name') = key ifFalse: [
      ^ self _invalid: path detail: 'its type_name is ' , (self repr: (item at: 'type_name')) , ', not its key']].

"The entity kind an Extension item states (entity.kind, default entity)."
PBCatalogModel class >> _extensionKind: anExtension
  | entity |
  entity := anExtension at: 'entity' ifAbsent: [nil].
  (self _isDict: entity) ifFalse: [^ 'entity'].
  ^ entity at: 'kind' ifAbsent: ['entity'].

PBCatalogModel class >> _checkRelationshipExtensions: aModules entities: anEntities
  | relationships |
  relationships := Set new.
  anEntities keysAndValuesDo: [:name :item | (item includesKey: 'roles') ifTrue: [relationships add: name]].
  aModules do: [:module |
    (module at: 'extensions' ifAbsent: [#()]) do: [:extension |
      (self _extensionKind: extension) = 'relationship' ifTrue: [relationships add: (extension at: 'extends')]]].
  (self _keysOf: aModules) do: [:name |
    | extensions |
    extensions := (aModules at: name) at: 'extensions' ifAbsent: [#()].
    1 to: extensions size do: [:i |
      | extension |
      extension := extensions at: i.
      ((relationships includes: (extension at: 'extends')) and: [(self _extensionKind: extension) ~= 'relationship'])
        ifTrue: [
          ^ self _invalid: 'modules[' , (self repr: name) , '].extensions[' , (i - 1) printString , ']'
            detail: 'an Extension of the relationship type ' , (self repr: (extension at: 'extends'))
              , ' states the entity kind relationship (the kind is structural)']]].

PBCatalogModel class >> _checkDictionary: aPath value: aValue class: aClass keyField: aKeyField
  (self _isDict: aValue) ifFalse: [
    ^ self _invalid: aPath detail: 'a dict from name to ' , (self shortName: aClass) , ', not a '
      , (self pyTypeName: aValue)].
  aValue keys do: [:key |
    (self _isText: key) ifFalse: [^ self _invalid: aPath detail: 'the key ' , (self repr: key) , ' is not a str']].
  (self _keysOf: aValue) do: [:key |
    | path item |
    item := aValue at: key.
    path := aPath , '[' , (self repr: key) , ']'.
    self _checkRecord: aClass item: item path: path.
    (item at: aKeyField) = key ifFalse: [
      ^ self _invalid: path detail: 'its ' , aKeyField , ' is ' , (self repr: (item at: aKeyField)) , ', not its key']].

PBCatalogModel class >> _checkRecord: aClass item: anItem path: aPath
  | kinds fields |
  (self _isDict: anItem) ifFalse: [
    ^ self _invalid: aPath detail: 'a ' , (self shortName: aClass) , ' is a dict of its fields, not a '
      , (self pyTypeName: anItem)].
  kinds := PBCatalogItems fieldKindsOf: aClass.
  fields := (1 to: kinds size by: 2) collect: [:i | kinds at: i].
  "The first unknown field in the item's order, looked for only when there is one."
  (anItem keys allSatisfy: [:name | fields includes: name]) ifFalse: [(self _keysOf: anItem) do: [:name |
    (fields includes: name) ifFalse: [
      ^ self _invalid: ((self _isText: name) ifTrue: [aPath , '.' , name] ifFalse: [aPath])
        detail: (self repr: name) , ' is not a field of ' , aClass typeName]]].
  aClass requiredFields do: [:name |
    (anItem includesKey: name) ifFalse: [
      ^ self _invalid: aPath detail: 'a ' , (self shortName: aClass) , ' requires the field ' , (self repr: name)]].
  1 to: kinds size by: 2 do: [:i |
    (anItem includesKey: (kinds at: i)) ifTrue: [
      self _checkField: aClass name: (kinds at: i) kind: (kinds at: i + 1) value: (anItem at: (kinds at: i))
        path: aPath , '.' , (kinds at: i)]].
  self _checkRecordRules: aClass item: anItem path: aPath.

"The rules of _check_record past the fields (model.py:268-301)."
PBCatalogModel class >> _checkRecordRules: aClass item: anItem path: aPath
  (aClass == PBCatalogAttribute and: [(anItem includesKey: 'value_type_enforced')
      and: [(anItem at: 'kind' ifAbsent: [nil]) ~= 'field' or: [(anItem includesKey: 'value_type') not]]]) ifTrue: [
    ^ self _invalid: aPath , '.value_type_enforced'
      detail: 'only a stored field (kind field) with a value type has its value type enforced'].
  (aClass == PBCatalogAttribute and: [(anItem includesKey: 'unknown_allowed')
      and: [(anItem at: 'kind' ifAbsent: [nil]) ~= 'field']]) ifTrue: [
    ^ self _invalid: aPath , '.unknown_allowed' detail: 'only a stored field (kind field) may hold UNKNOWN or NO_VALUE'].
  (aClass == PBCatalogConstraint and: [(anItem includesKey: 'level')
      and: [(anItem at: 'enforced' ifAbsent: [true]) ~~ false]]) ifTrue: [
    ^ self _invalid: aPath , '.level'
      detail: 'a level is the level of an operational rule: a Constraint states it only with enforced false'].
  aClass == PBEnumeration ifTrue: [
    | values |
    (PBTypeRegistry isValidName: (anItem at: 'name')) ifFalse: [
      ^ self _invalid: aPath , '.name' detail: (self repr: (anItem at: 'name'))
        , ' is not a dotted name (an enumeration is named like a type)'].
    values := (anItem at: 'values') asArray.
    ((values isEmpty or: [values asSet size ~= values size]) or: [values anySatisfy: [:v | self _isFalsy: v]]) ifTrue: [
      ^ self _invalid: aPath , '.values' detail: 'an enumeration has one or more distinct, non-empty values']].
  (aClass == PBCatalogAttribute and: [anItem includesKey: 'enumeration']) ifTrue: [
    ((anItem at: 'kind' ifAbsent: [nil]) ~= 'field' or: [self _isFalsy: (anItem at: 'values' ifAbsent: [nil])]) ifTrue: [
      ^ self _invalid: aPath , '.enumeration' detail: 'a stored field names an enumeration with its values'].
    (PBTypeRegistry isValidName: (anItem at: 'enumeration')) ifFalse: [
      ^ self _invalid: aPath , '.enumeration' detail: (self repr: (anItem at: 'enumeration'))
        , ' is not an enumeration name']].
  (aClass == PBCatalogAttribute and: [anItem includesKey: 'transitions']) ifTrue: [
    | problem |
    problem := self transitionsProblem: (anItem at: 'transitions')
      values: ((anItem at: 'kind' ifAbsent: [nil]) = 'field' ifTrue: [anItem at: 'values' ifAbsent: [nil]] ifFalse: [nil]).
    problem isNil ifFalse: [^ self _invalid: aPath , '.transitions' detail: problem]].
  ((aClass == PBCatalogEntity or: [aClass == PBCatalogRelationship]) or: [aClass == PBCatalogExtension]) ifTrue: [
    | names |
    names := aClass == PBCatalogExtension
      ifTrue: [((anItem at: 'entity' ifAbsent: [PBItemMap new]) at: 'disjoint_with' ifAbsent: [#()]) asArray]
      ifFalse: [(anItem at: 'disjoint_with' ifAbsent: [#()]) asArray].
    ((names anySatisfy: [:name | (PBTypeRegistry isValidName: name) not]) or: [names asSet size ~= names size]) ifTrue: [
      ^ self _invalid: aPath , '.disjoint_with' detail: 'a list of distinct type names']].
  (aClass == PBCatalogExtension and: [(self _extensionKind: anItem) ~= 'relationship']) ifTrue: [
    | elements |
    elements := (anItem at: 'elements' ifAbsent: [#()]) asArray.
    1 to: elements size do: [:i |
      | element |
      element := elements at: i.
      (((element includesKey: 'kind') not and: [element includesKey: 'target'])
          and: [(self _isFalsy: (element at: 'participant' ifAbsent: [nil])) not]) ifTrue: [
        ^ self _invalid: aPath , '.elements[' , (i - 1) printString , ']'
          detail: 'a participant role belongs to an Extension whose entity kind is relationship']]].
  ^ nil.

"What is wrong with the lifecycle aTransitions of a stored field whose declared values are aValues (nil: none
 declared), or nil (model.py transitions_problem, :304-324)."
PBCatalogModel class >> transitionsProblem: aTransitions values: aValues
  | values |
  (self _isFalsy: aValues) ifTrue: [^ 'a lifecycle belongs to a stored field that declares its values (Enum(...))'].
  values := aValues asArray.
  ((self _isDict: aTransitions) not or: [aTransitions isEmpty]) ifTrue: [
    ^ 'a lifecycle is a non-empty dict from a state to the list of the states an update may move it to'].
  (self _keysOf: aTransitions) do: [:state |
    | successors |
    successors := aTransitions at: state.
    ((self _isText: state) not or: [(values includes: state) not]) ifTrue: [
      ^ 'the state ' , (self repr: state) , ' is not a declared value ' , (self repr: values)].
    (self _isListOrTuple: successors) ifFalse: [
      ^ 'the transitions of ' , (self repr: state) , ' are a list of states, not ' , (self repr: successors)].
    successors isEmpty ifTrue: [
      ^ (self repr: state) , ' lists no transition: a final state is one that is not a key of the lifecycle'].
    successors asArray do: [:successor |
      ((self _isText: successor) not or: [(values includes: successor) not]) ifTrue: [
        ^ (self repr: state) , ' moves to ' , (self repr: successor) , ', which is not a declared value '
          , (self repr: values)]].
    successors asArray asSet size ~= successors size ifTrue: [^ (self repr: state) , ' lists a state twice']].
  ^ nil.

PBCatalogModel class >> _checkNames: aPath value: aValue
  (self _isListOrTuple: aValue) ifFalse: [
    ^ self _invalid: aPath detail: 'a list of str, not a ' , (self pyTypeName: aValue)].
  1 to: aValue size do: [:i |
    (self _isText: (aValue asArray at: i)) ifFalse: [
      ^ self _invalid: aPath , '[' , (i - 1) printString , ']'
        detail: 'a str, not a ' , (self pyTypeName: (aValue asArray at: i))]].

PBCatalogModel class >> _checkTextMap: aPath value: aValue
  (self _isDict: aValue) ifFalse: [
    ^ self _invalid: aPath detail: 'a dict from language tag to text, not a ' , (self pyTypeName: aValue)].
  (self _keysOf: aValue) do: [:tag |
    | text |
    text := aValue at: tag.
    (((self _isText: tag) and: [tag notEmpty]) and: [self _isText: text]) ifFalse: [
      ^ self _invalid: aPath detail: (self repr: tag) , ': ' , (self repr: text) , ' is not a language tag and its text']].

PBCatalogModel class >> _checkValue: aPath value: aValue
  | text |
  (aValue == PBUnknown default or: [aValue == PBNoValue default]) ifTrue: [
    ^ self _invalid: aPath detail: 'not a catalog value: ' , (PBCodec _pyRepr: aValue)
      , ' is written by a writer to a field that declares unknown_allowed, never stated by the model'].
  text := nil.
  [self _wire: aValue] on: PBValidationError do: [:e | text := e messageText. e return: nil].
  text isNil ifFalse: [^ self _invalid: aPath detail: 'not a canonical value without atoms: ' , text].

PBCatalogModel class >> _checkValueType: aPath value: aValue
  aValue isNil ifTrue: [^ nil].
  ((self _isText: aValue) and: [(self valueKinds includes: aValue) or: [PBTypeRegistry isValidName: aValue]]) ifFalse: [
    ^ self _invalid: aPath detail: (self repr: aValue) , ' is neither a value kind ' , (self repr: self valueKinds)
      , ', an entity type name nor None (undeclared)'].

PBCatalogModel class >> _checkField: aClass name: aName kind: aKind value: aValue path: aPath
  aKind = 'text' ifTrue: [
    | allowed |
    (self _isText: aValue) ifFalse: [^ self _invalid: aPath detail: 'a str, not a ' , (self pyTypeName: aValue)].
    (aName = 'cardinality' or: [aName = 'inverse_cardinality']) ifTrue: [
      (PBDeclarationChecks boundsOf: aValue) isNil ifTrue: [
        ^ self _invalid: aPath detail: (self repr: aValue) , ' is not a cardinality: ' , self cardinalityForms].
      ^ nil].
    allowed := self _enumerationOf: aName.
    (allowed notNil and: [(allowed includes: aValue) not]) ifTrue: [
      ^ self _invalid: aPath detail: (self repr: aValue) , ' is not one of ' , (self repr: allowed)].
    ^ nil].
  aKind = 'names' ifTrue: [^ self _checkNames: aPath value: aValue].
  aKind = 'bool' ifTrue: [
    (aValue == true or: [aValue == false]) ifFalse: [
      ^ self _invalid: aPath detail: 'a bool, not a ' , (self pyTypeName: aValue)].
    ^ nil].
  aKind = 'int' ifTrue: [
    (aValue isClassObject not and: [aValue isInteger]) ifFalse: [
      ^ self _invalid: aPath detail: 'an int, not a ' , (self pyTypeName: aValue)].
    ^ nil].
  aKind = 'language_map' ifTrue: [^ self _checkTextMap: aPath value: aValue].
  aKind = 'value' ifTrue: [^ self _checkValue: aPath value: aValue].
  aKind = 'values' ifTrue: [
    (self _isListOrTuple: aValue) ifFalse: [
      ^ self _invalid: aPath detail: 'a list of values, not a ' , (self pyTypeName: aValue)].
    1 to: aValue size do: [:i |
      self _checkValue: aPath , '[' , (i - 1) printString , ']' value: (aValue asArray at: i)].
    ^ nil].
  (aKind = 'ext' or: [aKind = 'map']) ifTrue: [
    ((self _isDict: aValue) and: [aValue keys allSatisfy: [:k | self _isText: k]]) ifFalse: [
      ^ self _invalid: aPath detail: 'a dict from str to a value'].
    (self _keysOf: aValue) do: [:k |
      self _checkValue: aPath , '[' , (self repr: k) , ']' value: (aValue at: k)].
    ^ nil].
  aKind = 'maps' ifTrue: [
    (self _isListOrTuple: aValue) ifFalse: [
      ^ self _invalid: aPath detail: 'a list of dicts from str to a value, not a ' , (self pyTypeName: aValue)].
    1 to: aValue size do: [:i |
      self _checkField: aClass name: aName kind: 'map' value: (aValue asArray at: i)
        path: aPath , '[' , (i - 1) printString , ']'].
    ^ nil].
  aKind = 'transitions' ifTrue: [
    ((self _isDict: aValue) and: [aValue associations allSatisfy: [:assoc |
        (self _isText: assoc key) and: [(self _isListOrTuple: assoc value)
          and: [assoc value asArray allSatisfy: [:state | self _isText: state]]]]]) ifFalse: [
      ^ self _invalid: aPath detail: 'a dict from a state to a list of states (str)'].
    ^ nil].
  aKind = 'expression' ifTrue: [^ self _checkRecord: PBCatalogExpression item: aValue path: aPath].
  aKind = 'record' ifTrue: [
    | found |
    found := self _recordType: aName item: aValue.
    found isNil ifTrue: [
      ^ self _invalid: aPath detail: 'a ' , (' or ' join: ((PBCatalogItems recordTypesOf: aName) collect: [:c |
        self shortName: c])) , ' item, not ' , (self repr: aValue)].
    ^ self _checkRecord: found item: aValue path: aPath].
  aKind = 'ast' ifTrue: [
    (((self _isList: aValue) or: [PBCatalogItems _is: aValue kindOf: PBFrozenList])
        and: [aValue notEmpty and: [self _isText: aValue asArray first]]) ifFalse: [
      ^ self _invalid: aPath detail: 'an expression tree is a list whose first item, the operator, is a str'].
    ^ self _checkValue: aPath value: aValue].
  aKind = 'parameters' ifTrue: [
    (self _isListOrTuple: aValue) ifFalse: [
      ^ self _invalid: aPath detail: 'a list of (name, value_type) pairs, not a ' , (self pyTypeName: aValue)].
    1 to: aValue size do: [:i |
      | pair where |
      pair := aValue asArray at: i.
      where := aPath , '[' , (i - 1) printString , ']'.
      (((self _isListOrTuple: pair) and: [pair size = 2])
          and: [(self _isText: pair asArray first) and: [pair asArray first notEmpty]]) ifFalse: [
        ^ self _invalid: where detail: (self repr: pair) , ' is not a (name, value_type) pair'].
      self _checkValueType: where value: (pair asArray at: 2)].
    ^ nil].
  aKind = 'entity_map' ifTrue: [^ self _checkEntityMap: aValue path: aPath].
  aKind = 'elements' ifTrue: [^ self _checkElements: aClass name: aName value: aValue path: aPath].
  ^ self _invalid: aPath detail: 'the field kind ' , (self repr: aKind) , ' has no model form'.

"The record type of anItem that the field aName of kind record refers to, by its required fields, or nil when it
 is none the field takes (model.py _record_type, :123-141)."
PBCatalogModel class >> _recordType: aName item: anItem
  | found |
  (self _isDict: anItem) ifFalse: [^ nil].
  found := (anItem includesKey: 'ast') ifTrue: [PBCatalogExpression] ifFalse: [
    (anItem includesKey: 'type_name') ifTrue: [
      (anItem includesKey: 'roles') ifTrue: [PBCatalogRelationship] ifFalse: [PBCatalogEntity]] ifFalse: [
    (anItem includesKey: 'scope') ifTrue: [PBCatalogConstraint] ifFalse: [
    (anItem includesKey: 'kind') ifTrue: [PBCatalogAttribute] ifFalse: [
    (anItem includesKey: 'target') ifTrue: [PBCatalogRole] ifFalse: [nil]]]]].
  found isNil ifTrue: [^ nil].
  ^ ((PBCatalogItems recordTypesOf: aName) includes: found) ifTrue: [found] ifFalse: [nil].

"The operations and states of a Migration (atoms.py MIGRATION_OPS, MIGRATION_STATES)."
PBCatalogModel class >> migrationOps
  ^ #('rename' 'change_type' 'relax' 'tighten' 'attribute_to_role' 'relation_to_relationship' 'reclassify' 'retire'
      'promote_note').

PBCatalogModel class >> migrationStates
  ^ #('declared' 'backfilling' 'complete').

"Check anItem, the model item of a Migration: the structure of its record, then its op and state (model.py
 check_migration_item, :582-590; atoms.py migration_problem, :693-706). PBValidationError 'Invalid catalog model
 at migration...: ...' names the first problem."
PBCatalogModel class >> checkMigrationItem: anItem
  | ext |
  self _checkRecord: PBMigration item: anItem path: 'migration'.
  (self migrationOps includes: (anItem at: 'op')) ifFalse: [
    ^ self _invalid: 'migration' detail: 'op is ' , (self repr: (anItem at: 'op')) , ', not one of '
      , (self repr: self migrationOps)].
  (self migrationStates includes: (anItem at: 'state')) ifFalse: [
    ^ self _invalid: 'migration' detail: 'state is ' , (self repr: (anItem at: 'state')) , ', not one of '
      , (self repr: self migrationStates)].
  ext := anItem at: 'ext' ifAbsent: [PBItemMap new].
  ((self _isDict: ext) and: [ext keys allSatisfy: [:k | self _isText: k]]) ifFalse: [
    ^ self _invalid: 'migration' detail: 'ext is not a map from str to a value'].
  ^ nil.

PBCatalogModel class >> _checkEntityMap: aValue path: aPath
  (self _isDict: aValue) ifFalse: [
    ^ self _invalid: aPath detail: 'a dict of entity-level fields, not a ' , (self pyTypeName: aValue)].
  (self _keysOf: aValue) do: [:key |
    | kind v |
    v := aValue at: key.
    kind := (self _isText: key) ifTrue: [PBCatalogItems _kindOf: key in: PBCatalogItems entityMapKinds] ifFalse: [nil].
    kind isNil ifTrue: [
      ^ self _invalid: aPath detail: (self repr: key) , ' is not an entity-level field; they are '
        , (self repr: ((1 to: PBCatalogItems entityMapKinds size by: 2) collect: [:i | PBCatalogItems entityMapKinds at: i]) asArray)].
    key = 'kind'
      ifTrue: [
        ((self _isText: v) and: [#('entity' 'relationship') includes: v]) ifFalse: [
          ^ self _invalid: aPath , '[' , (self repr: key) , ']' detail: (self repr: v)
            , ' is not one of [''entity'', ''relationship'']']]
      ifFalse: [
        self _checkField: PBCatalogEntity name: key kind: kind value: v path: aPath , '[' , (self repr: key) , ']']].

PBCatalogModel class >> _checkElements: aClass name: aName value: aValue path: aPath
  | allowed items |
  (self _isListOrTuple: aValue) ifFalse: [
    ^ self _invalid: aPath detail: 'a list of items, not a ' , (self pyTypeName: aValue)].
  allowed := PBCatalogItems _elementTypesOf: aClass name: aName.
  items := aValue asArray.
  1 to: items size do: [:i |
    | item itemPath element |
    item := items at: i.
    itemPath := aPath , '[' , (i - 1) printString , ']'.
    (self _isDict: item) ifFalse: [
      ^ self _invalid: itemPath detail: 'an item is a dict of its fields, not a ' , (self pyTypeName: item)].
    element := (allowed size = 1 and: [allowed first == PBCatalogExtension or: [allowed first == PBEnumeration]])
      ifTrue: [allowed first]
      ifFalse: [self itemType: item allowed: allowed].
    element isNil ifTrue: [
      ^ self _invalid: itemPath detail: 'not one of ' , (self repr: (allowed collect: [:c | self shortName: c]))
        , ' (an Attribute has kind, a Role target, a Constraint scope)'].
    self _checkRecord: element item: item path: itemPath.
    (element == PBCatalogIntent and: [self reservedIntentNames includes: (item at: 'name')]) ifTrue: [
      ^ self _invalid: itemPath , '.name' detail: (self repr: (item at: 'name'))
        , ' is reserved: the intent log names the primitive operation ' , (self repr: (item at: 'name')) , ' so'].
    element == PBCatalogRole ifTrue: [
      | participant |
      participant := item at: 'participant' ifAbsent: [false].
      (aName = 'roles' and: [participant ~~ true]) ifTrue: [
        ^ self _invalid: itemPath detail: 'a role of a relationship has participant true'].
      (aName = 'attributes' and: [(self _isFalsy: participant) not]) ifTrue: [
        ^ self _invalid: itemPath detail: 'a participant role is listed in a Relationship''s roles, not in attributes']]].
  (aClass == PBCatalogModule and: [aName = 'enumerations']) ifTrue: [
    | names |
    names := items collect: [:item | item at: 'name'].
    names = (_PBNames sorted: names asSet asArray) ifFalse: [
      ^ self _invalid: aPath detail: 'a module''s enumerations are distinct and in code-point order of their names']].
  (aClass == PBCatalogRelationship and: [aName = 'roles' and: [items size < 2]]) ifTrue: [
    ^ self _invalid: aPath detail: 'a relationship has two or more roles'].

"The record type of the element anItem by its required fields (_item_type): an Attribute has kind, a Role target,
 a Constraint scope, any other is an Intent; nil when that type is not among anAllowed."
PBCatalogModel class >> itemType: anItem allowed: anAllowed
  | found |
  found := (anItem includesKey: 'kind')
    ifTrue: [PBCatalogAttribute]
    ifFalse: [(anItem includesKey: 'target')
      ifTrue: [PBCatalogRole]
      ifFalse: [(anItem includesKey: 'scope') ifTrue: [PBCatalogConstraint] ifFalse: [PBCatalogIntent]]].
  ^ (anAllowed includes: found) ifTrue: [found] ifFalse: [nil].

"=== the canonical form (canonical_form) =========================================="

PBCatalogModel class >> canonicalBytes: aModel
  ^ MessagePack encode: (self _wire: (self expanded: aModel)).

"The expanded model canonicalBytes: encodes: a PBFrozenDict of its parts in code-point order, each item a
 PBFrozenDict of its fields without the defaults, sorted (model.py :692-704)."
PBCatalogModel class >> expanded: aModel
  | out |
  self check: aModel.
  out := PBItemMap new.
  out at: 'entities' put: (self _expandedEntities: (aModel at: 'entities')).
  out at: 'module_set' put: (PBTuple withAll: (aModel at: 'module_set') asArray).
  out at: 'modules' put: (self _sortedMap: (aModel at: 'modules') collect: [:item | self _expand: PBCatalogModule item: item]).
  (aModel includesKey: 'code_entities') ifTrue: [
    out at: 'code_entities' put: (self _expandedEntities: (aModel at: 'code_entities'))].
  #('enumerations' 'code_enumerations') do: [:top |
    (self _isFalsy: (aModel at: top ifAbsent: [nil])) ifFalse: [
      out at: top put: (self _sortedMap: (aModel at: top) collect: [:item | self _expand: PBEnumeration item: item])]].
  (self _isFalsy: (aModel at: 'ext' ifAbsent: [nil])) ifFalse: [
    out at: 'ext' put: (self _sortedMap: (aModel at: 'ext') collect: [:v | self frozen: v])].
  ^ self _sortedMap: out collect: [:v | v].

PBCatalogModel class >> _expandedEntities: anEntities
  ^ self _sortedMap: anEntities collect: [:item |
    self _expand: ((item includesKey: 'roles') ifTrue: [PBCatalogRelationship] ifFalse: [PBCatalogEntity]) item: item].

PBCatalogModel class >> _expand: aClass item: anItem
  | kinds out |
  kinds := PBCatalogItems fieldKindsOf: aClass.
  out := OrderedCollection new.
  (self _sortedKeys: anItem) do: [:name |
    | kind value |
    kind := PBCatalogItems _kindOf: name in: kinds.
    value := anItem at: name.
    ((aClass requiredFields includes: name) not
        and: [PBCatalogItems _isDefault: value name: name kind: kind class: aClass]) ifFalse: [
      out add: name -> (self _expandedValue: aClass name: name kind: kind value: value)]].
  ^ PBFrozenDict withAssociations: out asArray.

PBCatalogModel class >> _expandedValue: aClass name: aName kind: aKind value: aValue
  (aKind = 'names' or: [aKind = 'values']) ifTrue: [^ PBTuple withAll: (aValue asArray collect: [:v | self frozen: v])].
  aKind = 'maps' ifTrue: [
    ^ PBTuple withAll: (aValue asArray collect: [:one | self _sortedMap: one collect: [:v | self frozen: v]])].
  (#('language_map' 'ext' 'map') includes: aKind) ifTrue: [^ self _sortedMap: aValue collect: [:v | self frozen: v]].
  aKind = 'transitions' ifTrue: [^ self _sortedMap: aValue collect: [:v | PBTuple withAll: v asArray]].
  aKind = 'parameters' ifTrue: [
    ^ PBTuple withAll: (aValue asArray collect: [:pair | PBTuple withAll: { pair asArray first. pair asArray last }])].
  aKind = 'expression' ifTrue: [^ self _expand: PBCatalogExpression item: aValue].
  aKind = 'entity_map' ifTrue: [
    | out |
    out := OrderedCollection new.
    (self _sortedKeys: aValue) do: [:key |
      (PBCatalogItems _isEntityMapDefault: (aValue at: key) key: key) ifFalse: [
        out add: key -> (self _expandedValue: PBCatalogEntity name: key
          kind: (PBCatalogItems _kindOf: key in: PBCatalogItems entityMapKinds) value: (aValue at: key))]].
    ^ PBFrozenDict withAssociations: out asArray].
  aKind = 'elements' ifTrue: [
    | allowed |
    allowed := PBCatalogItems _elementTypesOf: aClass name: aName.
    ^ PBTuple withAll: (aValue asArray collect: [:item |
      self _expand: (allowed size = 1 ifTrue: [allowed first] ifFalse: [self itemType: item allowed: allowed])
        item: item])].
  "text, bool, int, value, ast"
  ^ self frozen: aValue.

"A PBFrozenDict of the pairs of the map aMap, its keys in code-point order, each value through aBlock."
PBCatalogModel class >> _sortedMap: aMap collect: aBlock
  ^ PBFrozenDict withAssociations: ((self _sortedKeys: aMap) collect: [:k | k -> (aBlock value: (aMap at: k))]).

"aValue with each Dictionary inside it a PBFrozenDict in the order of its keys (_keysOf:, see the module comment)
 and each OrderedCollection an Array; every other value as it is (an Array is a list, a PBTuple a tuple). Any
 depth: an explicit stack."
PBCatalogModel class >> frozen: aValue
  (self _frozenItems: aValue) isNil ifTrue: [^ aValue].
  ^ _PBValueFrame fold: aValue
    children: [:v | self _frozenItems: v]
    leaf: [:v | v]
    node: [:v :results | self _frozenNode: v results: results].

PBCatalogModel class >> _frozenItems: aValue
  aValue isClassObject ifTrue: [^ nil].
  (self _isDict: aValue) ifTrue: [
    | out |
    out := OrderedCollection new.
    (self _keysOf: aValue) do: [:k | out add: k; add: (aValue at: k)].
    ^ out asArray].
  (self _isList: aValue) ifTrue: [^ aValue asArray].
  ^ nil.

PBCatalogModel class >> _frozenNode: aValue results: anArray
  (self _isDict: aValue) ifTrue: [
    ^ PBFrozenDict withAssociations: ((1 to: anArray size // 2) asArray collect: [:i |
      (anArray at: 2 * i - 1) -> (anArray at: 2 * i)])].
  ^ anArray.

"The wire form of aValue (canonical value, no atoms), as rc6's codec.encode_value with _refuse_atom writes it."
PBCatalogModel class >> _wire: aValue
  ^ PBCodec toWire: (self frozen: aValue) atomRef: [:atom |
    PBValidationError signal: 'a catalog value holds no atoms, not a ' , (PBRegistryRoots _pyTypeName: atom)].

"=== helpers ===================================================================="

"Python's type(aValue).__name__ for a value of a model: a Dictionary is a dict, an Array or an OrderedCollection
 a list; anything else as PBRegistryRoots names it."
PBCatalogModel class >> pyTypeName: aValue
  aValue isClassObject ifTrue: [^ 'type'].
  (self _isDict: aValue) ifTrue: [^ 'dict'].
  (self _isList: aValue) ifTrue: [^ 'list'].
  ^ PBRegistryRoots _pyTypeName: aValue.

"Python's repr of aValue, a Dictionary shown with its keys in its order (_keysOf:)."
PBCatalogModel class >> repr: aValue
  (self _isText: aValue) ifTrue: [^ PBCodec _pyRepr: aValue].
  ^ PBCodec _pyRepr: (self _reprForm: aValue).

PBCatalogModel class >> _reprForm: aValue
  ^ _PBValueFrame fold: aValue
    children: [:v | self _frozenItems: v]
    leaf: [:v | v]
    node: [:v :results |
      (self _isDict: v)
        ifTrue: [PBFrozenDict withAssociations: ((1 to: results size // 2) asArray collect: [:i |
          (results at: 2 * i - 1) -> (results at: 2 * i)])]
        ifFalse: [results]].

"'Module' of proto_db.catalog.Module (model.py _short)."
PBCatalogModel class >> shortName: aClass
  ^ (aClass typeName subStrings: '.') last.

PBCatalogModel class >> _sortedKeys: aMap
  (aMap isKindOf: PBFrozenDict) ifTrue: [^ _PBNames sorted: aMap keys].
  ^ _PBNames sorted: aMap keys asArray.

"The keys of aMap in its order: a PBFrozenDict's or a PBItemMap's insertion order; a plain Dictionary, which has
 no order, in code-point order."
PBCatalogModel class >> _keysOf: aMap
  ^ PBItemMap keysOf: aMap.

"A Python dict: a Dictionary (a PBItemMap included) or a PBValueItemMap, the map of a model that is a value."
PBCatalogModel class >> _isDict: aValue
  ^ aValue isClassObject not and: [(aValue isKindOf: Dictionary) or: [aValue isKindOf: PBValueItemMap]].

PBCatalogModel class >> _isText: aValue
  ^ aValue isClassObject not and: [aValue isString and: [aValue isSymbol not]].

"A Python list: an Array, an OrderedCollection or a ValueSequence (the list of a model that is a value)."
PBCatalogModel class >> _isList: aValue
  ^ aValue isClassObject not and: [(aValue isKindOf: Array)
    or: [(aValue isKindOf: OrderedCollection) or: [aValue isKindOf: ValueSequence]]].

"type(value) in (list, tuple)."
PBCatalogModel class >> _isListOrTuple: aValue
  ^ (self _isList: aValue) or: [aValue isClassObject not and: [aValue isKindOf: PBTuple]].

"Python's not value, for the values a model holds: None, False, 0, an empty str or collection."
PBCatalogModel class >> _isFalsy: aValue
  aValue isNil ifTrue: [^ true].
  aValue == false ifTrue: [^ true].
  aValue == true ifTrue: [^ false].
  aValue isClassObject ifTrue: [^ false].
  aValue isNumber ifTrue: [^ aValue = 0].
  (aValue isString or: [(aValue isKindOf: Collection) or: [(aValue isKindOf: PBFrozenDict)
      or: [(aValue isKindOf: _PBSequence) or: [aValue isKindOf: PBValueItemMap]]]])
    ifTrue: [^ aValue isEmpty].
  ^ false.

"=== to_atoms (model.py :468-534; phase 5, Task 8) ======================================================

 The records of a checked model, not yet saved: what an install writes to __semanticCatalog. No field is written at
 its default; code_entities only when the model has it; enumerations and code_enumerations only when not empty;
 the maps of records are PBDictionaries keyed by name (the engine's own unlinked maps, as the add-if-absent merges
 build them), the sequences PBTuples, the maps of values PBFrozenDicts in the item's order. Engine code: it builds
 records from plain data (no user code), so it may run under the space root (P-C)."

PBCatalogModel class >> toAtoms: aModel
  | modules fields |
  self check: aModel.
  modules := PBDictionary new.
  (PBRegistry _sortByCodePoint: (self _keysOf: (aModel at: 'modules')) asArray) do: [:name |
    modules := modules _engineAt: name put: (self _build: PBCatalogModule item: ((aModel at: 'modules') at: name))].
  fields := OrderedCollection new.
  fields add: 'modules' -> modules.
  fields add: 'module_set' -> (PBTuple withAll: (aModel at: 'module_set') asArray).
  fields add: 'entities' -> (self _entityDictionary: (aModel at: 'entities')).
  (aModel includesKey: 'code_entities') ifTrue: [
    fields add: 'code_entities' -> (self _entityDictionary: (aModel at: 'code_entities'))].
  #('enumerations' 'code_enumerations') do: [:top |
    | map |
    map := aModel at: top ifAbsent: [nil].
    (map notNil and: [map isEmpty not]) ifTrue: [| dict |
      dict := PBDictionary new.
      (PBRegistry _sortByCodePoint: (self _keysOf: map) asArray) do: [:name |
        dict := dict _engineAt: name put: (self _build: PBEnumeration item: (map at: name))].
      fields add: top -> dict]].
  ((aModel at: 'ext' ifAbsent: [nil]) notNil and: [(aModel at: 'ext') isEmpty not]) ifTrue: [
    fields add: 'ext' -> (self _frozenMap: (aModel at: 'ext'))].
  ^ PBSemanticCatalog withFields: fields asArray.

PBCatalogModel class >> _entityDictionary: anEntities
  | out |
  out := PBDictionary new.
  (PBRegistry _sortByCodePoint: (self _keysOf: anEntities) asArray) do: [:name |
    | item |
    item := anEntities at: name.
    out := out _engineAt: name
      put: (self _build: ((item includesKey: 'roles') ifTrue: [PBCatalogRelationship] ifFalse: [PBCatalogEntity]) item: item)].
  ^ out.

"model.py _build: a record of aClass with the fields of anItem in the class's field order, a field at its default
 left out (a required one always written)."
PBCatalogModel class >> _build: aClass item: anItem
  | kinds fields |
  kinds := PBCatalogItems fieldKindsOf: aClass.
  fields := OrderedCollection new.
  1 to: kinds size by: 2 do: [:i |
    | name kind |
    name := kinds at: i.
    kind := kinds at: i + 1.
    (anItem includesKey: name) ifTrue: [| value |
      value := anItem at: name.
      ((aClass requiredFields includes: name) not and: [PBCatalogItems _isDefault: value name: name kind: kind class: aClass])
        ifFalse: [fields add: name -> (self _recordValue: value class: aClass name: name kind: kind)]]].
  ^ aClass withFields: fields asArray.

"A map of values as a record stores it: a PBFrozenDict of its pairs, in its order."
PBCatalogModel class >> _frozenMap: aMap
  ^ PBFrozenDict withAssociations: ((self _keysOf: aMap) asArray collect: [:k | k -> (aMap at: k)]).

"model.py _record_value."
PBCatalogModel class >> _recordValue: aValue class: aClass name: aName kind: aKind
  (#('names' 'values') includes: aKind) ifTrue: [^ PBTuple withAll: aValue asArray].
  aKind = 'maps' ifTrue: [^ PBTuple withAll: (aValue asArray collect: [:one | self _frozenMap: one])].
  (#('language_map' 'ext' 'map') includes: aKind) ifTrue: [^ self _frozenMap: aValue].
  aKind = 'transitions' ifTrue: [
    ^ PBFrozenDict withAssociations: ((PBRegistry _sortByCodePoint: (self _keysOf: aValue) asArray)
      collect: [:state | state -> (PBTuple withAll: (aValue at: state) asArray)])].
  aKind = 'parameters' ifTrue: [^ PBTuple withAll: (aValue asArray collect: [:pair | PBTuple withAll: { pair first. pair last }])].
  aKind = 'expression' ifTrue: [^ self _build: PBCatalogExpression item: aValue].
  aKind = 'record' ifTrue: [^ self _build: (self _recordType: aName item: aValue) item: aValue].
  aKind = 'entity_map' ifTrue: [| pairs |
    pairs := OrderedCollection new.
    (self _keysOf: aValue) do: [:key | | v |
      v := aValue at: key.
      (PBCatalogItems _isEntityMapDefault: v key: key) ifFalse: [
        pairs add: key -> (self _recordValue: v class: PBCatalogEntity name: key
          kind: (PBCatalogItems _kindOf: key in: PBCatalogItems entityMapKinds))]].
    ^ PBFrozenDict withAssociations: pairs asArray].
  aKind = 'elements' ifTrue: [| allowed |
    allowed := PBCatalogItems _elementTypesOf: aClass name: aName.
    ^ PBTuple withAll: (aValue asArray collect: [:item |
      self _build: (allowed size = 1 ifTrue: [allowed first] ifFalse: [self itemType: item allowed: allowed]) item: item])].
  "text, bool, int, value, ast"
  ^ aValue.
