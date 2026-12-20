"EXPECT: rc6 canonical ok (19 checks)"
"The canonical form of a semantic catalog, byte for byte (plan phase 3, Task 8; Review Focus 2; ruling R258 of
 proto_db v2.0.0rc6, catalog/model.py canonical_form :687-746). The canonical vectors this task owns, after
 Not-confirmed item 1 was settled by decoding each vector's top keys:

   catalog/canonical.msgpack               entities, module_set, modules: catalog_model.json, and the catalog the
                                           catalog_database space stores (read with PBCatalogModel fromAtoms:)
   catalog/uml-canonical.msgpack           entities, enumerations, module_set, modules: compose_modules of the
                                           Module items of uml_model.json
   catalog/keys-lifecycles-canonical.msgpack
                                           entities, module_set, modules: compose_modules of the Module items of
                                           keys_lifecycles_model.json

 The four other canonical vectors hold code_entities: they compose statements or migrations. Task 9 checks three:

   catalog/statements-canonical.msgpack    compose_statements of statements_model.json's statements over
                                           catalog_model.json (PBStatements compose:into:)
   catalog/promote-note-canonical.msgpack  the same over promote_note_model.json's statements (its conversions are
                                           read-time conversion, Task 10's)
   catalog/data-extensions-canonical.msgpack
                                           the same over data_extensions_model.json's statements (layer 2, the
                                           data modules)

 as rc6's tests/conformance/generate.py writes them (gen_statements, gen_promote_note, gen_data_extensions:
 the canonical form of compose_statements over the model's catalog and its statements). The migrations vector is Task 10's.

 Each comparison is of bytes: PBCatalogModel canonicalBytes: is compared with the vector's bytes, never decoded
 to compare. A difference names the first differing offset. The vector files are those rc6/vectors.sha256 lists,
 their digests checked again here; the model inputs are pinned by rc6_vectors_listed.st and checked again here."
Import from: 'protobase'.
Import from: '_vectors'.

(Vectors edition: 'rc6') edition.

| checks failures digest bytesCheck json model dir space db composed |
checks := 0.
failures := OrderedCollection new.
json := Vectors json.
digest := [:aPath :aDigest |
  checks := checks + 1.
  (aPath asFileReference binaryContents sha256 hex asLowercase) = aDigest ifFalse: [
    failures add: aPath , ' does not have the pinned digest ' , aDigest]].
"Compares the canonical bytes aBlock answers with the vector aVector, byte for byte; a refusal or a difference
 is a failure naming what."
bytesCheck := [:what :aVector :aBlock |
  | expected actual |
  checks := checks + 1.
  expected := Vectors bytesOf: aVector.
  actual := [aBlock value] on: Error do: [:e |
    e return: 'refused: ' , e class name asString , ': ' , e messageText asString].
  actual isString
    ifTrue: [failures add: what , ' ' , actual]
    ifFalse: [
      actual = expected ifFalse: [
        | at |
        at := (1 to: (expected size min: actual size)) detect: [:i | (expected at: i) ~= (actual at: i)]
          ifNone: [(expected size min: actual size) + 1].
        failures add: what , ': ' , actual size printString , ' bytes, the vector ' , expected size printString
          , '; first difference at offset ' , (at - 1) printString]]].

digest value: 'rc6/vectors/catalog/canonical.msgpack'
  value: 'eb9db3c05b2f2f2ab0dce0939a8eddc5b18ab1dadd349797e34515b9fec8f063'.
digest value: 'rc6/vectors/catalog/uml-canonical.msgpack'
  value: '4166b9a9ad4c2a862ceeb498fcb2900198a5141904adb2c805928e8b56ce2613'.
digest value: 'rc6/vectors/catalog/keys-lifecycles-canonical.msgpack'
  value: 'de3219682e6a153f3126a20fe70fb2c5831f19c9c1843b259c3fd2aab9957dce'.
digest value: 'rc6/catalog_model.json' value: '90fa8f2325e5f9eebef7a846ec478c3641473d91000c49438fcb5d48636889b0'.
digest value: 'rc6/uml_model.json' value: '2517a1c448f4eb111a76cb00bc35df4bb217c0b63a07659c742423b1c4d7c4ca'.
digest value: 'rc6/keys_lifecycles_model.json' value: 'abe0fa9cd6f891be6418b40ed8f8ad64efce56156ebdd7df9a3b6539098e54b3'.

"catalog_model.json, the model the catalog vector was written from."
model := json parse: 'rc6/catalog_model.json' asFileReference contents.
bytesCheck value: 'the canonical form of catalog_model.json' value: 'catalog/canonical.msgpack'
  value: [PBCatalogModel canonicalBytes: model].

"The catalog the catalog_database space stores, read from its records."
dir := Vectors copySpace: 'catalog_database'.
[space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space openDatabase: 'db'.
bytesCheck value: 'the canonical form of the stored catalog' value: 'catalog/canonical.msgpack'
  value: [PBCatalogModel canonicalBytes: (PBCatalogModel fromAtoms: (db snapshotAt: db history first))]]
  ensure: [space isNil ifFalse: [space close]. dir deleteAll].

"The compositions of Module items."
bytesCheck value: 'the composition of uml_model.json' value: 'catalog/uml-canonical.msgpack'
  value: [PBCatalogModel canonicalBytes:
    (PBComposition composeModules: ((json parse: 'rc6/uml_model.json' asFileReference contents) at: 'modules'))].
bytesCheck value: 'the composition of keys_lifecycles_model.json' value: 'catalog/keys-lifecycles-canonical.msgpack'
  value: [PBCatalogModel canonicalBytes:
    (PBComposition composeModules: ((json parse: 'rc6/keys_lifecycles_model.json' asFileReference contents) at: 'modules'))].

"The compositions of statements (Task 9): each model file names its catalog (catalog_model.json)."
digest value: 'rc6/vectors/catalog/statements-canonical.msgpack'
  value: '467ac520439e24982390eb639418e0d2cbcb573e742c62f7b9e0b49cae16d1ce'.
digest value: 'rc6/vectors/catalog/promote-note-canonical.msgpack'
  value: '80730faaed6de8385cdbd95c0fe2a99cf95abb8301864f65bd6aa08dd2cef945'.
digest value: 'rc6/vectors/catalog/data-extensions-canonical.msgpack'
  value: '4b8d2ca3bf1e8b3223b087292a924852f32e5e63d68a7f513cf74ecf1a64f5dd'.
digest value: 'rc6/statements_model.json' value: '8df97602bd2c7af5609090552586fef0630a1a0aa7a537a2038f7c8fe1b74d61'.
digest value: 'rc6/promote_note_model.json' value: '415fcc9683797d58bc003e1ecebd5bb2b6f22553cc238c0217b36718c2ee8f2a'.
digest value: 'rc6/data_extensions_model.json' value: '6cc0c0072f2c40c439bd7ca90f3bc9914ca830c45e6baa59b16cbd83714fa67d'.
{ 'statements_model.json' -> 'catalog/statements-canonical.msgpack'.
  'promote_note_model.json' -> 'catalog/promote-note-canonical.msgpack'.
  'data_extensions_model.json' -> 'catalog/data-extensions-canonical.msgpack' } do: [:pair |
  | data |
  data := json parse: ('rc6/' , pair key) asFileReference contents.
  bytesCheck value: 'the composition of ' , pair key value: pair value
    value: [PBCatalogModel canonicalBytes: (PBStatements
      compose: (data at: 'statements')
      into: (json parse: ('rc6/' , (data at: 'catalog')) asFileReference contents))]].

failures do: [:each | ('FAIL: ' , each) displayNl].
failures isEmpty
  ifTrue: [('rc6 canonical ok (' , checks printString , ' checks)') displayNl]
  ifFalse: [('rc6 canonical: ' , failures size printString , ' of ' , checks printString , ' checks failed') displayNl].
