"EXPECT: m09_x ok (7 checks)"
"PENDING: phase 5 Task 12. Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 12' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_rules'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/09-rules-and-how-strongly.md

 What it shows: the exercises of the chapter, checked.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 09_rules_and_how_strongly_exercises.st"

| lesson dir space db deals names report |
lesson := Lesson named: 'm09_x'.
dir := FileSystem temp / ('pbst-model-m09_x-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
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

"Exercise 1: which rules does an opportunity have?"
names := (db newTransaction model describe: 'erp.Opportunity') constraints collect: [:each | each at: 'name'].
lesson check: 'exercise 1, the structural rule of the model' isTrue: (names includes: 'probability_range').
lesson check: 'exercise 1, the warned rule' isTrue: (names includes: 'amount_cap').
lesson check: 'exercise 1, the audited rule' isTrue: (names includes: 'positive_amount').

"Exercise 2: raise deal 4 to 60000 and audit the cap, a warned rule. Then make it described."
db run: [:tr | tr semanticSession update: (deals at: 4) with: { 'amount' -> (Decimal fromString: '60000') }].
report := db run: [:tr | tr semanticSession audit: 'erp.Opportunity.amount_cap'].
lesson check: 'exercise 2, four checked' is: (report at: 'checked') equals: 4.
lesson check: 'exercise 2, one violator' is: (report at: 'violators') size equals: 1.
db run: [:tr | | s id |
    s := tr semanticSession.
    id := s propose: 'rule_level' about: 'erp.Opportunity.amount_cap' value: 'described'.
    s accept: id] attributedTo: (PBAttribution agent: 'carla').
lesson check: 'exercise 2, the model states the new level' isTrue: ((db newTransaction semanticSession verbalization: 'erp.Opportunity') includes: 'Rule amount_cap (described): A deal above 50000 needs a second approval.').
report := db run: [:tr | tr semanticSession audit: 'erp.Opportunity.amount_cap'].
lesson check: 'exercise 2, a described rule is still audited' is: (report at: 'violators') size equals: 1.

space close.
lesson finish.
