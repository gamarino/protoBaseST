"-- semdiag.st: what a query is judged by before and beside its rows: diagnostics, rule caveats, definition changes --

Phase 3 of the rc6 parity programme, Task 15 (proto_db v2.0.0rc6 semantic/diagnostics.py: _Diagnosis :110,
diagnose :436, before_reading :447, unit_findings :463, refuse_before_reading :487; semantic/rules.py: Read :544,
_Reads :558, _query_terms :656, _tree_reads :673, term_reads :684, query_caveats :692, the compared fields :722-762,
definition_of :774, _element :788, qualified_definitions :804, _qualified_on :821, DefinitionChange :832,
_from_reads :845, _counterpart :858, definition_changes :880; kinds.py query_refusals :395 is PBKinds
checkKinds:schema:type:, evaluate.st).

  PBSemanticDiagnosis diagnose: aTree session: aSession
      rc6's diagnose(session, tree): the findings of the query tree aTree (well formed, its as_of left out) against
      the catalog of the session's version, an Array of PBItemMaps {code, severity, path, element, catalog,
      repair}, in the order they are found: the from path's steps (wrong_direction), then every term's (where,
      the aggregate's term, group_by, order_by, select): undeclared steps (wrong_direction, not_computed: a name
      only a qualified defined concept defines, D101), steps through a many end (many_step), attributes that carry
      caveats (caveat), comparisons with a value outside declared values (undeclared_value: an error when the
      values are enforced and the filter requires a match that can never hold, else a warning); then the
      wrong_kind errors (PBKinds checkKinds:schema:type:) and the mixed_units findings of a sum, min, max or avg
      over an attribute with a '<dimension>:<path>' unit (one probing query, through the session, grouped by the
      query's group terms and the unit's path: an error when a group holds more than one unit value of a path
      that reaches an attribute, a warning 'unit not checked: ...' when the path reaches an entity and a group
      reaches more than one, when the path is not a path of the type, when the probe fails, and when a computed
      attribute reads the unit's attribute through many members). A finding is reported once per code, path and
      element. Empty when the members' type is not known (a root origin, an untyped cell).
  PBSemanticDiagnosis beforeReading: aTree session: aSession
      rc6's before_reading: the static findings alone, wrong_kind and undeclared_value, errors first, then
      wrong_kind before undeclared_value (a stable sort); no probe
  PBSemanticDiagnosis unitFindings: aTree session: aSession
      rc6's unit_findings: the mixed_units findings diagnose gives, nothing when the aggregate reads no unit
  PBSemanticDiagnosis refuseBeforeReading: aTree session: aSession
      rc6's refuse_before_reading: PBValidationError at the first error of beforeReading:, its text the part of
      the tree, its path and the repair ('the query''s ''where'' at /where: ...'); else the warnings, an Array

  PBTermReads, PBTermRead
      rc6's _Reads and Read: the attribute and role reads of a query tree's terms, each step of every attr path,
      via and aggregate over resolved to the type it is read on, and through the expression of every computed
      attribute, aggregate or defined concept a step reads (D88), recorded under the path of the term that reads
      it; a shared dependency is walked once per walk (its reads memoized), and an element read inside its own
      expression is cut, never looped
  PBSemanticRules queryCaveats: aModel types: aTypes tree: aTree reports: aBlock writeReports: aWriteBlock
      rc6's query_caveats: one {kind: 'rule', rule, level, report, paths} (and write_report when a commit found a
      violation since the latest audit, D99) per operational rule whose expression reads an attribute or role a
      term of the tree reads (where, aggregate, group_by, order_by; on the rule's type, a subtype or a
      supertype), in rule-name order; level is the reported level, report the latest audit report or nil (aBlock and
      aWriteBlock answer { rule -> report }, the session's reports and writeReports, evaluated only when a rule
      is found)
  PBSemanticRules termReads: aModel type: aTypeName term: aTerm path: aPath
      rc6's term_reads: the PBTermRead items of one term
  PBSemanticRules definitionOf: anElement
      rc6's definition_of: the compared fields of a composed element, every field but the presentation,
      governance and identity ones, normalized (a computed attribute without an expression also compares the
      module entries of its provenance)
  PBSemanticRules qualifiedDefinitions: anEntities items: items
      rc6's qualified_definitions: (type, element name) -> the qualified definition statements in force about it
  PBSemanticRules definitionChanges: aModel since: aSinceModel types: aTypes tree: aTree qualified: aQualified
        sinceQualified: aSinceQualified
      rc6's definition_changes (D105): a PBDefinitionChange per element the tree reads (its terms, its selected
      paths and the role steps of a via origin, through both catalogs' dependency walks, on every type a member
      may have) whose definition differs between the two catalogs, in element-name order

Nothing here is cached beyond one walk, and nothing is written."

Import from: 'protobase/errors'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/exprtext'.
Import from: 'protobase/evaluate'.
Import from: 'protobase/compose'.
Import from: 'protobase/catalogmodel'.
Import from: 'protobase/statements'.
Import from: 'protobase/semsession'.
Import from: 'protobase/entities'.
Import from: 'protobase/semquery'.

Object subclass: #PBTermRead instanceVariableNames: 'typeName step path element steps through'.
Object subclass: #PBTermReads instanceVariableNames: 'entities expanding memo state'.
Object subclass: #PBDefinitionChange instanceVariableNames: 'element changed paths keys'.
Object subclass: #PBSemanticRules.
Object subclass: #PBSemanticDiagnosis instanceVariableNames: 'session schema tree state'.

"=== PBTermRead (rules.py Read :544) ================================================================="

"One read of a query tree's term: aStep read on aTypeName, at aPath (the slash path of the tree's term), anElement
 the composed element (nil when not declared); aSteps the attr path from the query's member to this read (an
 Array), nil through many members; aThrough { type. element } of the computed attribute the tree's term reads and
 whose expression made this read, nil for a read the tree itself names."
PBTermRead class >> typeName: aTypeName step: aStep path: aPath element: anElement steps: aSteps through: aThrough
  ^ self basicNew _setTypeName: aTypeName step: aStep path: aPath element: anElement steps: aSteps through: aThrough.

PBTermRead >> _setTypeName: aTypeName step: aStep path: aPath element: anElement steps: aSteps through: aThrough
  "Runs once, on a fresh instance."
  typeName := aTypeName.
  step := aStep.
  path := aPath.
  element := anElement.
  steps := aSteps.
  through := aThrough.
  ^ self.

PBTermRead >> typeName
  ^ typeName.

PBTermRead >> step
  ^ step.

PBTermRead >> path
  ^ path.

PBTermRead >> element
  ^ element.

PBTermRead >> steps
  ^ steps.

PBTermRead >> through
  ^ through.

"The same read under another path, through and steps (rc6's read._replace)."
PBTermRead >> withPath: aPath through: aThrough steps: aSteps
  ^ self class typeName: typeName step: step path: aPath element: element steps: aSteps through: aThrough.

PBTermRead >> printOn: aStream
  aStream nextPutAll: 'PBTermRead('; print: typeName; nextPutAll: ' '; print: step; nextPutAll: ' at '; print: path;
    nextPut: $).

"=== PBTermReads (rules.py _Reads :558) =============================================================="

PBTermReads class >> on: anEntities
  ^ self basicNew _setEntities: anEntities.

"The walk's state is one Dictionary: #found (the reads so far), #through (the computed element being expanded, nil
 at the tree's own terms), #cuts (the self-reads skipped while expanding; an expansion that cut one is never
 memoized) and #walks (the nodes walked, a count)."
PBTermReads >> _setEntities: anEntities
  "Runs once, on a fresh instance."
  entities := anEntities.
  expanding := Set new.
  memo := Dictionary new.
  state := Dictionary new.
  state at: #found put: OrderedCollection new; at: #through put: nil; at: #cuts put: 0; at: #walks put: 0.
  ^ self.

PBTermReads >> found
  ^ state at: #found.

"The number of nodes walk:path:on:prefix: was given (what rc6's test of the shared dependency counts)."
PBTermReads >> walks
  ^ state at: #walks.

PBTermReads >> entities
  ^ entities.

PBTermReads >> _elementOf: aTypeName step: aStep
  | entity |
  entity := entities at: aTypeName ifAbsent: [nil].
  entity isNil ifTrue: [^ nil].
  ^ ((entity at: 'attributes' ifAbsent: [#()]) asArray , (entity at: 'roles' ifAbsent: [#()]) asArray)
    detect: [:each | (each at: 'name') = aStep] ifNone: [nil].

"Record the read of aStep on aTypeName (reached by the attr steps aPrefix, an Array, or nil) and answer the type it
 reaches (nil when not known)."
PBTermReads >> target: aTypeName step: aStep path: aPath prefix: aPrefix
  | element steps target |
  aTypeName isNil ifTrue: [^ nil].
  element := self _elementOf: aTypeName step: aStep.
  steps := aPrefix isNil ifTrue: [nil] ifFalse: [aPrefix , { aStep }].
  self found add: (PBTermRead typeName: aTypeName step: aStep path: aPath element: element steps: steps
    through: (state at: #through)).
  (element notNil and: [element includesKey: 'expression']) ifTrue: [
    (expanding includes: { aTypeName. aStep })
      ifTrue: [state at: #cuts put: (state at: #cuts) + 1]
      ifFalse: [
        | through |
        through := (state at: #through) ifNil: [{ aTypeName. element }].
        (self _expansion: aTypeName step: aStep element: element) do: [:read |
          self found add: (read withPath: aPath through: through
            steps: ((aPrefix isNil or: [read steps isNil]) ifTrue: [nil] ifFalse: [aPrefix , read steps]))]]].
  target := element isNil ifTrue: [nil] ifFalse: [element at: 'target' ifAbsent: [nil]].
  ^ (target notNil and: [entities includesKey: target]) ifTrue: [target] ifFalse: [nil].

"The reads of the expression of the computed anElement (aStep on aTypeName), walked once per walk."
PBTermReads >> _expansion: aTypeName step: aStep element: anElement
  | key found through cuts reads |
  key := { aTypeName. aStep }.
  (memo includesKey: key) ifTrue: [^ memo at: key].
  found := state at: #found.
  through := state at: #through.
  cuts := state at: #cuts.
  state at: #found put: OrderedCollection new; at: #through put: { aTypeName. anElement }.
  expanding add: key.
  [self walk: ((anElement at: 'expression') at: 'ast') path: '' on: aTypeName prefix: #().
   reads := state at: #found]
    ensure: [
      expanding remove: key ifAbsent: [].
      state at: #found put: found; at: #through put: through].
  (state at: #cuts) = cuts ifTrue: [memo at: key put: reads].
  ^ reads.

PBTermReads >> _via: aNode path: aPath on: aTypeName
  | origin typeName |
  origin := PBSchema _plainNode: (aNode at: 2).
  typeName := origin first = 'self'
    ifTrue: [aTypeName]
    ifFalse: [origin first = 'cell'
      ifTrue: [
        | prefix |
        prefix := PBSemanticQueryEngine prefixOf: (origin at: 2).
        (entities includesKey: prefix) ifTrue: [prefix] ifFalse: [nil]]
      ifFalse: [nil]].
  3 to: aNode size do: [:i | typeName := self target: typeName step: (aNode at: i) path: aPath prefix: nil].
  ^ typeName.

"Record the reads of aTerm at aPath on members of aTypeName, reached by the attr steps aPrefix (an Array; nil
 through many members)."
PBTermReads >> walk: aTerm path: aPath on: aTypeName prefix: aPrefix
  | node op |
  state at: #walks put: (state at: #walks) + 1.
  node := PBSchema _plainNode: aTerm.
  (PBKinds _isNode: node) ifFalse: [^ self].
  op := node first.
  op = 'attr' ifTrue: [
    | current prefix |
    current := aTypeName.
    prefix := aPrefix.
    node allButFirst do: [:step |
      current := self target: current step: step path: aPath prefix: prefix.
      prefix := prefix isNil ifTrue: [nil] ifFalse: [prefix , { step }]].
    ^ self].
  op = 'via' ifTrue: [self _via: node path: aPath on: aTypeName. ^ self].
  (op = 'const' or: [op = 'root']) ifTrue: [^ self].
  (PBExpressionText aggregateOperators includes: op) ifTrue: [
    | over member |
    over := PBSchema _plainNode: (node at: 2).
    member := (PBCatalogModel _isText: over)
      ifTrue: [self target: aTypeName step: over path: aPath , '/1' prefix: nil]
      ifFalse: [((PBKinds _isNode: over) and: [over first = 'via'])
        ifTrue: [self _via: over path: aPath , '/1' on: aTypeName]
        ifFalse: [nil]].
    3 to: node size do: [:i | self walk: (node at: i) path: aPath , '/' , (i - 1) printString on: member prefix: nil].
    ^ self].
  2 to: node size do: [:i | self walk: (node at: i) path: aPath , '/' , (i - 1) printString on: aTypeName prefix: aPrefix].

"=== PBDefinitionChange (rules.py DefinitionChange :832) ============================================="

"One element a query reads whose definition differs between two catalogs: anElement its 'Type.name', aChanged the
 fields that differ (sorted), aPaths the slash paths of the terms that read it, aKeys the { type. name } pairs the
 element is known by in either catalog (a Set)."
PBDefinitionChange class >> element: anElement changed: aChanged paths: aPaths keys: aKeys
  ^ self basicNew _setElement: anElement changed: aChanged paths: aPaths keys: aKeys.

PBDefinitionChange >> _setElement: anElement changed: aChanged paths: aPaths keys: aKeys
  "Runs once, on a fresh instance."
  element := anElement.
  changed := aChanged.
  paths := aPaths.
  keys := aKeys.
  ^ self.

PBDefinitionChange >> element
  ^ element.

PBDefinitionChange >> changed
  ^ changed.

PBDefinitionChange >> paths
  ^ paths.

PBDefinitionChange >> keys
  ^ keys.

PBDefinitionChange >> printOn: aStream
  aStream nextPutAll: 'PBDefinitionChange('; print: element; nextPutAll: ' '; print: changed; nextPut: $).

"=== the terms of a query and their reads (rules.py _query_terms :656, _tree_reads :673, term_reads :684) ==="

"The items of aCollection in their first-seen order, each once (Python's list(dict.fromkeys(...)))."
PBSemanticRules class >> unique: aCollection
  | out |
  out := OrderedCollection new.
  aCollection do: [:each | (out includes: each) ifFalse: [out add: each]].
  ^ out asArray.

"{ slash path. term } of each term of aTree that reads the members: its where, its aggregate's operand, its group_by
 and order_by terms and, with withSelect, each selected path (/select/<i>)."
PBSemanticRules class >> queryTerms: aTree select: withSelect
  | parts aggregate |
  parts := OrderedCollection new.
  (aTree at: 'where' ifAbsent: [nil]) isNil ifFalse: [parts add: { '/where'. aTree at: 'where' }].
  aggregate := PBSchema _plainNode: (aTree at: 'aggregate' ifAbsent: [nil]).
  (aggregate notNil and: [aggregate size > 1]) ifTrue: [parts add: { '/aggregate/1'. aggregate at: 2 }].
  ((aTree at: 'group_by' ifAbsent: [nil]) ifNil: [#()]) asArray doWithIndex: [:term :i |
    parts add: { '/group_by/' , (i - 1) printString. term }].
  ((aTree at: 'order_by' ifAbsent: [nil]) ifNil: [#()]) asArray doWithIndex: [:entry :i |
    | term |
    term := (PBSchema _plainNode: entry) first.
    (PBSemanticQueryEngine _isAggregateMarker: term) ifFalse: [
      parts add: { '/order_by/' , (i - 1) printString , '/0'. term }]].
  withSelect ifTrue: [
    ((aTree at: 'select' ifAbsent: [nil]) ifNil: [#()]) asArray doWithIndex: [:name :i |
      parts add: { '/select/' , (i - 1) printString. { 'attr' } , (name subStrings: '.') asArray }]].
  ^ parts asArray.

"The reads (a PBTermReads) of the terms of aTree over members of aTypes, resolved through aModel."
PBSemanticRules class >> treeReads: aModel types: aTypes tree: aTree select: withSelect
  | reads terms |
  reads := PBTermReads on: (aModel at: 'entities').
  terms := self queryTerms: aTree select: withSelect.
  (_PBNames sorted: aTypes asArray) do: [:typeName |
    ((aModel at: 'entities') includesKey: typeName) ifTrue: [
      terms do: [:pair | reads walk: pair last path: pair first on: typeName prefix: #()]]].
  ^ reads.

PBSemanticRules class >> termReads: aModel type: aTypeName term: aTerm path: aPath
  | reads |
  reads := PBTermReads on: (aModel at: 'entities').
  reads walk: aTerm path: aPath on: aTypeName prefix: #().
  ^ reads found asArray.

"=== the rule caveats (rules.py query_caveats :692) =================================================="

PBSemanticRules class >> queryCaveats: aModel types: aTypes tree: aTree reports: aBlock writeReports: aWriteBlock
  | entities reads caveats latest written |
  entities := aModel at: 'entities'.
  reads := self treeReads: aModel types: aTypes tree: aTree select: false.
  caveats := Dictionary new.
  (_PBNames sorted: entities keys asArray) do: [:typeName |
    | entity related |
    entity := entities at: typeName.
    related := nil.
    (entity includesKey: 'roles') ifFalse: [
      (entity at: 'constraints' ifAbsent: [#()]) do: [:constraint |
        | level |
        (constraint includesKey: 'inherited_from') ifFalse: [
          level := PBComposition reportedLevel: entity of: constraint.
          level = 'structural' ifFalse: [
            | names paths rule |
            names := PBExpressionText dependencies: (PBSchema _plainNode: ((constraint at: 'expression') at: 'ast')).
            related isNil ifTrue: [
              related := (PBComposition subtypesOf: typeName in: aModel) copy.
              entities keysDo: [:other |
                ((PBComposition subtypesOf: other in: aModel) includes: typeName) ifTrue: [related add: other]]].
            paths := (reads found select: [:read | (related includes: read typeName) and: [names includes: read step]])
              collect: [:read | read path].
            paths isEmpty ifFalse: [
              | caveat |
              rule := PBSemanticSession ruleName: typeName constraint: constraint.
              caveat := PBItemMap new.
              caveat at: 'kind' put: 'rule'; at: 'rule' put: rule; at: 'level' put: level; at: 'report' put: nil;
                at: 'paths' put: (self unique: paths).
              caveats at: rule put: caveat]]]]]].
  caveats isEmpty ifTrue: [^ #()].
  latest := aBlock value.
  written := aWriteBlock value.
  ^ (_PBNames sorted: caveats keys asArray) collect: [:rule |
    | caveat |
    caveat := caveats at: rule.
    caveat at: 'report' put: (latest at: rule ifAbsent: [nil]).
    (written includesKey: rule) ifTrue: [caveat at: 'write_report' put: (written at: rule)].
    caveat].

"=== definition changes (rules.py :722-1012, D105) ==================================================="

"rules.py PRESENTATION_FIELDS, GOVERNANCE_FIELDS and IDENTITY_FIELDS: the fields definition_of does not compare."
PBSemanticRules class >> uncomparedFields
  ^ #('label' 'help' 'synonyms' 'examples' 'group' 'order'
      'sensitivity' 'certification' 'deprecated' 'caveats' 'required' 'transitions' 'indexed' 'on_delete'
      'enforced' 'level' 'value_type_enforced' 'values_enforced' 'key_enforced' 'keys_enforced' 'atoms_enforced'
      'invariants_enforced' 'value_types_enforced'
      'name' 'aliases' 'storage' 'inherited_from' 'provenance').

"aValue in a form two catalogs compare equal in (rules.py _norm): every map a PBItemMap, every list or tuple an
 Array, recursively."
PBSemanticRules class >> norm: aValue
  (PBStatements _isMap: aValue) ifTrue: [
    | out |
    out := PBItemMap new.
    (PBStatements _keysOf: aValue) do: [:key | out at: key put: (self norm: (aValue at: key))].
    ^ out].
  (PBStatements _isSequence: aValue) ifTrue: [^ aValue asArray collect: [:each | self norm: each]].
  ^ aValue.

PBSemanticRules class >> definitionOf: anElement
  | out |
  out := PBItemMap new.
  (PBStatements _keysOf: anElement) do: [:key |
    (self uncomparedFields includes: key) ifFalse: [out at: key put: (self norm: (anElement at: key))]].
  ((#('computed' 'computed_stored') includes: (anElement at: 'kind' ifAbsent: [nil]))
      and: [(anElement includesKey: 'expression') not]) ifTrue: [
    out at: 'provenance' put: ((self norm: ((anElement at: 'provenance' ifAbsent: [nil]) ifNil: [#()]))
      reject: [:entry | PBStatements isStatementId: entry])].
  ^ out.

"Python's a == b over the normalized values definitionOf: answers."
PBSemanticRules class >> same: one as: other
  ^ PBStatements _pyEqual: one to: other.

"The attribute or role of aTypeName named aName in anEntities, else the one whose aliases hold aName or one of
 anAliases, else the one named by one of anAliases; nil when there is none (rules.py _element)."
PBSemanticRules class >> element: anEntities type: aTypeName name: aName aliases: anAliases
  | entity elements found wanted |
  entity := anEntities at: aTypeName ifAbsent: [nil].
  entity isNil ifTrue: [^ nil].
  elements := (entity at: 'attributes' ifAbsent: [#()]) asArray , (entity at: 'roles' ifAbsent: [#()]) asArray.
  found := elements detect: [:each | (each at: 'name') = aName] ifNone: [nil].
  found isNil ifTrue: [
    wanted := { aName } , anAliases asArray.
    found := elements detect: [:each |
      ((each at: 'aliases' ifAbsent: [#()]) ifNil: [#()]) asArray anySatisfy: [:alias | wanted includes: alias]]
      ifNone: [nil]].
  (found isNil and: [anAliases notEmpty]) ifTrue: [
    found := elements detect: [:each | anAliases asArray includes: (each at: 'name')] ifNone: [nil]].
  ^ found.

PBSemanticRules class >> _aliasesOf: anElement
  anElement isNil ifTrue: [^ #()].
  ^ ((anElement at: 'aliases' ifAbsent: [#()]) ifNil: [#()]) asArray.

"A map's items as a list of { key. value } pairs sorted by key (Python's sorted(d.items()) of a map with distinct
 keys)."
PBSemanticRules class >> _sortedItems: aMap
  ^ (_PBNames sorted: (PBStatements _keysOf: aMap) asArray) collect: [:key | { key. aMap at: key }].

"A list sorted by the Python repr of its items (Python's sorted(values, key=repr)): a canonical order, the same for
 both catalogs."
PBSemanticRules class >> _sortedByRepr: aCollection
  ^ ((aCollection asArray collect: [:each | { PBStatements repr: each. each }])
    asSortedCollection: [:a :b | a first <= b first]) asArray collect: [:pair | pair last].

PBSemanticRules class >> qualifiedDefinitions: anEntities items: items
  | found out |
  found := Dictionary new.
  (PBStatements inForce: items) do: [:item |
    ((item at: 'kind') = 'definition' and: [(PBStatements _isFalsy: (item at: 'qualifiers' ifAbsent: [nil])) not]) ifTrue: [
      | resolved |
      resolved := PBStatements resolveSubject: (item at: 'subject') in: anEntities.
      (resolved notNil and: [(resolved at: 2) notNil]) ifTrue: [
        | entry |
        entry := { self _sortedItems: (PBStatements plain: (item at: 'qualifiers')).
          self _sortedItems: (PBStatements plain: (item at: 'value')) }.
        (found at: { resolved first. resolved last } ifAbsentPut: [OrderedCollection new]) add: entry]]].
  out := Dictionary new.
  found keysAndValuesDo: [:key :values | out at: key put: (self _sortedByRepr: values)].
  ^ out.

"The qualified definitions that reach the copy of aName on aTypeName: those stated on the type itself or on one of
 its supertypes (rules.py _qualified_on)."
PBSemanticRules class >> qualifiedOn: aModel qualified: aQualified type: aTypeName name: aName
  | out |
  out := OrderedCollection new.
  aQualified keysAndValuesDo: [:key :entries |
    (key last = aName and: [((aModel at: 'entities') includesKey: key first)
        and: [(PBComposition subtypesOf: key first in: aModel) includes: aTypeName]]) ifTrue: [out addAll: entries]].
  ^ self _sortedByRepr: out.

"The role steps of a via origin from a cell whose name gives its type, each recorded in aReads at /from/<i>."
PBSemanticRules class >> _fromReads: aReads tree: aTree
  | origin typeName |
  origin := PBSchema _plainNode: (aTree at: 'from' ifAbsent: [nil]).
  ((origin isClassObject not and: [origin isKindOf: Array]) and: [origin size > 2 and: [origin first = 'via']])
    ifFalse: [^ self].
  ((PBSchema _plainNode: (origin at: 2)) isKindOf: Array) ifFalse: [^ self].
  ((PBSchema _plainNode: (origin at: 2)) first = 'cell'
      and: [PBCatalogModel _isText: (PBSchema _plainNode: (origin at: 2)) last]) ifFalse: [^ self].
  typeName := PBSemanticQueryEngine prefixOf: (PBSchema _plainNode: (origin at: 2)) last.
  (aReads entities includesKey: typeName) ifFalse: [typeName := nil].
  3 to: origin size do: [:i |
    typeName := aReads target: typeName step: (origin at: i) path: '/from/' , (i - 1) printString prefix: nil].

"{ type. copy }: for anElement, the inherited copy on aTypeName (a type aHome has and anOther lacks), the supertype
 it is compared through and that supertype's copy in anOther (nil when anOther has none); { aTypeName. nil } when
 none has it (rules.py _counterpart)."
PBSemanticRules class >> counterpart: aHome other: anOther qualified: aHomeQualified type: aTypeName element: anElement
  | name aliases lineage mine copies |
  name := anElement at: 'name'.
  aliases := self _aliasesOf: anElement.
  lineage := (PBComposition linearizationOf: aTypeName in: aHome) allButFirst
    select: [:t | (anOther at: 'entities') includesKey: t].
  mine := { self definitionOf: anElement. self qualifiedOn: aHome qualified: aHomeQualified type: aTypeName name: name }.
  copies := OrderedCollection new.
  lineage do: [:t |
    | copy |
    copy := self element: (aHome at: 'entities') type: t name: name aliases: #().
    copy isNil ifFalse: [copies add: { t. copy }]].
  copies do: [:pair |
    (self same: { self definitionOf: pair last.
        self qualifiedOn: aHome qualified: aHomeQualified type: pair first name: (pair last at: 'name') } as: mine)
      ifTrue: [^ { pair first. self element: (anOther at: 'entities') type: pair first name: name aliases: aliases }]].
  copies isEmpty ifFalse: [
    ^ { copies first first. self element: (anOther at: 'entities') type: copies first first name: name aliases: aliases }].
  ^ { aTypeName. nil }.

PBSemanticRules class >> _sameAsOwner: anElement catalog: aCatalog name: aName
  | owner copy |
  owner := anElement at: 'inherited_from' ifAbsent: [nil].
  owner isNil ifTrue: [^ true].
  copy := self element: (aCatalog at: 'entities') type: owner name: aName aliases: #().
  ^ copy notNil and: [self same: (self definitionOf: copy) as: (self definitionOf: anElement)].

PBSemanticRules class >> definitionChanges: aModel since: aSinceModel types: aTypes tree: aTree qualified: aQualified
    sinceQualified: aSinceQualified
  | members pairKeys pairs found |
  members := Set new.
  aTypes do: [:typeName |
    { aModel. aSinceModel } do: [:current |
      ((current at: 'entities') includesKey: typeName) ifTrue: [
        members addAll: (PBComposition subtypesOf: typeName in: current)]]].
  pairKeys := OrderedCollection new.
  pairs := Dictionary new.
  { aModel. aSinceModel } do: [:current |
    | reads |
    reads := self treeReads: current types: members tree: aTree select: true.
    self _fromReads: reads tree: aTree.
    reads found do: [:read |
      | now then nowType thenType key entry |
      now := self element: (aModel at: 'entities') type: read typeName name: read step aliases: #().
      then := self element: (aSinceModel at: 'entities') type: read typeName name: read step
        aliases: (self _aliasesOf: now).
      (now isNil and: [then notNil]) ifTrue: [
        now := self element: (aModel at: 'entities') type: read typeName name: (then at: 'name') aliases: #()].
      (now isNil and: [then isNil]) ifFalse: [
        nowType := read typeName.
        thenType := read typeName.
        (((aSinceModel at: 'entities') includesKey: read typeName) not and: [now notNil
            and: [(PBStatements _isFalsy: (now at: 'inherited_from' ifAbsent: [nil])) not]])
          ifTrue: [
            | pair |
            pair := self counterpart: aModel other: aSinceModel qualified: aQualified type: read typeName element: now.
            thenType := pair first.
            then := pair last]
          ifFalse: [(((aModel at: 'entities') includesKey: read typeName) not and: [then notNil
              and: [(PBStatements _isFalsy: (then at: 'inherited_from' ifAbsent: [nil])) not]]) ifTrue: [
            | pair |
            pair := self counterpart: aSinceModel other: aModel qualified: aSinceQualified type: read typeName
              element: then.
            nowType := pair first.
            now := pair last]].
        key := { read typeName. (now ifNil: [then]) at: 'name' }.
        entry := pairs at: key ifAbsent: [nil].
        entry isNil ifTrue: [
          entry := { now. then. OrderedCollection new. nowType. thenType }.
          pairs at: key put: entry.
          pairKeys add: key].
        (entry at: 3) add: read path]]].
  found := Dictionary new.
  pairKeys do: [:key |
    | typeName name entry now then paths nowType thenType keys changed declared inherited owner element known |
    typeName := key first.
    name := key last.
    entry := pairs at: key.
    now := entry at: 1.
    then := entry at: 2.
    paths := entry at: 3.
    nowType := entry at: 4.
    thenType := entry at: 5.
    keys := Set new.
    keys add: key.
    { { now. nowType }. { then. thenType } } do: [:pair |
      pair first isNil ifFalse: [
        keys add: { pair first at: 'inherited_from' ifAbsent: [pair last]. pair first at: 'name' }.
        keys add: { typeName. pair first at: 'name' }]].
    (now isNil or: [then isNil])
      ifTrue: [changed := OrderedCollection with: (now isNil ifTrue: ['removed'] ifFalse: ['added'])]
      ifFalse: [
        | ours theirs fields |
        ours := self definitionOf: now.
        theirs := self definitionOf: then.
        fields := Set new.
        fields addAll: (PBStatements _keysOf: ours); addAll: (PBStatements _keysOf: theirs).
        changed := OrderedCollection new.
        (_PBNames sorted: fields asArray) do: [:field |
          (self same: (ours at: field ifAbsent: [nil]) as: (theirs at: field ifAbsent: [nil])) ifFalse: [
            changed add: field]].
        (self same: (self qualifiedOn: aModel qualified: aQualified type: nowType name: (now at: 'name'))
            as: (self qualifiedOn: aSinceModel qualified: aSinceQualified type: thenType name: (then at: 'name')))
          ifFalse: [changed add: 'qualified_definitions']].
    changed isEmpty ifFalse: [
      declared := now ifNil: [then].
      inherited := ({ { now. aModel. aQualified. nowType }. { then. aSinceModel. aSinceQualified. thenType } }
        select: [:quad | quad first notNil]) allSatisfy: [:quad |
          | e c q on |
          e := quad at: 1. c := quad at: 2. q := quad at: 3. on := quad at: 4.
          (self _sameAsOwner: e catalog: c name: (e at: 'name'))
            and: [self same: (self qualifiedOn: c qualified: q type: on name: (e at: 'name'))
              as: (self qualifiedOn: c qualified: q type: (e at: 'inherited_from' ifAbsent: [on]) name: (e at: 'name'))]].
      owner := inherited ifTrue: [declared at: 'inherited_from' ifAbsent: [typeName]] ifFalse: [typeName].
      element := owner , '.' , (declared at: 'name').
      known := found at: element ifAbsent: [nil].
      found at: element put: (known isNil
        ifTrue: [PBDefinitionChange element: element changed: (_PBNames sorted: changed asSet asArray)
          paths: (self unique: paths) keys: keys]
        ifFalse: [
          | merged |
          merged := Set new.
          merged addAll: known changed; addAll: changed.
          PBDefinitionChange element: element changed: (_PBNames sorted: merged asArray)
            paths: (self unique: known paths , paths asArray) keys: (known keys copy addAll: keys; yourself)])]].
  ^ (_PBNames sorted: found keys asArray) collect: [:element | found at: element].

"=== PBSemanticDiagnosis (diagnostics.py _Diagnosis :110) ============================================"

"rc6's _CATALOG_KEYS: the catalog keys a finding reports about its element."
PBSemanticDiagnosis class >> catalogKeys
  ^ #('meaning' 'cardinality' 'unit' 'values' 'level' 'caveats').

"rc6's DIAGNOSTIC_CODES."
PBSemanticDiagnosis class >> codes
  ^ #('mixed_units' 'undeclared_value' 'wrong_direction' 'many_step' 'caveat' 'wrong_kind' 'not_computed').

PBSemanticDiagnosis class >> unitAggregates
  ^ #('sum' 'min' 'max' 'avg').

"How a refusal names the part of a query tree (diagnostics.py _PARTS)."
PBSemanticDiagnosis class >> partName: aPart
  aPart = 'where' ifTrue: [^ 'the query''s ''where'''].
  aPart = 'aggregate' ifTrue: [^ 'the query''s aggregate'].
  aPart = 'group_by' ifTrue: [^ 'the query''s ''group_by'''].
  aPart = 'order_by' ifTrue: [^ 'the query''s ''order_by'''].
  ^ 'the query part ' , (PBStatements repr: aPart).

PBSemanticDiagnosis class >> new
  ^ PBUserError signal: 'A diagnosis is made with PBSemanticDiagnosis session: aSession tree: aTree'.

"One run over aTree (its as_of left out) against the catalog of aSession's version."
PBSemanticDiagnosis class >> session: aSession tree: aTree
  | tree |
  tree := PBItemMap new.
  aTree keysAndValuesDo: [:key :value | key = 'as_of' ifFalse: [tree at: key put: value]].
  ^ self basicNew _setSession: aSession tree: tree.

"The run's state is one Dictionary: #found (the findings so far), #seen (the { code. path. element } reported) and
 #base (the members' type, nil when not known)."
PBSemanticDiagnosis >> _setSession: aSession tree: aTree
  "Runs once, on a fresh instance."
  session := aSession.
  schema := (PBEntityReader on: aSession) schema.
  tree := aTree.
  state := Dictionary new.
  state at: #found put: OrderedCollection new; at: #seen put: Set new.
  state at: #base put: self _originType.
  ^ self.

PBSemanticDiagnosis >> base
  ^ state at: #base.

"rc6 _Diagnosis.probe_session (diagnostics.py:122): the session the probing queries run on, opened on first need.
 For diagnose it is a session over a read-only snapshot of the version the session reads (rc6 _unrecorded), the
 session itself when it is a snapshot's, so a diagnosis over a transaction records no read; unitFindings: probes in
 place (probeInPlace), its reads entering the read set as the query's do (Task 11 fix round 1)."
PBSemanticDiagnosis >> probeSession
  | tr probe |
  (state includesKey: #probe) ifTrue: [^ state at: #probe].
  tr := session transaction.
  probe := tr isNil
    ifTrue: [session]
    ifFalse: [(tr database snapshotAt: tr snapshotRef) semanticSession].
  state at: #probe put: probe.
  ^ probe.

"Run the probing queries through the session itself (rc6 probe_in_place=True)."
PBSemanticDiagnosis >> probeInPlace
  state at: #probe put: session.

PBSemanticDiagnosis >> found
  ^ (state at: #found) asArray.

PBSemanticDiagnosis >> _clearFound
  state at: #found put: OrderedCollection new.

"=== findings ===="

PBSemanticDiagnosis >> report: aCode severity: aSeverity path: aPath owner: anOwner element: anElement
    repair: aRepair catalog: aCatalog
  | name key finding catalog |
  name := anOwner , '.' , (anElement at: 'name').
  key := { aCode. aPath. name }.
  ((state at: #seen) includes: key) ifTrue: [^ self].
  (state at: #seen) add: key.
  catalog := PBItemMap new.
  self class catalogKeys do: [:k |
    (anElement includesKey: k) ifTrue: [catalog at: k put: (PBStatements plain: (anElement at: k))]].
  aCatalog isNil ifFalse: [aCatalog keysAndValuesDo: [:k :v | catalog at: k put: v]].
  finding := PBItemMap new.
  finding at: 'code' put: aCode; at: 'severity' put: aSeverity; at: 'path' put: aPath; at: 'element' put: name;
    at: 'catalog' put: catalog; at: 'repair' put: aRepair.
  (state at: #found) add: finding.

PBSemanticDiagnosis >> report: aCode severity: aSeverity path: aPath owner: anOwner element: anElement repair: aRepair
  ^ self report: aCode severity: aSeverity path: aPath owner: anOwner element: anElement repair: aRepair catalog: nil.

"Report each operator of the tree applied to declared kinds it cannot take (wrong_kind)."
PBSemanticDiagnosis >> wrongKinds
  (PBKinds checkKinds: tree schema: schema type: self base) do: [:refusal |
    | owner element declared |
    owner := (refusal at: 4) first.
    element := (refusal at: 4) last.
    declared := PBItemMap new.
    (element includesKey: 'value_type') ifTrue: [declared at: 'value_type' put: (element at: 'value_type')].
    self report: 'wrong_kind' severity: 'error' path: (refusal at: 1) owner: owner element: element
      repair: (refusal at: 2) , '; instead, ' , (refusal at: 3) catalog: declared].

"=== types ===="

PBSemanticDiagnosis >> _isA: aTypeName of: aSupertype
  ^ (schema has: aSupertype) and: [PBComposition is: aTypeName a: aSupertype in: schema model].

"{ owner type. element } of the attribute or role aStep of aTypeName, or of one of its subtypes when the type itself
 does not declare it; nil when nobody does."
PBSemanticDiagnosis >> _declared: aTypeName step: aStep
  | element |
  element := schema element: aTypeName name: aStep.
  element isNil ifFalse: [^ { aTypeName. element }].
  (_PBNames sorted: (PBComposition subtypesOf: aTypeName in: schema model) asArray) do: [:sub |
    element := schema element: sub name: aStep.
    element isNil ifFalse: [^ { sub. element }]].
  ^ nil.

"Report aStep if it is a role of some type whose target is aTypeName (the roles that point at it)."
PBSemanticDiagnosis >> _wrongDirection: aPath type: aTypeName step: aStep
  (_PBNames sorted: (schema model at: 'entities') keys asArray) do: [:owner |
    | element inverse |
    element := schema element: owner name: aStep.
    (element notNil and: [(element at: 'target' ifAbsent: [nil]) notNil
        and: [self _isA: aTypeName of: (element at: 'target')]]) ifTrue: [
      inverse := element at: 'inverse' ifAbsent: [nil].
      (inverse notNil and: [(schema element: aTypeName name: inverse) notNil]) ifTrue: [
        self report: 'wrong_direction' severity: 'error' path: aPath owner: owner element: element
          repair: aTypeName , ' has no ' , (PBStatements repr: aStep) , '; ' , owner , '.' , aStep , ' points at '
            , aTypeName , ', which reaches ' , owner , ' through its own role ' , (PBStatements repr: inverse)
            , ' (the inverse): follow ' , (PBStatements repr: inverse) , ' instead']]].

"Report aStep, which aTypeName does not declare, when a qualified defined concept in force defines it on that type,
 a supertype or a subtype (D101)."
PBSemanticDiagnosis >> _notComputed: aPath type: aTypeName step: aStep
  | subject dot |
  subject := session qualifiedSubject: { aTypeName. aStep }.
  subject isNil ifTrue: [^ self].
  dot := (subject size to: 1 by: -1) detect: [:i | (subject at: i) = $.] ifNone: [0].
  self report: 'not_computed' severity: 'error' path: aPath owner: (subject copyFrom: 1 to: dot - 1)
    element: (PBItemMap new at: 'name' put: (subject copyFrom: dot + 1 to: subject size); yourself)
    repair: subject , ' is defined only by a defined concept stated under qualifiers, which no query computes: '
      , 'queries read the model without qualifiers; retract it and state it again without qualifiers'.

"The type of the members the from reaches, diagnosing its steps, or nil when not known."
PBSemanticDiagnosis >> _originType
  | origin ofType typeName chosen |
  origin := PBSchema _plainNode: (tree at: 'from').
  ofType := tree at: 'of_type' ifAbsent: [nil].
  chosen := [:aDefault |
    ((PBCatalogModel _isText: ofType) and: [schema has: ofType]) ifTrue: [ofType] ifFalse: [aDefault]].
  origin first = 'extent' ifTrue: [
    (schema has: (origin at: 2)) ifFalse: [^ nil].
    ^ chosen value: (origin at: 2)].
  (origin first ~= 'via' or: [(PBSchema _plainNode: (origin at: 2)) first ~= 'cell']) ifTrue: [^ nil].
  typeName := PBSemanticQueryEngine prefixOf: (PBSchema _plainNode: (origin at: 2)) last.
  (schema has: typeName) ifFalse: [^ nil].
  3 to: origin size do: [:i |
    | declared element |
    declared := self _declared: typeName step: (origin at: i).
    declared isNil ifTrue: [
      self _wrongDirection: '/from/' , (i - 1) printString type: typeName step: (origin at: i).
      ^ nil].
    element := declared last.
    ((element includesKey: 'target') and: [schema has: (element at: 'target')]) ifFalse: [^ nil].
    typeName := element at: 'target'].
  ^ chosen value: typeName.

"=== paths ===="

"Follow an attr's aSteps from the members' type, diagnosing them; { owner type. element } of the last step when it
 is known, else nil."
PBSemanticDiagnosis >> resolve: aPath steps: aSteps
  | typeName last |
  typeName := self base.
  last := nil.
  aSteps doWithIndex: [:step :i |
    | here declared element |
    (typeName isNil or: [(PBCatalogModel _isText: step) not or: [step beginsWith: '@']]) ifTrue: [^ nil].
    here := aPath , '/' , i printString.
    declared := self _declared: typeName step: step.
    declared isNil ifTrue: [
      self _wrongDirection: here type: typeName step: step.
      self _notComputed: here type: typeName step: step.
      ^ nil].
    element := declared last.
    last := declared.
    i = aSteps size ifTrue: [^ last].
    ((element includesKey: 'target') and: [schema has: (element at: 'target')]) ifFalse: [^ nil].
    (PBEntityReader isSingleEnd: element) ifFalse: [
      self report: 'many_step' severity: 'error' path: here owner: declared first element: element
        repair: (PBSemanticQueryEngine manyStepRefusal: declared first step: step)].
    typeName := element at: 'target'].
  ^ last.

PBSemanticDiagnosis >> _caveatText: aValue
  ^ (PBCatalogModel _isText: aValue) ifTrue: [aValue] ifFalse: [PBStatements repr: aValue].

"Walk the expression aTerm found at aPath: resolve its attr paths, check its comparisons and report its caveats.
 anOwners collects path -> { owner. element. steps } of every attribute read; isRequired is whether every member
 the query reads must satisfy aTerm (the where, or a term reached from it through and alone)."
PBSemanticDiagnosis >> walk: aPath term: aTerm owners: anOwners required: isRequired
  | node |
  node := PBSchema _plainNode: aTerm.
  ((PBKinds _isNode: node) and: [node first ~= 'const']) ifFalse: [^ self].
  node first = 'attr' ifTrue: [
    | found |
    found := self resolve: aPath steps: node allButFirst.
    found isNil ifFalse: [
      | owner element |
      owner := found first.
      element := found last.
      anOwners at: aPath put: { owner. element. node allButFirst }.
      (element includesKey: 'caveats') ifTrue: [
        self report: 'caveat' severity: 'warning' path: aPath owner: owner element: element
          repair: 'read the caveat before relying on ' , owner , '.' , (element at: 'name') , ': '
            , (self _caveatText: (element at: 'caveats'))]].
    ^ self].
  ((PBExpressionText comparisonOperators includes: node first) or: [node first = 'in']) ifTrue: [
    self _checkValues: aPath node: node required: isRequired].
  2 to: node size do: [:i |
    self walk: aPath , '/' , (i - 1) printString term: (node at: i) owners: anOwners
      required: (isRequired and: [node first = 'and'])].

PBSemanticDiagnosis >> _isConst: aNode
  ^ (PBKinds _isNode: aNode) and: [aNode first = 'const'].

PBSemanticDiagnosis >> _checkValues: aPath node: aNode required: isRequired
  | comparison sides |
  aNode size = 3 ifFalse: [^ self].
  comparison := PBExpressionText comparisonOperators includes: aNode first.
  sides := comparison
    ifTrue: [{ { 1. aNode at: 2. aNode at: 3 }. { 2. aNode at: 3. aNode at: 2 } }]
    ifFalse: [{ { 1. aNode at: 2. aNode at: 3 } }].
  sides do: [:side |
    | attr other found |
    attr := PBSchema _plainNode: (side at: 2).
    other := PBSchema _plainNode: (side at: 3).
    (((PBKinds _isNode: attr) and: [attr first = 'attr']) and: [self _isConst: other]) ifTrue: [
      found := self resolve: aPath , '/' , (side at: 1) printString steps: attr allButFirst.
      (found notNil and: [found last includesKey: 'values']) ifTrue: [
        | owner element values constants outside |
        owner := found first.
        element := found last.
        values := (element at: 'values') asArray.
        constants := (aNode first = 'in' and: [PBStatements _isSequence: (other at: 2)])
          ifTrue: [(other at: 2) asArray]
          ifFalse: [{ other at: 2 }].
        outside := constants select: [:value |
          value notNil and: [(values anySatisfy: [:declared | PBStatements _pyEqual: declared to: value]) not]].
        outside isEmpty ifFalse: [
          self _outside: outside of: constants node: aNode path: aPath owner: owner element: element
            values: values required: isRequired]]]].

PBSemanticDiagnosis >> _outside: anOutside of: aConstants node: aNode path: aPath owner: anOwner element: anElement
    values: aValues required: isRequired
  | name listed written |
  name := anOwner , '.' , (anElement at: 'name').
  listed := ', ' join: (aValues collect: [:each | PBStatements repr: each]).
  written := ', ' join: (anOutside collect: [:each | PBStatements repr: each]).
  (PBComposition valuesEnforced: schema model element: anElement) ifFalse: [
    ^ self report: 'undeclared_value' severity: 'warning' path: aPath owner: anOwner element: anElement
      repair: name , ' takes only ' , listed , '; ' , written , ' is not one of them, but the values are described, '
        , 'not enforced, so a stored value may still be ' , written
        , ': the query runs; check the spelling, or compare with one of them'].
  (isRequired and: [aNode first = '==' or: [aNode first = 'in' and: [anOutside size = aConstants size]]]) ifTrue: [
    ^ self report: 'undeclared_value' severity: 'error' path: aPath owner: anOwner element: anElement
      repair: name , ' takes only ' , listed , ', and the values are enforced (no stored value lies outside them); '
        , written , ' is not one of them, so this comparison can never hold, whatever is stored, and the filter '
        , 'requires it: compare with one of them'].
  ^ self report: 'undeclared_value' severity: 'warning' path: aPath owner: anOwner element: anElement
    repair: name , ' takes only ' , listed , ', and the values are enforced (no stored value lies outside them); '
      , written , ' is not one of them, so no stored value equals ' , written
      , ': the query runs, and its answer depends on the data; check the spelling, or compare with one of them'.

"=== units ===="

"aText split at each occurrence of aCharacter, empty pieces kept (Python's str.split(sep))."
PBSemanticDiagnosis class >> split: aText at: aCharacter
  | out start |
  out := OrderedCollection new.
  start := 1.
  1 to: aText size do: [:i |
    (aText at: i) = aCharacter ifTrue: [out add: (aText copyFrom: start to: i - 1). start := i + 1]].
  out add: (aText copyFrom: start to: aText size).
  ^ out asArray.

"What follows the first ':' of aUnit."
PBSemanticDiagnosis class >> unitSource: aUnit
  | at |
  at := aUnit indexOf: $:.
  ^ aUnit copyFrom: at + 1 to: aUnit size.

PBSemanticDiagnosis class >> isPathUnit: aUnit
  ^ (PBCatalogModel _isText: aUnit) and: [aUnit includes: $:].

"{ steps. reaches an entity } of the <path> of anElement's <dimension>:<path> unit, or nil when it has no such unit
 or the path is not known."
PBSemanticDiagnosis >> _unitPath: anOwner element: anElement
  | unit steps typeName found |
  unit := anElement at: 'unit' ifAbsent: [nil].
  (self class isPathUnit: unit) ifFalse: [^ nil].
  steps := self class split: (self class unitSource: unit) at: $..
  typeName := anOwner.
  found := nil.
  steps doWithIndex: [:step :i |
    | declared |
    declared := typeName notNil ifTrue: [self _declared: typeName step: step] ifFalse: [nil].
    declared isNil ifTrue: [^ nil].
    found := declared last.
    i < steps size ifTrue: [
      ((found includesKey: 'target') and: [schema has: (found at: 'target')]) ifFalse: [^ nil].
      typeName := found at: 'target']].
  ^ { steps. found includesKey: 'target' }.

"How a value of the probe is told from another (Python's repr; rc6's _distinct_per_group calls repr without a
 catch, diagnostics.py:344)."
PBSemanticDiagnosis class >> _keyOf: aValue
  ^ PBStatements repr: aValue.

"Whether, in some group of the probe, aTerm takes more than one value; nil when the probe fails."
PBSemanticDiagnosis >> _distinctPerGroup: aGroupBy term: aTerm
  | probe rows values |
  probe := PBItemMap new.
  #('from' 'of_type' 'where') do: [:key | (tree includesKey: key) ifTrue: [probe at: key put: (tree at: key)]].
  probe at: 'aggregate' put: #('count'); at: 'group_by' put: aGroupBy , { aTerm }.
  rows := [(self probeSession query: probe) at: 'rows'] on: PBDBError do: [:e | e return: nil].
  rows isNil ifTrue: [^ nil].
  values := Dictionary new.
  rows do: [:row |
    | group |
    group := (row at: 'group') asArray.
    (values at: (self class _keyOf: group allButLast) ifAbsentPut: [Set new]) add: (self class _keyOf: group last)].
  ^ values anySatisfy: [:each | each size > 1].

"{ path. owner. element. steps } of the attributes with a unit that aTerm (at aPath) reads through the expression of
 a computed attribute it names, the computed attribute declaring no unit of its own."
PBSemanticDiagnosis >> _derived: aPath term: aTerm
  | out |
  out := OrderedCollection new.
  (PBSemanticRules termReads: schema model type: self base term: aTerm path: aPath) do: [:read |
    (read through isNil or: [read element isNil or: [read through last includesKey: 'unit']]) ifFalse: [
      (self class isPathUnit: (read element at: 'unit' ifAbsent: [nil])) ifTrue: [
        out add: { aPath. read typeName. read element. read steps }]]].
  ^ out.

PBSemanticDiagnosis >> mixedUnits: anOwners
  | aggregate groupBy reads |
  aggregate := PBSchema _plainNode: (tree at: 'aggregate' ifAbsent: [nil]).
  (aggregate isNil or: [aggregate isEmpty or: [(self class unitAggregates includes: aggregate first) not]]) ifTrue: [
    ^ self].
  groupBy := ((tree at: 'group_by' ifAbsent: [nil]) ifNil: [#()]) asArray.
  reads := OrderedCollection new.
  anOwners keysAndValuesDo: [:path :triple | reads add: { path. triple first. triple at: 2. triple last }].
  aggregate size > 1 ifTrue: [reads addAll: (self _derived: '/aggregate/1' term: (aggregate at: 2))].
  reads do: [:read |
    | path owner element steps unit |
    path := read at: 1. owner := read at: 2. element := read at: 3. steps := read at: 4.
    unit := element at: 'unit' ifAbsent: [nil].
    ((path beginsWith: '/aggregate') and: [self class isPathUnit: unit]) ifTrue: [
      self _unit: unit path: path owner: owner element: element steps: steps groupBy: groupBy]].

PBSemanticDiagnosis >> _unit: aUnit path: aPath owner: anOwner element: anElement steps: aSteps groupBy: aGroupBy
  | name found unitSteps source mixed |
  name := anOwner , '.' , (anElement at: 'name').
  found := self _unitPath: anOwner element: anElement.
  found isNil ifTrue: [
    ^ self report: 'mixed_units' severity: 'warning' path: aPath owner: anOwner element: anElement
      repair: 'unit not checked: ' , name , ' is in ' , (PBStatements repr: aUnit) , ', and '
        , (PBStatements repr: (self class unitSource: aUnit)) , ' is not a path of ' , anOwner
        , ', so the catalog does not say which unit each value is in: check that the values share one, or filter to one'].
  unitSteps := found first.
  source := '.' join: unitSteps.
  aSteps isNil ifTrue: [
    ^ self report: 'mixed_units' severity: 'warning' path: aPath owner: anOwner element: anElement
      repair: 'unit not checked: ' , name , ' is in ' , (PBStatements repr: aUnit)
        , ' and is read through a computed attribute over many members, so one probe cannot group its values by '
        , source , ': check that they share one'].
  mixed := self _distinctPerGroup: aGroupBy term: { 'attr' } , aSteps asArray allButLast , unitSteps.
  mixed isNil ifTrue: [
    ^ self report: 'mixed_units' severity: 'warning' path: aPath owner: anOwner element: anElement
      repair: 'unit not checked: the values of ' , source , ' could not be read to check ' , name , '''s unit '
        , (PBStatements repr: aUnit)].
  mixed ifFalse: [^ self].
  found last ifTrue: [
    ^ self report: 'mixed_units' severity: 'warning' path: aPath owner: anOwner element: anElement
      repair: 'unit not checked: the unit depends on ' , source , ', which the catalog does not state: check that '
        , 'every group''s members share it, or group by it'].
  ^ self report: 'mixed_units' severity: 'error' path: aPath owner: anOwner element: anElement
    repair: name , ' is in ' , (PBStatements repr: aUnit) , ', and a group holds more than one ' , source
      , ': group by ' , source , ' (or filter to one)'.

"=== the tree ===="

"Walk every term of the tree, with no probing query; path -> { owner. element. steps } of every attribute read (a
 PBItemMap, in the order the paths are first read)."
PBSemanticDiagnosis >> walkTree
  | owners aggregate |
  owners := PBItemMap new.
  (tree at: 'where' ifAbsent: [nil]) isNil ifFalse: [
    self walk: '/where' term: (tree at: 'where') owners: owners required: true].
  aggregate := PBSchema _plainNode: (tree at: 'aggregate' ifAbsent: [nil]).
  (aggregate notNil and: [aggregate size > 1]) ifTrue: [
    self walk: '/aggregate/1' term: (aggregate at: 2) owners: owners required: false].
  ((tree at: 'group_by' ifAbsent: [nil]) ifNil: [#()]) asArray doWithIndex: [:term :i |
    self walk: '/group_by/' , (i - 1) printString term: term owners: owners required: false].
  ((tree at: 'order_by' ifAbsent: [nil]) ifNil: [#()]) asArray doWithIndex: [:entry :i |
    | term |
    term := (PBSchema _plainNode: entry) first.
    (PBSemanticQueryEngine _isAggregateMarker: term) ifFalse: [
      self walk: '/order_by/' , (i - 1) printString , '/0' term: term owners: owners required: false]].
  ((tree at: 'select' ifAbsent: [nil]) ifNil: [#()]) asArray doWithIndex: [:name :i |
    self walk: '/select/' , (i - 1) printString term: { 'attr' } , (name subStrings: '.') asArray owners: owners
      required: false].
  ^ owners.

PBSemanticDiagnosis >> run
  | owners |
  self base isNil ifTrue: [^ self found].
  owners := self walkTree.
  self wrongKinds.
  self mixedUnits: owners.
  ^ self found.

"=== the entry points (diagnose :436, before_reading :447, unit_findings :463, refuse_before_reading :487) ===="

PBSemanticDiagnosis class >> diagnose: aTree session: aSession
  ^ (self session: aSession tree: aTree) run.

PBSemanticDiagnosis class >> beforeReading: aTree session: aSession
  | diagnosis found rank |
  diagnosis := self session: aSession tree: aTree.
  diagnosis base isNil ifTrue: [^ #()].
  diagnosis _clearFound.
  diagnosis walkTree.
  diagnosis wrongKinds.
  found := diagnosis found select: [:finding | #('wrong_kind' 'undeclared_value') includes: (finding at: 'code')].
  rank := [:finding |
    ((finding at: 'severity') = 'error' ifTrue: [0] ifFalse: [2]) + ((finding at: 'code') = 'wrong_kind' ifTrue: [0] ifFalse: [1])].
  ^ PBStatements _sorted: found by: [:finding | rank value: finding].

PBSemanticDiagnosis class >> unitFindings: aTree session: aSession
  | aggregate diagnosis owners |
  aggregate := PBSchema _plainNode: (aTree at: 'aggregate' ifAbsent: [nil]).
  (aggregate isNil or: [aggregate isEmpty or: [(self unitAggregates includes: aggregate first) not]]) ifTrue: [^ #()].
  diagnosis := self session: aSession tree: aTree.
  diagnosis probeInPlace.
  diagnosis base isNil ifTrue: [^ #()].
  owners := diagnosis walkTree.
  diagnosis _clearFound.
  diagnosis mixedUnits: owners.
  ^ diagnosis found.

PBSemanticDiagnosis class >> refuseBeforeReading: aTree session: aSession
  ^ self refuseBeforeReading: aTree session: aSession keep: nil.

"The same, with aKeepBlockOrNil (rc6's keep): a finding it does not accept is neither refused nor answered (the agent
 drops a finding about an element it withholds, plan Task 18). The refusal names no stored value, so it is marked
 plain (rc6's semantic_plain): the agent boundary reports it as it is."
PBSemanticDiagnosis class >> refuseBeforeReading: aTree session: aSession keep: aKeepBlockOrNil
  | warnings |
  warnings := OrderedCollection new.
  (self beforeReading: aTree session: aSession) do: [:finding |
    (aKeepBlockOrNil isNil or: [aKeepBlockOrNil value: finding]) ifTrue: [
      (finding at: 'severity') = 'error' ifTrue: [
        | part |
        part := (self split: (finding at: 'path') at: $/) at: 2.
        ^ PBValidationError new markPlain; signal: (self partName: part) , ' at ' , (finding at: 'path') , ': '
          , (finding at: 'repair')].
      warnings add: finding]].
  ^ warnings asArray.

"=== the session's checked query (session.py query :771, _query :817) ==============================="

"The query aTree on the session's version (session.py _query): refused before reading at the first error the catalog
 finds (PBSemanticDiagnosis refuseBeforeReading:session:), then run by the engine; the warnings found before
 reading and the unit findings (PBSemanticDiagnosis unitFindings:session:) are the answer's 'diagnostics', absent
 when there is none."
PBSemanticSession >> query: aTree members: aBoolean
  ^ self _reading: [
  ^ self query: aTree members: aBoolean selection: nil policy: nil units: true.]

"The same for the agent interface (session.py _query :817; plan Task 18): aSelectionOrNil and aPolicyOrNil as
 PBSemanticQueryEngine >> query:members:selection:policy: takes them, and withUnits false leaves the unit findings
 out (the agent's checked mode has them already)."
PBSemanticSession >> query: aTree members: aBoolean selection: aSelectionOrNil policy: aPolicyOrNil units: withUnits
  ^ self _reading: [
  | tree warnings answer |
  PBSemanticQueryEngine check: aTree.
  tree := self _dated: aTree.
  warnings := OrderedCollection new.
  warnings addAll: (PBSemanticDiagnosis refuseBeforeReading: tree session: self).
  answer := (PBSemanticQueryEngine on: self) query: tree members: aBoolean selection: aSelectionOrNil
    policy: aPolicyOrNil.
  withUnits ifTrue: [warnings addAll: (PBSemanticDiagnosis unitFindings: tree session: self)].
  warnings isEmpty ifFalse: [answer at: 'diagnostics' put: warnings asArray].
  ^ answer.]

"session.py check_declared :832: refuse aTree as query: refuses it before reading anything (its shape, what it names
 that the catalog does not declare, a since that names no version in the history of the version read, a valid_at of
 another kind than a period it reads); nothing is read but the catalog and the history."
PBSemanticSession >> checkDeclared: aTree
  ^ self _reading: [
  | tree |
  PBSemanticQueryEngine check: aTree.
  tree := self _dated: aTree.
  (PBSemanticQueryEngine on: self) checkDeclared: tree.
  (tree includesKey: 'since') ifTrue: [self _sinceVersion: (tree at: 'since')].]

"rc6's diagnose(session, tree): the findings of the well-formed query aTree (PBSemanticDiagnosis)."
PBSemanticSession >> diagnose: aTree
  ^ self _reading: [
  PBSemanticQueryEngine check: aTree.
  ^ PBSemanticDiagnosis diagnose: aTree session: self.]

"The rule caveats of aTree over members of aTypes (rules.py query_caveats), for the engine."
PBSemanticSession >> _ruleCaveats: aTree types: aTypes model: aModel
  ^ PBSemanticRules queryCaveats: aModel types: aTypes tree: aTree reports: [self reports]
    writeReports: [self writeReports].

"=== since (session.py _since_version :858, _definition_caveats :915; D105) ========================="

"session.py DEFINING_KINDS and TOOK_EFFECT."
PBSemanticSession class >> definingKinds
  ^ #('definition' 'defined_concept' 'migration' 'data_extension' 'data_type').

PBSemanticSession class >> tookEffect
  ^ #('accepted' 'replaced' 'retracted').

"{ number. ref } of aSnapshot as an answer's version gives it."
PBSemanticSession class >> _versionOf: aSnapshot
  | out |
  out := PBItemMap new.
  out at: 'number' put: aSnapshot version; at: 'ref' put: aSnapshot ref base64Encoded.
  ^ out.

"{ snapshot. version } of the version a query's aSince names, or nil when it is the version the session reads and
 the session reads that version's stored catalog (no definition can differ); a session over a transaction that
 stages installs compares its own catalog with its base, the version read (rc6 fix round 1, I4). aSince is the 'ref' an answer
 gave (base64 text) or a version number; it names the version read or one before it in its history, walked back from
 the version read (the cost grows with how far back the series starts, never further); anything else is
 PBValidationError with rc6's texts."
PBSemanticSession >> _sinceVersion: aSince
  | number database target wanted root same |
  number := snapshot version.
  database := snapshot database.
  target := nil.
  "A transaction whose own installs alter the catalog it reads compares that catalog with its base too: the version
   read is the base, the catalog read is not (rc6 fix round 1, I4; phase 5, Task 9)."
  same := self _pendingCatalog
    ifTrue: [| base | base := database snapshotAt: snapshot ref. { base. self class _versionOf: base }]
    ifFalse: [nil].
  (aSince isString and: [aSince isSymbol not])
    ifTrue: [
      target := [database snapshotAt: aSince] on: PBReferenceError do: [:e |
        ^ PBValidationError signal: 'A query''s ''since'' is not the ''ref'' of a version of this database: '
          , e messageText].
      target ref = snapshot ref ifTrue: [^ same].
      wanted := target version]
    ifFalse: [
      ((aSince == true or: [aSince == false]) not and: [aSince isInteger and: [aSince >= 0]]) ifFalse: [
        ^ PBValidationError signal: 'A query''s ''since'' is the ''ref'' of a version an answer gave (a base64 string) '
          , 'or a version number from history (an int of at least 0), not ' , (PBStatements repr: aSince)].
      wanted := aSince].
  wanted > number ifTrue: [
    ^ PBValidationError signal: 'A query''s ''since'' names version ' , wanted printString
      , ', later than the version the query reads (' , number printString
      , '): a series starts no later than the point it reads'].
  (wanted = number and: [target isNil]) ifTrue: [^ same].
  root := snapshot _root.
  [root notNil] whileTrue: [
    root version = wanted ifTrue: [
      | found |
      found := PBSnapshot basicNew _setRoot: root database: database.
      (target notNil and: [found ref ~= target ref]) ifTrue: [root := nil] ifFalse: [
        ^ { found. self class _versionOf: found }]].
    (root notNil and: [root version < wanted]) ifTrue: [root := nil].
    root isNil ifFalse: [root := root previous]].
  ^ PBValidationError signal: 'A query''s ''since'' names a version (' , wanted printString
    , ') that is not in the history of the version the query reads (' , number printString , ')'.

"What the statement record anItem did (statements.py act :1839): proposed, accepted, replaced (an acceptance that
 supersedes a statement in force), retracted or withdrawn; aById maps the ids of the version's statements to them."
PBSemanticSession class >> act: anItem byId: aById
  | status target |
  status := anItem at: 'status'.
  status = 'proposed' ifTrue: [^ 'proposed'].
  status = 'superseded' ifTrue: [^ 'withdrawn'].
  status = 'retracted' ifTrue: [^ 'retracted'].
  target := aById at: (anItem at: 'supersedes' ifAbsent: [nil]) ifAbsent: [nil].
  ^ (target notNil and: [(target at: 'status') = 'accepted']) ifTrue: ['replaced'] ifFalse: ['accepted'].

"{ statement id -> attribution } of the stored statements anItems (statements.py attributions :1850): each record's
 own copy (nil when its commit declared none), else the attribution of the version its transaction made, walked
 back from the version read, never past the oldest such version."
PBSemanticSession >> _attributions: anItems
  | found missing root |
  found := Dictionary new.
  missing := Dictionary new.
  anItems do: [:item |
    | attribution |
    attribution := item at: 'attribution' ifAbsent: [nil].
    attribution notNil
      ifTrue: [found at: (item at: 'id') put: (attribution isEmpty ifTrue: [nil] ifFalse: [PBStatements plain: attribution])]
      ifFalse: [(missing at: (item at: 'transaction') ifAbsentPut: [OrderedCollection new]) add: (item at: 'id')]].
  root := missing isEmpty ifTrue: [nil] ifFalse: [snapshot _root].
  [root notNil and: [missing notEmpty]] whileTrue: [
    | ids |
    ids := missing removeKey: root version ifAbsent: [#()].
    ids do: [:id |
      found at: id put: (root attribution isNil ifTrue: [nil] ifFalse: [root attribution asDictionary])].
    root := root previous].
  missing do: [:ids | ids do: [:id | found at: id put: nil]].
  ^ found.

"The (type, element name) pairs the statement record anItem is about, in either catalog (session.py _statement_keys)."
PBSemanticSession class >> _statementKeys: anItem model: aModel since: aSinceModel byId: aById
  | found path dot |
  found := Set new.
  (PBStatements dataKinds includes: (anItem at: 'kind')) ifTrue: [
    | value |
    value := anItem at: 'value' ifAbsent: [nil].
    (value isNil and: [(anItem at: 'supersedes' ifAbsent: [nil]) notNil]) ifTrue: [
      | closed |
      closed := aById at: (anItem at: 'supersedes') ifAbsent: [nil].
      value := closed isNil ifTrue: [nil] ifFalse: [closed at: 'value' ifAbsent: [nil]]].
    ((value ifNil: [PBItemMap new]) at: 'elements' ifAbsent: [#()]) do: [:element |
      (element includesKey: 'scope') ifFalse: [found add: { anItem at: 'subject'. element at: 'name' }]].
    ^ found].
  path := anItem at: 'subject'.
  { aModel. aSinceModel } do: [:catalog |
    | resolved |
    resolved := PBStatements resolveSubject: path in: (catalog at: 'entities').
    (resolved notNil and: [(resolved at: 2) notNil]) ifTrue: [found add: { resolved first. resolved last }]].
  dot := (path size to: 1 by: -1) detect: [:i | (path at: i) = $.] ifNone: [0].
  (dot > 1 and: [dot < path size]) ifTrue: [found add: { path copyFrom: 1 to: dot - 1. path copyFrom: dot + 1 to: path size }].
  ^ found.

"The definition_changed caveats of aTree over members of aTypes, read through aModel (the catalog of the version
 read), against the catalog of aSince ({ snapshot. version }, _sinceVersion:): one per element the tree reads whose
 definition differs (PBSemanticRules definitionChanges:...), {kind: 'definition_changed', element, since, version,
 changed, paths, statements}, in element order; statements are the committed statements about the element of a
 defining kind that took effect and whose commit made a version in (since, version read], in commit order."
PBSemanticSession >> _definitionCaveats: aTree types: aTypes model: aModel since: aSince
  | then sinceVersion sinceModel stored thenItems changes byId window about who version |
  then := aSince first.
  sinceVersion := aSince last.
  (PBRegistryRoots listedModulesIn: then _root objects) isEmpty
    ifTrue: [
      sinceModel := PBItemMap new.
      sinceModel at: 'entities' put: PBItemMap new.
      thenItems := #()]
    ifFalse: [
      | session |
      session := PBSemanticSession on: then.
      sinceModel := session _verified.
      thenItems := session _statementItems].
  stored := self _statementItems.
  changes := PBSemanticRules definitionChanges: aModel since: sinceModel types: aTypes tree: aTree
    qualified: (PBSemanticRules qualifiedDefinitions: (aModel at: 'entities') items: stored)
    sinceQualified: (PBSemanticRules qualifiedDefinitions: (sinceModel at: 'entities') items: thenItems).
  changes isEmpty ifTrue: [^ #()].
  byId := Dictionary new.
  stored do: [:item | byId at: (item at: 'id') put: item].
  window := (PBStatements _sorted: stored asArray by: [:item | PBStatements _order: item]) select: [:item |
    | transaction |
    transaction := item at: 'transaction' ifAbsent: [nil].
    (transaction notNil and: [(sinceVersion at: 'number') < transaction and: [transaction <= snapshot version
      and: [self class definingKinds includes: (item at: 'kind')]]])
      and: [self class tookEffect includes: (self class act: item byId: byId)]].
  about := Dictionary new.
  changes do: [:change |
    about at: change element put: (window select: [:item |
      ((self class _statementKeys: item model: aModel since: sinceModel byId: byId)
        anySatisfy: [:key | change keys includes: key])])].
  who := self _attributions: (about values inject: OrderedCollection new into: [:all :items | all addAll: items; yourself]).
  version := self version.
  ^ changes collect: [:change |
    | caveat |
    caveat := PBItemMap new.
    caveat at: 'kind' put: 'definition_changed'; at: 'element' put: change element;
      at: 'since' put: sinceVersion copy; at: 'version' put: version copy;
      at: 'changed' put: change changed asArray; at: 'paths' put: change paths asArray;
      at: 'statements' put: ((about at: change element) collect: [:item |
        | entry number |
        number := PBItemMap new.
        number at: 'number' put: (item at: 'transaction').
        entry := PBItemMap new.
        entry at: 'id' put: (item at: 'id'); at: 'kind' put: (item at: 'kind');
          at: 'status' put: (self class act: item byId: byId); at: 'version' put: number;
          at: 'attribution' put: (who at: (item at: 'id') ifAbsent: [nil]);
          at: 'reason' put: (item at: 'reason' ifAbsent: [nil]).
        entry]) asArray.
    caveat].
