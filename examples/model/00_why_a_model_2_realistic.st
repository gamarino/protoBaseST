"EXPECT: m00_2 ok (3 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M0, Why a model: the second example, realistic.
 Chapter: docs/tutorial/model/00-why-a-model.md

 What it shows: three copies of the rule that says which deals count in a pipeline, as they are found
 outside the database (a report's SQL, the sales application, an assistant's instructions), beside the
 figure the database answers. Ann has a won deal, and the copies disagree on it.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 00_why_a_model_2_realistic.st"

| lesson db view ann deals won open report app assistant model |
lesson := Lesson named: 'm00_2'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deals := (view from: ann via: 'opportunities') members.
won := deals detect: [:each | each stage = 'won'].

"Three copies of one rule, each written down somewhere else."
open := #('lead' 'qualified' 'proposal').
report := (deals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each amount].
app := (deals reject: [:each | each stage = 'lost']) inject: 0 into: [:sum :each | sum + each amount].
assistant := (deals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each expected].
model := ann pipeline.
('report:    ' , report printString) displayNl.
('app:       ' , app printString) displayNl.
('assistant: ' , assistant printString) displayNl.
('model:     ' , model printString) displayNl.
lesson check: 'the application agrees with the model, today' is: app equals: model.
lesson check: 'the report misses exactly the won deal' is: report equals: model - won amount.
lesson check: 'the assistant agrees with neither' is: (assistant = model) | (assistant = report) equals: false.
lesson finish.
