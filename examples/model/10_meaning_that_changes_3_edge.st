"EXPECT: m10_3 ok (5 checks)"
"PENDING: phase 5 Task 15. Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 15' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/10-meaning-that-changes.md

 What it shows: a note about an answer, the policy that keeps a delegate from accepting, a name that cannot be reused, and a retraction.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 10_meaning_that_changes_3_edge.st"

| lesson dir space db deals view proposal accepted total |
lesson := Lesson named: 'm10_3'.
dir := FileSystem temp / ('pbst-model-m10_3-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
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

"A definition accepted after a series of figures began travels with the next answer as a caveat."
db run: [:tr | | s id |
    s := tr semanticSession.
    id := s propose: 'definition' about: 'erp.Opportunity.amount' value: { 'en' -> 'The list price of the sale' }.
    s accept: id] attributedTo: (PBAttribution agent: 'carla').
total := (((db newTransaction model extentOf: 'erp.Opportunity') aggregate: (PBAggregate sum: 'amount')) since: 2) answer.
lesson check: 'the figure says its meaning changed' is: (total caveats detect: [:each | (each at: 'kind') = 'definition_changed']) notNil equals: true.

"An assistant acting for Ann may propose. The default policy does not let it accept."
proposal := db run: [:tr | tr semanticSession propose: 'alt_label' about: 'erp.Opportunity' value: { 'en' -> 'prospect' }]
    attributedTo: (PBAttribution fields: { 'agent' -> 'claude'. 'on_behalf_of' -> 'ann' }).
lesson check: 'refused' signals: PBValidationError containing: 'the acceptance policy refuses this statement' during: [
    db run: [:tr | tr semanticSession accept: proposal] attributedTo: (PBAttribution fields: { 'agent' -> 'claude'. 'on_behalf_of' -> 'ann' })].

"Rename amount. The old name is kept and can never name anything else."
db run: [:tr | | s id |
    s := tr semanticSession.
    id := s proposeMigration: 'rename' about: 'erp.Opportunity.amount' to: { 'name' -> 'contract_value' } conversion: nil reason: nil.
    s accept: id] attributedTo: (PBAttribution agent: 'carla').
lesson check: 'the old name is taken for good' signals: PBValidationError containing: 'is perennial on' during: [
    db run: [:tr | tr semanticSession propose: 'defined_concept' about: 'erp.Opportunity.amount' value: #('const' 0)] attributedTo: (PBAttribution agent: 'carla')].

"Undoing a change is a new record with a reason, never an edit."
accepted := db run: [:tr | | s id |
    s := tr semanticSession.
    id := s propose: 'definition' about: 'erp.Person' value: { 'en' -> 'A customer company''s contact' }.
    s accept: id] attributedTo: (PBAttribution agent: 'carla').
db run: [:tr | tr semanticSession retract: accepted reason: 'it excludes suppliers'' contacts'] attributedTo: (PBAttribution agent: 'carla').
view := db newTransaction model.
lesson check: 'the first meaning is back' is: (view describe: 'erp.Person') meaning equals: 'A contact at a customer company'.
lesson check: 'and every record is kept' is: ((view statementsAbout: 'erp.Person') collect: [:each | each at: 'status']) asArray equals: #('proposed' 'accepted' 'retracted').

space close.
lesson finish.
