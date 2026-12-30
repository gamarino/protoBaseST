"EXPECT: ok 32"
"Intents run, and the enforced invariants of the operations they make (phase 5, Task 11; proto_db v2.0.0rc6
 semantic/entities.py Operations.invoke :2113, _check_requires :2136, SessionContext :769, _check_operation :2170;
 semantic/classes.py _invoke :454, IntentContext :368; semantic/session.py invoke :745, _writing :175;
 semantic/constraints.py check_constraints :113, _violation :883, _render :928, requires_error :621).

 The crossed half runs as entity-write cases (tests/fixtures/entity_write_cases.json, group 'task11'), each over rc6's
 own demo module acme_sales (rc6 docs/kit/semantic/acme_sales.py; src/protobase/modules/acme_sales.st here): one
 interpreter on each side (_entitycases.st, tests/interop/py_rc6_entity_writes.py) runs the same steps, and the
 outcome of every step is compared exactly: the answer, or the refusal's rc6 class and text, with a
 ProtoConstraintError's constraint, meaning, entity, value names and value forms. The cases port the rows of
 test_semantic_constraints.py (the credit invariant of a later order, the cancelled orders, the missing operand, the
 direct mode), of test_semantic_intents.py (confirm and its requires) and of test_semantic_classes.py (the
 refusals of a call, an intent run with its context, a subtype's intent through inherited: over acme_express, whose
 new record is refused naming the undeclared field as rc6's is), each with rc6's own steps; add_line runs on both sides, through the session (invoke) and through a version (a keyword message).

 The half that needs code rc6's tests give as Python modules runs here with test-local extension classes (declared
 statically): an intent whose body writes through the session is refused naming the context; a nested intent runs as
 part of the running one, its writes undone with it; a Warning signalled inside an intent, with its handler outside,
 reads but never writes (decision P5-32); an intent never runs with the space root held (P-C)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.
Import from: 'decimal'.
Import from: 'protobase/modules/acme_sales'.

"=== test-local modules: acme_intents (depends on acme_sales) ===
 IntentsRunOrder extends acme.sales.Order with intents that exercise the rules of a running intent."
PBExtension subclass: #IntentsRunOrder.
IntentsRunOrder class >> typeName ^ 'acme.sales.Order'.
IntentsRunOrder class >> descriptors
  ^ { PBIntent named: 'session_write'
        with: { 'meaning' -> 'Writes through the session, which a running intent may not' }
        do: [:this | this session update: this target with: { 'date' -> nil }].
      PBIntent named: 'two_lines'
        with: { 'meaning' -> 'Adds two lines through add_line, nested'.
                'parameters' -> { 'product' -> 'acme.catalog.Product'. 'price' -> 'decimal' } }
        do: [:this :product :keywords | | version |
          version := this get: this.
          version add_line: product quantity: (Decimal fromString: '1') price: (keywords at: 'price').
          version add_line: product quantity: (Decimal fromString: '1') price: (keywords at: 'price').
          nil].
      PBIntent named: 'follow_up'
        with: { 'meaning' -> 'Creates another order of the same company and customer (rc6 acme_audit follow_up)'.
                'parameters' -> { 'number' -> 'int' } }
        do: [:this :number | | v |
          v := this version.
          this create: 'acme.sales.Order' with: { 'number' -> number. 'date' -> v date. 'company' -> v company.
            'customer' -> v customer }].
      PBIntent named: 'install_inside'
        with: { 'meaning' -> 'Installs a module from inside the intent, which obligation (b) refuses' }
        do: [:this | this session transaction installModule: 'acme_sales'. nil].
      PBIntent named: 'catalog_inside'
        with: { 'meaning' -> 'Sets a catalog object from inside the intent, which obligation (b) refuses' }
        do: [:this | this session transaction setCatalogObject: 'x' to: nil. nil].
      PBIntent named: 'warn'
        with: { 'meaning' -> 'Signals a warning, then writes' }
        do: [:this | Warning signal: 'a warning'. this update: this with: { 'number' -> 99 }. nil].
      PBIntent named: 'add_line'
        with: { 'meaning' -> 'Add a product; the run is audited'.
                'parameters' -> { 'product' -> 'acme.catalog.Product'. 'quantity' -> 'decimal'. 'price' -> 'decimal' } }
        do: [:this :product :keywords |
          IntentsRunModule runs swap: [:old | old + 1].
          this inherited: (PBCall selector: #value:quantity:price: arguments: { product. keywords at: 'quantity'. keywords at: 'price' })] }.
PBModule subclass: #IntentsRunModule instanceVariableNames: '' classVariableNames: 'Runs'.
IntentsRunModule class >> moduleName ^ 'acme_intents'.
IntentsRunModule class >> depends ^ #('acme_sales').
IntentsRunModule class >> extensions ^ { IntentsRunOrder }.
"A test-local counter of the runs of the redefined add_line (rc6 acme_audit RUNS)."
IntentsRunModule class >> runs
  Runs isNil ifTrue: [Runs := Atom on: 0].
  ^ Runs.

| c scratch tree cases mine theirs caseOf space db world dec refusal firstAnd s tr order before calls |
c := Check new.
dec := [:t | Decimal fromString: t].
refusal := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }]].
firstAnd := [:r :aText | r isString ifTrue: [{ r. false }] ifFalse: [{ r first. (r last includesSubstring: aText) }]].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/intents-run.XXXXXX' }) output trimSeparators.
cases := '../fixtures/entity_write_cases.json'.

"=== the gate: Task 11 enables #invoke ==="
c that: 'the gate enables invoke (Task 11)'
  is: ((PBSemanticWriteGate rowOf: #invoke in: PBSemanticWriteGate table) at: 2) equals: #enabled.

"=== the crossed cases (group task11) ==="
mine := EntityCases run: cases group: 'task11' in: tree.
theirs := EntityCases rc6: cases group: 'task11'.
c that: 'rc6 ran the cases of the group task11' is: (theirs notNil and: [theirs size = mine size]) equals: true.
caseOf := [:name | | a b |
  a := mine detect: [:x | x first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:x | x first = name] ifNone: [{ name. #('<missing>') }].
  EntityCases differences: { a } from: { b }].
c that: 'rc6 test_the_later_order_over_the_limit_fails_with_the_rule: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'credit_later_order_over_the_limit') equals: #().
c that: 'rc6 test_cancelled_orders_leave_the_aggregate: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'credit_cancelled_orders_leave_the_aggregate') equals: #().
c that: 'rc6 test_missing_credit_limit_names_the_operand: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'credit_missing_limit_names_the_operand') equals: #().
c that: 'rc6 test_direct_mode_checks_at_the_operation: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'credit_direct_mode_checks_at_the_operation') equals: #().
c that: 'rc6 test_confirm_returning_with_updates_the_target: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'intent_confirm_requires') equals: #().
c that: 'rc6 test_invoke_refuses_an_unknown_intent_and_bad_arguments: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'intent_refusals') equals: #().
c that: 'rc6 test_invoke_runs_the_intent_with_its_context: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'invoke_runs_the_intent_with_its_context') equals: #().
c that: 'rc6 test_subclass_intent_super_reaches_the_supertype_implementation: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'subclass_intent_super_reaches_the_supertype') equals: #().
c that: 'rc6 test_two_orders_for_one_customer_conflict_on_the_cell_and_run_retries: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'two_orders_for_one_customer_conflict_on_the_cell') equals: #().
c that: 'rc6 test_reading_a_changed_cell_conflicts: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'reading_a_changed_cell_conflicts') equals: #().
c that: 'rc6 test_navigating_a_many_end_conflicts_when_the_collection_changed: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'navigating_a_many_end_conflicts_when_the_collection_changed') equals: #().
c that: 'rc6 test_a_concurrent_unlink_conflicts_and_the_retry_decides_on_the_new_state: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'concurrent_unlink_conflicts_and_the_retry_decides_on_the_new_state') equals: #().
c that: 'rc6 test_a_catalog_root_change_during_a_transaction_conflicts: every step answers or refuses as rc6''s does'
  is: (caseOf value: 'catalog_root_change_during_a_transaction_conflicts') equals: #().
c that: 'the method-answer vector move_to when it runs (erp_model, rc6 examples/tutorial/erp_model.py): every step answers or refuses as rc6''s does'
  is: (caseOf value: 'move_to_runs') equals: #().

"=== the rules of a running intent (test-local module acme_intents) ==="
space := PBObjectSpace storage: (PBFileStorage path: tree , '/rules').
[db := space newDatabase: 'db'.
 db run: [:t | t installModule: 'acme_intents'].
 world := db run: [:t | | ss company bob product o |
   ss := t semanticSession.
   company := ss create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
   bob := ss create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> (dec value: '100'). 'company' -> company }.
   product := ss create: 'acme.catalog.Product' with: { 'name' -> 'widget'. 'list_price' -> (dec value: '10'). 'company' -> company }.
   o := ss create: 'acme.sales.Order' with: { 'number' -> 1. 'company' -> company. 'customer' -> bob }.
   { company entity. bob entity. product entity. o entity }].
 order := world at: 4.
 tr := db newTransaction.
 s := tr semanticSession.
 before := tr mutableNames size.
 "rc6 test_session_writes_inside_an_intent_go_through_the_context"
 c that: 'rc6 test_session_writes_inside_an_intent_go_through_the_context: a session write inside an intent is PBUserError naming the context'
   is: (firstAnd value: (refusal value: [s invoke: 'session_write' on: order with: (PBCall selector: #value arguments: #())]) value: 'intent_context()')
   equals: #(#PBUserError true).
 c that: 'the session writes again once the intent has ended (the running context is unbound)'
   is: (refusal value: [s update: order with: { 'number' -> 1 }]) equals: 'no error'.
 "rc6 IntentInvoker under _RUNNING / session.invoke while an intent runs: a nested intent is part of the running one"
 IntentsRunModule runs swap: [:old | 0].
 c that: 'a nested intent runs as part of the running one: two_lines adds two lines through add_line'
   is: ((s invoke: 'two_lines' on: order with: (PBCall selector: #value:price: arguments: { world at: 3. dec value: '30' })) isNil
     and: [((PBEntityReader on: s) versionAt: order name) total = (dec value: '60')])
   equals: true.
 c that: 'rc6 test_add_line_super_chain_runs_once_per_module: the redefined add_line ran once per nested call, the earlier one through inherited:'
   is: IntentsRunModule runs value equals: 2.
 c that: 'a nested intent''s invariant violation undoes the whole running intent: two lines of 30 more exceed the credit limit by 20'
   is: (refusal value: [s invoke: 'two_lines' on: order with: (PBCall selector: #value:price: arguments: { world at: 3. dec value: '30' })])
   equals: #(#PBConstraintError 'The order exceeds the credit limit of Bob by 20').
 c that: 'the refused intent left the transaction as it was before it: the order''s total and the customer''s committed'
   is: { ((PBEntityReader on: s) versionAt: order name) total. ((PBEntityReader on: s) versionAt: (world at: 2) name) committed }
   equals: { dec value: '60'. dec value: '60' }.
 "decision P5-32: a Warning signalled inside an intent, handled outside it on the thread of the run: that runs it,
  reads but never writes (the run token rule)"
 db run: [:t | | ts read written refused |
   ts := t semanticSession.
   read := [ts invoke: 'warn' on: order with: (PBCall selector: #value arguments: #())]
     on: Warning do: [:w | w resume: ((PBEntityReader on: ts) versionAt: order name) number].
   written := ((PBEntityReader on: ts) versionAt: order name) number.
   refused := firstAnd value: (refusal value: [[ts invoke: 'warn' on: order with: (PBCall selector: #value arguments: #())]
       on: Warning do: [:w | ts update: order with: { 'number' -> 5 }. w resume: nil]]) value: 'handler'.
   c that: 'a Warning''s handler outside the intent reads the transaction (its own run, the operation waiting)'
     is: read isNil equals: true.
   c that: 'the intent wrote after its handler resumed it'
     is: written equals: 99.
   c that: 'a Warning''s handler outside the intent may not write: refused naming the handler rule (P5-32)'
     is: refused equals: #(#PBUserError true)].
 "rc6 test_an_intent_creates_inside_a_transaction and test_intent_context_outside_an_intent_raises"
 c that: 'rc6 test_an_intent_creates_inside_a_transaction: follow_up creates an order of the same customer through its context'
   is: ([:follow | { follow number. follow customer entity = (world at: 2). PBIntentContext running isNil }]
     value: (s invoke: 'follow_up' on: order with: (PBCall selector: #value: arguments: #(2))))
   equals: #(2 true true).
 c that: 'rc6 test_intent_context_outside_an_intent_raises: no context outside an intent, none made outside the session'
   is: { PBIntentContext running isNil. (refusal value: [PBIntentContext new]) first }
   equals: #(true #PBUserError).
 "obligation (d): no user code under the space root"
 c that: 'an intent invoked with the space root held is refused before anything runs (P-C)'
   is: (firstAnd value: (refusal value: [PBRootHeld during: [s invoke: 'confirm' on: order with: (PBCall selector: #value arguments: #())]])
     value: 'space root held')
   equals: #(#PBUnexpectedError true).
 c that: 'obligation (b): installModule: and setCatalogObject:to: inside an intent''s operation are refused'
   is: { (refusal value: [tr _semanticOperation: [tr installModule: 'acme_sales']]) first.
     (refusal value: [tr _semanticOperation: [tr setCatalogObject: 'x' to: nil]]) first }
   equals: #(#PBUserError #PBUserError).
 c that: 'obligation (b) through an intent (ledger line 167): an intent''s installModule: and setCatalogObject:to: are refused, with the operation''s text, and the transaction is as it was'
   is: ([:n | { (refusal value: [s invoke: 'install_inside' on: order with: (PBCall selector: #value arguments: #())]).
       (refusal value: [s invoke: 'catalog_inside' on: order with: (PBCall selector: #value arguments: #())]).
       tr mutableNames size = n }] value: tr mutableNames size)
   equals: { (refusal value: [tr _semanticOperation: [tr installModule: 'acme_sales']]).
     (refusal value: [tr _semanticOperation: [tr setCatalogObject: 'x' to: nil]]). true }.
 c that: 'the version a confirm answers is the target''s current one, its state confirmed'
   is: (s invoke: 'confirm' on: order with: (PBCall selector: #value arguments: #())) state equals: 'confirmed'.
 tr abort.
 "rc6 test_requires_is_decided_when_the_intent_is_called: in Database run: a requires refusal is raised once, never retried"
 db run: [:t | t semanticSession invoke: 'confirm' on: order with: (PBCall selector: #value arguments: #())].
 calls := 0.
 c that: 'rc6 test_requires_is_decided_when_the_intent_is_called: run: raises the requires error once, never retried'
   is: { (refusal value: [db run: [:t | calls := calls + 1.
       t semanticSession invoke: 'confirm' on: order with: (PBCall selector: #value arguments: #())]]) first. calls }
   equals: #(#PBConstraintError 1)]
  ensure: [space close].
c report displayNl.
