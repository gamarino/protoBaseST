"-- preconditions.st: units, tokens and the read log of the precondition model --

The canonical data of proto_db's precondition concurrency model (proto_db v2.0.0rc6
proto_db/preconditions.py; its spec sections 4, 5, 6 and 14; plan phase 4, Task 6). A transaction
declares what its logic depends on as preconditions: pairs (unit, expected token), the expected token
always the unit's in the transaction's base (R8). Nothing here runs user code (P-C): units, ranges and
tokens are compared with the format's comparisons only (PBKeys orderKey:, PBKeys exactToken:).

  PBUnit kind: k root: r key: x index: i
                          a conflict unit. The kinds are rc6's UnitKind (PBUnit kinds): #root
                          #rootPresence #rootNames #cell #cellNames #key #element #count #records
                          #position #whole #indexDefs #indexGroup #range. root names the root (nil
                          for a cell and the name sets); for #cell, key is the cell name; for
                          #indexGroup, index names the index and key is the index key; for #range,
                          key is the PBKeyRange and index its index (nil: the Dictionary's own keys)
  aUnit kindName          rc6's string of the kind ('root_presence')
  aUnit enumName          rc6's UnitKind name, as conflict texts spell it ('ROOT_PRESENCE')
  aUnit asDictionary      rc6's conformance notation (_unit): kind, root, key, index; no key for a
                          #range unit, no index when it is nil (pre-flight F26)
  aUnit isFine            whether the kind is one R66 counts (rc6 _FINE_KINDS)
  PBKeyRange root: r index: i low: l high: h lowInclusive: a highInclusive: b
                          a range invariant (R67): l and h are PBOrderKeys, nil when unbounded
  aRange includesOrderKey: anOrderKey
                          whether anOrderKey lies inside the range (rc6 _in_range)
  aRange isViolatedBy: aCollectionOfKeys
                          whether a key of the collection lies inside the range, by order key (rc6
                          range_violated)
  aRange unit             the #range unit naming the range in a conflict
  PBTokens of: aValue     the token of a value (R6)
  PBTokens same: a as: b  whether two tokens denote the same value
  PBTokens absent         the token of an absent unit (#absent)
  PBTokens missing        the value a lookup answers for an absent name (PBTxState missing)
  PBReadLog empty, PBReadLog wholeToken: aBlock
                          an empty log; aBlock answers the expected token of a root's #whole unit
                          when the root escalates (the token of the root's base value, R8)
  aLog record: aUnit expected: aToken
  aLog recordRange: aRange, aLog recordRange: aRange covers: anOtherRange
  PBReadLog record: aUnit expected: aToken in: anAtom
  PBReadLog record: aUnit expected: aToken in: anAtom reading: aReader writing: aWriter
  PBReadLog recordRange: aRange covers: anOtherOrNil in: anAtom
  PBReadLog recordRange: aRange covers: anOtherOrNil in: anAtom reading: aReader writing: aWriter
                          the same, into the log anAtom holds (by compare-and-swap; the base token of
                          an escalation computed once, outside it)
  aLog caughtUp: aUnit expected: aToken
  aLog includes: aUnit, isWhole: aRootName, expectedFor: aUnit ifAbsent: aBlock,
  preconditions, ranges, isEmpty
  PBReadLog escalationLimit (1024), PBReadLog indexCatchUpRounds (3)

Unit keys (decision P4-24). A unit's key is identified as the collection identifies the key: by its
order key, as rc6 compares Unit keys by Python equality and wraps a key holding a bool in ExactKey
(proto_db/collections/linking.py unit_key), which compares by order key. So 10 and 10.0 are one unit
(one key of two forms, rc6 tests/unit/test_precondition_dictionary.py:313), and true and 1 are two.
The two forms are told apart by the expected token of the unit (R6), never by the unit: a change from
10 to 10.0 fails the precondition, and the changed key a structural diff reports finds the unit
recorded under either form. A key that has no order key (a list, a NaN) is identified by its exact
token; a PBKeyRange by itself. An atom key is identified by its oid, as rc6's Atom equality: a stub
is loaded to read it.

Tokens (R6, rc6 token). An absent value's token is #absent (PBTokens absent); an atom's token is its
storage pointer, a PBAtomPointer, read without loading the atom; a plain value's is its exact token
(PBKeys exactToken:, the bytes of its canonical encoding), so 1 and 1.0, or Decimal 1 and Decimal
1.00, differ; a plain value that holds atoms is PBTuple { its exact token. PBTuple of the atoms'
pointers in encoding order }. #absent is unambiguous: every other token is a ByteArray, a
PBAtomPointer or a PBTuple, never a String. Tokens compare by value, so a value changed and restored
holds its precondition (R7, ABA by value).

The read log (rc6 ReadLog). PBReadLog is immutable: every record answers a new log and leaves the
receiver unchanged. A transaction holds it in its bookkeeping Atom and replaces it by swap:, so it
needs no lock: rc6's lock around its dict is here the holder's compare-and-swap, and two actors
recording into one log lose nothing.
  - record:expected: keeps the first expected token of a unit (R8, R9); a later record of the same
    unit answers the receiver.
  - A root holds at most escalationLimit fine units and ranges (R66). Recording one more replaces them
    all by the root's #whole unit, expecting what the wholeToken block answers for the root (nil
    without a block: the owner that validates the log supplies it). Recording a #whole unit does the
    same with the token given. Once a root is whole, its fine units and ranges are covered and not
    recorded. The root's other units (#rootPresence, #indexDefs) stay. The #whole unit goes last in
    the order.
  - The wholeToken block may read the base (lazy tree nodes), so it never runs inside a
    compare-and-swap. A log held by an Atom is changed with PBReadLog record:expected:in: and
    recordRange:covers:in:, which port rc6's loop (ReadLog.record, computed outside the lock and
    decided again under it): read the log; when the record would escalate a root and no token is
    computed yet, compute it with the block, outside any compare-and-swap, and read again; else make
    the new log with that token and install it by compare-and-swap; a lost compare-and-swap reads
    again and installs again, without computing the token again. So the block runs at most once per
    record, and a record it makes into the same holder meanwhile is kept. When another record made
    the root whole meanwhile, the install adds nothing: the earlier #whole unit wins (R9). A plain
    record:expected: on a log no one else holds computes the token when it escalates, once.
  - recordRange:covers: records a range once, in first-record order; a range given as covered (a
    window read that grew: same start, a later end) is replaced by the wider one, which goes last,
    as rc6's record_range(covers=) does.
  - caughtUp:expected: replaces the expected token of a recorded unit: the one exception to R8, for
    the #whole unit of a collection whose index definition change the pre-pass caught up (R69).
    A unit not recorded signals KeyNotFound.
  - preconditions answers unit -> token Associations in first-observation order, a fresh Array (a
    unit is no canonical value, so no PBFrozenDict holds it; decision P4-25); ranges the ranges, in
    order.
Every map of the log is a protoST Dictionary, a wrapper over an immutable protoCore map: copy shares
the structure and at:put: on the copy path-copies one branch, so a record costs O(log n). A map is
filled before its log is made and never changed afterwards, nor ever answered."

Import from: 'protobase/errors'.
Import from: 'protobase/keys'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/codec'.

"=== PBTokens ================================================================="

"The tokens of the model (module comment): class side only."
Object subclass: #PBTokens instanceVariableNames: '' classVariableNames: 'Missing'.

"The absent value's mark, made once when the module loads: a private object, never a Symbol (a
 Symbol is the equal String in protoST, STATUS D35)."
PBTokens class >> _initializeMarks
  Missing isNil ifTrue: [Missing := Object new].

"What a lookup answers for an absent name: never a value (PBTxState missing is this object)."
PBTokens class >> missing
  ^ Missing.

"The token of an absent unit."
PBTokens class >> absent
  ^ #absent.

"The token of aValue (module comment; rc6 token). aValue is PBTokens missing, an atom or a canonical
 value. An atom is never loaded: its pointer is read, and the atoms a plain value holds are written
 as references by the encoder, which reads their pointers only."
PBTokens class >> of: aValue
  | atoms bytes |
  aValue == Missing ifTrue: [^ #absent].
  (PBAtom _isAtom: aValue) ifTrue: [^ PBAtom _pointerOf: aValue].
  atoms := OrderedCollection new.
  bytes := MessagePack encode: (PBCodec toWire: aValue atomRef: [:anAtom |
    atoms add: anAtom.
    PBCodec tokenRef value: anAtom]).
  atoms isEmpty ifTrue: [^ bytes].
  ^ PBTuple _trustedOn: { bytes. PBTuple withAll: (atoms collect: [:each | PBAtom _pointerOf: each]) }.

"Whether aToken and anotherToken denote the same value (rc6 same_token): #absent is the same only as
 #absent; other tokens compare by value."
PBTokens class >> same: aToken as: anotherToken
  (aToken == #absent or: [anotherToken == #absent]) ifTrue: [^ aToken == anotherToken].
  ^ aToken = anotherToken.

PBTokens _initializeMarks.

"=== PBKeyRange ==============================================================="

"A range invariant (R67, rc6 KeyRange): the keys of the root between low and high, from the
 Dictionary's own keys (index nil) or from the named range index. low and high are PBOrderKeys, nil
 when unbounded on that side, so a range is data compared without user code (P-C). Immutable."
Object subclass: #PBKeyRange instanceVariableNames: 'root index low high lowInclusive highInclusive'.

PBKeyRange class >> root: aRootName index: anIndexNameOrNil low: anOrderKeyOrNil high: anOtherOrderKeyOrNil
    lowInclusive: aBoolean highInclusive: anotherBoolean
  aRootName isString ifFalse: [
    ^ PBValidationError signal: 'PBKeyRange: the root is a String, not ' , aRootName printString].
  (anIndexNameOrNil isNil or: [anIndexNameOrNil isString]) ifFalse: [
    ^ PBValidationError signal: 'PBKeyRange: the index is a String or nil, not ' , anIndexNameOrNil printString].
  { anOrderKeyOrNil. anOtherOrderKeyOrNil } do: [:bound |
    (bound isNil or: [bound isClassObject not and: [bound class == PBOrderKey]]) ifFalse: [
      ^ PBValidationError signal: 'PBKeyRange: a bound is a PBOrderKey or nil, not ' , bound printString]].
  { aBoolean. anotherBoolean } do: [:flag |
    (flag == true or: [flag == false]) ifFalse: [
      ^ PBValidationError signal: 'PBKeyRange: inclusiveness is a Boolean, not ' , flag printString]].
  ^ self basicNew _setRoot: aRootName index: anIndexNameOrNil low: anOrderKeyOrNil high: anOtherOrderKeyOrNil
    lowInclusive: aBoolean highInclusive: anotherBoolean.

PBKeyRange >> _setRoot: aRootName index: anIndexName low: aLow high: aHigh lowInclusive: aBoolean highInclusive: anotherBoolean
  "Runs once, on a fresh instance."
  root isNil ifFalse: [^ PBUserError signal: 'PBKeyRange is immutable'].
  root := aRootName.
  index := anIndexName.
  low := aLow.
  high := aHigh.
  lowInclusive := aBoolean.
  highInclusive := anotherBoolean.
  ^ self.

PBKeyRange >> root
  ^ root.

PBKeyRange >> index
  ^ index.

PBKeyRange >> low
  ^ low.

PBKeyRange >> high
  ^ high.

PBKeyRange >> lowInclusive
  ^ lowInclusive.

PBKeyRange >> highInclusive
  ^ highInclusive.

"Whether anOrderKey (a PBOrderKey) lies inside the range (rc6 _in_range)."
PBKeyRange >> includesOrderKey: anOrderKey
  low isNil ifFalse: [ | order |
    order := anOrderKey compareWith: low.
    (order < 0 or: [order = 0 and: [lowInclusive not]]) ifTrue: [^ false]].
  high isNil ifFalse: [ | order |
    order := anOrderKey compareWith: high.
    (order > 0 or: [order = 0 and: [highInclusive not]]) ifTrue: [^ false]].
  ^ true.

"Whether any key of aCollection (keys whose entry differs between the base and the current state: PBDictionary
 keys, or index keys for a range of an index) lies inside the range, by order key only (rc6 range_violated;
 R68, P-C). An atom key is ordered by its oid (PBKeys orderKey:), no message to it."
PBKeyRange >> isViolatedBy: aCollection
  aCollection do: [:key | (self includesOrderKey: (PBKeys orderKey: key)) ifTrue: [^ true]].
  ^ false.

"The #range unit that names the range in a conflict (rc6 Unit(RANGE, root, key=r, index=r.index))."
PBKeyRange >> unit
  ^ PBUnit kind: #range root: root key: self index: index.

PBKeyRange >> = anObject
  (anObject isClassObject not and: [anObject class == PBKeyRange]) ifFalse: [^ false].
  ^ root = anObject root and: [index = anObject index and: [low = anObject low and: [high = anObject high
    and: [lowInclusive == anObject lowInclusive and: [highInclusive == anObject highInclusive]]]]].

PBKeyRange >> hash
  ^ (((root hash bitXor: index hash) bitXor: low hash * 3) bitXor: high hash * 5) \\ 1073741824.

PBKeyRange >> printOn: aStream
  aStream nextPutAll: 'PBKeyRange('; print: root; nextPutAll: ', '; print: index; nextPutAll: ', ';
    nextPutAll: (lowInclusive ifTrue: ['['] ifFalse: ['(']); print: low; nextPutAll: ' .. ';
    print: high; nextPutAll: (highInclusive ifTrue: [']'] ifFalse: [')']); nextPut: $).

"=== PBUnit ==================================================================="

"A conflict unit (rc6 Unit; module comment). Immutable; keyId identifies the key (decision P4-24)."
Object subclass: #PBUnit instanceVariableNames: 'kind root key index keyId'.

"rc6's UnitKind, in its order."
PBUnit class >> kinds
  ^ #(#root #rootPresence #rootNames #cell #cellNames #key #element #count #records #position #whole
      #indexDefs #indexGroup #range).

"rc6's UnitKind values, in the order of kinds."
PBUnit class >> kindNames
  ^ #('root' 'root_presence' 'root_names' 'cell' 'cell_names' 'key' 'element' 'count' 'records'
      'position' 'whole' 'index_defs' 'index_group' 'range').

"The kinds R66 counts as fine preconditions of a collection root (rc6 _FINE_KINDS)."
PBUnit class >> fineKinds
  ^ #(#key #element #count #records #position #indexGroup).

PBUnit class >> kind: aKind root: aRootNameOrNil key: aKeyOrNil index: anIndexNameOrNil
  | i |
  i := self kinds indexOf: aKind.
  i = 0 ifTrue: [^ PBValidationError signal: 'PBUnit: the kind is one of ' , self kinds printString , ', not '
    , aKind printString].
  (aRootNameOrNil isNil or: [aRootNameOrNil isString]) ifFalse: [
    ^ PBValidationError signal: 'PBUnit: the root is a String or nil, not ' , aRootNameOrNil printString].
  (anIndexNameOrNil isNil or: [anIndexNameOrNil isString]) ifFalse: [
    ^ PBValidationError signal: 'PBUnit: the index is a String or nil, not ' , anIndexNameOrNil printString].
  ^ self basicNew _setKind: (self kinds at: i) root: aRootNameOrNil key: aKeyOrNil index: anIndexNameOrNil.

"What identifies aKey in a unit (decision P4-24): nil, a PBKeyRange itself, the exact token of a key
 the format gives no order key (_isUnorderable:), else its order key. Any refusal of either passes:
 a value outside the format is no key."
PBUnit class >> _idOf: aKey
  aKey isNil ifTrue: [^ nil].
  "An atom (a Set's element, a dictionary's key) first, by class identity: its order key comes from its
   oid, and a unit is built under the space root by the delta validation, where no message goes to an
   application object (P-C)."
  (PBAtom _isAtom: aKey) ifTrue: [^ PBKeys orderKey: aKey].
  (aKey isClassObject not and: [aKey class == PBKeyRange]) ifTrue: [^ aKey].
  (self _isUnorderable: aKey) ifTrue: [^ PBTokens of: aKey].
  ^ PBKeys orderKey: aKey.

"Whether aValue is a canonical value the format orders by no order key (FS 'Order keys'): a NaN, a
 list, a map, or a tuple holding one. An atom, at any depth, is tested by class identity (P-C)."
PBUnit class >> _isUnorderable: aValue
  (PBAtom _isAtom: aValue) ifTrue: [^ false].
  aValue isClassObject ifTrue: [^ false].
  ((aValue isFloat or: [aValue isKindOf: Decimal]) and: [aValue isNaN]) ifTrue: [^ true].
  ((aValue isKindOf: PBFrozenList) or: [aValue isKindOf: PBFrozenDict]) ifTrue: [^ true].
  (aValue isKindOf: PBTuple) ifTrue: [^ aValue asArray anySatisfy: [:each | self _isUnorderable: each]].
  ^ false.

PBUnit >> _setKind: aKind root: aRoot key: aKey index: anIndex
  "Runs once, on a fresh instance."
  kind isNil ifFalse: [^ PBUserError signal: 'PBUnit is immutable'].
  kind := aKind.
  root := aRoot.
  key := aKey.
  index := anIndex.
  keyId := self class _idOf: aKey.
  ^ self.

PBUnit >> kind
  ^ kind.

PBUnit >> root
  ^ root.

PBUnit >> key
  ^ key.

PBUnit >> index
  ^ index.

PBUnit >> _keyId
  ^ keyId.

PBUnit >> kindName
  ^ self class kindNames at: (self class kinds indexOf: kind).

"rc6's UnitKind name, as its conflict texts spell it ('ROOT_PRESENCE')."
PBUnit >> enumName
  ^ self kindName collect: [:ch | ch asUppercase].

PBUnit >> isFine
  ^ self class fineKinds includes: kind.

"rc6's conformance notation of a unit (tests/conformance/test_concurrency_scenarios.py _unit): a new
 Dictionary of kind, root, key (not for a #range unit) and index (only when not nil)."
PBUnit >> asDictionary
  | d |
  d := Dictionary new.
  d at: 'kind' put: self kindName.
  d at: 'root' put: root.
  kind == #range ifFalse: [d at: 'key' put: key].
  index isNil ifFalse: [d at: 'index' put: index].
  ^ d.

PBUnit >> = anObject
  (anObject isClassObject not and: [anObject class == PBUnit]) ifFalse: [^ false].
  ^ kind == anObject kind and: [root = anObject root and: [index = anObject index and: [keyId = anObject _keyId]]].

PBUnit >> hash
  ^ (((kind hash bitXor: root hash * 3) bitXor: index hash * 5) bitXor: keyId hash * 7) \\ 1073741824.

PBUnit >> printOn: aStream
  aStream nextPutAll: 'PBUnit('; nextPutAll: self kindName; nextPutAll: ', '; print: root; nextPutAll: ', ';
    print: key; nextPutAll: ', '; print: index; nextPut: $).

"=== PBReadLog ================================================================"

"The preconditions and ranges of one transaction (rc6 ReadLog; module comment). entries maps a unit to
 { its sequence number. its expected token }; fine maps a root to its count of fine units and ranges;
 whole maps a whole root to true; ranges maps a range to its sequence number; next is the next
 sequence number, shared by units and ranges."
Object subclass: #PBReadLog instanceVariableNames: 'wholeToken entries fine whole ranges next'
  classVariableNames: 'NotComputed'.

"The mark of a base token not computed yet (rc6 _NO_TOKEN), made once when the module loads: a private
 object, which no token can be."
PBReadLog class >> _initializeMarks
  NotComputed isNil ifTrue: [NotComputed := Object new].

"At most this many fine preconditions per collection root; the next one escalates (R66)."
PBReadLog class >> escalationLimit
  ^ 1024.

"At most this many pre-pass rounds catch an index definition change up with the commits published
 since its base (R69); a commit that would need one more conflicts on the whole collection."
PBReadLog class >> indexCatchUpRounds
  ^ 3.

PBReadLog class >> empty
  ^ self wholeToken: nil.

"An empty log whose escalations expect aBlockOrNil value: aRootName (the token of the root's base
 value), or nil without a block."
PBReadLog class >> wholeToken: aBlockOrNil
  ^ self basicNew _setWholeToken: aBlockOrNil entries: Dictionary new fine: Dictionary new whole: Dictionary new
    ranges: Dictionary new next: 1.

PBReadLog >> _setWholeToken: aBlock entries: anEntries fine: aFine whole: aWhole ranges: aRanges next: anInteger
  "Runs once, on a fresh instance."
  entries isNil ifFalse: [^ PBUserError signal: 'PBReadLog is immutable'].
  wholeToken := aBlock.
  entries := anEntries.
  fine := aFine.
  whole := aWhole.
  ranges := aRanges.
  next := anInteger.
  ^ self.

PBReadLog >> _entries: anEntries fine: aFine whole: aWhole ranges: aRanges next: anInteger
  ^ self class basicNew _setWholeToken: wholeToken entries: anEntries fine: aFine whole: aWhole ranges: aRanges
    next: anInteger.

"aDictionary copied, with aKey mapped to aValue (a path copy)."
PBReadLog >> _copyOf: aDictionary at: aKey put: aValue
  | copy |
  copy := aDictionary copy.
  copy at: aKey put: aValue.
  ^ copy.

"The log with the precondition (aUnit, aToken), unless aUnit is recorded or covered (module comment)."
PBReadLog >> record: aUnit expected: aToken
  ^ self record: aUnit expected: aToken wholeToken: NotComputed.

"As record:expected:, with aWholeToken the expected token of the root's #whole unit should the record
 escalate it (computed by the caller with _wholeTokenOf:), or NotComputed to compute it here."
PBReadLog >> record: aUnit expected: aToken wholeToken: aWholeToken
  | root count |
  (aUnit isClassObject not and: [aUnit class == PBUnit]) ifFalse: [
    ^ PBValidationError signal: 'PBReadLog record: a PBUnit was expected, not ' , aUnit printString].
  (entries includesKey: aUnit) ifTrue: [^ self].
  root := aUnit root.
  aUnit kind == #whole ifTrue: [^ self _whole: root expected: aToken].
  (root notNil and: [aUnit isFine]) ifFalse: [^ self _with: aUnit expected: aToken fine: fine].
  (whole includesKey: root) ifTrue: [^ self].
  count := fine at: root ifAbsent: [0].
  count >= self class escalationLimit ifTrue: [^ self _whole: root expected: (self _token: aWholeToken of: root)].
  ^ self _with: aUnit expected: aToken fine: (self _copyOf: fine at: root put: count + 1).

"The root whose escalation recording aUnit makes (so the base token is needed), else nil."
PBReadLog >> _escalatedBy: aUnit
  | root |
  (entries includesKey: aUnit) ifTrue: [^ nil].
  root := aUnit root.
  (aUnit kind == #whole or: [root isNil or: [aUnit isFine not]]) ifTrue: [^ nil].
  (whole includesKey: root) ifTrue: [^ nil].
  ^ (fine at: root ifAbsent: [0]) >= self class escalationLimit ifTrue: [root] ifFalse: [nil].

PBReadLog >> _token: aWholeToken of: aRootName
  ^ aWholeToken == NotComputed ifTrue: [self _wholeTokenOf: aRootName] ifFalse: [aWholeToken].

PBReadLog >> _with: aUnit expected: aToken fine: aFine
  ^ self _entries: (self _copyOf: entries at: aUnit put: { next. aToken }) fine: aFine whole: whole ranges: ranges
    next: next + 1.

PBReadLog >> _wholeTokenOf: aRootName
  ^ wholeToken isNil ifTrue: [nil] ifFalse: [wholeToken value: aRootName].

"The log where aRootName is whole, expecting aToken: its fine units and ranges dropped, its #whole
 unit last (rc6 _make_whole)."
PBReadLog >> _whole: aRootName expected: aToken
  | newEntries newFine newRanges |
  newEntries := Dictionary new.
  entries keysAndValuesDo: [:unit :entry |
    (unit root = aRootName and: [unit isFine]) ifFalse: [newEntries at: unit put: entry]].
  newEntries at: (PBUnit kind: #whole root: aRootName key: nil index: nil) put: { next. aToken }.
  newFine := Dictionary new.
  fine keysAndValuesDo: [:name :count | name = aRootName ifFalse: [newFine at: name put: count]].
  newRanges := Dictionary new.
  ranges keysAndValuesDo: [:range :seq | range root = aRootName ifFalse: [newRanges at: range put: seq]].
  ^ self _entries: newEntries fine: newFine whole: (self _copyOf: whole at: aRootName put: true) ranges: newRanges
    next: next + 1.

PBReadLog >> recordRange: aRange
  ^ self recordRange: aRange covers: nil.

"The log with the range aRange (once; covered when its root is whole). aCoveredOrNil is a range
 aRange contains (a window that grew): when recorded, it is replaced by aRange, which goes last. A
 range is a fine precondition of its root (R66): past the limit, the root escalates (rc6
 record_range)."
PBReadLog >> recordRange: aRange covers: aCoveredOrNil
  ^ self recordRange: aRange covers: aCoveredOrNil wholeToken: NotComputed.

"As recordRange:covers:, with aWholeToken as in record:expected:wholeToken:."
PBReadLog >> recordRange: aRange covers: aCoveredOrNil wholeToken: aWholeToken
  | root old count newRanges |
  (aRange isClassObject not and: [aRange class == PBKeyRange]) ifFalse: [
    ^ PBValidationError signal: 'PBReadLog recordRange: a PBKeyRange was expected, not ' , aRange printString].
  root := aRange root.
  (whole includesKey: root) ifTrue: [^ self].
  old := aCoveredOrNil notNil and: [aCoveredOrNil ~= aRange and: [ranges includesKey: aCoveredOrNil]].
  old ifTrue: [
    newRanges := Dictionary new.
    ranges keysAndValuesDo: [:range :seq | range = aCoveredOrNil ifFalse: [newRanges at: range put: seq]]].
  (ranges includesKey: aRange) ifTrue: [
    old ifFalse: [^ self].
    ^ self _entries: entries fine: (self _copyOf: fine at: root put: (fine at: root) - 1) whole: whole
      ranges: newRanges next: next].
  old ifTrue: [
    newRanges at: aRange put: next.
    ^ self _entries: entries fine: fine whole: whole ranges: newRanges next: next + 1].
  count := fine at: root ifAbsent: [0].
  count < self class escalationLimit ifTrue: [
    ^ self _entries: entries fine: (self _copyOf: fine at: root put: count + 1) whole: whole
      ranges: (self _copyOf: ranges at: aRange put: next) next: next + 1].
  ^ self _whole: root expected: (self _token: aWholeToken of: root).

"The root whose escalation recording aRange (covering aCoveredOrNil) makes, else nil."
PBReadLog >> _escalatedByRange: aRange covers: aCoveredOrNil
  | root |
  root := aRange root.
  (whole includesKey: root) ifTrue: [^ nil].
  (ranges includesKey: aRange) ifTrue: [^ nil].
  (aCoveredOrNil notNil and: [aCoveredOrNil ~= aRange and: [ranges includesKey: aCoveredOrNil]]) ifTrue: [^ nil].
  ^ (fine at: root ifAbsent: [0]) >= self class escalationLimit ifTrue: [root] ifFalse: [nil].

"=== a log held by an Atom ===================================================="

"Records (aUnit, aToken) into the log anAtom holds and answers the log installed (module comment)."
PBReadLog class >> record: aUnit expected: aToken in: anAtom
  ^ self _update: anAtom
    escalates: [:log | log _escalatedBy: aUnit]
    with: [:log :token | log record: aUnit expected: aToken wholeToken: token].

"Records (aUnit, aToken) into the log held by the object anAtom holds (a transaction's PBTxState): aReader
 answers the log of a held object (and may refuse it, as a transaction no longer active), aWriter
 answers the held object with a new log. Answers the log installed, computing an escalation's base
 token as record:expected:in: does."
PBReadLog class >> record: aUnit expected: aToken in: anAtom reading: aReader writing: aWriter
  ^ self _update: anAtom reading: aReader writing: aWriter
    escalates: [:log | log _escalatedBy: aUnit]
    with: [:log :token | log record: aUnit expected: aToken wholeToken: token].

"Records aRange (covering aCoveredOrNil) into the log anAtom holds and answers the log installed."
PBReadLog class >> recordRange: aRange covers: aCoveredOrNil in: anAtom
  ^ self _update: anAtom
    escalates: [:log | log _escalatedByRange: aRange covers: aCoveredOrNil]
    with: [:log :token | log recordRange: aRange covers: aCoveredOrNil wholeToken: token].

"Records aRange (covering aCoveredOrNil) into the log held by the object anAtom holds, read with aReader and
 put back with aWriter, as record:expected:in:reading:writing: does (a reader answering nil records nothing)."
PBReadLog class >> recordRange: aRange covers: aCoveredOrNil in: anAtom reading: aReader writing: aWriter
  ^ self _update: anAtom reading: aReader writing: aWriter
    escalates: [:log | log _escalatedByRange: aRange covers: aCoveredOrNil]
    with: [:log :token | log recordRange: aRange covers: aCoveredOrNil wholeToken: token].

"rc6 ReadLog.record's loop over a compare-and-swap: the base token is computed at most once, never
 between reading the log and installing the new one."
PBReadLog class >> _update: anAtom escalates: anEscalationBlock with: aRecordBlock
  ^ self _update: anAtom reading: [:held | held] writing: [:held :aLog | aLog]
    escalates: anEscalationBlock with: aRecordBlock.

"As _update:escalates:with:, for a log inside the object anAtom holds, read with aReader and put back with
 aWriter. A reader that answers nil records nothing (a transaction whose recording has ended, R47): the
 update answers nil and installs nothing."
PBReadLog class >> _update: anAtom reading: aReader writing: aWriter escalates: anEscalationBlock with: aRecordBlock
  | token held log root new done |
  token := NotComputed.
  done := false.
  [done] whileFalse: [
    held := anAtom value.
    log := aReader value: held.
    log isNil ifTrue: [^ nil].
    root := anEscalationBlock value: log.
    (root notNil and: [token == NotComputed])
      ifTrue: [token := log _wholeTokenOf: root]
      ifFalse: [
        new := aRecordBlock value: log value: token.
        done := new == log or: [anAtom value: (aWriter value: held value: new) ifCurrent: held]]].
  ^ new.

"The log where the recorded aUnit expects aToken (R69, module comment); KeyNotFound when aUnit is not
 recorded."
PBReadLog >> caughtUp: aUnit expected: aToken
  | entry |
  entry := entries at: aUnit ifAbsent: [
    ^ KeyNotFound signal: 'PBReadLog caughtUp: the unit is not recorded: ' , aUnit printString].
  ^ self _entries: (self _copyOf: entries at: aUnit put: { entry at: 1. aToken }) fine: fine whole: whole
    ranges: ranges next: next.

"Whether aUnit itself is recorded (not whether a #whole unit covers it)."
PBReadLog >> includes: aUnit
  ^ entries includesKey: aUnit.

"Whether aRootName has a whole-collection precondition."
PBReadLog >> isWhole: aRootName
  ^ whole includesKey: aRootName.

"The expected token of the recorded aUnit, else aBlock value."
PBReadLog >> expectedFor: aUnit ifAbsent: aBlock
  ^ (entries at: aUnit ifAbsent: [^ aBlock value]) at: 2.

"Whether the log holds no precondition and no range."
PBReadLog >> isEmpty
  ^ entries isEmpty and: [ranges isEmpty].

"unit -> expected token Associations, in first-observation order (a fresh Array)."
PBReadLog >> preconditions
  | all |
  all := OrderedCollection new.
  entries keysAndValuesDo: [:unit :entry | all add: { entry at: 1. unit -> (entry at: 2) }].
  ^ (all asArray sorted: [:a :b | (a at: 1) <= (b at: 1)]) collect: [:each | each at: 2].

"The recorded ranges, in recording order (a fresh Array)."
PBReadLog >> ranges
  | all |
  all := OrderedCollection new.
  ranges keysAndValuesDo: [:range :seq | all add: { seq. range }].
  ^ (all asArray sorted: [:a :b | (a at: 1) <= (b at: 1)]) collect: [:each | each at: 2].

PBReadLog _initializeMarks.

PBReadLog >> printOn: aStream
  aStream nextPutAll: 'PBReadLog('; print: entries size; nextPutAll: ' preconditions, '; print: ranges size;
    nextPutAll: ' ranges)'.

"=== PBRootHeld ================================================================"

"The resumable notification of the root-held scope (rc6 purity.py HOLDING_ROOT): answered true inside
 PBRootHeld during:, unhandled (nil) elsewhere. The publisher builds and saves every root inside it
 (publisher.st), so engine code can tell whether it runs with the space root held."
"The common class of the engine's resumable probes, PBRootHeld and PBExtractionProbe (decisions P4-73, P4-74).
 A probe is resumed by the engine's own scope, or unhandled (nil). An application handler that catches every
 signal may end it instead: PBPurity _probe:onIntercept: makes that loud. It may also retry its protected
 block, which would re-run the read and meet the probe again, for ever: retry and retryUsing:, the two
 selectors of protoST that re-enter a protected block (lib/kernel/exception.st, exception_prims.cpp), are
 refused here with PBInterceptionError, which leaves the retrying handler (a handler does not catch what its
 own block signals) and so ends the loop at its first attempt. reported, an Atom set by new, says whether the
 probe signalled that error already, so the unwind that follows does not signal it a second time."
Notification subclass: #PBEngineProbe instanceVariableNames: 'reported'.

"The PBUserError of an intercepted probe: a handler of the application that catches every signal (on:
 Exception do:) ended, or retried, PBExtractionProbe or PBRootHeld instead of resuming or passing it (decisions
 P4-73, P4-74). protoBaseST only, with no proto_db counterpart (proto_db keeps those scopes in thread-locals,
 which no handler sees), so it is defined here and not in errors.st, whose classes each name one."
PBUserError subclass: #PBInterceptionError.

PBEngineProbe class >> new
  ^ self basicNew _setReported: (Atom on: false).

PBEngineProbe >> _setReported: anAtom
  reported := anAtom.

"Whether the probe has signalled its PBInterceptionError; answers the old value and sets it."
PBEngineProbe >> _report
  | old |
  reported swap: [:was | old := was. true].
  ^ old.

PBEngineProbe >> retry
  self _report.
  ^ PBInterceptionError signal: (PBPurity interceptionText: self class retrying: true).

PBEngineProbe >> retryUsing: aBlock
  ^ self retry.

PBEngineProbe subclass: #PBRootHeld.

PBRootHeld class >> during: aBlock
  ^ aBlock on: PBRootHeld do: [:e | e resume: true].

PBRootHeld class >> isHeld
  ^ PBPurity _probe: self.

"aBlock, with every PBRootHeld it signals that no nearer scope answers answered false (decision P4-74): the
 scope of commit and of newTransactionDo:, which only user code enters, and user code never runs with the
 space root held (P-C). A probe signalled under the root meets the publisher's during: scope first, so this
 scope hides nothing there; it keeps the caller-side probe from reaching a catch-all of the application."
PBRootHeld class >> notHeldDuring: aBlock
  ^ aBlock on: PBRootHeld do: [:e | e resume: false].

"=== PBExtractionProbe, PBPurity ==============================================="

"The resumable notification of the extractor scope (rc6 purity.py _EXTRACTING): answered true inside
 PBPurity extracting:, unhandled (nil) elsewhere. A dynamic scope: it lives on the stack of the
 process that runs the extractor, so no state is shared between actors and nothing is left behind
 when an extractor signals."
PBEngineProbe subclass: #PBExtractionProbe.

"The purity contract of user code the engine calls (rc6 proto_db/purity.py; spec R27, P-C):

  extracting: aBlock           runs aBlock as a key extractor: inside it, every read of a
                               transaction is refused (checkNotExtracting:)
  isExtracting                 whether the caller runs inside an extractor
  checkNotExtracting: aString  PBUserError naming aString when called from inside an extractor
                               (rc6 check_not_extracting): an extractor is a pure function of the value
                               it is given and may not read through a transaction
  checkNotHoldingRoot: aString PBUnexpectedError naming aString when called with the space root held
                               (rc6 check_not_holding_root): no user code runs there (P-C); reaching
                               it is a defect of the engine

 The transaction reads that call checkNotExtracting: are getRootObject:, rootNames, getMutable:,
 snapshotMutable: and mutableNames (PBMutableObject >> get: reads through getMutable:; rc6 guards
 the same five and load, which protoBaseST has no public counterpart of). A recorded read of a linked collection
 is not guarded (as in rc6): it reads the value the extractor was given."
Object subclass: #PBPurity.

PBPurity class >> extracting: aBlock
  ^ aBlock on: PBExtractionProbe do: [:e | e resume: true].

PBPurity class >> isExtracting
  ^ self _probe: PBExtractionProbe.

"Whether the probe aClass (PBExtractionProbe, PBRootHeld) is answered true. The probe is a resumable
 notification, and an application handler that catches every signal (on: Exception do:, protoST matches
 natively and has no handles:) can catch it and end it instead of resuming it (decision P4-73). That unwind
 is detected here (ifCurtailed:) and made loud (P4-74): aBlockOrNil runs (the caller's transaction marks
 itself intercepted), then PBInterceptionError (a PBUserError) is signalled from the unwind, naming the cause and
 the safe idiom; the intercepting handler receives it after the probe. A handler that retries instead has had
 PBInterceptionError from the probe's retry (PBEngineProbe), outside itself; the unwind then signals nothing
 more. A linked collection's mutation and index build mark their transaction when the error passes them
 (PBIndexedCollection >> _markInterceptionDuring:)."
PBPurity class >> _probe: aClass
  ^ self _probe: aClass onIntercept: nil.

PBPurity class >> _probe: aClass onIntercept: aBlockOrNil
  | probe answer |
  probe := aClass new.
  answer := [probe signal] ifCurtailed: [
    aBlockOrNil isNil ifFalse: [aBlockOrNil value].
    probe _report ifFalse: [PBInterceptionError signal: (self interceptionText: aClass retrying: false)]].
  ^ answer == true.

"The text of the PBInterceptionError of an intercepted probe aClass (P4-74): ended, or retried when aBoolean."
PBPurity class >> interceptionText: aClass retrying: aBoolean
  ^ 'A handler that catches every signal (on: Exception do:) '
    , (aBoolean ifTrue: ['retried'] ifFalse: ['intercepted'])
    , ' the engine notification ' , aClass name , ' instead of resuming it: the operation in progress was '
    , 'abandoned and, inside a transaction, the transaction cannot commit. Let resumable signals through: '
    , '[:e | e isResumable ifTrue: [e pass]. ...] (decision P4-73)'.

"The text of the PBInterceptionError of an intercepted probe aClass that was ended (P4-74)."
PBPurity class >> interceptionText: aClass
  ^ self interceptionText: aClass retrying: false.

PBPurity class >> checkNotExtracting: aString
  ^ self checkNotExtracting: aString onIntercept: nil.

"checkNotExtracting: aString, with aBlockOrNil run if a catch-all intercepts the probe (_probe:onIntercept:)."
PBPurity class >> checkNotExtracting: aString onIntercept: aBlockOrNil
  (self _probe: PBExtractionProbe onIntercept: aBlockOrNil) ifTrue: [
    ^ PBUserError signal: aString , ' was called from inside a key extractor: extractors must be pure '
      , 'functions of the value they are given and may not read through a transaction'].

PBPurity class >> checkNotHoldingRoot: aString
  PBRootHeld isHeld ifTrue: [
    ^ PBUnexpectedError signal: aString , ' was reached with the space root held: no user code runs '
      , 'there (P-C); this is a defect of proto_db, please report it'].
