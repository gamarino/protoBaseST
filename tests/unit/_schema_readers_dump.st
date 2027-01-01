"The answers of every reader of the verified catalog model and of the schema's parts, rendered without classes, for
 the BASE-vs-HEAD differential of the values work (Task 13c, decisions V-30 and V-33; kept in tests/ since Task 13c
 fix round 1): schema_readers_differential.sh runs it at HEAD and compares its normalized output with the answers
 recorded at BASE 0a874a8 (schema_readers_base.txt.gz, made by the same program over BASE's src). Every reader is
 asked over the same catalogs (the ERP modules and the kit's acme modules, before and after four accepted
 migrations, and a transaction's pending model), and every answer is rendered without its classes: an ordered map
 (a PBItemMap, a PBValueItemMap, a PBFrozenDict) as M{...} in its order, a map without an order (a plain
 Dictionary, a ValueMap) as U{...} with its pairs sorted, a list (an Array, an OrderedCollection, a ValueSequence, a
 PBFrozenList) as L[...], a PBTuple as T[...], a refusal as its class and text. A seeded generator picks further
 (type, name) questions, junk names included. The changed predicates (repr, pyEqual, plain, copy, JSON, check) are
 asked over plain values at BASE and over the same values as value forms at HEAD (identity at BASE, where
 PBValueItemMap does not exist).
 Usage: protost _schema_readers_dump.st <work dir>"
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_pricing'.
Import from: 'protobase/modules/erp_labels'.
Import from: 'protobase/modules/erp_crm'.
Import from: 'protobase/modules/erp_forecast'.
Import from: 'protobase/modules/erp_regions'.
Import from: 'protobase/modules/erp_rules'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.

Object subclass: #Dump classVariableNames: 'Out Seed'.

Dump class >> start
  Out := WriteStream on: String new.
  Seed := 12345.

Dump class >> line: aString
  Out nextPutAll: aString; nextPut: Character lf.

Dump class >> contents
  ^ Out contents.

"A deterministic pseudo-random integer in 1..n (an LCG; the same sequence at BASE and HEAD)."
Dump class >> next: n
  Seed := (Seed * 1103515245 + 12345) \\ 2147483648.
  ^ (Seed // 65536) \\ n + 1.

Dump class >> isUnordered: x
  x isClassObject ifTrue: [^ false].
  ^ x class == Dictionary or: [x isKindOf: ValueMap].

Dump class >> isMap: x
  x isClassObject ifTrue: [^ false].
  ^ (x isKindOf: Dictionary) or: [x class name = 'PBValueItemMap' or: [x isKindOf: PBFrozenDict]].

Dump class >> isList: x
  x isClassObject ifTrue: [^ false].
  x isString ifTrue: [^ false].
  ^ (x isKindOf: Array) or: [(x isKindOf: OrderedCollection) or: [(x isKindOf: ValueSequence) or: [x isKindOf: PBFrozenList]]].

Dump class >> r: x
  | out |
  x isNil ifTrue: [^ 'nil'].
  (self isUnordered: x) ifTrue: [| pairs |
    pairs := OrderedCollection new.
    x keysAndValuesDo: [:k :v | pairs add: (self r: k) , ': ' , (self r: v)].
    ^ 'U{' , (', ' join: (pairs asArray sorted: [:a :b | a <= b])) , '}'].
  (x isKindOf: PBTuple) ifTrue: [^ 'T' , (self r: x asArray)].
  (self isMap: x) ifTrue: [
    out := WriteStream on: String new.
    out nextPutAll: 'M{'.
    (PBItemMap keysOf: x) do: [:k | out nextPutAll: (self r: k); nextPutAll: ': '; nextPutAll: (self r: (x at: k)); nextPutAll: ', '].
    out nextPutAll: '}'.
    ^ out contents].
  (self isList: x) ifTrue: [
    out := WriteStream on: String new.
    out nextPutAll: 'L['.
    x asArray do: [:each | out nextPutAll: (self r: each); nextPutAll: ', '].
    out nextPutAll: ']'.
    ^ out contents].
  (x isKindOf: Set) ifTrue: [^ 'S' , (self r: ((x asArray collect: [:e | self r: e]) sorted: [:a :b | a <= b]))].
  (x isKindOf: PBEndIndex) ifTrue: [
    ^ 'EndIndex(' , (self r: { x owner. x end. x memberType. x inverse. x ordered. x records. x indexes. x key.
      x refusal. x entries }) , ')'].
  (x isKindOf: ByteArray) ifTrue: [^ 'B' , x size printString , ':' , x hash printString].
  ^ x printString.

"aBlock's answer rendered, or its refusal: class and text."
Dump class >> ask: aLabel do: aBlock
  | answer |
  answer := [self r: aBlock value] on: Error do: [:e | e return: 'ERR ' , e class name , ' ' , e messageText printString].
  self line: aLabel , ' => ' , answer.

"The value form of a plain value at HEAD (each map a PBValueItemMap, each list a ValueSequence, at any depth); the
 value itself at BASE."
Dump class >> valued: x
  | cls |
  cls := Smalltalk at: #PBValueItemMap ifAbsent: [nil].
  cls isNil ifTrue: [^ x].
  ((self isMap: x) and: [(x isKindOf: PBFrozenDict) not]) ifTrue: [^ cls on: x collect: [:k :v | self valued: v]].
  ((x isKindOf: Array) or: [x isKindOf: OrderedCollection]) ifTrue: [
    ^ ValueSequence withAll: (x asArray collect: [:each | self valued: each])].
  ^ x.

"The end index of anOwner's end anEnd: the engine selector at BASE, the public one at HEAD."
Dump class >> endIndex: aSchema owner: anOwner end: anEnd
  (aSchema respondsTo: #endIndexOf:end:) ifTrue: [^ aSchema endIndexOf: anOwner end: anEnd].
  ^ aSchema _endIndexOf: anOwner end: anEnd.

Dump class >> keyedEnds: aSchema type: aType attribute: anAttribute role: aRole
  (aSchema respondsTo: #keyedEndsOf:attribute:role:) ifTrue: [^ aSchema keyedEndsOf: aType attribute: anAttribute role: aRole].
  ^ aSchema _keyedEndsOf: aType attribute: anAttribute role: aRole.

Dump class >> schema: aSchema session: aSession label: aLabel
  | model types names entities |
  model := aSchema model.
  entities := aSchema entities.
  self ask: aLabel , ' model' do: [model].
  self ask: aLabel , ' canonical' do: [PBCatalogModel canonicalBytes: model].
  self ask: aLabel , ' check' do: [PBCatalogModel check: model].
  self ask: aLabel , ' toAtoms' do: [(PBCatalogModel toAtoms: model) printString size].
  self ask: aLabel , ' codeModel' do: [PBSemanticStore codeModel: model].
  self ask: aLabel , ' repr module_set' do: [PBCatalogModel repr: (model at: 'module_set')].
  self ask: aLabel , ' pyRepr module_set' do: [PBCodec _pyRepr: (model at: 'module_set')].
  self ask: aLabel , ' catalog' do: [aSession catalog].
  self ask: aLabel , ' retiredBy' do: [aSchema _retiredBy].
  self ask: aLabel , ' jsonText module_set' do: [PBNotation jsonText: (model at: 'module_set')].
  self ask: aLabel , ' jsonText modules' do: [PBNotation jsonText: (model at: 'modules')].
  types := ((entities keys asArray) sorted: [:a :b | a <= b]) , { 'no.such.Type'. nil. 7 }.
  types do: [:type |
    | members t |
    t := aLabel , ' ' , type printString.
    self ask: t , ' has' do: [aSchema has: type].
    self ask: t , ' entity' do: [aSchema _entity: type].
    self ask: t , ' subtypes' do: [aSchema _subtypesOf: type].
    self ask: t , ' singleEnds' do: [(aSchema _singleEndsOf: type) collect: [:e | e at: 'name']].
    self ask: t , ' invariants' do: [aSchema _invariantsOf: type].
    self ask: t , ' relKeys' do: [aSchema _relKeysOf: type].
    self ask: t , ' members' do: [aSchema _members: type].
    self ask: t , ' aggregatesByEnd' do: [aSchema _aggregatesByEnd: type].
    self ask: t , ' operands' do: [| n | n := [(aSchema _invariantsOf: type) size] on: Error do: [:e | e return: 0].
      (1 to: n) asArray collect: [:i | aSchema _operandsOf: type at: i]].
    self ask: t , ' jsonText' do: [PBNotation jsonText: (entities at: type ifAbsent: [nil])].
    self ask: t , ' plannable' do: [aSchema plannable: type].
    self ask: t , ' linearization' do: [PBComposition linearizationOf: type in: model].
    self ask: t , ' repr' do: [PBCatalogModel repr: (entities at: type ifAbsent: [nil])].
    self ask: t , ' describe' do: [aSession describe: type].
    self ask: t , ' describe json' do: [| w | w := WriteStream on: String new. PBSemanticJson writeJson: (PBSemanticJson toJson: (aSession describe: type)) on: w. w contents].
    self ask: t , ' notation' do: [PBCatalogItems describe: (entities at: type ifAbsent: [nil])].
    self ask: t , ' writer is:a:' do: [types collect: [:other | aSchema is: type a: other]].
    members := [(aSchema _members: type) asArray] on: Error do: [:e | e return: #()].
    names := OrderedCollection new.
    members do: [:m |
      names add: (m at: 'name').
      ((m at: 'aliases' ifAbsent: [nil]) ifNil: [#()]) do: [:a | names add: a].
      (m includesKey: 'storage') ifTrue: [names add: (m at: 'storage')]].
    (((entities at: type ifAbsent: [nil]) ifNil: [#()] ifNotNil: [:e | e at: 'intents' ifAbsent: [#()]]) ifNil: [#()]) do: [:i |
      names add: (i at: 'name')].
    names add: 'nope'; add: ''; add: '_x'.
    names do: [:name |
      | n |
      n := t , ' ' , name printString.
      self ask: n , ' element' do: [aSchema element: type name: name].
      self ask: n , ' includesName retiredNamed' do: [{ (aSchema _elementMapOf: type) includesName: name.
        (aSchema _elementMapOf: type) retiredNamed: name }].
      self ask: n , ' lookup' do: [aSchema lookup: type name: name].
      self ask: n , ' currentName' do: [aSchema currentName: type name: name].
      self ask: n , ' moved' do: [aSchema moved: type name: name].
      self ask: n , ' notRetired' do: [aSchema checkNotRetired: type name: name where: 'read'].
      self ask: n , ' written' do: [aSchema writtenName: type name: name where: 'write'].
      self ask: n , ' answers' do: [aSchema answers: type name: name].
      self ask: n , ' intent' do: [aSchema intent: type name: name].
      self ask: n , ' computedKind' do: [aSchema computedKind: type name: name].
      self ask: n , ' aggregatesOver' do: [aSchema _aggregatesOf: type over: name].
      self ask: n , ' endIndex' do: [self endIndex: aSchema owner: type end: name].
      self ask: n , ' keyedEnds attribute' do: [self keyedEnds: aSchema type: type attribute: name role: nil].
      self ask: n , ' keyedEnds role' do: [self keyedEnds: aSchema type: type attribute: nil role: name]]].
  "Seeded random questions over every type and name, junk included."
  names := OrderedCollection new.
  entities keysAndValuesDo: [:k :e |
    names add: k.
    (e at: 'attributes' ifAbsent: [#()]) do: [:m | names add: (m at: 'name')].
    (e at: 'roles' ifAbsent: [#()]) do: [:m | names add: (m at: 'name')]].
  names := (names asArray sorted: [:a :b | a <= b]) , #('zz' 'a b' '-' 'erp.' 'Product').
  1 to: 400 do: [:i |
    | type name |
    type := names at: (self next: names size).
    name := names at: (self next: names size).
    self ask: aLabel , ' random ' , i printString , ' ' , type , ' ' , name do: [{
      aSchema element: type name: name. aSchema lookup: type name: name. aSchema is: type a: name.
      [aSchema moved: type name: name] on: Error do: [:e | e messageText].
      [(self endIndex: aSchema owner: type end: name) refusal] on: Error do: [:e | e messageText].
      [self keyedEnds: aSchema type: type attribute: name role: nil] on: Error do: [:e | e messageText] }]].

Dump class >> predicates
  | samples |
  samples := {
    nil. 'text'. 7. true. #(). #(1 2). { 'a'. #('b' 'c') }. PBTuple withAll: #(1 2). PBFrozenList withAll: #(1 2).
    PBItemMap new. (PBItemMap new at: 'b' put: 1; at: 'a' put: #(2 3); yourself).
    (PBItemMap new at: 'x' put: (PBItemMap new at: 'y' put: #('z'); yourself); yourself).
    (Dictionary new at: 'k' put: 'v'; yourself). PBFrozenDict withAssociations: { 'k' -> 'v' } }.
  samples doWithIndex: [:plain :i |
    | v l |
    v := self valued: plain.
    l := 'predicate ' , i printString.
    self ask: l , ' repr' do: [PBCatalogModel repr: v].
    self ask: l , ' pyRepr' do: [PBCodec _pyRepr: v].
    self ask: l , ' pyTypeName' do: [PBCatalogModel pyTypeName: v].
    self ask: l , ' isDict isList isListOrTuple isFalsy' do: [{ PBCatalogModel _isDict: v. PBCatalogModel _isList: v.
      PBCatalogModel _isListOrTuple: v. PBCatalogModel _isFalsy: v }].
    self ask: l , ' frozen' do: [PBCatalogModel frozen: v].
    self ask: l , ' statements isMap isSequence' do: [{ PBStatements _isMap: v. PBStatements _isSequence: v }].
    self ask: l , ' plain' do: [PBStatements plain: v].
    self ask: l , ' codec canonical' do: [PBCodec canonical: v].
    self ask: l , ' statements canonical' do: [PBStatements canonical: v].
    self ask: l , ' items plain' do: [PBCatalogItems plain: v].
    self ask: l , ' items copy' do: [PBCatalogItems copy: v].
    self ask: l , ' items describe' do: [PBCatalogItems describe: v].
    self ask: l , ' json' do: [| w | w := WriteStream on: String new. PBSemanticJson writeJson: (PBSemanticJson toJson: v) on: w. w contents].
    self ask: l , ' keysOf' do: [(self isMap: v) ifTrue: [PBItemMap keysOf: v] ifFalse: ['-']].
    samples doWithIndex: [:other :j |
      self ask: l , ' pyEqual ' , j printString do: [{ PBStatements _pyEqual: v to: other.
        PBStatements _pyEqual: other to: v. PBStatements sameValue: v with: other }]]].

| work space db session ann t pending |
Dump start.
work := Smalltalk arguments first.
space := PBObjectSpace storage: (PBFileStorage path: work , '/space').
[db := space newDatabase: 'db'.
 #('erp_model' 'erp_sales' 'erp_pricing' 'erp_labels' 'erp_crm' 'erp_forecast' 'erp_regions' 'erp_rules' 'acme_sales')
   do: [:name | db run: [:tx | tx installModule: name]].
 session := db newTransaction semanticSession.
 Dump schema: (PBEntityReader on: session) schema session: session label: 'installed'.
 ann := PBAttribution agent: 'ann'.
 #(#('rename' 'erp.Product.sku' 'code') #('rename' 'erp.User.name' 'display_name') #('retire' 'erp.Distributor.territory' nil))
   do: [:each | | sid |
     sid := db run: [:tx | tx semanticSession proposeMigration: each first about: (each at: 2)
       to: (each last isNil ifTrue: [nil] ifFalse: [PBItemMap new at: 'name' put: each last; yourself])
       conversion: nil reason: nil] attributedTo: ann.
     db run: [:tx | tx semanticSession accept: sid] attributedTo: ann.
     (each at: 2) = 'erp.Product.sku' ifTrue: [db backfill: sid attributedTo: ann]].
 db run: [:tx | tx semanticSession accept: (tx semanticSession proposeMigration: 'change_type' about: 'erp.Individual.email'
     to: (PBItemMap new at: 'value_type' put: 'int'; yourself) conversion: #('const' 0) reason: nil)] attributedTo: ann.
 db run: [:tx | tx semanticSession accept: (tx semanticSession propose: 'definition' about: 'erp.Product'
     value: (PBItemMap new at: 'en' put: 'A thing for sale'; yourself))] attributedTo: ann.
 session := db newTransaction semanticSession.
 Dump schema: (PBEntityReader on: session) schema session: session label: 'migrated'.
 t := db newTransaction.
 [t installModule: 'acme_delivery'.
  pending := t semanticSession.
  Dump schema: (PBEntityReader on: pending) schema session: pending label: 'pending'] ensure: [t abort].
 Dump predicates]
  ensure: [space close].
Transcript show: Dump contents.
