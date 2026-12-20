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
`<!-- glossary-ok: term -->`; use it when the ordinary word is meant, never to use the concept early.

| Term | Plain definition | Taught in | Smalltalk analogue |
| --- | --- | --- | --- |
| adopted list / adopted lists | A module list a space has bound a database to; a transaction that reads a version whose module list is one of them reads with that list's registry, and a list the space never adopted is refused until reloadRegistry: adopts it. | M8 | no analogue: an image has one set of loaded packages, not a record of which sets it has agreed to read with |
| agent operation | One of the few things the database offers an assistant: look up a term, check that a question can be answered, ask it, propose a definition. | M11 | no analogue |
| as-of read | Reading the database as it was at an earlier version, with the definitions that held then. | M6 | no analogue |
| attribute | A kind of fact an entity type carries; a fact is the attribute's plain value for one entity. | M2 | an instance variable, but declared in the database and readable by any language |
| attribution | Who stated a change of meaning, when, and why. | M10 | a Monticello version's author, date and message, but kept with the statement itself |
| audit | A review of everything stored against a rule, to find what already breaks it. | M9 | no analogue |
| base | The module every database with modules lists first; it extends the registry name of the same name, base, which every search reaches last. | M8 | Object, where every method lookup ends, but a module, which other modules may extend |
| binding / bindings | The tie, in one running space, between a database and the module list its transactions read with; the first transaction makes it, and it changes only by an explicit reloadRegistry: (and, from phase 5, by an install the space makes itself), never silently. | M8 | the packages an image has loaded, but per database, and a newer list in the database is refused rather than half applied |
| C3 | The rule that merges the orders each parent states into one order that respects all of them, and refuses when none exists; Python orders a class's superclasses by it. | M8 | no analogue: a Smalltalk class has one superclass, so its lookup order needs no merging |
| cardinality | How many entities one end of a relation holds: one, optional, many, or bounds such as 1 to 20. | M3 | no analogue |
| catalog | The database's own record of the model, the stored answers a program reads: what each term means, where it comes from and for which part of the business each meaning holds. | M0 | no analogue |
| catalog object | The stored record a database keeps for each registry name its modules introduced; its parent is that registry name, so a name read through it reaches every module's definition. | M8 | a class object that answers class-side messages, but a stored record whose answers come from the modules the database lists |
| caveat | The note that travels with an answer when the meaning it used has changed since the question was first asked. | M10 | no analogue |
| cell | The place where the database keeps one entity, named by its entity type and a random number (`erp.Opportunity#3be5...`); the name stays while the facts kept in it are replaced, so it is the entity's identity. | M2 | an object's identity in the image (its pointer), but a stored name, the same for every program and every language |
| computed value | A fact that is derived from other facts when asked, not stored; its derivation is described in the model. | M4 | a method that answers a derived value, but its definition is readable data, not only code |
| constraint | A rule about the entities of one kind; one that must always hold of every entity is an invariant. | M9 | an assertion in a setter or in SUnit, but declared once for every way of writing |
| consumer | Anything that reads the model to do its work: a program, a report, a form, an assistant, an audit. | M11 | no analogue |
| data default / data defaults | A definition that is a value, not a method: what a name answers when nothing earlier in the search holds it (currency is "USD" in erp_crm). | M8 | a class-side method answering a constant, but a later module or the record itself may replace it |
| declaration | The way a model is written down so that it is installed in the database: the types, attributes and relations. | M7 | a class definition message, but its result is stored in the database, not in an image |
| definition | What a business term means, written in words and kept in the database, not in code or in a wiki. | M1 | a class comment, but kept in the database and read by every language |
| describe | To ask the database what a term means, where it comes from and for which part of the business each meaning holds. | M1 | inspecting a class or reading its comment, but answered by the database for any language |
| descriptor / descriptors | The declaration of one attribute of a kind inside a module: a stored fact with its default, a value computed from other facts, a relation end; the catalog records each one. | M8 | an instance variable declaration with its accessor, but readable data that every language and the catalog share |
| drift | The silent process by which copies of the same knowledge stop agreeing. | M0 | no analogue |
| entity / entities | A thing the business talks about that stays itself while its facts change: deal 1, the user Ann. | M2 | an object with identity, but its facts and kind are stored data, not only an image's state |
| entity type / entity types | A kind of entity, with a meaning in words and the attributes it carries; the chapters also say "kind", the code says "type". | M2 | a class, but stored and versioned in the database, readable from Python |
| extension / extensions | What one module adds to a registry name that another module declared (a method, a data default), without editing that module; every module's extension of a name is kept, newest first. | M8 | a class extension of another package's class, but the earlier definition stays reachable, the module list is stored in the database, and the order does not depend on which package loaded last |
| identity | Being the same one over time, whatever its facts become. | M2 | object identity, as the == test, but stored in the database and shared by every language |
| inherited | The message that, inside a module's method, continues the search after the running extension, with the same receiver: it reaches the definition the method replaces. | M8 | super, but it reaches the next definition in the record's linearization, not the superclass of the class that defines the method |
| invariant | A constraint that must hold of every entity of a kind, at every moment. | M9 | a class invariant checked in assertions, but declared once and enforced for every writer |
| inverse | The other end of a relation: reading it from the opposite side. | M3 | no analogue |
| lineage | The chain of earlier definitions and entities a current one comes from. | M12 | a class history, but part of the stored data |
| linearization / linearizations | The single order in which a record, its parents and the registry names they reach are searched for a name, each once, computed with C3 so that every reader gets the same one. | M8 | method lookup along the superclass chain, but computed from the record's parents and the modules the database lists, not fixed by one class hierarchy |
| load order | The order in which a database's modules are loaded: base first, then each module after the modules it depends on, ties broken by name; the same for every reader of the same set of modules. | M8 | the order a Monticello/Metacello load applies packages, but stored and deterministic |
| maintained aggregate | A sum, count or other summary over a relation, kept up to date as the facts it summarises change. | M4 | an instance variable updated by hand in every writer, but declared once and kept right by the database |
| migration | A declared change of shape: a rename, a new type, the retirement of an attribute. | M10 | a class-side migration script, but recorded as a statement and readable afterwards |
| model | The description of the business kept in the database: its kinds, facts, links and rules. | M0 | a domain model in the image, but one stored in the database and shared by every language |
| module | A named unit of a model, such as sales or accounting, written as code and installed into the database, that declares its own types and can be extended by other modules. | M1 | a Monticello package, but with a stored identity and declared dependencies |
| no value | An entity that has no fact recorded for an attribute; it differs from the fact being unknown. | M5 | nil in an instance variable, but the two meanings of nil are told apart |
| parents / parent | The ordered records and registry names a record names for what it does not hold itself; what it holds itself comes first and shadows them. | M8 | a superclass, but per record, several in order, and possibly another stored record |
| perennial name | A name that is never removed or reused, even when what it named is retired. | M10 | a selector that stays reserved, but enforced by the database |
| plain value | A value with no identity: 12000, "proposal", 18 March. It is only what it is. | M2 | a SmallInteger, a String or a Date: an object compared by what it is, not by which one it is |
| proposal | A suggestion for a change of meaning that waits for acceptance and changes nothing until then. | M10 | a Monticello branch awaiting a merge, but kept as a statement in the model |
| provenance | Where a definition comes from: the module that brought it, and the record of each meaning stated for it later, with who stated it and when. | M1 | a method's author and timestamp in the source, but kept for every definition in the database |
| qualifier | The condition under which a definition holds, such as "for the Retail unit"; a question names it to get that definition. | M1 | no analogue |
| query | A question asked of the database. | M1 | a collection select:, but answered by the database for any language |
| registry module / registry modules | A module that adds definitions to registry names, written as code in each language and listed by name in the database; the database stores the name, not the code. | M8 | a Monticello package that extends other packages' classes, but its name is listed in the database and every language supplies its own code |
| registry name / registry names | A dotted name such as erp.Opportunity that modules extend and records name as a parent; it is not a class in any language. | M8 | a class name, but shared by every module and every language, and bound to no class |
| relation | A declared link between two entity types, readable from both ends. | M3 | two instance variables kept in step by hand |
| relationship | A link that carries facts of its own, so that it has an identity: a membership, a quote. | M3 | an association object, but declared and stored as part of the model |
| role | The part one end of a relation plays: owner, opportunities, contact. | M3 | no analogue |
| rule level | How strongly a rule is held: structural (refused at commit), warned, audited or described. | M9 | no analogue |
| source of truth | The one place that is authoritative for what the business means and which rules hold. | M0 | no analogue |
| statement | The recorded entry for one change of meaning, with its attribution. | M6 | a change-log entry, but a first-class fact the database can read |
| type as data | A kind of entity kept as stored facts, so that a program or an agent can read and ask about it. | M12 | reflection on a class, but the description is stored and versioned, not only in an image |
| unknown | A fact that exists but is not known; it differs from there being no value. | M5 | nil, which collapses unknown and no value into one |
| valid time | The period during which a fact holds in the business, apart from when it was recorded. | M12 | no analogue |
| verbalization | The plain sentences derived from the model that state what it says. | M11 | no analogue |
| version | One moment of the database; a later version holds what was written after it. | M6 | a Monticello version of a package, but of the data and the model together |
