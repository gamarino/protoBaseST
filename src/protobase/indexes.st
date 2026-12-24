"-- indexes.st: the indexes of format 4, decoded, kept and written --

ProtoBase's indexes (format spec v2.0.0rc1, 'Indexes', 'Key-group indexes',
'Vector indexes'; ProtoBase proto_db/indexing/*.py at the tag). The equality
and range indexes are written as proto_db writes them (indexed queries, plan
Task 3: a port of base.py's Index and keyed.py's KeyGroupIndex): every hook
answers a new, unsaved index version and never changes its receiver, and the
trees it builds are node-identical to proto_db's for the same operations
(build and the hooks, both kinds, path, element and extractor key specs:
tests/interop/index_build_identical.sh). The vector index is a port of vector.py
(vectors phase V3, Addendum V 2.3): its definition, hooks, validate: and explain,
node-identical to proto_db's for the exact and hnsw backends
(tests/interop/vector_index_identical.sh), and so are the ivf_flat lists,
training and retraining (V4); its backends are in vectors.st, and so is vector
search (V6: supports:, estimate:, plan: and filteredPlan:where: of near[] terms).
Collections holding vector indexes are written and merged like any other
(V5, ruling IQ5a): their mutators run these hooks, node-identical to proto_db's at the
collection level too (tests/interop/vector_ops_identical.sh).

  PBIndex           proto_db.indexing.Index (abstract): name, key_spec
  PBKeyGroupIndex   proto_db.indexing.keyed.KeyGroupIndex (abstract): groups,
                    side, total_count, member_tokens
  PBEqualityIndex   proto_db.indexing.EqualityIndex
  PBRangeIndex      proto_db.indexing.RangeIndex
  PBVectorIndex     proto_db.indexing.VectorIndex: dim, metric, backend, params,
                    store, invalid, total_count, centroids, trained_size,
                    member_tokens

The definition and its reads:

  PBEqualityIndex name: n keySpec: aPBKeySpec
                     an empty unsaved index (plan call CR3: a PBKeySpec only);
                     PBRangeIndex the same
  PBEqualityIndex name: n path: 'a.b'
                     the convenience, name: n keySpec: (PBKeySpec path: 'a.b')
  name               the index name
  keySpec            the persisted (kind, arg) tuple, as in 0.1.0 (plan call IP3)
  keySpecObject      the same as a PBKeySpec (PBKeySpec fromData:), parsed once
                     per version; a malformed tuple is PBValidationError naming
                     the index, when asked, never at read
  hasMemberTokens    whether member_tokens is 1: the member keys hold format-4
                     exact tokens. Absent (format 3) or another value: false, and a
                     writer must rebuild the index before changing it (ProtoBase
                     has_current_tokens, which compares member_tokens == 1)

The hooks (base.py Index, keyed.py KeyGroupIndex), each answering a new index:

  withAdded: e, withRemoved: e, withReplaced: old with: new
                     one occurrence more, fewer (an occurrence the index does not
                     hold is PBValidationError), replaced (remove, then add)
  empty              an empty index of the same definition
  build: aCollection an index over exactly the elements of aCollection (anything
                     answering do:), the receiver's content never kept; a
                     key-group index builds it in bulk (group, sort, balanced
                     trees, as keyed.py build builds them), holding the entries
                     of the fold of withAdded: from empty key for key and member
                     for member; only the tree shapes differ from the fold's
  explain            a PBFrozenDict: index, kind (proto_db's class name,
                     'EqualityIndex', plan call CR4), key; a key-group index adds
                     entries, keys, unorderable
  validate: aCollection
                     the structural checks of keyed.py validate against the
                     elements: PBCorruptionError, or PBMisfiledError for an entry
                     its own key does not place

The access paths (base.py Index, keyed.py 461-647, equality.py, range.py; plan Task 6, call
IP15), answering the plan classes of plans.st:

  supports: aTerm    whether plan: answers aTerm exactly as a scan would: a key-group index
                     answers the operators of supportedOperators on its own key spec only;
                     a vector index near[] on its own key spec, of its dimension, with its
                     metric or none (a non-term is PBValidationError)
  estimate: aTerm    its PBEstimate (the cost model D30, keyed.py estimate)
  plan: aTerm        a PBIndexPlan: an IndexLookup ('==', 'in', '?N'), an IndexRange ('?!N'
                     and the range operators) or an IndexComplement ('!='); with rank access
                     (windowFrom:to:, exactRows) when the index is weighted
  supportsFiltered: aTerm, filteredPlan: aTerm where: anExpression
                     aTerm answered among the elements anExpression accepts only (base.py,
                     ruling R27): a vector index restricts every term it supports (VectorExact,
                     VectorIvfFlat and VectorHnsw plans, the residual predicate in their
                     details); a key-group index restricts none (PBNotSupportedError)
  supportsOrder: aKeySpec, orderedPlan: aKey descending: aBoolean
                     PBRangeIndex only: every occurrence in key order (IndexOrderedScan),
                     descending its exact reverse
  estimate: and plan: of a term the index does not support, and orderedPlan:descending: of
  an order it does not offer, are PBNotSupportedError naming the index.

A key-group index files each element under the key its key spec extracts:
groups is a PBCountedKeyNode tree from key to group (PBKeyGroups, keygroups.st),
side the group of every element whose key is unorderable. Its reads:
groupCount, count, countOfKey: aKey, membersDo: [:element :count] (groups in
key order, the side group last).

A vector index (its section below) is defined by name:keySpec:dim:metric:backend:params: and its
conveniences, and answers dim, metric, backend, params, paramAt:, store, invalid, centroids,
trainedSize, memberCount, invalidCount and storeEntries (the store tree's key -> (element, count,
vector) Associations, in key order: the list number of a member is its key's first item).
PBVectorIndex nearOracle: elements keySpec: aKeySpec query: aPBNearQuery metric: aMetric
predicate: aPredicateOrNil is vector.py near_oracle, the brute-force answer to a near[] query (the
vector scan oracle of the tests)."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/keys'.
Import from: 'protobase/codec'.
Import from: 'protobase/keyspec'.
Import from: 'protobase/avl'.
Import from: 'protobase/keygroups'.
Import from: 'protobase/vectors'.

"=== PBIndex ================================================================="

"keySpecObject holds the PBKeySpec of the persisted key_spec once it is asked for
 (keySpecObject): a runtime-only field written once, by a compare-and-swap from nil
 (_publishKeySpec:), and carried into each version a hook derives (_with:)."
PBAtom subclass: #PBIndex instanceVariableNames: 'keySpecObject'.

PBIndex class >> typeName
  ^ 'proto_db.indexing.Index'.

PBIndex class >> requiredFields
  ^ #('name' 'key_spec').

PBIndex class >> persistedFields
  ^ #('name' 'key_spec').

"The name proto_db gives this kind in explain and in its messages (type(self).__name__,
 plan call CR4): the last part of the type name, 'EqualityIndex' for
 'proto_db.indexing.EqualityIndex'."
PBIndex class >> kindName
  | name |
  name := self typeName.
  name isNil ifTrue: [^ self name].
  ^ (name subStrings: '.') last.

"Whether the class is abstract, as proto_db's Index and KeyGroupIndex are (they lack hooks): it
 makes no index."
PBIndex class >> isAbstract
  ^ self == PBIndex or: [self == PBKeyGroupIndex].

"An empty unsaved index named aString on aPBKeySpec (base.py Index.__init__ and the subclass's
 constructor): a non-empty String name with no lone surrogate, and a PBKeySpec (plan call CR3:
 anything else, a String included, is PBValidationError). The fields are set in proto_db's
 constructor order, persistedFields."
PBIndex class >> name: aString keySpec: aPBKeySpec
  self _checkName: aString keySpec: aPBKeySpec.
  ^ self _newWithFields: (self _emptyFieldsName: aString keySpec: aPBKeySpec) keySpec: aPBKeySpec.

"The checks of base.py Index.__init__, in its order: a concrete class, a non-empty String name
 with no lone surrogate, a PBKeySpec."
PBIndex class >> _checkName: aString keySpec: aPBKeySpec
  self isAbstract ifTrue: [
    ^ PBUserError signal: self name , ' is abstract: make a PBEqualityIndex or a PBRangeIndex'].
  ((aString isString and: [aString isSymbol not]) and: [aString notEmpty]) ifFalse: [
    ^ PBValidationError signal: 'An index needs a non-empty String name, not ' , (PBKeySpec _repr: aString)].
  PBCodec _checkUTF8: aString.
  (aPBKeySpec isClassObject not and: [aPBKeySpec isKindOf: PBKeySpec]) ifFalse: [
    ^ PBValidationError signal: 'key_spec must be a PBKeySpec, not a ' , aPBKeySpec class name].

"A new unsaved index holding the fields anArray (Associations, in persistedFields order), with
 aPBKeySpec, already checked, as its parsed key spec."
PBIndex class >> _newWithFields: anArray keySpec: aPBKeySpec
  | index |
  index := self _unsavedWithState: (PBFrozenDict withAssociations: anArray).
  index _publishKeySpec: aPBKeySpec.
  ^ index.

"The convenience for a single path: name: aString keySpec: (PBKeySpec path: aPath)."
PBIndex class >> name: aString path: aPath
  ^ self name: aString keySpec: (PBKeySpec path: aPath).

"The fields of an empty index, in persistedFields order."
PBIndex class >> _emptyFieldsName: aString keySpec: aPBKeySpec
  ^ { 'name' -> aString. 'key_spec' -> aPBKeySpec asData }.

"Installs aPBKeySpec as this version's key spec object unless one is installed (nil installs
 nothing), by a compare-and-swap from nil (PBAtom's write-once publishers); answers the installed
 one, or nil while none is."
PBIndex >> _publishKeySpec: aPBKeySpec
  aPBKeySpec isNil ifFalse: [self compareAndSet: #keySpecObject from: nil to: aPBKeySpec].
  ^ keySpecObject.

"The index name."
PBIndex >> name
  ^ self _stateAt: 'name'.

"The persisted key spec, a (kind, arg) tuple: ('path', 'a.b'), ('element',
 nil) or ('extractor', name)."
PBIndex >> keySpec
  ^ self _stateAt: 'key_spec'.

"The key spec as a PBKeySpec (plan call IP3), parsed once per version: a malformed tuple is
 PBValidationError naming the index (PBKeySpec fromData:'s PBCorruptionError, converted), when
 asked, never when the index is read."
PBIndex >> keySpecObject
  | spec data problem |
  keySpecObject isNil ifFalse: [^ keySpecObject].
  data := self keySpec.
  problem := nil.
  spec := [PBKeySpec fromData: data] on: PBCorruptionError do: [:e | problem := e messageText. e return: nil].
  problem isNil ifFalse: [
    ^ PBValidationError signal: 'Index ' , (PBKeySpec _repr: self name) , ' (' , self class kindName
      , ') has a key spec this process cannot use: ' , problem].
  ^ self _publishKeySpec: spec.

"How proto_db's messages name the index: Index 'n' (EqualityIndex on a.b)."
PBIndex >> _subject
  ^ 'Index ' , (PBKeySpec _repr: self name) , ' (' , self class kindName , ' on ' , self keySpecObject describe , ')'.

"Whether member_tokens == 1 as ProtoBase compares it (keyed.py, vector.py):
 true, 1, 1.0 and any Decimal equal to 1 (Decimal 1, 1.00) count; a NaN
 never does."
PBIndex >> hasMemberTokens
  | v |
  v := self _stateAt: 'member_tokens'.
  v == true ifTrue: [^ true].
  (v isKindOf: Decimal) ifTrue: [^ v isNaN not and: [v = 1]].
  ^ v isNumber and: [v = 1].

PBIndex >> totalCount
  ^ _PBTree integer: (self _stateAt: 'total_count') field: 'total_count' of: self.

"PBCorruptionError naming the index (keyed.py and vector.py _corrupt)."
PBIndex >> _corrupt: aString
  ^ PBCorruptionError signal: self _subject , ' is corrupt: ' , aString.

"Whether aKey is the member key of anElement (keyed.py member_key_matches, used by the key-group
 and the vector indexes): the whole key on an index with current tokens; on one written by format
 3 everything but the token, which is only checked to be a tuple."
PBIndex >> _memberKey: aKey matches: anElement current: aBoolean
  ((aKey isClassObject not and: [aKey isKindOf: PBTuple]) and: [aKey size = 2]) ifFalse: [^ false].
  aBoolean ifTrue: [^ (PBKeys orderKey: aKey) = (PBKeys orderKey: (PBMemberKeys memberKeyOf: anElement))].
  ^ ((aKey at: 2) isKindOf: PBTuple)
    and: [(PBKeys orderKey: (aKey at: 1)) = (PBKeys orderKey: (PBMemberKeys _equalityPart: anElement))].

"A new unsaved index of this class (base.py Index._with): the receiver's persisted state, in its
 order, with the fields aFields names (an Array of Associations, or a PBFrozenDict) changed. A
 field the receiver does not hold is PBValidationError. The receiver never changes."
PBIndex >> _with: aFields
  | changes state names values unknown index |
  changes := (aFields isKindOf: PBFrozenDict) ifTrue: [aFields associations] ifFalse: [aFields].
  state := self _state.
  unknown := (changes reject: [:each | state includesKey: each key]) collect: [:each | each key].
  unknown isEmpty ifFalse: [
    ^ PBValidationError signal: self class name , ' _with: got unknown fields '
      , (unknown asArray sort: [:a :b | a <= b]) printString].
  names := state keys.
  values := names collect: [:f |
    | change |
    change := changes detect: [:each | each key = f] ifNone: [nil].
    change isNil ifTrue: [state at: f] ifFalse: [change value]].
  "The parsed key spec is carried over unless the change replaces it."
  index := self class _unsavedWithState: (state _withValues: values).
  index _publishKeySpec: ((changes anySatisfy: [:each | each key = 'key_spec']) ifTrue: [nil] ifFalse: [keySpecObject]).
  ^ index.

"--- hooks (base.py Index) ---"

PBIndex >> _subclassResponsibility: aSelector
  ^ PBUserError signal: self class name , ' must implement ' , aSelector , ': an index kind implements every hook'.

"The index after one more occurrence of anElement."
PBIndex >> withAdded: anElement
  ^ self _subclassResponsibility: 'withAdded:'.

"The index after one occurrence of anElement fewer (one it holds)."
PBIndex >> withRemoved: anElement
  ^ self _subclassResponsibility: 'withRemoved:'.

"Checks the index against the elements of aCollection: PBCorruptionError on a mismatch."
PBIndex >> validate: aCollection
  ^ self _subclassResponsibility: 'validate:'.

"The index after replacing one occurrence of anOld by aNew (base.py with_replaced: remove, then
 add)."
PBIndex >> withReplaced: anOld with: aNew
  ^ (self withRemoved: anOld) withAdded: aNew.

"Whether this index refuses two occurrences under one key: false but for a unique PBEqualityIndex."
PBIndex >> isUnique
  ^ false.

"--- the definition (rc6 base.py Index.definition_data, spec R25) ---"

"The fields of the definition (base.py _definition): name and key_spec; a kind adds its own."
PBIndex class >> definitionFields
  ^ #('name' 'key_spec').

"The persisted definition of this index as plain data, the PBTuple (type name, ((field, value)...)),
 for the precondition on a collection's index definitions (R25): the key spec as its data tuple (an
 extractor by its name only); a field the index does not hold reads as _definitionDefault:."
PBIndex >> _definitionData
  ^ PBTuple withAll: { self class typeName.
    PBTuple withAll: (self class definitionFields collect: [:f |
      PBTuple withAll: { f. self _stateAt: f ifAbsent: [self _definitionDefault: f] }]) }.

PBIndex >> _definitionDefault: aField
  ^ nil.

"Whether the index is maintained from precomputed keys alone (base.py reapplies_from_keys, read from
 the index's own class only: _keyed_reapplication): PBEqualityIndex and PBRangeIndex, not a subclass
 of theirs, nor any other kind. A PBVectorIndex is maintained from its precomputed vectors when its
 backend is (PBVectorBackend reappliesFromKeys: exact and hnsw, not ivf_flat; R30), which this class-side
 test does not see. Engine code reads both by class identity (PBIndexSet _isKeyed:), never by a send."
PBIndex class >> reappliesFromKeys
  ^ self == PBEqualityIndex or: [self == PBRangeIndex].

"The key a commit's preparation computes for anElement (rc6 key_of), in the caller: the extracted key
 (PBKeySpec extract:, which refuses to run with the space root held, PBPurity)."
PBIndex >> preparedKeyOf: anElement
  ^ self keySpecObject extract: anElement.

"An empty index of the same definition (base.py empty)."
PBIndex >> empty
  ^ self class name: self name keySpec: self keySpecObject.

"An index over exactly the elements of aCollection (anything answering do:): a fold of withAdded:
 from empty (base.py build). The receiver's content is never kept."
PBIndex >> build: aCollection
  | index |
  index := self empty.
  aCollection do: [:each | index := index withAdded: each].
  ^ index.

"index, kind (proto_db's class name, plan call CR4) and key, a PBFrozenDict (base.py explain)."
PBIndex >> explain
  ^ PBFrozenDict withAssociations: self _explained.

PBIndex >> _explained
  ^ { 'index' -> self name. 'kind' -> self class kindName. 'key' -> self keySpecObject describe }.

"--- access paths (base.py Index: supports, estimate, plan, supports_order, ordered_plan) ---"

"Whether plan: answers aTerm exactly as a scan would. The index kinds answer it."
PBIndex >> supports: aTerm
  ^ self _subclassResponsibility: 'supports:'.

"The PBEstimate of plan: aTerm; PBNotSupportedError for a term the index does not support."
PBIndex >> estimate: aTerm
  self _checkSupported: aTerm.
  ^ self _subclassResponsibility: 'estimate:'.

"A PBIndexPlan answering the elements that match aTerm; PBNotSupportedError for a term the index
 does not support."
PBIndex >> plan: aTerm
  self _checkSupported: aTerm.
  ^ self _subclassResponsibility: 'plan:'.

"Whether orderedPlan: aKey descending: answers the elements in the order of aKeySpec
 (base.py supports_order: false by default)."
PBIndex >> supportsOrder: aKeySpec
  ^ false.

"Every stored occurrence in the order of aKey, descending when aBoolean, as a PBIndexPlan (base.py
 ordered_plan with plans.py ordered_index_scan's checks, in its order): aKey is a PBKeySpec or a
 term path (PBKeySpec forTermPath:, PBValidationError for anything else); then aBoolean must be a
 Boolean (PBValidationError); then PBNotSupportedError unless supportsOrder: the key spec."
PBIndex >> orderedPlan: aKey descending: aBoolean
  | spec |
  spec := (aKey isClassObject not and: [aKey isKindOf: PBKeySpec]) ifTrue: [aKey] ifFalse: [PBKeySpec forTermPath: aKey].
  (aBoolean == true or: [aBoolean == false]) ifFalse: [
    ^ PBValidationError signal: 'descending must be a Boolean, not ' , (PBKeySpec _repr: aBoolean)].
  (self supportsOrder: spec) ifFalse: [^ self _cannotOrderBy: spec].
  ^ self _orderedPlan: aBoolean.

"The refusal of an order this index does not offer, for every kind: plans.py ordered_index_scan's
 sentence, since orderedPlan:descending: is that entry point (it takes the key spec and checks it).
 base.py ordered_plan's own sentence, 'does not provide ordered iteration', is never reached here:
 ordered_plan(descending) has no key spec, and no index plan is asked for without one."
PBIndex >> _cannotOrderBy: aKeySpec
  ^ PBNotSupportedError signal: 'Index ' , (PBKeySpec _repr: self name) , ' cannot iterate in the order of '
    , ((aKeySpec isClassObject not and: [aKeySpec isKindOf: PBKeySpec]) ifTrue: [aKeySpec describe] ifFalse: [PBKeySpec _repr: aKeySpec]).

PBIndex >> _orderedPlan: aBoolean
  ^ self _subclassResponsibility: '_orderedPlan:'.

"aTerm, a PBTerm, or PBValidationError."
PBIndex >> _checkTerm: aTerm
  (aTerm isClassObject not and: [aTerm isKindOf: PBTerm]) ifFalse: [
    ^ PBValidationError signal: self _subject , ' takes a PBTerm, not ' , (PBKeySpec _repr: aTerm)].
  ^ aTerm.

"PBNotSupportedError unless supports: accepts aTerm (base.py _check_supported's sentence)."
PBIndex >> _checkSupported: aTerm
  (self supports: aTerm) ifFalse: [
    ^ PBNotSupportedError signal: 'Index ' , (PBKeySpec _repr: self name) , ' (' , self class kindName , ' on '
      , self keySpecObject describe , ') does not support ' , (PBKeySpec _repr: aTerm op) , ' on '
      , (PBKeySpec _repr: aTerm path)].

"Whether filteredPlan:where: answers aTerm restricted to a predicate (base.py supports_filtered:
 false by default)."
PBIndex >> supportsFiltered: aTerm
  ^ false.

"aTerm answered over the elements satisfying aWhere only (base.py filtered_plan): by default
 PBNotSupportedError, base.py's sentence."
PBIndex >> filteredPlan: aTerm where: aWhere
  ^ PBNotSupportedError signal: 'Index ' , (PBKeySpec _repr: self name) , ' (' , self class kindName
    , ') cannot answer ' , (PBKeySpec _repr: aTerm op) , ' restricted to a predicate'.

"=== PBKeyGroupIndex (keyed.py KeyGroupIndex) ================================="

PBIndex subclass: #PBKeyGroupIndex.

PBKeyGroupIndex class >> typeName
  ^ 'proto_db.indexing.keyed.KeyGroupIndex'.

PBKeyGroupIndex class >> requiredFields
  ^ #('name' 'key_spec' 'groups' 'side' 'total_count').

PBKeyGroupIndex class >> persistedFields
  ^ #('name' 'key_spec' 'groups' 'side' 'total_count' 'member_tokens').

"keyed.py MEMBER_TOKENS: the member-token scheme of format 4 (D58)."
PBKeyGroupIndex class >> memberTokens
  ^ 1.

"keyed.py KeyGroupIndex.__init__: no groups, an empty side group, no occurrences, current
 tokens."
PBKeyGroupIndex class >> _emptyFieldsName: aString keySpec: aPBKeySpec
  ^ (super _emptyFieldsName: aString keySpec: aPBKeySpec) , {
    'groups' -> nil. 'side' -> PBKeyGroups empty. 'total_count' -> 0. 'member_tokens' -> self memberTokens }.

"The key tree: nil or a PBCountedKeyNode tree (a PBKeyNode tree in an index written before
 weights) from key to group."
PBKeyGroupIndex >> groups
  ^ _PBTree node: (self _stateAt: 'groups') kind: PBKeyNode in: self.

"The group of the elements whose key is unorderable, the PBTuple (members, total)."
PBKeyGroupIndex >> side
  ^ self _stateAt: 'side'.

"The stored occurrences."
PBKeyGroupIndex >> count
  ^ self totalCount.

"The number of key groups (distinct orderable keys)."
PBKeyGroupIndex >> groupCount
  ^ _PBTree count: (self _stateAt: 'groups') kind: PBKeyNode in: self.

"The occurrences filed under the orderable key aKey (1, 1.0 and Decimal 1 are one key); 0 when
 there are none. An unorderable key has no group of its own (every one is in the side group,
 explain's 'unorderable'): PBValidationError."
PBKeyGroupIndex >> countOfKey: aKey
  | node |
  (PBMemberKeys orderKeyOrNil: aKey) isNil ifTrue: [
    ^ PBValidationError signal: self _subject , ' countOfKey: ' , (PBKeys _preview: aKey)
      , ' is unorderable: unorderable keys have no group of their own (explain''s unorderable counts them)'].
  node := PBAvl keyAt: self groups key: aKey.
  ^ node isNil ifTrue: [0] ifFalse: [node value at: 2].

"Evaluates aBlock with each stored element and its count: the groups in key order, each in member
 order, then the side group (the order of keyed.py's ordered plan, ascending)."
PBKeyGroupIndex >> membersDo: aBlock
  PBAvl keysAndValuesDo: [:key :group | PBKeyGroups group: group do: aBlock] over: self groups.
  PBKeyGroups group: self side do: aBlock.

"--- element hooks (keyed.py 404-457) ---"

"The index after one more occurrence of anElement, filed under its key (PBMissing included);
 an unorderable key files it in the side group. An element whose member key would nest too deep
 is PBValidationError naming the index (check_member_key). A unique index refuses a second element
 under one key (keyed.py with_added)."
PBKeyGroupIndex >> withAdded: anElement
  ^ self withAdded: anElement key: (self keySpecObject extract: anElement) checkUnique: true.

"The index after one occurrence of anElement fewer: the member whose member key is anElement's
 (never an equal member with another token, D58). An element the index does not hold is
 PBValidationError (keyed.py with_removed)."
PBKeyGroupIndex >> withRemoved: anElement
  ^ self withRemoved: anElement key: (self keySpecObject extract: anElement).

"The index after replacing one occurrence of anOld by aNew: the keys of both are extracted, old
 first, then the removal and the addition (keyed.py with_replaced)."
PBKeyGroupIndex >> withReplaced: anOld with: aNew
  | oldKey |
  oldKey := self keySpecObject extract: anOld.
  ^ self withReplaced: anOld key: oldKey with: aNew key: (self keySpecObject extract: aNew) checkUnique: true.

"--- the hooks with keys computed already (keyed.py with_added_key, with_removed_key,
 with_replaced_keys; rc6 R24, R49) ---

 A commit's reapplication files the elements under the keys the preparation computed in the caller
 (PBIndexSet keyed hooks): no extractor runs under the space root. aBoolean false skips the duplicate
 check of a unique index (the reapplication checks uniqueness on the final state, _PBPreparedKeys)."

PBKeyGroupIndex >> withAdded: anElement key: aKey checkUnique: aBoolean
  | unique pair member mokey okey groups node group |
  "Each order key is computed once (the member key's and the key's) and handed to the tree
   operations, which would otherwise compute each again (keyAt:, then keyPut:)."
  unique := self isUnique.
  unique ifTrue: [self _checkUniqueKey: aKey].
  pair := PBMemberKeys memberKeyAndOrderKeyOf: anElement.
  member := pair at: 1.
  mokey := pair at: 2.
  PBMemberKeys checkDepth: anElement memberKey: member index: self.
  okey := PBMemberKeys orderKeyOrNil: aKey.
  okey isNil ifTrue: [
    ^ self _with: {
      'side' -> (PBKeyGroups group: self side with: anElement memberKey: member orderKey: mokey).
      'total_count' -> (self totalCount + 1) }].
  groups := self groups.
  node := PBAvl keyAt: groups orderKey: okey.
  group := node isNil ifTrue: [PBKeyGroups empty] ifFalse: [node value].
  group := PBKeyGroups group: group with: anElement memberKey: member orderKey: mokey.
  ((unique and: [aBoolean]) and: [(group at: 2) > 1 and: [(self class _countsForUniqueness: aKey)]])
    ifTrue: [^ self _duplicate: aKey].
  groups := (PBAvl keyPut: groups key: aKey orderKey: okey value: group nodeClass: PBCountedKeyNode) at: 1.
  ^ self _with: { 'groups' -> groups. 'total_count' -> (self totalCount + 1) }.

PBKeyGroupIndex >> withRemoved: anElement key: aKey
  | okey side groups node group |
  okey := PBMemberKeys orderKeyOrNil: aKey.
  okey isNil ifTrue: [
    side := PBKeyGroups group: self side without: anElement.
    side isNil ifTrue: [^ self _notHeld: anElement key: aKey].
    ^ self _with: { 'side' -> side. 'total_count' -> (self totalCount - 1) }].
  groups := self groups.
  node := PBAvl keyAt: groups orderKey: okey.
  group := node isNil ifTrue: [nil] ifFalse: [PBKeyGroups group: node value without: anElement].
  group isNil ifTrue: [^ self _notHeld: anElement key: aKey].
  groups := (group at: 2) = 0
    ifTrue: [(PBAvl keyRemove: groups orderKey: okey) at: 1]
    ifFalse: [(PBAvl keyPut: groups key: aKey orderKey: okey value: group nodeClass: PBCountedKeyNode) at: 1].
  ^ self _with: { 'groups' -> groups. 'total_count' -> (self totalCount - 1) }.

PBKeyGroupIndex >> withReplaced: anOld key: anOldKey with: aNew key: aNewKey checkUnique: aBoolean
  ^ (self withRemoved: anOld key: anOldKey) withAdded: aNew key: aNewKey checkUnique: aBoolean.

"--- uniqueness (rc6 R29, B6; a unique PBEqualityIndex) ---"

"Whether aKey counts for uniqueness: PBMissing and nil never do (keyed.py: key is not MISSING and
 key is not None)."
PBKeyGroupIndex class >> _countsForUniqueness: aKey
  ^ aKey ~~ PBMissing default and: [aKey notNil].

"A unique index files only orderable keys (keyed.py _check_unique_key): PBValidationError otherwise."
PBKeyGroupIndex >> _checkUniqueKey: aKey
  (PBMemberKeys orderKeyOrNil: aKey) isNil ifTrue: [
    ^ PBValidationError signal: self _subject , ' is unique and cannot hold the key ' , (PBCodec _pyRepr: aKey)
      , ': a key of a unique index must have an order (a list, a dict or NaN has none)'].

PBKeyGroupIndex >> _duplicate: aKey
  ^ PBValidationError signal: self _subject , ' is unique and already holds an element with the key '
    , (PBCodec _pyRepr: aKey).

"The group of the orderable aKey, the PBTuple (members, total), the empty group when absent (keyed.py
 group_token_data): what a lookup by aKey reads, compared by token in a precondition (R28)."
PBKeyGroupIndex >> groupTokenData: aKey
  | okey |
  okey := PBMemberKeys orderKeyOrNil: aKey.
  okey isNil ifTrue: [^ PBKeyGroups empty].
  ^ self _lookupKey: okey.

PBKeyGroupIndex >> _notHeld: anElement key: aKey
  ^ PBValidationError signal: self _subject , ' does not hold ' , (PBKeys _preview: anElement) , ' under the key '
    , (PBKeys _preview: aKey) , '; an index can only remove an element it holds'.

"An index over exactly the elements of aCollection (anything answering do:), built in bulk
 (keyed.py build, ruling R10): the elements are grouped by the order key of their key and, in
 each group, by the order key of their member key, then each tree is built balanced from the
 sorted entries (PBAvl keyFromSortedOrderKeys:nodeClass:), the algorithm of proto_db's build. The
 trees hold, in key order, the keys, members and counts of the fold of withAdded: from empty (only
 their shapes differ: balanced against insertion order); a group keeps the first key it met, as
 keyPut: keeps the stored key. O(n log n); the receiver's content is never kept. The builders are
 local mutable Dictionaries, never stored."
PBKeyGroupIndex >> build: aCollection
  | spec builders order side total groups entries |
  spec := self keySpecObject.
  builders := Dictionary new.
  order := OrderedCollection new.
  side := self _newBuilder: nil orderKey: nil.
  total := 0.
  aCollection do: [:element |
    | key okey builder |
    total := total + 1.
    key := spec extract: element.
    okey := PBMemberKeys orderKeyOrNil: key.
    builder := okey isNil
      ifTrue: [side]
      ifFalse: [builders at: okey ifAbsent: [
        | fresh |
        fresh := self _newBuilder: key orderKey: okey.
        builders at: okey put: fresh.
        order addLast: fresh.
        fresh]].
    self _builder: builder add: element].
  entries := (order asArray sort: [:a :b | (a at: 2) <= (b at: 2)]) collect: [:b |
    { b at: 2. b at: 1. self _groupOfBuilder: b }].
  groups := PBAvl keyFromSortedOrderKeys: entries nodeClass: PBCountedKeyNode.
  ^ self empty _with: { 'groups' -> groups. 'side' -> (self _groupOfBuilder: side). 'total_count' -> total }.

"A group under construction (keyed.py _GroupBuilder): { key. order key. members by member order
 key. total }, an Array local to one build."
PBKeyGroupIndex >> _newBuilder: aKey orderKey: anOrderKey
  ^ { aKey. anOrderKey. Dictionary new. 0 }.

PBKeyGroupIndex >> _builder: aBuilder add: anElement
  | pair member mokey members slot |
  aBuilder at: 4 put: (aBuilder at: 4) + 1.
  pair := PBMemberKeys memberKeyAndOrderKeyOf: anElement.
  member := pair at: 1.
  PBMemberKeys checkDepth: anElement memberKey: member index: self.
  mokey := pair at: 2.
  members := aBuilder at: 3.
  slot := members at: mokey ifAbsent: [nil].
  slot isNil
    ifTrue: [members at: mokey put: { mokey. member. anElement. 1 }]
    ifFalse: [slot at: 4 put: (slot at: 4) + 1].

PBKeyGroupIndex >> _groupOfBuilder: aBuilder
  ^ PBKeyGroups sortedMembers: (aBuilder at: 3) values total: (aBuilder at: 4).

"--- plans (keyed.py 461-532) ---"

"The operators the kind answers exactly (equality.py and range.py SUPPORTED_OPS)."
PBKeyGroupIndex class >> supportedOperators
  ^ self _subclassResponsibility: 'supportedOperators'.

"The operators of supportedOperators on this index's own key spec (base.py _on_key)."
PBKeyGroupIndex >> supports: aTerm
  self _checkTerm: aTerm.
  ^ (self class supportedOperators includes: aTerm op) and: [aTerm keySpecObject = self keySpecObject].

"The group stored under the order key anOrderKey, or the empty group (keyed.py _lookup)."
PBKeyGroupIndex >> _lookupKey: anOrderKey
  | node |
  node := PBAvl keyAt: self groups orderKey: anOrderKey.
  ^ node isNil ifTrue: [PBKeyGroups empty] ifFalse: [node value].

"The order keys a term looks up (keyed.py _distinct and the values of estimate and _plan_parts):
 '==' its value's, 'in' its operands' without repetitions in first-seen order, '?N' those of
 PBMissing and nil. The term's own order keys are used (PBTerm valueKey, operandKeys)."
PBKeyGroupIndex >> _lookupKeysOf: aTerm
  | seen out |
  aTerm op = '==' ifTrue: [^ { aTerm _valueKey }].
  aTerm op = '?N' ifTrue: [^ { self class _missingKey. self class _nilKey }].
  seen := Set new.
  out := OrderedCollection new.
  aTerm _operandKeys do: [:k | (seen includes: k) ifFalse: [seen add: k. out addLast: k]].
  ^ out asArray.

"The order keys of PBMissing and nil (keyed.py _MISSING_OKEY, _NONE_OKEY)."
PBKeyGroupIndex class >> _missingKey
  ^ PBKeys orderKey: PBMissing default.

PBKeyGroupIndex class >> _nilKey
  ^ PBKeys orderKey: nil.

"Order keys bracketing every key of anOrderKey's type rank (values.py rank_bounds: the one-item
 keys (rank) and (rank + 1)): every key of that rank lies strictly between them, and neither is
 the key of a value. A rank sits between two integers here, so it compares below and above every
 key of the rank and never reaches a payload."
PBKeyGroupIndex class >> _rankBoundsOf: anOrderKey
  ^ { PBOrderKey basicNew _setRank: anOrderKey rank - (1 / 2) payload: nil.
    PBOrderKey basicNew _setRank: anOrderKey rank + (1 / 2) payload: nil }.

"{ low order key. high order key. include low. include high } of a range term, within the
 operand's rank (keyed.py _range)."
PBKeyGroupIndex >> _rangeOf: aTerm
  | op ok bounds |
  op := aTerm op.
  (PBTerm betweenOperators includes: op) ifTrue: [
    ^ { aTerm _operandKeys at: 1. aTerm _operandKeys at: 2. op = 'between[]' or: [op = 'between[)']. op = 'between[]' or: [op = 'between(]'] }].
  ok := aTerm _valueKey.
  bounds := self class _rankBoundsOf: ok.
  op = '<' ifTrue: [^ { bounds at: 1. ok. true. false }].
  op = '<=' ifTrue: [^ { bounds at: 1. ok. true. true }].
  op = '>' ifTrue: [^ { ok. bounds at: 2. false. true }].
  ^ { ok. bounds at: 2. true. true }.

"Evaluates aBlock with every occurrence of the groups whose key lies in the range (nil: an open
 side), in key order."
PBKeyGroupIndex >> _groups: aGroups from: aLow inclusive: aLowInclusive to: aHigh inclusive: aHighInclusive do: aBlock
  PBAvl keyDo: [:key :group | PBKeyGroups group: group elementsDo: aBlock]
    over: aGroups fromOrderKey: aLow inclusive: aLowInclusive toOrderKey: aHigh inclusive: aHighInclusive.

"{ kind. producer } for a supported term (keyed.py _plan_parts): the producer is a block of one
 argument, evaluated with each matching occurrence; it holds only the immutable trees of this
 version. '!=' walks the keys above PBMissing on both sides of the excluded key: the groups the
 proto_db producer visits, in its order, without recomputing a key's order key."
PBKeyGroupIndex >> _planParts: aTerm
  | op groups side found range excluded |
  op := aTerm op.
  groups := self groups.
  side := self side.
  (#('==' 'in' '?N') includes: op) ifTrue: [
    found := (self _lookupKeysOf: aTerm) collect: [:k | self _lookupKey: k].
    ^ { 'IndexLookup'. [:aBlock | found do: [:group | PBKeyGroups group: group elementsDo: aBlock]] }].
  op = '?!N' ifTrue: [
    ^ { 'IndexRange'. [:aBlock |
      self _groups: groups from: self class _nilKey inclusive: false to: nil inclusive: false do: aBlock.
      PBKeyGroups group: side elementsDo: aBlock] }].
  op = '!=' ifTrue: [
    excluded := aTerm _valueKey.
    ^ { 'IndexComplement'. [:aBlock |
      self _groups: groups from: self class _missingKey inclusive: false to: excluded inclusive: false do: aBlock.
      self _groups: groups from: excluded inclusive: false to: nil inclusive: false do: aBlock.
      PBKeyGroups group: side elementsDo: aBlock] }].
  range := self _rangeOf: aTerm.
  ^ { 'IndexRange'. [:aBlock |
    self _groups: groups from: (range at: 1) inclusive: (range at: 3) to: (range at: 2) inclusive: (range at: 4) do: aBlock] }.

"A PBIndexPlan answering every stored occurrence matching aTerm (keyed.py plan, D28 semantics); on
 a weighted index it offers rank access (D56)."
PBKeyGroupIndex >> plan: aTerm
  | parts rank sorted |
  self _checkSupported: aTerm.
  parts := self _planParts: aTerm.
  rank := nil.
  sorted := nil.
  self _hasWeights ifTrue: [
    rank := PBRankAccess segments: [self _termSegments: aTerm].
    sorted := self _sortedRank: [:descending | self _sortedSegments: aTerm descending: descending]].
  ^ PBIndexPlan index: self term: aTerm part: (PBIndexPart kind: (parts at: 1) producer: (parts at: 2) estimate: nil
    details: nil rank: rank sortedRank: sorted).

"--- rank access (keyed.py 534-594, D56) ---"

"Whether a tree is weighted (keyed.py _weighted): empty, or of PBCountedKeyNode nodes."
PBKeyGroupIndex >> _weighted: aTree
  ^ aTree isNil or: [aTree isKindOf: PBCountedKeyNode].

"Whether both the key tree and the side group are weighted (written by this code or proto_db's
 since D56; keyed.py _has_weights)."
PBKeyGroupIndex >> _hasWeights
  ^ (self _weighted: self groups) and: [self _weighted: (self side at: 1)].

"The groups whose keys lie in the range, as one segment (keyed.py _range_segment; a nil order key
 is an open side)."
PBKeyGroupIndex >> _rangeSegmentFrom: aLow inclusive: aLowInclusive to: aHigh inclusive: aHighInclusive
  | groups low high |
  groups := self groups.
  low := aLow isNil ifTrue: [0] ifFalse: [PBAvl keyWeightBelow: groups orderKey: aLow inclusive: aLowInclusive not].
  high := aHigh isNil
    ifTrue: [PBAvl keyWeight: groups]
    ifFalse: [PBAvl keyWeightBelow: groups orderKey: aHigh inclusive: aHighInclusive].
  ^ { groups. low. high - low max: 0. false. true }.

"The segments of plan:'s rows, in the order its producer answers them (keyed.py _term_segments)."
PBKeyGroupIndex >> _termSegments: aTerm
  | op side excluded range |
  op := aTerm op.
  (#('==' 'in' '?N') includes: op) ifTrue: [
    ^ (self _lookupKeysOf: aTerm) collect: [:k | PBKeyGroups segmentOfGroup: (self _lookupKey: k)]].
  side := PBKeyGroups segmentOfGroup: self side.
  op = '?!N' ifTrue: [^ { self _rangeSegmentFrom: self class _nilKey inclusive: false to: nil inclusive: true. side }].
  op = '!=' ifTrue: [
    excluded := aTerm _valueKey.
    ^ { self _rangeSegmentFrom: self class _missingKey inclusive: false to: excluded inclusive: false.
      self _rangeSegmentFrom: excluded inclusive: false to: nil inclusive: true. side }].
  range := self _rangeOf: aTerm.
  ^ { self _rangeSegmentFrom: (range at: 1) inclusive: (range at: 3) to: (range at: 2) inclusive: (range at: 4) }.

"The sortedRank: block of an index plan (keyed.py _sorted_rank): given a key spec and a direction,
 the PBRankAccess of the plan's rows in the order a stable sort by this index's key gives them, or
 nil for another key spec. aBlock answers the segments for a direction."
PBKeyGroupIndex >> _sortedRank: aBlock
  ^ [:aKeySpec :descending |
    aKeySpec = self keySpecObject
      ifTrue: [PBRankAccess segments: [aBlock value: descending]]
      ifFalse: [nil]].

"The rows of plan: in the order a stable sort by this index's key gives (keyed.py
 _sorted_segments): key groups ascending, each group's members in member order (the plan's own
 order for every operator but 'in', whose groups come in operand order and are sorted here);
 descending reverses the groups and keeps each group's members in order."
PBKeyGroupIndex >> _sortedSegments: aTerm descending: aBoolean
  | segments |
  segments := aTerm op = 'in'
    ifTrue: [((self _lookupKeysOf: aTerm) asArray sorted: [:a :b | a <= b]) collect: [:k |
      PBKeyGroups segmentOfGroup: (self _lookupKey: k)]]
    ifFalse: [self _termSegments: aTerm].
  ^ aBoolean ifTrue: [PBKeyGroups reverseSegments: segments] ifFalse: [segments].

"Every occurrence in key order: the groups tree, then the side group; descending the side group
 first, then the groups tree read backwards (keyed.py _ordered_segments)."
PBKeyGroupIndex >> _orderedSegments: aBoolean
  | groups whole side |
  groups := self groups.
  whole := { groups. 0. PBAvl keyWeight: groups. aBoolean. true }.
  side := PBKeyGroups segmentOfGroup: self side.
  ^ aBoolean ifTrue: [{ side. whole }] ifFalse: [{ whole. side }].

"--- estimates (keyed.py 596-622, the cost model D30) ---"

"Rows and cost of plan: aTerm (keyed.py estimate): one unit per occurrence produced, per key group
 visited and per tree level descended; '!=' is charged a full pass. The Floats are built by
 proto_db's formulas in Python's order of evaluation; the descent is PBCost log2: (plan call IP7)."
PBKeyGroupIndex >> estimate: aTerm
  | op groupsN descent keys rows sideTotal absent visited range perKey |
  self _checkSupported: aTerm.
  op := aTerm op.
  groupsN := self groupCount.
  descent := PBCost log2: groupsN + 2.
  (#('==' 'in' '?N') includes: op) ifTrue: [
    keys := self _lookupKeysOf: aTerm.
    rows := keys inject: 0 into: [:sum :k | sum + ((self _lookupKey: k) at: 2)].
    ^ PBEstimate rows: rows cost: rows + (keys size * descent)].
  sideTotal := self side at: 2.
  op = '?!N' ifTrue: [
    absent := { (self _lookupKey: self class _missingKey) at: 2. (self _lookupKey: self class _nilKey) at: 2 }.
    rows := self totalCount - ((absent at: 1) + (absent at: 2)).
    visited := groupsN - (absent count: [:n | n ~= 0]) + (sideTotal ~= 0 ifTrue: [1] ifFalse: [0]).
    ^ PBEstimate rows: rows cost: rows + descent + visited].
  op = '!=' ifTrue: [
    rows := self totalCount - ((self _lookupKey: self class _missingKey) at: 2) - ((self _lookupKey: aTerm _valueKey) at: 2).
    ^ PBEstimate rows: rows cost: self totalCount + groupsN + 1].
  range := self _rangeOf: aTerm.
  keys := (PBAvl keyCountBelow: self groups orderKey: (range at: 2) inclusive: (range at: 4))
    - (PBAvl keyCountBelow: self groups orderKey: (range at: 1) inclusive: (range at: 3) not).
  keys := keys max: 0.
  perKey := groupsN = 0
    ifTrue: [0.0]
    ifFalse: [(self totalCount - sideTotal) asFloat / groupsN asFloat].
  rows := keys * perKey.
  ^ PBEstimate rows: rows cost: rows + descent + keys.

"--- ordered iteration (keyed.py 626-647; offered by PBRangeIndex through supportsOrder:) ---"

"Every stored occurrence in key order (descending: the side group, then the groups backwards),
 estimated at rows n and cost n + groups + 1, with the detail 'descending'."
PBKeyGroupIndex >> _orderedPlan: aBoolean
  | groups side n rank sorted producer |
  groups := self groups.
  side := self side.
  producer := aBoolean
    ifTrue: [[:aBlock |
      PBKeyGroups group: side elementsDo: aBlock.
      PBAvl keyReverseDo: [:key :group | PBKeyGroups group: group elementsDo: aBlock] over: groups]]
    ifFalse: [[:aBlock |
      PBAvl keysAndValuesDo: [:key :group | PBKeyGroups group: group elementsDo: aBlock] over: groups.
      PBKeyGroups group: side elementsDo: aBlock]].
  n := self totalCount.
  rank := nil.
  sorted := nil.
  self _hasWeights ifTrue: [
    rank := PBRankAccess segments: [self _orderedSegments: aBoolean].
    sorted := self _sortedRank: [:descending | self _orderedSegments: descending]].
  ^ PBIndexPlan index: self term: nil part: (PBIndexPart kind: 'IndexOrderedScan' producer: producer
    estimate: (PBEstimate rows: n cost: n + self groupCount + 1)
    details: (PBFrozenDict withAssociations: { 'descending' -> aBoolean }) rank: rank sortedRank: sorted).

"--- explain and validate (keyed.py 651-737) ---"

"The base entries plus entries (occurrences), keys (distinct orderable keys) and unorderable
 (occurrences whose key is unorderable)."
PBKeyGroupIndex >> _explained
  ^ super _explained , {
    'entries' -> self totalCount. 'keys' -> self groupCount. 'unorderable' -> (self side at: 2) }.

PBKeyGroupIndex >> _misfiled: aString
  ^ PBMisfiledError signal: self _subject , ' holds a misfiled entry: ' , aString
    , '. Format 3 wrote built-in subclasses (a (str, Enum) member) through their own conversion but filed them '
    , 'by their base value (D58); the collection must be rebuilt from its elements (proto_db''s '
    , 'collection.rebuilt(), which protoBaseST does not offer: docs/not-done.md)'.

"Where a key files an element (keyed.py _slot): (0, key) for an orderable key, (1) for an
 unorderable one; two slots are one when their order keys are equal."
PBKeyGroupIndex >> _slot: aKey
  (PBMemberKeys orderKeyOrNil: aKey) isNil ifTrue: [^ PBTuple withAll: #(1)].
  ^ PBTuple _trustedOn: { 0. aKey }.

"The occurrences of aGroup filed under aSlot, counted into aStored (keyed.py _check_group)."
PBKeyGroupIndex >> _checkGroup: aGroup slot: aSlot into: aStored
  | current members total seen entries spec slotKey |
  ((aGroup isKindOf: PBTuple) and: [aGroup size = 2]) ifFalse: [
    ^ self _corrupt: 'malformed group ' , (PBKeys _preview: aGroup)].
  current := self hasMemberTokens.
  members := aGroup at: 1.
  total := aGroup at: 2.
  PBAvl check: members.
  seen := 0.
  entries := OrderedCollection new.
  PBAvl keysAndValuesDo: [:key :entry |
    ((entry isKindOf: PBTuple) and: [entry size = 2]) ifFalse: [
      ^ self _corrupt: 'malformed entry ' , (PBKeys _preview: entry)].
    (self _memberKey: key matches: (entry at: 1) current: current) ifFalse: [
      ^ self _corrupt: 'element ' , (PBKeys _preview: (entry at: 1)) , ' is stored under the wrong member key '
        , (PBKeys _preview: key)].
    entries addLast: entry] over: members.
  spec := self keySpecObject.
  slotKey := PBKeys orderKey: aSlot.
  entries do: [:entry |
    | element n id |
    element := entry at: 1.
    n := entry at: 2.
    ((n isInteger and: [n ~~ true and: [n ~~ false]]) and: [n >= 1]) ifFalse: [
      ^ self _corrupt: 'element ' , (PBKeys _preview: element) , ' has the count ' , (PBKeys _preview: n)].
    (PBKeys orderKey: (self _slot: (spec extract: element))) = slotKey ifFalse: [
      ^ self _misfiled: 'element ' , (PBKeys _preview: element) , ' is filed under another key than its own'].
    id := self _storedIdentity: element slot: aSlot.
    aStored at: id put: (aStored at: id ifAbsent: [0]) + n.
    seen := seen + n].
  total = seen ifFalse: [
    ^ self _corrupt: 'a group records ' , (PBKeys _preview: total) , ' occurrences but holds ' , seen printString].
  ^ seen.

"The identity of an occurrence in the stored multiset: (slot, element identity, exact token),
 one order key, that of (slot, member key)."
PBKeyGroupIndex >> _storedIdentity: anElement slot: aSlot
  ^ PBKeys orderKey: (PBTuple _trustedOn: { aSlot. PBMemberKeys memberKeyOf: anElement }).

"Checks this index against the elements of aCollection (anything answering do:): the key order
 of the key tree (PBMisfiledError for a key stored out of order), the AVL invariants of every
 tree, each stored element under its own key and member key with a positive count, the group and
 index totals, and the stored multiset of (key, element, exact token) against that of the
 elements. On an index written by format 3 (hasMemberTokens false) the member keys' tokens are not
 compared: such an index is stale, not corrupt. Anything else is PBCorruptionError naming the
 index (keyed.py validate). Answers the index."
PBKeyGroupIndex >> validate: aCollection
  | groups previous stored total expected spec extra missing |
  groups := self groups.
  previous := nil.
  PBAvl keysAndValuesDo: [:key :group |
    | okey |
    okey := PBMemberKeys orderKeyOrNil: key.
    (okey notNil and: [previous notNil and: [((previous at: 1) < okey) not]]) ifTrue: [
      ^ self _misfiled: 'the key ' , (PBKeys _preview: key) , ' is stored after ' , (PBKeys _preview: (previous at: 2))
        , ', which its key order places after it'].
    okey isNil ifFalse: [previous := { okey. key }]] over: groups.
  PBAvl check: groups.
  stored := Dictionary new.
  total := 0.
  PBAvl keysAndValuesDo: [:key :group |
    | n |
    (PBMemberKeys orderKeyOrNil: key) isNil ifTrue: [
      ^ self _corrupt: 'unorderable key ' , (PBKeys _preview: key) , ' in the key tree'].
    n := self _checkGroup: group slot: (self _slot: key) into: stored.
    n = 0 ifTrue: [^ self _corrupt: 'empty group under the key ' , (PBKeys _preview: key)].
    total := total + n] over: groups.
  total := total + (self _checkGroup: self side slot: (PBTuple withAll: #(1)) into: stored).
  total = self totalCount ifFalse: [
    ^ self _corrupt: 'total_count is ' , self totalCount printString , ' but ' , total printString
      , ' occurrences are stored'].
  spec := self keySpecObject.
  expected := Dictionary new.
  aCollection do: [:element |
    | id |
    id := self _storedIdentity: element slot: (self _slot: (spec extract: element)).
    expected at: id put: (expected at: id ifAbsent: [0]) + 1].
  extra := 0.
  missing := 0.
  stored keysAndValuesDo: [:id :n | extra := extra + (n - (expected at: id ifAbsent: [0]) max: 0)].
  expected keysAndValuesDo: [:id :n | missing := missing + (n - (stored at: id ifAbsent: [0]) max: 0)].
  (extra = 0 and: [missing = 0]) ifFalse: [
    ^ self _corrupt: extra printString , ' stored occurrences no element accounts for, ' , missing printString
      , ' element occurrences not stored'].
  ^ self.

"=== the concrete key-group indexes ========================================="

PBKeyGroupIndex subclass: #PBEqualityIndex.

PBEqualityIndex class >> typeName
  ^ 'proto_db.indexing.EqualityIndex'.

"An empty unique (aBoolean true) or plain equality index (equality.py EqualityIndex(name, key_spec,
 unique)): aBoolean must be true or false. unique is part of the definition and persisted only when
 true, as the state field after member_tokens (equality.py sets it after the key-group fields); an
 index without it, an older one included, reads as not unique (spec R29, B6)."
PBEqualityIndex class >> name: aString keySpec: aPBKeySpec unique: aBoolean
  | fields |
  (aBoolean == true or: [aBoolean == false]) ifFalse: [
    ^ PBValidationError signal: 'PBEqualityIndex unique must be a Boolean, not ' , (PBCodec _pyRepr: aBoolean)].
  self _checkName: aString keySpec: aPBKeySpec.
  fields := self _emptyFieldsName: aString keySpec: aPBKeySpec.
  aBoolean ifTrue: [fields := fields , { 'unique' -> true }].
  ^ self _newWithFields: fields keySpec: aPBKeySpec.

"The definition adds unique (equality.py _definition), false when it is not persisted."
PBEqualityIndex class >> definitionFields
  ^ #('name' 'key_spec' 'unique').

PBEqualityIndex >> _definitionDefault: aField
  ^ aField = 'unique' ifTrue: [false] ifFalse: [nil].

"Whether the index is unique: its persisted unique is true (equality.py _is_unique: unique is True)."
PBEqualityIndex >> isUnique
  ^ (self _stateAt: 'unique') == true.

"An empty index of the same definition, unique included."
PBEqualityIndex >> empty
  ^ self class name: self name keySpec: self keySpecObject unique: self isUnique.

"See PBKeyGroupIndex >> build:; a unique index refuses duplicate and unorderable keys (equality.py
 build): an element of the side group (its key has no order), then a group of more than one occurrence
 under a key other than PBMissing and nil, in key order."
PBEqualityIndex >> build: aCollection
  | built |
  built := super build: aCollection.
  self isUnique ifFalse: [^ built].
  PBKeyGroups group: built side do: [:element :count |
    ^ self _checkUniqueKey: (self keySpecObject extract: element)].
  PBAvl keysAndValuesDo: [:key :group |
    ((group at: 2) > 1 and: [self class _countsForUniqueness: key]) ifTrue: [^ self _duplicate: key]]
    over: built groups.
  ^ built.

"A unique index adds unique: true (equality.py explain)."
PBEqualityIndex >> _explained
  | info |
  info := super _explained.
  self isUnique ifTrue: [info := info , { 'unique' -> true }].
  ^ info.

"equality.py SUPPORTED_OPS: equality and presence; no ordered iteration."
PBEqualityIndex class >> supportedOperators
  ^ #('==' 'in' '!=' '?N' '?!N').

PBKeyGroupIndex subclass: #PBRangeIndex.

PBRangeIndex class >> typeName
  ^ 'proto_db.indexing.RangeIndex'.

"range.py SUPPORTED_OPS: equality, the ranges, the between variants and presence."
PBRangeIndex class >> supportedOperators
  ^ #('==' 'in' '!=' '<' '<=' '>' '>=' 'between[]' 'between()' 'between(]' 'between[)' '?N' '?!N').

"Ordered iteration by this index's own key (range.py supports_order)."
PBRangeIndex >> supportsOrder: aKeySpec
  ^ aKeySpec = self keySpecObject.


"=== PBVectorIndex (vector.py VectorIndex; Addendum V, 2.3) ==================

A vector index files each element under the vector its key spec extracts (vector.py:1-41):

  store        a PBKeyNode tree from the store key (list number, member key) to the PBTuple
               (element, count, vector): the member key is the exact one of keygroups.st (an
               element held twice is one member with count 2), the vector a PBTuple of Floats
               (PBVectorMath canonicalVector:dim:), the list number the backend's (0 for exact
               and hnsw; the IVF list, -1 while untrained, for ivf_flat)
  invalid      the group (keygroups.st) of the elements whose key is not a vector of dim finite
               numbers: never returned by a search, counted by explain, checked by validate:
  total_count  every stored occurrence; centroids and trained_size the IVF training (the empty
               PBTuple and 0 for the other backends)

Node classes (Addendum V, 2.11 item 3): a new node takes the class of the tree's root, and the
class given only when the tree is empty (PBAvl keyPut:, avl.py key_put). build: and a retrain make
PBKeyNode trees (the store and the invalid members); withAdded: grows the store with PBKeyNodes and
the invalid group as keyed.py group_add does (PBCountedKeyNode on an empty tree): an index built
with invalid elements keeps its PBKeyNode invalid tree, one built without grows a PBCountedKeyNode
tree from its first invalid element, as proto_db's does; so does one whose built invalid tree was
emptied by removals.

Texts: every refusal quotes the values proto_db quotes as Python's repr renders them (PBCodec
_pyRepr:), and validate: compares a stored total or vector component with Python's == (true is 1,
6.0 is 6: _number:equals:)."

PBIndex subclass: #PBVectorIndex.

PBVectorIndex class >> typeName
  ^ 'proto_db.indexing.VectorIndex'.

PBVectorIndex class >> requiredFields
  ^ #('name' 'key_spec' 'dim' 'metric' 'backend' 'params' 'store' 'invalid' 'total_count' 'centroids' 'trained_size').

"The definition adds dim, metric, backend and params (vector.py _definition)."
PBVectorIndex class >> definitionFields
  ^ #('name' 'key_spec' 'dim' 'metric' 'backend' 'params').

PBVectorIndex class >> persistedFields
  ^ #('name' 'key_spec' 'dim' 'metric' 'backend' 'params' 'store' 'invalid' 'total_count' 'centroids'
      'trained_size' 'member_tokens').

"vector.py STORE_KEY_WRAPPING: the containers the store key (list number, member key) adds around
 a member key."
PBVectorIndex class >> storeKeyWrapping
  ^ 2.

"The metrics, in proto_db's order (vector_backends.py METRICS)."
PBVectorIndex class >> metrics
  ^ #('cosine' 'l2' 'ip').

"aMetric, or PBValidationError with proto_db's text (vector.py _check_metric)."
PBVectorIndex class >> _checkMetric: aMetric
  ((PBNearQuery _isText: aMetric) and: [self metrics includes: aMetric]) ifFalse: [
    ^ PBValidationError signal: 'Unknown vector metric ' , (PBCodec _pyRepr: aMetric)
      , '; expected one of [''cosine'', ''l2'', ''ip'']'].
  ^ aMetric.

"--- definition (vector.py:141-168) ---"

"An empty unsaved vector index named aString on aPBKeySpec (vector.py VectorIndex.__init__):
 aDim an Integer >= 1 (not a Boolean), aMetric 'cosine', 'l2' or 'ip', aBackend 'exact',
 'ivf_flat' or 'hnsw', aParams nil (the defaults) or a Dictionary or PBFrozenDict of the backend's
 parameters, validated, completed and stored as proto_db stores them, a PBTuple of (name, value)
 PBTuples sorted by name (PBVectorBackend normalize:backend:). Checked in proto_db's order, so
 the first fault a definition holds is the one reported: the name and the key spec, the dim, the
 metric, the backend, the parameter names, the backend's own checks (PBValidationError with
 proto_db's texts)."
PBVectorIndex class >> name: aString keySpec: aPBKeySpec dim: aDim metric: aMetric backend: aBackend params: aParams
  | params |
  self _checkName: aString keySpec: aPBKeySpec.
  ((PBVectorBackend _isInt: aDim) and: [aDim >= 1]) ifFalse: [
    ^ PBValidationError signal: 'A vector index needs an int dim >= 1, not ' , (PBCodec _pyRepr: aDim)].
  self _checkMetric: aMetric.
  params := PBVectorBackend normalize: aParams backend: aBackend.
  ^ self _newWithFields: {
      'name' -> aString. 'key_spec' -> aPBKeySpec asData. 'dim' -> aDim. 'metric' -> aMetric copy.
      'backend' -> aBackend copy. 'params' -> params. 'store' -> nil. 'invalid' -> PBKeyGroups empty.
      'total_count' -> 0. 'centroids' -> (PBTuple withAll: #()). 'trained_size' -> 0.
      'member_tokens' -> PBKeyGroupIndex memberTokens }
    keySpec: aPBKeySpec.

"The cosine exact index (proto_db's defaults)."
PBVectorIndex class >> name: aString keySpec: aPBKeySpec dim: aDim
  ^ self name: aString keySpec: aPBKeySpec dim: aDim metric: 'cosine' backend: 'exact' params: nil.

"An exact index with aMetric."
PBVectorIndex class >> name: aString keySpec: aPBKeySpec dim: aDim metric: aMetric
  ^ self name: aString keySpec: aPBKeySpec dim: aDim metric: aMetric backend: 'exact' params: nil.

"The convenience for a single path: name: aString keySpec: (PBKeySpec path: aPath) dim: aDim
 metric: aMetric."
PBVectorIndex class >> name: aString path: aPath dim: aDim metric: aMetric
  ^ self name: aString keySpec: (PBKeySpec path: aPath) dim: aDim metric: aMetric.

"A vector index needs its dimension: the definition of the other kinds is refused
 (PBValidationError; proto_db's constructor has no default dim)."
PBVectorIndex class >> name: aString keySpec: aPBKeySpec
  ^ PBValidationError signal: 'A vector index needs a dim: make it with PBVectorIndex name:keySpec:dim: or '
    , 'name:keySpec:dim:metric:backend:params:'.

"An empty index of the same definition, its parameters validated again (vector.py empty)."
PBVectorIndex >> empty
  ^ self class name: self name keySpec: self keySpecObject dim: self dim metric: self metric backend: self backend
    params: (PBFrozenDict withAssociations: ((self _stateAt: 'params') asArray collect: [:pair | (pair at: 1) -> (pair at: 2)])).

"--- readers ---"

PBVectorIndex >> dim
  ^ _PBTree integer: (self _stateAt: 'dim') field: 'dim' of: self.

PBVectorIndex >> metric
  ^ self _stateAt: 'metric'.

PBVectorIndex >> backend
  ^ self _stateAt: 'backend'.

"The validated parameters, a PBTuple of (name, value) PBTuples sorted by name."
PBVectorIndex >> params
  ^ self _stateAt: 'params'.

"The value of the parameter aName, or nil when the backend has no such parameter (dict(params))."
PBVectorIndex >> paramAt: aName
  (self _stateAt: 'params') do: [:pair | (pair at: 1) = aName ifTrue: [^ pair at: 2]].
  ^ nil.

"The store tree: nil or a PBKeyNode tree from (list number, member key) to (element, count,
 vector)."
PBVectorIndex >> store
  ^ _PBTree node: (self _stateAt: 'store') kind: PBKeyNode in: self.

"The group of the elements whose key is not a vector, the PBTuple (members, total)."
PBVectorIndex >> invalid
  ^ self _stateAt: 'invalid'.

"The trained centroids, a tuple of vectors (empty when untrained)."
PBVectorIndex >> centroids
  ^ self _stateAt: 'centroids'.

PBVectorIndex >> trainedSize
  ^ _PBTree integer: (self _stateAt: 'trained_size') field: 'trained_size' of: self.

"The distinct members with a valid vector (the store's node count, vector.py:327)."
PBVectorIndex >> memberCount
  ^ _PBTree count: (self _stateAt: 'store') kind: PBKeyNode in: self.

"The occurrences kept in the invalid group."
PBVectorIndex >> invalidCount
  ^ self invalid at: 2.

"The store tree's key -> value Associations, in key order: the key is
 (list number, member key), the value (element, count, vector)."
PBVectorIndex >> storeEntries
  | out |
  out := OrderedCollection new.
  _PBTree nodesOf: (self _stateAt: 'store') kind: PBKeyNode in: self do: [:node | out add: node key -> node value].
  ^ out asArray.

"The backend class of this index (vector.py _impl, backend_for)."
PBVectorIndex >> _backend
  ^ PBVectorBackend named: self backend.

"The canonical vector of anElement's key, or nil (vector.py _vector). A signalling-NaN Decimal
 component is PBValidationError (DV7 b)."
PBVectorIndex >> _vector: anElement
  ^ PBVectorMath canonicalVector: (self keySpecObject extract: anElement) dim: self dim.

"The order key of the store key (aListNumber, member key) from the member key's order key
 (vector_backends.py store_key_okey): the tuple-rank key of the two order keys, which is PBKeys
 orderKey: of the PBTuple, without computing the member key's again."
PBVectorIndex class >> _storeOrderKey: aListNumber memberOrderKey: anOrderKey
  ^ PBOrderKey rank: PBMemberKeys _tupleRank payload: { PBKeys orderKey: aListNumber. anOrderKey }.

"The key a commit's preparation computes for anElement (vector.py key_of): its canonical vector, or nil
 when its key is not a vector (_vector:, through PBKeySpec extract: and its PBPurity guards)."
PBVectorIndex >> preparedKeyOf: anElement
  ^ self _vector: anElement.

"--- element hooks (vector.py:183-268) ---"

"The index after one more occurrence of anElement (vector.py with_added): an element whose key is
 not a vector goes to the invalid group; one with a vector is one more occurrence of its member in
 the store, under the list the backend gives it. A new member can trigger a retrain (an IVF index:
 PBVectorIvfFlat needsTraining:, then _retrained). An element whose member key would nest too deep
 is PBValidationError naming the index."
PBVectorIndex >> withAdded: anElement
  ^ self withAdded: anElement key: (self _vector: anElement) checkUnique: true.

"withAdded: with the canonical vector aVectorOrNil computed already (vector.py with_added_key; nil files
 the element as invalid): what a reapplication under the space root runs, from the vector the preparation
 computed (R30, R49). A vector index is never unique: aBoolean is not read."
PBVectorIndex >> withAdded: anElement key: aVectorOrNil checkUnique: aBoolean
  | vector pair member mokey backend listNo okey node old value grown |
  vector := aVectorOrNil.
  pair := PBMemberKeys memberKeyAndOrderKeyOf: anElement.
  member := pair at: 1.
  mokey := pair at: 2.
  vector isNil ifTrue: [
    PBMemberKeys checkDepth: anElement memberKey: member index: self outer: 0.
    ^ self _with: {
      'invalid' -> (PBKeyGroups group: self invalid with: anElement memberKey: member orderKey: mokey).
      'total_count' -> (self totalCount + 1) }].
  PBMemberKeys checkDepth: anElement memberKey: member index: self outer: self class storeKeyWrapping.
  backend := self _backend.
  listNo := backend listFor: self vector: vector.
  okey := self class _storeOrderKey: listNo memberOrderKey: mokey.
  node := PBAvl keyAt: self store orderKey: okey.
  value := node isNil
    ifTrue: [PBTuple _trustedOn: { anElement. 1. vector }]
    ifFalse: [
      old := node value.
      PBTuple _trustedOn: { old at: 1. (old at: 2) + 1. old at: 3 }].
  grown := self _with: {
    'store' -> ((PBAvl keyPut: self store key: (PBTuple _trustedOn: { listNo. member }) orderKey: okey value: value
      nodeClass: PBKeyNode) at: 1).
    'total_count' -> (self totalCount + 1) }.
  (node isNil and: [backend needsTraining: grown]) ifTrue: [^ grown _retrained].
  ^ grown.

"The index after one occurrence of anElement fewer (vector.py with_removed): only the member whose
 store key is (the list of its vector, its member key) is taken, never an equal member with another
 token (D58). An element the index does not hold is PBValidationError."
PBVectorIndex >> withRemoved: anElement
  ^ self withRemoved: anElement key: (self _vector: anElement).

"withRemoved: with the canonical vector aVectorOrNil computed already (vector.py with_removed_key)."
PBVectorIndex >> withRemoved: anElement key: aVectorOrNil
  | vector invalid pair okey node entry store |
  vector := aVectorOrNil.
  vector isNil ifTrue: [
    invalid := PBKeyGroups group: self invalid without: anElement.
    invalid isNil ifTrue: [^ self _notHeld: anElement].
    ^ self _with: { 'invalid' -> invalid. 'total_count' -> (self totalCount - 1) }].
  pair := PBMemberKeys memberKeyAndOrderKeyOf: anElement.
  okey := self class _storeOrderKey: (self _backend listFor: self vector: vector) memberOrderKey: (pair at: 2).
  node := PBAvl keyAt: self store orderKey: okey.
  node isNil ifTrue: [^ self _notHeld: anElement].
  entry := node value.
  store := (entry at: 2) = 1
    ifTrue: [(PBAvl keyRemove: self store orderKey: okey) at: 1]
    ifFalse: [(PBAvl keyPut: self store key: node key orderKey: okey
      value: (PBTuple _trustedOn: { entry at: 1. (entry at: 2) - 1. entry at: 3 }) nodeClass: PBKeyNode) at: 1].
  ^ self _with: { 'store' -> store. 'total_count' -> (self totalCount - 1) }.

"withReplaced:with: with both vectors computed already (vector.py with_replaced_keys): the removal, then
 the addition."
PBVectorIndex >> withReplaced: anOld key: anOldVector with: aNew key: aNewVector checkUnique: aBoolean
  ^ (self withRemoved: anOld key: anOldVector) withAdded: aNew key: aNewVector checkUnique: aBoolean.

PBVectorIndex >> _notHeld: anElement
  ^ PBValidationError signal: self _subject , ' does not hold ' , (PBCodec _pyRepr: anElement)
    , '; an index can only remove an element it holds'.

"An index over exactly the elements of aCollection (anything answering do:), built in bulk
 (vector.py build): the members grouped by the order key of their member key, valid and invalid
 apart, the invalid group a balanced PBKeyNode tree, then _withMembers: trains once and builds the
 store balanced. The receiver's content is never kept; the builders are local Dictionaries."
PBVectorIndex >> build: aCollection
  | empty members invalid total ordered group index |
  empty := self empty.
  members := Dictionary new.
  invalid := Dictionary new.
  total := 0.
  aCollection do: [:element |
    | vector pair target slot |
    total := total + 1.
    vector := empty _vector: element.
    pair := PBMemberKeys memberKeyAndOrderKeyOf: element.
    PBMemberKeys checkDepth: element memberKey: (pair at: 1) index: self
      outer: (vector isNil ifTrue: [0] ifFalse: [self class storeKeyWrapping]).
    target := vector isNil ifTrue: [invalid] ifFalse: [members].
    slot := target at: (pair at: 2) ifAbsent: [nil].
    slot isNil
      ifTrue: [target at: (pair at: 2) put: { pair at: 2. pair at: 1. element. 1. vector }]
      ifFalse: [slot at: 4 put: (slot at: 4) + 1]].
  group := PBKeyGroups empty.
  invalid isEmpty ifFalse: [
    ordered := self class _sortedMembers: invalid.
    group := PBTuple _trustedOn: {
      PBAvl keyFromSortedOrderKeys: (ordered collect: [:m | { m at: 1. m at: 2. PBTuple _trustedOn: { m at: 3. m at: 4 } }])
        nodeClass: PBKeyNode.
      ordered inject: 0 into: [:sum :m | sum + (m at: 4)] }].
  index := empty _with: { 'invalid' -> group. 'total_count' -> total }.
  ^ index _withMembers: (self class _sortedMembers: members).

"The member slots { member order key. member key. element. count. vector } of aDictionary, sorted
 by member order key."
PBVectorIndex class >> _sortedMembers: aDictionary
  ^ aDictionary values asArray sort: [:a :b | (a at: 1) <= (b at: 1)].

"This index trained on and holding exactly the members anArray of { member order key. member key.
 element. count. vector }, sorted by member order key (vector.py _with_members): the backend trains
 on their vectors (or not), then the store is built balanced from the entries sorted by store key."
PBVectorIndex >> _withMembers: anArray
  | backend centroids index triples |
  backend := self _backend.
  centroids := backend train: self vectors: (anArray collect: [:m | m at: 5]).
  index := self _with: { 'centroids' -> centroids. 'trained_size' -> (centroids isEmpty ifTrue: [0] ifFalse: [anArray size]) }.
  triples := anArray collect: [:m | | listNo |
    listNo := backend listFor: index vector: (m at: 5).
    { self class _storeOrderKey: listNo memberOrderKey: (m at: 1). PBTuple _trustedOn: { listNo. m at: 2 }.
      PBTuple _trustedOn: { m at: 3. m at: 4. m at: 5 } }].
  triples := triples asArray sort: [:a :b | (a at: 1) <= (b at: 1)].
  ^ index _with: { 'store' -> (PBAvl keyFromSortedOrderKeys: triples nodeClass: PBKeyNode) }.

"This index retrained on its own members (vector.py _retrained, the IVF retrain policy)."
PBVectorIndex >> _retrained
  | members |
  members := OrderedCollection new.
  PBAvl keysAndValuesDo: [:key :entry |
    members addLast: { PBKeys orderKey: (key at: 2). key at: 2. entry at: 1. entry at: 2. entry at: 3 }] over: self store.
  ^ self _withMembers: (members asArray sort: [:a :b | (a at: 1) <= (b at: 1)]).

"--- terms and plans (vector.py:272-319; vectors phase V6) ---"

"near[] on this index's key spec, of its dimension, with its metric or none (vector.py supports);
 a non-term is PBValidationError."
PBVectorIndex >> supports: aTerm
  | query |
  self _checkTerm: aTerm.
  (aTerm op = PBTerm nearOperator and: [aTerm keySpecObject = self keySpecObject]) ifFalse: [^ false].
  query := aTerm value.
  ^ (query metric isNil or: [query metric = self metric])
    and: [(PBVectorMath canonicalVector: query vector dim: self dim) notNil].

"Every supported term can be restricted to a residual predicate (ruling R27)."
PBVectorIndex >> supportsFiltered: aTerm
  ^ self supports: aTerm.

"The backend's estimate of aTerm (D30 units); PBNotSupportedError for a term it does not support."
PBVectorIndex >> estimate: aTerm
  self _checkSupported: aTerm.
  ^ self _backend estimate: self k: aTerm value k threshold: aTerm value threshold filtered: false.

"The members answering aTerm, nearest first (ties by the member key), each occurrence once: a
 PBIndexPlan of kind VectorExact, VectorIvfFlat or VectorHnsw (vector.py plan). The search runs
 when the plan does, on this version; an hnsw plan is refused then (ruling VQ1)."
PBVectorIndex >> plan: aTerm
  self _checkSupported: aTerm.
  ^ self _plan: aTerm where: nil.

"aTerm answered among the elements satisfying aWhere only (vector.py filtered_plan, ruling R27):
 aWhere is compiled (PBExpression compile:) and may not hold a near[] term (PBValidationError)."
PBVectorIndex >> filteredPlan: aTerm where: aWhere
  | expr near |
  self _checkSupported: aTerm.
  expr := PBExpression compile: aWhere.
  near := false.
  expr termsDo: [:each | each op = PBTerm nearOperator ifTrue: [near := true]].
  near ifTrue: [
    ^ PBValidationError signal: 'A residual predicate cannot hold a ''near[]'' term (' , (PBCodec _pyRepr: expr) , ')'].
  ^ self _plan: aTerm where: expr.

"vector.py _plan: the plan's producer runs the backend's search on this version, the estimate is
 the backend's, the details name the backend, the metric and, when restricted, the predicate."
PBVectorIndex >> _plan: aTerm where: anExpressionOrNil
  | query q k threshold backend eligible details index |
  query := aTerm value.
  q := PBVectorMath canonicalVector: query vector dim: self dim.
  k := query k.
  threshold := query threshold.
  backend := self _backend.
  index := self.
  eligible := self class _predicate: anExpressionOrNil.
  details := { 'backend' -> self backend. 'metric' -> self metric }.
  anExpressionOrNil isNil ifFalse: [details := details , { 'where' -> anExpressionOrNil describe }].
  ^ PBIndexPlan index: self term: aTerm part: (PBIndexPart kind: backend kindName
    producer: [:aBlock |
      (backend search: index query: q k: k threshold: threshold eligible: eligible) do: [:pair |
        (pair at: 2) timesRepeat: [aBlock value: (pair at: 1)]]]
    estimate: (backend estimate: self k: k threshold: threshold filtered: anExpressionOrNil notNil)
    details: (PBFrozenDict withAssociations: details) rank: nil sortedRank: nil).

"vector.py _predicate: nil for none; a block is applied and its answer taken as Python's bool
 (PBTerm _truthy:); anything else is compiled (PBExpression compile:, the 0.1 list syntax
 included) and evaluated. A block of one element answering a Boolean, or nil."
PBVectorIndex class >> _predicate: aWhere
  | expr |
  aWhere isNil ifTrue: [^ nil].
  (aWhere isClassObject not and: [aWhere isKindOf: BlockClosure]) ifTrue: [
    ^ [:element | PBTerm _truthy: (aWhere value: element)]].
  expr := PBExpression compile: aWhere.
  ^ [:element | expr evaluate: element].

"vector.py near_oracle: the exact answer to aQuery over anElements by brute force (the vector scan
 oracle). aMetric is the index metric, used when the query names none; aPredicate (nil, an
 expression, the 0.1 list syntax or a block) restricts the search to the elements satisfying it.
 Keys that are not vectors of the query's dimension are ignored. Elements are grouped into members
 by exact member key; the answer lists each selected member's occurrences, nearest member first,
 ties by the member key. Refusals are PBValidationError with proto_db's texts."
PBVectorIndex class >> nearOracle: anElements keySpec: aKeySpec query: aQuery metric: aMetric predicate: aPredicate
  | metric q dim satisfies members slots out |
  (aQuery isClassObject not and: [aQuery isKindOf: PBNearQuery]) ifFalse: [
    ^ PBValidationError signal: 'near_oracle needs a NearQuery, not ' , (PBCodec _pyRepr: aQuery)].
  metric := self _checkMetric: (aQuery metric isNil ifTrue: [aMetric] ifFalse: [aQuery metric]).
  (aKeySpec isClassObject not and: [aKeySpec isKindOf: PBKeySpec]) ifFalse: [
    ^ PBValidationError signal: 'near_oracle needs a KeySpec, not ' , (PBCodec _pyRepr: aKeySpec)].
  q := aQuery vector.
  dim := q size.
  satisfies := self _predicate: aPredicate.
  members := Dictionary new.
  slots := OrderedCollection new.
  anElements do: [:element | | vector |
    vector := PBVectorMath canonicalVector: (aKeySpec extract: element) dim: dim.
    (vector isNil or: [satisfies notNil and: [(satisfies value: element) not]]) ifFalse: [ | pair slot |
      pair := PBMemberKeys memberKeyAndOrderKeyOf: element.
      slot := members at: (pair at: 2) ifAbsent: [nil].
      slot isNil
        ifTrue: [
          slot := { pair at: 1. element. 1. vector. pair at: 2 }.
          members at: (pair at: 2) put: slot.
          slots addLast: slot]
        ifFalse: [slot at: 3 put: (slot at: 3) + 1]]].
  out := OrderedCollection new.
  (PBVectorMath rank: slots query: q metric: metric k: aQuery k threshold: aQuery threshold) do: [:pair |
    (pair at: 2) timesRepeat: [out addLast: (pair at: 1)]].
  ^ out asArray.

"--- the store's entries, as the backends' searches read them ---"

"The entry of a store node, as PBVectorMath rank:query:metric:k:threshold: takes it: { member key.
 element. count. vector. the member key's order key } (the node caches its order key, the store
 key's, whose second item is the member key's: read in place, since payload copies a tuple's)."
PBVectorIndex >> _entryOf: aNode
  | key value |
  key := aNode key.
  value := aNode value.
  ^ { key at: 2. value at: 1. value at: 2. value at: 3. aNode orderKey _payload at: 2 }.

"Evaluates aBlock with each store entry, in store key order (vector_backends.py iter_entries)."
PBVectorIndex >> _entriesDo: aBlock
  PBAvl nodeDo: [:node | aBlock value: (self _entryOf: node)] over: self store
    fromOrderKey: nil inclusive: false toOrderKey: nil inclusive: false.

"The entries of list aListNumber, in store key order (empty for a list that holds no member): the
 store keys (aListNumber, member key), the range of vector_backends.py list_bounds."
PBVectorIndex >> _listEntries: aListNumber
  | out |
  out := OrderedCollection new.
  self _listNodesOf: aListNumber do: [:node | out addLast: (self _entryOf: node)].
  ^ out asArray.

"The store nodes of list aListNumber, in store key order. The store is ordered by (list number,
 member key) and the list numbers are Integers (-1 to nlist - 1), whose Integer order is their
 order keys' order, so the walk bounds on the key's list number, an Integer compare, and visits
 the nodes that list_bounds' tuple order keys, (j) and (j, a key above every rank), both
 exclusive, bound, in the same order (tests/unit/vec_ivf.st checks this node for node)."
PBVectorIndex >> _listNodesOf: aListNumber do: aBlock
  PBAvl nodeDo: aBlock over: self store side: [:node | | j |
    j := node key at: 1.
    j < aListNumber ifTrue: [-1] ifFalse: [j > aListNumber ifTrue: [1] ifFalse: [0]]].

"--- explain and validate (vector.py:323-425) ---"

"The base entries plus dim, metric, backend, params (a PBFrozenDict of the pairs), entries (every
 occurrence), vectors (the occurrences with a valid vector), members (distinct ones), invalid, and
 the backend's own entries (vector.py explain)."
PBVectorIndex >> _explained
  | invalidCount |
  invalidCount := self invalidCount.
  ^ super _explained , {
    'dim' -> self dim. 'metric' -> self metric. 'backend' -> self backend.
    'params' -> (PBFrozenDict withAssociations: (self params asArray collect: [:pair | (pair at: 1) -> (pair at: 2)])).
    'entries' -> self totalCount. 'vectors' -> (self totalCount - invalidCount). 'members' -> self memberCount.
    'invalid' -> invalidCount } , (self _backend explainOf: self).

"Whether aValue is an Integer that is not a Boolean, and at least aMinimum (Python's
 type(v) is int and v >= minimum)."
PBVectorIndex >> _isInt: aValue atLeast: aMinimum
  ^ (PBVectorBackend _isInt: aValue) and: [aValue >= aMinimum].

"Whether aVector, a stored vector, equals anActual, a canonical vector, as Python compares tuples:
 both tuples, of one length, item by item with Python's == (_number:equals:)."
PBVectorIndex >> _vector: aVector equals: anActual
  (aVector isClassObject not and: [aVector isKindOf: PBTuple]) ifFalse: [^ false].
  aVector size = anActual size ifFalse: [^ false].
  1 to: aVector size do: [:i | (self class _number: (anActual at: i) equals: (aVector at: i)) ifFalse: [^ false]].
  ^ true.

"Whether aNumber (an Integer or a Float) equals aValue, a stored value, as Python's == compares
 them: a Boolean is the int 1 or 0 (bool is a subclass of int), an Integer, a Float or a Decimal
 compares exactly (0.0 = -0.0, a NaN equals nothing), and any other value is unequal."
PBVectorIndex class >> _number: aNumber equals: aValue
  aValue == true ifTrue: [^ aNumber = 1].
  aValue == false ifTrue: [^ aNumber = 0].
  (aValue isClassObject not and: [aValue isNumber or: [aValue isKindOf: Decimal]]) ifFalse: [^ false].
  ^ aNumber = aValue.

"The training state (vector.py _check_centroids): a tuple of centroids and an Integer
 trained_size >= 0; none on a backend without lists; on ivf_flat, nlist centroids or none, a
 trained_size that agrees, and each centroid a canonical vector of dim components."
PBVectorIndex >> _checkCentroids
  | centroids trained nlist |
  centroids := self _stateAt: 'centroids'.
  trained := self _stateAt: 'trained_size'.
  ((centroids isClassObject not and: [centroids isKindOf: PBTuple]) and: [self _isInt: trained atLeast: 0]) ifFalse: [
    ^ self _corrupt: 'malformed training state ' , (PBCodec _pyRepr: centroids) , ' / ' , (PBCodec _pyRepr: trained)].
  self backend = 'ivf_flat' ifFalse: [
    (centroids isEmpty and: [trained = 0]) ifFalse: [
      ^ self _corrupt: 'a ' , (PBCodec _pyRepr: self backend) , ' index holds IVF centroids'].
    ^ self].
  nlist := self paramAt: 'nlist'.
  (centroids notEmpty and: [centroids size ~= nlist]) ifTrue: [
    ^ self _corrupt: centroids size printString , ' centroids for nlist=' , nlist printString].
  centroids isEmpty = (trained = 0) ifFalse: [
    ^ self _corrupt: 'trained_size ' , trained printString , ' does not match ' , centroids size printString , ' centroids'].
  centroids do: [:c | | canonical |
    canonical := PBVectorMath canonicalVector: c dim: self dim.
    (canonical notNil and: [self _vector: c equals: canonical]) ifFalse: [
      ^ self _corrupt: 'malformed centroid ' , (PBCodec _pyRepr: c)]].

"The store's occurrences, counted into aStored (vector.py _check_store): the AVL invariants, then
 for each entry a (list number, member key) key, an (element, count, vector) value, a positive
 count, the element's own member key, its own vector, and the list its vector belongs to."
PBVectorIndex >> _checkStore: aStored
  | current backend seen |
  PBAvl check: (self _stateAt: 'store').
  current := self hasMemberTokens.
  backend := self _backend.
  seen := 0.
  PBAvl keysAndValuesDo: [:key :entry |
    | element n vector actual expected id |
    ((key isClassObject not and: [key isKindOf: PBTuple]) and: [key size = 2 and: [PBVectorBackend _isInt: (key at: 1)]]) ifFalse: [
      ^ self _corrupt: 'malformed store key ' , (PBCodec _pyRepr: key)].
    ((entry isClassObject not and: [entry isKindOf: PBTuple]) and: [entry size = 3]) ifFalse: [
      ^ self _corrupt: 'malformed store entry ' , (PBCodec _pyRepr: entry)].
    element := entry at: 1.
    n := entry at: 2.
    vector := entry at: 3.
    (self _isInt: n atLeast: 1) ifFalse: [
      ^ self _corrupt: 'element ' , (PBCodec _pyRepr: element) , ' has the count ' , (PBCodec _pyRepr: n)].
    (self _memberKey: (key at: 2) matches: element current: current) ifFalse: [
      ^ self _corrupt: 'element ' , (PBCodec _pyRepr: element) , ' is stored under the wrong member key '
        , (PBCodec _pyRepr: (key at: 2))].
    actual := self _vector: element.
    (actual notNil and: [self _vector: vector equals: actual]) ifFalse: [
      ^ self _corrupt: 'element ' , (PBCodec _pyRepr: element) , ' is stored with the vector ' , (PBCodec _pyRepr: vector)
        , ', its key gives ' , (PBCodec _pyRepr: actual)].
    expected := backend listFor: self vector: vector.
    (key at: 1) = expected ifFalse: [
      ^ self _corrupt: 'element ' , (PBCodec _pyRepr: element) , ' is in list ' , (key at: 1) printString
        , ', its vector belongs to ' , expected printString].
    id := self class _storedIdentity: element valid: true.
    aStored at: id put: (aStored at: id ifAbsent: [0]) + n.
    seen := seen + n] over: (self _stateAt: 'store').
  ^ seen.

"The invalid group's occurrences, counted into aStored (vector.py _check_invalid): a (members,
 total) pair, the AVL invariants, each entry an (element, count) pair with a positive count under
 the element's own member key, no element with a valid vector, and a total that adds up."
PBVectorIndex >> _checkInvalid: aStored
  | group members total current seen |
  group := self _stateAt: 'invalid'.
  ((group isClassObject not and: [group isKindOf: PBTuple]) and: [group size = 2]) ifFalse: [
    ^ self _corrupt: 'malformed invalid group ' , (PBCodec _pyRepr: group)].
  members := group at: 1.
  total := group at: 2.
  PBAvl check: members.
  current := self hasMemberTokens.
  seen := 0.
  PBAvl keysAndValuesDo: [:key :entry |
    | element n id |
    ((entry isClassObject not and: [entry isKindOf: PBTuple]) and: [entry size = 2]) ifFalse: [
      ^ self _corrupt: 'malformed invalid entry ' , (PBCodec _pyRepr: entry)].
    element := entry at: 1.
    n := entry at: 2.
    (self _isInt: n atLeast: 1) ifFalse: [
      ^ self _corrupt: 'element ' , (PBCodec _pyRepr: element) , ' has the count ' , (PBCodec _pyRepr: n)].
    (self _memberKey: key matches: element current: current) ifFalse: [
      ^ self _corrupt: 'element ' , (PBCodec _pyRepr: element) , ' is kept under the wrong member key '
        , (PBCodec _pyRepr: key)].
    (self _vector: element) isNil ifFalse: [
      ^ self _corrupt: 'element ' , (PBCodec _pyRepr: element) , ' has a valid vector but is kept as invalid'].
    id := self class _storedIdentity: element valid: false.
    aStored at: id put: (aStored at: id ifAbsent: [0]) + n.
    seen := seen + n] over: members.
  (self class _number: seen equals: total) ifFalse: [
    ^ self _corrupt: 'the invalid group records ' , (PBCodec _pyRepr: total) , ' occurrences but holds ' , seen printString].
  ^ seen.

"The identity of an occurrence in the stored multiset, ('vector' or 'invalid', element identity,
 exact token): one order key, that of (the tag, member key)."
PBVectorIndex class >> _storedIdentity: anElement valid: aBoolean
  ^ PBKeys orderKey: (PBTuple _trustedOn: { aBoolean ifTrue: ['vector'] ifFalse: ['invalid']. PBMemberKeys memberKeyOf: anElement }).

"Checks this index against the elements of aCollection (anything answering do:), as vector.py
 validate does, in its order: the training state, the store, the invalid group, the total, and the
 stored multiset of (valid or not, element, exact token) against that of the elements; anything
 else is PBCorruptionError naming the index with proto_db's text. On an index written by format 3
 (hasMemberTokens false) the member keys' tokens are not compared. A signalling-NaN Decimal
 component is PBValidationError (DV7 b). Answers the index."
PBVectorIndex >> validate: aCollection
  | stored total expected extra missing |
  self _checkCentroids.
  stored := Dictionary new.
  total := (self _checkStore: stored) + (self _checkInvalid: stored).
  (self class _number: total equals: (self _stateAt: 'total_count')) ifFalse: [
    ^ self _corrupt: 'total_count is ' , (PBCodec _pyRepr: (self _stateAt: 'total_count')) , ' but ' , total printString
      , ' occurrences are stored'].
  expected := Dictionary new.
  aCollection do: [:element |
    | id |
    id := self class _storedIdentity: element valid: (self _vector: element) notNil.
    expected at: id put: (expected at: id ifAbsent: [0]) + 1].
  extra := 0.
  missing := 0.
  stored keysAndValuesDo: [:id :n | extra := extra + (n - (expected at: id ifAbsent: [0]) max: 0)].
  expected keysAndValuesDo: [:id :n | missing := missing + (n - (stored at: id ifAbsent: [0]) max: 0)].
  (extra = 0 and: [missing = 0]) ifFalse: [
    ^ self _corrupt: extra printString , ' stored occurrences no element accounts for, ' , missing printString
      , ' element occurrences not stored'].
  ^ self.

{ PBIndex. PBKeyGroupIndex. PBEqualityIndex. PBRangeIndex. PBVectorIndex } do: [:each | PBTypeRegistry register: each].
