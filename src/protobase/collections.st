"-- collections.st: the collections of format 4, read side --

ProtoBase's collections (format spec v2.0.0rc2, 'Collections'; ProtoBase
proto_db/collections/*.py at the tag), with the read API of the design spec
5.2. Every collection persists count and indexes (a reference to a
PBIndexSet) plus its own fields:

  PBIndexSet                 proto_db.collections.IndexSet: root, a KeyNode tree
                             from index name to index (not a collection)
  PBIndexedCollection        proto_db.collections.IndexedCollection (abstract)
  PBList                     List: root, a PosNode tree of the elements in order
  PBDictionary               Dictionary: root, a KeyNode tree by the order key of
                             the key, node value the mapped value
  PBHashDictionary           HashDictionary: root, a KeyNode tree from the hash
                             key of a key to a bucket tuple of (key, value) tuples
  PBHashBuckets              sets._HashBuckets (abstract): the bucket trees of
  PBSet                      Set (a bucket holds elements) and
  PBCountedSet               CountedSet (a bucket holds (element, count) pairs;
                             count distinct elements, total_count their sum)
  PBRepeatedKeysDictionary   RepeatedKeysDictionary: root, a KeyNode tree by key
                             whose values are non-empty CountedSets of records

Every collection message answers a new version; the receiver never changes
(plan Tasks 15-16). The read messages:

  count, size                  the persisted count (size is the synonym)
  do: aBlock                   the elements, in the collection's own order
  elements                     the same, as an Array
  indexNames, getIndex: aName  the indexes (sorted names; nil when absent)
  PBList >> getAt: i           the element at the 0-based position i; a negative
                               i counts from the end; another i (out of range, not
                               an Integer) is PBValidationError (plan call C15)
  getAt: k, getAt: k default: d, has: k
                               the dictionaries (and has: of the sets): a key is
                               found by its order key, so 1, 1.0 and Decimal 1.00
                               find one key and true another; an unorderable key
                               is PBValidationError (ProtoBase: order_key raises)
  keys, values, items, keysAndValuesDo: aBlock
                               the dictionaries; items are Associations
  countOf: e, items            PBCountedSet (items: element -> count)
  totalCount                   PBCountedSet and PBRepeatedKeysDictionary

The writes (plan Tasks 15 and 16). Each answers a new collection, a new atom
with its own oid (drawn on first need), and leaves the receiver as it was;
values (and keys and elements) pass through PBCodec canonical: at once:

  PBList new, PBDictionary new, PBSet new, ...
                               an empty collection with an empty PBIndexSet
  PBList >> setAt: i value: v, insertAt: i value: v, removeAt: i,
            appendFirst: v, appendLast: v, extend: aCollection,
            sliceFrom: a to: b, head: n, tail: n
                               ProtoBase's List: 0-based positions, a
                               negative one counting from the end; a position
                               out of range or not an Integer is
                               PBValidationError (insertAt: count appends);
                               slices clamp like Python slices (a bound may
                               be nil); extend: of nothing answers the
                               receiver, as ProtoBase's
  PBDictionary >> setAt: k value: v, removeAt: k
  PBHashDictionary >> setAt: k value: v, removeAt: k
                               an absent key's removeAt: answers a new version
                               with the same content, as ProtoBase's
  PBSet >> add: e, remove: e   the same for a present element's add: and an
                               absent element's remove:
  PBCountedSet >> add: e, remove: e
                               one occurrence more or fewer (the last one takes the
                               element out; an absent element's remove: answers a new
                               version with the same content), count and totalCount
                               kept, as ProtoBase's CountedSet
  PBSet >> union: c, intersection: c, difference: c
                               ProtoBase's folds of add: and remove: (c is a
                               set or anything answering do:, not a String):
                               union: adds each element of c in c's order,
                               intersection: removes the receiver's members
                               absent from c in the receiver's order,
                               difference: removes each element of c in c's
                               order; always a new version

Indexes (ProtoBase collections/base.py IndexedCollection; indexed queries, plan
Tasks 4a and 4b, design spec 5.3). Every mutator answers one new version holding the new
content and the new indexes, computed in the same step with the hook order of
ProtoBase's mutator: one add event (PBIndexSet onAdd:) per element that appears,
one remove event per element that leaves, one replace event (onReplace:with:)
when a list position or a dictionary key gets another value. A Dictionary's
indexes see its values; a CountedSet's see each distinct element once (a count
that stays positive fires nothing); slices rebuild every index over the slice. A
blind write (a present element's add:, an absent key's removeAt:) answers the
receiver's index set itself, with no index work (base.py 513-519). Before the
first change, an index written by format 3 (hasMemberTokens false) is rebuilt
from the elements (_current_indexes, D58); a read or a blind write leaves it as
it is. So a version always agrees with its own indexes, the one a transaction
reads back included.

  addIndex: anIndex            a new version holding the index, built over the
                               elements now (anIndex empty build: self: only its
                               definition is used); a name already present is
                               PBValidationError
  removeIndex: aName           a new version without it; an absent name is
                               PBValidationError
  validate                     the placement of the content (PBMisfiledError for
                               an entry its own key does not place, D58), then
                               every index's validate: against the elements

What cannot be maintained keeps its collection read only (design spec 3.3 and
5.4; ruling IQ5a): an index of a kind protoBaseST does not know (an opaque
atom) makes every change PBNotSupportedError naming it. A PBVectorIndex is
maintained like a key-group index (vectors phase V5, Addendum V 2.10): its hooks
run in every mutator, a format-3 one is rebuilt at the first change. An index on an extractor this process has not registered fails any
change that evaluates the extractor (PBValidationError naming it, from PBKeySpec
extract:), as in proto_db; a blind write, removeIndex: or an addIndex: of
another index pass. Nothing is rebuilt or dropped silently, beyond the format-3
rebuild (rebuiltStale:, D58).

No operation log (phase 4, Task 8). The operation logs of rc4's
ConcurrentOptimized classes (opLog, logComplete, isMergeable, consumed,
markConsumed, rebaseOnto:, D33) are retired with the blind-write merge they
served: proto_db v2.0.0rc6 publishes a collection assigned to a root as written,
compared against the base (rc6 R11), and composes concurrent writers of one
collection by the intentions of its linked versions (rc6 sections 5 and 9; Task 9).

The trees are built by PBAvl, as ProtoBase's avl.py builds them, so one
sequence of operations gives the same nodes in both implementations. A hash
dictionary and a set file an entry under _bucketHash: of its key (element),
the hash key (PBKeys hashKey:) unless a subclass overrides it (ProtoBase's
_bucket_hash, the seam its tests use to force collisions; it must stay a pure
function of the value, since persisted trees are ordered by it),
in a bucket, a tuple of the entries of that hash in insertion order (a hash
dictionary's entries are (key, value) tuples, a counted set's (element, count)
tuples); a bucket emptied by a removal
leaves the tree. A new collection writes its fields in the
order ProtoBase sets them: indexes, count, then its own fields for an empty
one, persistedFields for a later version.

These names keep ProtoBase's meaning, which differs from Pharo's for add:,
remove: and removeAt: (design spec 5.3): their result is the new version, and
a statement that discards it changes nothing.

The iteration orders are ProtoBase's: a List by position, a Dictionary and a
RepeatedKeysDictionary by key order; a HashDictionary, a Set and a CountedSet
in tree order (the hash key), then bucket order. A Dictionary's elements (what
its indexes see) are its values; a RepeatedKeysDictionary's are the distinct
records of each key, key by key.

A probe key is made canonical first (PBCodec canonical:, so an Array finds a
list) and then ordered or hashed (PBKeys). A bucket that is not a tuple, or an
entry that is not a pair, is PBCorruptionError."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/keys'.
Import from: 'protobase/codec'.
Import from: 'protobase/avl'.
Import from: 'protobase/linking'.
Import from: 'protobase/preconditions'.
Import from: 'protobase/keygroups'.

"=== the reapplication from prepared keys (rc6 base.py _Reapplying, IntentionConflict, R24, R49) ===

 A commit's preparation (PBTransaction >> _prepareWrites, in the caller, outside the space root) computes,
 with the extractors, the key of every element a linked version's intentions may add, remove or replace,
 in every index of the base collection (PBIndexedCollection >> _preparedKeysOn:): a _PBPreparedKeys. Under
 the root the reapplication (_reappliedOn:keys:) runs on a copy of the current collection whose index set
 carries the table (PBIndexSet >> _withPrepared:; rc6 _Reapplying), and the hooks of PBIndexSet take every
 key from there: no extractor runs under the root (P-C). The table travels with the index sets the
 reapplication derives, is taken off the result, and is never signalled: an application's catch-all
 handler around a mutation sees nothing (review C1). What the table cannot answer is an
 _PBIntentionConflict, which the commit turns into a PBConflictError on its unit."

"An intention of a version cannot be reapplied on the current collection (rc6 IntentionConflict): kind is
 #whole or #indexGroup (then index and key name the group); detail is a block that, given a block
 answering the engine's Python repr of a value, answers the text (the repr is the transaction's, which
 reads no application object, P-C). Internal: the commit converts it (PBTransaction >> _published:...)."
Error subclass: #_PBIntentionConflict instanceVariableNames: 'kind index key detail'.

_PBIntentionConflict class >> kind: aKind index: anIndexName key: aKey detail: aBlock
  ^ self new _setKind: aKind index: anIndexName key: aKey detail: aBlock.

_PBIntentionConflict class >> signalWhole: aBlock
  ^ (self kind: #whole index: nil key: nil detail: aBlock) signal.

_PBIntentionConflict >> _setKind: aKind index: anIndexName key: aKey detail: aBlock
  kind := aKind.
  index := anIndexName.
  key := aKey.
  detail := aBlock.
  ^ self.

_PBIntentionConflict >> kind
  ^ kind.

_PBIntentionConflict >> index
  ^ index.

_PBIntentionConflict >> key
  ^ key.

"The text, values quoted by aReprBlock."
_PBIntentionConflict >> detailWith: aReprBlock
  ^ detail value: aReprBlock.

_PBIntentionConflict >> messageText
  ^ self detailWith: [:v | v printString].

"The keys a commit's preparation computed (rc6 prepare_changes' table): for each index name of the base,
 the key of each element the intentions touch, by element identity (the order key of its member key,
 PBMemberKeys memberOrderKeyOf:: two elements an index stores as one member share their keys). keys is a
 Dictionary from index name to a Dictionary from identity to key, entries the (name, identity, key)
 triples in preparation order. Built once in the caller (_PBPreparedKeys entries:), read only afterwards,
 by the commit's build under the root."
Object subclass: #_PBPreparedKeys instanceVariableNames: 'keys entries'.

"A table of the triples anArray ({ name. identity. key }, in order; a repeated (name, identity) keeps the
 first)."
_PBPreparedKeys class >> entries: anArray
  | byName kept |
  byName := Dictionary new.
  kept := OrderedCollection new.
  anArray do: [:triple | | perIndex |
    perIndex := byName at: (triple at: 1) ifAbsent: [byName at: (triple at: 1) put: Dictionary new].
    (perIndex includesKey: (triple at: 2)) ifFalse: [
      perIndex at: (triple at: 2) put: (triple at: 3).
      kept addLast: triple]].
  ^ self basicNew _setKeys: byName entries: kept asArray.

_PBPreparedKeys >> _setKeys: aDictionary entries: anArray
  keys := aDictionary.
  entries := anArray.
  ^ self.

_PBPreparedKeys >> size
  ^ entries size.

"The prepared key of anElement in the index aName (rc6 _prepared_key): an element the preparation did not
 see (a concurrent commit stored it) is an _PBIntentionConflict on the whole collection."
_PBPreparedKeys >> keyOf: anElement index: aName
  | perIndex identity |
  perIndex := keys at: aName ifAbsent: [nil].
  identity := PBMemberKeys memberOrderKeyOf: anElement.
  (perIndex notNil and: [perIndex includesKey: identity]) ifTrue: [^ perIndex at: identity].
  ^ _PBIntentionConflict signalWhole: [:repr |
    'the element ' , (repr value: anElement) , ' of the current collection has no precomputed key for the index '
      , (repr value: aName) , ' (a concurrent commit stored an element this transaction did not prepare)'].

"After a reapplication (rc6 check_unique_after, R29): an _PBIntentionConflict on the #indexGroup unit when
 a unique index of aCollection holds two elements under a key this table names, in preparation order.
 Engine data only: the keys are the prepared ones, the index an engine class (identity)."
_PBPreparedKeys >> checkUniqueAfter: aCollection
  | indexes seen |
  entries isEmpty ifTrue: [^ self].
  indexes := aCollection _indexes.
  indexes isNil ifTrue: [^ self].
  seen := Set new.
  entries do: [:triple | | name key index okey |
    name := triple at: 1.
    key := triple at: 3.
    index := indexes get: name.
    ((index notNil and: [index class == PBEqualityIndex]) and: [index isUnique and: [PBKeyGroupIndex _countsForUniqueness: key]])
      ifTrue: [
        okey := PBMemberKeys orderKeyOrNil: key.
        (okey notNil and: [(seen includes: { name. okey }) not]) ifTrue: [
          seen add: { name. okey }.
          (index countOfKey: key) > 1 ifTrue: [
            ^ (_PBIntentionConflict kind: #indexGroup index: name key: key detail: [:repr |
              'a concurrent commit added an element with the key ' , (repr value: key) , ' to the unique index '
                , (repr value: name)]) signal]]]].
  ^ self.

"=== PBIndexSet ==============================================================="

PBAtom subclass: #PBIndexSet instanceVariableNames: 'prepared'.

PBIndexSet class >> typeName
  ^ 'proto_db.collections.IndexSet'.

PBIndexSet class >> requiredFields
  ^ #('root').

PBIndexSet class >> persistedFields
  ^ #('root').

"The names of the indexes, sorted."
PBIndexSet >> names
  | out |
  out := OrderedCollection new.
  _PBTree nodesOf: (self _stateAt: 'root') kind: PBKeyNode in: self do: [:node | out add: node key].
  ^ out asArray.

"The indexes by name, a fresh Dictionary (an engine read, for the catch-up of R69)."
PBIndexSet >> _byName
  | out |
  out := Dictionary new.
  _PBTree nodesOf: (self _stateAt: 'root') kind: PBKeyNode in: self do: [:node | out at: node key put: node value].
  ^ out.

"The index named aName, or nil."
PBIndexSet >> get: aName
  | node |
  (aName isString and: [aName isSymbol not]) ifFalse: [^ nil].
  node := _PBTree nodeWithKey: (PBKeys orderKey: aName) of: (self _stateAt: 'root') in: self.
  ^ node isNil ifTrue: [nil] ifFalse: [node value].

PBIndexSet >> size
  ^ _PBTree count: (self _stateAt: 'root') kind: PBKeyNode in: self.

"An empty index set (ProtoBase IndexSet())."
PBIndexSet class >> new
  ^ self _unsavedWithState: (PBFrozenDict withAssociations: { 'root' -> nil }).

PBIndexSet >> isEmpty
  ^ (self _stateAt: 'root') isNil.

"--- writes (proto_db collections/base.py IndexSet, plan Task 3): each answers a new set ---"

"A new index set whose tree is aRoot (IndexSet._new); during a reapplication it carries the prepared keys on."
PBIndexSet >> _withRoot: aRoot
  | set |
  set := self class _unsavedWithState: (PBFrozenDict withAssociations: { 'root' -> aRoot }).
  prepared isNil ifFalse: [set _setPrepared: prepared].
  ^ set.

"--- the prepared keys of a reapplication (rc6 _Reapplying, R49): a runtime field, never persisted ---"

"A new index set of the same tree that carries aPreparedKeys: its hooks, and those of every set derived from
 it, take each key from the table and run no extractor (_reappliedOn:keys:)."
PBIndexSet >> _withPrepared: aPreparedKeys
  ^ (self class _unsavedWithState: (PBFrozenDict withAssociations: { 'root' -> (self _stateAt: 'root') }))
    _setPrepared: aPreparedKeys.

PBIndexSet >> _setPrepared: aPreparedKeys
  prepared isNil ifFalse: [^ PBUserError signal: 'PBIndexSet: the prepared keys of a set are set once'].
  prepared := aPreparedKeys.
  ^ self.

"The prepared keys this set carries (a reapplication is running on it), or nil."
PBIndexSet >> _prepared
  ^ prepared.

"This set without the prepared keys: anOriginal (the set the reapplication started from) when the tree is
 its own, so an untouched set keeps its stored record; otherwise a new set of the same tree."
PBIndexSet >> _withoutPreparedFrom: anOriginal
  (self _stateAt: 'root') == (anOriginal _stateAt: 'root') ifTrue: [^ anOriginal].
  ^ self class _unsavedWithState: (PBFrozenDict withAssociations: { 'root' -> (self _stateAt: 'root') }).

"The name of anIndex (base.py _index_name): a non-empty String; PBValidationError otherwise."
PBIndexSet >> _nameOf: anIndex
  | name |
  name := (anIndex isClassObject not and: [anIndex isKindOf: PBIndex]) ifTrue: [anIndex name] ifFalse: [nil].
  ((name isString and: [name isSymbol not]) and: [name notEmpty]) ifFalse: [
    ^ PBValidationError signal: 'An index needs a non-empty String name, got ' , (PBKeys _preview: name)
      , ' from ' , (PBKeys _preview: anIndex)].
  ^ name.

"The set that also holds anIndex; a name already present is PBValidationError (with_index)."
PBIndexSet >> withIndex: anIndex
  | name |
  name := self _nameOf: anIndex.
  (self get: name) isNil ifFalse: [
    ^ PBValidationError signal: 'An index named ' , (PBCodec repr: name) , ' already exists'].
  ^ self _withRoot: ((PBAvl keyPut: (self _stateAt: 'root') key: name value: anIndex nodeClass: PBKeyNode) at: 1).

"The set without the index aName; an absent name is PBValidationError (without)."
PBIndexSet >> without: aName
  | removed |
  removed := PBAvl keyRemove: (self _stateAt: 'root') key: aName.
  (removed at: 2) ifFalse: [
    ^ PBValidationError signal: 'No index named ' , (PBKeySpec _repr: aName)].
  ^ self _withRoot: (removed at: 1).

"The set after aBlock (index -> new index) on every index, rebuilt balanced; the empty set answers
 itself (IndexSet._map). An index of a kind protoBaseST does not know (an opaque atom) is
 PBNotSupportedError naming it (design spec 3.3); a hook that answers an index of another name is
 PBValidationError."
PBIndexSet >> _map: aBlock
  | pairs |
  self isEmpty ifTrue: [^ self].
  pairs := OrderedCollection new.
  PBAvl keysAndValuesDo: [:name :index |
    | updated |
    updated := aBlock value: (self _known: index name: name).
    ((updated isClassObject not and: [updated isKindOf: PBIndex]) and: [updated name = name]) ifFalse: [
      ^ PBValidationError signal: 'Index ' , (PBCodec repr: name) , ' returned ' , (PBKeys _preview: updated)
        , ' from a hook; hooks must return an index with the same name'].
    pairs addLast: { name. updated }] over: (self _stateAt: 'root').
  ^ self _withRoot: (PBAvl keyFromSorted: pairs asArray nodeClass: PBKeyNode).

"anIndex, an index protoBaseST can maintain the hooks of; an opaque atom (a custom proto_db index
 kind) is PBNotSupportedError naming it: its collection is read only (design spec 3.3, ruling
 IQ5a)."
PBIndexSet >> _known: anIndex name: aName
  (anIndex isClassObject not and: [anIndex isKindOf: PBIndex]) ifTrue: [^ anIndex].
  ^ PBNotSupportedError signal: 'The index ' , (PBCodec repr: aName) , ' is of the type '
    , ((anIndex isKindOf: PBOpaqueAtom) ifTrue: [anIndex typeName] ifFalse: [anIndex class name])
    , ', which protoBaseST does not know: a collection holding it is read only (design spec 3.3)'.

"The set after withAdded: anElement on every index (on_add); during a reapplication withAdded:key:
 checkUnique: false with the prepared key (uniqueness checked on the final state, R29, R49)."
PBIndexSet >> onAdd: anElement
  | table |
  self isEmpty ifTrue: [^ self].
  table := prepared.
  table isNil ifTrue: [^ self _map: [:index | index withAdded: anElement]].
  ^ self _keyedMap: [:index :name |
    index withAdded: anElement key: (table keyOf: anElement index: name) checkUnique: false].

"The set after withRemoved: anElement on every index (on_remove; withRemoved:key: during a
 reapplication)."
PBIndexSet >> onRemove: anElement
  | table |
  self isEmpty ifTrue: [^ self].
  table := prepared.
  table isNil ifTrue: [^ self _map: [:index | index withRemoved: anElement]].
  ^ self _keyedMap: [:index :name | index withRemoved: anElement key: (table keyOf: anElement index: name)].

"The set after withReplaced: anOld with: aNew on every index (on_replace; withReplaced:key:with:key:
 checkUnique: false during a reapplication)."
PBIndexSet >> onReplace: anOld with: aNew
  | table |
  self isEmpty ifTrue: [^ self].
  table := prepared.
  table isNil ifTrue: [^ self _map: [:index | index withReplaced: anOld with: aNew]].
  ^ self _keyedMap: [:index :name |
    index withReplaced: anOld key: (table keyOf: anOld index: name)
      with: aNew key: (table keyOf: aNew index: name) checkUnique: false].

"_map: under the space root, for a reapplication from prepared keys: aBlock (index, name -> new index) on
 every index, each of an engine class that is maintained from keys (PBIndex class >> reappliesFromKeys, by
 identity) with current member tokens; any other is an _PBIntentionConflict on the whole collection (the
 preparation took such a collection whole, so only a concurrent change of the definitions, which the
 #indexDefs precondition refuses first, could bring one here). No message goes to another index."
PBIndexSet >> _keyedMap: aBlock
  | pairs |
  pairs := OrderedCollection new.
  PBAvl keysAndValuesDo: [:name :index |
    (PBIndexSet _isKeyed: index) ifFalse: [
      _PBIntentionConflict signalWhole: [:repr | 'the index ' , (repr value: name) , ' must be rebuilt']].
    pairs addLast: { name. aBlock value: index value: name }] over: (self _stateAt: 'root').
  ^ self _withRoot: (PBAvl keyFromSorted: pairs asArray nodeClass: PBKeyNode).

"Whether anIndex is maintained from precomputed keys with current member tokens (rc6 IndexSet.keyed, for one
 index): its class is PBEqualityIndex or PBRangeIndex, or PBVectorIndex with a backend that files an element
 by its vector alone (exact and hnsw: PBVectorBackend reappliesFromKeys; an ivf_flat index files under the
 current centroids and may retrain, R30, B7), by identity, never a send to the index's class; and it holds
 format-4 member tokens."
PBIndexSet class >> _isKeyed: anIndex
  | cls |
  cls := anIndex class.
  cls == PBVectorIndex ifTrue: [
    ^ (PBVectorBackend named: (anIndex _stateAt: 'backend')) reappliesFromKeys and: [anIndex hasMemberTokens]].
  (cls == PBEqualityIndex or: [cls == PBRangeIndex]) ifFalse: [^ false].
  ^ anIndex hasMemberTokens.

"Whether every index of the set is maintained from precomputed keys (rc6 keyed): what a reapplication under
 the space root needs (R30, B7, B8)."
PBIndexSet >> isKeyed
  PBAvl keysAndValuesDo: [:name :index | (PBIndexSet _isKeyed: index) ifFalse: [^ false]] over: (self _stateAt: 'root').
  ^ true.

"--- the precondition units of the definitions and of the groups (rc6 base.py definitions_token,
 changed_index_groups; R25, R28) ---"

"The token of the set's index definitions, by name (rc6 definitions_token): what the #indexDefs unit
 compares. An index of an engine class (PBEqualityIndex, PBRangeIndex, PBVectorIndex, by identity)
 contributes its _definitionData; any other its type tag (PBAtom _tagOf:), so adding, removing or
 replacing it by another kind is seen, and nothing of an application class runs (P-C)."
PBIndexSet >> definitionsToken
  | defs |
  defs := OrderedCollection new.
  PBAvl keysAndValuesDo: [:name :index | | cls |
    cls := index class.
    defs addLast: (PBTuple withAll: { name.
      ((cls == PBEqualityIndex or: [cls == PBRangeIndex]) or: [cls == PBVectorIndex])
        ifTrue: [index _definitionData]
        ifFalse: [PBTuple withAll: { PBAtom _tagOf: index }] })] over: (self _stateAt: 'root').
  ^ PBTokens of: (PBTuple withAll: defs asArray).

"The token of the group of aKey in the index aName (rc6 group token): the token of the group's data
 (PBKeyGroupIndex >> groupTokenData:) for an orderable key of a PBEqualityIndex or PBRangeIndex (identity);
 nil when the set holds no such index under aName, or the key has no group (NOT_A_UNIT: never equal)."
PBIndexSet >> groupToken: aName key: aKey
  | index cls |
  index := self get: aName.
  index isNil ifTrue: [^ nil].
  cls := index class.
  (cls == PBEqualityIndex or: [cls == PBRangeIndex]) ifFalse: [^ nil].
  (PBMemberKeys orderKeyOrNil: aKey) isNil ifTrue: [^ nil].
  ^ PBTokens of: (index groupTokenData: aKey).

"The set with every index written by format 3 (hasMemberTokens false) rebuilt as empty build: over
 the elements of aCollection (D58), the others kept; the set itself when there is none
 (rebuilt_stale). An atom that is not a PBIndex counts as current, as proto_db's _current does for
 an index without has_current_tokens: its first hook refuses it."
PBIndexSet >> rebuiltStale: aCollection
  | pairs stale |
  self isEmpty ifTrue: [^ self].
  pairs := OrderedCollection new.
  stale := false.
  PBAvl keysAndValuesDo: [:name :index |
    ((index isClassObject not and: [index isKindOf: PBIndex]) and: [index hasMemberTokens not])
      ifTrue: [
        "During a reapplication from prepared keys a stale index is never rebuilt (that runs extractors):
         the preparation takes such a collection whole (B8)."
        prepared isNil ifFalse: [
          _PBIntentionConflict signalWhole: [:repr | 'the index ' , (repr value: name) , ' must be rebuilt']].
        stale := true.
        pairs addLast: { name. index empty build: aCollection }]
      ifFalse: [pairs addLast: { name. index }]] over: (self _stateAt: 'root').
  stale ifFalse: [^ self].
  ^ self _withRoot: (PBAvl keyFromSorted: pairs asArray nodeClass: PBKeyNode).

"=== PBIndexedCollection ======================================================"

PBAtom subclass: #PBIndexedCollection instanceVariableNames: 'link intentions whole definitionsOnly'.

PBIndexedCollection class >> typeName
  ^ 'proto_db.collections.IndexedCollection'.

PBIndexedCollection class >> requiredFields
  ^ #('count' 'indexes').

PBIndexedCollection class >> persistedFields
  ^ #('count' 'indexes').

"--- linked versions (rc6 base.py :22-61, linking.py; phase 4, Task 9) ---

 link, intentions and whole are runtime-only fields, never persisted, compared or hashed (rc6
 _link, _changes and _whole): the PBLink of a version a transaction got from a root, or derived
 from one (R40, R42); the record of intentions of the version (a _PBIntentions chain, nil for none,
 R43); whether an operation the precondition model does not list produced the version (P-B: an
 index change, or a change a class does not log), so that it is published as is, under the #whole
 unit of its root. A new version carries the three (_withChanges:logging:). A read of a linked
 version records its unit in the link's transaction (R44): the reads a class lists record their
 own units, every other read the #whole unit of the root (PBLinking recordWhole:). The engine reads
 a collection through the private accessors (_count, _indexes, _totalCount, _state, _stateAt:), which
 record nothing; the public state and stateAt: are unlisted reads (rc6 base.py __getattr__: a read of a
 persisted field by user code records #whole)."

"Sets the runtime fields of a fresh version before it is shared: once; the version is not marked
 definitions only."
PBIndexedCollection >> _setLink: aLinkOrNil intentions: aChainOrNil whole: aBoolean
  ^ self _setLink: aLinkOrNil intentions: aChainOrNil whole: aBoolean definitionsOnly: false.

"Sets the runtime fields of a fresh version before it is shared, once: its link, its record of intentions,
 whether it is whole, and whether it is definitions only (rc6 _definitions_only, R69: a linked version that
 addIndex: and removeIndex: alone derived from its root; _onlyDefinitionsSoFar)."
PBIndexedCollection >> _setLink: aLinkOrNil intentions: aChainOrNil whole: aBoolean definitionsOnly: aDefinitionsOnly
  (link isNil and: [intentions isNil and: [whole isNil and: [definitionsOnly isNil]]]) ifFalse: [
    ^ PBUserError signal: self class name , ': the runtime fields of a version are set once'].
  link := aLinkOrNil.
  intentions := aChainOrNil.
  whole := aBoolean.
  definitionsOnly := aDefinitionsOnly == true.
  ^ self.

"The PBLink this version carries (nil: unlinked), valid or not (PBLinking linkOf: answers a valid one)."
PBIndexedCollection >> _link
  ^ link.

"The record of intentions, a _PBIntentions chain or nil."
PBIndexedCollection >> _intentions
  ^ intentions.

"The operations of the record of intentions, in order (rc6 _changes): a fresh Array."
PBIndexedCollection >> _changes
  ^ _PBIntentions operationsOf: intentions.

"Whether the version is marked whole (P-B)."
PBIndexedCollection >> _isWhole
  ^ whole == true.

"Whether the version is definitions only (rc6 _definitions_only, R69): marked whole, but by index definition
 changes alone, so its commit records the #whole unit at its preparation and may catch the new indexes up
 with concurrent commits instead of conflicting (PBTransaction >> _prepareWrites)."
PBIndexedCollection >> _isDefinitionsOnly
  ^ definitionsOnly == true.

"Whether this version is a linked version with no operation but index definition changes so far (rc6
 _only_definitions_so_far): the first version a transaction derives from a root, or one that only addIndex:
 and removeIndex: produced since."
PBIndexedCollection >> _onlyDefinitionsSoFar
  link isNil ifTrue: [^ false].
  self _changes isEmpty ifFalse: [^ false].
  ^ self _isDefinitionsOnly or: [self _isWhole not].

"Whether the mutators of this class log their intentions (rc6 ConcurrentOptimized with a listed
 _replay_op, and List's own record): Dictionary and HashDictionary (Task 9), Set and CountedSet (Task 11),
 List (Task 12). For the other class, RepeatedKeysDictionary, which protoBaseST keeps read only (P4-10),
 every change of a linked version marks it whole, so it is published as is under its root's #whole unit."
PBIndexedCollection class >> _logsIntentions
  ^ false.

"On a linked version, records the #whole unit of its root (PBLinking recordWhole:): what every read
 does that the class does not list."
PBIndexedCollection >> _recordWhole
  link isNil ifTrue: [^ self].
  PBLinking recordWhole: self.

"The persisted state and the attribute aName (PBAtom >> state, stateAt:): on a linked version, unlisted
 reads, which record the #whole unit of the root (rc6 base.py __getattr__, R18). The engine reads _state
 and _stateAt:."
PBIndexedCollection >> state
  self _recordWhole.
  ^ self _state.

PBIndexedCollection >> stateAt: aName
  self _recordWhole.
  ^ self _stateAt: aName.

"The persisted count; on a linked version it records the #whole unit (R18: a count reveals the base)."
PBIndexedCollection >> count
  self _recordWhole.
  ^ self _count.

"The persisted count, recording nothing (the engine's read)."
PBIndexedCollection >> _count
  ^ _PBTree integer: (self _stateAt: 'count') field: 'count' of: self.

PBIndexedCollection >> size
  ^ self count.

PBIndexedCollection >> isEmpty
  ^ self count = 0.

PBIndexedCollection >> notEmpty
  ^ self isEmpty not.

"The PBIndexSet of the collection (on a linked version, recording the #whole unit)."
PBIndexedCollection >> indexes
  self _recordWhole.
  ^ self _indexes.

"The PBIndexSet of the collection, recording nothing (the engine's read)."
PBIndexedCollection >> _indexes
  | set |
  set := self _stateAt: 'indexes'.
  (set isKindOf: PBIndexSet) ifTrue: [^ set].
  ^ _PBTree node: set kind: PBIndexSet in: self.

"The names of the indexes, sorted. On a linked version it records the #indexDefs unit only (rc6
 index_names, B5): a concurrent change of the definitions conflicts, a change of the content does not."
PBIndexedCollection >> indexNames
  | set |
  self _recordIndexDefinitions.
  set := self _indexes.
  ^ set isNil ifTrue: [#()] ifFalse: [set names].

"The index named aName, or nil. On a linked version it records the #whole unit (an index reveals every
 element) and the #indexDefs unit (rc6 get_index, B5)."
PBIndexedCollection >> getIndex: aName
  | set |
  self _recordWhole.
  self _recordIndexDefinitions.
  set := self _indexes.
  ^ set isNil ifTrue: [nil] ifFalse: [set get: aName].

"--- the index units (rc6 base.py _record_index_definitions, _index_definitions_token, _index_group_token,
 changed_index_groups; R25, R28) ---"

"On a linked version: records the #indexDefs unit of its root, expecting the base's index definitions
 (R25, R8), once; nothing on an unlinked version or after the transaction ended."
PBIndexedCollection >> _recordIndexDefinitions
  | l tx unit |
  l := PBLinking linkOf: self.
  l isNil ifTrue: [^ self].
  tx := l transaction.
  unit := PBUnit kind: #indexDefs root: l root key: nil index: nil.
  (tx _readLog includes: unit) ifTrue: [^ self].
  PBLinking recordRead: self unit: unit expected: (tx _baseRootValue: l root) _indexDefinitionsToken.

"The token of this version's index definitions (PBIndexSet >> definitionsToken; an engine read)."
PBIndexedCollection >> _indexDefinitionsToken
  ^ self _indexSet definitionsToken.

"The token of the group of aKey in the index aName, nil when it is no unit (PBIndexSet >> groupToken:key:;
 an engine read)."
PBIndexedCollection >> _indexGroupToken: aName key: aKey
  ^ self _indexSet groupToken: aName key: aKey.

"The keys whose group of the index aName differs between the receiver and anOther (rc6
 changed_index_groups): the changed keys of the two group trees (PBTreeDiff changedKeysFrom:to:), or nil
 (EVERYTHING) when either version holds no key-group index of an engine class under aName. Engine code."
PBIndexedCollection >> changedIndexGroups: anOther index: aName
  | old new |
  old := self _indexSet get: aName.
  new := anOther _indexSet get: aName.
  ((PBIndexedCollection _hasGroups: old) and: [PBIndexedCollection _hasGroups: new]) ifFalse: [^ nil].
  ^ PBTreeDiff changedKeysFrom: (old _stateAt: 'groups') to: (new _stateAt: 'groups').

"The keyed tree a range precondition on the source anIndexNameOrNil compares (rc6 _range_tree; R67, R68), as
 a one-element Array { the tree's root, nil when empty }: the groups tree of the key-group index of an engine
 class (PBEqualityIndex, PBRangeIndex, by identity) named anIndexNameOrNil; nil (rc6 NOT_A_UNIT) when the
 collection holds no such index, or has no key tree of its own (anIndexNameOrNil nil here). An engine read:
 it records nothing and sends nothing to an application class (P-C)."
PBIndexedCollection >> _rangeTree: anIndexNameOrNil
  | index |
  anIndexNameOrNil isNil ifTrue: [^ nil].
  index := self _indexSet get: anIndexNameOrNil.
  (PBIndexedCollection _hasGroups: index) ifFalse: [^ nil].
  ^ { index _stateAt: 'groups' }.

PBIndexedCollection class >> _hasGroups: anIndexOrNil
  | cls |
  anIndexOrNil isNil ifTrue: [^ false].
  cls := anIndexOrNil class.
  ^ cls == PBEqualityIndex or: [cls == PBRangeIndex].

"--- the commit's preparation (rc6 base.py _intention_elements, prepare_changes, _reapplies_from_keys,
 _reapplied_on; R24, R30, R49) ---"

"Every element reapplying this version's intentions may add, remove or replace on a current collection
 that the preconditions keep equal to aBase where they constrain it: the elements the operations name and
 the stored elements of aBase they touch. nil when the class cannot tell (the default): such a collection
 with indexes takes the whole collection at commit. Engine reads only."
PBIndexedCollection >> _intentionElementsOn: aBase
  ^ nil.

"Whether this version's intentions can be reapplied under the space root from the keys _preparedKeysOn:
 computes against aBase: aBase holds no index, or every index of aBase is maintained from precomputed keys
 with current member tokens (R30, B7, B8) and the class enumerates the elements its intentions touch."
PBIndexedCollection >> _reappliesFromKeysOn: aBase
  | set |
  set := aBase _indexes.
  (set isNil or: [set isEmpty]) ifTrue: [^ true].
  ^ set isKeyed and: [(self _intentionElementsOn: aBase) notNil].

"The preparation of a commit (spec section 8, R24), in the caller, outside the space root: the key of every
 element _intentionElementsOn: aBase names in every index of aBase (the root's base collection), computed
 now with the extractors (PBIndex >> preparedKeyOf:, through PBKeySpec extract: and its PBPurity guards;
 a vector index's key is the canonical vector, R30), as a _PBPreparedKeys. Under the space root the
 reapplication takes every key from there and runs no extractor (R49)."
PBIndexedCollection >> _preparedKeysOn: aBase
  | set elements triples |
  set := aBase _indexes.
  triples := OrderedCollection new.
  (set isNil or: [set isEmpty]) ifTrue: [^ _PBPreparedKeys entries: #()].
  elements := self _intentionElementsOn: aBase.
  elements isNil ifTrue: [
    ^ PBValidationError signal: 'A ' , self class name , ' cannot precompute its index keys'].
  PBAvl keysAndValuesDo: [:name :index |
    elements do: [:element |
      triples addLast: { name. PBMemberKeys memberOrderKeyOf: element. index preparedKeyOf: element }]]
    over: (set _stateAt: 'root').
  ^ _PBPreparedKeys entries: triples asArray.

"aCurrent with this version's intentions reapplied (_reappliedOn:) with every index key taken from
 aPreparedKeys (carried by the index set, PBIndexSet >> _withPrepared:: no extractor runs, R49), then the uniqueness of every unique
 index checked on the final state (R29). An intention the keys cannot serve is an _PBIntentionConflict.
 aPreparedKeys nil: _reappliedOn: itself, the hooks computing the keys."
PBIndexedCollection >> _reappliedOn: aCurrent keys: aPreparedKeys
  | set target final |
  aPreparedKeys isNil ifTrue: [^ self _reappliedOn: aCurrent].
  set := aCurrent _indexes.
  (set isNil or: [set isEmpty]) ifTrue: [^ self _reappliedOn: aCurrent].
  target := self _reappliedOn: (aCurrent _versionWith: { 'indexes' -> (set _withPrepared: aPreparedKeys) }).
  final := target _indexes.
  (final notNil and: [final _prepared notNil]) ifTrue: [
    target := target _versionWith: { 'indexes' -> (final _withoutPreparedFrom: set) }].
  aPreparedKeys checkUniqueAfter: target.
  ^ target.

"A new version of this collection whose persisted fields take aChanges, marked whole (rc6 _with(_whole=
 True)): published as is (P-B)."
PBIndexedCollection >> _wholeWithChanges: aChanges
  ^ (self _versionWith: aChanges) _setLink: link intentions: intentions whole: true definitionsOnly: definitionsOnly.

"The whole version the preparation publishes when the intentions cannot be reapplied from keys (rc6
 _prepare_writes): this version with every index written by format 3 rebuilt now, in the caller (D58,
 B8), marked whole."
PBIndexedCollection >> _wholeRebuilt
  | set |
  set := self _indexes.
  set isNil ifTrue: [^ self _wholeWithChanges: #()].
  ^ self _wholeWithChanges: { 'indexes' -> (set rebuiltStale: self _engineElements) }.

"The elements, recording nothing: those of the unlinked version of the same state (the engine's read of
 the content, for a rebuild in the caller)."
PBIndexedCollection >> _engineElements
  ^ (self _versionWith: #()) elements.

"--- the index catch-up (rc6 base.py _definition_changes, _caught_up, _changed_element_units,
 _unit_elements; R69), in the commit's pre-pass, outside the space root: the extractors of the indexes under
 construction run there, never under the root (P-C) ---"

"{ added. removed } when this version is aBase (the root's base collection) with index definition changes
 only (rc6 _definition_changes): the names of the indexes it built (absent from aBase, or present there
 with another index) and of the indexes of aBase it dropped, each an Array sorted by name. nil when it is
 not: it is not definitions only, another operation ran (_changes), a persisted field other than the
 indexes is not the same value as aBase's (an operation outside the listed ones changed the content), or
 the class differs. Engine reads only: an index of aBase is saved, a new one unsaved, so the two are never
 the same."
PBIndexedCollection >> _definitionChanges: aBase
  | before after added removed |
  (self _isDefinitionsOnly and: [self _changes isEmpty and: [aBase class == self class]]) ifFalse: [^ nil].
  self class _recordShape persisted do: [:field |
    field = 'indexes' ifFalse: [
      (PBIndexedCollection _identical: (self _stateAt: field) to: (aBase _stateAt: field)) ifFalse: [^ nil]]].
  before := aBase _indexSet _byName.
  after := self _indexSet _byName.
  added := (after keys select: [:name |
    (before includesKey: name) not or: [(PBIndexedCollection _identical: (after at: name) to: (before at: name)) not]]) asArray.
  removed := (before keys reject: [:name | after includesKey: name]) asArray.
  ^ { added sort: [:a :b | a <= b]. removed sort: [:a :b | a <= b] }.

"Whether two persisted field values are the same value (rc6 _identical): the same object, the same saved
 atom (by storage pointer: an unsaved atom is the same only as itself), or equal plain values by token.
 Engine reads only."
PBIndexedCollection class >> _identical: aValue to: anotherValue
  | a b |
  aValue == anotherValue ifTrue: [^ true].
  ((PBAtom _isAtom: aValue) or: [PBAtom _isAtom: anotherValue]) ifTrue: [
    ((PBAtom _isAtom: aValue) and: [PBAtom _isAtom: anotherValue]) ifFalse: [^ false].
    a := PBAtom _pointerOf: aValue.
    b := PBAtom _pointerOf: anotherValue.
    ^ a notNil and: [a = b]].
  ^ PBTokens same: (PBTokens of: aValue) as: (PBTokens of: anotherValue).

"The catch-up of R69 (rc6 _caught_up), in the pre-pass, outside the space root: this version holds
 aPrevious's content with the indexes named in anAdded built over it; answers aCurrent's content (a newer
 committed version of the root aRootName, of the same class and index definitions as aPrevious) with
 aCurrent's indexes, those named in anAdded and aRemoved taken out, and each index of anAdded brought from
 aPrevious's elements to aCurrent's: the elements of every unit the diff aPrevious -> aCurrent reports
 changed (_changedElementUnitsTo:root:) are removed (as aPrevious holds them) and added (as aCurrent does).
 Every removal runs before any addition (A-5): an element that moved between units (two keys swapping their
 values) never meets itself in a unique index. When the diff cannot name the units (#whole) or the class
 cannot list a unit's elements (_unitElements:key: nil), the index is rebuilt from aCurrent's elements.
 A unique index that refuses aCurrent's elements (a concurrent commit stored a duplicate key) is an
 _PBIntentionConflict on the whole collection (R29): the commit conflicts, and its retry's addIndex: meets
 the duplicate itself (PBValidationError). The answer is whole, definitions only, and keeps this version's
 link and record of intentions (none)."
PBIndexedCollection >> _caughtUp: aPrevious current: aCurrent added: anAdded removed: aRemoved root: aRootName
  | own built removals additions indexes |
  own := self _indexSet.
  built := anAdded collect: [:name | name -> (own get: name)].
  built isEmpty ifFalse: [
    removals := OrderedCollection new.
    additions := OrderedCollection new.
    (aPrevious _changedElementUnitsTo: aCurrent root: aRootName) do: [:unit | | old new |
      removals isNil ifFalse: [
        unit kind == #whole
          ifTrue: [removals := nil]
          ifFalse: [
            old := aPrevious _unitElements: unit kind key: unit key.
            new := aCurrent _unitElements: unit kind key: unit key.
            (old isNil or: [new isNil])
              ifTrue: [removals := nil]
              ifFalse: [removals addAll: old. additions addAll: new]]]].
    built := built collect: [:pair | | index |
      index := pair value.
      removals isNil
        ifTrue: [index := PBIndexedCollection _unique: index name: pair key during: [index empty build: aCurrent _engineElements]]
        ifFalse: [
          removals do: [:element | index := index withRemoved: element].
          index := PBIndexedCollection _unique: index name: pair key during: [
            additions inject: index into: [:acc :element | acc withAdded: element]]].
      pair key -> index]].
  indexes := aCurrent _indexSet.
  (anAdded , aRemoved) do: [:name | (indexes get: name) isNil ifFalse: [indexes := indexes without: name]].
  built do: [:pair | indexes := indexes withIndex: pair value].
  ^ (aCurrent _versionWith: { 'indexes' -> indexes }) _setLink: link intentions: intentions whole: true definitionsOnly: true.

"aBlock (a change of anIndex, the index named aName), with a PBValidationError of a unique index turned
 into an _PBIntentionConflict on the whole collection (rc6 _unique_conflict, R29); any other index's error
 passes."
PBIndexedCollection class >> _unique: anIndex name: aName during: aBlock
  | failure result |
  anIndex isUnique ifFalse: [^ aBlock value].
  failure := nil.
  result := aBlock on: PBValidationError do: [:e | failure := e messageText. e return: nil].
  failure isNil ifTrue: [^ result].
  ^ _PBIntentionConflict signalWhole: [:repr |
    'the unique index ' , (repr value: aName) , ' cannot take a concurrent commit''s elements: ' , failure].

"The units of the root aRootName whose elements may differ between this version and anOther (rc6
 _changed_element_units, R69): changedUnitsTo:root: by default, which covers every element of a keyed
 class."
PBIndexedCollection >> _changedElementUnitsTo: anOther root: aRootName
  ^ self changedUnitsTo: anOther root: aRootName.

"The elements (as elements yields them) that the unit aKind of the canonical collection key aKey holds in
 this version, for the catch-up of R69 (rc6 _unit_elements); nil when the class cannot tell (the default:
 the index is rebuilt instead). Engine reads only."
PBIndexedCollection >> _unitElements: aKind key: aKey
  ^ nil.

"Evaluates aBlock with each element (what the indexes see), in order."
PBIndexedCollection >> do: aBlock
  ^ PBNotSupportedError signal: self class name , ': ' , self class typeName , ' is abstract: it has no elements'.

"A full-scan plan over this collection (base.py as_query_plan): a PBCollectionScan, from which
 the planner reads the collection's indexes. On a linked version it records the #whole unit (rc6
 R22: every query plan over a collection starts here)."
PBIndexedCollection >> asQueryPlan
  self _recordWhole.
  ^ PBCollectionScan on: self.

"The elements aStart .. aStop - 1 of do: (aStop nil: to the end) without producing the earlier
 ones, as a new Array, or nil when the structure cannot seek (base.py _scan_window: the default).
 A collection that answers an Array makes count the number of elements do: evaluates (D56). The
 caller has checked the bounds (non-negative Integers, aStop possibly nil)."
PBIndexedCollection >> _scanWindowFrom: aStart to: aStop
  ^ nil.

"Whether a subclass of aClass up to the receiver's class redefines do:, so its elements are not
 the tree's in order and cannot be windowed by position (lists.py and dictionaries.py
 _scan_window: type(self).elements is not List.elements)."
PBIndexedCollection >> _redefinesDoBelow: aClass
  | cls |
  cls := self class.
  [cls == aClass] whileFalse: [
    (cls includesSelector: #do:) ifTrue: [^ true].
    cls := cls superclass].
  ^ false.

"The elements, in order, as an Array."
PBIndexedCollection >> elements
  | out |
  out := OrderedCollection new.
  self do: [:each | out add: each].
  ^ out asArray.

"The canonical form of a probe key."
PBIndexedCollection >> _probe: aKey
  ^ PBCodec canonical: aKey.

"aValue canonical, a PBValidationError of the codec naming aRole of this
 collection ('PBList element', 'PBDictionary key'), as ProtoBase's
 canonical_for names the List's element."
PBIndexedCollection >> _canonical: aValue as: aRole
  ^ PBCodec canonical: aValue for: [self class name , ' ' , aRole].

"As _canonical:as:, refused (PBValidationError) also when the anInteger
 containers aWrapper adds around the value in a stored node would make it nest
 deeper than PBCodec maxValueDepth: at the call, not at commit (ProtoBase
 check_wrapped)."
PBIndexedCollection >> _canonical: aValue as: aRole wrapping: anInteger by: aWrapper
  ^ PBCodec check: (self _canonical: aValue as: aRole) wrapping: anInteger
    holder: self class name , ' ' , aRole wrapper: aWrapper.

"--- new versions ---"

"An empty collection of this class (ProtoBase's constructor): no elements, an
 empty PBIndexSet, and the fields in the order ProtoBase sets them (indexes,
 count, then the class's own)."
PBIndexedCollection class >> new
  | fields |
  (self == PBIndexedCollection or: [self == PBHashBuckets]) ifTrue: [
    ^ PBNotSupportedError signal: self name , ' is abstract: make a concrete collection'].
  fields := OrderedCollection new.
  fields addLast: 'indexes' -> PBIndexSet new; addLast: 'count' -> 0.
  self persistedFields do: [:f |
    (f = 'count' or: [f = 'indexes']) ifFalse: [fields addLast: f -> (self _emptyValueOf: f)]].
  ^ self _unsavedWithState: (PBFrozenDict withAssociations: fields asArray) tag: nil.

"The value of a field of an empty collection, other than count and indexes."
PBIndexedCollection class >> _emptyValueOf: aField
  ^ nil.

"--- new versions ---"

"A new version with the receiver's content and indexes (ProtoBase _with())."
PBIndexedCollection >> _newVersion
  ^ self _withChanges: #().

"_withChanges: aChanges logging: nil: a change that logs no intention."
PBIndexedCollection >> _withChanges: aChanges
  ^ self _withChanges: aChanges logging: nil.

"A new version of this collection (ProtoBase IndexedCollection._with) whose persisted fields named in
 aChanges (an Array of field -> value Associations) take those values, every other field carried over, in
 persistedFields order. A change of a field the class does not persist is PBUserError (a misspelled field
 would otherwise be dropped). A change that changes nothing (a blind write: setAt:value: of the same
 value, removeAt: of an absent key) passes #() and answers a new version of the same content.
 The version carries the receiver's link and record of intentions, anOpOrNil appended (rc6 _logged),
 and is marked whole when the receiver is, or when a change of content logs no intention (rc6
 whole_unless_logged: an index change, an unlisted operation), or when the receiver is linked and its
 class logs no intention yet (_logsIntentions): such a version is published as is (P-B), never
 reapplied."
PBIndexedCollection >> _withChanges: aChanges logging: anOpOrNil
  ^ self _withChanges: aChanges logging: anOpOrNil writing: nil.

"_withChanges: aChanges logging: anOp, the canonical element anElementOrNil added to the version's written
 tree when it is linked (rc6 written_with, R9: a Set's add: and remove: write their element; nil: nothing
 written). An unlinked version keeps no written tree."
PBIndexedCollection >> _withChanges: aChanges logging: anOpOrNil writing: anElementOrNil
  | version newWhole chain |
  version := self _versionWith: aChanges.
  newWhole := self _isWhole or: [anOpOrNil isNil and: [aChanges notEmpty
    or: [link notNil and: [self class _logsIntentions not]]]].
  (link isNil and: [intentions isNil and: [anOpOrNil isNil and: [newWhole not]]]) ifTrue: [^ version].
  chain := intentions.
  anOpOrNil isNil ifFalse: [
    chain := (link isNil or: [anElementOrNil isNil])
      ifTrue: [_PBIntentions with: anOpOrNil after: intentions]
      ifFalse: [_PBIntentions with: anOpOrNil after: intentions
        written: ((PBAvl keyPut: self _written key: anElementOrNil value: true nodeClass: PBKeyNode) at: 1)]].
  ^ version _setLink: link intentions: chain whole: newWhole definitionsOnly: definitionsOnly.

"The written tree of the version (rc6 _written): a runtime PBKeyNode tree of the elements its own add: and
 remove: named, nil when none."
PBIndexedCollection >> _written
  ^ intentions isNil ifTrue: [nil] ifFalse: [intentions written].

"Whether this version determines the unit of the canonical aKey by its own writes (rc6 wrote, R9): a read
 of that unit reveals nothing of the base and records nothing."
PBIndexedCollection >> _wrote: aKey
  | tree |
  tree := self _written.
  tree isNil ifTrue: [^ false].
  ^ (_PBTree nodeWithKey: (PBKeys orderKey: aKey) of: tree in: self) notNil.

"A new version of the same content marked whole (rc6 _with(_whole=True)): an operation that takes the
 whole collection (a Set's intersection:, P-B)."
PBIndexedCollection >> _wholeVersion
  ^ (self _versionWith: #()) _setLink: link intentions: intentions whole: true definitionsOnly: definitionsOnly.

"Whether the collection holds at least one index (recording nothing: the engine's _indexes)."
PBIndexedCollection >> _holdsIndexes
  | set |
  set := self _indexes.
  ^ set notNil and: [set isEmpty not].

"The receiver when it carries no runtime field, else a new version of the same state that carries none
 (an unlinked engine map, PBDictionary >> _engineAt:put:). PBUserError on a linked version."
PBIndexedCollection >> _withoutIntentions
  link isNil ifFalse: [^ PBUserError signal: self class name , ': a linked version keeps its intentions'].
  (intentions isNil and: [whole isNil and: [definitionsOnly isNil]]) ifTrue: [^ self].
  ^ self _versionWith: #().

"The new atom of _withChanges:, without its runtime fields."
PBIndexedCollection >> _versionWith: aChanges
  | cls shape fields values |
  cls := self class.
  shape := cls _recordShape.
  fields := shape persisted.
  aChanges do: [:change |
    (fields includes: change key) ifFalse: [
      ^ PBUserError signal: cls name , ' has no persisted field ' , change key printString , ' (its fields: '
        , (fields inject: '' into: [:acc :each | acc isEmpty ifTrue: [each] ifFalse: [acc , ', ' , each]]) , ')']].
  values := Array new: fields size.
  1 to: fields size do: [:i |
    | f change |
    f := fields at: i.
    change := aChanges detect: [:each | each key = f] ifNone: [nil].
    values at: i put: (change isNil ifTrue: [self _stateAt: f] ifFalse: [change value])].
  ^ (cls _unsavedWithState: (PBFrozenDict _keys: fields index: shape persistedIndex values: values) tag: nil)
    _publishStorage: self _storage.

"The elements of aCollection (a collection of this module, or anything else
 answering do:, but not a String), read in full, in its order (Python's
 list(other)). aSelector names the caller in the refusal."
PBIndexedCollection >> _elementsOf: aCollection for: aSelector
  | out |
  (aCollection isClassObject not and: [aCollection respondsTo: #do:]) ifFalse: [
    ^ PBValidationError signal: self class name , ' ' , aSelector , ' a collection was expected, not '
      , (PBKeys _preview: aCollection)].
  "A deviation from Python, where list('abc') is 'a', 'b' and 'c': a String's
   elements are Characters, which no format stores."
  aCollection isString ifTrue: [
    ^ PBValidationError signal: self class name , ' ' , aSelector
      , ' a String is one value, not a collection of values (store one String with appendLast:, add: or setAt:value:): '
      , (PBKeys _preview: aCollection)].
  out := OrderedCollection new.
  aCollection do: [:each | out addLast: each].
  ^ out asArray.

"Signals when the collection cannot be written (design spec 3.3, ruling IQ5 as narrowed by
 IQ5a): an index that is not a PBIndex at all (an opaque atom: an index kind protoBaseST does not
 know) is PBNotSupportedError naming it, since maintaining the other indexes and not that one would
 write a stale index. Every PBIndex is maintained, a PBVectorIndex included (exact, hnsw and
 ivf_flat; vectors phase V5, Addendum V 2.10). Nothing is rebuilt or dropped. Every change sends it
 first, addIndex: and removeIndex: included. An extractor this process has not registered is not
 checked here: as in proto_db (keyspec.py 232), only a change that evaluates the extractor fails,
 PBValidationError naming it (PBKeySpec extract:)."
PBIndexedCollection >> _checkWritable: aSelector
  | set |
  set := self _indexes.
  (set isNil or: [set isEmpty]) ifTrue: [^ self].
  PBAvl keysAndValuesDo: [:name :index |
    (index isClassObject not and: [index isKindOf: PBIndex])
      ifFalse: [
        ^ PBNotSupportedError signal: self class name , ' ' , aSelector , ': the index ' , (PBCodec repr: name)
          , ' is of the type '
          , ((index isClassObject not and: [index isKindOf: PBOpaqueAtom])
            ifTrue: [index typeName]
            ifFalse: [(index isClassObject not and: [index isKindOf: PBAtom]) ifTrue: [index class typeName] ifFalse: [index class name]])
          , ', which protoBaseST reads but never writes: a collection holding it is read only (design spec 3.3, ruling IQ5a)']]
    over: (set _stateAt: 'root').
  ^ self.

"--- indexes (ProtoBase collections/base.py IndexedCollection, plan Task 4a) ---"

"The index set to change: the stored one, or an empty one when the record holds
 none (a reader's tolerance; ProtoBase always writes an IndexSet)."
PBIndexedCollection >> _indexSet
  | set |
  set := self _indexes.
  ^ set isNil ifTrue: [PBIndexSet new] ifFalse: [set].

"A new version holding anIndex built over the elements now (base.py add_index):
 only its definition is used, as anIndex empty build: self, never content it may
 hold. A name already present is PBValidationError, checked before the build; a
 build: that answers an index of another name is PBValidationError. The version is
 whole (R26, P-B); on a linked version it records the #indexDefs unit and nothing
 else, and is definitions only while no other operation produced it
 (_onlyDefinitionsSoFar): unless the transaction also reads or writes the
 collection, its commit catches the index up with concurrent commits instead of
 conflicting (R69, PBTransaction >> _prepareWrites)."
PBIndexedCollection >> addIndex: anIndex
  | set name built |
  self _checkWritable: 'addIndex:'.
  "rc6 add_index: the #indexDefs unit first, then the whole collection (R25, R26)."
  self _recordIndexDefinitions.
  set := self _indexSet.
  name := set _nameOf: anIndex.
  (set get: name) isNil ifFalse: [
    ^ PBValidationError signal: 'An index named ' , (PBCodec repr: name) , ' already exists'].
  "rc6 add_index builds over elements() under engine_reads: the build records no read of the content."
  built := self _markInterceptionDuring: [anIndex empty build: self _engineElements].
  ((built isClassObject not and: [built isKindOf: PBIndex]) and: [built name = name]) ifFalse: [
    ^ PBValidationError signal: 'Index ' , (PBCodec repr: name) , ' build: answered ' , (PBKeys _preview: built)
      , '; expected the same name'].
  ^ self _definitionVersionWith: { 'indexes' -> (set withIndex: built) }.

"A new version without the index aName (base.py remove_index); an absent name is
 PBValidationError. Whole and, on a linked version, definitions only as addIndex: is (R25,
 R69)."
PBIndexedCollection >> removeIndex: aName
  self _checkWritable: 'removeIndex:'.
  self _recordIndexDefinitions.
  ^ self _definitionVersionWith: { 'indexes' -> (self _indexSet without: aName) }.

"The version of an index definition change (rc6 add_index and remove_index's _with): aChanges applied,
 marked whole, the receiver's link and intentions carried, definitions only when this version is
 (_onlyDefinitionsSoFar)."
PBIndexedCollection >> _definitionVersionWith: aChanges
  | only |
  only := self _onlyDefinitionsSoFar.
  (link isNil and: [intentions isNil]) ifTrue: [^ (self _versionWith: aChanges) _setLink: nil intentions: nil whole: true].
  ^ (self _versionWith: aChanges) _setLink: link intentions: intentions whole: true definitionsOnly: only.

"Checks this version (base.py validate): the placement of its content
 (_checkPlacement: PBMisfiledError for an entry its own key does not place,
 PBCorruptionError for a broken tree), then every index against the elements
 (PBIndex >> validate:). An index of a kind protoBaseST does not know is
 PBNotSupportedError; a vector index validates as any other (vectors phases V3 to V5);
 an unregistered extractor is PBValidationError naming it. Loads every node: O(n log n).
 On a linked version it records the #whole unit. Answers the receiver."
PBIndexedCollection >> validate
  | set elements |
  self _recordWhole.
  self _checkPlacement.
  set := self _indexSet.
  set isEmpty ifTrue: [^ self].
  elements := self elements.
  set names do: [:name | (set _known: (set get: name) name: name) validate: elements].
  ^ self.

"base.py _check_placement: positional content needs nothing."
PBIndexedCollection >> _checkPlacement
  ^ self.

"PBMisfiledError naming the collection (base.py _misfiled). proto_db's text ends
 with its repair, collection.rebuilt(), which protoBaseST does not port."
PBIndexedCollection >> _misfiled: aString
  ^ PBMisfiledError signal: self class name , ' holds a misfiled entry: ' , aString
    , '. Format 3 wrote built-in subclasses (a (str, Enum) member, a subclass overriding __str__, __float__ or __bytes__) '
    , 'through their own conversion but filed them by their base value (D58); the collection must be rebuilt '
    , '(proto_db: collection.rebuilt())'.

"PBMisfiledError unless the keys of the keyed tree aRoot are in strictly increasing
 order key (base.py check_sorted_keys); then the tree's invariants (PBAvl check:)."
PBIndexedCollection >> _checkSortedKeys: aRoot
  | previous previousKey |
  previous := nil.
  PBAvl keysAndValuesDo: [:key :value |
    | okey |
    okey := PBKeys orderKey: key.
    (previous notNil and: [(previous compareWith: okey) >= 0]) ifTrue: [
      self _misfiled: 'the key ' , (PBKeys _preview: key) , ' is stored after ' , (PBKeys _preview: previousKey)
        , ', which its key order places after it'].
    previous := okey.
    previousKey := key] over: aRoot.
  PBAvl check: aRoot.

"The index set after one element added, removed or replaced (base.py _after_add,
 _after_remove, _after_replace): the hooks run on _currentIndexes. A record that
 holds no index set keeps none."
PBIndexedCollection >> _afterAdd: anElement
  ^ self _currentIndexesThen: [:set | set onAdd: anElement].

PBIndexedCollection >> _afterRemove: anElement
  ^ self _currentIndexesThen: [:set | set onRemove: anElement].

PBIndexedCollection >> _afterReplace: anOld with: aNew
  ^ self _currentIndexesThen: [:set | set onReplace: anOld with: aNew].

"aBlock on the index set ready to be changed (base.py _current_indexes, D58): every
 index written by format 3 (hasMemberTokens false) rebuilt from this version's
 elements first; usually the stored set itself."
PBIndexedCollection >> _currentIndexesThen: aBlock
  | set |
  set := self _indexes.
  set isNil ifTrue: [^ nil].
  ^ self _markInterceptionDuring: [aBlock value: (set rebuiltStale: self)].

"aBlock, which runs extractors (the index hooks, an index build). On a linked version, a PBInterceptionError
 that passes here (a catch-all of the application ended or retried the root-held probe of an extractor call,
 P4-74) marks the transaction intercepted before it goes on: the handler's substitute for the mutation never
 feeds a commit. A collection that is not linked runs aBlock as it is."
PBIndexedCollection >> _markInterceptionDuring: aBlock
  link isNil ifTrue: [^ aBlock value].
  ^ aBlock on: PBInterceptionError do: [:e | link transaction _intercepted. e pass].

"=== PBList ==================================================================="

PBIndexedCollection subclass: #PBList instanceVariableNames: 'appended'.
PBList comment: 'Every message answers a new version; the receiver never changes. Positions are zero-based, as in ProtoBase. getAt: 0 is the first element, and a negative position counts from the end. ProtoBase''s List (proto_db.collections.List): a sequence over a positional AVL tree. setAt:value:, insertAt:value:, removeAt:, appendFirst:, appendLast:, extend:, sliceFrom:to:, head: and tail: answer the new list; a statement that discards the result changes nothing.'.

PBList class >> typeName
  ^ 'proto_db.collections.List'.

PBList class >> requiredFields
  ^ #('root' 'count' 'indexes').

PBList class >> persistedFields
  ^ #('root' 'count' 'indexes').

"--- linked versions (rc6 lists.py; spec sections 5, 6 and 9, R14-R16, R19, R34, R48, A-1; phase 4, Task 12) ---

 A linked version (one a transaction got from a root, or derived from one) records its reads and logs its
 intentions:
   - appendLast: and extend: record nothing and log { 'append'. values }: at commit the values are appended
     at the end of the current list, after the concurrent appends (commit order);
   - setAt:value: of a base position (0 <= i < the base length, the version's count less its own appends)
     records the #position unit of i, expecting the base's item there, and logs { 'set'. i. value }: at
     commit position i must exist in the current list and hold that item (R15), then takes the value;
   - getAt: of a base position records the same #position unit;
   - a getAt: or setAt:value: whose position depends on the length records the #whole unit of the root (A-1;
     P-A over folding by R9): a negative position (normalized against the version's own view), a position
     at or past the base length (one this version appended: 'its own' only while no concurrent append
     moved it) and a position outside the view (the error reveals the length); the version is then
     published as is, or the commit conflicts;
   - insertAt:value:, removeAt:, appendFirst:, sliceFrom:to:, head: and tail: record the #whole unit and
     mark the version whole (R14, R16: insertions are not relocated), so it is published as is and later
     reads add nothing (R19);
   - every other read (count, size, do:, elements, ...) records #whole (P-B).
 appended is the number of items the version's own appends added since it was linked or created (rc6
 _appended): a runtime field, never persisted, set once on a new version (nil: 0). A linked copy starts
 with none (R41), so its base length is its count. The intentions are reapplied on the current list at
 commit (_reappliedOn:, R34): each base position set, then the appended values in one append."

"Its mutators log their intentions (appendLast:, extend:, setAt:value:): a linked version is reapplied by
 position and by append (R48)."
PBList class >> _logsIntentions
  ^ true.

"Sets the appended count of a fresh version before it is shared: once."
PBList >> _setAppended: anInteger
  appended isNil ifFalse: [^ PBUserError signal: 'PBList: the appended count of a version is set once'].
  appended := anInteger.
  ^ self.

"The number of items this version's own appends added since it was linked or created (rc6 _appended)."
PBList >> _appended
  ^ appended isNil ifTrue: [0] ifFalse: [appended].

PBList >> do: aBlock
  self _recordWhole.
  _PBTree nodesOf: (self _stateAt: 'root') kind: PBPosNode in: self do: [:node | aBlock value: node value].

"Items aStart .. aStop - 1 by position, in O(log n + k) (lists.py _scan_window, D56)."
PBList >> _scanWindowFrom: aStart to: aStop
  | stop out left |
  (self _redefinesDoBelow: PBList) ifTrue: [^ nil].
  stop := aStop isNil ifTrue: [self count] ifFalse: [aStop min: self count].
  aStart >= stop ifTrue: [^ Array new: 0].
  out := OrderedCollection new.
  left := stop - aStart.
  self _window: [:v |
      out addLast: v.
      left := left - 1.
      left = 0] from: aStart.
  ^ out asArray.

"Evaluates aBlock with each item from position aStart on until it answers true (an early exit by
 non-local return)."
PBList >> _window: aBlock from: aStart
  PBAvl posDo: [:v | (aBlock value: v) ifTrue: [^ self]]
    over: (_PBTree node: (self _stateAt: 'root') kind: PBPosNode in: self) from: aStart.

"PBValidationError unless anIndex is an Integer (a Boolean is not): checked before anything is recorded."
PBList >> _checkPositionType: anIndex
  (anIndex isInteger and: [anIndex ~~ true and: [anIndex ~~ false]]) ifFalse: [
    ^ PBValidationError signal: 'A list position must be an Integer, not ' , (PBKeys _preview: anIndex)].

"The position anIndex stands for, in 0 .. anUpper (ProtoBase List._position,
 plan call C15): a negative index counts from the end; an index that is not an
 Integer (a Boolean included), or outside, is PBValidationError. Records nothing."
PBList >> _position: anIndex upper: anUpper
  | position |
  self _checkPositionType: anIndex.
  position := anIndex < 0 ifTrue: [anIndex + self _count] ifFalse: [anIndex].
  (position between: 0 and: anUpper) ifFalse: [
    ^ PBValidationError signal: 'List position ' , anIndex printString , ' out of range for a list of '
      , self _count printString].
  ^ position.

"The position of the existing item anIndex, its read recorded on a linked version (rc6 _recorded_position):
 the #position unit for a base position; the #whole unit for a negative index, a position this version
 appended or a position outside the view (each depends on the length, R15, A-1), or on a version marked
 whole. The type is checked before anything is recorded."
PBList >> _recordedPosition: anIndex
  | count |
  self _checkPositionType: anIndex.
  link isNil ifTrue: [^ self _position: anIndex upper: self _count - 1].
  count := self _count.
  (self _isWhole or: [anIndex < 0 or: [anIndex >= (count - self _appended)]]) ifTrue: [
    PBLinking recordWhole: self.
    ^ self _position: anIndex upper: count - 1].
  PBLinking recordKey: self key: anIndex kind: #position fromBase: false.
  ^ anIndex.

"The element at anIndex: 0-based, a negative index counts from the end."
PBList >> getAt: anIndex
  | position |
  position := self _recordedPosition: anIndex.
  ^ (_PBTree nodeAt: position of: (self _stateAt: 'root') in: self) value.

"The token the #position unit of aKey compares (rc6 List._unit_token): the token of the item at that
 position (unboxed, as rc6's pos_get answers it), PBTokens absent when the position does not exist.
 Records nothing; engine reads only (P-C)."
PBList >> _unitToken: aKind key: aKey
  aKind = #position ifFalse: [^ PBUserError signal: self class name , ' has no ' , aKind printString , ' unit'].
  (aKey between: 0 and: self _count - 1) ifFalse: [^ PBTokens absent].
  ^ PBTokens of: (PBAvl posAt: (self _stateAt: 'root') index: aKey).

"The #position units of changedUnitsTo:root:, then those of the positions anOther appended past this
 version's end (rc6 lists.py _changed_element_units, R69): no precondition names them, but their items are
 new elements."
PBList >> _changedElementUnitsTo: anOther root: aRootName
  | units |
  units := self changedUnitsTo: anOther root: aRootName.
  (units anySatisfy: [:unit | unit kind == #whole]) ifTrue: [^ units].
  ^ units , ((self _count to: anOther _count - 1) asArray collect: [:p | PBUnit kind: #position root: aRootName key: p index: nil]).

"The item at the position aKey, for the catch-up of R69 (rc6 lists.py _unit_elements): an Array of it, empty
 past the end; nil for a unit of another kind. Records nothing."
PBList >> _unitElements: aKind key: aKey
  aKind == #position ifFalse: [^ nil].
  (aKey between: 0 and: self _count - 1) ifFalse: [^ #()].
  ^ { (_PBTree nodeAt: aKey of: (self _stateAt: 'root') in: self) value }.

"--- writes (ProtoBase List mutators, lists.py: content and indexes in one step) ---"

"A list whose element at anIndex is aValue (one replace event). The value is made canonical before the
 position is recorded (rc6 set_at): an invalid value records nothing."
PBList >> setAt: anIndex value: aValue
  | value position |
  self _checkWritable: 'setAt:value:'.
  value := self _canonical: aValue as: 'element'.
  position := self _recordedPosition: anIndex.
  ^ self _setPosition: position value: value.

"The write of the canonical aValue at aPosition (0 <= aPosition < count), logged { 'set'. aPosition. aValue };
 it records nothing and makes nothing canonical: the reapplication's replay under the root (P-C) runs it
 too."
PBList >> _setPosition: aPosition value: aValue
  | root old |
  root := self _stateAt: 'root'.
  old := PBAvl posAt: root index: aPosition.
  ^ (self _withChanges: {
        'root' -> (PBAvl posSet: root at: aPosition value: aValue).
        'indexes' -> (self _afterReplace: old with: aValue) }
      logging: { 'set'. aPosition. aValue })
    _setAppended: self _appended.

"The position of a structural operation, in 0 .. anUpper (rc6 _structural): the type checked first, then
 the #whole unit recorded (R14), then the range."
PBList >> _structural: anIndex upper: anUpper
  self _checkPositionType: anIndex.
  self _recordWhole.
  ^ self _position: anIndex upper: anUpper.

"A list with aValue inserted before position anIndex (insertAt: count appends; one
 add event). A structural operation: the whole list (R14)."
PBList >> insertAt: anIndex value: aValue
  | value position |
  self _checkWritable: 'insertAt:value:'.
  value := self _canonical: aValue as: 'element'.
  position := self _structural: anIndex upper: self _count.
  ^ self _wholeWithChanges: {
      'root' -> (PBAvl posInsert: (self _stateAt: 'root') at: position value: value).
      'count' -> (self _count + 1).
      'indexes' -> (self _afterAdd: value) }.

"A list without the element at anIndex (a new list, unlike Pharo's
 removeAt:, which removes in place and answers the element; one remove event). A structural operation: the
 whole list (R14)."
PBList >> removeAt: anIndex
  | position old |
  self _checkWritable: 'removeAt:'.
  position := self _structural: anIndex upper: self _count - 1.
  old := PBAvl posAt: (self _stateAt: 'root') index: position.
  ^ self _wholeWithChanges: {
      'root' -> (PBAvl posRemove: (self _stateAt: 'root') at: position).
      'count' -> (self _count - 1).
      'indexes' -> (self _afterRemove: old) }.

"A list with aValue before the first element. A structural operation (R14)."
PBList >> appendFirst: aValue
  ^ self insertAt: 0 value: aValue.

"A list with aValue after the last element. No precondition: at commit it is appended after the
 concurrent appends (section 5)."
PBList >> appendLast: aValue
  | value |
  self _checkWritable: 'appendLast:'.
  value := self _canonical: aValue as: 'element'.
  ^ self _appendValues: { value }.

"A list with the elements of aCollection (anything answering do:, a PBList
 included, but not a String or Symbol) appended in order (one add event per
 element); read in full before anything is built. An empty aCollection answers
 the receiver, as ProtoBase's extend, an indexed list included. No precondition, as appendLast:."
PBList >> extend: aCollection
  | values |
  "A String is refused (_elementsOf:for:)."
  values := self _elementsOf: aCollection for: 'extend:'.
  1 to: values size do: [:i | values at: i put: (self _canonical: (values at: i) as: 'element')].
  "As ProtoBase: nothing to add answers the receiver before the indexes are
   looked at, so an indexed list answers itself too."
  values isEmpty ifTrue: [^ self].
  self _checkWritable: 'extend:'.
  ^ self _appendValues: values.

"The version with the canonical values anArray appended, logged as one intention { 'append'. values } (rc6
 _appended_with): one value is inserted at the end and several are concatenated as a balanced tree, the
 tree operations (and so the node shapes) rc6's append_last and extend use. It records nothing and makes
 nothing canonical (the reapplication's replay, P-C)."
PBList >> _appendValues: anArray
  | root values |
  root := self _stateAt: 'root'.
  values := Array withAll: anArray.
  ^ (self _withChanges: {
        'root' -> (values size = 1
          ifTrue: [PBAvl posInsert: root at: self _count value: values first]
          ifFalse: [PBAvl posConcat: root with: (PBAvl posFromArray: values)]).
        'count' -> (self _count + values size).
        'indexes' -> (self _currentIndexesThen: [:set |
          | indexes |
          indexes := set.
          values do: [:v | indexes := indexes onAdd: v].
          indexes]) }
      logging: { 'append'. values })
    _setAppended: self _appended + values size.

"rc6 lists.py _intention_elements: each value set or appended, and the item aBase holds at each base
 position set (the item a #position precondition keeps)."
PBList >> _intentionElementsOn: aBase
  | out count |
  out := OrderedCollection new.
  count := aBase _count.
  self _changes do: [:op |
    (op at: 1) = 'append'
      ifTrue: [out addAll: (op at: 2)]
      ifFalse: [
        (op at: 1) = 'set' ifTrue: [
          out addLast: (op at: 3).
          ((op at: 2) >= 0 and: [(op at: 2) < count]) ifTrue: [
            out addLast: (PBAvl posAt: (aBase _stateAt: 'root') index: (op at: 2))]]]].
  ^ out asArray.

"--- reapplication (rc6 List._net_ops, _reapplied_on; R34, R48) ---"

"The record of intentions reduced to what is reapplied (rc6 _net_ops): { the base positions set, as
 position -> value Associations in order of first set, the last value of each. the appended values in
 order, each changed by the setAt:value: calls on it }. (In a transaction a setAt:value: on an appended
 position records the whole list, so such a version is published as is, not reapplied.)"
PBList >> _netOps
  | baseCount sets order appendedValues |
  baseCount := self _count - self _appended.
  sets := Dictionary new.
  order := OrderedCollection new.
  appendedValues := OrderedCollection new.
  self _changes do: [:op |
    (op at: 1) = 'append'
      ifTrue: [appendedValues addAll: (op at: 2)]
      ifFalse: [
        (op at: 1) = 'set' ifFalse: [
          ^ PBValidationError signal: 'A PBList version with the operation ' , (op at: 1) printString
            , ' is whole; it is not reapplied'].
        (op at: 2) < baseCount
          ifTrue: [
            (sets includesKey: (op at: 2)) ifFalse: [order addLast: (op at: 2)].
            sets at: (op at: 2) put: (op at: 3)]
          ifFalse: [appendedValues at: (op at: 2) - baseCount + 1 put: (op at: 3)]]].
  ^ { (order collect: [:p | p -> (sets at: p)]) asArray. appendedValues asArray }.

"aCurrent, the list the root holds now, with this version's intentions applied (rc6 _reapplied_on, R34):
 each base position set (its #position precondition proved it present and unchanged), then the appended
 values at the end, in one append, through the engine writes (_setPosition:value:, _appendValues:):
 nothing is made canonical again and nothing is recorded, as it runs under the root (P-C). Only a version
 that is not whole is reapplied."
PBList >> _reappliedOn: aCurrent
  | net target |
  aCurrent class == self class ifFalse: [
    ^ PBValidationError signal: 'Cannot reapply a ' , self class name , ' on a ' , aCurrent class name].
  self _isWhole ifTrue: [
    ^ PBValidationError signal: 'A whole PBList version is published as is; it is not reapplied'].
  net := self _netOps.
  target := aCurrent.
  (net at: 1) do: [:each | target := target _setPosition: each key value: each value].
  (net at: 2) isEmpty ifFalse: [target := target _appendValues: (net at: 2)].
  ^ target _withoutIntentions.

"--- derived lists ---"

"The list of the elements at aStart .. aStop - 1, with Python slice rules
 (ProtoBase List.slice): a bound may be nil (the start or the end), a negative
 one counts from the end, and both are clamped to the list; a stop before the
 start gives an empty list. A new collection, not an edit of this one: its
 indexes are the same definitions rebuilt (empty build:) over the slice, as
 ProtoBase's (a list without indexes keeps its index set). Built in O(log n) plus
 the index rebuilds. On a linked version it reads the whole list (R14), and the result is marked whole
 (P-B): published as is."
PBList >> sliceFrom: aStart to: aStop
  | n lo hi root set items |
  self _checkWritable: 'sliceFrom:to:'.
  self _recordWhole.
  n := self _count.
  lo := self _sliceBound: aStart default: 0 count: n.
  hi := (self _sliceBound: aStop default: n count: n) max: lo.
  root := PBAvl posSlice: (self _stateAt: 'root') from: lo to: hi.
  set := self _indexes.
  (set isNil or: [set isEmpty]) ifTrue: [^ self _wholeWithChanges: { 'root' -> root. 'count' -> (hi - lo) }].
  items := OrderedCollection new.
  PBAvl posDo: [:v | items addLast: v] over: root.
  items := items asArray.
  ^ self _wholeWithChanges: {
      'root' -> root. 'count' -> (hi - lo). 'indexes' -> (set _map: [:index | index empty build: items]) }.

"The first anInteger elements (sliceFrom: nil to: anInteger: a negative
 anInteger drops elements from the end)."
PBList >> head: anInteger
  ^ self sliceFrom: nil to: anInteger.

"The elements from position anInteger on (sliceFrom: anInteger to: nil: a
 negative anInteger keeps the last elements)."
PBList >> tail: anInteger
  ^ self sliceFrom: anInteger to: nil.

"A slice bound as Python's slice.indices computes it for step 1: nil is
 aDefault, a negative bound counts from the end, and the result is clamped to
 0 .. n. A bound that is not an Integer (a Boolean included) is
 PBValidationError."
PBList >> _sliceBound: aBound default: aDefault count: n
  | b |
  aBound isNil ifTrue: [^ aDefault].
  (aBound isInteger and: [aBound ~~ true and: [aBound ~~ false]]) ifFalse: [
    ^ PBValidationError signal: 'A slice bound must be an Integer or nil, not ' , (PBKeys _preview: aBound)].
  b := aBound < 0 ifTrue: [aBound + n] ifFalse: [aBound].
  ^ (b max: 0) min: n.

"=== PBDictionary ============================================================="

PBIndexedCollection subclass: #PBDictionary.
PBDictionary comment: 'Every message answers a new version; the receiver never changes. ProtoBase''s Dictionary (proto_db.collections.Dictionary): a map over a keyed AVL tree ordered by the order key of the key, so 1, 1.0 and Decimal 1.00 are one key and true another. setAt:value: and removeAt: answer the new dictionary (removeAt: of an absent key a new version with the same content); a statement that discards the result changes nothing.'.

PBDictionary class >> typeName
  ^ 'proto_db.collections.Dictionary'.

PBDictionary class >> requiredFields
  ^ #('root' 'count' 'indexes').

PBDictionary class >> persistedFields
  ^ #('root' 'count' 'indexes').

"Its mutators log their intentions (setAt:value:, removeAt:): a linked version is reapplied per key."
PBDictionary class >> _logsIntentions
  ^ true.

"The node of aKey, or nil; on a linked version it records the #key unit of aKey (rc6 get_at, has:
 spec section 6, R9, R18: a key this version wrote was recorded by its write and records nothing)."
PBDictionary >> _nodeAt: aKey
  | key |
  key := self _probe: aKey.
  link isNil ifFalse: [PBLinking recordKey: self key: key].
  ^ self _storedNodeAt: key.

"The node of the canonical aKey, or nil, recording nothing."
PBDictionary >> _storedNodeAt: aKey
  ^ _PBTree nodeWithKey: (PBKeys orderKey: aKey) of: (self _stateAt: 'root') in: self.

"The stored form of the value of the canonical aKey (a PBValueBox as is, never loaded), or PBTokens
 missing: what the #key unit compares (rc6 _stored_at, D51). Records nothing."
PBDictionary >> _storedAt: aKey
  | node |
  node := self _storedNodeAt: aKey.
  ^ node isNil ifTrue: [PBTokens missing] ifFalse: [node storedValue].

"The value under the canonical aKey, for the catch-up of R69 (rc6 dictionaries.py _unit_elements): an
 Array of it, empty when absent; nil for a unit of another kind. Records nothing."
PBDictionary >> _unitElements: aKind key: aKey
  | node |
  aKind == #key ifFalse: [^ nil].
  node := self _storedNodeAt: aKey.
  ^ node isNil ifTrue: [#()] ifFalse: [{ node value }].

"The token the #key unit of the canonical aKey compares (rc6 _unit_token): the token of the stored
 value (a box by its pointer, never loaded), PBTokens absent for an absent key. Records nothing."
PBDictionary >> _unitToken: aKind key: aKey
  | node |
  aKind = #key ifFalse: [^ PBUserError signal: self class name , ' has no ' , aKind printString , ' unit'].
  ^ PBTokens of: (self _storedAt: aKey).

PBDictionary >> getAt: aKey
  ^ self getAt: aKey default: nil.

PBDictionary >> getAt: aKey default: aDefault
  | node |
  node := self _nodeAt: aKey.
  ^ node isNil ifTrue: [aDefault] ifFalse: [node value].

PBDictionary >> has: aKey
  ^ (self _nodeAt: aKey) notNil.

"Evaluates aBlock with each key and its value, in key order."
PBDictionary >> keysAndValuesDo: aBlock
  self _recordWhole.
  _PBTree nodesOf: (self _stateAt: 'root') kind: PBKeyNode in: self do: [:node |
    aBlock value: node key value: node value].

"The values, in key order (the elements)."
PBDictionary >> do: aBlock
  self keysAndValuesDo: [:k :v | aBlock value: v].

"Values aStart .. aStop - 1 in key order, by the node counts, in O(log n + k) (dictionaries.py
 _scan_window, D56). On a linked version it records what the window reveals (_recordWindowFrom:to:, R68);
 the count it bounds the window by is the engine's read."
PBDictionary >> _scanWindowFrom: aStart to: aStop
  | stop out left count |
  (self _redefinesDoBelow: PBDictionary) ifTrue: [^ nil].
  self _recordWindowFrom: aStart to: aStop.
  count := self _count.
  stop := aStop isNil ifTrue: [count] ifFalse: [aStop min: count].
  aStart >= stop ifTrue: [^ Array new: 0].
  out := OrderedCollection new.
  left := stop - aStart.
  self _window: [:v |
      out addLast: v.
      left := left - 1.
      left = 0] from: aStart.
  ^ out asArray.

"Evaluates aBlock with each value from the aStart-th key on until it answers true (an early exit by
 non-local return)."
PBDictionary >> _window: aBlock from: aStart
  PBAvl keyDo: [:k :v | (aBlock value: v) ifTrue: [^ self]]
    over: (_PBTree node: (self _stateAt: 'root') kind: PBKeyNode in: self) from: aStart.

"On a linked version, records what the positional window aStart .. aStop - 1 reveals (rc6 _record_window;
 R68, A-2: the planner's ordered window): a position depends on every key before it, so the range from the
 first key to the window's last one; the whole collection when the window reaches the end (aStop nil or past
 the count), or when a subclass redefines do:. An empty request reveals nothing. O(log n), no value loaded."
PBDictionary >> _recordWindowFrom: aStart to: aStop
  | count last |
  link isNil ifTrue: [^ self].
  (aStop notNil and: [aStart >= aStop]) ifTrue: [^ self].
  (self _redefinesDoBelow: PBDictionary) ifTrue: [^ self _recordWhole].
  count := self _count.
  (aStop isNil or: [aStop >= count]) ifTrue: [^ self _recordWhole].
  last := _PBTree keyNodeAt: aStop - 1 of: (self _stateAt: 'root') in: self.
  PBLinking recordRange: self index: nil low: nil high: last orderKey lowInclusive: true highInclusive: true covers: nil.

"--- windows of keys (rc6 Dictionary keys(after=); R67, R68) ---"

"The keys strictly after aKey in key order (by order key, so 1 and 1.0 are one key), a new Array. aKey must
 have an order key (PBValidationError otherwise). On a linked version it is a window read that reaches the
 end: the range from aKey to the end (keysAfter:do:)."
PBDictionary >> keysAfter: aKey
  | out |
  out := OrderedCollection new.
  self keysAfter: aKey do: [:k | out addLast: k].
  ^ out asArray.

"Evaluates aBlock with each key strictly after aKey, in key order, lazily: O(log n) to start and O(1) per key
 (rc6 keys(after=)); a non-local return from aBlock ends the walk. On a linked version it is a window read
 (R68): before it gives each key it records the range from aKey (inclusive) to that key, each record widening
 the last one in place (one range per walk, PBReadLog recordRange:covers:), and when the walk reaches the end
 the range from aKey to the end. So a walk left early records the keys it gave, and a key inserted after the
 last one given commits. A whole version records the #whole unit instead."
PBDictionary >> keysAfter: aKey do: aBlock
  | low tree recorded |
  low := PBKeys orderKey: aKey.
  tree := _PBTree node: (self _stateAt: 'root') kind: PBKeyNode in: self.
  (PBLinking linkOf: self) isNil ifTrue: [
    ^ PBAvl nodeDo: [:node | aBlock value: node key]
      over: tree fromOrderKey: low inclusive: false toOrderKey: nil inclusive: true].
  recorded := nil.
  PBAvl nodeDo: [:node |
      recorded := PBLinking recordRange: self index: nil low: low high: node orderKey lowInclusive: true
        highInclusive: true covers: recorded.
      aBlock value: node key]
    over: tree fromOrderKey: low inclusive: false toOrderKey: nil inclusive: true.
  PBLinking recordRange: self index: nil low: low high: nil lowInclusive: true highInclusive: true covers: recorded.

"The keyed tree a range on the source anIndexNameOrNil compares (rc6 _range_tree): nil names the
 dictionary's own key tree. An engine read."
PBDictionary >> _rangeTree: anIndexNameOrNil
  anIndexNameOrNil isNil ifTrue: [^ { self _stateAt: 'root' }].
  ^ super _rangeTree: anIndexNameOrNil.

"--- positional reads (rc6 Dictionary key_at_position, position_of; spec R17, A-4) ---"

"The key at the 0-based position anIndex in key order, by the node counts in O(log n); a negative
 anIndex counts from the end (decision P4-8). A position out of range, or one that is not an Integer
 (a Boolean included), is PBValidationError (rc6 dictionaries.py :222-234). Only PBDictionary has it,
 as rc6's Dictionary: a hash order has no reference (pre-flight F17). On a linked version both record
 the #whole unit (R17)."
PBDictionary >> keyAtPosition: anIndex
  | count position |
  self _recordWhole.
  (anIndex isInteger and: [anIndex ~~ true and: [anIndex ~~ false]]) ifFalse: [
    ^ PBValidationError signal: 'A Dictionary position must be an Integer, not ' , (PBKeys _preview: anIndex)].
  count := self _count.
  position := anIndex < 0 ifTrue: [anIndex + count] ifFalse: [anIndex].
  (position between: 0 and: count - 1) ifFalse: [
    ^ PBValidationError signal: 'Dictionary position ' , anIndex printString , ' out of range for a dictionary of '
      , count printString].
  ^ (_PBTree keyNodeAt: position of: (self _stateAt: 'root') in: self) key.

"The 0-based position of aKey in key order, by the node counts in O(log n); aKey is found by its order
 key (1 and 1.0 are one key). An absent key is PBValidationError (rc6 spec A-4, dictionaries.py
 :236-250), and so is a key that is not orderable."
PBDictionary >> positionOf: aKey
  | key okey root |
  self _recordWhole.
  key := self _canonical: aKey as: 'key'.
  okey := PBKeys orderKey: key.
  root := self _stateAt: 'root'.
  (_PBTree nodeWithKey: okey of: root in: self) isNil ifTrue: [
    ^ PBValidationError signal: 'The key ' , (PBCodec _pyRepr: key) , ' is not in the ' , self class name].
  ^ PBAvl keyCountBelow: root orderKey: okey inclusive: false.

PBDictionary >> keys
  | out |
  out := OrderedCollection new.
  self keysAndValuesDo: [:k :v | out add: k].
  ^ out asArray.

PBDictionary >> values
  ^ self elements.

"key -> value Associations, in key order."
PBDictionary >> items
  | out |
  out := OrderedCollection new.
  self keysAndValuesDo: [:k :v | out add: k -> v].
  ^ out asArray.

"--- writes (ProtoBase Dictionary set_at, remove_at) ---"

"A dictionary with aKey mapped to aValue (a replace event for an existing key,
 an add event for a new one: the indexes see the values). The key must be
 orderable (a list, a map or a NaN is PBValidationError); an existing key keeps
 its stored key object."
PBDictionary >> setAt: aKey value: aValue
  | key |
  self _checkWritable: 'setAt:value:'.
  key := self _canonical: aKey as: 'key'.
  link isNil ifFalse: [PBLinking recordKey: self key: key].
  ^ self _setAt: key value: aValue.

"setAt:value: of the canonical aKey, recording nothing: the value is made canonical and boxed, then
 stored (_setAt:stored:)."
PBDictionary >> _setAt: key value: aValue
  ^ self _setAt: key stored: (_PBTree boxed: (self _canonical: aValue as: 'value')).

"The write of the stored form aStored (a canonical value, boxed when large) under the canonical key,
 recording nothing and sending nothing to the value but the engine's unboxing: the reapplication's replay
 and the engine's own maps, under the root (P-C), store what was made canonical in the caller. Every
 call logs the operation { 'set'. key. stored value }, the stored form kept so that a reapplication
 reuses a saved box (rc6 _set_at, D51); a call that changes nothing is logged as well."
PBDictionary >> _setAt: key stored: aStored
  | stored value put op |
  stored := aStored.
  value := _PBTree unboxed: stored.
  put := PBAvl keyPut: (self _stateAt: 'root') key: key value: stored nodeClass: PBKeyNode.
  op := { 'set'. key. stored }.
  (put at: 2) ifTrue: [
    ^ self _withChanges: { 'root' -> (put at: 1). 'indexes' -> (self _afterReplace: (put at: 3) with: value) }
      logging: op].
  ^ self _withChanges: { 'root' -> (put at: 1). 'count' -> (self _count + 1). 'indexes' -> (self _afterAdd: value) }
    logging: op.

"A dictionary without aKey (a remove event); for an absent key, a new version
 with the same content and indexes (ProtoBase's remove_at). On a linked version it records the #key
 unit of aKey (absent included, spec section 5)."
PBDictionary >> removeAt: aKey
  | key |
  self _checkWritable: 'removeAt:'.
  key := self _canonical: aKey as: 'key'.
  link isNil ifFalse: [PBLinking recordKey: self key: key].
  ^ self _removeAt: key.

"removeAt: of the canonical aKey, recording nothing; logs { 'remove'. key } (rc6 _remove_at)."
PBDictionary >> _removeAt: key
  | removed op |
  removed := PBAvl keyRemove: (self _stateAt: 'root') key: key.
  op := { 'remove'. key }.
  (removed at: 2) ifFalse: [^ self _withChanges: #() logging: op].
  ^ self _withChanges: {
      'root' -> (removed at: 1). 'count' -> (self _count - 1). 'indexes' -> (self _afterRemove: (removed at: 3)) }
    logging: op.

"rc6 dictionaries.py _intention_elements: each value set, and the value aBase holds under each key set or
 removed (the value a #key precondition keeps)."
PBDictionary >> _intentionElementsOn: aBase
  | out |
  out := OrderedCollection new.
  self _changes do: [:op | | node |
    (op at: 1) = 'set' ifTrue: [out addLast: (_PBTree unboxed: (op at: 3))].
    node := aBase _storedNodeAt: (op at: 2).
    node isNil ifFalse: [out addLast: node value]].
  ^ out asArray.

"--- reapplication (rc6 ConcurrentOptimized._reapplied_on, keyed_net_ops; R34, R46) ---"

"The net operations of the record of intentions, per key in order of last occurrence, that leave every
 key as the whole sequence does on any version, exact key form included (rc6 keyed_net_ops): { 'remove'.
 key } when the last operation removes the key; else that remove when the record removed the key, then
 { 'set'. k. v }, k the form of the first set after the last remove and v the value of the last set."
PBIndexedCollection >> _keyedNetOps
  | per ops entries net |
  per := Dictionary new.
  ops := self _changes.
  1 to: ops size do: [:i | | op okey entry |
    op := ops at: i.
    okey := PBKeys orderKey: (op at: 2).
    entry := per at: okey ifAbsent: [{ nil. nil. nil. 0 }].
    (op at: 1) = 'remove'
      ifTrue: [entry := { op. nil. nil. i }]
      ifFalse: [
        (op at: 1) = 'set' ifFalse: [^ PBValidationError signal: 'Unknown keyed op ' , op printString].
        entry := { entry at: 1. (entry at: 2) isNil ifTrue: [op] ifFalse: [entry at: 2]. op. i }].
    per at: okey put: entry].
  entries := per values asSortedCollection: [:a :b | (a at: 4) <= (b at: 4)].
  net := OrderedCollection new.
  entries do: [:entry |
    (entry at: 1) isNil ifFalse: [net addLast: (entry at: 1)].
    (entry at: 2) isNil ifFalse: [
      net addLast: ((entry at: 2) == (entry at: 3)
        ifTrue: [entry at: 2]
        ifFalse: [{ 'set'. (entry at: 2) at: 2. (entry at: 3) at: 3 }])]].
  ^ net asArray.

"aCurrent, the collection the root holds now, with the net intent of this version's record of
 intentions applied (rc6 _reapplied_on, R34): the net operations (_netOps) replayed through aCurrent's
 engine writes (_replayOp:on:; a dictionary's _setAt:stored: and _removeAt: of the canonical key and the
 stored form the operation logged, a set's _add: and _remove:, a counted set's _transform:removes:adds:;
 nothing is made canonical again, nothing is recorded: it runs under the root, P-C). aCurrent is of the receiver's class; a whole version is published as is, never reapplied
 (P-B)."
PBIndexedCollection >> _reappliedOn: aCurrent
  | target |
  aCurrent class == self class ifFalse: [
    ^ PBValidationError signal: 'Cannot reapply a ' , self class name , ' on a ' , aCurrent class name].
  self _isWhole ifTrue: [
    ^ PBValidationError signal: 'A whole version (an index change or an unlisted operation) is published as is; it is not reapplied'].
  "A class that logs no intention yet marks every version derived from a linked one whole: a linked
   version of it that is not whole is the unchanged linked copy, whose net intent is nothing."
  self class _logsIntentions ifFalse: [^ aCurrent].
  target := aCurrent.
  self _netOps do: [:op | target := self _replayOp: op on: target].
  ^ target _withoutIntentions.

"The net operations of the record of intentions that _replayOp:on: replays (rc6 _net_ops): a keyed
 collection's, _keyedNetOps."
PBIndexedCollection >> _netOps
  ^ self _keyedNetOps.

"aTarget with the net operation anOp applied through its engine writes (rc6 _replay_op), recording
 nothing: a keyed collection's { 'set'. key. stored } and { 'remove'. key }."
PBIndexedCollection >> _replayOp: anOp on: aTarget
  (anOp at: 1) = 'set' ifTrue: [^ aTarget _setAt: (anOp at: 2) stored: (anOp at: 3)].
  (anOp at: 1) = 'remove' ifTrue: [^ aTarget _removeAt: (anOp at: 2)].
  ^ PBValidationError signal: 'Unknown keyed op ' , anOp printString.

"The engine's own writes of a map it keeps (the roots and cells of a database root, the databases of a
 space root: transactions.st, publisher.st), under the root: the key is a name (made canonical here, a
 String), the value one the caller made canonical (setRootObject:value:, the mutable writes, the engine's
 own records), stored as is (_setAt:stored:), so no message goes to an application value (P-C). The
 version logs no intention: a record of intentions belongs to the versions an application derives; one
 kept on these maps, which every commit derives from the last, would grow with every commit of the
 process."
PBDictionary >> _engineAt: aKey put: aValue
  self _checkWritable: 'setAt:value:'.
  ^ (self _setAt: (self _canonical: aKey as: 'key') stored: (_PBTree boxed: aValue)) _withoutIntentions.

PBDictionary >> _engineRemoveKey: aKey
  self _checkWritable: 'removeAt:'.
  ^ (self _removeAt: (self _canonical: aKey as: 'key')) _withoutIntentions.

"dictionaries.py Dictionary._check_placement."
PBDictionary >> _checkPlacement
  self _checkSortedKeys: (self _stateAt: 'root').

"=== PBHashDictionary ========================================================="

PBIndexedCollection subclass: #PBHashDictionary.
PBHashDictionary comment: 'Every message answers a new version; the receiver never changes. ProtoBase''s HashDictionary (proto_db.collections.HashDictionary): a map over a keyed AVL tree from the hash key of a key to a bucket tuple of (key, value) tuples; keys are equal by order key, so 1, 1.0 and Decimal 1.00 are one key and true another. setAt:value: and removeAt: answer the new dictionary (removeAt: of an absent key a new version with the same content); a statement that discards the result changes nothing.'.

PBHashDictionary class >> typeName
  ^ 'proto_db.collections.HashDictionary'.

PBHashDictionary class >> requiredFields
  ^ #('root' 'count' 'indexes').

PBHashDictionary class >> persistedFields
  ^ #('root' 'count' 'indexes').

"Its mutators log their intentions (setAt:value:, removeAt:): a linked version is reapplied per key."
PBHashDictionary class >> _logsIntentions
  ^ true.

"The hash a key is filed under (ProtoBase HashDictionary._bucket_hash): its
 hash key. A subclass may override it (to force collisions in a test), but
 it must stay a pure function of the key's value."
PBHashDictionary >> _bucketHash: aCanonical
  ^ PBKeys hashKey: aCanonical.

"The (key, value) entry of aKey, or nil."
"The (key, value) entry of aKey, or nil; on a linked version it records the #key unit of aKey (as
 PBDictionary >> _nodeAt:)."
PBHashDictionary >> _entryAt: aKey
  | key |
  key := self _probe: aKey.
  link isNil ifFalse: [PBLinking recordKey: self key: key].
  ^ self _storedEntryAt: key.

"The entry of the canonical aKey, or nil, recording nothing."
PBHashDictionary >> _storedEntryAt: aKey
  | found |
  found := _PBBuckets find: aKey in: (self _stateAt: 'root') pairs: true owner: self.
  ^ (found at: 3) = 0 ifTrue: [nil] ifFalse: [(found at: 2) at: (found at: 3)].

"The token the #key unit of the canonical aKey compares: the token of the value its bucket stores
 inline (rc6 hash_dictionaries.py _unit_token), PBTokens absent for an absent key. Records nothing."
PBHashDictionary >> _unitToken: aKind key: aKey
  aKind = #key ifFalse: [^ PBUserError signal: self class name , ' has no ' , aKind printString , ' unit'].
  ^ PBTokens of: (self _storedAt: aKey).

"The value under the canonical aKey, for the catch-up of R69 (rc6 hash_dictionaries.py _unit_elements): an
 Array of it, empty when absent; nil for a unit of another kind. Records nothing."
PBHashDictionary >> _unitElements: aKind key: aKey
  | entry |
  aKind == #key ifFalse: [^ nil].
  entry := self _storedEntryAt: aKey.
  ^ entry isNil ifTrue: [#()] ifFalse: [{ entry at: 2 }].

"The value of the canonical aKey as its bucket stores it, or PBTokens missing (rc6 _stored_at). Records
 nothing."
PBHashDictionary >> _storedAt: aKey
  | entry |
  entry := self _storedEntryAt: aKey.
  ^ entry isNil ifTrue: [PBTokens missing] ifFalse: [entry at: 2].

"rc6 hash_dictionaries.py _intention_elements: each value set, and the value aBase holds under each key
 set or removed."
PBHashDictionary >> _intentionElementsOn: aBase
  | out |
  out := OrderedCollection new.
  self _changes do: [:op | | entry |
    (op at: 1) = 'set' ifTrue: [out addLast: (op at: 3)].
    entry := aBase _storedEntryAt: (op at: 2).
    entry isNil ifFalse: [out addLast: (entry at: 2)]].
  ^ out asArray.

PBHashDictionary >> getAt: aKey
  ^ self getAt: aKey default: nil.

PBHashDictionary >> getAt: aKey default: aDefault
  | entry |
  entry := self _entryAt: aKey.
  ^ entry isNil ifTrue: [aDefault] ifFalse: [entry at: 2].

PBHashDictionary >> has: aKey
  ^ (self _entryAt: aKey) notNil.

"Evaluates aBlock with each key and its value: tree order, then bucket order."
PBHashDictionary >> keysAndValuesDo: aBlock
  self _recordWhole.
  _PBTree nodesOf: (self _stateAt: 'root') kind: PBKeyNode in: self do: [:node |
    (_PBBuckets entriesOf: node value pairs: true in: self) do: [:entry |
      aBlock value: (entry at: 1) value: (entry at: 2)]].

PBHashDictionary >> do: aBlock
  self keysAndValuesDo: [:k :v | aBlock value: v].

PBHashDictionary >> keys
  | out |
  out := OrderedCollection new.
  self keysAndValuesDo: [:k :v | out add: k].
  ^ out asArray.

PBHashDictionary >> values
  ^ self elements.

PBHashDictionary >> items
  | out |
  out := OrderedCollection new.
  self keysAndValuesDo: [:k :v | out add: k -> v].
  ^ out asArray.

"--- writes (ProtoBase HashDictionary set_at, remove_at) ---"

"The MessagePack containers a bucket node value adds around a key and its
 value (format spec, 'Value nesting depth'): the bucket tuple and the entry
 (key, value), two @tup (ProtoBase HashDictionary.ENTRY_WRAPPING)."
PBHashDictionary class >> entryWrapping
  ^ 4.

PBHashDictionary class >> wrapper
  ^ 'its bucket entry (key, value) in its bucket tuple'.

"A hash dictionary with aKey mapped to aValue (a replace event for an existing
 key, an add event for a new one). The key must be hashable and
 orderable (a list, a map or a NaN is PBValidationError); an existing key
 keeps its stored key object and its place in the bucket."
PBHashDictionary >> setAt: aKey value: aValue
  | key |
  self _checkWritable: 'setAt:value:'.
  key := self _canonical: aKey as: 'key' wrapping: self class entryWrapping by: self class wrapper.
  link isNil ifFalse: [PBLinking recordKey: self key: key].
  ^ self _setAt: key value: aValue.

"setAt:value: of the canonical aKey, recording nothing: the value is made canonical, then stored
 (_setAt:stored:)."
PBHashDictionary >> _setAt: key value: aValue
  ^ self _setAt: key stored: (self _canonical: aValue as: 'value' wrapping: self class entryWrapping by: self class wrapper).

"The write of the canonical value aStored (stored inline) under the canonical key, recording nothing and
 sending nothing to the value (as PBDictionary >> _setAt:stored:); every call logs { 'set'. key. value }."
PBHashDictionary >> _setAt: key stored: aStored
  | value found entries position old op |
  value := aStored.
  found := _PBBuckets find: key in: (self _stateAt: 'root') pairs: true owner: self.
  entries := found at: 2.
  position := found at: 3.
  op := { 'set'. key. value }.
  position > 0 ifTrue: [
    old := (entries at: position) at: 2.
    entries := entries copy.
    entries at: position put: (PBTuple _trustedOn: { (entries at: position) at: 1. value }).
    ^ self _withChanges: {
        'root' -> ((PBAvl keyPut: (self _stateAt: 'root') key: (found at: 1) value: (PBTuple withAll: entries) nodeClass: PBKeyNode) at: 1).
        'indexes' -> (self _afterReplace: old with: value) }
      logging: op].
  ^ self _withChanges: {
      'root' -> ((PBAvl keyPut: (self _stateAt: 'root') key: (found at: 1)
        value: (PBTuple withAll: (entries copyWith: (PBTuple _trustedOn: { key. value }))) nodeClass: PBKeyNode) at: 1).
      'count' -> (self _count + 1).
      'indexes' -> (self _afterAdd: value) }
    logging: op.

"A hash dictionary without aKey (a remove event); for an absent key, a new
 version with the same content and indexes (ProtoBase's remove_at). On a linked version it records
 the #key unit of aKey."
PBHashDictionary >> removeAt: aKey
  | key |
  self _checkWritable: 'removeAt:'.
  key := self _canonical: aKey as: 'key'.
  link isNil ifFalse: [PBLinking recordKey: self key: key].
  ^ self _removeAt: key.

"removeAt: of the canonical aKey, recording nothing; logs { 'remove'. key }."
PBHashDictionary >> _removeAt: key
  | found op |
  found := _PBBuckets find: key in: (self _stateAt: 'root') pairs: true owner: self.
  op := { 'remove'. key }.
  (found at: 3) = 0 ifTrue: [^ self _withChanges: #() logging: op].
  ^ self _withChanges: {
      'root' -> (_PBBuckets without: found in: (self _stateAt: 'root')).
      'count' -> (self _count - 1).
      'indexes' -> (self _afterRemove: (((found at: 2) at: (found at: 3)) at: 2)) }
    logging: op.

"hash_dictionaries.py _check_placement: every key in the bucket of its own hash,
 then the tree's invariants."
PBHashDictionary >> _checkPlacement
  PBAvl keysAndValuesDo: [:h :bucket |
    (_PBBuckets entriesOf: bucket pairs: true in: self) do: [:entry |
      (PBKeys orderKey: (self _bucketHash: (entry at: 1))) = (PBKeys orderKey: h) ifFalse: [
        self _misfiled: 'the key ' , (PBKeys _preview: (entry at: 1)) , ' is in the bucket of another hash']]]
    over: (self _stateAt: 'root').
  PBAvl check: (self _stateAt: 'root').

"=== the hash sets ==========================================================="

Object subclass: #_PBBuckets.

"The entries of a bucket: a tuple of entries; with pairs, each entry is a
 2-item tuple. Anything else is PBCorruptionError."
_PBBuckets class >> entriesOf: aBucket pairs: aBoolean in: anOwner
  | entries |
  (aBucket isKindOf: PBTuple) ifFalse: [
    ^ PBCorruptionError signal: anOwner printString , ' holds a bucket that is not a tuple: '
      , (PBKeys _preview: aBucket)].
  entries := aBucket asArray.
  aBoolean ifTrue: [
    entries do: [:entry |
      ((entry isKindOf: PBTuple) and: [entry size = 2]) ifFalse: [
        ^ PBCorruptionError signal: anOwner printString , ' holds a bucket entry that is not a pair: '
          , (PBKeys _preview: entry)]]].
  ^ entries.

"{ bucket hash (anOwner _bucketHash:). entries of its bucket (an Array,
 empty when absent). 1-based position of the entry of aCanonical in them, or
 0 } (ProtoBase _HashBuckets._find and HashDictionary._find): the bucket hash
 first, then the order key, so a value that is neither hashable nor orderable is
 PBValidationError. With pairs, an entry's key is its first item."
_PBBuckets class >> find: aCanonical in: aRoot pairs: aBoolean owner: anOwner
  | h okey node entries |
  h := anOwner _bucketHash: aCanonical.
  okey := PBKeys orderKey: aCanonical.
  node := _PBTree nodeWithKey: (PBKeys orderKey: h) of: aRoot in: anOwner.
  node isNil ifTrue: [^ { h. Array new: 0. 0 }].
  entries := self entriesOf: node value pairs: aBoolean in: anOwner.
  1 to: entries size do: [:i |
    | entry |
    entry := entries at: i.
    (PBKeys orderKey: (aBoolean ifTrue: [entry at: 1] ifFalse: [entry])) = okey ifTrue: [^ { h. entries. i }]].
  ^ { h. entries. 0 }.

"The root aRoot without the entry that find:in:pairs:owner: answered as
 aFound (ProtoBase _put_bucket): its bucket without it, or no bucket when it
 was the last entry."
_PBBuckets class >> without: aFound in: aRoot
  | entries position rest |
  entries := aFound at: 2.
  position := aFound at: 3.
  rest := (entries copyFrom: 1 to: position - 1) , (entries copyFrom: position + 1 to: entries size).
  rest isEmpty ifTrue: [^ (PBAvl keyRemove: aRoot key: (aFound at: 1)) at: 1].
  ^ (PBAvl keyPut: aRoot key: (aFound at: 1) value: (PBTuple withAll: rest) nodeClass: PBKeyNode) at: 1.

PBIndexedCollection subclass: #PBHashBuckets.

PBHashBuckets class >> typeName
  ^ 'proto_db.collections.sets._HashBuckets'.

PBHashBuckets class >> requiredFields
  ^ #('root' 'count' 'indexes').

PBHashBuckets class >> persistedFields
  ^ #('root' 'count' 'indexes').

"Whether a bucket entry is an (element, count) pair."
PBHashBuckets >> _pairs
  ^ PBNotSupportedError signal: self class name , ': ' , self class typeName , ' is abstract: it has no elements'.

PBHashBuckets >> _elementOf: anEntry
  ^ self _pairs ifTrue: [anEntry at: 1] ifFalse: [anEntry].

"Evaluates aBlock with each entry: tree order, then bucket order."
PBHashBuckets >> entriesDo: aBlock
  | pairs |
  self _recordWhole.
  pairs := self _pairs.
  _PBTree nodesOf: (self _stateAt: 'root') kind: PBKeyNode in: self do: [:node |
    (_PBBuckets entriesOf: node value pairs: pairs in: self) do: aBlock].

PBHashBuckets >> do: aBlock
  self entriesDo: [:entry | aBlock value: (self _elementOf: entry)].

"The hash an element is filed under (ProtoBase _HashBuckets._bucket_hash):
 its hash key. A subclass may override it (to force collisions in a test),
 but it must stay a pure function of the element's value."
PBHashBuckets >> _bucketHash: aCanonical
  ^ PBKeys hashKey: aCanonical.

"The stored member equal to the canonical aKey, once (an index holds each distinct member once), for the
 catch-up of R69 (rc6 sets.py _unit_elements): an Array of it, empty when absent; nil for a unit other than
 the class's member unit (_memberUnitKind). Records nothing."
PBHashBuckets >> _unitElements: aKind key: aKey
  | found |
  aKind == self _memberUnitKind ifFalse: [^ nil].
  found := _PBBuckets find: aKey in: (self _stateAt: 'root') pairs: self _pairs owner: self.
  ^ (found at: 3) = 0 ifTrue: [#()] ifFalse: [{ self _elementOf: ((found at: 2) at: (found at: 3)) }].

"The entry of anElement, or nil."
PBHashBuckets >> _entryAt: anElement
  | found |
  found := _PBBuckets find: (self _probe: anElement) in: (self _stateAt: 'root') pairs: self _pairs owner: self.
  ^ (found at: 3) = 0 ifTrue: [nil] ifFalse: [(found at: 2) at: (found at: 3)].

"rc6 sets.py _intention_elements (Set and CountedSet): each element an operation names, and the stored
 element aBase holds for it (which a removal on the current collection takes; a concurrent commit that
 stored another equal element leaves it without a prepared key, and the reapplication then conflicts)."
PBHashBuckets >> _intentionElementsOn: aBase
  | out |
  out := OrderedCollection new.
  self _changes do: [:op | | found |
    out addLast: (op at: 2).
    found := _PBBuckets find: (op at: 2) in: (aBase _stateAt: 'root') pairs: aBase _pairs owner: aBase.
    (found at: 3) = 0 ifFalse: [out addLast: (aBase _elementOf: ((found at: 2) at: (found at: 3)))]].
  ^ out asArray.

PBHashBuckets >> has: anElement
  self _recordWhole.
  ^ (self _entryAt: anElement) notNil.

"sets.py _HashBuckets._check_placement: every element in the bucket of its own
 hash, then the tree's invariants."
PBHashBuckets >> _checkPlacement
  | pairs |
  pairs := self _pairs.
  PBAvl keysAndValuesDo: [:h :bucket |
    (_PBBuckets entriesOf: bucket pairs: pairs in: self) do: [:entry |
      | element |
      element := self _elementOf: entry.
      (PBKeys orderKey: (self _bucketHash: element)) = (PBKeys orderKey: h) ifFalse: [
        self _misfiled: 'the element ' , (PBKeys _preview: element) , ' is in the bucket of another hash']]]
    over: (self _stateAt: 'root').
  PBAvl check: (self _stateAt: 'root').

PBHashBuckets subclass: #PBSet.
PBSet comment: 'Every message answers a new version; the receiver never changes. ProtoBase''s Set (proto_db.collections.Set): a hash set over a keyed AVL tree from the hash key of an element to a bucket tuple of the elements of that hash; membership is by order key, so 1, 1.0 and Decimal 1.00 are one element and true another. add:, remove:, union:, intersection: and difference: answer the new set (unlike Pharo''s add: and remove:, which change the set in place and answer the element); a statement that discards the result changes nothing.'.

PBSet class >> typeName
  ^ 'proto_db.collections.Set'.

PBSet >> _pairs
  ^ false.

"Its mutators log their intentions (add:, remove: and the folds of them): a linked version is reapplied
 per element (Task 11)."
PBSet class >> _logsIntentions
  ^ true.

"A set holding each element of aCollection once (rc6 Set.from_iterable): the first of equal elements kept,
 every element checked as add: checks it. The result is not linked and has no intentions: assigned to a
 root, it replaces it (R11)."
PBSet class >> fromIterable: aCollection
  | result |
  result := self new.
  aCollection do: [:each | result := result add: each].
  ^ result _withoutIntentions.

"The unit of a member (rc6 _MEMBER_UNIT)."
PBSet >> _memberUnitKind
  ^ #element.

"--- reads (spec section 6) ---"

"Whether anElement (made canonical, as stored elements are) is a member. On a linked version it records
 the #element unit of anElement with its presence in the base, unless this version added or removed it
 (spec section 6, R9)."
PBSet >> has: anElement
  | element |
  element := self _probe: anElement.
  (link notNil and: [(self _wrote: element) not]) ifTrue: [
    PBLinking recordKey: self key: element kind: #element fromBase: false].
  ^ (self _entryAt: element) notNil.

"The token the #element unit of the canonical aKey compares (rc6 Set._unit_token): its presence, and on
 an indexed set the exact stored member too ({ true. member } or { false }: a removal takes that member out
 of the indexes). Records nothing."
PBSet >> _unitToken: aKind key: aKey
  | found |
  aKind = #element ifFalse: [^ PBUserError signal: self class name , ' has no ' , aKind printString , ' unit'].
  found := _PBBuckets find: aKey in: (self _stateAt: 'root') pairs: false owner: self.
  self _holdsIndexes ifFalse: [^ PBTokens of: (found at: 3) > 0].
  ^ PBTokens of: ((found at: 3) > 0
    ifTrue: [PBTuple withAll: { true. (found at: 2) at: (found at: 3) }]
    ifFalse: [PBTuple withAll: { false }]).

"--- writes (ProtoBase Set add, remove, union, intersection, difference) ---"

"The MessagePack containers a bucket node value adds around an element: the
 bucket tuple, a @tup (ProtoBase Set.ELEMENT_WRAPPING)."
PBSet class >> elementWrapping
  ^ 2.

PBSet class >> wrapper
  ^ 'its bucket tuple'.

"A set holding anElement (an add event); when it is present already, a new
 version with the same content and indexes (a blind write). The element must be
 orderable (PBValidationError otherwise). No precondition: on a linked version the
 intention is logged and reapplied at commit (spec section 5)."
PBSet >> add: anElement
  self _checkWritable: 'add:'.
  ^ self _add: (self _canonical: anElement as: 'element' wrapping: self class elementWrapping by: self class wrapper).

"add: of the canonical aCanonical, recording nothing: the engine's write, which the reapplication replays
 under the root (P-C). Logs { 'add'. element } and writes the element (R9), a blind add included."
PBSet >> _add: aCanonical
  | found op |
  found := _PBBuckets find: aCanonical in: (self _stateAt: 'root') pairs: false owner: self.
  op := { 'add'. aCanonical }.
  (found at: 3) > 0 ifTrue: [^ self _withChanges: #() logging: op writing: aCanonical].
  ^ self _withChanges: {
      'root' -> ((PBAvl keyPut: (self _stateAt: 'root') key: (found at: 1)
        value: (PBTuple withAll: ((found at: 2) copyWith: aCanonical)) nodeClass: PBKeyNode) at: 1).
      'count' -> (self _count + 1).
      'indexes' -> (self _afterAdd: aCanonical) }
    logging: op writing: aCanonical.

"A set without anElement (a remove event of the stored element); when it is
 absent, a new version with the same content and indexes (unlike Pharo's
 remove:, which signals). On a linked version it records the #element unit of
 anElement with its presence in the base (still present, or still absent: then
 reapplying the intention changes nothing), unless this version added or removed it
 (spec section 5, R9). On an indexed set it records the unit from the base also
 after such an own write (A-3: the reapplication takes out the member the current
 collection stores, which must be the one the preparation keyed)."
PBSet >> remove: anElement
  | element |
  self _checkWritable: 'remove:'.
  element := self _canonical: anElement as: 'element'.
  link isNil ifFalse: [
    self _holdsIndexes
      ifTrue: [PBLinking recordKey: self key: element kind: #element fromBase: true]
      ifFalse: [(self _wrote: element) ifFalse: [PBLinking recordKey: self key: element kind: #element fromBase: false]]].
  ^ self _remove: element.

"remove: of the canonical aCanonical, recording nothing (the engine's write, replayed under the root).
 Logs { 'remove'. element } and writes the element (R9), a blind remove included."
PBSet >> _remove: aCanonical
  | found op |
  found := _PBBuckets find: aCanonical in: (self _stateAt: 'root') pairs: false owner: self.
  op := { 'remove'. aCanonical }.
  (found at: 3) = 0 ifTrue: [^ self _withChanges: #() logging: op writing: aCanonical].
  ^ self _withChanges: {
      'root' -> (_PBBuckets without: found in: (self _stateAt: 'root')).
      'count' -> (self _count - 1).
      'indexes' -> (self _afterRemove: ((found at: 2) at: (found at: 3))) }
    logging: op writing: aCanonical.

"This set plus every element of aCollection (a set, or anything answering
 do:): add: of each element in aCollection's order."
PBSet >> union: aCollection
  | elements result |
  elements := self _elementsOf: aCollection for: 'union:'.
  result := self _newVersion.
  1 to: elements size do: [:i | result := result add: (elements at: i)].
  ^ result.

"The members of this set that are in aCollection (a set, or anything
 answering do:, whose elements must be orderable, read in full first):
 remove: of each other member, in this set's order."
PBSet >> intersection: aCollection
  | keep orderKeys elements members result |
  (aCollection isClassObject not and: [aCollection isKindOf: PBHashBuckets])
    ifTrue: [keep := aCollection]
    ifFalse: [
      "ProtoBase builds Set.from_iterable(other): membership by order key."
      elements := self _elementsOf: aCollection for: 'intersection:'.
      orderKeys := Dictionary new.
      1 to: elements size do: [:i | orderKeys at: (PBKeys orderKey: (self _canonical: (elements at: i) as: 'element'
        wrapping: self class elementWrapping by: self class wrapper)) put: true]].
  "It takes the whole collection (spec section 5, P-B): elements records the #whole unit, and the
   version is marked whole first, so its removals record nothing finer."
  members := self elements.
  result := self _wholeVersion.
  1 to: members size do: [:i |
    | member |
    member := members at: i.
    (keep isNil
        ifTrue: [orderKeys includesKey: (PBKeys orderKey: member)]
        ifFalse: [keep has: member])
      ifFalse: [result := result remove: member]].
  ^ result.

"The members of this set that are not in aCollection (a set, or anything
 answering do:): remove: of each element of aCollection, in its order."
PBSet >> difference: aCollection
  | elements result |
  elements := self _elementsOf: aCollection for: 'difference:'.
  result := self _newVersion.
  1 to: elements size do: [:i | result := result remove: (elements at: i)].
  ^ result.

"--- reapplication (rc6 Set._net_ops, _replay_op; R34) ---"

"Per element, in order of last occurrence, the operations that leave it as the whole record does on any
 set, exact form included (rc6 Set._net_ops): { 'remove'. e } when the last operation removes it; else
 that remove, when the record removed it, then the first add after the last remove; else its first add
 (on a set holding an equal member that add keeps the stored one, as the record did)."
PBSet >> _netOps
  | per ops entries net |
  per := Dictionary new.
  ops := self _changes.
  1 to: ops size do: [:i | | op okey entry |
    op := ops at: i.
    okey := PBKeys orderKey: (op at: 2).
    entry := per at: okey ifAbsent: [{ nil. nil. 0 }].
    (op at: 1) = 'remove'
      ifTrue: [entry := { op. nil. i }]
      ifFalse: [
        (op at: 1) = 'add' ifFalse: [^ PBValidationError signal: 'Unknown Set op ' , op printString].
        entry := { entry at: 1. (entry at: 2) isNil ifTrue: [op] ifFalse: [entry at: 2]. i }].
    per at: okey put: entry].
  entries := per values asSortedCollection: [:a :b | (a at: 3) <= (b at: 3)].
  net := OrderedCollection new.
  entries do: [:entry |
    (entry at: 1) isNil ifFalse: [net addLast: (entry at: 1)].
    (entry at: 2) isNil ifFalse: [net addLast: (entry at: 2)]].
  ^ net asArray.

PBSet >> _replayOp: anOp on: aTarget
  (anOp at: 1) = 'add' ifTrue: [^ aTarget _add: (anOp at: 2)].
  (anOp at: 1) = 'remove' ifTrue: [^ aTarget _remove: (anOp at: 2)].
  ^ PBValidationError signal: 'Unknown Set op ' , anOp printString.

PBHashBuckets subclass: #PBCountedSet.
PBCountedSet comment: 'Every message answers a new version; the receiver never changes. ProtoBase''s CountedSet (proto_db.collections.CountedSet): a hash set whose bucket entries are (element, count) pairs; count is the number of distinct elements and totalCount the sum of the counts. add: adds one occurrence and remove: removes one (an absent element: a new version with the same content), each answering the new set (unlike Pharo''s add: and remove:, which change the collection in place and answer the element); a statement that discards the result changes nothing.'.

PBCountedSet class >> typeName
  ^ 'proto_db.collections.CountedSet'.

PBCountedSet class >> requiredFields
  ^ #('root' 'count' 'total_count' 'indexes').

PBCountedSet class >> persistedFields
  ^ #('root' 'count' 'total_count' 'indexes').

PBCountedSet class >> _emptyValueOf: aField
  aField = 'total_count' ifTrue: [^ 0].
  ^ super _emptyValueOf: aField.

PBCountedSet >> _pairs
  ^ true.

"Its mutators log their intentions (add:, remove:): a linked version is reapplied per element, the counts
 composed (D26, Task 11)."
PBCountedSet class >> _logsIntentions
  ^ true.

"A counted set holding each element of aCollection as many times as it occurs (rc6
 CountedSet.from_iterable): the first of equal elements kept, every element checked as add: checks it. The
 result is not linked and has no intentions: assigned to a root, it replaces it (R11)."
PBCountedSet class >> fromIterable: aCollection
  | result |
  result := self new.
  aCollection do: [:each | result := result add: each].
  ^ result _withoutIntentions.

"The unit of a member (rc6 _MEMBER_UNIT)."
PBCountedSet >> _memberUnitKind
  ^ #count.

"The token the #count unit of the canonical aKey compares (rc6 CountedSet._unit_token): its count, and on
 an indexed counted set its stored entry (element, count), or { 0 } when absent. Records nothing."
PBCountedSet >> _unitToken: aKind key: aKey
  | found |
  aKind = #count ifFalse: [^ PBUserError signal: self class name , ' has no ' , aKind printString , ' unit'].
  found := _PBBuckets find: aKey in: (self _stateAt: 'root') pairs: true owner: self.
  self _holdsIndexes ifFalse: [
    ^ PBTokens of: ((found at: 3) = 0 ifTrue: [0] ifFalse: [((found at: 2) at: (found at: 3)) at: 2])].
  ^ PBTokens of: ((found at: 3) = 0 ifTrue: [PBTuple withAll: { 0 }] ifFalse: [(found at: 2) at: (found at: 3)]).

"The sum of the counts (on a linked version, recording the #whole unit)."
PBCountedSet >> totalCount
  self _recordWhole.
  ^ self _totalCount.

PBCountedSet >> _totalCount
  ^ _PBTree integer: (self _stateAt: 'total_count') field: 'total_count' of: self.

"The number of occurrences of anElement (made canonical; 0 when absent). On a linked version it records
 the #count unit of anElement with its count in the base: the version's count composes the base's with its
 own changes (spec section 6, R18)."
PBCountedSet >> countOf: anElement
  | element entry |
  element := self _probe: anElement.
  link isNil ifFalse: [PBLinking recordKey: self key: element kind: #count fromBase: true].
  entry := self _entryAt: element.
  ^ entry isNil ifTrue: [0] ifFalse: [_PBTree integer: (entry at: 2) field: 'count of an element' of: self].

"Whether anElement occurs at least once; on a linked version it records the #count unit as countOf: does."
PBCountedSet >> has: anElement
  ^ (self countOf: anElement) > 0.

"Evaluates aBlock with each element and its count."
PBCountedSet >> keysAndValuesDo: aBlock
  self entriesDo: [:entry | aBlock value: (entry at: 1) value: (entry at: 2)].

"element -> count Associations: tree order, then bucket order."
PBCountedSet >> items
  | out |
  out := OrderedCollection new.
  self keysAndValuesDo: [:e :n | out add: e -> n].
  ^ out asArray.

"--- writes (ProtoBase CountedSet add, remove, _transform; D26) ---"

"The MessagePack containers a bucket node value adds around an element: the
 bucket tuple and the entry (element, count), two @tup (ProtoBase
 CountedSet.ELEMENT_WRAPPING)."
PBCountedSet class >> elementWrapping
  ^ 4.

PBCountedSet class >> wrapper
  ^ 'its bucket entry (element, count) in its bucket tuple'.

"The counter transform (removes, adds) applied to aCount (ProtoBase
 counter_transform): removes clamp at 0 before the adds."
PBCountedSet class >> transform: aCount removes: aRemoves adds: anAdds
  ^ ((aCount - aRemoves) max: 0) + anAdds.

"A counted set with one more occurrence of anElement. The element must be
 orderable (PBValidationError otherwise); a present one keeps its stored
 element object and its place in the bucket."
PBCountedSet >> add: anElement
  | element |
  self _checkWritable: 'add:'.
  element := self _canonical: anElement as: 'element' wrapping: self class elementWrapping by: self class wrapper.
  ^ self _step: element removes: 0 adds: 1 op: { 'add'. element }.

"A counted set with one occurrence fewer of anElement (the last one takes
 the element out); when it is absent, a new version with the same content
 (unlike Pharo's remove:, which signals). As ProtoBase's remove, the element
 is made canonical but its wrapping is not checked: it is never stored. No
 precondition: concurrent decrements compose and floor at zero (D26), except on an
 indexed counted set, which records the #count unit from the base (A-3: the
 reapplication takes out the member the current collection stores)."
PBCountedSet >> remove: anElement
  | element |
  self _checkWritable: 'remove:'.
  element := self _canonical: anElement as: 'element'.
  (link notNil and: [self _holdsIndexes]) ifTrue: [
    PBLinking recordKey: self key: element kind: #count fromBase: true].
  ^ self _step: element removes: 1 adds: 0 op: { 'remove'. element }.

"The composed counter transform (aRemoves, anAdds) applied to aCanonical as one adjustment, recording
 nothing (rc6 _transform: the reapplication's write, D26). Logs { 'transform'. element. removes. adds }."
PBCountedSet >> _transform: aCanonical removes: aRemoves adds: anAdds
  ^ self _step: aCanonical removes: aRemoves adds: anAdds op: { 'transform'. aCanonical. aRemoves. anAdds }.

"--- reapplication (rc6 counter_net_effect, CountedSet._net_ops, _replay_op; D26, R34) ---"

"Whether two equal members are the same exact form (rc6 same_exact: 10 is not 10.0)."
PBCountedSet class >> same: aMember exact: anOther
  ^ aMember == anOther or: [(PBKeys exactToken: aMember) = (PBKeys exactToken: anOther)].

"The counter operations of the record composed per element (rc6 counter_net_effect): { 'net'. element.
 removes. adds } in order of last occurrence, the identity transforms left out. add is (0, 1), remove (1,
 0), a transform its (removes, adds); applied to any count the result equals the operations one by one.
 The element is the exact form the operations leave when they take the count through zero: the element of
 the first add after the last point where the running sum reaches its minimum, or the first operation's
 element when no add follows it (then adds is 0)."
PBCountedSet >> _netOps
  | per ops entries net |
  per := Dictionary new.
  ops := self _changes.
  1 to: ops size do: [:i | | op kind r a okey entry |
    op := ops at: i.
    kind := op at: 1.
    kind = 'add' ifTrue: [r := 0. a := 1] ifFalse: [
    kind = 'remove' ifTrue: [r := 1. a := 0] ifFalse: [
    kind = 'transform' ifTrue: [r := op at: 3. a := op at: 4] ifFalse: [
      ^ PBValidationError signal: 'Unknown counter op kind ' , kind printString]]].
    okey := PBKeys orderKey: (op at: 2).
    "{ first element. running sum. its minimum (<= 0). the re-creating form or nil. last position }"
    entry := per at: okey ifAbsent: [Array with: (op at: 2) with: 0 with: 0 with: nil with: 0].
    r > 0 ifTrue: [
      entry at: 2 put: (entry at: 2) - r.
      (entry at: 2) <= (entry at: 3) ifTrue: [entry at: 3 put: (entry at: 2). entry at: 4 put: nil]].
    a > 0 ifTrue: [
      (entry at: 4) isNil ifTrue: [entry at: 4 put: (op at: 2)].
      entry at: 2 put: (entry at: 2) + a].
    entry at: 5 put: i.
    per at: okey put: entry].
  entries := per values asSortedCollection: [:x :y | (x at: 5) <= (y at: 5)].
  net := OrderedCollection new.
  entries do: [:entry | | removes adds |
    removes := (entry at: 3) negated.
    adds := (entry at: 2) - (entry at: 3).
    (removes > 0 or: [adds > 0]) ifTrue: [
      net addLast: { 'net'. adds > 0 ifTrue: [entry at: 4] ifFalse: [entry at: 1]. removes. adds }]].
  ^ net asArray.

PBCountedSet >> _replayOp: anOp on: aTarget
  (anOp at: 1) = 'net' ifFalse: [^ PBValidationError signal: 'Unknown CountedSet net op ' , anOp printString].
  ^ aTarget _transform: (anOp at: 2) removes: (anOp at: 3) adds: (anOp at: 4).

"The version where aCanonical occurs as often as the counter transform
 (removes, adds) makes it (ProtoBase CountedSet._step and
 _retarget_at): an unchanged count keeps the content and the indexes, a count
 that stays positive replaces the entry in place (no index event), a new element
 is appended to its bucket (an add event), and a count that drops to 0 takes the
 entry out (a remove event of the stored element; an emptied bucket leaves the
 tree). The indexes see each distinct element once, as ProtoBase's. Every call logs
 anOp, a call that changes nothing included."
PBCountedSet >> _step: aCanonical removes: aRemoves adds: anAdds op: anOp
  | root found entries position n final total stored |
  root := self _stateAt: 'root'.
  found := _PBBuckets find: aCanonical in: root pairs: true owner: self.
  entries := found at: 2.
  position := found at: 3.
  n := position = 0
    ifTrue: [0]
    ifFalse: [_PBTree integer: ((entries at: position) at: 2) field: 'count of an element' of: self].
  final := self class transform: n removes: aRemoves adds: anAdds.
  stored := position = 0 ifTrue: [aCanonical] ifFalse: [(entries at: position) at: 1].
  "Recreated (rc6 _retarget_at): the transform took the count through zero and aCanonical is the form that
   re-created it; a stored member of another exact form is replaced by it (an index sees one go, one come)."
  ((n > 0 and: [n <= aRemoves and: [anAdds > 0 and: [final > 0]]])
      and: [(PBCountedSet same: stored exact: aCanonical) not]) ifTrue: [
    entries := entries copy.
    entries at: position put: (PBTuple _trustedOn: { aCanonical. final }).
    ^ self _withChanges: {
        'root' -> ((PBAvl keyPut: root key: (found at: 1) value: (PBTuple withAll: entries) nodeClass: PBKeyNode) at: 1).
        'total_count' -> (self _totalCount + final - n).
        'indexes' -> (self _afterReplace: stored with: aCanonical) }
      logging: anOp].
  final = n ifTrue: [^ self _withChanges: #() logging: anOp].
  total := self _totalCount + final - n.
  (n > 0 and: [final > 0]) ifTrue: [
    entries := entries copy.
    entries at: position put: (PBTuple _trustedOn: { stored. final }).
    ^ self _withChanges: {
        'root' -> ((PBAvl keyPut: root key: (found at: 1) value: (PBTuple withAll: entries) nodeClass: PBKeyNode) at: 1).
        'total_count' -> total }
      logging: anOp].
  final > 0 ifTrue: [
    ^ self _withChanges: {
        'root' -> ((PBAvl keyPut: root key: (found at: 1)
          value: (PBTuple withAll: (entries copyWith: (PBTuple _trustedOn: { aCanonical. final }))) nodeClass: PBKeyNode) at: 1).
        'count' -> (self _count + 1).
        'total_count' -> total.
        'indexes' -> (self _afterAdd: aCanonical) }
      logging: anOp].
  ^ self _withChanges: {
      'root' -> (_PBBuckets without: found in: root).
      'count' -> (self _count - 1).
      'total_count' -> total.
      'indexes' -> (self _afterRemove: stored) }
    logging: anOp.

"=== PBRepeatedKeysDictionary ================================================="

PBIndexedCollection subclass: #PBRepeatedKeysDictionary.

PBRepeatedKeysDictionary class >> typeName
  ^ 'proto_db.collections.RepeatedKeysDictionary'.

PBRepeatedKeysDictionary class >> requiredFields
  ^ #('root' 'count' 'total_count' 'indexes').

PBRepeatedKeysDictionary class >> persistedFields
  ^ #('root' 'count' 'total_count' 'indexes').

PBRepeatedKeysDictionary class >> _emptyValueOf: aField
  aField = 'total_count' ifTrue: [^ 0].
  ^ super _emptyValueOf: aField.

"dictionaries.py RepeatedKeysDictionary._check_placement: the keys in order, then
 each key's records."
PBRepeatedKeysDictionary >> _checkPlacement
  self _checkSortedKeys: (self _stateAt: 'root').
  self keysAndValuesDo: [:k :records | records _checkPlacement].

PBRepeatedKeysDictionary >> totalCount
  self _recordWhole.
  ^ _PBTree integer: (self _stateAt: 'total_count') field: 'total_count' of: self.

PBRepeatedKeysDictionary >> _recordsOf: aNode
  ^ _PBTree node: aNode value kind: PBCountedSet in: self.

"The PBCountedSet of the records under aKey (an empty one, not stored, when
 absent): a value, with no units of its own (R5). On a linked version it records the
 #records unit of aKey with the token of the key's records in the base (rc6 get_at,
 spec section 6, R18)."
PBRepeatedKeysDictionary >> getAt: aKey
  | node |
  node := self _nodeAt: (self _recordedKey: aKey).
  ^ node isNil ifTrue: [PBCountedSet new] ifFalse: [self _recordsOf: node].

"Whether aKey holds at least one record; on a linked version it records the #records unit as getAt:
 does."
PBRepeatedKeysDictionary >> has: aKey
  ^ (self _nodeAt: (self _recordedKey: aKey)) notNil.

"aKey canonical, its read recorded on a linked version (rc6 _recorded_key; the multimap is read only
 here, decision P4-10, so no version wrote a key: R9 never applies)."
PBRepeatedKeysDictionary >> _recordedKey: aKey
  | key |
  key := self _canonical: aKey as: 'key'.
  link isNil ifFalse: [PBLinking recordKey: self key: key kind: #records fromBase: true].
  ^ key.

"The token the #records unit of the canonical aKey compares (rc6 RepeatedKeysDictionary._unit_token): the
 token of the key's PBCountedSet, by its storage pointer (never loaded), or PBTokens absent. Tokens are
 taken from saved versions only, whose nested sets are saved: an unsaved one is PBCorruptionError. Records
 nothing."
PBRepeatedKeysDictionary >> _unitToken: aKind key: aKey
  | node |
  aKind = #records ifFalse: [^ PBUserError signal: self class name , ' has no ' , aKind printString , ' unit'].
  node := _PBTree nodeWithKey: (PBKeys orderKey: aKey) of: (self _stateAt: 'root') in: self.
  node isNil ifTrue: [^ PBTokens of: PBTokens missing].
  (PBAtom _pointerOf: node value) isNil ifTrue: [
    ^ PBCorruptionError signal: 'The records of key ' , (PBCodec _pyRepr: aKey) , ' of a saved '
      , self class name , ' are not saved: no token'].
  ^ PBTokens of: node value.

PBRepeatedKeysDictionary >> _nodeAt: aKey
  | key |
  key := self _probe: aKey.
  ^ _PBTree nodeWithKey: (PBKeys orderKey: key) of: (self _stateAt: 'root') in: self.

"Evaluates aBlock with each key and its PBCountedSet, in key order."
PBRepeatedKeysDictionary >> keysAndValuesDo: aBlock
  self _recordWhole.
  _PBTree nodesOf: (self _stateAt: 'root') kind: PBKeyNode in: self do: [:node |
    aBlock value: node key value: (self _recordsOf: node)].

"Each distinct record of each key, key by key (the elements)."
PBRepeatedKeysDictionary >> do: aBlock
  self keysAndValuesDo: [:k :records | records do: aBlock].

PBRepeatedKeysDictionary >> keys
  | out |
  out := OrderedCollection new.
  self keysAndValuesDo: [:k :v | out add: k].
  ^ out asArray.

PBRepeatedKeysDictionary >> values
  | out |
  out := OrderedCollection new.
  self keysAndValuesDo: [:k :v | out add: v].
  ^ out asArray.

"key -> PBCountedSet Associations, in key order."
PBRepeatedKeysDictionary >> items
  | out |
  out := OrderedCollection new.
  self keysAndValuesDo: [:k :v | out add: k -> v].
  ^ out asArray.

{ PBIndexSet. PBIndexedCollection. PBList. PBDictionary. PBHashDictionary. PBHashBuckets. PBSet.
  PBCountedSet. PBRepeatedKeysDictionary } do: [:each | PBTypeRegistry register: each].

"The fine-grained collection classes and the operations each lists (rc6 register_fine_grained,
 DICTIONARY_OPERATIONS and its peers): a subclass that defines one of them is an object root (N5). The
 table is set once, here (pre-flight F14). The reads and mutators of every class are listed, with the
 private selectors the engine relies on to record, validate and reapply them."
PBIndexedCollection class >> _commonOperations
  ^ #(#count #_count #size #isEmpty #notEmpty #indexes #_indexes #indexNames #getIndex: #do: #elements
      #asQueryPlan #_scanWindowFrom:to: #_withChanges: #_withChanges:logging: #_versionWith: #_newVersion
      #_setLink:intentions:whole: #_link #_intentions #_changes #_isWhole #_recordWhole #_keyedNetOps
      #_withChanges:logging:writing: #_written #_wrote: #_wholeVersion #_holdsIndexes #_netOps #_replayOp:on:
      #_reappliedOn: #_withoutIntentions #_checkWritable: #_afterAdd: #_afterRemove: #_afterReplace:with:
      #_currentIndexesThen: #addIndex: #removeIndex: #_indexSet #_probe: #_canonical:as:
      #_canonical:as:wrapping:by: #_unitToken:key: #_storedAt: #keysAndValuesDo: #keys #values #items #getAt: #getAt:default:
      #has: #setAt:value: #removeAt: #_setAt:value: #_setAt:stored: #_removeAt: #state #stateAt: #_state #_stateAt:
      #pointer #validate #_checkPlacement #changedUnitsTo:root:
      #_recordIndexDefinitions #_indexDefinitionsToken #_indexGroupToken:key: #changedIndexGroups:index:
      #_intentionElementsOn: #_reappliesFromKeysOn: #_preparedKeysOn: #_reappliedOn:keys: #_wholeWithChanges:
      #_wholeRebuilt #_engineElements #_setLink:intentions:whole:definitionsOnly: #_isDefinitionsOnly
      #_onlyDefinitionsSoFar #_definitionVersionWith: #_definitionChanges: #_caughtUp:current:added:removed:root:
      #_changedElementUnitsTo:root: #_unitElements:key: #_rangeTree:).

PBLinking _initializeFineGrained: {
  { PBDictionary. PBIndexedCollection _commonOperations , #(#_nodeAt: #_storedNodeAt: #keyAtPosition: #positionOf: #_window:from: #_engineAt:put: #_engineRemoveKey: #_recordWindowFrom:to: #keysAfter: #keysAfter:do:) }.
  { PBHashDictionary. PBIndexedCollection _commonOperations , #(#_entryAt: #_storedEntryAt: #_bucketHash:) }.
  { PBSet. PBIndexedCollection _commonOperations , #(#add: #remove: #_add: #_remove: #union: #intersection: #difference: #_entryAt: #_bucketHash: #_pairs #_elementOf: #entriesDo: #_memberUnitKind) }.
  { PBCountedSet. PBIndexedCollection _commonOperations , #(#add: #remove: #countOf: #totalCount #_totalCount #_step:removes:adds:op: #_transform:removes:adds: #_entryAt: #_bucketHash: #_pairs #_elementOf: #entriesDo: #_memberUnitKind) }.
  { PBRepeatedKeysDictionary. PBIndexedCollection _commonOperations , #(#totalCount #_recordsOf: #_nodeAt: #_recordedKey:) }.
  { PBList. PBIndexedCollection _commonOperations , #(#insertAt:value: #appendFirst: #appendLast: #extend: #sliceFrom:to: #head: #tail: #_position:upper:
    #_checkPositionType: #_recordedPosition: #_structural:upper: #_setPosition:value: #_appendValues:
    #_appended #_setAppended: #_window:from: #_sliceBound:default:count:) } }.
