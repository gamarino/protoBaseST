# Phase 2: The Runtime Registry, Read Side Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** protoBaseST resolves every attribute of every record with parents exactly as `proto_db` `v2.0.0rc6`'s
`resolution.py` does (object parents, registry names, C3, the load order R253-R257, `base` last), binds each
database of a space to a module list as rc6's `_SpaceRegistries` does on the read side (adopted lists, the mismatch
error, `reloadRegistry:`, the space's fallback), reads the registry roots and the stored catalog `Module` records of
any rc6 database, ships Smalltalk versions of `base`, the tutorial's `erp_*` modules and the kit's
`acme_sales`/`acme_delivery` whose module records (registry composition and catalog `Module` items) equal Python's,
and refuses a database listing a module with no Smalltalk version as Python refuses it.

**Architecture:** Three layers. The **core** (tasks 1-7) does not depend on how a Smalltalk program spells a module:
immutable declarations (`PBModuleDeclaration`, `PBExtensionDeclaration`, `PBDefinition`), the registry built from
them (`PBRegistry`), the resolver (`PBResolution`), the registry roots, and a version's registry with Python's
refusal. The **spelling** (tasks 9-14, after the gate; S1 approved, P2-1) compiles Smalltalk module classes into
those declarations, adds the reader-facing object view and the space binding (9a). The **declarations** (9b-9d,
gate answer 4, P2-9) bring forward from phase 3 what a module's catalog `Module` record needs: the expression text
form (parse, no evaluation), descriptors, intents and type declarations (spelling S1-D, approved 2026-12-19, P2-11), the
item of a code module (`module_contributions`) and the reading of stored items. Nothing is written: installing
modules is phase 5.

**Tech Stack:** protoST 0.17.x (floor unchanged, 0.17.0; `Behavior >> allSubclasses`, `selectors`, `doesNotUnderstand:`, `FileReference >> realPath`/`isFile`: `lib/kernel/reflection.st:35-41`, `lib/kernel/io.st:206-236`; no `thisContext`: `lib/kernel/exception.st:28`), protoCore unchanged, `proto_db` `v2.0.0rc6` (`3b81342`) through the rc6 venv `tests/interop/.venv-rc6/` of phase 1. `read_data_file` waits for a protoST primitive (P2-4, `docs/proposals/2026-12-19-protost-open-file-identity.md`); the floor stays 0.17.0 until it ships.

**Spec:** `docs/superpowers/specs/2026-12-18-rc6-parity-design.md`, section 6 "Phase 2" (binding acceptance), sections 3.3, 4, 7 (documentation programme), 8, 11; R-P1 and R-P4. Read with `docs/superpowers/specs/2026-12-18-read-api-sketch.md` section 6 point 1 (this plan answers it) and the ledger `.superpowers/sdd/2026-12-18-rc6-parity/progress.md` (the M2 carry), and the gate answers of 2026-12-19 (decisions P2-1, P2-2, P2-4, P2-9, P2-10, P2-11), which move the read side of binding from phase 5 and the declaration side of the catalog from phase 3 into this phase.

## What the reference says (read at the tag, cited)

Paths are in `proto_db` at `v2.0.0rc6` (identical to `tests/interop/.venv-rc6/protobase/proto_db/`).

- **Parents.** `DBObject(parents=...)`: a tuple of DBObjects (or opaque atoms) and non-empty `str` registry names, none twice (by oid for atoms), else `ProtoValidationError` with the texts of `core/dbobject.py:100-124`. `o.name` and `o[name]` resolve past own attributes (`dbobject.py:275-302`); `name in o` tells a definition from a miss (:304-315); `has_defined_attr` is own only (:371-376); index key paths read own attributes only (`indexing/keyspec.py:150-163`).
- **Resolution** (`resolution.py`). Nodes are DBObjects, opaque atoms (own fields, no methods) and registry names (:6-37); nodes are identified by oid, the first met in a left-to-right depth-first walk wins (R159, :15-18, `_node_key` :794-795, `_compute` :804-833). C3 merge and its texts: :836-865 ("Inconsistent parent hierarchy: no C3 linearization can order …", nodes described by `_describe` :875-878). A cycle of stored objects is `ProtoCorruptionError`, of names `ProtoValidationError` (:868-872). A name node's children are `Registry.parents_of` (:798-801). Positions: 0 own; `k` object node; `(k, j)` extension `j` of the name at `k` (:104-110); walk :424-448. A data default is returned as is, a method bound to the receiver (:463-474). A lookup reaching a name node with no registry: `ProtoNotSupportedError` "registry name {name!r} needs a registry: the database of the resolving transaction or reader lists no modules, or none is current" (:512-519); with no name node the registry is never looked up (:350-366). `_super` continues from `(k, E.position + 1)` (:112-129, :604-641); its proxy refuses names that are not attribute names (:660-666). The Python-members check (:522-546) refuses a `DBObject` subclass member that hides a definition.
- **The registry** (`registry.py`). Declarations: `module(name, depends)` (:297-317), definitions and their refusals (:455-536: a name starting with `_`, an API name of `DBObject` — computed, at the tag `atom_pointer context has_defined_attr oid parents with_ with_parents` — a lambda, property, classmethod, staticmethod, nested class, callable that is not a function, a data default holding an atom: each `ProtoValidationError` naming module, registry name and definition), the target checks (:438-448: own parent; parents on `base`). `Registry.build` (:664-715): the list check (:718-729: a tuple, each once, `base` first), the import (:732-745, "Module {name!r} cannot be imported from {path!r}: {e}" at :740), a module that declares no registry module of its name (:699-704), `base` with dependencies (:705-708), a dependency not in the list (:709-712, "Module {name!r} depends on {dependency!r}, which is not installed"). Load order (R253-R255, :805-821): `base` first, then repeatedly the code-point-smallest name whose dependencies are placed; cycle text "Module dependency cycle: a -> b -> a" (:817, :824-845). Assembly (:848-890): chains newest first (module loaded last first, within a module the extension declared last first); parents of a name = union of its extensions' `parents=` in load order, each once, then `base` last when the registry has `base` (R204, :862-868); `parents_of` of a name no module extends is `(base,)` or `()` (:633-641); `unknown_names` (:653-658); parent-name cycle "Registry-name parent cycle: …" (:893-897). Registries are cached per process by the **set** of names (R257, :925-976); a failed build is remembered with a suffix (R202, :963-966).
- **Registry roots.** `__currentModules` holds a `ModuleList` of `(name, depends)` pairs in installation order; `entries()` refuses malformed pairs and a name listed twice with `ProtoCorruptionError` "Registry root '__currentModules': …" (:1049-1065); `names()` reads a list that does not start with `base` as if `base` preceded it (R235, :1067-1081). `__catalog` holds a `Catalog`; `get(N)` refuses an entry that is not exactly a `DBObject` with `N` among its persisted parents (:1104-1115); `names()` in key order (:1117-1119). A `__` root of another type is `ProtoCorruptionError` "… its value is a {type}, not a {type name}: it is not registry state" (:1122-1129); `listed_modules` (:1132-1138). `install_plan` (:1190-1239): `base` first when absent, dependencies before dependants (DFS in `depends` order), the registry names introduced, each once.
- **The registry of a reader** (`transactions.py`). `Snapshot.registry` builds the version's list lazily, never a
  mismatch, never binds (:704-745, R196). A build failure reads "Database {database!r} lists modules this process
  cannot load: {e}" (:1248-1264), so for a missing module the full text is "Database 'db' lists modules this
  process cannot load: Module 'm' cannot be imported from 'm': No module named 'm'". The first module that fails is
  the first in list order, `base` first (`registry.py:683`).
- **The space binding** (`_SpaceRegistries`, :1173-1477). A transaction binds its database at start without
  importing (:3138-3147, `started` :1338-1381): first transaction binds; same list keeps the binding; an adopted
  list rebinds when its version `(label, version)` orders after the bound one, else gets its own binding; in
  cluster mode a binding from a root above the node's committed root is replaced or marked stale; any other list is
  stale and the transaction's first resolution through the registry raises `ProtoValidationError` "Database
  {database!r}: registry built for modules {list(bound)} but the database lists {list(listed)}; there is no
  automatic rebuild: call ObjectSpace.reload_registry({database!r}) to rebuild it" (:1098-1102, via `bound_for`
  :1395-1403), carrying `listed_modules` (:1089-1095). Adopted lists: the first bound list, lists bound by
  `reload_registry` (:2585-2611, :1289-1316) and lists published by installs of the space (phase 5). The fallback
  (:1447-1477): stale mismatches first; distinct non-empty bound lists as sets (R257); several →
  `ProtoUserError` "A loaded object (… which records no database) needs a registry outside any block, and the
  databases of this space list different modules (…): resolve it inside a transaction or a block (…) of the
  intended database".
- **Catalog Module records** (`catalog/atoms.py:330-366`, alias 25 and 26). Written only by installs
  (`semantic/store.py:107-188`, `compose.py:467-482` adds the three install markers). Read by `from_atoms`
  (`catalog/model.py:537-684`); the loading rule compares each stored item less the markers with the code's
  `module_contributions` (`store.py:541-590`). A code module's item: `compose.py:395-414` (version "1", semantic
  extensions only, `_extension_item` :338-372, enumerations :375-392, invariant scope :207-240).
- **Declarations** (`semantic/descriptors.py`, `semantic/classes.py:104-345`): the descriptors and their items, the
  semantic keywords (:176-219), `Enum`, `Validity` and its added fields, `Invariant` and its R279 name (:751-834),
  `intent` (:837-931); semantic classes and `Extension` classes (`classes.py:249-365`). A descriptor is a registry
  definition of kind `descriptor` (`registry.py:226`); resolution passes over one that answers `UNDECLARED`
  (`resolution.py:424-448`, `_bound` :463-474).
- **The expression text form** (`semantic/expressions.py`): `parse` (:1145-1162; tokenizer and parser :912-1143),
  `check_ast` (:363-480), `dependencies` (:883-910). Errors name a 1-based column.
- **The module `base`** (`modules/base.py`): no dependencies, extends the name `base`; one definition,
  `read_data_file(self, path, *, module=None, binary=False)` (:206-223), with path checks (:123-150), the asking
  module found from the calling frame (:85-101, R208), and an open-then-verify read from the descriptor (:153-200,
  review I2): open non-blocking, `fstat` `S_ISREG`, the real path from the descriptor (`/proc/self/fd`,
  `F_GETPATH`), else `realpath` plus `samestat`.
- **No resolution vectors ship at the tag.** `manifest.json` has no resolution section (its keys were listed while planning); `registry_database` carries `installed` = `["base", "conformance.base", "conformance.sales"]` and `catalog_names` = `["acme.Partner", "acme.sales.Order", "base"]`; `parents_database` carries `registry_name` = `acme.sales.Order`. The modules behind the registry vector are `tests/conformance/registry_fixture.py`: `conformance.base` extends `acme.Partner` with `kind = "partner"`; `conformance.sales` (depends on it) extends `acme.sales.Order`, `parents=("acme.Partner",)`, with `status = "draft"`. This plan therefore records resolution vectors from Python (Task 1).
- **The rc6 tests of the area**, the registry checklist's source: `tests/unit/test_resolution.py` (26), `test_dbobject_parents.py` (34), `test_registry_resolution.py` (26), `test_registry_load_order.py` (7), `test_registry_modules.py` (35), `test_registry_roots.py` (40), `test_registry_database.py` (51), `test_base_module.py` (28), `test_atom_type_modules.py` (3); `tests/concurrency/test_registry_database_concurrency.py` (2), `test_registry_install_concurrency.py` (2).
- **The modules of the corpus** (phase-1 corpus, its dumps' `__currentModules`): `base`; `erp_model`, `erp_sales`, `erp_unknown`, `erp_labels`, `erp_crm`, `erp_forecast`, `erp_rules`, `erp_regions`, `erp_positive_warned`, `erp_pricing` (files of `examples/tutorial/`, which also holds `erp_positive` and `erp_regions_required`); `acme_sales`, `acme_delivery` (`docs/kit/semantic/`); `conformance.base`, `conformance.sales` (registry vector); and two modules declared inside a chapter script, not in a module file: `library_model` (`semantic/01a_your_first_model.py:58`) and `erp_priced` (`semantic/08_one_question_one_tree.py:187`). The corpus's parented objects are the `__catalog` entries (parents `(N,)`) and the two vector spaces' records; entity records carry no persisted parents (their implicit parent is a semantic-class matter, phase 3).

**Not confirmed while planning** (each is checked by the step named): whether `aClass class selectors` answers only the class-side selectors the class defines itself (Task 9, Step 1); how long `rc6_corpus_dumps.sh` takes with one more builder (Task 2, Step 4); whether `PBFileStorage` reads a segment written after it opened (Task 9a, Step 1; expected yes, `_readerFor:` opens readers on demand, `src/protobase/store.st:661-667`).

## The Smalltalk module spelling (approved at the gate, Task 8)

This section is the design the spec asks to review before code (spec 6 "Phase 2", 11). Tasks 1-7 do not depend on it. Tasks 9-14 implement the spelling the maintainer approved (S1, P2-1; S1-D, P2-11).

### Constraints the spelling must meet

1. **Definitions keep Python's semantics.** A send to the receiver resolves from the start of its linearization every time (open recursion): a module loaded later overrides a definition even when an earlier module's own method sends it. An own attribute (position 0) shadows every module definition. A super send continues from the running extension, not from a superclass.
2. **protoST has no `thisContext`** and no dynamic (process-local) variables: a super send cannot find its position from the call stack, and a record cannot find the reader that loaded it (records are shared by the space's atom cache). Both must be explicit.
3. **No mutable process-wide state** (spec 4). Loaded classes are code, not state.
4. **The entity type is not a class** (spec 7.3; chapter M2's edge program asserts the image has no class `Opportunity`). Module code must not take the entity names.
5. **Phase 3 must be able to add** the handoff's declaration spelling, `Customer class >> descriptors ^ { … }` (`docs/kit/semantic/protoBaseST-handoff.md:15-20`), to the same containers.

### Recommendation, S1 (approved, P2-1): a module is a class; each extension is a class whose class-side methods are its definitions

- A **module** is a subclass of `PBModule`, class side: `moduleName` (the registry name, any non-empty String: `'erp_model'`, `'conformance.sales'`), `depends` (Array of module names), `extensions` (Array of extension classes, in declaration order: the order decides the chain), optionally `dataDirectory` (for `base`'s `read_data_file`).
- An **extension** is a subclass of `PBExtension`, class side: `extends` (the registry name), optionally `parents` (Array of registry names). **Every other unary class-side method the class defines itself is a definition**, named by its selector: one that answers a **block** is a method, any other answer is a **data default** (evaluated once when a registry is built, canonical, holding no atom). S1-D below adds `typeName supertypes entity descriptors` as more protocol selectors.
- A **method** block takes the receiver first (Python's explicit `self`, written `this` by convention), then the message's arguments: `[:this | …]` answers a unary message; `[:this :arg | …]` a message of one keyword; `[:this :arg :keywords | …]` a message of one or more keywords, the first keyword's argument in `arg` and the others in a Dictionary keyed by keyword without its colon (Python's keyword arguments). `^` inside the block is refused by protoST at run time (the defining method has returned); the block's value is the answer.
- **The receiver** `this` is a `PBObjectView` (the record seen through a registry): `this number` resolves `number` from the start of the linearization (open recursion); `this inherited label` resolves `label` from the position after the running extension (Python's `self._super().label()`); `this record` is the `PBObject`; `this at: 'name'` reads any name, including one the view itself understands (`value`, `copy`, … reach the registry only through `at:`; `aRegistry shadowedNames` lists such definition names, as `unknown_names` lists misspelt parents).
- **Reading** goes through a reader, because a record cannot know it: `aSnapshot view: aRecord`, `aTransaction view: aRecord` (Python: `o.x` inside `with snapshot:`). `PBObject >> at:` stays own-only (Python's `_own_probe`, keyspec's rule). `aSnapshot registry` answers the version's `PBRegistry` or nil.
- **Which modules exist:** every loaded `PBModule` subclass, by `moduleName` (`PBModuleDirectory image`); two classes declaring one name are refused (`PBValidationError` naming both, after `registry.py:311-313`). `PBObjectSpace storage: s modules: anArrayOfModuleClasses` restricts a space to the classes given (the role of Python's `modules_mapping`). Loading a module's file (`Import from:`) is installing its code.
- **Files:** `src/protobase/modules/<module name>.st` (`base` is imported by `src/protobase.st`; the others by programs: `Import from: 'protobase/modules/erp_model'`). Test-only modules in `tests/conformance/_rc6_registry_fixture.st`.
- **Names** (a convention, not checked): module class = the module name in CamelCase + `Module` (`ErpCrmModule`; the library's own `base` is `PBBaseModule`); extension class = module CamelCase + the last segment of the registry name (`ErpCrmOpportunity`). No class takes an entity's bare name.

`base` (`src/protobase/modules/base.st`):

```smalltalk
PBModule subclass: #PBBaseModule.
PBBaseModule class >> moduleName  ^ 'base'.
PBBaseModule class >> depends     ^ #().
PBBaseModule class >> extensions  ^ { PBBaseModuleBase }.

PBExtension subclass: #PBBaseModuleBase.
PBBaseModuleBase class >> extends ^ 'base'.
"this read_data_file: 'views/order.xml', or with module: and/or binary: (proto_db R206-R209)."
PBBaseModuleBase class >> read_data_file
  ^ [:this :path :keywords | PBDataFile read: path for: this keywords: keywords].
```

Two `erp_*` modules (`erp_labels.st`, `erp_crm.st`), the second overriding the first and calling it:

```smalltalk
Import from: 'protobase/modules/erp_model'.
PBModule subclass: #ErpLabelsModule.
ErpLabelsModule class >> moduleName  ^ 'erp_labels'.
ErpLabelsModule class >> depends     ^ #('erp_model').
ErpLabelsModule class >> extensions  ^ { ErpLabelsOpportunity }.

PBExtension subclass: #ErpLabelsOpportunity.
ErpLabelsOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpLabelsOpportunity class >> currency ^ 'ARS'.                       "a data default"
ErpLabelsOpportunity class >> label                                      "a method"
  ^ [:this | '#' , this number printString , ' ' , this title , ' (' , this stage , ')'].

"erp_crm.st"
Import from: 'protobase/modules/erp_labels'.
PBModule subclass: #ErpCrmModule.
ErpCrmModule class >> moduleName  ^ 'erp_crm'.
ErpCrmModule class >> depends     ^ #('erp_labels').
ErpCrmModule class >> extensions  ^ { ErpCrmOpportunity }.

PBExtension subclass: #ErpCrmOpportunity.
ErpCrmOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpCrmOpportunity class >> currency ^ 'USD'.
ErpCrmOpportunity class >> label
  ^ [:this | this inherited label , ', expected ' , this expected printString , ' ' , this currency].
```

`acme_sales` (`acme_sales.st`): the order's declarations (registry name, parents, descriptors, intents): S1-D below.

Reading from a database Python wrote:

```smalltalk
snap := db snapshotAt: db history first.
snap registry key.                                            "#('base' 'erp_model' 'erp_labels' 'erp_crm')"
deal := snap view: ((snap rootAt: '__catalog') at: 'erp.Opportunity').
deal currency.                                                "'USD': erp_crm's default shadows erp_labels'"
(deal resolve: 'currency') module.                            "'erp_crm'"
```

### Alternatives considered

- **S2, instance-side methods with `self` as a frame of the extension class** (`ErpCrmOpportunity >> label ^ self inherited label , …`). The most familiar look. Rejected: a self-send of a name the same extension class defines runs that class's method, never a later module's override, so open recursion (constraint 1) differs from Python; and `self` is a frame, not the record, while looking like it.
- **S3, one declaration method per module building data** (`ErpCrmModule class >> declare: m  (m extend: 'erp.Opportunity') default: 'currency' is: 'USD'; method: 'label' is: [:this | …]`). One class per module, no extension classes. Rejected: a definition is not a method (no implementors or senders per definition, one long method per module), and it diverges from the handoff's class-side `descriptors` spelling that phase 3 must meet (constraint 5).
- **S4, protoST mixins or a class built per linearization** (`uses:`, `addBehavior:`), giving native `super`. Rejected: an own attribute or an object parent's field must shadow a module method at an earlier position, which class dispatch cannot express; and the order would be protoST's mixin order, not C3.
- **The super-send selector:** `inherited` (recommended: says what it reaches); `next`; `super` (reads as Smalltalk's `super` but means the next definition in the linearization, not the superclass; needs a parser check); `_super` (Python's name; reads as private in Smalltalk).
- **Arguments:** the keyword Dictionary above (recommended: Python's keyword arguments, optional keywords as in `base`'s `read_data_file`) or strictly positional blocks (simpler, but `read_data_file: p module: m` and `read_data_file: p binary: b` have the same arity and cannot both exist).
- **Data defaults:** unary class-side methods (recommended: one method per definition, as Python's class attributes) or one `defaults` Dictionary per extension.
- **Module discovery:** loaded subclasses (recommended: the class list is the table) or an explicit `PBModule register:` at load (rejected: a process-wide mutable table).

### S1-D: declarations in modules (gate answer 4; approved by the maintainer on 2026-12-19, P2-11)

Gate answer 4 brings the catalog's `Module` records into this phase, so a Smalltalk module must declare what a
Python module declares with descriptors, intents, `__constraints__` and semantic dunders. S1 reserved `descriptors`
for this (constraint 5); S1-D completes it. It changes nothing S1 approved.

- **A type declaration** (Python's semantic class) is an extension class that answers **`typeName`** instead of
  `extends` (the handoff's spelling, `docs/kit/semantic/protoBaseST-handoff.md:17`). A subclass of
  **`PBRelationship`** (itself a subclass of `PBExtension`) declares a relationship type. Optional **`supertypes`**
  (Array of type names; they are also the extension's registry parents, `classes.py:288-292`); `parents` is refused
  on a type declaration.
- **A plain extension** answers `extends` and optionally `parents`, as in S1.
- Either may answer **`entity`**: an Array of Associations, keyed by the catalog's names for Python's dunders:
  `meaning`, `label`, `help`, `synonyms`, `key`, `certification`, `abstract`, `disjoint_with`, `complete`,
  `identified`, `validity` (a `PBValidity`). A String label means `{'und' -> label}` (R267).
- **`descriptors`** answers an Array, in declaration order, of descriptors, intents and invariants: the order of the
  catalog's elements (Python's class body order; invariants keep their own order and follow, as
  `__constraints__` does). Descriptor classes end in `Descriptor`, because `PBField` is already the query's key-term
  builder (read API sketch section 6 point 8): `PBFieldDescriptor`, `PBComputedDescriptor`,
  `PBAggregateDescriptor`, `PBRelationDescriptor`, `PBRoleDescriptor`, `PBRelationToDescriptor`; `PBEnum`,
  `PBValidity`, `PBInvariant`, `PBIntent`. Required arguments are keywords (`named:`, `type:`, `target:`,
  `expression:`); Python's optional keyword arguments are an Array of Associations after `with:`, keyed by
  Python's names (`'unknown_allowed'`, `'index_by'`, `'commutes_with'`), as S1's keyword Dictionary. A value type
  is the catalog's value kind (`'decimal'`, `'date'`, …, R268) or a `PBEnum`. An expression is a text in the
  subset's grammar or a tree (Array); a block is refused (Python's callable `Computed` is Python-only, R276).
- **The reserved class-side selectors** are now `extends parents typeName supertypes entity descriptors`; a
  definition of one of these names is `PBValidationError`.
- **An intent** is a method: `PBIntent named:with:do:` carries the block S1's argument rule calls (`[:this | …]`,
  `[:this :arg :keywords | …]`). Through a view, an intent is refused as Python refuses a call off a semantic session
  (`classes.py:454-466`): `PBUserError` "The intent 'confirm' of '<type name>' is invoked on a version obtained
  from a SemanticSession; this version was not". Running intents is phase 5.

`acme_sales`'s order, then:

```smalltalk
PBExtension subclass: #AcmeSalesOrder.
AcmeSalesOrder class >> typeName ^ 'acme.sales.Order'.
AcmeSalesOrder class >> entity
  ^ { 'meaning' -> 'A customer''s order to the company; open, confirmed or cancelled'.
      'label' -> 'Order'. 'synonyms' -> #('purchase order'). 'key' -> #('company' 'number') }.
AcmeSalesOrder class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int'
        with: { 'required' -> true. 'label' -> 'Number'. 'meaning' -> 'Sequential per company, assigned at creation' }.
      PBFieldDescriptor named: 'state' type: (PBEnum values: #('open' 'confirmed' 'cancelled'))
        with: { 'default' -> 'open' }.
      PBFieldDescriptor named: 'date' type: 'date'.
      PBRelationDescriptor named: 'company' target: 'acme.core.Company'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'orders' }.
      PBRelationDescriptor named: 'customer' target: 'acme.sales.Customer'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'orders' }.
      PBRelationToDescriptor named: 'lines' target: 'acme.sales.OrderLine' with: { 'role' -> 'order'. 'ordered' -> true }.
      PBAggregateDescriptor named: 'total'
        with: { 'over' -> 'lines'. 'sum' -> 'amount'. 'maintained' -> true. 'unit' -> 'currency:order' }.
      PBIntent named: 'add_line'
        with: { 'meaning' -> 'Add a product to the order with an agreed quantity and price'.
                'commutes_with' -> #('add_line' 'remove_line').
                'parameters' -> { 'product' -> 'acme.catalog.Product'. 'quantity' -> 'decimal'. 'price' -> 'decimal' } }
        do: [:this :product :keywords | this relate: 'acme.sales.OrderLine' order: this product: product keywords: keywords].
      PBIntent named: 'confirm'
        with: { 'meaning' -> 'Confirm the order; it accepts no new lines afterwards'. 'requires' -> 'state == ''open''' }
        do: [:this | this record with: 'state' value: 'confirmed'] }.
```

**Alternatives considered:** Python's names (`PBField named:` as in the handoff; rejected: `PBField` is the query
key term, and one name meaning two things is the drift the tutorial warns against); one class-side method per
descriptor (rejected: a descriptor would look like a data default, and the element order, which the stored record
keeps and the loading rule compares, `store.py:499-500`, would be the selector table's); supertypes through
Smalltalk subclassing (rejected: one superclass, where a type may have several supertypes in C3 order).

## Global Constraints

- `ProtoBase` is read only, at `v2.0.0rc6`; protoCore and protoST are not changed; a need goes to the ledger as a request (spec 4).
- R-P1: byte parity for the core (nothing is written in this phase), behavioural parity for the rest: same questions, same answers, in a Smalltalk spelling. A refusal keeps Python's text where Python has one; where the Smalltalk cause differs (no Smalltalk version instead of no Python module) the text keeps Python's structure and names the same things.
- R-P4: a database listing a module with no Smalltalk version is refused with `PBNotSupportedError` naming the module.
- Byte or answer claims need a vector or a recorded comparison in a test, else the text says "not verified" (spec 3.3).
- Nothing in this phase writes registry state, catalog records, records with parents or catalog objects:
  installing is phase 5. Records with parents may be built in memory; saving one keeps phase 1's refusal. The space
  binding is per-space read state (one `Atom` per space, ruling 11), never written to storage.
- Names: the `PB` prefix and house style (class comment at the top of each file, immutable objects from a class-side constructor and a once-only `_set…`, `PBDBError` subclasses); every method that assigns an instance variable is listed in `tests/unit/_ivar_allowlist.txt`. Product name `proto_db`, never "ProtoDB". Docs and comments in professional English.
- Tests: `tests/run_tests.sh <paths>`; each `.st` test starts with an `"EXPECT: …"` line; interop tests source `tests/interop/env_rc6.sh` and exit 77 without the rc6 venv. TDD: the failing test first, its failure quoted in the commit body. Each task runs its own tests; the full suite runs once, in Task 16.
- Docs updated in the task that changes the behaviour: `docs/reference.md`, `docs/deviations.md`, `docs/not-done.md`, `docs/decisions.md` (rows `P2-n` in section 6), `CHANGELOG.md` under `## Unreleased` / `### The runtime registry, read side (rc6 parity, phase 2)`.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No `rm -rf`, `git clean`, `pkill`; scratch files in the scratchpad; tests use `mktemp -d` under `trap`.
- **Tasks 9 to 16 do not start before Task 8 records the maintainer's answers. S1-D was approved on 2026-12-19 (decision row P2-11), so Tasks 9d, 11 and 12 do not wait for anything further** (spec 11: the spelling is the maintainer's).
- Evaluation stays in phase 3: a computed or aggregate descriptor found by a lookup answers its position, module and
  kind; reading its value is `PBNotSupportedError` (P2-15).

## Review Focus

1. **A module list written by another writer that does not start with `base`** (`(('erp_model', ()), ('base', ()))`): read as if `base` came first (R235), the registry built, no error. Test in Task 6 (`registry_roots.st`).
2. **The same module set installed in two orders** in two databases: identical load order, chains, parents and lookups (R253, R257). Test in Task 4 (`registry_load_order.st`, list orders permuted) and Task 13 (the corpus has `05_modules_and_composition` lists in two orders).
3. **A misspelt parent registry name** (`parents ^ #('erp.Opportunty')`): an empty node, `base` still last, the lookup continues, `unknownNames:` lists it. Test in Task 5 (`resolution_registry.st`).
4. **An object that lists `base` before another registry name**: no C3 order, `PBValidationError` with Python's text naming the nodes. Test in Task 5.
5. **Two parent records of one oid** (a stub and a loaded record, or two versions): one node, the first met wins, the second's fields are never read (R159). Test in Task 3 (`resolution_objects.st`).
6. **A transaction on a list the space never adopted** (another process installed a module): it starts, reads plain
   roots, and raises the mismatch only at its first resolution through the registry; after `reloadRegistry:` the
   next transaction resolves. Test in Task 9a (`registry_binding.st`, `rc6_binding_mismatch.sh`).
7. **The fallback with two databases listing the same modules in two orders**: one list, no error (R257). Test in
   Task 9a.
8. **A module item's elements in another order** than Python's: unequal; the order is the `descriptors` Array's.
   Test in Task 9d (`declarations.st`).

---

## File Structure

| Path | Responsibility | Task |
|---|---|---|
| `tests/unit/registry_checklist.tsv`, `.sh` | every rc6 registry test: ported, deferred to a task, assigned to phase 3 or 5, or n/a | 1 |
| `tests/conformance/fetch_resolution_vectors.sh`, `vectors-resolution/` | resolution vectors recorded from rc6 (JSON + SHA-256) | 1 |
| `tests/interop/py_rc6_resolution_vectors.py` | the recorder: cases from the rc6 tests and the two vector spaces | 1 |
| `tests/conformance/rc6_sections.tsv`, `.sh` | phase-2 rows; phase `2` accepted | 1 |
| `docs/tutorial/model/08-modules-and-extension.md`, `examples/model/08_modules_and_extension_*.st`, `examples/model/build_modules.py`, glossary, concept map | chapter M8 draft | 2, 14 |
| `src/protobase/records.st` | `PBObject class >> withAll:parents:`, `withParents:` (in memory) | 3 |
| `src/protobase/resolution.st` (new) | `PBResolution`, `PBResolved`: C3, walk, positions | 3, 5 |
| `src/protobase/modreg.st` (new) | `PBCall`, `PBDefinition`, `PBExtensionDeclaration`, `PBModuleDeclaration`, `PBModuleDirectory`, `PBRegistry`, `PBChainLink` | 4 |
| `src/protobase/catalog.st` (`PBRegistryRoots` too), `space.st` | registry roots read; a snapshot's registry; the refusal | 6 |
| `tests/interop/py_rc6_resolution.py`, `_st_rc6_resolution.st`, `rc6_corpus_resolution.sh`, `compare_resolution.py` | the corpus comparison | 7, 13 |
| `src/protobase/extensions.st` (new) | `PBModule`, `PBExtension`, `PBObjectView`, `PBBoundMethod`, `PBModuleDirectory image` | 9 |
| `src/protobase/modules/base.st` | `base`, `PBDataFile` (refuses after the path checks until protoST's primitive) | 10 |
| `src/protobase/modules/erp_*.st`, `acme_*.st`; `tests/conformance/_rc6_registry_fixture.st` | the shipped and test modules | 9, 11, 12 |
| `tests/interop/py_rc6_module_records.py`, `_st_rc6_module_records.st`, `rc6_module_records.sh` | module records compared with Python's | 11, 12 |
| `src/protobase/binding.st` (new) | `PBSpaceRegistries`, `PBBindingTable`, `PBBinding` | 9a |
| `src/protobase/space.st`, `transactions.st` | `reloadRegistry:`, `fallbackRegistry`, `view:` on the space; a transaction's binding, `registry`, `view:` | 9a |
| `tests/unit/registry_binding.st`, `registry_binding_concurrency.st`, `tests/interop/rc6_binding_mismatch.sh`, `py_rc6_binding_fixture.py` | the binding | 9a |
| `src/protobase/exprtext.st` (new) | `PBExpressionText` (parse, check, dependencies), `PBInvariant class >> nameOf:` | 9b |
| `tests/interop/py_rc6_expression_text_vectors.py`, `tests/conformance/fetch_expression_text_vectors.sh`, `vectors-expression-text/`, `tests/conformance/rc6_expression_text.st`, `tests/unit/expression_text.st` | the text form against rc6 | 9b |
| `tests/unit/declarations_checklist.tsv`, `.sh` | every rc6 test of descriptors, semantic classes, expressions and composition: ported, deferred, phase-3/5, n/a | 9b |
| `src/protobase/catalogitems.st` (new) | `PBCatalogItems`: stored Module items, install markers, a code module's item | 9c, 9d |
| `tests/unit/catalog_module_items.st`, `tests/conformance/rc6_catalog_modules.st`, `tests/interop/py_rc6_module_items.py`, `_st_rc6_module_items.st`, `rc6_corpus_module_items.sh` | Module items read and compared | 9c, 9d |
| `src/protobase/declarations.st` (new) | S1-D: descriptors, `PBEnum`, `PBValidity`, `PBInvariant`, `PBIntent`, `PBRelationship`, the compiler into declarations | 9d |
| `tests/conformance/_rc6_catalog_fixture.st`, `tests/unit/declarations.st`, `tests/unit/descriptor_resolution.st` | the catalog fixture in Smalltalk; S1-D; static descriptor resolution | 9d |
| `docs/proposals/2026-12-19-protost-open-file-identity.md` | the request to protoST | 10 |

`src/protobase.st` imports `protobase/resolution`, `protobase/modreg` (Tasks 3-4), then, after `modreg`: `exprtext`, `declarations`, `catalogitems`, `extensions`, `binding`, `modules/base` (each in the task that creates it), after `records` and before `space`.

---

## Before the gate (Tasks 1-7 may run before the maintainer's approval)

### Task 1: The registry checklist, the phase-2 sections and the recorded resolution vectors

**Files:**
- Create: `tests/unit/registry_checklist.tsv`, `tests/unit/registry_checklist.sh`, `tests/interop/py_rc6_resolution_vectors.py`, `tests/conformance/fetch_resolution_vectors.sh`, `tests/conformance/vectors-resolution/` (by running the script)
- Modify: `tests/conformance/rc6_sections.tsv`, `tests/conformance/rc6_sections.sh`, `tests/run_tests.sh` (`TOOLING`: the fetch script)
- Docs: `docs/deviations.md` ("Conformance vectors": resolution vectors are recorded from rc6, none ship), `CHANGELOG.md`

**Interfaces:**
- Produces: `vectors-resolution/cases.json`, a list of cases `{"id", "source" ("<rc6 test file>::<function>" or a vector space), "objects": [{"name", "attrs", "parents": [name or object name]}], "modules": [{"name", "depends", "extensions": [{"registry_name", "parents", "definitions": [[name, "data", value] or [name, "method"]]}]}] or null, "list": [module names] or null, "expect": {"linearization": [...]} or {"error": class, "text"} , "lookups": [{"object", "name", "position", "kind", "value", "module", "registry_name"} or {"object", "name", "error", "text"}], "super": [{"object", "registry_name", "module", "name", "position", "value"}]}`; values in `PBNotation`'s JSON form; `vectors-resolution/cases.sha256`. A method is recorded by its position and module only.
- Produces: `registry_checklist.tsv` rows `rc6 file::function<TAB>status<TAB>a<TAB>b`, status `ported <test file> <label>`, `deferred <task 2..16> <reason>`, `deferred phase-3|phase-5 <reason>`, `n/a <Python-only API|deviation: P2-n> <reason>`.

- [ ] **Step 1: Failing checks.** Add the two phase-2 rows of Step 2 to `rc6_sections.tsv` first. `registry_checklist.sh` (on `tests/lib/checklist_rows.sh`, tag `v2.0.0rc6`, the eleven files above, plan `docs/superpowers/plans/2026-12-19-phase2-registry-read.md`, tasks 1-16 with letters (9a-9d), named tasks `phase-3 phase-5`; with `PHASE2_FINAL=1` a row deferred to a numbered task is an error, `phase-3`/`phase-5` rows are not). `rc6_sections.sh`: phase `2` is accepted with phase 1's rules (a test file that exists and contains the section name; `planned:` allowed unless `STRICT=1`). Run both. Expected: FAIL (no `registry_checklist.tsv`); FAIL (`parents_database: phase 2`, the phase is refused today).
- [ ] **Step 2: Write the TSV**, one row per test function. Assignments: C3, parents, positions, empty nodes, `base` last, `_super` positions, load order, `unknown_names`, roots reading, `listed_modules`, the build refusals, `install_plan` → deferred to Tasks 3-7 (core) or 9-13 (spelling, `base`); install, merges, commit, binding, mismatch, `reload_registry`, `set_catalog_object`, concurrency → `deferred phase-5`; semantic-class implicit parents, descriptors → `deferred phase-3`; code-object indexing, generators, coroutines, `contextvars`, `importlib.reload`, `functools.wraps` → `n/a Python-only API` with the Smalltalk reason (the view carries its extension, so no code lookup exists). Rows `parents_database 2 planned:tests/conformance/rc6_resolution.st`, `registry_database 2 planned:tests/conformance/rc6_registry_read.st` in `rc6_sections.tsv`.
- [ ] **Step 3: The recorder.** `py_rc6_resolution_vectors.py OUTDIR` (rc6 venv, `PYTHONPATH_RC6`), one case per rc6 test listed `deferred 3..5` whose subject is linearization, lookup or super position, built with `DBObject(parents=…)` in memory and `Registry.build` over modules it declares with `proto_db.registry.module` (data defaults, and methods whose body returns a marker), plus the cases of the two vector spaces: `parents` (no list: `named`/`order` lookups and the "needs a registry" error; and again with the conformance modules passed explicitly) and `registry` (the catalog objects with the database's list). `fetch_resolution_vectors.sh` runs it into `vectors-resolution/` and writes the SHA-256; it prints `resolution vectors: N cases`.
- [ ] **Step 4: Run** `tests/conformance/fetch_resolution_vectors.sh`, then Step 1's checks. Expected: the count printed; both PASS. Pin the case count and digest in the script's comment.
- [ ] **Step 5:** Docs; commit `Phase 2: registry checklist, phase-2 sections, resolution vectors recorded from rc6`.

### Task 2: Chapter M8 drafted against the approved spelling

**Files:**
- Create: `docs/tutorial/model/08-modules-and-extension.md`, `examples/model/08_modules_and_extension_1_simple.st`, `_2_realistic.st`, `_3_edge.st`, `_exercises.st`, `examples/model/build_modules.py`
- Modify: `docs/tutorial/model/glossary.md` (module, registry module, extension, registry name, parents, linearization, C3, load order, data default, `inherited`, catalog object, `base`), `docs/concepts/README.md` (the map line for M8), `docs/tutorial/model/README.md` (M8: "draft; reading parts run from phase 2, installing from phase 5"), `examples/model/README.md`, `tests/interop/rc6_corpus_scripts.tsv` (a `model` row for `build_modules.py`)

**Interfaces:**
- Consumes: the spelling section above (S1, approved), and S1-D; spec 7.3 and 7.5.
- Produces: `build_modules.py` writes, with rc6 from `PROTOBASE_REPO`, a database `erp` with `erp_model`, `erp_labels`, `erp_crm` installed (chapter 8 of `proto_db`'s storage tutorial, `08_extensible_models.py`) and two opportunities; programs read its directory from `PROTOBASEST_MODEL_MODULES`.

- [ ] **Step 1:** Write the chapter in the pattern of spec 7.5: the problem (two teams extend one kind of thing without editing each other's code), the concept (modules, extension, a deterministic order everyone reads in), then the names; Smalltalk inheritance compared (what is familiar: super sends, lookup; what differs: extension of another module's type, the order fixed by the set of modules, the extension recorded in the database, `inherited` meaning the next module's definition); "Ask the model" (which modules a database lists, which definition answers and from which module); "the copy that drifts" (a subclass per customer, kept in one image); Python's side quoted from `proto_db`'s `08-extensible-models.md` at the tag (P0-3); exercises; "what this does not do" (installing waits for phase 5; computing values and entity reads for phase 3). A banner says the chapter is a draft against the approved spelling (S1, P2-1; S1-D, P2-11).
- [ ] **Step 2:** Programs with `"EXPECT: m08_N ok (k checks)"`. `_1_simple` (runs in phase 2 once Tasks 9-14 land; until Task 14 it carries the P0-2 guard `PENDING: phase 2 Task 14`): the load order `#('base' 'erp_model' 'erp_labels' 'erp_crm')`, the chain of `erp.Opportunity` newest first `#('erp_crm' 'erp_labels' 'erp_model')`, the catalog object's linearization, `currency` = `'USD'` from `erp_crm`. `_2_realistic` (`PENDING: phase 3`): a deal's `label` through `inherited`. `_3_edge` (same guard as `_1`): a record listing `base` before `erp.Opportunity` refused; a database listing a module with no Smalltalk version refused, naming it.
- [ ] **Step 3:** `build_modules.py` and its TSV row.
- [ ] **Step 4: Run** `tests/docs/model_glossary_order.sh tests/docs/tutorial_chapters_sync.sh tests/docs/markdown_anchors.sh` and `tests/run_tests.sh examples/model tests/interop/rc6_corpus_dumps.sh`. Expected: PASS; the M8 programs SKIP; the corpus gains `model/modules` and still dumps identically.
- [ ] **Step 5:** Commit `docs: chapter M8 draft against the approved module spelling`.

### Task 3: Records with parents in memory, and C3 over object parents

**Files:**
- Modify: `src/protobase/records.st`, `src/protobase/registry.st` (an unsaved envelope keeps its parents), `src/protobase.st`
- Create: `src/protobase/resolution.st`, `tests/unit/resolution_objects.st`, `tests/conformance/rc6_resolution.st` (object-only cases)

**Interfaces:**
- Produces: `PBObject class >> withAll: anArray parents: aCollection` and `PBObject >> withParents: aCollection` (unsaved; validated as `dbobject.py:100-124`, `PBValidationError` with its texts; saving keeps phase 1's format-5 refusal); `PBResolution class >> linearize: aRecord registry: aRegistryOrNil` (Array: the record, then the nodes: records, opaque atoms, Strings); `PBResolution class >> resolve: aName in: aRecord registry: aRegistryOrNil` → `PBResolved`; `PBResolved >> value position kind module registryName isMiss` (`position` 0, an Integer k, or `{k. j}`; `kind` `#own #data #method #miss`); a miss answers kind `#miss`, value nil, position nil.

- [ ] **Step 1: Failing tests.** `resolution_objects.st`: a diamond of four records (C3 order as Python's); an inconsistent hierarchy → `PBValidationError` "Inconsistent parent hierarchy: no C3 linearization can order proto_db.core.dbobject.DBObject <oid>, …"; a stored parent cycle (two hand-built records referring to each other through the `_payload_storage` test helper) → `PBCorruptionError` "A parent cycle among the stored objects …"; Review Focus 5 (a stub and the loaded record of one oid: one node, the first's fields); an opaque-atom parent contributes its fields; own attributes at position 0; a miss; `withAll:parents:` refusals (empty name, not a String nor parented atom, twice). `rc6_resolution.st` (rc6 edition): every case of `vectors-resolution/cases.json` with `modules: null` passes; others are counted and printed as `NOTE: N cases wait for Task 5`. Run. Expected: FAIL (`withAll:parents:` not understood).
- [ ] **Step 2: Implement** `withAll:parents:`, `withParents:`, and `PBResolution`'s walk (`_compute`'s iterative depth-first walk and `c3_merge`, `resolution.py:804-865`, never recursing; node keys: the String or the oid).
- [ ] **Step 3: Run** both and `tests/run_tests.sh tests/unit tests/conformance`. Expected: PASS.
- [ ] **Step 4:** Docs (reference: `withAll:parents:`, `PBResolution`); commit `Phase 2: records with parents in memory, C3 over object parents`.

### Task 4: Declarations and the registry: load order, chains, parents, install plan

**Files:**
- Create: `src/protobase/modreg.st`, `tests/unit/registry_build.st`, `tests/unit/registry_load_order.st`
- Modify: `src/protobase.st`, `tests/unit/_ivar_allowlist.txt`

**Interfaces:**
- Produces: `PBDefinition class >> data: aValue` (canonical; an atom inside refused with `registry.py:533-535`'s text) and `method: aBlock` (a block of two arguments: the receiver and a `PBCall`, `selector`/`arguments`); `kind` (`#data`/`#method`), `value`. `PBExtensionDeclaration class >> registryName: aString parents: anArray definitions: anArrayOfAssociations qualname: aString` (checks `registry.py:438-448` and :484-492, the API names `atom_pointer context has_defined_attr oid parents with_ with_parents`). `PBModuleDeclaration class >> name: aString depends: anArray extensions: anArray dataDirectory: aStringOrNil source: aString` (checks :301-303). `PBModuleDirectory class >> withAll: anArrayOfDeclarations` (`declarationNamed:` or nil; two of one name refused). `PBRegistry class >> build: anArrayOfNames from: aModuleDirectory` and its answers `key`, `extensions`, `chainOf: aName` (Array of `PBChainLink`: `registryName module position definitions qualname`), `parentsOf: aName`, `unknownNames: anArray`, `shadowedNamesFor: aClass` (the definition names `aClass canUnderstand:`; Task 9's `shadowedNames` uses it), `dependsOf:`, `dataDirectoryOf:`. `PBRegistry class >> installPlanFor: aName over: anArrayOfNames from: aModuleDirectory` → `{ additions (Array of name -> depends). introduced (Array of registry names) }`.
- The refusals keep Python's texts: list checks (:718-729), "Module {name!r} depends on {dependency!r}, which is not installed", `base` with dependencies, cycles, parent-name cycle. A name the directory lacks: `PBNotSupportedError` "Module '<name>' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)" — Python's "Module '<name>' cannot be imported from …" with the Smalltalk cause (decision row P2-3).

- [ ] **Step 1: Failing tests.** `registry_load_order.st`, ported from `test_registry_load_order.py` with its modules declared as data: independent modules in name order whatever the list order (key `#('base' 'regtb_alpha' 'regtb_omega')`, chain of `regtb.Item` newest first `#('regtb_omega' 'regtb_alpha')`, `parentsOf: 'regtb.Item'` = `#('regtb.FromAlpha' 'regtb.FromOmega' 'base')`); a dependency wins over the name order (`#('base' 'regtb_zeta' 'regtb_first')`); code-point order (`'Regtb_upper'` before `'regtb_alpha'`); `base` first though `'aaa_regtb'` sorts before it; permutations of one set give equal registries (Review Focus 2). `registry_build.st`: every refusal above with its text; `unknownNames:`; `installPlanFor: 'conformance.sales' over: #()` = additions `base -> #()`, `conformance.base -> #()`, `conformance.sales -> #('conformance.base')`, introduced `#('base' 'acme.Partner' 'acme.sales.Order')`. Run. Expected: FAIL.
- [ ] **Step 2: Implement** (`_load_order`, `_cycle`, `_assemble`, `install_plan`, iteratively; Python's code-object uniqueness check has no counterpart: n/a row).
- [ ] **Step 3: Run** both and `tests/run_tests.sh tests/unit`. Expected: PASS (the allowlist test included).
- [ ] **Step 4:** Docs; commit `Phase 2: module declarations and the registry, load order R253-R257`.

### Task 5: Resolution through registry names

**Files:**
- Modify: `src/protobase/resolution.st`
- Create: `tests/unit/resolution_registry.st`
- Modify: `tests/conformance/rc6_resolution.st` (every case)

**Interfaces:**
- Consumes: `PBRegistry` (Task 4).
- Produces: name nodes in `linearize:registry:` and `resolve:in:registry:`; `PBResolution class >> resolve: aName in: aRecord registry: aRegistry after: aChainLink` (the super-send core: from `(k, position + 1)` of the link's registry name in the record's linearization); `PBResolution class >> invoke: aResolved on: aReceiver call: aPCall` (a method's block, or `PBValidationError` for a data hit called with arguments); a name that is not an attribute name → `PBValidationError` "'<name>' is not an attribute name" (`resolution.py:660-664`); reaching a name node with nil registry → `PBNotSupportedError` with `resolution.py:516-518`'s text.
- The `UNDECLARED` protocol of `resolution.py:424-448` and `_value_at` :451-460: `PBDefinition class >>
  descriptor: anObject` (kind `#descriptor`; `anObject` answers `valueFor: aReceiver`), `PBResolution class >>
  undeclared` (a unique marker). The walk passes over a descriptor definition whose `valueFor:` answers it and goes
  on; when nothing after it answers, the result is a miss at the first passed position (`PBResolved` kind `#miss`,
  position that `{k. j}`). Task 9d gives the real descriptors; Task 5 tests the protocol with a test-only class.

- [ ] **Step 1: Failing tests.** `resolution_registry.st`: the `parents` vector's `order` with the conformance modules: linearization `order, base object, mixin object, 'acme.sales.Order', 'acme.Partner', 'base'`; `kind` → `'base'` at 1 (left before right), `status` → `'draft'` at `{3. 0}`, `number` → 7 at 0, `rate` → 0.21 at 1; `named` without a registry → the "needs a registry" text; Review Focus 3 and 4; an empty node; `base` last from any name; a super position past the end of a chain → miss. `rc6_resolution.st`: every case passes; `NOTE:` line gone. `resolution_registry.st` also: a descriptor stub answering `undeclared` at `{3. 0}` and a data default at `{3. 1}` → the data default; only the stub → miss with position `{3. 0}`. Run. Expected: FAIL.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run** both, `tests/conformance/rc6_sections.sh` (the `parents_database` phase-2 row loses `planned:`). Expected: PASS.
- [ ] **Step 4:** Docs; commit `Phase 2: resolution through registry names, positions and super-send starts`.

### Task 6: The registry roots, a reader's registry, and the refusal of a missing module

**Files:**
- Modify: `src/protobase/catalog.st` (`PBModuleList >> entries`, `names`; `PBRegistryCatalog >> at:`, `names`), `src/protobase/space.st` (`PBSnapshot`), `tests/unit/_ivar_allowlist.txt` (the snapshot's registry is written once, by a compare-and-swap from nil, decisions.md section 5 ruling 11)
- Create: `tests/unit/registry_roots.st`, `tests/conformance/rc6_registry_read.st`, `tests/unit/registry_missing_module.st`, `tests/interop/rc6_missing_module.sh`, `tests/interop/py_rc6_missing_module.py`
- Docs: `docs/deviations.md` (no remembered failure, R202: every lookup builds again, so a module loaded later is found and the text never carries Python's "remembered" suffix), `docs/decisions.md`: nothing (P2-3 is recorded; the refusal timing is P2-2, recorded by Task 8)

**Interfaces:**
- Produces: `PBModuleList >> entries` (checked, `registry.py:1049-1065` texts), `names` (R235); `PBRegistryCatalog >> at: aName` (nil or the catalog object; checked as :1104-1115), `names`; `PBRegistryRoots class >> listedModulesIn: aRootsDictionary` (:1122-1138, its corruption text); `PBSnapshot >> registryFrom: aModuleDirectory` (lazy, kept by the snapshot, written once by a compare-and-swap from nil; nil for an empty list; a failure is `PBNotSupportedError` "Database '<db>' lists modules this process cannot load: " followed by the Task-4 text). A transaction gets no `registryFrom:`: its registry is the space's binding (Task 9a), and a directory-given registry would bypass the mismatch. Task 9 adds `PBSnapshot >> registry` (the space's directory); Task 9a adds `PBTransaction >> registry`. Also produced: `PBRegistryRoots class >> listedModulesOrNilIn: aRootsDictionary` (`transactions.py:1079-1086`: nil when `__currentModules` is not registry state, used by Task 9a at transaction start).

- [ ] **Step 1: Failing tests.** `registry_roots.st`: malformed module lists and catalogs (hand-built payloads) with Python's texts; Review Focus 1; a `__currentModules` holding a `PBObject` refused. `rc6_registry_read.st` (rc6 edition): the `registry` vector: `names` = the manifest's `installed`; `PBRegistryCatalog names` = `catalog_names`; each catalog object's parents = `(name)`; `registryFrom:` a directory of the conformance declarations (built as data, `tests/conformance/_rc6_registry_fixture.st`, rewritten in Task 9) answers key `#('base' 'conformance.base' 'conformance.sales')`. `registry_missing_module.st`: the `registry` vector with a directory lacking `conformance.sales` → the full text naming `'conformance.sales'`; lacking both → names `'conformance.base'` (list order); `PBNotation dumpSpace:` of the same space still works (no registry needed). `rc6_missing_module.sh`: in the rc6 corpus, the spaces of `semantic/01a_your_first_model` (`library_model`) and `semantic/08_one_question_one_tree`'s second space (`erp_priced`): Python's `snapshot.registry` raises with "Module '<m>' cannot be imported from"; protoBaseST's `registryFrom:` (directory: every declaration of this phase; before Task 11, only `base` as data) raises `PBNotSupportedError` whose text starts `Database '<db>' lists modules this process cannot load: Module '<m>' `. Run. Expected: FAIL. `registry_missing_module.st` and `rc6_missing_module.sh` use snapshots only.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run** the four tests and `tests/conformance/rc6_sections.sh` (the `registry_database` phase-2 row loses `planned:`). Expected: PASS.
- [ ] **Step 4:** Docs (reference: the registry roots, `registryFrom:`); commit `Phase 2: registry roots read, a reader's registry, missing modules refused as proto_db refuses them`.

### Task 7: The corpus resolution harness

**Files:**
- Create: `tests/interop/py_rc6_resolution.py`, `tests/interop/_st_rc6_resolution.st`, `tests/interop/compare_resolution.py`, `tests/interop/rc6_corpus_resolution.sh`, `tests/interop/rc6_corpus_modules.tsv`

**Interfaces:**
- Consumes: the corpus generator of phase 1 (`py_rc6_corpus.py`, `corpus.json` with each space's mapping).
- Produces: per space, JSON `{"databases": {db: {"list": [...], "registry": {"key": [...]} or {"error", "text"}, "objects": {oid hex: {"linearization": [{"oid"} or {"name"}] or {"error","text"}, "names": {name: {"position", "kind", "value", "module", "registry_name"} or {"error","text"}}}}}}}`. Objects: every atom with persisted parents reachable from the current roots and mutables of every database, keyed by oid; names: own attributes of the object and of every object node, every definition name of every chain, and `zz_missing`; Python resolves each inside `with snapshot:`; descriptor hits are written `{"kind": "descriptor", "descriptor": <Field|Computed|Aggregate|Relation|Role|RelationTo>, "position", "module", "registry_name"}`, plus `"value"` for a `Field` (its default) and the three ends (`null`); a Computed or Aggregate value is not recorded (its evaluation may raise; phase 3 compares it). `_st_rc6_resolution.st PYJSON SPACE OUT` reads Python's names and resolves exactly those, plus the definition names its own registry has, through `registryFrom: PBModuleDirectory …` (Task 9 changes it to `registry`). `rc6_corpus_modules.tsv`: every module the corpus lists, `<module><TAB>smalltalk <file>` or `<module><TAB>none <reason>`.
- `compare_resolution.py PY ST` (`python3 -I`): exact equality, except two named rules: `DESCRIPTOR` (a Python descriptor hit is not compared, counted; phase 3 compares it) and `MISSING_MODULE` (a Python error "Database 'd' lists modules this process cannot load: Module 'm' cannot be imported from" matches a protoBaseST error with the same `d` and `m` and the Task-4 text, and only when `m` is `none` in the TSV). The test prints `NOTE: <group>: N objects, M names, D descriptor names (phase 3), R refused databases` and fails on the first difference with the space, oid and name. Keep the `DESCRIPTOR` rule as written; Task 9d narrows it.

- [ ] **Step 1:** Write the three programs and the TSV (every module `none: Smalltalk version lands in Task 11/12` except `base` and the conformance modules); `rc6_corpus_resolution.sh` sources `env_rc6.sh`, generates the corpus into `mktemp -d`, runs both dumpers per space, compares. Run it. Expected: PASS with every database listing an `erp_*` or `acme_*` module refused by the `MISSING_MODULE` rule; the vector spaces compared in full.
- [ ] **Step 2:** Commit `Phase 2: corpus resolution compared with proto_db's`.

## The gate

### Task 8: Record the maintainer's answers and the approval of S1-D

**Files:**
- Modify: `docs/decisions.md` (section 6, rows P2-1, P2-2, P2-4, P2-9, P2-10, P2-11), `docs/superpowers/specs/2026-12-18-rc6-parity-design.md`
  (section 6: phase 2 gains the items below, phases 3 and 5 lose them, each with "moved by the gate answers of
  2026-12-19, decisions P2-9, P2-10"), `docs/superpowers/specs/2026-12-18-read-api-sketch.md` (section 6 point 8:
  answered by S1-D in phase 2), `.superpowers/sdd/2026-12-18-rc6-parity/progress.md` (the gate's outcome),
  `tests/unit/registry_checklist.tsv` (rows reassigned, Step 3), `tests/unit/registry_checklist.sh` (named task
  `protost-fd`, exempt under `PHASE2_FINAL`)

Free numbers in section 6 at the time of writing: P2-1, P2-2, P2-4, P2-9 and on (P2-3, P2-5 to P2-8 exist).

- [ ] **Step 1: Record the answers**, verbatim quote first ("1:ok, 2:ok, 3:pedir implementación a protoST, 4: no
  Module desde ahora, 5: no, ahora"), one row each:
  - **P2-1** (Q1): S1 approved as proposed: module and extension classes, class-side definitions, blocks with the
    receiver first, `inherited`, the keyword-Dictionary argument rule, discovery of loaded `PBModule` subclasses,
    files under `src/protobase/modules/`, reading through `aSnapshot view:`/`aTransaction view:`, `PBObject >> at:`
    own-only. Why: the plan's constraints 1-5. Cost if wrong: Tasks 9-14.
  - **P2-2** (Q2): a database listing a module with no Smalltalk version is refused at the first resolution that
    needs its registry, never at open (Python's timing, `transactions.py:1173-1182`); spec R-P4's "refuses to open"
    is read as that. Phase 1's dumps of such spaces keep working.
  - **P2-4** (Q3): `read_data_file` refuses after the path checks with `PBNotSupportedError` naming the missing
    primitive until protoST provides the real path, type and identity of an open file; the request is
    `docs/proposals/2026-12-19-protost-open-file-identity.md`. No timing-dependent check is shipped (no-debt rule).
  - **P2-9** (Q4): the catalog's `Module` records are phase-2 module records: a Smalltalk module's item equals
    `module_contributions` for the same registry, and stored items are read; this brings forward the declaration
    spelling (S1-D), the expression text form and static descriptor resolution; evaluation, composition, the
    canonical form and the loading rule stay in phase 3 (finding A1).
  - **P2-10** (Q5): the space binding, adopted lists, the mismatch error, `reloadRegistry:` and the fallback are done
    in phase 2 on the read side; installs' adoption (`committing`, `committed`, `rebind`) stays in phase 5.
    `reloadRegistry:` is included because the mismatch text names it as the only recovery, and it writes nothing
    (finding A2).
  - **P2-11** (S1-D): approved by the maintainer on 2026-12-19, verbatim "aprobado, continuar": the declaration spelling of S1-D as written in the spelling section.
- [ ] **Step 2: Record S1-D's approval** (P2-11): S1-D was approved by the maintainer on 2026-12-19, verbatim "aprobado, continuar". Tasks 9d, 11 and 12 do not wait for anything further. No subagent review replaces this approval.
- [ ] **Step 3: Reassign checklist rows.** From `deferred phase-5` to `deferred 9a`:
  `test_registry_load_order.py::test_the_space_fallback_treats_two_orders_of_one_set_as_one_list`;
  `test_registry_database.py::` `test_mismatch_raises_after_a_foreign_install`,
  `test_reload_registry_clears_the_mismatch`, `test_a_transaction_keeps_the_registry_it_started_with`,
  `test_a_pager_on_a_stale_list_keeps_the_mismatch` (ported without its commit: writing a format-5 space is not
  this phase's), `test_reload_of_one_database_leaves_the_others`, `test_as_of_read_uses_that_version_list`,
  `test_as_of_read_of_the_bound_list_needs_no_scope`, `test_history_values_are_as_of_reads`,
  `test_an_undetermined_database_uses_the_one_bound_list`,
  `test_an_undetermined_database_in_a_space_of_several_lists_raises`;
  `test_registry_database_concurrency.py::` both rows; `test_registry_modules.py::`
  `test_concurrent_reads_of_a_built_registry`, `test_concurrent_builds_agree`. Rows of `test_base_module.py` whose
  subject is the open, the type check, the descriptor's real path or the content: `deferred protost-fd <reason>`.
  Run `tests/unit/registry_checklist.sh`. Expected: PASS.
- [ ] **Step 4:** Commit `Phase 2: the maintainer's answers recorded (P2-1, P2-2, P2-4, P2-9, P2-10, P2-11), S1-D approved`.

## After the gate (Tasks 9-16, including 9a-9d, run only once Task 8 is committed)

### Task 9: The spelling: module and extension classes, the object view

**Files:**
- Create: `src/protobase/extensions.st`, `tests/unit/module_spelling.st`, `tests/unit/object_view.st`
- Modify: `src/protobase.st`, `src/protobase/space.st` (`PBSnapshot >> registry`, `view:`; `PBObjectSpace storage:modules:`, `moduleDirectory`), `tests/conformance/_rc6_registry_fixture.st` (rewritten as two module classes and two extension classes), `tests/interop/_st_rc6_resolution.st` (`registry`), `tests/unit/_ivar_allowlist.txt`

**Interfaces:**
- Consumes: `PBModuleDeclaration`, `PBRegistry`, `PBResolution` (Tasks 4-5).
- Produces (S1 as approved): `PBModule class >> moduleName depends extensions dataDirectory declaration` (the `PBModuleDeclaration` compiled from the class: each extension class's own class-side unary selectors less the reserved selectors; a block answer → `PBDefinition method:` wrapping the argument rule; any other → `PBDefinition data:`; a keyword class-side selector, or one starting with `_`, or an API name → `PBValidationError` naming module, registry name and selector); `PBModuleDirectory class >> image` (every loaded `PBModule` subclass; two of one name refused); `PBExtension class >> extends parents`; `PBObjectView` (`record`, `registry`, `at:`, `includes:`, `resolve:`, `linearization`, `inherited`, `doesNotUnderstand:`, `=`/`hash` on the record and the registry, `printOn:`); `PBBoundMethod >> value`, `value:`, `value:keywords:`; `PBRegistry >> shadowedNames` (`shadowedNamesFor: PBObjectView`); `aSnapshot registry`, `aSnapshot view: aRecord`; `PBObjectSpace storage: aStorage modules: anArrayOfModuleClasses`; `PBObjectSpace >> moduleDirectory` (`PBModuleDirectory image`, or the classes `storage:modules:` gave, as a `PBModuleDirectory`, built once at construction). The compiler of class-side definitions excludes the reserved selectors of S1-D (`extends parents typeName supertypes entity descriptors`) from the start, so 9d adds behaviour without changing what a definition is. Transactions get their registry and views in Task 9a.

- [ ] **Step 1: Check protoST first:** `ErpLabelsOpportunity class selectors` answers only its own class-side selectors. If not, use `includesSelector:` over the class's own definitions or stop and file a protoST request in the ledger.
- [ ] **Step 2: Failing tests.** `module_spelling.st`: the samples of the spelling section compile to the declarations Task 4's tests built by hand (equal); each refusal; two classes of one module name refused; `storage:modules:` restricts. `object_view.st`: open recursion (an earlier module's method sending a name a later module overrides gets the later one); an own attribute shadows a method; `inherited` from the running extension and past the end (nil); `inherited` outside a method frame → `PBUserError`; the argument rule (unary, one keyword, keywords Dictionary; a mismatch → `PBValidationError` naming the definition); a definition the view understands reachable through `at:` and listed by `shadowedNames`; views are made by snapshots only. Re-run `rc6_registry_read.st` with the rewritten fixture. Run. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** the three tests, `tests/conformance/rc6_resolution.st`, `tests/interop/rc6_corpus_resolution.sh`. Expected: PASS.
- [ ] **Step 5:** Docs (reference: "Registry modules (read side, 0.5.0)"); commit `Phase 2: the Smalltalk module spelling and the object view`.

### Task 9a: The space binding: adopted lists, the mismatch, `reloadRegistry:`, the fallback

**Files:**
- Create: `src/protobase/binding.st`, `tests/unit/registry_binding.st`, `tests/unit/registry_binding_concurrency.st`,
  `tests/interop/py_rc6_binding_fixture.py`, `tests/interop/rc6_binding_mismatch.sh`
- Modify: `src/protobase.st`, `src/protobase/space.st` (`PBObjectSpace`: the registries object made by the
  constructor; `reloadRegistry:`, `fallbackRegistry`, `view:`), `src/protobase/transactions.st` (`PBTransaction`:
  the binding taken at start, `registry`, `view:`), `src/protobase/errors.st` (`PBDBError >> listedModules`,
  written once), `tests/unit/_ivar_allowlist.txt`
- Docs: `docs/reference.md` ("The space binding"), `docs/deviations.md` (reader-explicit resolution: no reader
  blocks, no per-object transaction registry, `_check_block` n/a; the texts of P2-12), `docs/decisions.md` (P2-12,
  P2-13, P2-14), `CHANGELOG.md`

**Interfaces:**
- Consumes: `PBRegistry build:from:` (Task 4), `PBRegistryRoots listedModulesOrNilIn:` (Task 6), `PBObjectSpace >>
  moduleDirectory` (Task 9), `PBClusterCoordinator >> committedRoot` (`src/protobase/cluster/coordinator.st:920`).
- Produces:
  - `PBBinding` (immutable but its registry): `names` (Array), `seq`, `key` (`{label. version}`), `origin`
    (`{label. epoch}` or nil), `registry` (nil until built; `_publishRegistry: aRegistry` writes it once by
    `compareAndSet: #registry from: nil to:` and answers the winner).
  - `PBBindingTable` (immutable): `bound` (name → `PBBinding`), `adopted` (name → Array of lists), `stale` (name →
    list), `seq`; `withBinding:for:`, `withStale:for:`, `withoutStale:`.
  - `PBSpaceRegistries class >> space: aSpace`; `started: aName names: anArray key: aKey origin: anOrigin` (→ a
    `PBBinding` or nil; `transactions.py:1338-1381`, every branch, the cluster rule through `committedOrigin`);
    `registryOf: aBinding database: aName` (builds with `space moduleDirectory` outside the swap loop, publishes
    once; a failure is Task 6's "Database '<db>' lists modules this process cannot load: …" carrying
    `listedModules`); `boundFor:names:key:origin:` (→ registry or the mismatch); `fallback` (→ registry, nil or
    the refusals); `reload: aName` (→ registry or nil; `:1289-1316`); `committedOrigin` (the coordinator's committed
    root as `{label. epoch}`, nil without a coordinator; `_committedOrigin: aBlock`, a once-only test hook). Every
    change of the table is a `value:ifCurrent:` loop whose attempt computes the new table and the answer from the
    snapshot it read and does nothing else.
  - `PBTransaction`: at start (`_on:`), `listed := PBRegistryRoots listedModulesOrNilIn: objects`, key `{label.
    dbRoot version}` with label the space root's `clusterTerm` in cluster mode else 0, origin `{label. record
    epoch}` in cluster mode else nil; `binding := listed isNil ifTrue: [nil] ifFalse: [space registries started:
    …]` (an ivar written at construction). `registry`: an empty list → nil; the kept binding when its names are
    the listed ones → its registry; else `boundFor:`; a nil `listed` → the `PBCorruptionError` of Task 6, at this
    first resolution. `view: aRecord` → a `PBObjectView` on this registry.
  - `PBObjectSpace >> reloadRegistry: aName` (unknown database: `PBValidationError` "Database 'nope' does not
    exist"), `fallbackRegistry`, `view: aRecord` (a view on the fallback registry).
  - Texts (P2-12): mismatch, `PBValidationError` "Database 'db': registry built for modules ['base', 'm1'] but the
    database lists ['base', 'm1', 'm2']; there is no automatic rebuild: call PBObjectSpace >> reloadRegistry: 'db'
    to rebuild it", lists in Python's list form; fallback, `PBUserError` "A record viewed through the space
    (PBObjectSpace >> view:, which names no database) needs a registry, and the databases of this space list
    different modules ('a', 'b'): view it through a transaction or a snapshot of the intended database
    (PBTransaction >> view:, PBSnapshot >> view:)". Both errors answer `listedModules` where Python sets
    `listed_modules`.

- [ ] **Step 1: Check** that a `PBFileStorage` opened before a segment and a `space.root` are written by another
  writer reads them at the next transaction start (`SpaceBuilder` writes a second segment and rewrites
  `space.root`). If not, stop and file the need in the ledger: every test below depends on it.
- [ ] **Step 2: Failing tests.** `registry_binding.st`, on `SpaceBuilder` spaces whose database roots list hand-built
  `ModuleList` payloads (as `registry_roots.st`), with the conformance fixture's module classes:
  (1) the first transaction binds without building: a directory lacking `conformance.sales` still starts it and
  reads plain roots; `registry` raises the missing-module text; (2) a foreign install (the root rewritten to list
  `conformance.sales` too): a new transaction starts and reads plain roots; `registry`, and a `view:` lookup
  reaching a name node, raise the mismatch text whole; a second transaction too; (3) `reloadRegistry: 'db'`
  answers a registry with key `#('base' 'conformance.base' 'conformance.sales')`; the next transaction's
  `registry` is identical (`==`) to it; `reloadRegistry: 'nope'` → the "does not exist" text; (4) a transaction
  keeps the binding it started with across a second reload (old `==` first build, new `==` second, keys equal);
  (5) an adopted list of an older version (after reload to L2, the root rewritten back to L1's version): no
  mismatch, its own binding, key L1; the space's fallback still answers L2's registry (the older version does
  not move the binding); (6) a snapshot of an L1 version after binding L2 answers L1's registry and changes nothing
  (`fallbackRegistry` unchanged); `history` entries likewise; a pager on a stale reader keeps the mismatch;
  (7) fallback: no bound database → nil, and a view lookup reaching a name → "needs a registry"; one bound list →
  its registry; two databases with different sets → the `PBUserError` text; two orders of one set → no error
  (Review Focus 7); a database listing no modules is ignored; a stale database bound to another list → the
  mismatch first; (8) cluster rule through `_committedOrigin:`: a binding whose origin orders above the committed
  origin is replaced by a transaction whose origin is the committed one, marked stale otherwise. Python's
  `test_reload_of_one_database_leaves_the_others`: reloading `a` leaves `b`'s binding identical.
  `registry_binding_concurrency.st`, with actors (no native threads): eight actors start transactions on an unbound
  database and ask `registry` at once → one registry, `==` in all; resolutions racing with five `reloadRegistry:`
  calls → each answer has one of the two keys, never an error; the final binding is the last reload's.
  `py_rc6_binding_fixture.py OUTDIR` (rc6): `stage1/` (database `db`, `conformance.base` installed, a parented
  record), `stage2/` (a copy of stage1 after another space installed `conformance.sales`), and `expected.json` with
  Python's mismatch text from two spaces over one storage. `rc6_binding_mismatch.sh`: protoBaseST opens a copy of
  stage1, starts a transaction, copies stage2's new segment and `space.root` over it, starts another, and checks
  the mismatch text equals Python's with `ObjectSpace.reload_registry('db')` replaced by `PBObjectSpace >>
  reloadRegistry: 'db'`; then `reloadRegistry:` and the parented record's lookup equals Python's. Run. Expected:
  FAIL (`registries` not understood).
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** the three tests, `tests/unit/object_view.st`, `tests/interop/rc6_missing_module.sh`,
  `tests/unit/registry_checklist.sh`. Expected: PASS (the rows of Task 8, Step 3 now `ported`).
- [ ] **Step 5:** Docs; decision rows: **P2-12** the two texts (Python's structure, the Smalltalk entry points
  named; `listedModules`); **P2-13** `reloadRegistry:` without `_reloaded` (no per-process registry cache, Task 4,
  so R243's invalidation has nothing to invalidate; a reload's fresh build is the binding's registry);
  **P2-14** no `_check_block` and no registry kept by an object for life (records name no transaction; every view
  names its reader, P2-1); the n/a rows cite it. Commit `Phase 2: the space binding, adopted lists, the mismatch,
  reloadRegistry: and the fallback`.

### Task 9b: The expression text form (parse, check, dependencies, invariant names)

**Files:**
- Create: `src/protobase/exprtext.st`, `tests/unit/expression_text.st`, `tests/conformance/rc6_expression_text.st`,
  `tests/interop/py_rc6_expression_text_vectors.py`, `tests/conformance/fetch_expression_text_vectors.sh`,
  `tests/conformance/vectors-expression-text/` (by running the script), `tests/unit/declarations_checklist.tsv`,
  `tests/unit/declarations_checklist.sh`
- Modify: `src/protobase.st`, `tests/run_tests.sh` (`TOOLING`: the fetch script)
- Docs: `docs/reference.md` ("Expression text"), `docs/not-done.md` (evaluation: phase 3), `CHANGELOG.md`

**Interfaces:**
- Produces: `PBExpressionText class >> parse: aString` (→ the tree: an Array whose first element is the operator
  String; constants are Strings, Integers, Decimals; `expressions.py:912-1162`; a non-String →
  `PBValidationError` "An expression text is a str, not <class>"; every refusal Python's text with its 1-based
  column; a tree that fails the check → "Expression text: <check text>"); `PBExpressionText class >> check:
  aTree` (`check_ast`, `:363-480`, outside queries; depth limit 128); `PBExpressionText class >> dependencies:
  aTree` (`:883-910`, a Set of Strings); `PBInvariant class >> nameOf: aTree` ("invariant_" and the first 8 hex
  digits of the SHA-256 of the canonical msgpack of the tree, `descriptors.py:751-757`, through `PBCodec`).
- Produces: `vectors-expression-text/cases.json`: `{"id", "source", "text", "tree" | "error": {"class", "text"},
  "dependencies", "invariant_name"}`, values in `PBNotation`'s JSON form; `cases.sha256`.

- [ ] **Step 1: The recorder.** `py_rc6_expression_text_vectors.py OUTDIR` (rc6 venv): every expression text in the
  corpus modules and fixtures (`examples/tutorial/erp_*.py`, `docs/kit/semantic/acme_*.py`,
  `tests/conformance/catalog_fixture.py`, found with Python's `ast` over the sources at the tag: the first argument
  of `Computed` and `Invariant`, `where=` of `Aggregate`, `requires=` of `intent`), the texts of
  `tests/unit/test_semantic_expressions.py`'s parse tests (`test_parse_the_briefs_texts`,
  `test_parse_refuses_in_and_calls`, `test_parse_takes_ascii_digits_only`, `test_parse_depth_limit`) and its
  `check_ast` refusals that need no evaluation. `fetch_expression_text_vectors.sh` writes them and prints
  `expression text vectors: N cases`; pin N and the digest in its comment.
- [ ] **Step 2: The checklist.** `declarations_checklist.sh` (on `tests/lib/checklist_rows.sh`, tag `v2.0.0rc6`,
  files `test_semantic_expressions.py`, `test_semantic_descriptors.py`, `test_semantic_classes.py`,
  `test_semantic_compose.py`, this plan, tasks 1-16 with letters, named tasks `phase-3 phase-5`, `PHASE2_FINAL` as
  the registry checklist). Rows: parse, check and dependencies → `deferred 9b`; descriptor items, semantic-class
  and `Extension` declarations, their refusals, `module_contributions`, static descriptor defaults → `deferred
  9d`; evaluation, `to_planner`, composition, describe, implicit parents, intents run in a session → `deferred
  phase-3` or `phase-5`; Python callables, `functools`, `str` subclasses, `inspect` signatures → `n/a Python-only
  API` with the Smalltalk reason.
- [ ] **Step 3: Failing tests.** `expression_text.st`: precedence and associativity (`a + b * c - 1.50`), unary
  minus on numbers only, the escapes, `and`/`or` flattening, the refusals of `in`, `is`, calls, `//`, `None`,
  non-ASCII digits with their columns, depth 128. `rc6_expression_text.st`: every case of the vectors (tree,
  error text, dependencies, invariant name). Run. Expected: FAIL (`PBExpressionText` not found).
- [ ] **Step 4: Implement** (an iterative parser: no recursion deeper than the operator stack; `_Parser`'s grammar
  and messages).
- [ ] **Step 5: Run** both, `tests/unit/declarations_checklist.sh`. Expected: PASS. Docs; commit `Phase 2: the
  expression text form, parsed as proto_db parses it`.

### Task 9c: Stored catalog Module items, read as proto_db reads them

**Files:**
- Create: `src/protobase/catalogitems.st`, `tests/unit/catalog_module_items.st`,
  `tests/conformance/rc6_catalog_modules.st`, `tests/interop/py_rc6_module_items.py`,
  `tests/interop/_st_rc6_module_items.st`, `tests/interop/rc6_corpus_module_items.sh`
- Modify: `src/protobase.st`
- Docs: `docs/reference.md`, `docs/not-done.md` (`check_model` and the loading rule: phase 3), `docs/decisions.md`
  (P2-16), `CHANGELOG.md`

**Interfaces:**
- Produces: `PBCatalogItems class >> moduleItemsIn: aSnapshotOrTransaction` (nil when the version has no
  `__semanticCatalog`; a value of another type → `PBCorruptionError` with `catalog/atoms.py:755-768`'s text;
  otherwise a Dictionary module name → item); an item is a Dictionary of the record's fields by catalog name,
  nested records as items, `@tup` fields as Arrays, defaults omitted (`model.py:151-170`, `:628-641`), every field
  kind checked as `_read_value` (`:644-684`), a malformed one `PBCorruptionError` "Malformed semantic catalog record
  at <path>: <detail>" (`:615-616`); `PBCatalogItems class >> withoutInstallMarkers: anItem` (`store.py:569-570`).
- `py_rc6_module_items.py SPACE OUT` / `_st_rc6_module_items.st SPACE OUT`: per database with a catalog, `{"stored":
  {name: item}}` (Python: `from_atoms(...)["modules"]`), values in `PBNotation`'s JSON form. Task 9d adds `"code"`
  and `"matches"`.

- [ ] **Step 1: Failing tests.** `catalog_module_items.st`: hand-built catalogs (`SpaceBuilder` payloads of aliases
  24-33): defaults omitted (`sensitivity: internal`, `on_delete: restrict`, an empty `synonyms`, an `entity` map at
  its defaults), an Expression record read as `{'ast' -> tree}`, each malformed kind with its text, the markers
  removed by `withoutInstallMarkers:`. `rc6_catalog_modules.st`: the catalog vector space's items equal
  `catalog_model.json`'s `modules` (checked while planning with rc6's `from_atoms`). `rc6_corpus_module_items.sh`:
  every corpus database with a catalog, stored items equal Python's exactly; prints `NOTE: N databases, M module
  items`. Run. Expected: FAIL.
- [ ] **Step 2: Implement.** **Step 3: Run** the three. Expected: PASS.
- [ ] **Step 4:** Decision **P2-16**: stored items are read with `_read`'s checks and without `check_model`; they
  serve comparison in this phase, and phase 3, whose session trusts a catalog, adds `check_model` and the loading
  rule. Commit `Phase 2: stored catalog Module items read as proto_db reads them`.

### Task 9d: Declarations in modules (S1-D) and the catalog item of a code module

S1-D was approved by the maintainer on 2026-12-19 (P2-11); this task needs Tasks 9b and 9c.

**Files:**
- Create: `src/protobase/declarations.st`, `tests/unit/declarations.st`, `tests/unit/descriptor_resolution.st`,
  `tests/conformance/_rc6_catalog_fixture.st`
- Modify: `src/protobase/modreg.st` (`PBExtensionDeclaration` gains `semantic`; `PBDefinition descriptor:`/`intent:`),
  `src/protobase/extensions.st` (the compiler reads `typeName`, `supertypes`, `entity`, `descriptors`),
  `src/protobase/catalogitems.st` (`moduleItem:in:`), `src/protobase/resolution.st` (descriptor values),
  `tests/conformance/rc6_catalog_modules.st`, `tests/interop/py_rc6_module_items.py`, `_st_rc6_module_items.st`,
  `tests/interop/compare_resolution.py` (rule `DESCRIPTOR` → `COMPUTED`), `tests/interop/rc6_corpus_modules.tsv`
  (`conformance.catalog_base`, `conformance.catalog_sales` → `smalltalk tests/conformance/_rc6_catalog_fixture.st`),
  `tests/unit/_ivar_allowlist.txt`
- Docs: `docs/reference.md` ("Declarations"), `docs/deviations.md` (no callable `Computed`; names of S1-D),
  `docs/not-done.md`, `docs/decisions.md` (P2-15), `CHANGELOG.md`

**Interfaces:**
- Produces: the classes of S1-D, each validated at construction as Python validates (`descriptors.py:176-219`,
  `:342-834`, `classes.py:104-143`), `PBValidationError` with Python's texts ("<where>: <detail>", "unknown semantic
  keywords [...]; they are [...]"); `element` of each descriptor (the catalog item, defaults omitted);
  `PBInvariant >> element: aScope`; `PBIntent >> element`. The compiler: a type declaration → an extension of its
  `typeName` with `semantic` = `{kind: entity|relationship, supertypes?, the entity fields}`, parents = supertypes;
  a plain extension → `semantic` = its entity fields, `kind: relationship` when a `PBRoleDescriptor` is declared;
  the refusals of `classes.py:249-293` (a role outside a relationship, `identified` on an entity, `validity` on an
  unidentified relationship, `parents` with `typeName`, a reserved selector as a definition); `validity` adds its
  two fields unless declared (`classes.py:145-166`); intents named like a session primitive refused
  (`classes.py:168-192`, `RESERVED_INTENT_NAMES`).
- Produces: `PBCatalogItems class >> moduleItem: aName in: aRegistry` (`compose.py:395-414` with `:172-182`,
  `:207-240`, `:338-392`; a module not in the registry → `PBValidationError` "Semantic composition: the registry
  [...] does not contain the module '<name>'").
- Produces: descriptor resolution (Task 5's protocol): `PBFieldDescriptor >> valueFor:` (its default, or
  `undeclared`), the ends (nil), `PBComputedDescriptor`/`PBAggregateDescriptor` (a hit of kind `#descriptor` whose
  `value` is `PBNotSupportedError` "The computed attribute '<name>' of '<registry name>': evaluating an expression is
  not implemented in this version (not-done.md)"); an intent hit through a view → the `PBUserError` of S1-D.

- [ ] **Step 1: Failing tests.** `declarations.st`: each descriptor's `element` against the items of
  `test_semantic_descriptors.py` (value kinds, defaults omitted, label maps, cardinality spellings to two ends,
  unnamed invariant name, intent parameters); every refusal; Review Focus 8. `_rc6_catalog_fixture.st`: Smalltalk
  versions of `catalog_fixture.py`'s two modules; `rc6_catalog_modules.st` gains: `moduleItem:in:` of each of
  the three modules equals `catalog_model.json`'s `modules`. `descriptor_resolution.st`: a Field with a default at
  `{k. j}`, one without passed over to an older module's default, an end answering nil, a computed hit's value
  refused, an intent refused through a view and through `inherited`. The module-items harness gains `"code"`
  (`module_contributions` over the database's registry, or the `MISSING_MODULE` refusal) and `"matches"` (stored
  less markers equals code); `compare_resolution.py`'s `COMPUTED` rule compares position, kind, module and registry
  name of every descriptor hit, the values of Fields and ends, and counts computed values. Run. Expected: FAIL.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run** the four tests, `tests/interop/rc6_corpus_module_items.sh`, `tests/interop/rc6_corpus_resolution.sh`,
  `tests/unit/declarations_checklist.sh`. Expected: PASS; code items compared for `base`, the registry and catalog
  fixtures, refused by `MISSING_MODULE` for the rest until Tasks 11-12.
- [ ] **Step 4:** Decision **P2-15** (computed values refused until phase 3's evaluator; the hit's position is
  exact). Commit `Phase 2: declarations in modules (S1-D), catalog items of code modules equal proto_db's`.

### Task 10: The module `base` in Smalltalk; the request to protoST

**Files:**
- Create: `src/protobase/modules/base.st`, `tests/unit/base_module.st`, `docs/proposals/2026-12-19-protost-open-file-identity.md`
  (a copy of part (c) of `.superpowers/sdd/2026-12-19-phase2-registry-read/plan-amendment-draft.md`)
- Modify: `src/protobase.st`, `docs/not-done.md` (`read_data_file` reads nothing until protoST's primitive),
  `docs/deviations.md`, `.superpowers/sdd/2026-12-18-rc6-parity/progress.md` (the request, for the maintainer to
  file in protoST, spec 4)

**Interfaces:**
- Produces: `PBBaseModule`, `PBBaseModuleBase`; `PBDataFile class >> read: aPath for: aView keywords: aDictionary`:
  the asking module (the view's running extension's module unless that extension's definition is itself
  `read_data_file`, then its caller's, R208; outside a method frame `PBUserError` with `base.py:97-101`'s text
  adapted: "read_data_file called outside a registry method: pass module: to name the registry module whose data
  file it reads"); `module` not in the registry → `PBValidationError` (`base.py:105-107`); no `dataDirectory` →
  `PBNotSupportedError` ("read_data_file(): module '<m>' has no directory (its module class declares no
  dataDirectory)"); the path checks with `base.py:123-150`'s texts (type, NUL, absolute in POSIX and Windows
  forms, `realPath` containment); then `PBNotSupportedError` "read_data_file(): reading '<path>' of module '<m>'
  needs the real path, type and identity of an open file, which protoST does not provide yet (BinaryFile >>
  realPath, stat, isSameFileAs:; docs/proposals/2026-12-19-protost-open-file-identity.md)".

- [ ] **Step 1: Failing test.** `base_module.st`: `PBModuleDirectory image declarationNamed: 'base'` has no
  dependencies and one definition; every name reaches `base` last; a module overrides `read_data_file` and reaches
  `base`'s through `inherited`; R208 observed through a path refusal that names the asking module (a later module's
  override passing `module: nil` on keeps the asker); the path refusals (empty, NUL, `/x`, `\x`, `C:x`, `C:\x`, a
  UNC path, `..` out, a symbolic link out) with Python's texts in `mktemp -d` trees; a file inside, a FIFO and a
  directory each end in the not-supported text (the type check runs on the open descriptor, as in Python). Run.
  Expected: FAIL.
- [ ] **Step 2: Implement;** copy part (c) of `.superpowers/sdd/2026-12-19-phase2-registry-read/plan-amendment-draft.md` to `docs/proposals/2026-12-19-protost-open-file-identity.md`, and add its ledger line.
- [ ] **Step 3: Run** it and `tests/unit/registry_checklist.sh`. Expected: PASS (rows `deferred protost-fd` allowed).
- [ ] **Step 4:** Commit `Phase 2: the module base; read_data_file waits for protoST's open-file identity`.

### Task 11: Smalltalk versions of the tutorial's erp_* modules; their module records

**Files:**
- Create: `src/protobase/modules/erp_model.st`, `erp_sales.st`, `erp_unknown.st`, `erp_labels.st`, `erp_crm.st`, `erp_forecast.st`, `erp_rules.st`, `erp_regions.st`, `erp_regions_required.st`, `erp_positive.st`, `erp_positive_warned.st`, `erp_pricing.st`; `tests/interop/py_rc6_module_records.py`, `tests/interop/_st_rc6_module_records.st`, `tests/interop/rc6_module_records.sh`
- Modify: `tests/interop/rc6_corpus_modules.tsv`

**Interfaces:**
- Produces: `py_rc6_module_records.py NAMES…` writes, per module `M`, `{"install_plan": {"additions": [[name, depends]…], "introduced": […]}, "module_list": [[name, depends]…] (merged_module_list over an empty database), "catalog": [{"name", "parents"}…] in key order, "registry": {"key", "extensions": [{"registry_name", "module", "position", "definitions": {name: "data"|"method"|"intent"|"descriptor"}}], "parents_of": {…}}, "catalog_module": <module_contributions item>}`; the Smalltalk side writes the same from `PBModuleDirectory image` and `PBCatalogItems moduleItem:in:`; `rc6_module_records.sh` compares as decoded JSON **whole** (the `descriptor_names` exclusion is gone).

- [ ] **Step 1: Failing test.** `rc6_module_records.sh` over the twelve modules. Run. Expected: FAIL (no Smalltalk modules).
- [ ] **Step 2: Implement** the twelve files, each extension's declaration in S1-D (descriptors, intents, invariants, entity fields) and its data defaults and methods, read from the Python module at the tag (cite file:line in each class comment); intents are `PBIntent`s, not refusing blocks; `erp_labels`/`erp_crm` as the samples.
- [ ] **Step 3: Run** it, `tests/interop/rc6_missing_module.sh`, `tests/interop/rc6_corpus_resolution.sh`, `tests/interop/rc6_corpus_module_items.sh` (code items now compared for the `erp_*` modules) and `tests/conformance/rc6_expression_text.st`. Expected: PASS; the corpus's `MISSING_MODULE` refusals now only for `acme_*`, `library_model`, `erp_priced`.
- [ ] **Step 4:** Commit `Phase 2: Smalltalk versions of the tutorial's erp modules, module records equal to proto_db's`.

### Task 12: Smalltalk versions of acme_sales and acme_delivery

**Files:**
- Create: `src/protobase/modules/acme_sales.st`, `acme_delivery.st`
- Modify: `tests/interop/rc6_module_records.sh` (the two names), `tests/interop/rc6_corpus_modules.tsv`

- [ ] **Step 1: Failing test:** `rc6_module_records.sh` with `acme_sales acme_delivery` added. Expected: FAIL.
- [ ] **Step 2: Implement** (cite `docs/kit/semantic/acme_sales.py` and `acme_delivery.py` lines).
- [ ] **Step 3: Run** it, `tests/interop/rc6_corpus_resolution.sh` and `tests/interop/rc6_corpus_module_items.sh`. Expected: PASS; refusals left only for `library_model` and `erp_priced`; code items compared for every corpus module but `library_model` and `erp_priced`, whose stored items are still read and compared.
- [ ] **Step 4:** Commit `Phase 2: Smalltalk versions of the kit's acme modules`.

### Task 13: Acceptance over the whole corpus

**Files:**
- Modify: `tests/interop/rc6_corpus_modules.tsv` (final), `docs/not-done.md` (`library_model`, `erp_priced`: script-local modules with no Smalltalk version; databases listing them are refused, R-P4)

- [ ] **Step 1:** `tests/run_tests.sh tests/interop/rc6_corpus_resolution.sh tests/interop/rc6_missing_module.sh tests/interop/rc6_module_records.sh tests/interop/rc6_corpus_module_items.sh tests/interop/rc6_binding_mismatch.sh tests/conformance/rc6_resolution.st tests/conformance/rc6_registry_read.st tests/conformance/rc6_catalog_modules.st tests/conformance/rc6_expression_text.st`. Expected: PASS; record the `NOTE:` counts, including computed values not compared, in the commit body. A difference is fixed in the task's code that owns it, with a case added to that task's test; never an allowance.
- [ ] **Step 2:** Commit `Phase 2: every parented object of the rc6 corpus resolves as in proto_db`.

### Task 14: Documentation to the approved spelling

**Files:**
- Modify: `docs/tutorial/model/08-modules-and-extension.md` and its programs (guards removed from `_1_simple`, `_3_edge`; banner removed; a short section "When another program installs a module" on the mismatch and `reloadRegistry:`; "what this does not do" reworded: "descriptors are declared and their catalog records compared from phase 2; computing values and reading entities wait for phase 3; installing waits for phase 5"), `docs/tutorial/model/02-things-and-kinds.md` and `examples/model/02_things_and_kinds_3_edge.st` (the M2 carry: the image now holds `ErpModelOpportunity`, module code, and still no class `Opportunity`; the chapter says why that is the lesson), every `examples/model/*.st` `Import from: 'erp_*'` line → `'protobase/modules/erp_*'` (and the read API sketch's section 4 note), `docs/tutorial/model/glossary.md` (adds `binding`, `adopted list`, `descriptor`), `docs/tutorial/model/README.md`, `docs/reference.md`, `docs/deviations.md` (the reader-explicit resolution; the fallback reached through `PBObjectSpace >> view:`), `docs/not-done.md`, `CHANGELOG.md`, `README.md` (compatibility line)

- [ ] **Step 1:** Edit; run `tests/run_tests.sh examples/model tests/docs`. Expected: PASS; M8 `_1`/`_3` run, `_2` and M0-M2 still SKIP (phase 3).
- [ ] **Step 2:** Commit `docs: the model track and the reference on the approved module spelling`.

### Task 15: Learner review of chapter M8

**Files:**
- Create: `docs/tutorial/model/reviews/2026-12-phase2.md`
- Modify: whatever the findings touch; `docs/decisions.md` (row for the review)

- [ ] **Step 1:** Dispatch two fresh reviewer subagents in parallel with phase 0's protocol (`docs/superpowers/plans/2026-12-18-phase0-docs-foundation.md`, Task 10, Step 1), reading `docs/concepts/README.md`, the track README, M2 and M8 and the glossary; question 4 becomes: "from M8 alone, explain in your own words what a module adds to a kind of thing, why the order of modules does not depend on the order they were installed in, and what `inherited` reaches".
- [ ] **Step 2:** Record both reports verbatim; fix or answer every finding in the text (file:line or the answering sentence per finding).
- [ ] **Step 3:** Run `tests/docs/model_glossary_order.sh tests/docs/tutorial_chapters_sync.sh tests/docs/markdown_anchors.sh`. Expected: PASS. Commit `docs: learner review of chapter M8, findings fixed`.

### Task 16: Phase 2 verification

**Files:**
- Modify: `CHANGELOG.md` (the phase-2 subsection read through), `.superpowers/sdd/2026-12-18-rc6-parity/progress.md`

- [ ] **Step 1:** `STRICT=1 tests/conformance/rc6_sections.sh` , `PHASE2_FINAL=1 tests/unit/registry_checklist.sh` and `PHASE2_FINAL=1 tests/unit/declarations_checklist.sh`. Expected: PASS; no row deferred to a task of this plan; rows deferred to `phase-3`, `phase-5` or `protost-fd` stay.
- [ ] **Step 2:** The full default suite with both venvs: `tests/run_tests.sh`. Expected: 0 failed; record totals and skips in the commit body. No `--audit`: no file under `src/protobase/cluster/` changes (if one did, run `tests/run_tests.sh --audit` serially, after the machine's running audit ends).
- [ ] **Step 3:** `tests/run_tests.sh tests/docs`. Expected: PASS.
- [ ] **Step 3b (Task 9a review, Minor 3):** measure the start cost the space binding adds (one
  `__currentModules` read and the binding table's fast path per `PBTransaction _on:`): `perf stat -r 3` on a
  loop of transaction starts over a space without a module list and one with a list, at `d33b298^` and at
  this commit, serially on an idle machine; record the figures in `docs/not-done.md` ("Speed") and
  `docs/deviations.md` ("Performance").
- [ ] **Step 4:** Commit `Phase 2 of the rc6 parity programme verified`.

---

## Out of scope (and where it goes)

- **Narrowing `_confirm`'s `PBNotSupportedError` swallow** (`src/protobase/space.st:296`, carried from phase 1):
  phase 4.
- **Installing modules, add-if-absent merges, `set_catalog_object`, `modules_allowed`, the adoption of lists
  published by installs of the space (`committing`, `committed`, `rebind`), an installing transaction's
  registry, the commit lock step's prebuild:** phase 5.
- **Evaluation** (computed and aggregate values, the `expressions` vectors of `manifest.json`), **`check_model`,
  the composition, the canonical form, the loading rule** (R263's refusal, D87, the coverage checks),
  **implicit parents of semantic classes and D110 record classes, `describe`, entity reads:** phase 3.
- **`read_data_file`'s read:** when protoST ships the open-file identity (P2-4); a protoBaseST task then raises the
  floor and ports the deferred `protost-fd` rows.
- **A linearization cache** (`resolution.py:138-169`): not-done, performance.
- **Reader blocks and `_check_block`:** no counterpart (P2-14).

## Self-review (done when the plan was written)

- Spec phase 2, item by item: parents and C3 (Task 3, 5); resolution equal to `resolution.py` (Tasks 3, 5, 13); module list and catalog roots (Task 6); load order R253-R257 (Task 4); `base` (Tasks 4, 10); the spelling designed here and reviewed before code (spelling section, Task 8 gate, Tasks 9-14 after it). Acceptance: resolution vectors and `registry/` (Task 1 records, Tasks 3, 5, 6 pass them, Task 9 re-runs: `tests/conformance/rc6_resolution.st`, `rc6_registry_read.st`); every corpus object (Task 7 harness, Task 13: `tests/interop/rc6_corpus_resolution.sh`); module records of `base`, `erp_*`, `acme_*` (Tasks 10-12: `tests/interop/rc6_module_records.sh`, `tests/unit/base_module.st`); the missing-module refusal (Task 6: `tests/unit/registry_missing_module.st`, `tests/interop/rc6_missing_module.sh`; Task 13 re-runs). Documentation first (Task 2 before code), learner review (Task 15), sections 8 (checklist, Task 1) and 11 (the spelling). Gate answers: Module items of code and of stored catalogs (Tasks 9b-9d, 11-13: `rc6_catalog_modules.st`, `rc6_corpus_module_items.sh`); the space binding (Task 9a: `registry_binding.st`, `registry_binding_concurrency.st`, `rc6_binding_mismatch.sh`); `read_data_file` (Task 10, the proposal).
- Names across tasks: `PBResolution`/`PBResolved` (3, 5, 9), `PBRegistry`/`PBModuleDirectory`/`PBModuleDeclaration` (4, 6, 9), `registryFrom:` (6) then `registry` (9), `PBObjectView`/`inherited` (9, 10, 14), `PBDataFile` (10). `PBSpaceRegistries`/`PBBinding` (9a), `PBExpressionText` (9b, 9d), `PBCatalogItems` (9c, 9d, 11), S1-D classes (9d, 11, 12).
- Proportion: code blocks are the samples the gate needs; tasks give signatures, texts and assertions.

## Gate answers (2026-12-19)

The maintainer's words: "1:ok, 2:ok, 3:pedir implementación a protoST, 4: no Module desde ahora, 5: no, ahora".

1. **The spelling:** S1 as proposed (P2-1).
2. **When the refusal happens:** at the first resolution that needs the registry, as Python (P2-2).
3. **`read_data_file`'s race-free check:** ask protoST for the primitive; refuse after the path checks until it
   exists (P2-4; Task 10; `docs/proposals/2026-12-19-protost-open-file-identity.md`).
4. **"Module records"** include the semantic catalog's `Module` records (alias 25): Tasks 9b-9d, 11, 12; the
   declaration spelling S1-D was approved by the maintainer on 2026-12-19, verbatim "aprobado, continuar" (P2-9, P2-11).
5. **The space binding and the mismatch error** are done now, on the read side: Task 9a (P2-10).
