"EXPECT: ok 15"
"The note writes of phase 5, Task 13 (proto_db v2.0.0rc6 semantic/session.py note :399, notes :415;
 semantic/notes.py check_name, checked_value; transactions.py _notes_unit :4008, _semantic_notes :4021, _add_note
 :4038, _notes_table :4052).

 A note of an entity lives in the root __semanticNotes (cell -> note name -> value), never in the entity's record nor
 in the catalog. The cases of tests/fixtures/statement_write_cases.json, group task13_notes, run on both sides
 (_entitycases.st, tests/interop/py_rc6_entity_writes.py) and every step's outcome is compared exactly with rc6's:
 writing, reading back in the transaction and after the commit, removal (nil), a removal of a note that does not
 exist (no root created), the units a note records (the entity's key in __semanticNotes, or the absent root, and the
 catalog roots whole), the refusals of a declared name, of a name that is not an identifier, of a link to an entity
 and of a cell that does not exist, and the conflicts: two entities' notes commit side by side, one entity's notes
 conflict on its key, two first notes conflict on the absent root, and a note conflicts with the install that
 declares its name (whose retry is refused); a note through a snapshot refused with rc6's read-only text; the
 entity's record and the catalog unchanged by a note; a version's own note:value: and notes. Then, protoBaseST
 alone: the stored catalog root is the same atom after a note, the stored root is a Dictionary of Dictionaries, a
 version reads its notes through the reader, and a note inside a semantic operation of the same thread is written."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree cases mine theirs caseOf space db bob before catalog refused check |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/notes-write.XXXXXX' }) output trimSeparators.
cases := '../fixtures/statement_write_cases.json'.
refused := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e return: e messageText]].
space := PBObjectSpace storage: (PBFileStorage path: tree , '/alone').
[db := space newDatabase: 'db'.
 db run: [:t | t installModule: 'acme_sales'].
 bob := db run: [:t | | ss company |
   ss := t semanticSession.
   company := ss create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
   (ss create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> 100. 'company' -> company }) entity].
 before := db run: [:t | t getMutable: bob name].
 catalog := db run: [:t | t _reservedRoot: '__semanticCatalog'].
 db run: [:t | t semanticSession note: bob named: 'nickname' value: 'Bobby'].
 "Beyond the crossed case notes_never_touch_the_record_or_the_catalog: the stored catalog root itself is the same atom."
 c that: 'a note leaves the entity''s record and the catalog record as they were (the same atoms)'
   is: (db run: [:t | { (t getMutable: bob name) pointer = before pointer.
     (t _reservedRoot: '__semanticCatalog') pointer = catalog pointer }])
   equals: #(true true).
 c that: 'the root __semanticNotes holds a Dictionary per entity, the note under its name'
   is: (db run: [:t | | table entry |
     table := t _reservedRoot: '__semanticNotes'.
     entry := table getAt: bob name.
     { table class name. entry class name. entry getAt: 'nickname' }])
   equals: #(#PBDictionary #PBDictionary 'Bobby').
 c that: 'a version reads its notes, and the attribute of its record is not a note'
   is: (db run: [:t | | v | v := (PBEntityReader on: t semanticSession) versionAt: bob name.
     { (PBEntityReader on: t semanticSession) notes: v. v name }]) printString
   equals: { PBItemMap new at: 'nickname' put: 'Bobby'; yourself. 'Bob' } printString.
 c that: 'a note inside a semantic operation of the same thread is written by it (rc6 note runs under semantic_operation)'
   is: (db run: [:t | t _semanticOperation: [t semanticSession note: bob named: 'inner' value: 2].
     ((PBEntityReader on: t semanticSession) notes: bob) at: 'inner'])
   equals: 2]
  ensure: [space close].

"Without the rc6 venv the crossed cases are skipped, honestly (ledger line 193): the checks above, protoBaseST's own,
 have run; the runner counts a last line 'SKIP: ...' as a skip."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  c report = 'ok 4' ifFalse: [c report displayNl. Smalltalk exit: 1].
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 11 checks not run' displayNl.
  Smalltalk exit: 0].
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases differences: { a } from: { b }].
"Each case crossed with rc6's outcomes, under a label naming the rc6 tests it ports."
check := [:aLabel :aName | c that: aLabel is: (caseOf value: aName) equals: #()].
mine := EntityCases run: cases group: 'task13_notes' in: tree.
theirs := EntityCases rc6: cases group: 'task13_notes'.
c that: 'rc6 ran the cases of the group task13_notes' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_a_note_set_to_none_is_removed, test_a_transaction_reads_its_own_notes_and_a_snapshot_reads_its_version, test_notes_live_in_their_own_root: every step answers or refuses as rc6''s does'
  value: 'notes_are_written_read_and_removed'.
check value: 'rc6 test_removing_a_note_that_does_not_exist_creates_no_root: every step answers or refuses as rc6''s does'
  value: 'removing_a_note_that_does_not_exist_creates_no_root'.
check value: 'rc6 test_a_declared_name_is_written_as_the_field, test_a_note_name_is_an_identifier, test_a_note_holds_a_value_not_a_link: every step answers or refuses as rc6''s does'
  value: 'note_names_and_values_are_checked'.
check value: 'rc6 test_notes_on_two_entities_do_not_conflict, test_notes_of_one_entity_written_concurrently_conflict: every step answers or refuses as rc6''s does'
  value: 'notes_on_two_entities_do_not_conflict_and_on_one_do'.
check value: 'rc6 test_two_first_notes_conflict_while_the_root_does_not_exist: every step answers or refuses as rc6''s does'
  value: 'two_first_notes_conflict_while_the_root_does_not_exist'.
check value: 'rc6 test_a_note_conflicts_with_the_declaration_of_its_name: every step answers or refuses as rc6''s does'
  value: 'a_note_conflicts_with_the_declaration_of_its_name'.
check value: 'rc6 a proposal records __semanticStatements alone (spec 4.5 as amended): every step answers or refuses as rc6''s does'
  value: 'a_proposal_records_only_the_statements_root'.
check value: 'rc6 test_a_note_through_a_snapshot_is_refused: every step answers or refuses as rc6''s does'
  value: 'a_note_through_a_snapshot_is_refused'.
check value: 'rc6 test_notes_never_touch_the_record_or_ext, test_notes_never_touch_the_catalog: every step answers or refuses as rc6''s does'
  value: 'notes_never_touch_the_record_or_the_catalog'.
check value: 'rc6 test_version_note_is_a_method_and_an_attribute_named_note_reads_by_item, its method half: every step answers or refuses as rc6''s does'
  value: 'a_version_writes_and_reads_its_notes'.

c report displayNl.
