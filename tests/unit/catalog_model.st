"EXPECT: ok 102"
"The catalog model, the composition and the canonical form against proto_db v2.0.0rc6 (plan phase 3, Task 8;
 model.py check_model, canonical_form; compose.py compose_modules, describe, describe_enumeration, linearization,
 subtypes, is_a, index_paths; constraints.py check_enforceable).

 The compose vectors (../conformance/vectors-compose/cases.json, pinned below and in fetch_compose_vectors.sh;
 recorded by tests/interop/py_rc6_compose_vectors.py) hold every call rc6's own tests made into the composition
 while they ran, the rc6 test functions the semantic and declarations checklists assign to Task 8, with what rc6
 answered. Each call is replayed here:
   compose_modules       PBComposition composeModules:, its canonical form's SHA-256 and size equal to rc6's
   check_enforceable     PBComposition checkEnforceable:names:, the entities in rc6's order
   check_model           PBCatalogModel check:
   canonical_form        PBCatalogModel canonicalBytes:, its SHA-256 and size
   describe              PBComposition describe:in:
   describe_enumeration, linearization, subtypes, is_a, index_paths
                         PBComposition describeEnumeration:in:, linearizationOf:in:, subtypesOf:in:, is:a:in:,
                         indexPathsOf:of:in:
 A refusal must be rc6's through decision P3-5's mappings (_rc6refusal.st): its class the counterpart errors.st
 names, its text whole (or a row of rc6_refusal_texts.tsv). An answer is compared strictly, as Python tells values
 apart: a dict a map with the same keys in the same order (decision P3-12: rc6's dicts keep insertion order), a
 tuple a PBTuple and a list an Array, a frozenset a Set, an int an Integer and a float a Float, a str a String, a
 bool true or false, any other value of the same class and equal. Every describe answer is also checked for its
 key order alone, at every depth, and the count is printed: the expected keys are read from the recorded @map pairs
 themselves (rawKeyOrder), and protoBaseST's from each PBItemMap it answers (a plain Dictionary fails). Each rc6 test is one check, labelled
 'rc6 <function>': it passes when it made at least one recorded call and every call it made is answered as rc6
 answered. The tests that make no call into the composition (a declaration refused or checked in Python before
 anything is composed) are the declarations' (catalog_declarations.st) and are not listed here. The cases
 'interop/rc6_compose_cases.py::...' are protoBaseST's own, recorded from rc6 the same way: the first failure a
 fold or a check names, and describe's key order. Two of them are also replayed through protoBaseST's Smalltalk
 declarations (fix round 2): a Field restated with another value type and unit (rc6 names value_type, the first
 field Field.element writes), and the demo (acme_sales and acme_delivery, src/protobase/modules) composed from its
 declarations, whose module items, canonical form and every describe are rc6's, keys in rc6's order at every depth.

 Every call a listed test makes is recorded: the recorder numbers the statements' ids (no call is left out for
 Task 9's statement model), and a check_model argument holding a DBObject is recorded by its type. The count of
 calls the recorder left out, per reason, is printed and must stay 0.

 The _super walk carry: a descriptor that signals during inherited includes: (a computed attribute whose
 expression is a cycle) answers false, as rc6's _super answers False (resolution.py)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_rc6refusal'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.

PBModule subclass: #CmModelModule.
CmModelModule class >> moduleName ^ 'res_model'.
CmModelModule class >> extensions ^ { CmModelOrder }.
PBExtension subclass: #CmModelOrder.
CmModelOrder class >> typeName ^ 'res.Order'.
CmModelOrder class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int'.
      PBComputedDescriptor named: 'loop1' expression: 'loop2 + 1'.
      PBComputedDescriptor named: 'loop2' expression: 'loop1 + 1'.
      PBComputedDescriptor named: 'py' languages: #('python') with: #().
      PBComputedDescriptor named: 'viaother' expression: 'customer.number + 1' }.

PBModule subclass: #CmLabelModule.
CmLabelModule class >> moduleName ^ 'res_label'.
CmLabelModule class >> depends ^ #('res_model').
CmLabelModule class >> extensions ^ { CmLabelOrder }.
PBExtension subclass: #CmLabelOrder.
CmLabelOrder class >> extends ^ 'res.Order'.
CmLabelOrder class >> descriptors ^ { PBFieldDescriptor named: 'number' type: 'int' with: { 'label' -> 'Number' } }.
CmLabelOrder class >> olderHas ^ [:this :name | this inherited includes: name].

| composeOutcome decodedValues composedModels c json cases calls values decoded decode composedOf outcomeOf answerOf replay results check failures
  digestOf pinnedCalls pinnedSha t modules roots tmp space db snap view strict keyOrder rawKeyOrder orders orderFailures left
  testOf demo demoTest demoCalls demoDescribes rawOf fieldItem fieldTest fieldCall |
c := Check new.
json := (Import from: 'json') JSON.

"--- the vectors -----------------------------------------------------------------------------------------------"
pinnedCalls := 1270.
pinnedSha := '558aec2d63ae0f50f5010d114ce32e8627d26f9424c1ae0e118483fd920d89a1'.
c that: 'the compose vectors have the pinned digest'
  is: '../conformance/vectors-compose/cases.json' asFileReference binaryContents sha256 hex asLowercase
  equals: pinnedSha.
cases := json parse: '../conformance/vectors-compose/cases.json' asFileReference contents.
calls := cases at: 'calls'.
values := cases at: 'values'.
c that: 'the compose vectors hold the pinned number of calls' is: calls size equals: pinnedCalls.

"The value of a typed form (py_rc6_compose_vectors.py): @map a PBItemMap in rc6's order, @tup a PBTuple, @set a
 Set, @codec the codec's value, @pytype a value of the counterpart type (a DBObject a PBObject), @modules the
 Module items by name in rc6's order, @composed the model PBComposition composes from that call's modules; a list
 an Array."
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
              (form includesKey: '@modules') ifTrue: [
                | d |
                d := PBItemMap new.
                (form at: '@modules') do: [:pair |
                  d at: pair first put: (decode value: (values at: pair last + 1))].
                d]
              ifFalse: [
                (form includesKey: '@composed') ifTrue: [composedOf value: (form at: '@composed')]
                ifFalse: [
                  (form at: '@pytype' ifAbsent: [nil]) = 'DBObject' ifTrue: [PBObject new]
                  ifFalse: [PBUnexpectedError signal: 'catalog_model.st: an unknown typed form ' , form printString]]]]]]]]
    ifFalse: [
      (form isKindOf: Array) ifTrue: [form collect: [:v | decode value: v]] ifFalse: [form]]].
"An argument, decoded once: no call changes what it is given (a change would show in the later calls that read
 the same value). A composed model is composed once per call index."
decodedValues := Dictionary new.
decoded := [:index | decodedValues at: index ifAbsent: [decodedValues at: index put: (decode value: (values at: index + 1))]].
"The outcome of composing the Module items of a compose_modules argument: {#answer. model. the outcome of its
 canonical form, filled when first asked} or {#refusal. the error}, computed once per input. compose_modules
 reads its mapping only through sorted(modules) (compose.py:1050), so two arguments that pair the same names with
 the same items (each item a value index, its typed form in rc6's order) in another order are one input (rc6's
 tests compose permutations to show that order does not matter); every recorded call is still compared with its
 own recorded answer."
composedModels := Dictionary new.
composeOutcome := [:valueIndex |
  | key |
  key := (((values at: valueIndex + 1) at: '@modules') collect: [:pair | pair first , ' ' , pair last printString])
    asSortedCollection asArray printString.
  composedModels at: key ifAbsent: [
    composedModels at: key put: ([Array with: #answer with: (PBComposition composeModules: (decoded value: valueIndex)) with: nil]
      on: Error do: [:e | e return: (Array with: #refusal with: e)])]].
composedOf := [:index |
  | outcome |
  outcome := composeOutcome value: ((calls at: index + 1) at: 'args') first.
  outcome first = #refusal ifTrue: [PBUnexpectedError signal: 'catalog_model.st: a @composed model rc6 composed is refused: '
    , (outcome at: 2) messageText].
  outcome at: 2].

digestOf := [:bytes | Dictionary new at: 'sha256' put: bytes sha256 hex asLowercase; at: 'size' put: bytes size; yourself].
"nil when the answer anActual is the value anExpected as Python tells values apart, else the path where they
 differ: a map has the same keys in the same order (PBItemMap keysOf:), a tuple is a PBTuple, a list an Array or
 an OrderedCollection, a set a Set, an int an Integer, a str a String that is not a Symbol, a bool and None
 themselves; any other value (a canonical value of the codec) is of the same class and equal."
strict := nil.
strict := [:expected :actual :path |
  (expected isKindOf: Dictionary)
    ifTrue: [
      ((actual isKindOf: Dictionary) and: [(PBItemMap keysOf: expected) asArray = (PBItemMap keysOf: actual) asArray])
        ifFalse: [path , ': rc6 keys ' , (PBItemMap keysOf: expected) asArray printString , ', protoBaseST '
          , ((actual isKindOf: Dictionary) ifTrue: [(PBItemMap keysOf: actual) asArray printString] ifFalse: [actual printString])]
        ifTrue: [
          ((PBItemMap keysOf: expected) collect: [:k | strict value: (expected at: k) value: (actual at: k) value: path , '.' , k printString])
            detect: [:d | d notNil] ifNone: [nil]]]
    ifFalse: [
      ((expected isKindOf: PBTuple) or: [expected isKindOf: Array])
        ifTrue: [
          (((expected isKindOf: PBTuple) ifTrue: [actual isKindOf: PBTuple] ifFalse: [(actual isKindOf: Array) or: [actual isKindOf: OrderedCollection]])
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

"The key order of protoBaseST's answer at every depth: the list of (path -> keys) of each PBItemMap inside aValue,
 its keys as it holds them. A plain Dictionary has no order: it is listed as (path -> 'a plain Dictionary'), which
 no recorded order equals. A PBFrozenDict or a Set is a value of the codec, which rawKeyOrder does not walk either."
keyOrder := nil.
keyOrder := [:aValue :path :out |
  (aValue isKindOf: PBItemMap)
    ifTrue: [
      out add: path -> aValue keys.
      aValue keys do: [:k | keyOrder value: (aValue at: k) value: path , '.' , k printString value: out]]
    ifFalse: [
      (aValue isKindOf: Dictionary)
        ifTrue: [out add: path -> 'a plain Dictionary']
        ifFalse: [
          ((aValue isKindOf: Array) or: [(aValue isKindOf: OrderedCollection) or: [aValue isKindOf: PBTuple]]) ifTrue: [
            aValue asArray doWithIndex: [:each :i | keyOrder value: each value: path , '[' , (i - 1) printString , ']' value: out]]]].
  out].
"The key order rc6 recorded at every depth, read from the typed form aForm itself (py_rc6_compose_vectors.py), not
 through a decoded map: (path -> keys) of each @map, its keys the first items of its pairs in the recorded order; a
 @tup or a list is walked; a @set or a @codec value is not (keyOrder does not walk them either)."
rawKeyOrder := nil.
rawKeyOrder := [:aForm :path :out |
  (aForm isKindOf: Dictionary)
    ifTrue: [
      (aForm includesKey: '@map') ifTrue: [
        out add: path -> ((aForm at: '@map') collect: [:pair | pair first]) asArray.
        (aForm at: '@map') do: [:pair |
          rawKeyOrder value: pair last value: path , '.' , pair first printString value: out]].
      (aForm includesKey: '@tup') ifTrue: [
        (aForm at: '@tup') doWithIndex: [:each :i | rawKeyOrder value: each value: path , '[' , (i - 1) printString , ']' value: out]]]
    ifFalse: [
      (aForm isKindOf: Array) ifTrue: [
        aForm doWithIndex: [:each :i | rawKeyOrder value: each value: path , '[' , (i - 1) printString , ']' value: out]]].
  out].

"The answer protoBaseST gives to a call, as rc6's recorder writes it."
answerOf := [:call |
  | fn args |
  fn := call at: 'fn'.
  args := (call at: 'args') collect: [:i | decoded value: i].
  fn = 'compose_modules' ifTrue: [PBUnexpectedError signal: 'catalog_model.st: compose_modules is answered by outcomeOf']
  ifFalse: [fn = 'check_enforceable' ifTrue: [
      PBComposition checkEnforceable: args first
        names: (((values at: (call at: 'args') first + 1) at: '@map') collect: [:pair | pair first]).
      nil]
  ifFalse: [fn = 'check_model' ifTrue: [PBCatalogModel check: args first. nil]
  ifFalse: [fn = 'canonical_form' ifTrue: [digestOf value: (PBCatalogModel canonicalBytes: args first)]
  ifFalse: [fn = 'describe' ifTrue: [
      args size = 2
        ifTrue: [PBComposition describe: (args at: 2) in: args first]
        ifFalse: [PBComposition describe: (args at: 2) in: args first notes: (args at: 3) conflicts: (args at: 4)]]
  ifFalse: [fn = 'describe_enumeration' ifTrue: [PBComposition describeEnumeration: args last in: args first]
  ifFalse: [fn = 'linearization' ifTrue: [PBComposition linearizationOf: args last in: args first]
  ifFalse: [fn = 'subtypes' ifTrue: [PBComposition subtypesOf: args last in: args first]
  ifFalse: [fn = 'is_a' ifTrue: [PBComposition is: (args at: 2) a: (args at: 3) in: args first]
  ifFalse: [fn = 'index_paths' ifTrue: [PBComposition indexPathsOf: (args at: 3) of: (args at: 2) in: args first]
  ifFalse: [PBUnexpectedError signal: 'catalog_model.st: an unknown call ' , fn]]]]]]]]]]].

"nil when protoBaseST answers the call as rc6 did, else what differs."
outcomeOf := [:call |
  | got |
  got := (call at: 'fn') = 'compose_modules'
    ifTrue: [
      | composed |
      composed := composeOutcome value: (call at: 'args') first.
      composed first = #refusal
        ifTrue: [composed]
        ifFalse: [
          "The digest of the composed model's canonical form, computed once per input."
          (composed at: 3) isNil ifTrue: [
            composed at: 3 put: ([Array with: #answer
                with: (digestOf value: (PBCatalogModel canonicalBytes: (composed at: 2)))]
              on: Error do: [:e | e return: (Array with: #refusal with: e)])].
          composed at: 3]]
    ifFalse: [
      [Array with: #answer with: (answerOf value: call)] on: Error do: [:e | e return: (Array with: #refusal with: e)]].
  (call includesKey: 'refusal')
    ifTrue: [
      got first = #refusal
        ifTrue: [Rc6Refusal differenceOf: (got at: 2) from: (call at: 'refusal')]
        ifFalse: ['rc6 refuses ' , ((call at: 'refusal') at: 'class') , ': ' , ((call at: 'refusal') at: 'text')
          , '; protoBaseST answers ' , (got at: 2) printString]]
    ifFalse: [
      | expected |
      expected := (#('compose_modules' 'canonical_form') includes: (call at: 'fn'))
        ifTrue: [call at: 'answer']
        ifFalse: [decode value: (call at: 'answer')].
      got first = #refusal
        ifTrue: ['rc6 answers ' , expected printString , '; protoBaseST refuses ' , (got at: 2) class name , ': '
          , (got at: 2) messageText]
        ifFalse: [
          (#('compose_modules' 'canonical_form') includes: (call at: 'fn'))
            ifTrue: [(got at: 2) = expected ifTrue: [nil] ifFalse: ['rc6 answers ' , expected printString , '; protoBaseST ' , (got at: 2) printString]]
            ifFalse: [
              | difference |
              difference := strict value: expected value: (got at: 2) value: '$'.
              "Every describe answer: its key order, compared on its own (the count is printed)."
              ((call at: 'fn') = 'describe' and: [difference isNil]) ifTrue: [
                orders := orders + 1.
                (rawKeyOrder value: (call at: 'answer') value: '$' value: OrderedCollection new) asArray
                    = (keyOrder value: (got at: 2) value: '$' value: OrderedCollection new) asArray
                  ifFalse: [orderFailures := orderFailures + 1. difference := 'the key order differs']].
              difference]]]].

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
c that: 'every recorded call into the composition is answered as rc6 answered' is: failures equals: 0.
('describes compared with their key order: ' , orders printString , ' (' , orderFailures printString , ' differ)') displayNl.
c that: 'the describes are compared with their key order' is: (orders > 0 and: [orderFailures = 0]) equals: true.

"The calls the recorder left out, per reason (skipped in each test): none."
left := Dictionary new.
(cases at: 'tests') do: [:test |
  (test at: 'skipped') keysAndValuesDo: [:reason :n | left at: reason put: (left at: reason ifAbsent: [0]) + n]].
('calls left out of the recording: ' , left size printString , ' reasons ' , left printString) displayNl.
c that: 'every call a listed test makes is recorded (no reason leaves one out)' is: left size equals: 0.

check := [:aLabel :anId |
  | test |
  test := (cases at: 'tests') detect: [:each | (each at: 'id') = anId] ifNone: [nil].
  c that: aLabel
    is: (test isNil
      ifTrue: ['no recorded test ' , anId]
      ifFalse: [
        (test at: 'calls') isEmpty
          ifTrue: ['no call into the composition']
          ifFalse: [
            ((test at: 'calls') collect: [:i | results at: i]) detect: [:o | o notNil] ifNone: [
              (test at: 'outcome') = 'passed' ifTrue: [nil] ifFalse: [test at: 'outcome']]]])
    equals: nil].

check value: 'rc6 test_class_describe_reads_the_snapshots_composition' value: 'unit/test_semantic_catalog_store.py::test_class_describe_reads_the_snapshots_composition'.
check value: 'rc6 test_describe_shows_the_opt_in' value: 'unit/test_semantic_unknown.py::test_describe_shows_the_opt_in'.
check value: 'rc6 test_a_period_is_inherited_and_never_redefined' value: 'unit/test_semantic_valid_time.py::test_a_period_is_inherited_and_never_redefined'.
check value: 'rc6 test_a_lineage_binding_needs_a_target_with_identity_and_a_period' value: 'unit/test_semantic_lineage.py::test_a_lineage_binding_needs_a_target_with_identity_and_a_period'.
check value: 'rc6 test_describe_states_the_binding' value: 'unit/test_semantic_lineage.py::test_describe_states_the_binding'.
check value: 'rc6 test_describe_states_identity' value: 'unit/test_semantic_relationship_identity.py::test_describe_states_identity'.
check value: 'rc6 test_a_subtype_inherits_identity' value: 'unit/test_semantic_relationship_identity.py::test_a_subtype_inherits_identity'.
check value: 'rc6 test_a_subtype_agrees_with_its_supertype_on_identity' value: 'unit/test_semantic_relationship_identity.py::test_a_subtype_agrees_with_its_supertype_on_identity'.
check value: 'rc6 test_a_new_relationship_may_be_identified_on_a_database_without_it' value: 'unit/test_semantic_relationship_identity.py::test_a_new_relationship_may_be_identified_on_a_database_without_it'.
check value: 'rc6 test_a_relationship_invariant_through_a_role_into_another_entity_is_refused_at_composition' value: 'unit/test_semantic_relationship_rules.py::test_a_relationship_invariant_through_a_role_into_another_entity_is_refused_at_composition'.
check value: 'rc6 test_describe_shows_the_level_not_the_enforcement_markers' value: 'unit/test_semantic_relationship_rules.py::test_describe_shows_the_level_not_the_enforcement_markers'.
check value: 'rc6 test_a_module_cannot_change_enforced' value: 'unit/test_semantic_rules.py::test_a_module_cannot_change_enforced'.
check value: 'rc6 test_a_module_cannot_make_an_enforced_rule_operational' value: 'unit/test_semantic_rules.py::test_a_module_cannot_make_an_enforced_rule_operational'.
check value: 'rc6 test_a_later_module_changes_the_level_freely' value: 'unit/test_semantic_rules.py::test_a_later_module_changes_the_level_freely'.
check value: 'rc6 test_a_later_module_changes_the_examples_freely' value: 'unit/test_semantic_rules.py::test_a_later_module_changes_the_examples_freely'.
check value: 'rc6 test_a_warned_rule_over_another_entity_is_refused_at_composition' value: 'unit/test_semantic_rules.py::test_a_warned_rule_over_another_entity_is_refused_at_composition'.
check value: 'rc6 test_a_redefinition_that_omits_enforced_of_an_operational_rule_is_refused' value: 'unit/test_semantic_rules.py::test_a_redefinition_that_omits_enforced_of_an_operational_rule_is_refused'.
check value: 'rc6 test_an_enforced_invariant_over_another_entity_is_refused' value: 'unit/test_semantic_constraints.py::test_an_enforced_invariant_over_another_entity_is_refused'.
check value: 'rc6 test_the_four_cardinalities_stay_valid' value: 'unit/test_semantic_uml.py::test_the_four_cardinalities_stay_valid'.
check value: 'rc6 test_a_bound_is_stored_as_both_ends' value: 'unit/test_semantic_uml.py::test_a_bound_is_stored_as_both_ends'.
check value: 'rc6 test_an_enumeration_is_a_named_record_the_fields_name' value: 'unit/test_semantic_uml.py::test_an_enumeration_is_a_named_record_the_fields_name'.
check value: 'rc6 test_describe_enumeration' value: 'unit/test_semantic_uml.py::test_describe_enumeration'.
check value: 'rc6 test_an_unnamed_enum_is_written_as_before' value: 'unit/test_semantic_uml.py::test_an_unnamed_enum_is_written_as_before'.
check value: 'rc6 test_two_modules_declare_one_enumeration_alike' value: 'unit/test_semantic_uml.py::test_two_modules_declare_one_enumeration_alike'.
check value: 'rc6 test_an_enumeration_declared_with_other_values_is_refused' value: 'unit/test_semantic_uml.py::test_an_enumeration_declared_with_other_values_is_refused'.
check value: 'rc6 test_an_enumeration_named_like_a_type_is_refused' value: 'unit/test_semantic_uml.py::test_an_enumeration_named_like_a_type_is_refused'.
check value: 'rc6 test_a_value_meaning_states_what_an_enumeration_value_means' value: 'unit/test_semantic_uml.py::test_a_value_meaning_states_what_an_enumeration_value_means'.
check value: 'rc6 test_disjointness_is_symmetric_after_composition' value: 'unit/test_semantic_uml.py::test_disjointness_is_symmetric_after_composition'.
check value: 'rc6 test_a_type_under_two_disjoint_types_is_refused' value: 'unit/test_semantic_uml.py::test_a_type_under_two_disjoint_types_is_refused'.
check value: 'rc6 test_a_later_module_cannot_make_a_stored_type_abstract' value: 'unit/test_semantic_uml.py::test_a_later_module_cannot_make_a_stored_type_abstract'.
check value: 'rc6 test_a_later_module_cannot_close_a_stored_field' value: 'unit/test_semantic_uml.py::test_a_later_module_cannot_close_a_stored_field'.
check value: 'rc6 test_a_malformed_relationship_key_is_refused_by_the_composition' value: 'unit/test_semantic_uml.py::test_a_malformed_relationship_key_is_refused_by_the_composition'.
check value: 'rc6 test_a_relationship_key_composes' value: 'unit/test_semantic_uml.py::test_a_relationship_key_composes'.
check value: 'rc6 test_a_lifecycle_is_stored_with_the_field_and_described' value: 'unit/test_semantic_uml.py::test_a_lifecycle_is_stored_with_the_field_and_described'.
check value: 'rc6 test_describe_states_whether_each_value_list_is_enforced' value: 'unit/test_semantic_uml.py::test_describe_states_whether_each_value_list_is_enforced'.
check value: 'rc6 test_describe_states_per_field_whether_its_value_type_is_enforced' value: 'unit/test_semantic_value_types.py::test_describe_states_per_field_whether_its_value_type_is_enforced'.
check value: 'rc6 test_every_tutorial_module_installs_into_one_database' value: 'unit/test_semantic_tutorial_modules.py::test_every_tutorial_module_installs_into_one_database'.
check value: 'rc6 test_the_alternatives_of_one_element_do_not_compose' value: 'unit/test_semantic_tutorial_modules.py::test_the_alternatives_of_one_element_do_not_compose'.
check value: 'rc6 test_two_role_paths_connect_orders_and_persons' value: 'unit/test_semantic_erp_experiment.py::test_two_role_paths_connect_orders_and_persons'.
check value: 'rc6 test_the_erp_states_what_sales_and_the_state_codes_mean' value: 'unit/test_semantic_erp_experiment.py::test_the_erp_states_what_sales_and_the_state_codes_mean'.
check value: 'rc6 test_model_round_trips_through_atoms' value: 'unit/test_catalog_atoms.py::test_model_round_trips_through_atoms'.
check value: 'rc6 test_defaults_are_not_written' value: 'unit/test_catalog_atoms.py::test_defaults_are_not_written'.
check value: 'rc6 test_ext_is_kept_byte_for_byte' value: 'unit/test_catalog_atoms.py::test_ext_is_kept_byte_for_byte'.
check value: 'rc6 test_canonical_form_ignores_oids_and_placement' value: 'unit/test_catalog_atoms.py::test_canonical_form_ignores_oids_and_placement'.
check value: 'rc6 test_a_malformed_stored_catalog_is_corrupt' value: 'unit/test_catalog_atoms.py::test_a_malformed_stored_catalog_is_corrupt'.
check value: 'rc6 test_an_invalid_model_is_refused_naming_where' value: 'unit/test_catalog_atoms.py::test_an_invalid_model_is_refused_naming_where'.
check value: 'rc6 test_an_entity_contribution_holding_only_defaults_is_omitted' value: 'unit/test_catalog_atoms.py::test_an_entity_contribution_holding_only_defaults_is_omitted'.
check value: 'rc6 test_defaults_inside_an_entity_contribution_are_dropped_and_the_rest_kept' value: 'unit/test_catalog_atoms.py::test_defaults_inside_an_entity_contribution_are_dropped_and_the_rest_kept'.
check value: 'rc6 test_inherited_intents_and_constraints_carry_inherited_from' value: 'unit/test_catalog_atoms.py::test_inherited_intents_and_constraints_carry_inherited_from'.
check value: 'rc6 test_composition_from_contributions_reproduces_the_stored_records' value: 'unit/test_catalog_atoms.py::test_composition_from_contributions_reproduces_the_stored_records'.
check value: 'rc6 test_relationship_markers_are_checked' value: 'unit/test_catalog_atoms.py::test_relationship_markers_are_checked'.
check value: 'rc6 test_describe_reads_the_registry_of_the_snapshot' value: 'unit/test_semantic_classes.py::test_describe_reads_the_registry_of_the_snapshot'.
check value: 'rc6 test_delivery_redefines_the_number_label' value: 'unit/test_semantic_compose.py::test_delivery_redefines_the_number_label'.
check value: 'rc6 test_restated_structural_field_must_be_equal' value: 'unit/test_semantic_compose.py::test_restated_structural_field_must_be_equal'.
check value: 'rc6 test_cardinality_spellings_give_both_ends' value: 'unit/test_semantic_compose.py::test_cardinality_spellings_give_both_ends'.
check value: 'rc6 test_relation_to_agrees_with_the_role' value: 'unit/test_semantic_compose.py::test_relation_to_agrees_with_the_role'.
check value: 'rc6 test_index_by_through_a_role_is_catalogued_as_a_maintained_key' value: 'unit/test_semantic_compose.py::test_index_by_through_a_role_is_catalogued_as_a_maintained_key'.
check value: 'rc6 test_text_and_neutral_aggregates_are_catalogued_as_trees' value: 'unit/test_semantic_compose.py::test_text_and_neutral_aggregates_are_catalogued_as_trees'.
check value: 'rc6 test_subclass_composes_over_its_superclass' value: 'unit/test_semantic_compose.py::test_subclass_composes_over_its_superclass'.
check value: 'rc6 test_supertype_extension_reaches_the_subtype' value: 'unit/test_semantic_compose.py::test_supertype_extension_reaches_the_subtype'.
check value: 'rc6 test_subclass_redefines_presentation_and_wins_over_supertype_extensions' value: 'unit/test_semantic_compose.py::test_subclass_redefines_presentation_and_wins_over_supertype_extensions'.
check value: 'rc6 test_multiple_semantic_bases_follow_c3' value: 'unit/test_semantic_compose.py::test_multiple_semantic_bases_follow_c3'.
check value: 'rc6 test_subclass_changing_an_inherited_element_is_refused' value: 'unit/test_semantic_compose.py::test_subclass_changing_an_inherited_element_is_refused'.
check value: 'rc6 test_subtypes_and_is_a' value: 'unit/test_semantic_compose.py::test_subtypes_and_is_a'.
check value: 'rc6 test_composition_is_independent_of_install_order' value: 'unit/test_semantic_compose.py::test_composition_is_independent_of_install_order'.
check value: 'rc6 test_composition_is_independent_of_the_order_of_the_contributions' value: 'unit/test_semantic_compose.py::test_composition_is_independent_of_the_order_of_the_contributions'.
check value: 'rc6 test_provenance_follows_the_load_order_not_the_fold_order' value: 'unit/test_semantic_compose.py::test_provenance_follows_the_load_order_not_the_fold_order'.
check value: 'rc6 test_provenance_lists_the_definer_first' value: 'unit/test_semantic_compose.py::test_provenance_lists_the_definer_first'.
check value: 'rc6 test_on_delete_restrict_is_the_omitted_default' value: 'unit/test_semantic_compose.py::test_on_delete_restrict_is_the_omitted_default'.
check value: 'rc6 test_describe_returns_only_neutral_data' value: 'unit/test_semantic_compose.py::test_describe_returns_only_neutral_data'.
check value: 'rc6 test_the_composed_model_round_trips_through_the_records' value: 'unit/test_semantic_compose.py::test_the_composed_model_round_trips_through_the_records'.

"--- protoBaseST's own cases, recorded from rc6 (tests/interop/rc6_compose_cases.py; decision P3-12) ---"
check value: 'order: a redefinition is folded in the order it states its fields' value: 'interop/rc6_compose_cases.py::test_a_redefinition_is_folded_in_the_order_it_states_its_fields'.
check value: 'order: a redefinition names the first differing field in its own order' value: 'interop/rc6_compose_cases.py::test_a_redefinition_names_the_first_differing_field_in_its_own_order'.
check value: 'order: the model check names the first invalid entity in its order' value: 'interop/rc6_compose_cases.py::test_the_model_check_names_the_first_invalid_entity_in_its_order'.
check value: 'order: describe writes the keys in the order rc6 builds them' value: 'interop/rc6_compose_cases.py::test_describe_writes_the_keys_in_the_order_rc6_builds_them'.
check value: 'order: a restated field names the first field its descriptor states' value: 'interop/rc6_compose_cases.py::test_a_restated_field_names_the_first_field_its_descriptor_states'.
check value: 'order: the demo is described in the order rc6 builds it' value: 'interop/rc6_compose_cases.py::test_the_demo_is_described_in_the_order_rc6_builds_it'.

"--- the same cases through the Smalltalk declarations (fix round 2) -------------------------------------------
 The element builders (PBFieldDescriptor element and the others) write rc6's order, so a composition of declared
 modules folds and describes in it. The recorded test's calls and refusals are compared with what protoBaseST does
 from its own declarations of the same modules."
testOf := [:anId | (cases at: 'tests') detect: [:each | (each at: 'id') = anId]].
rawOf := [:aForm | (rawKeyOrder value: aForm value: '$' value: OrderedCollection new) asArray].

"The review's case: an int in kg restated as a str in g; rc6 names value_type, the first field Field.element states."
fieldTest := testOf value: 'interop/rc6_compose_cases.py::test_a_restated_field_names_the_first_field_its_descriptor_states'.
fieldCall := calls at: (fieldTest at: 'calls') first + 1.
fieldItem := [:name :type :unit :depends |
  | extension item |
  extension := PBItemMap new.
  extension at: 'module' put: name; at: 'extends' put: 't.T'.
  extension at: 'elements' put: { (PBFieldDescriptor named: 'x' type: type with: { 'unit' -> unit }) element }.
  item := PBItemMap new.
  item at: 'name' put: name; at: 'version' put: '1'.
  depends isEmpty ifFalse: [item at: 'depends' put: depends].
  item at: 'extensions' put: { extension }.
  item].
c that: 'declarations: the two modules of the restated field are the items rc6 builds, keys in order at every depth'
  is: ({ keyOrder value: (fieldItem value: 'rr_m1' value: 'int' value: 'kg' value: #()) value: '$' value: OrderedCollection new.
    keyOrder value: (fieldItem value: 'rr_m2' value: 'str' value: 'g' value: #('rr_m1')) value: '$' value: OrderedCollection new }
    collect: [:each | each asArray])
  equals: (((values at: (fieldCall at: 'args') first + 1) at: '@modules') collect: [:pair | rawOf value: (values at: pair last + 1)]).
c that: 'declarations: a field restated with another value type and unit names value_type, as rc6'
  is: (Rc6Refusal differenceDuring: [
      PBComposition composeModules: (PBItemMap new
        at: 'rr_m1' put: (fieldItem value: 'rr_m1' value: 'int' value: 'kg' value: #());
        at: 'rr_m2' put: (fieldItem value: 'rr_m2' value: 'str' value: 'g' value: #('rr_m1'));
        yourself)]
    from: (fieldTest at: 'raises') first)
  equals: nil.

"The demo (acme_sales and acme_delivery) composed from its Smalltalk declarations: its module items, its model and
 every describe are rc6's, each map's keys in rc6's order at every depth."
demoTest := testOf value: 'interop/rc6_compose_cases.py::test_the_demo_is_described_in_the_order_rc6_builds_it'.
demoCalls := (demoTest at: 'calls') collect: [:i | calls at: i + 1].
demo := PBRegistry build: #('base' 'acme_sales' 'acme_delivery') from: PBModuleDirectory image.
c that: 'declarations: the demo''s module items are rc6''s, keys in order at every depth'
  is: (#('base' 'acme_sales' 'acme_delivery') collect: [:name |
    (keyOrder value: (PBCatalogItems moduleItem: name in: demo) value: '$' value: OrderedCollection new) asArray])
  equals: ((((values at: ((demoCalls detect: [:each | (each at: 'fn') = 'compose_modules']) at: 'args') first + 1)
    at: '@modules') collect: [:pair | rawOf value: (values at: pair last + 1)]) asArray).
c that: 'declarations: the demo''s module items are rc6''s'
  is: (#('base' 'acme_sales' 'acme_delivery') collect: [:name | PBCatalogItems moduleItem: name in: demo])
  equals: ((((values at: ((demoCalls detect: [:each | (each at: 'fn') = 'compose_modules']) at: 'args') first + 1)
    at: '@modules') collect: [:pair | decode value: (values at: pair last + 1)]) asArray).
demo := PBComposition compose: demo.
c that: 'declarations: the demo composed from them has rc6''s canonical form'
  is: (digestOf value: (PBCatalogModel canonicalBytes: demo))
  equals: ((demoCalls detect: [:each | (each at: 'fn') = 'compose_modules']) at: 'answer').
demoDescribes := demoCalls select: [:each | (each at: 'fn') = 'describe'].
c that: 'declarations: the demo''s types, in rc6''s order'
  is: (demo at: 'entities') keys
  equals: (demoDescribes collect: [:each | values at: ((each at: 'args') at: 2) + 1]) asArray.
demoDescribes do: [:each |
  | typeName described |
  typeName := values at: ((each at: 'args') at: 2) + 1.
  described := PBComposition describe: typeName in: demo.
  c that: 'declarations: describe of ' , typeName , ' is rc6''s'
    is: (strict value: (decode value: (each at: 'answer')) value: described value: '$') equals: nil.
  c that: 'declarations: describe of ' , typeName , ' writes rc6''s keys in order at every depth'
    is: (keyOrder value: described value: '$' value: OrderedCollection new) asArray
    equals: (rawOf value: (each at: 'answer'))].

"--- the _super walk carry ---------------------------------------------------------------------------------------
 The snapshot is built from its root (PBSnapshot basicNew _setRoot:database:), as descriptor_resolution.st,
 object_view.st and the registry tests build theirs: protoBaseST has no public way yet to install modules into a
 database (writing a version's module list is a later phase's), and the walk reads only the root's module list.
 A Python-defined computed and one whose evaluation is not implemented here (PBNotSupportedError) are found, as
 rc6, which evaluates them, finds them."
t := [:items | PBTuple withAll: items].
modules := [:pairs | PBModuleList _unsavedWithState: (PBFrozenDict withAssociations: { 'modules' -> (t value: pairs) })].
roots := [:list | PBDictionary new setAt: '__currentModules' value: (modules value: list)].
tmp := FileSystem temp / ('pbst-catalog-model-' , Smalltalk pid printString).
tmp deleteAll.
tmp ensureCreateDirectory.
[space := PBObjectSpace storage: (PBFileStorage path: tmp pathString)
  modules: { PBBaseModule. CmModelModule. CmLabelModule }.
db := space newDatabase: 'db'.
snap := PBSnapshot basicNew
  _setRoot: (PBDatabaseRoot objects: (roots value: { t value: { 'base'. t value: #() }.
      t value: { 'res_model'. t value: #() }. t value: { 'res_label'. t value: #('res_model') } })
    mutables: PBDictionary new version: 1 committedAt: db history first committedAt origin: nil previous: nil)
  database: db.
view := snap view: (PBObject withAll: #() parents: { 'res.Order' }).
c that: 'reading loop1 is refused (its expression is a cycle)' signals: PBValidationError during: [view loop1].
c that: 'includes false when a descriptor fails during the super walk'
  is: { view olderHas: 'loop1'. view olderHas: 'number' } equals: { false. true }.
c that: 'includes true for a Python-defined computed (rc6 evaluates it and finds the name)'
  is: (view olderHas: 'py') equals: true.
c that: 'includes true for a computed whose evaluation is not implemented here'
  is: (view olderHas: 'viaother') equals: true]
  ensure: [space isNil ifFalse: [space close]. tmp deleteAll].

c report displayNl.
