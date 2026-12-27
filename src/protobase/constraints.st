"-- constraints.st: PBConstraints, the writer's refusals of a model an install composes --

Phase 5 of the rc6 parity programme, Task 8 (pre-flight F10). proto_db v2.0.0rc6 refuses, when a writer composes the
modules it installs, a model whose rules this revision cannot enforce or check (semantic/constraints.py
check_enforceable :762) and a model whose expressions apply an operator to a declared kind it does not take
(semantic/kinds.py check_expressions :260, check_expression :247, _Kinds :74 strict, D90). Both are the writer's
refusals: they run where an install composes its catalog (semstore.st mergedModel:registry:statements:), never when
a stored catalog is verified for use. Task 9 extends this file with the commit-time checks of entity writes.

  PBConstraints checkEnforceable: anEntities
      check_enforceable over a model's entities (a map of type name -> composed entity, read in its order):
      PBNotSupportedError 'type <name>, constraint <name>: <reason>; declare it enforced=False to publish it for
      agents only' for an enforced invariant this revision cannot enforce, '...; declare it at the level
      ''described''' for a warned or audited rule a commit cannot check (PBComposition checkEnforceable:names:)
  PBConstraints checkExpressions: anEntities modules: aNames
      check_expressions: every expression of a computed attribute, an aggregate or a rule of the composed entities
      anEntities that a module of aNames declares (its provenance names one) and that is not inherited is judged by
      checkExpression:type:name:ast:rule:
  PBConstraints checkExpression: anEntities type: aTypeName name: aName ast: aTree rule: isRule
      check_expression: PBValidationError 'The computed attribute (rule) <type>.<name> cannot be evaluated over the
      kinds the model declares: <why>.  Instead, <repair>' when aTree applies an operator to a declared kind it
      does not take: arithmetic, sum or avg over a kind other than int and decimal, and, or or not over a value
      that is not a boolean, a valid_at over records without a period or at an instant of another kind. A
      comparison of two kinds is never refused (D28 defines it: false)

Engine code over catalog items: nothing is evaluated and nothing is read (P-C)."

Import from: 'protobase/errors'.
Import from: 'protobase/catalogmodel'.
Import from: 'protobase/compose'.
Import from: 'protobase/entities'.
Import from: 'protobase/evaluate'.

Object subclass: #PBConstraints.

"kinds.py _IllKinded: the internal signal of the strict walk (an operator applied to a declared kind it does not
 take), with what to write instead. Never seen by an application: checkExpression: turns it into PBValidationError."
Error subclass: #_PBIllKinded instanceVariableNames: 'repair'.

_PBIllKinded class >> text: aText repair: aRepair
  ^ self new _setRepair: aRepair; messageText: aText; yourself.

_PBIllKinded >> _setRepair: aRepair
  "Runs once, on a fresh instance, before it is signalled."
  repair isNil ifFalse: [^ PBUserError signal: '_PBIllKinded is immutable'].
  repair := aRepair.
  ^ self.

_PBIllKinded >> repair
  ^ repair.

"=== check_enforceable (constraints.py :762) ========================================================="

PBConstraints class >> checkEnforceable: anEntities
  ^ PBComposition checkEnforceable: anEntities names: (PBCatalogModel _keysOf: anEntities).

"=== check_expressions (kinds.py :247-286) ==========================================================="

"kinds.py _NUMBER_REPAIR."
PBConstraints class >> numberRepair
  ^ 'the expression language computes over int and decimal values only (a float has no exact arithmetic): declare '
    , 'the fields it computes with as decimal (a Decimal field) or int, or compute the value in Python where a float '
    , 'is wanted'.

PBConstraints class >> checkExpressions: anEntities modules: aNames
  (PBRegistry _sortByCodePoint: (PBCatalogModel _keysOf: anEntities) asArray) do: [:typeName |
    | entity |
    entity := anEntities at: typeName.
    #('attributes' 'constraints') do: [:key |
      ((entity at: key ifAbsent: [#()]) ifNil: [#()]) asArray do: [:element |
        ((element includesKey: 'expression') and: [(element includesKey: 'inherited_from') not
            and: [((element at: 'provenance' ifAbsent: [#()]) ifNil: [#()]) asArray
              anySatisfy: [:origin | aNames includes: origin]]])
          ifTrue: [
            self checkExpression: anEntities type: typeName name: (element at: 'name')
              ast: ((element at: 'expression') at: 'ast') rule: key = 'constraints']]]].
  ^ self.

PBConstraints class >> checkExpression: anEntities type: aTypeName name: aName ast: aTree rule: isRule
  | schema |
  schema := PBSchema on: (PBItemMap new at: 'entities' put: anEntities; yourself) registry: nil.
  [self _strictKindOf: aTree schema: schema type: aTypeName active: OrderedCollection new]
    on: _PBIllKinded do: [:e |
      ^ PBValidationError signal: 'The ' , (isRule ifTrue: ['rule'] ifFalse: ['computed attribute']) , ' ' , aTypeName
        , '.' , aName , ' cannot be evaluated over the kinds the model declares: ' , e messageText , '.  Instead, '
        , e repair].
  ^ self.

"kinds.py _Kinds.of with strict true (and so periods true): the kind of the term aTerm on an entity of aTypeName,
 nil when the catalog does not say; _PBIllKinded when an operator meets a declared kind it does not take. An element
 read through an attribute is judged where it is declared, not here: its expression's kind is walked without
 strictness, periods still checked (PBSchema _elementKind:element:active:periods:)."
PBConstraints class >> _strictKindOf: aTerm schema: aSchema type: aTypeName active: anActive
  | node op args |
  node := PBSchema _plainNode: aTerm.
  ((node isClassObject not and: [node isKindOf: Array]) and: [node notEmpty and: [PBCatalogModel _isText: node first]])
    ifFalse: [^ nil].
  op := node first.
  args := node allButFirst.
  op = 'const' ifTrue: [^ args isEmpty ifTrue: [nil] ifFalse: [PBKinds kindOf: args first]].
  op = 'attr' ifTrue: [| path |
    path := args isEmpty ifTrue: [nil] ifFalse: [PBKinds _path: args schema: aSchema type: aTypeName].
    (path isNil or: [path last isNil]) ifTrue: [^ nil].
    ^ self _periodsKindOf: path last schema: aSchema type: path first active: anActive].
  (PBExpressionText arithmeticOperators includes: op) ifTrue: [| kinds |
    kinds := args collect: [:arg | | kind |
      kind := self _strictKindOf: arg schema: aSchema type: aTypeName active: anActive.
      (kind notNil and: [(#('int' 'decimal') includes: kind) not]) ifTrue: [
        ^ (_PBIllKinded text: 'operator ' , (PBStatements repr: op) , ' takes int and decimal operands only, and '
          , (PBKinds whatOf: arg) , ' is a ' , kind repair: self numberRepair) signal].
      kind].
    op = '/' ifTrue: [^ 'decimal'].
    (kinds includes: nil) ifTrue: [^ nil].
    ^ (kinds allSatisfy: [:kind | kind = 'int']) ifTrue: ['int'] ifFalse: ['decimal']].
  (PBExpressionText comparisonOperators includes: op) ifTrue: [
    args do: [:arg | self _strictKindOf: arg schema: aSchema type: aTypeName active: anActive].
    ^ 'bool'].
  (#('and' 'or' 'not') includes: op) ifTrue: [
    args do: [:arg | | kind |
      kind := self _strictKindOf: arg schema: aSchema type: aTypeName active: anActive.
      (kind notNil and: [kind ~= 'bool']) ifTrue: [
        ^ (_PBIllKinded text: 'operator ' , (PBStatements repr: op) , ' takes booleans, and ' , (PBKinds whatOf: arg)
          , ' is a ' , kind repair: PBKinds booleanRepair) signal]].
    ^ 'bool'].
  ((PBExpressionText predicateOperators includes: op) or: [op = 'in']) ifTrue: [
    args do: [:arg | self _strictKindOf: arg schema: aSchema type: aTypeName active: anActive].
    ^ 'bool'].
  op = 'valid_at' ifTrue: [| instant entity period |
    instant := args isEmpty ifTrue: [nil] ifFalse: [self _strictKindOf: args first schema: aSchema type: aTypeName active: anActive].
    entity := aSchema _entity: aTypeName.
    entity notNil ifTrue: [
      period := entity at: 'validity' ifAbsent: [nil].
      (PBCatalogModel _isFalsy: period) ifTrue: [
        ^ (_PBIllKinded text: 'operator ''valid_at'' reads the period of the record, and ' , (PBStatements repr: aTypeName)
          , ' has no period' repair: PBSchema periodRepair) signal].
      (instant notNil and: [instant ~= (period at: 'kind')]) ifTrue: [
        ^ (_PBIllKinded text: 'operator ''valid_at'' reads the period of ' , (PBStatements repr: aTypeName)
          , ', which is of ' , (period at: 'kind') , 's, at a ' , (PBSchema shownKind: instant)
          repair: 'give the instant as a ' , (period at: 'kind')) signal]].
    ^ 'bool'].
  ((PBExpressionText aggregateOperators includes: op) and: [args notEmpty]) ifTrue: [| members term |
    members := aSchema _membersType: args first type: aTypeName.
    op = 'count' ifTrue: [
      args allButFirst do: [:arg | self _strictKindOf: arg schema: aSchema type: members active: anActive].
      ^ 'int'].
    term := args size > 1 ifTrue: [self _strictKindOf: (args at: 2) schema: aSchema type: members active: anActive] ifFalse: [nil].
    (args size > 2 ifTrue: [args copyFrom: 3 to: args size] ifFalse: [#()]) do: [:arg |
      self _strictKindOf: arg schema: aSchema type: members active: anActive].
    (op = 'sum' or: [op = 'avg']) ifTrue: [
      (term notNil and: [(#('int' 'decimal') includes: term) not]) ifTrue: [
        ^ (_PBIllKinded text: 'operator ' , (PBStatements repr: op) , ' takes int and decimal operands only, and '
          , (args size > 1 ifTrue: [PBKinds whatOf: (args at: 2)] ifFalse: ['its term']) , ' is a ' , term
          repair: self numberRepair) signal].
      ^ op = 'avg' ifTrue: ['decimal'] ifFalse: [term]].
    ^ term].
  ^ nil.

"kinds.py _Kinds.element_kind under strictness: an element read through an attribute is judged without strictness
 (its own declaration is checked where it is declared), the periods still checked; a valid_at refusal there is
 the strict walk's refusal (rc6 raises _IllKinded whatever strict is)."
PBConstraints class >> _periodsKindOf: anElement schema: aSchema type: aTypeName active: anActive
  ^ [aSchema _elementKind: aTypeName element: anElement active: anActive periods: true]
    on: PBPeriodRefusal do: [:e | | text split |
      text := e messageText.
      split := text indexOfSubCollection: ': ' startingAt: 1.
      ^ (_PBIllKinded text: (text copyFrom: 1 to: split - 1) repair: (text copyFrom: split + 2 to: text size)) signal].

"=== the structural checks of entity writes (phase 5, Task 9) ======================================

 proto_db v2.0.0rc6 semantic/migrations.py check_value_type :286 and value_type_refusal :240 (the stored form is
 PBMigrations _storedForm:in:), semantic/entities.py _required_missing :2151, _without_value :2949,
 _missing_required :2954 and _check_absence :2965, semantic/constraints.py check_commit :211 and _check_cardinality
 :262. Each refusal is rc6's class and text."

"The value a semantic write stores for aValue in the stored field anElement of aTypeName (check_value_type): itself
 when absent (nil, unknown, no value) or untyped, its stored form (itself, or its lossless widening: an int into a
 decimal, an int a float holds exactly) when it has one, else PBConstraintError when the value type is enforced in
 aModel, else aValue as given. aWhere names the operation, aCellOrNil the entity's cell (nil for a creation)."
PBConstraints class >> checkValueType: aValue element: anElement type: aTypeName model: aModel where: aWhere cell: aCellOrNil
  | form |
  ((PBMigrations _isAbsent: aValue) or: [(anElement includesKey: 'value_type') not]) ifTrue: [^ aValue].
  form := PBMigrations _storedForm: aValue in: anElement.
  form notEmpty ifTrue: [^ form first].
  (PBComposition valueTypeEnforced: aModel element: anElement) ifFalse: [^ aValue].
  ^ (PBMigrations valueTypeRefusal: aValue element: anElement type: aTypeName where: aWhere cell: aCellOrNil) signal.

"_check_absence: PBValidationError when aValue is unknown or no value and the field anElement of aTypeName does not
 declare unknown_allowed (D83)."
PBConstraints class >> checkAbsence: aValue element: anElement type: aTypeName where: aWhere
  | shown |
  aValue == PBUnknown default ifTrue: [shown := 'UNKNOWN'].
  aValue == PBNoValue default ifTrue: [shown := 'NO_VALUE'].
  shown isNil ifTrue: [^ self].
  (anElement at: 'unknown_allowed' ifAbsent: [false]) == true ifTrue: [^ self].
  ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: (anElement at: 'name')) , ' of '
    , (PBStatements repr: aTypeName) , ' does not declare unknown_allowed, so it cannot hold ' , shown.

"_required_missing: the names of the required fields among anElements (name -> element, in the catalog's order) that
 aValueBlock (called with a name: the value given, or PBMissing default) leaves without a value: nil, or absent with
 no default. aNamesOrNil limits the check to the fields a write sets."
PBConstraints class >> requiredMissing: anElements values: aValueBlock names: aNamesOrNil
  | out |
  out := OrderedCollection new.
  anElements do: [:element | | name value |
    name := element at: 'name'.
    ((aNamesOrNil isNil or: [aNamesOrNil includes: name])
        and: [(element includesKey: 'target') not
        and: [(element at: 'kind' ifAbsent: ['field']) = 'field'
        and: [(element at: 'required' ifAbsent: [false]) == true]]]) ifTrue: [
      value := aValueBlock value: name.
      (value isNil or: [value == PBMissing default and: [(element includesKey: 'default') not]])
        ifTrue: [out add: name]]].
  ^ out asArray.

"_missing_required: the PBConstraintError aText of a write that leaves aMissing (field names) of aTypeName without a
 value, named after the first one's rule."
PBConstraints class >> missingRequired: aMissing type: aTypeName text: aText cell: aCellOrNil
  ^ (PBConstraintError text: aText
    constraint: aTypeName , '.' , aMissing first , '.required'
    meaning: 'Every ' , aTypeName , ' has a ' , aMissing first
    entity: aCellOrNil
    values: (aMissing collect: [:name | name -> PBMissing default])) signal.

"Python's repr of a list of names: ['a', 'b']."
PBConstraints class >> pyNames: anArray
  | out |
  out := WriteStream on: String new.
  out nextPut: $[.
  anArray doWithIndex: [:name :i |
    i > 1 ifTrue: [out nextPutAll: ', '].
    out nextPutAll: (PBStatements repr: name)].
  out nextPut: $].
  ^ out contents.

"=== check_commit (constraints.py :211) ==="

"The checks of the commit of aTransaction whose semantic operations wrote cells (PBTransaction >>
 _checkSemanticCommit), read through the transaction (each read records its precondition): the cardinality of
 every entity written (checkCardinality:), then what the transaction's installs add (PBSemanticCommit
 checkInstalled:model:touched:). The audit of the statements a transaction changes, the relationship keys and
 invariants, the tightened and re-audited rules and the commit reports are the later tasks' (11, 12, 13, 15): no
 write of Task 9 reaches them (the write gate refuses those features)."
PBConstraints class >> checkCommit: aTransaction
  | touched session model reader |
  touched := OrderedCollection new.
  aTransaction semanticTouched do: [:name | | record |
    record := aTransaction getMutable: name.
    record isNil ifFalse: [touched add: { name. record }]].
  touched isEmpty ifTrue: [^ #()].
  session := aTransaction semanticSession.
  model := session _verified.
  reader := (PBEntityReader on: session) conceptReader: (PBEntityReader on: session) schema.
  touched do: [:pair | self checkCardinality: pair last cell: pair first model: model reader: reader].
  PBSemanticCommit checkInstalled: aTransaction model: model touched: touched asArray.
  ^ #().

"_check_cardinality over the record aRecord of the cell aCellName, when it is a record of an entity type of aModel
 whose atoms are not kept in ends: every role 'one' holds a value, every role '1..*' a non-empty List or Set; '0..1'
 and 'many' hold anything; a bound (n..m) is Task 16's, and the write gate refuses it. PBConstraintError with rc6's
 text otherwise."
PBConstraints class >> checkCardinality: aRecord cell: aCellName model: aModel reader: aReader
  | typeName entity |
  typeName := PBMigrations typeNameOf: aRecord.
  entity := typeName isNil ifTrue: [nil] ifFalse: [(aModel at: 'entities') at: typeName ifAbsent: [nil]].
  entity isNil ifTrue: [^ self].
  ((entity includesKey: 'roles') and: [(entity at: 'identified' ifAbsent: [false]) ~~ true]) ifTrue: [^ self].
  (entity at: 'attributes' ifAbsent: [#()]) do: [:element | | cardinality name value holds what |
    (element includesKey: 'target') ifTrue: [
      cardinality := element at: 'cardinality'.
      name := element at: 'name'.
      value := aRecord _stateAt: name ifAbsent: [PBMissing default].
      holds := true.
      cardinality = 'one' ifTrue: [
        holds := value ~~ PBMissing default and: [value notNil].
        what := 'exactly one'].
      cardinality = '1..*' ifTrue: [
        holds := (value isClassObject not and: [(value isKindOf: PBList) or: [value isKindOf: PBSet]])
          and: [value count > 0].
        what := 'at least one'].
      holds ifFalse: [
        ^ (PBConstraintError
          text: 'The ' , (self shortName: typeName) , ' '
            , (self keyText: aRecord cell: aCellName model: aModel reader: aReader depth: 0) , ' has no ' , name
            , ' (cardinality ' , cardinality , ')'
          constraint: typeName , '.' , name , '.cardinality'
          meaning: 'Every ' , typeName , ' has ' , what , ' ' , name
          entity: aCellName
          values: { name -> PBMissing default }) signal]]].

"_key_text (constraints.py :845): how a message names the entity aRecord of the cell aCellNameOrNil: its type's key
 (the composed entity's key), each part rendered by valueText:, joined by ', '; the cell name (or the type name) when
 the type declares none or past depth 4 (_KEY_DEPTH)."
PBConstraints class >> keyText: aRecord cell: aCellNameOrNil model: aModel reader: aReader depth: aDepth
  | typeName entity key |
  typeName := PBMigrations typeNameOf: aRecord.
  entity := typeName isNil ifTrue: [nil] ifFalse: [(aModel at: 'entities') at: typeName ifAbsent: [nil]].
  key := entity isNil ifTrue: [nil] ifFalse: [entity at: 'key' ifAbsent: [nil]].
  ((key isNil or: [key isEmpty]) or: [aDepth >= 4]) ifTrue: [
    ^ aCellNameOrNil notNil ifTrue: [aCellNameOrNil] ifFalse: [typeName printString]].
  ^ (key asArray collect: [:name |
      self valueText: (PBExpressionEvaluator evaluate: { 'attr'. name } element: aRecord reader: aReader)
        name: name model: aModel reader: aReader depth: aDepth + 1])
    inject: '' into: [:acc :each | acc isEmpty ifTrue: [each] ifFalse: [acc , ', ' , each]].

"_text (constraints.py :857): a value as a message renders it."
PBConstraints class >> valueText: aValue name: aName model: aModel reader: aReader depth: aDepth
  | cell target |
  aValue == PBMissing default ifTrue: [^ '<missing ' , aName , '>'].
  aValue isNil ifTrue: [^ 'nil'].
  aValue == true ifTrue: [^ 'true'].
  aValue == false ifTrue: [^ 'false'].
  (aValue isClassObject not and: [aValue isKindOf: PBMutableObject]) ifTrue: [
    cell := aValue name.
    target := [aReader follow: aValue] on: PBDBError do: [:e | e return: nil].
    (target isNil or: [target == PBMissing default]) ifTrue: [^ cell].
    ^ self keyText: target cell: cell model: aModel reader: aReader depth: aDepth].
  (PBExpressionEvaluator _isAtom: aValue) ifTrue: [
    ^ self keyText: aValue cell: nil model: aModel reader: aReader depth: aDepth].
  ((aValue isKindOf: PBList) or: [(aValue isKindOf: PBSet) or: [aValue isKindOf: PBFrozenDict]])
    ifTrue: [^ PBExpressionEvaluator describeOperand: aValue].
  ^ PBCodec pyStr: aValue.

"_short (constraints.py :829): the last part of aTypeName, lower case ('ew.Item' -> 'item')."
PBConstraints class >> shortName: aTypeName
  | at |
  at := 0.
  aTypeName doWithIndex: [:ch :i | ch = $. ifTrue: [at := i]].
  ^ (aTypeName copyFrom: at + 1 to: aTypeName size) asLowercase.
