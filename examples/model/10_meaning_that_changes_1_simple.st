"EXPECT: m10_1 ok (4 checks)"
"PENDING: phase 5 Task 13. Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 13' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/10-meaning-that-changes.md

 What it shows: a proposed definition changes nothing until it is accepted, and both keep who wrote them.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 10_meaning_that_changes_1_simple.st"

| lesson dir space db deals meaning proposal view states |
lesson := Lesson named: 'm10_1'.
dir := FileSystem temp / ('pbst-model-m10_1-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'erp'.

"The ERP and three deals, loaded by an import that says where they came from."
db run: [:tr | tr installModule: 'erp_model'].
deals := db run: [:tr | | s ann pat |
    s := tr semanticSession.
    ann := s create: 'erp.User' with: { 'login' -> 'ann'. 'name' -> 'Ann Lee' }.
    pat := s create: 'erp.Person' with: { 'name' -> 'Pat Doe'. 'company' -> 'Globex' }.
    #(1 2 3) collect: [:n |
        s create: 'erp.Opportunity' with: { 'number' -> n. 'title' -> 'Deal ' , n printString. 'amount' -> (Decimal fromString: (#('1000' '2000' '3000') at: n)). 'owner' -> ann. 'contact' -> pat }]]
    attributedTo: (PBAttribution fields: { 'agent' -> 'loader'. 'activity' -> 'crm-import' }).

"Ann proposes a definition. It is recorded, and nothing anyone reads changes."
meaning := 'A possible sale: from the first qualified contact until it is won or lost'.
proposal := db run: [:tr | tr semanticSession propose: 'definition' about: 'erp.Opportunity' value: { 'en' -> meaning }]
    attributedTo: (PBAttribution agent: 'ann').
view := db newTransaction model.
lesson check: 'the old meaning still holds' is: (view describe: 'erp.Opportunity') meaning equals: 'A possible sale to a customer, owned by a user, moving through stages'.

"Carla accepts it, with a reason. The acceptance is a second record; the proposal is not edited."
db run: [:tr | tr semanticSession accept: proposal reason: 'agreed with sales'] attributedTo: (PBAttribution agent: 'carla').
view := db newTransaction model.
lesson check: 'the new meaning is in force' is: (view describe: 'erp.Opportunity') meaning equals: meaning.
states := (view statementsAbout: 'erp.Opportunity') collect: [:each | each at: 'status'].
lesson check: 'two records' is: states asArray equals: #('proposed' 'accepted').
lesson check: 'the acceptance says who' is: (((view statementsAbout: 'erp.Opportunity') last at: 'attribution') at: 'agent') equals: 'carla'.

space close.
lesson finish.
