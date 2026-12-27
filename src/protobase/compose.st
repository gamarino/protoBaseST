"-- compose.st: PBComposition, the composition of a semantic catalog and the reading of a composed model --

Phase 3 of the rc6 parity programme, Task 8. proto_db v2.0.0rc6 composes the entities of a semantic catalog from
the modules' contributions in proto_db/semantic/compose.py (the normative fold: compose_modules :1047, compose
:485), and reads a composed model there too (describe :1096, describe_enumeration :1167, linearization :1189,
subtypes :1201, is_a :1217, index_paths :1222). PBComposition ports them with rc6's texts:

  PBComposition composeModules: aDictionary
      the catalog model of the Module items aDictionary (module name -> item, as PBCatalogItems moduleItem:in:
      answers them or a stored catalog holds them): module_set, the items, the entities composed in the load
      order of their depends, and the enumerations when a module declares one; the composed model is checked
      (PBCatalogModel check:). A composition rc6 refuses is PBValidationError 'Semantic composition: <detail>'
  PBComposition compose: aRegistry
      the model of the code of aRegistry (compose): composeModules: of each module's item, then the writer's
      refusal of a rule this revision cannot enforce or check (constraints.py check_enforceable), which is
      PBNotSupportedError
  PBComposition describe: aTypeName in: aModel notes: aNotes conflicts: aConflicts
      the composed entity aTypeName of aModel as neutral data (Dictionaries, Arrays, Strings and canonical
      values): its fields plus kind, value_type_enforced on every stored field with a value type,
      values_enforced on every field with values, every rule's level (with not_enforced or not_checked where
      the engine cannot do what it declares), the rule of each current required field, and notes and conflicts
      when aNotes ({subject: {kind: value}}) or aConflicts ([{subject, kind, statements}]) hold some about the
      type. A type the model does not describe is PBValidationError 'The semantic catalog describes no type
      <name>; it describes [<names>]' (compose.py:1083, decision P3-2); a retired type is refused too, and a
      retired element left out (D78). describe:in: is describe:in:notes:conflicts: with neither
  PBComposition describeEnumeration: aName in: aModel
      the named enumeration: name, values, enforced, meaning when it has one, level and fields
  PBComposition linearizationOf: aTypeName in: aModel    the type and its supertypes in C3 order (an Array)
  PBComposition subtypesOf: aTypeName in: aModel         the type and every type whose supertypes reach it (a Set)
  PBComposition is: aTypeName a: aSupertype in: aModel   is_a
  PBComposition indexPathsOf: aRole of: aTypeName in: aModel
                                                         index_paths: {path, index, maintained_key} per index_by

and the rules describe reads (rules.py effective_level, reported_level, unchecked_reason, required_constraint;
constraints.py unenforced_reason, awaiting_audit, atoms_in_ends): PBComposition effectiveLevel:,
reportedLevel:of:, uncheckedReason:of:, unenforcedReason:of:, requiredConstraint:of:.

Order (decision P3-12). rc6's items are Python dicts, which keep insertion order, and that order reaches what
rc6 answers: the keys of a composed item and of describe's answer (an MCP client reads describe's JSON in rc6's
order, mcp_server.py:188), and which failure a refusal names first. Every map the composition builds is a
PBItemMap (itemmap.st), which keeps the order its keys were first put in, and the fold writes them in rc6's
order, field by field: the fields of one definition folded in the order the item states them (new.items()), a
type's elements in the place each is first defined (the fold of the linearization from the last node first), the
provenance as the definer then the modifiers in load order, the types by first contribution, and describe's
additions (kind, value_type_enforced, values_enforced, not_enforced, not_checked, level) where rc6 adds them. A
map stated as a plain Dictionary, which has no order, is read in code-point order of its keys (PBCatalogModel
_keysOf:)."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/codec'.
Import from: 'protobase/catalog'.
Import from: 'protobase/modreg'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/catalogitems'.
Import from: 'protobase/catalogmodel'.

Object subclass: #PBComposition.

"=== constants ================================================================="

"Fields any module may redefine (_FREE); every other stated field is structural."
PBComposition class >> freeFields
  ^ #('label' 'help' 'group' 'order' 'meaning' 'synonyms' 'caveats' 'examples' 'default' 'sensitivity' 'deprecated'
      'certification' 'ext').

"Constraint fields that are not structural (_FREE_CONSTRAINT); enforced is structural (D77)."
PBComposition class >> freeConstraintFields
  ^ #('level' 'meaning' 'message' 'examples_conforming' 'examples_violating' 'ext').

"Entity-level fields any module may redefine (_FREE_ENTITY)."
PBComposition class >> freeEntityFields
  ^ #('meaning' 'label' 'help' 'synonyms' 'certification').

"The levels a commit checks (rules.py CHECKED_LEVELS)."
PBComposition class >> checkedLevels
  ^ #('warned' 'audited').

"The operators an enforced invariant combines its own attributes with (constraints.py _COMBINING)."
PBComposition class >> combiningOperators
  ^ #('+' '-' '*' '==' '!=' '<' '<=' '>' '>=' 'and' 'or' 'not' 'is_missing' 'is_unknown' 'has_no_value').

PBComposition class >> _invalid: aDetail
  ^ PBValidationError signal: 'Semantic composition: ' , aDetail.

PBComposition class >> repr: aValue
  ^ PBCatalogModel repr: aValue.

"=== the element kinds and defaults =============================================="

"'attribute', 'role', 'constraint' or 'intent' (_element_type)."
PBComposition class >> elementType: anItem
  (anItem includesKey: 'kind') ifTrue: [^ 'attribute'].
  (anItem includesKey: 'target') ifTrue: [^ 'role'].
  (anItem includesKey: 'scope') ifTrue: [^ 'constraint'].
  ^ 'intent'.

"{ the default } of aField in FIELD_DEFAULTS, or nil."
PBComposition class >> _defaultOf: aField
  | defaults |
  defaults := PBCatalogItems fieldDefaults.
  1 to: defaults size by: 2 do: [:i | (defaults at: i) = aField ifTrue: [^ { defaults at: i + 1 }]].
  ^ nil.

"Python's value == default with the same type, for a default that is a bool or a str."
PBComposition class >> _isAtDefault: aValue field: aField
  | default |
  default := self _defaultOf: aField.
  default isNil ifTrue: [^ false].
  ^ PBCatalogItems _is: aValue sameAs: default first.

"Python's a != b or type(a) is not type(b), for two values of an item."
PBComposition class >> _differs: aValue from: anOther
  (PBCatalogModel pyTypeName: aValue) = (PBCatalogModel pyTypeName: anOther) ifFalse: [^ true].
  ^ (PBCatalogItems plain: aValue) ~= (PBCatalogItems plain: anOther).

PBComposition class >> _truthy: aValue
  ^ (PBCatalogModel _isFalsy: aValue) not.

PBComposition class >> _copy: aValue
  ^ PBCatalogItems copy: aValue.

PBComposition class >> _where: aModule type: aTypeName element: anElement field: aField
  | out |
  out := 'module ' , (self repr: aModule) , ', type ' , (self repr: aTypeName).
  anElement isNil ifFalse: [out := out , ', element ' , (self repr: anElement)].
  aField isNil ifFalse: [out := out , ', field ' , (self repr: aField)].
  ^ out.

PBComposition class >> _refusal: aModule type: aTypeName element: anElement field: aField detail: aDetail subtype: aBoolean
  aBoolean ifTrue: [
    ^ self _invalid: (self _where: aModule type: aTypeName element: anElement field: aField)
      , ': a subtype may not change an inherited element''s structure (a role, query, aggregate or invariant typed by '
      , 'the supertype reads and writes the subtype''s instances through the supertype''s declaration); ' , aDetail].
  ^ self _invalid: (self _where: aModule type: aTypeName element: anElement field: aField)
    , ': a structural field is refused without a declared migration; ' , aDetail.

"=== the fold ==================================================================="

"Fold the definition aNew into the composed element anExisting (_merge, compose.py:530-564)."
PBComposition class >> _merge: anExisting with: aNew module: aModule type: aTypeName subtype: aBoolean contributors: aContributors
  | name kind new free computed provenance |
  name := anExisting at: 'name'.
  kind := self elementType: anExisting.
  (self elementType: aNew) = kind ifFalse: [
    ^ self _refusal: aModule type: aTypeName element: name field: 'kind'
      detail: 'it is a ' , kind , ' and is redefined as a ' , (self elementType: aNew) subtype: aBoolean].
  free := kind = 'constraint' ifTrue: [self freeConstraintFields] ifFalse: [self freeFields].
  new := aNew.
  (kind = 'constraint' and: [(aNew includesKey: 'enforced') not]) ifTrue: [
    "{**new, 'enforced': True}: a copy in new's order, enforced last."
    new := PBItemMap new.
    (PBCatalogModel _keysOf: aNew) do: [:k | new at: k put: (aNew at: k)].
    new at: 'enforced' put: true].
  kind = 'intent' ifTrue: [free := free , #('languages')].
  computed := kind = 'attribute' and: [(anExisting at: 'kind' ifAbsent: [nil]) = 'computed'].
  ((computed and: [(new at: 'kind' ifAbsent: [nil]) = 'computed'])
      and: [(new includesKey: 'expression') or: [new includesKey: 'languages']]) ifTrue: [
    anExisting removeKey: 'expression' ifAbsent: [nil].
    anExisting removeKey: 'languages' ifAbsent: [nil]].
  (PBCatalogModel _keysOf: new) do: [:field |
    | value |
    value := new at: field.
    (#('name' 'provenance' 'inherited_from') includes: field) ifFalse: [
      ((free includes: field) or: [computed and: [field = 'expression' or: [field = 'languages']]])
        ifTrue: [anExisting at: field put: (self _copy: value)]
        ifFalse: [
          (field = 'parameters' and: [kind = 'intent' and: [anExisting includesKey: 'parameters']])
            ifTrue: [
              anExisting at: field put: (self _mergedParameters: (anExisting at: field) with: value module: aModule
                type: aTypeName name: name subtype: aBoolean)]
            ifFalse: [
              | current |
              current := (anExisting includesKey: field)
                ifTrue: [{ anExisting at: field }]
                ifFalse: [self _defaultOf: field].
              current isNil
                ifTrue: [anExisting at: field put: (self _copy: value)]
                ifFalse: [
                  (self _differs: current first from: value) ifTrue: [
                    ^ self _refusal: aModule type: aTypeName element: name field: field
                      detail: 'the composed value is ' , (self repr: current first) , ' and the redefinition states '
                        , (self repr: value) subtype: aBoolean]]]]]].
  provenance := (anExisting at: 'provenance' ifAbsent: [#()]) asArray.
  ((aContributors isNil or: [aContributors isEmpty]) ifTrue: [{ aModule }] ifFalse: [aContributors asArray]) do: [:each |
    (provenance includes: each) ifFalse: [provenance := provenance copyWith: each]].
  anExisting at: 'provenance' put: provenance.

PBComposition class >> _mergedParameters: anExisting with: aNew module: aModule type: aTypeName name: aName subtype: aBoolean
  | existing new out |
  existing := anExisting asArray collect: [:pair | pair asArray].
  new := aNew asArray collect: [:pair | pair asArray].
  (existing collect: [:pair | pair first]) = (new collect: [:pair | pair first]) ifFalse: [
    ^ self _refusal: aModule type: aTypeName element: aName field: 'parameters'
      detail: 'the composed parameters are ' , (self repr: (existing collect: [:pair | pair first]))
        , ' and the redefinition''s ' , (self repr: (new collect: [:pair | pair first])) subtype: aBoolean].
  out := OrderedCollection new.
  1 to: existing size do: [:i |
    | parameter kind stated |
    parameter := (existing at: i) first.
    kind := (existing at: i) last.
    stated := (new at: i) last.
    ((stated notNil and: [kind notNil]) and: [stated ~= kind]) ifTrue: [
      ^ self _refusal: aModule type: aTypeName element: aName field: 'parameters'
        detail: 'the parameter ' , (self repr: parameter) , ' is a ' , (self repr: kind)
          , ' and the redefinition states ' , (self repr: stated) subtype: aBoolean].
    out add: { parameter. kind isNil ifTrue: [stated] ifFalse: [kind] }].
  ^ out asArray.

"A new own fold of aTypeName (_Own): a Dictionary of type_name, entity, elements (by name) and their names in
 order, constraints likewise, provenance and first."
PBComposition class >> _newOwn: aTypeName first: anInteger
  ^ PBItemMap new
    at: 'type_name' put: aTypeName; at: 'entity' put: PBItemMap new;
    at: 'elements' put: PBItemMap new; at: 'element_names' put: OrderedCollection new;
    at: 'constraints' put: PBItemMap new; at: 'constraint_names' put: OrderedCollection new;
    at: 'provenance' put: OrderedCollection new; at: 'first' put: anInteger;
    yourself.

"The items of anOwn's elements (or constraints, aKey 'constraints'), in order."
PBComposition class >> _items: anOwn at: aKey
  | names |
  names := anOwn at: (aKey = 'elements' ifTrue: ['element_names'] ifFalse: ['constraint_names']).
  ^ names asArray collect: [:name | (anOwn at: aKey) at: name].

PBComposition class >> _add: anItem named: aName to: anOwn at: aKey
  (anOwn at: aKey) at: aName put: anItem.
  (anOwn at: (aKey = 'elements' ifTrue: ['element_names'] ifFalse: ['constraint_names'])) add: aName.

PBComposition class >> _foldEntityFields: anOwn entity: anEntity module: aModule
  | entity |
  entity := anOwn at: 'entity'.
  (PBCatalogModel _keysOf: anEntity) do: [:field |
    | value |
    value := anEntity at: field.
    (self freeEntityFields includes: field)
      ifTrue: [entity at: field put: (self _copy: value)]
      ifFalse: [
        ((entity includesKey: field) and: [(PBCatalogItems plain: (entity at: field)) ~= (PBCatalogItems plain: value)])
          ifTrue: [
            ^ self _invalid: (self _where: aModule type: (anOwn at: 'type_name') element: nil field: field)
              , ': the composed value is ' , (self repr: (entity at: field)) , ' and the extension states '
              , (self repr: value) , ' (a structural field)']
          ifFalse: [entity at: field put: (self _copy: value)]]].

"The own fold of every type (_own_folds): a Dictionary type name -> own, and their names by first contribution."
PBComposition class >> _ownFolds: aModules order: anOrder
  | owns names |
  owns := PBItemMap new.
  names := OrderedCollection new.
  anOrder do: [:module |
    | moduleItem |
    moduleItem := aModules at: module.
    ((moduleItem at: 'extensions' ifAbsent: [#()]) asArray) do: [:extension |
      | typeName own entity onAtoms |
      typeName := extension at: 'extends'.
      own := owns at: typeName ifAbsent: [nil].
      own isNil ifTrue: [
        own := self _newOwn: typeName first: names size.
        owns at: typeName put: own.
        names add: typeName].
      ((own at: 'provenance') includes: module) ifFalse: [(own at: 'provenance') add: module].
      entity := extension at: 'entity' ifAbsent: [PBItemMap new].
      self _foldEntityFields: own entity: entity module: module.
      (((self _truthy: (moduleItem at: 'keys_enforced' ifAbsent: [nil]))
          and: [(entity at: 'kind' ifAbsent: [nil]) = 'relationship'])
          and: [self _truthy: (entity at: 'key' ifAbsent: [nil])]) ifTrue: [
        (own at: 'entity') at: 'key_enforced' put: true].
      onAtoms := (self _truthy: (moduleItem at: 'invariants_enforced' ifAbsent: [nil]))
        and: [((own at: 'entity') at: 'kind' ifAbsent: [nil]) = 'relationship'].
      ((extension at: 'elements' ifAbsent: [#()]) asArray) do: [:item |
        | key found |
        key := (self elementType: item) = 'constraint' ifTrue: ['constraints'] ifFalse: ['elements'].
        found := (own at: key) at: (item at: 'name') ifAbsent: [nil].
        found isNil
          ifTrue: [
            found := self _copy: item.
            found at: 'provenance' put: { module }.
            self _add: found named: (item at: 'name') to: own at: key]
          ifFalse: [
            self _merge: found with: item module: module type: typeName subtype: false contributors: nil].
        ((onAtoms and: [key = 'constraints']) and: [(found at: 'enforced' ifAbsent: [true]) ~~ false]) ifTrue: [
          found at: 'atoms_enforced' put: true]]]].
  names do: [:typeName |
    | own kind |
    own := owns at: typeName.
    kind := (own at: 'entity') at: 'kind' ifAbsent: ['entity'].
    (own at: 'element_names') do: [:name |
      ((self _truthy: (((own at: 'elements') at: name) at: 'participant' ifAbsent: [nil])) and: [kind ~= 'relationship'])
        ifTrue: [
          ^ self _invalid: 'type ' , (self repr: typeName) , ', element ' , (self repr: name)
            , ': a participant role belongs to a relationship, and the type''s kind is ' , (self repr: kind)]]].
  ^ { owns. names asArray }.

"The supertypes an own fold declares (an Array)."
PBComposition class >> _supertypesOf: anOwn
  ^ ((anOwn at: 'entity') at: 'supertypes' ifAbsent: [#()]) asArray.

"The C3 linearization of aTypeName over the declared supertypes, itself first (_c3); aCache memoizes."
PBComposition class >> _c3: aTypeName owns: anOwns cache: aCache path: aPath
  | own supertypes sequences |
  (aCache includesKey: aTypeName) ifTrue: [^ aCache at: aTypeName].
  (aPath includes: aTypeName) ifTrue: [
    ^ self _invalid: 'the supertypes of ' , (self repr: aTypeName) , ' form a cycle: '
      , (' -> ' join: (aPath copyWith: aTypeName))].
  own := anOwns at: aTypeName ifAbsent: [nil].
  own isNil ifTrue: [
    ^ self _invalid: (self repr: aPath last) , ' declares the supertype ' , (self repr: aTypeName)
      , ', which no module declares'].
  supertypes := self _supertypesOf: own.
  sequences := (supertypes collect: [:each | self _c3: each owns: anOwns cache: aCache path: (aPath copyWith: aTypeName)])
    , { supertypes }.
  ^ aCache at: aTypeName put: { aTypeName } , (self _c3Merge: sequences type: aTypeName).

"resolution.py c3_merge, with compose's refusal."
PBComposition class >> _c3Merge: aSequences type: aTypeName
  | seqs out |
  seqs := (aSequences reject: [:each | each isEmpty]) collect: [:each | OrderedCollection withAll: each].
  out := OrderedCollection new.
  [true] whileTrue: [
    | head |
    seqs := seqs reject: [:each | each isEmpty].
    seqs isEmpty ifTrue: [^ out asArray].
    head := nil.
    seqs do: [:seq |
      head isNil ifTrue: [
        (seqs anySatisfy: [:other | other allButFirst includes: seq first]) ifFalse: [head := seq first]]].
    head isNil ifTrue: [
      ^ self _invalid: 'the supertypes of ' , (self repr: aTypeName) , ' have no C3 linearization'].
    out addLast: head.
    seqs do: [:seq | seq first = head ifTrue: [seq removeFirst]]].
  ^ nil.

"Add to each target the inverse ends its roles name and it does not declare (_create_inverses)."
PBComposition class >> _createInverses: anOwns names: aNames lins: aLins
  aNames do: [:typeName |
    | own |
    own := anOwns at: typeName.
    (self _items: own at: 'elements') do: [:element |
      | inverse target |
      inverse := element at: 'inverse' ifAbsent: [nil].
      ((self elementType: element) = 'role' and: [inverse notNil]) ifTrue: [
        target := anOwns at: (element at: 'target') ifAbsent: [nil].
        target isNil ifTrue: [
          ^ self _invalid: 'type ' , (self repr: typeName) , ', role ' , (self repr: (element at: 'name'))
            , ': the target ' , (self repr: (element at: 'target')) , ' is not a declared type'].
        ((aLins at: (target at: 'type_name')) anySatisfy: [:node | ((anOwns at: node) at: 'elements') includesKey: inverse])
          ifFalse: [
            | created |
            (element includesKey: 'inverse_cardinality') ifFalse: [
              ^ self _invalid: 'type ' , (self repr: typeName) , ', role ' , (self repr: (element at: 'name'))
                , ': it names the inverse ' , (self repr: inverse) , ' without its cardinality, and '
                , (self repr: (target at: 'type_name')) , ' does not declare it'].
            created := PBItemMap new.
            created at: 'name' put: inverse; at: 'target' put: typeName; at: 'inverse' put: (element at: 'name');
              at: 'cardinality' put: (element at: 'inverse_cardinality');
              at: 'inverse_cardinality' put: (element at: 'cardinality');
              at: 'provenance' put: { (element at: 'provenance') asArray first }.
            (self _truthy: (element at: 'ordered' ifAbsent: [nil])) ifTrue: [created at: 'ordered' put: true].
            self _add: created named: inverse to: target at: 'elements']]]].

"anItem without the fields at their default (_clean)."
PBComposition class >> clean: anItem
  | out |
  out := PBItemMap new.
  anItem keysAndValuesDo: [:field :value |
    ((self _isAtDefault: value field: field)
        or: [field ~= 'default' and: [((PBCatalogModel _isDict: value) or: [(PBCatalogModel _isList: value)
          or: [PBCatalogModel _isText: value]]) and: [value isEmpty]]]) ifFalse: [
      out at: field put: value]].
  ^ out.

"The composed entity of aTypeName (_compose_type, compose.py:679-763)."
PBComposition class >> _composeType: aTypeName owns: anOwns lins: aLins rank: aRank
  | elements elementNames constraints constraintNames key keyFrom keyEnforced lin own ownEntity kind identified
    period entity attributes roles intents |
  elements := PBItemMap new. elementNames := OrderedCollection new.
  constraints := PBItemMap new. constraintNames := OrderedCollection new.
  key := nil. keyFrom := nil. keyEnforced := false.
  lin := aLins at: aTypeName.
  own := anOwns at: aTypeName.
  ownEntity := own at: 'entity'.
  kind := ownEntity at: 'kind' ifAbsent: ['entity'].
  identified := lin anySatisfy: [:node | self _truthy: (((anOwns at: node) at: 'entity') at: 'identified' ifAbsent: [nil])].
  (identified and: [kind ~= 'relationship']) ifTrue: [
    ^ self _invalid: 'type ' , (self repr: aTypeName) , ', field ''identified'': it gives the atoms of a relationship a '
      , 'cell of their own, and ' , (self repr: aTypeName) , ' is an entity type, whose entities have one already'].
  period := self _composedPeriod: aTypeName owns: anOwns lins: aLins kind: kind identified: identified.
  lin reversed do: [:node |
    | nodeOwn nodeEntity nodeKind |
    nodeOwn := anOwns at: node.
    nodeEntity := nodeOwn at: 'entity'.
    nodeKind := nodeEntity at: 'kind' ifAbsent: ['entity'].
    nodeKind = kind ifFalse: [
      ^ self _invalid: 'type ' , (self repr: aTypeName) , ': its kind is ' , (self repr: kind) , ' and its supertype '
        , (self repr: node) , ' is a ' , (self repr: nodeKind)].
    ((identified and: [(aLins at: node) size = 1]) and: [(self _truthy: (nodeEntity at: 'identified' ifAbsent: [nil])) not])
      ifTrue: [
        ^ self _invalid: 'type ' , (self repr: aTypeName) , ', field ''identified'': it is identified and its supertype '
          , (self repr: node) , ' is not; a relationship and its subtypes store their atoms alike, so identity is '
          , 'declared on the supertype (__identified__ = True) and inherited'].
    (nodeEntity includesKey: 'key') ifTrue: [
      (key notNil and: [(PBCatalogItems plain: (nodeEntity at: 'key')) ~= (PBCatalogItems plain: key)]) ifTrue: [
        ^ self _invalid: 'type ' , (self repr: node) , ', field ''key'': a subtype inherits the key ' , (self repr: key)
          , ' of ' , (self repr: keyFrom) , ' and may not redefine it'].
      key := nodeEntity at: 'key'.
      keyFrom := node].
    keyEnforced := keyEnforced or: [self _truthy: (nodeEntity at: 'key_enforced' ifAbsent: [nil])].
    { { elements. elementNames. self _items: nodeOwn at: 'elements' }.
      { constraints. constraintNames. self _items: nodeOwn at: 'constraints' } } do: [:triple |
      (triple at: 3) do: [:item |
        | found |
        found := (triple at: 1) at: (item at: 'name') ifAbsent: [nil].
        found isNil
          ifTrue: [
            | added |
            added := self _copy: item.
            node = aTypeName ifFalse: [added at: 'inherited_from' put: node].
            (triple at: 1) at: (item at: 'name') put: added.
            (triple at: 2) add: (item at: 'name')]
          ifFalse: [
            self _merge: found with: item module: (item at: 'provenance') asArray last type: node subtype: true
              contributors: (item at: 'provenance') asArray]]]].
  (elementNames asArray collect: [:n | elements at: n]) , (constraintNames asArray collect: [:n | constraints at: n])
    do: [:item |
      | provenance modifiers |
      provenance := (item at: 'provenance') asArray.
      modifiers := (provenance allButFirst) asArray sorted: [:a :b |
        (aRank at: a) < (aRank at: b) or: [(aRank at: a) = (aRank at: b) and: [(PBKeys compare: a with: b) <= 0]]].
      item at: 'provenance' put: { provenance first } , modifiers].
  entity := PBItemMap new.
  entity at: 'type_name' put: aTypeName.
  (self _truthy: (ownEntity at: 'supertypes' ifAbsent: [nil])) ifTrue: [
    entity at: 'supertypes' put: (ownEntity at: 'supertypes') asArray copy].
  #('meaning' 'label' 'help' 'synonyms') do: [:field |
    (self _truthy: (ownEntity at: field ifAbsent: [nil])) ifTrue: [entity at: field put: (self _copy: (ownEntity at: field))]].
  (self _truthy: key) ifTrue: [entity at: 'key' put: key asArray copy].
  keyEnforced ifTrue: [entity at: 'key_enforced' put: true].
  identified ifTrue: [entity at: 'identified' put: true].
  period isNil ifFalse: [entity at: 'validity' put: (self _copy: period)].
  #('abstract' 'complete') do: [:field |
    (self _truthy: (ownEntity at: field ifAbsent: [nil])) ifTrue: [entity at: field put: true]].
  attributes := OrderedCollection new. roles := OrderedCollection new. intents := OrderedCollection new.
  elementNames do: [:name |
    | element kindOf |
    element := elements at: name.
    kindOf := self elementType: element.
    kindOf = 'intent'
      ifTrue: [intents add: (self clean: element)]
      ifFalse: [
        (kindOf = 'role' and: [self _truthy: (element at: 'participant' ifAbsent: [nil])])
          ifTrue: [roles add: (self clean: element)]
          ifFalse: [attributes add: (self clean: element)]]].
  attributes isEmpty ifFalse: [entity at: 'attributes' put: attributes asArray].
  kind = 'relationship' ifTrue: [entity at: 'roles' put: roles asArray].
  intents isEmpty ifFalse: [entity at: 'intents' put: intents asArray].
  constraintNames isEmpty ifFalse: [
    entity at: 'constraints' put: (constraintNames asArray collect: [:n | self clean: (constraints at: n)])].
  (self _truthy: (ownEntity at: 'certification' ifAbsent: [nil])) ifTrue: [
    entity at: 'certification' put: (ownEntity at: 'certification')].
  entity at: 'provenance' put: (own at: 'provenance') asArray.
  period isNil ifFalse: [self _checkPeriodFields: aTypeName period: period attributes: attributes asArray].
  ^ entity.

"Python's repr of a period: its start, end and kind first, as rc6 states them."
PBComposition class >> _periodRepr: aPeriod
  | keys |
  (PBCatalogModel _isDict: aPeriod) ifFalse: [^ self repr: aPeriod].
  keys := (#('start' 'end' 'kind') select: [:k | aPeriod includesKey: k]) ,
    ((PBCatalogModel _sortedKeys: aPeriod) reject: [:k | #('start' 'end' 'kind') includes: k]).
  ^ PBCodec _pyRepr: (PBFrozenDict withAssociations: (keys collect: [:k | k -> (PBCatalogModel frozen: (aPeriod at: k))])).

"The validity (D109) of aTypeName (_composed_period, compose.py:771-798), or nil."
PBComposition class >> _composedPeriod: aTypeName owns: anOwns lins: aLins kind: aKind identified: aBoolean
  | lin stated where node period |
  lin := aLins at: aTypeName.
  stated := (lin select: [:each | self _truthy: (((anOwns at: each) at: 'entity') at: 'validity' ifAbsent: [nil])])
    collect: [:each | { each. ((anOwns at: each) at: 'entity') at: 'validity' }].
  stated isEmpty ifTrue: [^ nil].
  where := 'type ' , (self repr: aTypeName) , ', field ''validity'''.
  node := stated first first.
  period := stated first last.
  (self _isPeriod: period) ifFalse: [
    ^ self _invalid: where , ': a period is {''start'': field, ''end'': another field, ''kind'': ''date'' or '
      , '''datetime''}, not ' , (self _periodRepr: period)].
  stated allButFirst do: [:pair |
    (PBCatalogItems plain: pair last) = (PBCatalogItems plain: period) ifFalse: [
      ^ self _invalid: where , ': ' , (self repr: pair first) , ' states the period ' , (self _periodRepr: pair last)
        , ' and ' , (self repr: node) , ' states ' , (self _periodRepr: period)
        , '; a period is inherited and never redefined']].
  lin do: [:root |
    ((aLins at: root) size = 1
        and: [(self _truthy: (((anOwns at: root) at: 'entity') at: 'validity' ifAbsent: [nil])) not]) ifTrue: [
      ^ self _invalid: where , ': its records have a period and those of its supertype ' , (self repr: root)
        , ' do not; a type and its subtypes have one period, so the period is declared on the supertype '
        , '(__validity__) and inherited']].
  (aKind = 'relationship' and: [aBoolean not]) ifTrue: [
    ^ self _invalid: where , ': an atom of a relationship without identity never changes, so its period could never '
      , 'end; declare the relationship __identified__ = True'].
  ^ period.

PBComposition class >> _isPeriod: aPeriod
  ((PBCatalogModel _isDict: aPeriod) or: [PBCatalogItems _is: aPeriod kindOf: PBFrozenDict]) ifFalse: [^ false].
  (aPeriod keys asArray size = 3 and: [#('start' 'end' 'kind') allSatisfy: [:k | aPeriod includesKey: k]])
    ifFalse: [^ false].
  ((#('date' 'datetime') includes: (aPeriod at: 'kind')) and: [PBCatalogModel _isText: (aPeriod at: 'kind')])
    ifFalse: [^ false].
  (#('start' 'end') allSatisfy: [:k | (PBCatalogModel _isText: (aPeriod at: k)) and: [(aPeriod at: k) notEmpty]])
    ifFalse: [^ false].
  ^ (aPeriod at: 'start') ~= (aPeriod at: 'end').

PBComposition class >> _checkPeriodFields: aTypeName period: aPeriod attributes: anAttributes
  #('start' 'end') do: [:bound |
    | name element |
    name := aPeriod at: bound.
    element := anAttributes detect: [:a | (a at: 'name') = name] ifNone: [nil].
    ((element isNil or: [(element at: 'kind' ifAbsent: ['field']) ~= 'field'])
        or: [(element at: 'value_type' ifAbsent: [nil]) ~= (aPeriod at: 'kind')]) ifTrue: [
      ^ self _invalid: 'type ' , (self repr: aTypeName) , ', field ''validity'': the ' , bound , ' of its period is '
        , (self repr: name) , ', which must be a stored field of value type ' , (self repr: (aPeriod at: 'kind'))]].

"Set each type's disjoint_with, symmetric, and refuse what cannot be (_compose_disjointness)."
PBComposition class >> _composeDisjointness: anEntities owns: anOwns names: aNames lins: aLins
  | pairs |
  pairs := PBItemMap new.
  aNames do: [:typeName |
    ((((anOwns at: typeName) at: 'entity') at: 'disjoint_with' ifAbsent: [#()]) asArray) do: [:other |
      | where |
      where := 'type ' , (self repr: typeName) , ', disjoint_with ' , (self repr: other).
      (anOwns includesKey: other) ifFalse: [
        ^ self _invalid: where , ': no module declares the type ' , (self repr: other)].
      ((other = typeName or: [(aLins at: typeName) includes: other]) or: [(aLins at: other) includes: typeName])
        ifTrue: [
          ^ self _invalid: where , ': a type is disjoint with neither itself nor a supertype or a subtype (every '
            , 'entity of the subtype is one of the supertype)'].
      (pairs at: typeName ifAbsentPut: [Set new]) add: other.
      (pairs at: other ifAbsentPut: [Set new]) add: typeName]].
  pairs keysAndValuesDo: [:name :others | (anEntities at: name) at: 'disjoint_with' put: (_PBNames sorted: others asArray)].
  aNames do: [:name |
    (aLins at: name) do: [:node |
      | clash |
      clash := _PBNames sorted: ((pairs at: node ifAbsent: [#()]) asArray select: [:each | (aLins at: name) includes: each]).
      clash isEmpty ifFalse: [
        ^ self _invalid: 'type ' , (self repr: name) , ' is a ' , (self repr: node) , ' and a ' , (self repr: clash first)
          , ', which are disjoint: no entity is of two disjoint types']]].

"The enumerations of the Module items folded in load order, checked against the composed entities
 (_compose_enumerations)."
PBComposition class >> _composeEnumerations: aModules order: anOrder entities: anEntities names: aNames
  | out |
  out := PBItemMap new.
  anOrder do: [:module |
    ((aModules at: module) at: 'enumerations' ifAbsent: [#()]) asArray do: [:item |
      | name where found |
      name := item at: 'name'.
      where := 'module ' , (self repr: module) , ', enumeration ' , (self repr: name).
      (anEntities includesKey: name) ifTrue: [
        ^ self _invalid: where , ': the name is a type''s; an enumeration is named in the namespace of the types, '
          , 'and a name in the model is never reused'].
      found := out at: name ifAbsent: [nil].
      found isNil
        ifTrue: [
          found := self _copy: item.
          found at: 'provenance' put: { module }.
          out at: name put: found]
        ifFalse: [
          #('values' 'enforced') do: [:field |
            | a b |
            a := found at: field ifAbsent: [false].
            b := item at: field ifAbsent: [false].
            (PBCatalogItems plain: a) = (PBCatalogItems plain: b) ifFalse: [
              ^ self _invalid: where , ', field ' , (self repr: field) , ': a structural field is refused without a '
                , 'declared migration; the composed value is ' , (self repr: a) , ' and the module states ' , (self repr: b)]].
          (item includesKey: 'meaning') ifTrue: [found at: 'meaning' put: (item at: 'meaning')].
          ((found at: 'provenance') includes: module) ifFalse: [
            found at: 'provenance' put: ((found at: 'provenance') copyWith: module)]]]].
  aNames do: [:typeName |
    ((anEntities at: typeName) at: 'attributes' ifAbsent: [#()]) do: [:element |
      | name where found |
      name := element at: 'enumeration' ifAbsent: [nil].
      name isNil ifFalse: [
        where := 'type ' , (self repr: typeName) , ', field ' , (self repr: (element at: 'name')).
        found := out at: name ifAbsent: [nil].
        found isNil ifTrue: [
          ^ self _invalid: where , ': it names the enumeration ' , (self repr: name) , ', which no module declares'].
        (PBCatalogItems plain: (element at: 'values' ifAbsent: [nil])) = (PBCatalogItems plain: (found at: 'values'))
          ifFalse: [
            ^ self _invalid: where , ': its values ' , (self repr: (element at: 'values' ifAbsent: [nil]))
              , ' are not those of the enumeration ' , (self repr: name) , ' ' , (self repr: (found at: 'values'))].
        (((self _truthy: (found at: 'enforced' ifAbsent: [nil])) and: [element includesKey: 'default'])
            and: [((found at: 'values') asArray includes: (element at: 'default')) not]) ifTrue: [
          ^ self _invalid: where , ': its default ' , (self repr: (element at: 'default'))
            , ' is not a value of the enforced enumeration ' , (self repr: name)]]]].
  ^ out.

"The attributes and roles of a composed entity (one list)."
PBComposition class >> _endsOf: anEntity
  ^ (anEntity at: 'attributes' ifAbsent: [#()]) asArray , (anEntity at: 'roles' ifAbsent: [#()]) asArray.

PBComposition class >> _declared: anEntity name: aName
  ^ (self _endsOf: anEntity) detect: [:e | (e at: 'name') = aName] ifNone: [nil].

"Every declared end with an inverse agrees with the end its target holds (_check_agreement)."
PBComposition class >> _checkAgreement: anEntities owns: anOwns names: aNames
  aNames do: [:typeName |
    (self _items: (anOwns at: typeName) at: 'elements') do: [:element |
      | inverse |
      inverse := element at: 'inverse' ifAbsent: [nil].
      ((self elementType: element) = 'role' and: [inverse notNil]) ifTrue: [
        | where target other |
        where := 'type ' , (self repr: typeName) , ', role ' , (self repr: (element at: 'name')).
        target := anEntities at: (element at: 'target').
        other := self _declared: target name: inverse.
        (other isNil or: [(self elementType: other) ~= 'role']) ifTrue: [
          ^ self _invalid: where , ': its inverse ' , (self repr: inverse) , ' on ' , (self repr: (element at: 'target'))
            , ' is not a role'].
        { { 'target'. typeName. other at: 'target' ifAbsent: [nil] }.
          { 'inverse'. element at: 'name'. other at: 'inverse' ifAbsent: [nil] }.
          { 'cardinality'. element at: 'inverse_cardinality' ifAbsent: [nil]. other at: 'cardinality' ifAbsent: [nil] }.
          { 'inverse_cardinality'. element at: 'cardinality' ifAbsent: [nil]. other at: 'inverse_cardinality' ifAbsent: [nil] }.
          { 'ordered'. element at: 'ordered' ifAbsent: [false]. other at: 'ordered' ifAbsent: [false] } } do: [:check |
          | expected found |
          expected := check at: 2.
          found := check at: 3.
          ((expected notNil and: [found notNil]) and: [expected ~= found]) ifTrue: [
            ^ self _invalid: where , ': the inverse end ' , (self repr: (element at: 'target')) , '.' , inverse
              , ' does not agree on ' , (check at: 1) , ' (' , (self repr: found) , ', where this end implies '
              , (self repr: expected) , ')']]]]].

"A role bound by lineage is a one end whose target has an identity and a period (_check_lineage)."
PBComposition class >> _checkLineage: anEntities names: aNames
  aNames do: [:typeName |
    (self _endsOf: (anEntities at: typeName)) do: [:element |
      ((self elementType: element) = 'role' and: [(element at: 'binding' ifAbsent: [nil]) = 'lineage']) ifTrue: [
        | where targetName target |
        where := 'type ' , (self repr: typeName) , ', role ' , (self repr: (element at: 'name')) , ', binding ''lineage'''.
        targetName := element at: 'target'.
        target := anEntities at: targetName ifAbsent: [PBItemMap new].
        (#('one' '0..1') includes: (element at: 'cardinality' ifAbsent: [nil])) ifFalse: [
          ^ self _invalid: where , ': a role bound by lineage follows one member of its target''s lineage, so it is a '
            , 'one end (''one'' or ''0..1''), not ' , (self repr: (element at: 'cardinality' ifAbsent: [nil]))
            , '; bind a many end by identity'].
        ((target includesKey: 'roles') and: [(self _truthy: (target at: 'identified' ifAbsent: [nil])) not]) ifTrue: [
          ^ self _invalid: where , ': the atoms of the relationship ' , (self repr: targetName) , ' have no identity, '
            , 'so none of them succeeds another; declare it __identified__ = True, or bind the role by identity'].
        (self _truthy: (target at: 'validity' ifAbsent: [nil])) ifFalse: [
          ^ self _invalid: where , ': ' , (self repr: targetName) , ' has no period, so nothing of it starts or ends '
            , 'in the world and its lineage has one member; declare __validity__ = Validity(...) on it, or bind the '
            , 'role by identity']]]].

"Maintained aggregates read only neutral declarations of their members (_check_aggregates)."
PBComposition class >> _checkAggregates: anEntities names: aNames
  aNames do: [:typeName |
    | entity |
    entity := anEntities at: typeName.
    (entity at: 'attributes' ifAbsent: [#()]) do: [:item |
      (item at: 'kind' ifAbsent: [nil]) = 'computed_stored' ifTrue: [
        | tree where over found |
        tree := ((item at: 'expression') at: 'ast') asArray.
        where := 'type ' , (self repr: typeName) , ', maintained aggregate ' , (self repr: (item at: 'name')).
        ((#('sum' 'count') includes: tree first) and: [tree size > 1 and: [PBCatalogModel _isText: (tree at: 2)]])
          ifFalse: [^ self _invalid: where , ': a maintained aggregate is a sum or a count over one of its roles'].
        over := self _declared: entity name: (tree at: 2).
        (over isNil or: [(self elementType: over) ~= 'role']) ifTrue: [
          ^ self _invalid: where , ': ' , (self repr: (tree at: 2)) , ' is not a role of ' , (self repr: typeName)].
        found := self _pythonOnlyRead: anEntities type: typeName tree: tree seen: Set new.
        found isNil ifFalse: [
          ^ self _invalid: where , ': its terms are neutral all the way down, and it reads, through '
            , (' -> ' join: found allButLast) , ', ' , found last , ', a Python-only computed attribute']]]].

"The path of reads from aTree to a Python-only computed attribute, or nil (_python_only_read)."
PBComposition class >> _pythonOnlyRead: anEntities type: aTypeName tree: aTree seen: aSeen
  | stack |
  stack := OrderedCollection with: { aTree. aTypeName }.
  [stack isEmpty] whileFalse: [
    | pair node owner op |
    pair := stack removeLast.
    node := pair first asArray.
    owner := pair last.
    op := node first.
    op = 'attr'
      ifTrue: [
        | found |
        found := self _pythonOnlyPath: anEntities owner: owner path: node allButFirst seen: aSeen.
        found isNil ifFalse: [^ found]]
      ifFalse: [
        (op = 'sum' or: [op = 'count'])
          ifTrue: [
            | over member |
            over := node at: 2.
            member := self _memberType: anEntities owner: owner over: ((PBCatalogModel _isText: over)
              ifTrue: [{ over }] ifFalse: [over asArray]).
            member isNil ifFalse: [
              (node copyFrom: 3 to: node size) do: [:operand | stack addLast: { operand. member }]]]
          ifFalse: [
            (#('const' 'root' 'via' 'cell' 'self') includes: op) ifFalse: [
              node allButFirst do: [:child |
                (self _isTree: child) ifTrue: [stack addLast: { child. owner }]]]]]].
  ^ nil.

PBComposition class >> _isTree: aValue
  ^ (PBCatalogModel _isList: aValue) or: [PBCatalogItems _is: aValue kindOf: PBFrozenList].

PBComposition class >> _memberType: anEntities owner: anOwner over: anOver
  | over owner |
  over := anOver.
  owner := anOwner.
  (over notEmpty and: [over first = 'via']) ifTrue: [
    (PBCatalogItems plain: (over at: 2)) = #('self') ifFalse: [^ nil].
    over := over copyFrom: 3 to: over size].
  over do: [:roleName |
    | role |
    role := self _declared: (anEntities at: owner ifAbsent: [PBItemMap new]) name: roleName.
    (role isNil or: [(role includesKey: 'target') not]) ifTrue: [^ nil].
    owner := role at: 'target'].
  ^ owner.

PBComposition class >> _pythonOnlyPath: anEntities owner: anOwner path: aPath seen: aSeen
  | owner |
  owner := anOwner.
  aPath do: [:step |
    | element here |
    element := self _declared: (anEntities at: owner ifAbsent: [PBItemMap new]) name: step.
    element isNil ifTrue: [^ nil].
    here := (self repr: owner) , '.' , step.
    (#('computed' 'computed_stored') includes: (element at: 'kind' ifAbsent: [nil])) ifTrue: [
      | below |
      (element includesKey: 'expression') ifFalse: [^ { here }].
      (aSeen includes: { owner. step }) ifTrue: [^ nil].
      aSeen add: { owner. step }.
      below := self _pythonOnlyRead: anEntities type: owner tree: ((element at: 'expression') at: 'ast') seen: aSeen.
      ^ below isNil ifTrue: [nil] ifFalse: [{ here } , below]].
    (element includesKey: 'target') ifFalse: [^ nil].
    owner := element at: 'target'].
  ^ nil.

"A relationship's key names its roles and stored fields, each once, the first a role with an inverse
 (_check_relationship_keys)."
PBComposition class >> _checkRelationshipKeys: anEntities names: aNames
  aNames do: [:typeName |
    | entity key where first |
    entity := anEntities at: typeName.
    key := entity at: 'key' ifAbsent: [nil].
    ((self _truthy: (entity at: 'key_enforced' ifAbsent: [nil]))
        and: [(entity includesKey: 'roles') not or: [(self _truthy: key) not]]) ifTrue: [
      ^ self _invalid: 'type ' , (self repr: typeName) , ': it states ''key_enforced'' without a relationship key'].
    ((entity includesKey: 'roles') and: [self _truthy: key]) ifTrue: [
      key := key asArray.
      where := 'type ' , (self repr: typeName) , ', key ' , (self repr: key).
      key do: [:name |
        | element |
        (key select: [:each | each = name]) size > 1 ifTrue: [
          ^ self _invalid: where , ': it names ' , (self repr: name) , ' twice in its key'].
        element := self _declared: entity name: name.
        element isNil ifTrue: [
          ^ self _invalid: where , ': ' , (self repr: name) , ' is not a role or a field of the relationship'].
        ((self elementType: element) ~= 'role' and: [(element at: 'kind' ifAbsent: [nil]) ~= 'field']) ifTrue: [
          ^ self _invalid: where , ': ' , (self repr: name) , ' is computed; a key names the roles and stored fields '
            , 'an atom holds']].
      first := self _declared: entity name: key first.
      ((self elementType: first) ~= 'role' or: [(self _truthy: (first at: 'participant' ifAbsent: [nil])) not]) ifTrue: [
        ^ self _invalid: where , ': its first name ' , (self repr: key first) , ' is not a role of the relationship; '
          , 'the key is unique among the atoms the end of its first role holds'].
      (self _truthy: (first at: 'inverse' ifAbsent: [nil])) ifFalse: [
        ^ self _invalid: where , ': its first role ' , (self repr: key first) , ' names no inverse, so no end holds '
          , 'the atoms the key is unique among']]].

"=== composing ===================================================================="

PBComposition class >> composeModules: aModules
  ^ (self _composeModules: aModules) first.

"{ the model. its type names in the order of their first contribution }."
PBComposition class >> _composeModules: aModules
  | names depends order folds owns typeNames cache lins rank entities enumerations model modules |
  names := _PBNames sorted: aModules keys asArray.
  names do: [:name |
    | item |
    item := aModules at: name.
    (item at: 'name' ifAbsent: [nil]) = name ifFalse: [
      ^ self _invalid: 'the Module item under ' , (self repr: name) , ' is named ' , (self repr: (item at: 'name' ifAbsent: [nil]))].
    (item at: 'depends' ifAbsent: [#()]) do: [:dependency |
      (aModules includesKey: dependency) ifFalse: [
        ^ self _invalid: 'module ' , (self repr: name) , ' depends on ' , (self repr: dependency)
          , ', which is not in the module set']]].
  depends := PBItemMap new.
  names do: [:name | depends at: name put: ((aModules at: name) at: 'depends' ifAbsent: [#()]) asArray].
  order := PBRegistry _loadOrder: names depends: depends.
  folds := self _ownFolds: aModules order: order.
  owns := folds first.
  typeNames := folds last.
  cache := PBItemMap new.
  lins := PBItemMap new.
  typeNames do: [:name | lins at: name put: (self _c3: name owns: owns cache: cache path: #())].
  self _createInverses: owns names: typeNames lins: lins.
  rank := PBItemMap new.
  order doWithIndex: [:module :i | rank at: module put: i].
  entities := PBItemMap new.
  typeNames do: [:name | entities at: name put: (self _composeType: name owns: owns lins: lins rank: rank)].
  self _checkAgreement: entities owns: owns names: typeNames.
  self _checkLineage: entities names: typeNames.
  self _checkAggregates: entities names: typeNames.
  self _checkRelationshipKeys: entities names: typeNames.
  self _composeDisjointness: entities owns: owns names: typeNames lins: lins.
  enumerations := self _composeEnumerations: aModules order: order entities: entities names: typeNames.
  modules := PBItemMap new.
  names do: [:name | modules at: name put: (self _copy: (aModules at: name))].
  model := PBItemMap new.
  model at: 'module_set' put: names; at: 'modules' put: modules; at: 'entities' put: entities.
  enumerations isEmpty ifFalse: [model at: 'enumerations' put: enumerations].
  PBCatalogModel check: model.
  ^ { model. typeNames }.

"The model of the code of aRegistry (compose): its modules' items composed, then the writer's refusals."
PBComposition class >> compose: aRegistry
  | items composed |
  items := PBItemMap new.
  aRegistry key do: [:name | items at: name put: (PBCatalogItems moduleItem: name in: aRegistry)].
  composed := self _composeModules: items.
  self checkEnforceable: (composed first at: 'entities') names: composed last.
  ^ composed first.

"=== the install's markers (compose.py states_relationship_key :417, states_relationship_invariant :424,
 states_typed_field :461, mark_enforcing :467; phase 5, Task 8) ==="

"Whether the Module item anItem states the key of a relationship (an Extension whose entity states key with kind
 relationship)."
PBComposition class >> statesRelationshipKey: anItem
  ^ ((anItem at: 'extensions' ifAbsent: [#()]) ifNil: [#()]) asArray anySatisfy: [:extension |
    | entity |
    entity := extension at: 'entity' ifAbsent: [PBItemMap new].
    (entity at: 'kind' ifAbsent: [nil]) = 'relationship' and: [self _truthy: (entity at: 'key' ifAbsent: [nil])]].

"Whether the Module item anItem states a structural invariant of a relationship: an Extension of a relationship
 (its entity states kind relationship, or it extends one of aNames) that declares a constraint not declared
 enforced false."
PBComposition class >> statesRelationshipInvariant: anItem relationships: aNames
  ^ ((anItem at: 'extensions' ifAbsent: [#()]) ifNil: [#()]) asArray anySatisfy: [:extension |
    (((extension at: 'entity' ifAbsent: [PBItemMap new]) at: 'kind' ifAbsent: [nil]) = 'relationship'
        or: [aNames includes: (extension at: 'extends')])
      and: [((extension at: 'elements' ifAbsent: [#()]) ifNil: [#()]) asArray anySatisfy: [:element |
        (self elementType: element) = 'constraint' and: [(element at: 'enforced' ifAbsent: [true]) ~~ false]]]].

"Whether the Module item anItem states a stored field with a value type (_typed_field)."
PBComposition class >> statesTypedField: anItem
  ^ ((anItem at: 'extensions' ifAbsent: [#()]) ifNil: [#()]) asArray anySatisfy: [:extension |
    ((extension at: 'elements' ifAbsent: [#()]) ifNil: [#()]) asArray anySatisfy: [:element | self _isTypedField: element]].

"mark_enforcing: the Module item anItem (changed in place, as rc6's dict) as the install of this revision stores it:
 keys_enforced true when it states a relationship key (D84), invariants_enforced true when it states a structural
 invariant of a relationship (one of aNames or one it declares), value_types_enforced true when it states a stored
 field; unchanged otherwise. The markers are appended in rc6's order, after the item's other fields."
PBComposition class >> markEnforcing: anItem relationships: aNames
  (self statesRelationshipKey: anItem) ifTrue: [anItem at: 'keys_enforced' put: true].
  (self statesRelationshipInvariant: anItem relationships: aNames) ifTrue: [anItem at: 'invariants_enforced' put: true].
  (self statesTypedField: anItem) ifTrue: [anItem at: 'value_types_enforced' put: true].
  ^ anItem.

"Refuse an enforced invariant this revision cannot enforce and a rule at a checked level a commit cannot check
 (constraints.py check_enforceable): PBNotSupportedError, the writer's refusal. anEntities is a model's entities,
 aNames their names in the order the first refusal is looked for (a composition's: first contribution)."
PBComposition class >> checkEnforceable: anEntities names: aNames
  | entities |
  entities := anEntities.
  aNames do: [:typeName |
    | entity |
    entity := entities at: typeName.
    (entity at: 'constraints' ifAbsent: [#()]) do: [:constraint |
      | reason |
      reason := self unenforcedReason: entity of: constraint.
      (reason notNil and: [(self awaitingAudit: entity of: constraint) not]) ifTrue: [
        ^ PBNotSupportedError signal: 'type ' , (self repr: typeName) , ', constraint '
          , (self repr: (constraint at: 'name')) , ': ' , reason , '; declare it enforced=False to publish it for agents only'].
      reason := self uncheckedReason: entity of: constraint.
      (reason notNil and: [(self atomsInEnds: entity) not]) ifTrue: [
        ^ PBNotSupportedError signal: 'type ' , (self repr: typeName) , ', constraint '
          , (self repr: (constraint at: 'name')) , ': ' , reason , '; declare it at the level ''described''']]].

"=== the rules describe reads (rules.py, constraints.py) ==========================="

PBComposition class >> effectiveLevel: aConstraint
  ((aConstraint at: 'enforced' ifAbsent: [true]) ~~ false and: [(aConstraint includesKey: 'not_enforced') not])
    ifTrue: [^ 'structural'].
  (aConstraint includesKey: 'not_checked') ifTrue: [^ 'described'].
  ^ aConstraint at: 'level' ifAbsent: ['described'].

PBComposition class >> reportedLevel: anEntity of: aConstraint
  | marked |
  marked := aConstraint copy.
  (self unenforcedReason: anEntity of: aConstraint) isNil ifFalse: [marked at: 'not_enforced' put: true].
  (self uncheckedReason: anEntity of: aConstraint) isNil ifFalse: [marked at: 'not_checked' put: true].
  ^ self effectiveLevel: marked.

PBComposition class >> atomsInEnds: anEntity
  ^ (anEntity includesKey: 'roles') and: [(self _truthy: (anEntity at: 'identified' ifAbsent: [nil])) not].

PBComposition class >> awaitingAudit: anEntity of: aConstraint
  ^ ((anEntity includesKey: 'roles') and: [(aConstraint at: 'enforced' ifAbsent: [true]) ~~ false])
    and: [(self _truthy: (aConstraint at: 'atoms_enforced' ifAbsent: [nil])) not].

PBComposition class >> unenforcedReason: anEntity of: aConstraint
  | found |
  (aConstraint at: 'enforced' ifAbsent: [true]) == false ifTrue: [^ nil].
  found := self _unsupported: anEntity tree: ((aConstraint at: 'expression') at: 'ast').
  found isNil ifFalse: [
    ^ 'an enforced invariant reads only its entity''s own attributes in this revision, and it reads ' , found
      , ', whose change would not check it again'].
  (self awaitingAudit: anEntity of: aConstraint) ifTrue: [
    ^ 'a structural invariant of a relationship that a catalog stored before relationship invariants were enforced '
      , 'holds is described, as its stored atoms were never checked against it (an upgrade never makes stored data '
      , 'stricter); a promotion (SemanticSession.promote) audits the stored atoms and enforces it'].
  ^ nil.

PBComposition class >> uncheckedReason: anEntity of: aConstraint
  | found |
  (self checkedLevels includes: (self effectiveLevel: aConstraint)) ifFalse: [^ nil].
  (self atomsInEnds: anEntity) ifTrue: [
    ^ 'a rule of a relationship is checked on its atoms only when it is structural (an atom never changes: relate '
      , 'refuses a violating one), so no commit reports its atoms at this level; an audit counts them, and a '
      , 'promotion makes it structural'].
  found := self _unsupported: anEntity tree: ((aConstraint at: 'expression') at: 'ast').
  found isNil ifTrue: [^ nil].
  ^ 'a rule checked at commit reads only its entity''s own attributes, and it reads ' , found
    , ', which the commit that writes the entity does not determine'.

"What aTree reads beyond its entity's own attributes, described, or nil (constraints.py _unsupported)."
PBComposition class >> _unsupported: anEntity tree: aTree
  | stack seen |
  stack := OrderedCollection with: aTree.
  seen := Set new.
  [stack isEmpty] whileFalse: [
    | node op skip |
    node := stack removeLast asArray.
    op := node first.
    skip := op = 'const'.
    (skip not and: [op = 'attr']) ifTrue: [
      | element |
      node size > 2 ifTrue: [
        ^ 'the path ' , (self repr: ('.' join: node allButFirst)) , ', through a role, into another entity'].
      element := self _declared: anEntity name: (node at: 2).
      (element notNil and: [(element at: 'kind' ifAbsent: [nil]) = 'computed']) ifTrue: [
        (element includesKey: 'expression') ifFalse: [
          ^ 'the Python-only computed attribute ' , (self repr: (node at: 2))].
        (seen includes: (node at: 2)) ifFalse: [
          seen add: (node at: 2).
          stack addLast: ((element at: 'expression') at: 'ast')]].
      skip := true].
    (skip not and: [(op = 'count' and: [node size = 2]) and: [PBCatalogModel _isText: (node at: 2)]]) ifTrue: [
      | element |
      element := self _declared: anEntity name: (node at: 2).
      (element notNil and: [element includesKey: 'target']) ifTrue: [skip := true]].
    (skip not and: [(self combiningOperators includes: op) or: [op = 'valid_at']]) ifTrue: [
      node allButFirst do: [:child | stack addLast: child].
      skip := true].
    skip ifFalse: [^ 'a ' , (self repr: op) , ' over other entities or roots']].
  ^ nil.

"The rule a required field states, as describe lists it (rules.py required_constraint, D92)."
PBComposition class >> requiredConstraint: aTypeName of: anElement
  | name rule |
  name := anElement at: 'name'.
  rule := PBItemMap new.
  rule at: 'name' put: name , '.required'; at: 'kind' put: 'required'; at: 'field' put: name;
    at: 'expression' put: (PBItemMap new at: 'ast' put: { '!='. { 'attr'. name }. { 'const'. nil } }; yourself);
    at: 'meaning' put: 'Every ' , (anElement at: 'inherited_from' ifAbsent: [aTypeName]) , ' has a value for ' , name;
    at: 'level' put: 'structural'.
  (anElement includesKey: 'inherited_from') ifTrue: [rule at: 'inherited_from' put: (anElement at: 'inherited_from')].
  ^ rule.

"Whether anElement states a stored field with a value type (_typed_field)."
PBComposition class >> _isTypedField: anElement
  ^ ((self elementType: anElement) = 'attribute' and: [(anElement at: 'kind' ifAbsent: ['field']) = 'field'])
    and: [anElement includesKey: 'value_type'].

"Whether the value type of the composed stored field anElement is enforced (value_type_enforced)."
PBComposition class >> valueTypeEnforced: aModel element: anElement
  | modules |
  (self _isTypedField: anElement) ifFalse: [^ false].
  (self _truthy: (anElement at: 'value_type_enforced' ifAbsent: [nil])) ifTrue: [^ true].
  modules := aModel at: 'modules' ifAbsent: [PBItemMap new].
  ^ (anElement at: 'provenance' ifAbsent: [#()]) asArray anySatisfy: [:name |
    self _truthy: ((modules at: name ifAbsent: [PBItemMap new]) at: 'value_types_enforced' ifAbsent: [nil])].

"Whether the values of the composed field anElement are enforced (values_enforced)."
PBComposition class >> valuesEnforced: aModel element: anElement
  | name |
  name := anElement at: 'enumeration' ifAbsent: [nil].
  name isNil ifTrue: [^ false].
  ^ (((aModel at: 'enumerations' ifAbsent: [PBItemMap new]) at: name ifAbsent: [PBItemMap new])
    at: 'enforced' ifAbsent: [false]) == true.

"=== reading a composed model ======================================================"

PBComposition class >> _entity: aModel type: aTypeName
  ^ (aModel at: 'entities') at: aTypeName ifAbsent: [
    PBValidationError signal: 'The semantic catalog describes no type ' , (self repr: aTypeName) , '; it describes '
      , (self repr: (_PBNames sorted: (aModel at: 'entities') keys asArray))].

PBComposition class >> describe: aTypeName in: aModel
  ^ self describe: aTypeName in: aModel notes: nil conflicts: nil.

PBComposition class >> describe: aTypeName in: aModel notes: aNotes conflicts: aConflicts
  | composed entity current required lin about foundNotes found |
  composed := self _entity: aModel type: aTypeName.
  (self _truthy: (composed at: 'retired' ifAbsent: [nil])) ifTrue: [
    ^ PBValidationError signal: 'The semantic catalog describes no current type ' , (self repr: aTypeName)
      , ': it is retired (a migration retired it; a snapshot of an earlier version still describes it)'].
  entity := PBCatalogItems plain: composed.
  entity at: 'kind' put: ((entity includesKey: 'roles') ifTrue: ['relationship'] ifFalse: ['entity']).
  #('attributes' 'roles') do: [:field |
    (entity includesKey: field) ifTrue: [
      entity at: field put: ((entity at: field) reject: [:element |
        self _truthy: (element at: 'retired' ifAbsent: [nil])])]].
  current := (composed at: 'attributes' ifAbsent: [#()]) asArray reject: [:e | self _truthy: (e at: 'retired' ifAbsent: [nil])].
  (entity at: 'attributes' ifAbsent: [#()]) with: (current copyFrom: 1 to: ((entity at: 'attributes' ifAbsent: [#()]) size min: current size))
    do: [:described :element |
      (self _isTypedField: element) ifTrue: [
        described at: 'value_type_enforced' put: (self valueTypeEnforced: aModel element: element)].
      (element includesKey: 'values') ifTrue: [
        described at: 'values_enforced' put: (self valuesEnforced: aModel element: element)]].
  (entity at: 'constraints' ifAbsent: [#()]) with: (composed at: 'constraints' ifAbsent: [#()]) asArray do: [:described :constraint |
    | reason unchecked |
    described removeKey: 'atoms_enforced' ifAbsent: [nil].
    reason := self unenforcedReason: composed of: constraint.
    reason isNil ifFalse: [described at: 'not_enforced' put: reason].
    unchecked := self uncheckedReason: composed of: constraint.
    unchecked isNil ifFalse: [described at: 'not_checked' put: unchecked].
    described at: 'level' put: (self reportedLevel: composed of: constraint)].
  required := ((composed at: 'attributes' ifAbsent: [#()]) asArray select: [:element |
    (((element at: 'kind' ifAbsent: ['field']) = 'field' and: [self _truthy: (element at: 'required' ifAbsent: [nil])])
      and: [(self _truthy: (element at: 'retired' ifAbsent: [nil])) not])])
    collect: [:element | self requiredConstraint: aTypeName of: element].
  required isEmpty ifFalse: [
    entity at: 'constraints' put: (entity at: 'constraints' ifAbsent: [#()]) asArray , required].
  (aNotes isNil and: [aConflicts isNil or: [aConflicts isEmpty]]) ifTrue: [^ entity].
  lin := self linearizationOf: aTypeName in: aModel.
  about := [:subject |
    | path dot |
    path := (subject indexOf: $=) = 0 ifTrue: [subject] ifFalse: [subject copyFrom: 1 to: (subject indexOf: $=) - 1].
    path = aTypeName
      or: [
        dot := (path size to: 1 by: -1) detect: [:i | (path at: i) = $.] ifNone: [0].
        (dot > 0 and: [lin includes: (path copyFrom: 1 to: dot - 1)])
          and: [((aModel at: 'entities') includesKey: path) not]]].
  foundNotes := PBItemMap new.
  (aNotes isNil ifTrue: [PBItemMap new] ifFalse: [aNotes]) keysAndValuesDo: [:subject :kinds |
    (about value: subject) ifTrue: [foundNotes at: subject put: (PBCatalogItems plain: kinds)]].
  foundNotes isEmpty ifFalse: [entity at: 'notes' put: foundNotes].
  found := ((aConflicts isNil ifTrue: [#()] ifFalse: [aConflicts]) asArray select: [:conflict | about value: (conflict at: 'subject')])
    collect: [:conflict | PBCatalogItems plain: conflict].
  found isEmpty ifFalse: [entity at: 'conflicts' put: found].
  ^ entity.

PBComposition class >> describeEnumeration: aName in: aModel
  | enumerations found enforced out fields |
  enumerations := aModel at: 'enumerations' ifAbsent: [PBItemMap new].
  found := enumerations at: aName ifAbsent: [
    ^ PBValidationError signal: 'The semantic catalog has no enumeration ' , (self repr: aName) , '; it has '
      , (self repr: (_PBNames sorted: enumerations keys asArray))].
  enforced := (found at: 'enforced' ifAbsent: [false]) == true.
  out := PBItemMap new.
  out at: 'name' put: aName; at: 'values' put: (found at: 'values') asArray copy; at: 'enforced' put: enforced.
  (found includesKey: 'meaning') ifTrue: [out at: 'meaning' put: (found at: 'meaning')].
  out at: 'level' put: (enforced ifTrue: ['structural'] ifFalse: ['described']).
  fields := OrderedCollection new.
  (aModel at: 'entities') keysAndValuesDo: [:typeName :entity |
    (self _truthy: (entity at: 'retired' ifAbsent: [nil])) ifFalse: [
      (entity at: 'attributes' ifAbsent: [#()]) do: [:element |
        (((element at: 'enumeration' ifAbsent: [nil]) = aName and: [(element includesKey: 'inherited_from') not])
            and: [(self _truthy: (element at: 'retired' ifAbsent: [nil])) not]) ifTrue: [
          fields add: typeName , '.' , (element at: 'name')]]]].
  out at: 'fields' put: (_PBNames sorted: fields asArray).
  ^ out.

PBComposition class >> linearizationOf: aTypeName in: aModel
  | owns |
  self _entity: aModel type: aTypeName.
  owns := PBItemMap new.
  (aModel at: 'entities') keysAndValuesDo: [:name :entity |
    | own |
    own := self _newOwn: name first: 0.
    (self _truthy: (entity at: 'supertypes' ifAbsent: [nil])) ifTrue: [
      (own at: 'entity') at: 'supertypes' put: (entity at: 'supertypes') asArray].
    owns at: name put: own].
  ^ self _c3: aTypeName owns: owns cache: PBItemMap new path: #().

PBComposition class >> subtypesOf: aTypeName in: aModel
  | children seen stack |
  self _entity: aModel type: aTypeName.
  children := PBItemMap new.
  (aModel at: 'entities') keysAndValuesDo: [:name :entity |
    (entity at: 'supertypes' ifAbsent: [#()]) do: [:supertype | (children at: supertype ifAbsentPut: [OrderedCollection new]) add: name]].
  seen := Set new.
  stack := OrderedCollection with: aTypeName.
  [stack isEmpty] whileFalse: [
    | name |
    name := stack removeLast.
    (seen includes: name) ifFalse: [
      seen add: name.
      stack addAll: (children at: name ifAbsent: [#()])]].
  ^ seen.

PBComposition class >> is: aTypeName a: aSupertype in: aModel
  ^ (self subtypesOf: aSupertype in: aModel) includes: aTypeName.

PBComposition class >> indexPathsOf: aRole of: aTypeName in: aModel
  | entity found own |
  entity := self _entity: aModel type: aTypeName.
  found := self _declared: entity name: aRole.
  (found isNil or: [(self elementType: found) ~= 'role']) ifTrue: [
    ^ PBValidationError signal: (self repr: aTypeName) , ' has no role ' , (self repr: aRole)].
  own := PBItemMap new.
  (self _endsOf: entity) do: [:e | own at: (e at: 'name') put: e].
  ^ (found at: 'index_by' ifAbsent: [#()]) asArray collect: [:path |
    | first throughRole |
    first := own at: (path subStrings: '.') first ifAbsent: [nil].
    throughRole := ((first notNil and: [(self elementType: first) = 'role']) and: [path includes: $.])
      and: [(first at: 'binding' ifAbsent: ['identity']) = 'identity'].
    PBItemMap new at: 'path' put: path; at: 'index' put: 'by_' , (path copyReplaceAll: '.' with: '_');
      at: 'maintained_key' put: throughRole; yourself].
