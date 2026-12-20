"-- itemmap.st: PBItemMap, a Dictionary that keeps the order its keys were first put in --

Phase 3 of the rc6 parity programme, Task 8 fix round 1 (decision P3-12). proto_db v2.0.0rc6 builds the items of
its semantic catalog, its composed model and the answers of describe as Python dicts, which keep insertion order,
and that order reaches what rc6 answers (an MCP client reads describe's JSON as rc6 writes it, mcp_server.py:188)
and which failure a check names first (check_model and the composition walk a dict in its order). A PBItemMap is
the Dictionary those items are built in here, so they keep rc6's order:

  - at:put: of a new key appends it; of a present key keeps its place (a Python dict assignment);
  - removeKey: removes it from the order; at:ifAbsentPut: puts through at:put:;
  - every enumerating selector follows the order. protoST's iteration primitives (inject:into:, detect:,
    anySatisfy:, asArray, valuesDo:, ...) read a built-in Dictionary's hash store directly, so each is overridden
    here over the order: keys, keysDo:, keysAndValuesDo:, associations, associationsDo:, do:, valuesDo:, values,
    asArray, inject:into:, detect:, detect:ifNone:, anySatisfy:, allSatisfy:, count:, includes:,
    do:separatedBy:, the concatenation (,), groupedBy:, flatCollect:, intersection: and asDictionary. The selectors the kernel
    writes over do:, keysAndValuesDo:, detect:ifNone: or inject:into: (collect:, select:, reject:, keyAtValue:,
    anyOne, noneSatisfy:, includesAll:, includesAny:, fold:, reduce:, sum:, detectMax:, detectMin:, detectSum:,
    max, min, max:, min:, asOrderedCollection, asSet, asBag, asSortedCollection, sorted, sorted:,
    keysSortedSafely, copyWithout:, difference:, union:, deepCopy, removeAll, printOn: and
    printString) follow it through them; tests/unit/item_map.st checks each of them;
  - copy, collect:, select:, reject: and deepCopy answer a PBItemMap in the same order.

No selector is left in hash order. Inherited from Collection and not overridden, because they are not a
Dictionary's protocol (they add or remove an element, not an entry, and fail on any Dictionary): copyWith:,
removeAll: and removeAllSuchThat:; atRandom picks an element at random, so it has no order to keep.

It is a Dictionary (isKindOf: Dictionary, and = compares contents only, as Python's dict equality does), so every
reader of items reads it unchanged. A transient working structure, like the Dictionaries it replaces: it is never
stored (the catalog's stored records keep their own order)."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.

Dictionary subclass: #PBItemMap instanceVariableNames: 'order'.

PBItemMap class >> new
  ^ super new _initOrder.

"A PBItemMap of anArrayOfAssociations, in their order."
PBItemMap class >> withAll: anArrayOfAssociations
  | out |
  out := self new.
  anArrayOfAssociations do: [:each | out at: each key put: each value].
  ^ out.

PBItemMap >> _initOrder
  order := OrderedCollection new.

PBItemMap >> at: aKey put: aValue
  (self includesKey: aKey) ifFalse: [order add: aKey].
  ^ super at: aKey put: aValue.

PBItemMap >> at: aKey ifAbsentPut: aBlock
  (self includesKey: aKey) ifTrue: [^ self at: aKey].
  ^ self at: aKey put: aBlock value.

PBItemMap >> removeKey: aKey ifAbsent: aBlock
  (self includesKey: aKey) ifFalse: [^ aBlock value].
  order remove: aKey.
  ^ super removeKey: aKey.

PBItemMap >> removeKey: aKey
  ^ self removeKey: aKey ifAbsent: [KeyNotFound signal: 'key not found'].

PBItemMap >> keys
  ^ order asArray.

PBItemMap >> keysDo: aBlock
  order asArray do: aBlock.

PBItemMap >> keysAndValuesDo: aBlock
  order asArray do: [:k | aBlock value: k value: (self at: k)].

PBItemMap >> associationsDo: aBlock
  order asArray do: [:k | aBlock value: k -> (self at: k)].

PBItemMap >> associations
  ^ order asArray collect: [:k | k -> (self at: k)].

PBItemMap >> do: aBlock
  order asArray do: [:k | aBlock value: (self at: k)].

PBItemMap >> values
  ^ order asArray collect: [:k | self at: k].

PBItemMap >> valuesDo: aBlock
  order asArray do: [:k | aBlock value: (self at: k)].

"The values in the order, as Pharo's Dictionary asArray answers its values."
PBItemMap >> asArray
  ^ self values.

PBItemMap >> inject: aValue into: aBlock
  ^ self values inject: aValue into: aBlock.

PBItemMap >> detect: aBlock
  ^ self values detect: aBlock.

PBItemMap >> detect: aBlock ifNone: anExceptionBlock
  ^ self values detect: aBlock ifNone: anExceptionBlock.

PBItemMap >> anySatisfy: aBlock
  ^ self values anySatisfy: aBlock.

PBItemMap >> allSatisfy: aBlock
  ^ self values allSatisfy: aBlock.

PBItemMap >> count: aBlock
  ^ self values count: aBlock.

PBItemMap >> includes: anObject
  ^ self values includes: anObject.

PBItemMap >> do: aBlock separatedBy: aSeparatorBlock
  self values do: aBlock separatedBy: aSeparatorBlock.

"The values of the receiver, then those of aCollection, as an Array (the kernel's concatenation of a Dictionary)."
PBItemMap >> , aCollection
  ^ self values , aCollection asArray.

"A PBItemMap from each value of aBlock, in the order the values first produce it, to an Array of the values that
 produce it, in the order."
PBItemMap >> groupedBy: aBlock
  | groups |
  groups := PBItemMap new.
  self do: [:each | (groups at: (aBlock value: each) ifAbsentPut: [OrderedCollection new]) add: each].
  ^ groups collect: [:each | each asArray].

"The collections aBlock answers for each value, concatenated in the order, as an Array."
PBItemMap >> flatCollect: aBlock
  | out |
  out := OrderedCollection new.
  self do: [:each | out addAll: (aBlock value: each)].
  ^ out asArray.

PBItemMap >> asDictionary
  ^ self copy.

"The entries whose value aCollection includes, in the order (as difference: answers the others)."
PBItemMap >> intersection: aCollection
  ^ self select: [:each | aCollection includes: each].

PBItemMap >> copy
  | out |
  out := PBItemMap new.
  self keysAndValuesDo: [:k :v | out at: k put: v].
  ^ out.

PBItemMap >> species
  ^ PBItemMap.

"The keys of the map aMap in its order: a PBItemMap's or a PBFrozenDict's insertion order; a plain Dictionary,
 which has no order, in code-point order of its keys (a deterministic order, not rc6's). A key that is not a String
 (a map a check refuses for it) follows the Strings, in the order of its printString, so that the order is total
 and the check reaches the key to refuse it."
PBItemMap class >> keysOf: aMap
  | texts others |
  (aMap isKindOf: PBItemMap) ifTrue: [^ aMap keys].
  (aMap isKindOf: PBFrozenDict) ifTrue: [^ aMap keys asArray].
  texts := aMap keys asArray select: [:each | each isString].
  others := aMap keys asArray reject: [:each | each isString].
  ^ (_PBNames sorted: texts) , ((Array withAll: others) sorted: [:a :b | a printString <= b printString]).
