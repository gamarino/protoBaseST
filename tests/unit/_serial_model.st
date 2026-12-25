"_serial_model.st: the serial model of a database for the serializability checker (a helper: the runner never
 runs files whose name starts with _). The port of proto_db's tests/support/serial_model.py at v2.0.0rc6 (spec
 section 12 item 2; phase 4, Task 16).

 A program is an Array of SerialOp. The same program runs two ways:
   SerialExecutor >> execute: aProgram in: aTransaction   runs it in a real PBTransaction and answers the
                                                          value each operation read (nil for a write);
   SerialModel >> run: aProgram                           runs it on an in-memory replica of the roots, cells
                                                          and collections, with the serial semantics of rc6
                                                          spec sections 5 and 6, and answers what it reads.
 SerialChecker check: replays the committed programs in commit order (the database version each one
 published, PBTransaction >> committedVersion) on the model: every value a committed program read, and the
 final state, must be what the serial execution gives. A transaction that published nothing (R23) is checked
 against the state of the version it read.

 A root's kind ('object' or a collection kind) is part of the state, not of its name: root_reset draws a kind,
 obj_set writes an object over a collection and a creating collection write (d_set, s_add, cs_add, l_append)
 a collection over an object, so a linked collection write meets concurrent class changes (R12). Every
 operation looks at the root's current kind; one that does not apply reads { 'kind'. aKind } and writes
 nothing. Model contents: a dictionary a Dictionary key -> value, a Set a Dictionary element -> true, a
 CountedSet a Dictionary element -> count, a List an OrderedCollection; an object a Dictionary of attributes.
 A List operation on a position outside the list (PBValidationError) reads 'out of range' and writes nothing.

 Every Dictionary and HashDictionary the model builds carries the PBEqualityIndex 'by_group' over the
 extractor 'serial.group' (value // 25: four groups over the values 0 to 99) and the PBRangeIndex 'by_value'
 over the value (rc6 with_indexes): x_eq and x_in read the sorted values of the groups they name (#indexGroup,
 R28), x_range the values in [low, high] (a range of index keys, R67), w_after the keys after a key (a window,
 keysAfter:do: left after the count) and w_window one value at an offset (the planner's limit and offset
 window, R68). SerialIndexes counts the extractor's calls and those made with the space root held (P-C: none).

 Differences from serial_model.py, each with its decision (docs/decisions.md P4-88 to P4-91):
   - no RepeatedKeysDictionary root and no r_* operation: protoBaseST keeps that class read only (P4-10);
   - Python's random module is not available: the programs are drawn with protoST's Random through
     SerialRandom, whose draws mirror rc6's calls (choice, randint, randrange, random, sample), so the seeded
     programs are of rc6's distribution but not rc6's own; the deterministic exposure floors are re-measured;
   - a key is a String 'k0' to 'k5', a value an Integer 0 to 99 (rc6's StateNames), so = tells them apart."

Import from: 'protobase'.

"=== an operation ============================================================="

Object subclass: #SerialOp instanceVariableNames: 'kind target key value'.

SerialOp class >> kind: aKind target: aTarget key: aKey value: aValue
  ^ self basicNew setKind: aKind target: aTarget key: aKey value: aValue.

SerialOp class >> kind: aKind
  ^ self kind: aKind target: nil key: nil value: nil.

SerialOp >> setKind: aKind target: aTarget key: aKey value: aValue
  kind := aKind.
  target := aTarget.
  key := aKey.
  value := aValue.

SerialOp >> kind
  ^ kind.

SerialOp >> target
  ^ target.

SerialOp >> key
  ^ key.

SerialOp >> value
  ^ value.

SerialOp >> printOn: aStream
  aStream nextPutAll: 'Op('; nextPutAll: kind.
  target isNil ifFalse: [aStream nextPutAll: ', '; print: target].
  (key isNil and: [value isNil]) ifFalse: [aStream nextPutAll: ', '; print: key; nextPutAll: ', '; print: value].
  aStream nextPutAll: ')'.

"=== the operation set ========================================================"

Object subclass: #SerialOps.

SerialOps class >> object
  ^ 'object'.

SerialOps class >> outOfRange
  ^ 'out of range'.

"The collection kinds, by class (rc6 COLLECTIONS without RepeatedKeysDictionary, P4-10)."
SerialOps class >> collections
  ^ #('Dictionary' 'HashDictionary' 'Set' 'CountedSet' 'List').

SerialOps class >> kinds
  ^ { self object } , self collections.

SerialOps class >> dictionaries
  ^ #('Dictionary' 'HashDictionary').

SerialOps class >> positional
  ^ #('Dictionary').

SerialOps class >> rootOps
  ^ #('root_get' 'root_names' 'root_remove' 'root_reset').

SerialOps class >> objectOps
  ^ #('obj_get' 'obj_set').

SerialOps class >> dictionaryOps
  ^ #('d_get' 'd_has' 'd_set' 'd_remove' 'd_len' 'd_items' 'd_key_at' 'd_pos').

SerialOps class >> cellOps
  ^ #('c_get' 'c_put' 'c_inc' 'c_remove' 'c_names').

SerialOps class >> dictionaryAndCellOps
  ^ self rootOps , self objectOps , self dictionaryOps , self cellOps.

SerialOps class >> setOps
  ^ #('s_has' 's_add' 's_remove' 's_union' 's_difference' 's_intersection' 's_len').

SerialOps class >> countedSetOps
  ^ #('cs_count' 'cs_has' 'cs_add' 'cs_remove' 'cs_items').

SerialOps class >> listOps
  ^ #('l_get' 'l_get_neg' 'l_set' 'l_append' 'l_extend' 'l_insert' 'l_remove' 'l_len').

SerialOps class >> lookupOps
  ^ #('x_eq' 'x_in').

SerialOps class >> rangeOps
  ^ #('x_range' 'w_after' 'w_window').

SerialOps class >> persistOps
  ^ #('p_copy' 'p_nest' 'p_wrap').

SerialOps class >> allOps
  ^ self dictionaryAndCellOps , self setOps , self countedSetOps , self listOps , self lookupOps , self rangeOps
    , self persistOps.

"The collection kinds operation aKind acts on (the first is its home), or nil (root, object and cell
 operations); rc6 _FAMILIES by prefix."
SerialOps class >> familyOf: aKind
  (aKind beginsWith: 'd_') ifTrue: [^ self dictionaries].
  (aKind beginsWith: 's_') ifTrue: [^ #('Set')].
  (aKind beginsWith: 'cs_') ifTrue: [^ #('CountedSet')].
  (aKind beginsWith: 'l_') ifTrue: [^ #('List')].
  (aKind beginsWith: 'x_') ifTrue: [^ self dictionaries].
  (aKind beginsWith: 'w_') ifTrue: [^ self positional].
  ^ nil.

"Operations that write a collection through its linked copy when the root holds one (rc6 _COLLECTION_WRITES)."
SerialOps class >> collectionWrites
  ^ #('d_set' 'd_remove' 's_add' 's_remove' 's_union' 's_difference' 's_intersection' 'cs_add' 'cs_remove'
    'l_set' 'l_append' 'l_extend' 'l_insert' 'l_remove').

SerialOps class >> multi
  ^ #('s_union' 's_difference' 's_intersection' 'l_extend').

SerialOps class >> keyless
  ^ #('root_get' 'root_remove' 'd_len' 'd_items' 's_len' 'cs_items' 'l_len').

SerialOps class >> untargeted
  ^ #('root_names' 'c_names').

"The index constants (rc6 GROUP_WIDTH, GROUPS, RANGE_WIDTH, W_AFTER_COUNTS, W_WINDOW_OFFSETS,
 LIST_POSITIONS, NEGATIVE_DEPTH)."
SerialOps class >> groupWidth
  ^ 25.

SerialOps class >> groups
  ^ 4.

SerialOps class >> groupOf: aValue
  ^ aValue // self groupWidth.

SerialOps class >> listPositions
  ^ 6.

SerialOps class >> negativeDepth
  ^ 3.

SerialOps class >> wAfterCounts
  ^ { 1. 2. nil }.

SerialOps class >> wrapCell: aKey
  ^ 'wrap-' , aKey.

"=== the names the programs act on ==========================================="

"rc6 StateNames: root name -> home kind (the kind it starts with, and the kind a collection write creates on
 an absent or object root), in draw order; the keys (also the object attributes); the cells; the values."
Object subclass: #SerialNames instanceVariableNames: 'roots keys cells values'.

SerialNames class >> roots: anArrayOfAssociations keys: aKeys cells: aCells
  ^ self basicNew setRoots: anArrayOfAssociations keys: aKeys cells: aCells values: (0 to: 99) asArray.

SerialNames >> setRoots: anArrayOfAssociations keys: aKeys cells: aCells values: aValues
  roots := anArrayOfAssociations.
  keys := aKeys.
  cells := aCells.
  values := aValues.

SerialNames >> roots
  ^ roots.

SerialNames >> rootNames
  ^ roots collect: [:each | each key].

SerialNames >> keys
  ^ keys.

SerialNames >> cells
  ^ cells.

SerialNames >> values
  ^ values.

SerialNames >> homeOf: aRoot
  ^ (roots detect: [:each | each key = aRoot]) value.

"The collection kind a write of aFamily creates on aRoot when it holds no collection (rc6 collection_home)."
SerialNames >> collectionHome: aRoot family: aFamily
  | kind |
  kind := self homeOf: aRoot.
  ^ (aFamily includes: kind) ifTrue: [kind] ifFalse: [aFamily first].

SerialNames >> printOn: aStream
  aStream nextPutAll: 'SerialNames(roots '; print: self rootNames; nextPutAll: ', keys '; print: keys;
    nextPutAll: ', cells '; print: cells; nextPutAll: ')'.

"=== the seeded draws ========================================================="

"rc6's random.Random calls over protoST's Random: random (a Float in [0, 1)), randint (inclusive), randrange,
 choice and sample."
Object subclass: #SerialRandom instanceVariableNames: 'random'.

SerialRandom class >> seed: anInteger
  ^ self basicNew setRandom: (Random seed: anInteger).

SerialRandom >> setRandom: aRandom
  random := aRandom.

SerialRandom >> random
  ^ random next.

SerialRandom >> randint: lo to: hi
  ^ lo + (random next * (hi - lo + 1)) truncated.

SerialRandom >> randrange: n
  ^ (random next * n) truncated.

SerialRandom >> choice: anArray
  ^ anArray at: (self randrange: anArray size) + 1.

"anInteger distinct elements of anArray, in draw order (rc6 sample)."
SerialRandom >> sample: anArray count: anInteger
  | pool out |
  pool := OrderedCollection new.
  pool addAll: anArray.
  out := OrderedCollection new.
  anInteger timesRepeat: [| i |
    i := (self randrange: pool size) + 1.
    out addLast: (pool at: i).
    pool removeAt: i].
  ^ out asArray.

"=== program generation (rc6 random_program, _draw) ==========================="

Object subclass: #SerialPrograms.

SerialPrograms class >> drawable: aKind names: aNames
  (SerialOps untargeted includes: aKind) ifTrue: [^ true].
  (SerialOps cellOps includes: aKind) ifTrue: [^ aNames cells notEmpty].
  ^ aNames roots notEmpty and: [aNames keys notEmpty].

"A program of 1 to aMax operations drawn from aMix with aRandom. An Error for an unknown kind, or when no kind
 of aMix has a target in aNames (no cell for the cell operations, no root or key for the others)."
SerialPrograms class >> random: aRandom names: aNames mix: aMix max: aMax
  | unknown drawable |
  unknown := aMix reject: [:kind | SerialOps allOps includes: kind].
  unknown isEmpty ifFalse: [^ Error new signal: 'Unknown operation kinds ' , unknown printString].
  drawable := aMix select: [:kind | self drawable: kind names: aNames].
  drawable isEmpty ifTrue: [^ Error new signal: 'No operation of ' , aMix printString , ' has a target in ' , aNames printString].
  ^ (1 to: (aRandom randint: 1 to: aMax)) asArray collect: [:i | self draw: (aRandom choice: drawable) with: aRandom names: aNames].

SerialPrograms class >> random: aRandom names: aNames mix: aMix
  ^ self random: aRandom names: aNames mix: aMix max: 6.

SerialPrograms class >> draw: aKind with: rng names: names
  | roots family homes target key value |
  (SerialOps untargeted includes: aKind) ifTrue: [^ SerialOp kind: aKind].
  (SerialOps cellOps includes: aKind) ifTrue: [| cell |
    cell := rng choice: names cells.
    ^ SerialOp kind: aKind target: cell key: nil value: (aKind = 'c_put' ifTrue: [rng choice: names values] ifFalse: [nil])].
  roots := names rootNames.
  family := SerialOps familyOf: aKind.
  homes := roots select: [:name | family notNil and: [family includes: (names homeOf: name)]].
  "A family operation mostly targets a root of its family, sometimes any root (class changes)."
  target := rng choice: ((homes notEmpty and: [rng random < 0.8]) ifTrue: [homes] ifFalse: [roots]).
  key := rng choice: names keys.
  value := rng choice: names values.
  aKind = 'root_reset' ifTrue: [| chosen items |
    chosen := rng sample: names keys count: (rng randint: 0 to: names keys size).
    items := chosen collect: [:k | { k. rng choice: names values }].
    ^ SerialOp kind: aKind target: target key: (rng choice: SerialOps kinds)
      value: (items asArray sort: [:a :b | a first <= b first])].
  (SerialOps keyless includes: aKind) ifTrue: [^ SerialOp kind: aKind target: target key: nil value: nil].
  aKind = 'd_key_at' ifTrue: [^ SerialOp kind: aKind target: target key: (rng randrange: names keys size) value: nil].
  aKind = 'l_extend' ifTrue: [
    ^ SerialOp kind: aKind target: target key: nil
      value: ((1 to: (rng randint: 0 to: 3)) asArray collect: [:i | rng choice: names values])].
  (SerialOps multi includes: aKind) ifTrue: [
    ^ SerialOp kind: aKind target: target key: nil
      value: ((rng sample: names keys count: (rng randint: 0 to: 3)) sort: [:a :b | a <= b])].
  (#('l_get' 'l_remove') includes: aKind) ifTrue: [
    ^ SerialOp kind: aKind target: target key: (rng randrange: SerialOps listPositions) value: nil].
  aKind = 'l_get_neg' ifTrue: [
    ^ SerialOp kind: aKind target: target key: (rng randint: 1 to: SerialOps negativeDepth) negated value: nil].
  (#('l_set' 'l_insert') includes: aKind) ifTrue: [
    ^ SerialOp kind: aKind target: target key: (rng randrange: SerialOps listPositions) value: value].
  aKind = 'l_append' ifTrue: [^ SerialOp kind: aKind target: target key: nil value: value].
  aKind = 'x_eq' ifTrue: [^ SerialOp kind: aKind target: target key: (rng randrange: SerialOps groups) value: nil].
  aKind = 'x_in' ifTrue: [
    ^ SerialOp kind: aKind target: target
      key: ((rng sample: (0 to: SerialOps groups - 1) asArray count: (rng randint: 1 to: 2)) sort: [:a :b | a <= b]) value: nil].
  aKind = 'x_range' ifTrue: [| low |
    low := rng choice: names values.
    ^ SerialOp kind: aKind target: target key: { low. low + (rng randint: 3 to: 20) } value: nil].
  aKind = 'w_after' ifTrue: [^ SerialOp kind: aKind target: target key: key value: (rng choice: SerialOps wAfterCounts)].
  aKind = 'w_window' ifTrue: [^ SerialOp kind: aKind target: target key: (rng choice: #(1)) value: 1].
  aKind = 'p_copy' ifTrue: [| to |
    to := rng choice: roots.
    ^ SerialOp kind: aKind target: target key: to value: (rng random < 0.5 ifTrue: [{ key. value }] ifFalse: [nil])].
  (#('p_nest' 'p_wrap') includes: aKind) ifTrue: [
    ^ SerialOp kind: aKind target: target key: (rng choice: roots) value: key].
  ^ SerialOp kind: aKind target: target key: key value: ((#('obj_set' 'd_set') includes: aKind) ifTrue: [value] ifFalse: [nil]).

"=== values as the checker reads them =========================================="

Object subclass: #SerialValues.

"The kind of a root value (nil when absent)."
SerialValues class >> kindOf: aValue
  | cls |
  aValue isNil ifTrue: [^ nil].
  cls := aValue class.
  cls == PBDictionary ifTrue: [^ 'Dictionary'].
  cls == PBHashDictionary ifTrue: [^ 'HashDictionary'].
  cls == PBSet ifTrue: [^ 'Set'].
  cls == PBCountedSet ifTrue: [^ 'CountedSet'].
  cls == PBList ifTrue: [^ 'List'].
  ^ SerialOps object.

SerialValues class >> isCollectionKind: aKind
  ^ SerialOps collections includes: aKind.

"The sorted Array of { key. value } pairs of a Dictionary."
SerialValues class >> sortedPairs: aDictionary
  | pairs |
  pairs := OrderedCollection new.
  aDictionary keysAndValuesDo: [:k :v | pairs addLast: { k. v }].
  ^ pairs asArray sort: [:a :b | a first <= b first].

"A model content as a comparable value: a Dictionary as its sorted { key. frozen value } pairs, a List as an
 Array (rc6 _frozen)."
SerialValues class >> frozen: aContent
  (aContent isKindOf: Dictionary) ifTrue: [
    ^ (self sortedPairs: aContent) collect: [:pair | { pair first. self frozen: pair last }]].
  (aContent isKindOf: OrderedCollection) ifTrue: [^ aContent asArray].
  ^ aContent.

"What reading a collection of aKind holding the model content aContent from an attribute gives."
SerialValues class >> nested: aKind content: aContent
  ^ { 'nested'. aKind. self frozen: aContent }.

"The model content of a collection value (rc6 content_of)."
SerialValues class >> contentOf: aValue
  | kind out |
  kind := self kindOf: aValue.
  kind = 'List' ifTrue: [
    out := OrderedCollection new.
    aValue do: [:each | out addLast: each].
    ^ out].
  out := Dictionary new.
  kind = 'Set' ifTrue: [aValue do: [:each | out at: each put: true]. ^ out].
  aValue keysAndValuesDo: [:k :v | out at: k put: v].
  ^ out.

"An attribute value as the checker reads it: a collection by its kind and content."
SerialValues class >> read: aValue
  | kind |
  kind := self kindOf: aValue.
  (self isCollectionKind: kind) ifTrue: [^ self nested: kind content: (self contentOf: aValue)].
  ^ aValue.

"A cell value as the checker reads it: a PBTuple p_wrap stored by its parts (a collection by read:)."
SerialValues class >> readCell: aValue
  aValue class == PBTuple ifTrue: [^ aValue asArray collect: [:each | self read: each]].
  ^ aValue.

"The attributes of an object root, sorted, as { name. read value } pairs (values are never nil)."
SerialValues class >> attributesOf: anObject names: aNames
  | out |
  out := OrderedCollection new.
  (aNames keys asArray sort: [:a :b | a <= b]) do: [:k | | v |
    v := anObject at: k.
    v isNil ifFalse: [out addLast: { k. self read: v }]].
  ^ out asArray.

"The model content of a new value of aKind built from anItems (key -> value), as fresh:kind:items: builds it
 (rc6 fresh_content)."
SerialValues class >> freshContent: aKind items: anItems
  | out |
  aKind = 'List' ifTrue: [
    out := OrderedCollection new.
    (self sortedPairs: anItems) do: [:pair | out addLast: pair last].
    ^ out].
  out := Dictionary new.
  anItems keysAndValuesDo: [:k :v |
    aKind = 'Set' ifTrue: [out at: k put: true] ifFalse: [
    aKind = 'CountedSet' ifTrue: [out at: k put: v \\ 3 + 1] ifFalse: [out at: k put: v]]].
  ^ out.

"=== the indexes every dictionary carries ====================================="

"The extractor 'serial.group' (value // 25), registered once per process like rc6's register_extractor, and
 the counts of its calls: an Atom over { calls. calls with the space root held } (P-C: the second stays 0)."
Object subclass: #SerialIndexes.

SerialIndexes class >> extractorName
  ^ 'serial.group'.

SerialIndexes class >> register: aCounter
  PBKeySpec registerExtractor: self extractorName block: [:v |
    aCounter swap: [:c | { c first + 1. c last + (PBRootHeld isHeld ifTrue: [1] ifFalse: [0]) }].
    SerialOps groupOf: v] version: nil.

SerialIndexes class >> with: aCollection
  ^ (aCollection addIndex: (PBEqualityIndex name: 'by_group' keySpec: (PBKeySpec extractor: self extractorName)))
    addIndex: (PBRangeIndex name: 'by_value' keySpec: PBKeySpec element).

"A new value of aKind holding anItems (see SerialValues freshContent:items:), not linked to any root (R11)."
SerialIndexes class >> fresh: aTransaction kind: aKind items: anItems
  | collection pairs |
  pairs := SerialValues sortedPairs: anItems.
  aKind = SerialOps object ifTrue: [^ aTransaction newObject: (pairs collect: [:p | p first -> p last])].
  aKind = 'List' ifTrue: [^ aTransaction newList extend: (pairs collect: [:p | p last])].
  aKind = 'Set' ifTrue: [^ pairs inject: aTransaction newSet into: [:acc :p | acc add: p first]].
  aKind = 'CountedSet' ifTrue: [
    collection := aTransaction newCountedSet.
    pairs do: [:p | (p last \\ 3 + 1) timesRepeat: [collection := collection add: p first]].
    ^ collection].
  collection := aKind = 'Dictionary' ifTrue: [aTransaction newDictionary] ifFalse: [aTransaction newHashDictionary].
  pairs do: [:p | collection := collection setAt: p first value: p last].
  ^ self with: collection.

"=== the real execution (rc6 execute and the _real_* functions) ==============="

"Runs programs in real transactions. Each executor counts the range reads by operation kind (rc6
 range_reads: { reads that recorded a range. reads that recorded none }); one per actor, merged after."
Object subclass: #SerialExecutor instanceVariableNames: 'names rangeReads'.

SerialExecutor class >> names: aNames
  ^ self basicNew setNames: aNames.

SerialExecutor >> setNames: aNames
  names := aNames.
  rangeReads := Dictionary new.

SerialExecutor >> rangeReads
  ^ rangeReads.

"The value each operation of aProgram reads in aTransaction (nil for a write)."
SerialExecutor >> execute: aProgram in: aTransaction
  ^ aProgram collect: [:op | self perform: ('real_' , op kind , ':in:') asSymbol with: op with: aTransaction].

"{ the root value. the marker }: the marker is what the operation reads when the root does not hold one of
 aKinds (nil when absent, { 'kind'. kind } otherwise), else nil (rc6 _collection)."
SerialExecutor >> collection: anOp in: tx kinds: aKinds
  | d kind |
  d := tx getRootObject: anOp target.
  kind := SerialValues kindOf: d.
  kind isNil ifTrue: [^ { nil. nil }].
  (aKinds includes: kind) ifFalse: [^ { nil. { 'kind'. kind } }].
  ^ { d. nil }.

SerialExecutor >> countRange: aKind in: tx before: anInteger
  | counts |
  counts := rangeReads at: aKind ifAbsent: [#(0 0)].
  rangeReads at: aKind put: (tx _readLog ranges size > anInteger
    ifTrue: [{ counts first + 1. counts last }] ifFalse: [{ counts first. counts last + 1 }]).

"A write that creates (rc6 _creating_write): through the root's linked collection when it holds one of
 aFamily, a new collection of the family holding anItems when the root is absent or an object, nothing on
 another collection."
SerialExecutor >> creating: anOp in: tx family: aFamily write: aBlock items: anItems
  | v kind |
  v := tx getRootObject: anOp target.
  kind := SerialValues kindOf: v.
  (aFamily includes: kind) ifTrue: [^ tx setRootObject: anOp target value: (aBlock value: v)].
  (kind isNil or: [kind = SerialOps object]) ifTrue: [
    tx setRootObject: anOp target value: (SerialIndexes fresh: tx kind: (names collectionHome: anOp target family: aFamily) items: anItems)].

"A write through the root's linked collection when it holds one of aFamily; else nothing (rc6 _plain_write)."
SerialExecutor >> plain: anOp in: tx family: aFamily write: aBlock
  | pair |
  pair := self collection: anOp in: tx kinds: aFamily.
  pair first isNil ifFalse: [tx setRootObject: anOp target value: (aBlock value: pair first)].

SerialExecutor >> items: aKey value: aValue
  | d |
  d := Dictionary new.
  d at: aKey put: aValue.
  ^ d.

"aBlock on the root's linked List (nil on another kind): what it reads, or 'out of range' when the position is
 outside the list (rc6 _list_op)."
SerialExecutor >> list: anOp in: tx do: aBlock
  | pair |
  pair := self collection: anOp in: tx kinds: #('List').
  pair first isNil ifTrue: [^ nil].
  ^ [aBlock value: pair first] on: PBValidationError do: [:e |
    (e messageText includesSubstring: 'out of range') ifFalse: [e pass].
    e return: SerialOps outOfRange].

SerialExecutor >> listRead: anOp in: tx do: aBlock
  | pair |
  pair := self collection: anOp in: tx kinds: #('List').
  pair first isNil ifTrue: [^ pair last].
  ^ self list: anOp in: tx do: aBlock.

SerialExecutor >> listWrite: anOp in: tx do: aBlock
  ^ self list: anOp in: tx do: [:l | tx setRootObject: anOp target value: (aBlock value: l). nil].

SerialExecutor >> lookup: anOp in: tx term: aTerm
  | pair |
  pair := self collection: anOp in: tx kinds: SerialOps dictionaries.
  pair first isNil ifTrue: [^ pair last].
  ^ (PBPlanner plan: pair first where: aTerm orderBy: nil limit: nil offset: 0) execute asArray sort: [:a :b | a <= b].

"--- roots and objects ---"

SerialExecutor >> real_root_get: anOp in: tx
  | v kind |
  v := tx getRootObject: anOp target.
  kind := SerialValues kindOf: v.
  kind = SerialOps object ifTrue: [^ { SerialOps object. SerialValues attributesOf: v names: names }].
  ^ kind.

SerialExecutor >> real_root_names: anOp in: tx
  ^ tx rootNames asArray.

SerialExecutor >> real_root_remove: anOp in: tx
  tx removeRootObject: anOp target.
  ^ nil.

SerialExecutor >> real_root_reset: anOp in: tx
  | items |
  items := Dictionary new.
  anOp value do: [:pair | items at: pair first put: pair last].
  tx setRootObject: anOp target value: (SerialIndexes fresh: tx kind: anOp key items: items).
  ^ nil.

SerialExecutor >> real_obj_get: anOp in: tx
  | o kind |
  o := tx getRootObject: anOp target.
  kind := SerialValues kindOf: o.
  kind isNil ifTrue: [^ nil].
  kind = SerialOps object ifTrue: [^ SerialValues read: (o at: anOp key)].
  ^ { 'kind'. kind }.

SerialExecutor >> real_obj_set: anOp in: tx
  | o |
  o := tx getRootObject: anOp target.
  o := (SerialValues kindOf: o) = SerialOps object
    ifTrue: [o with: anOp key value: anOp value]
    ifFalse: [tx newObject: { anOp key -> anOp value }].
  tx setRootObject: anOp target value: o.
  ^ nil.

"--- dictionaries ---"

SerialExecutor >> real_d_get: anOp in: tx
  | pair |
  pair := self collection: anOp in: tx kinds: SerialOps dictionaries.
  pair first isNil ifTrue: [^ pair last].
  ^ pair first getAt: anOp key default: nil.

SerialExecutor >> real_d_has: anOp in: tx
  | pair |
  pair := self collection: anOp in: tx kinds: SerialOps dictionaries.
  pair first isNil ifTrue: [^ pair last].
  ^ pair first has: anOp key.

SerialExecutor >> real_d_set: anOp in: tx
  self creating: anOp in: tx family: SerialOps dictionaries write: [:d | d setAt: anOp key value: anOp value]
    items: (self items: anOp key value: anOp value).
  ^ nil.

SerialExecutor >> real_d_remove: anOp in: tx
  | pair |
  pair := self collection: anOp in: tx kinds: SerialOps dictionaries.
  pair first isNil ifFalse: [tx setRootObject: anOp target value: (pair first removeAt: anOp key)].
  ^ nil.

SerialExecutor >> real_d_len: anOp in: tx
  | pair |
  pair := self collection: anOp in: tx kinds: SerialOps dictionaries.
  pair first isNil ifTrue: [^ pair last].
  ^ pair first size.

"A Dictionary iterates in key order; a HashDictionary's order is not part of its contract (sorted)."
SerialExecutor >> real_d_items: anOp in: tx
  | pair items |
  pair := self collection: anOp in: tx kinds: SerialOps dictionaries.
  pair first isNil ifTrue: [^ pair last].
  items := OrderedCollection new.
  pair first keysAndValuesDo: [:k :v | items addLast: { k. v }].
  (SerialValues kindOf: pair first) = 'Dictionary' ifTrue: [^ items asArray].
  ^ items asArray sort: [:a :b | a first <= b first].

SerialExecutor >> real_d_key_at: anOp in: tx
  | pair n |
  pair := self collection: anOp in: tx kinds: SerialOps positional.
  pair first isNil ifTrue: [^ pair last].
  n := pair first size.
  n = 0 ifTrue: [^ { 0. nil }].
  ^ { n. pair first keyAtPosition: anOp key \\ n }.

SerialExecutor >> real_d_pos: anOp in: tx
  | pair |
  pair := self collection: anOp in: tx kinds: SerialOps positional.
  pair first isNil ifTrue: [^ pair last].
  ^ (pair first has: anOp key) ifTrue: [pair first positionOf: anOp key] ifFalse: [-1].

"--- lookups and ranges ---"

SerialExecutor >> real_x_eq: anOp in: tx
  ^ self lookup: anOp in: tx term: (PBTerm path: '@' , SerialIndexes extractorName op: '==' value: anOp key).

SerialExecutor >> real_x_in: anOp in: tx
  ^ self lookup: anOp in: tx term: (PBTerm path: '@' , SerialIndexes extractorName op: 'in' value: anOp key).

SerialExecutor >> real_x_range: anOp in: tx
  | pair before found |
  pair := self collection: anOp in: tx kinds: SerialOps dictionaries.
  pair first isNil ifTrue: [^ pair last].
  before := tx _readLog ranges size.
  found := (PBPlanner plan: pair first where: (PBTerm path: nil op: 'between[]' value: anOp key) orderBy: nil
    limit: nil offset: 0) execute asArray sort: [:a :b | a <= b].
  self countRange: anOp kind in: tx before: before.
  ^ found.

SerialExecutor >> real_w_after: anOp in: tx
  | pair before found |
  pair := self collection: anOp in: tx kinds: SerialOps positional.
  pair first isNil ifTrue: [^ pair last].
  before := tx _readLog ranges size.
  found := OrderedCollection new.
  anOp value isNil
    ifTrue: [found addAll: (pair first keysAfter: anOp key)]
    ifFalse: [found addAll: (SerialWindow first: anOp value of: pair first after: anOp key)].
  self countRange: anOp kind in: tx before: before.
  ^ found asArray.

SerialExecutor >> real_w_window: anOp in: tx
  | pair before found |
  pair := self collection: anOp in: tx kinds: SerialOps positional.
  pair first isNil ifTrue: [^ pair last].
  before := tx _readLog ranges size.
  found := (PBPlanner plan: pair first where: nil orderBy: nil limit: anOp value offset: anOp key) execute asArray.
  self countRange: anOp kind in: tx before: before.
  ^ found.

"--- sets and counted sets ---"

SerialExecutor >> real_s_has: anOp in: tx
  | pair |
  pair := self collection: anOp in: tx kinds: #('Set').
  pair first isNil ifTrue: [^ pair last].
  ^ pair first has: anOp key.

"A new Set over an absent or object root: freshContent's Set of { key }."
SerialExecutor >> real_s_add: anOp in: tx
  self creating: anOp in: tx family: #('Set') write: [:s | s add: anOp key] items: (self items: anOp key value: 0).
  ^ nil.

SerialExecutor >> real_s_remove: anOp in: tx
  self plain: anOp in: tx family: #('Set') write: [:s | s remove: anOp key].
  ^ nil.

SerialExecutor >> real_s_union: anOp in: tx
  self plain: anOp in: tx family: #('Set') write: [:s | s union: anOp value].
  ^ nil.

SerialExecutor >> real_s_difference: anOp in: tx
  self plain: anOp in: tx family: #('Set') write: [:s | s difference: anOp value].
  ^ nil.

SerialExecutor >> real_s_intersection: anOp in: tx
  self plain: anOp in: tx family: #('Set') write: [:s | s intersection: anOp value].
  ^ nil.

SerialExecutor >> real_s_len: anOp in: tx
  | pair |
  pair := self collection: anOp in: tx kinds: #('Set').
  pair first isNil ifTrue: [^ pair last].
  ^ pair first size.

SerialExecutor >> real_cs_count: anOp in: tx
  | pair |
  pair := self collection: anOp in: tx kinds: #('CountedSet').
  pair first isNil ifTrue: [^ pair last].
  ^ pair first countOf: anOp key.

SerialExecutor >> real_cs_has: anOp in: tx
  | pair |
  pair := self collection: anOp in: tx kinds: #('CountedSet').
  pair first isNil ifTrue: [^ pair last].
  ^ pair first has: anOp key.

"A new CountedSet over an absent or object root: freshContent's { key: 1 }."
SerialExecutor >> real_cs_add: anOp in: tx
  self creating: anOp in: tx family: #('CountedSet') write: [:c | c add: anOp key] items: (self items: anOp key value: 0).
  ^ nil.

SerialExecutor >> real_cs_remove: anOp in: tx
  self plain: anOp in: tx family: #('CountedSet') write: [:c | c remove: anOp key].
  ^ nil.

SerialExecutor >> real_cs_items: anOp in: tx
  | pair items |
  pair := self collection: anOp in: tx kinds: #('CountedSet').
  pair first isNil ifTrue: [^ pair last].
  items := OrderedCollection new.
  pair first keysAndValuesDo: [:k :n | items addLast: { k. n }].
  ^ items asArray sort: [:a :b | a first <= b first].

"--- lists ---"

SerialExecutor >> real_l_get: anOp in: tx
  ^ self listRead: anOp in: tx do: [:l | l getAt: anOp key].

SerialExecutor >> real_l_get_neg: anOp in: tx
  ^ self listRead: anOp in: tx do: [:l | l getAt: anOp key].

SerialExecutor >> real_l_set: anOp in: tx
  ^ self listWrite: anOp in: tx do: [:l | l setAt: anOp key value: anOp value].

"A new List over an absent or object root: freshContent's List of { value }."
SerialExecutor >> real_l_append: anOp in: tx
  self creating: anOp in: tx family: #('List') write: [:l | l appendLast: anOp value] items: (self items: 0 value: anOp value).
  ^ nil.

SerialExecutor >> real_l_extend: anOp in: tx
  ^ self listWrite: anOp in: tx do: [:l | l extend: anOp value].

SerialExecutor >> real_l_insert: anOp in: tx
  ^ self listWrite: anOp in: tx do: [:l | l insertAt: anOp key value: anOp value].

SerialExecutor >> real_l_remove: anOp in: tx
  ^ self listWrite: anOp in: tx do: [:l | l removeAt: anOp key].

SerialExecutor >> real_l_len: anOp in: tx
  ^ self listRead: anOp in: tx do: [:l | l size].

"--- collections persisted elsewhere (the final review's C1) ---"

SerialExecutor >> real_p_copy: anOp in: tx
  | v |
  v := tx getRootObject: anOp target.
  v isNil ifTrue: [^ nil].
  (anOp value notNil and: [SerialOps dictionaries includes: (SerialValues kindOf: v)]) ifTrue: [
    v := v setAt: anOp value first value: anOp value last].
  tx setRootObject: anOp key value: v.
  ^ nil.

SerialExecutor >> real_p_nest: anOp in: tx
  | v |
  v := tx getRootObject: anOp target.
  (SerialValues isCollectionKind: (SerialValues kindOf: v)) ifTrue: [
    tx setRootObject: anOp key value: (tx newObject: { anOp value -> v })].
  ^ nil.

SerialExecutor >> real_p_wrap: anOp in: tx
  | v cell previous wrapped |
  v := tx getRootObject: anOp target.
  (SerialValues isCollectionKind: (SerialValues kindOf: v)) ifFalse: [^ nil].
  cell := SerialOps wrapCell: anOp value.
  previous := tx getMutable: cell.
  wrapped := PBTuple withAll: { 'w'. v }.
  previous isNil ifTrue: [tx newMutable: cell value: wrapped] ifFalse: [tx setMutable: cell value: wrapped].
  ^ SerialValues readCell: previous.

"--- cells ---"

SerialExecutor >> real_c_get: anOp in: tx
  ^ tx getMutable: anOp target.

"A blind write: whether the cell exists is decided by the view, which records the cell."
SerialExecutor >> real_c_put: anOp in: tx
  [tx setMutable: anOp target value: anOp value] on: PBValidationError do: [:e |
    e return: (tx newMutable: anOp target value: anOp value)].
  ^ nil.

SerialExecutor >> real_c_inc: anOp in: tx
  | v |
  v := tx getMutable: anOp target.
  v isNil ifTrue: [tx newMutable: anOp target value: 1] ifFalse: [tx setMutable: anOp target value: v + 1].
  ^ v.

SerialExecutor >> real_c_remove: anOp in: tx
  "Absent in the view: nothing to remove (the read is recorded)."
  [tx removeMutable: anOp target] on: PBValidationError do: [:e | e return: nil].
  ^ nil.

SerialExecutor >> real_c_names: anOp in: tx
  ^ tx mutableNames asArray.

"The first anInteger keys keysAfter:do: gives, leaving the walk early (rc6 islice(d.keys(after=k), n))."
Object subclass: #SerialWindow.
SerialWindow class >> first: anInteger of: aDictionary after: aKey
  | out |
  out := OrderedCollection new.
  aDictionary keysAfter: aKey do: [:k |
    out addLast: k.
    out size = anInteger ifTrue: [^ out asArray]].
  ^ out asArray.

"=== the serial model (rc6 Model) =============================================="

"An in-memory replica: roots maps each present root name to { kind. content }, cells each present cell to its
 value, version the database version this state is."
Object subclass: #SerialModel instanceVariableNames: 'names roots cells version'.

SerialModel class >> names: aNames
  ^ self basicNew setNames: aNames roots: Dictionary new cells: Dictionary new version: 0.

SerialModel >> setNames: aNames roots: aRoots cells: aCells version: aVersion
  names := aNames.
  roots := aRoots.
  cells := aCells.
  version := aVersion.

SerialModel >> roots
  ^ roots.

SerialModel >> cells
  ^ cells.

SerialModel >> version
  ^ version.

SerialModel >> version: anInteger
  version := anInteger.

SerialModel >> copy
  | r |
  r := Dictionary new.
  roots keysAndValuesDo: [:name :pair | r at: name put: { pair first. pair last copy }].
  ^ SerialModel basicNew setNames: names roots: r cells: cells copy version: version.

"What two models compare on (the version is not part of the content): the sorted roots with their kind and
 frozen content, and the sorted cells."
SerialModel >> state
  ^ { (SerialValues sortedPairs: roots) collect: [:pair | { pair first. pair last first. SerialValues frozen: pair last last }].
    SerialValues sortedPairs: cells }.

"Root name -> its current kind (absent roots left out)."
SerialModel >> kinds
  | out |
  out := Dictionary new.
  roots keysAndValuesDo: [:name :pair | out at: name put: pair first].
  ^ out.

"Applies aProgram serially and answers the value each operation read."
SerialModel >> run: aProgram
  ^ aProgram collect: [:op | self apply: op].

SerialModel >> apply: anOp
  ^ self perform: ('model_' , anOp kind , ':') asSymbol with: anOp.

"{ content. marker } as SerialExecutor collection:in:kinds: gives them for the real root."
SerialModel >> content: anOp kinds: aKinds
  | pair |
  pair := roots at: anOp target ifAbsent: [nil].
  pair isNil ifTrue: [^ { nil. nil }].
  (aKinds includes: pair first) ifFalse: [^ { nil. { 'kind'. pair first } }].
  ^ { pair last. nil }.

"The content a creating write of aFamily changes: the root's, a new empty one over an absent or object root,
 or nil on another collection (rc6 _creating)."
SerialModel >> creating: anOp family: aFamily
  | pair home |
  pair := roots at: anOp target ifAbsent: [nil].
  (pair notNil and: [aFamily includes: pair first]) ifTrue: [^ pair last].
  (pair isNil or: [pair first = SerialOps object]) ifTrue: [
    home := names collectionHome: anOp target family: aFamily.
    roots at: anOp target put: { home. SerialValues freshContent: home items: Dictionary new }.
    ^ (roots at: anOp target) last].
  ^ nil.

SerialModel >> sortedKeys: aContent
  ^ aContent keys asArray sort: [:a :b | a <= b].

SerialModel >> sortedValues: aCollection
  ^ aCollection asArray sort: [:a :b | a <= b].

SerialModel >> model_root_get: anOp
  | pair |
  pair := roots at: anOp target ifAbsent: [nil].
  pair isNil ifTrue: [^ nil].
  pair first = SerialOps object ifTrue: [^ { SerialOps object. SerialValues sortedPairs: pair last }].
  ^ pair first.

SerialModel >> model_root_names: anOp
  ^ self sortedKeys: roots.

SerialModel >> model_root_remove: anOp
  roots removeKey: anOp target ifAbsent: [nil].
  ^ nil.

SerialModel >> model_root_reset: anOp
  | items |
  items := Dictionary new.
  anOp value do: [:pair | items at: pair first put: pair last].
  roots at: anOp target put: { anOp key. SerialValues freshContent: anOp key items: items }.
  ^ nil.

SerialModel >> model_obj_get: anOp
  | c |
  c := self content: anOp kinds: { SerialOps object }.
  c first isNil ifTrue: [^ c last].
  ^ c first at: anOp key ifAbsent: [nil].

SerialModel >> model_obj_set: anOp
  | c |
  c := self content: anOp kinds: { SerialOps object }.
  c first isNil
    ifTrue: [roots at: anOp target put: { SerialOps object. self items: anOp key value: anOp value }]
    ifFalse: [c first at: anOp key put: anOp value].
  ^ nil.

SerialModel >> items: aKey value: aValue
  | d |
  d := Dictionary new.
  d at: aKey put: aValue.
  ^ d.

SerialModel >> model_d_get: anOp
  | c |
  c := self content: anOp kinds: SerialOps dictionaries.
  c first isNil ifTrue: [^ c last].
  ^ c first at: anOp key ifAbsent: [nil].

SerialModel >> model_d_has: anOp
  | c |
  c := self content: anOp kinds: SerialOps dictionaries.
  c first isNil ifTrue: [^ c last].
  ^ c first includesKey: anOp key.

SerialModel >> model_x_eq: anOp
  | c |
  c := self content: anOp kinds: SerialOps dictionaries.
  c first isNil ifTrue: [^ c last].
  ^ self sortedValues: (c first values select: [:v | (SerialOps groupOf: v) = anOp key]).

SerialModel >> model_x_in: anOp
  | c |
  c := self content: anOp kinds: SerialOps dictionaries.
  c first isNil ifTrue: [^ c last].
  ^ self sortedValues: (c first values select: [:v | anOp key includes: (SerialOps groupOf: v)]).

SerialModel >> model_x_range: anOp
  | c |
  c := self content: anOp kinds: SerialOps dictionaries.
  c first isNil ifTrue: [^ c last].
  ^ self sortedValues: (c first values select: [:v | v between: anOp key first and: anOp key last]).

SerialModel >> model_w_after: anOp
  | c after |
  c := self content: anOp kinds: SerialOps positional.
  c first isNil ifTrue: [^ c last].
  after := (self sortedKeys: c first) select: [:k | k > anOp key].
  (anOp value isNil or: [anOp value >= after size]) ifTrue: [^ after].
  ^ after copyFrom: 1 to: anOp value.

SerialModel >> model_w_window: anOp
  | c keys |
  c := self content: anOp kinds: SerialOps positional.
  c first isNil ifTrue: [^ c last].
  keys := self sortedKeys: c first.
  ^ ((anOp key + 1 to: (anOp key + anOp value min: keys size)) collect: [:i | c first at: (keys at: i)]) asArray.

SerialModel >> model_d_set: anOp
  | c |
  c := self creating: anOp family: SerialOps dictionaries.
  c isNil ifFalse: [c at: anOp key put: anOp value].
  ^ nil.

SerialModel >> model_d_remove: anOp
  | c |
  c := self content: anOp kinds: SerialOps dictionaries.
  c first isNil ifFalse: [c first removeKey: anOp key ifAbsent: [nil]].
  ^ nil.

SerialModel >> model_d_len: anOp
  | c |
  c := self content: anOp kinds: SerialOps dictionaries.
  c first isNil ifTrue: [^ c last].
  ^ c first size.

SerialModel >> model_d_items: anOp
  | c |
  c := self content: anOp kinds: SerialOps dictionaries.
  c first isNil ifTrue: [^ c last].
  ^ SerialValues sortedPairs: c first.

SerialModel >> model_d_key_at: anOp
  | c n |
  c := self content: anOp kinds: SerialOps positional.
  c first isNil ifTrue: [^ c last].
  n := c first size.
  n = 0 ifTrue: [^ { 0. nil }].
  ^ { n. (self sortedKeys: c first) at: anOp key \\ n + 1 }.

SerialModel >> model_d_pos: anOp
  | c |
  c := self content: anOp kinds: SerialOps positional.
  c first isNil ifTrue: [^ c last].
  (c first includesKey: anOp key) ifFalse: [^ -1].
  ^ ((self sortedKeys: c first) indexOf: anOp key) - 1.

SerialModel >> model_s_has: anOp
  | c |
  c := self content: anOp kinds: #('Set').
  c first isNil ifTrue: [^ c last].
  ^ c first includesKey: anOp key.

SerialModel >> model_s_add: anOp
  | c |
  c := self creating: anOp family: #('Set').
  c isNil ifFalse: [c at: anOp key put: true].
  ^ nil.

SerialModel >> model_s_remove: anOp
  | c |
  c := self content: anOp kinds: #('Set').
  c first isNil ifFalse: [c first removeKey: anOp key ifAbsent: [nil]].
  ^ nil.

SerialModel >> model_s_union: anOp
  | c |
  c := self content: anOp kinds: #('Set').
  c first isNil ifFalse: [anOp value do: [:k | c first at: k put: true]].
  ^ nil.

SerialModel >> model_s_difference: anOp
  | c |
  c := self content: anOp kinds: #('Set').
  c first isNil ifFalse: [anOp value do: [:k | c first removeKey: k ifAbsent: [nil]]].
  ^ nil.

SerialModel >> model_s_intersection: anOp
  | c |
  c := self content: anOp kinds: #('Set').
  c first isNil ifFalse: [
    (c first keys asArray reject: [:k | anOp value includes: k]) do: [:k | c first removeKey: k]].
  ^ nil.

SerialModel >> model_s_len: anOp
  | c |
  c := self content: anOp kinds: #('Set').
  c first isNil ifTrue: [^ c last].
  ^ c first size.

SerialModel >> model_cs_count: anOp
  | c |
  c := self content: anOp kinds: #('CountedSet').
  c first isNil ifTrue: [^ c last].
  ^ c first at: anOp key ifAbsent: [0].

SerialModel >> model_cs_has: anOp
  | c |
  c := self content: anOp kinds: #('CountedSet').
  c first isNil ifTrue: [^ c last].
  ^ c first includesKey: anOp key.

SerialModel >> model_cs_add: anOp
  | c |
  c := self creating: anOp family: #('CountedSet').
  c isNil ifFalse: [c at: anOp key put: (c at: anOp key ifAbsent: [0]) + 1].
  ^ nil.

"A decrement never goes below 0 (rc6 D26)."
SerialModel >> model_cs_remove: anOp
  | c n |
  c := self content: anOp kinds: #('CountedSet').
  (c first notNil and: [c first includesKey: anOp key]) ifTrue: [
    n := (c first at: anOp key) - 1.
    n = 0 ifTrue: [c first removeKey: anOp key] ifFalse: [c first at: anOp key put: n]].
  ^ nil.

SerialModel >> model_cs_items: anOp
  | c |
  c := self content: anOp kinds: #('CountedSet').
  c first isNil ifTrue: [^ c last].
  ^ SerialValues sortedPairs: c first.

SerialModel >> model_l_get: anOp
  | c n |
  c := self content: anOp kinds: #('List').
  c first isNil ifTrue: [^ c last].
  n := c first size.
  (anOp key between: n negated and: n - 1) ifFalse: [^ SerialOps outOfRange].
  ^ c first at: (anOp key < 0 ifTrue: [n + anOp key + 1] ifFalse: [anOp key + 1]).

SerialModel >> model_l_get_neg: anOp
  ^ self model_l_get: anOp.

SerialModel >> model_l_set: anOp
  | c |
  c := self content: anOp kinds: #('List').
  c first isNil ifTrue: [^ nil].
  (anOp key between: 0 and: c first size - 1) ifFalse: [^ SerialOps outOfRange].
  c first at: anOp key + 1 put: anOp value.
  ^ nil.

SerialModel >> model_l_append: anOp
  | c |
  c := self creating: anOp family: #('List').
  c isNil ifFalse: [c addLast: anOp value].
  ^ nil.

SerialModel >> model_l_extend: anOp
  | c |
  c := self content: anOp kinds: #('List').
  c first isNil ifFalse: [c first addAll: anOp value].
  ^ nil.

SerialModel >> model_l_insert: anOp
  | c |
  c := self content: anOp kinds: #('List').
  c first isNil ifTrue: [^ nil].
  (anOp key between: 0 and: c first size) ifFalse: [^ SerialOps outOfRange].
  anOp key = c first size
    ifTrue: [c first addLast: anOp value]
    ifFalse: [c first add: anOp value beforeIndex: anOp key + 1].
  ^ nil.

SerialModel >> model_l_remove: anOp
  | c |
  c := self content: anOp kinds: #('List').
  c first isNil ifTrue: [^ nil].
  (anOp key between: 0 and: c first size - 1) ifFalse: [^ SerialOps outOfRange].
  c first removeAt: anOp key + 1.
  ^ nil.

SerialModel >> model_l_len: anOp
  | c |
  c := self content: anOp kinds: #('List').
  c first isNil ifTrue: [^ c last].
  ^ c first size.

SerialModel >> model_p_copy: anOp
  | pair content |
  pair := roots at: anOp target ifAbsent: [nil].
  pair isNil ifTrue: [^ nil].
  content := pair last copy.
  (anOp value notNil and: [SerialOps dictionaries includes: pair first]) ifTrue: [
    content at: anOp value first put: anOp value last].
  roots at: anOp key put: { pair first. content }.
  ^ nil.

SerialModel >> model_p_nest: anOp
  | pair |
  pair := roots at: anOp target ifAbsent: [nil].
  (pair notNil and: [SerialValues isCollectionKind: pair first]) ifTrue: [
    roots at: anOp key put: { SerialOps object. self items: anOp value value: (SerialValues nested: pair first content: pair last) }].
  ^ nil.

SerialModel >> model_p_wrap: anOp
  | pair cell previous |
  pair := roots at: anOp target ifAbsent: [nil].
  (pair notNil and: [SerialValues isCollectionKind: pair first]) ifFalse: [^ nil].
  cell := SerialOps wrapCell: anOp value.
  previous := cells at: cell ifAbsent: [nil].
  cells at: cell put: { 'w'. SerialValues nested: pair first content: pair last }.
  ^ previous.

SerialModel >> model_c_get: anOp
  ^ cells at: anOp target ifAbsent: [nil].

SerialModel >> model_c_put: anOp
  cells at: anOp target put: anOp value.
  ^ nil.

SerialModel >> model_c_inc: anOp
  | v |
  v := cells at: anOp target ifAbsent: [nil].
  cells at: anOp target put: (v isNil ifTrue: [1] ifFalse: [v + 1]).
  ^ v.

SerialModel >> model_c_remove: anOp
  cells removeKey: anOp target ifAbsent: [nil].
  ^ nil.

SerialModel >> model_c_names: anOp
  ^ self sortedKeys: cells.

"The state aTransaction reads, as a SerialModel (version: the version it reads; rc6 capture)."
SerialModel class >> capture: aTransaction names: aNames
  | model present unknown |
  model := self names: aNames.
  model version: aTransaction _root version.
  present := aTransaction rootNames asArray.
  unknown := present reject: [:name | aNames rootNames includes: name].
  unknown isEmpty ifFalse: [^ Error new signal: 'roots outside the model: ' , unknown printString].
  present do: [:name | | v kind |
    v := aTransaction getRootObject: name.
    kind := SerialValues kindOf: v.
    model roots at: name put: (kind = SerialOps object
      ifTrue: [{ kind. self attributes: (SerialValues attributesOf: v names: aNames) }]
      ifFalse: [{ kind. SerialValues contentOf: v }])].
  aTransaction mutableNames do: [:name | model cells at: name put: (SerialValues readCell: (aTransaction getMutable: name))].
  ^ model.

SerialModel class >> attributes: aPairs
  | d |
  d := Dictionary new.
  aPairs do: [:pair | d at: pair first put: pair last].
  ^ d.

"Every operation kind has a real and a model implementation (rc6 _check_implementations): the kinds missing
 one, nil when none is missing."
SerialModel class >> missingImplementations
  | missing |
  missing := SerialOps allOps reject: [:kind |
    (SerialExecutor canUnderstand: ('real_' , kind , ':in:') asSymbol)
      and: [SerialModel canUnderstand: ('model_' , kind , ':') asSymbol]].
  ^ missing isEmpty ifTrue: [nil] ifFalse: [missing].

"=== a committed transaction and the checker (rc6 Record, check_history) ====="

"One committed transaction: version, the database version it published (its place in the commit order) or,
 when it published nothing (readOnly), the version it read; base, the version its snapshot read."
Object subclass: #SerialRecord instanceVariableNames: 'version program reads readOnly thread base'.

SerialRecord class >> version: aVersion program: aProgram reads: aReads readOnly: aBoolean thread: aThread base: aBase
  ^ self basicNew setVersion: aVersion program: aProgram reads: aReads readOnly: aBoolean thread: aThread base: aBase.

SerialRecord >> setVersion: aVersion program: aProgram reads: aReads readOnly: aBoolean thread: aThread base: aBase
  version := aVersion.
  program := aProgram.
  reads := aReads.
  readOnly := aBoolean.
  thread := aThread.
  base := aBase.

SerialRecord >> version
  ^ version.

SerialRecord >> program
  ^ program.

SerialRecord >> reads
  ^ reads.

SerialRecord >> isReadOnly
  ^ readOnly.

SerialRecord >> thread
  ^ thread.

SerialRecord >> base
  ^ base.

SerialRecord >> describe
  ^ 'version ' , version printString , ' (' , (readOnly ifTrue: ['read-only'] ifFalse: ['published'])
    , ', thread ' , thread printString , '): program ' , program printString.

Object subclass: #SerialChecker.

"The published records in version order; an Error unless the versions run from aModel version + 1 with no
 gap (no commit left out of the history; rc6 _writers)."
SerialChecker class >> writers: aRecords initial: aModel
  | writers expected |
  writers := (aRecords reject: [:r | r isReadOnly]) asArray sort: [:a :b | a version <= b version].
  expected := (1 to: writers size) asArray collect: [:i | aModel version + i].
  (writers collect: [:r | r version]) = expected ifFalse: [
    ^ Error new signal: 'commit versions are not consecutive from ' , (aModel version + 1) printString , ': '
      , ((writers collect: [:r | r version]) copyFrom: 1 to: (writers size min: 20)) printString].
  ^ writers.

"nil when aRecords is serializable in commit order, else the text of the first mismatch, starting with
 aLabel (the seed): the committed writers' programs are re-run on a copy of anInitial in version order, each
 must read exactly what it read in the database, and the state after the last one must equal aFinal's; a
 read-only record (R23) must read what the state at its version gives (rc6 check_history)."
SerialChecker class >> check: aRecords initial: anInitial final: aFinal label: aLabel
  ^ [self _check: aRecords initial: anInitial final: aFinal label: aLabel]
    on: Error do: [:e | e return: aLabel , ': ' , e messageText].

SerialChecker class >> _check: aRecords initial: anInitial final: aFinal label: aLabel
  | writers readers last stray model history check |
  writers := self writers: aRecords initial: anInitial.
  readers := Dictionary new.
  aRecords do: [:r | r isReadOnly ifTrue: [(readers at: r version ifAbsentPut: [OrderedCollection new]) addLast: r]].
  last := anInitial version + writers size.
  stray := (readers keys reject: [:v | v between: anInitial version and: last]) asArray.
  stray isEmpty ifFalse: [^ aLabel , ': read-only transactions read versions outside the history: ' , stray printString].
  model := anInitial copy.
  history := OrderedCollection new.
  check := [:record :before | | state got context |
    state := 'roots=' , before state first printString , ' cells=' , before state last printString.
    got := before run: record program.
    got = record reads ifFalse: [
      context := String new writeStream.
      (history copyFrom: (history size - 4 max: 1) to: history size) do: [:r |
        context nextPutAll: '    '; nextPutAll: r describe; nextPutAll: ' read '; print: r reads; nextPutAll: '
'].
      ^ aLabel , ': not serializable at ' , record describe , '
  database read: ' , record reads printString , '
  serial read:   ' , got printString , '
  state before:  ' , state , '
  previous commits:
' , context contents]].
  (readers at: model version ifAbsent: [#()]) do: [:reader | check value: reader value: model copy].
  writers do: [:record |
    check value: record value: model.
    model version: record version.
    history addLast: record.
    (readers at: model version ifAbsent: [#()]) do: [:reader | check value: reader value: model copy]].
  model state = aFinal state ifFalse: [
    ^ aLabel , ': final state differs from the serial one:
  database: ' , aFinal state printString , '
  serial:   ' , model state printString].
  ^ nil.

"Version -> the kind of each present root after that version's commit (anInitial version included), from a
 serial replay of the published records (rc6 kinds_by_version; for statistics)."
SerialChecker class >> kindsByVersion: aRecords initial: anInitial
  | model kinds |
  model := anInitial copy.
  kinds := Dictionary new.
  kinds at: model version put: model kinds.
  (self writers: aRecords initial: anInitial) do: [:record |
    model run: record program.
    kinds at: record version put: model kinds].
  ^ kinds.
