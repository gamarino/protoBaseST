"EXPECT: ok 9"
"Subtypes, aggregates, single ends, enforced invariants, keyed ends and operands as parts of the schema (values
 phases 1-3, Task 11, M13, M21, M22, decision V-27). Each part is compared with the pre-change method (the Oracle...
 classes below are copies of them): every type of a catalog (plus absent names and values that are no name), every
 end name; and the constraint checks built on the parts (PBConstraints checkConstraints:..., checkAtom:...) over
 records with and without a previous record, by refusal class and text.

 The catalogs: the ERP modules with the kit's acme_sales and acme_delivery; rc6's fixture modules of the UML
 invariants, the inherited invariant (acme_rush) and the relationship invariants and keys; and 60 models generated
 from a fixed seed, with supertype chains and diamonds, aggregates over several ends, retired elements, enforced,
 not enforced and unenforceable invariants, validity periods, computed operands, moved and aliased keys and
 relationship keys, some aggregates over an end '' or over one that is no String. The work directory is a new mktemp -d under $WORK/scratch when WORK is set, else under
 ../interop/out; it is left in place."
Import from: 'protobase'.
Import from: '_check'.
Import from: '../fixtures/modules/entity_fixtures'.
Import from: '../fixtures/modules/uml_fixtures'.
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

"The oracle of the writer's and the schema's questions: PBEntityWriter >> _aggregatesOf:over:, _hasAggregates:over:,
 _singleEnds:, the holders of an unlink check, and PBSchema >> is:a: at 479703d. Copies, never called by src/."
Object subclass: #OracleRules.
OracleRules class >> elementsOf: aSchema type: aTypeName
  ^ (aSchema _members: aTypeName) reject: [:each | (each at: 'retired' ifAbsent: [false]) == true].
OracleRules class >> aggregatesOf: aSchema type: aTypeName over: anEnd
  ^ ((self elementsOf: aSchema type: aTypeName) select: [:element |
      (element at: 'kind' ifAbsent: [nil]) = 'computed_stored'
        and: [(((element at: 'expression') at: 'ast') at: 2) = anEnd]])
    collect: [:element | { element at: 'name'. (element at: 'expression') at: 'ast' }].
OracleRules class >> hasAggregates: aSchema type: aTypeName over: anEnd
  (aSchema has: aTypeName) ifFalse: [^ false].
  ^ (PBComposition subtypesOf: aTypeName in: aSchema model) anySatisfy: [:sub |
    (self aggregatesOf: aSchema type: sub over: anEnd) notEmpty].
OracleRules class >> singleEnds: aSchema type: aTypeName
  ^ (self elementsOf: aSchema type: aTypeName) select: [:element |
    (element includesKey: 'target') and: [(PBEntityReader isSingleEnd: element)
      and: [(element at: 'inverse' ifAbsent: [nil]) notNil]]].
OracleRules class >> is: aSchema type: aTypeName a: aSupertype
  ^ (aSchema has: aSupertype) and: [(PBComposition subtypesOf: aSupertype in: aSchema model) includes: aTypeName].

"The oracle of the checks: PBConstraints checkConstraints:... (invariants only, no cardinality), checkAtom:... and
 checkInvariants:... at 479703d. Copies."
Object subclass: #OracleChecks.
OracleChecks class >> check: aTouched model: aModel reader: aReader before: aBeforeOrNil
  aTouched do: [:pair | | record typeName entity |
    record := pair last.
    typeName := PBMigrations typeNameOf: record.
    entity := typeName isNil ifTrue: [nil] ifFalse: [(aModel at: 'entities') at: typeName ifAbsent: [nil]].
    ((entity isNil or: [PBComposition atomsInEnds: entity]) or: [(PBExpressionEvaluator _isAtom: record) not]) ifFalse: [
      | old |
      PBConstraints checkPeriod: record cell: pair first model: aModel reader: aReader.
      old := aBeforeOrNil isNil ifTrue: [nil] ifFalse: [aBeforeOrNil at: pair first ifAbsent: [nil]].
      self checkInvariants: (PBConstraints enforcedInvariants: entity) entity: entity type: typeName record: record
        cell: pair first old: old allChanged: aBeforeOrNil isNil model: aModel reader: aReader]].
OracleChecks class >> checkAtom: anAtom relationship: aRelationship cell: aCellName model: aModel reader: aReader
  | entity rules |
  entity := (aModel at: 'entities') at: aRelationship.
  rules := PBConstraints enforcedInvariants: entity.
  rules isEmpty ifTrue: [^ self].
  self checkInvariants: rules entity: entity type: aRelationship record: anAtom cell: aCellName old: nil
    allChanged: true model: aModel reader: aReader.
OracleChecks class >> checkInvariants: aConstraints entity: anEntity type: aTypeName record: aRecord cell: aCellName old: anOldOrNil allChanged: isAll model: aModel reader: aReader
  (aConstraints select: [:constraint | PBConstraints isEnforced: constraint of: anEntity]) do: [:constraint | | tree |
    tree := (constraint at: 'expression') at: 'ast'.
    ((isAll not and: [anOldOrNil notNil])
        and: [(PBConstraints changed: (PBMigrations operandsOf: anEntity tree: tree) old: anOldOrNil new: aRecord) not])
      ifFalse: [| result |
        PBPurity checkNotHoldingRoot: 'The check of the invariant ' , (PBStatements repr: (constraint at: 'name')).
        result := PBExpressionEvaluator evaluate: tree element: aRecord reader: aReader.
        result == true ifFalse: [
          (result == false or: [result == PBMissing default]) ifFalse: [
            ^ PBValidationError signal: 'The invariant ' , (PBStatements repr: (constraint at: 'name')) , ' of '
              , (PBStatements repr: aTypeName) , ' gives ' , (PBExpressionEvaluator describeOperand: result)
              , ', not a boolean'].
          ^ (PBConstraints violation: constraint type: aTypeName cell: aCellName record: aRecord model: aModel
            reader: aReader) signal]]].

"A part's contents as plain Arrays: the parts are ValueSequences since Task 13c fix round 1 (V-27), the oracles'
 answers Arrays, and the comparison is of what they hold, not of the collection class."
Object subclass: #Plain.
Plain class >> of: aValue
  | out |
  ((aValue isKindOf: ValueSequence) or: [aValue isKindOf: Array]) ifFalse: [^ aValue].
  out := Array new: aValue size.
  1 to: aValue size do: [:i | out at: i put: (self of: (aValue at: i))].
  ^ out.

"'ok', or the class and text of the refusal."
Object subclass: #Outcome.
Outcome class >> of: aBlock
  ^ [aBlock value. 'ok'] on: Error do: [:e | e return: e class name asString , ': ' , e messageText asString].
Outcome class >> answer: aBlock
  ^ [{ Plain of: aBlock value }] on: Error do: [:e | e return: e class name asString , ': ' , e messageText asString].

"An entity reader for records that need no conversion."
Object subclass: #HandEntities.
HandEntities >> convert: aRecord entity: anEntity schema: aSchema
  ^ aRecord.
HandEntities >> implicitBlock: aSchema
  ^ PBEntityReader codeImplicitBlock.

"A concept reader over a schema alone."
Object subclass: #Readers.
Readers class >> over: aSchema
  ^ PBEntityConceptReader basicNew
    _setCells: nil defaults: nil element: nil fallback: nil agentRules: false;
    _setEntityReader: HandEntities new schema: aSchema.

"Every difference over a schema and its reader. aCounts collects what was asked, so that an empty comparison cannot
 pass."
Object subclass: #Compare.
Compare class >> count: aKey in: aCounts by: n
  aCounts at: aKey put: (aCounts at: aKey ifAbsent: [0]) + n.
Compare class >> schema: aSchema counts: aCounts
  | wrong types asked names writer |
  wrong := OrderedCollection new.
  types := (aSchema entities keys asArray) sorted: [:a :b | a <= b].
  asked := types , { 'no.such.Type'. 'no.such.LongTypeName' asSymbol. nil. 7 }.
  names := Set new.
  types do: [:type | (aSchema _members: type) do: [:element |
    names add: (element at: 'name').
    (element includesKey: 'inverse') ifTrue: [names add: (element at: 'inverse')]]].
  names := names asArray , { 'no_such_end'. ''. nil. 7 }.
  writer := HandWriter on: aSchema.
  asked do: [:type |
    | mine theirs |
    mine := Outcome answer: [writer _singleEnds: type].
    theirs := Outcome answer: [OracleRules singleEnds: aSchema type: type].
    mine = theirs ifFalse: [wrong add: '_singleEnds: ' , type printString].
    (theirs isString not) ifTrue: [self count: #singleEnds in: aCounts by: theirs first size].
    names do: [:end |
      mine := Outcome answer: [writer _aggregatesOf: type over: end].
      theirs := Outcome answer: [OracleRules aggregatesOf: aSchema type: type over: end].
      mine = theirs ifFalse: [wrong add: '_aggregatesOf: ' , type printString , ' ' , end printString].
      (theirs isString not) ifTrue: [
        self count: #aggregates in: aCounts by: theirs first size.
        (end = '' or: [end = 7]) ifTrue: [self count: #oddEnds in: aCounts by: theirs first size]].
      mine := Outcome answer: [writer _hasAggregates: type over: end].
      theirs := Outcome answer: [OracleRules hasAggregates: aSchema type: type over: end].
      mine = theirs ifFalse: [wrong add: '_hasAggregates: ' , type printString , ' ' , end printString].
      theirs = #(true) ifTrue: [self count: #has in: aCounts by: 1]].
    asked do: [:other |
      mine := Outcome answer: [aSchema is: other a: type].
      theirs := Outcome answer: [OracleRules is: aSchema type: other a: type].
      mine = theirs ifFalse: [wrong add: 'is: ' , other printString , ' a: ' , type printString].
      (theirs = #(true) and: [(type = other) not]) ifTrue: [self count: #isA in: aCounts by: 1]]].
  types do: [:type |
    | entity rules keyed |
    entity := aSchema _entity: type.
    (Plain of: (aSchema _subtypesOf: type)) = (PBComposition subtypesOf: type in: aSchema model) asArray
      ifFalse: [wrong add: '_subtypesOf: ' , type].
    rules := PBConstraints enforcedInvariants: entity.
    (Plain of: (aSchema _invariantsOf: type)) = (Plain of: rules) ifFalse: [wrong add: '_invariantsOf: ' , type].
    self count: #rules in: aCounts by: rules size.
    1 to: rules size do: [:i |
      | theirs mine |
      theirs := PBMigrations operandsOf: entity tree: (((rules at: i) at: 'expression') at: 'ast').
      mine := aSchema _operandsOf: type at: i.
      (mine size = theirs size and: [(mine allSatisfy: [:n | theirs includes: n])
          and: [theirs asArray allSatisfy: [:n | mine includes: n]]]) ifFalse: [
        wrong add: '_operandsOf: ' , type , ' ' , i printString].
      self count: #operands in: aCounts by: theirs size].
    keyed := PBConstraints keyedEnds: aSchema model type: type.
    (Plain of: (aSchema _relKeysOf: type)) = (Plain of: keyed) ifFalse: [wrong add: '_relKeysOf: ' , type].
    self count: #keyed in: aCounts by: keyed size].
  ^ wrong asArray.

"The checks of the records of every type with an invariant, over values of its operands: created, unchanged, and
 changed from each previous record. Answers the differences."
Compare class >> checks: aSchema reader: aReader counts: aCounts
  | wrong model values types |
  wrong := OrderedCollection new.
  model := aSchema model.
  values := { nil. -1. 0. 1. 1000. 'x'. '' }.
  types := (aSchema entities keys asArray) sorted: [:a :b | a <= b].
  types do: [:type |
    | rules names records |
    rules := PBConstraints enforcedInvariants: (aSchema _entity: type).
    rules isEmpty ifFalse: [
      names := Set new.
      rules do: [:rule | (PBMigrations operandsOf: (aSchema _entity: type) tree: ((rule at: 'expression') at: 'ast'))
        asArray do: [:n | names add: n]].
      names := (names asArray) sorted: [:a :b | a <= b].
      records := OrderedCollection new.
      1 to: 14 do: [:k | | pairs |
        pairs := OrderedCollection new.
        1 to: names size do: [:j | | v |
          v := values at: ((k * 3) + (j * (k // 3 + 1))) \\ values size + 1.
          v isNil ifFalse: [pairs add: (names at: j) -> v]].
        records add: (PBEntityRecord typeName: type state: (PBFrozenDict withAssociations: pairs asArray) parents: nil)].
      "Records whose operands all hold one value, so that changed records also pass."
      #(0 1) do: [:v | records add: (PBEntityRecord typeName: type
        state: (PBFrozenDict withAssociations: (names collect: [:name | name -> v])) parents: nil)].
      1 to: records size do: [:k |
        | record befores |
        record := records at: k.
        befores := { nil. Dictionary new. (Dictionary new at: 'c' put: record; yourself).
          (Dictionary new at: 'c' put: (records at: k \\ records size + 1); yourself).
          (Dictionary new at: 'c' put: (records at: (k + 4) \\ records size + 1); yourself) }.
        befores do: [:before |
          | mine theirs |
          mine := Outcome of: [PBConstraints checkConstraints: { { 'c'. record } } model: model reader: aReader
            before: before cardinality: false invariants: true].
          theirs := Outcome of: [OracleChecks check: { { 'c'. record } } model: model reader: aReader before: before].
          mine = theirs ifFalse: [wrong add: 'check ' , type , ' ' , k printString , ' ' , mine , ' / ' , theirs].
          self count: #checks in: aCounts by: 1.
          theirs = 'ok' ifFalse: [self count: #refused in: aCounts by: 1].
          (theirs beginsWith: 'PBConstraintError') ifTrue: [self count: #violations in: aCounts by: 1].
          (theirs beginsWith: 'MessageNotUnderstood') ifTrue: [self count: #broken in: aCounts by: 1].
          (theirs = 'ok' and: [before notNil and: [(before includesKey: 'c') and: [(before at: 'c') ~~ record]]])
            ifTrue: [self count: #passedChanged in: aCounts by: 1]].
        ((aSchema _entity: type) includesKey: 'roles') ifTrue: [
          (Outcome of: [PBConstraints checkAtom: record relationship: type cell: 'c' model: model reader: aReader])
            = (Outcome of: [OracleChecks checkAtom: record relationship: type cell: 'c' model: model reader: aReader])
              ifFalse: [wrong add: 'atom ' , type , ' ' , k printString].
          self count: #atoms in: aCounts by: 1]]]].
  ^ wrong asArray.

"A writer over a schema (no session): PBEntityWriter's methods over the schema it is given."
PBEntityWriter subclass: #HandWriter instanceVariableNames: 'handSchema'.
HandWriter class >> on: aSchema
  ^ self basicNew _setHand: aSchema.
HandWriter >> _setHand: aSchema
  handSchema := aSchema.
HandWriter >> schema
  ^ handSchema.

"A model generated from a seed."
Object subclass: #Gen instanceVariableNames: 'seed'.
Gen class >> seed: n
  ^ self basicNew _setSeed: n.
Gen >> _setSeed: n
  seed := n * 7919 + 17.
Gen >> next: n
  seed := (seed * 1103515245 + 12345) \\ 2147483648.
  ^ (seed // 65536) \\ n + 1.
Gen >> chance: percent
  ^ (self next: 100) <= percent.
Gen >> map: aPairs
  | map |
  map := PBItemMap new.
  aPairs do: [:pair | map at: pair key put: pair value].
  ^ map.
Gen >> name: i
  ^ 'gen.T' , i printString.
Gen >> tree
  | kind left right |
  left := { 'attr'. 'a' , (self next: 3) printString }.
  right := (self chance: 50) ifTrue: [{ 'attr'. 'a' , (self next: 3) printString }] ifFalse: [{ 'const'. (self next: 3) - 2 }].
  kind := self next: 10.
  kind = 1 ifTrue: [left := { 'attr'. 'r0'. 'a1' }].
  kind = 2 ifTrue: [left := { 'attr'. 'c' }].
  kind = 3 ifTrue: [^ { '+'. left. right }].
  kind = 4 ifTrue: [left := { 'attr'. 'old1' }].
  ^ { #('<=' '>=' '==' '!=') at: (self next: 4). left. right }.
"The end of a maintained aggregate: mostly a role's name, sometimes one no declaration writes and the catalog model
 does not refuse as such, '' or a value that is no String."
Gen >> aggregateEnd
  (self chance: 10) ifTrue: [^ ''].
  (self chance: 8) ifTrue: [^ 7].
  ^ #('r0' 'r1' 'm') at: (self next: 3).
Gen >> entity: i of: n
  | supers attributes roles constraints pairs |
  supers := OrderedCollection new.
  1 to: i - 1 do: [:j | (self chance: 35) ifTrue: [supers add: (self name: j)]].
  (self chance: 5) ifTrue: [supers add: 'gen.Unknown'].
  attributes := OrderedCollection new.
  1 to: 3 do: [:j |
    | a |
    a := self map: { 'name' -> ('a' , j printString) }.
    (self chance: 12) ifTrue: [a at: 'aliases' put: { 'old' , j printString }].
    (self chance: 12) ifTrue: [a at: 'storage' put: 'k' , j printString].
    (self chance: 8) ifTrue: [a at: 'retired' put: true].
    attributes add: a].
  attributes add: (self map: { 'name' -> 'c'. 'kind' -> 'computed'.
    'expression' -> (self map: { 'ast' -> { '+'. { 'attr'. 'a1' }. { 'attr'. 'a2' } } }) }).
  1 to: (self next: 4) - 1 do: [:j |
    | s |
    s := self map: { 'name' -> ('s' , j printString). 'kind' -> 'computed_stored'.
      'expression' -> (self map: { 'ast' -> { #('sum' 'count' 'max') at: (self next: 3).
        self aggregateEnd. 'a1' } }) }.
    (self chance: 10) ifTrue: [s at: 'retired' put: true].
    attributes add: s].
  roles := OrderedCollection new.
  0 to: 2 do: [:j |
    | r |
    r := self map: { 'name' -> ('r' , j printString). 'target' -> (self name: (self next: n)).
      'cardinality' -> (#('one' '0..1' 'many') at: (self next: 3)) }.
    (self chance: 65) ifTrue: [r at: 'inverse' put: (#('r0' 'r1' 'm') at: (self next: 3))].
    (self chance: 10) ifTrue: [r at: 'retired' put: true].
    (self chance: 75) ifTrue: [roles add: r]].
  constraints := OrderedCollection new.
  1 to: (self next: 4) - 1 do: [:j |
    | c |
    c := self map: { 'name' -> ('rule' , j printString). 'expression' -> (self map: { 'ast' -> self tree }) }.
    (self chance: 15) ifTrue: [c at: 'enforced' put: false].
    constraints add: c].
  pairs := OrderedCollection new.
  pairs add: 'supertypes' -> supers asArray; add: 'attributes' -> attributes asArray;
    add: 'constraints' -> constraints asArray.
  (self chance: 15) ifTrue: [pairs add: 'retired' -> true].
  (self chance: 15) ifTrue: [pairs add: 'validity' -> (self map: { 'start' -> 'a1'. 'end' -> 'a2' })].
  "A relationship type: roles, and often an enforced key starting at a role."
  (self chance: 40)
    ifTrue: [
      pairs add: 'roles' -> roles asArray.
      (self chance: 70) ifTrue: [
        pairs add: 'key' -> { #('r0' 'r1' 'm') at: (self next: 3). 'a1' }; add: 'key_enforced' -> true]]
    ifFalse: [attributes addAll: roles. pairs at: 2 put: 'attributes' -> attributes asArray].
  ^ self map: pairs asArray.
Gen >> model
  | n entities |
  n := 2 + (self next: 5).
  entities := PBItemMap new.
  1 to: n do: [:i | entities at: (self name: i) put: (self entity: i of: n)].
  ^ self map: { 'entities' -> entities }.

| c scratch tree space installed counts schema reader wrong generated other |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/schema-rules.XXXXXX' }) output trimSeparators.
counts := Dictionary new.
installed := [:label :aModules | | held |
  space := PBObjectSpace storage: (PBFileStorage path: tree , '/' , label).
  [| db tr session entities |
   db := space newDatabase: 'db'.
   aModules do: [:name | db run: [:t | t installModule: name]].
   tr := db newTransaction.
   session := tr semanticSession.
   entities := PBEntityReader on: session.
   schema := entities schema.
   reader := entities conceptReader: schema.
   held := { Compare schema: schema counts: counts. Compare checks: schema reader: reader counts: counts.
     (reader _schemaFor: session _verified) == schema }.
   tr abort]
    ensure: [space close].
  held].

wrong := installed value: 'erp' value: #('erp_model' 'erp_sales' 'erp_pricing' 'erp_labels' 'erp_crm' 'erp_forecast'
  'erp_regions' 'erp_rules' 'acme_sales' 'acme_delivery').
c that: 'the ERP and kit modules: every part and check is the pre-change one, read from the reader''s schema'
  is: wrong equals: { #(). #(). true }.
wrong := installed value: 'uml' value: #('acme_uml' 'acme_uml_positive').
c that: 'the UML invariants: every part and check is the pre-change one' is: wrong equals: { #(). #(). true }.
wrong := installed value: 'rel' value: #('acme_rush' 'acme_rel_positive' 'acme_keyed' 'acme_idn' 'acme_t13').
c that: 'the inherited, relationship and key fixtures: every part and check is the pre-change one'
  is: wrong equals: { #(). #(). true }.
('note catalogs: ' , counts printString) displayNl.

generated := OrderedCollection new.
1 to: 60 do: [:k |
  schema := PBSchema on: (Gen seed: k) model registry: nil.
  reader := Readers over: schema.
  generated addAll: (Compare schema: schema counts: counts).
  generated addAll: (Compare checks: schema reader: reader counts: counts)].
('note with the generated models: ' , counts printString) displayNl.
c that: '60 generated models: every part and check is the pre-change one' is: generated asArray equals: #().
c that: 'no check fails for want of a part of the reader' is: (counts at: #broken ifAbsent: [0]) equals: 0.
c that: 'the comparisons met what they compare'
  is: (#(#singleEnds #aggregates #has #isA #rules #operands #keyed #checks #refused #passedChanged #atoms #violations #oddEnds)
    select: [:k | (counts at: k ifAbsent: [0]) < 20]) equals: #().

"A part is built once: the same value on the second question."
schema := PBSchema on: (Gen seed: 4) model registry: nil.
c that: 'every part is built once, and a type the catalog does not describe keeps none'
  is: ((#('gen.T1') collect: [:t |
    { (schema _subtypesOf: t) == (schema _subtypesOf: t).
      (schema _aggregatesOf: t over: 'r0') == (schema _aggregatesOf: t over: 'r0').
      (schema _singleEndsOf: t) == (schema _singleEndsOf: t).
      (schema _invariantsOf: t) == (schema _invariantsOf: t).
      (schema _relKeysOf: t) == (schema _relKeysOf: t).
      (schema _invariantsOf: 'gen.Nope') isEmpty.
      (schema _subtypesOf: t) == (schema _subtypesOf: t) }]) at: 1)
  equals: #(true true true true true true true).
schema := PBSchema on: (Gen seed: 1) model registry: nil.
other := (Gen seed: 1) model.
c that: 'a check over another model object than the reader''s schema reads no part'
  is: { PBConstraints _schemaOf: (Readers over: schema) model: other type: 'gen.T1'.
    (PBConstraints _schemaOf: (Readers over: schema) model: schema model type: 'gen.T1') == schema.
    PBConstraints _schemaOf: (Readers over: schema) model: schema model type: 'gen.Nope' }
  equals: #(nil true nil).
c that: 'no public selector answers a part'
  is: (#(subtypesOf: aggregatesOf:over: singleEndsOf: invariantsOf: operandsOf:at: relKeysOf:)
    select: [:s | (schema respondsTo: s)]) equals: #().
c report displayNl.
