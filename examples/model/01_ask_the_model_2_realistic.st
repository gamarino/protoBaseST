"EXPECT: m01_2 ok (8 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: '../tutorial/_lesson'.

"Model chapter M1, Ask the model: the second example, realistic.
 Chapter: docs/tutorial/model/01-ask-the-model.md

 What it shows: 'sales' means one thing in the Retail unit and another in the Wholesale unit. The database
 keeps both definitions of an order's total, one for each unit; it says where Retail's comes from and who
 stated it. Then one query, the orders of a customer company found through the catalog, shows the two
 readings giving two figures for the same orders.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 01_ask_the_model_2_realistic.st"

| lesson db view plain totalFor retail wholesale origin stated companies company orders retailOrders ordered invoiced held |
lesson := Lesson named: 'm01_2'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"Asked without saying whose sales, an order's total has no single meaning."
plain := ((view describe: 'erp.SalesOrder') at: 'attributes') detect: [:each | (each at: 'name') = 'total'].
lesson check: 'no meaning without a business unit' is: (plain includesKey: 'meaning') equals: false.

"Asked for one business unit, it has that unit's."
totalFor := [:unit | ((view describe: 'erp.SalesOrder' qualifiers: {'business_unit' -> unit} asDictionary) at: 'attributes') detect: [:each | (each at: 'name') = 'total']].
retail := totalFor value: 'Retail'.
wholesale := totalFor value: 'Wholesale'.
(retail at: 'meaning') displayNl.
(wholesale at: 'meaning') displayNl.
lesson check: 'Retail counts its invoices' is: (retail at: 'meaning') equals: 'The amount of the order. Not the Retail unit''s revenue: Retail counts as its sales the amount of the invoices it issues (erp.Invoice.amount)'.
lesson check: 'Wholesale counts the orders it books' isTrue: ((wholesale at: 'meaning') includesSubstring: 'the total of the orders it books').

"Where Retail's definition comes from, and who stated it."
origin := retail at: 'provenance'.
origin printNl.
lesson check: 'the field comes from the sales module' is: origin first equals: 'erp_sales'.
stated := (view statementsAbout: 'erp.SalesOrder.total' kind: 'definition') detect: [:each | (each at: 'id') = origin last].
((stated at: 'attribution') at: 'agent') displayNl.
lesson check: 'its meaning was stated by the sales glossary' is: ((stated at: 'attribution') at: 'agent') equals: 'sales-glossary'.

"One query: the orders of the customer company the catalog lists."
companies := (view entities detect: [:each | (each at: 'type_name') = 'erp.Company']) at: 'cells'.
lesson check: 'one company of exactly that kind' is: companies size equals: 1.
company := companies first.
orders := ((view from: company via: 'orders') orderBy: 'number') members.
lesson check: 'the company has orders 1 to 4' is: (orders collect: [:each | each number]) equals: #(1 2 3 4).

"Its Retail sales, read as Retail defines them, against the sum of the order totals."
retailOrders := orders select: [:each | each business_unit name = 'Retail'].
ordered := retailOrders inject: 0 into: [:sum :each | sum + each total].
invoiced := retailOrders inject: 0 into: [:sum :each | sum + (each invoices inject: 0 into: [:subtotal :invoice | subtotal + invoice amount])].
held := retailOrders detect: [:each | each state = 'H'].
('order totals: ' , ordered printString) displayNl.
('invoiced:     ' , invoiced printString) displayNl.
lesson check: 'Retail''s sales leave out the order on hold' is: invoiced equals: ordered - held total.
lesson finish.
