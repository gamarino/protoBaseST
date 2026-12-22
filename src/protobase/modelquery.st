"-- modelquery.st: the query spelling of the semantic model view (plan phase 3, Task 19; sketch point 7, S3-Q,
S3-R, decisions P3-6 and P3-37 to P3-41) --

proto_db v2.0.0rc6 asks a semantic session a query as a tree of JSON data (session.py query :771, the tree's keys
in entities.py check_query :2980-3040 and docs/tutorial/semantic-model/02a-query-reference.md). protoBaseST spells
the same tree with messages, so a Smalltalk program builds it as it builds a PBQuery (query.st), and asTree
answers exactly rc6's tree. Four classes:

  PBModelQuery    an immutable, lazy query over a PBModelView (model.st): every operator answers a new query and
                  leaves the receiver unchanged, so chain them with parentheses, never with a cascade
                  ((q where: p; take: 5) keeps only its last answer)
  PBAttr          a term or a condition of a query: an immutable node of rc6's expression tree
  PBAggregate     the one aggregate of a query (P3-6): count, or sum:, min:, max:, avg: of one term
  PBModelAnswer   rc6's answer of a query, read by its keys

PBModelQuery, made by aModelView extentOf:, from:via:, fromRoot:, fromRoot:via: or query: (model.st):

  where: aCondition             the tree's where; a second where: is ANDed to the first (['and', first, second]).
                                aCondition is a PBAttr; anything else (a Boolean that PBAttr = gave, a block) is
                                PBValidationError (IC4: = is not overridden)
  orderBy: aKey, orderBy: aKey descending: aBoolean
                                an order_by item [term, 'asc' | 'desc'], put first: an earlier order only breaks
                                its ties (PBQuery's rule). aKey is a path String, a PBAttr, or the Symbol
                                #aggregate, which gives rc6's ['aggregate', dir] (grouped queries only); the String
                                'aggregate' is the path of an attribute so named. Told apart by isSymbol, never by
                                = (#aggregate = 'aggregate' is true in protoST)
  thenBy: aKey, thenBy: aKey descending: aBoolean
                                an order_by item put last: it breaks the ties of the items before it; PBUserError
                                when the query has no order yet
  take: anInteger               the tree's limit; a second take: keeps the smaller (slicing composes so)
  project: anArray              the tree's select: the paths anArray names, dotted Strings
  ofType: aTypeName             the tree's of_type
  aggregate: aPBAggregate       the tree's aggregate (one per query, P3-6)
  groupBy: anArray              the tree's group_by: a non-empty Array of terms (a PBAttr or a path String)
  asOf: aRefText                the tree's as_of
  since: aRefTextOrInteger      the tree's since
  validAt: aDateOrDateTime      the tree's valid_at (the view's own validAt: answers a view, model.st)

  asTree                        rc6's tree: a new PBItemMap of its keys, each value a copy
  answer                        the answer, a PBModelAnswer: rc6's session.query(tree)
  asArray, do: aBlock           the answer's rows (rc6's rows: a PBEntityVersion each for a query without select
                                or aggregate, else a row of data, as the engine gives it)
  first, firstOrNil             the first row; PBUserError when there is none, or nil
  members                       the PBEntityVersions the rows read (rc6's query(tree, members=True)); a query with
                                an aggregate has none (PBUserError)

The operators never validate the tree beyond its form: the session refuses it when it is asked, with rc6's texts
(a limit of 0, an undeclared attribute, a grouped order by a term that is not a group term, ...), so a spelled
query and its tree are refused alike (P3-38).

PBAttr (S3-Q):

  PBAttr named: 'owner.login'   ['attr', 'owner', 'login'] (a dotted path, split at its dots)
  PBAttr value: aValue          ['const', aValue]: a constant, as a term (for a constant on the left)
  eq: ne: lt: le: gt: ge:       '==' '!=' '<' '<=' '>' '>=' with a PBAttr or a constant (['const', v])
  + - * /                       the arithmetic operators, with a PBAttr or a constant; / follows D89
  isIn: aCollection             ['in', term, ['const', anArray]]
  isMissing, isUnknown, hasNoValue
                                'is_missing' 'is_unknown' 'has_no_value'
  & aPBAttr, | aPBAttr, not     'and', 'or' and 'not'
  asTree                        the node, a copy
  = is not overridden (IC4): (PBAttr named: 'stage') = 'won' answers false, a Boolean that where: refuses.

PBAggregate (P3-6): PBAggregate count (['count']); PBAggregate sum: aTerm, min:, max:, avg: ([op, term]), aTerm a
PBAttr or a path String ('owner.login' gives ['attr', 'owner', 'login']); asTree.

PBModelAnswer (S3-R): rows, query, version (an Integer), versionRef (the base64 text), diagnostics, caveats,
explain and terms; a key the answer does not hold answers an empty Array. asDictionary answers rc6's answer as
data (a PBItemMap, a copy). A grouped row is a PBItemMap: 'group' the Array of the group's values (nil for a
missing one, a cell's identity handle for an entity, as rc6's MutableObject), and the operation's name ('count',
'sum', 'min', 'max' or 'avg'), absent when nothing contributes (P3-40)."

Import from: 'protobase/errors'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/catalogitems'.
Import from: 'protobase/semsession'.
Import from: 'protobase/entities'.
Import from: 'protobase/semquery'.
Import from: 'protobase/semdiag'.

Object subclass: #PBModelQuery instanceVariableNames: 'view tree'.
Object subclass: #PBAttr instanceVariableNames: 'node'.
Object subclass: #PBAggregate instanceVariableNames: 'node'.
Object subclass: #PBModelAnswer instanceVariableNames: 'data'.

"=== PBAttr ==================================================================================="

PBAttr class >> new
  ^ PBUserError signal: 'PBAttr new: use PBAttr named: aPath or PBAttr value: aConstant'.

PBAttr class >> node: anArray
  ^ self basicNew _setNode: anArray.

PBAttr >> _setNode: anArray
  "Runs once, on a fresh instance."
  node isNil ifFalse: [^ PBUserError signal: 'PBAttr is immutable'].
  node := anArray.
  ^ self.

"['attr', step, ...] of the dotted path aPath (a String)."
PBAttr class >> named: aPath
  (aPath isString and: [aPath isSymbol not and: [aPath notEmpty]]) ifFalse: [
    ^ PBValidationError signal: 'PBAttr named: takes a path, a non-empty String, not ' , aPath printString].
  ^ self node: { 'attr' } , (aPath subStrings: '.') asArray.

"['const', aValue]: a constant as a term."
PBAttr class >> value: aValue
  ^ self node: { 'const'. aValue }.

"The tree of anOperand: a PBAttr's node, or a constant."
PBAttr class >> treeOf: anOperand
  (anOperand isClassObject not and: [anOperand isKindOf: PBAttr]) ifTrue: [^ anOperand asTree].
  ^ { 'const'. anOperand }.

"The tree of a term given as a PBAttr or a path String (an aggregate's, a group's or an order's term)."
PBAttr class >> termOf: aTerm
  (aTerm isClassObject not and: [aTerm isKindOf: PBAttr]) ifTrue: [^ aTerm asTree].
  (aTerm isString and: [aTerm isSymbol not]) ifTrue: [^ (self named: aTerm) asTree].
  ^ PBValidationError signal: 'A term is a PBAttr or a path String, not ' , aTerm printString.

PBAttr >> asTree
  ^ PBSemanticQueryEngine _copyTree: node.

PBAttr >> _binary: anOperator with: anOperand
  ^ PBAttr node: { anOperator. self asTree. PBAttr treeOf: anOperand }.

PBAttr >> eq: anOperand  ^ self _binary: '==' with: anOperand.
PBAttr >> ne: anOperand  ^ self _binary: '!=' with: anOperand.
PBAttr >> lt: anOperand  ^ self _binary: '<' with: anOperand.
PBAttr >> le: anOperand  ^ self _binary: '<=' with: anOperand.
PBAttr >> gt: anOperand  ^ self _binary: '>' with: anOperand.
PBAttr >> ge: anOperand  ^ self _binary: '>=' with: anOperand.
PBAttr >> + anOperand  ^ self _binary: '+' with: anOperand.
PBAttr >> - anOperand  ^ self _binary: '-' with: anOperand.
PBAttr >> * anOperand  ^ self _binary: '*' with: anOperand.
PBAttr >> / anOperand  ^ self _binary: '/' with: anOperand.

"['in', term, ['const', the values as an Array]]."
PBAttr >> isIn: aCollection
  (aCollection isString or: [aCollection isClassObject or: [(aCollection respondsTo: #asArray) not]]) ifTrue: [
    ^ PBValidationError signal: 'isIn: takes a collection of values, not ' , aCollection printString].
  ^ PBAttr node: { 'in'. self asTree. { 'const'. aCollection asArray } }.

PBAttr >> isMissing  ^ PBAttr node: { 'is_missing'. self asTree }.
PBAttr >> isUnknown  ^ PBAttr node: { 'is_unknown'. self asTree }.
PBAttr >> hasNoValue  ^ PBAttr node: { 'has_no_value'. self asTree }.

PBAttr >> & aCondition
  ^ PBAttr node: { 'and'. self asTree. PBAttr _conditionOf: aCondition }.

PBAttr >> | aCondition
  ^ PBAttr node: { 'or'. self asTree. PBAttr _conditionOf: aCondition }.

PBAttr >> not
  ^ PBAttr node: { 'not'. self asTree }.

"The tree of a condition: a PBAttr's; anything else (a Boolean = gave, a block) is PBValidationError."
PBAttr class >> _conditionOf: aCondition
  (aCondition isClassObject not and: [aCondition isKindOf: PBAttr]) ifTrue: [^ aCondition asTree].
  ^ PBValidationError signal: 'A condition of a model query is a PBAttr (built with eq:, gt:, isIn:, ...), not '
    , aCondition printString , '; PBAttr = is not overridden, use eq:'.

PBAttr >> printOn: aStream
  aStream nextPutAll: 'PBAttr('; print: node; nextPut: $).

"=== PBAggregate ==============================================================================="

PBAggregate class >> new
  ^ PBUserError signal: 'PBAggregate new: use PBAggregate count, sum:, min:, max: or avg:'.

PBAggregate class >> node: anArray
  ^ self basicNew _setNode: anArray.

PBAggregate >> _setNode: anArray
  "Runs once, on a fresh instance."
  node isNil ifFalse: [^ PBUserError signal: 'PBAggregate is immutable'].
  node := anArray.
  ^ self.

PBAggregate class >> count  ^ self node: #('count').
PBAggregate class >> sum: aTerm  ^ self node: { 'sum'. PBAttr termOf: aTerm }.
PBAggregate class >> min: aTerm  ^ self node: { 'min'. PBAttr termOf: aTerm }.
PBAggregate class >> max: aTerm  ^ self node: { 'max'. PBAttr termOf: aTerm }.
PBAggregate class >> avg: aTerm  ^ self node: { 'avg'. PBAttr termOf: aTerm }.

PBAggregate >> asTree
  ^ PBSemanticQueryEngine _copyTree: node.

PBAggregate >> printOn: aStream
  aStream nextPutAll: 'PBAggregate('; print: node; nextPut: $).

"=== PBModelQuery =============================================================================="

PBModelQuery class >> new
  ^ PBUserError signal: 'PBModelQuery new: a model view makes a query (extentOf:, from:via:, fromRoot:, query:)'.

PBModelQuery class >> view: aModelView tree: aTree
  ^ self basicNew _setView: aModelView tree: aTree.

PBModelQuery >> _setView: aModelView tree: aTree
  "Runs once, on a fresh instance."
  view isNil ifFalse: [^ PBUserError signal: 'PBModelQuery is immutable'].
  view := aModelView.
  tree := aTree.
  ^ self.

PBModelQuery >> view
  ^ view.

"rc6's tree: a new PBItemMap, its values copies."
PBModelQuery >> asTree
  ^ PBSemanticQueryEngine _copyTree: tree.

"A new query whose tree has aValue at aKey."
PBModelQuery >> _with: aKey value: aValue
  | copy |
  copy := self asTree.
  copy at: aKey put: aValue.
  ^ PBModelQuery view: view tree: copy.

PBModelQuery >> where: aCondition
  | condition |
  condition := PBAttr _conditionOf: aCondition.
  (tree includesKey: 'where') ifTrue: [condition := { 'and'. PBSemanticQueryEngine _copyTree: (tree at: 'where'). condition }].
  ^ self _with: 'where' value: condition.

"An order_by item: [term, dir], or ['aggregate', dir] for the Symbol #aggregate (isSymbol, never =)."
PBModelQuery class >> _orderItem: aKey descending: aBoolean
  | direction |
  (aBoolean == true or: [aBoolean == false]) ifFalse: [
    ^ PBValidationError signal: 'descending: takes a Boolean, not ' , aBoolean printString].
  direction := aBoolean ifTrue: ['desc'] ifFalse: ['asc'].
  aKey isSymbol ifTrue: [
    aKey == #aggregate ifFalse: [
      ^ PBValidationError signal: 'orderBy: takes a path String, a PBAttr or #aggregate, not the Symbol '
        , aKey printString].
    ^ { 'aggregate'. direction }].
  ^ { PBAttr termOf: aKey. direction }.

PBModelQuery >> orderBy: aKey
  ^ self orderBy: aKey descending: false.

PBModelQuery >> orderBy: aKey descending: aBoolean
  | item |
  item := PBModelQuery _orderItem: aKey descending: aBoolean.
  ^ self _with: 'order_by' value: { item } , (PBSemanticQueryEngine _copyTree: (tree at: 'order_by' ifAbsent: [#()])) asArray.

PBModelQuery >> thenBy: aKey
  ^ self thenBy: aKey descending: false.

PBModelQuery >> thenBy: aKey descending: aBoolean
  | item |
  (tree includesKey: 'order_by') ifFalse: [^ PBUserError signal: 'thenBy: needs an order: send orderBy: first'].
  item := PBModelQuery _orderItem: aKey descending: aBoolean.
  ^ self _with: 'order_by' value: (PBSemanticQueryEngine _copyTree: (tree at: 'order_by')) asArray , { item }.

PBModelQuery >> take: anInteger
  | limit |
  limit := anInteger.
  ((tree includesKey: 'limit') and: [anInteger isInteger and: [(tree at: 'limit') isInteger]]) ifTrue: [
    limit := anInteger min: (tree at: 'limit')].
  ^ self _with: 'limit' value: limit.

PBModelQuery >> project: anArray
  (anArray isString or: [anArray isClassObject or: [(anArray respondsTo: #asArray) not]]) ifTrue: [
    ^ PBValidationError signal: 'project: takes an Array of paths (dotted Strings), not ' , anArray printString].
  ^ self _with: 'select' value: anArray asArray copy.

PBModelQuery >> ofType: aTypeName
  ^ self _with: 'of_type' value: aTypeName.

PBModelQuery >> aggregate: aPBAggregate
  (aPBAggregate isClassObject not and: [aPBAggregate isKindOf: PBAggregate]) ifFalse: [
    ^ PBValidationError signal: 'aggregate: takes a PBAggregate (PBAggregate count, sum:, min:, max:, avg:), not '
      , aPBAggregate printString].
  ^ self _with: 'aggregate' value: aPBAggregate asTree.

PBModelQuery >> groupBy: anArray
  (anArray isString or: [anArray isClassObject or: [(anArray respondsTo: #asArray) not]]) ifTrue: [
    ^ PBValidationError signal: 'groupBy: takes an Array of terms (a PBAttr or a path String each), not '
      , anArray printString].
  ^ self _with: 'group_by' value: (anArray asArray collect: [:each | PBAttr termOf: each]).

PBModelQuery >> asOf: aRefText
  ^ self _with: 'as_of' value: aRefText.

PBModelQuery >> since: aRefTextOrInteger
  ^ self _with: 'since' value: aRefTextOrInteger.

PBModelQuery >> validAt: aDateOrDateTime
  ^ self _with: 'valid_at' value: aDateOrDateTime.

"--- terminals ---"

PBModelQuery >> answer
  ^ PBModelAnswer on: (view session query: self asTree members: false).

PBModelQuery >> asArray
  ^ self answer rows.

PBModelQuery >> do: aBlock
  self asArray do: aBlock.

PBModelQuery >> first
  | rows |
  rows := self asArray.
  rows isEmpty ifTrue: [^ PBUserError signal: 'first of an empty model query; use firstOrNil when no row is expected'].
  ^ rows first.

PBModelQuery >> firstOrNil
  | rows |
  rows := self asArray.
  ^ rows isEmpty ifTrue: [nil] ifFalse: [rows first].

"The PBEntityVersions the rows read (rc6's query(tree, members=True) 'members')."
PBModelQuery >> members
  (tree includesKey: 'aggregate') ifTrue: [
    ^ PBUserError signal: 'members of a model query with an aggregate: its rows are figures, not entities; ask the query without aggregate:'].
  ^ ((view session query: self asTree members: true) at: 'members' ifAbsent: [#()]) asArray.

PBModelQuery >> printOn: aStream
  aStream nextPutAll: 'PBModelQuery('; print: (PBItemMap keysOf: tree) asArray; nextPut: $).

"=== PBModelAnswer ============================================================================="

PBModelAnswer class >> new
  ^ PBUserError signal: 'PBModelAnswer new: a model query answers one (answer)'.

PBModelAnswer class >> on: anAnswerMap
  ^ self basicNew _setData: anAnswerMap.

PBModelAnswer >> _setData: anAnswerMap
  "Runs once, on a fresh instance."
  data isNil ifFalse: [^ PBUserError signal: 'PBModelAnswer is immutable'].
  data := anAnswerMap.
  ^ self.

PBModelAnswer >> _at: aKey
  ^ (data at: aKey ifAbsent: [#()]) copy.

PBModelAnswer >> rows  ^ (data at: 'rows' ifAbsent: [#()]) asArray copy.
PBModelAnswer >> query  ^ PBSemanticQueryEngine _copyTree: (data at: 'query' ifAbsent: [#()]).
PBModelAnswer >> diagnostics  ^ PBCatalogItems copy: (data at: 'diagnostics' ifAbsent: [#()]).
PBModelAnswer >> caveats  ^ PBCatalogItems copy: (data at: 'caveats' ifAbsent: [#()]).
PBModelAnswer >> explain  ^ PBCatalogItems copy: (data at: 'explain' ifAbsent: [#()]).
PBModelAnswer >> terms  ^ PBCatalogItems copy: (data at: 'terms' ifAbsent: [#()]).

PBModelAnswer >> version
  ^ (data at: 'version') at: 'number'.

PBModelAnswer >> versionRef
  ^ (data at: 'version') at: 'ref'.

"rc6's answer as data: a copy (its maps and Arrays copied; rows, values and handles shared)."
PBModelAnswer >> asDictionary
  ^ PBCatalogItems copy: data.

PBModelAnswer >> printOn: aStream
  aStream nextPutAll: 'PBModelAnswer('; print: self rows size; nextPutAll: ' rows, version '; print: self version;
    nextPut: $).
