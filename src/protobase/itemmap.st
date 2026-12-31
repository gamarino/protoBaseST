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
Import from: 'protobase/floor'.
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

"The keys of the map aMap in its order: a PBItemMap's, a PBValueItemMap's or a PBFrozenDict's insertion order; a plain Dictionary,
 which has no order, in code-point order of its keys (a deterministic order, not rc6's). A key that is not a String
 (a map a check refuses for it) follows the Strings, in the order of its printString, so that the order is total
 and the check reaches the key to refuse it."
PBItemMap class >> keysOf: aMap
  | texts others |
  (aMap isKindOf: PBItemMap) ifTrue: [^ aMap keys].
  (aMap isKindOf: PBValueItemMap) ifTrue: [^ aMap keys].
  (aMap isKindOf: PBFrozenDict) ifTrue: [^ aMap keys asArray].
  texts := aMap keys asArray select: [:each | each isString].
  others := aMap keys asArray reject: [:each | each isString].
  ^ (_PBNames sorted: texts) , ((Array withAll: others) sorted: [:a :b | a printString <= b printString]).

"=== PBValueItemMap ==========================================================================================

The value form of a PBItemMap (values phases 1-3, Task 13c, decision V-30): an ordered map that never changes, so
that one can be shared by every session and every thread. The verified catalog model is made of them
(PBCatalogModel valueOf:): each map of the model is a PBValueItemMap, each list a ValueSequence, at any depth.

It is a protoST value (Object valueSubclass:, protoST 0.20.0): its two fields are fixed at birth, a ValueMap from
key to value (the lookup, compared as a Dictionary compares keys) and a ValueSequence of the keys in the order they
were first put (rc6's dict order, decision P3-12). Neither makes an entry in protoCore's mutable table.

  - reads: every read selector of PBItemMap, in the same order and with the same answers (at:, at:ifAbsent:,
    includesKey:, keys, values, associations, do:, keysAndValuesDo:, inject:into:, detect:ifNone:, ...); an Array
    or an Association it answers is new at each call, so a caller may change it;
  - collect:, select:, reject:, copy, asDictionary and deepCopy answer a new PBItemMap in the same order, which the
    caller owns and may change (as PBItemMap's answer a new PBItemMap); the receiver never changes;
  - writes: at:put:, at:ifAbsentPut:, add:, addAll:, removeKey:, removeKey:ifAbsent:, remove:, remove:ifAbsent:,
    removeAll and removeAll: signal ModificationForbidden and change nothing; any other mutator of a Dictionary is
    not understood;
  - = is true for another PBValueItemMap of the same size with an = value at each key (the order is not compared,
    as Python's dict equality does not compare it); a PBValueItemMap is never equal to a Dictionary, as protoST's
    ValueMap is not (a reader that compares a model map with a Dictionary converts one side first). hash agrees.

It is not a Dictionary (isKindOf: Dictionary is false): the predicates that read the model as plain data
(PBCatalogModel _isDict:, PBStatements _isMap:, PBCodec's repr and JSON, PBCatalogItems plain: and copy:) name it
beside Dictionary. The generated constructor _map:_keys: and updates with_map:, with_keys: and withAll: are
protoST's (they answer new values); the engine builds one with on:collect: only."

Object valueSubclass: #PBValueItemMap instanceVariableNames: '_map _keys'.

"A PBValueItemMap of the pairs of the map aMap (a PBItemMap, a PBValueItemMap, a PBFrozenDict or a Dictionary) in its
 order (PBItemMap keysOf:), each value the answer of aBlock to the key and the value."
PBValueItemMap class >> on: aMap collect: aBlock
  | keys map |
  keys := PBItemMap keysOf: aMap.
  map := ValueMap new.
  1 to: keys size do: [:i |
    | k |
    k := keys at: i.
    map := map withAt: k put: (aBlock value: k value: (aMap at: k))].
  ^ self _map: map _keys: (ValueSequence withAll: keys).

"A PBValueItemMap of the pairs of aMap in its order, the values as they are."
PBValueItemMap class >> on: aMap
  ^ self on: aMap collect: [:k :v | v].

"The empty PBValueItemMap."
PBValueItemMap class >> empty
  ^ self _map: ValueMap new _keys: ValueSequence new.

PBValueItemMap >> size
  ^ _keys size.

PBValueItemMap >> isEmpty
  ^ _keys isEmpty.

PBValueItemMap >> notEmpty
  ^ _keys notEmpty.

PBValueItemMap >> isDictionary
  ^ false.

"The value at aKey; an absent key signals KeyNotFound, as Dictionary >> at: does."
"An absent key signals what a PBItemMap's at: signals (KeyNotFound, 'Dictionary>>at: key not found'), not
 ValueMap's text: the model's maps were PBItemMaps before Task 13c, and a refusal a caller reads is unchanged."
PBValueItemMap >> at: aKey
  ^ _map at: aKey ifAbsent: [KeyNotFound signal: 'Dictionary>>at: key not found'].

PBValueItemMap >> at: aKey ifAbsent: aBlock
  ^ _map at: aKey ifAbsent: aBlock.

PBValueItemMap >> at: aKey ifPresent: aBlock
  ^ _map at: aKey ifPresent: aBlock.

PBValueItemMap >> at: aKey ifPresent: aBlock ifAbsent: anAbsentBlock
  ^ _map at: aKey ifPresent: aBlock ifAbsent: anAbsentBlock.

PBValueItemMap >> includesKey: aKey
  ^ _map includesKey: aKey.

"The first key, in the order, whose value is = anObject, else nil (Dictionary >> keyAtValue:)."
PBValueItemMap >> keyAtValue: anObject
  ^ self keyAtValue: anObject ifAbsent: [nil].

PBValueItemMap >> keyAtValue: anObject ifAbsent: aBlock
  _keys do: [:k | (_map at: k) = anObject ifTrue: [^ k]].
  ^ aBlock value.

"The keys in the order, a new Array."
PBValueItemMap >> keys
  ^ _keys asArray.

PBValueItemMap >> keysDo: aBlock
  _keys do: aBlock.

"The values in the order, a new Array."
PBValueItemMap >> values
  ^ (_keys collect: [:k | _map at: k]) asArray.

PBValueItemMap >> valuesDo: aBlock
  _keys do: [:k | aBlock value: (_map at: k)].

PBValueItemMap >> do: aBlock
  _keys do: [:k | aBlock value: (_map at: k)].

PBValueItemMap >> keysAndValuesDo: aBlock
  _keys do: [:k | aBlock value: k value: (_map at: k)].

PBValueItemMap >> associationsDo: aBlock
  _keys do: [:k | aBlock value: k -> (_map at: k)].

"key -> value Associations in the order, a new Array."
PBValueItemMap >> associations
  ^ (_keys collect: [:k | k -> (_map at: k)]) asArray.

"The values in the order, as Pharo's Dictionary asArray answers its values (a new Array)."
PBValueItemMap >> asArray
  ^ self values.

PBValueItemMap >> keysSortedSafely
  ^ self keys asSortedCollection asArray.

PBValueItemMap >> inject: aValue into: aBlock
  ^ self values inject: aValue into: aBlock.

PBValueItemMap >> detect: aBlock
  ^ self values detect: aBlock.

PBValueItemMap >> detect: aBlock ifNone: anExceptionBlock
  ^ self values detect: aBlock ifNone: anExceptionBlock.

PBValueItemMap >> anySatisfy: aBlock
  _keys do: [:k | (aBlock value: (_map at: k)) ifTrue: [^ true]].
  ^ false.

PBValueItemMap >> allSatisfy: aBlock
  _keys do: [:k | (aBlock value: (_map at: k)) ifFalse: [^ false]].
  ^ true.

PBValueItemMap >> noneSatisfy: aBlock
  ^ (self anySatisfy: aBlock) not.

PBValueItemMap >> count: aBlock
  ^ self values count: aBlock.

PBValueItemMap >> includes: anObject
  ^ self values includes: anObject.

PBValueItemMap >> do: aBlock separatedBy: aSeparatorBlock
  self values do: aBlock separatedBy: aSeparatorBlock.

"groupedBy:, flatCollect:, intersection: and difference: answer what a PBItemMap of the same pairs answers (new
 maps and Arrays the caller owns, in the order)."
PBValueItemMap >> groupedBy: aBlock
  ^ self copy groupedBy: aBlock.

PBValueItemMap >> flatCollect: aBlock
  ^ self copy flatCollect: aBlock.

PBValueItemMap >> intersection: aCollection
  ^ self copy intersection: aCollection.

PBValueItemMap >> difference: aCollection
  ^ self copy difference: aCollection.

"The values of the receiver, then those of aCollection, as a new Array (the kernel's concatenation of a Dictionary)."
PBValueItemMap >> , aCollection
  ^ self values , aCollection asArray.

"A new PBItemMap of the receiver's pairs, in the order: a map the caller owns."
PBValueItemMap >> copy
  | out |
  out := PBItemMap new.
  _keys do: [:k | out at: k put: (_map at: k)].
  ^ out.

PBValueItemMap >> shallowCopy
  ^ self copy.

PBValueItemMap >> asDictionary
  ^ self copy.

"A new PBItemMap of the pairs, each value its deepCopy, in the order."
PBValueItemMap >> deepCopy
  | out |
  out := PBItemMap new.
  _keys do: [:k | out at: k put: (_map at: k) deepCopy].
  ^ out.

"A new PBItemMap from each key to aBlock's answer for its value, in the order (as PBItemMap >> collect:)."
PBValueItemMap >> collect: aBlock
  | out |
  out := PBItemMap new.
  _keys do: [:k | out at: k put: (aBlock value: (_map at: k))].
  ^ out.

PBValueItemMap >> select: aBlock
  | out |
  out := PBItemMap new.
  _keys do: [:k | | v | v := _map at: k. (aBlock value: v) ifTrue: [out at: k put: v]].
  ^ out.

PBValueItemMap >> reject: aBlock
  ^ self select: [:v | (aBlock value: v) not].

PBValueItemMap >> = anObject
  anObject == self ifTrue: [^ true].
  (anObject isClassObject not and: [anObject class == PBValueItemMap]) ifFalse: [^ false].
  ^ anObject _hasMap: _map.

PBValueItemMap >> _hasMap: aValueMap
  ^ _map = aValueMap.

PBValueItemMap >> hash
  ^ _map hash.

PBValueItemMap >> printOn: aStream
  aStream nextPutAll: 'a PBValueItemMap('.
  1 to: _keys size do: [:i |
    | k |
    k := _keys at: i.
    i > 1 ifTrue: [aStream nextPut: $ ].
    aStream print: k; nextPutAll: '->'; print: (_map at: k)].
  aStream nextPut: $).

"The refusal of the mutator aSelector: a PBValueItemMap is a value."
PBValueItemMap >> _refuse: aSelector
  ^ ModificationForbidden signal: 'a PBValueItemMap is a value: ' , aSelector
    , ' cannot change it; send copy for a PBItemMap of its pairs'.

PBValueItemMap >> at: aKey put: aValue
  ^ self _refuse: 'at:put:'.

PBValueItemMap >> at: aKey ifAbsentPut: aBlock
  ^ self _refuse: 'at:ifAbsentPut:'.

PBValueItemMap >> add: anAssociation
  ^ self _refuse: 'add:'.

PBValueItemMap >> addAll: aCollection
  ^ self _refuse: 'addAll:'.

PBValueItemMap >> removeKey: aKey
  ^ self _refuse: 'removeKey:'.

PBValueItemMap >> removeKey: aKey ifAbsent: aBlock
  ^ self _refuse: 'removeKey:ifAbsent:'.

PBValueItemMap >> remove: anObject
  ^ self _refuse: 'remove:'.

PBValueItemMap >> remove: anObject ifAbsent: aBlock
  ^ self _refuse: 'remove:ifAbsent:'.

PBValueItemMap >> removeAll
  ^ self _refuse: 'removeAll'.

PBValueItemMap >> removeAll: aCollection
  ^ self _refuse: 'removeAll:'.
