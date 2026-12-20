"EXPECT: m08_3 ok (3 checks)"
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_labels'.
Import from: 'protobase/modules/erp_crm'.
Import from: '../tutorial/_lesson'.

"Model chapter M8, Modules and extension: the third example, at an edge.
 Chapter: docs/tutorial/model/08-modules-and-extension.md

 What it shows: two refusals, each named. A record that lists base before erp.Opportunity asks for an order
 that contradicts the kind's own (erp.Opportunity comes before base), so no order exists and the lookup is
 refused, never answered in some arbitrary order. A process that has no Smalltalk version of a module the
 database lists cannot build its registry, and the refusal names the module. The image holds module code
 (ErpCrmModule, ErpCrmOpportunity, ...), and still no class Opportunity.

 It reads the database examples/model/build_modules.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_MODULES. It commits nothing: the record with parents is built in memory.
 Without PROTOBASEST_MODEL_MODULES it skips; run_with_modules_database.sh, beside it, builds the database with
 proto_db 2.0.0rc6 and runs it (tests/run_tests.sh runs that script).
 Run it: PROTOBASEST_MODEL_MODULES=<space directory> STPATH=<repository>/src protost 08_modules_and_extension_3_edge.st"

| lesson path db snap odd partial |
lesson := Lesson named: 'm08_3'.
path := Smalltalk getenv: 'PROTOBASEST_MODEL_MODULES'.
path isNil ifTrue: ['SKIP: PROTOBASEST_MODEL_MODULES is not set (run_with_modules_database.sh builds the database and sets it)' displayNl. Smalltalk exit: 0].
db := (PBObjectSpace storage: (PBFileStorage path: path)) openDatabase: 'erp'.
snap := db snapshotAt: db history first.

"Module code is in the image, under its own names; the kind's name is not a class."
lesson check: 'the image has no class Opportunity' is: (Smalltalk includesKey: #Opportunity) equals: false.

"A record, in memory, that puts base before erp.Opportunity."
odd := snap view: (PBObject withAll: #() parents: #('base' 'erp.Opportunity')).
lesson check: 'no order can satisfy it' signals: PBValidationError containing: 'Inconsistent parent hierarchy: no C3 linearization can order' during: [odd currency].

"A process restricted to three of the four modules the database lists."
partial := (PBObjectSpace storage: (PBFileStorage path: path) modules: { PBBaseModule. ErpModelModule. ErpLabelsModule }) openDatabase: 'erp'.
lesson check: 'the refusal names erp_crm' signals: PBNotSupportedError containing: 'Database ''erp'' lists modules this process cannot load: Module ''erp_crm''' during: [(partial snapshotAt: partial history first) registry].
lesson finish.
