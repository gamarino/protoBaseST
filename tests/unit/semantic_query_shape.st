"EXPECT: ok 27"
"The semantic query engine: origins, where, select, of_type, order_by, limit and the planner translation (plan
 phase 3, Task 14a). Three parts.

 Over spaces rc6's own tests built (the Task 14a rows of semantic_checklist.tsv, declarations_checklist.tsv,
 migrations_checklist.tsv, statements_checklist.tsv and agent_checklist.tsv): ../interop/_rc6_entity_reads.sh record
 OUT query runs those rc6 test functions with the rc6 venv and records every SemanticSession.query, check_query and
 to_planner call they make themselves (py_rc6_entity_reads.py, pinned by count and SHA-256), the queries with an
 aggregate among them (plan Task 14b, which ended their hold-out). Each call is replayed here (_entityreplay.st: the
 query at its ref, in a session opened at the record's valid_at; check_query through PBSemanticQueryEngine check:;
 to_planner through PBExpressionEvaluator toPlanner:defaults:, answered as its describe) and compared whole with
 rc6's through compare_semantic.py --strict, a query's explain and terms for presence only. Then those two are
 compared too, as JSON values (key order aside): the rc6 tests assert the indexes a plan reads (by_order_date,
 by_slot) and the terms a query read, so the plans must be rc6's.

 In memory (rc6 test_comparisons_agree_with_the_planner_term): for each operand of the rc6 parameter list and each
 stored key, a comparison the planner translates matches as the evaluation answers, and a mirrored comparison
 evaluates as the original. Also the assertions of two rc6 tests the recording does not hold: an over-deep node
 behind an 'or' that is already true is never evaluated (only a check reaches it), and a planner term refuses
 UNKNOWN and NO_VALUE. The values are protoBaseST's counterparts of rc6's: a PBTuple for a tuple, an Array for a list, a PBFrozenDict for a dict,
 a ByteArray for bytes.

 On the ERP database of the model track (examples/model/build_erp.py, built by rc6 into a mktemp -d directory), what
 chapters M5 and M6 assume (plan Task 14a, 'Assumed by the M5/M6 drafts'): ../interop/py_rc6_query_erp.py records
 rc6's answers to Ann's open deals by amount, the two largest deals, the deals whose close is unknown, has no value
 or is missing, the orders after a date constant, the extents of the order lines (a relationship without identity:
 no members) and of the price agreements (identified: their cells), and the gadget's agreements without a date and
 at 2026-03-15, 2026-06-30, 2026-07-01 and 2026-09-01. Each is replayed here and compared whole (explain and terms
 for presence only), and the values the chapters print are checked: Northgate supply 12000 and Northgate spares
 5000; deals 1 and 3; deals 4, 3 and 2; price 38.00 at the first two dates and 39.50 at the last two; a select row
 a Dictionary keyed by the selected names.

 A cell whose name has no '#' (fix round 1): ../interop/py_rc6_extent_prefix.py builds with rc6 a space holding two
 orders and a cell named exactly 'acme.sales.Order' (a copy of an order's record) and records rc6's extent of
 acme.sales.Order, which leaves that cell out (rc6's family_cells takes the prefix rpartition('#')[0], '' for a name
 without a '#'); the recording is pinned by its count and the SHA-256 of its normal form (cell names and ref
 replaced, rows sorted), and the answer is compared whole here.

 The periods of a query reach a computed attribute the code registry resolves (fix round 1; rc6 carries them in
 the context variable reading_periods, which every read of the query sees): a synthetic case, in memory, as no rc6
 test reaches it. A holder's computed attribute 'contract.fee' follows a handle to an acme.vt.Contract whose period
 (valid_from 2026-01-01, valid_to 2026-02-01) ends before 2026-03-01: read under no periods, under a session's
 periods without a date, and at 2026-01-15 it answers the fee; at 2026-03-01 the contract is not read and the
 attribute is absent, as rc6's in_period leaves it. The query reader hands its periods to that read through its
 entity reader's read context (PBEntityReader implicitBlock:periods:).

 SKIP of the parts over rc6 spaces only without the rc6 interop venv."

Import from: 'protobase'.
Import from: '_check'.
Import from: 'decimal'.
Import from: '_entityreplay'.
Import from: '_acmefixtures'.
Import from: '../conformance/_rc6_typed_args'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.

"The cells of the synthetic periods case: what a PBReadContext reads them from (getMutable:)."
Object subclass: #QueryShapeCells instanceVariableNames: 'map'.
QueryShapeCells class >> on: aDictionary ^ self basicNew _setMap: aDictionary.
QueryShapeCells >> _setMap: aDictionary map := aDictionary. ^ self.
QueryShapeCells >> getMutable: aName ^ map at: aName ifAbsent: [nil].

| c tree erpTree replay made compared sameJson keys values ops mirrored agree erpReplay answerOf rowsOf firstRow
  out labels actual hidden prefixTree prefixSpace bare contract holder fee period cells feeAt |
c := Check new.

"--- in memory: test_comparisons_agree_with_the_planner_term ---------------------------------------------------"

values := { nil. true. 0. 1. 1.0. Decimal fromString: '1.0'. 2. 'a'. 'b'. #[97]. CalendarDate year: 2026 month: 6 day: 1.
  PBTuple withAll: #(1 2). #(1 2). PBFrozenDict withAssociations: { 'k' -> 1 }. Float nan }.
keys := { PBMissing default. nil. false. 1. Decimal fromString: '1'. 1.5. 'a'. CalendarDate year: 2026 month: 6 day: 1.
  PBTuple withAll: #(1 2). #(1). PBFrozenDict withAssociations: { 'k' -> 1 } }.
ops := #('==' '!=' '<' '<=' '>' '>=').
mirrored := Dictionary new at: '<' put: '>'; at: '<=' put: '>='; at: '>' put: '<'; at: '>=' put: '<='; yourself.
agree := OrderedCollection new.
values do: [:value |
  keys do: [:key |
    | element |
    element := key == PBMissing default ifTrue: [PBObject new] ifFalse: [PBObject withAll: { 'x' -> key }].
    ops do: [:op |
      | ast term got back |
      ast := { op. #('attr' 'x'). { 'const'. value } }.
      term := PBExpressionEvaluator toPlanner: ast.
      got := PBExpressionEvaluator evaluate: ast element: element.
      (term notNil and: [(term matches: element) ~~ got]) ifTrue: [agree add: { 'term'. key. op. value }].
      back := PBExpressionEvaluator evaluate: { mirrored at: op ifAbsent: [op]. { 'const'. value }. #('attr' 'x') }
        element: element.
      back == got ifFalse: [agree add: { 'mirrored'. key. op. value }]]]].
c that: 'rc6 test_comparisons_agree_with_the_planner_term: every translated term matches as evaluation answers'
  is: agree asArray equals: #().

"test_a_query_refuses_an_over_deep_tree_before_evaluating_any_of_it: its check_query refusals are replayed below."
"rc6's _nested('not', MAX_EXPRESSION_DEPTH): ['attr', 'flag'] inside 127 'not' nodes, 128 deep."
hidden := #('attr' 'flag').
127 timesRepeat: [hidden := { 'not'. hidden }].
c that: 'rc6 test_a_query_refuses_an_over_deep_tree_before_evaluating_any_of_it: evaluation alone never reaches the deep node'
  is: (PBExpressionEvaluator evaluate: { 'or'. #('const' true). hidden } element: PBObject new) equals: true.
"test_a_comparison_with_an_unknown_constant_is_never_given_to_the_planner: its to_planner calls are replayed below."
c that: 'rc6 test_a_comparison_with_an_unknown_constant_is_never_given_to_the_planner: a term refuses UNKNOWN and NO_VALUE'
  is: ({ PBUnknown default. PBNoValue default } collect: [:v |
    [PBTerm path: 'score' op: '==' value: v. 'accepted'] on: PBValidationError do: [:e | e return: 'refused']])
  equals: #('refused' 'refused').

"--- in memory: a query's periods reach a computed attribute of the code registry (fix round 1) ----------------"

contract := PBEntityRecord typeName: 'acme.vt.Contract'
  state: (PBFrozenDict withAssociations: { 'number' -> 1. 'fee' -> 7.
    'valid_from' -> (CalendarDate year: 2026 month: 1 day: 1). 'valid_to' -> (CalendarDate year: 2026 month: 2 day: 1) })
  parents: #().
holder := PBObject withAll: { 'contract' -> (PBMutableObject name: 'acme.vt.Contract#c1') } parents: #().
cells := QueryShapeCells on: (Dictionary new at: 'acme.vt.Contract#c1' put: contract; yourself).
period := Dictionary new at: 'start' put: 'valid_from'; at: 'end' put: 'valid_to'; at: 'kind' put: 'date'; yourself.
fee := PBComputedDescriptor named: 'contract_fee' expression: 'contract.fee'.
"The fee read under aPeriodsOrNil, 'absent' when the expression reads nothing."
feeAt := [:aPeriodsOrNil | | found |
  found := fee valueFor: holder registryName: 'syn.Holder' registry: nil
    implicit: (PBReadContext implicit: nil source: cells periods: aPeriodsOrNil) running: #().
  (PBExpressionEvaluator _isAbsent: found) ifTrue: ['absent'] ifFalse: [found]].
c that: 'a computed attribute resolved through the registry reads under the query''s periods (reading_periods)'
  is: ({ nil.
      PBPeriods instant: nil periods: (Dictionary new at: 'acme.vt.Contract' put: period; yourself).
      PBPeriods instant: (CalendarDate year: 2026 month: 1 day: 15)
        periods: (Dictionary new at: 'acme.vt.Contract' put: period; yourself) recomputed: #().
      PBPeriods instant: (CalendarDate year: 2026 month: 3 day: 1)
        periods: (Dictionary new at: 'acme.vt.Contract' put: period; yourself) recomputed: #() }
    collect: [:p | feeAt value: p])
  equals: #(7 7 7 'absent').
c that: 'the read context of a query reader carries its periods, a session''s none'
  is: { PBReadContext periodsOf: (PBReadContext implicit: nil source: cells periods: #marker).
      PBReadContext periodsOf: (PBReadContext implicit: nil source: cells).
      PBReadContext periodsOf: [:aNode | nil] }
  equals: { #marker. nil. nil }.

"--- over the spaces rc6's tests built ---------------------------------------------------------------------------"

(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].
tree := (OSProcess command: 'mktemp -d') trimSeparators.
erpTree := (OSProcess command: 'mktemp -d') trimSeparators.
prefixTree := (OSProcess command: 'mktemp -d') trimSeparators.
prefixSpace := nil.
replay := EntityReadReplay in: tree.
erpReplay := EntityReadReplay in: erpTree.
"Whether the key of each answer of OUT/expected.jsonl and OUT/actual.jsonl (the query entries of OUT/calls.txt, or
 every entry when there is no calls.txt) is the same JSON value, key order aside."
sameJson := [:aDirectory :aKey |
  (OSProcess run: 'bash' arguments: { '-c'.
    'source ../interop/env_rc6.sh && "$PY_RC6" -I -c "$0" "$1" "$2"'.
    'import json, os, sys
d, key = sys.argv[1], sys.argv[2]
kinds = open(os.path.join(d, "calls.txt")).read().split() if os.path.exists(os.path.join(d, "calls.txt")) else None
pairs = zip(open(os.path.join(d, "expected.jsonl")), open(os.path.join(d, "actual.jsonl")))
bad = [i for i, (e, a) in enumerate(pairs) if (kinds is None or kinds[i] == "query") and "answer" in json.loads(e)
       and json.loads(e)["answer"][key] != json.loads(a)["answer"][key]]
print(bad)
sys.exit(1 if bad else 0)'.
    aDirectory. aKey }) exitCode = 0].
[made := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'record'. tree. 'query' }.
made output displayNl.
made exitCode = 0 ifFalse: [made errorOutput displayNl].
c that: 'rc6 recorded the queries, check_query and to_planner calls of its tests, as pinned' is: made exitCode equals: 0.
c that: 'the recording: calls, tests, pending, unrecorded'
  is: (made output lines detect: [:l | l beginsWith: 'recorded'] ifNone: [''])
  equals: 'recorded 89 reads of 41 tests (1 pending, 0 unrecorded)'.
c that: 'every recorded call is answered here' is: replay writeActual equals: replay requests size.
compared := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'compare'. tree }.
compared output displayNl.
compared exitCode = 0 ifFalse: [compared errorOutput displayNl].
c that: 'every query, check_query and to_planner call answers as rc6''s (compare_semantic.py --strict)'
  is: compared exitCode equals: 0.
c that: 'every query plan is rc6''s: the indexes it reads (explain, key order aside)' is: (sameJson value: tree value: 'explain') equals: true.
c that: 'every query reads rc6''s terms (key order aside)' is: (sameJson value: tree value: 'terms') equals: true.

"--- the ERP database of the model track (M5 and M6) -------------------------------------------------------------"

made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && export PROTOBASE_REPO=../interop/.venv-rc6/protobase PYTHONPATH= PYTHONDONTWRITEBYTECODE=1 && "$PY_RC6" ../../examples/model/build_erp.py "$1" && "$PY_RC6" ../interop/py_rc6_query_erp.py "$1" "$2"'.
  'build'. erpTree , '/space'. erpTree , '/recorded.jsonl' }.
c that: 'rc6 built the ERP database and answered the chapters'' queries' is: made exitCode equals: 0.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].
c that: 'the chapters'' query recording is pinned: its values and the SHA-256 of its normal form (rc6_pin.py; finding L123)'
  is: (OSProcess run: 'bash' arguments: { '-c'. 'source ../interop/env_rc6.sh && "$PY_RC6" -I ../interop/rc6_pin.py "$1" "$2"'.
    'pin'. erpTree , '/recorded.jsonl'. '--jsonl' }) output trimSeparators
  equals: 'values 518 sha256 7a0dc82513379a04c10bd74eaaa1ed85ed1b705312a6c6d8a7d47aab949ba72e'.
"recorded.jsonl as the replay's requests (fn query, the space, database erp) and expected.jsonl."
out := WriteStream on: String new.
(erpReplay lines: 'recorded.jsonl') do: [:r |
    | request |
    request := Dictionary new.
    request at: 'fn' put: 'query'; at: 'space' put: erpTree , '/space'; at: 'database' put: 'erp';
      at: 'ref' put: (r at: 'ref'); at: 'tree' put: (r at: 'tree'); at: 'members' put: (r at: 'members').
    (r includesKey: 'valid_at') ifTrue: [request at: 'valid_at' put: (r at: 'valid_at')].
    PBSemanticJson writeJson: request on: out.
    out nextPutAll: (String with: Character lf)].
(FileReference path: erpTree , '/requests.jsonl') contents: out contents.
out := WriteStream on: String new.
(erpReplay lines: 'recorded.jsonl') do: [:r |
    | outcome |
    outcome := Dictionary new.
    (r includesKey: 'answer') ifTrue: [outcome at: 'answer' put: (r at: 'answer')] ifFalse: [outcome at: 'refusal' put: (r at: 'refusal')].
    PBSemanticJson writeJson: outcome on: out.
    out nextPutAll: (String with: Character lf)].
(FileReference path: erpTree , '/expected.jsonl') contents: out contents.
c that: 'every ERP query is answered here' is: erpReplay writeActual equals: 13.
compared := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && "$PY_RC6" -I ../interop/compare_semantic.py "$1/expected.jsonl" "$1/actual.jsonl" --strict --call query'.
  'compare'. erpTree }.
compared output displayNl.
c that: 'every ERP query answers as rc6''s (compare_semantic.py --strict --call query)' is: compared exitCode equals: 0.
c that: 'every ERP query plan and its terms are rc6''s (key order aside)'
  is: { sameJson value: erpTree value: 'explain'. sameJson value: erpTree value: 'terms' } equals: #(true true).

"protoBaseST's answer to the ERP query aLabel names, in its JSON form (actual.jsonl, written above)."
labels := (erpReplay lines: 'recorded.jsonl') collect: [:r | r at: 'label'].
actual := erpReplay lines: 'actual.jsonl'.
answerOf := [:aLabel | actual at: (labels indexOf: aLabel)].
rowsOf := [:aLabel :aName | (((answerOf value: aLabel) at: 'answer') at: 'rows') collect: [:row | row at: aName]].
c that: 'M5 example 1: Ann''s open deals by amount, descending (title, amount)'
  is: ((((answerOf value: 'Ann''s open deals by amount') at: 'answer') at: 'rows')
    asArray collect: [:row | { row at: 'title'. row at: 'amount' }])
  equals: #(#('Northgate supply' '12000') #('Northgate spares' '5000')).
c that: 'M5 example 1: the two largest deals, by number (order_by, then limit)'
  is: (rowsOf value: 'the two largest deals, by number' value: 'number') asArray equals: #(1 3).
c that: 'M5 exercise 2: the deals whose close is unknown, has no value, is missing'
  is: { rowsOf value: 'Ann''s deals whose close is unknown' value: 'number'.
    rowsOf value: 'Ann''s deals whose close has no value' value: 'number'.
    rowsOf value: 'Ann''s deals whose close is missing' value: 'number' } asArray
  equals: #(#(4) #(3) #(2)).
c that: 'M5 example 3: a where comparing a date with a date constant is accepted (it answers rows)'
  is: (rowsOf value: 'orders after a date constant' value: 'number') size > 0 equals: true.
c that: 'M3/M4: the extent of a relationship without identity has no members; an identified one''s reads its cells'
  is: { (((answerOf value: 'the order lines'' extent (a relationship without identity)') at: 'answer') at: 'members') size.
    ((((answerOf value: 'the price agreements'' extent (an identified relationship)') at: 'answer') at: 'members')
      allSatisfy: [:m | (m at: 'entity') includesKey: 'cell']) }
  equals: #(0 true).
c that: 'M6: the gadget''s agreements at 2026-03-15, 2026-06-30, 2026-07-01 and 2026-09-01, and without a date'
  is: { rowsOf value: 'the gadget''s agreements at 2026-03-15' value: 'price'.
    rowsOf value: 'the gadget''s agreements at 2026-06-30' value: 'price'.
    rowsOf value: 'the gadget''s agreements at 2026-07-01' value: 'price'.
    rowsOf value: 'the gadget''s agreements at 2026-09-01' value: 'price'.
    (rowsOf value: 'the gadget''s agreements without a date' value: 'price') asSortedCollection asArray }
  equals: #(#('38.00') #('38.00') #('39.50') #('39.50') #('38.00' '39.50')).
"The query itself, not its JSON form: a select row is a Dictionary keyed by the selected names."
firstRow := ((erpReplay sessionOf: (erpReplay requests at: 1))
  query: (Rc6TypedArgs decode: ((erpReplay requests at: 1) at: 'tree'))) at: 'rows'.
c that: 'M5: a select row is a Dictionary keyed by the selected names, its amount a PBDecimal'
  is: { firstRow first isKindOf: Dictionary. firstRow first keys asArray asSortedCollection asArray.
    (firstRow first at: 'amount') printString }
  equals: #(true #('amount' 'title') '12000').

"--- a cell whose name has no '#' (fix round 1): rc6's family_cells takes rpartition('#')[0], '' for it -------"

made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" ../interop/py_rc6_extent_prefix.py "$1" "$2"'.
  'prefix'. tree , '/rc6'. prefixTree }.
c that: 'rc6 answered the extent over a space with a bare cell' is: made exitCode equals: 0.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].
bare := (Import from: 'json') JSON parse: (FileReference path: prefixTree , '/recorded.json') contents.
c that: 'the bare-cell recording is pinned: its calls and the SHA-256 of its normal form'
  is: { bare at: 'calls'. bare at: 'sha256' }
  equals: #(1 '3a6680776a48f0baae38e26bdc535ddc924c6d4f9f3f1296b5dd1a55c2f1db41').
prefixSpace := PBObjectSpace storage: (PBFileStorage path: prefixTree , '/space').
out := [| session answer |
    session := ((prefixSpace openDatabase: 'db') snapshotAt: (bare at: 'ref')) semanticSession.
    answer := session query: (Rc6TypedArgs decode: (bare at: 'tree')) members: true.
    Dictionary new at: 'answer' put: (PBSemanticJson toJson: answer); yourself]
  on: Error do: [:e | e return: (Dictionary new at: 'refusal' put: (Dictionary new at: 'class' put: e class name asString;
    at: 'text' put: e messageText; yourself); yourself)].
{ 'expected.jsonl' -> (Dictionary new at: 'answer' put: (bare at: 'answer'); yourself). 'actual.jsonl' -> out } do: [:each |
  | one |
  one := WriteStream on: String new.
  PBSemanticJson writeJson: each value on: one.
  (FileReference path: prefixTree , '/' , each key) contents: one contents , (String with: Character lf)].
compared := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && "$PY_RC6" -I ../interop/compare_semantic.py "$1/expected.jsonl" "$1/actual.jsonl" --strict --call query'.
  'compare'. prefixTree }.
compared output displayNl.
c that: 'an extent leaves out a cell whose name has no ''#'', as rc6 (compare_semantic.py --strict --call query)'
  is: compared exitCode equals: 0.
c that: 'the bare cell acme.sales.Order is no member of the extent'
  is: (((out at: 'answer' ifAbsent: [Dictionary new]) at: 'members' ifAbsent: [#()])
    anySatisfy: [:m | ((m at: 'entity') at: 'cell') = (bare at: 'bare_cell')])
  equals: false.
c report displayNl]
  ensure: [
    replay close.
    erpReplay close.
    prefixSpace isNil ifFalse: [prefixSpace close].
    (FileReference path: tree) deleteAll.
    (FileReference path: erpTree) deleteAll.
    (FileReference path: prefixTree) deleteAll].
