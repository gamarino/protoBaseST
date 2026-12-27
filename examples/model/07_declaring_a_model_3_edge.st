"EXPECT: m07_3 ok (4 checks)"
"PENDING: phase 5 Task 9. Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 9' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/07-declaring-a-model-in-smalltalk.md

 What it shows: installing twice, installing a module nobody has code for, and a kind no installed module declares.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 07_declaring_a_model_3_edge.st"

| lesson dir space db before |
lesson := Lesson named: 'm07_3'.
dir := FileSystem temp / ('pbst-model-m07_3-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'erp'.

"Installing an installed module adds only what it lacks: here, nothing."
db run: [:tr | tr installModule: 'erp_model'].
db run: [:tr | tr installModule: 'erp_model'].
before := db newTransaction installedModules asArray.
lesson check: 'installed once' is: before equals: #('base' 'erp_model').

"A module no program has code for is refused, and nothing of it is left pending."
lesson check: 'no code, no install' signals: PBNotSupportedError containing: 'erp_nothing' during: [
    db run: [:tr | tr installModule: 'erp_nothing']].
lesson check: 'the list is as it was' is: db newTransaction installedModules asArray equals: before.

"erp.Product is declared by erp_sales, which this database has not installed."
lesson check: 'a kind the catalog does not have' signals: PBValidationError containing: 'erp.Product' during: [
    db run: [:tr | tr semanticSession create: 'erp.Product' with: { 'name' -> 'widget' }]].

space close.
lesson finish.
