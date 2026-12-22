# Relations and roles

[Concept guide](README.md) · previous: [Things, kinds and facts](02-things-kinds-and-facts.md) · next:
[Rules and how strongly they hold](04-rules-and-how-strongly.md)

> **Status:** this page has no code. Its chapter, M3, is drafted; its programs run, against a database Python
> wrote (protoBaseST reads the model from 0.5.0).

## A situation in the ERP

Ann goes on leave, and her deal 4 is handed to Bob. Someone edits deal 4 and sets its owner to Bob.

In the old system, the link was kept twice: each deal had an "owner" field, and each user had a "my
deals" list, kept by hand so that the user's page loads fast. Deal 4's owner now says Bob, but Ann's list
still holds deal 4 and Bob's does not. Ann's pipeline counts a deal she no longer owns; Bob's misses it.
Both ends of one link were copies, and they drifted.

A second situation: Carla belongs to the group "Sales" as a manager, and to "Support" as a plain member.
Where does "manager" go? It is not a fact about Carla (she is not a manager of Support), and not a fact
about the group (Sales has other members). It is a fact about Carla's belonging to Sales.

A third: deal 1 received two quotes, one in May and one in June, each sent to Pat with its own amount.
Each quote is a link between one deal and one person, and each carries facts of its own.

## The idea in plain words

A link between two kinds of things is **declared once, with both ends**, and the database keeps both
ends in step. "An opportunity has one owner, a user" and "a user has any number of opportunities" are
not two facts to keep in agreement: they are the same link read from its two sides. Change it from one
side and the other side follows, because there is no second copy.

Each end has a **name for the part it plays**: seen from the deal, the user is its *owner*; seen from the
user, the deals are its *opportunities*. The same person can play different parts in different links:
Pat is the *contact* of a deal and the *recipient* of a quote.

Each end also says **how many**: one owner per deal, any number of deals per user, at most one of
something, at least one of something else.

Some links **carry facts of their own**: Carla's membership of Sales has a level (manager); each quote has
an amount. Such a link is a small record that connects two others. Usually it has no identity of its own:
it is kept with its two ends and found from them. When it must be found on its own, changed in place or
pointed at by another link, the model gives it an identity, and says so.

## Their names

- A declared link between two entity types is a **relation**; it is navigable from both ends, and each
  end is the other's **inverse**.
- The name of the part an end plays is its **role**: owner, opportunities, contact, recipient.
- How many entities an end holds is its **cardinality**: one, optional, many, or bounds such as 1 to 20.
  `Opportunity.owner` is *many-to-one*: many opportunities for each user, one user for each opportunity.
- A link that carries facts of its own is a **relationship**; a membership and a quote are relationships.

```text
               owner (exactly one)
  Opportunity ─────────────────────────> User
              <─────────────────────────
               opportunities (any number)

        one relation, two roles, stored once

  User ──── user ───┐                      ┌── group ──── Group
                    └──> Membership ───────┘
                         level: manager      (a relationship: a link with facts)
```

The word "role" here is the modelling word: the part an end of a link plays. The ERP happens to call the
manager-or-member level of a membership a "role" too; the tutorial keeps the two apart where both appear.

## For a Smalltalker

In an image you would hold a collection on one side and a back pointer on the other, and write the code
that keeps them consistent (or forget to, once). Here the pair is one declaration in the database, read
the same way from Python, by an agent, and from Smalltalk through protoBaseST (chapter M3 does). Nothing to
keep in sync, because nothing is kept twice: a link that carries facts is one stored record, which both of
its ends point at.

## Why it matters

The question "whose deals are these?" now has one answer from either side. And because the roles and
the counts are stated in the model, a person or a program can ask the model "how is an opportunity
connected to a user, and how many of each?" and get a sentence back, instead of reading code to guess.

## Where it runs

The model tutorial makes this idea run in chapter [M3, Relations and
roles](../tutorial/model/03-relations-and-roles.md), drafted. See [From idea to
chapter](README.md#from-idea-to-chapter).
