# Things, kinds and facts

[Concept guide](README.md) · previous: [Copies and drift](01-copies-and-drift.md) · next:
[Relations and roles](03-relations-and-roles.md)

> **Status:** this page has no code. Its chapter, M2, is a draft whose programs run, against a database Python
> wrote (protoBaseST reads the model from 0.5.0); declaring a kind from Smalltalk is chapter M7, whose programs
> run too (writing the model is not yet released; planned as 0.7.0).

## A situation in the ERP

Pat Doe works at Globex and is the contact on two of Ann's deals. In March Pat moves to Initech. The
sales team updates Pat's company; both deals still name Pat, and both now show Initech. That is what
everyone expects: Pat is the same person, with one fact changed.

Now look at deal 1. Its amount is 12000. Another deal also has an amount of 12000. Nobody asks whether
those two amounts are "the same 12000"; the question makes no sense. A 12000 is just a number.

Then a manager asks "how many customers do we have?". The CRM export counts persons. The billing system
counts companies. A spreadsheet counts persons who have at least one won deal. Three answers, because
"customer" was never written down as a kind of thing, with what it means and which facts it carries.

## The idea in plain words

The business talks about **things that stay themselves while their facts change**: Ann, Pat, deal 1.
You can point at one, change what is known about it, and it is still the same one.

It also talks about **plain values**: 12000, "proposal", 18 March. A plain value is only what it is. Two
equal values are interchangeable, and a value is never "changed"; it is replaced by another.

Things come in **kinds**: Ann is a user, Pat is a person, deal 1 is an opportunity. A kind says what
every thing of that kind is, in words ("a possible sale to a customer, owned by a user, moving through
stages"), and which facts each one carries (an opportunity has a number, a title, an amount, a
stage, a probability).

A **fact** is one such piece of knowledge about one thing: deal 1's amount is 12000.

## Their names

- A thing that stays itself while its facts change is an **entity**; what makes it the same one over time,
  whatever its facts become, is its **identity**. When an entity is made, the database gives it a place of
  its own, under a name that never changes; each change of the entity's facts replaces what that place holds,
  and the place stays. Chapter M2 calls that place a **cell**: the cell, and so its name, is the entity's
  identity.
- A value without identity is a **plain value**.
- A kind of thing is an **entity type**, with a **meaning** in words.
- A sort of fact an entity type carries is an **attribute**; a fact is an attribute's value for one
  entity.

```text
  entity type  Opportunity   "a possible sale to a customer, owned by a user, ..."
  ├── attribute number       an integer
  ├── attribute amount       a decimal, "the amount of the sale if it is won"
  ├── attribute stage        one of lead, qualified, proposal, won, lost
  └── attribute probability  a decimal between 0 and 1

  entity  deal 1  (an Opportunity; stays deal 1 whatever changes)
  ├── number       1          ┐
  ├── amount       12000      │  plain values: facts about deal 1
  ├── stage        proposal   │
  └── probability  0.5        ┘
```

## The pitfall: an entity type is not a class

A Smalltalker hears "entity type" and thinks "class". They are related, and they are not the same thing.

- An entity type is **data in the database**. It is described in words, it has versions, a change to
  it can carry who made it and why (declared by the writer, optional), and a Python program or an agent
  (an assistant: a program acting for a person) reads it without any of your Smalltalk code.
- A Smalltalk class is **code in one image**. Its comment, its instance variables and its methods are
  invisible to the Python service and to the finance report.

protoBaseST links the two: a Smalltalk program reads entity types and their attributes from the
database (chapter M2 does), and a program can also write an entity type down as a Smalltalk declaration, which
installing the module stores in the database (chapter M7). Either way, the definition that counts is the one
stored in the database. Confuse them and you build a copy that drifts: edit the class comment, or add an
instance variable, and the model has not changed; every other reader still sees the old definition, and is
right to.

The model tutorial's chapter [M2](../tutorial/model/02-things-and-kinds.md) shows where the confusion
goes wrong, on the same ERP. How several teams add to one kind without subclassing it is the last page,
[Modules and extension](07-modules-and-extension.md).

## Why it matters

"How many customers?" had three answers because "customer" lived in three heads. Once a kind is stored
with its meaning, a question that names it has one answer; a question that names a kind the model does
not have gets the honest answer "the model does not define that", not a guess.

## Where it runs

The model tutorial makes this idea run in chapter
[M2 (Things and kinds)](../tutorial/model/02-things-and-kinds.md); the status note above says what runs.
See [From idea to chapter](README.md#from-idea-to-chapter).
