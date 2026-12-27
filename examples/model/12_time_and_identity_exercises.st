"EXPECT: m12_x ok (3 checks)"
"PENDING: phase 5 Task 10. Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 10' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/12-time-and-identity.md

 What it shows: the exercises of the chapter, checked.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 12_time_and_identity_exercises.st"

| lesson dir space db erp agreement view priceAt |
lesson := Lesson named: 'm12_x'.
dir := FileSystem temp / ('pbst-model-m12_x-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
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

"Exercise 1: what does the widget cost on 2026-05-31 and on 2026-06-01, after June's change?"
db run: [:tr | tr semanticSession supersede: agreement at: (CalendarDate year: 2026 month: 6 day: 1) with: { 'price' -> (Decimal fromString: '26.00') }].
view := db newTransaction model.
priceAt := [:date | ((((view from: (erp at: 2) via: 'agreements') validAt: date) project: #('price')) asArray collect: [:row | (row at: 'price') printString]) asArray].
lesson check: 'exercise 1, the last day of May' is: (priceAt value: (CalendarDate year: 2026 month: 5 day: 31)) equals: #('24.67').
lesson check: 'exercise 1, the first of June' is: (priceAt value: (CalendarDate year: 2026 month: 6 day: 1)) equals: #('26.00').

"Exercise 2: ask without a date."
lesson check: 'exercise 2, both, and the answer says so' is: ((((view from: (erp at: 2) via: 'agreements') project: #('price')) answer caveats) collect: [:each | each at: 'kind']) asArray equals: #('valid_time_unrestricted').

space close.
lesson finish.
