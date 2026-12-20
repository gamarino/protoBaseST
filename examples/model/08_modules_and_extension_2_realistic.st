"EXPECT: m08_2 ok (5 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_labels'.
Import from: 'protobase/modules/erp_crm'.
Import from: '../tutorial/_lesson'.

"Model chapter M8, Modules and extension: the second example, realistic.
 Chapter: docs/tutorial/model/08-modules-and-extension.md

 What it shows: a deal's label, a method two modules define. erp_crm's definition answers and calls
 erp_labels' through inherited, with the same deal; currency, sent from inside the method, finds the default
 of the module last in load order. Read as the database was before erp_crm was installed, the same deal answers with the modules of
 then. No record was rewritten: the deal was written before either module existed.

 It reads the database examples/model/build_modules.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_MODULES. It commits nothing. Phase 3 brings the entity reads
 (extentOf:, where:) and the stage default the label shows.
 Without PROTOBASEST_MODEL_MODULES it skips; run_with_modules_database.sh, beside it, builds the database with
 proto_db 2.0.0rc6 and runs it (tests/run_tests.sh runs that script).
 Run it: PROTOBASEST_MODEL_MODULES=<space directory> STPATH=<repository>/src protost 08_modules_and_extension_2_realistic.st"

| lesson path db now before deal dealBefore |
lesson := Lesson named: 'm08_2'.
path := Smalltalk getenv: 'PROTOBASEST_MODEL_MODULES'.
path isNil ifTrue: ['SKIP: PROTOBASEST_MODEL_MODULES is not set (run_with_modules_database.sh builds the database and sets it)' displayNl. Smalltalk exit: 0].
db := (PBObjectSpace storage: (PBFileStorage path: path)) openDatabase: 'erp'.

"Deal 1 today, with erp_model, erp_labels and erp_crm."
now := (db snapshotAt: db history first) model.
deal := ((now extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1)) members first.
deal label displayNl.
lesson check: 'erp_crm''s label, around erp_labels''' is: deal label equals: '#1 ERP licences (lead), expected 6000.0 USD'.
lesson check: 'the label is erp_crm''s' is: (deal resolve: 'label') module equals: 'erp_crm'.

"The same deal, read as the database was before erp_crm was installed: the modules of then."
before := (db snapshotAt: (db history at: 2)) model.
dealBefore := before entityAt: deal cell.
dealBefore label displayNl.
lesson check: 'erp_labels'' label alone' is: dealBefore label equals: '#1 ERP licences (lead)'.
lesson check: 'and its currency' is: dealBefore currency equals: 'ARS'.
lesson check: 'one deal, one cell' is: dealBefore cell equals: deal cell.
lesson finish.
