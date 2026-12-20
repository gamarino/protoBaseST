# Phase 3: The Semantic Layer, Read Side (FAST milestone), Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** protoBaseST reads the semantic layer of `proto_db` v2.0.0rc6 as rc6 reads it. It must:
- open the demo database (`acme_sales`, `acme_delivery`) and the ERP tutorial databases;
- describe every entity with the data `describe` gives;
- answer every query of `docs/kit/semantic/queries.py` and every query the semantic tutorial prints;
- pass the expression vectors and the canonical-form vectors byte for byte;
- run model-track chapters M0 to M6.

**Architecture:** five layers, built bottom up.
1. **Values and evaluation:** exact Decimal arithmetic in Python's two contexts, and the expression evaluator.
2. **Catalog:** `check_model`, the composition, statements and migrations as of a version, the canonical form and the loading rule.
3. **Data form:** a semantic session whose answers are Python's dictionaries and lists: entity reads, valid time, lineage, the query engine and its refusals and caveats.
4. **Smalltalk front end:** model view, entity versions, the query spelling and the description object. These are thin objects over layer 3, designed in this plan and reviewed at the gate (Task 17) before any of them is coded.
5. **Step-6 agent subset:** the JSON writer and the agent-form `describe`, `list_entities` and `query`. The kit's cross-language tests consume them.

Layers 1 to 3 take and give the data rc6 takes and gives (query trees, description dictionaries). The corpus replay (Task 16) therefore compares them with recorded Python answers before the spelling exists.

**Tech Stack:**
- protoST 0.17.x (floor unchanged) and protoIO;
- `proto_db` v2.0.0rc6, read only, as the reference: `/home/gamarino/Documentos/proyectos/ProtoBase`, tag `v2.0.0rc6`, commit `3b81342`;
- its venv (`tests/interop/env_rc6.sh`) for recorders and harnesses;
- bash test scripts under `tests/run_tests.sh`.

**Spec:** `docs/superpowers/specs/2026-12-18-rc6-parity-design.md`, section 6 "Phase 3" (binding), sections 3, 4, 7, 8 and 11.
- Read API sketch: `docs/superpowers/specs/2026-12-18-read-api-sketch.md`. It binds unless this plan records a change; the changes are in "The spelling" below.
- Decisions: `docs/decisions.md`, section 6. Free numbers: P3-1 and on.

---

## What the reference says (read while planning; cite these, do not paraphrase from memory)

Every path below is in the ProtoBase checkout at the tag. Read it with `git -C ../ProtoBase show v2.0.0rc6:<path>`.

- **Session surface** (`proto_db/semantic/session.py`):
  - `catalog` :451 returns a deep copy of the verified model.
  - `describe(type_name, qualifiers=)` :457 is `compose.describe` plus these extra keys:
    - `migrations` (the migrations in force about the type, a supertype or one of their elements);
    - `key_level`;
    - `reports` and `write_reports`, filtered by the type's constraint names;
    - `not_computed`, set in a qualified view.

    A type the catalog does not describe raises `ProtoValidationError`.
  - The rest of the surface: `statement_view` :533, `_view` :540, `verbalization` :554, `verified_queries` :561, `list_entities` :617 (retired types skipped, case-folded filter), `version` :640 (`{"number", "ref"}`, the ref in base64), `lineage` :764, `query` :771 and `_query` :801 (`check_query`, the session's `valid_at`, `refuse_before_reading`, Operations, `unit_findings`, `diagnostics` when not empty).
- **Loading rule:** `SemanticSession._verified` calls `store.verified_model(stored, registry, listed, key, statements)` (`proto_db/semantic/store.py:541`).
- **Composition** (`proto_db/semantic/compose.py`): `compose`, `compose_modules`, `module_contributions` (already ported in phase 2, P2-9), `describe` :1096, `describe_enumeration`, `linearization`, `subtypes`.
- **Catalog model** (`proto_db/catalog/model.py`): `check_model` :182, `from_atoms` :537, `canonical_form` :687. Atom readers are in `proto_db/catalog/atoms.py`.
- **Statements** (`proto_db/semantic/statements.py`): `compose_statements` :1643, `statement_items` :1685, `applicable`, `in_force`, `view`, `qualified_concepts`, `stored_migrations`, `coverage` (a report, phase 6).
- **Migrations** (`proto_db/semantic/migrations.py`): `convert` :335 (read-time conversion, D106), `applies`, `subject_type`, `is_retired`.
- **Entities** (`proto_db/semantic/entities.py`):
  - `Schema` :437 and `Version` :663;
  - `Members` :807 and `resolve_lineage` :1118;
  - `Operations.attribute` :1293. Its order: an intent resolves through the registry; a role navigates; a catalog computed value is evaluated; anything else is `record[name]`, resolved through the registry with the semantic class's implicit parent;
  - `navigate` :1319, `query` :2299, `_extent` :2547 (D79), `check_query` :2980;
  - `period_holds` and `Periods` (D109).
- **Expressions** (`proto_db/semantic/expressions.py`):
  - the Decimal contexts :72-98: exact `+ - *`, with `prec=MAX_PREC` and traps on Inexact, Rounded and Overflow; division at 28 digits, `ROUND_HALF_EVEN`, with Emax and Emin traps;
  - `evaluate` :483, `fold_terms` :760, `to_planner` :831;
  - `agent_rules`, `total_rules`, `check_kinds`.

  Kinds are in `proto_db/semantic/kinds.py` (`in_kind`, `query_refusals`).
- **Rules and diagnostics:**
  - `proto_db/semantic/rules.py`: `query_caveats` :692, `definition_changes` :880 (D105), `effective_level`, `rule_name`;
  - `proto_db/semantic/diagnostics.py`: `diagnose` :436, `refuse_before_reading`, `unit_findings`;
  - `proto_db/semantic/notes.py`: `usage`;
  - `proto_db/semantic/verbalize.py`: `verbalize` :108;
  - `proto_db/semantic/constraints.py`: `unenforced_reason` :737.
- **Implicit parents** (`proto_db/resolution.py`):
  - :91-102 and :585-599: an instance of a semantic class has its `__type_name__` as an implicit last parent, after its persisted parents, followed by the supertypes (`_implicit_parents`, `proto_db/semantic/classes.py:540-541`);
  - D110 `data:` types: `docs/kit/semantic/protoBaseST-handoff.md`, "Data types". The image builds their record class from the catalog.
- **Step 6** (`proto_db/agent/step6.py`, 194 LOC):
  - `{"describe": {type: description}, "queries": {name: {"query", "rows", "version": {"number"}}}}`;
  - the comparison is of parsed data; the canonical form is compared as bytes;
  - `explain`, `terms` and `ref` are "Python's own output, not defined by the format: neither written nor compared" (handoff :46-48);
  - row order is traversal order: a Set end by `hash_key`, a List end in stored order (handoff :61-64);
  - personal attributes never appear in rows;
  - the agent's `describe` is `_described` in `proto_db/agent/operations.py` (screen reports, `verbalization`, without query notes, redacted notes, verified queries screened by `_Withholding` and `_Strictest`);
  - the JSON forms are `to_json` and `from_json` in that file;
  - the acceptance commands are at handoff :100-136.
- **Corpus:**
  - `docs/kit/semantic/queries.py`: `STEP6` has 3 trees, `QUESTIONS` 20 (acme demo) and `ERP_QUESTIONS` 22 (`erp_experiment`);
  - `examples/tutorial/semantic/*.py`: 21 chapter scripts that call `.query(` 103 times and `.describe(` 72 times;
  - the space builders protoBaseST already runs: `tests/interop/py_rc6_corpus.py`, `rc6_corpus_scripts.tsv`, `rc6_corpus_modules.tsv`.
- **rc6 tests of the area:**
  - 43 `tests/unit/test_semantic_*.py` files (1147 functions), plus concurrency, property, integration and agent files;
  - fixture modules under `tests/unit/semantic_modules/` (about 2160 LOC);
  - inventory counts by checklist are in Task 1.

## Not confirmed while planning (each is settled by the task named, before its code)

1. **Which canonical vector needs which layer.** `statements.canonical`, `promote_note.canonical` and `data_extensions.canonical` may need statement composition; `migrations.canonical` needs migrations. Task 8 Step 1 decodes each vector's catalog and records which keys it holds. A vector that needs statements or migrations passes in Task 9 or 10 instead, and the `rc6_sections.tsv` row names that task's test.
2. **Whether the corpus spaces keep the history each recorded `ref` needs.** File storage with durability `none` must not compact. Task 2 Step 3 opens every recorded ref with Python's `Database.snapshot_at` and fails on a missing one.
3. **How the recorder tells a session that has pending writes.** Task 2 Step 2 reads `proto_db/semantic/session.py` and `transactions.py` for a public test (a transaction's pending objects). If none exists, it compares the answer with one from a fresh snapshot session at the same ref: a different answer marks the call `pending-writes`.
4. **Whether `explain` and `terms` are compared beyond step 6.** The handoff excludes them from step 6. This plan excludes them everywhere: they are Python's planner output, and the PBQuery planner's own parity was settled in 0.3.0. They are still decoded and checked for shape (keys present). This is the handoff's rule, not an allowance; Task 16 cites it.
5. **The refusal texts.** rc6 refusal texts name Python spellings (for example `Database.snapshot_at(<ref>)`). Task 16 compares each recorded refusal's class through the error map (`ProtoValidationError` maps to `PBValidationError`, and so on) and its text through `tests/interop/rc6_refusal_texts.tsv`. That file has one row per text that differs, and each row cites the decision row that names the Smalltalk spelling. An unlisted difference fails.

## The spelling (designed here, reviewed with the maintainer at Task 17 before any front-end code; spec section 11)

The read API sketch binds. This section answers its open points 3, 4, 6, 7, 9 and 10, and records the changes.

**S3-A: entity versions answer catalog names through `doesNotUnderstand:` (sketch point 4).** `PBEntityVersion` is one class.
- Its `doesNotUnderstand:` takes a unary selector. When the composed catalog of the version's model has an attribute or a role of that exact name for the entity's type, the selector answers its value, as `at:` does. Any other selector is the normal `doesNotUnderstand:` error.
- No class is generated per type. The platform is late-binding (ecosystem principle), the catalog is the source of truth, and P2-18 already rules that a unary send to a view answers data or nil. Generated classes would duplicate the catalog in the image and could disagree with a stored catalog.
- Names stay verbatim, underscores included: `order credit_limit`. This is the P0-1 flag a3, confirmed here.
- `respondsTo:` answers true for the catalog's names, so tools and the learner see them.

```smalltalk
| model order |
model := (db snapshot) model.
order := model entityAt: 'acme.sales.Order#0f3a...'.
order customer name.                 "a one role, then a field of the version it reaches"
order lines size.                    "a many role answers its members"
(order at: 'total') printString.     "the same value, spelled as data"
```

**S3-Q: the query spelling (sketch point 7).** These operators are added to the sketch's. Every operator answers a new immutable `PBModelQuery`. Operators are chained with parentheses, never with a cascade.

| Tree key | Smalltalk |
|---|---|
| `of_type` | `ofType: 'erp.Company'` |
| `aggregate` | `aggregate: (PBAggregates new sum: 'total' as: 'total'; count: 'n')` |
| `group_by` | `groupBy: #('customer.name')` |
| `as_of` | `asOf: aRefString` (refused unless it is the model's version, as rc6 refuses it; `snapshotAt:` is the way) |
| `since` | `since: aRefStringOrInteger` |
| `valid_at` | `validAt: aDateOrDateTime` |
| `select` | `project:` (sketch) |
| `limit` | `take:` (sketch) |
| `order_by` | `orderBy:` and `orderBy:descending:` (sketch) |

- `PBAggregates` is a builder of the `aggregate` map, the one cascade the spelling allows, because it builds a single literal value.
- `PBAttr` gains arithmetic, which builds the expression tree:
  - `+ - * /`, with the `/` of D89;
  - `isIn: aCollection`;
  - `isMissing`, `isUnknown`, `hasNoValue` (sketch);
  - comparisons `eq: ne: lt: le: gt: ge:`. `=` is not overridden (IC4).
- `asTree` answers exactly the rc6 tree: the M1 check `query asTree = tree` holds for every tree the corpus records (Task 19).

```smalltalk
(((model extentOf: 'erp.SalesOrder')
    where: ((PBAttr named: 'state') eq: 'confirmed'))
    groupBy: #('customer'))
    aggregate: (PBAggregates new sum: 'total' as: 'total'; yourself)
```

**S3-R: the answer (sketch point 6).** `answer` answers a `PBModelAnswer`.
- Its selectors are `rows`, `query`, `version` (an Integer), `versionRef`, `diagnostics`, `caveats`, `explain` and `terms`.
- A key the answer lacks answers an empty Array.
- `asDictionary` answers Python's dictionary as data; step 6 and the replay use it.

**S3-D: the description object (sketch point 10; accepted by the maintainer on 2026-12-18, see the programme ledger).** `model describe: 'erp.Opportunity'` answers a `PBDescription`, which has:
- `attributeNamed:`, `roleNamed:` and `intentNamed:` (each answers a `PBDescribedElement` or nil);
- `attributes`, `roles`, `intents`, `constraints`, `kind`, `meaning`, `label`, `provenance`, `notes` and `migrations`;
- `at:`, and `asDictionary` for Python's dictionary.

`PBDescribedElement` has `name`, `kind`, `unit`, `provenance`, `meaning`, `ast` and `at:`. It replaces the 11 sites of the idiom `((view describe: X) at: 'attributes') detect:` in M0 to M2 (Task 3).

`describe:` of a name the catalog does not describe raises `PBValidationError`, as rc6's `ProtoValidationError` (P3-2; ledger note).

**S3-P: computed values defined in Python (spec section 6).**
- `describe:` shows such an attribute as rc6 shows it.
- Evaluating it raises `PBNotSupportedError` with the text "The computed attribute '<name>' of '<type>' is defined in Python; protoBaseST does not evaluate Python". This happens when it is read, when a query part reaches it, or when an aggregate sums it.
- The catalog's text-form computed values are evaluated, which ends P2-15's refusal.

**S3-J: the JSON writer (sketch point 3).** `PBSemanticJson` writes and reads the forms of handoff :52-60, as `to_json` and `from_json` do.

It is the only producer of the step-6 file and the replay's output. Model-track programs never need it.

**Sketch point 9** (`coverage`, `commit_report`, `verbalization`, `check_answerable`):
- `verbalization` is ported in Task 18, because the agent's `describe` contains it.
- The other three belong to phase 6 (agent and reports). `reports` and `write_reports` are read, because `describe` contains them.

**Decided in this plan, not gated: Decimal arithmetic lives in protoBaseST** (P3-1). protoST's `Decimal` parses, compares and prints but has no arithmetic.
- `PBDecimalMath` implements the two Python contexts over protoST Decimal's coefficient and exponent, using exact integer arithmetic.
- Asking protoST for arithmetic (the `protost-fd` route) would block the FAST milestone on another release, and the semantics needed is exactly `decimal`'s, which the vectors pin.
- If protoST later ships the same semantics, P3-1 says the class is replaced.
- The gate asks the maintainer to confirm or redirect (Q7).

## Global Constraints (every task, every subagent)

- Never change protoCore without permission. Runtimes use protoCore's public API only. protoBaseST code is Smalltalk on protoST, plus test tooling in bash and Python.
- The ProtoBase checkout is read only. Read it with `git show` or `git ls-tree` at the tag, and never write into it. Python tooling runs with the rc6 venv's interpreter and `PYTHONPATH_RC6` from `tests/interop/env_rc6.sh`.
- Use professional English in code comments, documentation, error texts and commit messages.
- The product name is `proto_db`, never ProtoDB or ProtoBase as a product. protoBaseST stands "in the tradition GemStone opened", never as a "successor".
- Safety never depends on timing. No remembered failures (P2-17): no cache of a refusal, and no negative cache. A cache of read results is allowed only when it is keyed by an immutable version and proved equal by a test.
- No `rm -rf`, `git clean` or `pkill` in agent commands. Temporary directories come from `mktemp -d` and are removed by the test's own `trap`.
- Every commit message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Each task runs its own tests only. The full suite (`tests/run_tests.sh`), the documentation guards over the whole tree and any `--audit` run only in Task 22.
- Make performance claims only with `perf stat -r 3` figures from a benchmark that self-reports the work done and has it verified by its runner.
- No allowances. A difference from a recorded Python answer, vector or canonical byte is fixed in the task that owns the code, never excused in a comparator. The only exclusions are those of the "Not confirmed" items 4 and 5, which are stated by the reference or listed row by row.
- Documentation moves with behaviour. The task that changes behaviour updates:
  - `docs/reference.md`;
  - `docs/deviations.md` (a departure);
  - `docs/not-done.md` (what stays undone);
  - `docs/decisions.md` (rows P3-n, section 6);
  - `CHANGELOG.md` (`## Unreleased`, a phase-3 subsection);
  - `tests/unit/_ivar_allowlist.txt` (new instance variables).
- `.st` tests start with an `"EXPECT: ..."` line. Interop tests source `tests/interop/env_rc6.sh` and exit 77 without the venv.
- Model-track programs (`examples/model/`) follow `examples/model/README.md` and spec section 7.5.

## Review Focus (the five failure modes this phase must not ship; each has a test in the owning task)

1. **Decimal drift.** A result exact in Python is rounded in protoBaseST, a division is rounded at a precision other than 28 digits, or a trap that Python raises (Inexact, Rounded, Overflow, Emax or Emin) passes silently.
   - Owner: Task 6. Test: `tests/unit/decimal_math.st` against `tests/conformance/vectors-decimal/cases.json`, recorded by Python. Every trap is covered, and so is the exponent kept in `"2.00"`.
   - Task 7 re-checks it through the 119 expression vectors.
2. **A canonical form equal as data but not as bytes.** Owner: Task 8, test `tests/conformance/rc6_canonical.st`. It compares every canonical vector byte for byte and never decodes one to compare it.
3. **Reading with the wrong version's definitions.** An entity is read with the catalog, statements or migrations of a version other than the one read, or a stored value is shown unconverted where rc6 converts it at read time (D106).
   - Owners: Tasks 9, 10 and 12.
   - Tests: `tests/unit/semantic_as_of.st` reads one cell at two versions whose definitions differ and checks both answers against recorded data; `tests/conformance/rc6_migrations_read.st`.
4. **A silent answer difference.** The replay skips a recorded call or compares loosely: row order ignored, `1` equal to `1.0`, a missing key read as nil, or a refusal compared by class only.
   - Owner: Task 16. Test: `tests/interop/rc6_semantic_replay.sh`. It asserts the recorded and replayed call counts per space, compares in strict mode (`tests/interop/compare_semantic.py --strict`), and includes self-tests that one changed field, one reordered row and one `1` versus `1.0` each fail.
5. **A withheld value that leaks.** A personal attribute appears in a step-6 row or in an agent-form `describe`, or a hidden label is shown.
   - Owner: Task 18. Tests: `tests/interop/rc6_step6.sh` runs rc6's own `test_catalog_cross_language.py` with protoBaseST's outputs, and `tests/unit/agent_withholding.st` builds a row over a `sensitivity="personal"` field and asserts that the field is absent.

## File Structure

| Path | Responsibility | Task |
|---|---|---|
| `tests/unit/semantic_checklist.tsv`, `.sh` | rc6 semantic read tests (28 files), one row per function | 1 |
| `tests/unit/statements_checklist.tsv`, `.sh` | rc6 statement tests (13 files) | 1 |
| `tests/unit/migrations_checklist.tsv`, `.sh` | rc6 migration tests (6 files) | 1 |
| `tests/unit/agent_checklist.tsv`, `.sh` | rc6 agent tests (7 files); the step-6 subset ported here, the rest to phase 6 | 1 |
| `tests/conformance/rc6_sections.tsv` | adds `catalog_database.canonical` and phase-3 rows with their tests | 1, 8-10 |
| `tests/interop/py_rc6_semantic_record.py` | records every `describe`, `list_entities` and `query` the corpus makes, with space, database, version ref, tree and answer or refusal | 2 |
| `tests/conformance/fetch_semantic_answers.sh` | pins the recorded answers' count and SHA-256 | 2 |
| `tests/interop/py_rc6_decimal_vectors.py`, `tests/conformance/vectors-decimal/` | Decimal context cases recorded from Python | 6 |
| `src/protobase/decimalmath.st` | `PBDecimalMath`: Python's exact and division contexts | 6 |
| `src/protobase/evaluate.st` | `PBExpressionEvaluator`: `evaluate`, `fold_terms`, kinds | 7 |
| `src/protobase/catalogmodel.st` | `PBCatalogModel`: `check_model`, `from_atoms`, `canonical_form` | 8 |
| `src/protobase/compose.st` | `PBComposition`: `compose_modules`, `describe`, `linearization`, `subtypes` | 8 |
| `src/protobase/statements.st` | `PBStatements`: composition, `in_force`, `applicable`, `view` | 9 |
| `src/protobase/migrations.st` | `PBMigrations`: `stored_migrations`, `applies`, `convert`, `is_retired` | 10 |
| `src/protobase/semstore.st` | `PBSemanticStore`: `verified_model`, the loading rule | 11 |
| `src/protobase/semsession.st` | `PBSemanticSession`: the data-form session | 11-15 |
| `src/protobase/entities.st` | `PBEntityReader`, `PBEntityRecord` (generic D110 and semantic record class), roles, members, aggregates | 12a, 12b |
| `src/protobase/validtime.st` | `PBPeriods`, identity, `valid_at`, lineage | 13 |
| `src/protobase/semquery.st` | the query engine: `check_query`, origins, `where`, `select`, `order`, `limit`, `aggregate`, `group_by`, `to_planner` | 14a, 14b |
| `src/protobase/semdiag.st` | refusals before reading, kinds, caveats, `definition_changes`, unit findings | 15 |
| `tests/interop/rc6_semantic_replay.sh`, `_st_rc6_semantic_replay.st`, `compare_semantic.py`, `rc6_refusal_texts.tsv` | the replay of the recorded corpus, compared strictly | 16 |
| `src/protobase/semjson.st` | `PBSemanticJson`: `to_json`, `from_json` | 18 |
| `src/protobase/agentread.st` | `PBAgentRead`: agent `describe`, `list_entities`, `query` with withholding; `verbalization` | 18 |
| `tools/step6.st`, `tools/step6.sh` | the step-6 command of handoff :110 | 18 |
| `src/protobase/model.st` | `PBModelView`, `PBEntityVersion`, `PBDescription`, `PBDescribedElement`, `PBModelAnswer` | 19 |
| `src/protobase/modelquery.st` | `PBModelQuery`, `PBAttr` additions, `PBAggregates` | 19 |
| `src/protobase.st` | import order: the new files after `transactions`, in the order of this table | 6-19 |
| `tests/docs/model_glossary_order.sh`, `tutorial_chapters_sync.sh` | guard carries | 3 |
| `docs/tutorial/model/03-*.md` to `06-*.md`, `examples/model/03_*` to `06_*` | chapters M3 to M6 and their programs | 4, 5, 20 |
| `docs/tutorial/model/reviews/2026-12-phase3.md` | learner review | 21 |
| `bench/semantic_read.st`, `bench/run_semantic_read.sh` | self-reporting bench of entity reads and queries | 22 |

---

## Tasks before the gate (1-16): they need no spelling decision

### Task 1: The rc6 test checklists of the phase, and the section rows

**Files:**
- Create:
  - `tests/unit/semantic_checklist.tsv` and `.sh`;
  - `tests/unit/statements_checklist.tsv` and `.sh`;
  - `tests/unit/migrations_checklist.tsv` and `.sh`;
  - `tests/unit/agent_checklist.tsv` and `.sh`.
- Modify:
  - `tests/unit/declarations_checklist.tsv` (its 63 `deferred phase-3` rows);
  - `tests/conformance/rc6_sections.tsv`;
  - `tests/run_tests.sh` (`TOOLING`, if a new non-test script needs listing).

**Interfaces:**
- Consumes: `tests/lib/checklist_rows.sh` (`checklist_prepare`, `checklist_list`, `checklist_run`), and `tests/unit/declarations_checklist.sh` as the model.
- Produces: four checklists, run as `tests/unit/<area>_checklist.sh`, with strict mode `PHASE3_FINAL=1`. Under strict mode, rows deferred to `phase-5` or `phase-6` stay. Rows deferred to a task of this plan are errors.

**Areas.** Each file belongs to exactly one checklist.
- **semantic** (28 files, 618 functions):
  - `test_semantic_` catalog_store, relations, extent, query_keys, empty_aggregates, expression_kinds, static_kinds, diagnostics, unknown, valid_time, lineage, relationship_identity, relationship_rules, rules, audits, constraints, uml, value_types, intents, history_verifier, tutorial_modules and erp_experiment;
  - `test_catalog_atoms.py`;
  - `tests/conformance/test_catalog_cross_language.py`;
  - the concurrency files extent, install, intents and value_types.
- **statements** (13 files, 257 functions): `test_semantic_` statements, statement_kinds, statement_cache, definition_changes, caveat_dependencies, concept_names, concept_audit, data_modules, data_types and notes, plus the concurrency files statements, data_modules and concept_audit.
- **migrations** (6 files, 116 functions): migrations, backfill, promotion, promotion_restart, `tests/property/test_semantic_migration_property.py`, and the promotion concurrency file.
- **agent** (7 files): agent_experiment, agent_history, agent_writes, `test_agent_evaluate`, `test_agent_operations`, `test_agent_proposal_cap` and the integration `test_agent_mcp`.
- **Other history files.** `test_history_links`, `test_history_retention` and `test_history_readers` join **semantic**, unless an existing checklist already lists them (Step 1 checks with grep; at planning time none did).

**Statuses.** Status rules are those of `checklist_rows.sh`.
- `deferred <task>` names a task of this plan (`2` to `22`, letters included).
- `deferred phase-5` is for a write: create, update, install, promote, backfill, audit-as-write or `declare_type` as a write.
- `deferred phase-6` is for the agent, reports, coverage and MCP.
- `n/a` takes one of:
  - `Python-only API` (pickling, Python callables, `inspect`);
  - `deviation: P3-<n>`;
  - `deviation: P2-<n>`.
- A test that writes in order to set up a read is deferred to the read's task. The port builds the space with Python (as the corpus does) or reads a recorded space.

- [ ] **Step 1: Write the four `.sh` checkers** by copying `declarations_checklist.sh`'s structure. Set `TAG=v2.0.0rc6`, task range 2..22 with named tasks `phase-5 phase-6`, and strict mode `PHASE3_FINAL`. Run each checker with an empty TSV. Expected: FAIL listing every function, missing (the checker works).
- [ ] **Step 2: Fill the four TSVs.** Read each test's body at the tag. Give each row its owning task by subject:
  - Decimal: 6;
  - evaluation and kinds: 7;
  - catalog, composition, canonical and `describe`: 8;
  - statements: 9;
  - migrations: 10;
  - loading rule, store and `list_entities`: 11;
  - fields, notes, unknown, D110 and implicit parents: 12a;
  - roles, members and aggregates: 12b;
  - identity, valid time and lineage: 13;
  - query shape: 14a;
  - aggregates and grouping: 14b;
  - refusals, caveats and history: 15;
  - the step-6 agent subset: 18.

  Write the reasons, at least six words each. Run the four checkers. Expected: PASS, and printed counts.
- [ ] **Step 3: Reassign the 63 `deferred phase-3` rows of `declarations_checklist.tsv`** to tasks of this plan by the same rule. Extend `declarations_checklist.sh` to accept tasks of this plan's file (a second plan path), and add `PHASE3_FINAL`. Run it. Expected: PASS.
- [ ] **Step 4: `rc6_sections.tsv`.** Add `catalog_database.canonical 3 planned:8`. Change the existing phase-3 rows from `-` to `planned:<task>`:
  - `expressions`: 7;
  - the canonical rows: 8, or the task Not-confirmed item 1 settles.

  Run `tests/conformance/rc6_sections.sh` (non-strict). Expected: PASS.
- [ ] **Step 5:** Commit `Phase 3: rc6 test checklists of the semantic read area`. In the body, list the counts per checklist and status.

### Task 2: Record what Python answers over the corpus

**Files:**
- Create:
  - `tests/interop/py_rc6_semantic_record.py`;
  - `tests/conformance/fetch_semantic_answers.sh`;
  - `tests/conformance/vectors-semantic-answers/` (`answers.jsonl` per space, `index.json`).
- Modify:
  - `tests/interop/py_rc6_corpus.py` (an opt-in `--record-semantic` hook; the existing corpus output stays byte-identical without it);
  - `tests/run_tests.sh` (`TOOLING`).

**Interfaces:**
- Consumes:
  - the corpus generator;
  - rc6 `SemanticSession.describe`, `list_entities`, `query`, `version`, `verified_queries`, `catalog` and `lineage`;
  - `docs/kit/semantic/queries.py`.
- Produces one JSON object per line, with these keys:
  - `space` (path relative to the corpus root);
  - `database`;
  - `ref` (base64) and `number`;
  - `call` (`describe` | `describe_qualified` | `list_entities` | `query` | `catalog` | `verified_queries` | `lineage`);
  - `args` (`to_json` forms; a query tree as given);
  - `members` (bool);
  - `answer` (`to_json` of the answer), or `refusal` (`{"class", "text"}`);
  - `source` (script and line);
  - `pending_writes` (bool; Not-confirmed item 3).

  The recorder also produces three sweeps:
  - `describe` of every type of every verified catalog in every corpus database, and `list_entities()`;
  - every tree of `queries.py`, run on its database at its head version;
  - the step-6 output of `python -m proto_db.agent.step6` on the demo space, with its canonical bytes.

- [ ] **Step 1: Write the hook.** In the `--run-script` and `--run-kit` processes, wrap `SemanticSession.describe`, `list_entities`, `query`, `verified_queries` and `lineage` with a pass-through recorder. It records the call and returns Python's own result unchanged, so the chapters still print and self-check.
- [ ] **Step 2: Settle Not-confirmed item 3.** Decide how pending writes are detected, implement it, and write the rule in the module docstring.
- [ ] **Step 3: Run the generator with the hook** into `mktemp -d`. After the run, open every recorded `ref` with `Database.snapshot_at` (Not-confirmed item 2). Fail on any ref that cannot be opened.
- [ ] **Step 4: Write `fetch_semantic_answers.sh`.** Pin the call counts per space and per kind, the count of `pending_writes` calls and the SHA-256 of each file. The spaces are regenerated by the existing corpus path (not vendored); only the answers are vendored. Rerunning the recorder must give identical files: a second run is diffed in the script. A nondeterministic answer is a finding to fix in the recorder (for example by sorting a dictionary Python iterates in insertion order), never a field to drop.
- [ ] **Step 5:** Commit `Phase 3: recorded rc6 semantic answers over the corpus`. In the body, put the counts:
  - answers recorded;
  - refusals;
  - `pending_writes` calls, which are the input to gate Q5;
  - calls on `library_model` or `erp_priced` spaces, which are the input to gate Q4.

### Task 3: Documentation carries, the description object in M0-M2, rulings

**Files:**
- Modify:
  - `tests/docs/model_glossary_order.sh` (blockquote and list prefixes; inline code and fences, per its header comment);
  - `tests/docs/tutorial_chapters_sync.sh` (rule 4 must not demand Smalltalk guard lines in `.sh` or `.py` programs);
  - the 11 idiom sites:
    - `examples/model/00_why_a_model_1_simple.st:27`, `00_why_a_model_3_edge.st:41,44`;
    - `01_ask_the_model_2_realistic.st:29,33`, `01_ask_the_model_3_edge.st:33`;
    - `02_things_and_kinds_*` (:32, :41);
    - the matching code blocks of `docs/tutorial/model/00-*.md`, `01-*.md` and `02-*.md`;
  - `docs/decisions.md` (P3-1 Decimal in protoBaseST, P3-2 `describe:` of an unknown name raises `PBValidationError`, P3-3 the description object);
  - `docs/superpowers/specs/2026-12-18-read-api-sketch.md` (section 6: points 3, 4, 6, 7, 9 and 10, "answered by the phase-3 plan, pending the gate").

**Interfaces:**
- Consumes: S3-D.
- Produces: M0 to M2 written in the description object's spelling (the programs stay guarded until Task 20), and guards that hold for M3 to M6.

- [ ] **Step 1: Failing guard tests.**
  - Add cases to the guards' self-tests (or create `tests/docs/guard_selftests.sh`, if none exists): a glossary term first used inside a `> ` blockquote or a `- ` list item before its definition must fail; one inside inline code or a fence must not fail; a `.sh` program with no Smalltalk guard line must pass rule 4.
  - Run them. Expected: FAIL.
- [ ] **Step 2: Fix both guards.** Run the self-tests. Expected: PASS.
- [ ] **Step 3: Rewrite the 11 sites** to `(view describe: X) attributeNamed: 'name'` (and `roleNamed:`). Keep the chapters' prose consistent: the "Ask the model" section shows the object, and `asDictionary` is named once as the data form.
- [ ] **Step 4:** Run `tests/docs/model_glossary_order.sh && tests/docs/tutorial_chapters_sync.sh && tests/docs/markdown_anchors.sh`. Expected: PASS.
- [ ] **Step 5:** Write decision rows P3-1 to P3-3. The P3-2 text cites `session.py:457` and the M1 edge program. Commit `docs: description object in M0-M2, guard carries fixed, P3-1..P3-3`.

### Task 4: Draft chapters M3 (relations and roles) and M4 (what is computed)

**Files:**
- Create:
  - `docs/tutorial/model/03-relations-and-roles.md`;
  - `docs/tutorial/model/04-what-is-computed.md`;
  - `examples/model/03_relations_and_roles_{1_simple,2_realistic,3_edge,exercises}.st`;
  - `examples/model/04_what_is_computed_{...}.st`.
- Modify: `docs/tutorial/model/README.md`, `docs/tutorial/model/glossary.md`, `tests/docs/pending_selectors.tsv`.

**Interfaces:**
- Consumes:
  - the read API sketch plus S3-A, S3-Q, S3-D and S3-P;
  - spec section 7.5 (the chapter pattern);
  - `examples/model/build_erp.py` (`PROTOBASEST_MODEL_ERP`).
- Produces two chapters in the 7.5 pattern:
  1. problem, then concept;
  2. three runnable examples and exercises, each self-checking;
  3. "Ask the model";
  4. "the copy that drifts";
  5. "Python's side";
  6. exercises;
  7. "what this does not do".

  Programs carry the P0-2 guard lines ("PENDING: phase 3 ..." and `'SKIP: pending phase 3'`). Every selector not yet implemented is listed in `pending_selectors.tsv` with task 19 or 20.

**Content.**
- **M3:**
  - `one` and `many` ends;
  - roles that answer a version or its members;
  - a version-bound role (`erp.Quote recipient`, `binding="version"`);
  - an identified relationship as the edge (D108, `erp.PriceAgreement`).
- **M4:**
  - a catalog `Computed` (`erp.Opportunity expected`, `amount * probability`);
  - a maintained `Aggregate` (`erp.SalesOrder total`, read as stored);
  - exact decimals and the `/` rule (D89);
  - the Python-computed refusal (S3-P) as the edge.
- Mark the terms parent, base and inherited `glossary-ok` where M3 or M4 uses them before the glossary does (phase-2 carry).

- [ ] **Step 1:** Write each chapter's text, then its programs. Every program asserts its printed results with the `EXPECT` convention.
- [ ] **Step 2:** Run the three doc guards and `tests/docs/reference_selectors.sh`. Expected: PASS. The programs report SKIP under `tests/run_tests.sh examples/model`.
- [ ] **Step 3:** Commit `docs: draft chapters M3 and M4 of the model track`.

### Task 5: Draft chapters M5 (asking well) and M6 (history)

**Files:** as in Task 4, for `05-asking-well.md` and `06-history.md` and their programs.

**Content.**
- **M5:**
  - `where` and `orderBy:`;
  - grouping and aggregates;
  - `isIn:`, `isMissing`, `isUnknown` and `hasNoValue` (unknown and no value as values);
  - a refusal before reading (a date compared with a text);
  - an `undeclared_value` diagnostic;
  - the `valid_time_unrestricted` caveat.
- **M6:**
  - `snapshotAt:` and the version a model reads;
  - definitions as of a version (one cell read at two versions);
  - read-time migration conversion (D106);
  - `since:` and its `definition_changed` caveat (D105);
  - `validAt:` and lineage (`lineageOf:`).

  "History" in M6 means the read history of versions, not the agent `history` operation (phase 6). The chapter's "what this does not do" section says so.

- [ ] **Steps 1-3** as in Task 4. Commit `docs: draft chapters M5 and M6 of the model track`.

### Task 6: Exact Decimal arithmetic

**Files:**
- Create:
  - `tests/interop/py_rc6_decimal_vectors.py`;
  - `tests/conformance/fetch_decimal_vectors.sh`;
  - `tests/conformance/vectors-decimal/cases.json`;
  - `src/protobase/decimalmath.st`;
  - `tests/unit/decimal_math.st`.
- Modify:
  - `src/protobase.st`;
  - `src/protobase/exprtext.st` (`:422-448`: its default-context logic calls `PBDecimalMath`; one copy only);
  - `docs/reference.md` ("Values").

**Interfaces:**
- Consumes: protoST `Decimal` (parse, compare, print, and its coefficient and exponent accessors; read `lib/decimal.st` in protoST 0.17.6 for their names).
- Produces:
  - `PBDecimalMath class >> exactAdd: a to: b`, `exactSubtract: b from: a`, `exactMultiply: a by: b`. Each answers a Decimal, or signals `PBDecimalTrap` with `kind` (`#inexact`, `#rounded` or `#overflow`) and Python's message text.
  - `PBDecimalMath class >> divide: a by: b`. It divides at 28 digits with `ROUND_HALF_EVEN` and the Emax and Emin traps, and signals `PBDecimalTrap` `#divisionByZero` or `#invalidOperation` as Python's context does.
  - `PBDecimalMath class >> fromInteger: n` and `quantizeExponentOf:`, only as `expressions.py` uses them.

- [ ] **Step 1: Record the cases.** The recorder covers:
  - add, subtract and multiply over mixed exponents (`2.00 + 1`, `771.00 * 0.5`);
  - very large coefficients (no rounding in the exact context);
  - an exact-context trap of each kind;
  - divisions that terminate and do not terminate, a half-even tie, results at Emax and Emin, division by zero, and `0/0`;
  - negative zero.

  Every case is `{op, a, b, result | trap}`, with `str()` forms. Commit the vectors with the fetch script (count and SHA-256).
- [ ] **Step 2: Failing test.** `tests/unit/decimal_math.st` reads every case and compares `printString` with the recorded `str()`, and trap kinds and texts. Run `tests/run_tests.sh tests/unit/decimal_math.st`. Expected: FAIL (class missing).
- [ ] **Step 3: Implement** `PBDecimalMath` with integer coefficient arithmetic. Division follows the General Decimal Arithmetic algorithm that Python's `decimal` implements: scale, divide as integers, round half even at 28 significant digits, then check the exponent bounds. Route `exprtext.st`'s context code through it.
- [ ] **Step 4: Run.** Expected: PASS, all cases.
- [ ] **Step 5:** Update `reference.md` and the semantic checklist rows of Task 6 (if any; the Decimal subject is mostly in `test_semantic_expressions`, under the declarations checklist). Commit `Exact Decimal arithmetic in Python's two contexts (P3-1)`.

### Task 7: The expression evaluator and kinds

**Files:**
- Create: `src/protobase/evaluate.st`, `tests/conformance/rc6_expressions.st`, `tests/unit/expression_evaluate.st`.
- Modify:
  - `src/protobase.st`;
  - `src/protobase/declarations.st` (P2-15's refusal of text-form computed values is removed; the Python-callable refusal of S3-P is added);
  - `tests/unit/declarations_checklist.tsv` (rows of Task 7);
  - `tests/conformance/rc6_sections.tsv` (`expressions 3 tests/conformance/rc6_expressions.st`);
  - `docs/not-done.md` (:115-135, the `erp_crm` label carry, and :256-260), `docs/reference.md`, `docs/decisions.md` (P3-4: S3-P text), `CHANGELOG.md`.

**Interfaces:**
- Consumes:
  - `PBExpressionText` (the parsed tree, `dependencies`);
  - `PBDecimalMath`;
  - `PBUnknown default` and `PBNoValue default` (values.st:302);
  - `PBEnum`.
- Produces:
  - `PBExpressionEvaluator class >> evaluate: anAst element: aValueOrRecord cells: aDictionaryOrNil defaults: aDictionaryOrNil reader: aBlockOrNil`. It answers the value as `expressions.evaluate` :483 does. D28: a comparison across kinds is false. R265: an absent root has no members. Unknown and no value propagate as rc6 propagates them.
  - `PBExpressionEvaluator class >> foldTerms: anAst` (:760) and `toPlanner: anAst schema: aSchema` (:831). The latter answers a `PBQuery` term tree, or nil when the planner cannot take it.
  - `PBKinds class >> kindOf: aValue`, `inKind:value:`, `checkKinds: anAst schema: aSchema`, which answers the refusals list of `kinds.query_refusals`.

- [ ] **Step 1: Failing test.** `rc6_expressions.st` runs all 119 `expressions` entries of `tests/conformance/rc6/manifest.json`: 111 plain, 5 with `cells` and 3 with `defaults`. It compares each result with `expected`, decoded (a Decimal by its text, so the exponent counts). Expected: FAIL.
- [ ] **Step 2: Implement** `evaluate`, `fold_terms`, `to_planner` and kinds. Port the rc6 unit tests deferred to Task 7 into `tests/unit/expression_evaluate.st`, one check label per row, and mark them `ported`.
- [ ] **Step 3: The `erp_crm` label carry.** The method-answer vectors that phase 2 refused (the label reads the Computed `expected`) are now evaluated. Extend `tests/conformance/rc6_method_answers.st`  so that those cases answer the recorded values. Remove the refusal from `not-done.md`.
- [ ] **Step 4: S3-P.** `tests/unit/expression_evaluate.st` declares a computed attribute whose recorded catalog marks it as Python-defined. Use the rc6 unit fixtures' form (`acme_lambda_total`, `acme_via_python`, `acme_deep_python`): read their stored items from a space that Task 2's recorder builds from those fixtures. Assert the S3-P text for a read, for a query part and for an aggregate.
- [ ] **Step 5: Run** the two tests, `tests/unit/declarations_checklist.sh` and `tests/conformance/rc6_sections.sh`. Expected: PASS.
- [ ] **Step 6:** Commit `Expression evaluation and kinds; 119 rc6 expression vectors pass`.

### Task 8: The catalog model, the composition, the canonical form

**Files:**
- Create:
  - `src/protobase/catalogmodel.st`, `src/protobase/compose.st`;
  - `tests/conformance/rc6_canonical.st`, `tests/unit/catalog_model.st`, `tests/unit/compose_describe.st`.
- Modify:
  - `src/protobase/notation.st` (remove `_isReadableCatalog:` and call `PBCatalogModel check:`; the phase-2 carry merges the two readers into `PBCatalogItems`);
  - `src/protobase/catalogitems.st`;
  - `docs/deviations.md` (:680-698: the `check_model` deviation is removed; the in-memory `module_set` `KeyError` row is re-checked and either removed or kept with its reason);
  - `tests/conformance/rc6_sections.tsv`, `docs/reference.md`, `CHANGELOG.md`.

**Interfaces:**
- Consumes: `PBCatalogItems` (`moduleItemsIn:`, `moduleItem:in:`, `plain:`, `stored:matches:`), the catalog record classes of `catalog.st` (aliases 22-39), the S1-D declaration classes, `PBCodec`.
- Produces:
  - `PBCatalogModel class >> fromAtoms: aSnapshot` (`from_atoms` :537), answering the neutral model as Dictionaries;
  - `check: aModel`, which signals `PBValidationError` with rc6's text (`check_model` :182);
  - `canonicalBytes: aModel`, the ByteArray of `canonical_form` :687.
  - `PBComposition class >> composeModules: aModuleItemList`, `describe: typeName in: aModel notes: n conflicts: c` (`compose.describe` :1096; the keys of rc6's dictionary in the order rc6 inserts them), `linearizationOf:in:`, `subtypesOf:in:` and `describeEnumeration:in:`.

- [ ] **Step 1: Settle Not-confirmed item 1.** Decode each canonical vector (`vectors/catalog/*canonical.msgpack`) with `PBCodec` in a probe. List the keys each holds, and write the owning task into `rc6_sections.tsv`.
- [ ] **Step 2: Failing test.** `rc6_canonical.st` rebuilds the model of each vector's space (`vectors/catalog/space` and the others of the manifest) and compares `canonicalBytes:` byte for byte with the vector. The rows owned here are `catalog_database.canonical` and the others that Step 1 assigns to Task 8. Expected: FAIL.
- [ ] **Step 3: Implement** `fromAtoms:`, `check:`, `canonicalBytes:` and the composition. Merge `_isReadableCatalog:` (phase-2 carry). The rc6 `TypeError`-during-`_super`-walk rule (phase-2 carry) belongs to `includes:`: when a descriptor signals during the walk, it answers false. Add the check `tests/unit/catalog_model.st` 'includes false when a descriptor fails during the super walk'.
- [ ] **Step 4:** `compose_describe.st` compares `PBComposition describe:` for every type of `catalog_model.json` and of the corpus catalogs with Task 2's `describe` records. At this layer only `compose.describe`'s keys are compared; the session's extra keys belong to Tasks 9-11. Port the rows of Task 8.
- [ ] **Step 5: Run** the three tests, the semantic and declarations checklists, and `rc6_sections.sh`. Expected: PASS.
- [ ] **Step 6:** Commit `Catalog model, composition and the canonical form, byte for byte`.

### Task 9: Statements as of a version

**Files:**
- Create: `src/protobase/statements.st`, `tests/unit/statements_read.st`, `tests/unit/semantic_as_of.st` (first half).
- Modify: `tests/unit/statements_checklist.tsv`, `tests/conformance/rc6_sections.tsv` (`statements.canonical` and `promote_note.canonical` if Task 8 Step 1 assigned them here), `docs/reference.md`.

**Interfaces:**
- Consumes: `PBCatalogModel`, `PBComposition`, the statement records (alias of `StatementRecord`), `PBExpressionEvaluator` (to read verified-query trees).
- Produces `PBStatements class >>` with these selectors:
  - `itemsIn: aSnapshot` (`statement_items` :1685);
  - `compose: items into: aModel` (:1643);
  - `inForce: items`;
  - `applicable: items subject: s kind: k qualifiers: q`;
  - `view: items qualifiers: q codeModel: m`, answering `{model, notes, conflicts, hidden_labels}`;
  - `qualifiedConcepts: items`;
  - `verifiedQueriesOf: typeName in: items`.

  Each is as of the snapshot's version: no state outlives a call.

- [ ] **Step 1: Failing tests.**
  - `statements_read.st` ports the read rows of `statements_checklist.tsv` deferred to Task 9.
  - `semantic_as_of.st` reads one subject's notes at two versions of a corpus space where a statement changed between them, and compares each with Task 2's `describe` record at that ref.
  - Expected: FAIL.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run.** Also run `rc6_canonical.st` for the canonical rows owned here. Expected: PASS.
- [ ] **Step 4:** Commit `Statements as of a version: composition, in force, views`.

### Task 10: Migrations at read time

**Files:**
- Create: `src/protobase/migrations.st`, `tests/conformance/rc6_migrations_read.st`, `tests/unit/migrations_read.st`.
- Modify: `tests/unit/migrations_checklist.tsv`, `rc6_sections.tsv` (`migrations.canonical`), `docs/reference.md`.

**Interfaces:**
- Consumes: `PBStatements` (`stored_migrations`), `PBCatalogModel`, `PBEnum`.
- Produces `PBMigrations class >>` with these selectors:
  - `storedIn: aSnapshot`;
  - `applies: aMigration to: typeName in: aModel`;
  - `convert: aValue field: f type: t migrations: m` (`convert` :335, D106);
  - `isRetired: anEntityModel`;
  - `subjectType: subject in: entities`;
  - `describedMigrationsOf: typeName in: aModel` (the `migrations` key of `session.describe`).

- [ ] **Step 1: Failing tests.**
  - `rc6_migrations_read.st` reads the `migrations` vector space and every corpus space of semantic chapter 11. It compares each converted value and each `describe` `migrations` key with the recorded answers.
  - `migrations_read.st` ports the read rows of Task 10.
  - Expected: FAIL.
- [ ] **Step 2: Implement.** **Step 3: Run.** Expected: PASS.
- [ ] **Step 4:** Commit `Migrations at read time: conversion, retired types, described migrations`.

### Task 11: The loading rule and the data-form session

**Files:**
- Create: `src/protobase/semstore.st`, `src/protobase/semsession.st`, `tests/unit/semantic_loading.st`, `tests/interop/rc6_semantic_loading.sh`.
- Modify:
  - `src/protobase/space.st` or `transactions.st`: only the accessor `aSnapshot semanticSession` (one line each; no other change);
  - `docs/not-done.md` (:256-260);
  - `docs/deviations.md`;
  - `docs/reference.md`.

**Interfaces:**
- Consumes:
  - the registry of phase 2 (`aSnapshot registry`, `PBSpaceRegistries`, the missing-module refusal P2-2);
  - `PBCatalogModel`, `PBStatements` and `PBMigrations`.
- Produces:
  - `PBSemanticStore class >> verifiedModelOf: aSnapshot` (`store.verified_model` :541). It applies the loading rule: the coverage checks (D87), R263's refusal, and a listed module with no Smalltalk version refused (R-P4, P2-2's timing).
  - `PBSemanticSession` (`aSnapshot semanticSession`), with these selectors:
    - `catalog`;
    - `describe: t` and `describe: t qualifiers: q`, with the session's extra keys of `session.py:457` (`migrations`, `key_level`, `reports`, `write_reports`, `not_computed`);
    - `listEntities` and `listEntities: filter`;
    - `version`, answering a Dictionary `number`/`ref`;
    - `verifiedQueriesOf: t`;
    - `statementView: q`.

    All answers are Python's data forms. The session computes on every call (P2-17). Repeated reads in one session must also be cheap. If Task 22's figures need it, a model cache keyed by the snapshot's version is permitted under the Global Constraints rule.

- [ ] **Step 1: Failing tests.**
  - `semantic_loading.st` ports the store and loading-rule rows (`test_semantic_catalog_store`).
  - `rc6_semantic_loading.sh` opens every corpus database and compares `describe:` of every type, and `listEntities`, with Task 2's records (all keys).
  - The refusal cases (a module without a Smalltalk version; a catalog that fails `check_model`) compare their texts through `rc6_refusal_texts.tsv`, which this task creates.
  - Expected: FAIL.
- [ ] **Step 2: Implement.** **Step 3: Run.** Expected: PASS.
- [ ] **Step 4:** Commit `The loading rule and the semantic session's data form`.

### Task 12a: Entity versions: fields, defaults, notes, unknown, D110 records, implicit parents

**Files:**
- Create: `src/protobase/entities.st`, `tests/unit/entity_read_fields.st`, `tests/interop/rc6_corpus_implicit_parents.sh`.
- Modify:
  - `src/protobase/catalog.st` or `values.st`: entity atoms decode as `PBEntityRecord` instead of `PBOpaqueAtom` when the verified catalog describes the type name;
  - `tests/interop/compare_resolution.py`: implicit parents compared, which ends the carry at `not-done.md:166-178`;
  - `docs/not-done.md`, `docs/deviations.md`, `docs/reference.md`.

**Interfaces:**
- Consumes: `PBResolution` (C3 over the parents), `PBSemanticSession`, `PBExpressionEvaluator` and `PBMigrations convert:`.
- Produces:
  - `PBEntityRecord`, one generic class for every semantic and D110 `data:` type. Its resolution parents are its persisted parents, then the type name, then the type's supertypes (`resolution.py:585-599`, `classes.py:540-541`). It has no instance variable per field; fields are read by name from the record.
  - `PBEntityReader class >> on: aSession`. Its instance selectors are `versionAt: cellName` (`Version` :663) and `attribute: name of: aVersion` (`Operations.attribute` :1293, in this order):
    1. an intent refuses through the registry; the text names the entity's type, which is the phase-2 typed-record carry;
    2. a role navigates (Task 12b);
    3. a catalog computed value is evaluated;
    4. a field is `record[name]` through the registry with the implicit parent.

    A default is answered for an absent field and nil when there is none. `PBUnknown` and `PBNoValue` are kept as stored. Notes come from `PBStatements`, and stored values are converted at read time.

- [ ] **Step 1: Failing tests.**
  - `entity_read_fields.st` ports the rows of Task 12a (`test_semantic_unknown`, `value_types`, `notes` read rows, `data_types` read rows, `intents` read rows).
  - `rc6_corpus_implicit_parents.sh` compares the resolution of every corpus entity record, implicit parents included, with Python.
  - Expected: FAIL.
- [ ] **Step 2: Implement.** **Step 3: Run.** Also run `tests/interop/rc6_corpus_resolution.sh` (phase 2), which must stay green with entity records no longer opaque. Expected: PASS.
- [ ] **Step 4:** Commit `Entity versions: fields, defaults, notes, unknown, D110 records, implicit parents`.

### Task 12b: Entity versions: roles, members, bound references, entry records, maintained aggregates

**Files:** Modify `src/protobase/entities.st`. Create `tests/unit/entity_read_roles.st`.

**Interfaces:**
- Consumes: Task 12a; the format's "Entity data" chapter (`docs/source/format-spec.rst` at the tag).
- Produces:
  - `PBEntityReader >> navigate: roleName from: aVersion` (:1319). A `one` role answers a version or nil. A `many` role answers `PBMembers` (`Members` :807), whose order is the traversal order: a Set by `hash_key`, a List as stored. An absent or nil end is empty.
  - Bound references (`binding="version"`) answer the bound version.
  - Entry records.
  - A maintained aggregate is read as stored and compared by value.

- [ ] **Step 1: Failing test.** Port the rows of Task 12b (`test_semantic_relations`, `empty_aggregates`, `relationship_rules` read rows). Expected: FAIL.
- [ ] **Step 2: Implement.** **Step 3: Run.** Expected: PASS.
- [ ] **Step 4:** Commit `Entity versions: roles, members, bound references, maintained aggregates`.

### Task 13: Relationship identity, valid time, lineage

**Files:** Create `src/protobase/validtime.st` and `tests/unit/valid_time_read.st`. Modify `entities.st` and `semsession.st`.

**Interfaces:**
- Produces:
  - `PBPeriods` (`Periods`), and `PBPeriods class >> holds: aRecordPeriod at: anInstant` (`period_holds`: `start <= valid_at < end`, an absent end being open);
  - identified relationships (D108; their atoms in cells of their own);
  - `PBSemanticSession >> lineageOf: aVersionOrCell` (:764, `resolve_lineage` :1118), with `~predecessors` and `~successors` in period order, then by cell name;
  - `validAt:` on a session (D111).
- Consumes: Tasks 12a and 12b.

- [ ] **Step 1: Failing test.** Port the rows of Task 13 (`test_semantic_valid_time`, `lineage`, `relationship_identity`). Add the recorded `lineage` calls of chapter 13a and `erp_unknown.py`. Expected: FAIL.
- [ ] **Step 2: Implement.** **Step 3: Run.** Expected: PASS.
- [ ] **Step 4:** Commit `Relationship identity, valid time and lineage`.

### Task 14a: The query engine: origins, where, select, order, limit, of_type

**Files:** Create `src/protobase/semquery.st` and `tests/unit/semantic_query_shape.st`. Modify `semsession.st`.

**Interfaces:**
- Consumes:
  - `PBEntityReader`;
  - `PBExpressionEvaluator toPlanner:` and the existing `PBQuery` planner (`query.st`, `planner.st`, `plans.st`);
  - `PBPeriods`.
- Produces:
  - `PBSemanticSession >> query: aTree` and `query: aTree members: aBoolean`. Each answers Python's dictionary `{rows, explain, version, query, terms}`, plus `members` and `diagnostics` when present (`query` :771, `Operations.query` :2299).
  - `PBSemanticQueryEngine` with `check: aTree` (`check_query` :2980), the origins `root`, `cell`, `via` and `extent` (D79, `_extent` :2547), and `where`, `select`, `of_type`, `order_by` and `limit`.
  - Rows are `{entity, type_name, values}` in traversal order.
  - The session's `valid_at` is applied as `_dated` applies it.

- [ ] **Step 1: Failing test.** Port the rows of Task 14a (`test_semantic_extent`, `query_keys`, the query-shape rows of `relations`). Replay the three `STEP6` trees and the `QUESTIONS` trees without aggregates against Task 2's records. Expected: FAIL.
- [ ] **Step 2: Implement.** **Step 3: Run.** Expected: PASS.
- [ ] **Step 4:** Commit `Semantic query engine: origins, filters, projection, order, limit`.

### Task 14b: The query engine: aggregates and grouping

**Files:** Modify `semquery.st`. Create `tests/unit/semantic_query_aggregate.st`.

**Interfaces:**
- Produces: `aggregate` (`sum`, `count`, `min`, `max`, `avg`), with Decimal exactness from `PBDecimalMath` (an `avg` divides in the division context); `group_by`; the arithmetic, `in`, `is_missing` and `/` terms in `where` and `select`; and aggregates over members with a period at `valid_at`.

- [ ] **Step 1: Failing test.** Port the rows of Task 14b. Replay every `QUESTIONS` and `ERP_QUESTIONS` tree with an aggregate or grouping, including the defined concept `booked_sales` (`["extent","erp.BusinessUnit"]`). Expected: FAIL.
- [ ] **Step 2: Implement.** **Step 3: Run.** Expected: PASS.
- [ ] **Step 4:** Commit `Semantic queries: aggregates and grouping, exact`.

### Task 15: Refusals before reading, caveats, diagnostics, history reads

**Files:** Create `src/protobase/semdiag.st` and `tests/unit/semantic_query_checks.st`. Modify `semquery.st`, `semsession.st` and `rc6_refusal_texts.tsv`.

**Interfaces:**
- Produces:
  - `refuse_before_reading` (kinds across a comparison, a value outside enforced `values`, `undeclared_value` warnings);
  - `unit_findings` (`mixed_units`, D102);
  - `rules.query_caveats` :692;
  - `valid_time_unrestricted` caveats;
  - `as_of`, refused unless it is the session's version (rc6's text, mapped);
  - `since`, which resolves the version and adds `definition_changed` caveats (`definition_changes` :880, D105);
  - the D101 `not_computed` reason;
  - `diagnose` :436, as far as `query` uses it.

- [ ] **Step 1: Failing test.** Port the rows of Task 15 (`test_semantic_diagnostics`, `expression_kinds`, `static_kinds`, `rules` read rows, `definition_changes` read rows, `caveat_dependencies`). Replay the recorded refusals and the trees with `as_of`, `since` and `valid_at`. Expected: FAIL.
- [ ] **Step 2: Implement.** **Step 3: Run.** Expected: PASS.
- [ ] **Step 4:** Commit `Semantic queries: refusals before reading, caveats, diagnostics, history`.

### Task 16: The corpus replay, compared strictly

**Files:**
- Create:
  - `tests/interop/rc6_semantic_replay.sh`;
  - `tests/interop/_st_rc6_semantic_replay.st`;
  - `tests/interop/compare_semantic.py`;
  - `tests/interop/compare_semantic_selftest.sh`.
- Modify: `tests/interop/rc6_refusal_texts.tsv`, and `docs/not-done.md` (the `pending_writes` list, counted).

**Interfaces:**
- Consumes:
  - Task 2's records;
  - the corpus spaces (regenerated by `py_rc6_corpus.py` into `mktemp -d`);
  - `PBSemanticSession` on `db snapshotAt: ref`.
- Produces a replay. For each recorded call it opens the space and database, takes `snapshotAt:` the ref, makes the call in its data form, and writes the result through a temporary JSON writer that `semjson.st` replaces in Task 18. Until then the writer lives in `_st_rc6_semantic_replay.st` and covers the same forms.
  - `compare_semantic.py --strict` compares decoded data. Keys and values must be equal, with the same JSON type (`1` is not `1.0`). Arrays must be in the same order. `explain` and `terms` are checked for presence only (Not-confirmed item 4, the handoff's rule).
  - A refusal compares class and text through the map.
  - Counts must be equal per space and per kind.
  - Calls with `pending_writes` are not replayed. They are listed by source line in `not-done.md` and counted against the pinned number, and gate Q5 decides them.

- [ ] **Step 1:** Self-tests first. One changed field, a reordered row, `1` versus `1.0`, a missing key and a different refusal text each make the comparator fail. Run them. Expected: PASS (the comparator fails each case).
- [ ] **Step 2:** Run the replay. Expected at first: differences. Fix each difference in the task file that owns the code: Tasks 7-15's files, with the fix commit naming the owning task. Never add a comparator exception.
- [ ] **Step 3:** Run it until it reports 0 differences, together with the recorded count. Expected: PASS.
- [ ] **Step 4:** Commit `rc6 semantic corpus replay: every recorded answer equal`. In the body, put the counts and the `pending_writes` count.

---

## The gate (Task 17): after the independent core, before the front end and the step-6 subset

### Task 17: The maintainer's answers on the spelling and the scope

**Files:**
- Modify:
  - `docs/decisions.md` (rows P3-5 and on, one per answer);
  - the read API sketch (section 6, its points answered);
  - the spec, section 6, if Q3 or Q4 moves scope (each change marked "moved by the gate answers of <date>, decision P3-n");
  - `.superpowers/sdd/2026-12-18-rc6-parity/progress.md`;
  - the checklists (rows reassigned by the answers).

The questions, asked in one message, each with this plan's recommendation:

1. **Q1 — Accessors: `doesNotUnderstand:` over the catalog (S3-A), or classes generated per type?** Recommended: `doesNotUnderstand:`, with names verbatim (underscores kept) and `respondsTo:` answering the catalog's names.
   - Why: the platform is late-binding, and the stored catalog is the single source of truth.
   - P2-18 already gives views this behaviour.
   - Generated classes would be a second copy of the model, which can drift ("the copy that drifts" of every chapter).
   - Cost if wrong: Task 19's `PBEntityVersion` only.
2. **Q2 — The query spelling S3-Q, the answer S3-R and the description object S3-D, as written?** Recommended: yes.
   - Why: they are the sketch's spelling, completed for the tree keys the corpus uses (`of_type`, `aggregate`, `group_by`, `as_of`, `since`, `valid_at`).
   - `asTree` equality gives a mechanical check against every recorded tree.
   - S3-D is the description object the maintainer accepted on 2026-12-18.
   - Cost if wrong: Tasks 19-20 and the chapter drafts' code blocks.
3. **Q3 — Bring the step-6 agent subset forward from phase 6 into this phase?** The subset is `to_json`/`from_json`, the agent-form `describe` (screening, `verbalization`, redaction, withholding), `list_entities` and catalog-mode `query`. Recommended: yes, as Task 18. Everything else of the agent (writes, history, experiment, MCP, `coverage`, `commit_report`, `check_answerable`) stays in phase 6.
   - Why: the acceptance's "the same JSON as `describe`" and step 6 are defined by `proto_db/agent/step6.py`, which builds its expected output from the agent operations, not from the session.
   - Without the subset the acceptance cannot be met.
4. **Q4 — Chapters 01a and 08 use script-local modules (`library_model`, `erp_priced`), which `not-done.md` says have no Smalltalk version "for good". Their printed queries are part of "every query the semantic tutorial prints".** Recommended: write Smalltalk versions as test fixtures under `tests/fixtures/modules/`, loaded only by the replay harness, and keep `src/protobase/modules/` without them.
   - Why: the acceptance then holds with no allowance.
   - The library stays free of tutorial-only modules.
   - The "for good" sentence in `not-done.md` becomes "not shipped; test fixtures only".
   - Cost: two small module files and their checks in Task 16's replay (re-run after this answer).
5. **Q5 — Recorded queries over a transaction with pending writes (counted in Task 2) cannot be answered by a read-only phase.** Recommended: defer them to phase 5, listed call by call in `not-done.md` and pinned by count, with phase 5's plan owning their replay.
   - Why: answering them needs the write path.
   - Answering them at the start version would give a different answer, which is a silent difference.
   - Listing them keeps them visible: a deferral, not an allowance.
6. **Q6 — The S3-P refusal text for a computed value defined in Python.** Recommended: `PBNotSupportedError` "The computed attribute '<name>' of '<type>' is defined in Python; protoBaseST does not evaluate Python", raised on evaluation only. `describe:` shows the attribute as rc6 does.
   - Why: spec section 6 requires a refusal naming the language.
   - It is consistent with P2-15's form.
   - The corpus has no such attribute outside rc6's unit fixtures, so no chapter is affected.
7. **Q7 (confirm or redirect) — Decimal arithmetic implemented in protoBaseST (P3-1, already built in Task 6), or asked of protoST?** Recommended: keep it in protoBaseST for 0.5.0, and offer protoST a proposal afterwards.
   - Why: the FAST milestone would otherwise wait on a protoST release.
   - The semantics are pinned by vectors, so a later swap is mechanical.

- [ ] **Step 1: Ask** the seven questions in one message, each with its recommendation, reason and cost if wrong. Record the maintainer's words verbatim.
- [ ] **Step 2: Record** rows P3-5 to P3-11 with why and cost. Update the sketch and, where scope moves, the spec.
- [ ] **Step 3: Reassign checklist rows.** For Q3, the agent rows of the subset move to `deferred 18`. For Q5, the `pending_writes` list moves to `phase-5`. Run the checklists. Expected: PASS.
- [ ] **Step 4:** Commit `Phase 3: the maintainer's answers recorded (P3-5..P3-11)`.

## After the gate (Tasks 18-22, run only once Task 17 is committed)

### Task 18: The JSON writer and the step-6 agent subset

**Files:**
- Create:
  - `src/protobase/semjson.st`, `src/protobase/agentread.st`;
  - `tools/step6.st`, `tools/step6.sh`;
  - `tests/interop/rc6_step6.sh`;
  - `tests/unit/agent_withholding.st`, `tests/unit/semantic_json.st`.
- Modify:
  - `tests/interop/_st_rc6_semantic_replay.st` (uses `PBSemanticJson`);
  - `tests/unit/agent_checklist.tsv`;
  - `docs/reference.md`, `CHANGELOG.md`.

**Interfaces:**
- Consumes: `PBSemanticSession`; `operations.py`'s `to_json`, `from_json`, `_described`, `list_entities` and `query` in catalog mode with withholding; `verbalize.py`.
- Produces:
  - `PBSemanticJson class >> toJson: aValue` (answers JSON-ready data), `fromJson: data kind: k`, and `writeJson: data on: aStream`.
  - `PBAgentRead class >> on: aSession`, with `describe: t`, `listEntities: filterOrNil` and `query: aTree`.
  - `PBSemanticSession >> verbalization: t`.
  - `tools/step6.sh --path SPACE --database NAME --out FILE [--canonical FILE]` (handoff :110, :134).

- [ ] **Step 1: Failing tests.**
  - `semantic_json.st` checks every form of handoff :52-60 (`"2.00"` keeps its exponent).
  - `agent_withholding.st` covers Review Focus 5.
  - `rc6_step6.sh` builds the demo space (`semantic_demo.py --workdir`) and runs `tools/step6.sh`. It then runs `PROTODB_ST_STEP6_DB=... PROTODB_ST_STEP6_OUTPUT=... PROTODB_ST_CANONICAL=... python -m pytest tests/conformance/test_catalog_cross_language.py` from a read-only use of the checkout (pytest with `-p no:cacheprovider` and `--basetemp` under `mktemp -d`, so nothing is written into the checkout). Finally it runs `PROTOBASEST_STEP6_CMD=tools/step6.sh python docs/kit/semantic/semantic_demo.py --workdir <tmp>`.
  - Expected: FAIL.
- [ ] **Step 2: Implement.** Port the agent rows of the subset.
- [ ] **Step 3: Run.** Re-run `rc6_semantic_replay.sh`. Expected: PASS: all 11 cross-language tests, and the demo's step 6 reports equal.
- [ ] **Step 4:** Commit `Step 6: JSON writer, agent-form describe and query, cross-language tests pass`.

### Task 19: The front end: model view, entity versions, the query spelling, the description object

**Files:**
- Create:
  - `src/protobase/model.st`, `src/protobase/modelquery.st`;
  - `tests/unit/model_view.st`;
  - `tests/interop/rc6_query_spelling.sh`, which checks that `asTree` round-trips every recorded tree.
- Modify:
  - `src/protobase/space.st` (`aSnapshot model`), `src/protobase/query.st` (`PBAttr` additions, if `PBAttr` lives there);
  - `tests/unit/_ivar_allowlist.txt`, `tests/docs/pending_selectors.tsv` (rows removed);
  - `docs/reference.md` (a "Semantic model (read side, 0.5.0)" section), `CHANGELOG.md`.

**Interfaces** (the sketch plus S3-A, S3-Q, S3-R, S3-D and the gate's answers):
- `aSnapshot model` answers a `PBModelView`, whose selectors are:
  - `entities`, `entitiesMatching:`;
  - `describe:`, `describe:qualifiers:`;
  - `verifiedQueriesOf:`, `version`, `versionRef`;
  - `entityAt:`, `from:via:`, `extentOf:`;
  - `query: aTree`;
  - `statementsAbout:`, `statementsAbout:kind:`;
  - `lineageOf:`, `validAt:`.
- `PBEntityVersion` has `at:`, `record`, `cell`, `=` and `hash` (by entity and record), and `doesNotUnderstand:` and `respondsTo:` per S3-A.
- `PBModelQuery` has the operators of the sketch and S3-Q, the terminals `asArray`, `do:`, `first`, `firstOrNil`, `members` and `answer`, and `asTree`.
- `PBAttr` and `PBAggregates` as in S3-Q.
- `PBDescription`, `PBDescribedElement` and `PBModelAnswer` as in S3-D and S3-R.

- [ ] **Step 1: Failing tests.**
  - `model_view.st` covers each selector, immutability (no setter answers a changed receiver), `=`/`hash`, and `doesNotUnderstand:` for a non-catalog selector.
  - `rc6_query_spelling.sh` writes each recorded tree's Smalltalk spelling, generated by a small printer in the test, then checks `asTree` against the tree and `answer asDictionary` against the recorded answer.
  - Expected: FAIL.
- [ ] **Step 2: Implement.** **Step 3: Run.** Expected: PASS.
- [ ] **Step 4:** Commit `The model view: entity versions, the query spelling, the description object`.

### Task 20: The model track runs: M0-M6 and M8 example 2

**Files:**
- Modify:
  - the 13 guarded programs of M0, M1, M2 and M8 (the P0-2 guard lines removed), and the M3 to M6 programs of Tasks 4 and 5 (guards removed);
  - `docs/tutorial/model/*.md` (code blocks to match, and any finding the runs reveal);
  - `tests/run_tests.sh` (`TOOLING`: the M8 example 2 entry, if it stays a tool);
  - `docs/not-done.md` (:340-353, the carries: the M8 Decimal `printString` `6000.0` check; the M2 edge running);
  - `CHANGELOG.md`.

**Interfaces:**
- Consumes: Task 19's API, `PROTOBASEST_MODEL_ERP`, `PROTOBASEST_MODEL_MODULES`.
- Produces: every program of M0-M6 and M8 runs and self-checks.

- [ ] **Step 1:** Remove the guard lines of one chapter at a time. Run `tests/run_tests.sh examples/model/<chapter>*`. Expected at first: some failures. Fix the cause in the library when the program follows the spelling, or in the program and chapter text when it does not. Each fix names its owner.
- [ ] **Step 2: Carries.**
  - M8 example 2: the Decimal prints as Python's `str` (`6000.0` is a finding: fix the print, or show the value in its exact form, as the decision row says).
  - M2 edge: no class `Opportunity` exists, and `ErpModelOpportunity` is present; this already holds, and the edge now runs.
  - The M1 `PBValidationError` edge (P3-2).
  - The `glossary-ok` markers in M3 to M7.
- [ ] **Step 3:** Run `tests/run_tests.sh examples/model`, then the guards `tests/docs/model_glossary_order.sh`, `tutorial_chapters_sync.sh`, `markdown_anchors.sh` and `reference_selectors.sh`. Expected: PASS, no SKIP among M0-M6 and M8.
- [ ] **Step 4:** Commit `Model track: chapters M0-M6 and M8 run`.

### Task 21: Learner review of M3-M6

**Files:** Create `docs/tutorial/model/reviews/2026-12-phase3.md`. Modify whatever the findings touch, plus `docs/decisions.md` (P3-n "learner review done") and `CHANGELOG.md`.

**Interfaces:**
- Consumes: the protocol of `docs/superpowers/plans/2026-12-18-phase0-docs-foundation.md`, Task 10 Step 1, as repeated by phase 2 Task 15.
- Produces: two verbatim reports, and a disposition per finding.

- [ ] **Step 1: Dispatch two reviewer subagents in parallel** (fresh, no other context), with phase 0's brief. Change only the reading list: `docs/concepts/README.md`, `docs/tutorial/model/README.md`, the glossary, then chapters `03` to `06`. The personas are those of spec 7.7:
  - a Smalltalker from the FAST audience who knows GemStone or Soil;
  - a programmer who knows some Python.

  Question 4 of the brief asks each persona to state, in their own words, what "the model" answers for an entity and how they would ask it. A vague or wrong answer is a finding against M3 or M5.
- [ ] **Step 2: Record** both reports verbatim.
- [ ] **Step 3: Fix or answer every finding** in the text. The review file lists, per finding, either the change (file:line) or the sentence that answers it.
- [ ] **Step 4:** Re-run the four doc guards and `tests/run_tests.sh examples/model`. Expected: PASS.
- [ ] **Step 5:** Commit `docs: learner review of chapters M3-M6, findings fixed`.

### Task 22: Phase 3 verification

**Files:**
- Create: `bench/semantic_read.st`, `bench/run_semantic_read.sh`.
- Modify: `CHANGELOG.md` (the phase-3 subsection read through), `docs/not-done.md` and `docs/deviations.md` ("Speed" and "Performance"), `.superpowers/sdd/2026-12-18-rc6-parity/progress.md`.

- [ ] **Step 1:** Run `STRICT=1 tests/conformance/rc6_sections.sh`, and `PHASE3_FINAL=1` on each of `tests/unit/semantic_checklist.sh`, `statements_checklist.sh`, `migrations_checklist.sh`, `agent_checklist.sh` and `declarations_checklist.sh`. Expected: PASS.
  - No row is deferred to a task of this plan.
  - Rows deferred to `phase-5` or `phase-6` stay.
  - Every phase-3 row of `rc6_sections.tsv` names a test.
- [ ] **Step 2:** Run the full default suite with both venvs: `tests/run_tests.sh`. Expected: 0 failed. Record the totals and the skips in the commit body; no model program may be among the skips.
  - No `--audit`: no file under `src/protobase/cluster/` changes. If one did, run `tests/run_tests.sh --audit` serially, after any running audit ends.
- [ ] **Step 3:** Run `tests/run_tests.sh tests/docs`. Expected: PASS.
- [ ] **Step 4: Perf** (hot paths added: an entity read through the catalog, and a semantic query).
  - `bench/semantic_read.st` self-reports the work done: entities read, attribute values summed with an exact Decimal total, and query rows counted. `run_semantic_read.sh` verifies those figures against Python's answer for the same database.
  - Run `perf stat -r 3` serially on an idle machine over:
    - (a) 10 000 `entityAt:` plus three attribute reads;
    - (b) 1 000 runs of `QUESTIONS`' grouped query;
    - (c) 1 000 `describe:` calls.
  - Record cycles and instructions in `docs/not-done.md` ("Speed"). There is no comparison claim with Python: different work, and per the feedback rule figures are not headlines.
  - If (c) or (a) shows the model rebuilt per call dominating, that is a finding for a follow-up task under the Global Constraints' cache rule, not a fix in this step.
- [ ] **Step 5:** Commit `Phase 3 of the rc6 parity programme verified`.

---

## Out of scope (and where it goes)

These go to **phase 5** (writes):
- every write of the semantic layer: `create`, updates, `install_module`, promotions, backfills, audits as writes, `declare_type` as a write, `supersede`;
- recorded queries over pending writes (gate Q5).

These go to **phase 6** (agent and reports):
- the rest of the agent operations: writes, `history`, the experiment, MCP, `coverage`, `commit_report`, `check_answerable`, `evaluate`.

These are not planned:
- **a model cache** beyond what Task 22's figures may justify (not-done, "Speed");
- **classes generated per type** (S3-A);
- **evaluating Python-defined computed values**, which is never done (S3-P).

## Self-review (done when the plan was written)

- **Spec phase 3, item by item:**
  - the eleven catalog types read and composed in load order with provenance: Task 8;
  - the canonical form byte for byte: Task 8, `rc6_canonical.st`; Tasks 9 and 10 for the statement and migration vectors;
  - entity cells, fields, `one`/`many`, bound references, entry records, maintained aggregates: Tasks 12a, 12b;
  - expressions with exact decimals and kinds (D89): Tasks 6, 7;
  - `describe`: Tasks 8, 11, 18;
  - the semantic queries (`group_by`, `order_by`, `limit`, `min`, `max`, `avg`, `/`, `in`, `is_missing`): Tasks 14a, 14b;
  - `extent` (D79): Task 14a;
  - history: Task 15 (`as_of`, `since`) and M6;
  - statements and definitions as of a version: Task 9 and `semantic_as_of.st`;
  - read-time migration (D106): Task 10;
  - notes, unknown and no value: Task 12a;
  - relationship identity, `valid_at`, lineage: Task 13;
  - definition-change caveats (D105): Task 15;
  - Python computed values described and refused: Task 7, S3-P, gate Q6;
  - D110 records through one generic class: Task 12a;
  - generated accessors and the query spelling: S3-A and S3-Q, gate Q1 and Q2, Task 19.
- **Acceptance:**
  - opens the demo and ERP databases: Task 11 `rc6_semantic_loading.sh`;
  - the same JSON as `describe`: Tasks 11, 16, 18;
  - every query of `queries.py`: Tasks 14a, 14b, 16, 18;
  - every query the semantic tutorial prints: Tasks 2, 16, gate Q4 and Q5;
  - expression vectors: Task 7;
  - M0-M6 run: Task 20.
- **Spec 8:**
  - vendored vectors, none skipped: Tasks 6, 7, 8;
  - recorded answers compared as decoded data: Tasks 2, 16;
  - one checklist per area (semantic, statements, migrations, agent; registry exists): Task 1, strict in Task 22;
  - self-reporting bench: Task 22.
- **Spec 7.4-7.7:** M3-M6 drafted early (Tasks 4, 5), run (Task 20), learner-reviewed (Task 21).
- **Spec 11:** the spelling designed here and reviewed at the gate before front-end code (Task 17 before Task 19).
- **Carries:**
  - `_isReadableCatalog:` merge and the `check_model` deviation: Task 8;
  - `erp_crm` label: Task 7;
  - typed-record intent name: Task 12a;
  - description object with 11 rewrites and a decision row: Task 3;
  - `PBValidationError` ruling: Task 3 (P3-2);
  - M2 edge: Task 20;
  - glossary guard gaps and the sync rule 4: Task 3;
  - `glossary-ok` in M3-M7: Tasks 4, 5, 20;
  - TypeError during `_super`: Task 8;
  - implicit parents of semantic classes and D110 records: Task 12a;
  - M8 Decimal print: Task 20.
- **Step scan:** every task has a failing test first, a run, an implementation, a run and a commit. Tasks 17 and 21 are a gate and a review, with recorded outputs instead.
- **Names across tasks:**
  - `PBDecimalMath` (6, 7, 14b);
  - `PBExpressionEvaluator` and `PBKinds` (7, 12a, 14a, 15);
  - `PBCatalogModel` and `PBComposition` (8-11);
  - `PBStatements` (9, 11, 12a);
  - `PBMigrations` (10-12a);
  - `PBSemanticStore` and `PBSemanticSession` (11-16, 18, 19);
  - `PBEntityReader`, `PBEntityRecord` and `PBMembers` (12a, 12b, 14a);
  - `PBPeriods` (13, 14b);
  - `PBSemanticQueryEngine` (14a, 14b, 15);
  - `PBSemanticJson` and `PBAgentRead` (18);
  - `PBModelView`, `PBEntityVersion`, `PBModelQuery`, `PBAttr`, `PBAggregates`, `PBDescription`, `PBDescribedElement` and `PBModelAnswer` (19, 20).
- **Review Focus:** 1 is tested in Task 6 (and 7); 2 in Task 8; 3 in Tasks 9, 10, 12a; 4 in Task 16; 5 in Task 18.
- **Proportion:** the code blocks are the samples the gate needs. Tasks give signatures, sources and assertions. The largest tasks (12a, 14a) are split along rc6's own function boundaries.
