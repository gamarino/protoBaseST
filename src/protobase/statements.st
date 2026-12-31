"-- statements.st: PBStatements, the statements about the model of a version: read, in force, composed, viewed --

Phase 3 of the rc6 parity programme, Task 9. proto_db v2.0.0rc6 keeps the statements about the model (spec section
4; decisions D74, D76, D77, D78, D110) in the root __semanticStatements, a Dictionary from statement id to a
Statement record (alias 36, PBStatement in catalog.st), and reads them in proto_db/semantic/statements.py. A version's
statements are those its root holds: every answer below is a function of the items it is given, so a reader of a
version reads that version's statements, and no state outlives a call (no cache: decision P3-13).

  PBStatements itemsIn: aSnapshotOrTransaction
      the statements of the version as items (statement_items, :1685, over the checked root, store.py
      statements_root_value): an Array of PBItemMaps, the fields each record holds in the record's field order
      (evidence an Array, qualifiers and attribution PBItemMaps, a value that refers to a record the item of that
      Extension or Migration, any other value as stored; ext left out), in the root's order. A root of another
      type, an entry that is not a Statement, a key that is not its statement's id, a malformed record and a
      supersession of a statement not written before it are PBCorruptionError with rc6's texts
  PBStatements itemsOf: aRoot       the same over a __semanticStatements value (a PBDictionary, or nil: none)
  PBStatements statementProblem: aFieldMap
      what is wrong with a Statement's fields as a stored statement, or nil (atoms.py statement_problem)
  PBStatements checkStatement: aFieldMap
      the checks rc6 makes when a Statement record is built, with its refusals (PBStatement withFields:)
  PBStatements checkSupersessions: items
      refuses a statement that supersedes one not among items or not written before it (check_supersessions)
  PBStatements inForce: items        the statements in force, as copies, in commit order (in_force, :1173)
  PBStatements qualifiedConcepts: items
      the defined concepts in force that state qualifiers, id -> subject (qualified_concepts, :1188)
  PBStatements applicable: items qualifiers: aQualifiersOrNil
      { the statements that apply in that view, in composition order. the conflicts } (applicable, :1233)
  PBStatements applicable: items subject: aSubject kind: aKind qualifiers: aQualifiersOrNil
      the same, both lists restricted to aSubject and aKind (nil: any)
  PBStatements view: items qualifiers: aQualifiersOrNil codeModel: aModelOrNil
      notes, conflicts and hidden_labels of the view, and model, the catalog composed for it, when aModelOrNil is a
      code model (view, :1296); a PBItemMap in rc6's key order
  PBStatements compose: items into: aCodeModel
  PBStatements compose: items into: aCodeModel qualifiers: aQualifiersOrNil
      the catalog model of aCodeModel with the statements that apply folded in (compose_statements, :1643):
      layer 1 the code modules, layer 2 the data_extension and data_type statements in force (data modules,
      composed as modules of their own after the code: _data_layer), layer 3 the other statements in force, each
      layer in commit order; code_entities (code_enumerations) holds the code layer when the composition differs
      from it. aCodeModel is not changed. A refusal is rc6's: PBValidationError, or PBDataLayerRefusal for the data
      layer
  PBStatements verifiedQueriesOf: aTypeName in: items
      the verified_query statements in force about aTypeName, in commit order, each {id, question, tree,
      parameters when it declares some} (session.py verified_queries, :555, and _verified_form)
  PBStatements sameValue: a with: b, plain: aValue, resolveSubject: aSubject in: anEntities,
  isDefinedConcept:, isDataDeclared:, isCatalogComputed:, isStatementId:
      the helpers of the same names (same_value, plain, resolve_subject, ...), which later tasks read through

Items are maps of the fields of a statement, as rc6's items are dicts: id, kind, subject, value, qualifiers,
status, supersedes, reason, evidence, transaction, sequence, attribution. A pending statement of a transaction has
transaction nil and orders after every stored one. Every map built here is a PBItemMap written in rc6's order
(decision P3-12), and a stable sort keeps rc6's order among statements of one commit order.

The checks of a statement before it is written are further down (phase 5, Task 13); the writes themselves
(propose, accept, replace, retract, withdraw, and the acceptance policy) are PBSemanticSession's, in semsession.st."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/codec'.
Import from: 'protobase/catalog'.
Import from: 'protobase/keys'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/catalogitems'.
Import from: 'protobase/catalogmodel'.
Import from: 'protobase/compose'.

Object subclass: #PBStatements.

"=== constants (statements.py :101-146, atoms.py :491, :536-538) ================================="

PBStatements class >> statementsRoot
  ^ '__semanticStatements'.

PBStatements class >> statuses
  ^ #('proposed' 'accepted' 'superseded' 'retracted').

"The fields of a statement, in the order of the record (ext is kept in the record, never answered)."
PBStatements class >> statementFields
  ^ PBStatement fieldOrder reject: [:name | name = 'ext'].

PBStatements class >> composedKinds
  ^ #('definition' 'pref_label' 'alt_label' 'defined_concept' 'rule_level' 'migration' 'data_extension' 'data_type').

PBStatements class >> dataKinds
  ^ #('data_extension' 'data_type').

"The kinds describe shows as notes: every kind that does not compose, but hidden_label (NOTE_KINDS)."
PBStatements class >> noteKinds
  ^ #('scope_note' 'example' 'history_note' 'editorial_note' 'value_meaning' 'not_to_confuse_with' 'mapping'
      'origin' 'verified_query' 'rule_exception').

PBStatements class >> multiValuedKinds
  ^ #('alt_label' 'hidden_label' 'example' 'not_to_confuse_with' 'mapping' 'verified_query' 'rule_exception'
      'migration' 'data_extension').

PBStatements class >> elementFields
  ^ #('attributes' 'roles' 'intents' 'constraints').

PBStatements class >> dataModulePrefix
  ^ 'data:'.

PBStatements class >> attributionFields
  ^ #('agent' 'on_behalf_of' 'activity' 'source').

"The kinds whose replacement composes at the place of the first acceptance of its chain (_COMPOSED_IN_PLACE)."
PBStatements class >> composedInPlace
  ^ #('migration' 'defined_concept').

"The catalog field each kind that sets one composes into (_SET_FIELDS)."
PBStatements class >> setFieldOf: aKind
  aKind = 'definition' ifTrue: [^ 'meaning'].
  aKind = 'pref_label' ifTrue: [^ 'label'].
  aKind = 'rule_level' ifTrue: [^ 'level'].
  ^ nil.

"=== Python's values, as the items hold them ======================================================="

PBStatements class >> _isText: aValue
  ^ PBCatalogModel _isText: aValue.

"A Python Mapping: a Dictionary (a PBItemMap included), a PBValueItemMap (a map of a verified model, decision V-30)
 or a PBFrozenDict."
PBStatements class >> _isMap: aValue
  ^ aValue isClassObject not and: [(aValue isKindOf: Dictionary)
    or: [(aValue isKindOf: PBValueItemMap) or: [aValue isKindOf: PBFrozenDict]]].

"A Python list or tuple: an Array, an OrderedCollection, a ValueSequence (a list of a verified model, decision V-30),
 a PBTuple or a PBFrozenList (never a String)."
PBStatements class >> _isSequence: aValue
  aValue isClassObject ifTrue: [^ false].
  aValue isString ifTrue: [^ false].
  ^ (aValue isKindOf: Array) or: [(aValue isKindOf: OrderedCollection)
    or: [(aValue isKindOf: ValueSequence) or: [aValue isKindOf: _PBSequence]]].

PBStatements class >> _isBool: aValue
  ^ aValue == true or: [aValue == false].

PBStatements class >> _isFalsy: aValue
  ^ PBCatalogModel _isFalsy: aValue.

PBStatements class >> _keysOf: aMap
  ^ PBItemMap keysOf: aMap.

PBStatements class >> repr: aValue
  ^ PBCatalogModel repr: aValue.

PBStatements class >> _invalid: aDetail
  ^ PBValidationError signal: 'Invalid statement: ' , aDetail.

PBStatements class >> _corrupt: aDetail
  ^ PBCorruptionError signal: 'Semantic root ' , (PBCodec _pyRepr: self statementsRoot) , ': ' , aDetail.

"aValue with every tuple a list, recursively (a map's values too, a map a PBItemMap in its order), but the operand
 of a const node, which is kept as it is (plain, :1136)."
PBStatements class >> plain: aValue
  (self _isSequence: aValue) ifTrue: [
    | items |
    items := aValue asArray.
    (items notEmpty and: [items first = 'const' and: [self _isText: items first]]) ifTrue: [
      ^ PBCatalogItems copy: items].
    ^ items collect: [:each | self plain: each]].
  (self _isMap: aValue) ifTrue: [
    | out |
    out := PBItemMap new.
    (self _keysOf: aValue) do: [:k | out at: k put: (self plain: (aValue at: k))].
    ^ out].
  ^ aValue.

"Python's a == b for the values of items: maps by their keys and values whatever the order; a list (an Array, an
 OrderedCollection, a ValueSequence or a PBFrozenList) and a tuple (a PBTuple) never equal; numbers by value (a bool as 0 or 1)."
PBStatements class >> _pyEqual: a to: b
  ((self _isMap: a) or: [self _isMap: b]) ifTrue: [
    | keys |
    ((self _isMap: a) and: [self _isMap: b]) ifFalse: [^ false].
    keys := (self _keysOf: a) asArray.
    keys size = (self _keysOf: b) asArray size ifFalse: [^ false].
    ^ keys allSatisfy: [:k | (b includesKey: k) and: [self _pyEqual: (a at: k) to: (b at: k)]]].
  ((self _isSequence: a) or: [self _isSequence: b]) ifTrue: [
    ((self _isSequence: a) and: [self _isSequence: b]) ifFalse: [^ false].
    ((a isKindOf: PBTuple) = (b isKindOf: PBTuple)) ifFalse: [^ false].
    a asArray size = b asArray size ifFalse: [^ false].
    ^ (1 to: a asArray size) allSatisfy: [:i | self _pyEqual: (a asArray at: i) to: (b asArray at: i)]].
  ((self _isNumeric: a) and: [self _isNumeric: b]) ifTrue: [
    ^ (self _numeric: a) = (self _numeric: b)].
  ^ a = b.

PBStatements class >> _isNumeric: aValue
  ^ (self _isBool: aValue) or: [aValue isClassObject not and: [aValue isNumber]].

PBStatements class >> _numeric: aValue
  aValue == true ifTrue: [^ 1].
  aValue == false ifTrue: [^ 0].
  ^ aValue.

"Whether two statement values are the same value (same_value, :1276): maps by their keys and the values under them,
 whatever the key order; sequences element by element (a tuple and a list alike); a bool only equals a bool; other
 scalars by the engine's value equality (D28, PBKeys), so 1 and the Decimal 1 are the same value."
PBStatements class >> sameValue: one with: other
  ((self _isMap: one) or: [self _isMap: other]) ifTrue: [
    | keys |
    ((self _isMap: one) and: [self _isMap: other]) ifFalse: [^ false].
    keys := (self _keysOf: one) asArray.
    (keys size = (self _keysOf: other) asArray size and: [keys allSatisfy: [:k | other includesKey: k]])
      ifFalse: [^ false].
    ^ keys allSatisfy: [:k | self sameValue: (one at: k) with: (other at: k)]].
  ((self _isSequence: one) or: [self _isSequence: other]) ifTrue: [
    ((self _isSequence: one) and: [self _isSequence: other]) ifFalse: [^ false].
    one asArray size = other asArray size ifFalse: [^ false].
    ^ (1 to: one asArray size) allSatisfy: [:i | self sameValue: (one asArray at: i) with: (other asArray at: i)]].
  ((self _isBool: one) or: [self _isBool: other]) ifTrue: [^ one == other].
  ^ [(PBKeys compare: one with: other) = 0] on: PBValidationError do: [:e | e return: one = other].

"Whether aValue has the form of a statement id: 'stmt#' and 32 lowercase hexadecimal digits (STATEMENT_ID)."
PBStatements class >> isStatementId: aValue
  (self _isText: aValue) ifFalse: [^ false].
  (aValue size = 37 and: [(aValue copyFrom: 1 to: 5) = 'stmt#']) ifFalse: [^ false].
  ^ (aValue copyFrom: 6 to: 37) allSatisfy: [:c | c isDigit or: [c >= $a and: [c <= $f]]].

"=== reading the root (statement_items, _decoded_items, :1685-1767; atoms.py :575-610, :796-808) ===="

PBStatements class >> itemsIn: aSnapshotOrTransaction
  ^ self itemsOf: (self statementsValue: (aSnapshotOrTransaction getRootObject: self statementsRoot)).

"aValue, the value of the root read from a version (nil: absent), checked: anything but a Dictionary is
 PBCorruptionError (atoms.py statements_value)."
PBStatements class >> statementsValue: aValue
  (aValue isNil or: [PBCatalogItems _is: aValue kindOf: PBDictionary]) ifTrue: [^ aValue].
  ^ self _corrupt: 'its value is a ' , (PBRegistryRoots _pyTypeName: aValue) , ', not a Dictionary'.

PBStatements class >> itemsOf: aRoot
  | out |
  aRoot isNil ifTrue: [^ #()].
  out := OrderedCollection new.
  aRoot items do: [:assoc |
    | key record fields problem item |
    key := assoc key.
    record := assoc value.
    (PBCatalogItems _is: record kindOf: PBStatement) ifFalse: [
      ^ self _corrupt: 'the entry ' , (self repr: key) , ' is a ' , (PBRegistryRoots _pyTypeName: record) , ', not a '
        , PBStatement typeName].
    fields := PBItemMap new.
    PBStatement fieldOrder do: [:name | (record hasField: name) ifTrue: [fields at: name put: (record at: name)]].
    problem := self statementProblem: fields.
    problem isNil ifFalse: [^ self _corrupt: 'the entry ' , (self repr: key) , ': ' , problem].
    key = (fields at: 'id') ifFalse: [
      ^ self _corrupt: 'the entry ' , (self repr: key) , ' holds the statement ' , (self repr: (fields at: 'id'))].
    item := PBItemMap new.
    self statementFields do: [:name |
      (fields includesKey: name) ifTrue: [
        | value |
        value := fields at: name.
        name = 'evidence'
          ifTrue: [value := value asArray]
          ifFalse: [
            (name = 'qualifiers' or: [name = 'attribution'])
              ifTrue: [value := self _dictOf: value]
              ifFalse: [
                (name = 'value' and: [value isClassObject not and: [value isKindOf: PBAtom]]) ifTrue: [
                  value := PBCatalogItems recordItem: value
                    path: self statementsRoot , '[' , (self repr: key) , '].value']]].
        item at: name put: value]].
    out add: item].
  self checkSupersessions: out.
  ^ out asArray.

"dict(aMap): a PBItemMap of aMap's entries in its order."
PBStatements class >> _dictOf: aMap
  | out |
  out := PBItemMap new.
  (self _keysOf: aMap) do: [:k | out at: k put: (aMap at: k)].
  ^ out.

"What is wrong with aFieldMap (a Statement's fields by name) as a stored statement, or nil: the structure only
 (atoms.py statement_problem, :575-610)."
PBStatements class >> statementProblem: aFieldMap
  | missing id supersedes reason evidence attribution |
  missing := PBStatement requiredFields reject: [:name | aFieldMap includesKey: name].
  missing isEmpty ifFalse: [^ 'it lacks the required fields ' , (self repr: missing asArray)].
  id := aFieldMap at: 'id'.
  (self isStatementId: id) ifFalse: [^ 'id is ' , (self repr: id) , ', not ''stmt#'' and 32 hexadecimal digits'].
  #('kind' 'subject') do: [:name |
    | value |
    value := aFieldMap at: name.
    ((self _isText: value) and: [value notEmpty]) ifFalse: [
      ^ name , ' is ' , (self repr: value) , ', not a non-empty str']].
  ((self _isText: (aFieldMap at: 'status')) and: [self statuses includes: (aFieldMap at: 'status')]) ifFalse: [
    ^ 'status is ' , (self repr: (aFieldMap at: 'status')) , ', not one of ' , (self repr: self statuses)].
  supersedes := aFieldMap at: 'supersedes' ifAbsent: [nil].
  (supersedes notNil and: [(self isStatementId: supersedes) not]) ifTrue: [
    ^ 'supersedes is ' , (self repr: supersedes) , ', not a statement id'].
  reason := aFieldMap at: 'reason' ifAbsent: [nil].
  (reason notNil and: [(self _isText: reason) not]) ifTrue: [
    ^ 'reason is a ' , (PBRegistryRoots _pyTypeName: reason) , ', not a str'].
  evidence := aFieldMap at: 'evidence' ifAbsent: [PBTuple withAll: #()].
  ((evidence isClassObject not and: [evidence isKindOf: PBTuple])
      and: [evidence asArray allSatisfy: [:ref | self _isText: ref]]) ifFalse: [
    ^ 'evidence is not a tuple of str'].
  #('qualifiers' 'ext') do: [:name |
    | value |
    value := aFieldMap at: name ifAbsent: [PBItemMap new].
    ((self _isMap: value) and: [(self _keysOf: value) allSatisfy: [:k | self _isText: k]]) ifFalse: [
      ^ name , ' is not a map from str to a value']].
  #('transaction' 'sequence') do: [:name |
    | value |
    value := aFieldMap at: name.
    ((self _isBool: value) not and: [value isClassObject not and: [value isInteger and: [value >= 0]]]) ifFalse: [
      ^ name , ' is ' , (self repr: value) , ', not a non-negative int']].
  attribution := aFieldMap at: 'attribution' ifAbsent: [nil].
  attribution notNil ifTrue: [
    (self _isMap: attribution) ifFalse: [^ 'attribution is malformed: not a map'].
    attribution isEmpty ifFalse: [
      | problem |
      problem := self attributionProblem: attribution.
      problem isNil ifFalse: [^ 'attribution is malformed: ' , problem]]].
  ^ nil.

"The checks rc6 makes when a Statement record is built (Statement.__init__ over _CatalogRecord.__init__), in its
 order: a field map naming a field the record does not have is PBValidationError '<type name> has no fields
 [...]; its fields are [...]' (the unknown names sorted by code point), one that lacks a required field is
 PBValidationError '<type name> lacks the required fields [...]', and one statementProblem: refuses is
 PBValidationError 'Invalid statement: <problem>'. Answers aFieldMap. The checks are the constructor's
 (PBStatement withFields:, catalog.st); the record it builds is dropped."
PBStatements class >> checkStatement: aFieldMap
  PBStatement withFields: aFieldMap.
  ^ aFieldMap.

"What is wrong with aValue as the fields of an Attribution, or nil (atoms.py attribution_problem, :518-532):
 the one check, PBAttribution class >> problemOf: (attribution.st)."
PBStatements class >> attributionProblem: aValue
  ^ PBAttribution problemOf: aValue.

"Refuse a statement of items that supersedes a statement which is not among items or was not written before it
 (check_supersessions, :1770)."
PBStatements class >> checkSupersessions: items
  | order |
  order := Dictionary new.
  items do: [:item | order at: (item at: 'id') put: (self _order: item)].
  items do: [:item |
    | target |
    target := item at: 'supersedes' ifAbsent: [nil].
    (target notNil and: [(order includesKey: target) not
        or: [(self _compare: (order at: target) with: (order at: (item at: 'id'))) >= 0]]) ifTrue: [
      ^ self _corrupt: 'the statement ' , (self repr: (item at: 'id')) , ' supersedes ' , (self repr: target)
        , ', which is not a statement written before it']].
  ^ nil.

"=== commit order and the in-force set (:1151-1231) ================================================"

"The commit order of anItem: { pending. transaction or 0. sequence } (_order: a pending statement, transaction
 nil, orders after every stored one, by its position)."
PBStatements class >> _order: anItem
  | transaction |
  transaction := anItem at: 'transaction' ifAbsent: [nil].
  ^ { transaction isNil. transaction isNil ifTrue: [0] ifFalse: [transaction]. anItem at: 'sequence' }.

"-1, 0 or 1: Python's comparison of two sort keys (Arrays compared item by item, false before true)."
PBStatements class >> _compare: a with: b
  ((a isKindOf: Array) and: [b isKindOf: Array]) ifTrue: [
    1 to: (a size min: b size) do: [:i |
      | c |
      c := self _compare: (a at: i) with: (b at: i).
      c = 0 ifFalse: [^ c]].
    ^ (a size - b size) sign].
  (a == b or: [a = b]) ifTrue: [^ 0].
  ^ (self _numeric: a) < (self _numeric: b) ifTrue: [-1] ifFalse: [1].

"aCollection sorted by the keys aBlock gives, stably (Python's sorted: equal keys keep their order)."
PBStatements class >> _sorted: aCollection by: aBlock
  | decorated |
  decorated := (1 to: aCollection size) asArray collect: [:i |
    { aBlock value: (aCollection at: i). i. aCollection at: i }].
  ^ ((decorated asSortedCollection: [:x :y |
      | c |
      c := self _compare: x first with: y first.
      c < 0 or: [c = 0 and: [(x at: 2) <= (y at: 2)]]]) asArray) collect: [:each | each at: 3].

"Whether aCloser retires the statement it supersedes: a retraction or a withdrawal always does; an acceptance or
 a replacement unless it was itself retracted (_retires, :1161)."
PBStatements class >> _retires: aCloser closers: aClosers
  (#('retracted' 'superseded') includes: (aCloser at: 'status')) ifTrue: [^ true].
  ^ (aCloser at: 'status') = 'accepted' and: [
    ((aClosers at: (aCloser at: 'id') ifAbsent: [#()]) anySatisfy: [:later |
      #('retracted' 'superseded') includes: (later at: 'status')]) not].

PBStatements class >> inForce: items
  | ordered closers |
  ordered := self _sorted: items asArray by: [:item | self _order: item].
  closers := Dictionary new.
  ordered do: [:item |
    | target |
    target := item at: 'supersedes' ifAbsent: [nil].
    target notNil ifTrue: [(closers at: target ifAbsentPut: [OrderedCollection new]) add: item]].
  ^ (ordered select: [:item |
      (item at: 'status') = 'accepted' and: [
        ((closers at: (item at: 'id') ifAbsent: [#()]) anySatisfy: [:closer | self _retires: closer closers: closers]) not]])
    collect: [:item | item copy].

PBStatements class >> qualifiedConcepts: items
  | out |
  out := PBItemMap new.
  (self inForce: items) do: [:item |
    ((item at: 'kind') = 'defined_concept' and: [(self _isFalsy: (item at: 'qualifiers' ifAbsent: [nil])) not]) ifTrue: [
      out at: (item at: 'id') put: (item at: 'subject')]].
  ^ out.

"=== qualified views (:1198-1324) ================================================================="

"Whether a statement qualified by aScope holds in a view qualified by aGiven (_scope_applies)."
PBStatements class >> _scope: aScope appliesTo: aGiven
  ^ (self _keysOf: aScope) allSatisfy: [:key |
    (aGiven includesKey: key) and: [self _pyEqual: (self plain: (aGiven at: key)) to: (self plain: (aScope at: key))]].

"For each accepted statement of items of a kind composed in place, the commit order of the first acceptance of
 its chain (_first_acceptances, :1211)."
PBStatements class >> _firstAcceptances: items
  | byId out |
  byId := Dictionary new.
  items do: [:item | byId at: (item at: 'id') put: item].
  out := Dictionary new.
  items do: [:item |
    ((self composedInPlace includes: (item at: 'kind')) and: [(item at: 'status') = 'accepted']) ifTrue: [
      | first |
      first := item.
      [| previous |
        previous := (first at: 'supersedes' ifAbsent: [nil]) isNil
          ifTrue: [nil]
          ifFalse: [byId at: (first at: 'supersedes') ifAbsent: [nil]].
        (previous notNil and: [(previous at: 'status') = 'accepted'])
          ifTrue: [first := previous. true]
          ifFalse: [false]] whileTrue.
      out at: (item at: 'id') put: (self _order: first)]].
  ^ out.

PBStatements class >> applicable: items qualifiers: aQualifiers
  | all forced given origins scoped groups pairs dropped conflicts |
  all := items asArray.
  forced := self inForce: all.
  given := aQualifiers isNil ifTrue: [PBItemMap new] ifFalse: [aQualifiers].
  origins := self _firstAcceptances: all.
  scoped := forced select: [:item |
    | scope |
    scope := item at: 'qualifiers' ifAbsent: [nil].
    (self _isFalsy: scope) or: [given isEmpty not and: [self _scope: scope appliesTo: given]]].
  scoped := self _sorted: scoped by: [:item |
    | scope |
    scope := item at: 'qualifiers' ifAbsent: [nil].
    { scope isNil ifTrue: [0] ifFalse: [(self _keysOf: scope) size].
      origins at: (item at: 'id') ifAbsent: [self _order: item] }].
  groups := Dictionary new.
  pairs := OrderedCollection new.
  scoped do: [:item |
    (self multiValuedKinds includes: (item at: 'kind')) ifFalse: [
      | key levels level scope |
      key := { item at: 'subject'. item at: 'kind' }.
      levels := groups at: key ifAbsent: [
        pairs add: key.
        groups at: key put: PBItemMap new].
      scope := item at: 'qualifiers' ifAbsent: [nil].
      level := scope isNil ifTrue: [0] ifFalse: [(self _keysOf: scope) size].
      (levels at: level ifAbsentPut: [OrderedCollection new]) add: item]].
  dropped := Set new.
  conflicts := OrderedCollection new.
  pairs do: [:key |
    | levels settled |
    levels := groups at: key.
    settled := false.
    ((levels keys asSortedCollection: [:a :b | a >= b]) asArray) do: [:level |
      | members agree |
      members := (levels at: level) asArray.
      agree := (members allButFirst anySatisfy: [:item |
        (self sameValue: (members first at: 'value' ifAbsent: [nil]) with: (item at: 'value' ifAbsent: [nil])) not]) not.
      agree
        ifTrue: [settled := true]
        ifFalse: [
          members do: [:item | dropped add: (item at: 'id')].
          settled ifFalse: [
            conflicts add: (PBItemMap new
              at: 'subject' put: key first; at: 'kind' put: key last;
              at: 'statements' put: (members collect: [:item | item at: 'id']);
              yourself)]]]].
  ^ { (scoped reject: [:item | dropped includes: (item at: 'id')]) asArray. conflicts asArray }.

"applicable:qualifiers:, both its statements and its conflicts restricted to aSubject and aKind (nil: any)."
PBStatements class >> applicable: items subject: aSubject kind: aKind qualifiers: aQualifiers
  | found about |
  found := self applicable: items qualifiers: aQualifiers.
  about := [:each | (aSubject isNil or: [(each at: 'subject') = aSubject]) and: [aKind isNil or: [(each at: 'kind') = aKind]]].
  ^ { found first select: about. found last select: about }.

PBStatements class >> view: items qualifiers: aQualifiers codeModel: aCodeModel
  | found notes hidden out |
  found := self applicable: items qualifiers: aQualifiers.
  notes := PBItemMap new.
  hidden := PBItemMap new.
  found first do: [:statement |
    | kind value subject |
    kind := statement at: 'kind'.
    subject := statement at: 'subject'.
    value := self plain: (statement at: 'value' ifAbsent: [nil]).
    kind = 'hidden_label'
      ifTrue: [
        | texts |
        texts := hidden at: subject ifAbsent: [#()].
        value do: [:text | (texts includes: text) ifFalse: [texts := texts copyWith: text]].
        hidden at: subject put: texts]
      ifFalse: [
        (self noteKinds includes: kind) ifTrue: [
          | kinds |
          kinds := notes at: subject ifAbsentPut: [PBItemMap new].
          (self multiValuedKinds includes: kind)
            ifTrue: [
              | values |
              values := kinds at: kind ifAbsent: [#()].
              (values anySatisfy: [:kept | self sameValue: value with: kept]) ifFalse: [values := values copyWith: value].
              kinds at: kind put: values]
            ifFalse: [kinds at: kind put: value]]]].
  out := PBItemMap new.
  out at: 'notes' put: notes; at: 'conflicts' put: found last; at: 'hidden_labels' put: hidden.
  aCodeModel isNil ifFalse: [out at: 'model' put: (self _composed: aCodeModel statements: found first)].
  ^ out.

"The verified_query statements in force about aTypeName, in commit order: {id, question, tree, parameters when
 it declares some} (session.py verified_queries and _verified_form, :1247)."
PBStatements class >> verifiedQueriesOf: aTypeName in: items
  ^ ((self inForce: items) select: [:item |
      (item at: 'kind') = 'verified_query' and: [(item at: 'subject') = aTypeName]])
    collect: [:item |
      | value out |
      value := self plain: (item at: 'value').
      out := PBItemMap new.
      out at: 'id' put: (item at: 'id'); at: 'question' put: (value at: 'question'); at: 'tree' put: (value at: 'tree').
      (self _isFalsy: (value at: 'parameters' ifAbsent: [nil])) ifFalse: [
        out at: 'parameters' put: (self _dictOf: (value at: 'parameters'))].
      out].

"=== subjects (:156-208) ========================================================================="

"{ type name. element field or nil. element name or nil } of aSubject in anEntities (resolve_subject, :156): a
 type, or an element of one looked up in its attributes, roles, intents and constraints, then by the aliases a
 rename left (the element's current name answered); nil when the model has no such element."
PBStatements class >> resolveSubject: aSubject in: anEntities
  | dot typeName name entity |
  (anEntities includesKey: aSubject) ifTrue: [^ { aSubject. nil. nil }].
  dot := (aSubject size to: 1 by: -1) detect: [:i | (aSubject at: i) = $.] ifNone: [0].
  dot = 0 ifTrue: [^ nil].
  typeName := aSubject copyFrom: 1 to: dot - 1.
  name := aSubject copyFrom: dot + 1 to: aSubject size.
  entity := anEntities at: typeName ifAbsent: [nil].
  (entity isNil or: [name isEmpty]) ifTrue: [^ nil].
  self elementFields do: [:field |
    ((entity at: field ifAbsent: [#()]) anySatisfy: [:element | (element at: 'name') = name]) ifTrue: [
      ^ { typeName. field. name }]].
  self elementFields do: [:field |
    (entity at: field ifAbsent: [#()]) do: [:element |
      ((element at: 'aliases' ifAbsent: [#()]) includes: name) ifTrue: [^ { typeName. field. element at: 'name' }]]].
  ^ nil.

PBStatements class >> _elementOf: anEntities resolved: aResolved
  (aResolved at: 2) isNil ifTrue: [^ anEntities at: aResolved first].
  ^ ((anEntities at: aResolved first) at: (aResolved at: 2)) detect: [:element | (element at: 'name') = aResolved last].

"Whether the composed element is a defined concept: a computed attribute whose provenance holds statement ids only."
PBStatements class >> isDefinedConcept: anElement
  | provenance |
  provenance := anElement at: 'provenance' ifAbsent: [nil].
  ^ ((anElement at: 'kind' ifAbsent: [nil]) = 'computed' and: [(self _isFalsy: provenance) not])
    and: [provenance asArray allSatisfy: [:origin | self isStatementId: origin]].

"Whether the composed element was declared by a data module: its provenance starts with data:<module>."
PBStatements class >> isDataDeclared: anElement
  | provenance |
  provenance := anElement at: 'provenance' ifAbsent: [nil].
  ^ (self _isFalsy: provenance) not
    and: [(self _isText: provenance asArray first) and: [provenance asArray first beginsWith: self dataModulePrefix]].

PBStatements class >> isCatalogComputed: anElement
  ^ (anElement at: 'kind' ifAbsent: [nil]) = 'computed'
    and: [(self isDefinedConcept: anElement) or: [self isDataDeclared: anElement]].

"=== the composition (:1326-1652) =================================================================="

PBStatements class >> compose: items into: aCodeModel
  ^ self compose: items into: aCodeModel qualifiers: nil.

PBStatements class >> compose: items into: aCodeModel qualifiers: aQualifiers
  ^ self _composed: aCodeModel statements: (self applicable: items qualifiers: aQualifiers) first.

"The catalog model of aCodeModel with aStatements (applicable, in composition order) folded in (_composed, :1620)."
PBStatements class >> _composed: aCodeModel statements: aStatements
  | model codeEntities codeEnumerations extensions entities precedence |
  model := PBItemMap new.
  (self _keysOf: aCodeModel) do: [:key |
    (#('code_entities' 'code_enumerations') includes: key) ifFalse: [
      model at: key put: (PBCatalogItems copy: (aCodeModel at: key))]].
  codeEntities := model at: 'entities'.
  codeEnumerations := model at: 'enumerations' ifAbsent: [nil].
  extensions := aStatements select: [:statement | self dataKinds includes: (statement at: 'kind')].
  entities := extensions isEmpty
    ifTrue: [PBCatalogItems copy: codeEntities]
    ifFalse: [self _dataLayer: model extensions: extensions].
  precedence := _PBStatementPrecedence model: model entities: entities statements: aStatements
    enumerations: ((self _isFalsy: codeEnumerations)
      ifTrue: [PBItemMap new]
      ifFalse: [PBCatalogItems copy: codeEnumerations]).
  aStatements do: [:statement |
    | kind |
    kind := statement at: 'kind'.
    kind = 'definition' ifTrue: [self _composeDefinition: entities statement: statement precedence: precedence].
    kind = 'pref_label' ifTrue: [self _composePrefLabel: entities statement: statement precedence: precedence].
    kind = 'alt_label' ifTrue: [self _composeAltLabel: entities statement: statement precedence: precedence].
    kind = 'defined_concept' ifTrue: [self _composeDefinedConcept: entities statement: statement precedence: precedence].
    kind = 'rule_level' ifTrue: [self _composeRuleLevel: entities statement: statement precedence: precedence].
    kind = 'migration' ifTrue: [self _composeMigration: entities statement: statement precedence: precedence]].
  (self _pyEqual: entities to: codeEntities) ifFalse: [
    model at: 'entities' put: entities.
    model at: 'code_entities' put: codeEntities].
  ((self _isFalsy: codeEnumerations) not and: [(self _pyEqual: precedence enumerations to: codeEnumerations) not])
    ifTrue: [
      model at: 'enumerations' put: precedence enumerations.
      model at: 'code_enumerations' put: codeEnumerations].
  ^ model.

"The text a definition composes: its und text, else the text of the smallest language tag (_text)."
PBStatements class >> _text: aValue
  (aValue includesKey: 'und') ifTrue: [^ aValue at: 'und'].
  ^ aValue at: (_PBNames sorted: (self _keysOf: aValue) asArray) first.

PBStatements class >> _joined: anItem id: aStatementId
  | provenance |
  provenance := anItem at: 'provenance' ifAbsent: [nil].
  provenance isNil ifTrue: [^ anItem at: 'provenance' put: { aStatementId }].
  (provenance asArray includes: aStatementId) ifFalse: [
    anItem at: 'provenance' put: (provenance asArray copyWith: aStatementId)].

PBStatements class >> namespaceOf: aField
  ^ aField = 'constraints' ifTrue: ['constraint'] ifFalse: ['element'].

PBStatements class >> _checkLanguageMap: aKind value: aValue
  ((self _isMap: aValue) and: [aValue isEmpty not]) ifFalse: [
    ^ self _invalid: 'the value of a ' , (self repr: aKind)
      , ' statement is a non-empty map from language tag to text, not ' , (self repr: aValue)].
  (self _keysOf: aValue) do: [:tag |
    | text |
    text := aValue at: tag.
    (((self _isText: tag) and: [tag notEmpty]) and: [(self _isText: text) and: [text notEmpty]]) ifFalse: [
      ^ self _invalid: 'the value of a ' , (self repr: aKind) , ' statement maps a language tag to its text; '
        , (self repr: tag) , ': ' , (self repr: text) , ' is not one']].

PBStatements class >> _notAnElement: aStatement
  ^ PBValidationError signal: 'The statement ' , (aStatement at: 'id') , ' is about '
    , (self repr: (aStatement at: 'subject')) , ', which is not an element of the model'.

"The composed items aStatement composes into: the type's entity, or the element and the copies of it in the
 subject type's subtypes it reaches (_targets, :1395)."
PBStatements class >> _targets: anEntities statement: aStatement precedence: aPrecedence field: aField
  | resolved typeName collection name namespace out |
  resolved := self resolveSubject: (aStatement at: 'subject') in: anEntities.
  resolved isNil ifTrue: [^ self _notAnElement: aStatement].
  typeName := resolved first.
  collection := resolved at: 2.
  name := resolved last.
  collection isNil ifTrue: [^ { anEntities at: typeName }].
  namespace := self namespaceOf: collection.
  out := OrderedCollection new.
  anEntities keysAndValuesDo: [:owner :entity |
    (entity at: collection ifAbsent: [#()]) do: [:element |
      ((element at: 'name') = name
          and: [aPrecedence reaches: aField type: typeName namespace: namespace name: name owner: owner]) ifTrue: [
        out add: element]]].
  ^ out asArray.

PBStatements class >> _composeDefinition: anEntities statement: aStatement precedence: aPrecedence
  | targets text |
  targets := self _targets: anEntities statement: aStatement precedence: aPrecedence field: 'meaning'.
  self _checkLanguageMap: 'definition' value: (aStatement at: 'value' ifAbsent: [nil]).
  text := self _text: (aStatement at: 'value').
  targets do: [:target |
    target at: 'meaning' put: text.
    self _joined: target id: (aStatement at: 'id')].

PBStatements class >> _labelled: anEntities statement: aStatement precedence: aPrecedence field: aField
  | resolved |
  resolved := self resolveSubject: (aStatement at: 'subject') in: anEntities.
  (resolved notNil and: [#('intents' 'constraints') includes: (resolved at: 2)]) ifTrue: [
    ^ PBValidationError signal: 'The statement ' , (aStatement at: 'id') , ' labels '
      , (self repr: (aStatement at: 'subject')) , ', which has no label'].
  ^ self _targets: anEntities statement: aStatement precedence: aPrecedence field: aField.

PBStatements class >> _composePrefLabel: anEntities statement: aStatement precedence: aPrecedence
  | value |
  self _checkLanguageMap: 'pref_label' value: (aStatement at: 'value' ifAbsent: [nil]).
  value := aStatement at: 'value'.
  (self _labelled: anEntities statement: aStatement precedence: aPrecedence field: 'label') do: [:target |
    | label |
    label := PBItemMap new.
    (target at: 'label' ifAbsent: [nil]) isNil ifFalse: [
      (self _keysOf: (target at: 'label')) do: [:tag | label at: tag put: ((target at: 'label') at: tag)]].
    (self _keysOf: value) do: [:tag | label at: tag put: (value at: tag)].
    target at: 'label' put: label.
    self _joined: target id: (aStatement at: 'id')].

PBStatements class >> _composeAltLabel: anEntities statement: aStatement precedence: aPrecedence
  | value texts |
  self _checkLanguageMap: 'alt_label' value: (aStatement at: 'value' ifAbsent: [nil]).
  value := aStatement at: 'value'.
  texts := (_PBNames sorted: (self _keysOf: value) asArray) collect: [:tag | value at: tag].
  (self _labelled: anEntities statement: aStatement precedence: aPrecedence field: nil) do: [:target |
    | synonyms |
    synonyms := (target at: 'synonyms' ifAbsent: [#()]) asArray.
    texts do: [:text | (synonyms includes: text) ifFalse: [synonyms := synonyms copyWith: text]].
    target at: 'synonyms' put: synonyms.
    self _joined: target id: (aStatement at: 'id')].

"A defined_concept of Type.name adds the computed attribute name to Type and its subtypes, replacing a defined
 concept of that name; a type where a module declares the name keeps the module's element (:1451)."
PBStatements class >> _composeDefinedConcept: anEntities statement: aStatement precedence: aPrecedence
  | subject dot typeName name ast |
  subject := aStatement at: 'subject'.
  dot := (subject size to: 1 by: -1) detect: [:i | (subject at: i) = $.] ifNone: [0].
  typeName := dot = 0 ifTrue: [''] ifFalse: [subject copyFrom: 1 to: dot - 1].
  name := subject copyFrom: dot + 1 to: subject size.
  (anEntities includesKey: typeName) ifFalse: [
    ^ PBValidationError signal: 'The statement ' , (aStatement at: 'id') , ' is about ' , (self repr: subject)
      , ', whose type is not in the model'].
  ast := self plain: (aStatement at: 'value' ifAbsent: [nil]).
  (self _subtypes: typeName in: anEntities) do: [:owner |
    | entity held |
    entity := anEntities at: owner.
    held := self elementFields inject: OrderedCollection new into: [:all :field |
      all addAll: ((entity at: field ifAbsent: [#()]) select: [:e | (e at: 'name') = name]); yourself].
    (held anySatisfy: [:e | (self isDefinedConcept: e) not]) ifFalse: [
      | element |
      element := PBItemMap new.
      element at: 'name' put: name; at: 'kind' put: 'computed';
        at: 'expression' put: (PBItemMap new at: 'ast' put: (PBCatalogItems copy: ast); yourself);
        at: 'provenance' put: { aStatement at: 'id' }.
      owner = typeName ifFalse: [element at: 'inherited_from' put: typeName].
      entity at: 'attributes'
        put: (((entity at: 'attributes' ifAbsent: [#()]) asArray reject: [:e | (e at: 'name') = name]) copyWith: element)]].

PBStatements class >> _composeRuleLevel: anEntities statement: aStatement precedence: aPrecedence
  | value |
  value := aStatement at: 'value' ifAbsent: [nil].
  ((self _isText: value) and: [PBCatalogModel ruleLevels includes: value]) ifFalse: [
    ^ self _invalid: 'the value of a ''rule_level'' statement is one of ' , (self repr: PBCatalogModel ruleLevels)
      , ', not ' , (self repr: value)].
  (self _targets: anEntities statement: aStatement precedence: aPrecedence field: 'level') do: [:target |
    (target includesKey: 'scope') ifFalse: [
      ^ PBValidationError signal: 'The statement ' , (aStatement at: 'id') , ' sets the level of '
        , (self repr: (aStatement at: 'subject')) , ', which is not a rule'].
    (target at: 'enforced' ifAbsent: [true]) == false ifTrue: [
      target at: 'level' put: value.
      self _joined: target id: (aStatement at: 'id')]].

"The type and its subtypes in anEntities, sorted (sorted(subtypes(...)))."
PBStatements class >> _subtypes: aTypeName in: anEntities
  ^ _PBNames sorted: (PBComposition subtypesOf: aTypeName in: (PBItemMap new at: 'entities' put: anEntities; yourself))
    asArray.

PBStatements class >> _linearization: aTypeName in: anEntities
  ^ PBComposition linearizationOf: aTypeName in: (PBItemMap new at: 'entities' put: anEntities; yourself).

"A migration composes the change it states into its subject and the copies of it its subtypes inherit
 (_compose_migration, :1493; D78, D82, D84)."
PBStatements class >> _composeMigration: anEntities statement: aStatement precedence: aPrecedence
  | value resolved typeName collection name op to id |
  value := aStatement at: 'value' ifAbsent: [nil].
  id := aStatement at: 'id'.
  (((value isKindOf: Dictionary) and: [value isClassObject not]) and: [
      #('rename' 'change_type' 'retire' 'relax' 'tighten' 'attribute_to_role' 'relation_to_relationship'
        'promote_note') includes: (value at: 'op' ifAbsent: [nil])]) ifFalse: [
    ^ PBValidationError signal: 'The statement ' , id , ' states a migration this revision does not compose: '
      , (self repr: value)].
  resolved := self resolveSubject: (aStatement at: 'subject') in: anEntities.
  resolved isNil ifTrue: [^ self _notAnElement: aStatement].
  typeName := resolved first.
  collection := resolved at: 2.
  name := resolved last.
  op := value at: 'op'.
  collection isNil ifTrue: [
    op = 'tighten' ifTrue: [
      #('abstract' 'complete') do: [:key |
        ((value at: 'to') at: key ifAbsent: [nil]) == true ifTrue: [(anEntities at: typeName) at: key put: true]].
      ((value at: 'to') at: 'key_enforced' ifAbsent: [nil]) == true ifTrue: [
        (self _subtypesSet: typeName in: anEntities) do: [:each |
          (self _isFalsy: ((anEntities at: each) at: 'key' ifAbsent: [nil])) ifFalse: [
            (anEntities at: each) at: 'key_enforced' put: true]]].
      ^ nil].
    op = 'retire' ifFalse: [
      ^ PBValidationError signal: 'The statement ' , id , ' states a ' , (self repr: op) , ' of the type '
        , (self repr: typeName)].
    (anEntities at: typeName) at: 'retired' put: true.
    ^ nil].
  to := value at: 'to' ifAbsent: [nil].
  (self _targets: anEntities
      statement: ((PBCatalogItems copy: aStatement) at: 'subject' put: typeName , '.' , name; yourself)
      precedence: aPrecedence field: nil) do: [:target |
    op = 'rename' ifTrue: [
      | new |
      new := to at: 'name'.
      (target at: 'name') = new ifFalse: [
        target at: 'aliases' put: ((target at: 'aliases' ifAbsent: [#()]) asArray copyWith: (target at: 'name')).
        target at: 'name' put: new.
        self _renamedInverses: anEntities type: typeName old: name new: new]].
    op = 'change_type' ifTrue: [target at: 'value_type' put: (to at: 'value_type')].
    op = 'relax' ifTrue: [
      #('required' 'cardinality' 'enforced' 'level') do: [:key |
        (to includesKey: key)
          ifTrue: [target at: key put: (PBCatalogItems copy: (to at: key))]
          ifFalse: [target removeKey: key ifAbsent: [nil]]]].
    op = 'tighten' ifTrue: [
      | from |
      from := value at: 'from' ifAbsent: [PBItemMap new].
      (to includesKey: 'target')
        ifTrue: [target at: 'cardinality' put: (to at: 'cardinality')]
        ifFalse: [
          ((self _truthy: (to at: 'value_type_enforced' ifAbsent: [nil]))
              and: [(self _truthy: (from at: 'value_type_enforced' ifAbsent: [nil])) not])
            ifTrue: [target at: 'value_type_enforced' put: true]
            ifFalse: [
              ((self _truthy: (to at: 'required' ifAbsent: [nil])) and: [(self _truthy: (from at: 'required' ifAbsent: [nil])) not])
                ifTrue: [target at: 'required' put: true]
                ifFalse: [
                  (collection = 'attributes' and: [target includesKey: 'enumeration'])
                    ifTrue: [
                      | found |
                      found := aPrecedence enumerations at: (target at: 'enumeration') ifAbsent: [nil].
                      found isNil ifTrue: [
                        ^ PBValidationError signal: 'The statement ' , id , ' enforces the enumeration '
                          , (self repr: (target at: 'enumeration')) , ', which the model does not declare'].
                      found at: 'enforced' put: true]
                    ifFalse: [
                      target removeKey: 'enforced' ifAbsent: [nil].
                      target removeKey: 'level' ifAbsent: [nil].
                      (self _truthy: (to at: 'atoms_enforced' ifAbsent: [nil])) ifTrue: [
                        target at: 'atoms_enforced' put: true]]]]]].
    op = 'relation_to_relationship' ifTrue: [
      #('target' 'inverse' 'inverse_cardinality') do: [:key | target at: key put: (to at: key)]].
    (#('rename' 'change_type' 'relax' 'tighten' 'relation_to_relationship' 'promote_note') includes: op) ifFalse: [
      target at: 'retired' put: true].
    ((to isKindOf: Dictionary) and: [(to includesKey: 'storage') and: [op ~= 'attribute_to_role']]) ifTrue: [
      target at: 'storage' put: (to at: 'storage')].
    self _joined: target id: id].
  ((op = 'tighten' and: [to includesKey: 'target']) and: [self _truthy: (to at: 'inverse' ifAbsent: [nil])]) ifTrue: [
    anEntities do: [:entity |
      ((entity at: 'attributes' ifAbsent: [#()]) asArray , (entity at: 'roles' ifAbsent: [#()]) asArray) do: [:end |
        (((end at: 'name') = (to at: 'inverse') and: [(end at: 'target' ifAbsent: [nil]) = typeName])
            and: [(end at: 'inverse' ifAbsent: [nil]) = name]) ifTrue: [
          end at: 'inverse_cardinality' put: (to at: 'cardinality')]]]].
  op = 'attribute_to_role' ifTrue: [^ self _addedRole: anEntities type: typeName role: to id: id].
  op = 'relation_to_relationship' ifTrue: [
    ((anEntities at: (to at: 'target')) at: 'roles') do: [:role |
      (role at: 'name') = (to at: 'inverse') ifTrue: [
        role at: 'inverse' put: name; at: 'inverse_cardinality' put: 'many'.
        self _joined: role id: id]]].
  ^ nil.

PBStatements class >> _truthy: aValue
  ^ (self _isFalsy: aValue) not.

PBStatements class >> _subtypesSet: aTypeName in: anEntities
  ^ PBComposition subtypesOf: aTypeName in: (PBItemMap new at: 'entities' put: anEntities; yourself).

"Add the role aRole (an attribute_to_role's to) to aTypeName's ends and an inherited copy of it to each subtype."
PBStatements class >> _addedRole: anEntities type: aTypeName role: aRole id: aStatementId
  (self _subtypes: aTypeName in: anEntities) do: [:owner |
    | element entity |
    element := PBCatalogItems copy: aRole.
    element at: 'provenance' put: { aStatementId }.
    owner = aTypeName ifFalse: [element at: 'inherited_from' put: aTypeName].
    entity := anEntities at: owner.
    entity at: 'attributes' put: ((entity at: 'attributes' ifAbsent: [#()]) asArray copyWith: element)].
  ^ nil.

"After a rename of the element anOld of aTypeName to aNew: a role whose target is the type, a supertype or a subtype
 of it and whose inverse names anOld names aNew (_renamed_inverses)."
PBStatements class >> _renamedInverses: anEntities type: aTypeName old: anOld new: aNew
  | related |
  related := (self _linearization: aTypeName in: anEntities) asSet.
  related addAll: (self _subtypesSet: aTypeName in: anEntities).
  anEntities do: [:entity |
    (entity at: 'roles' ifAbsent: [#()]) do: [:role |
      ((role at: 'inverse' ifAbsent: [nil]) = anOld and: [related includes: (role at: 'target' ifAbsent: [nil])]) ifTrue: [
        role at: 'inverse' put: aNew]]].

"=== the data layer (layer 2: data_extension and data_type statements; :562-990) ==================="

"The fields a data module changes of an element that exists already (_DESCRIPTIVE_FIELDS, D76)."
PBStatements class >> descriptiveFields
  ^ #('caveats' 'examples' 'group' 'help' 'label' 'meaning' 'order' 'synonyms').

PBStatements class >> descriptiveConstraintFields
  ^ #('meaning' 'message').

PBStatements class >> dataEntityFields
  ^ #('help' 'label' 'meaning' 'synonyms').

PBStatements class >> composedOnlyFields
  ^ #('aliases' 'inherited_from' 'provenance' 'retired' 'storage').

PBStatements class >> legacyCardinalities
  ^ #('one' 'many' '0..1' '1..*').

PBStatements class >> _dataRefusal: aStatementId value: aValue detail: aDetail newType: aBoolean
  | what |
  what := aBoolean
    ifTrue: ['the data type ' , aStatementId , ' (' , (self repr: (aValue at: 'module')) , ') '
      , (self repr: (aValue at: 'extends'))]
    ifFalse: ['the data extension ' , aStatementId , ' (' , (self repr: (aValue at: 'module')) , ') of '
      , (self repr: (aValue at: 'extends'))].
  ^ PBDataLayerRefusal signal: 'Invalid statement: ' , what , ': ' , aDetail.

"The element of aCodeEntity that anElement (an item) redefines, or nil (_declared_by_code)."
PBStatements class >> _declaredByCode: aCodeEntity element: anElement
  | fields |
  fields := (PBComposition elementType: anElement) = 'constraint'
    ifTrue: [#('constraints')]
    ifFalse: [#('attributes' 'roles' 'intents')].
  fields do: [:field |
    (aCodeEntity at: field ifAbsent: [#()]) do: [:e | (e at: 'name') = (anElement at: 'name') ifTrue: [^ e]]].
  ^ nil.

"{ element. owner } that the data item anElement of aTypeName redefines, or { nil. nil } when it is new (_existing)."
PBStatements class >> _existing: aCodeEntities known: aKnown earlier: anEarlier type: aTypeName element: anElement
  | lin namespace |
  lin := self _linearization: aTypeName in: aKnown.
  lin do: [:node |
    (aCodeEntities includesKey: node) ifTrue: [
      | code |
      code := self _declaredByCode: (aCodeEntities at: node) element: anElement.
      code isNil ifFalse: [^ { code. 'the code' }]]].
  namespace := (anElement includesKey: 'scope') ifTrue: ['constraint'] ifFalse: ['element'].
  lin do: [:node |
    | found |
    found := anEarlier at: { node. namespace. anElement at: 'name' } ifAbsent: [nil].
    found isNil ifFalse: [^ { found. 'an earlier data extension' }]].
  ^ { nil. nil }.

"What a data type may declare at the type level, against the types of layers 1 and 2 composed before it
 (_check_new_type, :774)."
PBStatements class >> _checkNewType: aCodeEntities known: aKnown id: aStatementId value: aValue
  | typeName entity code where own declared |
  typeName := aValue at: 'extends'.
  entity := aValue at: 'entity' ifAbsent: [PBItemMap new].
  (entity includesKey: 'validity') ifTrue: [
    ^ self _dataRefusal: aStatementId value: aValue
      detail: 'a data type declares no record period (validity) in this revision: a period is declared by code '
        , '(Validity), or the type is declared without one' newType: true].
  (self _keysOf: entity) do: [:field |
    ((self dataEntityFields includes: field) or: [#('kind' 'supertypes') includes: field]) ifFalse: [
      ^ self _dataRefusal: aStatementId value: aValue
        detail: 'the entity-level field ' , (self repr: field) , ' is not declared as data; a data type states its '
          , 'supertypes and the descriptive fields ' , (self repr: self dataEntityFields) newType: true]].
  (entity at: 'supertypes' ifAbsent: [#()]) do: [:supertype |
    | found |
    found := aKnown at: supertype ifAbsent: [nil].
    found isNil ifTrue: [
      ^ self _dataRefusal: aStatementId value: aValue
        detail: 'its supertype ' , (self repr: supertype) , ' is no such type of the model; a supertype is a type the '
          , 'code declares or a data type accepted before it' newType: true].
    ((found at: 'kind' ifAbsent: [nil]) = 'relationship' or: [found includesKey: 'roles']) ifTrue: [
      ^ self _dataRefusal: aStatementId value: aValue
        detail: 'its supertype ' , (self repr: supertype) , ' is a relationship; a data type is an entity type and '
          , 'specializes entity types only' newType: true]].
  code := aCodeEntities at: typeName ifAbsent: [nil].
  code isNil ifTrue: [^ nil].
  where := 'the code declares the type ' , (self repr: typeName) , ', which the stored catalog declares as data; code '
    , 'that declares a type of a data type''s name states the same type, and '.
  (code at: 'supertypes' ifAbsent: [#()]) asArray = (entity at: 'supertypes' ifAbsent: [#()]) asArray ifFalse: [
    ^ self _dataRefusal: aStatementId value: aValue
      detail: where , 'the code states the supertypes ' , (self repr: (code at: 'supertypes' ifAbsent: [#()]) asArray)
        , ', the data type ' , (self repr: (entity at: 'supertypes' ifAbsent: [#()]) asArray) newType: true].
  own := Set new.
  self elementFields do: [:field |
    (code at: field ifAbsent: [#()]) do: [:e | (e includesKey: 'inherited_from') ifFalse: [own add: (e at: 'name')]]].
  declared := ((aValue at: 'elements' ifAbsent: [#()]) collect: [:e | e at: 'name']) asSet.
  own = declared ifFalse: [
    ^ self _dataRefusal: aStatementId value: aValue
      detail: where , 'the code declares the elements ' , (self repr: (_PBNames sorted: own asArray)) , ', the data type '
        , (self repr: (_PBNames sorted: declared asArray)) newType: true].
  ^ nil.

"What a data module may declare, by the item aValue of a data extension or, aNewType, of a data type
 (_check_data_value, :816). anEarlier is updated with this one's elements."
PBStatements class >> _checkDataValue: aCodeEntities id: aStatementId value: aValue earlier: anEarlier
    known: aKnown newType: aNewType
  | typeName refused |
  typeName := aValue at: 'extends'.
  refused := [:detail |
    self _dataRefusal: aStatementId value: aValue
      detail: ((aNewType and: [aCodeEntities includesKey: typeName])
        ifTrue: ['the code declares the type ' , (self repr: typeName) , ', which the stored catalog declares as '
          , 'data, and states it otherwise (the stored catalog wins: install code that states the same type, or code '
          , 'that does not declare it): ' , detail]
        ifFalse: [detail])
      newType: aNewType].
  aNewType
    ifTrue: [self _checkNewType: aCodeEntities known: aKnown id: aStatementId value: aValue]
    ifFalse: [
      (aKnown includesKey: typeName) ifFalse: [
        ^ refused value: 'a data module extends a type of the model (a type the code declares, or a data type '
          , 'accepted before it); a new type is declared with declare_type'].
      (self _keysOf: (aValue at: 'entity' ifAbsent: [PBItemMap new])) do: [:field |
        (self dataEntityFields includes: field) ifFalse: [
          ^ refused value: 'the entity-level field ' , (self repr: field) , ' is not descriptive; a data module states '
            , (self repr: self dataEntityFields) , ' of a type']]].
  (aValue at: 'elements' ifAbsent: [#()]) do: [:element |
    | name what composed bounded found existing owner key |
    name := element at: 'name'.
    what := PBComposition elementType: element.
    composed := _PBNames sorted: (self composedOnlyFields select: [:field | element includesKey: field]).
    composed isEmpty ifFalse: [
      ^ refused value: (self repr: name) , ' states ' , (self repr: composed) , ', which only the composition writes (a '
        , 'migration''s aliases, retirement and storage key; the provenance)'].
    what = 'intent' ifTrue: [
      ^ refused value: (self repr: name) , ' is an intent: a data module declares no behaviour (an intent''s '
        , 'implementation is code)'].
    (element at: 'kind' ifAbsent: [nil]) = 'computed_stored' ifTrue: [
      ^ refused value: (self repr: name) , ' is a maintained aggregate, which code maintains at every write; a data '
        , 'module declares fields, computed attributes, roles and rules'].
    (element includesKey: 'default') ifTrue: [
      ^ refused value: (self repr: name) , ' states a default, which code resolves; a data-declared field reads None '
        , 'when absent'].
    (element includesKey: 'enumeration') ifTrue: [
      ^ refused value: (self repr: name) , ' names an enumeration: a named enumeration is declared by code, and one '
        , 'that is enforced makes the model stricter on stored data, which only an audited tighten does'].
    (element includesKey: 'transitions') ifTrue: [
      ^ refused value: (self repr: name) , ' states a lifecycle (transitions): a lifecycle is a structural rule on '
        , 'writes, declared by code'].
    bounded := #('cardinality' 'inverse_cardinality') select: [:k |
      (element includesKey: k) and: [(self legacyCardinalities includes: (element at: k)) not]].
    bounded isEmpty ifFalse: [
      ^ refused value: (self repr: name) , ' states a bound as its ' , bounded first , ' ('
        , (self repr: (element at: bounded first)) , '): a bound is declared by code, and a data-declared role is '
        , 'optional (''0..1'' or ''many'', at both ends)'].
    found := self _existing: aCodeEntities known: aKnown earlier: anEarlier type: typeName element: element.
    existing := found first.
    owner := found last.
    existing isNil
      ifTrue: [
        ((element at: 'kind' ifAbsent: [nil]) = 'computed'
            and: [(element includesKey: 'languages') or: [(element includesKey: 'expression') not]]) ifTrue: [
          ^ refused value: 'the computed attribute ' , (self repr: name) , ' states its expression, in the model''s '
            , 'language and nothing else (no code computes it)']]
      ifFalse: [
        | allowed |
        allowed := what = 'constraint' ifTrue: [self descriptiveConstraintFields] ifFalse: [self descriptiveFields].
        (self _keysOf: element) do: [:field |
          (field = 'name' or: [allowed includes: field]) ifFalse: [
            | stated default current |
            stated := element at: field.
            default := PBComposition _defaultOf: field.
            current := existing at: field ifAbsent: [default isNil ifTrue: [nil] ifFalse: [default first]].
            (((existing includesKey: field) or: [default notNil]) not
                or: [PBComposition _differs: current from: stated]) ifTrue: [
              ^ refused value: (self repr: name) , ' is declared by ' , owner , ', and a data module changes only its '
                , 'descriptive fields ' , (self repr: allowed) , ': its field ' , (self repr: field) , ' is '
                , ((((existing includesKey: field) or: [default notNil]) not)
                  ifTrue: ['not stated'] ifFalse: [self repr: current])
                , ', and the ' , (aNewType ifTrue: ['data type'] ifFalse: ['extension']) , ' states '
                , (self repr: stated)]]]].
    key := { typeName. what = 'constraint' ifTrue: ['constraint'] ifFalse: ['element']. name }.
    owner = 'the code' ifFalse: [
      | merged |
      merged := (anEarlier at: key ifAbsent: [PBItemMap new]) copy.
      (self _keysOf: element) do: [:field | merged at: field put: (element at: field)].
      anEarlier at: key put: merged]].
  ^ nil.

"_check_data_value over the data statements anExtensions, in commit order: a data type joins the types the later
 ones may extend or specialize (_checked_extensions, :899)."
PBStatements class >> _checkedExtensions: aCodeEntities statements: anExtensions
  | earlier known |
  earlier := Dictionary new.
  known := PBItemMap new.
  (self _keysOf: aCodeEntities) do: [:k | known at: k put: (aCodeEntities at: k)].
  anExtensions do: [:statement |
    | value newType |
    value := statement at: 'value'.
    newType := (statement at: 'kind') = 'data_type'.
    (newType and: [(aCodeEntities includesKey: (value at: 'extends')) not]) ifTrue: [
      | entity type |
      entity := value at: 'entity' ifAbsent: [PBItemMap new].
      type := PBItemMap new.
      type at: 'kind' put: 'entity'.
      (self _isFalsy: (entity at: 'supertypes' ifAbsent: [nil])) ifFalse: [
        type at: 'supertypes' put: (entity at: 'supertypes') asArray].
      known at: (value at: 'extends') put: type].
    self _checkDataValue: aCodeEntities id: (statement at: 'id') value: value earlier: earlier known: known
      newType: newType].
  ^ nil.

"The entities of layers 1 and 2: the code modules of aModel and the data statements anExtensions folded after
 them by the composition of modules, each as a module of its own that depends on every code module and on the
 previous one (_data_layer, :914)."
PBStatements class >> _dataLayer: aModel extensions: anExtensions
  | codeEntities modules codeNames owners previous enforcing declaring entities named |
  codeEntities := aModel at: 'entities'.
  modules := PBItemMap new.
  (self _keysOf: (aModel at: 'modules')) do: [:k | modules at: k put: ((aModel at: 'modules') at: k)].
  codeNames := _PBNames sorted: modules keys asArray.
  owners := Dictionary new.
  previous := nil.
  self _checkedExtensions: codeEntities statements: anExtensions.
  enforcing := Set new.
  declaring := Dictionary new.
  anExtensions do: [:statement |
    | value key extension module |
    value := statement at: 'value'.
    key := statement at: 'id'.
    extension := PBItemMap new.
    (self _keysOf: value) do: [:k |
      k = 'value_types_enforced' ifFalse: [extension at: k put: (PBCatalogItems copy: (value at: k))]].
    module := PBItemMap new.
    module at: 'name' put: key; at: 'version' put: '1';
      at: 'depends' put: (previous isNil ifTrue: [codeNames] ifFalse: [codeNames copyWith: previous]);
      at: 'extensions' put: { extension }.
    modules at: key put: module.
    owners at: key put: (value at: 'module').
    previous := key.
    (self _truthy: (value at: 'value_types_enforced' ifAbsent: [nil])) ifTrue: [enforcing add: key].
    (statement at: 'kind') = 'data_type' ifTrue: [declaring at: key put: (value at: 'extends')]].
  entities := [(PBComposition composeModules: modules) at: 'entities']
    on: PBValidationError do: [:e |
      ^ PBDataLayerRefusal signal: 'The data extensions in force do not compose over the code layer: ' , e messageText].
  named := [:provenance |
    | out |
    out := OrderedCollection new.
    provenance asArray do: [:origin |
      ((owners includesKey: origin) and: [(out includes: (owners at: origin)) not]) ifTrue: [out add: (owners at: origin)].
      out add: origin].
    out asArray].
  entities keysAndValuesDo: [:typeName :entity |
    entity at: 'provenance' put: (named value: (entity at: 'provenance' ifAbsent: [#()])).
    self elementFields do: [:field |
      (entity at: field ifAbsent: [#()]) do: [:element |
        | declaredBy |
        ((((element at: 'provenance') asArray anySatisfy: [:origin | enforcing includes: origin]) and: [field = 'attributes'])
            and: [(element at: 'kind' ifAbsent: ['field']) = 'field' and: [element includesKey: 'value_type']]) ifTrue: [
          element at: 'value_type_enforced' put: true].
        declaredBy := (element at: 'provenance') asArray first.
        element at: 'provenance' put: (named value: (element at: 'provenance')).
        ((self isDataDeclared: element) and: [(element includesKey: 'inherited_from') not]) ifTrue: [
          (declaring at: declaredBy ifAbsent: [nil]) = typeName ifFalse: [
            ((element includesKey: 'target') and: [#('one' '1..*') includes: (element at: 'cardinality' ifAbsent: [nil])])
              ifTrue: [
                ^ PBDataLayerRefusal signal: 'Invalid statement: the role ' , typeName , '.' , (element at: 'name')
                  , ' is declared by a data module with the cardinality ' , (self repr: (element at: 'cardinality'))
                  , ', which every stored entity of the type would break: a data-declared role is optional (''0..1'' or '
                  , '''many'', at both ends)'].
            (field = 'attributes' and: [self _truthy: (element at: 'required' ifAbsent: [nil])]) ifTrue: [
              ^ PBDataLayerRefusal signal: 'Invalid statement: ' , typeName , '.' , (element at: 'name')
                , ' is declared by a data module and required: a new field is required only through a tighten '
                , 'migration, audited over the stored data'].
            (field = 'constraints' and: [(element at: 'enforced' ifAbsent: [true]) ~~ false]) ifTrue: [
              ^ PBDataLayerRefusal signal: 'Invalid statement: the rule ' , typeName , '.' , (element at: 'name')
                , ' is declared by a data module and enforced: a rule a data module declares is operational '
                , '(enforced false); it becomes structural through a tighten migration, audited over the stored '
                , 'data']]]]]].
  ^ entities.

"=== the writes (phase 5, Task 13; statements.py :101-146 the constants, :156-334 the subjects, :358-410 the values,
 :1086 check_statement, :1655-1670 the acceptance policy) =================================================="

"Every kind of rc6's STATEMENT_KINDS (a frozenset), the kinds check_statement knows."
PBStatements class >> statementKinds
  ^ #('definition' 'scope_note' 'example' 'history_note' 'editorial_note' 'pref_label' 'alt_label' 'hidden_label'
    'value_meaning' 'not_to_confuse_with' 'mapping' 'defined_concept' 'origin' 'verified_query' 'rule_level'
    'rule_exception' 'migration' 'data_extension' 'data_type').

"The kinds whose value is a map from language tag to text (LANGUAGE_KINDS)."
PBStatements class >> languageKinds
  ^ #('definition' 'scope_note' 'example' 'history_note' 'editorial_note' 'pref_label' 'alt_label' 'hidden_label'
    'value_meaning').

PBStatements class >> labelKinds
  ^ #('pref_label' 'alt_label' 'hidden_label').

PBStatements class >> mappingRelations
  ^ #('exact' 'close' 'broader' 'narrower').

PBStatements class >> origins
  ^ #('entered' 'derived' 'imported' 'inferred').

"POLICY_REFUSAL: the text of a status change the acceptance policy refuses."
PBStatements class >> policyRefusal
  ^ 'the acceptance policy refuses this statement'.

"QUALIFIED_CONCEPT_REFUSAL (D101)."
PBStatements class >> qualifiedConceptRefusal
  ^ 'a defined concept takes no qualifiers: queries read the model without qualifiers, so no query would ever compute '
    , 'a definition scoped by them, while describe would show it as if it were in force. State the concept without '
    , 'qualifiers; when the computation differs by case, state one concept per case, each under its own name (for '
    , 'example amount_ar and amount_us); to scope what a concept means rather than how it is computed, write a '
    , 'definition or a scope note about it, which take qualifiers. A qualified defined concept already stored is '
    , 'retracted, then stated again without qualifiers.'.

"A new statement id (new_statement_id): 'stmt#' and the 32 hexadecimal digits of a fresh version-4 UUID."
PBStatements class >> newStatementId
  | out |
  out := WriteStream on: String new.
  out nextPutAll: 'stmt#'.
  _PBOidPool next do: [:byte |
    out nextPut: ('0123456789abcdef' at: byte // 16 + 1); nextPut: ('0123456789abcdef' at: byte \\ 16 + 1)].
  ^ out contents.

"check_statement (:1086): refuse (PBValidationError, rc6's texts, in rc6's order) the statement anItem (a map of its
 fields; transaction and sequence are not needed) against the composed catalog aModel: its kind is one of
 statementKinds, its subject one the kind takes (_checkSubject:kind:subject:stating:), its value of the kind's shape
 (for a proposed or accepted statement), with the defined-concept checks (no qualifiers, D101; an expression over
 the declared kinds, D90), its qualifiers a map from non-empty str, its evidence a sequence of non-empty str, its
 reason a str, and a retracted or superseded statement states a reason; a rule_level a commit checks is refused on
 a rule the commit cannot check. A data_type statement's value is checked against the stored statements and the
 module classes too (checkWrite:model:statements:directory:)."
PBStatements class >> checkWrite: anItem model: aModel
  ^ self checkWrite: anItem model: aModel statements: nil directory: nil.

"checkWrite:model:, a data_type that states a value checked with aStatements too (the items the writer sees: stored
 and its own; rc6 check_statement's statements=) and the module classes of aDirectoryOrNil (the space's module
 directory, the code agreement of decision P5-17; phase 5, Task 14)."
PBStatements class >> checkWrite: anItem model: aModel statements: aStatements directory: aDirectoryOrNil
  | kind status stating qualifiers evidence reason value |
  kind := anItem at: 'kind' ifAbsent: [nil].
  ((self _isText: kind) and: [self statementKinds includes: kind]) ifFalse: [
    ^ self _invalid: 'unknown kind ' , (self repr: kind) , '; this revision reads the kinds '
      , (self repr: (_PBNames sorted: self statementKinds))].
  status := anItem at: 'status' ifAbsent: [nil].
  ((self _isText: status) and: [self statuses includes: status]) ifFalse: [
    ^ self _invalid: 'status ' , (self repr: status) , ' is not one of ' , (self repr: self statuses)].
  stating := #('proposed' 'accepted') includes: status.
  self _checkSubject: aModel kind: kind subject: (anItem at: 'subject' ifAbsent: [nil]) stating: stating.
  qualifiers := anItem at: 'qualifiers' ifAbsent: [nil].
  stating ifTrue: [
    value := anItem at: 'value' ifAbsent: [nil].
    self _checkValue: aModel kind: kind value: value.
    kind = 'rule_level' ifTrue: [
      self _checkRuleLevelCheckable: aModel subject: (anItem at: 'subject') level: value].
    (kind = 'migration' and: [(value at: 'state') = 'declared']) ifTrue: [
      (self _isFalsy: qualifiers) ifFalse: [
        ^ self _invalid: 'a migration changes the model for every view; it takes no qualifiers'].
      PBMigrations checkDeclarable: aModel subject: (anItem at: 'subject') item: value].
    (self dataKinds includes: kind) ifTrue: [
      self _checkDataStatement: aModel item: anItem statements: aStatements directory: aDirectoryOrNil].
    (kind = 'defined_concept' and: [(self _isFalsy: qualifiers) not]) ifTrue: [
      ^ self _invalid: self qualifiedConceptRefusal].
    (kind = 'defined_concept' and: [value notNil]) ifTrue: [| subject dot |
      subject := anItem at: 'subject'.
      dot := self _lastDot: subject.
      (Smalltalk at: #PBConstraints) checkExpression: (aModel at: 'entities') type: (subject copyFrom: 1 to: dot - 1)
        name: (subject copyFrom: dot + 1 to: subject size) ast: (self plain: value) rule: false]].
  (qualifiers notNil and: [(self _isMap: qualifiers) not
      or: [(self _keysOf: qualifiers) anySatisfy: [:k | ((self _isText: k) and: [k notEmpty]) not]]]) ifTrue: [
    ^ self _invalid: 'qualifiers is a map from a non-empty str to a value, not ' , (self repr: qualifiers)].
  evidence := anItem at: 'evidence' ifAbsent: [#()].
  ((self _isSequence: evidence) not
      or: [evidence asArray anySatisfy: [:ref | ((self _isText: ref) and: [ref notEmpty]) not]]) ifTrue: [
    ^ self _invalid: 'evidence is a sequence of references, each a non-empty str'].
  reason := anItem at: 'reason' ifAbsent: [nil].
  (reason notNil and: [(self _isText: reason) not]) ifTrue: [
    ^ self _invalid: 'reason is a str, not a ' , (PBRegistryRoots _pyTypeName: reason)].
  ((#('retracted' 'superseded') includes: status) and: [self _isFalsy: reason]) ifTrue: [
    ^ self _invalid: 'a ' , status , ' statement states its reason'].
  ^ anItem.

"_check_verified_query (:472): aValue is a map {question, tree, parameters?}, its question a non-empty str, its
 parameters declared as the tree reads them (_checkParameters:), its tree without 'since' and a query
 (PBSemanticQueryEngine check:, its parameters as nil placeholders)."
PBStatements class >> _checkVerifiedQuery: aValue
  | keys tree question |
  keys := (self _isMap: aValue) ifTrue: [(self _keysOf: aValue) asArray] ifFalse: [nil].
  (keys notNil and: [((keys reject: [:k | k = 'parameters']) asSet = #('question' 'tree') asSet)
      and: [(keys reject: [:k | k = 'parameters']) size = 2]]) ifFalse: [
    ^ self _invalid: 'the value of a ''verified_query'' statement is a map {''question'': str, ''tree'': query tree, '
      , '''parameters''?: {name: value kind}}, not ' , (self repr: aValue)].
  question := aValue at: 'question'.
  ((self _isText: question) and: [question trimSeparators notEmpty]) ifFalse: [
    ^ self _invalid: 'the question of a ''verified_query'' statement is a non-empty str'].
  self _checkParameters: aValue.
  tree := aValue at: 'tree'.
  ((self _isMap: tree) and: [(self _keysOf: tree) includes: 'since']) ifTrue: [
    ^ self _invalid: 'the tree of a ''verified_query'' statement does not fix ''since'': where a series starts belongs '
      , 'to whoever runs it, so pass ''since'' with the reference ({''verified'': id, ''since'': version})'].
  [(Smalltalk at: #PBSemanticQueryEngine) check: ((Smalltalk at: #PBAgentRead) withoutParameters: (self plain: tree))]
    on: PBValidationError, PBNotSupportedError do: [:e |
      ^ self _invalid: 'the tree of a ''verified_query'' statement is a query: ' , e messageText].
  ^ self.

"_check_parameters (:447): the parameters aValue declares are a map of non-empty names to value kinds of the catalog
 (PBCatalogModel valueKinds), each read by the tree, and every parameter the tree reads is declared."
PBStatements class >> _checkParameters: aValue
  | declared names read |
  declared := aValue at: 'parameters' ifAbsent: [PBItemMap new].
  ((self _isMap: declared) and: [(self _keysOf: declared) allSatisfy: [:name | (self _isText: name) and: [name notEmpty]]])
    ifFalse: [
      ^ self _invalid: 'the parameters of a ''verified_query'' statement are a map of non-empty names to value kinds, '
        , 'not ' , (self repr: declared)].
  names := (self _keysOf: declared) asArray.
  names do: [:name | | kind |
    kind := declared at: name.
    ((self _isText: kind) and: [PBCatalogModel valueKinds includes: kind]) ifFalse: [
      ^ self _invalid: 'the kind of the parameter ' , (self repr: name) , ' is one of '
        , (self repr: PBCatalogModel valueKinds) , ', not ' , (self repr: kind)]].
  read := self queryParameters: (aValue at: 'tree').
  read do: [:name | (names includes: name) ifFalse: [
    ^ self _invalid: 'the tree of a ''verified_query'' statement reads the parameter ' , (self repr: name)
      , ', which it does not declare']].
  names do: [:name | (read includes: name) ifFalse: [
    ^ self _invalid: 'a ''verified_query'' statement declares the parameter ' , (self repr: name)
      , ', which its tree never reads']].
  ^ self.

"query_parameters (:410): the names of the parameters the query aTree reads, each node ['param', name], in tree order
 with repeats; a const operand is a value, never searched."
PBStatements class >> queryParameters: aTree
  | found stack |
  found := OrderedCollection new.
  stack := OrderedCollection with: aTree.
  [stack isEmpty] whileFalse: [| node |
    node := stack removeLast.
    (self _isMap: node)
      ifTrue: [(self _keysOf: node) asArray reverseDo: [:k | stack addLast: (node at: k)]]
      ifFalse: [((self _isSequence: node) and: [node asArray notEmpty]) ifTrue: [| items |
        items := node asArray.
        items first = 'const' ifFalse: [
          (items first = 'param' and: [items size = 2 and: [self _isText: (items at: 2)]])
            ifTrue: [found addLast: (items at: 2)]
            ifFalse: [items reverseDo: [:child | stack addLast: child]]]]]].
  ^ found asArray.

"The index of the last '.' of aString, 0 when it holds none (str.rpartition)."
PBStatements class >> _lastDot: aString
  aString size to: 1 by: -1 do: [:i | (aString at: i) = $. ifTrue: [^ i]].
  ^ 0.

"_check_subject (:215): the subject grammar of spec section 4.1 for a statement of aKind."
PBStatements class >> _checkSubject: aModel kind: aKind subject: aSubject stating: isStating
  | entities resolved equals colon migrations |
  entities := aModel at: 'entities'.
  ((self _isText: aSubject) and: [aSubject notEmpty]) ifFalse: [
    ^ self _invalid: 'the subject is an element path (a non-empty str), not ' , (self repr: aSubject)].
  equals := aSubject indexOf: $=.
  aKind = 'value_meaning' ifTrue: [| path value element values |
    path := equals = 0 ifTrue: [aSubject] ifFalse: [aSubject copyFrom: 1 to: equals - 1].
    value := equals = 0 ifTrue: [''] ifFalse: [aSubject copyFrom: equals + 1 to: aSubject size].
    resolved := equals = 0 ifTrue: [nil] ifFalse: [self resolveSubject: path in: entities].
    (resolved isNil or: [(resolved at: 2) ~= 'attributes']) ifTrue: [
      ^ self _invalid: 'the subject of a ''value_meaning'' statement is ''Type.attr=value'', a value of an attribute '
        , 'of the model, not ' , (self repr: aSubject)].
    element := self _elementOf: entities resolved: resolved.
    values := (element at: 'values' ifAbsent: [#()]) asArray.
    (values includes: value) ifFalse: [
      ^ self _invalid: (self repr: path) , ' declares no value ' , (self repr: value) , '; its values are '
        , (self repr: values)].
    ^ self].
  equals = 0 ifFalse: [
    ^ self _invalid: 'a subject ''Type.attr=value'' (' , (self repr: aSubject)
      , ') is the subject of a ''value_meaning'' statement only'].
  colon := aSubject indexOf: $:.
  colon = 0 ifFalse: [| module name |
    aKind = 'verified_query' ifFalse: [
      ^ self _invalid: 'a subject ''module:name'' (' , (self repr: aSubject)
        , ') is the subject of a ''verified_query'' statement only'].
    module := aSubject copyFrom: 1 to: colon - 1.
    name := aSubject copyFrom: colon + 1 to: aSubject size.
    (((aModel at: 'modules' ifAbsent: [PBItemMap new]) includesKey: module) and: [name notEmpty]) ifFalse: [
      ^ self _invalid: 'the subject ' , (self repr: aSubject) , ' is not ''module:name'' of an installed module'].
    ^ self].
  aKind = 'defined_concept' ifTrue: [^ self _checkFree: aModel subject: aSubject stating: isStating].
  aKind = 'data_type' ifTrue: [^ self _checkNewTypeName: aModel subject: aSubject stating: isStating].
  resolved := self resolveSubject: aSubject in: entities.
  (resolved isNil and: [aKind = 'data_extension']) ifTrue: [
    ^ self _invalid: 'a data module extends a type of the model, and ' , (self repr: aSubject)
      , ' is none; a new type is declared with declare_type (a statement of kind ''data_type'')'].
  resolved isNil ifTrue: [
    ^ self _invalid: 'the subject ' , (self repr: aSubject) , ' is not an element of the model (a type, or a type''s '
      , 'attribute, role, intent or constraint: ''Type.name'')'].
  migrations := Smalltalk at: #PBMigrations.
  (isStating and: [aKind ~= 'migration']) ifTrue: [
    ((migrations isRetired: (entities at: resolved first))
        or: [migrations isRetired: (self _elementOf: entities resolved: resolved)]) ifTrue: [
      ^ self _invalid: (self repr: aSubject) , ' is retired: a statement about it states nothing current (its name is '
        , 'perennial)']].
  (aKind = 'data_extension' and: [(resolved at: 2) notNil]) ifTrue: [
    ^ self _invalid: 'the subject of a ''data_extension'' statement is the type it extends, not ' , (self repr: aSubject)].
  (aKind = 'verified_query' and: [(resolved at: 2) notNil]) ifTrue: [
    ^ self _invalid: 'the subject of a ''verified_query'' statement is a type or ''module:name'', not '
      , (self repr: aSubject)].
  ((self labelKinds includes: aKind) and: [#('intents' 'constraints') includes: (resolved at: 2)]) ifTrue: [
    ^ self _invalid: 'an intent or a constraint has no label: the subject of a ' , (self repr: aKind)
      , ' statement is a type, an attribute or a role, not ' , (self repr: aSubject)].
  (#('rule_level' 'rule_exception') includes: aKind) ifTrue: [
    (resolved at: 2) = 'constraints' ifFalse: [
      ^ self _invalid: 'the subject of a ' , (self repr: aKind) , ' statement is a rule, ''Type.constraint'', not '
        , (self repr: aSubject)].
    ^ self _checkRuleSubject: aModel kind: aKind subject: aSubject resolved: resolved stating: isStating].
  ^ self.

"_check_rule_subject (:276): the subject of a rule_level or rule_exception is a constraint of the model, and, for a
 statement that states a value, an operational one (a structural rule changes level only through a migration and
 admits no exception); an exception names the rule where it is declared (the name its reports carry). A retraction
 or a withdrawal needs the rule only."
PBStatements class >> _checkRuleSubject: aModel kind: aKind subject: aSubject resolved: aResolved stating: isStating
  | constraint name |
  constraint := (((aModel at: 'entities') at: aResolved first) at: 'constraints') asArray
    detect: [:c | (c at: 'name') = (aResolved at: 3)].
  (isStating and: [(PBComposition effectiveLevel: constraint) = 'structural']) ifTrue: [
    ^ self _invalid: (self repr: aSubject) , ' is a structural rule (enforced), which '
      , (aKind = 'rule_exception'
        ifTrue: ['admits no exception: a structural rule with legitimate exceptions is an operational rule']
        ifFalse: ['changes level only through a migration (tighten or relax)'])].
  name := (Smalltalk at: #PBMigrations) ruleName: aResolved first constraint: constraint.
  (aKind = 'rule_exception' and: [name ~= aSubject]) ifTrue: [
    ^ self _invalid: 'an exception names the rule where it is declared, ' , (self repr: name) , ', not '
      , (self repr: aSubject)].
  ^ self.

"_check_rule_level_checkable (:296): a rule_level a commit checks (warned or audited) is refused on a rule the commit
 cannot check, one that reads beyond its entity's own attributes (PBComposition uncheckedReason:of:): it would be
 presented as checked while every commit skips it."
PBStatements class >> _checkRuleLevelCheckable: aModel subject: aSubject level: aLevel
  | resolved entity constraint marked reason |
  resolved := self resolveSubject: aSubject in: (aModel at: 'entities').
  entity := (aModel at: 'entities') at: resolved first.
  constraint := (entity at: 'constraints') asArray detect: [:c | (c at: 'name') = (resolved at: 3)].
  marked := constraint copy.
  marked at: 'level' put: aLevel.
  reason := PBComposition uncheckedReason: entity of: marked.
  reason isNil ifFalse: [
    ^ self _invalid: (self repr: aSubject) , ' cannot be raised to the level ' , (self repr: aLevel) , ': ' , reason
      , '; it stays ''described'''].
  ^ self.

"_check_free (:296): a defined_concept names Type.name, a type of the model and an identifier; when it states a
 value, a name no element of the type, of its subtypes or of its linearization holds as an alias or a retired
 element (perennial), and that no element of the type or of its subtypes holds but a defined concept (one of the
 same name is replaced)."
PBStatements class >> _checkFree: aModel subject: aSubject stating: isStating
  | entities dot typeName name owners |
  entities := aModel at: 'entities'.
  dot := self _lastDot: aSubject.
  typeName := dot = 0 ifTrue: [''] ifFalse: [aSubject copyFrom: 1 to: dot - 1].
  name := aSubject copyFrom: dot + 1 to: aSubject size.
  ((dot ~= 0 and: [entities includesKey: typeName])
      and: [name notEmpty and: [PBExpressionText _isIdentifier: (name asArray collect: [:ch | ch asInteger])
        from: 1 to: name size]]) ifFalse: [
    ^ self _invalid: 'the subject of a ''defined_concept'' statement is ''Type.name'', a type of the model and a new '
      , 'name, not ' , (self repr: aSubject)].
  isStating ifFalse: [^ self].
  owners := Set new.
  owners addAll: (PBComposition subtypesOf: typeName in: aModel); addAll: (PBComposition linearizationOf: typeName in: aModel).
  (_PBNames sorted: owners asArray) do: [:owner |
    self elementFields do: [:field |
      ((entities at: owner) at: field ifAbsent: [#()]) do: [:element |
        (((element at: 'aliases' ifAbsent: [#()]) includes: name)
            or: [(element at: 'name') = name and: [(self _isFalsy: (element at: 'retired' ifAbsent: [nil])) not]])
          ifTrue: [
            ^ self _invalid: 'the name ' , (self repr: name) , ' is perennial on ' , (self repr: owner)
              , ' (an alias a rename left, or a retired element): a name in the model is never reused']]]].
  (_PBNames sorted: (PBComposition subtypesOf: typeName in: aModel) asArray) do: [:owner |
    self elementFields do: [:field |
      (((entities at: owner) at: field ifAbsent: [#()]) anySatisfy: [:element |
          (element at: 'name') = name and: [(self isDefinedConcept: element) not]]) ifTrue: [
        ^ self _invalid: 'the name ' , (self repr: name) , ' is not free on ' , (self repr: owner)
          , ': a defined concept takes a name that no element of the type or of its subtypes holds']]].
  ^ self.

"_VALUE_CHECKS[aKind] (:540): the value of a proposed or accepted statement of aKind."
PBStatements class >> _checkValue: aModel kind: aKind value: aValue
  (self languageKinds includes: aKind) ifTrue: [^ self _checkLanguageMap: aKind value: aValue].
  aKind = 'not_to_confuse_with' ifTrue: [
    ((self _isText: aValue) and: [(self resolveSubject: aValue in: (aModel at: 'entities')) notNil]) ifFalse: [
      ^ self _invalid: 'the value of a ' , (self repr: aKind) , ' statement is the path of an element of the model '
        , '(''Type'' or ''Type.name''), not ' , (self repr: aValue)].
    ^ self].
  aKind = 'mapping' ifTrue: [
    ((self _isSequence: aValue) and: [aValue asArray size = 2
        and: [(self _isText: aValue asArray first) and: [(self mappingRelations includes: aValue asArray first)
        and: [(self _isText: aValue asArray last) and: [aValue asArray last notEmpty]]]]]) ifFalse: [
      ^ self _invalid: 'the value of a ''mapping'' statement is a pair (relation, external term), the relation one of '
        , (self repr: self mappingRelations) , ' and the term a non-empty str, not ' , (self repr: aValue)].
    ^ self].
  aKind = 'defined_concept' ifTrue: [
    ((self _isSequence: aValue) and: [aValue asArray notEmpty]) ifFalse: [
      ^ self _invalid: 'the value of a ''defined_concept'' statement is an expression tree, not ' , (self repr: aValue)].
    [PBExpressionText check: (self plain: aValue)]
      on: PBValidationError, PBNotSupportedError do: [:e |
        ^ self _invalid: 'the value of a ''defined_concept'' statement is an expression of the model''s language: '
          , e messageText].
    ^ self].
  aKind = 'origin' ifTrue: [
    ((self _isText: aValue) and: [self origins includes: aValue]) ifFalse: [
      ^ self _invalid: 'the value of an ''origin'' statement is one of ' , (self repr: self origins) , ', not '
        , (self repr: aValue)].
    ^ self].
  aKind = 'verified_query' ifTrue: [^ self _checkVerifiedQuery: aValue].
  aKind = 'rule_level' ifTrue: [
    ((self _isText: aValue) and: [PBCatalogModel ruleLevels includes: aValue]) ifFalse: [
      ^ self _invalid: 'the value of a ''rule_level'' statement is one of ' , (self repr: PBCatalogModel ruleLevels)
        , ', not ' , (self repr: aValue)].
    ^ self].
  aKind = 'rule_exception' ifTrue: [
    ((self _isSequence: aValue) and: [aValue asArray size = 2
        and: [aValue asArray allSatisfy: [:part | (self _isText: part) and: [part notEmpty]]]]) ifFalse: [
      ^ self _invalid: 'the value of a ''rule_exception'' statement is a pair (cell name of the exempted entity, '
        , 'reason), both non-empty str, not ' , (self repr: aValue)].
    ^ self].
  aKind = 'migration' ifTrue: [
    "_check_migration (:547): the item of a Migration record (PBCatalogModel checkMigrationItem:); rc6 asks for a
     plain dict (type(value) is dict; a PBValueItemMap, a map of a verified model, is one, V-30), so a canonical
     value (a PBFrozenDict, what propose makes of a map) is refused: a migration is declared with declare_migration (proposeMigration:...), never proposed as a value
     (Task 19 audit, statements.py:552)."
    (((aValue isKindOf: PBItemMap) or: [aValue isKindOf: PBValueItemMap]) or: [aValue isMemberOf: Dictionary]) ifFalse: [
      ^ self _invalid: 'the value of a ''migration'' statement is a migration (declare it with declare_migration), not '
        , (self repr: aValue)].
    PBCatalogModel checkMigrationItem: aValue.
    ^ self].
  aKind = 'data_type' ifTrue: [^ self _checkDataType: aValue].
  "_check_data_extension (:594): the item of an Extension record of a data module; rc6 asks for a plain dict
   (type(value) is dict), so a canonical value (a PBFrozenDict, what propose makes of a map) is refused."
  (((aValue isKindOf: PBItemMap) or: [aValue isKindOf: PBValueItemMap]) or: [aValue isMemberOf: Dictionary]) ifFalse: [
    ^ self _invalid: 'the value of a ''data_extension'' statement is an extension (write it with extend), not '
      , (self repr: aValue)].
  ^ self _checkDataExtensionShape: aValue.

"rc6 canonical(aValue) for a statement's value and qualifiers: a map (a Dictionary, a PBItemMap, a PBValueItemMap) becomes a PBFrozenDict
 in its key order (PBItemMap keysOf:), at any depth, then the whole is made canonical (PBCodec canonical:, which
 freezes the sequences and refuses a value that cannot be stored)."
PBStatements class >> canonical: aValue
  ^ PBCodec canonical: (self _frozenMaps: aValue).

PBStatements class >> _frozenMaps: aValue
  aValue isClassObject ifTrue: [^ aValue].
  (self _isAssociations: aValue) ifTrue: [
    ^ PBFrozenDict withAssociations: (aValue asArray collect: [:a | a key -> (self _frozenMaps: a value)])].
  ((aValue isKindOf: Dictionary) or: [aValue isKindOf: PBValueItemMap]) ifTrue: [
    ^ PBFrozenDict withAssociations: ((self _keysOf: aValue) asArray collect: [:k | k -> (self _frozenMaps: (aValue at: k))])].
  (aValue isString not and: [(aValue isKindOf: Array) or: [(aValue isKindOf: OrderedCollection)
      or: [aValue isKindOf: ValueSequence]]]) ifTrue: [
    ^ aValue asArray collect: [:each | self _frozenMaps: each]].
  ^ aValue.

"Whether aValue is the S5-W spelling of a map: a non-empty Array of Associations ({ 'en' -> 'A sale' }), as
 create:with: and PBAttribution fields: take one. No stored value is an Association, so the spelling is never a list."
PBStatements class >> _isAssociations: aValue
  ^ aValue isClassObject not and: [(aValue isKindOf: Array) and: [aValue notEmpty
    and: [aValue allSatisfy: [:each | each isClassObject not and: [each isKindOf: Association]]]]].

"default_accept_policy (:1655; spec section 4.8): a status change is accepted when its commit is attributed and its
 attribution has no on_behalf_of (a person acting for themselves). A new block at each call (a constant)."
PBStatements class >> defaultAcceptPolicy
  ^ [:statement :attribution | attribution notNil and: [(attribution includesKey: 'on_behalf_of') not]].

"run_accept_policy (:1663): the acceptance policy aPolicy (user code, a block of two arguments) evaluated on copies
 of the statement anItem and of the attribution (nil: none); anything but true is PBValidationError
 (policyRefusal). PBUnexpectedError, before the policy runs, with the space root held: no user code runs there (P-C)."
PBStatements class >> runAcceptPolicy: aPolicy statement: anItem attribution: anAttributionOrNil
  | answer |
  PBPurity checkNotHoldingRoot: 'The acceptance policy'.
  answer := aPolicy value: (self _dictOf: anItem)
    value: (anAttributionOrNil isNil ifTrue: [nil] ifFalse: [self _dictOf: anAttributionOrNil]).
  answer == true ifFalse: [^ PBValidationError signal: self policyRefusal].
  ^ true.

"The Statement record of the stamped item anItem, unsaved (statement_record, :1783): no field written empty (absent
 qualifiers, evidence, supersedes and reason are omitted; a nil value is kept when given); the attribution written
 as a map, empty when the commit declared none (D95); the evidence a tuple; the value of a data_type its Extension
 record (extensionRecord:; phase 5, Task 14), of a data_extension too, and of a migration its Migration record
 (migrationRecord:; Task 15). Engine code: the item's values are canonical already."
PBStatements class >> recordOf: anItem
  | fields |
  fields := OrderedCollection new.
  self statementFields do: [:name | | value skip |
    skip := (anItem includesKey: name) not or: [(anItem at: name) isNil and: [name ~= 'value']].
    skip ifFalse: [
      value := anItem at: name.
      name = 'attribution' ifTrue: [value := self _frozenMaps: (self _dictOf: value)].
      name = 'evidence' ifTrue: [value := PBTuple withAll: value asArray. value asArray isEmpty ifTrue: [skip := true]].
      name = 'qualifiers' ifTrue: [
        value isEmpty ifTrue: [skip := true] ifFalse: [value := self _frozenMaps: (self _dictOf: value)]].
      (name = 'value' and: [(anItem at: 'kind' ifAbsent: [nil]) = 'migration' and: [value isKindOf: Dictionary]])
        ifTrue: [value := self migrationRecord: value].
      (name = 'value' and: [(self dataKinds includes: (anItem at: 'kind' ifAbsent: [nil])) and: [self _isMap: value]])
        ifTrue: [value := self extensionRecord: value].
      skip ifFalse: [fields add: name -> value]]].
  ^ PBStatement withFields: fields asArray.

"=== data types (phase 5, Task 14; statements.py :334 _check_new_type_name, :596 _check_data_extension, :609
 _check_data_type, :626 mark_data_extension, :651 extension_item, :687 data_type_item, :712 data_type_value, :990
 _check_data_statement, :1054 _check_new_type_supertypes, :1074 _check_class_name_free; catalog/model.py :600
 check_extension_item, :608 extension_record) =============================================================="

"DATA_TYPE_KEYS: the keys of the value a proposal of a data_type states (the agent interface's and propose's spelling)."
PBStatements class >> dataTypeKeys
  ^ #('elements' 'entity' 'module' 'supertypes').

"_check_new_type_name (:334): the subject of a data_type is a persisted type name (two or more dotted ASCII
 identifiers) and, when it states a value, a free one: no type of the model holds it (a code type, a data type, or a
 retired type, whose name is perennial) and no named enumeration."
PBStatements class >> _checkNewTypeName: aModel subject: aSubject stating: isStating
  | found |
  (PBTypeRegistry isValidName: aSubject) ifFalse: [
    ^ self _invalid: 'the subject of a ''data_type'' statement is the name of the new type, a type name of two or '
      , 'more dotted identifiers such as ''acme.service.Visit'', not ' , (self repr: aSubject)].
  isStating ifFalse: [^ self].
  found := (aModel at: 'entities') at: aSubject ifAbsent: [nil].
  found notNil ifTrue: [
    (PBMigrations isRetired: found) ifTrue: [
      ^ self _invalid: (self repr: aSubject) , ' is the name of a retired type: its name is perennial and never names '
        , 'another type; choose another name'].
    ^ self _invalid: 'the model already declares the type ' , (self repr: aSubject) , '; to add elements to it, extend '
      , 'it (extend, a ''data_extension'' statement), or choose another name for a new type'].
  (((aModel at: 'enumerations' ifAbsent: [nil]) ifNil: [PBItemMap new]) includesKey: aSubject) ifTrue: [
    ^ self _invalid: (self repr: aSubject) , ' is the name of an enumeration of the model; a type takes a name no type '
      , 'and no enumeration holds'].
  ^ self.

"_check_data_extension (:596) as _check_data_type runs it: aValue is the item of an Extension record
 (check_extension_item) whose module is data:<module>."
PBStatements class >> _checkDataExtensionShape: aValue
  | module |
  PBCatalogModel _checkRecord: PBCatalogExtension item: aValue path: 'extension'.
  module := aValue at: 'module'.
  ((module beginsWith: self dataModulePrefix) and: [module size > self dataModulePrefix size]) ifFalse: [
    ^ self _invalid: 'the module of a data extension is ''data:<module>'', not ' , (self repr: module)].
  ^ self.

"_check_data_type (:609): the value of a data_type is the item of an Extension record of a data module whose
 entity-level kind is entity."
PBStatements class >> _checkDataType: aValue
  | kind |
  (((aValue isKindOf: PBItemMap) or: [aValue isKindOf: PBValueItemMap]) or: [aValue isMemberOf: Dictionary]) ifFalse: [
    ^ self _invalid: 'the value of a ''data_type'' statement declares the type: {"supertypes", "elements", "entity"} '
      , '(write it with declare_type, or propose it with that value), not ' , (self repr: aValue)].
  self _checkDataExtensionShape: aValue.
  kind := (aValue at: 'entity' ifAbsent: [PBItemMap new]) at: 'kind' ifAbsent: ['entity'].
  kind = 'entity' ifFalse: [
    ^ self _invalid: 'a ''data_type'' statement declares an entity type (its entity-level kind is ''entity''), not '
      , (self repr: kind) , '; relationship types are declared by code'].
  ^ self.

"_plain_item (:639): aValue as an item of the neutral model: every map a PBItemMap in its order (an Array of
 Associations, the S5-W spelling, included), every sequence an Array; under a field that holds canonical values
 (default, examples, examples_conforming, examples_violating, ext) kept as given."
PBStatements class >> plainItem: aValue
  ^ self _plainItem: aValue field: nil.

PBStatements class >> _plainItem: aValue field: aFieldOrNil
  (#('default' 'examples' 'examples_conforming' 'examples_violating' 'ext') includes: aFieldOrNil) ifTrue: [^ aValue].
  aValue isClassObject ifTrue: [^ aValue].
  ((self _isAssociations: aValue) or: [self _isMap: aValue]) ifTrue: [| out |
    out := PBItemMap new.
    (self _isAssociations: aValue)
      ifTrue: [aValue do: [:a | out at: a key put: (self _plainItem: a value field: a key)]]
      ifFalse: [(self _keysOf: aValue) do: [:k | out at: k put: (self _plainItem: (aValue at: k) field: k)]].
    ^ out].
  (self _isSequence: aValue) ifTrue: [^ aValue asArray collect: [:each | self _plainItem: each field: nil]].
  ^ aValue.

"An element of a data module given as a S1-D declaration (a descriptor, an intent, an invariant: its neutral item,
 as a module's declaration writes it) or as an item (a map), as an item; anything else is answered as it is, for
 the item checks to refuse."
PBStatements class >> _elementItem: anElement
  anElement isClassObject ifTrue: [^ anElement].
  (anElement isKindOf: PBInvariant) ifTrue: [^ anElement element: 'entity'].
  ((anElement isKindOf: PBDescriptor) or: [anElement isKindOf: PBIntent]) ifTrue: [^ anElement element].
  ^ anElement.

"extension_item (:651): the Extension item of the data module aModule ('data' when nil) that extends aTypeName with
 anElements (items, or S1-D declarations; an expression given as text is parsed into its tree, {ast: tree}) and the
 entity-level fields anEntity; the structure checked (_check_data_extension)."
PBStatements class >> extensionItem: aTypeName elements: anElements entity: anEntityOrNil module: aModuleOrNil
  | module items value |
  module := aModuleOrNil isNil ifTrue: ['data'] ifFalse: [aModuleOrNil].
  ((self _isText: module) and: [module notEmpty and: [(module includes: $:) not]]) ifFalse: [
    ^ self _invalid: 'the name of a data module is a non-empty str without '':'', not ' , (self repr: module)].
  ((self _isText: aTypeName) and: [aTypeName notEmpty]) ifFalse: [
    ^ self _invalid: 'a data extension extends a type name (a non-empty str), not ' , (self repr: aTypeName)].
  (self _isSequence: anElements) ifFalse: [
    ^ self _invalid: 'the elements of a data extension are a sequence of items, not ' , (self repr: anElements)].
  items := anElements asArray collect: [:each | | element item |
    element := self _elementItem: each.
    ((self _isMap: element) or: [self _isAssociations: element]) ifFalse: [
      ^ self _invalid: 'an element of a data extension is a mapping of its fields, not ' , (self repr: element)].
    item := self plainItem: element.
    (self _isText: (item at: 'expression' ifAbsent: [nil])) ifTrue: [
      item at: 'expression' put: (PBItemMap new at: 'ast' put: (PBExpressionText parse: (item at: 'expression'));
        yourself)].
    item].
  value := PBItemMap new.
  value at: 'module' put: self dataModulePrefix , module; at: 'extends' put: aTypeName.
  (self _isFalsy: anEntityOrNil) ifFalse: [
    ((self _isMap: anEntityOrNil) or: [self _isAssociations: anEntityOrNil]) ifFalse: [
      ^ self _invalid: 'the entity-level fields of a data extension are a mapping, not ' , (self repr: anEntityOrNil)].
    value at: 'entity' put: (self plainItem: anEntityOrNil)].
  items isEmpty ifFalse: [value at: 'elements' put: items].
  self _checkDataExtensionShape: value.
  ^ value.

"data_type_item (:687): the Extension item of the data module aModule that declares the new entity type aTypeName
 (decision D110): {module: data:<module>, extends, entity: {kind: entity, supertypes?, ...anEntity}, elements?}; its
 structure checked here, what the model allows when the statement is written (checkWrite:...)."
PBStatements class >> dataTypeItem: aTypeName supertypes: aSupertypes elements: anElements entity: anEntityOrNil module: aModuleOrNil
  | supertypes entity stated value |
  (self _isSequence: aSupertypes) ifFalse: [
    ^ self _invalid: 'the supertypes of a data type are a sequence of type names, not ' , (self repr: aSupertypes)].
  supertypes := aSupertypes asArray.
  ((supertypes allSatisfy: [:each | (self _isText: each) and: [each notEmpty]]) and: [supertypes asSet size = supertypes size])
    ifFalse: [
      ^ self _invalid: 'the supertypes of a data type are distinct type names (non-empty str), not '
        , (self repr: supertypes)].
  (anEntityOrNil notNil and: [((self _isMap: anEntityOrNil) or: [self _isAssociations: anEntityOrNil]) not]) ifTrue: [
    ^ self _invalid: 'the entity-level fields of a data type are a mapping, not ' , (self repr: anEntityOrNil)].
  entity := anEntityOrNil isNil ifTrue: [PBItemMap new] ifFalse: [self plainItem: anEntityOrNil].
  stated := _PBNames sorted: (#('kind' 'supertypes') select: [:k | entity includesKey: k]).
  stated isEmpty ifFalse: [
    ^ self _invalid: 'a data type states its supertypes as ''supertypes'' and is an entity type; its entity-level '
      , 'fields do not state ' , (self repr: stated)].
  value := PBItemMap new.
  value at: 'kind' put: 'entity'.
  supertypes isEmpty ifFalse: [value at: 'supertypes' put: supertypes].
  (self _keysOf: entity) do: [:k | value at: k put: (entity at: k)].
  value := self extensionItem: aTypeName elements: anElements entity: value module: aModuleOrNil.
  self _checkDataType: value.
  ^ value.

"data_type_value (:712): the Extension item of a data_type proposal whose value is given as {supertypes?, elements?,
 entity?, module?} (dataTypeItem:...); a value already in that form (it states extends) is answered as its plain
 item. Any other key is refused naming the keys it takes."
PBStatements class >> dataTypeValue: aTypeName value: aValue
  | unexpected |
  ((self _isMap: aValue) or: [self _isAssociations: aValue]) ifFalse: [
    ^ self _invalid: 'the value of a ''data_type'' statement is {"supertypes", "elements", "entity"}, not '
      , (self repr: aValue)].
  (self _isAssociations: aValue) ifFalse: [
    (aValue includesKey: 'extends') ifTrue: [^ self plainItem: aValue]].
  ((self _isAssociations: aValue) and: [aValue anySatisfy: [:a | a key = 'extends']]) ifTrue: [^ self plainItem: aValue].
  unexpected := _PBNames sorted: ((self _isAssociations: aValue)
    ifTrue: [(aValue collect: [:a | a key]) reject: [:k | self dataTypeKeys includes: k]]
    ifFalse: [(self _keysOf: aValue) asArray reject: [:k | self dataTypeKeys includes: k]]).
  unexpected isEmpty ifFalse: [
    ^ self _invalid: 'the value of a ''data_type'' statement takes only the keys ' , (self repr: self dataTypeKeys)
      , '; ' , (', ' join: (unexpected collect: [:k | self repr: k])) , (unexpected size = 1 ifTrue: [' is'] ifFalse: [' are'])
      , ' not one of them'].
  ^ [:map | self dataTypeItem: aTypeName supertypes: (map at: 'supertypes' ifAbsent: [#()])
      elements: (map at: 'elements' ifAbsent: [#()]) entity: (map at: 'entity' ifAbsent: [nil])
      module: (map at: 'module' ifAbsent: ['data'])] value: (self plainItem: aValue).

"mark_data_extension (:626): aValue (the value of a data statement, as an acceptance of this revision writes it) with
 value_types_enforced true when it states a stored field with a value type (compose.py states_typed_field), so the
 value types of the fields it states are enforced; unchanged otherwise. A copy: the proposal's value is kept."
PBStatements class >> markDataExtension: aValue
  | out |
  out := PBItemMap new.
  (self _keysOf: aValue) do: [:k | out at: k put: (aValue at: k)].
  (PBComposition statesTypedField: (PBItemMap new at: 'extensions' put: { aValue }; yourself))
    ifTrue: [out at: 'value_types_enforced' put: true].
  ^ out.

"catalog/model.py migration_record (:593): the Migration record of the checked migration item aValue, unsaved, with
 the records it refers to (phase 5, Task 15)."
PBStatements class >> migrationRecord: aValue
  PBCatalogModel checkMigrationItem: aValue.
  ^ PBCatalogModel _build: PBMigration item: aValue.

"extension_record (catalog/model.py :608): the Extension record of the checked item aValue, unsaved."
PBStatements class >> extensionRecord: aValue
  PBCatalogModel _checkRecord: PBCatalogExtension item: aValue path: 'extension'.
  ^ PBCatalogModel _build: PBCatalogExtension item: aValue.

"_check_new_type_supertypes (:1054): the supertypes of the data type aValue are current entity types of aModel."
PBStatements class >> _checkNewTypeSupertypes: aModel value: aValue
  ((aValue at: 'entity' ifAbsent: [PBItemMap new]) at: 'supertypes' ifAbsent: [#()]) do: [:supertype |
    | found |
    found := (aModel at: 'entities') at: supertype ifAbsent: [nil].
    found isNil ifTrue: [
      ^ self _invalid: 'the supertype ' , (self repr: supertype) , ' of ' , (self repr: (aValue at: 'extends'))
        , ' is no such type of the model; a supertype is a type the code declares or a data type accepted before'].
    ((found at: 'kind' ifAbsent: [nil]) = 'relationship' or: [found includesKey: 'roles']) ifTrue: [
      ^ self _invalid: 'the supertype ' , (self repr: supertype) , ' of ' , (self repr: (aValue at: 'extends'))
        , ' is a relationship; a data type is an entity type and specializes entity types only'].
    (PBMigrations isRetired: found) ifTrue: [
      ^ self _invalid: 'the supertype ' , (self repr: supertype) , ' of ' , (self repr: (aValue at: 'extends'))
        , ' is retired: a retired type takes no new subtypes']].
  ^ self.

"_check_class_name_free (:1074), read as decision P5-17 (G5): a data type is not named like a type the code of
 this space declares (a module class of the space's module directory, aDirectoryOrNil: PBModuleDirectory image
 when nil) or a class registered in PBTypeRegistry under that name: its records would be read with a shape the
 catalog does not describe. A module class whose declaration signals declares nothing here."
PBStatements class >> _checkClassNameFree: aTypeName directory: aDirectoryOrNil
  | directory classes |
  (PBTypeRegistry isRegistered: aTypeName) ifTrue: [
    ^ self _invalid: (self repr: aTypeName) , ' is the type name of the Smalltalk class '
      , (PBTypeRegistry classForTag: aTypeName) name , ', which PBTypeRegistry registers; a type declared as data '
      , 'takes a name no code uses (install that code''s module instead, or choose another name)'].
  directory := aDirectoryOrNil isNil ifTrue: [PBModuleDirectory image] ifFalse: [aDirectoryOrNil].
  (directory respondsTo: #_classes) ifFalse: [^ self].
  directory _classes do: [:module |
    | extensions |
    extensions := PBModule _answerOf: module to: #extensions.
    (extensions isClassObject not and: [(extensions isKindOf: Array) or: [extensions isKindOf: OrderedCollection]])
      ifTrue: [
        extensions do: [:extension |
          (extension isClassObject and: [(PBModule _answerOf: extension to: #typeName) = aTypeName]) ifTrue: [
            ^ self _invalid: (self repr: aTypeName) , ' is the type name of the Smalltalk class ' , extension name
              , ' (module ' , ((PBModule _answerOf: module to: #moduleName) ifNil: [module name]) , '), which a '
              , 'module of this space''s directory declares; a type declared as data takes a name no code uses '
              , '(install that code''s module instead, or choose another name)']]]].
  ^ self.

"_check_data_statement (:990) for a data_type that states a value: it names its subject, takes no qualifiers, its
 supertypes are current types and its name no code's (P5-17); what it declares is what a data module may declare
 (_checkedExtensions:statements:, with the data statements in force of aStatements); it composes with the
 statements in force (PBDataLayerRefusal re-signalled, any other refusal named so); it reuses no perennial name and
 no defined concept's name in the composition with it; the catalog with it accepted is checked as an install's
 (check_enforceable), and what it declares can be evaluated (check_expressions, D90). A data_extension is Task 15's."
PBStatements class >> _checkDataStatement: aModel item: anItem statements: aStatements directory: aDirectoryOrNil
  | value subject code statements data added trial composed module newType what |
  value := anItem at: 'value'.
  subject := anItem at: 'subject'.
  newType := (anItem at: 'kind') = 'data_type'.
  what := newType ifTrue: ['data type'] ifFalse: ['data extension'].
  (value at: 'extends') = subject ifFalse: [
    ^ self _invalid: 'a ' , what , '''s subject is the type it ' , (newType ifTrue: ['declares'] ifFalse: ['extends'])
      , ', ' , (self repr: (value at: 'extends')) , ', not ' , (self repr: subject)].
  (self _isFalsy: (anItem at: 'qualifiers' ifAbsent: [nil])) ifFalse: [
    ^ self _invalid: 'a ' , what , ' changes the model for every view; it takes no qualifiers'].
  newType ifTrue: [
    self _checkNewTypeSupertypes: aModel value: value.
    self _checkClassNameFree: subject directory: aDirectoryOrNil].
  code := PBSemanticStore codeModel: aModel.
  statements := aStatements isNil ifTrue: [#()] ifFalse: [aStatements asArray].
  data := (self applicable: statements qualifiers: nil) first select: [:each | self dataKinds includes: (each at: 'kind')].
  module := value at: 'module'.
  added := PBItemMap new.
  added at: module put: (PBItemMap new at: 'extensions' put: { value }; yourself).
  newType ifFalse: [
    PBMigrations reusedNames: (aModel at: 'entities') modules: added model: aModel.
    PBMigrations conceptNames: (aModel at: 'entities') modules: added model: aModel].
  self _checkedExtensions: (code at: 'entities') statements: data , { anItem }.
  trial := PBItemMap new.
  (self _keysOf: anItem) do: [:k | trial at: k put: (anItem at: k)].
  trial at: 'status' put: 'accepted'; at: 'transaction' put: nil; at: 'sequence' put: (1 bitShift: 62).
  composed := [self compose: statements , { trial } into: code]
    on: PBValidationError do: [:e |
      (e isKindOf: PBDataLayerRefusal) ifTrue: [e pass].
      e return: (self _invalid: 'the ' , what , ' does not compose with the statements in force: ' , e messageText)].
  newType
    ifTrue: [
      PBMigrations reusedNames: (aModel at: 'entities') modules: added model: composed.
      PBMigrations conceptNames: (aModel at: 'entities') modules: added model: composed]
    ifFalse: [| layer2 current before |
      layer2 := self _dataLayer: code extensions: data.
      current := (aModel at: 'entities') at: subject.
      before := layer2 at: subject.
      ((value at: 'elements' ifAbsent: [#()]) ifNil: [#()]) asArray do: [:element | | new found |
        new := PBCatalogItems copy: element.
        found := self _declaredByCode: current element: new.
        found isNil ifFalse: [
          (self _declaredByCode: before element: new) isNil ifTrue: [
            ^ self _invalid: subject , '.' , (element at: 'name') , ' is the name a statement in force gives another '
              , 'element (a migration''s rename or role, or a defined concept), which composes after the data '
              , 'extensions: a data module would declare another element; state its meaning with a definition statement'].
          PBComposition _merge: (PBCatalogItems copy: found) with: new module: module type: subject subtype: false
            contributors: nil]]].
  (Smalltalk at: #PBConstraints) checkEnforceable: (composed at: 'entities').
  (Smalltalk at: #PBConstraints) checkExpressions: (composed at: 'entities') modules: { module }.
  ^ self.

"=== the precedence of inherited elements (_Precedence, :1346) ======================================"

Object subclass: #_PBStatementPrecedence instanceVariableNames: 'entities linearizations specific enumerations'.

"The most specific element wins: a definition (pref_label, rule_level) of T.n reaches the copy of n in a type E
 whose linearization holds T only when no type before T in it (E included) redefines that field of n in the code
 or a data module, or is the subject of a statement of the same kind about n that composes."
_PBStatementPrecedence class >> model: aModel entities: anEntities statements: aStatements enumerations: aMap
  ^ self new _setModel: aModel entities: anEntities statements: aStatements enumerations: aMap.

"Runs once, on a fresh instance: the precedence of one composition (aMap the enumerations it composes into)."
_PBStatementPrecedence >> _setModel: aModel entities: anEntities statements: aStatements enumerations: aMap
  | extensions |
  entities := anEntities.
  enumerations := aMap.
  linearizations := Dictionary new.
  specific := Dictionary new.
  #('meaning' 'label' 'level') do: [:field | specific at: field put: Set new].
  extensions := OrderedCollection new.
  (aModel at: 'modules' ifAbsent: [PBItemMap new]) do: [:module |
    extensions addAll: (module at: 'extensions' ifAbsent: [#()])].
  aStatements do: [:statement |
    (PBStatements dataKinds includes: (statement at: 'kind')) ifTrue: [extensions add: (statement at: 'value')]].
  extensions do: [:extension |
    (extension at: 'elements' ifAbsent: [#()]) do: [:element |
      | namespace |
      namespace := (element includesKey: 'scope') ifTrue: ['constraint'] ifFalse: ['element'].
      specific keysAndValuesDo: [:field :found |
        (element includesKey: field) ifTrue: [found add: { extension at: 'extends'. namespace. element at: 'name' }]]]].
  aStatements do: [:statement |
    | field resolved |
    field := PBStatements setFieldOf: (statement at: 'kind').
    field isNil ifFalse: [
      resolved := PBStatements resolveSubject: (statement at: 'subject') in: entities.
      (resolved notNil and: [(resolved at: 2) notNil]) ifTrue: [
        (specific at: field) add: { resolved first. PBStatements namespaceOf: (resolved at: 2). resolved last }]]].

_PBStatementPrecedence >> enumerations
  ^ enumerations.

_PBStatementPrecedence >> linearization: aTypeName
  ^ linearizations at: aTypeName ifAbsent: [
    linearizations at: aTypeName put: (PBStatements _linearization: aTypeName in: entities)].

"Whether a statement setting aField (nil: one that adds) of aTypeName's element aName reaches its copy in anOwner."
_PBStatementPrecedence >> reaches: aField type: aTypeName namespace: aNamespace name: aName owner: anOwner
  | lin index |
  anOwner = aTypeName ifTrue: [^ true].
  lin := self linearization: anOwner.
  index := lin indexOf: aTypeName.
  index = 0 ifTrue: [^ false].
  aField isNil ifTrue: [^ true].
  ^ ((lin copyFrom: 1 to: index - 1) anySatisfy: [:node |
    (specific at: aField) includes: { node. aNamespace. aName }]) not.
