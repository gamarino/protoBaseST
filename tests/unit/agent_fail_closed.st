"EXPECT: ok 4"
"The agent's fail-closed paths and the rows whose rc6 test builds a database of its own (plan phase 3, Task 18 fix
 round 1): ../interop/_rc6_agent_spaces.sh record OUT builds, with rc6's own test helpers and the rc6 venv, the
 stores of these rc6 tests over FileStorages, makes the calls each test makes in catalog mode, checks the test's own
 assertions on rc6's outcome and records rc6's answers (pinned by count and SHA-256; py_rc6_agent_spaces.py):

   rc6 test_a_member_of_another_type_than_its_role_or_cell_declares_refuses_the_query (mode catalog): the twelve
       probes over _mistyped_db, each a content-free ProtoCorruptionError, never a yes or no about Bob's name;
   rc6 test_a_damaged_sensitivity_refuses_to_serve_never_serves_everything (mapping code, catalog mode): a stored
       sensitivity outside its enumeration refuses to serve;
   rc6 test_a_code_difference_reaches_the_agent_without_stored_catalog_values: list_entities, describe and query
       told the kind only (PBAgentRead _verifiedCatalog:operation:);
   rc6 test_a_corrupt_store_reaches_the_agent_by_its_kind_only (catalog mode): PBAgentRead boundary:do:;
   rc6 test_the_evaluator_describes_a_record_or_a_collection_by_kind: PBExpressionEvaluator describeOperand: of
       its seven operands (its session query is replayed by agent_replay.st);
   rc6 test_an_agent_query_drops_the_caveat_of_a_rule_that_reads_a_withheld_attribute: the agent query,
       PBAgentPolicy ruleWithheld: and PBAgentRead caveats:policy:definitions:;
   rc6 test_describe_and_the_verbalization_call_an_enforced_relationship_rule_structural: the constraints the
       session's describe gives acme.rel.Stock and its verbalization;
   rc6 test_the_raw_engine_refuses_an_extent and test_a_program_query_refuses_it_too_and_diagnose_reports_it:
       PBSemanticQueryEngine queryStored:tree: over a snapshot (P3-43).

 A store an rc6 test damages at read time is written damaged by the builder, so this process reads the store the
 test reads. Each call is replayed here over the recorded version and compared whole with rc6's through
 compare_semantic.py --strict. The operator's log of these tests (caplog) is a permanent deviation (P3-35 (4)), and
 their raw-mode halves are phase 6's.

 SKIP without the rc6 interop venv."

Import from: 'protobase'.
Import from: '_check'.
Import from: '_entityreplay'.
Import from: '_acmefixtures'.
Import from: '../conformance/_rc6_typed_args'.
Import from: 'protobase/modules/acme_sales'.

EntityReadReplay subclass: #FailClosedReplay.

"The calls of the builder that are no agent operation (the internals the rc6 tests assert on)."
FailClosedReplay >> _task13: aFn request: aRequest reader: aReader
  | args snapshot policy |
  args := aRequest at: 'args'.
  snapshot := self snapshotOf: aRequest.
  aFn = 'describe_operand' ifTrue: [^ PBExpressionEvaluator describeOperand: (self operand: (args at: 'operand') reader: aReader)].
  aFn = 'rule_withheld' ifTrue: [
    policy := PBAgentPolicy read: (PBAgentWithholding on: aReader session _verified) current: nil.
    ^ policy ruleWithheld: (args at: 'rule')].
  aFn = 'caveats' ifTrue: [
    policy := PBAgentPolicy read: (PBAgentWithholding on: aReader session _verified) current: nil.
    ^ PBAgentRead caveats: (args at: 'caveats') policy: policy definitions: nil].
  aFn = 'describe_constraints' ifTrue: [^ (aReader session describe: (args at: 'type_name')) at: 'constraints'].
  aFn = 'verbalization' ifTrue: [^ aReader session verbalization: (args at: 'type_name')].
  aFn = 'query_stored' ifTrue: [
    ^ PBSemanticQueryEngine queryStored: snapshot tree: (Rc6TypedArgs decode: (args at: 'tree'))].
  ^ super _task13: aFn request: aRequest reader: aReader.

"The operand a describe_operand call names: the record of a cell (as the session reads it: rc6's get_mutable reads
 the record with its type's class), a tuple or a list of it, a handle, a decimal, or a plain value."
FailClosedReplay >> operand: aSpec reader: aReader
  | record |
  (aSpec isKindOf: Dictionary) ifFalse: [^ aSpec].
  (aSpec includesKey: 'handle') ifTrue: [^ PBMutableObject name: (aSpec at: 'handle')].
  (aSpec includesKey: 'decimal') ifTrue: [^ Decimal fromString: (aSpec at: 'decimal')].
  record := (aReader versionAt: (aSpec at: aSpec keys asArray first)) record.
  (aSpec includesKey: 'tuple') ifTrue: [^ PBTuple withAll: { record }].
  (aSpec includesKey: 'list') ifTrue: [^ { record }].
  ^ record.

| c tree replay made requests actual compared |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].
tree := (OSProcess command: 'mktemp -d') trimSeparators.
replay := FailClosedReplay in: tree.
[
made := OSProcess run: 'bash' arguments: { '../interop/_rc6_agent_spaces.sh'. 'record'. tree }.
made output displayNl.
made exitCode = 0 ifFalse: [made errorOutput displayNl].
c that: 'rc6 built the stores of the fail-closed rows and recorded their calls, as pinned' is: made exitCode equals: 0.
requests := replay requests.
replay writeActual.
actual := (FileReference path: tree , '/actual.jsonl') contents.
c that: 'every recorded call is answered here' is:
  (actual subStrings: (String with: Character lf)) size equals: requests size.
c that: 'no answer or refusal here holds the stored marker SNTNL (nor Bob''s name)' is:
  ((actual includesSubstring: 'SNTNL') or: [actual includesSubstring: 'Bob']) equals: false.
compared := OSProcess run: 'bash' arguments: { '../interop/_rc6_agent_spaces.sh'. 'compare'. tree }.
compared output displayNl.
compared exitCode = 0 ifFalse: [compared errorOutput displayNl].
c that: 'every call answers as rc6''s (compare_semantic.py --strict)' is: compared exitCode equals: 0.
c report displayNl]
  ensure: [
    replay close.
    (FileReference path: tree) deleteAll].
