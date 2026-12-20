"EXPECT: rc6 catalog resolution ok (7 cases, 119 lookups)"
"The catalog resolution vectors of phase 2 (Task 9d, decision P2-15; proto_db v2.0.0rc6's answers, recorded from
 Python by tests/interop/py_rc6_catalog_resolution_vectors.py, whose docstring states the case format, and vendored
 by tests/conformance/fetch_catalog_resolution_vectors.sh with its pinned SHA-256): vectors-catalog-resolution/
 cases.json is checked against cases.sha256 and the pinned digest first.

 The registry modules are those of the catalog fixture (_rc6_catalog_fixture.st, the S1-D spelling of
 catalog_fixture.py at the tag) and conformance.catalog_extra, declared below as the recorder declares it: an
 extension of conformance.sales.Order whose Field state states no default and whose Field note is new. For each case
 an object is built in memory (PBObject withAll:parents:, its attributes str or int), the registry of the case's list
 is built (PBRegistry build:from:), and every recorded name is resolved (PBResolution resolve:in:registry:): the
 answer's position, kind, module, registry name, value (PBNotation describe:; none for a Computed or an Aggregate,
 which rc6 evaluates and protoBaseST refuses until phase 3; nil for a method and a miss) and descriptor class name
 must equal the vector's, exactly."
Import from: 'protobase'.
Import from: '_vectors'.
Import from: '_rc6_catalog_fixture'.

"catalog_extra, as py_rc6_catalog_resolution_vectors.py declares it (EXTRA)."
PBModule subclass: #ConformanceCatalogExtraModule.
ConformanceCatalogExtraModule class >> moduleName ^ 'conformance.catalog_extra'.
ConformanceCatalogExtraModule class >> depends ^ #('conformance.catalog_sales').
ConformanceCatalogExtraModule class >> extensions ^ { ConformanceCatalogExtraOrderNotes }.
PBExtension subclass: #ConformanceCatalogExtraOrderNotes.
ConformanceCatalogExtraOrderNotes class >> extends ^ 'conformance.sales.Order'.
ConformanceCatalogExtraOrderNotes class >> descriptors
  ^ { PBFieldDescriptor named: 'state' type: (PBEnum values: #('open' 'confirmed' 'cancelled')) with: { 'label' -> 'State' }.
      PBFieldDescriptor named: 'note' type: 'str' }.

| pinned bytes listed cases directory registries failures lookups valueOf answerOf |
pinned := '29fe398a13c5183cf8abe106c58dd70f89089f8ffa6015c0dede67731e813c49'.
bytes := 'vectors-catalog-resolution/cases.json' asFileReference binaryContents.
listed := 'vectors-catalog-resolution/cases.sha256' asFileReference contents copyFrom: 1 to: 64.
(bytes sha256 hex asLowercase = listed and: [listed = pinned]) ifFalse: [
  Error signal: 'vectors-catalog-resolution/cases.json does not match cases.sha256 and the pinned digest ' , pinned].
cases := Vectors json parse: 'vectors-catalog-resolution/cases.json' asFileReference contents.

directory := PBModuleDirectory modules: Rc6CatalogFixture moduleClasses , { ConformanceCatalogExtraModule }.
registries := Dictionary new.
failures := OrderedCollection new.
lookups := 0.

"An attribute's value from its notation (the recorder writes str and int only)."
valueOf := [:notation |
  (notation includesKey: 'str')
    ifTrue: [notation at: 'str']
    ifFalse: [(notation at: 'int') asInteger]].

"The answer of a resolution, in the recorder's form (py_rc6_resolution.answer)."
answerOf := [:r |
  | d |
  d := Dictionary new.
  d at: 'position' put: r position;
    at: 'kind' put: r kind asString;
    at: 'module' put: r module;
    at: 'registry_name' put: r registryName.
  r kind == #descriptor
    ifTrue: [
      d at: 'descriptor' put: r descriptor pythonName.
      r descriptor evaluates ifFalse: [d at: 'value' put: (PBNotation describe: r value)]]
    ifFalse: [
      d at: 'value' put: ((r kind == #own or: [r kind == #data]) ifTrue: [PBNotation describe: r value] ifFalse: [nil])].
  d].

cases do: [:case |
  | registry object |
  registry := registries at: (case at: 'list') printString ifAbsentPut: [
    PBRegistry build: (case at: 'list') asArray from: directory].
  object := PBObject
    withAll: ((case at: 'attrs') collect: [:pair | (pair at: 1) -> (valueOf value: (pair at: 2))]) asArray
    parents: (case at: 'parents') asArray.
  (case at: 'lookups') do: [:expected |
    | name actual wanted |
    lookups := lookups + 1.
    name := expected at: 'name'.
    wanted := Dictionary new.
    expected keysAndValuesDo: [:k :v | k = 'name' ifFalse: [wanted at: k put: v]].
    actual := [answerOf value: (PBResolution resolve: name in: object registry: registry)]
      on: PBDBError do: [:e | e return: (Dictionary new at: 'error' put: e class name asString; at: 'text' put: e messageText; yourself)].
    actual = wanted ifFalse: [
      failures add: (case at: 'id') , ' ' , name , ': ' , actual printString , ', the vector says ' , wanted printString]]].

failures isEmpty ifFalse: [
  failures do: [:each | each displayNl].
  Error signal: failures size printString , ' catalog resolution lookups differ from rc6'].
('rc6 catalog resolution ok (' , cases size printString , ' cases, ' , lookups printString , ' lookups)') displayNl.
