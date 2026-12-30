"EXPECT: ok 19"
"Promotions, concept replacements and data extensions against concurrent writes (phase 5, Task 15; D77, D78, P5,
 R37, R82): rc6 tests/concurrency/test_semantic_promotion_concurrency.py, test_semantic_concept_audit_concurrency.py,
 test_semantic_data_modules_concurrency.py and test_semantic_value_types_concurrency.py. A promotion's audit reads
 every cell of the type and the cell names through its transaction, so a violating write committed first conflicts
 it (and its retry is refused); a write that read the catalog before the promotion holds __semanticCatalog as a ROOT
 precondition, so it conflicts (and its retry is refused by the now structural rule).
 Each case of tests/fixtures/migration_cases.json runs on both sides (tests/unit/_entitycases.st and
 tests/interop/py_rc6_entity_writes.py) and every step's outcome (an answer, or a refusal's class and text) is
 compared exactly with rc6's; a check names the rc6 test the cases transcribe (a parametrized test is one case per
 parameter, all in one check). The group and cluster modes of every group are migrations_modes_group_*.st and
 migrations_modes_cluster_*.st (_task15modes.st).
 The group task15_concurrency holds every deterministic interleaving of the four files (two transactions opened and
 committed in a stated order). Then the threaded tests protoBaseST runs alone (an end state that holds under any
 schedule)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

"An actor of a schedule test: the value of aBlock on its own thread, or the error it signalled (Task 15)."
Object subclass: #Competitor.
Competitor >> answer: aBlock
  ^ [aBlock value] on: Error do: [:e | e return: e].

| c scratch tree cases mine theirs caseOf check ann prepared dec ownOf cellsOf levelOf answers results order promoteNumber enforced numbers |
c := Check new.
"The cases cross rc6's answers: without the rc6 venv nothing is run, and the runner counts the last line 'SKIP: ...'
 as a skip (semantic_write_gate.st)."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 19 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/promotion-concurrency.XXXXXX' }) output trimSeparators.
cases := '../fixtures/migration_cases.json'.
caseOf := [:name | | a b |
  a := mine detect: [:each | each first = name] ifNone: [{ name. #() }].
  b := (theirs ifNil: [#()]) detect: [:each | each first = name] ifNone: [{ name. #('rc6 did not run it') }].
  EntityCases unorderedDifferences: { a } from: { b }].
"One check per rc6 test: every case that transcribes it (a parametrized test, a test over two databases) equal."
check := [:aLabel :aNames | c that: aLabel
  is: (aNames inject: #() into: [:all :name | all , (caseOf value: name) asArray]) equals: #()].

"=== interleavings (crossed; group task15_concurrency) ==="
mine := EntityCases run: cases group: 'task15_concurrency' in: tree.
theirs := EntityCases rc6: cases group: 'task15_concurrency'.
c that: 'rc6 ran the cases of the group task15_concurrency' is: (theirs notNil and: [theirs size = mine size]) equals: true.
check value: 'rc6 test_promotion_conflicts_with_a_concurrent_violating_write: every step answers or refuses as rc6''s does'
  value: #('promotion_conflicts_with_a_concurrent_violating_write').
check value: 'rc6 test_promotion_conflicts_with_a_concurrent_new_violating_entity: every step answers or refuses as rc6''s does'
  value: #('promotion_conflicts_with_a_concurrent_new_violating_entity').
check value: 'rc6 test_a_violating_write_that_read_the_catalog_before_the_promotion_conflicts: every step answers or refuses as rc6''s does'
  value: #('a_violating_write_that_read_the_catalog_before_the_promotion_conflicts').
check value: 'rc6 test_a_reclassification_into_the_type_committed_first_conflicts_the_promotion: every step answers or refuses as rc6''s does'
  value: #('a_reclassification_into_the_type_committed_first_conflicts_the_promotion').
check value: 'rc6 test_a_reclassification_into_the_type_committed_after_the_promotion_conflicts: every step answers or refuses as rc6''s does'
  value: #('a_reclassification_into_the_type_committed_after_the_promotion_conflicts').
check value: 'rc6 test_a_violating_write_committed_first_conflicts_the_replacement: every step answers or refuses as rc6''s does'
  value: #('a_violating_write_committed_first_conflicts_the_replacement').
check value: 'rc6 test_a_write_that_read_the_old_catalog_conflicts_after_the_replacement: every step answers or refuses as rc6''s does'
  value: #('a_write_that_read_the_old_catalog_conflicts_after_the_replacement').
check value: 'rc6 test_an_install_opened_before_a_disagreeing_acceptance_is_refused_at_commit: every step answers or refuses as rc6''s does'
  value: #('an_install_opened_before_a_disagreeing_acceptance_is_refused_at_commit').
check value: 'rc6 test_an_acceptance_checked_before_a_disagreeing_install_conflicts_and_its_retry_is_refused: every step answers or refuses as rc6''s does'
  value: #('an_acceptance_checked_before_a_disagreeing_install_conflicts_and_its_retry_is_refused').
check value: 'rc6 test_two_disagreeing_data_acceptances_conflict: every step answers or refuses as rc6''s does'
  value: #('two_disagreeing_data_acceptances_conflict').
check value: 'rc6 test_an_install_that_disagrees_with_an_accepted_data_extension_is_refused_at_the_call: every step answers or refuses as rc6''s does'
  value: #('an_install_that_disagrees_with_an_accepted_data_extension_is_refused_at_the_call').
check value: 'rc6 test_a_write_of_another_kind_committed_first_conflicts_the_promotion: every step answers or refuses as rc6''s does'
  value: #('a_write_of_another_kind_committed_first_conflicts_the_promotion').
check value: 'rc6 test_a_write_that_read_the_old_catalog_conflicts_after_the_promotion: every step answers or refuses as rc6''s does'
  value: #('a_write_that_read_the_old_catalog_conflicts_after_the_promotion').
check value: 'rc6 test_a_write_of_another_kind_committed_first_conflicts_the_install: every step answers or refuses as rc6''s does'
  value: #('a_write_of_another_kind_committed_first_conflicts_the_install').

"=== the schedules protoBaseST runs alone ==="
"rc6's threaded tests release their threads with a barrier, join them and check an end state that holds under any
 schedule (R82): here each thread is an actor started on one Future, over the world a case of the group task15_seeds
 writes (EntityCases prepared:case:in:), every write through run: retried up to 1000 times (the actors run in
 parallel, no interpreter lock serialises them as rc6's threads are, so ten conflicts on one cell in a row happen;
 the property checked is the end state, which no retry budget changes). Safety never depends on timing: the waits
 are bounds, never the order."
ann := PBAttribution agent: 'ann'.
prepared := [:aCase :aName | EntityCases prepared: cases case: aCase in: ((OSProcess run: 'mktemp'
  arguments: { '-d'. scratch , '/promotion-concurrency-' , aName , '.XXXXXX' }) output trimSeparators)].
dec := [:aString | Decimal fromString: aString].
ownOf := [:aDb :aName :aField | | t v | t := aDb newTransaction.
  v := (t getMutable: aName) _stateAt: aField ifAbsent: [nil]. t abort. v].
cellsOf := [:aDb :aPrefix | | t names | t := aDb newTransaction.
  names := t mutableNames asArray select: [:n | n beginsWith: aPrefix]. t abort. names].
levelOf := [:aDb :aType :aRule | | t found | t := aDb newTransaction.
  found := ((((t semanticSession catalog at: 'entities') at: aType) at: 'constraints') asArray)
    detect: [:k | (k at: 'name') = aRule].
  t abort. PBComposition effectiveLevel: found].
answers := [:aFutures | aFutures collect: [:f | f waitWithin: 240000]].
"test_semantic_promotion_concurrency.py::test_no_violation_survives_a_promotion_under_any_schedule (2 and 8 writers)"
results := #(2 8) collect: [:n | | runner d company start futures outcomes errors bad ok |
  runner := prepared value: 'a_rules_world_for_a_schedule' value: 'promotion-' , n printString.
  d := runner db.
  company := runner entity: 'company'.
  start := Future new.
  futures := { Competitor new asActor answer: [start waitWithin: 60000.
      [d run: [:t | t semanticSession promote: 'acme.catalog.Product.positive_price' reason: 'clean']
          retries: 1000 backoff: #(1 200) attributedTo: ann. 'promoted']
        on: PBValidationError do: [:e | e return: 'refused: ' , e messageText]] } ,
    ((1 to: n) collect: [:i | Competitor new asActor answer: [start waitWithin: 60000.
      [d run: [:t | t semanticSession create: 'acme.catalog.Product' with: { 'name' -> ('free ' , i printString).
          'list_price' -> (dec value: '0'). 'company' -> company }] retries: 1000 backoff: #(1 200). 'written']
        on: PBConstraintError do: [:e | e return: 'refused write']]]).
  start resolve: true.
  outcomes := answers value: futures.
  errors := outcomes reject: [:o | o isString].
  bad := (cellsOf value: d value: 'acme.catalog.Product#') reject: [:name | | p |
    p := ownOf value: d value: name value: 'list_price'. p isNumber and: [p > 0]].
  ok := (levelOf value: d value: 'acme.catalog.Product' value: 'positive_price') = 'structural'
    ifTrue: [(outcomes includes: 'promoted') and: [bad isEmpty]]
    ifFalse: [(outcomes anySatisfy: [:o | o isString and: [o beginsWith: 'refused: ']])
      and: [(outcomes includes: 'refused write') not]].
  runner close.
  { errors asArray. outcomes size = (n + 1). ok }].
c that: 'rc6 test_no_violation_survives_a_promotion_under_any_schedule: with 2 and 8 writers, no error, every thread answered, and a structural rule holds over every stored product (else the promotion was refused and no write was)'
  is: results equals: #(#(#() true true) #(#() true true)).

"test_semantic_concept_audit_concurrency.py::test_no_violation_survives_a_replacement_under_any_schedule (2 and 8
 writers): one actor replaces the concept vip (above 5000) of the structural no_vip by one above 2000 while writers
 each set a customer's limit to 3000 + i (conforming before, violating after)."
results := #(2 8) collect: [:n | | runner d vip names start futures outcomes errors threshold bad |
  runner := prepared value: 'a_structural_vip_for_a_schedule' value: 'replacement-' , n printString.
  d := runner db.
  vip := runner sid: 'vip'.
  names := { runner entity: 'ann'. runner entity: 'bob' }.
  start := Future new.
  futures := { Competitor new asActor answer: [start waitWithin: 60000.
      [d run: [:t | t semanticSession replace: vip with: #('>' #('attr' 'credit_limit') #('const' 2000))
          reason: 'new threshold'] retries: 1000 backoff: #(1 200) attributedTo: ann. 'replaced']
        on: PBValidationError do: [:e | e return: 'refused']] } ,
    ((0 to: n - 1) collect: [:i | Competitor new asActor answer: [start waitWithin: 60000.
      [d run: [:t | t semanticSession update: (names at: i \\ 2 + 1)
          with: { 'credit_limit' -> (dec value: (3000 + i) printString) }] retries: 1000 backoff: #(1 200). 'written']
        on: PBConstraintError do: [:e | e return: 'refused write']]]).
  start resolve: true.
  outcomes := answers value: futures.
  errors := outcomes reject: [:o | o isString].
  threshold := d run: [:t | | found | found := ((t semanticSession describe: 'acme.sales.Customer') at: 'attributes') asArray
    detect: [:a | (a at: 'name') = 'vip'].
    ((found at: 'expression') at: 'ast') asArray last asArray last].
  bad := (cellsOf value: d value: 'acme.sales.Customer#') select: [:name |
    (ownOf value: d value: name value: 'credit_limit') > threshold].
  runner close.
  { errors asArray. outcomes size = (n + 1). bad asArray }].
c that: 'rc6 test_no_violation_survives_a_replacement_under_any_schedule: with 2 and 8 writers, no error, every thread answered, and no stored customer violates the rule under the expression in force at the end'
  is: results equals: #(#(#() true #()) #(#() true #())).

"test_semantic_value_types_concurrency.py: over a database whose acme_sales an earlier writer installed (rc6 seeds
 it: an_old_catalog_for_a_schedule), a promotion of acme.sales.Order.number to an enforced value type races writers
 of orders numbered i (odd i) or 'n<i>'."
order := [:aRunner :aNumber | aRunner db run: [:t | t semanticSession create: 'acme.sales.Order'
  with: { 'number' -> aNumber. 'company' -> (aRunner entity: 'company'). 'customer' -> (aRunner entity: 'customer') }]
  retries: 1000 backoff: #(1 200)].
promoteNumber := [:aDb | aDb run: [:t | t semanticSession promote: 'acme.sales.Order.number'
    reason: 'an order number is an int' to: (PBItemMap new at: 'value_type_enforced' put: true; yourself)]
  retries: 1000 backoff: #(1 200) attributedTo: ann].
enforced := [:aDb | aDb run: [:t | (((t semanticSession describe: 'acme.sales.Order') at: 'attributes') asArray
  detect: [:a | (a at: 'name') = 'number']) at: 'value_type_enforced' ifAbsent: [nil]]].
numbers := [:aDb | (cellsOf value: aDb value: 'acme.sales.Order#') collect: [:name | ownOf value: aDb value: name value: 'number']].
results := #(2 8) collect: [:n | | runner d start futures outcomes errors promoted stored ok |
  runner := prepared value: 'an_old_catalog_for_a_schedule' value: 'value-types-' , n printString.
  d := runner db.
  start := Future new.
  futures := ((0 to: n - 1) collect: [:i | Competitor new asActor answer: [start waitWithin: 60000.
      [order value: runner value: (i odd ifTrue: [i] ifFalse: ['n' , i printString]). 'written']
        on: PBConstraintError, PBConflictError do: [:e | e return: 'refused write']]]) ,
    { Competitor new asActor answer: [start waitWithin: 60000.
      [promoteNumber value: d. 'promoted'] on: PBValidationError do: [:e | e return: 'refused']] }.
  start resolve: true.
  outcomes := answers value: futures.
  errors := outcomes reject: [:o | o isString].
  promoted := outcomes includes: 'promoted'.
  stored := numbers value: d.
  ok := promoted
    ifTrue: [(enforced value: d) = true and: [stored allSatisfy: [:x | x isInteger]]]
    ifFalse: [(enforced value: d) == false and: [stored anySatisfy: [:x | x isInteger not]]].
  runner close.
  { errors asArray. ok }].
c that: 'rc6 test_no_value_of_another_kind_survives_a_promotion_under_any_schedule: with 2 and 8 writers, no error, and when the promotion commits every stored number is an int (else a value of another kind was stored)'
  is: results equals: #(#(#() true) #(#() true)).
"test_semantic_value_types_concurrency.py::test_a_promotion_that_wins_the_race_refuses_every_later_value_of_another_kind"
results := [| runner d start futures outcomes answer |
  runner := prepared value: 'an_old_catalog_for_a_schedule' value: 'value-types-won'.
  d := runner db.
  order value: runner value: 1.
  promoteNumber value: d.
  start := Future new.
  futures := (0 to: 3) collect: [:i | Competitor new asActor answer: [start waitWithin: 60000.
    [order value: runner value: 'n' , i printString. 'stored'] on: PBConstraintError do: [:e | e return: 'refused']]].
  start resolve: true.
  outcomes := answers value: futures.
  [answer := { outcomes asArray. (numbers value: d) asArray }] ensure: [runner close].
  answer] value.
c that: 'rc6 test_a_promotion_that_wins_the_race_refuses_every_later_value_of_another_kind: four racing writes of a text are all refused and the stored numbers stay [1]'
  is: results equals: #(#('refused' 'refused' 'refused' 'refused') #(1)).
c report displayNl.
