"protoBaseST: the feature-scoped write gate of the semantic layer (decisions P5-2 and P5-46; plan phase 5, Tasks 6
 and 19; pre-flight F1, F2, F21, F22).

 proto_db v2.0.0rc6 checks a semantic write at each semantic operation and at commit
 (transactions.py:3580 _check_semantic_commit, semantic/constraints.py:211 check_commit). protoBaseST ported those
 checks task by task; until a task ported a check, every write that check would guard was refused here. A write is
 never committed unchecked: an operation passes the gate only when its own key is enabled and every feature key is
 enabled too.

 The gate is one constant table (PBSemanticWriteGate table), a row per key: { key. state. rc6 check. reason }. The
 reason is nil for an enabled key. A key left refused carries the String that says why (refusalReasons), and its
 refusal text names the rc6 check and that reason (PBNotSupportedError semanticGateText:reason:).
 - An operation key: the S5-W write operations (a Symbol: #create, #installModule, ...).
 - A statement key: { operation. kind }, for the five statement operations (propose, accept, replace, retract,
   withdraw) by every kind of rc6's STATEMENT_KINDS (statements.py:111).
 - A feature key: { feature } (a one-element Array), a feature of the model a write can reach (an invariant, a
   bound, a key, a period, a maintained aggregate, an end index, ...).
 Each key was enabled by the task that ported every rc6 check behind it (enabledKeys, enabledStatementKinds: Task 7
 #installModule, for installs that write no semantic catalog, and #setCatalogObject; Task 8 #installModule for
 every install; Task 9 #create, #update, #link, #unlink and the feature #maintainedAggregate; Task 10 #relate,
 #unrelate, #supersede and the features #keys, #periods, #identity, #lineage and #endIndex; Task 11 #invoke and the
 features #invariants, #relationshipInvariants and #versionBinding; Task 13 #note, #acceptPolicy and the statement
 pairs of the kinds it ports; Task 12 #audit, the features #warnedRules and #auditedRules, and the statement pairs
 of verified_query, rule_level and rule_exception; Task 14 #proposeType, #reclassify, the feature #dataTypes and the
 statement pairs of data_type; Task 15 #proposeMigration, #promote, #backfill, #proposeExtension, the features
 #migrations and #dataExtensions and the statement pairs of migration and data_extension; Task 16 the D84 features
 #abstract, #complete, #disjoint, #bounds, #enumerations and #transitions). Since Task 16 every key is enabled.

 The final state (phase 5, Task 19, decision P5-46). Until Task 16 the gate computed the features each write
 reached (the type, its ancestors and a closure over its roles and maintained aggregates, read from the verified
 model) and refused a write that reached a refused one. With every key enabled that computation could refuse
 nothing, so it was removed: a feature key turned #refused again refuses every gated write (the over-approximation
 is safe: rc6 checks every entity a write touches at commit), and a key left refused at a release gets a text that
 gives its reason and points to docs/deviations.md (F21). Task 19 audited the write paths against rc6's refusals
 (tests/interop/rc6_refusal_map.tsv, checked by rc6_refusal_map.sh) and crossed every recorded refusal
 (semantic_refusals_crossed.sh). The table test (tests/unit/semantic_write_gate.st) pins the table against an
 independent list. The table is a constant: no state is kept anywhere (no mutable process-wide state); a test that
 needs a refused key builds its own copy (table:enabling:) and passes it to the check:...table: seams.

 What check: answers without walking is a constant too (values phases 1 to 3, decision V-9): PassingOperations, a
 ValueSet held by a class variable, made once when this file loads."
Object subclass: #PBSemanticWriteGate classVariableNames: 'PassingOperations'.

"=== the table ===================================================================="

"The statement kinds of proto_db v2.0.0rc6 (statements.py:111 STATEMENT_KINDS, a frozenset; listed here in the
 order rc6's source writes them)."
PBSemanticWriteGate class >> statementKinds
  ^ #('definition' 'scope_note' 'example' 'history_note' 'editorial_note' 'pref_label' 'alt_label' 'hidden_label'
    'value_meaning' 'not_to_confuse_with' 'mapping' 'defined_concept' 'origin' 'verified_query' 'rule_level'
    'rule_exception' 'migration' 'data_extension' 'data_type').

"The five statement operations of rc6's SemanticSession (session.py:1058 propose, :1087 accept, :1121 replace,
 :1145 retract, :1202 withdraw)."
PBSemanticWriteGate class >> statementOperations
  ^ #('propose' 'accept' 'replace' 'retract' 'withdraw').

"The rc6 check of a statement operation."
PBSemanticWriteGate class >> _statementCheck: anOperation
  anOperation = 'propose' ifTrue: [^ 'semantic/session.py:1058 propose and semantic/statements.py:1086 check_statement'].
  anOperation = 'accept' ifTrue: [^ 'semantic/session.py:1087 accept, semantic/statements.py:1086 check_statement and :1663 run_accept_policy'].
  anOperation = 'replace' ifTrue: [^ 'semantic/session.py:1121 replace, semantic/statements.py:1086 check_statement and :1663 run_accept_policy'].
  anOperation = 'retract' ifTrue: [^ 'semantic/session.py:1145 retract and semantic/statements.py:1663 run_accept_policy'].
  ^ 'semantic/session.py:1202 withdraw'.

"The operation rows: { key. check. the phase-5 task that enabled it (history; the table does not use it) }, in the
 order of the plan's S5-W list."
PBSemanticWriteGate class >> _operationRows
  ^ {
    { #installModule. 'transactions.py:3694 install_module, registry.py:1141 merged_module_list and :1154 merged_catalog'. 7 }.
    { #setCatalogObject. 'transactions.py:3922 set_catalog_object'. 7 }.
    { #create. 'semantic/entities.py:1578 Operations.create and semantic/constraints.py:211 check_commit'. 9 }.
    { #update. 'semantic/entities.py:1606 Operations.update and semantic/constraints.py:211 check_commit'. 9 }.
    { #link. 'semantic/entities.py:1717 Operations.link and semantic/constraints.py:211 check_commit'. 9 }.
    { #unlink. 'semantic/session.py:706 unlink (semantic/entities.py:1717 Operations.link, add=False)'. 9 }.
    { #relate. 'semantic/entities.py:1731 Operations.relate and semantic/constraints.py:211 check_commit'. 10 }.
    { #unrelate. 'semantic/entities.py:1877 Operations.unrelate'. 10 }.
    { #supersede. 'semantic/entities.py:1775 Operations.supersede and :1835 link_lineage'. 10 }.
    { #reclassify. 'semantic/entities.py:2017 Operations.reclassify'. 14 }.
    { #note. 'semantic/session.py:399 note, semantic/notes.py:53 check_name and :70 checked_value'. 13 }.
    { #invoke. 'semantic/entities.py:2113 Operations.invoke and semantic/constraints.py:621 requires_error'. 11 }.
    { #proposeExtension. 'semantic/session.py:340 extend'. 15 }.
    { #proposeType. 'semantic/session.py:357 declare_type'. 14 }.
    { #proposeMigration. 'semantic/session.py:324 declare_migration and semantic/migrations.py:1389 check_declarable'. 15 }.
    { #promote. 'semantic/session.py:1106 promote and semantic/migrations.py:2072 promote'. 15 }.
    { #audit. 'semantic/rules.py:459 audit'. 12 }.
    { #backfill. 'semantic/migrations.py:1848 backfill'. 15 }.
    { #acceptPolicy. 'transactions.py:2497 ObjectSpace(accept_policy=) and semantic/statements.py:1663 run_accept_policy'. 13 } }.

"The feature rows: { feature. check. the phase-5 task that enabled it (history; the table does not use it) }, P5-2's
 features."
PBSemanticWriteGate class >> _featureRows
  ^ {
    { #invariants. 'semantic/constraints.py:203 check_invariant (from :113 check_constraints)'. 11 }.
    { #relationshipInvariants. 'semantic/constraints.py:610 check_relationship_invariants'. 11 }.
    { #warnedRules. 'semantic/rules.py:162 commit_reports (a warned rule)'. 12 }.
    { #auditedRules. 'semantic/rules.py:162 commit_reports (an audited rule)'. 12 }.
    { #abstract. 'semantic/entities.py:2882 _check_instantiable (abstract)'. 16 }.
    { #complete. 'semantic/entities.py:2882 _check_instantiable (complete)'. 16 }.
    { #disjoint. 'semantic/entities.py:2893 _check_not_disjoint'. 16 }.
    { #bounds. 'semantic/constraints.py:519 _check_bound'. 16 }.
    { #enumerations. 'semantic/entities.py:2905 _check_enumeration'. 16 }.
    { #transitions. 'semantic/entities.py:2929 _check_transition'. 16 }.
    { #keys. 'semantic/constraints.py:409 check_relationship_keys'. 10 }.
    { #periods. 'semantic/constraints.py:149 check_period'. 10 }.
    { #identity. 'semantic/entities.py:1731 Operations.relate of an identified relationship (D108)'. 10 }.
    { #lineage. 'semantic/entities.py:1835 link_lineage and :1099 _bounds'. 10 }.
    { #versionBinding. 'semantic/entities.py:1266 Operations._bound and transactions.py:3607 set_semantic_field_version'. 11 }.
    { #maintainedAggregate. 'semantic/entities.py:1254 _write and _propagate of the maintained aggregates (computed_stored), :609 has_aggregates_over'. 9 }.
    { #endIndex. 'semantic/entities.py:1700-1706 _rekey of the end indexes (index_by, R262), :388'. 10 }.
    { #migrations. 'semantic/entities.py:553 check_not_retired and the aliases of a rename'. 15 }.
    { #dataExtensions. 'semantic/statements.py:626 mark_data_extension'. 15 }.
    { #dataTypes. 'semantic/statements.py:609 _check_data_type'. 14 } }.

"The keys a task's enabling rule turned #enabled, with the task that did: Task 7 enabled #installModule for the
 installs whose commit writes no semantic catalog (F11) and #setCatalogObject (F20), and Task 8 enabled
 #installModule for every install, the semantic catalog written (PBSemanticCommit; decision P5-30), with the tests
 of every rc6 check behind them (tests/unit/registry_install.st, tests/unit/registry_install_concurrency.st,
 tests/unit/semantic_install.st). An install check that needed a later task's code refused under that feature's key
 until the task ported it (decision P5-30; the keys, identity and invariant audits, Tasks 10 and 11). Task 12 enabled
 #audit and the features #warnedRules and #auditedRules (the commit reports, the audits and the report roots;
 tests/unit/rules_reports.st). Task 14 enabled #proposeType, #reclassify and the feature #dataTypes (an entity a
 data_type statement declares, and the elements such statements declare; tests/unit/data_types_write.st). Task 15
 enabled #proposeMigration, #promote, #backfill, #proposeExtension and the features #migrations and #dataExtensions
 (declared, check_declarable, promote, backfill_batch, audit_transaction, check_tightened, check_reaudited and
 check_free_name; a tighten that reached a feature of Task 16 refused under that feature's key until Task 16; P5-42;
 tests/unit/migrations_write.st, tests/unit/backfill.st, tests/unit/promotion_write.st,
 tests/unit/concept_audit_write.st, tests/unit/data_modules_write.st, tests/unit/promotion_concurrency.st). Task 16
 enabled the D84 features #abstract, #complete, #disjoint, #bounds, #enumerations and #transitions (_check_instantiable,
 _check_not_disjoint, _check_bound, _check_enumeration and _check_transition on writes; the audits of check_promotable
 and the refusals of check_tightened for a tighten of each; tests/unit/uml_writes.st, uml_writes_erp_1.st,
 uml_writes_erp_2.st, uml_writes_keys.st, uml_writes_rows.st)."
PBSemanticWriteGate class >> enabledKeys
  ^ #(#installModule #setCatalogObject #create #update #link #unlink #maintainedAggregate #relate #unrelate #supersede
    #keys #periods #identity #lineage #endIndex #invariants #relationshipInvariants #versionBinding #invoke #note
    #acceptPolicy #audit #warnedRules #auditedRules #proposeType #reclassify #dataTypes #proposeMigration #promote
    #backfill #migrations #proposeExtension #dataExtensions #abstract #complete #disjoint #bounds #enumerations
    #transitions).

"The statement kinds whose five operations are #enabled, with the task that ported every rc6 check behind them:
 Task 13 (check_statement's kind, subject, value, qualifier, evidence and reason checks, the defined-concept
 checks D90 and D101, the lifecycle of session.py, the acceptance policy, and the commit's stamping and
 recomposition; tests/unit/statements_write.st, tests/unit/statement_stamping.st); Task 12 verified_query,
 rule_level and rule_exception (the rule subject, level, exception, checkable-level, verified-query and parameter
 checks, and the verified query's reads over the catalog; tests/unit/rules_reports.st); Task 14 data_type (the new
 type's name, value, supertypes, code agreement and composition checks, its acceptance's value types and its never
 being replaced or retracted; tests/unit/data_types_write.st); Task 15 migration and data_extension (check_declarable
 and the op checks, the data layer and mark_data_extension, a data extension never replaced or retracted, and the
 commit's audit_transaction; tests/unit/migrations_write.st, tests/unit/data_modules_write.st)."
PBSemanticWriteGate class >> enabledStatementKinds
  ^ #('definition' 'scope_note' 'example' 'history_note' 'editorial_note' 'pref_label' 'alt_label' 'hidden_label'
    'value_meaning' 'not_to_confuse_with' 'mapping' 'defined_concept' 'origin' 'verified_query' 'rule_level'
    'rule_exception' 'data_type' 'migration' 'data_extension').

"The reasons of the keys left refused, { key name -> reason String } (decision P5-46(1)): empty, since phase 5,
 Task 16 enabled every key. A key taken out of enabledKeys must be given its reason here, in the same commit, and a
 row in docs/deviations.md; table refuses to build a refused row without one."
PBSemanticWriteGate class >> refusalReasons
  ^ #().

"The table: { key. state. rc6 check. reason } per key; the operations, then the statement pairs (operation by
 kind), then the features. A row is #enabled when enabledKeys (enabledStatementKinds) names it, its reason nil;
 otherwise #refused, with its reason from refusalReasons (PBUnexpectedError when it has none)."
PBSemanticWriteGate class >> table
  | rows row |
  rows := OrderedCollection new.
  row := [:key :enabled :check |
    enabled
      ifTrue: [{ key. #enabled. check. nil }]
      ifFalse: [{ key. #refused. check. self _reasonOf: key }]].
  self _operationRows do: [:each |
    rows add: (row value: each first value: (self enabledKeys includes: each first) value: (each at: 2))].
  self statementOperations do: [:op |
    self statementKinds do: [:kind |
      rows add: (row value: { op asSymbol. kind } value: (self enabledStatementKinds includes: kind)
        value: (self _statementCheck: op))]].
  self _featureRows do: [:each |
    rows add: (row value: { each first } value: (self enabledKeys includes: each first) value: (each at: 2))].
  ^ rows asArray.

"The reason refusalReasons gives aKey; PBUnexpectedError when it gives none (a refused key always has one)."
PBSemanticWriteGate class >> _reasonOf: aKey
  | name |
  name := self keyName: aKey.
  ^ (self refusalReasons detect: [:a | a key = name] ifNone: [
      ^ PBUnexpectedError signal: 'The semantic write gate refuses ' , name , ' without a reason (refusalReasons)']) value.

"A copy of aTable with the rows of aCollectionOfKeys #enabled (the seam of the gate's own tests)."
PBSemanticWriteGate class >> table: aTable enabling: aCollectionOfKeys
  | names |
  names := (aCollectionOfKeys collect: [:k | self keyName: k]) asArray.
  ^ aTable collect: [:row |
    (names includes: (self keyName: row first))
      ifTrue: [{ row first. #enabled. row at: 3. nil }]
      ifFalse: [row]].

"A copy of aTable with the rows of aCollectionOfKeys #refused for aReason (the seam of the gate's own tests, and of
 the tests that show a write refused under a key; nil refuses every row)."
PBSemanticWriteGate class >> table: aTable refusing: aCollectionOfKeysOrNil reason: aReason
  | names |
  names := aCollectionOfKeysOrNil isNil ifTrue: [nil] ifFalse: [(aCollectionOfKeysOrNil collect: [:k | self keyName: k]) asArray].
  ^ aTable collect: [:row |
    (names isNil or: [names includes: (self keyName: row first)])
      ifTrue: [{ row first. #refused. row at: 3. aReason }]
      ifFalse: [row]].

"The name of aKey: 'create' for an operation, 'propose definition' for a statement pair, 'feature invariants'
 for a feature."
PBSemanticWriteGate class >> keyName: aKey
  aKey isString ifTrue: [^ aKey asString].
  aKey size = 1 ifTrue: [^ 'feature ' , aKey first asString].
  ^ aKey first asString , ' ' , aKey last asString.

PBSemanticWriteGate class >> rowOf: aKey in: aTable
  | name |
  name := self keyName: aKey.
  ^ aTable detect: [:row | (self keyName: row first) = name]
    ifNone: [PBUnexpectedError signal: 'The semantic write gate has no key ' , name].

"The refusal text of aKey (PBNotSupportedError semanticGateText:reason:), for a refused key."
PBSemanticWriteGate class >> textOf: aKey
  ^ self _textOf: (self rowOf: aKey in: self table).

PBSemanticWriteGate class >> _textOf: aRow
  ^ PBNotSupportedError semanticGateText: (aRow at: 3) reason: (aRow at: 4).

PBSemanticWriteGate class >> _pass: aKey in: aTable
  | row |
  row := self rowOf: aKey in: aTable.
  (row at: 2) == #enabled ifFalse: [^ PBNotSupportedError signal: (self _textOf: row)].
  ^ true.

"=== the checks ==================================================================="

"The operations check: answers without walking the features (values phases 1 to 3, decision V-9): the ValueSet of
 the operation keys that are enabled when every feature key is enabled, check:'s own rule, so empty once a feature
 is refused. Made when this file loads, from the constant tables; a value (protoST 0.20.0, Task 13c), so it never
 changes and the test seam answers it as it is. Every load computes it again from the tables it loads with: a class variable survives
 the class's redefinition, so a file re-loaded with a key refused again must not keep the Set of the earlier load,
 which would answer true for an operation the new tables refuse (phase 2 review, deferred item 12)."
PBSemanticWriteGate class >> _initializePassing
  | open passing |
  open := true.
  self _featureRows do: [:row | (self enabledKeys includes: row first) ifFalse: [open := false]].
  passing := ValueSet new.
  open ifTrue: [self _operationRows do: [:row |
    (self enabledKeys includes: row first) ifTrue: [passing := passing with: row first]]].
  PassingOperations := passing.

"PassingOperations itself, a ValueSet (the seam of the gate's own tests): a value, so a caller's write into it
 signals ModificationForbidden and changes no gate (decision V-9, Task 13c)."
PBSemanticWriteGate class >> _passingOperations
  ^ PassingOperations.

"Refuse anOperation unless its key and every feature key are enabled; the first refused key (the operation, then
 the features in table order) gives the text (decision P5-46). Since phase 5, Task 16 every key is enabled, so no
 write is refused here; the features a write reaches are no longer computed: a feature key turned #refused again
 refuses every gated write, a safe over-approximation of what the write reaches (rc6 checks every entity a write
 touches at commit, anti-goal 3). What the table enables is read from enabledKeys, the source of table itself:
 a write never builds the table (fix wave, ledger line 319). The refusal branch runs only once a key is refused
 again, and answers what check:table: answers over the same table; that refusal path, _pass:in:, is tested through
 the seam (semantic_write_gate.st, table:enabling:), not through this method, since the table refuses nothing.
 An operation of PassingOperations is answered at once (decision V-9); every other argument takes the walk, so its
 answer or refusal is the walk's."
PBSemanticWriteGate class >> check: anOperation
  (PassingOperations includes: anOperation) ifTrue: [^ true].
  (self enabledKeys includes: anOperation) ifFalse: [^ self _pass: anOperation in: self table].
  self _featureRows do: [:row |
    (self enabledKeys includes: row first) ifFalse: [^ self _pass: { row first } in: self table]].
  ^ true.

"check: over aTable (the seam of the gate's own tests: a copy with some keys refused, table:enabling:)."
PBSemanticWriteGate class >> check: anOperation table: aTable
  self _pass: anOperation in: aTable.
  self _featureRows do: [:row | self _pass: { row first } in: aTable].
  ^ true.

"Refuse aStatementOperation (#propose, #accept, #replace, #retract, #withdraw) of aKind unless its key is
 enabled. aKind nil (a statement id that names no statement, or a kind rc6 does not know) needs every kind of the
 operation enabled, the first refused in table order giving the text: what such a call would check is not known
 before rc6's own checks run."
PBSemanticWriteGate class >> check: aStatementOperation kind: aKind
  ^ ((self _kindsOf: aKind) allSatisfy: [:kind | self enabledStatementKinds includes: kind])
    ifTrue: [true]
    ifFalse: [self check: aStatementOperation kind: aKind table: self table].

PBSemanticWriteGate class >> check: aStatementOperation kind: aKind table: aTable
  (self _kindsOf: aKind) do: [:kind | self _pass: { aStatementOperation asSymbol. kind } in: aTable].
  ^ true.

"The kinds a statement operation of aKind is gated by: aKind, or every kind when aKind is nil or unknown."
PBSemanticWriteGate class >> _kindsOf: aKind
  ^ (aKind notNil and: [self statementKinds includes: aKind]) ifTrue: [{ aKind }] ifFalse: [self statementKinds].

PBSemanticWriteGate _initializePassing.
