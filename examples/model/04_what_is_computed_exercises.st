"EXPECT: m04_x ok (4 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M4, What is computed: the solutions of the exercises.
 Chapter: docs/tutorial/model/04-what-is-computed.md

 1. The expected value of all of Ann's deals, added up by the database: 9500.0, the lost deal included.
 2. The amount of Bob's won deals: he has none, and the sum is the decimal 0, the kind of what is summed.
 3. The average chance of winning of Ann's deals: 0.4, deal 4 counted with the default it does not store.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 04_what_is_computed_exercises.st"

| lesson db view userAt dealsOf rowOf expected bobWon won average |
lesson := Lesson named: 'm04_x'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
userAt := [:login | ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: login)) members first].
dealsOf := [:login | view from: (userAt value: login) via: 'opportunities'].
rowOf := [:question :aggregate | (question aggregate: aggregate) answer rows first].

"Exercise 1: the expected value of Ann's deals, added up by the database."
expected := (rowOf value: (dealsOf value: 'ann') value: (PBAggregate sum: 'expected')) at: 'sum'.
expected displayNl.
lesson check: 'exercise 1' is: expected printString equals: '9500.0'.

"Exercise 2: the amount of Bob's won deals, of which there are none."
bobWon := (dealsOf value: 'bob') where: ((PBAttr named: 'stage') eq: 'won').
won := (rowOf value: bobWon value: (PBAggregate sum: 'amount')) at: 'sum'.
lesson check: 'exercise 2, nothing adds up to 0' is: won printString equals: '0'.
lesson check: 'exercise 2, a decimal 0, like the amounts' isTrue: (won isKindOf: Decimal).

"Exercise 3: the average chance of winning of Ann's deals."
average := (rowOf value: (dealsOf value: 'ann') value: (PBAggregate avg: 'probability')) at: 'avg'.
lesson check: 'exercise 3' is: average printString equals: '0.4'.
lesson finish.
