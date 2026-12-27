"EXPECT: ok 65"
"The loading rule and the semantic session's data form against proto_db v2.0.0rc6 (plan phase 3, Task 11;
 proto_db/semantic/store.py verified_model, session.py describe, list_entities, verified_queries, reports,
 write_reports, rules.py effective_level and rule_name, catalog/atoms.py semantic_catalog_value).

 The store vectors (../conformance/vectors-store/cases.json, pinned below and in fetch_store_vectors.sh; recorded
 by tests/interop/py_rc6_compose_vectors.py, its store set) hold every call rc6's own tests made into those
 functions while they ran, the rc6 test functions the semantic, migrations, statements and agent checklists assign
 to Task 11 (store_tests.txt), with what rc6 answered. A test's child process (a reopen with an edited module file)
 is recorded as part of the test. Each call is replayed here:
   verified_model        PBSemanticStore verified:listed:code:statements:, the code of each module what rc6's
                         module_contributions answered when the call was made (a test may edit it); it answers the
                         stored model itself, or refuses
   session_describe      PBSemanticSession describe:qualifiers:, over a session that reads what the rc6 session
                         read: its verified catalog, its statement and migration items, its reports and
                         write_reports (Rc6RecordedSession below)
   list_entities         PBSemanticSession listEntities:, over the verified catalog the rc6 session read
   session_verified_queries
                         PBSemanticSession verifiedQueriesOf:, over the catalog and the statement items it read
   reports, write_reports
                         PBSemanticSession reportTable:root:kind:, over the root the recording wrote record by
                         record
   effective_level, rule_name
                         PBComposition effectiveLevel:, PBSemanticSession ruleName:constraint:
   semantic_catalog_value
                         PBCatalogItems catalogValue: (only a root of the wrong type is recorded)
 A refusal must be rc6's through decision P3-5's mappings (_rc6refusal.st); an answer is compared strictly, as Python
 tells values apart, with its key order at every depth (decision P3-12), as statements_read.st compares. Each rc6
 test is one check, labelled 'rc6 <function>': it passes when it made at least one recorded call, every call it
 made is answered as rc6 answered, and it passed under rc6. Such a check replays the calls a test makes; it ports the
 test only when those calls are what the test asserts: the checklists (semantic_checklist.tsv and its siblings) mark
 a test ported only then, and route the others (transaction and binding behaviour whose loading-rule calls are
 incidental) to phase 5, their calls still replayed here.

 The corpus checks. rc6_semantic_corpus.sh records the rc6 corpus once in this run (in a mktemp -d directory this
 test removes), and ../interop/_rc6_loading_select.py selects the three records these checks read:
   F27: a session over a database listing a module with no Smalltalk version (the library database of
     tutorial/semantic/01a, which lists library_model; this test loads no test fixture, gate answer Q4, decision
     P3-30, so the module has no Smalltalk version here) is made without a refusal, and its first
     describe: refuses with the registry's text (decision P2-2); so do its second describe: and a second session's
     catalog, with the same text (nothing is remembered, P2-17), where rc6, which has the module, answers.
   The retire row (test_semantic_migrations.py::test_retire_hides_from_current_reads_and_history_still_sees, whose
     recorded calls are replayed above too): on the chapter-11 database (tutorial/semantic/11_migrations/mem-0),
     which retires erp.Opportunity.title, rc6's describe of erp.Opportunity at the newest version omits title and
     at the newest version that still lists it lists it; protoBaseST's attributes are rc6's at both versions.
 Every other describe and list_entities of the corpus is compared whole by tests/interop/rc6_semantic_replay.sh.

 The parts (phase 4, Task 4). Whole, this test is far over half of the runner's 600 s on a loaded machine, so the
 runner does not run it (TOOLING in tests/run_tests.sh): it runs semantic_loading_part<n>.sh, which hand this
 program its part through _semantic_loading_part.sh and pin what the part replays and checks.
   semantic_loading.st                whole: every call, every check (by hand; 'ok 65')
   semantic_loading.st calls i/n      the calls of part i of n (call k, from 0, is in part (k mod n) + 1) and the
                                      checks over them. A test's check covers the calls it made that are in this
                                      part, so the parts together check every call of every test; no corpus is
                                      recorded and no rc6 venv is needed
   semantic_loading.st corpus [DIR]   the corpus checks alone, over a corpus recorded here, or over DIR

 The corpus checks SKIP without the rc6 interop venv (checked before the temporary directory is made)."
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_rules'.
Import from: '_check'.
Import from: '_rc6refusal'.

PBSemanticSession subclass: #Rc6RecordedSession instanceVariableNames: 'model items recordedMigrations auditReports commitReports'.

"A session over what an rc6 session read, as recorded: its verified catalog, its statement items (stored and its
 transaction's own), its migration items in force, its reports and write_reports."
Rc6RecordedSession class >> model: aModel items: anItems migrations: aMigrations reports: aReports writeReports: aWriteReports
  ^ self basicNew _setModel: aModel items: anItems migrations: aMigrations reports: aReports writeReports: aWriteReports.

Rc6RecordedSession >> _setModel: aModel items: anItems migrations: aMigrations reports: aReports writeReports: aWriteReports
  model := aModel.
  items := anItems.
  recordedMigrations := aMigrations.
  auditReports := aReports.
  commitReports := aWriteReports.
  ^ self.

Rc6RecordedSession >> _verified
  ^ model.

Rc6RecordedSession >> _statementItems
  ^ items.

Rc6RecordedSession >> _migrationItems
  ^ recordedMigrations.

Rc6RecordedSession >> reports
  ^ auditReports.

Rc6RecordedSession >> writeReports
  ^ commitReports.

"A recorded session reads no transaction: its sources are the recorded ones above, so there is no transaction whose
 read claim a read takes (PBSemanticSession >> _reading:, which every session read runs under since phase 5, Task 9,
 decision P5-32), and no snapshot to ask for one."
Rc6RecordedSession >> transaction
  ^ nil.

| c json cases calls values decode decoded strict keyOrder rawKeyOrder recordClasses answerOf outcomeOf results
  failures orders orderFailures left check pinnedCalls pinnedSha codeOf tree made spaces lines snapshotOf library
  session again other refusalOf attributesOf latest kept mode parts part inPart replayed arguments corpus |
c := Check new.
json := (Import from: 'json') JSON.

"--- the part of this run (the header) -------------------------------------------------------------------------"
arguments := Smalltalk arguments asArray.
mode := arguments isEmpty ifTrue: ['whole'] ifFalse: [arguments first].
(#('whole' 'calls' 'corpus') includes: mode)
  ifFalse: [PBUnexpectedError signal: 'semantic_loading.st: an unknown part ' , mode].
parts := 1.
part := 1.
mode = 'calls' ifTrue: [
  | share |
  share := (arguments at: 2) subStrings: '/'.
  part := share first asNumber.
  parts := share last asNumber.
  (part >= 1 and: [part <= parts]) ifFalse: [PBUnexpectedError signal: 'semantic_loading.st: no part ' , (arguments at: 2)]].
"Whether this run replays the call of that index (from 0)."
inPart := [:anIndex | mode = 'whole' or: [mode = 'calls' and: [anIndex \\ parts = (part - 1)]]].

"--- the vectors -----------------------------------------------------------------------------------------------"
pinnedCalls := 130.
pinnedSha := '42c665defcb4e49a60b3afd4fa04c9e8ca6b11f8d34693579a83ae47801590a6'.
mode = 'corpus' ifFalse: [
c that: 'the store vectors have the pinned digest'
  is: '../conformance/vectors-store/cases.json' asFileReference binaryContents sha256 hex asLowercase
  equals: pinnedSha.
  nil].
cases := json parse: '../conformance/vectors-store/cases.json' asFileReference contents.
calls := cases at: 'calls'.
values := cases at: 'values'.
mode = 'corpus' ifFalse: [c that: 'the store vectors hold the pinned number of calls' is: calls size equals: pinnedCalls].

"The record classes by rc6's type name: the reports' ValidationReports, and the values of a semantic root of the
 wrong type (a DBObject, an Entity)."
recordClasses := Dictionary new.
{ PBValidationReport. PBObject. PBCatalogEntity } do: [:each | recordClasses at: each typeName put: each].

"The value of a typed form (statements_read.st's forms, and @list a PBList of its decoded members)."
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
                  (recordClasses at: (form at: '@record')) _unsavedWithState: (PBFrozenDict withAssociations:
                    ((form at: 'fields') collect: [:pair | pair first -> (decode value: pair last)]) asArray)]
                ifFalse: [
                  (form includesKey: '@list') ifTrue: [PBList new extend: ((form at: '@list') collect: [:v | decode value: v])]
                  ifFalse: [
                    (form includesKey: '@value') ifTrue: [decode value: (values at: (form at: '@value') + 1)]
                    ifFalse: [PBUnexpectedError signal: 'semantic_loading.st: an unknown typed form ' , form printString]]]]]]]]]
    ifFalse: [
      (form isKindOf: Array) ifTrue: [form collect: [:v | decode value: v]] ifFalse: [form]]].
"An argument, decoded afresh for each call: a call that changed what it is given would change nothing else."
decoded := [:index | decode value: (values at: index + 1)].
"The code of verified_model: a block answering each module's item as rc6's module_contributions answered it; a
 module whose contributions rc6 refused is a failure of the replay when the rule asks for it."
codeOf := [:index |
  | entries |
  entries := Dictionary new.
  ((values at: index + 1) at: '@code') do: [:pair | entries at: pair first put: pair last].
  [:name |
    | entry |
    entry := entries at: name ifAbsent: [PBUnexpectedError signal: 'semantic_loading.st: no code recorded for ' , name].
    (entry includesKey: 'item')
      ifTrue: [decoded value: (entry at: 'item')]
      ifFalse: [PBUnexpectedError signal: 'semantic_loading.st: rc6 refused the code of ' , name , ': '
        , ((entry at: 'refusal') at: 'text')]]].

"nil when anActual is anExpected as Python tells values apart (statements_read.st), else the path where they differ."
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

"The key order of protoBaseST's answer at every depth, and of rc6's recorded pairs (statements_read.st)."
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

"The answer protoBaseST gives to a call."
answerOf := [:call |
  | fn args |
  fn := call at: 'fn'.
  args := call at: 'args'.
  fn = 'verified_model' ifTrue: [
    | stored |
    stored := decoded value: args first.
    (PBSemanticStore verified: stored listed: (decoded value: (args at: 2)) code: (codeOf value: (args at: 4))
        statements: (decoded value: (args at: 3))) == stored
      ifTrue: [nil]
      ifFalse: ['another model than the stored one']]
  ifFalse: [fn = 'session_describe' ifTrue: [
      (Rc6RecordedSession model: (decoded value: args first) items: (decoded value: (args at: 2))
          migrations: (decoded value: (args at: 3)) reports: (decoded value: (args at: 4))
          writeReports: (decoded value: (args at: 5)))
        describe: (decoded value: (args at: 6)) qualifiers: (decoded value: (args at: 7))]
  ifFalse: [fn = 'list_entities' ifTrue: [
      (Rc6RecordedSession model: (decoded value: args first) items: #() migrations: #() reports: nil writeReports: nil)
        listEntities: (decoded value: (args at: 2))]
  ifFalse: [fn = 'session_verified_queries' ifTrue: [
      (Rc6RecordedSession model: (decoded value: args first) items: (decoded value: (args at: 2)) migrations: #()
          reports: nil writeReports: nil)
        verifiedQueriesOf: (decoded value: (args at: 3))]
  ifFalse: [fn = 'reports' ifTrue: [
      PBSemanticSession reportTable: (decoded value: args first) root: PBSemanticSession reportsRoot kind: 'audit']
  ifFalse: [fn = 'write_reports' ifTrue: [
      PBSemanticSession reportTable: (decoded value: args first) root: PBSemanticSession writeReportsRoot kind: 'commit']
  ifFalse: [fn = 'effective_level' ifTrue: [PBComposition effectiveLevel: (decoded value: args first)]
  ifFalse: [fn = 'rule_name' ifTrue: [
      PBSemanticSession ruleName: (decoded value: args first) constraint: (decoded value: (args at: 2))]
  ifFalse: [fn = 'semantic_catalog_value' ifTrue: [(PBCatalogItems catalogValue: (decoded value: args first)) isNil
      ifTrue: [nil] ifFalse: ['a catalog']]
  ifFalse: [PBUnexpectedError signal: 'semantic_loading.st: an unknown call ' , fn]]]]]]]]]].

"nil when protoBaseST answers the call as rc6 did, else what differs."
outcomeOf := [:call |
  | got |
  got := [Array with: #answer with: (answerOf value: call)] on: Error do: [:e | e return: (Array with: #refusal with: e)].
  (call includesKey: 'refusal')
    ifTrue: [
      got first = #refusal
        ifTrue: [Rc6Refusal differenceOf: (got at: 2) from: (call at: 'refusal')]
        ifFalse: ['rc6 refuses ' , ((call at: 'refusal') at: 'class') , ': ' , ((call at: 'refusal') at: 'text')
          , '; protoBaseST answers ' , (got at: 2) printString]]
    ifFalse: [
      | expected |
      expected := decode value: (call at: 'answer').
      got first = #refusal
        ifTrue: ['rc6 answers ' , (expected printString copyFrom: 1 to: (expected printString size min: 400))
          , '; protoBaseST refuses ' , (got at: 2) class name , ': ' , (got at: 2) messageText]
        ifFalse: [
          | difference |
          difference := strict value: expected value: (got at: 2) value: '$'.
          (difference isNil and: [(call at: 'answer') notNil]) ifTrue: [
            orders := orders + 1.
            (rawKeyOrder value: (call at: 'answer') value: '$' value: OrderedCollection new) asArray
                = (keyOrder value: (got at: 2) value: '$' value: OrderedCollection new) asArray
              ifFalse: [orderFailures := orderFailures + 1. difference := 'the key order differs']].
          difference]]].

"--- every recorded call, then one check per rc6 test -------------------------------------------------------------"
results := Dictionary new.
failures := 0.
orders := 0.
orderFailures := 0.
replayed := 0.
calls doWithIndex: [:call :i |
  (inPart value: i - 1) ifTrue: [
  | outcome |
  replayed := replayed + 1.
  outcome := outcomeOf value: call.
  results at: i - 1 put: outcome.
  outcome isNil ifFalse: [
    failures := failures + 1.
    failures <= 20 ifTrue: [
      ('DIFF call ' , (i - 1) printString , ' ' , (call at: 'fn') , ': ' , (outcome size <= 900
          ifTrue: [outcome]
          ifFalse: [(outcome copyFrom: 1 to: 300) , ' ... ' , (outcome copyFrom: outcome size - 599 to: outcome size)]))
        displayNl]]]].
mode = 'corpus' ifFalse: [
('replayed ' , replayed printString , ' of ' , calls size printString , ' calls (part ' , part printString , '/'
  , parts printString , ')') displayNl.
('calls answered differently: ' , failures printString) displayNl.
c that: 'every recorded call into the loading rule and the session is answered as rc6 answered' is: failures equals: 0.
('answers compared with their key order: ' , orders printString , ' (' , orderFailures printString , ' differ)') displayNl.
c that: 'every answer is compared with its key order' is: (orders > 0 and: [orderFailures = 0]) equals: true.
c that: 'every call kind of the store set is recorded'
  is: ((calls collect: [:call | call at: 'fn']) asSet asArray asSortedCollection: [:a :b | a <= b]) asArray
  equals: #('effective_level' 'list_entities' 'reports' 'rule_name' 'semantic_catalog_value' 'session_describe'
    'session_verified_queries' 'verified_model' 'write_reports').

left := Dictionary new.
(cases at: 'tests') do: [:test |
  (test at: 'skipped') keysAndValuesDo: [:reason :n | left at: reason put: (left at: reason ifAbsent: [0]) + n]].
c that: 'every call a listed test makes is recorded (no reason leaves one out)' is: left size equals: 0.
nil].

check := [:aLabel :anId |
  | test mine |
  test := (cases at: 'tests') detect: [:each | (each at: 'id') = anId] ifNone: [nil].
  mine := test isNil ifTrue: [#()] ifFalse: [(test at: 'calls') asArray select: [:i | inPart value: i]].
  "A test missing from the recording, or without a call, fails in the first part."
  (mine isEmpty not or: [mode ~= 'corpus' and: [part = 1 and: [test isNil or: [(test at: 'calls') isEmpty]]]]) ifTrue: [
  c that: aLabel
    is: (test isNil
      ifTrue: ['no recorded test ' , anId]
      ifFalse: [
        (test at: 'calls') isEmpty
          ifTrue: ['no call into the loading rule or the session']
          ifFalse: [
            (mine collect: [:i | results at: i]) detect: [:o | o notNil] ifNone: [
              (test at: 'outcome') = 'passed' ifTrue: [nil] ifFalse: [test at: 'outcome']]]])
    equals: nil]].

"test_semantic_catalog_store.py"
check value: 'rc6 test_rc4_database_without_semantic_catalog' value: 'unit/test_semantic_catalog_store.py::test_rc4_database_without_semantic_catalog'.
check value: 'rc6 test_code_that_differs_from_the_stored_catalog_raises' value: 'unit/test_semantic_catalog_store.py::test_code_that_differs_from_the_stored_catalog_raises'.
check value: 'rc6 test_a_catalog_whose_module_set_is_not_the_installed_list_is_not_supported_until_the_next_install' value: 'unit/test_semantic_catalog_store.py::test_a_catalog_whose_module_set_is_not_the_installed_list_is_not_supported_until_the_next_install'.
check value: 'rc6 test_a_stored_catalog_is_checked_when_read' value: 'unit/test_semantic_catalog_store.py::test_a_stored_catalog_is_checked_when_read'.
check value: 'rc6 test_reading_the_catalog_does_not_enter_the_read_set' value: 'unit/test_semantic_catalog_store.py::test_reading_the_catalog_does_not_enter_the_read_set'.
check value: 'rc6 test_list_entities_gives_type_name_label_and_meaning' value: 'unit/test_semantic_catalog_store.py::test_list_entities_gives_type_name_label_and_meaning'.
check value: 'rc6 test_semantic_takes_a_transaction_or_a_snapshot' value: 'unit/test_semantic_catalog_store.py::test_semantic_takes_a_transaction_or_a_snapshot'.
check value: 'rc6 test_as_of_describe_uses_that_versions_catalog' value: 'unit/test_semantic_catalog_store.py::test_as_of_describe_uses_that_versions_catalog'.
check value: 'rc6 test_the_binding_ends_on_the_newest_committed_list' value: 'unit/test_semantic_catalog_store.py::test_the_binding_ends_on_the_newest_committed_list'.
check value: 'rc6 test_a_catalog_holding_modules_the_database_does_not_list_names_them' value: 'unit/test_semantic_catalog_store.py::test_a_catalog_holding_modules_the_database_does_not_list_names_them'.
check value: 'rc6 test_a_transaction_that_read_its_snapshot_before_a_rebind_keeps_its_list' value: 'unit/test_semantic_catalog_store.py::test_a_transaction_that_read_its_snapshot_before_a_rebind_keeps_its_list'.
check value: 'rc6 test_a_transaction_on_a_bound_list_that_binds_after_an_install_keeps_its_list' value: 'unit/test_semantic_catalog_store.py::test_a_transaction_on_a_bound_list_that_binds_after_an_install_keeps_its_list'.
check value: 'rc6 test_a_transaction_on_a_list_read_before_the_space_bound_it_keeps_it' value: 'unit/test_semantic_catalog_store.py::test_a_transaction_on_a_list_read_before_the_space_bound_it_keeps_it'.
check value: 'rc6 test_a_database_moved_to_a_later_lineage_on_a_list_never_adopted_mismatches_until_reloaded' value: 'unit/test_semantic_catalog_store.py::test_a_database_moved_to_a_later_lineage_on_a_list_never_adopted_mismatches_until_reloaded'.
check value: 'rc6 test_reload_rebinds_a_database_whose_current_root_orders_below_its_binding' value: 'unit/test_semantic_catalog_store.py::test_reload_rebinds_a_database_whose_current_root_orders_below_its_binding'.
check value: 'rc6 test_a_database_moved_to_a_later_lineage_binds_its_adopted_list' value: 'unit/test_semantic_catalog_store.py::test_a_database_moved_to_a_later_lineage_binds_its_adopted_list'.
check value: 'rc6 test_a_force_rejoin_survivor_rebinds_to_the_root_it_now_follows' value: 'unit/test_semantic_catalog_store.py::test_a_force_rejoin_survivor_rebinds_to_the_root_it_now_follows'.
check value: 'rc6 test_a_survivor_transaction_on_another_root_marks_the_database_stale_until_reloaded' value: 'unit/test_semantic_catalog_store.py::test_a_survivor_transaction_on_another_root_marks_the_database_stale_until_reloaded'.
check value: 'rc6 test_inside_the_failure_model_an_older_snapshot_changes_nothing' value: 'unit/test_semantic_catalog_store.py::test_inside_the_failure_model_an_older_snapshot_changes_nothing'.
"test_semantic_rules.py, test_semantic_audits.py, test_semantic_constraints.py, test_semantic_erp_experiment.py,
 test_catalog_atoms.py"
check value: 'rc6 test_effective_level' value: 'unit/test_semantic_rules.py::test_effective_level'.
check value: 'rc6 test_a_stored_uncheckable_rule_reads_as_described_and_not_checked' value: 'unit/test_semantic_rules.py::test_a_stored_uncheckable_rule_reads_as_described_and_not_checked'.
check value: 'rc6 test_describe_shows_the_latest_report_and_its_version' value: 'unit/test_semantic_audits.py::test_describe_shows_the_latest_report_and_its_version'.
check value: 'rc6 test_a_caveat_carries_a_violation_a_write_recorded_after_later_commits' value: 'unit/test_semantic_audits.py::test_a_caveat_carries_a_violation_a_write_recorded_after_later_commits'.
check value: 'rc6 test_a_corrupt_report_entry_is_corruption_naming_the_root_and_the_rule' value: 'unit/test_semantic_audits.py::test_a_corrupt_report_entry_is_corruption_naming_the_root_and_the_rule'.
check value: 'rc6 test_a_report_root_that_is_not_a_dictionary_is_corruption' value: 'unit/test_semantic_audits.py::test_a_report_root_that_is_not_a_dictionary_is_corruption'.
check value: 'rc6 test_a_stored_cross_entity_invariant_opens_for_reading_and_is_not_enforced' value: 'unit/test_semantic_constraints.py::test_a_stored_cross_entity_invariant_opens_for_reading_and_is_not_enforced'.
check value: 'rc6 test_the_erp_schema_has_at_least_20_types' value: 'unit/test_semantic_erp_experiment.py::test_the_erp_schema_has_at_least_20_types'.
check value: 'rc6 test_wrong_typed_semantic_root_is_corrupt' value: 'unit/test_catalog_atoms.py::test_wrong_typed_semantic_root_is_corrupt'.
"test_semantic_migrations.py, test_semantic_promotion_restart.py"
check value: 'rc6 test_retire_hides_from_current_reads_and_history_still_sees' value: 'unit/test_semantic_migrations.py::test_retire_hides_from_current_reads_and_history_still_sees'.
check value: 'rc6 test_a_retired_type_leaves_the_current_listing' value: 'unit/test_semantic_migrations.py::test_a_retired_type_leaves_the_current_listing'.
check value: 'rc6 test_describe_lists_the_migrations_of_the_type' value: 'unit/test_semantic_migrations.py::test_describe_lists_the_migrations_of_the_type'.
check value: 'rc6 test_a_restart_with_the_unchanged_module_keeps_the_promoted_levels' value: 'unit/test_semantic_promotion_restart.py::test_a_restart_with_the_unchanged_module_keeps_the_promoted_levels'.
check value: 'rc6 test_a_new_process_with_the_unchanged_module_keeps_the_promoted_levels' value: 'unit/test_semantic_promotion_restart.py::test_a_new_process_with_the_unchanged_module_keeps_the_promoted_levels'.
check value: 'rc6 test_a_module_file_that_states_the_promoted_levels_opens_with_them' value: 'unit/test_semantic_promotion_restart.py::test_a_module_file_that_states_the_promoted_levels_opens_with_them'.
check value: 'rc6 test_a_module_file_that_states_a_level_the_database_never_audited_is_refused' value: 'unit/test_semantic_promotion_restart.py::test_a_module_file_that_states_a_level_the_database_never_audited_is_refused'.
check value: 'rc6 test_a_module_file_that_states_a_lower_level_than_the_stored_one_is_refused' value: 'unit/test_semantic_promotion_restart.py::test_a_module_file_that_states_a_lower_level_than_the_stored_one_is_refused'.
check value: 'rc6 test_the_stored_catalog_is_never_rewritten_by_a_module_file_that_states_the_stored_levels' value: 'unit/test_semantic_promotion_restart.py::test_the_stored_catalog_is_never_rewritten_by_a_module_file_that_states_the_stored_levels'.
check value: 'rc6 test_a_module_file_may_restate_a_promoted_abstraction_and_bound' value: 'unit/test_semantic_promotion_restart.py::test_a_module_file_may_restate_a_promoted_abstraction_and_bound'.
check value: 'rc6 test_a_module_file_may_restate_one_promotion_and_keep_the_installed_other' value: 'unit/test_semantic_promotion_restart.py::test_a_module_file_may_restate_one_promotion_and_keep_the_installed_other'.
check value: 'rc6 test_a_module_file_that_states_a_bound_of_its_own_is_refused' value: 'unit/test_semantic_promotion_restart.py::test_a_module_file_that_states_a_bound_of_its_own_is_refused'.
check value: 'rc6 test_a_file_with_another_difference_is_refused_for_that_difference_first' value: 'unit/test_semantic_promotion_restart.py::test_a_file_with_another_difference_is_refused_for_that_difference_first'.
check value: 'rc6 test_the_file_restates_the_install_record_or_the_level_now_and_nothing_between' value: 'unit/test_semantic_promotion_restart.py::test_the_file_restates_the_install_record_or_the_level_now_and_nothing_between'.
check value: 'rc6 test_a_level_below_both_names_both_levels_and_the_relax' value: 'unit/test_semantic_promotion_restart.py::test_a_level_below_both_names_both_levels_and_the_relax'.
check value: 'rc6 test_an_operational_level_of_its_own_names_the_rule_level_statement' value: 'unit/test_semantic_promotion_restart.py::test_an_operational_level_of_its_own_names_the_rule_level_statement'.
"test_semantic_statements.py, test_semantic_statement_kinds.py, test_semantic_data_modules.py,
 test_semantic_agent_writes.py"
check value: 'rc6 test_loading_verifies_the_code_layer_only' value: 'unit/test_semantic_statements.py::test_loading_verifies_the_code_layer_only'.
check value: 'rc6 test_a_stored_composition_that_disagrees_with_its_statements_is_corruption' value: 'unit/test_semantic_statements.py::test_a_stored_composition_that_disagrees_with_its_statements_is_corruption'.
check value: 'rc6 test_a_code_layer_that_differs_from_the_code_raises_on_a_database_with_statements' value: 'unit/test_semantic_statements.py::test_a_code_layer_that_differs_from_the_code_raises_on_a_database_with_statements'.
check value: 'rc6 test_a_stored_qualified_defined_concept_keeps_reading_and_is_described_as_not_computed' value: 'unit/test_semantic_statement_kinds.py::test_a_stored_qualified_defined_concept_keeps_reading_and_is_described_as_not_computed'.
check value: 'rc6 test_a_database_extended_by_data_loads_with_the_code_modules_only' value: 'unit/test_semantic_data_modules.py::test_a_database_extended_by_data_loads_with_the_code_modules_only'.
check value: 'rc6 test_verified_queries_lists_the_parameters' value: 'unit/test_semantic_agent_writes.py::test_verified_queries_lists_the_parameters'.

"--- the corpus checks: F27 and the retire row ----------------------------------------------------------------"
"A calls part ends here: the corpus checks are the corpus part's."
mode = 'calls' ifTrue: [
  c report displayNl.
  Smalltalk exit: 0].
"The venv is checked before the temporary directory exists, so a skip leaves nothing behind."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  Smalltalk exit: 0].
tree := (OSProcess command: 'mktemp -d') trimSeparators.
spaces := Dictionary new.
corpus := arguments size = 2 ifTrue: [arguments last] ifFalse: [tree , '/corpus'].
[made := arguments size = 2
  ifTrue: [OSProcess run: 'test' arguments: { '-f'. corpus , '/semantic_counts.json' }]
  ifFalse: [OSProcess run: 'bash' arguments: { '../interop/rc6_semantic_corpus.sh'. corpus }].
c that: 'rc6 recorded the corpus' is: made exitCode equals: 0.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].

"The records read, selected by ../interop/_rc6_loading_select.py: the library database's newest describe, and
 erp.Opportunity's at the newest version and at the newest one that lists title."
made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && "$PY_RC6" -I ../interop/_rc6_loading_select.py "$1" "$2"'.
  'select'. corpus. tree , '/selected.jsonl' }.
c that: 'the corpus records read are selected' is: made exitCode equals: 0.
lines := ((FileReference path: tree , '/selected.jsonl') contents subStrings: (String with: Character lf))
  collect: [:line | json parse: line].
snapshotOf := [:aSpace :aRecord |
  | space |
  space := spaces at: aSpace
    ifAbsent: [spaces at: aSpace put: (PBObjectSpace storage: (PBFileStorage path: corpus , '/' , aSpace))].
  (space openDatabase: (aRecord at: 'database')) snapshotAt: (aRecord at: 'ref')].
"What aBlock answers, or the error it signals."
refusalOf := [:aBlock | [aBlock value] on: Error do: [:e | e return: e]].

"F27 over the library database (tutorial/semantic/01a; its library_model fixture, P3-30, is not loaded here): the
 newest version rc6 described, a record the corpus no longer holds out (gate answer Q4)."
library := lines first.
c that: 'rc6 described the library database, which lists library_model, and answered'
  is: { library notNil. library notNil and: [library at: 'answered']. library notNil and: [(library at: 'held_out') isNil] }
  equals: { true. true. true }.
session := refusalOf value: [(snapshotOf value: 'tutorial/semantic/01a_your_first_model/mem-0' value: library) semanticSession].
c that: 'F27: a session over a database listing a module with no Smalltalk version is made without a refusal'
  is: (session isKindOf: PBSemanticSession) equals: true.
session := (snapshotOf value: 'tutorial/semantic/01a_your_first_model/mem-0' value: library) semanticSession.
again := refusalOf value: [session describe: (library at: 'type_name')].
c that: 'F27: its first describe: refuses with the registry''s text (P2-2), compared whole'
  is: { again class. again messageText }
  equals: { PBNotSupportedError. 'Database ''library'' lists modules this process cannot load: Module ''library_model'' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)' }.
other := refusalOf value: [session describe: (library at: 'type_name')].
c that: 'F27: its second describe: refuses again, the same way (no remembered failure, P2-17)'
  is: { other class. other messageText } equals: { PBNotSupportedError. again messageText }.
other := refusalOf value: [(snapshotOf value: 'tutorial/semantic/01a_your_first_model/mem-0' value: library) semanticSession catalog].
c that: 'F27: a second session''s catalog refuses with the same text'
  is: { other class. other messageText } equals: { PBNotSupportedError. again messageText }.

"The retire row over the chapter-11 database: erp.Opportunity at the newest version rc6 described (title retired)
 and at the newest version that still lists title."
attributesOf := [:aDescription | ((aDescription at: 'attributes' ifAbsent: [#()]) collect: [:each | each at: 'name']) asArray].
latest := lines at: 2.
kept := lines at: 3.
c that: 'rc6 omits the retired title at the newest version and lists it at an earlier one'
  is: { latest notNil and: [((latest at: 'attributes') includes: 'title') not].
    kept notNil and: [(kept at: 'number') < (latest at: 'number')] }
  equals: { true. true }.
c that: 'rc6 test_retire_hides_from_current_reads_and_history_still_sees (over the corpus): protoBaseST describes erp.Opportunity at both versions with rc6''s attributes'
  is: ({ latest. kept } collect: [:record |
    attributesOf value: ((snapshotOf value: 'tutorial/semantic/11_migrations/mem-0' value: record) semanticSession
      describe: 'erp.Opportunity')])
  equals: ({ latest. kept } collect: [:record | (record at: 'attributes') asArray]).
] ensure: [
  spaces do: [:each | each close].
  OSProcess run: 'rm' arguments: { '-rf'. tree }].

c report displayNl.
