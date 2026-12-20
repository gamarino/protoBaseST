"EXPECT: ok 91"
"The statements of a version against proto_db v2.0.0rc6 (plan phase 3, Task 9; proto_db/semantic/statements.py
 statement_items, check_supersessions, in_force, qualified_concepts, applicable, view, compose_statements,
 same_value; compose.py describe with notes and conflicts; session.py verified_queries).

 The statement vectors (../conformance/vectors-statements/cases.json, pinned below and in
 fetch_statement_vectors.sh; recorded by tests/interop/py_rc6_compose_vectors.py, its statements set) hold every
 call rc6's own tests made into those functions while they ran, the rc6 test functions the statements and
 semantic checklists assign to Task 9 (statement_tests.txt), with what rc6 answered. Each call is replayed here:
   statement_items       PBStatements itemsOf:, over the root the recording wrote record by record
   check_supersessions   PBStatements checkSupersessions:
   in_force, qualified_concepts
                         PBStatements inForce:, qualifiedConcepts:
   applicable            PBStatements applicable:qualifiers: (rc6's tuple of two lists)
   view                  PBStatements view:qualifiers:codeModel:
   compose_statements    PBStatements compose:into:qualifiers:
   same_value            PBStatements sameValue:with:
   describe              PBComposition describe:in:, or describe:in:notes:conflicts: when the call passes them
   verified_queries      PBStatements verifiedQueriesOf:in: (over the items the session read)
 A refusal must be rc6's through decision P3-5's mappings (_rc6refusal.st). An answer is compared strictly, as
 Python tells values apart (catalog_model.st's comparison; a FrozenDict, which rc6's recorder writes as the dict it
 is, may be a PBFrozenDict, and a FrozenList a PBFrozenList), and every map answered is checked for its key order
 at every depth (decision P3-12), the expected keys read from the recorded pairs themselves. Each rc6 test is one
 check, labelled 'rc6 <function>': it passes when it made at least one recorded call and every call it made is
 answered as rc6 answered. Three rc6 tests make no call into these functions; they are ported as their own checks
 below (the catalog without statements, alias 36, the malformed record), and so is the property of rc6's
 statement cache that does not depend on a cache (decision P3-13: no item is shared between calls). The cases
 'interop/rc6_statement_cases.py::...' are protoBaseST's own, recorded from rc6 the same way (labelled 'own: ...'):
 hidden labels in a view, every migration operation and every branch of tighten, the migration composer's
 refusals, and a conflict among statements of several subjects and kinds, over which applicable:subject:kind:
 is checked."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_rc6refusal'.

| c json cases calls values decode decodedValues decoded strict keyOrder rawKeyOrder recordClasses answerOf outcomeOf
  results failures orders orderFailures left check pinnedCalls pinnedSha testOf malformed items again root model
  found |
c := Check new.
json := (Import from: 'json') JSON.

"--- the vectors -----------------------------------------------------------------------------------------------"
pinnedCalls := 804.
pinnedSha := '111828aa98ade85dda9f09fb4546ff2e3de25fe8fbc1cee1335663f0768eaf1d'.
c that: 'the statement vectors have the pinned digest'
  is: '../conformance/vectors-statements/cases.json' asFileReference binaryContents sha256 hex asLowercase
  equals: pinnedSha.
cases := json parse: '../conformance/vectors-statements/cases.json' asFileReference contents.
calls := cases at: 'calls'.
values := cases at: 'values'.
c that: 'the statement vectors hold the pinned number of calls' is: calls size equals: pinnedCalls.

"The record classes by rc6's type name (a statement's root holds Statements, their values Extensions and
 Migrations, and these their elements)."
recordClasses := Dictionary new.
{ PBStatement. PBCatalogExtension. PBMigration. PBCatalogAttribute. PBCatalogRole. PBCatalogConstraint.
  PBCatalogIntent. PBCatalogExpression. PBCatalogEntity. PBCatalogRelationship. PBAttribution }
  do: [:each | recordClasses at: each typeName put: each].

"The value of a typed form: catalog_model.st's forms, and @dictionary a PBDictionary of its pairs in order,
 @record an in-memory record of that type holding the decoded fields (as the stored one holds them), @value the
 decoded value of that index."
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
                  (form includesKey: '@value') ifTrue: [decode value: (values at: (form at: '@value') + 1)]
                  ifFalse: [PBUnexpectedError signal: 'statements_read.st: an unknown typed form ' , form printString]]]]]]]]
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

"The answer protoBaseST gives to a call."
answerOf := [:call |
  | fn args |
  fn := call at: 'fn'.
  args := (call at: 'args') collect: [:i | decoded value: i].
  fn = 'statement_items' ifTrue: [PBStatements itemsOf: args first]
  ifFalse: [fn = 'check_supersessions' ifTrue: [PBStatements checkSupersessions: args first]
  ifFalse: [fn = 'in_force' ifTrue: [PBStatements inForce: args first]
  ifFalse: [fn = 'qualified_concepts' ifTrue: [PBStatements qualifiedConcepts: args first]
  ifFalse: [fn = 'applicable' ifTrue: [PBTuple withAll: (PBStatements applicable: args first qualifiers: args last)]
  ifFalse: [fn = 'view' ifTrue: [PBStatements view: args first qualifiers: (args at: 2) codeModel: args last]
  ifFalse: [fn = 'compose_statements' ifTrue: [PBStatements compose: (args at: 2) into: args first qualifiers: args last]
  ifFalse: [fn = 'same_value' ifTrue: [PBStatements sameValue: args first with: args last]
  ifFalse: [fn = 'describe' ifTrue: [
      args size = 2
        ifTrue: [PBComposition describe: (args at: 2) in: args first]
        ifFalse: [PBComposition describe: (args at: 2) in: args first notes: (args at: 3) conflicts: (args at: 4)]]
  ifFalse: [fn = 'verified_queries' ifTrue: [PBStatements verifiedQueriesOf: args last in: args first]
  ifFalse: [PBUnexpectedError signal: 'statements_read.st: an unknown call ' , fn]]]]]]]]]]].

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
          difference isNil ifTrue: [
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
c that: 'every recorded call into the statements is answered as rc6 answered' is: failures equals: 0.
('answers compared with their key order: ' , orders printString , ' (' , orderFailures printString , ' differ)') displayNl.
c that: 'every answer is compared with its key order' is: (orders > 0 and: [orderFailures = 0]) equals: true.

left := Dictionary new.
(cases at: 'tests') do: [:test |
  (test at: 'skipped') keysAndValuesDo: [:reason :n | left at: reason put: (left at: reason ifAbsent: [0]) + n]].
c that: 'every call a listed test makes is recorded (no reason leaves one out)' is: left size equals: 0.

check := [:aLabel :anId |
  | test |
  test := (cases at: 'tests') detect: [:each | (each at: 'id') = anId] ifNone: [nil].
  c that: aLabel
    is: (test isNil
      ifTrue: ['no recorded test ' , anId]
      ifFalse: [
        (test at: 'calls') isEmpty
          ifTrue: ['no call into the statements']
          ifFalse: [
            ((test at: 'calls') collect: [:i | results at: i]) detect: [:o | o notNil] ifNone: [
              (test at: 'outcome') = 'passed' ifTrue: [nil] ifFalse: [test at: 'outcome']]]])
    equals: nil].

check value: 'rc6 test_a_proposal_does_not_change_the_composition' value: 'unit/test_semantic_statements.py::test_a_proposal_does_not_change_the_composition'.
check value: 'rc6 test_an_accepted_definition_composes_into_meaning' value: 'unit/test_semantic_statements.py::test_an_accepted_definition_composes_into_meaning'.
check value: 'rc6 test_retraction_restores_the_previous_composition' value: 'unit/test_semantic_statements.py::test_retraction_restores_the_previous_composition'.
check value: 'rc6 test_statements_compose_in_commit_order_not_key_order' value: 'unit/test_semantic_statements.py::test_statements_compose_in_commit_order_not_key_order'.
check value: 'rc6 test_two_statements_in_one_commit_compose_by_sequence' value: 'unit/test_semantic_statements.py::test_two_statements_in_one_commit_compose_by_sequence'.
check value: 'rc6 test_an_accepted_statement_is_stored_with_its_commit_order' value: 'unit/test_semantic_statements.py::test_an_accepted_statement_is_stored_with_its_commit_order'.
check value: 'rc6 test_a_statements_root_of_another_type_is_corruption' value: 'unit/test_semantic_statements.py::test_a_statements_root_of_another_type_is_corruption'.
check value: 'rc6 test_replace_supersedes_an_accepted_statement_with_a_new_value' value: 'unit/test_semantic_statements.py::test_replace_supersedes_an_accepted_statement_with_a_new_value'.
check value: 'rc6 test_an_element_definition_composes_into_the_element' value: 'unit/test_semantic_statements.py::test_an_element_definition_composes_into_the_element'.
check value: 'rc6 test_compose_statements_sets_code_entities_only_when_they_differ' value: 'unit/test_semantic_statements.py::test_compose_statements_sets_code_entities_only_when_they_differ'.
check value: 'rc6 test_retracting_a_replacement_restores_the_statement_it_replaced' value: 'unit/test_semantic_statements.py::test_retracting_a_replacement_restores_the_statement_it_replaced'.
check value: 'rc6 test_retraction_restores_recursively_along_a_replacement_chain' value: 'unit/test_semantic_statements.py::test_retraction_restores_recursively_along_a_replacement_chain'.
check value: 'rc6 test_in_force_is_a_pure_function_of_the_set_whatever_its_order' value: 'unit/test_semantic_statements.py::test_in_force_is_a_pure_function_of_the_set_whatever_its_order'.
check value: 'rc6 test_a_parent_definition_never_overrides_a_subtype_code_redefinition' value: 'unit/test_semantic_statements.py::test_a_parent_definition_never_overrides_a_subtype_code_redefinition'.
check value: 'rc6 test_a_subtype_statement_wins_over_a_parent_statement_in_either_commit_order' value: 'unit/test_semantic_statements.py::test_a_subtype_statement_wins_over_a_parent_statement_in_either_commit_order'.
check value: 'rc6 test_a_statement_on_a_code_redefinition_wins_over_a_parent_statement_in_either_order' value: 'unit/test_semantic_statements.py::test_a_statement_on_a_code_redefinition_wins_over_a_parent_statement_in_either_order'.
check value: 'rc6 test_a_definition_on_a_subtype_does_not_reach_its_supertype' value: 'unit/test_semantic_statements.py::test_a_definition_on_a_subtype_does_not_reach_its_supertype'.
check value: 'rc6 test_a_stored_supersession_of_an_unknown_statement_is_corruption' value: 'unit/test_semantic_statements.py::test_a_stored_supersession_of_an_unknown_statement_is_corruption'.
check value: 'rc6 test_alt_labels_become_synonyms' value: 'unit/test_semantic_statement_kinds.py::test_alt_labels_become_synonyms'.
check value: 'rc6 test_a_qualified_definition_shows_only_with_its_qualifiers' value: 'unit/test_semantic_statement_kinds.py::test_a_qualified_definition_shows_only_with_its_qualifiers'.
check value: 'rc6 test_equal_specificity_disagreement_is_reported_never_resolved' value: 'unit/test_semantic_statement_kinds.py::test_equal_specificity_disagreement_is_reported_never_resolved'.
check value: 'rc6 test_a_value_meaning_is_a_note_of_the_value' value: 'unit/test_semantic_statement_kinds.py::test_a_value_meaning_is_a_note_of_the_value'.
check value: 'rc6 test_two_disagreeing_statements_of_one_scope_conflict_and_a_replacement_settles_it' value: 'unit/test_semantic_statement_kinds.py::test_two_disagreeing_statements_of_one_scope_conflict_and_a_replacement_settles_it'.
check value: 'rc6 test_two_disagreeing_unqualified_statements_conflict_in_the_stored_catalog' value: 'unit/test_semantic_statement_kinds.py::test_two_disagreeing_unqualified_statements_conflict_in_the_stored_catalog'.
check value: 'rc6 test_two_agreeing_statements_are_no_conflict' value: 'unit/test_semantic_statement_kinds.py::test_two_agreeing_statements_are_no_conflict'.
check value: 'rc6 test_the_more_specific_scope_composes_last' value: 'unit/test_semantic_statement_kinds.py::test_the_more_specific_scope_composes_last'.
check value: 'rc6 test_a_more_specific_statement_settles_a_conflict_below_it' value: 'unit/test_semantic_statement_kinds.py::test_a_more_specific_statement_settles_a_conflict_below_it'.
check value: 'rc6 test_the_conflict_names_both_statements' value: 'unit/test_semantic_statement_kinds.py::test_the_conflict_names_both_statements'.
check value: 'rc6 test_notes_hold_the_kinds_that_do_not_compose' value: 'unit/test_semantic_statement_kinds.py::test_notes_hold_the_kinds_that_do_not_compose'.
check value: 'rc6 test_a_pref_label_composes_into_the_label' value: 'unit/test_semantic_statement_kinds.py::test_a_pref_label_composes_into_the_label'.
check value: 'rc6 test_a_defined_concept_can_be_replaced' value: 'unit/test_semantic_statement_kinds.py::test_a_defined_concept_can_be_replaced'.
check value: 'rc6 test_a_verified_query_of_a_module_is_a_note_nobody_composes' value: 'unit/test_semantic_statement_kinds.py::test_a_verified_query_of_a_module_is_a_note_nobody_composes'.
check value: 'rc6 test_a_defined_concept_is_retracted_and_its_attribute_leaves' value: 'unit/test_semantic_statement_kinds.py::test_a_defined_concept_is_retracted_and_its_attribute_leaves'.
check value: 'rc6 test_equal_maps_in_another_key_order_are_the_same_value' value: 'unit/test_semantic_statement_kinds.py::test_equal_maps_in_another_key_order_are_the_same_value'.
check value: 'rc6 test_a_true_and_a_one_are_different_values' value: 'unit/test_semantic_statement_kinds.py::test_a_true_and_a_one_are_different_values'.
check value: 'rc6 test_a_type_without_notes_is_described_without_the_key' value: 'unit/test_semantic_statement_kinds.py::test_a_type_without_notes_is_described_without_the_key'.
check value: 'rc6 test_conflicting_defined_concepts_leave_the_attribute_absent' value: 'unit/test_semantic_statement_kinds.py::test_conflicting_defined_concepts_leave_the_attribute_absent'.
check value: 'rc6 test_a_parent_pref_label_does_not_overwrite_a_subtype_code_label' value: 'unit/test_semantic_statement_kinds.py::test_a_parent_pref_label_does_not_overwrite_a_subtype_code_label'.
check value: 'rc6 test_a_described_defined_concept_is_replaced_and_its_description_stays' value: 'unit/test_semantic_statement_kinds.py::test_a_described_defined_concept_is_replaced_and_its_description_stays'.
check value: 'rc6 test_a_described_defined_concept_is_replaced_twice_and_retracting_the_last_restores_the_first' value: 'unit/test_semantic_statement_kinds.py::test_a_described_defined_concept_is_replaced_twice_and_retracting_the_last_restores_the_first'.
check value: 'rc6 test_a_replaced_defined_concept_keeps_its_place_among_the_attributes' value: 'unit/test_semantic_statement_kinds.py::test_a_replaced_defined_concept_keeps_its_place_among_the_attributes'.
check value: 'rc6 test_a_definition_of_a_defined_concept_still_takes_qualifiers' value: 'unit/test_semantic_statement_kinds.py::test_a_definition_of_a_defined_concept_still_takes_qualifiers'.
check value: 'rc6 test_a_commit_that_writes_statements_is_read_through_its_new_root' value: 'unit/test_semantic_statement_cache.py::test_a_commit_that_writes_statements_is_read_through_its_new_root'.
check value: 'rc6 test_a_consumer_never_changes_a_cached_item' value: 'unit/test_semantic_statement_cache.py::test_a_consumer_never_changes_a_cached_item'.
check value: 'rc6 test_describe_states_every_rule_level_structural_included' value: 'unit/test_semantic_concept_audit.py::test_describe_states_every_rule_level_structural_included'.
check value: 'rc6 test_data_extensions_compose_before_other_statements' value: 'unit/test_semantic_data_modules.py::test_data_extensions_compose_before_other_statements'.
check value: 'rc6 test_an_expression_may_be_given_as_text' value: 'unit/test_semantic_data_modules.py::test_an_expression_may_be_given_as_text'.
check value: 'rc6 test_a_data_element_names_its_module_then_its_statements' value: 'unit/test_semantic_data_modules.py::test_a_data_element_names_its_module_then_its_statements'.
check value: 'rc6 test_a_data_extension_of_a_supertype_reaches_its_subtypes' value: 'unit/test_semantic_data_modules.py::test_a_data_extension_of_a_supertype_reaches_its_subtypes'.
check value: 'rc6 test_the_code_layer_excludes_data_extensions' value: 'unit/test_semantic_data_modules.py::test_the_code_layer_excludes_data_extensions'.
check value: 'rc6 test_a_later_data_extension_changes_only_descriptive_fields_of_an_earlier_one' value: 'unit/test_semantic_data_modules.py::test_a_later_data_extension_changes_only_descriptive_fields_of_an_earlier_one'.
check value: 'rc6 test_a_data_module_describes_a_code_element' value: 'unit/test_semantic_data_modules.py::test_a_data_module_describes_a_code_element'.
check value: 'rc6 test_code_installed_later_with_the_same_structure_keeps_the_data_meaning_by_layer_order' value: 'unit/test_semantic_data_modules.py::test_code_installed_later_with_the_same_structure_keeps_the_data_meaning_by_layer_order'.
check value: 'rc6 test_a_declared_type_composes_like_a_code_type' value: 'unit/test_semantic_data_types.py::test_a_declared_type_composes_like_a_code_type'.
check value: 'rc6 test_the_inverse_on_a_code_type_is_optional' value: 'unit/test_semantic_data_types.py::test_the_inverse_on_a_code_type_is_optional'.
check value: 'rc6 test_a_rule_level_statement_sets_the_level_and_its_retraction_restores_it' value: 'unit/test_semantic_rules.py::test_a_rule_level_statement_sets_the_level_and_its_retraction_restores_it'.
check value: 'rc6 test_exempted_reads_the_exceptions_in_force' value: 'unit/test_semantic_rules.py::test_exempted_reads_the_exceptions_in_force'.
check value: 'rc6 test_an_older_data_extension_reads_described_until_promoted' value: 'unit/test_semantic_value_types.py::test_an_older_data_extension_reads_described_until_promoted'.

"--- the rc6 tests that make no recorded call -----------------------------------------------------------------"
testOf := [:anId | (cases at: 'tests') detect: [:each | (each at: 'id') = anId]].

"test_a_catalog_without_statements_has_no_code_entities: a version without the root has no statements, and the
 composition of none over a code model sets no code_entities (the code model of the first recorded composition)."
model := decoded value: ((calls detect: [:each | (each at: 'fn') = 'compose_statements']) at: 'args') first.
c that: 'rc6 test_a_catalog_without_statements_has_no_code_entities'
  is: { PBStatements itemsOf: nil. (PBStatements compose: #() into: model) includesKey: 'code_entities' }
  equals: { #(). false }.

"test_statement_is_alias_36_of_the_feature_semantic_evolution: the registry's alias and the format feature."
c that: 'rc6 test_statement_is_alias_36_of_the_feature_semantic_evolution'
  is: { PBStatement typeName. PBTypeRegistry aliasOf: PBStatement typeName. PBFormat featureOfTypeAlias: 36 }
  equals: { 'proto_db.catalog.Statement'. 36. 'semantic_evolution' }.

"test_a_malformed_statement_record_is_refused: rc6 refuses the record when it is built. protoBaseST builds no
 Statement before phase 5 writes them; PBStatements checkStatement: makes the checks rc6's constructor makes, and
 each of the two refusals is compared whole with rc6's recorded one (decision P3-5): the statement check's
 'Invalid statement: status is ...', then the record's '<type> lacks the required fields [...]'."
malformed := (testOf value: 'unit/test_semantic_statements.py::test_a_malformed_statement_record_is_refused') at: 'raises'.
c that: 'rc6 test_a_malformed_statement_record_is_refused'
  is: { Rc6Refusal differenceDuring: [PBStatements checkStatement: (PBItemMap new
        at: 'id' put: 'stmt#' , (String new: 32 withAll: $0); at: 'kind' put: 'definition';
        at: 'subject' put: 'acme.sales.Customer'; at: 'status' put: 'maybe'; at: 'transaction' put: 1;
        at: 'sequence' put: 0; yourself)] from: malformed first.
      Rc6Refusal differenceDuring: [PBStatements checkStatement: (PBItemMap new
        at: 'id' put: 'stmt#' , (String new: 32 withAll: $0); at: 'kind' put: 'definition';
        at: 'subject' put: 'acme.sales.Customer'; at: 'status' put: 'proposed'; yourself)] from: (malformed at: 2).
      malformed size }
  equals: { nil. nil. 2 }.

"The constructor's checks in rc6's order (rc6_statement_cases.py, which makes no recorded call: its three refusals
 are recorded from pytest.raises): unknown fields first, sorted by code point, before the required fields, which
 come before the statement's own problems; each refusal compared whole (P3-5)."
malformed := (testOf value: 'interop/rc6_statement_cases.py::test_the_statement_constructor_refuses_unknown_fields_first') at: 'raises'.
c that: 'own: the statement constructor refuses unknown fields first'
  is: (({ { 'zeta' -> 1. 'colour' -> 'red' }. { 'ext_data' -> 1 }. #() } collect: [:extra |
      | fields |
      fields := PBItemMap new.
      fields at: 'id' put: 'stmt#' , (String new: 32 withAll: $0); at: 'kind' put: 'definition';
        at: 'subject' put: 'conformance.sales.Customer'; at: 'status' put: 'maybe'.
      extra do: [:assoc | fields at: assoc key put: assoc value].
      fields]) asArray withIndexCollect: [:fields :i |
        Rc6Refusal differenceDuring: [PBStatements checkStatement: fields] from: (malformed at: i)]) , { malformed size }
  equals: { nil. nil. nil. 3 }.

"--- the statement cache's properties that do not need a cache (decision P3-13) ------------------------------------
 rc6 keeps the decoded items of a statements root in a process-wide cache (D104) and hands each consumer copies;
 protoBaseST keeps no state between calls, so each read decodes the root again. What the cache's tests protect
 still holds: a consumer that changes an item changes no later reader's, and a new root is read as itself (the
 rc6 test of that name is replayed above)."
root := decoded value: ((calls detect: [:each | (each at: 'fn') = 'statement_items' and: [(values at: (each at: 'args') first + 1) notNil]]) at: 'args') first.
items := PBStatements itemsOf: root.
items first at: 'status' put: 'retracted'.
(items first at: 'value') isNil ifFalse: [items first removeKey: 'value'].
again := PBStatements itemsOf: root.
c that: 'no item is shared between two reads of one root: changing one changes no later reader''s'
  is: { (again first at: 'status') = 'retracted'. again first includesKey: 'value' }
  equals: { false. true }.
again := PBStatements itemsOf: (decoded value: ((calls detect: [:each | (each at: 'fn') = 'statement_items'
  and: [(values at: (each at: 'args') first + 1) notNil
  and: [(PBStatements inForce: (PBStatements itemsOf: (decoded value: (each at: 'args') first))) notEmpty]]]) at: 'args') first).
found := PBStatements inForce: again.
c that: 'in force answers copies: changing one changes no item it was given'
  is: { found notEmpty. found notEmpty and: [found first at: 'kind' put: 'changed'. (again anySatisfy: [:each | (each at: 'kind') = 'changed'])] }
  equals: { true. false }.

"--- applicable restricted to a subject and a kind (the brief's interface) ---------------------------------------
 Over the recorded case of protoBaseST's own with a conflict among statements of several subjects and kinds
 (rc6_statement_cases.py): for each conflict's subject and kind, the restricted answer is rc6's answer restricted
 to them, strictly smaller than the whole, and holds that conflict."
found := calls at: (((testOf value: 'interop/rc6_statement_cases.py::test_a_conflict_among_statements_of_several_subjects_and_kinds')
  at: 'calls') detect: [:i | ((calls at: i + 1) at: 'fn') = 'applicable']) + 1.
items := decoded value: (found at: 'args') first.
model := (decode value: (found at: 'answer')) asArray.
c that: 'the conflict case holds two conflicts over statements of several subjects and kinds'
  is: { model last size. (items collect: [:each | (each at: 'subject') , ' ' , (each at: 'kind')]) asSet size > 2 }
  equals: { 2. true }.
model last do: [:conflict |
  | restricted about expected |
  about := [:each | (each at: 'subject') = (conflict at: 'subject') and: [(each at: 'kind') = (conflict at: 'kind')]].
  restricted := PBStatements applicable: items subject: (conflict at: 'subject') kind: (conflict at: 'kind') qualifiers: nil.
  expected := { (model first select: about) asArray. (model last select: about) asArray }.
  c that: 'applicable:subject:kind:qualifiers: of ' , (conflict at: 'subject') , ' ' , (conflict at: 'kind')
      , ' is rc6''s answer restricted to them, strictly smaller, with that conflict'
    is: { strict value: expected first value: restricted first value: '$'.
      strict value: expected last value: restricted last value: '$'.
      restricted first size + restricted last size < (model first size + model last size).
      restricted last size }
    equals: { nil. nil. true. 1 }].

"--- protoBaseST's own cases, recorded from rc6 (tests/interop/rc6_statement_cases.py): hidden labels and the
 migration operations no rc6 statement test composes -------------------------------------------------------------"
check value: 'own: hidden labels are gathered once each per subject' value: 'interop/rc6_statement_cases.py::test_hidden_labels_are_gathered_once_each_per_subject'.
check value: 'own: a qualified hidden label shows only in its view' value: 'interop/rc6_statement_cases.py::test_a_qualified_hidden_label_shows_only_in_its_view'.
check value: 'own: a retracted hidden label is not shown' value: 'interop/rc6_statement_cases.py::test_a_retracted_hidden_label_is_not_shown'.
check value: 'own: a rename keeps the old name as an alias and renames the inverses' value: 'interop/rc6_statement_cases.py::test_a_rename_keeps_the_old_name_as_an_alias_and_renames_the_inverses'.
check value: 'own: a rename through an alias and to the same name' value: 'interop/rc6_statement_cases.py::test_a_rename_through_an_alias_and_to_the_same_name'.
check value: 'own: a change type sets the value type and the storage key' value: 'interop/rc6_statement_cases.py::test_a_change_type_sets_the_value_type_and_the_storage_key'.
check value: 'own: a relax takes the looser fields of its to' value: 'interop/rc6_statement_cases.py::test_a_relax_takes_the_looser_fields_of_its_to'.
check value: 'own: a retire of an element and of a type' value: 'interop/rc6_statement_cases.py::test_a_retire_of_an_element_and_of_a_type'.
check value: 'own: a promote note changes only the provenance' value: 'interop/rc6_statement_cases.py::test_a_promote_note_changes_only_the_provenance'.
check value: 'own: an attribute to role retires the attribute and adds the role to the subtypes' value: 'interop/rc6_statement_cases.py::test_an_attribute_to_role_retires_the_attribute_and_adds_the_role_to_the_subtypes'.
check value: 'own: a relation to relationship makes the end the relationships' value: 'interop/rc6_statement_cases.py::test_a_relation_to_relationship_makes_the_end_the_relationships'.
check value: 'own: a tighten of a bound narrows the end and its inverse' value: 'interop/rc6_statement_cases.py::test_a_tighten_of_a_bound_narrows_the_end_and_its_inverse'.
check value: 'own: a tighten of a value type and of a required field' value: 'interop/rc6_statement_cases.py::test_a_tighten_of_a_value_type_and_of_a_required_field'.
check value: 'own: a tighten of a rule makes it structural' value: 'interop/rc6_statement_cases.py::test_a_tighten_of_a_rule_makes_it_structural'.
check value: 'own: a tighten of an enumeration enforces it' value: 'interop/rc6_statement_cases.py::test_a_tighten_of_an_enumeration_enforces_it'.
check value: 'own: a tighten of an undeclared enumeration is refused' value: 'interop/rc6_statement_cases.py::test_a_tighten_of_an_undeclared_enumeration_is_refused'.
check value: 'own: a tighten of a type makes it abstract complete and its key enforced' value: 'interop/rc6_statement_cases.py::test_a_tighten_of_a_type_makes_it_abstract_complete_and_its_key_enforced'.
check value: 'own: the migration composer refuses what it cannot compose' value: 'interop/rc6_statement_cases.py::test_the_migration_composer_refuses_what_it_cannot_compose'.
check value: 'own: a conflict among statements of several subjects and kinds' value: 'interop/rc6_statement_cases.py::test_a_conflict_among_statements_of_several_subjects_and_kinds'.

c report displayNl.
