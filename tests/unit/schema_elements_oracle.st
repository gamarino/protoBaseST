"EXPECT: ok 10"
"The element map per type (values phases 1-3, Task 9, M5, decision V-25). PBSchema's element questions (_members:,
 element:name:, currentName:name:, lookup:name:, checkNotRetired:name:where:, moved:name:) read one immutable
 _PBElementMap per type, a part of the schema. They are compared with the pre-change methods (OracleSchema below)
 for every type of a catalog and every name, alias and storage key of its elements, plus absent names and values
 that are no name. Refusals are compared by class and text.

 The catalogs: the ERP modules with the kit's acme_sales and acme_delivery, installed into a space protoBaseST
 writes, before and after four accepted migrations (a rename; a rename whose backfill is completed, so that its
 alias is read and never written; a retired attribute; and a change of type, which moves the storage key); and a
 model built by hand with the overlaps a verified catalog does not produce (one name a current name and another
 element's alias, a retired element with a current element's name, two elements sharing an alias).
 The work directory is a new mktemp -d under $WORK/scratch when WORK is set, else under ../interop/out; it is left
 in place."
Import from: 'protobase'.
Import from: '_check'.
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

"The oracle: the six methods of PBSchema at 0ab8ac0 (entities.st), and the two helpers they use, over the schema's
 model and retirements. Copies, never called by src/."
Object subclass: #OracleSchema.
OracleSchema class >> members: aSchema type: aTypeName
  | entity |
  entity := aSchema _entity: aTypeName.
  entity isNil ifTrue: [^ #()].
  ^ (entity at: 'attributes' ifAbsent: [#()]) asArray , (entity at: 'roles' ifAbsent: [#()]) asArray.
OracleSchema class >> isRetired: anElement
  ^ PBSchema _isTrue: (anElement at: 'retired' ifAbsent: [false]).
OracleSchema class >> aliasesOf: anElement
  ^ (anElement at: 'aliases' ifAbsent: [nil]) ifNil: [#()].
OracleSchema class >> element: aSchema type: aTypeName name: aName
  ^ (self members: aSchema type: aTypeName)
    detect: [:each | (self isRetired: each) not and: [(each at: 'name') = aName]]
    ifNone: [nil].
OracleSchema class >> currentName: aSchema type: aTypeName name: aName
  (self members: aSchema type: aTypeName) do: [:each |
    ((self isRetired: each) not and: [(self aliasesOf: each) includes: aName]) ifTrue: [^ each at: 'name']].
  ^ aName.
OracleSchema class >> lookup: aSchema type: aTypeName name: aName
  ^ self element: aSchema type: aTypeName name: (self currentName: aSchema type: aTypeName name: aName).
OracleSchema class >> checkNotRetired: aSchema type: aTypeName name: aName where: aWhere
  | element owner op |
  element := (self members: aSchema type: aTypeName) detect: [:each |
      (self isRetired: each) and: [(each at: 'name') = aName or: [(self aliasesOf: each) includes: aName]]]
    ifNone: [nil].
  element isNil ifTrue: [^ self].
  owner := element at: 'inherited_from' ifAbsent: [aTypeName].
  "Since Task 13c fix round 1 the schema keeps its retirements as a ValueMap keyed by ValueSequences."
  op := aSchema _retiredBy at: (ValueSequence with: owner with: (element at: 'name')) ifAbsent: ['retire'].
  ^ PBValidationError signal: aWhere , ': ' , (PBStatements repr: aName) , ' of ' , (PBStatements repr: aTypeName)
    , ' is retired (the ' , (PBStatements repr: op) , ' migration of ' , owner , '.' , (element at: 'name')
    , '); a current read or write refuses it, it is not an absent attribute (a snapshot of an earlier version still reads it)'.
OracleSchema class >> moved: aSchema type: aTypeName name: aName
  self checkNotRetired: aSchema type: aTypeName name: aName where: 'read'.
  (self members: aSchema type: aTypeName) do: [:each |
    (self isRetired: each) ifFalse: [
      | key |
      key := each at: 'storage' ifAbsent: [each at: 'name'].
      (((each at: 'name') = aName or: [(self aliasesOf: each) includes: aName]) and: [aName ~= key]) ifTrue: [
        ^ { each at: 'name'. key }]]].
  ^ nil.

"{ answer or nil. refusal class or nil. refusal text or nil } of aBlock."
Object subclass: #Outcome.
Outcome class >> of: aBlock
  ^ [{ aBlock value. nil. nil }] on: Error do: [:e | e return: { nil. e class name asString. e messageText }].
Outcome class >> same: a as: b
  "Elements are compared by identity, names and { name. key } pairs by value."
  ((a at: 2) = (b at: 2) and: [(a at: 3) = (b at: 3)]) ifFalse: [^ false].
  ^ ((a at: 1) == (b at: 1)) or: [((a at: 1) isString or: [(a at: 1) isKindOf: Array]) and: [(a at: 1) = (b at: 1)]].

"Every difference between aSchema and the oracle over aTypeNames; each entry is a String that names it. tally
 counts what was asked, so that an empty comparison cannot pass."
Object subclass: #Compare.
Compare class >> namesOf: aMembers
  | names |
  names := #().
  aMembers do: [:each |
    names := names , { each at: 'name' } , (OracleSchema aliasesOf: each) asArray.
    (each includesKey: 'storage') ifTrue: [names := names , { each at: 'storage' }]].
  ^ names , { 'no_such_element'. ''. '_private'. 'a_very_long_name_that_nothing_declares'. nil. 7 }.
Compare class >> schema: aSchema types: aTypeNames
  | wrong asked retired moved aliases |
  wrong := OrderedCollection new.
  asked := 0. retired := 0. moved := 0. aliases := 0.
  aTypeNames do: [:type |
    | mine theirs |
    mine := aSchema _members: type.
    theirs := OracleSchema members: aSchema type: type.
    (mine size = theirs size and: [(1 to: mine size) allSatisfy: [:i | (mine at: i) == (theirs at: i)]])
      ifFalse: [wrong add: '_members: ' , type printString].
    (self namesOf: theirs) do: [:name |
      | label check |
      label := type printString , ' ' , name printString.
      asked := asked + 1.
      check := [:selector :new :old |
        | a b |
        a := Outcome of: new.
        b := Outcome of: old.
        (Outcome same: a as: b) ifFalse: [wrong add: selector , ' ' , label].
        b].
      check value: 'element:name:' value: [aSchema element: type name: name]
        value: [OracleSchema element: aSchema type: type name: name].
      ((check value: 'currentName:name:' value: [aSchema currentName: type name: name]
        value: [OracleSchema currentName: aSchema type: type name: name]) at: 1) = name
        ifFalse: [aliases := aliases + 1].
      check value: 'lookup:name:' value: [aSchema lookup: type name: name]
        value: [OracleSchema lookup: aSchema type: type name: name].
      ((check value: 'checkNotRetired:name:where:'
        value: [aSchema checkNotRetired: type name: name where: 'navigate'. nil]
        value: [OracleSchema checkNotRetired: aSchema type: type name: name where: 'navigate'. nil]) at: 2) isNil
        ifFalse: [retired := retired + 1].
      ((check value: 'moved:name:' value: [aSchema moved: type name: name]
        value: [OracleSchema moved: aSchema type: type name: name]) at: 1) isNil
        ifFalse: [moved := moved + 1]]].
  ^ { wrong asArray. asked. aliases. retired. moved }.

| c scratch tree space db modules ann schemaNow typesOf result before after hand entities element hands |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/schema-elements.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
[db := space newDatabase: 'db'.
 modules := #('erp_model' 'erp_sales' 'erp_pricing' 'erp_labels' 'erp_crm' 'erp_forecast' 'erp_regions' 'erp_rules'
   'acme_sales' 'acme_delivery').
 modules do: [:name | db run: [:t | t installModule: name]].
 schemaNow := [(PBEntityReader on: db newTransaction semanticSession) schema].
 typesOf := [:schema | ((schema entities keys asArray) sorted: [:a :b | a <= b]) , { 'no.such.Type'. nil. 7 }].

 before := schemaNow value.
 result := Compare schema: before types: (typesOf value: before).
 c that: 'the installed modules: every answer and refusal is the pre-change one' is: (result at: 1) equals: #().
 c that: 'the installed modules: the types and names asked are many' is: (result at: 2) > 200 equals: true.

 ann := PBAttribution agent: 'ann'.
 #(#('rename' 'erp.Product.sku' 'code') #('rename' 'erp.User.name' 'display_name') #('retire' 'erp.Distributor.territory' nil))
   do: [:each | | sid |
     sid := db run: [:t | t semanticSession proposeMigration: each first about: (each at: 2)
       to: (each last isNil ifTrue: [nil] ifFalse: [PBItemMap new at: 'name' put: each last; yourself])
       conversion: nil reason: nil] attributedTo: ann.
     db run: [:t | t semanticSession accept: sid] attributedTo: ann.
     (each at: 2) = 'erp.Product.sku' ifTrue: [db backfill: sid attributedTo: ann]].
 "A change of type moves the storage key."
 db run: [:t | t semanticSession accept: (t semanticSession proposeMigration: 'change_type' about: 'erp.Individual.email'
     to: (PBItemMap new at: 'value_type' put: 'int'; yourself) conversion: #('const' 0) reason: nil)] attributedTo: ann.
 after := schemaNow value.
 result := Compare schema: after types: (typesOf value: after).
 c that: 'after the migrations: every answer and refusal is the pre-change one' is: (result at: 1) equals: #().
 c that: 'after the migrations: an alias reads its element, and a moved storage key is answered'
   is: { (result at: 3) > 0. (result at: 5) > 0. after moved: 'erp.Individual' name: 'email' } equals: { true. true. { 'email'. 'email~1' } }.
 c that: 'after the migrations: one rename is complete (its alias is read, never written), the other is not'
   is: { (Outcome of: [after writtenName: 'erp.Product' name: 'sku' where: 'write']) at: 2.
     after writtenName: 'erp.User' name: 'name' where: 'write' }
   equals: { 'PBValidationError'. 'display_name' }.
 c that: 'after the migrations: a retired attribute is refused' is: (result at: 4) > 0 equals: true.
 c that: 'a type''s element map is one part of the schema, built once'
   is: { (after _members: 'erp.Product') == (after _members: 'erp.Product'). (after _members: 'no.such.Type') isEmpty }
   equals: #(true true)]
  ensure: [space close].

"The hand-made model: PBSchema reads it as it reads a catalog's."
element := [:aPairs | | map | map := PBItemMap new. aPairs do: [:pair | map at: pair key put: pair value]. map].
entities := PBItemMap new.
entities at: 'T' put: (element value: {
  'attributes' -> {
    element value: { 'name' -> 'a'. 'aliases' -> #('x' 'y') }.
    element value: { 'name' -> 'x'. 'storage' -> 'x_key' }.
    element value: { 'name' -> 'b'. 'aliases' -> #('y'). 'storage' -> 'b' }.
    element value: { 'name' -> 'c'. 'retired' -> true. 'aliases' -> #('z' 'a') }.
    element value: { 'name' -> 'd'. 'retired' -> true. 'inherited_from' -> 'Base' }.
    element value: { 'name' -> 'd'. 'storage' -> 'd2' }.
    element value: { 'name' -> 'e'. 'storage' -> 'e' }.
    element value: { 'name' -> 'f'. 'aliases' -> #('e') } }.
  'roles' -> {
    element value: { 'name' -> 'a'. 'storage' -> 'a_role' }.
    element value: { 'name' -> 'r'. 'aliases' -> #('s' 'c'). 'storage' -> 's' }.
    element value: { 'name' -> 't'. 'retired' -> false. 'aliases' -> nil } } }).
entities at: 'Empty' put: PBItemMap new.
hand := PBSchema on: (element value: { 'entities' -> entities }) registry: nil
  retiredBy: (Dictionary new at: { 'Base'. 'd' } put: 'attribute_to_role'; yourself).
hands := Compare schema: hand types: #('T' 'Empty' 'Missing').
c that: 'overlapping names, aliases and storage keys: every answer and refusal is the pre-change one'
  is: (hands at: 1) equals: #().
c that: 'overlapping names: aliases, retired names and moved keys are all asked'
  is: { (hands at: 3) > 0. (hands at: 4) > 0. (hands at: 5) > 0 } equals: #(true true true).
c that: 'moved:name: answers a new pair at every call, so a caller cannot change the kept map'
  is: { (hand moved: 'T' name: 'r') == (hand moved: 'T' name: 'r'). hand moved: 'T' name: 'r' }
  equals: { false. { 'r'. 's' } }.
c report displayNl.
