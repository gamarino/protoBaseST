"_st_rc6_dump.st <directory> <out.json> [FORMAT3_ZONE_DATETIME]: protoBaseST's dump of one space of the
 rc6 corpus (a helper of rc6_corpus_dumps.sh, never run as a test). It opens the space through
 PBFileStorage, writes PBNotation dumpSpace:to: (the verifier's JSON: databases and opaque_types are
 what compare_dumps.py compares) and closes the space; it writes nothing to the space (the caller
 checks its bytes). Prints 'st rc6 dump ok'.

 With the rule FORMAT3_ZONE_DATETIME (docs/deviations.md, 'The rc6 read corpus'), the dump is
 dumpSpace:to:'s (the same walk, the same data types accumulated over the databases in order) but for
 one value: PBNotation refuses to describe a format-3 zone datetime (design 4.3: its UTC instant needs
 the zone's rules), so each one, wherever it is in a root or a cell, is written as the marker
 {format3_zone: [year, month, day, hour, minute, second, microsecond, fold, ['zone', key]]}, its stored
 wall clock, and everything around it is described as usual. compare_dumps.py --allow
 FORMAT3_ZONE_DATETIME converts each marker to its UTC instant and compares the rest exactly."
Import from: 'protobase'.

| args space rule describe |
args := Smalltalk arguments.
(args size = 2 or: [args size = 3 and: [(args at: 3) = 'FORMAT3_ZONE_DATETIME']]) ifFalse: [
  'usage: _st_rc6_dump.st <directory> <out.json> [FORMAT3_ZONE_DATETIME]' displayNl.
  Smalltalk exit: 2].
rule := args size = 3.
"PBNotation describeObject:dataTypes:, a format-3 zone datetime written as the marker."
describe := [:object :types |
  _PBValueFrame fold: object
    children: [:x | PBNotation _contentItemsOf: x]
    leaf: [:x |
      ((x isKindOf: DateTime) and: [x isLegacyZone])
        ifTrue: [
          | marker |
          marker := Dictionary new.
          marker at: 'format3_zone' put: ((PBNotation describe: x) at: 'datetime').
          marker]
        ifFalse: [PBNotation _describeContentLeaf: x]]
    node: [:x :results | PBNotation _contentNode: x results: results dataTypes: types]].
space := PBObjectSpace storage: (PBFileStorage path: (args at: 1)).
[rule
  ifFalse: [PBNotation dumpSpace: space to: (args at: 2)]
  ifTrue: [
    | report walk databases dataTypes |
    report := Dictionary new.
    walk := PBNotation _walk: space _currentSpaceRoot.
    report at: 'atoms' put: (walk at: 1); at: 'collections' put: (walk at: 2);
      at: 'opaque_types' put: (_PBNames sorted: (walk at: 3)).
    databases := Dictionary new.
    dataTypes := Set new.
    space listDatabases do: [:name |
      | db snap d |
      db := space openDatabase: name.
      snap := db snapshotAt: db history first.
      dataTypes addAll: (PBNotation dataTypesOf: snap).
      d := Dictionary new.
      d at: 'roots' put: (snap rootNames asArray collect: [:root |
          { root. describe value: (snap getRootObject: root) value: dataTypes }]);
        at: 'mutables' put: (snap mutableNames asArray collect: [:cell |
          { cell. describe value: (snap getMutable: cell) value: dataTypes }]);
        at: 'indexes' put: (PBNotation describeIndexes: snap);
        at: 'origin' put: (PBNotation describeOrigin: snap).
      databases at: name put: d].
    report at: 'databases' put: databases.
    (args at: 2) asFileReference contents: (PBNotation jsonText: report) , (String with: Character lf)]]
  ensure: [space close].
'st rc6 dump ok' displayNl.
