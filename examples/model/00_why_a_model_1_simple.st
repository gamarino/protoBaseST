"EXPECT: m00_1 ok (3 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: '../tutorial/_lesson'.

"Model chapter M0, Why a model: the first example, simple.
 Chapter: docs/tutorial/model/00-why-a-model.md

 What it shows: what the pipeline of a user means is part of the model the database holds, in words and
 as a rule; the figure the database answers for Ann is computed from that rule, not kept by a program.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 00_why_a_model_1_simple.st"

| lesson db view pipeline ann deals counted |
lesson := Lesson named: 'm00_1'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"What the pipeline means, read from the database."
pipeline := ((view describe: 'erp.User') at: 'attributes') detect: [:each | (each at: 'name') = 'pipeline'].
(pipeline at: 'meaning') displayNl.
lesson check: 'the meaning is stored' is: (pipeline at: 'meaning') equals: 'The total amount of the user''s opportunities that are not lost'.
lesson check: 'the rule is stored with it' is: ((pipeline at: 'expression') at: 'ast')
    equals: #('sum' 'opportunities' #('attr' 'amount') #('!=' #('attr' 'stage') #('const' 'lost'))).

"The figure for Ann is the one the stored rule gives."
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deals := (view from: ann via: 'opportunities') members.
counted := (deals reject: [:each | each stage = 'lost']) inject: 0 into: [:sum :each | sum + each amount].
ann pipeline printNl.
lesson check: 'Ann''s pipeline follows the stored rule' is: ann pipeline equals: counted.
lesson finish.
