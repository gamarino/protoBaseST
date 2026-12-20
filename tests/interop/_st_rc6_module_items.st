"_st_rc6_module_items.st SPACE OUT: protoBaseST's stored catalog Module items of one space of the rc6 corpus (a
 helper of rc6_corpus_module_items.sh, never run as a test; plan phase 2, Task 9c). OUT has the format of
 py_rc6_module_items.py, whose docstring states it: for the newest version of each database whose roots hold
 __semanticCatalog, read through a snapshot, 'stored' is {'modules': ...}, PBCatalogItems moduleItemsIn: of the
 snapshot, each item described by PBCatalogItems describe: (PBNotation's JSON form: a Dictionary is a map, an
 Array a list), or {'refused': {error, text}}, the refusal, its class written in proto_db's name (PBValidationError -> ProtoValidationError,
 PBCorruptionError -> ProtoCorruptionError, PBNotSupportedError -> ProtoNotSupportedError, PBUserError ->
 ProtoUserError). The space is opened with PBObjectSpace storage:; reading the catalog builds no registry.
 Prints 'st rc6 module items ok'."
Import from: 'protobase'.

| args errorOf result out space |
args := Smalltalk arguments.
args size = 2 ifFalse: [
  'usage: _st_rc6_module_items.st <directory> <out.json>' displayNl.
  Smalltalk exit: 2].

errorOf := [:e |
  | d |
  d := Dictionary new.
  d at: 'error' put: ((e isKindOf: PBValidationError) ifTrue: ['ProtoValidationError'] ifFalse: [
    (e isKindOf: PBCorruptionError) ifTrue: ['ProtoCorruptionError'] ifFalse: [
    (e isKindOf: PBNotSupportedError) ifTrue: ['ProtoNotSupportedError'] ifFalse: [
    (e isKindOf: PBUserError) ifTrue: ['ProtoUserError'] ifFalse: [e class name asString]]]]).
  d at: 'text' put: e messageText.
  d].

result := Dictionary new.
out := Dictionary new.
result at: 'databases' put: out.
space := PBObjectSpace storage: (PBFileStorage path: (args at: 1)).
[space listDatabases do: [:dbName |
  | db snap |
  db := space openDatabase: dbName.
  snap := db snapshotAt: db history first.
  (snap getRootObject: '__semanticCatalog') isNil ifFalse: [
    out at: dbName put: (Dictionary new at: 'stored' put: ([
        | items described |
        items := PBCatalogItems moduleItemsIn: snap.
        described := Dictionary new.
        items keysAndValuesDo: [:name :item | described at: name put: (PBCatalogItems describe: item)].
        Dictionary new at: 'modules' put: described; yourself]
      on: PBDBError do: [:e | e return: (Dictionary new at: 'refused' put: (errorOf value: e); yourself)]); yourself)]]]
  ensure: [space close].
(args at: 2) asFileReference contents: (PBNotation jsonText: result) , (String with: Character lf).
'st rc6 module items ok' displayNl.
