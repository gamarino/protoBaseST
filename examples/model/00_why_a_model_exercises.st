"EXPECT: m00_x ok (4 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M0, Why a model: the worked solutions of the chapter's exercises.
 Chapter: docs/tutorial/model/00-why-a-model.md

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 00_why_a_model_exercises.st"

| lesson db view ann deals open opportunity report app assistant notLost dealFour stageIfWon reportIfWon appIfWon |
lesson := Lesson named: 'm00_x'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deals := (view from: ann via: 'opportunities') members.
open := #('lead' 'qualified' 'proposal').

"Exercise 1: what an opportunity is, asked of the database."
opportunity := view describe: 'erp.Opportunity'.
opportunity meaning displayNl.
lesson check: 'exercise 1' is: opportunity meaning equals: 'A possible sale to a customer, owned by a user, moving through stages'.

"Exercise 2: the three copies agree on a lost deal; leaving it out changes none of them."
report := [:some | (some select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each amount]].
app := [:some | (some reject: [:each | each stage = 'lost']) inject: 0 into: [:sum :each | sum + each amount]].
assistant := [:some | (some select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each expected]].
notLost := deals reject: [:each | each stage = 'lost'].
lesson check: 'exercise 2' isTrue: ({report. app. assistant} allSatisfy: [:copy | (copy value: notLost) = (copy value: deals)]).

"Exercise 3: if deal 4 were won tomorrow, the report would lose its amount as well; the application,
 holding the same rule as the database today, would not. Worked out by hand, without writing anything."
dealFour := deals detect: [:each | each number = 4].
stageIfWon := [:each | each = dealFour ifTrue: ['won'] ifFalse: [each stage]].
reportIfWon := (deals select: [:each | open includes: (stageIfWon value: each)]) inject: 0 into: [:sum :each | sum + each amount].
appIfWon := (deals reject: [:each | (stageIfWon value: each) = 'lost']) inject: 0 into: [:sum :each | sum + each amount].
lesson check: 'exercise 3, the report' is: reportIfWon equals: (report value: deals) - dealFour amount.
lesson check: 'exercise 3, the application' is: appIfWon equals: ann pipeline.
lesson finish.
