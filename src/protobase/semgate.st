"protoBaseST: the feature-scoped write gate of the semantic layer (decision P5-2; plan phase 5, Task 6;
 pre-flight F1, F2, F21, F22).

 proto_db v2.0.0rc6 checks a semantic write at each semantic operation and at commit
 (transactions.py:3580 _check_semantic_commit, semantic/constraints.py:211 check_commit). protoBaseST ports those
 checks task by task; until a task ports a check, every write that check would guard is refused here, with a text
 naming the rc6 check and the task (PBNotSupportedError semanticGateText:task:). A write is never committed
 unchecked: an operation passes the gate only when its own key is enabled and every model feature its write
 reaches is enabled too.

 The gate is one constant table (PBSemanticWriteGate table), a row per key: { key. state. rc6 check. task }.
 - An operation key: the S5-W write operations (a Symbol: #create, #installModule, ...), each of which a task's
   enabling rule turns #enabled.
 - A statement key: { operation. kind }, for the five statement operations (propose, accept, replace, retract,
   withdraw) by every kind of rc6's STATEMENT_KINDS (statements.py:111): each kind is ported by its own task.
 - A feature key: { feature } (a one-element Array), a feature of the model a write can reach (an invariant, a
   bound, a key, a period, a maintained aggregate, an end index, ...): the operations of Tasks 9 and 10 are enabled first over models without them, and
   each feature is enabled by the task that ports its check.
 In phase 5, Task 6 every row is #refused; each later task flips its own rows in this table (enabledKeys, operations
 and features alike; Task 7 enabled #installModule, for installs that write no semantic catalog, and
 #setCatalogObject; Task 9 #create, #update, #link, #unlink and the feature #maintainedAggregate; Task 10 #relate,
 #unrelate, #supersede and the features #keys, #periods, #identity, #lineage and #endIndex; Task 11 #invoke
 and the features #invariants, #relationshipInvariants and #versionBinding; Task 13 #note, #acceptPolicy and the
 statement pairs of the kinds it ports, enabledStatementKinds; Task 12 #audit, the features #warnedRules and
 #auditedRules, and the statement pairs of verified_query, rule_level and rule_exception; Task 14 #proposeType,
 #reclassify, the feature #dataTypes and the statement pairs of data_type; Task 15 #proposeMigration, #promote,
 #backfill, #proposeExtension, the features #migrations and #dataExtensions and the statement pairs of migration
 and data_extension; Task 16 the D84 features #abstract, #complete, #disjoint, #bounds, #enumerations and
 #transitions), and the table test
 (tests/unit/semantic_write_gate.st) pins it against an independent list. The table is a constant: no state is
 kept anywhere (no mutable process-wide state); a test that needs an enabled key builds its own copy
 (table:enabling:) and passes it to the check:...table: seams."
Object subclass: #PBSemanticWriteGate.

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

"The task that ports the statements of aKind (pre-flight F2): Task 12 the rule kinds and the verified queries,
 Task 14 data_type, Task 15 migration and data_extension (re-targeted from Task 13, decision P5-39: an accepted
 extension needs mark_data_extension and the value-type audit of audit_transaction, which Task 15 ports), Task 13
 every other kind."
PBSemanticWriteGate class >> taskOfKind: aKind
  (#('rule_level' 'rule_exception' 'verified_query') includes: aKind) ifTrue: [^ 12].
  (#('migration' 'data_extension') includes: aKind) ifTrue: [^ 15].
  aKind = 'data_type' ifTrue: [^ 14].
  ^ 13.

"The rc6 check of a statement operation."
PBSemanticWriteGate class >> _statementCheck: anOperation
  anOperation = 'propose' ifTrue: [^ 'semantic/session.py:1058 propose and semantic/statements.py:1086 check_statement'].
  anOperation = 'accept' ifTrue: [^ 'semantic/session.py:1087 accept, semantic/statements.py:1086 check_statement and :1663 run_accept_policy'].
  anOperation = 'replace' ifTrue: [^ 'semantic/session.py:1121 replace, semantic/statements.py:1086 check_statement and :1663 run_accept_policy'].
  anOperation = 'retract' ifTrue: [^ 'semantic/session.py:1145 retract and semantic/statements.py:1663 run_accept_policy'].
  ^ 'semantic/session.py:1202 withdraw'.

"The operation rows: { key. check. task }, in the order of the plan's S5-W list."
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

"The feature rows: { feature. check. task }, P5-2's features with the tasks of the plan's enabling rules."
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

"The table: { key. state. rc6 check. task } per key; the operations, then the statement pairs (operation by
 kind), then the features. A row is #refused until a task's enabling rule enables it (enabledKeys)."
PBSemanticWriteGate class >> table
  | rows |
  rows := OrderedCollection new.
  self _operationRows do: [:row |
    rows add: { row first. ((self enabledKeys includes: row first) ifTrue: [#enabled] ifFalse: [#refused]). row at: 2. row at: 3 }].
  self statementOperations do: [:op |
    self statementKinds do: [:kind |
      rows add: { { op asSymbol. kind }.
        ((self enabledStatementKinds includes: kind) ifTrue: [#enabled] ifFalse: [#refused]).
        self _statementCheck: op. self taskOfKind: kind }]].
  self _featureRows do: [:row |
    rows add: { { row first }. ((self enabledKeys includes: row first) ifTrue: [#enabled] ifFalse: [#refused]). row at: 2. row at: 3 }].
  ^ rows asArray.

"A copy of aTable with the rows of aCollectionOfKeys #enabled (the seam of the gate's own tests, and of a
 task's tests before it flips its rows here)."
PBSemanticWriteGate class >> table: aTable enabling: aCollectionOfKeys
  | names |
  names := (aCollectionOfKeys collect: [:k | self keyName: k]) asArray.
  ^ aTable collect: [:row |
    (names includes: (self keyName: row first))
      ifTrue: [{ row first. #enabled. row at: 3. row at: 4 }]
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

"The refusal text of aKey (PBNotSupportedError semanticGateText:task:)."
PBSemanticWriteGate class >> textOf: aKey
  ^ self _textOf: (self rowOf: aKey in: self table).

PBSemanticWriteGate class >> _textOf: aRow
  ^ PBNotSupportedError semanticGateText: (aRow at: 3) task: (aRow at: 4).

PBSemanticWriteGate class >> _pass: aKey in: aTable
  | row |
  row := self rowOf: aKey in: aTable.
  (row at: 2) == #enabled ifFalse: [^ PBNotSupportedError signal: (self _textOf: row)].
  ^ true.

"=== the checks ==================================================================="

"Refuse anOperation unless its key and every feature it reaches over aTypeName in aModel are enabled; the first
 refused key (the operation, then the features in table order) gives the text. aModel is the verified model of
 the version written (nil: no model, so no feature), aTypeName the type the write is about (nil: none)."
PBSemanticWriteGate class >> check: anOperation in: aModel for: aTypeName
  ^ self check: anOperation in: aModel for: aTypeName table: self table.

PBSemanticWriteGate class >> check: anOperation in: aModel for: aTypeName table: aTable
  self _pass: anOperation in: aTable.
  (self featuresReachedBy: anOperation in: aModel for: aTypeName) do: [:feature | self _pass: feature in: aTable].
  ^ true.

"Refuse the feature aFeature (a Symbol of the feature rows) unless it is enabled: a write whose own declaration
 states a feature (a tighten that makes a type abstract, say; phase 5, Task 15) is refused before its checks run."
PBSemanticWriteGate class >> checkFeature: aFeature
  ^ self _pass: { aFeature } in: self table.

"Refuse aStatementOperation (#propose, #accept, #replace, #retract, #withdraw) of aKind unless its key is
 enabled. aKind nil (a statement id that names no statement, or a kind rc6 does not know) needs every kind of the
 operation enabled, the first refused in table order giving the text: what such a call would check is not known
 before rc6's own checks run."
PBSemanticWriteGate class >> check: aStatementOperation kind: aKind in: aModel
  ^ self check: aStatementOperation kind: aKind in: aModel table: self table.

PBSemanticWriteGate class >> check: aStatementOperation kind: aKind in: aModel table: aTable
  | kinds |
  kinds := (aKind notNil and: [self statementKinds includes: aKind]) ifTrue: [{ aKind }] ifFalse: [self statementKinds].
  kinds do: [:kind | self _pass: { aStatementOperation asSymbol. kind } in: aTable].
  ^ true.

"=== the features a write reaches =================================================="

"The feature keys ({ feature }) a write of anOperation about aTypeName reaches in aModel, in table order. A write
 reaches the features declared on aTypeName and on each of its ancestors (PBComposition linearizationOf:in:), a
 disjointness declared on either side (controller ruling, Task 1 review), and the features of every type of a
 closure (controller ruling, Task 6 re-review): every type a role or attribute of the written type or its ancestors
 targets, with the target's subtypes and the lineages of both (rc6 acts on the actual target record's type), then,
 transitively, every owner O a maintained aggregate climbs to: a reached type with an end toward O whose inverse O,
 or a subtype of O, keeps an aggregate over adds O, its subtypes and their lineages (rc6 _write calls _propagate,
 which writes each owner through _write again, entities.py:1254-1257 and :1400-1415, and _set_end on the target
 goes through _write, :1685-1691: Line -> Order.total -> Customer.total checks Customer at commit); a type already
 reached is not added again, so the closure ends over cycles. rc6's writes act on the other side of a role (controller ruling, Task 6 review: create and link check the target's
 inverse end, entities.py:1592-1597 and :1725-1727; _apply_link rewrites the target's cell, :1709-1714;
 check_commit, constraints.py:211, checks cardinality, relationship invariants and the warned and audited rules of
 every touched entity, targets included). Besides, #maintainedAggregate when a maintained aggregate
 (computed_stored) is kept by the written type, by one of its targets, or by a type over an end whose target is
 the written type or an ancestor of it (entities.py:1254-1257 _write and _propagate, :609 has_aggregates_over); and
 #endIndex when an element of the written type or of a target type declares index_by (the end indexes a write
 re-keys, :1700-1706). A write with no type, or about a type aModel does not hold, reaches none (the operation's
 own checks refuse an unknown type). Read from the verified model:
 - #abstract, #complete, #periods (validity), #identity (identified): the entity's own flags.
 - #invariants: a constraint not declared enforced=False; #relationshipInvariants besides when the entity has
   roles. #warnedRules, #auditedRules: a constraint declared enforced=False with that level (a described rule of
   no level is never checked).
 - #keys: a relationship (an entity with roles) with a key, or an element whose target is one.
 - #bounds: an element's cardinality or inverse_cardinality other than one, many, 0..1 and 1..*.
 - #enumerations: an element whose enumeration is enforced (PBComposition valuesEnforced:element:).
 - #transitions, #lineage, #versionBinding (binding 'lineage', 'version'), #migrations (aliases, retired,
   storage on an element; retired on the entity): the element's declarations.
 - #dataTypes, #dataExtensions: an entity declared by a data module (PBStatements isDataDeclared:) reaches
   #dataTypes; an element so declared reaches #dataTypes when only data_type statements declared it (the statement
   ids of its provenance are those of data-declared entities), #dataExtensions otherwise (Task 15)."
PBSemanticWriteGate class >> featuresReachedBy: anOperation in: aModel for: aTypeName
  | entities lineage reached found index |
  (aModel isNil or: [aTypeName isNil]) ifTrue: [^ #()].
  entities := aModel at: 'entities' ifAbsent: [nil].
  (entities isNil or: [(entities includesKey: aTypeName) not]) ifTrue: [^ #()].
  lineage := PBComposition linearizationOf: aTypeName in: aModel.
  "The types the write reaches, a closure guarded by the reached set: the lineage; every target of a role or
   attribute of the lineage, with the target's subtypes and the lineages of both (rc6 acts on the actual target
   record's type); then, transitively, every owner a maintained aggregate climbs to."
  reached := OrderedCollection new.
  self _reach: aTypeName in: aModel subtypes: false into: reached.
  lineage do: [:name |
    (self _elementsOf: (entities at: name)) do: [:element |
      | target |
      target := element at: 'target' ifAbsent: [nil].
      (target notNil and: [entities includesKey: target]) ifTrue: [
        self _reach: target in: aModel subtypes: true into: reached]]].
  index := 1.
  [index <= reached size] whileTrue: [
    (self _elementsOf: (entities at: (reached at: index))) do: [:element |
      | target inverse |
      target := element at: 'target' ifAbsent: [nil].
      inverse := element at: 'inverse' ifAbsent: [nil].
      (target notNil and: [inverse notNil and: [(entities includesKey: target)
          and: [(PBComposition subtypesOf: target in: aModel) anySatisfy: [:owner |
            (entities includesKey: owner) and: [self _keepsAggregate: (entities at: owner) over: inverse]]]]])
        ifTrue: [self _reach: target in: aModel subtypes: true into: reached]].
    index := index + 1].
  found := Set new.
  reached do: [:name | self _featuresOf: (entities at: name) in: aModel entities: entities into: found].
  entities keysAndValuesDo: [:name :entity |
    ((entity at: 'disjoint_with' ifAbsent: [#()]) ifNil: [#()]) asArray do: [:other |
      (lineage includes: other) ifTrue: [found add: #disjoint]].
    (self _elementsOf: entity) do: [:element |
      (element at: 'kind' ifAbsent: [nil]) = 'computed_stored' ifTrue: [
        ((reached includes: name) or: [self _aggregate: element of: entity over: lineage])
          ifTrue: [found add: #maintainedAggregate]]]].
  ^ (self _featureRows select: [:row | found includes: row first]) collect: [:row | { row first }].

"Add aTypeName and its lineage to aReached, with its subtypes and their lineages when withSubtypes; a type already
 reached is not added again (the guard that ends the closure over cycles)."
PBSemanticWriteGate class >> _reach: aTypeName in: aModel subtypes: withSubtypes into: aReached
  | names |
  names := withSubtypes ifTrue: [PBComposition subtypesOf: aTypeName in: aModel] ifFalse: [{ aTypeName }].
  (names includes: aTypeName) ifFalse: [names := names asOrderedCollection add: aTypeName; yourself].
  names do: [:name |
    (PBComposition linearizationOf: name in: aModel) do: [:each |
      (aReached includes: each) ifFalse: [aReached add: each]]].

"Whether anEntity keeps a maintained aggregate (computed_stored) over its end named anEndName (rc6
 aggregates_over: the expression's second item names the end), so that a write through that end's inverse
 propagates to it (entities.py:1254-1257 _write, :1400-1415 _propagate)."
PBSemanticWriteGate class >> _keepsAggregate: anEntity over: anEndName
  ^ (self _elementsOf: anEntity) anySatisfy: [:element |
    | ast |
    ast := ((element at: 'expression' ifAbsent: [nil]) ifNil: [PBItemMap new]) at: 'ast' ifAbsent: [nil].
    (element at: 'kind' ifAbsent: [nil]) = 'computed_stored'
      and: [ast notNil and: [ast isString not and: [ast size >= 2 and: [(ast at: 2) = anEndName]]]]].

"The elements of anEntity: its attributes, roles and elements, as the verified model and a composed model hold them."
PBSemanticWriteGate class >> _elementsOf: anEntity
  | out |
  out := OrderedCollection new.
  #('attributes' 'roles' 'elements') do: [:key |
    out addAll: ((anEntity at: key ifAbsent: [#()]) ifNil: [#()]) asArray].
  ^ out.

"Whether the maintained aggregate anElement (computed_stored) of anEntity is kept over an end whose target is one
 of the types of aLineage (rc6 aggregates_over: the expression's second item names the end)."
PBSemanticWriteGate class >> _aggregate: anElement of: anEntity over: aLineage
  | ast end endElement |
  ast := ((anElement at: 'expression' ifAbsent: [nil]) ifNil: [PBItemMap new]) at: 'ast' ifAbsent: [nil].
  (ast isNil or: [ast isString or: [ast size < 2]]) ifTrue: [^ false].
  end := ast at: 2.
  endElement := (self _elementsOf: anEntity) detect: [:each | (each at: 'name' ifAbsent: [nil]) = end] ifNone: [nil].
  endElement isNil ifTrue: [^ false].
  ^ aLineage includes: (endElement at: 'target' ifAbsent: [nil]).

PBSemanticWriteGate class >> _truthy: aValue
  ^ PBComposition _truthy: aValue.

"Whether every statement that declared the data-declared element anElement is a data_type (Task 14) rather than a
 data_extension (Task 15): each statement id of its provenance is the declaring statement of a data-declared entity of
 aModel, the first statement its provenance names (rc6 _check_data_statement's declared_by and declaring: the
 data_type statement that made the entity comes first; a data type's statement declares its own elements and the
 inverses it adds to other types). An extension of a data type appends its own id to the entity's provenance
 (compose.py _own_folds, statements.py named), so it is never a declaring statement: an element it adds or changes
 reaches #dataExtensions (fix round 1)."
PBSemanticWriteGate class >> _declaredByDataTypes: anElement in: aModel
  | ids declaring |
  ids := self _statementsOf: anElement.
  ids isEmpty ifTrue: [^ false].
  declaring := Set new.
  (aModel at: 'entities' ifAbsent: [PBItemMap new]) keysAndValuesDo: [:name :entity | | own |
    (PBStatements isDataDeclared: entity) ifTrue: [
      own := self _statementsOf: entity.
      own isEmpty ifFalse: [declaring add: own first]]].
  ^ ids allSatisfy: [:id | declaring includes: id].

"The statements the provenance of a data-declared item names: every entry after its data modules (data:<module>)."
PBSemanticWriteGate class >> _statementsOf: anItem
  ^ ((anItem at: 'provenance' ifAbsent: [#()]) ifNil: [#()]) asArray reject: [:each |
    (PBStatements _isText: each) and: [each beginsWith: PBStatements dataModulePrefix]].

PBSemanticWriteGate class >> _featuresOf: anEntity in: aModel entities: theEntities into: aSet
  | relationship |
  relationship := self _truthy: (anEntity at: 'roles' ifAbsent: [nil]).
  (self _truthy: (anEntity at: 'abstract' ifAbsent: [nil])) ifTrue: [aSet add: #abstract].
  (self _truthy: (anEntity at: 'complete' ifAbsent: [nil])) ifTrue: [aSet add: #complete].
  (self _truthy: (anEntity at: 'disjoint_with' ifAbsent: [nil])) ifTrue: [aSet add: #disjoint].
  (self _truthy: (anEntity at: 'validity' ifAbsent: [nil])) ifTrue: [aSet add: #periods].
  (self _truthy: (anEntity at: 'identified' ifAbsent: [nil])) ifTrue: [aSet add: #identity].
  (self _truthy: (anEntity at: 'retired' ifAbsent: [nil])) ifTrue: [aSet add: #migrations].
  (relationship and: [self _truthy: (anEntity at: 'key' ifAbsent: [nil])]) ifTrue: [aSet add: #keys].
  (PBStatements isDataDeclared: anEntity) ifTrue: [aSet add: #dataTypes].
  ((anEntity at: 'constraints' ifAbsent: [#()]) ifNil: [#()]) asArray do: [:constraint |
    (constraint at: 'enforced' ifAbsent: [true]) == false
      ifTrue: [| level |
        level := constraint at: 'level' ifAbsent: [nil].
        level = 'warned' ifTrue: [aSet add: #warnedRules].
        level = 'audited' ifTrue: [aSet add: #auditedRules]]
      ifFalse: [
        aSet add: #invariants.
        relationship ifTrue: [aSet add: #relationshipInvariants]]].
  (self _elementsOf: anEntity) do: [:element |
    self _featuresOfElement: element in: aModel entities: theEntities into: aSet].

PBSemanticWriteGate class >> _featuresOfElement: anElement in: aModel entities: theEntities into: aSet
  | target binding |
  #('cardinality' 'inverse_cardinality') do: [:key |
    | cardinality |
    cardinality := anElement at: key ifAbsent: [nil].
    (cardinality notNil and: [(#('one' 'many' '0..1' '1..*') includes: cardinality) not]) ifTrue: [aSet add: #bounds]].
  (PBComposition valuesEnforced: aModel element: anElement) ifTrue: [aSet add: #enumerations].
  (self _truthy: (anElement at: 'transitions' ifAbsent: [nil])) ifTrue: [aSet add: #transitions].
  (self _truthy: (anElement at: 'index_by' ifAbsent: [nil])) ifTrue: [aSet add: #endIndex].
  binding := anElement at: 'binding' ifAbsent: [nil].
  binding = 'lineage' ifTrue: [aSet add: #lineage].
  binding = 'version' ifTrue: [aSet add: #versionBinding].
  (#('aliases' 'retired' 'storage') anySatisfy: [:key | self _truthy: (anElement at: key ifAbsent: [nil])])
    ifTrue: [aSet add: #migrations].
  (PBStatements isDataDeclared: anElement) ifTrue: [
    aSet add: ((self _declaredByDataTypes: anElement in: aModel) ifTrue: [#dataTypes] ifFalse: [#dataExtensions])].
  target := anElement at: 'target' ifAbsent: [nil].
  (target notNil and: [theEntities includesKey: target]) ifTrue: [
    | other |
    other := theEntities at: target.
    ((self _truthy: (other at: 'roles' ifAbsent: [nil])) and: [self _truthy: (other at: 'key' ifAbsent: [nil])])
      ifTrue: [aSet add: #keys]].
