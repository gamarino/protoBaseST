# M3. Relations and roles

> **Status:** the programs of this chapter run, against a database Python wrote. Every answer the chapter
> states was computed by `proto_db`, in Python, on the database the programs read, and protoBaseST answers
> the same.

[Model track](README.md) · [Glossary](glossary.md) · concept page:
[Relations and roles](../../concepts/03-relations-and-roles.md) · previous:
[M2, Things and kinds](02-things-and-kinds.md) · next: [M4, What is computed](04-what-is-computed.md).

Programs: [examples/model/](../../../examples/model/README.md), the four files `03_relations_and_roles_*.st`.
New to Smalltalk? Read [Reading the Smalltalk of the model track](reading-smalltalk.md) first.

M2 read one deal and found that its owner is not a copy of Ann: it is Ann. This chapter looks at the link
itself. A deal points at its owner, and Ann has her deals: is that one fact or two? An order sells ten
gadgets at 40.00: is the quantity a fact about the order, or about the gadget? And what should a quote
remember about the person it was sent to, once that person's facts change?

## The problem

A Smalltalk team keeps the ERP's users and deals in its image. Its class `User` has an instance variable
`deals`, an `OrderedCollection` filled when a user's page loads, so that the page is fast; its class
`Opportunity` has an instance variable `owner`. Ann goes on leave, and her deal 4 is handed to Bob. The
program that hands it over sets the deal's `owner` to Bob, and nobody remembers `deals`. Now deal 4 says
its owner is Bob, Ann's collection still holds deal 4, and Bob's does not. "Whose deals are these?" has two
answers in one image, depending on which end you ask.

The same team's report on sales keeps, for each order, a dictionary from product to quantity, and for each
product the price it was sold at. When the gadget's price list changes, the report shows the new price for
every old order, because the price was kept with the product, where only today's price belongs. The price
of order 1's gadgets is not a fact about the order alone, nor about the gadget alone: it is a fact about
that gadget on that order.

**The idea, in plain words.** A link between two kinds of things is stated once, in the database, with both
of its ends; each end is the same link read from one side. "Deal 4's owner is Bob" and "Bob's deals include
deal 4" are one fact, so they cannot disagree. Each end has a name for the part it plays (from the deal,
the user is its owner; from the user, the deals are its opportunities), and each end says how many things it
holds: one owner per deal, any number of deals per user. Some links carry facts of their own, like the
quantity and the agreed price of a product on an order; such a link is a small record that connects two
things. And a link may remember the other end as it was at one moment, which a quote needs: it was sent to a
person with the facts that person had then.

**Its name.** A declared link between two entity types is a [**relation**](glossary.md); reading it from the
other side is reading its [**inverse**](glossary.md). The name of the part one end plays (`owner`,
`opportunities`, `contact`) is its [**role**](glossary.md), and how many entities one end holds (one, many,
or bounds such as `1..*`, one or more) is its [**cardinality**](glossary.md). A link that carries facts of its
own is a [**relationship**](glossary.md): an order line, a quote, a membership of a group. A relationship
usually has no cell of its own and is found from its ends; one that does have a cell, and so an identity, is
an [**identified relationship**](glossary.md).

**For a Smalltalker.** You know the pair from every image: a collection on one side, a back pointer on the
other, and code that keeps them consistent, or forgets to. Here the pair is one link in the database, and a
program reads either end with a unary message, `deal owner` or `ann opportunities`, as it reads a field. A
relationship looks like an association object, with one difference that this chapter's edge example shows:
an association object always has identity in the image, and a relationship in the database has one only
when the model says so.

## Examples

The programs read the database of M0 to M2, written by
[`examples/model/build_erp.py`](../../../examples/model/README.md) with `proto_db` 2.0.0rc6, from the
directory in `PROTOBASEST_MODEL_ERP`. They open it as M2's do, ask for its model, and read only. Every
program opens the same way, shown in full in M0's first example: `Import from:` lines that load protoBaseST
and the Smalltalk code of the modules the database lists, then `db := ... openDatabase: 'erp'` and
`view := (db snapshotAt: db history first) model`. `view` is the view of the database as it stands now: the
object through which a program asks about the model and reads the data (M0). The excerpts below start after
those lines; each program file has them, and how to run one is in the track's
[Running the programs](README.md#running-the-programs). They find
an entity as M2 found Ann: `(view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1)` is
"every deal whose `number` is 1" (`PBAttr named: 'number'` names the fact `number` in a condition), and
`members first` takes the one found.

### 1. Simple: one link, read from both ends

<!-- example: examples/model/03_relations_and_roles_1_simple.st -->
```smalltalk
"Deal 1, and its owner: the end that holds one user."
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deal := ((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1)) members first.
deal owner login displayNl.
lesson check: 'deal 1''s owner is Ann' is: deal owner equals: ann.
```

`deal owner` reads the link from the deal's end. That end holds one user, so it answers one entity, Ann,
the same entity the program found by her login.

<!-- example: examples/model/03_relations_and_roles_1_simple.st -->
```smalltalk
"The same link from Ann's end, which holds many deals."
deals := ann opportunities.
deals size printNl.
lesson check: 'Ann''s end holds four deals' is: deals size equals: 4.
lesson check: 'deal 1 is one of them' isTrue: (deals includes: deal).
lesson check: 'each of them names Ann as its owner' isTrue: (deals allSatisfy: [:each | each owner = ann]).
```

`ann opportunities` reads the same link from the other end. That end holds many deals, so it answers its
members, a collection of entities, here Ann's four deals: deal 1 is among them, and each of the four names
Ann as its owner. Bob's deal 5 is not: it is linked to Bob. Nobody wrote Ann's list. There is one link per
deal, and both ends read it.

<!-- example: examples/model/03_relations_and_roles_1_simple.st -->
```smalltalk
"How the database describes the link, from each end."
owner := (view describe: 'erp.Opportunity') attributeNamed: 'owner'.
opportunities := (view describe: 'erp.User') attributeNamed: 'opportunities'.
lesson check: 'a deal has one owner' is: (owner at: 'cardinality') equals: 'one'.
lesson check: 'read back from the user, it is opportunities' is: (owner at: 'inverse') equals: 'opportunities'.
lesson check: 'a user has many deals' is: (opportunities at: 'cardinality') equals: 'many'.
lesson check: 'read back from the deal, it is owner' is: (opportunities at: 'inverse') equals: 'owner'.
lesson check: 'both ends point at each other''s kind' is: {owner at: 'target'. opportunities at: 'target'} equals: #('erp.User' 'erp.Opportunity').
lesson check: 'an entity names its kind, to ask the model about it' is: deal typeName equals: 'erp.Opportunity'.
```

`describe:` lists the ends of an entity type's relations among its attributes, so `attributeNamed:` finds
them. Each end says what it points at (`target`), how many it holds (`cardinality`) and the role of the other
end (`inverse`). The two descriptions mirror each other: the deal's `owner` is one `erp.User`, read back as
`opportunities`; the user's `opportunities` are many `erp.Opportunity`, read back as `owner`. A description
is a small object: a few of its keys have a message of their own (`meaning`, `kind` and `ast` on an
attribute; `attributeNamed:`, `roleNamed:` and `migrations` on a kind), every key is read with `at:`, as
`at: 'cardinality'` is here, and `asDictionary` answers all its keys at once, to see what one holds. A program that
holds an entity and not its kind's name asks the entity: `deal typeName` answers `'erp.Opportunity'`, so
`view describe: deal typeName` asks the model about whatever entity the program holds.

### 2. Realistic: a link that carries facts

An order line links a sales order to a product, and carries what was agreed for that product on that order:
the quantity and the price.

<!-- example: examples/model/03_relations_and_roles_2_realistic.st -->
```smalltalk
"Order 1 and its lines: each line is a link to a product, with facts of its own."
order := ((view extentOf: 'erp.SalesOrder') where: ((PBAttr named: 'number') eq: 1)) members first.
lines := order lines.
lines do: [:line | (line product name , ': ' , line quantity printString , ' at ' , line agreed_price printString) displayNl].
lesson check: 'order 1 has two lines, in their order' is: (lines collect: [:line | line product name]) asArray equals: #('gadget' 'gizmo').
first := lines first.
lesson check: 'the line carries a quantity' is: first quantity printString equals: '10'.
lesson check: 'a decimal, like every amount' isTrue: (first quantity isKindOf: Decimal).
lesson check: 'and the price agreed at the sale' is: first agreed_price printString equals: '40.00'.
lesson check: 'its order end is the order' is: first order equals: order.
```

Order 1 has two lines: ten gadgets at 40.00 and five gizmos at 25.50. A line is read like an entity:
`quantity` and `agreed_price` are its own facts, both decimals, and `product` and `order` are its two ends,
each holding one entity. The checks compare a decimal by its printed digits, `printString`. For the quantity
they also check that it is a `Decimal`, because the whole number 10 prints `'10'` too. `first order` is order 1 itself. The lines come in the order they were added, because the
model says that an order keeps its lines in order (the last check below).

<!-- example: examples/model/03_relations_and_roles_2_realistic.st -->
```smalltalk
"From the other end: every line that sold widgets, whichever order it is on."
widget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'widget')) members first.
lesson check: 'widgets were sold on orders 2, 3, 5 and 7' is: (widget order_lines collect: [:line | line order number]) asSortedCollection asArray equals: #(2 3 5 7).
```

The product's end of the same link is `order_lines`: every line that sold widgets, on orders 2, 3, 5 and 7.
The quantity and the price of each are on the line, so the widget's own facts never have to say what it
was sold for. (`asSortedCollection asArray` sorts the order numbers: an end that does not keep an order
answers its members in no order you can rely on.)

<!-- example: examples/model/03_relations_and_roles_2_realistic.st -->
```smalltalk
"How the database describes the link: a relationship with two roles."
lineKind := view describe: 'erp.OrderLine'.
lesson check: 'its order role is read back from the order as lines' is: ((lineKind roleNamed: 'order') at: 'inverse') equals: 'lines'.
linesEnd := (view describe: 'erp.SalesOrder') attributeNamed: 'lines'.
lesson check: 'an order has one line or more' is: (linesEnd at: 'cardinality') equals: '1..*'.
lesson check: 'and keeps them in order' is: (linesEnd at: 'ordered') equals: true.
```

`erp.OrderLine` is described like any entity type, with a meaning and attributes, and with its ends as
`roles`, which `roleNamed:` finds: `order`, read back from the order as `lines`, and `product`, read back as
`order_lines`. From the order's side, `lines` holds `1..*`, one line or more: an order with no line is not
an order of this business, and the database refuses to store one. `ordered` says that the order of the
lines is part of what is stored.

### 3. At an edge: a link without a cell, a link with one, and a link that remembers

M2 said that an entity is kept in a cell of its own, and that the cell is its identity. An order line has
facts, and the program reads it like an entity. Is it one?

<!-- example: examples/model/03_relations_and_roles_3_edge.st -->
```smalltalk
"An order line has no cell: it is found from its ends, never on its own."
order := ((view extentOf: 'erp.SalesOrder') where: ((PBAttr named: 'number') eq: 1)) members first.
line := order lines first.
lesson check: 'the line has no cell of its own' isTrue: line cell isNil.
lesson check: 'so asking for every order line finds none' is: (view extentOf: 'erp.OrderLine') members size equals: 0.
lesson check: 'the description does not call it identified' is: ((view describe: 'erp.OrderLine') asDictionary includesKey: 'identified') equals: false.
```

No. The line is one stored record, which both of its ends point at, not a cell of its own: the record is
stored once, and each end holds a reference to it, so nothing is kept twice. `line cell` answers `nil`, and asking for
every order line, as the program asks for every deal, finds none, because there is no cell named for
`erp.OrderLine` to find. A line exists only as part of its order and its product; to find it, start from one
of them. That has consequences: a line cannot be pointed at by another link, and it cannot be changed in
place, only removed and added again. The description says so by what it leaves out: the description of a
relationship whose links have cells of their own carries `identified`, and `erp.OrderLine`'s does not.

A relationship can have cells of its own when the model says so; it is then an [identified
relationship](glossary.md). The database has some: price agreements, each the price of a product in a price
list during a period. The same module declares a link that points at an agreement, `erp.PriceQuote` (a deal
quoted at an agreement's price); it is not the quote `erp.Quote` read below, and this database stores none.
The widget has one agreement.

<!-- example: examples/model/03_relations_and_roles_3_edge.st -->
```smalltalk
"The price agreement for widgets: a relationship with a cell of its own."
widget := ((view extentOf: 'erp.Product') where: ((PBAttr named: 'name') eq: 'widget')) members first.
agreement := widget agreements first.
agreement price printString displayNl.
lesson check: 'the agreement has a cell' isTrue: agreement cell notNil.
lesson check: 'so asking for every agreement finds it' isTrue: (((view extentOf: 'erp.PriceAgreement') members collect: [:each | each cell]) asArray includes: agreement cell).
lesson check: 'the description calls it identified' is: ((view describe: 'erp.PriceAgreement') at: 'identified') equals: true.
lesson check: 'the price agreed for widgets' is: agreement price printString equals: '29.00'.
```

The program reaches the agreement from one of its ends, as it reached a line: `agreements` on the widget.
But this link has a cell, so asking for every price agreement finds it, as asking for every deal finds the
deals, and its description carries `identified`, true. Widgets cost 29.00 in the list "2026 USD". Because
it has a cell, an agreement can be changed in place and pointed at by other links; an order line can be
neither. The habit of the track applies to the model's own structure: whether a link has a cell is a
question for the database, not for the code you happen to have.

The last part of the edge is a link that remembers. A quote is sent to a contact with the terms of that
moment; if the contact later moves to another company, an old quote must still say where it was sent. Deal
4 has two quotes, both sent to Pat Doe, a buyer: the first while she was at Northgate Trading, the second
after she moved to Meridian Holdings.

<!-- example: examples/model/03_relations_and_roles_3_edge.st -->
```smalltalk
"Deal 4's two quotes, both sent to Pat Doe, who changed company between them."
recipient := (view describe: 'erp.Quote') roleNamed: 'recipient'.
lesson check: 'the recipient end is bound to the stored record' is: (recipient at: 'binding') equals: 'version'.
deal := ((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 4)) members first.
deal quotes do: [:quote | (quote amount printString , ' sent to ' , quote recipient name , ' at ' , quote recipient company) displayNl].
lesson check: 'each quote reads the company it was sent to' is: (deal quotes collect: [:quote | quote recipient company]) asArray equals: #('Northgate Trading' 'Meridian Holdings').
pat := ((view extentOf: 'erp.Person') where: ((PBAttr named: 'name') eq: 'Pat Doe')) members first.
lesson check: 'Pat is at Meridian Holdings now' is: pat company equals: 'Meridian Holdings'.
lesson check: 'the first quote reads Pat as she was, not as she is' is: deal quotes first recipient = pat equals: false.
lesson check: 'yet it is Pat, in her cell' is: deal quotes first recipient cell equals: pat cell.
```

The program prints "5000 sent to Pat Doe at Northgate Trading" and "4800 sent to Pat Doe at Meridian
Holdings". The `recipient` role of `erp.Quote` keeps not only which person the quote went to but the stored
record the person had when the quote was made (its `binding` is `version`, `proto_db`'s name here for one
stored record of the person; chapter M6 gives the word a wider sense, a state of the whole database), so
reading `recipient` on the
first quote answers Pat as she was then, at Northgate Trading. Pat herself, read now, is at Meridian
Holdings. The two readings are of the same person, in the same cell, from two stored records, so they are
not `=`, as M2's two readings of deal 1 were not. The rule, from M2: `=` on two readings is true only when
they are of the same entity and read the same stored record; to ask whether two readings are of the same
entity, compare their cells, as the last check does. Every other end read in this chapter answers the entity as
it is now; the model states which ends remember, and the program reads it there.

## Ask the model

The question: **"How is an order connected to the products it sells, how many of each, and where do the
quantity and the price live?"**

The model answers without any code being read. `describe: 'erp.SalesOrder'` lists `lines`, `1..*`, in order,
read back as `order`; `describe: 'erp.OrderLine'` says that a line has two roles, `order` and `product`, and
the attributes `quantity` and `agreed_price`, with the meaning "The unit price agreed at the sale; not the
product's current price" (example 2). So the quantity and the price live on the line, neither on the order
nor on the product, and the meaning says why the price is not the product's. And whether a line can be
found on its own, or pointed at: the description has no `identified`, so it cannot (example 3).

## The copy that drifts

The tempting copy is the problem's: two instance variables, `deals` on the user and `owner` on the deal,
filled from the database and kept in step by the code that changes either. It works until one program
forgets one end. Then the two ends disagree, nothing says which is right, and every report that counts a
user's deals carries the error.

The model prevents it by keeping one link, not two. There is nothing to keep in step: `ann opportunities`
and `deal owner` read the same link, so handing deal 4 to Bob changes both ends at once, in the database,
for every program that reads it. The quantity and the price live where the model puts them, on the line,
and a program that reads them there cannot pick up today's price for an old order.

The model does not prevent every copy. Order 1 reaches a person in two ways: its own `contact`, and the
`contact` of its deal (exercise 2). Those are two links, declared separately, and they agree in this
database because `build_erp.py` wrote them so; nothing in the model says they must. What the model does is
make the two routes visible: both are in the descriptions, and a reader who asks can see that they are two
facts, not one.

## Where Python sees the same thing

In `proto_db` the links are written down in the module `erp_model`, a named part of the model (M1), whose
Python code is `examples/tutorial/erp_model.py` at the tag `v2.0.0rc6`; the database lists the module by
name. An excerpt, the deal's ends and the quote:

<!-- python: examples/tutorial/erp_model.py -->
```python
class Opportunity(DBObject):
    __type_name__ = "erp.Opportunity"
    owner = Relation("erp.User", cardinality="many-to-one", inverse="opportunities")
    contact = Relation("erp.Person", cardinality="many-to-one", inverse="opportunities")
    quotes = RelationTo("erp.Quote", role="opportunity", ordered=True)
class Quote(Relationship):
    __type_name__ = "erp.Quote"
    __meaning__ = "An offer sent to a contact for an opportunity, with the terms of that moment"
    opportunity = Role("erp.Opportunity", inverse="quotes", ordered=True)
    recipient = Role("erp.Person", inverse="quotes", binding="version")
    amount = Field(Decimal, required=True, unit="currency:company", meaning="The amount offered in this quote")
```

`Relation` declares one end of a link and names the other (`inverse`); `many-to-one` reads "many deals for
each user, one user for each deal", which `describe:` answered as the two ends' `cardinality`, `one` and
`many`. A `Relationship` is a link with facts of its own, and each `Role` is one of its ends. The order
line of example 2 is declared the same way, in the module `erp_sales`. `binding="version"` is the
recipient's memory of the moment. `proto_db`'s own tutorial shows it at work
(`docs/tutorial/semantic-model/02-entities-and-relations.md` at the tag): a quote is sent to Pat Doe at
Globex, Pat moves to Initech, and a second quote is sent:

<!-- python: docs/tutorial/semantic-model/02-entities-and-relations.md -->
```python
db.run(lambda tr: semantic(tr).relate("erp.Quote", opportunity=licences, recipient=pat, amount=Decimal("12000")))
db.run(lambda tr: semantic(tr).update(pat, company="Initech"))       # the contact moves
db.run(lambda tr: semantic(tr).relate("erp.Quote", opportunity=licences, recipient=pat, amount=Decimal("11500")))

tr = db.new_transaction()
s = semantic(tr)
for quote in s.get(licences).quotes:                                  # ordered: the role says ordered=True
    print(quote.amount, "sent to", quote.recipient.name, "at", quote.recipient.company)
print("the contact now:", s.get(licences).contact.company)
tr.abort()
```

It prints "12000 sent to Pat Doe at Globex", "11500 sent to Pat Doe at Initech" and "the contact now:
Initech": the first quote remembers Globex, while the deal's `contact`, an ordinary end, reads Pat as Pat is
now. The database of this chapter was written the same way by `build_erp.py`, for deal 4, and Python reads
its two quotes as example 3 does. In Python, too, `deal.owner` answers one entity and `ann.opportunities`
answers the members of the other end, and an order line's `entity` is `None`, as its `cell` is `nil` in
Smalltalk.

The price agreement is declared in the module `erp_pricing` (`examples/tutorial/erp_pricing.py` at the tag),
which the database lists too:

<!-- python: examples/tutorial/erp_pricing.py -->
```python
class PriceAgreement(Relationship):
    __type_name__ = "erp.PriceAgreement"
    __meaning__ = "The price of a product in a price list during a period"
    __label__ = "Price agreement"
    __identified__ = True
    __key__ = ("price_list", "product")
    __validity__ = Validity(start="valid_from", end="valid_to", kind="date")
    price_list = Role("erp.PriceList", inverse="agreements")
    product = Role("erp.Product", inverse="agreements")
```

`__identified__ = True` is what gives each agreement a cell, and what `describe:` answered as `identified`.
`__key__` says what tells two agreements apart in the business: the price list and the product (in each
period, chapter M6).
`__validity__` gives it a period, from `valid_from` to `valid_to`; this chapter does not read the period.
In Python an agreement's `entity` names its cell, where an order line's is `None`.

One difference is on purpose. In Python, a name that the deal's entity type does not have reads as `None`,
like a field never written. In protoBaseST, reading a fact is sending a message (`deal owner`), and an entity
read from the model answers only the names its entity type gives (and those its modules define, chapter M8);
any other message is an error (exercise 3). A misspelt end is then caught where it is written,
instead of reading as an empty answer.

## Exercises

The solutions are in
[`examples/model/03_relations_and_roles_exercises.st`](../../../examples/model/03_relations_and_roles_exercises.st),
which checks them. They start, as the examples do, with `view`, `order` (order 1) and `deal` (deal 1).

1. Lena Ruiz is the contact of some of Ann's deals. Which ones? Read the answer from her end of the link,
   without going through Ann.
2. Order 1 has a `contact`, and so does the deal it came from (`order opportunity`). Are they the same
   person? Is that guaranteed?
3. A colleague writes `deal ownr`. What happens, and how would the model have told them the right name?

**Solutions.**

<!-- example: examples/model/03_relations_and_roles_exercises.st -->
```smalltalk
"Exercise 1: Lena Ruiz's deals, read from her end."
lena := ((view extentOf: 'erp.Person') where: ((PBAttr named: 'name') eq: 'Lena Ruiz')) members first.
lesson check: 'exercise 1' is: (lena opportunities collect: [:each | each number]) asSortedCollection asArray equals: #(1 4).
```

1. Deals 1 and 4, both with Northgate Trading. `opportunities` on a person is the other end of the deal's
   `contact` (the Python class above declares it: `inverse="opportunities"`), so reading it from Lena's
   side needs no search through the deals.

<!-- example: examples/model/03_relations_and_roles_exercises.st -->
```smalltalk
"Exercise 2: two routes from order 1 to a person."
order contact name displayNl.
order opportunity contact name displayNl.
lesson check: 'exercise 2, the same person' is: order contact cell equals: order opportunity contact cell.
```

2. The same person, Lena Ruiz: the two cells are equal. It is not guaranteed. `contact` on an order and
   `contact` on a deal are two links, each with its own inverse (`orders` and `opportunities` on the
   person), and nothing in the model ties one to the other. They agree because the data was written so;
   an order whose contact differs from its deal's would be stored without complaint. A report that needs
   "the order's contact" should say which link it reads.

<!-- example: examples/model/03_relations_and_roles_exercises.st -->
```smalltalk
"Exercise 3: a name the model does not give is an error, and the model says so."
lesson check: 'exercise 3, the send fails' signals: MessageNotUnderstood containing: 'ownr' during: [deal ownr].
lesson check: 'exercise 3, the model names no such end' isTrue: ((view describe: 'erp.Opportunity') attributeNamed: 'ownr') isNil.
lesson check: 'exercise 3, the right name answers' is: deal owner login equals: 'ann'.
```

3. The send fails with `MessageNotUnderstood`, Smalltalk's error for a message an object does not answer,
   and the error names `ownr`. The entity type has no attribute or role of that name, so the description
   answers `nil` for it, and its list of attributes holds the right one, `owner`. The habit is to take
   names from the description, where they cannot be misspelt. (Python's `proto_db` would read `None` here,
   as for a field never written; the error is protoBaseST's choice, described above.)

## What this does not do

Each limit is listed, with why and what closes it, in [`not-done.md`](../../not-done.md#limits-of-the-model-track).

- **Running the programs needs Python.** The database is written by `proto_db` 2.0.0rc6, in Python;
  `examples/model/run_with_erp_database.sh` builds it and runs the programs, as for chapter M0; the track's
  [Running the programs](README.md#running-the-programs) says what to install
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **It only reads.** No program links, unlinks or adds a line; the links were written by `build_erp.py`, in
  Python. protoBaseST links and unlinks entities from Smalltalk (`link:role:to:`, `unlink:role:from:`) for a model
  whose rules it checks; some of the ERP model's rules are not checked yet, so its links are still written in Python
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **The agreement's period is not read.** The widget's agreement is valid from 2026-01-01 with no end; reading
  what holds at a given date is chapter M6's subject ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **Two links that state the same fact are not kept in step.** Exercise 2's two routes to a contact are two
  relations; the model shows them, and does not check that they agree. This is `proto_db`'s design
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **The order of an end that does not keep one is not defined.** Sort what you read from such an end, as
  example 2 sorts the widget's orders, before you compare it ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).

*For maintainers:* "reading the model" is phase 3 (protoBaseST 0.5.0) and "writing the model" phase 5 (0.7.0)
of the rc6 parity programme. From Smalltalk, `relate:with:` and `unrelate:with:` write a relationship since phase 5
Task 10 (decision P5-33); a role declared with `binding="version"`, as `erp.Quote`'s recipient, waits for Task 11.
Identified relationships are `proto_db`'s decision D108 and version-bound roles its `binding`
(`proto_db/semantic/entities.py`, its docstring section `Versions and navigation`, at `v2.0.0rc6`). A miss on
an entity raising `doesNotUnderstand:` is gate answer Q1 (spelling S3-A of
`docs/superpowers/plans/2026-12-20-phase3-semantic-read.md`), an explicit departure from P2-18. The module
`erp_pricing`, deal 4's two quotes and the price agreements in `build_erp.py`'s data are decision P3-7 (the
gadget's two, added for M5 and M6, decision P3-8).
