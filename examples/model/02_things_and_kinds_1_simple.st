"EXPECT: m02_1 ok (7 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: '../tutorial/_lesson'.

"Model chapter M2, Things and kinds: the first example, simple.
 Chapter: docs/tutorial/model/02-things-and-kinds.md

 What it shows: one of Ann's deals, read through the names the database gives its facts. Its title and
 stage are plain values; its owner is an entity, Ann herself, not a copy of her. The deal is kept in a cell
 named for its kind, and the kind is described by the database: a meaning in words and the attributes
 every deal carries.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 02_things_and_kinds_1_simple.st"

| lesson db view ann deal kind |
lesson := Lesson named: 'm02_1'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"Ann, found by her login, and her deal number 1."
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deal := ((view from: ann via: 'opportunities') orderBy: 'number') members first.

"Its facts, read through the names the database gives them."
deal title displayNl.
deal stage displayNl.
deal owner login displayNl.
lesson check: 'its title is a plain value' is: deal title equals: 'Northgate supply'.
lesson check: 'its stage is a plain value' is: deal stage equals: 'proposal'.
lesson check: 'its owner''s login is a plain value' is: deal owner login equals: 'ann'.

"The owner is not a copy of Ann: it is Ann."
lesson check: 'the owner is the same entity as Ann' is: deal owner equals: ann.

"Where the deal is kept: a cell named for its kind."
deal cell displayNl.
lesson check: 'its cell is named for its kind' isTrue: (deal cell beginsWith: 'erp.Opportunity#').

"Its kind, as the database describes it."
kind := view describe: 'erp.Opportunity'.
(kind at: 'meaning') displayNl.
lesson check: 'the kind has a meaning in words' is: (kind at: 'meaning') equals: 'A possible sale to a customer, owned by a user, moving through stages'.
lesson check: 'the kind lists what was read' isTrue: (#('title' 'stage' 'owner') allSatisfy: [:name | (kind at: 'attributes') anySatisfy: [:each | (each at: 'name') = name]]).
lesson finish.
