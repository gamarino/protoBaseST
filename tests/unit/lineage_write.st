"EXPECT: ok 6"
"Valid time written, phase 5, Task 10: supersede:at:with: of a semantic session over a transaction (one operation:
 the atom's end set to the instant, its successor related from then with the atom's roles and fields updated, the two
 linked in their lineage), the lineage it links (~predecessors and ~successors, written by supersede only and kept by
 every rewrite, never listed as fields; D111), the undo of a supersede by unrelating the lineage's last member, and the
 install audit of a period given to a stored type (proto_db v2.0.0rc6 semantic/entities.py Operations.supersede :1775,
 link_lineage :1835, lineage_links :1075, with_links :1082, _unrelate_identified :1953; semantic/migrations.py
 _audit_periods; semantic/constraints.py check_period :149).

 The rc6 rows routed here are ported with their own assertions as the expected values; then the writes run as cases
 (tests/fixtures/entity_write_cases.json, group 'lineage', over rc6's acme_valid_time module: tests/unit/
 _acmefixtures.st, and rc6's file read from the tag), every step's outcome compared exactly with rc6's
 (_entitycases.st, tests/interop/py_rc6_entity_writes.py). The crossed half is
 tests/interop/st_relationship_writes_to_py.sh, whose scenario supersedes twice and unrelates the last member. Without
 the rc6 interop venv the file ends with a SKIP line after the checks that need no rc6."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.
Import from: '_acmefixtures'.

| c scratch tree refusal cases mine theirs space db caseOf date |
c := Check new.
refusal := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }]].
date := [:y :m :d | CalendarDate year: y month: m day: d].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/lineage-write.XXXXXX' }) output trimSeparators.
cases := '../fixtures/entity_write_cases.json'.

"=== rc6 test_semantic_valid_time.py test_an_install_that_gives_a_stored_type_a_period_is_refused_while_it_has_records:
 acme_vt_late gives the stored type acme.vt.Product a period; refused while a product is stored (the text names the
 type and the stored records), accepted on a database without one, where the type's period starts at valid_from. The
 expected values are the rc6 test's own assertions. ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/late').
[| product refused fresh |
 db := space newDatabase: 'late'.
 db run: [:t | t installModule: 'acme_vt'].
 product := db run: [:t | t semanticSession create: 'acme.vt.Product' with: { 'name' -> 'bolt' }].
 refused := refusal value: [db run: [:t | t installModule: 'acme_vt_late']].
 fresh := space newDatabase: 'late_fresh'.
 fresh run: [:t | t installModule: 'acme_vt'].
 fresh run: [:t | t installModule: 'acme_vt_late'].
 c that: 'test_an_install_that_gives_a_stored_type_a_period_is_refused_while_it_has_records'
   is: { refused first. refused last includesSubstring: 'acme.vt.Product'. refused last includesSubstring: 'stored'.
     (((fresh newTransaction semanticSession describe: 'acme.vt.Product') at: 'validity') at: 'start'). product notNil }
   equals: #(#PBValidationError true true 'valid_from' true)]
  ensure: [space close].

"=== rc6 test_semantic_valid_time.py test_supersede_refuses_an_entity_and_a_type_without_a_period: an entity's period
 is its existence (supersede of a contract is refused, naming its end field valid_to), and a type without a period
 has nothing to supersede. The expected values are the rc6 test's own assertions. ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/refusals').
[| w version entity none |
 db := space newDatabase: 'vt'.
 db run: [:t | t installModule: 'acme_vt'].
 w := db run: [:t | | ss |
   ss := t semanticSession.
   { ss create: 'acme.vt.Customer' with: { 'name' -> 'ann' }. ss create: 'acme.vt.Product' with: { 'name' -> 'bolt' } }].
 version := db run: [:t | t semanticSession create: 'acme.vt.Contract'
   with: { 'customer' -> w first. 'number' -> 1. 'fee' -> 1. 'valid_from' -> (date value: 2026 value: 1 value: 1) }].
 entity := refusal value: [db run: [:t | t semanticSession supersede: version at: (date value: 2026 value: 6 value: 1) with: #()]].
 none := refusal value: [db run: [:t | t semanticSession supersede: w last at: (date value: 2026 value: 6 value: 1) with: #()]].
 c that: 'test_supersede_refuses_an_entity_and_a_type_without_a_period'
   is: { entity first. entity last includesSubstring: 'existence'. entity last includesSubstring: 'valid_to'.
     none first. none last includesSubstring: 'no period' }
   equals: #(#PBValidationError true true #PBValidationError true)]
  ensure: [space close].

"=== the lineage keys are written by supersede only and kept by every rewrite (D111): an update of a superseded atom
 keeps its ~successors and its successor's ~predecessors; neither is a field (describe lists no lineage key), and a
 write naming one is refused as an undeclared name ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/links').
[| w first second kept named |
 db := space newDatabase: 'vt'.
 db run: [:t | t installModule: 'acme_vt'].
 w := db run: [:t | | ss |
   ss := t semanticSession.
   { ss create: 'acme.vt.PriceList' with: { 'name' -> 'retail' }. ss create: 'acme.vt.Product' with: { 'name' -> 'bolt' } }].
 first := db run: [:t | t semanticSession relate: 'acme.vt.Price'
   with: { 'pricelist' -> w first. 'product' -> w last. 'price' -> 100. 'starts' -> (date value: 2026 value: 1 value: 1) }].
 second := db run: [:t | t semanticSession supersede: first at: (date value: 2026 value: 6 value: 1) with: { 'price' -> 90 }].
 db run: [:t | t semanticSession update: first entity with: { 'price' -> 101 }].
 db run: [:t | t semanticSession update: second entity with: { 'price' -> 91 }].
 kept := db run: [:t | | a b |
   a := t getMutable: first entity name.
   b := t getMutable: second entity name.
   { (PBLineage linksOf: a key: PBLineage successorsKey) collect: [:h | h name].
     (PBLineage linksOf: b key: PBLineage predecessorsKey) collect: [:h | h name].
     (a _stateAt: PBLineage predecessorsKey ifAbsent: [nil]) isNil.
     (((t semanticSession describe: 'acme.vt.Price') at: 'attributes') anySatisfy: [:e |
       PBLineage keys includes: (e at: 'name')]) }].
 named := refusal value: [db run: [:t | t semanticSession update: first entity with: { PBLineage successorsKey -> #() }]].
 c that: 'an update of either member keeps the lineage links supersede wrote; no lineage key is a field, and naming one is refused'
   is: { kept. named first }
   equals: { { { second entity name }. { first entity name }. true. false }. #PBValidationError }]
  ensure: [space close].

"Without the rc6 venv the rest is skipped, honestly: the runner counts a last line 'SKIP: ...' as a skip."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  c report = 'ok 3' ifFalse: [c report displayNl. Smalltalk exit: 1].
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 3 checks not run' displayNl.
  Smalltalk exit: 0].

"=== the cases, each step's outcome compared with rc6's: supersede twice, the lineage of each member, the refusals
 of unrelating a member with successors, the undo of a supersede by unrelating the last member; and supersede's
 refusals (an entity, a type without a period, an instant outside the period or of another kind, a role or a bound
 of the period among the changes, an undeclared field), each undoing its whole operation ==="
mine := EntityCases run: cases group: 'lineage' in: tree.
theirs := EntityCases rc6: cases group: 'lineage'.
c that: 'rc6 ran the cases of the group lineage' is: (theirs notNil and: [theirs size = mine size]) equals: true.
caseOf := [:name | | a b |
  a := mine detect: [:x | x first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:x | x first = name] ifNone: [{ name. #('<missing>') }].
  EntityCases differences: { a } from: { b }].
#('supersede_and_lineage' 'supersede_refusals') do: [:name |
  c that: 'every step of the case ' , name , ' answers or refuses as rc6''s does' is: (caseOf value: name) equals: #()].
c report displayNl.
