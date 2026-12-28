"EXPECT: ok 23"
"The entity writes of phase 5, Task 9: create:with:, update:with:, link:role:to: and unlink:role:from: of a semantic
 session over a transaction, with the maintained aggregates they move (plan S5-W; proto_db v2.0.0rc6
 semantic/entities.py Operations.create :1578, update :1606, link :1717, _check_end :1661, _set_end :1685,
 _apply_link :1709, _fields :1524, _role :1513, _target :1503, _initial_aggregates :1563, _write :1254, _propagate
 :1400, _with_member :1453, _moved :1378, _contribution :1366; semantic/migrations.py check_value_type :286,
 stored_form :266, value_type_refusal :240; semantic/constraints.py check_commit :211, _check_cardinality :262;
 transactions.py semantic_operation :3469, _check_semantic_commit :3580).

 The writes run as cases (tests/fixtures/entity_write_cases.json, group 'writes'): one interpreter on each side
 (_entitycases.st here, tests/interop/py_rc6_entity_writes.py for rc6) runs the same steps over the module ew_base
 (tests/fixtures/modules/entity_fixtures.st, tests/interop/rc6_entity_modules/ew_base.py), and the outcome of every
 step is compared exactly: the answer, or the refusal's rc6 class and text, with a ProtoConstraintError's constraint,
 meaning, entity and value names; a conflict's unit. Each case counts the cells after its refusals, so a refused
 write leaves the transaction as it was (rc6's undo of a failed operation). A write that reaches a feature a later
 task enables is refused with that feature's gate text (P5-2). The crossed half: a space protoBaseST writes with
 these operations passes st_semantic_to_py.sh --written (rc6's verifier, identical dumps, rc6's sweeps answered
 alike, the catalog recomposed). Without the rc6 interop venv the file ends with a SKIP line after the checks that
 need no rc6."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.
Import from: 'protobase/modules/erp_model'.
Import from: 'decimal'.
Import from: '_acmefixtures'.

| c scratch tree refusal cases mine theirs space db tr s ann written crossed modules shop item umlCase |
c := Check new.
refusal := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }]].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/entity-writes.XXXXXX' }) output trimSeparators.
cases := '../fixtures/entity_write_cases.json'.

"=== the gate: a write that reaches a feature a later task enables is refused with its text (P5-2); the invariants
 are enabled since Task 11 ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/gate').
[db := space newDatabase: 'erp'.
 db run: [:t | t installModule: 'erp_model'].
 tr := db newTransaction.
 s := tr semanticSession.
 c that: 'create of an erp.Opportunity, whose type declares an enforced invariant, passes the gate since Task 11 enabled #invariants: its refusal is the operation''s own, rc6''s text'
   is: (refusal value: [s create: 'erp.Opportunity' with: { 'title' -> 'Deal' }])
   equals: { #PBConstraintError. 'create(''erp.Opportunity''): ''erp.Opportunity'' has the required fields [''number'', ''amount''] with no value; required fields are given at creation' }.
 c that: 'create of an erp.User, which reaches the invariant through its ends, passes the gate too'
   is: (refusal value: [s create: 'erp.User' with: { 'name' -> 'ann' }])
   equals: { #PBConstraintError. 'create(''erp.User''): ''erp.User'' has the required fields [''login''] with no value; required fields are given at creation' }.
 c that: 'promote:reason:, enabled since Task 15, states rc6''s own refusal of a rule already structural (crossed by hand with rc6 on its gate space, semantic_write_gate.st)'
   is: (refusal value: [s promote: 'erp.Opportunity.probability_range' reason: 'audited'])
   equals: { #PBValidationError. 'Invalid migration: a tighten states a tighter element: ''enforced'' true of an operational rule (or of a relationship invariant a catalog stored before relationship invariants were enforced); ''erp.Opportunity.probability_range'' is not one, or True is not true' }.
 c that: 'the refused writes left the transaction without a cell written'
   is: tr mutableNames size equals: (db newTransaction mutableNames size).
 tr abort]
  ensure: [space close].

"=== a session over a snapshot is read-only; the table enables what Task 9 ports ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/ro').
[db := space newDatabase: 'ew'.
 db run: [:t | t installModule: 'ew_base'].
 tr := db newTransaction.
 c that: 'a create through a snapshot''s session is refused as rc6 refuses it (session.py _store)'
   is: ((refusal value: [(db snapshotAt: tr snapshotRef) semanticSession create: 'ew.Tag' with: { 'name' -> 't' }]) first)
   equals: #PBUserError.
 c that: 'the gate enables create, update, link, unlink and the maintained aggregates (Task 9)'
   is: (#(#create #update #link #unlink #(#maintainedAggregate)) collect: [:key |
     ((PBSemanticWriteGate rowOf: key in: PBSemanticWriteGate table) at: 2)])
   equals: #(#enabled #enabled #enabled #enabled #enabled).
 tr abort]
  ensure: [space close].

"=== rc6 test_semantic_definition_changes.py test_i4_a_transaction_s_pending_install_is_compared_with_its_base: the
 data written by create:with:, then one session over a transaction reads before and after the transaction's own
 install of dc_won (_acmefixtures.st), which redefines dc.Rep's pipeline: since the base, by number and by ref, the
 answer reads the new definition and its definition_changed caveat compares the pending catalog with the base (rc6
 _since_version, fix round 1 I4); the session's schema is not kept while installs are staged (rc6 keys it on the
 model). The expected values are the rc6 test's own assertions. ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/i4').
[| base pipeline answers |
 db := space newDatabase: 'x'.
 db run: [:t | t installModule: 'dc_base'].
 db run: [:t | | rep |
   s := t semanticSession.
   rep := s create: 'dc.Rep' with: { 'login' -> 'ann' }.
   #(#('100' 'open') #('50' 'won')) do: [:e |
     s create: 'dc.Deal' with: { 'amount' -> (Decimal fromString: e first). 'stage' -> e last. 'owner' -> rep }]].
 tr := db newTransaction.
 s := tr semanticSession.
 base := s version.
 pipeline := [:since | Dictionary new at: 'from' put: #('extent' 'dc.Rep'); at: 'aggregate' put: #('sum' #('attr' 'pipeline'));
   at: 'since' put: since; yourself].
 answers := OrderedCollection new.
 answers add: ((s query: (pipeline value: (base at: 'number'))) at: 'caveats' ifAbsent: [#()]) size.
 tr installModule: 'dc_won'.
 { base at: 'number'. base at: 'ref' } do: [:since | | answer caveat |
   answer := s query: (pipeline value: since).
   caveat := ((answer at: 'caveats' ifAbsent: [#()]) select: [:cv | (cv at: 'kind') = 'definition_changed'])
     detect: [:cv | (cv at: 'element') = 'dc.Rep.pipeline'] ifNone: [nil].
   answers add: { ((answer at: 'rows') collect: [:row | (row at: 'sum') printString]) asArray.
     caveat isNil ifTrue: [nil] ifFalse: [{ (caveat at: 'changed') asArray. (caveat at: 'statements') asArray.
       ((caveat at: 'since') at: 'number') = (base at: 'number') and: [((caveat at: 'since') at: 'ref') = (base at: 'ref')].
       ((caveat at: 'version') at: 'number') = (base at: 'number') and: [((caveat at: 'version') at: 'ref') = (base at: 'ref')] }] }].
 c that: 'rc6 test_i4_a_transaction_s_pending_install_is_compared_with_its_base: nothing pending first; then, by number and by ref, the sum 150 and the caveat on dc.Rep.pipeline (expression, meaning; since and version the base)'
   is: answers asArray
   equals: { 0. { #('150'). { #('expression' 'meaning'). #(). true. true } }. { #('150'). { #('expression' 'meaning'). #(). true. true } } }.
 tr abort]
  ensure: [space close].

"Without the rc6 venv the rest is skipped, honestly: the runner counts a last line 'SKIP: ...' as a skip."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  c report = 'ok 7' ifFalse: [c report displayNl. Smalltalk exit: 1].
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 16 checks not run' displayNl.
  Smalltalk exit: 0].

"=== the cases, each step's outcome compared with rc6's ==="
mine := EntityCases run: cases group: 'writes' in: tree.
theirs := EntityCases rc6: cases group: 'writes'.
c that: 'rc6 ran the cases of the group writes' is: (theirs notNil and: [theirs size = mine size]) equals: true.
#('create_link_and_propagate' 'create_refusals' 'update_refusals' 'link_and_unlink' 'commit_cardinality') do: [:name |
  | a b |
  a := mine detect: [:x | x first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:x | x first = name] ifNone: [{ name. #('<missing>') }].
  c that: 'every step of the case ' , name , ' answers or refuses as rc6''s does'
    is: (EntityCases differences: { a } from: { b }) equals: #()].

"=== rc6 test_semantic_relations.py test_a_maintained_aggregate_added_to_existing_entities_is_computed_then_maintained,
 its write half (fix round 1): ew_late adds maintained aggregates to types with entities; before a write maintains
 one it is computed and not stored; the first write that moves it seeds it by one evaluation plus the delta (a
 create, a link), a member's change of contribution seeds it settled (the evaluation already sees the change), and
 every later write moves it by deltas (group 'late') ==="
mine := EntityCases run: cases group: 'late' in: tree.
theirs := EntityCases rc6: cases group: 'late'.
c that: 'rc6 test_a_maintained_aggregate_added_to_existing_entities_is_computed_then_maintained: every step answers as rc6''s does (computed, not stored, then seeded and maintained)'
  is: ((theirs notNil and: [theirs size = mine size])
    ifTrue: [EntityCases differences: mine from: theirs] ifFalse: [#('rc6 ran no late case')]) equals: #().

"=== the rows of test_semantic_uml.py routed here: an install's audit and check_installed over entities protoBaseST
 writes (group 'uml', over rc6's acme_uml modules: tests/fixtures/modules/uml_fixtures.st, rc6's
 tests/unit/semantic_modules/acme_uml.py read from the tag). Each case is the body of the rc6 test it names. ==="
mine := EntityCases run: cases group: 'uml' in: tree.
theirs := EntityCases rc6: cases group: 'uml'.
c that: 'rc6 ran the cases of the group uml' is: (theirs notNil and: [theirs size = mine size]) equals: true.
umlCase := [:name | | a b |
  a := mine detect: [:x | x first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:x | x first = name] ifNone: [{ name. #('<missing>') }].
  EntityCases differences: { a } from: { b }].
c that: 'rc6 test_an_install_adding_a_lower_bound_is_refused_over_a_stored_entity_that_violates_it: every step answers or refuses as rc6''s does'
  is: (umlCase value: 'uml_lower_bound_refused_over_a_violator') equals: #().
c that: 'rc6 test_an_install_adding_a_lower_bound_is_accepted_over_conforming_entities: every step answers or refuses as rc6''s does'
  is: (umlCase value: 'uml_lower_bound_accepted_over_conforming_entities') equals: #().
c that: 'rc6 test_a_concurrent_violating_write_conflicts_the_auditing_install: every step answers or refuses as rc6''s does'
  is: (umlCase value: 'uml_concurrent_violating_write_conflicts_the_auditing_install') equals: #().
c that: 'rc6 test_an_install_adding_a_required_field_is_audited: every step answers or refuses as rc6''s does'
  is: (umlCase value: 'uml_required_field_audited') equals: #().
c that: 'rc6 test_an_entity_written_in_the_installing_transaction_meets_the_added_required_field: every step answers or refuses as rc6''s does'
  is: (umlCase value: 'uml_entity_written_in_the_installing_transaction_meets_the_added_required_field') equals: #().

"=== rc6 test_semantic_classes.py test_semantic_class_records_keep_their_type_name_and_no_p: a record of a type of the
 catalog is saved as rc6 saves a record of its semantic class (P5-4): the format-4 envelope t, oid, s, its tag the
 type name, no parents, no feature, a segment of version 4; the bytes rc6's own codec builds for the same oid. ==="
[| dir storage record ptr payload segmentBytes expected |
 dir := (OSProcess run: 'mktemp' arguments: { '-d'. tree , '/classes.XXXXXX' }) output trimSeparators.
 storage := PBFileStorage path: dir.
 [record := PBEntityRecord typeName: 'acme.sales.Order'
    state: (PBFrozenDict withAssociations: { 'number' -> 7. 'state' -> 'open' }) parents: nil.
  ptr := storage save: record.
  storage flushSegment.
  payload := ((storage recordsOfSegment: ptr segmentHex) detect: [:r | (r at: 1) = ptr offset]) at: 3.
  segmentBytes := (FileReference path: dir , '/' , ptr segmentHex , '.seg') binaryContents.
  expected := OSProcess run: 'bash' arguments: { '-c'.
    'source ../interop/env_rc6.sh && PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" -c "$1" "$2"'. 'classes'.
    'import msgpack, sys
from proto_db.core import codec
from proto_db.core.atom import type_tag
print(msgpack.packb({"t": type_tag("acme.sales.Order"), "oid": bytes.fromhex(sys.argv[1]),
                    "s": codec.encode_state({"number": 7, "state": "open"}, lambda a: a.atom_pointer)},
                   use_bin_type=True).hex())'. record oid hex }.
  c that: 'rc6 test_semantic_class_records_keep_their_type_name_and_no_p: the bytes rc6 expects, a segment of version 4, no feature, the tag the type name, no parents'
    is: { payload hex. (PBSegmentHeader decode: segmentBytes) version. (PBFormat featuresOf: record) size.
      PBAtom _tagOf: record. record _persistedParents isEmptyOrNil }
    equals: { expected output trimSeparators. 4. 0. 'acme.sales.Order'. true }]
   ensure: [storage close]] value.

"=== the crossed half: a space protoBaseST wrote with these operations, read by rc6 ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/crossed').
[db := space newDatabase: 'ew'.
 db run: [:t | t installModule: 'ew_base'].
 c that: 'protoBaseST writes the crossed space through create:with:, link:role:to: and update:with:'
   is: (refusal value: [
     db run: [:t | | r i m |
       s := t semanticSession.
       r := s create: 'ew.Region' with: { 'name' -> 'North' }.
       shop := s create: 'ew.Shop' with: { 'name' -> 'Main'. 'city' -> 'Lyon'. 'region' -> r }.
       item := s create: 'ew.Item' with: { 'label' -> 'bolt'. 'qty' -> 3. 'price' -> (Decimal fromString: '1.50').
         'note' -> PBUnknown default. 'shop' -> shop }.
       i := s create: 'ew.Item' with: { 'label' -> 'nut'. 'qty' -> 4. 'active' -> false. 'shop' -> shop }.
       m := s create: 'ew.Maker' with: { 'name' -> 'Acme' }.
       s link: item role: 'maker' to: m.
       s create: 'ew.Tag' with: { 'name' -> 'spare'. 'code' -> 7 }].
     db run: [:t | t semanticSession update: item with: { 'qty' -> 5 }]])
   equals: 'no error']
  ensure: [space close].
modules := (FileReference path: '../interop/rc6_entity_modules') fullName.
crossed := OSProcess run: 'bash' arguments: { '-c'. 'PYTHONPATH="$1" bash ../interop/st_semantic_to_py.sh --written "$2" entity-writes'.
  'crossed'. modules. tree , '/crossed' }.
crossed exitCode = 0 ifFalse: [crossed output displayNl].
c that: 'st_semantic_to_py.sh --written over the space the entity writes made: rc6''s verifier, identical dumps, rc6''s sweeps answered alike, the catalog recomposed'
  is: { crossed exitCode. (crossed output lines select: [:l | l beginsWith: 'ok: check']) size } equals: #(0 3).
c report displayNl.
