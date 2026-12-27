"-- agentread.st: PBAgentRead, the step-6 subset of proto_db's agent interface --

Phase 3 of the rc6 parity programme, Task 18 (proto_db v2.0.0rc6 agent/operations.py: _boundary :179,
_content_free :199, _flat :305, _value :338, _decode_ref :354, _numbered :380, _Withholding :438, _page_start :645,
_page :678, list_entities :704, describe :747, _described :798, _screen_reports :820, AGENT_NOTE_KINDS :840,
_without_query_notes :886, _readable :903, HISTORY_KINDS :1011, _redaction :1140, _redacted_notes :1165,
_subject_finding :1192, _value_finding :1219, _origins :1443, _check_origins :1466, _screen :1490, _Strictest :1517,
_screened :1577, _referenced :1607, _with_instant :1635, _diagnosed :1666, check_query :1682, query :1709, _trust
:1777, _answer :1800, _caveats :1830, _definition_screen :1854; semantic/entities.py scrubbed :265; statements.py
without_parameters :441 and bind_parameters :504; decision P3-29 and the plan's Task 18).

The agent's four read operations in catalog mode, as proto_db/agent/step6.py and the rc6 tests that call them use
them, each answer JSON-ready data (PBSemanticJson toJson: forms, Dictionaries with String keys):

  PBAgentRead on: aSemanticSession
      the agent over the version the session reads: that version is the agent's current one (rc6 reads the
      database's current version at each call; the caller opens the session over it)
  anAgent listEntities: aFilterOrNil
  anAgent listEntities: aFilterOrNil limit: anInteger after: aTokenOrNil
      {entities: [{type_name, label, meaning, cells}], next}: the types the catalog describes (filtered as
      PBSemanticSession >> listEntities: filters them), each with the names of the cells holding entities of
      exactly that type, at most anInteger names in all (1 to 1000, default 100), in code point order; next is
      nil when the listing is complete, else the token to pass as after, which reads the same version
  anAgent describe: aTypeName
  anAgent describe: aTypeName qualifiers: aMapOrNil asOf: aRefOrNumberOrNil
      the session's description, screened: the reports of a rule that reads a withheld attribute dropped, the
      notes of the kinds an agent is shown only (a rule_exception only when its rule reads nothing withheld),
      a note about a withheld element redacted ({redacted: why}), the verbalization of its relations and rules,
      and the verified queries whose trees read nothing withheld; with as_of, the model of that version, each
      attribute's sensitivity the stricter of that version's and today's, and version {number, ref}
  anAgent query: aTree
  anAgent query: aTree checked: aBoolean
      {rows, explain, version, query, terms, caveats?, diagnostics?, trust}: the tree screened for withheld
      attributes (refused before anything is read), its origins checked (an absent root or cell refused), run
      by the session's engine under the agent-query rules with the default selection the attributes and one
      roles a row may show, each row {entity: {cell} or nil, type_name, values}, each term with its declared
      sensitivity and, when withheld, why; checked runs the diagnostics first and answers {ok: false,
      diagnostics, version} when one is an error. A tree {verified: id, parameters?, as_of?, since?, valid_at?}
      runs the verified query in force with its parameters bound; a valid_at given as ISO text is read in the
      kind of the periods the query reads
  anAgent checkQuery: aTree
      {ok, diagnostics, version}: the diagnostics of the screened tree, none about a withheld element, and what
      the query refuses before reading refused here too

Sensitivity: an attribute or role whose sensitivity is personal or secret never reaches the agent, neither as a
value nor through what a query computes from it (PBAgentWithholding; the strictest of the version read's policy and
the current one's, PBAgentPolicy). No stored value reaches the agent through an error: everything that reads the
version runs inside a scrub (rc6's scrubbed), which reports an evaluation failure by the part of the query it arose in
(the engine marks it, PBDBError >> markPart:), its kind (rc6's class name) and its operand's kind, never its
message, unless the message is marked plain (it names only what the query names and a kind); any other PBDBError of
an operation (a corruption, a storage failure, a catalog the code disagrees with) keeps its class but its message
names only the operation and the kind (rc6's _boundary).

Outside the subset (phase 6, not-done.md): raw mode, the experiment's baseline, check_answerable, verified_queries as
an operation, propose and history, and the operator's log 'proto_db.agent' (rc6 logs what it withholds there;
protoBaseST withholds the same and logs nothing). The ZeroDivide of an evaluation is scrubbed as rc6 scrubs its
ArithmeticError; any other Smalltalk error is a defect and passes unscrubbed, never hidden."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/keys'.
Import from: 'protobase/codec'.
Import from: 'protobase/registry'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/catalogmodel'.
Import from: 'protobase/compose'.
Import from: 'protobase/statements'.
Import from: 'protobase/migrations'.
Import from: 'protobase/semstore'.
Import from: 'protobase/semjson'.
Import from: 'protobase/semsession'.
Import from: 'protobase/entities'.
Import from: 'protobase/semquery'.
Import from: 'protobase/semdiag'.

Object subclass: #PBAgentWithholding instanceVariableNames: 'model entities elements subtypes computed'.
Object subclass: #PBAgentPolicy instanceVariableNames: 'read policies'.
Object subclass: #PBAgentRead instanceVariableNames: 'session'.
PBQueryReader subclass: #PBAgentQueryReader instanceVariableNames: 'policy suspended'.

"=== PBAgentWithholding (rc6's _Withholding :438) ==================================================="

"The static sensitivity check of a query over a catalog model (nil: nothing to withhold)."
PBAgentWithholding class >> on: aModelOrNil
  ^ self basicNew _setModel: aModelOrNil.

PBAgentWithholding class >> withheldSensitivities
  ^ #('personal' 'secret').

"_STRICTNESS: the sensitivities from the least to the most strict."
PBAgentWithholding class >> strictness
  ^ #('public' 'internal' 'personal' 'secret').

PBAgentWithholding >> _setModel: aModelOrNil
  "Runs once, on a fresh instance. Every element under its current name and every alias a rename left (D78),
   retired ones too: whatever name a path reads an element by, it is checked against that element's sensitivity."
  entities isNil ifFalse: [^ PBUserError signal: 'PBAgentWithholding is initialised once'].
  model := aModelOrNil.
  entities := aModelOrNil isNil ifTrue: [PBItemMap new] ifFalse: [aModelOrNil at: 'entities'].
  elements := PBItemMap new.
  entities keysAndValuesDo: [:typeName :entity |
    | map |
    map := PBItemMap new.
    ((entity at: 'attributes' ifAbsent: [#()]) asArray , (entity at: 'roles' ifAbsent: [#()]) asArray) do: [:element |
      ((element at: 'aliases' ifAbsent: [#()]) asArray , { element at: 'name' }) do: [:name |
        map at: name put: element]].
    elements at: typeName put: map].
  subtypes := Dictionary new.
  computed := Dictionary new.
  ^ self.

PBAgentWithholding >> model
  ^ model.

PBAgentWithholding >> entities
  ^ entities.

PBAgentWithholding >> elementsOf: aTypeName
  ^ elements at: aTypeName ifAbsent: [PBItemMap new].

PBAgentWithholding >> subtypes: aTypeName
  ^ subtypes at: aTypeName ifAbsent: [subtypes at: aTypeName put: (PBComposition subtypesOf: aTypeName in: model)].

"The candidate types of aTypesOrNil (nil: every type of the catalog), in name order so that a finding is
 deterministic (rc6 walks a frozenset)."
PBAgentWithholding >> candidates: aTypesOrNil
  ^ _PBNames sorted: (aTypesOrNil isNil ifTrue: [entities keys] ifFalse: [aTypesOrNil]) asArray.

"The type name the cell name aName gives, nil when none (PBMigrations cellTypeName:, the rule's one owner)."
PBAgentWithholding class >> cellTypeName: aName
  ^ PBMigrations cellTypeName: aName.

"The types an entity cell may hold, from its name (R260); nil (any) when not catalogued."
PBAgentWithholding >> cellType: aName
  | typeName |
  typeName := self class cellTypeName: aName.
  ^ (typeName notNil and: [entities includesKey: typeName]) ifTrue: [self subtypes: typeName] ifFalse: [nil].

"The types the static check assumes for a member reached through aStep of aHolder (a declared role to a catalogued
 type: its target and subtypes) or, with no holder, held by the cell named aStep; nil when it assumes nothing."
PBAgentWithholding >> assumed: aHolderOrNil step: aStep
  | element |
  aHolderOrNil isNil ifTrue: [^ self cellType: aStep].
  element := (self elementsOf: (PBAgentRead storedType: aHolderOrNil)) at: aStep ifAbsent: [nil].
  (element notNil and: [entities includesKey: (element at: 'target' ifAbsent: [nil])]) ifTrue: [
    ^ self subtypes: (element at: 'target')].
  ^ nil.

"Refuse a member whose real type is not one assumed:step: gives (fail closed)."
PBAgentWithholding >> checkMember: aHolderOrNil step: aStep member: aMember
  | expected where |
  expected := self assumed: aHolderOrNil step: aStep.
  (expected notNil and: [(expected includes: (PBAgentRead storedType: aMember)) not]) ifTrue: [
    where := aHolderOrNil isNil
      ifTrue: ['the cell it was read from']
      ifFalse: ['the role ' , (PBAgentRead storedType: aHolderOrNil) , '.' , aStep].
    ^ PBCorruptionError signal: 'A member reached through ' , where , ' is a '
      , (PBStatements repr: (PBAgentRead storedType: aMember))
      , ', not of the type the catalog declares there; the database holds data the semantic layer did not write, '
      , 'and the agent query is refused'].
  ^ self.

"The element's own declared sensitivity (internal when not stated)."
PBAgentWithholding >> sensitivity: aTypeName name: aName
  | element |
  element := (self elementsOf: aTypeName) at: aName ifAbsent: [nil].
  ^ element isNil ifTrue: ['internal'] ifFalse: [element at: 'sensitivity' ifAbsent: ['internal']].

PBAgentWithholding class >> _key: aTypeName name: aName
  ^ aTypeName , (String with: (Character value: 0)) , aName asString.

"{ finding. types reached } for the path aSteps read on members of aTypesOrNil (nil: any): the first withheld
 { type. name. sensitivity } the path reads (the sensitivity nil for a computed attribute in Python only), else nil;
 and the types its last step reaches (nil when not known). A step reaches known types only when every candidate
 declares it as a role whose target the catalog describes; after any other step the next one is checked against
 every catalogued type: a step never hides what follows it."
PBAgentWithholding >> path: aTypesOrNil steps: aSteps seen: aSeen
  | types |
  types := aTypesOrNil.
  aSteps do: [:step |
    | following known |
    following := Set new.
    known := true.
    (self candidates: types) do: [:typeName |
      | element sensitivity |
      element := (self elementsOf: typeName) at: step ifAbsent: [nil].
      element isNil
        ifTrue: [known := false]
        ifFalse: [
          sensitivity := element at: 'sensitivity' ifAbsent: [nil].
          (self class withheldSensitivities includes: sensitivity) ifTrue: [
            ^ { { typeName. step. sensitivity }. nil }].
          (#('computed' 'computed_stored') includes: (element at: 'kind' ifAbsent: [nil])) ifTrue: [
            | finding |
            finding := self computed: typeName name: step seen: aSeen.
            finding isNil ifFalse: [^ { finding. nil }]].
          (entities includesKey: (element at: 'target' ifAbsent: [nil]))
            ifTrue: [following addAll: (self subtypes: (element at: 'target'))]
            ifFalse: [known := false]]].
    types := (known and: [types notNil]) ifTrue: [following] ifFalse: [nil]].
  ^ { nil. types }.

"The withheld attribute the computed attribute aName of aTypeName reads, at any depth; one in Python only (no
 expression) is itself the finding, since what it reads cannot be checked."
PBAgentWithholding >> computed: aTypeName name: aName seen: aSeen
  | key element found |
  key := self class _key: aTypeName name: aName.
  (computed includesKey: key) ifTrue: [^ computed at: key].
  (aSeen includes: key) ifTrue: [^ nil].
  element := (self elementsOf: aTypeName) at: aName.
  found := (element includesKey: 'expression')
    ifTrue: [self tree: ((element at: 'expression') at: 'ast') types: (Set with: aTypeName)
      seen: (aSeen copy add: key; yourself)]
    ifFalse: [{ aTypeName. aName. nil }].
  (found notNil or: [aSeen isEmpty]) ifTrue: [computed at: key put: found].
  ^ found.

"The member types of the extent of aTypeName; a type the catalog does not describe, or describes as retired, is
 refused (an agent never enumerates a type the catalog does not let it read)."
PBAgentWithholding >> extentTypes: aTypeName
  | entity |
  entity := entities at: aTypeName ifAbsent: [nil].
  (entity isNil or: [PBCatalogModel _isFalsy: (entity at: 'retired' ifAbsent: [nil])]) ifFalse: [
    ^ PBValidationError signal: 'The query''s ''from'': the semantic catalog describes no type '
      , (PBStatements repr: aTypeName) , ' that is current: it is retired'].
  entity isNil ifTrue: [
    ^ PBValidationError signal: 'The query''s ''from'': the semantic catalog describes no type '
      , (PBStatements repr: aTypeName)].
  ^ self subtypes: aTypeName.

"{ finding. member types } of a via origin and its roles, or a bare root."
PBAgentWithholding >> viaTypes: anOrigin types: aTypesOrNil seen: aSeen
  | origin start startTypes |
  origin := PBSchema _plainNode: anOrigin.
  origin first = 'root' ifTrue: [^ { nil. nil }].
  start := PBSchema _plainNode: (origin at: 2).
  startTypes := start first = 'self'
    ifTrue: [aTypesOrNil]
    ifFalse: [start first = 'cell' ifTrue: [self cellType: (start at: 2)] ifFalse: [nil]].
  ^ self path: startTypes steps: (origin copyFrom: 3 to: origin size) seen: aSeen.

PBAgentWithholding class >> _isNode: aValue
  ^ (PBSemanticQueryEngine _isList: aValue) and: [aValue notEmpty and: [PBSemanticQueryEngine _isText: aValue first]].

"The first withheld attribute the expression aNode reads on members of aTypesOrNil, or nil (rc6's walk order: a
 stack, children pushed in order and taken from the top)."
PBAgentWithholding >> tree: aNode types: aTypesOrNil seen: aSeen
  | stack |
  stack := OrderedCollection with: { aNode. aTypesOrNil }.
  [stack isEmpty] whileFalse: [
    | entry item here finding |
    entry := stack removeLast.
    item := PBSchema _plainNode: entry first.
    here := entry last.
    finding := nil.
    (self class _isNode: item) ifTrue: [
      | op |
      op := item first.
      op = 'attr'
        ifTrue: [finding := (self path: here steps: item allButFirst seen: aSeen) first]
        ifFalse: [(op = 'via' or: [op = 'root'])
          ifTrue: [finding := (self viaTypes: item types: here seen: aSeen) first]
          ifFalse: [((op = 'sum' or: [op = 'count']) and: [item size > 1])
            ifTrue: [
              | over found |
              over := PBSchema _plainNode: (item at: 2).
              found := (PBSemanticQueryEngine _isText: over)
                ifTrue: [self path: here steps: { over } seen: aSeen]
                ifFalse: [self viaTypes: over types: here seen: aSeen].
              finding := found first.
              (item copyFrom: 3 to: item size) do: [:operand | stack addLast: { operand. found last }]]
            ifFalse: [op = 'const' ifFalse: [item allButFirst do: [:child | stack addLast: { child. here }]]]]]].
    finding isNil ifFalse: [^ finding]].
  ^ nil.

"Whether the path aSteps read on a member of aTypeName reads a withheld attribute (a type the catalog does not
 describe may be any of its types)."
PBAgentWithholding >> withheld: aTypeName steps: aSteps
  ^ (self path: ((entities includesKey: aTypeName) ifTrue: [Set with: aTypeName] ifFalse: [nil])
    steps: aSteps seen: Set new) first notNil.

"rules.py required_rule: { declaring type. field name } when aRule is <type>.<field>.required and <type> declares the
 current required field <field> (D92), else nil."
PBAgentWithholding >> requiredRule: aRule
  | head last dot typeName name entity element |
  (PBSemanticQueryEngine _isText: aRule) ifFalse: [^ nil].
  dot := (aRule size to: 1 by: -1) detect: [:i | (aRule at: i) = $.] ifNone: [0].
  dot = 0 ifTrue: [^ nil].
  head := aRule copyFrom: 1 to: dot - 1.
  last := aRule copyFrom: dot + 1 to: aRule size.
  last = 'required' ifFalse: [^ nil].
  dot := (head size to: 1 by: -1) detect: [:i | (head at: i) = $.] ifNone: [0].
  dot = 0 ifTrue: [^ nil].
  typeName := head copyFrom: 1 to: dot - 1.
  name := head copyFrom: dot + 1 to: head size.
  entity := entities at: typeName ifAbsent: [nil].
  (entity isNil or: [entity includesKey: 'roles']) ifTrue: [^ nil].
  element := (entity at: 'attributes' ifAbsent: [#()]) asArray
    detect: [:each | (each at: 'name') = name and: [(each includesKey: 'inherited_from') not]] ifNone: [nil].
  (element isNil or: [(element at: 'kind' ifAbsent: ['field']) ~= 'field']) ifTrue: [^ nil].
  ((PBCatalogModel _isFalsy: (element at: 'required' ifAbsent: [nil]))
      or: [(PBCatalogModel _isFalsy: (element at: 'retired' ifAbsent: [nil])) not]) ifTrue: [^ nil].
  ^ { typeName. name }.

"Whether the rule Type.constraint reads a withheld attribute, at any depth; a rule this model does not hold is
 withheld (fail closed). A required field's rule reads its field alone."
PBAgentWithholding >> ruleWithheld: aRule
  | required dot typeName name constraint |
  required := self requiredRule: aRule.
  required isNil ifFalse: [^ self withheld: required first steps: { required last }].
  dot := (aRule size to: 1 by: -1) detect: [:i | (aRule at: i) = $.] ifNone: [0].
  typeName := aRule copyFrom: 1 to: dot - 1.
  name := aRule copyFrom: dot + 1 to: aRule size.
  constraint := ((entities at: typeName ifAbsent: [PBItemMap new]) at: 'constraints' ifAbsent: [#()]) asArray
    detect: [:each | (each at: 'name') = name and: [(each includesKey: 'inherited_from') not]] ifNone: [nil].
  ^ constraint isNil
    or: [(self tree: ((constraint at: 'expression') at: 'ast') types: (Set with: typeName) seen: Set new) notNil].

PBAgentWithholding >> refuse: aPart finding: aFindingOrNil
  | why |
  aFindingOrNil isNil ifTrue: [^ self].
  why := (aFindingOrNil at: 3) isNil
    ifTrue: ['is computed in Python only, so what it reads cannot be checked']
    ifFalse: ['is ' , (aFindingOrNil at: 3)].
  ^ PBValidationError signal: 'The query''s ' , aPart , ' reads the attribute ' , (PBStatements repr: (aFindingOrNil at: 2))
    , ' of ' , (aFindingOrNil at: 1) , ', which ' , why , ': personal and secret attributes are kept from agents'.

"A term of the engine with the element's own sensitivity; a withheld element adds withheld and withheld_because:
 {reads: {type_name, name, sensitivity}}, the first withheld attribute it reads, or {python_only: true}."
PBAgentWithholding >> term: aTerm
  | out finding |
  out := PBItemMap new.
  (PBItemMap keysOf: aTerm) do: [:key | out at: key put: (aTerm at: key)].
  out at: 'sensitivity' put: (self sensitivity: (aTerm at: 'type_name') name: (aTerm at: 'name')).
  finding := (self path: (Set with: (aTerm at: 'type_name')) steps: { aTerm at: 'name' } seen: Set new) first.
  finding isNil ifFalse: [
    out at: 'withheld' put: true.
    out at: 'withheld_because' put: (self class reason: finding)].
  ^ out.

PBAgentWithholding class >> reason: aFinding
  | reads |
  (aFinding at: 3) isNil ifTrue: [^ PBItemMap new at: 'python_only' put: true; yourself].
  reads := PBItemMap new.
  reads at: 'type_name' put: (aFinding at: 1); at: 'name' put: (aFinding at: 2); at: 'sensitivity' put: (aFinding at: 3).
  ^ PBItemMap new at: 'reads' put: reads; yourself.

"The attributes and one roles of aTypeName a row shows (none withheld), in the catalog's order, aliases included."
PBAgentWithholding >> allowed: aTypeName
  | out |
  out := OrderedCollection new.
  (self elementsOf: aTypeName) keysAndValuesDo: [:name :element |
    ((element includesKey: 'target') and: [(#('one' '0..1') includes: (element at: 'cardinality' ifAbsent: [nil])) not])
      ifFalse: [
        (self path: (Set with: aTypeName) steps: { name } seen: Set new) first isNil ifTrue: [out add: name]]].
  ^ out asArray.

"rc6's _screen: refuse a from, where, aggregate, group_by or order_by that reads an attribute this policy withholds;
 answer the types the members may have (nil: any)."
PBAgentWithholding >> screen: aTree
  | origin finding types where aggregate ofType |
  origin := PBSchema _plainNode: (aTree at: 'from').
  origin first = 'extent'
    ifTrue: [finding := nil. types := self extentTypes: (origin at: 2)]
    ifFalse: [origin first = 'root'
      ifTrue: [finding := nil. types := nil]
      ifFalse: [
        | found |
        found := self viaTypes: origin types: nil seen: Set new.
        finding := found first.
        types := found last]].
  self refuse: '''from''' finding: finding.
  where := aTree at: 'where' ifAbsent: [nil].
  self refuse: '''where''' finding: (where isNil ifTrue: [nil] ifFalse: [self tree: where types: types seen: Set new]).
  aggregate := aTree at: 'aggregate' ifAbsent: [nil].
  (aggregate notNil and: [aggregate first ~= 'count']) ifTrue: [
    self refuse: 'aggregate' finding: (self tree: (aggregate at: 2) types: types seen: Set new)].
  ((aTree at: 'group_by' ifAbsent: [nil]) ifNil: [#()]) do: [:term |
    self refuse: '''group_by''' finding: (self tree: term types: types seen: Set new)].
  ((aTree at: 'order_by' ifAbsent: [nil]) ifNil: [#()]) do: [:item |
    (PBSemanticQueryEngine _isAggregateMarker: (item at: 1)) ifFalse: [
      self refuse: '''order_by''' finding: (self tree: (item at: 1) types: types seen: Set new)]].
  ofType := aTree at: 'of_type' ifAbsent: [nil].
  (ofType notNil and: [entities includesKey: ofType]) ifTrue: [types := self subtypes: ofType].
  ^ types.

"=== PBAgentPolicy (rc6's _Strictest :1517) ========================================================="

"The withholding of the version read made stricter by the current version's (nil, or one without a model: none):
 sensitivity is today's disclosure policy, not history (ruling I3)."
PBAgentPolicy class >> read: aWithholding current: aWithholdingOrNil
  ^ self basicNew _setRead: aWithholding current: aWithholdingOrNil.

PBAgentPolicy >> _setRead: aWithholding current: aWithholdingOrNil
  "Runs once, on a fresh instance."
  read isNil ifFalse: [^ PBUserError signal: 'PBAgentPolicy is initialised once'].
  read := aWithholding.
  policies := (aWithholdingOrNil isNil or: [aWithholdingOrNil model isNil])
    ifTrue: [{ aWithholding }]
    ifFalse: [{ aWithholding. aWithholdingOrNil }].
  ^ self.

PBAgentPolicy >> read
  ^ read.

PBAgentPolicy >> policies
  ^ policies.

PBAgentPolicy >> entities
  ^ read entities.

PBAgentPolicy >> subtypes: aTypeName
  ^ read subtypes: aTypeName.

PBAgentPolicy >> candidates: aTypesOrNil
  ^ read candidates: aTypesOrNil.

PBAgentPolicy >> screen: aTree
  | types |
  types := read screen: aTree.
  policies allButFirst do: [:policy | policy screen: aTree].
  ^ types.

PBAgentPolicy >> withheld: aTypeName steps: aSteps
  ^ policies anySatisfy: [:policy | policy withheld: aTypeName steps: aSteps].

"Whether a diagnostic's element (Type.name) is withheld (rc6's _element_of)."
PBAgentPolicy >> withholdsElementOf: aDiagnostic
  | element dot |
  element := aDiagnostic at: 'element'.
  dot := (element size to: 1 by: -1) detect: [:i | (element at: i) = $.] ifNone: [0].
  ^ self withheld: (element copyFrom: 1 to: dot - 1) steps: { element copyFrom: dot + 1 to: element size }.

"Whether the rule reads a withheld attribute under the version read's policy, or under the current one when it holds
 the rule's type (the type of Type.field.required is Type)."
PBAgentPolicy >> ruleWithheld: aRule
  | head types dot |
  (read ruleWithheld: aRule) ifTrue: [^ true].
  dot := (aRule size to: 1 by: -1) detect: [:i | (aRule at: i) = $.] ifNone: [0].
  head := aRule copyFrom: 1 to: (dot - 1 max: 0).
  dot := (head size to: 1 by: -1) detect: [:i | (head at: i) = $.] ifNone: [0].
  types := { head. head copyFrom: 1 to: (dot - 1 max: 0) }.
  ^ policies allButFirst anySatisfy: [:policy |
    (types anySatisfy: [:each | policy entities includesKey: each]) and: [policy ruleWithheld: aRule]].

PBAgentPolicy >> checkMember: aHolderOrNil step: aStep member: aMember
  policies do: [:policy | policy checkMember: aHolderOrNil step: aStep member: aMember].

PBAgentPolicy >> allowed: aTypeName
  ^ (read allowed: aTypeName) reject: [:name |
    policies allButFirst anySatisfy: [:policy | policy withheld: aTypeName steps: { name }]].

PBAgentPolicy >> term: aTerm
  | out strictness |
  out := read term: aTerm.
  strictness := PBAgentWithholding strictness.
  policies allButFirst do: [:policy |
    | stricter |
    stricter := policy term: aTerm.
    (strictness indexOf: (stricter at: 'sensitivity')) > (strictness indexOf: (out at: 'sensitivity')) ifTrue: [
      out at: 'sensitivity' put: (stricter at: 'sensitivity')].
    ((out includesKey: 'withheld') not and: [stricter includesKey: 'withheld']) ifTrue: [
      out at: 'withheld' put: true.
      out at: 'withheld_because' put: (stricter at: 'withheld_because')]].
  ^ out.

"=== PBAgentQueryReader (the agent's _QueryReader: agent_rules, checking_reached, total_rules) ====="

PBAgentQueryReader >> _setPolicy: aPolicy
  "Runs once, after _setPeriods:."
  policy isNil ifFalse: [^ PBUserError signal: 'PBAgentQueryReader is initialised once'].
  policy := aPolicy.
  suspended := OrderedCollection new.
  ^ self.

"The agent-query rules hold, except while a catalog-declared expression (a defined concept) is evaluated, which keeps
 D28 (rc6's total_rules)."
PBAgentQueryReader >> agentRules
  ^ agentRules == true and: [suspended isEmpty].

PBAgentQueryReader >> checksReached
  ^ true.

"Every member a path or a traversal reaches is checked against the type the policy assumed there."
PBAgentQueryReader >> reached: aHolder step: aStep member: aMember
  aMember == PBMissing default ifTrue: [^ self].
  policy checkMember: aHolder step: aStep member: aMember.

PBAgentQueryReader >> concept: aName of: aRecord during: aBlock
  | answer |
  suspended addLast: aName.
  [answer := super concept: aName of: aRecord during: aBlock] ensure: [suspended removeLast].
  ^ answer.

"=== PBAgentRead: construction, constants and helpers ================================================"

PBAgentRead class >> on: aSemanticSession
  ^ self basicNew _setSession: aSemanticSession.

PBAgentRead class >> new
  ^ PBUserError signal: 'An agent reader is made with PBAgentRead on: aSemanticSession'.

PBAgentRead >> _setSession: aSemanticSession
  "Runs once, on a fresh instance."
  session isNil ifFalse: [^ PBUserError signal: 'PBAgentRead is initialised once'].
  session := aSemanticSession.
  ^ self.

PBAgentRead >> session
  ^ session.

"LIST_LIMIT and LIST_LIMIT_MAX: the default and the largest number of cell names one page gives."
PBAgentRead class >> listLimit
  ^ 100.

PBAgentRead class >> listLimitMax
  ^ 1000.

"AGENT_NOTE_KINDS: the description note kinds an agent is shown (fail closed)."
PBAgentRead class >> agentNoteKinds
  ^ #('scope_note' 'example' 'history_note' 'editorial_note' 'value_meaning' 'not_to_confuse_with' 'mapping'
    'origin' 'rule_exception').

"HISTORY_KINDS: the statement kinds whose content an agent may be shown."
PBAgentRead class >> historyKinds
  ^ #('definition' 'scope_note' 'example' 'history_note' 'editorial_note' 'pref_label' 'alt_label' 'value_meaning'
    'not_to_confuse_with' 'mapping' 'defined_concept' 'origin' 'verified_query' 'rule_level' 'rule_exception'
    'migration' 'data_extension' 'data_type').

PBAgentRead class >> notJudged
  ^ #notJudged.

"The type name an atom is stored under (rc6's _stored_type): a record's type, else its class name."
PBAgentRead class >> storedType: aValue
  | found |
  found := PBMigrations typeNameOf: aValue.
  ^ found isNil ifTrue: [aValue class name asString] ifFalse: [found].

"The name of rc6's class of anError: the counterpart its class comment names (errors.st), ZeroDivisionError for a
 ZeroDivide, else the Smalltalk class name."
PBAgentRead class >> rc6Kind: anError
  | comment at rest |
  (anError isKindOf: ZeroDivide) ifTrue: [^ 'ZeroDivisionError'].
  (anError isKindOf: PBDBError) ifFalse: [^ anError class name asString].
  comment := anError class comment ifNil: [''].
  at := comment findString: 'Counterpart of '.
  at = 0 ifTrue: [^ anError class name asString].
  rest := (comment copyFrom: at + 15 to: comment size) subStrings: ' '.
  rest size < 2 ifTrue: [^ anError class name asString].
  ^ (rest at: 2) copyWithout: $..

"Whether anError is what evaluating over unexpected values raises (rc6's is_evaluation_failure): a validation
 error that is not a closed space, a not-supported or a user error, or a division by zero."
PBAgentRead class >> isEvaluationFailure: anError
  (anError isKindOf: ZeroDivide) ifTrue: [^ true].
  (anError isKindOf: PBClosedError) ifTrue: [^ false].
  ^ (anError isKindOf: PBValidationError) or: [(anError isKindOf: PBNotSupportedError) or: [anError isKindOf: PBUserError]].

"rc6's _boundary: aBlock's value; every failure that is not an evaluation failure (a corruption, a storage or I/O
 error, a closed space, a MessageNotUnderstood on damaged data) keeps its class, but its message names only
 anOperation and its kind, since it may hold stored data. rc6 catches every Exception; the port catches every Error."
PBAgentRead class >> boundary: anOperation do: aBlock
  ^ aBlock on: Error do: [:e |
    (self isEvaluationFailure: e) ifTrue: [e pass].
    e return: (self contentFree: e operation: anOperation)].

"rc6's _content_free: signals an error of anError's class whose message names only anOperation and that class; a
 class that cannot be made with a message falls back to Error, as rc6 falls back to the nearest type that takes one
 (RuntimeError), and a PBDBError's to PBDBError, so that it keeps its code. The code of a PBDBError is copied, as
 rc6 copies error.code (operations.py:208-209; tests/unit/agent_boundary.st)."
PBAgentRead class >> contentFree: anError operation: anOperation
  | message withheld |
  message := anOperation , ' failed: ' , (self rc6Kind: anError)
    , '; the message is withheld from agents, since it may hold stored data (the operator''s log ''proto_db.agent'' '
    , 'has it)'.
  withheld := [anError class new messageText: message; yourself] on: Error do: [:x | x return: nil].
  (withheld isNil or: [([withheld messageText] on: Error do: [:x | x return: nil]) ~= message])
    ifTrue: [withheld := (anError isKindOf: PBDBError) ifTrue: [PBDBError new] ifFalse: [Error new]].
  (anError isKindOf: PBDBError) ifTrue: [withheld code: anError code].
  ^ withheld signal: message.

"rc6's scrubbed: aBlock's value; an evaluation failure becomes a PBValidationError that names the part it arose in
 (else anOperation), its kind and its operand's kind, never its message, unless the message is marked plain. Any
 other failure passes unchanged."
PBAgentRead class >> scrubbed: anOperation do: aBlock
  ^ aBlock on: Error do: [:e |
    (self isEvaluationFailure: e) ifFalse: [e pass].
    e return: (self _scrub: e operation: anOperation)].

PBAgentRead class >> _scrub: anError operation: anOperation
  | part operand marked |
  marked := anError isKindOf: PBDBError.
  part := marked ifTrue: [anError semanticPart] ifFalse: [nil].
  operand := marked ifTrue: [anError semanticOperand] ifFalse: [nil].
  (marked and: [anError semanticPlain]) ifTrue: [
    ^ PBValidationError new markPlain; signal: (part isNil
      ifTrue: [anError messageText]
      ifFalse: [part , ': ' , anError messageText])].
  ^ PBValidationError signal: 'Evaluating ' , (part ifNil: [anOperation]) , ' failed (' , (self rc6Kind: anError)
    , (operand isNil ifTrue: [''] ifFalse: [', on ' , operand])
    , '); the failure''s message is not reported, since it may hold a stored value'.

PBAgentRead class >> _map: anAssociations
  | out |
  out := PBItemMap new.
  anAssociations do: [:each | out at: each key put: each value].
  ^ out.

PBAgentRead class >> _isMap: aValue
  ^ aValue isClassObject not and: [(aValue isKindOf: Dictionary) or: [aValue isKindOf: PBFrozenDict]].

"The last dot of aString splits it (rpartition): { head. tail }, head empty when there is none."
PBAgentRead class >> _rpartition: aString
  | dot |
  dot := (aString size to: 1 by: -1) detect: [:i | (aString at: i) = $.] ifNone: [0].
  ^ { aString copyFrom: 1 to: dot - 1. aString copyFrom: dot + 1 to: aString size }.

"=== to_json (:215) =================================================================================="

"aValue as JSON-ready data in the agent's own form (rc6's to_json): a leaf as PBSemanticJson toJson: writes it, a
 map as an object with text keys, a list, an Array, a PBList or a PBSet as an array of the forms of its elements. A
 record is PBValidationError: it is reached with 'from' and summarized in a row, never written out whole, so no path
 writes a value the withholding has not seen (fail closed)."
PBAgentRead class >> toJson: aValue
  (aValue isNil or: [aValue == true or: [aValue == false or: [aValue isInteger
      or: [aValue isString and: [aValue isSymbol not]]]]]) ifTrue: [^ aValue].
  (PBSemanticJson _isRecord: aValue) ifTrue: [
    ^ PBValidationError signal: 'A record (' , (self storedType: aValue) , ') has no JSON form: it is reached with '
      , '''from'''].
  (PBSemanticJson _isMap: aValue) ifTrue: [
    | out |
    out := Dictionary new.
    aValue keysAndValuesDo: [:key :item | out at: (PBSemanticJson _key: key) put: (self toJson: item)].
    ^ out].
  ((PBSemanticJson _isSequence: aValue) or: [(aValue isKindOf: PBList) or: [aValue isKindOf: PBSet]]) ifTrue: [
    | out |
    out := OrderedCollection new.
    aValue do: [:item | out add: (self toJson: item)].
    ^ out asArray].
  ^ PBSemanticJson toJson: aValue.

"=== versions (_decode_ref :354, _snapshot :367, _numbered :380) ==================================="

"The session over aSnapshot: the agent's own session for its own version, else a fresh one."
PBAgentRead >> _sessionOf: aSnapshot
  aSnapshot == session snapshot ifTrue: [^ session].
  ^ aSnapshot semanticSession.

"The snapshot of the version anAsOf names (the ref an answer gave, base64 text), or the agent's current version."
PBAgentRead >> _snapshot: anAsOfOrNil
  | valid |
  anAsOfOrNil isNil ifTrue: [^ session snapshot].
  (anAsOfOrNil isKindOf: ByteArray) ifTrue: [^ session snapshot database snapshotAt: anAsOfOrNil].
  (anAsOfOrNil isString and: [anAsOfOrNil isSymbol not]) ifFalse: [
    ^ PBValidationError signal: '''as_of'' is the ''ref'' of a version an answer gave (a base64 string), not '
      , (PBCatalogModel pyTypeName: anAsOfOrNil)].
  valid := (anAsOfOrNil size \\ 4) = 0 and: [anAsOfOrNil allSatisfy: [:ch |
    (ch asInteger < 128 and: [ch isLetter or: [ch isDigit]]) or: ['+/=' includes: ch]]].
  valid ifFalse: [
    ^ PBValidationError signal: '''as_of'' is the ''ref'' of a version an answer gave (base64), not '
      , (PBStatements repr: anAsOfOrNil)].
  ^ session snapshot database snapshotAt: anAsOfOrNil base64Decoded.

"The snapshot of the version numbered aNumber, found by walking back from the agent's current version."
PBAgentRead >> _numbered: aNumber
  | current found |
  current := session snapshot version.
  (aNumber < 0 or: [aNumber > current]) ifTrue: [
    ^ PBValidationError signal: 'There is no version ' , aNumber printString , ': the current version is '
      , current printString].
  found := session snapshot database history detect: [:entry | entry version = aNumber] ifNone: [nil].
  found isNil ifTrue: [
    ^ PBValidationError signal: 'There is no version ' , aNumber printString , ' in the history of the database'].
  ^ session snapshot database snapshotAt: found.

"{number, ref} of aSnapshot."
PBAgentRead class >> versionOf: aSnapshot
  ^ self _map: { 'number' -> aSnapshot version. 'ref' -> aSnapshot ref base64Encoded }.

"The verified catalog of aSession; a PBValidationError (the installed code differs from the stored catalog, and its
 message quotes stored values) is told by its kind only (rc6's _verified_catalog)."
PBAgentRead >> _verifiedCatalog: aSession operation: anOperation
  ^ [aSession _verified] on: PBValidationError do: [:e |
    e return: (self class contentFree: e operation: anOperation)].

"The catalog of aSnapshot that its withholding policy reads, nil when the version has no catalog root (fail closed
 otherwise: a catalog that cannot be read refuses the operation, by its kind)."
PBAgentRead >> _policyModelOf: aSnapshot operation: anOperation
  (aSnapshot rootNames includes: PBCatalogItems catalogRoot) ifFalse: [^ nil].
  ^ self _verifiedCatalog: (self _sessionOf: aSnapshot) operation: anOperation.

"=== list_entities (:704) ==========================================================================="

PBAgentRead >> listEntities
  ^ self listEntities: nil.

PBAgentRead >> listEntities: aFilterOrNil
  ^ self listEntities: aFilterOrNil limit: self class listLimit after: nil.

PBAgentRead >> listEntities: aFilterOrNil limit: aLimit after: anAfterOrNil
  ^ self class boundary: 'list_entities' do: [self _listEntities: aFilterOrNil limit: aLimit after: anAfterOrNil].

PBAgentRead >> _listEntities: aFilterOrNil limit: aLimit after: anAfterOrNil
  | start snapshot s listed types |
  (aFilterOrNil isNil or: [aFilterOrNil isString and: [aFilterOrNil isSymbol not]]) ifFalse: [
    ^ PBUserError signal: 'The filter of list_entities is a str or None, not ' , (PBCatalogModel pyTypeName: aFilterOrNil)].
  start := self _pageStart: aLimit after: anAfterOrNil.
  snapshot := start first.
  (start last notNil and: [start last first ~= 'cell']) ifTrue: [^ self class _badToken].
  s := self _sessionOf: snapshot.
  self _verifiedCatalog: s operation: 'list_entities'.
  listed := s listEntities: aFilterOrNil.
  types := (listed collect: [:entity | entity at: 'type_name']) asSet.
  ^ self class scrubbed: 'list_entities' do: [
    | page byType |
    page := self _cellsOf: snapshot after: start last keep: [:name | types includes: (PBAgentWithholding cellTypeName: name)]
      limit: aLimit.
    byType := Dictionary new.
    page first do: [:name |
      (byType at: (PBAgentWithholding cellTypeName: name) ifAbsentPut: [OrderedCollection new]) add: name].
    self class _map: {
      'entities' -> (listed collect: [:entity |
        | out |
        out := PBSemanticJson toJson: entity.
        out at: 'cells' put: (byType at: (entity at: 'type_name') ifAbsent: [#()]) asArray.
        out]) asArray.
      'next' -> page last }].

"The parsed 'next' token anAfter spells (base64 of JSON text), nil when it spells none. A parse failure (the
 class Error itself, as base64Decoded, utf8Decoded and the JSON parse signal it; rc6 catches binascii.Error and
 ValueError, operations.py:655) reads nil; any other failure passes (finding N6)."
PBAgentRead class >> _tokenOf: anAfter
  ^ [(anAfter isString and: [anAfter isSymbol not and: [(anAfter size \\ 4) = 0]])
      ifTrue: [PBSemanticJson jsonModule parse: anAfter base64Decoded utf8Decoded]
      ifFalse: [nil]]
    on: Error do: [:e | e class == Error ifFalse: [e pass]. e return: nil].

PBAgentRead class >> _badToken
  ^ PBValidationError signal: 'after is the ''next'' token a list_entities answer gave'.

"{ snapshot. nil or { kind. name } }: where a page starts; a token pins the version its first page read."
PBAgentRead >> _pageStart: aLimit after: anAfterOrNil
  | token fields |
  ((aLimit isInteger and: [aLimit isClassObject not]) and: [aLimit between: 1 and: self class listLimitMax]) ifFalse: [
    ^ PBValidationError signal: 'limit is an int from 1 to ' , self class listLimitMax printString , ', not '
      , (PBStatements repr: aLimit)].
  anAfterOrNil isNil ifTrue: [^ { session snapshot. nil }].
  token := self class _tokenOf: anAfterOrNil.
  ((token isKindOf: Dictionary) and: [((token at: 'ref' ifAbsent: [nil]) isString)
      and: [(#('root' 'cell') includes: (token at: 'kind' ifAbsent: [nil]))
      and: [(fields := token at: 'after' ifAbsent: [nil]) isString and: [fields notEmpty]]]]) ifFalse: [
    ^ self class _badToken].
  ^ { self _snapshot: (token at: 'ref'). { token at: 'kind'. token at: 'after' } }.

"{ the next cell names after aStart (nil: from the first) that aKeepBlock accepts, at most aLimit. the continuation
 token or nil }, in code point order (rc6's _page over the cells)."
PBAgentRead >> _cellsOf: aSnapshot after: aStartOrNil keep: aKeepBlock limit: aLimit
  | out last |
  out := OrderedCollection new.
  last := nil.
  aSnapshot mutableNames do: [:name |
    ((aStartOrNil isNil or: [(PBSemanticJson _codePoints: name notAfter: aStartOrNil last) not])
        and: [aKeepBlock value: name]) ifTrue: [
      out size = aLimit ifTrue: [^ { out asArray. self class _token: aSnapshot kind: 'cell' after: last }].
      out add: name.
      last := name]].
  ^ { out asArray. nil }.

"The continuation token: base64 of json.dumps({'ref', 'kind', 'after'}) (Python's default separators, ASCII)."
PBAgentRead class >> _token: aSnapshot kind: aKind after: aName
  | text |
  text := '{"ref": ' , (self _asciiJson: aSnapshot ref base64Encoded) , ', "kind": ' , (self _asciiJson: aKind)
    , ', "after": ' , (self _asciiJson: aName) , '}'.
  ^ text utf8Encoded base64Encoded.

"aString as Python's json.dumps writes it with ensure_ascii: quoted, every character past ASCII escaped."
PBAgentRead class >> _asciiJson: aString
  | out |
  out := WriteStream on: String new.
  out nextPut: $".
  aString do: [:ch |
    | code |
    code := ch asInteger.
    ch = $" ifTrue: [out nextPutAll: '\"'] ifFalse: [
    ch = $\ ifTrue: [out nextPutAll: '\\'] ifFalse: [
    code = 10 ifTrue: [out nextPutAll: '\n'] ifFalse: [
    code = 13 ifTrue: [out nextPutAll: '\r'] ifFalse: [
    code = 9 ifTrue: [out nextPutAll: '\t'] ifFalse: [
    code = 8 ifTrue: [out nextPutAll: '\b'] ifFalse: [
    code = 12 ifTrue: [out nextPutAll: '\f'] ifFalse: [
    (code < 32 or: [code > 126])
      ifTrue: [
        code > 16rFFFF
          ifTrue: [
            | v |
            v := code - 16r10000.
            out nextPutAll: (self _u: 16rD800 + (v bitShift: -10)); nextPutAll: (self _u: 16rDC00 + (v bitAnd: 16r3FF))]
          ifFalse: [out nextPutAll: (self _u: code)]]
      ifFalse: [out nextPut: ch]]]]]]]]].
  out nextPut: $".
  ^ out contents.

PBAgentRead class >> _u: aCode
  | hex |
  hex := (aCode printString: 16) asLowercase.
  ^ '\u' , ((String new: 4 - hex size withAll: $0) , hex).

"=== describe (:747, _described :798) ==============================================================="

PBAgentRead >> describe: aTypeName
  ^ self describe: aTypeName qualifiers: nil asOf: nil.

PBAgentRead >> describe: aTypeName qualifiers: aQualifiersOrNil asOf: anAsOfOrNil
  ^ self class boundary: 'describe' do: [self _describe: aTypeName qualifiers: aQualifiersOrNil asOf: anAsOfOrNil].

PBAgentRead >> _describe: aTypeName qualifiers: aQualifiersOrNil asOf: anAsOfOrNil
  | snapshot where s model current answer |
  (aTypeName isString and: [aTypeName isSymbol not]) ifFalse: [
    ^ PBValidationError signal: 'A type name is a str, not ' , (PBCatalogModel pyTypeName: aTypeName)].
  (aQualifiersOrNil notNil and: [(self class _isMap: aQualifiersOrNil) not
      or: [((PBItemMap keysOf: aQualifiersOrNil) allSatisfy: [:key | key isString and: [key notEmpty]]) not]]) ifTrue: [
    ^ PBValidationError signal: 'qualifiers is a map from a non-empty str to a value, not '
      , (PBStatements repr: aQualifiersOrNil)].
  snapshot := (anAsOfOrNil isInteger and: [anAsOfOrNil isClassObject not])
    ifTrue: [self _numbered: anAsOfOrNil]
    ifFalse: [self _snapshot: anAsOfOrNil].
  where := anAsOfOrNil isNil ifTrue: [''] ifFalse: [' of the version read (the one ''as_of'' names)'].
  s := self _sessionOf: snapshot.
  model := self _verifiedCatalog: s operation: 'describe'.
  ((model at: 'entities') includesKey: aTypeName) ifFalse: [
    ^ PBValidationError signal: 'The semantic catalog' , where , ' describes no type ' , (PBStatements repr: aTypeName)
      , '; list_entities gives the types the current one describes'].
  current := anAsOfOrNil isNil
    ifTrue: [nil]
    ifFalse: [PBAgentWithholding on: (self _policyModelOf: session snapshot operation: 'describe')].
  answer := self class scrubbed: 'describe' do: [
    self _described: s model: model type: aTypeName qualifiers: aQualifiersOrNil current: current].
  anAsOfOrNil isNil ifFalse: [answer at: 'version' put: (self class versionOf: snapshot)].
  ^ answer.

"The description an agent receives (rc6's _described)."
PBAgentRead >> _described: aSession model: aModel type: aTypeName qualifiers: aQualifiersOrNil current: aCurrentOrNil
  | policy answer strictness found |
  policy := PBAgentPolicy read: (PBAgentWithholding on: aModel) current: aCurrentOrNil.
  answer := PBSemanticJson toJson: (aSession describe: aTypeName qualifiers: aQualifiersOrNil).
  (aCurrentOrNil notNil and: [aCurrentOrNil model notNil]) ifTrue: [
    strictness := PBAgentWithholding strictness.
    (answer at: 'attributes' ifAbsent: [#()]) do: [:element |
      | today |
      today := (aCurrentOrNil elementsOf: aTypeName) at: (element at: 'name') ifAbsent: [nil].
      (today notNil and: [(strictness indexOf: (today at: 'sensitivity' ifAbsent: ['internal']))
          > (strictness indexOf: (element at: 'sensitivity' ifAbsent: ['internal']))]) ifTrue: [
        element at: 'sensitivity' put: (today at: 'sensitivity' ifAbsent: ['internal'])]]].
  self class _screenReports: answer policy: policy type: aTypeName.
  answer at: 'verbalization' put: (aSession verbalization: aTypeName qualifiers: aQualifiersOrNil).
  answer := self class _redactedNotes: (self class _withoutQueryNotes: answer policy: policy) policy: policy.
  found := self class _readable: (aSession verifiedQueriesOf: aTypeName) policy: policy.
  found isEmpty ifFalse: [answer at: 'verified_queries' put: found].
  ^ answer.

"Drop the reports of the rules that read a withheld attribute (rc6's _screen_reports)."
PBAgentRead class >> _screenReports: anAnswer policy: aPolicy type: aTypeName
  | names |
  names := Dictionary new.
  (anAnswer at: 'constraints' ifAbsent: [#()]) do: [:constraint |
    names at: (constraint at: 'name')
      put: (constraint at: 'inherited_from' ifAbsent: [aTypeName]) , '.' , (constraint at: 'name')].
  #('reports' 'write_reports') do: [:key |
    | reports kept |
    reports := anAnswer at: key ifAbsent: [nil].
    reports isNil ifFalse: [
      kept := PBItemMap new.
      (PBItemMap keysOf: reports) do: [:name |
        (aPolicy ruleWithheld: (names at: name ifAbsent: [name])) ifFalse: [kept at: name put: (reports at: name)]].
      kept isEmpty
        ifTrue: [anAnswer removeKey: key]
        ifFalse: [anAnswer at: key put: kept]]].

"The notes of the kinds an agent is shown (rc6's _without_query_notes)."
PBAgentRead class >> _withoutQueryNotes: anAnswer policy: aPolicyOrNil
  | notes out |
  notes := anAnswer removeKey: 'notes' ifAbsent: [PBItemMap new].
  out := PBItemMap new.
  (PBItemMap keysOf: notes) do: [:subject |
    | kinds kept |
    kinds := notes at: subject.
    kept := PBItemMap new.
    (PBItemMap keysOf: kinds) do: [:kind |
      ((self agentNoteKinds includes: kind) and: [kind ~= 'rule_exception'
          or: [aPolicyOrNil notNil and: [(aPolicyOrNil ruleWithheld: subject) not]]]) ifTrue: [
        kept at: kind put: (kinds at: kind)]].
    kept isEmpty ifFalse: [out at: subject put: kept]].
  out isEmpty ifFalse: [anAnswer at: 'notes' put: out].
  ^ anAnswer.

"A note about a withheld element redacted as history redacts it (rc6's _redacted_notes)."
PBAgentRead class >> _redactedNotes: anAnswer policy: aPolicy
  | notes out |
  notes := anAnswer at: 'notes' ifAbsent: [nil].
  (notes isNil or: [notes isEmpty]) ifTrue: [^ anAnswer].
  out := PBItemMap new.
  (PBItemMap keysOf: notes) do: [:subject |
    | path finding kinds |
    path := self _pathOf: subject.
    kinds := notes at: subject.
    finding := self subjectFinding: aPolicy read path: path concepts: Dictionary new.
    aPolicy policies allButFirst do: [:current |
      finding isNil ifTrue: [
        | found |
        found := self subjectFinding: current path: path concepts: Dictionary new.
        finding := found == self notJudged ifTrue: [nil] ifFalse: [found]]].
    finding isNil
      ifTrue: [
        | into |
        into := out at: subject ifAbsentPut: [PBItemMap new].
        (PBItemMap keysOf: kinds) do: [:kind | into at: kind put: (kinds at: kind)]]
      ifFalse: [
        | into reason |
        reason := self redactionReason: finding.
        into := out at: path ifAbsentPut: [PBItemMap new].
        (PBItemMap keysOf: kinds) do: [:kind | into at: kind put: (self _map: { 'redacted' -> reason })]]].
  anAnswer at: 'notes' put: out.
  ^ anAnswer.

"A subject up to its '=' (a Type.attr=value subject is about Type.attr)."
PBAgentRead class >> _pathOf: aSubject
  | at |
  at := aSubject indexOf: $=.
  ^ at = 0 ifTrue: [aSubject] ifFalse: [aSubject copyFrom: 1 to: at - 1].

PBAgentRead class >> redactionReason: aFinding
  aFinding == self notJudged ifTrue: [^ self _map: { 'not_judged' -> true }].
  (self _isMap: aFinding) ifTrue: [^ aFinding].
  ^ PBAgentWithholding reason: aFinding.

"The withheld attribute the element aPath is or reads (a finding), nil when it reads none, or notJudged
 (rc6's _subject_finding)."
PBAgentRead class >> subjectFinding: aWithholding path: aPath concepts: aConcepts
  | required split typeName name entity rule stated |
  ((aPath includes: $:) or: [aWithholding entities includesKey: aPath]) ifTrue: [^ nil].
  required := aWithholding requiredRule: aPath.
  required isNil ifFalse: [^ (aWithholding path: (Set with: required first) steps: { required last } seen: Set new) first].
  split := self _rpartition: aPath.
  typeName := split first.
  name := split last.
  entity := aWithholding entities at: typeName ifAbsent: [nil].
  entity isNil ifTrue: [^ self notJudged].
  ((aWithholding elementsOf: typeName) includesKey: name) ifTrue: [
    ^ (aWithholding path: (Set with: typeName) steps: { name } seen: Set new) first].
  rule := (entity at: 'constraints' ifAbsent: [#()]) asArray detect: [:each | (each at: 'name') = name] ifNone: [nil].
  rule isNil ifFalse: [^ aWithholding tree: ((rule at: 'expression') at: 'ast') types: (Set with: typeName) seen: Set new].
  ((entity at: 'intents' ifAbsent: [#()]) asArray anySatisfy: [:intent | (intent at: 'name') = name]) ifTrue: [^ nil].
  stated := aConcepts at: aPath ifAbsent: [#()].
  stated isEmpty ifTrue: [^ self notJudged].
  stated do: [:expression |
    | found |
    found := aWithholding tree: (PBStatements plain: expression) types: (Set with: typeName) seen: Set new.
    found isNil ifFalse: [^ found]].
  ^ nil.

"What the value of the statement anItem reads that aWithholding withholds (rc6's _value_finding)."
PBAgentRead class >> valueFinding: aWithholding item: anItem path: aPath
  | value kind typeName conversion |
  value := anItem at: 'value' ifAbsent: [nil].
  kind := anItem at: 'kind'.
  value isNil ifTrue: [^ nil].
  kind = 'verified_query' ifTrue: [
    ^ [| tree |
        tree := self withoutParameters: ((PBStatements plain: value) at: 'tree').
        PBSemanticQueryEngine check: tree.
        aWithholding screen: tree.
        nil]
      on: Error do: [:e | e return: (self _map: { 'withheld_query' -> true })]].
  typeName := (aWithholding entities includesKey: aPath) ifTrue: [aPath] ifFalse: [(self _rpartition: aPath) first].
  kind = 'defined_concept' ifTrue: [
    ^ (aWithholding entities includesKey: typeName)
      ifTrue: [aWithholding tree: (PBStatements plain: value) types: (Set with: typeName) seen: Set new]
      ifFalse: [self notJudged]].
  conversion := (kind = 'migration' and: [self _isMap: value]) ifTrue: [value at: 'conversion' ifAbsent: [nil]] ifFalse: [nil].
  (conversion notNil and: [(PBCatalogModel _isFalsy: conversion) not]) ifTrue: [
    ^ (aWithholding entities includesKey: typeName)
      ifTrue: [aWithholding tree: (PBStatements plain: (conversion at: 'ast')) types: (Set with: typeName) seen: Set new]
      ifFalse: [self notJudged]].
  ^ nil.

"Why history keeps the content of the statement anItem from an agent, or nil (rc6's _redaction)."
PBAgentRead class >> redaction: aWithholding item: anItem concepts: aConcepts
  | kind path finding |
  kind := anItem at: 'kind'.
  kind = 'hidden_label' ifTrue: [^ self _map: { 'hidden_label' -> true }].
  (self historyKinds includes: kind) ifFalse: [^ self _map: { 'not_judged' -> true }].
  path := self _pathOf: (anItem at: 'subject').
  finding := self subjectFinding: aWithholding path: path concepts: aConcepts.
  finding isNil ifTrue: [finding := self valueFinding: aWithholding item: anItem path: path].
  ^ finding isNil ifTrue: [nil] ifFalse: [self redactionReason: finding].

"The verified queries an agent may read (rc6's _readable): one whose tree reads a withheld attribute, or that the
 screen cannot judge, is left out."
PBAgentRead class >> _readable: aQueries policy: aPolicy
  | out |
  out := OrderedCollection new.
  aQueries do: [:item |
    | shown |
    shown := [| tree |
        tree := self withoutParameters: (item at: 'tree').
        PBSemanticQueryEngine check: tree.
        aPolicy screen: tree.
        true]
      on: Error do: [:e | e return: false].
    shown ifTrue: [out add: (PBSemanticJson toJson: item)]].
  ^ out asArray.

"=== verified_queries (:920) ======================================================================="

"The verified queries in force about the type aTypeName that an agent may read: {id, question, tree, parameters?}
 each, screened as query: is (a query that reads a personal or secret attribute is left out; rc6's verified_queries).
 Catalog mode only: raw mode is phase 6's."
PBAgentRead >> verifiedQueries: aTypeName
  ^ self class boundary: 'verified_queries' do: [self _verifiedQueries: aTypeName].

PBAgentRead >> _verifiedQueries: aTypeName
  | model |
  (aTypeName isString and: [aTypeName isSymbol not]) ifFalse: [
    ^ PBValidationError signal: 'A type name is a str, not ' , (PBCatalogModel pyTypeName: aTypeName)].
  model := self _verifiedCatalog: session operation: 'verified_queries'.
  ^ self class scrubbed: 'verified_queries' do: [
    self class _readable: (session verifiedQueriesOf: aTypeName)
      policy: (PBAgentPolicy read: (PBAgentWithholding on: model) current: nil)].

"=== verified queries (statements.py without_parameters :441, bind_parameters :504) ================="

"aTree with every parameter node ['param', name] a ['const', nil] placeholder."
PBAgentRead class >> withoutParameters: aTree
  ^ self _substituted: aTree values: nil.

"aTree with each ['param', name] whose name aValuesOrNil holds as ['const', its value] (nil: every parameter as
 ['const', nil]); a const node is kept as it is."
PBAgentRead class >> _substituted: aTree values: aValuesOrNil
  | node |
  (self _isMap: aTree) ifTrue: [
    | out |
    out := PBItemMap new.
    (PBItemMap keysOf: aTree) do: [:key | out at: key put: (self _substituted: (aTree at: key) values: aValuesOrNil)].
    ^ out].
  node := PBSchema _plainNode: aTree.
  ((PBSemanticQueryEngine _isList: node) and: [node notEmpty]) ifFalse: [^ aTree].
  node first = 'const' ifTrue: [^ node asArray copy].
  (node first = 'param' and: [node size = 2 and: [(PBSemanticQueryEngine _isText: (node at: 2))
      and: [aValuesOrNil isNil or: [aValuesOrNil includesKey: (node at: 2)]]]]) ifTrue: [
    ^ { 'const'. aValuesOrNil isNil ifTrue: [nil] ifFalse: [aValuesOrNil at: (node at: 2)] }].
  ^ node asArray collect: [:child | self _substituted: child values: aValuesOrNil].

"The tree of the verified query aQuery ({id, tree, parameters?}) with its parameters bound to aValuesOrNil
 (rc6's bind_parameters): every declared parameter needs a value, no other is bound, each value of its declared kind
 in the form a write of that kind stores; a refusal names the parameters and kinds, never the value."
PBAgentRead class >> bind: aQuery values: aValuesOrNil
  | declared values sortedDeclared missing extra bound |
  declared := aQuery at: 'parameters' ifAbsent: [PBItemMap new].
  values := aValuesOrNil ifNil: [PBItemMap new].
  (self _isMap: values) ifFalse: [
    ^ PBValidationError signal: 'The parameters of a reference to a verified query are a map of parameter names to '
      , 'values, not a ' , (PBCatalogModel pyTypeName: values)].
  sortedDeclared := PBItemMap new.
  (_PBNames sorted: (PBItemMap keysOf: declared)) do: [:name | sortedDeclared at: name put: (declared at: name)].
  missing := _PBNames sorted: ((PBItemMap keysOf: declared) reject: [:name | values includesKey: name]).
  missing isEmpty ifFalse: [
    ^ PBValidationError signal: 'The verified query ' , (aQuery at: 'id') , ' needs the parameters '
      , (PBStatements repr: missing) , '; it declares ' , (PBStatements repr: sortedDeclared)].
  extra := _PBNames sorted: ((PBItemMap keysOf: values) reject: [:name | declared includesKey: name]).
  extra isEmpty ifFalse: [
    ^ PBValidationError signal: 'The verified query ' , (aQuery at: 'id') , ' declares no parameter'
      , (extra size > 1 ifTrue: ['s'] ifFalse: ['']) , ' ' , (PBStatements repr: extra) , '; it declares '
      , (sortedDeclared isEmpty ifTrue: ['none'] ifFalse: [PBStatements repr: sortedDeclared])].
  bound := Dictionary new.
  (PBItemMap keysOf: declared) do: [:name |
    | kind value element stored |
    kind := declared at: name.
    value := values at: name.
    element := self _map: { 'value_type' -> kind }.
    stored := (PBMigrations _isAbsent: value) ifTrue: [#()] ifFalse: [PBMigrations _storedForm: value in: element].
    stored isEmpty ifTrue: [
      ^ PBValidationError signal: 'The parameter ' , (PBStatements repr: name) , ' takes a value of the kind '
        , (PBStatements repr: kind) , '; the value given is not one'].
    bound at: name put: (PBCodec canonical: stored first)].
  ^ self _substituted: (aQuery at: 'tree') values: bound.

"{ the tree aTree runs. nil, or { snapshot. statement item } for a reference to a verified query } (rc6's
 _referenced): a reference's tree is the verified_query statement in force in the version read, its parameters
 bound and as_of, since and valid_at kept; it is screened as a tree the agent wrote, on the same snapshot."
PBAgentRead >> _referenced: aTree
  | snapshot s id item value found bound out |
  ((self class _isMap: aTree) and: [aTree includesKey: 'verified']) ifFalse: [^ { aTree. nil }].
  ((PBItemMap keysOf: aTree) allSatisfy: [:key | #('verified' 'parameters' 'as_of' 'since' 'valid_at') includes: key])
    ifFalse: [
      ^ PBValidationError signal: 'A reference to a verified query is {''verified'': statement id, ''parameters''?: '
        , '{name: value}, ''as_of''?: ref, ''since''?: version, ''valid_at''?: instant}; it takes nothing else'].
  snapshot := self _snapshot: (aTree at: 'as_of' ifAbsent: [nil]).
  s := self _sessionOf: snapshot.
  self _verifiedCatalog: s operation: 'query'.
  id := aTree at: 'verified'.
  item := (id isString and: [id isSymbol not])
    ifTrue: [(PBStatements inForce: s _statementItems) detect: [:each |
      (each at: 'kind') = 'verified_query' and: [(each at: 'id') = id]] ifNone: [nil]]
    ifFalse: [nil].
  item isNil ifTrue: [
    ^ PBValidationError signal: (PBStatements repr: id) , ' is not a verified query in force in the version read; '
      , 'describe and verified_queries give the ones that are'].
  value := PBStatements plain: (item at: 'value').
  found := self class _map: { 'id' -> id. 'tree' -> (value at: 'tree') }.
  (PBCatalogModel _isFalsy: (value at: 'parameters' ifAbsent: [nil])) ifFalse: [
    found at: 'parameters' put: (value at: 'parameters')].
  bound := self class bind: found values: (aTree at: 'parameters' ifAbsent: [nil]).
  out := PBItemMap new.
  (PBItemMap keysOf: bound) do: [:key | out at: key put: (bound at: key)].
  #('as_of' 'since' 'valid_at') do: [:key | (aTree includesKey: key) ifTrue: [out at: key put: (aTree at: key)]].
  ^ { out. { snapshot. item } }.

"aTree with a valid_at given as ISO 8601 text read in the kind of the periods the query reads (rc6's
 _with_instant); any other tree as it is."
PBAgentRead >> _withInstant: aTree
  | text probe s model kinds kind instant out |
  ((self class _isMap: aTree) and: [(aTree at: 'valid_at' ifAbsent: [nil]) isString]) ifFalse: [^ aTree].
  text := aTree at: 'valid_at'.
  probe := PBItemMap new.
  (PBItemMap keysOf: aTree) do: [:key | key = 'valid_at' ifFalse: [probe at: key put: (aTree at: key)]].
  PBSemanticQueryEngine check: probe.
  s := self _sessionOf: (self _snapshot: (aTree at: 'as_of' ifAbsent: [nil])).
  model := self _verifiedCatalog: s operation: 'query'.
  kinds := ((PBSemanticQueryEngine on: s) periodTypes: probe) asArray
    collect: [:typeName | (((model at: 'entities') at: typeName) at: 'validity') at: 'kind'].
  kinds := kinds asSet.
  kinds size > 1 ifTrue: [
    ^ PBValidationError signal: 'A query''s ''valid_at'' is one instant, and this query reads periods of dates and of '
      , 'datetimes: query the types of each kind apart'].
  kind := kinds isEmpty
    ifTrue: [text size = 10 ifTrue: ['date'] ifFalse: ['datetime']]
    ifFalse: [kinds anyOne].
  instant := self class _instantOf: text kind: kind.
  instant isNil ifTrue: [
    ^ PBValidationError signal: 'A query''s ''valid_at'' is the instant it reads the world at, and the periods it '
      , 'reads are of ' , kind , 's: give it as ISO 8601 text such as '
      , (kind = 'date' ifTrue: ['''2026-06-01'''] ifFalse: ['''2026-06-01T10:00:00''']) , ', not '
      , (PBStatements repr: text)].
  out := PBItemMap new.
  (PBItemMap keysOf: aTree) do: [:key | out at: key put: (aTree at: key)].
  out at: 'valid_at' put: instant.
  ^ out.

"The instant of kind aKind ('date' or 'datetime') aText spells as a query's valid_at, nil when it spells none (a
 date's text alone reads as its midnight datetime). A parse failure (the class Error itself, as the date and time
 readers and constructors signal it; rc6 catches ValueError, operations.py:1658) reads nil; any other failure
 passes (finding N6)."
PBAgentRead class >> _instantOf: aText kind: aKind
  ^ [aKind = 'date'
      ifTrue: [PBSemanticJson _readDate: aText]
      ifFalse: [aText size = 10
        ifTrue: [| date | date := PBSemanticJson _readDate: aText.
          DateTime year: date year month: date month day: date day hour: 0 minute: 0 second: 0 microsecond: 0
            fold: 0 zone: nil]
        ifFalse: [PBSemanticJson _readDateTime: aText]]]
    on: Error do: [:e | e class == Error ifFalse: [e pass]. e return: nil].

"=== screening (_origins :1443, _check_origins :1466, _screened :1577) ============================="

"The root and cell origins of aTree's from, where, aggregate, group_by and order_by, each once, in the order they
 appear, as { kind. name. part }."
PBAgentRead class >> origins: aTree
  | found seen stack |
  found := OrderedCollection new.
  seen := Set new.
  stack := OrderedCollection new.
  ((aTree at: 'group_by' ifAbsent: [nil]) ifNil: [#()]) reverse do: [:term |
    stack addLast: { term. PBSemanticQueryEngine groupPart }].
  ((aTree at: 'order_by' ifAbsent: [nil]) ifNil: [#()]) reverse do: [:item |
    (PBSemanticQueryEngine _isAggregateMarker: (item at: 1)) ifFalse: [
      stack addLast: { item at: 1. PBSemanticQueryEngine orderPart }]].
  stack addLast: { aTree at: 'aggregate' ifAbsent: [nil]. PBSemanticQueryEngine aggregatePart }.
  stack addLast: { aTree at: 'where' ifAbsent: [nil]. PBSemanticQueryEngine wherePart }.
  stack addLast: { aTree at: 'from'. PBSemanticQueryEngine fromPart }.
  [stack isEmpty] whileFalse: [
    | entry node |
    entry := stack removeLast.
    node := PBSchema _plainNode: entry first.
    ((PBAgentWithholding _isNode: node) and: [node first ~= 'const']) ifTrue: [
      ((#('root' 'cell') includes: node first) and: [node size > 1 and: [PBSemanticQueryEngine _isText: (node at: 2)]])
        ifTrue: [
          | key |
          key := node first , (String with: (Character value: 0)) , (node at: 2).
          (seen includes: key) ifFalse: [seen add: key. found add: { node first. node at: 2. entry last }]]
        ifFalse: [node allButFirst reverse do: [:child | stack addLast: { child. entry last }]]]].
  ^ found asArray.

"Refuse the first root or cell origin of aTree the version aSnapshot does not list (R283): a misspelled name would
 answer no rows."
PBAgentRead class >> checkOrigins: aTree snapshot: aSnapshot version: aVersionText
  | roots cells |
  roots := nil.
  cells := nil.
  (self origins: aTree) do: [:origin |
    | present |
    present := origin first = 'root'
      ifTrue: [(roots ifNil: [roots := aSnapshot rootNames asSet]) includes: (origin at: 2)]
      ifFalse: [(cells ifNil: [cells := aSnapshot mutableNames asSet]) includes: (origin at: 2)].
    present ifFalse: [
      ^ PBValidationError signal: (origin at: 3) , ': the ' , origin first , ' ' , (PBStatements repr: (origin at: 2))
        , ' does not exist in ' , aVersionText
        , '; an agent query refuses an absent origin instead of answering it as empty']].

"{ snapshot. run tree. session. policy. member types }: the preamble every query-shaped operation shares (rc6's
 _screened): the shape check, the version read (aSnapshotOrNil, a verified query's, else the tree's as_of), the
 policy (the stricter of the version read's and the current one's), of_type, the screen and the origins."
PBAgentRead >> _screened: aTree operation: anOperation snapshot: aSnapshotOrNil
  | snapshot run s read current policy ofType types asOf |
  PBSemanticQueryEngine check: aTree.
  asOf := aTree includesKey: 'as_of'.
  snapshot := aSnapshotOrNil ifNil: [self _snapshot: (aTree at: 'as_of' ifAbsent: [nil])].
  run := PBItemMap new.
  (PBItemMap keysOf: aTree) do: [:key | run at: key put: (aTree at: key)].
  asOf ifTrue: [run at: 'as_of' put: snapshot ref base64Encoded].
  s := self _sessionOf: snapshot.
  read := PBAgentWithholding on: (self _verifiedCatalog: s operation: anOperation).
  current := asOf
    ifTrue: [PBAgentWithholding on: (self _policyModelOf: session snapshot operation: anOperation)]
    ifFalse: [nil].
  policy := PBAgentPolicy read: read current: current.
  ofType := aTree at: 'of_type' ifAbsent: [nil].
  (ofType notNil and: [(policy entities includesKey: ofType) not]) ifTrue: [
    ^ PBValidationError signal: 'The semantic catalog describes no type ' , (PBStatements repr: ofType)].
  types := policy screen: aTree.
  self class checkOrigins: aTree snapshot: snapshot
    version: (asOf ifTrue: ['the version read (the one ''as_of'' names)'] ifFalse: ['the version read']).
  ^ { snapshot. run. s. policy. types }.

"The diagnostics of aTree without any about an element aPolicy withholds (rc6's _diagnosed)."
PBAgentRead >> _diagnosed: aSession tree: aTree policy: aPolicy
  | found |
  found := self class scrubbed: 'the query''s diagnostics' do: [aSession diagnose: aTree].
  ^ (found reject: [:finding | aPolicy withholdsElementOf: finding]) asArray.

"=== check_query (:1682) ============================================================================"

PBAgentRead >> checkQuery: aTree
  ^ self class boundary: 'check_query' do: [self _checkQuery: aTree].

PBAgentRead >> _checkQuery: aTree
  | referenced tree screened s found errors |
  referenced := self _referenced: aTree.
  tree := self _withInstant: referenced first.
  PBSemanticQueryEngine check: tree.
  screened := self _screened: tree operation: 'check_query'
    snapshot: (referenced last isNil ifTrue: [nil] ifFalse: [referenced last first]).
  s := screened at: 3.
  found := self _diagnosed: s tree: (screened at: 2) policy: (screened at: 4).
  errors := found anySatisfy: [:finding | (finding at: 'severity') = 'error'].
  errors ifFalse: [s checkDeclared: (screened at: 2)].
  ^ self class _map: {
    'ok' -> errors not.
    'diagnostics' -> (PBSemanticJson toJson: found).
    'version' -> (PBSemanticJson toJson: s version) }.

"=== query (:1709, _answer :1800, _caveats :1830, _trust :1777) ===================================="

PBAgentRead >> query: aTree
  ^ self query: aTree checked: false.

PBAgentRead >> query: aTree checked: isChecked
  ^ self class boundary: 'query' do: [self _query: aTree checked: isChecked].

PBAgentRead >> _query: aTree checked: isChecked
  | referenced reference tree screened run s policy types found warnings aggregate select default chosen selection
    use units answer |
  referenced := self _referenced: aTree.
  reference := referenced last.
  tree := self _withInstant: referenced first.
  screened := self _screened: tree operation: 'query'
    snapshot: (reference isNil ifTrue: [nil] ifFalse: [reference first]).
  run := screened at: 2.
  s := screened at: 3.
  policy := screened at: 4.
  types := screened at: 5.
  found := isChecked ifTrue: [self _diagnosed: s tree: run policy: policy] ifFalse: [#()].
  (found anySatisfy: [:finding | (finding at: 'severity') = 'error']) ifTrue: [
    ^ self class _map: {
      'ok' -> false.
      'diagnostics' -> (PBSemanticJson toJson: found).
      'version' -> (PBSemanticJson toJson: s version) }].
  warnings := (PBSemanticDiagnosis refuseBeforeReading: run session: s
    keep: [:finding | (policy withholdsElementOf: finding) not]) asOrderedCollection.
  aggregate := tree at: 'aggregate' ifAbsent: [nil].
  select := tree at: 'select' ifAbsent: [nil].
  default := select isNil and: [aggregate isNil].
  chosen := Dictionary new.
  selection := [:typeName |
    chosen at: (typeName ifNil: ['']) ifAbsent: [
      chosen at: (typeName ifNil: [''])
        put: (default
          ifTrue: [policy allowed: typeName]
          ifFalse: [select asArray reject: [:path | policy withheld: typeName steps: (path subStrings: '.') asArray]])]].
  default ifTrue: [
    | names |
    names := Set new.
    (policy candidates: types) do: [:typeName | names addAll: (policy allowed: typeName)].
    run at: 'select' put: (_PBNames sorted: names asArray)].
  use := aggregate isNil ifTrue: [selection] ifFalse: [nil].
  units := OrderedCollection new.
  answer := self class scrubbed: 'the query' do: [
    | engineAnswer |
    engineAnswer := s query: run members: true selection: use policy: policy units: isChecked not.
    units addAll: ((engineAnswer at: 'diagnostics' ifAbsent: [#()]) select: [:finding |
      (finding at: 'code') = 'mixed_units' and: [(policy withholdsElementOf: finding) not]]).
    self _answer: engineAnswer tree: tree policy: policy definitions: (self _definitionScreen: s policy: policy)].
  warnings addAll: units.
  (found notEmpty or: [warnings notEmpty]) ifTrue: [
    answer at: 'diagnostics' put: (PBSemanticJson toJson: (found notEmpty ifTrue: [found] ifFalse: [warnings asArray]))].
  answer at: 'trust' put: (self _trust: reference checked: isChecked).
  ^ answer.

"The engine's answer as the agent receives it (rc6's _answer)."
PBAgentRead >> _answer: anAnswer tree: aTree policy: aPolicy definitions: aScreenBlock
  | rows out caveats |
  (aTree at: 'aggregate' ifAbsent: [nil]) notNil
    ifTrue: [rows := PBSemanticJson toJson: (anAnswer at: 'rows')]
    ifFalse: [
      rows := (anAnswer at: 'rows') asArray with: (anAnswer at: 'members') asArray collect: [:values :version |
        | row shown |
        shown := PBItemMap new.
        (PBItemMap keysOf: values) do: [:name | shown at: name put: (self class value: (values at: name) policy: aPolicy)].
        row := PBItemMap new.
        row at: 'entity' put: (version entity isNil ifTrue: [nil] ifFalse: [self class _map: { 'cell' -> version entity name }]);
          at: 'type_name' put: (self class storedType: version record);
          at: 'values' put: shown.
        row]].
  out := PBItemMap new.
  out at: 'rows' put: rows;
    at: 'explain' put: (PBSemanticJson toJson: (anAnswer at: 'explain'));
    at: 'version' put: (PBSemanticJson toJson: (anAnswer at: 'version'));
    at: 'query' put: (PBSemanticJson toJson: aTree);
    at: 'terms' put: (PBSemanticJson toJson: ((anAnswer at: 'terms') collect: [:term | aPolicy term: term])).
  caveats := self class caveats: (anAnswer at: 'caveats' ifAbsent: [#()]) policy: aPolicy definitions: aScreenBlock.
  caveats isEmpty ifFalse: [out at: 'caveats' put: caveats].
  ^ out.

"A row's value (rc6's _value): its PBSemanticJson form, except that a version-bound role shows the version it binds,
 {entity: {cell}, version: {type_name, values}}, its values withheld as a row's are."
PBAgentRead class >> value: aValue policy: aPolicy
  | record typeName values |
  (PBSemanticJson _isBound: aValue) ifFalse: [^ PBSemanticJson toJson: aValue].
  record := aValue at: 'version'.
  typeName := self storedType: record.
  values := PBItemMap new.
  (PBSemanticJson _ownNamesOf: record) do: [:name |
    (aPolicy withheld: typeName steps: { name }) ifFalse: [values at: name put: (PBSemanticJson toJson: (record at: name))]].
  ^ self _map: {
    'entity' -> (self _map: { 'cell' -> (aValue at: 'entity') name }).
    'version' -> (self _map: { 'type_name' -> typeName. 'values' -> values }) }.

"The caveats an agent may read (rc6's _caveats): a rule caveat only when the rule reads nothing withheld, a
 definition_changed one as aScreenBlock makes it (dropped without one), skipped_unknown and valid_time_unrestricted
 as they are, any other dropped (fail closed)."
PBAgentRead class >> caveats: aCaveats policy: aPolicy definitions: aScreenBlockOrNil
  | out |
  out := OrderedCollection new.
  aCaveats do: [:caveat |
    | keep |
    keep := (caveat includesKey: 'rule')
      ifTrue: [(aPolicy ruleWithheld: (caveat at: 'rule')) ifTrue: [nil] ifFalse: [caveat]]
      ifFalse: [(caveat at: 'kind' ifAbsent: [nil]) = 'definition_changed'
        ifTrue: [aScreenBlockOrNil isNil ifTrue: [nil] ifFalse: [aScreenBlockOrNil value: caveat]]
        ifFalse: [(#('skipped_unknown' 'valid_time_unrestricted') includes: (caveat at: 'kind' ifAbsent: [nil]))
          ifTrue: [caveat]
          ifFalse: [nil]]].
    keep isNil ifFalse: [out add: (PBSemanticJson toJson: keep)]].
  ^ out asArray.

"The screen of the definition_changed caveats of one answer (rc6's _definition_screen): a block from a caveat to the
 caveat the agent receives, or nil (dropped). The model of the version a caveat's since names is the stored catalog of
 that version, the redaction of a statement judged on the current catalog's policy."
PBAgentRead >> _definitionScreen: aSession policy: aPolicy
  | state redactions |
  state := Dictionary new.
  redactions := Dictionary new.
  ^ self class definitionScreen: aPolicy
    modelAt: [:ref | self _policyModelOf: (session snapshot database snapshotAt: ref) operation: 'query']
    redaction: [:id | self _statementRedaction: id session: aSession policy: aPolicy state: state cache: redactions].

"The screen itself, over aModelBlock (from the ref of a caveat's since to the catalog model of that version, nil
 when it has none) and aRedactionBlock (from a statement id to why its content is kept from the agent, or nil). An
 element withheld now is never named; one that is current is judged at since under the name it had then (its own or
 one of its aliases), and named only when that element was not withheld then; one no longer current only when it
 existed then and was not withheld."
PBAgentRead class >> definitionScreen: aPolicy modelAt: aModelBlock redaction: aRedactionBlock
  | sincePolicies |
  sincePolicies := Dictionary new.
  ^ [:caveat |
    | split typeName name withheld |
    split := self _rpartition: (caveat at: 'element').
    typeName := split first.
    name := split last.
    withheld := aPolicy policies anySatisfy: [:each | each withheld: typeName steps: { name }].
    withheld
      ifTrue: [nil]
      ifFalse: [
        | ref then current keep |
        ref := (caveat at: 'since') at: 'ref'.
        then := sincePolicies at: ref ifAbsent: [
          sincePolicies at: ref put: (PBAgentWithholding on: (aModelBlock value: ref))].
        current := (aPolicy read elementsOf: typeName) at: name ifAbsent: [nil].
        keep := current notNil
          ifTrue: [
            | earlier before |
            earlier := then elementsOf: typeName.
            before := nil.
            ({ name } , (current at: 'aliases' ifAbsent: [#()]) asArray) do: [:each |
              (before isNil and: [earlier includesKey: each]) ifTrue: [before := earlier at: each]].
            (before notNil and: [PBAgentWithholding withheldSensitivities includes: (before at: 'sensitivity' ifAbsent: [nil])])
              not]
          ifFalse: [((then elementsOf: typeName) includesKey: name) and: [(then withheld: typeName steps: { name }) not]].
        keep
          ifFalse: [nil]
          ifTrue: [
            | statements |
            statements := (caveat at: 'statements') collect: [:statement |
              | redaction copy |
              redaction := aRedactionBlock value: (statement at: 'id').
              copy := PBItemMap new.
              (PBItemMap keysOf: statement) do: [:key |
                (redaction notNil and: [key = 'reason']) ifFalse: [copy at: key put: (statement at: key)]].
              redaction isNil ifFalse: [copy at: 'redacted' put: redaction].
              copy].
            (PBItemMap keysOf: caveat) inject: PBItemMap new into: [:out :key |
              out at: key put: (key = 'statements' ifTrue: [statements asArray] ifFalse: [caveat at: key]); yourself]]]].

PBAgentRead >> _statementRedaction: anId session: aSession policy: aPolicy state: aState cache: aCache
  (aState includesKey: 'items') ifFalse: [
    | items concepts byId |
    items := aSession _statementItems.
    concepts := Dictionary new.
    byId := Dictionary new.
    items do: [:item |
      ((item at: 'kind') = 'defined_concept' and: [(item at: 'value' ifAbsent: [nil]) notNil]) ifTrue: [
        (concepts at: (item at: 'subject') ifAbsentPut: [OrderedCollection new]) add: (item at: 'value')].
      byId at: (item at: 'id') put: item].
    aState at: 'items' put: byId; at: 'concepts' put: concepts].
  ^ aCache at: anId ifAbsent: [
    | item |
    item := (aState at: 'items') at: anId ifAbsent: [nil].
    aCache at: anId put: (item isNil
      ifTrue: [self class _map: { 'not_judged' -> true }]
      ifFalse: [self class redaction: aPolicy policies last item: item concepts: (aState at: 'concepts')])].

"How the answer was produced (rc6's _trust): verified, with the statement, who accepted it and the version of that
 commit, when the tree referenced a verified query; else checked or unchecked."
PBAgentRead >> _trust: aReferenceOrNil checked: isChecked
  | item attributions |
  aReferenceOrNil isNil ifTrue: [
    ^ self class _map: { 'basis' -> (isChecked ifTrue: ['checked'] ifFalse: ['unchecked']) }].
  item := aReferenceOrNil last.
  attributions := (self _sessionOf: aReferenceOrNil first) _attributions: { item }.
  ^ self class _map: {
    'basis' -> 'verified'.
    'verified_query' -> (item at: 'id').
    'verified_by' -> (PBSemanticJson toJson: (attributions at: (item at: 'id') ifAbsent: [nil])).
    'verified_in' -> (self class _map: { 'number' -> (item at: 'transaction') }) }.
