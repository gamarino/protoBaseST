"EXPECT: ok 15"
"Constraints and invariants at the operation, at commit and at install (phase 5, Task 11; proto_db v2.0.0rc6
 semantic/constraints.py check_constraints :113, _check_invariants :740, _violation :883; semantic/entities.py
 _check_operation :2170, check_commit :2210; migrations.py _audit_invariants :1150, check_installed :1302).

 The crossed half runs as entity-write cases (tests/fixtures/entity_write_cases.json, group 'task11_commit'): one
 interpreter on each side (_entitycases.st, tests/interop/py_rc6_entity_writes.py) runs the same steps, and the
 outcome of every step is compared exactly (the answer, or the refusal's rc6 class and text, with a
 ProtoConstraintError's constraint, meaning, entity, value names and the forms of its values). The cases port, each
 with rc6's own steps:
   test_semantic_uml.py: the install audit of an added structural invariant (refused over a stored violator,
     counting every violator, accepted over conforming entities, reading a default the same install adds; an entity
     written before the install in its transaction meets it; a concurrent violating write, or a concurrent write that
     breaks a stored entity, conflicts the install);
   test_semantic_constraints.py: concurrent orders within the limit (the retry commits), the cardinality one at
     commit, and the inherited invariant over a subtype's instances (acme_rush).
 Then the install audit of an invariant refuses to run with the space root held (rc6
 test_no_user_code_under_lock.py): rc6 refuses at the audit ('The install audit of the invariant ...'); protoBaseST
 refuses earlier, at the installModule: call, whose compilation of the module's declaration is user code as well
 (P-C), and the audit's own guarded entry point (PBConstraints evaluateRule:...) names the audit as rc6's does."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree cases mine theirs caseOf space db tr outcome |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/commit-checks.XXXXXX' }) output trimSeparators.
cases := '../fixtures/entity_write_cases.json'.

"=== the gate: Task 11 enables #invariants, #relationshipInvariants and #versionBinding ==="
c that: 'the gate enables the invariants, the relationship invariants and the version binding (Task 11)'
  is: (#(#invariants #relationshipInvariants #versionBinding) collect: [:k |
    (PBSemanticWriteGate rowOf: { k } in: PBSemanticWriteGate table) at: 2])
  equals: #(#enabled #enabled #enabled).

"=== rc6 test_the_install_audit_of_an_invariant_refuses_to_run_with_the_space_root_held ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/guard').
[db := space newDatabase: 'guard'.
 db run: [:t | t installModule: 'acme_uml'].
 db run: [:t | t semanticSession create: 'acme.uml.Wheel' with: { 'size' -> 1 }].
 tr := db newTransaction.
 outcome := PBRootHeld during: [[tr installModule: 'acme_uml_positive'. 'no error']
   on: Error do: [:e | e return: { e class name. e messageText }]].
 tr abort.
 c that: 'rc6 test_the_install_audit_of_an_invariant_refuses_to_run_with_the_space_root_held: PBUnexpectedError before anything runs (here at the call: the compilation is user code too)'
   is: { outcome first. (outcome last includesSubstring: 'space root held') }
   equals: #(#PBUnexpectedError true).
 c that: 'the audit''s own entry point, the evaluation of a rule, refuses with the space root held naming the audit as rc6 does'
   is: ([PBRootHeld during: [PBConstraints evaluateRule: nil record: nil reader: nil
       what: 'The install audit of the invariant ''acme.uml.Wheel.size_positive''']]
     on: PBUnexpectedError do: [:e | e return: (e messageText includesSubstring: 'install audit of the invariant ''acme.uml.Wheel.size_positive''')])
   equals: true.
 db run: [:t | t installModule: 'acme_uml_positive'].
 c that: 'the same install outside the root is audited and installed'
   is: (db newTransactionDo: [:t | (t installedModules collect: [:m | m asString]) includes: 'acme_uml_positive'])
   equals: true]
  ensure: [space close].

"=== the crossed cases (group task11_commit) ==="
mine := EntityCases run: cases group: 'task11_commit' in: tree.
theirs := EntityCases rc6: cases group: 'task11_commit'.
theirs isNil
  ifTrue: ['SKIP: the rc6 interop venv is absent: the crossed cases of group task11_commit are not compared' displayNl]
  ifFalse: [
    c that: 'rc6 ran the cases of the group task11_commit' is: theirs size = mine size equals: true.
    caseOf := [:name | | a b |
      a := mine detect: [:x | x first = name] ifNone: [{ name. #() }].
      b := theirs detect: [:x | x first = name] ifNone: [{ name. #('<missing>') }].
      EntityCases differences: { a } from: { b }].
    #('uml_invariant_install_refused_over_a_stored_violator' 'uml_invariant_refusal_counts_every_violator'
      'uml_invariant_install_accepted_over_conforming' 'uml_invariant_audit_reads_a_default_the_install_adds'
      'uml_invariant_written_before_the_install_meets_it' 'uml_invariant_concurrent_violating_write_conflicts_the_install'
      'uml_invariant_concurrent_write_breaking_a_stored_entity_conflicts_the_install'
      'credit_concurrent_orders_within_the_limit' 'cardinality_one_is_enforced_at_commit'
      'credit_inherited_invariant_binds_subtype_instances') do: [:name |
      c that: 'every step of the case ' , name , ' answers or refuses as rc6''s does' is: (caseOf value: name) equals: #()]].
c report displayNl.
