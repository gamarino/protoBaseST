"EXPECT: m01_3 ok (4 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: '../tutorial/_lesson'.

"Model chapter M1, Ask the model: the third example, at an edge.
 Chapter: docs/tutorial/model/01-ask-the-model.md

 What it shows: a term the catalog does not name ('advertising spend') is refused, not guessed; and a word
 that appears inside a definition ('revenue') is not, for that, a kind of thing the database describes.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 01_ask_the_model_3_edge.st"

| lesson db view refusal retail |
lesson := Lesson named: 'm01_3'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"A term the catalog does not name: nothing answers to it, and describe: refuses it."
lesson check: 'no kind answers to advertising' isTrue: (view entitiesMatching: 'advertising') isEmpty.
refusal := lesson check: 'describe: refuses the term' signals: PBValidationError containing: 'advertising spend' during: [view describe: 'advertising spend'].
refusal displayNl.

"A word inside a definition is not a kind: 'revenue' is in Retail's definition of an order's total."
lesson check: 'no kind answers to revenue' isTrue: (view entitiesMatching: 'revenue') isEmpty.
retail := ((view describe: 'erp.SalesOrder' qualifiers: {'business_unit' -> 'Retail'} asDictionary) at: 'attributes') detect: [:each | (each at: 'name') = 'total'].
lesson check: 'the word is in a definition' isTrue: ((retail at: 'meaning') includesSubstring: 'revenue').
lesson finish.
