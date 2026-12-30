"EXPECT: ok 3"
"A session's migration memo is swapped from the memo the call read, never re-read at the swap (phase 5 fix wave,
 re-review R3; PBSemanticSession >> _migrationsOf:model:, rc6 session._migrated). A session whose first memo build is
 raced: between this call's read of the memo (none yet) and its swap, another reader publishes a memo for the same
 model holding another type's values (the race is made deterministic: RacedSession >> _migrationItems publishes it,
 as a second thread would). The swap from the memo this call read fails, the call retries from the winner's memo, and
 both types' values are kept. Before the fix the swap re-read the variable, so it succeeded over the winner's memo
 and dropped the winner's entry. The answers equal a fresh computation either way (the values are pure)."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.

PBSemanticSession subclass: #RacedSession instanceVariableNames: 'raceModel raced'.
RacedSession >> raceWith: aModel
  raceModel := aModel.
RacedSession >> _migrationItems
  | items |
  items := super _migrationItems.
  raced isNil ifTrue: [
    raced := true.
    "Another reader wins the first swap with its own type's values (nil: a snapshot session has no statement state)."
    self compareAndSet: #migrated from: nil to: { raceModel. nil. items. _PBNameMap empty _with: 'acme.Other' value: #() }].
  ^ items.
RacedSession >> memoKeys
  | out |
  out := OrderedCollection new.
  migrated isNil ifFalse: [(migrated at: 4) keysAndValuesDo: [:name :values | out add: name]].
  ^ (out asArray sort: [:a :b | a <= b]).

| c scratch tree space db snap s model answer fresh |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/migration-memo-swap.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
[db := space newDatabase: 'db'.
 db run: [:t | t installModule: 'acme_sales'].
 snap := db snapshotAt: db history first.
 s := RacedSession on: snap.
 model := s _verified.
 s raceWith: model.
 answer := s _migrationsOf: 'acme.sales.Customer' model: model.
 fresh := PBMigrations migrationsOf: 'acme.sales.Customer' in: model migrationItems: (PBSemanticSession on: snap) _migrationItems]
  ensure: [space close].
c that: 'the race happened: another reader published its memo first' is: (s instVarNamed: 'raced') equals: true.
c that: 'the call answers what a fresh computation answers' is: answer = fresh equals: true.
c that: 'after the lost swap and the retry the memo keeps both types: the winner''s and this call''s'
  is: s memoKeys equals: #('acme.Other' 'acme.sales.Customer').
c report displayNl.
