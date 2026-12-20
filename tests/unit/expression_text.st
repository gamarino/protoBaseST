"EXPECT: ok 86"
"The expression text form (plan phase 2, Task 9b; proto_db v2.0.0rc6 proto_db/semantic/expressions.py, parse
 :1147-1162 with _tokens and _Parser :931-1144, check_ast :363-480, dependencies :883-910; descriptors.py
 invariant_name :751-757). PBExpressionText parse: answers the tree of a text (an Array whose first element is
 the operator String), check: and check:inQuery: check a tree, dependencies: answers the names a tree reads from
 its own element, PBInvariant nameOf: the name of an unnamed invariant. Nothing is evaluated (phase 3).
 tests/conformance/rc6_expression_text.st compares every answer with Python's; this file states the rules,
 with the rc6 tests' texts (tests/unit/test_semantic_expressions.py, test_semantic_descriptors.py)."
Import from: 'protobase'.
Import from: '_check'.

| c parse refusal attr const dec n deep notChain plusChain nested |
c := Check new.
parse := [:aText | PBExpressionText parse: aText].
"The class name and text of the refusal of aBlock, or 'no error'."
refusal := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
attr := [:aName | { 'attr'. aName }].
const := [:aValue | { 'const'. aValue }].
dec := [:aText | Decimal fromString: aText].
n := 128.

"-- precedence and associativity ------------------------------------------------------------------------------"
c that: 'test_parse_the_briefs_texts: a + b * c - 1.50, times first, then left to right'
  is: (parse value: 'a + b * c - 1.50')
  equals: { '-'. { '+'. attr value: 'a'. { '*'. attr value: 'b'. attr value: 'c' } }. const value: (dec value: '1.50') }.
c that: 'a decimal keeps its digits: 1.50 is Decimal 1.50, not 1.5'
  is: ((parse value: 'a + b * c - 1.50') last last) printString equals: '1.50'.
c that: 'an integer constant is an Integer'
  is: ((parse value: 'order.date >= 2') last last) class == SmallInteger equals: true.
c that: 'test_parse_the_briefs_texts: committed <= credit_limit'
  is: (parse value: 'committed <= credit_limit') equals: { '<='. attr value: 'committed'. attr value: 'credit_limit' }.
c that: 'test_parse_the_briefs_texts: a single-quoted string'
  is: (parse value: 'state == ''open''') equals: { '=='. attr value: 'state'. const value: 'open' }.
c that: 'test_parse_the_briefs_texts: a dotted path is one attr node'
  is: (parse value: 'order.date >= 2') equals: { '>='. { 'attr'. 'order'. 'date' }. const value: 2 }.
c that: 'test_parse_the_briefs_texts: parentheses and a negative integer'
  is: (parse value: '(a + b) * -2') equals: { '*'. { '+'. attr value: 'a'. attr value: 'b' }. const value: -2 }.
c that: 'test_parse_the_briefs_texts: not binds between and and the comparisons'
  is: (parse value: 'not a < 1 and b or c == "x"')
  equals: { 'or'. { 'and'. { 'not'. { '<'. attr value: 'a'. const value: 1 } }. attr value: 'b' }.
    { '=='. attr value: 'c'. const value: 'x' } }.
c that: 'test_parse_divides_with_the_precedence_of_times: a + b / c * d'
  is: (parse value: 'a + b / c * d')
  equals: { '+'. attr value: 'a'. { '*'. { '/'. attr value: 'b'. attr value: 'c' }. attr value: 'd' } }.
c that: 'subtraction is left associative: a - b - c'
  is: (parse value: 'a - b - c') equals: { '-'. { '-'. attr value: 'a'. attr value: 'b' }. attr value: 'c' }.
c that: 'the parsed tree passes the check'
  is: (refusal value: [PBExpressionText check: (parse value: 'not a < 1 and b or c == ''x''')]) equals: 'no error'.

"-- and/or flattening -----------------------------------------------------------------------------------------"
c that: 'test_parse_the_briefs_texts: a and b and c is one and node'
  is: (parse value: 'a and b and c') equals: { 'and'. attr value: 'a'. attr value: 'b'. attr value: 'c' }.
c that: 'a or b or c is one or node'
  is: (parse value: 'a or b or c') equals: { 'or'. attr value: 'a'. attr value: 'b'. attr value: 'c' }.
c that: 'a parenthesized and is not flattened: (a and b) and c'
  is: (parse value: '(a and b) and c') equals: { 'and'. { 'and'. attr value: 'a'. attr value: 'b' }. attr value: 'c' }.
c that: 'a and (b and c) keeps the right operand'
  is: (parse value: 'a and (b and c)') equals: { 'and'. attr value: 'a'. { 'and'. attr value: 'b'. attr value: 'c' } }.
c that: 'an and inside an or chain: a or b and c or d'
  is: (parse value: 'a or b and c or d')
  equals: { 'or'. attr value: 'a'. { 'and'. attr value: 'b'. attr value: 'c' }. attr value: 'd' }.
c that: 'every node of a parsed tree is an Array'
  is: ((parse value: 'a and b and c') class == Array and: [((parse value: 'a and b and c') at: 2) class == Array]) equals: true.

"-- unary minus on numbers only -------------------------------------------------------------------------------"
c that: 'a minus before a decimal negates it' is: ((parse value: '-1.50') last) printString equals: '-1.50'.
c that: 'a space may follow the minus' is: (parse value: '- 2') equals: (const value: -2).
c that: 'a minus before a name is refused at the minus'
  is: (refusal value: [parse value: '-a'])
  equals: 'PBValidationError: Expression text, column 1: a unary ''-'' applies only to a number'.
c that: 'a minus before a parenthesis is refused'
  is: (refusal value: [parse value: '-(2)'])
  equals: 'PBValidationError: Expression text, column 1: a unary ''-'' applies only to a number'.
c that: 'a binary minus before a negative number: a--2'
  is: (parse value: 'a--2') equals: { '-'. attr value: 'a'. const value: -2 }.
c that: 'Python''s unary minus makes a decimal zero positive: -0.0 is 0.0'
  is: ((parse value: '-0.0') last) printString equals: '0.0'.
c that: 'Python''s unary minus rounds to 28 digits, half even'
  is: ((parse value: '-1.2345678901234567890123456789012') last) printString equals: '-1.234567890123456789012345679'.
c that: 'a literal without a minus keeps every digit'
  is: ((parse value: '1.2345678901234567890123456789012') last) printString equals: '1.2345678901234567890123456789012'.
c that: 'a rounding that carries keeps 28 digits'
  is: ((parse value: '-99999999999999999999999999999.5') last) printString equals: '-1.000000000000000000000000000E+29'.

"-- escapes ---------------------------------------------------------------------------------------------------"
c that: 'test_parse_the_briefs_texts: an escaped single quote' is: (parse value: '''it\''s''') equals: (const value: 'it''s').
c that: 'an escaped backslash' is: (parse value: '''a\\b''') equals: (const value: 'a\b').
c that: 'an escaped double quote' is: (parse value: '"a\"b"') equals: (const value: 'a"b').
c that: 'any other escape is refused at the backslash'
  is: (refusal value: [parse value: 'a == ''\n'''])
  equals: 'PBValidationError: Expression text, column 7: the only escapes are \\, \'' and \"'.
c that: 'a backslash at the end is refused'
  is: (refusal value: [parse value: '''a\'])
  equals: 'PBValidationError: Expression text, column 3: the only escapes are \\, \'' and \"'.
c that: 'an unterminated string is refused at its quote'
  is: (refusal value: [parse value: '''open'])
  equals: 'PBValidationError: Expression text, column 1: the string is not terminated'.

"-- the refusals of test_parse_refuses_in_and_calls, with their columns -------------------------------------"
c that: 'test_parse_refuses_in_and_calls: in'
  is: (refusal value: [parse value: 'state in (''open'',''confirmed'')'])
  equals: 'PBValidationError: Expression text, column 7: ''in'' is not in the expression subset'.
c that: 'test_parse_refuses_in_and_calls: is'
  is: (refusal value: [parse value: 'a is b'])
  equals: 'PBValidationError: Expression text, column 3: ''is'' is not in the expression subset'.
c that: 'test_parse_refuses_in_and_calls: a call'
  is: (refusal value: [parse value: 'sum(lines)'])
  equals: 'PBValidationError: Expression text, column 4: function calls are not in the expression subset'.
c that: 'test_parse_refuses_in_and_calls: floor division'
  is: (refusal value: [parse value: 'a // b'])
  equals: 'PBValidationError: Expression text, column 3: ''//'' is not in the expression subset'.
c that: 'test_parse_refuses_in_and_calls: None'
  is: (refusal value: [parse value: 'x == None'])
  equals: 'PBValidationError: Expression text, column 6: ''None'' is not in the expression subset'.
c that: 'test_parse_refuses_in_and_calls: a chained comparison, at the second operator'
  is: (refusal value: [parse value: 'a < b < c'])
  equals: 'PBValidationError: Expression text, column 7: chained comparisons are not in the expression subset'.
c that: 'test_parse_refuses_in_and_calls: an exponent'
  is: (refusal value: [parse value: '1.5e3'])
  equals: 'PBValidationError: Expression text, column 1: a number is an integer or a decimal (digits, a point, digits); no exponent, underscore or suffix'.
c that: 'test_parse_refuses_in_and_calls: the empty text'
  is: (refusal value: [parse value: ''])
  equals: 'PBValidationError: Expression text, column 1: expected an operand, found the end of the text'.
c that: 'test_parse_refuses_in_and_calls: two names'
  is: (refusal value: [parse value: 'a b'])
  equals: 'PBValidationError: Expression text, column 3: expected an operator or the end of the text, found ''b'''.
c that: 'test_parse_refuses_in_and_calls: a subscript'
  is: (refusal value: [parse value: 'a[0]'])
  equals: 'PBValidationError: Expression text, column 2: ''['' is not in the expression subset'.
c that: 'an unclosed parenthesis is refused at the end'
  is: (refusal value: [parse value: '(a + b'])
  equals: 'PBValidationError: Expression text, column 7: expected '')'', found the end of the text'.

"-- ASCII digits only (test_parse_takes_ascii_digits_only), and Python's classes of the other code points ------"
c that: 'test_parse_takes_ascii_digits_only: an Arabic-Indic digit is not a number'
  is: (refusal value: [parse value: 'x == ' , (String with: (Character value: 16r663))])
  equals: 'PBValidationError: Expression text, column 6: ''' , (String with: (Character value: 16r663)) , ''' is not in the expression subset'.
c that: 'test_parse_takes_ascii_digits_only: a superscript two is not a number'
  is: (refusal value: [parse value: (String with: (Character value: 16rB2))])
  equals: 'PBValidationError: Expression text, column 1: ''' , (String with: (Character value: 16rB2)) , ''' is not in the expression subset'.
c that: 'test_parse_takes_ascii_digits_only: a digit followed by another alphanumeric is refused at the number'
  is: (refusal value: [parse value: '1' , (String with: (Character value: 16r663))])
  equals: 'PBValidationError: Expression text, column 1: a number is an integer or a decimal (digits, a point, digits); no exponent, underscore or suffix'.
c that: 'a non-ASCII letter starts a name, as Python''s str.isalpha says'
  is: (parse value: (String with: (Character value: 16r3C0)) , ' * r')
  equals: { '*'. attr value: (String with: (Character value: 16r3C0)). attr value: 'r' }.
c that: 'an ideographic space separates, as Python''s str.isspace says'
  is: (parse value: 'x' , (String with: (Character value: 16r3000)) , '== 1') equals: { '=='. attr value: 'x'. const value: 1 }.
c that: 'a name with a code point outside XID_Continue is not a name'
  is: (refusal value: [parse value: 'a' , (String with: (Character value: 16rB2))])
  equals: 'PBValidationError: Expression text, column 1: ''a' , (String with: (Character value: 16rB2)) , ''' is not a name'.
c that: 'a code point Python does not print is quoted as Python''s repr escapes it'
  is: (refusal value: [parse value: 'a ' , (String with: (Character value: 16r200B))])
  equals: 'PBValidationError: Expression text, column 3: ''\u200b'' is not in the expression subset'.
c that: 'the columns count code points'
  is: (refusal value: [parse value: '''' , (String with: (Character value: 16r1F600)) , ''' b'])
  equals: 'PBValidationError: Expression text, column 5: expected an operator or the end of the text, found ''b'''.

"-- the depth limit (test_parse_depth_limit) ------------------------------------------------------------------"
deep := [:k | ((String new: k) collect: [:ch | $(]) , 'a' , ((String new: k) collect: [:ch | $)])].
notChain := [:k | | s | s := WriteStream on: String new. k timesRepeat: [s nextPutAll: 'not ']. s nextPutAll: 'a'. s contents].
plusChain := [:k | | s | s := WriteStream on: String new. s nextPutAll: 'i'. (k - 1) timesRepeat: [s nextPutAll: ' + i']. s contents].
c that: 'test_parse_depth_limit: 128 parentheses' is: (parse value: (deep value: n)) equals: (attr value: 'a').
c that: 'test_parse_depth_limit: 129 parentheses are refused at the 129th'
  is: (refusal value: [parse value: (deep value: n + 1)])
  equals: 'PBValidationError: Expression text, column 129: the text nests deeper than MAX_EXPRESSION_DEPTH (128) parentheses and ''not''s'.
c that: 'test_parse_depth_limit: 127 nots parse and check'
  is: (refusal value: [PBExpressionText check: (parse value: (notChain value: n - 1))]) equals: 'no error'.
c that: 'test_parse_depth_limit: 128 nots make a tree too deep for the check'
  is: (refusal value: [parse value: (notChain value: n)])
  equals: 'PBValidationError: Expression text: The expression nests deeper than MAX_EXPRESSION_DEPTH (128) operator lists'.
c that: 'test_parse_depth_limit: a sum of 128 terms is 127 deep'
  is: (refusal value: [parse value: (plusChain value: n)]) equals: 'no error'.
c that: 'test_parse_depth_limit: a sum of 130 terms is too deep'
  is: (refusal value: [parse value: (plusChain value: n + 2)])
  equals: 'PBValidationError: Expression text: The expression nests deeper than MAX_EXPRESSION_DEPTH (128) operator lists'.
c that: 'a long and chain is one node, however long'
  is: (parse value: (' and ' join: ((1 to: 2000) collect: [:i | 'a'])) ) size equals: 2001.

"-- what parse: takes ------------------------------------------------------------------------------------------"
c that: 'a text is a String'
  is: (refusal value: [parse value: 42])
  equals: 'PBValidationError: An expression text is a str, not ' , 42 class name.
c that: 'nil is not a text'
  is: (refusal value: [parse value: nil]) equals: 'PBValidationError: An expression text is a str, not ' , nil class name.

"-- check: (check_ast) -----------------------------------------------------------------------------------------"
c that: 'test_min_max_avg_arity_and_dependencies: min takes 2 or 3 operands'
  is: (refusal value: [PBExpressionText check: { 'min'. 'lines' }])
  equals: 'PBValidationError: Operator ''min'' takes 2 or 3 operand(s), not 1'.
c that: 'test_min_max_avg_arity_and_dependencies: avg with a where passes'
  is: (refusal value: [PBExpressionText check: { 'avg'. 'lines'. attr value: 'price'. const value: true }]) equals: 'no error'.
c that: 'test_is_unknown_and_has_no_value_take_one_operand_and_read_its_names: one operand'
  is: (refusal value: [PBExpressionText check: { 'is_unknown'. attr value: 'a'. attr value: 'b' }])
  equals: 'PBValidationError: Operator ''is_unknown'' takes 1 operand(s), not 2'.
c that: 'test_root_and_cell_only_in_queries: a root origin outside a query'
  is: (refusal value: [PBExpressionText check: { 'count'. { 'via'. { 'root'. 'orders' }. 'lines' } }])
  equals: 'PBValidationError: The origin ''root'' is valid in queries only'.
c that: 'test_root_and_cell_only_in_queries: a root origin in a query'
  is: (refusal value: [PBExpressionText check: { 'count'. { 'via'. { 'root'. 'orders' }. 'lines' } } inQuery: true]) equals: 'no error'.
c that: 'a reserved operator is not supported'
  is: (refusal value: [PBExpressionText check: { 'exists'. attr value: 'x' }])
  equals: 'PBNotSupportedError: Operator ''exists'' is reserved by the format and not specified by this revision'.
c that: 'an unknown operator is invalid'
  is: (refusal value: [PBExpressionText check: { '//'. attr value: 'i'. const value: 2 }])
  equals: 'PBValidationError: Operator ''//'' is not in the expression language'.
c that: 'a node is a non-empty list, repr in the text'
  is: (refusal value: [PBExpressionText check: (PBTuple withAll: { 'const'. 1 })])
  equals: 'PBValidationError: An expression is a non-empty list [operator, argument...] whose operator is a str, not (''const'', 1)'.
c that: 'a const holds a canonical value'
  is: ((refusal value: [PBExpressionText check: { 'const'. Object new }]) beginsWith: 'PBValidationError: ') equals: true.
c that: 'a PBFrozenList is a node as an Array is'
  is: (refusal value: [PBExpressionText check: (PBCodec canonical: { '+'. attr value: 'a'. const value: 1 })]) equals: 'no error'.
nested := [:op :depth | | tree | tree := attr value: 'flag'.
  (depth - 1) timesRepeat: [tree := op = 'not' ifTrue: [{ op. tree }] ifFalse: [{ op. tree. const value: true }]]. tree].
c that: 'test_sum_of_terms_depth_limit: a term 127 deep under a sum passes'
  is: (refusal value: [PBExpressionText check: { 'sum'. 'lines'. nested value: 'not' value: n - 1 }]) equals: 'no error'.
c that: 'test_sum_of_terms_depth_limit: a term 128 deep under a sum is refused'
  is: (refusal value: [PBExpressionText check: { 'sum'. 'lines'. nested value: 'not' value: n }])
  equals: 'PBValidationError: The expression nests deeper than MAX_EXPRESSION_DEPTH (128) operator lists'.
c that: 'an and nested 128 deep passes, 129 deep is refused'
  is: { refusal value: [PBExpressionText check: (nested value: 'and' value: n)].
        refusal value: [PBExpressionText check: (nested value: 'and' value: n + 1)] }
  equals: { 'no error'. 'PBValidationError: The expression nests deeper than MAX_EXPRESSION_DEPTH (128) operator lists' }.
c that: 'test_the_reserved_operators_are_three'
  is: (PBExpressionText reservedOperators asArray sort: [:a :b | a <= b]) asArray equals: #('all' 'exists' 'reach').
c that: 'the depth limit is 128' is: PBExpressionText maxExpressionDepth equals: 128.

"-- dependencies: ----------------------------------------------------------------------------------------------"
c that: 'test_dependencies_of_sum_over_a_role: the over role of a sum'
  is: (PBExpressionText dependencies: { 'sum'. 'lines'. attr value: 'amount' }) equals: (Set with: 'lines').
c that: 'test_dependencies_of_sum_over_a_role: the first step of every attr'
  is: (PBExpressionText dependencies: { '*'. attr value: 'quantity'. { 'attr'. 'product'. 'price' } })
  equals: (Set with: 'quantity' with: 'product').
c that: 'test_dependencies_of_sum_over_a_role: a via from self names its first role, not the where'
  is: (PBExpressionText dependencies: { 'count'. { 'via'. { 'self' }. 'orders'. 'lines' }. { '=='. attr value: 'x'. const value: 1 } })
  equals: (Set with: 'orders').
c that: 'test_dependencies_of_sum_over_a_role: a via from a root reads nothing of the element'
  is: (PBExpressionText dependencies: { 'count'. { 'via'. { 'root'. 'orders' }. 'lines' } }) equals: Set new.
c that: 'dependencies of a parsed text'
  is: (PBExpressionText dependencies: (parse value: 'probability >= 0 and probability <= 1')) equals: (Set with: 'probability').
c that: 'dependencies check the tree first'
  is: (refusal value: [PBExpressionText dependencies: { 'cell'. 'x' }])
  equals: 'PBValidationError: ''cell'' is valid only as the origin of a ''via'''.

"-- invariant names (test_invariant_without_a_name_gets_the_hash_name; R279) ----------------------------------"
c that: 'the name of committed <= credit_limit, as rc6''s test states it'
  is: (PBInvariant nameOf: (parse value: 'committed <= credit_limit')) equals: 'invariant_9d9f212a'.
c that: 'the name of the tree given as an Array'
  is: (PBInvariant nameOf: { '<='. attr value: 'committed'. attr value: 'credit_limit' }) equals: 'invariant_9d9f212a'.
c that: 'the name of a < b, as rc6''s test states it'
  is: (PBInvariant nameOf: (parse value: 'a < b')) equals: 'invariant_e1b7ed08'.
c that: 'a <= b is named differently from a < b'
  is: (PBInvariant nameOf: (parse value: 'a <= b')) = (PBInvariant nameOf: (parse value: 'a < b')) equals: false.
c that: 'an expression holds no atoms'
  is: (refusal value: [PBInvariant nameOf: { 'const'. PBObject withAll: { 'a' -> 1 } }])
  equals: 'PBValidationError: an expression holds no atoms, not a PBObject'.

c report displayNl.
