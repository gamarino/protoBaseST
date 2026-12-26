"-- reapply.st: the prepared keys and the intention conflicts of a reapplication --

What a commit's preparation computes in the caller for the reapplication of a linked version's
intentions under the space root (rc6 base.py _Reapplying, IntentionConflict, R24, R49), and the
internal error a reapplication answers when the current collection refuses an intention. Moved out of
collections.st at the phase-4 final review (decision P4-102); the collections and the transaction
(PBTransaction >> _published:...) are its users."

Import from: 'protobase/errors'.
Import from: 'protobase/keys'.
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

"Its own text, values by rc6's repr (PBCodec _pyRepr:, atom-safe: P4-101); the commit builds its own with
 _unitKeyText:."
_PBIntentionConflict >> messageText
  ^ self detailWith: [:v | PBCodec _pyRepr: v].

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
