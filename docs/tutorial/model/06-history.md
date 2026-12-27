# M6. History

> **Status:** the programs of this chapter run, against a database Python wrote. Every answer the chapter
> states was computed by `proto_db`, in Python, on the database the programs read, and protoBaseST answers
> the same.

[Model track](README.md) · [Glossary](glossary.md) · concept page:
[Meaning that changes](../../concepts/05-meaning-that-changes.md) · previous:
[M5, Asking well](05-asking-well.md) · next:
[M7, Declaring a model in Smalltalk](07-declaring-a-model-in-smalltalk.md).

Programs: [examples/model/](../../../examples/model/README.md), the four files `06_history_*.st`.
New to Smalltalk? Read [Reading the Smalltalk of the model track](reading-smalltalk.md) first.

M2 read deal 1 twice, as the CRM import wrote it and as Ann's review left it, and M3 read a quote that
remembers Pat Doe as she was. This chapter is about the database's past as a whole: every state it was in,
read again with the model it had then; what a report must keep to be checked later; a change of meaning
in the middle of a series of figures; and a second time, the time of the world, in which a price holds
from one date to another.

## The problem

The board's report adds up the totals of each business unit's orders, `erp.SalesOrder.total`, and calls
the result each unit's sales: 13560.00 for Wholesale, 1391.50 for Retail. Later someone reruns the report,
gets the same figures, and concludes that nothing changed. But in between, the glossary review of M1
stated what an order's total means in each unit, as two definitions of `erp.SalesOrder.total`, one per
unit. For Retail: "The amount of the order. Not the Retail unit's revenue: Retail counts as its sales the
amount of the invoices it issues (erp.Invoice.amount)". For Wholesale: "The amount of the order: the
Wholesale unit counts as its sales (revenue) the total of the orders it books, erp.BusinessUnit.booked_sales".
The definitions are attached to the order's total because that is the fact the report adds up, and each says
how that fact relates to the unit's sales. The figures did not move; their meaning did: neither sum is a
unit's sales as the business now defines them. Retail's sales are its invoices; Wholesale's are the orders it
books, which leave out a cancelled order: 12680.00, not 13560.00 (M1's exercise 3). The rerun presents both
sums as if nothing had changed. The opposite happens too: a spreadsheet keeps the
board's figures, exported, and a later reader cannot say what they were computed from, or check them,
because the export kept the numbers and lost the moment.

The catalogue team renames a product's `sku` to `code`. A program written last year asks for `sku` and must
still work; a report about last year must still find `sku`, because that is what the model said then. And
the gadget's price changes in July, from 38.00 to 39.50. A program that keeps only the current price cannot
price an order of March; one that keeps both, with no dates, adds them up, as M5's third program did.

The concept page [Meaning that changes](../../concepts/05-meaning-that-changes.md) tells the first story with
Ann's pipeline; the change of meaning this database records is the one about sales, so this chapter reads that
one.

**The idea, in plain words.** Every commit leaves a state of the database, and every state stays readable,
data and model together: reading an old state reads it through the model it had, so an old figure is never
read through today's rules. A report keeps the name of the state it read, and anyone can read that state
again and check it. A change of the model, such as a rename, is recorded in the model and applied when data
is read: what was stored under the old name is shown under the new one, and nothing stored is rewritten. A
report run again and again, a series of figures, can name the state it was first run on; each later run
then says what changed, since that state, in the meaning of what it reads. In code this is one query with
one more part. And a fact that holds in the world for a period carries its dates, so a question can ask
about one moment of the world, whichever state of the database it reads.

**Its name.** One state of the database is a [**version**](glossary.md), numbered; reading the database as
it was at a version, with the model of that version, is an [**as-of read**](glossary.md). (M3 met
`version` as the `binding` of a quote's recipient: there it is `proto_db`'s name for one stored record of one
entity; here a version is a state of the whole database.) The record of one change of meaning, such as "for
Retail, an order's total is not its sales", is a [**statement**](glossary.md). A
declared change of a model's shape, such as a rename, is a [**migration**](glossary.md). The time of the
world, during which a fact holds in the business whenever it was recorded, is [**valid time**](glossary.md),
and the chain of facts that replaced one another in it, the gadget's first price and its successor, is a
[**lineage**](glossary.md).

**For a Smalltalker.** A Smalltalk image has one state, the current one; its past is in your version
control, as code, not as the objects you had. Here every version of the data and of the model is kept and
readable by every program, and reading an old one needs no restore: it is one message. Valid time has no
analogue in an image; it is a fact's own dates, which the database knows how to ask about.

## Examples

The programs read the ERP database of the earlier chapters, written by
[`examples/model/build_erp.py`](../../../examples/model/README.md) with `proto_db` 2.0.0rc6, from the
directory in `PROTOBASEST_MODEL_ERP`, and they read only. Its history, oldest first: version 0 is the empty
database; versions 1 to 4 each install one module, a named part of the model (M1); version 5 is the CRM import; versions 6
and 7 are two commits of the sales team (Pat Doe's move to another company, then a quote); version 8 is
Ann's review of deal 1; version 9 is the glossary review, which accepted what "sales" means in each unit
(M1) and the rename of `sku`.

### 1. Simple: every state, numbered, and read again

<!-- example: examples/model/06_history_1_simple.st -->
```smalltalk
"The database's states, newest first: each one is a version, numbered."
history := db history.
lesson check: 'ten states, from version 9 down to the empty database' is: (history collect: [:entry | entry version]) asArray equals: #(9 8 7 6 5 4 3 2 1 0).
view := (db snapshotAt: history first) model.
lesson check: 'the model read is version 9' is: view version equals: 9.
```

`db history` lists the states, newest first, as M0 said; each entry answers its `version`, a number that
grows by one with each commit. `snapshotAt:` opens one entry, and `model` answers its view, the object through
which a program reads that state's data with that state's model (M0): this view is version 9.

<!-- example: examples/model/06_history_1_simple.st -->
```smalltalk
"Pat Doe now, and as the CRM import wrote her, at version 5."
pat := ((view extentOf: 'erp.Person') where: ((PBAttr named: 'name') eq: 'Pat Doe')) members first.
then := (db snapshotAt: (history detect: [:entry | entry version = 5])) model.
lesson check: 'Pat works at Meridian Holdings now' is: pat company equals: 'Meridian Holdings'.
lesson check: 'at version 5 she worked at Northgate Trading' is: (then entityAt: pat cell) company equals: 'Northgate Trading'.
```

`then` is an as-of read: the database as it was at version 5, the CRM import. Pat's cell is the same in
both, so `entityAt:` finds her there, and she works at Northgate Trading, as the first quote of M3 said.
Nothing in the program says how the past is kept: it asks the database for a version, and reads it.

<!-- example: examples/model/06_history_1_simple.st -->
```smalltalk
"A report keeps the reference of the version it read; the reference opens that version again."
ref := view versionRef.
again := (db snapshotAt: ref) model.
lesson check: 'the reference names the same version' is: again version equals: view version.
lesson check: 'and reads the same Pat' is: (again entityAt: pat cell) equals: pat.
```

`versionRef` is the version's reference as text, which a report stores next to its figures. `snapshotAt:`
takes it back, from this program or from any other, in any language, at any later date, and reads exactly
what the report read: the same Pat, equal to the one read before. This is what turns an exported figure into
a claim anyone can check.

### 2. Realistic: the model of each version, and a rename read through

<!-- example: examples/model/06_history_2_realistic.st -->
```smalltalk
"The model before the glossary review, at version 8, and now: a product's sku became its code."
before := (db snapshotAt: (history detect: [:entry | entry version = 8])) model.
lesson check: 'version 8 describes sku' isTrue: ((before describe: 'erp.Product') attributeNamed: 'sku') notNil.
lesson check: 'and no code' isTrue: ((before describe: 'erp.Product') attributeNamed: 'code') isNil.
code := (view describe: 'erp.Product') attributeNamed: 'code'.
lesson check: 'version 9 describes code' isTrue: code notNil.
lesson check: 'with sku as another name for it' is: (code at: 'aliases') equals: #('sku').
```

A version holds its model, and `describe:` of a version describes that version's model. At version 8 a
product has an attribute `sku`; at version 9 it has `code`, and `aliases` says that `sku` is another name for
it, still understood. A report generator that asks the model which facts to print gets, at each version, the
facts that existed then.

<!-- example: examples/model/06_history_2_realistic.st -->
```smalltalk
"What changed, as the model of version 9 records it."
rename := (view describe: 'erp.Product') migrations first.
lesson check: 'a rename' is: (rename at: 'op') equals: 'rename'.
lesson check: 'from sku to code' is: {(rename at: 'from') at: 'name'. (rename at: 'to') at: 'name'} equals: #('sku' 'code').
lesson check: 'the stored records are not rewritten' is: (rename at: 'state') equals: 'declared'.
lesson check: 'version 8 records no migration' isTrue: (before describe: 'erp.Product') migrations isEmpty.
```

The rename is a migration, and the model records it: `migrations` of the description lists it, with what it
does (`rename`, from `sku` to `code`) and its state, `declared`: the model has changed, and the stored
records have not been rewritten. Version 8's model records none.

<!-- example: examples/model/06_history_2_realistic.st -->
```smalltalk
"The widget now: its stored record still says sku, and the read converts it."
widget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'widget')) members first.
lesson check: 'its code' is: widget code equals: 'WID-01'.
lesson check: 'the old name still reads it' is: widget sku equals: 'WID-01'.
stored := (db snapshotAt: history first) getMutable: widget cell.
lesson check: 'the stored record holds sku' isTrue: (stored attributeNames includes: 'sku').
lesson check: 'and no code' is: (stored attributeNames includes: 'code') equals: false.
lesson check: 'the record read is converted' isTrue: (widget record hasDefinedAttr: 'code').
```

Here is the rename at work. The widget reads `WID-01` as its `code`, and a program that still says `sku`
reads the same value. `getMutable:` reads the cell as stored, without the model, and the stored record still
holds `sku` and no `code`: nothing was rewritten. (The name comes from the storage layer, where a cell is a
mutable place, whose content each commit that writes it replaces; sent to a read-only snapshot, it only reads.) The model converts the record each time it is read,
`record` being the record as the read shows it, converted. Because nothing stored changes, the rename cost
one small commit, conflicts with no writer, and leaves every earlier version exactly as it was.

<!-- example: examples/model/06_history_2_realistic.st -->
```smalltalk
"Read as of version 8, the widget has the names of version 8."
widgetThen := before entityAt: widget cell.
lesson check: 'its sku' is: widgetThen sku equals: 'WID-01'.
lesson check: 'code is not a name of version 8' signals: MessageNotUnderstood containing: 'code' during: [widgetThen code].
```

Read as of version 8, the widget has the names of version 8's model: `sku` answers, and `code` is not a name
that model gives, so the send fails, as a misspelt name does (M3, exercise 3). The program learns the names of
a version from that version's description, never from today's.

### 3. At an edge: a series across a change of meaning, and the time of the world

<!-- example: examples/model/06_history_3_edge.st -->
```smalltalk
"The orders' totals per business unit, as a series that started at the CRM import, version 5."
perUnit := ((view extentOf: 'erp.SalesOrder') groupBy: {'business_unit.name'}) aggregate: (PBAggregate sum: 'total').
answer := (perUnit since: 5) answer.
changed := answer caveats detect: [:each | (each at: 'kind') = 'definition_changed'].
(changed at: 'element') displayNl.
lesson check: 'the definition of an order''s total changed' is: (changed at: 'element') equals: 'erp.SalesOrder.total'.
lesson check: 'what changed: its definitions per business unit' is: (changed at: 'changed') equals: #('qualified_definitions').
lesson check: 'changed at version 9' is: ((changed at: 'statements') collect: [:each | (each at: 'version') at: 'number']) asArray equals: #(9 9).
lesson check: 'by the glossary review' is: (((changed at: 'statements') first at: 'attribution') at: 'agent') equals: 'sales-glossary'.
```

This is the rerun of the problem, asked as a later run of a report first run at the CRM import:
`since: 5` names the version the series started at (a version number from `history`, or a reference). The
answer carries a caveat, `definition_changed`, for each part of the model it read whose definition differs
between version 5 and the version it read. Here there is one: `erp.SalesOrder.total`, the fact the query adds
up. What changed is its `qualified_definitions`, the definitions that hold only for a qualifier, here a
business unit (M1 read them): at version 5 it had none, and at version 9 it has two, one saying what an
order's total means for Retail, the other for Wholesale. So the caveat lists two statements, one per unit,
both at version 9, and who stated them, the glossary review. A reader who sees it asks the model what the
total means for each unit now, as M1 did, and learns that neither unit's figure is its sales any more.

<!-- example: examples/model/06_history_3_edge.st -->
```smalltalk
"The first point of the series, read at version 5 itself: no note, and the same figures."
import := (db snapshotAt: (history detect: [:entry | entry version = 5])) model.
start := ((((import extentOf: 'erp.SalesOrder') groupBy: {'business_unit.name'}) aggregate: (PBAggregate sum: 'total')) since: 5) answer.
lesson check: 'no change of definition at the series'' start' isTrue: start caveats isEmpty.
lesson check: 'the same figures: only the meaning moved' is: (start rows collect: [:row | (row at: 'sum') printString]) asSortedCollection asArray equals: (answer rows collect: [:row | (row at: 'sum') printString]) asSortedCollection asArray.
lesson check: 'a series cannot start after the point it reads' signals: PBValidationError containing: 'later than the version the query reads' during: [(((import extentOf: 'erp.SalesOrder') aggregate: PBAggregate count) since: 9) answer].
```

The series' first run, read at version 5, carries no caveat, and its figures are the same: 13560.00 and
1391.50. That is the point of the caveat: it comes from the model, not from the figures. A definition that
changed and left the figures alone is still reported, and a figure that jumps because the business changed
carries none. A series cannot start after the run it reads: `since: 9` read at version 5 is refused. (A
rename alone carries no `definition_changed`: a name is not part of what a fact means.)

The second edge is the other time. The gadget's two price agreements, which M5 read together, hold for
periods: 38.00 from 2026-01-01 until 2026-07-01, and 39.50 from 2026-07-01, open-ended. That is valid time:
when a price held in the business, which has nothing to do with when the CRM import recorded it.

<!-- example: examples/model/06_history_3_edge.st -->
```smalltalk
"The gadget's price at two dates of the world."
gadget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'gadget')) members first.
priceAt := [:date | ((((view from: gadget via: 'agreements') validAt: date) project: #('price')) asArray collect: [:row | (row at: 'price') printString]) asArray].
lesson check: 'in March it cost 38.00' is: (priceAt value: (CalendarDate year: 2026 month: 3 day: 15)) equals: #('38.00').
lesson check: 'in September 39.50' is: (priceAt value: (CalendarDate year: 2026 month: 9 day: 1)) equals: #('39.50').
september := view validAt: (CalendarDate year: 2026 month: 9 day: 1).
lesson check: 'a view at a date keeps the links that hold then' is: (((september entityAt: gadget cell) agreements) collect: [:each | each price printString]) asArray equals: #('39.50').
lesson check: 'asked of version 5 at that date: the same price, recorded at the import' is: (((((import from: (import entityAt: gadget cell) via: 'agreements') validAt: (CalendarDate year: 2026 month: 9 day: 1)) project: #('price')) asArray collect: [:row | (row at: 'price') printString]) asArray) equals: #('39.50').
```

`validAt:` on a query asks it about one moment of the world: in March the gadget's agreements hold one price,
38.00; in September another, 39.50; and neither answer carries M5's caveat, because each read one moment. A
period holds from its start up to its end, not at it, so on 2026-07-01 itself only the second price holds
(exercise 2 checks both sides of that day).
`validAt:` on a view answers a new view that reads every question, and every end it navigates, at that date:
in September's view the gadget's `agreements` hold only the agreement in force. The two times combine: the
last check asks the same question of version 5's view, at the same date, and reads what version 5 recorded
about that moment. Here it answers the same price, because both agreements were recorded by the import, at
version 5; had the July price been recorded later, version 5 would answer 38.00 for September, the price it
knew.

<!-- example: examples/model/06_history_3_edge.st -->
```smalltalk
"The two agreements are one lineage: the second succeeds the first."
old := gadget agreements detect: [:each | each price printString = '38.00'].
lineage := view lineageOf: old.
lineage do: [:member | (member start printString , ' to ' , member end printString) displayNl].
lesson check: 'two agreements in the lineage' is: lineage size equals: 2.
lesson check: 'the first held from January to July' is: {lineage first start printString. lineage first end printString} equals: #('2026-01-01' '2026-07-01').
lesson check: 'the second holds from July, with no end' is: {lineage last start printString. lineage last end} equals: {'2026-07-01'. nil}.
lesson check: 'the first is the old agreement, succeeded once, at 39.50' is: {lineage first entity = old. lineage first successors size. lineage first successors first price printString} equals: {true. 1. '39.50'}.
lesson check: 'as data, a member names its agreement by its cell' is: ((lineage first asDictionary at: 'entity') at: 'cell') equals: old cell.
```

The second agreement was not typed in as an unrelated price: it was recorded as succeeding the first, from
2026-07-01. `lineageOf:` answers that chain, in the order of the periods: each member answers its `entity`,
the agreement as this view reads it, its `start` and `end` (`nil` when it is open), and its `predecessors` and
`successors`, the agreements it succeeds and that succeed it. As data (`asDictionary`), a member names each
agreement by its cell name instead of holding the agreement as an object, which is the form a program writes
out for another program to read, a Python one for instance, since a cell name means the same in both.
A correction is different: had the 38.00 been a typing error, the agreement would have been changed in place,
and the version before the correction would still say what was typed. The lineage is for a change in the
world; versions are for changes in what the database knows.

## Ask the model

The question an analyst asks before comparing two figures from two dates: **"Do these figures mean the same
thing, and about which moment are they?"**

The model answers the first half with versions: the figures' references name the versions they read, and a
query with `since:` reports every part of the model it reads whose definition differs between the two,
with the statements that changed it, who stated them and when. It answers the second half with valid time:
the description of a kind says whether its facts hold for a period (`validity`), a question without a date
says so in a caveat, and a question with `validAt:` reads one moment. And for a name: the model of each
version says which names it has, and `migrations` says which changed and how.

## The copy that drifts

The tempting copy is the export: the board's figures in a spreadsheet, with no version. A month later the
database says something else, about the same deals or about the same words, and the export is a second truth
with no date on it. Keep the version reference with the figures instead (example 1), and the copy stops being
a rival: it is a claim about one named version, which anyone can check against the database at any time.

Two more copies hide in history. One is the changelog of the model kept outside it: "sku renamed to code,
done". The model records the rename, the names it keeps understanding and whether the stored data has been
rewritten (`declared` says it has not), and every reader converts through it. The other is the price list kept
as one price per product, overwritten in July: it loses March. A price that holds for a period carries the
period, and the question says which moment it asks about.

## Where Python sees the same thing

The periods are declared in `proto_db`'s module `erp_pricing` (`examples/tutorial/erp_pricing.py` at the tag
`v2.0.0rc6`), on the price agreement M3 met:

<!-- python: examples/tutorial/erp_pricing.py -->
```python
    __identified__ = True
    __key__ = ("price_list", "product")
    __validity__ = Validity(start="valid_from", end="valid_to", kind="date")
```

`__validity__` names the facts that start and end each agreement's period. The excerpts below come from
`proto_db`'s own chapters, where each name is set up: `semantic(...)` is Python's `model`, the view of a
transaction or of a snapshot; `db.run(lambda tr: ...)` runs one commit; `agreement` is the agreement being
succeeded; `FORECAST` is a query written as data (M5's form); and `as_of(number)` opens the version with that
number, as `snapshotAt:` does. A successor is recorded with
`supersede`, which ends one agreement at a date and relates the next from it; `proto_db`'s own chapter on
identity and valid time (`docs/tutorial/semantic-model/13a-identity-and-valid-time.md` at the tag) does it so:

<!-- python: docs/tutorial/semantic-model/13a-identity-and-valid-time.md -->
```python
june = db.run(lambda tr: semantic(tr).supersede(agreement, date(2026, 6, 1), price=Decimal("26.00")).entity,
              attribution={"agent": "pricing"})
```

`build_erp.py` recorded the gadget's 39.50 the same way. A rename is declared as a migration, in
`proto_db`'s chapter on migrations (`docs/tutorial/semantic-model/11-migrations.md` at the tag):

<!-- python: docs/tutorial/semantic-model/11-migrations.md -->
```python
def rename_amount(tr):
    return semantic(tr).declare_migration("rename", "erp.Opportunity.amount", to={"name": "contract_value"})
```

and a series names its start with the key `since`, as in its chapter on history
(`docs/tutorial/semantic-model/07-history.md` at the tag):

<!-- python: docs/tutorial/semantic-model/07-history.md -->
```python
    answer = semantic(as_of(number)).query({**FORECAST, "since": first})
```

In Python, a version read through a name its model does not give answers `None`, where
protoBaseST's send fails (example 2). Python's `lineage` answers one dictionary per member, with the
agreements as handles to their cells; protoBaseST answers one object per member, whose `asDictionary` is
Python's data form. Every other answer of this chapter is the one Python gives.

## Exercises

The solutions are in
[`examples/model/06_history_exercises.st`](../../../examples/model/06_history_exercises.st), which checks
them.

1. At which versions did deal 1's stage change, and to what? Answer from the history, reading each version
   from 5 on.
2. What did the gadget cost on 2026-06-30, and on 2026-07-01?
3. What is the lineage of the widget's agreement? And of the widget itself?

**Solutions.**

<!-- example: examples/model/06_history_exercises.st -->
```smalltalk
"Exercise 1: the stage of deal 1 at each version where it changed."
dealCell := ((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1)) members first cell.
changes := OrderedCollection new.
(history reverse select: [:entry | entry version >= 5]) do: [:entry |
    stage := ((db snapshotAt: entry) model entityAt: dealCell) stage.
    (changes isEmpty or: [changes last value ~= stage]) ifTrue: [changes add: entry version -> stage]].
lesson check: 'exercise 1, the versions' is: (changes collect: [:each | each key]) asArray equals: #(5 8).
lesson check: 'exercise 1, the stages' is: (changes collect: [:each | each value]) asArray equals: #('qualified' 'proposal').
```

1. `qualified` at version 5, the CRM import, and `proposal` at version 8, Ann's review. The program walks the
   history oldest first (`reverse`), reads deal 1 at each version from 5 on, and keeps the versions where the
   stage differs from the one before; `version -> stage` is a pair, its `key` the version and its `value` the
   stage. Before version 5 the deal did not exist.

<!-- example: examples/model/06_history_exercises.st -->
```smalltalk
"Exercise 2: the gadget's price on the last day of June and on the first of July."
gadget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'gadget')) members first.
priceOn := [:date | ((((view from: gadget via: 'agreements') validAt: date) project: #('price')) asArray collect: [:row | (row at: 'price') printString]) asArray].
lesson check: 'exercise 2, June 30' is: (priceOn value: (CalendarDate year: 2026 month: 6 day: 30)) equals: #('38.00').
lesson check: 'exercise 2, July 1' is: (priceOn value: (CalendarDate year: 2026 month: 7 day: 1)) equals: #('39.50').
```

2. 38.00 on June 30 and 39.50 on July 1. A period holds from its start up to its end, not at it: the first
   agreement ends on 2026-07-01, and that day belongs to the second. So at every date exactly one price holds,
   and no date has two.

<!-- example: examples/model/06_history_exercises.st -->
```smalltalk
"Exercise 3: the lineage of the widget's agreement, and of a product."
widget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'widget')) members first.
lineage := view lineageOf: widget agreements first.
lesson check: 'exercise 3, a lineage of one' is: lineage size equals: 1.
lesson check: 'exercise 3, nothing before or after it' is: {lineage first predecessors size. lineage first successors size} equals: #(0 0).
lesson check: 'exercise 3, a product has no period, so no lineage' signals: PBValidationError containing: 'has no period' during: [view lineageOf: widget].
```

3. The widget's agreement is a lineage of one: it was never succeeded, and succeeds nothing. The widget itself
   has no period, so it has no lineage, and the question is refused with a message that says so: a lineage
   joins facts that succeed one another in the world, and a product is not one.

## What this does not do

Each limit is listed, with why and what closes it, in [`not-done.md`](../../not-done.md#limits-of-the-model-track).

- **Running the programs needs Python.** The database is written by `proto_db` 2.0.0rc6, in Python;
  `examples/model/run_with_erp_database.sh` builds it and runs the programs, as for chapter M0; the track's
  [Running the programs](README.md#running-the-programs) says what to install
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **It only reads.** No program renames, records a successor or states a definition; the history was written
  by `build_erp.py`, in Python. Writing the model from Smalltalk comes later
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **This is the history a program reads, not the assistant's.** The history here is versions read through
  `snapshotAt:`, `since:` and `validAt:`. The call an assistant makes to ask for the history of a term, what
  changed and who changed it, as a list, comes with serving assistants, later
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **Rewriting the stored records is not shown.** The rename stays `declared`: every read converts. Rewriting
  the records in the new shape, at leisure, is a write, and comes with writing the model
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **A lineage is a chain.** One fact succeeded by one fact; splitting one agreement into several, or merging
  several, is not built in `proto_db` either ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).

*For maintainers:* "reading the model" is phase 3 (protoBaseST 0.5.0) of the rc6 parity programme and "writing
the model" phase 5; the agent's `history` operation is phase 6. As-of reads are `snapshotAt:` (P0-1); definitions as of a version are Tasks 8 and 9;
read-time conversion is `proto_db`'s `migrations.convert`, its D78 (Task 10; the accept-time check of a
fallible conversion is its D106, a write, phase 5); `since:` and `definition_changed` are D105 (Task 15);
`validAt:`, `lineageOf:` and supersede are D109 and D111 (Task 13), and the lineage members as objects are S3-L
(decision P3-9, at the Task 17 gate). A miss on an entity version raising `doesNotUnderstand:` is gate answer Q1
(S3-A); an alias answering, and `record` answering the converted record, follow rc6 and refine S3-A (decision
P3-9, Task 19).
The gadget's agreements and the rename in `build_erp.py` are decision P3-8.
