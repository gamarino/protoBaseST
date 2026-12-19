"EXPECT: database root attribution ok (5 checks)"
"PBDatabaseRoot >> attribution (rc6 DatabaseRoot.attribution, proto_db transactions.py:586-597): a root
 without the field answers nil, so does the version view; a value that is not a PBAttribution is
 PBCorruptionError with proto_db's text. The reading of real attributions, through PBHistoryEntry and
 PBSnapshot, is tests/conformance/rc6_contents.st (attribution_database)."
Import from: 'protobase'.

| checks root bad |
checks := 0.
root := PBDatabaseRoot _unsavedWithState: (PBFrozenDict withAssociations: { 'version' -> 0 }).
root attribution isNil ifFalse: [Error signal: 'a root without the field has an attribution'].
checks := checks + 1.
bad := PBDatabaseRoot _unsavedWithState: (PBFrozenDict withAssociations: { 'version' -> 0. 'attribution' -> 5 }).
[bad attribution. Error signal: 'a non-Attribution was accepted']
  on: PBCorruptionError do: [:e |
    e messageText = 'DatabaseRoot at (unsaved): its attribution is a SmallInteger, not a proto_db.catalog.Attribution'
      ifFalse: [Error signal: 'wrong text: ' , e messageText].
    checks := checks + 1].
bad := PBDatabaseRoot _unsavedWithState: (PBFrozenDict withAssociations: { 'version' -> 0. 'attribution' -> 'x' }).
[bad attribution. Error signal: 'a String was accepted']
  on: PBCorruptionError do: [:e | checks := checks + 1].
bad := PBDatabaseRoot _unsavedWithState: (PBFrozenDict withAssociations: { 'version' -> 0. 'attribution' -> nil }).
bad attribution isNil ifFalse: [Error signal: 'nil attribution'].
checks := checks + 1.
(PBHistoryEntry basicNew _setRoot: root database: 'db') attribution isNil ifFalse: [Error signal: 'entry'].
checks := checks + 1.
('database root attribution ok (' , checks printString , ' checks)') displayNl.
