"EXPECT: ok 7"
"The agent operations of the step-6 subset over what rc6's own tests ask of them (plan phase 3, Task 18):
 ../interop/_rc6_entity_reads.sh record OUT agent runs the rc6 test functions of every checklist row deferred to
 Task 18 (py_rc6_entity_reads.py AGENT_TESTS) with the rc6 venv and records each call of the agent's list_entities,
 describe, query, check_query and verified_queries a test function makes itself, and each call of the session's
 query, check_query, to_planner, diagnose and verified_queries (the session halves those tests compare an agent
 answer with) and of its describe with qualifiers (the final fix wave, finding L230: rc6
 test_diagnose_and_describe_explain_a_stored_qualified_concept's describe(ORDER, qualifiers={'region': 'AR'})), with the version it read, its arguments and rc6's answer or refusal (pinned by count and SHA-256).
 A call in raw mode or of the experiment's baseline (the agent beyond the step-6 subset, phase 6), and a call of any
 other function of rc6's agent module, is counted as unrecorded, never replayed; HOLDOUTS below names each counted
 call of another agent function and where its assertion is checked, and the test fails when the recording counts
 one it does not name (a hold-out is never silent). Each recorded call is replayed here through PBAgentRead on: a
 session over that version, or the session itself (_entityreplay.st answerOf:), in sixteen parts, at most four at
 a time (_agentreplay_part.st: one process alone outgrows the runner's 600 s; P3-42), and compared whole with
 rc6's through compare_semantic.py --strict: rows, terms, caveats, diagnostics, trust, version and refusal texts
 (through rc6_refusal_texts.tsv), and explain and terms too: the agent's fn is agent_query, not query, so the
 comparator exempts neither (the agent's terms carry each element's sensitivity and why it was withheld).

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

| c tree replay made holdouts counted run6 requests spaces starts weights total sum cuts parts partWeight order run failed times joined |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].
tree := (OSProcess command: 'mktemp -d') trimSeparators.
replay := EntityReadReplay in: tree.
[
made := QueryChecks record: tree set: 'agent'.
c that: 'rc6 recorded the agent calls of the Task 18 rows, as pinned' is: made exitCode equals: 0.
"Each counted call of an agent function the set does not record: { test id. kind. count. where its assertion is
 checked: a test file holding a check labelled with the rc6 test's name; 'compared whole: <file>', a file that
 names the rc6 test and compares every call it records whole; or why it is not }. The one kept here:
 rc6 test_the_agent_query_gives_the_same_caveat asserts the agent's caveat equal to to_json of the session's
 definition; both calls are recorded and each compared whole with rc6's, which are equal (the rc6 test passed)."
holdouts := {
  { 'unit/test_semantic_agent_history.py::test_a_required_fields_rule_is_screened_by_its_field'. 'agent _verified_catalog'. 1. 'agent_internals.st' }.
  { 'unit/test_semantic_agent_history.py::test_a_required_fields_rule_is_screened_by_its_field'. 'agent _subject_finding'. 1. 'agent_internals.st' }.
  { 'unit/test_agent_operations.py::test_to_json'. 'agent to_json'. 4. 'agent_internals.st' }.
  { 'unit/test_agent_operations.py::test_to_json'. 'agent from_json'. 3. 'agent_internals.st' }.
  { 'unit/test_agent_operations.py::test_a_storage_failure_during_evaluation_propagates_unchanged[0]'. 'agent query: OSError'. 3. 'deferred phase-6: the test plants the OSError by monkeypatching rc6''s Python evaluate; the boundary withholds such a failure (P3-49, agent_boundary.st)' }.
  { 'unit/test_agent_operations.py::test_no_agent_operation_shows_a_stored_value_through_an_error_explain_or_terms[0]'. 'agent check_answerable'. 5. 'deferred phase-6: check_answerable' }.
  { 'unit/test_agent_operations.py::test_no_agent_operation_shows_a_stored_value_through_an_error_explain_or_terms[1]'. 'agent check_answerable'. 5. 'deferred phase-6: check_answerable' }.
  { 'unit/test_agent_operations.py::test_to_json_refuses_a_record'. 'agent to_json'. 1. 'agent_internals.st' }.
  { 'unit/test_agent_operations.py::test_the_origin_walk_keeps_tree_order_and_names_each_origin_once'. 'agent _origins'. 1. 'agent_internals.st' }.
  { 'unit/test_semantic_extent.py::test_an_extent_as_of_reads_the_entities_of_that_version'. 'agent to_json'. 1. 'agent_internals.st' }.
  { 'unit/test_semantic_unknown.py::test_the_agent_reads_them_as_json_and_receives_the_skipped_caveat'. 'agent to_json'. 2. 'agent_internals.st' }.
  { 'unit/test_semantic_unknown.py::test_the_agent_keeps_only_the_caveats_it_knows_and_may_read'. 'agent _caveats'. 1. 'agent_internals.st' }.
  { 'unit/test_semantic_audits.py::test_an_agent_query_drops_the_caveat_of_a_rule_that_reads_a_withheld_attribute'. 'agent _caveats'. 1. 'compared whole: agent_fail_closed.st' }.
  { 'unit/test_semantic_definition_changes.py::test_the_agent_query_gives_the_same_caveat'. 'agent to_json'. 1. 'compared whole: agent_replay.st' }.
  { 'unit/test_semantic_definition_changes.py::test_the_agent_redacts_a_statement_history_redacts'. 'agent history'. 1. 'deferred phase-6: history' }.
  { 'unit/test_semantic_definition_changes.py::test_m4_the_agent_judges_a_renamed_element_at_since_by_its_old_name'. 'agent _definition_screen'. 2. 'agent_internals.st' }.
  { 'unit/test_semantic_notes.py::test_an_exemption_is_shown_only_when_its_rule_is_not_withheld'. 'agent _without_query_notes'. 2. 'agent_internals.st' }.
  { 'unit/test_semantic_notes.py::test_an_unknown_description_note_kind_is_not_shown_to_agents'. 'agent _without_query_notes'. 1. 'agent_internals.st' } }.
run6 := (Import from: 'json') JSON parse: (FileReference path: tree , '/out/run.json') contents.
counted := OrderedCollection new.
(run6 at: 'tests') do: [:test |
  (test at: 'unrecorded') keysAndValuesDo: [:kind :count |
    (#('agent raw ' 'agent baseline ' 'agent unopened ') anySatisfy: [:prefix | kind beginsWith: prefix]) ifFalse: [
      ((kind beginsWith: 'agent ') or: [kind includesSubstring: ':']) ifTrue: [
        counted add: { test at: 'id'. kind. count }]]]].
c that: 'every counted call of an agent function the set does not record is a named hold-out (HOLDOUTS)' is:
  (counted collect: [:each | (each at: 1) , ' ' , (each at: 2) , ' ' , (each at: 3) printString]) asSet
  equals: (holdouts collect: [:each | (each at: 1) , ' ' , (each at: 2) , ' ' , (each at: 3) printString]) asSet.
c that: 'each hold-out checked in a test file has a check labelled with the rc6 test''s name there' is:
  ((holdouts select: [:each | (each at: 4) endsWith: '.st']) reject: [:each |
    | name where |
    name := ((each at: 1) subStrings: ':') last.
    (name includes: $[) ifTrue: [name := name copyFrom: 1 to: (name indexOf: $[) - 1].
    where := each at: 4.
    (where beginsWith: 'compared whole: ')
      ifTrue: [(FileReference path: (where copyFrom: 17 to: where size)) contents includesSubstring: 'rc6 ' , name]
      ifFalse: [(FileReference path: where) contents includesSubstring: 'that: ''rc6 ' , name]]) size
  equals: 0.
requests := replay requests.
"The replay is cut where the space changes, so a space is read by one process only: each space's requests must be
 contiguous in the recording (checked, never assumed). Opening and verifying a space's catalog is what a call costs
 most (about 1 s, 8 s for an ERP space), so each run of requests weighs 1, or 8 when it names an ERP type, plus 1/25
 per call; the runs are packed in order into 16 parts of about equal weight, and the parts are replayed by at most
 min(4, nproc / 2, MemAvailable / 1.2 GB) _agentreplay_part.st processes at once (xargs -P, the heaviest part first),
 then joined in order into actual.jsonl. A part that exits non-zero fails the test with its log (P3-42)."
spaces := requests collect: [:r | r at: 'space' ifAbsent: [nil]].
starts := (1 to: requests size) select: [:i | i = 1 or: [(spaces at: i) ~= (spaces at: i - 1)]].
c that: 'each space''s requests are contiguous in the recording (one process reads a space)' is:
  (starts collect: [:i | spaces at: i]) asSet size equals: starts size.
weights := (1 to: starts size) collect: [:k |
  | first last erp |
  first := starts at: k.
  last := k = starts size ifTrue: [requests size] ifFalse: [(starts at: k + 1) - 1].
  erp := (first to: last) anySatisfy: [:j | ((requests at: j) at: 'args' ifAbsent: ['']) printString includesSubstring: 'erp.'].
  (erp ifTrue: [8] ifFalse: [1]) + ((last - first + 1) / 25)].
total := weights inject: 0 into: [:a :b | a + b].
cuts := OrderedCollection with: 1.
sum := 0.
1 to: starts size do: [:k |
  (sum >= (total * cuts size / 16) and: [(starts at: k) > cuts last]) ifTrue: [cuts add: (starts at: k)].
  sum := sum + (weights at: k)].
parts := (1 to: cuts size) asArray collect: [:k |
  { cuts at: k. k = cuts size ifTrue: [requests size] ifFalse: [(cuts at: k + 1) - 1] }].
partWeight := [:part | (1 to: starts size) inject: 0 into: [:a :k |
  ((starts at: k) between: part first and: part last) ifTrue: [a + (weights at: k)] ifFalse: [a]]].
order := parts asSortedCollection: [:a :b | (partWeight value: a) >= (partWeight value: b)].
run := OSProcess run: 'bash' arguments: { '-c'.
  'tree=$1; shift; '
    , 'workers=4; half=$(( $(nproc) / 2 )); mem=$(awk ''/^MemAvailable:/ { print int($2 / 1258291) }'' /proc/meminfo); '
    , '[ "$half" -lt "$workers" ] && workers=$half; [ "$mem" -lt "$workers" ] && workers=$mem; [ "$workers" -lt 1 ] && workers=1; '
    , 'echo "$workers" > "$tree/workers"; '
    , 'printf ''%s %s\n'' "$@" | xargs -P "$workers" -n 2 bash -c '
    , '''t=$0; if [ -x /usr/bin/time ]; then /usr/bin/time -f "%e %M" -o "$t/time-$1" "$PROTOST" _agentreplay_part.st "$t" "$1" "$2" > "$t/part-$1.log" 2>&1; '
    , 'else "$PROTOST" _agentreplay_part.st "$t" "$1" "$2" > "$t/part-$1.log" 2>&1; fi; echo $? > "$t/status-$1"'' "$tree"'.
  'agent-replay'. tree } , (order inject: #() into: [:all :part | all , { part first printString. part last printString }]).
failed := parts reject: [:part |
  | status |
  status := FileReference path: tree , '/status-' , part first printString.
  status exists and: [status contents trimSeparators = '0']].
failed do: [:part |
  | log |
  ('part ' , part first printString , '-' , part last printString , ' failed; its log:') displayNl.
  log := FileReference path: tree , '/part-' , part first printString , '.log'.
  log exists ifTrue: [log contents displayNl]].
c that: 'every replay part exits 0' is: failed size equals: 0.
times := parts collect: [:part |
  | file |
  file := FileReference path: tree , '/time-' , part first printString.
  file exists
    ifTrue: [part first printString , '-' , part last printString , ' ' , file contents trimSeparators]
    ifFalse: [part first printString , '-' , part last printString , ' (no time)']].
('replay: ' , parts size printString , ' parts, at most ' , (FileReference path: tree , '/workers') contents trimSeparators
  , ' at once; per part: requests, seconds, peak RSS KB: ' , (times inject: '' into: [:a :t | a , t , '; '])) displayNl.
joined := WriteStream on: String new.
parts do: [:part |
  | file |
  file := FileReference path: tree , '/actual-' , part first printString , '.jsonl'.
  file exists ifTrue: [joined nextPutAll: file contents]].
(FileReference path: tree , '/actual.jsonl') contents: joined contents.
c that: 'every recorded agent call is answered here' is:
  (joined contents subStrings: (String with: Character lf)) size equals: requests size.
c that: 'every agent call answers as rc6''s (compare_semantic.py --strict)' is: (QueryChecks compare: tree) equals: 0.
c report displayNl]
  ensure: [
    replay close.
    (FileReference path: tree) deleteAll].
