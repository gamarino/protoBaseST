"-- step6.st: protoBaseST's step 6 of the proto_db semantic demo (plan phase 3, Task 18) --

Run through tools/step6.sh (--path SPACE --database NAME --out FILE [--canonical FILE], absolute paths). The
counterpart of proto_db/agent/step6.py expected and write_expected: the agent's list_entities, describe and query
(PBAgentRead, agentread.st) over the current version of the database, each query tree the kit's
(docs/kit/semantic/queries.py STEP6) read with PBSemanticJson fromJson:kind: 'query' as rc6's from_json reads it,
and only what the format specification defines of an answer kept (the query, its rows and the number of the
version read). The canonical form is PBCatalogModel canonicalBytes: of the session's catalog. The JSON written is
parsed, never compared as text, by the comparators (step6.differences and test_catalog_cross_language.py)."

Import from: 'protobase'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.

| options args space db session agent companies company out queries cells widget answer stream canonical |
options := Dictionary new.
args := Smalltalk arguments asArray.
1 to: args size - 1 by: 2 do: [:i | options at: (args at: i) put: (args at: i + 1)].
#('--path' '--database' '--out') do: [:required |
  (options includesKey: required) ifFalse: [
    'usage: tools/step6.sh --path SPACE --database NAME --out FILE [--canonical FILE]' displayNl.
    Smalltalk exit: 2]].

"The kit's step-6 trees (queries.py widget_of, sold_in_june, customer_limits), in the agent's JSON form."
queries := OrderedCollection new.
queries add: 'widget' -> [:c | Dictionary new
  at: 'from' put: { 'via'. { 'cell'. c at: 'company' }. 'products' };
  at: 'where' put: { '=='. #('attr' 'name'). #('const' 'widget') };
  yourself].
queries add: 'sold_in_june' -> [:c | Dictionary new
  at: 'from' put: { 'via'. { 'cell'. c at: 'widget' }. 'order_lines' };
  at: 'where' put: { 'and'.
    { '>='. #('attr' 'order' 'date'). { 'const'. Dictionary new at: 'date' put: '2026-06-01'; yourself } }.
    { '<='. #('attr' 'order' 'date'). { 'const'. Dictionary new at: 'date' put: '2026-06-30'; yourself } } };
  at: 'select' put: #('quantity' 'price');
  yourself].
queries add: 'customer_limits' -> [:c | Dictionary new
  at: 'from' put: { 'via'. { 'cell'. c at: 'company' }. 'customers' };
  at: 'select' put: #('name' 'committed' 'credit_limit');
  yourself].

space := PBObjectSpace storage: (PBFileStorage path: (options at: '--path')).
[
  db := space openDatabase: (options at: '--database').
  session := (db snapshotAt: db history first) semanticSession.
  agent := PBAgentRead on: session.
  out := Dictionary new.
  out at: 'describe' put: (((agent listEntities: nil) at: 'entities') inject: Dictionary new into: [:all :entity |
    all at: (entity at: 'type_name') put: (agent describe: (entity at: 'type_name')); yourself]).
  "queries.py company_cell: the demo has one company."
  companies := (((agent listEntities: 'acme.core.Company') at: 'entities')
    detect: [:entity | (entity at: 'type_name') = 'acme.core.Company']) at: 'cells'.
  companies size = 1 ifFalse: [
    ('step6.st: the database lists ' , companies size printString , ' companies, not one') displayNl.
    Smalltalk exit: 1].
  cells := Dictionary new.
  cells at: 'company' put: companies first.
  out at: 'queries' put: Dictionary new.
  queries do: [:named |
    answer := agent query: (PBSemanticJson fromJson: (named value value: cells) kind: 'query').
    (out at: 'queries') at: named key put: (Dictionary new
      at: 'query' put: (answer at: 'query');
      at: 'rows' put: (answer at: 'rows');
      at: 'version' put: (Dictionary new at: 'number' put: ((answer at: 'version') at: 'number'); yourself);
      yourself).
    "queries.py widget_cell: the first row's cell."
    named key = 'widget' ifTrue: [
      widget := (((answer at: 'rows') first) at: 'entity') at: 'cell'.
      cells at: 'widget' put: widget]].
  stream := WriteStream on: String new.
  PBSemanticJson writeJson: out on: stream.
  (FileReference path: (options at: '--out')) contents: stream contents , (String with: Character lf).
  (options includesKey: '--canonical') ifTrue: [
    canonical := PBCatalogModel canonicalBytes: session catalog.
    (FileReference path: (options at: '--canonical')) binaryContents: canonical]
] ensure: [space close].
