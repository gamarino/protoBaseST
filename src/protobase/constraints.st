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
