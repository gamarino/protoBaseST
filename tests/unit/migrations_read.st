"EXPECT: ok 38"
"Declared migrations read at read time, against proto_db v2.0.0rc6 (plan phase 3, Task 10; decision D78;
 proto_db/semantic/migrations.py convert, applies, type_migrations, subject_type, is_retired; statements.py
 stored_migrations; session.py _migrations and the migrations key of describe).

 The migration vectors (../conformance/vectors-migrations/cases.json, pinned below and in
 fetch_migration_vectors.sh; recorded by tests/interop/py_rc6_compose_vectors.py, its migrations set) hold every call
 rc6's own tests made into those functions while they ran, the rc6 test functions the migrations checklist assigns to
 Task 10 (migration_tests.txt), with what rc6 answered. Each call is replayed here:
   stored_migrations     PBMigrations storedOf:, over the root the recording wrote record by record
   type_migrations       PBMigrations typeMigrations:in:items:
   session_migrations    PBMigrations migrationsOf:in:migrationItems: (the session's _migrations, over the
                         migration statements it read)
   described_migrations  PBMigrations describedMigrationsOf:in:migrationItems: (describe's migrations key; an
                         empty list where describe leaves the key out)
   subject_type          PBMigrations subjectType:in:
   is_retired            PBMigrations isRetired:
   convert               PBMigrations convert:migrations:reader:, over the stored record the recording wrote (a
                         MigrationTestRecord of its type name and state) and a PBConversionReader that answers
                         what rc6's reader answered: the entity, the composed catalog, the cells whose existence
                         the conversion asked (in the order it asked them) and the entity's notes when it read them
   applies               PBMigrations applies:toRecord:reader:, the same way
 A refusal must be rc6's through decision P3-5's mappings (_rc6refusal.st). An answer is compared strictly, as
 Python tells values apart (catalog_model.st's comparison), and every map answered is checked for its key order at
 every depth (decision P3-12). A converted record is compared by its type name, its attributes in their order and
 each value strictly (a Set end member by member, in any order: a proto_db Set's order is not part of its
 contract), and whether it is the record given (rc6's 'is', the idempotence of a conversion) must be rc6's too.
 What a conversion asked its reader is compared with what rc6's asked: the same cells in the same order, and the
 notes read exactly when rc6 read them. Each rc6 test is one check, labelled 'rc6 <function>': it passes when it
 made at least one recorded call and every call it made is answered as rc6 answered. The case
 'interop/rc6_migration_cases.py::...' is protoBaseST's own (rc6's property test over fixed examples, since the
 rc6 venv has no hypothesis), recorded from rc6 the same way."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_rc6refusal'.
Import from: '_migrationrecord'.

| c json cases calls values decode decoded strict keyOrder rawKeyOrder recordClasses outcomeOf results failures
  orders orderFailures left check pinnedCalls pinnedSha recordDiff readerOf answerOf converted again idempotent
  model items |
c := Check new.
json := (Import from: 'json') JSON.

"--- the vectors -----------------------------------------------------------------------------------------------"
pinnedCalls := 455.
pinnedSha := '402ee6ecdfe0f945ab026a9fd1d3aefbf3c345eac29d666966f7f8f0910169b6'.
c that: 'the migration vectors have the pinned digest'
  is: '../conformance/vectors-migrations/cases.json' asFileReference binaryContents sha256 hex asLowercase
  equals: pinnedSha.
cases := json parse: '../conformance/vectors-migrations/cases.json' asFileReference contents.
calls := cases at: 'calls'.
values := cases at: 'values'.
c that: 'the migration vectors hold the pinned number of calls' is: calls size equals: pinnedCalls.

"The record classes by rc6's type name: the catalog's (a statements root holds Statements, their values Extensions
 and Migrations, and these their elements) and PBObject, rc6's DBObject (the records protoBaseST's own cases build in
 memory); a record of any other type is a data record: a MigrationTestRecord."
recordClasses := Dictionary new.
{ PBStatement. PBCatalogExtension. PBMigration. PBCatalogAttribute. PBCatalogRole. PBCatalogConstraint.
  PBCatalogIntent. PBCatalogExpression. PBCatalogEntity. PBCatalogRelationship. PBAttribution. PBObject }
  do: [:each | recordClasses at: each typeName put: each].

"The value of a typed form: catalog_model.st's forms, @dictionary a PBDictionary of its pairs in order, @record an
 in-memory record of that type holding the decoded fields, @list and @pset a PBList and a PBSet of the decoded
 members, @value the decoded value of that index."
decode := nil.
decode := [:form |
  (form isKindOf: Dictionary)
    ifTrue: [
      (form includesKey: '@map') ifTrue: [
        | d |
        d := PBItemMap new.
        (form at: '@map') do: [:pair | d at: (decode value: pair first) put: (decode value: pair last)].
        d]
      ifFalse: [
        (form includesKey: '@tup') ifTrue: [PBTuple withAll: ((form at: '@tup') collect: [:v | decode value: v])]
        ifFalse: [
          (form includesKey: '@set') ifTrue: [((form at: '@set') collect: [:v | decode value: v]) asSet]
          ifFalse: [
            (form includesKey: '@codec') ifTrue: [PBCodec decode: (Check bytes: (form at: '@codec'))]
            ifFalse: [
              (form includesKey: '@dictionary') ifTrue: [
                (form at: '@dictionary') inject: PBDictionary new into: [:d :pair |
                  d setAt: (decode value: pair first) value: (decode value: pair last)]]
              ifFalse: [
                (form includesKey: '@record') ifTrue: [
                  | state parents |
                  state := PBFrozenDict withAssociations:
                    ((form at: 'fields') collect: [:pair | pair first -> (decode value: pair last)]) asArray.
                  parents := (form includesKey: 'parents') ifTrue: [
                    PBTuple withAll: ((form at: 'parents') collect: [:v | decode value: v])].
                  (recordClasses includesKey: (form at: '@record'))
                    ifTrue: [(recordClasses at: (form at: '@record')) _unsavedWithState: state parents: parents]
                    ifFalse: [MigrationTestRecord named: (form at: '@record') state: state parents: parents]]
                ifFalse: [
                  (form includesKey: '@list') ifTrue: [PBList new extend: ((form at: '@list') collect: [:v | decode value: v])]
                  ifFalse: [
                    (form includesKey: '@pset') ifTrue: [
                      (form at: '@pset') inject: PBSet new into: [:s :v | s add: (decode value: v)]]
                    ifFalse: [
                      (form includesKey: '@value') ifTrue: [decode value: (values at: (form at: '@value') + 1)]
                      ifFalse: [PBUnexpectedError signal: 'migrations_read.st: an unknown typed form ' , form printString]]]]]]]]]]
    ifFalse: [
      (form isKindOf: Array) ifTrue: [form collect: [:v | decode value: v]] ifFalse: [form]]].
"An argument, decoded afresh for each call: a call that changed what it is given would change nothing else."
decoded := [:index | decode value: (values at: index + 1)].


"nil when anActual is anExpected as Python tells values apart (catalog_model.st), a PBFrozenDict standing for a
 dict and a PBFrozenList for a list, else the path where they differ."
strict := nil.
strict := [:expected :actual :path |
  (expected isKindOf: Dictionary)
    ifTrue: [
      (((actual isKindOf: Dictionary) or: [actual isKindOf: PBFrozenDict])
          and: [(PBItemMap keysOf: expected) asArray = (PBItemMap keysOf: actual) asArray])
        ifFalse: [path , ': rc6 keys ' , (PBItemMap keysOf: expected) asArray printString , ', protoBaseST '
          , (((actual isKindOf: Dictionary) or: [actual isKindOf: PBFrozenDict])
            ifTrue: [(PBItemMap keysOf: actual) asArray printString] ifFalse: [actual printString])]
        ifTrue: [
          ((PBItemMap keysOf: expected) collect: [:k | strict value: (expected at: k) value: (actual at: k) value: path , '.' , k printString])
            detect: [:d | d notNil] ifNone: [nil]]]
    ifFalse: [
      ((expected isKindOf: PBTuple) or: [expected isKindOf: Array])
        ifTrue: [
          (((expected isKindOf: PBTuple)
              ifTrue: [actual isKindOf: PBTuple]
              ifFalse: [(actual isKindOf: Array) or: [(actual isKindOf: OrderedCollection) or: [actual isKindOf: PBFrozenList]]])
              and: [expected asArray size = actual asArray size])
            ifFalse: [path , ': rc6 ' , expected printString , ', protoBaseST ' , actual printString]
            ifTrue: [
              ((1 to: expected asArray size) asArray collect: [:i |
                strict value: (expected asArray at: i) value: (actual asArray at: i) value: path , '[' , (i - 1) printString , ']'])
                detect: [:d | d notNil] ifNone: [nil]]]
        ifFalse: [
          (expected isKindOf: Set)
            ifTrue: [((actual isKindOf: Set) and: [expected = actual]) ifTrue: [nil] ifFalse: [path , ': rc6 ' , expected printString , ', protoBaseST ' , actual printString]]
            ifFalse: [
              ((expected == true or: [expected == false]) or: [expected isNil])
                ifTrue: [expected == actual ifTrue: [nil] ifFalse: [path , ': rc6 ' , expected printString , ', protoBaseST ' , actual printString]]
                ifFalse: [
                  ((expected isString and: [expected isSymbol not])
                      ifTrue: [(actual isString and: [actual isSymbol not]) and: [expected = actual]]
                      ifFalse: [
                        (expected isKindOf: Integer)
                          ifTrue: [(actual isKindOf: Integer) and: [expected = actual]]
                          ifFalse: [(actual isClassObject not and: [actual class == expected class]) and: [expected = actual]]])
                    ifTrue: [nil]
                    ifFalse: [path , ': rc6 ' , expected printString , ', protoBaseST ' , actual printString]]]]]].

"The key order of protoBaseST's answer at every depth (catalog_model.st), a PBFrozenDict walked as the dict rc6's
 FrozenDict is, a PBFrozenList as a list."
keyOrder := nil.
keyOrder := [:aValue :path :out |
  ((aValue isKindOf: PBItemMap) or: [aValue isKindOf: PBFrozenDict])
    ifTrue: [
      | keys |
      keys := (PBItemMap keysOf: aValue) asArray.
      out add: path -> keys.
      keys do: [:k | keyOrder value: (aValue at: k) value: path , '.' , k printString value: out]]
    ifFalse: [
      (aValue isKindOf: Dictionary)
        ifTrue: [out add: path -> 'a plain Dictionary']
        ifFalse: [
          ((aValue isKindOf: Array) or: [(aValue isKindOf: OrderedCollection) or: [(aValue isKindOf: PBTuple) or: [aValue isKindOf: PBFrozenList]]]) ifTrue: [
            aValue asArray doWithIndex: [:each :i | keyOrder value: each value: path , '[' , (i - 1) printString , ']' value: out]]]].
  out].
rawKeyOrder := nil.
rawKeyOrder := [:aForm :path :out |
  (aForm isKindOf: Dictionary)
    ifTrue: [
      (aForm includesKey: '@map') ifTrue: [
        out add: path -> ((aForm at: '@map') collect: [:pair | pair first]) asArray.
        (aForm at: '@map') do: [:pair |
          rawKeyOrder value: pair last value: path , '.' , pair first printString value: out]].
      (aForm includesKey: '@tup') ifTrue: [
        (aForm at: '@tup') doWithIndex: [:each :i | rawKeyOrder value: each value: path , '[' , (i - 1) printString , ']' value: out]].
      (aForm includesKey: '@value') ifTrue: [rawKeyOrder value: (values at: (aForm at: '@value') + 1) value: path value: out]]
    ifFalse: [
      (aForm isKindOf: Array) ifTrue: [
        aForm doWithIndex: [:each :i | rawKeyOrder value: each value: path , '[' , (i - 1) printString , ']' value: out]]].
  out].

"nil when the record anActual is the recorded record aForm (its typed form): the same type name, the same attributes
 in the same order, each value strictly, and the same persisted parents in the same order (none when the form has
 none); a List member by member in order, a Set member by member in any order."
recordDiff := nil.
recordDiff := [:aForm :anActual :path |
  (aForm isKindOf: Dictionary)
    ifFalse: [strict value: (decode value: aForm) value: anActual value: path]
    ifTrue: [
      (aForm includesKey: '@record')
        ifTrue: [
          ((anActual isClassObject not and: [anActual isKindOf: PBAtom])
              and: [anActual _pbRecordTypeName = (aForm at: '@record')
              and: [(anActual state keys asArray) = ((aForm at: 'fields') collect: [:pair | pair first]) asArray]])
            ifFalse: [path , ': rc6 ' , (aForm at: '@record') , ' '
              , ((aForm at: 'fields') collect: [:pair | pair first]) asArray printString , ', protoBaseST '
              , ((anActual isClassObject not and: [anActual isKindOf: PBAtom])
                ifTrue: [anActual _pbRecordTypeName printString , ' ' , anActual state keys asArray printString]
                ifFalse: [anActual printString])]
            ifTrue: [
              | expectedParents actualParents |
              expectedParents := (aForm at: 'parents' ifAbsent: [#()]) asArray.
              actualParents := (anActual _persistedParents ifNil: [#()]) asArray.
              (expectedParents size = actualParents size
                  and: [(1 to: expectedParents size) allSatisfy: [:i |
                    (recordDiff value: (expectedParents at: i) value: (actualParents at: i) value: path) isNil]])
                ifFalse: [path , ': rc6''s parents ' , expectedParents printString , ', protoBaseST''s '
                  , actualParents printString]
                ifTrue: [
                  ((aForm at: 'fields') collect: [:pair |
                      recordDiff value: pair last value: (anActual state at: pair first) value: path , '.' , pair first])
                    detect: [:d | d notNil] ifNone: [nil]]]]
        ifFalse: [
          (aForm includesKey: '@list')
            ifTrue: [
              ((anActual isKindOf: PBList) and: [anActual count = (aForm at: '@list') size])
                ifFalse: [path , ': rc6 a List of ' , (aForm at: '@list') size printString , ', protoBaseST ' , anActual printString]
                ifTrue: [
                  | members |
                  members := OrderedCollection new.
                  anActual do: [:each | members add: each].
                  ((1 to: members size) asArray collect: [:i |
                    recordDiff value: ((aForm at: '@list') at: i) value: (members at: i) value: path , '[' , (i - 1) printString , ']'])
                    detect: [:d | d notNil] ifNone: [nil]]]
            ifFalse: [
              (aForm includesKey: '@pset')
                ifTrue: [
                  | members |
                  members := OrderedCollection new.
                  (anActual isKindOf: PBSet) ifTrue: [anActual do: [:each | members add: each]].
                  ((anActual isKindOf: PBSet) and: [members size = (aForm at: '@pset') size])
                    ifFalse: [path , ': rc6 a Set of ' , (aForm at: '@pset') size printString , ', protoBaseST ' , anActual printString]
                    ifTrue: [
                      (aForm at: '@pset') inject: nil into: [:found :expected |
                        found notNil
                          ifTrue: [found]
                          ifFalse: [
                            | match |
                            match := members detect: [:each | (recordDiff value: expected value: each value: path) isNil] ifNone: [nil].
                            match isNil
                              ifTrue: [path , ': no member of protoBaseST''s Set is rc6''s ' , expected printString]
                              ifFalse: [members remove: match. nil]]]]]
                ifFalse: [strict value: (decode value: aForm) value: anActual value: path]]]]].

"A PBConversionReader answering what rc6's reader answered (its recorded form aForm), and logging in aLog what the
 conversion asks: the cells whose existence it asks, and whether it reads the notes."
readerOf := [:aForm :aLog |
  | exists notes |
  exists := (aForm at: 'exists') isNil ifFalse: [
    [:cell |
      | pair |
      (aLog at: 'exists') add: cell.
      pair := (aForm at: 'exists') detect: [:each | each first = cell] ifNone: [nil].
      pair isNil
        ifTrue: [PBUnexpectedError signal: 'the conversion asks whether ' , cell , ' exists, which rc6''s never asked']
        ifFalse: [pair last]]].
  notes := (aForm at: 'notes') isNil ifFalse: [
    [aLog at: 'notes' put: true.
      ((aForm at: 'notes') includesKey: '@notes')
        ifTrue: [decode value: ((aForm at: 'notes') at: '@notes')]
        ifFalse: [PBUnexpectedError signal: 'the conversion reads the entity''s notes, which rc6''s never read']]].
  PBConversionReader
    entity: (decode value: (aForm at: 'entity'))
    model: ((aForm at: 'model') isNil ifTrue: [nil] ifFalse: [decoded value: (aForm at: 'model')])
    exists: exists
    notes: notes
    records: [:typeName |
      | pair |
      pair := (aForm at: 'classes') detect: [:each | each first = typeName] ifNone: [nil].
      pair isNil ifTrue: [PBUnexpectedError signal: 'the conversion asks for the class of ' , typeName
        , ', which rc6''s never looked up'].
      pair last ifTrue: [[:state | MigrationTestRecord named: typeName state: state]] ifFalse: [nil]]].

"What the conversion asked its reader, against what rc6's asked: nil when the same."
answerOf := [:call |
  | fn args |
  fn := call at: 'fn'.
  args := (call at: 'args') collect: [:i | decoded value: i].
  fn = 'stored_migrations' ifTrue: [PBMigrations storedOf: args first]
  ifFalse: [fn = 'type_migrations' ifTrue: [PBMigrations typeMigrations: (args at: 3) in: args first items: (args at: 2)]
  ifFalse: [fn = 'session_migrations' ifTrue: [PBMigrations migrationsOf: (args at: 3) in: (args at: 2) migrationItems: args first]
  ifFalse: [fn = 'described_migrations' ifTrue: [PBMigrations describedMigrationsOf: (args at: 3) in: (args at: 2) migrationItems: args first]
  ifFalse: [fn = 'subject_type' ifTrue: [PBMigrations subjectType: (args at: 2) in: args first]
  ifFalse: [fn = 'is_retired' ifTrue: [PBMigrations isRetired: args first]
  ifFalse: [PBUnexpectedError signal: 'migrations_read.st: an unknown call ' , fn]]]]]]].

"nil when protoBaseST answers the call as rc6 did, else what differs."
outcomeOf := [:call |
  | fn got log |
  fn := call at: 'fn'.
  log := Dictionary new at: 'exists' put: OrderedCollection new; at: 'notes' put: false; yourself.
  got := [
    | record |
    (fn = 'convert' or: [fn = 'applies'])
      ifTrue: [
        | reader form |
        form := values at: ((call at: 'args') at: 3) + 1.
        record := decoded value: ((call at: 'args') at: 1).
        reader := readerOf value: form value: log.
        fn = 'convert'
          ifTrue: [Array with: #answer with: (PBMigrations convert: record migrations: (decoded value: ((call at: 'args') at: 2)) reader: reader) with: record]
          ifFalse: [Array with: #answer with: (PBMigrations applies: (decoded value: ((call at: 'args') at: 2)) toRecord: record reader: reader) with: record]]
      ifFalse: [Array with: #answer with: (answerOf value: call) with: nil]]
    on: Error do: [:e | e return: (Array with: #refusal with: e)].
  (call includesKey: 'refusal')
    ifTrue: [
      got first = #refusal
        ifTrue: [Rc6Refusal differenceOf: (got at: 2) from: (call at: 'refusal')]
        ifFalse: ['rc6 refuses ' , ((call at: 'refusal') at: 'class') , ': ' , ((call at: 'refusal') at: 'text')
          , '; protoBaseST answers ' , (got at: 2) printString]]
    ifFalse: [
      got first = #refusal
        ifTrue: ['rc6 answers; protoBaseST refuses ' , (got at: 2) class name , ': ' , (got at: 2) messageText]
        ifFalse: [
          | difference form |
          (fn = 'convert' or: [fn = 'applies']) ifTrue: [
            form := values at: ((call at: 'args') at: 3) + 1.
            (form at: 'exists') isNil ifFalse: [
              (log at: 'exists') asArray = ((form at: 'exists') collect: [:pair | pair first]) asArray ifFalse: [
                difference := 'the conversion asks whether ' , (log at: 'exists') asArray printString
                  , ' exist, rc6''s asked ' , ((form at: 'exists') collect: [:pair | pair first]) asArray printString]].
            ((form at: 'notes') notNil and: [(log at: 'notes') ~= ((form at: 'notes') includesKey: '@notes')]) ifTrue: [
              difference := 'the conversion reads the notes: ' , (log at: 'notes') printString , ', rc6''s: '
                , ((form at: 'notes') includesKey: '@notes') printString]].
          difference isNil ifTrue: [
            fn = 'convert'
              ifTrue: [
                difference := recordDiff value: (values at: ((call at: 'answer') at: 'record') + 1) value: (got at: 2) value: '$'.
                (difference isNil and: [((got at: 2) == (got at: 3)) ~= ((call at: 'answer') at: 'same')]) ifTrue: [
                  difference := 'rc6''s conversion is the record given: ' , ((call at: 'answer') at: 'same') printString
                    , ', protoBaseST''s: ' , ((got at: 2) == (got at: 3)) printString]]
              ifFalse: [
                | expected |
                expected := decode value: (call at: 'answer').
                difference := strict value: expected value: (got at: 2) value: '$'.
                (difference isNil and: [fn ~= 'applies']) ifTrue: [
                  orders := orders + 1.
                  (rawKeyOrder value: (call at: 'answer') value: '$' value: OrderedCollection new) asArray
                      = (keyOrder value: (got at: 2) value: '$' value: OrderedCollection new) asArray
                    ifFalse: [orderFailures := orderFailures + 1. difference := 'the key order differs']]]].
          difference]]].

"--- every recorded call, then one check per rc6 test -------------------------------------------------------------"
results := Dictionary new.
failures := 0.
orders := 0.
orderFailures := 0.
calls doWithIndex: [:call :i |
  | outcome |
  outcome := outcomeOf value: call.
  results at: i - 1 put: outcome.
  outcome isNil ifFalse: [
    failures := failures + 1.
    failures <= 20 ifTrue: [
      ('DIFF call ' , (i - 1) printString , ' ' , (call at: 'fn') , ': ' , (outcome size <= 900
          ifTrue: [outcome]
          ifFalse: [(outcome copyFrom: 1 to: 300) , ' ... ' , (outcome copyFrom: outcome size - 599 to: outcome size)]))
        displayNl]]].
('calls answered differently: ' , failures printString) displayNl.
c that: 'every recorded call into the migrations is answered as rc6 answered' is: failures equals: 0.
('answers compared with their key order: ' , orders printString , ' (' , orderFailures printString , ' differ)') displayNl.
c that: 'every answer is compared with its key order' is: (orders > 0 and: [orderFailures = 0]) equals: true.
c that: 'every kind of call is recorded, and some conversions convert'
  is: { (calls collect: [:each | each at: 'fn']) asSet size.
    (calls anySatisfy: [:each | (each at: 'fn') = 'convert' and: [(each includesKey: 'answer') and: [((each at: 'answer') at: 'same') not]]]).
    (calls anySatisfy: [:each | (each at: 'fn') = 'convert' and: [(each includesKey: 'answer') and: [(each at: 'answer') at: 'same']]]) }
  equals: { 7. true. true }.

left := Dictionary new.
(cases at: 'tests') do: [:test |
  (test at: 'skipped') keysAndValuesDo: [:reason :n | left at: reason put: (left at: reason ifAbsent: [0]) + n]].
c that: 'every call a listed test makes is recorded (no reason leaves one out)' is: left size equals: 0.

"A converted record converts to itself (rc6's idempotence: the same object): every conversion of the vectors that
 converted, converted again by the same migrations and reader form."
idempotent := (calls select: [:each | (each at: 'fn') = 'convert' and: [(each includesKey: 'answer') and: [((each at: 'answer') at: 'same') not]]])
  collect: [:call |
    | log form |
    log := Dictionary new at: 'exists' put: OrderedCollection new; at: 'notes' put: false; yourself.
    form := values at: ((call at: 'args') at: 3) + 1.
    converted := PBMigrations convert: (decoded value: ((call at: 'args') at: 1))
      migrations: (decoded value: ((call at: 'args') at: 2)) reader: (readerOf value: form value: log).
    again := PBMigrations convert: converted migrations: (decoded value: ((call at: 'args') at: 2))
      reader: (readerOf value: form value: log).
    again == converted].
c that: 'a converted record converts to itself, the same record (idempotent)'
  is: { idempotent notEmpty. idempotent allSatisfy: [:each | each] } equals: { true. true }.

check := [:aLabel :anId |
  | test |
  test := (cases at: 'tests') detect: [:each | (each at: 'id') = anId] ifNone: [nil].
  c that: aLabel
    is: (test isNil
      ifTrue: ['no recorded test ' , anId]
      ifFalse: [
        (test at: 'calls') isEmpty
          ifTrue: ['no call into the migrations']
          ifFalse: [
            ((test at: 'calls') collect: [:i | results at: i]) detect: [:o | o notNil] ifNone: [
              (test at: 'outcome') = 'passed' ifTrue: [nil] ifFalse: [test at: 'outcome']]]])
    equals: nil].

check value: 'rc6 test_rename_reads_old_records_under_the_new_name' value: 'unit/test_semantic_migrations.py::test_rename_reads_old_records_under_the_new_name'.
check value: 'rc6 test_an_element_the_catalog_reads_is_renamed_and_its_old_name_keeps_resolving' value: 'unit/test_semantic_migrations.py::test_an_element_the_catalog_reads_is_renamed_and_its_old_name_keeps_resolving'.
check value: 'rc6 test_a_replacement_changes_the_state_only' value: 'unit/test_semantic_migrations.py::test_a_replacement_changes_the_state_only'.
check value: 'rc6 test_change_type_converts_on_read' value: 'unit/test_semantic_migrations.py::test_change_type_converts_on_read'.
check value: 'rc6 test_conversion_is_pure' value: 'unit/test_semantic_migrations.py::test_conversion_is_pure'.
check value: 'rc6 test_a_change_of_type_back_to_an_earlier_kind_is_not_ambiguous' value: 'unit/test_semantic_migrations.py::test_a_change_of_type_back_to_an_earlier_kind_is_not_ambiguous'.
check value: 'rc6 test_a_conversion_whose_result_no_write_would_accept_is_refused' value: 'unit/test_semantic_migrations.py::test_a_conversion_whose_result_no_write_would_accept_is_refused'.
check value: 'rc6 test_a_conversion_whose_result_is_an_int_for_a_decimal_is_widened_like_a_write' value: 'unit/test_semantic_migrations.py::test_a_conversion_whose_result_is_an_int_for_a_decimal_is_widened_like_a_write'.
check value: 'rc6 test_a_snapshot_before_a_migration_reads_the_old_values' value: 'unit/test_semantic_migrations.py::test_a_snapshot_before_a_migration_reads_the_old_values'.
check value: 'rc6 test_conversion_is_idempotent' value: 'unit/test_semantic_migrations.py::test_conversion_is_idempotent'.
check value: 'rc6 test_migrations_compose_in_the_order_they_were_accepted' value: 'unit/test_semantic_migrations.py::test_migrations_compose_in_the_order_they_were_accepted'.
check value: 'rc6 test_a_query_reads_converted_records_by_the_new_name_and_the_alias' value: 'unit/test_semantic_migrations.py::test_a_query_reads_converted_records_by_the_new_name_and_the_alias'.
check value: 'rc6 test_retire_hides_from_current_reads_and_history_still_sees' value: 'unit/test_semantic_migrations.py::test_retire_hides_from_current_reads_and_history_still_sees'.
check value: 'rc6 test_a_retired_element_is_refused_like_an_undeclared_name' value: 'unit/test_semantic_migrations.py::test_a_retired_element_is_refused_like_an_undeclared_name'.
check value: 'rc6 test_a_record_written_in_the_old_shape_after_the_migration_converts_on_read' value: 'unit/test_semantic_migrations.py::test_a_record_written_in_the_old_shape_after_the_migration_converts_on_read'.
check value: 'rc6 test_an_index_declared_after_a_rename_reads_every_record' value: 'unit/test_semantic_migrations.py::test_an_index_declared_after_a_rename_reads_every_record'.
check value: 'rc6 test_a_renamed_indexed_field_is_read_by_its_new_name' value: 'unit/test_semantic_migrations.py::test_a_renamed_indexed_field_is_read_by_its_new_name'.
check value: 'rc6 test_a_snapshot_before_the_backfill_still_reads_the_old_shape' value: 'unit/test_semantic_backfill.py::test_a_snapshot_before_the_backfill_still_reads_the_old_shape'.
check value: 'rc6 test_attribute_to_role_links_the_target' value: 'unit/test_semantic_backfill.py::test_attribute_to_role_links_the_target'.
check value: 'rc6 test_relation_to_relationship_reads_transient_atoms' value: 'unit/test_semantic_backfill.py::test_relation_to_relationship_reads_transient_atoms'.
check value: 'rc6 test_a_field_turned_into_a_role_is_refused_naming_its_migration' value: 'unit/test_semantic_backfill.py::test_a_field_turned_into_a_role_is_refused_naming_its_migration'.
check value: 'own: read time conversion equals backfill over fixed examples' value: 'interop/rc6_migration_cases.py::test_read_time_conversion_equals_backfill_over_fixed_examples'.
check value: 'own: an operation no conversion is built for is refused' value: 'interop/rc6_migration_cases.py::test_an_operation_no_conversion_is_built_for_is_refused'.
check value: 'own: an attribute_to_role conversion to a cell of another type or no cell is refused' value: 'interop/rc6_migration_cases.py::test_an_attribute_to_role_conversion_to_a_cell_of_another_type_or_no_cell_is_refused'.
check value: 'own: a change of type whose conversion gives no value is refused' value: 'interop/rc6_migration_cases.py::test_a_change_of_type_whose_conversion_gives_no_value_is_refused'.
check value: 'own: a relation_to_relationship without its class or over an embedded record is refused' value: 'interop/rc6_migration_cases.py::test_a_relation_to_relationship_without_its_class_or_over_an_embedded_record_is_refused'.
check value: 'own: a conversion keeps the parents and the legacy fields of the record' value: 'interop/rc6_migration_cases.py::test_a_conversion_keeps_the_parents_and_the_legacy_fields_of_the_record'.

"Every refusal a conversion makes is reached by a recorded call, and answered as rc6 refused it (outcomeOf compares
 each whole, through Rc6Refusal): the operation not built, the two of attribute_to_role, the two of
 relation_to_relationship and the three of a converted value's kind."
c that: 'the recorded refusals reach every refusal of a conversion'
  is: ((calls select: [:each | each includesKey: 'refusal']) collect: [:each |
      | text |
      text := (each at: 'refusal') at: 'text'.
      (#('built by a later phase' 'which is not a cell of' 'which does not exist in this version'
          'has no Python class in this process' 'reads a member that is neither' 'gives no value'
          'gives a value of the kind')
        detect: [:part | text includesSubstring: part] ifNone: [text])]) asSet size
  equals: 7.

"The conversion of a record of a type with no class in this image: _withState:old:new:value: of the generic record
 class (PBEntityRecord, plan Task 12a, decision P3-19) answers a new unsaved record of the same type name, with the
 persisted parents, holding the state; the opaque atom built here only gives the type name. The opaque path itself,
 a stored record proto_db wrote converted on read, is checked by tests/unit/semantic_as_of.st (the widget at version
 9, compared strictly with rc6) and by the replayed old_shape read (finding 12a M2)."
c that: 'a generic record of a classless type converts, keeping its type name and parents'
  is: ([| stored converted |
      stored := PBOpaqueAtom named: 'tests.migrations.Elsewhere'
        unloadedAt: (PBAtomPointer segment: (ByteArray new: 16) offset: 1) storage: Object new.
      converted := PBMigrations _withState: (PBEntityRecord typeName: 'tests.migrations.Elsewhere'
          state: (PBFrozenDict withAssociations: { 'old' -> 3 }) parents: (PBTuple withAll: #('x.Parent')))
        old: 'old' new: 'new' value: 4.
      { stored _pbRecordTypeName. converted class name. converted _pbRecordTypeName. converted state associations asArray.
        converted _persistedParents asArray. converted isSaved }]
    on: PBDBError do: [:e | e return: e messageText])
  equals: { 'tests.migrations.Elsewhere'. #PBEntityRecord. 'tests.migrations.Elsewhere'. { 'new' -> 4 }. #('x.Parent'). false }.

"--- applies:to:in: over the recorded calls ---------------------------------------------------------------------
 applies:to:in: is the test the session's _migrations makes of each migration statement it read: over every
 recorded session_migrations call that answers some migration, the statements it selects are, in order, those whose
 values rc6 answered; and a type the model does not describe has none."
items := calls select: [:each | (each at: 'fn') = 'session_migrations' and: [(each includesKey: 'answer')
  and: [(decode value: (each at: 'answer')) notEmpty]]].
c that: 'applies:to:in: selects what the session''s _migrations answers'
  is: { items notEmpty.
    (items collect: [:call |
      | args |
      args := (call at: 'args') collect: [:i | decoded value: i].
      strict
        value: (decode value: (call at: 'answer'))
        value: ((args first select: [:item | PBMigrations applies: item to: (args at: 3) in: (args at: 2)])
          collect: [:item | item at: 'value']) asArray
        value: '$']) asSet asArray }
  equals: { true. { nil } }.
c that: 'applies:to:in: of a type the model does not describe is false'
  is: (items isEmpty ifTrue: [nil] ifFalse: [
    | args |
    args := (items first at: 'args') collect: [:i | decoded value: i].
    PBMigrations applies: args first first to: 'no.such.Type' in: (args at: 2)])
  equals: false.

c report displayNl.
