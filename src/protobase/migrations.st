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
