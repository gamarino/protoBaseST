# M8. Modules and extension

> **Status:** draft. Every program of this chapter runs: examples 1 to 3 and the exercises against a database
> Python wrote, and section 4, on installing, against databases it writes from Smalltalk (in this source tree,
> not yet in a release: planned as protoBaseST 0.7.0).

[Model track](README.md) · [Glossary](glossary.md) · [Reading the Smalltalk](reading-smalltalk.md) · concept
page: [Modules and extension](../../concepts/07-modules-and-extension.md) · previous:
[M7, Declaring a model in Smalltalk](07-declaring-a-model-in-smalltalk.md) · next:
[M9, Rules and how strongly](09-rules-and-how-strongly.md).

Programs: [examples/model/](../../../examples/model/README.md), the five files
`08_modules_and_extension_*.st` (the fifth installs modules from Smalltalk).

M1 called a module a named unit of a model, written as code and installed into the database. M2's third
example met one, `erp_unknown`, that added a fact, `expected_close`, to a kind another module had declared.
This chapter shows how modules add to a kind, here with methods and fixed values rather than facts, on a
smaller database. It shows how several teams add to one kind of thing without editing each other's code, how
every reader agrees on whose addition answers, and where a Smalltalker's knowledge of inheritance helps and
where it misleads.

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

**The idea, in plain words.** Start with what the database keeps: the names of units of code, not the code.
Each team writes its additions as a named unit of code, and the database lists, by name, the units that
apply to it. Python and Smalltalk each supply their own code for each name; a program that has no code for a
name the database lists refuses to answer, rather than answer without it.

A unit adds to a kind under the kind's name. It does not replace the kind and does not make a new one: a deal
stays an opportunity. What it adds are definitions: a method, such as the label, or a plain value to answer
when nothing more specific does, such as the currency.

From the list of names, every reader computes one order: a unit comes after the units it depends on, and two
units that do not depend on each other come in the order of their names. The order in which the units were
installed plays no part; example 1 shows two lists of the same names giving one order.

When a deal is asked for its label, the definitions are searched from the unit last in that order back to
the first, and the first one found answers. A definition can call the one it replaces, with the same deal, so
the CRM team's label is the reporting team's label plus a few words.

**Its name.** One term at a time, each with the example's instance:

- The named unit of code, `erp_labels` or `erp_crm`, is a [**registry module**](glossary.md). M1 called it
  a module; "registry" says that its definitions are found through the database's list.
- The dotted name the modules add to, `erp.Opportunity`, is a [**registry name**](glossary.md). It is
  spelled like M2's entity type `erp.Opportunity` because it is the same name, seen from the modules' side:
  the entity type says what an opportunity is and which facts it carries, and the registry name is where
  modules put definitions for it. That is how a deal reaches them: when `proto_db` reads a deal as an
  opportunity, it gives the deal the name of its kind as its last parent (below), never stored, so a name
  sent to the deal reaches the definitions under `erp.Opportunity`. protoBaseST reads deals the same way
  (example 2). The registry name is bound to no class in any language.
- What one module adds under one registry name is its [**extension**](glossary.md): `erp_labels`' extension
  of `erp.Opportunity` holds a `label` and a `currency`. Each thing it adds is a definition; a definition
  that is a value, not a method, is a [**data default**](glossary.md), as `currency` is. (It is not the
  default of a fact, such as M2's default stage `lead`, which the kind declares for every deal.)
- The order every reader computes from the list is the [**load order**](glossary.md), and the modules of one
  list, loaded in that order, are a [**registry**](glossary.md). The module every list starts with is
  [**base**](glossary.md); installing the first module adds it.
- The message by which a definition reaches the one it replaces is [**inherited**](glossary.md), as in
  `this inherited label`; example 2 shows it at work.

**How a name is searched.** In this chapter a record is one object in the database's form: named fields
and, if it names them, its parents. A deal's [stored record](glossary.md) (M2) is one; a program may also
build one in memory, which this chapter never saves. A record names what it falls back on, in order, as its
[**parents**](glossary.md): other records, or registry names. When a name is asked of a record, the record
itself is searched first, then its parents, then what they fall back on in turn, each once; that order is
the record's [**linearization**](glossary.md). Every registry name falls back on base last, so the
linearization of a record whose one parent is `erp.Opportunity` is: the record, `erp.Opportunity`, base.

**C3, in plain words.** A record can have several parents, and a registry name can have parents of its own.
In the ERP this happens when one kind is a special case of another: the module `erp_forecast` declares a key
contact as a special case of a person, so the registry name `erp.KeyContact` has `erp.Person` as a parent,
and a key contact's own definitions are searched before a person's. Each parent then states an order of its
own ("`erp.KeyContact`, then `erp.Person`, then base"; "`erp.Person`, then base"), and the linearization must
keep all of them. The rule that merges them is [**C3**](glossary.md); Python orders the superclasses of a
class with the same rule. When no single order keeps them all, C3 has no answer, and `proto_db` refuses: a
name is never looked up in some arbitrary order. Example 3 builds such a record on purpose to meet that
refusal.

**For a Smalltalker.** Much of this is familiar: a method found by looking along an order, a method
calling the one it overrides, a package adding methods to another package's class. What differs is what
the order is made of, who fixes it, and where it is recorded; the section
[Modules are not subclasses](#modules-are-not-subclasses) below goes through it.

## Examples

The programs read a small database written by
[`examples/model/build_modules.py`](../../../examples/model/README.md) with `proto_db` 2.0.0rc6, from the
directory in `PROTOBASEST_MODEL_MODULES`. It is the database of chapter 8 of `proto_db`'s storage tutorial:
`erp_model` was installed, then Ann, her contact Pat and two deals were written, then `erp_labels`, then
`erp_crm`. The deals were written before the last two modules existed, and no record was rewritten when
they were installed. Every figure the chapter states was computed by `proto_db`, in Python, on that
database. The code is Smalltalk; [Reading the Smalltalk of the model track](reading-smalltalk.md) explains
each form it uses.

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
other answer is a data default. The block takes the receiver first, `this` (Python's `self`): the deal the
label is asked of. It is a parameter, not `self`, because the method does not belong to a class of the
deal; no such class exists. `PBCodec pyStr:` turns each value into text as Python's `str()` does, so the
label reads the same in both languages. The first line loads the module `erp_labels` depends on, so that a
program loads a module and everything it needs with one line. The name the class side answers, `moduleName`,
is how a reader finds the code: for each name the database lists, it takes the loaded module class that
answers that name, and refuses when none does (example 3).

A data default cannot be a block: a class-side method that answers a block always defines a method, and a
block that takes no receiver is refused as soon as a registry that lists the module is built. Python has
the same rule from the other side: a function in the class is a method, and a lambda or any other callable is refused as a data default.
A data default is a plain value, the same for every deal that reaches it.

And `erp_crm.st`, which replaces both definitions and calls the label it replaces:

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
the process can build a registry that lists it (a space is the
place on disk a program opens, M0; section 3 of the examples shows one). Note the class names: `ErpLabelsOpportunity`,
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

`snap` is a [snapshot](glossary.md) of the newest version of the database, `snap := db snapshotAt: db history first`,
as M2's programs read it (`db history` lists the versions newest first).
`registry` answers the registry of the modules that version lists: the modules loaded, from which every
definition is found. Its `key` is the load order. base comes first, though nobody installed it by hand:
installing the first module put it there. Then each module after the ones it depends on: `erp_labels` needs
`erp_model`, `erp_crm` needs `erp_labels`. These three form a single line of dependencies, so only one order
is possible; the end of this example shows two modules that do not depend on each other.

<!-- example: examples/model/08_modules_and_extension_1_simple.st -->
```smalltalk
"The modules that extend erp.Opportunity, the module loaded last first."
chain := (registry chainOf: 'erp.Opportunity') collect: [:link | link module].
chain printNl.
lesson check: 'the chain of erp.Opportunity' is: chain equals: #('erp_crm' 'erp_labels' 'erp_model').
```

`chainOf:` lists the extensions of one registry name, last in load order first: `erp_crm`'s, then
`erp_labels`', then `erp_model`'s, the declaration of the kind itself. A name is searched along that list,
and the first extension that defines it answers.

<!-- example: examples/model/08_modules_and_extension_1_simple.st -->
```smalltalk
"The kind's catalog object, read through this version's modules, and the order its names are searched in."
entry := snap view: ((snap getRootObject: '__catalog') at: 'erp.Opportunity').
order := entry linearization.
lesson check: 'the record itself first' is: order first equals: entry record.
lesson check: 'then the kind, then base' is: (order copyFrom: 2 to: order size) equals: #('erp.Opportunity' 'base').
```

The program needs a record to ask, and it has no deal yet: reading deals as opportunities is example 2's.
For each registry name its modules introduced, the database keeps a stored record whose one parent is that
name: its [**catalog object**](glossary.md), kept under the name in the database root `__catalog` (a root is
a named entry point of the database). A record, stored or not, does not know which modules to read it with:
the list of modules belongs to a version of the database. So the program asks the snapshot for an
[**object view**](glossary.md) of it, `snap view:`: the record as this version's modules see it, which
answers messages by searching. The deals of example 2 need no `view:`: they are read through a snapshot's
`model`, which reads every deal with that snapshot's modules. `linearization` answers the order a name is
searched in: the record itself first (anything it holds wins), then `erp.Opportunity`, then base, which every
registry name reaches last.

<!-- example: examples/model/08_modules_and_extension_1_simple.st -->
```smalltalk
"Which currency, and which module's definition answered."
entry currency displayNl.
lesson check: 'the definition last in load order answers' is: entry currency equals: 'USD'.
lesson check: 'it is erp_crm''s' is: (entry resolve: 'currency') module equals: 'erp_crm'.
lesson check: 'it is a data default' is: (entry resolve: 'currency') kind equals: #data.
```

`entry currency` reads like an accessor, and nobody wrote one: the view searches the linearization for
`currency`. The record holds none; `erp.Opportunity`'s chain has two, and the first in the chain, `erp_crm`'s
`'USD'`, answers. `resolve:` answers the same search as a description of what was found: the value, the sort
of definition it is (the API calls it `kind`: `#data` for a data default, `#method` for a method, `#own`
for a value the record holds itself), where in the linearization it was found, and the module whose
definition it is.

Now the claim that matters most in this chapter: the order depends on the set of names, not on the order
they were installed in. The database's own three modules cannot show it, since their dependencies allow one
order only. So the program declares two more modules, for two teams that do not know each other: finance
wants figures in euros, export in Brazilian reais. Neither module depends on the other, and both define
`currency`:

<!-- example: examples/model/08_modules_and_extension_1_simple.st -->
```smalltalk
"Two teams that do not know each other: two modules, neither depending on the other, both defining currency."
PBModule subclass: #ErpFinanceModule.
ErpFinanceModule class >> moduleName  ^ 'erp_finance'.
ErpFinanceModule class >> depends     ^ #('erp_model').
ErpFinanceModule class >> extensions  ^ { ErpFinanceOpportunity }.
PBExtension subclass: #ErpFinanceOpportunity.
ErpFinanceOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpFinanceOpportunity class >> currency ^ 'EUR'.

PBModule subclass: #ErpExportModule.
ErpExportModule class >> moduleName  ^ 'erp_export'.
ErpExportModule class >> depends     ^ #('erp_model').
ErpExportModule class >> extensions  ^ { ErpExportOpportunity }.
PBExtension subclass: #ErpExportOpportunity.
ErpExportOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpExportOpportunity class >> currency ^ 'BRL'.
```

These two modules live only in this program: no database lists them and Python has no code for them, so a
database written by Python cannot list them (section 4 installs them from Smalltalk).
What the program can do is what a reader does with the list a
version holds: build a registry from a list of names. It builds two, from the same four names in the two
orders in which two databases could have installed them:

<!-- example: examples/model/08_modules_and_extension_1_simple.st -->
```smalltalk
"The same four names in the two orders two databases could have installed them in: each list builds a registry."
one := PBRegistry build: #('base' 'erp_model' 'erp_finance' 'erp_export') from: PBModuleDirectory image.
two := PBRegistry build: #('base' 'erp_model' 'erp_export' 'erp_finance') from: PBModuleDirectory image.
one key printNl.
lesson check: 'one load order from either list' is: two key equals: one key.
lesson check: 'the tie is broken by name' is: one key equals: #('base' 'erp_model' 'erp_export' 'erp_finance').
lesson check: 'erp_finance, last in load order, is searched first'
  is: ((two chainOf: 'erp.Opportunity') collect: [:link | link module]) equals: #('erp_finance' 'erp_export' 'erp_model').

"A record in memory whose one parent is the kind's name, searched through each registry."
record := PBObject withAll: #() parents: #('erp.Opportunity').
found := { PBResolution resolve: 'currency' in: record registry: one. PBResolution resolve: 'currency' in: record registry: two }.
lesson check: 'both registries answer EUR, erp_finance''s'
  is: (found collect: [:each | { each value. each module }]) equals: #(#('EUR' 'erp_finance') #('EUR' 'erp_finance')).
```

`PBRegistry build:from:` builds the registry of a list of names, taking each module's code from the image
(`PBModuleDirectory image`). Both lists give one load order: base, `erp_model`, then the two modules that
were waiting for nothing but `erp_model`, in the order of their names, `erp_export` before `erp_finance`.
That is the tie, and it is broken by name alone: by code point, so an upper-case letter sorts before a
lower-case one, and no team chooses it. `erp_finance`, last in load order, is first in the chain, so a
record whose parent is the kind's name answers `'EUR'` through either registry.
`PBResolution resolve:in:registry:` is the search a view makes, with the registry given by hand.

Two consequences for a team. A tie is decided by the module names, not by merit or by who installed last, so
two teams that both define `currency` and do not depend on each other have not agreed on anything: the one
whose name sorts last wins, silently. If one definition must come after the other, its module must depend on
the other, as `erp_crm` depends on `erp_labels`. And the database stores only the names: its list keeps them
in the order they happened to be installed, with each one's dependencies, but no reader uses that order;
every reader derives the load order from the names, every time. `proto_db` breaks ties the same way: its own
tests install two such modules in both orders in two databases, and both read the value of the module whose
name sorts last.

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
outside in, keeping track of where each search starts.

- `deal label` searches from the start of the deal's linearization. It finds `erp_crm`'s definition first,
  and runs its block with `this` the deal.
- `this inherited label` is two messages. `this inherited` answers a lookup that starts just after the
  extension whose method is running, here `erp_crm`'s; `label` is then sent to that lookup. The lookup searches
  with the same deal as receiver and finds `erp_labels`' definition, which answers "#1 ERP licences (lead)":
  the deal's number, title and stage (`lead`, the kind's default, since the deal was written without a
  stage). The lookup is not a value: it cannot be stored, and it is meant to be used at once, inside the
  method. Python's `self._super()` answers the same sort of lookup.
- Back in `erp_crm`'s block, `this expected` read the expected value the kind computes (12000 at a chance of
  0.5), and `this currency` searched from the start again, so it found `erp_crm`'s own `'USD'`, not
  `erp_labels`' `'ARS'`.

That last point matters: a name sent to `this` is always searched from the start, so the definition of the
module last in load order wins even inside the method of a module earlier in it. Only `this inherited`
starts further down.

What if nothing further down defines the name? Had `erp_labels`' label called `this inherited label`, the
lookup would have gone on to `erp_model`'s extension and then to base, and neither defines `label`: past the
last definition, `this inherited label` answers nil, a miss, as a name nobody defines does (exercise 3). It
is not an error, and the method goes on with nil.

Here the two languages part. Reading past the end matches: `self._super().label` answers `None`. But a
Python method calls the method it replaces, `self._super().label()`, and past the end that calls `None` and
raises `TypeError`. A Smalltalk unary message cannot tell a read from a call, so `this inherited label` is
both, and answers nil. With an argument, `this inherited label: x` past the last definition is refused,
since there is nothing to call, as Python's call fails. A method that may be the last definition should ask
first: `this inherited at: 'label'` answers nil there, and otherwise the method, ready to run with `value`;
Python's idiom is `if self._super().label:`. The [deviations](../../deviations.md#reading) record
this difference.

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
today's definitions. The deal's stored record is the same in both versions: nothing about the deal changed,
only the list of modules.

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

The record is built in memory and never saved; nobody would build it on purpose, and the example does so
only to meet the refusal. Its parents say "base, then `erp.Opportunity`"; the name `erp.Opportunity` says
"me, then base". No order keeps both, so C3 has no answer, and the first lookup is refused with `proto_db`'s
own words: "Inconsistent parent hierarchy: no C3 linearization can order registry name 'base', registry
name 'erp.Opportunity'". The fix is the order the name already states: `#('erp.Opportunity' 'base')`, or
simply `#('erp.Opportunity')`, since base comes last anyway.

<!-- example: examples/model/08_modules_and_extension_3_edge.st -->
```smalltalk
"A process restricted to three of the four modules the database lists."
partial := (PBObjectSpace storage: (PBFileStorage path: path) modules: { PBBaseModule. ErpModelModule. ErpLabelsModule }) openDatabase: 'erp'.
lesson check: 'the refusal names erp_crm' signals: PBNotSupportedError containing: 'Database ''erp'' lists modules this process cannot load: Module ''erp_crm''' during: [(partial snapshotAt: partial history first) registry].
```

The first line opens the database as every program does, from a [space](glossary.md) (the files on disk,
`PBObjectSpace`), but `storage:modules:` gives the space only the module classes listed, as a process
would that was deployed without the CRM team's code. The database lists `erp_crm`; this process has no
Smalltalk version of it, so it cannot build the registry, and says which module is missing. It does not
answer with the modules it has: a label without `erp_crm` would be the reporting team's, confidently wrong.
Python refuses the same database in the same words up to the cause ("cannot be imported from …" there, no
Smalltalk version here). As in Python, reading the stored records themselves needs no registry, and the
database opens: the refusal comes at the first lookup that needs the modules, here the `registry` the
program asks for.

### 4. Installing a module, in two orders

Until now the databases were written by Python, which installed the modules. A Smalltalk program installs
them too, with `installModule:` on a transaction. Installing writes the module's
name to the database's list (with `base` first, and any module it depends on that the list lacks) and the
descriptions of what it declares. The code stays in each program; only names and descriptions are stored.

<!-- example: examples/model/08_modules_and_extension_4_install.st -->
```smalltalk
"Two teams that do not know each other: two modules, neither depending on the other, both defining currency."
PBModule subclass: #ErpFinanceModule.
ErpFinanceModule class >> moduleName  ^ 'erp_finance'.
ErpFinanceModule class >> depends     ^ #('erp_model').
ErpFinanceModule class >> extensions  ^ { ErpFinanceOpportunity }.
PBExtension subclass: #ErpFinanceOpportunity.
ErpFinanceOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpFinanceOpportunity class >> currency ^ 'EUR'.
PBModule subclass: #ErpExportModule.
ErpExportModule class >> moduleName  ^ 'erp_export'.
ErpExportModule class >> depends     ^ #('erp_model').
ErpExportModule class >> extensions  ^ { ErpExportOpportunity }.
PBExtension subclass: #ErpExportOpportunity.
ErpExportOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpExportOpportunity class >> currency ^ 'BRL'.
```

<!-- example: examples/model/08_modules_and_extension_4_install.st -->
```smalltalk
"A second database, so that the two teams' modules can be installed in the other order."
other := space newDatabase: 'erp2'.
db run: [:tr | tr installModule: 'erp_finance'].
db run: [:tr | tr installModule: 'erp_export'].
other run: [:tr | tr installModule: 'erp_export'].
other run: [:tr | tr installModule: 'erp_finance'].
first := db snapshotAt: db history first.
second := other snapshotAt: other history first.
```

`installedModules` answers the list as the database holds it: in the order of the installs.

<!-- example: examples/model/08_modules_and_extension_4_install.st -->
```smalltalk
"Each database lists the names as they were installed; base and the dependency erp_model came with the first."
lesson check: 'the first list' is: db newTransaction installedModules asArray equals: #('base' 'erp_model' 'erp_finance' 'erp_export').
lesson check: 'the second list' is: other newTransaction installedModules asArray equals: #('base' 'erp_model' 'erp_export' 'erp_finance').
```

<!-- example: examples/model/08_modules_and_extension_4_install.st -->
```smalltalk
"One load order from either list, and so one answer."
lesson check: 'one load order' is: first registry key equals: second registry key.
currency := [:aSnapshot | (aSnapshot view: ((aSnapshot getRootObject: '__catalog') at: 'erp.Opportunity')) currency].
lesson check: 'the same currency' is: {currency value: first. currency value: second} equals: #('EUR' 'EUR').
```

The two lists differ and the load order does not, which is example 1's claim now made with real databases.

<!-- example: examples/model/08_modules_and_extension_4_install.st -->
```smalltalk
"Installing erp_crm brings the modules it depends on that the list lacks."
db run: [:tr | tr installModule: 'erp_crm'].
lesson check: 'erp_labels came too' isTrue: (db newTransaction installedModules includes: 'erp_labels').
```

In `proto_db` an install is a write like any other (`tr.install_module("erp_crm")`), it is permanent, and two
programs installing different modules at once do not conflict: the lists are merged. protoBaseST follows the
same rules. A module this program has no code for is refused, and nothing of the refused install is left
behind (chapter M7, example 3).

### When another program installs a module

The examples read through a snapshot, which never changes. This section is about a program that keeps
working while the database changes under it. It has no example program: it needs two writers, and a module
installed by one of them while the other runs, which a single program cannot stage. Take the terms one at a
time.

- A program that works with the database as it is now, not as one version left it, uses a
  [transaction](glossary.md) (M0): a unit of work that reads the newest version when it starts, and is also
  how a program writes. `tr := db newTransaction` starts one.
- The database was opened from a space, and one space can serve many transactions, one after another. The
  first transaction of a database in a space ties the database to the module list that transaction read.
  That tie is the database's [**binding**](glossary.md), and the registry built for that list is shared by
  every later transaction on the database.
- Each list a space has bound a database to is one of its [**adopted lists**](glossary.md). A transaction that
  reads a version whose module list the space has adopted reads with that list's registry.

Now the event. Suppose this space bound `erp` to the list `'base' 'erp_model' 'erp_labels'`, and then another
program, in Python or in Smalltalk, installs `erp_crm`. A transaction that starts afterwards reads a version
whose module list the space never adopted. A process that silently kept the old list would mix today's data
with yesterday's modules; one that rebuilt its registry silently, in the middle of its work, would change its
answers under its own feet. So the transaction still starts and reads stored values, but its first lookup that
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

**If you want to try it.** This needs the database of the examples, which only
`examples/model/run_with_modules_database.sh` builds (it needs Python and `proto_db`); with it, start a
transaction, `tr := db newTransaction`, and ask `tr registry key`: the four modules, the list the space has
just bound. Then send `space reloadRegistry: 'erp'`, where `space` is the `PBObjectSpace` the database was
opened from: it answers a registry with the same key, since nobody installed anything, and the next
transaction reads with that new registry (`db newTransaction registry` is the registry the reload answered).

## Ask the model

The question: **"Which modules shape an opportunity in this database, in what order, and whose definition
of the currency do I get?"**

The database answers. Its module list, loaded, gives the load order: base, `erp_model`, `erp_labels`,
`erp_crm` (example 1). The chain of `erp.Opportunity` gives the modules that extend the kind, last in load
order first: `erp_crm`, `erp_labels`, `erp_model`. `resolve: 'currency'` on the kind's catalog object answers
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
- **A definition calling the one it replaces.** `this inherited label` reaches the definition it
  replaces, as `super label` does.
- **Extending someone else's code.** A module adds definitions to a kind another module declared, as a
  package adds extension methods to another package's class.
- **Open recursion.** A name sent to `this` is searched from the start, so the definition last in load order
  wins even inside an earlier one's method, as a self send reaches a subclass's override.

What differs:

- **Nobody subclasses anything.** Every module extends the same registry name, `erp.Opportunity`. There
  is no `CrmOpportunity` kind: a deal is an `erp.Opportunity`, and the modules listed decide what it
  answers.
- **The order comes from the set of modules.** In an image, the superclass chain is fixed by who wrote
  which subclass, and an extension method is replaced by whichever package loaded last. Here the load order
  is computed from the names alone: dependencies first, ties by name. Example 1 builds the registries of two
  lists of the same names and gets one order and one answer.
- **Nothing is lost.** A Smalltalk extension method that redefines a selector replaces the old method; the
  old one is gone. Here every module's definition stays in the chain, and `inherited` reaches it.
- **`inherited` is not `super`.** `super` starts from the superclass of the class where the method is
  written, fixed when it is compiled. `inherited` continues from the running extension's place in this
  record's linearization, which depends on the modules the version lists. And `this inherited` is itself a
  message, answering a lookup, where `super` is a keyword of the language.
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
`this inherited`. Python can call each container class `Opportunity` because a Python class name belongs to
its file; a Smalltalk class name belongs to the whole image, which is why the Smalltalk versions are named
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

One difference is deliberate. In Python, a record read from an old version is resolved, by default, with
the modules the process has bound now, not with the modules its own version listed; Python's chapter shows
it by printing a label made with today's modules for a deal read from the past. Only inside
`with snapshot:` (or a semantic session over the snapshot) does it use the modules of its own version.
protoBaseST has no such default: a record is always read through a reader the program names. Through a
version, `snap view:`, it is read with the modules that version lists, as example 2 and exercise 1 do;
through a transaction, `tr view:`, with the transaction's binding; and through the space itself,
`space view:`, with the one list the space has bound, the closest to Python's default.

## Exercises

The solutions are in
[`examples/model/08_modules_and_extension_exercises.st`](../../../examples/model/08_modules_and_extension_exercises.st),
which checks them. They start, as example 1 does, with `db` and `snap`, the newest version.

1. Read the database as it was just before `erp_crm` was installed. Which modules does it list, and what
   does the kind's catalog object answer for `currency`?
2. Build, in memory, a record whose one parent is `erp.Opportunity` and which holds its own `currency`,
   `'EUR'`. What does it answer for `currency`, and where was it found? (A stored deal holding its own
   currency would show the same; a record in memory is used because nothing here writes to the database.)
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

2. `'EUR'`, found in the record itself, before any module: the sort of definition `resolve:` reports
   (`kind`) is `#own`, at position 0, the first place of the linearization. What a record holds shadows
   every module's definition. That is also why a module's data default is a default: the record, or a
   module later in load order, may replace it.

<!-- example: examples/model/08_modules_and_extension_exercises.st -->
```smalltalk
"Exercise 3: who answers label, and what a name nobody defines answers."
entry := snap view: ((snap getRootObject: '__catalog') at: 'erp.Opportunity').
found := entry resolve: 'label'.
lesson check: 'exercise 3, a method of erp_crm' is: { found kind. found module } equals: #(#method 'erp_crm').
lesson check: 'exercise 3, a miss' isTrue: (entry resolve: 'zz_missing') isMiss.
```

3. `erp_crm`'s, a method (`kind` is `#method`). A name no module defines is a miss: `resolve:` says so
   (`isMiss`), and the name sent to the view answers nil, as Python answers `None` for it. A miss is not an
   error; a missing module is (example 3).

## What this does not do

- **Kinds declared through modules.** The facts a kind carries (`number`, `stage`, `amount`) are declared in
  `erp_model`, each by a [**descriptor**](glossary.md): a declaration of one attribute, a stored fact with
  its default or a value computed from others. The Smalltalk `erp_model` declares them on the class side
  (`descriptors`), and protoBaseST compares what it declares with the catalog record `proto_db` stored for
  the module. A deal read through a snapshot's `model` reads its facts through the kind and computes
  `expected` (example 2). Declaring a whole model in Smalltalk and installing it is chapter M7.
- **A record with parents is built in memory here.** The examples build one to show the lookup and write nothing
  into the database Python wrote. Saving such a record is an ordinary write, which this chapter does not show.
- **A space follows its own installs.** A module list your program installs through a space is adopted by that
  space at the commit; only a list another program installed needs `reloadRegistry:`.
- **The code is per language.** The database stores module names, not code. The Smalltalk `erp_crm` and
  the Python `erp_crm` are two programs kept in step by people. protoBaseST compares what they declare
  (names, dependencies, registry names, definitions and descriptors) with Python's: its tests hold the answers
  `proto_db` gave when it was run once, and run the Smalltalk code against them. For `erp_labels`' label they
  compare what the method answers on each record in those saved answers; for `erp_crm`'s, deal 1 (example 2,
  "6000.0" included). So "one list, two languages, the same order" holds for the
  list and the order; that the two languages' code for one name says the same is up to the people who keep it.
- **Running examples 1 to 3 and the exercises needs Python.** Their database is written by `proto_db` 2.0.0rc6, so the programs
  that read it skip when `PROTOBASEST_MODEL_MODULES` is not set. `examples/model/run_with_modules_database.sh`
  builds the database with the pinned `proto_db` (`tests/interop/setup_venv_rc6.sh`) and runs every program of
  this chapter that reads it, and checks the section on a second writer against a real one; the test runner
  runs that script (and not those programs themselves), and skips it without that environment. The program of
  section 4, `08_modules_and_extension_4_install.st`, writes its own database from Smalltalk and needs no
  Python: the test runner runs it directly.

*For maintainers:* reading a deal as one of its kind is phase 3 (protoBaseST 0.5.0) and installing is phase 5
(planned as 0.7.0) of the rc6 parity programme, Tasks 7 and 8; a name the catalog does not describe and the deal's modules define (its
`label`, its `currency`) is answered through the deal's modules as `proto_db` answers it, decision P3-46. The
module spelling is decision
P2-1, `PBCodec pyStr:` decision P2-22, a miss answering nil decision P2-18, and this chapter's learner
review decision P2-23 ([reviews/2026-12-phase2.md](reviews/2026-12-phase2.md)). The tie statements rest on
`proto_db`'s `tests/unit/test_registry_load_order.py`
(`test_two_databases_installing_in_opposite_orders_compose_the_same_registry`: `tag` is `"omega"` and
`who()` is `"omega>alpha>end"` in both orders) and protoBaseST's `tests/unit/registry_load_order.st`. The
`inherited` read past the end rests on `proto_db`'s `test_registry_resolution.py` (`super_items`: a miss
through `_super()` is `None`); the call past the end is a departure (Python's `self._super().f()` raises
`TypeError`, the `_super` docstring of `proto_db/resolution.py`), recorded in
[`docs/deviations.md`](../../deviations.md#reading); protoBaseST's side is pinned by
`tests/unit/object_view.st` ("inherited past the end is nil", "inherited at: past the end is nil",
"inherited past the end with an argument is refused").
