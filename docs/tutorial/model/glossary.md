# Glossary

This is the vocabulary of the [model track](README.md) (`docs/tutorial/model/`): each term with a plain definition and the
chapter that teaches it (`Taught in`, `M2` meaning chapter M2); the concept guide in
[`docs/concepts/`](../../concepts/README.md) gives the ideas first. A chapter links a term here where it first uses
it, and `tests/docs/model_glossary_order.sh` fails when a chapter uses a term before the chapter that teaches it.
`Smalltalk analogue` is the nearest Smalltalk idea with its difference, or `no analogue`; it is a help, not an
equivalence, and a reader who does not know Smalltalk can skip that column (Monticello, Metacello and Tonel are
Smalltalk's tools for versioning and loading code, SUnit its test framework). The chapters say "kind" in plain
words for an entity type. When an ordinary English word is meant (the stage "proposal" of a quote),
mark the paragraph with
`<!-- glossary-ok: term -->`; use it when the ordinary word is meant, never to use the concept early. The table is in
alphabetical order; to read the terms in the order the track teaches them, follow the `Taught in` column. The code of
the chapters is explained in [Reading the Smalltalk of the model track](reading-smalltalk.md).

> **Status:** the terms of chapters M0 to M4 and M8 are taught in drafts; only three of M8's four programs run today, and the
> other chapters' programs wait for protoBaseST to read or write the model. A term of a chapter not written yet is
> defined here ahead of it.

| Term | Plain definition | Taught in | Smalltalk analogue |
| --- | --- | --- | --- |
| adopted list / adopted lists | A module list a space has bound a database to; a transaction that reads a version whose module list is one of them reads with that list's registry, and a list the space never adopted is refused until reloadRegistry: adopts it. | M8 | no analogue: an image has one set of loaded packages, not a record of which sets it has agreed to read with |
| agent operation | One of the few things the database offers an assistant: look up a term, check that a question can be answered, ask it, propose a definition. | M11 | no analogue |
| as-of read | Reading the database as it was at an earlier version, with the definitions that held then. | M6 | no analogue |
| attribute | A sort of fact an entity type carries; a fact is the attribute's plain value for one entity. | M2 | an instance variable, but declared in the database and readable by any language |
| attribution | Who stated a change of meaning, when, and why. | M10 | a Monticello version's author, date and message, but kept with the statement itself |
| audit | A review of everything stored against a rule, to find what already breaks it. | M9 | no analogue |
| base | The module every database with modules lists first; it extends the registry name of the same name, base, which every search reaches last. | M8 | Object, where every method lookup ends, but a module, which other modules may extend |
| binding / bindings | The tie, in one running space, between a database and the module list its transactions read with; the first transaction makes it, and it changes only by an explicit reloadRegistry: (and, once protoBaseST installs modules, by an install the space makes itself), never silently. | M8 | the packages an image has loaded, but per database, and a newer list in the database is refused rather than half applied |
| C3 | The rule that merges the orders each parent states into one order that respects all of them, and refuses when none exists; Python orders a class's superclasses by it. | M8 | no analogue: a Smalltalk class has one superclass, so its lookup order needs no merging |
| cardinality | How many entities one end of a relation holds: one, optional, many, or bounds such as 1 to 20. | M3 | no analogue |
| catalog | The database's own record of the model, the stored answers a program reads: what each term means, where it comes from and for which part of the business each meaning holds. | M0 | no analogue |
| catalog object | The stored record a database keeps for each registry name its modules introduced; its parent is that registry name, so a name read through it reaches every module's definition. | M8 | a class object that answers class-side messages, but a stored record whose answers come from the modules the database lists |
| caveat | The note that travels with an answer when the meaning it used has changed since the question was first asked. | M10 | no analogue |
| cell | The place where the database keeps one entity, named by its entity type and a random number (`erp.Opportunity#3be5...`); the name stays while the facts kept in it are replaced, so it is the entity's identity. A link that the model gives an identity of its own is kept in a cell too (chapter M3). | M2 | an object's identity in the image (its pointer), but a stored name, the same for every program and every language |
| computed value | A fact that is derived from other facts when asked, not stored; its derivation is described in the model. | M4 | a method that answers a derived value, but its definition is readable data, not only code |
| constraint | A rule about the entities of one kind; one that must always hold of every entity is an invariant. | M9 | an assertion in a setter or in SUnit, but declared once for every way of writing |
| consumer | Anything that reads the model to do its work: a program, a report, a form, an assistant, an audit. | M11 | no analogue |
| data default / data defaults | A definition that is a value, not a method: what a name answers when nothing earlier in the search holds it (currency is "USD" in erp_crm). It is never code: in Smalltalk a class-side method that answers a block defines a method, and in Python a function is a method and a lambda is refused. | M8 | a class-side method answering a constant, but a module later in load order or the record itself may replace it |
| declaration | The way a model is written down so that it is installed in the database: the types, attributes and relations. | M7 | a class definition message, but its result is stored in the database, not in an image |
| definition | What a business term means, written in words and kept in the database, not in code or in a wiki. | M1 | a class comment, but kept in the database and read by every language |
| describe | To ask the database what a term means, where it comes from and for which part of the business each meaning holds. | M1 | inspecting a class or reading its comment, but answered by the database for any language |
| descriptor / descriptors | The declaration of one attribute of a kind inside a module: a stored fact with its default, a value computed from other facts, a relation end; the catalog records each one. | M8 | an instance variable declaration with its accessor, but readable data that every language and the catalog share |
| drift | The silent process by which copies of the same knowledge stop agreeing. | M0 | no analogue |
| entity / entities | A thing the business talks about that stays itself while its facts change: deal 1, the user Ann. | M2 | an object with identity, but its facts and kind are stored data, not only an image's state |
| entity type / entity types | A kind of entity, with a meaning in words and the attributes it carries; the chapters also say "kind", the code says "type". | M2 | a class, but stored and versioned in the database, readable from Python |
| extension / extensions | What one module adds under one registry name (its methods and data defaults), without editing any other module's code; every module's extension of a name is kept, and a name is searched from the extension of the module last in load order to the first. | M8 | a class extension of another package's class, but the earlier definition stays reachable, the module list is stored in the database, and the order does not depend on which package loaded last |
| identified relationship | A relationship kept in a cell of its own, so that it has an identity: it can be found on its own, changed in place, and pointed at by another link. The model states which relationships are identified. | M3 | an association object with identity, which every association object in an image has; in the database only the relationships the model marks have it |
| identity | Being the same one over time, whatever its facts become. | M2 | object identity, as the == test, but stored in the database and shared by every language |
| image | A Smalltalk system's saved memory: its classes, methods and objects, run as one program. | M0 | the image itself; Python has no equivalent, a Python program starts from its source files each time |
| inherited | Inside a module's method, `this inherited` answers a lookup that starts just after the running extension; a name sent to it (`this inherited label`) is searched from there, with the same receiver, so it reaches the definition the method replaces. Past the last definition it answers nil, a miss: reading matches Python's `self._super().label` (None), but where Python's call `self._super().label()` raises TypeError, the Smalltalk send answers nil, so ask first with `this inherited at: 'label'`. | M8 | super, but it reaches the next definition in the record's linearization, not the superclass of the class that defines the method |
| invariant | A constraint that must hold of every entity of a kind, at every moment. | M9 | a class invariant checked in assertions, but declared once and enforced for every writer |
| inverse | The other end of a relation: reading it from the opposite side. | M3 | no analogue |
| lineage | The chain of earlier definitions and entities a current one comes from. | M12 | a class history, but part of the stored data |
| linearization / linearizations | The single order in which a record, its parents and the registry names they reach are searched for a name, each once, computed with C3 so that every reader gets the same one. | M8 | method lookup along the superclass chain, but computed from the record's parents and the modules the database lists, not fixed by one class hierarchy |
| load order | The order in which a database's modules are loaded: base first, then each module after the modules it depends on, and between modules that do not depend on each other the one whose name sorts first (by code point) first. The database stores only the names; the order is derived from them by every reader, so it is the same for every reader of the same set of modules, whatever order they were installed in. | M8 | the order a Monticello/Metacello load applies packages, but stored and deterministic |
| maintained aggregate | A sum, count or other summary over a relation, kept up to date as the facts it summarises change. | M4 | an instance variable updated by hand in every writer, but declared once and kept right by the database |
| migration | A declared change of shape: a rename, a new type, the retirement of an attribute. | M10 | a class-side migration script, but recorded as a statement and readable afterwards |
| model | The description of the business kept in the database: its kinds, facts, links and rules. | M0 | a domain model in the image, but one stored in the database and shared by every language |
| module | A named unit of a model, such as sales or accounting, written as code and installed into the database, that declares its own types and can be extended by other modules. | M1 | a Monticello package, but with a stored identity and declared dependencies |
| no value | An entity that has no fact recorded for an attribute; it differs from the fact being unknown. | M5 | nil in an instance variable, but the two meanings of nil are told apart |
| object view / object views | A record as one reader sees it, with the modules that reader's version lists (snap view: aRecord): a name sent to it is searched along the record's linearization. | M8 | the object itself, answering messages, but its methods come from the modules the database lists, not from a class |
| parents / parent | The ordered records and registry names a record names for what it does not hold itself; what it holds itself comes first and shadows them. | M8 | a superclass, but per record, several in order, and possibly another stored record |
| perennial name | A name that is never removed or reused, even when what it named is retired. | M10 | a selector that stays reserved, but enforced by the database |
| plain value | A value with no identity: 12000, "proposal", 18 March. It is only what it is. | M2 | a SmallInteger, a String or a Date: an object compared by what it is, not by which one it is |
| proposal | A suggestion for a change of meaning that waits for acceptance and changes nothing until then. | M10 | a Monticello branch awaiting a merge, but kept as a statement in the model |
| provenance | Where a definition comes from: the module that brought it, and the record of each meaning stated for it later, with who stated it and when. | M1 | a method's author and timestamp in the source, but kept for every definition in the database |
| qualifier | The condition under which a definition holds, such as "for the Retail unit"; a question names it to get that definition. | M1 | no analogue |
| query | A question asked of the database. | M1 | a collection select:, but answered by the database for any language |
| registry / registries | The modules of one module list, loaded in load order: what a reader builds from the list a version of the database holds, and through which every definition is found. | M8 | the set of packages loaded in an image, but built from a list stored in the database, one per list |
| registry module / registry modules | A module that adds definitions to registry names, written as code in each language and listed by name in the database; the database stores the name, not the code. | M8 | a Monticello package that extends other packages' classes, but its name is listed in the database and every language supplies its own code |
| registry name / registry names | A dotted name such as erp.Opportunity under which modules add definitions, and which a record names as a parent. A kind's registry name is its entity type's name: when an entity is read as one of its kind, that name is its last parent (never stored), so a name sent to the entity reaches the modules' definitions. It is bound to no class in any language. | M8 | a class name, but shared by every module and every language, and bound to no class |
| relation | A declared link between two entity types, readable from both ends. | M3 | two instance variables kept in step by hand |
| relationship | A link that carries facts of its own: an order line's quantity and agreed price, a quote's amount, a membership's level (the field `role`). Unless it is an identified relationship, it has no cell of its own: it is kept with its ends and found from them. | M3 | an association object, but declared and stored as part of the model, and without identity unless the model gives it one |
| role | The part one end of a relation plays: owner, opportunities, contact. | M3 | no analogue |
| rule level | How strongly a rule is held: structural (refused at commit), warned, audited or described. | M9 | no analogue |
| snapshot / snapshots | The database as one of its states left it, read only: the programs read from one. | M0 | no analogue: an image has one current state |
| source of truth | The one place that is authoritative for what the business means and which rules hold. | M0 | no analogue |
| space / spaces | The files on disk that hold one or more databases; a program opens a space (PBObjectSpace), then a database in it by name. | M0 | no analogue: an image is one file of one program |
| statement | The recorded entry for one change of meaning, with its attribution. | M6 | a change-log entry, but a first-class fact the database can read |
| stored record / stored records | What one commit wrote for one object: its fields and, when it names them, its parents. Deal 1's cell has held two (M2), one per commit that wrote the deal; a catalog object is one (M8). A record built in memory has the same form and is not saved; chapter M8 says "record" for either. | M2 | an object's state, but written once per commit and never changed in place |
| transaction / transactions | A unit of work on a database: it reads the database as it is when it starts, and is the only way a program writes; it ends by committing what it wrote, or by being abandoned. | M0 | no analogue: an image changes its objects in place |
| type as data | A kind of entity kept as stored facts, so that a program or an agent can read and ask about it. | M12 | reflection on a class, but the description is stored and versioned, not only in an image |
| unknown | A fact that exists but is not known; it differs from there being no value. | M5 | nil, which collapses unknown and no value into one |
| valid time | The period during which a fact holds in the business, apart from when it was recorded. | M12 | no analogue |
| verbalization | The plain sentences derived from the model that state what it says. | M11 | no analogue |
| version | One moment of the database; a later version holds what was written after it. | M6 | a Monticello version of a package, but of the data and the model together |
