"EXPECT: m03_3 ok (7 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: '../tutorial/_lesson'.

"Model chapter M3, Relations and roles: the third example, at an edge.
 Chapter: docs/tutorial/model/03-relations-and-roles.md

 What it shows: a link that carries facts is not, by that alone, a thing with an identity. An order line has
 no cell of its own: it is found from its ends, and asking for every order line finds none. The database
 says which relationships have a cell of their own, and this one holds none; the kind of proto_db's tutorial
 that has one, erp.PriceAgreement, belongs to a module this database does not list, and describe: refuses
 it. A quote is a link whose recipient end keeps the person as they were when the quote was sent; the
 database describes it so, and holds no quote yet.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 03_relations_and_roles_3_edge.st"

| lesson db view order line deal recipient |
lesson := Lesson named: 'm03_3'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"An order line has no cell: it is found from its ends, never on its own."
order := ((view extentOf: 'erp.SalesOrder') where: ((PBAttr named: 'number') eq: 1)) members first.
line := order lines first.
lesson check: 'the line has no cell of its own' isTrue: line cell isNil.
lesson check: 'so asking for every order line finds none' is: (view extentOf: 'erp.OrderLine') members size equals: 0.
lesson check: 'the description does not call it identified' is: ((view describe: 'erp.OrderLine') asDictionary includesKey: 'identified') equals: false.

"The tutorial's relationship with a cell of its own is not in this database."
lesson check: 'describe: refuses erp.PriceAgreement' signals: PBValidationError containing: 'erp.PriceAgreement' during: [view describe: 'erp.PriceAgreement'].

"A quote keeps its recipient as the person was when the quote was sent."
recipient := (view describe: 'erp.Quote') roleNamed: 'recipient'.
lesson check: 'the recipient end is bound to the stored record' is: (recipient at: 'binding') equals: 'version'.
lesson check: 'and holds a person' is: (recipient at: 'target') equals: 'erp.Person'.
deal := ((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1)) members first.
lesson check: 'no quote has been sent for deal 1 yet' is: deal quotes size equals: 0.
lesson finish.
