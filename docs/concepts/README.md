# The concept guide

Six ideas, without code, behind the model tutorial of protoBaseST. protoST is a Smalltalk; protoBaseST
is its object database, and it keeps Smalltalk objects in the files of `proto_db`, an object database for
Python. Each page starts from a situation in a small ERP (the software a company runs its business on:
users, groups, persons, opportunities, quotes), says the idea in plain words, and only then gives it its
name. Read it before the model tutorial, or alongside it.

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

Each page has one diagram and ends with "Where it runs": the chapter of the model tutorial that makes the
idea run, and the phase of the programme from which it does. The programme is protoBaseST's current plan,
the rc6 parity programme, which brings its code up to `proto_db` 2.0.0rc6 in phases; nothing of the model
tutorial runs before phase 3.

## From idea to chapter

The model tutorial is being written (chapters are drafts until the code runs them; their programs skip
until then). Chapters that do not exist yet are named in plain text.

| Idea | Plain words | Chapter that makes it run | Runs from |
| --- | --- | --- | --- |
| [Copies and drift](01-copies-and-drift.md) | The same knowledge kept in several places comes apart silently; keep it in one place, the database, and ask it first | [M0 Why a model](../tutorial/model/00-why-a-model.md); [M1 Ask the model](../tutorial/model/01-ask-the-model.md) | Phase 3 (0.5.0) |
| [Things, kinds and facts](02-things-kinds-and-facts.md) | Things that stay themselves while their facts change, the kinds they belong to, and plain values without identity; a kind in the database is not a class in an image | [M2 Things and kinds](../tutorial/model/02-things-and-kinds.md) | Phase 3 (0.5.0) |
| [Relations and roles](03-relations-and-roles.md) | A link declared once and read from both ends, the part each end plays, how many on each side, links that carry facts | M3 Relations and roles | Phase 3 (0.5.0) |
| [Rules and how strongly they hold](04-rules-and-how-strongly.md) | What must be true, stated once for every write path, and whether a break is refused, reported, audited or only stated | M9 Rules and how strongly | Phase 5 (0.7.0) |
| Modules and extension (no page of its own; it builds on [Things, kinds and facts](02-things-kinds-and-facts.md)) | Several teams add to one kind without editing each other's code; the database lists the units that apply, and every reader searches them in the same order | [M8 Modules and extension](../tutorial/model/08-modules-and-extension.md) (draft) | Phase 2 for reading the modules and how they compose, once its Smalltalk spelling is approved; phase 3 (0.5.0) for reading a label through an entity; phase 5 (0.7.0) for installing |
| [Meaning that changes](05-meaning-that-changes.md) | Every change of meaning recorded with who and why, old meanings readable, suggestions that wait for acceptance, names never reused | M6 History; M10 Meaning that changes | Phase 3 (0.5.0) for M6; phase 5 (0.7.0) for M10 |
| [One truth, many consumers](06-one-truth-many-consumers.md) | Programs, reports and agents read the definition instead of copying it, so one change reaches all of them | M11 One truth, many consumers; M13 Capstone | Phase 6 (0.8.0) |

The release numbers are planned, not released: they follow the programme's proposed plan (0.5.0 for
phases 1 to 3, 0.7.0 for phase 5, 0.8.0 for phase 6) and may move; the phase is what binds.
