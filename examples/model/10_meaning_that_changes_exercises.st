"EXPECT: m10_x ok (4 checks)"
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/10-meaning-that-changes.md

 What it shows: the exercises of the chapter, checked.

 It creates its own database in a new temporary directory and writes it from Smalltalk (the write spelling
 S5-W; it runs since phase 5, Task 13).
 Run it: STPATH=<repository>/src protost 10_meaning_that_changes_exercises.st"

| lesson dir space db deals proposal view records open |
lesson := Lesson named: 'm10_x'.
dir := FileSystem temp / ('pbst-model-m10_x-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'erp'.

"The ERP and three deals, loaded by an import that says where they came from."
db run: [:tr | tr installModule: 'erp_model'].
deals := db run: [:tr | | s ann pat |
    s := tr semanticSession.
    ann := s create: 'erp.User' with: { 'login' -> 'ann'. 'name' -> 'Ann Lee' }.
    pat := s create: 'erp.Person' with: { 'name' -> 'Pat Doe'. 'company' -> 'Globex' }.
    #(1 2 3) collect: [:n |
        s create: 'erp.Opportunity' with: { 'number' -> n. 'title' -> ('Deal ' , n printString). 'amount' -> (Decimal fromString: (#('1000' '2000' '3000') at: n)). 'owner' -> ann. 'contact' -> pat }]]
    attributedTo: (PBAttribution fields: { 'agent' -> 'loader'. 'activity' -> 'crm-import' }).

"Exercise 1: propose a definition and withdraw it. What does a reader see?"
proposal := db run: [:tr | tr semanticSession propose: 'definition' about: 'erp.Opportunity' value: { 'en' -> 'Any deal, signed or not' }]
    attributedTo: (PBAttribution agent: 'ann').
db run: [:tr | tr semanticSession withdraw: proposal reason: 'too vague'] attributedTo: (PBAttribution agent: 'ann').
view := db newTransaction model.
lesson check: 'exercise 1, the meaning is unchanged' is: (view describe: 'erp.Opportunity') meaning equals: 'A possible sale to a customer, owned by a user, moving through stages'.
lesson check: 'exercise 1, both records remain' is: ((view statementsAbout: 'erp.Opportunity') collect: [:each | each at: 'status']) asArray equals: #('proposed' 'superseded').
records := view statementsAbout: 'erp.Opportunity'.
open := records select: [:r | (r at: 'status') = 'proposed' and: [(records anySatisfy: [:o | (o at: 'supersedes') = (r at: 'id')]) not]].
lesson check: 'exercise 1, no proposal is still open' is: open size equals: 0.

"Exercise 2: put an entity note on deal 1 under a name no module declares."
db run: [:tr | tr semanticSession note: (deals at: 1) named: 'region' value: 'EMEA'] attributedTo: (PBAttribution agent: 'ann').
lesson check: 'exercise 2, the note' is: ((db newTransaction model entityAt: (deals at: 1) cell) notes at: 'region') equals: 'EMEA'.

space close.
lesson finish.
