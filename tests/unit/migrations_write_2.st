"EXPECT: ok 21"
"Part 2 of 2, split from migrations_write.st in the fix wave (final review F4: the file ran 282 s alone, over the
 250 s a file may take); the comment below is the whole file's."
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
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/migrations-write-2.XXXXXX' }) output trimSeparators.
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
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 20 checks not run' displayNl.
  Smalltalk exit: 0].
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases unorderedDifferences: { a } from: { b }].
"One check per rc6 test: every case that transcribes it (a parametrized test, a test over two databases) equal."
check := [:aLabel :aNames | c that: aLabel
  is: (aNames inject: #() into: [:all :name | all , (caseOf value: name) asArray]) equals: #()].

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

c report displayNl.
