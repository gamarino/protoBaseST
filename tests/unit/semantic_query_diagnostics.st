"EXPECT: ok 8"
"The diagnostics rc6's tests of a query's findings assert (plan phase 3, Task 15, fix round 1: the set diagnostics,
 split from semantic_query_checks.st so that each replay fits the runner's 600 s): ../interop/_rc6_entity_reads.sh
 record OUT diagnostics runs the rc6 test functions of test_semantic_diagnostics.py but its two enforced-list tests
 (semantic_query_enforced.st) with the rc6 venv and records every SemanticSession.query and diagnostics.diagnose call
 they make themselves (py_rc6_entity_reads.py, pinned by count and SHA-256; the agent's query and check_query calls
 are counted as unrecorded, plan Task 18). Each call is replayed (_entityreplay.st) and compared whole with rc6's
 through compare_semantic.py --strict, then explain and terms as JSON values.

 Two rc6 tests assert, beside their answers, what is never run:
 - test_a_query_without_a_unit_aggregate_runs_no_probe monkeypatches the unit probe (_distinct_per_group) to fail:
   here a diagnosis whose probe refuses (ProbeRefusingDiagnosis) gives the unit findings of its two trees, a count
   and a select (what the session's query takes after reading), and none probes; the same tree summing the amounts,
   the control, does reach the probe.
 - test_a_program_query_outside_enforced_values_is_refused_before_reading monkeypatches Operations.query to fail:
   here the refusal comes from PBSemanticDiagnosis refuseBeforeReading:session:, the step the session's query takes
   before it builds the engine, with rc6's text.

 SKIP without the rc6 interop venv."

Import from: 'protobase'.
Import from: '_check'.
Import from: '_entityreplay'.
Import from: '_querychecks'.
Import from: '_acmefixtures'.
Import from: '../conformance/_rc6_typed_args'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: 'protobase/modules/erp_rules'.

"A diagnosis whose unit probe refuses, as rc6's test monkeypatches _Diagnosis._distinct_per_group to fail."
PBSemanticDiagnosis subclass: #ProbeRefusingDiagnosis.
ProbeRefusingDiagnosis >> _distinctPerGroup: aGroupBy term: aTerm
  ^ PBUserError signal: 'probed'.

| c json tree replay made request session trees findings sum refusal |
c := Check new.
json := (Import from: 'json') JSON.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].
tree := (OSProcess command: 'mktemp -d') trimSeparators.
replay := EntityReadReplay in: tree.
[
made := QueryChecks record: tree set: 'diagnostics'.
c that: 'rc6 recorded the queries and diagnoses of its diagnostics tests, as pinned' is: made exitCode equals: 0.
c that: 'the diagnostics recording: calls, tests, pending, unrecorded (the agent''s calls, plan Task 18)'
  is: (QueryChecks recordedLine: made) equals: 'recorded 39 reads of 36 tests (0 pending, 27 unrecorded)'.
c that: 'every recorded diagnostics query and diagnose call is answered here'
  is: replay writeActual equals: replay requests size.
c that: 'every diagnostics query and diagnose call answers as rc6''s, refusals, diagnostics and caveats included (compare_semantic.py --strict)'
  is: (QueryChecks compare: tree) equals: 0.
c that: 'every diagnostics query plan is rc6''s (explain, key order aside)'
  is: (QueryChecks sameJson: tree key: 'explain') equals: true.
c that: 'every diagnostics query reads rc6''s terms (key order aside)'
  is: (QueryChecks sameJson: tree key: 'terms') equals: true.

"rc6 test_a_query_without_a_unit_aggregate_runs_no_probe."
request := QueryChecks request: 'unit/test_semantic_diagnostics.py::test_a_query_without_a_unit_aggregate_runs_no_probe'
  in: replay.
session := replay sessionOf: request.
trees := ((FileReference path: tree , '/labels.txt') contents lines with: (replay lines: 'requests.jsonl')
  collect: [:label :each | { label. each }]) select: [:pair |
    pair first beginsWith: 'unit/test_semantic_diagnostics.py::test_a_query_without_a_unit_aggregate_runs_no_probe'].
findings := trees collect: [:pair |
  (ProbeRefusingDiagnosis unitFindings: (Rc6TypedArgs decode: (pair last at: 'tree')) session: session) size].
sum := (Rc6TypedArgs decode: (trees first last at: 'tree')) copy.
sum at: 'aggregate' put: #('sum' #('attr' 'amount')).
c that: 'rc6 test_a_query_without_a_unit_aggregate_runs_no_probe: a count and a select find no unit and never probe; a sum does probe'
  is: { findings asArray. [ProbeRefusingDiagnosis unitFindings: sum session: session. 'not probed']
    on: PBUserError do: [:e | e return: e messageText] }
  equals: #(#(0 0) 'probed').

"rc6 test_a_program_query_outside_enforced_values_is_refused_before_reading."
request := QueryChecks request:
  'unit/test_semantic_diagnostics.py::test_a_program_query_outside_enforced_values_is_refused_before_reading' in: replay.
refusal := [PBSemanticDiagnosis refuseBeforeReading: (Rc6TypedArgs decode: (request at: 'tree'))
    session: (replay sessionOf: request). nil]
  on: PBValidationError do: [:e | e return: e messageText].
c that: 'rc6 test_a_program_query_outside_enforced_values_is_refused_before_reading: refused before the engine, naming the state, ''Z'' and enforced'
  is: { refusal notNil. refusal notNil and: [(refusal includesSubstring: 'erp.SalesOrder.state takes only')
    and: [(refusal includesSubstring: '''Z''') and: [refusal includesSubstring: 'enforced']]] }
  equals: #(true true).
c report displayNl]
  ensure: [
    replay close.
    (FileReference path: tree) deleteAll].
