"EXPECT: m09_3 ok (3 checks)"
"PENDING: phase 5 Task 15. Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 15' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_rules'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/09-rules-and-how-strongly.md

 What it shows: an exception to an operational rule, and the promotion of a rule to a structural one.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 09_rules_and_how_strongly_3_edge.st"

| lesson dir space db deals |
lesson := Lesson named: 'm09_3'.
dir := FileSystem temp / ('pbst-model-m09_3-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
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
        s create: 'erp.Opportunity' with: { 'number' -> n. 'title' -> ('deal ' , n printString). 'amount' -> (Decimal fromString: (#('12000' '0' '0' '30000') at: n)). 'owner' -> ann. 'contact' -> pat }]].

"An exception names one deal and says why. It is recorded, with its author, and then accepted."
db run: [:tr | | s id |
    s := tr semanticSession.
    id := s propose: 'rule_exception' about: 'erp.Opportunity.amount_cap' value: { (deals at: 4) cell. 'approved by the board' }.
    s accept: id] attributedTo: (PBAttribution agent: 'carla').
db run: [:tr | tr semanticSession update: (deals at: 4) with: { 'amount' -> (Decimal fromString: '60000') }].
lesson check: 'the exempted deal is not reported' is: db newTransaction semanticSession commitReport size equals: 0.

"Promoting a rule makes it refuse. It is allowed only if every stored deal already satisfies it."
lesson check: 'two deals still break it' signals: PBValidationError containing: 'positive_amount' during: [
    db run: [:tr | tr semanticSession promote: 'erp.Opportunity.positive_amount' reason: 'every deal carries its value'] attributedTo: (PBAttribution agent: 'carla')].

"Fix the two deals the audit would name, then promote; from then on an amount of 0 is refused."
db run: [:tr | | s |
    s := tr semanticSession.
    s update: (deals at: 2) with: { 'amount' -> (Decimal fromString: '500') }.
    s update: (deals at: 3) with: { 'amount' -> (Decimal fromString: '800') }].
db run: [:tr | tr semanticSession promote: 'erp.Opportunity.positive_amount' reason: 'every deal carries its value'] attributedTo: (PBAttribution agent: 'carla').
lesson check: 'now it refuses' signals: PBValidationError containing: 'positive' during: [
    db run: [:tr | tr semanticSession update: (deals at: 1) with: { 'amount' -> (Decimal fromString: '0') }]].

space close.
lesson finish.
