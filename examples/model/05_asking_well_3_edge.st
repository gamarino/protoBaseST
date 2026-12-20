"EXPECT: m05_3 ok (14 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: '../tutorial/_lesson'.

"Model chapter M5, Asking well: the third example, at an edge.
 Chapter: docs/tutorial/model/05-asking-well.md

 What it shows: a question is checked against the model before it is answered. A question that can never
 hold (an order state the model does not have, its states being enforced) and one that compares a date with
 a text are refused before anything is read; written as a date, the second is answered (6 orders). A stage
 the model does not list runs, answers nothing and carries a warning, because the stages are only described.
 The gadget's prices hold for periods, and a question that gives no date reads both, and says so. Ordering
 by the figure is #aggregate, a Symbol; the text 'aggregate' is a path, which is neither a group term nor the
 figure, and ordering by the figure needs groups.

 It reads the database examples/model/build_erp.py writes (see examples/model/README.md), from the
 directory named by PROTOBASEST_MODEL_ERP. It commits nothing.
 Run it: PROTOBASEST_MODEL_ERP=<space directory> STPATH=<repository>/src protost 05_asking_well_3_edge.st"

| lesson db view ann orders later closed gadget prices perOwner |
lesson := Lesson named: 'm05_3'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.

"Two questions that cannot mean what they seem: refused before anything is read."
orders := view extentOf: 'erp.SalesOrder'.
lesson check: 'an order state that cannot exist is refused' signals: PBValidationError containing: 'can never hold' during: [((orders where: ((PBAttr named: 'state') eq: 'Z')) aggregate: PBAggregate count) answer].
lesson check: 'a date compared with a text is refused' signals: PBValidationError containing: 'values of different kinds are never equal or ordered' during: [((orders where: ((PBAttr named: 'date') gt: '2026-02-01')) aggregate: PBAggregate count) answer].
later := ((orders where: ((PBAttr named: 'date') gt: (CalendarDate year: 2026 month: 2 day: 1))) aggregate: PBAggregate count) answer.
lesson check: 'written as a date, it is answered' is: (later rows first at: 'count') equals: 6.

"A stage the model does not list: the question runs, and says why it may be wrong."
closed := (((view from: ann via: 'opportunities') where: ((PBAttr named: 'stage') eq: 'closed')) project: #('title')) answer.
(closed diagnostics first at: 'repair') displayNl.
lesson check: 'nothing matches' is: closed rows size equals: 0.
lesson check: 'the answer says the value is not one of the stages' is: (closed diagnostics first at: 'code') equals: 'undeclared_value'.
lesson check: 'a warning: the stages are described, not enforced' is: (closed diagnostics first at: 'severity') equals: 'warning'.
lesson check: 'as the model says of the stages' is: (((view describe: 'erp.Opportunity') attributeNamed: 'stage') at: 'values_enforced') equals: false.
lesson check: 'and the opposite of the order states' is: (((view describe: 'erp.SalesOrder') attributeNamed: 'state') at: 'values_enforced') equals: true.

"The gadget's prices hold for periods: asked with no date, the question reads every period."
gadget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'gadget')) members first.
prices := ((view from: gadget via: 'agreements') project: #('price')) answer.
lesson check: 'two prices, one per period' is: (prices rows collect: [:row | (row at: 'price') printString]) asSortedCollection asArray equals: #('38.00' '39.50').
lesson check: 'the answer says it read every period' is: (prices caveats first at: 'kind') equals: 'valid_time_unrestricted'.
lesson check: 'of the price agreements' is: (prices caveats first at: 'type_name') equals: 'erp.PriceAgreement'.

"#aggregate orders by the figure; the text 'aggregate' names an attribute."
perOwner := ((view extentOf: 'erp.Opportunity') groupBy: {'owner.login'}) aggregate: PBAggregate count.
lesson check: 'ordered by the count' is: (((perOwner orderBy: #aggregate descending: true) answer rows) collect: [:row | row at: 'group']) asArray equals: #(#('ann') #('bob')).
lesson check: 'a text is a path, neither a group term nor the figure' signals: PBValidationError containing: 'group terms or ''aggregate'', not' during: [(perOwner orderBy: 'aggregate' descending: true) answer].
lesson check: 'and the figure orders groups only' signals: PBValidationError containing: '''aggregate'' needs a' during: [(((view extentOf: 'erp.Opportunity') aggregate: PBAggregate count) orderBy: #aggregate descending: true) answer].
lesson finish.
