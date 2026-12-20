"EXPECT: m04_1 ok (6 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M4, What is computed: the first example, simple.
 Chapter: docs/tutorial/model/04-what-is-computed.md

 What it shows: a deal's expected value, worked out from two other facts each time it is read. Deal 1 is
 12000 at a chance of 0.5, and reads 6000.0; nothing of it is kept on the deal. The database describes it
 with its meaning and its rule, amount times probability, as data. Deal 4 stores no probability, and its
 expected value works with the default the model states.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 04_what_is_computed_1_simple.st"

| lesson db view deal deal4 expected |
lesson := Lesson named: 'm04_1'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"Deal 1's expected value, read like any other fact."
deal := ((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1)) members first.
deal expected displayNl.
lesson check: 'deal 1 is expected to bring 6000.0' is: deal expected printString equals: '6000.0'.
lesson check: 'nothing of it is kept on the deal' is: (deal record hasDefinedAttr: 'expected') equals: false.

"What the database says about it: a meaning, and a rule kept as data."
expected := (view describe: 'erp.Opportunity') attributeNamed: 'expected'.
expected meaning displayNl.
lesson check: 'it is worked out when read' is: expected kind equals: 'computed'.
lesson check: 'its rule: amount times probability' is: expected ast equals: #('*' #('attr' 'amount') #('attr' 'probability')).

"Deal 4 stores no probability: the rule works with the model's default."
deal4 := ((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 4)) members first.
lesson check: 'deal 4 stores no probability' is: (deal4 record hasDefinedAttr: 'probability') equals: false.
lesson check: 'and is expected to bring 5000 times 0.1' is: deal4 expected printString equals: '500.0'.
lesson finish.
