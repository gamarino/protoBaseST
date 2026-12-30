"EXPECT: ok 42"
"Migrations, perennial names and the catalog changes a migration makes (phase 5, Task 15): proto_db v2.0.0rc6
 semantic/migrations.py declared :1004 with check_declarable :1086 and the op checks (relax, tighten,
 attribute_to_role, relation_to_relationship, promote_note), check_free_name :2141 (E3, perennial names), the closed
 aliases of a complete rename, the composition of a migration in force (session.py declare_migration :1179, replace
 :1121 and retract :1145 for a migration and a data extension).
 Each case of tests/fixtures/migration_cases.json runs on both sides (tests/unit/_entitycases.st and
 tests/interop/py_rc6_entity_writes.py) and every step's outcome (an answer, or a refusal's class and text) is
 compared exactly with rc6's; a check names the rc6 test the cases transcribe (a parametrized test is one case per
 parameter, all in one check). The group and cluster modes of every group are migrations_modes_group_*.st and
 migrations_modes_cluster_*.st (_task15modes.st).
 The groups:
   task15_migrations   test_semantic_migrations.py: an alias written until its rename is complete, a renamed or retired
                       name never reused (by a statement, a later module, a new subtype or a supertype extension), what
                       a migration reads and writes, a write racing an acceptance, an indexed renamed field
   task15_names        test_semantic_concept_names.py, test_semantic_data_types.py, test_semantic_expression_kinds.py
                       and test_semantic_relationship_identity.py rows: a data extension against a defined concept's
                       name, a data type's later extension and a retired type, a data computed over a float, a relation
                       never migrated to an identified relationship
   task15_uml          test_semantic_uml.py rows: the audited way of a rule, what a data module may not add
   task15_relationship_rules
                       test_semantic_relationship_rules.py rows: atoms read through a rename, promotions of a
                       relationship invariant
 Then what protoBaseST checks alone: a conversion is refused with the space root held, a Migration record is
 semantic_evolution (format 8) and a reader of format 7 refuses the space, an entity record's envelope names no
 writing version."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree cases mine theirs caseOf check ann dir space db item sid tr reader refused features pointer envelope answer |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/migrations-write.XXXXXX' }) output trimSeparators.
cases := '../fixtures/migration_cases.json'.
"The cases are pinned (decision P5-3): tests/fixtures/record_migration_cases.sh regenerates them from
 tests/fixtures/migration_cases.py and checks the same count and digest."
c that: 'the migration cases hold the pinned count and SHA-256'
  is: { ((EntityCases json parse: cases asFileReference contents) at: 'cases') size.
    cases asFileReference binaryContents sha256 hex asLowercase }
  equals: #(172 '32d73585202d4f2e6853551fe64727441a90b033a0b6865c316a53a4802ecf36').
"Without the rc6 venv the rest is skipped, honestly (ledger line 246: the pin above runs first): the runner counts a
 last line 'SKIP: ...' as a skip."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  c report = 'ok 1' ifFalse: [c report displayNl. Smalltalk exit: 1].
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 41 checks not run' displayNl.
  Smalltalk exit: 0].
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases unorderedDifferences: { a } from: { b }].
"One check per rc6 test: every case that transcribes it (a parametrized test, a test over two databases) equal."
check := [:aLabel :aNames | c that: aLabel
  is: (aNames inject: #() into: [:all :name | all , (caseOf value: name) asArray]) equals: #()].

"=== migrations (crossed; group task15_migrations) ==="
mine := EntityCases run: cases group: 'task15_migrations' in: tree.
theirs := EntityCases rc6: cases group: 'task15_migrations'.
c that: 'rc6 ran the cases of the group task15_migrations' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_an_alias_is_written_until_complete_then_refused: every step answers or refuses as rc6''s does'
  value: #('an_alias_is_written_until_complete_then_refused').
check value: 'rc6 test_a_renamed_name_is_never_reused: every step answers or refuses as rc6''s does'
  value: #('a_renamed_name_is_never_reused').
check value: 'rc6 test_retiring_an_element_the_catalog_reads_is_refused: every step answers or refuses as rc6''s does'
  value: #('retiring_an_element_the_catalog_reads_is_refused').
check value: 'rc6 test_a_reclassification_is_not_a_migration_statement: every step answers or refuses as rc6''s does'
  value: #('a_reclassification_is_not_a_migration_statement').
check value: 'rc6 test_a_migration_is_never_retracted: every step answers or refuses as rc6''s does'
  value: #('a_migration_is_never_retracted').
check value: 'rc6 test_a_replacement_changes_the_state_only: every step answers or refuses as rc6''s does'
  value: #('a_replacement_changes_the_state_only').
check value: 'rc6 test_a_conversion_reads_the_stored_record_only: every step answers or refuses as rc6''s does'
  value: #('a_conversion_reads_the_stored_record_only').
check value: 'rc6 test_an_update_after_a_migration_writes_the_converted_shape: every step answers or refuses as rc6''s does'
  value: #('an_update_after_a_migration_writes_the_converted_shape').
check value: 'rc6 test_a_retired_element_is_refused_like_an_undeclared_name: every step answers or refuses as rc6''s does'
  value: #('a_retired_element_is_refused_like_an_undeclared_name').
check value: 'rc6 test_a_later_module_cannot_declare_a_renamed_or_retired_name: every step answers or refuses as rc6''s does'
  value: #('a_later_module_restates_a_name_before_any_migration' 'a_later_module_cannot_declare_a_renamed_or_retired_name').
check value: 'rc6 test_an_element_the_catalog_reads_is_renamed_and_its_old_name_keeps_resolving: every step answers or refuses as rc6''s does'
  value: #('an_element_the_catalog_reads_is_renamed_and_its_old_name_keeps_resolving').
check value: 'rc6 test_a_new_subtype_or_a_supertype_extension_cannot_reuse_a_perennial_name: every step answers or refuses as rc6''s does'
  value: #('a_new_subtype_or_a_supertype_extension_cannot_reuse_a_perennial_name').
check value: 'rc6 test_a_write_racing_the_acceptance_conflicts_and_its_retry_writes_the_new_shape: every step answers or refuses as rc6''s does'
  value: #('a_write_racing_the_acceptance_conflicts_and_its_retry_writes_the_new_shape').
check value: 'rc6 test_a_renamed_indexed_field_is_read_by_its_new_name: every step answers or refuses as rc6''s does'
  value: #('a_renamed_indexed_field_is_read_by_its_new_name').

"=== names, data types and kinds (crossed; group task15_names) ==="
mine := EntityCases run: cases group: 'task15_names' in: tree.
theirs := EntityCases rc6: cases group: 'task15_names'.
c that: 'rc6 ran the cases of the group task15_names' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_one_transaction_with_the_concept_and_a_data_extension_of_its_name_is_refused: every step answers or refuses as rc6''s does'
  value: #('one_transaction_with_the_concept_and_a_data_extension_of_its_name_is_refused_concept_first' 'one_transaction_with_the_concept_and_a_data_extension_of_its_name_is_refused_extension_first').
check value: 'rc6 test_a_data_extension_of_a_supertype_cannot_take_the_name_of_a_subtypes_concept: every step answers or refuses as rc6''s does'
  value: #('a_data_extension_of_a_supertype_cannot_take_the_name_of_a_subtypes_concept').
check value: 'rc6 test_a_later_data_extension_of_a_data_type_adds_no_required_field: every step answers or refuses as rc6''s does'
  value: #('a_later_data_extension_of_a_data_type_adds_no_required_field').
check value: 'rc6 test_a_retired_type_name_is_perennial_and_no_supertype: every step answers or refuses as rc6''s does'
  value: #('a_retired_type_name_is_perennial_and_no_supertype').
check value: 'a_space_view_gives_a_retired_data_type_its_supertypes, a case of protoBaseST''s own (Task 15 fix round 1: a space''s view of a data type retired after a version the process read): every step answers or refuses as rc6''s does'
  value: #('a_space_view_gives_a_retired_data_type_its_supertypes').
check value: 'rc6 test_a_data_module_computed_attribute_over_a_float_field_is_refused: every step answers or refuses as rc6''s does'
  value: #('a_data_module_computed_attribute_over_a_float_field_is_refused').
check value: 'E3 for a data type''s element and an attribute_to_role''s role named with the alias a rename left (rc6 check_declarable, a perennial name; fix wave, ledger line 238): every step answers or refuses as rc6''s does'
  value: #('a_data_type_element_cannot_take_a_renamed_alias' 'an_attribute_to_role_cannot_take_a_renamed_alias').
check value: 'rc6 test_a_relation_cannot_become_an_identified_relationship_by_migration: every step answers or refuses as rc6''s does'
  value: #('a_relation_cannot_become_an_identified_relationship_by_migration').

"=== UML additions (crossed; group task15_uml) ==="
mine := EntityCases run: cases group: 'task15_uml' in: tree.
theirs := EntityCases rc6: cases group: 'task15_uml'.
c that: 'rc6 ran the cases of the group task15_uml' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_the_audited_way_installs_the_rule_operational_fixes_the_data_and_promotes_it: every step answers or refuses as rc6''s does'
  value: #('the_audited_way_installs_the_rule_operational_fixes_the_data_and_promotes_it').
check value: 'rc6 test_a_data_module_cannot_add_the_additions: every step answers or refuses as rc6''s does'
  value: #('a_data_module_cannot_add_the_additions').
check value: 'rc6 test_a_data_module_cannot_declare_a_lifecycle: every step answers or refuses as rc6''s does'
  value: #('a_data_module_cannot_declare_a_lifecycle').

"=== relationship rules (crossed; group task15_relationship_rules) ==="
mine := EntityCases run: cases group: 'task15_relationship_rules' in: tree.
theirs := EntityCases rc6: cases group: 'task15_relationship_rules'.
c that: 'rc6 ran the cases of the group task15_relationship_rules' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_unrelate_by_version_after_a_rename_of_the_relationship: every step answers or refuses as rc6''s does'
  value: #('unrelate_by_version_after_a_rename_of_the_relationship').
check value: 'rc6 test_an_intent_unrelates_atoms_read_through_a_migration: every step answers or refuses as rc6''s does'
  value: #('an_intent_unrelates_atoms_read_through_a_migration').
check value: 'rc6 test_a_stored_relationship_invariant_is_enforced_by_an_audited_promotion: every step answers or refuses as rc6''s does'
  value: #('a_stored_relationship_invariant_is_enforced_by_an_audited_promotion').
check value: 'rc6 test_a_promotion_binds_the_atoms_its_own_transaction_relates: every step answers or refuses as rc6''s does'
  value: #('a_promotion_binds_the_atoms_its_own_transaction_relates').
check value: 'rc6 test_a_concurrent_violating_relate_conflicts_the_promotion: every step answers or refuses as rc6''s does'
  value: #('a_concurrent_violating_relate_conflicts_the_promotion').
check value: 'rc6 test_a_warned_relationship_rule_reads_as_described_and_a_promotion_audits_it: every step answers or refuses as rc6''s does'
  value: #('a_warned_relationship_rule_reads_as_described_and_a_promotion_audits_it').

"=== what protoBaseST checks alone ==="
"rc6 test_a_conversion_never_runs_with_the_space_root_held, test_a_version_7_reader_refuses_a_space_with_a_migration
 and test_the_writing_version_is_not_reachable_from_an_entity_version, over a file space protoBaseST writes: a rename
 of acme.inv.Item.label accepted over one stored item."
ann := PBAttribution agent: 'ann'.
dir := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/migrations-alone.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: dir , '/space').
db := space newDatabase: 'db'.
db run: [:t | t installModule: 'acme_qty'].
item := (db run: [:t | t semanticSession create: 'acme.inv.Item' with: { 'qty' -> 3. 'label' -> 'first' }]) entity.
sid := db run: [:t | t semanticSession proposeMigration: 'rename' about: 'acme.inv.Item.label'
  to: (PBItemMap new at: 'name' put: 'title'; yourself) conversion: nil reason: nil] attributedTo: ann.
db run: [:t | t semanticSession accept: sid] attributedTo: ann.
tr := db newTransaction.
reader := PBEntityReader on: tr semanticSession.
refused := [PBRootHeld during: [reader convert: (tr getMutable: item name) entity: item schema: reader schema].
    'no error']
  on: PBUnexpectedError do: [:e | e return: e messageText].
c that: 'rc6 test_a_conversion_never_runs_with_the_space_root_held: a conversion reached with the space root held is refused (P-C)'
  is: (refused includesSubstring: 'space root held') equals: true.
c that: 'the same conversion outside the root converts the record' is: ((reader convert: (tr getMutable: item name)
    entity: item schema: reader schema) _stateAt: 'title' ifAbsent: [nil]) equals: 'first'.
features := ((tr getRootObject: PBStatements statementsRoot) items asArray
    select: [:assoc | ((assoc value at: 'value') isKindOf: PBMigration)])
  collect: [:assoc | PBFormat featuresOf: (assoc value at: 'value')].
c that: 'rc6 test_a_version_7_reader_refuses_a_space_with_a_migration: each Migration record carries semantic_evolution alone'
  is: (features asArray collect: [:f | f asArray]) equals: #(#('semantic_evolution') #('semantic_evolution')).
pointer := (tr getMutable: item name) pointer.
envelope := MessagePack decodeOrdered: (space storage recordAt: pointer) last strictKeys: false.
c that: 'rc6 test_the_writing_version_is_not_reachable_from_an_entity_version: an entity record''s envelope holds its type, oid, state and parents only, its pointer a segment and an offset'
  is: { (envelope associations collect: [:pair | pair key]) asArray allSatisfy: [:k | #('t' 'oid' 's' 'p') includes: k].
    PBAtomPointer instVarNames asArray }
  equals: { true. #('segmentBytes' 'offset') }.
tr abort.
space close.
c that: 'the space a migration was accepted in has a root of format version 8'
  is: (PBRootRecord decode: (FileReference path: dir , '/space/space.root') binaryContents) version equals: 8.
answer := OSProcess run: 'bash' arguments: { '../interop/_rc6_record_writers.sh'. 'refuse'. dir , '/space'. '7' }.
c that: 'a reader of format 7 (rc6''s, its readable versions 2 to 7) refuses the space cleanly'
  is: (answer exitCode = 0 and: [| parsed | parsed := (Import from: 'json') JSON parse: answer output trimSeparators.
    ((parsed at: 'read_root') ifNil: [#()]) asArray allButFirst = #(true false)]) equals: true.
c report displayNl.
