"EXPECT: m05_2 ok (11 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M5, Asking well: the second example, realistic.
 Chapter: docs/tutorial/model/05-asking-well.md

 What it shows: figures per group. The orders' totals per business unit, the largest first (Wholesale
 13560.00, Retail 1391.50), with the answer's note that the currency of the totals was not checked. Every
 deal grouped by its close date: a date, none recorded (the group value nil, two deals), no value and
 unknown are four groups. The earliest close date per owner: Bob's deals give no date, so his row holds
 its group and no figure, and the unknown date that was left out is reported with the answer.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 05_asking_well_2_realistic.st"

| lesson db view byUnit answer groups countOf earliest rowOf |
lesson := Lesson named: 'm05_2'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"The orders' totals per business unit, the largest first."
byUnit := (((view extentOf: 'erp.SalesOrder') groupBy: {'business_unit.name'}) aggregate: (PBAggregate sum: 'total')) orderBy: #aggregate descending: true.
answer := byUnit answer.
answer rows do: [:row | ((row at: 'group') first , ': ' , (row at: 'sum') printString) displayNl].
lesson check: 'one row per unit, the largest first' is: (answer rows collect: [:row | row at: 'group']) asArray equals: #(#('Wholesale') #('Retail')).
lesson check: 'and their sums' is: (answer rows collect: [:row | (row at: 'sum') printString]) asArray equals: #('13560.00' '1391.50').
lesson check: 'the answer says the currency was not checked' is: (answer diagnostics collect: [:each | each at: 'code']) asArray equals: #('mixed_units').

"Every deal by its close date: a date, none recorded, no value, unknown."
groups := (((view extentOf: 'erp.Opportunity') groupBy: {'expected_close'}) aggregate: PBAggregate count) answer rows.
groups do: [:row | ((row at: 'group') first printString , ': ' , (row at: 'count') printString) displayNl].
countOf := [:value | (groups detect: [:row | (row at: 'group') first = value]) at: 'count'].
lesson check: 'four groups' is: groups size equals: 4.
lesson check: 'one deal closes on a known date' is: (countOf value: '2027-03-31') equals: 1.
lesson check: 'two have none recorded: their group is nil' is: (countOf value: nil) equals: 2.
lesson check: 'one has no value' is: (countOf value: PBNoValue default) equals: 1.
lesson check: 'one is unknown' is: (countOf value: PBUnknown default) equals: 1.

"The earliest close date per owner: a group whose deals give nothing has no figure."
earliest := (((view extentOf: 'erp.Opportunity') groupBy: {'owner.login'}) aggregate: (PBAggregate min: 'expected_close')) answer.
rowOf := [:login | earliest rows detect: [:row | (row at: 'group') = {login}]].
lesson check: 'Ann''s earliest known close date' is: ((rowOf value: 'ann') at: 'min') equals: '2027-03-31'.
lesson check: 'Bob''s row holds its group and no figure' is: ((rowOf value: 'bob') includesKey: 'min') equals: false.
lesson check: 'the unknown date was left out, and the answer says so' is: (earliest caveats first at: 'kind') equals: 'skipped_unknown'.
lesson finish.
