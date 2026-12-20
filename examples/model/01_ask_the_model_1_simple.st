"EXPECT: m01_1 ok (4 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M1, Ask the model: the first example, simple.
 Chapter: docs/tutorial/model/01-ask-the-model.md

 What it shows: a word of the business ('sales') is looked up in the database, which answers the kind of
 thing it names, what that kind means, the module it comes from, and what one of its codes means. The
 program knows none of these answers; it asks.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 01_ask_the_model_1_simple.st"

| lesson db view found order codes held |
lesson := Lesson named: 'm01_1'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"Which kind of thing does the word 'sales' name?"
found := view entitiesMatching: 'sales'.
lesson check: 'one kind answers to the word' is: (found collect: [:each | each at: 'type_name']) equals: #('erp.SalesOrder').

"What it means, and where it comes from."
order := view describe: 'erp.SalesOrder'.
order meaning displayNl.
lesson check: 'its meaning is stored' is: order meaning equals: 'An order of a customer company, for one business unit'.
lesson check: 'it comes from the sales module' is: order provenance equals: #('erp_sales').

"What the code H of an order's state means."
codes := order notes.
held := ((codes at: 'erp.SalesOrder.state=H') at: 'value_meaning') at: 'en'.
held displayNl.
lesson check: 'the code H is explained' is: held equals: 'On hold for credit'.
lesson finish.
