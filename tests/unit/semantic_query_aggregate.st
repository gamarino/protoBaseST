"EXPECT: ok 31"
"The semantic query engine: aggregates and grouping (plan phase 3, Task 14b). Three parts.

 Over spaces rc6's own tests built (the Task 14b rows of semantic_checklist.tsv): ../interop/_rc6_entity_reads.sh
 record OUT aggregate runs those rc6 test functions with the rc6 venv and records every SemanticSession.query they
 make themselves (py_rc6_entity_reads.py, the set aggregate, pinned by count and SHA-256): sums, counts, min, max and
 avg, exact through PBDecimalMath (avg's quotient at 28 digits); group_by, its rows in the order the groups first
 appear, a missing group value nil, a group with no contributing term without the operation's key; order_by
 'aggregate' and limit after it; arithmetic, in, valid_at and nested aggregates in the terms; aggregates at a
 valid_at (a maintained aggregate computed at the date); the decimal kind of a sum over no member (D89); and the
 skipped_unknown caveats (D83: the UNKNOWN terms each aggregate skipped, by the slash path of its term). Each query
 is replayed here (_entityreplay.st) and compared whole with rc6's through compare_semantic.py --strict (explain and
 terms for presence only), then its explain and terms as JSON values (key order aside): rc6's
 test_query_select_aggregate_and_residual asserts which conjuncts the planner indexed.

 The reads of two rc6 tests no other set holds (the set starting, pinned the same way): the ERP experiment's
 starting cells (the company's and the key account's record types, the order's state and lines, the products of
 its lines, the currencies of the company's payments) and a fresh rc6 process reading the records of a data type
 its code does not declare. The second process's own output is recorded with the reads it prints, repeated by the
 recorder on the space it left; here they are replayed and compared whole, and the three lines that process
 prints are rebuilt from protoBaseST's answers and compared with rc6's.

 On the ERP database of the model track (examples/model/build_erp.py, built by rc6 into a mktemp -d directory), what
 chapters M4 and M5 assume (plan Task 14b, 'Assumed by the M3/M4 drafts' and 'Assumed by the M5/M6 drafts'):
 ../interop/py_rc6_query_aggregate.py records rc6's answers to 18 queries, pinned by their count and the SHA-256 of
 their normal form. Each is replayed and compared whole, and the values the chapters print are checked by
 printString: 527.50, 175.8333333333333333333333333, 0.3333333333333333333333333333, 9500.0, a Decimal 0 printing
 '0', 0.4; the counts 4, 2, 6 and 2; the groups by business unit (Wholesale 13560.00, Retail 1391.50), by expected
 close, which erp_unknown declares as a date's text (nil 2, '2027-03-31' 1, NO_VALUE 1, UNKNOWN 1), by owner (Ann's earliest close, Bob's row without 'min', the
 skipped_unknown caveat for deal 4), ordered by the count; and the three order_by refusals.

 In memory (fix round 1), as no rc6 test reads it: a computed attribute the code registry resolves, list.price_total,
 reads the maintained aggregate price_total of acme_vt's acme.vt.PriceList. Under a query's periods at a date, rc6
 recomputes it over the prices whose period holds (expressions.py _recomputed; RegistryReader.default walks
 resolution.definitions, past the record's own stored value), never the stored 500: 500 with no date, 97 at
 2026-07-01 (only the first price holds), 197 at 2026-10-01 (both hold). An own attribute still resolves first.
 rc6's answers for the same shape at those dates (97, 197) are recorded and compared, through a session query and
 its PBQueryReader, in tests/unit/registry_method_reads.st (case vt; findings L131 and L150).

 SKIP without the rc6 interop venv, before any fixture is built (finding L151), as semantic_loading.st does."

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

"The cells of the in-memory case: what a PBReadContext reads them from (getMutable:)."
Object subclass: #QueryAggregateCells instanceVariableNames: 'map'.
QueryAggregateCells class >> on: aDictionary ^ self basicNew _setMap: aDictionary.
QueryAggregateCells >> _setMap: aDictionary map := aDictionary. ^ self.
QueryAggregateCells >> getMutable: aName ^ map at: aName ifAbsent: [nil].

| registry price list cells holder period listTotal listTotalAt resolved
  c tree startTree erpTree replay startReplay erpReplay made compared sameJson out labels actual answerOf rowsOf
  rowOf json outputs visit long rows pinned answers diagnosticsOf sum recordedIn |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].

"--- in memory: a computed attribute of the registry reading a maintained aggregate at a query's date (fix round 1)"

registry := PBRegistry build: #('base' 'acme_vt') from: (PBModuleDirectory modules: { PBBaseModule. AcmeVtFixture }).
price := [:amount :aStart | PBEntityRecord typeName: 'acme.vt.Price'
  state: (PBFrozenDict withAssociations: { 'price' -> amount. 'starts' -> aStart. 'ends' -> nil.
    'pricelist' -> (PBMutableObject name: 'acme.vt.PriceList#l1') }) parents: #()].
list := PBEntityRecord typeName: 'acme.vt.PriceList'
  state: (PBFrozenDict withAssociations: { 'name' -> 'L'. 'price_total' -> 500.
    'prices' -> ((PBList new appendLast: (PBMutableObject name: 'acme.vt.Price#p1'))
      appendLast: (PBMutableObject name: 'acme.vt.Price#p2')) })
  parents: #().
cells := QueryAggregateCells on: (Dictionary new
  at: 'acme.vt.PriceList#l1' put: list;
  at: 'acme.vt.Price#p1' put: (price value: 97 value: (CalendarDate year: 2026 month: 1 day: 1));
  at: 'acme.vt.Price#p2' put: (price value: 100 value: (CalendarDate year: 2026 month: 9 day: 1));
  yourself).
holder := PBObject withAll: { 'list' -> (PBMutableObject name: 'acme.vt.PriceList#l1') } parents: #().
period := Dictionary new at: 'start' put: 'starts'; at: 'end' put: 'ends'; at: 'kind' put: 'date'; yourself.
listTotal := PBComputedDescriptor named: 'list_total' expression: 'list.price_total'.
"list_total read under a query's periods at anInstantOrNil, which recompute acme.vt.PriceList's price_total."
listTotalAt := [:anInstantOrNil |
  listTotal valueFor: holder registryName: 'syn.Holder' registry: registry
    implicit: (PBReadContext implicit: PBEntityReader codeImplicitBlock source: cells
      periods: (PBPeriods instant: anInstantOrNil periods: (Dictionary new at: 'acme.vt.Price' put: period; yourself)
        recomputed: { { 'acme.vt.PriceList'. 'price_total' } }))
    running: #()].
c that: 'a registry computed attribute reads a maintained aggregate recomputed at the query''s date, not stored'
  is: { listTotalAt value: nil. listTotalAt value: (CalendarDate year: 2026 month: 7 day: 1).
    listTotalAt value: (CalendarDate year: 2026 month: 10 day: 1) }
  equals: #(500 97 197).
c that: 'a lookup still answers the record''s own stored value first (resolve:in:registry:implicit:)'
  is: { (resolved := PBResolution resolve: 'price_total' in: list registry: registry
      implicit: PBEntityReader codeImplicitBlock) kind. resolved value }
  equals: #(#own 500).
json := (Import from: 'json') JSON.
tree := (OSProcess command: 'mktemp -d') trimSeparators.
startTree := (OSProcess command: 'mktemp -d') trimSeparators.
erpTree := (OSProcess command: 'mktemp -d') trimSeparators.
replay := EntityReadReplay in: tree.
startReplay := EntityReadReplay in: startTree.
erpReplay := EntityReadReplay in: erpTree.
"Whether the key of each query answer of OUT/expected.jsonl and OUT/actual.jsonl is the same JSON value, key order
 aside (semantic_query_shape.st's check)."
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
"The diagnostics of rc6's answers (unit_findings: mixed_units here), compared whole with the rest of each answer:
 'N codes', N the number of answers of OUT/expected.jsonl that carry one and codes the finding codes they hold
 (sorted, comma-separated), pinned by the caller so that a change of what rc6 finds shows here (plan Task 15)."
diagnosticsOf := [:aDirectory |
  | run |
  run := OSProcess run: 'bash' arguments: { '-c'.
    'source ../interop/env_rc6.sh && "$PY_RC6" -I -c "$0" "$1"'.
    'import json, os, sys
n, codes = 0, set()
for line in open(os.path.join(sys.argv[1], "expected.jsonl"), encoding="utf-8"):
    e = json.loads(line)
    if isinstance(e.get("answer"), dict) and "diagnostics" in e["answer"]:
        n += 1
        codes.update(str(f.get("code")) for f in e["answer"]["diagnostics"])
print(n, ",".join(sorted(codes)))'.
    aDirectory }.
  run exitCode = 0 ifTrue: [run output trimSeparators] ifFalse: [run errorOutput displayNl. 'failed']].
"OUT/expected.jsonl and OUT/actual.jsonl compared by compare_semantic.py --strict, with the labels and calls
 _rc6_entity_reads.sh wrote."
compared := [:aDirectory |
  | run |
  run := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'compare'. aDirectory }.
  run output displayNl.
  run exitCode = 0 ifFalse: [run errorOutput displayNl].
  run exitCode].
[
"--- the queries rc6's tests make (the set aggregate) -----------------------------------------------------------"

made := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'record'. tree. 'aggregate' }.
made output displayNl.
made exitCode = 0 ifFalse: [made errorOutput displayNl].
c that: 'rc6 recorded the aggregate queries of its tests, as pinned' is: made exitCode equals: 0.
c that: 'the aggregate recording: calls, tests, pending, unrecorded'
  is: (made output lines detect: [:l | l beginsWith: 'recorded'] ifNone: [''])
  equals: 'recorded 61 reads of 22 tests (0 pending, 0 unrecorded)'.
c that: 'every recorded aggregate query is answered here' is: replay writeActual equals: replay requests size.
c that: 'the aggregate answers that carry diagnostics (mixed_units), compared whole below'
  is: (diagnosticsOf value: tree) equals: '6 mixed_units'.
c that: 'every aggregate and grouped query answers as rc6''s (compare_semantic.py --strict)'
  is: (compared value: tree) equals: 0.
c that: 'every aggregate query plan is rc6''s: the conjuncts it indexed (explain, key order aside)'
  is: (sameJson value: tree value: 'explain') equals: true.
c that: 'every aggregate query reads rc6''s terms (key order aside)' is: (sameJson value: tree value: 'terms') equals: true.

"--- the reads no other set holds (the set starting) --------------------------------------------------------------"

made := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'record'. startTree. 'starting' }.
made output displayNl.
made exitCode = 0 ifFalse: [made errorOutput displayNl].
c that: 'rc6 recorded the starting cells and the fresh process''s reads, as pinned' is: made exitCode equals: 0.
c that: 'the starting recording: calls, tests, pending, unrecorded'
  is: (made output lines detect: [:l | l beginsWith: 'recorded'] ifNone: [''])
  equals: 'recorded 33 reads of 4 tests (0 pending, 0 unrecorded)'.
c that: 'every recorded starting read is answered here' is: startReplay writeActual equals: startReplay requests size.
c that: 'the ERP experiment''s starting cells and the fresh process''s reads answer as rc6''s (compare_semantic.py --strict)'
  is: (compared value: startTree) equals: 0.
"Two rc6 tests of the set whose assertions are its reads (finding L277): a version a role binds, read through the
 role and by a query, before and after a note promotion; each has recorded reads among those compared whole."
recordedIn := [:aTree :aTest | (FileReference path: aTree , '/labels.txt') contents lines
  anySatisfy: [:l | l beginsWith: 'unit/' , aTest]].
c that: 'rc6 test_a_version_bound_before_the_promotion_reads_no_note_on_both_paths: its reads through the role and by a query answer as rc6''s (compare_semantic.py --strict)'
  is: { recordedIn value: startTree value: 'test_semantic_notes.py::test_a_version_bound_before_the_promotion_reads_no_note_on_both_paths'.
    compared value: startTree }
  equals: #(true 0).
c that: 'rc6 test_a_version_bound_after_the_promotion_keeps_the_promoted_value_on_both_paths: its reads through the role and by a query answer as rc6''s (compare_semantic.py --strict)'
  is: { recordedIn value: startTree value: 'test_semantic_notes.py::test_a_version_bound_after_the_promotion_keeps_the_promoted_value_on_both_paths'.
    compared value: startTree }
  equals: #(true 0).
"The fresh process's three lines, rebuilt from protoBaseST's own answers (actual.jsonl): the visit's stored type
 and minutes, its day, minutes and computed 'long', and the extent's rows as Python prints them. The answers are
 those of the reads the recorder repeated on the space the second process left, at its last version (the get, the
 attribute 'long' and the extent query: py_rc6_entity_reads.py record_second_process), not the second process's
 own reads; its printed lines are compared with what protoBaseST answers at that version."
outputs := json parse: (FileReference path: startTree , '/outputs.json') contents.
actual := startReplay lines: 'actual.jsonl'.
answers := ((1 to: startReplay requests size)
  select: [:i | ((startReplay requests at: i) at: 'database') = 'db']) collect: [:i | (actual at: i) at: 'answer'].
visit := answers at: 1.
long := answers at: 2.
rows := (answers at: 3) at: 'rows'.
c that: 'rc6 test_a_fresh_process_reads_records_of_a_data_type_without_its_code: the second process''s output'
  is: { (visit at: 'type_name') , ' ' , ((visit at: 'values') at: 'minutes') printString.
    ((visit at: 'values') at: 'day') , ' ' , ((visit at: 'values') at: 'minutes') printString , ' '
      , (long ifTrue: ['True'] ifFalse: ['False']).
    '[' , (', ' join: (rows collect: [:row | '{''minutes'': ' , (row at: 'minutes') printString , '}'])) , ']' }
  equals: (outputs at: 'unit/test_semantic_data_types.py::test_a_fresh_process_reads_records_of_a_data_type_without_its_code') asArray.

"--- the ERP database of the model track (M4 and M5) -------------------------------------------------------------"

made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && export PROTOBASE_REPO=../interop/.venv-rc6/protobase PYTHONPATH= PYTHONDONTWRITEBYTECODE=1 && "$PY_RC6" ../../examples/model/build_erp.py "$1" > /dev/null && "$PY_RC6" ../interop/py_rc6_query_aggregate.py "$1" "$2"'.
  'build'. erpTree , '/space'. erpTree , '/recorded.jsonl' }.
c that: 'rc6 built the ERP database and answered the chapters'' aggregate queries' is: made exitCode equals: 0.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].
pinned := json parse: (made output lines detect: [:l | l beginsWith: '{'] ifNone: ['{}']).
c that: 'the ERP aggregate recording is pinned: its count and the SHA-256 of its normal form'
  is: { pinned at: 'calls' ifAbsent: [nil]. pinned at: 'sha256' ifAbsent: [nil] }
  equals: #(18 'b7d754c2948584111fc7054e0e551924476ba9e917ea002ec8f3d19b1c2a7da1').
"recorded.jsonl as the replay's requests (fn query, the space, database erp) and expected.jsonl."
out := WriteStream on: String new.
(erpReplay lines: 'recorded.jsonl') do: [:r |
    | request |
    request := Dictionary new.
    request at: 'fn' put: 'query'; at: 'space' put: erpTree , '/space'; at: 'database' put: 'erp';
      at: 'ref' put: (r at: 'ref'); at: 'tree' put: (r at: 'tree'); at: 'members' put: (r at: 'members').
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
c that: 'every ERP aggregate query is answered here' is: erpReplay writeActual equals: 18.
c that: 'the ERP answers that carry diagnostics (mixed_units), compared whole below'
  is: (diagnosticsOf value: erpTree) equals: '3 mixed_units'.
made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && "$PY_RC6" -I ../interop/compare_semantic.py "$1/expected.jsonl" "$1/actual.jsonl" --strict --call query'.
  'compare'. erpTree }.
made output displayNl.
c that: 'every ERP aggregate query answers as rc6''s (compare_semantic.py --strict --call query)' is: made exitCode equals: 0.

"The answers themselves, not their JSON form: aLabel's query run here."
labels := (erpReplay lines: 'recorded.jsonl') collect: [:r | r at: 'label'].
answerOf := [:aLabel | | request |
  request := erpReplay requests at: (labels indexOf: aLabel).
  (erpReplay sessionOf: request) query: (Rc6TypedArgs decode: (request at: 'tree'))].
rowsOf := [:aLabel | (answerOf value: aLabel) at: 'rows'].
rowOf := [:aLabel :anOp | ((rowsOf value: aLabel) first) at: anOp].
c that: 'M4: one row without group_by, the figure under the operation''s name, by printString'
  is: { (rowOf value: 'M4 example 2: the sum of order 1''s line amounts' value: 'sum') printString.
    (rowOf value: 'M4 example 3: the sum of a third of each line of order 1' value: 'sum') printString.
    (rowOf value: 'M4 example 3: deal 1''s number over 3' value: 'sum') printString.
    (rowOf value: 'M4 exercise 1: the expected value of Ann''s deals' value: 'sum') printString.
    (rowOf value: 'M4 exercise 3: the average probability of Ann''s deals' value: 'avg') printString }
  equals: #('527.50' '175.8333333333333333333333333' '0.3333333333333333333333333333' '9500.0' '0.4').
c that: 'M4 exercise 2: a sum over no decimal is the Decimal 0, printing ''0'' (D89)'
  is: { (sum := rowOf value: 'M4 exercise 2: the amount of Bob''s won deals' value: 'sum') isKindOf: Decimal. sum printString }
  equals: #(true '0').
c that: 'M4 example 3: a division by zero in a term is refused'
  signals: PBValidationError containing: 'division by zero' during: [answerOf value: 'M4 example 3: a division by zero'].
c that: 'M5: the counts of Ann''s deals, her open ones, the orders after a date and the deals won or lost'
  is: ({ 'M5 example 1: Ann''s deals, counted'. 'M5 example 1: Ann''s open deals, counted'.
      'M5 example 3: the orders after a date constant, counted'. 'M5 exercise 2: the deals won or lost, counted' }
    collect: [:label | rowOf value: label value: 'count'])
  equals: #(4 2 6 2).
c that: 'M5 example 2: the orders'' totals by business unit, largest first'
  is: ((rowsOf value: 'M5 example 2: the orders'' totals by business unit, largest first') asArray
    collect: [:row | { (row at: 'group') asArray. (row at: 'sum') printString }])
  equals: #(#(#('Wholesale') '13560.00') #(#('Retail') '1391.50')).
c that: 'M5 example 2: deals by expected close: a missing value is nil, apart from NO_VALUE and UNKNOWN'
  is: ({ nil. '2027-03-31'. PBNoValue default. PBUnknown default } collect: [:value |
    | found |
    found := (rowsOf value: 'M5 example 2: the deals counted by expected close')
      select: [:row | | group | group := (row at: 'group') first.
        value isString ifTrue: [group = value] ifFalse: [group == value]].
    found size = 1 ifTrue: [found first at: 'count'] ifFalse: [found size negated]])
  equals: #(2 1 1 1).
answers := answerOf value: 'M5 example 2: the earliest expected close of each owner''s deals'.
c that: 'M5 example 2: Ann''s earliest close; Bob''s row has no ''min'' key, no member contributing'
  is: (((answers at: 'rows') asArray asSortedCollection: [:a :b | (a at: 'group') first <= (b at: 'group') first]) asArray
    collect: [:row | { (row at: 'group') asArray. row keys asArray. row at: 'min' ifAbsent: [nil] }])
  equals: #(#(#('ann') #('group' 'min') '2027-03-31') #(#('bob') #('group') nil)).
c that: 'M5 example 2: the answer says deal 4''s UNKNOWN close was skipped (skipped_unknown, /aggregate/1)'
  is: ((answers at: 'caveats') asArray collect: [:caveat | { caveat at: 'kind'. caveat at: 'skipped'. caveat at: 'path' }])
  equals: #(#('skipped_unknown' 1 '/aggregate/1')).
c that: 'M5: the deals counted by owner, ordered by the count descending'
  is: ((rowsOf value: 'M5: the deals counted by owner, ordered by the count') asArray
    collect: [:row | { (row at: 'group') asArray. row at: 'count' }])
  equals: #(#(#('ann') 4) #(#('bob') 1)).
c that: 'M5: the path ''aggregate'' is not the aggregate; ordering by the aggregate needs a group_by'
  is: ({ 'M5: a grouped order_by on the path ''aggregate'''. 'M5: an order_by on the aggregate without a group_by'.
      'M5: an ungrouped order_by on the path ''aggregate''' } collect: [:label |
    [answerOf value: label. 'answered'] on: PBValidationError do: [:e | e return: e messageText]])
  equals: #('A grouped query''s ''order_by'' terms are its group terms or ''aggregate'', not [''attr'', ''aggregate'']'
    'An ''order_by'' term ''aggregate'' needs a ''group_by'''
    'the query''s ''order_by'': the type ''erp.Opportunity'' declares no attribute or role ''aggregate''').
c report displayNl]
  ensure: [
    replay close.
    startReplay close.
    erpReplay close.
    (FileReference path: tree) deleteAll.
    (FileReference path: startTree) deleteAll.
    (FileReference path: erpTree) deleteAll].
