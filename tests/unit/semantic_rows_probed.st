"EXPECT: ok 14"
"The rows of Task 11's deferred-rows round whose observation is no step of the entity-write case language, each
 crossed with rc6 as a probe (phase 5, Task 11; the coordinator's ruling: no row stays deferred 11). A probe runs the
 body of one rc6 test over rc6's own modules (tests/interop/py_rc6_task11_probes.py, through
 _rc6_entity_writes.sh probe) and answers what that test asserts as data; this file computes the same data over
 protoBaseST's session and compares the two whole (EntityCases canonical:). A refusal is { rc6's class. its text },
 protoBaseST's class named by its rc6 counterpart (Rc6Refusal counterpartOf:) and rc6's text mapped through
 tests/interop/rc6_refusal_texts.tsv (Rc6Refusal expectedText:).

 Where rc6 makes another thread wait (its transaction lock), protoBaseST refuses it (decision P5-32): the member
 iteration of another thread during an operation is refused here, so its probe compares what both assert (it never
 sees the writes of an operation that then fails, and the failed operation leaves nothing), and the refusal is
 checked on its own. The undo log: rc6 makes it at an operation's first write, protoBaseST at the operation's start
 (an empty map in the operation's claim); a session read makes none on either side."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_rc6refusal'.
Import from: '_entitycases'.

Object subclass: #ProbeCompetitor.

"The value of aBlock on the actor's own thread, or { the refusal's class name. its text }."
ProbeCompetitor >> answer: aBlock
  ^ [aBlock value] on: Error do: [:e | e return: { e class name. e messageText }].

"A transaction that records, when its registry is first built, whether this thread holds a claim on it then (rc6
 test_the_first_registry_build_of_a_transaction_holds_no_transaction_lock watches its lock the same way)."
PBTransaction subclass: #ProbeRegistryWatch instanceVariableNames: 'held'.
ProbeRegistryWatch >> held
  ^ held.
ProbeRegistryWatch >> watch
  held := Atom on: #().
ProbeRegistryWatch >> registry
  (held notNil and: [resolved isNil]) ifTrue: [| claimed |
    claimed := self _scopeToken notNil.
    held swap: [:old | old , { claimed }]].
  ^ super registry.

"A transaction that records the claim held on it at each cell read (getMutable:, which every session read of a
 cell makes): whether the claim holds an undo log (an operation's claim, its slot 3) and, if so, the cells in it."
PBTransaction subclass: #ProbeClaimWatch instanceVariableNames: 'seenClaims'.
ProbeClaimWatch >> watch
  seenClaims := Atom on: #().
ProbeClaimWatch >> seenClaims
  ^ seenClaims value.
ProbeClaimWatch class >> namesIn: aNameMap
  | out |
  out := OrderedCollection new.
  aNameMap keysAndValuesDo: [:name :undo | out add: name].
  ^ out asArray.
ProbeClaimWatch >> getMutable: aName
  | claim |
  seenClaims isNil ifFalse: [
    claim := self _bookkeepingClaim.
    seenClaims swap: [:old | old , { ((claim isKindOf: Array) and: [(claim at: 1) == #operation])
      ifTrue: [{ #undo. self class namesIn: (claim at: 3) }] ifFalse: [{ #none }] }]].
  ^ super getMutable: aName.

| c scratch tree rc6 compare refusal fresh world order line hex count extent sp db tr s company customer product
  first other record version answer snap outcome writer calls made bob orders spare names inside failed seen after
  creators starts futures errors counted consistent previous price workdir path threads created everything members
  t reopened watch get members inside release during found |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/rows-probed.XXXXXX' }) output trimSeparators.

"rc6's observations for the probe aName (nil when rc6 could not run it), its refusal texts mapped."
rc6 := [:aName | | done mapped |
  done := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_writes.sh'. 'probe'. aName. tree }.
  done exitCode = 0
    ifFalse: [done errorOutput displayNl. nil]
    ifTrue: [
      mapped := nil.
      mapped := [:v |
        (v isKindOf: Dictionary)
          ifTrue: [| out | out := Dictionary new. v keysAndValuesDo: [:k :x | out at: k put: (mapped value: x)]. out]
          ifFalse: [((v isKindOf: SequenceableCollection) and: [v isString not])
            ifTrue: [(v size = 2 and: [v first isString and: [(v first beginsWith: 'Proto') and: [v first endsWith: 'Error']]])
              ifTrue: [{ v first. Rc6Refusal expectedText: v last }]
              ifFalse: [(v collect: [:x | mapped value: x]) asArray]]
            ifFalse: [v]]].
      mapped value: ((EntityCases json parse: (done output lines detect: [:l | l beginsWith: '{'])) at: 'observed')]].
compare := [:aName :mine | | theirs |
  theirs := rc6 value: aName.
  { EntityCases canonical: mine. theirs isNil ifTrue: ['<rc6 did not run>'] ifFalse: [EntityCases canonical: theirs] }].
refusal := [:aBlock | [aBlock value. nil] on: PBDBError do: [:e | e return: { Rc6Refusal counterpartOf: e class. e messageText }]].
fresh := [:aName :modules | | space |
  space := PBObjectSpace storage: (PBFileStorage path: tree , '/' , aName).
  db := space newDatabase: 'db'.
  db run: [:tx | modules do: [:m | tx installModule: m]].
  space].
world := [:aSession :aLimit | {
  company := aSession create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
  customer := aSession create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> (Decimal fromString: aLimit). 'company' -> company }.
  product := aSession create: 'acme.catalog.Product' with: { 'name' -> 'widget'. 'list_price' -> (Decimal fromString: '10'). 'company' -> company } }].
order := [:aSession :aNumber :aDay | aSession create: 'acme.sales.Order'
  with: { 'number' -> aNumber. 'date' -> aDay. 'company' -> company. 'customer' -> customer }].
line := [:aSession :anOrder | aSession relate: 'acme.sales.OrderLine' with: { 'order' -> anOrder. 'product' -> product.
  'quantity' -> (Decimal fromString: '1'). 'price' -> (Decimal fromString: '10') }].
hex := [:aName :aPrefix | | rest |
  rest := aName size > aPrefix size ifTrue: [aName copyFrom: aPrefix size + 1 to: aName size] ifFalse: [''].
  (aName beginsWith: aPrefix) and: [rest size = 32 and: [rest allSatisfy: [:ch | '0123456789abcdef' includes: ch]]]].
extent := Dictionary new at: 'from' put: #('extent' 'acme.sales.Order'); at: 'aggregate' put: #('count'); yourself.
get := [:aSession :aHandle | (PBEntityReader on: aSession)
  versionAt: ((aHandle isKindOf: PBEntityVersion) ifTrue: [aHandle entity name] ifFalse: [aHandle name])].
count := [:aSession | (((aSession query: extent) at: 'rows') first) at: 'count'].

"=== test_semantic_relations.py::test_create_names_the_cell_by_type_and_uuid ==="
sp := fresh value: 'names' value: #('acme_sales').
tr := db newTransaction.
s := tr semanticSession.
world value: s value: '1000'.
first := order value: s value: 1 value: (CalendarDate year: 2026 month: 6 day: 10).
other := order value: s value: 2 value: (CalendarDate year: 2026 month: 6 day: 10).
record := tr getMutable: first entity name.
version := get value: s value: first.
answer := Dictionary new
  at: 'order_name' put: (hex value: first entity name value: 'acme.sales.Order#');
  at: 'distinct' put: first entity name ~= other entity name;
  at: 'company_name' put: (hex value: company entity name value: 'acme.core.Company#');
  at: 'record_type' put: record typeName; at: 'record_number' put: (record at: 'number');
  at: 'version_record' put: version record == record; at: 'version_entity' put: version entity = first entity;
  at: 'number' put: version number; at: 'state' put: version state; yourself.
tr commit.
answer at: 'stored_number' put: (get value: db newTransaction semanticSession value: first) number.
sp close.
outcome := compare value: 'create_names_the_cell_by_type_and_uuid' value: answer.
c that: 'rc6 test_create_names_the_cell_by_type_and_uuid: the cell names, the record and the version as rc6''s'
  is: outcome first equals: outcome last.

"=== test_semantic_relations.py::test_writes_on_a_snapshot_session_are_refused ==="
sp := fresh value: 'snapshot' value: #('acme_sales').
db run: [:tx | world value: tx semanticSession value: '1000'].
tr := db newTransaction.
snap := db snapshotAt: tr snapshotRef.
tr abort.
s := snap semanticSession.
answer := s query: (Dictionary new at: 'from' put: { 'via'. { 'cell'. company entity name }. 'customers' }; yourself).
answer := Dictionary new
  at: 'name' put: (get value: s value: customer) name;
  at: 'rows' put: ((answer at: 'rows') collect: [:v | v entity = customer entity]) asArray;
  at: 'version' put: ((answer at: 'version') at: 'number') = snap version;
  at: 'create' put: (refusal value: [s create: 'acme.core.Company' with: { 'name' -> 'Other' }]);
  at: 'update' put: (refusal value: [s update: product with: { 'list_price' -> (Decimal fromString: '1') }]);
  at: 'relate' put: (refusal value: [s relate: 'acme.sales.OrderLine' with: { 'order' -> company. 'product' -> product.
    'quantity' -> (Decimal fromString: '1'). 'price' -> (Decimal fromString: '1') }]); yourself.
sp close.
outcome := compare value: 'writes_on_a_snapshot_session_are_refused' value: answer.
c that: 'rc6 test_writes_on_a_snapshot_session_are_refused: reads work, every write is rc6''s read-only refusal'
  is: outcome first equals: outcome last.

"=== test_semantic_relations.py::test_an_operation_after_a_commit_fails_before_its_body ==="
sp := fresh value: 'after-commit' value: #('acme_sales').
first := db run: [:tx | | ss | ss := tx semanticSession. world value: ss value: '1000'.
  order value: ss value: 1 value: (CalendarDate year: 2026 month: 6 day: 10)].
tr := db newTransaction.
writer := PBEntityWriter on: tr semanticSession.
tr commit.
answer := Dictionary new at: 'relate' put: (refusal value: [writer relate: 'acme.sales.OrderLine'
  given: (PBSemanticSession _pairs: { 'order' -> first })]); yourself.
sp close.
outcome := compare value: 'an_operation_after_a_commit_fails_before_its_body' value: answer.
c that: 'rc6 test_an_operation_after_a_commit_fails_before_its_body: an operation object kept across the commit is refused before its body'
  is: outcome first equals: outcome last.

"=== test_semantic_relations.py::test_a_commit_or_abort_inside_a_semantic_operation_is_refused (commit and abort):
 the end is called inside the operation that relates a line (rc6 calls it from Operations._write; here the line is
 related by an operation nested in place in the one that then calls the end) ==="
answer := Dictionary new.
#('commit' 'abort') do: [:end | | ended active published |
  sp := fresh value: 'end-' , end value: #('acme_sales').
  first := db run: [:tx | | ss | ss := tx semanticSession. world value: ss value: '1000'.
    order value: ss value: 1 value: (CalendarDate year: 2026 month: 6 day: 10)].
  tr := db newTransaction.
  s := tr semanticSession.
  tr _semanticOperation: [line value: s value: first. ended := refusal value: [tr perform: end asSymbol]].
  active := tr isActive.
  tr commit.
  t := db newTransaction semanticSession.
  published := { ((get value: t value: first) lines ifNil: [#()]) size. ((get value: t value: product) order_lines ifNil: [#()]) size }.
  answer at: end put: (Dictionary new at: 'refusal' put: ended; at: 'active' put: active; at: 'published' put: published; yourself).
  sp close].
outcome := compare value: 'commit_or_abort_inside_a_semantic_operation_is_refused' value: answer.
c that: 'rc6 test_a_commit_or_abort_inside_a_semantic_operation_is_refused: refused with rc6''s text, the operation completes and commits'
  is: outcome first equals: outcome last.

"=== test_semantic_constraints.py::test_constraint_error_is_not_retried_by_run ==="
sp := fresh value: 'not-retried' value: #('acme_sales').
bob := db run: [:tx | | ss made | ss := tx semanticSession. world value: ss value: '100'.
  made := order value: ss value: 1 value: (CalendarDate year: 2026 month: 6 day: 10).
  (get value: ss value: made) add_line: product quantity: (Decimal fromString: '1') price: (Decimal fromString: '20').
  customer].
made := [:aSession :aNumber :anAmount | | o |
  o := order value: aSession value: aNumber value: (CalendarDate year: 2026 month: 6 day: 10).
  (get value: aSession value: o) add_line: product quantity: (Decimal fromString: '1') price: (Decimal fromString: anAmount).
  o].
calls := OrderedCollection new.
answer := [db run: [:tx |
    calls add: tx.
    made value: tx semanticSession value: 3 value: '60'.
    calls size = 1 ifTrue: [db run: [:o | made value: o semanticSession value: 2 value: '30']].
    nil]. nil]
  on: PBConstraintError do: [:e | e return: e constraint].
t := db newTransaction semanticSession.
answer := Dictionary new at: 'calls' put: calls size; at: 'constraint' put: answer;
  at: 'committed' put: (get value: t value: bob) committed printString; at: 'orders' put: (get value: t value: bob) orders size; yourself.
sp close.
outcome := compare value: 'constraint_error_is_not_retried_by_run' value: answer.
c that: 'rc6 test_constraint_error_is_not_retried_by_run: the conflict is retried, the invariant''s refusal never'
  is: outcome first equals: outcome last.

"=== test_semantic_constraints.py::test_a_session_read_allocates_no_undo_log: the claim held at every cell read of
 the session's reads (a get, a navigation, a query) is observed; an undo log is the slot of an operation's claim.
 A read holds none; a write's operation holds one, which records the cell it wrote (Task 11 fix round 1: before,
 the claim of an empty read block was observed) ==="
sp := fresh value: 'undo' value: #('acme_sales').
db run: [:tx | world value: tx semanticSession value: '100'].
watch := ProbeClaimWatch _on: db.
s := watch semanticSession.
watch watch.
(get value: s value: customer) committed.
(get value: s value: company) customers asArray.
s query: (Dictionary new at: 'from' put: { 'via'. { 'cell'. company entity name }. 'customers' }; yourself).
made := watch seenClaims.
answer := Dictionary new
  at: 'reads_make_an_undo_log' put: (made isEmpty or: [made anySatisfy: [:each | each first == #undo]]);
  yourself.
watch _semanticOperation: [
  s update: customer with: { 'credit_limit' -> (Decimal fromString: '200') }.
  answer at: 'a_write_makes_one' put: ((ProbeClaimWatch namesIn: (watch _bookkeepingClaim at: 3)) includes: customer entity name)].
watch abort.
sp close.
outcome := compare value: 'a_session_read_allocates_no_undo_log' value: answer.
c that: 'rc6 test_a_session_read_allocates_no_undo_log: a read''s claim holds no undo log, an operation''s does'
  is: outcome first equals: outcome last.

"=== test_semantic_intents.py::test_the_session_writes_the_plain_workloads_bytes, its session half (the digest half
 is rc6's oracle over its own writer at b99285b, a literal of rc6's bytes no other writer has a counterpart of) ==="
sp := fresh value: 'plain' value: #('acme_sales').
db run: [:tx | world value: tx semanticSession value: '1000'].
tr := db newTransaction.
first := order value: tr semanticSession value: 1 value: (CalendarDate year: 2026 month: 6 day: 10).
record := tr getMutable: first entity name.
names := OrderedCollection new.
record state keysAndValuesDo: [:k :v | names add: k -> (k = 'number' ifTrue: [2] ifFalse: [v])].
tr setMutable: first entity name value: (PBEntityRecord typeName: record typeName
  state: (PBFrozenDict withAssociations: names asArray) parents: nil).
tr commit.
t := db newTransaction.
answer := Dictionary new at: 'number' put: (get value: t semanticSession value: first) number;
  at: 'intent_log' put: (t getRootObject: '__intentLog') notNil; yourself.
sp close.
outcome := compare value: 'session_writes_the_plain_workloads_bytes' value: answer.
c that: 'rc6 test_the_session_writes_the_plain_workloads_bytes: a raw write of a cell an operation wrote is allowed, and no __intentLog is written'
  is: outcome first equals: outcome last.

"=== test_semantic_intents.py::test_raw_access_to_a_cell_the_session_touched_is_allowed ==="
sp := fresh value: 'raw' value: #('acme_sales').
db run: [:tx | world value: tx semanticSession value: '1000'].
spare := db run: [:tx | tx newMutable: 'spare' value: 7].
tr := db newTransaction.
s := tr semanticSession.
first := order value: s value: 1 value: (CalendarDate year: 2026 month: 6 day: 10).
(get value: s value: first) add_line: product quantity: (Decimal fromString: '2') price: (Decimal fromString: '10').
names := tr mutableNames.
answer := Dictionary new
  at: 'present' put: ({ first. customer. company. product } collect: [:h | (tr getMutable: h entity name) notNil]) asArray;
  at: 'order_snapshot' put: (tr snapshotMutable: first entity name) notNil;
  at: 'customer_snapshot' put: (tr snapshotMutable: customer entity name) notNil;
  at: 'spare' put: (tr getMutable: spare name);
  at: 'names' put: { names includes: first entity name. names includes: spare name }; yourself.
tr newMutable: 'audit' value: 0.
tr commit.
t := db newTransaction.
answer at: 'after' put: { t getMutable: 'audit'. (get value: t semanticSession value: customer) committed printString }.
sp close.
outcome := compare value: 'raw_access_to_a_cell_the_session_touched_is_allowed' value: answer.
c that: 'rc6 test_raw_access_to_a_cell_the_session_touched_is_allowed: every raw access to the cells the session touched answers as rc6''s'
  is: outcome first equals: outcome last.

"=== test_semantic_intents.py::test_member_iteration_waits_for_an_operation_in_progress: an iteration of the
 members begun before another thread's operation (its first member read) goes on while the operation holds the
 transaction after its writes, then fails. rc6's member reads wait for the operation; protoBaseST's are refused
 while it runs (P5-32), and the iteration reads them again after it. Both: the dates it saw are the committed ones,
 never the operation's write, and the operation leaves nothing (Task 11 fix round 1: the iteration crosses the
 operation; before, a fresh read on another thread was compared, which the refusal alone satisfied) ==="
sp := fresh value: 'members' value: #('acme_sales').
db run: [:tx | world value: tx semanticSession value: '1000'].
orders := db run: [:tx | (1 to: 3) collect: [:n | order value: tx semanticSession value: n value: (CalendarDate year: 2026 month: 6 day: 1)]].
tr := db newTransaction.
s := tr semanticSession.
members := (get value: s value: customer) orders.
first := members first.
inside := Future new.
release := Future new.
failed := ProbeCompetitor new asActor answer: [
  tr _semanticOperation: [
    s update: (orders detect: [:o | o entity ~= first entity]) with: { 'date' -> (CalendarDate year: 2030 month: 1 day: 1) }.
    inside resolve: true.
    release waitWithin: 60000.
    Error signal: 'the operation fails after its writes']].
inside waitWithin: 60000.
seen := OrderedCollection new.
during := refusal value: [members do: [:v | v entity = first entity ifFalse: [seen add: v date printString]]].
release resolve: true.
failed := failed waitWithin: 60000.
"The iteration goes on after the operation: the member reads it was refused are made again."
during notNil ifTrue: [members do: [:v | v entity = first entity ifFalse: [seen add: v date printString]]].
after := ((get value: s value: customer) orders asArray collect: [:v | v date printString]) asArray.
answer := Dictionary new at: 'seen' put: seen asArray; at: 'after' put: after; yourself.
tr abort.
sp close.
outcome := compare value: 'member_iteration_never_sees_a_failing_operation' value: answer.
c that: 'rc6 test_member_iteration_waits_for_an_operation_in_progress (refused, P5-32): the iteration never sees the failing operation''s writes, which leave nothing'
  is: outcome first equals: outcome last.
c that: 'and protoBaseST refuses the iteration''s member read while the other thread''s operation runs, rather than waiting for it (P5-32)'
  is: { failed last. during isNil ifTrue: [nil] ifFalse: [during first]. during notNil and: [during last includesSubstring: 'P5-32'] }
  equals: { 'the operation fails after its writes'. 'ProtoUserError'. true }.

"=== test_semantic_intents.py::test_the_first_registry_build_of_a_transaction_holds_no_transaction_lock: protoBaseST
 has no transaction lock; its counterpart is a claim of this thread on the transaction (an operation's or a read's) ==="
sp := fresh value: 'registry' value: #('acme_sales').
db run: [:tx | world value: tx semanticSession value: '1000'].
watch := ProbeRegistryWatch _on: db.
watch watch.
watch semanticSession update: customer with: { 'credit_limit' -> (Decimal fromString: '10') }.
watch abort.
answer := Dictionary new at: 'built' put: watch held value notEmpty;
  at: 'held_while_building' put: (watch held value includes: true); yourself.
sp close.
outcome := compare value: 'first_registry_build_holds_no_transaction_lock' value: answer.
c that: 'rc6 test_the_first_registry_build_of_a_transaction_holds_no_transaction_lock: the registry is built before the first operation claims the transaction'
  is: outcome first equals: outcome last.

"=== test_semantic_diagnostics.py::test_diagnose_records_no_reads_in_a_transaction (Task 11 fix round 1; rc6
 test_agent_operations.py _load's data, with the rush order): a diagnosis over a transaction's session runs its probe
 over a snapshot of the version the transaction read (rc6 _unrecorded), so it records no precondition ==="
sp := fresh value: 'diagnose' value: #('acme_sales' 'acme_rush').
product := db run: [:tx | | ss bob ann widget gadget |
  ss := tx semanticSession.
  company := ss create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
  bob := ss create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> (Decimal fromString: '1000'). 'company' -> company }.
  ann := ss create: 'acme.sales.Customer' with: { 'name' -> 'Ann'. 'credit_limit' -> (Decimal fromString: '100'). 'company' -> company }.
  widget := ss create: 'acme.catalog.Product' with: { 'name' -> 'widget'. 'list_price' -> (Decimal fromString: '10'). 'company' -> company }.
  gadget := ss create: 'acme.catalog.Product' with: { 'name' -> 'gadget'. 'list_price' -> (Decimal fromString: '25'). 'company' -> company }.
  { { 1. bob. CalendarDate year: 2026 month: 6 day: 3. { { widget. '2'. '10' }. { gadget. '1'. '25' } } }.
    { 2. ann. CalendarDate year: 2026 month: 6 day: 20. { { widget. '5'. '9' } } }.
    { 3. bob. CalendarDate year: 2026 month: 7 day: 1. { { widget. '7'. '10' } } }.
    { 4. ann. CalendarDate year: 2026 month: 5 day: 31. { { gadget. '1'. '25' } } } } do: [:plan | | o |
      o := ss create: 'acme.sales.Order' with: { 'number' -> (plan at: 1). 'date' -> (plan at: 3). 'company' -> company.
        'customer' -> (plan at: 2) }.
      (plan at: 4) do: [:l | ss relate: 'acme.sales.OrderLine' with: { 'order' -> o. 'product' -> (l at: 1).
        'quantity' -> (Decimal fromString: (l at: 2)). 'price' -> (Decimal fromString: (l at: 3)) }]].
  ss create: 'acme.sales.RushOrder' with: { 'number' -> 5. 'date' -> (CalendarDate year: 2026 month: 6 day: 9).
    'company' -> company. 'customer' -> bob. 'priority' -> 1 }.
  widget].
tr := db newTransaction.
answer := Dictionary new at: 'before' put: tr _readLog preconditions size; yourself.
found := tr semanticSession diagnose: (Dictionary new
  at: 'from' put: { 'via'. { 'cell'. product entity name }. 'order_lines' };
  at: 'aggregate' put: #('sum' #('attr' 'amount'));
  at: 'group_by' put: #(#('attr' 'order' 'company')); yourself).
answer at: 'codes' put: (found collect: [:d | d at: 'code']) asArray;
  at: 'after' put: tr _readLog preconditions size.
tr abort.
sp close.
outcome := compare value: 'diagnose_records_no_reads_in_a_transaction' value: answer.
c that: 'rc6 test_diagnose_records_no_reads_in_a_transaction: the probe runs (mixed_units) and no read is recorded'
  is: outcome first equals: outcome last.

"=== test_semantic_extent_concurrency.py::test_every_committed_count_is_the_count_of_its_own_version_under_any_schedule
 (2 and 8 creators): writers create orders while counters store the extent's count as the widget's price, every one
 through run:, on actors started together; in every version a counter's commit produced, the stored count is the
 number of orders of that version. The attempts
 are bounded at 1000, not run:'s 10: the 16 actors run in parallel (no interpreter lock serialises them, as rc6's
 threads are), so ten conflicts on the one widget cell in a row happen; the property compared is the count each
 commit stored, which no retry budget changes ==="
answer := Dictionary new.
#(2 8) do: [:n | | widget record_count start |
  sp := fresh value: 'schedule-' , n printString value: #('acme_sales' 'acme_rush').
  widget := db run: [:tx | | ss w |
    ss := tx semanticSession.
    company := ss create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
    customer := ss create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> (Decimal fromString: '1000'). 'company' -> company }.
    w := ss create: 'acme.catalog.Product' with: { 'name' -> 'widget'. 'list_price' -> (Decimal fromString: '10'). 'company' -> company }.
    1 to: 4 do: [:k | order value: ss value: k value: (CalendarDate year: 2026 month: 6 day: k)].
    ss create: 'acme.sales.RushOrder' with: { 'number' -> 5. 'date' -> (CalendarDate year: 2026 month: 6 day: 9).
      'company' -> company. 'customer' -> customer. 'priority' -> 1 }.
    w].
  record_count := [:tx | | ss k | ss := tx semanticSession. k := count value: ss.
    ss update: widget with: { 'list_price' -> (Decimal fromString: k printString) }. k].
  start := Future new.
  futures := ((1 to: n) collect: [:i | ProbeCompetitor new asActor answer: [start waitWithin: 60000.
      db run: [:tx | tx semanticSession create: 'acme.sales.Order' with: { 'number' -> (100 + i). 'company' -> company. 'customer' -> customer }]
        retries: 1000 backoff: #(1 200). nil]]) ,
    ((1 to: n) collect: [:i | ProbeCompetitor new asActor answer: [start waitWithin: 60000.
      db run: record_count retries: 1000 backoff: #(1 200). nil]]).
  start resolve: true.
  errors := (futures collect: [:f | f waitWithin: 240000]) reject: [:each | each isNil].
  counted := 0. consistent := true. previous := nil.
  db history reverseDo: [:entry |
    record := entry getMutable: widget entity name.
    price := record isNil ifTrue: [nil] ifFalse: [record state at: 'list_price' ifAbsent: [nil]].
    (previous notNil and: [price ~= previous]) ifTrue: [
      consistent := consistent and: [price = (Decimal fromString: (count value: (db snapshotAt: entry) semanticSession) printString)].
      counted := counted + 1].
    previous := price].
  answer at: n printString put: (Dictionary new at: 'errors' put: errors asArray; at: 'consistent' put: consistent;
    at: 'counted' put: counted >= 1; at: 'final' put: (db run: [:tx | count value: tx semanticSession]); yourself).
  sp close].
outcome := compare value: 'every_committed_count_is_the_count_of_its_own_version' value: answer.
c that: 'rc6 test_every_committed_count_is_the_count_of_its_own_version_under_any_schedule: every counter''s commit stored the count of its own version'
  is: outcome first equals: outcome last.

"=== test_semantic_intents_concurrency.py::test_orders_of_one_company_all_commit_through_run, with 4 threads and 24
 orders (the probe's sizes): every order placed through run: (a conflict retried) commits, with its line, its total
 and its customer's maintained committed, and a reopened space reads what the commits wrote ==="
path := tree , '/orders'.
sp := PBObjectSpace storage: (PBFileStorage path: path).
db := sp newDatabase: 'db'.
db run: [:tx | tx installModule: 'acme_sales'].
threads := 4. created := 24.
answer := db run: [:tx | | ss |
  ss := tx semanticSession.
  company := ss create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
  product := ss create: 'acme.catalog.Product' with: { 'name' -> 'widget'. 'list_price' -> (Decimal fromString: '10'). 'company' -> company }.
  (1 to: threads) collect: [:i | ss create: 'acme.sales.Customer' with: { 'name' -> ('customer ' , (i - 1) printString).
    'credit_limit' -> (Decimal fromString: '100000'). 'company' -> company }]].
futures := (1 to: threads) collect: [:i | ProbeCompetitor new asActor answer: [
  (1 to: created // threads) collect: [:k | | number placed |
    number := (i - 1) * (created // threads) + k.
    placed := db run: [:tx | | ss o |
        ss := tx semanticSession.
        o := ss create: 'acme.sales.Order' with: { 'number' -> number. 'date' -> (CalendarDate year: 2026 month: 6 day: 1 + (number \\ 28)).
          'company' -> company. 'customer' -> (answer at: i) }.
        (get value: ss value: o) add_line: product quantity: (Decimal fromString: '1') price: (Decimal fromString: number printString).
        o]
      retries: 100000 backoff: #(0 0.002).
    { placed. number }]]].
everything := OrderedCollection new.
created := futures collect: [:f | f waitWithin: 600000].
created do: [:each | everything addAll: each].
t := db newTransaction semanticSession.
members := ((get value: t value: company) orders asArray collect: [:v | v entity name]) asSet.
outcome := Dictionary new
  at: 'orders' put: everything size;
  at: 'members' put: (members size = 24 and: [members = (everything collect: [:p | p first entity name]) asSet]);
  at: 'customers' put: ((1 to: threads) allSatisfy: [:i | | mine v |
    mine := created at: i.
    v := get value: t value: (answer at: i).
    ((v orders asArray collect: [:o | o entity name]) asSortedCollection asArray = (mine collect: [:p | p first entity name]) asSortedCollection asArray)
      and: [v committed printString = (mine inject: 0 into: [:sum :p | sum + p last]) printString]]);
  at: 'lines' put: (get value: t value: product) order_lines size;
  at: 'totals' put: (everything allSatisfy: [:p | (get value: t value: p first) total printString = p last printString]);
  at: 'history' put: db history size; yourself.
sp close.
reopened := PBObjectSpace storage: (PBFileStorage path: path).
t := (reopened openDatabase: 'db') newTransaction semanticSession.
outcome at: 'reopened' put: { (get value: t value: company) orders size. (get value: t value: product) order_lines size.
  ((answer inject: (Decimal fromString: '0') into: [:sum :v | PBDecimalMath exactAdd: sum to: (get value: t value: v) committed]) printString) }.
reopened close.
outcome := compare value: 'orders_of_one_company_all_commit_through_run' value: outcome.
c that: 'rc6 test_orders_of_one_company_all_commit_through_run: every order placed through run: commits, as rc6''s'
  is: outcome first equals: outcome last.
c report displayNl.
