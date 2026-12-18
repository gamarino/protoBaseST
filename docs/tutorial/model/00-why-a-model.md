# M0. Why a model

> **Pending:** the code of this chapter runs from phase 3 (protoBaseST 0.5.0). Until then its programs skip.

[Model track](README.md) · [Glossary](glossary.md) · concept page:
[Copies and drift](../../concepts/01-copies-and-drift.md) · next: M1, Ask the model.

Programs: [examples/model/](../../../examples/model/README.md), the four files `00_why_a_model_*.st`.

This chapter has almost no new code and one new habit. It asks a question about the business that has
several answers, shows where each answer comes from, and names the one place that should settle it.

## The problem

Ann is a salesperson in a small ERP: users (the salespeople), groups, persons (the people they sell to),
opportunities (the deals) and quotes. Her manager asks one question: *what is Ann's pipeline?* Behind it
is a smaller one that nobody asks aloud: once a deal is won, does it still count?

Three places in the company answer it, and each was written down by someone else:

- **The finance report** runs SQL transcribed from a wiki page: "the pipeline is the open deals", the
  stages `lead`, `qualified` and `proposal`. A won deal is not open, so the report drops it the day it is won.
- **The sales application** computes it in code. Last quarter the sales director decided that a won
  deal stays in the pipeline, so the forecast does not fall on the day a deal closes, and a developer
  changed one line: every deal that is not lost.
- **The assistant** that answers managers was told, in its instructions, "the pipeline is the expected
  value of the open deals": each amount weighted by the chance of winning.

Each of them computes correctly from its own rule. None of them is a bug in the usual sense, and none
can tell, from inside, that it has gone wrong. On the day the sales director changed the rule, one place
learned it and the other two did not, because nothing connected them.

**The idea, in plain words.** Keep the rule in one place that every reader asks instead of keeping its
own copy, and put that place where the data already is: in the database, beside the deals it counts. A
program, a report or an assistant that needs the pipeline asks the database what it means and how it is
computed; it does not carry a private copy of the answer.

**Its name.** The silent process by which copies of the same knowledge stop agreeing is
[**drift**](glossary.md). The one place that is authoritative for what the business means is the
[**source of truth**](glossary.md). The description of the business kept there, its kinds of things,
their facts, their links and their rules, is the [**model**](glossary.md); the database's own record of
it, which says what each business term means, where it comes from and who uses it, is its
[**catalog**](glossary.md). In `proto_db` and, from phase 3, in protoBaseST, the source of truth is the
database itself.

**For a Smalltalker.** In an image a method lives in one place: change it and every sender sees the
change at once. That is exactly the property wanted here, and it stops at the edge of the image. The
finance report, a Python service and the assistant do not share your image. The model gives them one
place they all share: the database they already read.

## Examples

The three programs, and the solutions of the exercises, read one ERP database that Python wrote. It is
the database that `proto_db`'s `docs/kit/semantic/erp_experiment.py` builds at the tag `v2.0.0rc6`
(`build(space_path)`): Ann (`login` `'ann'`) owns three deals, all at the stage `lead`, and the data is
the same at every build. Phase 1 writes it into the test corpus; to build it by hand, run its `build`
with that file's directory and the checkout on `PYTHONPATH`. The programs take its directory from the
environment variable `PROTOBASEST_MODEL_ERP` ([examples/model/README.md](../../../examples/model/README.md)
says how). They read only, and commit nothing.

A note on the quoted code: `lesson check: 'what' is: actual equals: expected` is the assertion of the
tutorial's small helper `examples/tutorial/_lesson.st`; read it as "assert". Everything else is
protoBaseST, spelled as the read API of phase 3 will answer to.

### 1. Simple: the rule is in the database

<!-- example: examples/model/00_why_a_model_1_simple.st -->
```smalltalk
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.

"What the pipeline means, read from the database."
pipeline := ((view describe: 'erp.User') at: 'attributes') detect: [:each | (each at: 'name') = 'pipeline'].
(pipeline at: 'meaning') displayNl.
lesson check: 'the meaning is stored' is: (pipeline at: 'meaning') equals: 'The total amount of the user''s opportunities that are not lost'.
lesson check: 'the rule is stored beside it' is: ((pipeline at: 'expression') at: 'ast')
    equals: #('sum' 'opportunities' #('attr' 'amount') #('!=' #('attr' 'stage') #('const' 'lost'))).
```

`db history first` is the database as it stands now, and `model` asks it for its model. The answer is
twofold: the meaning in words, which a person reads, and the rule as data, which a program reads: sum the
`amount` of the user's `opportunities` whose `stage` is not `lost`. Nothing in the program says what a
pipeline is; it asks. The program then reads Ann and checks that the figure the database answers for her
is the one that stored rule gives:

<!-- example: examples/model/00_why_a_model_1_simple.st -->
```smalltalk
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deals := (view from: ann via: 'opportunities') members.
counted := (deals reject: [:each | each stage = 'lost']) inject: 0 into: [:sum :each | sum + each amount].
lesson check: 'Ann''s pipeline follows the stored rule' is: ann pipeline equals: counted.
```

### 2. Realistic: three copies beside the source of truth

The three places of "The problem", written as they are found, each with its own rule, beside the figure
the database answers:

<!-- example: examples/model/00_why_a_model_2_realistic.st -->
```smalltalk
"Three copies of one rule, each written down somewhere else."
open := #('lead' 'qualified' 'proposal').
report := (deals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each amount].
app := (deals reject: [:each | each stage = 'lost']) inject: 0 into: [:sum :each | sum + each amount].
assistant := (deals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each expected].
model := ann pipeline.
lesson check: 'the application agrees with the model' is: app equals: model.
lesson check: 'the report agrees, today' is: report equals: model.
lesson check: 'the assistant does not' is: (assistant = model) equals: false.
```

On this database, as `proto_db` computes the same figures, the report, the application and the model
all say 92241.48 and the assistant says 9224.148. (How protoST prints a decimal is phase 3's; the
program checks the figures, not their printed form.) The application agrees because its rule is the
database's. The assistant is wrong by a factor of ten and nobody is told. The report agrees too, and
that is the dangerous one.

### 3. At an edge: a copy that agrees by chance

<!-- example: examples/model/00_why_a_model_3_edge.st -->
```smalltalk
"Today every deal of Ann is open: none won, none lost."
lesson check: 'no deal of Ann is won or lost yet' isTrue: (deals allSatisfy: [:each | open includes: each stage]).

"The database knows a stage the report's copy forgot, and counts it."
stage := ((view describe: 'erp.Opportunity') at: 'attributes') detect: [:each | (each at: 'name') = 'stage'].
lesson check: 'a deal can be won' isTrue: ((stage at: 'values') includes: 'won').
pipeline := ((view describe: 'erp.User') at: 'attributes') detect: [:each | (each at: 'name') = 'pipeline'].
condition := ((pipeline at: 'expression') at: 'ast') at: 4.
lesson check: 'the database counts every deal that is not lost' is: condition equals: #('!=' #('attr' 'stage') #('const' 'lost')).
lesson check: 'the report leaves a won deal out' is: (open includes: 'won') equals: false.
```

The report agrees only because none of Ann's deals is won yet. The database says a deal can be won
(`won` is one of the stages it lists) and that a won deal counts (its rule leaves out only `lost`). The
report's copy says the opposite. The two part ways the day Ann wins her first deal, and nothing
announces it: no test fails, no error is raised, the report goes on printing a figure. A copy that
agrees today proves nothing about tomorrow; only the source of truth does.

## Ask the model

The question a person or an assistant asks: **"What is Ann's pipeline, and does a won deal count?"**

The answer comes from the model, not from any copy: the pipeline is "the total amount of the user's
opportunities that are not lost", computed by the rule the database stores (example 1), so a won deal
counts, and for Ann it is the figure `ann pipeline` answers. The habit every chapter of this track
trains starts here: **to answer a question about the business, ask the model first**, before the code,
the report, the wiki or a colleague.

## The copy that drifts

The tempting way is the usual one: write the rule where it is needed. The report gets its SQL from the
wiki, the application its line of code, the assistant its instruction text. Each is quick, each is right
on the day it is written, and each is a copy.

What goes wrong is example 3, spread over months. The rule changes in one copy; the others keep
working, so nobody notices; and when two figures finally disagree on a slide, nobody can say which is
right, because no copy is more authoritative than another. The usual fixes do not help: a better wiki is
one more place to forget, a rule such as "update the wiki when you change the code" relies on the memory
that failed, and a shared library helps only the programs that load it, not the report in another
language or the assistant.

The model prevents it by not leaving a copy to drift. The rule is stated once, in the database; the
application, the report and the assistant ask for it (example 1) instead of holding their own. A change
of the rule is made there, once, and every reader that asks sees it. Later chapters show the other half:
how the database records who changed a meaning and why, and how a reader learns that the meaning it used
has changed.

## Where Python sees the same thing

`proto_db`'s own first chapter makes the same point on a smaller database of its own: four deals of
Ann's, one of them won and one lost, so its three figures disagree from the start. This is its code, from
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

It prints `finance report: 17000`, `assistant: 6500.0` and `the model: 20000`. The copies are the same
as in example 2, the rule is the same, and it is stored in the same place: the database that both
languages read. A Python program and a Smalltalk program that ask the model get one answer, because
there is one model.

## Exercises

The solutions are in
[`examples/model/00_why_a_model_exercises.st`](../../../examples/model/00_why_a_model_exercises.st), which
checks them.

1. Ask the database what an opportunity is. Do not look at the Python code that installed it.
2. The assistant's figure for Ann is exactly a tenth of the model's. Why a tenth, on this database?
3. Suppose deal 1 of Ann were won. Without writing anything, work out which copies would still agree
   with the model and which would not.

**Solutions.**

<!-- example: examples/model/00_why_a_model_exercises.st -->
```smalltalk
"Exercise 1: what an opportunity is, asked of the database."
opportunity := view describe: 'erp.Opportunity'.
lesson check: 'exercise 1' is: (opportunity at: 'meaning') equals: 'A possible sale to a customer, owned by a user, moving through stages'.
```

1. The database answers "A possible sale to a customer, owned by a user, moving through stages". The
   meaning is read from the catalog, the same text any other program would read.

<!-- example: examples/model/00_why_a_model_exercises.st -->
```smalltalk
assistant := (deals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each expected].
lesson check: 'exercise 2' is: assistant * 10 equals: ann pipeline.
```

2. The assistant sums `expected`, the amount weighted by the chance of winning, and every deal of Ann has
   the default chance, 0.1. Since every deal is also open, the assistant's figure is the model's times
   0.1. The factor is an accident of this data; on other data the error is any figure at all.

<!-- example: examples/model/00_why_a_model_exercises.st -->
```smalltalk
dealOne := deals detect: [:each | each number = 1].
stageIfWon := [:each | each = dealOne ifTrue: ['won'] ifFalse: [each stage]].
reportIfWon := (deals select: [:each | open includes: (stageIfWon value: each)]) inject: 0 into: [:sum :each | sum + each amount].
appIfWon := (deals reject: [:each | (stageIfWon value: each) = 'lost']) inject: 0 into: [:sum :each | sum + each amount].
lesson check: 'exercise 3, the report' is: reportIfWon equals: ann pipeline - dealOne amount.
lesson check: 'exercise 3, the application' is: appIfWon equals: ann pipeline.
```

3. The report would lose deal 1's amount, because `won` is not one of its open stages; the application
   would stay with the model, because its rule is the model's. The assistant would also drop the deal.
   The solution works this out by hand, reading the database and writing nothing; writing to it is
   for later chapters.

## What this does not do

- **Nothing runs yet.** The programs are written against the read API that phase 3 brings
  (protoBaseST 0.5.0); today they print `SKIP: pending phase 3`. protoBaseST does not yet open a space
  that `proto_db` 2.0.0rc5 or later wrote ([`not-done.md`](../../not-done.md)).
- **It only reads.** No program of this chapter changes the rule or the data. How a change of meaning is
  made and recorded comes in later chapters, from phase 5.
- **It does not show the model's limits at work.** The operations that report what the database covers,
  which rules a commit broke, or the model as plain sentences, belong to the chapters that teach them.

### What the model is not authoritative for

The model is the source of truth for what the business means. It is not the source of truth for
everything, and a chapter that hid it would teach a false sense of safety.

- **Data kept in another system.** A database that stays in another system keeps its own rules; the
  model's guarantees apply to the facts stored with it. A model can be kept over an older system that
  remains the system of record, but that is the secondary case.
- **Who wrote a commit is declared, not authenticated.** The database records the name a writer gives
  and does not check it (`proto_db`'s decision D75). It tells you what was said, not who said it.
- **Some rules report and do not refuse.** The model says how strongly each rule holds; a rule that only
  reports lets a breaking write in.
- **Facts no rule covers are only as good as whoever wrote them.** A wrong company name, or an amount
  that is plausible and false, is stored as given.
