"_st_rc6_module_records.st OUT NAME...: protoBaseST's module records of registry modules installed over an empty
 database (a helper of rc6_module_records.sh, never run as a test; plan phase 2, Task 11). OUT has the format of
 py_rc6_module_records.py, whose docstring states it, one record per NAME, read from the image's directory
 (PBModuleDirectory image: base, the twelve erp_* module files and the two acme_* module files imported below):
   - install_plan: PBRegistry installPlanFor: NAME over: #() from: the directory (install_plan,
     registry.py:1190-1239), additions and introduced;
   - module_list: the module list an install writes, merged over a database that lists none (merged_module_list,
     registry.py:1141-1152: the additions the list lacks appended in their order, to a list that starts with base);
   - catalog: the catalog an install writes (transactions.py:3780-3781): an in-memory PBObject with parents
     { rn } for each introduced registry name rn, in the catalog's key order (by code point), each with its
     parents;
   - registry: PBRegistry build: of the list's names, its key, every extension (PBChainLink) in load order with
     each definition's kind (data, method, descriptor, or intent for a PBDefinition that isIntent), and parentsOf:
     of each registry name an extension extends, in the order of first extension;
   - catalog_module: PBCatalogItems describe: (PBCatalogItems moduleItem: NAME in: the registry).
 Nothing is written to a database (installing is phase 5). The helper keeps one private selector, PBRegistry
 _sortByCodePoint: (Python's sorted of str, the catalog's key order); everything else is public. Prints
 'st rc6 module records ok'."
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_labels'.
Import from: 'protobase/modules/erp_crm'.
Import from: 'protobase/modules/erp_forecast'.
Import from: 'protobase/modules/erp_rules'.
Import from: 'protobase/modules/erp_regions'.
Import from: 'protobase/modules/erp_regions_required'.
Import from: 'protobase/modules/erp_positive'.
Import from: 'protobase/modules/erp_positive_warned'.
Import from: 'protobase/modules/erp_pricing'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.

| args directory pairs merged kindOf recordOf result |
args := Smalltalk arguments.
args size >= 2 ifFalse: [
  'usage: _st_rc6_module_records.st <out.json> <module name>...' displayNl.
  Smalltalk exit: 2].
directory := PBModuleDirectory image.

"An Array of name -> depends as JSON pairs: { name. depends }."
pairs := [:anArray | anArray collect: [:each | { each key. Array withAll: each value }]].

"merged_module_list over aCurrent (an Array of name -> depends, base first) and anAdditions: the additions whose
 name the list lacks, appended in their order (the module list of a database that lists none is #())."
merged := [:aCurrent :anAdditions |
  | present out |
  present := (aCurrent collect: [:each | each key]) asSet.
  out := OrderedCollection withAll: aCurrent.
  anAdditions do: [:each | (present includes: each key) ifFalse: [present add: each key. out addLast: each]].
  out asArray].

kindOf := [:aDefinition |
  aDefinition isIntent ifTrue: ['intent'] ifFalse: [aDefinition kind asString]].

recordOf := [:aName |
  | plan additions introduced list registry catalog extensions parentsOf names record |
  plan := PBRegistry installPlanFor: aName over: #() from: directory.
  additions := plan at: 1.
  introduced := plan at: 2.
  list := merged value: #() value: additions.
  catalog := (PBRegistry _sortByCodePoint: introduced) collect: [:rn |
    | entry |
    entry := PBObject withAll: #() parents: { rn }.
    Dictionary new at: 'name' put: rn; at: 'parents' put: (Array withAll: entry parents); yourself].
  registry := PBRegistry build: (list collect: [:each | each key]) from: directory.
  extensions := registry extensions collect: [:link |
    | definitions |
    definitions := Dictionary new.
    link definitions do: [:each | definitions at: each key put: (kindOf value: each value)].
    Dictionary new
      at: 'registry_name' put: link registryName;
      at: 'module' put: link module;
      at: 'position' put: link position;
      at: 'definitions' put: definitions;
      yourself].
  names := OrderedCollection new.
  registry extensions do: [:link | (names includes: link registryName) ifFalse: [names addLast: link registryName]].
  parentsOf := Dictionary new.
  names do: [:rn | parentsOf at: rn put: (Array withAll: (registry parentsOf: rn))].
  record := Dictionary new.
  record at: 'install_plan' put: (Dictionary new
    at: 'additions' put: (pairs value: additions); at: 'introduced' put: (Array withAll: introduced); yourself).
  record at: 'module_list' put: (pairs value: list).
  record at: 'catalog' put: catalog.
  record at: 'registry' put: (Dictionary new
    at: 'key' put: (Array withAll: registry key);
    at: 'extensions' put: extensions;
    at: 'parents_of' put: parentsOf;
    yourself).
  record at: 'catalog_module' put: (PBCatalogItems describe: (PBCatalogItems moduleItem: aName in: registry)).
  record].

result := Dictionary new.
(args copyFrom: 2 to: args size) do: [:name | result at: name put: (recordOf value: name)].
(args at: 1) asFileReference contents: (PBNotation jsonText: result) , (String with: Character lf).
'st rc6 module records ok' displayNl.
