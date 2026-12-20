# M8. Modules and extension

> **Pending:** the code of this chapter runs from phase 2, except example 2, which runs from phase 3 (protoBaseST 0.5.0) and skips until then.

[Model track](README.md) · [Glossary](glossary.md) · concept page:
[Things, kinds and facts](../../concepts/02-things-kinds-and-facts.md) · previous: chapter M7 · next:
chapter M9.

Programs: [examples/model/](../../../examples/model/README.md), the four files
`08_modules_and_extension_*.st`.

M2's third example met a module, `erp_unknown`, that added a fact, `expected_close`, to a kind another
module had declared. This chapter shows how modules add to a kind, here with methods and defaults rather
than facts, on a smaller database; facts added this way are read from phase 3, with the rest of the entity
reads. It shows how several teams add to one kind of thing without editing each other's code, how every
reader agrees on whose addition answers, and where a Smalltalker's knowledge of inheritance helps and where
it misleads.

## The problem

The ERP's sales team owns the kind `erp.Opportunity`: its module, `erp_model`, says what an opportunity is
and which facts it carries. Two other teams want more from it. The reporting team wants every deal to
answer a short label, "#1 ERP licences (lead)", and a currency for its figures, Argentine pesos. The CRM
team, later, wants the label to say the expected value too, and its figures in US dollars. Neither team may
edit the sales team's code, and the CRM team should not copy the reporting team's label to extend it.

In an image the usual answer is a subclass: the reporting team writes a subclass of the sales team's class,
the CRM team a subclass of that one, and each program instantiates whichever subclass it knows about. Then
two images disagree. One loaded the CRM code and labels deals in dollars; another did not and labels them
in pesos; a Python program reading the same database knows neither subclass. Which label is the deal's?
Each image answers with confidence, and nothing in the database says which teams' additions apply to it.

**The idea, in plain words.** Each team writes its additions as a named unit of code. A unit does not
replace the kind or subclass it; it adds definitions to the kind under the kind's name: a method, such as
the label, or a plain value to answer when nothing more specific does, such as the currency. The database
lists, by name, the units it was built with. From that list alone, every reader computes one order: a unit
comes after the units it depends on, and ties are broken by name, so the order does not depend on who
installed what first. When a deal is asked for its label, the definitions are searched in that order, the
newest first, and the first one found answers. A newer definition can call the one it replaces, with the
same deal, so the CRM team's label is the reporting team's label plus a few words. A reader that lacks the
code of a unit the database lists refuses to answer rather than answer without it.

**Its name.** A named unit of code that adds definitions is a [**registry module**](glossary.md) (M1
called it a module; "registry" says that its definitions are found through the database's list). The
dotted name the modules add to, `erp.Opportunity`, is a [**registry name**](glossary.md): it is not a
class in any language. What one module adds to a registry name is its [**extension**](glossary.md); a
method or a plain value it defines is a definition, and a definition that is a value, not a method, is a
[**data default**](glossary.md). The order every reader computes from the list is the
[**load order**](glossary.md). The module that every list starts with, and whose registry name every search
ends at, is [**base**](glossary.md). A record names what it falls back on, other records or registry
names, as its [**parents**](glossary.md), in order; the order in which the record, its parents and the
registry names they reach are searched, each once, is its [**linearization**](glossary.md), computed by a
rule called [**C3**](glossary.md) (below). A newer definition reaches the one it replaces with the message
`inherited`, the last term of this chapter: [**inherited**](glossary.md). And for each registry
name the modules introduced, the database keeps a stored record whose one parent is that name: its
[**catalog object**](glossary.md), a record you can ask what the modules define for the kind.

**C3, in plain words.** A record may name several parents, and each parent states an order of its own:
the registry name `erp.Opportunity` comes before base, because base is every name's last parent. C3 merges
all those orders into one that keeps each of them; Python orders the superclasses of a class with the same
rule. When no single order can keep them all, C3 has no answer, and `proto_db` refuses: a name is never
looked up in some arbitrary order. Example 3 meets that refusal.

**For a Smalltalker.** Much of this is familiar: a method found by looking along an order, a newer method
calling the one it overrides, a package adding methods to another package's class. What differs is what
the order is made of, who fixes it, and where it is recorded; the section
[Modules are not subclasses](#modules-are-not-subclasses) below goes through it.

### When another program installs a module

This part has no example program: it needs two writers, and a module installed by one of them between two
transactions of the other, which a single program cannot stage. The examples below read through a
snapshot: one version, read with the modules it lists, whatever happens to the database afterwards. A
program that works with the database as it is now uses a transaction instead: a transaction reads the
newest version when it starts, and is also how a program writes. While your program runs, another program,
in Python or in Smalltalk, may install a module and change the list. A process that answered with the list
it loaded at the start would mix today's data with yesterday's modules; one that rebuilt its registry
silently, in the middle of its work, would change answers under its own feet.

protoBaseST does what `proto_db` does. The first transaction of a database in a space ties the database to
the module list it read; that tie is the database's [**binding**](glossary.md), and the registry built for
that list is shared by every later transaction on it. The lists a space has bound are its
[**adopted lists**](glossary.md): a transaction that reads a version whose module list the space has
adopted reads with that list's registry. Suppose another program installs `erp_crm` after this space bound
the list `'base' 'erp_model' 'erp_labels'`. A transaction that starts afterwards reads a version whose
module list the space never adopted. It still starts and reads stored values, but its first lookup that
needs the registry is refused, naming both lists and the way out:

```text
Database 'erp': registry built for modules ['base', 'erp_model', 'erp_labels'] but the database lists ['base', 'erp_model', 'erp_labels', 'erp_crm']; there is no automatic rebuild: call PBObjectSpace >> reloadRegistry: 'erp' to rebuild it
```

The lists are written as Python writes them, and the sentence is `proto_db`'s, with the Smalltalk name of
the recovery. `space reloadRegistry: 'erp'` reads the list the database holds now, builds the registry for
it and binds the database to it; the next transaction reads `currency` as `'USD'`. The reload is a
decision your program makes, at a moment it chooses, never something that happens to it.
`examples/model/run_with_modules_database.sh` stages exactly this, with `proto_db` as the other program,
and checks the text above and the `'USD'` after the reload.

**What to try.** With the database of the examples, start a transaction, `tr := db newTransaction`, and
ask `tr registry key`: the four modules, the list the space has just bound. Then send
`space reloadRegistry: 'erp'`, where `space` is the `PBObjectSpace` the database was opened from: it answers
a registry with the same key, since nobody installed anything, and the next transaction reads with that new
registry (`db newTransaction registry` is the registry the reload answered).

## Examples

The programs read a small database written by
[`examples/model/build_modules.py`](../../../examples/model/README.md) with `proto_db` 2.0.0rc6, from the
directory in `PROTOBASEST_MODEL_MODULES`. It is the database of chapter 8 of `proto_db`'s storage tutorial:
`erp_model` was installed, then Ann, her contact Pat and two deals were written, then `erp_labels`, then
`erp_crm`. The deals were written before the last two modules existed, and no record was rewritten when
they were installed. Every figure the chapter states was computed by `proto_db`, in Python, on that
database.

The modules are Python's `erp_labels` and `erp_crm` (shown in
[Where Python sees the same thing](#where-python-sees-the-same-thing)) and their Smalltalk versions,
which the programs import. protoBaseST ships them in `src/protobase/modules/`; `erp_labels.st` reads, after
its class comment:

<!-- module: src/protobase/modules/erp_labels.st -->
```smalltalk
Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpLabelsModule.
ErpLabelsModule class >> moduleName  ^ 'erp_labels'.
ErpLabelsModule class >> depends     ^ #('erp_model').
ErpLabelsModule class >> extensions  ^ { ErpLabelsOpportunity }.

"erp_labels.py:12-17 (@labels.extends('erp.Opportunity') class Opportunity)."
PBExtension subclass: #ErpLabelsOpportunity.
ErpLabelsOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpLabelsOpportunity class >> currency ^ 'ARS'.                       "a data default"
ErpLabelsOpportunity class >> label                                      "a method"
  ^ [:this | '#' , (PBCodec pyStr: this number) , ' ' , (PBCodec pyStr: this title) , ' ('
    , (PBCodec pyStr: this stage) , ')'].
```

A module is a class whose class side answers its name, the modules it depends on and its extensions. An
extension is a class whose class side says which registry name it extends; every other class-side method
it defines is one definition, named by its selector. A definition that answers a block is a method; any
other answer is a data default. The block takes the receiver first, `this` (Python's `self`), because the
method does not belong to the deal's class: no class of the deal exists. Each value goes through
`PBCodec pyStr:`, which writes it as Python's f-string does (`str()`: a deal with no title reads `None`, a
number written as text shows without quotes, a date reads `2026-12-19`; each kind of value is checked against
Python's own `str()`), so the label answers what Python's answers. The first line loads the module
`erp_labels` depends on, so that a program loads a module and everything it needs with one line. And
`erp_crm.st`, which replaces both definitions and calls the label it replaces:

<!-- module: src/protobase/modules/erp_crm.st -->
```smalltalk
Import from: 'protobase/modules/erp_labels'.

PBModule subclass: #ErpCrmModule.
ErpCrmModule class >> moduleName  ^ 'erp_crm'.
ErpCrmModule class >> depends     ^ #('erp_labels').
ErpCrmModule class >> extensions  ^ { ErpCrmOpportunity }.

"erp_crm.py:11-16 (@crm.extends('erp.Opportunity') class Opportunity)."
PBExtension subclass: #ErpCrmOpportunity.
ErpCrmOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpCrmOpportunity class >> currency ^ 'USD'.
ErpCrmOpportunity class >> label
  ^ [:this | (PBCodec pyStr: this inherited label) , ', expected ' , (PBCodec pyStr: this expected) , ' '
    , (PBCodec pyStr: this currency)].
```

Both blocks are the shipped files, line for line: the documentation guard checks that each block is a
run of consecutive lines of its file. A program loads the
three modules with `Import from: 'protobase/modules/erp_crm'.`; the M8 programs name all three, so that
each one shows what it reads. Loading a module's file is what makes it known: from then on, every space in
the process can build a registry that lists it. Note the class names: `ErpLabelsOpportunity`,
`ErpCrmOpportunity`, never `Opportunity`. A Smalltalk class name is global in the image, and M2 showed why
the name of a kind must not become a class of its own.

### 1. Simple: the modules, their order, and who answers

<!-- example: examples/model/08_modules_and_extension_1_simple.st -->
```smalltalk
"The modules this version of the database lists, in the order every reader loads them."
registry := snap registry.
registry key printNl.
lesson check: 'the load order' is: registry key equals: #('base' 'erp_model' 'erp_labels' 'erp_crm').
```

`snap` is the newest version of the database, as M2's programs read it. `registry` answers the modules
that version lists, loaded: the runtime registry, from which every definition is found. Its `key` is the
load order. base comes first, though nobody installed it by hand: installing the first module put it
there. Then each module after the ones it depends on: `erp_labels` needs `erp_model`, `erp_crm` needs
`erp_labels`. A database that installed the same three modules in another order would read the same key.

<!-- example: examples/model/08_modules_and_extension_1_simple.st -->
```smalltalk
"The modules that extend erp.Opportunity, the module loaded last first."
chain := (registry chainOf: 'erp.Opportunity') collect: [:link | link module].
chain printNl.
lesson check: 'the chain of erp.Opportunity' is: chain equals: #('erp_crm' 'erp_labels' 'erp_model').
```

`chainOf:` lists the extensions of one registry name, newest first: `erp_crm`'s, then `erp_labels`', then
`erp_model`'s, the declaration of the kind itself. A name is searched along that list, and the first
extension that defines it answers.

<!-- example: examples/model/08_modules_and_extension_1_simple.st -->
```smalltalk
"The kind's catalog object, read through this version's modules, and the order its names are searched in."
entry := snap view: ((snap getRootObject: '__catalog') at: 'erp.Opportunity').
order := entry linearization.
lesson check: 'the record itself first' is: order first equals: entry record.
lesson check: 'then the kind, then base' is: (order copyFrom: 2 to: order size) equals: #('erp.Opportunity' 'base').
```

The catalog object of `erp.Opportunity` is kept in the database root `__catalog`; its one parent is the
registry name. A stored record does not know which modules to read it with, so the program asks the
version for a view of it, `snap view:`: the record as this version's modules see it. `linearization`
answers the order in which a name is searched: the record itself first (anything it holds wins), then
`erp.Opportunity`, then base, which every registry name reaches last.

<!-- example: examples/model/08_modules_and_extension_1_simple.st -->
```smalltalk
"Which currency, and which module's definition answered."
entry currency displayNl.
lesson check: 'the newest definition answers' is: entry currency equals: 'USD'.
lesson check: 'it is erp_crm''s' is: (entry resolve: 'currency') module equals: 'erp_crm'.
```

`entry currency` reads like an accessor, and nobody wrote one: the view searches the linearization for
`currency`. The record holds none; `erp.Opportunity`'s chain has two, and the newest, `erp_crm`'s `'USD'`,
answers. `resolve:` answers the same search as a description of what was found: the value, its kind (a
data default here), where in the linearization it was found, and the module whose definition it is.

### 2. Realistic: a label two modules write

The deal's label is a method of `erp_crm` that calls the one of `erp_labels` it replaces. The program
finds deal 1 as M2's programs find a deal, and asks it:

<!-- example: examples/model/08_modules_and_extension_2_realistic.st -->
```smalltalk
"Deal 1 today, with erp_model, erp_labels and erp_crm."
now := (db snapshotAt: db history first) model.
deal := ((now extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1)) members first.
deal label displayNl.
lesson check: 'erp_crm''s label, around erp_labels''' is: deal label equals: '#1 ERP licences (lead), expected 6000.0 USD'.
lesson check: 'the label is erp_crm''s' is: (deal resolve: 'label') module equals: 'erp_crm'.
```

The label is "#1 ERP licences (lead), expected 6000.0 USD", as Python prints it. Follow it from the
outside in. `deal label` found `erp_crm`'s definition first, and ran its block with `this` the deal.
`this inherited label` continued the search after `erp_crm`'s extension, with the same deal, and found
`erp_labels`' definition, which answered "#1 ERP licences (lead)": the deal's number, title and stage
(`lead`, the kind's default, since the deal was written without a stage). Back in `erp_crm`'s block,
`this expected` read the expected value the kind computes (12000 at a chance of 0.5), and `this currency`
searched from the start again, so it found `erp_crm`'s own `'USD'`, not `erp_labels`' `'ARS'`. That last
point matters: a name sent to `this` is always searched from the start, so a later module's definition
wins even inside an earlier module's method.

<!-- example: examples/model/08_modules_and_extension_2_realistic.st -->
```smalltalk
"The same deal, read as the database was before erp_crm was installed: the modules of then."
before := (db snapshotAt: (db history at: 2)) model.
dealBefore := before entityAt: deal cell.
dealBefore label displayNl.
lesson check: 'erp_labels'' label alone' is: dealBefore label equals: '#1 ERP licences (lead)'.
lesson check: 'and its currency' is: dealBefore currency equals: 'ARS'.
lesson check: 'one deal, one cell' is: dealBefore cell equals: deal cell.
```

The second newest version is the one before `erp_crm` was installed; its list ends with `erp_labels`.
Read there, the same deal, in the same cell, labels itself "#1 ERP licences (lead)" and answers `'ARS'`.
Each version of the database is read with the modules it lists, so an old version is never mixed with
today's definitions. The deal's record is the same in both versions: nothing about the deal changed, only
the list of modules.

### 3. At an edge: two refusals, each named

<!-- example: examples/model/08_modules_and_extension_3_edge.st -->
```smalltalk
"Module code is in the image, under its own names; the kind's name is not a class."
lesson check: 'the image has no class Opportunity' is: (Smalltalk includesKey: #Opportunity) equals: false.
```

The program imported the three modules: the image now holds `ErpCrmModule`, `ErpCrmOpportunity` and
their siblings, code that adds to the kind. It still holds no class `Opportunity`, M2's lesson intact.

<!-- example: examples/model/08_modules_and_extension_3_edge.st -->
```smalltalk
"A record, in memory, that puts base before erp.Opportunity."
odd := snap view: (PBObject withAll: #() parents: #('base' 'erp.Opportunity')).
lesson check: 'no order can satisfy it' signals: PBValidationError containing: 'Inconsistent parent hierarchy: no C3 linearization can order' during: [odd currency].
```

The record is built in memory and never saved. Its parents say "base, then `erp.Opportunity`"; the name
`erp.Opportunity` says "me, then base". No order keeps both, so C3 has no answer, and the first lookup is
refused with `proto_db`'s own words: "Inconsistent parent hierarchy: no C3 linearization can order
registry name 'base', registry name 'erp.Opportunity'". The fix is the order the name already states:
`#('erp.Opportunity' 'base')`, or simply `#('erp.Opportunity')`, since base comes last anyway.

<!-- example: examples/model/08_modules_and_extension_3_edge.st -->
```smalltalk
"A process restricted to three of the four modules the database lists."
partial := (PBObjectSpace storage: (PBFileStorage path: path) modules: { PBBaseModule. ErpModelModule. ErpLabelsModule }) openDatabase: 'erp'.
lesson check: 'the refusal names erp_crm' signals: PBNotSupportedError containing: 'Database ''erp'' lists modules this process cannot load: Module ''erp_crm''' during: [(partial snapshotAt: partial history first) registry].
```

`storage:modules:` opens the space with only the module classes given, as a process would that was
deployed without the CRM team's code. The database lists `erp_crm`; this process has no Smalltalk version
of it, so it cannot build the registry, and says which module is missing. It does not answer with the
modules it has: a label without `erp_crm` would be the reporting team's, confidently wrong. Python refuses
the same database in the same words up to the cause ("cannot be imported from …" there, no Smalltalk
version here). As in Python, reading the stored records themselves needs no registry, and the database
opens: the refusal comes at the first lookup that needs the modules, here the `registry` the program asks
for.

## Ask the model

The question: **"Which modules shape an opportunity in this database, in what order, and whose definition
of the currency do I get?"**

The database answers. Its module list, loaded, gives the load order: base, `erp_model`, `erp_labels`,
`erp_crm` (example 1). The chain of `erp.Opportunity` gives the modules that extend the kind, newest
first: `erp_crm`, `erp_labels`, `erp_model`. `resolve: 'currency'` on the kind's catalog object answers
`'USD'`, a data default, from `erp_crm`. Asked of an earlier version, the same questions answer with the
modules of then: three modules, `'ARS'` from `erp_labels` (exercise 1). And a process that lacks one of the
listed modules learns which one, instead of an answer that silently leaves it out (example 3).

## The copy that drifts

The tempting copy is the problem's: a subclass per team or per customer, kept in one image.
`Opportunity subclass: #LabelledOpportunity`, then `LabelledOpportunity subclass: #CrmOpportunity`, and a
factory that decides which class to instantiate. It works in the image that holds all three. Then a
customer needs the CRM label but not the peso default, and a fourth subclass copies half of one and half of
another. A second image loads only the first two classes, and labels the same deals in pesos. The Python
reports, the assistant and every other image see none of it: the decision of which additions apply to a
deal is made by each image's factory, and recorded nowhere.

The model prevents it by keeping the decision in the database. The database lists the modules that apply,
by name, and every reader computes the same order from that list. A reader that lacks one of them refuses
instead of answering without it. An earlier version is read with the modules it listed, so a report on
last year's data does not borrow this year's rules. The code of a module is still code, one version per
language; what the database fixes is which modules apply and in which order.

### Modules are not subclasses

A Smalltalker hears "a module overrides a method and calls the one it replaces" and thinks "subclass and
super send". Much is familiar:

- **Lookup along an order.** A name is searched along a list, and the first definition answers, as a
  message is looked up along the superclass chain.
- **A newer definition calling the older one.** `this inherited label` reaches the definition it
  replaces, as `super label` does.
- **Extending someone else's code.** A module adds definitions to a kind another module declared, as a
  package adds extension methods to another package's class.
- **Open recursion.** A name sent to `this` is searched from the start, so a later definition wins even
  inside an earlier one's method, as a self send reaches a subclass's override.

What differs:

- **Nobody subclasses anything.** Every module extends the same registry name, `erp.Opportunity`. There
  is no `CrmOpportunity` kind: a deal is an `erp.Opportunity`, and the modules listed decide what it
  answers.
- **The order comes from the set of modules.** In an image, the superclass chain is fixed by who wrote
  which subclass, and an extension method is replaced by whichever package loaded last. Here the load order
  is computed from the list of modules alone: dependencies first, ties by name. Install the same modules in
  another order and every reader still gets the same order.
- **Nothing is lost.** A Smalltalk extension method that redefines a selector replaces the old method; the
  old one is gone. Here every module's definition stays in the chain, and `inherited` reaches it.
- **`inherited` is not `super`.** `super` starts from the superclass of the class where the method is
  written, fixed when it is compiled. `inherited` continues from the running extension's place in this
  record's linearization, which depends on the modules the version lists.
- **The record can hold its own.** An attribute stored in the record answers before any module's
  definition (exercise 2). An instance variable never overrides a method in Smalltalk.
- **The list is in the database.** Which modules apply is stored with the data, versioned with it, and read
  by Python and Smalltalk alike. The definitions themselves are code, one version per language: the
  database stores the names, and each language maps a name to its own module.

## Where Python sees the same thing

`proto_db` wrote this database, and its chapter 8 ("Extensible models and the runtime registry") is the
one this chapter follows. The module `erp_labels`, from `examples/tutorial/erp_labels.py` at the tag
`v2.0.0rc6`:

<!-- python: examples/tutorial/erp_labels.py -->
```python
labels = module("erp_labels", depends=("erp_model",))


@labels.extends("erp.Opportunity")
class Opportunity:
    currency = "ARS"                                  # a data default

    def label(self):                                  # a method
        return f"#{self.number} {self.title} ({self.stage})"
```

And `erp_crm`, from `examples/tutorial/erp_crm.py`:

<!-- python: examples/tutorial/erp_crm.py -->
```python
crm = module("erp_crm", depends=("erp_labels",))


@crm.extends("erp.Opportunity")
class Opportunity:
    currency = "USD"

    def label(self):
        return f"{self._super().label()}, expected {self.expected} {self.currency}"
```

`module(name, depends=...)` declares the module; `@labels.extends("erp.Opportunity")` makes the class
below it an extension of the registry name. The class is a container for definitions and is never
instantiated: a class attribute is a data default, a function a method. `self._super()` is Python's
`inherited`. Python can call each container class `Opportunity` because a Python class name belongs to its
file; a Smalltalk class name belongs to the whole image, which is why the Smalltalk versions are named
`ErpLabelsOpportunity` and `ErpCrmOpportunity`. Python's chapter installs `erp_crm` and asks for the chain,
as example 1 does:

<!-- python: examples/tutorial/08_extensible_models.py -->
```python
db.run(lambda tr: tr.install_module("erp_crm"))
with db.new_transaction() as tr:
    print("this process: ", semantic(tr).get(deal).label())
    print([extension.module for extension in tr.registry.chain("erp.Opportunity")])
```

It prints the label of example 2, "#1 ERP licences (lead), expected 6000.0 USD", and
`['erp_crm', 'erp_labels', 'erp_model']`. The database records `('base', 'erp_model', 'erp_labels',
'erp_crm')` as its module list; Python maps each name to a Python module (its `modules_mapping`), protoBaseST
to a Smalltalk module class. One list, two languages, the same order.

One difference is deliberate. A Python record read from an old version outside `with snapshot:` resolves
with the modules the process has bound, today's: Python's chapter 8 prints "old data, today's modules" for
it, and only inside `with snapshot:` (or a semantic session over the snapshot) does it use the modules of
its own version. protoBaseST has no implicit reader: a record is always read through a reader the program
names. Through a version, `snap view:`, it is read with the modules that version lists, as example 2 and
exercise 1 do; through a transaction, `tr view:`, with the transaction's binding; and through the space
itself, `space view:`, with the one list the space has bound, the closest to Python's "today's modules".

## Exercises

The solutions are in
[`examples/model/08_modules_and_extension_exercises.st`](../../../examples/model/08_modules_and_extension_exercises.st),
which checks them. They start, as example 1 does, with `db` and `snap`, the newest version.

1. Read the database as it was just before `erp_crm` was installed. Which modules does it list, and what
   does the kind's catalog object answer for `currency`?
2. Build, in memory, a record whose one parent is `erp.Opportunity` and which holds its own `currency`,
   `'EUR'`. What does it answer for `currency`, and where was it found?
3. Which module's definition answers `label` on the kind's catalog object, and is it a method or a data
   default? What does a name that no module defines answer?

**Solutions.**

<!-- example: examples/model/08_modules_and_extension_exercises.st -->
```smalltalk
"Exercise 1: the version before erp_crm was installed, with the modules it lists."
before := db snapshotAt: (db history at: 2).
before registry key printNl.
lesson check: 'exercise 1, its modules' is: before registry key equals: #('base' 'erp_model' 'erp_labels').
entry := before view: ((before getRootObject: '__catalog') at: 'erp.Opportunity').
lesson check: 'exercise 1, its currency' is: entry currency equals: 'ARS'.
```

1. Three modules, base, `erp_model` and `erp_labels`; `currency` is `'ARS'`, `erp_labels`' data default.
   `db history` lists the versions newest first, and the second is the one before `erp_crm`. Its registry
   is built from its own list, so `erp_crm`'s definitions are not in it.

<!-- example: examples/model/08_modules_and_extension_exercises.st -->
```smalltalk
"Exercise 2: a record of one's own, in memory, with its own currency."
local := snap view: (PBObject withAll: { 'currency' -> 'EUR' } parents: #('erp.Opportunity')).
lesson check: 'exercise 2, its own value' is: local currency equals: 'EUR'.
lesson check: 'exercise 2, found in the record' is: (local resolve: 'currency') kind equals: #own.
lesson check: 'exercise 2, at position 0' is: (local resolve: 'currency') position equals: 0.
```

2. `'EUR'`, found in the record itself, before any module: its kind is `#own`, at position 0, the first
   place of the linearization. What a record holds shadows every module's definition. That is also why a module's data
   default is a default: the record, or a later module, may replace it.

<!-- example: examples/model/08_modules_and_extension_exercises.st -->
```smalltalk
"Exercise 3: who answers label, and what a name nobody defines answers."
entry := snap view: ((snap getRootObject: '__catalog') at: 'erp.Opportunity').
found := entry resolve: 'label'.
lesson check: 'exercise 3, a method of erp_crm' is: { found kind. found module } equals: #(#method 'erp_crm').
lesson check: 'exercise 3, a miss' isTrue: (entry resolve: 'zz_missing') isMiss.
```

3. `erp_crm`'s, a method. A name no module defines is a miss: `resolve:` says so (`isMiss`), as Python
   answers `None` for it. A miss is not an error; a missing module is (example 3).

## What this does not do

- **Example 2 waits for phase 3.** In phase 2, descriptors are declared and their catalog records compared;
  computing values and reading entities wait for phase 3; installing waits for phase 5. Example 2 reads a
  deal as an entity (`extentOf:`, the stage default) and its label reads the computed `expected`, so it
  skips until phase 3 (protoBaseST 0.5.0). Its first check also needs the Smalltalk `erp_crm` to print the
  expected value as Python does, "6000.0": that is not verified until it runs.
- **Kinds declared through modules.** The facts a kind carries (`number`, `stage`, `amount`) are declared in
  `erp_model`, each by a [**descriptor**](glossary.md): a declaration of one attribute, a stored fact with
  its default or a value computed from others. The Smalltalk `erp_model` declares them on the class side
  (`descriptors`), and protoBaseST compares what it declares with the catalog record `proto_db` stored for
  the module. Reading a deal's facts through the kind, and computing `expected`, come with phase 3; reading
  the computed value through a view is refused until then (`PBNotSupportedError`). Declaring a whole model in
  Smalltalk and installing it is chapter M7.
- **It only reads.** Installing a module, writing a module list or a catalog object belongs to phase 5
  (protoBaseST 0.7.0, chapter M7); the database here was written by `build_modules.py`, in Python. A record
  with parents is built in memory; saving one is refused until then
  ([`not-done.md`](../../not-done.md)). For the same reason a space adopts a new list only through
  `reloadRegistry:`: adopting the list of an install the space itself made is phase 5's.
- **The code is per language.** The database stores module names, not code. The Smalltalk `erp_crm` and
  the Python `erp_crm` are two programs kept in step by people. protoBaseST compares what they declare
  (names, dependencies, registry names, definitions and descriptors) with Python's, and, for `erp_labels`'
  label, what the method answers on the records `proto_db`'s recorded answers cover; what `erp_crm`'s label
  answers is not verified until phase 3 computes `expected`.
- **Running the programs needs Python.** The database is written by `proto_db` 2.0.0rc6, so the programs
  skip when `PROTOBASEST_MODEL_MODULES` is not set. `examples/model/run_with_modules_database.sh` builds the
  database with the pinned `proto_db` (`tests/interop/setup_venv_rc6.sh`) and runs every program of this
  chapter that is not pending, and checks the section on a second writer against a real one; the test runner
  runs that script (and not the programs themselves), and skips it without that environment.
