# The model track

A tutorial for protoBaseST about one habit: to answer a question about the business, ask the model first.
The business here is a small ERP (users, groups, persons, opportunities, quotes). The track starts from a
database that Python wrote and ends with Smalltalk, Python, an assistant and a report all following one
change made in one place. protoST is a Smalltalk; protoBaseST is its object database. `proto_db` is the
Python object database that protoBaseST shares its files with up to rc4; protoBaseST is being extended
to read the model that `proto_db` keeps (from phase 3).

> **Pending:** the code of these chapters runs from phase 3 (protoBaseST 0.5.0); most of M8's runs from phase 2, today. Until then the other programs skip.

## What the track teaches

The truth about a business usually lives in copies: code, reports, instructions given to an assistant, the
memory of the people who work there. Copies drift apart, silently, and nobody can say which one is right.
`proto_db` keeps that truth in one place, the database, next to the data it concerns. That place is the
**model**, and the database's own record of the business is its **catalog**. The model is the source of
truth for what the business means; it is not the source of truth for everything (chapter M0 says honestly
what it is not authoritative for, and the chapters repeat it wherever it applies).

The habit trained in every chapter is the one above: before you read the code, the report or the wiki,
ask the model. The databases the track teaches are derived from the model; keeping a model over an older
system that stays the system of record is possible, but it is the secondary case and the track says so.

## For whom

- **A Smalltalker**, from the FAST community or elsewhere, fluent in classes, instances, messages and
  image-based development, who has never studied ontologies, conceptual modelling or the semantic web.
  You may know GemStone or Soil, or neither. Where an idea looks like something you know, the chapter says
  where the likeness holds and where it stops.
- **A programmer who knows neither Smalltalk nor ontologies**, coming from Python or from a course.

Nothing is assumed about RDF, OWL, description logic, UML or entity-relationship diagrams. No term is
needed before the chapter that teaches it: each chapter starts from a problem, says the idea in plain
words, and names it afterwards. The [glossary](glossary.md) lists every term with the chapter that teaches
it and its nearest Smalltalk idea.

## Status

Drafts. Of their programs, only three of chapter M8's run today; the rest skip. protoBaseST's current
plan, the rc6 parity programme, brings its code up to `proto_db` 2.0.0rc6 in phases; the chapters are written ahead of that code, against the API the
programme approves, and every chapter is marked *pending* until the code makes its programs run. They run
from the phase shown in the table below (phase 3 is the planned protoBaseST 0.5.0); until then the programs
skip, and every figure a chapter states was computed by `proto_db` 2.0.0rc6, in Python, on the database
the programs read. The release numbers follow the programme's proposed plan (0.5.0 for phases 1 to 3,
0.7.0 for phase 5, 0.8.0 for phase 6) and may move; the phase is what binds. Phase 0 writes the concept guide, the glossary and
drafts of M0 to M2.

## The chapters

Chapters M0 to M2 and M8 are drafted and linked; the others come with their phase. M8 is drafted early, in
phase 2, in the Smalltalk spelling the maintainer approved (decision P2-1 of
[`docs/decisions.md`](../../decisions.md)), and three of its four programs run today.

| # | Chapter | What you learn | Runs from |
| --- | --- | --- | --- |
| M0 | [Why a model](00-why-a-model.md) | Truth kept in copies, and how they drift; the one place that is authoritative; what that place is not | Phase 3 (0.5.0) |
| M1 | [Ask the model](01-ask-the-model.md) | Open the ERP database that Python wrote and ask what a business term means, where it comes from and for which part of the business it holds, before any vocabulary | Phase 3 (0.5.0) |
| M2 | [Things and kinds](02-things-and-kinds.md) | Things that stay themselves while their facts change, the kinds they belong to, and numbers and words that are only what they are; why a kind in the database is not a Smalltalk class | Phase 3 (0.5.0) |
| M3 | Relations and roles | Links read from both ends, the part each end plays, how many on each side, links that carry facts | Phase 3 (0.5.0) |
| M4 | What is computed | Facts derived from other facts and summaries kept up to date; why Python's lambdas are described and not run | Phase 3 (0.5.0) |
| M5 | Asking well | The language for questions, checking that a question can be answered, a fact nobody knows against no fact at all | Phase 3 (0.5.0) |
| M6 | History | Earlier moments of the database, reading it as it was, how a change of meaning is recorded | Phase 3 (0.5.0) |
| M7 | Declaring a model in Smalltalk | Writing the model down in Smalltalk, installing it, the catalog it produces, the same model read from Python | Phase 5 (0.7.0) |
| M8 | [Modules and extension](08-modules-and-extension.md) | Named units of a model, extending another unit's kinds, the order everyone reads them in, compared with Smalltalk inheritance | Draft; examples 1 and 3 and the exercises run from phase 2 (today), example 2 from phase 3 (0.5.0), installing from phase 5 (0.7.0) |
| M9 | Rules and how strongly | What must be true, and whether a break is refused, reported, reviewed later or only stated | Phase 5 (0.7.0) |
| M10 | Meaning that changes | Suggestions that wait for acceptance, who changed what and why, names that are never reused, notes that travel with answers | Phase 5 (0.7.0) |
| M11 | One truth, many consumers | An assistant, reports and programs reading the same model | Phase 6 (0.8.0) |
| M12 | Time and identity | When a fact held in the business against when it was recorded, the same thing across periods, kinds kept as data | Phase 5 (0.7.0) |
| M13 | Capstone | One change of meaning, and Python, Smalltalk, the assistant and a report all follow it | Phase 6 (0.8.0) |

## How each chapter works

Every chapter has the same seven parts, in this order, under these headings.

1. **The problem.** A concrete situation in the ERP where the truth is in two places and they disagree,
   then the idea that solves it in plain words, then its name.
2. **Examples.** Three programs, all runnable: one simple, one realistic, one at an edge.
3. **Ask the model.** The question that a person or an assistant answers from the model, and the answer.
4. **The copy that drifts.** The tempting way of keeping this truth outside the model, what goes wrong, and
   how the model prevents it.
5. **Where Python sees the same thing.** The same database from `proto_db`, briefly, so you see one database
   and two languages.
6. **Exercises.** With worked solutions.
7. **What this does not do.** The limits, honestly, with links to [`not-done.md`](../../not-done.md).

How the examples are checked:

- Each example is a program under `examples/model/`, self-checking: it asserts what it prints. The test
  runner `tests/run_tests.sh` runs them, and until the code exists they skip. The programs that read a
  database `proto_db` wrote need it built first: M8's run under `examples/model/run_with_modules_database.sh`,
  which builds it with the pinned `proto_db` 2.0.0rc6 (see [`examples/model/`](../../../examples/model/README.md)).
- The code quoted in a chapter is checked against those programs by `tests/docs/tutorial_chapters_sync.sh`,
  so a program edited without its chapter, or the reverse, fails.
- The Python samples are `proto_db`'s own files at the tag `v2.0.0rc6`, not copies written for this track.
- The vocabulary is checked too: `tests/docs/model_glossary_order.sh` fails when a chapter, this page
  included, uses a term before the chapter that teaches it.

## How the drafts are reviewed

A reader who has not seen the text is the best test of it. Each chapter is read by two independent reviewers
playing the two readers above: a Smalltalker who has never studied ontologies, and a programmer who knows
neither Smalltalk nor ontologies. They review M0 to M2 at the end of phase 0 and every other chapter at the
end of its phase. Each review reports what the reader could not follow, where they had to know a term before
it was taught, and what they could do at the end. A finding is fixed or answered in the text before the
phase's release. The test for the first chapters is that both readers can explain, from M1 alone, what
"the meaning of a term lives in the database" means and why it matters. The review of M0 to M2, with both
readers' reports and what was done about each finding, is
[reviews/2026-12-phase0.md](reviews/2026-12-phase0.md).

## Where to start

M0 to M2 are drafts today, and their programs skip until phase 3; M8's run, except its second example.

1. Read the [concept guide](../../concepts/README.md): six short pages of ideas without code, ending with a
   map from each idea to the chapter that makes it run. Read it before this track or alongside it.
2. Follow this track in order, from M0. Keep the [glossary](glossary.md) open for the name of anything
   you meet.
3. For storage, transactions, concurrency, the cluster and indexed searches, read the storage tutorial,
   [`../README.md`](../README.md): it teaches how protoBaseST stores, commits and searches Smalltalk
   objects, and you do not need it for this track. Read this track first; the model is what the storage
   tutorial's databases will hold. Its chapters 5 and 6 are being rewritten in phase 4 for `proto_db`
   2.0.0rc6's precondition model, in which a commit checks exactly what each read and write saw.
