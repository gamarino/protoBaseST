# Phase 3: The Semantic Layer, Read Side (FAST milestone), Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** protoBaseST reads the semantic layer of `proto_db` v2.0.0rc6 the way rc6 reads it. It must:
- open the demo database (`acme_sales`, `acme_delivery`) and the ERP tutorial databases;
- describe every entity with the data `describe` gives;
- answer every query of `docs/kit/semantic/queries.py` and every query the semantic tutorial prints;
- pass the expression vectors and the canonical-form vectors byte for byte;
- run model-track chapters M0 to M6.

**Architecture:** five layers, built bottom up.
1. **Values and evaluation:** exact Decimal arithmetic in Python's two contexts, and the expression evaluator.
2. **Catalog:** `check_model`, the composition, statements and migrations as of a version, the canonical form and the loading rule.
3. **Data form:** a semantic session whose answers are Python's dictionaries and lists. It covers entity reads, valid time, lineage, and the query engine with its refusals and caveats.
4. **Smalltalk front end:** model view, entity versions, the query spelling and the description object. These are thin objects over layer 3. They are designed in this plan and reviewed at the gate (Task 17) before any of them is coded.
5. **Step-6 agent subset:** the agent-form `describe`, `list_entities` and `query`. The kit's cross-language tests consume them.

Layers 1 to 3 take and give the data rc6 takes and gives: query trees and description dictionaries. Task 2b builds one JSON writer and one strict comparator. Every layer task compares its data with Python's answers recorded over the corpus in the same run (Task 2), before the spelling exists.

**Tech Stack:**
- protoST 0.17.x (floor unchanged) and protoIO.
- `proto_db` v2.0.0rc6 as the reference, read only: `/home/gamarino/Documentos/proyectos/ProtoBase`, tag `v2.0.0rc6`, commit `3b81342`.
  - The checkout itself sits one commit past the tag (`20bf8ef`). Read the tag, never the working tree.
- The rc6 venv (`tests/interop/env_rc6.sh`) for recorders and harnesses.
- bash test scripts under `tests/run_tests.sh`.

**Spec:** `docs/superpowers/specs/2026-12-18-rc6-parity-design.md`.
- Section 6 "Phase 3" is binding; sections 3, 4, 7, 8, 10 and 11 also apply.
- Read API sketch: `docs/superpowers/specs/2026-12-18-read-api-sketch.md`. It binds unless this plan records a change; the changes are in "The spelling" below.
- Decisions: `docs/decisions.md`, section 6.
  - Tasks 1 and 2 write no rows, so Task 3 is the first writer. It takes P3-1 to P3-4.
  - Every later task takes the next free P3 number at the moment it writes (pre-flight F16).
- Pre-flight: `.superpowers/sdd/2026-12-20-phase3-semantic-read/preflight.md`. Findings F1 to F27 and their rulings are folded into the tasks below.

---

## What the reference says (read while planning; cite these, do not paraphrase from memory)

Every path below is in the ProtoBase checkout at the tag. Read it with `git -C ../ProtoBase show v2.0.0rc6:<path>`.

- **Session surface** (`proto_db/semantic/session.py`):
  - `catalog` :451 answers a deep copy of the verified model.
  - `describe(type_name, qualifiers=)` :457 answers `compose.describe` plus:
    - `migrations`: the migrations in force about the type, a supertype or one of their elements.
    - `key_level`.
    - `reports` and `write_reports`, filtered through `rules.rule_name` by the type's constraints.
    - `not_computed`, set in a qualified view (`_mark_not_computed`, D101).
    - A type the catalog does not describe raises `ProtoValidationError`.
  - `statement_view` :533 and `_view` :540.
  - `verbalization` :554.
  - `verified_queries` :561.
  - `list_entities` :617. Retired types are skipped and the filter is case-folded.
  - `version` :640: `{"number", "ref"}`, with the ref in base64.
  - `lineage` :764.
  - `query` :771 and `_query` :801. In order they apply `check_query`, the session's `valid_at`, `refuse_before_reading`, the Operations and `unit_findings`. `diagnostics` appears only when it is not empty.
- **The catalog is verified on first use, not when the session is built** (`session.py:12`, `:221`). The verified model is memoized per session (`_model`).
  - `SemanticSession._verified` calls `store.verified_model(stored, registry, listed, key, statements)` (`proto_db/semantic/store.py:541`): the loading rule.
- **Composition** (`proto_db/semantic/compose.py`):
  - `compose` and `compose_modules`.
  - `module_contributions`, ported in phase 2 (P2-9).
  - `describe` :1096 and `describe_enumeration`.
  - `linearization` and `subtypes`.
- **Catalog model** (`proto_db/catalog/model.py`): `check_model` :182, `from_atoms` :537 and `canonical_form` :687.
  - The atom readers are in `proto_db/catalog/atoms.py`.
  - The statement record is alias 36, `proto_db.catalog.Statement`. Its protoBaseST class is `PBStatement` (`catalog.st`).
- **Statements** (`proto_db/semantic/statements.py`): `compose_statements` :1643, `statement_items` :1685, `applicable`, `in_force`, `view`, `qualified_concepts` and `stored_migrations`. `coverage` is a report and belongs to phase 6.
- **Migrations** (`proto_db/semantic/migrations.py`): `convert` :335 (read-time conversion, D78; rc6's D106 is the audit of a fallible conversion when a migration is accepted, a write), `applies`, `subject_type` and `is_retired`.
- **Entities** (`proto_db/semantic/entities.py`):
  - `Schema` :437 and `Version` :663.
  - `Members` :807 and `resolve_lineage` :1118.
  - `Operations.attribute` :1293 tries, in this order:
    1. an intent, resolved through the registry;
    2. a role, which navigates;
    3. a catalog computed attribute, which is evaluated;
    4. otherwise `record[name]`, through the registry with the semantic class's implicit parent.
  - `navigate` :1319, `query` :2299, `_extent` :2547 (D79) and `check_query` :2980.
  - `period_holds` and `Periods` (D109).
- **Expressions** (`proto_db/semantic/expressions.py`):
  - The Decimal contexts :72-98:
    - `+ - *` are exact: `prec=MAX_PREC`, with traps on Inexact, Rounded and Overflow.
    - Division works at 28 digits, `ROUND_HALF_EVEN`, with the Emax and Emin traps.
  - `evaluate` :483, `fold_terms` :760 and `to_planner` :831.
  - `agent_rules`, `total_rules` and `check_kinds`.
  - Kinds: `proto_db/semantic/kinds.py` (`in_kind`, `query_refusals`).
  - protoBaseST's `exprtext.st:422-448` is `PBExpressionText class >> _negated:`. It fixes in the default context: 28 digits and Etiny.
- **Rules and diagnostics:**
  - `proto_db/semantic/rules.py`: `query_caveats` :692, `definition_changes` :880 (D105), `effective_level` and `rule_name`.
  - `proto_db/semantic/diagnostics.py`: `diagnose` :436, `refuse_before_reading` and `unit_findings`.
  - `notes.py`: `usage`.
  - `verbalize.py`: `verbalize` :108.
  - `constraints.py`: `unenforced_reason` :737.
- **Implicit parents** (`proto_db/resolution.py:91-102`, `:585-599`; `proto_db/semantic/classes.py:540-541`):
  - An instance of a semantic class has its `__type_name__` as an implicit last parent, after its persisted parents, and then its supertypes.
  - D110 `data:` types: see `docs/kit/semantic/protoBaseST-handoff.md`, "Data types".
- **Step 6** (`proto_db/agent/step6.py`, 194 LOC):
  - The output is `{"describe": {type: description}, "queries": {name: {"query", "rows", "version": {"number"}}}}`.
  - The data is compared parsed. The canonical form is compared as bytes.
  - `explain`, `terms` and `ref` are "Python's own output, not defined by the format: neither written nor compared" (handoff :46-48).
  - Row order is traversal order: a Set end by `hash_key`, a List end in stored order (handoff :61-64).
  - Personal attributes never appear in rows.
  - The agent's `describe` is `_described` in `proto_db/agent/operations.py`. It screens reports, adds the `verbalization`, drops query notes, redacts notes, and screens verified queries through `_Withholding` and `_Strictest`.
  - The JSON forms are `to_json` and `from_json` in the same file.
  - Acceptance: handoff :100-136.
- **Corpus:**
  - `docs/kit/semantic/queries.py`: `STEP6` has 3 trees, `QUESTIONS` 20 (acme demo) and `ERP_QUESTIONS` 22 (`erp_experiment`).
  - The 21 chapter scripts in `examples/tutorial/semantic/*.py`.
  - The generator `tests/interop/py_rc6_corpus.py`, with `rc6_corpus_scripts.tsv` and `rc6_corpus_modules.tsv`.
  - The generator is not deterministic: cells are `<type>#uuid4().hex` (R260), and a space regenerated in a new run is another incarnation that `snapshotAt:` refuses.
- **rc6 tests of the area:** 43 `tests/unit/test_semantic_*.py` files, plus concurrency, property, integration and agent files, and the fixture modules under `tests/unit/semantic_modules/` (about 2160 LOC).
  - The venv archive holds no `tests/`.
  - Read rc6 tests with `git show`, or extract them with the recipe below.

**The rc6 test-extraction recipe (pre-flight F12).** Every task that runs or imports rc6 test code (fixture modules, pytest files) uses it. None runs code from the checkout's working tree.

```bash
RC6_TESTS="$(mktemp -d)"; trap 'rm -r -- "$RC6_TESTS"' EXIT
git -C "$PROTOBASE_REPO" archive v2.0.0rc6 tests | tar -x -C "$RC6_TESTS"
export PYTHONDONTWRITEBYTECODE=1
# run with the rc6 venv's python, PYTHONPATH="$PYTHONPATH_RC6:$RC6_TESTS/tests/unit" (fixtures),
# pytest with: -p no:cacheprovider --basetemp "$RC6_TESTS/pytest" --rootdir "$RC6_TESTS"
```

## Not confirmed while planning (each is settled by the task named, before its code)

1. **Which canonical vector needs which layer.** `statements.canonical`, `promote_note.canonical` and `data_extensions.canonical` may need the statement composition, and `migrations.canonical` needs migrations.
   - Task 8 Step 1 decodes each vector's catalog and records its keys.
   - A vector that needs statements or migrations passes in Task 9 or Task 10, and its `rc6_sections.tsv` row names that task's test.
2. **Whether the generated spaces keep the history every recorded `ref` needs.** Task 2 Step 3 opens every recorded ref with Python's `Database.snapshot_at` and fails on a missing one.
3. **How the recorder tells that a session has pending writes.** Task 2 Step 2 settles it:
   - First, look in `session.py` and `transactions.py` for a public test, such as a transaction's pending objects.
   - Without one, compare the answer with a fresh snapshot session at the same ref. A different answer marks the call `pending-writes`.
4. **`explain` and `terms` are checked for presence only, everywhere.**
   - The handoff excludes them from step 6. They are Python's planner output, and the PBQuery planner's own parity was settled in 0.3.0.
   - This is the handoff's rule, not an allowance. `compare_semantic.py` cites it.
5. **Refusal texts.** rc6's texts name Python spellings, for example `Database.snapshot_at(<ref>)`.
   - A refusal's class is compared through the error map, for example `ProtoValidationError` → `PBValidationError`.
   - Its text is compared through `tests/interop/rc6_refusal_texts.tsv`: one row per text that differs. Task 11 creates the file.
   - A row that names existing API (`snapshotAt:`, the sketch, P0-1) cites P0-1. A new Smalltalk name gets a P3 row in the task that introduces it, at the next free number.
   - An unlisted difference fails.

## The spelling (designed here, reviewed with the maintainer at Task 17 before any front-end code; spec section 11)

The read API sketch binds. This section answers its open points 3, 4, 6, 7, 9 and 10, and records the changes.

**S3-A: entity versions answer catalog names through `doesNotUnderstand:` (sketch point 4).** `PBEntityVersion` is one class.
- Its `doesNotUnderstand:` takes a unary selector.
  - The selector answers a value, as `at:` would, when the composed catalog of the version's model has an attribute or role of that exact name for the entity's type.
  - A catalog name that starts with `_` is not an accessor, as in P2-18.
  - **Any other selector raises the normal `doesNotUnderstand:` error.**
- **This departs from P2-18 on purpose.** P2-18 has a view answer nil for a miss, because a registry view reads open records whose fields no schema closes.
  - An entity version's names are closed by its catalog. A misspelt name (`order custmer`) is then a mistake to catch, not an absent value.
  - Gate Q1 asks for this departure explicitly. Its own decision row records it.
- No class is generated per type. The platform is late-binding, and the stored catalog is the single source of truth. Generated classes would be a second copy of the model, one that could disagree with a stored catalog.
- Names are verbatim, underscores included: `order credit_limit` (P0-1 flag a3, confirmed here).
- `respondsTo:` answers true for the catalog's names.
- **Refined by decision P3-46 (follows rc6; Task 20, controller ruling pending the maintainer's confirmation).** After the catalog's names, a version answers what its registry defines for its record, as rc6's `Operations.attribute` reads `record[name]` for a name the catalog does not describe (`proto_db/semantic/entities.py` at `v2.0.0rc6`; rc6's `examples/tutorial/08_extensible_models.py` calls `semantic(tr).get(deal).label()`): a unary message any definition (a module's method, a data default, a stored value), a keyword message a method only, and a method only at the arity its block takes. Anything else is still the normal `doesNotUnderstand:` error, so a misspelt name is still caught. `respondsTo:` answers true for the messages so answered, and `aVersion resolve: aName` names the definition found (`tests/unit/entity_registry_names.st`, against rc6's answers).
- **Refined by decision P3-9 (follows rc6; listed for the Task 17 gate, item 8).** S3-A as approved names only "an attribute or role of that exact name"; rc6 answers more, and protoBaseST follows it:
  - **An alias answers.** A name a rename left (`aliases` in the description) answers the element's current name's value, as rc6's `attribute` does: `self.schema.current_name(type_name, name)` (`proto_db/semantic/entities.py:1297` at `v2.0.0rc6`), the alias map built from each element's `aliases` (:451-455, documented :436-443, `current_name` :494-496). `respondsTo:` answers true for an alias too. A retired name is refused as rc6 refuses it (`check_not_retired`, :1296).
  - **`record` is the record as read.** rc6's `Version` keeps the conversion in `_record` and the stored record in `_stored` ("`record` is its conversion when a migration applies, a new record", :675-679); `record` answers `_record` (:681-683, whose docstring says "The stored record", a slip worth a line to `proto_db`), and versions are built from `self._convert(record, raw)` (:1245, `_convert` :1187-1194, D78). So `aEntityVersion record` answers the converted record; the stored record is `aSnapshot getMutable: aCell`. This amends the sketch's `get(handle)` row and its review c2.

```smalltalk
| model order |
model := (db snapshot) model.
order := model entityAt: 'acme.sales.Order#0f3a...'.
order customer name.                 "a one role, then a field of the version it reaches"
order lines size.                    "a many role answers its members"
(order at: 'total') printString.     "the same value, spelled as data"
order custmer.                       "doesNotUnderstand: (not nil; departure from P2-18)"
```

**S3-Q: the query spelling (sketch point 7).** These operators are added to the sketch's. Each answers a new immutable `PBModelQuery`. Chain them with parentheses, never with a cascade.

| Tree key | Smalltalk |
|---|---|
| `of_type` | `ofType: 'erp.Company'` |
| `aggregate` `["count"]` | `aggregate: PBAggregate count` |
| `aggregate` `[op, term]` (`op` one of `sum`, `min`, `max`, `avg`) | `aggregate: (PBAggregate sum: aTerm)`, and `min:`, `max:`, `avg:` alike |
| `group_by` | `groupBy: {aTerm. ...}`, a non-empty Array of terms |
| `order_by` on the aggregate (`[["aggregate", "desc"]]`) | `orderBy: #aggregate descending: true` (grouped queries only) |
| `as_of` | `asOf: aRefString` (refused unless it is the model's version, as rc6 does; `snapshotAt:` is the way) |
| `since` | `since: aRefStringOrInteger` |
| `valid_at` | `validAt: aDateOrDateTime` |
| `select` / `limit` / `order_by` | `project:` / `take:` / `orderBy:`, `orderBy:descending:` (sketch) |

- **One aggregate per query (P3-6, amending Q2's S3-Q).** rc6's `aggregate` is exactly `["count"]` or `[op, term]` (`check_query`, `proto_db/semantic/entities.py:2980-3040` at the tag; `docs/tutorial/semantic-model/02a-query-reference.md`, the key table and "Aggregates, groups, order and limit").
  - `PBAggregate` answers one immutable aggregate: `count`, or `sum:`, `min:`, `max:`, `avg:` with one term. There is no `as:`, no cascade and no class `PBAggregates`.
  - A term is a `PBAttr` expression (`(PBAttr named: 'amount') / 3`), or a path String that `asTree` turns into `["attr", ...]` (`'owner.login'` gives `["attr", "owner", "login"]`).
  - `groupBy:` takes the same terms; `asTree` gives rc6's list of terms, never dotted names (rc6's `select` alone takes names).
  - `orderBy: #aggregate descending: aBoolean` gives rc6's `["aggregate", "desc" | "asc"]`. rc6 accepts it only with `group_by`; an aggregate alone is one row.
  - Reading the answer: a row's key is the operation's name (`row at: 'sum'`, `row at: 'count'`); a grouped row also carries `'group'`, the Array of the group's values; when nothing contributes to a `min`, `max` or `avg`, the row is an empty Dictionary (rc6's `[{}]`). A sum is answered in the kind of its term, so a sum over no decimals is `Decimal` 0 (`_in_term_kind`, D89).
  - Two figures are two queries over one snapshot (rc6's reference: "two aggregates read in one transaction").
- `PBAttr` is a new class, in `modelquery.st`. It has:
  - arithmetic `+ - * /`, with `/` following D89;
  - `isIn: aCollection`;
  - `isMissing`, `isUnknown` and `hasNoValue`;
  - `eq: ne: lt: le: gt: ge:`.
  - `=` is not overridden (IC4).
- `asTree` answers exactly the rc6 tree.

```smalltalk
(((model extentOf: 'erp.SalesOrder')
    where: ((PBAttr named: 'state') eq: 'confirmed'))
    groupBy: {PBAttr named: 'customer'})
    aggregate: (PBAggregate sum: (PBAttr named: 'total'))
```

rc6 accepts grouping by an entity: on the ERP database of `examples/model/build_erp.py`, `["attr", "customer"]` groups by each customer's cell (the group value is the cell, `MutableObject('erp.Company#...')`), while `["attr", "customer", "name"]` groups by the name. Task 19 decides how a Smalltalk row shows a cell as a group value, and checks it through the strict comparator.

**S3-R: the answer (sketch point 6).** `answer` answers a `PBModelAnswer`.
- Its selectors are `rows`, `query`, `version` (an Integer), `versionRef`, `diagnostics`, `caveats`, `explain` and `terms`.
- A key that is absent answers an empty Array.
- `asDictionary` answers Python's dictionary.

**S3-L: lineage members are objects (decision P3-9; listed for the Task 17 gate, item 9).** `aModelView lineageOf: anEntityVersion` answers an Array of `PBLineageMember`, in rc6's order (period order, then cell name; `proto_db/semantic/entities.py:1847-1876` at `v2.0.0rc6`).
- Its selectors are rc6's fields in Smalltalk: `entity` (a `PBEntityVersion`, read in the receiving view), `start`, `end` (nil when the period is open), `predecessors` and `successors` (Arrays of `PBEntityVersion`).
- `asDictionary` answers rc6's data form: keys `entity`, `start`, `end`, `predecessors`, `successors`, each handle `{"cell": name}`, as `PBSemanticJson` writes a handle; the replay compares that form mechanically.
- Why not Python's dictionary: P3-3 rejected Python's shape spelled in Smalltalk for `describe:`, and a handle as a bare String would make the reader go back through `entityAt:` to send `price` to it.
- A type with no period raises `PBValidationError`, rc6's text ("has no period", :1854).
- `aModelView validAt: aDate` answers a new `PBModelView` whose navigation keeps the members whose period holds at that date (rc6's session `valid_at`); `aModelQuery validAt: aDate` is S3-Q's `valid_at`.

**S3-D: the description object (sketch point 10).** The maintainer accepted it on 2026-12-18 (`.superpowers/sdd/2026-12-18-rc6-parity/progress.md:46`), so it is not gated.
- `model describe: 'erp.Opportunity'` answers a `PBDescription` with:
  - `attributeNamed:`, `roleNamed:` and `intentNamed:`, each answering a `PBDescribedElement` or nil;
  - `attributes`, `roles`, `intents`, `constraints`, `kind`, `meaning`, `label`, `provenance`, `notes` and `migrations`;
  - `at:` and `asDictionary`.
- `PBDescribedElement` has `name`, `kind`, `unit`, `provenance`, `meaning`, `ast` and `at:`.
  - An element with no meaning answers nil for `meaning` (rc6's dictionary then has no `meaning` key; M1's example 2 reads `plain meaning isNil`).
  - `ast` answers rc6's `expression at: 'ast'`: the expression tree as nested Arrays, operation first, as rc6 stores it (the catalog's `expression` item is `{"ast": tree}`, `proto_db/catalog/model.py:10` at `v2.0.0rc6`; read as `item["expression"]["ast"]` in `proto_db/semantic/compose.py:942`). It answers nil when the element has no expression.
- `describe:` of a name the catalog does not describe raises `PBValidationError`, as rc6 does (P3-2).

**S3-P: computed values defined in Python (spec section 6).**
- `describe:` shows such an attribute as rc6 shows it.
- Evaluating it raises `PBNotSupportedError` with the text "The computed attribute '<name>' of '<type>' is defined in Python; protoBaseST does not evaluate Python".
  - This applies whether it is read, reached by a query part, or aggregated.
  - Recorded as P3-4; gate Q6 answered as recommended on 2026-12-20 (Task 17).

**S3-J: the JSON writer (sketch point 3; not gated).**
- `PBSemanticJson` writes the forms of handoff :52-60 (Task 2b) and reads them (`fromJson:kind:`, Task 18), as `to_json` and `from_json` do.
- It is the only writer used by every harness and by step 6.

**Sketch point 9.**
- `verbalization` is ported in Task 18, because the agent `describe` contains it.
- `coverage`, `commit_report` and `check_answerable` are phase 6.
- `reports` and `write_reports` are read in Task 11, because `describe` contains them.

**Decimal arithmetic lives in protoBaseST (P3-1; gate Q7 answered as recommended on 2026-12-20, Task 17).**
- protoST's `Decimal` parses, compares and prints, but has no arithmetic.
- `PBDecimalMath` implements the two Python contexts over the coefficient and the exponent, with exact integer arithmetic.
- Asking protoST for it would block the FAST milestone on another release. The vectors pin the semantics, so a later swap is mechanical.

## Global Constraints (every task, every subagent)

- **protoCore:** never change protoCore without permission. Runtimes use protoCore's public API only. protoBaseST code is Smalltalk on protoST, plus test tooling in bash and Python.
- **The reference is read only.**
  - Read the ProtoBase checkout with `git show`, `git ls-tree` or `git archive` at the tag, and never write into it.
  - Code from rc6's `tests/` runs only from the extraction recipe above.
  - Python tooling runs with the rc6 venv's interpreter and `PYTHONPATH_RC6` from `tests/interop/env_rc6.sh`.
- **Language and naming:**
  - Use professional English in code comments, documentation, error texts and commit messages.
  - The product name is `proto_db`, never ProtoDB or ProtoBase as a product name.
  - protoBaseST stands "in the tradition GemStone opened", never as a "successor".
- **Safety and caching:**
  - Safety never depends on timing.
  - No remembered failures (P2-17): never cache a refusal, and keep no negative cache.
  - A cache of read results is allowed only when it is keyed by an immutable version and proved equal by a test. It is per snapshot, or a space entry keyed by an immutable pointer as in P2-25, never process-wide (spec 4).
  - A decoded atom never depends on a catalog (pre-flight F3).
- **Commands:**
  - No `rm -rf`, `git clean` or `pkill` in agent commands.
  - Temporary directories come from `mktemp -d` and are removed by the test's own `trap`.
- **Commits:** every commit message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Testing:**
  - Each task runs its own tests, plus the regression tests it names.
  - The full suite (`tests/run_tests.sh`), the documentation guards over the whole tree and any `--audit` run only in Task 22.
  - Perf claims need `perf stat -r 3` figures from a bench that self-reports its work and has it verified by its runner.
- **No allowances.**
  - A difference from a recorded Python answer, vector or canonical byte is fixed in the task that owns the code.
  - Comparisons always go through `compare_semantic.py --strict`. The only exclusions are those of Not-confirmed items 4 and 5.
  - Pinned hold-out lists (the `pending_writes` calls, and the Q4 databases until the Q4 step) are deferrals counted against a pinned number, never silent.
- **Documentation moves with behaviour.** The task that changes behaviour updates:
  - `docs/reference.md`;
  - `docs/deviations.md`;
  - `docs/not-done.md`;
  - `docs/decisions.md` (section 6, the next free P3 number);
  - `CHANGELOG.md` (`## Unreleased`, the phase-3 subsection);
  - `tests/unit/_ivar_allowlist.txt`.
- **Test conventions:**
  - Each task that ports rc6 tests edits the checklist TSV that holds their rows.
  - `.st` tests start with an `"EXPECT: ..."` line.
  - Interop tests source `tests/interop/env_rc6.sh` and exit 77 without the venv.
  - Model-track programs follow `examples/model/README.md` and spec section 7.5.

## Review Focus (the five failure modes this phase must not ship; each has a test in the owning task)

1. **Decimal drift.** The failure:
   - a result that is exact in Python gets rounded;
   - a division rounds at other than 28 digits;
   - a trap Python raises passes silently.

   Owner: Task 6. Test: `tests/unit/decimal_math.st`, run against the recorded hand-picked cases and the pinned-seed random batch. Task 7 checks again through the 119 expression vectors.
2. **A canonical form equal as data but not as bytes.** Owner: Task 8. Test: `tests/conformance/rc6_canonical.st` compares bytes and never decodes to compare.
3. **Reading with the wrong version's definitions.** The failure:
   - an entity is read with another version's catalog, statements or migrations;
   - a stored value is shown unconverted where rc6 converts it (D78, read-time conversion; D106 is the audit at a migration's acceptance, not read here);
   - an atom cached under one version carries another version's definitions.

   Owners: Tasks 9, 10 and 12a. The cases are in `tests/unit/semantic_as_of.st`, one per task: a statement change (9), a migration change (10), and one cell read at two versions (12a). Each is checked against describe and read records taken at both refs.
4. **A silent answer difference.** The failure: a harness skips a recorded call or compares loosely. Loose means ignoring row order, treating `1` as equal to `1.0`, reading a missing key as nil, or comparing a refusal by class only.
   - Owner: Task 2b, `tests/interop/compare_semantic_selftest.sh`. It proves that one changed field, a reordered row, `1` versus `1.0`, a missing key and a different refusal text each fail.
   - Task 16 asserts the recorded and replayed call counts per space and kind.
5. **A withheld value that leaks.** The failure: a personal attribute appears in a step-6 row or in an agent-form `describe`, or a hidden label is shown.
   - Owner: Task 18, with `tests/interop/rc6_step6.sh` (rc6's own `test_catalog_cross_language.py`, from the extraction recipe) and `tests/unit/agent_withholding.st`.

## File Structure

| Path | Responsibility | Task |
|---|---|---|
| `tests/unit/{semantic,statements,migrations,agent}_checklist.{tsv,sh}` | one row per rc6 test function of the area | 1; rows ported by 6-18 |
| `tests/unit/declarations_checklist.{tsv,sh}` | switched to this plan (range 2..22) | 1; rows ported by 7, 8, 12a |
| `tests/conformance/rc6_sections.tsv` | `catalog_database.canonical` and the phase-3 rows with their tests | 1, 7-10 |
| `tests/interop/py_rc6_semantic_record.py` | records every `describe`, `list_entities`, `catalog`, `version`, `verified_queries`, `lineage` and `query` call of the corpus, plus the sweeps | 2 |
| `tests/interop/rc6_semantic_corpus.sh` | generates the corpus and records in one `mktemp -d`; the shared front half of every semantic harness | 2 |
| `tests/conformance/fetch_semantic_counts.sh`, `vectors-semantic-answers/counts.json` | pins call counts per space and kind, the `pending_writes` count and the Q4 count (no answer content) | 2 |
| `tests/interop/compare_semantic.py`, `compare_semantic_selftest.sh` | the one strict comparator | 2b |
| `src/protobase/semjson.st` | `PBSemanticJson`: `toJson:` and `writeJson:on:` (2b); `fromJson:kind:` (18) | 2b, 18 |
| `tests/interop/rc6_semantic_replay.sh`, `_st_rc6_semantic_replay.st` | the replay driver; `--kind` and `--space` filters; extended per call kind by Tasks 11-15 | 2b; 11-16 |
| `tests/interop/py_rc6_decimal_vectors.py`, `tests/conformance/vectors-decimal/` | Decimal cases and the pinned-seed batch | 6 |
| `src/protobase/decimalmath.st` | `PBDecimalMath` | 6 |
| `src/protobase/evaluate.st` | `PBExpressionEvaluator`, `PBKinds` | 7; `toPlanner:` 14a; `checkKinds:` 15 |
| `tests/interop/py_rc6_python_computed_space.py` | a space built from rc6's `acme_lambda_total`, `acme_via_python` and `acme_deep_python` fixtures | 7 |
| `src/protobase/catalogmodel.st`, `src/protobase/compose.st` | `PBCatalogModel`, `PBComposition` | 8 |
| `src/protobase/statements.st` | `PBStatements` | 9 |
| `src/protobase/migrations.st` | `PBMigrations` (owns `storedIn:`) | 10 |
| `tests/unit/semantic_as_of.st` | Review Focus 3, one case per owner | 9, 10, 12a |
| `src/protobase/semstore.st`, `src/protobase/semsession.st` | the loading rule; the data-form session | 11; extended by 13-15, 18 |
| `tests/interop/rc6_refusal_texts.tsv` | mapped refusal texts | 11; rows added by 12a-16 |
| `src/protobase/entities.st` | `PBSchema`, `PBEntityReader`, `PBEntityRecord`, `PBMembers` | 12a, 12b |
| `src/protobase/validtime.st` | `PBPeriods`, identity, lineage | 13 |
| `src/protobase/semquery.st` | `PBSemanticQueryEngine` | 14a, 14b |
| `src/protobase/semdiag.st` | refusals before reading, caveats, `definition_changes`, unit findings | 15 |
| `tests/fixtures/modules/` | Smalltalk versions of `library_model` and `erp_priced`, if Q4 is yes | 17 Step 5 |
| `src/protobase/agentread.st`, `tools/step6.{st,sh}` | `PBAgentRead`, verbalization, the step-6 command | 18 |
| `src/protobase/model.st`, `src/protobase/modelquery.st` | the front end | 19 |
| `src/protobase.st` | import order: the new files after `transactions`, in this table's order | 2b, 6-19 |
| `tests/docs/model_glossary_order.sh`, `tutorial_chapters_sync.sh` | guard carries | 3 |
| `docs/tutorial/model/03-*.md` to `06-*.md`, `examples/model/03_*` to `06_*` | chapters M3-M6 | 4, 5, 20 |
| `docs/tutorial/model/reviews/2026-12-phase3.md` | learner review | 21 |
| `bench/semantic_read.st`, `bench/run_semantic_read.sh` | self-reporting bench | 22 |

---

## Tasks before the gate (1-16, including 2b, 12a, 12b, 14a, 14b): they need no spelling decision

### Task 1: The rc6 test checklists of the phase, and the section rows

**Files:**
- Create:
  - `tests/unit/semantic_checklist.tsv` and `.sh`;
  - `tests/unit/statements_checklist.tsv` and `.sh`;
  - `tests/unit/migrations_checklist.tsv` and `.sh`;
  - `tests/unit/agent_checklist.tsv` and `.sh`.
- Modify:
  - `tests/unit/declarations_checklist.tsv` and `.sh`;
  - `tests/conformance/rc6_sections.tsv`;
  - `tests/conformance/rc6_sections.sh` (phase-3 `planned:<task id>` rows and the `catalog_database.canonical` sub-part; found necessary in Task 1);
  - `tests/lib/checklist_rows.sh` (`checklist_run_phase3`, the shared call of the five checkers; Task 1 fix round 1);
  - `tests/run_tests.sh` (`TOOLING`, only if a non-test script needs it).

**Interfaces:**
- Consumes: `tests/lib/checklist_rows.sh` (`checklist_prepare`, `checklist_list`, `checklist_run`), and `tests/unit/declarations_checklist.sh` as the model.
- Produces: five checkers run as `tests/unit/<area>_checklist.sh`.
  - The plan is this file. Task ids run 2..22, letters included (`2b`, `12a`, `12b`, `14a`, `14b`).
  - The named tasks are `phase-5` and `phase-6`.
  - Strict mode is `PHASE3_FINAL=1`. In it, rows deferred to a task of this plan are errors, and `phase-5` and `phase-6` rows stay.

**Areas.** Each file belongs to exactly one checklist. The counts were measured by pre-flight at the tag.
- **semantic** (31 files, 631 functions):
  - `test_semantic_` catalog_store, relations, extent, query_keys, empty_aggregates, expression_kinds, static_kinds, diagnostics, unknown, valid_time, lineage, relationship_identity, relationship_rules, rules, audits, constraints, uml, value_types, intents, history_verifier, tutorial_modules and erp_experiment.
  - `test_catalog_atoms.py`.
  - `tests/conformance/test_catalog_cross_language.py`.
  - The concurrency files extent, install, intents and value_types.
  - `test_history_links`, `test_history_retention` and `test_history_readers`. No other checklist lists them.
- **statements** (13 files, 257 functions):
  - `test_semantic_` statements, statement_kinds, statement_cache, definition_changes, caveat_dependencies, concept_names, concept_audit, data_modules, data_types and notes.
  - The concurrency files statements, data_modules and concept_audit.
- **migrations** (6 files, 116 functions):
  - migrations, backfill, promotion and promotion_restart;
  - `tests/property/test_semantic_migration_property.py`;
  - the promotion concurrency file.
- **agent** (7 files, 212 functions): agent_experiment, agent_history, agent_writes, `test_agent_evaluate`, `test_agent_operations`, `test_agent_proposal_cap` and the integration test `test_agent_mcp`.

**Statuses** follow the rules of `checklist_rows.sh`.
- `deferred <task>` names a task of this plan.
- `deferred phase-5` covers writes: create, update, install, promote, backfill, audit as a write, `declare_type` as a write, `supersede`.
- `deferred phase-6` covers the agent beyond the step-6 subset, reports, coverage and MCP.
- `n/a` takes one of three reasons: `Python-only API`, `deviation: P3-<n>` or `deviation: P2-<n>`.
- A test that writes only to set up a read is deferred to the read's task. Its port reads a space built by Python.
- Rows are assigned to tasks by subject:

  | Subject | Task |
  |---|---|
  | Decimal | 6 |
  | Evaluation and kinds | 7 |
  | `to_planner` | 14a |
  | `check_kinds` in a query | 15 |
  | Catalog, composition, canonical form, `compose.describe` | 8 |
  | Statements | 9 |
  | Migrations | 10 |
  | Loading rule, store, `list_entities`, the session's `describe` keys (`reports`, `write_reports`, `not_computed`) | 11 |
  | Fields, notes, unknown, D110 and implicit parents | 12a |
  | Roles, members and aggregates | 12b |
  | Identity, valid time and lineage | 13 |
  | Query shape | 14a |
  | Aggregates and grouping | 14b |
  | Refusals, caveats and history | 15 |
  | The step-6 agent subset (`to_json`, `from_json`, agent `describe`, `list_entities`, catalog-mode `query`, withholding, verbalization) | 18 |

  The Task 18 rows are provisional until gate Q3 (pre-flight F17).

**Steps:**
- [ ] **Step 1: Write the four new checkers.** Copy `declarations_checklist.sh`'s structure, with `TAG=v2.0.0rc6`, this plan's path and range 2..22. Run each one with an empty TSV. Expected: FAIL, listing every function as missing.
- [ ] **Step 2: Fill the four TSVs.** Read each test's body at the tag and write reasons of at least six words. Run the four checkers. Expected: PASS, with the counts printed.
- [ ] **Step 3: Switch `declarations_checklist.sh` to this plan (pre-flight F14).**
  - Set its plan path to this file and its range to 2..22. Keep `PHASE2_FINAL=1` as an alias of the phase-2 check, which is already satisfied: no row is deferred to a phase-2 task.
  - Add `PHASE3_FINAL`.
  - Reassign the 63 `deferred phase-3` rows to tasks of this plan by the rule above.
  - Run the checker. Expected: PASS.
- [ ] **Step 4: Update `rc6_sections.tsv`.**
  - Add `catalog_database.canonical 3 planned:8`.
  - Set `expressions` to `planned:7`.
  - Set the canonical rows to `planned:8`. Task 8 reassigns them under Not-confirmed item 1.
  - Run `tests/conformance/rc6_sections.sh`. Expected: PASS.
- [ ] **Step 5: Commit** `Phase 3: rc6 test checklists of the semantic read area`. The body reports the measured counts per checklist and per status (pre-flight F21).

### Task 2: Record Python's answers over the corpus, in the run that replays them

**Files:**
- Create:
  - `tests/interop/py_rc6_semantic_record.py`;
  - `tests/interop/rc6_semantic_corpus.sh`;
  - `tests/conformance/fetch_semantic_counts.sh`;
  - `tests/conformance/vectors-semantic-answers/counts.json`.
- Modify:
  - `tests/interop/py_rc6_corpus.py`: an opt-in `--record-semantic` hook. Without it the output stays byte-identical.
  - `tests/run_tests.sh` (`TOOLING`).

**Interfaces:**
- Consumes:
  - the corpus generator;
  - rc6 `SemanticSession.describe`, `list_entities`, `catalog`, `version`, `verified_queries`, `lineage` and `query`;
  - `docs/kit/semantic/queries.py`.
- Produces `rc6_semantic_corpus.sh OUTDIR` (sourced or run by every semantic harness). It generates the corpus into OUTDIR and writes `OUTDIR/<space>/answers.jsonl`.
  - Each line is one JSON object with these keys:
    - `space`, `database`, `ref` (base64) and `number`;
    - `call`: one of `describe`, `describe_qualified`, `list_entities`, `catalog`, `version`, `verified_queries`, `lineage` or `query` (F24);
    - `args`: the arguments in `to_json` forms;
    - `members`;
    - `answer` (in `to_json` form) or `refusal` (`{"class", "text"}`);
    - `source`;
    - `pending_writes`;
    - `held_out`: `"q4"` for a database listing `library_model` or `erp_priced`, otherwise absent.
  - **Sweeps:**
    - `describe` of every type and `list_entities()`, at the head of every corpus database;
    - `describe` of every type at **every version where the database's catalog or statements root changes** (F9; bounded to those versions);
    - every tree of `queries.py`, at its database's head;
    - the step-6 output of `python -m proto_db.agent.step6` on the demo space, with its canonical bytes.
- **Vendored:** only counts (`counts.json`): calls per space and kind, the `pending_writes` count and the Q4 hold-out count. Answers are never vendored (F2).

**Steps:**
- [ ] **Step 1: Write the hook.** In the `--run-script` and `--run-kit` processes, wrap the seven session methods with a pass-through recorder. It returns Python's own result unchanged, so the chapters still print and check themselves.
- [ ] **Step 2: Settle Not-confirmed item 3** and write the rule in the module docstring.
- [ ] **Step 3: Check determinism (F2).**
  - Run the generator twice and diff the records.
  - The expected result is that they differ (uuid4 cells, origins). This is why records and replay always come from one run on one generated corpus, as `rc6_corpus_dumps.sh` already works.
  - Then open every recorded `ref` with `Database.snapshot_at` (Not-confirmed item 2). Fail on any ref that will not open.
- [ ] **Step 4: Write `fetch_semantic_counts.sh`.** It pins `counts.json`.
  - A second run must give equal counts.
  - A count that varies between runs is a finding to fix in the recorder, never a field to drop.
- [ ] **Step 5: Commit** `Phase 3: rc6 semantic answers recorded in the replay run; counts pinned`. The body reports:
  - the counts;
  - the refusals;
  - the `pending_writes` calls (input to gate Q5);
  - the Q4 hold-out calls (input to gate Q4).

### Task 2b: The JSON writer, the strict comparator and the replay driver (pre-flight F1)

**Files:**
- Create:
  - `src/protobase/semjson.st`;
  - `tests/unit/semantic_json.st`;
  - `tests/interop/compare_semantic.py`;
  - `tests/interop/compare_semantic_selftest.sh`;
  - `tests/interop/rc6_semantic_replay.sh`;
  - `tests/interop/_st_rc6_semantic_replay.st`.
- Modify: `src/protobase.st`, `docs/reference.md`.

**Interfaces:**
- Produces:
  - `PBSemanticJson class >> toJson: aValue`. It answers JSON-ready data in handoff :52-60's forms:
    - a Decimal as its text, exponent kept (`"2.00"`);
    - dates, times and datetimes as ISO 8601 text;
    - `{"cell": name}`;
    - `{"bytes": base64}`;
    - `{"unknown": true}` and `{"no_value": true}`;
    - `{"record": type}`;
    - `{"collection": "list" | "set", "count": n}`;
    - a version-bound role as `{"entity", "version"}`.
  - `PBSemanticJson class >> writeJson: data on: aStream`.
  - `compare_semantic.py EXPECTED ACTUAL --strict [--keys k1,k2]`, which compares decoded data:
    - keys and values must be equal;
    - JSON types must match (`1` is not `1.0`);
    - arrays must be in the same order;
    - `explain` and `terms` are checked for presence only (Not-confirmed item 4, citing the handoff);
    - a refusal is compared by class through the error map and by text through `rc6_refusal_texts.tsv`;
    - `--keys` limits a layer task to its keys, and is still strict on them (a missing key fails).
  - `rc6_semantic_replay.sh [--kind k,...] [--space glob] [--no-aggregate]`:
    - runs `rc6_semantic_corpus.sh` into `mktemp -d`;
    - runs, for each selected record, `_st_rc6_semantic_replay.st` on `db snapshotAt: ref`;
    - with `--no-aggregate`, keeps only query trees without an `aggregate` or `group_by` key (Task 14a);
    - feeds both to the comparator;
    - prints `replayed N of M` per space and kind.
  - **Driver extension rule.** A call kind the driver cannot answer yet is reported as `not yet: <kind>` and fails, unless it is filtered out by `--kind`. Each later task adds the kinds it makes possible and runs the replay filtered to them.

**Steps:**
- [ ] **Step 1: Write the self-tests first.**
  - `compare_semantic_selftest.sh` must show that each of these fails: one changed field, a reordered row, `1` versus `1.0`, a missing key, and a different refusal text. It must also show that equal data passes.
  - `semantic_json.st` checks every form.
  - Run both. Expected: FAIL (no comparator, no class).
- [ ] **Step 2: Implement** the comparator, the writer and the driver skeleton, which has no call kinds yet.
- [ ] **Step 3: Run the self-tests.** Expected: PASS. Then run `rc6_semantic_replay.sh --kind none`. Expected: PASS with `replayed 0`.
- [ ] **Step 4: Commit** `Semantic JSON writer, strict comparator and replay driver`.

### Task 3: Documentation carries, the description object in M0-M2, rulings

**Files:**
- Modify:
  - `tests/docs/model_glossary_order.sh` (blockquote and list prefixes, inline code and fences);
  - `tests/docs/tutorial_chapters_sync.sh` (rule 4 must not demand Smalltalk guard lines in `.sh` or `.py` programs);
  - the 22 idiom sites below;
  - `docs/decisions.md` (P3-1 to P3-4);
  - `docs/superpowers/specs/2026-12-18-read-api-sketch.md` (section 6: points 3, 4, 6, 7, 9 and 10 "answered by the phase-3 plan, pending the gate").
- Create: `tests/docs/guard_selftests.sh`, if no guard self-test exists.

**The verified idiom sites** (pre-flight F15): `((view describe: X) at: 'attributes') detect:` or its `roles` form.
- **11 program sites:**
  - `examples/model/00_why_a_model_1_simple.st:27`;
  - `00_why_a_model_3_edge.st:41`, `:44`;
  - `01_ask_the_model_2_realistic.st:29`, `:33`;
  - `01_ask_the_model_3_edge.st:33`;
  - `01_ask_the_model_exercises.st:34`;
  - `02_things_and_kinds_exercises.st:32`, `:41`;
  - `02_things_and_kinds_3_edge.st:52`, `:56`.
- **11 chapter sites:**
  - `docs/tutorial/model/00-*.md:129`, `:202`, `:204`;
  - `01-*.md:131`, `:135`, `:222`, `:353`;
  - `02-*.md:258`, `:262`, `:399`, `:421`.
- Re-grep before editing, because line numbers can shift by a line. The count must stay 11 + 11.

**Interfaces:**
- Consumes: S3-D and S3-P.
- Produces:
  - M0 to M2 in the description object's spelling. The programs stay guarded until Task 20.
  - Guards that hold for M3 to M6.
  - Decision rows:
    - **P3-1:** Decimal in protoBaseST, *pending gate Q7*.
    - **P3-2:** `describe:` of an unknown name raises `PBValidationError`.
    - **P3-3:** the description object, accepted on 2026-12-18.
    - **P3-4:** the S3-P text, *pending gate Q6*.

**Steps:**
- [ ] **Step 1: Write the failing guard self-tests.**
  - A glossary term first used inside a `> ` blockquote or a `- ` list item, before its definition, must fail.
  - The same term inside inline code or a fence must not fail.
  - A `.sh` program without Smalltalk guard lines must pass rule 4.
  - Run them. Expected: FAIL.
- [ ] **Step 2: Fix both guards.** Run the self-tests. Expected: PASS.
- [ ] **Step 3: Rewrite the 22 sites** to `(view describe: X) attributeNamed: 'name'` (or `roleNamed:`).
  - "Ask the model" shows the object.
  - `asDictionary` is named once, as the data form.
- [ ] **Step 4: Run** `tests/docs/model_glossary_order.sh && tests/docs/tutorial_chapters_sync.sh && tests/docs/markdown_anchors.sh`. Expected: PASS. Then run `grep -rn "describe: .*) at: 'attributes') detect:\|at: 'roles') detect:" examples/model docs/tutorial/model`. Expected: no match.
- [ ] **Step 5: Write P3-1 to P3-4.** P3-2 cites `session.py:457` and the M1 edge program. P3-1 and P3-4 carry "pending gate Q7" and "pending gate Q6" (F19). Commit `docs: description object in M0-M2, guard carries fixed, P3-1..P3-4`.

### Task 4: Draft chapters M3 (relations and roles) and M4 (what is computed)

**Files:**
- Create:
  - `docs/tutorial/model/03-relations-and-roles.md`;
  - `docs/tutorial/model/04-what-is-computed.md`;
  - `examples/model/03_relations_and_roles_{1_simple,2_realistic,3_edge,exercises}.st`;
  - `examples/model/04_what_is_computed_{1_simple,2_realistic,3_edge,exercises}.st`.
- Modify: `docs/tutorial/model/README.md`, `docs/tutorial/model/glossary.md`, `tests/docs/pending_selectors.tsv`.

**Interfaces:**
- Consumes:
  - the sketch, plus S3-A, S3-Q, S3-D and S3-P (pre-gate drafts; F19 accepts the cost of text edits if Q1, Q2 or Q6 changes);
  - spec section 7.5;
  - `examples/model/build_erp.py` (`PROTOBASEST_MODEL_ERP`).
- Produces two chapters in the 7.5 pattern.
  - The programs carry the P0-2 guard lines.
  - Every selector not yet implemented has a row in `pending_selectors.tsv` naming task 19 or 20.

**Content.**
- **M3:**
  - `one` and `many` ends;
  - a role answering a version, or its members;
  - a version-bound role (`erp.Quote recipient`, `binding="version"`);
  - the edge case: an identified relationship (D108, `erp.PriceAgreement`).
- **M4:**
  - a catalog `Computed` (`erp.Opportunity expected`);
  - a maintained `Aggregate` (`erp.SalesOrder total`);
  - exact decimals and `/` (D89);
  - the edge case: the S3-P refusal.
- Add the `glossary-ok` markers for parent, base and inherited where they are needed.

**Steps:**
- [ ] **Step 1: Write** each chapter's text, then its self-checking programs.
- [ ] **Step 2: Run** the three doc guards and `tests/docs/reference_selectors.sh`. Expected: PASS. The programs report SKIP.
- [ ] **Step 3: Commit** `docs: draft chapters M3 and M4 of the model track`.

### Task 5: Draft chapters M5 (asking well) and M6 (history)

**Files:** as Task 4, for `05-asking-well.md` and `06-history.md` and their four programs each.

**Content.**
- **M5:**
  - `where`, `orderBy:`, grouping and aggregates;
  - `isIn:`, `isMissing`, `isUnknown` and `hasNoValue`;
  - a refusal before reading;
  - `undeclared_value`;
  - `valid_time_unrestricted`.
- **M6:**
  - `snapshotAt:`;
  - definitions as of a version;
  - read-time migration (D78; D106 is the audit at a migration's acceptance, a write);
  - `since:` and `definition_changed` (D105);
  - `validAt:` and `lineageOf:`.
  - "History" here is the versioned read history. The agent `history` operation is phase 6, and the chapter's "what this does not do" section says so.

**Steps:**
- [ ] **Steps 1-3:** as in Task 4. Commit `docs: draft chapters M5 and M6 of the model track`.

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
  - `src/protobase/exprtext.st` (`_negated:` at :422-448 calls `PBDecimalMath fixed:`);
  - `tests/unit/declarations_checklist.tsv` (the rows of Task 6);
  - `docs/reference.md` ("Values").

**Interfaces:**
- Consumes: protoST `Decimal` (parse, compare, print, coefficient and exponent). Read `lib/decimal.st` of protoST 0.17.6 for the accessor names.
- Produces:
  - `PBDecimalMath class >> exactAdd: a to: b`, `exactSubtract: b from: a` and `exactMultiply: a by: b`.
    - Each answers a Decimal, or signals `PBDecimalTrap`.
    - A trap has a `kind` (`#inexact`, `#rounded` or `#overflow`) and Python's message text.
  - `PBDecimalMath class >> divide: a by: b`.
    - It works at 28 digits, `ROUND_HALF_EVEN`, with the Emax and Emin traps.
    - It answers as rc6's `_DIVIDE` context does: that context does not trap DivisionByZero, so a non-zero dividend over a zero divisor answers an Infinity (amended in Task 6, review departure 1), and `0/0` traps as `#invalidOperation` (DivisionUndefined).
  - `PBDecimalMath class >> fixed: aDecimal` (F10): rounds into the 28-digit default context, Etiny included. `PBExpressionText _negated:` uses it through `negated:`; `divide:by:` shares the same private rounding with `_DIVIDE`'s limits (its Emax and traps differ from the default context's), so one copy of that rounding exists.
  - `PBDecimalMath class >> negated: aDecimal`.

**Steps:**
- [ ] **Step 1: Record the cases.**
  - **Hand-picked cases:**
    - mixed exponents (`2.00 + 1`, `771.00 * 0.5`);
    - large coefficients;
    - an exact-context trap of each kind;
    - terminating and non-terminating division;
    - a half-even tie;
    - Emax and Emin;
    - division by zero, and `0/0`;
    - negative zero;
    - negation and `fixed:` cases, including Etiny.
  - **The pinned-seed random batch** (F25, spec 10): seed `20261220`, 500 cases per operation (`+ - * /`, negation), with mixed exponents and coefficient lengths from 1 to 60 digits.
  - Each case is `{op, a, b, result | trap}`, in `str()` forms.
  - The fetch script pins the count and the SHA-256. These cases are deterministic Python output, unlike the corpus.
- [ ] **Step 2: Write the failing test.** `decimal_math.st` compares `printString` with `str()`, and compares trap kinds and texts, for every case. Run `tests/run_tests.sh tests/unit/decimal_math.st`. Expected: FAIL.
- [ ] **Step 3: Implement** with integer coefficients, following the General Decimal Arithmetic algorithm that Python's `decimal` uses. Route `_negated:` through `fixed:`.
- [ ] **Step 4: Run** the test, and `tests/conformance/rc6_expression_text.st` (the regression for `_negated:`). Expected: PASS.
- [ ] **Step 5: Update** `reference.md` and the Task 6 rows. Commit `Exact Decimal arithmetic in Python's two contexts (P3-1, pending gate Q7)`.

**Carry from Task 4 (M1's decimal sum).** Chapter M1's example 2 (`docs/tutorial/model/01-ask-the-model.md:197-198`, and `examples/model/01_ask_the_model_2_realistic.st`) adds order totals with `inject: 0 into: [:sum :each | sum + each total]`; protoST's `Decimal` has no `+`, and protoST is not changed. M1 must use the arithmetic this task provides (`PBDecimalMath exactAdd:to:`), or ask the database for the sum (`aggregate: (PBAggregate sum: 'total')`, S3-Q as P3-6 amended it); Task 20 rewrites the block and its prose accordingly.

### Task 7: The expression evaluator and kinds

**Files:**
- Create:
  - `src/protobase/evaluate.st`;
  - `tests/conformance/rc6_expressions.st`;
  - `tests/unit/expression_evaluate.st`;
  - `tests/interop/py_rc6_python_computed_space.py`, which builds with the rc6 venv a space from rc6's `tests/unit/semantic_modules` fixtures `acme_lambda_total`, `acme_via_python` and `acme_deep_python`, taken through the extraction recipe;
  - `tests/interop/rc6_python_computed.sh`.
- Modify:
  - `src/protobase.st`;
  - `src/protobase/declarations.st`: P2-15's refusal ends for element-local text expressions only;
  - `tests/conformance/rc6_method_answers.st` (the `erp_crm` label cases);
  - `tests/unit/declarations_checklist.tsv` and `tests/unit/semantic_checklist.tsv` (the rows of Task 7);
  - `tests/conformance/rc6_sections.tsv` (`expressions 3 tests/conformance/rc6_expressions.st`);
  - `docs/not-done.md` (:115-135 and :256-260), `docs/reference.md`, `CHANGELOG.md`.

**Interfaces:**
- Consumes: `PBExpressionText`, `PBDecimalMath`, `PBUnknown default`, `PBNoValue default` and `PBEnum`.
- Produces:
  - `PBExpressionEvaluator class >> evaluate: anAst element: aValueOrRecord cells: aDictionaryOrNil defaults: aDictionaryOrNil reader: aBlockOrNil`. It behaves as `expressions.evaluate` :483:
    - D28: a comparison across kinds is false.
    - R265: an absent root has no members.
    - Unknown and no value propagate as in rc6.
  - `PBExpressionEvaluator class >> foldTerms: anAst` (:760).
  - `PBKinds class >> kindOf: aValue` and `inKind: k value: v`.
  - **Not here** (F6): `toPlanner:schema:` comes in Task 14a and `checkKinds:schema:` in Task 15. Both need `PBSchema`, which Task 12a produces.

**Steps:**
- [ ] **Step 1: Write the failing test.** `rc6_expressions.st` runs all 119 `expressions` entries: 111 plain, 5 with `cells` and 3 with `defaults`. A Decimal is compared by its text. Expected: FAIL.
- [ ] **Step 2: Implement** `evaluate` and `foldTerms`, and the kinds. Port the Task 7 rows into `expression_evaluate.st`.
- [ ] **Step 3: The `erp_crm` label.** The method-answer cases refused in phase 2 now answer the recorded values. Update `not-done.md`.
- [ ] **Step 4: P2-15, element-local only (F13).**
  - A computed attribute whose expression reads only fields of its own element is evaluated.
  - A computed attribute that navigates a role, or reads a maintained aggregate, keeps P2-15's refusal until Task 12b. Assert this with one check.
  - The `compare_resolution.py` COMPUTED value exception stays until Task 12b.
- [ ] **Step 5: S3-P, read case only (F5).**
  - `rc6_python_computed.sh` builds the fixture space.
  - An evaluator-level check reads the attribute and asserts the S3-P text (P3-4).
  - The query-part case belongs to Task 14a and the aggregate case to Task 14b.
- [ ] **Step 6: Run** the tests, `tests/unit/declarations_checklist.sh`, `tests/unit/semantic_checklist.sh` and `tests/conformance/rc6_sections.sh`. Expected: PASS.
- [ ] **Step 7: Commit** `Expression evaluation and kinds; 119 rc6 expression vectors pass`.

**Assumed by the M3/M4 drafts (Task 4 fix round 1).** The chapters' programs run in Task 20 and rely on these; this task's tests cover them.
- **Division by zero** is `PBValidationError` with rc6's text, "division by zero in '/'", checked before dividing, as rc6's evaluator does (`proto_db/semantic/expressions.py:616-617` at the tag). Any numeric zero is a zero divisor: the Integer `0` and a Decimal of coefficient 0 of either sign and any exponent (`0`, `0.00`, `-0`), as rc6's `right == 0` is true for each; an Infinity never leaks out (`PBDecimalMath divide:by:` answers one for x/0, as rc6's `_DIVIDE` does). The port of `test_division_by_zero_is_an_error_never_infinity` covers `0`, `Decimal("0")`, `0.00`, `-0` and `0/0` with rc6's text. M4's edge program checks `PBValidationError` containing 'division by zero' for a sum of `(PBAttr named: 'amount') / 0`.
- **One whole number over another is a Decimal** at 28 digits (D79): M4's edge checks `1 / 3` as `0.3333333333333333333333333333` by `printString`.
- **The Smalltalk spelling of a computed value defined in Python (S3-P, P3-7).** S1-D refuses a block (P2-21 (e)) and has no spelling for a computed value that `proto_db` catalogues with `languages: ["python"]` and no expression (R276). This task decides it and records it as a decision at the next free P3 number; the M4 draft's module `examples/model/_erp_python_rule.st` assumes `PBComputedDescriptor class >> named: aName languages: anArray with: options`, whose catalog item is `{"kind": "computed", "languages": ["python"], ...}` without `expression`. Then flip `erp_python_rule` in `tests/interop/rc6_corpus_modules.tsv` from `none` to `smalltalk examples/model/_erp_python_rule.st`, and the read refusal of P3-4 names `python_expected` and `erp.Opportunity` in that database (`examples/model/build_python_rule.py`).


### Task 8: The catalog model, the composition, the canonical form

**Files:**
- Create:
  - `src/protobase/catalogmodel.st`;
  - `src/protobase/compose.st`;
  - `tests/conformance/rc6_canonical.st`;
  - `tests/unit/catalog_model.st`;
  - `tests/interop/rc6_compose_describe.sh`.
- Modify:
  - `src/protobase/notation.st`: `_isReadableCatalog:` (:404) is removed and calls `PBCatalogModel check:`. This merges it into the `PBCatalogItems` path.
  - `src/protobase/catalogitems.st`.
  - `tests/unit/semantic_checklist.tsv` and `tests/unit/declarations_checklist.tsv` (the rows of Task 8).
  - `tests/conformance/rc6_sections.tsv`.
  - `docs/deviations.md`: the `check_model` row (:680-698) is removed. The in-memory `module_set` row is checked again, then removed, or kept with its reason.
  - `docs/reference.md`, `CHANGELOG.md`.

**Interfaces:**
- Consumes:
  - `PBCatalogItems` (`moduleItemsIn:`, `moduleItem:in:`, `plain:`, `stored:matches:`);
  - the record classes of `catalog.st` (aliases 22-39);
  - the S1-D classes;
  - `PBCodec`;
  - `PBSemanticJson`, `compare_semantic.py` and `rc6_semantic_corpus.sh` (Task 2b).
- Produces:
  - `PBCatalogModel class >> fromAtoms: aSnapshot` (:537), `check: aModel` (:182, rc6's texts) and `canonicalBytes: aModel` (:687).
  - `PBComposition class >> composeModules:`, `describe: t in: aModel notes: n conflicts: c` (:1096, keys in rc6's insertion order), `linearizationOf:in:`, `subtypesOf:in:` and `describeEnumeration:in:`.

**Steps:**
- [ ] **Step 1: Settle Not-confirmed item 1.** Record the owning task of each canonical row in `rc6_sections.tsv`.
- [ ] **Step 2: Write the failing test.** `rc6_canonical.st` compares `canonicalBytes:` byte for byte with each canonical vector that Task 8 owns. Expected: FAIL.
- [ ] **Step 3: Implement** the model, the check, the canonical form and the composition, and merge `_isReadableCatalog:`. The `_super` walk carry: when a descriptor signals during the walk, `includes:` answers false. Check label: `'includes false when a descriptor fails during the super walk'` in `catalog_model.st`.
- [ ] **Step 4: Compare the composition with Python.** `rc6_compose_describe.sh` takes `rc6_semantic_corpus.sh`'s output. For every recorded `describe` it writes `PBComposition describe:` through `PBSemanticJson` and runs `compare_semantic.py --strict --keys <compose.describe's keys>`. The session's extra keys belong to Task 11. Then port the Task 8 rows.
- [ ] **Step 5: Run** the tests, the semantic and declarations checklists, and `rc6_sections.sh`. Expected: PASS.
- [ ] **Step 6: Commit** `Catalog model, composition and the canonical form, byte for byte`.

### Task 9: Statements as of a version

**Files:**
- Create:
  - `src/protobase/statements.st`;
  - `tests/unit/statements_read.st`;
  - `tests/unit/semantic_as_of.st` (the statement case).
- Modify:
  - `tests/unit/statements_checklist.tsv`;
  - `tests/conformance/rc6_sections.tsv` (the canonical rows Task 8 assigned here);
  - `docs/reference.md`.

**Interfaces:**
- Consumes:
  - `PBCatalogModel` and `PBComposition`;
  - the statement records, class `PBStatement` (alias 36, `proto_db.catalog.Statement`; F22);
  - `PBExpressionEvaluator`;
  - Task 2b's harness.
- Produces `PBStatements class >>`:
  - `itemsIn: aSnapshot` (:1685);
  - `compose: items into: aModel` (:1643);
  - `inForce: items`;
  - `applicable: items subject: s kind: k qualifiers: q`;
  - `view: items qualifiers: q codeModel: m`, answering `{model, notes, conflicts, hidden_labels}`;
  - `qualifiedConcepts: items`;
  - `verifiedQueriesOf: typeName in: items`.

  Each answers as of the snapshot's version, and no state outlives a call.

**Steps:**
- [ ] **Step 1: Write the failing tests.**
  - `statements_read.st` ports the Task 9 rows.
  - `semantic_as_of.st`'s statement case finds, in Task 2's sweep, a database whose statements root changes between two versions. It compares the notes and conflicts at both refs through `compare_semantic.py`.
  - Expected: FAIL.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run** the tests, and `rc6_canonical.st` for the rows owned here. Expected: PASS.
  - Routed here by Task 8 (its fix round 1): the `statements_checklist.tsv` row `test_semantic_concept_audit.py::test_describe_states_every_rule_level_structural_included` (describe of a model whose rule a data module's statement declares). Port it in `statements_read.st`, comparing the describe answer, its key order included, with rc6's.
  - The calls of the Task 8 rc6 tests that hold a statement's elements, and the describes with notes or conflicts, are recorded and replayed by Task 8 itself (`tests/unit/catalog_model.st`: the recorder numbers the statement ids; 0 calls are left out, and that count is asserted there). This task replays them again only if its composition of statements changes what `PBComposition` is given.
- [ ] **Step 4: Commit** `Statements as of a version: composition, in force, views`.

**Assumed by the M5/M6 drafts (Task 5).** The chapters' programs run in Task 20 and rely on these, on `examples/model/build_erp.py`'s database (P3-8); this task's tests cover them. Every value was computed by rc6 on that database (Task 5's report).
- **Definitions as of a version.** The glossary review's statements (version 9) are absent from the items of version 5 and of version 8; the `definition_changed` caveat of M6's edge (Task 15) compares the qualified definitions of `erp.SalesOrder.total` over the items of version 5 and version 9.

### Task 10: Migrations at read time

**Files:**
- Create:
  - `src/protobase/migrations.st`;
  - `tests/conformance/rc6_migrations_read.st`;
  - `tests/unit/migrations_read.st`.
- Modify:
  - `tests/unit/semantic_as_of.st` (the migration case);
  - `tests/unit/migrations_checklist.tsv`;
  - `rc6_sections.tsv` (`migrations.canonical`);
  - `docs/reference.md`.

**Interfaces:**
- Consumes: `PBStatements itemsIn:` (F8: the stored migrations are filtered here, not in Task 9), `PBCatalogModel`, `PBEnum` and Task 2b's harness.
- Produces `PBMigrations class >>`:
  - `storedIn: aSnapshot` (rc6's `stored_migrations`, over `PBStatements itemsIn:`);
  - `applies: m to: typeName in: aModel`;
  - `convert: aValue field: f type: t migrations: ms` (:335, D78);
  - `isRetired: anEntityModel`;
  - `subjectType: subject in: entities`;
  - `describedMigrationsOf: typeName in: aModel`.

**Steps:**
- [ ] **Step 1: Write the failing tests.**
  - `rc6_migrations_read.st` covers the `migrations` vector space.
  - `migrations_read.st` ports the Task 10 rows.
  - `semantic_as_of.st`'s migration case reads a chapter-11 database at the versions before and after a migration, through `rc6_semantic_replay.sh --space 'tutorial/semantic/11_*' --kind describe`, for the `migrations` key. The case joins Task 9's in the one `semantic_as_of.st` run and shares its corpus recording (Task 9 fix round 1: one recording per run, never one per case, so the file stays within the 600 s cap).
  - Expected: FAIL.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run.** Expected: PASS.
- [ ] **Step 4: Commit** `Migrations at read time: conversion, retired types, described migrations`.

**Assumed by the M5/M6 drafts (Task 5).** The chapters' programs run in Task 20 and rely on these, on `examples/model/build_erp.py`'s database (P3-8); this task's tests cover them. Every value was computed by rc6 on that database (Task 5's report).
- **Definitions as of a version.** At version 9, `describe: 'erp.Product'` has the attribute `code` (`aliases` `["sku"]`) and no `sku`, and its `migrations` hold one item: `op` `rename`, `state` `declared`, `from` `name` `sku`, `to` `name` `code`. At version 8 it has `sku`, no `code`, and no `migrations` key. The glossary review's statements are absent from version 5's and version 8's items.
- **Conversion at read.** At version 9 the widget's stored record (`PBSnapshot getMutable:`) holds `sku` and no `code`, and its conversion holds `code` (`'WID-01'`) and no `sku`. This task converts; what an entity version answers for `record` and for the alias `sku` is Task 19's, under S3-A as decision P3-9 refines it (see Task 19's Task-5 block).
- **As of version 8**, the widget is read through version 8's catalog: `sku` answers, `code` is a miss (S3-A raises `doesNotUnderstand:`; rc6 reads `None`).

### Task 11: The loading rule and the data-form session

**Files:**
- Create:
  - `src/protobase/semstore.st`;
  - `src/protobase/semsession.st`;
  - `tests/unit/semantic_loading.st`;
  - `tests/interop/rc6_refusal_texts.tsv` (F23).
- Modify:
  - `src/protobase/space.st` or `transactions.st`: the `aSnapshot semanticSession` accessor only;
  - `tests/interop/_st_rc6_semantic_replay.st`: the kinds `describe`, `describe_qualified`, `list_entities`, `catalog`, `version` and `verified_queries`;
  - `tests/unit/semantic_checklist.tsv`;
  - `docs/not-done.md` (:256-260; the Q4 hold-out list, pinned), `docs/deviations.md`, `docs/reference.md`.
  - `tests/unit/migrations_checklist.tsv` (the row Task 10 routed here).

**Interfaces:**
- Consumes: the phase-2 registry (`aSnapshot registry`, `PBSpaceRegistries`, P2-2), `PBCatalogModel`, `PBStatements` and `PBMigrations`.
- Produces:
  - `PBSemanticStore class >> verifiedModelOf: aSnapshot` (:541).
    - It applies the loading rule: D87's coverage checks and R263.
    - A module listed without a Smalltalk version is refused at the first use, as P2-2 rules.
  - `PBSemanticSession` (`aSnapshot semanticSession`). **Creating it never refuses.** The catalog is verified at first use (`session.py:12`, F27).
    - `catalog`.
    - `describe: t` and `describe: t qualifiers: q`, with every extra key of `session.py:457`, including the parts moved here (F7):
      - `PBSemanticSession >> ruleName: t constraint: c` (`rules.rule_name`);
      - the reading of the stored `reports` and `write_reports` roots;
      - `_markNotComputed:` (D101, over `PBStatements qualifiedConcepts:`).
    - `listEntities` and `listEntities: filter`.
    - `version`, answering `number` and `ref`.
    - `verifiedQueriesOf: t`.
    - `statementView: q`.

**Steps:**
- [ ] **Step 1: Write the failing tests.**
  - `semantic_loading.st`:
    - ports the store and loading-rule rows;
    - adds the F27 check: a session over a database listing a module with no Smalltalk version is created, and its first `describe:` refuses with the P2-2 text.
  - Run `rc6_semantic_replay.sh --kind describe,describe_qualified,list_entities,catalog,version,verified_queries`.
    - The Q4 databases (`held_out: "q4"`) are held out by a pinned list with a count. It is worded as a deferral to gate Q4 and written in `not-done.md`. The harness fails if the held-out count differs from `counts.json`.
    - Refusals are compared through `rc6_refusal_texts.tsv`, created here. Its rows follow Not-confirmed item 5.
  - Routed here by Task 10 (its fix round 1): the `migrations_checklist.tsv` row `test_semantic_migrations.py::test_retire_hides_from_current_reads_and_history_still_sees` (describe omits a retired attribute at the current version and lists it at an earlier one) (Task 10 fix round 1: its calls into the migration functions are replayed in `tests/unit/migrations_read.st`; the assertions are this task's). Port it in `semantic_loading.st` over the recorded corpus.
  - Expected: FAIL.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run.** Expected: PASS, with 0 differences outside the pinned Q4 list.
- [ ] **Step 4: Commit** `The loading rule and the semantic session's data form`.

### Task 12a: Entity versions: schema, fields, defaults, notes, unknown, D110 records, implicit parents

**Files:**
- Create:
  - `src/protobase/entities.st`;
  - `tests/unit/entity_read_fields.st`;
  - `tests/interop/rc6_corpus_implicit_parents.sh`.
- Modify:
  - `tests/unit/semantic_as_of.st` (the one-cell-at-two-versions case);
  - `tests/interop/compare_resolution.py` (implicit parents compared; ends `not-done.md:166-178`);
  - `tests/interop/rc6_refusal_texts.tsv`;
  - `tests/unit/semantic_checklist.tsv`, `tests/unit/statements_checklist.tsv`, `tests/unit/declarations_checklist.tsv`;
  - `tests/interop/rc6_python_computed.sh` (the full-database read of S3-P, Step 2);
  - `tests/unit/migrations_checklist.tsv` (the rows Task 10 routed here);
  - `src/protobase/migrations.st` (the `PBOpaqueAtom` refusal removed, Task 10's carry below);
  - `docs/not-done.md`, `docs/deviations.md`, `docs/reference.md`.
- **Decoding stays catalog-independent** (F3). `catalog.st`, `values.st` and the atom cache are changed only for the choice Step 1 makes, and never to consult a catalog.

**Interfaces:**
- Consumes: `PBResolution`, `PBSemanticSession`, `PBExpressionEvaluator` and `PBMigrations convert:`.
- Produces:
  - `PBSchema class >> on: aVerifiedModel registry: aRegistry` (`entities.py` `Schema` :437). Tasks 14a and 15 consume it (F6).
  - `PBEntityRecord`, the one generic class for semantic and D110 `data:` records. Step 1 chooses between two ways to obtain it:
    - (a) decode every atom whose stored type name has no image class as a `PBEntityRecord` carrying its type name, without consulting any catalog; or
    - (b) keep `PBOpaqueAtom`, and have `versionAt:` wrap it.

    Either way, the implicit parents (type name, then supertypes, after the persisted parents: `resolution.py:585-599`, `classes.py:540-541`) and the fields come from the session's model at read time.
  - `PBEntityReader class >> on: aSession`, with:
    - `versionAt: cellName` (:663);
    - `attribute: name of: aVersion` (:1293, in rc6's order):
      1. an intent refuses through the registry, with a text naming the entity's type (the typed-record carry);
      2. a role calls Task 12b's `navigate:from:`;
      3. a catalog computed attribute is evaluated;
      4. a field is `record[name]` through the registry with the implicit parents.

    A default is answered for an absent field, and nil when there is none. `PBUnknown` and `PBNoValue` are kept. Notes come from `PBStatements`. Values are converted at read time.

**Carry from Task 10 (its fix round 1, I2): the stored record is converted here.** Task 10's brief says "This task converts" the ERP widget's stored record; Task 10 could not, and this task completes it.
- The record class Step 1 chooses (`PBEntityRecord` under (a), or the wrapper of `PBOpaqueAtom` under (b)) answers the two messages `PBMigrations convert:migrations:reader:` rebuilds a record through: `_pbRecordTypeName` (the stored type name) and `_pbMigratedWithState: aPBFrozenDict` (a new unsaved record of the same type name, with the same persisted parents, holding that state; `PBAtom`'s implementations in `migrations.st` are the model).
- Remove the `PBNotSupportedError` of `PBOpaqueAtom >> _pbMigratedWithState:` (`src/protobase/migrations.st`, "has no class registered in this process"), or make it unreachable from a stored record, and replace the check `'a conversion does not rebuild an opaque atom yet'` of `tests/unit/migrations_read.st` with one that a stored record of a classless type converts.
- `tests/unit/semantic_as_of.st`, the ERP product check: convert the record `snapshot getMutable:` answers itself, not the `MigrationTestRecord` built from its type name and state (the line commented "Plan Task 12a converts the stored record itself"), and compare as before (`'same'` included).
- Close the `docs/not-done.md` entry "A stored record of a type with no class in the image (an opaque atom) is not converted yet".
- Pass the entity's notes, the composed catalog, `exists` and the record builder of relationship types (`records:`, a block from a type name to a builder or nil) to the `PBConversionReader` of an entity read, as rc6's `_conversion_reader` does.

**Steps:**
- [ ] **Step 1: Choose (a) or (b).** Read how rc6 decodes such atoms. Record the choice as the next free P3 row. Then write a failing check that a phase-1 dump, and an open, of a space listing `library_model` does not refuse (P2-2).
- [ ] **Step 2: Write the failing tests.**
  - `entity_read_fields.st` ports the Task 12a rows.
  - `rc6_corpus_implicit_parents.sh` compares, with Python, the resolution of every corpus entity record with implicit parents.
  - `semantic_as_of.st` reads one cell at two versions whose definitions differ. That is the cross-version reading failure the Review Focus names: if the atom cache returned a value tied to one version, the second read would carry the first version's definitions, and this case fails. The case joins Task 9's in the one `semantic_as_of.st` run and shares its corpus recording (Task 9 fix round 1: one recording per run, never one per case, so the file stays within the 600 s cap).
  - `tests/interop/rc6_python_computed.sh` (Task 7 fix round 1, I4) gains the full-database read of S3-P: deal 1 of the database `examples/model/build_python_rule.py` builds, read from its cell through `versionAt:` and `attribute: 'python_expected' of:`, is `PBNotSupportedError` with P3-4's text naming `python_expected` and `erp.Opportunity`, where rc6 answers `6000.0` (already recorded by `py_rc6_python_computed_space.py --python-rule`). Until this task, the cell holds an opaque atom and Task 7 reads a record built in memory under the snapshot's registry.
  - Routed here by Task 10 (its fix round 1): the `migrations_checklist.tsv` rows `test_semantic_migrations.py::test_a_record_written_in_the_old_shape_after_the_migration_converts_on_read` (a record a raw write left in the old shape converts when read) and `test_semantic_backfill.py::test_a_field_turned_into_a_role_is_refused_naming_its_migration` (reading the field a migration turned into a role is refused, naming the migration; the text compared whole through `tests/unit/_rc6refusal.st`) (Task 10 fix round 1: its calls into the migration functions are replayed in `tests/unit/migrations_read.st`; the assertions are this task's). Port them in `entity_read_fields.st` over spaces Python built.
  - Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** the tests, `tests/interop/rc6_corpus_resolution.sh` and `tests/interop/rc6_corpus_dumps.sh` (the phase-1 and phase-2 regressions). Expected: PASS.
- [ ] **Step 5: Commit** `Entity versions: schema, fields, defaults, notes, unknown, D110 records, implicit parents`.

### Task 12b: Entity versions: roles, members, bound references, entry records, maintained aggregates; P2-15 ends

**Files:**
- Modify:
  - `src/protobase/entities.st`;
  - `src/protobase/declarations.st` (P2-15's remaining refusal is removed);
  - `tests/interop/compare_resolution.py` (the COMPUTED value exception is removed; computed values are compared; F13);
  - `tests/unit/semantic_checklist.tsv`;
  - `docs/not-done.md`, `docs/decisions.md` (P2-15 superseded, at the next free P3 number);
  - `docs/deviations.md`: Task 12b removes the deviation "a role is `PBNotSupportedError` until Task 12b navigates it"
    (the *Entity versions* paragraph Task 12a added), and the matching words in `docs/not-done.md`'s
    "Intents run in a session" row and its hold-out sentence (two role reads that answer a version).
- Create: `tests/unit/entity_read_roles.st`.

**Interfaces:**
- Consumes: Task 12a, and "Entity data" in `docs/source/format-spec.rst` at the tag.
- Produces:
  - `PBEntityReader >> navigate: roleName from: aVersion` (:1319).
    - A `one` role answers a version or nil.
    - A `many` role answers `PBMembers` (`Members` :807) in traversal order: a Set by `hash_key`, a List as stored. An absent or nil end is empty.
  - Bound references answer the bound version.
  - Entry records.
  - Maintained aggregates are read as stored.
  - Computed values that navigate roles or read maintained aggregates are now evaluated.

**Steps:**
- [ ] **Step 1: Write the failing tests.**
  - `entity_read_roles.st` ports the Task 12b rows, and checks that Task 7's refused cross-element computed attribute now answers the recorded value.
  - Run `rc6_corpus_resolution.sh`, which now compares computed values.
  - Expected: FAIL.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run.** Expected: PASS.
- [ ] **Step 4: Commit** `Entity versions: roles, members, bound references, maintained aggregates; P2-15 ends`.

**Assumed by the M3/M4 drafts (Task 4 fix round 1).** The chapters' programs run in Task 20 and rely on these; this task's tests cover them.
- **`PBMembers`** answers `size`, `first`, `do:`, `includes:`, `collect:` and `allSatisfy:` (M3 examples 1 and 2, M4 example 2), in traversal order; `collect:` answers a collection that answers `asArray`.
- **Bound references.** On `examples/model/build_erp.py`'s database, deal 4's two `erp.Quote`s read `recipient company` as 'Northgate Trading' and 'Meridian Holdings' (the bound versions), while Pat Doe read now is at 'Meridian Holdings'; the first quote's `recipient` is not `=` to Pat read now, and its `cell` equals hers (M3 edge; rc6: `quote.recipient == pat` is False, `quote.recipient.entity == pat.entity` is True).
- **`cell` is nil for a relationship atom without identity** (an order line; rc6 `version.entity` is None, D108), and names the cell for an identified one (a price agreement).


### Task 13: Relationship identity, valid time, lineage

**Files:**
- Create: `src/protobase/validtime.st`, `tests/unit/valid_time_read.st`.
- Modify:
  - `src/protobase/entities.st`, `src/protobase/semsession.st`;
  - `_st_rc6_semantic_replay.st` (the `lineage` kind);
  - `tests/unit/semantic_checklist.tsv`;
  - `tests/unit/entity_read_roles.st`, `tests/interop/py_rc6_entity_reads.py` and `_rc6_entity_reads.sh` (the role reads at a date, below);
  - `docs/deviations.md` and `docs/not-done.md`: remove the two deviations Task 12b left to this task (the lineage-bound one end refused by `navigate:from:`, and `PBMembers` without rc6's `holds` filter), and the `not-done.md` row "`to_planner(tree)`; following a lineage" keeps only `to_planner`; P3-20's cost column names this task.

**Interfaces:**
- Produces:
  - `PBEntityReader >> navigate:from:` follows a one end bound by lineage (D111): rc6's `resolve_lineage(reader, schema, handle, valid_at)` in `Operations.navigate` (entities.py :1319), the member of the lineage that holds at the session's `valid_at` (now without a date), nil when none holds, and rc6's refusal when two hold. It replaces Task 12b's `PBNotSupportedError` "navigate: the role '<role>' of '<type>' is bound by lineage; ...".
  - `PBMembers` keeps only the members whose period holds at the session's `valid_at` (rc6's `Members._holds`, from `Operations._holding`: a member's type with a `validity`, tested with `period_holds`), and with that filter `size` counts the members that hold (rc6 `sum(1 for _ in self)`), `at:` indexes them (rc6 `list(self)[index]`, which refuses a position out of range with Python's `IndexError`, no counterpart: protoBaseST keeps P3-21's texts with the count of the members that hold, a difference to record in P3-21's row) and `includes:` answers false for a member whose period does not hold. `collection` stays the stored collection, every period included.
  - `PBPeriods` and `PBPeriods class >> period: aPeriod holds: aRecord at: anInstant owner: aTypeName` (`start <= t < end`; an absent end is open). The bounds-only `holds:at:` this line first named was removed in the final fix wave (finding 13 M1): nothing called it.
  - Identified relationships (D108).
  - `PBSemanticSession >> lineageOf: aVersionOrCell` (:764, :1118).
  - `PBSemanticSession >> validAt: anInstant`. It answers a **new** session (D111); the receiver is unchanged.

**Steps:**
- [ ] **Step 1: Write the failing tests.** Port the Task 13 rows, and run `rc6_semantic_replay.sh --kind lineage`. Expected: FAIL.
  - Routed here by Task 12b (its fix round 1). Navigating a lineage-bound one end: record and compare the role reads of rc6's `test_semantic_lineage.py::test_a_lineage_role_follows_the_member_that_holds_at_the_session_date`, `test_without_a_date_a_lineage_role_reads_now`, `test_a_lineage_with_two_members_at_the_date_is_refused_naming_them` (its refusal compared whole through `tests/unit/_rc6refusal.st`) and `test_a_relationship_role_bound_by_lineage_and_one_bound_by_identity`, as a set of `py_rc6_entity_reads.py` (pinned by count and SHA-256) replayed by `tests/unit/entity_read_roles.st`; and add a check that `navigate:from:` on a lineage-bound end no longer answers Task 12b's refusal.
  - Members at a date: no rc6 test navigates a many end at a date, so `tests/unit/valid_time_read.st` adds checks over `examples/model/build_erp.py`'s database, every expected value computed by rc6 (recorded, not typed): a session at 2026-09-01 navigates the gadget's `agreements` to one member (the 39.50 agreement), whose `size` is 1, whose `at: 1` is that member and whose `at: 2` is `PBValidationError` "List position 2 out of range for a list of 1" (rc6's `IndexError` recorded beside it), and which `includes:` the 38.00 agreement no more; without a date both members, and `collection` holds both at every date.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run.** Expected: PASS.
- [ ] **Step 4: Commit** `Relationship identity, valid time and lineage`.

**Assumed by the M3/M4 drafts (Task 4 fix round 1).** The chapters' programs run in Task 20 and rely on these; this task's tests cover them.
- **The extent of a relationship without identity has no members** (`(view extentOf: 'erp.OrderLine') members size` is 0; rc6 answers no rows and no members), and the extent of an identified relationship reads its cells (`(view extentOf: 'erp.PriceAgreement') members` is the one agreement of `build_erp.py`'s data, whose cell is the one `widget agreements first cell` names). If Task 14a, which builds the `extent` origin, lands first, it covers both cases instead.


**Assumed by the M5/M6 drafts (Task 5).** The chapters' programs run in Task 20 and rely on these, on `examples/model/build_erp.py`'s database (P3-8); this task's tests cover them. Every value was computed by rc6 on that database (Task 5's report).
- **Valid time (D109, D111).** The gadget's agreements (`via` the product's `agreements`) at `valid_at` 2026-03-15 and 2026-06-30 select one row, price `38.00`; at 2026-07-01 and 2026-09-01 one row, `39.50` (a period holds from its start up to, not at, its end). A session opened at 2026-09-01 (`view validAt:`) navigates the gadget's `agreements` to the one member that holds then. Without a date the `via` reads both rows (order not part of the answer).
- **Lineage.** `lineage` of the 38.00 agreement answers two members in period order: start 2026-01-01, end 2026-07-01, no predecessor, one successor (the 39.50 cell); then start 2026-07-01, end `None`, one predecessor. The widget's agreement is a lineage of one (no predecessors, no successors). `lineage` of an `erp.Product` raises `ProtoValidationError` containing "has no period". This task answers rc6's members (`entity`, `start`, `end`, `predecessors`, `successors`, handles as cells, `end` nil when open, the dates `CalendarDate`s); M6 reads them through S3-L (decision P3-9), the `PBLineageMember` objects Task 19 builds over them, and the replay compares their data form, with handles as `{"cell": name}`.

### Task 14a: The query engine: origins, where, select, order, limit, of_type, to_planner

**Files:**
- Create: `src/protobase/semquery.st`, `tests/unit/semantic_query_shape.st`.
- Modify:
  - `src/protobase/semsession.st`;
  - `src/protobase/evaluate.st` (`toPlanner:schema:`);
  - `_st_rc6_semantic_replay.st` (the `query` kind, without aggregates);
  - `tests/interop/rc6_python_computed.sh` (the query-part case);
  - `tests/unit/semantic_checklist.tsv`, `tests/unit/declarations_checklist.tsv`.
  - `tests/unit/migrations_checklist.tsv` (the rows Task 10 routed here).

**Interfaces:**
- Consumes: `PBEntityReader`, `PBSchema`, the `PBQuery` planner (`query.st`, `planner.st`, `plans.st`) and `PBPeriods`.
- Produces:
  - `PBExpressionEvaluator class >> toPlanner: anAst schema: aPBSchema` (:831). It answers a `PBQuery` term tree, or nil.
  - `PBSemanticSession >> query: aTree` and `query: aTree members: aBoolean`. They answer `{rows, explain, version, query, terms}`, plus `members` and `diagnostics` when present.
  - `PBSemanticQueryEngine`:
    - `check:` (:2980);
    - the origins `root`, `cell`, `via` and `extent` (D79, :2547);
    - `where`, `select`, `of_type`, `order_by` and `limit`;
    - rows `{entity, type_name, values}` in traversal order;
    - the session's `valid_at` applied as `_dated` does.

**Steps:**
- [ ] **Step 1: Write the failing tests.**
  - Port the Task 14a rows.
  - Run `rc6_semantic_replay.sh --kind query --no-aggregate`, which covers the `STEP6` trees, `QUESTIONS` without aggregates and the chapter queries.
  - The S3-P query-part check in `rc6_python_computed.sh` (F5).
  - Routed here by Task 10 (its fix round 1): the `migrations_checklist.tsv` rows `test_semantic_migrations.py::test_a_query_reads_converted_records_by_the_new_name_and_the_alias` (a where and a select on the new name and on the alias read converted records) and `test_semantic_migrations.py::test_an_index_declared_after_a_rename_reads_every_record` (a where on either name over indexed ends finds every record: the planner never answers for a migrated element) (Task 10 fix round 1: its calls into the migration functions are replayed in `tests/unit/migrations_read.st`; the assertions are this task's).
  - Routed here by Task 12b: the `semantic_checklist.tsv` row `test_semantic_relations.py::test_a_maintained_aggregate_added_to_existing_entities_is_computed_then_maintained`. Its `counts` reads the orders through a query (`via` from the company's cell, `of_type`, `select` of `number` and `line_count`); its version reads (`line_count`, `open_orders`) and the stored aggregates it asserts are compared in `tests/unit/entity_read_roles.st`, so the missing assertion is the query's rows.
  - Routed here by Task 13: the `semantic_checklist.tsv` rows `test_semantic_lineage.py::test_a_lineage_with_two_members_at_the_date_is_refused_naming_them` (missing: the refusal of the query `{"from": ["extent", QUOTE], "select": ["standing.price"], "valid_at": 2026-07-01}`; its attribute, lineage and refusal reads are compared in `entity_read_roles.st`, the refusal whole), `test_semantic_valid_time.py::test_valid_at_composes_with_as_of` (queries at a valid_at through a snapshot and the current version), `test_semantic_valid_time.py::test_a_period_of_datetimes` (queries at two datetime instants) and `test_semantic_valid_time.py::test_the_valid_at_operator_in_a_defined_concept` (the query of the defined concept; its propose refusal is phase 5's). A query's own `valid_at` reads lineage steps through `PBEntityConceptReader >> followRole:step:value:`, which Task 13 added and which reads the session's `validAt`: this task passes the query's date to it.
  - Routed here by Task 13 (the M3/M4 assumption of its block): the extent of a relationship without identity has no members, and the extent of an identified relationship (`erp.PriceAgreement`) reads its cells; Task 13 has no `extent` origin to check them with. Also the M5/M6 valid-time `via` queries at 2026-03-15, 2026-06-30, 2026-07-01 and 2026-09-01 and without a date (Task 13 checks the navigation half in `tests/unit/valid_time_read.st`).
  - Expected: FAIL.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run.** Expected: PASS.
- [ ] **Step 4: Commit** `Semantic query engine: origins, filters, projection, order, limit`.

**Assumed by the M5/M6 drafts (Task 5).** The chapters' programs run in Task 20 and rely on these, on `examples/model/build_erp.py`'s database (P3-8); this task's tests cover them. Every value was computed by rc6 on that database (Task 5's report).
- **Origins, where, order, limit, select (M5 examples 1 and 3, exercises).** Ann's deals where `stage` is `in` the three open stages, ordered by `amount` descending, select `title`, `amount`: Northgate supply 12000, Northgate spares 5000. Every deal ordered by `amount` descending with limit 2, select `number`: 1, 3. `is_unknown`, `has_no_value`, `is_missing` of `expected_close` on Ann's deals select deals 4, 3 and 2. A `where` comparing `date` with a date constant (`>` 2026-02-01) is accepted (its count is in Task 14b's block). A row of a `select` is a Dictionary keyed by the selected names.

### Task 14b: The query engine: aggregates and grouping

**Files:**
- Modify:
  - `semquery.st`;
  - `_st_rc6_semantic_replay.st` (queries with aggregates);
  - `tests/interop/rc6_python_computed.sh` (the aggregate case);
  - `tests/unit/semantic_checklist.tsv`.
- Create: `tests/unit/semantic_query_aggregate.st`.

**Interfaces:**
- Produces:
  - `aggregate` (`sum`, `count`, `min`, `max`, `avg`), exact through `PBDecimalMath`; `avg` divides in the division context;
  - `group_by`;
  - arithmetic, `in`, `is_missing` and `/` terms;
  - aggregates over members with a period at `valid_at`;
  - the `skipped_unknown` caveat (rc6's `counting_skipped` and `_skipped_caveats`, D83: the `UNKNOWN` terms an aggregate skips, counted per term path). Until this task, `rc6_semantic_replay.sh` holds out every query answer carrying one, as "held out (task 14b, skipped_unknown): N"; drop that hold-out here (routed by Task 14a fix round 1).

**Steps:**
- [ ] **Step 1: Write the failing tests.**
  - Port the Task 14b rows.
  - Run `rc6_semantic_replay.sh --kind query`, now covering every query, including `QUESTIONS`, `ERP_QUESTIONS` and `booked_sales`.
  - The S3-P aggregate check.
  - Routed here by Task 13: the `semantic_checklist.tsv` rows `test_semantic_relationship_identity.py::test_an_identified_relationship_is_a_role_target` (missing: the `count` aggregate over `via` lines and shipments; its member and role reads are compared in `entity_read_roles.st`), `test_semantic_lineage.py::test_a_query_step_through_a_lineage_role_resolves_at_the_query_date` (selects, a `via`, a `sum` and a nested query through a lineage role at a `valid_at`), `test_semantic_valid_time.py::test_valid_at_keeps_the_records_whose_period_holds_the_date` (extent selects, `sum` and `count`, a maintained aggregate at the date) and `test_semantic_valid_time.py::test_the_valid_at_operator_in_a_where` (wheres with the `valid_at` operator, a `sum` among them).
  - Routed here by Task 14a: the 5 queries with an aggregate that `py_rc6_entity_reads.py` set `query` records and holds out (`tests/unit/semantic_query_shape.st`: "5 held out for Task 14b"); replay them there and drop the hold-out. They are the missing assertions of the rows `test_semantic_agent_writes.py::test_a_parameter_is_valid_only_in_a_verified_query` (the session query's `param` refusal; its `operations.query` half is Task 18's), `test_semantic_relations.py::test_sales_by_order_date_use_the_index` (the `count` over `order_lines`, 24), `test_semantic_extent.py::test_an_empty_extent` (the `count` over the empty extent, 0) and `test_semantic_query_keys.py::test_a_member_lacking_the_ordered_term_sorts_last_and_never_wins_a_limit` (the `min` and `max` of `list_price`); their other queries are compared in `semantic_query_shape.st`.
  - Routed here by Task 14a (fix round 1, from Task 16): the `semantic_checklist.tsv` row `test_semantic_erp_experiment.py::test_the_starting_cells_are_what_the_fixtures_promise` (missing: its `get` and `navigate` reads, the record classes of the company and the key account, the order's state and lines, the widget absent from its products; its payments query is compared in `semantic_query_shape.st`) and the `statements_checklist.tsv` row `test_semantic_data_types.py::test_a_fresh_process_reads_records_of_a_data_type_without_its_code` (missing: the output of the second rc6 process, which reads the records through extent queries). Neither is in a pinned recording yet: extend `py_rc6_entity_reads.py` with a set for them (pinned by count and SHA-256, as its other sets are) and compare them.
  - Expected: FAIL.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run.** Expected: PASS.
- [ ] **Step 4: Commit** `Semantic queries: aggregates and grouping, exact`.

**Assumed by the M3/M4 drafts (Task 4 fix round 1).** The chapters' programs run in Task 20 and rely on these; this task's tests cover them.
- **A sum is answered in the kind of its term** (`_in_term_kind`, D89): a sum over no decimals is `Decimal` 0, printing `'0'` (M4 exercise 2: Bob's won deals). A sum of `amount / 3` over order 1's lines is `175.8333333333333333333333333` (exact addition of two 28-digit quotients), and an `avg` of probabilities `0.4`; each is compared by `printString`.
- **The answer's row** holds the aggregate under the operation's name (`row at: 'sum'`, `row at: 'avg'`), one row without `group_by` (P3-6).


**Assumed by the M5/M6 drafts (Task 5).** The chapters' programs run in Task 20 and rely on these, on `examples/model/build_erp.py`'s database (P3-8); this task's tests cover them. Every value was computed by rc6 on that database (Task 5's report).
- **Counts (M5 example 1, example 3, exercises).** Ann's deals: count 4; the open ones (`in` the three open stages): 2. Orders whose `date` is `>` 2026-02-01 (a date constant): 6. Deals whose `stage` is `in` won and lost: 2.
- **Grouping (M5 example 2, example 3).** Orders grouped by `["attr", "business_unit", "name"]`, `sum` of `total`, ordered by the aggregate descending: `[{"group": ["Wholesale"], "sum": 13560.00}, {"group": ["Retail"], "sum": 1391.50}]`. Deals grouped by `expected_close`, `count`: four groups, `[None]` 2, `["2027-03-31"]` 1, `[NO_VALUE]` 1, `[UNKNOWN]` 1. **A missing group value is `None`** (nil in Smalltalk), distinct from `NO_VALUE` and `UNKNOWN`. Deals grouped by `owner.login`, `min` of `expected_close`: Ann's row has `min` `'2027-03-31'`; **Bob's row is `{"group": ["bob"]}`, with no operation key, because no member contributes a value** (rc6 drops the key, it does not answer `None`); the answer carries the caveat `{"kind": "skipped_unknown", "skipped": 1, "path": "/aggregate/1"}` for deal 4's UNKNOWN. Deals grouped by `owner.login`, `count`, ordered by the aggregate descending: ann 4, bob 1. Group order without `order_by` follows traversal (cell names are random): the programs never rely on it.
- **`order_by` on the aggregate** needs `group_by` (rc6 refuses `"An 'order_by' term 'aggregate' needs a 'group_by'"`); `[["attr", "aggregate"], ...]`, which a path String `'aggregate'` gives, is refused in a grouped query ("A grouped query's 'order_by' terms are its group terms or 'aggregate', not ['attr', 'aggregate']"), and in an ungrouped one as an attribute the type does not declare.

### Task 15: Refusals before reading, caveats, diagnostics, history reads

**Files:**
- Create: `src/protobase/semdiag.st`, `tests/unit/semantic_query_checks.st`.
- Modify:
  - `semquery.st`, `semsession.st`;
  - `src/protobase/evaluate.st` (`checkKinds:schema:`);
  - `tests/interop/rc6_refusal_texts.tsv`;
  - `tests/unit/semantic_checklist.tsv`, `tests/unit/statements_checklist.tsv`.

**Interfaces:**
- Produces:
  - `PBKinds class >> checkKinds: anAst schema: aPBSchema` (`kinds.query_refusals`; F6).
  - `refuse_before_reading`: a comparison across kinds, a value outside enforced `values`, and `undeclared_value` warnings.
  - `unit_findings` (`mixed_units`, D102).
  - `query_caveats` :692.
  - `since`, with `definition_changed` (:880, D105).
  - Task 14a implemented the `valid_time_unrestricted` caveat and the refusal of an `as_of` that does not name the session's version (`PBSemanticSession >> query:members:`); they are no longer this task's products.
  - `diagnose` :436, as far as `query` uses it.
  - The D101 reason inside queries. The `describe` part is Task 11's.

**Steps:**
- [ ] **Step 1: Write the failing tests.** Port the Task 15 rows, and run `rc6_semantic_replay.sh --kind query` (refusals and trees with `as_of`, `since` and `valid_at`). Routed here by Task 13: the `semantic_checklist.tsv` rows `test_semantic_lineage.py::test_a_query_without_a_date_takes_the_session_date_or_now` (the query echo of the session date, the extent at that date, the `valid_time_unrestricted` caveat) and `test_semantic_valid_time.py::test_valid_at_leaves_types_without_a_period_alone` (no caveat for a type without a period). Expected: FAIL.
  - Routed here by Task 14a: the `semantic_checklist.tsv` row `test_semantic_extent.py::test_check_query_knows_an_extent` (missing: `operations.check_query` answering `ok` and `diagnostics`, an `undeclared_value` warning for `state == 'shipped'`, and its refusal of an undeclared `select`).
  - Routed here by Task 14b: the `diagnostics` of 9 aggregate answers (`mixed_units` unit findings): 6 of the rc6 tests recorded by `py_rc6_entity_reads.py` set `aggregate` and 3 of the M4/M5 queries recorded by `py_rc6_query_aggregate.py` (M4 exercises 1 and 2, M5 by business unit). `tests/unit/semantic_query_aggregate.st` compares them without the key, the counts (6 and 3) and the codes pinned; drop that strip here and compare them whole. Likewise `rc6_semantic_replay.sh` compares 45 corpus answers without their `mixed_units` diagnostics and holds out 16 for this task, pinned per space by `tests/interop/rc6_semantic_query_pins.tsv` (Task 14b fix round 1): empty its stripped column and its task15 column as this task answers them, then retire the file.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run.** Expected: PASS.
- [ ] **Step 4: Commit** `Semantic queries: refusals before reading, caveats, diagnostics, history`.

**Assumed by the M5/M6 drafts (Task 5).** The chapters' programs run in Task 20 and rely on these, on `examples/model/build_erp.py`'s database (P3-8); this task's tests cover them. Every value was computed by rc6 on that database (Task 5's report).
- **Refusals before reading** (M5 example 3; the programs check these fragments, so a text mapped in `rc6_refusal_texts.tsv` keeps them, or Task 20 updates the program): `state == 'Z'` on `erp.SalesOrder` (values enforced) is `PBValidationError` containing "can never hold"; `date > '2026-02-01'` (a text) containing "values of different kinds are never equal or ordered"; `order_by` `[["attr", "aggregate"], "desc"]` on deals grouped by `owner.login` containing "group terms or 'aggregate', not"; the aggregate term without `group_by` containing "'aggregate' needs a"; `since` 9 read at version 5 containing "later than the version the query reads".
- **Warnings and caveats.** `stage == 'closed'` (and `'Won'`) on Ann's deals runs, no rows, `diagnostics` exactly one `undeclared_value`, severity `warning`, whose `repair` lists `'lead', 'qualified', 'proposal', 'won', 'lost'`. A `sum` of `erp.SalesOrder.total` carries exactly one diagnostic, `mixed_units` (warning, "unit not checked"). The gadget's agreements without `valid_at` carry exactly one caveat, `{"kind": "valid_time_unrestricted", "type_name": "erp.PriceAgreement"}`; with `valid_at`, none.
- **`since` (D105).** Orders grouped by business unit name, `sum` of `total`, `since` 5, read at version 9: one `definition_changed` caveat, `element` `erp.SalesOrder.total`, `changed` `["qualified_definitions"]`, `paths` `["/aggregate/1"]`, two `statements`, each `version` `{"number": 9}`, `status` `accepted`, `attribution` `{"agent": "sales-glossary", "activity": "glossary review"}`, `reason` `None`; the rows equal version 5's. Read at version 5 with `since` 5: no caveat. A `since` over products after the rename carries none (names are not compared).

### Task 16: The full corpus replay

**Files:**
- Modify:
  - `tests/interop/rc6_semantic_replay.sh`: a `--full` mode, which is the default when no filter is given;
  - `tests/interop/rc6_refusal_texts.tsv`;
  - `docs/not-done.md` (the `pending_writes` list, counted).
- Fixes go to the owning task's files.

**Interfaces:**
- Produces: the replay of every call kind over every space.
  - Recorded and replayed counts per space and kind must equal `counts.json`.
  - Calls with `pending_writes` and the Q4 hold-out list are not replayed. They are listed and counted against the pinned numbers, and gate Q5 and Q4 decide them.

**Steps:**
- [ ] **Step 1: Run** `compare_semantic_selftest.sh`. Expected: PASS.
- [ ] **Step 2: Run** `rc6_semantic_replay.sh`. Each difference is fixed in the file of the task that owns it, and the fix commit names that task. Never add an exception to the comparator.
- [ ] **Step 3: Run again** until it reports 0 differences outside the two pinned lists, with the counts equal. Expected: PASS.
- [ ] **Step 4: Commit** `rc6 semantic corpus replay: every recorded answer equal`. The body reports the counts, the `pending_writes` count and the Q4 count.

---

## The gate (Task 17): after the independent core, before the front end and the step-6 subset

### Task 17: The maintainer's answers on the spelling and the scope

**Files:**
- Modify:
  - `docs/decisions.md` (one row per answer, at the next free P3 numbers);
  - P3-1 and P3-4 ("pending gate" replaced by the answer);
  - the read API sketch (section 6);
  - **the spec, section 6, only if Q3, Q4 or Q5 moves scope or narrows the acceptance** (F18). Each change is marked "moved by the gate answers of <date>, decision P3-n";
  - `.superpowers/sdd/2026-12-18-rc6-parity/progress.md`;
  - the checklists;
  - Step 5's files.

The questions are asked in one message, each with its recommendation:

1. **Q1: Entity accessors through `doesNotUnderstand:` over the catalog (S3-A), and a miss raises `doesNotUnderstand:`, an explicit departure from P2-18 for entity versions?** Recommended: yes to both. Names are verbatim, `_`-prefixed names are not accessors, and `respondsTo:` answers the catalog's names.
   - Why the catalog dispatch: the platform is late-binding, and the stored catalog is the single source of truth.
   - Why the departure: a catalog closes an entity's names, so a misspelt name is an error to catch. P2-18's nil exists because registry views read open records.
   - Its own decision row records the departure.
   - Cost if wrong: Task 19's `PBEntityVersion` only.
2. **Q2: The query spelling S3-Q and the answer S3-R, as written?** Recommended: yes.
   - Why: they complete the sketch for the tree keys the corpus uses, and `asTree` equality checks them against every recorded tree.
   - Cost if wrong: Tasks 19-20 and the code blocks of the drafts.
3. **Q3: Bring the step-6 agent subset forward from phase 6?** The subset is `fromJson:`, the agent `describe` with screening, verbalization, redaction and withholding, `list_entities`, and catalog-mode `query`. Recommended: yes, as Task 18. The rest of the agent stays in phase 6.
   - Why: step 6 and "the same JSON as `describe`" are defined by `proto_db/agent/step6.py`, which builds from the agent operations.
4. **Q4: `library_model` (01a) and `erp_priced` (08) have no Smalltalk version "for good", yet their printed queries are in the acceptance.** Recommended: write Smalltalk versions as test fixtures under `tests/fixtures/modules/`, loaded only by the replay harnesses, and not shipped in `src/`.
   - Why: the acceptance then holds with no allowance, and the library stays free of tutorial-only modules.
   - `not-done.md`'s "for good" becomes "not shipped; test fixtures only".
5. **Q5: Recorded queries over pending writes.** Recommended: defer them to phase 5, listed call by call and pinned by count; the spec's acceptance sentence is amended to say so.
   - Why: they need the write path.
   - Answering them at the start version would be a silent difference.
6. **Q6: The S3-P refusal (P3-4).** Recommended: `PBNotSupportedError` with "The computed attribute '<name>' of '<type>' is defined in Python; protoBaseST does not evaluate Python", on evaluation only; `describe:` shows the attribute.
   - Why: the spec asks for a refusal that names the language, and it matches P2-15's form.
7. **Q7 (confirm or redirect): Decimal arithmetic in protoBaseST (P3-1, built in Task 6).** Recommended: keep it for 0.5.0, and offer protoST a proposal afterwards.
   - Why: otherwise the milestone waits on a protoST release, and the vectors make a later swap mechanical.
8. **Q8 (confirm): the S3-A refinement of decision P3-9.** An alias answers through `doesNotUnderstand:` and `respondsTo:`, and `record` answers the converted record, the stored one being `getMutable:`. Recommended: yes; it follows rc6 (`entities.py:1297`, :675-683, :1245) and is not a new choice.
   - Cost if wrong: Task 19's `PBEntityVersion` and two checks of M6 example 2.
9. **Q9 (confirm or redirect): S3-L, lineage members as `PBLineageMember` objects with `asDictionary` for rc6's data form (decision P3-9).** Recommended: yes, as P3-3 chose for `describe:`.
   - Cost if wrong: Task 19's `lineageOf:`, M6's edge program and exercise 3.

**Steps:**
- [ ] **Step 1: Ask** the nine questions in one message, each with its recommendation, reason and cost if wrong. Record the maintainer's words verbatim.
- [ ] **Step 2: Record the answers.**
  - Write one row per answer at the next free numbers. Q1's row names the P2-18 departure.
  - Update P3-1 and P3-4.
  - Update the sketch.
  - Edit the spec only under the condition above.
- [ ] **Step 3: Reassign rows conditionally** (F17).
  - Only if Q3 is answered no: the agent subset rows move from `deferred 18` to `deferred phase-6`, and Task 18 shrinks to the JSON reader.
  - Only if Q5 is answered yes: the `pending_writes` list moves to `phase-5` in `not-done.md`.
  - Run the checklists. Expected: PASS.
- [ ] **Step 4: Commit** `Phase 3: the maintainer's answers recorded`.
- [ ] **Step 5: Apply Q4's answer** (F4). This is a separate commit after Step 4.
  - If the answer is yes:
    - Write `tests/fixtures/modules/library_model.st` and `erp_priced.st` in S1-D form, taking the chapters' Python definitions at the tag (01a, 08) as the source.
    - Teach `rc6_semantic_corpus.sh` and the replay to load them.
    - Empty the Q4 hold-out list.
    - Re-run `rc6_semantic_replay.sh`. Expected: PASS, 0 differences, and a Q4 hold-out count of 0.
    - Update `not-done.md:115-135` and `rc6_corpus_modules.tsv`.
    - Commit `Q4: Smalltalk test fixtures for library_model and erp_priced; replay complete`.
  - Otherwise, the list stays pinned and becomes a phase-scoped deferral in `not-done.md`.

## After the gate (Tasks 18-22, run only once Task 17 Step 4 is committed)

### Task 18: The JSON reader and the step-6 agent subset

**Files:**
- Create:
  - `src/protobase/agentread.st`;
  - `tools/step6.st`, `tools/step6.sh`;
  - `tests/interop/rc6_step6.sh`;
  - `tests/unit/agent_withholding.st`.
- Modify:
  - `src/protobase/semjson.st` (`fromJson:kind:`);
  - `src/protobase/semsession.st` (`verbalization:`; F20);
  - `tests/unit/semantic_json.st`;
  - `tests/unit/agent_checklist.tsv`, `tests/unit/semantic_checklist.tsv`;
  - `docs/reference.md`, `CHANGELOG.md`.

**Interfaces:**
- Consumes: `PBSemanticSession`, `PBSemanticJson`, and `operations.py`'s `_described`, `list_entities`, catalog-mode `query` and withholding.
- Produces:
  - `PBSemanticJson class >> fromJson: data kind: k`.
  - `PBAgentRead class >> on: aSession`, with `describe: t`, `listEntities: filterOrNil` and `query: aTree`.
  - `PBSemanticSession >> verbalization: t` (`verbalize` :108).
  - `tools/step6.sh --path SPACE --database NAME --out FILE [--canonical FILE]` (handoff :110, :134).

**Steps:**
- [ ] **Step 1: Write the failing tests.**
  - `semantic_json.st` covers the reading forms.
  - `agent_withholding.st` covers Review Focus 5.
  - `rc6_step6.sh`:
    1. builds the demo space (`semantic_demo.py --workdir` under `mktemp -d`);
    2. runs `tools/step6.sh`;
    3. extracts rc6's `tests/` with the recipe (F12) and runs `PROTODB_ST_STEP6_DB=... PROTODB_ST_STEP6_OUTPUT=... PROTODB_ST_CANONICAL=... python -m pytest -p no:cacheprovider --basetemp "$RC6_TESTS/pytest" --rootdir "$RC6_TESTS" "$RC6_TESTS/tests/conformance/test_catalog_cross_language.py"` with `PYTHONDONTWRITEBYTECODE=1`;
    4. then runs `PROTOBASEST_STEP6_CMD=tools/step6.sh python docs/kit/semantic/semantic_demo.py --workdir <tmp>`, with the kit taken from the venv archive.
  - Routed here by Task 13: the `semantic_checklist.tsv` row `test_semantic_valid_time.py::test_validity_declares_a_period_and_its_fields` (missing: the agent describe's `validity` and its absence from the baseline describe; its session describes are Task 11's reads).
  - Routed here by Task 14a: the `semantic_checklist.tsv` row `test_semantic_extent.py::test_the_raw_engine_refuses_an_extent` (missing: `entities.query_stored`, the raw engine over a snapshot, refusing an `extent` origin with "extent ... catalog"), and the `operations.query` half of `agent_checklist.tsv`'s `test_semantic_agent_writes.py::test_a_parameter_is_valid_only_in_a_verified_query` (its session half, the session query's `param` refusal, is compared in `semantic_query_shape.st` since Task 14b; the row is deferred here for this half).
  - Routed here by Task 14b: the `semantic_checklist.tsv` row `test_semantic_empty_aggregates.py::test_a_verified_query_whose_parameter_matches_nothing_answers_a_decimal` (its ungrouped sum, `["sum", ["attr", "amount"]]`, runs through `operations.query` only, a verified query with a parameter; no session query of its own is recorded).
  - Routed here by Task 14a (fix round 1): the agent-only parts of rc6's `_ordered` and `_indexed` that Task 14a did not port: `check_kinds` between adjacent ordered values, `_planned_comparisons`, the `checking()` walk, and the `semantic_part` tagging (`_tagged`, `_evaluated`). Port them with the agent's query.
  - Routed here by Task 15 (and its fix round 1): the 31 `semantic_checklist.tsv` and `statements_checklist.tsv` rows whose rc6 tests call the agent's `operations.query` or `operations.check_query` (`py_rc6_entity_reads.py` sets `checks`, `diagnostics` and `enforced` count them in each test's `unrecorded` as `agent query` and `agent check_query`; the missing assertion of each row is the answer of those calls, named in its reason): `test_semantic_extent.py::test_an_extent_as_of_reads_the_entities_of_that_version`, `test_semantic_extent.py::test_check_query_knows_an_extent`, `test_semantic_static_kinds.py::test_check_query_reports_it_as_an_error_whatever_is_stored`, `test_semantic_static_kinds.py::test_what_one_kind_compares_is_answered`, `test_semantic_static_kinds.py::test_arithmetic_and_sums_over_a_kind_they_do_not_take_are_refused_over_no_member`, `test_semantic_diagnostics.py::test_a_unit_whose_source_is_not_a_path_is_stated_as_not_checked`, `test_semantic_diagnostics.py::test_a_count_reads_no_unit`, `test_semantic_diagnostics.py::test_a_caveat_warns_and_rows_still_come`, `test_semantic_diagnostics.py::test_a_checked_query_answers_diagnostics_instead_of_rows`, `test_semantic_diagnostics.py::test_a_clean_checked_query_answers_as_before`, `test_semantic_diagnostics.py::test_check_query_answers_ok_or_the_diagnostics`, `test_semantic_diagnostics.py::test_check_query_refuses_what_query_refuses`, `test_semantic_diagnostics.py::test_check_query_refuses_an_undeclared_step`, `test_semantic_diagnostics.py::test_check_query_refuses_an_undeclared_attribute_as_query_does`, `test_semantic_diagnostics.py::test_a_step_in_the_wrong_direction_is_refused_and_check_query_still_names_the_inverse`, `test_semantic_diagnostics.py::test_a_declared_path_still_answers`, `test_semantic_diagnostics.py::test_check_query_and_query_give_the_same_text_for_a_many_step`, `test_semantic_diagnostics.py::test_a_many_step_over_entities_whose_end_is_empty_is_refused_not_an_empty_answer`, `test_semantic_diagnostics.py::test_check_query_says_the_same`, `test_semantic_diagnostics.py::test_an_enforced_list_answers_a_comparison_that_depends_on_the_data_with_a_warning`, `test_semantic_diagnostics.py::test_an_enforced_list_refuses_a_comparison_that_can_never_hold`, `test_semantic_audits.py::test_query_caveats_name_the_rule_its_level_and_report`, `test_semantic_audits.py::test_a_query_that_reads_no_attribute_of_a_rule_has_no_caveat`, `test_semantic_statement_kinds.py::test_a_query_of_a_stored_qualified_defined_concept_is_refused_saying_why`, `test_semantic_statement_kinds.py::test_diagnose_and_describe_explain_a_stored_qualified_concept`, `test_semantic_definition_changes.py::test_an_as_of_point_compares_its_own_catalog_with_since`, `test_semantic_definition_changes.py::test_check_query_accepts_since_and_refuses_what_query_refuses`, `test_semantic_definition_changes.py::test_a_verified_query_reference_takes_since`, `test_semantic_caveat_dependencies.py::test_a_sum_of_a_computed_attribute_warns_of_the_unit_of_what_it_adds_up`, `test_semantic_caveat_dependencies.py::test_a_computed_attribute_that_declares_its_own_unit_is_judged_by_it`, `test_semantic_caveat_dependencies.py::test_a_computed_attribute_that_reads_no_unit_has_no_unit_warning`. Of them, 8 also make session queries or diagnoses, compared in `tests/unit/semantic_query_checks.st`, `semantic_query_diagnostics.st` or `semantic_query_enforced.st`. `test_semantic_statement_kinds.py::test_diagnose_and_describe_explain_a_stored_qualified_concept` also asserts `s.describe(ORDER, qualifiers={"region": "AR"})`, whose `not_computed` text names the qualified concept (the agent describe; no set records it). Port the agent calls here and mark the rows ported.
  - Routed here by Task 15 fix round 1: the `semantic_checklist.tsv` row `test_semantic_static_kinds.py::test_a_program_query_refuses_it_too_and_diagnose_reports_it` (missing: `entities.query_stored` over a snapshot, the raw engine, answering `[{"count": 0}]` where no kind is declared, D28; its session queries and diagnose calls are compared in `semantic_query_checks.st`).
  - Expected: FAIL.
- [ ] **Step 2: Implement**, and port the subset's rows.
- [ ] **Step 3: Run.** Re-run `rc6_semantic_replay.sh`. Expected: PASS. All 11 cross-language tests pass, and the demo's step 6 reports equal.
- [ ] **Step 4: Commit** `Step 6: agent-form describe and query, cross-language tests pass`.

### Task 19: The front end: model view, entity versions, the query spelling, the description object

**Files:**
- Create:
  - `src/protobase/model.st`;
  - `src/protobase/modelquery.st` (including the new class `PBAttr`; no class of that name exists at `5b38257`);
  - `tests/unit/model_view.st`;
  - `tests/interop/rc6_query_spelling.sh`.
- Modify:
  - `src/protobase/space.st` (`aSnapshot model`);
  - `tests/unit/_ivar_allowlist.txt`;
  - `tests/docs/pending_selectors.tsv` (rows removed);
  - `tests/unit/migrations_checklist.tsv` and `tests/unit/declarations_checklist.tsv` (the rows Task 10 and Task 8 routed here), and `tests/unit/semantic_checklist.tsv` (the row Task 12a routed here);
  - `docs/deviations.md` and `docs/not-done.md` (the intent-binding deviation ends);
  - `docs/reference.md` ("Semantic model (read side, 0.5.0)");
  - `CHANGELOG.md`.

**Interfaces** (the sketch, plus S3-A, S3-Q, S3-R and S3-D, as the gate answered them):
- `aSnapshot model` answers a `PBModelView`, with:
  - `entities` and `entitiesMatching:`;
  - `describe:` and `describe:qualifiers:`;
  - `verifiedQueriesOf:`;
  - `version` and `versionRef`;
  - `entityAt:`;
  - `from:via:` and `extentOf:`;
  - `query:`;
  - `statementsAbout:` and `statementsAbout:kind:`;
  - `lineageOf:`;
  - `validAt:`, which answers a new view.
- `PBEntityVersion`:
  - `at:`, `record` and `cell`;
  - `=` and `hash`, by entity and record;
  - `doesNotUnderstand:` and `respondsTo:` per S3-A: a miss raises, `_` names are excluded, and Q1's decision row is cited in the method comment.
  - Binding an intent to a version: Task 19 decides (a decision row at the next free P3 number) and implements what
    a version answers for an intent's name, `PBEntityVersion >> attribute:`/`doesNotUnderstand:` and
    `PBEntityReader >> attribute:of:`, which Task 12a refuses with `PBNotSupportedError` "The intent '<name>' of
    '<type>' is read from a version; binding an intent to a version is not implemented in this version
    (not-done.md)". It removes that deviation from `docs/deviations.md` and the intent half of `docs/not-done.md`'s
    "Intents run in a session" row (running an intent that writes stays phase 5's), and adds both files to its
    Modify list.
  - A read off the record of a version (rc6's `version.record.<name>`, an undeclared name reading None): the
    `semantic_checklist.tsv` row `test_absent_still_reads_none_without_the_opt_in`, routed here by Task 12a.
- `PBModelQuery`: operators per the sketch and S3-Q; terminals `asArray`, `do:`, `first`, `firstOrNil`, `members` and `answer`; and `asTree`.
- `PBAttr` and `PBAggregate` (S3-Q as amended by P3-6: one aggregate, its term a `PBAttr` expression or a path String).
- `PBDescription`, `PBDescribedElement` and `PBModelAnswer`.

**Steps:**
- [ ] **Step 1: Write the failing tests.**
  - `model_view.st` covers each selector, immutability, `=` and `hash`, a miss on an entity version raising `doesNotUnderstand:`, and a `_`-prefixed catalog name not answered.
  - `rc6_query_spelling.sh` checks that, for every recorded tree, the Smalltalk spelling's `asTree` equals the tree, and that `answer asDictionary` equals the recorded answer through `compare_semantic.py --strict`.
  - Expected: FAIL.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run.** Expected: PASS.
  - Routed here by Task 8 (its fix round 1): the `declarations_checklist.tsv` row `test_semantic_classes.py::test_describe_class_method_needs_a_snapshot` (the class-side describe of a semantic type takes a read snapshot; rc6's `ProtoUserError` text is recorded in the compose vectors' `raises` of that test). Port it in `model_view.st` with the S3-D spelling, its refusal compared whole through `tests/unit/_rc6refusal.st`.
  - Routed here by Task 10 (its fix round 1): the `migrations_checklist.tsv` rows `test_semantic_migrations.py::test_rename_reads_old_records_under_the_new_name` (an entity version of a record stored before a rename reads the new name and the alias) and `test_semantic_migrations.py::test_a_snapshot_before_a_migration_reads_the_old_values` (the old values at the snapshot before a rename and a change of type; the new name, the alias and the converted value at the current one) (Task 10 fix round 1: its calls into the migration functions are replayed in `tests/unit/migrations_read.st`; the assertions are this task's). Port them in `model_view.st` with the alias read of decision P3-9.
- [ ] **Step 4: Commit** `The model view: entity versions, the query spelling, the description object`.

**Assumed by the M3/M4 drafts (Task 4 fix round 1).** The chapters' programs run in Task 20 and rely on these; this task's tests cover them.
- **`PBDescribedElement >> at:`** reads `cardinality`, `inverse`, `target`, `binding`, `ordered` and `languages`, and `PBDescription >> at:` reads `identified` (M3 examples 1 to 3, M4 edge).
- **`record`** answers an object that answers `hasDefinedAttr:` (M4 examples 1 and 2).
- **A miss's message contains the selector** (S3-A, Q1): M3 exercise 3 checks `MessageNotUnderstood` containing 'ownr'.
- **`from:via:` takes an entity version** as its source (M4 example 2, `view from: order via: 'lines'`), and `aggregate:` with `PBAggregate sum:`, `avg:` takes a `PBAttr` expression or a path String (M4, P3-6).
- **A model name with an underscore inside is answered**: `deal python_expected` goes through `doesNotUnderstand:` to the evaluator and its S3-P refusal (M4 edge); only `_`-prefixed names are excluded.
- The M3/M4 drafts no longer use `view query:` with Dictionary trees or `{'cell'. name}` (fix round 1 rewrote them in S3-Q); `query:` stays part of this task's interface for the trees Python and an agent send.


**Assumed by the M5/M6 drafts (Task 5).** The chapters' programs run in Task 20 and rely on these, on `examples/model/build_erp.py`'s database (P3-8); this task's tests cover them. Every value was computed by rc6 on that database (Task 5's report).
- **The query spelling.** `PBAttr`: `isIn:` (`["in", term, ["const", [...]]]`), `isMissing`, `isUnknown`, `hasNoValue`, `gt:` with a `CalendarDate`. `PBModelQuery`: `groupBy:` with path Strings (`{'business_unit.name'}`, `{'expected_close'}`, `{'owner.login'}`), `take:`, `project:`, `since:` with an Integer, `validAt:` with a `CalendarDate`. **`orderBy: #aggregate descending:` is told from `orderBy: 'aggregate' descending:` by `isSymbol`**, never by `=`: in protoST `#aggregate = 'aggregate'` and `'aggregate' = #aggregate` both answer true; the String is a path (`["attr", "aggregate"]`), which rc6's check refuses in a grouped query as neither a group term nor the aggregate. `PBAggregate count` and `min:`.
- **The answer.** `rows` of a grouped query: each a Dictionary with `'group'` (an Array; a missing group value is nil, `NO_VALUE` and `UNKNOWN` are `PBNoValue default` and `PBUnknown default`) and the operation's key, **absent when no member contributes** (`includesKey: 'min'` false for Bob). `diagnostics` and `caveats` answer Arrays of Dictionaries (empty when the key is absent, S3-R).
- **The view.** `versionRef` (a reference text `db snapshotAt:` takes back, reading an equal entity version), `validAt:` (a new view whose navigation keeps the members whose period holds), `lineageOf:` (an entity version) answers an Array of `PBLineageMember`, S3-L (decision P3-9): `entity`, `predecessors` and `successors` answer `PBEntityVersion`s read in the receiving view, `start` and `end` the dates (`end` nil when open), and `asDictionary` rc6's data form with `{"cell": name}` handles; M6 checks `lineage first entity = old`, `lineage first successors first price`, and `(lineage first asDictionary at: 'entity') at: 'cell'`. `PBDescription migrations` answers an empty Array when rc6's description has no `migrations` key; `PBDescribedElement at:` reads `aliases` and `values_enforced`. `PBMembers detect:` (M6 edge). An alias of the catalog (`widget sku` after the rename) answers through `doesNotUnderstand:`, and a name that the version's catalog does not give (`code` at version 8) raises it.
- **`record` (decision P3-9, refining S3-A).** `aEntityVersion record` answers the record as read, converted by the version's migrations, as rc6's `Version.record` does: at version 9 the widget's `record hasDefinedAttr: 'code'` is true and `'sku'` false (M6 example 2). The stored record is `aSnapshot getMutable: aCell`, which holds `sku`. `=` and `hash` stay by entity and stored record (rc6 keeps the stored record in `_stored`).

### Task 20: The model track runs: M0-M6 and M8 example 2

**Files:**
- Modify:
  - the 13 guarded programs: 12 of M0-M2, plus `08_modules_and_extension_2_realistic.st`;
  - the M3-M6 programs (guards removed);
  - `docs/tutorial/model/*.md`;
  - `tests/run_tests.sh` (`TOOLING`, if needed);
  - `docs/not-done.md` (:340-353);
  - `CHANGELOG.md`.

**Steps:**
- [ ] **Step 1: Remove the guard lines one chapter at a time** and run `tests/run_tests.sh examples/model/<chapter>*`. Fix each failure at its owner: the library when the program follows the spelling, the program and the text when it does not.
- [ ] **Step 2: Carries.**
  - M1's example 2 sums decimals with `+`, which protoST's `Decimal` lacks: rewrite it on Task 6's arithmetic or as one aggregate query (carry recorded in Task 6).
  - The M4 edge program reads a second database, `examples/model/build_python_rule.py`'s, from `PROTOBASEST_MODEL_PYTHON_RULE` (P3-7); whatever runs the model programs builds and exports it as it does `PROTOBASEST_MODEL_ERP`, and needs Task 7's spelling for `_erp_python_rule.st`.
  - M8 example 2's Decimal print (`6000.0`).
  - The M2 edge runs.
  - The M1 `PBValidationError` edge (P3-2).
  - `glossary-ok` markers in M3-M7.
- [ ] **Step 3: Run** `tests/run_tests.sh examples/model`, and the guards `tests/docs/model_glossary_order.sh`, `tutorial_chapters_sync.sh`, `markdown_anchors.sh` and `reference_selectors.sh`. Expected: PASS, with no SKIP among M0-M6 and M8.
- [ ] **Step 4: Commit** `Model track: chapters M0-M6 and M8 run`.

### Task 21: Learner review of M3-M6

**Files:**
- Create: `docs/tutorial/model/reviews/2026-12-phase3.md`.
- Modify: whatever the findings touch; `docs/decisions.md` (the review row, at the next free P3 number); `CHANGELOG.md`.

**Interfaces:**
- Consumes: the protocol of `docs/superpowers/plans/2026-12-18-phase0-docs-foundation.md`, Task 10 Step 1, as repeated by phase 2 Task 15.
- Produces: two verbatim reports, and a disposition for each finding.

**Steps:**
- [ ] **Step 1: Dispatch two fresh reviewer subagents in parallel**, with phase 0's brief.
  - Reading list: `docs/concepts/README.md`, `docs/tutorial/model/README.md`, the glossary, then chapters `03` to `06`.
  - Personas (spec 7.7):
    - a Smalltalker from the FAST audience who knows GemStone or Soil;
    - a programmer who knows some Python.
  - Question 4 asks each to say what "the model" answers for an entity, and how they would ask it. A vague or wrong answer is a finding against M3 or M5.
- [ ] **Step 2: Record** both reports verbatim.
- [ ] **Step 3: Fix or answer every finding.** For each finding, record the file and line changed, or the sentence that answers it.
- [ ] **Step 4: Run** the four doc guards and `tests/run_tests.sh examples/model`. Expected: PASS.
- [ ] **Step 5: Commit** `docs: learner review of chapters M3-M6, findings fixed`.

### Task 22: Phase 3 verification

**Files:**
- Create: `bench/semantic_read.st`, `bench/run_semantic_read.sh`.
- Modify: `CHANGELOG.md`, `docs/not-done.md` and `docs/deviations.md` (speed and performance), `.superpowers/sdd/2026-12-18-rc6-parity/progress.md`.

**Steps:**
- [ ] **Step 1: Run the strict checks.**
  - `STRICT=1 tests/conformance/rc6_sections.sh`.
  - `PHASE3_FINAL=1` for each of `tests/unit/semantic_checklist.sh`, `statements_checklist.sh`, `migrations_checklist.sh`, `agent_checklist.sh` and `declarations_checklist.sh`.
  - Expected: PASS, with no row deferred to a task of this plan.
  - Rows deferred to `phase-5` or `phase-6` stay. Spec 8's "0 deferred" is read as "0 deferred to this phase", as `PHASE2_FINAL` set the precedent (F26), and the commit body says so.
- [ ] **Step 2: Run the full default suite** with both venvs: `tests/run_tests.sh`. Expected: 0 failed. Record the totals and skips; no model program may be among the skips. No `--audit` is needed unless a file under `src/protobase/cluster/` changed; if one did, run `tests/run_tests.sh --audit` serially.
- [ ] **Step 3: Run** `tests/run_tests.sh tests/docs`. Expected: PASS.
- [ ] **Step 4: Measure the new hot paths.**
  - `bench/semantic_read.st` self-reports the work it does: entities read, an exact Decimal total and the count of query rows. `run_semantic_read.sh` verifies that work against Python's answer on the same generated database.
  - Run `perf stat -r 3` serially, on an idle machine, over:
    - (a) 10 000 `entityAt:` calls plus three attribute reads;
    - (b) 1 000 runs of `QUESTIONS`' grouped query;
    - (c) 1 000 `describe:` calls.
  - Record cycles and instructions in `docs/not-done.md` ("Speed"). Make no comparison claim against Python.
  - A rebuilt model that dominates (a) or (c) is a finding for a follow-up task under the cache rule, not something to fix here.
- [ ] **Step 5: Commit** `Phase 3 of the rc6 parity programme verified`. The body records the F26 reading.

---

## Out of scope (and where it goes)

- **Phase 5 (writes):** every write of the semantic layer (`create`, updates, `install_module`, promotions, backfills, audits as writes, `declare_type` as a write, `supersede`). Also the recorded queries over pending writes (gate Q5), and the checks a catalog record makes when it is built (`semantic_checklist.tsv`, `test_catalog_atoms.py::test_intent_records_are_checked_when_built`: an `IntentRecord`, an `Intent` item and a `SemanticCatalog` built with a malformed or missing field; only a write builds them; routed by Task 8's fix round 1, rc6's eight texts recorded in the compose vectors' `raises`). Also the refusal of `create(ORDER, number=9, big=True)` that `statements_checklist.tsv`'s row `test_a_defined_concept_is_read_on_a_version` asserts (a write naming a defined concept).
- **Phase 6 (agent and reports):** the rest of the agent (writes, `history`, experiment, MCP, `coverage`, `commit_report`, `check_answerable`, `evaluate`).
- **Not planned:**
  - a model cache beyond what Task 22's figures justify;
  - classes generated per type (S3-A);
  - evaluating Python-defined computed values (S3-P).

## Self-review (re-run after the pre-flight amendments, 2026-12-20)

- **Spec phase 3, item by item:**
  - catalog types read and composed: Task 8.
  - The canonical form, byte for byte: Tasks 8 (`rc6_canonical.st`), 9 and 10.
  - Entity data: Tasks 12a and 12b.
  - Expressions, exact decimals and kinds: Tasks 6 and 7, with the property batch.
  - `describe`: Tasks 8, 11 and 18.
  - Semantic queries: Tasks 14a and 14b. `extent`: Task 14a. History: Task 15 and M6.
  - Statements and definitions as of a version: Task 9 and `semantic_as_of.st`.
  - Migrations, read-time conversion (D78): Task 10.
  - Notes, unknown and no value: Task 12a.
  - Identity, `valid_at` and lineage: Task 13.
  - D105: Task 15.
  - Python computed values: Tasks 7, 14a and 14b, and Q6.
  - D110 through one generic class, decoded without a catalog: Task 12a.
  - The front end: S3-A, S3-Q, Q1, Q2 and Task 19.
- **Acceptance:**
  - Opening the databases: Task 11, including the F27 laziness.
  - The same JSON as `describe`: Tasks 11, 16 and 18.
  - `queries.py`: Tasks 14a, 14b, 16 and 18.
  - The tutorial's queries: Tasks 2, 16 and 17 Step 5, and Q4/Q5.
  - Expression vectors: Task 7.
  - M0-M6 run: Task 20.
- **Spec 8 and spec 10:**
  - Vendored vectors: Tasks 6-8.
  - Recorded answers compared as decoded data: Tasks 2 and 2b, in one run (F2).
  - Checklists per area: Task 1, strict in Task 22 (F26 recorded).
  - Seeded Decimal property tests: Task 6 (F25).
  - The bench: Task 22.
- **Spec 7 and spec 11:** chapters drafted in Tasks 4 and 5, run in Task 20 and reviewed in Task 21. The spelling is gated before Task 19.
- **Pre-flight findings:** F1-F27 are applied as listed in `preflight.md`, "Rulings".
- **Carries:**
  - `_isReadableCatalog:`, the `check_model` deviation and `_super`: Task 8.
  - `erp_crm`: Task 7.
  - Typed-record intent: Task 12a.
  - The description object (22 sites verified): Task 3.
  - P3-2: Task 3.
  - The M2 edge: Task 20.
  - Guard gaps: Task 3.
  - `glossary-ok`: Tasks 4, 5 and 20.
  - Implicit parents: Task 12a.
  - The COMPUTED comparison and the end of P2-15: Task 12b.
  - M8 Decimal: Task 20.
- **Step scan:**
  - Every task writes a failing test first, runs it, implements, runs again and commits.
  - Task 17 is the gate, and its Step 5 is code with a re-run.
  - Task 21 is a review.
  - No step compares outside `compare_semantic.py`.
  - No step writes into the checkout.
- **Names across tasks:**
  - `PBSemanticJson` (2b, 8-19).
  - `PBDecimalMath` with `fixed:` (6, 7, 14b).
  - `PBExpressionEvaluator` (7; `toPlanner:schema:` 14a).
  - `PBKinds` (7; `checkKinds:schema:` 15).
  - `PBSchema` (12a → 14a, 15).
  - `PBCatalogModel` and `PBComposition` (8-11).
  - `PBStatement` and `PBStatements` (9 → 10, 11, 12a).
  - `PBMigrations storedIn:` (10).
  - `PBSemanticStore` and `PBSemanticSession` (11-19).
  - `PBEntityReader`, `PBEntityRecord` and `PBMembers` (12a, 12b, 14a).
  - `PBPeriods` (13, 14b).
  - `PBSemanticQueryEngine` (14a-15).
  - `PBAgentRead` (18).
  - The front-end classes (19, 20).
  - Decision numbers: P3-1 to P3-4 in Task 3. Every later row takes the next free number.
- **Review Focus:**
  - 1: Task 6.
  - 2: Task 8.
  - 3: Tasks 9, 10 and 12a, each with a listed case.
  - 4: Tasks 2b and 16.
  - 5: Task 18.
- **Proportion:** the code blocks are the samples the gate needs. The two largest areas (entities and queries) are each split in two along rc6's function boundaries.
