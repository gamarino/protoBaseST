"EXPECT: m12_3 ok (8 checks)"
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/12-time-and-identity.md

 What it shows: a new kind declared as data, read back as a value, and the difference between a kind and a class.

 It creates its own database in a new temporary directory and writes it from Smalltalk (the write spelling
 S5-W; data types since phase 5, Task 14).
 Run it: STPATH=<repository>/src protost 12_time_and_identity_3_edge.st"

| lesson dir space db proposal session type visit deal |
lesson := Lesson named: 'm12_3'.
dir := FileSystem temp / ('pbst-model-m12_3-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'erp'.

"A site visit: a thing the business never tracked. No module declares it, and no class is written."
db run: [:tr | tr installModule: 'erp_model'].
deal := db run: [:tr | | s ann pat |
    s := tr semanticSession.
    ann := s create: 'erp.User' with: { 'login' -> 'ann'. 'name' -> 'Ann Lee' }.
    pat := s create: 'erp.Person' with: { 'name' -> 'Pat Doe' }.
    s create: 'erp.Opportunity' with: { 'number' -> 1. 'title' -> 'ERP licences'. 'amount' -> (Decimal fromString: '12000'). 'owner' -> ann. 'contact' -> pat }].

"Somebody proposes the kind; somebody else accepts it."
proposal := db run: [:tr | tr semanticSession proposeType: 'erp.SiteVisit' supertypes: #() elements: {
        PBFieldDescriptor named: 'day' type: 'date' with: { 'required' -> true }.
        PBFieldDescriptor named: 'minutes' type: 'int'.
        PBRelationDescriptor named: 'opportunity' target: 'erp.Opportunity' with: { 'cardinality' -> 'many-to-0..1'. 'inverse' -> 'visits' }.
        PBInvariant expression: 'minutes > 0' with: { 'name' -> 'positive_minutes'. 'meaning' -> 'A visit takes some time' } }
    entity: { 'meaning' -> 'A visit to a client''s site' } module: 'field_ops']
    attributedTo: (PBAttribution fields: { 'agent' -> 'claude'. 'on_behalf_of' -> 'carla' }).
db run: [:tr | tr semanticSession accept: proposal] attributedTo: (PBAttribution agent: 'carla').

"The kind is a value the session answers. It is read, not defined by a class."
session := db newTransaction semanticSession.
type := session typeNamed: 'erp.SiteVisit'.
lesson check: 'declared as data' isTrue: type isDeclaredAsData.
lesson check: 'no supertypes' is: type supertypes asArray equals: #().
lesson check: 'field_ops is a label, not an installed module' is: db newTransaction installedModules asArray equals: #('base' 'erp_model').
lesson check: 'and shows in the provenance' is: (db newTransaction semanticSession typeNamed: 'erp.SiteVisit') provenance first equals: 'data:field_ops'.

"A record of it is created, read and checked like any other."
visit := db run: [:tr | tr semanticSession create: type name with: { 'day' -> (CalendarDate year: 2026 month: 9 day: 14). 'minutes' -> 90. 'opportunity' -> deal }].
session := db newTransaction semanticSession.
lesson check: 'its kind, asked of the session' is: (session typeOf: visit) name equals: 'erp.SiteVisit'.
lesson check: 'its class is the one class of every entity' is: visit class equals: PBEntityVersion.
lesson check: 'and no class of the image declares the kind' is: (PBExtension allSubclasses anySatisfy: [:k | k typeName = 'erp.SiteVisit']) equals: false.
lesson check: 'its rule holds' signals: PBValidationError containing: 'The invariant positive_minutes of erp.SiteVisit does not hold' during: [
    db run: [:tr | tr semanticSession create: type name with: { 'day' -> (CalendarDate year: 2026 month: 9 day: 15). 'minutes' -> 0 }]].

space close.
lesson finish.
