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
      split := text findString: ': '.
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
 checkInstalled:model:touched:reader:, an added structural invariant evaluated on each touched entity of its type
 family), with, between them, the relationship keys over the touched entities converted (checkRelationshipKeys:...,
 phase 5, Task 10) and the relationship invariants of the atoms the commit adds (checkRelationshipInvariants:...,
 Task 11). The invariants of the entities written were checked by each operation, against the catalog it saw. Its
 answer is the reports of the warned and audited rules the touched entities violate (PBRules
 commitReports:touched:items:reader:, phase 5, Task 12), with the statements the transaction sees (stored and its
 own). First, before anything is touched, the audit of what the transaction's statement changes make stricter over
 the stored data (PBSemanticCommit auditTransaction:, rc6 audit_transaction; phase 5, Task 15); after the
 relationship invariants, the tightens this transaction accepts on the touched entities (PBMigrations
 checkTightened:touched:), and after the installs, the rules and value types the audit re-audited
 (PBMigrations checkReaudited:reaudited:touched:reader:). It runs in the caller, before the commit enters its preparation and outside the space root, as rc6's
 _check_semantic_commit runs in commit() under the transaction's own lock before _end (decision P5-37). Its session is
 a new one over aTransaction; when the transaction stages no install and holds no statement of its own, its schema is
 the one the space keeps for the version's verified key, which the transaction's first session (or any other over
 that version) built, so the check builds none (PBSemanticSession >> _schema; values phases 1-3, Task 8, V-23)."
PBConstraints class >> checkCommit: aTransaction
  | reaudited touched session model reader entities schema converted |
  reaudited := PBSemanticCommit auditTransaction: aTransaction.
  touched := OrderedCollection new.
  aTransaction semanticTouched do: [:name | | record |
    record := aTransaction getMutable: name.
    record isNil ifFalse: [touched add: { name. record }]].
  touched isEmpty ifTrue: [^ #()].
  session := aTransaction semanticSession.
  model := session _verified.
  entities := PBEntityReader on: session.
  schema := entities schema.
  reader := entities conceptReader: schema.
  touched do: [:pair | self checkCardinality: pair last cell: pair first model: model reader: reader].
  converted := touched collect: [:pair |
    { pair first. entities convert: pair last entity: (PBMutableObject name: pair first) schema: schema }].
  self checkRelationshipKeys: converted asArray model: model reader: reader committed: [:name | | record |
    record := aTransaction snapshotMutable: name.
    record isNil ifTrue: [nil] ifFalse: [entities convert: record entity: (PBMutableObject name: name) schema: schema]].
  self checkRelationshipInvariants: converted asArray model: model reader: reader.
  PBMigrations checkTightened: session touched: touched asArray.
  PBSemanticCommit checkInstalled: aTransaction model: model touched: touched asArray reader: reader.
  PBMigrations checkReaudited: model reaudited: reaudited touched: touched asArray reader: reader.
  ^ PBRules commitReports: model touched: touched asArray items: session _statementItems reader: reader.

"_check_cardinality over the record aRecord of the cell aCellName, when it is a record of an entity type of aModel
 whose atoms are not kept in ends: every role 'one' holds a value, every role '1..*' a non-empty List or Set; '0..1'
 and 'many' hold anything; a bound (n..m or n..*, D84) the number of members checkBound:... counts (phase 5,
 Task 16). PBConstraintError with rc6's text otherwise."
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
      (#('one' '1..*' '0..1' 'many') includes: cardinality) ifFalse: [
        self checkBound: cardinality name: name type: typeName cell: aCellName record: aRecord value: value
          model: aModel reader: aReader].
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

"_check_bound (constraints.py :519, D84): the bound aCardinality (n..m or n..*) of the end aName on aRecord of the
 cell aCellName: the number of members of its collection (none when it holds no List or Set) from n to m, else
 PBConstraintError naming the end and the bounds."
PBConstraints class >> checkBound: aCardinality name: aName type: aTypeName cell: aCellName record: aRecord value: aValue model: aModel reader: aReader
  | bounds lower upper count allowed |
  bounds := PBDeclarationChecks boundsOf: aCardinality.
  lower := bounds first.
  upper := bounds last.
  count := (aValue isClassObject not and: [(aValue isKindOf: PBList) or: [aValue isKindOf: PBSet]])
    ifTrue: [aValue count] ifFalse: [0].
  (lower <= count and: [upper isNil or: [count <= upper]]) ifTrue: [^ self].
  allowed := upper isNil
    ifTrue: ['at least ' , lower printString]
    ifFalse: ['from ' , lower printString , ' to ' , upper printString].
  ^ (PBConstraintError
    text: 'The ' , (self shortName: aTypeName) , ' '
      , (self keyText: aRecord cell: aCellName model: aModel reader: aReader depth: 0) , ' has ' , count printString
      , ' ' , aName , '; ' , aTypeName , '.' , aName , ' holds ' , allowed , ' (cardinality ' , aCardinality , ')'
    constraint: aTypeName , '.' , aName , '.cardinality'
    meaning: 'Every ' , aTypeName , ' has ' , allowed , ' ' , aName
    entity: aCellName
    values: { aName -> count }) signal.

"=== the ER/UML additions of a write (entities.py :2882-2950, D84; phase 5, Task 16) ==="

"_check_instantiable: an entity whose type is aTypeName itself when its composed entity anEntity is abstract or
 complete is PBValidationError naming the subtypes an entity may be of instead."
PBConstraints class >> checkInstantiable: aTypeName entity: anEntity model: aModel where: aWhere
  #( #('abstract' 'no entity is of the type itself') #('complete' 'every entity is of one of its subtypes') )
    do: [:pair | (PBStatements _truthy: (anEntity at: pair first ifAbsent: [nil])) ifTrue: [| below |
      below := ((PBComposition subtypesOf: aTypeName in: aModel) asArray reject: [:name | name = aTypeName])
        asSortedCollection: [:x :y | x <= y].
      ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: aTypeName) , ' is ' , pair first , ': '
        , pair last , '; an entity is of one of its subtypes ' , (self pyNames: below asArray)]].

"_check_not_disjoint: a reclassification from aCurrent to aTypeName when a type of one's linearization is disjoint
 with a type of the other's is PBValidationError (the entity would be, over its history, of two disjoint types)."
PBConstraints class >> checkNotDisjoint: aCurrent to: aTypeName model: aModel where: aWhere
  | entities targets |
  entities := aModel at: 'entities'.
  targets := (PBComposition linearizationOf: aTypeName in: aModel) asSet.
  (PBComposition linearizationOf: aCurrent in: aModel) do: [:node | | clash |
    clash := (((entities at: node) at: 'disjoint_with' ifAbsent: [#()]) asArray select: [:name | targets includes: name])
      asSortedCollection: [:x :y | x <= y].
    clash isEmpty ifFalse: [
      ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: node) , ' and ' , (PBStatements repr: clash first)
        , ' are disjoint: no entity of one becomes one of the other']].

"_check_enumeration: aValue as the value of the field anElement of aTypeName, when the field names an enforced
 enumeration that does not declare it, is PBConstraintError named <type>.<field>.enumeration. nil clears the field,
 PBUnknown and PBNoValue are D83's opt-in; an enumeration that is not enforced is never checked (level described). A
 name the catalog does not declare is PBCorruptionError (composition makes it impossible: fail closed)."
PBConstraints class >> checkEnumeration: aValue element: anElement type: aTypeName model: aModel where: aWhere cell: aCellOrNil
  | name found values |
  name := anElement at: 'enumeration' ifAbsent: [nil].
  (name isNil or: [aValue isNil or: [aValue == PBUnknown default or: [aValue == PBNoValue default]]]) ifTrue: [^ self].
  found := (aModel at: 'enumerations' ifAbsent: [Dictionary new]) at: name ifAbsent: [nil].
  found isNil ifTrue: [
    ^ PBCorruptionError signal: aWhere , ': ' , aTypeName , '.' , (anElement at: 'name') , ' names the enumeration '
      , (PBStatements repr: name) , ', which the semantic catalog does not declare'].
  (PBStatements _truthy: (found at: 'enforced' ifAbsent: [nil])) ifFalse: [^ self].
  values := (found at: 'values') asArray.
  ((aValue isString and: [aValue isSymbol not]) and: [values includes: aValue]) ifTrue: [^ self].
  ^ (PBConstraintError
    text: aWhere , ': ' , (PBStatements repr: aValue) , ' is not a value of the enforced enumeration '
      , (PBStatements repr: name) , ' of ' , aTypeName , '.' , (anElement at: 'name') , ': ' , (self pyNames: values)
    constraint: aTypeName , '.' , (anElement at: 'name') , '.enumeration'
    meaning: (((found at: 'meaning' ifAbsent: [nil]) ifNil: ['']) isEmpty
      ifTrue: ['A value of ' , name] ifFalse: [found at: 'meaning'])
    entity: aCellOrNil
    values: { (anElement at: 'name') -> aValue }) signal.

"_check_transition: the update of the field anElement of aTypeName from anOld (its current value, the default when
 it holds none) to aNew, when anOld is a state of its lifecycle (a declared value) and aNew is not one of the states
 anOld moves to, is PBConstraintError named <type>.<field>.transitions. A state that is not a key of the lifecycle is
 final; writing the current value again is no transition; a field without a state takes any value."
PBConstraints class >> checkTransition: anOld to: aNew element: anElement type: aTypeName where: aWhere cell: aCellName
  | isText allowed name shown successors |
  isText := [:v | v isString and: [v isSymbol not]].
  ((isText value: anOld) and: [((anElement at: 'values' ifAbsent: [#()]) asArray includes: anOld)]) ifFalse: [^ self].
  ((isText value: aNew) and: [aNew = anOld]) ifTrue: [^ self].
  allowed := ((anElement at: 'transitions') at: anOld ifAbsent: [#()]) asArray.
  ((isText value: aNew) and: [allowed includes: aNew]) ifTrue: [^ self].
  name := anElement at: 'name'.
  shown := aNew isNil ifTrue: ['nil'] ifFalse: [
    (isText value: aNew) ifTrue: [aNew] ifFalse: [PBExpressionEvaluator describeOperand: aNew]].
  successors := allowed isEmpty
    ifTrue: ['none, ' , anOld , ' is a final state']
    ifFalse: [allowed inject: '' into: [:acc :each | acc isEmpty ifTrue: [each] ifFalse: [acc , ', ' , each]]].
  ^ (PBConstraintError
    text: aWhere , ': ' , anOld , ' -> ' , shown , ' is not a transition of the lifecycle of ' , aTypeName , '.' , name
      , ' (from ' , anOld , ': ' , successors , ')'
    constraint: aTypeName , '.' , name , '.transitions'
    meaning: 'The lifecycle of ' , aTypeName , '.' , name
    entity: aCellName
    values: { name -> aNew }) signal.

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
  aValue isClassObject ifTrue: [^ PBCodec pyStr: aValue].
  ((aValue isKindOf: Decimal) and: [aValue isFinite]) ifTrue: [^ self plainDecimal: aValue].
  (aValue isKindOf: DateTime) ifTrue: [^ PBSemanticJson _isoDateTime: aValue].
  (PBExpressionEvaluator _isBoundReference: aValue) ifTrue: [
    cell := (aValue at: 'entity') name.
    target := [aReader follow: aValue] on: PBDBError do: [:e | e return: nil].
    (target isNil or: [target == PBMissing default]) ifTrue: [^ cell].
    ^ self keyText: target cell: cell model: aModel reader: aReader depth: aDepth].
  (aValue isKindOf: PBMutableObject) ifTrue: [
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

"=== periods, relationship keys and invariants (phase 5, Task 10) ==================================

 proto_db v2.0.0rc6 semantic/constraints.py check_period :149, period_of :140, _text_value :186, periods_overlap
 :190, atoms_in_ends :204, keyed_ends :281, key_token :297, _role_cell :318, key_violators :328, _current_name :344,
 _end_atoms :353, _end_members :359, _stored :378, key_counts :384, check_relationship_keys :409,
 _rekeyed_owner_end :460, _key_violation :490, enforced_invariants :555, atom_ends :574, added_atoms :590,
 check_relationship_invariants :610."

"{ start. end } of aRecord's period, of the composed entity anEntity: each the value its field reads (PBMissing
 default or nil when it has none); both PBMissing default for a type without a period (period_of)."
PBConstraints class >> periodOf: anEntity record: aRecord reader: aReader
  | period |
  period := anEntity at: 'validity' ifAbsent: [nil].
  (PBLineage _isPeriod: period) ifFalse: [^ { PBMissing default. PBMissing default }].
  ^ #('start' 'end') collect: [:bound |
    PBExpressionEvaluator evaluate: { 'attr'. period at: bound } element: aRecord reader: aReader].

"_absent: missing, nil, unknown or no value."
PBConstraints class >> _absent: aValue
  ^ aValue isNil or: [aValue == PBMissing default or: [aValue == PBUnknown default or: [aValue == PBNoValue default]]].

"_text_value: a date or a datetime in ISO form, anything else as Python's str shows it."
PBConstraints class >> textValue: aValue
  (aValue isClassObject not and: [(aValue isKindOf: CalendarDate) or: [aValue isKindOf: DateTime]]) ifTrue: [
    ^ PBSemanticJson toJson: aValue].
  ^ PBCodec pyStr: aValue.

"check_period: refuse (PBConstraintError named <type>.validity) the record aRecord of the cell aCellNameOrNil when its
 type has a period whose start has no value, or whose end, when it has one, is not later than its start. A record
 of no entity type of aModel, and an atom of a relationship whose atoms live in ends, are not checked here
 (check_constraints skips them)."
PBConstraints class >> checkPeriod: aRecord cell: aCellNameOrNil model: aModel reader: aReader
  | typeName entity period bounds start end names meaning later |
  (PBExpressionEvaluator _isAtom: aRecord) ifFalse: [^ self].
  typeName := PBMigrations typeNameOf: aRecord.
  entity := typeName isNil ifTrue: [nil] ifFalse: [(aModel at: 'entities') at: typeName ifAbsent: [nil]].
  (entity isNil or: [PBComposition atomsInEnds: entity]) ifTrue: [^ self].
  period := entity at: 'validity' ifAbsent: [nil].
  (PBLineage _isPeriod: period) ifFalse: [^ self].
  bounds := self periodOf: entity record: aRecord reader: aReader.
  start := bounds first.
  end := bounds last.
  names := { period at: 'start'. period at: 'end' }.
  meaning := 'Every ' , typeName , ' holds from its ' , names first , ', which has a value, until before its '
    , names last , ', which is later or absent (an open period)'.
  (self _absent: start) ifTrue: [
    ^ (PBConstraintError
      text: 'The ' , (self shortName: typeName) , ' ' , (self keyText: aRecord cell: aCellNameOrNil model: aModel
        reader: aReader depth: 0) , ' has no ' , names first , ': a record with a period says when it starts holding; '
        , 'give its ' , names first
      constraint: typeName , '.validity' meaning: meaning entity: aCellNameOrNil
      values: { names first -> PBMissing default }) signal].
  (self _absent: end) ifTrue: [^ self].
  later := [(PBPeriods _compare: end with: start) > 0] on: PBValidationError do: [:e | e return: false].
  later ifFalse: [
    ^ (PBConstraintError
      text: 'The ' , (self shortName: typeName) , ' ' , (self keyText: aRecord cell: aCellNameOrNil model: aModel
        reader: aReader depth: 0) , ' has a period whose ' , names last , ' (' , (self textValue: end)
        , ') is not later than its ' , names first , ' (' , (self textValue: start) , '); a period ends later than it '
        , 'starts: give a later ' , names last , ', or leave it out while the record holds'
      constraint: typeName , '.validity' meaning: meaning entity: aCellNameOrNil
      values: { names first -> start. names last -> end }) signal].

"periods_overlap: whether the half-open periods aPeriod and anOther ({ start. end }, an absent end unbounded) share an
 instant; a period without a start overlaps nothing; bounds that do not compare are never disjoint (fail closed)."
PBConstraints class >> periods: aPeriod overlap: anOther
  ((self _absent: aPeriod first) or: [self _absent: anOther first]) ifTrue: [^ false].
  ^ [((self _absent: anOther last) or: [(PBPeriods _compare: aPeriod first with: anOther last) < 0])
      and: [(self _absent: aPeriod last) or: [(PBPeriods _compare: anOther first with: aPeriod last) < 0]]]
    on: PBValidationError do: [:e | e return: true].

"keyed_ends: { end element. relationship. key } of each end of the entity type aTypeName that holds the atoms of a
 relationship whose enforced key (key_enforced) starts with the role the end is the inverse of."
PBConstraints class >> keyedEnds: aModel type: aTypeName
  | entities out |
  entities := aModel at: 'entities'.
  out := OrderedCollection new.
  ((entities at: aTypeName ifAbsent: [PBItemMap new]) at: 'attributes' ifAbsent: [#()]) do: [:element |
    | relationship key |
    relationship := (element includesKey: 'target') ifTrue: [entities at: (element at: 'target') ifAbsent: [nil]] ifFalse: [nil].
    key := (relationship isNil or: [(relationship includesKey: 'roles') not
        or: [(relationship at: 'key_enforced' ifAbsent: [false]) ~~ true]])
      ifTrue: [nil] ifFalse: [relationship at: 'key' ifAbsent: [nil]].
    ((key notNil and: [key notEmpty]) and: [key asArray first = (element at: 'inverse' ifAbsent: [nil])]) ifTrue: [
      out addLast: { element. element at: 'target'. key asArray }]].
  ^ out asArray.

"=== what the schema of a check's reader keeps (values phases 1-3, Task 11, decision V-27) ======="

"The schema of aReader when it is over aModel and describes aTypeName, so that its parts answer for the model the
 check reads; else nil, and the check computes."
PBConstraints class >> _schemaOf: aReader model: aModel type: aTypeName
  | schema |
  aReader isNil ifTrue: [^ nil].
  schema := aReader _schemaFor: aModel.
  (schema isNil or: [(schema _entity: aTypeName) isNil]) ifTrue: [^ nil].
  ^ schema.

"keyedEnds:type: of aTypeName, the schema's part when there is one. Read, never changed."
PBConstraints class >> _keyedEnds: aModel type: aTypeName reader: aReader
  | schema |
  schema := self _schemaOf: aReader model: aModel type: aTypeName.
  ^ schema isNil ifTrue: [self keyedEnds: aModel type: aTypeName] ifFalse: [schema _relKeysOf: aTypeName].

"The declared attribute or role aName of anEntity (_declared)."
PBConstraints class >> declared: anEntity name: aName
  ^ (((anEntity at: 'attributes' ifAbsent: [#()]) asArray , (anEntity at: 'roles' ifAbsent: [#()]) asArray))
    detect: [:e | (e at: 'name') = aName] ifNone: [nil].

"_role_cell: the cell name of the target a role part of an atom holds (a handle, or a version binding by its
 entity); nil for anything else."
PBConstraints class >> roleCell: aValue
  (aValue isClassObject not and: [aValue isKindOf: PBMutableObject]) ifTrue: [^ aValue name].
  (PBExpressionEvaluator _isBoundReference: aValue) ifTrue: [^ (aValue at: 'entity') name].
  ^ nil.

"key_token: the value of the relationship key aKey (of aRelationship) on anAtom, comparable by equality: per part, a
 role's target cell name or a field's exact token; nil when a part holds no value (the atom has no key)."
PBConstraints class >> keyToken: aModel relationship: aRelationship key: aKey atom: anAtom reader: aReader
  | entity token |
  entity := (aModel at: 'entities') at: aRelationship.
  token := OrderedCollection new.
  aKey do: [:name | | value element |
    value := PBExpressionEvaluator evaluate: { 'attr'. name } element: anAtom reader: aReader.
    (self _absent: value) ifTrue: [^ nil].
    element := self declared: entity name: name.
    (element notNil and: [element includesKey: 'target'])
      ifTrue: [| cell |
        cell := self roleCell: value.
        cell isNil ifTrue: [^ nil].
        token addLast: { #cell. cell }]
      ifFalse: [token addLast: { #value. PBKeys exactToken: value }]].
  ^ token asArray.

"_current_name: the current name of the element of anEntity that aName names, by its name or an alias (D78)."
PBConstraints class >> currentName: anEntity name: aName
  (((anEntity at: 'attributes' ifAbsent: [#()]) asArray , (anEntity at: 'roles' ifAbsent: [#()]) asArray)) do: [:e |
    ((e at: 'name') = aName or: [((e at: 'aliases' ifAbsent: [nil]) ifNil: [#()]) asArray includes: aName]) ifTrue: [
      ^ e at: 'name']].
  ^ aName.

"_end_members: { cell name or nil. atom } of each relationship atom the end anElement holds in aRecord (entries
 unwrapped): an atom held in the end with nil, and, with aReaderOrNil, the atom of an identified relationship whose
 handle the end holds, read through it (converted; a precondition through a transaction) with its cell name."
PBConstraints class >> endMembers: aRecord element: anElement reader: aReaderOrNil
  | value out |
  value := PBExpressionEvaluator storedStep: aRecord name: (anElement at: 'storage' ifAbsent: [anElement at: 'name']).
  (value isClassObject not and: [(value isKindOf: PBList) or: [value isKindOf: PBSet]]) ifFalse: [^ #()].
  out := OrderedCollection new.
  value do: [:element | | raw |
    raw := PBExpressionEvaluator unwrapEntry: element.
    (raw isClassObject not and: [raw isKindOf: PBMutableObject])
      ifTrue: [aReaderOrNil isNil ifFalse: [| atom |
        atom := aReaderOrNil cell: raw name.
        (atom notNil and: [PBExpressionEvaluator _isAtom: atom]) ifTrue: [out addLast: { raw name. atom }]]]
      ifFalse: [(PBExpressionEvaluator _isAtom: raw) ifTrue: [out addLast: { nil. raw }]]].
  ^ out asArray.

"_stored: whether aValue (an atom or a collection) was read from storage, unchanged: it has a pointer. What a
 transaction creates or changes is a new value, which has none until its commit writes it."
PBConstraints class >> isStored: aValue
  ^ (PBExpressionEvaluator _isAtom: aValue) and: [aValue pointer notNil].

"key_counts: { counts. samples } of the values of the relationship key aKey among the atoms the end anElement holds in
 aRecord: { token. number of atoms that hold it } and { token. the first atom that holds it } pairs, in first-seen
 order; with a period (D109), a value counts as repeated only among atoms whose periods overlap. First-seen is the
 order of the end's members, for an unordered end a set's hash order: which atom a sample names follows it, as in
 rc6 (docs/reference.md, the relationship writes)."
PBConstraints class >> keyCounts: aModel relationship: aRelationship key: aKey record: aRecord element: anElement reader: aReader
  | entity groups counts samples |
  entity := (aModel at: 'entities') at: aRelationship.
  groups := OrderedCollection new.
  (self endMembers: aRecord element: anElement reader: aReader) do: [:pair | | token group |
    token := self keyToken: aModel relationship: aRelationship key: aKey atom: pair last reader: aReader.
    token isNil ifFalse: [
      group := groups detect: [:g | g first = token] ifNone: [nil].
      group isNil ifTrue: [group := { token. OrderedCollection new }. groups addLast: group].
      group last addLast: pair last]].
  samples := groups collect: [:g | { g first. g last first }].
  (PBLineage _isPeriod: (entity at: 'validity' ifAbsent: [nil])) ifFalse: [
    ^ { (groups collect: [:g | { g first. g last size }]) asArray. samples asArray }].
  counts := groups collect: [:g | | periods overlapping |
    periods := g last collect: [:atom | self periodOf: entity record: atom reader: aReader].
    overlapping := (1 to: g last size) select: [:i |
      (1 to: g last size) anySatisfy: [:j | j ~= i and: [self periods: (periods at: i) overlap: (periods at: j)]]].
    overlapping notEmpty ifTrue: [samples := samples collect: [:s | s first = g first ifTrue: [{ g first. g last at: overlapping first }] ifFalse: [s]]].
    { g first. overlapping size max: 1 }].
  ^ { counts asArray. samples asArray }.

"key_violators: the cells of aRecords ({ cell name. stored record } pairs of the owner type family) whose end of the
 first role of aKey (of aRelationship) holds two atoms with one value of the key, each record converted by
 aConvertBlock (value: record value: handle) and the key read as the commit check reads it (keyCounts:...). Engine
 code: no user expression."
PBConstraints class >> keyViolators: aModel relationship: aRelationship key: aKey records: aRecords convert: aConvertBlock reader: aReader
  | entity role element |
  entity := (aModel at: 'entities') at: aRelationship.
  role := (entity at: 'roles') detect: [:r | (r at: 'name') = aKey first].
  element := ((((aModel at: 'entities') at: (role at: 'target')) at: 'attributes' ifAbsent: [#()]) asArray)
    detect: [:e | (e at: 'name') = (role at: 'inverse')].
  ^ ((aRecords select: [:pair | | converted counts |
      converted := aConvertBlock value: pair last value: (PBMutableObject name: pair first).
      counts := (self keyCounts: aModel relationship: aRelationship key: aKey record: converted element: element
        reader: aReader) first.
      counts anySatisfy: [:c | c last > 1]]) collect: [:pair | pair first]) asArray.

"check_relationship_keys: the enforced relationship keys at the ends of the entities aTouched ({ cell name. record the
 commit writes, converted } pairs): an end the commit changed that holds an atom the commit added (one not read from
 storage, or an identified atom whose cell the commit writes) with the value of the key of another atom of the end is
 PBConstraintError named <relationship>.key. An end the commit did not change is not recounted. An identified atom the
 commit updates in place counts the end of its key's first role when its key value changed from its committed record
 (aCommittedBlock: cell name -> that record converted, or nil)."
PBConstraints class >> checkRelationshipKeys: aTouched model: aModel reader: aReader committed: aCommittedBlock
  | entities written ends |
  entities := aModel at: 'entities'.
  written := (aTouched collect: [:pair | pair first]) asArray.
  ends := OrderedCollection new.
  aTouched do: [:pair | | record typeName entity |
    record := pair last.
    typeName := PBMigrations typeNameOf: record.
    entity := typeName isNil ifTrue: [nil] ifFalse: [entities at: typeName ifAbsent: [nil]].
    (entity isNil or: [(PBComposition atomsInEnds: entity) or: [(PBExpressionEvaluator _isAtom: record) not]]) ifFalse: [
      (self _keyedEnds: aModel type: typeName reader: aReader) do: [:each | | element |
        element := each first.
        (self isStored: (PBExpressionEvaluator storedStep: record name: (element at: 'storage' ifAbsent: [element at: 'name']))) ifFalse: [
          (ends anySatisfy: [:e | e first = pair first and: [(e at: 2) = (element at: 'name')]]) ifFalse: [
            ends addLast: { pair first. element at: 'name'. record. element. each at: 2. each at: 3 }]]].
      (entity includesKey: 'roles') ifTrue: [| found |
        found := self rekeyedOwnerEnd: aModel type: typeName cell: pair first atom: record reader: aReader
          committed: aCommittedBlock.
        (found notNil and: [(ends anySatisfy: [:e | e first = found first and: [(e at: 2) = (found at: 2)]]) not])
          ifTrue: [ends addLast: found]]]].
  ends do: [:end | | cell record element relationship key relationshipEntity groups |
    cell := end first. record := end at: 3. element := end at: 4. relationship := end at: 5. key := end at: 6.
    relationshipEntity := entities at: relationship.
    groups := OrderedCollection new.
    (self endMembers: record element: element reader: aReader) do: [:pair | | token added group |
      token := self keyToken: aModel relationship: relationship key: key atom: pair last reader: aReader.
      token isNil ifFalse: [
        added := pair first notNil ifTrue: [written includes: pair first] ifFalse: [(self isStored: pair last) not].
        group := groups detect: [:g | g first = token] ifNone: [nil].
        group isNil ifTrue: [group := { token. OrderedCollection new }. groups addLast: group].
        group last addLast: { pair last. added. self periodOf: relationshipEntity record: pair last reader: aReader }]].
    groups do: [:g | | atoms |
      atoms := g last.
      (atoms size >= 2 and: [atoms anySatisfy: [:a | a at: 2]]) ifTrue: [
        (PBLineage _isPeriod: (relationshipEntity at: 'validity' ifAbsent: [nil])) ifFalse: [
          ^ (self keyViolation: aModel relationship: relationship key: key cell: cell record: record
            atom: atoms first first count: atoms size reader: aReader period: false) signal].
        atoms do: [:a | | clashing |
          clashing := atoms select: [:o | o first ~~ a first and: [self periods: (a at: 3) overlap: (o at: 3)]].
          ((a at: 2) and: [clashing notEmpty]) ifTrue: [
            ^ (self keyViolation: aModel relationship: relationship key: key cell: cell record: record
              atom: a first count: clashing size + 1 reader: aReader period: true) signal]]]]].
  ^ self.

"_rekeyed_owner_end: for the identified atom anAtom (in aCellName, of the relationship aTypeName) whose enforced key
 value differs from its committed record's, the end entry ({ owner cell. end name. owner record. end element.
 relationship. key }) of its key's first role, read through aReader; nil when the key did not change, when the
 relationship has no enforced key, when the atom is new or when the role holds no owner."
PBConstraints class >> rekeyedOwnerEnd: aModel type: aTypeName cell: aCellName atom: anAtom reader: aReader committed: aCommittedBlock
  | entity key before owner record ownerType role |
  entity := (aModel at: 'entities') at: aTypeName.
  key := entity at: 'key' ifAbsent: [nil].
  ((key isNil or: [key isEmpty]) or: [(entity at: 'key_enforced' ifAbsent: [false]) ~~ true]) ifTrue: [^ nil].
  key := key asArray.
  before := aCommittedBlock isNil ifTrue: [nil] ifFalse: [aCommittedBlock value: aCellName].
  (before isNil and: [aCommittedBlock notNil]) ifTrue: [^ nil].
  (before notNil and: [(self keyToken: aModel relationship: aTypeName key: key atom: before reader: aReader)
      = (self keyToken: aModel relationship: aTypeName key: key atom: anAtom reader: aReader)]) ifTrue: [^ nil].
  owner := self roleCell: (PBExpressionEvaluator evaluate: { 'attr'. key first } element: anAtom reader: aReader).
  record := owner isNil ifTrue: [nil] ifFalse: [aReader cell: owner].
  ownerType := record isNil ifTrue: [nil] ifFalse: [PBMigrations typeNameOf: record].
  ownerType isNil ifTrue: [^ nil].
  role := self declared: entity name: key first.
  (self _keyedEnds: aModel type: ownerType reader: aReader) do: [:each |
    ((each first at: 'name') = (role at: 'inverse' ifAbsent: [nil])) ifTrue: [
      ^ { owner. each first at: 'name'. record. each first. each at: 2. each at: 3 }]].
  ^ nil.

"_key_violation: the PBConstraintError of aCount atoms of aRelationship with the value of aKey that anAtom holds, at the
 end of the owner aRecord (in aCellName): the message names the key and the owner's key, never a key value."
PBConstraints class >> keyViolation: aModel relationship: aRelationship key: aKey cell: aCellName record: aRecord atom: anAtom count: aCount reader: aReader period: isPeriod
  | owner ownerEntity label shown entity current parts values |
  owner := (PBMigrations typeNameOf: aRecord) ifNil: [''].
  ownerEntity := (aModel at: 'entities') at: owner ifAbsent: [PBItemMap new].
  label := ownerEntity at: 'label' ifAbsent: [nil].
  shown := label isNil
    ifTrue: [nil]
    ifFalse: [label isString
      ifTrue: [label]
      ifFalse: [(label at: 'und' ifAbsent: [nil]) ifNil: [label at: 'en' ifAbsent: [nil]]]].
  (shown isNil or: [shown isEmpty]) ifTrue: [shown := self shortName: owner].
  shown := shown asLowercase.
  entity := (aModel at: 'entities') at: aRelationship.
  current := aKey collect: [:name | self currentName: entity name: name].
  parts := ', ' join: current.
  values := (1 to: aKey size) asArray collect: [:i | | value target |
    value := PBExpressionEvaluator evaluate: { 'attr'. aKey at: i } element: anAtom reader: aReader.
    target := self roleCell: value.
    (current at: i) -> (target isNil ifTrue: [value] ifFalse: [target])].
  isPeriod ifTrue: [
    ^ PBConstraintError
      text: 'The ' , shown , ' ' , (self keyText: aRecord cell: aCellName model: aModel reader: aReader depth: 0)
        , ' holds ' , aCount printString , ' ' , aRelationship , ' with one value of the key (' , parts
        , ') whose periods overlap; the key of ' , aRelationship , ' is unique at every instant among the atoms one '
        , current first , ' holds: end the earlier period where the new one starts (supersede, or update its '
        , ((entity at: 'validity') at: 'end') , ')'
      constraint: aRelationship , '.key'
      meaning: 'Each ' , aRelationship , ' is unique by (' , parts , ') within its ' , current first
        , ' at every instant of its period'
      entity: aCellName values: values].
  ^ PBConstraintError
    text: 'The ' , shown , ' ' , (self keyText: aRecord cell: aCellName model: aModel reader: aReader depth: 0)
      , ' holds ' , aCount printString , ' ' , aRelationship , ' with one value of the key (' , parts
      , '); the key of ' , aRelationship , ' is unique among the atoms one ' , current first , ' holds'
    constraint: aRelationship , '.key'
    meaning: 'Each ' , aRelationship , ' is unique by (' , parts , ') within its ' , current first
    entity: aCellName values: values.

"atom_ends: { end element. relationship } of each end of the entity type aTypeName that holds the atoms of a
 relationship (the inverse end of one of its roles), among aRelationships when not nil."
PBConstraints class >> atomEnds: aModel type: aTypeName among: aRelationships
  | entities out |
  entities := aModel at: 'entities'.
  out := OrderedCollection new.
  ((entities at: aTypeName ifAbsent: [PBItemMap new]) at: 'attributes' ifAbsent: [#()]) do: [:element | | target relationship |
    target := element at: 'target' ifAbsent: [nil].
    relationship := target isNil ifTrue: [nil] ifFalse: [entities at: target ifAbsent: [nil]].
    ((relationship notNil and: [relationship includesKey: 'roles'])
        and: [(aRelationships isNil or: [aRelationships includes: target])
        and: [(relationship at: 'roles') anySatisfy: [:role |
          (role at: 'inverse' ifAbsent: [nil]) = (element at: 'name') and: [(role at: 'target' ifAbsent: [nil]) notNil]]]])
      ifTrue: [out addLast: { element. target }]].
  ^ out asArray.

"added_atoms: { relationship. atom. owner cell } of each atom of one of aRelationships that the commit adds (one not
 read from storage) at an end of the entities aTouched ({ cell name. record } pairs), each atom once."
PBConstraints class >> addedAtoms: aModel touched: aTouched among: aRelationships
  | out seen |
  out := OrderedCollection new.
  seen := OrderedCollection new.
  aTouched do: [:pair | | record typeName |
    record := pair last.
    typeName := PBMigrations typeNameOf: record.
    (typeName notNil and: [PBExpressionEvaluator _isAtom: record]) ifTrue: [
      (self atomEnds: aModel type: typeName among: aRelationships) do: [:each | | element |
        element := each first.
        (self isStored: (PBExpressionEvaluator storedStep: record name: (element at: 'storage' ifAbsent: [element at: 'name']))) ifFalse: [
          (self endMembers: record element: element reader: nil) do: [:member | | atom |
            atom := member last.
            ((self isStored: atom) or: [seen anySatisfy: [:s | s == atom]]) ifFalse: [
              seen addLast: atom.
              out addLast: { each at: 2. atom. pair first }]]]]]].
  ^ out asArray.

"check_relationship_invariants (constraints.py :610): at commit, every atom the commit adds at an end of the entities
 aTouched ({ cell name. record } pairs, converted) satisfies the enforced invariants of its relationship (checkAtom:):
 relate checked each against the catalog it saw; this covers an atom related before an install that adds an
 invariant in the same transaction, on the catalog the commit stores (phase 5, Task 11)."
PBConstraints class >> checkRelationshipInvariants: aTouched model: aModel reader: aReader
  | ruled |
  ruled := OrderedCollection new.
  (aModel at: 'entities') keysAndValuesDo: [:name :entity |
    ((entity includesKey: 'roles') and: [| schema |
        schema := self _schemaOf: aReader model: aModel type: name.
        (schema isNil ifTrue: [self enforcedInvariants: entity] ifFalse: [schema _invariantsOf: name]) notEmpty])
      ifTrue: [ruled addLast: name]].
  ruled isEmpty ifTrue: [^ self].
  (self addedAtoms: aModel touched: aTouched among: ruled asArray) do: [:each |
    self checkAtom: (each at: 2) relationship: (each at: 1) cell: (each at: 3) model: aModel reader: aReader].

"=== the enforced invariants (phase 5, Task 11) =====================================================

 proto_db v2.0.0rc6 semantic/constraints.py check_constraints :113, check_invariant :203, _check_invariants :535,
 enforced_invariants :555, check_atom :561, requires_error :621, _changed :694, _same :680, _paths :789, _scalar :804,
 _values :808, _missing_name :818, _short_names :833, _violation :883, _render :928; semantic/rules.py evaluate_rule
 :145 and atom_tally :269. An invariant is an expression of the model, user code: every evaluation here runs in the
 caller, outside the space root (P-C, P5-6); evaluateRule:... refuses to run with the root held."

"enforced_invariants: the constraints of the composed anEntity this revision enforces: declared enforced and reading
 only its own attributes (PBComposition unenforcedReason:of: nil)."
PBConstraints class >> enforcedInvariants: anEntity
  ^ ((anEntity at: 'constraints' ifAbsent: [#()]) ifNil: [#()]) asArray select: [:constraint |
    self isEnforced: constraint of: anEntity].

"Whether the constraint aConstraint of the composed anEntity is enforced in this revision: not declared
 enforced=False, and reading only anEntity's own attributes (rc6 _check_invariants :539, enforced_invariants :555)."
PBConstraints class >> isEnforced: aConstraint of: anEntity
  ^ (aConstraint at: 'enforced' ifAbsent: [true]) ~~ false
    and: [(PBComposition unenforcedReason: anEntity of: aConstraint) isNil].

"check_constraints: the entities aTouched ({ cell name. record } pairs) checked against aModel: the cardinality of
 every role of each (isCardinality), and the period and the enforced invariants whose operands changed
 (isInvariants). aBeforeOrNil maps a cell name to its record before the change (nil, or no entry: created, every
 operand changed); nil: every operand counts as changed. A record that is no entity of aModel, and an atom held in
 the ends, is skipped."
PBConstraints class >> checkConstraints: aTouched model: aModel reader: aReader before: aBeforeOrNil cardinality: isCardinality invariants: isInvariants
  aTouched do: [:pair | | record typeName entity |
    record := pair last.
    typeName := PBMigrations typeNameOf: record.
    entity := typeName isNil ifTrue: [nil] ifFalse: [(aModel at: 'entities') at: typeName ifAbsent: [nil]].
    ((entity isNil or: [PBComposition atomsInEnds: entity]) or: [(PBExpressionEvaluator _isAtom: record) not]) ifFalse: [
      isCardinality ifTrue: [self checkCardinality: record cell: pair first model: aModel reader: aReader].
      isInvariants ifTrue: [| old |
        self checkPeriod: record cell: pair first model: aModel reader: aReader.
        old := aBeforeOrNil isNil ifTrue: [nil] ifFalse: [aBeforeOrNil at: pair first ifAbsent: [nil]].
        self _checkEnforced: entity type: typeName record: record
          cell: pair first old: old allChanged: aBeforeOrNil isNil model: aModel reader: aReader]]].

"check_invariant: the one invariant aConstraint of the composed anEntity (of aTypeName) on aRecord of the cell
 aCellName, every operand counted as changed."
PBConstraints class >> checkInvariant: aConstraint entity: anEntity type: aTypeName record: aRecord cell: aCellName model: aModel reader: aReader
  self checkInvariants: { aConstraint }
    entity: anEntity type: aTypeName record: aRecord cell: aCellName old: nil allChanged: true model: aModel reader: aReader.

"check_atom: the enforced invariants of aRelationship on its atom anAtom, every operand counted as changed; the
 error's entity is aCellName, the entity whose end holds the atom (an atom has no identity of its own)."
PBConstraints class >> checkAtom: anAtom relationship: aRelationship cell: aCellName model: aModel reader: aReader
  | entity |
  entity := (aModel at: 'entities') at: aRelationship.
  self _checkEnforced: entity type: aRelationship record: anAtom cell: aCellName old: nil allChanged: true
    model: aModel reader: aReader.

"The enforced invariants of anEntity (of aTypeName) on aRecord, as checkInvariants:... checks them: the list and
 each one's operands are the parts of the reader's schema when it is over aModel, else computed."
PBConstraints class >> _checkEnforced: anEntity type: aTypeName record: aRecord cell: aCellName old: anOldOrNil allChanged: isAll model: aModel reader: aReader
  | schema rules |
  schema := self _schemaOf: aReader model: aModel type: aTypeName.
  rules := schema isNil ifTrue: [self enforcedInvariants: anEntity] ifFalse: [schema _invariantsOf: aTypeName].
  self _check: rules schema: schema entity: anEntity type: aTypeName record: aRecord cell: aCellName old: anOldOrNil
    allChanged: isAll model: aModel reader: aReader.

"_check_invariants over aConstraints of the composed anEntity: each enforced one (isEnforced:of:, re-checked here for
 every caller as rc6's _check_invariants does; ledger line 164) whose operands changed (isAll, or anOld nil, or a
 stored key it reads holds another value in aRecord than in anOld) is evaluated on aRecord through aReader; true
 holds, false and PBMissing default are its PBConstraintError (violation:...), anything else PBValidationError (the
 tree is not a predicate)."
PBConstraints class >> checkInvariants: aConstraints entity: anEntity type: aTypeName record: aRecord cell: aCellName old: anOldOrNil allChanged: isAll model: aModel reader: aReader
  self _check: (aConstraints select: [:constraint | self isEnforced: constraint of: anEntity]) schema: nil
    entity: anEntity type: aTypeName record: aRecord cell: aCellName old: anOldOrNil allChanged: isAll model: aModel
    reader: aReader.

"Each of the enforced invariants aRules whose operands changed, evaluated (see checkInvariants:...). aSchemaOrNil
 non-nil: aRules is its _invariantsOf: aTypeName, whose operands it keeps by position."
PBConstraints class >> _check: aRules schema: aSchemaOrNil entity: anEntity type: aTypeName record: aRecord cell: aCellName old: anOldOrNil allChanged: isAll model: aModel reader: aReader
  1 to: aRules size do: [:i | | constraint tree |
    constraint := aRules at: i.
    tree := (constraint at: 'expression') at: 'ast'.
    ((isAll not and: [anOldOrNil notNil])
        and: [(self changed: (aSchemaOrNil isNil
            ifTrue: [PBMigrations operandsOf: anEntity tree: tree]
            ifFalse: [aSchemaOrNil _operandsOf: aTypeName at: i]) old: anOldOrNil new: aRecord) not])
      ifFalse: [| result |
        PBPurity checkNotHoldingRoot: 'The check of the invariant ' , (PBStatements repr: (constraint at: 'name')).
        result := PBExpressionEvaluator evaluate: tree element: aRecord reader: aReader.
        result == true ifFalse: [
          (result == false or: [result == PBMissing default]) ifFalse: [
            ^ PBValidationError signal: 'The invariant ' , (PBStatements repr: (constraint at: 'name')) , ' of '
              , (PBStatements repr: aTypeName) , ' gives ' , (PBExpressionEvaluator describeOperand: result)
              , ', not a boolean'].
          ^ (self violation: constraint type: aTypeName cell: aCellName record: aRecord model: aModel reader: aReader)
            signal]]].

"_changed: whether a stored key of aNames holds another value in aNew than in anOld (_same, conservatively)."
PBConstraints class >> changed: aNames old: anOld new: aNew
  ^ aNames anySatisfy: [:name |
    (self same: (PBExpressionEvaluator storedStep: anOld name: name) as: (PBExpressionEvaluator storedStep: aNew name: name)) not].

"_same: the same object, or equal plain values (exact tokens); records and collections other than the same object
 count as changed, and so does a value holding an atom (a tuple or a map of atoms: rc6's _no_atom refuses to
 tokenize an atom, which _same catches as changed; PBKeys exactToken: would give every atom one token)."
PBConstraints class >> same: aValue as: anOther
  aValue == anOther ifTrue: [^ true].
  ((PBExpressionEvaluator _isAtom: aValue) or: [PBExpressionEvaluator _isAtom: anOther]) ifTrue: [^ false].
  (self _isCollection: aValue) ifTrue: [^ false].
  (self _isCollection: anOther) ifTrue: [^ false].
  ^ [(self _exactTokenNoAtom: aValue) = (self _exactTokenNoAtom: anOther)] on: PBDBError do: [:e | e return: false].

"rc6 exact_token(value, _no_atom): the exact token of aValue, a PBValidationError for an atom anywhere in it."
PBConstraints class >> _exactTokenNoAtom: aValue
  ^ MessagePack encode: (PBCodec toWire: aValue
    atomRef: [:anAtom | PBValidationError signal: 'an atom is compared by identity']).

PBConstraints class >> _isCollection: aValue
  ^ aValue isClassObject not and: [(aValue isKindOf: PBList) or: [aValue isKindOf: PBSet]].

"=== the error and its message (constraints.py :789-944) ==="

"_paths: the attribute paths aTree reads, in reading order, each once ('a.b' for a path through a role)."
PBConstraints class >> paths: aTree
  | out stack |
  out := OrderedCollection new.
  stack := OrderedCollection with: aTree.
  [stack isEmpty] whileFalse: [| node |
    node := PBSchema _plainNode: stack removeLast.
    ((node isClassObject not and: [node isKindOf: Array]) and: [node notEmpty]) ifTrue: [
      node first = 'attr'
        ifTrue: [| path |
          path := '.' join: node allButFirst.
          (out includes: path) ifFalse: [out addLast: path]]
        ifFalse: [
          (#('const' 'root' 'cell' 'self' 'via' 'sum' 'count') includes: node first) ifFalse: [
            node allButFirst reverseDo: [:child | stack addLast: child]]]]].
  ^ out asArray.

"_scalar: PBMissing default, or a value that is no handle, collection, map or record."
PBConstraints class >> isScalar: aValue
  aValue == PBMissing default ifTrue: [^ true].
  aValue isClassObject ifTrue: [^ true].
  (PBExpressionEvaluator _isAtom: aValue) ifTrue: [^ false].
  ^ ((aValue isKindOf: PBMutableObject) or: [(aValue isKindOf: PBList) or: [(aValue isKindOf: PBSet)
    or: [(aValue isKindOf: PBFrozenDict) or: [(aValue isKindOf: Dictionary) or: [(aValue isKindOf: Array)
    or: [aValue isKindOf: PBTuple]]]]]]) not.

"_values: { path -> value } of each attribute path aTree reads on aRecord whose value is a scalar (PBMissing default
 included; a role's handle or collection left out), in reading order."
PBConstraints class >> values: aTree record: aRecord reader: aReader
  | out |
  out := OrderedCollection new.
  (self paths: aTree) do: [:path | | value |
    value := PBExpressionEvaluator evaluate: ({ 'attr' } , (path subStrings: '.') asArray) element: aRecord reader: aReader.
    (self isScalar: value) ifTrue: [out addLast: path -> value]].
  ^ out asArray.

"_missing_name: the first path aTree reads that is PBMissing default on aRecord, else its first path, else 'value'."
PBConstraints class >> missingName: aTree record: aRecord reader: aReader
  | paths |
  paths := self paths: aTree.
  paths do: [:path |
    (PBExpressionEvaluator evaluate: ({ 'attr' } , (path subStrings: '.') asArray) element: aRecord reader: aReader)
      == PBMissing default ifTrue: [^ path]].
  ^ paths isEmpty ifTrue: ['value'] ifFalse: [paths first].

"_short_names: the lower-case short names of aTypeName and of its supertypes, nearest first (breadth first)."
PBConstraints class >> shortNames: aModel type: aTypeName
  | out queue |
  out := OrderedCollection new.
  queue := OrderedCollection with: aTypeName.
  [queue isEmpty] whileFalse: [| name short |
    name := queue removeFirst.
    short := self shortName: name.
    (out includes: short) ifFalse: [out addLast: short].
    queue addAll: ((((aModel at: 'entities') at: name ifAbsent: [PBItemMap new]) at: 'supertypes' ifAbsent: [#()])
      ifNil: [#()]) asArray].
  ^ out asArray.

"format(aDecimal, 'f') of Python: the digits in plain notation, the exponent applied, no exponent written."
PBConstraints class >> plainDecimal: aDecimal
  | negative digits exponent body |
  negative := (PBCodec pyStr: aDecimal) first = $-.
  digits := aDecimal coefficient abs printString.
  exponent := aDecimal exponent.
  exponent >= 0
    ifTrue: [body := digits , (String new: exponent withAll: $0)]
    ifFalse: [
      digits size > exponent negated
        ifTrue: [body := (digits copyFrom: 1 to: digits size + exponent) , '.'
          , (digits copyFrom: digits size + exponent + 1 to: digits size)]
        ifFalse: [body := '0.' , (String new: exponent negated - digits size withAll: $0) , digits]].
  ^ negative ifTrue: ['-' , body] ifFalse: [body].

"_violation: the PBConstraintError of the invariant aConstraint of aTypeName not holding on aRecord of the cell
 aCellName: named by the constraint, with its meaning, the values of the paths it reads and its rendered message (the
 catalogued one, else 'The invariant <name> of <type> does not hold on {entity}'; R279's placeholders)."
PBConstraints class >> violation: aConstraint type: aTypeName cell: aCellName record: aRecord model: aModel reader: aReader
  | tree values text rendered key entityKey entity names lookup |
  tree := PBSchema _plainNode: ((aConstraint at: 'expression') at: 'ast').
  values := self values: tree record: aRecord reader: aReader.
  text := aConstraint at: 'message' ifAbsent: [nil].
  (text isNil or: [text isEmpty]) ifTrue: [
    text := 'The invariant ' , (aConstraint at: 'name') , ' of ' , aTypeName , ' does not hold on {entity}'].
  rendered := Dictionary new.
  key := nil.
  entityKey := [key isNil ifTrue: [key := self keyText: aRecord cell: aCellName model: aModel reader: aReader depth: 0]. key].
  (self shortNames: aModel type: aTypeName) do: [:short | rendered at: short put: entityKey].
  rendered at: 'entity' put: entityKey.
  (#('<' '<=' '>' '>=') includes: (tree at: 1)) ifTrue: [| leftTree rightTree left right |
    leftTree := tree at: 2.
    rightTree := tree at: 3.
    left := PBExpressionEvaluator evaluate: leftTree element: aRecord reader: aReader.
    right := PBExpressionEvaluator evaluate: rightTree element: aRecord reader: aReader.
    rendered at: 'left' put: [self valueText: left name: (self missingName: leftTree record: aRecord reader: aReader)
      model: aModel reader: aReader depth: 0].
    rendered at: 'right' put: [self valueText: right name: (self missingName: rightTree record: aRecord reader: aReader)
      model: aModel reader: aReader depth: 0].
    rendered at: 'excess' put: [
      left == PBMissing default
        ifTrue: ['<missing ' , (self missingName: leftTree record: aRecord reader: aReader) , '>']
        ifFalse: [right == PBMissing default
          ifTrue: ['<missing ' , (self missingName: rightTree record: aRecord reader: aReader) , '>']
          ifFalse: [[self valueText: (PBExpressionEvaluator _arithmetic: '-' left: left right: right) name: 'excess'
              model: aModel reader: aReader depth: 0]
            on: PBValidationError do: [:e | e return: '<undefined excess>']]]]].
  entity := (aModel at: 'entities') at: aTypeName.
  names := (((entity at: 'attributes' ifAbsent: [#()]) ifNil: [#()]) asArray , ((entity at: 'roles' ifAbsent: [#()]) ifNil: [#()]) asArray)
    collect: [:e | e at: 'name'].
  lookup := [:field |
    (rendered includesKey: field)
      ifTrue: [(rendered at: field) value]
      ifFalse: [(names includes: field)
        ifTrue: [self valueText: (PBExpressionEvaluator evaluate: { 'attr'. field } element: aRecord reader: aReader)
          name: field model: aModel reader: aReader depth: 0]
        ifFalse: [nil]]].
  ^ PBConstraintError text: (self render: text lookup: lookup) constraint: (aConstraint at: 'name')
    meaning: (aConstraint at: 'meaning' ifAbsent: [nil]) entity: aCellName values: values.

"_render: aText with each {placeholder} aLookup knows (a block answering its text or nil) rendered, as Python's
 string.Formatter parses it: '{{' and '}}' are literal braces, a field is {name!conversion:spec}; one aLookup does not
 know is left as written; a text that is not a valid format string is left whole."
PBConstraints class >> render: aText lookup: aLookup
  | out i n |
  out := WriteStream on: String new.
  i := 1.
  n := aText size.
  [i <= n] whileTrue: [| ch |
    ch := aText at: i.
    ch = ${
      ifTrue: [
        (i < n and: [(aText at: i + 1) = ${])
          ifTrue: [out nextPut: ${. i := i + 2]
          ifFalse: [| close field name conversion spec bang colon found |
            close := (i + 1 to: n) detect: [:k | (aText at: k) = $}] ifNone: [0].
            close = 0 ifTrue: [^ aText].
            field := aText copyFrom: i + 1 to: close - 1.
            (field includes: ${) ifTrue: [^ aText].
            colon := field indexOf: $:.
            bang := field indexOf: $!.
            (bang > 0 and: [colon > 0 and: [colon < bang]]) ifTrue: [bang := 0].
            name := field.
            conversion := ''.
            spec := ''.
            colon > 0 ifTrue: [spec := field copyFrom: colon + 1 to: field size. name := field copyFrom: 1 to: colon - 1].
            bang > 0 ifTrue: [conversion := name copyFrom: bang + 1 to: name size. name := name copyFrom: 1 to: bang - 1].
            (bang > 0 and: [conversion size ~= 1]) ifTrue: [^ aText].
            found := aLookup value: name.
            found isNil
              ifTrue: [out nextPut: ${; nextPutAll: name.
                conversion isEmpty ifFalse: [out nextPut: $!; nextPutAll: conversion].
                spec isEmpty ifFalse: [out nextPut: $:; nextPutAll: spec].
                out nextPut: $}]
              ifFalse: [out nextPutAll: found].
            i := close + 1]]
      ifFalse: [
        ch = $}
          ifTrue: [
            (i < n and: [(aText at: i + 1) = $}]) ifFalse: [^ aText].
            out nextPut: $}.
            i := i + 2]
          ifFalse: [out nextPut: ch. i := i + 1]]].
  ^ out contents.

"requires_error: the PBConstraintError of the intent anIntent's requires found false (or PBMissing default) on
 aRecord, the current version of the entity of the cell aCellName: named <type>.<intent>.requires, with the intent's
 meaning and the values of the paths the requires reads (spec section 9; F26)."
PBConstraints class >> requiresError: anIntent type: aTypeName cell: aCellName record: aRecord reader: aReader
  | constraint meaning values |
  constraint := aTypeName , '.' , (anIntent at: 'name') , '.requires'.
  meaning := anIntent at: 'meaning' ifAbsent: [nil].
  values := self values: ((anIntent at: 'requires') at: 'ast') record: aRecord reader: aReader.
  ^ PBConstraintError
    text: 'The intent ' , (PBStatements repr: (anIntent at: 'name')) , ' does not apply to ' , (PBStatements repr: aCellName)
      , ': ' , constraint , ' is false on its current version'
        , ((meaning isNil or: [meaning isEmpty]) ifTrue: [''] ifFalse: [' (' , meaning , ')'])
    constraint: constraint meaning: meaning entity: aCellName values: values.

"rules.py evaluate_rule: whether the rule aConstraint holds on aRecord (its tree evaluated through aReader): only true
 holds; anything else, a refusal of the expression language or of the reader included (PBValidationError,
 PBNotSupportedError, PBUserError), is a violation; a closed store or a dangling reference is a failure of the store
 and passes. The one entry point that evaluates a rule over stored data: refused with PBUnexpectedError when the
 thread holds the space root (P-C); aWhat names the caller there."
PBConstraints class >> evaluateRule: aConstraint record: aRecord reader: aReader what: aWhat
  PBPurity checkNotHoldingRoot: aWhat.
  ^ [(PBExpressionEvaluator evaluate: ((aConstraint at: 'expression') at: 'ast') element: aRecord reader: aReader) == true]
    on: PBDBError do: [:e |
      ((e isKindOf: PBValidationError) or: [(e isKindOf: PBNotSupportedError) or: [e isKindOf: PBUserError]])
        ifFalse: [e pass].
      e return: false].

"rules.py atom_tally: { checked. violators } of the rule aConstraint of a relationship over every atom the end
 anEnd of the owners aRecords ({ cell name. record } pairs) holds: each owner converted by aConvertBlock (value: record
 value: cell name), each atom converted (aConvertBlock value: atom value: nil) and evaluated once (evaluateRule:...);
 violators names the owner of each violating atom."
PBConstraints class >> atomTally: aConstraint end: anEnd records: aRecords convert: aConvertBlock reader: aReader what: aWhat
  | seen checked violators |
  seen := OrderedCollection new.
  checked := 0.
  violators := OrderedCollection new.
  aRecords do: [:pair |
    (self endMembers: (aConvertBlock value: pair last value: pair first) element: anEnd reader: nil) do: [:member | | atom |
      atom := member last.
      (seen anySatisfy: [:s | s == atom]) ifFalse: [
        seen addLast: atom.
        checked := checked + 1.
        (self evaluateRule: aConstraint record: (aConvertBlock value: atom value: nil) reader: aReader what: aWhat)
          ifFalse: [violators addLast: pair first]]]].
  ^ { checked. violators asArray }.
