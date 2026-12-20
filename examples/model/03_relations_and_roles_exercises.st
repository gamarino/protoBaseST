"EXPECT: m03_x ok (5 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M3, Relations and roles: the solutions of the exercises.
 Chapter: docs/tutorial/model/03-relations-and-roles.md

 1. Lena Ruiz is the contact of which deals? Read from her end of the link: deals 1 and 4.
 2. Order 1 reaches a contact directly and through its deal: two links, which agree here on one person.
 3. A misspelt end, deal ownr, is an error, not an empty answer; the model names no such end.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 03_relations_and_roles_exercises.st"

| lesson db view lena order deal |
lesson := Lesson named: 'm03_x'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
order := ((view extentOf: 'erp.SalesOrder') where: ((PBAttr named: 'number') eq: 1)) members first.
deal := ((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1)) members first.

"Exercise 1: Lena Ruiz's deals, read from her end."
lena := ((view extentOf: 'erp.Person') where: ((PBAttr named: 'name') eq: 'Lena Ruiz')) members first.
lesson check: 'exercise 1' is: (lena opportunities collect: [:each | each number]) asSortedCollection asArray equals: #(1 4).

"Exercise 2: two routes from order 1 to a person."
order contact name displayNl.
order opportunity contact name displayNl.
lesson check: 'exercise 2, the same person' is: order contact cell equals: order opportunity contact cell.

"Exercise 3: a name the model does not give is an error, and the model says so."
lesson check: 'exercise 3, the send fails' signals: MessageNotUnderstood containing: 'ownr' during: [deal ownr].
lesson check: 'exercise 3, the model names no such end' isTrue: ((view describe: 'erp.Opportunity') attributeNamed: 'ownr') isNil.
lesson check: 'exercise 3, the right name answers' is: deal owner login equals: 'ann'.
lesson finish.
