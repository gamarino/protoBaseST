"-- migrations.st: PBMigrations and PBConversionReader, declared migrations read at read time --

Phase 3 of the rc6 parity programme, Task 10 (decision D78 of proto_db v2.0.0rc6; proto_db/semantic/migrations.py
at the tag: storage_key :143, applies :308, convert :335, _converted :352, _check_kind :373, _with_state :391,
_promoted :405, _role_target :425, _as_atoms :470, is_retired :494, subject_type :508, type_migrations :522,
value_kind :204, accepts_value :222, stored_form :256, ConversionReader :159; statements.py stored_migrations :1704;
session.py _migrations :251 and describe :457). A migration is a statement of kind migration whose value is a
Migration record (alias 38, PBMigration in catalog.st), read as an item by PBStatements: op, from and to (the
element before and after), conversion (an expression whose current element is the stored record) and state. Its
composition into the catalog is PBStatements' (Task 9); this module reads stored records through it.

  PBMigrations storedIn: aSnapshotOrTransaction
      the migration statements in force of that version, in composition order (stored_migrations): the items of
      PBStatements applicable:qualifiers: whose kind is migration, read afresh (decision P3-13)
  PBMigrations storedOf: aRoot     the same over a __semanticStatements value (nil: none)
  PBMigrations subjectType: aSubject in: anEntities
      the type a migration's subject is about: the type itself, or the type of Type.name, by its current name, an
      alias or a retired name; nil when the entities have neither (subject_type)
  PBMigrations applies: aStatementItem to: aTypeName in: aModel
      whether the migration statement aStatementItem is about aTypeName, one of its supertypes, or an element of
      one: whether it converts the stored records of aTypeName (the test type_migrations makes)
  PBMigrations typeMigrations: aTypeName in: aModel items: items
      the migrations (Migration items) that convert a stored record of aTypeName, from the statement items items
      over the composed catalog aModel: the migration statements that apply, in composition order, about the type,
      a supertype or an element of one (type_migrations)
  PBMigrations migrationsOf: aTypeName in: aModel migrationItems: aMigrationItems
      the same over the migration statements in force a session already read (storedIn:): session.py _migrations
  PBMigrations describedMigrationsOf: aTypeName in: aModel migrationItems: aMigrationItems
      what describe answers under migrations: {id, op, state, from, to} of each migration in force about the type,
      a supertype or an element of one, in composition order, from and to copied; an empty Array when there are
      none (describe then leaves the key out)
  PBMigrations isRetired: anItem  whether a composed element or entity is retired (is_retired)
  PBMigrations storageKey: anElement
      the key a record stores the element under: its storage, else its name; nil for a type (storage_key)
  PBMigrations applies: aMigration toRecord: aRecord reader: aReader
      whether the migration (a Migration item) converts the stored record aRecord (applies): the record holds the
      migration's from storage key and the to key differs; for a relation_to_relationship, the end holds anything
      but atoms of the relationship; for a promote_note, the record lacks the field while the entity carries the
      note (read through aReader). relax and tighten convert nothing; an operation this revision does not build is
      PBNotSupportedError
  PBMigrations convert: aRecord migrations: aMigrations reader: aReader
      aRecord as the migrations (of its type and supertypes, in composition order) describe it: each that applies
      converts it in turn (convert, :335). The same record (==) when none applies, so a conversion is idempotent:
      a converted record holds only current keys. A conversion's result that is not of the new kind, nor nil, is
      PBValidationError with rc6's text; it is never answered
  PBMigrations valueKindOf: aValue, acceptsValue: aValue in: anElement
      value_kind and accepts_value: the value kind of a canonical value, and whether a write would accept the value
      in the stored field (a value of its kind, or one a lossless widening takes to it: an Integer in a decimal
      field, which a conversion then answers as the Decimal, or in a float field that holds it exactly)

  PBConversionReader entity: aHandleOrNil model: aModelOrNil exists: aBlockOrNil notes: aBlockOrNil
      records: aBlockOrNil
      rc6's ConversionReader: what a conversion reads beyond the stored record. No cell, no root and no catalogued
      default (an absent attribute is absent); while a conversion runs, the attribute it converts is read under
      its from key. entity is the record's identity (a relation_to_relationship gives it to the holder role of each
      transient atom); model the composed catalog (an attribute_to_role accepts a target of a subtype by it);
      exists, called with a cell name, answers whether the cell exists in the version read (an attribute_to_role
      never links a cell that does not); notes, called with no argument, answers the entity's notes at the version
      read, name -> value (a promote_note reads them; without it no note is read and a promote_note never
      applies); records, called with a relationship's type name, answers the type's record builder, a block that
      answers a new unsaved record of that type for a PBFrozenDict state (the transient atoms a
      relation_to_relationship reads), or nil when the process has no class for the type; without records, or with
      nil from it, such a read is PBNotSupportedError, as rc6 refuses a relationship that has no class in the
      process (in protoBaseST's wording, decision P3-15: no class registered in this process). PBConversionReader new gives none of them. Its accessors are entity, catalogModel, existsBlock,
      notesBlock and recordsBlock (nil for one not given).
  The reader of convert:migrations:reader: and applies:toRecord:reader: is a PBConversionReader, or any
  PBExpressionReader: as rc6 reads its reader with getattr(reader, name, None), another reader converts reading no
  entity, catalog, cell, note or record class, and moves no key while a conversion runs.

A record is read through two messages every record answers: _pbRecordTypeName, its type's name (its class's
typeName; an opaque atom's referenced name), and _pbMigratedWithState: aPBFrozenDict, a new unsaved record of the
same class with the same persisted parents holding that state (rc6's _from_state and _carry). An opaque atom (a type
with no class in this process, as every record proto_db wrote is here) answers a record of the semantic layer's
generic record class, PBEntityRecord (entities.st, plan Task 12a, decision P3-19), of the same type name. A conversion keeps the record's attribute order: the from key leaves, the to key keeps its place or is
appended, and a stored field parents or with_parents (R157) stays last, as rc6's _with_state writes the state.

Nothing is cached (decision P3-13): every answer is a function of the arguments. An entity version answers record
as the converted record and an alias as its element (decision P3-9); the session reads through these messages
(PBEntityReader convert:entity:schema:). The writes (declare, accept, backfill, dry run, promotion) are further down (phase 5, Task 15)."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/codec'.
Import from: 'protobase/catalog'.
Import from: 'protobase/collections'.
Import from: 'protobase/records'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/catalogitems'.
Import from: 'protobase/catalogmodel'.
Import from: 'protobase/compose'.
Import from: 'protobase/evaluate'.
Import from: 'protobase/statements'.

Object subclass: #PBMigrations.
PBExpressionReader subclass: #PBConversionReader instanceVariableNames: 'moved entity model exists notes records'.

"The cell names of a version of the type prefixes a migration's family lives under, strictly after a cursor, in name
 order, read lazily and without a precondition (rc6 _snapshot_names: one cursor per prefix, merged). A cell name is
 '<type>#<uuid>' and a type name holds no '#', so the names of two prefixes are two disjoint runs of the sorted names:
 the merge is the runs in the order of '<prefix>#', each walked with PBDictionary >> keysAfter:do: (O(log n) to start,
 O(1) a name) from max('<prefix>#', cursor) while the names start with '<prefix>#'. A walk left early (a non-local
 return from the block, as a batch's selection that reached its limit) reads no more names than it gave."
Object subclass: #PBFamilyNames instanceVariableNames: 'mutables prefixes after'.

"=== records (DBObject _state, _from_state, _take_legacy, _carry) ====================================="

"The type name of the record: its class's typeName."
PBAtom >> _pbRecordTypeName
  ^ self class typeName.

"A new unsaved record of the receiver's class, with the receiver's persisted parents, holding aPBFrozenDict,
 bound to the receiver's storage (a new version belongs to the storage of the atom it derives from, P4-34)."
PBAtom >> _pbMigratedWithState: aPBFrozenDict
  ^ (self class _unsavedWithState: aPBFrozenDict parents: self _persistedParents) _publishStorage: self _storage.

PBOpaqueAtom >> _pbRecordTypeName
  ^ self typeName.

"A new unsaved record of the generic record class of a type with no class here (PBEntityRecord, entities.st;
 decision P3-19): the same type name and persisted parents, holding aPBFrozenDict."
PBOpaqueAtom >> _pbMigratedWithState: aPBFrozenDict
  ^ (PBEntityRecord typeName: self typeName state: aPBFrozenDict parents: self _persistedParents)
    _publishStorage: self _storage.

"=== PBConversionReader (ConversionReader, :159) =========================================================="

PBConversionReader class >> entity: aHandleOrNil model: aModelOrNil exists: anExistsBlock notes: aNotesBlock records: aRecordsBlock
  ^ self basicNew
    _setCells: nil defaults: nil element: nil fallback: nil agentRules: false;
    _setMoved: nil entity: aHandleOrNil model: aModelOrNil exists: anExistsBlock notes: aNotesBlock records: aRecordsBlock.

PBConversionReader class >> new
  ^ self entity: nil model: nil exists: nil notes: nil records: nil.

PBConversionReader >> _setMoved: aMovedOrNil entity: aHandleOrNil model: aModelOrNil exists: anExistsBlock notes: aNotesBlock records: aRecordsBlock
  "Runs once, on a fresh instance."
  records isNil ifFalse: [^ PBUserError signal: 'PBConversionReader is immutable'].
  moved := aMovedOrNil.
  entity := aHandleOrNil.
  model := aModelOrNil.
  exists := anExistsBlock.
  notes := aNotesBlock.
  records := aRecordsBlock isNil ifTrue: [false] ifFalse: [aRecordsBlock].
  ^ self.

"This reader while the attribute aName, stored under aKey, is converted (a new reader; moving)."
PBConversionReader >> moving: aName key: aKey
  ^ self class basicNew
    _setCells: nil defaults: nil element: nil fallback: nil agentRules: false;
    _setMoved: { aName. aKey } entity: entity model: model exists: exists notes: notes
      records: (records == false ifTrue: [nil] ifFalse: [records]).

PBConversionReader >> entity
  ^ entity.

PBConversionReader >> catalogModel
  ^ model.

PBConversionReader >> existsBlock
  ^ exists.

PBConversionReader >> notesBlock
  ^ notes.

PBConversionReader >> recordsBlock
  ^ records == false ifTrue: [nil] ifFalse: [records].

"What the record reads for aName, which it does not hold: the converted attribute under its from key, else absent."
PBConversionReader >> _held: aRecord name: aName
  (moved notNil and: [aName = moved first]) ifFalse: [^ PBMissing default].
  ^ PBMigrations _own: aRecord name: moved last ifAbsent: [PBMissing default].

PBConversionReader >> default: aRecord name: aName
  ^ self _held: aRecord name: aName.

PBConversionReader >> absent: aRecord name: aName
  ^ self _held: aRecord name: aName.

"=== constants ======================================================================================="

"The operations this revision converts or composes (BUILT_OPS)."
PBMigrations class >> builtOps
  ^ #('rename' 'change_type' 'retire' 'relax' 'tighten' 'attribute_to_role' 'relation_to_relationship' 'promote_note').

"The operations that move no storage key, so convert no record (_NO_CONVERSION)."
PBMigrations class >> noConversionOps
  ^ #('relax' 'tighten' 'reclassify').

"=== the stored migrations (stored_migrations, _migrations_of) ======================================="

PBMigrations class >> storedIn: aSnapshotOrTransaction
  ^ self storedOf: (PBStatements statementsValue:
    (aSnapshotOrTransaction getRootObject: PBStatements statementsRoot)).

PBMigrations class >> storedOf: aRoot
  aRoot isNil ifTrue: [^ #()].
  ^ self migrationItemsOf: (PBStatements itemsOf: aRoot).

"The migration statements among the statements that apply to items (no qualifiers), in composition order."
PBMigrations class >> migrationItemsOf: items
  ^ ((PBStatements applicable: items qualifiers: nil) first select: [:item | (item at: 'kind') = 'migration']) asArray.

"=== the model (is_retired, subject_type, type_migrations) ==========================================="

"What aReader gives through aSelector (one of PBConversionReader's accessors), or nil when aReader is not a
 PBConversionReader: rc6 reads these with getattr(reader, name, None), so any expression reader converts, reading no
 entity, catalog, cell, note or record class (and moving no key: rc6's isinstance check before moving)."
PBMigrations class >> _reader: aReader at: aSelector
  ^ (aReader isKindOf: PBConversionReader) ifTrue: [aReader perform: aSelector] ifFalse: [nil].

"The index of the last aCharacter in aString, 0 when there is none (str.rpartition's split point)."
PBMigrations class >> _last: aCharacter in: aString
  aString size to: 1 by: -1 do: [:i | (aString at: i) = aCharacter ifTrue: [^ i]].
  ^ 0.

PBMigrations class >> isRetired: anItem
  ^ (anItem at: 'retired' ifAbsent: [nil]) == true.

PBMigrations class >> storageKey: anElement
  ^ anElement at: 'storage' ifAbsent: [anElement at: 'name' ifAbsent: [nil]].

PBMigrations class >> subjectType: aSubject in: anEntities
  | dot typeName name entity |
  (anEntities includesKey: aSubject) ifTrue: [^ aSubject].
  dot := self _last: $. in: aSubject.
  dot = 0 ifTrue: [^ nil].
  typeName := aSubject copyFrom: 1 to: dot - 1.
  name := aSubject copyFrom: dot + 1 to: aSubject size.
  entity := anEntities at: typeName ifAbsent: [^ nil].
  #('attributes' 'roles' 'intents' 'constraints') do: [:field |
    ((entity at: field ifAbsent: [#()]) anySatisfy: [:element |
        (element at: 'name') = name or: [(element at: 'aliases' ifAbsent: [#()]) includes: name]])
      ifTrue: [^ typeName]].
  ^ nil.

"The type names of aTypeName's linearization, as a Set; nil when aModel does not describe the type."
PBMigrations class >> _related: aTypeName in: aModel
  ((aModel at: 'entities') includesKey: aTypeName) ifFalse: [^ nil].
  ^ (PBComposition linearizationOf: aTypeName in: aModel) asSet.

PBMigrations class >> applies: aStatementItem to: aTypeName in: aModel
  | related |
  related := self _related: aTypeName in: aModel.
  related isNil ifTrue: [^ false].
  ^ (aStatementItem at: 'kind') = 'migration'
    and: [related includes: (self subjectType: (aStatementItem at: 'subject') in: (aModel at: 'entities'))].

PBMigrations class >> typeMigrations: aTypeName in: aModel items: items
  | related entities |
  related := self _related: aTypeName in: aModel.
  related isNil ifTrue: [^ #()].
  entities := aModel at: 'entities'.
  ^ (((PBStatements applicable: items qualifiers: nil) first select: [:item |
      (item at: 'kind') = 'migration' and: [related includes: (self subjectType: (item at: 'subject') in: entities)]])
    collect: [:item | item at: 'value']) asArray.

PBMigrations class >> migrationsOf: aTypeName in: aModel migrationItems: aMigrationItems
  | related entities |
  aMigrationItems isEmpty ifTrue: [^ #()].
  related := self _related: aTypeName in: aModel.
  related isNil ifTrue: [^ #()].
  entities := aModel at: 'entities'.
  ^ ((aMigrationItems select: [:item | related includes: (self subjectType: (item at: 'subject') in: entities)])
    collect: [:item | item at: 'value']) asArray.

PBMigrations class >> describedMigrationsOf: aTypeName in: aModel migrationItems: aMigrationItems
  | related entities |
  aMigrationItems isEmpty ifTrue: [^ #()].
  related := (PBComposition linearizationOf: aTypeName in: aModel) asSet.
  entities := aModel at: 'entities'.
  ^ ((aMigrationItems select: [:item | related includes: (self subjectType: (item at: 'subject') in: entities)])
    collect: [:item |
      | value |
      value := item at: 'value'.
      PBItemMap new
        at: 'id' put: (item at: 'id');
        at: 'op' put: (value at: 'op');
        at: 'state' put: (value at: 'state');
        at: 'from' put: (PBCatalogItems copy: (value at: 'from' ifAbsent: [nil]));
        at: 'to' put: (PBCatalogItems copy: (value at: 'to' ifAbsent: [nil]));
        yourself]) asArray.

"=== value kinds (value_kind, accepts_value, stored_form) ============================================"

PBMigrations class >> valueKindOf: aValue
  | kind |
  aValue isClassObject ifTrue: [^ nil].
  kind := PBKinds kindOf: aValue.
  kind isNil ifFalse: [^ kind].
  (aValue isKindOf: PBFrozenList) ifTrue: [^ 'list'].
  (aValue isKindOf: PBTuple) ifTrue: [^ 'tuple'].
  (aValue isKindOf: PBFrozenDict) ifTrue: [^ 'map'].
  ^ nil.

"Whether aValue is nil, absent, unknown or no value: what a value type never refuses (_absent)."
PBMigrations class >> _isAbsent: aValue
  ^ aValue isNil or: [aValue == PBMissing default or: [aValue == PBUnknown default or: [aValue == PBNoValue default]]].

PBMigrations class >> acceptsValue: aValue in: anElement
  (self _isAbsent: aValue) ifTrue: [^ true].
  ^ (self _storedForm: aValue in: anElement) notEmpty.

"{ the stored form } of aValue in anElement, or an empty Array when there is none (MISSING)."
PBMigrations class >> _storedForm: aValue in: anElement
  | refused canonical kind declared |
  refused := Object new.
  canonical := [PBCodec canonical: aValue] on: PBValidationError do: [:e | e return: refused].
  canonical == refused ifTrue: [^ #()].
  kind := self valueKindOf: canonical.
  declared := anElement at: 'value_type' ifAbsent: [nil].
  kind = declared ifTrue: [^ { aValue }].
  (kind = 'int' and: [declared = 'decimal']) ifTrue: [^ { PBKinds inKind: 'decimal' value: aValue }].
  (kind = 'int' and: [declared = 'float']) ifTrue: [
    | widened |
    widened := [aValue asFloat] on: Error do: [:e | e return: nil].
    (widened notNil and: [widened isNaN not and: [widened isInfinite not]]) ifFalse: [^ #()].
    ^ widened truncated = aValue ifTrue: [{ widened }] ifFalse: [#()]].
  ^ #().

"=== conversion (applies, convert, _converted, _with_state, _check_kind, _promoted, _role_target, _as_atoms) ==="

"The own stored value of aName in aRecord, or what aBlock answers when the record does not hold it (_own)."
PBMigrations class >> _own: aRecord name: aName ifAbsent: aBlock
  ^ aRecord _stateAt: aName ifAbsent: aBlock.

"Whether aRecord stores the attribute aName (rc6's has_defined_attr), read through the protocol every atom answers,
 an opaque atom's included."
PBMigrations class >> _holds: aRecord name: aName
  self _own: aRecord name: aName ifAbsent: [^ false].
  ^ true.

"The type name the cell name aName gives: the text before its last '#', nil when it has none. The one owner of
 the cell-name type rule (finding N4): PBSemanticQueryEngine prefixOf: (Python's name.rsplit('#', 1)[0]) and
 familyPrefixOf: (family_cells' name.rpartition('#')[0]) and PBAgentWithholding cellTypeName: read it."
PBMigrations class >> cellTypeName: aName
  | at |
  at := (aName size to: 1 by: -1) detect: [:i | (aName at: i) = $#] ifNone: [0].
  ^ at = 0 ifTrue: [nil] ifFalse: [aName copyFrom: 1 to: at - 1].

"The type name of a record, nil for a value that is no record."
PBMigrations class >> typeNameOf: aValue
  (aValue isClassObject not and: [aValue isKindOf: PBAtom]) ifFalse: [^ nil].
  ^ aValue _pbRecordTypeName.

PBMigrations class >> _isEnd: aValue
  ^ aValue isClassObject not and: [(aValue isKindOf: PBList) or: [aValue isKindOf: PBSet]].

PBMigrations class >> applies: aMigration toRecord: aRecord reader: aReader
  | op old new |
  op := aMigration at: 'op'.
  (self noConversionOps includes: op) ifTrue: [^ false].
  (self builtOps includes: op) ifFalse: [
    ^ PBNotSupportedError signal: 'The conversion of a ' , (PBStatements repr: op)
      , ' migration is built by a later phase'].
  op = 'promote_note' ifTrue: [
    | notes |
    (self _holds: aRecord name: (self storageKey: (aMigration at: 'to'))) ifTrue: [^ false].
    notes := self _reader: aReader at: #notesBlock.
    notes isNil ifTrue: [^ false].
    ^ notes value includesKey: ((aMigration at: 'from') at: 'name')].
  old := self storageKey: (aMigration at: 'from').
  new := self storageKey: (aMigration at: 'to').
  op = 'relation_to_relationship' ifTrue: [
    | held relationship |
    held := self _own: aRecord name: old ifAbsent: [^ false].
    (self _isEnd: held) ifFalse: [^ false].
    relationship := (aMigration at: 'to') at: 'target'.
    held do: [:member | (self typeNameOf: member) = relationship ifFalse: [^ true]].
    ^ false].
  ^ old notNil and: [old ~= new and: [self _holds: aRecord name: old]].

PBMigrations class >> convert: aRecord migrations: aMigrations reader: aReader
  | current |
  "Refused with the space root held (P-C): a conversion evaluates an expression (rc6 convert :342)."
  PBPurity checkNotHoldingRoot: 'A migration''s conversion'.
  current := aRecord.
  aMigrations do: [:migration |
    (self applies: migration toRecord: current reader: aReader) ifTrue: [
      current := self _converted: migration record: current reader: aReader]].
  ^ current.

PBMigrations class >> _converted: aMigration record: aRecord reader: aReader
  | name old new op value conversion |
  op := aMigration at: 'op'.
  op = 'promote_note' ifTrue: [^ self _promoted: aMigration record: aRecord reader: aReader].
  name := (aMigration at: 'from') at: 'name'.
  old := self storageKey: (aMigration at: 'from').
  new := self storageKey: (aMigration at: 'to').
  value := self _own: aRecord name: old ifAbsent: [PBMissing default].
  conversion := aMigration at: 'conversion' ifAbsent: [nil].
  op = 'relation_to_relationship'
    ifTrue: [value := self _asAtoms: aMigration end: value record: aRecord reader: aReader]
    ifFalse: [
      conversion isNil ifFalse: [
        | reader |
        reader := (old = name or: [(aReader isKindOf: PBConversionReader) not])
          ifTrue: [aReader] ifFalse: [aReader moving: name key: old].
        value := PBExpressionEvaluator evaluate: (conversion at: 'ast') element: aRecord reader: reader.
        value := op = 'attribute_to_role'
          ifTrue: [self _roleTarget: aMigration value: value record: aRecord reader: aReader]
          ifFalse: [self _checkKind: aMigration value: value record: aRecord]]].
  ^ self _withState: aRecord old: old new: new value: value.

PBMigrations class >> _checkKind: aMigration value: aValue record: aRecord
  | element form |
  element := aMigration at: 'to'.
  aValue isNil ifTrue: [^ nil].
  ((aValue == PBMissing default or: [aValue == PBUnknown default or: [aValue == PBNoValue default]])
      or: [(form := self _storedForm: aValue in: element) isEmpty]) ifTrue: [
    ^ PBValidationError signal: 'The conversion of the ' , (PBStatements repr: (aMigration at: 'op'))
      , ' migration of ' , (PBStatements repr: ((aMigration at: 'from') at: 'name')) , ' gives '
      , (aValue == PBMissing default
        ifTrue: ['no value']
        ifFalse: ['a value of the kind ' , (PBStatements repr: (self valueKindOf: aValue))])
      , ', not a ' , (PBStatements repr: (element at: 'value_type' ifAbsent: [nil])) , ', for a '
      , (PBStatements repr: aRecord _pbRecordTypeName) , ' record: a converted value is of the new kind'].
  ^ form first.

"A new unsaved version of aRecord whose aNew key holds aValue, the anOld key removed (nil: none is), the other
 attributes in their order and a stored parents or with_parents field last (_with_state)."
PBMigrations class >> _withState: aRecord old: anOld new: aNew value: aValue
  | names values legacy |
  names := OrderedCollection new.
  values := OrderedCollection new.
  legacy := OrderedCollection new.
  aRecord state associations do: [:each |
    (PBObject parentsApiNames includes: each key)
      ifTrue: [legacy add: each]
      ifFalse: [
        (anOld notNil and: [each key = anOld]) ifFalse: [names addLast: each key. values addLast: each value]]].
  (names includes: aNew)
    ifTrue: [values at: (names indexOf: aNew) put: aValue]
    ifFalse: [names addLast: aNew. values addLast: aValue].
  PBObject parentsApiNames do: [:legacyName |
    legacy do: [:each | each key = legacyName ifTrue: [names addLast: each key. values addLast: each value]]].
  ^ aRecord _pbMigratedWithState: (PBFrozenDict withAssociations:
    ((1 to: names size) asArray collect: [:i | (names at: i) -> (values at: i)])).

PBMigrations class >> _promoted: aMigration record: aRecord reader: aReader
  | name key value conversion |
  name := (aMigration at: 'to') at: 'name'.
  key := self storageKey: (aMigration at: 'to').
  value := (self _reader: aReader at: #notesBlock) value at: ((aMigration at: 'from') at: 'name').
  conversion := aMigration at: 'conversion' ifAbsent: [nil].
  conversion isNil ifFalse: [
    | view reader |
    view := self _withState: aRecord old: nil new: key value: value.
    reader := (key = name or: [(aReader isKindOf: PBConversionReader) not])
      ifTrue: [aReader] ifFalse: [aReader moving: name key: key].
    value := PBExpressionEvaluator evaluate: (conversion at: 'ast') element: view reader: reader].
  value := self _checkKind: aMigration value: value record: aRecord.
  ^ self _withState: aRecord old: nil new: key value: value.

PBMigrations class >> _roleTarget: aMigration value: aValue record: aRecord reader: aReader
  | target cell prefix allowed model exists |
  aValue isNil ifTrue: [^ nil].
  target := (aMigration at: 'to') at: 'target'.
  cell := (aValue isClassObject not and: [aValue isKindOf: PBMutableObject]) ifTrue: [aValue name] ifFalse: [aValue].
  prefix := (cell isString and: [cell isSymbol not])
    ifTrue: [
      | hash |
      hash := self _last: $# in: cell.
      hash = 0 ifTrue: [''] ifFalse: [cell copyFrom: 1 to: hash - 1]]
    ifFalse: [nil].
  allowed := Set with: target.
  model := self _reader: aReader at: #catalogModel.
  (model notNil and: [(model at: 'entities') includesKey: target]) ifTrue: [
    allowed addAll: (PBComposition subtypesOf: target in: model)].
  (prefix notNil and: [allowed includes: prefix]) ifFalse: [
    ^ PBValidationError signal: 'The conversion of the ''attribute_to_role'' migration of '
      , (PBStatements repr: ((aMigration at: 'from') at: 'name')) , ' gives ' , (PBStatements repr: aValue)
      , ' for a ' , (PBStatements repr: aRecord _pbRecordTypeName) , ' record, which is not a cell of ' , target
      , ' or one of its subtypes: the role ' , (PBStatements repr: ((aMigration at: 'to') at: 'name'))
      , ' links an entity of that type'].
  exists := self _reader: aReader at: #existsBlock.
  (exists notNil and: [(exists value: cell) not]) ifTrue: [
    ^ PBValidationError signal: 'The conversion of the ''attribute_to_role'' migration of '
      , (PBStatements repr: ((aMigration at: 'from') at: 'name')) , ' gives the cell ' , (PBStatements repr: cell)
      , ' for a ' , (PBStatements repr: aRecord _pbRecordTypeName)
      , ' record, which does not exist in this version: a migration never creates a dangling link'].
  ^ PBMutableObject name: cell.

PBMigrations class >> _asAtoms: aMigration end: aCollection record: aRecord reader: aReader
  | relationship holder parts entity build out |
  relationship := (aMigration at: 'to') at: 'target'.
  build := self _reader: aReader at: #recordsBlock.
  build isNil ifFalse: [build := build value: relationship].
  build isNil ifTrue: [
    ^ PBNotSupportedError signal: (PBStatements repr: relationship) , ' has no class registered in this process; the atoms a '
      , '''relation_to_relationship'' migration reads are records of its semantic class'].
  holder := (aMigration at: 'to') at: 'inverse'.
  parts := ((aMigration at: 'conversion') at: 'ast') asArray allButFirst.
  entity := self _reader: aReader at: #entity.
  out := aCollection class new.
  aCollection do: [:each |
    | member |
    member := each.
    (member isClassObject not and: [member isKindOf: PBMutableObject])
      ifTrue: [
        | names values |
        names := OrderedCollection new.
        values := OrderedCollection new.
        entity isNil ifFalse: [names add: holder. values add: entity].
        parts do: [:each2 |
          | part tree i |
          part := each2 asArray.
          tree := part last.
          i := names indexOf: part first.
          i = 0 ifTrue: [names add: part first. values add: nil. i := names size].
          values at: i put: (tree asArray = #('self')
            ifTrue: [each]
            ifFalse: [PBCodec canonical: (tree asArray at: 2)])].
        member := build value: (PBFrozenDict withAssociations:
          ((1 to: names size) asArray collect: [:i | (names at: i) -> (values at: i)]))]
      ifFalse: [
        (self typeNameOf: member) = relationship ifFalse: [
          ^ PBValidationError signal: 'The ''relation_to_relationship'' migration of '
            , (PBStatements repr: ((aMigration at: 'from') at: 'name'))
            , ' reads a member that is neither an entity handle nor an atom of ' , (PBStatements repr: relationship)
            , ' (a ' , (PBRegistryRoots _pyTypeName: member) , ') in a '
            , (PBStatements repr: aRecord _pbRecordTypeName) , ' record: a role links an entity']].
    out := (out isKindOf: PBList) ifTrue: [out appendLast: member] ifFalse: [out add: member]].
  ^ out.

"=== the install's checks (phase 5, Task 8; pre-flight F10) ===========================================

 proto_db v2.0.0rc6 semantic/migrations.py reused_names :630, concept_names :670, reused_enumeration_names :700,
 stricter_on_stored :708, _added_requirements :741, _holds :767, _added_invariants :784, _added_value_types :811,
 check_installed :829, _changed_identity :887, _changed_periods :900, _audit_periods :907, _audit_identity :925,
 _added_keys :955, _check_key_storage :975, _moved_key_parts :984, _audit_keys :994, _new_aggregates_read :1022,
 _audit_atoms :1037, _audit_invariants :1068, audit_install :1121, _family :1711, family_records :1747, _rewrite
 :2042, _stored_value :2049; constraints.py _operands, _reads_period; rules.py atom_owner, _read_through. The
 catalog-only checks run where an install composes (semstore.st mergedModel:registry:statements:); audit_install
 at the installModule: call, outside every lock (F9); check_installed at commit, called by PBConstraints checkCommit:.

 The parts of audit_install a later task was to port (the F10 alternative, decision P5-30) are all ported: the key
 audit and the count of the atoms an end holds when a relationship becomes identified (Task 10, #keys, #identity),
 and the evaluation of a structural invariant over stored entities and atoms (Task 11, #invariants and
 #relationshipInvariants: auditInvariants:..., through PBConstraints evaluateRule:...); no part is refused under its
 feature any more."

"migrations.py _invalid: PBValidationError 'Invalid migration: <detail>'."
PBMigrations class >> _invalid: aDetail
  ^ PBValidationError signal: 'Invalid migration: ' , aDetail.

"migrations.py KEY_SEPARATOR."
PBMigrations class >> keySeparator
  ^ '~'.

"The sorted union of the linearization and the subtypes of aTypeName in aModel (_related, as the install checks
 compute it): the types whose elements share a namespace with its."
PBMigrations class >> _related: aTypeName model: aModel
  | names |
  names := Set new.
  names addAll: (PBComposition linearizationOf: aTypeName in: aModel).
  names addAll: (PBComposition subtypesOf: aTypeName in: aModel).
  ^ PBRegistry _sortByCodePoint: names asArray.

PBMigrations class >> _list: anItem at: aKey
  ^ ((anItem at: aKey ifAbsent: [#()]) ifNil: [#()]) asArray.

PBMigrations class >> _sortedNames: aMap
  ^ PBRegistry _sortByCodePoint: (PBCatalogModel _keysOf: aMap) asArray.

"reused_names: refuse a module of aModules (module name -> Module item, the modules an install adds) that extends or
 declares a retired type of aStoredEntities, or declares an element named like an alias or a retired element of a
 stored type that shares a namespace with it in aModel (E3: a name in the model is never reused)."
PBMigrations class >> reusedNames: aStoredEntities modules: aModules model: aModel
  (self _sortedNames: aModules) do: [:moduleName |
    (self _list: (aModules at: moduleName) at: 'extensions') do: [:extension |
      | typeName where stored related taken |
      typeName := extension at: 'extends'.
      where := 'the module ' , (PBStatements repr: moduleName) , ' extends ' , (PBStatements repr: typeName).
      stored := aStoredEntities at: typeName ifAbsent: [nil].
      (stored notNil and: [self isRetired: stored]) ifTrue: [
        ^ self _invalid: where , ', which is retired; its name is perennial'].
      related := ((aModel at: 'entities') includesKey: typeName)
        ifTrue: [self _related: typeName model: aModel]
        ifFalse: [{ typeName }].
      taken := PBItemMap new.
      related do: [:owner |
        #('attributes' 'roles' 'intents' 'constraints') do: [:field |
          (self _list: (aStoredEntities at: owner ifAbsent: [PBItemMap new]) at: field) do: [:element |
            (self _list: element at: 'aliases') do: [:alias |
              (taken includesKey: alias) ifFalse: [
                taken at: alias put: 'an alias of ' , owner , '.' , (element at: 'name') , ' (renamed)']].
            ((self isRetired: element) and: [(taken includesKey: (element at: 'name')) not]) ifTrue: [
              taken at: (element at: 'name') put: owner , '.' , (element at: 'name') , ' is retired']]]].
      (self _list: extension at: 'elements') do: [:element |
        (taken includesKey: (element at: 'name')) ifTrue: [
          ^ self _invalid: where , ' with an element ' , (PBStatements repr: (element at: 'name'))
            , ': the name is perennial, ' , (taken at: (element at: 'name')) , '; a name in the model is never reused']]]].
  ^ self.

"concept_names (D103): refuse a module of aModules that declares an element named like a defined concept in force of
 aStoredEntities (statements in force included) on a type that shares a namespace with it in aModel."
PBMigrations class >> conceptNames: aStoredEntities modules: aModules model: aModel
  (self _sortedNames: aModules) do: [:moduleName |
    (self _list: (aModules at: moduleName) at: 'extensions') do: [:extension |
      | typeName related concepts |
      typeName := extension at: 'extends'.
      related := ((aModel at: 'entities') includesKey: typeName)
        ifTrue: [self _related: typeName model: aModel]
        ifFalse: [{ typeName }].
      concepts := PBItemMap new.
      related do: [:owner |
        (self _list: (aStoredEntities at: owner ifAbsent: [PBItemMap new]) at: 'attributes') do: [:element |
          ((PBStatements isDefinedConcept: element) and: [(concepts includesKey: (element at: 'name')) not]) ifTrue: [
            concepts at: (element at: 'name')
              put: { element at: 'inherited_from' ifAbsent: [owner]. (self _list: element at: 'provenance') last }]]].
      (self _list: extension at: 'elements') do: [:element |
        (concepts includesKey: (element at: 'name')) ifTrue: [| found statement |
          found := concepts at: (element at: 'name').
          statement := found last.
          ^ PBValidationError signal: 'The module ' , (PBStatements repr: moduleName) , ' extends '
            , (PBStatements repr: typeName) , ' with an element ' , (PBStatements repr: (element at: 'name'))
            , ', the name of the defined concept ' , found first , '.' , (element at: 'name') , ' in force (statement '
            , statement , '): the module''s element would silently replace the accepted definition for every '
            , 'consumer.  Retract the defined concept (retract(' , (PBStatements repr: statement)
            , ', reason=...); propose it again under another name if it is still wanted), or give the module''s '
            , 'element another name.']]]].
  ^ self.

"reused_enumeration_names: refuse an enumeration of aModel named like a type of aStoredEntities (E3)."
PBMigrations class >> reusedEnumerationNames: aStoredEntities model: aModel
  (self _sortedNames: (aModel at: 'enumerations' ifAbsent: [PBItemMap new])) do: [:name |
    (aStoredEntities includesKey: name) ifTrue: [
      ^ self _invalid: 'the enumeration ' , (PBStatements repr: name) , ' is named like a type of the stored catalog'
        , ((self isRetired: (aStoredEntities at: name)) ifTrue: [' (retired)'] ifFalse: ['']) , '; a name in the model is never reused']].
  ^ self.

"stricter_on_stored (D84): refuse an install whose composition aModel makes a type of aStored abstract or complete,
 or gives a stored field an enforced enumeration: each is an audited tighten. Catalog-only: no record is read."
PBMigrations class >> stricterOnStored: aStored model: aModel
  | hint enumerations storedEnumerations entities |
  hint := 'it is stricter on the data the stored type may hold, so it is a ''tighten'' promotion '
    , '(SemanticSession.promote(subject, reason=..., to=...)), audited over the stored data, never an install'.
  enumerations := aModel at: 'enumerations' ifAbsent: [PBItemMap new].
  storedEnumerations := aStored at: 'enumerations' ifAbsent: [PBItemMap new].
  entities := aStored at: 'entities'.
  (self _sortedNames: entities) do: [:typeName |
    | before after storedElements |
    before := entities at: typeName.
    after := (aModel at: 'entities') at: typeName ifAbsent: [nil].
    after isNil ifFalse: [
      #('abstract' 'complete') do: [:key |
        ((PBComposition _truthy: (after at: key ifAbsent: [nil]))
            and: [(PBComposition _truthy: (before at: key ifAbsent: [nil])) not]) ifTrue: [
          ^ self _invalid: 'the install makes the stored type ' , (PBStatements repr: typeName) , ' ' , key , ': ' , hint]].
      storedElements := PBItemMap new.
      #('attributes' 'roles') do: [:collection |
        (self _list: before at: collection) do: [:element | storedElements at: (element at: 'name') put: element]].
      #('attributes' 'roles') do: [:collection |
        (self _list: after at: collection) do: [:element |
          | name was enumeration |
          name := element at: 'name'.
          was := storedElements at: name ifAbsent: [nil].
          enumeration := element at: 'enumeration' ifAbsent: [nil].
          (enumeration notNil and: [((enumerations at: enumeration ifAbsent: [PBItemMap new]) at: 'enforced' ifAbsent: [false]) == true])
            ifTrue: [| old |
              old := was isNil ifTrue: [nil] ifFalse: [was at: 'enumeration' ifAbsent: [nil]].
              (was notNil and: [(old notNil and: [((storedEnumerations at: old ifAbsent: [PBItemMap new]) at: 'enforced' ifAbsent: [false]) == true]) not])
                ifTrue: [
                  ^ self _invalid: 'the install gives the stored field ' , typeName , '.' , name , ' the enforced enumeration '
                    , (PBStatements repr: enumeration) , ': ' , hint]]]]]].
  ^ self.

"=== audit_install: what an install adds to the stored types ================================================"

"_added_requirements: { type name. element. what } of each required field without a default, end of cardinality one,
 or lower bound of at least one aModel adds to a current type of aStored, declared on the type itself."
PBMigrations class >> addedRequirements: aStored model: aModel
  | out entities |
  out := OrderedCollection new.
  entities := aStored at: 'entities'.
  (self _sortedNames: entities) do: [:typeName |
    | before after known |
    before := entities at: typeName.
    after := (aModel at: 'entities') at: typeName ifAbsent: [nil].
    (after isNil or: [self isRetired: before]) ifFalse: [
      known := Set new.
      #('attributes' 'roles') do: [:c | (self _list: before at: c) do: [:e | known add: (e at: 'name')]].
      #('attributes' 'roles') do: [:c |
        (self _list: after at: c) do: [:element |
          ((known includes: (element at: 'name')) or: [(element includesKey: 'inherited_from') or: [self isRetired: element]])
            ifFalse: [
              (element includesKey: 'target')
                ifTrue: [| bounds |
                  bounds := PBDeclarationChecks boundsOf: (element at: 'cardinality' ifAbsent: [nil]).
                  (bounds notNil and: [bounds first >= 1]) ifTrue: [
                    out add: { typeName. element. 'the end ' , (PBStatements repr: (element at: 'name')) , ' of cardinality '
                      , (PBStatements repr: (element at: 'cardinality')) }]]
                ifFalse: [
                  "element.get('required') in rc6: its truth value, not an identity with true (ledger line 95)."
                  ((element at: 'kind' ifAbsent: ['field']) = 'field'
                      and: [(PBDeclarationChecks truthy: (element at: 'required' ifAbsent: [nil]))
                      and: [(element includesKey: 'default') not]]) ifTrue: [
                    out add: { typeName. element. 'the required field ' , (PBStatements repr: (element at: 'name')) }]]]]]]].
  ^ out asArray.

"What an install's composition aModel adds to the stored types of aStored that its audit evaluates against their
 records (phase 5, Task 8 fix round 1; decision P5-31): one text per finding of addedRequirements:model:,
 addedValueTypes:model:, addedKeys:model:, addedInvariants:model:, changedIdentity:model: and changedPeriods:model:,
 naming the type and what is added (an invariant or a typed field with its whole catalog map, a key with its fields). Engine code over
 catalog maps only: no record is read and no expression evaluated, so the merge under the space root runs it
 (PBSemanticCommit _checkCovered:stored:model:) against the findings the call's audit covered."
PBMigrations class >> installFindings: aStored model: aModel
  | out |
  out := OrderedCollection new.
  (self addedRequirements: aStored model: aModel) do: [:each |
    out add: 'the requirement ' , (each at: 3) , ' on ' , (each at: 1)].
  (self addedValueTypes: aStored model: aModel) do: [:each |
    out add: 'the value type of ' , each first , '.' , (PBStatements repr: (each last at: 'name' ifAbsent: [nil])) , ' '
      , (PBCatalogModel repr: (PBCatalogItems plain: each last))].
  (self addedKeys: aStored model: aModel) do: [:each |
    out add: 'the key ' , (PBCatalogModel repr: (each at: 2) asArray) , ' of ' , (each at: 1)].
  (self addedInvariants: aStored model: aModel) do: [:each |
    out add: 'the invariant ' , (PBStatements repr: (each last at: 'name' ifAbsent: [nil])) , ' of ' , each first , ' '
      , (PBCatalogModel repr: (PBCatalogItems plain: each last))].
  (self changedIdentity: aStored model: aModel) do: [:each |
    out add: 'the identity of ' , each first].
  (self changedPeriods: aStored model: aModel) do: [:each |
    out add: 'the period of ' , each].
  ^ out asArray.

"_stored_value (keyspec _step): the value aRecord holds under the storage key of anElement, or PBMissing default."
PBMigrations class >> storedValueOf: anElement in: aRecord
  ^ self _own: aRecord name: (self storageKey: anElement) ifAbsent: [PBMissing default].

"_holds: whether the stored aRecord satisfies the requirement of the new anElement (engine code)."
PBMigrations class >> holds: anElement record: aRecord
  | value bounds count |
  value := self storedValueOf: anElement in: aRecord.
  (anElement includesKey: 'target') ifFalse: [^ value ~~ PBMissing default and: [value notNil]].
  bounds := PBDeclarationChecks boundsOf: (anElement at: 'cardinality').
  bounds last = 1 ifTrue: [^ value ~~ PBMissing default and: [value notNil]].
  count := (self _isEnd: value) ifTrue: [value count] ifFalse: [0].
  ^ bounds first <= count and: [bounds last isNil or: [count <= bounds last]].

"_added_invariants: { type name. constraint } of each structural invariant aModel adds to a current type of aStored
 that the stored type does not hold as an enforced structural rule, declared on the type itself, enforceable."
PBMigrations class >> addedInvariants: aStored model: aModel
  | out entities |
  out := OrderedCollection new.
  entities := aStored at: 'entities'.
  (self _sortedNames: entities) do: [:typeName |
    | before after structural |
    before := entities at: typeName.
    after := (aModel at: 'entities') at: typeName ifAbsent: [nil].
    (after isNil or: [self isRetired: before]) ifFalse: [
      structural := ((self _list: before at: 'constraints') select: [:c |
          (PBComposition effectiveLevel: c) = 'structural' and: [(PBComposition unenforcedReason: before of: c) isNil]])
        collect: [:c | c at: 'name'].
      (self _list: after at: 'constraints') do: [:constraint |
        ((constraint includesKey: 'inherited_from') or: [(structural includes: (constraint at: 'name'))
            or: [(PBComposition effectiveLevel: constraint) ~= 'structural'
            or: [(PBComposition unenforcedReason: after of: constraint) notNil]]])
          ifFalse: [out add: { typeName. constraint }]]]].
  ^ out asArray.

"_added_value_types: { type name. field } of each stored field whose value type aModel enforces on a current type of
 aStored where it was not enforced, declared on the type itself."
PBMigrations class >> addedValueTypes: aStored model: aModel
  | out entities |
  out := OrderedCollection new.
  entities := aStored at: 'entities'.
  (self _sortedNames: entities) do: [:typeName |
    | before after enforced |
    before := entities at: typeName.
    after := (aModel at: 'entities') at: typeName ifAbsent: [nil].
    (after isNil or: [self isRetired: before]) ifFalse: [
      enforced := ((self _list: before at: 'attributes') select: [:e | PBComposition valueTypeEnforced: aStored element: e])
        collect: [:e | e at: 'name'].
      (self _list: after at: 'attributes') do: [:element |
        ((PBComposition valueTypeEnforced: aModel element: element) and: [(element includesKey: 'inherited_from') not
            and: [(self isRetired: element) not and: [(enforced includes: (element at: 'name')) not]]])
          ifTrue: [out add: { typeName. element }]]]].
  ^ out asArray.

"_changed_identity: { relationship. its atoms were in ends } of each current relationship of aStored whose
 identified aModel changes."
PBMigrations class >> changedIdentity: aStored model: aModel
  | out entities |
  out := OrderedCollection new.
  entities := aStored at: 'entities'.
  (self _sortedNames: entities) do: [:typeName |
    | before after |
    before := entities at: typeName.
    after := (aModel at: 'entities') at: typeName ifAbsent: [nil].
    (after isNil or: [(self isRetired: before) or: [(before includesKey: 'roles') not]]) ifFalse: [
      (PBComposition _truthy: (before at: 'identified' ifAbsent: [nil])) = (PBComposition _truthy: (after at: 'identified' ifAbsent: [nil]))
        ifFalse: [out add: { typeName. PBComposition atomsInEnds: before }]]].
  ^ out asArray.

"_changed_periods: the current types of aStored whose validity aModel changes."
PBMigrations class >> changedPeriods: aStored model: aModel
  | out entities |
  out := OrderedCollection new.
  entities := aStored at: 'entities'.
  (self _sortedNames: entities) do: [:typeName |
    | before after |
    before := entities at: typeName.
    after := (aModel at: 'entities') at: typeName ifAbsent: [nil].
    (after isNil or: [self isRetired: before]) ifFalse: [
      (PBCatalogItems plain: ((before at: 'validity' ifAbsent: [nil]) ifNil: [PBItemMap new]))
          = (PBCatalogItems plain: ((after at: 'validity' ifAbsent: [nil]) ifNil: [PBItemMap new]))
        ifFalse: [out add: typeName]]].
  ^ out asArray.

"_added_keys: { relationship. key. owner type. end } of each key aModel enforces on a current relationship of aStored
 whose key was not enforced."
PBMigrations class >> addedKeys: aStored model: aModel
  | out entities |
  out := OrderedCollection new.
  entities := aStored at: 'entities'.
  (self _sortedNames: entities) do: [:typeName |
    | before after key role |
    before := entities at: typeName.
    after := (aModel at: 'entities') at: typeName ifAbsent: [nil].
    ((after isNil or: [(after includesKey: 'roles') not]) or: [((after at: 'key_enforced' ifAbsent: [false]) == true) not
        or: [(before at: 'key_enforced' ifAbsent: [false]) == true or: [self isRetired: before]]])
      ifFalse: [
        key := (after at: 'key') asArray.
        role := (self _list: after at: 'roles') detect: [:r | (r at: 'name') = key first].
        out add: { typeName. key. role at: 'target'. role at: 'inverse' ifAbsent: [nil] }]].
  ^ out asArray.

"_moved_key_parts: the fields of aKey (of aRelationship in aModel) a change of type moved to another storage key."
PBMigrations class >> movedKeyParts: aModel relationship: aRelationship key: aKey
  ^ ((self _list: ((aModel at: 'entities') at: aRelationship) at: 'attributes') select: [:e |
      | storage |
      storage := e at: 'storage' ifAbsent: [''].
      (aKey includes: (e at: 'name')) and: [(storage includesSubstring: self keySeparator)
        and: [(storage endsWith: '~retired') not]]])
    collect: [:e | e at: 'name'].

"_check_key_storage: refuse enforcing aKey of aRelationship over fields a change of type moved."
PBMigrations class >> checkKeyStorage: aModel relationship: aRelationship key: aKey what: aWhat
  | moved |
  moved := self movedKeyParts: aModel relationship: aRelationship key: aKey.
  moved isEmpty ifFalse: [
    ^ self _invalid: aWhat , ' ' , (PBStatements repr: aRelationship) , ' the key ' , (PBCatalogModel repr: aKey asArray)
      , ', whose fields ' , (PBCatalogModel repr: moved asArray) , ' a change of type moved: their stored values are of '
      , 'two kinds, and a key over them is not built by this revision'].
  ^ self.

"_family: { cell prefixes (sorted). record types } of aTypeName in aModel."
PBMigrations class >> familyOf: aTypeName model: aModel
  | kinds prefixes |
  kinds := (PBComposition subtypesOf: aTypeName in: aModel) copy.
  kinds add: aTypeName.
  prefixes := Set new.
  kinds do: [:kind | prefixes addAll: (PBComposition linearizationOf: kind in: aModel)].
  ^ { PBRegistry _sortByCodePoint: prefixes asArray. kinds }.

"family_records: { names. records } of the type family of aTypeName in the version aTransaction started from, read
 without a precondition: names every cell, in name order, whose type prefix is a supertype of the type or of one of
 its subtypes; records the { name. record } pairs among them whose record is of the type or a subtype."
PBMigrations class >> familyRecords: aModel type: aTypeName transaction: aTransaction
  | family cells names records |
  family := self familyOf: aTypeName model: aModel.
  cells := aTransaction _root mutables.
  names := (PBRegistry _sortByCodePoint: cells keys asArray) select: [:name |
    (family first includes: (self cellTypeName: name)) ].
  records := OrderedCollection new.
  names do: [:name | | record |
    record := cells getAt: name.
    ((family last) includes: (self typeNameOf: record)) ifTrue: [records add: { name. record }]].
  ^ { names. records asArray }.

"rules.py _read_through: the cell names and each cell of aNames read through aTransaction (D73 preconditions: a
 creation, a removal or a change of one committed meanwhile conflicts its commit)."
PBMigrations class >> readThrough: aTransaction names: aNames
  aTransaction mutableNames.
  aNames do: [:name | aTransaction getMutable: name].
  ^ self.

PBMigrations class >> _family: aTypeName in: aFamilies stored: aStored transaction: aTransaction
  ^ aFamilies at: aTypeName ifAbsentPut: [self familyRecords: aStored type: aTypeName transaction: aTransaction].

"rules.py atom_owner: { owner type. end element } of the end that holds the atoms of aRelationship, or nil."
PBMigrations class >> atomOwner: aModel relationship: aRelationship
  | role owner |
  role := (self _list: ((aModel at: 'entities') at: aRelationship) at: 'roles')
    detect: [:r | PBComposition _truthy: (r at: 'inverse' ifAbsent: [nil])] ifNone: [nil].
  role isNil ifTrue: [^ nil].
  owner := role at: 'target'.
  ^ { owner. (self _list: ((aModel at: 'entities') at: owner) at: 'attributes')
      detect: [:e | (e at: 'name') = (role at: 'inverse')] ifNone: [nil] }.

"constraints.py _reads_period: whether aTree applies valid_at to its own record (outside an aggregate's operands)."
PBMigrations class >> _readsPeriod: aTree
  | stack |
  stack := OrderedCollection with: aTree.
  [stack isEmpty] whileFalse: [| node |
    node := PBSchema _plainNode: stack removeLast.
    ((node isClassObject not and: [node isKindOf: Array]) and: [node notEmpty and: [(PBCatalogModel _isText: node first)
        and: [(#('const' 'attr') includes: node first) not]]]) ifTrue: [
      node first = 'valid_at' ifTrue: [^ true].
      (#('sum' 'count' 'min' 'max' 'avg' 'via' 'root') includes: node first) ifFalse: [stack addAll: node allButFirst]]].
  ^ false.

"constraints.py _operands: the stored keys of anEntity that aTree reads (its dependencies, a computed attribute
 replaced by the dependencies of its expression; every key a moved element may be stored under)."
PBMigrations class >> operandsOf: anEntity tree: aTree
  | names seen pending validity |
  names := Set new.
  seen := Set new.
  pending := OrderedCollection withAll: (PBExpressionText dependencies: aTree).
  validity := anEntity at: 'validity' ifAbsent: [nil].
  ((PBComposition _truthy: validity) and: [self _readsPeriod: aTree]) ifTrue: [
    pending add: (validity at: 'start'); add: (validity at: 'end')].
  [pending isEmpty] whileFalse: [| name element |
    name := pending removeLast.
    (seen includes: name) ifFalse: [
      seen add: name.
      element := ((self _list: anEntity at: 'attributes') , (self _list: anEntity at: 'roles'))
        detect: [:e | (e at: 'name') = name or: [(self _list: e at: 'aliases') includes: name]] ifNone: [nil].
      (element notNil and: [(element at: 'kind' ifAbsent: [nil]) = 'computed' and: [element includesKey: 'expression']])
        ifTrue: [| tree |
          tree := (element at: 'expression') at: 'ast'.
          pending addAll: (PBExpressionText dependencies: tree).
          ((PBComposition _truthy: validity) and: [self _readsPeriod: tree]) ifTrue: [
            pending add: (validity at: 'start'); add: (validity at: 'end')]]
        ifFalse: [
          element isNil
            ifTrue: [names add: name]
            ifFalse: [
              names add: name; add: (element at: 'name'); addAll: (self _list: element at: 'aliases');
                add: (self storageKey: element)]]]].
  ^ names.

"_new_aggregates_read: the maintained aggregates aModel adds to the stored type aTypeName that aConstraint reads."
PBMigrations class >> newAggregatesRead: aStored model: aModel type: aTypeName constraint: aConstraint
  | entity known read |
  entity := (aModel at: 'entities') at: aTypeName.
  known := Set new.
  #('attributes' 'roles') do: [:c |
    (self _list: ((aStored at: 'entities') at: aTypeName) at: c) do: [:e | known add: (e at: 'name')]].
  read := self operandsOf: entity tree: ((aConstraint at: 'expression') at: 'ast').
  ^ PBRegistry _sortByCodePoint: (((self _list: entity at: 'attributes') select: [:e |
      (e at: 'kind' ifAbsent: [nil]) = 'computed_stored' and: [(known includes: (e at: 'name')) not
        and: [read includes: (e at: 'name')]]]) collect: [:e | e at: 'name']) asArray.

"_rewrite: how a violator of the value type of the stored field anElement is repaired."
PBMigrations class >> rewriteHint: anElement
  ^ 'rewrite each violator''s ' , (anElement at: 'name') , ' as a value of the kind '
    , (PBStatements repr: (anElement at: 'value_type')) , ' (or nil) with a semantic update (an int a write widens '
    , 'into a decimal or float field already conforms)'.

PBMigrations class >> _plural: anInteger one: aOne many: aMany
  ^ anInteger = 1 ifTrue: [aOne] ifFalse: [aMany].

"audit_install: at the installModule: call, outside every lock (P-C), refuse (PBValidationError, rc6's texts) an
 install whose composition aModel adds to a type of the stored catalog model aStored a requirement some stored
 entity of the type family does not satisfy (D84), a value type it enforces that a stored value does not hold, a
 period changed on a stored type with records, a relationship made not identified with stored atoms, a key two
 stored atoms of one owner share, and a structural invariant a stored entity or atom does not satisfy (every part
 decision P5-30 refused under its feature is ported: Tasks 10 and 11). The
 records are read from the version aTransaction started from without a precondition, then every family's cell names
 and cells are read through aTransaction, so a write that lands before its commit conflicts it."
PBMigrations class >> auditInstall: aTransaction stored: aStored model: aModel
  | found keys invariants typed identity periods families |
  (aStored isNil or: [aModel isNil]) ifTrue: [^ self].
  found := self addedRequirements: aStored model: aModel.
  keys := self addedKeys: aStored model: aModel.
  invariants := self addedInvariants: aStored model: aModel.
  typed := self addedValueTypes: aStored model: aModel.
  identity := self changedIdentity: aStored model: aModel.
  periods := self changedPeriods: aStored model: aModel.
  (found isEmpty and: [keys isEmpty and: [invariants isEmpty and: [typed isEmpty and: [identity isEmpty and: [periods isEmpty]]]]])
    ifTrue: [^ self].
  "The audit reads stored data and, for an invariant, evaluates user code: refused before anything with the space root
   held (P-C), named as rc6's evaluate_rule names the first invariant's audit when there is one."
  PBPurity checkNotHoldingRoot: (invariants isEmpty
    ifTrue: ['the install audit']
    ifFalse: ['The install audit of the invariant '
      , (PBStatements repr: (self ruleName: invariants first first constraint: invariants first last))]).
  families := PBItemMap new.
  "_audit_identity"
  identity do: [:pair | | relationship inEnds count |
    relationship := pair first.
    inEnds := pair last.
    inEnds
      ifTrue: [| owner |
        owner := self atomOwner: aStored relationship: relationship.
        owner isNil ifFalse: [| kinds |
          kinds := (self familyOf: relationship model: aStored) last.
          count := 0.
          ((self _family: owner first in: families stored: aStored transaction: aTransaction) last) do: [:each |
            (PBConstraints endMembers: each last element: owner last reader: nil) do: [:member |
              (kinds includes: (self typeNameOf: member last)) ifTrue: [count := count + 1]]].
          count > 0 ifTrue: [
            ^ PBValidationError signal: 'The install makes the stored relationship ' , (PBStatements repr: relationship)
              , ' identified, and ' , count printString , ' atom' , (self _plural: count one: ' of it is' many: 's of it are')
              , ' stored: an identified relationship keeps each atom in a cell of its own and the ends hold its handle, so '
              , 'the stored atoms would have to move, and this revision has no migration that moves them.  Remove the '
              , 'stored atoms first (SemanticSession.unrelate), then install; or keep the relationship as it is stored']]]
      ifFalse: [
        count := (self _family: relationship in: families stored: aStored transaction: aTransaction) last size.
        count > 0 ifTrue: [
          ^ PBValidationError signal: 'The install makes the stored relationship ' , (PBStatements repr: relationship)
            , ' no longer identified, and ' , count printString , ' atom' , (self _plural: count one: ' of it is' many: 's of it are')
            , ' stored: an identified relationship keeps each atom in a cell of its own and the ends hold its handle, so '
            , 'the stored atoms would have to move, and this revision has no migration that moves them.  Remove the '
            , 'stored atoms first (SemanticSession.unrelate), then install; or keep the relationship as it is stored']]].
  "_audit_periods"
  periods do: [:typeName | | count |
    count := (self _family: typeName in: families stored: aStored transaction: aTransaction) last size.
    count > 0 ifTrue: [
      ^ PBValidationError signal: 'The install changes the period (valid time) of the stored type '
        , (PBStatements repr: typeName) , ', and ' , count printString , ' record'
        , (self _plural: count one: ' of it is' many: 's of it are') , ' stored: each stored record would need a period, '
        , 'and this revision has no migration that gives one.  Declare the period on a new type, or keep the type as '
        , 'it is stored']].
  "_audit_keys"
  keys isEmpty ifFalse: [| entities concepts |
    "rc6 reads each owner through a session over the version the transaction read, outside its read set (rules
     _unrecorded, D73): a snapshot at its reference"
    entities := PBEntityReader on: (aTransaction database snapshotAt: aTransaction snapshotRef) semanticSession.
    concepts := entities conceptReader: entities schema.
    keys do: [:each | | violators |
      self checkKeyStorage: aModel relationship: (each at: 1) key: (each at: 2) what: 'The install gives the stored relationship'.
      violators := PBConstraints keyViolators: aModel relationship: (each at: 1) key: (each at: 2)
        records: (self _family: (each at: 3) in: families stored: aStored transaction: aTransaction) last
        convert: [:record :handle | entities convert: record entity: handle schema: entities schema]
        reader: concepts.
      violators isEmpty ifFalse: [
        ^ PBValidationError signal: 'The install gives the stored relationship ' , (PBStatements repr: (each at: 1))
          , ' the key (' , (', ' join: (each at: 2)) , '), which ' , violators size printString , ' stored entit'
          , (self _plural: violators size one: 'y does' many: 'ies do') , ' not satisfy (first: ' , violators first
          , ', whose end ' , (PBStatements repr: (each at: 4)) , ' holds two atoms with one value of the key): nothing '
          , 'stricter takes effect over stored data without an audit.  Remove the duplicates first, then install']]].
  "the requirements"
  found do: [:each | | violators |
    violators := ((self _family: (each at: 1) in: families stored: aStored transaction: aTransaction) last
      reject: [:pair | self holds: (each at: 2) record: pair last]) collect: [:pair | pair first].
    violators isEmpty ifFalse: [
      ^ PBValidationError signal: 'The install adds to the stored type ' , (PBStatements repr: (each at: 1)) , ' '
        , (each at: 3) , ', which ' , violators size printString , ' stored entit'
        , (self _plural: violators size one: 'y does' many: 'ies do') , ' not satisfy (first: ' , violators first
        , '): nothing stricter takes effect over stored data without an audit.  Declare it optional first (a field '
        , 'not required, an end ''0..1'' or ''many''), give the stored entities their values, then make it stricter '
        , 'with SemanticSession.promote(subject, reason=..., to=...)']].
  "the value types"
  typed do: [:each | | violators |
    violators := ((self _family: each first in: families stored: aStored transaction: aTransaction) last
      reject: [:pair | self acceptsValue: (self storedValueOf: each last in: pair last) in: each last])
      collect: [:pair | pair first].
    violators isEmpty ifFalse: [
      ^ PBValidationError signal: 'The install enforces on the stored type ' , (PBStatements repr: each first)
        , ' the value type of its field ' , (PBStatements repr: (each last at: 'name')) , ', '
        , (PBStatements repr: (each last at: 'value_type')) , ', which ' , violators size printString , ' stored entit'
        , (self _plural: violators size one: 'y does' many: 'ies do') , ' not hold (first: ' , violators first
        , ', whose value is of another kind): nothing stricter takes effect over stored data without an audit.  First '
        , (self rewriteHint: each last) , ', then install']].
  "_audit_invariants"
  invariants isEmpty ifFalse: [
    self auditInvariants: invariants transaction: aTransaction stored: aStored model: aModel families: families].
  families do: [:pair | self readThrough: aTransaction names: pair first].
  ^ self.

"rules.py rule_name: Type.constraint, the type being the one that declares aConstraint (its inherited_from)."
PBMigrations class >> ruleName: aTypeName constraint: aConstraint
  ^ (aConstraint at: 'inherited_from' ifAbsent: [aTypeName]) , '.' , (aConstraint at: 'name').

"_audit_invariants (migrations.py :1062): the install audit of the structural invariants aFound ({ type. constraint }
 pairs, addedInvariants:model:) over the version aTransaction read (the families it reads go to aFamilies, which the
 caller reads through the transaction): refused while a stored entity of the type family does not satisfy one. An
 invariant is an expression of the model, user code: it is evaluated here, outside every lock, through the one
 guarded entry point of a rule's evaluation (PBConstraints evaluateRule:..., which refuses to run under the space
 root; P-C), with the reader of a session over the snapshot whose catalog is the composition aModel
 (PBCompositionReader: a default or a computed attribute the same install adds reads as it will after the commit), on
 each stored record. A non-boolean result counts as a violation. An invariant over a maintained aggregate the same
 install adds is refused over a type with stored entities without being evaluated (newAggregatesRead:...). An
 identified relationship's atoms are cells; the atoms of another live in the ends of its owners (rc6 _audit_atoms)."
PBMigrations class >> auditInvariants: aFound transaction: aTransaction stored: aStored model: aModel families: aFamilies
  | entities composed reader |
  "rc6 _unrecorded(SemanticSession(transaction)) (migrations.py :1079, rules.py :491) is a session over
   database.snapshot_at(transaction.snapshot_ref): the same snapshot as this one (ledger line 165)."
  entities := PBEntityReader on: (aTransaction database snapshotAt: aTransaction snapshotRef) semanticSession.
  composed := PBSchema on: aModel registry: entities schema registry retiredBy: entities schema _retiredBy.
  reader := PBCompositionReader on: entities schema: composed.
  aFound do: [:each | | typeName constraint rule what |
    typeName := each first.
    constraint := each last.
    rule := self ruleName: typeName constraint: constraint.
    what := 'The install audit of the invariant ' , (PBStatements repr: rule).
    (PBComposition atomsInEnds: ((aModel at: 'entities') at: typeName))
      ifTrue: [| owner violators |
        owner := self atomOwner: aModel relationship: typeName.
        owner isNil ifFalse: [
          violators := (PBConstraints atomTally: constraint end: owner last
            records: (self _family: owner first in: aFamilies stored: aStored transaction: aTransaction) last
            convert: [:record :cell |
              entities convert: record entity: (cell isNil ifTrue: [nil] ifFalse: [PBMutableObject name: cell]) schema: composed]
            reader: reader what: what) last.
          violators isEmpty ifFalse: [
            ^ PBValidationError signal: 'The install adds to the stored relationship ' , (PBStatements repr: typeName)
              , ' the structural invariant ' , (PBStatements repr: (constraint at: 'name')) , (self _meaningOf: constraint)
              , ', which ' , violators size printString , ' stored atom' , (self _plural: violators size one: ' does' many: 's do')
              , ' not satisfy (first: an atom the end ' , (PBStatements repr: (owner last at: 'name')) , ' of '
              , violators first , ' holds): nothing stricter takes effect over stored data without an audit.  An atom '
              , 'never changes, so remove the violating atoms first (SemanticSession.unrelate), then install']]]
      ifFalse: [| records unstored violators |
        records := (self _family: typeName in: aFamilies stored: aStored transaction: aTransaction) last.
        unstored := self newAggregatesRead: aStored model: aModel type: typeName constraint: constraint.
        (unstored notEmpty and: [records notEmpty]) ifTrue: [
          ^ PBValidationError signal: 'The install adds to the stored type ' , (PBStatements repr: typeName)
            , ' the structural invariant ' , (PBStatements repr: (constraint at: 'name')) , ', which reads the maintained aggregate'
            , (unstored size > 1 ifTrue: ['s'] ifFalse: ['']) , ' ' , (', ' join: (unstored collect: [:n | PBStatements repr: n]))
            , ' that the same install adds: ' , records size printString , ' stored entit'
            , (self _plural: records size one: 'y holds' many: 'ies hold') , ' no value of it yet, so the invariant cannot be '
            , 'audited over them at install, and nothing stricter takes effect over stored data without an audit.  '
            , 'Install the aggregate with the invariant as an operational rule (Invariant(..., enforced=False, level '
            , '''warned'' or ''audited'')), then make it structural with SemanticSession.promote(' , (PBStatements repr: rule)
            , ', reason=...), whose audit reads the aggregate over the stored entities'].
        violators := (records reject: [:pair |
          PBConstraints evaluateRule: constraint record: pair last reader: reader what: what]) collect: [:pair | pair first].
        violators isEmpty ifFalse: [
          ^ PBValidationError signal: 'The install adds to the stored type ' , (PBStatements repr: typeName)
            , ' the structural invariant ' , (PBStatements repr: (constraint at: 'name')) , (self _meaningOf: constraint)
            , ', which ' , violators size printString , ' stored entit' , (self _plural: violators size one: 'y does' many: 'ies do')
            , ' not satisfy (first: ' , violators first , '): nothing stricter takes effect over stored data without an '
            , 'audit.  Install it as an operational rule first (Invariant(..., enforced=False, level ''warned'' or '
            , '''audited'')), give the stored entities conforming values, then make it structural with '
            , 'SemanticSession.promote(' , (PBStatements repr: rule) , ', reason=...)']]].

"' (meaning)' of aConstraint, or '' when it has none."
PBMigrations class >> _meaningOf: aConstraint
  | meaning |
  meaning := aConstraint at: 'meaning' ifAbsent: [nil].
  ^ (meaning isNil or: [meaning isEmpty]) ifTrue: [''] ifFalse: [' (' , meaning , ')'].

"check_installed (F1): at commit, the entities aTouched (an Array of { cell name. record } the commit writes) of a type
 to which aTransaction's installs add a requirement (addedRequirements:model: of the snapshot's stored catalog and the
 transaction's composition aModel), or whose value type they enforce, must satisfy it; an added structural invariant
 is evaluated on each touched entity of its type family through aReader (PBConstraints checkInvariant:..., Task 11).
 Each refusal is rc6's PBConstraintError (phase 5, Task 9), with its constraint, meaning, entity and values."
PBMigrations class >> checkInstalled: aTransaction model: aModel touched: aTouched reader: aReader
  | stored |
  aTransaction installsPending ifFalse: [^ self].
  stored := PBCatalogModel fromAtoms: (_PBTransactionVersion on: aTransaction).
  stored isNil ifTrue: [^ self].
  (self addedRequirements: stored model: aModel) do: [:each | | kinds |
    kinds := (PBComposition subtypesOf: (each at: 1) in: aModel) copy add: (each at: 1); yourself.
    aTouched do: [:pair |
      ((kinds includes: (self typeNameOf: pair last)) and: [(self holds: (each at: 2) record: pair last) not]) ifTrue: [
        ^ (PBConstraintError
          text: 'The ' , (self typeNameOf: pair last) , ' ' , pair first , ' does not satisfy '
            , (each at: 3) , ', which this transaction''s install adds to ' , (PBStatements repr: (each at: 1))
          constraint: (each at: 1) , '.' , ((each at: 2) at: 'name') , '.'
            , (((each at: 2) includesKey: 'target') ifTrue: ['cardinality'] ifFalse: ['required'])
          meaning: 'Every ' , (each at: 1) , ' satisfies ' , (each at: 3)
          entity: pair first
          values: { ((each at: 2) at: 'name') -> PBMissing default }) signal]]].
  (self addedValueTypes: stored model: aModel) do: [:each | | kinds |
    kinds := (PBComposition subtypesOf: each first in: aModel) copy add: each first; yourself.
    aTouched do: [:pair | | value |
      value := self storedValueOf: each last in: pair last.
      ((kinds includes: (self typeNameOf: pair last)) and: [(self acceptsValue: value in: each last) not]) ifTrue: [
        ^ (self valueTypeRefusal: value element: each last type: (self typeNameOf: pair last)
          where: 'The commit of this transaction''s install' cell: pair first) signal]]].
  (self addedInvariants: stored model: aModel) do: [:each | | kinds |
    kinds := (PBComposition subtypesOf: each first in: aModel) copy add: each first; yourself.
    aTouched do: [:pair | | typeName |
      typeName := self typeNameOf: pair last.
      (kinds includes: typeName) ifTrue: [
        PBConstraints checkInvariant: each last entity: ((aModel at: 'entities') at: typeName) type: typeName
          record: pair last cell: pair first model: aModel reader: aReader]]].
  ^ self.

"value_type_refusal (migrations.py :240): the PBConstraintError, named <type>.<field>.value_type, of aValue, not of the
 value type the stored field anElement of aTypeName declares. It names the kind of the value, never the value; its
 values carry the value only when the field is neither personal nor secret. aWhere names the operation, aCellOrNil
 the entity's cell."
PBMigrations class >> valueTypeRefusal: aValue element: anElement type: aTypeName where: aWhere cell: aCellOrNil
  | name declared withheld |
  name := anElement at: 'name'.
  declared := anElement at: 'value_type'.
  withheld := #('personal' 'secret') includes: (anElement at: 'sensitivity' ifAbsent: [nil]).
  ^ PBConstraintError
    text: aWhere , ': a value of the kind ' , (self _givenKind: aValue) , ' is not a value of the kind '
      , (PBStatements repr: declared) , ' that ' , aTypeName , '.' , name , ' declares; its value type is enforced '
      , '(the structural rule ' , aTypeName , '.' , name , '.value_type)'
    constraint: aTypeName , '.' , name , '.value_type'
    meaning: 'Every ' , name , ' of a ' , aTypeName , ' is a ' , declared
    entity: aCellOrNil
    values: (withheld ifTrue: [#()] ifFalse: [{ name -> aValue }]).

"value_type_refusal's given: the repr of the value kind of aValue, or 'a <type> (no value kind of the model)'."
PBMigrations class >> _givenKind: aValue
  | kind |
  kind := [self valueKindOf: (PBCodec canonical: aValue)] on: PBValidationError do: [:e | e return: nil].
  ^ kind notNil
    ifTrue: [PBStatements repr: kind]
    ifFalse: ['a ' , (PBRegistryRoots _pyTypeName: aValue) , ' (no value kind of the model)'].

"=== the rules a statement change makes stricter (phase 5, Task 13; migrations.py :2201 _read_shape, :2226
 rules_reaudited) ==="

"What the expression aTree of a rule of the composed anEntity evaluates through (_read_shape): for each name it reads,
 directly or through a computed attribute, the expression of the computed attribute that name resolves to (by its
 current name or an alias), 'stored' for any other element, or #absent. Two compositions in which a rule has the same
 shape evaluate it the same way on any record."
PBMigrations class >> readShape: anEntity tree: aTree
  | shape pending elements |
  shape := Dictionary new.
  pending := (PBExpressionText dependencies: aTree) asOrderedCollection.
  elements := ((anEntity at: 'attributes' ifAbsent: [#()]) asArray) , ((anEntity at: 'roles' ifAbsent: [#()]) asArray).
  [pending isEmpty] whileFalse: [| name element |
    name := pending removeLast.
    (shape includesKey: name) ifFalse: [
      element := elements detect: [:e | (e at: 'name') = name or: [(e at: 'aliases' ifAbsent: [#()]) includes: name]]
        ifNone: [nil].
      element isNil
        ifTrue: [shape at: name put: #absent]
        ifFalse: [
          ((element at: 'kind' ifAbsent: [nil]) = 'computed' and: [element includesKey: 'expression'])
            ifTrue: [| ast |
              ast := (element at: 'expression') at: 'ast'.
              shape at: name put: (PBStatements plain: ast).
              pending addAll: (PBExpressionText dependencies: ast)]
            ifFalse: [shape at: name put: 'stored']]]].
  ^ shape.

"Whether two read shapes are equal (Python's dict ==: the same names, the same expression or marker under each)."
PBMigrations class >> _sameShape: aShape as: anotherShape
  aShape size = anotherShape size ifFalse: [^ false].
  ^ aShape keys allSatisfy: [:name |
    (anotherShape includesKey: name) and: [PBStatements _pyEqual: (aShape at: name) to: (anotherShape at: name)]].

"{ type name. constraint. newly } of each rule the composition anAfter holds structural (enforced and enforceable),
 declared on the type itself, that is stricter over stored data than in aBefore: absent from it, not structural in it,
 or evaluating differently on the type or one of its subtypes (readShape:tree:). Retired types are skipped
 (rules_reaudited)."
PBMigrations class >> rulesReaudited: aBefore after: anAfter
  | out structural |
  out := OrderedCollection new.
  structural := [:entity :constraint |
    (PBComposition effectiveLevel: constraint) = 'structural'
      and: [(PBComposition unenforcedReason: entity of: constraint) isNil]].
  (_PBNames sorted: (anAfter at: 'entities') keys asArray) do: [:typeName | | entity old |
    entity := (anAfter at: 'entities') at: typeName.
    (self isRetired: entity) ifFalse: [
      old := (aBefore at: 'entities') at: typeName ifAbsent: [nil].
      (entity at: 'constraints' ifAbsent: [#()]) do: [:constraint |
        ((constraint includesKey: 'inherited_from') not and: [structural value: entity value: constraint]) ifTrue: [
          | previous |
          previous := old isNil ifTrue: [nil] ifFalse: [
            (old at: 'constraints' ifAbsent: [#()]) detect: [:c | (c at: 'name') = (constraint at: 'name')] ifNone: [nil]].
          (previous isNil or: [(structural value: old value: previous) not])
            ifTrue: [out add: { typeName. constraint. true }]
            ifFalse: [| tree kinds |
              tree := (constraint at: 'expression') at: 'ast'.
              kinds := Set new.
              kinds addAll: (PBComposition subtypesOf: typeName in: anAfter); add: typeName.
              ((_PBNames sorted: kinds asArray) anySatisfy: [:kind |
                  ((aBefore at: 'entities') includesKey: kind) and: [
                    (self _sameShape: (self readShape: ((anAfter at: 'entities') at: kind) tree: tree)
                      as: (self readShape: ((aBefore at: 'entities') at: kind) tree: tree)) not]])
                ifTrue: [out add: { typeName. constraint. false }]]]]]].
  ^ out asArray.

"=== declaring a migration (phase 5, Task 15; migrations.py :538 _tree_names, :563 names_read, :587 filed_names,
 :607 check_free_name, :1185 _element, :1202 _item, :1209 _CHANGE_KEYS, :1217 _expected_to, :1262 _on_atoms, :1268
 _change_of, :1303 _check_conversion, :1325 _atom_conversion, :1337 declared, :1380 _check_built, :1389
 check_declarable, :1478 _check_relax, :1498 _check_tighten, :1570 _check_attribute_to_role, :1595
 _check_promote_note, :1608 _check_relation_to_relationship) ==="

"The operations whose subject may be a constraint (_ON_CONSTRAINTS)."
PBMigrations class >> onConstraintOps
  ^ #('relax' 'tighten').

"The levels of an operational rule a relax of an enforced constraint names (_LEVELS)."
PBMigrations class >> relaxLevels
  ^ #('described' 'warned' 'audited').

"The cardinalities a relax may widen to, from each (_WIDER)."
PBMigrations class >> widerOf: aCardinality
  aCardinality = 'one' ifTrue: [^ #('0..1')].
  aCardinality = '1..*' ifTrue: [^ #('many')].
  ^ #().

"The expression operators a conversion may not use: they read beyond the stored record (_BEYOND_THE_RECORD)."
PBMigrations class >> beyondTheRecord
  ^ #('via' 'root' 'cell' 'self') , PBExpressionText aggregateOperators asArray.

"The pseudo-operator of a relation_to_relationship conversion (ATOM)."
PBMigrations class >> atomOperator
  ^ 'atom'.

"The change keys each operation states, as sorted Arrays (_CHANGE_KEYS), in rc6's order."
PBMigrations class >> changeKeysOf: anOp
  anOp = 'rename' ifTrue: [^ #(#('name'))].
  anOp = 'change_type' ifTrue: [^ #(#('value_type'))].
  anOp = 'retire' ifTrue: [^ #(#())].
  anOp = 'relax' ifTrue: [^ #(#('required') #('cardinality') #('enforced' 'level'))].
  anOp = 'tighten' ifTrue: [
    ^ #(#('enforced') #('required') #('abstract') #('complete') #('cardinality') #('key_enforced') #('value_type_enforced'))].
  anOp = 'attribute_to_role' ifTrue: [^ #(#('name' 'target'))].
  anOp = 'relation_to_relationship' ifTrue: [^ #(#('member' 'relationship' 'role'))].
  ^ #(#()).

"Whether aName is an identifier that does not start with '_' (Python str.isidentifier and not startswith('_'))."
PBMigrations class >> _isFreeIdentifier: aName
  ^ (PBStatements _isText: aName) and: [aName notEmpty and: [aName first ~= $_
    and: [PBExpressionText _isIdentifier: (aName asArray collect: [:ch | ch asInteger]) from: 1 to: aName size]]].

"_tree_names: add to aSet every attribute or role name the expression aTree reads, on any element."
PBMigrations class >> _treeNames: aTree into: aSet
  | stack |
  stack := OrderedCollection with: aTree.
  [stack isEmpty] whileFalse: [| node op |
    node := stack removeLast.
    ((PBStatements _isSequence: node) and: [node asArray notEmpty and: [PBStatements _isText: node asArray first]])
      ifTrue: [
        node := node asArray.
        op := node first.
        (#('const' 'root' 'cell' 'self') includes: op) ifFalse: [
          op = 'attr'
            ifTrue: [node allButFirst do: [:step | (PBStatements _isText: step) ifTrue: [aSet add: step]]]
            ifFalse: [
              op = 'via'
                ifTrue: [
                  stack addLast: (node at: 2).
                  (node copyFrom: 3 to: node size) do: [:step | (PBStatements _isText: step) ifTrue: [aSet add: step]]]
                ifFalse: [
                  ((PBExpressionText aggregateOperators includes: op) and: [node size > 1])
                    ifTrue: [
                      (PBStatements _isText: (node at: 2)) ifTrue: [aSet add: (node at: 2)] ifFalse: [stack addLast: (node at: 2)].
                      stack addAll: (node copyFrom: 3 to: node size)]
                    ifFalse: [stack addAll: node allButFirst]]]]]].
  ^ aSet.

"names_read: { element names. type names } the catalog's own declarations read, on any type (an over approximation,
 by name): every expression (computed attributes, aggregates, rules, an intent's requires), the entities' keys, the
 ends' index_by paths and inverse names; the role targets and the supertypes."
PBMigrations class >> namesRead: aModel
  | names types |
  names := Set new.
  types := Set new.
  (aModel at: 'entities') do: [:entity |
    names addAll: (self _list: entity at: 'key').
    types addAll: (self _list: entity at: 'supertypes').
    #('attributes' 'roles' 'intents' 'constraints') do: [:field |
      (self _list: entity at: field) do: [:element |
        #('expression' 'requires') do: [:key |
          (element includesKey: key) ifTrue: [self _treeNames: ((element at: key) at: 'ast') into: names]].
        (element includesKey: 'target') ifTrue: [
          types add: (element at: 'target').
          (PBStatements _truthy: (element at: 'inverse' ifAbsent: [nil])) ifTrue: [names add: (element at: 'inverse')].
          (self _list: element at: 'index_by') do: [:path | names addAll: (PBDeclarationChecks split: path on: $.)]]]]].
  ^ { names. types }.

"filed_names: the attribute names a persisted index files records by, on any type: the one-step index_by paths, and
 with withKeys also the attribute of a two-step maintained key."
PBMigrations class >> filedNames: aModel keys: withKeys
  | out |
  out := Set new.
  (aModel at: 'entities') do: [:entity |
    (self _list: entity at: 'roles') do: [:element |
      (self _list: element at: 'index_by') do: [:path | | steps |
        steps := PBDeclarationChecks split: path on: $..
        (steps size = 1 or: [withKeys]) ifTrue: [out add: steps last]]]].
  ^ out.

"check_free_name: refuse aName as a new element name of aTypeName: a name an element of the type, of a supertype or
 of a subtype keeps as an alias or holds retired is perennial (E3), and a name an element holds is taken. The note
 writer (PBEntityWriter checkNoteName:type:model:) and declared:op:subject:to:conversion: use it."
PBMigrations class >> checkFreeName: aModel type: aTypeName name: aName
  | entities related |
  entities := aModel at: 'entities'.
  related := self _related: aTypeName model: aModel.
  related do: [:owner |
    #('attributes' 'roles' 'intents' 'constraints') do: [:field |
      (self _list: (entities at: owner) at: field) do: [:element |
        ((self _list: element at: 'aliases') includes: aName) ifTrue: [
          ^ self _invalid: 'the name ' , (PBStatements repr: aName) , ' is perennial: ' , owner , '.'
            , (element at: 'name') , ' keeps it as an alias (renamed); a name in the model is never reused'].
        ((element at: 'name') = aName and: [self isRetired: element]) ifTrue: [
          ^ self _invalid: 'the name ' , (PBStatements repr: aName) , ' is perennial: ' , owner , '.' , aName
            , ' is retired; a name in the model is never reused']]]].
  related do: [:owner |
    (#('attributes' 'roles' 'intents' 'constraints') anySatisfy: [:field |
        (self _list: (entities at: owner) at: field) anySatisfy: [:element | (element at: 'name') = aName]])
      ifTrue: [^ self _invalid: 'the name ' , (PBStatements repr: aName) , ' is taken by ' , owner , '.' , aName]].
  ^ self.

"_element: { type name. collection. element } of the subject Type.name by its current name (an attribute or a role,
 and with withConstraints a constraint); { type name. nil. entity } for a type; nil when the model has no such
 element."
PBMigrations class >> elementOf: aSubject in: anEntities constraints: withConstraints
  | dot typeName name entity |
  (PBStatements _isText: aSubject) ifFalse: [^ nil].
  (anEntities includesKey: aSubject) ifTrue: [^ { aSubject. nil. anEntities at: aSubject }].
  dot := self _last: $. in: aSubject.
  dot = 0 ifTrue: [^ nil].
  typeName := aSubject copyFrom: 1 to: dot - 1.
  name := aSubject copyFrom: dot + 1 to: aSubject size.
  entity := anEntities at: typeName ifAbsent: [^ nil].
  (withConstraints ifTrue: [#('attributes' 'roles' 'constraints')] ifFalse: [#('attributes' 'roles')]) do: [:field |
    (self _list: entity at: field) do: [:element |
      (element at: 'name') = name ifTrue: [^ { typeName. field. element }]]].
  ^ nil.

"_item: the catalog item a migration states for the composed anElement: the element without provenance and
 inherited_from, a copy."
PBMigrations class >> _item: anElement
  | out |
  out := PBItemMap new.
  (PBStatements _keysOf: anElement) do: [:k |
    (#('provenance' 'inherited_from') includes: k) ifFalse: [out at: k put: (PBStatements plain: (anElement at: k))]].
  ^ out.

"A copy of anItem (a PBItemMap) with the pairs of anArrayOfAssociations put over it, in order."
PBMigrations class >> _copy: anItem with: anArrayOfAssociations
  | out |
  out := PBItemMap new.
  (PBStatements _keysOf: anItem) do: [:k | out at: k put: (anItem at: k)].
  anArrayOfAssociations do: [:a | out at: a key put: a value].
  ^ out.

"_next_key: the fresh storage key a change_type of anElement moves it to: name~k, k one more than the k of its current
 key when that key is name~k, else 1."
PBMigrations class >> nextKey: anElement
  | name current prefix suffix |
  name := anElement at: 'name'.
  current := anElement at: 'storage' ifAbsent: [''].
  prefix := name , self keySeparator.
  suffix := (current beginsWith: prefix) ifTrue: [current copyFrom: prefix size + 1 to: current size] ifFalse: [''].
  ^ prefix , ((suffix notEmpty and: [suffix allSatisfy: [:ch | ch isDigit]])
    ifTrue: [(suffix asNumber + 1) printString] ifFalse: ['1']).

"_expected_to: the element after anOp with the change aTo over aBefore, with its storage key."
PBMigrations class >> expectedTo: aModel op: anOp before: aBefore to: aTo onAtoms: onAtoms
  | after |
  (anOp = 'tighten' and: [aTo notNil and: [(PBStatements _keysOf: aTo) anySatisfy: [:k |
      #('abstract' 'complete' 'cardinality' 'key_enforced' 'value_type_enforced') includes: k]]]) ifTrue: [
    ^ self _copy: aBefore with: ((PBStatements _keysOf: aTo) asArray collect: [:k | k -> (aTo at: k)])].
  (aBefore includesKey: 'name') ifFalse: [^ self _copy: aBefore with: { 'retired' -> true }].
  anOp = 'promote_note' ifTrue: [^ self _copy: aBefore with: #()].
  anOp = 'rename' ifTrue: [
    after := self _copy: aBefore with: { 'name' -> (aTo at: 'name').
      'aliases' -> ((self _list: aBefore at: 'aliases') , { aBefore at: 'name' }) }.
    (((aBefore includesKey: 'storage') or: [aBefore includesKey: 'target']) not
        and: [(self filedNames: aModel keys: false) includes: (aBefore at: 'name')]) ifTrue: [
      after at: 'storage' put: (aBefore at: 'name')].
    ^ after].
  anOp = 'change_type' ifTrue: [
    ^ self _copy: aBefore with: { 'value_type' -> (aTo at: 'value_type'). 'storage' -> (self nextKey: aBefore) }].
  anOp = 'relax' ifTrue: [
    after := self _copy: aBefore with: #().
    (aTo includesKey: 'required')
      ifTrue: [after removeKey: 'required' ifAbsent: [nil]]
      ifFalse: [(PBStatements _keysOf: aTo) do: [:k | after at: k put: (aTo at: k)]].
    ^ after].
  anOp = 'tighten' ifTrue: [
    (aTo includesKey: 'required') ifTrue: [^ self _copy: aBefore with: { 'required' -> true }].
    after := PBItemMap new.
    (PBStatements _keysOf: aBefore) do: [:k | (#('enforced' 'level') includes: k) ifFalse: [after at: k put: (aBefore at: k)]].
    onAtoms ifTrue: [after at: 'atoms_enforced' put: true].
    ^ after].
  anOp = 'attribute_to_role' ifTrue: [
    after := PBItemMap new.
    after at: 'name' put: (aTo at: 'name'); at: 'target' put: (aTo at: 'target'); at: 'cardinality' put: '0..1';
      at: 'inverse_cardinality' put: 'many'.
    ^ after].
  anOp = 'relation_to_relationship' ifTrue: [
    ^ self _copy: aBefore with: { 'target' -> (aTo at: 'relationship'). 'inverse' -> (aTo at: 'role').
      'inverse_cardinality' -> 'one' }].
  ^ self _copy: aBefore with: { 'retired' -> true. 'storage' -> ((aBefore at: 'name') , self keySeparator , 'retired') }.

"_on_atoms: whether aFound ({ type name. collection. element }) is a rule of a relationship."
PBMigrations class >> _onAtoms: aModel found: aFound
  ^ (aFound at: 2) = 'constraints' and: [((aModel at: 'entities') at: aFound first) includesKey: 'roles'].

PBMigrations class >> _true: aValue
  ^ aValue == true.

"_change_of: the change (aTo as declared:... takes it) the Migration item anItem states, read back from its from, to
 and conversion; nil when they state none of the operation's."
PBMigrations class >> changeOf: anOp item: anItem
  | before after out tree member |
  before := anItem at: 'from' ifAbsent: [nil].
  after := anItem at: 'to' ifAbsent: [nil].
  ((PBStatements _isMap: before) and: [PBStatements _isMap: after]) ifFalse: [^ nil].
  out := PBItemMap new.
  anOp = 'rename' ifTrue: [^ out at: 'name' put: (after at: 'name' ifAbsent: [nil]); yourself].
  anOp = 'change_type' ifTrue: [^ out at: 'value_type' put: (after at: 'value_type' ifAbsent: [nil]); yourself].
  (#('retire' 'promote_note') includes: anOp) ifTrue: [^ nil].
  anOp = 'relax' ifTrue: [
    ((PBStatements _truthy: (before at: 'required' ifAbsent: [nil])) and: [(after includesKey: 'required') not])
      ifTrue: [^ out at: 'required' put: false; yourself].
    (PBStatements _pyEqual: (after at: 'cardinality' ifAbsent: [nil]) to: (before at: 'cardinality' ifAbsent: [nil]))
      ifFalse: [^ out at: 'cardinality' put: (after at: 'cardinality' ifAbsent: [nil]); yourself].
    ^ out at: 'enforced' put: (after at: 'enforced' ifAbsent: [nil]); at: 'level' put: (after at: 'level' ifAbsent: [nil]);
      yourself].
  anOp = 'tighten' ifTrue: [
    #('abstract' 'complete' 'key_enforced' 'value_type_enforced') do: [:k |
      ((self _true: (after at: k ifAbsent: [nil])) and: [(PBStatements _truthy: (before at: k ifAbsent: [nil])) not])
        ifTrue: [^ out at: k put: true; yourself]].
    ((after includesKey: 'target') and: [(PBStatements _pyEqual: (after at: 'cardinality' ifAbsent: [nil])
        to: (before at: 'cardinality' ifAbsent: [nil])) not]) ifTrue: [
      ^ out at: 'cardinality' put: (after at: 'cardinality' ifAbsent: [nil]); yourself].
    ((PBStatements _truthy: (after at: 'required' ifAbsent: [nil]))
        and: [(PBStatements _truthy: (before at: 'required' ifAbsent: [nil])) not]) ifTrue: [
      ^ out at: 'required' put: true; yourself].
    ^ out at: 'enforced' put: (after at: 'enforced' ifAbsent: [true]); yourself].
  anOp = 'attribute_to_role' ifTrue: [
    ^ out at: 'name' put: (after at: 'name' ifAbsent: [nil]); at: 'target' put: (after at: 'target' ifAbsent: [nil]); yourself].
  tree := ((anItem at: 'conversion' ifAbsent: [nil]) ifNil: [PBItemMap new]) at: 'ast' ifAbsent: [nil].
  member := nil.
  tree isNil ifFalse: [
    tree asArray allButFirst do: [:part |
      (member isNil and: [(PBStatements _isSequence: part) and: [part asArray size = 2
          and: [(PBStatements _isSequence: part asArray last) and: [part asArray last asArray = #('self')]]]])
        ifTrue: [member := part asArray first]]].
  ^ out at: 'relationship' put: (after at: 'target' ifAbsent: [nil]); at: 'role' put: (after at: 'inverse' ifAbsent: [nil]);
    at: 'member' put: member; yourself.

"_check_conversion: aConversion is an expression item {ast: tree} that reads the attribute aName it converts and
 constants only."
PBMigrations class >> checkConversion: aConversion name: aName
  | tree stack |
  ((PBStatements _isMap: aConversion) and: [(PBStatements _keysOf: aConversion) asArray = #('ast')]) ifFalse: [
    ^ self _invalid: 'a conversion is an expression, not ' , (PBStatements repr: aConversion)].
  tree := aConversion at: 'ast'.
  [PBExpressionText check: tree]
    on: PBValidationError, PBNotSupportedError do: [:e |
      ^ self _invalid: 'the conversion is not an expression of the model''s language: ' , e messageText].
  stack := OrderedCollection with: tree.
  [stack isEmpty] whileFalse: [| node |
    node := stack removeLast.
    ((PBStatements _isSequence: node) and: [node asArray notEmpty and: [(PBStatements _isText: node asArray first)
        and: [node asArray first ~= 'const']]]) ifTrue: [
      node := node asArray.
      ((self beyondTheRecord includes: node first) or: [node first = 'attr' and: [(PBStatements _pyEqual: node to: { 'attr'. aName }) not]])
        ifTrue: [
          ^ self _invalid: 'a conversion reads the attribute it converts (' , (PBStatements repr: aName)
            , ') and constants only, not ' , (PBStatements repr: node first) , ' '
            , (PBStatements repr: (node copyFrom: 2 to: (2 min: node size)))
            , ': its result depends on the stored value alone'].
      stack addAll: node allButFirst]].
  ^ self.

"_atom_conversion: the conversion item of a relation_to_relationship stating aFields (field name -> expression tree)
 and the member role aMember: {ast: ['atom', [member, ['self']], [field, tree], ...]}, fields in name order."
PBMigrations class >> atomConversion: aFields member: aMember
  | parts |
  ((PBStatements _isMap: aFields) and: [(PBStatements _keysOf: aFields) allSatisfy: [:k | PBStatements _isText: k]])
    ifFalse: [
      ^ self _invalid: 'the conversion of a relation_to_relationship is a map from a field of the relationship to an '
        , 'expression, not ' , (PBStatements repr: aFields)].
  parts := OrderedCollection with: { aMember. #('self') }.
  (_PBNames sorted: (PBStatements _keysOf: aFields) asArray) do: [:name |
    parts add: { name. PBStatements plain: (aFields at: name) }].
  ^ PBItemMap new at: 'ast' put: { self atomOperator } , parts asArray; yourself.

"_check_built."
PBMigrations class >> _checkBuilt: anOp
  anOp = 'reclassify' ifTrue: [
    ^ PBNotSupportedError signal: 'A reclassification changes the type of one entity, a data write: '
      , 'SemanticSession.reclassify(handle, type_name)'].
  (self builtOps includes: anOp) ifFalse: [
    ^ PBNotSupportedError signal: 'A ' , (PBStatements repr: anOp) , ' migration is designed and built by a later phase; '
      , 'this revision declares ' , (PBStatements repr: self builtOps)].
  ^ self.

"The text rc6 gives for the change keys of anOp: ' or '.join(str(sorted(k)) for k in _CHANGE_KEYS[op])."
PBMigrations class >> _changeKeysText: anOp
  ^ ' or ' join: ((self changeKeysOf: anOp) collect: [:keys | PBStatements repr: keys]).

"declared: the value of a migration statement that declares anOp on aSubject in the composed catalog aModel: the item
 of a Migration record {op, from, to, conversion?, state: declared}. aTo states the change (nil: none), aConversion
 an expression tree or its text (for a relation_to_relationship a map from each field of the relationship to a
 constant expression). Checked (checkDeclarable:subject:item:)."
PBMigrations class >> declared: aModel op: anOp subject: aSubject to: aTo conversion: aConversion
  | found typeName collection element before item keys conversion |
  (PBCatalogModel migrationOps includes: anOp) ifFalse: [
    ^ self _invalid: 'op is ' , (PBStatements repr: anOp) , ', not one of ' , (PBStatements repr: PBCatalogModel migrationOps)].
  self _checkBuilt: anOp.
  found := self elementOf: aSubject in: (aModel at: 'entities') constraints: (self onConstraintOps includes: anOp).
  found isNil ifTrue: [
    ^ self _invalid: 'the subject ' , (PBStatements repr: aSubject) , ' is not a type or an attribute or a role of the '
      , 'model, by its current name'].
  typeName := found first. collection := found at: 2. element := found last.
  before := collection isNil
    ifTrue: [PBItemMap new at: 'type_name' put: typeName; yourself]
    ifFalse: [self _item: element].
  keys := self changeKeysOf: anOp.
  ((aTo isNil and: [keys ~= #(#())]) or: [aTo notNil and: [(PBStatements _isMap: aTo) not
      or: [(keys includes: (_PBNames sorted: (PBStatements _keysOf: aTo) asArray)) not]]]) ifTrue: [
    ^ self _invalid: 'a ' , (PBStatements repr: anOp) , ' migration states ' , (self _changeKeysText: anOp)
      , ' in ''to'', not ' , (PBStatements repr: aTo)].
  (anOp = 'tighten' and: [(PBStatements _keysOf: aTo) anySatisfy: [:k | k ~= 'cardinality' and: [(aTo at: k) ~~ true]]])
    ifTrue: [
      ^ self _invalid: 'a tighten states a tighter element: ''enforced'', ''required'', ''abstract'', ''complete'', '
        , '''key_enforced'' or ''value_type_enforced'' true, or a narrower ''cardinality'', not ' , (PBStatements repr: aTo)].
  (anOp = 'tighten' and: [(PBStatements _keysOf: aTo) asArray = #('value_type_enforced')
      and: [PBComposition valueTypeEnforced: aModel element: element]]) ifTrue: [
    ^ self _invalid: 'a tighten states a tighter element: ' , (PBStatements repr: aSubject)
      , ' has its value type enforced already'].
  item := PBItemMap new.
  item at: 'op' put: anOp; at: 'from' put: before;
    at: 'to' put: (self expectedTo: aModel op: anOp before: before to: aTo onAtoms: (self _onAtoms: aModel found: found));
    at: 'state' put: 'declared'.
  anOp = 'relation_to_relationship'
    ifTrue: [item at: 'conversion' put: (self atomConversion: (aConversion ifNil: [PBItemMap new]) member: (aTo at: 'member'))]
    ifFalse: [aConversion isNil ifFalse: [
      conversion := (PBStatements _isText: aConversion) ifTrue: [PBExpressionText parse: aConversion] ifFalse: [aConversion].
      item at: 'conversion' put: (PBItemMap new at: 'ast' put: (PBStatements plain: conversion); yourself)]].
  self checkDeclarable: aModel subject: aSubject item: item.
  ^ item.

"check_declarable: check the migration anItem (a Migration item in state declared) about aSubject against the
 composed catalog aModel: what a migration may change, and that from is the element as the model holds it now and to
 the change op makes. PBValidationError names the first problem; an operation a later phase builds is
 PBNotSupportedError."
PBMigrations class >> checkDeclarable: aModel subject: aSubject item: anItem
  | op entities found typeName collection element before name change read stored new valueType expected |
  op := anItem at: 'op'.
  self _checkBuilt: op.
  entities := aModel at: 'entities'.
  found := self elementOf: aSubject in: entities constraints: (self onConstraintOps includes: op).
  found isNil ifTrue: [
    ^ self _invalid: 'the subject ' , (PBStatements repr: aSubject) , ' is not a type or an attribute or a role of the '
      , 'model, by its current name (an alias or a retired name names no element a migration can change)'].
  typeName := found first. collection := found at: 2. element := found last.
  ((self isRetired: element) or: [self isRetired: (entities at: typeName)]) ifTrue: [
    ^ self _invalid: (PBStatements repr: aSubject) , ' is retired'].
  (collection notNil and: [element includesKey: 'inherited_from']) ifTrue: [
    ^ self _invalid: (PBStatements repr: aSubject) , ' is inherited from ' , (PBStatements repr: (element at: 'inherited_from'))
      , '; a migration names the element where it is declared'].
  before := collection isNil
    ifTrue: [PBItemMap new at: 'type_name' put: typeName; yourself]
    ifFalse: [self _item: element].
  (PBStatements _pyEqual: (anItem at: 'from' ifAbsent: [nil]) to: before) ifFalse: [
    ^ self _invalid: 'its ''from'' is not ' , (PBStatements repr: aSubject) , ' as the model holds it now; the element '
      , 'changed since the migration was declared, so it is declared again'].
  name := collection isNil ifTrue: [typeName] ifFalse: [element at: 'name'].
  (collection isNil and: [(#('retire' 'tighten') includes: op) not]) ifTrue: [
    ^ self _invalid: 'a ' , (PBStatements repr: op) , ' migration changes an attribute, a role or a constraint, not the '
      , 'type ' , (PBStatements repr: aSubject)].
  change := self changeOf: op item: anItem.
  (#('retire' 'attribute_to_role' 'relation_to_relationship') includes: op) ifTrue: [
    read := self namesRead: aModel.
    ((collection isNil and: [read last includes: name]) or: [collection notNil and: [read first includes: name]]) ifTrue: [
      ^ self _invalid: (PBStatements repr: aSubject) , ' is read by the catalog''s own declarations (an expression, a key, '
        , 'an index path, an inverse, a role target or a supertype names ' , (PBStatements repr: name) , '): after the '
        , (PBStatements repr: op) , ' the name holds no value of its kind, so they would read nothing']].
  (op = 'change_type' and: [collection = 'attributes' and: [((self _list: (entities at: typeName) at: 'key') includes: name)
      and: [(entities at: typeName) includesKey: 'roles']]]) ifTrue: [
    ^ self _invalid: (PBStatements repr: aSubject) , ' is a part of the key of the relationship ' , (PBStatements repr: typeName)
      , ': a conversion may give two atoms of one owner one value, and the key would no longer be unique'].
  (op = 'change_type' and: [(self filedNames: aModel keys: true) includes: name]) ifTrue: [
    ^ self _invalid: (PBStatements repr: aSubject) , ' files records in a persisted index (an index path or a maintained '
      , 'key reads it): its stored entries hold values of the old kind, and re-filing them is not built by this revision'].
  (#('rename' 'change_type') includes: op) ifTrue: [
    stored := collection = 'attributes'
      ifTrue: [(element at: 'kind' ifAbsent: ['field']) = 'field']
      ifFalse: [(element includesKey: 'target') and: [(PBStatements _truthy: (element at: 'participant' ifAbsent: [nil])) not]].
    (op = 'change_type' and: [element includesKey: 'target']) ifTrue: [stored := false].
    (collection = 'constraints' or: [stored not]) ifTrue: [
      ^ self _invalid: 'a ' , (PBStatements repr: op) , ' migration changes '
        , (op = 'change_type' ifTrue: ['a stored field'] ifFalse: ['a stored field or a role that is not a participant'])
        , '; ' , (PBStatements repr: aSubject) , ' is not one']].
  op = 'rename' ifTrue: [
    new := change at: 'name'.
    (self _isFreeIdentifier: new) ifFalse: [
      ^ self _invalid: 'a rename names the new name, an identifier, not ' , (PBStatements repr: new)].
    self checkFreeName: aModel type: typeName name: new].
  op = 'change_type' ifTrue: [
    valueType := change at: 'value_type'.
    ((PBCatalogModel valueKinds includes: valueType) not
        or: [PBStatements _pyEqual: valueType to: (element at: 'value_type' ifAbsent: [nil])]) ifTrue: [
      ^ self _invalid: 'a change of type names another value kind, one of ' , (PBStatements repr: PBCatalogModel valueKinds)
        , ', not ' , (PBStatements repr: valueType)].
    ((element includesKey: 'default') or: [PBStatements _truthy: (element at: 'values' ifAbsent: [nil])]) ifTrue: [
      ^ self _invalid: (PBStatements repr: aSubject) , ' declares a default or an enumeration of the old kind; a change of '
        , 'type takes a field without them'].
    (anItem includesKey: 'conversion') ifFalse: [
      ^ self _invalid: 'a change of type states its conversion: how an old value becomes a new one']].
  op = 'retire' ifTrue: [
    collection = 'constraints' ifTrue: [
      ^ self _invalid: 'a retirement takes an attribute, a role or a type, not the constraint ' , (PBStatements repr: aSubject)].
    (anItem includesKey: 'conversion') ifTrue: [^ self _invalid: 'a retirement converts nothing; it states no conversion']].
  (#('relax' 'tighten') includes: op) ifTrue: [
    op = 'relax'
      ifTrue: [self _checkRelax: aSubject collection: collection element: element change: change]
      ifFalse: [self _checkTighten: aSubject collection: collection element: element change: change
        entity: (entities at: typeName) model: aModel].
    (anItem includesKey: 'conversion') ifTrue: [
      ^ self _invalid: 'a ' , op , ' converts nothing; it states no conversion']].
  op = 'attribute_to_role' ifTrue: [
    self _checkAttributeToRole: aModel subject: aSubject type: typeName collection: collection element: element
      change: change item: anItem].
  op = 'promote_note' ifTrue: [self _checkPromoteNote: aModel subject: aSubject collection: collection element: element].
  op = 'relation_to_relationship' ifTrue: [
    self _checkRelationToRelationship: aModel subject: aSubject type: typeName collection: collection element: element
      change: change item: anItem].
  expected := self expectedTo: aModel op: op before: before to: change onAtoms: (self _onAtoms: aModel found: found).
  (PBStatements _pyEqual: (anItem at: 'to' ifAbsent: [nil]) to: expected) ifFalse: [
    ^ self _invalid: 'its ''to'' is not ' , (PBStatements repr: aSubject) , ' after the ' , (PBStatements repr: op)].
  ((anItem includesKey: 'conversion') and: [#('change_type' 'attribute_to_role' 'promote_note') includes: op]) ifTrue: [
    self checkConversion: (anItem at: 'conversion') name: (element at: 'name')].
  (anItem at: 'state' ifAbsent: [nil]) = 'declared' ifFalse: [
    ^ self _invalid: 'a migration is declared in the state ''declared'', not ' , (PBStatements repr: (anItem at: 'state' ifAbsent: [nil]))].
  ^ self.

"_check_relax: a relax only loosens."
PBMigrations class >> _checkRelax: aSubject collection: aCollection element: anElement change: aChange
  | looser |
  looser := 'a relax states a looser element'.
  (aChange includesKey: 'required') ifTrue: [
    ((aChange at: 'required') ~~ false or: [(PBStatements _truthy: (anElement at: 'required' ifAbsent: [nil])) not
        or: [aCollection = 'constraints']]) ifTrue: [
      ^ self _invalid: looser , ': ''required'' false of a required attribute or role; ' , (PBStatements repr: aSubject)
        , ' is not required, or ' , (PBStatements repr: (aChange at: 'required')) , ' is not false'].
    ^ self].
  (aChange includesKey: 'cardinality') ifTrue: [
    (((anElement includesKey: 'target') not) or: [((self widerOf: (anElement at: 'cardinality' ifAbsent: [nil]))
        includes: (aChange at: 'cardinality')) not]) ifTrue: [
      ^ self _invalid: looser , ': a wider cardinality of an end with the same storage (one -> 0..1, 1..* -> many), not '
        , (PBStatements repr: (anElement at: 'cardinality' ifAbsent: [nil])) , ' -> ' , (PBStatements repr: (aChange at: 'cardinality'))].
    ^ self].
  (aCollection ~= 'constraints' or: [(anElement at: 'enforced' ifAbsent: [true]) == false]) ifTrue: [
    ^ self _invalid: looser , ': ''enforced'' false of an enforced constraint; ' , (PBStatements repr: aSubject) , ' is not one'].
  ((aChange at: 'enforced' ifAbsent: [nil]) ~~ false or: [(self relaxLevels includes: (aChange at: 'level' ifAbsent: [nil])) not])
    ifTrue: [
      ^ self _invalid: looser , ': ''enforced'' false with a level, one of ' , (PBStatements repr: self relaxLevels)
        , ', not ' , (PBStatements repr: aChange)].
  ^ self.

"enumeration_fields: { type name. field } of every current field that declares (not inherits) the enumeration aName,
 in code-point order of the type name."
PBMigrations class >> enumerationFields: aModel name: aName
  | out |
  out := OrderedCollection new.
  (_PBNames sorted: (aModel at: 'entities') keys asArray) do: [:typeName | | entity |
    entity := (aModel at: 'entities') at: typeName.
    (self isRetired: entity) ifFalse: [
      (self _list: entity at: 'attributes') do: [:element |
        ((element at: 'enumeration' ifAbsent: [nil]) = aName and: [(element includesKey: 'inherited_from') not
            and: [(self isRetired: element) not]]) ifTrue: [out add: { typeName. element }]]]].
  ^ out asArray.

"_check_tighten: a tighten only tightens, and only what the engine can then enforce."
PBMigrations class >> _checkTighten: aSubject collection: aCollection element: anElement change: aChange entity: anEntity model: aModel
  | tighter key keys before after narrower name found reason marked |
  tighter := 'a tighten states a tighter element'.
  keys := (PBStatements _keysOf: aChange) asArray.
  aCollection isNil ifTrue: [
    key := keys size = 1 ifTrue: [keys first] ifFalse: [nil].
    key = 'key_enforced' ifTrue: [
      ((aChange at: key) ~~ true or: [(anElement includesKey: 'roles') not
          or: [(PBStatements _truthy: (anElement at: 'key' ifAbsent: [nil])) not
          or: [PBStatements _truthy: (anElement at: key ifAbsent: [nil])]]]) ifTrue: [
        ^ self _invalid: tighter , ': ''key_enforced'' true of a relationship whose key is not enforced; '
          , (PBStatements repr: aSubject) , ' has no key, or its key is enforced already'].
      ^ self checkKeyStorage: aModel relationship: aSubject key: (anElement at: 'key') asArray what: 'A promotion enforces on'].
    (((#('abstract' 'complete') includes: key) not) or: [(aChange at: key) ~~ true
        or: [PBStatements _truthy: (anElement at: key ifAbsent: [nil])]]) ifTrue: [
      ^ self _invalid: tighter , ': ''abstract'' or ''complete'' true of a type that is not; ' , (PBStatements repr: aSubject)
        , ' is, or ' , (PBStatements repr: aChange) , ' is not that'].
    ^ self].
  (aChange includesKey: 'value_type_enforced') ifTrue: [
    ((keys = #('value_type_enforced') and: [(aChange at: 'value_type_enforced') == true]) not
        or: [aCollection ~= 'attributes' or: [(PBComposition _isTypedField: anElement) not]]) ifTrue: [
      ^ self _invalid: tighter , ': ''value_type_enforced'' true of a stored field with a value type; '
        , (PBStatements repr: aSubject) , ' is not one, or ' , (PBStatements repr: aChange) , ' is not that'].
    (PBComposition valueTypeEnforced: aModel element: anElement) ifTrue: [
      ^ self _invalid: tighter , ': ' , (PBStatements repr: aSubject) , ' has its value type enforced already'].
    ^ self].
  (aChange includesKey: 'cardinality') ifTrue: [
    before := (anElement includesKey: 'target')
      ifTrue: [PBDeclarationChecks boundsOf: (anElement at: 'cardinality' ifAbsent: [nil])] ifFalse: [nil].
    after := PBDeclarationChecks boundsOf: (aChange at: 'cardinality').
    narrower := before notNil and: [after notNil and: [(before at: 2) ~= 1 and: [(after at: 2) ~= 1
      and: [(PBStatements _pyEqual: after to: before) not and: [after first >= before first
      and: [(before at: 2) isNil or: [(after at: 2) notNil and: [(after at: 2) <= (before at: 2)]]]]]]]].
    (narrower not or: [PBStatements _truthy: (anElement at: 'participant' ifAbsent: [nil])]) ifTrue: [
      ^ self _invalid: tighter , ': a narrower bound of an end that holds a collection (its lower bound no lower, its upper '
        , 'bound no higher); ' , (PBStatements repr: aSubject) , ' is ' , (PBStatements repr: (anElement at: 'cardinality' ifAbsent: [nil]))
        , ', not wider than ' , (PBStatements repr: (aChange at: 'cardinality'))].
    ^ self].
  ((aChange includesKey: 'enforced') and: [aCollection = 'attributes' and: [anElement includesKey: 'enumeration']]) ifTrue: [
    name := anElement at: 'enumeration'.
    found := (aModel at: 'enumerations' ifAbsent: [PBItemMap new]) at: name ifAbsent: [nil].
    ((keys = #('enforced') and: [(aChange at: 'enforced') == true]) not
        or: [found isNil or: [PBStatements _truthy: (found at: 'enforced' ifAbsent: [nil])]]) ifTrue: [
      ^ self _invalid: tighter , ': ''enforced'' true of a field that names a described enumeration; '
        , (PBStatements repr: aSubject) , ' names ' , (PBStatements repr: name) , ', which is enforced already, or '
        , (PBStatements repr: aChange) , ' is not that'].
    (self enumerationFields: aModel name: name) do: [:pair | | default |
      default := pair last at: 'default' ifAbsent: [nil].
      ((pair last includesKey: 'default') and: [((found at: 'values') asArray anySatisfy: [:v |
          PBStatements _pyEqual: v to: default]) not]) ifTrue: [
        ^ self _invalid: pair first , '.' , (pair last at: 'name') , ' names ' , (PBStatements repr: name)
          , ' with the default ' , (PBStatements repr: default) , ', which is not one of its values '
          , (PBStatements repr: (found at: 'values') asArray) , ': the enumeration cannot become structural']].
    ^ self].
  (aChange includesKey: 'required') ifTrue: [
    ((aChange at: 'required') ~~ true or: [aCollection ~= 'attributes' or: [(anElement includesKey: 'target')
        or: [(anElement at: 'kind' ifAbsent: ['field']) ~= 'field'
        or: [PBStatements _truthy: (anElement at: 'required' ifAbsent: [nil])]]]]) ifTrue: [
      ^ self _invalid: tighter , ': ''required'' true of a stored field that is not required; ' , (PBStatements repr: aSubject)
        , ' is not one, or ' , (PBStatements repr: (aChange at: 'required')) , ' is not true'].
    ^ self].
  ((aCollection ~= 'constraints') or: [(((anElement at: 'enforced' ifAbsent: [true]) == false)
      or: [PBComposition awaitingAudit: anEntity of: anElement]) not
      or: [(aChange at: 'enforced' ifAbsent: [nil]) ~~ true]]) ifTrue: [
    ^ self _invalid: tighter , ': ''enforced'' true of an operational rule (or of a relationship invariant a catalog stored '
      , 'before relationship invariants were enforced); ' , (PBStatements repr: aSubject) , ' is not one, or '
      , (PBStatements repr: (aChange at: 'enforced' ifAbsent: [nil])) , ' is not true'].
  marked := self _copy: anElement with: { 'enforced' -> true. 'atoms_enforced' -> true }.
  reason := PBComposition unenforcedReason: anEntity of: marked.
  reason isNil ifFalse: [^ self _invalid: (PBStatements repr: aSubject) , ' cannot become structural: ' , reason].
  ^ self.

"_check_attribute_to_role."
PBMigrations class >> _checkAttributeToRole: aModel subject: aSubject type: aTypeName collection: aCollection element: anElement change: aChange item: anItem
  | new target found |
  (aCollection ~= 'attributes' or: [(anElement at: 'kind' ifAbsent: ['field']) ~= 'field' or: [(anElement includesKey: 'target')
      or: [(anElement at: 'value_type' ifAbsent: [nil]) ~= 'str' or: [(anElement includesKey: 'default')
      or: [PBStatements _truthy: (anElement at: 'values' ifAbsent: [nil])]]]]]) ifTrue: [
    ^ self _invalid: 'an ''attribute_to_role'' migration takes a stored text field (holding cell names) without a default '
      , 'or an enumeration; ' , (PBStatements repr: aSubject) , ' is not one'].
  ((self filedNames: aModel keys: true) includes: (anElement at: 'name')) ifTrue: [
    ^ self _invalid: (PBStatements repr: aSubject) , ' files records in a persisted index; re-filing them is not built'].
  new := aChange at: 'name'.
  target := aChange at: 'target'.
  (self _isFreeIdentifier: new) ifFalse: [
    ^ self _invalid: 'an ''attribute_to_role'' names the role, an identifier, not ' , (PBStatements repr: new)].
  self checkFreeName: aModel type: aTypeName name: new.
  found := (PBStatements _isText: target) ifTrue: [(aModel at: 'entities') at: target ifAbsent: [nil]] ifFalse: [nil].
  (found isNil or: [(found includesKey: 'roles') or: [self isRetired: found]]) ifTrue: [
    ^ self _invalid: 'the target of the role is a current entity type of the model (not a relationship), not '
      , (PBStatements repr: target)].
  (anItem includesKey: 'conversion') ifFalse: [
    ^ self _invalid: 'an ''attribute_to_role'' states its conversion: how the stored text becomes a cell name of the target'].
  ^ self.

"_check_promote_note."
PBMigrations class >> _checkPromoteNote: aModel subject: aSubject collection: aCollection element: anElement
  (aCollection ~= 'attributes' or: [(anElement at: 'kind' ifAbsent: ['field']) ~= 'field' or: [(anElement includesKey: 'target')
      or: [(anElement includesKey: 'default') or: [PBStatements _truthy: (anElement at: 'values' ifAbsent: [nil])]]]]) ifTrue: [
    ^ self _invalid: 'a ''promote_note'' migration promotes a note to a stored field without a default or an enumeration; '
      , (PBStatements repr: aSubject) , ' is not one'].
  ((self filedNames: aModel keys: true) includes: (anElement at: 'name')) ifTrue: [
    ^ self _invalid: (PBStatements repr: aSubject) , ' files records in a persisted index; a value converted on read is '
      , 'filed under no key'].
  ^ self.

"_check_relation_to_relationship."
PBMigrations class >> _checkRelationToRelationship: aModel subject: aSubject type: aTypeName collection: aCollection element: anElement change: aChange item: anItem
  | entities relationship relName roles holder member fields tree stated missing |
  entities := aModel at: 'entities'.
  (aCollection ~= 'attributes' or: [(anElement includesKey: 'target') not
      or: [(#('many' '1..*') includes: (anElement at: 'cardinality' ifAbsent: [nil])) not
      or: [(PBStatements _truthy: (anElement at: 'inverse' ifAbsent: [nil]))
      or: [(PBStatements _truthy: (anElement at: 'index_by' ifAbsent: [nil]))
      or: [(anElement at: 'binding' ifAbsent: ['identity']) ~= 'identity']]]]]) ifTrue: [
    ^ self _invalid: 'a ''relation_to_relationship'' migration takes a many end of entities without an inverse or an index; '
      , (PBStatements repr: aSubject) , ' is not one'].
  relName := aChange at: 'relationship'.
  relationship := (PBStatements _isText: relName) ifTrue: [entities at: relName ifAbsent: [nil]] ifFalse: [nil].
  (relationship isNil or: [(relationship includesKey: 'roles') not or: [self isRetired: relationship]]) ifTrue: [
    ^ self _invalid: 'the relationship is a current relationship type of the model, not ' , (PBStatements repr: relName)].
  (PBStatements _truthy: (relationship at: 'identified' ifAbsent: [nil])) ifTrue: [
    ^ self _invalid: 'the relationship ' , (PBStatements repr: relName) , ' is identified: its atoms live in cells of their '
      , 'own and the ends hold their handles, and this conversion builds atoms inside the ends of the stored records; '
      , 'migrate to a relationship that is not identified'].
  roles := Dictionary new.
  (self _list: relationship at: 'roles') do: [:role | roles at: (role at: 'name') put: role].
  holder := roles at: (aChange at: 'role') ifAbsent: [nil].
  member := roles at: (aChange at: 'member') ifAbsent: [nil].
  (roles size ~= 2 or: [holder isNil or: [member isNil or: [holder == member]]]) ifTrue: [
    ^ self _invalid: 'the relationship ' , (PBStatements repr: relName) , ' has two roles, and ''role'' and ''member'' name '
      , 'them (' , (PBStatements repr: (_PBNames sorted: roles keys asArray)) , '), not ' , (PBStatements repr: (aChange at: 'role'))
      , ' and ' , (PBStatements repr: (aChange at: 'member'))].
  ((PBStatements _truthy: (holder at: 'inverse' ifAbsent: [nil]))
      or: [((PBComposition subtypesOf: (holder at: 'target') in: aModel) includes: aTypeName) not]) ifTrue: [
    ^ self _invalid: 'the holder role ' , (PBStatements repr: (holder at: 'name')) , ' has no inverse yet and its target is '
      , (PBStatements repr: aTypeName) , ' or a supertype of it'].
  ((PBComposition subtypesOf: (member at: 'target') in: aModel) includes: (anElement at: 'target')) ifFalse: [
    ^ self _invalid: 'the member role ' , (PBStatements repr: (member at: 'name')) , ' targets '
      , (PBStatements repr: (anElement at: 'target')) , ' or a supertype of it'].
  { holder. member } do: [:role |
    ((PBStatements _truthy: (role at: 'index_by' ifAbsent: [nil])) or: [(role at: 'binding' ifAbsent: ['identity']) ~= 'identity'])
      ifTrue: [
        ^ self _invalid: 'the role ' , (PBStatements repr: (role at: 'name')) , ' is indexed or bound by version; the atoms a '
          , 'migration reads are bound by identity and filed by no index']].
  fields := PBItemMap new.
  (self _list: relationship at: 'attributes') do: [:a | fields at: (a at: 'name') put: a].
  (fields values anySatisfy: [:a | (a at: 'kind' ifAbsent: [nil]) = 'computed_stored']) ifTrue: [
    ^ self _invalid: 'the relationship ' , (PBStatements repr: relName) , ' maintains an aggregate; its atoms never change'].
  tree := ((anItem at: 'conversion' ifAbsent: [nil]) ifNil: [PBItemMap new]) at: 'ast' ifAbsent: [nil].
  ((PBStatements _isSequence: tree) and: [tree asArray notEmpty and: [tree asArray first = self atomOperator]]) ifFalse: [
    ^ self _invalid: 'the conversion of a relation_to_relationship is a map from field to expression'].
  stated := Set new.
  tree asArray allButFirst do: [:part | | partName expression elementOf value kind |
    partName := part asArray first.
    expression := part asArray last.
    partName = (member at: 'name') ifFalse: [
      elementOf := fields at: partName ifAbsent: [nil].
      (elementOf isNil or: [(elementOf at: 'kind' ifAbsent: ['field']) ~= 'field']) ifTrue: [
        ^ self _invalid: 'the conversion states ' , (PBStatements repr: partName) , ', which is not a stored field of '
          , (PBStatements repr: relName)].
      ((PBStatements _isSequence: expression) and: [expression asArray size = 2 and: [expression asArray first = 'const']])
        ifFalse: [
          ^ self _invalid: 'the conversion of ' , (PBStatements repr: partName) , ' reads constants only, not '
            , (PBStatements repr: expression asArray) , ': an atom read on a stored record depends on that record alone'].
      value := expression asArray last.
      kind := value isNil ifTrue: [nil] ifFalse: [self valueKindOf: value].
      (value notNil and: [kind ~= (elementOf at: 'value_type' ifAbsent: [nil])]) ifTrue: [
        ^ self _invalid: 'the conversion of ' , (PBStatements repr: partName) , ' gives a value of the kind '
          , (PBStatements repr: kind) , ', not a ' , (PBStatements repr: (elementOf at: 'value_type' ifAbsent: [nil]))].
      stated add: partName]].
  missing := (PBStatements _keysOf: fields) asArray select: [:n | | a |
    a := fields at: n.
    (PBStatements _truthy: (a at: 'required' ifAbsent: [nil])) and: [(a at: 'kind' ifAbsent: ['field']) = 'field'
      and: [(stated includes: n) not]]].
  missing isEmpty ifFalse: [
    ^ self _invalid: 'the conversion states every required field of ' , (PBStatements repr: relName) , '; '
      , (PBStatements repr: missing) , ' are missing'].
  ^ self.

"=== promotion, backfill, completion and dry run (phase 5, Task 15; migrations.py :1676 _same_migration, :1681
 pending, :1694 in_force_migration, :1724 family_cells, :1732 _snapshot_names, :1762 left_to_convert, :1787
 check_nothing_left, :1812 backfill_batch, :1848 backfill, :1886 _shown, :1900 _difference, :1916 dry_run, :2072
 promote) ==="

"promote: promote aSubject to structural in the transaction of aSession: a tighten migration checked as a declaration,
 proposed, then accepted (the acceptance policy evaluates it); nothing is audited here: the commit audits it
 (auditTransaction:). Answers the id of the accepting statement."
PBMigrations class >> promote: aSession subject: aSubject reason: aReason to: aToOrNil
  | reason model found to value proposal |
  reason := aSession _reason: aReason what: 'A promotion'.
  aSession _writingTransaction.
  model := aSession _verified.
  found := (PBStatements _isText: aSubject)
    ifTrue: [self elementOf: aSubject in: (model at: 'entities') constraints: true] ifFalse: [nil].
  aToOrNil isNil
    ifTrue: [
      to := PBItemMap new.
      (found notNil and: [(found at: 2) = 'constraints'])
        ifTrue: [to at: 'enforced' put: true]
        ifFalse: [to at: 'required' put: true]]
    ifFalse: [
      (PBStatements _isMap: aToOrNil) ifFalse: [
        ^ self _invalid: 'to is the tighter element, a map, not ' , (PBStatements repr: aToOrNil)].
      to := PBStatements plainItem: aToOrNil].
  value := self declared: model op: 'tighten' subject: aSubject to: to conversion: nil.
  proposal := aSession _proposeMigration: aSubject value: value reason: reason.
  ^ aSession accept: proposal reason: reason.

"_same_migration: whether the Migration items aOne and anOther are one migration in two states."
PBMigrations class >> sameMigration: aOne as: anOther
  | strip |
  strip := [:map | | out |
    out := PBItemMap new.
    (PBStatements _keysOf: map) do: [:k | k = 'state' ifFalse: [out at: k put: (map at: k)]].
    out].
  ^ PBStatements _pyEqual: (strip value: aOne) to: (strip value: anOther).

"pending: whether the migration aTarget still converts aRecord: whether it applies at its turn when aMigrations (the
 migrations of the record's type in composition order, aTarget among them) convert the record."
PBMigrations class >> pending: aRecord migrations: aMigrations target: aTarget reader: aReader
  | current |
  current := aRecord.
  aMigrations do: [:migration |
    (self sameMigration: migration as: aTarget) ifTrue: [^ self applies: migration toRecord: current reader: aReader].
    (self applies: migration toRecord: current reader: aReader) ifTrue: [
      current := self _converted: migration record: current reader: aReader]].
  ^ false.

"in_force_migration: the migration statement item at the end of the chain that starts at aStatementId among
 anItems: the statement in force the replacements lead to, or with isProposed an open proposal."
PBMigrations class >> inForceMigration: anItems id: aStatementId proposed: isProposed
  | successor found |
  successor := Dictionary new.
  anItems do: [:item | (PBStatements _truthy: (item at: 'supersedes' ifAbsent: [nil])) ifTrue: [
    successor at: (item at: 'supersedes') put: item]].
  found := anItems detect: [:item | (item at: 'id') = aStatementId] ifNone: [nil].
  (found isNil or: [(found at: 'kind') ~= 'migration']) ifTrue: [
    ^ self _invalid: 'there is no migration statement ' , (PBStatements repr: aStatementId)].
  [(successor includesKey: (found at: 'id')) and: [((successor at: (found at: 'id')) at: 'status') = 'accepted']]
    whileTrue: [found := successor at: (found at: 'id')].
  ((successor includesKey: (found at: 'id'))
      or: [((isProposed ifTrue: [#('accepted' 'proposed')] ifFalse: [#('accepted')]) includes: (found at: 'status')) not])
    ifTrue: [
      ^ self _invalid: 'the migration ' , (PBStatements repr: aStatementId) , ' is not in force'
        , (isProposed ifTrue: [' nor proposed'] ifFalse: ['']) , ' (it is '
        , ((successor includesKey: (found at: 'id')) ifTrue: ['closed'] ifFalse: [found at: 'status']) , ')'].
  ^ found.

"_snapshot_names: the cells of aSnapshot of the type prefixes aPrefixes strictly after anAfter (all with nil), in
 name order, read lazily and without a precondition: a PBFamilyNames (do:), so a batch that stops at its limit reads
 only the names it consumed, and a whole backfill reads each name of the family once (fix round 1 of Task 15: the
 names were sorted from the whole root at every batch)."
PBMigrations class >> snapshotNames: aSnapshot prefixes: aPrefixes after: anAfterOrNil
  ^ PBFamilyNames mutables: aSnapshot _root mutables prefixes: aPrefixes after: anAfterOrNil.

"left_to_convert: the cells among aNames whose record (aReadBlock value: name) the migration statement anItem still
 converts, through aSession's catalog and migrations; at most aLimit (nil: no limit) of them."
PBMigrations class >> leftToConvert: aSession item: anItem names: aNames read: aReadBlock limit: aLimit
  ^ self leftToConvert: aSession item: anItem names: aNames read: aReadBlock limit: aLimit onPending: nil.

"As leftToConvert:item:names:read:limit:, anOnPendingOrNil (a test seam, nil otherwise) evaluated with the cell name
 each time pending is asked of a record: rc6 test_batches_visit_each_cell_once counts those calls per cell."
PBMigrations class >> leftToConvert: aSession item: anItem names: aNames read: aReadBlock limit: aLimit onPending: anOnPendingOrNil
  | model typeName family target out entities schema |
  model := aSession _verified.
  typeName := self subjectType: (anItem at: 'subject') in: (model at: 'entities').
  typeName isNil ifTrue: [^ #()].
  family := self familyOf: typeName model: model.
  target := anItem at: 'value'.
  entities := PBEntityReader on: aSession.
  schema := entities schema.
  out := OrderedCollection new.
  aNames do: [:name | | record recordType found |
    (family first includes: (self cellTypeName: name)) ifTrue: [
    record := aReadBlock value: name.
    recordType := record isNil ifTrue: [nil] ifFalse: [self typeNameOf: record].
    (record notNil and: [family last includes: recordType]) ifTrue: [
      found := aSession _migrationsOf: recordType model: model.
      (found anySatisfy: [:m | self sameMigration: m as: target]) ifFalse: [found := found , { target }].
      anOnPendingOrNil isNil ifFalse: [anOnPendingOrNil value: name].
      (self pending: record migrations: found target: target
          reader: (entities conversionReader: (PBMutableObject name: name) schema: schema)) ifTrue: [
        out add: name.
        (aLimit notNil and: [out size >= aLimit]) ifTrue: [^ out asArray]]]]].
  ^ out asArray.

"check_nothing_left: refuse moving the migration statement anItem to complete while a record of the transaction's view
 still holds its from shape. Every cell of the type family is read through the transaction (the cell names and each
 cell record a precondition, D73)."
PBMigrations class >> checkNothingLeft: aSession item: anItem
  | tr left |
  tr := aSession _writingTransaction.
  "mutableNames answers the names sorted by code point (rc6 mutable_names), the order rc6 walks: no second sort (phase
   5 fix wave F5)."
  left := self leftToConvert: aSession item: anItem names: tr mutableNames
    read: [:name | tr getMutable: name] limit: nil.
  left isEmpty ifFalse: [
    ^ self _invalid: 'the migration ' , (anItem at: 'id') , ' is not complete: ' , left size printString
      , ' record(s) still hold its ''from'' shape (first: ' , (PBStatements repr: left first)
      , '); backfill them first (migrations.backfill)'].
  ^ self.

"backfill_batch: one batch of a backfill in the transaction aTransaction: rewrite up to aBatch records still in the
 from shape of the migration whose chain starts at aStatementId, in cell-name order after the cell anAfterOrNil, each
 read through the transaction and written converted; then advance the migration's state by a replacement. Answers
 { converted. state. cursor }."
PBMigrations class >> backfillBatch: aTransaction id: aStatementId batch: aBatch after: anAfterOrNil
  ^ self backfillBatch: aTransaction id: aStatementId batch: aBatch after: anAfterOrNil onPending: nil.

PBMigrations class >> backfillBatch: aTransaction id: aStatementId batch: aBatch after: anAfterOrNil onPending: anOnPendingOrNil
  | s items item state snapshot model typeName names chosen writer cursor new |
  s := aTransaction semanticSession.
  items := s _storedStatementItems , s _ownStatementItems.
  item := self inForceMigration: items id: aStatementId proposed: false.
  state := (item at: 'value') at: 'state'.
  state = 'complete' ifTrue: [^ { 0. 'complete'. nil }].
  snapshot := aTransaction database snapshotAt: aTransaction snapshotRef.
  model := s _verified.
  typeName := self subjectType: (item at: 'subject') in: (model at: 'entities').
  names := typeName isNil
    ifTrue: [#()]
    ifFalse: [self snapshotNames: snapshot prefixes: (self familyOf: typeName model: model) first after: anAfterOrNil].
  chosen := self leftToConvert: s item: item names: names read: [:name | snapshot getMutable: name] limit: aBatch + 1
    onPending: anOnPendingOrNil.
  writer := PBEntityWriter on: s.
  (chosen copyFrom: 1 to: (aBatch min: chosen size)) do: [:name | writer rewrite: (PBMutableObject name: name)].
  cursor := chosen size > aBatch
    ifTrue: [chosen at: aBatch]
    ifFalse: [chosen isEmpty ifTrue: [anAfterOrNil] ifFalse: [chosen last]].
  new := 'backfilling'.
  (chosen size <= aBatch and: [anAfterOrNil isNil or: [(self leftToConvert: s item: item
      names: aTransaction mutableNames
      read: [:name | aTransaction getMutable: name] limit: nil onPending: anOnPendingOrNil) isEmpty]])
    ifTrue: [new := 'complete']
    ifFalse: [chosen size <= aBatch ifTrue: [cursor := nil]].
  new = state ifFalse: [| value |
    value := PBStatements plain: (item at: 'value').
    value at: 'state' put: new.
    s replace: (item at: 'id') with: value
      reason: (new = 'complete' ifTrue: ['backfill: every record is converted'] ifFalse: ['backfill started'])].
  ^ { aBatch min: chosen size. new. cursor }.

"backfill: rewrite the records the migration whose chain starts at aStatementId still converts, as ordinary commits
 of up to aBatch records each (backfillBatch:..., one run:attributedTo: each), until none is left and the migration
 is complete. Answers {converted, remaining: 0, state: complete}, a PBItemMap."
PBMigrations class >> backfill: aDatabase id: aStatementId attributedTo: anAttribution batch: aBatch
  ^ self backfill: aDatabase id: aStatementId attributedTo: anAttribution batch: aBatch onBatch: nil beforeCommit: nil.

PBMigrations class >> backfill: aDatabase id: aStatementId attributedTo: anAttribution batch: aBatch onBatch: anOnBatchOrNil beforeCommit: aBeforeCommitOrNil
  ^ self backfill: aDatabase id: aStatementId attributedTo: anAttribution batch: aBatch onBatch: anOnBatchOrNil
    beforeCommit: aBeforeCommitOrNil onPending: nil.

"As backfill:id:attributedTo:batch:onBatch:beforeCommit:, anOnPendingOrNil (tests only) passed to every batch's
 selections (leftToConvert:...onPending:)."
PBMigrations class >> backfill: aDatabase id: aStatementId attributedTo: anAttribution batch: aBatch onBatch: anOnBatchOrNil beforeCommit: aBeforeCommitOrNil onPending: anOnPendingOrNil
  | current cursor total answer |
  (aBatch isInteger and: [(aBatch == true or: [aBatch == false]) not and: [aBatch >= 1]]) ifFalse: [
    ^ self _invalid: 'a backfill batch is a positive int, not ' , (PBStatements repr: aBatch)].
  current := (aDatabase snapshotAt: aDatabase history first) semanticSession.
  answer := [:converted | PBItemMap new at: 'converted' put: converted; at: 'remaining' put: 0;
    at: 'state' put: 'complete'; yourself].
  (((self inForceMigration: current _storedStatementItems id: aStatementId proposed: false) at: 'value') at: 'state')
    = 'complete' ifTrue: [^ answer value: 0].
  cursor := nil.
  total := 0.
  [true] whileTrue: [| result |
    result := aDatabase run: [:tr | | r |
        r := self backfillBatch: tr id: aStatementId batch: aBatch after: cursor onPending: anOnPendingOrNil.
        aBeforeCommitOrNil isNil ifFalse: [aBeforeCommitOrNil value].
        r]
      attributedTo: anAttribution.
    cursor := result last.
    total := total + result first.
    anOnBatchOrNil isNil ifFalse: [anOnBatchOrNil value: result first].
    (result at: 2) = 'complete' ifTrue: [^ answer value: total]].

"_shown: aValue as a dry run's sample shows it: a handle by its cell name, a collection by its members, a record by
 its fields; a plain value as it is."
PBMigrations class >> _shown: aValue
  | out |
  (aValue isClassObject not and: [aValue isKindOf: PBMutableObject]) ifTrue: [^ aValue name].
  (aValue isClassObject not and: [aValue isKindOf: PBAtom]) ifTrue: [
    out := PBItemMap new.
    out at: 'type' put: ((self typeNameOf: aValue) ifNil: [aValue class name asString]).
    aValue _state keysAndValuesDo: [:k :v | out at: k put: (self _shown: v)].
    ^ out].
  (aValue isClassObject not and: [(aValue isKindOf: PBList) or: [aValue isKindOf: PBSet]]) ifTrue: [
    ^ aValue asArray collect: [:member | self _shown: member]].
  ^ aValue.

"values_equal, kinds that do not compare being different (_equal, migrations.py :1909, which catches TypeError,
 ValueError and ProtoValidationError only). Here PBKeys refuses kinds that do not compare with PBValidationError, and
 a format-3 zone datetime, whose order it cannot decide, with PBNotSupportedError: both count as different. Any other
 error, a defect, passes (ledger line 231: every Error was caught before)."
PBMigrations class >> _valuesEqual: aValue to: anotherValue
  ^ [(PBKeys compare: aValue with: anotherValue) = 0]
    on: PBValidationError, PBNotSupportedError do: [:e | e return: false].

"_difference: {before, after}: the stored keys whose values the conversion changed, before and after it."
PBMigrations class >> _difference: aBefore after: anAfter
  | old new changed |
  old := aBefore _state.
  new := anAfter _state.
  changed := [:one :other | | out |
    out := PBItemMap new.
    one keysAndValuesDo: [:k :v |
      ((other includesKey: k) and: [v == (other at: k) or: [self _valuesEqual: v to: (other at: k)]])
        ifFalse: [out at: k put: (self _shown: v)]].
    out].
  ^ PBItemMap new at: 'before' put: (changed value: old value: new); at: 'after' put: (changed value: new value: old);
    yourself.

"dry_run: evaluate the migration whose chain starts at aStatementId (proposed or in force; the statement as the
 current version holds it) over a snapshot of the version anAsOfOrNil names (the current one by default): {version,
 converted, failures: [{cell, error}], sample: [{cell, before, after}]}. Writes nothing and records no precondition."
PBMigrations class >> dryRun: aDatabase id: aStatementId asOf: anAsOfOrNil sample: aSample
  | item snapshot s model typeName family target converted failures shown entities schema |
  item := self inForceMigration: (aDatabase snapshotAt: aDatabase history first) semanticSession _storedStatementItems
    id: aStatementId proposed: true.
  snapshot := aDatabase snapshotAt: (anAsOfOrNil ifNil: [aDatabase history first]).
  s := snapshot semanticSession.
  model := s _verified.
  typeName := self subjectType: (item at: 'subject') in: (model at: 'entities').
  typeName isNil ifTrue: [
    ^ self _invalid: 'the subject ' , (PBStatements repr: (item at: 'subject')) , ' of ' , (PBStatements repr: aStatementId)
      , ' is not in the model of the version dry-run'].
  family := self familyOf: typeName model: model.
  target := item at: 'value'.
  entities := PBEntityReader on: s.
  schema := entities schema.
  converted := 0.
  failures := OrderedCollection new.
  shown := OrderedCollection new.
  (self snapshotNames: snapshot prefixes: family first after: nil) do: [:name | | record recordType found reader after |
    record := snapshot getMutable: name.
    recordType := record isNil ifTrue: [nil] ifFalse: [self typeNameOf: record].
    (record notNil and: [family last includes: recordType]) ifTrue: [
      found := s _migrationsOf: recordType model: model.
      (found anySatisfy: [:m | self sameMigration: m as: target]) ifFalse: [found := found , { target }].
      reader := entities conversionReader: (PBMutableObject name: name) schema: schema.
      after := [(self pending: record migrations: found target: target reader: reader)
          ifTrue: [self convert: record migrations: found reader: reader] ifFalse: [nil]]
        on: PBValidationError, PBNotSupportedError do: [:e |
          failures add: (PBItemMap new at: 'cell' put: name; at: 'error' put: e messageText; yourself).
          e return: nil].
      after isNil ifFalse: [
        converted := converted + 1.
        shown size < aSample ifTrue: [| entry difference |
          difference := self _difference: record after: after.
          entry := PBItemMap new.
          entry at: 'cell' put: name; at: 'before' put: (difference at: 'before'); at: 'after' put: (difference at: 'after').
          shown add: entry]]]].
  ^ PBItemMap new at: 'version' put: snapshot version; at: 'converted' put: converted;
    at: 'failures' put: failures asArray; at: 'sample' put: shown asArray; yourself.

"=== the commit's audit of what a transaction makes stricter (phase 5, Task 15; migrations.py :1959 _required_tree,
 :1981 _bound_tree, :1988 check_promotable, :2042 _rewrite, :2056 _audit_value_type, :2103 _enforced_enumeration,
 :2128 check_tightened, :2263 audit_transaction, :2425 _converts_fallibly, :2433 conversion_failures, :2472
 check_reaudited) ==="

"_required_tree (rules.py required_tree): the entity holds aName, a value neither absent nor nil."
PBMigrations class >> requiredTree: aName
  ^ { '!='. { 'attr'. aName }. { 'const'. nil } }.

"_rewrite: how a violator of the value type of the stored field anElement is repaired."
PBMigrations class >> _rewrite: anElement
  ^ 'rewrite each violator''s ' , (anElement at: 'name') , ' as a value of the kind '
    , (PBStatements repr: (anElement at: 'value_type')) , ' (or nil) with a semantic update (an int a write widens into '
    , 'a decimal or float field already conforms)'.

"Whether anItem is an accepted tighten of this transaction's statements."
PBMigrations class >> _isAcceptedTighten: anItem
  ^ (anItem at: 'kind') = 'migration' and: [(anItem at: 'status') = 'accepted'
    and: [((anItem at: 'value') at: 'op') = 'tighten']].

"_converts_fallibly: anItem is the first acceptance of a migration whose conversion can fail on a stored record."
PBMigrations class >> _convertsFallibly: anItem
  ^ (anItem at: 'kind') = 'migration' and: [(anItem at: 'status') = 'accepted'
    and: [((anItem at: 'value') at: 'state') = 'declared'
    and: [#('change_type' 'attribute_to_role' 'relation_to_relationship' 'promote_note')
      includes: ((anItem at: 'value') at: 'op')]]].

"rules.py _tally: the audit report of aRule over aCells ({ cell. record } pairs in code-point order), through aReader."
PBMigrations class >> _tally: aRule constraint: aConstraint version: aVersion cells: aCells exempt: anExempt reader: aReader
  | checked conforming exempted violators |
  checked := 0. conforming := 0. exempted := 0.
  violators := OrderedCollection new.
  aCells do: [:pair |
    (anExempt includes: pair first)
      ifTrue: [exempted := exempted + 1]
      ifFalse: [
        checked := checked + 1.
        (PBConstraints evaluateRule: aConstraint record: pair last reader: aReader what: 'An operational rule')
          ifTrue: [conforming := conforming + 1]
          ifFalse: [violators addLast: pair first]]].
  ^ PBRules _report: aRule kind: 'audit' version: aVersion checked: checked conforming: conforming exempted: exempted
    violators: (PBRules _sample: violators asArray).

"rules.py audit_expression with a model: the report (named aLabel) of the predicate aTree over every entity of
 aTypeName or a subtype in the version aSession's transaction read, read through the composition aModel, outside every
 lock; then the family's cell names and cells read through the transaction. Nothing is written."
PBMigrations class >> auditExpression: aSession label: aLabel type: aTypeName tree: aTree model: aModel
  | unrecorded entities found report |
  unrecorded := PBRules unrecorded: aSession.
  entities := PBComposedEntityReader on: unrecorded model: aModel.
  found := self familyRecords: aModel type: aTypeName transaction: unrecorded snapshot.
  report := self _tally: aLabel constraint: (PBItemMap new at: 'expression' put: (PBItemMap new at: 'ast' put: aTree;
      yourself); yourself)
    version: unrecorded snapshot version cells: found last exempt: #() reader: (entities conceptReader: entities schema).
  self readThrough: aSession _writingTransaction names: found first.
  ^ report.

"_audit_value_type: the report (named aLabel) of anElement holds a value of its value type, or none, over every
 entity of aTypeName or a subtype in the version read, judged by engine code; then the family read through the
 transaction."
PBMigrations class >> auditValueType: aSession label: aLabel type: aTypeName element: anElement model: aModel
  | snapshot found violators |
  snapshot := (PBRules unrecorded: aSession) snapshot.
  found := self familyRecords: aModel type: aTypeName transaction: snapshot.
  violators := (found last reject: [:pair | self acceptsValue: (self storedValueOf: anElement in: pair last) in: anElement])
    collect: [:pair | pair first].
  self readThrough: aSession _writingTransaction names: found first.
  ^ PBRules _report: aLabel kind: 'audit' version: snapshot version checked: found last size
    conforming: found last size - violators size exempted: 0 violators: (PBRules _sample: violators asArray).

"_bound_tree (D84): the end aName holds a number of members within the bound aCardinality (n..m or n..*)."
PBMigrations class >> boundTree: aName cardinality: aCardinality
  | bounds tree |
  bounds := PBDeclarationChecks boundsOf: aCardinality.
  tree := { '>='. { 'count'. aName }. { 'const'. bounds first } }.
  ^ bounds last isNil ifTrue: [tree] ifFalse: [{ 'and'. tree. { '<='. { 'count'. aName }. { 'const'. bounds last } } }].

"member_tree (D83, D84): the field aName holds one of aValues, or nothing, nil, unknown or no value."
PBMigrations class >> memberTree: aName values: aValues
  | attr |
  attr := { 'attr'. aName }.
  ^ { 'or'. { 'is_missing'. attr }. { '=='. attr. { 'const'. nil } }. { 'is_unknown'. attr }. { 'has_no_value'. attr }.
    { 'in'. attr. { 'const'. aValues asArray } } }.

"rules.py audit_direct (D84): the report (named aLabel) of the entity is not of aTypeName itself over every entity of
 the type or a subtype in the version aSession's transaction read, through the composition aModel: the audit that
 making a type abstract or complete needs, whose violators are the entities of the type itself; then the family read
 through the transaction. Nothing is written."
PBMigrations class >> auditDirect: aSession label: aLabel type: aTypeName model: aModel
  | snapshot found violators |
  snapshot := (PBRules unrecorded: aSession) snapshot.
  found := self familyRecords: aModel type: aTypeName transaction: snapshot.
  violators := (found last select: [:pair | (self typeNameOf: pair last) = aTypeName]) collect: [:pair | pair first].
  self readThrough: aSession _writingTransaction names: found first.
  ^ PBRules _report: aLabel kind: 'audit' version: snapshot version checked: found last size
    conforming: found last size - violators size exempted: 0 violators: (PBRules _sample: violators asArray).

"check_promotable: the audit of the tighten of aSubject to aTo when aSubject is not a rule, through aModel (the
 composition the transaction will commit): a relationship's key enforced, a type made abstract or complete (its
 direct instances, auditDirect:...), an end's narrower bound (boundTree:cardinality:), a field's value type
 enforced, an enumeration enforced (memberTree:values: over every field that declares it, the reports summed), a
 field made required. PBValidationError naming the number of violators when it is not zero; else the report."
PBMigrations class >> checkPromotable: aSession subject: aSubject to: aTo model: aModel
  | found typeName collection element report what hint violators |
  hint := ''.
  report := nil.
  found := self elementOf: aSubject in: (aModel at: 'entities') constraints: true.
  (found isNil or: [(#('constraints' 'attributes' nil) includes: (found at: 2)) not]) ifTrue: [
    ^ self _invalid: 'a promotion takes an operational rule (''Type.constraint''), a field (''Type.attr''), an end '
      , '(''Type.end'') or a type, not ' , (PBStatements repr: aSubject)].
  typeName := found first. collection := found at: 2. element := found last.
  (collection isNil and: [PBStatements _truthy: (aTo at: 'key_enforced' ifAbsent: [nil])]) ifTrue: [| result |
    result := PBRules keyAuditOver: (PBRules unrecorded: aSession) rule: typeName , '.key'.
    self readThrough: aSession _writingTransaction names: result last.
    report := result first.
    what := 'key of the relationship'].
  (report isNil and: [collection isNil]) ifTrue: [
    report := self auditDirect: aSession label: aSubject type: typeName model: aModel.
    what := 'type'].
  (report isNil and: [aTo includesKey: 'cardinality']) ifTrue: [
    report := self auditExpression: aSession label: aSubject type: typeName
      tree: (self boundTree: (element at: 'name') cardinality: (aTo at: 'cardinality')) model: aModel.
    what := 'end'].
  (report isNil and: [PBStatements _pyEqual: aTo to: (PBItemMap new at: 'value_type_enforced' put: true; yourself)])
    ifTrue: [
      report := self auditValueType: aSession label: aSubject , '.value_type' type: typeName element: element
        model: aModel.
      what := 'value type of the field'.
      hint := '; ' , (self _rewrite: element)].
  (report isNil and: [collection = 'attributes'
      and: [(PBStatements _pyEqual: aTo to: (PBItemMap new at: 'enforced' put: true; yourself))
      and: [element includesKey: 'enumeration']]]) ifTrue: [| name values |
    name := element at: 'enumeration'.
    values := ((aModel at: 'enumerations') at: name) at: 'values'.
    "enumerationFields: holds at least the subject's own field, which names the enumeration, so report is set by the
     loop; rc6 (migrations.py :2020-2028) relies on the same (ledger line 258)."
    (self enumerationFields: aModel name: name) do: [:pair | | part |
      part := self auditExpression: aSession label: pair first , '.' , (pair last at: 'name') , '.enumeration'
        type: pair first tree: (self memberTree: (pair last at: 'name') values: values) model: aModel.
      report isNil
        ifTrue: [report := part]
        ifFalse: [| merged |
          merged := PBItemMap new.
          report keysAndValuesDo: [:k :v | merged at: k put: v].
          merged at: 'checked' put: (report at: 'checked') + (part at: 'checked');
            at: 'conforming' put: (report at: 'conforming') + (part at: 'conforming');
            at: 'violators' put: (PBRules _sample: ((report at: 'violators') asArray , (part at: 'violators') asArray)).
          report := merged]].
    report at: 'rule' put: aSubject.
    what := 'enumeration of the field'].
  report isNil ifTrue: [
    report := self auditExpression: aSession label: aSubject type: typeName
      tree: (self requiredTree: (element at: 'name')) model: aModel.
    what := 'field'].
  violators := (report at: 'checked') - (report at: 'conforming').
  violators > 0 ifTrue: [
    ^ PBValidationError signal: 'The ' , what , ' ' , (PBStatements repr: aSubject) , ' cannot be promoted: at version '
      , (report at: 'version') printString , ', ' , violators printString , ' violator(s) and 0 exception(s) in force; a '
      , 'promotion needs none of either, so that every stored entity satisfies what becomes structural' , hint].
  ^ report.

"conversion_failures: { cell. error text } of each stored record of aRecords ({ name. record } pairs) whose conversion
 by the migration aTarget fails, in the order given, under aModel and the migrations of aSession (the migrations
 before aTarget in composition order convert the record first; a record one of them fails to convert is not counted
 against aTarget). What a conversion reads beyond the record is read through aSession's source."
PBMigrations class >> conversionFailures: aSession target: aTarget records: aRecords model: aModel
  | failures entities schema |
  failures := OrderedCollection new.
  entities := PBComposedEntityReader on: aSession model: aModel.
  schema := entities schema.
  aRecords do: [:pair | | found error |
    found := aSession _migrationsOf: (self typeNameOf: pair last) model: aModel.
    (found anySatisfy: [:m | self sameMigration: m as: aTarget]) ifFalse: [found := found , { aTarget }].
    error := self _conversionFailureOf: pair last migrations: found target: aTarget
      reader: (entities conversionReader: (PBMutableObject name: pair first) schema: schema).
    error isNil ifFalse: [failures add: { pair first. error }]].
  ^ failures asArray.

"The error text of aTarget's conversion of aRecord after the migrations before it in aFound, nil when it converts,
 does not apply, or an earlier migration fails."
PBMigrations class >> _conversionFailureOf: aRecord migrations: aFound target: aTarget reader: aReader
  | current |
  current := aRecord.
  aFound do: [:migration | | mine error |
    mine := self sameMigration: migration as: aTarget.
    error := nil.
    [(self applies: migration toRecord: current reader: aReader)
        ifTrue: [current := self _converted: migration record: current reader: aReader]
        ifFalse: [mine ifTrue: [^ nil]]]
      on: PBValidationError, PBNotSupportedError do: [:e | error := e messageText. e return: nil].
    error isNil ifFalse: [^ mine ifTrue: [error] ifFalse: [nil]].
    mine ifTrue: [^ nil]].
  ^ nil.

"audit_transaction: the one audit of what a transaction makes stricter over stored data, run once by its commit
 (PBConstraints checkCommit:), outside the root, when the transaction changed the statements in force. It compares
 the composition of the version the transaction read (stored) with the transaction's final composition (final):
 each rule rulesReaudited:after: lists is evaluated over the stored entities of its family (a relationship's over the
 atoms its owners' ends hold) through final, refused while one violates it or, for a rule this transaction makes
 structural, while an exception to it is in force; a promoted rule's report is stored with the commit. A value type
 final enforces where stored did not (a data extension) is audited alike; the first acceptance of a fallible
 migration is audited for conversion failures; each other tighten is audited by checkPromotable:. The records are read
 from a snapshot of the version read, without a precondition, then the family's cell names and cells are read
 through the transaction. Answers { rules ({ type. constraint }). value types ({ type. field }) } for
 checkReaudited:."
PBMigrations class >> auditTransaction: aTransaction
  | session unrecorded stored final storedItems own found promoted snapshot entities reader families familyOf refusal
    promotedFields typed typedRefusal conversionRefusal |
  aTransaction _statementState changes ifFalse: [^ { #(). #() }].
  PBPurity checkNotHoldingRoot: 'the audit of a transaction''s statement changes'.
  session := aTransaction semanticSession.
  unrecorded := PBRules unrecorded: session.
  stored := unrecorded _verified.
  final := session _verified.
  (stored isNil or: [final isNil]) ifTrue: [^ { #(). #() }].
  storedItems := session _storedStatementItems.
  own := session _ownStatementItems.
  found := self rulesReaudited: stored after: final.
  promoted := ((found select: [:each | each last == true])
    collect: [:each | self ruleName: each first constraint: (each at: 2)]) asArray.
  snapshot := unrecorded snapshot.
  entities := PBComposedEntityReader on: unrecorded model: final.
  reader := entities conceptReader: entities schema.
  families := PBItemMap new.
  familyOf := [:typeName |
    (families includesKey: typeName) ifFalse: [
      families at: typeName put: (self familyRecords: final type: typeName transaction: snapshot)].
    families at: typeName].
  refusal := nil.
  found do: [:each | | typeName constraint rule label report violators exceptions |
    typeName := each first.
    constraint := each at: 2.
    rule := self ruleName: typeName constraint: constraint.
    label := 'The audit of ' , (PBStatements repr: rule).
    (PBComposition atomsInEnds: ((final at: 'entities') at: typeName))
      ifTrue: [| owner tally cells |
        owner := self atomOwner: final relationship: typeName.
        tally := owner isNil
          ifTrue: [{ 0. #() }]
          ifFalse: [PBConstraints atomTally: constraint end: owner last records: (familyOf value: owner first) last
            convert: [:record :cell | entities convert: record
              entity: (cell isNil ifTrue: [nil] ifFalse: [PBMutableObject name: cell]) schema: entities schema]
            reader: reader what: label].
        cells := _PBNames sorted: tally last asSet asArray.
        report := PBRules _report: rule kind: 'audit' version: snapshot version checked: tally first
          conforming: tally first - cells size exempted: 0 violators: (PBRules _sample: cells).
        violators := cells size.
        exceptions := 0]
      ifFalse: [| exempt |
        exempt := (promoted includes: rule) ifTrue: [PBRules exempted: storedItems rule: rule] ifFalse: [#()].
        report := self _tally: rule constraint: constraint version: snapshot version cells: (familyOf value: typeName) last
          exempt: exempt reader: reader.
        violators := (report at: 'checked') - (report at: 'conforming') + (report at: 'exempted').
        exceptions := ((PBRules exempted: storedItems rule: rule) asSet
          addAll: (PBRules exempted: storedItems , own rule: rule); yourself) size].
    (promoted includes: rule) ifTrue: [aTransaction _stageCommitAudit: rule report: report].
    ((violators > 0 or: [exceptions > 0]) and: [refusal isNil]) ifTrue: [
      refusal := { rule. constraint. report. violators. exceptions }]].
  promotedFields := ((own select: [:item | (self _isAcceptedTighten: item)
      and: [PBStatements _truthy: (((item at: 'value') at: 'to') at: 'value_type_enforced' ifAbsent: [nil])]])
    collect: [:item | item at: 'subject']) asArray.
  typed := ((self addedValueTypes: stored model: final) reject: [:pair |
    promotedFields includes: pair first , '.' , (pair last at: 'name')]) asArray.
  typedRefusal := nil.
  typed do: [:pair | | violators |
    violators := ((familyOf value: pair first) last reject: [:cell |
        self acceptsValue: (self storedValueOf: pair last in: cell last) in: pair last])
      collect: [:cell | cell first].
    (violators notEmpty and: [typedRefusal isNil]) ifTrue: [typedRefusal := { pair first. pair last. violators asArray }]].
  conversionRefusal := nil.
  own do: [:item |
    (self _convertsFallibly: item) ifTrue: [| typeName |
      typeName := self subjectType: (item at: 'subject') in: (final at: 'entities').
      typeName isNil ifFalse: [| records failures |
        records := (familyOf value: typeName) last.
        failures := self conversionFailures: session target: (item at: 'value') records: records model: final.
        (failures notEmpty and: [conversionRefusal isNil]) ifTrue: [
          conversionRefusal := { item. failures. records size }]]]].
  families keysAndValuesDo: [:typeName :family | self readThrough: aTransaction names: family first].
  conversionRefusal isNil ifFalse: [| item failures count sample |
    item := conversionRefusal first.
    failures := conversionRefusal at: 2.
    count := failures size.
    sample := (', ' join: ((failures copyFrom: 1 to: (5 min: count)) collect: [:f | f first]))
      , (count > 5 ifTrue: [', ...'] ifFalse: ['']).
    ^ PBValidationError signal: 'The ' , (PBStatements repr: ((item at: 'value') at: 'op')) , ' migration of '
      , (PBStatements repr: (item at: 'subject')) , ' cannot be accepted: its conversion fails on ' , count printString
      , ' of the ' , (conversionRefusal at: 3) printString , ' stored record(s) of its type at version '
      , snapshot version printString , ' (' , sample , '); the first fails with: ' , failures first last
      , '.  An accepted migration is never retracted, and every read of a record whose conversion fails is refused, so '
      , 'a conversion is accepted only when it converts every stored record.  Declare the migration again with a '
      , 'conversion that handles them (migrations.dry_run lists each failure), or first give those records values the '
      , 'conversion accepts'].
  (typedRefusal notNil and: [refusal isNil]) ifTrue: [| count element |
    element := typedRefusal at: 2.
    count := (typedRefusal at: 3) size.
    ^ PBValidationError signal: 'The statements this transaction changes enforce on the stored type '
      , (PBStatements repr: typedRefusal first) , ' the value type of its field ' , (PBStatements repr: (element at: 'name'))
      , ', ' , (PBStatements repr: (element at: 'value_type')) , ' (a data extension accepted by this revision states it), '
      , 'which ' , count printString , ' stored entit' , (count = 1 ifTrue: ['y does'] ifFalse: ['ies do'])
      , ' not hold (first: ' , (typedRefusal at: 3) first , ', whose value is of another kind): nothing stricter takes '
      , 'effect over stored data without an audit.  First ' , (self _rewrite: element) , ', then accept it'].
  refusal isNil ifFalse: [| rule constraint report violators exceptions meaning sample tightened |
    rule := refusal first. constraint := refusal at: 2. report := refusal at: 3.
    violators := refusal at: 4. exceptions := refusal at: 5.
    meaning := (PBStatements _truthy: (constraint at: 'meaning' ifAbsent: [nil]))
      ifTrue: [' (' , (constraint at: 'meaning') , ')'] ifFalse: [''].
    sample := (', ' join: ((report at: 'violators') asArray copyFrom: 1 to: (5 min: (report at: 'violators') size)))
      , (violators > 5 ifTrue: [', ...'] ifFalse: ['']).
    tightened := Set new.
    own do: [:item |
      (self _isAcceptedTighten: item) ifTrue: [| located |
        located := self elementOf: (item at: 'subject') in: (final at: 'entities') constraints: true.
        tightened add: ((located isNil or: [(located at: 2) ~= 'constraints'])
          ifTrue: [item at: 'subject'] ifFalse: [self ruleName: located first constraint: located last])]].
    ((promoted includes: rule) and: [(tightened includes: rule) not]) ifTrue: [
      ^ PBValidationError signal: 'The structural rule ' , (PBStatements repr: rule) , meaning
        , ', which this transaction adds, does not hold over the stored data under the composition the transaction '
        , 'commits: at version ' , (report at: 'version') printString , ', ' , violators printString , ' violator(s) ('
        , sample , ') and ' , exceptions printString , ' exception(s) in force: nothing stricter takes effect over '
        , 'stored data without an audit.  Give those entities conforming values first, or add the rule without the '
        , 'statement changes that it does not hold under.'].
    (promoted includes: rule) ifTrue: [
      ^ PBValidationError signal: 'The rule ' , (PBStatements repr: rule) , ' cannot be promoted: at version '
        , (report at: 'version') printString , ', ' , violators printString , ' violator(s) and ' , exceptions printString
        , ' exception(s) in force; a promotion needs none of either (an exempted entity counts as a violator, and an '
        , 'exception is resolved first, in an earlier committed transaction), so that every stored entity satisfies '
        , 'what becomes structural'].
    ^ PBValidationError signal: 'The statements this transaction changes alter what the structural rule '
      , (PBStatements repr: rule) , meaning , ' evaluates, which ' , violators printString , ' stored entit'
      , (violators = 1 ifTrue: ['y does'] ifFalse: ['ies do']) , ' not satisfy under the new composition (' , sample
      , '): nothing stricter takes effect over stored data without an audit.  Give those entities conforming values '
      , 'first, or relax the rule to an operational level (where it reports)'].
  own do: [:item |
    (self _isAcceptedTighten: item) ifTrue: [| located |
      located := self elementOf: (item at: 'subject') in: (final at: 'entities') constraints: true.
      (located notNil and: [(located at: 2) = 'constraints']) ifFalse: [
        self checkPromotable: session subject: (item at: 'subject')
          to: (self changeOf: 'tighten' item: (item at: 'value')) model: final]]].
  ^ { (found collect: [:each | { each first. each at: 2 }]) asArray. typed }.

"_enforced_enumeration: the name of the enumeration the accepted tighten anItem enforces, else nil."
PBMigrations class >> _enforcedEnumeration: aModel item: anItem
  | found |
  found := self elementOf: (anItem at: 'subject') in: (aModel at: 'entities') constraints: false.
  (found isNil or: [(found at: 2) ~= 'attributes' or: [(found last includesKey: 'enumeration') not]]) ifTrue: [^ nil].
  ^ (PBStatements _pyEqual: (self changeOf: 'tighten' item: (anItem at: 'value'))
      to: (PBItemMap new at: 'enforced' put: true; yourself))
    ifTrue: [found last at: 'enumeration'] ifFalse: [nil].

"check_tightened: at commit, the entities aTouched ({ cell. record } the commit writes) of the type family of each
 tighten this transaction accepts must satisfy it (the promotion audit read the version the transaction started
 from). PBConstraintError naming Type.attr.required, Type.attr.value_type, Type.attr.enumeration (an enumeration
 enforced, every field that names it: checkMembers:...), Type.abstract or Type.complete (an entity of the type
 itself) or Type.end.cardinality (an end outside the narrower bound; phase 5, Task 16)."
PBMigrations class >> checkTightened: aSession touched: aTouched
  | items tightened entities model schema reader |
  items := aSession _ownStatementItems.
  items isEmpty ifTrue: [^ self].
  tightened := items select: [:item | self _isAcceptedTighten: item].
  tightened isEmpty ifTrue: [^ self].
  entities := PBEntityReader on: aSession.
  schema := entities schema.
  model := schema model.
  reader := entities conceptReader: schema.
  tightened do: [:item | | change typeName name kinds enumeration |
    change := (item at: 'value') at: 'to'.
    ((model at: 'entities') includesKey: (item at: 'subject'))
      ifTrue: [typeName := item at: 'subject'. name := nil]
      ifFalse: [| dot |
        dot := self _last: $. in: (item at: 'subject').
        typeName := (item at: 'subject') copyFrom: 1 to: dot - 1.
        name := (item at: 'subject') copyFrom: dot + 1 to: (item at: 'subject') size].
    "An enforced enumeration is checked over every field that names it (checkMembers:...), so no record is then
     checked by type below: kinds is empty (ledger line 257: the enumeration computed once, the skip stated)."
    enumeration := self _enforcedEnumeration: model item: item.
    kinds := enumeration isNil
      ifTrue: [(PBComposition subtypesOf: typeName in: model) asSet add: typeName; yourself]
      ifFalse: [self checkMembers: model name: enumeration touched: aTouched reader: reader.
        Set new].
    aTouched do: [:pair | | recordType record |
      record := pair last.
      recordType := self typeNameOf: record.
      (kinds includes: recordType) ifTrue: [
        name isNil
          ifTrue: [
            (PBStatements _truthy: (change at: 'key_enforced' ifAbsent: [nil])) ifFalse: [
              recordType = typeName ifTrue: [| key |
                key := (PBStatements _truthy: (change at: 'abstract' ifAbsent: [nil])) ifTrue: ['abstract'] ifFalse: ['complete'].
                ^ (PBConstraintError
                  text: 'The ' , recordType , ' ' , pair first , ' is of the type itself, which this transaction made ' , key
                  constraint: typeName , '.' , key
                  meaning: 'Every ' , typeName , ' is of one of its subtypes'
                  entity: pair first
                  values: #()) signal]]]
          ifFalse: [
            ((PBStatements _truthy: (change at: 'value_type_enforced' ifAbsent: [nil]))
                and: [(PBStatements _truthy: (((item at: 'value') at: 'from') at: 'value_type_enforced' ifAbsent: [nil])) not])
              ifTrue: [| value |
                value := self storedValueOf: change in: record.
                (self acceptsValue: value in: change) ifFalse: [
                  (self valueTypeRefusal: value element: change type: recordType
                    where: 'The commit of this transaction''s promotion' cell: pair first) signal]]
              ifFalse: [
                (change includesKey: 'target')
                  ifTrue: [
                    (PBExpressionEvaluator evaluate: (self boundTree: name cardinality: (change at: 'cardinality'))
                        element: record reader: reader) == true ifFalse: [
                      ^ (PBConstraintError
                        text: 'The ' , recordType , ' ' , pair first , ' has a number of ' , name , ' outside the bound '
                          , (change at: 'cardinality') , ' this transaction states'
                        constraint: typeName , '.' , name , '.cardinality'
                        meaning: 'Every ' , typeName , ' has ' , (change at: 'cardinality') , ' ' , name
                        entity: pair first
                        values: { name -> (PBExpressionEvaluator evaluate: { 'count'. name } element: record
                          reader: reader) }) signal]]
                  ifFalse: [
                    (change includesKey: 'required') ifTrue: [
                      (PBConstraints evaluateRule: (PBItemMap new at: 'expression' put: (PBItemMap new
                          at: 'ast' put: (self requiredTree: name); yourself); yourself)
                        record: record reader: reader what: 'The commit''s check of a promotion') ifFalse: [
                        ^ (PBConstraintError
                          text: 'The ' , recordType , ' ' , pair first , ' has no ' , name
                            , ', which this transaction made required'
                          constraint: (item at: 'subject') , '.required'
                          meaning: 'Every ' , typeName , ' has a ' , name
                          entity: pair first
                          values: { name -> PBMissing default }) signal]]]]]]]].
  ^ self.

"_check_members: every record of aTouched ({ cell. record }) holds a value of the enumeration aName (or none) in each
 field that names it, else PBConstraintError named <owner>.<field>.enumeration."
PBMigrations class >> checkMembers: aModel name: aName touched: aTouched reader: aReader
  | values |
  values := ((aModel at: 'enumerations') at: aName) at: 'values'.
  aTouched do: [:pair | | owner entity |
    owner := self typeNameOf: pair last.
    entity := owner isNil ifTrue: [nil] ifFalse: [(aModel at: 'entities') at: owner ifAbsent: [nil]].
    entity isNil ifFalse: [
      (self _list: entity at: 'attributes') do: [:field |
        ((field at: 'enumeration' ifAbsent: [nil]) = aName and: [
            (PBExpressionEvaluator evaluate: (self memberTree: (field at: 'name') values: values) element: pair last
              reader: aReader) ~~ true]) ifTrue: [| held |
          held := PBExpressionEvaluator evaluate: { 'attr'. field at: 'name' } element: pair last reader: aReader.
          held == PBMissing default ifTrue: [held := nil].
          ^ (PBConstraintError
            text: 'The ' , owner , ' ' , pair first , ' holds a ' , (field at: 'name') , ' that is not a value of '
              , (PBStatements repr: aName) , ' ' , (PBConstraints pyNames: values asArray)
              , ', which this transaction enforces'
            constraint: owner , '.' , (field at: 'name') , '.enumeration'
            meaning: 'A value of ' , aName
            entity: pair first
            values: { (field at: 'name') -> held }) signal]]]].
  ^ self.

"check_reaudited: at commit, the entities aTouched must hold each value type of aReaudited last and satisfy each rule
 of aReaudited first under the transaction's composition aModel, every operand counted as changed."
PBMigrations class >> checkReaudited: aModel reaudited: aReaudited touched: aTouched reader: aReader
  | entities |
  entities := aModel at: 'entities'.
  aReaudited last do: [:pair | | kinds |
    kinds := (PBComposition subtypesOf: pair first in: aModel) asSet add: pair first; yourself.
    aTouched do: [:touched | | value |
      value := self storedValueOf: pair last in: touched last.
      ((kinds includes: (self typeNameOf: touched last)) and: [(self acceptsValue: value in: pair last) not]) ifTrue: [
        (self valueTypeRefusal: value element: pair last type: (self typeNameOf: touched last)
          where: 'The commit of this transaction''s statement changes' cell: touched first) signal]]].
  aReaudited first do: [:pair | | kinds |
    (PBComposition atomsInEnds: (entities at: pair first)) ifFalse: [
      kinds := (PBComposition subtypesOf: pair first in: aModel) asSet add: pair first; yourself.
      aTouched do: [:touched | | recordType |
        recordType := self typeNameOf: touched last.
        (kinds includes: recordType) ifTrue: [
          PBConstraints checkInvariant: pair last entity: (entities at: recordType) type: recordType record: touched last
            cell: touched first model: aModel reader: aReader]]]].
  ^ self.

"=== PBFamilyNames (Task 15 fix round 1) ==="

PBFamilyNames class >> mutables: aDictionary prefixes: aPrefixes after: anAfterOrNil
  ^ self new _setMutables: aDictionary prefixes: aPrefixes after: anAfterOrNil.

PBFamilyNames >> _setMutables: aDictionary prefixes: aPrefixes after: anAfterOrNil
  "Runs once, on a fresh instance (ledger line 247): prefixes is nil only before it, so a second call is refused and
   the walk a reader holds never changes."
  prefixes isNil ifFalse: [^ PBUserError signal: 'PBFamilyNames is immutable'].
  mutables := aDictionary.
  prefixes := PBRegistry _sortByCodePoint: (aPrefixes asArray collect: [:p | p , '#']).
  after := anAfterOrNil.
  ^ self.

"Evaluates aBlock with each name, in name order; a non-local return from aBlock ends the walk."
PBFamilyNames >> do: aBlock
  prefixes do: [:start |
    self _run: start from: ((after notNil and: [PBRegistry _codePoints: start notAfter: after])
      ifTrue: [after] ifFalse: [start]) do: aBlock].
  ^ self.

"The names starting with aStart strictly after aFrom, given to aBlock; the walk ends at the first name past the run."
PBFamilyNames >> _run: aStart from: aFrom do: aBlock
  mutables keysAfter: aFrom do: [:name |
    (name beginsWith: aStart) ifFalse: [^ self].
    aBlock value: name].
  ^ self.
