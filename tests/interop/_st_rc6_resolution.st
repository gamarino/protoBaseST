"_st_rc6_resolution.st PYJSON SPACE OUT: protoBaseST's resolution over one space of the rc6 corpus (a helper
 of rc6_corpus_resolution.sh, never run as a test; plan phase 2, Tasks 7 and 9). PYJSON is py_rc6_resolution.py's
 answer for the same space, whose docstring states the format; OUT is written in that format, with one more
 key, 'directory': the names of the modules this side's directory declares (the harness checks them against
 rc6_corpus_modules.tsv).

 The modules: the space is opened with PBObjectSpace storage:, so its directory is the image's
 (PBModuleDirectory image): every PBModule subclass this program loaded, here the module classes of
 src/protobase/modules/base.st (base, plan Task 10), tests/conformance/_rc6_registry_fixture.st
 (conformance.base and conformance.sales) and tests/conformance/_rc6_catalog_fixture.st (conformance.catalog_base
 and conformance.catalog_sales, Task 9d) and the module files src/protobase/modules/erp_*.st of the ten erp_*
 modules the corpus lists (Task 11; erp_positive and erp_regions_required, which no corpus space lists, are not
 loaded: the directory declares exactly the TSV's 'smalltalk' modules), and the module files
 src/protobase/modules/acme_sales.st and acme_delivery.st of the kit's two modules (Task 12), and
 examples/model/_erp_python_rule.st, the module erp_python_rule of the model track's database of a computed value
 defined in Python (phase 3, Task 7; decision P3-11), and the test fixtures tests/fixtures/modules/library_model.st
 and erp_priced.st, the two modules chapter scripts declare inside the script (gate answer Q4, decision P3-30;
 since phase 3 Task 22 the proto_db side imports their rc6 texts, py_rc6_chapter_modules.py). Given a fourth
 argument, 'withheld', the helper loads neither fixture: rc6_corpus_resolution.sh resolves one space that way, with
 library_model 'none' on the proto_db side too, for the tamper cases of the rule MISSING_MODULE.

 A descriptor hit (Task 9d; PBResolved kind #descriptor) adds 'descriptor', the descriptor's class in proto_db's
 name (Field, Computed, Aggregate, Relation, Role, RelationTo), and 'value', the value the lookup answers (a
 Field's default, nil at the first Field passed over when no older declaration states one, nil for an end, and
 since phase 3 Task 12b a computed's or an aggregate's value, its expression evaluated with the snapshot's cells:
 decision P3-20; an evaluation that is refused makes the answer the refusal, a computed value defined in Python
 among them, P3-4).

 For each database, the newest version, read through a snapshot only:
   - list: the module names of the version's __currentModules root (PBModuleList >> names, base first);
   - registry: the key of the snapshot's own registry (PBSnapshot >> registry), null when the version lists
     no module, or the error;
   - objects: every atom with persisted parents reachable from the roots and the mutables (PBNotation's
     content walk: attributes, persisted parents, collection contents; each atom once by pointer), by oid
     in hex. For each one, its linearization and the answer for each name, through the object view
     (aSnapshot view: anAtom, then linearization and resolve:): the names Python lists for that oid, every
     definition name of this side's registry and zz_missing (an object Python does not list adds its own
     attribute names and those of its persisted parents, so that it is reported).

   - entities (phase 3, Task 12a): every mutable cell's record of a type of the version's verified catalog,
     resolved with its implicit parents (PBEntityReader implicitParentsOf:, PBResolution
     resolve:in:registry:implicit:, the implicit parents given as a PBReadContext that reads the snapshot's cells),
     over its own names, every definition name and zz_missing; entity_reader is null, or the refusal of the
     session's catalog (then no record is listed).
 The view asks the snapshot for its registry only when a lookup needs it (decision P2-2; resolution.py
 _entry_and_registry): this helper does not decide it, so the refusal's timing is the library's. A refusal
 is then the answer (PBNotSupportedError 'Database <db> lists modules this process cannot load: ...'). The
 error classes are written in proto_db's names: PBValidationError -> ProtoValidationError,
 PBCorruptionError -> ProtoCorruptionError, PBNotSupportedError -> ProtoNotSupportedError, PBUserError ->
 ProtoUserError. Prints 'st rc6 resolution ok'.

 Every resolution answer goes through public selectors (registry, view:, linearization, resolve:). The walk
 that finds the parented atoms keeps two private selectors, as _st_rc6_dump.st does: PBNotation
 _contentItemsOf: and PBAtom _persistedParents."
Import from: 'protobase'.
Import from: '_rc6_registry_fixture'.
Import from: '_rc6_catalog_fixture'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_labels'.
Import from: 'protobase/modules/erp_crm'.
Import from: 'protobase/modules/erp_forecast'.
Import from: 'protobase/modules/erp_rules'.
Import from: 'protobase/modules/erp_regions'.
Import from: 'protobase/modules/erp_positive_warned'.
Import from: 'protobase/modules/erp_pricing'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.
Import from: '_erp_python_rule'.
"The fourth argument 'withheld' leaves the two chapter fixtures out (rc6_corpus_resolution.sh's refused pair)."
(Smalltalk arguments size = 4 and: [(Smalltalk arguments at: 4) = 'withheld']) ifFalse: [
  Import from: 'library_model'.
  Import from: 'erp_priced'].

| json args py space out errorOf isName nodeOf parented ownNames definitionNames answer hitOf result entityOf registryOf declaredTypes |
json := (Import from: 'json') JSON.
args := Smalltalk arguments.
(args size = 3 or: [args size = 4 and: [(args at: 4) = 'withheld']]) ifFalse: [
  'usage: _st_rc6_resolution.st <py.json> <directory> <out.json> [withheld]' displayNl.
  Smalltalk exit: 2].
py := (json parse: (args at: 1) asFileReference contents) at: 'databases'.

errorOf := [:e |
  | d |
  d := Dictionary new.
  d at: 'error' put: ((e isKindOf: PBValidationError) ifTrue: ['ProtoValidationError'] ifFalse: [
    (e isKindOf: PBCorruptionError) ifTrue: ['ProtoCorruptionError'] ifFalse: [
    (e isKindOf: PBNotSupportedError) ifTrue: ['ProtoNotSupportedError'] ifFalse: [
    (e isKindOf: PBUserError) ifTrue: ['ProtoUserError'] ifFalse: [e class name asString]]]]).
  d at: 'text' put: e messageText.
  d].
isName := [:node | node isString and: [node isSymbol not]].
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
      stack addAll: (node _persistedParents ifNil: [#()]) asArray]].
  names].

definitionNames := [:aRegistry |
  | names |
  names := Set new.
  aRegistry isNil ifFalse: [
    aRegistry extensions do: [:link | link definitions do: [:each | names add: each key]]].
  names].

hitOf := [:r |
  | d |
  d := Dictionary new.
  d at: 'position' put: r position;
    at: 'kind' put: r kind asString;
    at: 'module' put: r module;
    at: 'registry_name' put: r registryName.
  r kind == #descriptor
    ifTrue: [
      d at: 'descriptor' put: r descriptor pythonName.
      d at: 'value' put: (PBNotation describe: r value)]
    ifFalse: [
      d at: 'value' put: ((r kind == #own or: [r kind == #data]) ifTrue: [PBNotation describe: r value] ifFalse: [nil])].
  d].

answer := [:snap :anAtom :aName |
  [hitOf value: ((snap view: anAtom) resolve: aName)]
    on: PBDBError do: [:e | e return: (errorOf value: e)]].

"Lists in aDictionary, by cell name, every mutable cell's record of aSnapshot that anImplicitBlock gives implicit
 parents: its linearization and its answers, resolved with them; aRegistryBlock is asked for the registry only by a
 lookup past the record's own attributes."
entityOf := [:aSnapshot :aDictionary :anImplicitBlock :aRegistryBlock |
  aSnapshot mutableNames do: [:cell |
    | record |
    record := aSnapshot getMutable: cell.
    (anImplicitBlock value: record) isNil ifFalse: [
      | o names answers |
      o := Dictionary new.
      aDictionary at: cell put: o.
      o at: 'linearization' put: ([((PBResolution linearize: record registry: aRegistryBlock value
            implicit: anImplicitBlock) collect: [:node | nodeOf value: node]) asArray]
        on: PBDBError do: [:e | e return: (errorOf value: e)]).
      names := Set new.
      names addAll: (ownNames value: record).
      names addAll: (definitionNames value: registryOf).
      names add: 'zz_missing'.
      answers := Dictionary new.
      names do: [:name |
        answers at: name put: ([hitOf value: (PBResolution resolve: name in: record
            registry: ((PBResolution _probe: record name: name) == PBResolution _absent
              ifTrue: [aRegistryBlock value] ifFalse: [nil])
            implicit: anImplicitBlock)]
          on: PBDBError do: [:e | e return: (errorOf value: e)])].
      o at: 'names' put: answers]]].
"The type names the module classes of this image declare (an extension class's typeName)."
declaredTypes := Set new.
PBModule allSubclasses do: [:module |
  (module respondsTo: #extensions) ifTrue: [
    module extensions do: [:extension |
      ((extension respondsTo: #typeName) and: [extension typeName notNil]) ifTrue: [declaredTypes add: extension typeName]]]].
result := Dictionary new.
out := Dictionary new.
result at: 'databases' put: out.
space := PBObjectSpace storage: (PBFileStorage path: (args at: 2)).
result at: 'directory' put: space moduleDirectory names asArray.
[space listDatabases do: [:dbName |
  | db snap entry registry objects pyObjects listed entities |
  db := space openDatabase: dbName.
  snap := db snapshotAt: db history first.
  entry := Dictionary new.
  out at: dbName put: entry.
  listed := snap getRootObject: PBRegistryRoots modulesRoot.
  entry at: 'list' put: (listed isNil ifTrue: [#()] ifFalse: [listed names asArray]).
  registry := nil.
  entry at: 'registry' put: ([| built |
      built := snap registry.
      built isNil ifTrue: [nil] ifFalse: [
        registry := built.
        Dictionary new at: 'key' put: built key; yourself]]
    on: PBDBError do: [:e | e return: (errorOf value: e)]).
  registryOf := registry.
  pyObjects := ((py at: dbName ifAbsent: [Dictionary new]) at: 'objects' ifAbsent: [nil]) ifNil: [Dictionary new].
  objects := Dictionary new.
  entry at: 'objects' put: objects.
  (parented value: snap) keysAndValuesDo: [:oid :anAtom |
    | o names answers |
    o := Dictionary new.
    objects at: oid put: o.
    o at: 'linearization' put: ([((snap view: anAtom) linearization collect: [:node | nodeOf value: node]) asArray]
      on: PBDBError do: [:e | e return: (errorOf value: e)]).
    names := Set new.
    (pyObjects includesKey: oid)
      ifTrue: [names addAll: ((pyObjects at: oid) at: 'names') keys]
      ifFalse: [names addAll: (ownNames value: anAtom)].
    names addAll: (definitionNames value: registry).
    names add: 'zz_missing'.
    answers := Dictionary new.
    names do: [:name | answers at: name put: (answer value: snap value: anAtom value: name)].
    o at: 'names' put: answers].
  "The entity records (phase 3, Task 12a): the record of every mutable cell that is a record of a type of the
   version's verified catalog, resolved with the implicit parents the semantic session gives it (PBEntityReader
   implicitParentsOf:); entity_reader is null. When the session's catalog cannot be read, entity_reader holds the
   refusal, and every mutable cell's record of a type a module of this image declares (declaredTypes: the types
   whose classes rc6's process imports, the TSV's 'smalltalk' modules) is listed with its type name as its
   implicit parent
   (rc6 decodes an instance of a code class whatever its catalog), each lookup past its own attributes asking the
   snapshot for its registry, so that it is refused as the version's registry is (decision P2-2)."
  entities := Dictionary new.
  entry at: 'entities' put: entities.
  entry at: 'entity_reader' put: ([| reader schema |
      reader := PBEntityReader on: snap semanticSession.
      schema := reader schema.
      entityOf value: snap value: entities
        value: (PBReadContext implicit: [:record | reader implicitParentsOf: record in: schema] source: snap)
        value: [schema registry].
      nil]
    on: PBDBError do: [:e |
      entityOf value: snap value: entities
        value: (PBReadContext
          implicit: [:record | ((record isClassObject not and: [record isKindOf: PBOpaqueAtom])
              and: [declaredTypes includes: record typeName])
            ifTrue: [{ record typeName }] ifFalse: [nil]]
          source: snap)
        value: [snap registry].
      e return: (errorOf value: e)])]]
  ensure: [space close].
(args at: 3) asFileReference contents: (PBNotation jsonText: result) , (String with: Character lf).
'st rc6 resolution ok' displayNl.
