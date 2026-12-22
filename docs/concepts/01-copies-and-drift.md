# Copies and drift

[Concept guide](README.md) · next: [Things, kinds and facts](02-things-kinds-and-facts.md)

> **Status:** this page has no code. The chapters that make it run, M0 and M1, are drafts whose programs run,
> against a database Python wrote (protoBaseST reads the model from 0.5.0); every figure they state was computed
> by `proto_db`.

## A situation in the ERP

The ERP of this guide is small: users (the salespeople), groups, persons (the people they sell to),
opportunities (the deals) and quotes. Ann, a user, owns four deals: one of 12000 at the proposal stage,
one of 3000 already won, one of 8000 lost, and one of 5000 that is only a lead.

Ask the company "what is Ann's pipeline?" and the answer depends on where you look.

- The sales application computes it in code. Last quarter the sales director decided that a won deal
  stays in the pipeline, so that the forecast does not drop on the day a deal closes, and the developer
  changed one line. The application now says 20000: every deal that is not lost.
- The finance report was written from a wiki page that says "the pipeline is the open deals". Nobody
  changed the wiki. The report says 17000.
- The assistant, a program built on a language model that answers managers' questions in plain words,
  was told, in its instructions, "the pipeline is the expected value of the open deals": each amount
  weighted by its chance of winning. It says 6500.
- A senior salesperson remembers "the real rule" from a meeting two years ago, and says something else.

Every one of these numbers is computed correctly from its own definition. None of them is a bug in the
usual sense. Nobody can tell, from inside any one of them, that it has become wrong.

## The idea in plain words

One piece of knowledge about the business (what "pipeline" means) was written down in several places: a
program, a wiki, a report, an instruction text, a person's memory. Each was right on the day it was
written. When the knowledge changed, one place was updated and the others were not, because nothing
connected them. They came apart quietly, and they keep working, so nobody notices.

The usual fixes do not help. A better wiki is one more place to forget. A rule such as "update the wiki
when you change the code" relies on memory, which is what failed. A shared library helps the programs
that load it, and nobody else: not the report written in another language, not the assistant, not the
person reading the board slides.

What removes the problem is one place that states the definition, that every reader asks instead of
keeping its own version, and that the database itself enforces or reports against. In `proto_db` (and in
protoBaseST, which is being extended to the same databases) that place is the database, next to the
data it describes.

## Its name

Each of those places is a **copy**, and a copy that silently stops agreeing with the others is **a copy
that drifts**; the process is **drift**. The one place that is authoritative is the **source of truth**.
The description of the business kept there is the **model**. People who study this call such a
description an *ontology*; you do not need that word to follow the tutorial, and it is used sparingly.

```text
  Without a model                          With a model

  application ── "not lost"                application ──┐
  wiki ───────── "open deals"              report ───────┤
  report ─────── "open deals"              assistant ────┼──>  the database:
  assistant ──── "expected, open"          Smalltalk ────┤     data + model
  a colleague ── "what we said in 2024"    Python ───────┘     ("pipeline" = not lost)

  five copies, nobody can tell             one definition, every reader asks it
  which one is current
```

## Why a Smalltalker may underrate it

In an image (a Smalltalk system's saved memory: its classes, methods and objects, run as one program), a
method lives in one place: change it and every sender sees the change. That is exactly the property this
idea wants, and it stops at the edge of the image. A Python reader knows the same thing as one program's
code: change a function and every caller in that program sees it, and no other program does. The finance report,
the Python service, the assistant and the colleague do not share your image. The model gives them one place they all
share: the database they already read.

## The habit this guide trains

**To answer a question about the business, ask the model first.** Not the code, not a colleague, not a
copy. Every chapter of the model tutorial trains this one reflex.

## What the model is not authoritative for

Said plainly, because a guide that hid it would teach a false sense of safety:

- **Who did it is declared, not proven.** The database records the name a writer gives. It does not
  check it.
- **Some rules report and do not refuse.** The model says, for each rule, how strongly it holds
  ([Rules and how strongly they hold](04-rules-and-how-strongly.md)). A rule that only reports lets the
  write in.
- **Facts no rule covers are only as good as whoever wrote them.** A company name typed wrong, or an
  amount that is plausible and false, is stored as given.
- **A meaning in words is not checked against what is computed.** The database keeps a definition's
  words beside the rule it is about; nothing compares them with each other or with the code that
  reads them. One place to read and change them is what the model gives; that the words are true to the
  behaviour is still the writer's job.
- **Data kept in another system is governed by that system.** A model kept over a legacy database is
  possible, but it is not the main objective: the model's guarantees apply to the facts stored with it.

## Where it runs

The model tutorial makes this idea run in chapters [M0 (Why a model)](../tutorial/model/00-why-a-model.md)
and [M1 (Ask the model)](../tutorial/model/01-ask-the-model.md); the status note above says what runs. See
[From idea to chapter](README.md#from-idea-to-chapter).
