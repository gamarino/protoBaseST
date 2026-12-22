"EXPECT: m03_1 ok (10 checks)"
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M3, Relations and roles: the first example, simple.
 Chapter: docs/tutorial/model/03-relations-and-roles.md

 What it shows: one link between a deal and its owner, read from both ends. From the deal, owner answers
 one user, Ann; from Ann, opportunities answers her deals, and each of them names her as its owner. The
 database describes the link once, from each end: how many each end holds, and the name of the other end.
 An entity answers its kind's name (typeName), with which a program asks the model about it.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 03_relations_and_roles_1_simple.st"

| lesson db view ann deal deals owner opportunities |
lesson := Lesson named: 'm03_1'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"Deal 1, and its owner: the end that holds one user."
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deal := ((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1)) members first.
deal owner login displayNl.
lesson check: 'deal 1''s owner is Ann' is: deal owner equals: ann.

"The same link from Ann's end, which holds many deals."
deals := ann opportunities.
deals size printNl.
lesson check: 'Ann''s end holds four deals' is: deals size equals: 4.
lesson check: 'deal 1 is one of them' isTrue: (deals includes: deal).
lesson check: 'each of them names Ann as its owner' isTrue: (deals allSatisfy: [:each | each owner = ann]).

"How the database describes the link, from each end."
owner := (view describe: 'erp.Opportunity') attributeNamed: 'owner'.
opportunities := (view describe: 'erp.User') attributeNamed: 'opportunities'.
lesson check: 'a deal has one owner' is: (owner at: 'cardinality') equals: 'one'.
lesson check: 'read back from the user, it is opportunities' is: (owner at: 'inverse') equals: 'opportunities'.
lesson check: 'a user has many deals' is: (opportunities at: 'cardinality') equals: 'many'.
lesson check: 'read back from the deal, it is owner' is: (opportunities at: 'inverse') equals: 'owner'.
lesson check: 'both ends point at each other''s kind' is: {owner at: 'target'. opportunities at: 'target'} equals: #('erp.User' 'erp.Opportunity').
lesson check: 'an entity names its kind, to ask the model about it' is: deal typeName equals: 'erp.Opportunity'.
lesson finish.
