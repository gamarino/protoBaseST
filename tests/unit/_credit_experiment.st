"_credit_experiment.st: the history verifier and the harness of the semantic concurrency experiment (phase 5,
 Task 18; a helper: the runner never runs files whose name starts with _). The port of proto_db v2.0.0rc6
 benchmarks/semantic/history_verifier.py (the oracle) and benchmarks/semantic/credit_experiment.py (the plan, the
 reconciliation, the commit timings, the run and its command line), over the demo's order-entry model acme_sales
 (src/protobase/modules/acme_sales.st, rc6 docs/kit/semantic/acme_sales.py).

  CreditHistoryVerifier verify: aDatabase
      rc6 verify_history: walks every committed version (aDatabase history) and recomputes, in each, what every
      customer has committed, from the order lines, and compares it with the customer's credit limit and with the
      aggregates the database maintains; answers a CreditVerifierReport (versions, violations: { version. customer
      cell. committed. limit }, aggregateMismatches: { version. cell. attribute. recomputed. stored }, ok).
      An independent oracle, deliberately duplicating what the semantic layer computes, as rc6's is:
        - it reads the stored records raw (the version's getMutable:, an opaque atom's fields: a field the record
          does not hold reads nil), never through the semantic session, its navigation, its queries or its
          computed attributes;
        - it starts from the order cells, not from the customer's orders collection, so an order missing from that
          collection still weighs on the customer its customer role names;
        - it finds the lines from the products' side: every entry of a product's order_lines end holds a line atom
          (member), whose order role names its order; the order's own lines collection is only compared with that
          set (by atom pointer), never summed, and a difference is reported (attribute 'lines': the two counts);
        - it restates the model's rules by hand: a line's amount is quantity * price, an order's total the sum of
          its lines' amounts, a customer's committed amount the sum of the totals of its orders whose state is not
          'cancelled' (no stored state is 'open', the declared default); the credit rule is committed <=
          credit_limit, false when the limit is absent;
        - it never calls the code that maintains aggregates (PBEntityWrites, the aggregate deltas) or checks
          invariants (PBConstraints). The arithmetic is Python's exact decimal arithmetic (PBDecimalMath exactAdd:
          and exactMultiply:, the library protoST's Decimal has no operators for), as rc6's is Python's decimal.
  CreditHistoryVerifier raw: aDatabase cell: aCell changes: anArray
      rc6's test helper _raw: the changes (name -> value; a block is evaluated with the transaction, for a new
      empty collection) written over the cell's record with a raw setMutable:value: (no semantic check runs), in
      its own run:; answers the version it committed.

  CreditExperiment new
    makePlanOrders: m customers: k products: p seed: s limitFraction: aDecimal
        rc6 make_plan: { the CreditPlannedOrders. the limits (customer index -> Decimal) }, from the seed alone.
        Python's random module is not available: the draws are protoST's Random through SerialRandom
        (_serial_model.st, decision P4-88), each mirroring rc6's call (randrange, randint), so a seed gives a plan
        of rc6's distribution, not rc6's own plan (decision P5-45)
    reconcile: plan limits: l outcomes: o final: aFinalState retries: r
        rc6 reconcile: the problems (Strings, rc6's texts) found when the outcomes are checked against the final
        state; empty when they add up
    checkTimings: aCollection wall: seconds
        rc6 check_timings over CreditCommitTimings: no negative time, no part above its whole, an occupancy of at
        most 1
    setUp: aDatabase limits: l products: p, record: aTransaction world: w order: o reads: aString
        rc6 _setup and record_order: the world { company. customers. products } (entity handles), and an order's
        operations without the commit (reads 'credit-limit' reads the customer's credit_limit through the session
        first)
    verifyHistory: aDatabase
        the verifier the run calls (a seam, as rc6's tests monkeypatch verify_history)
    main: anArray printingOn: aStream
        rc6 main: parses the arguments as rc6's argparse does (--mode direct, --threads, --orders, --customers,
        --products, --seed, --retries, --limit-fraction, --reads, --storage, --durability, --timeout, --workdir,
        --out, --summarize) and runs the experiment or summarizes result files; writes the result JSON to --out,
        prints the self-report on aStream and answers the exit status: 0 verified, 1 not verified, 2 a usage error
        (argparse's SystemExit status), printed as argparse prints it. Two arguments of protoBaseST's own: --dump
        FILE writes the space's dump (PBNotation dumpSpace:to:) before the space closes, for the crossed half (a
        cluster node's space opens only through its node); and
        --space standalone|group|cluster, the commit path the run goes through (default standalone): the group
        mode of _group_mode.st (a filler first in every round, so each commit is validated by the delta and
        reapplied), or node n0 of a three-node in-process cluster (CommitKit of _cluster_commit.st, on the held
        clock). --storage memory is refused (protoBaseST has no memory storage; decision P5-45)
    summarize: aPaths
        rc6 summarize: per cell (mode and GIL mode), the number of runs and of verified runs, and the median and
        range of each figure over the verified runs

 The run (rc6 run): the plan's orders are placed by --threads actors, each with Database run: and its retries
 (each actor makes its own transactions: decision P5-32 refuses a call from another thread), every commit attempt
 timed by a harness-only probe (CreditCommitProbe): its latency around commit, its time under the root lock (the
 publisher's build of its entry, PBPublisher >> _build:on:stamp:, rc6 Transaction._build_root) and the validation in
 it (from the delta check's start, traced with the root held, to its verifyDelta step: rc6 _delta_check while the
 root is held). The probe changes no behaviour: it times the engine's calls and records the durations; in the
 cluster mode the build runs in the cluster round and is not timed (its stages read 0). The run waits for every
 actor's Future: ordering by completed processes, never by time; the verdict (the reconciliation, the verifier,
 the timing consistency) holds whatever the interleaving."
Import from: 'protobase'.
Import from: 'decimal'.
Import from: 'calendar'.
Import from: '_serial_model'.
Import from: '_group_mode'.
Import from: '_cluster_commit'.
Import from: 'protobase/modules/acme_sales'.

"=== the verifier ==================================================================================================="

Object subclass: #CreditVerifierReport instanceVariableNames: 'versions violations aggregateMismatches'.

CreditVerifierReport class >> new
  ^ self basicNew setUp.

CreditVerifierReport >> setUp
  versions := 0.
  violations := OrderedCollection new.
  aggregateMismatches := OrderedCollection new.

CreditVerifierReport >> versions
  ^ versions.

CreditVerifierReport >> countVersion
  versions := versions + 1.

"{ version. customer cell. committed. limit (nil when absent) } of every over-limit state, newest version first."
CreditVerifierReport >> violations
  ^ violations.

"{ version. cell. attribute. recomputed. stored } of every maintained aggregate that differs from the recomputation,
 and of every order whose lines collection differs from the lines the products hold for it (the two counts)."
CreditVerifierReport >> aggregateMismatches
  ^ aggregateMismatches.

CreditVerifierReport >> addViolation: anArray
  violations addLast: anArray.

CreditVerifierReport >> addMismatch: anArray
  aggregateMismatches addLast: anArray.

"True when no version holds a violation or a mismatch."
CreditVerifierReport >> ok
  ^ violations isEmpty and: [aggregateMismatches isEmpty].

Object subclass: #CreditHistoryVerifier.

CreditHistoryVerifier class >> orderType ^ 'acme.sales.Order'.
CreditHistoryVerifier class >> productType ^ 'acme.catalog.Product'.
CreditHistoryVerifier class >> customerType ^ 'acme.sales.Customer'.
"The state that takes an order out of its customer's committed amount (the aggregate's where)."
CreditHistoryVerifier class >> cancelled ^ 'cancelled'.

CreditHistoryVerifier class >> zero
  ^ Decimal fromString: '0'.

"The value aRecord stores for aName, nil when it holds none (rc6: DBObject answers None for an absent field)."
CreditHistoryVerifier class >> field: aName of: aRecord
  aRecord isNil ifTrue: [^ nil].
  ^ aRecord _stateAt: aName ifAbsent: [nil].

"{ name. record } of every cell of aTypeName in anEntry (a cell is '<type name>#<hex>'): the names come in code point
 order, so the type's cells are contiguous after the type name."
CreditHistoryVerifier class >> cells: aTypeName in: anEntry
  | prefix out |
  prefix := aTypeName , '#'.
  out := OrderedCollection new.
  (anEntry mutableNamesAfter: aTypeName) do: [:name |
    (name beginsWith: prefix) ifFalse: [^ out asArray].
    out addLast: { name. anEntry getMutable: name }].
  ^ out asArray.

"{ order cell -> { atom pointer -> line } } of every line held by a product's order_lines end (each entry a
 maintained-key entry { member. key }, R262)."
CreditHistoryVerifier class >> linesByOrder: anEntry
  | found |
  found := Dictionary new.
  (self cells: self productType in: anEntry) do: [:pair | | items |
    items := self field: 'order_lines' of: pair last.
    items isNil ifFalse: [items do: [:item | | line order |
      line := item at: 'member'.
      order := (self field: 'order' of: line) name.
      (found at: order ifAbsentPut: [Dictionary new]) at: line pointer put: line]]].
  ^ found.

CreditHistoryVerifier class >> check: anEntry into: aReport
  | version lines committed |
  version := anEntry version.
  lines := self linesByOrder: anEntry.
  committed := Dictionary new.
  (self cells: self orderType in: anEntry) do: [:pair | | name order own total listed stored state customer |
    name := pair first.
    order := pair last.
    own := lines at: name ifAbsent: [Dictionary new].
    total := self zero.
    own do: [:line | total := PBDecimalMath exactAdd: total
      to: (PBDecimalMath exactMultiply: (self field: 'quantity' of: line) by: (self field: 'price' of: line))].
    listed := Set new.
    stored := self field: 'lines' of: order.
    stored isNil ifFalse: [stored do: [:line | listed add: line pointer]].
    (listed size = own size and: [own keys allSatisfy: [:p | listed includes: p]]) ifFalse: [
      aReport addMismatch: { version. name. 'lines'. own size. listed size }].
    (self field: 'total' of: order) = total ifFalse: [
      aReport addMismatch: { version. name. 'total'. total. self field: 'total' of: order }].
    state := (self field: 'state' of: order) ifNil: ['open'].
    customer := self field: 'customer' of: order.
    (state ~= self cancelled and: [customer notNil]) ifTrue: [
      committed at: customer name put: (PBDecimalMath exactAdd: (committed at: customer name ifAbsent: [self zero]) to: total)]].
  (self cells: self customerType in: anEntry) do: [:pair | | name customer amount limit stored |
    name := pair first.
    customer := pair last.
    amount := committed at: name ifAbsent: [self zero].
    limit := self field: 'credit_limit' of: customer.
    (limit isNil or: [amount > limit]) ifTrue: [aReport addViolation: { version. name. amount. limit }].
    stored := self field: 'committed' of: customer.
    (stored isNil or: [(stored = amount) not]) ifTrue: [
      aReport addMismatch: { version. name. 'committed'. amount. stored }]].

"Walks aDatabase history (every committed version, newest first) and checks the credit rule and the maintained
 aggregates of each version against a recomputation from the order lines."
CreditHistoryVerifier class >> verify: aDatabase
  | report |
  report := CreditVerifierReport new.
  aDatabase history do: [:entry |
    report countVersion.
    self check: entry into: report].
  ^ report.

CreditHistoryVerifier class >> raw: aDatabase cell: aCell changes: anArray
  aDatabase run: [:t | | record out |
    record := t getMutable: aCell name.
    out := OrderedCollection new.
    record state keysAndValuesDo: [:name :value | out addLast: name -> value].
    anArray do: [:pair | | value at |
      value := (pair value isKindOf: BlockClosure) ifTrue: [pair value value: t] ifFalse: [pair value].
      at := 0.
      1 to: out size do: [:i | (at = 0 and: [(out at: i) key = pair key]) ifTrue: [at := i]].
      at = 0 ifTrue: [out addLast: pair key -> value] ifFalse: [out at: at put: pair key -> value]].
    t setMutable: aCell name value: (record _pbMigratedWithState: (PBFrozenDict withAssociations: out asArray))].
  ^ aDatabase history first version.

"=== the plan, the outcomes, the final state ========================================================================"

"One order of the plan: its number, its customer (index) and its lines { product index. quantity. price }."
Object subclass: #CreditPlannedOrder instanceVariableNames: 'number customer lines'.

CreditPlannedOrder class >> number: n customer: k lines: anArray
  ^ self basicNew setNumber: n customer: k lines: anArray.

CreditPlannedOrder >> setNumber: n customer: k lines: anArray
  number := n.
  customer := k.
  lines := anArray.

CreditPlannedOrder >> number ^ number.
CreditPlannedOrder >> customer ^ customer.
CreditPlannedOrder >> lines ^ lines.

CreditPlannedOrder >> total
  ^ lines inject: (Decimal fromString: '0') into: [:acc :line |
    PBDecimalMath exactAdd: acc to: (PBDecimalMath exactMultiply: (line at: 2) by: (line at: 3))].

CreditPlannedOrder >> printOn: aStream
  aStream nextPutAll: 'PlannedOrder(number='; print: number; nextPutAll: ', customer='; print: customer;
    nextPutAll: ', lines='; print: lines; nextPut: $).

"What happened to one planned order (rc6 Outcome): status 'committed', 'constraint' (refused by the credit rule),
 'conflict' (still conflicting after the last retry) or 'error' (anything else, with error); attempts counts the
 transactions run for it and conflicts those that ended in a conflict."
Object subclass: #CreditOutcome instanceVariableNames: 'status attempts conflicts error'.

CreditOutcome class >> status: aString attempts: a conflicts: c
  ^ self status: aString attempts: a conflicts: c error: ''.

CreditOutcome class >> status: aString attempts: a conflicts: c error: anError
  ^ self basicNew setStatus: aString attempts: a conflicts: c error: anError.

CreditOutcome >> setStatus: aString attempts: a conflicts: c error: anError
  status := aString.
  attempts := a.
  conflicts := c.
  error := anError.

CreditOutcome >> status ^ status.
CreditOutcome >> attempts ^ attempts.
CreditOutcome >> conflicts ^ conflicts.
CreditOutcome >> error ^ error.

"The final state as read from the database (rc6 FinalState): orders maps an order's number to { customer index.
 stored total }, committed a customer's index to its stored committed amount, versionsAdded the number of versions
 the orders' commits published."
Object subclass: #CreditFinalState instanceVariableNames: 'orders committed versionsAdded'.

CreditFinalState class >> orders: anOrders committed: aCommitted versionsAdded: n
  ^ self basicNew setOrders: anOrders committed: aCommitted versionsAdded: n.

CreditFinalState >> setOrders: anOrders committed: aCommitted versionsAdded: n
  orders := anOrders.
  committed := aCommitted.
  versionsAdded := n.

CreditFinalState >> orders ^ orders.
CreditFinalState >> committed ^ committed.
CreditFinalState >> versionsAdded ^ versionsAdded.
CreditFinalState >> versionsAdded: n versionsAdded := n.

"One commit attempt, in seconds (rc6 CommitTiming): its latency (around commit), its time under the root lock, the
 validation part of that, and the replay part (always 0: there is no replay; kept for rc6's schema)."
Object subclass: #CreditCommitTiming instanceVariableNames: 'latency underLock validate replay'.

CreditCommitTiming class >> latency: l underLock: u validate: v replay: r
  ^ self basicNew setLatency: l underLock: u validate: v replay: r.

CreditCommitTiming >> setLatency: l underLock: u validate: v replay: r
  latency := l.
  underLock := u.
  validate := v.
  replay := r.

CreditCommitTiming >> latency ^ latency.
CreditCommitTiming >> underLock ^ underLock.
CreditCommitTiming >> validate ^ validate.
CreditCommitTiming >> replay ^ replay.
CreditCommitTiming >> wait ^ latency - underLock.

CreditCommitTiming >> printOn: aStream
  aStream nextPutAll: 'CommitTiming(latency='; print: latency; nextPutAll: ', under_lock='; print: underLock;
    nextPutAll: ', validate='; print: validate; nextPutAll: ', replay='; print: replay; nextPut: $).

"=== the commit probe ==============================================================================================="

"Harness-only timing of the commit's stages (rc6 CommitProbe): the timed space and publisher below call it around the
 engine's own calls; it records durations, per transaction, and changes nothing else. take:latency: answers and
 forgets one transaction's totals."
Object subclass: #CreditCommitProbe instanceVariableNames: 'totals started'.

CreditCommitProbe class >> new
  ^ self basicNew setUp.

CreditCommitProbe >> setUp
  totals := Atom on: #().
  started := Atom on: nil.

CreditCommitProbe >> now
  ^ Time microsecondClockValue.

CreditCommitProbe >> add: aTransaction part: aSymbol seconds: aFloat
  totals swap: [:old | old copyWith: { aTransaction. aSymbol. aFloat }].

"The build of anEntry under the root lock (rc6 _build_root): aBlock's value; its duration goes to the transaction
 built (a group's leader builds other actors' transactions). A validation still open when the build ends (a full
 validation, which has no end step of its own) ends with it."
CreditCommitProbe >> build: anEntry during: aBlock
  | t0 answer tr |
  tr := anEntry transaction.
  tr isNil ifTrue: [^ aBlock value].
  t0 := self now.
  [answer := aBlock value] ensure: [| t1 |
    t1 := self now.
    self endValidationAt: t1.
    self add: tr part: #underLock seconds: (t1 - t0) / 1000000.0].
  ^ answer.

"A validation starts (a #delta or #full event traced with the space root held)."
CreditCommitProbe >> startValidationOf: aTransaction
  started swap: [:old | { aTransaction. self now }].

"The validation that started ends now (the delta check's verifyDelta step, or the end of the build)."
CreditCommitProbe >> endValidationAt: aClock
  | open |
  started swap: [:old | open := old. nil].
  open isNil ifFalse: [self add: open first part: #validate seconds: (aClock - open last) / 1000000.0].

CreditCommitProbe >> endValidation
  self endValidationAt: self now.

"The CreditCommitTiming of aTransaction's attempt, its totals forgotten."
CreditCommitProbe >> take: aTransaction latency: aFloat
  | mine under valid |
  totals swap: [:old | mine := old select: [:e | e first == aTransaction]. old reject: [:e | e first == aTransaction]].
  under := 0.0.
  valid := 0.0.
  mine do: [:e | (e at: 2) == #underLock ifTrue: [under := under + e last] ifFalse: [valid := valid + e last]].
  ^ CreditCommitTiming latency: aFloat underLock: under validate: valid replay: 0.0.

"A space whose commits the probe times (the standalone mode)."
PBObjectSpace subclass: #CreditTimedSpace instanceVariableNames: 'probe'.

CreditTimedSpace >> probe ^ probe.
CreditTimedSpace >> probe: aProbe probe := aProbe.

CreditTimedSpace >> _newRunner
  ^ PBRoundRunner space: self publisher: (CreditTimedPublisher space: self).

"An observer of the engine's events: the engine hands events to _traceCommit: only when isTracingCommits answers
 true (values phase 1, Task 6), so this space answers true; the inherited _traceCommit: still records nothing
 while the trace is off."
CreditTimedSpace >> isTracingCommits
  ^ true.

CreditTimedSpace >> _traceCommit: anEvent
  (probe notNil and: [(anEvent first == #delta or: [anEvent first == #full]) and: [PBRootHeld isHeld]])
    ifTrue: [probe startValidationOf: (anEvent at: 2)].
  ^ super _traceCommit: anEvent.

CreditTimedSpace >> _verifiesDelta
  | answer |
  answer := super _verifiesDelta.
  (probe notNil and: [PBRootHeld isHeld]) ifTrue: [probe endValidation].
  ^ answer.

PBPublisher subclass: #CreditTimedPublisher.

CreditTimedPublisher >> _build: anEntry on: aRecord stamp: aStampOrNil
  space probe isNil ifTrue: [^ super _build: anEntry on: aRecord stamp: aStampOrNil].
  ^ space probe build: anEntry during: [super _build: anEntry on: aRecord stamp: aStampOrNil].

"The same in the group mode (a filler first in every round, _group_mode.st)."
GroupModeSpace subclass: #CreditTimedGroupSpace instanceVariableNames: 'probe'.

CreditTimedGroupSpace >> probe ^ probe.
CreditTimedGroupSpace >> probe: aProbe probe := aProbe.

CreditTimedGroupSpace >> _publisherClass
  ^ CreditTimedGroupPublisher.

"An observer of the engine's events: the engine hands events to _traceCommit: only when isTracingCommits answers
 true (values phase 1, Task 6), so this space answers true; the inherited _traceCommit: still records nothing
 while the trace is off."
CreditTimedGroupSpace >> isTracingCommits
  ^ true.

CreditTimedGroupSpace >> _traceCommit: anEvent
  (probe notNil and: [(anEvent first == #delta or: [anEvent first == #full]) and: [PBRootHeld isHeld]])
    ifTrue: [probe startValidationOf: (anEvent at: 2)].
  ^ super _traceCommit: anEvent.

CreditTimedGroupSpace >> _verifiesDelta
  | answer |
  answer := super _verifiesDelta.
  (probe notNil and: [PBRootHeld isHeld]) ifTrue: [probe endValidation].
  ^ answer.

GroupModePublisher subclass: #CreditTimedGroupPublisher.

CreditTimedGroupPublisher >> _build: anEntry on: aRecord stamp: aStampOrNil
  space probe isNil ifTrue: [^ super _build: anEntry on: aRecord stamp: aStampOrNil].
  ^ space probe build: anEntry during: [super _build: anEntry on: aRecord stamp: aStampOrNil].

"=== the actors ===================================================================================================="

"One actor of the run (rc6 worker): places its orders in turn, each with Database run: and its retries, on its own
 thread; answers { { number. CreditOutcome }... } and its { CreditCommitTiming. committed } samples, or
 { #error. text } when something outside an order failed."
Object subclass: #CreditWorker.

CreditWorker >> place: anOrders experiment: anExperiment database: aDatabase world: aWorld retries: aCount
    credit: aCreditName reads: aReads probe: aProbe
  | outcomes timings |
  outcomes := OrderedCollection new.
  timings := OrderedCollection new.
  ^ [anOrders do: [:order |
      outcomes addLast: { order number. anExperiment place: aDatabase world: aWorld order: order retries: aCount
        credit: aCreditName reads: aReads probe: aProbe timings: timings }].
    { #ok. outcomes asArray. timings asArray }]
    on: Error do: [:e | e return: { #error. e class name , ': ' , (e messageText ifNil: ['']) }].

"=== the experiment ================================================================================================"

Object subclass: #CreditExperiment.

CreditExperiment class >> json
  ^ (Import from: 'json') JSON.

CreditExperiment class >> database ^ 'acme'.
CreditExperiment class >> creditRule ^ 'committed <= credit_limit'.
CreditExperiment class >> statuses ^ #('committed' 'constraint' 'conflict' 'error').
"The processes of other sessions that make a timing unpublishable (rc6 FOREIGN, a pgrep -af pattern)."
CreditExperiment class >> foreign ^ 'protost|protoST|pytest|benchmarks|rqlited'.
CreditExperiment class >> reads ^ #('none' 'credit-limit').
CreditExperiment class >> summaryFields
  ^ #('commits' 'attempts' 'conflicts' 'rejected_by_conflict' 'rejected_by_constraint' 'violations' 'orders_per_s'
    'commits_per_s' 'wall_s').

CreditExperiment >> zero
  ^ Decimal fromString: '0'.

"Python's str of a value in a problem's text: None, a Decimal's text, a list of Integers as [1, 2]."
CreditExperiment >> py: aValue
  aValue isNil ifTrue: [^ 'None'].
  aValue isString ifTrue: [^ aValue].
  (aValue isKindOf: SequenceableCollection) ifTrue: [| out |
    out := WriteStream on: String new.
    out nextPut: $[.
    aValue doWithIndex: [:each :i | i > 1 ifTrue: [out nextPutAll: ', ']. out nextPutAll: (self py: each)].
    out nextPut: $].
    ^ out contents].
  ^ aValue printString.

"aNumber with aPlaces digits after the point, as Python's format spec .<n>f writes it."
CreditExperiment >> fixed: aNumber places: aPlaces
  | scale n sign digits whole frac |
  scale := 10 raisedTo: aPlaces.
  n := (aNumber * scale) rounded.
  sign := n < 0 ifTrue: ['-'] ifFalse: [''].
  n := n abs.
  whole := n // scale.
  frac := (n \\ scale) printString.
  digits := (String new: aPlaces - frac size withAll: $0) , frac.
  ^ sign , whole printString , '.' , digits.

"Python's round(aNumber, aPlaces) of a Float."
CreditExperiment >> round: aNumber places: aPlaces
  | scale |
  scale := 10 raisedTo: aPlaces.
  ^ (aNumber * scale) rounded / scale asFloat.

"The plan (rc6 make_plan): { orders. limits }, from aSeed alone."
CreditExperiment >> makePlanOrders: anOrders customers: aCustomers products: aProducts seed: aSeed limitFraction: aFraction
  | rng plan limits |
  rng := SerialRandom seed: aSeed.
  plan := (1 to: anOrders) asArray collect: [:number | | customer lines |
    customer := rng randrange: aCustomers.
    lines := (1 to: (rng randint: 1 to: 3)) asArray collect: [:i |
      { rng randrange: aProducts. Decimal fromString: (rng randint: 1 to: 3) printString.
        Decimal fromString: (rng randint: 5 to: 50) printString }].
    CreditPlannedOrder number: number customer: customer lines: lines].
  limits := Dictionary new.
  0 to: aCustomers - 1 do: [:customer | | demand |
    demand := (plan select: [:o | o customer = customer]) inject: self zero into: [:acc :o | PBDecimalMath exactAdd: acc to: o total].
    limits at: customer put: (Decimal fromString: (PBDecimalMath exactMultiply: demand by: aFraction) asExactFraction floor printString)].
  ^ { plan. limits }.

"The problems found when the outcomes of aPlan are checked against aFinal (rc6 reconcile, its texts); empty when they
 reconcile. aCount is the retry budget of Database run: an order rejected by conflict ran aCount + 1 attempts, all
 conflicts; any other order ran one attempt after each conflict."
CreditExperiment >> reconcile: aPlan limits: aLimits outcomes: anOutcomes final: aFinal retries: aCount
  | problems planned committed numbers |
  problems := OrderedCollection new.
  planned := Dictionary new.
  aPlan do: [:o | planned at: o number put: o].
  ((anOutcomes keys reject: [:n | planned includesKey: n]) asArray sorted: [:a :b | a <= b]) do: [:n |
    problems addLast: 'order ' , n printString , ': an outcome for an order not in the plan'].
  aPlan do: [:order | | outcome |
    outcome := anOutcomes at: order number ifAbsent: [nil].
    outcome isNil
      ifTrue: [problems addLast: 'order ' , order number printString , ': no outcome']
      ifFalse: [
        ((CreditExperiment statuses includes: outcome status) not or: [outcome status = 'error']) ifTrue: [
          problems addLast: 'order ' , order number printString , ': ' , outcome status , ' ' , outcome error].
        outcome status = 'conflict'
          ifTrue: [(outcome attempts = (aCount + 1) and: [outcome conflicts = (aCount + 1)]) ifFalse: [
            problems addLast: 'order ' , order number printString , ': rejected by conflict after ' , outcome attempts printString
              , ' attempts (' , outcome conflicts printString , ' conflicts); the retries allow ' , (aCount + 1) printString]]
          ifFalse: [(outcome conflicts ~= (outcome attempts - 1) or: [outcome attempts < 1]) ifTrue: [
            problems addLast: 'order ' , order number printString , ': ' , outcome attempts printString , ' attempts with '
              , outcome conflicts printString , ' conflicts (each attempt but the last must have conflicted)']]]].
  committed := Set new.
  anOutcomes keysAndValuesDo: [:n :o | o status = 'committed' ifTrue: [committed add: n]].
  (committed size = aFinal orders size and: [committed allSatisfy: [:n | aFinal orders includesKey: n]]) ifFalse: [
    problems addLast: 'the committed orders ' , (self py: ((committed reject: [:n | aFinal orders includesKey: n]) asArray sorted: [:a :b | a <= b]))
      , ' are missing from the database, and the database holds orders '
      , (self py: ((aFinal orders keys reject: [:n | committed includes: n]) asArray sorted: [:a :b | a <= b])) , ' that did not commit'].
  numbers := ((committed select: [:n | (aFinal orders includesKey: n) and: [planned includesKey: n]]) asArray sorted: [:a :b | a <= b]).
  numbers do: [:n | | pair p |
    pair := aFinal orders at: n.
    p := planned at: n.
    (pair first = p customer and: [pair last = p total]) ifFalse: [
      problems addLast: 'order ' , n printString , ': customer ' , (self py: pair first) , ' and total ' , (self py: pair last)
        , ' in the database; planned customer ' , p customer printString , ', total ' , (self py: p total)]].
  (aLimits keys asArray sorted: [:a :b | a <= b]) do: [:customer | | limit expected stored |
    limit := aLimits at: customer.
    expected := self zero.
    committed do: [:n | ((planned includesKey: n) and: [(planned at: n) customer = customer]) ifTrue: [
      expected := PBDecimalMath exactAdd: expected to: (planned at: n) total]].
    stored := aFinal committed at: customer ifAbsent: [nil].
    (stored notNil and: [stored = expected]) ifFalse: [
      problems addLast: 'customer ' , customer printString , ': stored aggregate ' , (self py: stored)
        , ', sum of its committed orders ' , (self py: expected)].
    (stored notNil and: [stored > limit]) ifTrue: [
      problems addLast: 'customer ' , customer printString , ': committed ' , (self py: stored) , ' above its limit ' , (self py: limit)]].
  ((anOutcomes keys asArray sorted: [:a :b | a <= b])) do: [:n | | outcome order finalAmount limit |
    outcome := anOutcomes at: n.
    (outcome status = 'constraint' and: [planned includesKey: n]) ifTrue: [
      order := planned at: n.
      "Orders are only added, never cancelled, in this workload: what the customer had committed when the order was
       refused is at most its final amount, so a refusal needs final + total > limit."
      finalAmount := (aFinal committed at: order customer ifAbsent: [nil]) ifNil: [self zero].
      limit := aLimits at: order customer ifAbsent: [nil].
      (PBDecimalMath exactAdd: finalAmount to: order total) <= (limit ifNil: [self zero]) ifTrue: [
        problems addLast: 'order ' , n printString , ': refused by the credit rule, but ' , (self py: finalAmount)
          , ' committed + ' , (self py: order total) , ' fits the limit ' , (self py: limit)]]].
  aFinal versionsAdded = committed size ifFalse: [
    problems addLast: 'the orders'' commits published ' , aFinal versionsAdded printString , ' versions for '
      , committed size printString , ' committed orders'].
  ^ problems asArray.

"The problems of aSamples (CreditCommitTimings) taken over a window of aWall seconds (rc6 check_timings)."
CreditExperiment >> checkTimings: aSamples wall: aWall
  | problems occupied |
  problems := OrderedCollection new.
  aSamples doWithIndex: [:t :k | | i |
    i := (k - 1) printString.
    ({ t latency. t underLock. t validate. t replay } anySatisfy: [:x | x < 0]) ifTrue: [
      problems addLast: 'commit ' , i , ': a negative time ' , t printString].
    t underLock > t latency ifTrue: [
      problems addLast: 'commit ' , i , ': ' , (self fixed: t underLock places: 6) , ' s under the lock in a commit of '
        , (self fixed: t latency places: 6) , ' s'].
    t validate + t replay > t underLock ifTrue: [
      problems addLast: 'commit ' , i , ': validation ' , (self fixed: t validate places: 6) , ' s + replay '
        , (self fixed: t replay places: 6) , ' s exceed the ' , (self fixed: t underLock places: 6) , ' s under the lock']].
  occupied := aSamples inject: 0.0 into: [:acc :t | acc + t underLock].
  (aWall <= 0 or: [occupied > aWall]) ifTrue: [
    problems addLast: (self fixed: occupied places: 4) , ' s under the root lock in a window of ' , (self fixed: aWall places: 4)
      , ' s (the lock is held by one commit at a time)'].
  ^ problems asArray.

"=== the run ======================================================================================================="

"The world (rc6 _setup): { company. customers. products }, entity handles, made in one run:."
CreditExperiment >> setUp: aDatabase limits: aLimits products: aProducts
  ^ aDatabase run: [:t | | s company customers items |
    s := t semanticSession.
    company := (s create: 'acme.core.Company' with: { 'name' -> 'ACME' }) entity.
    customers := (aLimits keys asArray sorted: [:a :b | a <= b]) collect: [:k |
      (s create: 'acme.sales.Customer' with: { 'name' -> ('Customer ' , (self pad: k)). 'credit_limit' -> (aLimits at: k).
        'company' -> company }) entity].
    items := (0 to: aProducts - 1) asArray collect: [:p |
      (s create: 'acme.catalog.Product' with: { 'name' -> ('Product ' , (self pad: p)).
        'list_price' -> (Decimal fromString: '10'). 'company' -> company }) entity].
    { company. customers. items }].

"Python's f'{k:03d}'."
CreditExperiment >> pad: anInteger
  | s |
  s := anInteger printString.
  ^ (String new: (3 - s size max: 0) withAll: $0) , s.

"The order's semantic operations in aTransaction, without the commit (rc6 record_order): with reads 'credit-limit'
 the customer's credit_limit is read through the session first (the read is recorded whatever is done with it)."
CreditExperiment >> record: aTransaction world: aWorld order: anOrder reads: aReads
  | s customer created |
  s := aTransaction semanticSession.
  customer := (aWorld at: 2) at: anOrder customer + 1.
  aReads = 'credit-limit' ifTrue: [((PBEntityReader on: s) versionAt: customer name) credit_limit].
  created := s create: 'acme.sales.Order' with: { 'number' -> anOrder number.
    'date' -> (CalendarDate year: 2026 month: 7 day: 1 + (anOrder number \\ 28)).
    'company' -> (aWorld at: 1). 'customer' -> customer }.
  anOrder lines do: [:line |
    created add_line: ((aWorld at: 3) at: line first + 1) quantity: (line at: 2) price: (line at: 3)].
  ^ created.

"Places anOrder with Database run: (rc6 _place); each commit attempt is timed inside the block (aTimings)."
CreditExperiment >> place: aDatabase world: aWorld order: anOrder retries: aCount credit: aCreditName reads: aReads
    probe: aProbe timings: aTimings
  | attempts conflicts status error |
  attempts := 0.
  conflicts := 0.
  status := 'committed'.
  error := ''.
  [aDatabase run: [:tr |
     attempts := attempts + 1.
     [| start ok |
      self record: tr world: aWorld order: anOrder reads: aReads.
      start := Time microsecondClockValue.
      ok := false.
      [tr commit. ok := true] ensure: [
        aTimings addLast: { aProbe take: tr latency: (Time microsecondClockValue - start) / 1000000.0. ok }].
      ok]
       on: PBConflictError do: [:e | conflicts := conflicts + 1. e pass]] retries: aCount]
    on: Error do: [:e |
      (e isKindOf: PBConstraintError)
        ifTrue: [e constraint = aCreditName
          ifTrue: [status := 'constraint'. error := '']
          ifFalse: [status := 'error'. error := e class name , '(' , e messageText printString , ')']]
        ifFalse: [(e isKindOf: PBConflictError)
          ifTrue: [status := 'conflict'. error := '']
          ifFalse: [
            "Reported as an error outcome: reconcile fails the run."
            status := 'error'. error := e class name , '(' , (e messageText ifNil: ['']) printString , ')']].
      e return: nil].
  ^ CreditOutcome status: status attempts: attempts conflicts: conflicts error: error.

"The orders and aggregates of the current version, read raw (cell records), and nothing else (rc6 _final_state)."
CreditExperiment >> finalState: aDatabase world: aWorld
  | index tr orders committed |
  index := Dictionary new.
  (aWorld at: 2) doWithIndex: [:c :k | index at: c name put: k - 1].
  tr := aDatabase newTransaction.
  orders := Dictionary new.
  committed := Dictionary new.
  [tr mutableNames do: [:name | | record |
     record := tr getMutable: name.
     (name beginsWith: 'acme.sales.Order#') ifTrue: [
       orders at: (CreditHistoryVerifier field: 'number' of: record)
         put: { index at: (CreditHistoryVerifier field: 'customer' of: record) name ifAbsent: [nil].
           CreditHistoryVerifier field: 'total' of: record }].
     (name beginsWith: 'acme.sales.Customer#') ifTrue: [
       committed at: (index at: name) put: (CreditHistoryVerifier field: 'committed' of: record)]]]
    ensure: [tr abort].
  ^ CreditFinalState orders: orders committed: committed versionsAdded: 0.

"The verifier the run calls (a seam: rc6's tests monkeypatch verify_history)."
CreditExperiment >> verifyHistory: aDatabase
  ^ CreditHistoryVerifier verify: aDatabase.

"rc6 latency_ms: { p50. p95 } of aLatencies (seconds) in milliseconds; with fewer than 20 the tail is max."
CreditExperiment >> latencyMs: aLatencies
  | ordered n median out |
  out := Dictionary new.
  aLatencies isEmpty ifTrue: [^ out at: 'p50' put: 0.0; at: 'max' put: 0.0; yourself].
  ordered := aLatencies asArray sorted: [:a :b | a <= b].
  n := ordered size.
  median := n odd ifTrue: [ordered at: n // 2 + 1] ifFalse: [((ordered at: n // 2) + (ordered at: n // 2 + 1)) / 2].
  out at: 'p50' put: (self round: median * 1000 places: 2).
  n >= 20
    ifTrue: [out at: 'p95' put: (self round: (ordered at: ((95 * n / 100) ceiling max: 1)) * 1000 places: 2)]
    ifFalse: [out at: 'max' put: (self round: ordered last * 1000 places: 2)].
  ^ out.

CreditExperiment >> output: aCommand arguments: anArray
  ^ [(OSProcess run: aCommand arguments: anArray) output] on: Error do: [:e | e return: ''].

"The position of the last aCharacter in aString, 0 when it holds none."
CreditExperiment >> lastIndexOf: aCharacter in: aString
  aString size to: 1 by: -1 do: [:i | (aString at: i) = aCharacter ifTrue: [^ i]].
  ^ 0.

"This process and its ancestors (cat's parent is this process)."
CreditExperiment >> ownProcesses
  | mine pid |
  mine := Set new.
  pid := ((self output: 'cat' arguments: #('/proc/self/stat')) substrings: ' ') at: 4 ifAbsent: ['1'].
  [pid notNil and: [pid ~= '1' and: [pid ~= '0']]] whileTrue: [| stat |
    mine add: pid.
    stat := self output: 'cat' arguments: { '/proc/' , pid , '/stat' }.
    pid := stat isEmpty ifTrue: [nil] ifFalse: [((stat copyFrom: (self lastIndexOf: $) in: stat) + 1 to: stat size) substrings: ' ')
      at: 2 ifAbsent: [nil]]].
  ^ mine.

"rc6 stray_processes: the processes matching aPattern other than this one and its ancestors (pgrep -af)."
CreditExperiment >> strayProcesses: aPattern
  | mine lines |
  mine := self ownProcesses.
  lines := (self output: 'pgrep' arguments: { '-af'. aPattern }) lines.
  ^ (lines reject: [:line | line isEmpty or: [(mine includes: (line substrings: ' ') first) or: [line includesSubstring: 'pgrep']]]) asArray.

"rc6 stray_check: the stray processes, when, and the free space of aDirectory."
CreditExperiment >> strayCheck: aDirectory
  | free |
  free := ((self output: 'df' arguments: { '-B1'. '--output=avail'. aDirectory }) lines collect: [:l | l trimSeparators])
    detect: [:l | l notEmpty and: [l allSatisfy: [:ch | ch isDigit]]] ifNone: [nil].
  ^ Dictionary new
    at: 'stray_processes' put: (self strayProcesses: 'rqlited|cluster_peer|benchmarks|pytest');
    at: 'checked_at' put: DateTime nowUTC printString;
    at: 'workdir_free_bytes' put: (free isNil ifTrue: [nil] ifFalse: [free asNumber]); yourself.

CreditExperiment >> loadAverage
  ^ (((self output: 'cat' arguments: #('/proc/loadavg')) substrings: ' ') first: 3) asArray collect: [:x | x asNumber].

"rc6 _git_revision: the measured tree's commit and whether it is clean (tracked files)."
CreditExperiment >> gitRevision
  | rev dirty |
  rev := (self output: 'git' arguments: #('rev-parse' '--short' 'HEAD')) trimSeparators.
  rev isEmpty ifTrue: [^ Dictionary new at: 'commit' put: nil; at: 'dirty' put: nil; at: 'clean' put: false;
    at: 'source' put: 'git unavailable'; yourself].
  dirty := (self output: 'git' arguments: #('status' '--porcelain' '--untracked-files=no')) trimSeparators notEmpty.
  ^ Dictionary new at: 'commit' put: rev; at: 'dirty' put: dirty; at: 'clean' put: dirty not; at: 'source' put: 'git work tree';
    yourself.

"The machine and the runtime of the run (rc6 environment)."
CreditExperiment >> environment: aDirectory
  ^ Dictionary new
    at: 'timestamp' put: DateTime nowUTC printString;
    at: 'cpu_count' put: (self output: 'nproc' arguments: #()) trimSeparators asNumber;
    at: 'platform' put: (self output: 'uname' arguments: #('-srm')) trimSeparators;
    at: 'interpreter' put: ((Smalltalk getenv: 'PROTOST') ifNil: ['protost']);
    at: 'protobase' put: 'protoBaseST';
    at: 'workdir' put: aDirectory; yourself.

"The space of the run, by its commit path; { space. a block that closes it }."
CreditExperiment >> openSpace: aKind in: aDirectory probe: aProbe
  | path space kit |
  path := (aDirectory , '/space') asFileReference ensureCreateDirectory pathString.
  aKind = 'group' ifTrue: [
    space := CreditTimedGroupSpace storage: (PBFileStorage path: path).
    space probe: aProbe.
    space newDatabase: 'filler'.
    ^ { space. [space close] }].
  aKind = 'cluster' ifTrue: [
    kit := CommitKit ids: #('n0' 'n1' 'n2') dir: path asFileReference options: CommitKit heldClockOptions.
    kit openAll.
    ^ { kit space: 'n0'. [kit shutdown] }].
  space := CreditTimedSpace storage: (PBFileStorage path: path).
  space probe: aProbe.
  ^ { space. [space close] }.

"One run of the experiment with the settings anArgs (a Dictionary of the parsed arguments); the result as a
 Dictionary ready for JSON (rc6 run)."
CreditExperiment >> run: anArgs
  | dir check pair plan limits probe credit space closer db world before futures answers wall outcomes final report
    verifyStart verifyS problems tally samples attemptTimings commits attempts timingProblems occupancy source settings
    result threads |
  dir := anArgs at: 'workdir'.
  dir asFileReference ensureCreateDirectory.
  check := self strayCheck: dir.
  "The machine is shared: record the load and every test, benchmark or protoST process of another session."
  check at: 'load_average' put: self loadAverage.
  check at: 'foreign_processes' put: (self strayProcesses: CreditExperiment foreign).
  pair := self makePlanOrders: (anArgs at: 'orders') customers: (anArgs at: 'customers') products: (anArgs at: 'products')
    seed: (anArgs at: 'seed') limitFraction: (anArgs at: 'limit_fraction').
  plan := pair first.
  limits := pair last.
  probe := CreditCommitProbe new.
  credit := PBExpressionText invariantNameOf: (PBExpressionText parse: CreditExperiment creditRule).
  pair := self openSpace: (anArgs at: 'space') in: dir probe: probe.
  space := pair first.
  closer := pair last.
  threads := anArgs at: 'threads'.
  [db := space newDatabase: CreditExperiment database.
   db run: [:t | t installModule: 'acme_sales'].
   world := self setUp: db limits: limits products: (anArgs at: 'products').
   before := db history size.
   wall := Time microsecondClockValue.
   futures := (1 to: threads) asArray collect: [:t | | mine |
     mine := (1 to: plan size) asArray select: [:i | (i - 1) \\ threads = (t - 1)].
     CreditWorker new asActor place: (mine collect: [:i | plan at: i]) experiment: self database: db world: world
       retries: (anArgs at: 'retries') credit: credit reads: (anArgs at: 'reads') probe: probe].
   answers := futures collect: [:f | [f waitWithin: ((anArgs at: 'timeout') * 1000) rounded]
     on: TimeoutError do: [:e | e return: { #error. 'the actors did not finish in time' }]].
   wall := (Time microsecondClockValue - wall) / 1000000.0.
   (answers detect: [:a | a first == #error] ifNone: [nil]) ifNotNil: [:a | ^ Error signal: a last].
   outcomes := Dictionary new.
   answers do: [:a | (a at: 2) do: [:p | outcomes at: p first put: p last]].
   samples := OrderedCollection new.
   answers do: [:a | samples addAll: (a at: 3)].
   final := self finalState: db world: world.
   final versionsAdded: db history size - before.
   verifyStart := Time microsecondClockValue.
   report := self verifyHistory: db.
   verifyS := (Time microsecondClockValue - verifyStart) / 1000000.0.
   (anArgs at: 'dump') isNil ifFalse: [PBNotation dumpSpace: space to: (anArgs at: 'dump')]]
    ensure: [closer value].
  problems := self reconcile: plan limits: limits outcomes: outcomes final: final retries: (anArgs at: 'retries').
  tally := Dictionary new.
  CreditExperiment statuses do: [:s | tally at: s put: (outcomes values count: [:o | o status = s])].
  attemptTimings := samples collect: [:s | s first].
  commits := (samples select: [:s | s last]) collect: [:s | s first latency].
  attempts := attemptTimings collect: [:t | t latency].
  timingProblems := self checkTimings: attemptTimings asArray wall: wall.
  occupancy := wall > 0 ifTrue: [(attemptTimings inject: 0.0 into: [:acc :t | acc + t underLock]) / wall] ifFalse: [nil].
  source := self gitRevision.
  settings := Dictionary new.
  #('mode' 'threads' 'orders' 'customers' 'products' 'seed' 'retries' 'limit_fraction' 'storage' 'durability' 'reads' 'space')
    do: [:k | settings at: k put: (self plain: (anArgs at: k))].
  result := Dictionary new.
  result at: 'experiment' put: 'semantic credit: direct mode';
    at: 'commit' put: (source at: 'commit'); at: 'clean' put: (source at: 'clean') == true; at: 'source' put: source;
    at: 'mode' put: (anArgs at: 'mode'); at: 'gil' put: false.
  settings keysAndValuesDo: [:k :v | k = 'mode' ifFalse: [result at: k put: v]].
  result at: 'settings' put: settings.
  result at: 'limits' put: (self stringKeys: limits).
  result at: 'demand' put: (plan inject: self zero into: [:acc :o | PBDecimalMath exactAdd: acc to: o total]) printString.
  result at: 'attempts' put: (outcomes values inject: 0 into: [:acc :o | acc + o attempts]);
    at: 'commits' put: (tally at: 'committed');
    at: 'conflicts' put: (outcomes values inject: 0 into: [:acc :o | acc + o conflicts]);
    at: 'rejected_by_conflict' put: (tally at: 'conflict');
    at: 'rejected_by_constraint' put: (tally at: 'constraint');
    at: 'errors' put: (tally at: 'error');
    at: 'error_samples' put: (((outcomes values select: [:o | o status = 'error']) collect: [:o | o error]) asSet asArray
      sorted: [:a :b | a <= b]) asArray;
    at: 'violations' put: report violations size.
  result at: 'verifier' put: (Dictionary new
    at: 'versions' put: report versions; at: 'seconds' put: (self round: verifyS places: 3);
    at: 'violations' put: (report violations asArray collect: [:v | v collect: [:x | self py: x]]);
    at: 'aggregate_mismatches' put: (report aggregateMismatches asArray collect: [:m | m collect: [:x | self py: x]]); yourself).
  result at: 'commit_latency_ms' put: (self latencyMs: commits);
    at: 'commit_attempt_latency_ms' put: (self latencyMs: attempts).
  result at: 'timings' put: (Dictionary new
    at: 'samples' put: attemptTimings size;
    at: 'commits_not_reached' put: (result at: 'attempts') - attemptTimings size;
    at: 'under_lock_ms' put: (self latencyMs: (attemptTimings collect: [:t | t underLock]));
    at: 'wait_ms' put: (self latencyMs: (attemptTimings collect: [:t | t wait]));
    at: 'validate_ms' put: (self latencyMs: (attemptTimings collect: [:t | t validate]));
    at: 'replay_ms' put: (self latencyMs: (attemptTimings collect: [:t | t replay]));
    at: 'lock_occupancy' put: (occupancy isNil ifTrue: [nil] ifFalse: [self round: occupancy places: 4]);
    at: 'what' put: 'per commit attempt: under_lock = the publisher''s build of the entry (PBPublisher >> _build:on:stamp:); '
      , 'validate = the delta check in it, from its start to its verifyDelta step; replay = 0 (there is no replay); '
      , 'wait = latency - under_lock; lock_occupancy = sum(under_lock) / wall_s; 0 in the cluster mode (not timed)';
    yourself).
  result at: 'timing_checks' put: timingProblems;
    at: 'wall_s' put: (self round: wall places: 4);
    at: 'commits_per_s' put: (wall > 0 ifTrue: [self round: (tally at: 'committed') / wall places: 2] ifFalse: [nil]);
    at: 'orders_per_s' put: (wall > 0 ifTrue: [self round: plan size / wall places: 2] ifFalse: [nil]);
    at: 'versions_added' put: final versionsAdded;
    at: 'reconciliation' put: problems;
    at: 'verified' put: (problems isEmpty and: [timingProblems isEmpty and: [report ok]]);
    at: 'environment' put: (self environment: dir);
    at: 'check' put: check.
  "protoBaseST's addition: what rc6's reconciliation needs to check this run from the Python side
   (tests/interop/semantic_history_crossed.sh): the plan, the outcomes, the customers' cells and the history size
   before the orders."
  result at: 'ledger' put: (Dictionary new
    at: 'plan' put: (plan collect: [:o | { o number. o customer. o lines collect: [:l | { l first. (l at: 2) printString. (l at: 3) printString }] }]);
    at: 'outcomes' put: (self outcomesJson: outcomes);
    at: 'customers' put: ((world at: 2) collect: [:h | h name]);
    at: 'versions_before' put: before;
    yourself).
  ^ result.

CreditExperiment >> outcomesJson: anOutcomes
  | out |
  out := Dictionary new.
  anOutcomes keysAndValuesDo: [:n :o | out at: n printString put: (Dictionary new at: 'status' put: o status;
    at: 'attempts' put: o attempts; at: 'conflicts' put: o conflicts; at: 'error' put: o error; yourself)].
  ^ out.

"A setting as JSON takes it: a Decimal as its text."
CreditExperiment >> plain: aValue
  (aValue isKindOf: Decimal) ifTrue: [^ aValue printString].
  ^ aValue.

CreditExperiment >> stringKeys: aDictionary
  | out |
  out := Dictionary new.
  aDictionary keysAndValuesDo: [:k :v | out at: k printString put: v printString].
  ^ out.

"The run's self-report, as printed (rc6 report_lines)."
CreditExperiment >> reportLines: aResult
  | lat tail lines t |
  lat := aResult at: 'commit_latency_ms'.
  tail := (lat includesKey: 'p95') ifTrue: ['p95 ' , (lat at: 'p95') printString] ifFalse: ['max ' , (lat at: 'max') printString].
  t := aResult at: 'timings'.
  lines := OrderedCollection new.
  lines addLast: 'credit experiment at ' , (self py: (aResult at: 'commit')) , ' (clean: ' , ((aResult at: 'clean') ifTrue: ['True'] ifFalse: ['False'])
    , '), mode ' , (aResult at: 'mode') , ', gil=0, ' , (aResult at: 'threads') printString , ' threads, '
    , (aResult at: 'customers') printString , ' customers, ' , (aResult at: 'products') printString , ' products, seed '
    , (aResult at: 'seed') printString , ', reads ' , (aResult at: 'reads') , ', storage ' , (aResult at: 'storage')
    , ', space ' , (aResult at: 'space').
  lines addLast: (aResult at: 'orders') printString , ' orders: ' , (aResult at: 'attempts') printString , ' attempts, '
    , (aResult at: 'commits') printString , ' committed, ' , (aResult at: 'conflicts') printString , ' conflicts (retries), '
    , (aResult at: 'rejected_by_conflict') printString , ' rejected by conflict, ' , (aResult at: 'rejected_by_constraint') printString
    , ' rejected by constraint, ' , (aResult at: 'errors') printString , ' errors'.
  lines addLast: 'commit latency p50 ' , (lat at: 'p50') printString , ' ms, ' , tail , ' ms; ' , (self py: (aResult at: 'commits_per_s'))
    , ' commits/s over ' , (aResult at: 'wall_s') printString , ' s'.
  lines addLast: 'commit stages (p50): ' , ((t at: 'under_lock_ms') at: 'p50') printString , ' ms under the root lock (validation '
    , ((t at: 'validate_ms') at: 'p50') printString , ', replay ' , ((t at: 'replay_ms') at: 'p50') printString , '), wait '
    , ((t at: 'wait_ms') at: 'p50') printString , ' ms; lock occupancy ' , (self py: (t at: 'lock_occupancy')).
  lines addLast: 'history verifier: ' , ((aResult at: 'verifier') at: 'versions') printString , ' versions, '
    , (aResult at: 'violations') printString , ' violations, ' , ((aResult at: 'verifier') at: 'aggregate_mismatches') size printString
    , ' aggregate mismatches'.
  (aResult at: 'verified')
    ifTrue: [lines addLast: 'verified: every order''s outcome reconciles with the final state and the history']
    ifFalse: [
      lines addLast: 'NOT verified:'.
      (aResult at: 'reconciliation') do: [:p | lines addLast: '   ' , p].
      ((aResult at: 'timing_checks') first: ((aResult at: 'timing_checks') size min: 10)) do: [:p | lines addLast: '   timing: ' , p].
      (((aResult at: 'verifier') at: 'violations') first: (((aResult at: 'verifier') at: 'violations') size min: 10)) do: [:v |
        lines addLast: '   violation ' , (self py: v)].
      (((aResult at: 'verifier') at: 'aggregate_mismatches') first: (((aResult at: 'verifier') at: 'aggregate_mismatches') size min: 10))
        do: [:m | lines addLast: '   mismatch ' , (self py: m)]].
  ^ lines asArray.

"=== summaries ====================================================================================================="

CreditExperiment >> spread: aValues
  | ordered n median |
  ordered := aValues asArray sorted: [:a :b | a <= b].
  n := ordered size.
  median := n odd ifTrue: [ordered at: n // 2 + 1] ifFalse: [((ordered at: n // 2) + (ordered at: n // 2 + 1)) / 2].
  ^ Dictionary new at: 'median' put: median; at: 'min' put: ordered first; at: 'max' put: ordered last; yourself.

"Per cell (mode and GIL mode): the number of runs, of verified runs, and the median and range of each figure over the
 verified runs only (an unverified run is counted, never averaged in; rc6 summarize)."
CreditExperiment >> summarize: aPaths
  | every byCell cells measured |
  every := aPaths collect: [:p | CreditExperiment json parse: p asFileReference contents].
  byCell := Dictionary new.
  every do: [:r | | label |
    label := (r at: 'mode') , ' gil=' , ((r at: 'gil') == true ifTrue: ['1'] ifFalse: ['0']).
    (byCell at: label ifAbsentPut: [OrderedCollection new]) addLast: r].
  cells := Dictionary new.
  byCell keysAndValuesDo: [:label :results | | good cell |
    good := results select: [:r | (r at: 'verified' ifAbsent: [false]) == true].
    cell := Dictionary new at: 'runs' put: results size; at: 'verified_runs' put: good size; yourself.
    good notEmpty ifTrue: [
      CreditExperiment summaryFields do: [:name | | values |
        values := (good collect: [:r | r at: name ifAbsent: [nil]]) reject: [:v | v isNil].
        values notEmpty ifTrue: [cell at: name put: (self spread: values)]].
      #('p50' 'p95') do: [:key | | values |
        values := (good select: [:r | (r at: 'commit_latency_ms') includesKey: key]) collect: [:r | (r at: 'commit_latency_ms') at: key].
        values notEmpty ifTrue: [cell at: 'commit_latency_' , key , '_ms' put: (self spread: values)]]].
    cells at: label put: cell].
  measured := ((every collect: [:r | r at: 'commit']) asSet asArray) sorted: [:a :b | a <= b].
  ^ Dictionary new
    at: 'cells' put: cells;
    at: 'files' put: (aPaths collect: [:p | p copyFrom: (self lastIndexOf: $/ in: p) + 1 to: p size]) asArray;
    at: 'commits_measured' put: measured asArray;
    at: 'all_clean' put: (every allSatisfy: [:r | (r at: 'clean') == true]); yourself.

"=== the command line =============================================================================================="

CreditExperiment >> usage
  ^ 'usage: protost credit_experiment.st --mode direct --threads N --orders M --customers K --seed S '
    , '[--reads none|credit-limit] [--space standalone|group|cluster] --workdir DIR --out FILE | --summarize FILE... --out SUMMARY'.

"The parsed arguments (rc6 parse_args): a Dictionary, or a String, the usage error."
CreditExperiment >> parseArguments: anArray
  | args i ints |
  args := Dictionary new.
  args at: 'mode' put: nil; at: 'threads' put: 8; at: 'orders' put: 400; at: 'customers' put: 8; at: 'products' put: 4;
    at: 'seed' put: 1; at: 'retries' put: 10; at: 'limit_fraction' put: (Decimal fromString: '0.75'); at: 'reads' put: 'none';
    at: 'storage' put: 'file'; at: 'durability' put: 'none'; at: 'timeout' put: 1800; at: 'workdir' put: nil; at: 'out' put: nil;
    at: 'summarize' put: nil; at: 'space' put: 'standalone'; at: 'dump' put: nil.
  ints := #('threads' 'orders' 'customers' 'products' 'seed' 'retries' 'timeout').
  i := 1.
  [i <= anArray size] whileTrue: [| option name value |
    option := anArray at: i.
    (option beginsWith: '--') ifFalse: [^ 'unrecognized arguments: ' , option].
    name := (option copyFrom: 3 to: option size) copyReplaceAll: '-' with: '_'.
    name = 'summarize'
      ifTrue: [| files |
        files := OrderedCollection new.
        i := i + 1.
        [i <= anArray size and: [((anArray at: i) beginsWith: '--') not]] whileTrue: [files addLast: (anArray at: i). i := i + 1].
        files isEmpty ifTrue: [^ 'argument --summarize: expected at least one argument'].
        args at: 'summarize' put: files asArray]
      ifFalse: [
        (args includesKey: name) ifFalse: [^ 'unrecognized arguments: ' , option].
        i + 1 > anArray size ifTrue: [^ 'argument ' , option , ': expected one argument'].
        value := anArray at: i + 1.
        (ints includes: name) ifTrue: [
          (value notEmpty and: [value allSatisfy: [:ch | ch isDigit or: [ch = $-]]]) ifFalse: [
            ^ 'argument ' , option , ': invalid int value: ''' , value , ''''].
          value := value asNumber].
        name = 'limit_fraction' ifTrue: [value := Decimal fromString: value].
        name = 'mode' ifTrue: [value = 'direct' ifFalse: [^ 'argument --mode: invalid choice: ''' , value , ''' (choose from ''direct'')']].
        name = 'reads' ifTrue: [(CreditExperiment reads includes: value) ifFalse: [
          ^ 'argument --reads: invalid choice: ''' , value , ''' (choose from ''none'', ''credit-limit'')']].
        name = 'storage' ifTrue: [value = 'file' ifFalse: [
          ^ 'argument --storage: invalid choice: ''' , value , ''' (protoBaseST has file storage only: choose ''file'')']].
        name = 'durability' ifTrue: [(#('none' 'flush' 'fsync') includes: value) ifFalse: [
          ^ 'argument --durability: invalid choice: ''' , value , ''' (choose from ''none'', ''flush'', ''fsync'')']].
        name = 'space' ifTrue: [(#('standalone' 'group' 'cluster') includes: value) ifFalse: [
          ^ 'argument --space: invalid choice: ''' , value , ''' (choose from ''standalone'', ''group'', ''cluster'')']].
        args at: name put: value.
        i := i + 2]].
  (args at: 'out') isNil ifTrue: [^ 'the following arguments are required: --out'].
  (args at: 'summarize') isNil ifTrue: [
    ((args at: 'mode') isNil or: [(args at: 'workdir') isNil]) ifTrue: [^ '--mode and --workdir are required to run the experiment'].
    (args at: 'workdir') asFileReference exists ifTrue: [^ (args at: 'workdir') , ' exists; choose a new directory'].
    (((args at: 'threads') min: ((args at: 'orders') min: ((args at: 'customers') min: (args at: 'products')))) < 1
      or: [(args at: 'retries') < 0]) ifTrue: [^ 'threads, orders, customers and products must be positive, retries non-negative']].
  ^ args.

"rc6 main: the exit status (0 verified, 1 not verified, 2 a usage error, as argparse's SystemExit); the result JSON
 written to --out, the self-report printed on aStream."
CreditExperiment >> main: anArray printingOn: aStream
  | args result |
  args := self parseArguments: anArray.
  args isString ifTrue: [
    aStream nextPutAll: self usage; nextPutAll: String lf; nextPutAll: 'credit_experiment: error: ' , args; nextPutAll: String lf.
    ^ 2].
  (args at: 'summarize') notNil ifTrue: [| summary |
    summary := self summarize: (args at: 'summarize').
    (args at: 'out') asFileReference contents: (CreditExperiment json stringify: summary).
    aStream nextPutAll: (CreditExperiment json stringify: (summary at: 'cells')); nextPutAll: String lf.
    ^ 0].
  result := self run: args.
  (args at: 'out') asFileReference contents: (CreditExperiment json stringify: result).
  (self reportLines: result) do: [:line | aStream nextPutAll: line; nextPutAll: String lf].
  ^ (result at: 'verified') ifTrue: [0] ifFalse: [1].

CreditExperiment >> main: anArray
  | stream status |
  stream := WriteStream on: String new.
  status := self main: anArray printingOn: stream.
  stream contents displayString displayNl.
  ^ status.

"=== the spaces of the crossed half ================================================================================"

"The spaces tests/interop/semantic_history_crossed.sh gives rc6 (tests/interop/_st_history_spaces.st writes them):
 the five fixture histories of semantic_history_verifier.st (a planted violation, an aggregate mismatch, a clean
 history, an order dropped from the customer's orders, a line dropped from the order's lines), each with its report
 as this port's verifier answers it, and the experiment run in each commit path, its result JSON with the ledger
 rc6's reconciliation reads."
Object subclass: #CreditHistorySpaces.

CreditHistorySpaces class >> dec: aText
  ^ Decimal fromString: aText.

"rc6 _world: a company, one customer (limit aLimit), one product and one order of 50 (one line, 5 x 10); the handles."
CreditHistorySpaces class >> world: aDatabase limit: aLimit
  ^ aDatabase run: [:t | | ss co cu pr or |
    ss := t semanticSession.
    co := ss create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
    cu := ss create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> (self dec: aLimit). 'company' -> co }.
    pr := ss create: 'acme.catalog.Product' with: { 'name' -> 'widget'. 'list_price' -> (self dec: '10'). 'company' -> co }.
    or := ss create: 'acme.sales.Order' with: { 'number' -> 1. 'company' -> co. 'customer' -> cu }.
    or add_line: pr quantity: (self dec: '5') price: (self dec: '10').
    { co entity. cu entity. pr entity. or entity }].

"The histories, by name: a block that writes one into a database holding acme_sales."
CreditHistorySpaces class >> histories
  ^ {
    'planted-violation' -> [:db | | w |
      w := self world: db limit: '100'.
      CreditHistoryVerifier raw: db cell: (w at: 2) changes: { 'credit_limit' -> (self dec: '10') }.
      CreditHistoryVerifier raw: db cell: (w at: 2) changes: { 'credit_limit' -> (self dec: '100') }].
    'aggregate-mismatch' -> [:db | | w |
      w := self world: db limit: '100'.
      CreditHistoryVerifier raw: db cell: (w at: 2) changes: { 'committed' -> (self dec: '999') }.
      CreditHistoryVerifier raw: db cell: (w at: 4) changes: { 'total' -> (self dec: '7') }].
    'clean-history' -> [:db | | w |
      w := self world: db limit: '100'.
      db run: [:t | | o |
        o := t semanticSession create: 'acme.sales.Order' with: { 'number' -> 2. 'company' -> (w at: 1). 'customer' -> (w at: 2) }.
        o add_line: (w at: 3) quantity: (self dec: '3') price: (self dec: '10')].
      db run: [:t | t semanticSession update: (w at: 4) with: { 'state' -> 'cancelled' }]].
    'orders-dropped' -> [:db | | w |
      w := self world: db limit: '100'.
      CreditHistoryVerifier raw: db cell: (w at: 2) changes: { 'orders' -> [:t | t newSet]. 'committed' -> (self dec: '0') }].
    'lines-dropped' -> [:db | | w |
      w := self world: db limit: '100'.
      CreditHistoryVerifier raw: db cell: (w at: 4) changes: { 'lines' -> [:t | t newList] }] }.

"A report as JSON writes it: { versions. violations. aggregate_mismatches }, each value as Python's str writes it."
CreditHistorySpaces class >> reportJson: aReport
  | e |
  e := CreditExperiment new.
  ^ Dictionary new
    at: 'versions' put: aReport versions;
    at: 'violations' put: (aReport violations asArray collect: [:v | v collect: [:x | e py: x]]);
    at: 'aggregate_mismatches' put: (aReport aggregateMismatches asArray collect: [:m | m collect: [:x | e py: x]]);
    yourself.

"Writes every history into aDirectory/<name> (a file space with the database acme, acme_sales installed) and its
 report into aDirectory/<name>.st-report.json; answers the names."
CreditHistorySpaces class >> writeHistoriesInto: aDirectory
  ^ self histories collect: [:pair | | space db report |
    space := PBObjectSpace storage: (PBFileStorage path: (aDirectory , '/' , pair key) asFileReference ensureCreateDirectory pathString).
    [db := space newDatabase: CreditExperiment database.
     db run: [:t | t installModule: 'acme_sales'].
     pair value value: db.
     report := CreditHistoryVerifier verify: db]
      ensure: [space close].
    (aDirectory , '/' , pair key , '.st-report.json') asFileReference
      contents: (CreditExperiment json stringify: (self reportJson: report)).
    pair key].
