"EXPECT: m06_x ok (7 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M6, History: the solutions of the exercises.
 Chapter: docs/tutorial/model/06-history.md

 1. The stage of deal 1 at each version where it changed: qualified at version 5, proposal at version 8.
 2. The gadget's price on 2026-06-30 and on 2026-07-01: 38.00, then 39.50 (a period holds up to its end,
    not at it).
 3. The lineage of the widget's agreement: one member, which nothing precedes or succeeds; a product has no
    period, and asking for its lineage is refused.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 06_history_exercises.st"

| lesson db history view dealCell changes stage gadget priceOn widget lineage |
lesson := Lesson named: 'm06_x'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
history := db history.
view := (db snapshotAt: history first) model.

"Exercise 1: the stage of deal 1 at each version where it changed."
dealCell := ((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1)) members first cell.
changes := OrderedCollection new.
(history reverse select: [:entry | entry version >= 5]) do: [:entry |
    stage := ((db snapshotAt: entry) model entityAt: dealCell) stage.
    (changes isEmpty or: [changes last value ~= stage]) ifTrue: [changes add: entry version -> stage]].
lesson check: 'exercise 1, the versions' is: (changes collect: [:each | each key]) asArray equals: #(5 8).
lesson check: 'exercise 1, the stages' is: (changes collect: [:each | each value]) asArray equals: #('qualified' 'proposal').

"Exercise 2: the gadget's price on the last day of June and on the first of July."
gadget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'gadget')) members first.
priceOn := [:date | ((((view from: gadget via: 'agreements') validAt: date) project: #('price')) asArray collect: [:row | (row at: 'price') printString]) asArray].
lesson check: 'exercise 2, June 30' is: (priceOn value: (CalendarDate year: 2026 month: 6 day: 30)) equals: #('38.00').
lesson check: 'exercise 2, July 1' is: (priceOn value: (CalendarDate year: 2026 month: 7 day: 1)) equals: #('39.50').

"Exercise 3: the lineage of the widget's agreement, and of a product."
widget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'widget')) members first.
lineage := view lineageOf: widget agreements first.
lesson check: 'exercise 3, a lineage of one' is: lineage size equals: 1.
lesson check: 'exercise 3, nothing before or after it' is: {(lineage first at: 'predecessors') size. (lineage first at: 'successors') size} equals: #(0 0).
lesson check: 'exercise 3, a product has no period, so no lineage' signals: PBValidationError containing: 'has no period' during: [view lineageOf: widget].
lesson finish.
