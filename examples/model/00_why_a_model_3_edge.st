"EXPECT: m00_3 ok (4 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: '../tutorial/_lesson'.

"Model chapter M0, Why a model: the third example, at an edge.
 Chapter: docs/tutorial/model/00-why-a-model.md

 What it shows: a copy can agree with the database for one user and not for another. Bob has no won
 deal, so the report's copy gives his pipeline right; Ann has one, and it gives hers wrong. The
 database lists the stage the report forgot and counts it.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 00_why_a_model_3_edge.st"

| lesson db view open bob bobDeals bobReport ann deals annReport stage pipeline condition |
lesson := Lesson named: 'm00_3'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
open := #('lead' 'qualified' 'proposal').

"The report's copy, for Bob: he has no won deal, and it agrees with the database."
bob := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'bob')) members first.
bobDeals := (view from: bob via: 'opportunities') members.
bobReport := (bobDeals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each amount].
lesson check: 'for Bob the report agrees' is: bobReport equals: bob pipeline.

"The same copy, for Ann, who has won a deal: it does not."
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deals := (view from: ann via: 'opportunities') members.
annReport := (deals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each amount].
lesson check: 'for Ann it does not' is: (annReport = ann pipeline) equals: false.

"The database knows the stage the copy forgot, and its rule counts it."
stage := ((view describe: 'erp.Opportunity') at: 'attributes') detect: [:each | (each at: 'name') = 'stage'].
(stage at: 'values') printNl.
lesson check: 'a deal can be won' isTrue: ((stage at: 'values') includes: 'won').
pipeline := ((view describe: 'erp.User') at: 'attributes') detect: [:each | (each at: 'name') = 'pipeline'].
condition := ((pipeline at: 'expression') at: 'ast') at: 4.
lesson check: 'the database leaves out only a lost deal' is: condition equals: #('!=' #('attr' 'stage') #('const' 'lost')).
lesson finish.
