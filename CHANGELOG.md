# Changelog

## Unreleased

### The semantic layer, read side (rc6 parity, phase 3)

protoBaseST is gaining `proto_db` v2.0.0rc6's semantic read layer. Every answer is checked against the answers rc6
gives over its own corpus, recorded and replayed in one run.

- **Exact Decimal arithmetic** (`PBDecimalMath`, `src/protobase/decimalmath.st`, decision P3-1): `+`, `-` and
  `*` in rc6's exact context, `/` at 28 digits rounded half even in rc6's division context, and the rounding
  into Python's default context (`fixed:`, `negated:`), with Integer coefficients only. A trapped condition
  signals `PBDecimalTrap` with Python's exception class (`kind`) and text. `PBExpressionText _negated:` now
  rounds through `PBDecimalMath negated:`, the one copy of that rounding, so a negated literal above Emax
  traps as in Python. `tests/unit/decimal_math.st` checks 2624 cases recorded from Python
  (`tests/conformance/vectors-decimal/`): 124 hand-picked, sums of a million digits among them, and 500 per
  operation from the seed 20261220. Two limits (decision P3-10): an infinite, NaN or Float
  operand, or a decimal outside the range Python constructs, is `PBValidationError` (rc6's evaluator refuses them first), and an exact sum whose aligned
  coefficient would exceed 2,000,000 digits is `PBNotSupportedError`, where rc6 answers up to its memory (a `sum`
  over one stored `1E+2000000` reaches it; both in `docs/deviations.md`).
- **Expression evaluation** (`PBExpressionEvaluator`, `PBExpressionReader`, `PBKinds`,
  `src/protobase/evaluate.st`): rc6's normative evaluation of a tree on one element, with cells and catalogued
  defaults read through a reader: exact arithmetic over Integers and Decimals (`/` at 28 digits; a zero divisor
  is "division by zero in '/'", never an infinity), D28's comparisons (false across kinds), two-valued logic,
  paths through handles and version-bound references, `via` and bare roots (each member once, entry records
  unwrapped), the five aggregates, and absent, unknown and no value as rc6 propagates them; the agent-query rule
  that refuses a comparison across kinds; `foldTerms:values:`, `describeOperand:`, `PBKinds kindOf:` and
  `inKind:value:`. `tests/conformance/rc6_expressions.st` passes the 119 expression vectors of the rc6 manifest
  (section `expressions`); `tests/unit/expression_evaluate.st` ports rc6's 31 evaluation tests.
- **Computed attributes are evaluated when read, element-local ones first** (decision P2-15 narrowed): a
  `PBComputedDescriptor` whose expression reads only its record's own fields answers its value through a view and
  through `PBResolution` (`PBResolved >> value`), an attribute the record does not hold read through the registry's
  definitions as rc6's `RegistryReader.default` reads it, a cycle refused with rc6's text. One that navigates a
  role, and an Aggregate, keep P2-15's refusal until Task 12b. `erp_crm`'s `label`, which reads `expected`, now
  answers rc6's text: the method-answer vectors gain 13 `erp_crm` cases (101 cases, re-pinned).
- **Expression evaluation, fix round 1**: an aggregate fold no longer marks a member its `where` excludes with
  the Symbol `#skip`, which protoST makes identical to the String `'skip'`: a term `'skip'` was dropped from
  `min`, `max`, `count` and `sum`. The computed vectors (`tests/conformance/vectors-computed/`, 26 cases recorded
  from rc6 by `tests/interop/py_rc6_computed_vectors.py` and pinned by `fetch_computed_vectors.sh`) hold those
  folds and the computed reads `tests/unit/descriptor_resolution.st` compares. `rc6_python_computed.sh` also
  compares the fixtures' catalog items with rc6's and reads `python_expected` under the registry of the
  database `examples/model/build_python_rule.py` builds, whose stored catalog item matches the Smalltalk version.
- **`PBResolution undeclared` is an object of its own** (`PBUndeclared default`, fix round 2), no longer the
  Symbol `#undeclared`, which protoST makes identical to the String `'undeclared'`: a Field declared with that
  text as its default was taken for a Field without one. The computed vectors gain the catalog items of the
  mirror modules, which `tests/unit/descriptor_resolution.st`'s declarations equal (28 cases).
- **A computed value defined in Python has a Smalltalk spelling** (S3-P, decision P3-11):
  `PBComputedDescriptor named: aName languages: #('python') with: options` states rc6's catalog item (`languages
  ['python']`, no expression); reading it is `PBNotSupportedError` "The computed attribute '<name>' of '<type>' is
  defined in Python; protoBaseST does not evaluate Python" (P3-4). `examples/model/_erp_python_rule.st` uses it,
  and the corpus harnesses compare the module `erp_python_rule` with rc6's (`rc6_corpus_modules.tsv`).
  `tests/interop/rc6_python_computed.sh` reads rc6's three fixtures of such values from a space rc6 builds and
  checks the refusal, directly and through an expression that reaches the value.
- **The catalog model, the composition and the canonical form** (`PBCatalogModel`, `src/protobase/catalogmodel.st`;
  `PBComposition`, `src/protobase/compose.st`; plan Task 8): `fromAtoms:` reads a version's stored catalog as rc6's
  `from_atoms` does and then makes `check_model` (`check:`), refusing a malformed catalog as `PBCorruptionError`
  "The stored semantic catalog is malformed: ..."; `canonicalBytes:` writes rc6's canonical form byte for byte
  (`tests/conformance/rc6_canonical.st`: the canonical vectors of `catalog_database`, `uml` and `keys_lifecycles`,
  from a model, from the stored catalog and from a composition); `composeModules:` and `compose:` compose Module
  items as `compose_modules` and `compose` do, with rc6's refusal texts; `describe:in:` and its peers read a
  composed model. `tests/unit/catalog_model.st` replays every call rc6's own tests make into the composition
  while they run (`tests/conformance/vectors-compose/`, recorded by `tests/interop/py_rc6_compose_vectors.py`
  with `fetch_compose_vectors.sh`); `tests/interop/rc6_compose_describe.sh` answers every `describe` of the
  semantic corpus with `PBComposition describe:in:` over `PBCatalogModel fromAtoms:`, the session's own keys
  (notes, conflicts, migrations, reports and the key level) left out and counted. `PBNotation dataTypesOfCatalog:`
  now reads the catalog through `PBCatalogModel fromCatalog:`, so a catalog `check_model` refuses gives no data
  type, as in `proto_db` (`_isReadableCatalog:` is removed). A composed item, the model and `describe:in:`'s
  answer keep rc6's key order: they are `PBItemMap`s (`src/protobase/itemmap.st`, a Dictionary that keeps the
  order its keys were first put in through every enumerating selector), and so are the catalog items the
  declarations build (a descriptor's `element`, `PBInvariant element:`, `PBIntent element`, in the order of rc6's
  `element()`); a redefinition is folded in the order it states its fields, and `check:` walks each map in its
  order, a plain Dictionary's being code-point order (decision P3-12). `PBResolution includes:in:registry:after:` (a view's
  `inherited includes:`) now computes the value it finds, as rc6's `_super` walk does, so a computed attribute
  whose evaluation is refused (a cycle) answers false, and one this port cannot evaluate (a Python-defined
  computed, or an evaluation not implemented yet: `PBNotSupportedError`) answers true, as rc6 finds it.
- **`PBSemanticJson`** (`src/protobase/semjson.st`): `toJson:` answers the JSON forms of rc6's agent interface
  and of the recorder (a Decimal's text with its exponent, ISO 8601 dates and times, `{cell}`, `{bytes}`,
  `{unknown}`, `{no_value}`, `{record}`, `{collection, count}`, a version-bound role, an entity version's row),
  and `writeJson:on:` writes them, at any depth. A datetime in an IANA zone is refused (`docs/deviations.md`).
- **The strict comparator** (`tests/interop/compare_semantic.py --strict`): `1` is not `1.0`, arrays keep their
  order, no key is dropped or added, `explain` and `terms` of a query answer by presence only, refusal classes
  one to one through `src/protobase/errors.st` and refusal texts exactly or through narrow mapped rows (decision
  P3-5). `tests/interop/compare_semantic_selftest.sh` proves each loose comparison fails.
- **The replay driver** (`tests/interop/rc6_semantic_replay.sh`): records the corpus, replays the selected call
  kinds (`--kind`, `--space`, `--no-aggregate`, `--keys`), counts the Q4 and pending-writes hold-outs, and fails
  on a kind protoBaseST does not answer yet.
- **The model track asks for a description object** (decision P3-3): chapters M0 to M2 and their programs read
  `(view describe: X) attributeNamed: 'name'` instead of walking Python's dictionary, and M1 introduces the
  object and its data form, `asDictionary`. The programs still skip until the read layer exists. Decisions
  P3-1 to P3-4 record Decimal arithmetic in protoBaseST, the refusal of `describe:` for an unknown name, the
  description object and the refusal of computed values defined in Python.
- **Documentation guards**: `tests/docs/model_glossary_order.sh` reads prose inside blockquotes and list items
  (a term wrapped there is found) and leaves code alone wherever it is fenced or inlined;
  `tests/docs/tutorial_chapters_sync.sh` asks Smalltalk guard lines of `.st` programs only. Both take a
  repository root, and `tests/docs/guard_selftests.sh` proves each case.
- **Model track, chapters M3 and M4 drafted**: relations and roles (both ends of one link, a link that carries
  facts, a link without a cell of its own, an identified relationship with one, two quotes whose recipient is
  kept as it was) and what is computed (a value worked out when read, a sum the database keeps, exact
  decimals and division at 28 digits, a value written in Python described and refused). Their eight programs
  skip until the read layer exists; every figure they check was computed by rc6 on the database they read,
  and every decimal is checked by its printed digits. The ERP builder `examples/model/build_erp.py` installs
  `erp_pricing` and writes a price agreement and deal 4's two quotes; `examples/model/build_python_rule.py`
  writes the small database of M4's Python-only value (decision P3-7). The query spelling's aggregate is
  rc6's one operation and its term, `PBAggregate` (decision P3-6, amending S3-Q). `tests/docs/reference_selectors.sh`
  now reads the model track's chapters (keyword selectors checked; a unary span must be defined, pending or a
  name of the model's programs and modules) and accepts the phase-3 plan's task numbers, lettered ones
  included, in `tests/docs/pending_selectors.tsv`, which lists the read API the chapters cite.
- **Model track, chapters M5 and M6 drafted**: asking well (where, isIn:, order and limit, a count, figures per
  group with the group values nil, no value and unknown told apart, a group with no figure, refusals before
  reading, the `undeclared_value` warning, the caveats `skipped_unknown` and `valid_time_unrestricted`,
  `orderBy: #aggregate` against a path) and history (versions, as-of reads, a version reference read again,
  definitions as of a version, a rename read through at read time, a series with `since:` and its
  `definition_changed` caveat, `validAt:` on a query and on a view, `lineageOf:`). Their eight programs skip until
  the read layer exists; every figure they check was computed by rc6 on the database they read. The ERP builder
  adds the gadget's two price agreements, one succeeding the other, and the rename of a product's `sku` to `code`,
  with no new commit (decision P3-8). The glossary teaches caveat in M5 and migration, valid time and lineage in
  M6; `tests/docs/pending_selectors.tsv` lists the selectors the chapters cite. Decision P3-9, following rc6,
  refines S3-A (an entity version's `record` is the record as read, and a name a rename left answers) and adds
  S3-L (`lineageOf:` answers `PBLineageMember` objects, whose `asDictionary` is rc6's data form); both are listed
  for the spelling gate.
- **Statements as of a version** (`PBStatements`, `src/protobase/statements.st`): a version's statements read from
  its `__semanticStatements` root (`itemsIn:`, with rc6's corruption checks), the statements in force, the
  qualified views (`applicable:qualifiers:`, `view:qualifiers:codeModel:`: notes, conflicts, hidden labels) and the
  composition of statements over a code model (`compose:into:`): data extensions and data types as data modules
  (refused with the new `PBDataLayerRefusal`), then definitions, labels, defined concepts, rule levels and every
  migration rc6 composes. A statement value that refers to a Migration record is read as its item
  (`PBCatalogItems recordItem:path:`, `PBCatalogModel checkMigrationItem:`). `tests/unit/statements_read.st`
  replays the 804 calls rc6's own tests make into these functions, and protoBaseST's own cases in rc6's test
  style (`tests/interop/rc6_statement_cases.py`: hidden labels, every migration operation and branch of tighten)
  (`tests/conformance/vectors-statements/`, recorded by the statements set of `tests/interop/py_rc6_compose_vectors.py`), `tests/conformance/rc6_canonical.st`
  reaches the `statements`, `promote_note` and `data_extensions` canonical vectors byte for byte, and
  `tests/unit/semantic_as_of.st` reads notes and conflicts at two versions of every corpus database whose
  statements change them. No statement cache: each read decodes the version's root again (decision P3-13).
- **Migrations at read time** (`PBMigrations`, `PBConversionReader`, `src/protobase/migrations.st`): a record is
  converted to the shape its type's migrations declare when it is read (rename, change_type, attribute_to_role,
  relation_to_relationship, promote_note; relax, tighten and reclassify convert nothing), answering the same record
  when none applies; the migration statements of a version (`storedIn:`), those about a type and describe's
  `migrations` list (`describedMigrationsOf:in:migrationItems:`), retired elements and the subject's type. The
  selectors convert whole records, not fields (decision P3-14). `tests/unit/migrations_read.st` replays the 455
  calls rc6's own tests and protoBaseST's own cases (every refusal of a conversion, records with parents and a legacy
  field) make into these functions (`tests/conformance/vectors-migrations/`, recorded by the migrations set of
  `tests/interop/py_rc6_compose_vectors.py`, with deterministic UUIDs); the rc6 tests whose assertions are session
  reads, queries or writes are routed to the tasks that own them,
  `tests/conformance/rc6_migrations_read.st` reaches the `migrations` canonical vector and its conversion cases,
  and `tests/unit/semantic_as_of.st` compares describe's migrations across the chapter-11 database's versions.
- **The loading rule and the semantic session's data form** (`PBSemanticStore`, `src/protobase/semstore.st`;
  `PBSemanticSession`, `src/protobase/semsession.st`; `aSnapshot semanticSession`): a version's stored catalog is
  verified as rc6's `verified_model` verifies it (its expressions, the composition of its modules, its code layer
  and its statements in force, the listed modules against its module set, each module's stored item against the
  code in this image with D87's strength rules and R263's refusal), at the session's first read, never when the
  session is made (F27). The session answers `catalog`, `describe:` and `describe:qualifiers:` (with `migrations`,
  `key_level`, `reports`, `write_reports` and `not_computed`), `statementView:`, `verifiedQueriesOf:`,
  `listEntities` and `listEntities:`, `version`, `reports` and `writeReports`. `tests/unit/semantic_loading.st`
  replays the 130 calls rc6's own tests make into them while they run, child processes included
  (`tests/conformance/vectors-store/`, the store set of `tests/interop/py_rc6_compose_vectors.py`, decision P3-17),
  and checks F27 and the retire row over the corpus; `rc6_semantic_replay.sh` answers the kinds describe,
  describe_qualified, list_entities, catalog, version and verified_queries, and every one of the 1996 such corpus
  calls outside the gate-Q4 hold-outs compares equal. The 53 hold-outs of these kinds (62 of all kinds) are listed in
  `docs/not-done.md`, and the replay fails when they differ from the list or from `counts.json`.
- **Verified catalog models are kept in the space** (decision P3-18, amending P3-13): a model verified once is
  answered again for every version with the same catalog record, statements root, module directory and module list,
  as rc6's `_VERIFIED` answers it; a refusal is never kept (`tests/unit/semantic_verified_memo.st`). The chapter-14
  replay goes from 99.0 s to 72.4 s (`perf stat -r 3`). The corpus replay runs as five tests
  (`tests/interop/rc6_semantic_replay_part1.sh` to `part5.sh`, `rc6_semantic_replay.sh --part i/5`), each under the
  runner's 600 s, and `RC6_CORPUS` (a developer shortcut) is refused unless the corpus is a recording of today's
  recorder.
- **`listEntities:` folds case as Python's `str.casefold`** (`PBCaseFolding`, `src/protobase/casefolding.st`,
  generated by `tools/gen_case_folding.py` with the rc6 venv's Python: 1557 code points of Unicode 16.0.0, pinned by
  count and SHA-256; `tests/unit/case_folding.st`, `tests/unit/case_folding_generated.sh`): Greek, Cyrillic, Latin
  Extended and the foldings longer than one code point match as in rc6.
- **`PBSemanticSession on:` refuses as rc6 refuses** a database or a space, with rc6's text; a transaction is
  `PBNotSupportedError` (phase 5). Thirteen checklist rows whose assertions are transaction and binding behaviour are
  routed to phase 5 instead of ported.
- **The corpus recorder sweeps model spaces with their modules importable** (decision P3-16): the `python_rule`
  space was recorded as refused by rc6 for want of `erp_python_rule` in the sweeping process; the corpus counts are
  re-pinned (2279 calls, 82 refusals, 62 Q4 hold-outs).
- **Entity versions** (`src/protobase/entities.st`, plan Task 12a, decision P3-19): `PBEntityReader on:
  aSemanticSession` answers `versionAt:` (the cell's record converted by the migrations in force),
  `attribute:of:` in rc6's order (a retired name refused naming its migration, an alias read as its element, a
  defined or data-declared concept evaluated from its expression, a field read through the registry with its
  default, `nil` for a field with none, UNKNOWN and NO_VALUE as themselves), `notes:` and `notesUsage:`;
  `PBSchema` reads the composed catalog. A record of a type of the catalog is resolved with rc6's implicit
  parents: its type name, or a data type's name and supertypes (D110), after its persisted parents
  (`PBResolution resolve:in:registry:implicit:`, `linearize:registry:implicit:`). `PBEntityRecord` is the
  generic record class of a type with no class here: a conversion of a stored record of such a type answers one
  (`PBOpaqueAtom >> _pbMigratedWithState:` no longer refuses), and `PBMigrations` reads a stored record's
  fields through the protocol every atom answers. Reading an intent off a version, and navigating a role, are
  `PBNotSupportedError` until Tasks 19 and 12b (`docs/deviations.md`). `tests/unit/entity_read_fields.st`
  replays the 34 entity reads rc6's own tests make (recorded by `tests/interop/py_rc6_entity_reads.py`, pinned)
  and ports the in-memory rows of `test_semantic_classes.py`; `tests/interop/rc6_corpus_implicit_parents.sh`
  compares the implicit parents of every entity record of the corpus with rc6's, and guards P2-2 on the
  databases that list `library_model`; `semantic_as_of.st` reads one cell at two versions whose definitions
  differ; `rc6_python_computed.sh` reads deal 1 of the Python-rule database as an entity version.
- **Entity versions navigate their roles; computed attributes and aggregates are evaluated** (plan Task 12b,
  decision P3-20, which supersedes P2-15): `PBEntityReader navigate:from:` ports rc6's `Operations.navigate`: a
  one end answers the version its stored value designates (`versionOf:`: a handle's current version, a
  version-bound reference's bound version, `isBound`, converted without notes, a relationship atom's version, or
  nil), a many end a `PBMembers` in the stored collection's traversal order (`size`, `do:`, `first`, `at:` on an
  ordered end only, 1-based, refused with rc6's `PBValidationError` texts (decision P3-21), `includes:` by identity, `collect:`, `allSatisfy:`, `asArray`), the members of a
  maintained-key end's entry records; `attribute:of:` navigates a role; `PBEntityVersion >> cell`. A one end bound
  by lineage was `PBNotSupportedError` until Task 13. Every computed attribute and aggregate is now evaluated when
  read, its cells read through a `PBReadContext` (`src/protobase/resolution.st`): the session's snapshot for an
  entity version, the view's reader for an object view; a Computed defined in Python stays refused (P3-4). The
  kind of a catalog expression is now inferred from its stored tree too (`PBSchema termKind:type:` took only
  Arrays, so a maintained aggregate created as the Integer 0 read as 0 where rc6 reads the Decimal 0).
  `PBSemanticJson` writes `PBMembers` as `{"members", "ordered"}`. `tests/unit/entity_read_roles.st` replays 29
  role reads of 5 rc6 tests (a second pinned set of `py_rc6_entity_reads.py`, which now records `navigate` and
  addresses a read by its path of roles) and checks what those tests assert on the stored atoms, entries and
  aggregates, and the model track's bound references, cells and members over `build_erp.py`'s database;
  `entity_read_fields.st` now compares 36 reads, the two role reads Task 12a held out included;
  `descriptor_resolution.st` compares every computed vector with rc6's answer; `rc6_corpus_resolution.sh` compares
  every computed value of the corpus (rule `PYTHON_COMPUTED` replaces `COMPUTED`) and reuses a corpus named by
  `RC6_CORPUS`.
- **Valid time and lineage are read** (plan Task 13, D108, D109, D111; decision P3-22): `PBSemanticSession >>
  validAt:` answers a new session at a date (a `CalendarDate` or a `DateTime`; anything else is refused with rc6's
  text), the receiver unchanged and the verified model shared. A one end bound by lineage, which Task 12b refused,
  now follows the member of the lineage that holds at the session's date, or now without one (rc6's
  `resolve_lineage`; two members holding are refused naming them), through navigation and through an expression's
  path step. At a date, a many end's `PBMembers` gives only the members whose period holds (`size`, `do:`, `at:`
  and `includes:` follow them; `collection` stays the stored one). `lineageOf:` lists a lineage in the order of
  its periods. `src/protobase/validtime.st` holds `PBPeriods` (rc6's `period_holds`, `_bounds`, `_now`,
  `Periods`) and `PBLineage`. `tests/unit/entity_read_roles.st` replays 80 reads of 12 rc6 lineage, valid-time and
  identity tests (a third pinned set of `py_rc6_entity_reads.py`, set `lineage`, which records sessions at a date
  and `lineage`, `size`, `includes`, `collection_count` and `valid_at`); `tests/unit/valid_time_read.st` compares
  members, positions and lineages at dates over `build_erp.py`'s database and an ordered end with periods, against
  rc6's answers recorded by `tests/interop/py_rc6_valid_time.py`; the semantic replay answers the corpus's
  `lineage` calls.
- **Semantic queries: origins, filters, projection, order and limit** (plan Task 14a; decision P3-23):
  `PBSemanticSession >> query:` and `query:members:` answer rc6's `SemanticSession.query` through
  `PBSemanticQueryEngine` (`src/protobase/semquery.st`): `check:` is rc6's `check_query`; the origins `root`,
  `cell`, `via` and `extent` (D79); `where` (over a stored end, the conjuncts rc6 plans go to `PBQuery` and its
  indexes, so `explain` names the indexes read), `of_type`, `order_by` (stable, a member lacking the term last),
  `limit` and `select`; the answer `{rows, explain, version, query, terms}`, the `valid_time_unrestricted` caveat
  and `members`. A query's own `valid_at` reaches lineage steps (`PBEntityConceptReader >> readingInstant`).
  `PBExpressionEvaluator toPlanner:defaults:` is rc6's `to_planner`; `PBSchema >> plannable:` and
  `periodRefusal:type:` are rc6's `Schema.plannable` and `period_refusal`. Aggregates and `group_by` are refused
  until Task 14b, `since` until Task 15. `tests/unit/semantic_query_shape.st` replays the 84 queries,
  `check_query` and `to_planner` calls of 41 rc6 test runs (a fourth pinned set of `py_rc6_entity_reads.py`, set
  `query`, which now runs parametrized tests once per parameter set), plans and terms compared too, and the
  queries chapters M5 and M6 rely on over `build_erp.py`'s database (recorded by
  `tests/interop/py_rc6_query_erp.py`); `rc6_semantic_replay.sh --kind query --no-aggregate` replays the corpus's
  queries without aggregates (97 with one are Task 14b's, one is held out for Task 15, counted); a query selecting
  a computed attribute defined in Python is refused (P3-4) where rc6 answers 6000.0
  (`tests/interop/rc6_python_computed.sh`). Fix round 1: an extent leaves out a cell whose name has no `#`, as
  rc6's `family_cells` (recorded by `tests/interop/py_rc6_extent_prefix.py`); a computed attribute or aggregate
  the code registry resolves reads under the query's periods (`PBReadContext implicit:source:periods:`, rc6's
  `reading_periods`); the replay holds out answers with a `skipped_unknown` caveat for Task 14b.
- **Semantic queries: aggregates and grouping, exact** (plan Task 14b; decision P3-24): a query's `aggregate`
  (`['count']`, or `sum`, `min`, `max` or `avg` of a term) answers one row holding the figure under the
  operation's name, exact through `PBDecimalMath` (`avg` divides at 28 digits) and in the kind the catalog
  declares for the term (D89: a sum of decimals over no member is the `Decimal` 0); `group_by` answers one row per
  group in the order the groups first appear, a missing group value `nil` (apart from `PBNoValue` and
  `PBUnknown`), a group with no contributing term without the operation's key, ordered by group terms or by
  `'aggregate'` and cut by `limit` after the order; the `skipped_unknown` caveat counts the `PBUnknown` terms each
  aggregate skipped by the slash path of its term (D83); at a `valid_at`, a maintained aggregate over members with
  a period is computed at that date. `tests/unit/semantic_query_aggregate.st` replays the 61 queries of 22 rc6 test
  runs (a fifth pinned set of `py_rc6_entity_reads.py`, set `aggregate`), the reads of the ERP experiment's
  starting cells and of a fresh rc6 process reading a data type's records (a sixth set, `starting`, which also
  records `get`), and 18 aggregate queries chapters M4 and M5 rely on over `build_erp.py`'s database (recorded by
  `tests/interop/py_rc6_query_aggregate.py`); `semantic_query_shape.st` now replays the 5 aggregate queries Task
  14a held out; `rc6_semantic_replay.sh --kind query` replays every corpus query but those of Task 15 and gate Q4
  (its `--no-aggregate` flag and the `skipped_unknown` hold-out are gone); a sum of a computed attribute defined
  in Python is refused (P3-4) where rc6 answers 6000.0 (`rc6_python_computed.sh`). Fix round 1: the replay
  compares the 45 corpus answers whose every diagnostic is `mixed_units` without their `diagnostics` (204 of 229
  replayed, 16 held out for Task 15), both counts pinned per space by `tests/interop/rc6_semantic_query_pins.tsv`,
  and the unit test pins the stripped finding codes; `PBResolution expressionValueOf:` walks past the record's own
  attributes, as rc6's `RegistryReader.default`, so a computed attribute of the registry that reads a maintained
  aggregate at a query's date reads it recomputed, not stored.
- **Semantic queries: refusals before reading, caveats, diagnostics, history** (plan Task 15; decision P3-25):
  `src/protobase/semdiag.st` ports rc6's diagnostics (`PBSemanticDiagnosis`), `kinds.query_refusals`
  (`PBKinds checkKinds:schema:type:`) and the reads, rule caveats and definition changes of `rules`
  (`PBTermReads`, `PBSemanticRules`). `PBSemanticSession >> query:members:` refuses before reading what can never
  hold (a comparison or computation across declared kinds, a value outside an enforced list, a unit the query
  cannot check), answers the rest under `diagnostics`, and `diagnose:` answers them without reading; the caveats
  are rc6's, in its order: `rule` (rules not enforced that the query reads, through computed attributes, aggregates,
  roles, subtypes and supertypes), `valid_time_unrestricted`, `definition_changed` (with `since`, a version number
  or reference no later than the version read: each element read whose definition changed, with the statements,
  acts and attributions of the versions in between) and `skipped_unknown`. An undeclared step whose subject is a
  qualified defined concept is refused saying why (D101). `tests/unit/semantic_query_checks.st`,
  `semantic_query_diagnostics.st` and `semantic_query_enforced.st` replay the 131 query and diagnose calls of 123
  rc6 test runs (three more pinned sets of `py_rc6_entity_reads.py`, `checks`, `diagnostics` and `enforced`, split
  so that each test fits the runner's time; three over a computed attribute defined in Python held out, P3-4, their
  definition caveats compared) and check rc6's direct `definition_changes` and `query_caveats` calls over the
  catalogs its tests built, with the fixture modules of rc6's rule and definition-change tests added to `tests/unit/_acmefixtures.st`;
  `semantic_query_checks_erp.st` checks the refusals, warnings and caveats chapters M5 and M6 rely on against rc6's
  answers over `build_erp.py`'s database (`tests/interop/py_rc6_query_checks.py`); `semantic_query_aggregate.st`
  and `rc6_semantic_replay.sh --kind query` compare answers whole, diagnostics included: the Task 15 hold-out and
  `tests/interop/rc6_semantic_query_pins.tsv` are gone. The rc6 tests that call the agent surface
  (`operations.query`, `check_query`) are routed to Task 18. History reads: `tests/unit/history_links.st` (a root's
  stored form, an old root read after 593 commits, an as-of walk of 500 versions, atom cache 0 and 50) and
  `history_readers.st` (three writer and four reader actors; with a cache of 16 the readers miss more than 50 times
  its bound): `PBFileStorage >> atomCacheMisses` counts the atom cache's misses (rc6's `atom_cache_stats()`).
- **The full rc6 semantic corpus replay** (plan Task 16; decision P3-26): `tests/interop/rc6_semantic_replay.sh`
  with no filter (`--full`) replays every recorded call of every kind over every space and checks that the corpus's
  spaces, kinds and records per space and kind are `counts.json`'s, and that each one is replayed or on one of the
  two pinned hold-out lists of `docs/not-done.md`: gate Q4's (62) and gate Q5's `pending_writes` (0, a new list
  checked as the Q4 list is). The "not yet" bucket of unanswered kinds is gone: a kind the Smalltalk side does not
  answer fails the run. The runner's five parts are slices of the full replay. Over the 63 spaces, 2217 of 2279
  calls are replayed and compared whole, every one equal to rc6's answer; no fix was needed.
- **The phase-3 gate answers recorded** (plan Task 17; decisions P3-27 to P3-33): the maintainer accepted the
  gate's recommendations on 2026-12-20. Entity versions answer the catalog's names through `doesNotUnderstand:` and
  raise on a miss, departing from P2-18 (P3-27); the query, answer and description spellings stand, with P3-6's
  single aggregate (P3-28); the step-6 agent subset is phase 3's Task 18 (P3-29); `library_model` and `erp_priced`
  become test fixtures (P3-30); calls over uncommitted writes are deferred to phase 5, pinned by count, 0 today
  (P3-31; `not-done.md`'s list moves to a phase-5 section). Gate items Q8 and Q9 (aliases and `record`; lineage
  members as objects) are accepted by controller ruling, pending the maintainer's confirmation (P3-32, P3-33).
- **The rc6 semantic corpus replays whole** (plan Task 17 Step 5; decision P3-30, gate answer Q4): `library_model`
  and `erp_priced`, which rc6's chapter scripts 01a and 08 declare inside the script, have Smalltalk versions as test
  fixtures, `tests/fixtures/modules/library_model.st` and `erp_priced.st`, loaded only by the semantic replay and not
  shipped. The 62 records the corpus held out for gate Q4 are replayed: 2279 of 2279 calls equal to rc6's answers,
  the Q4 list of `docs/not-done.md` is empty and `counts.json` pins `held_out_q4` 0. `rc6_compose_describe.sh` now
  compares 1646 describes (30 more), and `semantic_as_of.st` counts them as unchanged.
- **Step 6: the agent's describe and query** (plan Task 18; decisions P3-34 to P3-36, P3-42 and P3-43): `PBSemanticJson
  fromJson:kind:` reads the agent's JSON forms back; `PBAgentRead` (`src/protobase/agentread.st`) answers
  `listEntities:`, `describe:` and catalog-mode `query:` and `checkQuery:` as rc6's agent operations do, a personal
  or secret attribute withheld from rows, terms, notes, reports and verified queries, and refused in any part of a
  query before anything is read; an evaluation failure reaches the agent by part, kind and operand kind only (the
  engine tags the part: `PBDBError >> markPart:`). `PBSemanticSession >> verbalization:` says a type's roles,
  lifecycles and rules in English. `tools/step6.sh` writes the step-6 output: rc6's 11 cross-language tests pass
  over it and the demo's step 6 reports it equal (`tests/interop/rc6_step6.sh`). `tests/unit/agent_replay.st`
  compares strictly the 1063 calls of rc6's tests (their catalog-mode agent calls, `verifiedQueries:` included, and
  the session calls they compare them with) in 16 parts, at most min(4, nproc / 2, MemAvailable / 1.2 GB) at once
  (P3-42), and names every call of another agent function as a counted hold-out; `tests/unit/agent_fail_closed.st`
  compares, over stores rc6 builds, the fail-closed paths of Review Focus 5 (a mistyped member, a damaged
  sensitivity, a code difference, a corrupt store), the evaluator's operand descriptions, the audits' caveat
  screening, the `rel` fixture's describe and verbalization, and `PBSemanticQueryEngine queryStored:tree:`, the
  subset of rc6's stored-structure engine two rows ask of it (P3-43). `describeOperand:` names a record with no
  class of its own by its stored type name, as rc6 does. `tests/unit/agent_withholding.st` and
  `tests/unit/agent_internals.st` add the withholding over the demo's database and the rc6 tests that call no agent
  operation. Raw mode, the baseline, `operations.history` and two failures the narrow agent boundary passes with
  their message stay deferred (40 checklist rows, each naming its missing assertion); the operator's log is a
  permanent deviation. The replay helper releases a space after its last request and splits a recording with
  `subStrings:` (protoST's `String >> lines` is quadratic).

- **The model view: entity versions, the query spelling, the description object** (plan Task 19; decisions P3-37 to
  P3-41 and P3-44): `aSnapshot model` answers a `PBModelView` (`src/protobase/model.st`) whose `entities`, `describe:`,
  `statementsAbout:`, `entityAt:`, `lineageOf:` and `validAt:` read the version's semantic session. An entity
  version answers its catalog's names as unary messages and raises `doesNotUnderstand:` on a miss (S3-A), an alias
  included; `cell` is now the cell name, `=` and `hash` go by the stored record, `record` reads an attribute it
  does not hold as `nil` (a `PBStoredEntityRecord` of a stored opaque atom, P3-44), and an intent's name answers a
  `PBBoundIntent` (the intent-binding deviation ends; running one stays phase 5's). Queries are spelled with
  `PBModelQuery`, `PBAttr` and `PBAggregate` (`src/protobase/modelquery.st`), and answer a `PBModelAnswer`;
  descriptions are `PBDescription` and `PBDescribedElement` objects, lineage members `PBLineageMember`. All 229
  query records of the rc6 corpus answer as rc6's when spelled (`tests/interop/rc6_query_spelling.sh`), and
  `tests/unit/model_view.st` ports the four checklist rows routed to this task.
- **The model track runs: chapters M0 to M6 and M8's example 2** (plan Task 20; decisions P3-45 and P3-46). Every
  program of chapters M0 to M6 and M8 has lost its pending guard and passes; the chapters' status notes and limits
  say so. `examples/model/run_with_erp_database.sh` (new) builds `build_erp.py`'s and `build_python_rule.py`'s
  databases with the pinned rc6 venv and runs the M0-M6 programs, as `run_with_modules_database.sh` runs M8's;
  `tests/run_tests.sh` runs both scripts and lists the programs on its exclusion list. Library changes the
  programs needed: `PBMembers >> inject:into:` (M1 sums an order's invoices), and an entity version answers a
  name its registry defines for its record, a module's method or data default, as rc6's `record[name]` does
  (`deal label`, `deal resolve: 'label'`; P3-46): `PBObjectView class >> record:reader:context:` makes a view
  whose lookups, `inherited` included, take the record's type as its implicit parent; a method is answered only
  at the arity its block takes (`PBExtensionMethod >> accepts:`), and `tests/unit/entity_registry_names.st`
  checks all of it against rc6's answers (`tests/interop/py_rc6_registry_names.py`). The programs of M0 and M1
  add decimals with `PBDecimalMath exactAdd:to:` and `exactSubtract:from:`, since protoST's `Decimal` has no `+`;
  M1's edge checks rc6's refusal text for an undescribed term, and M8's example 2 prints `6000.0`, as Python does.
- **The learner review of chapters M3 to M6** (plan Task 21; decision P3-47), by a Smalltalker and a Python
  programmer, is recorded verbatim in `docs/tutorial/model/reviews/2026-12-phase3.md`, with a disposition for
  each of its 94 findings. M6's opening problem now says why the glossary review's two statements, one
  definition of `erp.SalesOrder.total` per business unit, put a caveat on the order totals; the concept pages
  and M0 to M2 no longer call reading the model unbuilt; the track's README names model, catalog and view
  together and gains "Running the programs" (what to install, how to run a chapter or one program, what the
  `Import from:` lines load); the glossary gains `view` and `diagnostics`, and its "model", "module",
  "definition" and "version" are sharpened; M3 restates the rule for `=` and its example 1 checks
  `deal typeName` (10 checks); `reading-smalltalk.md` shows how a block is called.
- **Phase 3 verified** (plan Task 22; decision P3-48). The strict checks pass: `STRICT=1 rc6_sections.sh` and the
  five checklists under `PHASE3_FINAL=1` defer no row to a task of this phase (rows deferred to phases 5 and 6
  stay). Ten of the eleven rows Task 1 had routed to Tasks 7 and 10 are ported: six read-time conversions of a note promotion
  and the kind a migration in force gives a field (`entity_read_fields.st`), two versions bound before and after a
  promotion read through the role and by a query (`semantic_query_aggregate.st`), and the session's refusal of a
  comparison across kinds (`semantic_query_checks.st`, `agent_internals.st`); the eleventh, an acceptance refusal
  and a dry run, goes to phase 5 (the subject of commit b8575b0 miscounts them as eleven ported). **Fixed:** a computed attribute a module defines now reads a field a migration
  moved (an attribute stored under another key, an alias) as rc6's `RegistryReader.default` reads it, through the
  session's migrated names (`PBReadContext` carries the schema; `PBResolution expressionValueOf:...`); before, it
  read the field as absent (a `change_type` of `surface` made `half` answer `nil` where rc6 answers 4.5). The
  resolution harnesses (`rc6_corpus_resolution.sh`, `rc6_corpus_module_items.sh`,
  `rc6_corpus_implicit_parents.sh`) now hold `library_model` and `erp_priced` on both sides: `proto_db` imports
  their rc6 texts read from the chapter scripts (`tests/interop/py_rc6_chapter_modules.py`), protoBaseST loads
  their test fixtures, and their databases are compared in full. `bench/run_semantic_read.sh` measures the read
  layer's hot paths under `perf stat`, verified against `proto_db`'s answers (`docs/deviations.md`, "The semantic
  read layer"). The full suite: 432 passed, 0 failed, 1 skipped (the numpy venv).

### The runtime registry, read side (rc6 parity, phase 2)

protoBaseST reads what `proto_db` v2.0.0rc6's runtime registry stores and resolves records through it, as
rc6 does: records with parents, registry modules written in Smalltalk, the registry a reader builds from
its version's module list, and the object view that reads a record through it. Nothing in this release
writes registry state: installing a module is phase 5 (`docs/not-done.md`). Decisions P2-1 to P2-25 are in
`docs/decisions.md`, section 6; every departure from rc6 is in `docs/deviations.md`.

**Records with parents and resolution.**

- `PBObject class >> withAll:parents:` and `PBObject >> withParents:` build unsaved records whose parents are
  registry names and parented atoms, checked with `proto_db`'s texts (`core/dbobject.py` `_checked_parents`).
  `with:value:` and `withAll:` keep a record's parents. Saving a record with parents is `PBNotSupportedError`
  (format 5 is written in phase 5); a save no longer drops them silently. The persisted parents are read
  through `PBAtom >> _persistedParents`, so a subclass may define its own `parents` method, and a stored field
  `parents` on such a class is `PBCorruptionError`.
- `PBResolution` and `PBResolved` (`src/protobase/resolution.st`): the C3 linearization over object parents
  and registry names (an iterative walk; R159: one node per oid, the first met), the lookup along it at
  positions `0`, `k` and `{k. j}`, and `proto_db`'s texts for an inconsistent hierarchy, a stored cycle and a
  registry name reached without a registry. Under a registry, a name's parents are the registry's (`base`
  last); a name no module extends is an empty node the lookup passes. `resolve:in:registry:` validates no
  name, as `resolution.resolve`; `resolveItem:in:registry:` is `o[name]` with its refusals (P2-5 to P2-7).
  `resolve:in:registry:after:` is the super-send core, and `includes:in:registry:after:` is
  `"name" in self._super()`. `invoke:on:call:` runs a method's block with the receiver and a `PBCall`. No
  linearization or position is cached (P2-17).
- Descriptors resolve as rc6's `_walk` resolves them: a Field answers its default, a Field without one is
  passed over to an older declaration's (R150), an end answers nil, and a Computed's or an Aggregate's hit is
  exact but its value is `PBNotSupportedError` until phase 3 (P2-15).

**Module declarations and the registry** (`src/protobase/modreg.st`).

- `PBDefinition`, `PBExtensionDeclaration`, `PBModuleDeclaration`, `PBModuleDirectory`, `PBRegistry` and
  `PBChainLink`. `PBRegistry build:from:` checks the module list, then orders the modules: `base` first, then
  the smallest name by code point whose dependencies are placed (R253-R255), so two orders of one set build
  equal registries (R257). Chains are newest first; a registry name's parents are their union in load order,
  then `base`. Dependency and parent-name cycles are refused, and `installPlanFor:over:from:` answers what an
  install would add. Every refusal keeps `proto_db`'s text. A listed module with no Smalltalk version is
  `PBNotSupportedError` naming it (P2-3).

**The registry roots** (`src/protobase/catalog.st`).

- `PBModuleList >> entries` and `names` (a list that does not start with `base` reads as if `base` came
  first, R235), `PBRegistryCatalog >> at:` and `names`, and `PBRegistryRoots` (`modulesIn:`, `catalogIn:`,
  `listedModulesIn:`, `listedModulesOrNilIn:`). A malformed list or catalog, and a root of another class, are
  `PBCorruptionError` with `proto_db`'s texts.

**Registry modules in Smalltalk and the object view** (`src/protobase/extensions.st`; spelling S1, P2-1).

- A registry module is a `PBModule` subclass (`moduleName`, `depends`, `extensions`, `dataDirectory`), each
  extension a `PBExtension` subclass (`extends`, `parents`) whose other unary class-side methods are its
  definitions: a block is a method, any other answer a data default. `PBModule class >> declaration` compiles
  a module class; each refusal names the module, the registry name and the selector.
- `PBModuleDirectory modules:` and `image` compile a module class only when a build needs its module name
  (P2-2). A broken class, or two classes of one module name, refuse only the databases that list that module,
  at the first lookup that needs their registry, with the prefix "Database '<db>' lists modules this process
  cannot load: ". Any other `Error` a listed module's classes signal while compiled is `PBNotSupportedError`
  "Module '<m>' cannot be compiled from <class>: <error>", as rc6 refuses an import that raises. Other classes
  are read without being compiled, and one that signals there declares nothing for that build. Two directories
  of the same module classes, in any order, are equal, and so are two image directories.
- `PBObjectSpace storage:modules:` restricts a space's directory. `PBSnapshot >> registry`,
  `PBTransaction >> registry` and `view: aRecord` answer the reader's registry and a `PBObjectView`: a unary send
  resolves from the start of the linearization (open recursion) and answers nil on a miss (P2-18); a keyword
  send calls a method by the argument rule; `at:` is `o[name]`, `includes:` is `name in o`, and `inherited`
  (inside a method) continues after the running extension, with `name`, `at:` and `includes:`; it is never
  compared nor stored. The registry is asked for only when a lookup needs it (P2-2). `PBRegistry >>
  shadowedNames` lists the definitions the view's own selectors hide (P2-19). Views of one record are equal
  when their registries would be equal, through one space or two spaces of equal module sets.

**The space binding** (`src/protobase/binding.st`; P2-10, P2-12 to P2-14, P2-25).

- `PBObjectSpace >> registries` binds each database, at its first transaction, to its version's module list,
  building nothing; the registry is built at the first lookup that needs it and published once. A transaction
  resolves through the binding it kept at its start. A list the space never adopted (another process installed
  a module) is the mismatch `PBValidationError` "Database 'db': registry built for modules [...] but the
  database lists [...]; there is no automatic rebuild: call PBObjectSpace >> reloadRegistry: 'db' to rebuild
  it". `PBObjectSpace >> reloadRegistry:` rebuilds and rebinds; `view:` and `fallbackRegistry` use the one
  bound module set. The cluster rule (`committedOrigin`) is ported. Every table change is a compare-and-set on
  an `Atom`; no failure is remembered. `PBDBError >> listedModules` answers the list of a mismatch or of a
  failed build.
- A start reads its version's module list once per version (P2-25), since a stored record never changes; a
  read that fails is never kept. The binding adds about 0.16 M to 0.17 M instructions (+5 %) to a transaction
  start (`bench/run_tx_start.sh`, which checks what each run bound; `docs/deviations.md`, "Transaction starts
  and the space binding"). History, not the cost of this release: as first written the binding added 1.6 M to
  2.4 M instructions per start, which led to P2-25.

**The expression text form, read side** (`src/protobase/exprtext.st`; brought forward from phase 3, P2-9).

- `PBExpressionText class >> parse:`, `check:`, `check:inQuery:` and `dependencies:` port rc6's parser and
  static check step for step, with its texts and 1-based columns; `PBInvariant class >> nameOf:` is the R279
  name, byte for byte. Code points are classified as Python's `str` does, through `PBUnicodeClasses`
  (`src/protobase/unicodeclasses.st`, generated from Unicode 16.0.0, P2-20). The exponent clamps of the
  decimal context are not verified against Python. Nothing is evaluated (phase 3).

**Declarations in modules** (`src/protobase/declarations.st`; spelling S1-D, P2-11, P2-15, P2-21).

- An extension class may answer `typeName` (a `PBRelationship` subclass declares a relationship type),
  `supertypes`, `entity` and `descriptors`: `PBFieldDescriptor`, `PBComputedDescriptor`,
  `PBAggregateDescriptor`, `PBRelationDescriptor`, `PBRoleDescriptor`, `PBRelationToDescriptor` (with `PBEnum`
  and `PBValidity`), `PBIntent` and `PBInvariant`, each validated with `proto_db`'s texts and answering its
  catalog item. An intent reached through a view is `PBUserError` (it runs in a session, phase 5); a call that
  does not bind is refused first with `inspect.Signature.bind`'s texts. Two intents are equal when they are one
  declaration (P2-24), so two builds of one list from the image are equal registries.

**Stored catalog Module items** (`src/protobase/catalogitems.st`; P2-9, P2-16).

- `PBCatalogItems class >> moduleItemsIn:` reads a version's `__semanticCatalog` as rc6's `from_atoms` reads
  it, every part in its order with its field-kind checks and texts; `moduleItem:in:` is
  `module_contributions`, and `stored:matches:` compares a stored item with its code. `check_model` and the
  loading rule are phase 3.

**The module `base` and the shipped modules** (`src/protobase/modules/`).

- `PBBaseModule` declares `base` with one definition, `read_data_file`. `PBDataFile` finds the asking module
  (R208), checks the module and makes `proto_db`'s path checks with its texts, then refuses with
  `PBNotSupportedError`: reading safely needs an open-file identity protoST does not offer yet (P2-4; the
  request is `docs/proposals/2026-12-19-protost-open-file-identity.md`).
- The tutorial's twelve `erp_*` modules and the semantic kit's `acme_sales` and `acme_delivery` ship in
  Smalltalk (each class comment cites the Python lines it ports); a program loads one with
  `Import from: 'protobase/modules/<name>'`. Their method answers match rc6's (P2-22): `PBCodec pyStr:` is
  Python's `str()` for every leaf kind the codec decodes; a datetime in an IANA zone is refused.
  `erp_crm`'s `label` answer is not verified until phase 3. `add_line`'s block is a placeholder until phase 5
  decides the effect API.

**Documentation.**

- Chapter M8 of the model track (`docs/tutorial/model/08-modules-and-extension.md`) quotes the shipped
  modules line for line and teaches the binding, the mismatch and `reloadRegistry:`; its examples 1 and 3 and
  its exercises run under `examples/model/run_with_modules_database.sh`, and example 2 waits for phase 3. A
  concept page (`docs/concepts/07-modules-and-extension.md`) and a page for Python readers
  (`docs/tutorial/model/reading-smalltalk.md`) are new, and the glossary gains the phase's terms. The learner
  review of the chapter, by a Smalltalker and a Python programmer, is recorded in
  `docs/tutorial/model/reviews/2026-12-phase2.md` (P2-23).
  `tests/docs/tutorial_chapters_sync.sh` checks that a quoted module is a run of lines of the shipped file, and
  `tests/docs/model_mismatch_text.sh` checks the quoted mismatch text.

**Verification.**

- Checklists: `tests/unit/registry_checklist.tsv` has a row for each of the 254 test functions of rc6's
  runtime-registry tests: 123 ported, 56 deferred to phase 5, 5 deferred to `protost-fd` (the open-file
  identity) and 70 n/a. `tests/unit/declarations_checklist.tsv` covers the 119 test functions of rc6's semantic
  expression, descriptor, class and compose tests: 39 ported, 63 deferred to phase 3, 3 to phase 5 and 14 n/a.
  Run with `PHASE2_FINAL=1`, no row is deferred to phase-2 work.
- Vectors recorded from rc6, each pinned by SHA-256: 65 resolution cases (`tests/conformance/vectors-resolution/`),
  251 expression-text cases, 88 method-answer cases (with 60 `str()` cases) and 7 catalog-resolution cases.
- The rc6 corpus: `tests/interop/rc6_corpus_resolution.sh` resolves every parented object of the corpus on both
  sides (330 objects, 315 linearizations and 12,214 names equal; 71 computed names whose values wait for phase
  3; 3 databases refused alike because they list `library_model` or `erp_priced`, which have no Smalltalk
  version), including the two databases that list one module set in two orders.
  `tests/interop/rc6_module_records.sh` compares what installing each of the 14 shipped modules plans, lists,
  catalogs and builds (151 extensions, 542 definitions), and `rc6_corpus_module_items.sh` the corpus's catalog
  Module items. `rc6_missing_module.sh`, `rc6_binding_mismatch.sh` and `rc6_catalog_items.sh` compare refusals
  and reads with rc6's.
- When phase 2 was verified, the full default suite passed with both interop venvs (382 passed, 0 failed, 14
  skipped: the numpy interop venv was absent, and 13 model-track programs wait for phase 3).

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
