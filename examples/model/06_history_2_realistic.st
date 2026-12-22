"EXPECT: m06_2 ok (15 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M6, History: the second example, realistic.
 Chapter: docs/tutorial/model/06-history.md

 What it shows: a version holds its model as well as its data. Version 8 describes a product's sku; the
 glossary review (version 9) renamed it code, so version 9 describes code, with sku as another name for it,
 and records the rename as a migration, declared: the stored data was not rewritten. The widget's stored
 record still holds sku; a read now converts it, and answers both names. Read as of version 8, the widget
 has the names of version 8, and code is not one of them.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 06_history_2_realistic.st"

| lesson db history view before code rename widget stored widgetThen |
lesson := Lesson named: 'm06_2'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
history := db history.
view := (db snapshotAt: history first) model.

"The model before the glossary review, at version 8, and now: a product's sku became its code."
before := (db snapshotAt: (history detect: [:entry | entry version = 8])) model.
lesson check: 'version 8 describes sku' isTrue: ((before describe: 'erp.Product') attributeNamed: 'sku') notNil.
lesson check: 'and no code' isTrue: ((before describe: 'erp.Product') attributeNamed: 'code') isNil.
code := (view describe: 'erp.Product') attributeNamed: 'code'.
lesson check: 'version 9 describes code' isTrue: code notNil.
lesson check: 'with sku as another name for it' is: (code at: 'aliases') equals: #('sku').

"What changed, as the model of version 9 records it."
rename := (view describe: 'erp.Product') migrations first.
lesson check: 'a rename' is: (rename at: 'op') equals: 'rename'.
lesson check: 'from sku to code' is: {(rename at: 'from') at: 'name'. (rename at: 'to') at: 'name'} equals: #('sku' 'code').
lesson check: 'the stored records are not rewritten' is: (rename at: 'state') equals: 'declared'.
lesson check: 'version 8 records no migration' isTrue: (before describe: 'erp.Product') migrations isEmpty.

"The widget now: its stored record still says sku, and the read converts it."
widget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'widget')) members first.
lesson check: 'its code' is: widget code equals: 'WID-01'.
lesson check: 'the old name still reads it' is: widget sku equals: 'WID-01'.
stored := (db snapshotAt: history first) getMutable: widget cell.
lesson check: 'the stored record holds sku' isTrue: (stored attributeNames includes: 'sku').
lesson check: 'and no code' is: (stored attributeNames includes: 'code') equals: false.
lesson check: 'the record read is converted' isTrue: (widget record hasDefinedAttr: 'code').

"Read as of version 8, the widget has the names of version 8."
widgetThen := before entityAt: widget cell.
lesson check: 'its sku' is: widgetThen sku equals: 'WID-01'.
lesson check: 'code is not a name of version 8' signals: MessageNotUnderstood containing: 'code' during: [widgetThen code].
lesson finish.
