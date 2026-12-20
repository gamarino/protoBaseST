"EXPECT: rc6 expression text ok (237 cases)"
"The expression text vectors of phase 2 (plan Task 9b; proto_db v2.0.0rc6's answers, recorded from Python by
 tests/interop/py_rc6_expression_text_vectors.py, whose docstring states the case format, and vendored by
 tests/conformance/fetch_expression_text_vectors.sh with its pinned SHA-256): vectors-expression-text/cases.json
 is checked against cases.sha256 and the pinned digest first.

 Every case is run. A case with a text is parsed (PBExpressionText parse:): the tree it answers equals the
 recorded one (both as PBNotation descriptions: the parsed tree made canonical by PBCodec, then described), or
 the refusal has the recorded class and text, whole. A case without a text holds the tree the rc6 test passes
 to check_ast, built from its description (PBNotation build:). For every tree:
   - PBExpressionText check: (check_ast) and check:inQuery: true (check_ast(tree, in_query=True)) pass or
     refuse as recorded, class and text;
   - PBExpressionText dependencies: answers the recorded names (a Set of Strings; the vector lists them
     sorted), or nil is recorded where the check in a query refuses;
   - PBInvariant nameOf: answers the recorded name, byte for byte: 'invariant_' and the first 8 hex digits of
     the SHA-256 of the tree's canonical msgpack (PBCodec encode:).
 The error classes map as ProtoValidationError -> PBValidationError, ProtoNotSupportedError ->
 PBNotSupportedError. Each rc6 test function whose row of tests/unit/declarations_checklist.tsv is ported here
 has a check below that its cases passed."
Import from: 'protobase'.
Import from: '_vectors'.

| pinned bytes listed cases failures checked passed check errorName outcome refusalOf sourcePassed |
pinned := '810b8be76212bbcca5f8259efb51644da04dab8d2d26acd0cf92e918c38ee936'.
bytes := 'vectors-expression-text/cases.json' asFileReference binaryContents.
listed := 'vectors-expression-text/cases.sha256' asFileReference contents copyFrom: 1 to: 64.
(bytes sha256 hex asLowercase = listed and: [listed = pinned]) ifFalse: [
  Error signal: 'vectors-expression-text/cases.json does not match cases.sha256 and the pinned digest ' , pinned].
cases := Vectors json parse: 'vectors-expression-text/cases.json' asFileReference contents.

failures := OrderedCollection new.
checked := 0.
passed := Set new.
check := [:what :actual :expected |
  checked := checked + 1.
  actual = expected ifFalse: [
    failures add: what , ': ' , actual printString , ', the vector says ' , expected printString]].

errorName := [:e |
  (e isKindOf: PBValidationError) ifTrue: ['ProtoValidationError'] ifFalse: [
  (e isKindOf: PBNotSupportedError) ifTrue: ['ProtoNotSupportedError'] ifFalse: [e class name]]].

"The outcome of aBlock: {#ok. its value} or {#error. a Dictionary class -> name, text -> message}."
outcome := [:aBlock |
  [{ #ok. aBlock value }] on: PBDBError do: [:e |
    | d |
    d := Dictionary new.
    d at: 'class' put: (errorName value: e); at: 'text' put: e messageText.
    { #error. d }]].

refusalOf := [:aBlock |
  | o |
  o := outcome value: aBlock.
  o first = #ok ifTrue: [nil] ifFalse: [o last]].

cases do: [:case |
  | id before tree parsed |
  id := case at: 'id'.
  before := failures size.
  (case at: 'text') isNil
    ifTrue: [tree := PBNotation build: (case at: 'tree')]
    ifFalse: [
      parsed := outcome value: [PBExpressionText parse: (case at: 'text')].
      (case includesKey: 'error')
        ifTrue: [
          check value: id , ' refusal' value: (parsed first = #error ifTrue: [parsed last] ifFalse: ['no refusal'])
            value: (case at: 'error').
          tree := nil]
        ifFalse: [
          parsed first = #error
            ifTrue: [failures add: id , ': refused, ' , (parsed last at: 'text') printString. tree := nil]
            ifFalse: [
              tree := parsed last.
              check value: id , ' tree' value: (PBNotation describe: (PBCodec canonical: tree)) value: (case at: 'tree')]]].
  tree isNil ifFalse: [
    | deps |
    check value: id , ' check'
      value: (refusalOf value: [PBExpressionText check: tree])
      value: (case at: 'check').
    check value: id , ' check in a query'
      value: (refusalOf value: [PBExpressionText check: tree inQuery: true])
      value: (case at: 'check_in_query').
    deps := outcome value: [PBExpressionText dependencies: tree].
    check value: id , ' dependencies'
      value: (deps first = #ok ifTrue: [(deps last asArray sort: [:a :b | a <= b]) asArray] ifFalse: [nil])
      value: ((case at: 'dependencies') ifNotNil: [:d | d asArray]).
    (deps first = #ok and: [(deps last allSatisfy: [:each | each isString and: [each isSymbol not]]) not]) ifTrue: [
      failures add: id , ': dependencies answers a non-String name'].
    check value: id , ' invariant name' value: (PBInvariant nameOf: tree) value: (case at: 'invariant_name')].
  failures size = before ifTrue: [passed add: id]].

sourcePassed := [:aSource |
  | of |
  of := cases select: [:c | (c at: 'source') = aSource].
  of notEmpty and: [of allSatisfy: [:c | passed includes: (c at: 'id')]]].

check value: 'vector test_parse_the_briefs_texts' value: (sourcePassed value: 'tests/unit/test_semantic_expressions.py::test_parse_the_briefs_texts') value: true.
check value: 'vector test_parse_refuses_in_and_calls' value: (sourcePassed value: 'tests/unit/test_semantic_expressions.py::test_parse_refuses_in_and_calls') value: true.
check value: 'vector test_parse_takes_ascii_digits_only' value: (sourcePassed value: 'tests/unit/test_semantic_expressions.py::test_parse_takes_ascii_digits_only') value: true.
check value: 'vector test_parse_divides_with_the_precedence_of_times' value: (sourcePassed value: 'tests/unit/test_semantic_expressions.py::test_parse_divides_with_the_precedence_of_times') value: true.
check value: 'vector test_parse_depth_limit (parse and check; the evaluation of the sum of 128 terms is phase 3)' value: (sourcePassed value: 'tests/unit/test_semantic_expressions.py::test_parse_depth_limit') value: true.
check value: 'vector test_root_and_cell_only_in_queries' value: (sourcePassed value: 'tests/unit/test_semantic_expressions.py::test_root_and_cell_only_in_queries') value: true.
check value: 'vector test_dependencies_of_sum_over_a_role' value: (sourcePassed value: 'tests/unit/test_semantic_expressions.py::test_dependencies_of_sum_over_a_role') value: true.
check value: 'vector test_sum_of_terms_depth_limit' value: (sourcePassed value: 'tests/unit/test_semantic_expressions.py::test_sum_of_terms_depth_limit') value: true.
check value: 'vector test_min_max_avg_arity_and_dependencies' value: (sourcePassed value: 'tests/unit/test_semantic_expressions.py::test_min_max_avg_arity_and_dependencies') value: true.
check value: 'vector test_is_unknown_and_has_no_value_take_one_operand_and_read_its_names' value: (sourcePassed value: 'tests/unit/test_semantic_expressions.py::test_is_unknown_and_has_no_value_take_one_operand_and_read_its_names') value: true.
check value: 'the corpus texts' value: ((cases select: [:c | ((c at: 'source') includesSubstring: '::') not and: [((c at: 'source') beginsWith: 'protobasest:') not]])
  allSatisfy: [:c | passed includes: (c at: 'id')]) value: true.
check value: 'the corpus texts recorded' value: (cases count: [:c | ((c at: 'source') includesSubstring: '::') not and: [((c at: 'source') beginsWith: 'protobasest:') not]]) value: 18.
check value: 'protoBaseST''s negation cases' value: (sourcePassed value: 'protobasest:negation') value: true.
check value: 'protoBaseST''s Unicode cases' value: (sourcePassed value: 'protobasest:unicode') value: true.
check value: 'protoBaseST''s token cases' value: (sourcePassed value: 'protobasest:tokens') value: true.
"Every case passed, whatever its source."
check value: 'every case passed' value: passed size value: cases size.

failures do: [:each | ('FAIL ' , each) displayNl].
failures isEmpty
  ifTrue: [('rc6 expression text ok (' , passed size printString , ' cases)') displayNl]
  ifFalse: [('FAILED ' , failures size printString , ' check(s) of ' , checked printString) displayNl. Smalltalk exit: 1].
