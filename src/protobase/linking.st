"-- linking.st: linked collections, the binding of a collection root to the transaction that reads it --

proto_db's linked collections (proto_db v2.0.0rc6 proto_db/collections/linking.py; its spec section 9,
R40-R47, and section 6, R18, P-B, A-7; plan phase 4, Task 9). aTransaction getRootObject: n on a root
whose value is a fine-grained collection answers a linked copy: a new stub of the base collection's
record (its pointer and storage), outside every cache, that carries a PBLink (the transaction, the root
name, the base pointer) as runtime state, never persisted (R40, R41). The atom the transaction's base
holds is never touched. Every version a mutator derives from a linked version inherits the link (R42) and
carries its own record of intentions (R43); its reads are recorded in the transaction (R44). Only a
version assigned back to its own root in its own transaction publishes its intentions, reapplied on the
current collection at commit (R45, R46, R34). The link is valid while its transaction is active (R47):
afterwards nothing is recorded.

  PBLink transaction: aTx root: aName [basePointer: aPointer]
                          a link; isValid answers whether its transaction is active
  PBLinking isFineGrained: aClass
                          whether a root holding an instance of aClass is a collection root (R1, N5):
                          aClass is one of the six collection classes, or a subclass of one that
                          redefines none of its listed operations (fineGrainedOperationsOf:). The
                          table is a constant set once, when collections.st loads, with no
                          registration selector (pre-flight F14)
  PBLinking linkOf: aValue, linkOf: aValue in: aTx
                          the valid link of a linked collection (of aTx), else nil
  PBLinking recordRead: aCollection unit: aUnit expected: aToken
                          records (aUnit, aToken) in the transaction of aCollection's valid link
  PBLinking recordWhole: aCollection
                          records the #whole unit of the link's root, expecting the token of the
                          root's base value (P-B, R18): what every read records that the class does
                          not list
  PBLinking recordKey: aCollection key: aKey
                          a Dictionary's or HashDictionary's #key unit of aKey (rc6 record_key): aKey
                          is validated first (PBKeys orderKey:, so a list key is PBValidationError
                          before any unit is built); nothing when the unit or the whole root is
                          recorded (R9); a version marked whole records the whole root instead; the
                          token is aCollection's own _unitToken:key: (the version did not write the
                          key, since its first write recorded the unit)
  PBLinking recordPersisted: aLink
                          A-7: a linked version persisted other than as the top-level linked write of
                          its own root (another root, a cell, a record field, inside a tuple, at any
                          depth) publishes its whole content, so its transaction depends on the whole
                          source root: #whole of the link's root, while the transaction is active or
                          in its commit preparation, never later
  PBLinking linkedVersionsIn: aValue do: aBlock
                          evaluates aBlock with each linked version aValue holds at any depth, aValue
                          itself included: the references an encoder of aValue meets, a saved atom
                          not entered (its record cannot hold an object of this process); an
                          unsaved atom shared by two holders is met twice (values are acyclic, and
                          a second record of a unit adds nothing)

Nothing here runs user code (P-C). The classification sends a class only includesSelector: and
superclass, after it has checked, through the metaclasses, that no class side between the class and its
collection class redefines either: a class that does is an object root, and its code never runs (rc6
test_classification_runs_no_code_of_the_class_or_its_metaclass).

The record of intentions (rc6 _changes) is a _PBIntentions chain: immutable, one node per operation,
appended in O(1) and read in order as an Array of operations ({ 'set'. key. stored value } or
{ 'remove'. key })."

Import from: 'protobase/errors'.
Import from: 'protobase/keys'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/preconditions'.

"=== PBLink ===================================================================="

"What binds a linked collection to its transaction (rc6 Link): the transaction, the root's name and the
 storage pointer of the root's base collection. Immutable."
Object subclass: #PBLink instanceVariableNames: 'transaction root basePointer'.

PBLink class >> transaction: aTransaction root: aRootName
  ^ self transaction: aTransaction root: aRootName basePointer: nil.

PBLink class >> transaction: aTransaction root: aRootName basePointer: aPointerOrNil
  aRootName isString ifFalse: [
    ^ PBValidationError signal: 'PBLink: the root is a String, not ' , aRootName printString].
  ^ self basicNew _setTransaction: aTransaction root: aRootName basePointer: aPointerOrNil.

PBLink >> _setTransaction: aTransaction root: aRootName basePointer: aPointer
  "Runs once, on a fresh instance."
  root isNil ifFalse: [^ PBUserError signal: 'PBLink is immutable'].
  transaction := aTransaction.
  root := aRootName.
  basePointer := aPointer.
  ^ self.

PBLink >> transaction
  ^ transaction.

PBLink >> root
  ^ root.

PBLink >> basePointer
  ^ basePointer.

"Whether the link is valid: its transaction is still active (R46, R47)."
PBLink >> isValid
  ^ transaction isActive.

PBLink >> printOn: aStream
  aStream nextPutAll: 'PBLink('; print: root; nextPutAll: ', '; print: basePointer; nextPut: $).

"=== _PBIntentions ============================================================"

"A record of intentions (rc6 _changes): the last operation, the chain before it (nil: none), the
 number of operations and the elements the version wrote (rc6 _written, R9: a runtime keyed tree from
 each element a Set's add: or remove: named to true, nil when none; a read of such an element reveals
 nothing of the base and records nothing). Immutable; a version's record is the chain of the version it
 derives from with its own operation appended."
Object subclass: #_PBIntentions instanceVariableNames: 'op previous size written'.

"The chain aChainOrNil (nil: no operation) with anOp appended, the written tree carried over."
_PBIntentions class >> with: anOp after: aChainOrNil
  ^ self with: anOp after: aChainOrNil written: (aChainOrNil isNil ifTrue: [nil] ifFalse: [aChainOrNil written]).

"The chain aChainOrNil with anOp appended, aTreeOrNil its written tree."
_PBIntentions class >> with: anOp after: aChainOrNil written: aTreeOrNil
  ^ self basicNew _setOp: anOp previous: aChainOrNil
    size: (aChainOrNil isNil ifTrue: [1] ifFalse: [aChainOrNil size + 1]) written: aTreeOrNil.

"The operations of aChainOrNil in order, a fresh Array (empty for nil)."
_PBIntentions class >> operationsOf: aChainOrNil
  ^ aChainOrNil isNil ifTrue: [Array new: 0] ifFalse: [aChainOrNil asArray].

_PBIntentions >> _setOp: anOp previous: aChainOrNil size: anInteger written: aTreeOrNil
  "Runs once, on a fresh instance."
  size isNil ifFalse: [^ PBUserError signal: '_PBIntentions is immutable'].
  op := anOp.
  previous := aChainOrNil.
  size := anInteger.
  written := aTreeOrNil.
  ^ self.

"The written tree (a PBKeyNode tree keyed by element, nil: none)."
_PBIntentions >> written
  ^ written.

_PBIntentions >> size
  ^ size.

_PBIntentions >> asArray
  | out node |
  out := Array new: size.
  node := self.
  size to: 1 by: -1 do: [:i |
    out at: i put: node _op.
    node := node _previous].
  ^ out.

_PBIntentions >> _op
  ^ op.

_PBIntentions >> _previous
  ^ previous.

"=== PBLinking ================================================================="

"The links and the classification (module comment): class side only. FineGrained holds, once the
 collections are loaded, an Array of { class. its listed operations } (rc6 _FINE): a constant."
Object subclass: #PBLinking instanceVariableNames: '' classVariableNames: 'FineGrained'.

"Sets the table of fine-grained classes once (collections.st, when it has defined them): anArray of
 { class. Array of selectors }. A second call is refused: the table is a constant (pre-flight F14)."
PBLinking class >> _initializeFineGrained: anArray
  FineGrained isNil ifFalse: [^ PBUserError signal: 'PBLinking: the fine-grained table is set once'].
  FineGrained := anArray.

"The listed operations of the fine-grained class aClass (one of the six), or nil."
PBLinking class >> fineGrainedOperationsOf: aClass
  FineGrained do: [:entry | (entry at: 1) == aClass ifTrue: [^ entry at: 2]].
  ^ nil.

"The fine-grained class whose metaclass is aMetaclass, or nil."
PBLinking class >> _fineGrainedWithMetaclass: aMetaclass
  FineGrained do: [:entry | (entry at: 1) class == aMetaclass ifTrue: [^ entry at: 1]].
  ^ nil.

"Whether aClass is fine-grained (module comment; rc6 fine_grained, linking.py:316-342): one of the six
 collection classes, or a subclass of one that redefines none of its listed operations. Answers false
 for anything else, a class whose class side between it and that collection class redefines superclass
 or includesSelector: included, without sending it a message that class side answers."
PBLinking class >> isFineGrained: aClass
  | meta base operations cls |
  (aClass isClassObject and: [FineGrained notNil]) ifFalse: [^ false].
  meta := aClass class.
  [base := self _fineGrainedWithMetaclass: meta. base isNil] whileTrue: [
    (meta isNil or: [meta == Object class]) ifTrue: [^ false].
    ((meta includesSelector: #superclass) or: [meta includesSelector: #includesSelector:]) ifTrue: [^ false].
    meta := meta superclass].
  operations := self fineGrainedOperationsOf: base.
  cls := aClass.
  [cls == base] whileFalse: [
    (operations anySatisfy: [:selector | cls includesSelector: selector]) ifTrue: [^ false].
    cls := cls superclass].
  ^ true.

"The link aValue carries when it is a linked collection whose transaction is still active, else nil (rc6
 link_of)."
PBLinking class >> linkOf: aValue
  | link |
  (aValue isClassObject not and: [aValue isKindOf: PBAtom]) ifFalse: [^ nil].
  link := aValue _link.
  (link notNil and: [link isValid]) ifFalse: [^ nil].
  ^ link.

"linkOf: aValue, when its transaction is aTransaction; else nil."
PBLinking class >> linkOf: aValue in: aTransaction
  | link |
  link := self linkOf: aValue.
  (link notNil and: [link transaction == aTransaction]) ifFalse: [^ nil].
  ^ link.

"Records (aUnit, aToken) for a read of the linked aCollection in its transaction (R44); nothing on an
 unlinked collection or after the transaction ended."
PBLinking class >> recordRead: aCollection unit: aUnit expected: aToken
  | link |
  link := self linkOf: aCollection.
  link isNil ifTrue: [^ self].
  link transaction _record: aUnit expected: aToken.

"Records the #whole unit of the root of aCollection's link (P-B, R18), expecting the token of the root's
 base value; nothing where recordRead:unit:expected: records nothing, nor when the root is whole."
PBLinking class >> recordWhole: aCollection
  | link tx |
  link := self linkOf: aCollection.
  link isNil ifTrue: [^ self].
  tx := link transaction.
  (tx _readLog isWhole: link root) ifTrue: [^ self].
  tx _record: (self wholeUnitOf: link root) expected: (tx _baseWholeToken: link root).

"Records the range invariant PBKeyRange(root, anIndexNameOrNil, aLow, aHigh, ...) (bounds are PBOrderKeys, nil
 an open side) for a range read of the linked aCollection (rc6 record_range; R67, R68) and answers it, or nil
 where recordRead:unit:expected: records nothing. A version marked whole records the #whole unit instead
 (P-B) and answers nil. aCoveredOrNil is the range this read recorded before, which the new one contains (a
 window that grew): it is replaced in place (PBReadLog recordRange:covers:)."
PBLinking class >> recordRange: aCollection index: anIndexNameOrNil low: aLow high: aHigh lowInclusive: aBoolean
    highInclusive: anotherBoolean covers: aCoveredOrNil
  | link range |
  link := self linkOf: aCollection.
  link isNil ifTrue: [^ nil].
  aCollection _isWhole ifTrue: [
    self recordWhole: aCollection.
    ^ nil].
  range := PBKeyRange root: link root index: anIndexNameOrNil low: aLow high: aHigh lowInclusive: aBoolean
    highInclusive: anotherBoolean.
  link transaction _recordRange: range covers: aCoveredOrNil.
  ^ range.

"The #whole unit of aRootName."
PBLinking class >> wholeUnitOf: aRootName
  ^ PBUnit kind: #whole root: aRootName key: nil index: nil.

"The #key unit of aKey (a canonical key) of the root of aCollection's link, recorded (rc6 record_key, module
 comment)."
PBLinking class >> recordKey: aCollection key: aKey
  ^ self recordKey: aCollection key: aKey kind: #key fromBase: false.

"The unit aKind (#key, #element, #count, #records) of aKey (canonical) of the root of aCollection's link,
 recorded (rc6 record_key): aKey is validated first (an order key); a whole version records #whole; nothing
 when the unit or the root's #whole is recorded. The expected token is aCollection's own _unitToken:key:
 (the caller knows that this version did not write the unit), or with aBoolean the base collection's, the
 root's value in the transaction's base (a CountedSet count, the records of a RepeatedKeysDictionary key,
 an indexed Set's element: the version's value composes the base's with its own changes, R18)."
PBLinking class >> recordKey: aCollection key: aKey kind: aKind fromBase: aBoolean
  | link tx log unit source |
  link := self linkOf: aCollection.
  link isNil ifTrue: [^ self].
  PBKeys orderKey: aKey.
  aCollection _isWhole ifTrue: [^ self recordWhole: aCollection].
  tx := link transaction.
  log := tx _readLog.
  (log isWhole: link root) ifTrue: [^ self].
  unit := PBUnit kind: aKind root: link root key: aKey index: nil.
  (log includes: unit) ifTrue: [^ self].
  source := aBoolean ifTrue: [tx _baseRootValue: link root] ifFalse: [aCollection].
  tx _record: unit expected: (source _unitToken: aKind key: aKey).

"A-7 (module comment): the #whole unit of aLink's root, in its transaction, while it is active or
 preparing its commit (rc6 record_persisted)."
PBLinking class >> recordPersisted: aLink
  | tx |
  tx := aLink transaction.
  (tx _readLog isWhole: aLink root) ifTrue: [^ self].
  tx _recordPersisted: (self wholeUnitOf: aLink root) expected: (tx _baseWholeToken: aLink root).

"Evaluates aBlock with each linked version aValue holds at any depth, aValue included (module comment):
 the atoms and containers an encoder of aValue meets (an atom's state, a tuple's, a list's and a map's
 items, a map's keys too), a saved atom not entered. Engine code (P-C)."
PBLinking class >> linkedVersionsIn: aValue do: aBlock
  | pending |
  pending := OrderedCollection with: aValue.
  [pending isEmpty] whileFalse: [ | v |
    v := pending removeLast.
    (PBAtom _isAtom: v)
      ifTrue: [
        v _link isNil ifFalse: [aBlock value: v].
        (PBAtom _pointerOf: v) isNil ifTrue: [
          v _state keysAndValuesDo: [:name :field | pending addLast: field]]]
      ifFalse: [
        (v isClassObject not and: [(v isKindOf: PBTuple) or: [v isKindOf: PBFrozenList]]) ifTrue: [
          v asArray do: [:each | pending addLast: each]].
        (v isClassObject not and: [v isKindOf: PBFrozenDict]) ifTrue: [
          v keysAndValuesDo: [:k :each | pending addLast: k; addLast: each]]]].

"The link of any atom: nil but for a linked collection (PBIndexedCollection >> _link)."
PBAtom >> _link
  ^ nil.
