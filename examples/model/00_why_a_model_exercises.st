"EXPECT: m00_x ok (4 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'erp_model'.
Import from: 'erp_sales'.
Import from: '../tutorial/_lesson'.

"Model chapter M0, Why a model: the worked solutions of the chapter's exercises.
 Chapter: docs/tutorial/model/00-why-a-model.md

 It reads the database of examples/model/README.md from PROTOBASEST_MODEL_ERP and commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 00_why_a_model_exercises.st"

| lesson db view ann deals open opportunity assistant dealOne stageIfWon reportIfWon appIfWon |
lesson := Lesson named: 'm00_x'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deals := (view from: ann via: 'opportunities') members.
open := #('lead' 'qualified' 'proposal').

"Exercise 1: what an opportunity is, asked of the database."
opportunity := view describe: 'erp.Opportunity'.
(opportunity at: 'meaning') displayNl.
lesson check: 'exercise 1' is: (opportunity at: 'meaning') equals: 'A possible sale to a customer, owned by a user, moving through stages'.

"Exercise 2: the assistant's figure is a tenth of the database's, because every deal of Ann has the
 default chance of winning, 0.1, and the assistant sums amounts weighted by it."
assistant := (deals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each expected].
lesson check: 'exercise 2' is: assistant * 10 equals: ann pipeline.

"Exercise 3: if deal 1 were won, the report would lose its amount; the application, whose rule is the
 database's, would not. Worked out by hand, without writing anything."
dealOne := deals detect: [:each | each number = 1].
stageIfWon := [:each | each = dealOne ifTrue: ['won'] ifFalse: [each stage]].
reportIfWon := (deals select: [:each | open includes: (stageIfWon value: each)]) inject: 0 into: [:sum :each | sum + each amount].
appIfWon := (deals reject: [:each | (stageIfWon value: each) = 'lost']) inject: 0 into: [:sum :each | sum + each amount].
lesson check: 'exercise 3, the report' is: reportIfWon equals: ann pipeline - dealOne amount.
lesson check: 'exercise 3, the application' is: appIfWon equals: ann pipeline.
lesson finish.
