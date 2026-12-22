"-- semquery.st: PBSemanticQueryEngine, the query engine of a semantic session --

Phase 3 of the rc6 parity programme, Tasks 14a and 14b (proto_db v2.0.0rc6 semantic/entities.py: _in_term_kind
:2238, _aggregated :2246, _grouped :2251, _row_keys :2276, _ordered :2281, _skipped_caveats :2844, Operations.query
:2299, _periods :2328, period_types :2349, _check_valid_at :2372, _query :2397, check_declared :2460, _check_declared
:2472, _check_path :2504, _traverse :2526, _extent :2547, _reached :2569, _static_types :2588, _members :2606,
_row_version :2636, _satisfying :2639, _indexed :2646, _terms :2708, _rewrite :2810, _sort_key :2835,
_checked_order :2973, check_query :2980, _reads_only :3069, _EndIndex :371, Schema.plannable :645, _QueryReader
:1005, many_step_refusal :303; semantic/session.py query :771, _dated :811, _query :817; semantic/rules.py _Reads
:558 and _query_terms :656; semantic/kinds.py period_refusal :218; semantic/expressions.py Periods :233 and
reading_instant :279, fold_terms :760 and counting_skipped :795).

  PBSemanticQueryEngine check: aTree
      rc6's check_query: the shape of a query tree, before anything is read. A tree is a Dictionary (a PBItemMap
      included) whose keys are among from, of_type, where, select, aggregate, group_by, order_by, limit, as_of,
      since and valid_at; from is a via from a root or a cell, a bare root, or ['extent', type name]; where, the
      aggregate's term, the group_by and order_by terms are expressions of the language checked as in a query
      (PBExpressionText check:inQuery:, the depth limit included); select a list of attribute paths ('a.b'); limit
      an Integer of at least 1; of_type a type name; valid_at a CalendarDate or a DateTime; since a non-empty
      String or an Integer of at least 0. Anything else is PBValidationError with rc6's text
  PBSemanticQueryEngine on: aSession
  anEngine query: aTree members: aBoolean
      rc6's Operations.query over the session's version (decision P3-23 for what is not here): the tree checked
      (check:), its as_of compared with the version's ref (a different one is PBUserError, rc6's text: a session
      reads one version), what it names checked against the catalog before anything is read (an of_type and an
      extent's type the catalog describes, every step of the from path and of the terms declared on the members'
      type or a subtype, no attr step through a many end, a valid_at of the kind of every period the query reads,
      the operator valid_at only on records with a period), then read:
        - the members: a cell, a bare root or a via from either, each member once in first-reached order, a role
          bound by lineage followed to the member that holds at the query's valid_at (else the session's, else
          now); an extent, every current entity of the type and its subtypes in cell-name order, found by the
          family's cell prefixes; the last end of a via from one record planned over its stored collection (the
          where's conjuncts the collection's indexes answer go to PBQuery, the rest is a residual);
        - at a valid_at, only the records whose period holds then (every member, every target a path follows, the
          extent's records), a maintained aggregate over members with a period computed at that date;
        - of_type keeps the members of the type and its subtypes; order_by sorts by each term in turn, stably,
          UNKNOWN, NO_VALUE and MISSING last in either direction, a value no order ranks refused; limit keeps the
          first members; select gives each row as a PBItemMap of the selected paths, a path that reads nothing
          left out, a computed value in its expression's kind; without select each row is a PBEntityVersion;
        - with an aggregate (Task 14b, decision P3-24), ['count'] or [op, term] (op sum, min, max or avg): without
          group_by one row, a PBItemMap holding the figure under op's name (none when min, max or avg has no
          contributing term), count the number of members, the others folded exactly (PBDecimalMath; avg's
          quotient at 28 digits) and given in the kind the catalog declares for the term (D89); with group_by,
          one row per group in the order the groups first appear, {group: the values, op: the figure}, a group of
          no contributing term without op, order_by over the group terms or 'aggregate', limit after the order,
          and a missing group value nil (distinct from NO_VALUE and UNKNOWN). A term UNKNOWN or NO_VALUE
          contributes nothing; the UNKNOWN ones are counted per term node by the query's reader.
      The answer is a PBItemMap {rows, explain, version, query, terms}, then caveats (valid_time_unrestricted, once
      per type with a period the query read, when it reads at no date; skipped_unknown, once per aggregate term of
      the tree that skipped UNKNOWN values, by its slash path) and, with aBoolean and no aggregate, members (the
      version each row reads). The rule caveats come first and the definition_changed ones (since, resolved by
      PBSemanticSession >> _sinceVersion: after the declared check) after valid_time_unrestricted; the kind
      check before reading and the diagnostics are the session's (semdiag.st, Task 15)
  aSession query: aTree, aSession query: aTree members: aBoolean
      rc6's SemanticSession.query: the tree checked, given the session's valid_at when it has none (_dated), run
      by the engine

  PBQueryReader
      rc6's _QueryReader: the session's reader (PBEntityConceptReader) while a query evaluates its terms. A path
      step a record does not hold is read as missing only when the record's type, or a subtype, declares it; an
      undeclared one is PBValidationError (rc6's text); on a record of a type the catalog does not describe, what
      it stores is read, at the last step what it inherits, anything else is refused. It reads at the query's
      periods (a PBPeriods: inPeriod:, recomputed:name:, readingInstant; a maintained aggregate it recomputes at the
      query's date is the registry's aggregate read under them, past the value the record stores), and counts the UNKNOWN terms each
      aggregate skips (noteSkipped:term:, skipped)

Nothing is cached: each query reads the session's verified model (PBSemanticStore's memo, P3-18) and the snapshot."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/keys'.
Import from: 'protobase/collections'.
Import from: 'protobase/records'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/terms'.
Import from: 'protobase/query'.
Import from: 'protobase/resolution'.
Import from: 'protobase/exprtext'.
Import from: 'protobase/evaluate'.
Import from: 'protobase/compose'.
Import from: 'protobase/catalogmodel'.
Import from: 'protobase/statements'.
Import from: 'protobase/migrations'.
Import from: 'protobase/semsession'.
Import from: 'protobase/entities'.
Import from: 'protobase/validtime'.

Object subclass: #PBSemanticQueryEngine instanceVariableNames: 'session entityReader schema reader'.
PBEntityConceptReader subclass: #PBQueryReader instanceVariableNames: 'periods skipped'.
PBExpressionReader subclass: #PBStoredReader instanceVariableNames: 'snapshot'.

"=== constants ======================================================================================"

PBSemanticQueryEngine class >> queryKeys
  ^ #('aggregate' 'as_of' 'from' 'group_by' 'limit' 'of_type' 'order_by' 'select' 'since' 'valid_at' 'where').

PBSemanticQueryEngine class >> fromPart
  ^ 'the query''s ''from'''.

PBSemanticQueryEngine class >> wherePart
  ^ 'the query''s ''where'''.

PBSemanticQueryEngine class >> aggregatePart
  ^ 'the query''s aggregate'.

PBSemanticQueryEngine class >> groupPart
  ^ 'the query''s ''group_by'''.

PBSemanticQueryEngine class >> orderPart
  ^ 'the query''s ''order_by'''.

"The operators whose operands the declared-attribute check follows (_CHECKED_OPERATORS)."
PBSemanticQueryEngine class >> checkedOperators
  ^ #('+' '-' '*' '==' '!=' '<' '<=' '>' '>=' 'and' 'or' 'not').

PBSemanticQueryEngine class >> aggregates
  ^ #('sum' 'count' 'min' 'max' 'avg').

PBSemanticQueryEngine class >> asOfRefusal
  ^ 'This session reads one version; to read another, open a session over Database.snapshot_at(<ref>) and query it'.

"aBlock's value; a PBDBError it signals is marked with aPart, the part of the query it arose in, unless a part
 nearer to it already marked it (rc6's _tagged and _tag), and passed on unchanged. The agent boundary reports a
 failure by that part (PBAgentRead, plan Task 18); no other reader of the error sees a difference."
PBSemanticQueryEngine class >> _tagged: aPart do: aBlock
  ^ aBlock on: PBDBError do: [:e | e markPart: aPart. e pass].

"rc6's many_step_refusal: an attr step, not the last, through the many end aStep of anOwner."
PBSemanticQueryEngine class >> manyStepRefusal: anOwner step: aStep
  ^ anOwner , '.' , aStep , ' is a many end, so the path does not name one value: use a via over '
    , (PBStatements repr: aStep) , ' (and read the attribute of its members)'.

"=== check_query (:2980) ============================================================================"

PBSemanticQueryEngine class >> _isText: aValue
  ^ PBExpressionText _isText: aValue.

PBSemanticQueryEngine class >> _isList: aValue
  ^ aValue isClassObject not and: [(aValue isKindOf: Array) or: [aValue isKindOf: OrderedCollection]].

PBSemanticQueryEngine class >> _isMap: aValue
  ^ aValue isClassObject not and: [aValue isKindOf: Dictionary].

PBSemanticQueryEngine class >> _isInteger: aValue
  ^ aValue isClassObject not and: [aValue isInteger and: [aValue ~~ true and: [aValue ~~ false]]].

PBSemanticQueryEngine class >> _invalid: aText
  ^ PBValidationError signal: aText.

PBSemanticQueryEngine class >> check: aTree
  | unknown origin select aggregate groupBy orderBy limit ofType |
  (self _isMap: aTree) ifFalse: [
    ^ self _invalid: 'A query is a mapping, not ' , (PBCatalogModel pyTypeName: aTree)].
  unknown := (aTree keys asArray reject: [:key | self queryKeys includes: key]) asSortedCollection: [:a :b | a <= b].
  unknown isEmpty ifFalse: [
    ^ self _invalid: 'A query has the keys ' , (PBStatements repr: self queryKeys) , '; unknown keys '
      , (PBStatements repr: unknown asArray)].
  origin := aTree at: 'from' ifAbsent: [nil].
  ((self _isList: origin) and: [origin notEmpty and: [#('via' 'root' 'extent') includes: origin first]]) ifFalse: [
    ^ self _invalid: 'A query''s ''from'' is a via expression, a bare root or a type''s extent, not '
      , (PBStatements repr: origin)].
  origin first = 'extent'
    ifTrue: [
      (origin size = 2 and: [(self _isText: (origin at: 2)) and: [(origin at: 2) notEmpty]]) ifFalse: [
        ^ self _invalid: 'A query''s ''from'' extent is ["extent", <type name>], not ' , (PBStatements repr: origin)]]
    ifFalse: [PBExpressionText check: origin inQuery: true].
  (origin first = 'via' and: [((origin at: 2) asArray at: 1) = 'self']) ifTrue: [
    ^ self _invalid: 'A query has no current element: its ''from'' starts at a root or a cell'].
  (aTree at: 'where' ifAbsent: [nil]) isNil ifFalse: [PBExpressionText check: (aTree at: 'where') inQuery: true].
  select := aTree at: 'select' ifAbsent: [nil].
  (select notNil and: [(self _isText: select) or: [(self _isList: select) not
      or: [(select allSatisfy: [:name | (self _isText: name) and: [name notEmpty
        and: [(name subStrings: '.') size = ((name occurrencesOf: $.) + 1)]]]) not]]]) ifTrue: [
    ^ self _invalid: 'A query''s ''select'' is a list of attribute paths, not ' , (PBStatements repr: select)].
  aggregate := aTree at: 'aggregate' ifAbsent: [nil].
  aggregate notNil ifTrue: [
    ((self _isList: aggregate) and: [aggregate notEmpty and: [(self aggregates includes: aggregate first)
        and: [aggregate size = (aggregate first = 'count' ifTrue: [1] ifFalse: [2])]]]) ifFalse: [
      ^ self _invalid: 'A query''s ''aggregate'' is [''count''] or [op, term] with op one of sum, min, max, avg, not '
        , (PBStatements repr: aggregate)].
    aggregate first = 'count' ifFalse: [PBExpressionText check: (aggregate at: 2) inQuery: true]].
  groupBy := aTree at: 'group_by' ifAbsent: [nil].
  orderBy := aTree at: 'order_by' ifAbsent: [nil].
  limit := aTree at: 'limit' ifAbsent: [nil].
  groupBy notNil ifTrue: [
    aggregate isNil ifTrue: [^ self _invalid: 'A query''s ''group_by'' needs an ''aggregate'': it gives one row per group'].
    ((self _isList: groupBy) and: [groupBy notEmpty]) ifFalse: [
      ^ self _invalid: 'A query''s ''group_by'' is a non-empty list of terms, not ' , (PBStatements repr: groupBy)].
    groupBy do: [:term | PBExpressionText check: term inQuery: true]].
  orderBy notNil ifTrue: [
    ((self _isList: orderBy) and: [orderBy notEmpty and: [orderBy allSatisfy: [:item |
        (self _isList: item) and: [item size = 2 and: [#('asc' 'desc') includes: (item at: 2)]]]]]) ifFalse: [
      ^ self _invalid: 'A query''s ''order_by'' is a non-empty list of [term, ''asc'' | ''desc''] items, not '
        , (PBStatements repr: orderBy)].
    orderBy do: [:item |
      | term |
      term := item at: 1.
      ((self _isText: term) and: [term = 'aggregate'])
        ifTrue: [groupBy isNil ifTrue: [^ self _invalid: 'An ''order_by'' term ''aggregate'' needs a ''group_by''']]
        ifFalse: [
          PBExpressionText check: term inQuery: true.
          (groupBy notNil and: [(groupBy includes: term) not]) ifTrue: [
            ^ self _invalid: 'A grouped query''s ''order_by'' terms are its group terms or ''aggregate'', not '
              , (PBStatements repr: term)]]].
    (aggregate notNil and: [groupBy isNil]) ifTrue: [
      ^ self _invalid: 'An ''order_by'' with an ''aggregate'' needs a ''group_by'': an aggregate alone is one row']].
  (limit notNil and: [(self _isInteger: limit) not or: [limit < 1]]) ifTrue: [
    ^ self _invalid: 'A query''s ''limit'' is an int of at least 1, not ' , (PBStatements repr: limit)].
  ofType := aTree at: 'of_type' ifAbsent: [nil].
  (ofType notNil and: [(self _isText: ofType) not or: [ofType isEmpty]]) ifTrue: [
    ^ self _invalid: 'A query''s ''of_type'' is a type name, not ' , (PBStatements repr: ofType)].
  ((aTree includesKey: 'valid_at') and: [(self _isInstant: (aTree at: 'valid_at')) not]) ifTrue: [
    ^ self _invalid: 'A query''s ''valid_at'' is the instant it reads the world at: a date or a datetime, of the kind '
      , 'of the periods it reads (an agent gives it as ISO 8601 text), not '
      , (PBExpressionEvaluator describeOperand: (aTree at: 'valid_at'))].
  (aTree includesKey: 'since') ifTrue: [
    | since |
    since := aTree at: 'since'.
    (((self _isText: since) and: [since notEmpty]) or: [(self _isInteger: since) and: [since >= 0]]) ifFalse: [
      ^ self _invalid: 'A query''s ''since'' is the version a series started at: the ''ref'' of a version an answer '
        , 'gave (a base64 string) or a version number from history (an int of at least 0), not '
        , (PBStatements repr: since)]].
  ^ aTree.

"The type prefix of the cell name aName: what precedes its last '#', all of it when it has none (Python's
 name.rsplit('#', 1)[0])."
PBSemanticQueryEngine class >> prefixOf: aName
  | at |
  at := (1 to: aName size) reverse detect: [:i | (aName at: i) = $#] ifNone: [0].
  ^ at = 0 ifTrue: [aName] ifFalse: [aName copyFrom: 1 to: at - 1].

"The type prefix of the cell name aName as an extent reads it (migrations.family_cells: name.rpartition('#')[0]):
 what precedes its last '#', and '' when it has none, so a cell whose name has no '#' is in no extent. prefixOf:
 is the rsplit form the other readers of rc6 use (_static_types, _check_declared, _Reads)."
PBSemanticQueryEngine class >> familyPrefixOf: aName
  (aName includes: $#) ifFalse: [^ ''].
  ^ self prefixOf: aName.

"Python's isinstance(value, datetime.date): a CalendarDate or a DateTime."
PBSemanticQueryEngine class >> _isInstant: aValue
  ^ aValue isClassObject not and: [(aValue isKindOf: CalendarDate) or: [aValue isKindOf: DateTime]].

"=== making an engine ==============================================================================="

PBSemanticQueryEngine class >> new
  ^ PBUserError signal: 'A query engine is made with PBSemanticQueryEngine on: aSemanticSession'.

PBSemanticQueryEngine class >> on: aSession
  ^ self basicNew _setSession: aSession.

PBSemanticQueryEngine >> _setSession: aSession
  "Runs once, on a fresh instance."
  session isNil ifFalse: [^ PBUserError signal: 'PBSemanticQueryEngine is immutable'].
  session := aSession.
  entityReader := PBEntityReader on: aSession.
  schema := entityReader schema.
  reader := entityReader conceptReader: schema.
  ^ self.

"=== the catalog checks (check_declared :2460) ======================================================="

"The composed entity aTypeName, refused with rc6's texts when the catalog does not describe it or it is retired
 (Schema.entity)."
PBSemanticQueryEngine >> _entity: aTypeName
  | found |
  found := schema _entity: aTypeName.
  found isNil ifTrue: [
    ^ PBValidationError signal: 'The semantic catalog describes no type ' , (PBStatements repr: aTypeName)].
  (PBSchema _isTrue: (found at: 'retired' ifAbsent: [false])) ifTrue: [
    ^ PBValidationError signal: 'The semantic catalog describes no current type ' , (PBStatements repr: aTypeName)
      , ': it is retired'].
  ^ found.

PBSemanticQueryEngine >> _subtypes: aTypeName
  ^ PBComposition subtypesOf: aTypeName in: schema model.

PBSemanticQueryEngine >> _sortedSubtypes: aTypeName
  ^ ((self _subtypes: aTypeName) asArray asSortedCollection: [:a :b | a <= b]) asArray.

PBSemanticQueryEngine >> checkDeclared: aTree
  | ofType |
  ofType := aTree at: 'of_type' ifAbsent: [nil].
  ofType isNil ifFalse: [self _entity: ofType].
  ((aTree at: 'from') at: 1) = 'extent' ifTrue: [self _entity: ((aTree at: 'from') at: 2)].
  self _checkDeclared: (aTree at: 'from') ofType: ofType tree: aTree.
  self _checkValidAt: aTree.

"The members' terms of aTree with the part each belongs to: where, the aggregate's term, the group_by and order_by
 terms, and, with withSelect, each selected path (as ['attr', step...])."
PBSemanticQueryEngine >> _partTerms: aTree select: withSelect
  | terms aggregate |
  terms := OrderedCollection new.
  terms add: { self class wherePart. aTree at: 'where' ifAbsent: [nil] }.
  aggregate := aTree at: 'aggregate' ifAbsent: [nil].
  terms add: { self class aggregatePart. (aggregate notNil and: [aggregate size > 1]) ifTrue: [aggregate at: 2] ifFalse: [nil] }.
  ((aTree at: 'group_by' ifAbsent: [nil]) ifNil: [#()]) do: [:term | terms add: { self class groupPart. term }].
  ((aTree at: 'order_by' ifAbsent: [nil]) ifNil: [#()]) do: [:item |
    (self class _isAggregateMarker: (item at: 1)) ifFalse: [terms add: { self class orderPart. item at: 1 }]].
  withSelect ifTrue: [
    ((aTree at: 'select' ifAbsent: [nil]) ifNil: [#()]) do: [:name |
      terms add: { 'the selected path ' , (PBStatements repr: name). { 'attr' } , (name subStrings: '.') asArray }]].
  ^ terms.

"Whether anOrderTerm is the order_by term 'aggregate' (a group's aggregate), a String of those characters."
PBSemanticQueryEngine class >> _isAggregateMarker: anOrderTerm
  ^ (self _isText: anOrderTerm) and: [anOrderTerm = 'aggregate'].

PBSemanticQueryEngine >> _checkDeclared: anOrigin ofType: anOfType tree: aTree
  | base |
  (anOrigin first = 'via' and: [((anOrigin at: 2) asArray at: 1) = 'cell']) ifTrue: [
    | start |
    start := (self class prefixOf: ((anOrigin at: 2) asArray at: 2)).
    (schema has: start) ifTrue: [
      self _checkPath: self class fromPart steps: (anOrigin copyFrom: 3 to: anOrigin size) base: start]].
  base := anOfType notNil ifTrue: [anOfType] ifFalse: [(self _staticTypes: anOrigin) last].
  base isNil ifTrue: [^ self].
  (self _partTerms: aTree select: true) do: [:pair |
    | stack |
    stack := (pair at: 2) isNil ifTrue: [OrderedCollection new] ifFalse: [OrderedCollection with: (pair at: 2)].
    [stack isEmpty] whileFalse: [
      | node |
      node := PBSchema _plainNode: stack removeLast.
      ((self class _isList: node) and: [node notEmpty and: [self class _isText: node first]]) ifTrue: [
        node first = 'attr'
          ifTrue: [self _checkPath: (pair at: 1) steps: node allButFirst base: base]
          ifFalse: [(self class checkedOperators includes: node first) ifTrue: [stack addAll: node allButFirst]]]]].

PBSemanticQueryEngine >> _checkPath: aPart steps: aSteps base: aBase
  | base |
  base := aBase.
  aSteps doWithIndex: [:step :index |
    | found targets |
    ((self class _isText: step) not or: [step beginsWith: '@']) ifTrue: [^ self].
    found := OrderedCollection new.
    (self _sortedSubtypes: base) do: [:t |
      | e |
      e := schema lookup: t name: step.
      e isNil ifFalse: [found add: { t. e }]].
    found isEmpty ifTrue: [
      | text subject |
      text := aPart , ': the type ' , (PBStatements repr: base) , ' declares no attribute or role '
        , (PBStatements repr: step).
      "D101 (session.py _explaining_qualified): a name only a stored qualified defined concept defines is refused
       with the reason no query computes it."
      subject := session qualifiedSubject: { base. step }.
      subject isNil ifFalse: [
        text := text , '; it is defined only by the defined concept ' , (PBStatements repr: subject)
          , ' stated under qualifiers, which no query computes: queries read the model without qualifiers (retract '
          , 'it and state it again without qualifiers).'].
      ^ PBValidationError new markPlain; signal: text].
    targets := Set new.
    found do: [:pair | ((pair at: 2) includesKey: 'target') ifTrue: [targets add: ((pair at: 2) at: 'target')]].
    (targets size ~= 1 or: [targets size ~= found size]) ifTrue: [^ self].
    (aPart ~= self class fromPart and: [index < aSteps size
        and: [(found allSatisfy: [:pair | PBEntityReader isSingleEnd: (pair at: 2)]) not]]) ifTrue: [
      | owner |
      owner := (schema lookup: base name: step) notNil ifTrue: [base] ifFalse: [found first first].
      ^ PBValidationError new markPlain; signal: aPart , ': ' , (self class manyStepRefusal: owner step: step)].
    base := targets anyOne].

"=== valid time (_periods :2328, period_types :2349, _check_valid_at :2372) =========================="

PBSemanticQueryEngine >> _validity: aTypeName
  | entity period |
  entity := schema _entity: aTypeName.
  entity isNil ifTrue: [^ nil].
  period := entity at: 'validity' ifAbsent: [nil].
  ^ (PBLineage _isPeriod: period) ifTrue: [period] ifFalse: [nil].

"The PBPeriods the query aTree reads: every type with a period, the tree's valid_at (nil when it has none), and the
 maintained aggregates over members with a period; nil when no type has a period."
PBSemanticQueryEngine >> _periods: aTree
  | periods recomputed |
  periods := Dictionary new.
  schema entities keysAndValuesDo: [:name :entity |
    | period |
    period := entity at: 'validity' ifAbsent: [nil].
    (PBLineage _isPeriod: period) ifTrue: [periods at: name put: period]].
  periods isEmpty ifTrue: [^ nil].
  recomputed := Set new.
  schema entities keysAndValuesDo: [:name :entity |
    (entity at: 'attributes' ifAbsent: [#()]) do: [:element |
      (element at: 'kind' ifAbsent: [nil]) = 'computed_stored' ifTrue: [
        | over target |
        over := schema element: name name: (((element at: 'expression') at: 'ast') asArray at: 2).
        target := over isNil ifTrue: [nil] ifFalse: [over at: 'target' ifAbsent: [nil]].
        (target notNil and: [(self _subtypes: target) anySatisfy: [:t | periods includesKey: t]]) ifTrue: [
          recomputed add: { name. element at: 'name' }]]]].
  ^ PBPeriods instant: (aTree at: 'valid_at' ifAbsent: [nil]) periods: periods recomputed: recomputed.

"The types with a period whose records aTree reads, as the catalog tells before anything is read, in name order."
PBSemanticQueryEngine >> periodTypes: aTree
  | found add static base |
  found := Set new.
  add := [:aTypeName |
    ((self class _isText: aTypeName) and: [schema has: aTypeName]) ifTrue: [
      (self _subtypes: aTypeName) do: [:t | (self _validity: t) notNil ifTrue: [found add: t]]]].
  static := self _staticTypes: (aTree at: 'from').
  base := (aTree at: 'of_type' ifAbsent: [nil]) ifNil: [static last].
  add value: base.
  static first do: [:pair |
    | element |
    element := schema element: pair first name: pair last.
    add value: (element isNil ifTrue: [nil] ifFalse: [element at: 'target' ifAbsent: [nil]])].
  ((base notNil and: [schema has: base]) ifTrue: [self _sortedSubtypes: base] ifFalse: [#()]) do: [:member |
    (self _partTerms: aTree select: true) do: [:pair |
      (pair at: 2) isNil ifFalse: [
        (PBQueryReads on: schema entities) walk: (pair at: 2) on: member do: [:typeName :element |
          add value: typeName.
          element isNil ifFalse: [add value: (element at: 'target' ifAbsent: [nil])]]]]].
  ^ (found asArray asSortedCollection: [:a :b | a <= b]) asArray.

PBSemanticQueryEngine >> _checkValidAt: aTree
  | base |
  (aTree includesKey: 'valid_at') ifTrue: [
    | instant |
    instant := aTree at: 'valid_at'.
    (self periodTypes: aTree) do: [:typeName |
      | kind |
      kind := (self _validity: typeName) at: 'kind'.
      (PBExpressionEvaluator instant: instant ofKind: kind) ifFalse: [
        ^ PBValidationError new markPlain; signal: 'A query''s ''valid_at'' is the instant it reads the world at, and the period of '
          , (PBStatements repr: typeName) , ' is of ' , kind , 's: give ''valid_at'' as a ' , kind , ', not '
          , (PBExpressionEvaluator describeOperand: instant)
          , ' (a query that gives none reads at its session''s)']]].
  base := (aTree at: 'of_type' ifAbsent: [nil]) ifNil: [(self _staticTypes: (aTree at: 'from')) last].
  ((self _partTerms: aTree select: false) reject: [:pair | (pair at: 2) isNil]) do: [:pair |
    | found |
    found := schema periodRefusal: (pair at: 2) type: base.
    found isNil ifFalse: [^ PBValidationError new markPlain; signal: (pair at: 1) , ': ' , found]].

"=== running a query (query :2299, _query :2397) ===================================================="

PBSemanticQueryEngine >> query: aTree members: withMembers
  ^ self query: aTree members: withMembers selection: nil policy: nil.

"The same, for the agent interface (plan Task 18): aSelectionOrNil (rc6's selection) answers, for a member's type
 name, the paths its row evaluates, the only ones evaluated; aPolicyOrNil (a PBAgentPolicy, the agent's withholding)
 runs the query under the agent-query rules (R283) with a PBAgentQueryReader that checks every member reached
 against the type the policy assumed there (rc6's checking_reached), a comparison across kinds refused also between
 adjacent ordered values and over every element of an indexed end the planner answers."
PBSemanticQueryEngine >> query: aTree members: withMembers selection: aSelectionOrNil policy: aPolicyOrNil
  | version origin where select ofType periods queryReader found members explain memberType used scanned
    orderBy limit rows answer types caveats aggregate groupBy since |
  self class check: aTree.
  version := session version.
  ((aTree includesKey: 'as_of') and: [(aTree at: 'as_of') ~= (version at: 'ref')]) ifTrue: [
    ^ PBUserError signal: self class asOfRefusal].
  self checkDeclared: aTree.
  "Resolved before anything is read: a 'since' that names no earlier version of this one is refused first."
  since := (aTree includesKey: 'since') ifTrue: [session _sinceVersion: (aTree at: 'since')] ifFalse: [nil].
  origin := aTree at: 'from'.
  where := aTree at: 'where' ifAbsent: [nil].
  select := aTree at: 'select' ifAbsent: [nil].
  ofType := aTree at: 'of_type' ifAbsent: [nil].
  periods := self _periods: aTree.
  queryReader := aPolicyOrNil isNil
    ifTrue: [
      PBQueryReader basicNew
        _setCells: nil defaults: nil element: nil fallback: nil agentRules: false;
        _setEntityReader: entityReader schema: schema;
        _setPeriods: periods]
    ifFalse: [
      PBAgentQueryReader basicNew
        _setCells: nil defaults: nil element: nil fallback: nil agentRules: true;
        _setEntityReader: entityReader schema: schema;
        _setPeriods: periods;
        _setPolicy: aPolicyOrNil].
  found := self _members: origin where: where reader: queryReader.
  members := found at: 1.
  explain := found at: 2.
  memberType := found at: 3.
  used := found at: 4.
  ofType isNil ifFalse: [
    | allowed |
    allowed := self _subtypes: ofType.
    members := members select: [:pair | allowed includes: (PBMigrations typeNameOf: pair last)].
    memberType := ofType].
  scanned := members.
  orderBy := aTree at: 'order_by' ifAbsent: [nil].
  limit := aTree at: 'limit' ifAbsent: [nil].
  aggregate := aTree at: 'aggregate' ifAbsent: [nil].
  groupBy := aTree at: 'group_by' ifAbsent: [nil].
  groupBy notNil
    ifTrue: [
      rows := self _grouped: members by: groupBy aggregate: aggregate reader: queryReader.
      aggregate size > 1 ifTrue: [
        rows := rows collect: [:row |
          (row includesKey: aggregate first) ifTrue: [
            row at: aggregate first
              put: (self _inTermKind: (row at: aggregate first) type: memberType term: (aggregate at: 2))].
          row]].
      orderBy isNil ifFalse: [
        rows := self _ordered: rows keys: [:row | self class _rowKeys: row orderBy: orderBy groupBy: groupBy]
          by: orderBy part: self class orderPart reader: queryReader].
      limit isNil ifFalse: [rows := rows copyFrom: 1 to: (limit min: rows size)].
      rows := rows collect: [:row |
        row at: 'group' put: ((row at: 'group') collect: [:value | value == PBMissing default ifTrue: [nil] ifFalse: [value]]).
        row]]
    ifFalse: [aggregate notNil
      ifTrue: [
        | value row |
        value := aggregate first = 'count'
          ifTrue: [members size]
          ifFalse: [self _inTermKind: (self class _tagged: self class aggregatePart do: [
                self _aggregated: aggregate first over: members term: (aggregate at: 2) reader: queryReader])
            type: memberType term: (aggregate at: 2)].
        row := PBItemMap new.
        value == PBMissing default ifFalse: [row at: aggregate first put: value].
        rows := { row }]
      ifFalse: [
        orderBy isNil ifFalse: [members := self _ordered: members by: orderBy reader: queryReader].
        limit isNil ifFalse: [members := members copyFrom: 1 to: (limit min: members size)].
        rows := select isNil
          ifTrue: [members collect: [:pair | self _rowVersion: pair first member: pair last]]
          ifFalse: [members collect: [:pair |
            self _selected: pair last paths: (aSelectionOrNil isNil
                ifTrue: [select]
                ifFalse: [aSelectionOrNil value: (PBMigrations typeNameOf: pair last)])
              reader: queryReader]]]].
  types := memberType notNil
    ifTrue: [{ memberType }]
    ifFalse: [((scanned collect: [:pair | (PBMigrations typeNameOf: pair last) ifNil: [pair last class name asString]])
      asSet asArray asSortedCollection: [:a :b | a <= b]) asArray].
  answer := PBItemMap new.
  answer at: 'rows' put: rows asArray; at: 'explain' put: explain; at: 'version' put: version;
    at: 'query' put: (self class _copyTree: aTree);
    at: 'terms' put: (self _terms: used types: types reads: (self _reads: aTree)).
  caveats := OrderedCollection new.
  caveats addAll: (session _ruleCaveats: aTree types: types model: schema model).
  (periods notNil and: [periods instant isNil]) ifTrue: [
    | named |
    named := (self periodTypes: aTree) asSet.
    named addAll: periods seen.
    (named asArray asSortedCollection: [:a :b | a <= b]) do: [:typeName |
      | caveat |
      caveat := PBItemMap new.
      caveat at: 'kind' put: 'valid_time_unrestricted'; at: 'type_name' put: typeName.
      caveats add: caveat]].
  since isNil ifFalse: [caveats addAll: (session _definitionCaveats: aTree types: types model: schema model since: since)].
  caveats addAll: (self class skippedCaveats: aTree counts: queryReader skipped).
  caveats isEmpty ifFalse: [answer at: 'caveats' put: caveats asArray].
  (withMembers == true and: [aggregate isNil]) ifTrue: [
    answer at: 'members' put: (members collect: [:pair | self _rowVersion: pair first member: pair last]) asArray].
  ^ answer.

"A deep copy of a query tree: its maps and lists copied, its leaves as they are (rc6's copy.deepcopy)."
PBSemanticQueryEngine class >> _copyTree: aValue
  (self _isMap: aValue) ifTrue: [
    | out |
    out := PBItemMap new.
    aValue keysAndValuesDo: [:key :value | out at: key put: (self _copyTree: value)].
    ^ out].
  (self _isList: aValue) ifTrue: [^ aValue asArray collect: [:each | self _copyTree: each]].
  ^ aValue.

"The terms the query reads, for its terms list: where, the aggregate's term, group_by, order_by and the selected
 paths."
PBSemanticQueryEngine >> _reads: aTree
  | reads aggregate |
  reads := OrderedCollection new.
  (aTree at: 'where' ifAbsent: [nil]) isNil ifFalse: [reads add: (aTree at: 'where')].
  aggregate := aTree at: 'aggregate' ifAbsent: [nil].
  (aggregate notNil and: [aggregate size > 1]) ifTrue: [reads add: (aggregate at: 2)].
  ((aTree at: 'group_by' ifAbsent: [nil]) ifNil: [#()]) do: [:term | reads add: term].
  ((aTree at: 'order_by' ifAbsent: [nil]) ifNil: [#()]) do: [:item |
    (self class _isAggregateMarker: (item at: 1)) ifFalse: [reads add: (item at: 1)]].
  ((aTree at: 'select' ifAbsent: [nil]) ifNil: [#()]) do: [:name | reads add: { 'attr' } , (name subStrings: '.') asArray].
  ^ reads.

"=== the members (_members :2606, _traverse :2526, _extent :2547, _reached :2569) ===================="

"{ the members as { stored value. record } pairs. explain. the members' type. the roles crossed }."
PBSemanticQueryEngine >> _members: anOrigin where: aWhere reader: aReader
  | conjuncts static source pairs kept explain |
  conjuncts := aWhere isNil
    ifTrue: [#()]
    ifFalse: [((PBSchema _plainNode: aWhere) at: 1) = 'and'
      ifTrue: [(PBSchema _plainNode: aWhere) allButFirst]
      ifFalse: [{ aWhere }]].
  static := self _staticTypes: anOrigin.
  source := PBItemMap new.
  source at: 'from' put: (self class _copyTree: anOrigin).
  anOrigin first = 'via'
    ifTrue: [
      | elements last |
      elements := self class _tagged: self class fromPart do: [
        self _traverse: (anOrigin at: 2) asArray roles: (anOrigin copyFrom: 3 to: anOrigin size - 1)
          reader: aReader].
      last := anOrigin last.
      (elements size = 1 and: [PBExpressionEvaluator _isAtom: elements first last]) ifTrue: [
        | record collection ownerType element |
        record := elements first last.
        collection := PBExpressionEvaluator storedStep: record name: last.
        ownerType := PBMigrations typeNameOf: record.
        element := (schema has: ownerType) ifTrue: [schema element: ownerType name: last] ifFalse: [nil].
        (element notNil and: [(element includesKey: 'target') and: [(PBEntityReader isSingleEnd: element) not]])
          ifTrue: [
            | info found |
            info := PBQueryEnd schema: schema owner: ownerType end: last element: element.
            found := self _indexed: ((PBEntityReader _isUnset: collection) ifTrue: [nil] ifFalse: [collection])
              info: info conjuncts: conjuncts source: source holder: record step: last reader: aReader.
            ^ { found first. found last. static last ifNil: [info memberType]. static first }]].
      pairs := self class _tagged: self class fromPart do: [
        self _traverse: (anOrigin at: 2) asArray roles: (anOrigin copyFrom: 3 to: anOrigin size) reader: aReader]]
    ifFalse: [
      pairs := self class _tagged: self class fromPart do: [
        anOrigin first = 'extent'
          ifTrue: [self _extent: (anOrigin at: 2) reader: aReader]
          ifFalse: [self _traverse: anOrigin roles: #() reader: aReader]]].
  kept := self class _tagged: self class wherePart do: [
    self _satisfying: (pairs select: [:pair | PBExpressionEvaluator _isAtom: pair last]) conjuncts: conjuncts
      reader: aReader].
  explain := source copy.
  explain at: 'plan' put: nil; at: 'indexed' put: #(); at: 'residual' put: (self class _copyTree: conjuncts).
  ^ { kept. explain. static last. static first }.

"{ the roles a via from a cell crosses, as { owner type. role } pairs. its members' type, or nil }."
PBSemanticQueryEngine >> _staticTypes: anOrigin
  | typeName used |
  anOrigin first = 'extent' ifTrue: [^ { #(). anOrigin at: 2 }].
  (anOrigin first = 'via' and: [((anOrigin at: 2) asArray at: 1) = 'cell']) ifFalse: [^ { #(). nil }].
  typeName := self class prefixOf: ((anOrigin at: 2) asArray at: 2).
  used := OrderedCollection new.
  (anOrigin copyFrom: 3 to: anOrigin size) do: [:role |
    | element |
    element := schema element: typeName name: role.
    (element isNil or: [(element includesKey: 'target') not]) ifTrue: [^ { used asArray. nil }].
    used add: { typeName. role }.
    typeName := element at: 'target'].
  ^ { used asArray. typeName }.

"The members { stored value. record } reached from anOrigin (a cell or a root origin, or a bare root) through
 aRoles, as a via reaches them."
PBSemanticQueryEngine >> _traverse: anOrigin roles: aRoles reader: aReader
  | current |
  anOrigin first = 'cell'
    ifTrue: [
      | found |
      found := aReader cell: (anOrigin at: 2).
      current := found isNil ifTrue: [#()] ifFalse: [{ { PBMutableObject name: (anOrigin at: 2). found } }].
      found isNil ifFalse: [aReader reached: nil step: (anOrigin at: 2) member: found]]
    ifFalse: [
      current := self _reached: (aReader members: (aReader root: (anOrigin at: 2))) holder: nil step: nil
        into: OrderedCollection new seen: Dictionary new reader: aReader].
  aRoles do: [:role |
    | out seen |
    out := OrderedCollection new.
    seen := Dictionary new.
    current do: [:pair |
      | name |
      name := schema currentName: (PBMigrations typeNameOf: pair last) name: role.
      self _reached: ((aReader members: (PBExpressionEvaluator storedStep: pair last name: name))
          collect: [:raw | PBExpressionEvaluator unwrapEntry: raw])
        holder: pair last step: role into: out seen: seen reader: aReader].
    current := out].
  ^ current asArray.

PBSemanticQueryEngine >> _reached: aRaws holder: aHolder step: aStep into: anOut seen: aSeen reader: aReader
  aRaws do: [:raw |
    | key followed |
    key := PBExpressionEvaluator _identity: raw.
    (aSeen includesKey: key)
      ifTrue: [followed := aSeen at: key]
      ifFalse: [
        followed := aHolder isNil
          ifTrue: [aReader follow: raw]
          ifFalse: [aReader followRole: aHolder step: aStep value: raw].
        aSeen at: key put: followed.
        (followed ~~ PBMissing default and: [aReader inPeriod: followed]) ifTrue: [anOut addLast: { raw. followed }]].
    (aHolder notNil and: [followed ~~ PBMissing default]) ifTrue: [
      aReader reached: aHolder step: aStep member: followed]].
  ^ anOut.

"The members { handle. record } of the extent of aTypeName: every current entity of the type or a subtype, in cell
 name order, found by the type family's cell prefixes (a record lives in a cell named for its own type or any
 supertype of it, D78's family), each read through the reader, which converts it."
PBSemanticQueryEngine >> _extent: aTypeName reader: aReader
  | kinds prefixes out |
  kinds := (self _subtypes: aTypeName) copy.
  kinds add: aTypeName.
  prefixes := Set new.
  kinds do: [:kind | prefixes addAll: (PBComposition linearizationOf: kind in: schema model)].
  out := OrderedCollection new.
  session snapshot mutableNames do: [:name |
    (prefixes includes: (self class familyPrefixOf: name)) ifTrue: [
      | record |
      record := aReader cell: name.
      (record notNil and: [kinds includes: (PBMigrations typeNameOf: record)]) ifTrue: [
        aReader reached: nil step: name member: record.
        (aReader inPeriod: record) ifTrue: [out addLast: { PBMutableObject name: name. record }]]]].
  ^ out asArray.

PBSemanticQueryEngine >> _satisfying: aPairs conjuncts: aConjuncts reader: aReader
  ^ (aPairs select: [:pair |
    aConjuncts allSatisfy: [:conjunct |
      PBExpressionEvaluator _truth: 'where'
        value: (PBExpressionEvaluator evaluate: conjunct element: pair last reader: aReader)
        what: 'a conjunct of the where']]) asArray.

"=== planning over a stored end (_indexed :2646) ===================================================="

"{ the members of aCollection (nil: the end holds nothing) that satisfy aConjuncts. explain }: what the planner
 answers exactly goes to PBQuery over the collection, its indexes consulted; the rest is a residual."
PBSemanticQueryEngine >> _indexed: aCollection info: anInfo conjuncts: aConjuncts source: aSource reader: aReader
  ^ self _indexed: aCollection info: anInfo conjuncts: aConjuncts source: aSource holder: nil step: nil reader: aReader.

"The same, aHolder the record whose attribute aStep holds aCollection. Under the agent's reader (plan Task 18, rc6's
 checking() and _planned_comparisons): every member of the end is reported as reached through aStep before the plan
 runs, not only those the plan keeps, and a planned comparison across kinds is refused on every element of the end,
 by the stored value the planner reads (the planner answers it without the evaluator)."
PBSemanticQueryEngine >> _indexed: aCollection info: anInfo conjuncts: aConjuncts source: aSource holder: aHolder step: aStep reader: aReader
  | allowed planned candidates indexed residual explain query listed reached kinds |
  allowed := anInfo entries
    ifTrue: [((schema plannable: anInfo keyTarget) includes: anInfo keyAttribute) ifTrue: [#('key')] ifFalse: [nil]]
    ifFalse: [anInfo records ifTrue: [schema plannable: anInfo memberType] ifFalse: [nil]].
  planned := OrderedCollection new.
  candidates := OrderedCollection new.
  indexed := OrderedCollection new.
  residual := OrderedCollection new.
  aConjuncts do: [:conjunct |
    | candidate term |
    candidate := anInfo entries
      ifTrue: [self class _rewrite: conjunct role: anInfo keyRole attribute: anInfo keyAttribute]
      ifFalse: [conjunct].
    term := (allowed notNil and: [self class _readsOnly: candidate names: allowed])
      ifTrue: [PBExpressionEvaluator toPlanner: candidate]
      ifFalse: [nil].
    term isNil
      ifTrue: [residual add: conjunct]
      ifFalse: [planned add: term. candidates add: candidate. indexed add: conjunct]].
  explain := aSource copy.
  aCollection isNil ifTrue: [
    explain at: 'plan' put: nil; at: 'indexed' put: (self class _copyTree: indexed asArray);
      at: 'residual' put: (self class _copyTree: residual asArray).
    ^ { #(). explain }].
  kinds := aReader agentRules ifTrue: [self class _plannedComparisons: candidates] ifFalse: [#()].
  ((aHolder notNil and: [aReader checksReached]) or: [kinds notEmpty]) ifTrue: [
    | elements |
    elements := aCollection elements asArray.
    (aHolder notNil and: [aReader checksReached]) ifTrue: [
      self class _tagged: self class fromPart do: [
        self _reached: (elements collect: [:element |
            anInfo entries ifTrue: [PBExpressionEvaluator unwrapEntry: element] ifFalse: [element]])
          holder: aHolder step: aStep into: OrderedCollection new seen: Dictionary new reader: aReader]].
    kinds notEmpty ifTrue: [
      self class _tagged: self class wherePart do: [self class _checkPlanned: elements kinds: kinds reader: aReader]]].
  query := PBQuery from: aCollection.
  planned isEmpty ifFalse: [
    query := query where: (planned size = 1 ifTrue: [planned first] ifFalse: [PBAnd withAll: planned asArray])].
  explain at: 'plan' put: query explain; at: 'indexed' put: (self class _copyTree: indexed asArray);
    at: 'residual' put: (self class _copyTree: residual asArray).
  listed := self class _tagged: (planned isEmpty ifTrue: [self class fromPart] ifFalse: [self class wherePart])
    do: [query asArray].
  reached := self class _tagged: self class fromPart do: [
    self _reached: (listed collect: [:element |
        anInfo entries ifTrue: [PBExpressionEvaluator unwrapEntry: element] ifFalse: [element]])
      holder: nil step: nil into: OrderedCollection new seen: Dictionary new reader: aReader].
  ^ { self class _tagged: self class wherePart do: [
      self _satisfying: reached asArray conjuncts: residual asArray reader: aReader].
    explain }.

"The comparisons of the planned conjuncts aCandidates (a one-step attr against a const) whose constant is present
 and orderable, in the order they appear, under and, or and not alike, as { operator. name. constant. attr on the
 left. the constant's rank } (rc6's _planned_comparisons)."
PBSemanticQueryEngine class >> _plannedComparisons: aCandidates
  | found stack |
  found := OrderedCollection new.
  stack := aCandidates asArray reverse asOrderedCollection.
  [stack isEmpty] whileFalse: [
    | node |
    node := PBSchema _plainNode: stack removeLast.
    ((self _isList: node) and: [node notEmpty and: [self _isText: node first]]) ifTrue: [
      (#('==' '!=' '<' '<=' '>' '>=') includes: node first)
        ifTrue: [
          | left right attrLeft name value |
          left := PBSchema _plainNode: (node at: 2).
          right := PBSchema _plainNode: (node at: 3).
          attrLeft := left first = 'attr' and: [right first = 'const'].
          (attrLeft or: [right first = 'attr' and: [left first = 'const']]) ifTrue: [
            name := attrLeft ifTrue: [left at: 2] ifFalse: [right at: 2].
            value := PBCodec canonical: (attrLeft ifTrue: [right at: 2] ifFalse: [left at: 2]).
            (value ~~ PBMissing default and: [value notNil and: [PBKeys isOrderable: value]]) ifTrue: [
              found add: { node first. name. value. attrLeft. (PBKeys orderKey: value) rank }]]]
        ifFalse: [node first = 'const' ifFalse: [stack addAll: node allButFirst reverse]]]].
  ^ found asArray.

"Refuse a planned comparison across kinds on any of anElements, each read as the planner reads it: its stored
 value, MISSING when absent (rc6's _check_planned_kinds); the first mismatching comparison in aKinds' order is the
 one the refusal names."
PBSemanticQueryEngine class >> _checkPlanned: anElements kinds: aKinds reader: aReader
  anElements do: [:element |
    | ranks |
    ranks := Dictionary new.
    aKinds do: [:kind |
      | entry |
      entry := ranks at: (kind at: 2) ifAbsent: [
        | stored |
        stored := PBExpressionEvaluator storedStep: element name: (kind at: 2).
        ranks at: (kind at: 2) put: { stored.
          (stored ~~ PBMissing default and: [stored notNil and: [PBKeys isOrderable: stored]])
            ifTrue: [(PBKeys orderKey: stored) rank]
            ifFalse: [nil] }].
      ((entry at: 2) notNil and: [(entry at: 2) ~= (kind at: 5)]) ifTrue: [
        (kind at: 4)
          ifTrue: [PBExpressionEvaluator _checkKinds: (kind at: 1) left: (entry at: 1) right: (kind at: 3) reader: aReader]
          ifFalse: [PBExpressionEvaluator _checkKinds: (kind at: 1) left: (kind at: 3) right: (entry at: 1) reader: aReader]]]].

"aNode with every ['attr', aRole, anAttribute] as ['attr', 'key'] (_rewrite)."
PBSemanticQueryEngine class >> _rewrite: aNode role: aRole attribute: anAttribute
  | node |
  node := PBSchema _plainNode: aNode.
  ((self _isList: node) and: [node notEmpty and: [self _isText: node first]]) ifFalse: [^ aNode].
  node first = 'attr' ifTrue: [^ node allButFirst = { aRole. anAttribute } ifTrue: [#('attr' 'key')] ifFalse: [aNode]].
  node first = 'const' ifTrue: [^ aNode].
  ^ { node first } , (node allButFirst collect: [:child | self _rewrite: child role: aRole attribute: anAttribute]).

"Whether every attr of aNode is one step naming one of aNames (_reads_only)."
PBSemanticQueryEngine class >> _readsOnly: aNode names: aNames
  | stack |
  stack := OrderedCollection with: aNode.
  [stack isEmpty] whileFalse: [
    | item |
    item := PBSchema _plainNode: stack removeLast.
    ((self _isList: item) and: [item notEmpty and: [self _isText: item first]]) ifTrue: [
      item first = 'attr'
        ifTrue: [(item size = 2 and: [aNames includes: (item at: 2)]) ifFalse: [^ false]]
        ifFalse: [item first = 'const' ifFalse: [stack addAll: item allButFirst]]]].
  ^ true.

"=== order, select, rows ============================================================================"

"aPairs sorted by anOrderBy ([term, 'asc' | 'desc'] items), each item in turn from the last, stably, as rc6's
 _ordered: UNKNOWN, NO_VALUE and MISSING sort last in either direction, in that order; a value no order ranks is
 refused."
PBSemanticQueryEngine >> _ordered: aPairs by: anOrderBy reader: aReader
  ^ self _ordered: aPairs
    keys: [:pair | anOrderBy collect: [:item |
      self class _tagged: self class orderPart do: [
        PBExpressionEvaluator evaluate: (item at: 1) element: pair last reader: aReader]]]
    by: anOrderBy part: self class orderPart reader: aReader.

"anItems sorted by anOrderBy as _ordered:by:reader: sorts members, aKeysBlock answering an item's values, one per
 item of anOrderBy (rc6's _ordered over keys_of: a member's evaluated terms, or a grouped row's keys)."
PBSemanticQueryEngine >> _ordered: anItems keys: aKeysBlock by: anOrderBy
  ^ self _ordered: anItems keys: aKeysBlock by: anOrderBy part: self class orderPart reader: nil.

"The same, a refusal marked with aPart; under aReader's agent rules (rc6's check_kinds over the sorted values), two
 adjacent present values of different kinds are refused as a comparison of them is."
PBSemanticQueryEngine >> _ordered: anItems keys: aKeysBlock by: anOrderBy part: aPart reader: aReaderOrNil
  | keyed |
  keyed := anItems collect: [:item | { item. aKeysBlock value: item }].
  anOrderBy size to: 1 by: -1 do: [:index |
    | descending |
    keyed do: [:entry |
      self class _tagged: aPart do: [self class _checkedOrder: 'order_by' value: ((entry at: 2) at: index)]].
    descending := ((anOrderBy at: index) at: 2) = 'desc'.
    keyed := self class _stableSort: keyed by: [:a :b |
      | order |
      order := self class _compareSortKey: (self class _sortKey: ((a at: 2) at: index) descending: descending)
        with: (self class _sortKey: ((b at: 2) at: index) descending: descending).
      descending ifTrue: [order >= 0] ifFalse: [order <= 0]].
    (aReaderOrNil notNil and: [aReaderOrNil agentRules]) ifTrue: [
      | present last |
      last := { PBUnknown default. PBNoValue default. PBMissing default }.
      present := (keyed collect: [:entry | (entry at: 2) at: index])
        reject: [:value | last anySatisfy: [:each | each == value]].
      1 to: present size - 1 do: [:i |
        self class _tagged: aPart do: [
          PBExpressionEvaluator _checkKinds: 'order_by' left: (present at: i) right: (present at: i + 1)
            reader: aReaderOrNil]]]].
  ^ keyed collect: [:entry | entry at: 1].

"rc6's _checked_order: a group_by or order_by value no order ranks (a list, a map, NaN) is refused; MISSING ranks."
PBSemanticQueryEngine class >> _checkedOrder: aClause value: aValue
  (aValue == PBMissing default or: [PBKeys isOrderable: aValue]) ifTrue: [^ self].
  ^ PBExpressionEvaluator _operandError: 'The query''s ' , (PBStatements repr: aClause)
    , ' needs values that have an order, not ' , (PBExpressionEvaluator describeOperand: aValue) value: aValue.

"rc6's _sort_key: { group. key }, the group an Integer, the key an Integer for UNKNOWN, NO_VALUE and MISSING (last,
 in that order, in either direction once the sort is reversed for a descending item), an order key otherwise."
PBSemanticQueryEngine class >> _sortKey: aValue descending: isDescending
  | last |
  last := { PBUnknown default. PBNoValue default. PBMissing default }.
  1 to: last size do: [:i |
    aValue == (last at: i) ifTrue: [^ isDescending ifTrue: [{ 0. 1 - i }] ifFalse: [{ 1. i - 1 }]]].
  ^ { isDescending ifTrue: [1] ifFalse: [0]. PBKeys orderKey: aValue }.

PBSemanticQueryEngine class >> _compareSortKey: a with: b
  | ka kb |
  (a at: 1) = (b at: 1) ifFalse: [^ (a at: 1) < (b at: 1) ifTrue: [-1] ifFalse: [1]].
  ka := a at: 2.
  kb := b at: 2.
  ka isInteger ifTrue: [^ ka = kb ifTrue: [0] ifFalse: [ka < kb ifTrue: [-1] ifFalse: [1]]].
  ^ ka compareWith: kb.

"A stable merge sort of aSequence: aBlock value: a value: b answers whether a may come before b; of two that both
 may, the earlier one stays first (Python's list.sort, reverse included, keeps ties in their order)."
PBSemanticQueryEngine class >> _stableSort: aSequence by: aBlock
  | items middle left right out i j |
  items := aSequence asArray.
  items size <= 1 ifTrue: [^ items].
  middle := items size // 2.
  left := self _stableSort: (items copyFrom: 1 to: middle) by: aBlock.
  right := self _stableSort: (items copyFrom: middle + 1 to: items size) by: aBlock.
  out := OrderedCollection new: items size.
  i := 1. j := 1.
  [i <= left size and: [j <= right size]] whileTrue: [
    (aBlock value: (left at: i) value: (right at: j))
      ifTrue: [out addLast: (left at: i). i := i + 1]
      ifFalse: [out addLast: (right at: j). j := j + 1]].
  [i <= left size] whileTrue: [out addLast: (left at: i). i := i + 1].
  [j <= right size] whileTrue: [out addLast: (right at: j). j := j + 1].
  ^ out asArray.

"The row of aMember: each selected path that reads something, in select order, a computed value in its expression's
 kind (_selected, _path, _computed_in_kind)."
PBSemanticQueryEngine >> _selected: aMember paths: aSelect reader: aReader
  | row typeName |
  row := PBItemMap new.
  typeName := PBMigrations typeNameOf: aMember.
  aSelect do: [:name |
    | steps value |
    steps := (name subStrings: '.') asArray.
    value := self class _tagged: 'the selected path ' , (PBStatements repr: name) do: [
      PBExpressionEvaluator evaluate: { 'attr' } , steps element: aMember reader: aReader].
    value == PBMissing default ifFalse: [
      row at: name put: (self _computedInKind: typeName steps: steps value: value)]].
  ^ row.

PBSemanticQueryEngine >> _computedInKind: aTypeName steps: aSteps value: aValue
  | typeName element |
  typeName := aTypeName.
  1 to: aSteps size - 1 do: [:i |
    element := schema element: typeName name: (aSteps at: i).
    (element isNil or: [(element includesKey: 'target') not]) ifTrue: [^ aValue].
    typeName := element at: 'target'].
  element := schema element: typeName name: aSteps last.
  (element isNil or: [(element includesKey: 'expression') not]) ifTrue: [^ aValue].
  ^ PBKinds inKind: (schema computedKind: typeName name: aSteps last) value: aValue.

"The version a row reads (_row_version): its record, the handle its stored value designates (nil for a relationship
 atom without identity), bound when the stored value is a version-bound reference."
PBSemanticQueryEngine >> _rowVersion: aRaw member: aMember
  | handle bound |
  bound := PBExpressionEvaluator _isBoundReference: aRaw.
  handle := (aRaw isClassObject not and: [aRaw isKindOf: PBMutableObject])
    ifTrue: [aRaw]
    ifFalse: [bound ifTrue: [aRaw at: 'entity'] ifFalse: [nil]].
  ^ PBEntityVersion reader: entityReader record: aMember entity: handle
    stored: ((handle isNil and: [PBExpressionEvaluator _isAtom: aRaw]) ifTrue: [aRaw] ifFalse: [nil]) bound: bound.

"=== aggregates and groups (_aggregated :2246, _grouped :2251, _row_keys :2276, _in_term_kind :2238) ====="

"The aggregate anOperator (sum, min, max or avg) of the term aTermNode over the members aPairs, folded as rc6
 folds a generator: each member's term is evaluated as the fold reaches it; PBMissing default where min, max or
 avg has no contributing term. The UNKNOWN terms skipped are counted under aTermNode by the reader."
PBSemanticQueryEngine >> _aggregated: anOperator over: aPairs term: aTermNode reader: aReader
  ^ PBExpressionEvaluator _fold: anOperator over: aPairs
    term: [:pair | { PBExpressionEvaluator evaluate: aTermNode element: pair last reader: aReader }]
    reader: aReader skipped: [:count | aReader noteSkipped: count term: aTermNode].

"The fold of anOperator over terms already evaluated (a group's), the UNKNOWN ones skipped counted under
 aTermNode (nil for count, which skips nothing)."
PBSemanticQueryEngine >> _folded: anOperator terms: aTerms node: aTermNode reader: aReader
  ^ PBExpressionEvaluator _fold: anOperator over: aTerms term: [:value | { value }]
    reader: aReader skipped: [:count | aReader noteSkipped: count term: aTermNode].

"The rows {group: values, op: value} of aPairs grouped by the terms aGroupBy, in the order the groups first appear
 (rc6's _grouped). A group value that is absent or nil is PBMissing default here (both form one group, given as
 nil once the rows are ordered and cut); a group none of whose terms contributes has no op key. Two values are in
 one group when their order keys are equal."
PBSemanticQueryEngine >> _grouped: aPairs by: aGroupBy aggregate: anAggregate reader: aReader
  | op node groups order |
  op := anAggregate first.
  node := anAggregate size > 1 ifTrue: [anAggregate at: 2] ifFalse: [nil].
  groups := Dictionary new.
  order := OrderedCollection new.
  aPairs do: [:pair |
    | values key entry |
    values := aGroupBy asArray collect: [:term |
      | value |
      value := self class _tagged: self class groupPart do: [
        PBExpressionEvaluator evaluate: term element: pair last reader: aReader].
      value isNil ifTrue: [PBMissing default] ifFalse: [value]].
    values do: [:value |
      self class _tagged: self class groupPart do: [self class _checkedOrder: 'group_by' value: value]].
    key := values collect: [:value | PBKeys orderKey: value].
    entry := groups at: key ifAbsent: [
      | made |
      made := { values. OrderedCollection new }.
      groups at: key put: made.
      order addLast: made.
      made].
    (entry at: 2) addLast: (node isNil
      ifTrue: [1]
      ifFalse: [self class _tagged: self class aggregatePart do: [
        PBExpressionEvaluator evaluate: node element: pair last reader: aReader]])].
  ^ (order collect: [:entry |
    | row result |
    row := PBItemMap new.
    row at: 'group' put: (entry at: 1).
    result := self class _tagged: self class aggregatePart do: [
      self _folded: op terms: (entry at: 2) node: node reader: aReader].
    result == PBMissing default ifFalse: [row at: op put: result].
    row]) asArray.

"The values the grouped row aRow is ordered by, one per item of anOrderBy (rc6's _row_keys): its aggregate for the
 item 'aggregate' (PBMissing default when the row has none), else the value of that group term."
PBSemanticQueryEngine class >> _rowKeys: aRow orderBy: anOrderBy groupBy: aGroupBy
  ^ anOrderBy collect: [:item |
    (self _isAggregateMarker: (item at: 1))
      ifTrue: [
        | key |
        key := aRow keys asArray detect: [:each | each ~= 'group'] ifNone: [nil].
        key isNil ifTrue: [PBMissing default] ifFalse: [aRow at: key]]
      ifFalse: [(aRow at: 'group') at: (aGroupBy asArray indexOf: (item at: 1))]].

"The aggregate aValue of the term aTermNode over members of aTypeName in the kind the catalog declares for the
 term (D89): a sum of a decimal term over no member, or over Integers, is a Decimal (rc6's _in_term_kind)."
PBSemanticQueryEngine >> _inTermKind: aValue type: aTypeName term: aTermNode
  (aTypeName isNil or: [aValue == PBMissing default]) ifTrue: [^ aValue].
  ^ PBKinds inKind: (schema termKind: aTermNode type: aTypeName) value: aValue.

"rc6's _skipped_caveats (D83): one caveat {kind: 'skipped_unknown', skipped: n, path} per aggregate term of aTree that
 skipped n > 0 UNKNOWN values, aCounts holding { term node. n } pairs by node identity (PBQueryReader skipped). The
 path is the term's slash path: '/aggregate/1' for the query's aggregate, '<path of the aggregate node>/2' for an
 aggregate inside a where, group_by or order_by term; in tree order (where, aggregate, group_by, order_by, each
 depth first). A node counted that is not in the tree (a catalog expression's) is not reported; a node object
 used twice in one tree is reported once, at its first place."
PBSemanticQueryEngine class >> skippedCaveats: aTree counts: aCounts
  | parts remaining found aggregate note |
  aCounts isEmpty ifTrue: [^ #()].
  parts := OrderedCollection new.
  parts add: { '/where'. aTree at: 'where' ifAbsent: [nil] }.
  aggregate := aTree at: 'aggregate' ifAbsent: [nil].
  (aggregate notNil and: [aggregate size > 1]) ifTrue: [parts add: { '/aggregate/1'. aggregate at: 2 }].
  ((aTree at: 'group_by' ifAbsent: [nil]) ifNil: [#()]) asArray doWithIndex: [:term :i |
    parts add: { '/group_by/' , (i - 1) printString. term }].
  ((aTree at: 'order_by' ifAbsent: [nil]) ifNil: [#()]) asArray doWithIndex: [:item :i |
    (self _isAggregateMarker: (item at: 1)) ifFalse: [parts add: { '/order_by/' , (i - 1) printString , '/0'. item at: 1 }]].
  remaining := aCounts asOrderedCollection.
  found := OrderedCollection new.
  note := [:aNode :aPath |
    | hit |
    hit := remaining detect: [:pair | pair first == aNode] ifNone: [nil].
    hit isNil ifFalse: [
      | caveat |
      remaining remove: hit.
      caveat := PBItemMap new.
      caveat at: 'kind' put: 'skipped_unknown'; at: 'skipped' put: hit last; at: 'path' put: aPath.
      found add: caveat]].
  parts do: [:part |
    | stack |
    (part at: 2) isNil ifFalse: [
      (part at: 1) = '/aggregate/1' ifTrue: [note value: (part at: 2) value: (part at: 1)].
      stack := OrderedCollection with: { part at: 2. part at: 1 }.
      [stack isEmpty] whileFalse: [
        | entry node here |
        entry := stack removeLast.
        node := entry at: 1.
        here := entry at: 2.
        ((self _isList: (PBSchema _plainNode: node)) and: [(PBSchema _plainNode: node) notEmpty
            and: [(self _isText: (PBSchema _plainNode: node) first) and: [(PBSchema _plainNode: node) first ~= 'const']]])
          ifTrue: [
            | items |
            items := PBSchema _plainNode: node.
            ((self aggregates includes: items first) and: [items first ~= 'count' and: [items size > 2]]) ifTrue: [
              note value: (items at: 3) value: here , '/2'].
            items size to: 2 by: -1 do: [:i | stack addLast: { items at: i. here , '/' , (i - 1) printString }]]]]].
  ^ found asArray.

"=== terms (_terms :2708) ==========================================================================="

"The catalog elements the query used, with their certification: the roles it crossed, then the attributes (and the
 roles of their paths) it read on its members, each once."
PBSemanticQueryEngine >> _terms: aUsed types: aTypes reads: aReads
  | out seen add paths |
  out := OrderedCollection new.
  seen := Set new.
  add := [:aTypeName :aName |
    | element |
    element := schema lookup: aTypeName name: aName.
    (element isNil or: [seen includes: { aTypeName. element at: 'name' }]) ifFalse: [
      | term |
      seen add: { aTypeName. element at: 'name' }.
      term := PBItemMap new.
      term at: 'type_name' put: aTypeName; at: 'name' put: (element at: 'name');
        at: 'kind' put: ((element includesKey: 'target') ifTrue: ['role'] ifFalse: [element at: 'kind' ifAbsent: ['field']]);
        at: 'certification' put: (element at: 'certification'
          ifAbsent: [(self _entity: aTypeName) at: 'certification' ifAbsent: [nil]]).
      out add: term].
    element].
  aUsed do: [:pair | add value: pair first value: pair last].
  paths := OrderedCollection new.
  aReads do: [:tree |
    | stack |
    stack := OrderedCollection with: tree.
    [stack isEmpty] whileFalse: [
      | node |
      node := PBSchema _plainNode: stack removeLast.
      ((self class _isList: node) and: [node notEmpty and: [self class _isText: node first]]) ifTrue: [
        node first = 'attr'
          ifTrue: [paths add: node allButFirst]
          ifFalse: [node first = 'const' ifFalse: [
            node allButFirst do: [:child | (self class _isList: (PBSchema _plainNode: child)) ifTrue: [stack addLast: child]]]]]]].
  aTypes do: [:typeName |
    paths do: [:path |
      | owner |
      owner := typeName.
      path do: [:step |
        | element |
        element := (owner notNil and: [schema has: owner]) ifTrue: [add value: owner value: step] ifFalse: [nil].
        owner := element isNil ifTrue: [nil] ifFalse: [element at: 'target' ifAbsent: [nil]]]]].
  ^ out asArray.

"=== PBQueryEnd (entities.py _EndIndex :371) ======================================================="

Object subclass: #PBQueryEnd instanceVariableNames: 'memberType records keyRole keyAttribute keyTarget'.

"How the many end anEnd of anOwner stores its members, as rc6's _EndIndex reads it for a query: the member type,
 whether it holds relationship atoms (records), and its maintained key (role, attribute, target) when it declares
 one, set as rc6 sets it before any refusal of the end's shape (a refusal is a write's, phase 5)."
PBQueryEnd class >> schema: aSchema owner: anOwner end: anEnd element: anElement
  ^ self basicNew _setSchema: aSchema owner: anOwner end: anEnd element: anElement.

PBQueryEnd >> _setSchema: aSchema owner: anOwner end: anEnd element: anElement
  "Runs once, on a fresh instance."
  | entity inverse paths |
  memberType isNil ifFalse: [^ PBUserError signal: 'PBQueryEnd is immutable'].
  memberType := anElement at: 'target'.
  entity := (aSchema _entity: memberType) ifNil: [Dictionary new].
  records := (entity includesKey: 'roles') and: [(PBSchema _isTrue: (entity at: 'identified' ifAbsent: [false])) not].
  (anElement at: 'binding' ifAbsent: ['identity']) = 'identity' ifFalse: [^ self].
  inverse := (anElement at: 'inverse' ifAbsent: [nil]) isNil
    ifTrue: [nil]
    ifFalse: [aSchema element: memberType name: (anElement at: 'inverse')].
  paths := ((anElement at: 'index_by' ifAbsent: [nil]) ifNil: [#()]) asOrderedCollection.
  (inverse notNil and: [(inverse includesKey: 'target') and: [PBEntityReader isSingleEnd: inverse]]) ifTrue: [
    ((inverse at: 'index_by' ifAbsent: [nil]) ifNil: [#()]) do: [:path | (paths includes: path) ifFalse: [paths addLast: path]]].
  paths do: [:path |
    | steps role target |
    steps := (path subStrings: '.') asArray.
    steps size = 1 ifFalse: [
        role := aSchema lookup: memberType name: steps first.
        target := (role isNil or: [(role includesKey: 'target') not])
          ifTrue: [nil]
          ifFalse: [aSchema lookup: (role at: 'target') name: (steps at: 2)].
        (steps size ~= 2 or: [role isNil or: [(role includesKey: 'target') not or: [(PBEntityReader isSingleEnd: role) not
            or: [(role at: 'binding' ifAbsent: ['identity']) ~= 'identity' or: [target isNil
            or: [(target includesKey: 'target') or: [(target at: 'kind' ifAbsent: ['field']) ~= 'field']]]]]]])
          ifTrue: [^ self].
        keyRole notNil ifTrue: [^ self].
        keyRole := steps first.
        keyAttribute := steps at: 2.
        keyTarget := role at: 'target']].
  ^ self.

PBQueryEnd >> memberType
  ^ memberType.

"Whether the end holds relationship atoms of a relationship without identity (records, not handles)."
PBQueryEnd >> records
  ^ records == true.

"Whether the end stores entry records {member, key} (it declares a maintained key)."
PBQueryEnd >> entries
  ^ keyRole notNil.

PBQueryEnd >> keyRole
  ^ keyRole.

PBQueryEnd >> keyAttribute
  ^ keyAttribute.

PBQueryEnd >> keyTarget
  ^ keyTarget.

"=== PBQueryReads (rules.py _Reads :558): the reads of a query's terms, through computed expressions ==="

Object subclass: #PBQueryReads instanceVariableNames: 'entities expanding'.

PBQueryReads class >> on: anEntities
  ^ self basicNew _setEntities: anEntities.

PBQueryReads >> _setEntities: anEntities
  "Runs once, on a fresh instance."
  entities isNil ifFalse: [^ PBUserError signal: 'PBQueryReads is initialised once'].
  entities := anEntities.
  expanding := Set new.
  ^ self.

"aBlock value: type value: element (nil when not declared) for every read of the term aNode on members of
 aTypeName: each step of every attr path, via and aggregate over, resolved through the composed entities, and the
 reads of the expression of each computed element read (never looping through an element read inside its own
 expression)."
PBQueryReads >> walk: aNode on: aTypeName do: aBlock
  | node op current |
  node := PBSchema _plainNode: aNode.
  ((PBSemanticQueryEngine _isList: node) and: [node notEmpty and: [PBSemanticQueryEngine _isText: node first]])
    ifFalse: [^ self].
  op := node first.
  current := aTypeName.
  op = 'attr' ifTrue: [
    node allButFirst do: [:step | current := self _target: current step: step do: aBlock].
    ^ self].
  op = 'via' ifTrue: [self _via: node on: current do: aBlock. ^ self].
  (op = 'const' or: [op = 'root']) ifTrue: [^ self].
  (PBSemanticQueryEngine aggregates includes: op) ifTrue: [
    | over member |
    over := PBSchema _plainNode: (node at: 2).
    member := (PBSemanticQueryEngine _isText: over)
      ifTrue: [self _target: current step: over do: aBlock]
      ifFalse: [((PBSemanticQueryEngine _isList: over) and: [over notEmpty and: [over first = 'via']])
        ifTrue: [self _via: over on: current do: aBlock]
        ifFalse: [nil]].
    (node copyFrom: 3 to: node size) do: [:operand | self walk: operand on: member do: aBlock].
    ^ self].
  node allButFirst do: [:child | self walk: child on: current do: aBlock].

PBQueryReads >> _target: aTypeName step: aStep do: aBlock
  | entity element target |
  aTypeName isNil ifTrue: [^ nil].
  entity := entities at: aTypeName ifAbsent: [Dictionary new].
  element := ((entity at: 'attributes' ifAbsent: [#()]) asArray , (entity at: 'roles' ifAbsent: [#()]) asArray)
    detect: [:each | (each at: 'name' ifAbsent: [nil]) = aStep] ifNone: [nil].
  aBlock value: aTypeName value: element.
  (element notNil and: [(element includesKey: 'expression') and: [(expanding includes: { aTypeName. aStep }) not]])
    ifTrue: [
      expanding add: { aTypeName. aStep }.
      [self walk: ((element at: 'expression') at: 'ast') on: aTypeName do: aBlock]
        ensure: [expanding remove: { aTypeName. aStep }]].
  target := element isNil ifTrue: [nil] ifFalse: [element at: 'target' ifAbsent: [nil]].
  ^ (target notNil and: [entities includesKey: target]) ifTrue: [target] ifFalse: [nil].

PBQueryReads >> _via: aNode on: aTypeName do: aBlock
  | origin typeName |
  origin := PBSchema _plainNode: (aNode at: 2).
  typeName := origin first = 'self'
    ifTrue: [aTypeName]
    ifFalse: [origin first = 'cell'
      ifTrue: [(entities includesKey: (PBSemanticQueryEngine prefixOf: (origin at: 2)))
        ifTrue: [PBSemanticQueryEngine prefixOf: (origin at: 2)] ifFalse: [nil]]
      ifFalse: [nil]].
  (aNode copyFrom: 3 to: aNode size) do: [:role | typeName := self _target: typeName step: role do: aBlock].
  ^ typeName.

"=== PBQueryReader (entities.py _QueryReader :1005) ================================================"

PBQueryReader >> _setPeriods: aPeriodsOrNil
  "Runs once, on a fresh instance, after _setEntityReader:schema:."
  skipped isNil ifFalse: [^ PBUserError signal: 'PBQueryReader is initialised once'].
  periods := aPeriodsOrNil.
  "The counts of rc6's counting_skipped: one query's, held by this query's reader (made per query), never shared."
  skipped := OrderedCollection new.
  ^ self.

PBQueryReader >> periods
  ^ periods.

"rc6's counting_skipped while the query runs: aCount UNKNOWN terms skipped by an aggregate, added to the count of
 the term node aTermNode (by identity)."
PBQueryReader >> noteSkipped: aCount term: aTermNode
  | hit |
  hit := skipped detect: [:pair | pair first == aTermNode] ifNone: [nil].
  hit isNil
    ifTrue: [skipped addLast: { aTermNode. aCount }]
    ifFalse: [hit at: 2 put: hit last + aCount].
  ^ self.

"The { term node. count } pairs of the UNKNOWN terms the query's aggregates skipped, in the order first noted."
PBQueryReader >> skipped
  ^ skipped asArray.

PBQueryReader >> inPeriod: aRecord
  ^ periods isNil or: [periods holds: aRecord].

PBQueryReader >> recomputed: aRecord name: aName
  ^ periods notNil and: [periods instant notNil and: [periods recomputes: (PBMigrations typeNameOf: aRecord) name: aName]].

"The instant a role bound by lineage is read at (reading_instant): the query's valid_at, else the session's."
PBQueryReader >> readingInstant
  (periods notNil and: [periods instant notNil]) ifTrue: [^ periods instant].
  ^ super readingInstant.

"Whether aRecord's type is one of the catalog's, declaring aName on itself or a subtype; PBValidationError (rc6's
 text) when the catalog describes the type and none of them declares it."
PBQueryReader >> _declared: aRecord name: aName
  | typeName |
  typeName := PBMigrations typeNameOf: aRecord.
  (schema has: typeName) ifFalse: [^ false].
  ((PBComposition subtypesOf: typeName in: schema model) allSatisfy: [:t | (schema lookup: t name: aName) isNil])
    ifTrue: [
      ^ PBValidationError new markPlain; signal: 'The type ' , (PBStatements repr: typeName) , ' declares no attribute or role '
        , (PBStatements repr: aName)].
  ^ true.

"What the registry chain gives aRecord for aName (rc6's _SessionReader.default), PBMissing default for nothing."
"A value the code registry resolves (a computed attribute or aggregate a module declares), evaluated under the
 query's periods, as rc6's reading_periods carries them into every read of the query (plan Task 14a fix round 1);
 the walk starts past aRecord's own attributes, so a maintained aggregate recomputed at the query's date is the
 registry's aggregate over the members whose period holds, never the value aRecord stores (Task 14b fix round 1)."
PBQueryReader >> _registryDefault: aRecord name: aName
  ^ PBResolution expressionValueOf: aName in: aRecord registry: schema registry
    implicit: (entityReader implicitBlock: schema periods: periods) running: #().

PBQueryReader >> _notStored: aRecord name: aName
  ^ PBValidationError new markPlain; signal: 'The attribute ' , (PBStatements repr: aName) , ' is not stored in '
    , (PBExpressionEvaluator describeOperand: aRecord).

PBQueryReader >> default: aRecord name: aName
  | found |
  (self _declared: aRecord name: aName) ifTrue: [^ super default: aRecord name: aName].
  found := self _registryDefault: aRecord name: aName.
  found == PBMissing default ifTrue: [^ self _notStored: aRecord name: aName].
  ^ found.

PBQueryReader >> absent: aRecord name: aName
  (self _declared: aRecord name: aName) ifTrue: [^ super absent: aRecord name: aName].
  (self _registryDefault: aRecord name: aName) == PBMissing default ifFalse: [
    ^ PBValidationError new markPlain; signal: 'The path step ' , (PBStatements repr: aName) , ' of '
      , (PBExpressionEvaluator describeOperand: aRecord)
      , ' is inherited, not stored; a query reads an inherited value only at the last step of a path'].
  ^ self _notStored: aRecord name: aName.

"=== the session's query (session.py query :771, _dated :811) ======================================"

PBSemanticSession >> query: aTree
  ^ self query: aTree members: false.

"PBSemanticSession >> query: aTree members: aBoolean is defined in semdiag.st: refused before reading, then run here,
 its diagnostics added (Task 15)."

"aTree with the session's valid_at when it gives none (D111): a new map, aTree unchanged."
PBSemanticSession >> _dated: aTree
  | dated |
  (validAt isNil or: [aTree includesKey: 'valid_at']) ifTrue: [^ aTree].
  dated := PBItemMap new.
  aTree keysAndValuesDo: [:key :value | dated at: key put: value].
  dated at: 'valid_at' put: validAt.
  ^ dated.

"=== the stored-structure engine (entities.py query_stored :3054, StoredReader :1040; plan Task 18, P3-43) ======"

"rc6's StoredReader: the cells and roots of aSnapshot, no catalogued default and no reserved root; a path step that
 names an attribute the record does not store is refused, never read as missing (with no catalog, nothing says the
 attribute exists)."
PBStoredReader class >> on: aSnapshot
  ^ (self basicNew _setCells: nil defaults: nil element: nil fallback: nil agentRules: false) _setSnapshot: aSnapshot.

PBStoredReader >> _setSnapshot: aSnapshot
  "Runs once, on a fresh instance."
  snapshot isNil ifFalse: [^ PBUserError signal: 'PBStoredReader is immutable'].
  snapshot := aSnapshot.
  ^ self.

PBStoredReader >> cell: aName
  ^ snapshot getMutable: aName.

PBStoredReader >> root: aName
  (aName beginsWith: '__') ifTrue: [
    ^ PBValidationError signal: 'The root ' , (PBStatements repr: aName) , ' is not available'].
  ^ snapshot getRootObject: aName.

PBStoredReader >> default: aRecord name: aName
  ^ self _notStored: aRecord name: aName.

PBStoredReader >> absent: aRecord name: aName
  ^ self _notStored: aRecord name: aName.

PBStoredReader >> _notStored: aRecord name: aName
  ^ PBValidationError new markPlain; signal: 'The attribute ' , (PBStatements repr: aName) , ' is not stored in '
    , (PBExpressionEvaluator describeOperand: aRecord).

"rc6's query_stored: aTree run over the stored structure of aSnapshot alone (no catalog: no defaults, no terms, no
 reserved root), with rc6's refusals of what needs the catalog (an extent, since, valid_at). This revision answers
 the subset two rc6 tests ask of it (P3-43): a from that is a via or a bare root, a where, and the aggregate count,
 as {'rows': [{'count': n}]}; any other key is PBNotSupportedError (the raw engine is the agent's raw mode, phase 6)."
PBSemanticQueryEngine class >> queryStored: aSnapshot tree: aTree
  | origin reader members where unsupported row |
  self check: aTree.
  ((aTree includesKey: 'as_of') and: [(aTree at: 'as_of') ~= aSnapshot ref base64Encoded]) ifTrue: [
    ^ PBUserError signal: self asOfRefusal].
  origin := aTree at: 'from'.
  origin first = 'extent' ifTrue: [
    ^ PBValidationError new markPlain; signal: 'A query''s ''from'' extent needs the semantic catalog: the catalog '
      , 'says which types are the subtypes of a type and where their entities are; over stored structure alone, '
      , 'start at a cell or a root'].
  (aTree includesKey: 'since') ifTrue: [
    ^ PBValidationError new markPlain; signal: 'A query''s ''since'' compares the definitions of the model at two '
      , 'versions, and without the semantic catalog (raw mode, the stored structure alone) there are no definitions '
      , 'to compare: query without ''since'''].
  (aTree includesKey: 'valid_at') ifTrue: [
    ^ PBValidationError new markPlain; signal: 'A query''s ''valid_at'' reads the records whose period holds at that '
      , 'instant, and without the semantic catalog (raw mode, the stored structure alone) no type declares a period: '
      , 'query without ''valid_at'''].
  unsupported := (PBItemMap keysOf: aTree) reject: [:key | #('from' 'where' 'aggregate' 'as_of') includes: key].
  (unsupported notEmpty or: [(aTree at: 'aggregate' ifAbsent: [nil]) ~= #('count')]) ifTrue: [
    ^ PBNotSupportedError signal: 'PBSemanticQueryEngine queryStored:tree: answers a from, a where and the aggregate '
      , '[''count''] in this revision; the rest of the stored-structure engine is the agent''s raw mode (phase 6)'].
  reader := PBStoredReader on: aSnapshot.
  members := (self _tagged: self fromPart do: [
    PBExpressionEvaluator evaluate: origin element: nil reader: reader]) asArray.
  where := aTree at: 'where' ifAbsent: [nil].
  where isNil ifFalse: [
    members := self _tagged: self wherePart do: [
      members select: [:member |
        PBExpressionEvaluator _truth: 'where'
          value: (PBExpressionEvaluator evaluate: where element: member reader: reader)
          what: 'the where']]].
  row := PBItemMap new.
  row at: 'count' put: members size.
  ^ PBItemMap new at: 'rows' put: { row }; yourself.
