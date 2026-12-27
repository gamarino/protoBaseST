"EXPECT: ok 14"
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

| c scratch tree refusal cases mine theirs space db tr s ann written crossed modules shop item |
c := Check new.
refusal := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }]].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/entity-writes.XXXXXX' }) output trimSeparators.
cases := '../fixtures/entity_write_cases.json'.

"=== the gate: a write that reaches a feature a later task enables is refused with its text (P5-2) ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/gate').
[db := space newDatabase: 'erp'.
 db run: [:t | t installModule: 'erp_model'].
 tr := db newTransaction.
 s := tr semanticSession.
 c that: 'create of an erp.Opportunity, whose type declares an enforced invariant, is refused with the text of the feature invariants (Task 11)'
   is: (refusal value: [s create: 'erp.Opportunity' with: { 'title' -> 'Deal' }])
   equals: { #PBNotSupportedError. PBSemanticWriteGate textOf: #(#invariants) }.
 c that: 'create of an erp.User, which reaches the invariant through its ends, is refused with the same text'
   is: (refusal value: [s create: 'erp.User' with: { 'name' -> 'ann' }])
   equals: { #PBNotSupportedError. PBSemanticWriteGate textOf: #(#invariants) }.
 c that: 'relate: stays refused with its operation''s text (Task 10)'
   is: (refusal value: [s relate: 'erp.Opportunity' with: #()])
   equals: { #PBNotSupportedError. PBSemanticWriteGate textOf: #relate }.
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

"Without the rc6 venv the rest is skipped, honestly: the runner counts a last line 'SKIP: ...' as a skip."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  c report = 'ok 6' ifFalse: [c report displayNl. Smalltalk exit: 1].
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 8 checks not run' displayNl.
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
