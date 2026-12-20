"-- exprtext.st: PBExpressionText, the text form of proto_db's expression language, and invariant names --

proto_db's semantic catalog stores an expression as a tree, the nested list [operator, argument...]
(an Expression record's ast); a declaration may write it as a text in a subset of Python's grammar,
which proto_db parses into the tree (R277). This file is that text form, read side, as proto_db
v2.0.0rc6 has it (proto_db/semantic/expressions.py: parse :1147-1162 with _tokens and _Parser
:931-1144, check_ast :363-480, dependencies :883-910; proto_db/semantic/descriptors.py invariant_name
:751-757). Nothing here evaluates a tree: evaluation is phase 3 (docs/not-done.md).

  PBExpressionText parse: aString          the tree of aString (an Array whose first element is the
                                           operator String; constants are Strings, Integers and
                                           Decimals), checked by check: before it is answered
  PBExpressionText check: aTree            check_ast outside queries: every node's operator and
                                           arity, const values canonical, names non-empty Strings,
                                           no node deeper than 128; answers aTree
  PBExpressionText check: aTree inQuery: aBoolean
                                           the same; true accepts the origins root and cell
  PBExpressionText dependencies: aTree     the Set of Strings the tree reads from its own element
                                           (the tree checked as in a query first)
  PBInvariant nameOf: aTree                'invariant_' and the first 8 hex digits of the SHA-256 of
                                           the tree's canonical msgpack (PBCodec), R279

A tree given to check:, dependencies: or nameOf: is an Array, an OrderedCollection or a PBFrozenList
per node (Python's list); a PBTuple is not a node, as a Python tuple is not. An operator, a name and
a path step are Strings.

The grammar is the subset's, not Python's, lowest precedence first:

  or_expr    := and_expr ('or' and_expr)*
  and_expr   := not_expr ('and' not_expr)*
  not_expr   := 'not' not_expr | comparison
  comparison := sum [cmp sum]                  (no chained comparison)
  sum        := product (('+' | '-') product)*
  product    := operand (('*' | '/') operand)*
  operand    := '(' or_expr ')' | literal | '-' number | name ('.' name)*

The parser is proto_db's operator-precedence (shunting-yard) parser, step for step: an operand stack
and an operator stack, no recursion, so no text exhausts the stack; parentheses and 'not's nest at
most 128 deep, and the tree is then checked like any other. The tokenizer reads one token at a
time, so the first construct outside the subset is the one reported. Every refusal is
PBValidationError with proto_db's text, its column 1-based and counted in code points as Python
counts them: 'Expression text, column <n>: <message>'; a tree the check refuses is 'Expression
text: <check text>'; a text that is not a String is 'An expression text is a str, not <class name>'
(the Smalltalk class: proto_db names the Python type). Code points are classified as Python's str
classifies them (isspace, isalpha, isalnum, isidentifier, keyword.iskeyword, and the escapes of
repr), through the tables of PBUnicodeClasses (unicodeclasses.st, generated from the rc6 venv's
Python); a number is written with the ASCII digits 0 to 9 only.

A '-' before a number is Python's unary minus: an Integer is negated; a Decimal is negated in
Python's default decimal context (28 digits, rounded half even, a zero made positive), as proto_db's
parser leaves it: '-1.2345678901234567890123456789012' is the constant -1.234567890123456789012345679
and '-0.0' the constant 0.0, while a literal without a '-' keeps every digit; exact ties round to the
even digit (vectors protobasest:negation). The default context's exponent clamps (Etiny -1000026,
Emax 999999) are applied to a zero and to the rounding as Decimal._fix applies them, but only a text of
about a million digits reaches them, and no vector does: they, and Python's overflow beyond Emax, are
not verified against Python.

The private class _PBTextParse holds one parse's stacks and current token; _PBTextGroup marks a
parenthesized operand on the operand stack, so that (a and b) and c is not flattened into one 'and'.
PBInvariant is declared here for nameOf:; the declarations of S1-D (declarations.st, plan Task 9d) declare it
again with its instance variables and give it its instances. protoST keeps a class's methods when a declaration
adds instance variables, and drops them when it changes the superclass, so declarations.st defines nameOf: again
after its declaration; the name itself is PBExpressionText invariantNameOf: (tests/unit/invariant_redeclaration.st
checks invariant_9d9f212a across both cases)."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/codec'.
Import from: 'protobase/unicodeclasses'.
Import from: 'decimal'.

Object subclass: #PBExpressionText.
Object subclass: #PBInvariant.
Object subclass: #_PBTextGroup instanceVariableNames: 'tree'.
Object subclass: #_PBTextParse instanceVariableNames: 'codes text token nesting operands operators'.

"=== the language's constants (expressions.py :64-83) ========================================"

"MAX_EXPRESSION_DEPTH: the deepest nesting of operator lists (the root node is at depth 1)."
PBExpressionText class >> maxExpressionDepth
  ^ 128.

PBExpressionText class >> arithmeticOperators
  ^ #('+' '-' '*' '/').

PBExpressionText class >> comparisonOperators
  ^ #('==' '!=' '<' '<=' '>' '>=').

PBExpressionText class >> aggregateOperators
  ^ #('sum' 'count' 'min' 'max' 'avg').

PBExpressionText class >> predicateOperators
  ^ #('is_missing' 'is_unknown' 'has_no_value').

"The operators the format reserves and this revision does not specify (RESERVED)."
PBExpressionText class >> reservedOperators
  ^ #('exists' 'all' 'reach').

"The origins of a via that are valid in queries only."
PBExpressionText class >> _queryOrigins
  ^ #('root' 'cell').

"=== the static check (check_ast) =========================================================="

PBExpressionText class >> check: aTree
  ^ self check: aTree inQuery: false.

"check_ast: aTree's nodes, from the root, last operand first (proto_db's stack order, so that of two
 faults the same one is reported). Answers aTree."
PBExpressionText class >> check: aTree inQuery: aBoolean
  | stack |
  stack := OrderedCollection with: aTree -> 1.
  [stack isEmpty] whileFalse: [
    | entry |
    entry := stack removeLast.
    entry value > self maxExpressionDepth ifTrue: [^ self _tooDeep].
    (self _children: entry key inQuery: aBoolean) do: [:child | stack addLast: child -> (entry value + 1)]].
  ^ aTree.

PBExpressionText class >> _tooDeep
  ^ PBValidationError signal: 'The expression nests deeper than MAX_EXPRESSION_DEPTH ('
    , self maxExpressionDepth printString , ') operator lists'.

PBExpressionText class >> _isText: aValue
  ^ aValue isClassObject not and: [aValue isString and: [aValue isSymbol not]].

"A node: a non-empty list whose first element is a String (_is_node)."
PBExpressionText class >> _isNode: aValue
  aValue isClassObject ifTrue: [^ false].
  ((aValue isKindOf: Array) or: [(aValue isKindOf: OrderedCollection) or: [aValue isKindOf: PBFrozenList]])
    ifFalse: [^ false].
  ^ aValue asArray notEmpty and: [self _isText: aValue asArray first].

"The operands of aNode (everything after its operator), as an Array."
PBExpressionText class >> _argsOf: aNode
  ^ aNode asArray allButFirst.

PBExpressionText class >> _name: aValue what: aWhat op: anOp
  ((self _isText: aValue) and: [aValue notEmpty]) ifFalse: [
    ^ PBValidationError signal: 'Operator ' , (self _repr: anOp) , ' needs ' , aWhat , ' as a non-empty str, not '
      , (self _repr: aValue)].
  ^ aValue.

PBExpressionText class >> _arity: anOp args: anArray low: aLow high: aHigh
  | wanted |
  (anArray size < aLow or: [aHigh notNil and: [anArray size > aHigh]]) ifFalse: [^ self].
  wanted := aHigh = aLow
    ifTrue: [aLow printString]
    ifFalse: [aHigh = (aLow + 1)
      ifTrue: [aLow printString , ' or ' , aHigh printString]
      ifFalse: [aHigh isNil
        ifTrue: ['at least ' , aLow printString]
        ifFalse: [aLow printString , ' to ' , aHigh printString]]].
  ^ PBValidationError signal: 'Operator ' , (self _repr: anOp) , ' takes ' , wanted , ' operand(s), not '
    , anArray size printString.

PBExpressionText class >> _checkOrigin: anOrigin inQuery: aBoolean
  | op |
  (self _isNode: anOrigin) ifFalse: [
    ^ PBValidationError signal: 'A ''via'' origin is [''self''], [''root'', name] or [''cell'', name], not '
      , (self _repr: anOrigin)].
  op := anOrigin asArray first.
  op = 'self' ifTrue: [^ self _arity: op args: (self _argsOf: anOrigin) low: 0 high: 0].
  (self _queryOrigins includes: op) ifTrue: [^ self _checkQueryOrigin: anOrigin inQuery: aBoolean].
  ^ PBValidationError signal: 'A ''via'' origin is [''self''], [''root'', name] or [''cell'', name], not '
    , (self _repr: op).

PBExpressionText class >> _checkQueryOrigin: aNode inQuery: aBoolean
  | op args |
  op := aNode asArray first.
  args := self _argsOf: aNode.
  self _arity: op args: args low: 1 high: 1.
  self _name: args first what: 'a name' op: op.
  aBoolean ifFalse: [^ PBValidationError signal: 'The origin ' , (self _repr: op) , ' is valid in queries only'].

"Checks one node's operator and arity (not its operands' own shape) and answers the operand
 expressions to check next (_children)."
PBExpressionText class >> _children: aNode inQuery: aBoolean
  | op args over |
  (self _isNode: aNode) ifFalse: [
    ^ PBValidationError signal: 'An expression is a non-empty list [operator, argument...] whose operator is a str, not '
      , (self _repr: aNode)].
  op := aNode asArray first.
  args := self _argsOf: aNode.
  op = 'const' ifTrue: [
    self _arity: op args: args low: 1 high: 1.
    "canonical(args[0]): the operand is the value itself, at depth 0, so UNKNOWN and NO_VALUE pass."
    (PBCodec _isAbsence: args first) ifFalse: [PBCodec canonical: args first].
    ^ #()].
  op = 'attr' ifTrue: [
    self _arity: op args: args low: 1 high: nil.
    args do: [:step | self _name: step what: 'every path step' op: op].
    ^ #()].
  (((self arithmeticOperators includes: op) or: [self comparisonOperators includes: op]) or: [op = 'in']) ifTrue: [
    self _arity: op args: args low: 2 high: 2.
    ^ args].
  ((self predicateOperators includes: op) or: [op = 'valid_at']) ifTrue: [
    self _arity: op args: args low: 1 high: 1.
    ^ args].
  (op = 'and' or: [op = 'or']) ifTrue: [
    self _arity: op args: args low: 1 high: nil.
    ^ args].
  op = 'not' ifTrue: [
    self _arity: op args: args low: 1 high: 1.
    ^ args].
  (self aggregateOperators includes: op) ifTrue: [
    op = 'count'
      ifTrue: [self _arity: op args: args low: 1 high: 2]
      ifFalse: [self _arity: op args: args low: 2 high: 3].
    over := args first.
    (self _isText: over) ifTrue: [
      self _name: over what: 'a role name, a via expression or a root as ''over''' op: op.
      ^ args allButFirst].
    ((self _isNode: over) and: [over asArray first = 'via' or: [over asArray first = 'root']]) ifTrue: [^ args].
    ^ PBValidationError signal: 'Operator ' , (self _repr: op)
      , ' needs a role name, a via expression or a root as ''over'', not ' , (self _repr: over)].
  op = 'via' ifTrue: [
    self _arity: op args: args low: 2 high: nil.
    self _checkOrigin: args first inQuery: aBoolean.
    args allButFirst do: [:role | self _name: role what: 'every role' op: op].
    ^ #()].
  op = 'root' ifTrue: [
    self _checkQueryOrigin: aNode inQuery: aBoolean.
    ^ #()].
  (op = 'self' or: [op = 'cell']) ifTrue: [
    ^ PBValidationError signal: (self _repr: op) , ' is valid only as the origin of a ''via'''].
  (self reservedOperators includes: op) ifTrue: [
    ^ PBNotSupportedError signal: 'Operator ' , (self _repr: op)
      , ' is reserved by the format and not specified by this revision'].
  ^ PBValidationError signal: 'Operator ' , (self _repr: op) , ' is not in the expression language'.

"=== dependencies ========================================================================="

"The attribute and role names aTree reads from its own element: the first step of every attr, the
 over role of an aggregate and the first role of a via from self. What an aggregate's term and where
 read belongs to its members; a via from a root or a cell reads nothing of the element. The tree is
 checked as in a query first."
PBExpressionText class >> dependencies: aTree
  | names stack |
  self check: aTree inQuery: true.
  names := Set new.
  stack := OrderedCollection with: aTree.
  [stack isEmpty] whileFalse: [
    | node op |
    node := stack removeLast asArray.
    op := node first.
    op = 'attr'
      ifTrue: [names add: (node at: 2)]
      ifFalse: [
        (self aggregateOperators includes: op)
          ifTrue: [
            | over |
            over := node at: 2.
            (self _isText: over) ifTrue: [names add: over] ifFalse: [stack addLast: over]]
          ifFalse: [
            op = 'via'
              ifTrue: [(node at: 2) asArray first = 'self' ifTrue: [names add: (node at: 3)]]
              ifFalse: [(op = 'const' or: [op = 'root']) ifFalse: [stack addAll: node allButFirst]]]]].
  ^ names.

"=== Python's repr of a quoted value ======================================================="

"Python's repr(aValue): a String exactly as Python quotes it (the code points str.isprintable refuses
 escaped as \xhh, \uhhhh or \Uhhhhhhhh), any other value as PBCodec renders Python's repr."
PBExpressionText class >> _repr: aValue
  (self _isText: aValue) ifFalse: [^ PBCodec _pyRepr: aValue].
  ^ self _reprText: aValue.

PBExpressionText class >> _reprText: aString
  | quote out |
  quote := ((aString includes: $') and: [(aString includes: $") not]) ifTrue: [34] ifFalse: [39].
  out := WriteStream on: String new.
  out nextPut: (Character value: quote).
  aString do: [:ch |
    | cp |
    cp := ch asInteger.
    (cp = quote or: [cp = 92])
      ifTrue: [out nextPut: $\; nextPut: ch]
      ifFalse: [
        cp = 9 ifTrue: [out nextPutAll: '\t'] ifFalse: [
        cp = 10 ifTrue: [out nextPutAll: '\n'] ifFalse: [
        cp = 13 ifTrue: [out nextPutAll: '\r'] ifFalse: [
        (cp < 32 or: [cp = 127])
          ifTrue: [out nextPutAll: '\x' , (self _hex: cp digits: 2)]
          ifFalse: [
            (cp < 127 or: [PBUnicodeClasses isPrintable: cp])
              ifTrue: [out nextPut: ch]
              ifFalse: [
                cp <= 16rFF ifTrue: [out nextPutAll: '\x' , (self _hex: cp digits: 2)] ifFalse: [
                cp <= 16rFFFF ifTrue: [out nextPutAll: '\u' , (self _hex: cp digits: 4)] ifFalse: [
                out nextPutAll: '\U' , (self _hex: cp digits: 8)]]]]]]]]].
  out nextPut: (Character value: quote).
  ^ out contents.

PBExpressionText class >> _hex: anInteger digits: aCount
  | hex |
  hex := (anInteger printString: 16) asLowercase.
  [hex size < aCount] whileTrue: [hex := '0' , hex].
  ^ hex.

"=== Python's classes of a code point (str methods; ASCII here, the rest from the tables) ===="

PBExpressionText class >> _isSpace: cp
  cp < 128 ifTrue: [^ (cp between: 9 and: 13) or: [(cp between: 28 and: 32)]].
  ^ PBUnicodeClasses isSpace: cp.

PBExpressionText class >> _isAlpha: cp
  cp < 128 ifTrue: [^ (cp between: 65 and: 90) or: [cp between: 97 and: 122]].
  ^ PBUnicodeClasses isAlpha: cp.

PBExpressionText class >> _isAlnum: cp
  cp < 128 ifTrue: [^ (self _isAlpha: cp) or: [cp between: 48 and: 57]].
  ^ PBUnicodeClasses isAlnum: cp.

"An ASCII digit: the text form's numbers are written with 0 to 9 only (_is_digit)."
PBExpressionText class >> _isDigit: cp
  ^ cp between: 48 and: 57.

"str.isidentifier of the code points of anArray from aStart to anEnd: the first XID_Start or '_',
 the others XID_Continue."
PBExpressionText class >> _isIdentifier: anArray from: aStart to: anEnd
  | first |
  first := anArray at: aStart.
  (first < 128
    ifTrue: [(self _isAlpha: first) or: [first = 95]]
    ifFalse: [PBUnicodeClasses isXidStart: first]) ifFalse: [^ false].
  aStart + 1 to: anEnd do: [:k |
    | cp |
    cp := anArray at: k.
    (cp < 128
      ifTrue: [(self _isAlnum: cp) or: [cp = 95]]
      ifFalse: [PBUnicodeClasses isXidContinue: cp]) ifFalse: [^ false]].
  ^ true.

"=== the tokenizer (_tokens) ================================================================"

PBExpressionText class >> _refuse: aColumn message: aString
  ^ PBValidationError signal: 'Expression text, column ' , aColumn printString , ': ' , aString.

"The token of aText (its code points anArray) that starts at or after the index aStart, as
 { kind. value. column. the index after it }: kind #name, #int, #decimal, #str, #op, or #end
 (column the size plus 1) past the last token. A construct outside the subset is refused here."
PBExpressionText class >> _tokenIn: anArray text: aText from: aStart
  | i n ch column |
  i := aStart.
  n := anArray size.
  [i <= n and: [self _isSpace: (anArray at: i)]] whileTrue: [i := i + 1].
  i > n ifTrue: [^ { #end. nil. n + 1. n + 1 }].
  ch := anArray at: i.
  column := i.
  ((self _isAlpha: ch) or: [ch = 95]) ifTrue: [
    | j word |
    j := i + 1.
    [j <= n and: [(self _isAlnum: (anArray at: j)) or: [(anArray at: j) = 95]]] whileTrue: [j := j + 1].
    word := aText copyFrom: i to: j - 1.
    (self _isIdentifier: anArray from: i to: j - 1) ifFalse: [
      self _refuse: column message: (self _reprText: word) , ' is not a name'].
    ^ { #name. word. column. j }].
  (self _isDigit: ch) ifTrue: [
    | j kind literal |
    j := i.
    [j <= n and: [self _isDigit: (anArray at: j)]] whileTrue: [j := j + 1].
    kind := #int.
    (j + 1 <= n and: [(anArray at: j) = 46 and: [self _isDigit: (anArray at: j + 1)]]) ifTrue: [
      j := j + 1.
      [j <= n and: [self _isDigit: (anArray at: j)]] whileTrue: [j := j + 1].
      kind := #decimal].
    (j <= n and: [(self _isAlnum: (anArray at: j)) or: [(anArray at: j) = 95 or: [(anArray at: j) = 46]]]) ifTrue: [
      self _refuse: column message: 'a number is an integer or a decimal (digits, a point, digits); no exponent, underscore or suffix'].
    literal := aText copyFrom: i to: j - 1.
    ^ { kind. kind == #int ifTrue: [literal asInteger] ifFalse: [Decimal fromString: literal]. column. j }].
  (ch = 39 or: [ch = 34]) ifTrue: [
    | j out |
    j := i + 1.
    out := WriteStream on: String new.
    [j <= n and: [(anArray at: j) ~= ch]] whileTrue: [
      (anArray at: j) = 92
        ifTrue: [
          | escaped |
          escaped := j + 1 <= n ifTrue: [anArray at: j + 1] ifFalse: [nil].
          (escaped notNil and: [#(92 39 34) includes: escaped]) ifFalse: [
            self _refuse: j message: 'the only escapes are \\, \'' and \"'].
          out nextPut: (Character value: escaped).
          j := j + 2]
        ifFalse: [
          out nextPut: (Character value: (anArray at: j)).
          j := j + 1]].
    j > n ifTrue: [self _refuse: column message: 'the string is not terminated'].
    ^ { #str. out contents. column. j + 1 }].
  i < n ifTrue: [
    | two |
    two := aText copyFrom: i to: i + 1.
    (two = '**' or: [two = '//']) ifTrue: [
      self _refuse: column message: (self _reprText: two) , ' is not in the expression subset'].
    (#('==' '!=' '<=' '>=') includes: two) ifTrue: [^ { #op. two. column. i + 2 }]].
  ('<>+-*/().' includes: (Character value: ch)) ifTrue: [^ { #op. aText copyFrom: i to: i. column. i + 1 }].
  ^ self _refuse: column message: (self _reprText: (aText copyFrom: i to: i)) , ' is not in the expression subset'.

"=== parse ================================================================================"

"The tree of the text aString (R277), checked (check:) before it is answered."
PBExpressionText class >> parse: aString
  | tree |
  (self _isText: aString) ifFalse: [
    ^ PBValidationError signal: 'An expression text is a str, not ' , aString class name].
  tree := (_PBTextParse text: aString) parse.
  [self check: tree] on: PBValidationError do: [:e |
    ^ PBValidationError signal: 'Expression text: ' , e messageText].
  ^ tree.

"Binding power of the operators, lowest first; the prefix not binds between and and the comparisons."
PBExpressionText class >> _precedenceOf: anOperator
  anOperator = 'or' ifTrue: [^ 1].
  anOperator = 'and' ifTrue: [^ 2].
  anOperator = 'not' ifTrue: [^ 3].
  (self comparisonOperators includes: anOperator) ifTrue: [^ 4].
  (anOperator = '+' or: [anOperator = '-']) ifTrue: [^ 5].
  (anOperator = '*' or: [anOperator = '/']) ifTrue: [^ 6].
  ^ nil.

"Python's -aNumber for a constant of the text: an Integer negated; a Decimal negated in the default
 decimal context (Decimal.__neg__ then _fix: 28 digits rounded half even, a zero made positive, the
 exponent kept within Etiny = -1000026 and Emax = 999999; the clamps are not verified against Python)."
PBExpressionText class >> _negated: aNumber
  | coefficient exponent digits expMin etiny drop |
  aNumber isInteger ifTrue: [^ aNumber negated].
  etiny := -999999 - 28 + 1.
  coefficient := aNumber coefficient.
  exponent := aNumber exponent.
  coefficient = 0 ifTrue: [
    ^ Decimal sign: 0 coefficient: 0 exponent: ((exponent max: etiny) min: 999999)].
  digits := coefficient printString size.
  expMin := (digits + exponent - 28) max: etiny.
  exponent < expMin ifTrue: [
    | power quotient remainder half |
    drop := expMin - exponent.
    power := 10 raisedTo: drop.
    quotient := coefficient // power.
    remainder := coefficient \\ power.
    half := power // 2.
    (remainder > half or: [remainder = half and: [quotient \\ 2 = 1]]) ifTrue: [
      quotient := quotient + 1.
      quotient printString size > 28 ifTrue: [
        quotient := quotient // 10.
        expMin := expMin + 1]].
    coefficient := quotient.
    exponent := expMin].
  ^ Decimal sign: 1 - aNumber sign coefficient: coefficient exponent: exponent.

"=== the parse of one text ================================================================"

_PBTextGroup class >> tree: aTree
  ^ self basicNew _setTree: aTree.

_PBTextGroup >> _setTree: aTree
  tree := aTree.

_PBTextGroup >> tree
  ^ tree.

"One parse of aString: its code points, the current token (an Array: kind, value, column, the index
 after it), the nesting counter (a one-slot Array: the open parentheses and pending nots on the operator
 stack, proto_db's _nesting), the operand stack and the operator stack ('(' for an open parenthesis).
 Its containers change as the parse goes; the instance variables are set once."
_PBTextParse class >> text: aString
  ^ self basicNew _setCodes: (aString asArray collect: [:ch | ch asInteger]) text: aString
    token: (Array new: 4) nesting: (Array with: 0) operands: OrderedCollection new operators: OrderedCollection new.

_PBTextParse >> _setCodes: anArray text: aString token: aToken nesting: aCounter operands: anOperands operators: anOperators
  codes := anArray.
  text := aString.
  token := aToken.
  nesting := aCounter.
  operands := anOperands.
  operators := anOperators.
  token at: 4 put: 1.
  self _advance.

"The open parentheses and pending nots on the operator stack."
_PBTextParse >> _nesting
  ^ nesting at: 1.

_PBTextParse >> _nesting: anInteger
  nesting at: 1 put: anInteger.

_PBTextParse >> _advance
  | next |
  next := PBExpressionText _tokenIn: codes text: text from: (token at: 4).
  1 to: 4 do: [:k | token at: k put: (next at: k)].

_PBTextParse >> _kind
  ^ token at: 1.

_PBTextParse >> _value
  ^ token at: 2.

_PBTextParse >> _column
  ^ token at: 3.

_PBTextParse >> _is: aKind value: aValue
  ^ self _kind == aKind and: [self _value = aValue].

_PBTextParse >> _tree: anOperand
  ^ (anOperand isKindOf: _PBTextGroup) ifTrue: [anOperand tree] ifFalse: [anOperand].

_PBTextParse >> _refuseHere: anExpected
  | found |
  (self _kind == #name and: [(PBUnicodeClasses isKeyword: self _value) and: [(#('and' 'or' 'not') includes: self _value) not]])
    ifTrue: [PBExpressionText _refuse: self _column message: (PBExpressionText _repr: self _value) , ' is not in the expression subset'].
  found := self _kind == #end ifTrue: ['the end of the text'] ifFalse: [PBExpressionText _repr: self _value].
  ^ PBExpressionText _refuse: self _column message: 'expected ' , anExpected , ', found ' , found.

"The binary operator at the current token, or nil."
_PBTextParse >> _binary
  self _kind == #name ifTrue: [
    (self _value = 'or' or: [self _value = 'and']) ifTrue: [^ self _value].
    (self _value = 'in' or: [self _value = 'is']) ifTrue: [self _refuseHere: 'an operator']].
  (self _kind == #op and: [(PBExpressionText _precedenceOf: self _value) notNil]) ifTrue: [^ self _value].
  ^ nil.

_PBTextParse >> _push: anOperator
  (anOperator = '(' or: [anOperator = 'not']) ifTrue: [
    self _nesting >= PBExpressionText maxExpressionDepth ifTrue: [
      PBExpressionText _refuse: self _column message: 'the text nests deeper than MAX_EXPRESSION_DEPTH ('
        , PBExpressionText maxExpressionDepth printString , ') parentheses and ''not''s'].
    self _nesting: self _nesting + 1].
  operators addLast: anOperator.

"Applies the operator on top of the stack to its operands; answers it. An and (or) whose left operand
 is an and (or) built at this level gains the right operand: a and b and c is one node."
_PBTextParse >> _reduce
  | op right left |
  op := operators removeLast.
  op = 'not' ifTrue: [
    self _nesting: self _nesting - 1.
    operands addLast: { 'not'. self _tree: operands removeLast }.
    ^ op].
  right := self _tree: operands removeLast.
  left := operands removeLast.
  ((op = 'and' or: [op = 'or']) and: [(left isKindOf: _PBTextGroup) not and: [left first = op]])
    ifTrue: [
      left addLast: right.
      operands addLast: left]
    ifFalse: [
      operands addLast: ((op = 'and' or: [op = 'or'])
        ifTrue: [OrderedCollection new add: op; add: (self _tree: left); add: right; yourself]
        ifFalse: [{ op. self _tree: left. right }])].
  ^ op.

_PBTextParse >> parse
  | op done |
  done := false.
  [done] whileFalse: [
    self _operand.
    [(self _is: #op value: ')') and: [operators includes: '(']] whileTrue: [
      [operators last = '('] whileFalse: [self _reduce].
      operators removeLast.
      self _nesting: self _nesting - 1.
      operands addLast: (_PBTextGroup tree: (self _tree: operands removeLast)).
      self _advance].
    op := self _binary.
    op isNil
      ifTrue: [done := true]
      ifFalse: [
        | precedence chained |
        precedence := PBExpressionText _precedenceOf: op.
        chained := false.
        [operators notEmpty and: [operators last ~= '(' and: [(PBExpressionText _precedenceOf: operators last) >= precedence]]]
          whileTrue: [
            | reduced |
            reduced := self _reduce.
            ((PBExpressionText comparisonOperators includes: reduced) and: [PBExpressionText comparisonOperators includes: op])
              ifTrue: [chained := true]].
        chained ifTrue: [PBExpressionText _refuse: self _column message: 'chained comparisons are not in the expression subset'].
        self _push: op.
        self _advance]].
  self _kind == #end ifFalse: [
    self _refuseHere: ((operators includes: '(') ifTrue: [''')'''] ifFalse: ['an operator or the end of the text'])].
  (operators includes: '(') ifTrue: [self _refuseHere: ''')'''].
  [operators isEmpty] whileFalse: [self _reduce].
  ^ self _arrays: (self _tree: operands removeLast).

"Reads the prefix nots and '('s, then one operand, onto the stacks."
_PBTextParse >> _operand
  | prefix kind value column |
  prefix := true.
  [prefix] whileTrue: [
    (self _is: #op value: '(')
      ifTrue: [
        self _push: '('.
        self _advance]
      ifFalse: [
        ((self _is: #name value: 'not') and: [(operators notEmpty and: [operators last ~= '('
            and: [(PBExpressionText _precedenceOf: operators last) > (PBExpressionText _precedenceOf: 'not')]]) not])
          ifTrue: [
            self _push: 'not'.
            self _advance]
          ifFalse: [prefix := false]]].
  kind := self _kind.
  value := self _value.
  column := self _column.
  (#(#int #decimal #str) includes: kind) ifTrue: [
    self _advance.
    ^ operands addLast: { 'const'. value }].
  (self _is: #op value: '-') ifTrue: [
    self _advance.
    (self _kind == #int or: [self _kind == #decimal]) ifFalse: [
      PBExpressionText _refuse: column message: 'a unary ''-'' applies only to a number'].
    operands addLast: { 'const'. PBExpressionText _negated: self _value }.
    ^ self _advance].
  (kind == #name and: [(PBUnicodeClasses isKeyword: value) not]) ifTrue: [
    | steps |
    steps := OrderedCollection with: 'attr' with: value.
    self _advance.
    [self _is: #op value: '.'] whileTrue: [
      | dot |
      dot := self _column.
      self _advance.
      (self _kind ~~ #name or: [PBUnicodeClasses isKeyword: self _value]) ifTrue: [
        PBExpressionText _refuse: dot message: 'a dotted path needs a name after ''.'''].
      steps addLast: self _value.
      self _advance].
    (self _is: #op value: '(') ifTrue: [
      PBExpressionText _refuse: self _column message: 'function calls are not in the expression subset'].
    ^ operands addLast: steps asArray].
  ^ self _refuseHere: 'an operand'.

"aTree with every node an Array: the and and or nodes, built as OrderedCollections so that a chain
 grows in place, are copied into Arrays (an explicit stack: a tree is as deep as its text)."
_PBTextParse >> _arrays: aTree
  | root stack |
  root := (aTree isKindOf: OrderedCollection) ifTrue: [aTree asArray] ifFalse: [aTree].
  stack := OrderedCollection with: root.
  [stack isEmpty] whileFalse: [
    | node |
    node := stack removeLast.
    node first = 'const' ifFalse: [
      2 to: node size do: [:k |
        | child |
        child := node at: k.
        (child isKindOf: OrderedCollection) ifTrue: [
          child := child asArray.
          node at: k put: child].
        (child isKindOf: Array) ifTrue: [stack addLast: child]]]].
  ^ root.

"=== invariant names (descriptors.invariant_name, R279) ===================================="

"The name of an unnamed invariant: 'invariant_' and the first 8 hex digits of the SHA-256 of the
 canonical encoding of aTree (the msgpack bytes of the format's canonical value, PBCodec). An atom in
 the tree is refused, as proto_db refuses it."
PBExpressionText class >> invariantNameOf: aTree
  | bytes |
  bytes := MessagePack encode: (PBCodec toWire: aTree atomRef: [:anAtom |
    PBValidationError signal: 'an expression holds no atoms, not a ' , anAtom class name]).
  ^ 'invariant_' , (bytes sha256 hex asLowercase copyFrom: 1 to: 8).

"PBInvariant nameOf: is the name of an unnamed invariant (invariantNameOf:). declarations.st declares PBInvariant
 again with its instance variables and defines this method again after that declaration: protoST drops a
 class's methods when a declaration changes its superclass (tests/unit/invariant_redeclaration.st)."
PBInvariant class >> nameOf: aTree
  ^ PBExpressionText invariantNameOf: aTree.
