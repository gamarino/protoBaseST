"_st_rc6_catalog_items.st PYJSON OUT: protoBaseST's answers for the hand-built catalogs of py_rc6_catalog_items.py
 (a helper of rc6_catalog_items.sh, never run as a test; plan phase 2, Task 9c, fix round 1). PYJSON is that
 script's output, whose docstring states the tree form of a catalog; each case's catalog is built in memory
 (records with _unsavedWithState:, a PBDictionary, PBTuple, PBFrozenList, PBFrozenDict, the scalars through
 PBNotation build:) and read with PBCatalogItems moduleItemsOf:. OUT is {'cases': [{name, answer}]}, the answer
 in the same form as proto_db's: {'modules': {name: PBCatalogItems describe: item}} or {'refused': {error,
 text}}, the error class in proto_db's name. Prints 'st rc6 catalog items ok'."
Import from: 'protobase'.

| json args cases build errorOf out |
json := (Import from: 'json') JSON.
args := Smalltalk arguments.
args size = 2 ifFalse: [
  'usage: _st_rc6_catalog_items.st <py.json> <out.json>' displayNl.
  Smalltalk exit: 2].
cases := (json parse: (args at: 1) asFileReference contents) at: 'cases'.

build := nil.
build := [:tree |
  (tree includesKey: 'rec')
    ifTrue: [(PBTypeRegistry classForTag: 'proto_db.catalog.' , (tree at: 'rec')) _unsavedWithState:
      (PBFrozenDict withAssociations: ((tree at: 'fields') asArray collect: [:pair |
        (pair at: 1) -> (build value: (pair at: 2))]))]
    ifFalse: [(tree includesKey: 'dict')
      ifTrue: [| d | d := PBDictionary new.
        (tree at: 'dict') do: [:pair | d := d setAt: (pair at: 1) value: (build value: (pair at: 2))]. d]
      ifFalse: [(tree includesKey: 'tuple')
        ifTrue: [PBTuple withAll: ((tree at: 'tuple') asArray collect: [:each | build value: each])]
        ifFalse: [(tree includesKey: 'list')
          ifTrue: [PBFrozenList withAll: ((tree at: 'list') asArray collect: [:each | build value: each])]
          ifFalse: [(tree includesKey: 'map')
            ifTrue: [PBFrozenDict withAssociations: ((tree at: 'map') asArray collect: [:pair |
              (build value: (pair at: 1)) -> (build value: (pair at: 2))])]
            ifFalse: [PBNotation build: tree]]]]]].

errorOf := [:e |
  | d |
  d := Dictionary new.
  d at: 'error' put: ((e isKindOf: PBValidationError) ifTrue: ['ProtoValidationError'] ifFalse: [
    (e isKindOf: PBCorruptionError) ifTrue: ['ProtoCorruptionError'] ifFalse: [
    (e isKindOf: PBNotSupportedError) ifTrue: ['ProtoNotSupportedError'] ifFalse: [
    (e isKindOf: PBUserError) ifTrue: ['ProtoUserError'] ifFalse: [e class name asString]]]]).
  d at: 'text' put: e messageText.
  d].

out := OrderedCollection new.
cases do: [:case |
  | entry |
  entry := Dictionary new.
  entry at: 'name' put: (case at: 'name').
  entry at: 'answer' put: ([
      | items described |
      items := PBCatalogItems moduleItemsOf: (build value: (case at: 'catalog')).
      described := Dictionary new.
      items keysAndValuesDo: [:name :item | described at: name put: (PBCatalogItems describe: item)].
      Dictionary new at: 'modules' put: described; yourself]
    on: PBDBError do: [:e | e return: (Dictionary new at: 'refused' put: (errorOf value: e); yourself)]).
  out add: entry].
(args at: 2) asFileReference contents:
  (PBNotation jsonText: (Dictionary new at: 'cases' put: out asArray; yourself)) , (String with: Character lf).
'st rc6 catalog items ok' displayNl.
