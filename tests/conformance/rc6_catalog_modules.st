"EXPECT: rc6 catalog modules ok (12 checks)"
"The stored Module items of the catalog_database section of the rc6 vectors (plan phase 2, Task 9c; decision
 P2-16): on a copy of the space, PBCatalogItems moduleItemsIn: of a snapshot of each version that holds
 __semanticCatalog (versions 3 and 2: the later commit adds an __intentLog only) equals the 'modules' of
 catalog_model.json, the model the vector's catalog was written from. Checked while planning with rc6 in its
 venv: catalog/model.py from_atoms over the same records answers exactly those modules. The items are compared
 as plain JSON values: a Dictionary is a JSON object, an Array, a PBTuple and a PBFrozenList a JSON array.
 Versions 1 and 0 hold no catalog and answer nil. catalog_model.json is the file rc6_vectors_listed.st pins;
 its digest is checked again here."
Import from: 'protobase'.
Import from: '_vectors'.

(Vectors edition: 'rc6') edition.

| model plain checks failures check dir space db items |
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
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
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

space close.
dir deleteAll.
failures do: [:each | ('FAIL ' , each) displayNl].
failures isEmpty
  ifTrue: [('rc6 catalog modules ok (' , checks printString , ' checks)') displayNl]
  ifFalse: [('FAILED ' , failures size printString , ' check(s)') displayNl. Smalltalk exit: 1].
