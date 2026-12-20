# Changelog

## Unreleased

### The runtime registry, read side (rc6 parity, phase 2)

- `tests/unit/registry_checklist.tsv` and `.sh`: every one of the 254 test functions of `proto_db`'s eleven
  runtime-registry test files at `v2.0.0rc6` has a row. At Task 1: 12 ported (phase 1's envelope and legacy-field tests),
  108 deferred to a task of the phase-2 plan, 71 to phase 5 (installs, merges, commits, binding, mismatch,
  concurrency), 63 n/a (Python-only API: code objects, generators, coroutines, `contextvars`, `importlib`,
  `functools.wraps`, Python's internal caches). `PHASE2_FINAL=1` makes a row still deferred to a task of the
  plan an error; rows of a later phase stay. The checklist library accepts such exempt named tasks
  (`CHECKLIST_FINAL_EXEMPT`).
- Resolution vectors recorded from rc6 (`proto_db` ships none): `tests/conformance/fetch_resolution_vectors.sh`
  and `tests/interop/py_rc6_resolution_vectors.py` write `tests/conformance/vectors-resolution/` (65 cases:
  linearizations, lookups and super positions; see `docs/deviations.md`, "Conformance vectors").
- `tests/conformance/rc6_sections.tsv` has phase-2 rows for `parents_database` and `registry_database`
  (`parents_database` names `rc6_resolution.st` since Task 3, `registry_database` is `planned:` until
  Task 6); `rc6_sections.sh` accepts phase 2 with phase 1's rules.
- Records with parents in memory: `PBObject class >> withAll:parents:` and `PBObject >> withParents:` build
  unsaved records whose parents are registry names and parented atoms, checked with `proto_db`'s texts
  (`core/dbobject.py` `_checked_parents`). `with:value:` and `withAll:` now keep a record's parents (they
  were `PBNotSupportedError`); saving a record with parents is refused instead (`PBNotSupportedError`,
  format 5, phase 5), where the save used to drop them silently for a record built in memory. A subclass
  may define its own `parents` method: protoBaseST reads the persisted parents through
  `PBAtom >> _persistedParents` (the resolution, the save, the atom cache, `PBNotation`), and a stored field
  `parents` on a record of such a class is `PBCorruptionError`.
- `PBResolution` and `PBResolved` (`src/protobase/resolution.st`): the C3 linearization over object parents
  (an iterative walk, R159: one node per oid, the first met) and the lookup along it, with `proto_db`'s
  texts for an inconsistent hierarchy, a stored cycle and a registry name reached without a registry.
  `resolve:in:registry:` validates no name, as `resolution.resolve`; `resolveItem:in:registry:` is the
  item form `o[name]` with its refusals (decisions P2-5 to P2-7).
- `tests/unit/resolution_objects.st`; `tests/conformance/rc6_resolution.st` runs the 19 resolution vectors
  without modules (Task 3; Task 5 runs them all); 29 rows of `registry_checklist.tsv` ported, one n/a.
- Module declarations and the registry built from them (`src/protobase/modreg.st`): `PBDefinition`
  (`data:` takes the canonical form and refuses an atom at any depth; `method:` takes a block of the receiver
  and a `PBCall`), `PBExtensionDeclaration`, `PBModuleDeclaration`, `PBModuleDirectory`, `PBRegistry` and
  `PBChainLink`. `PBRegistry build:from:` checks the module list, then orders the modules: `base` first, then
  the smallest name by code point whose dependencies are placed (R253-R255). Two orders of one set build equal
  registries (R257); no registry is cached. It builds the chains newest first and the parents of a registry
  name (their union in load order, then `base`), and refuses dependency and parent-name cycles.
  `PBRegistry installPlanFor:over:from:` answers the additions and the registry names introduced. Every
  refusal keeps `proto_db`'s text. A module with no Smalltalk version is `PBNotSupportedError` naming it
  (decision P2-3). The Smalltalk spelling of modules comes with Task 9, after the gate.
- `tests/unit/registry_build.st` and `registry_load_order.st` (every permutation of a four-module set gives an
  equal registry). 27 more rows of `registry_checklist.tsv` are ported.
- Resolution through registry names (`PBResolution`, phase 2 Task 5): under a `PBRegistry`, a registry name's
  parents are the registry's (`base` last) and its chain contributes definitions at positions `{k. j}`, newest
  extension first; a data default resolves as itself (kind `#data`), a method as its block (kind `#method`).
  A name no module extends is an empty node: the lookup goes on past it and `base` still comes last.
  `resolve:in:registry:after:` is the super-send core: it finds the running extension in the current
  registry by module, qualname and definitions (as Python does by its code object) and walks from
  `{k. position + 1}` of its position there, refusing a missing registry, a foreign chain link and a linearization without its name
  (`PBUserError`), and a name that is not an attribute name (`PBValidationError`, `resolution.py:660-664`).
  `invoke:on:call:` runs a method's block with the receiver and a `PBCall`, answers data and misses to a call
  without arguments, and refuses a call with arguments to anything but a method. No linearization or position
  is cached (decision P2-17).
- `tests/unit/resolution_registry.st` (the `parents_database` order with the conformance modules, Review Focus
  3 and 4, empty nodes, super starts past the end of a chain); `tests/conformance/rc6_resolution.st` now runs
  all 65 resolution vectors, the 46 with modules under a registry built from them, with their super entries
  and the markers of method hits. 13 more rows of `registry_checklist.tsv` are ported; the five cache rows
  read `n/a deviation: P2-17`.
- The registry roots are read (phase 2 Task 6, `src/protobase/catalog.st`). `PBModuleList >> entries` checks
  the stored pairs and answers `name -> depends` Associations; `names` reads a list that does not start with
  `base` as if `base` came first (R235, Review Focus 1). `PBRegistryCatalog >> at:` answers a catalog object
  only when it is a plain `PBObject` with the name among its persisted parents, and `names` lists the
  registry names in key order. `PBRegistryRoots` reads the two roots of a version: `modulesIn:`,
  `catalogIn:`, `root:in:class:`, `listedModulesIn:` and `listedModulesOrNilIn:`. A root of another class
  is refused, and so is a malformed list or catalog: each is `PBCorruptionError` with `proto_db`'s text.
- A reader's registry: `PBSnapshot >> registryFrom: aModuleDirectory` builds the registry of the version's
  module list at the first call and keeps it with its directory (written once, by a compare-and-swap from
  nil). A version that lists no module answers nil. A listed module the directory lacks is
  `PBNotSupportedError` "Database '<db>' lists modules this process cannot load: Module '<m>' has no
  Smalltalk version in this image: …", as `proto_db` refuses a module it cannot import. Opening and dumping
  such a space need no registry (P2-2). No failure is remembered (deviation R202).
- `tests/unit/registry_roots.st`, `registry_missing_module.st`, `tests/conformance/rc6_registry_read.st` (the
  `registry_database` vector: installed names, catalog names, catalog parents, the registry's key; its
  phase-2 row in `rc6_sections.tsv` is no longer planned) and `tests/interop/rc6_missing_module.sh` (the
  corpus spaces of `semantic/01a_your_first_model` and `08_one_question_one_tree`: `proto_db` and protoBaseST
  refuse the same database, with the same text up to the module's name). `tests/conformance/_rc6_registry_fixture.st`
  declares `base` and the conformance modules as data. Three rows of `registry_checklist.tsv` are ported, three
  read `n/a deviation: P2-17` (no registry shared across spaces, no remembered failure), and the rows that need a
  transaction's registry move to Task 9a.
- The rc6 corpus resolved by both sides (phase 2 Task 7, `tests/interop/rc6_corpus_resolution.sh`): for every
  space of the rc6 corpus, `py_rc6_resolution.py` (`proto_db`, inside `with snapshot:`) and
  `_st_rc6_resolution.st` (`PBResolution` under `registryFrom:`) resolve every object with persisted parents
  reachable from the roots and mutables: its linearization, and its answer for its own and its parents'
  attributes, every definition name of the registry and `zz_missing`. `compare_resolution.py` requires
  equality but for two named rules: `DESCRIPTOR` (a descriptor hit is counted, phase 3 compares it) and
  `MISSING_MODULE` (both sides refuse a database listing a module that `rc6_corpus_modules.tsv` marks `none`,
  naming the same database and module). The two sides hold the same modules: the `proto_db` process cannot
  import a `none` module, and protoBaseST declares exactly the `smalltalk` ones (`base` and the conformance
  modules, as data). At this step the two vector spaces with parented records are compared in full, and the 32
  databases that list an `erp_*`, `acme_*`, `library_model` or `erp_priced` module are refused by both. The run
  takes about 3 minutes, within the runner's limit.
- The Smalltalk module spelling and the object view (phase 2 Task 9, `src/protobase/extensions.st`; spelling S1,
  decision P2-1). A registry module is a `PBModule` subclass (class side `moduleName`, `depends`, `extensions`,
  `dataDirectory`), each extension a `PBExtension` subclass (`extends`, `parents`) whose other unary class-side
  methods are its definitions: a block answer is a method, any other answer a data default. `PBModule class >>
  declaration` compiles a module class to its `PBModuleDeclaration`; the reserved selectors of S1-D are not
  definitions; a keyword or binary selector, a name starting with `_`, an API name, a default holding an atom
  and a block of the wrong arity are refused, naming module, registry name and selector.
  `PBModuleDirectory modules:` and `image` (every `PBModule` subclass loaded when a build looks a name up)
  compile a module class only when a build needs its name: a broken class, or two classes of one module name
  (both named), refuse only the databases that list the module, at the first lookup that needs the registry,
  with the missing module's prefix (P2-2). `PBObjectSpace storage:modules:` restricts a space's directory;
  `moduleDirectory` is made once, when the space is made, and compiles nothing then. `PBSnapshot >> registry` builds the registry from it, and `view: aRecord`
  answers a `PBObjectView`: unary sends resolve from the start of the linearization (open recursion), keyword
  sends call methods by the argument rule (receiver first; one keyword; a Dictionary of the other keywords),
  `at:` is `o[name]` (a `PBBoundMethod` for a method), `includes:` is `name in o`, `inherited` continues after
  the running extension (`PBUserError` outside a method). A miss answers nil (decision P2-18). The registry is
  asked for only when a lookup needs it (P2-2). `PBRegistry >> shadowedNames` lists the definitions the view
  hides behind its own selectors (decision P2-19, replacing `proto_db`'s members-first refusal). The refusals
  of the super-send core now read "inherited from …".
- `tests/unit/module_spelling.st` (the samples of the spelling and the conformance fixture compile to the
  hand-built declarations; every refusal; `storage:modules:`) and `tests/unit/object_view.st` (open recursion,
  own attributes first, `inherited`, the argument rule, bound methods, `shadowedNames`, P2-2's timing).
  `tests/conformance/_rc6_registry_fixture.st` is rewritten as module classes (with a test version of `base`
  until Task 10); `_st_rc6_resolution.st` reads every answer through the object view over the snapshot's own
  registry, and `rc6_missing_module.sh` through the image's directory. Seven rows of `registry_checklist.tsv` are
  ported and two read `n/a deviation: P2-19`.
- The space binding, read side (phase 2 Task 9a, `src/protobase/binding.st`; decisions P2-10, P2-12 to
  P2-14). `PBObjectSpace >> registries` (a `PBSpaceRegistries`, per space) binds each database, at its first
  transaction, to the module list of its snapshot, building nothing (P2-2); the registry of a binding is built
  at the first lookup that needs it and published once. `PBTransaction >> registry` and `view:` resolve
  through the binding the transaction kept at its start; a list the space never adopted (another process
  installed a module) is the mismatch `PBValidationError` "Database 'db': registry built for modules [...]
  but the database lists [...]; there is no automatic rebuild: call PBObjectSpace >> reloadRegistry: 'db' to
  rebuild it", never an automatic rebuild. `PBObjectSpace >> reloadRegistry:` rebuilds and rebinds (no cache
  to invalidate, P2-13). Adopted lists of older versions get a binding of their own and never move the
  database's binding; as-of reads never bind. `PBObjectSpace >> view:` and `fallbackRegistry` use the one
  bound module set (two orders of one set are one; several sets are `PBUserError`). The cluster rule
  (`committedOrigin`, a binding above the coordinator's committed root replaced or marked stale) is ported.
  Every table change is a compare-and-set loop on an `Atom`. `PBDBError >> listedModules` answers the module
  list of the mismatch and of a failed build (a snapshot's too). Transactions answer `_registryKey`, so
  their views compare with `=` as a snapshot's do. Records name no transaction and there are no reader
  blocks: `_check_block` is not ported (P2-14).
- `tests/unit/registry_binding.st`, `registry_binding_concurrency.st` (actors: concurrent first builds share
  one registry; resolutions racing with reloads never fail) and `tests/interop/rc6_binding_mismatch.sh` (a
  space bound on `proto_db`'s stage-1 list sees another writer's install: the mismatch text equals rc6's, the
  remedy spelled for Smalltalk, and the reads before and after `reloadRegistry:` equal rc6's).
  `tests/unit/_spaces.st` writes several databases and versions (`databaseRoot:mutables:version:previous:oids:`,
  `spaceRoot:oids:`). The 22 rows of `registry_checklist.tsv` deferred to Task 9a are ported; the
  cache-invalidation row reads `n/a deviation: P2-13`, and the no-revalidation row stays phase 5.
- The expression text form, read side (phase 2 Task 9b, `src/protobase/exprtext.st`; brought forward from phase
  3 by decision P2-9). `PBExpressionText class >> parse:` parses a text as `proto_db` rc6 does (its
  operator-precedence parser, step for step, no recursion): the tree is an Array per node, the constants
  Strings, Integers and Decimals, `a and b and c` one node, a `-` before a decimal Python's unary minus (28
  digits, half even with recorded exact ties, a zero positive; the exponent clamps of the context are not
  verified against Python); every refusal has `proto_db`'s text and 1-based column. `check:`,
  `check:inQuery:` (`check_ast`, depth limit 128) and `dependencies:` port the static check and the names a
  tree reads; `PBInvariant class >> nameOf:` is the R279 name, byte for byte (`PBCodec`'s canonical msgpack).
  Code points are classified as Python's `str` classifies them, through `PBUnicodeClasses`
  (`src/protobase/unicodeclasses.st`, generated by `tools/gen_unicode_classes.py` from the rc6 venv's Python,
  Unicode 16.0.0, decision P2-20; `tests/unit/unicode_classes_generated.sh` regenerates it and compares the
  bytes). Nothing is evaluated (phase 3).
- Expression text vectors recorded from rc6: `tests/conformance/fetch_expression_text_vectors.sh` and
  `tests/interop/py_rc6_expression_text_vectors.py` write `tests/conformance/vectors-expression-text/` (251
  cases: the 18 expression texts of the corpus modules and fixtures, found with Python's `ast` at the tag; the
  texts and trees of rc6's parse and static-check tests; protoBaseST's own negation (exact ties included), Unicode and token
  cases), run by `tests/conformance/rc6_expression_text.st`; `tests/unit/expression_text.st`.
- `tests/unit/declarations_checklist.tsv` and `.sh`: every one of the 119 test functions of
  `test_semantic_expressions.py`, `test_semantic_descriptors.py`, `test_semantic_classes.py` and
  `test_semantic_compose.py` at `v2.0.0rc6` has a row: 11 ported (parse, check, dependencies), 29 deferred to
  Task 9d (descriptors, S1-D declarations, their refusals, `module_contributions`, static descriptor
  defaults), 62 to phase 3 (evaluation, `to_planner`, composition, `describe`, implicit parents), 3 to phase 5
  (intents run in a session), 14 n/a (Python-only API). The vectors' test sources are checked against it.
- Stored catalog Module items, read as `proto_db` reads them (phase 2 Task 9c, `src/protobase/catalogitems.st`;
  decisions P2-9 and P2-16). `PBCatalogItems class >> moduleItemsIn:` reads a version's `__semanticCatalog` (nil
  when it is absent, `PBCorruptionError` with rc6's text when it holds another type) and answers a Dictionary
  from module name to its item: the fields of each record by catalog name, nested records as items, an
  Expression as `{ast -> tree}`, `@tup` fields as Arrays, maps as Dictionaries, every field that is not
  required omitted at its default, each field kind checked as `catalog/model.py` `_read_value` checks it (a
  malformed record is `PBCorruptionError` "Malformed semantic catalog record at <path>: <detail>", path and
  detail `proto_db`'s). `withoutInstallMarkers:` drops the three install markers (`store.py:569-570`);
  `describe:` gives an item's `PBNotation` description. Every part `from_atoms` reads (`module_set`, `modules`,
  `entities`, `code_entities`, the enumerations, `ext`) is read in its order with its checks, so a malformed part
  is refused with rc6's text; only `check_model` and the loading rule are phase 3 (not-done.md). The field-kind
  tables take their names and order from `catalog.st`'s `fieldOrder`. Tests: `tests/unit/catalog_module_items.st`,
  `tests/interop/rc6_catalog_items.sh` (37 hand-built catalogs, rc6's answers recorded by
  `py_rc6_catalog_items.py` and compared),
  `tests/conformance/rc6_catalog_modules.st` (the catalog vector's items equal `catalog_model.json`'s
  `modules`), `tests/interop/rc6_corpus_module_items.sh` (every corpus database with a catalog: 34 databases,
  105 module items, equal to rc6's `from_atoms(...)["modules"]`).
- The module `base` (phase 2 Task 10, `src/protobase/modules/base.st`, imported by `src/protobase.st`):
  `PBBaseModule` declares `base` as `proto_db`'s `modules/base.py` does, with one extension of the registry
  name `base` and one definition, `read_data_file`. `PBDataFile` finds the asking module (R208: the module of
  the registry method that asked, past overrides that pass the request on; a call outside a registry method
  is `PBUserError`), checks that the module is in the registry and has a `dataDirectory`, and makes
  `proto_db`'s path checks with its texts (type, NUL, absolute in POSIX and Windows forms, a real path that
  leaves the directory, through `..` or a symbolic link). It then refuses with `PBNotSupportedError`: reading
  the file safely needs protoST to open it without blocking and tell the open file's type, real path and
  identity (decision P2-4). The request is `docs/proposals/2026-12-19-protost-open-file-identity.md`; no
  timing-dependent check is shipped. A view a method runs on now knows the view the message was sent to
  and the definition it runs (`PBObjectView >> _caller`, `_invoked`), the calling frames the asking module
  is found through, and answers its running extension only while its method is active (a once-only mark set
  in an `ensure:` when the method returns or unwinds): a receiver that escapes its method (a method that
  answers `this`, a bound method's `receiver`) is no longer a registry method, as in `proto_db`, and its
  `inherited` is `PBUserError`. A bound method runs each call on a fresh frame. A symbolic-link loop on a data
  path is kept unresolved, as CPython's non-strict `realpath` does, instead of escaping as `FileSystemError`;
  a view whose reader has no registry is `PBUserError` "read_data_file() called with no registry current".
  `tests/unit/base_module.st` builds `proto_db`'s fixture tree under `mktemp -d` (symbolic links, loops and a
  FIFO through `ln -s` and `mkfifo`) and removes it in an `ensure:`; nine rows of `registry_checklist.tsv`
  are ported, five stay `deferred protost-fd`. The test-only `base` of `_rc6_registry_fixture.st` and `object_view.st`, and the
  hand-built `base` declarations of `registry_build.st`, `registry_load_order.st` and
  `resolution_registry.st`, are replaced by `PBBaseModule`.
- Declarations in modules, spelling S1-D (phase 2 Task 9d, `src/protobase/declarations.st`; decisions P2-11, P2-15,
  P2-21): an extension class may answer `typeName` (a type declaration; a `PBRelationship` subclass declares a
  relationship type), `supertypes`, `entity` (the entity fields) and `descriptors`, an Array of
  `PBFieldDescriptor`, `PBComputedDescriptor`, `PBAggregateDescriptor`, `PBRelationDescriptor`, `PBRoleDescriptor`,
  `PBRelationToDescriptor` (with `PBEnum` and `PBValidity`), `PBIntent` and `PBInvariant`. Each is validated when
  built, with `proto_db`'s texts, and answers its catalog item (`element`, defaults omitted); `PBExtension class >>
  declarationFor:` compiles them into the chain (definitions of kind `#descriptor`, intents as methods) and the
  extension's semantic declarations, with the refusals of `classes.py:249-293`. `PBInvariant` is declared again
  with its instance variables and its class-side `nameOf:` defined again after it (the name itself is now
  `PBExpressionText invariantNameOf:`; `tests/unit/invariant_redeclaration.st`).
- Descriptor resolution (`src/protobase/resolution.st`): a Field answers its default, a Field without one is
  passed over to an older declaration's (R150), an end answers nil, and a Computed's or an Aggregate's hit is exact
  but its value is `PBNotSupportedError` until phase 3 (P2-15). `PBResolved >> descriptor`. An intent reached
  through a view, `inherited` or a bound method is `PBUserError` "The intent '<name>' of '<type name>' is invoked
  on a version obtained from a SemanticSession; this version was not". `PBDefinition class >> descriptor:`,
  `intent:`; `PBExtensionDeclaration` and `PBChainLink` carry `semantic` (a deep copy, in and out). The catalog
  resolution vectors (`tests/interop/py_rc6_catalog_resolution_vectors.py`,
  `tests/conformance/fetch_catalog_resolution_vectors.sh`, 7 cases pinned by SHA-256) record rc6's resolution of
  the catalog fixture's descriptors; `tests/conformance/rc6_catalog_resolution.st` compares protoBaseST's.
- Catalog items of code modules (`src/protobase/catalogitems.st`): `PBCatalogItems class >> moduleItem:in:` is
  `proto_db`'s `module_contributions`; `plain:`, `stored:matches:` (the stored item less its install markers equals
  the code item, store.py:568-571) and `moduleSetIn:`. The catalog fixture's two modules
  (`tests/conformance/_rc6_catalog_fixture.st`) give items equal to `catalog_model.json`'s
  (`tests/conformance/rc6_catalog_modules.st`, 21 checks).
- `tests/interop/rc6_corpus_module_items.sh` also compares the code items (`module_contributions` over the
  version's registry, or over the catalog's `module_set` when the version lists none) and whether each stored
  item matches its code; a code answer refused for a module without a Smalltalk version is matched by
  `compare_resolution.py`'s rule `MISSING_MODULE`. The rc6 catalog fixture is vendored as
  `tests/interop/rc6_catalog_fixture.py`, pinned by its SHA-256 and compared with the tag when the checkout is
  there. `compare_resolution.py`'s rule `DESCRIPTOR` becomes `COMPUTED` (every descriptor hit compared, a
  computed one without its value), checked on a synthetic pair by `rc6_corpus_resolution.sh`;
  `py_rc6_resolution.py` records a descriptor hit as `resolution._walk` resolves it. `rc6_corpus_modules.tsv`
  names `conformance.catalog_base` and `conformance.catalog_sales`.
- `tests/unit/declarations.st` (150 checks), `tests/unit/descriptor_resolution.st` (23):
  `declarations_checklist.tsv` now has 38 rows ported, 67 deferred (1 to Task 12, 63 to phase 3, 3 to phase 5) and
  14 n/a; no row is deferred to Task 9d.
- The tutorial's registry modules ship in Smalltalk (Task 11): `src/protobase/modules/erp_model.st`,
  `erp_sales.st`, `erp_unknown.st`, `erp_labels.st`, `erp_crm.st`, `erp_forecast.st`, `erp_rules.st`,
  `erp_regions.st`, `erp_regions_required.st`, `erp_positive.st`, `erp_positive_warned.st` and `erp_pricing.st`, the
  versions of `proto_db` v2.0.0rc6's `examples/tutorial/erp_*.py` in the spellings S1 and S1-D (each class comment
  cites the Python lines it ports). A program loads one with `Import from: 'protobase/modules/<name>'`.
  `tests/interop/rc6_module_records.sh` (`py_rc6_module_records.py`, `_st_rc6_module_records.st`) compares, for
  each of the twelve, what installing it over an empty database plans, lists and catalogs, the registry of the
  resulting list (key, extensions with each definition's kind, parents) and its catalog Module item, as decoded
  JSON, whole: all equal to `proto_db`'s. `rc6_corpus_modules.tsv` gives the ten `erp_*` modules the corpus lists
  their Smalltalk versions, so `rc6_corpus_resolution.sh` and `rc6_corpus_module_items.sh` now compare their
  databases in full (`proto_db`'s side imports them from `examples/tutorial`): 95 stored module items match their
  code, and `MISSING_MODULE` refusals remain only for `acme_*`, `library_model` and `erp_priced`.
  `rc6_missing_module.sh` names `erp_priced` as `proto_db` does; its `erp_model` tolerance is removed.
- Module methods answer as `proto_db`'s (decision P2-22): `PBCodec pyStr:` (Python's `str()`, formerly the private
  `_pyStr:`; `tests/unit/py_str.st`) renders the values `erp_labels`' and `erp_crm`'s `label` format, where the
  S1 samples used `printString` and `,` (on the catalog entry of `erp.Opportunity` the label raised a protoST
  `Error` where `proto_db` answers `'#None None (lead)'`). The method-answer vectors
  (`tests/interop/py_rc6_method_answer_vectors.py`, `tests/conformance/fetch_method_answer_vectors.sh`, 14 cases
  pinned by SHA-256) record rc6's answers of `label` and `move_to`; `tests/conformance/rc6_method_answers.st`
  compares protoBaseST's exactly. Other method answers (`erp_crm`'s `label`) are not verified until phase 3.
- `PBCodec pyStr:` answers Python's `str()` for every leaf kind the codec decodes (fix round 2): a date, time,
  naive or fixed-offset datetime and timedelta in their `str()` forms and a UUID as its bare hex form, where it
  answered their repr; a datetime in an IANA zone is refused (`PBNotSupportedError`, no time-zone database).
  60 `pyStr` cases in the method-answer vectors (74 cases now) record rc6's `str()` of each kind, containers
  included, and `tests/unit/py_str.st` adds hand-checked edge cases (`-0.0`, `1e-05`, `1E+2`, `0E+2`).
- The semantic kit's registry modules ship in Smalltalk (Task 12): `src/protobase/modules/acme_sales.st` and
  `acme_delivery.st`, the versions of `proto_db` v2.0.0rc6's `docs/kit/semantic/acme_sales.py` and
  `acme_delivery.py` in the spellings S1 and S1-D (each class comment cites the Python lines it ports).
  `rc6_module_records.sh` compares them too (14 modules, 151 extensions, 542 definitions, all equal to
  `proto_db`'s; its Python side imports them from `docs/kit/semantic`). `rc6_corpus_modules.tsv` gives them their
  Smalltalk versions, so the kit's databases are compared in full by `rc6_corpus_resolution.sh` (no refused
  database left in the kit group) and `rc6_corpus_module_items.sh` (101 code module items, 98 stored items match
  their code); `MISSING_MODULE` refusals remain only for `library_model` and `erp_priced`.
  `tests/unit/acme_modules.st` ports `test_semantic_compose.py::test_module_contributions_of_the_demo`, the
  declarations checklist's last row deferred to a task of this plan (now 39 ported, 66 deferred to phases 3 and 5,
  14 n/a). Neither module builds a text answer. `add_line`'s block is the S1-D sample's placeholder: `proto_db`
  reaches its effect through `intent_context()`, and phase 5 decides the effect API (on the view or on an intent
  context) and rewrites the block.
- An intent called through a view binds its arguments before it is refused (Task 12, fix round 1): a call that
  does not bind is `PBValidationError` `Intent '<name>': <bind error>` with `inspect.Signature.bind`'s texts, as
  rc6's `IntentInvoker` (`classes.py:425-451`), where protoBaseST gave the session refusal for every call
  (`PBIntent >> bind:`). The method-answer vectors now hold 88 cases (digest `677a2951…`): `confirm` and
  `add_line` well-formed (the session refusal) and with a missing argument, too many positional arguments, an
  unexpected keyword and a repeated argument, and `move_to` with a missing argument and an unexpected keyword;
  `rc6_method_answers.st` sends the keyword calls. The shapes no message can express are in `deviations.md`.
- Acceptance over the whole rc6 corpus for phase 2 (Task 13): every parented object of the corpus resolves as in
  `proto_db` (`rc6_corpus_resolution.sh`: 330 objects, 315 linearizations and 12,214 names compared, 71 computed
  names whose values are not compared, 15 names refused under `MISSING_MODULE` in 3 refused databases).
  `rc6_corpus_resolution.sh` now also ports `test_registry_load_order.py::
  test_two_databases_installing_in_opposite_orders_compose_the_same_registry`, the registry checklist's last row
  deferred to a task of this plan: the corpus's two databases listing one module set in two orders
  (`semantic/05_modules_and_composition` and `07_history`) build the same registry and their objects answer alike,
  on both sides, and a tampered copy fails the check. `rc6_corpus_modules.tsv` is final: `library_model` and
  `erp_priced`, declared inside chapter scripts, have no Smalltalk version, and databases listing them stay
  refused (R-P4; `docs/not-done.md`).
- The documentation on the approved module spelling (Task 14). Chapter M8 of the model track
  (`docs/tutorial/model/08-modules-and-extension.md`) drops its review banner and quotes the shipped
  `src/protobase/modules/erp_labels.st` and `erp_crm.st` line for line; a new section, "When another program
  installs a module", in the chapter's concept part, teaches the space binding, adopted lists, the mismatch
  and `reloadRegistry:`, with a "what to try"; `tests/docs/model_mismatch_text.sh` checks its quoted text
  against `PBSpaceRegistries mismatch:bound:listed:`. "What this does not do" says what phases 3 and 5 bring.
  Its examples 1 and 3 and its exercises lose their pending guard and run under
  `examples/model/run_with_modules_database.sh` (a test, exit 77 without the rc6 venv), which builds
  `build_modules.py`'s database, runs them, and stages the section's second writer to check its text and the
  `'USD'` read after the reload; `tests/run_tests.sh` excludes the three programs, as it excludes the ERP
  demo's step scripts, and each skips when `PROTOBASEST_MODEL_MODULES` is not set. Example 2 waits for
  phase 3. Every `Import from: 'erp_*'` of `examples/model/` is now `'protobase/modules/erp_*'`, resolved on
  `STPATH` (the read API sketch's section 4 follows). Chapter M2's edge example checks that the image holds
  `ErpModelOpportunity`, the module's code, and still no class `Opportunity` (9 checks; it runs from phase 3),
  and the chapter says why that is the lesson. The glossary adds `adopted list`, `binding` and `descriptor`.
  `tests/docs/tutorial_chapters_sync.sh` checks that a model chapter's `smalltalk` block that follows
  `<!-- module: src/protobase/modules/<name>.st -->` is a run of consecutive lines of that file, blank lines
  included (decision P2-22: quotes of the shipped modules are exact). `docs/reference.md`'s "The module and its files" lists the phase-2 files and
  `src/protobase/modules/`; `docs/deviations.md` says which registry each reader's view uses and that the
  fallback is reached only through `PBObjectSpace >> view:`; `docs/not-done.md` and the README state that the
  runtime registry is read, not installed.
- Learner review of chapter M8 (`docs/tutorial/model/reviews/2026-12-phase2.md`, decision P2-23): two fresh readers,
  a Smalltalker and a Python programmer, read the concept guide, M2, M8 and the glossary; every finding is fixed or
  answered in the text. A new concept page, `docs/concepts/07-modules-and-extension.md`, says first that the database
  stores module names and each language supplies the code; a new page, `docs/tutorial/model/reading-smalltalk.md`,
  teaches Python readers the Smalltalk the chapters use. Every learner page has one status note at the top, and its
  prose carries no phase, release or decision numbers (they move to "For maintainers" lines). M8 is re-paced: its terms come
  one at a time, "record" is settled against M2's stored record, a registry name is told apart from the entity type of
  the same name, `resolve:`'s `kind` is called the sort of definition, and "newest first" is now "last in load order
  first"; the second-writer section moves after the examples and defines transaction, binding and adopted list in
  turn. Example 1 (11 checks) declares two modules that do not depend on each other and shows that two lists of the
  same names build one load order, broken by name, and one answer. Example 2 explains `this inherited label` as two
  messages and what it answers past the last definition; `tests/unit/object_view.st` (57 checks) adds two checks for
  it. The glossary adds image, object view, registry, snapshot, space, stored record and transaction; M0 defines a
  transaction.
  A follow-up corrects the `inherited` statement: reading past the last definition matches `proto_db` (`None`),
  but a call does not, since Python's `self._super().label()` raises `TypeError` where the unary send answers nil;
  `docs/deviations.md` records it. M0 and M1 get the same status note and maintainer line, and the step a chapter
  waits for is now a Pending marker, an HTML comment `tests/docs/tutorial_chapters_sync.sh` reads, in place of the
  visible "runs from phase" line.
- Fixed: two builds of one module list from `PBModuleDirectory image` built unequal registries once a listed
  module declared an intent (`erp_model`'s `move_to`, `acme_sales`' `add_line` and `confirm`). Each build
  evaluates an extension class's `descriptors` again, and `PBIntent >> =` compared blocks by identity, so the
  fresh closure made the intent, its `PBDefinition`, its `PBChainLink` and the registry unequal; two in-method
  views of one record under two such builds compared unequal, and `inherited` refused the other build's running
  link. An intent now records the extension class that declared it (`PBIntent >> origin`), and two intents are
  equal when they have the same name and element and the same declaring class, or, when neither has one, the
  same block (decision P2-24); `hash` is unchanged. An extension class or type declaration that is not a direct
  subclass of `PBExtension` or `PBRelationship` is now refused when a registry is built (it inherited its
  superclass's `descriptors`, and rc6 refuses an `Extension` subclass of another class); for a type declaration
  the refusal points to `supertypes`, naming the superclass's type when it declares one.
  `tests/unit/registry_equality.st` (new) and three checks in `tests/unit/declarations.st`.
- Phase 2 verified (Task 16). The checklists are final: `registry_checklist.tsv` has 123 rows ported, 56
  deferred to phase 5, 5 deferred to `protost-fd` (until protoST ships the open-file identity) and 70 n/a;
  `declarations_checklist.tsv` has 39 ported, 63 deferred to phase 3, 3 to phase 5 and 14 n/a; no row is
  deferred to a task of the phase-2 plan, and `rc6_sections.sh` passes with `STRICT=1`. The full default suite
  passes with both interop venvs: 382 passed, 0 failed, 14 skipped (the numpy interop venv is absent, and 13
  model-track programs wait for phase 3). `bench/run_tx_start.sh` (`tx_start.st`, `build_tx_start_spaces.py`)
  measures what the space binding adds to a transaction start: 1.33 M cycles (+47 %) on a database that lists
  no modules and 2.40 M (+83 %) on one that lists four, about 0.4 and 0.8 ms on the machine measured, less
  with one root read after the start (`docs/deviations.md`, "Transaction starts and the space binding";
  `docs/not-done.md`, "Speed").
- A transaction start reads its version's module list once per version (decision P2-25,
  `PBSpaceRegistries >> listedIn:database:`): the space keeps, per database, the pointer of the last roots
  dictionary read and its list, which a stored record never changes, and the binding's fast path compares the
  list by identity first and no longer returns from inside its loop. The binding is still taken at the start,
  as rc6 takes it. What the binding adds to a start falls from 1.62 M to 0.17 M instructions on a database
  that lists no modules and from 2.35 M to 0.15 M on one that lists four (about +5 % over `7cc1d82`); the
  added cost was the fresh roots dictionary and key nodes each start loaded from the atom cache, the key's
  canonical form, the list's `names`, and a non-local return, not the binding table.
  `tests/unit/registry_binding.st` section 10 checks the per-version read and rc6's mismatch after a foreign
  install on a database bound to the empty list.
- Fix round 1 of P2-25: a list read that answers `nil` (a `__currentModules` that is not registry state, or a
  segment that could not be opened at that moment) is never kept, so it is read again at the next start, as rc6
  reads at every start; the kept list never reaches a caller (`listedIn:database:`, `PBBinding >> names` and
  `PBDBError >> listedModules` answer copies; `PBBinding >> _names` is the shared one). Section 10 adds a failed
  read and a lost compare-and-swap made deterministic through `_readListed:`, the copies, and a miss proved by a
  loaded roots dictionary. `tests/interop/rc6_binding_mismatch.sh` records rc6's answers for a database bound to
  the empty list and then installed into by another space. `bench/run_tx_start.sh` checks what each measured
  run bound (`bound [...]`, `kept [...]`).

### Reading formats 5 to 8 (rc6 parity, phase 1)

protoBaseST reads the spaces of `proto_db` 2.0.0rc6 (formats 2 to 8) and writes format 4 only; a commit to a space
of version 5 or above is refused, naming phase 4 (writing waits for 0.6.0). The protoST floor is unchanged at
0.17.0. The default test run uses both interop venvs when present: rc4's (`setup_venv.sh`) for the write round
trips and rc6's (`setup_venv_rc6.sh`) for the reads; each test that needs a missing venv skips (exit 77).

- A second interop venv pinned at `proto_db` `v2.0.0rc6` (commit 3b81342): `tests/interop/setup_venv_rc6.sh` makes
  `tests/interop/.venv-rc6/` (git-ignored; `proto_db`, `docs/kit` and `examples/tutorial` from `git archive`, msgpack 1.2.4),
  `env_rc6.sh` exports `PY_RC6`, `PYTHONPATH_RC6` and `PROTOST` (exit 77 without the venv, exit 1 on a stale commit) and
  leaves `PY` and `PYTHONPATH` alone. The rc4 venv (`setup_venv.sh`) still serves the write round trips.
  `rc6_snapshot_refs.sh` and `rc6_absence_hashes.sh` use `PY_RC6` and `PYTHONPATH_RC6`.
- Segments and roots of versions 5 to 8 are read; version 9 is `PBNotSupportedError` naming 9 (segment header, root
  record). `PBSegmentHeader decode:` and `PBRootRecord decode:` accept `PBFormat readableVersions`; a `PBRootRecord`
  read at 5 or above never encodes. The cluster wire still refuses a root of format above 4 (protocol 14). Records
  with parents are read and never written. `isNone` matches a record whose field holds `UNKNOWN` or `NO_VALUE`, as
  `proto_db`'s does (behaviour, not a deviation). `tests/conformance/format5_refused.st` is replaced by
  `rc6_formats_read.st` (the seven rc6 spaces and the frozen v6 space, every record loaded, 324 re-encoded) and
  `rc6_framing.st`. Test-only `PBAtomEnvelope >> encodeForComparison`.
- The conformance vectors of `proto_db` `v2.0.0rc6` are vendored in `tests/conformance/rc6/` beside rc4's
  (`fetch_vectors.sh rc6`); the test helper `Vectors` gains `edition:` (`'rc4'` default, `'rc6'`). No code or format change.
- The built-in alias table has the 40 names of rc6 (`builtinCount` 40). The 18 types of aliases 22 to 39 have
  read-only classes: `PBModuleList`, `PBRegistryCatalog` and the 16 catalog records (`PBSemanticCatalog` ...
  `PBEnumeration`, `PBAttribution >> asDictionary`); `new`, `with:value:` and any encode are
  `PBNotSupportedError` (writing waits for phase 5). New `PBFormat`: `readableVersions`, `writeVersion`,
  `featureVersions`, `featuresOfTag:state:hasParents:`, `versionOfFeatures:`. Tests:
  `tests/unit/catalog_records.st`, `tests/conformance/rc6_records.st`.
- Snapshot references: `PBSnapshot >> ref` and `PBTransaction >> snapshotRef` answer `proto_db`'s `encode_ref` bytes
  (`PBSnapshotRef encodeKind:database:root:origin:`); `PBDatabase >> snapshotAt:` also takes those bytes or their
  base64 text (`ref base64Encoded`), decoded as `decode_ref` does, with `proto_db`'s `PBReferenceError` texts
  (`PBSnapshotRef decode:loadingWith:`, `bytesOf:`). The text is decoded as CPython's `b64decode(validate=True)`
  (`PBSnapshotRef decodeBase64:`); the atoms an extra field names are loaded, a dangling or forged one is
  `PBReferenceError`: the field itself, the keys and values of a map and the elements of a list or a tuple, at any
  depth, as rc6's `_probe_atoms` (a bare msgpack map is no value: the decoder refuses it). The reference is unpacked
  with strict map keys (msgpack-python's `strict_map_key`), its extra fields are decoded in wire order, and `v` is
  accepted as 1, 1.0 or `true`, as Python's `!= 1` accepts it. Tests:
  `tests/unit/snapshot_refs.st`, `tests/interop/rc6_snapshot_refs.sh` (rc6 venv: exit 77 without it).
- The value kinds `UNKNOWN` and `NO_VALUE` (format 8, D83): `PBUnknown default` and `PBNoValue default`, read,
  ordered (ranks 16 and 17, payload 0), hashed, compared and extracted as `proto_db` 2.0.0rc6 does. They decode
  (`@unknown`, `@novalue`, body 0) only as the direct value of a record attribute; inside a list, tuple or map
  they are `PBCorruptionError`, and written there, as a root, a cell or an element, `PBValidationError`. A
  record attribute holding one is held in memory but never written: `PBNotSupportedError` ("... is format 8
  (feature semantic_evolution); protoBaseST writes format 4 until phase 5"), before anything is written.
  Every comparison with either is false; as a term operand each is `PBValidationError` (`terms.py` text); a key
  path giving one extracts `PBMissing default`, so an index plan and a scan agree; `PBFormat` classes a record
  holding one as `semantic_evolution`; `PBNotation` describes them `{'unknown': true}` / `{'no_value': true}`.
  New `PBCodec canonical:forAttribute:`. Tests: `tests/unit/absence_values.st`, `absence_in_queries.st`,
  `tests/conformance/rc6_values.st` (the rc6 value, depth, invalid, order, hash and token sections),
  `tests/interop/rc6_absence_hashes.sh` (against `proto_db` itself, with the rc6 venv).
- The rc6 vector spaces dumped as the manifest describes them: `PBNotation describeObject:` has the kinds
  `registry` (`PBModuleList`, `PBRegistryCatalog`) and `catalog` (the 16 catalog records), each `{kind: type, attrs}`
  with the attributes sorted, and `parents` after `attrs` for a record with parents (`tools/notation.py` of rc6).
  `PBDatabaseRoot >> attribution` (nil, or a `PBAttribution`; any other value is `PBCorruptionError`) and
  `attribution` on `PBHistoryEntry` and `PBSnapshot` (nil, or the Dictionary of `PBAttribution >> asDictionary`).
  Fix: the atom cache dropped the parents of a record it cached, so a second load of a record with parents
  answered none; the cache now keeps the parents, rebuilt as new stubs on every load (`PBFileStorage >>
  _pbCacheState:...parents:`, `_pbOwnParents:`; `tests/unit/store_atom_cache_parents.st`). Tests:
  `tests/conformance/rc6_contents.st` (the ten database sections and the frozen space, the history, the
  attribution and the semantic reports), `tests/unit/database_root_attribution.st`.
- The envelope key "p" (format 5, parents), read only: an atom record may hold t, oid, s, p, with p a non-empty tuple
  of registry names and references to parented atoms (`PBObject`, its subclasses, opaque atoms), none twice, else
  `PBCorruptionError`; `PBAtom >> parents`, `PBAtomEnvelope >> parents`, `PBAtom class >> isParented`. A record with
  parents is not changed or encoded (`PBNotSupportedError`, phase 5). Abstract `PBCatalogRecord new` refuses like its
  subclasses. Tests: `tests/unit/envelope_parents.st`, `tests/conformance/rc6_parents.st`.
- The acceptor log of format 3 and its kind-7 entries, read and never written: `PBFramedLog scan:kind:path:` reads
  header versions 2 and 3 ("this version reads 2 and 3"), `PBAcceptorLog decode:path:` reads a kind-7 entry (a
  storage format version above 4 and readable, wrapping kind 1, 2, 5 or 6) as the entry it wraps, with
  `PBLogEntry >> version`, `PBLoggedRoots >> version` and `PBLogScan >> version`. An append to a log whose header is 3,
  `PBSharedTier storage:nodeId:` over a log holding a kind-7 entry, and over a storage whose own root is version 5 to
  8, are `PBNotSupportedError` with the text of the new `PBFormat writeRefusalFor:`. Tests:
  `tests/conformance/rc6_rootlog.st` (the rc6 cluster section but its messages, the invalid `log` and `roots_log`
  vectors), `tests/unit/rootlog_versioned.st`, `tests/unit/cluster_tier.st`. Changes under `src/protobase/cluster/`:
  `log.st`, `rootlog.st`, `tier.st` only.
- Commits to a space of version 5 or above are refused, naming phase 4: a commit that writes and `newDatabase:` in
  a space whose `space.root` is version 5 to 8 are `PBNotSupportedError` with exactly the text of
  `PBFormat writeRefusalFor:`, checked before a standalone commit is queued (`PBObjectSpace >> _commitEntry:` reads `space.root` once per
  commit or `newDatabase:` without a coordinator: nothing is saved or locked) and again by the publisher on the root it reads under the root
  lock (step 2 of the round), so a root `proto_db` upgraded meanwhile is never replaced by a version-4 one. A
  transaction that wrote nothing still commits. Before this change such a commit was published at format 4 over the
  version-7 or 8 root. Tutorial lesson 12 shows the refusal. Tests: `tests/unit/write_refused.st`,
  `tests/unit/write_refused_race.st`, `tests/unit/cluster_tier.st` (a cluster space over a root made version 7);
  `tests/conformance/rc6_formats_read.st` finds the `held` record through the manifest instead of a fixed offset.
- A refused persist stops the node's commits: when `PBSharedTier >> persist:` refuses a `space.root` another writer
  made version 5 or above after the node learnt a version-4 root, the persister no longer retries it. The coordinator
  records the refusal in memory (`PBClusterCoordinator >> _refuseWrites:`, `_writeRefusal`), the persister stops as
  after an internal failure (`sync:` is `PBUnexpectedError` at once, `persisterStats` `last_error` names it, the node
  is unhealthy), and `PBClusterRound >> _build:` refuses every later commit with the `writeRefusalFor:` text before
  anything is built or logged (a memory read: commits still read no storage). The rule is general: any
  `PBNotSupportedError` of a persister pass is no longer retried and stops the node's commits with its own text
  (also a `space.root`, or the segment of its `SpaceRoot`, above version 8, read by `persist:` or the refresh). Changes under `src/protobase/cluster/`: `coordinator.st`, `persister.st`, `round.st`.
  Test: `tests/unit/cluster_persist_refused.st`.
- Final review of phase 1, fixes. `PBFileStorage >> replaceRoot:` refuses a current root of version 5 to 8 with the
  `writeRefusalFor:` text, under the root lock, on the root it reads there: the storage's public publish API no
  longer overwrites a `proto_db` rc6 root whatever its caller checked (`tests/unit/store_replace_root_refused.st`).
  A cluster node whose writes are refused refuses a commit when it is queued (`PBClusterRound >> enqueue:`), before
  any of its atoms is saved; and it still reads: a confirmation whose base commit is refused is written to stderr
  and the read goes on (`PBObjectSpace >> _confirm`, `tests/unit/cluster_reads_refused.st`). The refusal texts spell
  the version "protoBaseST 0.5.0". The envelope decoder checks the state before the parents and refuses p on a type
  that may not carry it with the envelope's key refusal, as `atom.py` `_load` does, and the parents refusals use
  `_decode_parents`'s texts and `_describe_parent`'s descriptions (`tests/unit/envelope_parents.st`; deviations,
  Errors and messages).
- The rc6 read corpus dumps identically from `proto_db` and from protoBaseST (`tests/interop/rc6_corpus_dumps.sh`,
  rc6 venv: exit 77 without it). `py_rc6_corpus.py` writes 61 file-storage spaces: the 11 rc6 conformance spaces
  (the frozen v6 space included), the two kit databases (`semantic_demo.build_database`, `erp_experiment.build`),
  `examples/model/build_erp.py`'s database, and the spaces of every chapter script of `examples/tutorial`, its
  `queries/` and its `semantic/` chapters (`MemoryStorage` kept on disk, every `FileStorage` path copied out), as
  `rc6_corpus_scripts.tsv` lists them; `py_rc6_dump.py` dumps each with `proto_db`'s verifier (any `FAILED` line
  fails; it validates the collections of the current versions, of every version with `PBST_RC6_CORPUS_FULL=1`),
  `_st_rc6_dump.st` with `PBNotation dumpSpace:to:` (read only, checked by SHA-256), and `compare_dumps.py --exact`
  compares them, `PBST_RC6_JOBS` spaces at a time (default 4). The legacy space's deliberate differences are named rules
  (`FORMAT3_MISFILED`, `FORMAT3_ZONE_DATETIME`, [deviations](docs/deviations.md#the-rc6-read-corpus)): each format-3
  zone datetime is compared, as its UTC instant, inside its root, and everything around it exactly. Fix found by the corpus: a record of a data type
  (D110: a type a `data_type` statement declares, with no code) is described as an object, as `proto_db` describes
  it once a transaction builds its record class: `PBNotation dataTypesOf:`, `dataTypesOfCatalog:`,
  `describeObject:dataTypes:`, `describeDatabase:dataTypes:`, and `dumpSpace:to:` keeps the data types of the
  databases it described, as the verifier's process does; a catalog with a field of the wrong kind (refused by
  rc6's `from_atoms`) gives no data type and its database is still described (`PBNotation _isReadableCatalog:`).
  Test: `tests/conformance/rc6_contents.st` (the accumulation across databases, in sorted order, included).
  `py_rc6_corpus.py` copies each recorded space afresh and swaps it in (the earlier copy moved aside), so a file
  the origin deleted is not kept.
  `compare_dumps.py` gains `--allow RULE`.
- The rc6 venv needs an interpreter with the standard library's `sqlite3`: `setup_venv_rc6.sh` refuses one without
  it (naming the fix), moves aside a venv made on one (`tests/interop/.venv-rc6.stale/<time>`, git-ignored and
  never run as tests), and installs `mcp==1.30.0` (the version rc6's `agent` extra names as tested) when the import is
  missing or another version, as it does `msgpack`; `env_rc6.sh` fails a venv without `sqlite3`. Every chapter of the
  rc6 corpus now runs (14a, 15 and 15a included).
- The invalid vectors of rc6 (every layer) are read as `proto_db` reads them: 70 of 71 are refused, with the listed class
  (`PBCorruptionError`, `PBNotSupportedError`, `PBClusterProtocolError`) and, where the vector fixes it, the fact in
  the text (a version, a reason of the acceptor log); the 71st (value-instant-wall-out-of-range) is the documented
  expected difference: `tests/conformance/rc6_invalid.st`. Three message vectors are written at protocol 17 and
  refused for their version; their own faults are phase 4's ([not-done](docs/not-done.md)). With it every phase-1 row of
  `rc6_sections.tsv` names its test (`STRICT=1 tests/conformance/rc6_sections.sh` passes).

Documentation, its guards and placeholder programs; no code or format change.

### Documentation

- Learner review of the model track drafts (`docs/tutorial/model/reviews/2026-12-phase0.md`, call P0-9): two fresh
  readers, a Smalltalker and a Python programmer, read the concept guide, M0-M2 and the glossary; every finding is
  fixed or answered in the text. M0 gains a "Before you start" note (nothing runs before phase 3; every figure is
  `proto_db`'s) and a key to the Smalltalk for Python readers; it now says that the pipeline is kept by the database
  at each commit (a maintained aggregate), not computed at each read, and separates rules that limit writes from
  rules that work out a figure. M1 names the qualifier (new glossary term), states what a provenance holds, says
  that a key account and a distributor are special cases of a company, and states a new limit, also in M0's and
  the concept guide's "not authoritative" lists: a meaning in words is not checked against what the data or the
  code does (`sales_basis`
  records the same choice and can drift). M2 explains readings, stored records and `=` step by step, the class
  syntax of example 3, and that installing a class-like definition is a step, not a mirror. The concept guide
  replaces its Mermaid diagram with a text one. The README's Tutorials section and `docs/tutorial/README.md` now
  say that the model track's programs skip until phase 3 (planned 0.5.0) because the track needs rc6 support.
- The model track (`docs/tutorial/model/`, drafts M0-M2, running from 0.5.0) and the concept guide
  (`docs/concepts/`) are now the entry point: a first section of `docs/tutorial/README.md`, and first rows
  of the README's Tutorials and documentation tables. The storage tutorial stays the read for storage,
  concurrency, the cluster and queries.
- `tests/docs/tutorial_chapters_sync.sh` now guards the model track too: the chapters of `docs/tutorial/model/`
  quote `examples/model/` programs exactly, every numbered program there is named by a chapter, a chapter's
  Python blocks are checked against `proto_db` at the tag `v2.0.0rc6` (skipped visibly without a ProtoBase
  checkout, a failure when one was named and is missing), and a chapter with the Pending line has the four
  guard lines in every program it names (a chapter without it, in none).
- `docs/tutorial/model/02-things-and-kinds.md`: draft of model chapter M2, "Things and kinds" (rc6 parity
  programme, phase 0): entities, attributes, plain values against entities, identity and cells, read on
  Ann's deal 1 before and after a review that moved it on, and, head on, why an entity type is not a
  Smalltalk class (a class `Opportunity` added to the image changes nothing the database says); pending
  until phase 3. Its four self-checking programs are `examples/model/02_things_and_kinds_*.st`.
  `examples/model/build_erp.py` gains one commit before the glossary review, Ann's review of deal 1
  (`qualified` 0.3 to `proposal` 0.5), so that one entity reads two ways in two states; the current data,
  and every figure of M0 and M1, is unchanged. The glossary's `cell` now says what a cell is in `proto_db`
  (the place one entity is kept, whose name is its identity). M2 is now a link in the track's README, M1's
  header, the concept guide and its page 02.
- `docs/tutorial/model/01-ask-the-model.md`: draft of model chapter M1, "Ask the model" (rc6 parity programme,
  phase 0): the word "sales" asked of the ERP database Python wrote, what it names, its definition for each
  business unit, its provenance (the `erp_sales` module and the glossary review that stated it), one query,
  and a term the catalog does not name; pending until phase 3. Its four self-checking programs are
  `examples/model/01_ask_the_model_*.st`. M1 is now a link in the track's README, M0's header and the
  concept guide.
- `docs/tutorial/model/00-why-a-model.md`: draft of model chapter M0, "Why a model" (rc6 parity programme, phase 0):
  the pipeline rule kept in three copies (a report's SQL, the sales application, an assistant's instructions),
  drift, the source of truth, and what the model is not authoritative for; pending until phase 3.
  `examples/model/`: its four self-checking programs, the placeholder convention every model program follows
  until phase 3, and `build_erp.py`, the model track's own ERP database builder (run with `proto_db` 2.0.0rc6;
  `docs/decisions.md` call P0-8, the read API note's section 1 and 4 updated to it). The convention:
  four guard lines; a run prints `SKIP: pending phase 3`. M0 is now a link in the track's README
  and in the concept guide.
- `docs/tutorial/model/README.md`: the entry of the model track (rc6 parity programme, phase 0): what it teaches,
  for whom, its status (pending until phase 3), the M0-M13 chapter table with the phase each runs from, the
  seven-part pattern of a chapter, how examples and drafts are checked, and which track to read first.
- `docs/tutorial/model/glossary.md` and `tests/docs/model_glossary_order.sh`: the glossary skeleton of the model
  track (47 terms, each with the chapter that teaches it and its Smalltalk analogue) and a guard that fails when
  a chapter uses a term before the chapter that teaches it (rc6 parity programme, phase 0).
- `docs/superpowers/specs/2026-12-18-read-api-sketch.md`: the read API the model tutorial quotes
  (phase 0 of the rc6 parity programme), reviewed by an independent reviewer subagent in place of
  the maintainer; `docs/decisions.md` gains section 6, calls P0-1 to P0-7.
- `docs/concepts/`: the concept guide of the model track (rc6 parity programme, phase 0): six idea
  pages without code (copies and drift; things, kinds and facts; relations and roles; rules and how
  strongly they hold; meaning that changes; one truth, many consumers), each from an ERP situation to
  the idea in plain words to its name, with one diagram, and a README mapping each idea to the model
  chapter that makes it run.
- README: states that protoBaseST is not compatible with `proto_db` 2.0.0rc5 or later (rc5 publishes
  version-7 roots, which protoBaseST refuses to open; checked 2026-12-12) and that a directory is
  shared with `proto_db` up to `v2.0.0rc4`; the status names the FAST talk of 2026-12-17; the
  recommended protoST is 0.17.5 (the floor stays 0.17.0); protoCore 3.7.0 also works, with the
  subset of tests run on protoST 0.17.5 against it listed (the full suite was not re-run).
- `docs/not-done.md`: the protoST floor is 0.17.0 (it said 0.16.1 in three places); "Other
  `proto_db` releases" names `v2.0.0rc4` as the reference and states the rc5 refusal.
- `docs/tutorial/soil.md`: `proto_db` up to `v2.0.0rc4` (it said `v2.0.0rc2`), and the rc5 refusal.
- `docs/talks/2026-12-03-fas-workshop/README.md`: the exercises passed on protoST 0.16.1 before
  0.4.1 raised the floor; a dated note records that they pass on protoST 0.17.5 with protoCore 3.7.0.
- `docs/talks/2026-12-03-fas-workshop/proyectos-voluntarios.md`: the ivar allowlist has 166 entries
  (not 59), and the hand-written write-once sites are eight (not five).
- `docs/talks/2026-12-03-fas-registry/preguntas-dificiles.md`: a dated note that `proto_db` 2.0.0rc5
  shipped formats 6 and 7, which the answer called not built.
- CHANGELOG: `proto_db` in place of "ProtoBase" as the product name in four places.

### Fixed

- **`tests/unit/cluster_commit_path.st` failed intermittently with "PBFileStorage: a write is in
  progress on this storage"** (a test defect since the persister, Cluster C7; no code change). Its
  check (2) writes to node s0's storage from the test's process (`save:` of a SpaceRoot, then two
  builds) right after the commits of (1). Since C7 the node's persister writes space.root after
  each commit, asynchronously, through the round runner, the storage's one writer; check (2),
  written in C5 before the persister existed, was never ordered against it. When the test's
  `pushAtom:` met the persister's `replaceRoot:` the storage refused the test (the failure seen);
  the other way round it refused the persister's `unlockRoot`, which keeps the root lock, and the
  persister then retried `tryLockRoot` until the space closed. The storage behaved as specified
  (one writer at a time, refused at once, `store.st` `_writeOperation:`). A reproduction that
  saves at varying delays after each commit was refused 3, 1 and 0 times in three runs of 150 (the
  third refused the persister instead), and 0 times in 150 with `sync:` first. Check (2) now starts after `space sync: 60000`, which answers once the
  persister's write of the newest committed root has returned (`persist:` answers after its
  `replaceRoot:` and `unlockRoot`); a persister that is not behind writes nothing, and no commit
  runs until (3). A new check states that precondition (persisted epoch at or above the committed
  one, no persister write in flight): without the `sync:` it fails on the first run. The test
  counts 11 checks.
- **A refused persister write kept the root lock for the life of the storage.** When a write
  made beside the storage's one writer (a contract violation, as above) was in progress at the
  persister's `unlockRoot` (the `ensure:` of `PBSharedTier >> persist:`), `PBFileStorage >>
  unlockRoot` logged "unlockRoot refused ... the root lock is kept" and kept it; every retry of
  the persister then failed at `tryLockRoot` ("holds the root lock already") until the space
  closed, visible only on stderr. As the maintainer decided, the refusal stays a stderr message
  and the lock is released before the retry: `unlockRoot` during a write that is not a publish
  now releases the lock at once (logged: "a write is in progress on this storage, made beside
  its one writer; the root lock is released"); during a publish (`replaceRoot:`) it never
  releases under it, the release is owed to that publish, which performs it when it ends (logged;
  meanwhile `tryLockRoot` of the same storage answers false, so `persist:` answers `#busy`). No
  sleep or timeout: the release is ordered by compare-and-swaps on the storage state and the lock
  cell (`_releaseBeside:`, `_endWrite:`). Tests: `tests/unit/persister_releases_root_lock.st`
  (new, 7 checks), `tests/unit/store_close_race.st` (the unlock-during-publish case now expects
  the release at the publish's end; 33 checks), `tests/unit/store_unlock_beside.st` (new, 12
  checks: a publish started under the release gets the lock back, also when it closes the
  storage in its rename; `close` now keeps the write's state tail, so a publish whose close is
  requested is still seen as a publish; `unlockRoot` during a publish without the lock owes
  nothing; a second `unlockRoot` during a release answers false). `unlockRoot` must be called
  from the actor that took the lock (documented; it cannot be checked).

## 0.4.1 (2026-11-24)

A patch release that moves the floor: a program on protoST 0.16.1 stops loading the package. The
number 0.5.0 stays with the migration the explicit-state specification plans for protoST 0.18.0
(protoST `docs/superpowers/specs/2026-11-23-explicit-state-design.md`, §13.2: value classes, declared
write-once and atomic fields, a reflective allowlist test); this release only replaces the
deprecated selector, with no change of behaviour.

### Requirements

- **protoST 0.17.0** (was 0.16.1); protoCore 3.6.1 and protoIO 0.7.1 are unchanged. protoST 0.17.0
  deprecates `setInstVar:from:to:` (STATUS D63; it is removed in 0.18.0) in favour of
  `compareAndSet:from:to:`, the same identity compare-and-swap (nil matches an unset variable) plus a
  check that the name is a declared instance variable and the modifier checks. The first call of
  the old selector in a process prints a warning on stderr, which made the workshop's `verificar.sh`
  (it captures 2>&1) report exercises 1 to 5 as differing.
- **The floor check probes the new selector** (`src/protobase/floor.st`): `Object >>
  compareAndSet:from:to: (protoST 0.17.0)` is a capability like the others, so a protoST that
  lacks it is refused when the package loads: "protoBaseST 0.4.1 requires protoST 0.17.0 or later
  (protoIO 0.7.1); this protoST lacks ...". Tests: `floor_check.st` and the new
  `floor_refuses_without_compare_and_set.st`.

### Changed

- The eight write-once call sites (`PBAtom >> _publishOid:`, `_publishSaved:`, `_publishMemo:`,
  `_publishOid:slots:memo:`, `_publishEnvelope:`, `_slots`, `PBKeyNode >> _publishOrderKey:`,
  `PBIndex >> _publishKeySpec:`) call `compareAndSet:from:to:` instead of `setInstVar:from:to:`. The names they
  pass (`oid`, `saved`, `memo`, `slots`, `orderKey`, `keySpecObject`) are declared instance variables of
  the receiver's class. The behaviour is the same; the deprecation warning is gone.
- `values_immutable.st` scans for `compareAndSet:` sends where it scanned for `setInstVar:` (a
  symbol literal, such as the floor probe's, is not a send); the allowlist comment follows.

## 0.4.0 (2026-11-23)

### Requirements

- **protoST 0.16.1** (was 0.12.0), **protoCore 3.6.1** (was 3.6.0) and **protoIO 0.7.1** (was
  0.7.0). protoST 0.14.0 adds the exact `Fraction` comparison and
  `ByteArray >> unsignedIntegerFrom:to:bigEndian:`; 0.14.1 fixes S43 (a ThreadSanitizer
  capped-wait polling flake) and S44 (empty conversions); 0.15.0 adds the `Float fsum:`,
  `fsumOfProducts:with:` and `fsumOfSquaredDifferences:with:` primitives, which the vector scores
  call, and 0.16.0 `Float fsumOfPowSquaredDifferences:with:`, the IVF k-means distance
  (`pow(a_i - b_i, 2.0)`, then the msum of `fsum:`); 0.16.1 makes a helping wait run one message at
  a time (S48) and, with protoIO 0.7.1, bounds a whole socket write by its timeout and reports the
  bytes written (S49), which the TCP transport's fix needs ("Fixed" below). The README
  Requirements table, the tutorial and the examples state the floor.
- **The floor is checked when the package loads** (final review I1; `src/protobase/floor.st`).
  `Import from: 'protobase'` probes, right after the errors and before any other module, for what
  protoBaseST calls of the floor: `ConnectionTimedOut >> bytesWritten` (protoST 0.16.1, protoIO
  0.7.1) and the four `Float` primitives of the vector kernel (`fsum:`, `fsumOfProducts:with:`,
  `fsumOfSquaredDifferences:with:`, 0.15.0; `fsumOfPowSquaredDifferences:with:`, 0.16.0). On a
  protoST that lacks one it signals `PBNotSupportedError`: "protoBaseST 0.4.0 requires protoST
  0.16.1 or later (protoIO 0.7.1); this protoST lacks ...", naming each missing capability.
  Before, the floor was stated but not checked: on protoST 0.16.0 the TCP sender's write timeout
  asked `ConnectionTimedOut` for `bytesWritten`, a `MessageNotUnderstood` its drain caught as a
  stray error, so a frame under back-pressure was dropped with no word naming the cause (the
  review measured `cluster_transport_tcp_slow_reader.st` on 0.16.0: exit 124); below 0.15.0 the
  first vector score signalled `MessageNotUnderstood`. Checked by hand on 2026-11-23: protoST
  0.16.0 and 0.8.1 refuse with that text; tests `floor_check.st`,
  `floor_refuses_without_bytes_written.st` and `floor_refuses_without_kmeans_primitive.st` (the
  last two simulate the missing capability in the test file only).
- **The floor moved during the cycle.** The vectors phase ran on a 0.14.1 floor, with each
  primitive behind a feature probe and the Smalltalk kernel as the fallback; the TCP fix then
  moved the floor to 0.16.1 (a split floor, 0.14.1 standalone and 0.16.1 for TCP clusters, would
  be a trap). On 0.16.1 every primitive is always present, so the probes (`hasFsumPrimitive`,
  `hasPowSquaresPrimitive`) are gone and `PBVectorMath usesPrimitives` replaces
  `usesFsumPrimitive` and `usesPowSquaresPrimitive`. The Smalltalk kernel stays, as the tests'
  oracle (`_forceSmalltalkKernel:` runs every vendored case on both paths, the centroids
  byte-identical) and where a primitive cannot answer (an Integer term, sequences of unequal
  sizes). The vector benchmarks ran on 0.16.0, whose vector primitives 0.16.1 leaves unchanged.
- **The final suite** ran on protoST 0.16.1 (the floor), protoCore 3.6.1 and protoIO 0.7.1, with
  both interop venvs present, after the TCP fix; the earlier final runs of task V9 (protoST 0.14.1,
  0.14.2 and 0.16.0, and the vector contract files at 32 property seeds) are kept below. The
  results are under "Final verification".

### Vectors

- **The vector math kernel** (`src/protobase/vectors.st`, task V1; internal, not public API):
  `PBVectorMath` computes what `proto_db` v2.0.0rc4 computes with CPython, bit for bit:
  Python's `float()` of Integers and `Decimal`s (one rounding, subnormals included; nil beyond the
  Float range; a signalling NaN refused with CPython's text), `canonical_vector`, CPython's
  `math.fsum` (a line-for-line port of `math_fsum`, its special values and two errors), the three
  scores, `score_floor`, `rank_entries` (ties by the member key's order key), `_normalized`,
  `_training_order`, and `_kmeans` on its pure-Python path, whose square is libm `pow`
  (`raisedTo: 2`), never `x * x`. `PBPythonRandom` ports CPython's MT19937 seeding, `getrandbits`,
  `_randbelow` and both branches of `sample`. Pinned by `tests/unit/vec_math.st`,
  `tests/unit/vec_random.st` and 4021 vendored `proto_db` vectors
  (`tests/conformance/vector_math.st`, generated by `tests/interop/py_vector_math_cases.py` with
  numpy blocked; `tests/conformance/fetch_vector_math_vectors.sh`).
- **Near queries and `near[]` terms** (task V2): `PBNearQuery` (`src/protobase/vectors.st`), the
  value of `proto_db`'s `near[]` term, validated with `proto_db`'s texts (CPython's where `proto_db`
  fails with a Python error: an Integer beyond the Float range, a signalling-NaN `Decimal`, an
  unhashable metric; DV7), equal and hashed with Python's float equality. `PBTerm path:op:value:`
  accepts `'near[]'` (a `PBNearQuery`, or a mapping of its fields), so the term is no longer refused
  when built; `PBExpression compile:` and `asList` read and write both list forms, `describe` renders
  the query as `proto_db` does; `matches:` (so `evaluate:`) is `PBNotSupportedError`, a `PBFilter`
  holding a `near[]` term is `PBValidationError`, and `PBPlanner normalize:` refuses a negated one.
  Plans answer `near[]` since V6 and V7. Pinned by `tests/unit/vec_terms.st` and 42 `near[]` cases
  added to the term vector (`tests/interop/py_term_cases.py`,
  `tests/conformance/vectors-index-keys/terms.msgpack`).
- **Vector indexes, exact and hnsw** (task V3): `PBVectorIndex` (`src/protobase/indexes.st`) is a
  port of `proto_db`'s `VectorIndex`: `name:keySpec:dim:metric:backend:params:` and its conveniences
  validate the definition in `proto_db`'s order with its texts (parameters completed and stored as
  sorted pairs; `retrain_growth` an Integer beyond the Float range refused with CPython's text,
  DV7 e); `withAdded:`, `withRemoved:`, `withReplaced:with:`, `empty` and `build:` maintain the store
  and the invalid group node for node as `proto_db` does, node classes included (an invalid tree
  built in bulk stays a `KeyNode` tree, one grown from empty is a `CountedKeyNode` tree); `validate:`
  and `explain` are `proto_db`'s (a stored total or vector component compared with Python's `==`:
  `true` is 1); a signalling-NaN `Decimal` component of a stored element is refused with CPython's
  text (DV7 b). The backends are `PBVectorExact`, `PBVectorIvfFlat` (its parameter checks and
  explain entries; lists and training are V4's, refused naming the index until then) and
  `PBVectorHnsw` (`src/protobase/vectors.st`). Every value a vector refusal quotes, `PBNearQuery`'s
  included, is rendered as Python's `repr` (`True`, `None`, `(1.0,)`, `[1, 2]`) by one helper,
  `PBCodec _pyRepr:`, moved from `PBTerm` (where `describe` uses it) to `src/protobase/codec.st`.
  `PBMemberKeys checkDepth:memberKey:index:outer:` counts the store key's two containers. Its
  collections were still read only until V5 (below), and no index answers `near[]` yet (V6). Pinned by `tests/unit/vec_index.st`, `tests/interop/vector_index_identical.sh` (48 indexes
  of dims 3, 1 and 16, `build:`, seeded hook sequences and the three invalid-tree histories, byte
  for byte, and 59 refusal texts), and the `vectors`, `hnsw` and `ivf` roots of
  `tests/conformance/database_contents.st`.
- **Benchmark VB0** (`bench/run_query.sh VB0`, `bench/vector_workload.st`,
  `bench/py_vector_workload.py`, `bench/py_vector_data.py`): the kernel alone, fsum against a naive
  sum and the three scores, at dim 8, 32 and 128 over 10^4 vectors, self-verified against
  `proto_db`'s checksums; the figures are in `docs/deviations.md` (Performance, "Vectors").
- **IVF-Flat lists, training and retraining** (task V4): `PBVectorIvfFlat` `listFor:vector:`
  (the best-scoring centroid, lowest number on ties; -1 untrained), `needsTraining:` (Python's
  int-against-float comparison), `train:vectors:` (vectors sorted by their bytes, the pure-Python
  k-means with libm `pow` squares; deviation DV3) and `probeOrder:query:`; an `ivf_flat` index is
  maintained, built, retrained, validated and explained node for node as `proto_db` does without
  numpy. Pinned by `tests/unit/vec_ivf.st`, `tests/interop/vector_index_identical.sh` (101 indexes,
  every training of five growth histories, one shrunk to nothing and regrown, and 73 refusal
  texts) and the `ivf` root of `tests/conformance/database_contents.st`.
- **The fsum primitives of protoST 0.15.0** (task VP-adopt; internal): `PBVectorMath` computes
  fsum, `sumNonNegative:`, the three scores, `normalized:` and the squared norm of
  `canonicalVector:dim:` with them, and k-means each distance with protoST 0.16.0's own primitive
  (above under Requirements). They were adopted behind feature probes while the floor was 0.14.1;
  the 0.16.1 floor made the probes dead code, and they are gone. The
  Smalltalk kernel stays as the oracle and where a primitive cannot answer (an Integer term,
  sequences of unequal sizes), and the primitives' errors become the kernel's
  (`PBValidationError` with CPython's text, infinity in `sumNonNegative:`). Pinned on both paths,
  in one process, by `tests/conformance/vector_math.st` (every case run with the primitives and
  with the Smalltalk kernel forced, a test-only switch) and `tests/unit/vec_math.st`. A score's
  `PBTuple` operands are copied to Arrays, which the primitives read directly (a net win, measured).
  VB0 on 0.15.0: a score 3.8 to 56.1 times faster than on 0.14.1, 2.5 to 18.3 times `proto_db`'s
  pure-Python one (`docs/deviations.md`, Performance, "Vectors").
- **One scorer per query** (task V8, fix round 1; internal): `PBVectorMath scorerFor:query:`
  answers a block that scores many vectors against one query, with the metric dispatch, the query's
  copy and, for cosine, the query's norm done once (at the first score) instead of at every score,
  and the primitives called directly under one error handler per score; any fsum failure falls back
  to `score:query:vector:`, so every answer and refusal is the same, at the same score. `rank:`, the
  IVF probe loop, `listFor:vector:` and `probeOrder:query:` use it. Pinned by
  `tests/unit/vec_math.st` (case 17) and by every score case of `tests/conformance/vector_math.st`
  through the scorer three ways, on both kernels.
- **Collections holding vector indexes are written and merged** (task V5, ruling IQ5a): every
  mutator of `PBList`, `PBDictionary`, `PBHashDictionary`, `PBSet` and `PBCountedSet` maintains
  their vector indexes, `addIndex:` and `removeIndex:` of a vector index work, a format-3 vector
  index is rebuilt at the first change as `proto_db`'s `rebuilt_stale` does, and a blind write
  merges onto a vector-indexed current, standalone and in a group commit (an IVF retrain runs in the
  commit's build). Only an index of a kind protoBaseST does not know keeps its collection read only.
  Pinned by `tests/unit/vec_collections.st`, `tests/interop/vector_ops_identical.sh` (every
  mutator, slice and merge node for node with `proto_db` without numpy),
  `tests/interop/vector_both_directions.sh` (spaces handed both ways with `proto_db` in its numpy
  mode; `tests/interop/setup_venv_numpy.sh` makes its venv), two rows of
  `tests/interop/concurrency.sh` and the format-3 rebuild in
  `tests/conformance/legacy_database.st`.
- **Benchmarks VB3 and VB5** (`bench/run_query.sh VB3 VB5`, `bench/_vector_bench.st`): appends
  committed to a vector-indexed list of 600 and 5000, and blind writes merged onto a
  vector-indexed dictionary, standalone and in a three-member cluster, self-verified against
  `proto_db`'s checksums (the IVF centroids included). On protoST 0.16.0 an IVF retrain dominates:
  5.0 commits per second against 16.2 with an exact index and 35.9 with none (the run of task V5's
  fix round 2, 2026-11-21; 3.3, 16.6 and 36.7 on 0.15.0; the full comparison of 2026-11-22, which
  chapter 20 cites, measured 4.6, 15.2 and 34.5); a retrain over 630 to 700 members takes 1.6 to 1.9 s, so in a cluster, where a retrain
  longer than the write permission (667 ms with the default lease) never commits, an IVF index
  needs a lease of more than four times the measured retrain for its size (2.5 ms per member at
  631 rising to 3.7 at 5150: count up to about 4 ms, so 11 s for 700 members, 80 s for 5000). That
  rule is the break-even point, a lower bound with no margin (final review M6): the permission is a
  third of the lease less sendReserve, a twelfth by default, so a retrain that takes a quarter of
  the lease leaves nothing over, and retrains slow by about half as a process ages (deviations,
  "Vectors"); size the lease at twice the rule, eight times the measured retrain (about 32 ms per
  member: 22 s for 700 members, 160 s for 5000). Only liveness is at stake: a commit whose retrain
  outlasts the permission is refused, retryably, naming `leaseDuration`, and writes nothing
  (`tests/unit/cluster_vector_retrain.st`, final review M7). VB5's IVF
  cluster unit runs with a 90 s lease, which lengthens the write outage when a member dies
  (`docs/deviations.md`, Performance, "Vectors").
  `proto_db`'s default mode (numpy, `tests/interop/.venv-numpy`) is a column of the VB3 and VB5
  tables: its counts are verified, its centroids are numpy's (DV3) and not compared.

- **Vector search** (task V6): `PBVectorIndex` answers `near[]` on its own key spec, of its
  dimension, with its metric or none (`supports:`, `supportsFiltered:`, `estimate:`, `plan:`,
  `filteredPlan:where:`, `vector.py:272-319`), and `PBVectorSearch index:term:where:`
  (`src/protobase/plans.st`, `plans.py`'s `VectorSearch`) wraps any index that supports the term,
  with a residual predicate when given (the k nearest among the matching, ruling R27); `PBIndex`
  gains `base.py`'s defaults (`supportsFiltered:` false, `filteredPlan:where:` refused with its
  text). The backends search as `proto_db`'s: exact ranks every accepted member (no numpy
  screening, DV2), `ivf_flat` probes the best `nprobe` non-empty lists, each read by a key range
  of the store tree bounded on the list number (an empty list skipped as the probe reaches it),
  doubling the probe while fewer than k members match (no derived cache, DV4),
  and hnsw is `PBNotSupportedError` at the first execution, never at planning (ruling VQ1, DV1; its
  text rewritten for protoST, DV8). Every score is `PBVectorMath`'s; the estimates are Python's
  arithmetic, bit for bit (S30). `PBVectorIndex nearOracle:keySpec:query:metric:predicate:` is
  `near_oracle`. The planner chooses these plans since V7 (below); a program may still build the
  `PBVectorSearch` itself. Pinned by
  `tests/unit/vec_exact.st`, the search rows of `tests/unit/vec_ivf.st`, `tests/unit/vec_plans.st`
  (proto_db's estimates by their IEEE bytes; eight actors on one version and its loaded stub) and
  `tests/unit/vec_contract_exact.st`, `vec_contract_ivf.st` and `vec_contract_coll_cosine.st`,
  `_l2.st` and `_ip.st` (the index contract for eight vector registrations, split by backend and,
  for the collections check, by metric, over `tests/unit/_vcontract.st`: every check
  of `proto_db`'s, the concurrent readers and the collection mutators included, its three planted
  defects caught).
- **Benchmarks VB1 and VB2** (`bench/run_query.sh VB1 VB2`): exact kNN (k 10) over 10^3 and 10^4
  vectors of dim 8 and 32, cosine and l2, the first query and ten; an `ivf_flat` index of nlist 100
  over 10^4 vectors of dim 32, its build and its queries at nprobe 1, 4 and 100 with their recall;
  self-verified against `proto_db`'s answers (both modes for exact; the reference mode, centroids
  included, for IVF). On protoST 0.16.0, in the V6 run (per query: each unit's time divided by its
  10 queries), an exact query over 10^4 vectors took 0.45 to 0.7 s (4.9 to 7.0 times `proto_db`'s
  pure-Python search), the IVF build 164 s (2.9 times), a query at nprobe 1 and 4 62 and 110 ms
  (19 and 54 ms after fix round 1, and 1.08 s at nprobe 100, 1.40 times an exact search); recall
  0.46, 0.85 and 1.0 in both implementations. The last run of the phase (V8 fix round 1, below):
  417 to 466 ms per exact query over 10^4 vectors (3.4 to 5.1 times), the IVF build 139.7 s (2.4
  times), 11.6, 26.6 and 576 ms per IVF query at nprobe 1, 4 and 100, the same recall
  (`docs/deviations.md`, Performance, "Vectors").
- **The planner's `near[]` rules and `PBField near:`** (task V7): `PBPlanner` has `proto_db`'s
  `near[]` rules (`planner.py:98-135`, `194-275`): a `near[]` conjunct is always answered by an
  index (`PBVectorSearch` over the cheapest that supports it), never by a filter, and is
  `PBNotSupportedError` with `proto_db`'s text when none supports it; one bare `near(k)` with other
  conjuncts is the k nearest among the elements satisfying them, the others the search's `'where'`
  (ruling R27), refused when no supporting index can restrict its search; several `near[]`
  conjuncts are intersected; a disjunction holding one is always a `PBUnion`, its branches without
  an index filtered scans; an order over a condition holding one sorts the search, never an ordered
  index scan. A `PBVectorIndex` is consulted for `near[]` terms only (`_consults:`). `PBField`
  gains `near:`, `near:k:`, `near:threshold:`, `near:k:threshold:` and `near:k:threshold:metric:`,
  and `PBQuery` the mixing rule (`linq.py:53-58`): with exactly one bare `near(k)` term among the
  conditions of its leading `where:`/`orderBy:` run, a block given to those `where:` steps joins the
  search's `'where'` (a `PBBlockPredicate`, described `{ 'block' -> description }`, DV5); a
  `near[]` term inside an OR or a NOT holding a block is refused by `where:` when it is sent
  (`linq.py:344-353`, `PBNotSupportedError` with `proto_db`'s text). The
  interim refusal of a planned `near[]` (`PBValidationError` from the residual `PBFilter`) is gone.
  `examples/queries/vector_search.st` runs as a test. Pinned by `tests/unit/vec_planner.st`
  (`test_planner.py`'s four `near[]` tests), `tests/unit/vec_query.st` (`test_linq.py`'s and
  `test_vector_index.py`'s front-end tests, through a committed and reopened space), and 101 vector
  cases added to the query vectors (`tests/interop/py_query_vectors.py`,
  `tests/conformance/vectors-queries`, 415 cases: exact, IVF probing part and all of its lists,
  and hnsw, alone and with conditions, orders, windows, counts and refusals, the planning refusals
  compared text for text; 0 near ties, DV6). A refusal text quotes a term, a near query or an
  expression as `proto_db`'s repr does, byte for byte (`Term(path='vec', op='near[]',
  value=NearQuery(...))`, `PBCodec _pyRepr:`), where it quoted protoBaseST's `printString`.
- **Faster term evaluation, the same answers** (V7 fix round 1): `PBTerm >> matches:` reads its
  operator once (its first character) instead of comparing it with up to a dozen Strings, an
  Integer's order key is built directly (no handler, no fold), and a key path checks whether a
  record may carry each of its names once, when the key spec is built, instead of on every record
  (`PBKeySpec`; the check never signals, so no error moves). Every answer is unchanged: an
  old-against-new comparison of 377223 evaluations (1633 terms, the term vector's and a grid of
  every operator, path kind and operand kind, over 231 elements) printed the same bytes, and the
  query and term vectors pass. `s < p` over a record costs about 26 microseconds instead of 47 on
  protoST 0.16.0 (one probe, not a bench).
- **Benchmark VB4** (`bench/run_query.sh VB4`): filtered kNN (near(k = 10) AND a condition keeping
  1, 10 and 50 per cent of 10^4 records, exact l2 index of dim 8) against the post-filter of the 10
  nearest, self-verified against `proto_db`'s answers. On protoST 0.16.0 the filtered search answers
  10 rows per query where the post-filter answers 0.1 to 6, and, with the faster term evaluation
  above, takes 396, 428 and 557 ms per query against 458 to 470 ms for the post-filter (640 to 794
  ms before it); `proto_db`'s takes 20 to 65 ms against 83 to 86 ms. Both evaluate the condition on
  every member and score only the accepted ones, so the filtered search wins where evaluating a
  member costs less than scoring the members it rejects. In the last run of the phase (V8 fix round
  1, divided by its 10 queries): 410, 426 and 535 ms against 421 to 426 ms (`docs/deviations.md`,
  Performance, "Vectors").
- **The full vector comparison and ruling VQ2** (task V8): `RUNS=5 bench/run_query.sh VB0 VB1 VB2
  VB3 VB4 VB5` on protoST 0.16.0, every unit verified against `proto_db` in its reference mode and,
  for VB1, VB2, VB3 and VB5, its numpy mode; VB0 and VB1 again on 0.14.1. VQ2 is recorded as
  decided by the maintainer (the primitives were built ahead of V8, protoST 0.15.0 and 0.16.0), and
  its computation as a measurement: the kernel's share of an exact query (VB0's per-score cost
  times n, over VB1's per-query time) was 72 to 118 per cent on 0.14.1, 38 to 61 per cent on 0.16.0
  with the primitives, and 22 to 33 per cent after the one-scorer change (fix round 1, above:
  cosine queries 1.47 to 1.49 times faster, l2 1.09 to 1.10). Maintenance on 0.16.0 (commits per
  second, the unit's commits over its minimum time): appends to a list of 600 with no index, an
  exact and an IVF index 34.5, 15.2 and 4.6 (`proto_db` 152.5, 130.2 and 49.3); blind writes merged
  onto a dictionary of 600, exact and IVF, 15.4 and 4.3 standalone, 7.7 and 3.4 in a three-member
  cluster (`proto_db` standalone 131.0 and 49.6). An A/B of the sources found no maintenance
  regression against the V5 run. `docs/deviations.md`, Performance, "Vectors", has every table, its
  divisor named in each derived figure; `docs/decisions.md`, VQ2, the decision.
- **The lease-sizing rule for IVF indexes in a cluster** (tasks V5 and V8): a retrain runs inside
  the commit that crosses its threshold, and in a cluster inside the round's build, under the write
  permission (667 ms with `proto_db`'s default 2000 ms lease), as
  `proto_db`'s does (`transactions.py:1639-1656`). A retrain longer than the permission never
  commits, so an IVF index retrained in a cluster needs `leaseDuration` above four times its
  measured retrain: about 4 ms per member at dim 8 on protoST 0.16.0 (2.5 ms at 631 members, 3.7 ms
  at 5150), so about 11 s for 700 members and 80 s for 5000. The longer lease lengthens the write
  outage when the permission's holder dies. Documented in chapter 20, `docs/queries.md` and
  `docs/deviations.md`.
- **Tie order against `proto_db`** (task V8, fix round 2): `tests/interop/vector_ties_identical.sh`
  gives both implementations records with injected oids and checks that tied scores rank alike,
  by the member key's order key (`rank_entries`). Fresh records tie differently in every process in
  both implementations, since a new atom's oid is a random version-4 UUID (`proto_db` D21): that is
  `proto_db`'s behaviour, not a parity gap.
- **Chapter 20 runs, and the documentation is complete** (task V9): `examples/tutorial/20_vector_search.st`
  (moved from `examples/queries/pending/`, which is now empty) runs as a test, unchanged since it
  was written against the addendum's API, and the chapter is no longer a draft. Its recall block
  printed 234, 372 and 400 of 400 (nprobe 1, 4, 16) in six runs on protoST 0.14.1 and 0.16.0, and
  `tests/interop/py_chapter20_recall.py`, the same block in `proto_db` through a database, the same
  counts in six runs in both of its modes, fresh oids every run; the chapter explains why a bulk
  build of the same index gives 225 at nprobe 1 (the centroids follow the index's history). The
  guide gains "A worked vector plan" (`examples/queries/vector_plans.st`: two vector indexes on one
  path, the planner's choice, the rejected candidate made visible), every figure a model estimate
  generated from `proto_db`'s planner by `tests/interop/py_guide_plans.py` and checked by
  `tests/docs/guide_plans.sh` (ruling CR10). Chapter 11's indexed part adds a vector index written
  by Python, searched, changed and merged onto by protoST, and validated and searched by Python
  against a brute force (`examples/tutorial/11_indexed_interop.sh`, 12 checks). The reference, the
  guide, the chapter, the README and `docs/not-done.md` drop their draft markers and quote the last
  measured runs.
- **The queries checklist is closed:** 353 `proto_db` test functions, 284 ported, 69 not applicable,
  0 deferred (`CHECKLIST_FINAL=1 tests/unit/queries_checklist.sh`); no `[measured in ...]` marker
  and no pending selector is left (`MARKERS_FINAL=1`, `PENDING_FINAL=1`).

### Deviations added

Each is a row of `docs/deviations.md` ("Indexed queries" and Performance, "Vectors"), with its
reason and cost; the addendum's DV1 to DV9:

- **DV1, hnsw search refused** (ruling VQ1): maintained, merged, validated, explained, estimated
  and planned; `PBNotSupportedError` at the first execution of its plan, as `proto_db` without
  hnswlib.
- **DV2, the exact backend's `numpy`** is kept and written, with no effect.
- **DV3, IVF training** is `proto_db`'s pure-Python k-means (the libm note, the two ways the square
  is reached, MSVC's `pow`, protoST D58); centroids may differ in the last bits from `proto_db`'s
  numpy training; either side validates the other's index.
- **DV4, no derived-structure cache**: every search reads the store tree.
- **DV5, a block in a `VectorSearch`'s `'where'`** is described `{ 'block' -> description }`.
- **DV6, the hnsw estimate's log2** is `PBCost log2:` (R2's near ties; 0 observed).
- **DV7, Python's own errors** become `PBValidationError` with CPython's text, at the same point:
  (a) to (f).
- **DV8, the hnsw refusal text** names protoST instead of `pip install hnswlib`.
- **DV9, performance**: the vector benchmarks VB0 to VB5, recorded, not a semantic difference.

And four rows of their own: **Symbols in `near[]`** (a Symbol is a String in protoST, so `#l2` is
accepted); **`near[]` inside an OR or a NOT holding a block** (the refusal is `proto_db`'s, its
text parenthesised differently in two shapes); **`(near & aBlock) not not`** (accepted, as its
logically equal `near & aBlock`, where `proto_db`'s front end refuses it); and **Boolean counts in
a tampered vector index** (`validate:` compares them as Python's `==`, but a hook's arithmetic on
one fails here where Python computes with `True` as 1). The rows on atoms in `describe`, block
predicates, the unknown index kinds and the plan near ties (R2) were extended to the vector port.

### Fixed

- **A TCP cluster node could hang a program whose actors wait while a connection is open**
  (0.2.0 to 0.3.0; fixed in 0.4.0, which needs protoST 0.16.1 and protoIO 0.7.1). On a node whose
  transport is `PBTcpTransport`, an actor that waits inside a block (a commit does:
  `PBTransaction commit` waits inside `ensure:`) lets its worker run other actors' messages on top
  of the wait (protoST LANGUAGE 10.4). The listener's accept loop and each connection's read loop
  were one message that lasted as long as the transport or the connection, so a waiting actor that
  picked one up stayed buried, after what it waited for had settled, until the transport stopped,
  and a program that waited for it with no deadline before stopping the transport hung. Reproduced
  with five transports and eight such actors at one worker, two workers and the default pool on
  protoST 0.14.1, and at one worker and the default pool on 0.16.0. Every turn of the transport's actors now ends: the listener's after
  one accept that waits at most `pollInterval` (50 ms), a reader's after reads of at most that
  long (a frame read in part is kept for the next turn), a sender's after writes of at most that
  long (the rest of a frame continues in the next turn), or after one connect, which waits up to
  `requestTimeout` (1 s by default) for a peer that does not answer (final review M3: with a
  black-holed peer, whose dropped SYN is never refused, the connect is retried after every
  back-off of 0.1 to 0.2 s, so a waiting actor can stay buried for up to `requestTimeout` again and
  again; no test exercises that wait, the tests' unreachable peer being a closed loopback port,
  which refuses at once; `docs/not-done.md`); each actor then sends itself the next
  turn, and `stop` chains on a Future each actor settles when its last turn ends. The bytes, their
  order, the counters, the errors, the reconnects and the timeouts are unchanged; a frame's write
  still fails after `requestTimeout` of writing, now counted over its writes. The fix needs protoST
  0.16.1, whose helping wait runs one message and then checks its Future (on 0.16.0 the actor's
  self-sent turns kept the wait buried, and at one worker stopped the program), and protoIO 0.7.1,
  whose write timeout bounds a whole write and reports the bytes written (before, a large write to
  a peer that did not read could block without limit). These turns starve no other actor: each
  blocks in I/O with a timeout, and the pool adds a worker while one does (protoST D59). Tests:
  `cluster_transport_tcp_burial.st` (the reproducer: it hangs on 0.16.0 and passes on 0.16.1, at
  one worker and the default pool), `cluster_transport_tcp_starvation.st` (independent actors
  progress at one worker while connections poll), `cluster_transport_tcp_partial_frame.st` and
  `cluster_transport_tcp_slow_reader.st` (a timed-out write keeps the unwritten rest, or the
  attempt fails exactly as before), each with a one-worker script.
  **What the finite reads cost** (final review M4; `bench/run_tcp_frames.sh`, 2026-11-23, protoST
  0.16.1, three rounds, five frames per size, a frame offered already encoded so only the transport
  is timed): a reader reads a body 1 KiB at a time (`readChunk`, which bounds how long a peer that
  trickles bytes keeps a reader's turn, see `docs/not-done.md`), against one read per body in
  0.3.0. The minimum delivery time of each round: 3 to 4 ms for a 64 KiB frame (1 to 2 with one
  read per body), 7 to 8 ms for 256 KiB (4), 27 to 32 ms for 1 MiB (11 to 13) and 58 to 67 ms for
  2 MiB (20 to 24): the 1 KiB reads cost about 2 to 3 times the one-read delivery from 256 KiB up.
  A cluster's frames are small except for large records in replication, and the encoding of a
  large message costs more than its transport (the review's end-to-end figures, encoding included:
  1.1 to 1.4 times 0.3.0's at 1 and 2 MiB). Indicative, one machine.
  **Upgrade note for programs on protoBaseST 0.2.0 to 0.3.0** (or on a protoST older than 0.16.1):
  on a node with a TCP transport, do not wait with no deadline for an actor that waits inside a
  block (an actor that commits) while the transport runs: stop the transport first (`stop`, and
  wait on its Future), then wait for the actor, which then returns; or wait with `waitWithin:`,
  which signals `TimeoutError` instead of hanging. Committing from the program thread is not
  exposed.

- **`stop` could wait for ever after a close that signalled** (final review M1; new in this
  cycle's transport). A reader's last turn, a sender's drain and `stop` settled their `ended`
  Future after closing the socket, in the same block, so a close that signalled (protoST signals
  on closing a Socket without a descriptor) left `ended`, and so `stop`'s Future, unsettled. Each
  `ended` now settles in an `ensure:` around the close, and a close that fails is written to
  stderr and goes no further (`PBClusterTransport _close:`); `MessageNotUnderstood` still passes.
  Test: `cluster_transport_tcp_failures.st` (1) to (4).
- **A socket of the TCP transport could be closed twice** (final review M9; 0.2.0 onward). `stop`
  closed every accepted socket from the caller's thread while the connection's reader could close
  it too, and a sender's connection likewise; `IOStream >> close` is not atomic (its `closed` flag
  is a plain instance variable), so both could release the descriptor, the second perhaps after the
  number was given to another descriptor. Each socket is now closed exactly once, by whichever
  closer wins a compare-and-set (`_PBTcpReader >> closeSocket`, `_PBTcpSender >> _closeLink`).
  The non-atomic close is protoST's (and protoIO's close of a descriptor never read or written
  through a state); it is filed as protoST issue 24 (https://github.com/gamarino/protoST/issues/24)
  and protoIO issue 4 (https://github.com/gamarino/protoIO/issues/4). Test:
  `cluster_transport_tcp_failures.st` (5) and (6).
- **The listener spun when an accept failed at once** (final review M10; as in 0.3.0 and
  `proto_db`'s `_accept` loop). An accept that fails at once (`EMFILE`, for example) was written to
  stderr and the next turn sent at once, one line per turn without a pause. The next turn now
  follows a timer of `pollInterval`; the turn itself still ends at once. Test:
  `cluster_transport_tcp_failures.st` (7) to (9); (9) fails when the timer branch is removed.

### Tests

- **New in the final review's fixes:** `floor_check.st` and the two `floor_refuses_*.st` (I1),
  `cluster_transport_tcp_failures.st` (M1, M9, M10), `cluster_vector_retrain.st` (M7: a blind write
  that crosses an IVF retrain threshold, merged in a cluster round's build, is refused with the
  CC18 text and writes nothing when the build outlasts the permission, and commits, retrained, when
  the permission is long enough) and `tests/docs/floor_statements.sh` (M2: no document states a
  floor older than the README's as current).
- **The pager stability test no longer hangs** (`1763c2c`, `bdbc32b`, `20633c0`; a test-design
  fix, no library change). `tests/unit/qry_pager_stability.st` timed out once (600 s) in a full run
  on protoST 0.14.1. The cause was the test: its actor messages waited inside blocks for endless
  messages, so a reader's turn could stay buried under a writer's, below protoST's helping
  (protoST D56); it hung on 0.14.1, 0.14.2 and 0.16.0 at one worker, so it was not protoST's S45.
  Its rounds are now finite messages, with a one-worker regression script
  (`qry_pager_stability_one_worker.sh`); `tests/unit/qry_pager_racing.st` (and its one-worker
  script) restores what the old test covered and the new one dropped: pagers open while three
  writers race, retry and commit in forced groups. The audit of the library for the same pattern
  found the TCP transport's endless turns ("Fixed" above).
- **The index merge test no longer fails at random** (a test fix, no library change).
  `tests/interop/index_ops_identical.sh` failed in about one run in eight, on protoST 0.14.1, 0.14.2
  and 0.16.0 alike: "the planted wrong replay order went unnoticed in merged_bag". The records got
  random version-4 oids (`proto_db` D21), and the counted set's trees order members by oid, so for
  some oids the planted fault (index ops replayed before element ops) built the same merged counted
  set as the right order. `proto_db`'s and protoBaseST's dumps were equal in every run; only the
  check that the comparison can catch a wrong order depended on chance. Reproduced
  deterministically by injecting the oids of a failing run (it failed on all three binaries);
  `py_index_replay.py` now gives the records fixed oids, with which the planted fault changes all
  three merged dumps in every run (soak below). The helping scheduler plays no part.

### Final verification

After the final review's fixes (`d720038`: the floor check, M1 to M10), the full default suite ran
once on protoST 0.16.1 (protoCore 3.6.1, protoIO 0.7.1), sequentially, with both interop venvs
present and `PROTOBASE_REPO` set (2026-11-23, 11:57 to 12:46 UTC): passed 317, failed 0, skipped 0.
After the final re-review's fixes (a deterministic test of the accept pause, the timing-dependent
check of `cluster_vector_retrain.st` removed, M9's issues linked), the same run on the final tree
(2026-11-23, 12:54 to 13:50 UTC): passed 317, failed 0, skipped 0. Only this paragraph changed
after it, and `tests/docs` ran again on that.

After the TCP fix and the floor move (`9ac97fa` and the tree of the floor-move commit), the full
default suite ran once on protoST 0.16.1 (protoCore 3.6.1, protoIO 0.7.1), sequentially, with both
interop venvs present and `PROTOBASE_REPO` set (2026-11-23): passed 311, failed 0, skipped 0 (62
min, with two simulator soak processes running beside it). The TCP burial test passed 20 runs of
20 at one worker and 20 of 20 at the default pool; every cluster and transport test, the cluster
checklist and the cluster examples passed; of the simulator families, one process each, ten
passed at `PBST_SIM_SEEDS=200`, and `sim_leases.st` and `sim_round_rules.st`, which did not finish
that many seeds within the 2-hour timeout, passed at 40 (22 and 31 minutes); and `cluster_persister.st`, whose check (1) raced with the other nodes'
persisters (2 failures in 25 runs on 0.16.1; fixed in the test, `2c34563`), passed 40 of 40.

Earlier, the full default suite ran on the tree of `d7125b1`, sequentially, once per binary, with both
interop venvs present and `PROTOBASE_REPO` set (2026-11-23):

- protoST 0.14.1: passed 304, failed 0, skipped 0 (53 min).
- protoST 0.14.2: passed 303, failed 1, skipped 0 (61 min). The failure was
  `index_ops_identical.sh`, a test that depended on random oids ("Tests" above); fixed after the
  run, and passed 30 runs of 30 on each of the three binaries, with the same merged trees in all
  90.
- protoST 0.16.0: passed 304, failed 0, skipped 0 (49 min).

No vector test was skipped. The five vector contract files also ran at 32 property seeds
(`PBST_PROP_SEEDS=32`, against the default 8), the five in parallel, once per binary, and all
passed; each took longer than the runner's default 600 s timeout, so `RUN_TIMEOUT` was raised to
3600 s for these runs only, and the default suite keeps 600 s at its default seeds. Seconds per file
(`exact`, `ivf`, `coll_cosine`, `coll_l2`, `coll_ip`): 1337, 1031, 1235, 1090, 1157 on 0.14.1;
1716, 1434, 1692, 1490, 1605 on 0.14.2 (with other test runs on the machine at the same time); 1081,
856, 935, 904, 985 on 0.16.0. With `PENDING_FINAL=1`, `MARKERS_FINAL=1` and `CHECKLIST_FINAL=1`, the
documentation checks and `tests/unit/queries_checklist.sh` pass.

## 0.3.0 (2026-11-20)

### Indexed queries

- **AVL functions for indexes and rank access** (`PBAvl`, class side, ports of `proto_db`'s
  `avl.py`): order-key ranges (`keyDo:over:fromOrderKey:inclusive:toOrderKey:inclusive:`), the
  descending walk (`keyReverseDo:over:`), counts and weights below an order key
  (`keyCountBelow:orderKey:inclusive:`, `keyWeight:`, `keyWeightBelow:orderKey:inclusive:`),
  the walk from an occurrence rank (`keyDo:over:fromWeight:descending:`), the walks from a
  position (`posDo:over:from:`, `keyDo:over:from:`) and the balanced keyed build
  (`keyFromSorted:nodeClass:`, `keyFromSortedOrderKeys:nodeClass:`), whose trees are node for
  node `proto_db`'s (`tests/interop/avl_ops_identical.sh`, sequence `bulk`).
- **Key specs and the extractor registry** (`PBKeySpec`, `src/protobase/keyspec.st`, a port of
  `proto_db`'s `keyspec.py`): `path:`, `element`, `extractor:`, `forTermPath:`, `fromData:` /
  `asData`, `extract:` (own attributes of records, persisted fields of other atoms and map keys;
  `PBMissing default` when absent; `_` and reserved names never read), `termPath`, `describe`,
  equality by value. The process-wide registry (`registerExtractor:block:version:`,
  `unregisterExtractor:`, `extractorVersion:`, `isExtractorRegistered:`) is one `Atom` of a
  `PBFrozenDict`, changed by compare-and-swap; an extractor's own exception passes through
  `extract:` unwrapped (ruling IQ1).
- **Member keys** (`PBMemberKeys`, `src/protobase/keygroups.st`, from `keyed.py`): `surrogate:`,
  `memberKeyOf:`, the equal-member bounds `lowestOf:` / `highestOf:`, `checkDepth:index:` (the
  depth refusal in `proto_db`'s words, naming the index) and `depthLimits`, conformance-tested
  against vectors generated by `proto_db` (`tests/conformance/index_keys.st`,
  `tests/interop/py_index_keys.py`).
- **`PBMisfiledError`**, a `PBCorruptionError`, as `proto_db`'s `ProtoMisfiledError`.
- **Equality and range indexes can be written** (`src/protobase/indexes.st`, ports of `proto_db`'s
  `base.py` `Index` and `keyed.py` `KeyGroupIndex`): `PBEqualityIndex` / `PBRangeIndex`
  `name:keySpec:` (a `PBKeySpec` only) and `name:path:`; the hooks `withAdded:`, `withRemoved:`,
  `withReplaced:with:`, `empty` and `build:` (the bulk build: group, sort, balanced trees), each
  answering a new unsaved index; `explain` with `proto_db`'s keys and kind names; `validate:`
  (structural checks, `PBMisfiledError` for a misfiled entry); `groupCount`, `count`,
  `countOfKey:`, `membersDo:`; `keySpecObject` beside the unchanged `keySpec` tuple. The key
  groups are `PBKeyGroups` (`keygroups.st`), and `PBMemberKeys identityOf:` ports
  `element_identity`. A `PBVectorIndex` and an index of an unknown kind refuse every hook
  (`PBNotSupportedError`, design spec 3.3). `PBIndexSet` gains `withIndex:`, `without:`,
  `onAdd:`, `onRemove:`, `onReplace:with:` and `rebuiltStale:`. The trees `build:` and the hooks write are node for node `proto_db`'s on a
  shared space (`tests/interop/index_build_identical.sh`).
- **Benchmark M2** (`bench/run_query.sh`, `bench/query_workload.st`,
  `bench/py_query_workload.py`): the bulk build against the fold of single additions, in both
  implementations, with the work verified; figures in `docs/deviations.md#performance`.
- **Indexed collections can be written** (plan Task 4a, `src/protobase/collections.st`): every
  mutator of `PBList`, `PBDictionary`, `PBHashDictionary`, `PBSet` and `PBCountedSet` answers
  content and indexes computed in one step, with the hook order of `proto_db`'s mutator (a blind
  write keeps the index set itself); a format-3 index is rebuilt before the first change.
  `addIndex:`, `removeIndex:` and `validate` (placement, `PBMisfiledError`, then every index
  against the elements) are new. The trees are node for node `proto_db`'s after the same
  operations (`tests/interop/index_ops_identical.sh`). Still refused: a collection holding a
  vector index or an index of an unknown kind (`PBNotSupportedError`), a change that evaluates an
  unregistered extractor (`PBValidationError`, as in `proto_db`).
- **Merges onto indexed collections** (plan Task 4b): `addIndex:` and `removeIndex:` log
  `('@index_add' name index)` and `('@index_remove' name)` on the logged collection classes (never
  `PBList`), and `rebaseOnto:` replays the element intents through the current version's mutators,
  then the index definitions per name, as `proto_db`'s `rebase_onto`; an index both sides created
  is `PBConflictError` naming it. The interim refusal of Task 4a (`PBNotSupportedError` for a merge
  involving an index) is gone. An extractor runs in the commit's build: its exception passes
  through unwrapped and fails only that commit, standalone, in a group commit and in a cluster
  round (`tests/unit/idx_merge_extractor.st`). **Deviation in cluster mode** (the maintainer's
  decision, 2026-11-19): an entry's build error of any class fails only that commit, where
  `proto_db` rc4's `_permit_round` fails the whole round on an error that is not a `ProtoDBError`
  (`docs/deviations.md`).
  Benchmark M3 (`bench/run_query.sh M3`, `bench/_query_bench.st`, profiles `m3-idx0/1/3` of
  `bench/cluster_workload.st`): a blind write merged onto an indexed current, standalone against
  `proto_db` and in a three-member cluster; figures in `docs/deviations.md#performance`.
  Tests: `tests/unit/idx_merge.st`, `tests/unit/idx_indexed_roots.st`,
  `tests/interop/index_both_directions.sh`, two new rows in `tests/interop/concurrency.sh` (29).
- **Terms and expressions** (plan Task 5, `src/protobase/terms.st`, ports of `proto_db`'s
  `query/terms.py` and `query/expressions.py`): `PBTerm path:op:value:` and `path:op:` with
  `proto_db`'s operator strings (`'near[]'` is `PBNotSupportedError`), canonical operands
  validated as `proto_db` validates them, `matches:` (the scan oracle, D28 semantics),
  `describe` (operands as `proto_db`'s `display_value`), `asList`, `keySpecObject`, equality by
  order key; `PBExpression` with `evaluate:`, `describe`, `asList`, `termsDo:`, `&`, `|` and `not`
  (expressions only, ruling CR5); `PBAnd withAll:` and `PBOr withAll:` (n-ary, flattened),
  `PBNot of:` (`not not` is the original), `PBBlockPredicate block:description:`, and
  `PBExpression class >> compile:` for the 0.1 prefix list syntax. Tests:
  `tests/unit/qry_terms.st`, `tests/unit/qry_expressions.st`, and the vector
  `tests/conformance/vectors-index-keys/terms.msgpack`, written by
  `tests/interop/py_term_cases.py`: `proto_db`'s answers on the values of `QData values:` for
  every operator, its outcome for the degenerate terms, and its list form and description of
  each term.
- **Plans, explain, index access paths and rank access** (plan Task 6, `src/protobase/plans.st`,
  a port of `proto_db`'s `query/plans.py`, and the term-facing half of `keyed.py`): the nodes
  `PBCollectionScan` (`asQueryPlan`), `PBIndexPlan` (`IndexLookup`, `IndexRange`,
  `IndexComplement`, `IndexOrderedScan`, from a `PBIndexPart`), `PBFilter`, `PBBlockFilter`,
  `PBUnion`, `PBIntersect`, `PBProject`, `PBSort` (with `PBSortKey key:descending:`),
  `PBLimit`, `PBCountPlan` and `PBDistinct`, each with `do:` (lazy), `execute`, `explain` in
  `proto_db`'s shape and key order, `estimate` (`PBEstimate`, the cost model D30, `PBCost log2:`),
  `windowFrom:to:`, `byRank` and `exactRows`. The indexes gain `supports:`, `estimate:`,
  `plan:`, `supportsOrder:` and `orderedPlan:descending:` (`PBVectorIndex` supports nothing);
  their plans seek windows by occurrence rank over the weighted trees (`PBKeyGroups` rank
  segments, D56), as do a sort by the index's key over its plan, a one-term filter over its
  ordered scan, and the scans of `PBList` and `PBDictionary`. `PBTerm` exposes its operands'
  order keys to the index plans. Tests: `tests/unit/qry_plans.st`,
  `tests/unit/qry_index_plans.st` (against the vector `terms.msgpack`, now holding
  `proto_db`'s supports, estimate, row count, exact rows and explain for each single-term case on
  an equality and a range index on the element and on the records' path `r`, where the other
  values are MISSING, and their ordered scans), `tests/unit/qry_rank.st`, and the
  rank-window half of `tests/unit/idx_indexed_roots.st`. The vector's values gain naive
  datetimes, a time, timedeltas, a UUID, an empty String and an empty ByteArray
  (`QData termValues:`). The guide's Plan 2 filter cost is corrected to `proto_db`'s
  152.95419631038686 (it read ...688, one unit in the last place).
- **The planner** (plan Task 7, `src/protobase/planner.st`, a line for line port of `proto_db`'s
  `query/planner.py` less its `near[]` rules): `PBPlanner plan:where:orderBy:limit:offset:`
  answers the cheapest plan that answers what a scan answers, and `PBPlanner normalize:` the
  normalised condition. Indexes in sorted name order (an index of an unknown kind and a
  `PBVectorIndex` are never consulted), conjuncts deduplicated in order, candidates ranked by
  cost, then no scan, then sorted index names; a `Union` only when every branch is index-only;
  an ordered index scan against a `Sort`; `proto_db`'s argument errors as `PBValidationError`.
  Tests: `tests/unit/qry_planner.st` (the 38 behaviours of `test_planner.py`, opaque and vector
  indexes skipped, an unregistered extractor's lookup runs while its scan signals),
  `tests/unit/qry_prop_equals_scan.st` (a planned query equals the scan over random collections
  of every kind, index sets and conditions, reloaded and under concurrent readers; seeds from
  `PBST_PROP_SEEDS`, default 20), `tests/unit/idx_contract_plans.st` (the plan half of the index
  contract, and its teeth: 13 planted defects in `tests/unit/_qplants.st`, each rejected by the
  check aimed at it), and `tests/conformance/queries.st` over the vendored vectors
  `tests/conformance/vectors-queries/` (314 queries over nine roots of a `proto_db` space, written
  by `tests/interop/py_query_vectors.py` through `tests/conformance/fetch_query_vectors.sh`:
  every plan node for node and cost for cost `proto_db`'s, every result equal, 0 near ties). The
  guide's worked-plan figures are checked against `proto_db`'s planner by
  `tests/docs/guide_plans.sh` (`tests/interop/py_guide_plans.py`, ruling CR10).
- **Queries** (plan Task 8, `src/protobase/query.st`, a port of `proto_db`'s `query/linq.py`):
  `PBField` (`path:`, `element`, `extractor:`; `eq:`, `ne:`, `<` ... `>=`, `in:`, `between:and:`
  and its open forms, `isNone`, `notNone`, `isTrue`, `notTrue`, `contains:`; `=` not overridden)
  and `PBQuery` (`from:`, `where:` with an expression or a one-argument block, chained as AND,
  `orderBy:`, `thenBy:`, `skip:`, `take:`, `project:`, `collect:`, `distinct`, `asArray`, `do:`,
  `count`, `first`, `firstOrNil`, `explain`, `plan`; `count:`, `first:`, `firstOrNil:` with a
  condition and `explainCount`; on `PBField` also `betweenClosed:and:`, `between:and:inclusive:`
  and `range:to:bounds:`), immutable, with `linq.py`'s mixing rule for
  blocks (`BlockFilter`). No `select:` (ruling IQ2); `where:` refuses the list syntax
  (`PBExpression compile:`) and anything else with ruling CR6's text. Tests
  `tests/unit/qry_field.st` and `tests/unit/qry_query.st` (41 `test_linq.py` rows ported). The
  programs of chapters 11 (indexed part), 17 and 18 and `examples/queries/` (`reading_plans`,
  `lookups`, `keys`, `expressions`, `compound`, `ranges`, `merge_indexed`) run as tests.
- **Union, Intersect and Distinct key rows cheaply**: an atom by its oid's bytes, any other row by
  its member order key built without the member tuple, one dictionary lookup per row (identity
  unchanged: 1, 1.0 and Decimal 1 are three elements). A 500-row Union went from 263 ms to 19 ms.
- **Chapter 4's program** checks that a change to `proto_db`'s indexed root maintains its indexes
  (it still expected the refusal that Task 4a removed).
- **Benchmarks Q1-Q4** (`bench/run_query.sh Q1 Q2 Q3 Q4`, `QueryUnits` in `bench/_query_bench.st`):
  point equality against size, `in` and ranges, compound conditions and ordering, the planner's
  choice against a forced scan, through the query front end in both implementations; figures in
  [deviations.md](docs/deviations.md#queries-and-indexes).
- **Pagers** (plan Task 9, `src/protobase/pager.st`, a port of `proto_db`'s `query/pager.py`,
  `Pager`): `PBPager on:pageSize:` over a query, a plan or a collection, and `PBQuery >>
  pagerSize:`; `page:` (zero-based, an empty `Array` past the last page), `rows`, `pages`,
  `byRank`, `explain` (`'pager'` with `'page_size'` and `'by_rank'`, then `'plan'`; no
  `'portable'`), `plan`, `pageSize`. A plan with rank access is paged in O(log n + page size); any
  other is run once and sliced. Every page comes from the versions the plan was built on, so no row
  is shown twice or skipped whatever commits meanwhile. Portable tokens and the query result cache
  stay deferred (spec 3.2). Tests: `tests/unit/qry_pager.st` (`test_pager.py`'s in-process
  behaviours, `byRank` against `proto_db`'s `Pager` for 23 plan shapes) and
  `tests/unit/qry_pager_stability.st` (three writer actors and three reader actors,
  `test_pager_stability.py` less its query-cache half). Chapter 19's program runs
  (`examples/tutorial/19_ordered_reads_and_pages.st`), and `examples/queries/paging.st` is new;
  `examples/queries/pending/` is empty.
- **Benchmark Q5** (`bench/run_query.sh Q5`): every page of an ordered query by a pager by rank,
  by a pager that materialises once and by skipping each page's offset, and counts by rank against
  counting a filtered scan, in both implementations; figures in
  [deviations.md](docs/deviations.md#queries-and-indexes).
- **Benchmark M1**: commits per second of single-record transactions on a 600-record dictionary
  with 0, 1 and 3 indexes. `bench/run_query.sh` now runs each unit (a size and a plan) in a
  process of its own with an explicit heap budget (`PROTOCORE_HEAP_LIMIT_CELLS`) and reports each
  process's peak resident set.
- **Lighter atoms and nodes** (plan Task 11, stage 1 of the atom weight work; spec 4.1, decision 3
  amended 2026-11-19): an atom's runtime-only fields (oid, saved place, load memo, a keyed node's
  order key, an index's parsed key spec) are instance variables written once by a
  compare-and-swap from nil (`_publishOid:`, `_publishSaved:`, `_publishMemo:`,
  `_publishOrderKey:`, `_publishKeySpec:`), not one `Atom` each; constructors write their fields
  in one group and never write nil; a counted node's slots are one brace; the built-in node
  classes keep their record shape in class variables; `PBTuple _trustedOn:` (private) keeps a
  fresh brace Array. A node with its own key and value retains 52 cells instead of 80 and its
  construction allocates 201 instead of 519; M2's fold of 10^4 additions runs in 12.3 s instead
  of 19.7 s ([deviations.md](docs/deviations.md#atom-weight-stage-1-construction-cleanup-write-once-fields-by-compare-and-swap)).
  No public selector, byte on disk or tree node changes. Tests: `tests/unit/atom_weight.st`;
  bench: `bench/run_atom_weight.sh`.
- **Shaped atoms keep only their slots** (plan Task 12, stage 2 of the atom weight work): an atom
  whose class has a record shape, and whose record holds exactly the shape's fields in its order,
  keeps its slots and its oid and no envelope or state dictionary; `state` answers a
  `PBFrozenDict` over the slots, made on demand and equal to the old one. Other atoms (`PBObject`,
  records in another order or with an absent field, subclasses that reorder their slots, opaque
  atoms) keep the envelope. The atom cache keeps what the atom keeps. The decoder reads a record
  whose names equal its class's shape without building associations or checking each name, and
  decodes lists and tuples of scalars without the general walk. Drawing an oid no longer builds
  a 1024-element Array per batch. Figures in
  [deviations.md](docs/deviations.md#atom-weight-stage-2-shaped-atoms-keep-only-their-slots).
  No public selector, byte on disk, error text or tree node changes. Tests:
  `tests/unit/atom_weight_stage2.st`.
- **Saves build each state once** (plan Task 10): the save walk builds an atom's state once and
  hands it to the record and to the atom cache (a save built a shaped atom's state three times);
  the atom cache makes one stub per reference (it stubbed each twice); the attribute name rule
  compares the reserved names one by one (a literal `Array`'s `includes:` was most of its cost, on
  every key path step). Same records, answers and errors; tests in
  `tests/unit/atom_weight_stage2.st`.
- **An empty `in` sorts** (plan Task 10, found by the 5000-seed property soak): an `in` with no
  operand, ordered by the key of a weighted index, and an `in` over an empty `Set` failed with
  protoST's "sort: needs an Array or an OrderedCollection" (its `asSortedCollection:` refuses an
  empty collection). Both now sort with `sorted:`; tests in `tests/unit/qry_rank.st` and
  `tests/unit/qry_terms.st`.

## 0.2.0 (2026-11-19)

The detailed, task-by-task log of this release is
[docs/changelog-0.2.0-development.md](docs/changelog-0.2.0-development.md).

### Cluster mode (new)

protoBaseST members can now share one database as a cluster, following `proto_db` 2.0.0rc4's
cluster protocol 14 at storage format 4. A commit is acknowledged once a majority of the voters
accepted it, so a cluster of three survives the loss of any one member. See tutorial chapters
13-16 and `examples/cluster/`.

- **Starting a member:** `PBClusterCoordinator nodeId:peers:options:` (options in milliseconds,
  validated at construction: `PBClusterConfig`), then `PBObjectSpace storage: (PBFileStorage
  clusterPath: dir) coordinator: aCoordinator`. Members talk over TCP (`PBTcpTransport`), or over
  `PBInProcessNetwork` in tests. The optional `#authKey` authenticates every frame with HMAC; the
  transport is not encrypted.
- **Committing and reading** work as in standalone mode: `run:`, `commit`, `listDatabases` and
  `openDatabase:`. A commit may end in `PBOutcomeUnknownError` when its root left the node and its
  fate could not be learnt; `run:` never retries it. A member left in a minority gets
  `PBTimeoutError`.
- **Durability and state:** `committedEpoch`, `persistedEpoch`, `sync:` (a durability barrier) and
  `persisterStats` on the space. On the coordinator: `stats`, `isHealthy`, `owner`,
  `clusterSize`, `voters`, `isVoter`, `majority`, and `forceRejoin` for the operator's decision
  when a majority of acceptor logs is lost.
- **Failures:** a member restarted on its disk keeps its promises and waits out its startup grace.
  A member whose acceptor log was lost rejoins by a ballot. An internal error fences the member
  until its process restarts. A failed start leaves the coordinator stopped and signals the
  cause.
- **An existing standalone database can be brought into a cluster** by opening its directory with
  `clusterPath:`. The move is one way: `PBFileStorage path:` refuses the directory afterwards
  (chapter 16).
- **Interoperability:** `proto_db` reads a space a protoBaseST cluster wrote, and the acceptor
  logs round-trip both ways. Mixed clusters of protoBaseST and `proto_db` members are not a goal.
- **Not included:** tiered storage (its options are refused), pipelined permissions (one
  permission at a time across the cluster), dynamic membership, and storage format 5, which is
  refused with `PBNotSupportedError`. Every difference from `proto_db` is in
  `docs/deviations.md`, and `docs/not-done.md` states the cluster's cuts and what is unproven
  (the final verification: the long soak ran every simulator family at commit 02d9826 on protoCore
  3.6.0 and protoST 0.12.0: sim_harness, sim_base_choice, sim_rejoin, sim_base_seeds_a,
  sim_base_seeds_b and sim_grants at 5000 seeds each, sim_leases_terms_a and sim_leases_terms_b at
  2000, sim_acceptance and sim_permits at 1000, sim_round_rules at 400 and sim_leases at 100 (five
  families one after another, then the other seven at once; each run is deterministic per seed), and
  every one passed; the full timer audit (81 parts, 3420 simulator runs) ran twice at the final
  code: the first run had no violation but missed 36 floors by 1 to 7 commits, because 02d9826
  changes every schedule (bisected), so the floors were re-measured from it (7cbac4a); the second
  run passed whole at 7cbac4a in 2 h 22 min, serially).
- **Costs:** on one machine, a cluster commits at about half the standalone rate for small commits
  on disjoint roots, and a third on a hot key (`bench/run_cluster.sh`; indicative figures in
  `docs/deviations.md`, Performance).

### Standalone mode

- **Group commit:** the commits queued on one space are published together, with one root lock,
  one flush and one publish per round (`proto_db` D52). A single commit runs the same protocol as
  before.
- **Format:** follows `proto_db` 2.0.0rc4 at format 4. Format 5 segments, roots and logs are
  refused with `PBNotSupportedError`.

### Documentation

- A tutorial suite: twelve small programs in `examples/tutorial/`, each with a chapter in
  `docs/tutorial/`, plus "Coming from GemStone/S" and "Coming from Soil". The ERP walk-through
  moved to `docs/tutorial/erp.md`.
- Cluster chapters 13-16 and their programs in `examples/cluster/`.
- `docs/reference.md` covers the cluster API and its timer table. The documentation tests check
  that the chapters quote their programs exactly and that every selector they cite exists.

## 0.1.0 (2026-11-13)

The entries are chronological, and later entries supersede earlier ones (vectors and format
`v2.0.0rc1` became `v2.0.0rc2`; the nesting limit of 511 containers became 1022).

- Repository skeleton: error hierarchy mirroring `proto_db`, test runner, vendored
  conformance vectors (`proto_db` at `v2.0.0rc1`), Python interop venv and week-0 checks.
- Values and the canonical codec: `PBFrozenList`, `PBTuple`, `PBFrozenDict`, `PBMissing`,
  `PBMutableObject` (the handle), `PBAtomPointer`, `PBUnresolvedRef` and `PBLegacyZoneDateTime`;
  `PBCodec` with `canonical:`, `toWire:atomRef:`, `fromWire:resolver:`, `encode:` and `decode:`.
  The bytes are those of `proto_db` at `v2.0.0rc1`; every refusal of the format spec is explicit
  (`PBValidationError` when writing, `PBCorruptionError` when reading, `PBNotSupportedError`
  for what needs a time-zone database or `lib/uuid.st`).
- Time-zone keys are checked against `PBZoneKeys`, a committed list of the IANA tzdata 2026e
  keys (`tools/gen_zone_keys.py`), never against the host's zoneinfo. Instant-form datetimes are
  read and presented in UTC. Format-3 zone-datetime map keys whose conflicts need offsets are
  refused (`PBNotSupportedError`). Lone surrogates and values nested deeper than 511 msgpack
  containers are refused with `PBValidationError`. Duplicate map keys are found in linear time.
- The format-3 key refusal applies only to two keys that could conflict (equal at every other
  position under the order-key rule, so `true`, `1`, `1.0` and `Decimal 1.00` are one item there,
  and datetimes within the 24 h or 48 h offset window). Every string the codec writes
  (zone names, mutable names, reference type names) is checked for lone surrogates. Empty
  containers are charged one msgpack level less, and `canonical:enclosingDepth:` and
  `toWire:atomRef:enclosingDepth:` take the depth of an enclosing record.
- Conformance runners for the value layers: `PBNotation` (`describe:`, `build:`, `describeRaw:`,
  `floatHex:`, `floatFromHex:`) and the vector checks of `tests/conformance`.
- Framing and the type registry: `PBSegmentHeader`, `PBRecordHeader`, `PBRootRecord` and
  `PBAtomEnvelope` (`framing.st`); `PBTypeRegistry`, `PBAtom` and `PBOpaqueAtom`
  (`registry.st`). The built-in alias table now lives in `PBTypeRegistry builtinNames`;
  `PBNotation builtinAliasNames` is removed. `PBCodec` reads a `@ref` with the writer's tag: a
  format-2 built-in name becomes its alias, an application alias the declared name. The
  `framing` vectors and the invalid `record`, `segment` and `root` vectors pass, and so do
  `ref-format2`, `ref-name-of-builtin` and `ref-alias`.
- The read path (plan Task 12): AVL nodes and value boxes (`avl.st`); the collections with
  `proto_db`'s read API (`collections.st`); `PBObject` with the reserved behaviour names of DBObject
  (`records.st`); `PBOpaqueAtom` reads its fields and refuses everything else naming its type;
  the indexes, decoded and kept (`indexes.st`); `PBSpaceRoot` and `PBDatabaseRoot` (`roots.st`);
  `PBObjectSpace`, `PBDatabase`, `PBSnapshot` and `PBHistoryEntry`, read side (`space.st`);
  `PBReferenceError`; `PBNotation describeObject:`, `describeDatabase:` and `dumpSpace:to:`.
  Every built-in type now has its class. The `database`, `legacy_database` and
  `polyglot_database` contents and the invalid `atom` vectors pass; the cluster vectors are
  visible skips (clusters are outside the prototype).
- The transaction, read side (plan Task 13, `transactions.st`): `PBDatabase >> newTransaction`
  snapshots the root record, the `SpaceRoot` and the `DatabaseRoot` once; `PBTransaction` has
  `getRootObject:`, `rootNames`, `getMutable:`, `mutableNames`, `abort`, `isActive`, `database`
  and the test-visible `readSet` and `mutableReadSet`. The first read of a name records its token
  (an atom's pointer, a plain value's exact token, `#absent`) in one immutable `PBTxState` held
  in an `Atom` and replaced with `swap:`. After `abort` every other message is `PBUserError`.
  `PBMutableObject >> get:` reads a cell through a transaction.
- Atom identity as `proto_db` D21 (ruling R13): an atom that is not stored draws its oid (a
  version-4 UUID, `UUID new`) in memory on first need, published by compare-and-swap so two first
  readers agree; a stored atom's oid is its record's. `PBAtom >> =` and `hash` go by oid, so an
  unsaved atom is a map key and a lookup probe like any other (a lookup by it misses where no
  stored key has its oid). `PBKeys isUnsavedProbe:` and the `PBNotSupportedError` for an atom
  without an oid are removed.
- A record that needs itself to be decoded (a map key referring back to it) is
  `PBCorruptionError` naming its pointer, where `proto_db` recurses until Python's
  `RecursionError`: damaged data, or a writer that breaks the save-dependents-first invariant.
  The loads in progress are passed explicitly to the resolver (`_PBLoadResolver`) instead of
  through a resumable exception, which any `on: Exception do:` around a read used to catch,
  answering the handler's value instead of the data.
- Map keys `Float infinity` and its negation (and Decimal infinities) are keys again: their
  order-key payloads are private marker objects, not Symbols (a short Symbol is a String in
  protoST, STATUS D35, so their hash was refused). `proto_db`-written maps, Dictionaries and
  HashDictionaries keyed by infinities are read (`tests/unit/read_cross_kind_keys.st`).
- A transaction's read sets are persistent maps: a first read costs O(log n) instead of
  rebuilding the map.
- The ERP example's record types, `examples/erp/erp_model.st` and `erp_model.py` (`Invoice`,
  `Customer`; `demo.erp.AuditNote` is Python-only). Design spec 10.2 runs: a space `proto_db`
  writes is dumped by protoBaseST exactly as by `proto_db`'s verifier
  (`tests/interop/py_to_st.sh`).
- `proto_db` reads back the deepest attribute protoBaseST writes (509 nested lists) only with a
  raised Python recursion limit: at the default limit its reader raises `RecursionError` from
  about 333 nested lists. `tests/interop/st_deep_to_py.sh` states the workaround in a `NOTE:`
  line naming ask B12 (which the runner now shows under PASS) and fails once `proto_db` reads the
  record at the default limit. `_st_dump.st` also reads versions 2 and 1 of the ERP database.
- New versions (plan Task 15): `PBList new` and `setAt:value:`, `insertAt:value:`, `removeAt:`,
  `appendFirst:`, `appendLast:`, `extend:`, `sliceFrom:to:`, `head:`, `tail:` with `proto_db`'s
  positions (Review Focus 5); `PBDictionary new`, `setAt:value:`, `removeAt:`; `PBSet new`,
  `add:`, `remove:`; `PBObject withAll:`, `with:value:` and `withAll:` on a record. Each answers a
  new atom and leaves the receiver unchanged; values are canonical at once; a collection with an
  index refuses every change (`PBNotSupportedError` naming the indexes). `PBAvl posFromArray:`,
  `posConcat:with:` and `posSlice:from:to:` build `proto_db`'s trees for `extend:` and the slices.
- The save, dependents first (`PBAtom >> _saveInto:` over a storage answering `pushAtom:`): every
  record refers only to records written before it; the record carries the oid drawn in memory;
  the atom records its place (`pointer`, `isSaved`), so it is written once. `PBAtom >>
  _decodedTwin` is `proto_db`'s `_decoded_twin`. Building an atom no longer needs its class to
  be registered; saving it does.
- The class comments of `PBList`, `PBDictionary`, `PBSet` and `PBCountedSet` start with "Every
  message answers a new version; the receiver never changes."
- The save refuses an unregistered class before writing any of its dependents, and two saves of
  one atom that race end the same way whatever the interleaving (one storage: the first pointer
  published; two storages: `PBValidationError`). `extend:` of nothing answers the receiver even
  when the list is indexed, as `proto_db`'s; `extend:` of a String is refused up front. A
  non-Integer slice bound (a Boolean included) is refused, a documented deviation from Python's
  slice rules.
- Operation logs and merges (plan Task 16, `proto_db` `ConcurrentOptimized`, D33): every
  `PBDictionary`, `PBHashDictionary` and `PBSet` version carries `opLog` (a `PBFrozenList` of
  `PBTuple`s `('set' k v)`, `('remove' k)`, `('add' e)`, kept internally as a persistent chain,
  so a mutator logs in O(1)), `logComplete`/`isMergeable` and a `consumed` cell that
  `markConsumed` sets. `rebaseOnto:` replays the net effect (the last intent per key, by order
  key, in order of last occurrence) through the public mutators; a current of another class
  is `PBValidationError`, one with an index `PBNotSupportedError`. A `PBDictionary` logs a
  large value in its stored form, so a replay reuses the `PBValueBox` (`proto_db` D51).
- `PBHashDictionary >> setAt:value:` and `removeAt:` (buckets of `(key, value)` tuples under
  the hash key); `PBSet >> union:`, `intersection:` and `difference:`, `proto_db`'s folds of
  `add:` and `remove:`.
- `PBCountedSet` and `PBRepeatedKeysDictionary` are `ConcurrentOptimized`, as in `proto_db`: a
  new empty one is mergeable and rebases to `current` unchanged (Task 16 review I1).
- `_bucketHash:` on `PBHashDictionary` and `PBHashBuckets` (`proto_db` `_bucket_hash`): lookups
  and writes file entries under it; multi-entry buckets match `proto_db` byte for byte
  (`tests/interop/bucket_collisions_identical.sh`).
- The invalid `log` vectors (framed log files, read by `proto_db` only in its cluster and
  tiered storage) are justified skips of `tests/conformance/cluster.st` (ruling R14); the
  runner prints the `SKIP:` lines of a passing test under its `PASS` line.
- Record field access in a few dispatches (plan Task 16b, ruling R15): every atom class has a
  record shape (`_PBRecordShape`: its `persistedFields` with a shared `PBMapKeyIndex`, its slot
  order, its integer fields), built from its declarations when it is registered or first
  needed and published once. Each record carries a slots Array, built once when the record is
  built or loaded and published once by compare-and-swap. A class that declares `slotFields`
  reads them through accessors with literal slot numbers (`PBPosNode`, `PBKeyNode`,
  `PBCountedKeyNode`, `PBValueBox`; an application subclass of a keyed node class inherits
  the layout, may reorder its `persistedFields` and may add fields, read with `_slotAt:`; the
  AVL writes carry such a field, present or absent, into every copy of a node); a subclass
  whose layout cannot hold, or whose `persistedFields` name a field twice, is refused when it
  is registered. Positional trees are not subclassable, as `proto_db`'s `PosNode`: their writes
  build `PBPosNode` only, and a `PBPosNode` subclass is refused when it is registered, built
  or given to a positional operation. `tests/unit/record_slots.st` holds every
  literal to `slotFields` for every registered class. Integer fields are checked once per
  record (an optional one may be absent); the AVL writes, which compute them, are not checked
  again. A loaded record in persisted order shares its class's keys and index (the decoder
  builds no index for it). The walks check each child with one send, `check:` installs one
  handler per tree, and the index and root checks of `PBAvl` use no blocks. The bytes, `=`,
  `hash` and the save are unchanged. `bench/run_avl.sh` measures the AVL workload against
  `proto_db`, interleaved, for any binary and source tree.
- The file storage's write side (plan Task 17, `store.st`): `PBFileStorage >> save:`,
  `pushAtom:` (into `PBSegmentWriter`, the segment the storage owns: a fresh UUID4 name,
  `#create #exclusive`, header and directory synced), `flushSegment`, `currentSegment`,
  `tryLockRoot` and `unlockRoot` (the OS lock on `space.lock`, `proto_db`'s `root_lock`),
  `replaceRoot:` (lock held, segment synced, SpaceRoot pointer checked, epoch + 1, cluster
  refusal, `space.root.tmp` synced, renamed, directory synced), `isCluster`, `isFailed` and
  `newSegmentId`. A file-system failure leaves the storage failed for writes, as `proto_db`'s.
  The unit tests that saved into the `SegmentSink` double now save into `PBFileStorage`, and
  `tests/unit/_sink.st` is gone. `tests/interop/st_write_to_py.sh` runs `proto_db`'s verifier on
  spaces protoST wrote, commits from each side on top of the other, and checks the root lock
  both ways; `compare_dumps.py --exact` compares dumps without the AuditNote normalisation.
- File storage write side, review fix round 1: one storage state (an Atom changed by
  compare-and-swap: idle, writing, close requested, closed), so `close` during a write is
  completed by that write and never releases the root lock under a publish, and `unlockRoot`
  during a write is refused; segment rollover as `proto_db` (`path:segmentMaxBytes:`, 256 MiB by
  default), with every segment written since its last sync synced before a root is published;
  the epoch of a publish is documented as the start epoch plus one. New tests:
  `store_close_race.st`, `store_crash_states.st`, `store_segment_rollover.st`, the seams of
  `tests/unit/_seams.st`, `tests/interop/crash_states_to_py.sh`, and the reverse lock
  exclusion (protoST holds, `proto_db` times out) in `st_write_to_py.sh`.
- `proto_db` at `v2.0.0rc2` (plan Task 17b, ruling R18; ask B12 resolved): a value nests at most
  `MAX_VALUE_DEPTH` = 1022 msgpack containers (`PBCodec maxValueDepth`), counted from the value
  as the format spec counts it (an empty container counts like any other; map keys are on the
  paths), and a record therefore at most 1024. Depth 1022 round-trips; 1023 is
  `PBValidationError` when written, naming the field, attribute or collection element, key or
  value, and `PBCorruptionError` when read. This replaces the 511-container cut (509 inside a
  record, ruling R12), which a conforming reader may no longer apply;
  `canonical:enclosingDepth:` and `toWire:atomRef:enclosingDepth:` are removed, and
  `canonical:for:`, `toWire:atomRef:for:`, `valueDepth:` and
  `check:wrapping:holder:wrapper:` are added. `PBSet` refuses an element past 1020 and
  `PBHashDictionary` a key or value past 1018, when the mutator is called. The codec's walks,
  and the order keys, hash keys, tuple comparison and map-key checks, use explicit stacks: a
  recursion through `do:` or `collect:` stops at about 1,000 levels in protoST. Needs protoST's
  MessagePack at 1024 levels (protoIO `e952077`, protoST `b412b38`).
- The conformance vectors are those of `v2.0.0rc2` (digest `6e913bcb…dfbf4`): the
  `values_depth` section (`tests/conformance/values_depth.st`), seven `value-depth-over-*`
  invalid vectors, and the regenerated database vector. The interop venv holds `proto_db`
  `v2.0.0rc2` with msgpack 1.2.4; `env.sh` fails when the venv holds another commit. The
  recursion-limit workaround of `st_deep_to_py.sh` and its `NOTE:` line are gone; the deep
  cross tests run at 1022 both ways and check the refusals of 1023 both ways.
- Transactions write side and the publisher (plan Task 18): `PBObjectSpace >> newDatabase:`
  (version 0, empty objects and mutables, a 16-byte random origin, `committedAt` now in UTC);
  `PBTransaction >> setRootObject:value:`, `setRootObject:value:replace:` (a `__` name is
  `PBValidationError`), `removeRootObject:`, `newMutable:value:`, `setMutable:value:` and
  `removeMutable:` with the D35 rules, the factories `newList`, `newDictionary`,
  `newHashDictionary`, `newSet`, `newCountedSet` and `newObject:`, `commit` (a commit with no
  writes publishes nothing; a failed commit aborts) and the write side of `abort`;
  `PBDatabase >> newTransactionDo:`; `PBMutableObject >> set:value:`. A written value passes
  `PBCodec canonical:for:` with the holder `Root 'name'` or `Mutable 'name'`. The writes and the
  sets of a transaction are persistent maps (`_PBWriteMap`, O(log n) per write), like its read
  sets. `PBPublisher` (`publisher.st`), one actor per space, runs design spec 7.3: the root lock
  retried from 1 ms doubling to 50 ms until `lockTimeout` (`PBTimeoutError`), validation against
  the root read under the lock (`PBConflictError`), the merge of blind writes (`rebaseOnto:`)
  or last writer wins, save and sync, publish with that root's epoch plus one, consumed marks
  (D33), and the outcome of a failed publish decided by reading
  `space.root` again (`PBOutcomeUnknownError` when it cannot be read). `PBObjectSpace >> close`
  closes the storage through the publisher, between commits. `PBSpaceRoot databases:`,
  `PBDatabaseRoot objects:mutables:version:committedAt:origin:previous:` and `committedAfter:`.
  New tests: `tx_commit_basic`, `tx_conflict_read`, `tx_blind_merge`, `tx_replace`,
  `tx_mutables`, `tx_after_end`, `tx_refusals`, `tx_outcome`, `tx_new_database`, and
  `tests/interop/st_commit_to_py.sh` (`proto_db` verifies and reads the publisher's records,
  whose fields are in `proto_db`'s order, and blind merges compose across the two languages).
- Task 18 review fix round 1:
  - **The publisher never waits** (ruling R19, review C1). An attempt that finds the root lock
    held answers `false` at once, and the committing caller owns the backoff
    (`PBObjectSpace >> _untilPublished:`, used by `commit` and `newDatabase:`). Before, a
    publisher waiting in its backoff inside a helping worker made other commits fail with
    protoST's `deadlock:` Error and lose their writes. New test: `tx_lock_contention.st`.
  - **Written atoms are saved before the root lock**, once, as `proto_db`'s `_commit` does.
  - **`newTransactionDo:` commits on a non-local return** (`^`), as Python's `return` inside
    `with` does.
  - **Origin.** A new database's origin is the bytes of a version-4 UUID (`UUID new`), as
    `proto_db`'s `uuid4().bytes`.
  - **Python's repr in messages.** Error texts quote names as Python's `repr` does
    (`PBCodec repr:`): the `Root`, `Mutable`, `Field` and `Attribute` holders, and the
    database messages.
  - **Unused state removed.** The space's last-known root had no reader in the spec or in
    `proto_db` outside a cluster.
  - **Comments.** The `replaceRoot:` comment and the README state the epoch rule the
    publisher follows.
  - **Interop.** New test `tests/interop/st_py_interleaved.sh`: a Python commit between a
    protoST transaction's start and its commit, and the reverse, give a conflict for the read
    root and a merge for the blind write.
- Task 18 review fix round 2 (ruling R20, review N1):
  - **`newTransactionDo:` aborts on any exception that ends the block**, as `proto_db`'s
    `__exit__`. Before, only an `Error` aborted, so a `Warning` or `Notification` ended by an
    enclosing handler (`return:`, falling off) committed the block's partial writes. The block
    now asks the enclosing handlers with `Exception>>outer` (protoST 58f1834): a resumption
    goes on from the signal and the block may still commit; an exception they end unwinds the
    block and aborts. An `Error`, or an exception that is not resumable, aborts at once and is
    passed. A `^` commits, also after a resumed exception. New test: `tx_do_exceptions.st`.
- Task 18 review fix round 3 (ruling R20b, re-review N3):
  - **A resumed `Error` no longer discards the block's writes.** Round 2 aborted at once on any
    `Error`, so a resumable one (`ZeroDivide`) that an enclosing handler resumed left the block
    running on an aborted transaction. Its writes were lost, or its next transaction message
    signalled `PBUserError`. Now the transaction is aborted exactly when an exception unwinds
    the block: a resumable `Error` goes through `outer` like any resumable exception. Only an
    exception that is not resumable aborts at once and is passed. `tx_do_exceptions.st` checks
    a resumed `ZeroDivide` (committed with its write), one the handler returns from (aborted)
    and a plain `Error` (aborted).
- `PBDatabase >> run:`, `run:retries:` and `run:retries:backoff:` with `proto_db`'s bounded
  exponential backoff with jitter (plan Task 19; `PBDatabase class >> backoffFor:low:high:random:`).
  Retries only `PBConflictError`; `PBOutcomeUnknownError` and every other error abort and propagate.
  New tests: `run_retries.st`, `run_backoff_bounds.st`, `run_no_retry.st`. A conflict-free wait is clamped to `high`; `backoff` is any two-element sequenceable collection.
- Round trip and write-side proofs (plan Task 20; tests only, no change to the library):
  - `tests/interop/st_to_py.sh`: protoST writes the shapes of spec 10.2 (three versions, every
    collection it can write, records, a mutable cell, the integer boundaries and the boxing
    threshold by code points) and `proto_db`'s verifier accepts them with an identical dump; a
    `proto_db` reader asserts the boundary keys and which strings are boxed. The helper is
    `_st_write_shapes.st`, because `_st_write_space.st` already serves the file storage tests.
  - `tests/interop/st_random_ops.sh`: seeded random operations on `PBList`, `PBDictionary`,
    `PBHashDictionary` and `PBSet` over 20 commits, `PBAvl check:` and a model comparison after
    each, then `proto_db`'s verifier over the whole space. `PBCountedSet` joined them in plan
    Task 22; `PBRepeatedKeysDictionary` writes are a non-goal of the prototype.
  - `tests/conformance/polyglot_rewrite.st`: rewriting the record that references the opaque
    atoms keeps them byte for byte at their original pointers; the commit writes no record of
    their types.
  - `tests/interop/lock_timeout.sh` with `hold_lock.py`: a protoST commit with a 50 ms
    `lockTimeout` while `proto_db` holds the lock ends in `PBTimeoutError`; with the lock
    released and 30000 ms it commits.
- The concurrency table of spec 10.4 (plan Task 21; tests only, no change to the library): the
  13 rows in `tests/interop/concurrency_cases.json`, plus row 7 with its roles swapped so that
  an unlogged remove is observable, in a neutral step vocabulary with `proto_db`'s recorded
  outcomes and final contents. Only the indexed-root case may record a refusal, and only
  `PBNotSupportedError`; both runners check it. `tests/interop/concurrency.sh` runs each row
  three times, ordered as plan call C12 (start A, start B, commit B, commit A): both transactions
  in `proto_db` (`py_case.py both`, which must give the recorded reference), protoST as A with
  `proto_db` as B, and `proto_db` as A with protoST as B (`_st_case.st`), and each language reads
  the other's final space. `tests/unit/concurrency_actors.st` runs the same table with two
  protoST actors driven step by step through Futures. Every row gives `proto_db`'s outcome, except
  the blind write onto an indexed root, where protoBaseST's documented `PBNotSupportedError`
  (spec 7.4) is asserted in place of `proto_db`'s merge.
- `PBCountedSet` writes and the D26 counter-transform merge (plan Task 22; `proto_db`
  `v2.0.0rc2` `proto_db/collections/sets.py`, `CountedSet`): `add:` and `remove:` (one
  occurrence; an absent element answers a new version with the same content) keep `count` and
  `totalCount`, file `(element, count)` entries in bucket tuples as `proto_db` does, and refuse at
  `add:` an element whose entry would nest past `MAX_VALUE_DEPTH` (wrapping 4, 1018 at most).
  Each call logs `('add' e)` or `('remove' e)`; `rebaseOnto:` composes the log per element into
  one counter transform `(removes, adds)` (`counter_net_effect`), applies it as
  `max(c - removes, 0) + adds` and logs it as `('transform' e removes adds)`, so concurrent
  increments are all kept and a rebased version rebases again. `PBIndexedCollection` gains
  `_withChanges:log:complete:` (a new version with any persisted fields changed). Tests:
  `tests/unit/counted_set_ops.st`, `tests/unit/rebase_counted_set.st`, the concurrency row
  `counted-set-blind-adds` (outcome generated by `proto_db`), and `PBCountedSet` in
  `tests/interop/_st_write_shapes.st` (with a blind merge read back by `proto_db`) and
  `tests/interop/_st_random_ops.st`.
- Task 22 review fix round 1: `_withChanges:log:complete:` refuses a field the class does not
  persist (`PBUserError` naming the fields), so a misspelled field is never dropped; the
  last-occurrence grouping of the net ops is one helper (`_PBOpLog orderKeysOf:` and
  `lastOccurrencesOf:do:`) shared by `PBIndexedCollection` and `PBCountedSet`; the concurrency
  table gains 12 counted set cases (`cs-*`: clamping, concurrent removes, replace, a
  read-modify-write conflict, mixed numbers, an absent root), with outcomes generated by
  `proto_db`, through one generic step `['counted set ops', r, blind|read|replace, op, e, ...]`
  that replaces `counted set add`; design spec 7.2 lists `proto_db`'s counted set log entries.
- Documentation (plan Task 24): the README is rewritten as the entry point of a proposal prototype
  (what it is, status, the two prominent boxes "Every collection message answers a new version"
  with the three Pharo clashes, and "`PBList` positions are zero-based", a quick start, the API
  mapping of design spec 5, how to run the tests). New: `docs/tutorial.md` (a guided ERP with the
  reasoning at each step), `docs/reference.md` (every public class and message), `docs/deviations.md`
  (every refusal and divergence, including the shapes protoBaseST cannot write), `docs/not-done.md`
  (the non-goals, the cuts and what was not proven) and `docs/decisions.md` (the maintainer's
  decisions, the planner's calls C1-C19 and every execution ruling, each with its cost). The
  detailed notes the old README carried moved to the reference and the deviations. New tests:
  `tests/docs/tutorial_snippets.st` runs every Smalltalk block of the tutorial in one session and
  asserts its `=> value` lines, `tests/docs/readme_quickstart.st` does the same for the README,
  and `tests/docs/tutorial_sync.sh` fails when a documented block is not in its test.
