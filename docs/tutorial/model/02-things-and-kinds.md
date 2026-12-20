# M2. Things and kinds

<!-- pending: phase 3 (protoBaseST 0.5.0); the programs of this chapter skip until then -->
> **Status:** none of this chapter's programs runs today: they wait for protoBaseST to read the model.
> Every answer the chapter states was computed by `proto_db`, in Python, on the database the programs read.

[Model track](README.md) · [Glossary](glossary.md) · concept page:
[Things, kinds and facts](../../concepts/02-things-kinds-and-facts.md) · previous:
[M1, Ask the model](01-ask-the-model.md) · next: [chapter M3](03-relations-and-roles.md).

Programs: [examples/model/](../../../examples/model/README.md), the four files `02_things_and_kinds_*.st`.
New to Smalltalk? Read [Reading the Smalltalk of the model track](reading-smalltalk.md) first.

M1 asked the database what a word means. This chapter looks at what the answers are made of: things the
business talks about, which stay themselves while what is known about them changes; numbers and words,
which are only what they are; and the kinds that say what each thing is. It ends where a Smalltalker is
most likely to go wrong: a kind kept in the database looks like a class, and it is not one.

## The problem

Ann's deal number 1, "Northgate supply", came into the ERP with a CRM import (a load of data from
customer-relationship software) at the stage `qualified`, with a chance of winning of 0.3. Later Ann reviewed
it and moved it to `proposal`, 0.5. A Smalltalk team had read the deal into its [image](glossary.md) (the
Smalltalk system's saved memory of classes and objects) before the review, as an instance of its own class
`Opportunity`, and kept the object. Today the image says `qualified` and the database says `proposal`. Is the
object in the image still deal 1? It has the same title and the same amount. So does any copy. The image
cannot tell whether its object and the database's deal are the same deal, a stale copy of it, or a different
deal that happens to look alike, because the only identity the object has is the one the image gave it, and
the database knows nothing of it.

The same team's class `Opportunity` has a class-side method `meaning`, answering "A deal our sales team is
chasing", and a method that answers `qualified` when a deal has no stage. The database says what an
opportunity is in its own words, "A possible sale to a customer, owned by a user, moving through stages",
and that a deal with no stage is a `lead`. Two descriptions of one kind of thing, one in an image and one in
the database, and they already disagree.

**The idea, in plain words.** Some things the business talks about stay themselves while what is known
about them changes: deal 1, the user Ann, the contact Lena Ruiz. You can point at one, change its stage,
and it is still the same deal. The database keeps each such thing in a place of its own, named once, and
the name never changes; to ask "is this the same deal?" is to ask whether it is kept in the same place.
Other things are only what they are: the number 12000, the word `proposal`, a date. Two equal ones are
interchangeable, and nobody asks whether two 12000s are "the same 12000". Finally, every thing belongs to a
kind, and the kind says, in the database, what each thing of that kind is and which facts it carries. A
program reads a deal through the names its kind gives, whatever language the program is written in.

**Its name.** A thing that stays itself while its facts change is an [**entity**](glossary.md); being the
same one over time is its [**identity**](glossary.md). A number, a word or a date, which has no identity of
its own, is a [**plain value**](glossary.md). A kind of entity, with its meaning in words and the facts it
carries, is an [**entity type**](glossary.md), and each sort of fact it carries is an
[**attribute**](glossary.md): `title`, `stage`, `amount`, `probability` are attributes of the entity type
`erp.Opportunity`, and deal 1's stage, `proposal`, is a plain value. The place where the database keeps one
entity is its [**cell**](glossary.md); its name, such as `erp.Opportunity#3be507f9ca7844b08f54407825ec840e`,
starts with the entity type and ends with a number drawn at random when the entity was made. The cell keeps
its name for the entity's whole life while the facts kept in it are replaced, so the cell is the entity's
identity in the database. In plain words the chapters keep saying "kind"; "entity type" is the precise
name, and the code says "type" (`type_name`, `describe: 'erp.User'`).

**For a Smalltalker.** Much of this is familiar: an entity is an object with identity, a plain value is a
`SmallInteger` or a `String`, an attribute reads like an instance variable through an accessor. The
difference is where each lives. An object's identity is a pointer in one image; an entity's is a cell name
in the database, the same for every program that reads it. And an entity type is not a class: the
section [An entity type is not a class](#an-entity-type-is-not-a-class) below says where the likeness
holds and where it stops.

## Examples

The programs read the database of M0 and M1, written by
[`examples/model/build_erp.py`](../../../examples/model/README.md) with `proto_db` 2.0.0rc6, from the
directory in `PROTOBASEST_MODEL_ERP`. They start as M1's do, open the database and ask it for its model,
and they read only. The first lines are M0's: the database is opened from a [space](glossary.md), the files
on disk; `db snapshotAt: db history first` is a [snapshot](glossary.md), the database as its newest state left
it; and `model` answers the object the programs call `view`, through which they ask about the model and the
data. M0's key explains `extentOf:`, `where:`, `PBAttr`, `members` and `lesson check:`; in one line,
`(view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')` is "every user whose `login` is
`'ann'`", and `members first` takes the one found.

### 1. Simple: a deal, read through its attributes

<!-- example: examples/model/02_things_and_kinds_1_simple.st -->
```smalltalk
"Ann, found by her login, and her deal number 1."
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deal := ((view from: ann via: 'opportunities') orderBy: 'number') members first.

"Its facts, read through the names the database gives them."
deal title displayNl.
deal stage displayNl.
deal owner login displayNl.
lesson check: 'its title is a plain value' is: deal title equals: 'Northgate supply'.
lesson check: 'its stage is a plain value' is: deal stage equals: 'proposal'.
lesson check: 'its owner''s login is a plain value' is: deal owner login equals: 'ann'.
```

The program finds Ann as M1 found a business unit: every user, kept to the one whose `login` is `ann`.
Her deals come in order of their number, and the first is deal 1. Then it reads the deal as any Smalltalk
object is read, with unary messages, messages without arguments (Python's `deal.title`): `title`,
`stage`, `owner`. Nobody wrote those methods; their names are
the names of the attributes in the database, spelled exactly as the database spells them, and they answer
what the database holds: "Northgate supply", `proposal`, and Ann, whose `login` is `ann`.

<!-- example: examples/model/02_things_and_kinds_1_simple.st -->
```smalltalk
"The owner is not a copy of Ann: it is Ann."
lesson check: 'the owner is the same entity as Ann' is: deal owner equals: ann.

"Where the deal is kept: a cell named for its kind."
deal cell displayNl.
lesson check: 'its cell is named for its kind' isTrue: (deal cell beginsWith: 'erp.Opportunity#').
```

A title is a plain value, a `String`. The owner is not: `deal owner` answers the entity Ann, the same one
the program found by her login, and the check `deal owner = ann` holds. Asking the deal for its owner and
asking the users for Ann reach one thing. `cell` answers where the deal is kept; it starts with
`erp.Opportunity#`, its entity type, and the rest differs from one build of the database to the next, so
the programs never write it down.

<!-- example: examples/model/02_things_and_kinds_1_simple.st -->
```smalltalk
"Its kind, as the database describes it."
kind := view describe: 'erp.Opportunity'.
kind meaning displayNl.
lesson check: 'the kind has a meaning in words' is: kind meaning equals: 'A possible sale to a customer, owned by a user, moving through stages'.
lesson check: 'the kind lists what was read' isTrue: (#('title' 'stage' 'owner') allSatisfy: [:name | (kind attributeNamed: name) notNil]).
```

The entity type answers M1's question, `describe:`: what an opportunity is, "A possible sale to a customer,
owned by a user, moving through stages", and the attributes every opportunity carries, among them the
three the program read: `attributeNamed:` answers each of them, and nothing (`nil`) for a name the
entity type does not carry. That list is where the accessors come from.

### 2. Realistic: the same deal, before and after Ann's review

The database keeps its past. `db history` lists its states, newest first: the glossary review M1 read,
then Ann's review of deal 1, then two commits of the sales team (a quote, and before it a contact's move to
another company, which chapter M3 reads), then the CRM import. The program reads the newest and the fifth,
each through its own snapshot and `model`: `now` and `before` are two readings of two states of one database, not copies
of it.

<!-- example: examples/model/02_things_and_kinds_2_realistic.st -->
```smalltalk
history := db history.
now := (db snapshotAt: history first) model.
"Newest first: the glossary review, Ann's review of deal 1, a quote, a contact's move, then the CRM import."
before := (db snapshotAt: (history at: 5)) model.

"Deal 1 today, and the same deal as the CRM import wrote it, found by its cell."
ann := ((now extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
dealNow := ((now from: ann via: 'opportunities') orderBy: 'number') members first.
dealBefore := before entityAt: dealNow cell.
dealBefore stage displayNl.
dealNow stage displayNl.
lesson check: 'the import wrote it as qualified' is: dealBefore stage equals: 'qualified'.
lesson check: 'the review moved it to proposal' is: dealNow stage equals: 'proposal'.
lesson check: 'its chance of winning went up' isTrue: dealBefore probability < dealNow probability.
lesson check: 'its title did not change' is: dealBefore title equals: dealNow title.
```

`entityAt:` takes a cell name and answers the entity kept there, as that state of the database holds it.
Given today's cell name, the earlier state answers deal 1 as the import wrote it: `qualified`, 0.3. Today
it is `proposal`, 0.5. The stage and the chance of winning are plain values, and they were replaced; the
title was not. The deal is the same deal: the cell is the same.

<!-- example: examples/model/02_things_and_kinds_2_realistic.st -->
```smalltalk
"Two readings of one entity from two stored records: not equal, yet the same one."
lesson check: 'the two readings are not equal' is: dealBefore = dealNow equals: false.

"Found again by what it is, Ann's deal number 1, in the database as the import left it."
annBefore := ((before extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
again := ((before from: annBefore via: 'opportunities') orderBy: 'number') members first.
lesson check: 'found again, it is in the same cell' is: again cell equals: dealNow cell.
lesson check: 'and it reads as the cell read' is: again equals: dealBefore.

"Ann's stored record was not rewritten between the two: her two readings are equal."
lesson check: 'Ann read twice is equal' is: annBefore equals: ann.
```

Two things are worth slowing down for. First, `dealBefore = dealNow` is false, though both are deal 1.
To see why, tell three things apart, one at a time:

- **The entity** is deal 1 itself, kept in its cell, whatever its facts are.
- **A [stored record](glossary.md)** is what one commit wrote into that cell: deal 1's facts as that commit
  left them. The import wrote one; Ann's review wrote a second. The cell has held two, and each state of the
  database reads the one that was current in it.
- **A reading** is what a program holds after asking: `dealBefore` reads the import's record, `dealNow` the
  review's.

`=` on two readings answers whether they are of the same entity *and* read the same stored record, as
`proto_db`'s `==` does in Python. A Smalltalker should take care here, because it is neither of the two
equalities you know: it is not Smalltalk's `==` (the two readings are two objects in the image), and it is not
equality of facts (a commit that rewrote deal 1's record with the very same facts would still write a new
record, and a reading of it would not be `=` to a reading of the old one). Ann's two readings are equal because
no commit wrote a new record for her between the two states. The rule to keep: `=` tells you whether two
readings read the same record; to ask whether they are of the same entity, compare their cells, never their
facts.

Second, the program found deal 1 again without the cell name: in the earlier state it asked for Ann by her
login and for her first deal by number, and landed in the same cell. What the business uses to find a
thing (a login, a deal's number) and the cell that keeps it agree, in every state of the database. Neither
the cell name nor the earlier state depends on the image: a Python program reading the same database finds
the same cell.

### 3. At an edge: an entity type is not a class

This image has no class `Opportunity`. The program checks that, checks what the image does hold, reads deal 1
anyway, then adds a class of that name with ideas of its own:

<!-- example: examples/model/02_things_and_kinds_3_edge.st -->
```smalltalk
"No class named Opportunity in this image, and yet the deal reads."
lesson check: 'the image has no class Opportunity' is: (Smalltalk includesKey: #Opportunity) equals: false.
lesson check: 'the module''s code is here, under its own name' is: (Smalltalk includesKey: #ErpModelOpportunity) equals: true.
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
deal := ((view from: ann via: 'opportunities') orderBy: 'number') members first.
lesson check: 'the deal reads without a class' is: deal stage equals: 'proposal'.

"Now add a class of that name, with a meaning and a default stage of its own."
Object subclass: #Opportunity instanceVariableNames: 'number title stage amount'.
Opportunity class >> meaning
  ^ 'A deal our sales team is chasing'.
Opportunity >> stage
  ^ stage ifNil: ['qualified'].
Opportunity meaning displayNl.
lesson check: 'the image has one now' is: (Smalltalk includesKey: #Opportunity) equals: true.
```

The class is written in protoST's script syntax: `Object subclass: #Opportunity instanceVariableNames: '...'`
creates the class; `Opportunity class >> meaning` followed by an indented body adds a method on the class
side, a method of the class itself (as a Python `classmethod`); `Opportunity >> stage` adds an instance
method, here an accessor with a fallback. Other dialects write the same through a browser or a file-in.
`Smalltalk includesKey: #Opportunity` asks whether the image holds a global of that name; `#Opportunity` is a
symbol, a name written as a value (see [Reading the Smalltalk](reading-smalltalk.md)).

The second check is the other half of the lesson. In short: a class named after the module is code that
belongs to the module; a class named after the kind would pose as the kind. The program imported the
Smalltalk code of `erp_model`, the module the database lists (its first lines, `Import from: 'protobase/modules/erp_model'.`), and the image
now holds that module's code: among it a class `ErpModelOpportunity`, which writes down in Smalltalk what
`erp_model` says about opportunities. It is still not a class `Opportunity`, and its name says why: it is the
module's code about the kind, named after the module, while the kind itself, `erp.Opportunity`, stays in the
database. This is the lesson, not an accident of naming. If the module's class took the kind's name, every
program that loaded the module would hold a class `Opportunity`, and the image would offer the very copy this
example warns against: a class that looks like the kind and answers for it without asking the database. A
program loads a module's code so that it can read what the database's modules add (chapter M8); what an
opportunity is, and what each deal holds, is still read from the database.

The deal reads with no class `Opportunity` in the image, because nothing about it is kept in the image:
its kind, its attributes and its facts are in the database. The class added afterwards is the problem's
class: a meaning of its own and `qualified` for a deal without a stage. Then the program asks the database
again:

<!-- example: examples/model/02_things_and_kinds_3_edge.st -->
```smalltalk
"Ask again: nothing the database says has changed."
fresh := (db snapshotAt: db history first) model.
kind := fresh describe: 'erp.Opportunity'.
kind meaning displayNl.
lesson check: 'the stored meaning is not the class''s' is: kind meaning equals: 'A possible sale to a customer, owned by a user, moving through stages'.
lesson check: 'the deal is no instance of the class' is: (deal isKindOf: Opportunity) equals: false.
lesson check: 'its stage is still the stored one' is: (fresh entityAt: deal cell) stage equals: 'proposal'.
stage := kind attributeNamed: 'stage'.
lesson check: 'the kind''s default stage is lead' is: (stage at: 'default') equals: 'lead'.

"The kind carries an attribute no class declared: the module erp_unknown added it, in the database."
close := kind attributeNamed: 'expected_close'.
lesson check: 'expected_close comes from erp_unknown' is: close provenance equals: #('erp_unknown').
```

Nothing changed. The stored meaning is the database's, not the class's `meaning`. The deal is not an
instance of the new class, and reads `proposal` as before. The entity type's default stage is `lead`; the
class's `qualified` is the class's alone, and a Python program, a report or an assistant never sees it.
The last check shows something no class could: the entity type `erp.Opportunity` has an attribute,
`expected_close`, that its own module never wrote. A second module, `erp_unknown`, which `proto_db`'s
tutorial installs to show a fact nobody knows yet, added it to the kind, in the database, and the
provenance says so. How one module extends a kind another module declared is chapter M8's subject. The
kind is assembled in the database from what each module brought; no class in any image holds all of it.

## Ask the model

The question: **"What is an opportunity, which facts does each one carry, and is the deal I am holding
still deal 1?"**

The model answers all three. What an opportunity is: "A possible sale to a customer, owned by a user,
moving through stages", from `describe:` (example 1), not from a class. Its attributes: the list in
the same answer, including `expected_close`, which a second module added (example 3). Whether a deal you
hold is deal 1: compare its cell with deal 1's, found by Ann's login and the deal's number (example 2);
equal facts prove nothing, and different facts do not make it another deal. A held deal whose cell is deal
1's is deal 1, as it stood when it was read; read it again to see what it holds now.

## The copy that drifts

The tempting copy is the problem's: a class `Opportunity` in the image, with the attributes as instance
variables, a class-side `meaning` for the meaning and defaults in the accessors, filled from the database
and kept there. It works on the day it is written. Then the business moves. Ann's review changes deal 1;
the image object still says `qualified`, and nothing in it says it is stale, because its only identity is
a pointer the image gave it. A module adds `expected_close` to every opportunity; the class has no such
instance variable, and the image's deals silently lack it. The meaning in the database is refined; the
class's `meaning` keeps the old one. Each drift is small, and each answers questions with confidence.

The model prevents it by not giving the copy anything to hold. A program reads the deal from the database
each time, through accessors named by the database, and compares cells to know which deal it holds; the
meaning, the attributes and the defaults are asked of the entity type, where every other reader asks too.

### An entity type is not a class

A Smalltalker hears "entity type" and thinks "class". Much is familiar:

- **Accessors.** You read an entity with unary messages, `deal title`, `deal owner login`, as you read an
  object through its accessors.
- **Instances.** Every deal is an entity of the entity type `erp.Opportunity`, as every object is an
  instance of its class, and the kind says which facts each one carries, as a class says which instance
  variables it has.
- **Identity.** An entity stays itself while its facts change, as an object does while its instance
  variables change.

What differs is where each lives and who can read it:

- **Python and an assistant read it** without your image: the meaning, the attributes, the defaults. A
  class is invisible outside the image that holds it. This is what is at stake in the other differences.
- **An entity type is stored in the database**, next to the data. A class is code in one image.
- **It keeps its past.** Every change to an entity type is recorded, and the database can be read as it
  was before the change (chapter M6). A class has its current definition, and whatever your source control
  kept.
- **It records where it comes from.** Every element of an entity type carries its provenance, the module
  that brought it (example 3 read `erp_unknown` for `expected_close`), and a change can carry who made it
  and why, as the glossary review of M1 does; that is declared by the writer, not checked. A class's
  change is recorded, if at all, in your tools, not with the class.
- **It is assembled from modules in the database**, as `expected_close` showed; a class is whatever the
  image loaded.

protoBaseST links the two, and the link is what makes the confusion easy. Once protoBaseST reads the model,
the accessors are the database's attribute names, read through one generic object, with no class of yours
involved. Later, a Smalltalk program will be able to write an entity type down as a class-like definition and
install it (chapter M7), as `erp_model` was written down in Python and installed. Installing is a step, not a
mirror: it stores in the database what the definition says, once, and after that the class is the source
you install from, not the model. Edit the class, add an instance variable, change a comment, and the model
has not changed: every other reader still sees the stored entity type, and is right to. A change of the
model is a new step, recorded in the database (chapters M7 and M10). Whether protoBaseST will also give each
stored entity type a class of its own in the image is still open ([What this does not
do](#what-this-does-not-do)).

## Where Python sees the same thing

In `proto_db`, a Python module writes the entity type down with a class. This is the tutorial ERP's, from
`examples/tutorial/erp_model.py` at the tag `v2.0.0rc6`, the module `erp_model` the database lists:

<!-- python: examples/tutorial/erp_model.py -->
```python
class Opportunity(DBObject):
    __type_name__ = "erp.Opportunity"
    __meaning__ = "A possible sale to a customer, owned by a user, moving through stages"
    __label__ = "Opportunity"
    __synonyms__ = ["deal"]
    number = Field(int, required=True, label="Number")
    title = Field(str, required=True, label="Title")
    stage = Field(Enum("lead", "qualified", "proposal", "won", "lost"), default="lead", label="Stage")
    amount = Field(Decimal, required=True, unit="currency:company", meaning="The amount of the sale if it is won")
    probability = Field(Decimal, default=Decimal("0.1"), meaning="The chance of winning, from 0 to 1")
    expected = Computed("amount * probability", unit="currency:company",
                        meaning="The amount weighted by the chance of winning")
    owner = Relation("erp.User", cardinality="many-to-one", inverse="opportunities")
    contact = Relation("erp.Person", cardinality="many-to-one", inverse="opportunities")
```

`Field` declares a fact with the type of value it holds; `Computed` a figure worked out from other facts
(chapter M4); `Relation` a link to another kind, with how many sit on each side and the name it is read by
from the other end (chapter M3); `unit` says that the amount is in the company's currency. Every answer of
the examples is here: the meaning example 1 read, the default stage `lead` and the default probability 0.1
the exercises read, the attributes `title`, `stage` and `owner`. Even in Python the class is only how the
module writes the entity type down. Installing the module stored what it says in the database, and from
then on Python reads it from there, as Smalltalk does:
`semantic(snapshot).describe("erp.Opportunity")["meaning"]` answers the same words as example 1, and a
Python `Version` of deal 1 has `entity.name`, the same cell name as `deal cell`. Python compares two
readings as example 2 does: `==` holds when the entity and the stored record read are the same. And
`expected_close` is not in this class at all: it comes from the module `erp_unknown`, as example 3 found.
`proto_db` goes further: an entity type can be stated as data alone, with no class written in any language:
`proto_db` builds its record class from the catalog, and programs read it through the catalog. protoBaseST
will read every entity through one generic object; writing such kinds comes with writing the model (chapter
M12).

## Exercises

The solutions are in
[`examples/model/02_things_and_kinds_exercises.st`](../../../examples/model/02_things_and_kinds_exercises.st),
which checks them.

1. Deal 4 was written without a chance of winning. Read its `probability` and say where the figure comes
   from.
2. Deals 1 and 4 are both with Northgate Trading, and both name Lena Ruiz as their contact. Is that one
   person or two equal ones? Ask in a way that cannot be fooled by equal facts.
3. Lena Ruiz's `company` reads "Northgate Trading", and the database also keeps a company of that name. Is
   her `company` that company?

The solutions start as example 1 does, with `view` and `ann`; `deal1` and `deal4` are Ann's deals
numbered 1 and 4, found by their number (the program file holds those lines).

**Solutions.**

<!-- example: examples/model/02_things_and_kinds_exercises.st -->
```smalltalk
"Exercise 1: deal 4's probability, never written, reads its kind's default."
probability := (view describe: 'erp.Opportunity') attributeNamed: 'probability'.
deal4 probability printNl.
lesson check: 'exercise 1' is: deal4 probability equals: (probability at: 'default').
```

1. 0.1. Nothing was written for deal 4's `probability`, so it reads the default its entity type states,
   which `describe:` shows (the `default=Decimal("0.1")` of the Python class). The figure comes from the
   kind in the database, not from the deal and not from an accessor's code.

<!-- example: examples/model/02_things_and_kinds_exercises.st -->
```smalltalk
"Exercise 2: one contact or two equal ones? Ask their cells."
deal1 contact name displayNl.
lesson check: 'exercise 2' is: deal1 contact cell equals: deal4 contact cell.
```

2. One person. The two deals' contacts are kept in the same cell, so they are the same entity; equal names
   alone would not have told you. Two persons with the same name would have two cells.

<!-- example: examples/model/02_things_and_kinds_exercises.st -->
```smalltalk
"Exercise 3: a person's company is a plain value, not the company entity of that name."
company := (view describe: 'erp.Person') attributeNamed: 'company'.
lesson check: 'exercise 3, a String, not a link' is: (company at: 'value_type') equals: 'str'.
companyName := deal1 contact company.
northgate := ((view extentOf: 'erp.Company') where: ((PBAttr named: 'name') eq: companyName)) members first.
lesson check: 'exercise 3, an entity carries the same words' is: northgate name equals: companyName.
```

3. No. Ask the model: the attribute `company` of `erp.Person` holds a `str`, a plain value, not an entity.
   The company Northgate Trading is an entity of its own, with a cell, and its `name` happens to be the same
   words. Rename the company and Lena Ruiz's `company` still reads the old name: the two are kept apart, and
   only the words connect them. This is a small copy that can drift inside the tutorial's own model. The
   model does not prevent it, and nothing flags it when it happens. What the model does is make it
   visible: it says that `company` holds a plain value, so a reader who asks knows that the words are a
   copy of the company's name, not the company. The cure is a link from the person to the company
   entity, the subject of chapter M3; the tutorial ERP keeps the plain value, and the model says so.

## What this does not do

- **Nothing runs yet.** The programs are written against the read calls protoBaseST does not have yet; today
  they print a `SKIP:` line. protoBaseST does not yet open a database that a recent `proto_db` wrote
  ([`not-done.md`](../../not-done.md)).
- **It only reads.** No program here changes an entity or an entity type; Ann's review was made by
  `build_erp.py`, in Python. An entity read from the database refuses to be changed in place; changes will be
  written through the database once protoBaseST writes the model.
- **No class per entity type yet.** Once protoBaseST reads the model, every entity reads through one generic
  object, `PBEntityVersion`, whose accessors are the attribute names. Whether a Smalltalk class per entity
  type comes later, and how kinds stated as data alone are written from Smalltalk, is not decided yet.
- **Example 3's first check assumes the image has no class `Opportunity`.** The Smalltalk code of the module
  `erp_model` names its classes after the module (`ErpModelOpportunity`), so it brings none; if that ever
  changed, the check would change, and what the example shows would not.
- **The cell name is not a business key.** It is drawn at random when the entity is made and differs from
  one build to the next; find an entity by what the business knows (a login, a number) and compare cells
  to tell whether two readings are of the same one.

*For maintainers:* "reading the model" is phase 3 (protoBaseST 0.5.0) and "writing the model" phase 5
(0.7.0) of the rc6 parity programme, and the Pending marker under the title is the step the sync guard
checks; a "recent `proto_db`" is 2.0.0rc5 or later; the read calls are those of
`docs/superpowers/specs/2026-12-18-read-api-sketch.md`, whose open point 2 is the class-per-type question;
kinds stated as data alone are `proto_db`'s decision D110.
