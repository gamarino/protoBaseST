"EXPECT: m04_2 ok (8 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: '../tutorial/_lesson'.

"Model chapter M4, What is computed: the second example, realistic.
 Chapter: docs/tutorial/model/04-what-is-computed.md

 What it shows: an order's total, a sum the database keeps up to date. It is kept on the order, and the
 database describes it as the sum of its lines' amounts; each line's amount is itself worked out when read,
 quantity times agreed price, and kept nowhere. The database adds the lines up when asked, and the sum is
 the kept total. The invoice of the order states the same figure: a copy made on purpose, of what was billed.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 04_what_is_computed_2_realistic.st"

| lesson db view order total tree sum |
lesson := Lesson named: 'm04_2'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"Order 1's total, kept on the order."
order := ((view extentOf: 'erp.SalesOrder') where: ((PBAttr named: 'number') eq: 1)) members first.
order total displayNl.
lesson check: 'order 1''s total' is: order total equals: (Decimal fromString: '527.50').
lesson check: 'it is kept on the order' isTrue: (order record hasDefinedAttr: 'total').
total := (view describe: 'erp.SalesOrder') attributeNamed: 'total'.
lesson check: 'kept up to date by the database' is: total kind equals: 'computed_stored'.
lesson check: 'the sum of its lines'' amounts' is: total ast equals: #('sum' 'lines' #('attr' 'amount')).

"Each line's amount is worked out when read, and kept nowhere."
lesson check: 'the lines'' amounts' is: (order lines collect: [:line | line amount]) asArray equals: {Decimal fromString: '400.00'. Decimal fromString: '127.50'}.
lesson check: 'a line keeps no amount' is: (order lines first record hasDefinedAttr: 'amount') equals: false.

"Ask the database to add the lines up: the answer is the kept total."
tree := Dictionary new.
tree at: 'from' put: {'via'. {'cell'. order cell}. 'lines'}; at: 'aggregate' put: #('sum' #('attr' 'amount')).
sum := (view query: tree) answer rows first at: 'sum'.
lesson check: 'the kept total is the sum of the lines' is: sum equals: order total.

"The invoice states the figure that was billed: a copy, made on purpose."
lesson check: 'the invoice billed the total' is: order invoices first amount equals: order total.
lesson finish.
