"_st_rc6_resolution.st PYJSON SPACE OUT: protoBaseST's resolution over one space of the rc6 corpus (a helper
 of rc6_corpus_resolution.sh, never run as a test; plan phase 2, Task 7). PYJSON is py_rc6_resolution.py's
 answer for the same space, whose docstring states the format; OUT is written in that format, with one more
 key, 'directory': the names of the modules this side's directory declares (the harness checks them against
 rc6_corpus_modules.tsv).

 The modules: Rc6RegistryFixture directory (tests/conformance/_rc6_registry_fixture.st), the declarations
 of this phase as data: base (preflight ruling R2), conformance.base and conformance.sales. Task 9 replaces
 registryFrom: with the snapshot's own registry (PBModuleDirectory image), and Tasks 11 and 12 add the
 erp_* and acme_* modules.

 For each database, the newest version, read through a snapshot only:
   - list: PBRegistryRoots listedModulesIn: of the version's roots (base first);
   - registry: the key of registryFrom:, null when the version lists no module, or the error;
   - objects: every atom with persisted parents reachable from the roots and the mutables (PBNotation's
     content walk: attributes, persisted parents, collection contents; each atom once by pointer), by oid
     in hex. For each one, its linearization and the answer for each name: the names Python lists for
     that oid, every definition name of this side's registry and zz_missing (an object Python does not
     list adds its own attribute names and those of its persisted parents, so that it is reported).

 The registry is asked for where proto_db's resolution asks for it (resolution.py _entry_and_registry,
 decision P2-2): a lookup that hits an own attribute never needs it; otherwise it is needed when a
 persisted parent is a registry name or when the linearization computed without a registry holds a
 registry name. Its refusal is then the answer (PBNotSupportedError 'Database <db> lists modules this
 process cannot load: ...'). The error classes are written in proto_db's names: PBValidationError ->
 ProtoValidationError, PBCorruptionError -> ProtoCorruptionError, PBNotSupportedError ->
 ProtoNotSupportedError, PBUserError -> ProtoUserError. Prints 'st rc6 resolution ok'.

 Private selectors this helper uses, to be replaced when Task 9 brings the snapshot's own registry (the
 registryFor block then goes): PBResolution _probe:name:, _absent, _parentsOf:, _isName:; PBAtom
 _persistedParents; PBNotation _contentItemsOf:; _PBVersionView _root."
Import from: 'protobase'.
Import from: '_rc6_registry_fixture'.

| json args py space directory out errorOf isName nodeOf parented ownNames definitionNames registryFor answer
  hitOf result |
json := (Import from: 'json') JSON.
args := Smalltalk arguments.
args size = 3 ifFalse: [
  'usage: _st_rc6_resolution.st <py.json> <directory> <out.json>' displayNl.
  Smalltalk exit: 2].
py := (json parse: (args at: 1) asFileReference contents) at: 'databases'.
directory := Rc6RegistryFixture directory.

errorOf := [:e |
  | d |
  d := Dictionary new.
  d at: 'error' put: ((e isKindOf: PBValidationError) ifTrue: ['ProtoValidationError'] ifFalse: [
    (e isKindOf: PBCorruptionError) ifTrue: ['ProtoCorruptionError'] ifFalse: [
    (e isKindOf: PBNotSupportedError) ifTrue: ['ProtoNotSupportedError'] ifFalse: [
    (e isKindOf: PBUserError) ifTrue: ['ProtoUserError'] ifFalse: [e class name asString]]]]).
  d at: 'text' put: e messageText.
  d].
isName := [:node | PBResolution _isName: node].
nodeOf := [:node |
  | d |
  d := Dictionary new.
  (isName value: node)
    ifTrue: [d at: 'name' put: node]
    ifFalse: [d at: 'oid' put: node oid hex asLowercase].
  d].

"oid hex -> atom: the atoms with persisted parents reachable from the roots and mutables of aSnapshot."
parented := [:snap |
  | found seen stack |
  found := Dictionary new.
  seen := Set new.
  stack := OrderedCollection new.
  snap rootNames reverseDo: [:name | stack addLast: (snap getRootObject: name)].
  snap mutableNames reverseDo: [:name | stack addLast: (snap getMutable: name)].
  [stack notEmpty] whileTrue: [
    | value visit |
    value := stack removeLast.
    visit := true.
    (value isKindOf: PBAtom) ifTrue: [
      (seen includes: value pointer)
        ifTrue: [visit := false]
        ifFalse: [
          seen add: value pointer.
          value _persistedParents isNil ifFalse: [
            | oid |
            oid := value oid hex asLowercase.
            ((found includesKey: oid) and: [(found at: oid) pointer ~= value pointer]) ifTrue: [
              Error signal: 'two records of the oid ' , oid , ' are reachable'].
            found at: oid put: value]]].
    visit ifTrue: [
      | items |
      items := PBNotation _contentItemsOf: value.
      items isNil ifFalse: [items reverseDo: [:each | stack addLast: each]]]].
  found].

"The own attribute names of anAtom and of every atom among its persisted parents, transitively."
ownNames := [:anAtom |
  | names seen stack |
  names := Set new.
  seen := Set new.
  stack := OrderedCollection with: anAtom.
  [stack notEmpty] whileTrue: [
    | node |
    node := stack removeLast.
    ((node isKindOf: PBAtom) and: [(seen includes: node pointer) not]) ifTrue: [
      seen add: node pointer.
      names addAll: node state keys.
      stack addAll: (PBResolution _parentsOf: node)]].
  names].

definitionNames := [:aRegistry |
  | names |
  names := Set new.
  aRegistry isNil ifFalse: [
    aRegistry extensions do: [:link | link definitions do: [:each | names add: each key]]].
  names].

"The registry a resolution over anAtom needs from aSnapshot, or nil (resolution.py _entry_and_registry)."
registryFor := [:snap :anAtom |
  | needs |
  needs := ((PBResolution _parentsOf: anAtom) detect: [:each | isName value: each] ifNone: [nil]) notNil.
  needs ifFalse: [
    needs := ((PBResolution linearize: anAtom registry: nil) allButFirst
      detect: [:each | isName value: each] ifNone: [nil]) notNil].
  needs ifTrue: [snap registryFrom: directory] ifFalse: [nil]].

hitOf := [:r |
  | d |
  d := Dictionary new.
  d at: 'position' put: r position;
    at: 'kind' put: r kind asString;
    at: 'value' put: ((r kind == #own or: [r kind == #data]) ifTrue: [PBNotation describe: r value] ifFalse: [nil]);
    at: 'module' put: r module;
    at: 'registry_name' put: r registryName.
  d].

answer := [:snap :anAtom :aName |
  [| registry |
    registry := (PBResolution _probe: anAtom name: aName) == PBResolution _absent
      ifTrue: [registryFor value: snap value: anAtom]
      ifFalse: [nil].
    hitOf value: (PBResolution resolve: aName in: anAtom registry: registry)]
    on: PBDBError do: [:e | e return: (errorOf value: e)]].

result := Dictionary new.
result at: 'directory' put: directory names asArray.
out := Dictionary new.
result at: 'databases' put: out.
space := PBObjectSpace storage: (PBFileStorage path: (args at: 2)).
[space listDatabases do: [:dbName |
  | db snap entry registry objects pyObjects |
  db := space openDatabase: dbName.
  snap := db snapshotAt: db history first.
  entry := Dictionary new.
  out at: dbName put: entry.
  entry at: 'list' put: (PBRegistryRoots listedModulesIn: snap _root objects) asArray.
  registry := nil.
  entry at: 'registry' put: ([| built |
      built := snap registryFrom: directory.
      built isNil ifTrue: [nil] ifFalse: [
        registry := built.
        Dictionary new at: 'key' put: built key; yourself]]
    on: PBDBError do: [:e | e return: (errorOf value: e)]).
  pyObjects := ((py at: dbName ifAbsent: [Dictionary new]) at: 'objects' ifAbsent: [nil]) ifNil: [Dictionary new].
  objects := Dictionary new.
  entry at: 'objects' put: objects.
  (parented value: snap) keysAndValuesDo: [:oid :anAtom |
    | o names answers |
    o := Dictionary new.
    objects at: oid put: o.
    o at: 'linearization' put: ([((PBResolution linearize: anAtom registry: (registryFor value: snap value: anAtom))
        collect: [:node | nodeOf value: node]) asArray]
      on: PBDBError do: [:e | e return: (errorOf value: e)]).
    names := Set new.
    (pyObjects includesKey: oid)
      ifTrue: [names addAll: ((pyObjects at: oid) at: 'names') keys]
      ifFalse: [names addAll: (ownNames value: anAtom)].
    names addAll: (definitionNames value: registry).
    names add: 'zz_missing'.
    answers := Dictionary new.
    names do: [:name | answers at: name put: (answer value: snap value: anAtom value: name)].
    o at: 'names' put: answers]]]
  ensure: [space close].
(args at: 3) asFileReference contents: (PBNotation jsonText: result) , (String with: Character lf).
'st rc6 resolution ok' displayNl.
