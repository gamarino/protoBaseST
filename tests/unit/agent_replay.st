"EXPECT: ok 3"
"The agent operations of the step-6 subset over what rc6's own tests ask of them (plan phase 3, Task 18):
 ../interop/_rc6_entity_reads.sh record OUT agent runs the rc6 test functions of every checklist row deferred to
 Task 18 (py_rc6_entity_reads.py AGENT_TESTS) with the rc6 venv and records each call of the agent's list_entities,
 describe, query and check_query a test function makes itself, with the version it read, its arguments and rc6's
 answer or refusal (pinned by count and SHA-256). A call in raw mode or of the experiment's baseline (the agent
 beyond the step-6 subset, phase 6) is counted as unrecorded, never replayed. Each recorded call is replayed here
 through PBAgentRead on: a session over that version (_entityreplay.st agentAnswerOf:), in eight processes side by
 side (_agentreplay_part.st: one process alone outgrows the runner's 600 s), and compared whole with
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

| c tree replay made requests starts cuts parts run joined |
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
requests := replay requests.
"Eight parts of about as many spaces each (opening a space is what a call costs most; one test reads one space six
 hundred times), each cut where the space changes (a space is read by one process only), replayed side by side by
 _agentreplay_part.st, then joined in order into actual.jsonl."
starts := (1 to: requests size) select: [:i | i = 1 or: [((requests at: i) at: 'space') ~= ((requests at: i - 1) at: 'space')]].
cuts := OrderedCollection with: 1.
1 to: 7 do: [:k |
  | at |
  at := starts at: (starts size * k // 8) + 1.
  at > cuts last ifTrue: [cuts add: at]].
parts := (1 to: cuts size) asArray collect: [:k |
  { cuts at: k. k = cuts size ifTrue: [requests size] ifFalse: [(cuts at: k + 1) - 1] }].
run := OSProcess run: 'bash' arguments: { '-c'.
  'tree=$1; shift; while [ $# -gt 0 ]; do "$PROTOST" _agentreplay_part.st "$tree" "$1" "$2" > "$tree/part-$1.log" 2>&1 & shift 2; done; '
    , 'status=0; for job in $(jobs -p); do wait "$job" || status=1; done; exit $status'.
  'agent-replay'. tree } , (parts inject: #() into: [:all :part | all , { part first printString. part last printString }]).
run exitCode = 0 ifFalse: [
  parts do: [:part | ((FileReference path: tree , '/part-' , part first printString , '.log') contents) displayNl]].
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
