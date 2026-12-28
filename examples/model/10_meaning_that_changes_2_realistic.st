"EXPECT: m10_2 ok (6 checks)"
"PENDING: phase 5 Task 15. Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 15' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/10-meaning-that-changes.md

 What it shows: renaming a fact by a migration, reading it by either name, and rewriting the stored records.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 10_meaning_that_changes_2_realistic.st"

| lesson dir space db deals migration view done |
lesson := Lesson named: 'm10_2'.
dir := FileSystem temp / ('pbst-model-m10_2-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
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

"Rename amount to contract_value: declare it, then accept it. No stored record is rewritten."
migration := db run: [:tr | | s id |
    s := tr semanticSession.
    id := s proposeMigration: 'rename' about: 'erp.Opportunity.amount' to: { 'name' -> 'contract_value' } conversion: nil reason: 'finance calls it the contract value'.
    s accept: id] attributedTo: (PBAttribution agent: 'carla').
view := db newTransaction model.
lesson check: 'the new name reads' is: (view entityAt: (deals at: 1) cell) contract_value printString equals: '1000'.
lesson check: 'the old name still reads' is: (view entityAt: (deals at: 1) cell) amount printString equals: '1000'.
lesson check: 'the migration is declared' is: (((view describe: 'erp.Opportunity') migrations first) at: 'state') equals: 'declared'.

"A backfill rewrites the stored records in batches, as ordinary commits, when somebody chooses."
done := db backfill: migration attributedTo: (PBAttribution agent: 'carla') batch: 2.
lesson check: 'three rewritten' is: (done at: 'converted') equals: 3.
lesson check: 'nothing left' is: (done at: 'remaining') equals: 0.
lesson check: 'the migration is complete' is: (done at: 'state') equals: 'complete'.

space close.
lesson finish.
