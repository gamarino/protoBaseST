"_migrationrecord.st: MigrationTestRecord, an in-memory record of any type name, for the migration tests (a helper:
 the runner never runs files whose name starts with _).

  MigrationTestRecord named: aTypeName state: aPBFrozenDict
      a new unsaved record whose type name is aTypeName, holding aPBFrozenDict; a conversion
      (PBMigrations convert:migrations:reader:) builds its converted record of the same type name

 rc6's records of semantic types (acme.inv.Item, ...) are instances of classes the session builds per type; the
 recorded vectors carry each record's type name and state, which this class holds as they are, so a replay converts
 records of the recorded types without a class per type (the semantic layer's own record class is Task 12a's). It is
 registered under a type name of its own (a relation_to_relationship end, a PBSet, takes only atoms of registered
 types), and never saved."
Import from: 'protobase'.

PBObject subclass: #MigrationTestRecord instanceVariableNames: 'recordTypeName'.

MigrationTestRecord class >> typeName
  ^ 'protobasest_tests.migrations.TestRecord'.

MigrationTestRecord class >> named: aTypeName state: aPBFrozenDict
  ^ self _unsaved: (self basicNew _setRecordTypeName: aTypeName) withState: aPBFrozenDict tag: nil.

MigrationTestRecord >> _setRecordTypeName: aTypeName
  "Runs once, on a fresh instance."
  recordTypeName := aTypeName.
  ^ self.

MigrationTestRecord >> _pbRecordTypeName
  ^ recordTypeName.

MigrationTestRecord >> _pbMigratedWithState: aPBFrozenDict
  ^ self class named: recordTypeName state: aPBFrozenDict.

MigrationTestRecord >> printOn: aStream
  aStream nextPutAll: 'MigrationTestRecord('; nextPutAll: recordTypeName; nextPutAll: ', '; print: self state associations; nextPut: $).

PBTypeRegistry register: MigrationTestRecord.
