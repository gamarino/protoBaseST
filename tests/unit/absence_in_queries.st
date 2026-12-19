"EXPECT: absence in queries ok (23 checks)"
"A record whose indexed field holds UNKNOWN or NO_VALUE (D83), as the record `held` of the vector space
 unknown/space does (tax_id UNKNOWN, score NO_VALUE): the key path reads it as MISSING (keyspec.py
 extract), so an index plan and a scan agree. Every comparison, 'in', between and the truth tests exclude it;
 only '?N' (a MISSING key) matches it, exactly as proto_db's Term.matches does (terms.py: the presence test
 comes first, and its key is MISSING). A comparison operand that is UNKNOWN or NO_VALUE is refused with
 terms.py _operand's text. The records are built in memory; the same record read from the version-8 space unknown/space, through
 PBFileStorage, is queried in tests/conformance/rc6_formats_read.st (isNone matches it, eq: 'x' does not)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_queries'.

| c held plain other rows t run scan eq range terms index |
c := Check new.
held := PBObject withAll: { 'n' -> 3. 'tax_id' -> PBUnknown default. 'score' -> PBNoValue default }.
plain := PBObject withAll: { 'n' -> 2. 'tax_id' -> 'x'. 'score' -> 5 }.
other := PBObject withAll: { 'n' -> 1. 'tax_id' -> 'y'. 'score' -> 7 }.
rows := { held. plain. other }.
t := [:path :op :v | PBTerm path: path op: op value: v].
scan := [:aTerm | QData scan: rows where: [:e | aTerm matches: e]].
run := [:anIndex :aTerm | QData bagOf: (anIndex plan: aTerm) execute].
c that: 'the key of UNKNOWN is MISSING' is: ((PBKeySpec path: 'tax_id') extract: held) == PBMissing default equals: true.
c that: 'the key of NO_VALUE is MISSING' is: ((PBKeySpec path: 'score') extract: held) == PBMissing default equals: true.
c that: 'an extractor answering UNKNOWN is MISSING' is: [
  PBKeySpec registerExtractor: 'absence_probe' block: [:e | PBUnknown default] version: nil.
  (PBKeySpec extractor: 'absence_probe') extract: held] value == PBMissing default equals: true.
"The scan: held matches nothing but ?N."
terms := {
  (PBField path: 'tax_id') eq: 'x'. (PBField path: 'tax_id') ne: 'x'. (PBField path: 'tax_id') < 'z'.
  (PBField path: 'tax_id') >= 'a'. t value: 'tax_id' value: 'in' value: #('x' 'y').
  t value: 'tax_id' value: 'between[]' value: #('a' 'z'). t value: 'score' value: '==' value: 5.
  t value: 'score' value: '!=' value: 5. PBTerm path: 'tax_id' op: '?T'. PBTerm path: 'tax_id' op: '?!T' }.
c that: 'no comparison, in, between or truth test matches the UNKNOWN or NO_VALUE record'
  is: (terms select: [:term | term matches: held]) size equals: 0.
c that: 'eq, ne and isNone over tax_id (the scan)'
  is: { ((PBField path: 'tax_id') eq: 'x') matches: held. ((PBField path: 'tax_id') ne: 'x') matches: held.
    (PBField path: 'tax_id') isNone matches: held. (PBField path: 'tax_id') notNone matches: held }
  equals: #(false false true false).
c that: 'the other rows keep their answers' is: { ((PBField path: 'tax_id') eq: 'x') matches: plain.
    ((PBField path: 'tax_id') ne: 'x') matches: plain. ((PBField path: 'tax_id') ne: 'x') matches: other }
  equals: #(true false true).
"An equality and a range index over the same records answer what the scan answers."
eq := (PBEqualityIndex name: 'by_tax' path: 'tax_id') build: rows.
range := (PBRangeIndex name: 'by_score' path: 'score') build: rows.
index := [:aTerm | (aTerm path = 'score') ifTrue: [range] ifFalse: [eq]].
{ (PBField path: 'tax_id') eq: 'x'. (PBField path: 'tax_id') ne: 'x'. (PBField path: 'tax_id') isNone.
  (PBField path: 'tax_id') notNone. t value: 'tax_id' value: 'in' value: #('x' 'y').
  t value: 'score' value: '<' value: 9. t value: 'score' value: '!=' value: 5.
  t value: 'score' value: 'between[]' value: #(1 9). (PBField path: 'score') isNone } do: [:aTerm |
  c that: 'the plan answers what the scan answers: ' , aTerm describe printString
    is: (run value: (index value: aTerm) value: aTerm) equals: (scan value: aTerm)].
c that: 'a plan on the UNKNOWN record: ?N finds it' is: (run value: eq value: (PBField path: 'tax_id') isNone) size equals: 1.
"Operands."
{ PBUnknown default. PBNoValue default } do: [:v |
  c that: 'operand ' , v printString , ' of ==' signals: PBValidationError
    containing: 'needs an orderable value other than MISSING, UNKNOWN or NO_VALUE, not ' , (PBCodec _pyLeafRepr: v)
    during: [t value: 'tax_id' value: '==' value: v].
  c that: 'operand ' , v printString , ' in an in list' signals: PBValidationError during: [
    t value: 'tax_id' value: 'in' value: { 'a'. v }].
  c that: 'operand ' , v printString , ' of between' signals: PBValidationError during: [
    t value: 'tax_id' value: 'between[]' value: { v. v }]].
c that: 'operand MISSING keeps its refusal, with the rc6 text' signals: PBValidationError
  containing: 'other than MISSING, UNKNOWN or NO_VALUE' during: [t value: 'x' value: '==' value: PBMissing default].
| report |
report := c report.
report = 'failed'
  ifTrue: [report displayNl]
  ifFalse: [('absence in queries ok (' , (report copyFrom: 4 to: report size) , ' checks)') displayNl].
