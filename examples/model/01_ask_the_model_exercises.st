"EXPECT: m01_x ok (4 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: '../tutorial/_lesson'.

"Model chapter M1, Ask the model: the worked solutions of the chapter's exercises.
 Chapter: docs/tutorial/model/01-ask-the-model.md

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 01_ask_the_model_exercises.st"

| lesson db view closed units unit booked wholesale allOrders kept |
lesson := Lesson named: 'm01_x'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"Exercise 1: what the code C of an order's state means."
closed := (((view describe: 'erp.SalesOrder') at: 'notes') at: 'erp.SalesOrder.state=C') at: 'value_meaning'.
(closed at: 'en') displayNl.
lesson check: 'exercise 1' is: (closed at: 'en') equals: 'Closed: fulfilled and invoiced'.

"Exercise 2: which business unit counts its invoices as its sales, asked as a query."
units := ((view extentOf: 'erp.BusinessUnit') where: ((PBAttr named: 'sales_basis') eq: 'invoices')) members.
lesson check: 'exercise 2' is: (units collect: [:each | each name]) equals: #('Retail').

"Exercise 3: Wholesale's sales as Wholesale defines them, the orders it books."
unit := view describe: 'erp.BusinessUnit'.
booked := (unit at: 'attributes') detect: [:each | (each at: 'name') = 'booked_sales'].
(booked at: 'expression') printNl.
lesson check: 'exercise 3, it comes from no module' isTrue: ((booked at: 'provenance') first beginsWith: 'stmt#').
wholesale := ((view extentOf: 'erp.BusinessUnit') where: ((PBAttr named: 'name') eq: 'Wholesale')) members first.
allOrders := (view from: wholesale via: 'orders') members.
kept := allOrders reject: [:each | each state = 'X'].
lesson check: 'exercise 3, a cancelled order is not booked' is: wholesale booked_sales equals: (kept inject: 0 into: [:sum :each | sum + each total]).
lesson finish.
