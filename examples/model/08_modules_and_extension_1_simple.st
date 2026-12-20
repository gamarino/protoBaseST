"EXPECT: m08_1 ok (6 checks)"
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_labels'.
Import from: 'protobase/modules/erp_crm'.
Import from: '../tutorial/_lesson'.

"Model chapter M8, Modules and extension: the first example, simple.
 Chapter: docs/tutorial/model/08-modules-and-extension.md

 What it shows: the modules a database lists, and the one order every reader loads them in; which modules
 extend the kind erp.Opportunity, the module loaded last first; the order in which a name is searched from
 the kind's catalog object; and which definition of currency answers, and from which module.

 It reads the database examples/model/build_modules.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_MODULES. It commits nothing.
 Without PROTOBASEST_MODEL_MODULES it skips; run_with_modules_database.sh, beside it, builds the database with
 proto_db 2.0.0rc6 and runs it (tests/run_tests.sh runs that script).
 Run it: PROTOBASEST_MODEL_MODULES=<space directory> STPATH=<repository>/src protost 08_modules_and_extension_1_simple.st"

| lesson path db snap registry chain entry order |
lesson := Lesson named: 'm08_1'.
path := Smalltalk getenv: 'PROTOBASEST_MODEL_MODULES'.
path isNil ifTrue: ['SKIP: PROTOBASEST_MODEL_MODULES is not set (run_with_modules_database.sh builds the database and sets it)' displayNl. Smalltalk exit: 0].
db := (PBObjectSpace storage: (PBFileStorage path: path)) openDatabase: 'erp'.
snap := db snapshotAt: db history first.

"The modules this version of the database lists, in the order every reader loads them."
registry := snap registry.
registry key printNl.
lesson check: 'the load order' is: registry key equals: #('base' 'erp_model' 'erp_labels' 'erp_crm').

"The modules that extend erp.Opportunity, the module loaded last first."
chain := (registry chainOf: 'erp.Opportunity') collect: [:link | link module].
chain printNl.
lesson check: 'the chain of erp.Opportunity' is: chain equals: #('erp_crm' 'erp_labels' 'erp_model').

"The kind's catalog object, read through this version's modules, and the order its names are searched in."
entry := snap view: ((snap getRootObject: '__catalog') at: 'erp.Opportunity').
order := entry linearization.
lesson check: 'the record itself first' is: order first equals: entry record.
lesson check: 'then the kind, then base' is: (order copyFrom: 2 to: order size) equals: #('erp.Opportunity' 'base').

"Which currency, and which module's definition answered."
entry currency displayNl.
lesson check: 'the newest definition answers' is: entry currency equals: 'USD'.
lesson check: 'it is erp_crm''s' is: (entry resolve: 'currency') module equals: 'erp_crm'.
lesson finish.
