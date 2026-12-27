"EXPECT: ok 35"
"Building an attribution and the other catalog records (phase 5, Task 5; attribution.st, catalog.st): each refusal
 of proto_db v2.0.0rc6 compared whole with rc6's own, read from rc6 itself (../interop/_rc6_record_writers.sh texts:
 transactions._checked_attribution, the constructors of Attribution, IntentRecord, Intent, SemanticCatalog and
 Migration, core.atom._check_not_own_parent), with Rc6Refusal (decision P3-5): the class the counterpart of rc6's,
 the text rc6's. What rc6 accepts is accepted: an attribution of every field, a well-formed intent record. The
 shared check: PBAttribution problemOf: answers what PBStatements attributionProblem: answers, and asDictionary of a
 stored record refuses with the same problem. An attribution written into a space and read by rc6 is in
 tests/conformance/rc6_record_writers.st. Without the rc6 interop venv the checks that need no rc6 text run and the
 file ends with a SKIP line."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_rc6refusal'.

"A storage the save never reaches: the refusal comes first."
Object subclass: #NoWriteStorage.
NoWriteStorage >> pushAtom: anEnvelope
  ^ Error signal: 'NoWriteStorage: nothing may be written'.

| c json out texts same accepted attributions records good with own other |
c := Check new.
json := (Import from: 'json') JSON.

"=== the checks that need no rc6 text ==="
accepted := PBAttribution fields: { 'source' -> 'crm:1'. 'agent' -> 'bot'. 'activity' -> 'load'. 'on_behalf_of' -> 'ann' }.
c that: 'an attribution of every field keeps the fields in rc6''s order'
  is: accepted state keys asArray equals: #('agent' 'on_behalf_of' 'activity' 'source').
c that: 'asDictionary of a built attribution'
  is: accepted asDictionary equals: (Dictionary new at: 'agent' put: 'bot'; at: 'on_behalf_of' put: 'ann';
    at: 'activity' put: 'load'; at: 'source' put: 'crm:1'; yourself).
c that: 'PBAttribution agent:' is: (PBAttribution agent: 'ann') asDictionary equals: (Dictionary new at: 'agent' put: 'ann'; yourself).
c that: 'a Dictionary is a mapping too' is: (PBAttribution fields: (Dictionary new at: 'agent' put: 'ann'; yourself)) state keys asArray
  equals: #('agent').
c that: 'the record is format 8 (feature semantic_evolution)' is: (PBFormat featuresOf: accepted) equals: #('semantic_evolution').
c that: 'a name given twice is refused (a Python mapping cannot hold it)' signals: PBValidationError
  containing: 'Invalid attribution: an attribution names the field ''agent'' twice'
  during: [PBAttribution fields: { 'agent' -> 'a'. 'agent' -> 'b' }].
same := { Dictionary new. Dictionary new at: 'agent' put: 3; yourself. 'ann'.
  Dictionary new at: 'agent' put: 'a'; at: 'role' put: 'x'; yourself.
  Dictionary new at: 'agent' put: 'a'; at: 'source' put: ''; yourself.
  Dictionary new at: 'agent' put: 'a'; yourself } collect: [:each |
    (PBAttribution problemOf: each) = (PBStatements attributionProblem: each)].
c that: 'one check: PBStatements attributionProblem: is PBAttribution problemOf:' is: same equals: (Array new: 6 withAll: true).
c that: 'an attribution is immutable' signals: PBUserError containing: 'Attribution is immutable; cannot set ''agent'''
  during: [accepted with: 'agent' value: 'x'].
c that: 'a stored attribution whose agent is empty: asDictionary refuses with the shared problem'
  signals: PBCorruptionError containing: 'proto_db.catalog.Attribution at (unsaved): the attribution fields [''agent''] are not non-empty text'
  during: [(PBAttribution withFields: { 'agent' -> '' }) asDictionary].

(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  c report = 'ok 9' ifFalse: [c report displayNl. Smalltalk exit: 1].
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 26 checks not run' displayNl.
  Smalltalk exit: 0].

out := OSProcess run: 'bash' arguments: #('../interop/_rc6_record_writers.sh' 'texts').
c that: 'rc6 answers its texts' is: out exitCode equals: 0.
texts := json parse: out output trimSeparators.
"The difference between what aBlock signals and rc6's refusal of aLabel (nil: the same; rc6's null: accepted)."
same := [:aLabel :aBlock |
  | expected |
  expected := texts at: aLabel.
  expected isNil
    ifTrue: [[aBlock value. nil] on: Error do: [:e | e return: 'rc6 accepts it; protoBaseST says ' , e messageText]]
    ifFalse: [Rc6Refusal differenceDuring: aBlock
      from: (Dictionary new at: 'class' put: expected first; at: 'text' put: expected last; yourself)]].

"=== transactions._checked_attribution ==="
attributions := {
  'empty' -> Dictionary new.
  'empty agent' -> { 'agent' -> '' }.
  'unknown field' -> { 'agent' -> 'a'. 'role' -> 'x' }.
  'agent not text' -> { 'agent' -> 3 }.
  'empty source' -> { 'agent' -> 'a'. 'source' -> '' }.
  'activity None' -> { 'agent' -> 'a'. 'activity' -> nil }.
  'a str' -> 'ann'.
  'a list of pairs' -> { #('agent' 'ann') }.
  'two unknown fields' -> { 'zeta' -> 'z'. 'agent' -> 'a'. 'beta' -> 'b' }.
  'every field' -> { 'agent' -> 'bot'. 'on_behalf_of' -> 'ann'. 'activity' -> 'load'. 'source' -> 'crm:1' } }.
attributions do: [:each |
  c that: 'rc6 test_attribution (_checked_attribution): ' , each key
    is: (same value: 'attribution: ' , each key value: [PBAttribution fields: each value]) equals: nil].

"=== the constructors (_CatalogRecord.__init__ and the checks of each type) ==="
good := { 'intent' -> (PBTuple withAll: #('t.x.T' 'i')). 'target' -> ('t.x.T#' , (String new: 32 withAll: $0)).
  'arguments' -> (PBFrozenDict withAssociations: #()). 'transaction' -> 0 }.
"good with the field aName replaced by aValue."
with := [:aName :aValue | (good reject: [:a | a key = aName]) copyWith: aName -> aValue].
records := {
  'Attribution(activity=''load'')' -> [PBAttribution withFields: { 'activity' -> 'load' }].
  'Attribution(agent=''ann'', role=''x'')' -> [PBAttribution withFields: { 'agent' -> 'ann'. 'role' -> 'x' }].
  'IntentRecord(good)' -> [PBIntentRecord withFields: good].
  'IntentRecord: intent of one part' -> [PBIntentRecord withFields: (with value: 'intent' value: (PBTuple withAll: #('t.x.T')))].
  'IntentRecord: empty target' -> [PBIntentRecord withFields: (with value: 'target' value: '')].
  'IntentRecord: arguments keyed by int' -> [PBIntentRecord withFields: (with value: 'arguments' value: (Dictionary new at: 1 put: 2; yourself))].
  'IntentRecord: transaction -1' -> [PBIntentRecord withFields: (with value: 'transaction' value: -1)].
  'IntentRecord: transaction True' -> [PBIntentRecord withFields: (with value: 'transaction' value: true)].
  'IntentRecord without arguments' -> [PBIntentRecord withFields: (good reject: [:a | a key = 'arguments'])].
  'Intent(name=''i'', kind=''field'')' -> [PBCatalogIntent withFields: { 'name' -> 'i'. 'kind' -> 'field' }].
  'SemanticCatalog(module_set=())' -> [PBSemanticCatalog withFields: { 'module_set' -> (PBTuple withAll: #()) }].
  'Migration(op=''merge'', state=''declared'')' -> [PBMigration withFields: { 'op' -> 'merge'. 'state' -> 'declared' }].
  'Migration(op=''rename'', state=''done'')' -> [PBMigration withFields: { 'op' -> 'rename'. 'state' -> 'done' }] }.
records do: [:each |
  c that: 'rc6 constructor: ' , each key is: (same value: each key value: each value) equals: nil].
"test_catalog_atoms.py::test_intent_records_are_checked_when_built: an IntentRecord, an Intent item and a
 SemanticCatalog checked when built, each refusal rc6's."
c that: 'rc6 test_intent_records_are_checked_when_built'
  is: ((records select: [:each | (each key beginsWith: 'IntentRecord') or: [(each key beginsWith: 'Intent(') or: [each key beginsWith: 'SemanticCatalog']]])
    collect: [:each | same value: each key value: each value]) asArray
  equals: (Array new: 9 withAll: nil).

"=== a record that is its own parent (core.atom._check_not_own_parent) ==="
own := PBObject withAll: { 'n' -> 1 }.
own _publishOid: (UUID fromString: '5eed0000-0000-4000-8000-00000000a001') bytes.
other := PBObject withAll: { 'n' -> 1 } parents: { own }.
other _publishOid: own oid.
c that: 'rc6: a record may not be its own parent, by oid'
  is: (same value: 'own parent' value: [other _saveInto: NoWriteStorage new]) equals: nil.
c report displayNl.
