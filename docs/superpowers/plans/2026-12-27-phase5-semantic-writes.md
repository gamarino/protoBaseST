# Phase 5: The Registry and the Semantic Layer, Write Side (release 0.7.0), Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** protoBaseST writes everything rc6's registry and semantic layer write, so that a Smalltalk program installs modules, creates and relates entities, writes statements, rules, reports and migrations, and declares entity types as data (D110), and every database it writes opens in `proto_db` rc6 with identical answers and passes its verifier.

**Architecture:** the write side is built on the read side of phases 2 and 3 and the commit protocol of phase 4.
1. **Bytes first.** The writers of the records of formats 5 to 8 (aliases 22 to 39, the envelope `p`, `@unknown`/`@novalue`, `Attribution`) are compared with rc6's vectors byte for byte before anything writes them.
2. **A feature-scoped write gate** (P5-2, pre-flight F1/F2). Every semantic write stays refused (`PBNotSupportedError`) while its operation, the statement kind it writes, or any model feature the write reaches has a check not yet ported. Each task enables, in one constant table, only the keys whose checks it ports. The table is the anti-goal-3 ledger.
3. **Checks in the caller, merges under the root.** As phase 4 (P4-1): what reads the model, evaluates expressions or runs user code (an acceptance policy, an intent) runs in the caller's actor before `enqueue:`; under the root only engine code runs (add-if-absent merges of `__currentModules` and `__catalog`, statement stamping, the recomposition of `__semanticCatalog`).
4. **One record representation** for every catalog type, and types as values (`PBEntityType`), as the D110 design recommends (G1 accepted); tasks that depend on that answer start after Task 3 Step 2 has recorded it (F26).

**Tech Stack:**
- protoST 0.19.0 with protoIO 0.8.0 (floor of 0.6.0, P4-99; unchanged unless a task needs more).
- `proto_db` v2.0.0rc6 as the reference, read only: `/home/gamarino/Documentos/proyectos/ProtoBase`, tag `v2.0.0rc6`, commit `3b81342`. Read the tag, never the working tree, never run anything inside it.
- The rc6 venv (`tests/interop/env.sh`, which exports rc6 since P4-20; `env_rc6.sh`) for recorders, verifiers and harnesses.
- bash test scripts under `tests/run_tests.sh`.

**Spec:** `docs/superpowers/specs/2026-12-18-rc6-parity-design.md`.
- Section 6 "Phase 5" (lines 372-399) is binding. Sections 3 (anti-goal 3 above all), 4, 7, 8, 9 (0.7.0), 10 and 11 also apply.
- The D110 design: `docs/superpowers/specs/2026-12-27-phase5-d110-entity-types-as-data-design.md` (reviewed at Task 3; every recommendation accepted 2026-12-26).
- Decisions: `docs/decisions.md`, section 6. The phase-5 rows take the prefix P5-. Task 1 writes P5-1 to P5-12 (below); every later task takes the next free P5 number when it writes.
- Pre-flight scan: `.superpowers/sdd/2026-12-27-phase5-semantic-writes/preflight.md` (findings F1-F27; every ruling adopted as written).

---

## Pre-flight rulings (2026-12-26)

Every ruling of the pre-flight scan is adopted as written there. Each is carried in the text of the tasks it affects (a "Pre-flight rulings applied" note in each); this list is the index.

| F | Ruling, in one line | Applied in |
|---|---|---|
| F1 | The gate is feature-scoped: `check: anOperation in: aModel for: aTypeName` refuses while the operation or any model feature the write reaches has an unported check; each task enables only what it ports; `check_installed` goes to Task 8; the D84 checks leave Task 9 for Task 16, which enables D84 features | Architecture 2, P5-2, Tasks 6-16, 19 |
| F2 | Statement operations are gated by (operation, kind): Task 13 its own kinds, `data_type` Task 14, `migration` and `tighten` Task 15, `rule_level`, `rule_exception`, `verified_query` Task 12 | Tasks 6, 12, 13, 14, 15 |
| F3 | Task 13 runs before Task 12 (numbers kept); Task 12 enables the rule kinds | Execution notes (Order), Tasks 12, 13 |
| F4 | Task 1 routes each row to the latest task, in execution order, among the operations its rc6 body exercises, and prints the per-task counts; task steps say "the rows routed here" | Task 1; steps of Tasks 5-16 |
| F5 | Per-file counts that included phase-6 rows corrected (top table) or removed (task steps); tasks port phase-5 rows only | "What protoBaseST is today"; Tasks 9, 10, 12, 13, 16 |
| F6 | Task 5 rewrites `semantic_write_gate.st`'s parents and UNKNOWN/NO_VALUE cases in place to rc6's behaviour, crossed; Task 6 rewrites its session and invoke halves | Tasks 5, 6 |
| F7 | The format features are already ported in `format.st`; Task 5 reuses them and verifies them against `format.py` | Not-confirmed item 3, Task 5 |
| F8 | `PBAttribution` exists (`catalog.st:400`): `attribution.st` adds class-side construction only; `registry.st` in Task 5's Files, `roots.st` in Task 6's | File Structure, Tasks 5, 6 |
| F9 | `prepareInstall:` runs inside `installModule:` (at the call, outside every lock); the commit runs only the root-side merge | Task 8 |
| F10 | Task 8 ports everything `merged_model`, `audit_install` and `check_installed` call; Tasks 15 and 16 reuse them; Task 16's `install.st` item removed | Tasks 8, 15, 16 |
| F11 | Task 7 enables `#installModule` exactly when rc6's `merged_model` would answer `None`, else refuses naming Task 8 | Task 7 |
| F12 | `committed:` and `rebind:` follow rc6's parameters (`recorded`, `published`; `origin`) | Task 7, Self-review names |
| F13 | One under-root composition entry point, created by Task 8 and extended by Task 13 (no `recomposeUnderRoot:`) | Tasks 8, 13, Self-review names |
| F14 | Not-confirmed item 2 is settled by the reference; Tasks 11 and 15 Step 1 confirm it and record a P5 row | Not-confirmed item 2, Tasks 11, 15 |
| F15 | `st_semantic_to_py.sh` calls `_rc6_verify_dumps.sh` (verifier, dump, `compare_dumps.py --exact`), not `_verify_space.sh` | P5-3, Testing rules, Task 2 |
| F16 | Task 1 routes `R22.semantic` to Task 6 and `R37` to Task 7; Task 23 Step 1 runs `precondition_rules.sh` with 0 phase-5 rows | Tasks 1, 6, 7, 23 |
| F17 | `checklist_run_phase5` exempts phase-6 and phase-7, accepts the older n/a vocabularies plus `deviation: P5-n`; no row stays deferred to an older plan's task; the controller fixes `context-common.md` | Task 1, Durability |
| F18 | `aVersion type` becomes `aSession typeOf: aVersion` (beside `typeNamed:`), recorded as a P5 row | S5-W, Tasks 3, 4, 14; D110 design section 5.B and 7 |
| F19 | The D110 design follows S5-W (attribution and `propose:about:value:` spellings, Task 20, 10 rows); its Status is set by Task 3 Step 2 | D110 design (text fixed in this commit), Task 3 |
| F20 | Missing files added: Task 11 `model.st`; Task 13 `purity_under_root.st`; Task 17 `fetch_semantic_counts.sh`, the `notes` wrapper, P5-10 aligned; Task 7 a gate row for `setCatalogObject:to:`; Task 23 `bench/semantic_write.st` in the File Structure; Tasks 4 and 21 `docs/concepts/README.md` | P5-10, File Structure, Tasks 4, 7, 11, 13, 17, 21, 23 |
| F21 | Task 6 adds the task (or a reason) to the gate text; Task 19 gives any key left refused at release a text pointing to `deviations.md` | Tasks 6, 19 |
| F22 | The gate table is pinned against an independent list (S5-W in `reference.md` and this plan), and each refused operation is refused through its public selector with the table's text | Review Focus 1, Task 6 |
| F23 | The `test_semantic_agent_writes.py` row belongs to Task 13; its verified-query parameter row (`test_a_parameter_declaration_is_checked_when_proposed`) goes to Task 12, since it proposes a kind Task 12 enables (controller ruling, Task 1 review) | Tasks 12, 13 |
| F24 | Review Focus 4 owners gain Task 9 (value types, extent concurrency), Task 11 (intents concurrency), Task 15 (promotion concurrency) | Review Focus 4, Tasks 9, 11, 15, Self-review |
| F25 | P5 numbering is serial: Task 1, then Task 3 Step 2, then Task 2 | Execution notes (Order), Tasks 2, 3 |
| F26 | The gate markers are stale; the only prerequisite left is Task 3 Step 2 recorded before Tasks 4, 9-11, 13, 14 and 20 start | P5-1, headings of those tasks, Execution notes |
| F27 | `test_catalog_atoms.py`'s 5 rows: segment-version rows and the record check to Task 5; "a catalog record lands in a v6 segment" to Task 8; `test_applications_cannot_write_semantic_roots` to Task 6 against `_checkNotReserved:` | Tasks 1, 5, 6, 8 |

The scan's pair and task rows also carry rulings, adopted and applied: `st_install_to_py.sh` (Task 7) and `st_data_type_to_py.sh` (Task 14) are built over Task 2's harness; Task 7's merges go where protoBaseST builds the root (`transactions.st:1175`) and the cluster path calls the same code; Task 5's attribution citation is `transactions.py:598` `_checked_attribution`; Task 12 extends Task 11's `checkCommit:` rather than adding a second pass; G4 makes `space.st` mandatory in Task 14; G7 accepted makes Task 21 Step 1 a no-op.

**Readings of ambiguous rulings (narrowest consistent with the spec):**
- F4 "the latest task": latest in execution order (F3), so a row that needs a statement write and a rule level goes to Task 12, which runs after Task 13.
- F1 "Task 9 keeps only the checks of the ERP types it needs": Task 9 ports the structural checks of create, update, link and unlink (value types, required fields, cardinality, `unknown_allowed`); every other feature a write reaches stays refused under its own key until its owner enables it.
- F2 leaves the data-extension kind unassigned: Task 13 enables `(#accept, extension)` only if it ports `mark_data_extension` together with the part of `audit_transaction` that audits it; otherwise that key stays refused and Task 15 (which ports `audit_transaction`) enables it.
- F10 offers an alternative (keep installs over a stored catalog refused until Tasks 15 and 16): the primary ruling is applied; the alternative is used, through a feature key, only for a check Task 8 finds it cannot port without Task 15's or 16's code, and the report says which.
- F10/F1 relationship keys: Task 10 ports `check_relationship_keys`; Task 16 reuses it for the D84 "keys enforced" feature rather than porting it again.
- F18 is a spelling ruling of the controller, not a maintainer answer; its P5 row is written by Task 3 Step 2 so that Task 4's drafts already use it.

## What the reference says (read while planning; cite these, do not paraphrase from memory)

Read with `git -C ../ProtoBase show v2.0.0rc6:<path>`. Lines were checked while planning unless marked *(not read)*; each task's Step 1 re-reads what it ports.

- **Session writes** (`proto_db/semantic/session.py`, 1262 LOC): `_new_cell` :171, `_writing` :175, `declare_migration` :324, `extend` :340, `declare_type` :357, `note` :399, `create` :666, `update` :681, `reclassify` :690, `link` :700, `unlink` :706, `relate` :711, `unrelate` :720, `supersede` :732, `invoke` :745, `_write_statement` :1034, `propose` :1058 (kind `data_type` through `data_type_value`, :1071), `accept` :1087, `promote` :1106, `replace` :1121, `retract` :1145.
- **Entity operations** (`proto_db/semantic/entities.py`, 3080 LOC): `Operations._write` :1254, `create` :1578, `update` :1606, `link` :1717, `relate` :1731, `supersede` :1775, `link_lineage` :1835, `unrelate` :1877, `reclassify` :2017, `invoke` :2113.
- **Commit-time checks** (`proto_db/semantic/constraints.py`, 948 LOC): `check_constraints` :113, `check_period` :149, `check_invariant` :203, `check_commit` :211, `_check_cardinality` :256, `check_relationship_keys` :409, `_check_bound` :519, `check_relationship_invariants` :610, `requires_error` :621; `check_enforceable` :762.
- **Rules and reports** (`proto_db/semantic/rules.py`, 968 LOC): `effective_level` :99, `rule_name` :112, `commit_reports` :162, `audit` :459, `audit_at` :481, `verify_model` :504.
- **Statements** (`proto_db/semantic/statements.py`, 1947 LOC): module docstring (lifecycle, commit order, kinds, composition, P-C) :1-72; `STATEMENT_KINDS`, `COMPOSED_KINDS`, `DATA_KINDS`, `MULTI_VALUED_KINDS` :106-137; `_check_new_type_name` :334; `_check_data_type` :609; `mark_data_extension` :626; `extension_item` :651; `data_type_item` :687; `_check_new_type` :774; `check_statement` :1086.
- **Migrations** (`proto_db/semantic/migrations.py`, 2498 LOC): `reused_names` :630, `stricter_on_stored` :708, `check_installed` :829, `audit_install` :1121 (called at `install_module` call time, :1121-1122), `declared` :1337, `check_declarable` :1389, `backfill_batch` :1812, `backfill` :1848, `promote` :2072, `check_tightened` :2128, `audit_transaction` :2263, `check_reaudited` :2472.
- **Notes** (`proto_db/semantic/notes.py`, 110 LOC): `check_name` :53, `checked_value` :70.
- **Record classes of data types** (`proto_db/semantic/classes.py`): docstring :36-49, `data_class` :508, `catalog_data_classes` :563; intents `_invoke` and `intent_context` *(not read in detail)*.
- **Transactions** (`proto_db/transactions.py`, 5097 LOC): `committing` :1405, `rebind` :1431 (`_SpaceRegistries`); `new_transaction(attribution=)` :2816; `_check_semantic_commit` :3580; `install_module` :3694-3790; `set_catalog_object` :3922; `_add_statement` :3969-3986; `_add_audit_report` :3988; `_notes_unit` :4008; the statement stamping (`transaction`, `sequence`, `attribution`) :4167; the commit's `committing` call and the `Attribution` in the new `DatabaseRoot` :4675-4690; `_commit_report` :4759. `_check_semantic_commit` runs in `commit()` under the transaction's own lock, before `_end` and `_commit`, outside the root (`:4303-4304`; pre-flight F14; Tasks 11 and 15 Step 1 confirm it); `_checked_attribution` :598.
- **Registry** (`proto_db/registry.py`, 1252 LOC): the install docstring (add-if-absent at commit against the current root) :84, :140; `listed_modules` :1132, `merged_module_list` :1141, `merged_catalog` :1154; `install_plan` *(not read)*.
- **Reserved roots** (`proto_db/catalog/atoms.py` :84-107; `registry.py` :211-213): `__semanticCatalog`, `__intentLog`, `__semanticStatements`, `__commitReport`, `__semanticReports`, `__semanticWriteReports`, `__semanticNotes`, `__currentModules`, `__catalog`.
- **Record types** (`proto_db/catalog/atoms.py`): `SemanticCatalog` :311, `Module` :330, `Extension` :350, `Entity` :365, `Relationship` :379, `Attribute` :395, `Role` :420, `Intent` :434, `Constraint` :445, `Expression` :463, `IntentRecord` :471, `Attribution` :494, `Statement` :541, `ValidationReport` :618, `Migration` :670, `Enumeration` :709. Format features per record (`_Migrated` :301, `_evolved`) and `storage/format.py` `payload_features` (format.py:171-205): already ported in `src/protobase/format.st` (pre-flight F7; Task 5 Step 1 verifies them).
- **D110:** rc6 `docs/decisions.md` :1605-1612; `docs/superpowers/specs/2026-12-13-entity-types-as-data-design.md`; `docs/kit/semantic/protoBaseST-handoff.md` :95-105; `docs/source/format-spec.rst` "Data types" :2444.
- **Tutorial and kit writes:** `examples/tutorial/semantic/09_statements_and_attribution.py` to `13a_identity_and_valid_time.py`; `docs/kit/semantic/semantic_demo.py`. Their contents *(not read while planning)*: Task 2 reads them for the scenario set.

**The rc6 test-extraction recipe** is phase 4's, unchanged (no `trap rm`; the tree is kept under `$WORK/scratch/` and listed for the end-of-phase cleanup).

## What protoBaseST is today (read while planning, `main` at `b371053`, v0.6.0)

- **Checklists.** 603 rc6 test functions are `deferred phase-5` (measured with `awk` over the TSVs):

  | Checklist | phase-5 rows | Largest files |
  |---|---|---|
  | `semantic_checklist.tsv` | 337 | `test_semantic_uml.py` 89, `test_semantic_relations.py` 31, `test_semantic_catalog_store.py` 26, `test_semantic_relationship_rules.py` 22, `test_semantic_value_types.py` 22, `test_semantic_history_verifier.py` 22, `test_semantic_audits.py` 15, `test_semantic_intents.py` 15, `test_semantic_rules.py` 14 |
  | `statements_checklist.tsv` | 114 | `test_semantic_notes.py` 23, `test_semantic_data_modules.py` 17, `test_semantic_concept_audit.py` 17, `test_semantic_statements.py` 11, `test_semantic_statement_kinds.py` 10, `test_semantic_data_types.py` 10 |
  | `migrations_checklist.tsv` | 82 | `test_semantic_backfill.py` 32, `test_semantic_promotion.py` 25, `test_semantic_migrations.py` 18 |
  | `registry_checklist.tsv` | 56 | `test_registry_roots.py` 27, `test_registry_database.py` 10, `test_dbobject_parents.py` 7, `test_base_module.py` 6 |
  | `preconditions_checklist.tsv` | 9 | `test_read_paths.py` 5, `test_no_user_code_under_lock.py` 2 |
  | `tests/conformance/precondition_rules.tsv` | 2 rules | `R22.semantic`, `R37` (F16) |
  | `declarations_checklist.tsv` | 4 | `test_semantic_classes.py` 4 (a semantic record saved; intents run) |
  | `agent_checklist.tsv` | 1 | `test_semantic_agent_writes.py` 1 (a verified query's parameter checked when proposed) |

  The per-file figures count phase-5 rows only (pre-flight F5 corrected figures that included phase-6 rows; measured 2026-12-26). Every rc6 test file whose path names a semantic, registry, catalog, module, statement, migration or agent subject is listed by some checklist (`comm` of the rc6 tree against the checklist sources: nothing missing).
- **The gate.** `PBNotSupportedError semanticGateText:` (`src/protobase/errors.st:196`) refuses a semantic session over a transaction (`PBSemanticSession class >> gatedSessionCheck`) and `PBBoundIntent >> invoke:` (P4-92 (3)). `Transaction.install_module`, `set_catalog_object`, the statements and `commit_reports` are unreachable: no API writes them.
- **Read-only record classes.** Aliases 22 to 39 are registered by `PBTypeRegistry _registerReadOnlyBuiltin:` (`src/protobase/registry.st`) and never written; `PBAtom >> _refuseParentsOnSave` refuses a record with parents (P2-6); `PBEntityRecord >> _saveInto:` refuses (`src/protobase/entities.st`); `UNKNOWN` and `NO_VALUE` are read, never written.
- **Bindings.** `src/protobase/binding.st` has the read side (P2-10); "installs' adoption (committing, committed, rebind) is phase 5" (its header).
- **Attribution** is read (`_PBVersionView >> attribution`, `src/protobase/space.st:872-876`), never written.
- **P3-31.** `docs/not-done.md` "Deferred to phase 5: calls over uncommitted writes" lists 0 calls: the rc6 corpus makes none, so the acceptance item is vacuous unless this phase adds such calls (P5-10).
- **Chapters.** `docs/tutorial/model/` has M0 to M6 and M8 (M8's programs run partly: installing is phase 5). M7, M9, M10 and M12 do not exist. M11 is phase 6 (spec 7.4).
- **A module's intent block** (`add_line`, S1-D sample) uses a placeholder effect (`this relate:order:product:keywords:`); "Phase 5 decides the effect API, on the view or on an intent context, and rewrites the block" (`docs/not-done.md`, registry paragraph).

## Not confirmed while planning (each is settled by the task named, before its code)

1. **Whether rc6's random ids can be seeded** (statement ids `stmt#` + 32 hex, cell names `<type>#<hex>`), so that a scenario run by Python and by Smalltalk writes identical dumps. Task 2, Step 1. If not, the comparison maps ids by first appearance (P5-3), and the verifier-both-ways check (each side's dump of one space) is unaffected.
2. **Where rc6 runs `_check_semantic_commit` and `audit_transaction`** relative to the root lock, and in cluster mode relative to the permit. Settled by the reference (F14): `_check_semantic_commit` runs in `commit()` under the transaction's own lock, before preparation, the pre-pass and the build, outside the root (tx.py:4303-4304; `semsession.st:113` cites it); `audit_transaction` is `check_commit`'s first step (constraints.py:211-224). Task 11 Step 1 and Task 15 Step 1 confirm it and record a P5 row.
3. **Which format features each catalog record needs** (`payload_features`, `_evolved`), so segment headers carry the lowest version their records need. Already ported (F7): `format.st` `featuresOfTag:state:hasParents:`, `versionOfFeatures:`, `featureOfTypeAlias:`, `versionOfTypeAlias:`, `EvolvedFields`; `codec.st:701-702` encodes `@unknown`/`@novalue`. Task 5 Step 1 verifies them against `format.py` instead of porting them.
4. **What the tutorial scripts 09 to 13a and `semantic_demo.py` write.** Task 2, Step 1 lists each write per script; the list is the scenario set.
5. **Whether protoST class creation from two actors at once is safe** (D110 design, probe 8). Not needed: G1 chose approach B.

## Rulings (P5-1 to P5-12, written to `docs/decisions.md` by Task 1)

| Row | Ruling |
|---|---|
| P5-1 | The D110 design is `2026-12-27-phase5-d110-entity-types-as-data-design.md`. Its questions and this plan's S5-W spelling are asked once, at Task 3. Every G1-G11 recommendation was accepted (2026-12-26). Tasks marked **[after Task 3 Step 2]** (4, 9-11, 13, 14, 20) do not start their code before Task 3 Step 2 has recorded the answers (F26). |
| P5-2 | **The feature-scoped write gate** (F1, F2). `PBSemanticWriteGate` holds one constant table whose keys are operations, statement (operation, kind) pairs and model features (enforced invariants, warned and audited rules, D84 features, periods and identity), each `#refused` or `#enabled`. A write is allowed only when its operation, its statement kind if any, and every feature of the model the write reaches are enabled. A key is enabled only by the task that ports every check rc6 runs behind it, in the same commit as those checks' tests. A refusal answers `PBNotSupportedError` with a text naming the rc6 check and the task (or, for a key left refused at release, the reason and `deviations.md`, F21). `tests/unit/semantic_write_gate.st` pins the table against an independent list (F22); Task 19 audits it against rc6 (anti-goal 3). |
| P5-3 | **Expected values come only from rc6.** A write scenario exists twice: a Python script (recorded under `$PY_RC6`) and a Smalltalk program. Answers are compared with `compare_semantic.py --strict`, with statement ids, cell names and commit times mapped by first appearance when Not-confirmed item 1 finds they cannot be seeded. A space protoBaseST writes is checked by rc6's verifier and dump (`tests/interop/_rc6_verify_dumps.sh`: the verifier, protoBaseST's dump, `compare_dumps.py --exact`; F15), never by protoBaseST's own reading alone. |
| P5-4 | **Records of every catalog type are `PBEntityRecord`s** written under their type name (D110 design, approach B). Stored records keep decoding as `PBOpaqueAtom` (P3-19). Subject to G1. |
| P5-5 | **Byte parity of the new writers** is checked against rc6's vendored vectors and against rc6-written records by bytes, never by decoding (as phase 3's Review Focus 2). |
| P5-6 | **User code never runs under the root** (P-C): an acceptance policy runs at the status-changing call, outside every lock (rc6 `statements.py:70-72`); an intent runs in the caller; expression evaluation for constraints, invariants and rules runs in the preparation, in the caller's actor (P4-1). Under the root: the add-if-absent merges, statement stamping and the recomposition, engine code only. |
| P5-7 | **Cluster mode:** installs, statement stamping and the semantic commit checks follow P4-21: validation and reapplication on the building node under its write permission, the pre-pass outside it. |
| P5-8 | **Phase-5 checklist rows** are routed by Task 1 to this plan's tasks. Under `PHASE5_FINAL=1` a row deferred to a task of this plan, or to `phase-5`, is an error; `phase-6` and `phase-7` rows stay. Spec 8's "0 deferred" is read as "0 deferred phase-5 rows" (phase 3 F26 and phase 4 F30 precedent), stated in Task 23's commit body. |
| P5-9 | **The write spelling S5-W** (below) is applied as drafted by the tasks before the gate answers. If G7 changes it, Task 21 Step 1 renames mechanically; no task waits for G7 except Task 4 (the drafts). |
| P5-10 | **The calls over uncommitted writes (P3-31) are made non-vacuous.** Task 17 adds a recorded scenario set whose sessions over transactions ask `describe`, `query`, `list_entities`, `notes` and `catalog` before commit (aligned with Task 17, F20), pins their count (greater than 0) in `counts.json`, and answers every one with rc6's result. |
| P5-11 | **The spec's "Chapters M7 to M12 run" is read as M7 to M10 and M12;** M11 runs in phase 6 (spec 7.4 table, phase 6 acceptance). A dated note is added to spec line 399. Pending G9. |
| P5-12 | **No deletion commands** (P4-17 carried). A test whose subject changes is rewritten in place; a file that should disappear is listed under "Deletions owed" in `RESUME.md`. |

## The write spelling S5-W (designed here; reviewed with the maintainer at Task 3, G7)

Clarity over familiar names: each selector says what it writes. All writes go through a semantic session over a transaction; the commit is the transaction's.

| rc6 | protoBaseST | Notes |
|---|---|---|
| `db.new_transaction(attribution={...})` | `aDatabase newTransactionAttributedTo: aPBAttribution`; `aDatabase run: aBlock attributedTo: aPBAttribution` | `PBAttribution agent: aString` and `PBAttribution fields: anArrayOfAssociations` (`agent`, `on_behalf_of`, `activity`, `source`; each a non-empty String, rc6's texts) |
| `tr.install_module(name)` | `aTransaction installModule: aName` | |
| `semantic(tr)` | `aTransaction semanticSession`; `aTransaction model` (the `PBModelView` over the transaction) | lifts `gatedSessionCheck`; writes stay per P5-2 |
| `create(type, **fields)` | `aSession create: aTypeNameOrType with: anArrayOfAssociations` | answers a `PBEntityVersion` |
| `update(h, **changes)` | `aSession update: aHandleOrVersion with: anArrayOfAssociations` | |
| `link` / `unlink` | `aSession link: aSource role: aName to: aTarget`, `aSession unlink: aSource role: aName from: aTarget` | |
| `relate(type, **...)` / `unrelate(atom, **...)` | `aSession relate: aRelationshipType with: ...`, `aSession unrelate: anAtom with: ...` | |
| `supersede(atom, at, **changes)` | `aSession supersede: anAtom at: aDateOrDateTime with: ...` | D111 |
| `reclassify(h, type)` | `aSession reclassify: aHandleOrVersion as: aTypeNameOrType` | |
| `note(h, name, value)` | `aSession note: aHandleOrVersion named: aName value: aValueOrNil` | nil removes |
| `invoke(target, intent, **args)` | `aBoundIntent invoke: aPBCall` (P3-37, unchanged) and `aSession invoke: anIntentName on: aVersion with: aPBCall` | the intent block's effects through `PBIntentContext` (G8) |
| `propose` / `accept` / `replace` / `retract` / withdraw | `aSession propose: aKind about: aSubject value: aValue [qualifiers: evidence: reason:]`, `accept: anId [reason:]`, `replace: anId with: aValue reason:`, `retract: anId reason:`, `withdraw: anId reason:` | each answers the new statement's id |
| `extend(type, elements=, entity=, module=)` | `aSession proposeExtensionOf: aTypeName elements: anArray entity: aMapOrNil [module:]` | proposes (D76) |
| `declare_type(...)` | `aSession proposeType: aTypeName supertypes: anArray elements: anArray entity: aMapOrNil [module:]` | D110 design section 7; G2 |
| `declare_migration(op, subject, to=, conversion=)` | `aSession proposeMigration: anOp about: aSubject to: aMapOrNil conversion: aTextOrNil reason: aStringOrNil` | |
| `promote(rule, reason=, to=)` | `aSession promote: aRule reason: aString [to: aMap]` | |
| `audit(rule)` | `aSession audit: aRule` | writes `__semanticReports` |
| `backfill(db, id, attribution=, batch=)` | `aDatabase backfill: aStatementId attributedTo: aPBAttribution batch: anInteger` | |
| (D110 design section 7) a version's type | `aSession typeNamed: aName`; `aSession typeOf: aVersion` | answers a `PBEntityType`; not a unary `type` on the version, which would shadow a catalog field named `type` (`entities.st:1094-1095`; F18, its own P5 row) |
| `space.accept_policy` | `aSpace acceptPolicy: aBlock` (a `writeOnce` variable, set before the first transaction) | user code, run outside every lock (P5-6); G11 |

Element items are built with the S1-D descriptor classes (`PBFieldDescriptor named:type:with:` ...), whose `element` is the neutral item, or given as item maps.

## Global Constraints (every task, every subagent)

- **protoCore:** never change protoCore without permission. Runtimes use protoCore's public API only.
- **Other projects:** do not touch `../protoST`, `../protoIO`, `../protoCore`. A protoST need is a request for the maintainer, with a reproduction (the D110 design's probes are the model).
- **The reference is read only:** `git show`, `git ls-tree`, `git archive` at `v2.0.0rc6`; rc6 test code runs only through the extraction recipe; Python tooling runs with `$PY_RC6`.
- **Language and naming:** professional English in code, comments, error texts, documents and commit messages; the product is `proto_db`, never ProtoDB; "in the tradition GemStone opened", never "successor".
- **Safety:**
  - Safety never depends on timing: ordering is by futures, compare-and-swaps and completed processes.
  - P-C and P5-6: nothing but engine code runs while the space root is held.
  - Anti-goal 3 and P5-2: a write path that enforces less than rc6 is refused, never shipped.
  - No remembered failures (P2-17). No mutable process-wide state (spec 4): no global per type, no class registered per data type.
  - No allowance: a difference from rc6's data or answers is fixed in the task that owns the code.
- **Commands:**
  - No deletion commands of any kind: no `rm` (any flag), `rmdir`, `git clean`, `find -delete`, `pkill`, `git worktree remove`, and no `trap ... rm` in new scripts.
  - New scripts create work directories with `mktemp -d` under `$WORK/scratch/` and never remove them.
  - Each foreground command finishes in under 10 minutes.
- **Commits:**
  - every commit message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`;
  - push every commit (`git push origin feat/phase5-semantic-writes`);
  - `CHANGELOG.md` `## Unreleased` gets the task's entry in the same commit.
- **Documentation moves with behaviour.** The task that changes behaviour updates, in the same commit: `docs/reference.md`, `docs/deviations.md`, `docs/not-done.md`, `docs/decisions.md` (the next free P5), `CHANGELOG.md`, `tests/unit/_ivar_allowlist.txt`, the chapter of the model track that teaches it (its *pending* marks lifted when its programs run), `docs/tutorial/model/glossary.md` for each new term, and the checklist rows it ports.

## Testing rules (carried from phases 3 and 4; binding)

- **Red first, with evidence.** Write the test before the implementation, run it, paste its failing output into the task report.
- **"Ported" means rc6's own assertions are checked here,** refusal texts included (through `tests/interop/rc6_refusal_texts.tsv` where a text names a Python spelling).
- **Expected values come only from rc6** (P5-3), pinned by count and SHA-256 in the fetch or record script.
- **Every write test has its crossed half:** the space a Smalltalk test writes is verified by rc6 (`_rc6_verify_dumps.sh`, identical dumps, F15) and read back by rc6 with the answers compared (`st_semantic_to_py.sh`, Task 2). A test that writes only through protoBaseST and reads only through protoBaseST does not count.
- **`RUN_TIMEOUT` stays 600 s;** suites run in slices.
- **Each task runs its own tests** plus the regressions it names; the full suite, doc guards over the tree and `--audit` run only in Task 23.
- **Conventions:** `.st` tests start with `"EXPECT: ..."`; interop tests source `env_rc6.sh` and exit 77 without the venv; checklist rows `ported`, `deferred <task>`, `deferred phase-6|phase-7`, or `n/a <reason of at least six words>`.

## Review Focus (the five failure modes this phase must not ship; each has a test in the owning task)

1. **A write rc6 refuses that protoBaseST accepts** (anti-goal 3): a check not ported, a refusal moved to another moment (proposal versus acceptance versus commit), or an operation enabled before its checks.
   - Owners: every write task (its refusal cases); Task 19 (the crossed refusal run over every rc6 refusal case of the phase's checklists).
   - Tests: `tests/interop/semantic_refusals_crossed.sh` (each rc6 refusal case run by protoBaseST: same class and text, and nothing written: the space's dump unchanged) and `tests/unit/semantic_write_gate.st` (the table pinned against an independent list, each refused key refused through its public selector with the table's text; F22).
2. **A Smalltalk-written space that rc6 reads differently or rejects:** a catalog record encoded with another field order or feature set, a segment marked below what its records need, a root lowered, a `Statement` missing `transaction`/`sequence`/`attribution`, a `__semanticCatalog` whose canonical form differs.
   - Owners: Tasks 5, 8, 13.
   - Tests: `tests/conformance/rc6_record_writers.st` (bytes against vectors), `tests/conformance/rc6_canonical_written.st` (the canonical form of a catalog protoBaseST composed and wrote, byte for byte against rc6's recomposition of the same space) and `tests/interop/st_semantic_to_py.sh` over every task's space.
3. **User code under the root:** an acceptance policy, an intent, a rule or invariant evaluation running on the round runner or in a cluster build, in a merge, a recomposition or a group commit.
   - Owners: Tasks 6, 8, 11, 13.
   - Test: `tests/unit/purity_under_root.st` (phase 4, the P4-14 hook) gains the semantic entry points of rc6's `test_user_code_entry_points_refuse_to_run_with_the_space_root_held` and `test_the_install_audit_of_an_invariant_refuses_to_run_with_the_space_root_held`, in the three modes.
4. **A lost semantic update:** two transactions write one statement's supersession, one note, one report, one module list, or one entity cell concurrently and both commit, or an install's merge drops the other's module.
   - Owners: Tasks 6, 7, 9 (value types, extent), 11 (intents), 12, 13, 15 (promotion) (F24); Task 18's history verifier over the whole write set.
   - Tests: the ported `*_concurrency.py` rows (registry install, semantic install, statements, data modules, concept audit, promotion, value types, extent, intents), each also in `group` mode; `tests/unit/semantic_history_verifier.st`.
5. **Composition in the wrong order:** statements composed by key order, or stamped with a wrong `(transaction, sequence)` in a group commit or a cluster round, so the catalog differs from rc6's for the same history.
   - Owners: Tasks 8, 13.
   - Test: `tests/unit/statement_stamping.st`: two statement-writing transactions in one group-commit round and in a 3-node cluster round; each stored statement's `(transaction, sequence)` and the resulting `__semanticCatalog` canonical bytes equal rc6's recomposition of the same space (`py_recompose_catalog.py`, Task 2).

## File Structure

| Path | Responsibility | Task |
|---|---|---|
| `tests/unit/{semantic,statements,migrations,registry,declarations,preconditions,agent}_checklist.{tsv,sh}` | phase-5 rows routed to this plan; `checklist_run_phase5` | 1; rows ported 5-20 |
| `tests/conformance/precondition_rules.tsv` | `R22.semantic` routed to 6, `R37` to 7 (F16) | 1; ported 6, 7 |
| `tests/lib/checklist_rows.sh` | `checklist_phase5_ids`, `checklist_run_phase5`, `PHASE5_FINAL` | 1 |
| `tests/interop/py_rc6_semantic_writes.py`, `tests/conformance/fetch_semantic_write_counts.sh`, `vectors-semantic-writes/counts.json` | the write scenario set recorded under rc6: answers, dumps, refusals | 2; extended 6-17 |
| `tests/interop/st_semantic_to_py.sh`, `_st_semantic_scenario.st`, `py_recompose_catalog.py` | a protoBaseST-written space: rc6 verifier and dumps (`_rc6_verify_dumps.sh`), rc6 answers compared, rc6 recomposition | 2; `st_install_to_py.sh` (7) and `st_data_type_to_py.sh` (14) call it |
| `src/protobase/semgate.st` | `PBSemanticWriteGate` (P5-2): operation, (operation, kind) and feature keys (F1, F2) | 6; edited by 7-16, 19 |
| `src/protobase/errors.st` | `semanticGateText:` names the task or a reason (F21) | 6 |
| `src/protobase/catalog.st`, `catalogitems.st`, `framing.st`, `registry.st`, `values.st`, `format.st` | writers of aliases 22-39, `p`, `@unknown`/`@novalue`, `Attribution`; `_refuseParentsOnSave` (`registry.st:874`) lifted; payload features reused (F7, F8) | 5 |
| `src/protobase/attribution.st` | class-side construction of the existing `PBAttribution` (`catalog.st:400`), one check shared with `asDictionary` (F8) | 5 |
| `src/protobase/roots.st` | a `PBDatabaseRoot` constructor carrying an attribution (F8) | 6 |
| `src/protobase/semsession.st`, `semstore.st` | the session over a transaction, its pending view, its writes | 6; 9-16 |
| `src/protobase/install.st` | `PBInstallPlan`, the add-if-absent merges, adoption | 7; 8 |
| `src/protobase/binding.st` | `committing:names:`, `committed:recorded:published:`, `rebind:names:registry:key:origin:` (F12) | 7 |
| `src/protobase/semcommit.st` | `PBSemanticCommit`: preparation-side checks, the one under-root composition entry point (F13), stamping | 8; extended 11-15 |
| `src/protobase/entitywrites.st` | `PBEntityWriter`: create, update, link, relate, supersede, reclassify, notes | 9, 10 |
| `src/protobase/constraints.st` | `PBConstraints`: `checkEnforceable:` (8), structural checks (9), keys and periods (10), `checkCommit:`, invariants, `requiresError` (11), reports (12), D84 (16) | 8; 9-12, 16 |
| `src/protobase/intents.st` | `PBIntentContext`, running intents | 11 |
| `src/protobase/rules.st` | `PBRules`: levels, commit reports, audits | 12 |
| `src/protobase/statements.st` | statement checks and lifecycle on the write side | 13, 14 |
| `src/protobase/entitytype.st` | `PBEntityType` (D110 approach B) | 14 |
| `src/protobase/migrations.st` | the install's checks (`reused_names`, `stricter_on_stored`, `check_installed`, `audit_install`; F10) (8); declared migrations, promotion, audits, backfill (15) | 8; 15, 16 |
| `src/protobase/entities.st` | `PBEntityRecord` savable | 9 |
| `src/protobase.st` | import order: `attribution` after `catalog`; `semgate` before `semsession`; `install` after `binding`; `semcommit`, `constraints`, `entitywrites`, `intents`, `rules`, `entitytype` after `semsession` | 5-14 |
| `docs/tutorial/model/07-*.md`, `09-*.md`, `10-*.md`, `12-*.md`, `08-*.md`; `examples/model/07_*` ... `12_*` | chapters M7, M9, M10, M12; M8 completed | 4, 21 |
| `examples/model/g6_demo.sh`, `g6_demo.st`, `g6_python_reads_back.py` | the FAST demonstration (G6) | 20 |
| `docs/tutorial/model/reviews/2026-12-phase5.md` | learner review | 22 |
| `docs/concepts/README.md` | the concepts map row "installing a module waits for writing" (F20) | 4, 21 |
| `bench/semantic_write.st` | self-reporting write benchmark (F20) | 23 |

---

## Durability (the executing controller)

As phase 4, with `$WORK` = `/home/gamarino/Documentos/proyectos/protoBaseST/.superpowers/sdd/2026-12-27-phase5-semantic-writes/` (git-ignored): `RESUME.md` (with "Deletions owed" and "Waiting for the maintainer": the gate questions not yet answered and the tasks they hold), `progress.md`, `context-common.md` (this plan's Global Constraints, Testing rules and Review Focus, written before Task 1 is dispatched), briefs, reports, reviews and `scratch/`. WIP commits as in phase 4; a WIP commit never breaks a test that passed before it. The controller corrects `context-common.md`'s checklist-row line to "`deferred phase-6|phase-7`" before Task 1 is dispatched (F17).

## Execution notes

- **Model split.** Opus implements and reviews Tasks 2, 5-20 and 23 (bytes, concurrency, enforcement). Sonnet implements Tasks 1, 21, 22 and 24 and drafts Task 4; Opus reviews the model semantics of 4 and 21.
- **Order** (pre-flight F3, F25, F26). Task numbers are stable; the execution order is not numeric:
  **1, 3 (Steps 2-3), 2, 4, 5, 6, 7, 8, 9, 10, 11, 13, 12, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24.**
  - Task 3 Step 1 is done (every G1-G11 recommendation accepted). Step 2 runs right after Task 1 commits P5-1 to P5-12 and before Task 2 writes its P5 row (F25).
  - Task 3 Step 2 must be recorded before Tasks 4, 9-11, 13, 14 and 20 start; that is the only prerequisite the gate leaves (F26).
  - **Task 13 runs before Task 12** (F3): Task 12's rows need Task 13's statement writes. A task-by-task executor following this order does 13, then 12, then 14.
  - Tasks 21-24 close the phase.
- **Review rule:** fix rounds for Critical and Important findings only; Minors to the ledger for the phase-final review.

---

## Before the writes (1-4)

### Task 1: The phase-5 rows routed, the rulings, `checklist_run_phase5` (Sonnet)

**Pre-flight rulings applied:** F4 (routing rule), F16 (precondition rules), F17 (runner vocabulary), F23, F27, F25 (Task 3 Step 2 follows this task, before Task 2).

**Files:**
- Modify: the seven checklists named in the File Structure (their `.sh` accept the task ids of this plan; their `.tsv` rows `deferred phase-5` become `deferred <task>`); `tests/conformance/precondition_rules.tsv` (`R22.semantic` -> `deferred 6`, `R37` -> `deferred 7`, F16) and `precondition_rules.sh` if it must accept this plan's task ids; `tests/lib/checklist_rows.sh`; `docs/decisions.md` (P5-1 to P5-12); `docs/superpowers/specs/2026-12-18-rc6-parity-design.md` (a dated note at line 399, P5-11; a dated note at line 388 naming the D110 design file).

**Interfaces:**
- Produces `checklist_run_phase5 <table> <check fn>`: as `checklist_run_phase4`, with the task range 2..24 of this plan and `PHASE5_FINAL` (P5-8). It differs from `checklist_run_phase4` in two ways (F17):
  - it exempts `deferred phase-6` and `deferred phase-7` (the tables hold 210 phase-6 rows: semantic 31, statements 9, agent 170; and 3 phase-7 rows), not "phase-5 phase-7";
  - it accepts the union of the older runners' n/a vocabularies (`deviation: P2-n`/`P3-n`/`P4-n`, `IQ3`, `DV1`, `never had the intents mode`) plus `deviation: P5-n`.
  Bare task numbers now name this plan's tasks, so no row may stay deferred to an older plan's task: such a row is an error.
- **Routing rule** (F4): each row goes to the **latest task, in this plan's execution order** (Execution notes; 13 before 12), among the operations its rc6 body exercises, read from the body at the tag, not from the file's subject. The table below maps each operation to its task; a row whose body promotes (15), accepts a data extension (13) or installs (8) goes to the latest of those, not to the file's subject task. The runner prints the per-task counts; every task step says "the rows routed here", never a file count. Phase-6 rows stay `deferred phase-6` (F5).

  | Operation or subject | Task |
  |---|---|
  | catalog record writing (bytes), envelope `p`, `@unknown`/`@novalue` bytes, verify; `test_catalog_atoms.py`'s segment-version rows (v6 segment of a catalog record, v4/v5 bytes kept without a catalog, a v5 reader refuses v6) and "intent records checked when built" (F27) | 5 |
  | session over a transaction, its reads and units (R22 semantic path, `R22.semantic`), `semantic_field_version` CAS, query keys' conflicts, `test_applications_cannot_write_semantic_roots` (F27) | 6 |
  | installs, `__currentModules`/`__catalog` merges, adoption, `base`, `DBObject` parents written, reserved-root merge (`R37`) | 7 |
  | `__semanticCatalog` on install ("a catalog record lands in a v6 segment" through an install, F27), static kind check at install, install audits (D84 requirement on a stored type), `check_installed`, install concurrency | 8 |
  | create, update, link, unlink, value types, unknown and no value written in a session, extent writes, a semantic record saved | 9 |
  | relate, unrelate, relationship identity and keys, valid time, supersede, lineage | 10 |
  | `check_commit` constraints and invariants, `requires`, intents run | 11 |
  | statements, attribution, notes, data extensions, concept audits, statement kinds and names, acceptance policy, the agent proposal check (`test_semantic_agent_writes.py`, F23; its verified-query parameter row goes to Task 12, controller ruling, Task 1 review) | 13 (runs before 12) |
  | rule levels, audits, commit and write reports, diagnostics written as verified queries; statement kinds `rule_level`, `rule_exception`, `verified_query` (F2, F3) | 12 (runs after 13) |
  | `data_type` statements, reclassification (data and code types) | 14 |
  | migrations, promotion, backfill, perennial names; statement kinds `migration` and `tighten` (F2) | 15 |
  | ER/UML additions enforced (D84): enumerations, abstract, complete, disjoint, bounds, transitions, keys enforced | 16 |
  | the semantic concurrency experiment (history verifier) | 18 |

**Steps:**
- [ ] **Step 1: Write `checklist_run_phase5`** and switch the seven `.sh` files to it. Run each. Expected: FAIL, listing the 603 `phase-5` rows as "deferred to a phase this plan owns" under `PHASE5_FINAL=1`, PASS without it; the phase-6/phase-7 rows and every older n/a reason accepted (F17).
- [ ] **Step 2: Route** every row by the routing rule (F4), and `R22.semantic` and `R37` in `precondition_rules.tsv` (F16). Run each checklist and `precondition_rules.sh`. Expected: PASS, counts per task printed; the sum of routed checklist rows is 603.
- [ ] **Step 3: Write P5-1 to P5-12** (P5-2 in its feature-scoped form, P5-3 naming `_rc6_verify_dumps.sh`, P5-10 with Task 17's five calls) and the spec notes. Commit `Phase 5: checklists routed; rulings P5-1..P5-12` with the counts per task in the body. The controller then runs Task 3 Step 2 before Task 2 (F25).

### Task 2: The write scenarios recorded under rc6, and the both-ways harness (Opus)

**Pre-flight rulings applied:** F15 (the dump check), F25 (runs after Task 3 Step 2). This task starts only after Task 3 Step 2 has taken its P5 numbers, so its own P5 row (the seeding finding) takes the next free number after those.

**Files:**
- Create: `tests/interop/py_rc6_semantic_writes.py`, `tests/conformance/fetch_semantic_write_counts.sh`, `tests/conformance/vectors-semantic-writes/counts.json`, `tests/interop/st_semantic_to_py.sh`, `tests/interop/_st_semantic_scenario.st`, `tests/interop/py_recompose_catalog.py`, `tests/interop/st_semantic_to_py_selftest.sh`.
- Modify: `tests/interop/compare_semantic.py` (the id mapping of P5-3, behind a flag), `tests/run_tests.sh` (`TOOLING`).

**Interfaces:**
- `py_rc6_semantic_writes.py <scenario> <dir>`: runs one named write scenario under rc6, writes the space, and records `{answers, dump, refusals}` as JSON (answers in the recorder format of phase 3).
- `st_semantic_to_py.sh <program.st> <scenario>`: runs a protoBaseST program that writes a space, then (1) `_rc6_verify_dumps.sh` (rc6 verifier, then protoBaseST's dump, then `compare_dumps.py --exact`; F15: `_verify_space.sh` runs only the verifier and would not compare dumps), (2) rc6 answers recorded over that space compared with protoBaseST's own answers, `compare_semantic.py --strict`, (3) `py_recompose_catalog.py`: rc6 recomposes the catalog from the space's statements and modules and its canonical bytes equal the stored `__semanticCatalog`'s.
- `counts.json`: per scenario, the number of answers, refusals and calls over uncommitted writes, pinned.
- Later harnesses are built over this one, not as copies: `st_install_to_py.sh` (Task 7) and `st_data_type_to_py.sh` (Task 14) call `st_semantic_to_py.sh` for checks (1)-(3) and add only what they need.

**Steps:**
- [ ] **Step 1: Settle Not-confirmed items 1 and 4.** Read the tutorial scripts 09-13a and `semantic_demo.py` at the tag; list every write by kind in the task report. Check whether rc6's id generators can be seeded from outside the checkout (a patch applied in the recorder process, never in the checkout); record the finding as a P5 row.
- [ ] **Step 2: Write the selftest** `st_semantic_to_py_selftest.sh`: a planted difference (a statement's `sequence` off by one, a catalog field reordered, one answer changed, a dump that differs while the verifier passes) fails each of the three checks. Run. Expected: FAIL (the harness does not exist yet).
- [ ] **Step 3: Write the recorder, the fetch script and the harness.** Record the scenario set (one scenario per tutorial chapter's writes, plus the kit demo). Run the fetch script twice. Expected: byte-identical `counts.json`.
- [ ] **Step 4: Run the selftest.** Expected: PASS (each planted difference caught). Commit `Phase 5: write scenarios recorded under rc6; the both-ways harness`.

### Task 3: The gate: the D110 design and the write spelling (controller; waits for the maintainer)

**Pre-flight rulings applied:** F25 (Step 2 runs right after Task 1, before Task 2), F26 (the only prerequisite left), F18 (its P5 row written here), F19 (the design follows S5-W).

**Files:**
- Modify: `docs/decisions.md` (one row per answer at the next free P5 numbers; P5-1, P5-4, P5-9, P5-11 updated; one row for F18's `aSession typeOf: aVersion` with its reason), the D110 design (Status), this plan's S5-W table if G7 changes it, `$WORK/RESUME.md`.

The questions are asked in one message, each with its recommendation and its cost if wrong (the D110 design, section 8, and "Open questions for the maintainer" below). Record the answers verbatim.

**Steps:**
- [x] **Step 1: Ask** G1-G11 in one message. Asked 2026-12-26; G1 explained at the maintainer's request.
  **Answer (2026-12-26, verbatim):** "acepto todas tus recomendaciones, seguí desatendido": every recommendation of
  "Open questions for the maintainer" (G1-G11) is accepted as written. Step 2 records them after Task 1 has written
  P5-1 to P5-12, and no task is held by the gate any longer.
- [x] **Step 2: Record** each answer as a P5 row, right after Task 1's commit and before Task 2 starts (F25). Record F18 as its own P5 row: `aSession typeOf: aVersion` (beside `typeNamed:`) replaces the design's `aVersion type`, because `PBEntityVersion` answers catalog field names through `doesNotUnderstand:` and keeps no public message a field could be named (`entities.st:1094-1095`); G7 covered S5-W, not this selector. Set the D110 design's Status to reviewed, with the date and the P5 rows; its S5-W drift (F19: attribution spelling, `propose:about:value:`, "Task 20", 10 rows) and the F18 rename were already folded into its text by the pre-flight commit, and S5-W wins wherever the two still differ. Once recorded, Tasks 4, 9-11, 13, 14 and 20 may start (F26). Update `RESUME.md` "Waiting for the maintainer". An unanswered question keeps its tasks held; nothing is decided for the maintainer, and no subagent review stands in for this gate (spec 6, phase 5: "reviewed with the maintainer").
- [x] **Step 3: Commit** `Phase 5: the maintainer's answers on D110 and S5-W recorded` (once per batch of answers).

### Task 4: Drafts of M7, M9, M10 and M12, and M8's install sections (Sonnet; Opus review) **[after Task 3 Step 2]**

**Pre-flight rulings applied:** F26 (starts once Task 3 Step 2 is recorded), F18 (`aSession typeOf: aVersion`), F20 (`docs/concepts/README.md`).

**Files:**
- Create: `docs/tutorial/model/07-declaring-a-model-in-smalltalk.md`, `09-rules-and-how-strongly.md`, `10-meaning-that-changes.md`, `12-time-and-identity.md`; their programs `examples/model/{07,09,10,12}_*_{1_simple,2_realistic,3_edge,exercises}.st`, guarded pending (P0-2 guard lines).
- Modify: `docs/tutorial/model/08-modules-and-extension.md` (installing a module, two install orders), `README.md` of the track (the status table), `glossary.md` (statement, proposal, acceptance, attribution, rule level, audit, commit report, migration, perennial name, backfill, data type, valid time, lineage; each with a Smalltalk analogue or "no analogue"), `tests/docs/pending_selectors.tsv`, `docs/concepts/README.md` (the map row "installing a module waits for writing" brought in line with the drafts, F20).

**Content.** Spec 7.5's pattern for each chapter (problem first, three runnable examples, ask the model, the copy that drifts, where Python sees the same thing, exercises, what this does not do). M7: the S1-D declaration, installing it, the catalog it produces, the same catalog from Python. M9: constraints, invariants, rule levels, audits and reports. M10: proposals, attribution, migrations, perennial names, caveats on answers. M12: valid time, identity across periods, lineage, and "a new type as data" with spec 7.3's distinction (a type is data; `aSession typeOf: aVersion`, not `aRecord class`; F18: no unary `type` on a version, which would shadow a field named `type`).

**Steps:**
- [ ] **Step 1: Write** the chapters and programs against S5-W; programs self-check and are guarded pending.
- [ ] **Step 2: Run** `tests/docs/model_glossary_order.sh`, `tutorial_chapters_sync.sh`, `markdown_anchors.sh`, `reference_selectors.sh`. Expected: PASS, the new programs reporting SKIP.
- [ ] **Step 3: Commit** `docs: drafts of M7, M9, M10, M12 and M8's installs`; record the drafts' paths in `RESUME.md` for the maintainer (spec 7.6).

## The bytes, the gate table and the registry (5-8)

### Task 5: Writers of the records of formats 5 to 8 (Opus)

**Pre-flight rulings applied:** F6 (`semantic_write_gate.st` rewritten in place), F7 (format features reused), F8 (existing `PBAttribution`; `registry.st`), F27 (`test_catalog_atoms.py` rows), F4 (rows routed here), and the scan's citation fix (`transactions.py:598`).

**Files:**
- Modify: `src/protobase/catalog.st`, `catalogitems.st` (writers of aliases 22-39), `framing.st` (the envelope `p` on save), `registry.st` (P2-6's `_refuseParentsOnSave`, `registry.st:874`, called at `:1080`, lifted for the classes rc6 lets carry parents; F8), `values.st`/`codec.st` (the writers reach the existing `{"@unknown": 0}`, `{"@novalue": 0}` encoding, `codec.st:701-702`; F7), `format.st` (`PBFormat featuresOf: anAtom`, at most a one-line wrapper over the existing `featuresOfTag:state:hasParents:`; `segmentVersionFor: anArrayOfAtoms`, folding the existing `versionOfFeatures:` over the segment's records; F7), `tests/unit/semantic_write_gate.st` (its format-5 and format-8 cases rewritten in place, P5-12, F6).
- Create: `src/protobase/attribution.st` (class-side construction only, added to the existing `PBAttribution`, `catalog.st:400`, alias 35; one check shared with `asDictionary` and `_attributionProblem:`; never a second `subclass: #PBAttribution`, which would rebind the global; F8), `tests/conformance/rc6_record_writers.st`, `tests/unit/attribution_write.st`.

**Interfaces:**
- Produces: `aCatalogRecord _saveInto: aStorage` for every alias 22-39; `PBAttribution agent: aString`, `PBAttribution fields: anArray` (rc6's checks and texts, `transactions.py:598` `_checked_attribution`); `PBFormat featuresOf:` (rc6's `payload_features`, through the existing feature computation, so the write side and the read side cannot disagree); a segment's header is `PBFormat segmentVersionFor:` of the records it holds.

**Steps:**
- [ ] **Step 1: Verify Not-confirmed item 3** (F7): check `format.st`'s `featuresOfTag:state:hasParents:`, `versionOfFeatures:`, `featureOfTypeAlias:`, `versionOfTypeAlias:` and `EvolvedFields` against `storage/format.py` (:171-205) and `catalog/atoms.py` `_evolved`; list the feature per record type and field in the report. Port nothing again; a disagreement is fixed in `format.st`.
- [ ] **Step 2: Write the failing tests:** `rc6_record_writers.st` re-encodes every vendored catalog, registry, attribution, reports, rules and unknown vector (phase 1's vendored rc6 vectors) from its decoded value and compares bytes; a record with parents written and read back by rc6; `attribution_write.st` (each rc6 refusal of a malformed attribution, with its text); the rows routed here, among them `test_catalog_atoms.py`'s segment-version rows (v6 segment of a catalog record, v4/v5 bytes kept without a catalog, a v5 reader refuses v6) and "intent records checked when built" (F27). Rewrite in place (F6) the cases of `semantic_write_gate.st` that assert a plain write of a record with parents (format 5) or holding UNKNOWN/NO_VALUE (format 8) is refused: to rc6's behaviour, crossed by rc6. A record with parents is written. UNKNOWN is accepted only in an opted-in attribute and refused with rc6's texts in a root, a cell, a collection or a container (rows `test_a_root_a_cell_and_a_collection_refuse_them`, `test_unknown_inside_a_container_is_refused`). Its session and invoke halves are Task 6's. Run. Expected: FAIL.
- [ ] **Step 3: Implement.** Run. Expected: PASS. Run the phase-1 decode vectors and the rewritten `tests/unit/semantic_write_gate.st`. Expected: PASS (writers exist; no semantic session API reaches them yet).
- [ ] **Step 4: Docs and rows** (`deviations.md` "read only, never written" entries rewritten; `not-done.md` "records with parents ... never written"). Commit `Task 5: writers of aliases 22-39, parents, unknown and no value, attribution`.

### Task 6: The session over a transaction and the write gate table (Opus)

**Pre-flight rulings applied:** F1 and F2 (the feature-scoped gate and its interface), F6 (session and invoke halves of `semantic_write_gate.st`), F8 (`roots.st`), F16 (`R22.semantic`), F21 (the gate text), F22 (an independent pin), F27 (`test_applications_cannot_write_semantic_roots`), F4 (rows routed here).

**Files:**
- Create: `src/protobase/semgate.st`.
- Modify: `src/protobase/semsession.st` (`PBSemanticSession on: aTransaction`; `gatedSessionCheck` retired; reads of a transaction's session see its pending statements, installs and notes and record their units), `src/protobase/transactions.st` (`semanticSession`, `model`, `newTransactionAttributedTo:` on `PBDatabase`; the root built at `transactions.st:1175` carries the attribution), `src/protobase/roots.st` (a `PBDatabaseRoot` constructor with an attribution; `roots.st:163` "Written by no one in this phase" rewritten; F8), `src/protobase/errors.st` (`semanticGateText:` at :196 gains the task or a reason, F21), `tests/unit/semantic_write_gate.st` (its session and invoke halves rewritten in place, F6; the table pinned, F22), `tests/unit/purity_under_root.st`.
- Test: `tests/unit/semantic_tx_reads.st`.

**Interfaces:**
- Produces the feature-scoped gate (P5-2, F1, F2):
  - `PBSemanticWriteGate class >> check: anOperation in: aModel for: aTypeName`: answers nil when the operation's key is `#enabled` and every feature of `aModel` the write reaches for `aTypeName` is `#enabled`; otherwise signals `PBNotSupportedError` with the text of the first refused key. The features are: enforced invariants, warned and audited rules, D84 features (abstract, complete, disjoint, bounds, enumerations, transitions, keys), periods and identity, and the statement kind.
  - `class >> check: aStatementOperation kind: aKind in: aModel`: statement operations (`#propose #accept #replace #retract #withdraw`) keyed by (operation, kind) (F2), under the same rule.
  - `class >> featuresReachedBy: anOperation in: aModel for: aTypeName`: the feature keys a write reaches, read from the verified model (engine code, no user code).
  - **Feature reach (controller ruling, Task 1 review):** a write reaches every D84 feature whose rc6 check could be evaluated for it: the features declared on the written type and on its ancestors, and a disjointness declared on either side (creating a type that another type's disjoint declaration names as its partner reaches that disjointness).
  - **Feature reach over role targets (controller ruling, Task 6 review):** rc6's writes act on the other side of a role: create and link check the target's inverse end (`_check_end` on the target type, `entities.py` 1592-1597, 1725-1727), `_apply_link` rewrites the target's cell (1709-1714), and `check_commit` (`constraints.py` 211) checks the cardinality, the relationship invariants and the warned and audited rules (`commit_reports`) of every touched entity, targets included. So a write also reaches, over one role step, the features of every type a role or attribute of the written type or its ancestors targets: that target's own and its ancestors' D84 features, its inverse-end bounds, its enforced invariants, its warned and audited rules and its keys. **Closure (controller ruling, Task 6 re-review):** the reach is a closure, guarded against cycles by the reached set. (a) Each role target is added with its subtypes and the lineages of both: rc6 acts on the actual target record's type (`_check_end(other_record, other_type, ...)` 1725-1727 and 1592-1597, `self.record(target)` in `_apply_link` 1712-1713, `check_commit` over the touched record, `has_aggregates_over` iterating `subtypes(type_name)` 609-611). (b) It then closes transitively along aggregate-propagation edges: `_write` calls `_propagate` (1254-1257), which writes each owner through `_write` again (1400-1415), and `_set_end` on the target goes through `_write` too (1685-1691), so a change climbs owner after owner (Line -> Order.total -> Customer.total: Customer is checked at commit). An edge runs from a reached type T to an owner O when T has an end toward O with an inverse and O, or a subtype of O, keeps an aggregate over that inverse; O enters with its subtypes and their lineages. Every type in the closure contributes its full feature reading. Two feature keys are added, `#refused` until their task: `#maintainedAggregate` (Task 9; rc6 moves the maintained aggregates, `computed_stored`, of the owner types a write contributes to, `_write`/`_propagate` 1254-1257, `has_aggregates_over` 609), reached when the model keeps an aggregate over the written type, or the written type or one of its targets keeps one; and `#endIndex` (Task 10; rc6 re-keys the end indexes, `index_by`/`_rekey` 1700-1706), reached when an element of the written type or of a target type declares `index_by`.
  - `class >> table`: a literal Array of `{key. state. rc6 check. task}`, where a key is an operation symbol, an `{operation. kind}` pair or a feature symbol. Every key is listed `#refused` by this task; the cost is a small function of (operation, features), not a per-operation constant.
  - **The enabling rule** (every later task): a task sets `#enabled` only on the keys it owns, in the commit that ports the tests of every rc6 check behind them, and lists the keys and checks in the commit body. An enabled operation whose write reaches a key still refused stays refused for that write.
- The refusal text (F21): `PBNotSupportedError semanticGateText: aCheck task: aTaskOrReason` names the rc6 check and the task that ports it, or the reason for a key left refused at release (Task 19); the phrase "protoBaseST writes the semantic layer from phase 5 (0.7.0)" is dropped, since it is false for any key still refused at 0.7.0.
- Produces: `PBTransaction >> semanticSession`, `PBTransaction >> model`, `PBDatabase >> newTransactionAttributedTo:`, `PBDatabase >> run:attributedTo:`.
- The units rc6 records for semantic reads (`test_read_paths.py`'s semantic rows): a query records the whole root it reads; `describe` from a snapshot records nothing; `semantic_field_version` compare-and-set.

**Steps:**
- [ ] **Step 1: Write the failing tests:** the rows routed here, among them `test_read_paths.py`'s semantic rows, `test_transactions_snapshot_mutable.py`, `test_semantic_query_keys.py` (a limit still reads every member, a concurrent update conflicts), `test_applications_cannot_write_semantic_roots` against the existing `_checkNotReserved:` (`transactions.st:641`; F27) and `precondition_rules.tsv` `R22.semantic` (F16); an attributed commit read back by rc6 (`HistoryEntry.attribution`); `semantic_write_gate.st`'s session and invoke halves rewritten in place (F6); the gate table pinned against an independent list, the S5-W operations of `reference.md` and this plan's S5-W table, not against its own literal (F22), with each refused key refused through its public selector with the table's text, naming its task. Run. Expected: FAIL.
- [ ] **Step 2: Implement.** Run. Expected: PASS; `st_semantic_to_py.sh` over the attributed space. Expected: PASS.
- [ ] **Step 3: Docs** (`reference.md`: the session over a transaction and its refusals; `not-done.md`: P4-92 (3) rewritten as the table). Commit `Task 6: semantic sessions over transactions; attribution written; the write gate table`.

### Task 7: Installing registry modules, the merges and the adoption (Opus)

**Pre-flight rulings applied:** F11 (the enabling condition), F12 (rc6's binding parameters), F16 (`R37`), F20 (a gate row for `setCatalogObject:to:`), F1 (the enabling rule), F4 (rows routed here), and the scan's rulings on `st_install_to_py.sh` and on where the merges go.

**Files:**
- Create: `src/protobase/install.st`, `tests/unit/registry_install.st`, `tests/unit/registry_install_concurrency.st`, `tests/interop/st_install_to_py.sh` (calls Task 2's `st_semantic_to_py.sh` for checks (1)-(3) and adds only the install orders).
- Modify: `src/protobase/binding.st` (adoption), `src/protobase/transactions.st` (`installModule:`, `installedModules`, `catalogObject:`, `setCatalogObject:to:`; the merges placed where protoBaseST builds the root, `transactions.st:1175`, as rc6's `_build_root`, tx.py:4627), `src/protobase/publisher.st` and `cluster/round.st` (only to call that same merge code under the root / under the permit, P5-7; no second merge), `src/protobase/semgate.st` (the `#installModule` key under Step 3's condition; a `#setCatalogObject` key, F20).

**Interfaces:**
- Produces: `aTransaction installModule: aName` (rc6 `install_module` :3694: `base` first when the list lacks it, R205; dependencies before dependants; a module outside the space's modules (rc6's "outside the runtime's `modules_allowed`") or a cycle `PBValidationError`; a module with no Smalltalk version `PBNotSupportedError` naming it, R-P4; nothing of a refused install stays pending; idempotent; no uninstall).
- Produces: `PBInstallPlan class >> for: aName installed: anArray modules: aModuleDirectory` answering `{ additions. introduced }`; `PBRegistryMerge class >> mergedModuleList: aCurrentOrNil additions: anArray` and `mergedCatalog: aCurrentOrNil additions: aDictionary` (rc6 `registry.py:1141`, `:1154`), engine code only, run against the root current at publication.
- Produces, with rc6's parameters (F12): `PBSpaceRegistries >> committing: aDatabaseName names: anArray` (rc6 :1405), `committed: aDatabaseName recorded: anArray published: aTupleOrNil` (:1414), `rebind: aDatabaseName names: anArray registry: aRegistryOrNil key: aKeyOrNil origin: anOriginOrNil` (:1431; `PBBinding` keeps `origin`, so a cluster rebind carries it).
- `aTransaction setCatalogObject: aName to: anObject` (rc6 `set_catalog_object` :3922) has its own gate key, enabled only with its checks ported (F20).
- Catalog roots get the precondition rc6 records (the reserved-root rows of `test_precondition_roots.py`: two installs merge, never conflict).

**Steps:**
- [ ] **Step 1: Write the failing tests:** the rows routed here (from `test_registry_roots.py`, `test_registry_database.py`, `test_dbobject_parents.py`, `test_base_module.py`, `test_resolution.py`, `test_registry_install_concurrency.py`, `test_registry_resolution.py`, `test_registry_modules.py`), `test_reserved_roots_keep_their_merge` and `precondition_rules.tsv` `R37` (F16); `st_install_to_py.sh`: protoBaseST installs `erp_crm` (and the kit's `acme_sales`, `acme_delivery`) into a space Python wrote and into a new one, in two orders; rc6 opens each, its registry resolves alike, verifier identical. Run. Expected: FAIL.
- [ ] **Step 2: Implement** the plan, merges and adoption. The merges never conflict installs with each other (rc6 docstring :140); a module list that cannot build a registry is refused before anything is pending.
- [ ] **Step 3: Run** the tests in standalone, group and cluster modes. Expected: PASS. Enable `#installModule` exactly when rc6's `merged_model` would answer `None` (F11): there is no stored catalog and no module of the list contributes, or there is a stored catalog and every listed module is already in it. Otherwise the install is refused with the gate text naming Task 8 (a space written with no `__semanticCatalog` where rc6 writes one is Review Focus 2). Enable `#setCatalogObject` under the enabling rule. Run `semantic_write_gate.st`. Expected: PASS.
- [ ] **Step 4: Docs** (`reference.md` installs; M8's install programs unguarded where they run; `binding.st` header; `not-done.md` item 6 "Installing registry modules"). Commit `Task 7: module installs, add-if-absent merges, adoption`.

### Task 8: The semantic catalog on install (Opus)

**Pre-flight rulings applied:** F9 (the refusal moment), F10 (every install check ported here), F1 (`check_installed` owned here; the enabling rule), F13 (the one under-root entry point), F27 (the v6-segment row), F4 (rows routed here).

**Files:**
- Create: `src/protobase/semcommit.st`, `src/protobase/migrations.st` (the install's checks rc6 keeps in `migrations.py`: `reused_names` :630, `stricter_on_stored` :708, `check_installed` :829, `audit_install` :1121; extended by Task 15), `src/protobase/constraints.st` (`checkEnforceable:`, rc6 `check_enforceable`, constraints.py:762; extended by Task 9), `tests/unit/semantic_install.st`, `tests/conformance/rc6_canonical_written.st`.
- Modify: `src/protobase/install.st`, `transactions.st` (`installModule:` calls `prepareInstall:` at the call, F9), `semstore.st` (`mergedModel:registry:statements:`), `compose.st`, `semgate.st` (the `#installModule` key, for every install whose checks this task ports).

**Interfaces:**
- Produces: `PBSemanticCommit class >> prepareInstall: aTransaction`, run **inside `installModule:`, at the call**, in the caller's actor and outside every lock, leaving nothing pending on a refusal (F9; rc6 tx.py:3757-3769, `migrations.py:1121-1122` "At `install_module` call time"). It ports everything rc6's install runs (F10): `merged_model` (store.py:107-147) with `reused_names` (E3), `concept_names` (D103), `reused_enumeration_names`, `stricter_on_stored` (D84) and `check_enforceable`; the R282 composition refusal; `audit_install` over stored entities (requirements, keys, invariants, value types, identity, periods) with its cells as preconditions; the static kind check of expressions. Tasks 15 and 16 reuse these, never port them again.
- Produces: `PBSemanticCommit class >> checkInstalled: aTransaction` (rc6 `check_installed`, migrations.py:829): the commit-time check of the transaction's own entities against the modules it installs (F1), composed by Task 11's `checkCommit:`.
- Produces: `class >> mergeCatalogUnderRoot: aCurrentRoot with: aPrepared`, **the one under-root composition entry point** (F13): engine only, the add-if-absent merge of `__semanticCatalog` and its rewrite with `code_entities` when it differs. The commit runs only this root-side merge (F9). Task 13 extends this same entry point with the statements in commit order (rc6 composes once: code modules, then layer 2, then statements); no second under-root composition is added.
- A stored catalog lacking contributions of the installed list gets them at the next install; a database without a catalog gets one at its first install that adds a module (rc6 :3709-3714).
- Crossings moved here from Task 7 (decision P5-29): the installs of `erp_crm`, `acme_sales` and `acme_delivery` crossed with rc6 (into a new and an rc6-written space, in both orders), since they declare model parts and Task 7 refuses them naming this task; and the publication check Task 7 added (`PBTransaction >> _checkSemanticCatalogIn:`, a conflict when `__semanticCatalog` changed since the snapshot) is replaced by this task's merge of the catalog under the root (`mergeCatalogUnderRoot:with:`).
- Enabling (F1, F10): `#installModule` is enabled for every install, since every check it runs is ported here. Only if a check proves impossible without Task 15's or 16's code does the install stay refused under that feature's key, and the report names it (the F10 alternative).

**Steps:**
- [ ] **Step 1: Write the failing tests:** the rows routed here (from `test_semantic_catalog_store.py`, `test_semantic_install_concurrency.py`, `test_semantic_expression_kinds.py`, the two catalog-merge rows of `test_read_paths.py`, `test_catalog_atoms.py`'s "a catalog record lands in a v6 segment" through an install (F27), `test_the_install_audit_of_an_invariant_refuses_to_run_with_the_space_root_held`); an install refused at the call with nothing pending (F9); each of `reused_names`, `concept_names`, `reused_enumeration_names`, `stricter_on_stored`, `check_enforceable` and `check_installed` refusing with rc6's text (F10); `rc6_canonical_written.st` (Review Focus 2): the canonical bytes of the catalog protoBaseST wrote equal `py_recompose_catalog.py`'s over the same space, for the kit and the ERP modules installed in two orders. Run. Expected: FAIL.
- [ ] **Step 2: Implement.** Run. Expected: PASS in the three modes; `purity_under_root.st`. Expected: PASS.
- [ ] **Step 3: Docs** (M7's and M8's install programs run; `deviations.md`). Commit `Task 8: the semantic catalog written on install`.

## The data (9-11)

### Task 9: Entity writes I: create, update, link, unlink, value types (Opus) **[after Task 3 Step 2]**

**Pre-flight rulings applied:** F1 (feature-scoped enabling; D84 checks moved to Task 16), F4 (rows routed here), F5 (no per-file counts), F24 (Review Focus 4 owner), F26.

**Files:**
- Create: `src/protobase/entitywrites.st`, `tests/unit/entity_writes.st`, `tests/unit/entity_writes_concurrency.st`.
- Modify: `src/protobase/constraints.st` (created by Task 8; the structural checks of these writes), `src/protobase/entities.st` (`PBEntityRecord >> _saveInto:` writes; P5-4), `semsession.st` (S5-W `create:with:`, `update:with:`, `link:role:to:`, `unlink:role:from:`), `semgate.st`.

**Interfaces:**
- Produces: `PBEntityWriter on: aSession` with `create: aTypeName given: aDictionary` (a mutable cell `<type>#<hex>`, rc6 `_new_cell`), `update: aHandle changes: aDictionary`, `link: aSource role: aName target: aTarget add: aBoolean`; `PBConstraints class >> checkValueTypeOf:in:for:`, `checkRequired:`, `checkCardinality:` (rc6 :256). The D84 checks (`checkBound:` :519, `checkEnumerationOf:`, `checkTransitionOf:`) are Task 16's, not this task's (F1).
- `UNKNOWN`/`NO_VALUE` written only where `unknown_allowed` (D83).
- **Enabling (F1):** `#create #update #link #unlink` are enabled for writes that reach no feature still refused, and `#maintainedAggregate` (controller ruling, Task 6 review) with the port of rc6's aggregate propagation and its checks (`entities.py` 1254-1257 `_write`/`_propagate`, 609 `has_aggregates_over`, the `computed_stored` writes). A write whose type, or a type one role step away (the Task 6 review's feature reach), reaches an enforced invariant (Task 11), a warned or audited rule (Task 12), a D84 feature (Task 16), a period or identity or an end index (Task 10) stays refused under that feature's key, naming its task; `check_installed` is Task 8's and already ported.

**Steps:**
- [ ] **Step 1: Write the failing tests:** the rows routed here (from `test_semantic_relations.py`, `test_semantic_value_types.py`, `test_semantic_value_types_concurrency.py`, `test_semantic_unknown.py`, `test_semantic_extent.py`, `test_semantic_extent_concurrency.py`, `test_semantic_classes.py::test_semantic_class_records_keep_their_type_name_and_no_p`; rows whose bodies promote, accept a data extension or install are routed to Tasks 15, 13 or 8, F4), each with its crossed half (`st_semantic_to_py.sh`); every refusal with rc6's text and an unchanged dump; a write reaching a still-refused feature refused with that key's text. Run. Expected: FAIL.
- [ ] **Step 2: Implement.** Enable `#create #update #link #unlink` in `semgate.st` under the enabling rule: every check of rc6's `Operations.create/update/link` (:1578-1730) and every part of `check_commit` for the features this task ports is ported; every other feature keeps its own refused key (F1). List the keys and checks in the commit body.
- [ ] **Step 3: Run** in the three modes. Expected: PASS. Regression (controller ruling, Task 6 review): `tests/unit/semantic_tx_reads.st` gains the semantic-update variant of the five rows Task 6 ported with a plain concurrent write (`test_read_paths.py` `test_semantic_query_read_then_concurrent_change_conflicts`, `test_semantic_root_query_records_the_whole_root`, `test_semantic_describe_from_snapshot_records_nothing`; `test_semantic_query_keys.py` `test_a_limit_still_reads_every_member`, `test_limit_without_an_order_still_reads_every_member`): the concurrent change made by protoBaseST's own `update:with:`, with the conflict unit rc6 answers for it. Docs (M3's and M4's "programs only read" gap rows; `reference.md`). Commit `Task 9: entity create, update, link, unlink`.

### Task 10: Entity writes II: relationships, identity, keys, valid time, lineage (Opus) **[after Task 3 Step 2]**

**Pre-flight rulings applied:** F1 (enabling rule; periods and identity, relationship keys and relationship invariants as feature keys), F4, F5, F26.

**Files:**
- Modify: `src/protobase/entitywrites.st` (`relate:given:`, `unrelate:given:`, `supersede:at:changes:`, `linkLineage:to:`), `constraints.st` (`checkPeriod:` :149, `checkRelationshipKeys:` :409, `checkRelationshipInvariants:` :610), `semsession.st`, `semgate.st`.
- Test: `tests/unit/entity_relations_write.st`, `tests/unit/lineage_write.st`.

**Interfaces:**
- `~predecessors` / `~successors` written by `supersede` only, kept by every rewrite, never listed as fields (D111); `unrelate` of an atom with successors refused (rc6 text).
- `checkRelationshipKeys:` and `checkRelationshipInvariants:` are composed by Task 11's `checkCommit:`; Task 16 reuses `checkRelationshipKeys:` for the D84 "keys enforced" feature.
- **Enabling (F1):** `#relate #unrelate #supersede` and the feature keys for periods and identity, for relationship keys and `#endIndex` (the end indexes a write re-keys, rc6 `index_by`/`_rekey`, `entities.py` 1700-1706; controller ruling, Task 6 review) are enabled under the enabling rule; a relationship invariant that needs Task 11's invariant evaluation stays refused under that key until Task 11. A write reaching any other still-refused feature stays refused.

**Steps:**
- [ ] **Step 1: Write the failing tests:** the rows routed here (from `test_semantic_relationship_identity.py`, `test_semantic_relationship_rules.py`, `test_semantic_valid_time.py`, `test_semantic_lineage.py`, the rest of `test_semantic_relations.py`; phase-5 rows only, F5), each crossed. Run. Expected: FAIL.
- [ ] **Step 2: Implement; enable** `#relate #unrelate #supersede` and this task's feature keys under the enabling rule. Run in the three modes. Expected: PASS.
- [ ] **Step 3: Docs** (M3, M12 sections). Commit `Task 10: relationships, identity, keys, valid time and lineage written`.

### Task 11: Commit-time constraints, invariants and intents (Opus) **[after Task 3 Step 2]**

**Pre-flight rulings applied:** F14 (Step 1 confirms, records a P5 row), F20 (`model.st`), F1 (invariants feature; `checkCommit:` composes the ported checks), F24 (Review Focus 4 owner), F4, F26; the scan's ruling that Task 12 extends this task's `checkCommit:`.

**Files:**
- Create: `src/protobase/intents.st`, `tests/unit/semantic_commit_checks.st`, `tests/unit/intents_run.st`.
- Modify: `constraints.st` (`PBConstraints class >> checkCommit: aTransaction`, rc6 :211), `semcommit.st` (where Step 1 places it), `declarations.st` (`PBIntent` runs its block with a `PBIntentContext`), `src/protobase/model.st` (`PBBoundIntent >> invoke:`, model.st:381-383; `gatedInvokeCheck`, model.st:387, folded into the gate table; F20), `src/protobase/modules/acme_sales.st` and the `erp_*` modules (the intent blocks rewritten to the effect API G8 chooses), `semgate.st` (`#invoke`).

**Interfaces:**
- Produces: `PBIntentContext` (`target`, `session`, `update: with:`, `relate: with:`, ... the S5-W writes scoped to the running intent; an intent called inside a running intent runs as part of it, rc6 `classes.py` docstring "Intents"); `aBoundIntent invoke: aPBCall` runs it; `requiresError` (rc6 :621) before the operation's checks.
- `checkCommit:` is the one commit-time pass (rc6 `check_commit`, constraints.py:211-253): `audit_transaction` first (Task 15 fills it), `check_constraints` with invariants, Task 10's relationship keys and invariants, Task 8's `check_installed`, then `check_tightened`/`check_reaudited` (Task 15) and `commit_reports` (Task 12). Later tasks extend this method; none adds a second pass.
- **Enabling (F1):** `#invoke` and the enforced-invariant feature key (and the relationship-invariant key left by Task 10) are enabled under the enabling rule.

**Steps:**
- [ ] **Step 1: Confirm Not-confirmed item 2** for `_check_semantic_commit` (F14; already settled by the reference): it runs in `commit()` under the transaction's own lock, before `_end` and `_commit` (preparation, pre-pass, build), outside the root (tx.py:4303-4304; `semsession.st:113` cites it). Record a P5 row. `checkCommit:` runs in the caller before the commit enters preparation. Nothing in it is a finding for the maintainer.
- [ ] **Step 2: Write the failing tests:** the rows routed here (from `test_semantic_constraints.py`, `test_semantic_intents.py`, `test_semantic_intents_concurrency.py`, the three intent rows of `test_semantic_classes.py`, `test_user_code_entry_points_refuse_to_run_with_the_space_root_held`); the method-answer vectors of `move_to`, `add_line` and `confirm` when they run (`not-done.md`: "what they answer when they run is not verified"), recorded by rc6. Run. Expected: FAIL.
- [ ] **Step 3: Implement; enable** `#invoke` and the invariant feature keys under the enabling rule. Run in the three modes. Expected: PASS; `purity_under_root.st` PASS.
- [ ] **Step 4: Docs** (`not-done.md` intent and `add_line` paragraphs; M4, M9). Commit `Task 11: constraints and invariants at commit; intents run`.

## The model's evolution (12-16)

### Task 12: Rule levels, audits and reports (Opus)

**Order: this task runs after Task 13, not before it** (pre-flight F3). Its rows need Task 13's statement writes (rule-level statements, accepted exceptions, verified queries proposed and accepted). Task numbers are kept; an executor following the Execution notes order does Task 13 first, then this task, then Task 14. Depends on: Tasks 11 and 13.

**Pre-flight rulings applied:** F3 (order), F2 (this task enables the rule kinds), F1 (rule features; the enabling rule), F23 (amended: the verified-query parameter row of the agent table is this task's, controller ruling, Task 1 review), F5 (no per-file counts), F4; the scan's ruling that this task extends Task 11's `checkCommit:`.

**Files:**
- Create: `src/protobase/rules.st`, `tests/unit/rules_reports.st`.
- Modify: `semcommit.st` (`__commitReport` written by a commit with reports and removed by the next without, D77; `__semanticWriteReports`, D99), `transactions.st` (the R55/D77 drop of phase 4 becomes the write), `semsession.st` (`audit:`), `semgate.st` (`#audit`).

**Interfaces:**
- `PBRules class >> commitReports: aModel touched: aDictionary items: anArray reader: aReader` (rc6 :162), `audit: aRule in: aSession` (:459), the report unit (`Unit(KEY, "__semanticReports", rule)`, rc6 `_add_audit_report` :3988).
- `commitReports:...` is called from Task 11's `PBConstraints checkCommit:` (rc6's `check_commit` returns `commit_reports`); this task extends that method, it adds no second pass.
- `aSession commitReport`: the session's view of `__commitReport` after commit, in rc6's shape; added to S5-W in reference.md with the next free P5 row (controller ruling, Task 4 review).
- **Enabling (F1, F2):** `#audit`, the warned and audited rule feature keys, and the statement keys of kinds `rule_level`, `rule_exception` and `verified_query` (left refused by Task 13) are enabled under the enabling rule.

**Steps:**
- [ ] **Step 1: Write the failing tests:** the rows routed here (from `test_semantic_rules.py`, `test_semantic_audits.py`, `test_semantic_diagnostics.py`'s write rows; phase-5 rows only, F5; and `test_semantic_agent_writes.py`'s verified-query parameter row, F23 as amended, controller ruling, Task 1 review), crossed; a concurrent audit of one rule conflicts, of two rules composes. Run. Expected: FAIL.
- [ ] **Step 2: Implement; enable** `#audit`, the rule feature keys and the rule statement kinds. Run in the three modes. Expected: PASS. Docs (M9). Commit `Task 12: rule levels, audits, commit and write reports`.

### Task 13: Statements, attribution, notes and data extensions (Opus) **[after Task 3 Step 2]**

**Order: this task runs before Task 12** (pre-flight F3): Task 12 consumes this task's statement writes. Task numbers are kept; an executor following the Execution notes order does this task right after Task 11, then Task 12. Depends on: Task 11 (and Task 8's under-root entry point); not on Task 12.

**Pre-flight rulings applied:** F3 (order), F2 (kind-scoped enabling), F13 (extends Task 8's entry point), F20 (`purity_under_root.st`), F23 (the agent row; the verified-query parameter row is Task 12's, controller ruling, Task 1 review), F5, F4, F26; the scan's ruling that `glossary.md` edits here touch only terms Task 4 did not add.

**Files:**
- Modify: `src/protobase/statements.st` (write-side `check:` of the kinds this task enables, rc6 `check_statement` :1086; the lifecycle), `semcommit.st` (stamping `transaction`, `sequence`, `attribution` under the root, rc6 :4167; the statements composed in commit order inside Task 8's `mergeCatalogUnderRoot:with:` when the in-force set changes, F13), `semsession.st` (S5-W statement selectors, `note:named:value:`, `proposeExtensionOf:...`), `space.st` (`acceptPolicy:`), `semgate.st`, `tests/unit/purity_under_root.st` (the acceptance policy's entry point, Review Focus 3; F20).
- Create: `tests/unit/statements_write.st`, `tests/unit/statement_stamping.st`, `tests/unit/notes_write.st`.

**Interfaces:**
- `PBSemanticCommit class >> stampStatements: anArray version: anInteger attribution: aMapOrNil` (engine only). The recomposition is not a second entry point: this task extends Task 8's `mergeCatalogUnderRoot:with:` so that one under-root pass composes the code modules, then layer 2, then the statements in commit order (rc6's composition is engine code over catalog records, `statements.py:70-72`; F13).
- **Enabling (F2):** the statement operations `#propose #accept #replace #retract #withdraw` are gated by (operation, kind). This task enables only the kinds whose checks it ports, listed in the commit body. It leaves refused `data_type` (Task 14), `migration` and `tighten` (Task 15), and `rule_level`, `rule_exception`, `verified_query` (Task 12). `(#accept, extension)` is enabled here only if this task ports `mark_data_extension` and the part of `audit_transaction` that audits it; otherwise it stays refused until Task 15. `#note` and `#proposeExtension` follow the enabling rule (F1).
- The units: the first statement records `Unit(ROOT, "__semanticStatements")`, the first in-force change `Unit(ROOT, "__semanticCatalog")` too (rc6 :3969-3986); a note records `Unit(KEY, "__semanticNotes", cell)` (:4008).
- The acceptance policy runs at `accept:`, `replace:`, `retract:` (never `propose:`/`withdraw:`), outside every lock; the default refuses no attribution or `on_behalf_of` (rc6 `accept` docstring).

**Steps:**
- [ ] **Step 1: Write the failing tests:** the rows routed here (from `test_semantic_notes.py`, `test_semantic_data_modules.py`, `test_semantic_concept_audit.py`, `test_semantic_statement_kinds.py`, `test_semantic_statements.py`, `test_semantic_concept_names.py`, `test_semantic_statements_concurrency.py`, `test_semantic_definition_changes.py`, `test_semantic_data_modules_concurrency.py`, `test_semantic_concept_audit_concurrency.py`, and `test_semantic_agent_writes.py`'s proposal check, F23, except its verified-query parameter row, which is Task 12's (controller ruling, Task 1 review); phase-5 rows only, F5; rows that need audits or rule levels are Task 12's, F4), crossed; `statement_stamping.st` (Review Focus 5); a statement of a kind this task leaves refused is refused with the gate text naming its task; the acceptance policy refuses to run with the space root held (`purity_under_root.st`). Run. Expected: FAIL.
- [ ] **Step 2: Implement; enable** `#note`, `#proposeExtension` and the (operation, kind) keys of `#propose #accept #replace #retract #withdraw` for the kinds this task ports (F2). Run in the three modes. Expected: PASS.
- [ ] **Step 3: Docs** (M10; `reference.md`; `glossary.md`, only the terms Task 4 did not add). Commit `Task 13: statements, attribution, notes and data extensions written`.

### Task 14: Entity types as data (D110) and reclassification (Opus) **[after Task 3 Step 2]**

**Pre-flight rulings applied:** F18 (`aSession typeOf: aVersion`), F2 (this task enables `data_type`), F1 (the enabling rule), F26; the scan's rulings that `st_data_type_to_py.sh` is built over Task 2's harness and that G4 makes `space.st` mandatory.

**Files:**
- Create: `src/protobase/entitytype.st`, `tests/unit/data_types_write.st`, `tests/interop/st_data_type_to_py.sh` (built over Task 2's `st_semantic_to_py.sh`, not a third copy; it adds only the fresh rc6 process with no code for the type).
- Modify: `statements.st` (`data_type` checks: rc6 `_check_new_type_name` :334, `_check_data_type` :609, `_check_new_type` :774, `_check_new_type_supertypes` :1054; the code-agreement rule as G5 answers), `semsession.st` (`proposeType:...` (G2); `typeNamed:`; `typeOf:`; `reclassify:as:`), `entitywrites.st` (`reclassify:` rc6 :2017), `semgate.st`, `space.st` (the object view's implicit parents, from the verified catalog; mandatory, G4 accepted, no `not-done.md` alternative).

**Interfaces:**
- Produces: `PBEntityType` (approach B, G1 accepted): `name`, `supertypes`, `linearization`, `isDeclaredAsData`, `provenance`, `describe`, `includes: aTypeName`; immutable, answered by `aSession typeNamed: aName` from the session's verified model, and by `aSession typeOf: aVersion` for a version's type (F18). There is no unary `type` on `PBEntityVersion`: it answers catalog field names through `doesNotUnderstand:` (`entities.st:1094-1095`), and a public `type` would shadow a field named `type`.
- **Enabling (F2, F1):** `#proposeType`, `#reclassify` and the statement keys of kind `data_type` (left refused by Task 13) are enabled under the enabling rule.

**Steps:**
- [ ] **Step 1: Write the failing tests:** the rows of `test_semantic_data_types.py` routed here (refusals, taken and perennial names, no validity, code agreement, an agent's proposal accepted by a person, reclassification between a data type and its data subtype, a data subtype of a code type inheriting defaults and intents, required own field and enforced rule, a later extension adds no required field), plus reclassification rows of other files; `st_data_type_to_py.sh`: protoBaseST proposes, accepts and fills a data type; a fresh rc6 process with no code for it reads, describes and queries it with identical answers, verifier identical. Run. Expected: FAIL.
- [ ] **Step 2: Implement; enable** `#proposeType #reclassify` and the `data_type` statement keys. Run. Expected: PASS.
- [ ] **Step 3: Docs** (M12's data-type section unguarded, using `aSession typeOf: aVersion`; `deviations.md` the G3 row; `not-done.md` "The implicit parent of a record read outside a semantic session" closed, G4). Commit `Task 14: entity types as data and reclassification`.

### Task 15: Migrations, promotion, perennial names and backfill (Opus)

**Pre-flight rulings applied:** F14 (Step 1 confirms, records a P5 row), F2 (this task enables `migration` and `tighten`), F10 (reuses Task 8's install checks), F1 (the enabling rule), F24 (Review Focus 4 owner: promotion concurrency), F4.

**Files:**
- Modify: `src/protobase/migrations.st` (created by Task 8 with `reused_names`, `stricter_on_stored`, `check_installed`, `audit_install`, reused here, never ported again (F10); this task adds `declared`, `checkDeclarable:`, `promote:`, `auditTransaction:`, `checkTightened:`, `checkReaudited:`, `backfillBatch:`), `constraints.st` (`checkCommit:` gains `audit_transaction` first and `check_tightened`/`check_reaudited`), `semcommit.st`, `semsession.st` (`proposeMigration:...`, `promote:reason:to:`), `space.st`/`PBDatabase` (`backfill:attributedTo:batch:`), `semgate.st`.
- Create: `tests/unit/migrations_write.st`, `tests/unit/backfill.st`, `tests/unit/promotion_concurrency.st`.

**Interfaces:**
- **Enabling (F2, F1):** `#proposeMigration #promote #backfill`, the statement keys of kinds `migration` and `tighten` (an accepted `tighten` is a promotion audited by `audit_transaction`, session.py:1092-1094), and `(#accept, extension)` if Task 13 left it refused, are enabled under the enabling rule.

**Steps:**
- [ ] **Step 1: Confirm Not-confirmed item 2** for `audit_transaction` (F14; already settled): it is `check_commit`'s first step (constraints.py:211-224), so the acceptance's audit (D106) runs in the caller before the commit enters preparation. Record a P5 row.
- [ ] **Step 2: Write the failing tests:** the rows of `migrations_checklist.tsv` routed here (from `test_semantic_backfill.py`, `test_semantic_promotion.py`, `test_semantic_migrations.py`, `test_semantic_promotion_concurrency.py`, `test_semantic_migration_property.py`) and rows of other files routed here because their bodies promote (F4), crossed; a rename's old name perennial (E3) in every later statement kind. Run. Expected: FAIL.
- [ ] **Step 3: Implement; enable** `#proposeMigration #promote #backfill` and the `migration`/`tighten` statement keys. Run in the three modes. Expected: PASS.
- [ ] **Step 4: Docs** (M6's "Stored records are not rewritten after a migration" gap closed; M10). Commit `Task 15: migrations, promotion and backfill`.

### Task 16: The ER/UML additions enforced on writes (D84) (Opus)

**Pre-flight rulings applied:** F1 (this task enables the D84 feature keys; it does not add checks to enabled operations; the D84 checks moved here from Task 9), F10 (Task 8's install checks reused; the `install.st` item removed), F5 (89 phase-5 rows, not 91), F4.

**Files:**
- Modify: `constraints.st` (abstract, complete, disjoint, `checkBound:` (rc6 :519) for bounded cardinalities, `checkEnumerationOf:` for enforced enumerations, `checkTransitionOf:` (`<type>.<field>.transitions`); keys enforced through Task 10's `checkRelationshipKeys:`, reused), `entitywrites.st`, `migrations.st` (tighten of `abstract`/`complete`/a cardinality/an enumeration), `semgate.st` (the D84 feature keys). Not `install.st`: an install that gives a stored relationship a key is audited by Task 8's `audit_install` and `stricter_on_stored`, reused (F10).
- Test: `tests/unit/uml_writes.st`.

**Interfaces:**
- **Enabling (F1):** until this task, every write that reaches a D84 feature (abstract, complete, disjoint, bounds, enumerations, transitions, keys) is refused under that feature's key, so no enabled write ever enforces less than rc6. This task enables those keys under the enabling rule; it enables no operation key.

**Steps:**
- [ ] **Step 1: Write the failing tests:** the rows routed here (the 89 phase-5 rows of `test_semantic_uml.py`; its 2 phase-6 rows stay deferred, F5), crossed. Run. Expected: FAIL.
- [ ] **Step 2: Implement; enable** the D84 feature keys. No operation key is enabled here; this task must land before Task 19's audit passes. Run in the three modes. Expected: PASS.
- [ ] **Step 3: Docs.** Commit `Task 16: ER/UML additions enforced on writes`.

## Answers, concurrency, enforcement and the demonstration (17-20)

### Task 17: Calls over uncommitted writes (P3-31, P5-10) (Opus)

**Pre-flight rulings applied:** F20 (`fetch_semantic_counts.sh`, the `notes` wrapper, P5-10 aligned with these five calls).

**Files:**
- Modify: `tests/interop/py_rc6_semantic_writes.py` and `py_rc6_semantic_record.py` (a scenario set whose sessions over transactions call `describe`, `query`, `list_entities`, `notes` and `catalog` after staging writes and before commit; `py_rc6_semantic_record.py` wraps seven methods today and gains a `notes` wrapper), `counts.json` (`pending_writes` pinned above 0), `tests/conformance/fetch_semantic_counts.sh` (its pin "0 pending_writes" updated to the recorded count), `tests/interop/rc6_semantic_replay.sh` (replays them over protoBaseST transactions), `docs/not-done.md` (the section emptied, its marker table kept with total 0 held out).

**Steps:**
- [ ] **Step 1: Record** the scenarios. Run the replay. Expected: FAIL, listing each call not answered.
- [ ] **Step 2: Fix** each difference in its owner (Tasks 6-15's code). Run. Expected: PASS with `pending_writes` equal to the pinned count and 0 held out. Commit `Task 17: queries over uncommitted writes answered with rc6's results`.

### Task 18: The semantic concurrency experiment and its history verifier (Opus)

**Files:**
- Create: `tests/unit/semantic_history_verifier.st`, `tests/support/semantic_serial_model.st`.

**Steps:**
- [ ] **Step 1: Port** the 22 rows of `test_semantic_history_verifier.py` (the verifier, its reconciliation and harness; a planted violation and an aggregate mismatch are found; a clean history passes). Run. Expected: FAIL.
- [ ] **Step 2: Implement** the verifier and run the experiment over every enabled write, in group and cluster modes, seeded. Expected: PASS, the planted cases red. Commit `Task 18: the semantic history verifier`.

### Task 19: The refusal table audited, the crossed refusal run (Opus)

**Pre-flight rulings applied:** F1/F2 (the audit covers operation, (operation, kind) and feature keys), F21 (texts of keys left refused), F22 (the independent pin).

**Files:**
- Create: `tests/interop/semantic_refusals_crossed.sh`, `tests/interop/py_rc6_refusal_cases.py`.
- Modify: `src/protobase/semgate.st` (final state), `tests/unit/semantic_write_gate.st` (still pinned against the independent list, F22), `docs/deviations.md`.

**Steps:**
- [ ] **Step 1: List** every rc6 refusal of the phase's write paths (each `raise` in the files of "What the reference says" reachable from an S5-W operation) with its path:line, and map each to the protoBaseST test that pins it. An unmapped refusal is a finding fixed in its owner.
- [ ] **Step 2: Run** `semantic_refusals_crossed.sh` (Review Focus 1): each refusal case of the recorded set, by protoBaseST, same class and text (through `rc6_refusal_texts.tsv`) and the dump unchanged. Expected: PASS.
- [ ] **Step 3:** Every key of the gate table (operation, (operation, kind) and feature keys) is `#enabled`, or `#refused` with a `deviations.md` entry and a maintainer-facing reason; a key left refused at release gets a refusal text that gives that reason and points to `deviations.md` instead of naming a task (F21). Commit `Task 19: every semantic write enforces what rc6 enforces, or refuses`.

### Task 20: The G6 demonstration, end to end (Opus) **[after Task 3 Step 2]**

**Pre-flight rulings applied:** F26 (the only prerequisite is Task 3 Step 2 recorded); F18 (wherever the demo shows a version's type, it asks `aSession typeOf: aVersion`).

**Files:**
- Create: `examples/model/g6_demo.sh`, `examples/model/g6_demo.st`, `examples/model/g6_python_reads_back.py`, `examples/model/G6.md` (the talk script, usable as is).

**Interfaces:**
- `g6_demo.sh`: (1) `build_erp.py` writes the ERP database under rc6; (2) `g6_demo.st` opens it, describes `erp.Person` and one more type, answers two recorded queries, then in an attributed transaction proposes a data type and a data extension, in a second attributed transaction accepts both, creates three records of the new type and queries them; (3) `g6_python_reads_back.py` opens the same directory with no new code, describes the new type, answers the same queries, and prints both answer sets; (4) `compare_semantic.py --strict` of protoBaseST's and Python's answers and `_verify_space.sh`. Each program asserts what it prints.

**Steps:**
- [ ] **Step 1: Write** the scripts, red against a stub. Run. Expected: FAIL at the first write.
- [ ] **Step 2: Run** on the finished code. Expected: PASS, every answer identical, verifier identical. Commit `Task 20: the G6 demonstration runs end to end`.

## Closing the phase (21-24)

### Task 21: The documentation and the model track, final (Sonnet; Opus review)

**Pre-flight rulings applied:** G7 accepted, so Step 1 is a no-op, stated in the report; F20 (`docs/concepts/README.md` and its phrasing in the grep).

**Steps:**
- [ ] **Step 1:** G7 accepted S5-W as drafted, so no rename is owed; state it in the task report. (Had G7 changed it: rename mechanically across `src/`, `tests/`, `examples/`, `docs/`, one commit, the rename table in the body.)
- [ ] **Step 2:** Remove the pending guards of M7, M8, M9, M10 and M12; their programs run under `examples/model/run_with_erp_database.sh` and, where a chapter builds its own database from Smalltalk, without Python (`not-done.md` "Running the programs needs Python" narrowed). Run `tests/docs/*` and the chapters' programs. Expected: PASS, no pending sample left in those chapters.
- [ ] **Step 3: Grep** `grep -rn -i "phase 5\|0\.7\.0\|waits for phase 5\|waits for writing\|writing a semantic record\|read only, never written\|never written" docs README.md examples src --include=*.md --include=*.st --include=*.sh --include=*.py`; classify each hit (changed, or history kept with a reason). Update `reference.md`, `deviations.md`, `not-done.md`, `docs/concepts/README.md` (the map row "installing a module waits for writing", F20), the tutorial README, README. Commit `docs: the write side of the model`.

### Task 22: Learner review of M7, M8, M9, M10 and M12 (Sonnet)

As P3-47 and phase 4's Task 23: the two personas of spec 7.1, each reporting what they could not follow, the terms needed before taught, and what they could do at the end. Acceptance: both can say why a type declared as data is not a Smalltalk class (spec 7.3) and what an accepted statement changes that a proposal does not. Findings fixed or answered in the text. File `docs/tutorial/model/reviews/2026-12-phase5.md`, with a P5 row. Commit `docs: learner review of the write-side chapters`.

### Task 23: Phase 5 verification (Opus)

**Pre-flight rulings applied:** F16 (`precondition_rules.sh` in Step 1), F20 (`bench/semantic_write.st` is in the File Structure).

**Steps:**
- [ ] **Step 1: Strict checks:** `PHASE5_FINAL=1` over the seven checklists; `tests/conformance/precondition_rules.sh` with 0 phase-5 rows (`R22.semantic`, `R37` ported; spec 6 phase 5, acceptance item 1); the closed phases' checklists in their final modes. Expected: PASS, only `phase-6`/`phase-7` rows deferred (P5-8, stated in the commit body); `semantic_write_gate.st` PASS with the final table.
- [ ] **Step 2: The suite in slices** (`tests/unit`, `tests/conformance`, `tests/interop`, `examples`), each in the background with its log under `$WORK/scratch/task-23/`. Expected: 0 failed; totals and skips recorded.
- [ ] **Step 3: The acceptance list** (spec phase 5): the checklists at 0 phase-5 rows; `st_semantic_to_py.sh` over every space a Smalltalk test or program wrote (identical answers, verifier identical); Task 17's replay with `pending_writes` above 0 and 0 held out; `g6_demo.sh`; M7-M10 and M12 programs (P5-11); the concurrency scenarios and the 31 cases of phase 4 still passing in both roles; the timer audit `tests/run_tests.sh --audit tests/audit` serially.
- [ ] **Step 4: Measure** `bench/run_semantic_read.sh` (unchanged reads) and a new self-reporting `bench/semantic_write.st` (`perf stat -r 3`, serial, idle machine); figures recorded as indicative, no speed claim. Commit `Phase 5 of the rc6 parity programme verified`.

### Task 24: Release 0.7.0 (Sonnet; spec section 9)

As the 0.6.0 release task: `CHANGELOG.md` `## Unreleased` becomes `## 0.7.0 (<date>)` with a lead paragraph ("semantic writes"), "Changed (incompatible)" (the lifted refusals; any P5 removal), "Requirements" (the floor actually probed; the rc6 venv); version strings `0.6.0` -> `0.7.0` in `floor.st` and its tests and every current-state mention (grep, classified); `not-done.md`, `deviations.md` and the tutorial README current as of 0.7.0. Run the floor tests and `tests/docs/*`. Expected: PASS. Commit `Release 0.7.0: the registry and the semantic layer, write side`. Do not tag or merge: the controller does, with the maintainer.

---

## Out of scope (and where it goes)

- **Phase 6:** the agent operations beyond the step-6 subset (`propose` from the agent interface writes statements through Task 13's path; its screening and MCP are phase 6); chapter M11; `verified_queries` as an agent operation.
- **Phase 7:** `RepeatedKeysDictionary` writes (A9), IANA conversion (A10), `rebuilt()` (A11), the verifier command (A14), bench (b) (P4-15).
- **Not planned:** a runtime class per data type (D110 approach A) unless G1 chooses it; relationship types as data and `validity` on a data type (rc6 refuses both); evaluating Python computed values (NG5, P3-4).

## Self-review (2026-12-26)

- **Spec phase 5, item by item:**

  | Item | Tasks |
  |---|---|
  | installs' adoption (committing, committed, rebind) | 7 |
  | add-if-absent merges of `__currentModules` and `__catalog` | 7 |
  | the semantic catalog root | 8 |
  | preconditions on catalog roots | 7, 8 |
  | session writes with every structural constraint and invariant | 8 (`check_installed`), 9, 10, 11, 16 (F1) |
  | rule levels, audits and commit reports | 12 |
  | statements, proposals, acceptance, definitions, attribution | 6 (attribution), 13 |
  | declared migrations and perennial names | 15 |
  | valid time, relationship identity, lineage | 10 |
  | D110 from Smalltalk, designed and reviewed at the start | design file, 3, 14 |
  | the refusal until enforcement is equal | 6 (table), every write task, 19 |

- **Acceptance:** checklist with 0 phase-5 rows: 1, 23; Smalltalk-written databases open in Python with identical answers and pass the verifier: 2 (harness), every write task, 23; P3-31's queries: 17; G6: 20; M7 to M12: 4, 21, 23 (P5-11 for M11).
- **Spec 7.6** drafts first: Task 4. **7.7:** Task 22. **8:** vectors (5), recorded answers (2, 17), checklists (1, 23). **9:** Task 24.
- **Names across tasks:** `PBSemanticWriteGate check:in:for:`/`check:kind:in:`/`table` (6, 7-19); `PBAttribution agent:`/`fields:` (5, 6, 13, 15, 20); `PBInstallPlan`, `PBRegistryMerge` (7, 8); `PBSpaceRegistries committing:names:`/`committed:recorded:published:`/`rebind:names:registry:key:origin:` (7); `PBSemanticCommit prepareInstall:`/`mergeCatalogUnderRoot:with:` (8, extended by 13)/`stampStatements:version:attribution:` (13); `PBEntityWriter` (9, 10, 14); `PBConstraints checkCommit:` (11; extended by 12; 9, 10, 16 add the checks it composes); `PBIntentContext` (11); `PBRules` (12); `PBEntityType`, `typeNamed:`, `typeOf:` (4, 14, 20); `st_semantic_to_py.sh`, `py_recompose_catalog.py` (2, then everywhere).
- **Review Focus:** 1 in 19 and every write task; 2 in 5, 8, 13; 3 in 6, 8, 11, 13; 4 in 6, 7, 9, 11, 12, 13, 15, 18 (F24); 5 in 8, 13.
- **Proportion.** Signatures, test names and the rc6 lines to port; bodies left to the implementer. The rows themselves are in the checklists, routed by Task 1.

## Open questions for the maintainer (asked at Task 3)

- **G1.** D110: types as values with one record representation (approach B), not a runtime class per data type? Recommended: B.
- **G2.** The name: `proposeType:...` or rc6's `declareType:...`? Recommended: `proposeType:`.
- **G3.** Record the departure from the handoff's "build its record class" as a deviation; also send `proto_db` a note? Recommended: deviation yes, note optional.
- **G4.** Give stored records read outside a session (object views) their implicit parents in 0.7.0, or keep it in `not-done.md`? Recommended: give them, from the verified catalog.
- **G5.** Code agreement: "a type a loadable Smalltalk module declares, or a class in `PBTypeRegistry`" as protoBaseST's reading of "a class the code registers"? Recommended: yes.
- **G6.** File no protoST request now (B needs none)? Recommended: none; probes kept as the reproduction if A is wanted later.
- **G7.** The write spelling S5-W as drafted? Recommended: yes.
- **G8.** The intent effect API: a `PBIntentContext` passed to the intent block (replacing the S1-D sample's placeholder), or effects through the view? Recommended: the context, as rc6's `intent_context()`.
- **G9.** Spec line 399 "Chapters M7 to M12 run": read as M7-M10 and M12, M11 staying in phase 6? Recommended: yes (P5-11).
- **G10.** If rc6's ids cannot be seeded (Task 2), is the id-mapped comparison of a Python run and a Smalltalk run of one scenario acceptable, beside the byte-identical verifier dumps of each space? Recommended: yes.
- **G11.** The acceptance policy as a Smalltalk block set once per space (`acceptPolicy:`, write-once), run outside every lock? Recommended: yes.
