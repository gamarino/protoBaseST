"EXPECT: m06_3 ok (16 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M6, History: the third example, at an edge.
 Chapter: docs/tutorial/model/06-history.md

 What it shows: two edges of time. First, a series: the orders' totals per business unit, asked as a series
 that started at the CRM import (version 5), carry a note at version 9 that the definition of an order's
 total changed (its definitions per business unit, stated by the glossary review at version 9), though the
 figures did not move; read at version 5 itself the series carries no note, and a series cannot start
 after the point it reads. Second, the world's time: the gadget cost 38.00 until 2026-07-01 and 39.50 from
 then; a question at a date, or a view at a date, reads the price that held then, and a question at a date
 asked of version 5 reads what version 5 recorded about that moment (the same price: both agreements were
 recorded at the import). The two agreements are one lineage, the second succeeding the first.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 06_history_3_edge.st"

| lesson db history view perUnit answer changed import start gadget priceAt september old lineage |
lesson := Lesson named: 'm06_3'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
history := db history.
view := (db snapshotAt: history first) model.

"The orders' totals per business unit, as a series that started at the CRM import, version 5."
perUnit := ((view extentOf: 'erp.SalesOrder') groupBy: {'business_unit.name'}) aggregate: (PBAggregate sum: 'total').
answer := (perUnit since: 5) answer.
changed := answer caveats detect: [:each | (each at: 'kind') = 'definition_changed'].
(changed at: 'element') displayNl.
lesson check: 'the definition of an order''s total changed' is: (changed at: 'element') equals: 'erp.SalesOrder.total'.
lesson check: 'what changed: its definitions per business unit' is: (changed at: 'changed') equals: #('qualified_definitions').
lesson check: 'changed at version 9' is: ((changed at: 'statements') collect: [:each | (each at: 'version') at: 'number']) asArray equals: #(9 9).
lesson check: 'by the glossary review' is: (((changed at: 'statements') first at: 'attribution') at: 'agent') equals: 'sales-glossary'.

"The first point of the series, read at version 5 itself: no note, and the same figures."
import := (db snapshotAt: (history detect: [:entry | entry version = 5])) model.
start := ((((import extentOf: 'erp.SalesOrder') groupBy: {'business_unit.name'}) aggregate: (PBAggregate sum: 'total')) since: 5) answer.
lesson check: 'no change of definition at the series'' start' isTrue: start caveats isEmpty.
lesson check: 'the same figures: only the meaning moved' is: (start rows collect: [:row | (row at: 'sum') printString]) asSortedCollection asArray equals: (answer rows collect: [:row | (row at: 'sum') printString]) asSortedCollection asArray.
lesson check: 'a series cannot start after the point it reads' signals: PBValidationError containing: 'later than the version the query reads' during: [(((import extentOf: 'erp.SalesOrder') aggregate: PBAggregate count) since: 9) answer].

"The gadget's price at two dates of the world."
gadget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'gadget')) members first.
priceAt := [:date | ((((view from: gadget via: 'agreements') validAt: date) project: #('price')) asArray collect: [:row | (row at: 'price') printString]) asArray].
lesson check: 'in March it cost 38.00' is: (priceAt value: (CalendarDate year: 2026 month: 3 day: 15)) equals: #('38.00').
lesson check: 'in September 39.50' is: (priceAt value: (CalendarDate year: 2026 month: 9 day: 1)) equals: #('39.50').
september := view validAt: (CalendarDate year: 2026 month: 9 day: 1).
lesson check: 'a view at a date keeps the links that hold then' is: (((september entityAt: gadget cell) agreements) collect: [:each | each price printString]) asArray equals: #('39.50').
lesson check: 'asked of version 5 at that date: the same price, recorded at the import' is: (((((import from: (import entityAt: gadget cell) via: 'agreements') validAt: (CalendarDate year: 2026 month: 9 day: 1)) project: #('price')) asArray collect: [:row | (row at: 'price') printString]) asArray) equals: #('39.50').

"The two agreements are one lineage: the second succeeds the first."
old := gadget agreements detect: [:each | each price printString = '38.00'].
lineage := view lineageOf: old.
lineage do: [:member | (member start printString , ' to ' , member end printString) displayNl].
lesson check: 'two agreements in the lineage' is: lineage size equals: 2.
lesson check: 'the first held from January to July' is: {lineage first start printString. lineage first end printString} equals: #('2026-01-01' '2026-07-01').
lesson check: 'the second holds from July, with no end' is: {lineage last start printString. lineage last end} equals: {'2026-07-01'. nil}.
lesson check: 'the first is the old agreement, succeeded once, at 39.50' is: {lineage first entity = old. lineage first successors size. lineage first successors first price printString} equals: {true. 1. '39.50'}.
lesson check: 'as data, a member names its agreement by its cell' is: ((lineage first asDictionary at: 'entity') at: 'cell') equals: old cell.
lesson finish.
