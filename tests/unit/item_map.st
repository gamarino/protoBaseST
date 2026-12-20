"EXPECT: ok 48"
"PBItemMap keeps the order its keys were first put in through every enumerating selector (decision P3-12, Task 8
 fix round 2). protoST's iteration primitives read a built-in Dictionary's hash store directly, so a selector that
 PBItemMap does not override would answer in hash order: each selector the class header lists is checked here over
 keys whose insertion order is neither their code-point order nor the order the hash store gives them (the
 first check states that the store's order differs, so the others are not met by chance)."
Import from: 'protobase'.
Import from: '_check'.

| c m keys values seen native |
c := Check new.
keys := #('zeta' 'alpha' 'mu' 'beta' 'omega' 'delta' 'kappa' 'eta').
values := #(1 2 3 4 5 6 7 8).
m := PBItemMap new.
keys doWithIndex: [:k :i | m at: k put: i].
native := Dictionary new.
keys doWithIndex: [:k :i | native at: k put: i].
c that: 'the hash store of a plain Dictionary holds these keys in another order'
  is: (native keys asArray = keys or: [native keys asArray = (_PBNames sorted: keys)]) equals: false.

"--- at:put: and removal ---"
c that: 'keys in insertion order' is: m keys equals: keys.
c that: 'at:put: of a present key keeps its place'
  is: (m copy at: 'zeta' put: 9; yourself) keys equals: keys.
c that: 'removeKey: drops the key from the order'
  is: (m copy removeKey: 'mu'; yourself) keys equals: #('zeta' 'alpha' 'beta' 'omega' 'delta' 'kappa' 'eta').
c that: 'a removed key put again goes last'
  is: (m copy removeKey: 'zeta'; at: 'zeta' put: 1; yourself) keys
  equals: #('alpha' 'mu' 'beta' 'omega' 'delta' 'kappa' 'eta' 'zeta').
c that: 'at:ifAbsentPut: appends' is: (m copy at: 'aa' ifAbsentPut: [0]; yourself) keys last equals: 'aa'.
c that: 'removeAll empties the order' is: (m copy removeAll; yourself) keys equals: #().
c that: 'withAll: keeps the order of its associations'
  is: (PBItemMap withAll: { 'b' -> 1. 'a' -> 2 }) keys equals: #('b' 'a').

"--- the enumerating selectors ---"
seen := [:aBlock | | out | out := OrderedCollection new. aBlock value: out. out asArray].
c that: 'keysDo:' is: (seen value: [:o | m keysDo: [:k | o add: k]]) equals: keys.
c that: 'keysAndValuesDo:' is: (seen value: [:o | m keysAndValuesDo: [:k :v | o add: v]]) equals: values.
c that: 'associations' is: (m associations collect: [:a | a key]) equals: keys.
c that: 'associationsDo:' is: (seen value: [:o | m associationsDo: [:a | o add: a key]]) equals: keys.
c that: 'do:' is: (seen value: [:o | m do: [:v | o add: v]]) equals: values.
c that: 'valuesDo:' is: (seen value: [:o | m valuesDo: [:v | o add: v]]) equals: values.
c that: 'values' is: m values equals: values.
c that: 'asArray (the values)' is: m asArray equals: values.
c that: 'inject:into:' is: (m inject: #() into: [:a :v | a , { v }]) equals: values.
c that: 'detect: answers the first in the order' is: (m detect: [:v | v > 2]) equals: 3.
c that: 'detect:ifNone:' is: (m detect: [:v | v odd] ifNone: [0]) equals: 1.
c that: 'anySatisfy: visits in the order' is: (seen value: [:o | m anySatisfy: [:v | o add: v. false]]) equals: values.
c that: 'allSatisfy: visits in the order' is: (seen value: [:o | m allSatisfy: [:v | o add: v. true]]) equals: values.
c that: 'noneSatisfy: visits in the order' is: (seen value: [:o | m noneSatisfy: [:v | o add: v. false]]) equals: values.
c that: 'count: visits in the order' is: (seen value: [:o | m count: [:v | o add: v. true]]) equals: values.
c that: 'includes:' is: { m includes: 3. m includes: 'zeta' } equals: { true. false }.
c that: 'do:separatedBy:' is: (seen value: [:o | m do: [:v | o add: v] separatedBy: [o add: 0]])
  equals: #(1 0 2 0 3 0 4 0 5 0 6 0 7 0 8).
c that: 'the concatenation' is: m , #(9) equals: #(1 2 3 4 5 6 7 8 9).
c that: 'anyOne answers the first' is: m anyOne equals: 1.
c that: 'fold: and reduce:' is: { m fold: [:a :b | b]. m reduce: [:a :b | a] } equals: #(8 1).
c that: 'sum: and detectSum:' is: { m sum: [:v | v]. m detectSum: [:v | v] } equals: #(36 36).
c that: 'detectMax: and detectMin:' is: { m detectMax: [:v | v \\ 4]. m detectMin: [:v | v \\ 4] } equals: #(3 4).
c that: 'max, min, max: and min:' is: { m max. m min. m max: [:v | v negated]. m min: [:v | v negated] }
  equals: #(8 1 -1 -8).
c that: 'asOrderedCollection' is: m asOrderedCollection asArray equals: values.
c that: 'asSet, asBag and asSortedCollection hold every value'
  is: { m asSet size. m asBag size. m asSortedCollection asArray } equals: { 8. 8. values }.
c that: 'sorted and sorted:' is: { m sorted. m sorted: [:a :b | a >= b] } equals: { values. values reversed }.
c that: 'keysSortedSafely' is: m keysSortedSafely equals: (_PBNames sorted: keys).
c that: 'keyAtValue: answers the first key in the order'
  is: ((PBItemMap withAll: { 'zeta' -> 1. 'alpha' -> 1. 'mu' -> 1 }) keyAtValue: 1) equals: 'zeta'.
c that: 'collect: keeps the order in a PBItemMap'
  is: { (m collect: [:v | v * 2]) class. (m collect: [:v | v * 2]) keys } equals: { PBItemMap. keys }.
c that: 'select: and reject: keep the order'
  is: { (m select: [:v | v odd]) keys. (m reject: [:v | v odd]) keys }
  equals: #(#('zeta' 'mu' 'omega' 'kappa') #('alpha' 'beta' 'delta' 'eta')).
c that: 'copyWithout: and difference: keep the order'
  is: { (m copyWithout: 3) keys. (m difference: #(1)) keys }
  equals: #(#('zeta' 'alpha' 'beta' 'omega' 'delta' 'kappa' 'eta') #('alpha' 'mu' 'beta' 'omega' 'delta' 'kappa' 'eta')).
c that: 'union: holds the values' is: (m union: #(9)) size equals: 9.
c that: 'intersection: keeps the order' is: (m intersection: #(3 2 99)) keys equals: #('alpha' 'mu').
c that: 'groupedBy: groups in the order'
  is: { (m groupedBy: [:v | v odd]) keys. (m groupedBy: [:v | v odd]) values } equals: #(#(true false) #(#(1 3 5 7) #(2 4 6 8))).
c that: 'flatCollect:' is: (m flatCollect: [:v | { v. v }]) equals: #(1 1 2 2 3 3 4 4 5 5 6 6 7 7 8 8).
c that: 'copy, deepCopy and asDictionary keep the order in a PBItemMap'
  is: { m copy keys. m deepCopy keys. m asDictionary keys. m asDictionary class } equals: { keys. keys. keys. PBItemMap }.
c that: 'printString writes the entries in the order'
  is: m printString
  equals: 'a PBItemMap(''zeta''->1 ''alpha''->2 ''mu''->3 ''beta''->4 ''omega''->5 ''delta''->6 ''kappa''->7 ''eta''->8)'.
c that: 'keysOf: reads a PBItemMap in its order, a plain Dictionary in code-point order'
  is: { PBItemMap keysOf: m. PBItemMap keysOf: native } equals: { keys. _PBNames sorted: keys }.
c that: 'keysOf: orders a plain Dictionary''s other keys after its Strings, by their printString'
  is: (PBItemMap keysOf: (Dictionary new at: 2 put: 0; at: 'b' put: 0; at: #(1) put: 0; at: 'a' put: 0; yourself))
  equals: { 'a'. 'b'. #(1). 2 }.
c that: 'equality ignores the order, as a Python dict''s does'
  is: m = (PBItemMap withAll: (m associations reverse)) equals: true.

c report displayNl.
