# One truth, many consumers

[Concept guide](README.md) · previous: [Meaning that changes](05-meaning-that-changes.md) · next:
[Modules and extension](07-modules-and-extension.md)

> **Status:** this page has no code. Its chapters, M11 and M13, are not written yet; they wait for protoBaseST
> to serve an assistant and reports (planned for 0.8.0). The section "One database, two languages" runs: reading
> the model from 0.5.0, and writing it in this source tree (not yet released; planned as 0.7.0).

## A situation in the ERP

Back to Ann's pipeline. The sales director's decision (won deals stay in the pipeline) has to reach
everyone who answers the question:

- the sales application, in Python;
- the finance report;
- the managers' assistant;
- a Smalltalk program that computes commissions and reads the same database through protoBaseST.

In the world of [Copies and drift](01-copies-and-drift.md), that is four changes, by four people, in
four places, and the decision is only as good as the one that was forgotten. There is a fifth question
nobody can answer: are all four in agreement today?

Then a manager asks the assistant "what is the revenue of Ann's group?". The assistant knows "group",
knows "Ann", and has never been told what revenue is.

## The idea in plain words

Every program, report and assistant **reads the definition from the model instead of keeping its own**.
The definition of the pipeline is stated once; each reader asks for it, or asks the database for the
value it defines. When the sales director's decision is recorded, it is recorded once, and every reader
sees it on its next read. Nobody has to remember the others.

A reader that did keep its own version can still be **checked against the model**: compare what it
computes with what the model defines, one line per copy, and the disagreement shows.

An assistant works the same way. Before answering, it asks the model **which words of the question the
model knows**. "Group" is a kind the model states; "revenue" is stated nowhere. The right answer is then
not a number but "the model does not define revenue", and perhaps a suggestion to define it, which
waits for a person to accept it (see [Meaning that changes](05-meaning-that-changes.md)). An answer that
does not rest on what the model states says so, instead of guessing.

The model also answers **in plain sentences**: "Each Opportunity has exactly one owner: a User." Those
sentences are produced from the model every time they are asked for, never written by hand, so they
cannot drift either.

## Their names

- Anything that reads the model to do its work (a program, a report, a form, an assistant, an audit) is
  a **consumer**.
- An assistant, a program acting on a person's behalf, is an **agent**; what the database offers it
  (look up a term, check whether a question is answerable, propose a definition) are the **agent
  operations**.
- The plain sentences derived from the model are its **verbalization**.

```text
  Python application ── reads ──────────────────────────────┐
  Smalltalk program (protoBaseST) ── reads ─────────────────┤
  finance report ── reads ──────────────────────────────────┼──>  the database: data + model
  sales director ── one recorded change ────────────────────┤     pipeline = amount of deals not lost
  assistant (an agent) ── asks: is "revenue" defined? ──────┘

  the database answers the assistant: no, "revenue" is not defined
```

## One database, two languages

This is the reason protoBaseST reads `proto_db`'s model rather than keep a Smalltalk version of it. The
first half is built: a model written from Python is read by Smalltalk (chapters M0 to M6 do). The other way
round works too: chapters M7, M9, M10 and M12 write the model from Smalltalk, and the G6 demonstration
(`examples/model/G6.md`) shows unmodified Python reading such a database back. A Smalltalk program and a
Python program asking "what is the pipeline?" read the same stored definition, so they cannot disagree
about it. What is not built yet is the main subject of this page: the operations an assistant uses, and reports that
read the model. The model chapters M11 and M13 will show them.

## Honest limits

- A consumer that ignores the model and keeps its own constant still drifts. The model cannot stop
  that; it makes the drift detectable, because there is one definition to compare against.
- An agent's answer is only as grounded as the agent's own behaviour: the operations tell it what the
  model knows, and the agent must still use them.

## Where it runs

The model tutorial makes this idea run in chapter M11 (One truth, many consumers), and puts it all together in chapter M13 (Capstone): one definition changes, and
Python, Smalltalk, the agent operations and a report all follow it. See
[From idea to chapter](README.md#from-idea-to-chapter).
