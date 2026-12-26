# Entity types as data (D110) in protoBaseST: design for phase 5

- **Date:** 2026-12-27 (drafted 2026-12-26).
- **Status:** DRAFT for the maintainer's review. The spec requires it to be "written and reviewed with the maintainer
  at the start of the phase" (`2026-12-18-rc6-parity-design.md`, section 6, phase 5). The phase-5 plan
  (`docs/superpowers/plans/2026-12-27-phase5-semantic-writes.md`) holds every task that depends on it until
  the answers in section 8 are recorded (plan Task 3).
- **Binding rulings it must satisfy:**
  - **R-P4.** A database that lists a module with no Smalltalk code is refused. The FAST extension from Smalltalk
    is made as data, so Python reads it back without code: a type declared in the database plus a proposal.
  - **G6.** One ERP database, written by Python, is opened, described, queried, extended and evolved from
    Smalltalk, then read back by Python. The extension is data, so Python needs no new code to read it.
  - **Anti-goal 3.3.** The design is not a transliteration of Python's class synthesis.
  - **Spec 4.** No mutable process-wide state in the Smalltalk layer; protoCore unchanged; a protoST change is
    a request to the maintainer.
  - **protoST's principles** ([[feedback_protost_clarity_over_familiar_names]]): clarity over familiar names, not a
    Smalltalk clone, the immutable model.
- **Reference:** `proto_db` `v2.0.0rc6` (`3b81342`), read with `git show` only. protoST `0.19.0`
  (`../protoST` at `299fd57`, one commit past `v0.19.0`), read only; probes run with the 0.19.0 binary of phase 4,
  Task 21.

## Contents

1. What rc6 writes, byte by byte
2. What rc6 does, behaviour by behaviour
3. What protoBaseST has today
4. What protoST 0.19.0 offers for runtime class creation (checked)
5. Approaches
6. Recommendation
7. The Smalltalk spelling (proposed)
8. Questions only the maintainer can answer
9. What this design does not settle

## 1. What rc6 writes, byte by byte

Read at the tag: `proto_db/semantic/session.py` `declare_type` :357-377, `propose` :1058-1085, `accept` :1087-1104,
`_write_statement` :1034-1050; `proto_db/semantic/statements.py` `_check_new_type_name` :334, `_check_data_type` :609, `extension_item`
:651, `data_type_item` :687, `data_type_value` :712, `is_data_type` :729, `_check_new_type` :774,
`_check_new_type_supertypes` :1054, `check_statement` :1086;
`proto_db/transactions.py` `_add_statement` :3969-3986, the statement stamping :4167; `proto_db/catalog/atoms.py`
`Statement` :541, `Extension` :350; rc6's `docs/decisions.md` D110 :1605; its design
`docs/superpowers/specs/2026-12-13-entity-types-as-data-design.md`; the handoff
`docs/kit/semantic/protoBaseST-handoff.md` :95-105.

**No new record type and no new format version** (D110, "Consequences"). Three commits matter.

1. **The proposal** (`declare_type`, or `propose` with kind `data_type`). The commit adds one entry to the root
   `__semanticStatements`, a Dictionary from statement id to `Statement` (alias 36). Nothing else changes: a
   proposal never touches `__semanticCatalog`.
   - The Statement: `id` (`stmt#` and 32 hexadecimal digits), `kind` `data_type`, `subject` the type name (a D57
     type name, two or more dotted identifiers: `TYPE_NAME_PATTERN`, `core/atom.py:210`), `status` `proposed`,
     optional `reason` and `evidence`, then `transaction` and `sequence` (the version the commit produced and the
     position in it) and `attribution` (a copy of the commit's attribution, `{}` when it has none), all three written
     by the engine under the root lock (`transactions.py:4167`).
   - Its `value` is an `Extension` record (`proto_db.catalog.Extension`, written as a reference, the
     `VALUE_OR_RECORD` encoding a data extension uses): `module` `data:<module>` (default `data:data`), `extends`
     the type name, `entity` a map with `kind` `entity`, `supertypes` (a list, only when non-empty) and only the
     descriptive fields `meaning`, `label`, `help`, `synonyms`, and `elements`, the items of the neutral model
     (fields, computed attributes whose `expression` is `{"ast": tree}`, roles, rules), only when non-empty.
   - The DatabaseRoot carries an `Attribution` record when the transaction declared one (D75).
2. **The acceptance** (`accept`). A second Statement, `status` `accepted`, `supersedes` the proposal's id, with the
   proposal's `kind`, `subject`, `value` (and `qualifiers`, `evidence`). For the data kinds the value passes
   through `mark_data_extension`: it gains `value_types_enforced` true when it states a stored field with a value
   type. The acceptance policy runs before the write (user code, outside every lock); the default refuses a
   transaction without attribution or attributed `on_behalf_of` someone. The commit recomposes and rewrites
   `__semanticCatalog`: the new type appears in `entities`, composed in layer 2 (data modules) in commit order,
   with `provenance` starting `data:<module>` then the statement id; `code_entities` stays the code layer alone.
   The audit of what the change makes stricter over stored data runs at commit (`audit_transaction`); a new type has
   no records, so only what it adds to existing types (an inverse end, which must be optional there) can be audited.
3. **The records.** `create` writes a mutable cell named `<type>#<hex>` (`session.py` `_new_cell` :171) holding a
   record whose envelope tag is the type name as text, with the fields as its state. No `p` (parents) is written:
   the implicit parents (the type name, then its supertypes) are never persisted (`core/dbobject.py:169`,
   `resolution.py:587-593`). A record of a data type is byte-for-byte a record of a code type of the same name.

**Consequence for protoBaseST.** Every byte above is produced by machinery phase 5 builds anyway: the Statement
and Extension writers, the statement stamping, the catalog recomposition, the attribution record and the entity
record writer. D110 adds no byte of its own. It is a question of **behaviour**: what a Smalltalk program holds
when it declares the type and creates its records.

## 2. What rc6 does, behaviour by behaviour

- **Checks at proposal and acceptance** (`check_statement`, `_check_new_type`): the name is a valid type name,
  free (no code type, no data type, no retired type: names are perennial, E3, `migrations.reused_names`), not an
  enumeration; supertypes exist, are entity types (not relationships), are not retired; elements are what a data
  module may declare (no intent, no maintained aggregate, no default, no enumeration, no lifecycle, no bound); no
  `validity` in this revision; the entity-level fields are descriptive only. The type's own fields may be required
  and its own rules enforced (no stored records). Never retracted nor replaced: retired by a migration, extended by
  `extend`.
- **Code agreement** (the authority rule): a data type named like a class the code of the process registers is
  refused; an install whose code declares a type a data type in force declared is refused unless it states the
  same type (same supertypes, same element names, same structural fields).
- **The record class** (`classes.py` `data_class` :508, `data_classes` :546, `catalog_data_classes` :563): Python builds a class
  per data type, a subclass of its supertypes' classes, registered process-wide under the type name, rebuilt when
  the shape (bases) changes, memoized per decoded catalog (64 entries). It exists for Python's reasons: rc6's
  decoder, `create`, reclassification and supertype checks find a record's type through its class, and a code
  supertype's Python members and intents must resolve on the record.
- **What a user sees:** after acceptance, records of the type are created, read, updated, queried (extent, via
  roles), noted and reclassified "as a code type's", and a fresh process with no code for the type reads them.

## 3. What protoBaseST has today (main at `b371053`, v0.6.0)

- **No class per type, for code types either.** A Smalltalk module declares a type with an extension class that
  answers `typeName`, `supertypes`, `entity` and `descriptors` (S1-D, P2-11, `src/protobase/declarations.st`).
  That class is a declaration, not the class of the records. Stored records of every semantic type decode as
  `PBOpaqueAtom` (decision P3-19, catalog-free decoding, pre-flight F3 of phase 3).
- **One generic record class.** `PBEntityRecord` (`src/protobase/entities.st:117`) holds its type name in an
  instance variable and is what a conversion answers. Saving one is `PBNotSupportedError` "waits for phase 5"
  (`entities.st` `_saveInto:`).
- **Behaviour comes from the catalog and the registry, never from a class.** `PBEntityVersion` answers the
  catalog's names through `doesNotUnderstand:` (S3-A, P3-27); the session gives a data type's record its type name
  and its supertypes as implicit parents (`PBEntityReader >> implicitParentsOf:`, P3-19); `PBResolution` walks C3
  over them, so a code supertype's defaults and intents resolve. P3-27's reason is on record: "a generated class per
  type would be a second copy of the model that could disagree with a stored catalog".
- **The D110 read side is done** (phase 3): a data type composes, its records are read, queried and noted, and a
  fresh process reads them (`statements_checklist.tsv` rows of `test_semantic_data_types.py` marked ported). Ten
  of its sixteen rows wait for phase 5 (declaring, reclassifying, refusals, code agreement).
- **A process-wide type registry exists** (`PBTypeRegistry`, `src/protobase/registry.st`): one `Atom` over an
  immutable table, changed by compare-and-swap. Registering a class there is the only process-wide state the
  library keeps, and it mirrors rc6's atom-class registry for code-declared atom classes.

## 4. What protoST 0.19.0 offers for runtime class creation (checked)

Read: `../protoST/docs/LANGUAGE.md` sections 3.2, 4.2-4.4, 4.7, 4.10-4.12 and 12.1 (`Behavior`), `docs/STATUS.md`
D21, D52, D57, D65, `lib/` (no compiler or evaluator module). Probes, run with the 0.19.0 binary on scratch
programs under `.superpowers/sdd/scratch-phase5-plan/` (`p1.st` to `p3.st`, not committed):

| # | Question | Answer | Source |
|---|---|---|---|
| 1 | Can a class be made at run time with a computed name? | **Yes.** `aClass subclass: aSymbol instanceVariableNames: ''` is an ordinary message; `'acme.service.Visit' asSymbol` works as the name and the class prints as `acme.service.Visit`. The literal form `#'...'` is not supported ("malformed symbol literal"), and the message form must be an expression (an assignment), else the parser takes the class-declaration form. | LANGUAGE.md 4.10; probe `p1.st` |
| 2 | Is the new class bound as a global? | **Always.** `(Smalltalk at: 'acme.service.Visit' asSymbol) == c` is true. There is no anonymous class: "`Behavior new` and `Class new` signal an `Error` ... protoST has none (a class is known by its name)". | LANGUAGE.md 4.7; `p1.st` |
| 3 | What does a second `subclass:` of the same name do? | It **rebinds** the global to a new class; instances made before keep the old class. | `p1.st` (r5, r6) |
| 4 | Can a runtime class clobber an unrelated global? | **Yes.** `Object subclass: 'OrderedCollection' asSymbol ...` replaced the kernel's `OrderedCollection`: `OrderedCollection new add: 3` then failed with `doesNotUnderstand: add:`. D57 type names always hold a dot, so a type name cannot equal a kernel identifier, but nothing in protoST prevents a dotted global written by other code. | `p3.st` |
| 5 | Can methods be added to a runtime class without source? | **No.** There is no `compile:` or evaluator in the language or in `lib/`. A method is defined only by a `Class >> selector` form in source, compiled whole before the script runs; for a class the compiler cannot see, it is installed when its definition runs (4.10). A runtime class therefore gets behaviour only by inheritance (`doesNotUnderstand:` or methods of a superclass), `uses:` or `addBehavior:`. | LANGUAGE.md 4.10, 4.12; `lib/` listing |
| 6 | Multiple supertypes? | `subclass:instanceVariableNames:uses:` takes several parents. Lookup is depth-first, left to right, shared ancestors once: **not C3**. | LANGUAGE.md 4.11; `p2.st` |
| 7 | Can a class be copied without a new global? | `Foo copy` answers a class with a metaclass of its own, same name, same superclass, and no new global. But `addBehavior:` on the copy **rebinds the original's global** to the rebuilt copy (`Base new mix` then answered `'mixed'`). `c1 new isKindOf: Base` is false. | LANGUAGE.md 4.7; `p2.st` |
| 8 | Is class creation thread-safe from an actor? | It worked from an actor's method (`p3.st`). Whether two actors creating classes at once is safe is **not verified** (STATUS mentions mutexes around the compiler's tables; not read further). | `p3.st` |
| 9 | Can a class be removed? | No `removeBehavior:`, no documented removal of a global; a class lives for the process. | LANGUAGE.md 4.12 |
| 10 | Value classes (immutable instances)? | Not yet: "declared value classes ... are planned for a later release". `constantNames:` (0.17.0) exists. | LANGUAGE.md 4.13, line ~3047 |

**Conclusion of the check.** protoST 0.19.0 can make a class per data type at run time, with no protoST change,
but only as a **process-wide global binding** that a second declaration of the name rebinds and that nothing
removes, with behaviour only through inheritance, and with a lookup order that is not the catalog's C3. Reading
needs none of it (spec section 6, phase 3: "Reading needs no protoST change", confirmed by phase 3's port).

## 5. Approaches

### A. A class per data type, built at run time (rc6's design, translated)

When a session composes a catalog holding a data type, build `PBDataRecord subclass: '<type name>' asSymbol uses:
{supertypes' classes}` and register it in `PBTypeRegistry`; records of the type decode as instances of it.

- **For:** the letter of the handoff ("build its record class from the catalog ... instead of reading them as opaque
  atoms"); `isKindOf:` and `class` answer the type; familiar to a Smalltalker.
- **Against:**
  - a global per type name, process-wide and permanent, rebound by any database that declares the name with
    another shape: spec 4 forbids mutable process-wide state, and probe 3 shows the rebinding silently splits
    instances between two classes;
  - decoding would depend on a catalog, which phase 3 excluded on purpose (F3): the phase-1 and phase-2 readers,
    dumps and tests would read the same bytes differently depending on which catalog the process composed last;
  - the class has no behaviour of its own (probe 5): every accessor still comes from the catalog through
    `doesNotUnderstand:` on a shared superclass. The class adds a name and a second copy of the supertype graph,
    which P3-27 rejected ("a second copy of the model that could disagree with a stored catalog");
  - protoST's depth-first lookup is not C3 (probe 6): resolution must stay with `PBResolution` anyway, so the
    class's own inheritance would be a decoy that answers `isKindOf:` by another order than the model's;
  - code types have no class per type in protoBaseST (section 3), so data types would become the only types with
    one: the asymmetry teaches the wrong lesson ("a type is a class") that chapter M2 warns against (spec 7.3).
- **protoST request it would want:** an unbound class (`subclass:` that does not bind a global) and a way to
  retire one. Without them it is not safe.

### B. One record representation for every catalog type, types as first-class values (recommended)

Every entity record a semantic session writes or reads is a `PBEntityRecord` (stored records keep decoding as
`PBOpaqueAtom`, P3-19; the session reads them as today). A record's type is its type name, read from the envelope,
and everything about the type is answered by an **entity type value**, `PBEntityType`, built from the session's
verified catalog: `name`, `supertypes`, `linearization` (C3, the catalog's), `isDeclaredAsData`, `provenance`,
`describe`, `includes: aTypeName` (the subtype test), and the factory `create:` through the session. It is
immutable and belongs to one verified model (the per-space memo keyed by immutable roots, P3-18), never to the
process. Code types and data types are the same kind of value; the only difference is `isDeclaredAsData`.

- **For:**
  - no process-wide state, no global, no registry entry: two databases that declare one name with different
    shapes coexist in one image, each session answering its own catalog's type;
  - decoding stays catalog-free (F3); the bytes are rc6's (section 1);
  - one copy of the model: the type value is a reading of the catalog, never stored, never a second source;
  - code and data types are symmetric, which is what D110 claims ("composes like a code type") and what M2 and M12
    can teach without a caveat;
  - it extends what phase 3 built (`PBEntityRecord`, `PBEntityVersion`, implicit parents) instead of replacing it;
  - no protoST change.
- **Against:**
  - it departs from the letter of the handoff: protoBaseST does not "build its record class". Its records are not
    opaque to a session (they never were); outside a session a stored record is still an opaque atom (P3-19, and
    `not-done.md` "The implicit parent of a record read outside a semantic session", owner phase 5, which this
    design closes only for reads through a session, see Q4). A deviation row is owed;
  - `aRecord class` answers `PBEntityRecord`, not the type; a Smalltalker asks `aSession typeOf: aVersion` instead
    (pre-flight F18: a unary `type` on the version, as first drafted, would shadow a catalog field named `type`,
    since `PBEntityVersion` answers field names through `doesNotUnderstand:`). The text must teach it (M2, M12);
  - reclassification and supertype checks are written against the catalog, not against classes: correct by
    construction (they are rc6's catalog checks), but none of rc6's class-walking code can be read across as is.

### C. Generated Smalltalk source

Write a `.st` module per data type and `Import from:` it.

- Rejected, as rc6 rejected its equivalent: the database would depend on files beside it, which the thesis (the
  database describes itself) excludes; it also needs a write to the module path at run time and leaves code that
  can drift from the catalog.

## 6. Recommendation

**Approach B.** A data type is a value of the model, `PBEntityType`, answered by the session from its verified
catalog, exactly as a code type is; records of every catalog type are `PBEntityRecord`s written under their type
name, with the bytes rc6 writes. It satisfies R-P4 (the extension is data, so Python reads it back with no code,
and nothing about it needs a Smalltalk module) and G6 (Smalltalk declares, proposes, accepts and fills the type;
Python opens the database and reads it like a type it declared itself), with no process-wide state and no protoST
change. Approach A stays available later, if protoST gains unbound classes and the maintainer wants
`isKindOf:` over data types; B does not preclude it.

**How R-P4 holds.** A database that lists a module with no Smalltalk version is still refused (unchanged). A data
type lists no module: its `data:<module>` is a provenance, not a registry module (D76), so a database extended by
data from Smalltalk opens in Python with Python's own code alone, and vice versa.

**How G6 holds, step by step** (plan Task 20 is its script): Python builds the ERP database; protoBaseST opens it,
`describe`s and queries it; in one attributed transaction it proposes `acme.service.Visit` (a data type with a role
to `erp.Person` and a required `visited_on` date) and a data extension of an existing type; in a second attributed
transaction a person accepts both; protoBaseST creates visits and queries them; Python opens the same directory
with no new code, describes `acme.service.Visit` with the same JSON, answers the same queries, and the verifier
passes. (The type and field names are illustrative; the plan fixes them against `examples/model/build_erp.py`.)

## 7. The Smalltalk spelling (proposed; part of the plan's S5-W, reviewed at the gate)

Clarity over familiar names: the operation says what it writes (a statement), and nothing pretends to be a class.

```smalltalk
| tx session proposal type visit |
tx := db newTransactionAttributedTo: (PBAttribution fields: { 'agent' -> 'ana@acme'. 'activity' -> 'visits' }).
session := tx semanticSession.
proposal := session
  proposeType: 'acme.service.Visit'
  supertypes: #()
  elements: {
    PBFieldDescriptor named: 'visited_on' type: 'date' with: { 'required' -> true. 'meaning' -> 'The day of the visit' }.
    PBRelationDescriptor named: 'person' target: 'erp.Person' with: { 'cardinality' -> 'one' } }
  entity: { 'meaning' -> 'A visit of a field technician to a customer site' }.
tx commit.                                   "writes one proposed statement, nothing else"

tx := db newTransactionAttributedTo: (PBAttribution fields: { 'agent' -> 'luis@acme'. 'activity' -> 'review' }).
session := tx semanticSession.
session accept: proposal.                    "the acceptance policy runs here"
tx commit.                                   "the catalog now composes acme.service.Visit"

session := db newTransaction semanticSession.
type := session typeNamed: 'acme.service.Visit'.
type isDeclaredAsData.                       "true"
type supertypes.                             "#()"
visit := session create: type with: { 'visited_on' -> aDate. 'person' -> anErpPerson }.
(session typeOf: visit) name.               "'acme.service.Visit'"
```

- `proposeType:supertypes:elements:entity:` (and `...module:`) is rc6's `declare_type`; the name says what it does:
  it **proposes**. `declareType:...` would read as if the type existed after the call; in rc6 it does not until
  accepted. (Q2 asks whether to keep rc6's name instead.)
- The elements are built with the S1-D descriptor classes (`PBFieldDescriptor`, `PBRelationDescriptor`,
  `PBComputedDescriptor` with an expression text, `PBInvariant`), whose `element` already answers the neutral item;
  a raw item map is accepted too, as rc6 accepts mappings. A descriptor kind a data type may not declare
  (`PBIntent`, `PBAggregateDescriptor`, a default) is refused with rc6's text.
- `session typeNamed:` answers a `PBEntityType` for any type of the composed catalog, code or data, and
  `session typeOf: aVersion` answers the type of a version (F18; there is no unary `type` on a version).
- The attribution is built with S5-W's `PBAttribution agent: aString` or `PBAttribution fields:` (pre-flight F19).
- `session propose: 'data_type' about: aName value: aMap` (S5-W's `propose:about:value:`) stays available for the
  agent spelling (phase 6).

## 8. Questions only the maintainer can answer

1. **Q1. Approach B (types as values, one record representation) rather than A (a runtime class per data type)?**
   Recommended: B. Cost if wrong: the data-type record path of plan Tasks 9 and 14 and the type value; the bytes do
   not change.
2. **Q2. The name of the operation: `proposeType:...` (says what it writes) or rc6's `declareType:...`?**
   Recommended: `proposeType:`, with `declare_type` named in the reference as its rc6 counterpart.
3. **Q3. The departure from the handoff's letter** ("build its record class from the catalog"). Recommended: record
   it as a deviation (behavioural parity holds; the handoff describes Python's means). Should it also go to
   `proto_db` as a note that the handoff states a requirement on behaviour, not on classes?
4. **Q4. A stored record of a semantic type read outside a session** (an object view, `aSnapshot view:`) is an
   opaque atom without implicit parents (P3-19, `not-done.md`, owner phase 5). rc6 gives every instance of a
   semantic class its implicit parent in any read. Recommended: close it for code types and data types alike by
   giving the object view the database's verified catalog when it has one (a read, no class); or keep it in
   `not-done.md` past 0.7.0. Which?
5. **Q5. Code agreement in a process with no "code registering a class".** rc6 refuses a data type named like a
   class the code of the process registers. protoBaseST's equivalent is "a type a Smalltalk module the space can
   load declares, or a class registered in `PBTypeRegistry` under that name". Recommended: that reading, stated in
   `deviations.md`, since it is the closest process-dependent test protoBaseST has. Agree?
6. **Q6. A protoST request, or none?** B needs nothing. If the maintainer wants A later, the request would be an
   unbound class (`subclass:` without a global binding) and its retirement; the probes above are its reproduction.
   Recommended: file nothing now; record the probes in `decisions.md` "Proposals to protoST" as "not filed".

## 9. What this design does not settle

- **The rest of S5-W** (the write spelling of sessions, installs, statements, migrations, attribution): in the
  plan's spelling section, reviewed at the same gate.
- **Thread safety of protoST class creation** (probe 8): not needed by B, not verified.
- **Whether rc6's statement ids and cell names can be seeded** for identical dumps between a Python run and a
  Smalltalk run of the same scenario: the plan's Task 2 settles it; this design's bytes do not depend on it.
- **Relationship types as data:** rc6 refuses them (`_check_data_type`); protoBaseST refuses them with rc6's text.
- **`validity` on a data type:** rc6 refuses it in this revision; so does protoBaseST.
