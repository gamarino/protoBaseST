"EXPECT: m12_2 ok (4 checks)"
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

 What it shows: correcting a fact in place against succeeding it, and a quote that keeps pointing at the price it was made at.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 12_time_and_identity_2_realistic.st"

| lesson dir space db erp agreement ref deal view june |
lesson := Lesson named: 'm12_2'.
dir := FileSystem temp / ('pbst-model-m12_2-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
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

"The price was typed wrong: it was always 24.76. That is a correction, made in place."
ref := db newTransaction model versionRef.
db run: [:tr | tr semanticSession update: agreement with: { 'price' -> (Decimal fromString: '24.76') }] attributedTo: (PBAttribution agent: 'pricing').
lesson check: 'now' is: (db newTransaction model entityAt: agreement cell) price printString equals: '24.76'.
lesson check: 'as typed, in the earlier version' is: ((db snapshotAt: ref) model entityAt: agreement cell) price printString equals: '24.67'.

"A quote of 20 widgets records the agreement it was made at, and the one in force whenever it is read."
deal := db run: [:tr | | s ann pat d |
    s := tr semanticSession.
    ann := s create: 'erp.User' with: { 'login' -> 'ann'. 'name' -> 'Ann Lee' }.
    pat := s create: 'erp.Person' with: { 'name' -> 'Pat Doe' }.
    d := s create: 'erp.Opportunity' with: { 'number' -> 1. 'title' -> 'Widgets'. 'amount' -> (Decimal fromString: '500'). 'owner' -> ann. 'contact' -> pat }.
    s relate: 'erp.PriceQuote' with: { 'opportunity' -> d. 'agreement' -> agreement. 'current' -> agreement. 'quantity' -> (Decimal fromString: '20') }.
    d].

"Then June's price change: the quote keeps January's, and 'current' follows the lineage to June's."
db run: [:tr | tr semanticSession supersede: agreement at: (CalendarDate year: 2026 month: 6 day: 1) with: { 'price' -> (Decimal fromString: '26.00') }].
june := (db newTransaction model validAt: (CalendarDate year: 2026 month: 7 day: 1)).
lesson check: 'the price quoted' is: (june entityAt: deal cell) price_quotes first agreement price printString equals: '24.76'.
lesson check: 'the price in force' is: (june entityAt: deal cell) price_quotes first current price printString equals: '26.00'.

space close.
lesson finish.
