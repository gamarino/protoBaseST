"EXPECT: ok 4"
"The work of a backfill, counted (phase 5 fix wave, final review F5). Profiled with timing seams (fix-wave report),
 a batch of 100 records spent its time in three places that grew with the records: for every record converted or
 checked, the migrations of its type were computed again (PBMigrations migrationsOf:in:migrationItems:, a C3
 linearization each: 1.2 ms a record, where rc6's session memoizes them per model, session._migrated); in a
 transaction with statements of its own, every such call also decoded every stored statement again; and the
 completing batch sorted every cell name of the database twice (mutableNames sorts them, then
 PBRegistry _sortByCodePoint: sorted them again). Now the session keeps the migrations per type for its model and
 pending statement state (PBSemanticSession >> _migrationsOf:model:), the second sort is gone, and mutableNames
 answers the dictionary's keys, already in code-point order, when no write adds or removes a name.

 This test counts, never times. Over a database of 60 acme.inv.Item records and a rename migration accepted, a
 backfill in batches of 20 (four commits: three batches, and the completion): the migrations of a type are computed
 a bounded number of times, not once per record read; no name list is sorted by _sortByCodePoint: with the database's
 cell names; the answer and the stored records are rc6's (every record converted, the migration complete); and a
 transaction's mutableNames answers the same names in the same order as a fresh sort, with writes that replace,
 add and remove names."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

PBMigrations class >> migrationsOf: aTypeName in: aModel migrationItems: aMigrationItems
  | related entities |
  Smalltalk at: #MigrationsComputed put: (Smalltalk at: #MigrationsComputed ifAbsent: [0]) + 1.
  aMigrationItems isEmpty ifTrue: [^ #()].
  related := self _related: aTypeName in: aModel.
  related isNil ifTrue: [^ #()].
  entities := aModel at: 'entities'.
  ^ ((aMigrationItems select: [:item | related includes: (self subjectType: (item at: 'subject') in: entities)])
    collect: [:item | item at: 'value']) asArray.

PBRegistry class >> _sortByCodePoint: anArray
  anArray size >= 60 ifTrue: [Smalltalk at: #LongSorts put: (Smalltalk at: #LongSorts ifAbsent: [0]) + 1].
  ^ (Array withAll: anArray) sort: [:a :b | self _codePoints: a notAfter: b].

| c scratch tree space db ann mid answer labels names |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/backfill-work-counted.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
ann := { 'agent' -> 'ann' }.
[db := space newDatabase: 'db'.
 db run: [:t | t installModule: 'acme_sales'].
 db run: [:t | t installModule: 'acme_qty'].
 db run: [:t | t installModule: 'acme_migrate'].
 db run: [:t | | s | s := t semanticSession.
   0 to: 59 do: [:i | s create: 'acme.inv.Item' with: { 'qty' -> i. 'label' -> ('item ' , i printString) }]].
 mid := db run: [:t | t semanticSession proposeMigration: 'rename' about: 'acme.inv.Item.label'
   to: (Dictionary new at: 'name' put: 'title'; yourself) conversion: nil reason: nil] attributedTo: ann.
 mid := db run: [:t | t semanticSession accept: mid reason: nil] attributedTo: ann.
 Smalltalk at: #MigrationsComputed put: 0.
 Smalltalk at: #LongSorts put: 0.
 answer := PBMigrations backfill: db id: mid attributedTo: ann batch: 20.
 labels := db run: [:t | | items |
   items := (t mutableNames select: [:name | name beginsWith: 'acme.inv.Item']) collect: [:name | t getMutable: name].
   { (items select: [:record | (record _state includesKey: 'title') and: [(record _state includesKey: 'label') not]]) size.
     items size }].
 names := db run: [:t | | fresh |
   t setMutable: (t mutableNames at: 3) value: (t newObject: { 'n' -> 1 }).
   t newMutable: 'zz.added' value: (t newObject: { 'n' -> 2 }).
   t newMutable: '0.added' value: (t newObject: { 'n' -> 3 }).
   t removeMutable: (t mutableNames at: 5).
   fresh := _PBNames sorted: t mutableNames asSet asArray.
   { t mutableNames asArray = fresh. t mutableNames size }]]
  ensure: [space close].
c that: 'the backfill converts every record and completes the migration (rc6 backfill answers converted 60, remaining 0)'
  is: { answer at: 'converted'. answer at: 'remaining'. answer at: 'state'. labels }
  equals: #(60 0 'complete' #(60 60)).
c that: 'the migrations of a type are computed a bounded number of times (at most 12 over four commits), not once per record read (about 200)'
  is: (Smalltalk at: #MigrationsComputed) <= 12 equals: true.
c that: 'no list of the database''s cell names is sorted a second time'
  is: (Smalltalk at: #LongSorts) equals: 0.
c that: 'mutableNames answers the names a fresh sort gives, after writes that replace, add and remove names'
  is: names first equals: true.
c report displayNl.
