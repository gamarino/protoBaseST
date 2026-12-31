"EXPECT: ok 30"
"PBTypeRegistry writerTag: (decision V-3, site S10): a pin of every answer and of every refusal text,
 and of the corruption text of nameOfTag: that the refusal quotes."
Import from: 'protobase'.
Import from: '_check'.

PBAtom subclass: #PinnedInvoice.
PinnedInvoice class >> typeName
  ^ 'acme.pins.Invoice'.
PinnedInvoice class >> typeAliases
  ^ #('acme.pins.LegacyInvoice' 'pins.make.<locals>.Invoice').

"The grammar predicate before S10 made it one scan (subStrings: and allSatisfy:), the oracle of
 the differential below."
Object subclass: #OracleGrammar.
OracleGrammar class >> isValidName: aName
  | parts |
  (aName isString and: [aName isSymbol not]) ifFalse: [^ false].
  (aName isEmpty or: [aName first = $. or: [aName last = $.]]) ifTrue: [^ false].
  parts := aName subStrings: '.'.
  parts size >= 2 ifFalse: [^ false].
  (aName occurrencesOf: $.) = (parts size - 1) ifFalse: [^ false].
  ^ parts allSatisfy: [:part | self isIdentifier: part].
OracleGrammar class >> isIdentifier: aString
  | first |
  aString isEmpty ifTrue: [^ false].
  first := aString first asInteger.
  ((first between: 65 and: 90) or: [(first between: 97 and: 122) or: [first = 95]]) ifFalse: [^ false].
  ^ aString allSatisfy: [:ch |
    | c |
    c := ch asInteger.
    (c between: 65 and: 90) or: [(c between: 97 and: 122) or: [(c between: 48 and: 57) or: [c = 95]]]].

Object subclass: #Texts.
"The text of the refusal of writerTag: aTag, or what it answered."
Texts class >> writer: aTag
  ^ [(PBTypeRegistry writerTag: aTag) printString] on: PBValidationError do: [:e | e messageText].
"The same for nameOfTag:."
Texts class >> reader: aTag
  ^ [(PBTypeRegistry nameOfTag: aTag) printString] on: PBCorruptionError do: [:e | e messageText].

| c symbol aliases texts previous next |
c := Check new.
PBTypeRegistry register: PinnedInvoice.
symbol := 'acme.pins.a_symbol_tag' asSymbol.
c that: 'the symbol is a Symbol' isTrue: symbol isSymbol.

"Refusals: a malformed tag quotes the corruption text of nameOfTag:."
{ 40. -1. true. false. nil. 1.5. symbol. '' } do: [:tag |
  c that: 'writerTag: ' , tag printString
    is: (Texts writer: tag)
    equals: 'PBTypeRegistry: cannot write the type tag ' , tag printString
      , ': PBTypeRegistry: malformed atom type tag ' , tag printString.
  c that: 'nameOfTag: ' , tag printString
    is: (Texts reader: tag)
    equals: 'PBTypeRegistry: malformed atom type tag ' , tag printString].

"Refusals: a name every reader refuses."
{ 'bad'. 'a..b'. 'proto_db.nonexistent.X' } do: [:tag |
  c that: 'writerTag: ' , tag
    is: (Texts writer: tag)
    equals: 'PBTypeRegistry: cannot write the type name ' , tag printString
      , ', which every reader refuses (outside the grammar, or an unknown proto_db. name)'].

"Answers."
aliases := (0 to: PBTypeRegistry builtinCount - 1) asArray.
c that: 'every built-in alias is itself'
  is: (aliases reject: [:alias | (PBTypeRegistry writerTag: alias) == alias]) equals: #().
c that: 'every built-in name is its alias'
  is: (aliases reject: [:alias | (PBTypeRegistry writerTag: (PBTypeRegistry builtinNames at: alias + 1)) == alias])
  equals: #().
c that: 'a registered name' is: (PBTypeRegistry writerTag: 'acme.pins.Invoice') equals: 'acme.pins.Invoice'.
c that: 'an alias of a registered class' is: (PBTypeRegistry writerTag: 'acme.pins.LegacyInvoice') equals: 'acme.pins.Invoice'.
c that: 'a <locals> alias' is: (PBTypeRegistry writerTag: 'pins.make.<locals>.Invoice') equals: 'acme.pins.Invoice'.
c that: 'an unknown application name' is: (PBTypeRegistry writerTag: 'polyglot.pins.Order') equals: 'polyglot.pins.Order'.
"nameOfTagOrNil: answers what nameOfTag: answers, and nil exactly where nameOfTag: signals."
c that: 'nameOfTagOrNil: of a malformed tag'
  is: ({ 40. -1. true. false. nil. 1.5. symbol. '' } reject: [:tag | (PBTypeRegistry nameOfTagOrNil: tag) isNil])
  equals: #().
c that: 'nameOfTagOrNil: of a readable tag'
  is: ({ 0. 39. 'bad'. 'acme.pins.LegacyInvoice'. 'polyglot.pins.Order'. 'proto_db.nonexistent.X' }
    reject: [:tag | (PBTypeRegistry nameOfTagOrNil: tag) = (PBTypeRegistry nameOfTag: tag)])
  equals: #().

"isValidName: against the oracle: every text of up to four characters of an alphabet that holds
 each class of the grammar, and what is not a String."
texts := OrderedCollection new.
texts add: ''.
previous := #('').
1 to: 4 do: [:length |
  next := OrderedCollection new.
  previous do: [:head |
    #('a' 'Z' '_' '0' '9' '.' '-' ' ') do: [:ch | next add: head , ch]].
  next add: 'a', (String with: (Character value: 233)).
  texts addAll: next.
  previous := next].
"Non-ASCII beside a dot, and the characters next to each range of the grammar."
{ String with: (Character value: 233) } do: [:e |
  texts addAll: { 'a.' , e. e , '.a'. 'a.' , e , 'b' }].
#('@' '[' '`' '{' '/' ':') do: [:ch |
  texts addAll: { 'a.b' , ch. ch , '.a'. 'a.' , ch. 'a.' , ch , 'b' }].
texts addAll: { 'acme.sales.Order'. 'a.b.c.d'. 'acme..Order'. symbol. nil. 7. true }.
c that: 'isValidName: differential, inputs' isTrue: texts size > 4000.
c that: 'isValidName: differential'
  is: (texts reject: [:each | (PBTypeRegistry isValidName: each) = (OracleGrammar isValidName: each)]) asArray
  equals: #().
c report displayNl.
