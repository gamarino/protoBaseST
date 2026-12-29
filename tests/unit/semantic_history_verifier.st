"EXPECT: ok 40"
"The history verifier and the harness of the semantic concurrency experiment (phase 5, Task 18): the port of
 proto_db v2.0.0rc6 tests/unit/test_semantic_history_verifier.py, its 22 rows, each with rc6's own assertions, over
 the port of benchmarks/semantic/history_verifier.py and credit_experiment.py (tests/unit/_semantic_serial_model.st).

 Catches, as rc6's does: a verifier that misses an over-limit state or a maintained aggregate that differs from the
 lines (both planted with raw writes, which no constraint checks), or that reports a clean history as failing (a
 cancelled order must stop weighing); a verifier that trusts the customer's orders or the order's lines collection;
 a reconciliation that accepts counts that do not add up (an order with no outcome, an error outcome, a committed
 order missing from the database, a retry count that does not match the attempts, a constraint refusal the final
 state cannot explain, a customer above its limit, a commit that published no version or two); a command line whose
 JSON lacks the fields the published section reads, or that reports a run as verified when a check failed. No time
 decides anything: the command-line runs only check that the counts reconcile, whatever the interleaving of their
 two actors, and the timing checks are consistency checks (no negative time, no part above its whole, an occupancy of
 at most 1), never a duration.

 rc6's fixture spaces are memory spaces; here each is a new file space under the run's work directory (the outcomes
 never name the storage). The crossed half (rc6's own verifier and reconciliation over the spaces and outcomes this
 port writes) is tests/interop/semantic_history_crossed.sh."
Import from: 'protobase'.
Import from: 'decimal'.
Import from: '_check'.
Import from: '_semantic_serial_model'.
Import from: 'protobase/modules/acme_sales'.

"rc6 monkeypatch.setattr(experiment, 'reconcile', lambda *a, **k: ['planted problem'])."
CreditExperiment subclass: #PlantedReconcileExperiment.
PlantedReconcileExperiment >> reconcile: aPlan limits: aLimits outcomes: anOutcomes final: aFinal retries: aCount
  ^ #('planted problem').

"rc6's planted verify_history: the real report with one more violation."
CreditExperiment subclass: #PlantedVerifierExperiment.
PlantedVerifierExperiment >> verifyHistory: aDatabase
  | report |
  report := super verifyHistory: aDatabase.
  report addViolation: { 1. 'acme.sales.Customer#planted'. Decimal fromString: '2'. Decimal fromString: '1' }.
  ^ report.

| c dec scratch tree fresh guard world raw space db over report wrong wrongTotal company customer product first second
  tr reader plan consistent problems again demand any out status result printed fields
  paths summary cell good bad dropped answer stream |
c := Check new.
dec := [:t | Decimal fromString: t].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/semantic-history-verifier.XXXXXX' }) output trimSeparators.
"Every row runs guarded: an error is the row's failure, with its text, never a crash of the file."
guard := [:aBlock | [aBlock value] on: Error do: [:e | e return: { #error. e class name. e messageText }]].
any := [:aCollection :aBlock | (aCollection isKindOf: SequenceableCollection) and: [aCollection anySatisfy: aBlock]].
"rc6's db fixture: a new space (a file space here) with the database 'acme' and acme_sales installed."
fresh := [:aName | | sp |
  sp := PBObjectSpace storage: (PBFileStorage path: (tree , '/' , aName) asFileReference ensureCreateDirectory pathString).
  (sp newDatabase: 'acme') run: [:t | t installModule: 'acme_sales'].
  sp].
"rc6 _world: a company, one customer (limit aLimit), one product and one order of 50 (one line, 5 x 10)."
world := [:aDatabase :aLimit | aDatabase run: [:t | | ss co cu pr or |
  ss := t semanticSession.
  co := ss create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
  cu := ss create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> (dec value: aLimit). 'company' -> co }.
  pr := ss create: 'acme.catalog.Product' with: { 'name' -> 'widget'. 'list_price' -> (dec value: '10'). 'company' -> co }.
  or := ss create: 'acme.sales.Order' with: { 'number' -> 1. 'company' -> co. 'customer' -> cu }.
  or add_line: pr quantity: (dec value: '5') price: (dec value: '10').
  { co entity. cu entity. pr entity. or entity }]].
"rc6 _raw: aChanges written into the record of aCell with a raw setMutable: (no semantic check runs); the version
 it committed."
raw := [:aDatabase :aCell :aChanges | CreditHistoryVerifier raw: aDatabase cell: aCell changes: aChanges].

"=== the verifier ==="
"rc6 test_verifier_finds_a_planted_violation"
space := fresh value: 'planted-violation'.
[db := space openDatabase: 'acme'.
 report := guard value: [| w1 |
   w1 := world value: db value: '100'.
   customer := w1 at: 2.
   over := raw value: db value: customer value: { 'credit_limit' -> (dec value: '10') }.
   raw value: db value: customer value: { 'credit_limit' -> (dec value: '100') }.
   CreditHistoryVerifier verify: db].
 c that: 'test_verifier_finds_a_planted_violation: the verifier answers a report'
   is: (report isKindOf: CreditVerifierReport) equals: true.
 c that: 'test_verifier_finds_a_planted_violation: one violation, at the version the raw write made: 50 committed against a limit of 10'
   is: ((report isKindOf: CreditVerifierReport) ifTrue: [report violations asArray] ifFalse: [report])
   equals: { { over. customer name. dec value: '50'. dec value: '10' } }.
 c that: 'test_verifier_finds_a_planted_violation: no aggregate mismatch'
   is: ((report isKindOf: CreditVerifierReport) ifTrue: [report aggregateMismatches asArray] ifFalse: [report]) equals: #().
 c that: 'test_verifier_finds_a_planted_violation: every version of the history is walked'
   is: ((report isKindOf: CreditVerifierReport) ifTrue: [report versions] ifFalse: [report]) equals: db history size.
 c that: 'test_verifier_finds_a_planted_violation: the report is not ok'
   is: ((report isKindOf: CreditVerifierReport) ifTrue: [report ok] ifFalse: [report]) equals: false]
  ensure: [space close].

"rc6 test_verifier_finds_an_aggregate_mismatch"
space := fresh value: 'aggregate-mismatch'.
[db := space openDatabase: 'acme'.
 report := guard value: [| w1 |
   w1 := world value: db value: '100'.
   customer := w1 at: 2.
   wrong := raw value: db value: customer value: { 'committed' -> (dec value: '999') }.
   wrongTotal := raw value: db value: (w1 at: 4) value: { 'total' -> (dec value: '7') }.
   first := w1 at: 4.
   CreditHistoryVerifier verify: db].
 c that: 'test_verifier_finds_an_aggregate_mismatch: no violation (the limit is compared with the recomputation, never the stored value)'
   is: ((report isKindOf: CreditVerifierReport) ifTrue: [report violations asArray] ifFalse: [report]) equals: #().
 c that: 'test_verifier_finds_an_aggregate_mismatch: the customer''s committed of 999 is reported against the recomputed 50'
   is: ((report isKindOf: CreditVerifierReport) and: [report aggregateMismatches includes:
     { wrong. customer name. 'committed'. dec value: '50'. dec value: '999' }]) equals: true.
 c that: 'test_verifier_finds_an_aggregate_mismatch: the order''s total of 7 is reported against the recomputed 50'
   is: ((report isKindOf: CreditVerifierReport) and: [report aggregateMismatches includes:
     { wrongTotal. first name. 'total'. dec value: '50'. dec value: '7' }]) equals: true.
 c that: 'test_verifier_finds_an_aggregate_mismatch: the report is not ok'
   is: ((report isKindOf: CreditVerifierReport) ifTrue: [report ok] ifFalse: [report]) equals: false]
  ensure: [space close].

"rc6 test_verifier_passes_a_clean_history"
space := fresh value: 'clean-history'.
[db := space openDatabase: 'acme'.
 report := guard value: [| w1 |
   w1 := world value: db value: '100'.
   company := w1 at: 1. customer := w1 at: 2. product := w1 at: 3. first := w1 at: 4.
   second := db run: [:t | | ss o |
     ss := t semanticSession.
     o := ss create: 'acme.sales.Order' with: { 'number' -> 2. 'company' -> company. 'customer' -> customer }.
     o add_line: product quantity: (dec value: '3') price: (dec value: '10').
     o entity].
   db run: [:t | t semanticSession update: first with: { 'state' -> 'cancelled' }].
   CreditHistoryVerifier verify: db].
 c that: 'test_verifier_passes_a_clean_history: no violation and no mismatch, the report ok'
   is: ((report isKindOf: CreditVerifierReport) ifTrue: [{ report violations asArray. report aggregateMismatches asArray. report ok }]
     ifFalse: [report])
   equals: { #(). #(). true }.
 c that: 'test_verifier_passes_a_clean_history: every version of the history is walked'
   is: ((report isKindOf: CreditVerifierReport) ifTrue: [report versions] ifFalse: [report]) equals: db history size.
 tr := db newTransaction.
 [reader := PBEntityReader on: tr semanticSession.
  c that: 'test_verifier_passes_a_clean_history: only the open order weighs: the customer''s committed is 30, the second order''s total 30'
    is: (guard value: [{ (reader versionAt: customer name) committed. (reader versionAt: second name) total }])
    equals: { dec value: '30'. dec value: '30' }]
   ensure: [tr abort]]
  ensure: [space close].

"rc6 test_the_verifier_does_not_trust_the_customers_order_collection"
space := fresh value: 'orders-dropped'.
[db := space openDatabase: 'acme'.
 report := guard value: [| w1 |
   w1 := world value: db value: '100'.
   customer := w1 at: 2.
   dropped := raw value: db value: customer value: { 'orders' -> [:t | t newSet]. 'committed' -> (dec value: '0') }.
   CreditHistoryVerifier verify: db].
 c that: 'test_the_verifier_does_not_trust_the_customers_order_collection: an order dropped from the customer''s orders still weighs 50'
   is: ((report isKindOf: CreditVerifierReport) and: [report aggregateMismatches includes:
     { dropped. customer name. 'committed'. dec value: '50'. dec value: '0' }]) equals: true]
  ensure: [space close].

"rc6 fix round 1: test_the_verifier_does_not_trust_the_orders_line_collection"
space := fresh value: 'lines-dropped'.
[db := space openDatabase: 'acme'.
 report := guard value: [| w1 |
   w1 := world value: db value: '100'.
   first := w1 at: 4.
   dropped := raw value: db value: first value: { 'lines' -> [:t | t newList] }.
   CreditHistoryVerifier verify: db].
 c that: 'test_the_verifier_does_not_trust_the_orders_line_collection: the line dropped from the order''s lines is reported (1 held by the products, 0 listed)'
   is: ((report isKindOf: CreditVerifierReport) and: [report aggregateMismatches includes:
     { dropped. first name. 'lines'. 1. 0 }]) equals: true.
 c that: 'test_the_verifier_does_not_trust_the_orders_line_collection: no committed and no total mismatch (still 50, from the products), no violation'
   is: ((report isKindOf: CreditVerifierReport) ifTrue: [{
       (report aggregateMismatches anySatisfy: [:m | (m at: 3) = 'committed']).
       (report aggregateMismatches anySatisfy: [:m | (m at: 3) = 'total']).
       report violations asArray }] ifFalse: [report])
   equals: { false. false. #() }]
  ensure: [space close].

"=== the reconciliation ==="
"rc6 _plan and _consistent: customer 0 (limit 50) takes order 1 and refuses order 2 by its rule; customer 1 takes
 order 3 after one conflict; retries allowed: 2."
consistent := [| lines p |
  lines := { { 0. dec value: '1'. dec value: '30' } }.
  p := { CreditPlannedOrder number: 1 customer: 0 lines: lines. CreditPlannedOrder number: 2 customer: 0 lines: lines.
    CreditPlannedOrder number: 3 customer: 1 lines: { { 1. dec value: '2'. dec value: '10' } } }.
  { p.
    Dictionary new at: 0 put: (dec value: '50'); at: 1 put: (dec value: '50'); yourself.
    Dictionary new
      at: 1 put: (CreditOutcome status: 'committed' attempts: 1 conflicts: 0);
      at: 2 put: (CreditOutcome status: 'constraint' attempts: 1 conflicts: 0);
      at: 3 put: (CreditOutcome status: 'committed' attempts: 2 conflicts: 1); yourself.
    CreditFinalState orders: (Dictionary new at: 1 put: { 0. dec value: '30' }; at: 3 put: { 1. dec value: '20' }; yourself)
      committed: (Dictionary new at: 0 put: (dec value: '30'); at: 1 put: (dec value: '20'); yourself) versionsAdded: 2 }].
problems := [:aSet | guard value: [CreditExperiment new reconcile: (aSet at: 1) limits: (aSet at: 2) outcomes: (aSet at: 3)
  final: (aSet at: 4) retries: 2]].
"rc6 test_reconcile_accepts_counts_that_add_up"
c that: 'test_reconcile_accepts_counts_that_add_up: no problem'
  is: (guard value: [(problems value: consistent value) asArray]) equals: #().
"rc6 test_reconcile_flags_an_order_without_an_outcome"
c that: 'test_reconcile_flags_an_order_without_an_outcome: a problem names the order with no outcome'
  is: (guard value: [[:set | (set at: 3) removeKey: 2. any value: (problems value: set) value: [:p | p includesSubstring: 'no outcome']] value: consistent value])
  equals: true.
"rc6 test_reconcile_flags_an_error_outcome"
c that: 'test_reconcile_flags_an_error_outcome: a problem names the error'
  is: (guard value: [[:set | (set at: 3) at: 2 put: (CreditOutcome status: 'error' attempts: 1 conflicts: 0 error: 'RuntimeError(''boom'')').
    any value: (problems value: set) value: [:p | p includesSubstring: 'boom']] value: consistent value])
  equals: true.
"rc6 test_reconcile_flags_a_committed_order_missing_from_the_database"
c that: 'test_reconcile_flags_a_committed_order_missing_from_the_database: a problem names the committed orders missing'
  is: (guard value: [[:set | (set at: 4) orders removeKey: 3. (set at: 4) committed at: 1 put: (dec value: '0').
    any value: (problems value: set) value: [:p | p includesSubstring: 'committed orders']] value: consistent value])
  equals: true.
"rc6 test_reconcile_flags_a_wrong_total_and_a_wrong_aggregate"
c that: 'test_reconcile_flags_a_wrong_total_and_a_wrong_aggregate: one problem names order 3 and its total, one customer 0 and its aggregate'
  is: (guard value: [[:set | | found |
    (set at: 4) orders at: 3 put: { 1. dec value: '21' }.
    (set at: 4) committed at: 0 put: (dec value: '31').
    found := problems value: set.
    { any value: found value: [:p | (p includesSubstring: 'order 3') and: [p includesSubstring: 'total']].
      any value: found value: [:p | (p includesSubstring: 'customer 0') and: [p includesSubstring: 'aggregate']] }] value: consistent value])
  equals: #(true true).
"rc6 test_reconcile_flags_retry_counts_that_do_not_match_the_attempts"
c that: 'test_reconcile_flags_retry_counts_that_do_not_match_the_attempts: order 3 committed after 3 attempts and 1 conflict, and order 2 rejected by conflict after 2 attempts when retries=2 allows 3'
  is: (guard value: [{ [:set | (set at: 3) at: 3 put: (CreditOutcome status: 'committed' attempts: 3 conflicts: 1).
      any value: (problems value: set) value: [:p | (p includesSubstring: 'order 3') and: [p includesSubstring: 'attempts']]] value: consistent value.
    [:set | (set at: 3) at: 2 put: (CreditOutcome status: 'conflict' attempts: 2 conflicts: 2).
      (set at: 4) committed at: 0 put: (dec value: '30').
      any value: (problems value: set) value: [:p | (p includesSubstring: 'order 2') and: [p includesSubstring: 'attempts']]] value: consistent value }])
  equals: #(true true).
"rc6 test_reconcile_flags_a_constraint_refusal_the_final_state_cannot_explain"
c that: 'test_reconcile_flags_a_constraint_refusal_the_final_state_cannot_explain: 30 committed + 30 refused fit within 100, so the refusal of order 2 is flagged'
  is: (guard value: [[:set | (set at: 2) at: 0 put: (dec value: '100').
    any value: (problems value: set) value: [:p | (p includesSubstring: 'order 2') and: [p includesSubstring: 'refused']]] value: consistent value])
  equals: true.
"rc6 test_reconcile_flags_a_customer_above_its_limit_and_a_missing_version"
c that: 'test_reconcile_flags_a_customer_above_its_limit_and_a_missing_version: customer 1 above its limit, and the versions'
  is: (guard value: [[:set | | found |
    (set at: 2) at: 1 put: (dec value: '10').
    (set at: 4) versionsAdded: 3.
    found := problems value: set.
    { any value: found value: [:p | (p includesSubstring: 'customer 1') and: [p includesSubstring: 'limit']].
      any value: found value: [:p | p includesSubstring: 'versions'] }] value: consistent value])
  equals: #(true true).

"rc6 test_the_plan_is_deterministic_and_some_demand_exceeds_the_limits"
answer := guard value: [| e |
  e := CreditExperiment new.
  plan := e makePlanOrders: 40 customers: 3 products: 2 seed: 7 limitFraction: (dec value: '0.75').
  again := e makePlanOrders: 40 customers: 3 products: 2 seed: 7 limitFraction: (dec value: '0.75').
  demand := (0 to: 2) asArray collect: [:k | (plan first select: [:o | o customer = k])
    inject: (dec value: '0') into: [:acc :o | PBDecimalMath exactAdd: acc to: o total]].
  { (plan first collect: [:o | o printString]) = (again first collect: [:o | o printString]).
    plan last = again last.
    (plan first collect: [:o | o number]) asArray = (1 to: 40) asArray.
    (0 to: 2) allSatisfy: [:k | (demand at: k + 1) isZero or: [(demand at: k + 1) > (plan last at: k)]] }].
c that: 'test_the_plan_is_deterministic_and_some_demand_exceeds_the_limits: the same seed gives the same plan and limits, orders 1 to 40, every customer''s demand above its limit'
  is: answer equals: #(true true true true).

"rc6 test_check_timings_flags_inconsistent_parts"
answer := guard value: [| e ok |
  e := CreditExperiment new.
  good := { CreditCommitTiming latency: 0.010 underLock: 0.004 validate: 0.001 replay: 0.002 }.
  ok := (e checkTimings: good wall: 1.0) asArray isEmpty.
  bad := { CreditCommitTiming latency: 0.003 underLock: 0.004 validate: 0.0 replay: 0.0.
    CreditCommitTiming latency: 0.010 underLock: 0.004 validate: 0.003 replay: 0.002.
    CreditCommitTiming latency: 0.010 underLock: 0.004 validate: 0.0 replay: 0.005 }.
  { ok. bad collect: [:t | (e checkTimings: { t } wall: 1.0) notEmpty].
    (e checkTimings: ((1 to: 200) asArray collect: [:i | good first]) wall: 0.5) notEmpty }].
c that: 'test_check_timings_flags_inconsistent_parts: a consistent sample passes; a negative wait, a validation above the lock time and a replay above it are flagged; 0.8 s under the lock in a 0.5 s window is flagged'
  is: answer equals: { true. #(true true true). true }.

"rc6 test_both_read_variants_conflict_with_a_change_of_the_customer_cell (parametrised: credit-limit, none)"
answer := #('credit-limit' 'none') collect: [:reads | | outcome |
  space := fresh value: 'reads-' , reads.
  [db := space openDatabase: 'acme'.
   outcome := guard value: [| e p w t got |
     e := CreditExperiment new.
     p := (e makePlanOrders: 2 customers: 1 products: 1 seed: 1 limitFraction: (dec value: '0.75')) first.
     w := e setUp: db limits: (Dictionary new at: 0 put: (dec value: '1000'); yourself) products: 1.
     t := db newTransaction.
     [e record: t world: w order: p first reads: reads.
      db run: [:other | other semanticSession update: (w at: 2) first with: { 'credit_limit' -> (dec value: '2000') }].
      got := [t commit. 'committed'] on: PBConflictError do: [:x | x return: 'conflict']]
       ensure: [t isActive ifTrue: [t abort]].
     got]]
    ensure: [space close].
  outcome].
c that: 'test_both_read_variants_conflict_with_a_change_of_the_customer_cell: with reads credit-limit and with reads none, a concurrent change of the customer''s cell is a conflict'
  is: answer asArray equals: #('conflict' 'conflict').

"=== the command line ==="
"rc6 test_the_command_line_writes_a_verified_self_reporting_result (mode direct)"
out := tree , '/direct.json'.
stream := WriteStream on: String new.
status := guard value: [CreditExperiment new main: { '--mode'. 'direct'. '--threads'. '2'. '--orders'. '12'. '--customers'. '2'.
  '--products'. '2'. '--seed'. '3'. '--workdir'. tree , '/work'. '--out'. out } printingOn: stream].
result := guard value: [CreditExperiment json parse: out asFileReference contents].
fields := #('commit' 'clean' 'mode' 'gil' 'threads' 'orders' 'attempts' 'commits' 'conflicts' 'rejected_by_conflict'
  'rejected_by_constraint' 'violations' 'commit_latency_ms' 'verifier' 'environment' 'check' 'settings').
printed := stream contents.
c that: 'test_the_command_line_writes_a_verified_self_reporting_result: exit status 0'
  is: status equals: 0.
c that: 'test_the_command_line_writes_a_verified_self_reporting_result: the JSON holds every field the published section reads'
  is: ((result isKindOf: Dictionary) ifTrue: [fields reject: [:f | result includesKey: f]] ifFalse: [result]) equals: #().
c that: 'test_the_command_line_writes_a_verified_self_reporting_result: the mode, threads and orders it ran'
  is: ((result isKindOf: Dictionary) ifTrue: [{ result at: 'mode'. result at: 'threads'. result at: 'orders' }] ifFalse: [result])
  equals: #('direct' 2 12).
c that: 'test_the_command_line_writes_a_verified_self_reporting_result: every order committed or was rejected, at least one attempt each'
  is: ((result isKindOf: Dictionary) ifTrue: [{ (result at: 'commits') + (result at: 'rejected_by_conflict') + (result at: 'rejected_by_constraint').
    (result at: 'attempts') >= 12 }] ifFalse: [result])
  equals: #(12 true).
c that: 'test_the_command_line_writes_a_verified_self_reporting_result: no violation, no mismatch, reconciled and verified'
  is: ((result isKindOf: Dictionary) ifTrue: [{ result at: 'violations'. ((result at: 'verifier') at: 'aggregate_mismatches') asArray.
    (result at: 'reconciliation') asArray. result at: 'verified' }] ifFalse: [result])
  equals: { 0. #(). #(). true }.
c that: 'test_the_command_line_writes_a_verified_self_reporting_result: the commit latency has a p50'
  is: ((result isKindOf: Dictionary) and: [(result at: 'commit_latency_ms') includesKey: 'p50']) equals: true.
c that: 'test_the_command_line_writes_a_verified_self_reporting_result: the printed report names the commits and the verification'
  is: ((result isKindOf: Dictionary) and: [(printed includesSubstring: (result at: 'commits') printString , ' committed')
    and: [printed includesSubstring: 'verified']]) equals: true.

"rc6 test_the_command_line_refuses_an_existing_workdir"
(tree , '/existing') asFileReference ensureCreateDirectory.
stream := WriteStream on: String new.
status := guard value: [CreditExperiment new main: { '--mode'. 'direct'. '--workdir'. tree , '/existing'. '--out'. tree , '/r.json' }
  printingOn: stream].
c that: 'test_the_command_line_refuses_an_existing_workdir: a usage error (exit status 2, argparse''s), naming the directory, and no result written'
  is: { status. stream contents includesSubstring: 'exists; choose a new directory'. (tree , '/r.json') asFileReference exists }
  equals: #(2 true false).

"rc6 test_a_failed_check_makes_the_run_unverified"
out := tree , '/planted-reconcile.json'.
status := guard value: [PlantedReconcileExperiment new main: { '--mode'. 'direct'. '--threads'. '1'. '--orders'. '2'.
  '--customers'. '1'. '--products'. '1'. '--workdir'. tree , '/work-planted-reconcile'. '--out'. out } printingOn: (WriteStream on: String new)].
result := guard value: [CreditExperiment json parse: out asFileReference contents].
c that: 'test_a_failed_check_makes_the_run_unverified: exit status 1, unverified, the planted problem written'
  is: ((result isKindOf: Dictionary) ifTrue: [{ status. result at: 'verified'. (result at: 'reconciliation') asArray }] ifFalse: [{ status. result }])
  equals: { 1. false. #('planted problem') }.

"rc6 fix round 1: test_a_verifier_failure_alone_makes_the_run_unverified"
out := tree , '/planted-verifier.json'.
status := guard value: [PlantedVerifierExperiment new main: { '--mode'. 'direct'. '--threads'. '1'. '--orders'. '2'.
  '--customers'. '1'. '--products'. '1'. '--workdir'. tree , '/work-planted-verifier'. '--out'. out } printingOn: (WriteStream on: String new)].
result := guard value: [CreditExperiment json parse: out asFileReference contents].
c that: 'test_a_verifier_failure_alone_makes_the_run_unverified: exit status 1, unverified, the reconciliation clean, one violation'
  is: ((result isKindOf: Dictionary) ifTrue: [{ status. result at: 'verified'. (result at: 'reconciliation') asArray. result at: 'violations' }]
    ifFalse: [{ status. result }])
  equals: { 1. false. #(). 1 }.

"rc6 test_summarize_gives_medians_and_ranges_per_cell"
paths := (1 to: 3) asArray collect: [:i | | p50 commits path d |
  p50 := #(1.0 3.0 2.0) at: i.
  commits := #(10 12 11) at: i.
  path := tree , '/r' , (i - 1) printString , '.json'.
  d := Dictionary new.
  d at: 'mode' put: 'direct'; at: 'gil' put: false; at: 'commit' put: 'abc1234'; at: 'clean' put: true; at: 'verified' put: true;
    at: 'commits' put: commits; at: 'attempts' put: 12; at: 'conflicts' put: 0; at: 'rejected_by_conflict' put: 0;
    at: 'rejected_by_constraint' put: 12 - commits; at: 'violations' put: 0;
    at: 'commit_latency_ms' put: (Dictionary new at: 'p50' put: p50; at: 'p95' put: p50 * 2; yourself);
    at: 'orders_per_s' put: 100.0 * i; at: 'wall_s' put: 1.0.
  path asFileReference contents: (CreditExperiment json stringify: d).
  path].
summary := guard value: [CreditExperiment new summarize: paths].
cell := (summary isKindOf: Dictionary) ifTrue: [(summary at: 'cells') at: 'direct gil=0' ifAbsent: [nil]] ifFalse: [nil].
c that: 'test_summarize_gives_medians_and_ranges_per_cell: three runs, all verified, the latency p50 and the commits as median, min and max; the commit measured; all clean'
  is: (cell isNil ifTrue: [summary] ifFalse: [{ cell at: 'runs'. cell at: 'verified_runs'.
    (cell at: 'commit_latency_p50_ms') at: 'median'. (cell at: 'commit_latency_p50_ms') at: 'min'. (cell at: 'commit_latency_p50_ms') at: 'max'.
    (cell at: 'commits') at: 'median'. (cell at: 'commits') at: 'min'. (cell at: 'commits') at: 'max'.
    (summary at: 'commits_measured') asArray. summary at: 'all_clean' }])
  equals: { 3. 3. 2.0. 1.0. 3.0. 11. 10. 12. #('abc1234'). true }.

"rc6 fix round 1: test_the_command_line_reports_consistent_commit_timings (mode direct)"
out := tree , '/timings.json'.
status := guard value: [CreditExperiment new main: { '--mode'. 'direct'. '--threads'. '2'. '--orders'. '10'. '--customers'. '2'.
  '--products'. '2'. '--reads'. 'credit-limit'. '--workdir'. tree , '/work-timings'. '--out'. out } printingOn: (WriteStream on: String new)].
result := guard value: [CreditExperiment json parse: out asFileReference contents].
c that: 'test_the_command_line_reports_consistent_commit_timings: exit status 0, reads credit-limit, no timing problem'
  is: ((result isKindOf: Dictionary) ifTrue: [{ status. result at: 'reads'. (result at: 'timing_checks') asArray }] ifFalse: [{ status. result }])
  equals: { 0. 'credit-limit'. #() }.
c that: 'test_the_command_line_reports_consistent_commit_timings: a p50 for each stage, an occupancy in (0, 1], a sample per attempt that reached its commit, a replay of 0'
  is: ((result isKindOf: Dictionary) ifTrue: [| t |
    t := result at: 'timings'.
    { #('under_lock_ms' 'wait_ms' 'validate_ms' 'replay_ms') allSatisfy: [:n | (t at: n) includesKey: 'p50'].
      (t at: 'lock_occupancy') > 0 and: [(t at: 'lock_occupancy') <= 1].
      (t at: 'samples') = ((result at: 'attempts') - (t at: 'commits_not_reached')).
      ((t at: 'replay_ms') at: 'p50') = 0 }] ifFalse: [result])
  equals: #(true true true true).
c that: 'test_the_command_line_reports_consistent_commit_timings: the check records the load average and the foreign processes'
  is: ((result isKindOf: Dictionary) ifTrue: [{ ((result at: 'check') at: 'load_average') size.
    ((result at: 'check') at: 'foreign_processes') isArray }] ifFalse: [result])
  equals: #(3 true).

c report displayNl.
