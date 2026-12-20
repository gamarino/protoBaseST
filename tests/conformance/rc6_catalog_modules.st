"EXPECT: rc6 catalog modules ok (21 checks)"
"The stored Module items of the catalog_database section of the rc6 vectors (plan phase 2, Task 9c; decision
 P2-16): on a copy of the space, PBCatalogItems moduleItemsIn: of a snapshot of each version that holds
 __semanticCatalog (versions 3 and 2: the later commit adds an __intentLog only) equals the 'modules' of
 catalog_model.json, the model the vector's catalog was written from. Checked while planning with rc6 in its
 venv: catalog/model.py from_atoms over the same records answers exactly those modules. The items are compared
 as plain JSON values: a Dictionary is a JSON object, an Array, a PBTuple and a PBFrozenList a JSON array.
 Versions 1 and 0 hold no catalog and answer nil. catalog_model.json is the file rc6_vectors_listed.st pins;
 its digest is checked again here.

 The code side (plan phase 2, Task 9d): the vector's catalog was written from the modules of proto_db's
 tests/conformance/catalog_fixture.py, whose Smalltalk versions are _rc6_catalog_fixture.st (spelling S1-D).
 PBCatalogItems moduleItem:in: of each of the three modules, in the registry of base, conformance.catalog_base
 and conformance.catalog_sales, equals the module's item in catalog_model.json (proto_db's module_contributions
 over the same declarations wrote it: compose.py:395-414); the stored item of the newest version matches it
 (PBCatalogItems stored:matches:, store.py:568-579), and an item whose elements are in another order (the
 order's, reversed) does not (Review Focus 8). The space copy is deleted in an ensure:."
Import from: 'protobase'.
Import from: '_vectors'.
Import from: '_rc6_catalog_fixture'.

(Vectors edition: 'rc6') edition.

| model plain checks failures check dir space db items registry reordered order newest |
checks := 0.
failures := OrderedCollection new.
check := [:what :actual :expected |
  checks := checks + 1.
  actual = expected ifFalse: [
    failures add: what , ' is ' , actual printString , ', catalog_model.json says ' , expected printString]].

check value: 'the digest of catalog_model.json'
  value: 'rc6/catalog_model.json' asFileReference binaryContents sha256 hex asLowercase
  value: '90fa8f2325e5f9eebef7a846ec478c3641473d91000c49438fcb5d48636889b0'.
model := Vectors json parse: 'rc6/catalog_model.json' asFileReference contents.

"aValue as a plain JSON value: Dictionaries and PBFrozenDicts as Dictionaries, every other collection but a
 String as an Array, each value converted the same way."
plain := nil.
plain := [:aValue |
  (aValue isKindOf: Dictionary)
    ifTrue: [| d | d := Dictionary new. aValue keysAndValuesDo: [:k :v | d at: k put: (plain value: v)]. d]
    ifFalse: [(aValue isKindOf: PBFrozenDict)
      ifTrue: [| d | d := Dictionary new. aValue keysAndValuesDo: [:k :v | d at: k put: (plain value: v)]. d]
      ifFalse: [((aValue isString not and: [aValue isKindOf: SequenceableCollection])
          or: [(aValue isKindOf: PBTuple) or: [aValue isKindOf: PBFrozenList]])
        ifTrue: [aValue asArray collect: [:each | plain value: each]]
        ifFalse: [aValue]]]].

dir := Vectors copySpace: 'catalog_database'.
[space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space openDatabase: 'db'.
check value: 'the versions' value: (db history collect: [:e | e version]) asArray value: #(3 2 1 0).
db history do: [:entry |
  items := PBCatalogItems moduleItemsIn: (db snapshotAt: entry).
  entry version >= 2
    ifTrue: [
      check value: 'the module names of version ' , entry version printString
        value: (_PBNames sorted: items keys) value: (_PBNames sorted: (model at: 'modules') keys).
      (_PBNames sorted: items keys) do: [:name |
        check value: 'the item of ' , name , ' in version ' , entry version printString
          value: (plain value: (items at: name)) value: (plain value: ((model at: 'modules') at: name))]]
    ifFalse: [check value: 'the items of version ' , entry version printString value: items value: nil]].

"--- the code side (Task 9d) ---"
newest := PBCatalogItems moduleItemsIn: (db snapshotAt: db history first).
registry := Rc6CatalogFixture registry.
check value: 'the registry of the catalog fixture' value: registry key
  value: #('base' 'conformance.catalog_base' 'conformance.catalog_sales').
#('base' 'conformance.catalog_base' 'conformance.catalog_sales') do: [:name |
  | code |
  code := PBCatalogItems moduleItem: name in: registry.
  check value: 'the code item of ' , name value: (plain value: code) value: (plain value: ((model at: 'modules') at: name)).
  check value: 'the stored item of ' , name , ' matches the code item'
    value: (PBCatalogItems stored: (newest at: name) matches: code) value: true].
reordered := PBCatalogItems moduleItem: 'conformance.catalog_sales' in: registry.
order := (reordered at: 'extensions') detect: [:each | (each at: 'extends') = 'conformance.sales.Order'].
order at: 'elements' put: (order at: 'elements') reversed.
check value: 'an item whose elements are in another order matches'
  value: (PBCatalogItems stored: (newest at: 'conformance.catalog_sales') matches: reordered) value: false.
check value: 'a module the registry does not contain'
  value: ([PBCatalogItems moduleItem: 'conformance.sales' in: registry. 'no error'] on: PBValidationError do: [:e | e messageText])
  value: 'Semantic composition: the registry [''base'', ''conformance.catalog_base'', ''conformance.catalog_sales''] does not contain the module ''conformance.sales'''.
space close]
  ensure: [dir deleteAll].
failures do: [:each | ('FAIL ' , each) displayNl].
failures isEmpty
  ifTrue: [('rc6 catalog modules ok (' , checks printString , ' checks)') displayNl]
  ifFalse: [('FAILED ' , failures size printString , ' check(s)') displayNl. Smalltalk exit: 1].
