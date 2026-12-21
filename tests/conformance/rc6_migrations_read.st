"EXPECT: rc6 migrations ok (31 checks)"
"The migrations vector of proto_db v2.0.0rc6, read side (plan phase 3, Task 10; README step 20 and step 24; decisions
 D78 and D82; rc6's tests/conformance/test_conformance.py test_migrations_vector and test_promote_note_vector).

   catalog/migrations-canonical.msgpack    the canonical form of catalog_model.json composed with the migration
                                           statements of migrations_model.json (a rename accepted and later moved
                                           to complete, a change of type of a subtype's field with its conversion,
                                           a retirement), whatever order the statements are listed in: here as
                                           listed, reversed, and rotated by each offset (rc6 shuffles them with
                                           random.Random(38); any order must give the same bytes)
   migrations_model.json conversions       stored record states, each with the state the migrations of its type
                                           convert it to (null: none applies, the record converts to itself)
   promote_note_model.json conversions     the same for two promote_note migrations, each with the entity's notes
                                           at the record's version (null: the record is read with no identity, so
                                           no note is read)

 As rc6's tests do, a conversion case builds the stored record (a PBObject, rc6's DBObject) from its state, finds
 the migrations of its type with PBMigrations typeMigrations:in:items: over the composed catalog, converts it with
 PBMigrations convert:migrations:reader: (a PBConversionReader with the case's notes), and compares: the same record
 (==) when the case's converted is null, else a record whose state equals the case's converted state (as rc6
 compares two dicts) and which converts to itself, the same record (idempotent). The composed catalog's renamed,
 retyped and retired elements are checked as rc6's test checks them. The canonical comparisons are of bytes, never
 decoded to compare. The vector files are those rc6/vectors.sha256 lists, their digests checked again here; the
 model inputs are pinned by rc6_vectors_listed.st and checked again here. The Migration record vector
 (catalog/migration-record.msgpack) is rc6_records.st's."
Import from: 'protobase'.
Import from: '_vectors'.

(Vectors edition: 'rc6') edition.

| checks failures digest check json data catalog items composed expected orders entities element stateOf
  convertCase |
checks := 0.
failures := OrderedCollection new.
json := Vectors json.
digest := [:aPath :aDigest |
  checks := checks + 1.
  (aPath asFileReference binaryContents sha256 hex asLowercase) = aDigest ifFalse: [
    failures add: aPath , ' does not have the pinned digest ' , aDigest]].
"aBlock's answer is anExpected, or the check fails naming what; a refusal fails it too."
check := [:what :aBlock :anExpected |
  | actual |
  checks := checks + 1.
  actual := [aBlock value] on: Error do: [:e |
    e return: 'refused: ' , e class name asString , ': ' , e messageText asString].
  actual = anExpected ifFalse: [
    failures add: what , ': expected ' , anExpected printString , ', got ' , actual printString]].

digest value: 'rc6/vectors/catalog/migrations-canonical.msgpack'
  value: '0e8b5a1d7edb86aa41de9dc1f5050667a0352cc4da35bf551c1f581ee0070a1a'.
digest value: 'rc6/catalog_model.json' value: '90fa8f2325e5f9eebef7a846ec478c3641473d91000c49438fcb5d48636889b0'.
digest value: 'rc6/migrations_model.json' value: '9b7e3766e9bd3e421e702751acbe82022be713e20968775ed4e82cb488fe8766'.
digest value: 'rc6/promote_note_model.json' value: '415fcc9683797d58bc003e1ecebd5bb2b6f22553cc238c0217b36718c2ee8f2a'.

"--- the canonical form, whatever order the statements are listed in ---------------------------------------------"
data := json parse: 'rc6/migrations_model.json' asFileReference contents.
catalog := [json parse: ('rc6/' , (data at: 'catalog')) asFileReference contents].
items := (data at: 'statements') asArray.
expected := Vectors bytesOf: 'catalog/migrations-canonical.msgpack'.
orders := OrderedCollection new.
orders add: 'as listed' -> items; add: 'reversed' -> items reversed.
1 to: items size - 1 do: [:k |
  orders add: ('rotated by ' , k printString) -> ((items copyFrom: k + 1 to: items size) , (items copyFrom: 1 to: k))].
orders do: [:order |
  check value: 'the canonical form of the composition, statements ' , order key
    value: [(PBCatalogModel canonicalBytes: (PBStatements compose: order value into: catalog value)) = expected]
    value: true].

"--- the composed catalog (rc6's test_migrations_vector) -----------------------------------------------------------"
composed := PBStatements compose: items into: catalog value.
entities := composed at: 'entities'.
element := [:aType :aName | ((entities at: aType) at: 'attributes') detect: [:each | (each at: 'name') = aName] ifNone: [nil]].
#('conformance.sales.Order' 'conformance.sales.RushOrder') do: [:owner |
  check value: owner , ': placed_on keeps date as its alias, and date is no attribute'
    value: { ((element value: owner value: 'placed_on') at: 'aliases') asArray. (element value: owner value: 'date') }
    value: { #('date'). nil }].
check value: 'RushOrder.priority is a bool'
  value: [((element value: 'conformance.sales.RushOrder' value: 'priority') at: 'value_type')] value: 'bool'.
check value: 'Product.list_price is retired'
  value: [PBMigrations isRetired: (element value: 'conformance.sales.Product' value: 'list_price')] value: true.

"--- the conversion cases ------------------------------------------------------------------------------------------
 The state of a record as a map from attribute name to value (rc6 compares dict(converted._state()) with the case's
 converted map, whatever their order)."
stateOf := [:aRecord |
  | d |
  d := Dictionary new.
  aRecord state associations do: [:each | d at: each key put: each value].
  d].
convertCase := [:aLabel :aCase :aComposed :anItems :aReader |
  | record found converted |
  record := PBObject withAll: ((aCase at: 'state') associations collect: [:each | each key -> each value]) asArray.
  found := PBMigrations typeMigrations: (aCase at: 'type') in: aComposed items: anItems.
  (aCase at: 'converted') isNil
    ifTrue: [
      check value: aLabel , ': no migration applies, the record converts to itself'
        value: [(PBMigrations convert: record migrations: found reader: aReader) == record] value: true]
    ifFalse: [
      check value: aLabel , ': the converted state, and it converts to itself'
        value: [
          converted := PBMigrations convert: record migrations: found reader: aReader.
          { converted == record. stateOf value: converted.
            (PBMigrations convert: converted migrations: found reader: aReader) == converted }]
        value: { false. (aCase at: 'converted') copy. true }]].
(data at: 'conversions') doWithIndex: [:case :i |
  convertCase value: 'migrations case ' , i printString , ' (' , (case at: 'type') , ')' value: case
    value: composed value: items value: PBConversionReader new].
check value: 'the migrations cases hold both outcomes'
  value: [((data at: 'conversions') collect: [:case | (case at: 'converted') isNil]) asSet] value: (Set with: true with: false).

"promote_note (D82): the entity's notes at the record's version, through the reader; a case without them reads none."
data := json parse: 'rc6/promote_note_model.json' asFileReference contents.
items := (data at: 'statements') asArray.
composed := PBStatements compose: items into: catalog value.
(data at: 'conversions') doWithIndex: [:case :i |
  | notes |
  notes := case at: 'notes'.
  convertCase value: 'promote_note case ' , i printString , ' (' , (case at: 'type') , ')' value: case
    value: composed value: items
    value: (PBConversionReader entity: nil model: nil exists: nil notes: (notes isNil ifFalse: [[notes]]) records: nil)].
check value: 'the promote_note cases hold both outcomes'
  value: [((data at: 'conversions') collect: [:case | (case at: 'converted') isNil]) asSet] value: (Set with: true with: false).

failures do: [:each | ('FAIL: ' , each) displayNl].
failures isEmpty
  ifTrue: [('rc6 migrations ok (' , checks printString , ' checks)') displayNl]
  ifFalse: [('rc6 migrations: ' , failures size printString , ' of ' , checks printString , ' checks failed') displayNl].
