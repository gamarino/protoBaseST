"EXPECT: m02_3 ok (9 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: '../tutorial/_lesson'.

"Model chapter M2, Things and kinds: the third example, at an edge.
 Chapter: docs/tutorial/model/02-things-and-kinds.md

 What it shows: an entity type is not a Smalltalk class. This image has no class Opportunity, yet the deal
 reads, because its kind is kept in the database. The image does hold the code of the module erp_model, imported
 above, under a name of its own (ErpModelOpportunity): code that declares the kind, not the kind. A class of that name, added to the image with a meaning
 and a default stage of its own, changes nothing the database says: the stored meaning, the deal's stage,
 the kind's default, and an attribute that a module added and no class declared.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 02_things_and_kinds_3_edge.st"

| lesson db view ann deal fresh kind stage close |
lesson := Lesson named: 'm02_3'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"No class named Opportunity in this image, and yet the deal reads."
lesson check: 'the image has no class Opportunity' is: (Smalltalk includesKey: #Opportunity) equals: false.
lesson check: 'the module''s code is here, under its own name' is: (Smalltalk includesKey: #ErpModelOpportunity) equals: true.
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deal := ((view from: ann via: 'opportunities') orderBy: 'number') members first.
lesson check: 'the deal reads without a class' is: deal stage equals: 'proposal'.

"Now add a class of that name, with a meaning and a default stage of its own."
Object subclass: #Opportunity instanceVariableNames: 'number title stage amount'.
Opportunity class >> meaning
  ^ 'A deal our sales team is chasing'.
Opportunity >> stage
  ^ stage ifNil: ['qualified'].
Opportunity meaning displayNl.
lesson check: 'the image has one now' is: (Smalltalk includesKey: #Opportunity) equals: true.

"Ask again: nothing the database says has changed."
fresh := (db snapshotAt: db history first) model.
kind := fresh describe: 'erp.Opportunity'.
(kind at: 'meaning') displayNl.
lesson check: 'the stored meaning is not the class''s' is: (kind at: 'meaning') equals: 'A possible sale to a customer, owned by a user, moving through stages'.
lesson check: 'the deal is no instance of the class' is: (deal isKindOf: Opportunity) equals: false.
lesson check: 'its stage is still the stored one' is: (fresh entityAt: deal cell) stage equals: 'proposal'.
stage := (kind at: 'attributes') detect: [:each | (each at: 'name') = 'stage'].
lesson check: 'the kind''s default stage is lead' is: (stage at: 'default') equals: 'lead'.

"The kind carries an attribute no class declared: the module erp_unknown added it, in the database."
close := (kind at: 'attributes') detect: [:each | (each at: 'name') = 'expected_close'].
lesson check: 'expected_close comes from erp_unknown' is: (close at: 'provenance') equals: #('erp_unknown').
lesson finish.
