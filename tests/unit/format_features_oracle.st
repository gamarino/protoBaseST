"EXPECT: ok 13"
"PBFormat featuresOfTag:state:hasParents: draws its answer from a table made at load (S12, decision V-3). This
 compares it, and featureOfTypeAlias:, with OracleFormat, a copy of the methods as they were before: every built-in
 alias 0 to 39 (as alias and as name), with an empty state, with each evolved field of the catalog types, with the
 absence values, the Extension entity fields, the Role lineage and bound cases, application, unknown and malformed
 tags, each with and without parents; and every ATOM record of the vendored rc6 vectors of
 tests/conformance/rc6/vectors. Each check holds the list of the cases that differ (none) or a count."
Import from: 'protobase'.
Import from: '_check'.

| c cases compare differing tags states absent unknown noValue dict aliasDiff vectors seen records sizes shared ask record |
c := Check new.

Object subclass: #OracleFormat.
OracleFormat class >> featureOfTypeAlias: anInteger
  (PBTypeRegistry registryAliases includes: anInteger) ifTrue: [^ 'registry'].
  (PBTypeRegistry catalogAliases includes: anInteger) ifTrue: [^ 'catalog'].
  (PBTypeRegistry evolutionAliases includes: anInteger) ifTrue: [^ 'semantic_evolution'].
  ^ nil.

OracleFormat class >> featuresOfTag: aTag state: aState hasParents: aBoolean
  | name alias features evolved |
  name := [PBTypeRegistry nameOfTag: aTag] on: PBCorruptionError do: [:e | nil].
  alias := name isNil ifTrue: [nil] ifFalse: [PBTypeRegistry aliasOf: name].
  features := Set new.
  alias isNil ifFalse: [
    | feature |
    feature := self featureOfTypeAlias: alias.
    feature isNil ifFalse: [features add: feature]].
  (aState isKindOf: PBFrozenDict) ifTrue: [
    evolved := name isNil ifTrue: [nil] ifFalse: [
      (PBFormat evolvedFieldsOf: name) isEmpty ifTrue: [nil] ifFalse: [PBFormat evolvedFieldsOf: name]].
    ((evolved notNil and: [evolved anySatisfy: [:field | aState includesKey: field]])
      or: [(self _extension: name entityStates: aState) or: [
        (self _role: name bindsLineageOrBound: aState) or: [self _holdsAbsence: aState]]])
        ifTrue: [features add: 'semantic_evolution']].
  aBoolean ifTrue: [features add: 'parents'].
  ^ (_PBNames sorted: features).

OracleFormat class >> _extension: aName entityStates: aState
  | entity |
  aName = 'proto_db.catalog.Extension' ifFalse: [^ false].
  entity := aState at: 'entity' ifAbsent: [nil].
  (entity isKindOf: PBFrozenDict) ifFalse: [^ false].
  ^ #('abstract' 'disjoint_with' 'complete' 'identified' 'validity') anySatisfy: [:field | entity includesKey: field].

OracleFormat class >> _role: aName bindsLineageOrBound: aState
  aName = 'proto_db.catalog.Role' ifFalse: [^ false].
  (aState at: 'binding' ifAbsent: [nil]) = 'lineage' ifTrue: [^ true].
  ^ #('cardinality' 'inverse_cardinality') anySatisfy: [:field |
    (aState includesKey: field) and: [(#('one' 'many' '0..1' '1..*') includes: (aState at: field)) not]].

OracleFormat class >> _holdsAbsence: aState
  aState keysAndValuesDo: [:ignoredName :each |
    (each == PBUnknown default or: [each == PBNoValue default]) ifTrue: [^ true]].
  ^ false.

unknown := PBUnknown default.
noValue := PBNoValue default.
dict := [:pairs | PBFrozenDict withAssociations: pairs].

"--- the tags: every alias, every built-in name, application, unknown and malformed tags"
tags := OrderedCollection new.
0 to: 39 do: [:alias | tags add: alias. tags add: (PBTypeRegistry nameOfTag: alias)].
tags addAll: { 'acme.sales.Customer'. 'x.Thing'. 'proto_db.nothing.Here'. 'not a name'. 40. -1. ''. 'a.b' asSymbol. 3.5. nil. true }.

"--- the states"
states := OrderedCollection new.
states add: (dict value: #()).
states add: nil.
states add: 'absent'.
states add: (dict value: { 'name' -> 'x' }).
24 to: 39 do: [:alias |
  (PBFormat evolvedFieldsOf: (PBTypeRegistry nameOfTag: alias)) do: [:field |
    states add: (dict value: { field -> 1 }).
    states add: (dict value: { 'name' -> 'x'. field -> nil })]].
states add: (dict value: { 'a' -> unknown }).
states add: (dict value: { 'a' -> 1. 'b' -> noValue }).
states add: (dict value: { 'a' -> nil. 'b' -> PBMissing default }).
states add: (dict value: { 'a' -> (PBTuple withAll: { unknown }) }).
states add: (dict value: { 'level' -> 'warned'. 'b' -> unknown }).
#('abstract' 'disjoint_with' 'complete' 'identified' 'validity' 'other') do: [:field |
  states add: (dict value: { 'entity' -> (dict value: { field -> true }) })].
states add: (dict value: { 'entity' -> 1 }).
states add: (dict value: { 'entity' -> (dict value: #()) }).
states add: (dict value: { 'binding' -> 'lineage' }).
states add: (dict value: { 'binding' -> 'version' }).
#('cardinality' 'inverse_cardinality') do: [:field |
  { 'one'. 'many'. '0..1'. '1..*'. '0..*'. '2..5'. 1. nil. #one. unknown } do: [:value |
    states add: (dict value: { field -> value })]].
states add: (dict value: { 'cardinality' -> 'one'. 'inverse_cardinality' -> '0..*' }).
states add: (dict value: { 'cardinality' -> 'many'. 'binding' -> 'lineage' }).

"compare answers 1 for a difference, after recording the first few."
differing := OrderedCollection new.
compare := [:label :tag :state :parents |
  | expected actual |
  expected := OracleFormat featuresOfTag: tag state: state hasParents: parents.
  actual := PBFormat featuresOfTag: tag state: state hasParents: parents.
  (actual class == expected class and: [actual = expected]) ifFalse: [
    differing size < 5 ifTrue: [differing add: label , ' ' , tag printString , ' ' , parents printString
      , ': expected ' , expected printString , ', got ' , actual printString]]].
cases := 0.
tags do: [:tag |
  1 to: states size do: [:i |
    #(true false) do: [:parents |
      cases := cases + 1.
      compare value: 'state ' , i printString value: tag value: (states at: i) value: parents]]].
c that: 'the constructed cases agree' is: differing asArray equals: #().
c that: 'the constructed cases ran' isTrue: cases > 10000.

aliasDiff := OrderedCollection new.
(-2 to: 45) asArray , { 22.0. 24.0. 35.0. 22.5. nil. '22'. true } do: [:alias |
  (PBFormat featureOfTypeAlias: alias) = (OracleFormat featureOfTypeAlias: alias) ifFalse: [aliasDiff add: alias]].
c that: 'featureOfTypeAlias: agrees' is: aliasDiff asArray equals: #().

"--- the vendored rc6 records: every segment of the vector spaces, and the one-record files"
differing := OrderedCollection new.
vectors := Check repo / 'tests' / 'conformance' / 'rc6' / 'vectors'.
records := 0.
seen := Set new.
#('attribution/space' 'catalog/space' 'database' 'parents' 'parents/space' 'registry' 'registry/space'
  'reports' 'reports/space' 'rules' 'rules/space' 'unknown' 'unknown/space') do: [:name |
  | dir segments storage |
  dir := vectors / name.
  segments := dir exists ifTrue: [dir files select: [:f | f basename endsWith: '.seg']] ifFalse: [#()].
  segments isEmpty ifFalse: [
    storage := PBFileStorage path: dir pathString.
    segments do: [:file |
      (storage recordsOfSegment: (file basename copyReplaceAll: '.seg' with: '')) do: [:record |
        (record at: 2) kind = PBRecordHeader atomKind ifTrue: [
          | envelope |
          envelope := PBAtomEnvelope decode: (record at: 3) expecting: ((MessagePack decode: (record at: 3)) at: 't').
          records := records + 1.
          seen := seen copyWith: name.
          compare value: name value: envelope tag value: envelope state value: envelope parents notNil.
          compare value: name value: envelope tag value: envelope state value: envelope parents isNil]]].
    storage close]].
(vectors / 'catalog') files do: [:file |
  (file basename endsWith: '-record.msgpack') ifTrue: [
    | bytes envelope |
    bytes := file binaryContents.
    envelope := PBAtomEnvelope decode: bytes expecting: ((MessagePack decode: bytes) at: 't').
    records := records + 1.
    compare value: file basename value: envelope tag value: envelope state value: false]].
c that: 'the vendored records agree' is: differing asArray equals: #().
c that: 'the vendored records ran' isTrue: records > 200.
c that: 'records of each feature family were walked' isTrue:
  (#('attribution/space' 'catalog/space' 'database' 'parents' 'registry' 'reports/space' 'rules/space' 'unknown/space')
    allSatisfy: [:each | seen includes: each]).

"--- a public answer is the caller's own (V-17): changing it cannot change a later answer"
ask := [PBFormat featuresOfTag: 18 state: (dict value: #()) hasParents: true].
ask value at: 1 put: 'zzz'.
c that: 'featuresOfTag: after its answer was changed' is: ask value equals: #('parents').
record := PBCatalogConstraint withFields: { 'name' -> 'c'. 'scope' -> 'entity'. 'level' -> 'warned'. 'enforced' -> false.
  'expression' -> (PBCatalogExpression withFields: { 'ast' -> { '>'. { 'attr'. 'n' }. { 'const'. 0 } } }) }.
(PBFormat featuresOf: record) at: 1 put: 'zzz'.
c that: 'featuresOf: after its answer was changed' is: (PBFormat featuresOf: record) equals: #('catalog' 'semantic_evolution').
record := PBAtomEnvelope tag: 32 oid: (ByteArray new: 16) state: (dict value: { 'level' -> 'warned' }).
record features at: 1 put: 'zzz'.
c that: 'PBAtomEnvelope >> features after its answer was changed' is: record features equals: #('catalog' 'semantic_evolution').
c that: 'and the version of the record' is: record formatVersion equals: 8.

"--- the engine's answer is one shared constant per combination"
shared := [PBFormat _featuresOfTag: 32 state: (dict value: { 'level' -> 'warned' }) hasParents: true].
c that: 'the same combination answers the same Array' isTrue: shared value == shared value.
c that: 'it is sorted' is: shared value equals: #('catalog' 'parents' 'semantic_evolution').
c that: 'the empty answer' is: (PBFormat featuresOfTag: 19 state: (dict value: #()) hasParents: false) equals: #().
c report displayNl.
