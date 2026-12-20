"-- itemmap.st: PBItemMap, a Dictionary that keeps the order its keys were first put in --

Phase 3 of the rc6 parity programme, Task 8 fix round 1 (decision P3-12). proto_db v2.0.0rc6 builds the items of
its semantic catalog, its composed model and the answers of describe as Python dicts, which keep insertion order,
and that order reaches what rc6 answers (an MCP client reads describe's JSON as rc6 writes it, mcp_server.py:188)
and which failure a check names first (check_model and the composition walk a dict in its order). A PBItemMap is
the Dictionary those items are built in here, so they keep rc6's order:

  - at:put: of a new key appends it; of a present key keeps its place (a Python dict assignment);
  - removeKey: removes it from the order; at:ifAbsentPut: puts through at:put:;
  - keys, keysDo:, keysAndValuesDo:, do:, values, associations and associationsDo: follow the order;
  - copy, collect:, select: and deepCopy answer a PBItemMap in the same order.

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

PBItemMap >> copy
  | out |
  out := PBItemMap new.
  self keysAndValuesDo: [:k :v | out at: k put: v].
  ^ out.

PBItemMap >> species
  ^ PBItemMap.

"The keys of the map aMap in its order: a PBItemMap's or a PBFrozenDict's insertion order; a plain Dictionary,
 which has no order, in code-point order of its keys (a deterministic order, not rc6's)."
PBItemMap class >> keysOf: aMap
  (aMap isKindOf: PBItemMap) ifTrue: [^ aMap keys].
  (aMap isKindOf: PBFrozenDict) ifTrue: [^ aMap keys asArray].
  ^ _PBNames sorted: aMap keys asArray.
