"EXPECT: m09_2 ok (6 checks)"
"PENDING: phase 5 Task 12. Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 12' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_rules'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/09-rules-and-how-strongly.md

 What it shows: auditing a rule over everything stored, and the caveats an answer then carries.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 09_rules_and_how_strongly_2_realistic.st"

| lesson dir space db deals report answer |
lesson := Lesson named: 'm09_2'.
dir := FileSystem temp / ('pbst-model-m09_2-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'erp'.

"The ERP, its two rules that report instead of refusing, and four deals, two of them for 0."
db run: [:tr | tr installModule: 'erp_model'].
db run: [:tr | tr installModule: 'erp_rules'].
deals := db run: [:tr | | s ann pat |
    s := tr semanticSession.
    ann := s create: 'erp.User' with: { 'login' -> 'ann'. 'name' -> 'Ann Lee' }.
    pat := s create: 'erp.Person' with: { 'name' -> 'Pat Doe'. 'company' -> 'Globex' }.
    #(1 2 3 4) collect: [:n |
        s create: 'erp.Opportunity' with: { 'number' -> n. 'title' -> 'deal ' , n printString. 'amount' -> (Decimal fromString: (#('12000' '0' '0' '30000') at: n)). 'owner' -> ann. 'contact' -> pat }]].

"A warned rule looks only at what a commit touches. An audit reads every stored deal."
report := db run: [:tr | tr semanticSession audit: 'erp.Opportunity.positive_amount'].
lesson check: 'four checked' is: (report at: 'checked') equals: 4.
lesson check: 'two conform' is: (report at: 'conforming') equals: 2.
lesson check: 'two violate' is: (report at: 'violators') size equals: 2.

"The report is about one version and stays true of it. The description of the kind shows the latest one."
lesson check: 'the description names the report''s version' is: ((((db newTransaction model describe: 'erp.Opportunity') at: 'reports') at: 'positive_amount') at: 'version') equals: (report at: 'version').

"A sum over the amounts is a correct sum of what is stored, and says which rules some of it breaks."
db run: [:tr | tr semanticSession update: (deals at: 4) with: { 'amount' -> (Decimal fromString: '60000') }].
answer := ((db newTransaction model extentOf: 'erp.Opportunity') aggregate: (PBAggregate sum: 'amount')) answer.
lesson check: 'the sum' is: (answer rows first at: 'sum') printString equals: '72000'.
lesson check: 'with a caveat for each rule' is: ((answer caveats collect: [:each | each at: 'rule']) asSortedCollection: [:a :b | a < b]) asArray equals: #('erp.Opportunity.amount_cap' 'erp.Opportunity.positive_amount').

space close.
lesson finish.
