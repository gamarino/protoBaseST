"EXPECT: m02_x ok (4 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: '../tutorial/_lesson'.

"Model chapter M2, Things and kinds: the solutions of the exercises.
 Chapter: docs/tutorial/model/02-things-and-kinds.md

 1. Deal 4's probability was never written: it reads the default its kind states.
 2. Deals 1 and 4 have the same contact: one person, in one cell, not two equal ones.
 3. A person's company is a plain value, a String, not the company entity of the same name.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 02_things_and_kinds_exercises.st"

| lesson db view ann deals deal1 deal4 probability company companyName northgate |
lesson := Lesson named: 'm02_x'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deals := ((view from: ann via: 'opportunities') orderBy: 'number') members.
deal1 := deals detect: [:each | each number = 1].
deal4 := deals detect: [:each | each number = 4].

"Exercise 1: deal 4's probability, never written, reads its kind's default."
probability := ((view describe: 'erp.Opportunity') at: 'attributes') detect: [:each | (each at: 'name') = 'probability'].
deal4 probability printNl.
lesson check: 'exercise 1' is: deal4 probability equals: (probability at: 'default').

"Exercise 2: one contact or two equal ones? Ask their cells."
deal1 contact name displayNl.
lesson check: 'exercise 2' is: deal1 contact cell equals: deal4 contact cell.

"Exercise 3: a person's company is a plain value, not the company entity of that name."
company := ((view describe: 'erp.Person') at: 'attributes') detect: [:each | (each at: 'name') = 'company'].
lesson check: 'exercise 3, a String, not a link' is: (company at: 'value_type') equals: 'str'.
companyName := deal1 contact company.
northgate := ((view extentOf: 'erp.Company') where: ((PBAttr named: 'name') eq: companyName)) members first.
lesson check: 'exercise 3, an entity carries the same words' is: northgate name equals: companyName.
lesson finish.
