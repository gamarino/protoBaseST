"EXPECT: m09_1 ok (4 checks)"
"PENDING: phase 5 Task 12. Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 12' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_rules'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/09-rules-and-how-strongly.md

 What it shows: a rule that refuses against a rule that warns.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 09_rules_and_how_strongly_1_simple.st"

| lesson dir space db deals report |
lesson := Lesson named: 'm09_1'.
dir := FileSystem temp / ('pbst-model-m09_1-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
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

"A structural rule of the model: a probability is between 0 and 1. The write is refused."
lesson check: 'refused' signals: PBValidationError containing: 'The probability 2 is not between 0 and 1' during: [
    db run: [:tr | tr semanticSession update: (deals at: 1) with: { 'probability' -> (Decimal fromString: '2') }]].

"A warned rule: a deal above 50000 needs a second approval. The write commits, and the commit says so."
db run: [:tr | tr semanticSession update: (deals at: 4) with: { 'amount' -> (Decimal fromString: '60000') }].
lesson check: 'the amount is stored' is: (db newTransaction model entityAt: (deals at: 4) cell) amount printString equals: '60000'.
report := db newTransaction semanticSession commitReport first.
lesson check: 'the commit report names the rule' is: (report at: 'rule') equals: 'erp.Opportunity.amount_cap'.
lesson check: 'with one violator' is: (report at: 'violators') size equals: 1.

space close.
lesson finish.
