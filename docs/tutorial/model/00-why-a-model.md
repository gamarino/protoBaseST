# M0. Why a model

> **Pending:** the code of this chapter runs from phase 3 (protoBaseST 0.5.0). Until then its programs skip.

[Model track](README.md) · [Glossary](glossary.md) · concept page:
[Copies and drift](../../concepts/01-copies-and-drift.md) · next: [M1, Ask the model](01-ask-the-model.md).

Programs: [examples/model/](../../../examples/model/README.md), the four files `00_why_a_model_*.st`.

This chapter has almost no new code and one new habit. It asks a question about the business that has
several answers, shows where each answer comes from, and names the one place that should settle it.

## The problem

Ann is a salesperson in a small ERP: users (the salespeople), groups, persons (the people they sell to),
opportunities (the deals) and quotes. She has four deals: one of 12000 at the stage `proposal`, one of
3000 already won, one of 8000 lost, and one of 5000 that is only a lead. Her manager asks one question:
*what is Ann's pipeline?* Behind it is a smaller one that nobody asks aloud: once a deal is won, does it
still count?

Three places in the company answer it, and each was written down by someone else:

- **The finance report** runs SQL transcribed from a wiki page: "the pipeline is the open deals", the
  stages `lead`, `qualified` and `proposal`. A won deal is not open, so the report drops it the day it is
  won. It says 17000.
- **The sales application** computes it in code. Last quarter the sales director decided that a won
  deal stays in the pipeline, so the forecast does not fall on the day a deal closes, and a developer
  changed one line: every deal that is not lost. It says 20000.
- **The assistant** that answers managers was told, in its instructions, "the pipeline is the expected
  value of the open deals": each amount weighted by the chance of winning. It says 6500.

Each of them computes correctly from its own rule. None of them is a bug in the usual sense, and none
can tell, from inside, that it has gone wrong. On the day the sales director changed the rule, one place
learned it and the other two did not, because nothing connected them. The application is right today
only because it was the copy changed last; it is still a copy, and the next change of the rule will leave
it behind as it left the other two.

**The idea, in plain words.** State the business's rules once, in the database, and let everything else
follow from them: the deals are written the way they say (a deal's chance of winning must lie between 0
and 1, and the database refuses a write that breaks that rule), and the pipeline is not kept by any
program but computed by the database from its one rule. Every reader, a
program, a report or an assistant, asks the database what the pipeline means and what it is; none
carries a private copy of the answer. The rule comes first and the data follows it, not the other way
round.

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

The three programs, and the solutions of the exercises, read one ERP database that Python wrote:
[`examples/model/build_erp.py`](../../../examples/model/README.md) writes it with `proto_db` 2.0.0rc6,
and the data is the same at every build. Ann (`login` `'ann'`) has the four deals above; Bob (`login`
`'bob'`) has one, at the stage `qualified`. The programs take the database's directory from the
environment variable `PROTOBASEST_MODEL_ERP`; [examples/model/README.md](../../../examples/model/README.md)
says how to build it. They read only, and commit nothing.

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
lesson check: 'the rule is stored with it' is: ((pipeline at: 'expression') at: 'ast')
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

No program wrote 20000 anywhere. `ann pipeline` is computed by the database, from the rule in the model,
every time it is read.

### 2. Realistic: three copies beside the source of truth

The three places of "The problem", written as they are found, each with its own rule, beside the figure
the database answers:

<!-- example: examples/model/00_why_a_model_2_realistic.st -->
```smalltalk
won := deals detect: [:each | each stage = 'won'].

"Three copies of one rule, each written down somewhere else."
open := #('lead' 'qualified' 'proposal').
report := (deals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each amount].
app := (deals reject: [:each | each stage = 'lost']) inject: 0 into: [:sum :each | sum + each amount].
assistant := (deals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each expected].
model := ann pipeline.
lesson check: 'the application agrees with the model, today' is: app equals: model.
lesson check: 'the report misses exactly the won deal' is: report equals: model - won amount.
lesson check: 'the assistant agrees with neither' is: (assistant = model) | (assistant = report) equals: false.
```

As `proto_db` computes the same figures on this database: the report 17000, the application 20000, the
assistant 6500.0, the model 20000. (How protoST prints a decimal is phase 3's; the program checks the
figures, not their printed form.) The report is short by exactly the won deal, 3000. The assistant drops
the won deal too and weights the rest. The application agrees, today, because it was the copy updated
last: it holds the same rule as the model by hand, not by asking it.

### 3. At an edge: a copy that agrees for one user

<!-- example: examples/model/00_why_a_model_3_edge.st -->
```smalltalk
"The report's copy, for Bob: he has no won deal, and it agrees with the database."
bob := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'bob')) members first.
bobDeals := (view from: bob via: 'opportunities') members.
bobReport := (bobDeals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each amount].
lesson check: 'for Bob the report agrees' is: bobReport equals: bob pipeline.

"The same copy, for Ann, who has won a deal: it does not."
annReport := (deals select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each amount].
lesson check: 'for Ann it does not' is: (annReport = ann pipeline) equals: false.

"The database knows the stage the copy forgot, and its rule counts it."
stage := ((view describe: 'erp.Opportunity') at: 'attributes') detect: [:each | (each at: 'name') = 'stage'].
lesson check: 'a deal can be won' isTrue: ((stage at: 'values') includes: 'won').
pipeline := ((view describe: 'erp.User') at: 'attributes') detect: [:each | (each at: 'name') = 'pipeline'].
condition := ((pipeline at: 'expression') at: 'ast') at: 4.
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
opportunities that are not lost", computed by the rule the database stores (example 1). A won deal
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
figure is computed from it there; the application, the report and the assistant ask for both (example 1)
instead of holding their own. A change of the rule is made there, once, and every reader that asks sees
it. Later chapters show the other half: how the database records who changed a meaning and why, and how
a reader learns that the meaning it used has changed.

## Where Python sees the same thing

`proto_db`'s own first chapter makes the same point. Its program writes its own small database in
memory, with the same four deals of Ann's that `build_erp.py` writes (the same amounts, stages and chances), and computes the report's and the
assistant's copies as Python functions. This is its code, from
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
because the deals and the rule are the same. `s.get(ann).pipeline` is Python asking its database's model,
as `ann pipeline` is Smalltalk asking the database `build_erp.py` wrote. The point is not that the two
programs share a database (here they do not), but that in both languages the figure comes from the
model, and the copies are what disagree.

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
lesson check: 'exercise 1' is: (opportunity at: 'meaning') equals: 'A possible sale to a customer, owned by a user, moving through stages'.
```

1. The database answers "A possible sale to a customer, owned by a user, moving through stages". The
   meaning is read from the catalog, the same text any other program would read.

<!-- example: examples/model/00_why_a_model_exercises.st -->
```smalltalk
report := [:some | (some select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each amount]].
app := [:some | (some reject: [:each | each stage = 'lost']) inject: 0 into: [:sum :each | sum + each amount]].
assistant := [:some | (some select: [:each | open includes: each stage]) inject: 0 into: [:sum :each | sum + each expected]].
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
reportIfWon := (deals select: [:each | open includes: (stageIfWon value: each)]) inject: 0 into: [:sum :each | sum + each amount].
appIfWon := (deals reject: [:each | (stageIfWon value: each) = 'lost']) inject: 0 into: [:sum :each | sum + each amount].
lesson check: 'exercise 3, the report' is: reportIfWon equals: (report value: deals) - dealFour amount.
lesson check: 'exercise 3, the application' is: appIfWon equals: ann pipeline.
```

3. The report would lose deal 4's amount as well and fall to 12000, because `won` is not one of its open
   stages; the assistant would drop the deal too. The application would stay at 20000 with the model,
   but only because it holds the same rule as the model today, by hand; if the rule changes again, it is
   one more copy left behind. The solution works this out by hand, reading the database and writing
   nothing; writing to it is for later chapters.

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
