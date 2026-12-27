# M7. Declaring a model in Smalltalk

> **Status:** draft. protoBaseST writes entities of a kind whose rules it checks: example 1, example 3 and the
> exercises run, and their figures are checked. Example 2 writes ERP data whose rules protoBaseST does not check yet,
> so it skips, and its figures have not been run. Where a figure repeats `proto_db`'s own tutorial, it is the one
> Python gives.

<!-- pending: phase 5 Task 11 (protoBaseST 0.7.0); example 2 skips until then (its writes reach the ERP model's invariants) -->

[Model track](README.md) · [Glossary](glossary.md) · [Reading the Smalltalk](reading-smalltalk.md) · previous:
[M6, History](06-history.md) · next: [M8](08-modules-and-extension.md).

Programs: [examples/model/](../../../examples/model/README.md), the four files
`07_declaring_a_model_*.st`.

Until now the databases of this track were written by Python: a Python file said what a user or an
opportunity is, and you read the result. This chapter writes the same sort of thing in Smalltalk.

## The problem

A small shop keeps its customers in a database. What a customer is lives in three places: a class in one
program, a data dictionary on a wiki page, and the head of the person who wrote both. A second program adds
a birthday to the class; the wiki does not hear of it. Which list of facts is right? Nobody can say,
because none of the three is tied to the data.

**The idea, in plain words.** Write down what each kind of thing is, what facts it carries and what each
fact means, and store that description in the database, next to the data. The program that writes the data
is checked against it, and every program that reads the data can ask for it.

**Its name.** The written description, as you type it in code, is a [**declaration**](glossary.md).
Installing it stores it: the database's [catalog](glossary.md) then holds what was declared, and it answers
to any program, in any language. A named unit of declarations is a [module](glossary.md) (M1).

**For a Smalltalker.** A declaration looks like class definition messages, but it does not define the
classes your data will be instances of. It is read once, when the module is installed, and its result is
stored in the database. The entity type `shop.Customer` is data there, not a class in your image (M2).

## Examples

The programs below create their own database in a new temporary directory and write it from Smalltalk.

### 1. Simple: one kind, declared, installed and read back

A declaration is a class whose class side answers the module's name, the modules it depends on and the
classes that declare its kinds. Each of those answers the kind's `typeName`, its `entity` facts (what it
means, its label, other words for it) and the list of its facts, one object per fact:

<!-- example: examples/model/07_declaring_a_model_1_simple.st -->
```smalltalk
"A module of one kind, written in Smalltalk: what a customer is, and which facts it carries."
PBModule subclass: #ShopModelModule.
ShopModelModule class >> moduleName  ^ 'shop_model'.
ShopModelModule class >> depends     ^ #().
ShopModelModule class >> extensions  ^ { ShopCustomer }.
PBExtension subclass: #ShopCustomer.
ShopCustomer class >> typeName ^ 'shop.Customer'.
ShopCustomer class >> entity
  ^ { 'meaning' -> 'Somebody who has bought from the shop at least once'. 'label' -> 'Customer'. 'synonyms' -> #('client') }.
ShopCustomer class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true. 'label' -> 'Name'. 'sensitivity' -> 'personal' }.
      PBFieldDescriptor named: 'since' type: 'date' with: { 'meaning' -> 'The day of the first purchase' } }.
```

`PBFieldDescriptor named:type:with:` is a stored fact: its name, its sort of value (`str`, `int`, `date`,
`decimal`, ...) and its options, the same names Python uses (`required`, `label`, `meaning`,
`sensitivity`). Declaring installs nothing.

<!-- example: examples/model/07_declaring_a_model_1_simple.st -->
```smalltalk
"Install it: a commit like any other. From now on the database knows what a customer is."
db run: [:tr | tr installModule: 'shop_model'].
lesson check: 'the modules the database lists' is: db newTransaction installedModules asArray equals: #('base' 'shop_model').
```

`installModule:` is a write, so it happens inside a transaction and takes effect at its commit (M0).
`base` comes first in the list although nobody asked for it: a database that installs a module has it
(M8 says what it is for).

<!-- example: examples/model/07_declaring_a_model_1_simple.st -->
```smalltalk
"The catalog, read back from the database, not from the classes above."
view := db newTransaction model.
customer := view describe: 'shop.Customer'.
lesson check: 'the meaning is stored' is: customer meaning equals: 'Somebody who has bought from the shop at least once'.
lesson check: 'and the other word for it' is: (customer at: 'synonyms') asArray equals: #('client').
lesson check: 'a name is required' isTrue: ((customer attributeNamed: 'name') at: 'required').
lesson check: 'and is personal data' is: ((customer attributeNamed: 'name') at: 'sensitivity') equals: 'personal'.
lesson check: 'since is a date' is: ((customer attributeNamed: 'since') at: 'value_type') equals: 'date'.
```

`describe:` answers from the database. Another program, with none of these classes, can ask the same
question.

### 2. Realistic: the ERP, installed and used

<!-- example: examples/model/07_declaring_a_model_2_realistic.st -->
```smalltalk
"The ERP's sales model, the shipped module of the M8 chapter's database, installed from Smalltalk."
db run: [:tr | tr installModule: 'erp_model'].
view := db newTransaction model.
opportunity := view describe: 'erp.Opportunity'.
lesson check: 'what an opportunity is' is: opportunity meaning equals: 'A possible sale to a customer, owned by a user, moving through stages'.
lesson check: 'also called a deal' is: (opportunity at: 'synonyms') asArray equals: #('deal').
lesson check: 'the unit of its amount' is: ((opportunity attributeNamed: 'amount') at: 'unit') equals: 'currency:company'.
lesson check: 'expected is computed, not stored' is: ((opportunity attributeNamed: 'expected') at: 'kind') equals: 'computed'.
lesson check: 'and says which module declares it' is: ((opportunity attributeNamed: 'expected') at: 'provenance') first equals: 'erp_model'.
```

The module `erp_model` is the Smalltalk version of `proto_db`'s ERP tutorial module, shipped in
`src/protobase/modules/erp_model.st`. A `computed` fact is derived, not stored (M4), and `provenance` says
which module declared it.

<!-- example: examples/model/07_declaring_a_model_2_realistic.st -->
```smalltalk
"Write one user, one contact and one deal. The session checks each write against the catalog."
deal := db run: [:tr | | s |
    s := tr semanticSession.
    ann := s create: 'erp.User' with: { 'login' -> 'ann'. 'name' -> 'Ann Lee' }.
    pat := s create: 'erp.Person' with: { 'name' -> 'Pat Doe'. 'company' -> 'Globex' }.
    s create: 'erp.Opportunity' with: { 'number' -> 1. 'title' -> 'ERP licences'. 'amount' -> (Decimal fromString: '12000'). 'owner' -> ann. 'contact' -> pat }].
view := db newTransaction model.
lesson check: 'the default stage, from the catalog' is: (view entityAt: deal cell) stage equals: 'lead'.
```

`semanticSession` answers the object through which a transaction writes entities. `create:with:` takes the
kind's name and the facts as associations, and answers the new entity's version, which a later write takes
as a handle.

<!-- example: examples/model/07_declaring_a_model_2_realistic.st -->
```smalltalk
"A name the catalog does not declare is refused, so a typo never becomes a fact."
lesson check: 'the typo is refused' signals: PBValidationError containing: 'has no attribute or role ''amout''' during: [
    db run: [:tr | tr semanticSession update: deal with: { 'amout' -> (Decimal fromString: '1') }]].
```

### 3. At an edge: twice, never, and not yet

<!-- example: examples/model/07_declaring_a_model_3_edge.st -->
```smalltalk
"Installing an installed module adds only what it lacks: here, nothing."
db run: [:tr | tr installModule: 'erp_model'].
db run: [:tr | tr installModule: 'erp_model'].
before := db newTransaction installedModules asArray.
lesson check: 'installed once' is: before equals: #('base' 'erp_model').
```

<!-- example: examples/model/07_declaring_a_model_3_edge.st -->
```smalltalk
"A module no program has code for is refused, and nothing of it is left pending."
lesson check: 'no code, no install' signals: PBNotSupportedError containing: 'erp_nothing' during: [
    db run: [:tr | tr installModule: 'erp_nothing']].
lesson check: 'the list is as it was' is: db newTransaction installedModules asArray equals: before.
```

The database stores module names, never code (M1). A module that this program has no code for cannot be
installed, and the refused install leaves nothing behind.

<!-- example: examples/model/07_declaring_a_model_3_edge.st -->
```smalltalk
"erp.Product is declared by erp_sales, which this database has not installed."
lesson check: 'a kind the catalog does not have' signals: PBValidationError containing: 'erp.Product' during: [
    db run: [:tr | tr semanticSession create: 'erp.Product' with: { 'name' -> 'widget' }]].
```

## Ask the model

The question: **"What is a customer here, and which of its facts are personal?"** The database answers with
`describe:`: the meaning, the other words for it, each fact with its sort of value, whether it is required
and how sensitive it is. No source file needs to be opened.

## The copy that drifts

The tempting copy is the data dictionary: a page or a spreadsheet that lists each kind's facts. It is right
the day it is written. Then a module is installed that adds a fact, and the dictionary keeps describing the
old model, with nothing to say it is stale. The catalog cannot drift that way, because the install that
changes the model is the act that rewrites it. A dictionary that must exist, for a printed manual, is
generated from `describe:`.

## Where Python sees the same thing

`proto_db`'s ERP module, `erp_model`, is declared like this (`examples/tutorial/erp_model.py` at the tag
`v2.0.0rc6`):

<!-- python: examples/tutorial/erp_model.py -->
```python
class Person(DBObject):
    __type_name__ = "erp.Person"
    __meaning__ = "A contact at a customer company"
    __label__ = "Person"
    name = Field(str, required=True, label="Name", sensitivity="personal")
    company = Field(str, label="Company")
```

and installed and asked so (from chapter 1 of `proto_db`'s semantic tutorial,
`docs/tutorial/semantic-model/01-declaring-a-model.md` at the tag):

<!-- python: docs/tutorial/semantic-model/01-declaring-a-model.md -->
```python
described = s.describe("erp.Opportunity")
print(described["meaning"], "| also called:", described["synonyms"])
```

The database lists the module by name, `erp_model`, and each language supplies its own code for that name
(M8). The description itself is stored data, so a Python program asks the same question of the database a
Smalltalk program installed, and gets the same words. A module that exists only in Smalltalk, such as
`shop_model` above, is listed too; a Python program that has no code for it is in the position M8's third
example shows from the other side.

## Exercises

The solutions are in
[`examples/model/07_declaring_a_model_exercises.st`](../../../examples/model/07_declaring_a_model_exercises.st).

1. Which facts of a `shop.Customer` are personal? Ask the database.
2. Create a customer with no name, then one with a name. What happens?

**Solutions.**

<!-- example: examples/model/07_declaring_a_model_exercises.st -->
```smalltalk
"Exercise 1: which facts of a customer are personal?"
db run: [:tr | tr installModule: 'shop_model'].
view := db newTransaction model.
customer := view describe: 'shop.Customer'.
lesson check: 'exercise 1' is: ((customer attributes select: [:each | (each at: 'sensitivity') = 'personal']) collect: [:each | each at: 'name']) asArray equals: #('name').
```

<!-- example: examples/model/07_declaring_a_model_exercises.st -->
```smalltalk
"Exercise 2: a customer with no name, and one with a name."
lesson check: 'exercise 2, refused' signals: PBValidationError containing: 'name' during: [
    db run: [:tr | tr semanticSession create: 'shop.Customer' with: #()]].
db run: [:tr | tr semanticSession create: 'shop.Customer' with: { 'name' -> 'Joan Roca' }].
lesson check: 'exercise 2, accepted' is: (db newTransaction model extentOf: 'shop.Customer') members size equals: 1.
```

1. Only `name`. 2. The first is refused, naming the missing fact; the second is stored.

## What this does not do

Each limit of the track is listed in [`not-done.md`](../../not-done.md#limits-of-the-model-track).

- **Nothing here runs yet.** Installing and writing from Smalltalk are planned for protoBaseST 0.7.0.
- **There is no uninstall.** Installing is permanent, as in `proto_db`.
- **Installing does not repair data.** A module may add a rule to a kind that already has data: the install checks
  the stored records against it, and is refused only while one of them breaks it.
- **Computed facts written as Python functions are not evaluated** by protoBaseST
  ([deviations](../../deviations.md#reading)).

*For maintainers:* the spelling is S1-D (decision P2-11) for declarations and S5-W (decision P5-19) for the
writes; installing is phase 5 Tasks 7 and 8, entity writes Task 9. `installedModules` is not in the S5-W
table (it is in the Task 7 interface).
