# The concept guide

Seven ideas, without code, behind the model tutorial of protoBaseST, and one page on how concurrent
transactions are checked. Two products meet here. `proto_db` is
an object database for Python. protoST is a Smalltalk, and protoBaseST is its object database: a separate
product, written in Smalltalk, that stores its objects in `proto_db`'s file format and is being extended so
that a Python program and a Smalltalk program can work on one database. Each page starts from a situation
in a small ERP (the software a company runs its business on: users, groups, persons, opportunities,
quotes), says the idea in plain words, and only then gives it its
name. Read it before the model tutorial, or alongside it.

> **Status:** pages 1 to 7 have no code; page 8 names messages and shows fragments of Smalltalk. Of the model tutorial's programs, those of chapters M0 to M6 and M8 run,
> against databases Python wrote (protoBaseST reads the model from 0.5.0); the others wait for protoBaseST to
> write the model (planned for 0.7.0), or to serve an assistant and reports (planned for 0.8.0). Those release
> numbers are plans and may move.

## Who it is for

- **A Smalltalker**, from the FAST community (the Argentine Smalltalk foundation) or elsewhere, fluent in
  classes, instances, messages and image-based development, who has never studied ontologies, conceptual
  modelling or the semantic web. You may know GemStone or Soil, object databases for Smalltalk, or
  neither. Where an idea looks like something you already know (a
  class, a setter, a back pointer, a change log), the page says where the likeness holds and where it
  stops.
- **A programmer who knows neither Smalltalk nor ontologies**, coming from Python or from a university
  course.

Nothing here assumes RDF, OWL, description logic, UML or entity-relationship diagrams. When a page uses
an idea from them, it says the idea in plain words first and names it after.

## What it teaches

The truth about a business usually lives in copies (code, reports, instructions, people's memories),
and copies drift apart. `proto_db` keeps that truth in one place: the database, next to the data it
describes. protoBaseST is being extended to read and write the same databases, so that Smalltalk
shares that one place with Python. The one habit every page and every chapter trains: **to answer a
question about the business, ask the model first.**

## Reading order

Read the pages in order; each builds on the one before.

1. [Copies and drift](01-copies-and-drift.md): why one place, and what that place is not
   authoritative for.
2. [Things, kinds and facts](02-things-kinds-and-facts.md): what the business talks about, and why a
   kind of thing in the database is not a Smalltalk class.
3. [Relations and roles](03-relations-and-roles.md): links stored once and read from both ends.
4. [Rules and how strongly they hold](04-rules-and-how-strongly.md): what must be true, and how firmly
   the database holds it.
5. [Meaning that changes](05-meaning-that-changes.md): history, attribution, proposals, names that last.
6. [One truth, many consumers](06-one-truth-many-consumers.md): programs, reports and agents reading the
   same definition.
7. [Modules and extension](07-modules-and-extension.md): several teams adding to one kind without editing
   each other's code, and the one order every reader searches their additions in.
8. [Preconditions: what a commit checks](08-preconditions.md): the storage side: what two transactions
   may change at the same time, and what is refused. It names messages, and belongs to chapters 5 and 6 of
   the storage tutorial.

Pages 1 to 7 have one diagram each and end with "Where it runs": the chapter of the model tutorial that
makes the idea run. Page 8 has two diagrams, and its "Where it runs" points to the storage tutorial. A status note at the top of each page says what of it runs today.

## From idea to chapter

The model tutorial is being written (chapters are drafts; their programs skip until the code runs them, and
those of M0 to M6 and M8 run; those of M7, M9, M10 and M12 skip until protoBaseST writes the model).
Chapters that do not exist yet are named in plain text. "Runs" says what runs today; "reading",
"writing" and "assistants" are the three steps of the status note above.

| Idea | Plain words | Chapter that makes it run | Runs |
| --- | --- | --- | --- |
| [Copies and drift](01-copies-and-drift.md) | The same knowledge kept in several places comes apart silently; keep it in one place, the database, and ask it first | [M0 Why a model](../tutorial/model/00-why-a-model.md); [M1 Ask the model](../tutorial/model/01-ask-the-model.md) | With reading (runs) |
| [Things, kinds and facts](02-things-kinds-and-facts.md) | Things that stay themselves while their facts change, the kinds they belong to, and plain values without identity; a kind in the database is not a class in an image | [M2 Things and kinds](../tutorial/model/02-things-and-kinds.md) | With reading (runs) |
| [Relations and roles](03-relations-and-roles.md) | A link declared once and read from both ends, the part each end plays, how many on each side, links that carry facts | [M3 Relations and roles](../tutorial/model/03-relations-and-roles.md) | With reading (runs) |
| [Rules and how strongly they hold](04-rules-and-how-strongly.md) | What must be true, stated once for every write path, and whether a break is refused, reported, audited or only stated | [M9 Rules and how strongly](../tutorial/model/09-rules-and-how-strongly.md) (draft) | Not yet: with writing |
| [Meaning that changes](05-meaning-that-changes.md) | Every change of meaning recorded with who and why, old meanings readable, suggestions that wait for acceptance, names never reused | [M6 History](../tutorial/model/06-history.md) (draft); [M10 Meaning that changes](../tutorial/model/10-meaning-that-changes.md) (draft) | M6 with reading (runs); M10 not yet: with writing |
| [One truth, many consumers](06-one-truth-many-consumers.md) | Programs, reports and agents read the definition instead of copying it, so one change reaches all of them | M11 One truth, many consumers; M13 Capstone | Not yet: with assistants |
| [Modules and extension](07-modules-and-extension.md) | Several teams add to one kind without editing each other's code; the database lists the units that apply, by name, and every reader searches them in the same order | [M8 Modules and extension](../tutorial/model/08-modules-and-extension.md) (draft) | Runs; the draft's example on installing a module waits for writing |
| [Preconditions](08-preconditions.md) | Each operation records what it relied on; the commit checks it, so unrelated writers compose and no write is silently lost | [Storage chapter 5](../tutorial/05-transactions-and-conflicts.md); [storage chapter 6](../tutorial/06-blind-writes.md) | Runs (0.6.0) |
