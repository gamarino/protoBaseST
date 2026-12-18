"EXPECT: rc6 vectors 250 listed, digest ok"
"The rc6 edition of the vendored conformance vectors (proto_db 2.0.0rc6, phase 1 of the rc6 parity
 programme): the pinned digest, every listed file (the ../ ones included) checked by Vectors manifest,
 250 listed lines, and the seven *_model.json inputs of the canonical-form vectors, which
 vectors.sha256 does not list, pinned here from the run of fetch_vectors.sh rc6."

Import from: '_vectors'.

| check |
check := [:cond :what | cond ifFalse: [Error signal: 'rc6 vectors: ' , what]].

(Vectors edition: 'rc6') edition = 'rc6' ifFalse: [Error signal: 'edition: did not answer'].
check value: Vectors edition = 'rc6' value: 'the edition is not rc6'.
check value: Vectors manifest notNil value: 'the manifest did not load'.
check value: (Vectors manifest at: 'builtin_type_aliases') size = 40 value: 'rc6 lists 40 aliases'.
check value: (('rc6/vectors.sha256' asFileReference contents lines select: [:l | l notEmpty]) size = 250)
  value: 'vectors.sha256 does not list 250 files'.
check value: ('rc6/vectors.sha256' asFileReference binaryContents sha256 hex asLowercase
    = 'dbba65a25816e0da5a5b462f673868c5b36077fa052ccadaff0733cb28f357dd') value: 'digest'.
{ 'catalog_model.json' -> '90fa8f2325e5f9eebef7a846ec478c3641473d91000c49438fcb5d48636889b0'.
  'data_extensions_model.json' -> '6cc0c0072f2c40c439bd7ca90f3bc9914ca830c45e6baa59b16cbd83714fa67d'.
  'keys_lifecycles_model.json' -> 'abe0fa9cd6f891be6418b40ed8f8ad64efce56156ebdd7df9a3b6539098e54b3'.
  'migrations_model.json' -> '9b7e3766e9bd3e421e702751acbe82022be713e20968775ed4e82cb488fe8766'.
  'promote_note_model.json' -> '415fcc9683797d58bc003e1ecebd5bb2b6f22553cc238c0217b36718c2ee8f2a'.
  'statements_model.json' -> '8df97602bd2c7af5609090552586fef0630a1a0aa7a537a2038f7c8fe1b74d61'.
  'uml_model.json' -> '2517a1c448f4eb111a76cb00bc35df4bb217c0b63a07659c742423b1c4d7c4ca' } do: [:each |
  check value: (('rc6/' , each key) asFileReference binaryContents sha256 hex asLowercase = each value)
    value: each key , ' differs from the pinned digest'].
"the ../ paths resolve in the rc6 edition"
check value: (Vectors bytesOf: '../concurrency_scenarios.json') notEmpty value: '../concurrency_scenarios.json'.
check value: (Vectors bytesOf: '../frozen/v6-catalog/space.root') notEmpty value: '../frozen/v6-catalog/space.root'.
"the edition switches back"
check value: (Vectors edition: 'rc4') manifest notNil value: 'rc4 manifest after the switch'.
check value: (Vectors manifest at: 'builtin_type_aliases') size = 24 value: 'rc4 lists 24 aliases'.
'rc6 vectors 250 listed, digest ok' displayNl.
