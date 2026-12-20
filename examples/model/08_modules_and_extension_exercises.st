"EXPECT: m08_x ok (7 checks)"
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_labels'.
Import from: 'protobase/modules/erp_crm'.
Import from: '../tutorial/_lesson'.

"Model chapter M8, Modules and extension: the solutions of the exercises.
 Chapter: docs/tutorial/model/08-modules-and-extension.md

 It reads the database examples/model/build_modules.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_MODULES. It commits nothing: the record of exercise 2 is built in memory.
 Without PROTOBASEST_MODEL_MODULES it skips; run_with_modules_database.sh, beside it, builds the database with
 proto_db 2.0.0rc6 and runs it (tests/run_tests.sh runs that script).
 Run it: PROTOBASEST_MODEL_MODULES=<space directory> STPATH=<repository>/src protost 08_modules_and_extension_exercises.st"

| lesson path db snap before entry local found |
lesson := Lesson named: 'm08_x'.
path := Smalltalk getenv: 'PROTOBASEST_MODEL_MODULES'.
path isNil ifTrue: ['SKIP: PROTOBASEST_MODEL_MODULES is not set (run_with_modules_database.sh builds the database and sets it)' displayNl. Smalltalk exit: 0].
db := (PBObjectSpace storage: (PBFileStorage path: path)) openDatabase: 'erp'.
snap := db snapshotAt: db history first.

"Exercise 1: the version before erp_crm was installed, with the modules it lists."
before := db snapshotAt: (db history at: 2).
before registry key printNl.
lesson check: 'exercise 1, its modules' is: before registry key equals: #('base' 'erp_model' 'erp_labels').
entry := before view: ((before getRootObject: '__catalog') at: 'erp.Opportunity').
lesson check: 'exercise 1, its currency' is: entry currency equals: 'ARS'.

"Exercise 2: a record of one's own, in memory, with its own currency."
local := snap view: (PBObject withAll: { 'currency' -> 'EUR' } parents: #('erp.Opportunity')).
lesson check: 'exercise 2, its own value' is: local currency equals: 'EUR'.
lesson check: 'exercise 2, found in the record' is: (local resolve: 'currency') kind equals: #own.
lesson check: 'exercise 2, at position 0' is: (local resolve: 'currency') position equals: 0.

"Exercise 3: who answers label, and what a name nobody defines answers."
entry := snap view: ((snap getRootObject: '__catalog') at: 'erp.Opportunity').
found := entry resolve: 'label'.
lesson check: 'exercise 3, a method of erp_crm' is: { found kind. found module } equals: #(#method 'erp_crm').
lesson check: 'exercise 3, a miss' isTrue: (entry resolve: 'zz_missing') isMiss.
lesson finish.
