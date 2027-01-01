"EXPECT: ok 10"
"End indexes and keyed ends computed once per schema (values phases 1-3, Task 10, M3, M4, decision V-26). The end
 index of a many end (PBEntityWriter _endIndex:end:, PBSchema endIndexOf:end:) and the maintained-key ends a write
 re-keys (PBEntityWriter _keyedEnds:attribute:role:, PBSchema keyedEndsOf:attribute:role:) are parts of the schema.
 They are compared with the pre-change methods (OracleEnds and OracleEndIndex below) field by field: every
 (owner, end) of a catalog, each member's name and alias, plus absent names and values that are no name; and every
 (type, attribute, role) a write asks, each attribute and each role of each type, plus nil and absent names.
 Refusals are compared by class and text, an end index's refusal (its check) by its text.

 The catalogs: the ERP modules with the kit's acme_sales and acme_delivery; rc6's fixture modules with maintained
 keys, maintained aggregates, member indexes, identified relationships and ordered ends (acme_keyed, acme_idn,
 acme_idx, acme_idx_late, acme_t13, acme_rel_base), each installed into a space protoBaseST writes; and two models
 built by hand: one with every shape an end index refuses, a key through an alias, a subtype of a key's target and a
 retired end, and one where an attribute and a role share a name (every keyed-ends question there refuses).
 The work directory is a new mktemp -d under $WORK/scratch when WORK is set, else under ../interop/out; it is left
 in place."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_acmefixtures'.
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

"The oracle of one end index: PBEndIndex >> _setSchema:owner:end:element: at 20b05b9 (entitywrites.st), a copy,
 with the readers and the check it had. Since Task 13c fix round 1 PBEndIndex is a value class, which an ordinary
 class cannot subclass, so the oracle holds the same fields on its own."
Object subclass: #OracleEndIndex instanceVariableNames: 'owner end memberType inverse ordered records indexes key refusal'.
OracleEndIndex class >> schema: aSchema owner: anOwner end: anEnd element: anElement
  ^ self basicNew _setSchema: aSchema owner: anOwner end: anEnd element: anElement.
OracleEndIndex class >> storageKey: aSchema type: aTypeName name: aName
  ^ PBEndIndex storageKey: aSchema type: aTypeName name: aName.
OracleEndIndex >> owner
  ^ owner.
OracleEndIndex >> end
  ^ end.
OracleEndIndex >> memberType
  ^ memberType.
OracleEndIndex >> inverse
  ^ inverse.
OracleEndIndex >> ordered
  ^ ordered.
OracleEndIndex >> records
  ^ records.
OracleEndIndex >> indexes
  ^ indexes.
OracleEndIndex >> key
  ^ key.
OracleEndIndex >> refusal
  ^ refusal.
OracleEndIndex >> entries
  ^ key notNil.
OracleEndIndex >> check
  refusal isNil ifFalse: [^ PBNotSupportedError signal: refusal].
OracleEndIndex >> _setSchema: aSchema owner: anOwner end: anEnd element: anElement
  | entity where inverseElement paths plain identified |
  owner isNil ifFalse: [^ PBUserError signal: 'PBEndIndex is immutable'].
  owner := anOwner.
  end := anEnd.
  memberType := anElement at: 'target'.
  inverse := anElement at: 'inverse' ifAbsent: [nil].
  ordered := (anElement at: 'ordered' ifAbsent: [false]) == true.
  entity := aSchema _entity: memberType.
  identified := entity notNil and: [(entity at: 'identified' ifAbsent: [false]) == true].
  records := entity notNil and: [(entity includesKey: 'roles') and: [identified not]].
  indexes := #().
  where := 'The end ' , (PBStatements repr: anEnd) , ' of ' , (PBStatements repr: anOwner).
  (anElement at: 'binding' ifAbsent: ['identity']) = 'identity' ifFalse: [
    refusal := where , ' is a many end bound by version; this release binds a one end only'.
    ^ self].
  inverseElement := inverse isNil ifTrue: [nil] ifFalse: [aSchema element: memberType name: inverse].
  paths := ((anElement at: 'index_by' ifAbsent: [nil]) ifNil: [#()]) asOrderedCollection.
  (inverseElement notNil and: [(inverseElement includesKey: 'target') and: [PBEntityReader isSingleEnd: inverseElement]])
    ifTrue: [((inverseElement at: 'index_by' ifAbsent: [nil]) ifNil: [#()]) do: [:path |
      (paths includes: path) ifFalse: [paths addLast: path]]].
  plain := OrderedCollection new.
  paths do: [:path | | steps name role target |
    steps := (path subStrings: '.') asArray.
    name := 'by_' , ('_' join: steps).
    steps size = 1
      ifTrue: [plain addLast: { name. self class storageKey: aSchema type: memberType name: path. path }]
      ifFalse: [
        role := aSchema lookup: memberType name: steps first.
        target := (role isNil or: [(role includesKey: 'target') not])
          ifTrue: [nil]
          ifFalse: [aSchema lookup: (role at: 'target') name: (steps at: 2)].
        (steps size ~= 2 or: [role isNil or: [(role includesKey: 'target') not or: [(PBEntityReader isSingleEnd: role) not
            or: [(role at: 'binding' ifAbsent: ['identity']) ~= 'identity' or: [target isNil
            or: [(target includesKey: 'target') or: [(target at: 'kind' ifAbsent: ['field']) ~= 'field']]]]]]])
          ifTrue: [
            refusal := where , ': the index path ' , (PBStatements repr: path) , ' is neither a member attribute nor an '
              , 'identity role followed by a stored field of its target'.
            ^ self].
        key notNil ifTrue: [
          refusal := where , ' declares two maintained keys (' , (PBStatements repr: (key at: 3)) , ', '
            , (PBStatements repr: path) , '); an entry has one key'.
          ^ self].
        key := { steps first. steps at: 2. path. name. role at: 'target' }]].
  (key notNil and: [plain notEmpty]) ifTrue: [
    refusal := where , ' declares a maintained key (' , (PBStatements repr: (key at: 3)) , ') beside member paths ('
      , (PBConstraints pyNames: (plain collect: [:p | p at: 3]) asArray) , '); its entries index the key only'.
    ^ self].
  (key notNil and: [inverseElement isNil
      or: [((aSchema element: memberType name: key first) at: 'inverse' ifAbsent: [nil]) isNil]]) ifTrue: [
    refusal := where , ' declares the maintained key ' , (PBStatements repr: (key at: 3)) , ', and a re-key finds its '
      , 'entries through the inverses of this end and of the member''s role ' , (PBStatements repr: key first)
      , ', which one of them lacks'.
    ^ self].
  (plain notEmpty and: [records not]) ifTrue: [
    refusal := where , ': the index paths ' , (PBConstraints pyNames: (plain collect: [:p | p at: 3]) asArray)
      , ' index stored attributes of records, and this end holds '
      , (identified ifTrue: ['the handles of the identified relationship''s atoms'] ifFalse: ['entity handles']).
    ^ self].
  indexes := key notNil
    ifTrue: [{ { key at: 4. 'key' } }]
    ifFalse: [(plain collect: [:p | { p first. p at: 2 } ]) asArray].
  ^ self.

"A writer over a hand-made schema (no session): PBEntityWriter's methods over the schema it is given. It overrides
 schema only."
PBEntityWriter subclass: #HandWriter instanceVariableNames: 'handSchema'.
HandWriter class >> on: aSchema
  ^ self basicNew _setHand: aSchema.
HandWriter >> _setHand: aSchema
  handSchema := aSchema.
HandWriter >> schema
  ^ handSchema.

"The oracle of the writer's questions: PBEntityWriter >> _endIndex:end:, _keyedEnds:attribute:role:, and the
 _elementsOf: and _is:a: they read, at 20b05b9 (entitywrites.st), over a schema. Copies, never called by src/."
Object subclass: #OracleEnds.
OracleEnds class >> elementsOf: aSchema type: aTypeName
  ^ (aSchema _members: aTypeName) reject: [:each | (each at: 'retired' ifAbsent: [false]) == true].
OracleEnds class >> is: aSchema type: aTypeName a: aSupertype
  ^ (aSchema has: aSupertype) and: [(PBComposition subtypesOf: aSupertype in: aSchema model) includes: aTypeName].
OracleEnds class >> endIndex: aSchema type: aTypeName end: anEnd
  ^ OracleEndIndex schema: aSchema owner: aTypeName end: anEnd element: (aSchema element: aTypeName name: anEnd).
OracleEnds class >> keyedEnds: aSchema type: aTypeName attribute: anAttributeOrNil role: aRoleOrNil
  | out |
  out := OrderedCollection new.
  (PBCatalogModel _keysOf: aSchema entities) do: [:ownerName |
    (aSchema has: ownerName) ifTrue: [
      (self elementsOf: aSchema type: ownerName) do: [:element |
        ((element includesKey: 'target') and: [(PBEntityReader isSingleEnd: element) not]) ifTrue: [| info |
          info := self endIndex: aSchema type: ownerName end: (element at: 'name').
          (info refusal isNil and: [info key notNil]) ifTrue: [
            ((anAttributeOrNil notNil and: [(info key at: 2) = anAttributeOrNil
                and: [self is: aSchema type: aTypeName a: (info key at: 5)]])
              or: [aRoleOrNil notNil and: [(info key at: 1) = aRoleOrNil and: [self is: aSchema type: aTypeName a: info memberType]]])
              ifTrue: [out addLast: info]]]]]].
  ^ out asArray.

"Every field of an end index, and what its check answers. Its sequences are compared as Arrays: since Task 13c
 (V-30) the part's indexes and key are ValueSequences, the oracle's Arrays, and a ValueSequence is never = an Array
 (schema_ends_private.st pins their class)."
Object subclass: #Fields.
Fields class >> plain: aValue
  ^ ((aValue isKindOf: Array) or: [aValue isKindOf: ValueSequence])
    ifTrue: [aValue asArray collect: [:each | self plain: each]]
    ifFalse: [aValue].
Fields class >> of: anInfo
  ^ { anInfo owner. anInfo end. anInfo memberType. anInfo inverse. anInfo ordered. anInfo records.
    self plain: anInfo indexes. self plain: anInfo key. anInfo refusal. anInfo entries.
    [anInfo check. nil] on: PBNotSupportedError do: [:e | e return: e messageText] }.

"{ answer's fields or nil. refusal class or nil. refusal text or nil } of aBlock; anAnswerBlock maps the answer."
Object subclass: #Outcome.
Outcome class >> of: aBlock as: anAnswerBlock
  ^ [{ anAnswerBlock value: aBlock value. nil. nil }] on: Error do: [:e | e return: { nil. e class name asString. e messageText }].
Outcome class >> end: aBlock
  ^ self of: aBlock as: [:info | Fields of: info].
Outcome class >> ends: aBlock
  ^ self of: aBlock as: [:infos | ((infos isKindOf: Array) or: [infos isKindOf: ValueSequence])
    ifTrue: [infos asArray collect: [:each | Fields of: each]] ifFalse: [infos]].

"Every difference between a writer over aSchema and the oracle over aTypeNames; each entry is a String that names it.
 The counts say what was asked, so that an empty comparison cannot pass: { wrong. ends asked. ends refused (check).
 keyed asked. keyed answered non-empty. questions that signal }."
Object subclass: #Compare.
Compare class >> namesOf: aMembers
  | names |
  names := #().
  aMembers do: [:each | names := names , { each at: 'name' } , ((each at: 'aliases' ifAbsent: [nil]) ifNil: [#()]) asArray].
  "The words a part key could not tell apart: a long Symbol of each long name (its repr differs from its String's),
   '-' (the key's nil) and a name holding a space (the key's separator)."
  names := names , ((names select: [:each | each size > 6]) collect: [:each | each asSymbol]) asArray.
  ^ names , { 'no_such_end'. ''. nil. 7. '-'. 'b c'. 'a b' }.
Compare class >> writer: aWriter types: aTypeNames
  | schema wrong ends refused keyed found signals |
  schema := aWriter schema.
  wrong := OrderedCollection new.
  ends := 0. refused := 0. keyed := 0. found := 0. signals := 0.
  aTypeNames do: [:type |
    | members attributes roles |
    members := OracleSchemaMembers of: schema type: type.
    attributes := (self namesOf: (members reject: [:each | each includesKey: 'target'])) allButLast: 7.
    roles := (members select: [:each | each includesKey: 'target']) collect: [:each | each at: 'name'].
    (self namesOf: members) do: [:name |
      | mine theirs |
      ends := ends + 1.
      mine := Outcome end: [aWriter _endIndex: type end: name].
      theirs := Outcome end: [OracleEnds endIndex: schema type: type end: name].
      mine = theirs ifFalse: [wrong add: '_endIndex:end: ' , type printString , ' ' , name printString].
      (theirs at: 1) notNil ifTrue: [((theirs at: 1) at: 11) notNil ifTrue: [refused := refused + 1]].
      (theirs at: 2) notNil ifTrue: [signals := signals + 1]].
    ((attributes collect: [:a | { a. nil }]) , (roles collect: [:r | { nil. r }])
        , { { nil. nil }. { 'no_such_attribute'. nil }. { nil. 'no_such_role' } }
        , ((attributes isEmpty or: [roles isEmpty]) ifTrue: [#()] ifFalse: [{ { attributes first. roles first } }]))
      do: [:pair |
        | mine theirs |
        keyed := keyed + 1.
        mine := Outcome ends: [aWriter _keyedEnds: type attribute: pair first role: pair last].
        theirs := Outcome ends: [OracleEnds keyedEnds: schema type: type attribute: pair first role: pair last].
        mine = theirs ifFalse: [wrong add: '_keyedEnds: ' , type printString , ' ' , pair printString].
        ((theirs at: 1) notNil and: [(theirs at: 1) notEmpty]) ifTrue: [found := found + 1].
        (theirs at: 2) notNil ifTrue: [signals := signals + 1]]].
  ^ { wrong asArray. ends. refused. keyed. found. signals }.

"The members of a type, retired ones included, read from the model (as the schema reads them)."
Object subclass: #OracleSchemaMembers.
OracleSchemaMembers class >> of: aSchema type: aTypeName
  | entity |
  entity := aSchema _entity: aTypeName.
  entity isNil ifTrue: [^ #()].
  ^ (entity at: 'attributes' ifAbsent: [#()]) asArray , (entity at: 'roles' ifAbsent: [#()]) asArray.

| c scratch tree space typesOf installed result el entities hand dup |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/schema-ends.XXXXXX' }) output trimSeparators.
typesOf := [:schema | ((schema entities keys asArray) sorted: [:a :b | a <= b]) , { 'no.such.Type'. nil. 7 }].
"A space with aModules installed: its writer's answers against the oracle's, then the part kept once."
installed := [:label :aModules :aBlock | | held |
  space := PBObjectSpace storage: (PBFileStorage path: tree , '/' , label).
  [| db writer |
   db := space newDatabase: 'db'.
   aModules do: [:name | db run: [:t | t installModule: name]].
   writer := PBEntityWriter on: db newTransaction semanticSession.
   result := Compare writer: writer types: (typesOf value: writer schema).
   ('note ' , label , ': ends asked, refused, keyed asked, found, signalled ' , (result allButFirst) printString) displayNl.
   held := aBlock value: writer value: result]
    ensure: [space close].
  held].

installed value: 'erp' value: #('erp_model' 'erp_sales' 'erp_pricing' 'erp_labels' 'erp_crm' 'erp_forecast'
    'erp_regions' 'erp_rules' 'acme_sales' 'acme_delivery')
  value: [:writer :r |
    c that: 'the ERP and kit modules: every end index and keyed-ends answer and refusal is the pre-change one'
      is: (r at: 1) equals: #().
    c that: 'the ERP and kit modules: many ends asked, some keyed answers found'
      is: { (r at: 2) > 200. (r at: 4) > 200. (r at: 5) > 0 } equals: #(true true true).
    c that: 'an end index and a keyed-ends answer are parts of the schema, built once'
      is: ([{ (writer _endIndex: 'acme.sales.Order' end: 'lines') == (writer _endIndex: 'acme.sales.Order' end: 'lines').
        (writer schema endIndexOf: 'acme.sales.Order' end: 'lines') == (writer _endIndex: 'acme.sales.Order' end: 'lines').
        (writer _keyedEnds: 'acme.sales.Order' attribute: 'date' role: nil)
          == (writer schema keyedEndsOf: 'acme.sales.Order' attribute: 'date' role: nil).
        (writer _keyedEnds: 'acme.sales.Order' attribute: 'date' role: nil) size }]
          on: Error do: [:e | e return: e messageText])
      equals: #(true true true 1)].

installed value: 'fixtures' value: #('acme_keyed' 'acme_idn' 'acme_idx' 'acme_idx_late' 'acme_t13' 'acme_rel_base')
  value: [:writer :r |
    c that: 'the maintained keys, aggregates and member indexes: every answer and refusal is the pre-change one'
      is: (r at: 1) equals: #().
    c that: 'the maintained keys: ends asked, keyed answers found'
      is: { (r at: 2) > 50. (r at: 5) > 0 } equals: #(true true).
    c that: 'the maintained key of acme.keyed.Shelf.items is re-keyed by Maker.name and by Item.maker'
      is: { ((writer _keyedEnds: 'acme.keyed.Maker' attribute: 'name' role: nil) collect: [:i | i owner , '.' , i end]) asArray.
        ((writer _keyedEnds: 'acme.keyed.Item' attribute: nil role: 'maker') collect: [:i | i owner , '.' , i end]) asArray }
      equals: #(#('acme.keyed.Shelf.items') #('acme.keyed.Shelf.items'))].

"The hand-made models: PBSchema reads them as it reads a catalog's."
el := [:aPairs | | map | map := PBItemMap new. aPairs do: [:pair | map at: pair key put: pair value]. map].
entities := PBItemMap new.
entities at: 'H' put: (el value: {
  'attributes' -> { el value: { 'name' -> 'label' } }.
  'roles' -> {
    el value: { 'name' -> 'keyed'. 'target' -> 'M'. 'inverse' -> 'h'. 'aliases' -> #('kept') }.
    el value: { 'name' -> 'byWeight'. 'target' -> 'R'. 'inverse' -> 'h'. 'index_by' -> #('w') }.
    el value: { 'name' -> 'versioned'. 'target' -> 'M'. 'binding' -> 'version' }.
    el value: { 'name' -> 'badPath'. 'target' -> 'M'. 'inverse' -> 'h'. 'index_by' -> #('m.x.y') }.
    el value: { 'name' -> 'notIdentity'. 'target' -> 'M'. 'inverse' -> 'h'. 'index_by' -> #('vm.x') }.
    el value: { 'name' -> 'computedPath'. 'target' -> 'M'. 'inverse' -> 'h'. 'index_by' -> #('m.z') }.
    el value: { 'name' -> 'twoKeys'. 'target' -> 'M'. 'inverse' -> 'h'. 'index_by' -> #('m.x' 'm.y') }.
    el value: { 'name' -> 'keyAndPlain'. 'target' -> 'R'. 'inverse' -> 'h'. 'index_by' -> #('m.x' 'w') }.
    el value: { 'name' -> 'noInverse'. 'target' -> 'M'. 'index_by' -> #('m.x') }.
    el value: { 'name' -> 'plainOnEntities'. 'target' -> 'P'. 'index_by' -> #('w') }.
    el value: { 'name' -> 'ordered'. 'target' -> 'R'. 'ordered' -> true }.
    el value: { 'name' -> 'gone'. 'target' -> 'M'. 'inverse' -> 'h'. 'retired' -> true. 'index_by' -> #('m.x') }.
    el value: { 'name' -> 'one'. 'target' -> 'M'. 'cardinality' -> 'one' } } }).
entities at: 'M' put: (el value: {
  'attributes' -> { el value: { 'name' -> 'w' } }.
  'roles' -> {
    el value: { 'name' -> 'h'. 'target' -> 'H'. 'cardinality' -> 'one'. 'inverse' -> 'keyed'. 'index_by' -> #('m.why') }.
    el value: { 'name' -> 'm'. 'target' -> 'X'. 'cardinality' -> 'one'. 'inverse' -> 'ms' }.
    el value: { 'name' -> 'vm'. 'target' -> 'X'. 'cardinality' -> '0..1'. 'binding' -> 'version' } } }).
entities at: 'R' put: (el value: {
  'roles' -> {
    el value: { 'name' -> 'h'. 'target' -> 'H'. 'cardinality' -> 'one' }.
    el value: { 'name' -> 'm'. 'target' -> 'X'. 'cardinality' -> 'one'. 'inverse' -> 'rs' } }.
  'attributes' -> { el value: { 'name' -> 'w'. 'storage' -> 'w_key' } } }).
entities at: 'X' put: (el value: {
  'attributes' -> {
    el value: { 'name' -> 'x' }.
    el value: { 'name' -> 'y'. 'aliases' -> #('why') }.
    el value: { 'name' -> 'z'. 'kind' -> 'computed' } }.
  'roles' -> {
    el value: { 'name' -> 'ms'. 'target' -> 'M'. 'inverse' -> 'm' }.
    el value: { 'name' -> 'rs'. 'target' -> 'R'. 'inverse' -> 'm' } } }).
entities at: 'a' put: (el value: {
  'roles' -> { el value: { 'name' -> 'b c'. 'target' -> 'R'. 'ordered' -> true } } }).
entities at: 'a b' put: (el value: {
  'attributes' -> { el value: { 'name' -> '-' } }.
  'roles' -> { el value: { 'name' -> 'c'. 'target' -> 'M'. 'binding' -> 'version' } } }).
entities at: 'P' put: (el value: { 'attributes' -> { el value: { 'name' -> 'w' } } }).
entities at: 'SubX' put: (el value: { 'supertypes' -> #('X'). 'attributes' -> { el value: { 'name' -> 'x' } } }).
entities at: 'Old' put: (el value: { 'retired' -> true.
  'roles' -> { el value: { 'name' -> 'ms'. 'target' -> 'M'. 'inverse' -> 'm'. 'index_by' -> #('m.x') } } }).
hand := PBSchema on: (el value: { 'entities' -> entities }) registry: nil.
result := Compare writer: (HandWriter on: hand) types: #('H' 'M' 'R' 'X' 'P' 'SubX' 'Old' 'a' 'a b' 'Missing').
('note hand: ends asked, refused, keyed asked, found, signalled ' , (result allButFirst) printString) displayNl.
c that: 'the hand-made model: every end index and keyed-ends answer and refusal is the pre-change one'
  is: (result at: 1) equals: #().
c that: 'the hand-made model: every refusal of an end index is met, and keys are found through an alias and a subtype'
  is: { (result at: 3) >= 8. (result at: 5) > 0.
    (((HandWriter on: hand) _keyedEnds: 'SubX' attribute: 'why' role: nil) collect: [:i | i end]) asArray.
    ((HandWriter on: hand) _keyedEnds: 'X' attribute: 'y' role: nil) size.
    (((HandWriter on: hand) _keyedEnds: 'M' attribute: nil role: 'm') collect: [:i | i end]) asArray.
    Fields plain: ((HandWriter on: hand) _endIndex: 'H' end: 'byWeight') indexes }
  equals: #(true true #('keyed') 0 #('keyed') #(#('by_w' 'w_key'))).

c that: 'questions whose key words would collide are answered apart, warm after each other'
  is: ([:w | { (w _endIndex: 'a' end: 'b c') memberType. (w _endIndex: 'a b' end: 'c') refusal notNil.
      (w _endIndex: 'a' end: 'b c') memberType. (w _endIndex: 'a b' end: 'c') refusal notNil.
      (w _keyedEnds: 'a b' attribute: '-' role: nil) = (w _keyedEnds: 'a b' attribute: nil role: nil).
      (w _keyedEnds: 'X' attribute: 'why' role: nil) size. (w _keyedEnds: 'X' attribute: #why role: nil) size }]
    value: (HandWriter on: hand))
  equals: #('R' true 'R' true true 1 1).

entities := PBItemMap new.
entities at: 'D' put: (el value: {
  'attributes' -> { el value: { 'name' -> 'dup' } }.
  'roles' -> { el value: { 'name' -> 'dup'. 'target' -> 'D' } } }).
dup := PBSchema on: (el value: { 'entities' -> entities }) registry: nil.
result := Compare writer: (HandWriter on: dup) types: #('D').
c that: 'an attribute and a role that share a name: every question refuses as the pre-change one does'
  is: { result at: 1. (result at: 6) > 0 } equals: #(#() true).
c report displayNl.
