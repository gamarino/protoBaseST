# M4. What is computed

> **Status:** the programs of this chapter run, against databases Python wrote. Every answer the chapter
> states was computed by `proto_db`, in Python, on the database the programs read, and protoBaseST answers
> the same.

[Model track](README.md) · [Glossary](glossary.md) · previous:
[M3, Relations and roles](03-relations-and-roles.md) · next: [M5, Asking well](05-asking-well.md).

Programs: [examples/model/](../../../examples/model/README.md), the four files `04_what_is_computed_*.st`.
New to Smalltalk? Read [Reading the Smalltalk of the model track](reading-smalltalk.md) first.

M0 met a figure nobody stored by hand: Ann's pipeline, kept by the database from a rule the model declares on
the user, over her deals. This chapter looks at such figures closely. Some are worked out each time they are read, from other
facts; some are sums the database keeps up to date as the facts they add up change. Both have their rule in
the database, as data, so every program works them out the same way, and the chapter ends where that stops:
a rule written as Python code, which only Python can run.

## The problem

Ann's deal 1 is 12000 at a chance of winning of 0.5. Three places in the company need its expected value,
the amount weighted by the chance. The dashboard multiplies the two in its own code, with binary
floating-point numbers. The monthly report has a formula in a spreadsheet, rounded to whole units. The
assistant was told in its instructions to "weight each deal by its probability". Three copies of one rule;
each agrees with the others until someone changes one of them, or until a figure that should be exact to the
cent is not.

Order totals have the opposite problem. A Smalltalk program keeps each order's total in an instance
variable, adding a line's amount when it adds the line. The import script that loads old orders does not
know about it, and neither does the correction made by hand to a line's quantity. Each leaves a total that
no longer matches its lines, and nothing says so.

**The idea, in plain words.** A figure that follows from other facts is not written down by anyone: its rule
is, once, in the database, next to the facts it reads. When the figure is cheap to work out, it is worked
out each time it is read, from the facts as they are at that moment. When it is a sum over many things, the
database keeps it, and every change to what it adds up moves it, in the same commit, whichever program made
the change. Either way the rule is data, in a small language of attribute names, constants and arithmetic
that any program can follow, so the dashboard, the report, the assistant and a Smalltalk program all get the
same figure, exact to the digit.

**Its name.** A figure worked out from other facts when it is read is a [**computed
value**](glossary.md); `expected` is one. A sum (or a count) over a relation that the database keeps up to
date is a [**maintained aggregate**](glossary.md); an order's `total` and a user's `pipeline` are two. Both
are attributes of their entity type, read like any other.

**For a Smalltalker.** A computed value is the method `expected ^ amount * probability`, and a maintained
aggregate is the instance variable you update in every method that changes a line. The difference is where
they live. The method is code in one image; the computed value's rule is data in the database, which Python,
an assistant and a report read and run. The instance variable is updated by your methods only; the
maintained aggregate is updated by the database, for every writer, and no program can set it. No method is
stored in the database: what is stored is a small expression, not Smalltalk or Python.

## Examples

The programs read the ERP database of the earlier chapters, written by
[`examples/model/build_erp.py`](../../../examples/model/README.md) with `proto_db` 2.0.0rc6, from the
directory in `PROTOBASEST_MODEL_ERP`, and they read only; example 3 also reads a second, small database,
introduced there. They find a deal or an order by its number, as M3 did. The figures are decimals, exact
numbers with the digits they were written with; a program compares a figure by its printed digits,
`printString`, which print as Python prints the same decimal (`'527.50'`, never `'527.5'`).

### 1. Simple: a figure worked out when it is read

<!-- example: examples/model/04_what_is_computed_1_simple.st -->
```smalltalk
"Deal 1's expected value, read like any other fact."
deal := ((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1)) members first.
deal expected displayNl.
lesson check: 'deal 1 is expected to bring 6000.0' is: deal expected printString equals: '6000.0'.
lesson check: 'nothing of it is kept on the deal' is: (deal record hasDefinedAttr: 'expected') equals: false.
```

`deal expected` reads like `deal title`, and answers 6000.0: 12000 times 0.5, exactly, with the one decimal
place the product of the two carries. Nothing of it is kept on the deal: `record` is the deal's stored record
(M2), and `hasDefinedAttr:` asks whether it holds a name; it holds no `expected`. The figure is worked out
at the read.

<!-- example: examples/model/04_what_is_computed_1_simple.st -->
```smalltalk
"What the database says about it: a meaning, and a rule kept as data."
expected := (view describe: 'erp.Opportunity') attributeNamed: 'expected'.
expected meaning displayNl.
lesson check: 'it is worked out when read' is: expected kind equals: 'computed'.
lesson check: 'its rule: amount times probability' is: expected ast equals: #('*' #('attr' 'amount') #('attr' 'probability')).
```

The description says what the figure means, "The amount weighted by the chance of winning", and how it is
obtained. Its `kind` answers `computed`: the sort of attribute, worked out when read (this is the
description's word, not a kind of thing in the sense of these chapters). `ast` is its rule, as M0 read the
pipeline's: nested arrays, operation first, `*` of the attribute `amount` and the attribute `probability`.
Written as text in the rule language, the rule is `amount * probability`, as the Python module declares it
(see "Where Python sees the same thing"); the database keeps it as this tree, which is easier for a program
to walk than the text.

<!-- example: examples/model/04_what_is_computed_1_simple.st -->
```smalltalk
"Deal 4 stores no probability: the rule works with the model's default."
deal4 := ((view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 4)) members first.
lesson check: 'deal 4 stores no probability' is: (deal4 record hasDefinedAttr: 'probability') equals: false.
lesson check: 'and is expected to bring 5000 times 0.1' is: deal4 expected printString equals: '500.0'.
```

Deal 4 was written without a chance of winning (M2's first exercise). The rule reads `probability` as any
program does, so it gets the default the model states, 0.1, and deal 4's expected value is 500.0. If the
model's default changed, deal 4's expected value would change with it, with no write to the deal.

### 2. Realistic: a sum the database keeps

<!-- example: examples/model/04_what_is_computed_2_realistic.st -->
```smalltalk
"Order 1's total, kept on the order."
order := ((view extentOf: 'erp.SalesOrder') where: ((PBAttr named: 'number') eq: 1)) members first.
order total displayNl.
lesson check: 'order 1''s total' is: order total printString equals: '527.50'.
lesson check: 'it is kept on the order' isTrue: (order record hasDefinedAttr: 'total').
total := (view describe: 'erp.SalesOrder') attributeNamed: 'total'.
lesson check: 'kept up to date by the database' is: total kind equals: 'computed_stored'.
lesson check: 'the sum of its lines'' amounts' is: total ast equals: #('sum' 'lines' #('attr' 'amount')).
```

Order 1's total, 527.50, is kept on the order: its stored record holds `total`. The description calls it
`computed_stored`, computed and kept, and its rule is `sum` over the role `lines` (M3) of each line's `amount`.
The database moves the kept figure whenever a line is added or removed, in the commit that makes the
change (a line is never changed in place: M3 showed that a correction removes it and adds another); reading
it costs one read of the order, however many lines it has.

<!-- example: examples/model/04_what_is_computed_2_realistic.st -->
```smalltalk
"Each line's amount is worked out when read, and kept nowhere."
lesson check: 'the lines'' amounts' is: (order lines collect: [:line | line amount printString]) asArray equals: #('400.00' '127.50').
lesson check: 'a line keeps no amount' is: (order lines first record hasDefinedAttr: 'amount') equals: false.
```

What the total adds up is itself a computed value: a line's `amount` is its quantity times its agreed price,
ten gadgets at 40.00 and five gizmos at 25.50, 400.00 and 127.50, worked out when read and kept nowhere.

<!-- example: examples/model/04_what_is_computed_2_realistic.st -->
```smalltalk
"Ask the database to add the lines up: the answer is the kept total."
sum := ((view from: order via: 'lines') aggregate: (PBAggregate sum: (PBAttr named: 'amount'))) answer rows first at: 'sum'.
lesson check: 'the kept total is the sum of the lines' is: sum printString equals: order total printString.
```

The program asks the database to add the lines up now, and compares. `view from: order via: 'lines'` is
the [query](glossary.md) M1 met: the members of order 1's end `lines`. `aggregate:` turns it into a question
for one figure, and `PBAggregate sum: (PBAttr named: 'amount')` says which: the sum of each line's `amount`. A
question holds one such figure; two figures are two questions. `answer` is the whole answer, `rows` its
rows, and the one row holds the sum under the name of the operation, `'sum'`: 527.50, the kept total. The
database does the addition, so the program never adds decimals itself. The checks compare the printed
digits (`printString`): 527.50 is the figure, to the cent.

<!-- example: examples/model/04_what_is_computed_2_realistic.st -->
```smalltalk
"The invoice states the figure that was billed: a copy, made on purpose."
lesson check: 'the invoice billed the total' is: order invoices first amount printString equals: '527.50'.
```

Order 1's invoice, 1001, states 527.50 too. That is a copy, and a deliberate one: an invoice says what was
billed on the day it was issued, and must not move if a line of the order is corrected later. Its meaning in
the model, "The amount billed", says so. A copy is a problem when it poses as the source of a figure, not when
it records what a figure was.

### 3. At an edge: exact to the last digit, and a rule only Python can run

The rule language does arithmetic on whole numbers and decimals only, and exactly. Adding and multiplying
keep every digit. A division that never ends is cut at 28 significant digits, rounding a final 5 to the
even neighbour, the same in every language. The program asks the database for sums whose terms divide,
with a small block, `sumOf`, that takes a question and a term and answers the sum; `sumOf value: lines
value: term` calls it with two arguments, as Python's `sum_of(lines, term)` would (the
[Smalltalk page](reading-smalltalk.md) explains blocks). A term such as
`(PBAttr named: 'amount') / 3` is not a division done by the program. `PBAttr named: 'amount'` names a fact
without reading it, and `/` sent to it builds a larger rule, "a line's amount divided by 3", which the
database works out for each line. Sent to a number, `/` is the language's own division.

<!-- example: examples/model/04_what_is_computed_3_edge.st -->
```smalltalk
"A sum the database works out, of a term that divides."
sumOf := [:question :term | (question aggregate: (PBAggregate sum: term)) answer rows first at: 'sum'].
lines := view from: order via: 'lines'.
dealOne := (view extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1).

"A third of each line of order 1, added up: each division is cut at 28 significant digits."
third := sumOf value: lines value: (PBAttr named: 'amount') / 3.
third displayNl.
lesson check: 'a third of each line, to 28 digits' is: third printString equals: '175.8333333333333333333333333'.
```

A third of 400.00 is 133.3333333333333333333333333, 28 digits; a third of 127.50 is 42.50, exactly; their sum,
175.8333333333333333333333333, keeps every digit of both. A binary floating-point number would answer
something close to it, and a different language could answer something else close to it; the rule language
answers this, everywhere. The check compares the printed digits, `printString`, because two decimals that
are equal as numbers can still differ in their digits: 527.5 and 527.50 are the same amount, written with a
different number of decimal places, and the chapter's figures are about the digits too.

<!-- example: examples/model/04_what_is_computed_3_edge.st -->
```smalltalk
"One whole number over another is a decimal, not a whole number and not a float."
third := sumOf value: dealOne value: (PBAttr named: 'number') / 3.
lesson check: 'deal 1''s number over 3 is a decimal' isTrue: (third isKindOf: Decimal).
lesson check: 'cut at 28 digits' is: third printString equals: '0.3333333333333333333333333333'.
lesson check: 'a division by zero is refused' signals: PBValidationError containing: 'division by zero' during: [sumOf value: lines value: (PBAttr named: 'amount') / 0].
```

A deal's number means nothing divided; it is used here only because it is the one whole number a deal holds,
and the question is what one whole number over another answers. Deal 1's number is the whole number 1, and 1
divided by 3 is the decimal 0.3333333333333333333333333333,
not 0 as a whole-number division would answer, and not a float. The program asks for a sum over the one deal
because a question returns attributes by name only, never a calculation of them: a sum is the way to have
the database work a term out. A division by zero is refused, never answered with an infinity or a zero that
would then pass for a figure.

The second edge is who can run a rule. Every rule seen so far is written in the rule language, so any
program works it out:

<!-- example: examples/model/04_what_is_computed_3_edge.st -->
```smalltalk
"Every computed figure of this database is a rule kept as data: any program can work it out."
computed := {'erp.Opportunity' -> 'expected'. 'erp.OrderLine' -> 'amount'. 'erp.SalesOrder' -> 'total'. 'erp.User' -> 'pipeline'}.
lesson check: 'each one holds its rule' isTrue: (computed allSatisfy: [:each | ((view describe: each key) attributeNamed: each value) ast notNil]).
```

`computed` pairs each entity type with the name of its computed figure (`'k' -> v`, a pair); the check asks
each description for its rule, and all four have one.

`proto_db` also lets a Python module write a computed value as Python code, a function: the database then
records that the figure exists, what it means and that it is written in Python, and stores no rule, because
the code is not data. Python programs that load the module run the function; any other program can see that
it cannot. The ERP database holds no such figure, so the program opens a second, small database, written by
[`examples/model/build_python_rule.py`](../../../examples/model/README.md), whose module `erp_python_rule`
adds to the deal `python_expected`: the same rule as `expected`, amount times probability, written as a
Python function. A database names its modules and each language supplies their code (the last
[concept page](../../concepts/07-modules-and-extension.md) says why), so every program starts by loading the
Smalltalk code of the modules its database lists, with one `Import from:` line each; for the ERP database
these are `erp_model`, `erp_sales`, `erp_unknown` and `erp_pricing`. This program also loads the Smalltalk
code of `erp_python_rule`, which declares the figure and has no rule for it, and finds the database in
`PROTOBASEST_MODEL_PYTHON_RULE`.

<!-- example: examples/model/04_what_is_computed_3_edge.st -->
```smalltalk
"Another database, whose module adds a figure written as a Python function: described, never worked out here."
ruleDb := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_PYTHON_RULE'))) openDatabase: 'erp'.
ruleView := (ruleDb snapshotAt: ruleDb history first) model.
python := (ruleView describe: 'erp.Opportunity') attributeNamed: 'python_expected'.
python meaning displayNl.
lesson check: 'it is written in Python' is: (python at: 'languages') equals: #('python').
lesson check: 'and holds no rule to follow' isTrue: python ast isNil.
ruleDeal := (ruleView extentOf: 'erp.Opportunity') members first.
lesson check: 'the rule kept as data still works' is: ruleDeal expected printString equals: '6000.0'.
lesson check: 'the Python figure is refused, naming Python' signals: PBNotSupportedError containing: 'is defined in Python; protoBaseST does not evaluate Python' during: [ruleDeal python_expected].
lesson check: 'the refusal names the figure' signals: PBNotSupportedError containing: '''python_expected''' during: [ruleDeal python_expected].
```

`describe:` shows the figure like any other, with its meaning, "The amount weighted by the chance of
winning, computed by a Python function", and says where it is defined: `languages` is `python`, and there is
no `ast`. The deal's `expected`, a rule kept as data, still reads 6000.0 in this database. Reading
`python_expected` is refused with `PBNotSupportedError`, and the message says which figure and why: "The
computed attribute 'python_expected' of 'erp.Opportunity' is defined in Python; protoBaseST does not
evaluate Python". In Python the same read answers 6000.0. The refusal is the same whether the figure is
read directly, used in a question's condition or added up in a sum; protoBaseST never guesses a value for
it.

## Ask the model

The question an analyst asks before building a dashboard: **"Is this figure stored or worked out, from
what, and is it cheap to read for every order?"**

The model answers for each figure. A deal's `expected` is `computed`: worked out at each read from `amount`
and `probability` (example 1), cheap, because it reads only the deal's own facts. An order's `total` is
`computed_stored`: kept on the order and moved by every change to its lines (example 2), so reading it for
every order reads each order once and walks no line. A line's `amount` is `computed` again. And whether a
program other than Python can work a figure out at all: it can when the description holds an `ast`
(example 3). The meaning of each figure is in the same answer.

## The copy that drifts

Two copies tempt. The first is the rule copied into each place that needs it: the dashboard's multiplication,
the spreadsheet's formula, the assistant's instructions. Each is right the day it is written; then one is
changed, or rounds differently, or uses binary floating point, and the figures disagree with nothing to say
which is right. The model keeps one rule, as data, and every reader takes the figure or the rule from the
database: there is nothing to copy.

The second is the running total kept by one program. It is right while every writer remembers it. The
maintained aggregate has one writer, the database, which moves it in the commit of every change to what it
adds up, whichever program made the change; no program can set it.

Not every copy is drift. The invoice's amount (example 2) is a copy of the order's total on the day of
billing, made on purpose, and its meaning says what it is. A copy that records what a figure was is a fact;
a copy that claims to be the figure is the problem.

## Where Python sees the same thing

The order's total and the line's amount are declared in the Python module `erp_sales`
(`examples/tutorial/erp_sales.py` at the tag `v2.0.0rc6`), the module the database lists:

<!-- python: examples/tutorial/erp_sales.py -->
```python
    lines = RelationTo("erp.OrderLine", role="order", ordered=True, cardinality="1..*")
    total = Aggregate(over="lines", sum="amount", maintained=True, unit="currency:order")
    amount = Computed("quantity * agreed_price", unit="currency:order")
```

`Aggregate(over="lines", sum="amount", maintained=True)` is the order's total: a sum over a relation, kept by
the database. `Computed("quantity * agreed_price")` is the line's amount, written as text in the rule
language; `proto_db` stores it as the tree example 1 read with `ast`, not as the text. `expected` on the
deal is `Computed("amount * probability")`, which M2 quoted.

A computed value written as a Python function is recorded differently. This is how `proto_db` 2.0.0rc6
describes a computed value (`proto_db/semantic/descriptors.py` at the tag):

<!-- python: proto_db/semantic/descriptors.py -->
```python
    def _fields(self) -> dict:
        out = {"kind": "computed"}
        if self.tree is not None:
            out["expression"] = {"ast": self.tree}
        else:
            out["languages"] = ["python"]
```

A rule in the language is stored as its tree under `expression`, which `ast` reads; a function is stored as
`languages`, `python`, and no tree. That is the whole difference a reader in another language sees, and it is
why protoBaseST can describe such a figure and refuses to read it. `proto_db`'s own tutorial gives the same
advice: prefer a rule in the language whenever one can say it. `proto_db`, too, answers a sum of decimals
over nothing as a decimal 0 (plain Python's `sum([])` is the whole number 0), and divides as example 3 does;
the figures of every example here are the ones `proto_db` answers on this database.

## Exercises

The solutions are in
[`examples/model/04_what_is_computed_exercises.st`](../../../examples/model/04_what_is_computed_exercises.st),
which checks them. They ask the database for one figure each, as example 2 did; the program file holds three
short blocks: `userAt` finds a user by login, `dealsOf` answers the query of that user's opportunities
(`view from: user via: 'opportunities'`), and `rowOf` asks a query for one aggregate and answers its one row.
`PBAggregate sum: 'expected'` names the attribute to add up by its name, a shorter way to write
`PBAggregate sum: (PBAttr named: 'expected')`.

1. What is the expected value of all of Ann's deals, added up by the database? Does the lost deal count?
2. What is the total amount of Bob's won deals? What does the answer look like when nothing is added?
3. What is the average chance of winning of Ann's four deals, and what does deal 4 contribute to it?

**Solutions.**

<!-- example: examples/model/04_what_is_computed_exercises.st -->
```smalltalk
"Exercise 1: the expected value of Ann's deals, added up by the database."
expected := (rowOf value: (dealsOf value: 'ann') value: (PBAggregate sum: 'expected')) at: 'sum'.
expected displayNl.
lesson check: 'exercise 1' is: expected printString equals: '9500.0'.
```

1. 9500.0: 6000.0 for deal 1, 3000 for the won deal 2, 0 for the lost deal 3 and 500.0 for deal 4. The lost
   deal counts, because the question did not leave it out; its expected value is 0 because its chance is 0.
   A computed value is summed like a stored one.

<!-- example: examples/model/04_what_is_computed_exercises.st -->
```smalltalk
"Exercise 2: the amount of Bob's won deals, of which there are none."
bobWon := (dealsOf value: 'bob') where: ((PBAttr named: 'stage') eq: 'won').
won := (rowOf value: bobWon value: (PBAggregate sum: 'amount')) at: 'sum'.
lesson check: 'exercise 2, nothing adds up to 0' is: won printString equals: '0'.
lesson check: 'exercise 2, a decimal 0, like the amounts' isTrue: (won isKindOf: Decimal).
```

2. 0, and a decimal 0: Bob's one deal is `qualified`, so nothing is added, and the sum of nothing is 0. It is
   a decimal because amounts are decimals: the database answers a sum in the sort of number it adds up, so a
   program that reads amounts never gets a whole number on the day nothing matches.

<!-- example: examples/model/04_what_is_computed_exercises.st -->
```smalltalk
"Exercise 3: the average chance of winning of Ann's deals."
average := (rowOf value: (dealsOf value: 'ann') value: (PBAggregate avg: 'probability')) at: 'avg'.
lesson check: 'exercise 3' is: average printString equals: '0.4'.
```

3. 0.4: (0.5 + 1 + 0 + 0.1) / 4. Deal 4 stores no probability and contributes the model's default, 0.1, as
   it did to its expected value in example 1: an average reads facts as every program reads them.

## What this does not do

Each limit is listed, with why and what closes it, in [`not-done.md`](../../not-done.md#limits-of-the-model-track).

- **Running the programs needs Python.** The two databases are written by `proto_db` 2.0.0rc6, in Python;
  `examples/model/run_with_erp_database.sh` builds both and runs the programs, as for chapter M0; the track's
  [Running the programs](README.md#running-the-programs) says what to install
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **It only reads.** No program changes a line to watch the total move; the data was written by
  `build_erp.py`, in Python, and the database moved the totals then. protoBaseST writes from Smalltalk too
  (`create:with:`, `update:with:`, `link:role:to:`), and moves a maintained aggregate as `proto_db` does, for a model
  whose rules it checks; some of the ERP model's rules are not checked yet, so its data is still written in Python
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **A figure written as a Python function is described, never worked out.** protoBaseST refuses to read it,
  naming Python, wherever it is read; only a Python program that loads its module gets the value
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **The programs do not do decimal arithmetic themselves.** protoST's `Decimal` has no `+` or `/`; these
  programs ask the database to add and divide, and compare the digits it answers with `printString`. A
  program can still add two amounts it has read, exactly: `PBDecimalMath exactAdd: a to: b`, protoBaseST's
  decimal arithmetic, as chapters M0 and M1 do
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).
- **The rule language is small.** Attribute names and paths, constants, `+ - * /`, comparisons, `and`, `or`,
  `not`, and sums and counts over a relation: a figure that needs more is written as a function, in a
  language that then must run it. This is `proto_db`'s design, not a gap of protoBaseST
  ([`not-done.md`](../../not-done.md#limits-of-the-model-track)).

*For maintainers:* "reading the model" is phase 3 (protoBaseST 0.5.0) and "writing the model" phase 5
(0.7.0) of the rc6 parity programme. Exact division is `proto_db`'s decision D79, a sum answered in the declared type of its term D89, and a
Python-only computed value its R276 (`proto_db/semantic/descriptors.py` at `v2.0.0rc6`). The refusal and its
text are gate answer Q6 (decision P3-4, spelling S3-P), and decimal arithmetic in protoBaseST gate answer Q7
(P3-1). The aggregates use spelling S3-Q as decision P3-6 amended it: one `PBAggregate` per query, its term a
`PBAttr` expression or a path String, as rc6's `aggregate` is one operation and its term. The S3-P edge reads
the database of `examples/model/build_python_rule.py` (decision P3-7), whose module's Smalltalk code uses
the spelling Task 7 decided for a computed value defined in Python, `PBComputedDescriptor named:languages:with:`
(decision P3-11).
