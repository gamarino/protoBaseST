"EXPECT: ok 8"
"The delta validation decides as the full validation does (phase 4, Task 10; rc6 _verify_delta, R65): with
 the space's verifyDelta on (PBDatabase >> verifyDelta:), every delta validation is checked against a full
 validation of the same root under the root, and a difference (a conflict against none, or another unit or
 text) fails the commit with PBUnexpectedError. 2000 seeded pairs: a transaction reads and writes at random
 (keys of a Dictionary, a HashDictionary, a list's elements, scalar roots, cells, the root and cell names;
 roots and cells added and removed, a collection root replaced and removed),
 then, after its pre-pass and before its commit is queued (DeltaSpace before:, rc6 before_lock_step), a
 concurrent transaction commits random writes; the first commit is then validated by the diff R0 -> R1.
 Checks: no mismatch, every pair checked (the space's trace counts the verified delta validations), both
 outcomes occurred (so the generator reaches conflicts and clean commits alike), and the key-form change of
 review focus 4: a key read as 10, then removed and set again as 10.0 by a concurrent commit, is no conflict
 when the value is the same and a conflict on the read key when it is not, with the delta and the full
 validation alike (probed on rc6: tests/conformance rows R65; the stored key is 10.0 afterwards)."
Import from: 'protobase'.
Import from: '_check'.

PBObjectSpace subclass: #DeltaSpace instanceVariableNames: 'pending'.
DeltaSpace >> before: aBlock
  pending isNil ifTrue: [pending := Atom on: nil].
  pending swap: [:old | aBlock].
DeltaSpace >> _commitEntry: anEntry
  | action |
  (anEntry transaction notNil and: [pending notNil]) ifTrue: [
    action := nil.
    pending swap: [:old | action := old. nil].
    action isNil ifFalse: [action value]].
  ^ super _commitEntry: anEntry.

Object subclass: #Draw.
Draw class >> from: aRandom between: lo and: hi
  ^ lo + (aRandom next * (hi - lo + 1)) truncated.

| c base space db rng pick reads writes pairs mismatches checked conflicts clean other t outcome verified
  focus key |
c := Check new.
base := FileSystem temp / ('pbst-delta-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
space := DeltaSpace storage: (PBFileStorage path: (base / 'pairs') pathString) lockTimeout: 600000.
db := space newDatabase: 'db'.
db verifyDelta: true.
db newTransactionDo: [:x | | d h l |
  d := x newDictionary. h := x newHashDictionary. l := x newList.
  0 to: 9 do: [:i | d := d setAt: 'k' , i printString value: i. h := h setAt: 'h' , i printString value: i].
  0 to: 4 do: [:i | l := l appendLast: i].
  x setRootObject: 'd' value: d. x setRootObject: 'h' value: h. x setRootObject: 'l' value: l.
  0 to: 2 do: [:i | x setRootObject: 'o' , i printString value: i. x newMutable: 'c' , i printString value: i]].
rng := Random seed: 20261223.
pick := [:lo :hi | Draw from: rng between: lo and: hi].
"A read of the transaction aTx, drawn."
reads := {
  [:x | (x getRootObject: 'd') getAt: 'k' , (pick value: 0 value: 11) printString default: nil].
  [:x | (x getRootObject: 'd') has: 'k' , (pick value: 0 value: 11) printString].
  [:x | (x getRootObject: 'h') ifNotNil: [:h | h getAt: 'h' , (pick value: 0 value: 11) printString default: nil]].
  [:x | (x getRootObject: 'l') size].
  [:x | x getRootObject: 'o' , (pick value: 0 value: 3) printString].
  [:x | x getMutable: 'c' , (pick value: 0 value: 3) printString].
  [:x | x rootNames].
  [:x | x mutableNames] }.
"A write, drawn: as the transaction's own write and as the concurrent one."
writes := {
  [:x | x setRootObject: 'd' value: ((x getRootObject: 'd') setAt: 'k' , (pick value: 0 value: 11) printString value: (pick value: 0 value: 3))].
  [:x | | d k | d := x getRootObject: 'd'. k := 'k' , (pick value: 0 value: 11) printString.
    x setRootObject: 'd' value: ((d has: k) ifTrue: [d removeAt: k] ifFalse: [d setAt: k value: 0])].
  [:x | x setRootObject: 'h' value: (((x getRootObject: 'h') ifNil: [x newHashDictionary])
    setAt: 'h' , (pick value: 0 value: 11) printString value: (pick value: 0 value: 3))].
  [:x | x setRootObject: 'l' value: ((x getRootObject: 'l') appendLast: (pick value: 0 value: 3))].
  [:x | x setRootObject: 'o' , (pick value: 0 value: 3) printString value: (pick value: 0 value: 3)].
  [:x | | n | n := 'c' , (pick value: 0 value: 3) printString.
    (x getMutable: n) isNil
      ifTrue: [x newMutable: n value: (pick value: 0 value: 3)]
      ifFalse: [x setMutable: n value: (pick value: 0 value: 3)]].
  [:x | x setRootObject: 'w' , (pick value: 0 value: 5) printString value: 1].
  [:x | | n | n := 'o' , (pick value: 0 value: 3) printString.
    (x getRootObject: n) isNil
      ifTrue: [x setRootObject: n value: 0]
      ifFalse: [x removeRootObject: n]].
  [:x | | n | n := 'c' , (pick value: 0 value: 3) printString.
    (x getMutable: n) isNil
      ifTrue: [x newMutable: n value: 0]
      ifFalse: [x removeMutable: n]].
  [:x | (x getRootObject: 'h') isNil
      ifTrue: [x setRootObject: 'h' value: (x newHashDictionary setAt: 'h1' value: 1)]
      ifFalse: [x removeRootObject: 'h']] }.
pairs := 2000.
mismatches := OrderedCollection new.
checked := 0. conflicts := 0. clean := 0. other := OrderedCollection new.
1 to: pairs do: [:i |
  t := db newTransaction.
  (pick value: 1 value: 4) timesRepeat: [(reads at: (pick value: 1 value: reads size)) value: t].
  (writes at: (pick value: 1 value: writes size)) value: t.
  space before: [db newTransactionDo: [:x |
    (pick value: 1 value: 3) timesRepeat: [(writes at: (pick value: 1 value: writes size)) value: x]]].
  space _traceCommits: true.
  outcome := [t commit. #clean]
    on: PBConflictError do: [:e | e return: #conflict]
    on: PBUnexpectedError do: [:e | e return: { i. e messageText }].
  outcome == #clean ifTrue: [clean := clean + 1].
  outcome == #conflict ifTrue: [conflicts := conflicts + 1].
  outcome isArray ifTrue: [mismatches add: outcome].
  verified := space _commitTrace count: [:ev | ev first == #verified].
  checked := checked + verified.
  space _traceCommits: false].
c that: '2000 seeded pairs, delta validation verified against the full one: no mismatch'
  is: mismatches asArray equals: #().
c that: 'every pair was validated by the diff and verified' is: checked equals: pairs.
c that: 'the pairs reach both outcomes'
  is: { conflicts > 100. clean > 100. conflicts + clean } equals: { true. true. pairs }.
space close.

"Review focus 4: { the case. where the concurrent commit lands } -> outcome (nil: no conflict), and the
 key stored afterwards; mirrors the rc6 probe (same value, another value, a has: read; before the
 pre-pass: the full validation; between pre-pass and queue: the delta one)."
focus := [:case :stage | | s d0 r out after |
  s := DeltaSpace storage: (PBFileStorage path: (base / (case , stage)) pathString) lockTimeout: 600000.
  d0 := s newDatabase: 'db'.
  d0 verifyDelta: true.
  d0 newTransactionDo: [:x | x setRootObject: 'd' value: ((x newDictionary setAt: 10 value: 'v') setAt: 11 value: 'w')].
  t := d0 newTransaction.
  r := case = 'has' ifTrue: [(t getRootObject: 'd') has: 10] ifFalse: [(t getRootObject: 'd') getAt: 10].
  t setRootObject: 'x' value: 1.
  key := [d0 newTransactionDo: [:x |
    x setRootObject: 'd' value: (((x getRootObject: 'd') removeAt: 10) setAt: 10.0 value: (case = 'value' ifTrue: ['other'] ifFalse: ['v']))]].
  stage = 'full' ifTrue: [key value] ifFalse: [s before: key].
  s _traceCommits: true.
  out := [t commit. nil] on: PBConflictError do: [:e | e return: e unit].
  after := OrderedCollection new.
  d0 newTransactionDo: [:x | (x getRootObject: 'd') keysAndValuesDo: [:k :v | after add: { k class == Float. v }]].
  verified := s _commitTrace count: [:ev | ev first == #verified].
  s close.
  { r. out. after asArray. verified }].
c that: 'focus 4: the same value under 10.0 is no conflict (full validation)' is: (focus value: 'same' value: 'full')
  equals: { 'v'. nil. #(#(true 'v') #(false 'w')). 0 }.
c that: 'focus 4: the same value under 10.0 is no conflict (delta validation, verified)' is: (focus value: 'same' value: 'delta')
  equals: { 'v'. nil. #(#(true 'v') #(false 'w')). 1 }.
c that: 'focus 4: another value under 10.0 conflicts on the read key (full validation)' is: (focus value: 'value' value: 'full')
  equals: { 'v'. PBUnit kind: #key root: 'd' key: 10 index: nil. #(#(true 'other') #(false 'w')). 0 }.
c that: 'focus 4: another value under 10.0 conflicts on the read key (delta validation, verified)' is: (focus value: 'value' value: 'delta')
  equals: { 'v'. PBUnit kind: #key root: 'd' key: 10 index: nil. #(#(true 'other') #(false 'w')). 1 }.
c that: 'focus 4: a has: read is no conflict (full and delta)'
  is: { (focus value: 'has' value: 'full') copyFrom: 1 to: 2. (focus value: 'has' value: 'delta') copyFrom: 1 to: 2 }
  equals: #(#(true nil) #(true nil)).
c report displayNl.
