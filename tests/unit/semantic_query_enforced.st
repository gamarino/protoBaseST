"EXPECT: ok 6"
"The answers over enforced values rc6's two enforced-list tests assert (plan phase 3, Task 15, fix round 1: the set
 enforced, split from semantic_query_diagnostics.st so that each replay fits the runner's 600 s; each of their 14
 parameter sets builds its own ERP space): test_an_enforced_list_answers_a_comparison_that_depends_on_the_data_with_a_warning
 and test_an_enforced_list_refuses_a_comparison_that_can_never_hold. ../interop/_rc6_entity_reads.sh record OUT
 enforced runs them with the rc6 venv and records every SemanticSession.query call they make themselves
 (py_rc6_entity_reads.py, pinned by count and SHA-256; the agent's query and check_query calls are counted as
 unrecorded, plan Task 18). Each call is replayed (_entityreplay.st) and compared whole with rc6's through
 compare_semantic.py --strict, then explain and terms as JSON values.

 SKIP without the rc6 interop venv."

Import from: 'protobase'.
Import from: '_check'.
Import from: '_entityreplay'.
Import from: '_querychecks'.
Import from: '../conformance/_rc6_typed_args'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: 'protobase/modules/erp_rules'.

| c tree replay made |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].
tree := (OSProcess command: 'mktemp -d') trimSeparators.
replay := EntityReadReplay in: tree.
[
made := QueryChecks record: tree set: 'enforced'.
c that: 'rc6 recorded the queries of its enforced-list tests, as pinned' is: made exitCode equals: 0.
c that: 'the enforced recording: calls, tests, pending, unrecorded (the agent''s calls, plan Task 18)'
  is: (QueryChecks recordedLine: made) equals: 'recorded 14 reads of 14 tests (0 pending, 37 unrecorded)'.
c that: 'every recorded enforced-list query is answered here' is: replay writeActual equals: replay requests size.
c that: 'every enforced-list query answers as rc6''s, refusals, diagnostics and caveats included (compare_semantic.py --strict)'
  is: (QueryChecks compare: tree) equals: 0.
c that: 'every enforced-list query plan is rc6''s (explain, key order aside)'
  is: (QueryChecks sameJson: tree key: 'explain') equals: true.
c that: 'every enforced-list query reads rc6''s terms (key order aside)'
  is: (QueryChecks sameJson: tree key: 'terms') equals: true.
c report displayNl]
  ensure: [
    replay close.
    (FileReference path: tree) deleteAll].
