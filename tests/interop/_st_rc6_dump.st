"_st_rc6_dump.st <directory> <out.json> [FORMAT3_ZONE_DATETIME]: protoBaseST's dump of one space of the
 rc6 corpus (a helper of rc6_corpus_dumps.sh, never run as a test). It opens the space through
 PBFileStorage, writes PBNotation dumpSpace:to: (the verifier's JSON: databases and opaque_types are
 what compare_dumps.py compares) and closes the space; it writes nothing to the space (the caller
 checks its bytes). Prints 'st rc6 dump ok'.

 With the rule FORMAT3_ZONE_DATETIME (docs/deviations.md, 'The rc6 read corpus'), a root whose
 description PBNotation refuses with PBNotSupportedError because it holds a format-3 zone datetime
 (design 4.3: its UTC instant needs the zone's rules) is written as {refused: <the error's text>};
 compare_dumps.py --allow FORMAT3_ZONE_DATETIME then requires Python's description of that root to hold
 an instant datetime in the zone the text names. Every other part of the dump is dumpSpace:to:'s."
Import from: 'protobase'.

| args space rule |
args := Smalltalk arguments.
(args size = 2 or: [args size = 3 and: [(args at: 3) = 'FORMAT3_ZONE_DATETIME']]) ifFalse: [
  'usage: _st_rc6_dump.st <directory> <out.json> [FORMAT3_ZONE_DATETIME]' displayNl.
  Smalltalk exit: 2].
rule := args size = 3.
space := PBObjectSpace storage: (PBFileStorage path: (args at: 1)).
[rule
  ifFalse: [PBNotation dumpSpace: space to: (args at: 2)]
  ifTrue: [
    | report walk databases |
    report := Dictionary new.
    walk := PBNotation _walk: space _currentSpaceRoot.
    report at: 'atoms' put: (walk at: 1); at: 'collections' put: (walk at: 2);
      at: 'opaque_types' put: (_PBNames sorted: (walk at: 3)).
    databases := Dictionary new.
    space listDatabases do: [:name |
      | db snap d |
      db := space openDatabase: name.
      snap := db snapshotAt: db history first.
      d := Dictionary new.
      d at: 'roots' put: (snap rootNames asArray collect: [:root |
          { root. [PBNotation describeObject: (snap getRootObject: root)]
            on: PBNotSupportedError
            do: [:e |
              | refusal |
              (e messageText includesSubstring: 'format-3 zone datetime') ifFalse: [e pass].
              refusal := Dictionary new.
              refusal at: 'refused' put: e messageText.
              refusal] }]);
        at: 'mutables' put: (PBNotation describeMutables: snap);
        at: 'indexes' put: (PBNotation describeIndexes: snap);
        at: 'origin' put: (PBNotation describeOrigin: snap).
      databases at: name put: d].
    report at: 'databases' put: databases.
    (args at: 2) asFileReference contents: (PBNotation jsonText: report) , (String with: Character lf)]]
  ensure: [space close].
'st rc6 dump ok' displayNl.
