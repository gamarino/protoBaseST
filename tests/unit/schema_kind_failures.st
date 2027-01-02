"EXPECT: ok 6"
"The kind walk's failures (finding 12a M7 of the phase-3 final review): rc6's term_kind and period_refusal
 (proto_db/semantic/kinds.py :213, :233) read only TypeError, KeyError, IndexError and AttributeError as 'the
 catalog does not say' (None). Here PBSchema's walk is made to fail on a marked term: a message not understood, a
 missing key, an index out of range and a plain Error answer nil, as rc6's do; a corruption, which rc6 would let
 propagate, passes; a period refusal is still the refusal's text."

Import from: 'protobase'.
Import from: '_check'.

"The walk, made to fail by the term it is given."
PBSchema >> _kindOf: aNode type: aTypeName active: anActive
  aNode = 'mnu' ifTrue: [^ nil frobnicateTheKind].
  aNode = 'key' ifTrue: [^ Dictionary new at: 'absent'].
  aNode = 'index' ifTrue: [^ #() at: 3].
  aNode = 'type' ifTrue: [^ 3 + 'a'].
  aNode = 'corrupt' ifTrue: [^ PBCorruptionError signal: 'damaged'].
  ^ 'int'.
PBSchema >> _kindOf: aNode type: aTypeName active: anActive periods: isPeriods
  aNode = 'period' ifTrue: [^ PBPeriodRefusal signal: 'no period here'].
  ^ self _kindOf: aNode type: aTypeName active: anActive.

| c schema caught |
c := Check new.
schema := PBSchema model: nil registry: nil _retiredBy: nil _closed: nil.
c that: 'the failures rc6 reads as None answer nil'
  is: (#('mnu' 'key' 'index' 'type') collect: [:each | schema termKind: each type: 'x'])
  equals: #(nil nil nil nil).
c that: 'a term the walk reads answers its kind' is: (schema termKind: 'ok' type: 'x') equals: 'int'.
caught := [schema termKind: 'corrupt' type: 'x'. nil] on: PBCorruptionError do: [:e | e return: e].
c that: 'a corruption in termKind: passes' isTrue: caught notNil.
caught := [schema periodRefusal: 'corrupt' type: 'x'. nil] on: PBCorruptionError do: [:e | e return: e].
c that: 'a corruption in periodRefusal: passes' isTrue: caught notNil.
c that: 'a period refusal is its text' is: (schema periodRefusal: 'period' type: 'x') equals: 'no period here'.
c that: 'the failures rc6 reads as None answer no period refusal'
  is: (#('mnu' 'key' 'index' 'type') collect: [:each | schema periodRefusal: each type: 'x']) equals: #(nil nil nil nil).
c report displayNl.
