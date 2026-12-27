"EXPECT: m08_4 ok (5 checks)"
"PENDING: phase 5 Task 8. Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 8' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_labels'.
Import from: 'protobase/modules/erp_crm'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/08-modules-and-extension.md

 What it shows: installing modules: dependencies come with them, and two install orders give one load order.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 08_modules_and_extension_4_install.st"

| lesson dir space db other first second currency |
lesson := Lesson named: 'm08_4'.
dir := FileSystem temp / ('pbst-model-m08_4-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'erp'.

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

"A second database, so that the two teams' modules can be installed in the other order."
other := space newDatabase: 'erp2'.
db run: [:tr | tr installModule: 'erp_finance'].
db run: [:tr | tr installModule: 'erp_export'].
other run: [:tr | tr installModule: 'erp_export'].
other run: [:tr | tr installModule: 'erp_finance'].
first := db snapshotAt: db history first.
second := other snapshotAt: other history first.

"Each database lists the names as they were installed; base and the dependency erp_model came with the first."
lesson check: 'the first list' is: db newTransaction installedModules asArray equals: #('base' 'erp_model' 'erp_finance' 'erp_export').
lesson check: 'the second list' is: other newTransaction installedModules asArray equals: #('base' 'erp_model' 'erp_export' 'erp_finance').

"One load order from either list, and so one answer."
lesson check: 'one load order' is: first registry key equals: second registry key.
currency := [:aSnapshot | (aSnapshot view: ((aSnapshot getRootObject: '__catalog') at: 'erp.Opportunity')) currency].
lesson check: 'the same currency' is: {currency value: first. currency value: second} equals: #('EUR' 'EUR').

"Installing erp_crm brings the modules it depends on that the list lacks."
db run: [:tr | tr installModule: 'erp_crm'].
lesson check: 'erp_labels came too' isTrue: (db newTransaction installedModules includes: 'erp_labels').

space close.
lesson finish.
