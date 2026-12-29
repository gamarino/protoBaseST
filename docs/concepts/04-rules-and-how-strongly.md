# Rules and how strongly they hold

[Concept guide](README.md) · previous: [Relations and roles](03-relations-and-roles.md) · next:
[Meaning that changes](05-meaning-that-changes.md)

> **Status:** this page has no code. Its chapter, M9, is a draft whose programs run (protoBaseST writes the
> model in this source tree; not yet released, planned as 0.7.0).

## A situation in the ERP

A salesperson types the probability of deal 1 as 2 instead of 0.2. The forecast now counts deal 1 at
twice its amount, and the board sees a quarter that does not exist.

The company had a rule: "a probability is between 0 and 1". It lived in the order-entry form's code. The
import script did not have it, and neither did the Python service that updates deals from email. One
path checked; two did not.

The company has other rules, of a different nature. "A deal above 50000 needs a second approval" is not
meant to stop the salesperson from typing the amount: the deal is real, the approval comes later, and the
sales director wants to see such deals listed. "An opportunity has a positive amount" was added last
month; some old deals break it, and they cannot be fixed overnight, but someone wants a list of them.

## The idea in plain words

A **rule** says what must be true of the business. It is written once, in the model, next to the
kinds of things it is about. Because it lives in the database and not in one form, it applies to every
path that writes, whoever wrote the program and in whatever language.

Not every rule should be held with the same strength, and pretending otherwise produces either a
database that refuses real business or rules nobody enforces. So each rule says **how strongly** the
database holds it:

1. **Refuse the write.** A write that breaks the rule is not stored, on any path. Every stored entity
   satisfies it, without exception. (The probability rule.)
2. **Let it in, and report it.** The write is stored, and the break is recorded where readers will see
   it, with the rule's name and the entity that broke it. (The second-approval rule.)
3. **Report it, and also look through everything already stored** when someone asks for a review, so
   that old breaks are found too. (The positive-amount rule.)
4. **Only state it.** The rule is written down and can be read in plain words, but is never checked.
   (A rule the business has agreed on and no program can test yet.)

## Their names

- A rule about the entities of one kind is a **constraint**; one that must always hold of every entity
  is an **invariant**.
- How strongly a rule is held is its **rule level**, one of four. Level 1 is **structural**: a breaking
  write is refused when it is committed, that is, when the database is asked to store it. Levels 2 to 4
  are grouped under one name, **operational**, because none of them refuses: **warned** (level 2),
  **audited** (level 3), **described** (level 4).
- The list of breaks recorded for one write, handed back to the writer, is its **report**; a review, run
  later, of every entity already stored is an **audit**. A report is about one write; an audit is about all
  the data.

That is seven names; the table below puts them side by side, and only the four levels matter to start.

```text
  how strongly                 on a write that breaks it       over stored entities
  ─────────────────────────────────────────────────────────────────────────────────
  structural                   refused                         all satisfy it
  warned                       stored, break reported          not reviewed
  audited                      stored, break reported          reviewed by an audit
  described                    stored, not checked             not reviewed

  stronger ▲
           │  moving a rule into or out of "structural" is a declared change of
           │  meaning, not an edit (see "Meaning that changes")
```

## Honest limits

Rules of the operational levels **report; they do not refuse**. A model that says a rule is "warned" is
telling the truth about the rule, not promising that every stored deal satisfies it. The reader who asks
the model gets that answer for each rule, and that is the point: the strength is part of the definition,
so nobody has to guess it from the behaviour of one form.

A fact no rule covers is stored as given. The model checks what it states, and nothing more.

## For a Smalltalker

You might put the probability check in a setter. It then holds for your image's code, and not for the
Python service, the import script, or a write made by another image that has an older version of your
class. A rule in the model holds on every path, because the path is the database.

## Where it runs

The model tutorial makes this idea run in chapter [M9 (Rules and how strongly)](../tutorial/model/09-rules-and-how-strongly.md):
protoBaseST checks on every write the rules of the model that `proto_db` checks, and refuses a write that breaks
one. A rule written as a Python function is run by `proto_db` only. See [From idea to chapter](README.md#from-idea-to-chapter).
