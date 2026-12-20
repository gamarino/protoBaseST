"EXPECT: m05_x ok (6 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M5, Asking well: the solutions of the exercises.
 Chapter: docs/tutorial/model/05-asking-well.md

 1. Ann's deals whose close date is unknown (deal 4), has no value (deal 3), or was never recorded (deal 2).
 2. How many deals are closed (won or lost): 2.
 3. A capital letter in a value ('Won'): nothing matches, and the warning's repair lists the stages.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 05_asking_well_exercises.st"

| lesson db view ann numbersWhere close closedCount won |
lesson := Lesson named: 'm05_x'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
numbersWhere := [:condition | ((((view from: ann via: 'opportunities') where: condition) project: #('number')) asArray collect: [:row | row at: 'number']) asArray].

"Exercise 1: Ann's deals whose close date is unknown, has no value, or was never recorded."
close := PBAttr named: 'expected_close'.
lesson check: 'exercise 1, unknown' is: (numbersWhere value: close isUnknown) equals: #(4).
lesson check: 'exercise 1, no value' is: (numbersWhere value: close hasNoValue) equals: #(3).
lesson check: 'exercise 1, never recorded' is: (numbersWhere value: close isMissing) equals: #(2).

"Exercise 2: how many deals are closed (won or lost)."
closedCount := (((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'stage') isIn: #('won' 'lost'))) aggregate: PBAggregate count) answer rows first at: 'count'.
lesson check: 'exercise 2' is: closedCount equals: 2.

"Exercise 3: a capital letter in a value."
won := (((view from: ann via: 'opportunities') where: ((PBAttr named: 'stage') eq: 'Won')) project: #('title')) answer.
lesson check: 'exercise 3, nothing matches' is: won rows size equals: 0.
lesson check: 'exercise 3, and the repair lists the stages' isTrue: ((won diagnostics first at: 'repair') includesSubstring: '''lead'', ''qualified'', ''proposal'', ''won'', ''lost''').
lesson finish.
