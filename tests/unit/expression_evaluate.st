"EXPECT: expression evaluate ok 251"
"PBExpressionEvaluator and PBKinds (evaluate.st; plan phase 3, Task 7): the rc6 test functions of
 tests/unit/test_semantic_expressions.py and tests/unit/test_semantic_unknown.py (proto_db v2.0.0rc6) that
 evaluate, one check label per function ('rc6 <function>'), each the row ported here in
 tests/unit/declarations_checklist.tsv or tests/unit/semantic_checklist.tsv. Every expected value is rc6's: the
 assertions of those functions, as they are written at the tag. A result is compared with its kind (the JSON text
 of its PBNotation description), so an Integer never equals a Decimal and a Decimal is compared by its text.

 The rc6 test reader _Cells (a Reader whose cell and root read one dictionary, and whose default reads a table
 keyed by record and name) is TestCells below: a PBExpressionReader whose root: reads its cells, with the
 defaults given as the fallback block. Then the checks of this port: the Decimal range of an operand (P3-10),
 PBKinds, and what a refusal names (describeOperand:, read from rc6)."
Import from: 'protobase'.
Import from: '_check'.

PBExpressionReader subclass: #TestCells.
TestCells >> root: aName
  ^ self cell: aName.

| c dec show ev evOn evWith element const attr cellsReader domain lines nested mixed |
c := Check new.
dec := [:aString | Decimal fromString: aString].
show := [:aValue | PBNotation jsonText: (PBNotation describeObject: aValue)].
const := [:v | { 'const'. v }].
attr := [:names | { 'attr' } , names].
element := PBObject withAll: { 'i' -> 7. 'j' -> 2. 'd' -> (dec value: '1.50'). 's' -> 'open'. 'flag' -> true.
  'nil' -> nil. 'f' -> 1.5. 'b' -> false }.
ev := [:tree | PBExpressionEvaluator evaluate: tree element: element].
evOn := [:tree :anElement | PBExpressionEvaluator evaluate: tree element: anElement].
evWith := [:tree :anElement :aReader | PBExpressionEvaluator evaluate: tree element: anElement reader: aReader].
cellsReader := [:aDictionary | TestCells cells: aDictionary defaults: nil element: nil fallback: nil].
lines := [:records | PBList new extend: records].

"--- test_each_operator: the operator table on ELEMENT, without a reader --------------------------------"
{
  { const value: 5. 5 }.
  { attr value: #('s'). 'open' }.
  { attr value: #('nope'). PBMissing default }.
  { { '+'. attr value: #('i'). attr value: #('j') }. 9 }.
  { { '-'. attr value: #('j'). attr value: #('i') }. -5 }.
  { { '*'. attr value: #('i'). attr value: #('j') }. 14 }.
  { { '=='. attr value: #('s'). const value: 'open' }. true }.
  { { '!='. attr value: #('s'). const value: 'open' }. false }.
  { { '<'. attr value: #('j'). attr value: #('i') }. true }.
  { { '<='. attr value: #('i'). const value: 7 }. true }.
  { { '>'. attr value: #('j'). attr value: #('i') }. false }.
  { { '>='. attr value: #('d'). const value: (dec value: '1.5') }. true }.
  { { 'and'. attr value: #('flag'). { '<'. attr value: #('j'). attr value: #('i') } }. true }.
  { { 'or'. attr value: #('b'). { '=='. attr value: #('i'). const value: 8 } }. false }.
  { { 'not'. attr value: #('b') }. true }.
  { { '=='. attr value: #('nil'). const value: nil }. true }
} do: [:case |
  PBExpressionText check: case first.
  c that: 'rc6 test_each_operator' is: (show value: (ev value: case first)) equals: (show value: case last)].

"--- test_int_and_decimal_arithmetic_is_exact ---------------------------------------------------------"
[| big |
  big := dec value: '12345678901234567890.123456789012345678901'.
  c that: 'rc6 test_int_and_decimal_arithmetic_is_exact'
    is: (show value: (ev value: { '+'. const value: big. const value: 1 }))
    equals: (show value: (dec value: '12345678901234567891.123456789012345678901')).
  c that: 'rc6 test_int_and_decimal_arithmetic_is_exact'
    is: (show value: (ev value: { '*'. const value: (dec value: '0.1'). const value: 3 }))
    equals: (show value: (dec value: '0.3')).
  "the product of the vector decimal-arithmetic-is-exact (rc6 manifest), rc6's _exact_product of big by big"
  c that: 'rc6 test_int_and_decimal_arithmetic_is_exact'
    is: (ev value: { '*'. const value: big. const value: big }) printString
    equals: '152415787532388367504953515625666819450.078036934056089014530437433565526596567801'.
  c that: 'rc6 test_int_and_decimal_arithmetic_is_exact'
    is: (show value: (ev value: { '*'. const value: (10 raisedTo: 30). const value: (10 raisedTo: 30) }))
    equals: (show value: (10 raisedTo: 60)).
  c that: 'rc6 test_int_and_decimal_arithmetic_is_exact'
    isTrue: ((ev value: { '-'. const value: (dec value: '2'). const value: (dec value: '2') }) isKindOf: Decimal)] value.

"--- test_missing_propagates_and_comparisons_are_false ------------------------------------------------"
#('+' '-' '*') do: [:op |
  c that: 'rc6 test_missing_propagates_and_comparisons_are_false'
    isTrue: (ev value: { op. attr value: #('nope'). const value: 1 }) == PBMissing default.
  c that: 'rc6 test_missing_propagates_and_comparisons_are_false'
    isTrue: (ev value: { op. const value: (dec value: '1'). attr value: #('nope') }) == PBMissing default].
#('==' '!=' '<' '<=' '>' '>=') do: [:op |
  c that: 'rc6 test_missing_propagates_and_comparisons_are_false'
    isTrue: (ev value: { op. attr value: #('nope'). const value: 1 }) == false.
  c that: 'rc6 test_missing_propagates_and_comparisons_are_false'
    isTrue: (ev value: { op. const value: 1. attr value: #('nope') }) == false.
  c that: 'rc6 test_missing_propagates_and_comparisons_are_false'
    isTrue: (ev value: { op. attr value: #('nope'). attr value: #('nope') }) == false].
c that: 'rc6 test_missing_propagates_and_comparisons_are_false' isTrue: (ev value: { 'not'. attr value: #('nope') }) == true.
c that: 'rc6 test_missing_propagates_and_comparisons_are_false'
  isTrue: (ev value: { 'and'. attr value: #('nope'). const value: true }) == false.
c that: 'rc6 test_missing_propagates_and_comparisons_are_false'
  isTrue: (ev value: { 'or'. attr value: #('nope'). const value: true }) == true.
c that: 'rc6 test_missing_propagates_and_comparisons_are_false' signals: PBValidationError containing: '''and'''
  during: [ev value: { 'and'. const value: true. attr value: #('i') }].
c that: 'rc6 test_missing_propagates_and_comparisons_are_false' signals: PBValidationError containing: '''not'''
  during: [ev value: { 'not'. attr value: #('s') }].
c that: 'rc6 test_missing_propagates_and_comparisons_are_false'
  isTrue: (ev value: { 'and'. attr value: #('b'). attr value: #('i') }) == false.
c that: 'rc6 test_missing_propagates_and_comparisons_are_false'
  isTrue: (ev value: { 'or'. attr value: #('flag'). attr value: #('i') }) == true.

"--- test_float_is_refused_and_unknown_division_like_operators_are_invalid (the evaluation) ------------"
{
  { '+'. attr value: #('f'). const value: 1 }. { '*'. const value: 2. const value: 0.5 }.
  { '-'. attr value: #('d'). attr value: #('f') }. { '+'. attr value: #('flag'). const value: 1 }.
  { '+'. attr value: #('s'). const value: 'x' }. { '+'. attr value: #('nil'). const value: 1 }
} do: [:tree |
  c that: 'rc6 test_float_is_refused_and_unknown_division_like_operators_are_invalid' signals: PBValidationError
    containing: 'Operator ''' , tree first , '''' during: [ev value: tree]].
#('//' '%') do: [:op |
  c that: 'rc6 test_float_is_refused_and_unknown_division_like_operators_are_invalid' signals: PBValidationError
    containing: '''' , op , '''' during: [ev value: { op. attr value: #('i'). const value: 2 }]].

"--- test_reserved_operators_are_not_supported_and_unknown_ones_invalid (the evaluation) ---------------"
#('exists' 'all' 'reach') do: [:op |
  c that: 'rc6 test_reserved_operators_are_not_supported_and_unknown_ones_invalid' signals: PBNotSupportedError
    containing: '''' , op , '''' during: [ev value: { op. attr value: #('x') }]].

"--- the domain of _domain(): two products, two orders, a customer whose orders are a Set of handles ------"
domain := [
  | products cells handle linesA linesB orders customer |
  products := Dictionary new.
  #(#('p1' '2.50') #('p2' '4')) do: [:pair |
    products at: pair first put: (PBObject withAll: { 'sku' -> pair first. 'price' -> (dec value: pair last) })].
  cells := Dictionary new.
  products keysAndValuesDo: [:name :product | cells at: 'acme.Product#' , name put: product].
  handle := [:name | PBMutableObject name: 'acme.Product#' , name].
  linesA := lines value: { PBObject withAll: { 'quantity' -> 2. 'product' -> (handle value: 'p1') }.
    PBObject withAll: { 'quantity' -> 1. 'product' -> (handle value: 'p2') } }.
  linesB := lines value: { PBObject withAll: { 'quantity' -> 3. 'product' -> (handle value: 'p1') }.
    PBObject withAll: { 'product' -> (handle value: 'p2') } }.
  orders := { PBObject withAll: { 'state' -> 'open'. 'lines' -> linesA }.
    PBObject withAll: { 'state' -> 'cancelled'. 'lines' -> linesB } }.
  cells at: 'acme.Order#a' put: orders first.
  cells at: 'acme.Order#b' put: orders last.
  customer := PBObject withAll: { 'name' -> 'ACME'.
    'orders' -> ((PBSet new add: (PBMutableObject name: 'acme.Order#a')) add: (PBMutableObject name: 'acme.Order#b')) }.
  { customer. orders. products. cellsReader value: cells }].

"--- test_via_two_hops_through_identity_handles --------------------------------------------------------"
[| d customer orders reader reached quantities |
  d := domain value.
  customer := d at: 1. orders := d at: 2. reader := d at: 4.
  reached := evWith value: { 'via'. { 'self' }. 'orders'. 'lines' } value: customer value: reader.
  c that: 'rc6 test_via_two_hops_through_identity_handles' isTrue: ((reached isKindOf: PBTuple) and: [reached size = 4]).
  quantities := (reached asArray collect: [:line | (line at: 'quantity') ifNil: [0]]) asSortedCollection asArray.
  c that: 'rc6 test_via_two_hops_through_identity_handles' is: quantities equals: #(0 1 2 3).
  reached := evWith value: { 'via'. { 'self' }. 'orders'. 'lines'. 'product' } value: customer value: reader.
  c that: 'rc6 test_via_two_hops_through_identity_handles'
    is: ((reached asArray collect: [:p | p at: 'sku']) asSortedCollection asArray) equals: #('p1' 'p2').
  c that: 'rc6 test_via_two_hops_through_identity_handles'
    is: (show value: (evWith value: (attr value: #('product' 'price')) value: (((orders first) at: 'lines') getAt: 0)
      value: reader))
    equals: (show value: (dec value: '2.50')).
  c that: 'rc6 test_via_two_hops_through_identity_handles' signals: PBUserError containing: 'reader'
    during: [evOn value: { 'via'. { 'self' }. 'orders'. 'lines' } value: customer].
  c that: 'rc6 test_via_two_hops_through_identity_handles' signals: PBUserError containing: 'reader'
    during: [evOn value: (attr value: #('product' 'price')) value: (((orders first) at: 'lines') getAt: 0)]] value.

"--- test_sum_and_count_with_where ----------------------------------------------------------------------"
[| d customer orders reader amount openLines where total |
  d := domain value.
  customer := d at: 1. orders := d at: 2. reader := d at: 4.
  c that: 'rc6 test_sum_and_count_with_where' is: (show value: (evOn value: { 'sum'. 'lines'. attr value: #('quantity') } value: orders first))
    equals: (show value: 3).
  c that: 'rc6 test_sum_and_count_with_where' is: (show value: (evOn value: { 'sum'. 'lines'. attr value: #('quantity') } value: orders last))
    equals: (show value: 3).
  c that: 'rc6 test_sum_and_count_with_where' is: (show value: (evOn value: { 'count'. 'lines' } value: orders last))
    equals: (show value: 2).
  c that: 'rc6 test_sum_and_count_with_where' is: (show value: (evOn value: { 'sum'. 'nothing'. attr value: #('quantity') } value: orders first))
    equals: (show value: 0).
  c that: 'rc6 test_sum_and_count_with_where' isTrue: (evOn value: { 'count'. 'nothing' } value: orders first) isInteger.
  amount := { '*'. attr value: #('quantity'). attr value: #('product' 'price') }.
  total := evWith value: { 'sum'. 'lines'. amount } value: orders first value: reader.
  c that: 'rc6 test_sum_and_count_with_where' isTrue: ((total isKindOf: Decimal) and: [(PBKeys orderKey: total) = (PBKeys orderKey: (dec value: '9.00'))]).
  openLines := { 'via'. { 'self' }. 'orders'. 'lines' }.
  where := { '=='. attr value: #('quantity'). const value: 3 }.
  c that: 'rc6 test_sum_and_count_with_where'
    is: (show value: (evWith value: { 'sum'. openLines. attr value: #('quantity'). where } value: customer value: reader))
    equals: (show value: 3).
  c that: 'rc6 test_sum_and_count_with_where'
    is: (show value: (evWith value: { 'count'. openLines. { '!='. attr value: #('quantity'). const value: 3 } }
      value: customer value: reader))
    equals: (show value: 2).
  c that: 'rc6 test_sum_and_count_with_where' signals: PBValidationError containing: 'where'
    during: [evOn value: { 'count'. 'lines'. attr value: #('quantity') } value: orders first]] value.

"--- test_absent_value_reads_the_catalogued_default_never_none -----------------------------------------"
[| record reader |
  record := PBObject withAll: { 'i' -> 1 }.
  reader := TestCells cells: Dictionary new defaults: nil element: nil
    fallback: [:aRecord :aName |
      (aRecord == record and: [aName = 'credit_limit']) ifTrue: [dec value: '100'] ifFalse: [PBMissing default]].
  c that: 'rc6 test_absent_value_reads_the_catalogued_default_never_none'
    is: (show value: (evWith value: (attr value: #('credit_limit')) value: record value: reader)) equals: (show value: (dec value: '100')).
  c that: 'rc6 test_absent_value_reads_the_catalogued_default_never_none'
    isTrue: (evOn value: (attr value: #('credit_limit')) value: record) == PBMissing default.
  c that: 'rc6 test_absent_value_reads_the_catalogued_default_never_none'
    is: (show value: (evWith value: (attr value: #('i')) value: record value: reader)) equals: (show value: 1).
  c that: 'rc6 test_absent_value_reads_the_catalogued_default_never_none'
    isTrue: (evWith value: (attr value: #('other')) value: record value: reader) == PBMissing default] value.

"--- test_wrong_kind_raises_before_missing_propagates ----------------------------------------------------"
{ { '+'. attr value: #('nope'). const value: 'x' }. { '*'. const value: 1.5. attr value: #('nope') }.
  { '-'. attr value: #('nope'). attr value: #('flag') } } do: [:tree |
  c that: 'rc6 test_wrong_kind_raises_before_missing_propagates' signals: PBValidationError during: [ev value: tree]].

"--- test_non_finite_decimals_are_refused_in_arithmetic ------------------------------------------------"
#('NaN' 'Infinity' '-Infinity') do: [:text |
  c that: 'rc6 test_non_finite_decimals_are_refused_in_arithmetic' signals: PBValidationError containing: 'finite'
    during: [ev value: { '+'. const value: (dec value: text). const value: 1 }]].

"--- test_via_identity_order_and_absent_cells ------------------------------------------------------------"
[| record other h1 h2 gone reader items v1 v2 bound |
  record := PBObject withAll: { 'n' -> 1 }.
  other := PBObject withAll: { 'n' -> 2 }.
  h1 := PBMutableObject name: 'acme.P#1'. h2 := PBMutableObject name: 'acme.P#2'. gone := PBMutableObject name: 'acme.P#gone'.
  reader := cellsReader value: (Dictionary new at: 'acme.P#1' put: record; at: 'acme.P#2' put: other; yourself).
  items := PBObject withAll: { 'items' -> (lines value: { other. h1. gone. other. h1. h2 }) }.
  c that: 'rc6 test_via_identity_order_and_absent_cells'
    is: ((evWith value: { 'via'. { 'self' }. 'items' } value: items value: reader) asArray collect: [:m | m at: 'n'])
    equals: #(2 1 2).
  v1 := PBObject withAll: { 'n' -> 10 }. v2 := PBObject withAll: { 'n' -> 11 }.
  bound := PBObject withAll: { 'items' -> (lines value: {
    PBFrozenDict withAssociations: { 'entity' -> h1. 'version' -> v1 }.
    PBFrozenDict withAssociations: { 'entity' -> h1. 'version' -> v1 }.
    PBFrozenDict withAssociations: { 'entity' -> h1. 'version' -> v2 } }) }.
  c that: 'rc6 test_via_identity_order_and_absent_cells'
    is: ((evWith value: { 'via'. { 'self' }. 'items' } value: bound value: reader) asArray collect: [:m | m at: 'n'])
    equals: #(10 11).
  c that: 'rc6 test_via_identity_order_and_absent_cells' signals: PBValidationError containing: 'role'
    during: [evOn value: { 'via'. { 'self' }. 'items' } value: (PBObject withAll: { 'items' -> (lines value: #(1 2)) })].
  c that: 'rc6 test_via_identity_order_and_absent_cells' signals: PBValidationError containing: 'role'
    during: [evOn value: { 'count'. 'name' } value: (PBObject withAll: { 'name' -> 'ACME' })]] value.

"--- test_via_takes_the_member_of_an_entry_record --------------------------------------------------------"
[| line other h reader entries reached plain |
  line := PBObject withAll: { 'quantity' -> 2 }.
  other := PBObject withAll: { 'quantity' -> 3 }.
  h := PBMutableObject name: 'acme.P#1'.
  reader := cellsReader value: (Dictionary new at: 'acme.P#1' put: (PBObject withAll: { 'quantity' -> 4 }); yourself).
  entries := PBObject withAll: { 'lines' -> (((PBSet new
    add: (PBObject withAll: { 'member' -> line. 'key' -> 7 }))
    add: (PBObject withAll: { 'member' -> h }))
    add: (PBObject withAll: { 'member' -> line. 'key' -> 8 })) }.
  reached := evWith value: { 'via'. { 'self' }. 'lines' } value: entries value: reader.
  c that: 'rc6 test_via_takes_the_member_of_an_entry_record'
    is: (reached asArray collect: [:m | m at: 'quantity']) asSortedCollection asArray equals: #(2 4).
  c that: 'rc6 test_via_takes_the_member_of_an_entry_record'
    is: (show value: (evWith value: { 'sum'. 'lines'. attr value: #('quantity') } value: entries value: reader))
    equals: (show value: 6).
  plain := PBObject withAll: { 'lines' -> (lines value: {
    PBObject withAll: { 'member' -> other. 'note' -> 'x' }.
    PBObject withAll: { 'member' -> other } parents: { other } }) }.
  c that: 'rc6 test_via_takes_the_member_of_an_entry_record'
    is: ((evOn value: { 'via'. { 'self' }. 'lines' } value: plain) asArray collect: [:m | m at: 'note']) equals: #('x' nil)] value.

"--- test_root_origin_is_deduplicated_and_a_bare_root_is_an_expression (the evaluation) ----------------"
[| record h reader |
  record := PBObject withAll: { 'n' -> 1 }.
  h := PBMutableObject name: 'acme.P#1'.
  reader := cellsReader value: (Dictionary new
    at: 'orders' put: (lines value: { h. record. h. record });
    at: 'acme.P#1' put: (PBObject withAll: { 'n' -> 2 });
    yourself).
  c that: 'rc6 test_root_origin_is_deduplicated_and_a_bare_root_is_an_expression'
    is: ((evWith value: #('root' 'orders') value: element value: reader) asArray collect: [:m | m at: 'n']) equals: #(2 1).
  c that: 'rc6 test_root_origin_is_deduplicated_and_a_bare_root_is_an_expression'
    is: (show value: (evWith value: { 'count'. #('root' 'orders') } value: element value: reader)) equals: (show value: 2)] value.

"--- test_expression_depth_limit (the evaluation) ---------------------------------------------------------"
nested := [:op :depth |
  | tree |
  tree := attr value: #('flag').
  depth - 1 timesRepeat: [tree := op = 'not' ifTrue: [{ op. tree }] ifFalse: [{ op. tree. const value: true }]].
  tree].
#('not' 'and' 'or') do: [:op |
  | result |
  result := ev value: (nested value: op value: PBExpressionText maxExpressionDepth).
  c that: 'rc6 test_expression_depth_limit' isTrue: (result == true or: [result == false]).
  c that: 'rc6 test_expression_depth_limit' signals: PBValidationError containing: 'deeper'
    during: [ev value: (nested value: op value: PBExpressionText maxExpressionDepth + 1)]].

"--- test_division_by_zero_is_an_error_never_infinity -------------------------------------------------------"
{ 0. dec value: '0'. dec value: '0.00'. dec value: '-0' } do: [:zero |
  | text |
  text := [ev value: { '/'. const value: (dec value: '1234.5'). const value: zero }. 'no error']
    on: PBValidationError do: [:e | e return: e messageText].
  c that: 'rc6 test_division_by_zero_is_an_error_never_infinity' is: text equals: 'division by zero in ''/'''].
c that: 'rc6 test_division_by_zero_is_an_error_never_infinity' signals: PBValidationError containing: 'division by zero'
  during: [ev value: { '/'. const value: 0. const value: 0 }].

"--- test_a_quotient_outside_the_range_of_decimals_is_an_error_both_ways ---------------------------------"
{ { '1E-999999999999999999'. '1E+999999999999999999' }. { '1E+999999999999999999'. '1E-999999999999999999' } } do: [:pair |
  c that: 'rc6 test_a_quotient_outside_the_range_of_decimals_is_an_error_both_ways' signals: PBValidationError
    containing: 'outside the range of decimals'
    during: [ev value: { '/'. const value: (dec value: pair first). const value: (dec value: pair last) }]].

"--- test_division_checks_operands_and_propagates_missing -------------------------------------------------"
c that: 'rc6 test_division_checks_operands_and_propagates_missing'
  isTrue: (ev value: { '/'. attr value: #('absent'). const value: 2 }) == PBMissing default.
c that: 'rc6 test_division_checks_operands_and_propagates_missing'
  isTrue: (ev value: { '/'. const value: 2. attr value: #('absent') }) == PBMissing default.
{ { '/'. attr value: #('f'). const value: 1 }. { '/'. attr value: #('absent'). attr value: #('s') }.
  { '/'. attr value: #('flag'). const value: 1 } } do: [:tree |
  c that: 'rc6 test_division_checks_operands_and_propagates_missing' signals: PBValidationError containing: '''/'''
    during: [ev value: tree]].

"--- test_in_matches_by_values_equal ------------------------------------------------------------------------"
[| empty in |
  empty := Dictionary new.
  in := [:tree | evOn value: tree value: empty].
  c that: 'rc6 test_in_matches_by_values_equal'
    isTrue: (in value: { 'in'. const value: 1. const value: { dec value: '1.0'. 2 } }) == true.
  c that: 'rc6 test_in_matches_by_values_equal'
    isTrue: (in value: { 'in'. const value: 3. const value: { dec value: '1.0'. 2 } }) == false.
  c that: 'rc6 test_in_matches_by_values_equal' isTrue: (in value: { 'in'. attr value: #('absent'). const value: #(1) }) == false.
  c that: 'rc6 test_in_matches_by_values_equal'
    isTrue: (in value: { 'in'. const value: 1. const value: (PBTuple withAll: #(1 2)) }) == true.
  c that: 'rc6 test_in_matches_by_values_equal' signals: PBValidationError containing: '''in'''
    during: [in value: { 'in'. const value: 1. const value: 1 }].
  c that: 'rc6 test_in_matches_by_values_equal' signals: PBValidationError containing: '''in'''
    during: [in value: { 'in'. const value: 1. attr value: #('absent') }]] value.

"--- test_is_missing_tells_absent_from_nil ---------------------------------------------------------------"
[| record |
  record := PBObject withAll: { 'nil' -> nil }.
  c that: 'rc6 test_is_missing_tells_absent_from_nil' isTrue: (evOn value: { 'is_missing'. attr value: #('absent') } value: record) == true.
  c that: 'rc6 test_is_missing_tells_absent_from_nil' isTrue: (evOn value: { 'is_missing'. attr value: #('nil') } value: record) == false] value.

"--- the fixtures of the min, max and avg tests ----------------------------------------------------------"
mixed := [:prices | PBObject withAll: { 'lines' -> (lines value: (prices collect: [:p | PBObject withAll: { 'price' -> p }])) }].

"--- test_min_max_avg_over_members ------------------------------------------------------------------------"
[| order where |
  order := mixed value: { dec value: '10'. dec value: '9'. dec value: '10' }.
  where := { '<'. attr value: #('price'). const value: 10 }.
  {
    { { 'max'. 'lines'. attr value: #('price') }. '10' }.
    { { 'min'. 'lines'. attr value: #('price') }. '9' }.
    { { 'avg'. 'lines'. attr value: #('price') }. '9.666666666666666666666666667' }.
    { { 'max'. 'lines'. attr value: #('price'). where }. '9' }.
    { { 'avg'. 'lines'. attr value: #('price'). where }. '9' }
  } do: [:case |
    c that: 'rc6 test_min_max_avg_over_members' is: (show value: (evOn value: case first value: order))
      equals: (show value: (dec value: case last))]] value.

"--- test_min_max_avg_skip_a_missing_term ------------------------------------------------------------------"
[| order |
  order := PBObject withAll: { 'lines' -> (lines value: { PBObject withAll: { 'price' -> 4 }. PBObject new.
    PBObject withAll: { 'price' -> 8 } }) }.
  c that: 'rc6 test_min_max_avg_skip_a_missing_term' is: (show value: (evOn value: { 'min'. 'lines'. attr value: #('price') } value: order))
    equals: (show value: 4).
  c that: 'rc6 test_min_max_avg_skip_a_missing_term' is: (show value: (evOn value: { 'max'. 'lines'. attr value: #('price') } value: order))
    equals: (show value: 8).
  c that: 'rc6 test_min_max_avg_skip_a_missing_term' is: (show value: (evOn value: { 'avg'. 'lines'. attr value: #('price') } value: order))
    equals: (show value: (dec value: '6'))] value.

"--- test_an_aggregate_over_no_members_is_missing ------------------------------------------------------------"
[| empty absentTerms |
  empty := mixed value: #().
  #('min' 'max' 'avg') do: [:op |
    c that: 'rc6 test_an_aggregate_over_no_members_is_missing'
      isTrue: (evOn value: { op. 'lines'. attr value: #('price') } value: empty) == PBMissing default].
  absentTerms := PBObject withAll: { 'lines' -> (lines value: { PBObject new. PBObject new }) }.
  c that: 'rc6 test_an_aggregate_over_no_members_is_missing'
    isTrue: (evOn value: { 'avg'. 'lines'. attr value: #('price') } value: absentTerms) == PBMissing default.
  c that: 'rc6 test_an_aggregate_over_no_members_is_missing'
    isTrue: (evOn value: { 'min'. 'lines'. attr value: #('price'). const value: false } value: (mixed value: #(1))) == PBMissing default] value.

"--- test_min_across_ranks_is_total_outside_agent_rules_and_refused_inside ------------------------------------"
[| order agent |
  order := mixed value: { dec value: '10'. 'nine' }.
  agent := PBExpressionReader new withAgentRules.
  c that: 'rc6 test_min_across_ranks_is_total_outside_agent_rules_and_refused_inside'
    is: (show value: (evOn value: { 'min'. 'lines'. attr value: #('price') } value: order)) equals: (show value: (dec value: '10')).
  #('min' 'max') do: [:op |
    c that: 'rc6 test_min_across_ranks_is_total_outside_agent_rules_and_refused_inside' signals: PBValidationError
      containing: 'different kinds' during: [evWith value: { op. 'lines'. attr value: #('price') } value: order value: agent]].
  "--- test_avg_refuses_a_non_number_term ---"
  c that: 'rc6 test_avg_refuses_a_non_number_term' signals: PBValidationError containing: '''avg'''
    during: [evOn value: { 'avg'. 'lines'. attr value: #('price') } value: order]] value.

"--- test_min_max_refuse_a_term_without_an_order_whatever_the_member_count ------------------------------------"
{ #(1 2). dec value: 'NaN' } do: [:term |
  { { term }. { term. 1 }. { 1. term } } do: [:members |
    #('min' 'max') do: [:op |
      c that: 'rc6 test_min_max_refuse_a_term_without_an_order_whatever_the_member_count' signals: PBValidationError
        containing: '''' , op , '''' during: [evOn value: { op. 'lines'. attr value: #('price') } value: (mixed value: members)]]]].

"--- test_under_the_agent_rules_an_unknown_operand_is_not_a_kind_mismatch -------------------------------------"
c that: 'rc6 test_under_the_agent_rules_an_unknown_operand_is_not_a_kind_mismatch'
  isTrue: (evWith value: { '<'. const value: PBUnknown default. const value: 'a' } value: Dictionary new
    value: PBExpressionReader new withAgentRules) == false.

"--- test_semantic_unknown.py: the expression language (D83) ------------------------------------------------"
[| empty u n |
  empty := Dictionary new.
  u := PBUnknown default. n := PBNoValue default.
  c that: 'rc6 test_is_unknown_and_has_no_value' isTrue: (evOn value: { 'is_unknown'. const value: u } value: empty) == true.
  c that: 'rc6 test_is_unknown_and_has_no_value' isTrue: (evOn value: { 'has_no_value'. const value: u } value: empty) == false.
  { u. n } do: [:value |
    #('==' '!=' '<' '<=' '>' '>=') do: [:op |
      c that: 'rc6 test_every_comparison_with_either_is_false'
        isTrue: (evOn value: { op. const value: value. const value: 1 } value: empty) == false.
      c that: 'rc6 test_every_comparison_with_either_is_false'
        isTrue: (evOn value: { op. const value: 1. const value: value } value: empty) == false.
      c that: 'rc6 test_every_comparison_with_either_is_false'
        isTrue: (evOn value: { op. const value: value. const value: value } value: empty) == false].
    c that: 'rc6 test_logic_counts_either_as_false_like_missing'
      isTrue: (evOn value: { 'and'. const value: true. const value: value } value: empty) == false.
    c that: 'rc6 test_logic_counts_either_as_false_like_missing'
      isTrue: (evOn value: { 'or'. const value: value. const value: false } value: empty) == false.
    c that: 'rc6 test_logic_counts_either_as_false_like_missing'
      isTrue: (evOn value: { 'not'. const value: value } value: empty) == true.
    c that: 'rc6 test_logic_counts_either_as_false_like_missing'
      isTrue: (evOn value: { 'not'. { '>'. const value: value. const value: 3 } } value: empty) == true.
    c that: 'rc6 test_logic_counts_either_as_false_like_missing'
      isTrue: (evOn value: { 'in'. const value: value. const value: #(1 2) } value: empty) == false].
  c that: 'rc6 test_arithmetic_propagates_unknown_then_no_value'
    isTrue: (evOn value: { '+'. const value: u. const value: 1 } value: empty) == u.
  c that: 'rc6 test_arithmetic_propagates_unknown_then_no_value'
    isTrue: (evOn value: { '*'. const value: n. const value: (dec value: '2') } value: empty) == n.
  c that: 'rc6 test_arithmetic_propagates_unknown_then_no_value'
    isTrue: (evOn value: { '-'. const value: n. const value: u } value: empty) == u.
  c that: 'rc6 test_arithmetic_propagates_unknown_then_no_value'
    isTrue: (evOn value: { '/'. const value: u. const value: 0 } value: empty) == u.
  c that: 'rc6 test_arithmetic_propagates_unknown_then_no_value'
    isTrue: (evOn value: { '+'. const value: n. attr value: #('absent') } value: empty) == n.
  c that: 'rc6 test_arithmetic_propagates_unknown_then_no_value'
    isTrue: (evOn value: { '+'. const value: u. attr value: #('absent') } value: empty) == u.
  c that: 'rc6 test_arithmetic_propagates_unknown_then_no_value' signals: PBValidationError
    during: [evOn value: { '+'. const value: u. const value: 'x' } value: empty].
  [| record table |
    record := Dictionary new at: 'u' put: u; at: 'n' put: n; at: 'z' put: nil; yourself.
    table := #('u' 'n' 'z' 'absent') collect: [:name |
      #('is_missing' 'is_unknown' 'has_no_value') collect: [:op | evOn value: { op. attr value: { name } } value: record]].
    c that: 'rc6 test_the_predicates_tell_the_three_absences_apart'
      is: table equals: #(#(false true false) #(false false true) #(false false false) #(true false false))] value] value.

"--- terms that are the String 'skip' (review of Task 7, I1): rc6's answers, the fold and aggregate cases of the
 computed vectors (../conformance/vectors-computed/cases.json, pinned; tests/interop/py_rc6_computed_vectors.py).
 protoST makes a short String identical to the Symbol of the same characters, so no fold may mark an excluded
 member with a Symbol. ---"
[| pinned bytes listed cases valueOf answerOf |
  pinned := '4e121141dfa04ae02231944f8eece9641e35716c313f215a60378afe86e1b0ad'.
  bytes := '../conformance/vectors-computed/cases.json' asFileReference binaryContents.
  listed := '../conformance/vectors-computed/cases.sha256' asFileReference contents copyFrom: 1 to: 64.
  (bytes sha256 hex asLowercase = listed and: [listed = pinned]) ifFalse: [
    Error signal: 'vectors-computed/cases.json does not match cases.sha256 and the pinned digest ' , pinned].
  cases := ((Import from: 'json') JSON parse: '../conformance/vectors-computed/cases.json' asFileReference contents)
    select: [:case | #('fold' 'aggregate') includes: (case at: 'kind')].
  valueOf := [:v |
    (v includesKey: 'int') ifTrue: [(v at: 'int') asInteger] ifFalse: [
    (v includesKey: 'str') ifTrue: [v at: 'str'] ifFalse: [Error signal: 'no value form: ' , v printString]]].
  answerOf := [:aBlock |
    [| v | v := aBlock value. (v isString and: [v isSymbol not]) ifTrue: [{ 'str'. v }] ifFalse: [{ 'int'. v }]]
      on: PBValidationError do: [:e | e return: { 'error'. e messageText }]].
  c that: 'the computed vectors hold 8 folds over skip' is: cases size equals: 8.
  cases do: [:case |
    | actual wanted |
    actual := (case at: 'kind') = 'fold'
      ifTrue: [answerOf value: [PBExpressionEvaluator foldTerms: (case at: 'op')
        values: ((case at: 'values') collect: [:v | valueOf value: v]) asArray]]
      ifFalse: [answerOf value: [evOn value: (case at: 'tree')
        value: (PBObject withAll: { 'items' -> (lines value: ((case at: 'names') collect: [:v |
          PBObject withAll: { 'name' -> (valueOf value: v) }]) asArray) })]].
    wanted := ((case at: 'answer') includesKey: 'error')
      ifTrue: [{ 'error'. (case at: 'answer') at: 'text' }]
      ifFalse: [((case at: 'answer') includesKey: 'str')
        ifTrue: [{ 'str'. (case at: 'answer') at: 'str' }] ifFalse: [{ 'int'. ((case at: 'answer') at: 'int') asInteger }]].
    c that: 'a term that is the String skip is a term' is: { case at: 'id'. actual } equals: { case at: 'id'. wanted }]] value.

"=== the checks of this port ============================================================================="

"An int and a Decimal operand of the exact context: a sum of two Integers stays an Integer, a sum with a
 Decimal is a Decimal at the smaller exponent (rc6 vectors plus-int and plus-int-decimal)."
c that: 'an Integer sum stays an Integer' isTrue: (ev value: { '+'. attr value: #('i'). attr value: #('j') }) isInteger.
c that: 'one whole number over another is a Decimal at 28 digits (D79)'
  is: (ev value: { '/'. const value: 1. const value: 3 }) printString equals: '0.3333333333333333333333333333'.

"A sum of an operand whose aligned coefficient exceeds PBDecimalMath exactDigitsBound is refused, never
 attempted (decision P3-10); an exact-context trap is rc6's refusal text."
c that: 'an exact sum past the digit bound is refused (P3-10)' signals: PBNotSupportedError
  during: [ev value: { '+'. const value: (dec value: '1E+2000001'). const value: 1 }].
c that: 'an exact product past MAX_EMAX is rc6''s refusal' signals: PBValidationError
  containing: 'Operator ''*'' cannot give its result exactly: it needs more digits than exact decimal arithmetic keeps'
  during: [ev value: { '*'. const value: (dec value: '1E+999999999999999999'). const value: (dec value: '1E+999999999999999999') }].

"A record as a value is not an operand; a refusal names operands by their kind, never their value (texts read
 from rc6's describe_operand)."
{
  { 1. 'an int' }. { true. 'a bool' }. { dec value: '1'. 'a Decimal' }. { 1.5. 'a float' }. { 'x'. 'a str' }.
  { nil. 'None' }. { PBMissing default. 'a missing value' }. { PBUnknown default. 'an unknown value' }.
  { PBNoValue default. 'a value known not to exist' }. { PBMutableObject name: 'a#1'. 'an identity handle' }.
  { PBObject withAll: { 'a' -> 1 }. 'a record of type proto_db.core.dbobject.DBObject' }.
  { PBList new. 'a collection (List)' }. { PBTuple withAll: #(1). 'a collection (tuple)' }.
  { PBCodec canonical: #(1). 'a collection (FrozenList)' }. { #(1). 'a collection (list)' }.
  { CalendarDate year: 2020 month: 1 day: 1. 'a date' }
} do: [:case |
  c that: 'describeOperand: names a kind' is: (PBExpressionEvaluator describeOperand: case first) equals: case last].

"PBKinds: the kind of a constant, and a value in its declared numeric kind (kinds.py)."
{ { true. 'bool' }. { 3. 'int' }. { dec value: '1.5'. 'decimal' }. { 1.5. 'float' }. { 'x'. 'str' }.
  { CalendarDate year: 2020 month: 1 day: 1. 'date' }. { nil. nil } } do: [:case |
  c that: 'PBKinds kindOf:' is: (PBKinds kindOf: case first) equals: case last].
c that: 'PBKinds inKind:value: an Integer of a decimal term' is: (show value: (PBKinds inKind: 'decimal' value: 0)) equals: (show value: (dec value: '0')).
c that: 'PBKinds inKind:value: a Boolean stays itself' isTrue: (PBKinds inKind: 'decimal' value: true) == true.
c that: 'PBKinds inKind:value: another kind' is: (PBKinds inKind: 'int' value: 4) equals: 4.

"foldTerms: folds a group's terms as an aggregate: a sum from the Integer 0, the PBUnknown terms skipped counted."
[| skipped |
  skipped := 0.
  c that: 'foldTerms:values:skipped:' is: (show value: (PBExpressionEvaluator foldTerms: 'sum'
    values: { 1. PBUnknown default. dec value: '2.5'. PBUnknown default. PBNoValue default. PBMissing default }
    skipped: [:n | skipped := n])) equals: (show value: (dec value: '3.5')).
  c that: 'foldTerms:values:skipped:' is: skipped equals: 2.
  c that: 'foldTerms:values: count counts every value' is: (PBExpressionEvaluator foldTerms: 'count' values: { 1. PBMissing default }) equals: 2] value.

('expression evaluate ' , c report) displayNl.
