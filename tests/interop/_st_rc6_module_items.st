"_st_rc6_module_items.st SPACE OUT: protoBaseST's catalog Module items of one space of the rc6 corpus, stored and
 from code (a helper of rc6_corpus_module_items.sh, never run as a test; plan phase 2, Tasks 9c and 9d). OUT has the
 format of py_rc6_module_items.py, whose docstring states it, for the newest version of each database whose roots
 hold __semanticCatalog or that lists modules, read through a snapshot:
   - stored (only with a catalog): {'modules': ...}, PBCatalogItems moduleItemsIn: of the snapshot, or
     {'refused': {error, text}};
   - code_from and code: PBCatalogItems moduleItem:in: of each module of the version's list over the snapshot's
     registry ('listed'), or, for a version that lists no module, of each module of the catalog's module_set
     (PBCatalogItems moduleSetIn:) over PBRegistry build:from: of the space's module directory ('catalog'); or
     the refusal;
   - matches (only when both are modules): PBCatalogItems stored:matches: of each stored module, false when the
     code has no such module.
 Each item is described by PBCatalogItems describe: (PBNotation's JSON form: a Dictionary is a map, an Array a
 list); a refusal's class is written in proto_db's name (PBValidationError -> ProtoValidationError,
 PBCorruptionError -> ProtoCorruptionError, PBNotSupportedError -> ProtoNotSupportedError, PBUserError ->
 ProtoUserError). The space is opened with PBObjectSpace storage:, so its directory is the image's: base, the
 registry fixture (conformance.base, conformance.sales) and the catalog fixture (conformance.catalog_base,
 conformance.catalog_sales) and the module files src/protobase/modules/erp_*.st of the ten erp_* modules the
 corpus lists (Task 11; not erp_positive nor erp_regions_required) and src/protobase/modules/acme_sales.st and
 acme_delivery.st (Task 12) and examples/model/_erp_python_rule.st (phase 3, Task 7; decision P3-11), the modules
 py_rc6_module_items.py holds. Prints 'st rc6 module items ok'."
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
Import from: 'library_model'.
Import from: 'erp_priced'.

| args errorOf refused described codeOf result out space |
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
refused := [:e | Dictionary new at: 'refused' put: (errorOf value: e); yourself].
"{'modules': name -> item} described, or a refusal as is."
described := [:answer |
  (answer includesKey: 'modules')
    ifTrue: [
      | d |
      d := Dictionary new.
      (answer at: 'modules') keysAndValuesDo: [:name :item | d at: name put: (PBCatalogItems describe: item)].
      Dictionary new at: 'modules' put: d; yourself]
    ifFalse: [answer]].
"The code items of aNames over the registry aBlock answers, or the refusal."
codeOf := [:aBlock :aNames |
  [| registry items |
    registry := aBlock value.
    items := Dictionary new.
    aNames do: [:name | items at: name put: (PBCatalogItems moduleItem: name in: registry)].
    Dictionary new at: 'modules' put: items; yourself]
    on: PBDBError do: [:e | e return: (refused value: e)]].

result := Dictionary new.
out := Dictionary new.
result at: 'databases' put: out.
space := PBObjectSpace storage: (PBFileStorage path: (args at: 1)).
[space listDatabases do: [:dbName |
  | db snap listed hasCatalog entry stored moduleSet code |
  db := space openDatabase: dbName.
  snap := db snapshotAt: db history first.
  listed := snap getRootObject: PBRegistryRoots modulesRoot.
  listed := listed isNil ifTrue: [#()] ifFalse: [listed names asArray].
  hasCatalog := (snap getRootObject: '__semanticCatalog') notNil.
  (hasCatalog or: [listed notEmpty]) ifTrue: [
    entry := Dictionary new.
    out at: dbName put: entry.
    stored := nil.
    moduleSet := nil.
    hasCatalog ifTrue: [
      stored := [| s |
          s := Dictionary new at: 'modules' put: (PBCatalogItems moduleItemsIn: snap); yourself.
          moduleSet := PBCatalogItems moduleSetIn: snap.
          s]
        on: PBDBError do: [:e | e return: (refused value: e)].
      entry at: 'stored' put: (described value: stored)].
    code := nil.
    listed notEmpty
      ifTrue: [
        entry at: 'code_from' put: 'listed'.
        code := codeOf value: [snap registry] value: listed]
      ifFalse: [
        moduleSet isNil ifFalse: [
          entry at: 'code_from' put: 'catalog'.
          code := codeOf value: [PBRegistry build: moduleSet from: space moduleDirectory] value: moduleSet]].
    code isNil ifFalse: [
      entry at: 'code' put: (described value: code).
      ((stored notNil and: [stored includesKey: 'modules']) and: [code includesKey: 'modules']) ifTrue: [
        | matches |
        matches := Dictionary new.
        (stored at: 'modules') keysAndValuesDo: [:name :item |
          matches at: name put: (((code at: 'modules') includesKey: name)
            and: [PBCatalogItems stored: item matches: ((code at: 'modules') at: name)])].
        entry at: 'matches' put: matches]]]]]
  ensure: [space close].
(args at: 2) asFileReference contents: (PBNotation jsonText: result) , (String with: Character lf).
'st rc6 module items ok' displayNl.
