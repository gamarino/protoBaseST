"EXPECT: rc6 resolution ok (19 cases; 46 wait for Task 5)"
"The resolution vectors of phase 2 (plan Task 3; proto_db v2.0.0rc6's answers, recorded from Python by
 tests/interop/py_rc6_resolution_vectors.py, whose docstring states the case format, and vendored by
 tests/conformance/fetch_resolution_vectors.sh with its pinned SHA-256): vectors-resolution/cases.json is
 checked against cases.sha256 and the pinned digest first.

 Every case with no modules (no registry: object parents, registry names never reached, or reached and
 refused) is run here; the cases with modules need the registry (Tasks 4 and 5) and are counted on a
 NOTE line. For each case the objects are built as the case lists them: an object in memory with
 PBObject withAll:parents:; a stored object by hand, as a record in a segment of its own (its parents
 as references, a record of the same oid when the case says so, the type it names), read through a
 PBFileStorage; an object of a vector space (path) from the rc6 parents_database space, its root, then
 its persisted parents by index. Then:
   - the subject (the last object) linearizes as listed (PBResolution linearize:registry: with no
     registry; a node is named by its pointer, then its identity, then its oid, as the recorder names
     it), or the linearization is refused with the listed error class and text;
   - each lookup (the item form o[name]: PBResolution resolveItem:in:registry:) answers the listed position, kind and value (PBNotation describe:; nil for a miss),
     or the listed error class and text.
 An error text names nodes by oid: each oid of the case's objects is replaced by {o:<object name>}
 (ruling R1; the first object listed for an oid names it) before the comparison.
 The error classes map as ProtoValidationError -> PBValidationError, ProtoCorruptionError ->
 PBCorruptionError, ProtoNotSupportedError -> PBNotSupportedError, ProtoUserError -> PBUserError.
 Each rc6 test function whose row of tests/unit/registry_checklist.tsv is ported here has a check
 below that its cases passed."
Import from: 'protobase'.
Import from: '_vectors'.

(Vectors edition: 'rc6') edition.

| vectorDb dirs storages pinned bytes listed cases failures checked passed sources waiting check errorName run vectorSnap vectorSpace vectorDir
  objectsOf buildStored follow nameOf nodeText substitute outcome expectError n |
pinned := 'ffcd927413269872dfd3e010ee0caabfea2d636583754e0a22cbebe820f0200f'.
bytes := 'vectors-resolution/cases.json' asFileReference binaryContents.
listed := 'vectors-resolution/cases.sha256' asFileReference contents copyFrom: 1 to: 64.
(bytes sha256 hex asLowercase = listed and: [listed = pinned]) ifFalse: [
  Error signal: 'vectors-resolution/cases.json does not match cases.sha256 and the pinned digest ' , pinned].
cases := Vectors json parse: 'vectors-resolution/cases.json' asFileReference contents.

failures := OrderedCollection new.
n := 0.
checked := 0.
passed := Set new.
sources := Set new.
waiting := 0.
check := [:what :actual :expected |
  checked := checked + 1.
  actual = expected ifFalse: [
    failures add: what , ': ' , actual printString , ', the vector says ' , expected printString]].

errorName := [:e |
  (e isKindOf: PBValidationError) ifTrue: ['ProtoValidationError'] ifFalse: [
  (e isKindOf: PBCorruptionError) ifTrue: ['ProtoCorruptionError'] ifFalse: [
  (e isKindOf: PBNotSupportedError) ifTrue: ['ProtoNotSupportedError'] ifFalse: [
  (e isKindOf: PBUserError) ifTrue: ['ProtoUserError'] ifFalse: [e class name]]]]].

"The rc6 parents_database space, opened once (a copy: runners never open the vendored files)."
vectorSnap := nil.
follow := [:path |
  | node |
  vectorSnap isNil ifTrue: [
    vectorDir := Vectors copySpace: 'parents_database'.
    vectorSpace := PBObjectSpace storage: (PBFileStorage path: vectorDir).
    vectorDb := vectorSpace openDatabase: 'db'.
    vectorSnap := vectorDb snapshotAt: vectorDb history first].
  node := vectorSnap getRootObject: path first.
  path allButFirst do: [:i | node := node _persistedParents asArray at: i + 1].
  node].

"The stored objects of a case without a path, as records of one segment in a directory of their own;
 answers name -> the atom loaded through a PBFileStorage over it (the storage is closed by the caller,
 the second answer)."
buildStored := [:specs :dir |
  | seg header offsets oids tags payloadsOf payloads sb st loaded stable |
  seg := ByteArray fromHex: '5eed00000000400080000000000070cc'.
  header := (PBSegmentHeader encodeSegment: seg) size.
  oids := Dictionary new. tags := Dictionary new. offsets := Dictionary new.
  specs doWithIndex: [:spec :i |
    | same |
    same := spec at: 'same_oid_as' ifAbsent: [nil].
    oids at: (spec at: 'name') put: (same isNil
      ifTrue: [ByteArray withAll: ((1 to: 16) asArray collect: [:k | 16r40 + i])]
      ifFalse: [oids at: same]).
    tags at: (spec at: 'name') put: (spec at: 'type' ifAbsent: [19]).
    offsets at: (spec at: 'name') put: header].
  "A payload as proto_db writes it, the key p last when the record has parents (protoBaseST never writes
   one: PBAtomEnvelope encodeForComparison)."
  payloadsOf := [specs collect: [:spec |
    | parents |
    parents := (spec at: 'parents') collect: [:p |
      p isString ifTrue: [p] ifFalse: [
        PBUnresolvedRef pointer: (PBAtomPointer segment: seg offset: (offsets at: (p at: 'object')))
          tag: (tags at: (p at: 'object'))]].
    (PBAtomEnvelope basicNew _setTag: (tags at: (spec at: 'name')) oid: (oids at: (spec at: 'name'))
      state: (PBFrozenDict withAssociations: ((spec at: 'attrs') collect: [:pair | (pair at: 1) -> (PBNotation build: (pair at: 2))]))
      slots: nil size: nil parents: (parents isEmpty ifTrue: [nil] ifFalse: [PBTuple withAll: parents])) encodeForComparison]].
  "The offsets depend on the sizes of the records before, which depend on the offsets their references
   name: iterate to the fixpoint."
  stable := false.
  [stable] whileFalse: [
    | at |
    payloads := payloadsOf value.
    at := header.
    stable := true.
    specs doWithIndex: [:spec :i |
      (offsets at: (spec at: 'name')) = at ifFalse: [stable := false. offsets at: (spec at: 'name') put: at].
      at := at + (PBRecordHeader encodeKind: 1 payload: (payloads at: i)) size]].
  sb := WriteStream on: ByteArray new.
  sb nextPutAll: (PBSegmentHeader encodeSegment: seg).
  specs doWithIndex: [:spec :i |
    sb contents size = (offsets at: (spec at: 'name')) ifFalse: [Error signal: 'a record is not at its offset'].
    sb nextPutAll: (PBRecordHeader encodeKind: 1 payload: (payloads at: i))].
  dir ensureCreateDirectory.
  (dir / (seg hex asLowercase , '.seg')) binaryContents: sb contents.
  (dir / 'space.root') binaryContents: (PBRootRecord segment: seg offset: header epoch: 1) encode.
  st := PBFileStorage path: dir.
  loaded := Dictionary new.
  specs do: [:spec |
    loaded at: (spec at: 'name') put: (PBTypeRegistry unloadedAtomFor: (tags at: (spec at: 'name'))
      at: (PBAtomPointer segment: seg offset: (offsets at: (spec at: 'name'))) storage: st)].
  { loaded. st }].

"The name of a node of a case: by pointer, then identity, then oid (the recorder's name_of)."
nameOf := [:node :live :order |
  | found |
  found := node pointer isNil ifTrue: [nil] ifFalse: [
    order detect: [:k | (live at: k) pointer notNil and: [(live at: k) pointer = node pointer]] ifNone: [nil]].
  found isNil ifTrue: [found := order detect: [:k | (live at: k) == node] ifNone: [nil]].
  found isNil ifTrue: [found := order detect: [:k | (live at: k) oid = node oid] ifNone: [nil]].
  found isNil ifTrue: [Error signal: 'a node that is no object of the case: ' , node printString].
  found].
nodeText := [:node | node isString ifTrue: ['name ' , node] ifFalse: ['object ' , (node at: 'object')]].

"An error text with each oid of the case's objects replaced by {o:<name>} (ruling R1)."
substitute := [:text :live :order |
  | out seen |
  out := text.
  seen := Set new.
  order do: [:k |
    | oidText |
    oidText := (UUID fromBytes: (live at: k) oid) printString.
    (seen includes: oidText) ifFalse: [
      seen add: oidText.
      out := out copyReplaceAll: oidText with: '{o:' , k , '}']].
  out].

"The outcome of aBlock: { #ok. value } or { #error. class name. text }."
outcome := [:aBlock | [{ #ok. aBlock value }] on: PBDBError do: [:e | e return: { #error. errorName value: e. e messageText }]].
expectError := [:what :got :expected :live :order |
  check value: what , ' error class' value: ((got at: 1) = #error ifTrue: [got at: 2] ifFalse: ['no error'])
    value: (expected at: 'error').
  (got at: 1) = #error ifTrue: [
    check value: what , ' error text' value: (substitute value: (got at: 3) value: live value: order)
      value: (expected at: 'text')]].

run := [:case |
  | id live order stored subject expect got failedBefore |
  id := case at: 'id'.
  failedBefore := failures size.
  live := Dictionary new.
  order := ((case at: 'objects') collect: [:spec | spec at: 'name']) asArray.
  stored := (case at: 'objects') select: [:spec | (spec at: 'stored' ifAbsent: [false]) == true
    and: [(spec includesKey: 'path') not]].
  stored isEmpty ifFalse: [
    | dir built |
    n := n + 1.
    dir := FileSystem temp / ('pbst-rc6-resolution-' , Smalltalk pid printString , '-' , n printString).
    dir deleteAll.
    dirs add: dir.
    built := buildStored value: stored asArray value: dir.
    storages add: (built at: 2).
    (built at: 1) keysAndValuesDo: [:k :v | live at: k put: v]].
  (case at: 'objects') do: [:spec |
    (spec includesKey: 'path') ifTrue: [live at: (spec at: 'name') put: (follow value: (spec at: 'path'))].
    (live includesKey: (spec at: 'name')) ifFalse: [
      live at: (spec at: 'name') put: (PBObject
        withAll: ((spec at: 'attrs') collect: [:pair | (pair at: 1) -> (PBNotation build: (pair at: 2))])
        parents: ((spec at: 'parents') collect: [:p | p isString ifTrue: [p] ifFalse: [live at: (p at: 'object')]]))]].
  subject := live at: order last.
  expect := case at: 'expect'.
  got := outcome value: [PBResolution linearize: subject registry: nil].
  (expect includesKey: 'linearization')
    ifTrue: [
      check value: id , ' linearization' value: ((got at: 1) = #ok
          ifTrue: [(got at: 2) collect: [:node | node isString ifTrue: ['name ' , node] ifFalse: ['object ' , (nameOf value: node value: live value: order)]]]
          ifFalse: [got])
        value: ((expect at: 'linearization') collect: nodeText)]
    ifFalse: [expectError value: id , ' linearization' value: got value: expect value: live value: order].
  (case at: 'lookups') do: [:lookup |
    | what |
    what := id , ' lookup ' , (lookup at: 'object') , '[' , (lookup at: 'name') printString , ']'.
    got := outcome value: [PBResolution resolveItem: (lookup at: 'name') in: (live at: (lookup at: 'object')) registry: nil].
    (lookup includesKey: 'error')
      ifTrue: [expectError value: what value: got value: lookup value: live value: order]
      ifFalse: [
        (got at: 1) = #ok
          ifFalse: [check value: what value: got value: 'a definition or a miss']
          ifTrue: [
            | r |
            r := got at: 2.
            check value: what , ' position' value: r position value: (lookup at: 'position').
            check value: what , ' kind' value: r kind asString value: (lookup at: 'kind').
            check value: what , ' value' value: (r isMiss ifTrue: [nil] ifFalse: [PBNotation describe: r value])
              value: (lookup at: 'value').
            check value: what , ' module' value: r module value: (lookup at: 'module').
            check value: what , ' registry name' value: r registryName value: (lookup at: 'registry_name')]]].
  failures size = failedBefore ifTrue: [passed add: id].
  sources add: (case at: 'source')].

dirs := OrderedCollection new.
storages := OrderedCollection new.
"Every storage opened and every directory written is released however the run ends."
[cases do: [:case |
  (case at: 'modules') isNil
    ifTrue: [run value: case]
    ifFalse: [waiting := waiting + 1]]]
  ensure: [
    storages do: [:st | st close].
    dirs do: [:dir | dir deleteAll].
    vectorSpace notNil ifTrue: [vectorSpace close].
    vectorDir notNil ifTrue: [vectorDir deleteAll]].

"The rc6 test functions ported by this file (registry_checklist.tsv): every case recorded from each passed."
#('test_own_then_parents_in_c3_order' 'test_c3_order_matches_python_mro' 'test_diamond_visits_each_node_once'
  'test_inconsistent_hierarchy_raises' 'test_miss_returns_none_in_both_forms' 'test_in_tells_absent_from_explicit_none'
  'test_two_stubs_of_one_oid_are_one_node_the_first_reachable' 'test_one_parent_listing_two_records_of_one_oid_is_one_node'
  'test_a_parent_cycle_in_records_is_corruption' 'test_an_opaque_parent_contributes_its_fields_and_its_parents'
  'test_legacy_fields_read_through_the_item_form') do: [:f |
  (sources includes: 'tests/unit/test_resolution.py::' , f) ifFalse: [failures add: 'no case recorded from ' , f]].
check value: 'vector test_own_then_parents_in_c3_order' value: (passed includes: 'tests/unit/test_resolution.py::test_own_then_parents_in_c3_order') value: true.
check value: 'vector test_c3_order_matches_python_mro' value: (passed includes: 'tests/unit/test_resolution.py::test_c3_order_matches_python_mro') value: true.
check value: 'vector test_diamond_visits_each_node_once' value: (passed includes: 'tests/unit/test_resolution.py::test_diamond_visits_each_node_once') value: true.
check value: 'vector test_inconsistent_hierarchy_raises' value: (passed includes: 'tests/unit/test_resolution.py::test_inconsistent_hierarchy_raises') value: true.
check value: 'vector test_miss_returns_none_in_both_forms' value: (passed includes: 'tests/unit/test_resolution.py::test_miss_returns_none_in_both_forms') value: true.
check value: 'vector test_in_tells_absent_from_explicit_none' value: (passed includes: 'tests/unit/test_resolution.py::test_in_tells_absent_from_explicit_none') value: true.
check value: 'vector test_two_stubs_of_one_oid_are_one_node_the_first_reachable' value: (passed includes: 'tests/unit/test_resolution.py::test_two_stubs_of_one_oid_are_one_node_the_first_reachable') value: true.
check value: 'vector test_one_parent_listing_two_records_of_one_oid_is_one_node' value: (passed includes: 'tests/unit/test_resolution.py::test_one_parent_listing_two_records_of_one_oid_is_one_node') value: true.
check value: 'vector test_a_parent_cycle_in_records_is_corruption' value: (passed includes: 'tests/unit/test_resolution.py::test_a_parent_cycle_in_records_is_corruption') value: true.
check value: 'vector test_an_opaque_parent_contributes_its_fields_and_its_parents' value: (passed includes: 'tests/unit/test_resolution.py::test_an_opaque_parent_contributes_its_fields_and_its_parents') value: true.
check value: 'vector test_legacy_fields_read_through_the_item_form' value: (passed includes: 'tests/unit/test_resolution.py::test_legacy_fields_read_through_the_item_form') value: true.
check value: 'vector test_old_code_passing_parents_as_a_field_now_sets_resolution_parents' value: (passed includes: 'tests/unit/test_dbobject_parents.py::test_old_code_passing_parents_as_a_field_now_sets_resolution_parents') value: true.
check value: 'the parents_database cases without a registry'
  value: (#('parents_database:no-registry:order' 'parents_database:no-registry:named' 'parents_database:no-registry:base')
    allSatisfy: [:id | passed includes: id]) value: true.

failures do: [:each | ('FAIL ' , each) displayNl].
('NOTE: ' , waiting printString , ' cases wait for Task 5 (they need the registry)') displayNl.
failures isEmpty
  ifTrue: [('rc6 resolution ok (' , passed size printString , ' cases; ' , waiting printString , ' wait for Task 5)') displayNl]
  ifFalse: [('FAILED ' , failures size printString , ' check(s) of ' , checked printString) displayNl. Smalltalk exit: 1].
