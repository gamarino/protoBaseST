"EXPECT: ok 32"
"Entity types as data and reclassification (phase 5, Task 14; decision D110 and its answers P5-14 to P5-17, P5-24):
 proto_db v2.0.0rc6 semantic/session.py declare_type :357 and the data_type statement it proposes
 (semantic/statements.py _check_new_type_name :334, _check_data_type :609, _check_new_type :774,
 _check_data_statement :990, _check_new_type_supertypes :1054, _check_class_name_free :1074, data_type_item :687,
 data_type_value :712; session.py accept :1087 with mark_data_extension, replace :1121 and retract :1145 refusing a
 data type), the audit of a new type's own rules at the commit of its acceptance (semantic/migrations.py
 audit_transaction :2263), and semantic/entities.py reclassify :2017 with _check_inbound :2060.

 Each case of tests/fixtures/data_type_cases.json runs on both sides (tests/unit/_entitycases.st and
 tests/interop/py_rc6_entity_writes.py) and every step's outcome (an answer, or a refusal's class and text) is
 compared exactly with rc6's. The groups:
   task14_types       a data type declared, accepted, filled, reclassified to and from its data subtype; a data
                      subtype of a code type (its defaults, intents and own required role); the new type's own
                      required field, enforced rule and value types, and the audit report its acceptance writes;
                      an agent's proposal accepted by a person; what a data type may not declare; a name taken
                      once, never replaced nor retracted; no validity; no qualifiers, and its subject named
   task14_reclassify  a link without an inverse into the entity refuses a reclassification that would break it, a
                      racing link conflicts it, and a U reclassified as S(T, U) stays in its cell
   task14_code_str, task14_code_int
                      code installed over a data type must state the same type (the stored catalog wins): the code
                      of acme_service becomes loadable only after the type is accepted, each value type in a
                      process of its own on rc6's side, as rc6's test runs each in a fresh process
 This file is the standalone mode; the group and cluster modes are data_types_write_group.st and
 data_types_write_cluster.st (_task14modes.st), and P5-32 over proposeType: and reclassify:as: is
 data_types_write_p532.st. A space protoBaseST writes with these operations is read back by rc6 in
 ../interop/st_data_type_to_py.sh (a test of its own: Task 2's harness, then a fresh rc6 process with no code for the
 data types).

 The checklist rows: test_semantic_data_types.py's rows routed to Task 14 and test_semantic_backfill.py's two
 reclassification rows are ported here, one check each (test_code_installed_over_a_data_type_must_state_the_same_type
 by two, one per value type). test_an_agent_proposes_a_type_and_a_person_accepts_it is crossed through the session
 (propose of the kind data_type, with the agent's attribution; the agent interface's describe and list_entities): the
 agent interface's propose and history are phase 6's (the agent write interface).

 Then what protoBaseST checks alone: the type values aSession typeNamed: and aSession typeOf: answer (PBEntityType:
 name, supertypes, linearization, isDeclaredAsData, provenance, describe, includes:; decision P5-24), the code
 agreement of decision P5-17 (G5: a type a module class of the space's directory declares is a name a data type
 cannot take), the implicit parents of a record read through an object view outside a session (P5-16, G4), and the
 gate rows this task enables."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree cases mine theirs caseOf check refused space db tr s visit type sub version order web view snap
  rows gate dir done written |
c := Check new.
"The cases cross rc6's answers: without the rc6 venv nothing is run, and the runner counts the last line 'SKIP: ...'
 as a skip (semantic_write_gate.st)."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 32 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/data-types-write.XXXXXX' }) output trimSeparators.
cases := '../fixtures/data_type_cases.json'.
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases differences: { a } from: { b }].
check := [:aLabel :aName | c that: aLabel is: (caseOf value: aName) equals: #()].

"=== the data types (crossed) ==="
mine := EntityCases run: cases group: 'task14_types' in: tree.
theirs := EntityCases rc6: cases group: 'task14_types'.
c that: 'rc6 ran the cases of the group task14_types' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_a_record_is_reclassified_between_a_data_type_and_its_data_subtype'
  value: 'a_record_is_reclassified_between_a_data_type_and_its_data_subtype'.
check value: 'rc6 test_a_data_subtype_of_a_code_type_inherits_its_defaults_and_intents_and_requires_its_own_role'
  value: 'a_data_subtype_of_a_code_type_inherits_its_defaults_and_intents_and_requires_its_own_role'.
check value: 'rc6 test_the_new_types_own_required_field_and_enforced_rule_hold'
  value: 'the_new_types_own_required_field_and_enforced_rule_hold'.
check value: 'rc6 test_an_agent_proposes_a_type_and_a_person_accepts_it'
  value: 'an_agent_proposes_a_type_and_a_person_accepts_it'.
check value: 'rc6 test_what_a_data_type_may_not_declare'
  value: 'what_a_data_type_may_not_declare'.
check value: 'rc6 test_a_data_types_name_is_taken_once'
  value: 'a_data_types_name_is_taken_once'.
check value: 'rc6 test_a_data_type_states_no_validity_yet'
  value: 'a_data_type_states_no_validity_yet'.
check value: 'rc6 _check_data_statement: a data type takes no qualifiers and names its subject'
  value: 'a_data_type_takes_no_qualifiers_and_names_its_subject'.
check value: 'rc6 classes.py data_class: a data type''s implicit parents in the declaring transaction (tr view:) and through the space (space view:), as rc6''s record classes give them (G4, fix round 1)'
  value: 'implicit_parents_of_a_data_type_in_the_declaring_transaction_and_through_the_space'.

"=== reclassification (crossed) ==="
mine := EntityCases run: cases group: 'task14_reclassify' in: tree.
theirs := EntityCases rc6: cases group: 'task14_reclassify'.
c that: 'rc6 ran the cases of the group task14_reclassify' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_reclassify_refuses_when_a_link_into_the_entity_would_break_its_target'
  value: 'reclassify_refuses_when_a_link_into_the_entity_would_break_its_target'.
check value: 'rc6 test_a_link_racing_a_reclassification_conflicts_it'
  value: 'a_link_racing_a_reclassification_conflicts_it'.

"=== code installed over a data type (crossed; one process per value type on rc6's side) ==="
mine := EntityCases run: cases group: 'task14_code_str' in: tree.
theirs := EntityCases rc6: cases group: 'task14_code_str'.
check value: 'rc6 test_code_installed_over_a_data_type_must_state_the_same_type (str)'
  value: 'code_installed_over_a_data_type_declared_with_str'.
mine := EntityCases run: cases group: 'task14_code_int' in: tree.
theirs := EntityCases rc6: cases group: 'task14_code_int'.
check value: 'rc6 test_code_installed_over_a_data_type_must_state_the_same_type (int)'
  value: 'code_installed_over_a_data_type_declared_with_int'.

"=== what protoBaseST checks alone ==="
refused := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e return: { e class name. e messageText }]].
space := PBObjectSpace storage: (PBFileStorage path: tree , '/alone').
[db := space newDatabase: 'db'.
 db run: [:t | t installModule: 'acme_sales'].
 visit := db run: [:t | t semanticSession proposeType: 'acme.service.Visit' supertypes: #()
     elements: { PBFieldDescriptor named: 'day' type: 'date' with: { 'required' -> true }.
       PBFieldDescriptor named: 'minutes' type: 'int' }
     entity: { 'meaning' -> 'A visit to a customer' }]
   attributedTo: (PBAttribution agent: 'ann').
 c that: 'proposeType: takes the S1-D descriptors as its elements (their neutral items) and answers the id of the proposal'
   is: (PBStatements isStatementId: visit) equals: true.
 db run: [:t | t semanticSession accept: visit] attributedTo: (PBAttribution agent: 'ann').
 db run: [:t | t semanticSession proposeType: 'acme.service.Urgent' supertypes: #('acme.service.Visit') elements: #()
     entity: nil] attributedTo: (PBAttribution agent: 'ann').
 db run: [:t | | ts | ts := t semanticSession.
     ts accept: ((ts statementsAbout: 'acme.service.Urgent' kind: 'data_type' status: 'proposed') first at: 'id')]
   attributedTo: (PBAttribution agent: 'ann').
 tr := db newTransaction.
 s := tr semanticSession.
 type := s typeNamed: 'acme.service.Visit'.
 sub := s typeNamed: 'acme.service.Urgent'.
 c that: 'typeNamed: answers a PBEntityType of the data type: its name, supertypes, linearization, isDeclaredAsData and provenance'
   is: { type class name. type name. type supertypes. type isDeclaredAsData. type provenance first.
     sub supertypes. sub linearization }
   equals: { #PBEntityType. 'acme.service.Visit'. #(). true. 'data:data'.
     #('acme.service.Visit'). #('acme.service.Urgent' 'acme.service.Visit') }.
 c that: '... and of a code type, the same kind of value: isDeclaredAsData false, its provenance the module'
   is: { (s typeNamed: 'acme.sales.Order') isDeclaredAsData. (s typeNamed: 'acme.sales.Order') provenance }
   equals: { false. #('acme_sales') }.
 c that: 'includes: is the subtype test (the type itself and its subtypes)'
   is: { type includes: 'acme.service.Visit'. type includes: 'acme.service.Urgent'. sub includes: 'acme.service.Visit'.
     type includes: 'acme.sales.Order' }
   equals: #(true true false false).
 c that: 'describe answers the session''s describe of the type'
   is: (type describe at: 'meaning') equals: 'A visit to a customer'.
 c that: 'a name that is no type of the catalog is refused with rc6''s Schema.entity text'
   is: (refused value: [s typeNamed: 'acme.service.Nothing'])
   equals: #(#PBValidationError 'The semantic catalog describes no type ''acme.service.Nothing''').
 version := s create: 'acme.service.Urgent' with: { 'day' -> (CalendarDate year: 2026 month: 12 day: 1). 'minutes' -> 5 }.
 c that: 'typeOf: answers the type of a version (P5-24), and of a handle'
   is: { (s typeOf: version) name. (s typeOf: version entity) name. (s typeOf: version) = sub }
   equals: #('acme.service.Urgent' 'acme.service.Urgent' true).
 c that: 'a PBEntityType is immutable'
   is: (refused value: [type _setName: 'x' model: nil session: nil])
   equals: #(#PBUserError 'PBEntityType is immutable').
 tr abort.
 "P5-17 (G5): a type a module class of the space's directory declares is a name a data type cannot take."
 c that: 'a data type named like a type a loaded module class declares is refused (P5-17, the code agreement of G5)'
   is: (refused value: [db run: [:t | t semanticSession proposeType: 'acme.rc.Co' supertypes: #() elements: #()
     entity: nil] attributedTo: (PBAttribution agent: 'ann')])
   equals: { #PBValidationError. 'Invalid statement: ''acme.rc.Co'' is the type name of the Smalltalk class '
     , 'AcmeReclassCo (module acme_reclass), which a module of this space''s directory declares; a type declared as '
     , 'data takes a name no code uses (install that code''s module instead, or choose another name)' }.
 "P5-16 (G4): a record read through an object view outside a session takes its type's implicit parents from the
  verified catalog: a code type's (its type name), a data type's (its name, then its supertypes)."
 db run: [:t | t semanticSession proposeType: 'acme.sales.WebOrder' supertypes: #('acme.sales.Order') elements: #()
     entity: nil] attributedTo: (PBAttribution agent: 'ann').
 db run: [:t | | ts | ts := t semanticSession.
     ts accept: ((ts statementsAbout: 'acme.sales.WebOrder' kind: 'data_type' status: 'proposed') first at: 'id')]
   attributedTo: (PBAttribution agent: 'ann').
 order := db run: [:t | | ts company bob | ts := t semanticSession.
   company := ts create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
   bob := ts create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> (Decimal fromString: '1000').
     'company' -> company }.
   { (ts create: 'acme.sales.Order' with: { 'number' -> 1. 'date' -> (CalendarDate year: 2026 month: 1 day: 1).
       'company' -> company. 'customer' -> bob }) entity.
     (ts create: 'acme.sales.WebOrder' with: { 'number' -> 2. 'date' -> (CalendarDate year: 2026 month: 1 day: 1).
       'company' -> company. 'customer' -> bob }) entity }].
 snap := db snapshotAt: db history first.
 c that: 'an object view of a stored record of a code type and of its data subtype reads the code''s default through the implicit parents (P5-16)'
   is: { ((snap view: (snap getMutable: order first name)) at: 'state').
     ((snap view: (snap getMutable: order last name)) at: 'state') }
   equals: #('open' 'open').
 tr := db newTransaction.
 c that: '... and so does a transaction''s object view'
   is: ((tr view: (tr getMutable: order last name)) at: 'state') equals: 'open'.
 tr abort]
  ensure: [space close].

"=== a data extension of a data type, over a space rc6 wrote (fix round 1): a write that reaches the elements it
 adds reaches #dataExtensions, which Task 15 enabled, while a data type nothing extends reaches #dataTypes only. rc6's half: ../interop/_rc6_data_extension_space.sh, as rc6's
 test_a_later_data_extension_of_a_data_type_adds_no_required_field writes it ==="
dir := tree , '/rc6-data-extension'.
done := OSProcess run: 'bash' arguments: { '../interop/_rc6_data_extension_space.sh'. 'write'. dir }.
written := EntityCases json parse: ((done output lines detect: [:line | line beginsWith: '{'] ifNone: ['{}'])).
space := PBObjectSpace storage: (PBFileStorage path: dir).
[| crew masked |
 db := space openDatabase: 'db'.
 s := (db snapshotAt: db history first) semanticSession.
 masked := [:aList | (aList ifNil: [#()]) asArray collect: [:each |
   (PBStatements isStatementId: each) ifTrue: ['<stmt>'] ifFalse: [each]]].
 crew := ((s describe: 'acme.service.Visit') at: 'attributes') asArray detect: [:each | (each at: 'name') = 'crew'] ifNone: [nil].
 c that: 'rc6 wrote the space (its required crew refused, the optional one accepted), and protoBaseST reads the extension''s element and the type''s provenance as rc6 does'
   is: { done exitCode. (written at: 'required_refusal' ifAbsent: [nil]) notNil.
     crew isNil ifTrue: [nil] ifFalse: [crew at: 'value_type'].
     crew isNil ifTrue: [nil] ifFalse: [masked value: (crew at: 'provenance')].
     masked value: ((s describe: 'acme.service.Visit') at: 'provenance') }
   equals: { 0. true. ((written at: 'crew' ifAbsent: [Dictionary new]) at: 'value_type' ifAbsent: ['rc6 wrote none']).
     ((written at: 'crew' ifAbsent: [Dictionary new]) at: 'provenance' ifAbsent: [#()]) asArray.
     (written at: 'visit_provenance' ifAbsent: [#()]) asArray }.
 c that: 'a write over the data type its data extension extends, and one over a data type nothing extends, pass the gate with #dataExtensions or #dataTypes refused only as every gated write would (decision P5-46: the features a write reaches are no longer computed)'
   is: ({ { #update. #dataExtensions }. { #create. #dataExtensions }. { #create. #dataTypes } } collect: [:each |
     (refused value: [PBSemanticWriteGate check: each first table: (PBSemanticWriteGate table: PBSemanticWriteGate table
       refusing: { { each last } } reason: 'refused by this test')])
       = { #PBNotSupportedError. PBNotSupportedError semanticGateText: ((PBSemanticWriteGate rowOf: { each last }
         in: PBSemanticWriteGate table) at: 3) reason: 'refused by this test' }]) asArray
   equals: #(true true true).
 tr := db newTransaction.
 [| ts |
  ts := tr semanticSession.
  c that: 'rc6 test_a_later_data_extension_of_a_data_type_adds_no_required_field: an update of the field the extension adds and a create of a data type nothing extends both pass, as they pass in rc6 over the same space (crossed by hand, Task 15)'
    is: { refused value: [ts update: (PBMutableObject name: (written at: 'visit' ifAbsent: ['none'])) with: { 'crew' -> 3 }].
      refused value: [ts create: 'acme.service.Call' with: { 'minutes' -> 5 }] }
    equals: #('no error' 'no error')]
   ensure: [tr abort]]
  ensure: [space close].

"=== the gate rows this task enables ==="
gate := [:aKey | ((PBSemanticWriteGate rowOf: aKey in: PBSemanticWriteGate table) at: 2)].
c that: 'the gate enables #proposeType, #reclassify and the feature #dataTypes (Task 14)'
  is: { gate value: #proposeType. gate value: #reclassify. gate value: { #dataTypes } }
  equals: #(#enabled #enabled #enabled).
c that: 'every statement operation of the kind data_type is enabled, and so are those of migration and data_extension (Task 15)'
  is: { PBSemanticWriteGate statementOperations allSatisfy: [:op | (gate value: { op asSymbol. 'data_type' }) == #enabled].
    PBSemanticWriteGate statementOperations allSatisfy: [:op |
      (#('migration' 'data_extension') allSatisfy: [:k | (gate value: { op asSymbol. k }) == #enabled])] }
  equals: #(true true).
c that: 'the features of Task 16 and those of Task 15 are enabled'
  is: { (#(#abstract #complete #disjoint #bounds #enumerations #transitions) collect: [:k | gate value: { k }]).
    (#(#dataExtensions #migrations) collect: [:k | gate value: { k }]) , (#(#proposeExtension #proposeMigration #promote) collect: [:k | gate value: k]) }
  equals: { Array new: 6 withAll: #enabled. Array new: 5 withAll: #enabled }.
c report displayNl.
