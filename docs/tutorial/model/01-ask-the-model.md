# M1. Ask the model

> **Status:** the programs of this chapter run, against a database Python wrote. Every answer the chapter
> states was computed by `proto_db`, in Python, on the database the programs read, and protoBaseST answers
> the same.

[Model track](README.md) · [Glossary](glossary.md) · concept page:
[Copies and drift](../../concepts/01-copies-and-drift.md) · previous: [M0, Why a model](00-why-a-model.md) ·
next: [M2, Things and kinds](02-things-and-kinds.md).

Programs: [examples/model/](../../../examples/model/README.md), the four files `01_ask_the_model_*.st`.

M0 said where the answer to a question about the business should come from. This chapter does it: it
opens the ERP database that Python wrote, takes one word of the business, and asks the database what the
word means, where that meaning comes from and for which part of the business it holds. No vocabulary is
needed first; you need to open a database and send it two messages. M0's "Reading the code" is the key to
the Smalltalk, and, as there, the figures are `proto_db`'s.

## The problem

The ERP has two business units, Retail and Wholesale, the parts of the company that sell on their own,
and three customer companies: a plain company, a key account (a customer with an account manager of its
own) and a distributor (a company that resells what it buys). A new analyst is asked
a plain question: *what were Northgate Trading's sales in the Retail unit?* She opens the code. An order
has a field `total`, the sum of its lines, and Northgate has two Retail orders: one of 527.50, active and
invoiced, and one of 240.00, on hold for credit. She adds them: 767.50.

The head of Retail reads the figure and says it is wrong. In Retail, sales are what the unit has
invoiced; the order on hold was never invoiced, so Retail's sales for Northgate are 527.50. The head of
Wholesale, asked the same question about his unit, counts the orders he books, invoiced or not. Both are
right about their own unit. The word "sales" means one thing in one unit and another in the other, and
the field she read says neither: `total` is computed correctly, and nothing about it says whether it is
"sales". (Each unit's own record also says what it counts, in a field `sales_basis` that holds `orders`
or `invoices`; exercise 2 asks it. That is a second record of the same choice, and the chapter comes back
to it at the end.)

So where does the analyst look? The code tells her how a figure is computed, not what the business calls
it. A wiki page may say, if someone wrote it and kept it up to date. A colleague may know, if she finds
the right one. Each is a place where the meaning might have been copied, which is M0's problem again.

**The idea, in plain words.** The database that holds the orders also holds what the business's words
mean, written in words and attached to the field they are about. A meaning can hold for one part of the
business only: Retail's sense of "sales" is stored with the condition "for the Retail unit", and
Wholesale's with "for the Wholesale unit". Each meaning also records who stated it. Before reading the
code, you ask the database, as in a Smalltalk image you would read a class comment, or in Python a
docstring, before reading the methods. The answer is the same for a Smalltalk program, a Python service
or a person, because they all read it from the same place.

**Its name.** What a business term means, written in words and kept in the database, is its
[**definition**](glossary.md). The condition under which a definition holds, such as the business unit,
is its [**qualifier**](glossary.md). To ask the database what a term means, where it comes from and for
which part of the business each meaning holds is to [**describe**](glossary.md) it. Where a definition
comes from is its [**provenance**](glossary.md), a list of its sources. A source is either a
[**module**](glossary.md), a named part of the model such as sales, written as code (here, one of
`proto_db`'s Python files) and installed into the database, which brought the field; or the record of a
meaning someone stated for it later, with who stated it, when and in which review. A question asked of
the data itself, such as "the orders of this company", is a [**query**](glossary.md).

**For a Smalltalker.** `describe:` is close to inspecting a class and reading its comment; the
provenance is close to the author and timestamp of a method. The difference is where the answer lives:
not in your image, but in the database, where a program in any language finds it.

## Examples

The three programs, and the solutions of the exercises, read the database M0 read:
[`examples/model/build_erp.py`](../../../examples/model/README.md) writes it with `proto_db` 2.0.0rc6, and
the data is the same at every build. Its last commit (a group of writes stored at once, as M0 said) was
made in the name of a glossary review, a meeting where the sales team agreed what its words mean;
`build_erp.py` records that name with the commit. That commit wrote down what "sales" means in each
business unit and what each code of an order's state means; those are the meanings asked for here. The
programs take the database's directory from the environment variable `PROTOBASEST_MODEL_ERP`;
[examples/model/README.md](../../../examples/model/README.md) says how to build it. They read only, and
commit nothing.

Every program starts as M0's do:

<!-- example: examples/model/01_ask_the_model_1_simple.st -->
```smalltalk
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
```

`db history first` is the database as it stands now, and `model` asks it for its model. `describe:`
answers a description, an object that says what a kind of thing is: `meaning` answers it in words,
`provenance` says where it comes from, and `notes` holds the meanings of the codes its data uses.
`attributeNamed: 'total'` answers the same for one of its fields, as an object of its own with its
`meaning` and its `provenance`; it answers nothing (`nil`, Python's `None`) when the kind has no field
of that name. M0 read the rule of a field with `ast` in the same way. What the description does not
answer by name, such as the values a field may take, is read with `at:` under the key Python's
`proto_db` uses. `asDictionary` answers the whole description
as data, Dictionaries, Arrays and Strings, with the same keys and content as `proto_db`'s answer to the
same question. The other questions to the model answer such data directly, read with `at:`.
`lesson check: 'what' is: actual equals: expected` is the tutorial's assertion, as in M0.

### 1. Simple: what a word names, and what it means

<!-- example: examples/model/01_ask_the_model_1_simple.st -->
```smalltalk
"Which kind of thing does the word 'sales' name?"
found := view entitiesMatching: 'sales'.
lesson check: 'one kind answers to the word' is: (found collect: [:each | each at: 'type_name']) equals: #('erp.SalesOrder').

"What it means, and where it comes from."
order := view describe: 'erp.SalesOrder'.
order meaning displayNl.
lesson check: 'its meaning is stored' is: order meaning equals: 'An order of a customer company, for one business unit'.
lesson check: 'it comes from the sales module' is: order provenance equals: #('erp_sales').
```

`entitiesMatching:` looks the word up among the kinds of thing the database describes, in their names,
labels, other names and meanings, and finds one: `erp.SalesOrder`, the sales order. `describe:` then
answers what a sales order is, "An order of a customer company, for one business unit", and its
provenance: the module `erp_sales` brought it. The same answer holds the meanings of codes the data
uses:

<!-- example: examples/model/01_ask_the_model_1_simple.st -->
```smalltalk
"What the code H of an order's state means."
codes := order notes.
held := ((codes at: 'erp.SalesOrder.state=H') at: 'value_meaning') at: 'en'.
held displayNl.
lesson check: 'the code H is explained' is: held equals: 'On hold for credit'.
```

An order's state is stored as one letter. Nothing in the data says what `H` stands for; the database
does: "On hold for credit". Every program that shows an order's state can ask instead of keeping its own
table of codes.

### 2. Realistic: one word, two meanings, and one query

The analyst's question, asked of the database. First, the field `total` without saying which unit is
asking, then once for each unit:

<!-- example: examples/model/01_ask_the_model_2_realistic.st -->
```smalltalk
"Asked without saying whose sales, an order's total has no single meaning."
plain := (view describe: 'erp.SalesOrder') attributeNamed: 'total'.
lesson check: 'no meaning without a business unit' isTrue: plain meaning isNil.

"Asked for one business unit, it has that unit's."
totalFor := [:unit | (view describe: 'erp.SalesOrder' qualifiers: {'business_unit' -> unit} asDictionary) attributeNamed: 'total'].
retail := totalFor value: 'Retail'.
wholesale := totalFor value: 'Wholesale'.
retail meaning displayNl.
wholesale meaning displayNl.
lesson check: 'Retail counts its invoices' is: retail meaning equals: 'The amount of the order. Not the Retail unit''s revenue: Retail counts as its sales the amount of the invoices it issues (erp.Invoice.amount)'.
lesson check: 'Wholesale counts the orders it books' isTrue: (wholesale meaning includesSubstring: 'the total of the orders it books').
```

Asked plainly, the database gives `total` no meaning in words (`meaning` answers nothing, `nil`): it holds two, and
it will not pick one for you. `describe: ... qualifiers:` says whose question it is, here the business unit: the qualifier
`{'business_unit' -> unit} asDictionary` is a dictionary from `business_unit` to the unit's name, and the
answer then carries that unit's definition. For Retail: "The amount of the order. Not the Retail unit's
revenue: Retail counts as its sales the amount of the invoices it issues". For Wholesale: "the Wholesale
unit counts as its sales (revenue) the total of the orders it books". This is which part of the business
uses the word, and how: each unit uses "sales" in its own sense, and the database keeps both.

Where Retail's definition comes from, and who stated it:

<!-- example: examples/model/01_ask_the_model_2_realistic.st -->
```smalltalk
"Where Retail's definition comes from, and who stated it."
origin := retail provenance.
origin printNl.
lesson check: 'the field comes from the sales module' is: origin first equals: 'erp_sales'.
stated := (view statementsAbout: 'erp.SalesOrder.total' kind: 'definition') detect: [:each | (each at: 'id') = origin last].
((stated at: 'attribution') at: 'agent') displayNl.
lesson check: 'its meaning was stated by the sales glossary' is: ((stated at: 'attribution') at: 'agent') equals: 'sales-glossary'.
```

The provenance is a list of sources: first the modules, then the records of meanings stated later. Here
it has two. The first, `erp_sales`, is the module, one of `proto_db`'s Python files, whose code declared
the field `total` and how it is kept (the sum of the order's lines); installing the module stored that in
the database, and reading `total` does not run the module's code. The second, an identifier beginning
`stmt#`, is the record of the meaning stated for Retail, written straight into the database by the
glossary review; no code holds it. `statementsAbout:kind:` reads that record (`kind: 'definition'` names
the kind of record, a definition, not a kind of thing), and its `attribution` says who stated it:
`sales-glossary`. Other provenances have other shapes: `erp.SalesOrder` itself has only its module,
`#('erp_sales')` in example 1, and exercise 3 meets one with only a record. The identifier differs from
one build of the database to the next, so the program finds the record through the provenance, never by
writing the identifier down.

Now one query, to see the two meanings give two figures. The program does not write the company's name
into the program; it takes the one company the catalog lists of the kind `erp.Company`:

<!-- example: examples/model/01_ask_the_model_2_realistic.st -->
```smalltalk
"One query: the orders of the customer company the catalog lists."
companies := (view entities detect: [:each | (each at: 'type_name') = 'erp.Company']) at: 'cells'.
lesson check: 'one company of exactly that kind' is: companies size equals: 1.
company := companies first.
orders := ((view from: company via: 'orders') orderBy: 'number') members.
lesson check: 'the company has orders 1 to 4' is: (orders collect: [:each | each number]) equals: #(1 2 3 4).

"Its Retail sales, read as Retail defines them, against the sum of the order totals."
retailOrders := orders select: [:each | each business_unit name = 'Retail'].
ordered := retailOrders inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each total].
invoiced := retailOrders inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: (each invoices inject: 0 into: [:subtotal :invoice | PBDecimalMath exactAdd: subtotal to: invoice amount])].
held := retailOrders detect: [:each | each state = 'H'].
lesson check: 'Retail''s sales leave out the order on hold' is: invoiced equals: (PBDecimalMath exactSubtract: held total from: ordered).
```

`view entities` lists every kind of thing the catalog describes, each with its meaning and the names under
which the things of that kind are stored (M2 explains these names). The list for `erp.Company` names only
the things whose kind is exactly `erp.Company`. The other two customers are a key account and a
distributor: kinds the database declares as special cases of a company (their `describe:` answer lists
`erp.Company` under `supertypes`), so they are companies too, but they are listed under their own kinds.
How one kind builds on another comes in a later chapter. So the list holds one name, Northgate Trading's,
and `companies size equals: 1` checks that it holds exactly one before the program takes it. `from:via:`
asks for what is linked to it under `orders`; `orderBy:` sorts the answer; `members` reads each order,
whose fields are then read by their names in the catalog (`number`, `state`, `total`, `business_unit`,
`invoices`). Northgate has orders 1 to 4; two of them are Retail's. Their totals add up to 767.50, the
analyst's figure. Read as Retail defines its sales, the amount of the invoices, they are 527.50: the order
on hold, 240.00, was never invoiced. The program prints both figures as `proto_db` does, `767.50` and
`527.50`. Totals and amounts are decimals, which protoST's `Decimal` cannot add, so the program adds and
subtracts them with `PBDecimalMath` (chapter [M0](00-why-a-model.md) shows the idiom).

### 3. At an edge: a term the database does not name

<!-- example: examples/model/01_ask_the_model_3_edge.st -->
```smalltalk
"A term the catalog does not name: nothing answers to it, and describe: refuses it."
lesson check: 'no kind answers to advertising' isTrue: (view entitiesMatching: 'advertising') isEmpty.
refusal := lesson check: 'describe: refuses the term' signals: PBValidationError containing: 'The semantic catalog describes no type ''advertising spend''; it describes [' during: [view describe: 'advertising spend'].
refusal displayNl.

"A word inside a definition is not a kind: 'revenue' is in Retail's definition of an order's total."
lesson check: 'no kind answers to revenue' isTrue: (view entitiesMatching: 'revenue') isEmpty.
retail := (view describe: 'erp.SalesOrder' qualifiers: {'business_unit' -> 'Retail'} asDictionary) attributeNamed: 'total'.
lesson check: 'the word is in a definition' isTrue: (retail meaning includesSubstring: 'revenue').
```

Somebody asks for "advertising spend". The ERP keeps no such thing, and the database says so: no kind
answers to the word, and `describe:` refuses the name with a `PBValidationError`, as Python's `describe`
raises `ProtoValidationError`: "The semantic catalog describes no type 'advertising spend'; it describes
[...]", followed by the list of what it does describe. It does not guess a near match. A refusal is an
answer too: the business has not defined the term, and a program, a report or an assistant that needs it
should not invent one.

The second half is subtler. "Revenue" appears in Retail's definition of an order's total, yet no kind
answers to it: `entitiesMatching:` searches the kinds of thing the database describes, not every word of
every definition. To find what a word means, look it up; when nothing answers, read the definitions of
the kinds closest to it, as example 2 did, rather than conclude that the word means nothing. Asked what
revenue is, the honest answer is still that the model does not define it: no kind and no figure is
named so. The two definitions that use the word say how each unit uses it, and that is worth giving with
the answer; it is not a definition of revenue.

## Ask the model

The question a person or an assistant asks: **"What were Northgate Trading's sales in the Retail unit,
and what does 'sales' mean there?"**

The answer comes from the model. In Retail, sales are the amount of the invoices the unit issues, not
the total of its orders (example 2); the definition comes from the module `erp_sales`, which brought the
field, and from a meaning stated by `sales-glossary` in a glossary review. Read that way, Northgate's
Retail sales are 527.50, and the 767.50 of the order totals includes an order on hold that was never
invoiced. The analyst asked the database before reading the code, and the database answered what the
code could not. The definition you read lives in the database and changes there, not in the code.

## The copy that drifts

The tempting way is to write the meaning down where it is needed. A developer adds a comment above
`total`, "the sales of the order", and a method `retailSales` that adds the order totals. The report team
copies the rule into its SQL. A wiki page gets a glossary entry. Each copy is short and each looks
right, because each was written by someone who knew one unit's meaning.

What goes wrong is the analyst's 767.50. The comment and the method hold Wholesale's meaning and are used
for Retail; nothing in them says that they apply to one unit only. When either unit changes what it
counts, say Wholesale decides that an order on hold is not yet booked, the comment, the method, the SQL
and the wiki stay as they were, and each keeps giving a figure that looks plausible. Nobody can say which
one is right, because none of them says who decided its meaning or when.

The model prevents it by keeping the meaning with the field: one definition for each unit, each with its
provenance, in the database the programs already read. A program asks `describe:` for the unit it serves
instead of copying a comment; a report asks the same; a change is made once, in the database, with who
made it, and the next reader sees it.

## Where Python sees the same thing

The meanings asked for in this chapter are not written by protoBaseST, and not invented for it: they are
`proto_db`'s own. `build_erp.py` imports them, unchanged, from `proto_db`'s file
`docs/kit/semantic/erp_experiment.py` at the tag `v2.0.0rc6` (the release of `proto_db` this track is
checked against). Its last commit records them as accepted, agreed and in force, in the name of a
glossary review of its own, with the same name and activity as `proto_db`'s `GLOSSARY` on the first line:

<!-- python: docs/kit/semantic/erp_experiment.py -->
```python
GLOSSARY = {"agent": "sales-glossary", "activity": "glossary review"}
#: The statements the build accepts: (kind, subject, value, qualifiers).
STATEMENTS = (
    ("definition", "erp.SalesOrder.total",
     {"en": "The amount of the order. Not the Retail unit's revenue: Retail counts as its sales the amount of the "
            "invoices it issues (erp.Invoice.amount)"}, {"business_unit": RETAIL}),
    ("definition", "erp.SalesOrder.total",
     {"en": "The amount of the order: the Wholesale unit counts as its sales (revenue) the total of the orders it "
            "books, erp.BusinessUnit.booked_sales"}, {"business_unit": WHOLESALE}),
    ("defined_concept", "erp.BusinessUnit.booked_sales", ["sum", "orders", ["attr", "total"], ["!=", ["attr", "state"],
                                                                                            ["const", "X"]]], None),
    ("value_meaning", "erp.SalesOrder.state=A", {"en": "Active: accepted and being fulfilled"}, None),
    ("value_meaning", "erp.SalesOrder.state=H", {"en": "On hold for credit"}, None),
    ("value_meaning", "erp.SalesOrder.state=X", {"en": "Cancelled"}, None),
    ("value_meaning", "erp.SalesOrder.state=C", {"en": "Closed: fulfilled and invoiced"}, None),
)
```

Each line names what kind of meaning it is, what it is about, the meaning itself, and its qualifier, the
unit it applies to (`None` for every unit; `RETAIL` and `WHOLESALE` stand for `"Retail"` and
`"Wholesale"`). There are three kinds here: `definition`, a meaning in words; `defined_concept`, a
figure given by an expression, nested lists in the form M0 showed for the pipeline; and
`value_meaning`, what one code of a field stands for. The first two
are the two definitions example 2 read; the last four are the meanings of the state codes example 1 read;
the third defines the booked sales of every business unit, which Wholesale's definition points to and
exercise 3 asks about. In Python the analyst's question is
`semantic(snapshot).describe("erp.SalesOrder", qualifiers={"business_unit": "Retail"})`, and its answer
carries the same Retail definition and the same provenance as `describe: ... qualifiers:` in example 2:
one database, two languages, one answer.

## Exercises

The solutions are in
[`examples/model/01_ask_the_model_exercises.st`](../../../examples/model/01_ask_the_model_exercises.st),
which checks them.

1. An order's state can be `C`. Ask the database what that means.
2. Which business unit counts its invoices as its sales? Answer with a query over the business units, not
   by reading the definitions.
3. Wholesale's definition points at `erp.BusinessUnit.booked_sales`. Ask the database where it comes from
   and what it leaves out, then check its figure for the Wholesale unit.

**Solutions.**

<!-- example: examples/model/01_ask_the_model_exercises.st -->
```smalltalk
"Exercise 1: what the code C of an order's state means."
closed := ((view describe: 'erp.SalesOrder') notes at: 'erp.SalesOrder.state=C') at: 'value_meaning'.
lesson check: 'exercise 1' is: (closed at: 'en') equals: 'Closed: fulfilled and invoiced'.
```

1. "Closed: fulfilled and invoiced", read from the database, as example 1 read `H`.

<!-- example: examples/model/01_ask_the_model_exercises.st -->
```smalltalk
"Exercise 2: which business unit counts its invoices as its sales, asked as a query."
units := ((view extentOf: 'erp.BusinessUnit') where: ((PBAttr named: 'sales_basis') eq: 'invoices')) members.
lesson check: 'exercise 2' is: (units collect: [:each | each name]) equals: #('Retail').
```

2. Retail. Each business unit records what it counts as its sales in its field `sales_basis`, `orders` or
   `invoices`; the query asks for every unit whose `sales_basis` is `invoices`. `extentOf:` starts from
   every business unit, `where:` keeps those that match, and the condition is built with `PBAttr` and
   `eq:`, not with `=`. The answer agrees with the definition example 2 read, today. But `sales_basis` and
   Retail's definition are two records of one choice, a field of data and a meaning in words, and nothing
   in the database ties one to the other: change one and the other stays as it was. Here the model itself
   holds a copy that can drift; [What this does not do](#what-this-does-not-do) says so.

<!-- example: examples/model/01_ask_the_model_exercises.st -->
```smalltalk
"Exercise 3: Wholesale's sales as Wholesale defines them, the orders it books."
unit := view describe: 'erp.BusinessUnit'.
booked := unit attributeNamed: 'booked_sales'.
(booked at: 'expression') printNl.
lesson check: 'exercise 3, it comes from no module' isTrue: (booked provenance first beginsWith: 'stmt#').
wholesale := ((view extentOf: 'erp.BusinessUnit') where: ((PBAttr named: 'name') eq: 'Wholesale')) members first.
allOrders := (view from: wholesale via: 'orders') members.
kept := allOrders reject: [:each | each state = 'X'].
lesson check: 'exercise 3, a cancelled order is not booked' is: wholesale booked_sales equals: (kept inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each total]).
```

3. Its provenance names no module: only the record the glossary review accepted, an identifier beginning
   `stmt#`. No module's code computes booked sales: the glossary review stored an expression, and
   whoever reads the figure works it out from that stored expression at each read (`proto_db`'s evaluator
   in Python; protoBaseST's in Smalltalk, which reads the same stored expression), so both languages compute it from the same rule. The rule
   it answers sums the total of the unit's orders and leaves out those in state `X`, cancelled. For
   Wholesale that is 12680.00, against 13560.00 for every Wholesale order: the 880.00 of Northgate's
   cancelled order is not booked.

## What this does not do

- **Running the programs needs Python.** The database is written by `proto_db` 2.0.0rc6, in Python;
  `examples/model/run_with_erp_database.sh` builds it and runs the programs, as for chapter M0. The refusal
  of example 3 is `proto_db`'s text, word for word; the program checks its beginning, and the list of
  kinds after it is the one the catalog holds.
- **It only reads.** No program here states or changes a meaning. How a change of meaning is read
  afterwards comes in chapter M6; how a meaning is changed, who may change it and how the change is recorded
  come in later chapters, once protoBaseST writes the model.
- **The look-up is not a search of every word.** `entitiesMatching:` searches the kinds of thing the
  database describes, by name, label, other names and meaning (example 3). It does not read every
  definition, and it does not guess.
- **"Who uses it" is shown in one sense only:** which business unit uses which meaning. The programs and
  reports that read a term are not listed. The database can also hold questions saved against a kind,
  which programs and assistants reuse; this database holds none, and they belong to later chapters.
- **Who stated a meaning is declared, not authenticated.** `sales-glossary` is the name the writer gave;
  the database records it and does not check it, by a decision recorded in `proto_db`'s own design log.
- **A definition in words is not checked against the data or the code.** Retail's definition is text
  for people. Nothing compares it with how `total` is kept, with the field `sales_basis` that records the
  same choice as data (exercise 2), or with the code of a program that reads the orders. The model gives
  one place to read a meaning and to change it, with who stated it; it does not prove that the words are
  true to the behaviour. A program that ignores the definition and keeps its own still drifts; the model
  only makes the drift detectable, because there is one definition to compare against (the concept
  guide's [last page](../../concepts/06-one-truth-many-consumers.md) says the same).

*For maintainers:* "reading the model" and "reading the past" are phase 3 (protoBaseST 0.5.0) and
"writing the model" phase 5 (0.7.0) of the rc6 parity programme; the read calls are those of
`docs/superpowers/specs/2026-12-18-read-api-sketch.md`. A "recent `proto_db`" is 2.0.0rc5 or later. A
declared, unauthenticated writer is `proto_db`'s decision D75.
