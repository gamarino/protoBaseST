"_rc6refusal.st: an rc6 refusal compared to protoBaseST's with decision P3-5's two mappings, as
 tests/interop/compare_semantic.py compares them (a helper: the runner never runs files whose name starts with _).

  Rc6Refusal differenceOf: anError from: aRefusal
      nil when the signalled anError is rc6's refusal aRefusal ({'class': rc6's class name, 'text': str(e)}), else
      what differs. (a) The class: anError's class must be the counterpart of rc6's, as the class comment in
      src/protobase/errors.st names it ('Counterpart of ProtoBase <class>.'), never a mechanical renaming. (b) The
      text: whole, rc6's text or, when a row of tests/interop/rc6_refusal_texts.tsv matches rc6's whole text, that
      row's protoBaseST text with each placeholder (${1} to ${9}, any non-empty text on one line) the text its
      namesake matched. Two rows that match one text are an error of the file, never a pass.
  Rc6Refusal counterpartOf: aClass       the rc6 class name aClass's comment names, or nil
  Rc6Refusal expectedText: anRc6Text     the text protoBaseST must give for anRc6Text

 The file's own rules (a header, three fields, a ruling, no equal texts, the same placeholders on both sides, no
 adjacent placeholders) are compare_semantic.py's to enforce; it reads the same file. The paths are relative to
 tests/unit, where the runner runs a unit test."

Object subclass: #Rc6Refusal.

Rc6Refusal class >> textsPath
  ^ '../interop/rc6_refusal_texts.tsv'.

Rc6Refusal class >> counterpartOf: aClass
  | comment |
  comment := aClass comment.
  comment isNil ifTrue: [^ nil].
  #('Counterpart of ProtoBase ' 'Counterpart of proto_db ') do: [:marker |
    | at end |
    at := comment findString: marker.
    at > 0 ifTrue: [
      at := at + marker size.
      end := at.
      [end <= comment size and: [(comment at: end) isLetter or: [(comment at: end) isDigit or: [(comment at: end) = $_]]]]
        whileTrue: [end := end + 1].
      ^ comment copyFrom: at to: end - 1]].
  ^ nil.

"The rows of the refusal-text file: { rc6 pieces. protoBaseST text } each, the pieces alternating literal text and
 placeholder names ('1' to '9'), literal first; none when the file does not exist."
Rc6Refusal class >> rows
  | file out header |
  file := self textsPath asFileReference.
  file exists ifFalse: [^ #()].
  out := OrderedCollection new.
  header := nil.
  (file contents subStrings: (String with: Character lf)) do: [:line |
    (line isEmpty or: [line first = $#]) ifFalse: [
      header isNil
        ifTrue: [header := line]
        ifFalse: [
          | fields |
          fields := line subStrings: (String with: Character tab).
          out add: { self piecesOf: (fields at: 1). fields at: 2 }]]].
  ^ out asArray.

"aText split at its placeholders: literal, name, literal, ..., literal (a literal may be empty)."
Rc6Refusal class >> piecesOf: aText
  | out start i |
  out := OrderedCollection new.
  start := 1.
  i := 1.
  [i <= (aText size - 3)] whileTrue: [
    ((aText at: i) = $$ and: [(aText at: i + 1) = ${ and: [(aText at: i + 2) isDigit and: [(aText at: i + 3) = $}]]])
      ifTrue: [
        out add: (aText copyFrom: start to: i - 1); add: (String with: (aText at: i + 2)).
        i := i + 4.
        start := i]
      ifFalse: [i := i + 1]].
  out add: (aText copyFrom: start to: aText size).
  ^ out asArray.

"The bindings (name -> text) under which aPieces match the whole of aText from aPosition on, or nil; a
 placeholder matches the shortest non-empty text on one line that lets the rest match (the comparator's
 non-greedy pattern)."
Rc6Refusal class >> match: aText pieces: aPieces at: anIndex from: aPosition bindings: aBindings
  | piece |
  anIndex > aPieces size ifTrue: [^ aPosition = (aText size + 1) ifTrue: [aBindings] ifFalse: [nil]].
  piece := aPieces at: anIndex.
  anIndex odd ifTrue: [
    (aPosition + piece size - 1 <= aText size
        and: [(aText copyFrom: aPosition to: aPosition + piece size - 1) = piece]) ifFalse: [^ nil].
    ^ self match: aText pieces: aPieces at: anIndex + 1 from: aPosition + piece size bindings: aBindings].
  aPosition to: aText size do: [:end |
    | found bindings |
    (aText at: end) = Character lf ifTrue: [^ nil].
    bindings := aBindings copy.
    bindings at: piece put: (aText copyFrom: aPosition to: end).
    found := self match: aText pieces: aPieces at: anIndex + 1 from: end + 1 bindings: bindings.
    found isNil ifFalse: [^ found]].
  ^ nil.

Rc6Refusal class >> expectedText: anRc6Text
  | found |
  found := OrderedCollection new.
  self rows do: [:row |
    | bindings |
    bindings := self match: anRc6Text pieces: row first at: 1 from: 1 bindings: Dictionary new.
    bindings isNil ifFalse: [found add: { bindings. row last }]].
  found isEmpty ifTrue: [^ anRc6Text].
  found size > 1 ifTrue: [^ PBUnexpectedError signal: 'rc6_refusal_texts.tsv: two rows match the rc6 text ' , anRc6Text printString].
  ^ self fill: found first last with: found first first.

Rc6Refusal class >> fill: aText with: aBindings
  | pieces out |
  pieces := self piecesOf: aText.
  out := WriteStream on: String new.
  pieces doWithIndex: [:piece :i |
    out nextPutAll: (i odd ifTrue: [piece] ifFalse: [aBindings at: piece])].
  ^ out contents.

Rc6Refusal class >> differenceOf: anError from: aRefusal
  | counterpart expected |
  counterpart := self counterpartOf: anError class.
  counterpart = (aRefusal at: 'class') ifFalse: [
    ^ 'rc6 refuses ' , (aRefusal at: 'class') , ', protoBaseST ' , anError class name , ' (counterpart '
      , counterpart printString , '): ' , anError messageText].
  expected := self expectedText: (aRefusal at: 'text').
  anError messageText = expected ifFalse: [
    ^ 'rc6 says ' , (aRefusal at: 'text') printString , ' (protoBaseST must say ' , expected printString
      , '), protoBaseST says ' , anError messageText printString].
  ^ nil.

"nil when aBlock signals rc6's refusal aRefusal, else what differs (no error, or another one)."
Rc6Refusal class >> differenceDuring: aBlock from: aRefusal
  ^ [aBlock value. 'rc6 refuses ' , (aRefusal at: 'class') , ': ' , (aRefusal at: 'text') , '; protoBaseST answers']
    on: Error do: [:e | e return: (self differenceOf: e from: aRefusal)].
