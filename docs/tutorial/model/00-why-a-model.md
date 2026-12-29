# M0. Why a model

> **Status:** the programs of this chapter run, against a database Python wrote. Every figure the chapter
> states was computed by `proto_db`, in Python, on the same database the programs read, and protoBaseST
> prints the same figures.

[Model track](README.md) · [Glossary](glossary.md) · concept page:
[Copies and drift](../../concepts/01-copies-and-drift.md) · next: [M1, Ask the model](01-ask-the-model.md).

Programs: [examples/model/](../../../examples/model/README.md), the four files `00_why_a_model_*.st`.

This chapter has almost no new code and one new habit. It asks a question about the business that has
several answers, shows where each answer comes from, and names the one place that should settle it.

**Before you start.** protoST is a Smalltalk; protoBaseST is its object database, which keeps Smalltalk
objects in the files of `proto_db`, an object database for Python. The Smalltalk is explained under
"Reading the code", at the start of the examples.

## The problem

Ann is a salesperson in a small ERP, the software a company runs its business on: users (the
salespeople), groups, persons (the people they sell to), opportunities (the deals) and quotes. A deal
moves through stages: `lead` (a first contact), `qualified`, `proposal` (an offer made), and then `won` or
`lost`. Ann has four deals: one of 12000 at the stage `proposal`, one of 3000 already won, one of 8000
lost, and one of 5000 that is only a lead. Her manager asks one question:
*what is Ann's pipeline?* Behind it is a smaller one that nobody asks aloud: once a deal is won, does it
still count?

Three places in the company answer it, and each was written down by someone else:

- **The finance report** runs SQL transcribed from a wiki page: "the pipeline is the open deals", the
  stages `lead`, `qualified` and `proposal`. A won deal is not open, so the report drops it the day it is
  won. It says 17000.
- **The sales application** computes it in code. Last quarter the sales director decided that a won
  deal stays in the pipeline, so the forecast does not fall on the day a deal closes, and a developer
  changed one line: every deal that is not lost. It says 20000.
- **The assistant**, a program built on a language model that answers managers' questions in plain words,
  was told, in its instructions, "the pipeline is the expected value of the open deals": each amount
  weighted by the chance of winning, 0.5 for the deal at `proposal` and 0.1 for the lead (6000 + 500).
  It says 6500.

Each of them computes correctly from its own rule. None of them is a bug in the usual sense, and none
can tell, from inside, that it has gone wrong. On the day the sales director changed the rule, one place
learned it and the other two did not, because nothing connected them. The application is right today
only because it was the copy changed last; it is still a copy, and the next change of the rule will leave
it behind as it left the other two.

**The idea, in plain words.** State the business's rules once, in the database, and let everything else
follow from them. A rule does one of two jobs. Some rules limit what may be written: a deal's chance of
winning must lie between 0 and 1. For that one the database refuses a write that breaks it; other rules
only report a break and let the write in (the end of this chapter says so, and a later chapter shows
how strongly each rule is held). Other rules say how a figure is worked out: the pipeline is the sum of
the amounts of the deals that are not lost. For that one no program keeps the figure. The database keeps
it, and every commit (a group of writes the database stores together, at once) that changes one of Ann's
deals moves her pipeline by that deal's share, following the stored rule. Every reader, a program, a
report or an assistant, asks the database what the pipeline means and what it is; none carries a private
copy of the answer. The rule is written first, and the data and the figures are produced under it; nobody
works the rule out afterwards from what the data happens to show.

**Its name.** The silent process by which copies of the same knowledge stop agreeing is
[**drift**](glossary.md). The one place that is authoritative for what the business means is the
[**source of truth**](glossary.md). The description of the business kept there, its kinds of things,
their facts, their links and their rules, is the [**model**](glossary.md); the database's own record of
it, the stored answers a program reads when it asks what a business term means, where it comes from and
for which part of the business it holds, is its [**catalog**](glossary.md). The model is what is
written down; the catalog is where a program reads it, so the chapters say "the catalog lists" for what a
program finds there. In `proto_db`, and in protoBaseST, which reads the same model, the source of truth is
the database itself.

**For a Smalltalker.** In an image a method lives in one place: change it and every sender sees the
change at once. That is exactly the property wanted here, and it stops at the edge of the image. The
finance report, a Python service and the assistant do not share your image. The model gives them one
place they all share: the database they already read. (For a reader who does not know Smalltalk: an
image is a Smalltalk system's saved memory, its classes, methods and objects, run as one program. The
nearest thing in Python is one program's code: change a function and every caller in that program sees
it, and no other program does.)

## Examples

The three programs, and the solutions of the exercises, read one ERP database that Python wrote:
[`examples/model/build_erp.py`](../../../examples/model/README.md) writes it with `proto_db` 2.0.0rc6
([rc6](glossary.md) for short, its sixth release candidate),
and the data is the same at every build. Ann (`login` `'ann'`) has the four deals above; Bob (`login`
`'bob'`) has one, at the stage `qualified`. The programs take the database's directory from the
environment variable `PROTOBASEST_MODEL_ERP`; [examples/model/README.md](../../../examples/model/README.md)
says how to build it. They read only, and commit nothing.

**Reading the code.** The programs are Smalltalk. A key, for a reader who knows Python (the page
[Reading the Smalltalk of the model track](reading-smalltalk.md) says more):

- `x := 3.` assigns, and each instruction ends with a period. `"..."` is a comment, `'...'` a string,
  `#('a' 'b')` an array written out, `{a. b}` an array built from expressions.
- `ann pipeline` sends the message `pipeline` to `ann`, as Python's `ann.pipeline`. `dict at: 'meaning'`
  sends `at:` with one argument, as `dict['meaning']`. `view from: ann via: 'opportunities'` is one
  message, `from:via:`, with two arguments.
- `[:each | each amount]` is a block, Python's `lambda each: each.amount`. `deals detect: aBlock` is
  `next(d for d in deals if ...)`; `select:` keeps and `reject:` drops what the block accepts;
  `collect:` maps; `inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each amount]` is a sum, a fold that starts at 0;
  amounts are decimals, and protoST's `Decimal` does no arithmetic, so the programs add and subtract them with
  `PBDecimalMath exactAdd: a to: b` and `exactSubtract: b from: a`, protoBaseST's exact decimal arithmetic;
  `allSatisfy:` and `anySatisfy:` are `all` and `any`; `displayNl` and `printNl` print.
- `a | b` and `a & b` are `or` and `and` on Booleans. `'k' -> v` is a pair, and
  `{'k' -> v} asDictionary` a dictionary.
- `lesson check: 'what' is: actual equals: expected` is the assertion of the tutorial's small helper
  `examples/tutorial/_lesson.st`: read it as `assert actual == expected, 'what'`.
  `lesson check: 'what' isTrue: aBoolean` asserts a Boolean, and
  `lesson check: 'what' signals: AnError containing: 'text' during: [...]` asserts that the block raises
  that error with that text in its message, as `pytest.raises` does.

The first two lines of every program open the database. The files on disk are a space
(`PBObjectSpace`), which can hold several databases; `openDatabase: 'erp'` opens the one named `erp`. A
database keeps its past: each commit adds a new state, and `db history` lists the states, newest first,
so `db history first` is the database as it stands now. `snapshotAt:` gives a read-only snapshot of one
state, and `model` asks that snapshot for its model: an object that answers questions about the model and
the data of that state: the view, which the programs call `view`. Questions about the model and the data
go through it.
`view extentOf: 'erp.User'` is every user, the [extent](glossary.md) of that kind; `where:` keeps those that match a condition, built with
`PBAttr named: 'login'` (the field `login`) and `eq: 'ann'` (equal to `'ann'`); `members` answers the
users found. `view from: ann via: 'opportunities'` follows the link named `opportunities` from Ann to her
deals (links are chapter M3's subject), and `orderBy:` sorts.

### 1. Simple: the rule is in the database

<!-- example: examples/model/00_why_a_model_1_simple.st -->
```smalltalk
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"What the pipeline means, read from the database."
pipeline := (view describe: 'erp.User') attributeNamed: 'pipeline'.
pipeline meaning displayNl.
lesson check: 'the meaning is stored' is: pipeline meaning equals: 'The total amount of the user''s opportunities that are not lost'.
lesson check: 'the rule is stored with it' is: pipeline ast
    equals: #('sum' 'opportunities' #('attr' 'amount') #('!=' #('attr' 'stage') #('const' 'lost'))).
```

`view describe: 'erp.User'` asks what a user is, and `attributeNamed: 'pipeline'` picks the pipeline out
of the facts a user carries. The answer is twofold: the meaning in words (`meaning`), which a person
reads, and the rule as data (`ast`), which a program reads: sum the `amount` of the user's
`opportunities` whose `stage` is not `lost`. Nothing in the program says what a pipeline is; it asks.
The program then reads Ann and checks that the figure the database answers for her is the one that
stored rule gives:

<!-- example: examples/model/00_why_a_model_1_simple.st -->
```smalltalk
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deals := (view from: ann via: 'opportunities') members.
counted := (deals reject: [:each | each stage = 'lost']) inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each amount].
lesson check: 'Ann''s pipeline follows the stored rule' is: ann pipeline equals: counted.
```

No program wrote 20000 anywhere. The database keeps Ann's pipeline itself: each commit that wrote one of
her deals moved it by that deal's share, following the stored rule, and `ann pipeline` reads what it
keeps. The rule is data, not a method: a small expression written as nested arrays, operation first
(`'sum'` over her `'opportunities'` of their `amount`, where `stage` `!=` `'lost'`), stored when the Python
code of `proto_db`'s tutorial ERP declared the pipeline. No code travels with the data; a GemStone reader
who expects a method stored in the database will not find one here. (Chapter M4 is about figures of this
kind.)

### 2. Realistic: three copies beside the source of truth

The three places of "The problem", written as they are found, each with its own rule, beside the figure
the database answers:

<!-- example: examples/model/00_why_a_model_2_realistic.st -->
```smalltalk
won := deals detect: [:each | each stage = 'won'].

"Three copies of one rule, each written down somewhere else."
open := #('lead' 'qualified' 'proposal').
report := (deals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each amount].
app := (deals reject: [:each | each stage = 'lost']) inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each amount].
assistant := (deals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each expected].
model := ann pipeline.
lesson check: 'the application agrees with the model, today' is: app equals: model.
lesson check: 'the report misses exactly the won deal' is: report equals: (PBDecimalMath exactSubtract: won amount from: model).
lesson check: 'the assistant agrees with neither' is: (assistant = model) | (assistant = report) equals: false.
```

As `proto_db` computes the same figures on this database: the report 17000, the application 20000, the
assistant 6500.0, the model 20000, and the program prints the same four figures. The report is short by exactly the won deal, 3000. The assistant drops
the won deal too and weights the rest: `expected` is each deal's amount weighted by its chance of
winning, another figure worked out, at each read, from a rule stored with the deals. The last check reads:
the assistant's figure is equal to the model's or to the report's (`|` is or), and that is false. The
application agrees, today, because it was the copy updated last: it holds the same rule as the model by
hand, not by asking it.

### 3. At an edge: a copy that agrees for one user

<!-- example: examples/model/00_why_a_model_3_edge.st -->
```smalltalk
"The report's copy, for Bob: he has no won deal, and it agrees with the database."
bob := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'bob')) members first.
bobDeals := (view from: bob via: 'opportunities') members.
bobReport := (bobDeals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each amount].
lesson check: 'for Bob the report agrees' is: bobReport equals: bob pipeline.

"The same copy, for Ann, who has won a deal: it does not."
annReport := (deals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each amount].
lesson check: 'for Ann it does not' is: (annReport = ann pipeline) equals: false.

"The database knows the stage the copy forgot, and its rule counts it."
stage := (view describe: 'erp.Opportunity') attributeNamed: 'stage'.
lesson check: 'a deal can be won' isTrue: ((stage at: 'values') includes: 'won').
pipeline := (view describe: 'erp.User') attributeNamed: 'pipeline'.
condition := pipeline ast at: 4.
lesson check: 'the database leaves out only a lost deal' is: condition equals: #('!=' #('attr' 'stage') #('const' 'lost')).
```

Bob's only deal is `qualified`, so the report's copy and the database both say 7000 for him: whoever
checks the report against Bob's figure finds nothing wrong. For Ann the same copy is 3000 short. The
database lists `won` among the stages a deal can have, and its rule leaves out only `lost`, so a won deal
counts. A copy that agrees on the data you happened to check proves nothing about the data you did not;
only the source of truth settles it.

## Ask the model

The question a person or an assistant asks: **"What is Ann's pipeline, and does a won deal count?"**

The answer comes from the model, not from any copy: the pipeline is "the total amount of the user's
opportunities that are not lost", kept by the database under the rule it stores (example 1). A won deal
counts. For Ann it is 20000, the figure `ann pipeline` answers. The habit every chapter of this track
trains starts here: **to answer a question about the business, ask the model first**, before the code,
the report, the wiki or a colleague.

## The copy that drifts

The tempting way is the usual one: write the rule where it is needed. The report gets its SQL from the
wiki, the application its line of code, the assistant its instruction text. Each is quick, each is right
on the day it is written, and each is a copy.

What goes wrong is example 2, spread over months. The rule changes in one copy; the others keep
working, so nobody notices; and when two figures finally disagree on a slide, nobody can say which is
right, because no copy is more authoritative than another. Example 3 shows why checking does not save
you: a copy checked against the data that happened to be there passes. The usual fixes do not help
either: a better wiki is one more place to forget, a rule such as "update the wiki when you change the
code" relies on the memory that failed, and a shared library helps only the programs that load it, not
the report in another language or the assistant.

The model prevents it by not leaving a copy to drift. The rule is stated once, in the database, and the
figure is kept under it there; the application, the report and the assistant ask for both (example 1)
instead of holding their own. A change of the rule is made there, once, and every reader that asks sees
it. Later chapters show the other half: how the database records who changed a meaning and why, and how
a reader learns that the meaning it used has changed.

## Where Python sees the same thing

`proto_db`'s own first chapter makes the same point. Its program writes its own small database in memory,
with the same four deals of Ann's that `build_erp.py` writes (the same amounts, stages and chances), and
computes the report's and the assistant's copies as Python functions. This is its code, from
`examples/tutorial/semantic/00_why_a_model.py` at the tag `v2.0.0rc6`:

<!-- python: examples/tutorial/semantic/00_why_a_model.py -->
```python
OPEN = ("lead", "qualified", "proposal")

def finance_report(s, user):            # the report's SQL, transcribed from the wiki
    return sum(o.amount for o in s.get(user).opportunities if o.stage in OPEN)

def assistant(s, user):                 # what the prompt told the assistant to compute
    return sum(o.expected for o in s.get(user).opportunities if o.stage in OPEN)

tr = db.new_transaction()
s = semantic(tr)
print("finance report:", finance_report(s, ann))
print("assistant:     ", assistant(s, ann))
print("the model:     ", s.get(ann).pipeline)
tr.abort()
```

It prints `finance report: 17000`, `assistant: 6500.0` and `the model: 20000`, the figures of example 2,
because the deals and the rule are the same. `semantic(tr)` gives the model's view of the transaction
`tr`, as `model` does in Smalltalk; `s.get(ann)` reads Ann, and `.pipeline` reads the figure the database
keeps for her, under the rule `proto_db`'s tutorial ERP declares; `tr.abort()` ends the transaction
without writing. A [**transaction**](glossary.md) is a unit of work on a database: it reads the database
as it is when it starts, and it is the only way a program writes. `s.get(ann).pipeline` is Python asking
its database's model, as `ann pipeline` is Smalltalk asking the database `build_erp.py` wrote.

These two programs do not share a database: this one writes its own, in memory. What they share is the
point of the chapter: in both languages the figure comes from the model, and the copies are what
disagree. That one database is read by both languages is the track's claim, and this Python program does
not show it: this chapter's Smalltalk programs do, since they read the database that `build_erp.py` wrote
with Python and answer the figures `proto_db` answers on it.

## Exercises

The solutions are in
[`examples/model/00_why_a_model_exercises.st`](../../../examples/model/00_why_a_model_exercises.st), which
checks them.

1. Ask the database what an opportunity is. Do not look at the Python code that installed it.
2. Ann's lost deal is 8000. Do the three copies agree that it does not count? Check it.
3. Suppose deal 4 of Ann, the lead of 5000, were won tomorrow. Without writing anything, work out which
   copies would still agree with the model and which would not.

**Solutions.**

<!-- example: examples/model/00_why_a_model_exercises.st -->
```smalltalk
"Exercise 1: what an opportunity is, asked of the database."
opportunity := view describe: 'erp.Opportunity'.
lesson check: 'exercise 1' is: opportunity meaning equals: 'A possible sale to a customer, owned by a user, moving through stages'.
```

1. The database answers "A possible sale to a customer, owned by a user, moving through stages". The
   meaning is read from the catalog, the same text any other program would read.

<!-- example: examples/model/00_why_a_model_exercises.st -->
```smalltalk
report := [:some | (some select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each amount]].
app := [:some | (some reject: [:each | each stage = 'lost']) inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each amount]].
assistant := [:some | (some select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each expected]].
notLost := deals reject: [:each | each stage = 'lost'].
lesson check: 'exercise 2' isTrue: ({report. app. assistant} allSatisfy: [:copy | (copy value: notLost) = (copy value: deals)]).
```

2. Yes: each copy gives the same figure with and without the lost deal. The report and the application
   disagree on one stage only, `won`, which is exactly where the rule changed; the assistant differs in
   that and in a second way, since it weights every open deal by its chance of winning. Drift is often
   that narrow, which is why it goes unnoticed.

<!-- example: examples/model/00_why_a_model_exercises.st -->
```smalltalk
dealFour := deals detect: [:each | each number = 4].
stageIfWon := [:each | each = dealFour ifTrue: ['won'] ifFalse: [each stage]].
reportIfWon := (deals select: [:each | open includes: (stageIfWon value: each)]) inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each amount].
appIfWon := (deals reject: [:each | (stageIfWon value: each) = 'lost']) inject: 0 into: [:sum :each | PBDecimalMath exactAdd: sum to: each amount].
lesson check: 'exercise 3, the report' is: reportIfWon equals: (PBDecimalMath exactSubtract: dealFour amount from: (report value: deals)).
lesson check: 'exercise 3, the application' is: appIfWon equals: ann pipeline.
```

3. The report would lose deal 4's 5000 as well and fall to 12000, because `won` is not one of its open
   stages. The assistant counts open stages only, as the report does, so it would lose the 500 it gives
   deal 4 today (5000 at 0.1) and fall to 6000: nothing new happens to it, it makes the report's mistake.
   The application would stay at 20000 with the model (12000 + 3000 + 5000, every deal but the lost one),
   but only because it holds the same rule as the model today, by hand; if the rule changes again, it is
   one more copy left behind. The solution works this out by hand, reading the database and writing
   nothing; writing to it is for later chapters.

## What this does not do

- **Running the programs needs Python.** The database is written by `proto_db` 2.0.0rc6, in Python.
  `examples/model/run_with_erp_database.sh` builds it with the pinned `proto_db`
  (`tests/interop/setup_venv_rc6.sh`) and runs every program of chapters M0 to M6; the test runner runs that
  script (and not the programs themselves), and skips it without that environment.
- **It only reads.** No program of this chapter changes the rule or the data. How a change of meaning is
  made and recorded comes in chapters M7 to M10, which write the model.
- **It does not show the model's limits at work.** The operations that report what the database covers,
  which rules a commit broke, or the model as plain sentences, belong to the chapters that teach them.

### What the model is not authoritative for

The model is the source of truth for what the business means. It is not the source of truth for
everything, and a chapter that hid it would teach a false sense of safety.

- **Data kept in another system.** A database that stays in another system keeps its own rules; the
  model's guarantees apply to the facts stored with it. A model can be kept over an older system that
  remains the system of record, but that is the secondary case.
- **Who wrote a commit is declared, not authenticated.** The database records the name a writer gives
  and does not check it, by a decision recorded in `proto_db`'s own design log. It tells you what was
  said, not who said it.
- **A meaning in words is not checked against what is computed.** The database keeps the pipeline's
  meaning in words and its rule side by side, and nothing compares the two; nothing compares a meaning
  with the code of a program that reads it either. What the model gives is one place to read a meaning
  and to change it, with the name of whoever stated it. That the words are true to the rule is still
  the job of whoever writes them (M1 meets a case).
- **Some rules report and do not refuse.** The model says how strongly each rule holds; a rule that only
  reports lets a breaking write in.
- **Facts no rule covers are only as good as whoever wrote them.** A wrong company name, or an amount
  that is plausible and false, is stored as given.

*For maintainers:* "reading the model" is phase 3 (protoBaseST 0.5.0) and "writing the model" phase 5
(planned as 0.7.0) of the rc6 parity programme; the read calls are those of
`docs/superpowers/specs/2026-12-18-read-api-sketch.md`. The figures are
`proto_db` 2.0.0rc6's; a "recent `proto_db`" is 2.0.0rc5 or later. A declared, unauthenticated writer is
`proto_db`'s decision D75 (its `docs/decisions.md`).
