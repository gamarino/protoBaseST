"EXPECT: ok 78"
"The feature-scoped write gate (decision P5-2; plan phase 5, Task 6; pre-flight F1, F2, F6, F21, F22), and the
 writes of records of formats 5 and 8 (phase 5, Task 5; pre-flight F28).

 The gate. proto_db v2.0.0rc6 checks a semantic write at each semantic operation and at commit
 (transactions.py:3580 _check_semantic_commit, semantic/constraints.py:211 check_commit). PBSemanticWriteGate
 (semgate.st) holds one constant table: a key per S5-W write operation, per statement (operation, kind) pair and
 per model feature a write can reach, each #refused or #enabled with the rc6 check behind it and the phase-5 task
 that ports it. The table is pinned here against an independent list (F22): the S5-W write operations of the plan
 and of docs/reference.md, the five statement operations by rc6's own STATEMENT_KINDS (read from the rc6 venv),
 and the model features of P5-2, the Task 6 review and the plan's enabling rules, each with the task the plan names; never against
 the table's own literal. Each refused operation is refused through its public selector with the table's text,
 PBNotSupportedError semanticGateText:task: (F21), which names the rc6 check and the task; a write over a
 snapshot's session is rc6's PBUserError first (session.py _transaction: a session over a snapshot is
 read-only). The features a write reaches (PBSemanticWriteGate featuresReachedBy:in:for:) are read from the
 model: the features declared on the written type and its ancestors, a disjointness either side declares
 (controller ruling, Task 1 review), and over one role step the features of every target type, a maintained
 aggregate over the type and an end index (controller ruling, Task 6 review), checked over a model of one type per
 feature; with an operation enabled in a
 test copy of the table, a write that reaches a refused feature is refused with that feature's text.

 A session over a transaction is no longer refused (phase 5, Task 6; its reads: semantic_tx_reads.st). The
 invocation of an intent (PBBoundIntent >> invoke:, P3-37) binds, then goes through the session that read the
 version (rc6 BoundIntent calls session.invoke): over a snapshot the read-only PBUserError, over a transaction
 the gate under #invoke.

 Over a space proto_db v2.0.0rc6 wrote (../interop/_rc6_gate_space.sh write: database erp, erp_model installed, a
 user, a person and an opportunity created through rc6's semantic session; its root is version 8): every gated
 write is refused, and plain writes to the same database commit (a root, a new cell, and a root holding the
 stored opportunity record, kept by pointer); the root stays version 8; then rc6 reads every one back
 (../interop/_rc6_gate_space.sh read), the opportunity still reads through rc6's semantic session, and rc6's
 verifier accepts the space. A plain write of a record of format 5 or 8 commits since phase 5 (Task 5; it was
 refused until then, pre-flight F28): a record with parents (format 5) and a record holding UNKNOWN or NO_VALUE in
 an attribute (format 8), each read back by protoBaseST and by rc6 (its parents, its value). UNKNOWN and NO_VALUE
 anywhere else (a root, a cell, a list element, inside a record attribute's list or map) are refused with rc6's
 texts (../interop/_rc6_record_writers.sh texts; Rc6Refusal), and nothing of them is written: no segment byte
 changes and no segment is added. The opt-in of an attribute to UNKNOWN (the catalog's unknown_allowed) is the
 semantic layer's check (Task 9); rc6's plain DBObject accepts either value in any attribute, as protoBaseST does.
 Without the rc6 interop venv only the checks that need no rc6 are run and the file ends with a SKIP line (counted
 as skipped)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_rc6refusal'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_regions'.

| c json gate made written cell tree space db tr snap deal outcome refusal readBack read rootBytes scratch segmentBytes
  before texts refused table ops opTasks statementOps kindTask features names rowOf ent model expected kinds s ann task13Kinds
  cases gated variants enabled ranBefore |
c := Check new.
json := (Import from: 'json') JSON.
"The class and text of what aBlock signals, or 'no error'."
refusal := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }]].
"The refusal the table gives aKey, the text its public selector must signal."
gate := [:aKey | { #PBNotSupportedError. PBSemanticWriteGate textOf: aKey }].

"=== the independent list (F22): the plan's S5-W writes and P5-2's features, each with the task the plan names ==="
"S5-W (plan section 'The write spelling S5-W'; docs/reference.md 'Semantic writes'): the write operations, and the
 task whose enabling rule owns each (Tasks 7-16 of the plan)."
opTasks := { 'installModule' -> 7. 'setCatalogObject' -> 7. 'create' -> 9. 'update' -> 9. 'link' -> 9.
  'unlink' -> 9. 'relate' -> 10. 'unrelate' -> 10. 'supersede' -> 10. 'reclassify' -> 14. 'note' -> 13.
  'invoke' -> 11. 'proposeExtension' -> 15. 'proposeType' -> 14. 'proposeMigration' -> 15. 'promote' -> 15.
  'audit' -> 12. 'backfill' -> 15. 'acceptPolicy' -> 13 }.
statementOps := #('propose' 'accept' 'replace' 'retract' 'withdraw').
"F2: Task 12 the rule kinds and verified queries, Task 14 data_type, Task 15 migration, Task 13 every other kind;
 data_extension, #proposeExtension and the feature #dataExtensions moved from Task 13 to Task 15 (decision P5-39:
 an accepted extension needs mark_data_extension and the value-type audit of audit_transaction, Task 15's)."
kindTask := [:k | (#('rule_level' 'rule_exception' 'verified_query') includes: k) ifTrue: [12]
  ifFalse: [(#('migration' 'data_extension') includes: k) ifTrue: [15] ifFalse: [k = 'data_type' ifTrue: [14] ifFalse: [13]]]].
"P5-2 and F1: the features, with their owners (Tasks 9 to 16's enabling rules); the maintained aggregates (Task 9)
 and the end indexes (Task 10) by the controller's ruling of the Task 6 review; the version binding moved from Task 10
 to Task 11, whose direct-mode writes its rc6 tests exercise (decision P5-33)."
features := { 'invariants' -> 11. 'relationshipInvariants' -> 11. 'warnedRules' -> 12. 'auditedRules' -> 12.
  'abstract' -> 16. 'complete' -> 16. 'disjoint' -> 16. 'bounds' -> 16. 'enumerations' -> 16. 'transitions' -> 16.
  'keys' -> 10. 'periods' -> 10. 'identity' -> 10. 'lineage' -> 10. 'versionBinding' -> 11. 'migrations' -> 15.
  'maintainedAggregate' -> 9. 'endIndex' -> 10.
  'dataExtensions' -> 15. 'dataTypes' -> 14 }.
"The kinds Task 13 ports (F2: every kind but the rule kinds, verified_query, migration, data_type and, by decision
 P5-39, data_extension), listed here from the plan, never from the table."
task13Kinds := #('definition' 'scope_note' 'example' 'history_note' 'editorial_note' 'pref_label' 'alt_label'
  'hidden_label' 'value_meaning' 'not_to_confuse_with' 'mapping' 'defined_concept' 'origin').
table := PBSemanticWriteGate table.
names := [:rows | ((rows collect: [:row | (PBSemanticWriteGate keyName: row first) -> (row at: 4)]) asArray
  asSortedCollection: [:x :y | x key <= y key]) asArray].
rowOf := [:aKey | table detect: [:row | (PBSemanticWriteGate keyName: row first) = (PBSemanticWriteGate keyName: aKey)] ifNone: [nil]].

c that: 'the gate text names the rc6 check and the task that ports it (F21)'
  is: (PBNotSupportedError semanticGateText: 'a check' task: 9)
  equals: 'This write is checked by the semantic layer in proto_db (a check); protoBaseST refuses it until phase 5, Task 9, ports that check'.
c that: 'the gate text of a key left refused at release gives its reason instead (F21, Task 19)'
  is: (PBNotSupportedError semanticGateText: 'a check' task: 'it is a deviation (docs/deviations.md)')
  equals: 'This write is checked by the semantic layer in proto_db (a check); protoBaseST refuses it: it is a deviation (docs/deviations.md)'.
c that: 'every key of the table is enabled: the operations Tasks 7, 9, 10, 11, 12, 13, 14 and 15 enabled (installModule, setCatalogObject; create, update, link, unlink; relate, unrelate, supersede; invoke; audit; note, acceptPolicy; reclassify, proposeType; proposeExtension, proposeMigration, promote, backfill), the features Tasks 9, 10, 11, 12, 14, 15 and 16 enabled (maintainedAggregate; keys, periods, identity, lineage, endIndex; invariants, relationshipInvariants, versionBinding; warnedRules, auditedRules; dataTypes; migrations, dataExtensions; abstract, complete, disjoint, bounds, enumerations, transitions) and the five statement operations of every kind'
  is: (((table reject: [:row | (row at: 2) == #refused]) collect: [:row | PBSemanticWriteGate keyName: row first]) asArray
    asSortedCollection: [:x :y | x <= y]) asArray
  equals: (((opTasks select: [:a | #(7 9 10 11 12 13 14 15) includes: a value]) collect: [:a | a key]) asArray
    , #('feature maintainedAggregate' 'feature keys' 'feature periods' 'feature identity' 'feature lineage' 'feature endIndex'
      'feature invariants' 'feature relationshipInvariants' 'feature versionBinding' 'feature warnedRules' 'feature auditedRules'
      'feature dataTypes' 'feature migrations' 'feature dataExtensions' 'feature abstract' 'feature complete'
      'feature disjoint' 'feature bounds' 'feature enumerations' 'feature transitions')
    , ((statementOps inject: OrderedCollection new into: [:all :op |
      all addAll: ((task13Kinds , #('verified_query' 'rule_level' 'rule_exception' 'data_type' 'migration' 'data_extension')) collect: [:k | op , ' ' , k]); yourself]) asArray)
    asSortedCollection: [:x :y | x <= y]) asArray.
c that: 'every row names its rc6 check by path and line, and its key once'
  is: { (table reject: [:row | ((row at: 3) isString and: [(row at: 3) includesSubstring: '.py:'])]) size.
    (table collect: [:row | PBSemanticWriteGate keyName: row first]) asSet size = table size }
  equals: #(0 true).
c that: 'the operation keys are the S5-W writes, each naming the task the plan names'
  is: (names value: (table select: [:row | row first isString])) equals: (names value: (opTasks collect: [:a | { a key. nil. nil. a value }])).
c that: 'the feature keys are P5-2''s features, each naming the task the plan names'
  is: (names value: (table select: [:row | row first isString not and: [row first size = 1]]))
  equals: (names value: (features collect: [:a | { { a key }. nil. nil. a value }])).
c that: 'textOf: is the gate text of the row''s check and task'
  is: (table reject: [:row | (PBSemanticWriteGate textOf: row first) = (PBNotSupportedError semanticGateText: (row at: 3) task: (row at: 4))]) size
  equals: 0.

"=== the features a write reaches (featuresReachedBy:in:for:), one type per feature ==="
ent := [:assocs | | m | m := PBItemMap new. assocs do: [:a | m at: a key put: a value]. m].
model := ent value: {
  'enumerations' -> (ent value: { 'm.E' -> (ent value: { 'name' -> 'm.E'. 'values' -> #('a' 'b'). 'enforced' -> true }) }).
  'entities' -> (ent value: {
    'm.Plain' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 'n'. 'kind' -> 'field'. 'value_type' -> 'int' } } }).
    'm.Abstract' -> (ent value: { 'abstract' -> true }).
    'm.Sub' -> (ent value: { 'supertypes' -> #('m.Abstract') }).
    'm.Complete' -> (ent value: { 'complete' -> true }).
    'm.Left' -> (ent value: { 'disjoint_with' -> #('m.Right') }).
    'm.Right' -> (ent value: { }).
    'm.RightSub' -> (ent value: { 'supertypes' -> #('m.Right') }).
    'm.Inv' -> (ent value: { 'constraints' -> { ent value: { 'name' -> 'inv'. 'expression' -> (ent value: { 'ast' -> #('const' true) }) } } }).
    'm.Warned' -> (ent value: { 'constraints' -> { ent value: { 'name' -> 'w'. 'enforced' -> false. 'level' -> 'warned' } } }).
    'm.Audited' -> (ent value: { 'constraints' -> { ent value: { 'name' -> 'a'. 'enforced' -> false. 'level' -> 'audited' } } }).
    'm.Described' -> (ent value: { 'constraints' -> { ent value: { 'name' -> 'd'. 'enforced' -> false } } }).
    'm.Rel' -> (ent value: { 'roles' -> { ent value: { 'name' -> 'r'. 'target' -> 'm.Plain' } }. 'key' -> #('r').
      'constraints' -> { ent value: { 'name' -> 'inv' } } }).
    'm.Bounded' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 'to'. 'target' -> 'm.Plain'. 'cardinality' -> '2..5' } } }).
    'm.Enum' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 'e'. 'kind' -> 'field'. 'enumeration' -> 'm.E' } } }).
    'm.Life' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 's'. 'kind' -> 'field'. 'transitions' -> (ent value: { 'a' -> #('b') }) } } }).
    'm.Period' -> (ent value: { 'validity' -> (ent value: { 'start' -> 'from'. 'end' -> 'to'. 'kind' -> 'date' }) }).
    'm.Ident' -> (ent value: { 'roles' -> { ent value: { 'name' -> 'r'. 'target' -> 'm.Plain' } }. 'identified' -> true }).
    'm.Lineage' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 'l'. 'target' -> 'm.Plain'. 'binding' -> 'lineage' } } }).
    'm.Bound' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 'v'. 'target' -> 'm.Plain'. 'binding' -> 'version' } } }).
    'm.Migrated' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 'n'. 'kind' -> 'field'. 'aliases' -> #('old') } } }).
    'm.DataType' -> (ent value: { 'provenance' -> #('data:module' 'stmt#00') }).
    'm.DataExt' -> (ent value: { 'provenance' -> #('code'). 'attributes' -> { ent value: { 'name' -> 'x'. 'kind' -> 'field'.
      'provenance' -> #('data:module' 'stmt#01') } } }).
    'm.Owner' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 'checked'. 'target' -> 'm.Inv'. 'cardinality' -> 'one' } } }).
    'm.Holder' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 'held'. 'target' -> 'm.Held'. 'cardinality' -> 'one'.
      'inverse' -> 'holders' } } }).
    'm.Held' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 'holders'. 'target' -> 'm.Holder'. 'cardinality' -> '1..3'.
      'inverse' -> 'held' } } }).
    'm.Total' -> (ent value: { 'attributes' -> {
      ent value: { 'name' -> 'lines'. 'target' -> 'm.Line'. 'cardinality' -> 'many' }.
      ent value: { 'name' -> 'total'. 'kind' -> 'computed_stored'. 'expression' -> (ent value: { 'ast' -> #('sum' 'lines' 'amount') }) } } }).
    'm.Line' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 'amount'. 'kind' -> 'field'. 'value_type' -> 'int' } } }).
    'm.Indexed' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 'items'. 'target' -> 'm.Item'. 'cardinality' -> 'many'.
      'inverse' -> 'owner'. 'index_by' -> #('name') } } }).
    'm.Item' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 'owner'. 'target' -> 'm.Indexed'. 'cardinality' -> 'one'.
      'inverse' -> 'items' } } }).
    'm.ALine' -> (ent value: { 'attributes' -> {
      ent value: { 'name' -> 'amount'. 'kind' -> 'field'. 'value_type' -> 'int' }.
      ent value: { 'name' -> 'order'. 'target' -> 'm.AOrder'. 'cardinality' -> 'one'. 'inverse' -> 'lines' } } }).
    'm.AOrder' -> (ent value: { 'attributes' -> {
      ent value: { 'name' -> 'lines'. 'target' -> 'm.ALine'. 'cardinality' -> 'many'. 'inverse' -> 'order' }.
      ent value: { 'name' -> 'customer'. 'target' -> 'm.ACustomer'. 'cardinality' -> 'one'. 'inverse' -> 'orders' }.
      ent value: { 'name' -> 'total'. 'kind' -> 'computed_stored'. 'expression' -> (ent value: { 'ast' -> #('sum' 'lines' 'amount') }) } } }).
    'm.ACustomer' -> (ent value: {
      'attributes' -> {
        ent value: { 'name' -> 'orders'. 'target' -> 'm.AOrder'. 'cardinality' -> 'many'. 'inverse' -> 'customer' }.
        ent value: { 'name' -> 'total'. 'kind' -> 'computed_stored'. 'expression' -> (ent value: { 'ast' -> #('sum' 'orders' 'total') }) } }.
      'constraints' -> { ent value: { 'name' -> 'big'. 'enforced' -> false. 'level' -> 'warned' } } }).
    'm.Party' -> (ent value: { }).
    'm.Company' -> (ent value: { 'supertypes' -> #('m.Party').
      'constraints' -> { ent value: { 'name' -> 'named'. 'expression' -> (ent value: { 'ast' -> #('const' true) }) } } }).
    'm.Contract' -> (ent value: { 'attributes' -> { ent value: { 'name' -> 'party'. 'target' -> 'm.Party'. 'cardinality' -> 'one' } } }) }) }.
expected := { 'm.Plain' -> #(). 'm.Abstract' -> #('abstract'). 'm.Sub' -> #('abstract'). 'm.Complete' -> #('complete').
  'm.Left' -> #('disjoint'). 'm.Right' -> #('disjoint'). 'm.RightSub' -> #('disjoint'). 'm.Inv' -> #('invariants').
  'm.Warned' -> #('warnedRules'). 'm.Audited' -> #('auditedRules'). 'm.Described' -> #().
  'm.Rel' -> #('invariants' 'relationshipInvariants' 'keys'). 'm.Bounded' -> #('bounds'). 'm.Enum' -> #('enumerations').
  'm.Life' -> #('transitions'). 'm.Period' -> #('periods'). 'm.Ident' -> #('identity'). 'm.Lineage' -> #('lineage').
  'm.Bound' -> #('versionBinding'). 'm.Migrated' -> #('migrations'). 'm.DataType' -> #('dataTypes').
  'm.DataExt' -> #('dataExtensions'). 'm.Unknown' -> #().
  'm.Owner' -> #('invariants'). 'm.Holder' -> #('bounds'). 'm.Held' -> #('bounds'). 'm.Total' -> #('maintainedAggregate').
  'm.Line' -> #('maintainedAggregate'). 'm.Indexed' -> #('endIndex'). 'm.Item' -> #('endIndex').
  'm.ALine' -> #('warnedRules' 'maintainedAggregate'). 'm.AOrder' -> #('warnedRules' 'maintainedAggregate').
  'm.ACustomer' -> #('warnedRules' 'maintainedAggregate'). 'm.Party' -> #(). 'm.Company' -> #('invariants').
  'm.Contract' -> #('invariants') }.
c that: 'the features a write reaches: those of the type and its ancestors, a disjointness either side declares, those of every role target over one step, a maintained aggregate over the type, an end index'
  is: (expected collect: [:a | a key -> ((PBSemanticWriteGate featuresReachedBy: #create in: model for: a key)
    collect: [:k | k first asString]) asArray]) asArray
  equals: expected.
c that: 'a write with no type (an audit, an install) reaches no feature'
  is: (PBSemanticWriteGate featuresReachedBy: #audit in: model for: nil) size equals: 0.
"With #create enabled in a test copy of the table whose every other key is refused (the mechanism, whatever the
 tasks enabled since), the first refused feature refuses, with its text."
enabled := PBSemanticWriteGate table: (table collect: [:row | { row first. #refused. row at: 3. row at: 4 }])
  enabling: { #create }.
c that: 'an enabled operation that reaches no refused feature passes the gate'
  is: (refusal value: [PBSemanticWriteGate check: #create in: model for: 'm.Plain' table: enabled]) equals: 'no error'.
c that: 'an enabled operation whose write reaches a refused feature is refused with that feature''s text'
  is: ({ 'm.Inv' -> #invariants. 'm.Rel' -> #invariants. 'm.Bounded' -> #bounds. 'm.Right' -> #disjoint } collect: [:a |
    (refusal value: [PBSemanticWriteGate check: #create in: model for: a key table: enabled]) = (gate value: { a value })]) asArray
  equals: #(true true true true).
c that: 'a create whose own type has no feature is refused by what its role reaches: the target''s invariant, its bounded inverse end, an end index (Task 6 review ruling)'
  is: ({ 'm.Owner' -> #invariants. 'm.Holder' -> #bounds. 'm.Item' -> #endIndex } collect: [:a |
    (refusal value: [PBSemanticWriteGate check: #create in: model for: a key table: enabled]) = (gate value: { a value })]) asArray
  equals: #(true true true).
c that: 'an aggregate over the target refuses the create while #maintainedAggregate is refused, and passes once Task 9 enabled it'
  is: { (refusal value: [PBSemanticWriteGate check: #create in: model for: 'm.Line'
      table: (table collect: [:row | (PBSemanticWriteGate keyName: row first) = 'feature maintainedAggregate'
        ifTrue: [{ row first. #refused. row at: 3. row at: 4 }] ifFalse: [row]])]) = (gate value: #(#maintainedAggregate)).
    refusal value: [PBSemanticWriteGate check: #create in: model for: 'm.Line'
      table: (PBSemanticWriteGate table: enabled enabling: { #(#maintainedAggregate) })] }
  equals: { true. 'no error' }.
"The closure (controller ruling, Task 6 re-review): a role reaches its target's subtypes (rc6 checks the actual target
 record's type), and a change climbs the maintained aggregates owner after owner (Line -> Order.total ->
 Customer.total: Customer is checked at commit), so it stays refused under Customer's key once #maintainedAggregate
 is enabled."
c that: 'a create toward a role reaches the features of the target''s subtypes (Company < Party declares an invariant)'
  is: (refusal value: [PBSemanticWriteGate check: #create in: model for: 'm.Contract' table: enabled]) equals: (gate value: #(#invariants)).
c that: 'a create of a line is refused naming the key of the customer its aggregates climb to, also with #maintainedAggregate enabled'
  is: { refusal value: [PBSemanticWriteGate check: #create in: model for: 'm.ALine' table: enabled].
    refusal value: [PBSemanticWriteGate check: #create in: model for: 'm.ALine'
      table: (PBSemanticWriteGate table: enabled enabling: { #(#maintainedAggregate) })] }
  equals: { gate value: #(#warnedRules). gate value: #(#warnedRules) }.
c that: 'a refused operation is refused with its own text, whatever it reaches (over a copy of the table with #promote refused, Task 15 having enabled every operation)'
  is: (refusal value: [PBSemanticWriteGate check: #promote in: model for: 'm.Inv'
    table: (table collect: [:row | row first == #promote ifTrue: [{ row first. #refused. row at: 3. row at: 4 }] ifFalse: [row]])])
  equals: (gate value: #promote).
"The mechanism over a copy of the table whose every key is refused (whatever the tasks enabled since)."
enabled := PBSemanticWriteGate table: (table collect: [:row | { row first. #refused. row at: 3. row at: 4 }])
  enabling: { { #propose. 'definition' } }.
c that: 'a statement operation is keyed by (operation, kind): an enabled pair passes, another kind is refused with its text'
  is: { refusal value: [PBSemanticWriteGate check: #propose kind: 'definition' in: model table: enabled].
    (refusal value: [PBSemanticWriteGate check: #propose kind: 'example' in: model table: enabled]) = (gate value: { #propose. 'example' }) }
  equals: { 'no error'. true }.
c that: 'a statement of no known kind (an unknown id) needs every kind of its operation enabled'
  is: (refusal value: [PBSemanticWriteGate check: #propose kind: nil in: model table: enabled])
  equals: (gate value: { #propose. ((table detect: [:row | row first isString not and: [row first size = 2
    and: [(row first first = 'propose') and: [row first last ~= 'definition']]]]) first) last }).

"Without the rc6 venv the rest is skipped, honestly: the runner counts a last line 'SKIP: ...' as a skip."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  "A failing check before the skip fails the file: only what was not run is a skip."
  c report = 'ok 17' ifFalse: [c report displayNl. Smalltalk exit: 1].
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 61 checks not run' displayNl.
  Smalltalk exit: 0].
"The statement kinds, from rc6 itself (statements.py STATEMENT_KINDS :111)."
kinds := json parse: (OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" -c "import json; from proto_db.semantic.statements import STATEMENT_KINDS; print(json.dumps(sorted(STATEMENT_KINDS)))"' })
  output trimSeparators.
c that: 'rc6 names its statement kinds' is: kinds size equals: 19.
c that: 'the statement keys are the five operations by rc6''s STATEMENT_KINDS, each naming the task the plan names'
  is: (names value: (table select: [:row | row first isString not and: [row first size = 2]]))
  equals: (names value: (statementOps inject: OrderedCollection new into: [:all :op |
    all addAll: (kinds collect: [:k | { { op. k }. nil. nil. kindTask value: k }]); yourself])).
"The work directory: a new mktemp -d under $WORK/scratch when WORK is set (the phase workspace), else under
 tests/interop/out (ignored by git); it is kept."
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/semantic-write-gate.XXXXXX' }) output trimSeparators.
texts := json parse: (OSProcess run: 'bash' arguments: #('../interop/_rc6_record_writers.sh' 'texts')) output trimSeparators.
made := OSProcess run: 'bash' arguments: { '../interop/_rc6_gate_space.sh'. 'write'. tree , '/space' }.
c that: 'rc6 wrote the gate space' is: made exitCode equals: 0.
made exitCode = 0 ifFalse: [made errorOutput displayNl. c report displayNl. Smalltalk exit: 1].
written := json parse: made output trimSeparators.
cell := written at: 'opportunity'.
rootBytes := [(PBRootRecord decode: (FileReference path: tree , '/space/space.root') binaryContents) version].
"The bytes of every segment of the space, by name (a refused commit must add none)."
segmentBytes := [((((FileReference path: tree , '/space') files select: [:f | f basename endsWith: '.seg'])
  collect: [:f | f basename -> f binaryContents]) asSortedCollection: [:a :b | a key <= b key]) asArray].
c that: 'the rc6 space is version 8 (its catalog uses semantic_evolution)' is: rootBytes value equals: 8.

space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
[db := space openDatabase: 'erp'.
 "=== every S5-W write refused through its public selector, with the table's text, naming its task (F22) ==="
 before := segmentBytes value.
 tr := db newTransaction.
 s := tr semanticSession.
 deal := PBMutableObject name: cell.
 ann := PBMutableObject name: (written at: 'user').
 cases := {
   #installModule -> [tr installModule: 'erp_regions'].
   #setCatalogObject -> [tr setCatalogObject: 'erp.User' to: 1].
   #create -> [s create: 'erp.Person' with: { 'name' -> 'Kim' }].
   #update -> [s update: deal with: { 'title' -> 'renamed' }].
   #link -> [s link: deal role: 'owner' to: ann].
   #unlink -> [s unlink: deal role: 'owner' from: ann].
   #relate -> [s relate: 'erp.Membership' with: { 'user' -> ann }].
   #unrelate -> [s unrelate: deal with: #()].
   #supersede -> [s supersede: deal at: DateTime nowUTC with: #()].
   #reclassify -> [s reclassify: deal as: 'erp.Person'].
   #note -> [s note: deal named: 'priority' value: 'low'].
   #invoke -> [s invoke: 'move_to' on: deal with: (PBCall selector: #value: arguments: #('won'))].
   #proposeExtension -> [s proposeExtensionOf: 'erp.Person' elements: #() entity: nil].
   #proposeType -> [s proposeType: 'erp.Partner' supertypes: #() elements: #() entity: nil].
   #proposeMigration -> [s proposeMigration: 'rename' about: 'erp.Person.company' to: nil conversion: nil reason: 'r'].
   #promote -> [s promote: 'erp.Opportunity.probability_range' reason: 'audited'].
   #audit -> [s audit: 'erp.Opportunity.probability_range'].
   #backfill -> [db backfill: 'stmt#00000000000000000000000000000000' attributedTo: (PBAttribution agent: 'ann') batch: 10].
   #acceptPolicy -> [space acceptPolicy: [:statement :attribution | true]] }.
 c that: 'the independent list''s operations each have a public selector here'
   is: ((cases collect: [:a | a key asString]) asArray asSortedCollection: [:x :y | x <= y]) asArray
   equals: ((opTasks collect: [:a | a key]) asArray asSortedCollection: [:x :y | x <= y]) asArray.
 (cases reject: [:case | PBSemanticWriteGate enabledKeys includes: case key]) do: [:case |
   gated := refusal value: case value.
   c that: 'the S5-W write ' , case key asString , ' is refused through its public selector with the table''s text, naming its task'
     is: { gated. (gated last includesSubstring: 'Task ' , ((rowOf value: case key) at: 4) printString , ',') }
     equals: { gate value: case key. true }].
 c that: 'audit:, enabled (Task 12), states rc6''s own refusal (rules.py _find_rule, crossed in rules_reports.st): an enforced invariant is structural, with nothing to audit'
   is: (refusal value: (cases detect: [:a | a key == #audit]) value)
   equals: { #PBValidationError. '''erp.Opportunity.probability_range'' is a structural rule: the commit refuses what violates it, so there is nothing to audit' }.
 c that: 'Task 10''s writes, enabled: relate of a membership missing a role, unrelate of an entity and supersede of a type without a period are refused as rc6 refuses them (the invariants they reach are enabled by Task 11)'
   is: (#(#relate #unrelate #supersede) collect: [:k | refusal value: (cases detect: [:a | a key == k]) value])
   equals: { { #PBValidationError. 'relate(''erp.Membership''): every role of a relationship is given; [''group''] are missing' }.
     { #PBValidationError. 'unrelate: ' , (PBStatements repr: cell) , ' is an entity, not a relationship atom' }.
     { #PBValidationError. 'supersede: ''erp.Opportunity'' has no period, so nothing of it starts or ends in the world; declare __validity__ = Validity(...) on it, or change it with update' } }.
 c that: 'Task 9''s writes, enabled, pass erp''s enforced invariants (Task 11): create, update and unlink run, link of an end already linked is refused as rc6 refuses it'
   is: (#(#create #update #link #unlink) collect: [:k | refusal value: (cases detect: [:a | a key == k]) value])
   equals: { 'no error'. 'no error'.
     { #PBValidationError. 'link(' , (PBStatements repr: cell) , ', ''owner''): the end ''owner'' of ''erp.Opportunity'' is linked to ' , (PBStatements repr: ann name) , '; unlink it first' }.
     'no error' }.
 "Task 7's and Task 8's keys: an install of a module the stored catalog lacks writes the semantic catalog (rc6
  merged_model answers a model): it passes the gate, composes at the call and is pending (Task 8 retired F11's
  refusal; the transaction's session reads the catalog its commit would write). A catalog update passes the gate
  and meets rc6's own checks (an object that is not a DBObject is refused); nothing is staged."
 c that: 'installModule: of a module the stored catalog lacks passes the gate and is pending (Task 8)'
   is: ([:t | | answer | answer := { refusal value: [t installModule: 'erp_regions']. t installsPending.
     ((t semanticSession catalog at: 'module_set') asArray includes: 'erp_regions') }. t abort. answer] value: db newTransaction)
   equals: { 'no error'. true. true }.
 c that: 'setCatalogObject:to: passes the gate and states rc6''s own refusal'
   is: { refusal value: (cases detect: [:a | a key == #setCatalogObject]) value. tr _installState isPending }
   equals: { { #PBValidationError. 'The catalog object of ''erp.User'' must be a DBObject, not int' }. false }.
 variants := {
   #proposeExtension -> [s proposeExtensionOf: 'erp.Person' elements: #() entity: nil module: 'm'].
   #promote -> [s promote: 'erp.Opportunity.probability_range' reason: 'audited' to: nil] }.
 "Task 15's writes, enabled: each states rc6's own refusal of what the gate space gives it (crossed by hand with rc6
  on a gate space it wrote: extend with no element is accepted, a rename without its new name, a tighten of a rule
  that is already structural and a backfill of an id that names no migration are refused), and so do their other
  spellings."
 c that: 'Task 15''s writes, enabled: proposeExtension:, proposeMigration:, promote: and backfill:, and the other spellings of the first and third, answer or refuse as rc6 does'
   is: ((#(#proposeExtension #proposeMigration #promote #backfill) collect: [:k | refusal value: (cases detect: [:a | a key == k]) value]) asArray
     , (variants collect: [:case | refusal value: case value]) asArray)
   equals: { 'no error'.
     { #PBValidationError. 'Invalid migration: a ''rename'' migration states [''name''] in ''to'', not None' }.
     { #PBValidationError. 'Invalid migration: a tighten states a tighter element: ''enforced'' true of an operational rule (or of a relationship invariant a catalog stored before relationship invariants were enforced); ''erp.Opportunity.probability_range'' is not one, or True is not true' }.
     { #PBValidationError. 'Invalid migration: there is no migration statement ''stmt#00000000000000000000000000000000''' }.
     'no error'.
     { #PBValidationError. 'Invalid migration: a tighten states a tighter element: ''enforced'' true of an operational rule (or of a relationship invariant a catalog stored before relationship invariants were enforced); ''erp.Opportunity.probability_range'' is not one, or True is not true' } }.
 c that: 'Task 14''s writes, enabled: reclassify of an opportunity as a person states rc6''s own refusal (entities.py reclassify, crossed in data_types_write.st), and proposeType:, in both spellings, writes its proposal'
   is: { refusal value: (cases detect: [:a | a key == #reclassify]) value.
     refusal value: (cases detect: [:a | a key == #proposeType]) value.
     refusal value: [s proposeType: 'erp.Partner2' supertypes: #() elements: #() entity: nil module: 'm'] }
   equals: { { #PBValidationError. 'reclassify(' , (PBStatements repr: cell) , ', ''erp.Person''): the cell is named for '
       , '''erp.Opportunity'', and holds an entity of that type or one of its subtypes; ''erp.Person'' is not one' }.
     'no error'. 'no error' }.
 c that: 'invoke:on:with:, enabled (Task 11), binds as rc6 binds: a call without the stage is refused with rc6''s text'
   is: (refusal value: [s invoke: 'move_to' on: deal with: (PBCall selector: #value arguments: #())])
   equals: { #PBValidationError. 'Intent ''move_to'': missing a required argument: ''stage''' }.
 c that: 'every statement kind is ported (Tasks 12 to 15): propose of a data_extension or a migration whose value is no extension or migration states rc6''s refusal (crossed by hand with rc6 on its gate space)'
   is: { (kinds reject: [:k | #(12 13 14 15) includes: (kindTask value: k)]) asArray.
     refusal value: [s propose: 'data_extension' about: 'erp.Person' value: 'v'].
     refusal value: [s propose: 'migration' about: 'erp.Person' value: 'v'] }
   equals: { #(). { #PBValidationError. 'Invalid statement: the value of a ''data_extension'' statement is an extension (write it with extend), not ''v''' }.
     { #PBValidationError. 'Invalid statement: the value of a ''migration'' statement is a migration (declare it with declare_migration), not ''v''' } }.
 c that: 'propose with qualifiers, evidence and a reason states the same refusal'
   is: (refusal value: [s propose: 'migration' about: 'erp.Person' value: 'v' qualifiers: nil evidence: #() reason: 'r'])
   equals: { #PBValidationError. 'Invalid statement: the value of a ''migration'' statement is a migration (declare it with declare_migration), not ''v''' }.
 "No statement is stored in the gate space: accept, replace, retract and withdraw of an id name no statement, and
  rc6's own text refuses them before any write (Task 13: the kind of a statement is known once it is found)."
 c that: 'accept, replace, retract and withdraw of an id that names no statement are refused with rc6''s text'
   is: ({ [s accept: 'stmt#00000000000000000000000000000000'].
       [s accept: 'stmt#00000000000000000000000000000000' reason: 'r'].
       [s replace: 'stmt#00000000000000000000000000000000' with: 'v' reason: 'r'].
       [s retract: 'stmt#00000000000000000000000000000000' reason: 'r'].
       [s withdraw: 'stmt#00000000000000000000000000000000' reason: 'r'] } collect: [:case | refusal value: case]) asSet asArray
   equals: { { #PBValidationError. 'There is no statement ''stmt#00000000000000000000000000000000''' } }.
 tr abort.
 "A write through a snapshot's session is rc6's refusal of a read-only session first (session.py _transaction)."
 snap := db snapshotAt: db history first.
 c that: 'a write through a snapshot''s session is rc6''s PBUserError: the session is read-only'
   is: (refusal value: [snap semanticSession create: 'erp.Person' with: { 'name' -> 'Kim' }])
   equals: { #PBUserError. 'A semantic session over Snapshot(''erp'', version=' , snap version printString
     , ') is read-only; write in a transaction (Database.new_transaction)' }.
 "=== the invocation of an intent (P3-37): it binds, then it runs through the session that read the version (Task 11) ==="
 deal := snap model entityAt: cell.
 c that: 'the opportunity reads through a session over a snapshot' is: { deal stage. deal title } equals: #('lead' 'ERP licences').
 c that: 'invoking an intent binds first, as rc6 binds (a call that does not bind is refused with rc6''s text)'
   is: (refusal value: [deal move_to invoke: (PBCall selector: #value arguments: #())]) first equals: #PBValidationError.
 c that: 'invoking an intent of a version a snapshot''s session read is rc6''s read-only PBUserError (BoundIntent goes through session.invoke)'
   is: (refusal value: [deal move_to invoke: (PBCall selector: #value: arguments: #('won'))])
   equals: { #PBUserError. 'A semantic session over Snapshot(''erp'', version=' , snap version printString
     , ') is read-only; write in a transaction (Database.new_transaction)' }.
 tr := db newTransaction.
 c that: 'invoking an intent of a version a transaction''s session read runs it (Task 11): move_to answers the target''s current version, its stage changed'
   is: ((tr model entityAt: cell) move_to invoke: (PBCall selector: #value: arguments: #('won'))) stage
   equals: 'won'.
 tr abort.
 c that: 'nothing of the gated writes was saved: every segment is byte-identical, none was added'
   is: segmentBytes value = before equals: true.

 "=== a plain write of a record of format 5 or 8 (phase 5, Task 5; it was refused until then, pre-flight F28) ==="
 tr := db newTransaction.
 tr setRootObject: 'parented' value: (PBObject withAll: { 'n' -> 1 } parents: { 'erp.Person' }).
 c that: 'a record with parents (format 5) is written' is: (refusal value: [tr commit]) equals: 'no error'.
 tr := db newTransaction.
 tr setRootObject: 'unknown' value: (PBObject withAll: { 'n' -> PBUnknown default }).
 c that: 'a record holding UNKNOWN in an attribute (format 8) is written' is: (refusal value: [tr commit]) equals: 'no error'.
 tr := db newTransaction.
 tr setRootObject: 'novalue' value: (PBObject withAll: { 'n' -> PBNoValue default }).
 c that: 'a record holding NO_VALUE in an attribute (format 8) is written' is: (refusal value: [tr commit]) equals: 'no error'.
 "UNKNOWN and NO_VALUE anywhere but the direct value of a record attribute: refused with rc6's texts, nothing
  written (rc6's texts from ../interop/_rc6_record_writers.sh texts)."
 before := segmentBytes value.
 refused := Dictionary new.
 { 'UNKNOWN' -> PBUnknown default. 'NO_VALUE' -> PBNoValue default } do: [:kind |
   { kind key , ' as a root' -> [:t | t setRootObject: 'x' value: kind value].
     kind key , ' as a cell' -> [:t | t newMutable: 'c' value: kind value].
     kind key , ' as a list element' -> [:t | t newList appendLast: kind value].
     kind key , ' in a record attribute''s list' -> [:t | t setRootObject: 'y' value: (PBObject withAll: { 'n' -> { kind value } })].
     kind key , ' in a record attribute''s map' -> [:t | t setRootObject: 'y' value: (PBObject withAll: { 'n' -> (PBFrozenDict withAssociations: { 'k' -> kind value }) })].
     "rc6 test_neither_value_is_accepted_nested's four containers, canonical([v]), canonical((1, v)),
      canonical({'k': v}) and canonical({v: 1}): refused by the canonical form, before any write."
     kind key , ' in a list' -> [:t | PBCodec canonical: { kind value }].
     kind key , ' in a tuple' -> [:t | PBCodec canonical: (PBTuple withAll: { 1. kind value })].
     kind key , ' as a map value' -> [:t | PBCodec canonical: (PBFrozenDict withAssociations: { 'k' -> kind value })].
     kind key , ' as a map key' -> [:t | PBCodec canonical: (PBFrozenDict withAssociations: { kind value -> 1 })] } do: [:case |
     | expected difference |
     tr := db newTransaction.
     expected := texts at: case key.
     difference := Rc6Refusal differenceDuring: [case value value: tr. tr commit]
       from: (Dictionary new at: 'class' put: expected first; at: 'text' put: expected last; yourself).
     c that: case key , ': refused with rc6''s text' is: difference equals: nil.
     refused at: case key put: difference isNil.
     tr abort]].
 "The rc6 test functions these refusals port (tests/unit/semantic_checklist.tsv)."
 c that: 'rc6 test_unknown_inside_a_container_is_refused'
   is: { refused at: 'UNKNOWN in a record attribute''s list'. refused at: 'UNKNOWN in a record attribute''s map' } equals: #(true true).
 c that: 'rc6 test_neither_value_is_accepted_nested'
   is: (#('UNKNOWN' 'NO_VALUE') collect: [:k |
     #(' in a list' ' in a tuple' ' as a map value' ' as a map key' ' in a record attribute''s list'
       ' in a record attribute''s map') allSatisfy: [:w | refused at: k , w]])
   equals: #(true true).
 c that: 'rc6 test_a_root_a_cell_and_a_collection_refuse_them'
   is: (#('UNKNOWN' 'NO_VALUE') collect: [:k | (#(' as a root' ' as a cell' ' as a list element') allSatisfy: [:w | refused at: k , w])])
   equals: #(true true).
 c that: 'nothing of the refused writes was saved: every segment is byte-identical, none was added'
   is: segmentBytes value = before equals: true.
 tr := db newTransaction.
 c that: 'the records of formats 5 and 8 read back in protoBaseST'
   is: { ((tr getRootObject: 'parented') _persistedParents) asArray. ((tr getRootObject: 'unknown') at: 'n') == PBUnknown default.
     ((tr getRootObject: 'novalue') at: 'n') == PBNoValue default. tr rootNames includes: 'x' }
   equals: { #('erp.Person'). true. true. false }.
 tr abort.

 "=== plain writes to the same database commit ==="
 tr := db newTransaction.
 tr setRootObject: 'plain' value: 2.
 tr newMutable: 'plain_cell' value: 'written by protoBaseST'.
 tr setRootObject: 'copied' value: (tr getMutable: cell).
 c that: 'plain writes to a database rc6 checks semantically commit' is: (refusal value: [tr commit]) equals: 'no error'.
 c that: 'the root stays version 8 (never lowered)' is: rootBytes value equals: 8.
 tr := db newTransaction.
 c that: 'they read back in protoBaseST' is: { tr getRootObject: 'plain'. tr getMutable: 'plain_cell'.
   (tr getRootObject: 'copied') pointer = (tr getMutable: cell) pointer } equals: #(2 'written by protoBaseST' true).
 tr abort]
  ensure: [space close].

"=== rc6 reads everything back ==="
readBack := OSProcess run: 'bash' arguments: { '../interop/_rc6_gate_space.sh'. 'read'. tree , '/space'. cell }.
c that: 'rc6 reads the space back' is: readBack exitCode equals: 0.
readBack exitCode = 0 ifFalse: [readBack errorOutput displayNl. c report displayNl. Smalltalk exit: 1].
read := json parse: (readBack output lines detect: [:l | l beginsWith: '{']).
c that: 'rc6 reads the root version 8' is: (read at: 'root_version') equals: 8.
c that: 'rc6 reads the plain root and the plain cell' is: { read at: 'plain'. read at: 'plain_cell' } equals: #('2' '''written by protoBaseST''').
c that: 'rc6 reads the copied root as the stored record, by pointer' is: (read at: 'copied_is_the_stored_record') equals: true.
c that: 'the opportunity still reads through rc6''s semantic session' is: { read at: 'stage'. read at: 'title' } equals: #('lead' 'ERP licences').
c that: 'rc6''s verifier accepts the space' is: (read at: 'verify') equals: 0.
c that: 'the space keeps rc6''s semantic data unchanged' is: (read at: 'copied') isNil equals: false.
c that: 'rc6 reads the record with parents, the registry name its parent'
  is: (read at: 'parented') equals: (Dictionary new at: 'n' put: '1'; at: 'parents' put: #('''erp.Person'''); yourself).
c that: 'rc6 reads UNKNOWN and NO_VALUE as themselves'
  is: { (read at: 'unknown') at: 'n'. (read at: 'novalue') at: 'n' } equals: #('UNKNOWN' 'NO_VALUE').
c report displayNl.
