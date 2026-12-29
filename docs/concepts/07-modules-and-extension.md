# Modules and extension

[Concept guide](README.md) · previous: [One truth, many consumers](06-one-truth-many-consumers.md) · next:
[Preconditions](08-preconditions.md)

> **Status:** the part of this idea that reads (which modules a database lists, the order they are searched in,
> and the answer a name gets) runs in protoBaseST, on a database Python wrote, and so does reading a deal through
> its kind (protoBaseST reads the model from 0.5.0); installing a module from Smalltalk runs too (in this source
> tree; not yet released, planned as 0.7.0).

## A situation in the ERP

The sales team owns what an opportunity is: its number, its title, its amount, its stage. The reporting team
wants every deal to answer a short label, "#1 ERP licences (lead)", and to show its figures in pesos. Later the
CRM team wants the label to add the expected value, and its figures in dollars. Neither team may edit the sales
team's code, and the CRM team does not want to copy the reporting team's label to extend it.

In one program the usual answer is a subclass per team. Then two programs disagree: the one that loaded the CRM
code labels deals in dollars, the one that did not labels them in pesos, and a Python report knows neither
subclass. Each answers with confidence, and nothing says which teams' additions apply to the deals.

## The idea in plain words

**The database keeps the names of the units of code that apply to it, not the code.** Each team writes its
additions as a named unit of code. The database lists, by name, the units it was built with; each language
(Python, Smalltalk) supplies its own code for each name. A program that has no code for a name the database lists
refuses to answer, rather than answer without it.

A unit **adds** to a kind of thing; it does not replace the kind, and it does not make a new kind. A deal stays an
opportunity. A unit adds definitions under the kind's name: a method, such as the label, or a plain value to
answer when nothing more specific does, such as the currency.

**Every reader computes one order from the list of names.** A unit comes after the units it depends on; when two
units do not depend on each other, the one whose name sorts first comes first. The order in which the units were
installed plays no part, so two databases that installed the same units in different orders are read in the same
order, by every program, in every language.

**A name is searched along that order, from the unit loaded last to the first.** The first definition found
answers. It hides the definitions of the same name in the units loaded before it, without removing them: a
definition can call the next one the search would reach after it, with the same deal, so the CRM team's
label is the reporting team's label plus a few words, without a copy.

## Their names

- A named unit of code that adds definitions is a **registry module**; the database's list of them is its module
  list.
- The name the modules add to, such as `erp.Opportunity`, is a **registry name**. It is the kind's name, seen from
  the modules' side.
- What one module adds to one registry name is its **extension**. Each method or value it adds is a
  **definition** of that name, in the modules' sense: what the name answers. (The word has a second sense in
  the tutorial, a business term's meaning written in words, chapter M1; the glossary gives both.) A
  definition that is a value, not a method, is a **data default**.
- Every module list starts with `base`, the module that comes first in every load order and that the others
  may extend too.
- The order every reader computes from the list is the **load order**. The modules of one list, loaded in that
  order, make up a **registry**.
- The message by which a definition calls the next one in the order, the one it overrides, is **`inherited`**.

The model tutorial's glossary defines each, with its nearest Smalltalk idea.

```text
  the database stores        each language supplies         every reader computes
  ------------------         ----------------------         ---------------------
  module list:               code for each name:            load order:
    base                       Python:    erp_labels.py       base
    erp_model                  Smalltalk: erp_labels.st       erp_model
    erp_labels                                                erp_labels
    erp_crm                                                   erp_crm

  a deal asked for its label searches erp.Opportunity's extensions, the module loaded last first:
    erp_crm's label answers   erp_labels' label        ", expected 6000.0 USD"
                              "#1 ERP licences (lead)"  +  (its own words)
                              (reached with inherited)
```

## The pitfall: a module is not a subclass

A Smalltalker hears "a module overrides a method and calls the one it replaces" and thinks "subclass and super
send". Much is familiar: a name is looked up along an order, and a definition can reach the one it replaces.
What differs:

- **Nobody subclasses anything.** Every module adds to the same name, and there is no "CRM opportunity" kind.
- **The order is computed from the list, not from who loaded what last.** In an image, a package that redefines
  another package's method replaces it, and whichever loaded last wins. Here the order comes from the names and
  their dependencies alone.
- **Nothing is lost.** Every module's definition stays in the order, and the next one can still reach it.
- **The list is in the database.** It is versioned with the data: an earlier version of the database is read with
  the modules it listed then.

## Why it matters

The question "which label is this deal's?" had one answer per program. Once the list of modules is kept in the
database, it has one answer: the one the listed modules give, in the order every reader computes. A program that
lacks one of them says so instead of guessing.

## Where it runs

The model tutorial makes this idea run in chapter
[M8 (Modules and extension)](../tutorial/model/08-modules-and-extension.md). See
[From idea to chapter](README.md#from-idea-to-chapter).
