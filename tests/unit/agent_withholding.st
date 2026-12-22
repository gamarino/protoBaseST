"EXPECT: ok 17"
"Review Focus 5 of plan phase 3 (Task 18): a personal attribute never reaches the agent. The demo's database is built
 by rc6 (python docs/kit/semantic/semantic_demo.py --workdir, the kit of the venv archive) under one mktemp -d, and
 read here through PBAgentRead over a session of its current version. acme.sales.Customer.name is personal:

   - the control: the session's own query (not the agent's) answers the customers' names, so the names are stored
     and readable, and the checks below are not vacuous;
   - the agent's rows never hold a name: neither the kit's customer_limits query, which selects it, nor a query
     without select (the default selection), nor a row reached through a role; its term says the attribute is
     personal, withheld, and why;
   - a where, an aggregate, an order_by or a group_by on the name, directly or through a role, is refused before
     anything is read, with rc6's text, and so is check_query on such a tree;
   - describe lists the attribute with its sensitivity, and no stored name appears anywhere in its answer.

 SKIP without the rc6 interop venv."

Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.

| c work made space db session agent company names refused text treeOf answer terms named |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].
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
agent := PBAgentRead on: session.
company := ((((agent listEntities: 'acme.core.Company') at: 'entities')
  detect: [:entity | (entity at: 'type_name') = 'acme.core.Company']) at: 'cells') first.
treeOf := [:aJson | PBSemanticJson fromJson: aJson kind: 'query'].
named := [:extra | | tree |
  tree := Dictionary new.
  tree at: 'from' put: { 'via'. { 'cell'. company }. 'customers' }.
  extra keysAndValuesDo: [:k :v | tree at: k put: v].
  treeOf value: tree].

"The control: the session reads the names."
names := ((session query: (named value: (Dictionary new at: 'select' put: #('name'); yourself)) members: false)
  at: 'rows') collect: [:row | row at: 'name'].
c that: 'the session (not the agent) reads the customers'' names: they are stored' isTrue:
  (names notEmpty and: [names allSatisfy: [:name | name isString and: [name notEmpty]]]).

"Rows."
answer := agent query: (named value: (Dictionary new at: 'select' put: #('name' 'committed' 'credit_limit'); yourself)).
c that: 'customer_limits answers a row per customer' is: (answer at: 'rows') size equals: names size.
c that: 'and no row holds the name it selects' isTrue:
  ((answer at: 'rows') allSatisfy: [:row | ((row at: 'values') includesKey: 'name') not
    and: [(row at: 'values') includesKey: 'credit_limit']]).
terms := (answer at: 'terms') detect: [:term | (term at: 'name') = 'name'] ifNone: [nil].
c that: 'its term says the name is personal, withheld, and why' is: (terms isNil ifTrue: [nil] ifFalse: [{
    terms at: 'sensitivity'. terms at: 'withheld'.
    ((terms at: 'withheld_because') at: 'reads') at: 'name' }]) equals: #('personal' true 'name').
answer := agent query: (named value: Dictionary new).
c that: 'a query without select shows no name either' isTrue:
  ((answer at: 'rows') notEmpty and: [(answer at: 'rows') allSatisfy: [:row | ((row at: 'values') includesKey: 'name') not]]).
answer := agent query: (treeOf value: (Dictionary new
  at: 'from' put: { 'via'. { 'cell'. company }. 'orders' }; at: 'select' put: #('customer.name' 'number'); yourself)).
c that: 'nor a selected path through a role' isTrue:
  ((answer at: 'rows') notEmpty and: [(answer at: 'rows') allSatisfy: [:row |
    ((row at: 'values') includesKey: 'customer.name') not and: [(row at: 'values') includesKey: 'number']]]).

"Refusals before reading, rc6's text."
refused := [:part | 'The query''s ' , part , ' reads the attribute ''name'' of acme.sales.Customer, which is personal: '
  , 'personal and secret attributes are kept from agents'].
c that: 'a where on the name is refused' signals: PBValidationError containing: (refused value: '''where''') during: [
  agent query: (named value: (Dictionary new at: 'where' put: #('==' #('attr' 'name') #('const' 'x')); yourself))].
c that: 'an aggregate over the name is refused' signals: PBValidationError containing: (refused value: 'aggregate')
  during: [agent query: (named value: (Dictionary new at: 'aggregate' put: #('max' #('attr' 'name')); yourself))].
c that: 'an order_by on the name is refused' signals: PBValidationError containing: (refused value: '''order_by''')
  during: [agent query: (named value: (Dictionary new at: 'order_by' put: #(#(#('attr' 'name') 'asc')); yourself))].
c that: 'a group_by on the name is refused' signals: PBValidationError containing: (refused value: '''group_by''')
  during: [agent query: (named value: (Dictionary new
    at: 'group_by' put: #(#('attr' 'name')); at: 'aggregate' put: #('count'); yourself))].
c that: 'a where on the name through a role is refused' signals: PBValidationError
  containing: (refused value: '''where''') during: [agent query: (treeOf value: (Dictionary new
    at: 'from' put: { 'via'. { 'cell'. company }. 'orders' };
    at: 'where' put: #('==' #('attr' 'customer' 'name') #('const' 'x')); yourself))].
c that: 'a from through the name is refused' signals: PBValidationError containing: (refused value: '''from''')
  during: [agent query: (treeOf value: (Dictionary new at: 'from' put: { 'via'. { 'cell'. company }. 'customers'. 'name' };
    yourself))].
c that: 'check_query refuses the same tree with the same text' signals: PBValidationError
  containing: (refused value: '''where''') during: [
    agent checkQuery: (named value: (Dictionary new at: 'where' put: #('==' #('attr' 'name') #('const' 'x')); yourself))].

"describe."
answer := agent describe: 'acme.sales.Customer'.
c that: 'describe lists the name with its sensitivity' is:
  (((answer at: 'attributes') detect: [:element | (element at: 'name') = 'name']) at: 'sensitivity') equals: 'personal'.
text := WriteStream on: String new.
PBSemanticJson writeJson: answer on: text.
text := text contents.
c that: 'and no stored name appears anywhere in the description' isTrue:
  (names noneSatisfy: [:name | text includesSubstring: name]).
c that: 'nor in the description of any type' isTrue: (((agent listEntities: nil) at: 'entities') allSatisfy: [:entity |
  | one |
  one := WriteStream on: String new.
  PBSemanticJson writeJson: (agent describe: (entity at: 'type_name')) on: one.
  names noneSatisfy: [:name | one contents includesSubstring: name]]).
c report displayNl]
  ensure: [
    space isNil ifFalse: [space close].
    (FileReference path: work) deleteAll].
