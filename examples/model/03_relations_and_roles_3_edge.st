"EXPECT: m03_3 ok (12 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M3, Relations and roles: the third example, at an edge.
 Chapter: docs/tutorial/model/03-relations-and-roles.md

 What it shows: a link that carries facts is not, by that alone, a thing with an identity. An order line has
 no cell of its own: it is found from its ends, and asking for every order line finds none. A price
 agreement, a relationship the model declares identified, has a cell: asking for every agreement finds it,
 and its description says identified. A quote is a link whose recipient end keeps the person as they were
 when the quote was sent: deal 4's two quotes both went to Pat Doe, who changed company between them, and
 each still reads the company it was sent to, while Pat reads as she is now.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 03_relations_and_roles_3_edge.st"

| lesson db view order line widget agreement recipient deal pat |
lesson := Lesson named: 'm03_3'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"An order line has no cell: it is found from its ends, never on its own."
order := ((view extentOf: 'erp.SalesOrder') where: ((PBAttr named: 'number') eq: 1)) members first.
line := order lines first.
lesson check: 'the line has no cell of its own' isTrue: line cell isNil.
lesson check: 'so asking for every order line finds none' is: (view extentOf: 'erp.OrderLine') members size equals: 0.
lesson check: 'the description does not call it identified' is: ((view describe: 'erp.OrderLine') asDictionary includesKey: 'identified') equals: false.

"The price agreement for widgets: a relationship with a cell of its own."
widget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'widget')) members first.
agreement := widget agreements first.
agreement price printString displayNl.
lesson check: 'the agreement has a cell' isTrue: agreement cell notNil.
lesson check: 'so asking for every agreement finds it' isTrue: (((view extentOf: 'erp.PriceAgreement') members collect: [:each | each cell]) asArray includes: agreement cell).
lesson check: 'the description calls it identified' is: ((view describe: 'erp.PriceAgreement') at: 'identified') equals: true.
lesson check: 'the price agreed for widgets' is: agreement price printString equals: '29.00'.

"Deal 4's two quotes, both sent to Pat Doe, who changed company between them."
recipient := (view describe: 'erp.Quote') roleNamed: 'recipient'.
lesson check: 'the recipient end is bound to the stored record' is: (recipient at: 'binding') equals: 'version'.
deal := ((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 4)) members first.
deal quotes do: [:quote | (quote amount printString , ' sent to ' , quote recipient name , ' at ' , quote recipient company) displayNl].
lesson check: 'each quote reads the company it was sent to' is: (deal quotes collect: [:quote | quote recipient company]) asArray equals: #('Northgate Trading' 'Meridian Holdings').
pat := ((view extentOf: 'erp.Person') where: ((PBAttr named: 'name') eq: 'Pat Doe')) members first.
lesson check: 'Pat is at Meridian Holdings now' is: pat company equals: 'Meridian Holdings'.
lesson check: 'the first quote reads Pat as she was, not as she is' is: deal quotes first recipient = pat equals: false.
lesson check: 'yet it is Pat, in her cell' is: deal quotes first recipient cell equals: pat cell.
lesson finish.
