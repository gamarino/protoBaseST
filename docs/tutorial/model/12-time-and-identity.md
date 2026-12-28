# M12. Time and identity

> **Status:** draft. Example 3, a kind declared as data, runs since phase 5, Task 14. Examples 1 and 2 and the
> exercises write prices whose enumerations and roles protoBaseST does not check yet, so they skip, and no
> figure of theirs has been run.

<!-- pending: phase 5, Task 16 (examples 1 and 2 and the exercises); example 3 runs -->

[Model track](README.md) · [Glossary](glossary.md) · [Reading the Smalltalk](reading-smalltalk.md) · previous:
chapter M11 · next: chapter M13.

Programs: [examples/model/](../../../examples/model/README.md), the four files
`12_time_and_identity_*.st`.

M6 read prices that held for periods, and the chain that joins them. This chapter writes them, and then
declares a kind of thing the business never had.

## The problem

A clerk typed a price wrong and fixes it. A month later the price really changes. A program that keeps one
price per product treats both as the same overwrite: it loses the March price, and nobody can say whether
the old figure was a mistake or was right then.

A sales team starts visiting customers. No module declares a visit, so visits go into a spreadsheet, where
no rule and no question reaches them.

**The idea, in plain words.** A mistake is corrected in place; a change in the world ends one fact and
starts its successor, each with its dates. And a new kind of thing can be declared as stored facts, without
a code release.

**Its name.** The period during which a fact holds in the business is [valid time](glossary.md) (M6). The
chain of facts that replaced one another in it is a [lineage](glossary.md) (M6). A kind of entity kept as
stored facts, so that a program or an assistant can read and ask about it, is a [**type as
data**](glossary.md); one that was proposed and accepted rather than declared by a module is a [**data
type**](glossary.md).

**For a Smalltalker.** In an image a new kind of thing is a new class, and changing a value changes the
object. Here the kind is not a class, and the old value stays readable with its dates.

## Examples

<!-- example: examples/model/12_time_and_identity_1_simple.st -->
```smalltalk
"A currency, a price list and a widget, with the module that declares price agreements."
db run: [:tr | tr installModule: 'erp_pricing'].
erp := db run: [:tr | | s usd |
    s := tr semanticSession.
    usd := s create: 'erp.Currency' with: { 'code' -> 'USD'. 'name' -> 'US dollar' }.
    { s create: 'erp.PriceList' with: { 'name' -> '2026 USD'. 'currency' -> usd }.
      s create: 'erp.Product' with: { 'name' -> 'Widget' } }].
```

### 1. Simple: a price that changes

<!-- example: examples/model/12_time_and_identity_1_simple.st -->
```smalltalk
"From January the widget costs 24.67."
agreement := db run: [:tr | tr semanticSession relate: 'erp.PriceAgreement' with: { 'price_list' -> (erp at: 1). 'product' -> (erp at: 2). 'price' -> (Decimal fromString: '24.67'). 'valid_from' -> (CalendarDate year: 2026 month: 1 day: 1) }].
```

<!-- example: examples/model/12_time_and_identity_1_simple.st -->
```smalltalk
"From June it costs 26.00. The old price was right until June, so this is not a correction."
db run: [:tr | tr semanticSession supersede: agreement at: (CalendarDate year: 2026 month: 6 day: 1) with: { 'price' -> (Decimal fromString: '26.00') }].
view := db newTransaction model.
priceAt := [:date | ((((view from: (erp at: 2) via: 'agreements') validAt: date) project: #('price')) asArray collect: [:row | (row at: 'price') printString]) asArray].
lesson check: 'in March' is: (priceAt value: (CalendarDate year: 2026 month: 3 day: 15)) equals: #('24.67').
lesson check: 'in July' is: (priceAt value: (CalendarDate year: 2026 month: 7 day: 1)) equals: #('26.00').
```

<!-- example: examples/model/12_time_and_identity_1_simple.st -->
```smalltalk
"The two agreements are one lineage: the second succeeds the first."
lineage := view lineageOf: (view entityAt: agreement cell).
lesson check: 'two members' is: lineage size equals: 2.
lesson check: 'the first ends where the second starts' is: lineage first end equals: lineage last start.
```

`supersede:at:with:` ends the agreement's period at the date and relates its successor from that date.
The same question, asked at two dates, gives two prices.

### 2. Realistic: correction, succession, and what a quote remembers

<!-- example: examples/model/12_time_and_identity_2_realistic.st -->
```smalltalk
"The price was typed wrong: it was always 24.76. That is a correction, made in place."
ref := db newTransaction model versionRef.
db run: [:tr | tr semanticSession update: agreement with: { 'price' -> (Decimal fromString: '24.76') }] attributedTo: (PBAttribution agent: 'pricing').
lesson check: 'now' is: (db newTransaction model entityAt: agreement cell) price printString equals: '24.76'.
lesson check: 'as typed, in the earlier version' is: ((db snapshotAt: ref) model entityAt: agreement cell) price printString equals: '24.67'.
```

A correction is an `update:with:`: the fact was always 24.76, and the earlier version still says what was
typed. That is the difference between the two sorts of time: what the database knew, read with a version
(M6), and when a fact held in the world, read with `validAt:`.

<!-- example: examples/model/12_time_and_identity_2_realistic.st -->
```smalltalk
"A quote of 20 widgets records the agreement it was made at, and the one in force whenever it is read."
deal := db run: [:tr | | s ann pat d |
    s := tr semanticSession.
    ann := s create: 'erp.User' with: { 'login' -> 'ann'. 'name' -> 'Ann Lee' }.
    pat := s create: 'erp.Person' with: { 'name' -> 'Pat Doe' }.
    d := s create: 'erp.Opportunity' with: { 'number' -> 1. 'title' -> 'Widgets'. 'amount' -> (Decimal fromString: '500'). 'owner' -> ann. 'contact' -> pat }.
    s relate: 'erp.PriceQuote' with: { 'opportunity' -> d. 'agreement' -> agreement. 'current' -> agreement. 'quantity' -> (Decimal fromString: '20') }.
    d].
```

<!-- example: examples/model/12_time_and_identity_2_realistic.st -->
```smalltalk
"Then June's price change: the quote keeps January's, and 'current' follows the lineage to June's."
db run: [:tr | tr semanticSession supersede: agreement at: (CalendarDate year: 2026 month: 6 day: 1) with: { 'price' -> (Decimal fromString: '26.00') }].
june := (db newTransaction model validAt: (CalendarDate year: 2026 month: 7 day: 1)).
lesson check: 'the price quoted' is: (june entityAt: deal cell) price_quotes first agreement price printString equals: '24.76'.
lesson check: 'the price in force' is: (june entityAt: deal cell) price_quotes first current price printString equals: '26.00'.
```

The quote's `agreement` is bound to the agreement it was made at: it keeps January's price. Its `current`
is bound to the lineage: read at a date, it is the agreement in force then. Which one a question wants is a
decision of the model, stated once.

### 3. At an edge: a kind nobody wrote a class for

<!-- example: examples/model/12_time_and_identity_3_edge.st -->
```smalltalk
"A site visit: a thing the business never tracked. No module declares it, and no class is written."
db run: [:tr | tr installModule: 'erp_model'].
deal := db run: [:tr | | s ann pat |
    s := tr semanticSession.
    ann := s create: 'erp.User' with: { 'login' -> 'ann'. 'name' -> 'Ann Lee' }.
    pat := s create: 'erp.Person' with: { 'name' -> 'Pat Doe' }.
    s create: 'erp.Opportunity' with: { 'number' -> 1. 'title' -> 'ERP licences'. 'amount' -> (Decimal fromString: '12000'). 'owner' -> ann. 'contact' -> pat }].
```

<!-- example: examples/model/12_time_and_identity_3_edge.st -->
```smalltalk
"Somebody proposes the kind; somebody else accepts it."
proposal := db run: [:tr | tr semanticSession proposeType: 'erp.SiteVisit' supertypes: #() elements: {
        PBFieldDescriptor named: 'day' type: 'date' with: { 'required' -> true }.
        PBFieldDescriptor named: 'minutes' type: 'int'.
        PBRelationDescriptor named: 'opportunity' target: 'erp.Opportunity' with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'visits' }.
        PBInvariant expression: 'minutes > 0' with: { 'name' -> 'positive_minutes'. 'meaning' -> 'A visit takes some time' } }
    entity: { 'meaning' -> 'A visit to a client''s site' } module: 'field_ops']
    attributedTo: (PBAttribution fields: { 'agent' -> 'claude'. 'on_behalf_of' -> 'carla' }).
db run: [:tr | tr semanticSession accept: proposal] attributedTo: (PBAttribution agent: 'carla').
```

Proposing writes one record and changes no meaning (M10). Only the acceptance makes the kind exist.

<!-- example: examples/model/12_time_and_identity_3_edge.st -->
```smalltalk
"The kind is a value the session answers. It is read, not defined by a class."
session := db newTransaction semanticSession.
type := session typeNamed: 'erp.SiteVisit'.
lesson check: 'declared as data' isTrue: type isDeclaredAsData.
lesson check: 'no supertypes' is: type supertypes asArray equals: #().
```

<!-- example: examples/model/12_time_and_identity_3_edge.st -->
```smalltalk
"A record of it is created, read and checked like any other."
visit := db run: [:tr | tr semanticSession create: type name with: { 'day' -> (CalendarDate year: 2026 month: 9 day: 14). 'minutes' -> 90. 'opportunity' -> deal }].
session := db newTransaction semanticSession.
lesson check: 'its kind, asked of the session' is: (session typeOf: visit) name equals: 'erp.SiteVisit'.
lesson check: 'which is not its class' isTrue: visit class name ~= 'erp.SiteVisit'.
lesson check: 'no class SiteVisit exists' is: (Smalltalk includesKey: #SiteVisit) equals: false.
lesson check: 'its rule holds' signals: PBValidationError containing: 'The invariant positive_minutes of erp.SiteVisit does not hold' during: [
    db run: [:tr | tr semanticSession create: type name with: { 'day' -> (CalendarDate year: 2026 month: 9 day: 15). 'minutes' -> 0 }]].
```

Three questions look alike and are not. `visit class` asks the image what object holds the answer. `(aSession
typeOf: aVersion) name` asks the model what the entity is: `erp.SiteVisit`. And there is no unary `type` on a
version, because a kind may well have a fact called `type`. A class is code in one image; a type is data,
readable by every program.

## Ask the model

The question: **"What did this cost on that day, what succeeded it, and what kinds of thing does this
database know?"** `validAt:` answers the first, `lineageOf:` the second, `typeNamed:` and the description of
a kind the third, for a kind a module declared and for one declared as data alike.

## The copy that drifts

The tempting copy is a `valid_from` field that every query must remember to filter on. A query that forgets
it adds up every period and says nothing. With a declared period, an undated query carries a caveat (M5),
and a `validAt:` query reads one moment. The other copy is the spreadsheet of visits: it has no rules, no
links to the deals and no history.

## Where Python sees the same thing

A price change, from `proto_db`'s chapter on identity and valid time
(`docs/tutorial/semantic-model/13a-identity-and-valid-time.md` at the tag `v2.0.0rc6`):

<!-- python: docs/tutorial/semantic-model/13a-identity-and-valid-time.md -->
```python
june = db.run(lambda tr: semantic(tr).supersede(agreement, date(2026, 6, 1), price=Decimal("26.00")).entity,
              attribution={"agent": "pricing"})
```

A new kind proposed as data, from chapter 12 (`docs/tutorial/semantic-model/12-data-modules-and-notes.md`
at the tag):

<!-- python: docs/tutorial/semantic-model/12-data-modules-and-notes.md -->
```python
def propose_visits(tr):
    return semantic(tr).declare_type("erp.SiteVisit", module="field_ops", entity={"meaning": "A visit to a client's site"},
                                     elements=[
        {"name": "day", "kind": "field", "value_type": "date", "required": True},
        {"name": "minutes", "kind": "field", "value_type": "int"},
```

`declare_type` is `proposeType:supertypes:elements:entity:module:` in Smalltalk, because it proposes.
`proto_db` builds a Python class for such a kind from the catalog; protoBaseST does not: the kind is a value
a session answers.

## Exercises

The solutions are in
[`examples/model/12_time_and_identity_exercises.st`](../../../examples/model/12_time_and_identity_exercises.st).

1. After June's change, what does the widget cost on 2026-05-31 and on 2026-06-01?
2. Ask the same question without a date. What does the answer say besides the prices?

**Solutions.**

<!-- example: examples/model/12_time_and_identity_exercises.st -->
```smalltalk
"Exercise 1: what does the widget cost on 2026-05-31 and on 2026-06-01, after June's change?"
db run: [:tr | tr semanticSession supersede: agreement at: (CalendarDate year: 2026 month: 6 day: 1) with: { 'price' -> (Decimal fromString: '26.00') }].
view := db newTransaction model.
priceAt := [:date | ((((view from: (erp at: 2) via: 'agreements') validAt: date) project: #('price')) asArray collect: [:row | (row at: 'price') printString]) asArray].
lesson check: 'exercise 1, the last day of May' is: (priceAt value: (CalendarDate year: 2026 month: 5 day: 31)) equals: #('24.67').
lesson check: 'exercise 1, the first of June' is: (priceAt value: (CalendarDate year: 2026 month: 6 day: 1)) equals: #('26.00').
```

<!-- example: examples/model/12_time_and_identity_exercises.st -->
```smalltalk
"Exercise 2: ask without a date."
lesson check: 'exercise 2, both, and the answer says so' is: ((((view from: (erp at: 2) via: 'agreements') project: #('price')) answer caveats) collect: [:each | each at: 'kind']) asArray equals: #('valid_time_unrestricted').
```

1. 24.67, then 26.00: a period holds from its start up to its end. 2. Both prices, with the caveat
`valid_time_unrestricted`: the answer mixes two moments and says so.

## What this does not do

Each limit of the track is listed in [`not-done.md`](../../not-done.md#limits-of-the-model-track).

- **Only the third example runs yet.** The kind declared as data runs since phase 5, Task 14; the first two
  wait for the writes listed below. Writing from Smalltalk is planned for protoBaseST 0.7.0.
- **A lineage is a chain:** one fact succeeded by one fact.
- **A data type has no behaviour:** no intents, no maintained aggregates, no defaults. Code declares those.
- **No class is built for a data type,** which is a deviation from `proto_db`.

*For maintainers:* `relate:with:`, `unrelate:with:` and `supersede:at:with:` are written since phase 5 Task 10
(decision P5-33); the chapter's programs also create entities of `erp_pricing` whose enumerations are checked from
Task 16, and its realistic example binds a role by version (Task 11), so they skip until then. Data types are
written since Task 14, and the edge example runs unguarded; `typeOf:` is decision P5-24, the deviation P5-15. The
rule's refusal names the invariant, as `proto_db`'s does: a constraint's `meaning` is reported with the refusal, not
in its text.
