"EXPECT: ok 13"
"What a semantic query is judged by before and beside its rows, on the ERP database of the model track (plan phase
 3, Task 15; the rest is semantic_query_checks.st).

 On the ERP database of the model track (examples/model/build_erp.py, built by rc6 into a mktemp -d directory), what
 chapters M5 and M6 assume (plan Task 15, 'Assumed by the M5/M6 drafts'): ../interop/py_rc6_query_checks.py records
 rc6's answers to 14 queries at versions 5 and 9, pinned by their count and the SHA-256 of their normal form. Each is
 replayed and compared whole, and the fragments the chapters' programs check are checked here: the refusal texts
 ('can never hold', 'values of different kinds are never equal or ordered', 'group terms or ''aggregate'', not',
 '''aggregate'' needs a', 'later than the version the query reads'), the single undeclared_value warning of the
 stages 'closed' and 'Won' (its repair listing the five stages), the single mixed_units warning of a sum of
 erp.SalesOrder.total, the valid_time_unrestricted caveat of the gadget's agreements without a date and none at a
 date, the definition_changed caveat of the totals by business unit since version 5 read at 9 (element, changed,
 paths, two statements of version 9 accepted by the glossary review, reason nil), the same rows at version 5, no
 caveat at version 5 since 5, and none over the products since 5 after the rename (names are not compared).

 SKIP without the rc6 interop venv."

Import from: 'protobase'.
Import from: '_check'.
Import from: '_entityreplay'.
Import from: '../conformance/_rc6_typed_args'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.

| c json erpTree erpReplay made pinned out labels answerOf outcomeOf answer caveat statements diagnostics |
c := Check new.
json := (Import from: 'json') JSON.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].
erpTree := (OSProcess command: 'mktemp -d') trimSeparators.
erpReplay := EntityReadReplay in: erpTree.
[
"--- the ERP database of the model track (M5 and M6) ---------------------------------------------------------------"

made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && export PROTOBASE_REPO=../interop/.venv-rc6/protobase PYTHONPATH= PYTHONDONTWRITEBYTECODE=1 && "$PY_RC6" ../../examples/model/build_erp.py "$1" > /dev/null && "$PY_RC6" ../interop/py_rc6_query_checks.py "$1" "$2"'.
  'build'. erpTree , '/space'. erpTree , '/recorded.jsonl' }.
c that: 'rc6 built the ERP database and answered the chapters'' checked queries' is: made exitCode equals: 0.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].
pinned := json parse: (made output lines detect: [:l | l beginsWith: '{'] ifNone: ['{}']).
c that: 'the ERP checks recording is pinned: its count and the SHA-256 of its normal form'
  is: { pinned at: 'calls' ifAbsent: [nil]. pinned at: 'sha256' ifAbsent: [nil] }
  equals: #(14 '85b8e9bbce63bf65f0fb0bbdd01c7a2c1b5d19bdab5743ec500d227ed9e988bb').
"recorded.jsonl as the replay's requests (fn query, the space, database erp, the version's ref, the session date)
 and expected.jsonl."
out := WriteStream on: String new.
(erpReplay lines: 'recorded.jsonl') do: [:r |
    | one |
    one := Dictionary new.
    one at: 'fn' put: 'query'; at: 'space' put: erpTree , '/space'; at: 'database' put: 'erp';
      at: 'ref' put: (r at: 'ref'); at: 'tree' put: (r at: 'tree'); at: 'members' put: (r at: 'members').
    (r includesKey: 'valid_at') ifTrue: [one at: 'valid_at' put: (r at: 'valid_at')].
    PBSemanticJson writeJson: one on: out.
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
c that: 'every ERP checked query is answered here' is: erpReplay writeActual equals: 14.
made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && "$PY_RC6" -I ../interop/compare_semantic.py "$1/expected.jsonl" "$1/actual.jsonl" --strict --call query'.
  'compare'. erpTree }.
made output displayNl.
c that: 'every ERP checked query answers as rc6''s (compare_semantic.py --strict --call query)' is: made exitCode equals: 0.

"The answers themselves, not their JSON form: aLabel's query run here, or the text of its refusal."
labels := (erpReplay lines: 'recorded.jsonl') collect: [:r | r at: 'label'].
answerOf := [:aLabel | | one |
  one := erpReplay requests at: (labels indexOf: aLabel).
  (erpReplay sessionOf: one) query: (Rc6TypedArgs decode: (one at: 'tree'))].
outcomeOf := [:aLabel | [answerOf value: aLabel] on: PBDBError do: [:e | e return: e messageText]].
c that: 'M5 example 3 and M6: the refusals before reading, each with the fragment the program checks'
  is: ({ 'M5 example 3: an order state outside the enforced values' -> 'can never hold'.
      'M5 example 3: an order date compared with a text' -> 'values of different kinds are never equal or ordered'.
      'M5 example 3: a grouped order_by on the path ''aggregate''' -> 'group terms or ''aggregate'', not'.
      'M5 example 3: the aggregate term without group_by' -> '''aggregate'' needs a'.
      'M6: a since later than the version read' -> 'later than the version the query reads' } collect: [:pair |
    | found |
    found := outcomeOf value: pair key.
    found isString and: [found includesSubstring: pair value]])
  equals: #(true true true true true).
c that: 'M5 example 3: the refusals are PBValidationError'
  is: ({ 'M5 example 3: an order state outside the enforced values'. 'M5 example 3: an order date compared with a text'.
      'M6: a since later than the version read' } collect: [:label |
    [answerOf value: label. 'answered'] on: PBValidationError do: [:e | e return: 'refused']])
  equals: #('refused' 'refused' 'refused').
c that: 'M5: the stages ''closed'' and ''Won'' run, no rows, one undeclared_value warning listing the five stages'
  is: ({ 'M5: Ann''s deals at the stage ''closed'''. 'M5: Ann''s deals at the stage ''Won''' } collect: [:label |
    answer := answerOf value: label.
    diagnostics := answer at: 'diagnostics'.
    { (answer at: 'rows') size. diagnostics size. (diagnostics first at: 'code'). (diagnostics first at: 'severity').
      (diagnostics first at: 'repair') includesSubstring: '''lead'', ''qualified'', ''proposal'', ''won'', ''lost''' }])
  equals: #(#(0 1 'undeclared_value' 'warning' true) #(0 1 'undeclared_value' 'warning' true)).
answer := answerOf value: 'M5: the sum of the orders'' totals'.
c that: 'M5: a sum of erp.SalesOrder.total carries exactly one diagnostic, a mixed_units warning, unit not checked'
  is: { (answer at: 'diagnostics') size. ((answer at: 'diagnostics') first at: 'code').
    ((answer at: 'diagnostics') first at: 'severity').
    ((answer at: 'diagnostics') first at: 'repair') beginsWith: 'unit not checked' }
  equals: #(1 'mixed_units' 'warning' true).
c that: 'M6: the gadget''s agreements carry one valid_time_unrestricted caveat without a date, none at one'
  is: { ((answerOf value: 'M6: the gadget''s agreements without a date') at: 'caveats') collect: [:each |
      { each at: 'kind'. each at: 'type_name' }].
    (answerOf value: 'M6: the gadget''s agreements at 2026-07-01') includesKey: 'caveats' }
  equals: #(#(#('valid_time_unrestricted' 'erp.PriceAgreement')) false).
answer := answerOf value: 'M6: the totals by business unit since 5, read at 9'.
caveat := (answer at: 'caveats') first.
statements := caveat at: 'statements'.
c that: 'M6: since 5 read at 9, one definition_changed caveat: element, changed, paths, since, version'
  is: { (answer at: 'caveats') size. caveat at: 'kind'. caveat at: 'element'. (caveat at: 'changed') asArray.
    (caveat at: 'paths') asArray. (caveat at: 'since') at: 'number'. (caveat at: 'version') at: 'number' }
  equals: #(1 'definition_changed' 'erp.SalesOrder.total' #('qualified_definitions') #('/aggregate/1') 5 9).
c that: 'M6: its two statements, each of version 9, accepted, attributed to the glossary review, no reason'
  is: (statements collect: [:each |
    { (each at: 'version') at: 'number'. each at: 'status'. (each at: 'attribution') at: 'agent'.
      (each at: 'attribution') at: 'activity'. (each at: 'attribution') size. each at: 'reason' }])
  equals: #(#(9 'accepted' 'sales-glossary' 'glossary review' 2 nil) #(9 'accepted' 'sales-glossary' 'glossary review' 2 nil)).
c that: 'M6: the rows since 5 read at 9 are version 5''s; read at 5 since 5 there is no caveat'
  is: { (PBSemanticJson toJson: (answer at: 'rows')) = (PBSemanticJson toJson:
      ((answerOf value: 'M6: the totals by business unit, read at 5') at: 'rows')).
    (answerOf value: 'M6: the totals by business unit since 5, read at 5') includesKey: 'caveats' }
  equals: #(true false).
c that: 'M6: a since over the products after the rename carries no caveat (names are not compared)'
  is: ((answerOf value: 'M6: the products'' codes since 5, read at 9') includesKey: 'caveats') equals: false.
c report displayNl]
  ensure: [
    erpReplay close.
    (FileReference path: erpTree) deleteAll].
