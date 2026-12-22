# M5. Asking well

> **Status:** the programs of this chapter run, against a database Python wrote. Every answer the chapter
> states was computed by `proto_db`, in Python, on the database the programs read, and protoBaseST answers
> the same.

[Model track](README.md) · [Glossary](glossary.md) · previous:
[M4, What is computed](04-what-is-computed.md) · next: [M6, History](06-history.md).

Programs: [examples/model/](../../../examples/model/README.md), the four files `05_asking_well_*.st`.
New to Smalltalk? Read [Reading the Smalltalk of the model track](reading-smalltalk.md) first.

M1 asked one question, Ann's won deals, and M4 asked the database for sums. This chapter is about the
questions themselves: how to say which things, which of them, in what order and grouped how; how a
question that cannot mean what it seems is caught before it is answered; and how an answer says what it
could not check. It also tells apart two ways a fact can be absent, which a careful question needs.

## The problem

Every month a Smalltalk program prints how many deals were closed. It selects the deals whose stage is
`'closed'`, and prints 0. The stages a deal moves through are `lead`, `qualified`, `proposal`, `won` and
`lost`: the model lists them, and describes them without enforcing them, so a deal stored with another stage
would not be refused (example 3 asks the model so). `closed` was the name in an older system, and the person who wrote the program remembered it. The
report has said 0 for a year, and 0 is a plausible figure for a slow month, so nobody asked.

A second program lists the orders placed after the first of February by comparing each order's date with
the text `'2026-02-01'`. A date is never equal to a text, nor before or after one, so the comparison is
false for every order, and the list is empty. A third asks what a gadget costs, finds two prices, 38.00 and
39.50, and prints their average, 38.75: a price that never held, because the first held until July and the
second holds from July.

None of these programs failed. Each asked a question the database could answer, and got an answer that
looked like one. Each mistake was a fact about the model that the program's author carried in memory: the
names of the stages, the sort of value a date is, that a price holds for a period. Memory is a copy, and
this one had drifted.

**The idea, in plain words.** A question is written in the terms of the model, and the database checks it
against the model before it reads anything. A question that can never hold, such as an order state that
does not exist, or a date compared with a text, is refused, with the reason and the way to write it. A
question that may be wrong, such as a stage the model does not list, is answered, and the answer carries a
warning that names the stages it does list. And when the database answers something it could not fully
check, or that mixes things a reader may not expect, the answer says so in a note that travels with it.

**Its name.** A question is a [query](glossary.md), as in M1. The note an answer carries about how far it
can be trusted is a [**caveat**](glossary.md): "this sum read every period of a price", "a date nobody knows
was left out". Two facts a careful question must tell apart are named too: a fact that exists but that nobody
knows yet is [**unknown**](glossary.md) (the customer has not said when the deal will close); an entity that
has no fact for an attribute, on purpose, has [**no value**](glossary.md) (a lost deal will never close).
Neither is the same as a fact that was never written down. Which of the three a fact is, the program that
writes it decides, when it writes: `build_erp.py` stored no value for the lost deal 3, which will never close,
and nothing at all for the won deal 2, whose close date nobody entered.

The database also reports on the question itself. Each such report is a finding: it has a code, a severity,
a warning or an error, and a `repair` that says what to do; the findings an answer carries are its
[**diagnostics**](glossary.md). Diagnostics are about the question as asked; caveats are about the answer,
about what it read or left out. A careful program reads both before it trusts a figure.

**For a Smalltalker.** A query reads like `select:` and `detect:` over a collection, with two
differences. The database answers it, not your image, so every program gets the same answer from the same
data. And the question is data the database can inspect before running it: it knows the names, the sort
of value each fact holds and the values the model lists, which a block passed to `select:` hides. And `nil`
collapses three absences into one: unknown, no value, and never recorded; the database keeps them apart.

## Examples

The programs read the ERP database of the earlier chapters, written by
[`examples/model/build_erp.py`](../../../examples/model/README.md) with `proto_db` 2.0.0rc6, from the
directory in `PROTOBASEST_MODEL_ERP`, and they read only. Each starts as M1 did: `view` is the view of the
database as it stands now, the object through which a program asks about its model and its data (M0), and
`ann` is the user Ann, found by her login. A query is built from parts, and
each part answers a new query, so parts are chained with parentheses (`(q where: ...) orderBy: ...`), never
with a cascade (Smalltalk's `;`, which sends several messages to the first receiver instead of to each answer).

### 1. Simple: which deals, which of them, in what order

<!-- example: examples/model/05_asking_well_1_simple.st -->
```smalltalk
"Ann's open deals, the largest first, and two facts of each."
open := (view from: ann via: 'opportunities') where: ((PBAttr named: 'stage') isIn: #('lead' 'qualified' 'proposal')).
rows := ((open orderBy: 'amount' descending: true) project: #('title' 'amount')) asArray.
rows do: [:row | ((row at: 'title') , ': ' , (row at: 'amount') printString) displayNl].
lesson check: 'two open deals, the largest first' is: (rows collect: [:row | row at: 'title']) asArray equals: #('Northgate supply' 'Northgate spares').
lesson check: 'their amounts' is: (rows collect: [:row | (row at: 'amount') printString]) asArray equals: #('12000' '5000').
```

The question has four parts. `view from: ann via: 'opportunities'` says which deals: Ann's, from her end of
the relation (M3). `where:` keeps those whose stage is one of three, `isIn:` being "is one of": the open
stages. `orderBy: 'amount' descending: true` puts the largest first, and `project:` names the facts each row
holds. `asArray` answers the rows, each a Dictionary from a fact's name to its value: Northgate supply at
12000, then Northgate spares at 5000. The stages are words the model lists, and the program spells them
exactly as the description of `stage` lists them (example 3 shows what happens when a question does not).

<!-- example: examples/model/05_asking_well_1_simple.st -->
```smalltalk
"How many: a count is one figure, asked of the database."
lesson check: 'Ann has four deals' is: (((view from: ann via: 'opportunities') aggregate: PBAggregate count) answer rows first at: 'count') equals: 4.
lesson check: 'two of them are open' is: ((open aggregate: PBAggregate count) answer rows first at: 'count') equals: 2.
```

A count is a figure, asked as M4 asked for a sum: `aggregate: PBAggregate count` turns the question into one
for a single figure, and the answer's one row holds it under `'count'`. The second count reuses `open`: a
query is a value, and adding a part to it answers a new query, leaving `open` as it was.

<!-- example: examples/model/05_asking_well_1_simple.st -->
```smalltalk
"The two largest deals of all, by number: an order, then a limit."
largest := ((((view extentOf: 'erp.Opportunity') orderBy: 'amount' descending: true) take: 2) project: #('number')) asArray.
lesson check: 'deals 1 and 3 are the largest' is: (largest collect: [:row | row at: 'number']) asArray equals: #(1 3).
```

`extentOf:` starts from every deal, Bob's too. `take: 2` keeps the first two rows after the order: deal 1, at
12000, and the lost deal 3, at 8000. A limit shortens what the answer returns, never what it read: the
database ordered all five deals to find the two.

### 2. Realistic: figures per group

<!-- example: examples/model/05_asking_well_2_realistic.st -->
```smalltalk
"The orders' totals per business unit, the largest first."
byUnit := (((view extentOf: 'erp.SalesOrder') groupBy: {'business_unit.name'}) aggregate: (PBAggregate sum: 'total')) orderBy: #aggregate descending: true.
answer := byUnit answer.
answer rows do: [:row | ((row at: 'group') first , ': ' , (row at: 'sum') printString) displayNl].
lesson check: 'one row per unit, the largest first' is: (answer rows collect: [:row | row at: 'group']) asArray equals: #(#('Wholesale') #('Retail')).
lesson check: 'and their sums' is: (answer rows collect: [:row | (row at: 'sum') printString]) asArray equals: #('13560.00' '1391.50').
lesson check: 'the answer says the currency was not checked' is: (answer diagnostics collect: [:each | each at: 'code']) asArray equals: #('mixed_units').
```

`groupBy:` takes the terms that make a group, here one, `'business_unit.name'`: the name of each order's
business unit, a path read as M3 read `deal owner login`. The answer has one row per group, and each row holds
the group's values under `'group'`, an Array (one value per term), and its figure under the operation's
name. `orderBy: #aggregate descending: true` orders the groups by their figure: Wholesale's orders add up to
13560.00, Retail's to 1391.50.

The answer says one more thing. `answer diagnostics` holds the findings the database made about the
question, and here there is one, `mixed_units`: an order's total is in the currency of its order, and the
model does not say which currency that is, so the database cannot check that the sum adds one currency. It
answers, and says that the unit was not checked; the unit of an amount is its currency, nothing to do with a
business unit. The figures may well share one currency; nothing stored says so, and
the finding is honest about it. Where the model does record each value's currency, and a group really adds two
of them, the same code `mixed_units` is an error, not a warning: the figure would mean nothing. Diagnostics are
findings about the question as asked; caveats, which the next examples meet, are notes about the answer, about
what it read or left out (see "Its name" above).

<!-- example: examples/model/05_asking_well_2_realistic.st -->
```smalltalk
"Every deal by its close date: a date, none recorded, no value, unknown."
groups := (((view extentOf: 'erp.Opportunity') groupBy: {'expected_close'}) aggregate: PBAggregate count) answer rows.
groups do: [:row | ((row at: 'group') first printString , ': ' , (row at: 'count') printString) displayNl].
countOf := [:value | (groups detect: [:row | (row at: 'group') first = value]) at: 'count'].
lesson check: 'four groups' is: groups size equals: 4.
lesson check: 'one deal closes on a known date' is: (countOf value: '2027-03-31') equals: 1.
lesson check: 'two have none recorded: their group is nil' is: (countOf value: nil) equals: 2.
lesson check: 'one has no value' is: (countOf value: PBNoValue default) equals: 1.
lesson check: 'one is unknown' is: (countOf value: PBUnknown default) equals: 1.
```

The five deals, grouped by when they are expected to close, make four groups, and three of them are three
different absences. Deal 1 closes on 2027-03-31. Deal 4's customer has not said when: the date is
unknown, `PBUnknown default`. The lost deal 3 will never close: it has no value, `PBNoValue default`. Ann's
won deal 2 and Bob's deal 5 hold nothing for the attribute; nobody wrote a date, so their group's value is
`nil`. A program that read all three absences as `nil` would count four deals without a date and could not
say which ones a person should chase: only deal 4. (`countOf` is a block that finds the row of one group
value and answers its count; `countOf value: nil` calls it with `nil`, as Python's `count_of(None)` would.
The order of the groups is not part of the answer. `PBUnknown default` and `PBNoValue default` are the one
unknown marker and the one no-value marker, as `nil` is the one empty value: `default` names that single
object, and is not a default value of anything.)

<!-- example: examples/model/05_asking_well_2_realistic.st -->
```smalltalk
"The earliest close date per owner: a group whose deals give nothing has no figure."
earliest := (((view extentOf: 'erp.Opportunity') groupBy: {'owner.login'}) aggregate: (PBAggregate min: 'expected_close')) answer.
rowOf := [:login | earliest rows detect: [:row | (row at: 'group') = {login}]].
lesson check: 'Ann''s earliest known close date' is: ((rowOf value: 'ann') at: 'min') equals: '2027-03-31'.
lesson check: 'Bob''s row holds its group and no figure' is: ((rowOf value: 'bob') includesKey: 'min') equals: false.
lesson check: 'the unknown date was left out, and the answer says so' is: (earliest caveats first at: 'kind') equals: 'skipped_unknown'.
```

The earliest date per owner is a `min`. Ann's is 2027-03-31. Bob's one deal holds no date, so his group has
nothing to take a minimum of, and his row holds only `'group'`: no `'min'` key at all, rather than a `nil`
that could pass for a date. Ann's deal 4 has a date nobody knows; the minimum could be earlier than
2027-03-31, or not, so the database leaves it out and says so: the answer's `caveats` holds
`skipped_unknown`, with how many values it skipped (`kind` is the caveat's key for which sort of note it is,
the answer's word, as an attribute's `kind` was the description's in M4: not a kind of thing). That note is a caveat: the figure is right about what is
known, and the note says what it does not cover.

### 3. At an edge: questions that cannot mean what they seem

<!-- example: examples/model/05_asking_well_3_edge.st -->
```smalltalk
"Two questions that cannot mean what they seem: refused before anything is read."
orders := view extentOf: 'erp.SalesOrder'.
lesson check: 'an order state that cannot exist is refused' signals: PBValidationError containing: 'can never hold' during: [((orders where: ((PBAttr named: 'state') eq: 'Z')) aggregate: PBAggregate count) answer].
lesson check: 'a date compared with a text is refused' signals: PBValidationError containing: 'values of different kinds are never equal or ordered' during: [((orders where: ((PBAttr named: 'date') gt: '2026-02-01')) aggregate: PBAggregate count) answer].
later := ((orders where: ((PBAttr named: 'date') gt: (CalendarDate year: 2026 month: 2 day: 1))) aggregate: PBAggregate count) answer.
lesson check: 'written as a date, it is answered' is: (later rows first at: 'count') equals: 6.
```

An order's state is one of four codes: `A`, active, `H`, on hold for credit, `X`, cancelled, and `C`,
closed (M1 read these meanings from the model). The model enforces them: no order can be stored with another. So `state eq: 'Z'` can never hold, whatever is stored,
and the database refuses the question before it reads a single order, with `PBValidationError`; the message
lists the four codes. The second question compares a date with a text, which is false for every order; it
is refused too, and the message says to write the constant as a date (its "kinds" are sorts of value, a
date and a text, not kinds of thing). Written as one, with `CalendarDate`,
the question is answered: six orders were placed after the first of February. Both refusals come from the
model, not from the data: the database knows what sort of value each fact holds and which values a fact
may take.

<!-- example: examples/model/05_asking_well_3_edge.st -->
```smalltalk
"A stage the model does not list: the question runs, and says why it may be wrong."
closed := (((view from: ann via: 'opportunities') where: ((PBAttr named: 'stage') eq: 'closed')) project: #('title')) answer.
(closed diagnostics first at: 'repair') displayNl.
lesson check: 'nothing matches' is: closed rows size equals: 0.
lesson check: 'the answer says the value is not one of the stages' is: (closed diagnostics first at: 'code') equals: 'undeclared_value'.
lesson check: 'a warning: the stages are described, not enforced' is: (closed diagnostics first at: 'severity') equals: 'warning'.
lesson check: 'as the model says of the stages' is: (((view describe: 'erp.Opportunity') attributeNamed: 'stage') at: 'values_enforced') equals: false.
lesson check: 'and the opposite of the order states' is: (((view describe: 'erp.SalesOrder') attributeNamed: 'state') at: 'values_enforced') equals: true.
```

<!-- glossary-ok: proposal -->
This is the monthly report of the problem. A deal's stages are listed in the model, but described, not
enforced: the model says which stages a deal moves through without refusing another one at a write. So a
stored deal could, in principle, say `closed`, and the database does not refuse the question; it answers
it, with no rows, and with the finding `undeclared_value`, a warning. Its `repair` says what to do:
"erp.Opportunity.stage takes only 'lead', 'qualified', 'proposal', 'won', 'lost'; 'closed' is not one of
them, but the values are described, not enforced, so a stored value may still be 'closed': the query runs;
check the spelling, or compare with one of them". A program that prints a figure checks the diagnostics
first; the report would have said why its 0 was suspect on the first day. The last two checks ask the model
what the finding relies on: `values_enforced` is false for a deal's stages and true for an order's states,
which is why the first question of this example was refused and this one runs.

<!-- example: examples/model/05_asking_well_3_edge.st -->
```smalltalk
"The gadget's prices hold for periods: asked with no date, the question reads every period."
gadget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'gadget')) members first.
prices := ((view from: gadget via: 'agreements') project: #('price')) answer.
lesson check: 'two prices, one per period' is: (prices rows collect: [:row | (row at: 'price') printString]) asSortedCollection asArray equals: #('38.00' '39.50').
lesson check: 'the answer says it read every period' is: (prices caveats first at: 'kind') equals: 'valid_time_unrestricted'.
lesson check: 'of the price agreements' is: (prices caveats first at: 'type_name') equals: 'erp.PriceAgreement'.
```

The gadget has two price agreements (M3 met the widget's): 38.00 from 2026-01-01, and 39.50 from
2026-07-01, which replaced it. Each holds for a period, and the model says so of every price agreement. A
question that names no date reads both, which is right for a list of every price the gadget had, and wrong
for "what does it cost": a sum or an average over the two would mix two moments, as the third program of the
problem did. So the answer carries the caveat `valid_time_unrestricted`, naming the kind it read without a
date, `erp.PriceAgreement`. Chapter M6 asks the same question at a date.

<!-- example: examples/model/05_asking_well_3_edge.st -->
```smalltalk
"#aggregate orders by the figure; the text 'aggregate' names an attribute."
perOwner := ((view extentOf: 'erp.Opportunity') groupBy: {'owner.login'}) aggregate: PBAggregate count.
lesson check: 'ordered by the count' is: (((perOwner orderBy: #aggregate descending: true) answer rows) collect: [:row | row at: 'group']) asArray equals: #(#('ann') #('bob')).
lesson check: 'a text is a path, neither a group term nor the figure' signals: PBValidationError containing: 'group terms or ''aggregate'', not' during: [(perOwner orderBy: 'aggregate' descending: true) answer].
lesson check: 'and the figure orders groups only' signals: PBValidationError containing: '''aggregate'' needs a' during: [(((view extentOf: 'erp.Opportunity') aggregate: PBAggregate count) orderBy: #aggregate descending: true) answer].
```

The last edge is in the question's own spelling. `orderBy:` takes the name of a fact as a text, as in
example 1; to order groups by their figure it takes the Symbol `#aggregate`, a name written with `#` (the
[Smalltalk page](reading-smalltalk.md) shows it). protoBaseST tells the two apart by their class, not by
`=`: in protoST `#aggregate = 'aggregate'` is true, so a Smalltalker should not rely on equality here.
The text `'aggregate'` is a path, the name of a fact, and groups are ordered by one of their group
terms or by their figure, never by another fact, so the question is refused, and the message says which terms
it takes. And ordering by the figure needs groups: without `groupBy:` the answer is one row, with nothing to
order, and the database refuses the question rather than ignore the part.

## Ask the model

The question to ask before writing a query: **"Which values can this fact take, what sort of value is it,
and does it hold for a period?"**

The model answers each part. `(view describe: 'erp.Opportunity') attributeNamed: 'stage'` lists the five
stages under `values`, and its `values_enforced` is false: described, not enforced. `(view describe:
'erp.SalesOrder') attributeNamed: 'state'` lists the four codes, and its `values_enforced` is true. `describe:` gives the sort of value of each fact (`value_type`: a date, a decimal, a
text), and the description of `erp.PriceAgreement` says that it holds for a period, `validity`, and which of
its facts start and end it. A person writing a report, and an assistant building a query for someone, ask
these before they ask the database for figures; and when they forget, the database checks the query against
the same answers.

## The copy that drifts

The copy here is the model kept in the head of whoever writes the question: the stages as they were in an
older system, a date written as text because it prints that way, a price list remembered as one price per
product. Each was right once, or looked right; each turns a question into one that answers something else.
The database cannot stop a person from remembering wrongly, but it can refuse to answer a question that
cannot hold, warn on one that probably does not mean what it says, and attach to an answer the caveat that
says what it mixed or left out. The habit of the track is to take the values from the model, and to read
an answer's diagnostics and caveats before its figure.

## Where Python sees the same thing

A Python program asks the same questions as a tree of lists and dictionaries; the reference of `proto_db`'s
query language groups and orders this way (`docs/tutorial/semantic-model/02a-query-reference.md` at the tag
`v2.0.0rc6`):

<!-- python: docs/tutorial/semantic-model/02a-query-reference.md -->
```python
print(s.query({"from": DEALS, "aggregate": ["sum", ["attr", "amount"]], "group_by": [["attr", "owner", "login"]],
               "order_by": [["aggregate", "desc"]]})["rows"])
```

`group_by` is a list of terms, as `groupBy:` takes, and `["aggregate", "desc"]` orders by the figure, which is
what `orderBy: #aggregate descending: true` writes. The Smalltalk query is turned into exactly this tree before
the database answers it, so a Python program and a Smalltalk one asking the same question get the same
rows, diagnostics and caveats.

`proto_db`'s own chapter on time reads a price with no date the way example 3 did
(`docs/tutorial/semantic-model/13a-identity-and-valid-time.md` at the tag):

<!-- python: docs/tutorial/semantic-model/13a-identity-and-valid-time.md -->
```python
everything = price_at(None)
print("no date:", sorted(row["price"] for row in everything["rows"]),
      [c["kind"] for c in everything["caveats"]])
```

and prints its own two prices, 24.67 and 26.00, with the caveat `valid_time_unrestricted`.
In Python, a refusal before reading is a `ProtoValidationError` with the same message.

## Exercises

The solutions are in
[`examples/model/05_asking_well_exercises.st`](../../../examples/model/05_asking_well_exercises.st), which
checks them. The program defines `numbersWhere`, a block that asks Ann's deals for a condition and answers
the numbers of those that meet it.

1. Which of Ann's deals has a close date nobody knows yet, which has no close date by its nature, and which
   has none recorded? Use `isUnknown`, `hasNoValue` and `isMissing` on `PBAttr named: 'expected_close'`.
2. How many deals, of every owner, are closed (won or lost)?
3. Ask for Ann's deals whose stage is `'Won'`, with a capital letter. What does the answer say?

**Solutions.**

<!-- example: examples/model/05_asking_well_exercises.st -->
```smalltalk
"Exercise 1: Ann's deals whose close date is unknown, has no value, or was never recorded."
close := PBAttr named: 'expected_close'.
lesson check: 'exercise 1, unknown' is: (numbersWhere value: close isUnknown) equals: #(4).
lesson check: 'exercise 1, no value' is: (numbersWhere value: close hasNoValue) equals: #(3).
lesson check: 'exercise 1, never recorded' is: (numbersWhere value: close isMissing) equals: #(2).
```

1. Deal 4 is unknown, deal 3 has no value, and nothing was recorded for deal 2. `isMissing` is true of a fact
   that holds nothing at all; it is false of an unknown one and of one with no value, which hold a marker
   each. The three conditions never overlap, and each names one of example 2's groups.

<!-- example: examples/model/05_asking_well_exercises.st -->
```smalltalk
"Exercise 2: how many deals are closed (won or lost)."
closedCount := (((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'stage') isIn: #('won' 'lost'))) aggregate: PBAggregate count) answer rows first at: 'count'.
lesson check: 'exercise 2' is: closedCount equals: 2.
```

2. Two: Ann's won deal 2 and her lost deal 3; Bob's one deal is still `qualified`. "Closed" is not a stage;
   it is the question's word for two of them, and `isIn:` says which.

<!-- example: examples/model/05_asking_well_exercises.st -->
```smalltalk
"Exercise 3: a capital letter in a value."
won := (((view from: ann via: 'opportunities') where: ((PBAttr named: 'stage') eq: 'Won')) project: #('title')) answer.
lesson check: 'exercise 3, nothing matches' is: won rows size equals: 0.
lesson check: 'exercise 3, and the repair lists the stages' isTrue: ((won diagnostics first at: 'repair') includesSubstring: '''lead'', ''qualified'', ''proposal'', ''won'', ''lost''').
```

3. No rows, and the `undeclared_value` warning: `'Won'` is not one of the stages, which are compared
   exactly, capital letters included. The repair lists them, so the right spelling is one read away.

## What this does not do

Each limit is listed, with why and what closes it, in [`not-done.md`](../../not-done.md#limits-of-the-model-track).

- **Running the programs needs Python.** The database is written by `proto_db` 2.0.0rc6, in Python;
  `examples/model/run_with_erp_database.sh` builds it and runs the programs, as for chapter M0; the track's
  [Running the programs](README.md#running-the-programs) says what to install
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **One figure per question.** A question asks for one aggregate; two figures, such as a sum and a count, are
  two questions, and a ratio of two figures is two questions and one division. This is `proto_db`'s design
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **The checks cover what the model states.** The database refuses a question that can never hold and warns
  on a value the model does not list; it cannot tell that a question which is well formed asks the wrong
  thing, such as the open stages when the closed ones were meant. This is `proto_db`'s design
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **A currency the model does not record is not checked.** The totals carry the `mixed_units` finding,
  because the model states no currency for an order; recording one is a change to the model, written from
  Python today ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **Reading at a date comes in M6.** Example 3 shows the caveat a question gets without a date; how to give
  one is the next chapter's ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).

*For maintainers:* "reading the model" is phase 3 (protoBaseST 0.5.0) of the rc6 parity programme. The query spelling is S3-Q of
`docs/superpowers/plans/2026-12-20-phase3-semantic-read.md` as decision P3-6 amended it (one `PBAggregate` per
query, `groupBy:` terms, `orderBy: #aggregate`, told apart from a path String by `isSymbol`, since protoST's
`#aggregate = 'aggregate'` is true), and the answer S3-R. Refusals before reading and `undeclared_value`
are `proto_db`'s refuse_before_reading and query_caveats (Task 15), `valid_time_unrestricted` Task 14a's,
grouping, its rows and `skipped_unknown` Task 14b's; a grouped row whose members contribute nothing has no operation key,
and a missing group value is nil (rc6's `None`). The gadget's two agreements in `build_erp.py` are decision P3-8.
