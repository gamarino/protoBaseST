"EXPECT: m12_1 ok (4 checks)"
"PENDING: phase 5 Task 16. Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 16' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/12-time-and-identity.md

 What it shows: a price that changes in the world, asked about at two dates.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 12_time_and_identity_1_simple.st"

| lesson dir space db erp agreement view priceAt lineage |
lesson := Lesson named: 'm12_1'.
dir := FileSystem temp / ('pbst-model-m12_1-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'erp'.

"A currency, a price list and a widget, with the module that declares price agreements."
db run: [:tr | tr installModule: 'erp_pricing'].
erp := db run: [:tr | | s usd |
    s := tr semanticSession.
    usd := s create: 'erp.Currency' with: { 'code' -> 'USD'. 'name' -> 'US dollar' }.
    { s create: 'erp.PriceList' with: { 'name' -> '2026 USD'. 'currency' -> usd }.
      s create: 'erp.Product' with: { 'name' -> 'Widget' } }].

"From January the widget costs 24.67."
agreement := db run: [:tr | tr semanticSession relate: 'erp.PriceAgreement' with: { 'price_list' -> (erp at: 1). 'product' -> (erp at: 2). 'price' -> (Decimal fromString: '24.67'). 'valid_from' -> (CalendarDate year: 2026 month: 1 day: 1) }].

"From June it costs 26.00. The old price was right until June, so this is not a correction."
db run: [:tr | tr semanticSession supersede: agreement at: (CalendarDate year: 2026 month: 6 day: 1) with: { 'price' -> (Decimal fromString: '26.00') }].
view := db newTransaction model.
priceAt := [:date | ((((view from: (erp at: 2) via: 'agreements') validAt: date) project: #('price')) asArray collect: [:row | (row at: 'price') printString]) asArray].
lesson check: 'in March' is: (priceAt value: (CalendarDate year: 2026 month: 3 day: 15)) equals: #('24.67').
lesson check: 'in July' is: (priceAt value: (CalendarDate year: 2026 month: 7 day: 1)) equals: #('26.00').

"The two agreements are one lineage: the second succeeds the first."
lineage := view lineageOf: (view entityAt: agreement cell).
lesson check: 'two members' is: lineage size equals: 2.
lesson check: 'the first ends where the second starts' is: lineage first end equals: lineage last start.

space close.
lesson finish.
