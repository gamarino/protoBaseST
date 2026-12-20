"EXPECT: m04_3 ok (5 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: '../tutorial/_lesson'.

"Model chapter M4, What is computed: the third example, at an edge.
 Chapter: docs/tutorial/model/04-what-is-computed.md

 What it shows: the two edges of a rule kept as data. First, arithmetic: every figure is an exact decimal,
 and a division that never ends is cut at 28 significant digits, the same in every language; one whole
 number over another is a decimal too, and a division by zero is refused. Second, who can work a rule out:
 every computed figure of this database is written in the small language of rules, so any program can work
 it out. A figure written as Python code is described, and only Python works it out; protoBaseST refuses
 it when it is read, naming Python. This database holds none, so the program checks that each holds a rule.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 04_what_is_computed_3_edge.st"

| lesson db view order sumOf lines dealOne third computed |
lesson := Lesson named: 'm04_3'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
order := ((view extentOf: 'erp.SalesOrder') where: ((PBAttr named: 'number') eq: 1)) members first.

"A sum the database works out: a question as Python's tree, with a term to add up."
sumOf := [:question :term | | tree |
  tree := question copy.
  tree at: 'aggregate' put: {'sum'. term}.
  (view query: tree) answer rows first at: 'sum'].
lines := Dictionary new.
lines at: 'from' put: {'via'. {'cell'. order cell}. 'lines'}.
dealOne := Dictionary new.
dealOne at: 'from' put: #('extent' 'erp.Opportunity'); at: 'where' put: #('==' #('attr' 'number') #('const' 1)).

"A third of each line of order 1, added up: each division is cut at 28 significant digits."
third := sumOf value: lines value: #('/' #('attr' 'amount') #('const' 3)).
third displayNl.
lesson check: 'a third of each line, to 28 digits' is: third equals: (Decimal fromString: '175.8333333333333333333333333').

"One whole number over another is a decimal, not a whole number and not a float."
third := sumOf value: dealOne value: #('/' #('attr' 'number') #('const' 3)).
lesson check: 'deal 1''s number over 3 is a decimal' isTrue: (third isKindOf: Decimal).
lesson check: 'cut at 28 digits' is: third equals: (Decimal fromString: '0.3333333333333333333333333333').
lesson check: 'a division by zero is refused' signals: PBValidationError containing: 'division by zero' during: [sumOf value: lines value: #('/' #('attr' 'amount') #('const' 0))].

"Every computed figure of this database is a rule kept as data: any program can work it out."
computed := {'erp.Opportunity' -> 'expected'. 'erp.OrderLine' -> 'amount'. 'erp.SalesOrder' -> 'total'. 'erp.User' -> 'pipeline'}.
lesson check: 'each one holds its rule' isTrue: (computed allSatisfy: [:each | ((view describe: each key) attributeNamed: each value) ast notNil]).
lesson finish.
