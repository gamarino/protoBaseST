"EXPECT: m03_2 ok (9 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M3, Relations and roles: the second example, realistic.
 Chapter: docs/tutorial/model/03-relations-and-roles.md

 What it shows: a link that carries facts of its own. An order line links a sales order to a product and
 carries the quantity and the price agreed at the sale. Read from the order, lines answers the order's lines
 in their order; read from a product, order_lines answers every line that sold it, whatever order it is on;
 each line's order and product ends answer one entity each. The database describes the link with two roles.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 03_relations_and_roles_2_realistic.st"

| lesson db view order lines first widget lineKind linesEnd |
lesson := Lesson named: 'm03_2'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"Order 1 and its lines: each line is a link to a product, with facts of its own."
order := ((view extentOf: 'erp.SalesOrder') where: ((PBAttr named: 'number') eq: 1)) members first.
lines := order lines.
lines do: [:line | (line product name , ': ' , line quantity printString , ' at ' , line agreed_price printString) displayNl].
lesson check: 'order 1 has two lines, in their order' is: (lines collect: [:line | line product name]) asArray equals: #('gadget' 'gizmo').
first := lines first.
lesson check: 'the line carries a quantity' is: first quantity printString equals: '10'.
lesson check: 'a decimal, like every amount' isTrue: (first quantity isKindOf: Decimal).
lesson check: 'and the price agreed at the sale' is: first agreed_price printString equals: '40.00'.
lesson check: 'its order end is the order' is: first order equals: order.

"From the other end: every line that sold widgets, whichever order it is on."
widget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'widget')) members first.
lesson check: 'widgets were sold on orders 2, 3, 5 and 7' is: (widget order_lines collect: [:line | line order number]) asSortedCollection asArray equals: #(2 3 5 7).

"How the database describes the link: a relationship with two roles."
lineKind := view describe: 'erp.OrderLine'.
lesson check: 'its order role is read back from the order as lines' is: ((lineKind roleNamed: 'order') at: 'inverse') equals: 'lines'.
linesEnd := (view describe: 'erp.SalesOrder') attributeNamed: 'lines'.
lesson check: 'an order has one line or more' is: (linesEnd at: 'cardinality') equals: '1..*'.
lesson check: 'and keeps them in order' is: (linesEnd at: 'ordered') equals: true.
lesson finish.
