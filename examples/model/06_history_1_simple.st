"EXPECT: m06_1 ok (6 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M6, History: the first example, simple.
 Chapter: docs/tutorial/model/06-history.md

 What it shows: every commit left a version of the database, numbered, and every version stays readable.
 The database has ten, from 9 (now) down to 0 (empty). Pat Doe works at Meridian Holdings now; read at
 version 5, the CRM import, she works at Northgate Trading. A report keeps the reference of the version it
 read, and the reference opens that version again, with the same entities.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 06_history_1_simple.st"

| lesson db history view pat then ref again |
lesson := Lesson named: 'm06_1'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.

"The database's states, newest first: each one is a version, numbered."
history := db history.
lesson check: 'ten states, from version 9 down to the empty database' is: (history collect: [:entry | entry version]) asArray equals: #(9 8 7 6 5 4 3 2 1 0).
view := (db snapshotAt: history first) model.
lesson check: 'the model read is version 9' is: view version equals: 9.

"Pat Doe now, and as the CRM import wrote her, at version 5."
pat := ((view extentOf: 'erp.Person') where: ((PBAttr named: 'name') eq: 'Pat Doe')) members first.
then := (db snapshotAt: (history detect: [:entry | entry version = 5])) model.
lesson check: 'Pat works at Meridian Holdings now' is: pat company equals: 'Meridian Holdings'.
lesson check: 'at version 5 she worked at Northgate Trading' is: (then entityAt: pat cell) company equals: 'Northgate Trading'.

"A report keeps the reference of the version it read; the reference opens that version again."
ref := view versionRef.
again := (db snapshotAt: ref) model.
lesson check: 'the reference names the same version' is: again version equals: view version.
lesson check: 'and reads the same Pat' is: (again entityAt: pat cell) equals: pat.
lesson finish.
