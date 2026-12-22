"EXPECT: ok 41"
"The rc6 tests of the step-6 agent subset that call no agent operation themselves (plan phase 3, Task 18), so the
 agent set of ../interop/py_rc6_entity_reads.py records nothing for them: each is ported here with its own inputs
 and its own assertions (the expected values are those the rc6 test asserts). The inputs that come from a database
 come from the demo's (rc6's docs/kit/semantic/semantic_demo.py --workdir, built under one mktemp -d with the kit of
 the venv archive), whose catalog holds acme_sales as the rc6 fixtures db and db_with_unknown_limits do; the uml
 fixture's two ends are built from their declared cardinalities.

 SKIP without the rc6 interop venv."

Import from: 'protobase'.
Import from: '_check'.
Import from: 'decimal'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.

Object subclass: #AgentRulePolicy instanceVariableNames: 'withheld'.
AgentRulePolicy class >> withholding: aNames
  ^ self basicNew _setWithheld: aNames.
AgentRulePolicy >> _setWithheld: aNames
  withheld := aNames.
AgentRulePolicy >> ruleWithheld: aRule
  ^ withheld includes: aRule.

| c work made space db session model json jsonOf agentJson withholding policy many tree found answer notes copyModel order
  customer link now then screen caveat tr record company |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].
json := (Import from: 'json') JSON.
jsonOf := [:aValue | | out | out := WriteStream on: String new. PBSemanticJson writeJson: (PBSemanticJson toJson: aValue) on: out.
  json parse: out contents].
order := 'acme.sales.Order'.
customer := 'acme.sales.Customer'.

"--- no database -------------------------------------------------------------------------------------------------"

"rc6 test_the_origin_walk_keeps_tree_order_and_names_each_origin_once."
many := OrderedCollection with: 'or'.
0 to: 4999 do: [:i | many add: { '=='. { 'count'. { 'root'. 'r' , (i \\ 50) printString } }. #('const' 0) }].
tree := Dictionary new.
tree at: 'from' put: #('via' #('cell' 'c') 'x');
  at: 'where' put: many asArray;
  at: 'aggregate' put: #('sum' #('count' #('via' #('cell' 'c') 'y'))).
found := PBAgentRead origins: tree.
c that: 'rc6 test_the_origin_walk_keeps_tree_order_and_names_each_origin_once: the origins in tree order, once each'
  is: (found collect: [:each | { each first. each at: 2 } ])
  equals: ({ #('cell' 'c') } , ((0 to: 49) collect: [:i | { 'root'. 'r' , i printString } ])) asArray.
c that: 'rc6 test_the_origin_walk_keeps_tree_order_and_names_each_origin_once: the parts of the first two'
  is: ((found first: 2) collect: [:each | each last]) equals: #('the query''s ''from''' 'the query''s ''where''').

"rc6 test_to_json."
c that: 'rc6 test_to_json: a decimal, a date, a cell and plain values'
  is: { PBAgentRead toJson: (Decimal fromString: '10.50').
    PBAgentRead toJson: (PBSemanticJson fromJson: (Dictionary new at: 'date' put: '2026-06-01'; yourself) kind: 'query').
    PBAgentRead toJson: (PBMutableObject name: 'acme.sales.Order#' , (String new: 32 withAll: $0)).
    PBAgentRead toJson: (Dictionary new at: 'a' put: { 1. true. nil. 'x' }; yourself) }
  equals: { '10.50'. '2026-06-01'.
    Dictionary new at: 'cell' put: 'acme.sales.Order#' , (String new: 32 withAll: $0); yourself.
    Dictionary new at: 'a' put: { 1. true. nil. 'x' }; yourself }.
c that: 'rc6 test_to_json: from_json reads a decimal, a date and a cell'
  is: { PBSemanticJson fromJson: (Dictionary new at: 'decimal' put: '10.50'; yourself) kind: 'query'.
    (PBSemanticJson fromJson: (Dictionary new at: 'date' put: '2026-06-01'; yourself) kind: 'query') printString.
    (PBSemanticJson fromJson: (Dictionary new at: 'cell' put: 'c'; yourself) kind: 'query') = (PBMutableObject name: 'c') }
  equals: { Decimal fromString: '10.50'. (PBSemanticJson fromJson: (Dictionary new at: 'date' put: '2026-06-01'; yourself)
    kind: 'record') printString. true }.

"rc6 test_agent_operations.py::test_outside_agent_queries_a_comparison_across_kinds_stays_false (plan Task 22): its
 evaluate assertion, checked here (D28: a comparison across kinds is false, never a failure); its two session
 queries (the refusal of the comparison across declared kinds, D93, and the count over an absent root) are recorded
 and replayed by semantic_query_checks.st."
c that: 'rc6 test_outside_agent_queries_a_comparison_across_kinds_stays_false: a date compared with a text evaluates to false'
  is: (PBExpressionEvaluator
    evaluate: { '>='. { 'const'. PBSemanticJson fromJson: (Dictionary new at: 'date' put: '2026-06-01'; yourself) kind: 'query' }.
      #('const' '2026-01-01') }
    element: nil)
  equals: false.

"rc6 test_an_extent_as_of_reads_the_entities_of_that_version and
 test_the_agent_reads_them_as_json_and_receives_the_skipped_caveat: the to_json calls they make themselves (the
 agent query each passes the first to is replayed by agent_replay.st)."
c that: 'rc6 test_an_extent_as_of_reads_the_entities_of_that_version: to_json of a version ref is its bytes form'
  is: (PBAgentRead toJson: #[1 2 250]) equals: (Dictionary new at: 'bytes' put: #[1 2 250] base64Encoded; yourself).
c that: 'rc6 test_the_agent_reads_them_as_json_and_receives_the_skipped_caveat: to_json of UNKNOWN and NO_VALUE'
  is: { PBAgentRead toJson: PBUnknown default. PBAgentRead toJson: PBNoValue default }
  equals: { Dictionary new at: 'unknown' put: true; yourself. Dictionary new at: 'no_value' put: true; yourself }.

"rc6 test_an_unknown_description_note_kind_is_not_shown_to_agents (no policy)."
answer := Dictionary new.
answer at: 'type_name' put: customer;
  at: 'notes' put: (Dictionary new at: customer put: (Dictionary new
    at: 'scope_note' put: (Dictionary new at: 'en' put: 'x'; yourself);
    at: 'verified_query' put: { Dictionary new };
    at: 'a_future_kind' put: 'data'; yourself); yourself).
c that: 'rc6 test_an_unknown_description_note_kind_is_not_shown_to_agents: only the scope note is kept'
  is: (jsonOf value: ((PBAgentRead _withoutQueryNotes: answer policy: nil) at: 'notes'))
  equals: (Dictionary new at: customer put: (Dictionary new at: 'scope_note' put: (Dictionary new at: 'en' put: 'x'; yourself);
    yourself); yourself).

"rc6 test_an_exemption_is_shown_only_when_its_rule_is_not_withheld."
notes := [:aPolicy | | given |
  given := Dictionary new.
  given at: 'notes' put: (Dictionary new
    at: 'T.open' put: (Dictionary new at: 'rule_exception' put: #(#('T#1' 'why')); yourself);
    at: 'T.secret' put: (Dictionary new at: 'rule_exception' put: #(#('T#2' 'why')); yourself); yourself).
  jsonOf value: ((PBAgentRead _withoutQueryNotes: given policy: aPolicy) at: 'notes' ifAbsent: [Dictionary new])].
c that: 'rc6 test_an_exemption_is_shown_only_when_its_rule_is_not_withheld: the exemption of the open rule only'
  is: (notes value: (AgentRulePolicy withholding: #('T.secret')))
  equals: (Dictionary new at: 'T.open' put: (Dictionary new at: 'rule_exception' put: #(#('T#1' 'why')); yourself); yourself).
c that: 'rc6 test_an_exemption_is_shown_only_when_its_rule_is_not_withheld: no policy, none (fail closed)'
  is: (notes value: nil) equals: Dictionary new.

"rc6 test_m4_the_agent_judges_a_renamed_element_at_since_by_its_old_name."
now := json parse: '{"entities": {"t.T": {"attributes": [{"name": "total", "kind": "field", "aliases": ["note"]}]}}}'.
then := json parse: '{"entities": {"t.T": {"attributes": [{"name": "note", "kind": "field", "sensitivity": "personal"}]}}}'.
caveat := json parse: '{"kind": "definition_changed", "element": "t.T.total", "since": {"number": 1, "ref": "r"}, '
  , '"version": {"number": 2, "ref": "s"}, "changed": ["sensitivity"], "paths": ["/where"], "statements": []}'.
screen := PBAgentRead definitionScreen: (PBAgentPolicy read: (PBAgentWithholding on: now) current: nil)
  modelAt: [:ref | then] redaction: [:id | nil].
c that: 'rc6 test_m4_the_agent_judges_a_renamed_element_at_since_by_its_old_name: personal at since, never named'
  is: (screen value: caveat) equals: nil.
((((then at: 'entities') at: 't.T') at: 'attributes') first) at: 'sensitivity' put: 'internal'.
screen := PBAgentRead definitionScreen: (PBAgentPolicy read: (PBAgentWithholding on: now) current: nil)
  modelAt: [:ref | then] redaction: [:id | nil].
c that: 'rc6 test_m4_the_agent_judges_a_renamed_element_at_since_by_its_old_name: internal at since, kept as it is'
  is: (jsonOf value: (screen value: caveat)) equals: caveat.

"rc6 test_an_open_bound_is_verbalized: the ends of acme_uml.py's Team.members (0..1-to-2..5)."
model := Dictionary new.
model at: 'entities' put: Dictionary new.
found := (PBRelationDescriptor named: 'members' target: 'acme.uml.Player'
  with: { 'cardinality' -> '0..1-to-2..5'. 'inverse' -> 'team' }) element.
(model at: 'entities')
  at: 'acme.uml.Team' put: (Dictionary new at: 'attributes' put: { Dictionary new
    at: 'name' put: 'members'; at: 'target' put: 'acme.uml.Player'; at: 'cardinality' put: (found at: 'cardinality'); yourself };
    yourself);
  at: 'acme.uml.Player' put: (Dictionary new at: 'attributes' put: { Dictionary new
    at: 'name' put: 'team'; at: 'target' put: 'acme.uml.Team'; at: 'cardinality' put: (found at: 'inverse_cardinality');
    yourself }; yourself).
found := (PBSemanticSession verbalize: model type: 'acme.uml.Team' language: 'en')
  , (PBSemanticSession verbalize: model type: 'acme.uml.Player' language: 'en').
c that: 'rc6 test_an_open_bound_is_verbalized: from 2 to 5 members, at most one team'
  isTrue: ((found includes: 'Each Team has from 2 to 5 members: a Player.')
    and: [found includes: 'Each Player has at most one team: a Team.']).

"--- the demo's database ------------------------------------------------------------------------------------------"

work := (OSProcess command: 'mktemp -d') trimSeparators.
space := nil.
[
made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" '
    , '../interop/.venv-rc6/protobase/docs/kit/semantic/semantic_demo.py --workdir "$0"'.
  work , '/demo' }.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].
c that: 'rc6 built the demo''s database' is: made exitCode equals: 0.
space := PBObjectSpace storage: (PBFileStorage path: work , '/demo/space').
db := space openDatabase: 'acme'.
session := (db snapshotAt: db history first) semanticSession.

"rc6 test_a_required_fields_rule_is_screened_by_its_field."
withholding := PBAgentWithholding on: session _verified.
c that: 'rc6 test_a_required_fields_rule_is_screened_by_its_field: Order.number.required is not withheld'
  is: (withholding ruleWithheld: order , '.number.required') equals: false.
c that: 'rc6 test_a_required_fields_rule_is_screened_by_its_field: Customer.name.required is'
  is: (withholding ruleWithheld: customer , '.name.required') equals: true.
c that: 'rc6 test_a_required_fields_rule_is_screened_by_its_field: so under the strictest of two policies'
  is: ((PBAgentPolicy read: withholding current: withholding) ruleWithheld: customer , '.name.required') equals: true.
c that: 'rc6 test_a_required_fields_rule_is_screened_by_its_field: its subject reads nothing withheld'
  is: (PBAgentRead subjectFinding: withholding path: order , '.number.required' concepts: Dictionary new) equals: nil.

"rc6 test_the_agent_keeps_only_the_caveats_it_knows_and_may_read."
policy := PBAgentPolicy read: withholding current: nil.
found := json parse: '[{"kind": "skipped_unknown", "skipped": 1, "path": "/aggregate/1"}, '
  , '{"kind": "some_future_kind", "skipped": 2}, {"path": "/where"}, '
  , '{"kind": "skipped_unknown", "rule": "acme.sales.Customer.no_such_rule"}]'.
c that: 'rc6 test_the_agent_keeps_only_the_caveats_it_knows_and_may_read: skipped_unknown alone'
  is: (jsonOf value: (PBAgentRead caveats: found policy: policy definitions: nil)) equals: { found first }.

"rc6 test_every_cardinality_has_its_quantity and test_the_article_follows_the_letter_with_the_regular_exceptions,
 over a copy of the catalog."
copyModel := [| out | out := WriteStream on: String new. PBSemanticJson writeJson: (PBSemanticJson toJson: session catalog) on: out.
  json parse: out contents].
model := copyModel value.
link := [:cardinality | Dictionary new at: 'name' put: 'link'; at: 'target' put: customer;
  at: 'cardinality' put: cardinality; yourself].
#(#('one' 'exactly one') #('0..1' 'at most one') #('many' 'any number of') #('1..*' 'one or more')) do: [:case |
  ((model at: 'entities') at: order) at: 'attributes' put: { link value: case first }.
  c that: 'rc6 test_every_cardinality_has_its_quantity: the quantity of each cardinality'
    is: (PBSemanticSession verbalize: model type: order language: 'en')
    equals: { 'Each Order has ' , case last , ' link: a Customer.' }].
c that: 'rc6 test_every_cardinality_has_its_quantity: a language without templates is refused'
  signals: PBValidationError containing: 'There are no verbalization templates for the language ''xx'''
  during: [PBSemanticSession verbalize: model type: order language: 'xx'].
#(#('User' 'a') #('Unit' 'a') #('Order' 'an') #('Item' 'an') #('Euro' 'a') #('OneOff' 'a') #('Customer' 'a')) do: [:case |
  ((model at: 'entities') at: order) at: 'attributes' put: { link value: 'one' }.
  ((model at: 'entities') at: customer) at: 'label' put: (Dictionary new at: 'und' put: case first; yourself).
  c that: 'rc6 test_the_article_follows_the_letter_with_the_regular_exceptions: a or an by the label'
    is: (PBSemanticSession verbalize: model type: order language: 'en')
    equals: { 'Each Order has exactly one link: ' , case last , ' ' , case first , '.' }].

"rc6 test_to_json_refuses_a_record."
company := ((((PBAgentRead on: session) listEntities: 'acme.core.Company') at: 'entities')
  detect: [:entity | (entity at: 'type_name') = 'acme.core.Company']) at: 'cells'.
made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" '
    , '../interop/py_rc6_agent_json.py "$0" > "$1"'.
  work , '/demo/space'. work , '/agent_json.jsonl' }.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].
c that: 'the agent JSON recording is pinned: its values and the SHA-256 of its normal form (rc6_pin.py)'
  is: (OSProcess run: 'bash' arguments: { '-c'. 'source ../interop/env_rc6.sh && "$PY_RC6" -I ../interop/rc6_pin.py "$1" --jsonl'.
    'pin'. work , '/agent_json.jsonl' }) output trimSeparators
  equals: 'values 28 sha256 bb59e4f8e5fb4879151796fc86e7c2f892f4ce9f4892929bf0be8fd4d585c7af'.
agentJson := ((FileReference path: work , '/agent_json.jsonl') contents subStrings: (String with: Character lf))
  collect: [:l | json parse: l].
"A time read back from the agent's JSON, with or without a UTC offset (finding L203), as rc6's from_json reads it
 (time.fromisoformat), written again by toJson:, or refused with rc6's text."
(agentJson select: [:each | (each at: 'case') = 'from_json_time']) do: [:each |
  c that: 'from_json reads the time ' , (each at: 'input') , ' as rc6''s'
    is: ([Dictionary new at: 'answer' put: (PBAgentRead toJson: (PBSemanticJson fromJson: (Dictionary new
        at: 'time' put: (each at: 'input'); yourself) kind: 'query')); yourself]
      on: PBDBError do: [:e | e return: (Dictionary new at: 'refusal' put: (Dictionary new
        at: 'class' put: (PBAgentRead rc6Kind: e); at: 'text' put: e messageText; yourself); yourself)])
    equals: (each copy removeKey: 'case'; removeKey: 'input'; yourself)].
tr := db newTransaction.
[record := (PBMutableObject name: (company asSortedCollection: [:a :b | a <= b]) first) get: tr.
  c that: 'rc6 test_to_json_refuses_a_record: a record has no JSON form of its own (rc6''s class and whole text, recorded)'
    is: ([PBAgentRead toJson: { record }. nil] on: PBValidationError do: [:e |
      e return: (Dictionary new at: 'class' put: (PBAgentRead rc6Kind: e); at: 'text' put: e messageText; yourself)])
    equals: ((agentJson detect: [:each | (each at: 'case') = 'to_json_record']) copy removeKey: 'case'; yourself)]
  ensure: [tr abort].
c report displayNl]
  ensure: [
    space isNil ifFalse: [space close].
    (FileReference path: work) deleteAll].
