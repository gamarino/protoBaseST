"EXPECT: ok 22"
"The relationship writes of phase 5, Task 10: relate:with: and unrelate:with: of a semantic session over a
 transaction, the end indexes they and the entity writes keep (a member attribute index, a maintained key re-keyed by
 link and update), the relationship keys and periods checked, the identity install audit (proto_db v2.0.0rc6
 semantic/entities.py Operations.relate :1731, unrelate :1877, _unrelate_identified :1953, _atom_ends :1989, _EndIndex
 :371, keyed_ends :624, _key, _entry, _find, _with_member :1453, _rekey :1481, _owner_of, _check_operation :2170;
 semantic/constraints.py check_period :149, check_relationship_keys :409, _rekeyed_owner_end :460, _key_violation
 :490, check_relationship_invariants :610; semantic/migrations.py _audit_identity :924, _audit_keys :991).

 The rc6 rows routed here are ported with their own assertions as the expected values; then the writes run as cases
 (tests/fixtures/entity_write_cases.json, group 'relations', over rc6's acme_keyed, acme_identified and
 acme_valid_time modules: tests/unit/_acmefixtures.st, and rc6's files read from the tag), every step's outcome
 compared exactly with rc6's (_entitycases.st, tests/interop/py_rc6_entity_writes.py). The crossed half of these
 writes is tests/interop/st_relationship_writes_to_py.sh (a space protoBaseST writes, checked by rc6). What the gate
 still refuses (an atom of a relationship with an enforced invariant, Task 11; a version-bound role, Task 11) is
 refused with its feature's text, at relate and at the commit that would add such an atom (decision P5-33). Without
 the rc6 interop venv the file ends with a SKIP line after the checks that need no rc6."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.
Import from: '_acmefixtures'.

| c scratch tree refusal cases mine theirs space db tr s rd caseOf |
c := Check new.
refusal := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }]].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/entity-relations.XXXXXX' }) output trimSeparators.
cases := '../fixtures/entity_write_cases.json'.

"=== the gate: Task 10 enables its operations and features, each with every rc6 check behind it; the rest stays ==="
c that: 'the gate enables relate, unrelate, supersede and the features keys, periods, identity, lineage and endIndex (Task 10)'
  is: (#(#relate #unrelate #supersede #(#keys) #(#periods) #(#identity) #(#lineage) #(#endIndex)) collect: [:key |
    ((PBSemanticWriteGate rowOf: key in: PBSemanticWriteGate table) at: 2)])
  equals: #(#enabled #enabled #enabled #enabled #enabled #enabled #enabled #enabled).
c that: 'the version binding, the invariants and the relationship invariants are enabled by Task 11'
  is: (#(#(#versionBinding) #(#invariants) #(#relationshipInvariants)) collect: [:key |
    ((PBSemanticWriteGate rowOf: key in: PBSemanticWriteGate table) at: 2) == #enabled])
  equals: #(true true true).

"=== rc6 test_semantic_relationship_rules.py, the four install rows decision P5-33 re-deferred to Task 11: an atom of
 a relationship that gains a structural invariant is never written unchecked: relate checks it (check_atom), the
 install audit evaluates it over the stored atoms (_audit_atoms), and the commit checks an atom related before the
 install in the same transaction (check_relationship_invariants). The expected values are the rc6 tests' own
 assertions. ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/rules').
[| g d related installed |
 db := space newDatabase: 'rel'.
 db run: [:t | t installModule: 'acme_rel_base'].
 db run: [:t | | ss |
   ss := t semanticSession.
   g := ss create: 'acme.rel.Good' with: { 'name' -> 'g' }.
   d := ss create: 'acme.rel.Depot' with: { 'name' -> 'd' }].
 related := [:qty | db run: [:t | t semanticSession relate: 'acme.rel.Lot' with: { 'good' -> g. 'depot' -> d. 'qty' -> qty }]].
 installed := [(db newTransaction installedModules includes: 'acme_rel_positive')].
 tr := db newTransaction.
 tr semanticSession relate: 'acme.rel.Lot' with: { 'good' -> g. 'depot' -> d. 'qty' -> 0 }.
 tr installModule: 'acme_rel_positive'.
 c that: 'rc6 test_an_atom_related_before_the_install_in_its_transaction_meets_the_added_invariant: relate then install, the commit is refused naming positive_lot'
   is: ([tr commit. nil] on: PBConstraintError do: [:e | e return: e constraint]) equals: 'positive_lot'.
 c that: 'rc6 test_an_atom_related_before_the_install_in_its_transaction_meets_the_added_invariant: the refused install is not installed'
   is: installed value equals: false.
 c that: 'rc6 test_an_atom_related_before_the_install_in_its_transaction_meets_the_added_invariant: install then relate is refused (ProtoConstraintError)'
   is: (refusal value: [db run: [:t | t installModule: 'acme_rel_positive'.
     t semanticSession relate: 'acme.rel.Lot' with: { 'good' -> g. 'depot' -> d. 'qty' -> 0 }]]) first
   equals: #PBConstraintError.
 related value: 0.
 related value: 3.
 c that: 'rc6 test_an_install_adding_a_structural_invariant_over_violating_atoms_is_refused: 1 stored atom does not satisfy the structural invariant positive_lot'
   is: ([:r | { r first. (r last includesSubstring: '1 stored atom does not satisfy').
       (r last includesSubstring: 'the structural invariant ''positive_lot''') }]
     value: (refusal value: [db run: [:t | t installModule: 'acme_rel_positive']]))
   equals: #(#PBValidationError true true).
 c that: 'rc6 test_an_install_adding_a_structural_invariant_over_violating_atoms_is_refused: not installed'
   is: installed value equals: false.
 db run: [:t | t semanticSession unrelate: 'acme.rel.Lot' with: { 'good' -> g. 'depot' -> d. 'qty' -> 0 }].
 db run: [:t | t installModule: 'acme_rel_positive'].
 c that: 'rc6 test_an_install_adding_a_structural_invariant_over_conforming_atoms_is_accepted: installed once the violating atom is unrelated'
   is: installed value equals: true.
 c that: 'rc6 test_an_install_adding_a_structural_invariant_over_conforming_atoms_is_accepted: a violating relate is then refused (ProtoConstraintError)'
   is: (refusal value: [related value: 0]) first equals: #PBConstraintError]
  ensure: [space close].
space := PBObjectSpace storage: (PBFileStorage path: tree , '/rules-race').
[| g d installing |
 db := space newDatabase: 'rel'.
 db run: [:t | t installModule: 'acme_rel_base'].
 db run: [:t | | ss |
   ss := t semanticSession.
   g := ss create: 'acme.rel.Good' with: { 'name' -> 'g' }.
   d := ss create: 'acme.rel.Depot' with: { 'name' -> 'd' }.
   ss relate: 'acme.rel.Lot' with: { 'good' -> g. 'depot' -> d. 'qty' -> 3 }].
 installing := db newTransaction.
 installing installModule: 'acme_rel_positive'.
 db run: [:t | t semanticSession relate: 'acme.rel.Lot' with: { 'good' -> g. 'depot' -> d. 'qty' -> 0 }].
 c that: 'rc6 test_a_concurrent_violating_relate_conflicts_the_install: the install''s commit conflicts'
   is: (refusal value: [installing commit]) first equals: #PBConflictError.
 c that: 'rc6 test_a_concurrent_violating_relate_conflicts_the_install: its retry is refused, 1 stored atom'
   is: ((refusal value: [db run: [:t | t installModule: 'acme_rel_positive']]) last includesSubstring: '1 stored atom')
   equals: true]
  ensure: [space close].

"=== rc6 test_semantic_relations.py test_a_maintained_key_through_an_entity_role_is_rekeyed_by_link_and_update: a
 maintained key through the members' identity role (Shelf.items, index_by maker.name): the entries re-keyed by link,
 by update of the keyed attribute and by unlink, the query answered through the key's index, the maintained aggregates
 moved by an unlink and by a member's update. The expected values are the rc6 test's own assertions. ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/keyed').
[| keys shelf acme other light heavy found q answers navigated |
 db := space newDatabase: 'k'.
 db run: [:t | t installModule: 'acme_keyed'].
 tr := db newTransaction.
 s := tr semanticSession.
 rd := PBEntityReader on: s.
 "rc6 _keys: (entry.key or '<none>', the member's weight), sorted"
 keys := [:sh | | out |
   out := OrderedCollection new.
   (rd navigate: 'items' from: sh) collection do: [:e |
     out add: { e _stateAt: 'key' ifAbsent: ['<none>']. (rd versionAt: (e _stateAt: 'member' ifAbsent: [nil]) name) attribute: 'weight' }].
   (out asArray asSortedCollection: [:a :b | a first < b first or: [a first = b first and: [a last <= b last]]]) asArray].
 answers := OrderedCollection new.
 shelf := (s create: 'acme.keyed.Shelf' with: { 'label' -> 'top' }) entity.
 acme := (s create: 'acme.keyed.Maker' with: { 'name' -> 'acme' }) entity.
 other := (s create: 'acme.keyed.Maker' with: { 'name' -> 'other' }) entity.
 light := (s create: 'acme.keyed.Item' with: { 'weight' -> 1. 'shelf' -> shelf. 'maker' -> acme }) entity.
 heavy := (s create: 'acme.keyed.Item' with: { 'weight' -> 5. 'shelf' -> shelf }) entity.
 answers add: (keys value: shelf).
 navigated := ((rd navigate: 'items' from: shelf) asArray collect: [:v | v entity name]) asArray.
 answers add: (navigated = { light name. heavy name } or: [navigated = { heavy name. light name }]).
 s link: heavy role: 'maker' to: other.
 answers add: (keys value: shelf).
 s update: acme with: { 'name' -> 'zeta' }.
 answers add: (keys value: shelf).
 s unlink: heavy role: 'maker' from: other.
 answers add: (keys value: shelf).
 q := Dictionary new.
 q at: 'from' put: { 'via'. { 'cell'. shelf name }. 'items' }.
 q at: 'where' put: #('==' #('attr' 'maker' 'name') #('const' 'zeta')).
 found := s query: q.
 answers add: { ((found at: 'rows') collect: [:v | v entity name]) asArray = { light name }.
   ((found at: 'explain') at: 'indexed') notEmpty }.
 answers add: { (rd versionAt: shelf name) attribute: 'weight'. (rd versionAt: shelf name) attribute: 'count' }.
 s unlink: shelf role: 'items' from: light.
 answers add: (keys value: shelf).
 answers add: { (rd versionAt: shelf name) attribute: 'weight'. (rd versionAt: shelf name) attribute: 'count' }.
 s update: heavy with: { 'weight' -> 7 }.
 answers add: ((rd versionAt: shelf name) attribute: 'weight').
 c that: 'test_a_maintained_key_through_an_entity_role_is_rekeyed_by_link_and_update'
   is: answers asArray
   equals: { #(#('<none>' 5) #('acme' 1)). true. #(#('acme' 1) #('other' 5)). #(#('other' 5) #('zeta' 1)).
     #(#('<none>' 5) #('zeta' 1)). #(true true). #(6 2). #(#('<none>' 5)). #(5 1). 7 }.
 tr abort]
  ensure: [space close].

"=== rc6 test_semantic_relations.py test_a_member_attribute_index_and_a_refused_shape: thirty Placement atoms related
 into an end indexed by the member attribute slot (RangeIndex by_slot), a query answered through it, the navigation
 back from an item, and an index over entity handles refused at the link, nothing written. The expected values are the
 rc6 test's own assertions. ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/placement').
[| shelf maker items q found answers |
 db := space newDatabase: 'k'.
 db run: [:t | t installModule: 'acme_keyed'].
 tr := db newTransaction.
 s := tr semanticSession.
 rd := PBEntityReader on: s.
 answers := OrderedCollection new.
 shelf := (s create: 'acme.keyed.Shelf' with: #()) entity.
 maker := (s create: 'acme.keyed.Maker' with: { 'name' -> 'm' }) entity.
 items := (0 to: 29) asArray collect: [:w |
   (s create: 'acme.keyed.Item' with: { 'weight' -> w. 'shelf' -> shelf. 'maker' -> maker }) entity].
 items doWithIndex: [:item :i |
   s relate: 'acme.keyed.Placement' with: { 'shelf' -> shelf. 'item' -> item. 'slot' -> (i - 1) }].
 answers add: (rd navigate: 'placements' from: shelf) collection indexNames asArray.
 q := Dictionary new.
 q at: 'from' put: { 'via'. { 'cell'. shelf name }. 'placements' }.
 q at: 'where' put: #('==' #('attr' 'slot') #('const' 3)).
 q at: 'select' put: #('slot').
 found := s query: q.
 answers add: { ((found at: 'rows') collect: [:row | row at: 'slot']) asArray.
   (EntityCases indexesUsed: (found at: 'explain')) includes: 'by_slot' }.
 answers add: ((rd navigate: 'placements' from: (items at: 4)) asArray collect: [:v | (v attribute: 'item') entity name]) asArray
   = { (items at: 4) name }.
 answers add: (refusal value: [s link: maker role: 'tagged' to: items first]) first.
 answers add: (rd navigate: 'tagged' from: maker) collection isNil.
 c that: 'test_a_member_attribute_index_and_a_refused_shape'
   is: answers asArray
   equals: #(#('by_slot') #(#(3) true) true #PBNotSupportedError true).
 tr abort]
  ensure: [space close].

"=== rc6 test_semantic_relationship_identity.py
 test_an_install_that_makes_a_stored_relationship_identified_is_refused_while_it_has_atoms: acme_idn_flip makes the
 stored relationship acme.idn.Pick identified; refused while an atom is stored (its text names the relationship, the
 stored atoms and unrelate), installed once the atom is unrelated; an identified atom then lives in a cell of its own.
 The expected values are the rc6 test's own assertions. ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/flip').
[| pick bin refused tool version |
 db := space newDatabase: 'flip'.
 db run: [:t | t installModule: 'acme_idn_plain'].
 pick := db run: [:t | | ss |
   ss := t semanticSession.
   bin := ss create: 'acme.idn.Bin' with: { 'name' -> 'b' }.
   ss relate: 'acme.idn.Pick' with: { 'bin' -> bin. 'tool' -> (ss create: 'acme.idn.Tool' with: { 'name' -> 't' }). 'qty' -> 1 }].
 refused := refusal value: [db run: [:t | t installModule: 'acme_idn_flip']].
 c that: 'test_an_install_that_makes_a_stored_relationship_identified_is_refused_while_it_has_atoms'
   is: { refused first. (refused last includesSubstring: 'acme.idn.Pick'). (refused last includesSubstring: 'stored').
     (refused last includesSubstring: 'unrelate'). ((db newTransaction installedModules collect: [:m | m asString]) includes: 'acme_idn_flip').
     refusal value: [db run: [:t | t semanticSession unrelate: pick with: #()]].
     refusal value: [db run: [:t | t installModule: 'acme_idn_flip']].
     [tool := db run: [:t | t semanticSession create: 'acme.idn.Tool' with: { 'name' -> 'u' }].
      version := db run: [:t | t semanticSession relate: 'acme.idn.Pick' with: { 'bin' -> bin. 'tool' -> tool. 'qty' -> 2 }].
      version entity name beginsWith: 'acme.idn.Pick#'] value }
   equals: #(#PBValidationError true true true false 'no error' 'no error' true)]
  ensure: [space close].

"Without the rc6 venv the rest is skipped, honestly: the runner counts a last line 'SKIP: ...' as a skip."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  c report = 'ok 7' ifFalse: [c report displayNl. Smalltalk exit: 1].
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 8 checks not run' displayNl.
  Smalltalk exit: 0].

"=== the cases, each step's outcome compared with rc6's: a maintained key re-keyed and its index read, a member
 attribute index kept by relate and unrelate, atoms without identity related and unrelated (by roles and fields, by
 version) with their refusals, the identity install audit over stored atoms, the period install audit over stored
 records, the periods checked by each operation and the relationship key checked at commit over periods ==="
mine := EntityCases run: cases group: 'relations' in: tree.
theirs := EntityCases rc6: cases group: 'relations'.
c that: 'rc6 ran the cases of the group relations' is: (theirs notNil and: [theirs size = mine size]) equals: true.
caseOf := [:name | | a b |
  a := mine detect: [:x | x first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:x | x first = name] ifNone: [{ name. #('<missing>') }].
  EntityCases differences: { a } from: { b }].
#('keyed_end_rekeyed' 'placement_index_and_refused_shape' 'plain_relate_and_unrelate'
  'identity_install_over_stored_atoms' 'period_install_over_stored_records' 'periods_checked_by_the_operation'
  'keys_checked_at_commit_over_periods') do: [:name |
  c that: 'every step of the case ' , name , ' answers or refuses as rc6''s does' is: (caseOf value: name) equals: #()].
c report displayNl.
