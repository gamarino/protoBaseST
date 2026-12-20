"EXPECT: m02_2 ok (8 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M2, Things and kinds: the second example, realistic.
 Chapter: docs/tutorial/model/02-things-and-kinds.md

 What it shows: the same deal read twice, as the CRM import wrote it and after Ann's review moved it on.
 Its plain values changed (stage, probability); it did not: it is in the same cell, and found again by
 what it is (Ann's deal number 1) it is in that cell. The two readings are not equal, because they read
 two stored records of the deal; two readings of Ann, whose stored record was not rewritten, are.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 02_things_and_kinds_2_realistic.st"

| lesson db history now before ann dealNow dealBefore annBefore again |
lesson := Lesson named: 'm02_2'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
history := db history.
now := (db snapshotAt: history first) model.
"Newest first: the glossary review, Ann's review of deal 1, a quote, a contact's move, then the CRM import."
before := (db snapshotAt: (history at: 5)) model.

"Deal 1 today, and the same deal as the CRM import wrote it, found by its cell."
ann := ((now extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
dealNow := ((now from: ann via: 'opportunities') orderBy: 'number') members first.
dealBefore := before entityAt: dealNow cell.
dealBefore stage displayNl.
dealNow stage displayNl.
lesson check: 'the import wrote it as qualified' is: dealBefore stage equals: 'qualified'.
lesson check: 'the review moved it to proposal' is: dealNow stage equals: 'proposal'.
lesson check: 'its chance of winning went up' isTrue: dealBefore probability < dealNow probability.
lesson check: 'its title did not change' is: dealBefore title equals: dealNow title.

"Two readings of one entity from two stored records: not equal, yet the same one."
lesson check: 'the two readings are not equal' is: dealBefore = dealNow equals: false.

"Found again by what it is, Ann's deal number 1, in the database as the import left it."
annBefore := ((before extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
again := ((before from: annBefore via: 'opportunities') orderBy: 'number') members first.
lesson check: 'found again, it is in the same cell' is: again cell equals: dealNow cell.
lesson check: 'and it reads as the cell read' is: again equals: dealBefore.

"Ann's stored record was not rewritten between the two: her two readings are equal."
lesson check: 'Ann read twice is equal' is: annBefore equals: ann.
lesson finish.
