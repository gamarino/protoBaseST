"EXPECT: m00_3 ok (4 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'erp_model'.
Import from: 'erp_sales'.
Import from: '../tutorial/_lesson'.

"Model chapter M0, Why a model: the third example, at an edge.
 Chapter: docs/tutorial/model/00-why-a-model.md

 What it shows: the report's copy agrees with the database today only because none of Ann's deals is
 won yet. The database says that a won deal still counts; the report's copy leaves it out. The two
 part ways the day a deal is won, and nothing announces it.

 It reads the database of examples/model/README.md from PROTOBASEST_MODEL_ERP and commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 00_why_a_model_3_edge.st"

| lesson db view ann deals open stage pipeline condition |
lesson := Lesson named: 'm00_3'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deals := (view from: ann via: 'opportunities') members.
open := #('lead' 'qualified' 'proposal').

"Today every deal of Ann is open: none won, none lost."
lesson check: 'no deal of Ann is won or lost yet' isTrue: (deals allSatisfy: [:each | open includes: each stage]).

"The database knows a stage the report's copy forgot, and counts it."
stage := ((view describe: 'erp.Opportunity') at: 'attributes') detect: [:each | (each at: 'name') = 'stage'].
(stage at: 'values') printNl.
lesson check: 'a deal can be won' isTrue: ((stage at: 'values') includes: 'won').
pipeline := ((view describe: 'erp.User') at: 'attributes') detect: [:each | (each at: 'name') = 'pipeline'].
condition := ((pipeline at: 'expression') at: 'ast') at: 4.
lesson check: 'the database counts every deal that is not lost' is: condition equals: #('!=' #('attr' 'stage') #('const' 'lost')).
lesson check: 'the report leaves a won deal out' is: (open includes: 'won') equals: false.
lesson finish.
