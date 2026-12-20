"EXPECT: m05_1 ok (5 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M5, Asking well: the first example, simple.
 Chapter: docs/tutorial/model/05-asking-well.md

 What it shows: a question is built from parts, each a new question: which entities (from a user's deals, or
 every deal), which of them (where:, with isIn: for a value among several), in what order (orderBy:), how
 many (take:) and which facts of each (project:). A count is one figure, asked of the database. Ann has
 four deals, two of them open: 12000 and 5000, the largest first. The two largest deals of all are 1 and 3.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 05_asking_well_1_simple.st"

| lesson db view ann open rows largest |
lesson := Lesson named: 'm05_1'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.

"Ann's open deals, the largest first, and two facts of each."
open := (view from: ann via: 'opportunities') where: ((PBAttr named: 'stage') isIn: #('lead' 'qualified' 'proposal')).
rows := ((open orderBy: 'amount' descending: true) project: #('title' 'amount')) asArray.
rows do: [:row | ((row at: 'title') , ': ' , (row at: 'amount') printString) displayNl].
lesson check: 'two open deals, the largest first' is: (rows collect: [:row | row at: 'title']) asArray equals: #('Northgate supply' 'Northgate spares').
lesson check: 'their amounts' is: (rows collect: [:row | (row at: 'amount') printString]) asArray equals: #('12000' '5000').

"How many: a count is one figure, asked of the database."
lesson check: 'Ann has four deals' is: (((view from: ann via: 'opportunities') aggregate: PBAggregate count) answer rows first at: 'count') equals: 4.
lesson check: 'two of them are open' is: ((open aggregate: PBAggregate count) answer rows first at: 'count') equals: 2.

"The two largest deals of all, by number: an order, then a limit."
largest := ((((view extentOf: 'erp.Opportunity') orderBy: 'amount' descending: true) take: 2) project: #('number')) asArray.
lesson check: 'deals 1 and 3 are the largest' is: (largest collect: [:row | row at: 'number']) asArray equals: #(1 3).
lesson finish.
