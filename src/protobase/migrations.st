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
(PBEntityReader convert:entity:schema:). The writes (declare, accept, backfill, dry run, promotion) are phase 5's."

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
        parts do: [:part |
          | tree i |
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
                  ((element at: 'kind' ifAbsent: ['field']) = 'field' and: [(element at: 'required' ifAbsent: [false]) == true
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
  entities := PBEntityReader on: (aTransaction database snapshotAt: aTransaction snapshotRef) semanticSession.
  composed := PBSchema on: aModel registry: entities schema registry retiredBy: entities schema retiredBy.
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
