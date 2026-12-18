"EXPECT: rc6 records 9/9"
"The record vectors of the rc6 manifest, each a one-record file (a msgpack atom payload, README 'Using
 the vectors'): statements.record_value, migrations.record, uml.record, keys_lifecycles.record,
 identity_validity.identified_relationship and .validity_entity, lineage.lineage_role,
 rules_database.constraint_level and reports_database.constraint_examples. Each decodes
 (PBAtomEnvelope decode:expecting: the listed type, references left unresolved) to the listed tag, type,
 oid and state (attributes in the written order, described with PBNotation describe:); the registry
 maps the tag to a class of the alias table (aliases 22 to 39, read only); PBFormat
 featuresOfTag:state:hasParents: equals the entry's features when it lists them, and the version the
 features give equals the entry's version. Required fields are not part of the decode (they are
 checked when an atom is loaded, which the contents runner of a later task exercises)."
Import from: 'protobase'.
Import from: '_vectors'.

(Vectors edition: 'rc6') edition.
| manifest entries run mismatch |
manifest := Vectors manifest.
entries := OrderedCollection new.
{ 'statements' -> #('record_value'). 'migrations' -> #('record'). 'uml' -> #('record').
  'keys_lifecycles' -> #('record'). 'identity_validity' -> #('identified_relationship' 'validity_entity').
  'lineage' -> #('lineage_role'). 'rules_database' -> #('constraint_level').
  'reports_database' -> #('constraint_examples') } do: [:each |
  each value do: [:name |
    entries add: { each key , '.' , name. (manifest at: each key) at: name }]].
run := VectorRun section: 'records' ids: (entries collect: [:each | each first]).
mismatch := [:what :actual :expected |
  actual = expected ifTrue: [nil] ifFalse: [
    what , ' is ' , actual printString , ', the manifest says ' , expected printString]].
entries do: [:each |
  | id entry envelope |
  id := each first.
  entry := each last.
  run begin.
  run stage: 'decode' of: id do: [
    envelope := PBAtomEnvelope decode: (Vectors bytesOf: (entry at: 'file')) expecting: (entry at: 'type').
    (mismatch value: 'the tag' value: envelope tag value: (entry at: 'tag'))
      ifNil: [(mismatch value: 'the type' value: (PBTypeRegistry nameOfTag: envelope tag) value: (entry at: 'type'))
        ifNil: [(mismatch value: 'the oid' value: envelope oid hex asLowercase value: (entry at: 'oid'))
          ifNil: [mismatch value: 'the state'
            value: (envelope state associations collect: [:a | { a key. PBNotation describe: a value }])
            value: (entry at: 'state')]]]].
  run stage: 'class' of: id do: [
    | cls |
    cls := PBTypeRegistry classForTag: (entry at: 'tag').
    mismatch value: 'the class type name' value: cls typeName value: (entry at: 'type')].
  (envelope notNil and: [entry includesKey: 'features']) ifTrue: [
    run stage: 'features' of: id do: [
      | features |
      features := PBFormat featuresOfTag: envelope tag state: envelope state hasParents: false.
      (mismatch value: 'the features' value: features asArray value: (entry at: 'features') asArray)
        ifNil: [mismatch value: 'the version' value: (PBFormat versionOfFeatures: features) value: (entry at: 'version')]]].
  run end: id].
run failures > 0
  ifTrue: [('FAILED ' , run failures printString , ' vector(s)') displayNl]
  ifFalse: [(run summaryAs: 'rc6 records') displayNl]
