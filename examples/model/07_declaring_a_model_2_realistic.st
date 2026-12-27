"EXPECT: m07_2 ok (7 checks)"
"PENDING: phase 5 Task 11 (its erp_model writes reach the enforced invariants, refused until Task 11). Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 11' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/07-declaring-a-model-in-smalltalk.md

 What it shows: installing the ERP module, asking its catalog, and writing data the catalog governs.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 07_declaring_a_model_2_realistic.st"

| lesson dir space db view opportunity ann pat deal |
lesson := Lesson named: 'm07_2'.
dir := FileSystem temp / ('pbst-model-m07_2-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'erp'.

"The ERP's sales model, the shipped module of the M8 chapter's database, installed from Smalltalk."
db run: [:tr | tr installModule: 'erp_model'].
view := db newTransaction model.
opportunity := view describe: 'erp.Opportunity'.
lesson check: 'what an opportunity is' is: opportunity meaning equals: 'A possible sale to a customer, owned by a user, moving through stages'.
lesson check: 'also called a deal' is: (opportunity at: 'synonyms') asArray equals: #('deal').
lesson check: 'the unit of its amount' is: ((opportunity attributeNamed: 'amount') at: 'unit') equals: 'currency:company'.
lesson check: 'expected is computed, not stored' is: ((opportunity attributeNamed: 'expected') at: 'kind') equals: 'computed'.
lesson check: 'and says which module declares it' is: ((opportunity attributeNamed: 'expected') at: 'provenance') first equals: 'erp_model'.

"Write one user, one contact and one deal. The session checks each write against the catalog."
deal := db run: [:tr | | s |
    s := tr semanticSession.
    ann := s create: 'erp.User' with: { 'login' -> 'ann'. 'name' -> 'Ann Lee' }.
    pat := s create: 'erp.Person' with: { 'name' -> 'Pat Doe'. 'company' -> 'Globex' }.
    s create: 'erp.Opportunity' with: { 'number' -> 1. 'title' -> 'ERP licences'. 'amount' -> (Decimal fromString: '12000'). 'owner' -> ann. 'contact' -> pat }].
view := db newTransaction model.
lesson check: 'the default stage, from the catalog' is: (view entityAt: deal cell) stage equals: 'lead'.

"A name the catalog does not declare is refused, so a typo never becomes a fact."
lesson check: 'the typo is refused' signals: PBValidationError containing: 'has no attribute or role ''amout''' during: [
    db run: [:tr | tr semanticSession update: deal with: { 'amout' -> (Decimal fromString: '1') }]].

space close.
lesson finish.
