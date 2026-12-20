"EXPECT: m04_3 ok (10 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '_erp_python_rule'.
Import from: '../tutorial/_lesson'.

"Model chapter M4, What is computed: the third example, at an edge.
 Chapter: docs/tutorial/model/04-what-is-computed.md

 What it shows: the two edges of a rule kept as data. First, arithmetic: every figure is an exact decimal,
 and a division that never ends is cut at 28 significant digits, the same in every language; one whole
 number over another is a decimal too, and a division by zero is refused. Second, who can work a rule out:
 every computed figure of the ERP database is written in the small language of rules, so any program can
 work it out. A figure written as a Python function is described, and only Python works it out; protoBaseST
 refuses it when it is read, naming Python.

 It reads two databases, and commits nothing: the one examples/model/build_erp.py writes, from the directory
 named by PROTOBASEST_MODEL_ERP, and the one examples/model/build_python_rule.py writes, whose module
 erp_python_rule (its Smalltalk version is _erp_python_rule.st, beside this file) adds a figure written as a
 Python function, from the directory named by PROTOBASEST_MODEL_PYTHON_RULE (see examples/model/README.md).
 Run it: PROTOBASEST_MODEL_ERP=<space directory> PROTOBASEST_MODEL_PYTHON_RULE=<space directory>
 STPATH=<repository>/src protost 04_what_is_computed_3_edge.st"

| lesson db view order sumOf lines dealOne third computed ruleDb ruleView python ruleDeal |
lesson := Lesson named: 'm04_3'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
order := ((view extentOf: 'erp.SalesOrder') where: ((PBAttr named: 'number') eq: 1)) members first.

"A sum the database works out, of a term that divides."
sumOf := [:question :term | (question aggregate: (PBAggregate sum: term)) answer rows first at: 'sum'].
lines := view from: order via: 'lines'.
dealOne := (view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1).

"A third of each line of order 1, added up: each division is cut at 28 significant digits."
third := sumOf value: lines value: (PBAttr named: 'amount') / 3.
third displayNl.
lesson check: 'a third of each line, to 28 digits' is: third printString equals: '175.8333333333333333333333333'.

"One whole number over another is a decimal, not a whole number and not a float."
third := sumOf value: dealOne value: (PBAttr named: 'number') / 3.
lesson check: 'deal 1''s number over 3 is a decimal' isTrue: (third isKindOf: Decimal).
lesson check: 'cut at 28 digits' is: third printString equals: '0.3333333333333333333333333333'.
lesson check: 'a division by zero is refused' signals: PBValidationError containing: 'division by zero' during: [sumOf value: lines value: (PBAttr named: 'amount') / 0].

"Every computed figure of this database is a rule kept as data: any program can work it out."
computed := {'erp.Opportunity' -> 'expected'. 'erp.OrderLine' -> 'amount'. 'erp.SalesOrder' -> 'total'. 'erp.User' -> 'pipeline'}.
lesson check: 'each one holds its rule' isTrue: (computed allSatisfy: [:each | ((view describe: each key) attributeNamed: each value) ast notNil]).

"Another database, whose module adds a figure written as a Python function: described, never worked out here."
ruleDb := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_PYTHON_RULE'))) openDatabase: 'erp'.
ruleView := (ruleDb snapshotAt: ruleDb history first) model.
python := (ruleView describe: 'erp.Opportunity') attributeNamed: 'python_expected'.
python meaning displayNl.
lesson check: 'it is written in Python' is: (python at: 'languages') equals: #('python').
lesson check: 'and holds no rule to follow' isTrue: python ast isNil.
ruleDeal := (ruleView extentOf: 'erp.Opportunity') members first.
lesson check: 'the rule kept as data still works' is: ruleDeal expected printString equals: '6000.0'.
lesson check: 'the Python figure is refused, naming Python' signals: PBNotSupportedError containing: 'is defined in Python; protoBaseST does not evaluate Python' during: [ruleDeal python_expected].
lesson check: 'the refusal names the figure' signals: PBNotSupportedError containing: '''python_expected''' during: [ruleDeal python_expected].
lesson finish.
