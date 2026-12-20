"EXPECT: m08_1 ok (11 checks)"
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_labels'.
Import from: 'protobase/modules/erp_crm'.
Import from: '../tutorial/_lesson'.

"Model chapter M8, Modules and extension: the first example, simple.
 Chapter: docs/tutorial/model/08-modules-and-extension.md

 What it shows: the modules a database lists, and the one order every reader loads them in; which modules
 extend the kind erp.Opportunity, the module loaded last first; the order in which a name is searched from
 the kind's catalog object; which definition of currency answers, and from which module; and, with two
 modules declared here that do not depend on each other, that a tie in the load order is broken by name and
 that two lists of the same names give one order and one answer.

 It reads the database examples/model/build_modules.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_MODULES. It commits nothing.
 Without PROTOBASEST_MODEL_MODULES it skips; run_with_modules_database.sh, beside it, builds the database with
 proto_db 2.0.0rc6 and runs it (tests/run_tests.sh runs that script).
 Run it: PROTOBASEST_MODEL_MODULES=<space directory> STPATH=<repository>/src protost 08_modules_and_extension_1_simple.st"

| lesson path db snap registry chain entry order one two record found |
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
lesson check: 'the definition last in load order answers' is: entry currency equals: 'USD'.
lesson check: 'it is erp_crm''s' is: (entry resolve: 'currency') module equals: 'erp_crm'.
lesson check: 'it is a data default' is: (entry resolve: 'currency') kind equals: #data.

"Two teams that do not know each other: two modules, neither depending on the other, both defining currency."
PBModule subclass: #ErpFinanceModule.
ErpFinanceModule class >> moduleName  ^ 'erp_finance'.
ErpFinanceModule class >> depends     ^ #('erp_model').
ErpFinanceModule class >> extensions  ^ { ErpFinanceOpportunity }.
PBExtension subclass: #ErpFinanceOpportunity.
ErpFinanceOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpFinanceOpportunity class >> currency ^ 'EUR'.

PBModule subclass: #ErpExportModule.
ErpExportModule class >> moduleName  ^ 'erp_export'.
ErpExportModule class >> depends     ^ #('erp_model').
ErpExportModule class >> extensions  ^ { ErpExportOpportunity }.
PBExtension subclass: #ErpExportOpportunity.
ErpExportOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpExportOpportunity class >> currency ^ 'BRL'.

"The same four names in the two orders two databases could have installed them in: each list builds a registry."
one := PBRegistry build: #('base' 'erp_model' 'erp_finance' 'erp_export') from: PBModuleDirectory image.
two := PBRegistry build: #('base' 'erp_model' 'erp_export' 'erp_finance') from: PBModuleDirectory image.
one key printNl.
lesson check: 'one load order from either list' is: two key equals: one key.
lesson check: 'the tie is broken by name' is: one key equals: #('base' 'erp_model' 'erp_export' 'erp_finance').
lesson check: 'erp_finance, last in load order, is searched first'
  is: ((two chainOf: 'erp.Opportunity') collect: [:link | link module]) equals: #('erp_finance' 'erp_export' 'erp_model').

"A record in memory whose one parent is the kind's name, searched through each registry."
record := PBObject withAll: #() parents: #('erp.Opportunity').
found := { PBResolution resolve: 'currency' in: record registry: one. PBResolution resolve: 'currency' in: record registry: two }.
lesson check: 'both registries answer EUR, erp_finance''s'
  is: (found collect: [:each | { each value. each module }]) equals: #(#('EUR' 'erp_finance') #('EUR' 'erp_finance')).
lesson finish.
