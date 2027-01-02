# Changelog

## Unreleased

### Values, not mutables (phases 1 to 3)

Fewer entries in protoCore's global mutable table per commit, with the same stored bytes and behaviour
([design](docs/superpowers/specs/2026-12-30-values-phase-1-3-design.md)). Entries are per task, newest first.

- **Task 13c fix round 3: shared cells hold values; the pointer, the handle and the registry are values** (V-35).
  Round 2 left the content of a schema's parts cell an ordinary map over a Dictionary: a reflective write planted an
  empty invariant list every session read, and another transaction committed a Customer with `credit_limit -5`.
  `_PBNameMap` is a value class over a `ValueMap` now, each update a whole new map, and a shared schema's parts are
  checked to be values before they are kept (the `migrationItems` part was an Array of `PBItemMap`s). `PBAtomPointer`
  (a rewritten offset made another transaction read another root), `PBMutableObject` and `PBUnresolvedRef` are value
  classes; `PBRegistry`, `PBChainLink` and `PBDefinition` too, the registry's fields value collections. Pinned by
  `shared_cells_values.st` (red at `4df113e`). Visible: a host subclass of `PBMutableObject` is a `valueSubclass:`;
  the `_set...:` initializers of these classes are gone. The bytes do not change. V-35 is corrected (it called the
  schema closed) and records the shared-cell ruling, `PBFileStorage` under the native-resource exception, and
  protoST's library values (`Decimal`, the calendar classes, `UUID`) that protoST 0.20.1 makes as ordinary objects.
  Measured on protoST 0.20.1: create 5298 to 5028, update 1190 to 1080, commit 14490 to 14184 and between 738 to
  648 entries per 10 commits (the 0.20.1 rows re-pinned; push-and-cache 25, trace-off 386.18).
- **Task 13c fix round 2: the canonical containers and the schema refuse a reflective write** (V-33, V-34, V-35).
  `PBFrozenList`, `PBTuple` and `PBFrozenDict` were ordinary objects over Arrays: `(aStoredTree instVarAt: 1)`
  answered the Array every session over a version reads, a swap of its slots ran, and another transaction committed
  a Customer with `credit_limit -5` that the stored invariant refuses. They are value classes now, over
  `ValueSequence`s, and so are a map's key index (`PBMapKeyIndex`, over a `ValueMap`) and its ids (`PBOrderKey`,
  `PBIdentityKey`). `PBSchema` is a value class: its fields are fixed at birth and its parts Atom, its one mutable
  cell, is born with each schema. Pinned by `frozen_values_reflection.st` (red at `f427549`) and
  `schema_parts_forms.st`. The bytes do not change (27 interop byte checks). Visible: a record state's values, an
  atom's slots and the values the atom cache keeps are `ValueSequence`s, not Arrays; the containers' fields are
  `_items`, `_keys`, `_values`, `_index`; `PBSchema basicNew` and `PBFrozenDict basicNew` are refused (a value class
  is made by its constructor). Measured on protoST 0.20.1: create 6109 to 5298, update 1320 to 1190, commit 15026
  to 14490 and between 765 to 738 entries per 10 commits (the 0.20.1 rows re-pinned). The setup backoff of
  `cluster_counted_set_faults.st` is seeded by the schedule.
- **Task 13c fix round 1: no mutable in the shared schema or in a pending model** (V-25, V-26, V-27, V-33). A
  transaction's pending model held its expression trees as the Arrays its declarations built, so a caller's
  `at:put:` into the tree `verifiedModelOf:` answered changed what the transaction enforced: a Customer that breaks
  an enforced invariant could be created and committed (`pending_model_invariant.st`). Its `value` and `ast` fields
  are now their stored form (`PBFrozenList`, `PBTuple`, `PBFrozenDict`), as a stored model's are, so the 13c
  entry's "a transaction's pending model" is a value down to its trees. `PBEndIndex` and `_PBElementMap` are value classes,
  and the schema's retirements, closed aliases and Task 11 parts are `ValueSequence`s and `ValueMap`s.
  `PBNotation jsonText:` and `PBCatalogRecord withFields:` read the model's value forms again (`jsonText:` of
  `module_set` is `["acme_sales","base"]`). Incompatible: `jsonText:` of a pending model's part holding an
  expression tree refuses the tree, as over a stored model; a reader of a pending tree gets a `PBFrozenList` (no
  `first`, no `at:put:`), not an Array. The BASE-vs-HEAD differential is in the suite
  (`schema_readers_differential.sh`, 15,230 answers, only the 8 expected printString lines differ).
  `cluster_counted_set_faults.st` retries its setup commit as its workers retry theirs (a slow build left it a
  definite `PBConflictError` on a loaded machine). Measured on protoST 0.20.1: create 6129 to 6109 and update 1330
  to 1320 mutable-table entries per 10 commits (the 0.20.1 rows re-pinned); commit, between, the pushes, the births
  and every site unchanged.
- **Ceilings re-keyed to protoST 0.20.1** (Task 13d, V-34). Same `src`: commit 15,036 to 15,026 entries per 10
  commits at about 30 customers (2,328.0 to 2,327.0 per commit) and 20,692 to 20,682 at about 210 (2,997.7 to
  2,996.7); push-and-cache and trace-off one entry fewer per call. 0.20.1's `NumericInterval` is born immutable,
  and a single-element range was a mutable on 0.20.0. The floor stays at 0.20.0; the 0.20.0 rows stay as history.
- **The verified catalog model is a value; protoST floor 0.20.0** (Task 13c, V-30 closed, V-33). The model every
  session over a key shares is frozen once verified: each map a `PBValueItemMap` (new, `itemmap.st`: a value class
  over a `ValueMap` that keeps its key order), each list a `ValueSequence`, at any depth. `PBSemanticStore
  verifiedModelOf:`, `freshVerifiedModelOf:`, `memoIn:key:verify:`, a transaction's pending model, the model in
  `verifiedEntries`, `PBSchema >> model`, `entities`, `element:name:`, `lookup:name:`, `intent:name:` and
  `PBEntityWriter >> model` answer it; a caller's write into what they answer signals `ModificationForbidden`, where
  it used to change what every later session read (`model_value_frozen.st`). Reads answer what they answered
  (a BASE-vs-HEAD differential of every model reader and schema question); `copy` answers a `PBItemMap` to change.
  Incompatible for a caller that wrote into the model (it must copy first) or compared a model part with `=` to a
  Dictionary or an Array (a value form is never `=` to them; reference.md says what a caller may do). The end-index
  parts (V-26) are `ValueSequence`s and their selectors are public under rc6's names, `PBSchema >> endIndexOf:end:`
  and `keyedEndsOf:attribute:role:` (the engine names `_endIndexOf:end:` and `_keyedEndsOf:attribute:role:` are
  gone); `PassingOperations` is a `ValueSet` (V-9). `PBCodec`'s canonical form and the statements' canonical form
  read a `ValueSequence` and a `PBValueItemMap` as the list and the map they stand for. The floor is protoST 0.20.0
  (README, Requirements): `PBFloor` probes the value collections and value classes.
- **Re-keyed to protoST 0.20.0** (Task 13b, V-32). The same engine code counts 2,329.0 entries per commit at about
  30 customers against 3,739.8 on 0.19.3, and 2,998.7 against 4,723.1 at about 210; pushes and births are unchanged.
  Ceilings are added under `protoST 0.20.0`, the 0.19.3 rows kept; `mutable_entries_sites.tsv` is now keyed by
  `protost --version` too. Two tests wrote into an `Association`, which is a value on 0.20.0
  (`registry_build.st`, `values_immutable.st`); they now write into the answered Array. The engine needed no change.
  Also fixed: three tests of phase 2 used the value of an `ensure:` (`ensure_values_held.sh`, P5-34).
  `mutable_entries_sites.sh` fails on a malformed site row, on a version without ceilings and on a site with no
  row for the installed version, where it used to skip such a row without a message.
- **Phase 2 review fixes** (fix wave). The selectors that answer or keep the space memo's kept `{ key. model.
  schema }` entry are engine selectors (`PBSemanticStore class >> _verifiedEntryOf:`, `_entryIn:key:verify:`,
  `PBSpaceRegistries >> _verifiedEntryAt:`, `_keepVerified:schema:at:`), and `verifiedEntries` answers copies, the
  keys included: a caller's `at:put:` on what a public selector answers no longer reaches a later session's schema.
  `PBSchema >> retiredBy`, which answered the retirements Dictionary of a schema shared across sessions, is now the
  engine selector `_retiredBy` (rc6's `Schema` keeps it private; V-31); refusal texts are unchanged
  (`schema_memo_private.st`). `PBSchema >> _elementsOf:` is renamed `_elementMapOf:`; `_operandsOf:at:` and the
  `migrations <type>` part keep nothing for a type the catalog does not describe; the writer's inbound check tests
  the owner's subtypes with an index loop; `PassingOperations` is computed again at every load of `semgate.st`
  (`semgate_reload.st`); `semantic_write_gate.st` skips honestly without the rc6 venv (`ok 19`, 61 checks not
  run); `concept_cycle_scope.st` pins a non-local return and an actor. V-30 records the verified model's maps that
  public selectors share since P3-18, to be closed with protoST 0.20.0 value collections; the plan gains the phase 3
  site `version-of-features` (Task 19a).
- **Phase 2 re-measured** (Task 13). The seeded end-to-end probe goes from 5,016.8 to 3,739.8 entries per commit at
  about 30 customers, and from 6,000.1 to 4,723.1 at about 210 (6,000.2 and 7,401.0 before phase 1). Pushes and the
  objects born per commit are unchanged, and the bytes, interop and semantic suites pass. The figures per site are
  in `docs/deviations.md`; V-29 says why several of them differ from the design's estimates.
- **The gate's answer as a constant, the concept cycle stack as a ScopedValue** (Task 12, sites M15 and M7).
  `PBSemanticWriteGate check:` answers a passing operation from a Set made when `semgate.st` loads, and walks the
  table for every other argument, so refusals are unchanged (V-9). `PBEntityConceptReader` has no `active` field: the
  keys being evaluated are an immutable Array bound to a class-variable `ScopedValue` for each evaluation's extent,
  shared by the readers of a thread as rc6's `ContextVar` is (V-10, V-28); no reachable read answers differently. The
  gate goes from 63 entries per call to 0 and a concept evaluation with its reader from 4 to 2; over the bench's 10
  commits create goes from 11011 to 10371 entries, update from 3060 to 2420 and commit from 23301 to 23291
  (`concept_cycle_scope.st`, `semantic_write_gate.st`).
- **The rules of a type computed once per schema** (Task 11, sites M13 (memo half), M21 and M22). A type's
  subtypes, maintained aggregates, single ends, enforced invariants, invariant operands and the keyed ends of its
  atom relationships are parts of the schema, read through engine selectors by the entity writer, `PBSchema >> is:a:`
  and the constraint checks (V-27); `checkTightened:touched:` selects only when the transaction has statements of its
  own. The subtypes and aggregates questions of a write go from 57 entries per call of the four to 0, the invariants,
  operands and keyed ends of a check from 105 to 0; over the bench's 10 commits create goes from 11841 to 11011
  entries, update from 4610 to 3060 and commit from 23411 to 23301. Answers and refusal texts are unchanged
  (`schema_rules_oracle.st`).
- **End indexes and keyed ends computed once per schema** (Task 10, sites M3 and M4). The end index of a many end
  (`PBEndIndex`, `PBSchema >> _endIndexOf:end:`) and the maintained-key ends a write re-keys (`PBSchema >>
  _keyedEndsOf:attribute:role:`) are parts of the schema, built at their first question, which
  `PBEntityWriter >> _endIndex:end:` and `_keyedEnds:attribute:role:` read; `PBEndIndex` holds only what the catalog
  declares and is not split (V-26). Both are engine selectors: they answer the shared part's own Arrays, which no
  public selector hands out (fix round 1). `PBSchema >> is:a:` is public (reference.md). The end index goes from 18
  entries per call to 0 and the keyed ends from 172 to 0; over the bench's 10 commits the create phase goes from
  13721 to 11841 entries and the update phase from 6130 to 4610. Answers and refusal texts are unchanged
  (`schema_ends_oracle.st`).
- **The element map per type** (Task 9, site M5). `PBSchema`'s element questions (`element:name:`,
  `currentName:name:`, `lookup:name:`, `checkNotRetired:name:where:`, `moved:name:`, and the members they walked)
  read one immutable `_PBElementMap` per type, a part of the schema built at the type's first question, instead of
  concatenating the type's attributes and roles and scanning them at every call. `element:name:` and
  `currentName:name:` go from 10 entries per call to 0; over the bench's 10 commits the create phase goes from 16671
  to 13721 entries and the update phase from 7940 to 6130. Answers and refusal texts are unchanged
  (`schema_elements_oracle.st`).
- **One schema per verified key, held by the session** (Task 8, sites M1 and M2). The space's verified memo keeps,
  beside each verified model, the `PBSchema` every session over that key reads (`PBSpaceRegistries
  keepVerified:schema:at:`, `schemaAt:`); a session keeps the space's entry and reads the shared schema
  (`PBSemanticSession >> _schema`, used by `PBEntityReader >> schema`) unless it stages an install, holds statements
  of its own, or reads a version without a key, which build afresh as before. `PBSchema` gains parts computed on
  first use and kept by compare-and-swap (`_part:ifAbsent:`): the stored migration items and each type's migrations
  (V-23). The session's `schema` field is removed; `migrated` and `migrationItems` stay for the sessions no shared
  schema answers (V-24). `PBConstraints checkCommit:`'s session reads the schema the transaction's first session
  built. Seeded bench totals over 10 commits: `2create` 17061 to 16671 (39 per commit), `4commit` 23851 to 23411 (44
  per commit); `3update` and the pushes (226) unchanged; the second session of a commit from 59 to 35 entries.
  A session with statements of its own, or over a version without a key, builds its schema from the model it
  holds, so a version read before its transaction ended still answers `respondsTo:` and `resolve:` after it (fix
  round 1, `tests/unit/schema_after_end.st`).
- **Phase 1 re-measured** (Task 7). Seeded bench, entries per commit: from 6,000.2 to 5,016.8 at 20 + 10 commits
  (about 30 customers) and from 7,401.0 to 6,000.1 at 200 + 10 (about 210); the pushes (22.6 and 31.1) and the births
  of protoBaseST's own objects are unchanged. The per-site table is in
  [deviations.md](docs/deviations.md#mutable-table-entries-per-commit); the sites outside their estimate are in
  decision V-22.
- **Phase 1 review fixes** (fix wave). `_PBFrame _byteAt:` refuses anything but an Integer from 0 to 255 with
  `PBValidationError` (engine private; no engine caller passes another value). V-22 now splits Task 2's 386.8 entries
  per commit into `writerTag:`'s own share (199.9) and the grammar rewrite reaching `checkOpaqueName:` (186.9). The
  maintainer report is in [deviations.md](docs/deviations.md#maintainer-report-values-not-mutables).
- **Trace events are built only when tracing; a cheaper delta plan** (Task 6, sites T13 and P1). `PBObjectSpace >>
  isTracingCommits` is asked before every commit-trace event is built, so a commit with the trace off makes no event
  and does not ask `PBRootHeld isHeld`; with it on, the events are the same. `PBDeltaPlan` is still built in the
  pre-pass (V-4): its ranks are one SmallInteger each, its kind tables Sets made at load, and the maps a log does not
  use one shared empty map (V-21). From 108 to 75 entries per plan of a 12-unit log, and from 737.18 to 722.18 per
  commit with the trace off; seeded bench `4commit` total over 10 commits: 24071 to 23851 (22 entries per commit); the
  other phases and the pushes (226) are unchanged.
- **The push facts stay in the save** (Task 5, sites S17 and S3). A save pushes through the storage-internal
  `_pushAtom:saving:state:`, which appends the record, publishes the atom's place (`PBAtom >> _publishPlaceAt:in:`)
  and, for the save that won, inserts the record into the atom cache (`_cacheSaved:state:at:tag:size:`, formerly
  `_pbSaved:state:at:`) with the pointer, tag and size it holds; `pushAtom:` keeps its contract and runs through it.
  Only a SpaceRoot's push is kept for `replaceRoot:` (`lastRootPush`, V-5, V-20). A storage subclass that counts,
  traces or gates writes overrides `_pushAtom:saving:state:` (the test storages and the births probe moved to it).
  S3 needs no change: the save and root-build path already builds one state per saved atom (V-19). From 41.00 to
  40.00 entries per save of a fresh one-field atom; seeded bench `4commit` total over 10 commits: 24287 to 24071 (21.6
  entries per commit); the other phases and the pushes (226) are unchanged.
- **The record header is built by ByteArray concatenation** (Task 4, site S13). `PBRecordHeader
  encodeKind:payload:` and `PBRootRecord >> encode` write their u32 fields with the new `_PBFrame u32le:`, over one
  table of the 256 one-byte ByteArrays that `_PBOidPool` also reads; `_PBFrame u32:on:` is removed (V-18). Same
  bytes and same refusals. From 10.00 entries per record on a 300-byte payload to 0. Seeded bench `4commit` total
  over 10 commits: 26587 to 24287 (230 entries per commit); the other phases and the pushes (226) are unchanged.
- **The format features of a record come from tables made at load** (Task 3, site S12). `PBAtomEnvelope >>
  formatVersion` draws them from one of 16 sorted Arrays made when the module loads (V-17). The public
  `PBFormat featuresOfTag:state:hasParents:`, `featuresOf:` and `PBAtomEnvelope >> features` answer a copy, equal to
  the previous answer and the caller's own. On the writer's path: no handler, no `Set`, no sort, no capturing block,
  from 13.80 entries per call on the site's five inputs to 0. Seeded bench `4commit` total over 10 commits: 29817
  to 26587 (323 entries per commit); the other phases and the pushes (226) are unchanged.
- **The writer tag is checked without an exception handler** (Task 2, site S10). `PBTypeRegistry writerTag:` and
  `nameOfTag:` share the new `nameOfTagOrNil:`, and `isValidName:` is one scan (V-16). A valid tag costs no entry,
  down from 4.50 entries per call on the site's mix of a built-in alias and an application name. The refusal texts are
  unchanged. Seeded bench totals over 10 commits: `2create` 17894 to 17061, `3update` 8010 to 7940, `4commit` 32782
  to 29817 (about 387 entries removed per commit in all); pushes unchanged (226).
- **The seeded count harness and its ceilings** (Task 1). `bench/run_mutable_entries.sh` counts the entries per
  phase and the pushes of the bench transaction with seeded oids; `tests/unit/mutable_entries.sh` and
  `tests/unit/mutable_entries_sites.sh` assert ceilings on them. The baseline is in
  [deviations.md](docs/deviations.md#mutable-table-entries-per-commit), the decisions V-1 to V-15 in
  [decisions.md](docs/decisions.md#7-values-not-mutables).

### Phase 5: semantic writes

Phase 5 of the [rc6 parity programme](docs/superpowers/specs/2026-12-18-rc6-parity-design.md): semantic writes,
towards 0.7.0. Entries are per task, newest first.

#### Documentation

- **Learner review of the write-side chapters** (phase 5, Task 22; decision P5-48). Two subagent personas read M7,
  M8, M9, M10 and M12; their reports and the disposition of every finding are in
  `docs/tutorial/model/reviews/2026-12-phase5.md`. The chapters now show the database setup, the shipped
  declarations they rely on, the table of statement kinds, and define entity version, handle and the other terms the
  readers missed.
- **The documentation and the model track describe the write side** (phase 5, Task 21). No page says that writing
  the model is pending: the README, the reference, the deviations, the not-done list, the concept guide, the
  tutorial index, the model track's chapters (M7, M8, M9, M10 and M12 among them), its glossary, the example
  headers and stale comments in `src` (comments only). "Running the programs needs Python" is narrowed to M0 to M6
  and M8's examples 1 to 3 and exercises; the programs that write the model build their own databases. The S5-W
  spelling was accepted as drafted (G7), so nothing is renamed.

#### Fixed

- **The phase-final fix wave** (phase 5, final review F1 to F13 and the deferred ledger items; report in the phase
  workspace). Entries per finding:
  - F1: the write cost that grew with the database was traced (report `f1-runtime-report.md` in the phase
    workspace): a commit's storage work grows with the logarithm of the extent, as rc6's, and the rest is allocation
    that slows down with what a long process has allocated, reproduced in pure protoST (suspected in protoCore's
    collector; not changed here). `tests/unit/commit_work_log_growth.st` counts the atoms a commit pushes at 100 to
    6400 cells and pins the logarithmic shape. `bench/semantic_write.st` counts the writes from what they answer
    (it assumed one create and one update per transaction). The docs no longer say that the work scales with the
    extent. The pure protoST reproduction is `bench/runtime_alloc_slowdown.st` (with
    `bench/run_runtime_alloc_slowdown.sh` and a control), to be reported to the protoCore and protoST maintainers;
    the docs no longer say it was filed (re-review R1). They state the measurements, the unproven reading (the sweep
    following the heap's high-water mark, and the retiring of the global mutable table's entries of objects written
    once) and the step that would confirm it (a `PROTOCORE_GC_INSTRUMENT` build), and propose no protoCore change. rc6's pushes are counted for the same workload
    (`tests/interop/py_rc6_commit_work.py`): the same atoms per commit at every size, which the test now checks (R2).
  - F8: the attribution a transaction is given keeps the caller's order, as rc6's `dict(attribution)` does: an Array
    or OrderedCollection of Associations, a `PBItemMap` or a `PBFrozenDict` (a Dictionary and a `PBAttribution`
    keep the order agent, on_behalf_of, activity, source). The order is written into the map `attribution` of every
    stamped statement; `PBTransaction class >> checkedAttribution:` answered the canonical order, so those bytes
    differed from rc6's. Test: `tests/unit/attribution_order_to_py.st`, whose crossed half has rc6 compare each
    stored Statement record byte for byte with the record it builds for the same caller's attribution
    (`tests/interop/py_rc6_attribution_order.py`).
  - F11: the pending model a transaction's catalog reads is composed from the install and statement states it is
    kept for (`PBSemanticStore _composePendingModelOf:transaction:installs:statements:`; the modules listed and the
    registry from those installs, `PBTransaction >> _installedNamesIn:` and the new `_registryFor:`), never from a
    second read of them. Test: `tests/unit/pending_model_keyed_state.st`.
  - F5: a backfill batch is about 25 % faster and the completing batch about a third (1000 records, batches of 100:
    1.0 s to 0.75 s a batch, 11.8 s to 7.8 s at completion). The session keeps the migrations of a type per model
    and pending statement state, as rc6's `session._migrated` does (`PBSemanticSession >> _migrationsOf:model:`): they
    were computed, a C3 linearization, for every record a batch or a read converted, and in a transaction with
    statements of its own every stored statement was decoded again each time. The completion no longer sorts every
    cell name a second time, and `PBTransaction >> mutableNames` (and `rootNames`) answer the dictionary's key order
    without a sort when no write adds or removes a name. The remaining cost and its causes are in `docs/deviations.md`
    (Migrations). Test: `tests/unit/backfill_work_counted.st` (counts, red on ad2828f); `valid_time_read.st` pins the
    session's third kept value (decision P3-50). The memo is swapped from the memo the call read, retried on a lost
    swap, so a concurrent reader's entry is never dropped (re-review R3; `tests/unit/migration_memo_swap.st`, red on
    the re-read swap).
  - F13: a kept checklist reason that still said "the installing half is phase 5's" (`registry_checklist.tsv`) now
    says why that half has nothing to invalidate either.
  - F3: seven cluster-kit tests whose assertions are about results run on the held node clock
    (`CommitKit heldClockOptions`): `cluster_round_abandon.st`, `cluster_coordinator_public.st`,
    `cluster_preconditions.st`, `linked_collections.st`, `purity_under_root.st`, `registry_install_concurrency.st` (now
    `_install_concurrency.st`) and `idx_merge_extractor.st` (c). The others keep the real clock, each for a recorded
    reason (a lease that must end, a restart, or an assertion about a permission's end); the audit is in the fix-wave
    report.
  - F6: the spaces of the model programs that declare their modules inside the program (m07_1, m07_x, m08_4) are
    answered on both sides. `_st_rc6_semantic_replay.st` takes extra module files (a fourth argument;
    `st_semantic_to_py.sh` passes `$ST_EXTRA_MODULES`), and `tests/interop/model_modules/` ships the Smalltalk
    declarations copied from the programs and their Python translations. New test:
    `tests/interop/model_program_spaces.sh` (the copies checked against the programs, the three programs run, and
    `st_semantic_to_py.sh --written` over each space: 3 checks, 0 failed). The census over all 17 model spaces now
    passes all three checks for each.
  - F9: a bare `commit` whose semantic checks were left by an exit other than an `Error` (an `Exception` that is not
    an `Error`, a process terminated while they ran) kept the transaction active with the commit's `#ending` claim,
    so every later call, `abort` included, was refused; `_checkSemanticCommit` now aborts it on every unfinished
    exit (`ifCurtailed:`). Test: `tests/unit/commit_curtailed_check.st`.
  - F2: the write gate's rows carry a reason in place of a task number: `{ key. state. rc6 check. reason }`, the
    reason nil for an enabled key; a key left refused needs its reason in `PBSemanticWriteGate refusalReasons`.
    `PBNotSupportedError semanticGateText: aCheck task: aTaskOrReason` becomes `semanticGateText: aCheck reason:
    aReason` (the "until phase 5, Task N" text is gone), `taskOfKind:` and the dead `PBStatements
    _laterTask:check:` are removed, and the test seam `table: aTable refusing: keysOrNil reason: aString` is added.
    Comments that said enabled checks were refused by the gate now describe what the writers check.
  - F7: the dead entry points `PBEntityWriter >> linkLineage:to:` (rc6 reaches `link_lineage` only through
    `supersede`), `PBMigrations class >> familyCells:prefixes:` and `PBFormat class >> segmentVersionFor:` are
    removed; `PBSemanticCommit class >> mergeCatalogUnderRoot:with:names:` is inlined into its one caller, so the
    four-argument form is the one under-root entry point.
  - F10: a method comment of `transactions.st` sits above its own method again.
  - Ledger (Task 5 review): `PBFormat featuresOf:` and the writer answered "has parents" by two predicates, so a
    record whose parents are an empty tuple was counted at format 5 while its save wrote no parents; both read
    `PBAtom >> _savesParents` now. Test: `tests/unit/format_parents_feature.st`.
  - Ledger (the deferred items the final review's triage marks P, P* or Partly; one row per item in the fix-wave
    report): a write's fields that name an attribute twice are refused with rc6's text, and a snapshot session's
    `proposeMigration:` as read-only (`tests/unit/write_fields_pairs.st`); a commit reads the semantic notes root
    through `PBEntityReader notesValue:`, refusing a root that is not a map with rc6's text
    (`tests/unit/notes_value_check.st`); `checkInvariants:` filters the enforced constraints itself
    (`PBConstraints isEnforced:of:`); a space memoizes its fallback snapshots per published pointer; an install
    meeting only the commit's `#ending` claim is refused (`registry_install.st`); `PBFamilyNames` refuses a second
    initialization; `_valuesEqual:` catches only the two refusals it means; `PBObjectSpace >> _prepassRecordFor:` is
    the pre-pass's own seam, so the stale-pre-pass mode stales only that read, as rc6's patch does.
    `EntityCases differences:from:` compares in order, and `unorderedDifferences:from:` serves the cases whose rc6
    order is a hash order. New crossed cases: two concurrency cases (`entity_write_cases.json`), two renamed-alias
    refusals (`migration_cases.json`, 172 cases), a complete tighten read before its commit (`uml_cases.json`, 89
    cases); the refusal set holds 771 refusals in 411 cases and records the kind, status and subject of the
    statements a refusal leaves pending. The pending cases' text, the refusal map's count of rows reached by a probe
    step, the gate test's rc6-derived Task 15 texts, `fetch_semantic_counts.sh`'s pin of `pending_writes_held_out`,
    and the pins of `refusal_audit_cases.json` are new. `_semantic_serial_model.st` is `_credit_experiment.st`, the
    file's content; `pending_calls_{group,cluster}.st` are retired (the replays are the one run per mode). Docs:
    decisions P5-26, P5-41, P5-42, P5-43, P5-44, P5-45 and P5-46, not-done.md, reference.md, the glossary, G6.md and
    the M2, M7, M9, M10 and M12 tutorial chapters corrected where they had drifted. `statement_stamping.st` takes
    the stamps it expects from rc6's own commits of the same writes (`tests/interop/py_rc6_statement_stamp_writes.py`).
    `st_semantic_to_py_selftest.sh` runs its changed recording both against the recording's pin, which refuses it,
    and with the pin left out (`ST_SEMANTIC_PINS`), so that check 2 still catches the changed answer.
  - F4: every test file that ran over about 250 s alone is split, `RUN_TIMEOUT` unchanged (600 s). Alone, in runner
    mode, on 0.19.3: `concept_audit_write.st` 306 s, now 134 s and `concept_audit_write_2.st` 167 s;
    `serializability.st` 279 s, now 94 s and `serializability_delta.st` 166 s; `migrations_write.st` 282 s, now 151 s
    and `migrations_write_2.st` 134 s; `promotion_write.st` 263 s, now 158 s and `promotion_write_2.st` 94 s;
    `registry_install_concurrency.st` 276 s, now 136 s (standalone and group) and
    `registry_install_concurrency_cluster.st` 87 s, both over the rows of `_install_concurrency.st`; `backfill.st`
    269 s, now 187 s and `backfill_notes.st` 70 s; the refusal crossing runs in 20 parts (part 1: 162 s). The five
    `rc6_semantic_replay_part*.sh` take 179, 184, 204, 197 and 195 s. The checklist rows follow their checks.
  - Closing round, the Task 19 audit's open sub-items (re-review R5): the read premise is probed in part
    (`read_selectors` in `tests/interop/py_rc6_refusal_probes.py`: no engine function reads a value it holds as a
    `Version` through `__getattr__` or `__getitem__`); `types_stay` reads the composers' key removals structurally
    instead of filtering their text by words (the one function that removes keys pops only fields of the elements
    `_targets` answers); `EwChainDirectory` keeps its hook in the directory instance, no class variable, and refuses
    a lookup that runs it under the space root; `tests/unit/cluster_kept_permit.st` checks each of rc6's three tests
    of the kept-permission wait on its own (EXPECT ok 5), one of them rc6's `transactions.py:1852` sentence up to its
    reason.
  - Closing round, the remaining ledger rows (re-review R7): the seeded cases of Tasks 11 to 16 and Task 16's file
    case run under cluster commits, over the directory rc6 wrote and with the whole cluster restarted for the file
    case (`seeded_modes_cluster.st`, `seeded_modes_cluster_erp_1.st`, `seeded_modes_cluster_erp_2.st`; ledger
    lines 205 and 254); a data type of one name declared by two databases is pinned against rc6 in both orders
    (`same_name_data_types.st`, `tests/interop/py_rc6_same_name_data_types.py`; ledger line 244); an exception
    accept and an audit of its rule, and an audited rule level and a concurrent update, are crossed in both commit
    orders in the three modes (`rules_commit_orders.st`, group `task12_commit_orders`; ledger lines 308 and 311).
    The refusal set holds 772 refusals in 412 cases (the conflict of the audited level committed first).

- **Two cluster tests hung under machine load** (phase 5, Task 23; decision P5-49). Test code only, no change under
  `src/`. (a) `CommitKit heldClockOptions` (`tests/unit/_cluster_commit.st`), the held node clock of the cluster-mode
  case suites: an acquisition attempt is closed by its timer in real time, so one whose grants came later than
  requestTimeout was a lost round, and its back-off, judged on the held clock, never ended; the options now set the
  back-off to (0, 0), and `tests/unit/cluster_held_clock_lost_round.st` holds a node's grants until its round is lost
  and shows it retried. `cluster_held_clock.st` (1) no longer uses a 10 ms requestTimeout: its builds are delayed past
  the whole lease by the round's seam instead. (b) `tests/unit/cluster_kept_permit.st` set its done gate as soon as the
  previous commit's `run:` answered, before that commit's done had been sent, and the gate could catch it; it now waits
  until the owner retired every permission it issued.
- **`semantic_task11_group_mode.st` outgrew the runner's 600 s** (phase 5, Task 23). Run alone on a loaded machine
  it timed out on protoST 0.19.3 and on 0.19.0 alike, without hanging: its six case groups are now two files of three,
  `semantic_task11_group_mode_a.st` and `semantic_task11_group_mode_b.st` (250 s and 232 s at a load of 7), as the
  cluster mode already was.

- **A stored key value holding an atom counted as unchanged** (phase 5, Task 19 fix round 1; decision P5-46).
  `PBConstraints same:as:` compared exact tokens, which give every atom one token, so two tuples of different atoms
  compared the same and a check that an unchanged value skips was skipped; it now counts a value holding an atom as
  changed, as rc6's `_same` does (`_no_atom`, `constraints.py:685-699`). `tests/unit/constraints_same_atoms.st`.
- **A migration proposed as a value was refused with the catalog's text** (phase 5, Task 19; decision P5-46).
  `propose:about:value:...` of the kind `migration` with a map refused through `PBCatalogModel checkMigrationItem:`
  ("Invalid catalog model at migration: a Migration is a dict of its fields, not a FrozenDict"); it is now refused as
  rc6 refuses it (`statements.py:552`): "Invalid statement: the value of a 'migration' statement is a migration
  (declare it with declare_migration), not {...}".
- **Notes of a record of a retired type raised `doesNotUnderstand: copyAfterLast:`** (phase 5, Task 17; decision
  P5-44). `PBEntityReader >> notes:` names the type a cell's record holds when the semantic catalog no longer lists
  it, and took its last dotted segment with a selector protoST's String lacks. It now refuses with
  `PBValidationError`, as rc6 raises `ProtoValidationError` (`_invalid`, entities.py): "notes('<cell>'): the cell '<cell>' holds no entity of the semantic catalog
  (Bin)".
- **A value returned through `ensure:` could be freed by a collection** (phase 5, Task 10; decision P5-34). protoST
  0.19.0's `ensure:` does not keep its receiver block's value reachable while the cleanup runs, so a collection
  during the cleanup could free it: `run:` and `newTransactionDo:` could answer a freed object when the commit
  collected (a version whose entity was nil, an Array where a version was expected, or a crash). Every such value
  in `src` and the tests is now held in a temporary assigned inside the protected block, and
  `tests/unit/ensure_values_held.sh` keeps it so, also for an ensure: that is the last statement of a block whose
  answer is used, including through `during:` (`ScopedValue value:during:`, `PBRootHeld during:`), `ifCurtailed:`
  and an enclosing `ensure:`. No API changes.
- **A create refused by another thread could still have created its entity** (phase 5, Task 10; decision P5-35).
  `create:with:` read the new entity's version after its operation, as a second call, which another thread's
  operation could refuse; a caller that retried the refused call created the entity twice. The version is read
  inside the operation (`PBEntityWriter >> createVersion:given:`).

#### Changed

- **The protoST floor is 0.19.3** (phase 5, fix wave F12; decision P5-50). protoST 0.19.1 runs an `ensure:` cleanup
  that returns or raises after a normal exit once (it ran twice; protoBaseST commits in `ensure:` blocks), pins the
  value of an `ensure:`'s receiver block, and makes `JSON parse:` answer correctly rounded `Float`s. The floor check
  gains the probes `PBFloor class >> ensureRunsOnce` and `jsonFloatsRounded` (no signal, no file; the JSON probe
  imports the json module where it reads with it, no class variable holds it: re-review R4); on 0.19.0 the
  import refuses with both. The requirement reads "protoBaseST 0.7.0 requires protoST 0.19.3 or later (protoIO
  0.8.0)". P5-34's held-value pattern and its check stay. New test: `tests/unit/floor_refuses_without_ensure_once.st`.
  README, tutorials, examples and test comments state 0.19.3.

- **The write gate is its table alone; the refusal audit and the crossed refusal run** (phase 5, Task 19; decision
  P5-46). `PBSemanticWriteGate featuresReachedBy:in:for:` and `checkFeature:` are removed (every key is enabled
  since Task 16); `check:in:for:` becomes `check:` and `check:kind:in:` becomes `check:kind:` (with `check:table:`
  and `check:kind:table:` for test copies). `tests/interop/rc6_refusal_map.tsv` maps every rc6 raise a semantic write
  reaches (586, none open since fix round 1, docs/not-done.md), checked by `rc6_refusal_map.sh` against the tag: a
  probe per unreachable row and per shadowing premise (`py_rc6_refusal_probes.py`), the read selectors cut from the call graph
  (`rc6_read_selectors.txt`), and a committed capture of rc6's suite (`tests/fixtures/rc6_suite_capture.tsv`,
  `record_rc6_suite_capture.sh`, pinned by count and SHA-256) for the ported and shadowed rows;
  `semantic_refusals_crossed_part<n>.sh` crosses the 765 recorded rc6 refusals of the phase's write cases (`tests/fixtures/refusal_cases.json`): the same
  class and text, nothing written. Fix round 1 settled the last 31 rows: 16 new crossed cases (driver ops
  `other-writer-install` and `arm-chain`, a second writer over the same directory; fixture modules `ew_self`, `ew_code`,
  `ew_cyc_x`/`ew_cyc_y`, `ew_chain_<k>` and `t19_lc_grade_key` on both sides), seven grouped premise probes, and the port
  of rc6 `test_kept_permit_window.py` (`tests/unit/cluster_kept_permit.st`, a `doneGate` on the commit seam).
- **Queries over uncommitted writes answered with rc6's results** (phase 5, Task 17; decisions P3-31, P5-10,
  P5-44). The rc6 semantic corpus gains a group `pending`: 10 crossed cases
  (`tests/fixtures/pending_cases.json`) whose transactions stage entity writes, installs, accepted statements, data
  types and extensions, notes, renames, retirements, promotions, D84 features, keys and lifecycles, and then ask
  `describe`, `query`, `list_entities`, `notes` and `catalog` before the commit. The recorder records `notes` as an
  eighth kind and labels each such call with its case and step. `counts.json` now pins 2576 calls, 89 refusals,
  73 `pending_writes` (was 0) and 0 held out. `rc6_semantic_replay.sh` answers each of these calls over a
  protoBaseST transaction that staged the same writes, crossing the same run of each case step by step with rc6's,
  and `rc6_pending_replay.sh` does the same in the group and cluster modes (132 calls, 73 of them over uncommitted
  writes, equal to rc6's). The parts of the full replay weigh a space by its estimated cost: its records replayed at a ref, and the steps of the case it rebuilds, accepts, installs and promotes weighing most. The not-done list of
  calls over uncommitted writes is empty.
- **The ER/UML additions enforced on writes** (phase 5, Task 16; D84, decision P5-43). A semantic write now checks,
  with rc6's classes and texts, the features its type and ancestors declare: no entity is created, related or
  reclassified to an abstract type or a complete one; no entity is reclassified across a disjointness; a value of a
  field whose enumeration is enforced is one of its values (an operational enumeration never refuses); an update of
  a field with a lifecycle follows its transitions (writing the same state is none, and a create may set any
  declared state); and at commit an end of a bound `n..m` or `n..*` holds a number of members within it. A tighten
  that makes a type abstract or complete, narrows a bound or enforces an enumeration is audited over the stored data
  (rc6 check_promotable: audit_direct, `_bound_tree`, member_tree over every field that names the enumeration) and
  the transaction's own writes are checked against it at commit (check_tightened). `aSession describeEnumeration:`
  answers rc6's description through the session. With the six feature keys enabled, every key of the write gate is
  enabled. Every rc6 row of these features (87) is crossed step by step with rc6 in the standalone, group and
  cluster modes (`tests/fixtures/uml_cases.json`), and a space protoBaseST writes with these features passes
  rc6's verifier and sweeps (`tests/unit/uml_writes_to_py.st`). Chapter M12 of the model track runs in full.
- **Migrations, promotion, perennial names, backfill and data extensions** (phase 5, Task 15; decisions P5-39,
  P5-42). A transaction's semantic session declares a migration (`proposeMigration:about:to:conversion:reason:`:
  rename, retire, change of value type, relax, tighten, attribute to role, relation to relationship, note promoted
  to a field) and accepts, replaces or withdraws it, with rc6's checks and texts; a migration is never retracted.
  `promote:reason:` (and `promote:reason:to:`) proposes and accepts a tighten in one transaction: a rule becomes
  structural, a field required or its value type enforced, refused while a stored entity violates it or an exception
  is in force. `aDatabase backfill: aMigration attributedTo: anAttribution batch: n` rewrites the stored records in
  the new shape, one commit per batch, resumes where an interrupted one stopped, conflicts with a concurrent change
  of a record it converts, and marks the migration complete only when nothing is left to convert;
  `aDatabase dryRun: aMigration` (and `dryRun:asOf:sample:`) converts a sample in memory and writes nothing. A name
  a rename or a retirement leaves is perennial: no later statement, module, subtype or supertype extension takes it,
  and an alias is written until its rename is complete, then refused. `proposeExtensionOf:elements:entity:` (and
  `...module:`) writes a data extension, which changes only what needs no code and no audit, and is never replaced
  or retracted. At commit, before anything else and outside the space root, every statement change is audited over
  the stored data as rc6's `audit_transaction` does: a replacement or acceptance that makes a structural rule refuse
  a stored entity, a fallible conversion that fails on a stored record and a data extension's value type broken by a
  stored value are refused, and the transaction's own writes are checked against the new rules. Task 13's refusal of
  every statement change that made a structural rule stricter, and Task 14's limit to a new type's rules, are gone.
  A write now stores a field under its storage key when a migration moved it (an indexed rename, a change of value
  type), as rc6 does. Every rc6 row of these features (151) is crossed step by step with rc6 in the standalone, group
  and cluster modes (`tests/fixtures/migration_cases.json`), and the threaded rows check rc6's end state under
  actors started together. Chapters M9 and M10 of the model track run in full. The D84 features (abstract,
  complete, disjoint, bounds, enumerations, transitions) stayed refused by the write gate until Task 16.
- **Entity types as data and reclassification** (phase 5, Task 14; decisions D110, P5-14 to P5-17, P5-24, P5-41). A
  transaction's semantic session declares a new entity type as data: `proposeType:supertypes:elements:entity:`
  (and `...module:`) proposes a `data_type` statement, and its acceptance makes the type compose, with its fields,
  relations, invariants and descriptive fields, under a code or data supertype; its records are created, read,
  linked and checked like any other. Every rc6 check and text of the kind is ported: the name must be free (no
  module class of the space's directory, and no class `PBTypeRegistry` registers, may give the type that name), and
  a data type declares no intent, maintained aggregate, default or qualifier, and cannot be replaced or retracted.
  `aSession typeNamed:` and `aSession typeOf: aVersion` answer a type as a value, `PBEntityType` (name, supertypes,
  linearization, provenance, describe, includes:), the same for a code type and a data type; no class is built for
  a data type (a deviation from rc6). `reclassify:as:` moves an entity to a subtype or supertype of its type,
  keeping its identity, state and links, with rc6's checks: a required field the record lacks, an end the target
  type cannot hold, and a link into the entity whose target the new type does not satisfy are refused, and a link
  that races the reclassification conflicts it. The rules of a type a transaction declares are audited at its
  commit, as rc6's. A plain object view now gives an entity record its type's implicit parents from the verified
  catalog it reads, as rc6's record classes give them: a transaction's view reads the catalog its session composes,
  so the records of a data type accepted in the same transaction read their code supertype's defaults, and a
  space's view reads the current catalogs of its bound databases; this closes the not-done entry on records read
  outside a semantic session. A transaction verifies the catalog its pending installs and statements compose once
  per pending state, not at every read: an accept followed by creates in one transaction took minutes, and takes
  about two seconds. A write over an element a data extension adds to a data type is refused until Task 15, as every
  data extension is. rc6 reads a space protoBaseST
  wrote with data types, also in a fresh process with no code for them (`tests/interop/st_data_type_to_py.sh`).
  Migrations, data extensions and the D84 features (abstract, complete, disjoint) stay refused by the write gate,
  for Tasks 15 and 16.
- **Rule levels, audits, and commit and write reports** (phase 5, Task 12; decision P5-40). A transaction's semantic
  session writes `rule_level`, `rule_exception` and `verified_query` statements, with rc6's checks and texts (a
  checked level on a rule a commit cannot check, an exception away from the rule's declaration, a verified query
  every query refuses are refused). At commit, outside the space root, the warned and audited rules of every entity
  the commit wrote are evaluated, skipping the entities an exception exempts; a violation never refuses the commit.
  The commit writes `__commitReport` (the reports of the rules it violated, dropped by the next commit that has
  none) and `__semanticWriteReports`, read through `aSession commitReport` and `writeReports`. `aSession audit:`
  runs an operational rule over every stored entity of its type family, outside every lock, and its commit stores
  the report in `__semanticReports`: a concurrent audit of the same rule, a new entity of the family or a change of
  a cell it read conflicts it, and audits of two rules compose. rc6 verifies and reads back the spaces protoBaseST
  writes, and the cases run in the standalone, group and cluster modes. Four rc6 rows whose world accepts a data
  extension wait for Task 15.
- **Statements, attribution and notes are written** (phase 5, Task 13; decision P5-39). A transaction's semantic
  session proposes, accepts, replaces, retracts and withdraws statements of thirteen kinds (`definition`,
  `scope_note`, `example`, `history_note`, `editorial_note`, `pref_label`, `alt_label`, `hidden_label`,
  `value_meaning`, `not_to_confuse_with`, `mapping`, `defined_concept`, `origin`). Each is checked as rc6's
  `check_statement` checks it, with rc6's texts. The commit stamps each statement with its version, its position in
  the transaction and the transaction's attribution, and recomposes `__semanticCatalog` when the in-force set
  changes. `PBObjectSpace >> acceptPolicy:` sets the space's acceptance policy once, before its first transaction.
  The policy runs at accept, replace and retract, never with the space root held; the default refuses an acceptance
  with no attribution or on behalf of someone. `note:named:value:` of the session and `PBEntityVersion >>
  note:value:` write notes into `__semanticNotes`, and the transaction's session reads its own pending notes. The
  rule kinds and `verified_query` stay refused (Task 12), as do `data_type` (Task 14), `migration` and the data
  extensions (Task 15). A statement change that alters what a structural rule evaluates is refused with Task 15's
  gate text; the comparison is with the composition holding the transaction's installs, so a rule an install adds
  is the install's audit, and an install and an acceptance commit in one transaction as in rc6 (Task 13 fix round
  1). A note's map value is stored frozen in its key order, as a statement's is. rc6 verifies and reads back a space
  protoBaseST wrote with every statement field, stamp and note, and the cases run in the standalone, group and
  cluster modes.
- **Intents run, and enforced invariants are checked** (phase 5, Task 11; decisions P5-37, P5-38).
  `invoke:on:with:` of a transaction's session, `PBBoundIntent >> invoke:` and a keyword message to a version run an
  intent as one semantic operation, as rc6's `Operations.invoke` does: the intent's `requires` is checked on the
  target's current version first (`PBConstraintError` `<type>.<intent>.requires`), the block runs with a
  `PBIntentContext` (`src/protobase/intents.st`) as its first argument, and a new record of the receiver's type it
  answers updates the target. While an intent runs, the session's own writes are `PBUserError` naming the context; an
  intent invoked inside one runs as part of it. The outermost operation checks the enforced invariants of every
  entity it wrote, with rc6's constraint, meaning, values and rendered message; `relate:with:` checks an atom's
  structural invariants; a commit checks the relationship invariants of the atoms it added and an install's added
  invariants over its own writes; an install that adds a structural invariant to a stored type or relationship audits
  the stored entities or atoms. A version-bound role stores the target's bound version (rc6 `_bound`). Every
  evaluation refuses with the space root held. `setCatalogObject:to:` inside a semantic operation is refused (rc6
  runs it there and does not undo it). The gate enables `#invoke` and the features `invariants`,
  `relationshipInvariants` and `versionBinding`. The shipped modules' intents get their bodies: `acme_sales`'
  `add_line` relates its line through the context and `confirm` answers `this with: { 'state' -> 'confirmed' }`;
  `erp_model`'s `move_to:` answers `this with: { 'stage' -> stage }`. `PBTransaction >> _semanticChanges` is replaced
  by `_semanticBefore` (the records before the operation). M7's example 2 runs. Entity-write cases gain the steps
  invoke, oid, bindings and the options forms, alike, each and an update by version; the cases of
  `tests/unit/intents_run.st` and `tests/unit/semantic_commit_checks.st` run against rc6 step by step over its own
  modules (the kit's `acme_sales`, `acme_rush`, `acme_express`, `acme_uml`, `acme_rel_rules`, the tutorial's
  `erp_model`), and `tests/interop/st_intent_writes_to_py.sh` crosses the task scenario
  `task11_intents_and_invariants`. Every row the four checklists held at Task 11 is ported: the cases of group
  `task11_rows` (`tests/unit/semantic_checks_crossed.st`; a case may start from a database an earlier writer left,
  which rc6 writes, `py_rc6_entity_writes.py seed`) and rc6 probes (`tests/unit/semantic_rows_probed.st`,
  `tests/interop/py_rc6_task11_probes.py`); the two `test_semantic_diagnostics.py` rows move to Task 12. A write
  resolves the transaction's registry before its operation claims the transaction, as rc6's `_atomic` does.
  `PBMigrations >> _refuseUnported:` is removed: no install audit part is refused under its feature any more.
  Fix round 1 changes three things:
  - A semantic field-version binding is now atomic with its claim check, so another thread's operation can no longer erase it.
  - An intent that answers its receiver, or a record of its type, answers the target's current version, as in rc6.
  - `diagnose` over a transaction records no read.

  Task 11's entity-write cases also run in the group and cluster modes: `tests/unit/semantic_task11_group_mode_a.st`, `_b.st` and `semantic_task11_cluster_mode_a.st`, `_b.st`.

- **Relationship writes pass the write gate** (phase 5, Task 10; decision P5-33). `relate:with:`, `unrelate:with:`
  and `supersede:at:with:` of a transaction's session no longer answer the gate's `PBNotSupportedError` naming Task
  10, and neither does a write that reaches a relationship key, a period, an identified relationship, a lineage or an
  end index (`index_by`, a maintained key re-keyed by link and update). `relate:with:` answers the atom's version
  (an identified atom's entity is its new cell); `supersede:at:with:` answers the successor's, linked to the atom in
  their lineage. The outermost operation checks the periods of the records it wrote; a commit checks the
  relationship keys of the ends it changed and refuses an atom of a relationship with an enforced invariant under
  that feature's text (Task 11). An install that makes a stored relationship identified, or gives it a key its stored
  atoms violate, is refused with rc6's text instead of the gate's. The feature `versionBinding` names Task 11. The
  programs of chapter M12 skip until Task 16 (their writes meet enforced enumerations). `PBTransaction >>
  _semanticChanges` answers the cells the running operation wrote. Entity-write cases gain the steps relate,
  unrelate, supersede, lineage, entries and index-names; `tests/interop/st_relationship_writes_to_py.sh` crosses the
  task scenario `task10_relationship_writes`. Fix round 1: rc6's valid-time tests of periods and keys
  (test_a_period_needs_its_start_and_ends_after_it, test_two_atoms_of_one_key_value_may_not_have_overlapping_periods,
  test_a_correction_is_an_update_and_a_change_in_the_world_is_a_supersede,
  test_supersede_keeps_a_closed_end_and_checks_the_instant) are ported as crossed cases, and a period whose end equals
  its start is pinned refused with rc6's text. The task scenario gains an end indexed by a member attribute and two
  ends with a maintained key, a set and a list, linked in both orders and re-keyed. The scenario's dumps never show an
  index, so `tests/interop/py_rc6_end_indexes.py` has rc6 compare the indexes of both spaces.

- **Entity writes pass the write gate** (phase 5, Task 9; decision P5-32). `create:with:`, `update:with:`,
  `link:role:to:` and `unlink:role:from:` of a transaction's session no longer answer the gate's
  `PBNotSupportedError` naming Task 9, and neither does a write that reaches a maintained aggregate; a write that
  reaches a feature a later task ports is still refused with that feature's text (every write of `erp_model` reaches
  its invariants, Task 11). `create:with:` answers the new entity's `PBEntityVersion`. `PBEntityRecord >> _saveInto:`
  saves (P5-4); a saved record reads back as an opaque atom of its type name. `PBMigrations checkInstalled:` signals
  `PBConstraintError` instead of `PBValidationError`. A session over a transaction that stages installs no longer
  keeps its schema (a write or query after the transaction's own install reads the installed elements), and a
  query's `since` that names its base compares the pending catalog with it (rc6 I4). `PBTransaction`'s initializer
  makes the atom of its touched cells. The claim of a transaction is part of its state (`PBTxState claim`): while a
  semantic operation runs, every call of another thread (raw writes, reads, session reads, commit, abort) is refused
  in its own swap; a session read holds the transaction for its whole call; a commit claims it before its semantic
  checks; the claim is released in every case; a resumed error does not resume an ended operation; operations of two
  transactions nest. Install and catalog staging run under the claim (an install inside an operation is refused
  with rc6's text); a `Warning` handler inside a `run:` reads the transaction; an exception that leaves `run:`'s
  block keeps its identity and aborts the transaction even under another thread's read. `tests/interop/st_semantic_to_py.sh` check 2 compares a program's own answers and refusals
  (`<space>.own.json`, `own-refusals.json`) with the recording's.

- **Every install passes the write gate; the semantic catalog is written** (phase 5, Task 8; decision P5-30). An
  install whose commit writes the semantic catalog no longer answers `PBNotSupportedError` naming Task 8:
  `PBSemanticWriteGate class >> semanticInstallText` and `refuseSemanticInstall` are retired, and so is
  `PBInstallPlan class >> mergesSemantic:registry:` and Task 7's `PBTransaction >> _checkSemanticCatalogIn:` (the
  merge under the root replaces it). `_PBInstallState`'s initializer takes the prepared catalog
  (`_setAdditions:catalogNew:given:updates:validated:registry:declarations:semantic:`); a transaction that stages
  such an install is pending and its session reads the model it would write, never memoized. An install of
  `erp_crm` now commits a catalog of format 8, as rc6's does.

- **Installs and catalog updates pass the write gate** (phase 5, Task 7). `installModule:` and
  `setCatalogObject:to:` no longer answer the gate's `PBNotSupportedError` naming Task 7. `PBBindingTable`'s
  initializer takes the pending lists (`_setBound:adopted:stale:pending:seq:`). A registry build checks the allowed
  set for every listed name. `tests/interop/py_rc6_semantic_writes.py --sweep` keeps the caller's `PYTHONPATH` after
  its own entries, and the semantic replay driver loads the reg7 and reg8 fixture modules.

- **A semantic session over a transaction is made and reads; the semantic writes pass the write gate** (phase 5,
  Task 6; decision P5-27). `PBSemanticSession on: aTransaction` no longer answers `PBNotSupportedError`; its reads
  record in the transaction's read set what rc6 records (R22.semantic). `PBNotSupportedError semanticGateText:`
  is replaced by `semanticGateText: aCheck task: aTaskOrReason`, whose text names the task of phase 5 that ports
  the check instead of "from phase 5 (0.7.0)"; `PBSemanticSession class >> gatedSessionCheck` and `PBBoundIntent
  class >> gatedInvokeCheck` are retired, and `PBBoundIntent >> invoke:` invokes through the session that read the
  version (`invoke:on:with:`): a snapshot's version answers rc6's read-only `PBUserError`, a transaction's passes the
  gate under `#invoke`. A write reaches the features of its type, of the types its roles target (one step) and the
  maintained aggregates and end indexes it touches (feature keys `#maintainedAggregate`, Task 9, and `#endIndex`,
  Task 10).
  `PBDatabaseRoot class >> persistedFields` lists `attribution`. The test seam `PBDatabase >>
  _transactionDo:caller:willRetry:` takes the attribution (`_transactionDo:caller:willRetry:attribution:`).

- **Records of formats 5 to 8 are no longer refused** (phase 5, Task 5). `new` and `with:value:` on the 18 classes
  of aliases 22 to 39 no longer answer `PBNotSupportedError` "... read only ...": `new` is `withFields: #()` and
  `with:value:` is rc6's `_Immutable` refusal (`PBUserError`); `PBAtomEnvelope encode` and the save no longer
  refuse a record with parents, `UNKNOWN` or `NO_VALUE` naming phase 5. The test seams
  `PBFileStorage >> _newSegmentWriter:` and `_segmentFor:` take the segment's version
  (`_newSegmentWriter:version:`, `_segmentFor:version:`).

- **The phase-5 checklist rows are routed to the tasks of the phase-5 plan** (phase 5, Task 1; bookkeeping, no
  behaviour change). The 603 rows marked `deferred phase-5` in seven checklists, and `R22.semantic` and `R37` in
  `precondition_rules.tsv`, now name a task. `checklist_run_phase5` (`tests/lib/checklist_rows.sh`) runs those
  seven checklists; under `PHASE5_FINAL=1` (off by default) a row still deferred to `phase-5` or to a task of the
  plan is an error, and `phase-6` and `phase-7` rows stay. The rulings P5-1 to P5-12 are in
  `docs/decisions.md`, section 6.

#### Added

- **Phase 5 verified, and a semantic write bench** (phase 5, Task 23). Step 1 passed: every checklist with
  PHASE5_FINAL=1, and only `phase-6` and `phase-7` rows remain deferred (P5-8). Step 2 passed: the whole
  collection, 667 files. The acceptance list is met, and the timer audit passed 81 of 81 files.
  `bench/run_semantic_write.sh` with `bench/semantic_write.st` and `bench/py_semantic_write_check.py` measures n
  transactions that each create and update one customer. Every run is verified: the committed work is counted, and
  proto_db 2.0.0rc6 reads the space back. The semantic read bench was re-measured. The figures, which are
  indicative only, are in [deviations.md](docs/deviations.md#semantic-writes). They include a finding: a
  transaction's cost grows with the size of the extent.

- **The G6 demonstration, end to end** (phase 5, Task 20; decision P5-47). `examples/model/g6_demo.sh` (the test)
  has proto_db 2.0.0rc6 write the ERP database (`build_erp.py`); `examples/model/g6_demo.st` opens it from
  Smalltalk, describes `erp.Person` and `erp.Opportunity`, answers two questions about Ann's pipeline, proposes the
  data type `erp.SupportTicket` and a data extension of `erp.Person` (a phone field) in a transaction attributed to
  Ann, accepts both in a second one attributed to the model's reviewer, creates three tickets and queries them, and
  evolves the model in a third (a migration renames the ticket's `subject` to `title`, the stored tickets not
  rewritten); `examples/model/g6_python_reads_back.py`, with proto_db and no new model code, asks the same thirteen
  questions of the same versions (9 to 12). The answers are identical (`compare_semantic.py --strict`), and proto_db's verifier accepts the
  space with a dump equal to protoBaseST's. `examples/model/G6.md` is the talk script.
- **The semantic history verifier, and a seeded experiment over every family of enabled writes** (phase 5, Task 18; decision
  P5-45). rc6's `benchmarks/semantic` history verifier and credit experiment are ported
  (`tests/unit/_semantic_serial_model.st`), and the 22 rows of `test_semantic_history_verifier.py` pass. rc6's
  verifier, `verify_history` and `reconcile` accept the histories protoBaseST writes
  (`tests/interop/semantic_history_crossed.sh`). The history verifier is shown to find violations and mismatches
  that raw writes plant in the stored data; it is not run against an engine defect. Thirty-four seeded concurrent
  histories cover seventeen families of enabled writes (`tests/fixtures/semantic_history_cases.json`, pinned). They
  run in the group mode, in the group mode with a stale pre-pass (so each round's own delta validation meets the
  conflicts) and in the cluster mode. Each history is judged three ways: against rc6, against its serial history in
  commit order (the semantic serial model, `tests/unit/_task18modes.st`), and through rc6's run of that serial
  history. Three engine plants turn the first two judgments red: an unrecorded cell, an unrecorded root, and a
  delta validation blind to cells.

- **Entity create, update, link and unlink** (phase 5, Task 9; decision P5-32). `PBEntityWriter`
  (`src/protobase/entitywrites.st`) ports rc6's `Operations.create`, `update` and `link` with their checks and the
  maintained aggregates they move; `PBConstraints` gains `checkValueType:element:type:model:where:cell:`,
  `checkAbsence:element:type:where:`, `requiredMissing:values:names:`, `missingRequired:type:text:cell:`,
  `checkCommit:` and `checkCardinality:cell:model:reader:` (rc6's commit cardinality check); `PBConstraintError`
  (rc6's `ProtoConstraintError`, with `constraint`, `meaning`, `entity` and `values`);
  `PBMigrations valueTypeRefusal:element:type:where:cell:`; `PBTransaction >> _semanticOperation:` (one operation
  at a time, all or nothing). Tests: `tests/unit/entity_writes.st` and `tests/unit/entity_writes_concurrency.st`, whose
  cases (`tests/fixtures/entity_write_cases.json`, module `ew_base`) run on both sides
  (`tests/unit/_entitycases.st`, `tests/interop/py_rc6_entity_writes.py`) and are compared step by step;
  `tests/unit/semantic_tx_reads.st` gains the semantic-update variant of its five rc6 read rows.
  `tests/interop/st_entity_writes_to_py.sh` crosses the writes: protoBaseST writes the task scenario
  `task9_entity_writes` (`tests/interop/rc6_entity_modules/task9_scenario.py`, recorded by
  `py_rc6_semantic_writes.py` as a task scenario, outside the pinned chapter list), and `st_semantic_to_py.sh` checks
  the space, rc6's sweeps, protoBaseST's own answers to the scenario's reads and its refusals of the five refused
  writes against rc6's recording.

- **The semantic catalog written on install** (phase 5, Task 8; decision P5-30). `PBSemanticCommit`
  (`src/protobase/semcommit.st`): `prepareInstall:registry:stored:` composes, at the `installModule:` call and
  outside every lock, the model the commit writes and runs rc6's install checks with rc6's texts (reused names,
  defined-concept names, reused enumeration names, stricter on stored data, enforceability in `PBConstraints`
  (`src/protobase/constraints.st`), R282, the static kind check, the audit over stored entities); nothing is staged
  on a refusal. `mergeCatalogUnderRoot:with:names:` is the one entry point under the space root: the prepared
  atoms, or the committed modules recomposed over the current catalog from items computed outside the root.
  `checkInstalled:model:touched:` is rc6's `check_installed`. `PBCatalogModel class >> toAtoms:` (rc6 `to_atoms`),
  `PBSemanticStore class >> mergedModel:registry:statements:`, the install checks of `PBMigrations` and
  `PBComposition class >> markEnforcing:relationships:`. Tests: `tests/unit/semantic_install.st`,
  `tests/unit/semantic_install_rc4.st`, `tests/conformance/rc6_canonical_written.st` (the canonical bytes of the
  written catalog equal rc6's for the kit and the ERP modules, in two orders), the semantic union of concurrent
  installs in three modes, the purity rows of the merge, and the crossings of `erp_crm`, `acme_sales` and
  `acme_delivery` with rc6 in `tests/interop/st_install_to_py.sh`. M8's install program runs. Fix round 1: a commit
  whose module list a concurrent install changed computes the Module items of the committed list outside the root
  and runs its lock step again (it was a conflict); a recomposition under the root that adds to a stored type what
  the call's audit did not read is a retryable `PBConflictError` (decision P5-31, stricter than rc6); every enabled
  branch of the install audit and of `check_installed` is pinned against rc6 over an audit space rc6 writes
  (`tests/fixtures/modules/gate_fixtures.st`, `tests/interop/rc6_gate_fixtures.py`, new modes of
  `py_rc6_gate_space.py`); the UML, lifecycle and unknown-value install rows of this task are ported
  (`tests/fixtures/modules/uml_fixtures.st`).

- **Module installs, add-if-absent merges of the registry roots, adoption** (phase 5, Task 7; decision P5-28).
  `PBTransaction >> installModule:` installs a registry module with the dependencies the list lacks (base first)
  and makes a catalog object for each registry name it introduces; `installedModules`, `installsPending`,
  `catalogObject:` and `setCatalogObject:to:` (rc6's checks and texts). At commit the installs merge add-if-absent
  into `__currentModules` and `__catalog` outside the read set (R37), so concurrent installs of other modules both
  land, in standalone, group and cluster mode; a union that cannot be built is a retryable `PBConflictError`. The
  declarations a merge needs are compiled outside the space root (at most 64 rounds), never under it. The space
  binds the database to the list it committed. `PBModuleDirectory >> allowing:` and `PBObjectSpace class >>
  storage:directory:` give a space rc6's `modules_allowed`. The write gate enables `#installModule` and
  `#setCatalogObject`; an install whose commit would write the semantic catalog (a module with semantic
  declarations) stays refused, naming Task 8. New tests: `tests/unit/registry_install.st`,
  `tests/unit/registry_install_concurrency.st` (three modes), `tests/interop/st_install_to_py.sh` (both ways with
  rc6); the fixtures `tests/fixtures/modules/reg_fixtures.st` (rc6's reg7 and reg8 modules).
  Fix round 1 (decision P5-29): the commit of an install conflicts when `__semanticCatalog` changed since its
  snapshot (rc6 checks the catalog at publication), and the install state is frozen when the commit starts, so an
  install racing its own transaction's commit is refused, never lost.

- **The write gate, sessions over transactions, attributed commits** (phase 5, Task 6; decision P5-27).
  `PBSemanticWriteGate` (`src/protobase/semgate.st`): one constant table of every S5-W write operation, every
  statement operation by kind (rc6's 19 `STATEMENT_KINDS`) and every model feature a write can reach, each
  `#refused` with the rc6 check and the task that ports it; `check:in:for:`, `check:kind:in:`,
  `featuresReachedBy:in:for:`, `table`, `textOf:`. The S5-W write selectors on `PBSemanticSession`
  (`create:with:`, `update:with:`, `link:role:to:`, ... `audit:`), `PBTransaction >> installModule:`,
  `setCatalogObject:to:`, `PBDatabase >> backfill:attributedTo:batch:` and `PBObjectSpace >> acceptPolicy:`, each
  refused by the gate (a snapshot's session with rc6's read-only `PBUserError`). `PBTransaction >>
  semanticSession`, `model`, `attribution`, `semanticFieldVersion:`, `setSemanticFieldVersion:expected:record:`
  (rc6's identity compare-and-set); `PBSemanticSession >> transaction`. `PBDatabase >>
  newTransactionAttributedTo:`, `run:attributedTo:`, `run:retries:backoff:attributedTo:`: the commit writes the
  `Attribution` record in its `DatabaseRoot` (`PBDatabaseRoot class >>
  objects:mutables:version:committedAt:origin:attribution:previous:`), and rc6 reads it back.
  `tests/interop/st_semantic_to_py.sh --written SPACE LABEL` checks a space a protoBaseST test wrote with the
  harness's checks 1 to 3 without a recorded scenario. Tests: `tests/unit/semantic_tx_reads.st`,
  `tests/unit/semantic_write_gate.st` (the table pinned against an independent list), `purity_under_root.st`
  (attributed commits in the three modes).

- **The writers of the records of formats 5 to 8** (phase 5, Task 5; decision P5-26). protoBaseST writes, byte for
  byte as `proto_db` `v2.0.0rc6` does, a record with parents (format 5: each stored parent saved first, the key
  `p` last; a record that is its own parent refused with rc6's text), the registry's records (`PBModuleList
  modules:`, `PBRegistryCatalog entries:`, format 5), the 16 catalog records (`withFields:`, with rc6's
  constructor refusals; format 6, or 8 with an evolved field), an attribution (`PBAttribution agent:`,
  `fields:`, with `_checked_attribution`'s refusals; format 8), and a record attribute holding `UNKNOWN` or
  `NO_VALUE` (format 8; anywhere else either stays refused with rc6's texts). A segment's header is the version
  of its first record (rc6 ruling R151): a record of a higher version starts a new segment, and a root is never
  below the highest segment version written (`PBFileStorage >> writtenVersion`), standalone and in a cluster.
  `PBFormat featuresOf:`, `segmentVersionFor:` and `evolvedFieldsOf:`, `PBAtomEnvelope >> formatVersion`. A
  space without such a record keeps its bytes. `tests/conformance/rc6_record_writers.st` writes rc6's seven
  vector spaces again byte for byte, rebuilds and saves each of their records of these kinds and the
  single-record vectors, has rc6 classify every byte written, and has rc6 verify and read back the spaces it
  writes; `tests/unit/attribution_write.st` compares each construction refusal with rc6's.

- **Drafts of model chapters M7, M9, M10 and M12, and M8's section on installing** (phase 5, Task 4;
  documentation, no behaviour change). The chapters in `docs/tutorial/model/` and their programs in
  `examples/model/` are written against the planned write spelling S5-W; the programs carry the pending guard and
  skip until the tasks that build the writes lift it. The glossary gains acceptance, backfill, commit report and
  data type; `tests/docs/pending_selectors.tsv` lists the selectors the drafts cite, each with its task.

- **The write scenarios recorded under `proto_db` `v2.0.0rc6`, and the both-ways harness** (phase 5, Task 2; test
  tooling, no behaviour change). `tests/interop/py_rc6_semantic_writes.py` records the seven write scenarios (the
  semantic tutorial's chapters 09 to 13a and the kit demo's `build_database`) under rc6: the session calls and
  sweeps in the phase-3 recorder format, the verifier's dump of each space, the refusals and the writes by name.
  rc6's random ids and commit times are seeded in the recorder's process (decision P5-25), so two recordings are
  byte-identical; `tests/conformance/fetch_semantic_write_counts.sh` pins, in
  `tests/conformance/vectors-semantic-writes/counts.json`, each scenario's counts (792 answers, 325 writes, 24 of
  them refused; 0 calls over uncommitted writes) and its recording's SHA-256. `tests/interop/st_semantic_to_py.sh`
  runs a protoBaseST program that writes a scenario's spaces (`_st_semantic_scenario.st`, which the write tasks
  fill; it writes none yet, as semantic writes are refused) and checks each space from the Python side: rc6's
  verifier with identical dumps (`_rc6_verify_dumps.sh`) and the scenario's recorded dump, rc6's answers over the
  space against protoBaseST's and against the recording, and rc6's recomposition of the catalog
  (`py_recompose_catalog.py`). `compare_semantic.py --map-ids` maps statement ids, cell names, refs and origins by
  first appearance in a canonical walk that does not follow the ids' order (P5-22): only the lists whose order is no
  data are reordered, known by their place (a set's elements, a dictionary's items, a dump's mutables), never by their
  shape, and ids that no colour tells apart are individualised and refined again. `st_semantic_to_py_selftest.sh`
  passes rc6's own spaces, and the spaces of unseeded rc6 recordings against the seeded ones (chapters 9 and 13, the
  kit demo), and catches each planted difference (a statement's sequence off by one, a catalog field reordered, one
  answer changed, a dump that differs while the verifier passes).

## 0.6.0 (2026-12-26)

protoBaseST 0.6.0 is phase 4 of the
[rc6 parity programme](docs/superpowers/specs/2026-12-18-rc6-parity-design.md): the precondition model, and
writes to format-7 spaces. Every operation records what it relied on, and a commit conflicts only if a
concurrent commit changed one of those things, as in `proto_db` `v2.0.0rc6`; a standalone space and a cluster
publish roots of version 7, and the upgrade of a space is one way. Semantic writes wait for 0.7.0 and the
agent's writing operations for 0.8.0. It is not compatible with 0.5.0: read "Changed (incompatible)" before
moving a program or a shared space to it.

The entries under "Changed (incompatible)", "Changed" and "Added" are per task of phase 4, newest first. A later
entry supersedes what an earlier one says of the same behaviour: an interim state an entry names ("until Task N")
was a state of the development branch, never released.

### Requirements

- **protoST 0.19.0 with protoIO 0.8.0** (was 0.17.0 with protoIO 0.7.1; phase 4, Task 21, decision P4-99);
  protoCore as protoST 0.19.0 requires (3.6.1 or later); tested only on 3.7.1, nothing ran on 3.6.1. protoST
  0.18.0 brought the identity of an open file (`BinaryFile >> stat`, `realPath`, `isSameFileAs:` and the open
  option `#nonBlocking`, with protoIO 0.8.0), which `read_data_file` now reads with; 0.19.0 brings `ScopedValue`,
  which holds the purity and root-held scopes. The floor check (`src/protobase/floor.st`) probes capabilities, not
  version strings: `ScopedValue class >> default:`, `ScopedValue >> value:during:` and `value` (0.19.0);
  `BinaryFile >> stat`, `realPath` and `isSameFileAs:`, and `BinaryFile class >> options` with `#nonBlocking`
  (0.18.0); `compareAndSet:from:to:` (0.17.0); `ConnectionTimedOut >> bytesWritten` (0.16.1, protoIO 0.7.1); and
  the `Float` fsum primitives (0.15.0 and 0.16.0). Its refusal reads "protoBaseST 0.6.0 requires protoST 0.19.0 or
  later (protoIO 0.8.0); this protoST lacks ...". On protoST 0.17.6 it names the five capabilities of 0.18.0 and
  0.19.0.
- **Tested on:** the phase-4 verification (Task 24), on protoST 0.19.0 built from its tag against protoIO 0.8.0,
  with protoCore 3.7.1, one file at a time: the default suite on commit c44bb80, 494 test files passed, 0 failed,
  0 skipped (examples 42, tests/conformance 45, tests/docs 14, tests/interop 57 on proto_db v2.0.0rc6 and its
  numpy venv, tests/runner 1, tests/unit 328, tests/week0 7); the real-process cluster tests (`tests/cluster`:
  four that start processes, and `verify_rules.sh`) and the timer audit (`tests/audit`, 81 files, `--audit`), all
  passed; the seeded simulator families at 10 to 50 seeds each (4 for `sim_round_rules.st`), all passed.
  `tests/interop/bench_py_tx_workload.sh`, added after the suite run, passed on its own. On protoST 0.17.6 every
  `floor_*` test fails with the refusal above. The tests added or changed after that run (Task 24 fix round 1,
  commit 2b1f482; the release commit 07c29a5, which changed the six `floor_*` tests, `catalog_records.st` and two
  source strings) passed on their own. After the phase-final review's fixes the suite ran again, one file at a
  time, on the same protoST and protoCore: 501 test files (examples 42, tests/conformance 45, tests/docs 14,
  tests/interop 59, tests/runner 1, tests/unit 333, tests/week0 7), 499 passed and 2 failed (`record_slots.st`,
  `record_slots_subclasses.st`: a recursion the review's atom repr introduced, fixed in the same review, after
  which both passed, with the six other files that name atoms in an error text; the first slices of that run
  were on b81366b, before the stub fix, and only those eight files re-ran after it). After the re-review's
  fixes the whole suite ran again on the final source (commit 30cef99; this commit changes only this
  file), one file at a time, on the same protoST and protoCore: 503 test files (examples 42, tests/conformance
  45, tests/docs 14, tests/interop 59, tests/runner 1, tests/unit 335, tests/week0 7), 503 passed, 0 failed,
  0 skipped; the strict checks with `PHASE4_FINAL=1` (13 files), the five `tests/cluster` files and
  `tests/docs` (14 files, after this text) passed. The timer audit and the seeded families were not re-run.
- **The `proto_db` comparisons** need the rc6 venv (`tests/interop/setup_venv_rc6.sh`, `proto_db`
  `v2.0.0rc6`); the vector comparisons with numpy need `tests/interop/setup_venv_numpy.sh`, pinned to rc6 too.

### Changed (incompatible)

- **"The last writer wins" is gone everywhere, blind writes of a mutable cell included** (decision P4-7;
  `proto_db` D73). A write of a root or cell that a concurrent commit changed conflicts, whether or not the
  transaction read it, where 0.5.0 merged it or silently replaced the other write. A program that used a cell as
  a latest-value register must retry, or use a cell per writer; a counter is a `PBCountedSet` operation
  ([storage chapter 6](docs/tutorial/06-blind-writes.md)).
- **Removed API, with no compatibility shim** (decision P4-22): `setRootObject:value:replace:`, `readSet`,
  `mutableReadSet`, and the opLog and merge selectors (`isMergeable`, `rebaseOnto:`, `opLog`, `logComplete`,
  `consumed`, `markConsumed`, `_merged:onto:`, `_markConsumed`). A program that sends one gets
  `doesNotUnderstand:`.
- **A 0.6.0 node does not form a cluster with a 0.5.0 node** (phase 4, Tasks 19 and 20; decisions P4-94 and
  P4-97). The cluster speaks protocol 17, `proto_db` rc6's (0.5.0 spoke 14). A node that receives a frame of
  another version refuses it (`PBClusterProtocolError`, "Unsupported protocol version ..."), closes that
  connection and counts it in `frames_rejected` and `connections_dropped`, so members of the two releases never
  count towards one another's majority. Stop every member and upgrade them together. The way back closes with the
  first version-7 root, not at the first start: a member's acceptor log is raised to format 3 by the first entry
  that carries a root of a version above 4 (a kind-7 entry; `PBAcceptorLog class >> encode:label:root:` writes it,
  `PBAcceptorLog >> _append:sync:` raises the header), and every root a 0.6.0 cluster round builds is version 7 or
  above. A promise, a rejoined marker and an entry with a version-4 root or the empty space are plain and leave a
  format-2 log at format 2. 0.5.0 reads a format-3 log but refuses to write it, and refuses to write a space whose
  root is version 7. The refusal by version is tested between the two releases' message codecs, both ways
  (`tests/interop/protocol_refusal_both_ways.sh`); a running cluster of mixed releases was not tested.

- **Spaces of format 5 to 8 are written; every root is published at version 7 or above** (phase 4, Task 17;
  `proto_db` rc6 R50, R52, R59, R63, P-G; decision P4-92). A commit and `newDatabase:` over a space whose root is
  version 5 to 8 are published, where they were `PBNotSupportedError` (P4-53, lifted). Every root a space without
  a coordinator publishes takes `PBFormat rootVersionOver:` (the highest of 7, the replaced root's version and the
  segment version 4), so the upgrade is one way: `proto_db` rc4 and earlier refuse such a space, and protoBaseST
  0.5.0 reads it and refuses to write it. Segments stay format 4; a value needing a later feature is kept by
  pointer or refused naming phase 5, as before. `PBFileStorage >> replaceRoot:` refuses a record below the current
  root's version (`PBValidationError`). A semantic session over a transaction and `PBBoundIntent >> invoke:` are
  refused with a new text, `PBNotSupportedError semanticGateText:`, naming the rc6 check (the semantic layer's
  write-time checks are phase 5). New: `PBFormat rootWriteVersion` and `rootVersionOver:`, `PBRootRecord class >>
  version:segment:offset:epoch:`, `PBNotSupportedError class >> semanticGateText:`. A cluster still wrote
  version-4 roots and refused a base above 4 until Task 19 (below), so between the two it did not take a
  standalone space this version wrote. The parents of a record decoded under the space root are recognised by
  class identity (P-C, probed). The interop harnesses run against `proto_db` v2.0.0rc6 (`tests/interop/env.sh`),
  and so does `.venv-numpy` (`setup_venv_numpy.sh`, now pinned to rc6: rebuild it); the legacy rc4 reads and
  writes use `env_rc4.sh`. `PBRootRecord class >> version:segment:offset:epoch:` refuses versions it cannot encode
  as given (2 and 3). Tutorial chapter 16 stated that a cluster refused a version-7 standalone space until Task
  19, which lifts it. The concurrency table runs its 31 cases in both roles; `index_both_directions.sh` carries a
  unique index. New tests: `root_format7.st` (the format-7 rows of rc6 `test_format_v7.py`, `test_format.py` and
  `test_format_features.py`), `semantic_write_gate.st`, `tests/interop/v050_refuses_v7.sh`,
  `tests/interop/rc4_space_to_rc6.sh`.

- **Range scans and key windows record the range they read** (phase 4, Task 15; `proto_db` rc6 R20-R22, R67,
  R68, A-2; decisions P4-83 to P4-87). A scan of a `PBRangeIndex` by `<`, `<=`, `>`, `>=` or a between operator
  records a `PBKeyRange` over the index keys it scanned, and a limit over the scan of a `PBDictionary` (a
  planner or `PBQuery` window) records the range from the first key to the last it gives; such a transaction
  now commits through a concurrent change outside what it read, where it conflicted on `#whole`, and a change
  inside it is `PBConflictError` on the `#range` unit ("The keys of index 'r' of root 'd' of database 'db' in
  the range read were changed by a concurrent commit (unit RANGE)"). Ranges are validated by the diff under the
  root and fully when the space verifies deltas, by the engine alone. New `PBDictionary >> keysAfter:` and
  `keysAfter:do:` (the keys after a key, in key order; the walk may leave early, and records only what it gave,
  from the key given, included). `PBCollectionScan on:` records nothing when it is made, as rc6's; its reads
  record. New tests `tests/unit/precondition_ranges.st` (rc6 `test_precondition_ranges.py`) and
  `tests/unit/precondition_read_paths.st` (rc6 `test_read_paths.py`); range P-C probes over atom keys in
  `linked_collections.st`; 600 range pairs in `delta_equivalence.st`; the scenarios
  `range_scan_conflicts_inside_its_range` and `range_scan_composes_outside_its_range` left the pending list in
  both modes (the concurrency scenarios now pend none).

- **`addIndex:` catches up with concurrent writes; exact and hnsw vector indexes compose** (phase 4, Task 14;
  `proto_db` rc6 R30, R69, A-3, A-5; decisions P4-76 to P4-82). A transaction whose only operations on a
  collection root are `addIndex:` and `removeIndex:` (asking `indexNames` is allowed) no longer conflicts when
  another commit changed the root: its pre-pass, in the caller and outside the space root, brings the indexes it
  built to the newest committed collection by the diff (every removal before any addition, a rebuild when the diff
  names the whole collection), at most 3 rounds (`PBReadLog indexCatchUpRounds`), then `PBConflictError` on
  `#whole` (`... was changed by concurrent commits through 3 catch-up rounds of its index definition change (unit
  WHOLE)`). A concurrent duplicate under a new unique index is `PBConflictError` on `#whole`, and the retry's
  `addIndex:` is `PBValidationError`. A transaction that also reads or writes the collection still conflicts on
  `#whole`. `addIndex:` now builds over the elements read by the engine: an index's `build:` receives an Array of
  the elements, and the build records no read. A linked write over a collection holding an `exact` or `hnsw`
  `PBVectorIndex` is reapplied from the vectors its preparation computed (no extractor under the root); one
  holding an `ivf_flat` index takes `#whole`, as rc6's. The set plans (Union, Intersect, Distinct) identify an
  atom row by the engine's reads, sending it nothing. New test `tests/unit/index_catch_up.st` (rc6
  `test_index_catch_up.py`, 18 functions); A-3 rows in `precondition_sets.st`, vector rows in
  `precondition_indexes.st`, vector-indexed and catch-up P-C probes in `purity_under_root.st` and
  `linked_collections.st`, a vector-indexed root and catch-up transactions in `delta_equivalence.st`; the scenario
  `add_index_alone_catches_up` left the pending list in both modes (the concurrency scenarios now report "ran 91,
  pending 2, n/a 5 of 96" at Task 14; "pending 0" at the release). The lease-sizing rule for an IVF index in a
  cluster is retired: the build of such a commit does no index work (5 to 9 ms whatever the retrain costs, an
  illustration on a one-off bench, not kept).

- **Indexed collections compose: index keys are computed in the caller, extractors are pure, unique equality
  indexes** (phase 4, Task 13; `proto_db` rc6 spec section 7, R24-R29, R49, P-C; decisions P4-64 to P4-72). A
  linked write over an indexed collection no longer conflicts on `#whole`: the commit's preparation computes, in
  the caller, the key of every element its intentions touch for every index maintained from keys
  (`PBEqualityIndex`, `PBRangeIndex`), and the reapplication under the space root takes them from there, so no
  extractor runs with the root held. A write records `#indexDefs` (the index definitions of its base): a
  concurrent `addIndex:` or `removeIndex:` conflicts (`The index definitions of root 'd' of database 'db' was
  changed by a concurrent commit (unit INDEX_DEFS)`), and `addIndex:`/`removeIndex:` record `#indexDefs` then
  `#whole`. An equality lookup the planner answers from one of those indexes records `#indexGroup` of each key it
  looks up, so a concurrent change of another group composes (`The group of key 5 in index 'e' ... (unit
  INDEX_GROUP)`); `indexNames` records `#indexDefs` only, `getIndex:` `#whole` and `#indexDefs`. New:
  `PBEqualityIndex name:keySpec:unique:` and `isUnique` (a duplicate is `PBValidationError` in the own view and
  `PBConflictError` on the group over a concurrent commit; `unique` is persisted only when true, after
  `member_tokens`, as rc6), and `PBPurity` (`extracting:`, `isExtracting`, `checkNotExtracting:`,
  `checkNotHoldingRoot:`): a transaction read from inside an extractor is `PBUserError`, an extractor reached with
  the root held is `PBUnexpectedError`. Both scopes are `ScopedValue` bindings, read without a signal, so a
  catch-all `on: Exception do:` sees nothing of them (since Task 21, P4-100; Task 13 shipped them on this branch
  as resumable notifications with a loud interception, P4-73 and P4-74, now retired, never released). At Task 13
  `PBCollectionScan on:` recorded `#whole` on a linked collection when the scan was built; Task 15 (above) made it
  record nothing, as rc6's (P4-83). A base holding an application index class or a format-3 index takes `#whole`
  (the format-3 index rebuilt in the caller); a vector index took it until Task 14, and only an `ivf_flat` one
  since. `examples/queries/merge_indexed.st` and tutorial chapter 17 now show the two writers composing. New tests
  `tests/unit/precondition_indexes.st`, `extractor_purity.st`, `unique_index.st`, `purity_under_root.st` and
  `tests/interop/unique_index_bytes.sh`, `catchall_probes.st`; an indexed P-C probe in `linked_collections.st`
  (atom-valued elements included: the depth check no longer sends an atom `isClassObject` under the root) and an
  indexed root in `delta_equivalence.st`; 4 scenarios left the pending list in both modes (one routed to Task 14).

- **Lists compose under the precondition model** (phase 4, Task 12; `proto_db` rc6 spec sections 5 and 6, R14-R16,
  R19, R34, R48, A-1; decisions P4-60 to P4-62). On a linked `PBList`, `appendLast:` and `extend:` record
  nothing: concurrent appends **compose**, appended at commit after the concurrent ones (commit order).
  `getAt:` and `setAt:value:` of a base position record its `#position` unit with the base's item, so writes
  of other positions compose and a change of that position conflicts (`Position 2 of root 'l' of database
  'db' was changed by a concurrent commit (unit POSITION)`); a negative position, a position the transaction
  appended and one outside the list record `#whole` (A-1), and so do `insertAt:value:`, `removeAt:`,
  `appendFirst:`, `sliceFrom:to:`, `head:` and `tail:`, whose version is published as is (R14, R19). The
  commit reapplies a linked list's intentions on the current list (each base position set, then the appended
  values, R48), and the delta validation diffs lists by position (`changedUnitsTo:root:`, `#whole` when the
  list got shorter). As rc6: `extend:` of one value inserts it (node shapes of rc6, not rc4's concatenation),
  and `setAt:value:` checks its value before its position; `tests/interop/avl_ops_identical.sh` now compares
  the trees with rc6's (P4-63). New test `tests/unit/precondition_list.st`; the
  changed-units coverage of every collection class in `tree_diff.st`, a list P-C probe (verifyDelta off and
  on) and rc6's slice row in `linked_collections.st`, list pairs in `delta_equivalence.st`; 5 scenarios left
  the pending list in both modes. `appendLast:` refusing an index of an unknown type now names `appendLast:`,
  not `insertAt:value:` (P4-60).

- **Sets and counted sets compose under the precondition model; multimap reads record their key** (phase 4,
  Task 11; `proto_db` rc6 spec sections 5 and 6, R5, R9, R18, R34, D26, N5; decisions P4-54 to P4-59). On a
  linked `PBSet`, `has:` records the element's `#element` unit (its presence in the base) unless the version
  itself added or removed it (R9); `remove:` records it too ("still present" or "still absent"); `add:` records
  nothing; `union:` and `difference:` are folds of `add:` and `remove:`; `intersection:` takes `#whole`. On a
  linked `PBCountedSet`, `countOf:` and `has:` record `#count` with the base's count (R18), and `add:` and
  `remove:` record nothing: concurrent increments and decrements **compose** per element, decrements floored at
  zero (`max(c - removes, 0) + adds`, D26). Both log their intentions, which the commit reapplies per element
  on the current collection (R34, exact form kept: a count taken through zero is recreated with the form that
  recreated it). `PBRepeatedKeysDictionary >> getAt:` and `has:` record `#records` with the token of the key's
  records in the base (it stays read only, P4-10). The delta validation diffs the three classes
  (`changedUnitsTo:root:`: `#element`, `#count`, `#records`), and the conflict texts are rc6's (`Element 'e' of
  root 's' of database 'db' was changed by a concurrent commit (unit ELEMENT)`, `The count of element ...
  (unit COUNT)`, `The records of key ... (unit RECORDS)`). A removal from an indexed set or counted set records
  its unit from the base (the A-3 hook; until Task 13 such a commit took `#whole`). New:
  `PBSet class >> fromIterable:` and `PBCountedSet class >> fromIterable:` (unlinked, no intentions, P4-55). A
  conflict on a unit whose key is, or holds, an atom no longer sends the atom a message under the root (its
  unit's key id and its text are built by class identity, P4-58). New tests `tests/unit/precondition_sets.st`
  (with rc6-written multimap seeds, `tests/conformance/fetch_rkd_seeds.sh`, pinned) and
  `tests/unit/precondition_counters.st` (actors); 16 scenarios left the pending list in both modes,
  and `cs-read-vs-blind` the actors' one. Fix round 1: the `#records` unit is checked by real commits, before
  the commit, after its pre-pass, with no pre-pass and in the group mode, on multimaps proto_db v2.0.0rc4
  wrote (format 4, committed over; `tests/conformance/fetch_rkd_v4_seeds.sh`, pinned; P4-56), and probed for
  P-C; the probe found that the load of a stored atom's record, which the diff can run under the root, sent
  the atom `tag`: the load now names the expected tag through `PBAtom _tagOf:` (P4-59). The counters run
  with equal shares (32 actors x 10, the fsync test 8 x 50) and `test_concurrent_counters_lose_no_update`
  interleaves its two increments within each round, as rc6 does (P4-57).

- **The commit protocol: preparation and pre-pass in the caller, delta validation, group commit** (phase 4,
  Task 10; `proto_db` rc6 spec section 8, R31-R36, R39, R64, R65, A-6, P-D, P-F; decisions P4-46 to P4-52).
  `commit` closes the transaction, then runs the pre-pass in the caller, without the space root: the
  preconditions are validated against the last published root R0 (a failure is `PBConflictError`, and the
  commit never reaches the round runner) and the writes are applied on it as a candidate (`PBCandidate`,
  new module `src/protobase/commitplan.st`). Under the root, a candidate built on the very root the round
  finds is published as it is: no validation, no reapplication, no storage read (R64); on any other root,
  the preconditions are checked over the diff R0 -> R1 only (`PBDeltaPlan`, R65), with
  `changedUnitsTo:root:` per collection class (`#key` units for `PBDictionary` and `PBHashDictionary`,
  `#whole` otherwise), and the writes are reapplied on R1; without a candidate (a cluster space until
  Task 19, below; since then a cluster commit whose pre-pass could not read its root) the preconditions are
  checked fully against R1. Within a group, each commit after the first is
  validated against the root the previous one built (R32). The round runner saves the candidate's maps with
  the written atoms before it takes the root lock (P4-47). Nothing of the application runs under the root,
  the saves included: `PBTypeRegistry tagFor:` reads a class-to-tag map filled at registration, and the
  large-value box test and the reapplication send no message to the value (P4-46). Test seams, per space and
  off by default: `PBDatabase >> verifyDelta:` (every delta validation checked against the full one), the
  commit trace, the round flag (P4-14) and `PBRootHeld`. The conformance scenarios run in the group mode too
  (`tests/conformance/concurrency_scenarios_group.sh`). Fix round 1: the diff and the save under the root read
  a top-level atom through the engine (`PBAtom _isAtom:`, `_pointerOf:`, `_tagOf:`); fix round 2 extends this
  to an atom at any depth of a value or a key (the canonical, wire, key and decode walks recognise it first, by
  class identity), so `tag`, `pointer`, `isKindOf:`, `isClassObject`, `respondsTo:` and `isPBReference` are
  not sent to it on the paths the probe drives (P4-46 lists them); the P-C probe takes the delta path and has
  nested-atom and atom-key cases. A commit
  over a `space.root` of version 5 or above was refused before its pre-pass (P4-53, lifted by Task 17: such a
  commit is now published). `tests/unit/prepass_behaviour.st` measures the
  protocol through the storage alone (queued commits, root locks, loads under the lock), and
  `delta_equivalence.st` draws wider pairs: key and value forms, boxed values, nested tuples, positional
  reads, roots replaced by another class, stale pre-passes, two-entry rounds, and atoms held inside values and
  keys.

- **Linked collections: nothing of the application under the root; `state` records** (phase 4, Task 9 fix
  round 1; `proto_db` rc6 P-C, base.py `__getattr__`, R47). The commit's validation and reapplication send no
  message to an application value or class under the root: the #rootPresence and #key checks compare the
  current value's class by identity with the base value's (no `typeName`, no `isKindOf:`), and the
  engine's maps and the replay store the canonical form the caller made (`_setAt:stored:`). The public
  `state` and `stateAt:` of a linked collection record the #whole unit of its root; the engine reads
  `_state` and `_stateAt:`. A read recorded after its transaction stopped being active records nothing
  and signals nothing (R47).

- **Linked dictionaries and hash dictionaries: intentions per version, persisted links** (phase 4, Task 9;
  `proto_db` rc6 R12, R18, R34, R40-R47, A-7, P-B, N5; decisions P4-35 to P4-45, retiring P4-29). A read of a
  collection root now records `#rootPresence` (the type name of its class) and answers the transaction's **linked
  copy**; on a `PBDictionary` or `PBHashDictionary`, `getAt:`, `getAt:default:`, `has:`, `setAt:value:` and
  `removeAt:` record the key's `#key` unit (a key the version wrote records nothing more), every other read
  records `#whole`, and every `setAt:value:`/`removeAt:` logs an intention (`_changes`). Written back to its own
  root, a linked version's intentions are reapplied per key on the current collection at commit, so
  read-modify-writes of different keys of one dictionary **compose** where Task 8 conflicted; a concurrent
  replacement by another class or a plain value conflicts on `#rootPresence` (`Root 'd' of database 'db' was
  changed by a concurrent commit (unit ROOT_PRESENCE)`), a changed read key on `#key` (`Key 'k' of root 'd' of
  database 'db' was changed by a concurrent commit (unit KEY)`). A linked version persisted anywhere but as its
  own root's linked write records its source root's `#whole` unit (A-7). A subclass that defines a listed
  operation (a `_bucketHash:` override included) is an object root (`PBLinking isFineGrained:`). Sets, counted
  sets, lists and repeated-keys dictionaries were linked but recorded `#whole` until Tasks 11 and 12 (Task 11
  lifted it for all but lists); a linked write over an indexed collection recorded or conflicted on `#whole` until
  Task 13. New module `src/protobase/linking.st` (`PBLink`, `PBLinking`); a transaction has the new state
  `#preparing` during its commit's preparation. New tests `tests/unit/precondition_dictionary.st` and
  `tests/unit/linked_collections.st`; 16 standalone scenarios left the pending list. The ERP demo's step 3
  (`examples/erp/3_tag.st`) now composes with the Python peer's tag, with no retry.

- **Roots and mutable cells under the precondition model; the blind-write merge retired** (phase 4, Task 8;
  `proto_db` rc6 R1-R3, R5, R8-R11, R13, R23, R55, D77; decisions P4-22, P4-28 to P4-33). Every read and write of a
  root or cell records a precondition in the transaction's read log, and the commit validates them all (roots
  first, then cells, in recording order) with rc6's conflict texts (`Root 'o' of database 'db' was changed by a
  concurrent commit (unit ROOT)`; `(unit WHOLE)`, `(unit CELL)`, `ROOT_NAMES`, `CELL_NAMES`). A root read records
  `#root` (an object, a plain value, an absent root as `#absent`) or `#whole` (a collection, until the linked
  collections of Task 9); `rootNames` records `#rootNames` and `mutableNames` `#cellNames`; `getMutable:` records
  `#cell`; `newMutable:value:` records `#cell` as absent; `setRootObject:value:`, `removeRootObject:`,
  `setMutable:value:` and `removeMutable:` record their unit with the base value, a write without a read
  included. So a blind write of a root or cell that another commit changed meanwhile **conflicts** where 0.5.0
  merged it or let the last writer win: a collection built from nothing, separately, or reused from another
  transaction replaces its root, compared with the base (R11). A commit drops a leftover `__intentLog` (R55) and a
  `__commitReport` it does not write (D77). New: `PBTransaction >> snapshotMutable:` (the base's value, not
  recorded), `PBSnapshot`/`PBHistoryEntry >> rootNamesAfter:` and `mutableNamesAfter:` (rc6's
  `iter_root_names(after=)`). **Removed, with no shim (P4-22):** `PBTransaction >> setRootObject:value:replace:`,
  `readSet` and `mutableReadSet` (the read log's `preconditions` replaces both); on collections `opLog`,
  `logComplete`, `isMergeable`, `rebaseOnto:`, `consumed` and `markConsumed`; the publisher's `_merged:onto:`
  and `_markConsumed`. `docs/deviations.md` retires "and merged" from the indexed collections entry, the
  mergeable-log and counted-set-log entries. The interop helpers compare `changed_<kind>` (a change applied
  through the current's mutators) where they compared `merged_<kind>`; the benches' blind profiles (`tx_workload`
  'blind', M3, VB5, the cluster m3 and vb5 profiles) are re-pinned (P4-32). `tests/unit/bytes_pinned.st` re-pins
  the segment its blind write changes (P4-31). Scenarios: standalone pending 52 to 44; actors passing 5 to 30,
  pending 1. At Task 8 the ERP tutorial's section 11 and the ERP demo's step 3 showed the conflict and the retry;
  since Task 9 (above) the demo's step 3 composes with no retry.
- **An atom belongs to the storage of the transaction that made it** (phase 4, Task 8 fix round 1; `proto_db` rc6
  `_save_atom`; decision P4-34). `PBTransaction`'s factories (`newList`, `newDictionary`, `newHashDictionary`,
  `newSet`, `newCountedSet`, `newObject:`) bind the new atom to the space's storage, and a new version of an atom
  (a collection mutator, `PBObject >> withAll:`, `with:value:`, `withParents:`) to the storage of the atom it
  derives from. Committing such an atom in another space is now `PBUserError` ("... belongs to another storage;
  atoms cannot move between spaces"), as rc6's `ProtoUserError`, where it was saved by the committing space; a
  saved atom of another storage is the same `PBUserError` where it was `PBValidationError`. An atom built with no
  transaction is still adopted by the storage that saves it. `docs/deviations.md` retires the entry "An atom has
  no transaction context"; the docs no longer describe the retired merge in the present tense, and the IVF lease
  rule in `docs/not-done.md` was marked for re-measurement, which Task 14 made (the rule is retired).

### Changed

- **The purity and root-held scopes are `ScopedValue` bindings; catch-alls see nothing of them** (phase 4, Task
  21, decision P4-100, superseding P4-73 and P4-74). `PBPurity extracting:` and `PBRootHeld during:` bind a
  `ScopedValue` (protoST 0.19.0), a class-side constant of each class, for the dynamic extent of their block;
  the guarded transaction reads and every extractor call read it, without a signal, and refuse with rc6's
  texts as before. An application's `on: Exception do:` around a read, a commit, `run:`, `newTransactionDo:`,
  a mutation of an indexed collection, an index build or a query now sees nothing and loses nothing; a
  retrying catch-all runs its block once. Inside an extractor, a transaction read is refused with
  `PBUserError`, which a handler cannot resume, so a catch-all there can no longer turn the refusal into a
  read. Removed with the notifications: `PBExtractionProbe`, `PBEngineProbe`, `PBInterceptionError`, the
  `#intercepted` transaction state, `PBRootHeld notHeldDuring:` and the rest of P4-74's interception
  machinery. `tests/unit/catchall_probes.st` checks the new behaviour (28 checks). On `bench/tx_workload.st`
  the change is within the noise (-0.5 % cycles); a guarded read costs 15 % less and an extractor call 20 %
  less in a micro-benchmark (Task 21; re-measured on an idle machine in Task 24: -0.6 %, -19 %, -22 %).

- **`semantic_loading` runs in three parts under the runner's cap** (phase 4, Task 4, decisions P4-15 and P4-23).
  `tests/unit/semantic_loading_part1.sh` and `part2.sh` replay the 130 recorded calls, 65 each, with their checks;
  `part3.sh` records the rc6 corpus and runs the corpus checks (9). `tests/unit/semantic_loading.st` still runs
  whole by hand (65 checks); the runner no longer runs it directly. The calls parts no longer skip without the rc6
  interop venv. `RUN_TIMEOUT` stays 600 s. `docs/not-done.md` lists the cost of `bench/semantic_read.st` query (b)
  under phase 7.

### Added

- **Verifier coverage of the spaces phase 4 writes** (phase 4, Task 24 fix round 1). New
  `tests/interop/st_reapplied_to_py.sh`: a space whose commits went through reapplication under forced overlap
  (written by `tests/unit/idx_weights_overlap.st`, 96 to 107 reapplied commits a run) passes proto_db rc6's
  verifier, and its dump equals protoBaseST's (`compare_dumps.py --exact`). `standalone_into_cluster.sh` now also
  compares the dumps of the converted cluster space, and `unique_index_bytes.sh` runs the verifier and the dump
  comparison over protoBaseST's space with a unique index; before, those two checked the content another way.
- **`PBST_SIM_SEED_SLICE=j/m`** (`tests/unit/_sim.st`, `PBSimSoak slice`): a soak of `PBST_SIM_SEEDS=n` per
  process can be split into m disjoint slices, slice j running a family's seeds j*n+1 to (j+1)*n of its m*n,
  so a deep soak of a slow family fits the 600 s run limit. `tests/unit/sim_soak_seeds.sh` checks the mapping,
  the disjoint halves of a split family and the refusals (red on the old `_sim.st`). With it, `sim_round_rules.st`
  ran 300 seeds (75 slices of 4) and `sim_permits.st` 300 (6 of 50), all passing.

- **The phase-4 checklists are closed in their final mode** (phase 4, Task 24). `PHASE4_FINAL=1` found eight rows
  their tasks had left open: three of `preconditions_checklist.tsv` (rc6 `test_every_table_row_has_a_scenario`,
  `test_concurrency_scenarios`, `test_protocol_version_17`), three of `queries_checklist.tsv` (the indexed-root
  tests of `test_indexed_roots.py` and `test_index_weights_concurrency.py`) and two rules of
  `precondition_rules.tsv` (P-A, R70). The scenario rows name the checks that already ran (labels added to
  `concurrency_scenarios.st` and `concurrency_scenarios_cluster.sh`); `cluster_messages.st` ports rc6's
  `test_protocol_version_17` (a query message carries v 17; v 15 and 16 are refused; red on a decoder that
  accepted them); the two indexed-root rows of `test_indexed_roots.py` name `idx_indexed_roots.st`, whose writers
  read linked roots since Tasks 9-13 (its header said otherwise);
  `test_weights_are_exact_after_concurrent_merges_and_retries` is ported with rc6's forced overlap by the new
  `idx_weights_overlap.st` (fix round 1): six workers' changes made in steps whose transactions all open before
  any of them commits, so every commit but a step's first meets a newer root; it asserts that the reapplication
  path ran (the space's commit trace counts the `#reapplied` events: 97 in 120 changes) and that every index's
  weights are exact on every snapshot, and it fails without the overlap (0 reapplications) and on a mutant that
  drops the reapplied index delta; P-A names `serializability.st`; R70's sixth item, that a compaction must keep
  the base of every open transaction readable, was missing from the concept page and is added, and
  `tests/docs/r70_documentation.sh` checks all six. `rc6_sections.tsv`'s phase-4 rows now name their tests
  (`cluster.messages`: `tests/conformance/messages.st`; `concurrency_scenarios.json`: `concurrency_scenarios.st`,
  which pins the same digest; `frozen/v6-catalog`: `root_format7.st`), and `rc6_sections.sh` checks a phase-4 row
  as a phase-1 row (it required `-`).
- **`tests/unit/scoped_isolation.st`: the purity and root-held bindings do not cross a concurrency boundary**
  (phase 4, Task 24, decision P4-100). Neither `PBPurity extracting:` nor `PBRootHeld during:` is seen by an
  actor message sent from inside its block, a `thenDo:` or timer callback, or a message waited for while it is
  live; a reader actor asked from inside an extractor reads through the same transaction unrefused; a reader
  actor asked while a commit round holds the space root does not see `isHeld`. A deliberately process-wide
  variant, defined in the test, is seen leaking on every run; `scoped_isolation_one_worker.sh` runs the file
  with `PROTOST_WORKERS=1`. 25 checks.
- **`read_data_file` reads the file, by open-then-verify** (phase 4, Task 21; `proto_db` rc6
  `modules/base.py:153-200`; decision P4-99, retiring P2-4's refusal). After the path checks the file is opened
  with `#(#read #nonBlocking)`, so a FIFO cannot hold up the open; an open file that is not a regular file is
  `PBValidationError` "... is not a regular file"; its real location is taken from the descriptor and checked
  against the module's directory again (where the platform cannot tell, the real path after the open must name
  the very file opened: "... changed while it was opened"); the content is read from that descriptor. A missing
  file raises the open's `FileDoesNotExist`. The five `protost-fd` rows of `tests/unit/registry_checklist.tsv`
  are ported (`tests/unit/base_module.st`, and `tests/unit/base_module_swap.st`, whose swap between the check and
  the open is made by a seam, never by timing).

- **Cluster protocol 17, rc6's message vectors, the concurrency scenarios in cluster mode** (phase 4, Task 20;
  `proto_db` rc6 D75, R51, R60; decision P4-97). `PBClusterMessage protocolVersion` is 17, rc6's: the records a
  message carries may be format 8 (at DEPTH 0 no record bytes are shipped, so rc6's rule for a receiver that
  writes records into a segment it did not create has no receiver here; Phase D). A node of 17 and an rc6 node
  read each other's messages, and both refuse 14, 15 and 16 by their version, both ways, with real readers
  (`tests/interop/protocol_refusal_both_ways.sh`: proto_db rc4, rc5 and rc6, protoBaseST 0.5.0 and protoBaseST at
  protocol 16). `tests/conformance/messages.st` decodes every rc6 frame as a receiver does and re-encodes it
  byte for byte, and refuses each rc6 `invalid` message vector for its own fault with rc6's text; the rc4 frames
  stay decode-only history (`decodeRecorded:protocol:` reads 14, 15 or 16); `cluster.st` checks both editions.
  rc6's `message-version` expected difference is removed (`rc6_invalid.st`: 70 of 71, one expected). Fixed,
  found by the rc6 vector `message-not-a-map`: a body that is not a map is refused naming the Python type, as
  `proto_db` does (`got list`, not `got Array`). `tests/conformance/concurrency_scenarios.st --mode cluster`
  (`concurrency_scenarios_cluster.sh`) runs rc6's 96 scenarios on node n0 of three in-process coordinators over
  one directory, on a frozen clock (the coordinator's `#clock` option, rc6's `FakeClock`), and checks that no
  scenario step ran a recovery round: ran 91, pending 0, n/a 5 (P4-10). The checklist row
  `test_replicate_no_longer_carries_pred_committed` is ported (`cluster_messages.st`).

- **The cluster under the precondition model: protocol 16, version-7 roots, acceptor log format 3** (phase 4, Task
  19; `proto_db` rc6 R38, R51, R63, R65; decisions P4-94, P4-95). A cluster commit's pre-pass runs in the caller,
  against the newest committed root the node knows (`PBObjectSpace >> _publishedRecordFor:` answers
  `_committedRecord`, rc6 `current_root`), and its round validates by the diff and reapplies under the write
  permission when it builds on another root; in cluster mode only, a `PBUnexpectedError` reading that root makes
  the full check run under the permission (`PBTransaction >> _prepassUnavailable:`, rc6 `_prepass_unavailable`).
  So a cluster commit that adds an index over a root another commit changed catches up in the pre-pass instead of
  conflicting on the whole root. Every root a cluster round builds is version 7 or above (`PBClusterRound >>
  _versionOver:`), carried on the wire as a fifth item (`PBClusterMessage protocolVersion` is 16;
  `readableRootVersions` is 2 to 8), logged as kind-7 entries, the log header raised to format 3 and synced before
  the first one (`PBAcceptorLog >> _append:sync:`), and persisted at the highest of its version and the current
  root's (`PBSharedTier >> persist:`). The refusals of roots of version 5 to 8 are lifted (`round.st`, `tier.st`,
  `rootlog.st`, `log.st`) and `PBFormat writeRefusalFor:` is retired; a node still refuses every write once its
  persister met a root or segment above 8. A standalone space of any readable version, protoBaseST-written or
  rc6-written, is brought into a cluster as it is again. A conflict a round answers with its permission kept keeps
  its unit and database (`PBConflictError >> asHeld`). `run:retries:backoff:` records each conflicted attempt
  while the space traces its commits (`#attempt`). The rc4 message vectors are decode-only history
  (`PBClusterMessage decodeRecorded:protocol:`); at 16, rc6's `message-version` vector was an expected difference
  and a reader of 14 or 17 refused a message of 16, both ways (Task 20 moved the cluster to 17, above). The
  cluster checklist is pinned at rc6 (299 rows; `test_replicate_no_longer_carries_pred_committed`, which asserts
  17, was deferred to Task 20 and is ported there). rc6's cluster concurrency tests are ported where the
  shared-tier cluster has the property (P4-95): concurrent adds to one existing CountedSet from three nodes
  compose, rc6's contention workload, a stale read before the release, blind adds on one, two and four nodes,
  blind adds from three nodes under seeded drops, duplicates and a partition (the lease held by one node at a
  time, no add lost or applied twice, every acknowledged add durable across a restart of every node), rc6's drift
  ratios 1.5 and 2.9; the overlapped append, the records kept with their roots, the object store and pipelined
  permits stay n/a (Phase D). A recovery's acceptor learning stays asynchronous, by choice (P4-96). A protoBaseST
  0.6.0 node does not form a cluster with a 0.5.0 node (protocol 14). New tests:
  `tests/unit/cluster_preconditions.st` (rc6 `test_cluster_preconditions.py` on the shared tier, and the wire,
  protocol and log-format rows), `tests/unit/cluster_counted_set_faults.st` (rc6
  `test_random_fault_schedules_keep_the_lease_and_the_data_safe`; since the re-review its error-class check also
  requires a failed add with a class to check on some seed, and its error-class, beliefs-on-two-nodes and
  plant-on-every-node checks were each shown red by a mutant), `tests/interop/rootlog_v3_both_ways.sh`,
  `tests/interop/protocol_refusal_both_ways.sh`; cluster modes in `purity_under_root.st` and
  `linked_collections.st` (three nodes, the concurrent commit on another node); the round-robin fairness family in
  `sim_leases.st`. Fixed: `cluster_reads_restarts.st` read the held-hearsay count before the acceptor actor had
  handled the recovery's learning (once in 24 runs under load); it now waits for it.

- **rc6's concurrency scenarios across runtimes, in both roles** (phase 4, Task 18; `proto_db` rc6 R60, R61;
  decision P4-93). New tests `tests/interop/concurrency_scenarios_crossed_part1.sh` to `_part4.sh` and
  `concurrency_scenarios_crossed_summary.sh`, over the harness `concurrency_scenarios_crossed.sh` with
  `py_scenario.py` (rc6's own scenario runner, imported through the extraction recipe) and `_st_scenario.st`:
  every scenario on a space rc6 builds, Python A with protoBaseST B and the reverse, each step a process run to
  completion, the state or the conflict unit checked as rc6's exact JSON text. 186 crossed runs pass (92 and 94
  per role); the six roles where protoBaseST would write a RepeatedKeysDictionary are excluded and measured
  (P4-10); the summary lists, per unit class, the crossed scenarios that exercise it, all 14 classes. The scenario
  interpreter now spells rc6's `RepeatedKeysDictionary.get` (an alias of `get_at`) as `getAt:`.

- **The serializability checker and delta equivalence over every operation** (phase 4, Task 16; `proto_db` rc6
  `test_serializability.py`, `serial_model.py`; decisions P4-88 to P4-91). New `PBTransaction >> committedVersion`
  (the version a commit published, nil before or without one: rc6's `committed_version`). New tests:
  `serializability.st` (four actors run 1600 seeded programs over every operation of the closed list; the history,
  in commit order, replayed serially gives the same reads and the same final state; free runs with the published
  R0 and overlapped ones with a stale R0, the delta validation verified), `serializability_persist.st`
  (collections persisted in another root, nested or wrapped) and `serializability_plants.st` (16 defects planted
  in the run's own space, `PBObjectSpace >> _plant:`, a test seam: each is rejected naming the seed and the
  mismatch). `delta_equivalence.st` keeps its 2600 pairs and adds pairs over every operation and down the delta
  check's fallbacks; with `delta_equivalence_slice_1.st` and `_2.st` the delta checks compared with the full
  validation pass 10 000, a total `delta_equivalence_floors.sh` holds (it pins the three files and their floors).
  Each plant run must fail with the rejection it expects.

- **Positional access on keyed trees and the structural diff** (phase 4, Task 7; decision P4-27). `PBDictionary >>
  keyAtPosition:` and `positionOf:` (0-based, a negative position from the end, O(log n) by the node counts;
  `PBDictionary` only, as rc6's `Dictionary`; rc6 R17, A-4); their recording is Task 9's. New module
  `src/protobase/treediff.st`: `PBTreeDiff` (`sameSubtree:as:`, `changedKeysFrom:to:`, `changedEntriesFrom:to:`,
  `changedBucketMembersFrom:to:elementOf:`, `changedPositionsFrom:to:stop:`), rc6's `diff.py`, which skips shared
  subtrees by pointer, unloaded, and walks subtrees equal by value. `tests/interop/tree_diff_identical.sh` checks
  the changed keys against rc6's on 200 seeded pairs of trees rc6 wrote. The scenarios
  `key_at_position_takes_the_whole_collection` and `position_of_takes_the_whole_collection` now pass (pending 52).
- **Units, tokens, the read log and the conflict's unit** (phase 4, Task 6; decisions P4-6, P4-24 to P4-26). New
  module `src/protobase/preconditions.st`: `PBUnit` (rc6's 14 unit kinds, `kindName`, `asDictionary` in the
  scenarios' notation; a key is identified by its order key, so `10` and `10.0` are one unit of two forms),
  `PBKeyRange` (`includesOrderKey:`), `PBTokens` (`of:`, `same:as:`; the token `PBTransaction` used to compute as
  `_tokenOf:`, moved unchanged) and `PBReadLog`, an immutable log with the first-observation rule, the escalation
  of a root to `#whole` after 1024 fine units or ranges (`escalationLimit`, R66), ranges that widen,
  `caughtUp:expected:` (`indexCatchUpRounds` 3), and `PBReadLog record:expected:in:` / `recordRange:covers:in:`
  for a log held in an Atom, which compute an escalation's base token once, outside the compare-and-swap.
  `PBConflictError` gains `unit`, `database` and `text:unit:database:`; at Task 6 the commit named the unit it
  compared (`#root`, `#whole` of a collection root, `#cell`) and the database (Task 8 replaced that commit,
  P4-26). 24 standalone concurrency scenarios now pass (pending 78 -> 54). Tests:
  `tests/unit/precondition_units.st`, `tests/unit/read_log.st`; 17 checklist rows ported, rules R6 to R9 and R66
  covered.

- **The concurrency contract vendored, with protoBaseST runners and exact pending lists** (phase 4, Task 3).
  `tests/conformance/fetch_concurrency_scenarios.sh` vendors `proto_db` `v2.0.0rc6`'s
  `concurrency_scenarios.json` (96 scenarios, 37 rows) into `tests/conformance/vectors-concurrency/`, with
  rc6's own text of the 40 expected states and of 10 probes (`state_texts.tsv`, written by rc6's runner code
  through the extraction recipe), pinned by count and SHA-256; a second run is byte-identical.
  `tests/conformance/concurrency_scenarios.st` runs the scenarios in protoBaseST (standalone mode;
  `_scenario_ops.st` ports rc6's `build`, operations, `describe` and `_text`, self-tested against rc6's texts
  first). It ran 91 scenarios, 78 pending, 5 not applicable (P4-10). `concurrency_scenarios_pending.tsv`
  lists the pending ones by mode, each routed to the task that makes it pass. `tests/interop/py_case.py` runs
  under rc6: its `replace` steps assign a new collection (R11). `concurrency_cases.json` holds rc6's
  re-recorded outcomes, pinned by count and SHA-256 in `concurrency.sh`. That script reproduces them, and
  holds its 62 crossed runs until protoBaseST publishes version-7 roots (Task 17). `concurrency_actors.st`
  checks the 31 cases against rc6's outcomes, 5 passing, with `tests/interop/concurrency_pending.tsv` as the
  exact list of the 26 others. In both lists, a listed entry that passes fails the run, and so does an
  unlisted failing one.
- **Phase 4 checklists, rule map and rulings** (phase 4, Task 2). `tests/unit/preconditions_checklist.{tsv,sh}`
  lists the 498 `proto_db` `v2.0.0rc6` test functions of the precondition model (468 deferred to tasks of the
  plan or to phases 5 and 7, 30 not applicable, 0 ported yet); `tests/conformance/precondition_rules.{tsv,sh}`
  maps its 123 rules (115 planned, 2 deferred to phase 5, 6 not applicable), and is strict only under
  `PHASE4_FINAL=1`. `queries_checklist` lists the files rc6 changed at
  `v2.0.0rc6` and re-routes three rows about the retired merge to Task 13. Rulings P4-1 to P4-22 are in
  `docs/decisions.md`. `cluster_checklist.tsv` names the check label Task 1 had renamed.

### Fixed

- **No application code runs to build an error text under the write permission** (phase 4 final review; rc6
  spec P-C; decision P4-101). The refusal of an atom of another storage, which a cluster round with no pre-pass
  candidate meets in its save under the write permission, sent the atom's `printString`, and so the
  application's `printOn:`. It and the texts built on corrupt data under the root now name an atom by the
  engine's reads, as rc6's `<type oid=...>`, or `<type stub at pointer>` for a stub, which is never loaded to
  be described (`PBCodec _pyAtomRepr:`; the refusal of a damaged record names the stub its load is checking,
  so it cannot load it again); `PBCodec _pyRepr:`, `PBKeys _preview:`
  and `PBUnit >> printOn:` recognise an atom first, at any depth. Probed in `tests/unit/cluster_preconditions.st`
  (three nodes, R0 unavailable) and `tests/unit/purity_under_root.st`. Since the re-review: an atom with no oid
  yet is `<type oid=None>`, as rc6's `Atom.__repr__`, and naming it no longer draws an oid
  (`PBAtom _knownOidOf:`); an opaque atom is `<OpaqueAtom type at pointer>`, rc6's `OpaqueAtom.__repr__`; the
  refusal of an unsaved atom as a reference (`PBCodec _pointerRefOf:`), the tree and bucket refusals of
  `avl.st` and `collections.st`, the legacy datetime's equality text and an intention conflict's own text
  name an application object by the engine's reads too. The sweep covers the modules that run under the
  root or the permission, not the cluster modules (P4-101 lists them). `tests/unit/atom_repr_engine.st`
  (15 checks, red before the fix). The P-C probe collections of `tests/unit/linked_collections.st` also
  fail on `=`, `hash` and `printOn:` while validating (ledger 125; red with each sent by a mutant engine).
- **`PBCodec`'s table of field indexes is set once at load and written nowhere else** (re-review N7,
  decision P4-103): kept a `Dictionary`, as an immutable tuple form measured about twice as slow on the
  codec's hot read; `tests/unit/codec_field_indexes.st` pins its one writer.
- **The final review's engine fixes** (phase 4 final review). A record a conversion makes
  (`_pbMigratedWithState:`) and the index set a collection derives (`PBIndexSet >> _withRoot:`) now belong to
  the storage of the atom they come from (P4-34), as every other new version does. A reference whose tag
  cannot be written is refused for its tag before the depth of the value is checked, rc6's order
  (`core/codec.py` `_encode_tree`). The acceptor log, not every framed log, raises its header to format 3
  before its first versioned entry (`PBAcceptorLog >> _append:sync:`, rc6 `rootlog.py` `_write`).
  `rootNames` and `mutableNames` refuse to run inside an extractor, as the other reads do. A fine unit kind
  with no structural diff is a defect signalled by `PBDeltaPlan`, not a silent fallback. The engine's own
  dictionary writes (`_engineAt:put:`, `_engineRemoveKey:`) build one version, not two, and refuse a linked
  version. The codec reads a value's fields by indexes computed once at load. The reapplication's prepared keys
  and intention conflicts moved to `src/protobase/reapply.st` (P4-102).
- **The final review's test fixes** (phase 4 final review). Waits whose answer was discarded are checks or stop
  the file with a named error; one of them, in `cluster_commit_path.st` (4), compared the whole trace's permits
  with 1 and had timed out unseen on every run (the file now takes 42 s, not 101). Conflict checks name their
  unit and database (`tx_mutables.st`), `unique_index.st` matches rc6's message, the intention contract counts
  the seeds that took the reapplication branch, the `#records` P-C probe runs with the delta verification off
  and on, and two linked list appends commit in one gated round (`precondition_list.st`). The delta
  equivalence runs in six files (P4-88). The group mode is one helper, `tests/unit/_group_mode.st`. A test's
  own temporary directory is removed by the test in an `ensure:` block (`root_format7.st` at its end: its
  top-level method patches cannot sit in a block). `cluster_commit_path_interleaving.st` makes Task 1's
  closed-round interleaving and the `#hung` branch deterministic tests. `concurrency_actors.st` and
  `semantic_write_gate.st` fail with exit 1 on a failed check, and a stray `PBST_SIM_SEED_SLICE` is refused.
- **The final review's conformance and interop fixes** (phase 4 final review). The cluster scenario mode counts
  the replications from after the seed (each published commit must be replicated), names each scenario on
  stderr under a 300 s bound, stops the nodes a partial start left running, and fails a scenario whose cluster
  did not stop cleanly. The pending list refuses an unknown mode, and the two vendored copies of rc6's
  scenarios must be byte-identical. `messages.st` checks rc4's invalid vectors against rc4's own texts;
  `rc6_framing.st` re-encodes a root rc6 wrote; `unique_index_bytes.sh` compares the persisted field order in
  both directions. `protocol_refusal_both_ways.sh` skips only the legs whose commit or tag is missing. The
  interop scratch directories and the scenario spaces go under `$WORK/scratch`, else the directory's `out/`.
- **`bench/run_cluster.sh` no longer names a merge in its legend** (phase 4, Task 24): the build stage holds
  validation, the path copy and the new root since the merge was retired (Task 8).

- **`bench/run_tx.sh` runs again on proto_db rc6** (phase 4, Task 24). The proto_db side of the blind profile,
  `bench/py_tx_workload.py`, still passed rc4's `replace=True` to `set_root_object`, which rc6 removed (rc6
  section 10), so the bench stopped with a `TypeError` before it measured anything once the interop venv moved
  to rc6 (Task 17). The call now writes the root plainly, which in rc6 is the R11 replacement compared against
  its base, the rule protoBaseST follows: both sides of the blind profile now retry an overtaken commit. New
  `tests/interop/bench_py_tx_workload.sh` runs the script once on the reference and checks that its 12
  profiles verify, so a reference move cannot break the bench unnoticed again (red on the old script).

- **`examples/cluster/14_three_nodes.st` no longer depends on which member joins first** (phase 4, Task 24).
  Its check "no rejoin needed a ballot" failed under load: 42 of 608 runs beside six heavy test files (load
  average about 9 on 12 cores), the failure Task 21 saw once. The cause was the example's order, not the
  engine: it read the space (`listDatabases`) before waiting for every member to join, the read took a term,
  and a member whose first start was still gathering then saw that term and completed by a ballot round
  (`proto_db` rc6's "rootless" case of `_rejoin_decision`, which it documents as intended). The read now
  follows the wait; 342 runs of the fixed example and 181 of a diagnostic copy, under the same and a heavier
  load, 0 failures. Chapter 14 quotes the new order
  and explains it. `tests/run_tests.sh` now shows, under a failed test's FAIL line, the lines the test printed
  that start with "FAIL", so a failure seen once names its check (`tests/runner/selftest.sh` checks it).
- **Check (5) of `cluster_commit_path.st` crashed when a worker outlived `settle:`'s 120 s bound**
  (`SubscriptOutOfBounds: Array>>at: index 3 out of range 1..2`, 38 of the 600 runs at `2 x nproc`):
  `CommitKit >> settle:` answers `{ #hung. aClassName }`, and the check indexed a third element. Such an
  answer now counts as an error naming it, so the check fails with
  `'a worker of (5) answered #(''hung'' ''TimeoutError'')'`. The bound is unchanged (a liveness bound, the
  maintainer's call). Red first with the kit's `limit:` seam forcing the timed-out answer.
- **Check (9) of `cluster_commit_path.st` read the round's permission from the round's state after the
  send paused**, and a round that ended meanwhile had cleared it (`doesNotUnderstand: isValidAt:
  (receiver: nil)`, 1 of the 600 runs; reproduced deterministically by closing the round on its runner
  after the pause). The seam now records the paused send's permission (`RoundSeam >> paused`, a Future
  `SeamRound >> _send:` resolves with `aReplicate permission` when it defers the send), and (9) waits on
  and asserts that record. Under the overload, a commit of (5) may still end unknown, or in a conflict that
  outlives its 60 retries (3 of the 600 runs and 1 of the 200 below); (6) agrees with each outcome, and both
  are specified results of a cluster commit whose lease window the scheduler takes.
  After the two fixes: 199 of 200 runs beside 12 load processes, 6 at a time, passed; the failure
  was one such conflict.

### Notes

- **`tests/unit/cluster_commit_path.st`: the "PBFileStorage: a write is in progress on this storage" failure
  is unreproduced on main's code** (phase 4, Task 1). With a075d2c (check (2) after `sync:`) and the 0.5.0
  `unlockRoot` release, it failed 0 times in 820 runs: 200 beside 12 (`nproc`) CPU-bound protoST
  processes, 6 runs at a time (load average 38-55 on 12 cores); 600 beside 24 (`2 x nproc`), 8 at a time
  (load average 75-95); 20 beside 24, one at a time. No run's stderr named a write in progress or
  `unlockRoot`. Every sender of a storage write runs on the space's round runner, except check (2)'s own
  writes, which `sync:` orders after the persister's last write. No code change.

### Documentation

- **The final review's documentation fixes** (phase 4 final review). The protoCore requirement reads as protoST
  0.19.0's, tested only on 3.7.1; stale counts (the queries and cluster checklists, the real-process tests),
  floors, line references and "until Task N" texts in the docs and bench headers are brought to the release;
  chapter 6 and its example show a string of 255 characters, stored in place, against one of 256; the rewritten
  M3 and VB5 bench profiles are listed as unmeasured in `docs/not-done.md`; decisions P4-60, P4-77, P4-82 and
  P4-95 carry dated notes, and the phase plan an erratum on its checklist routing.
- **Phase 4 verified** (plan Task 24). The strict checks pass: `PHASE4_FINAL=1` on every checklist,
  `precondition_rules.sh` and `rc6_sections.sh`, with the closed phases' checklists in their final modes; no row is
  deferred to a task of this phase (rows deferred to phases 5, 6 and 7 stay), and the concurrency pending lists
  hold only the five P4-10 `n/a` rows per mode. The default suite (494 passed, 0 failed, 0 skipped), the
  real-process cluster tests, the timer audit (81 files) and the seeded simulator soak all pass; the figures are in
  Requirements, above. Found and fixed on the way: `examples/cluster/14_three_nodes.st`'s order dependence, the
  runner's silent check names, the rc4 call that broke `bench/run_tx.sh`, and `bench/run_cluster.sh`'s legend.

- **The benches re-measured at the end of phase 4** (Task 24), on an otherwise idle machine, in
  `docs/deviations.md`: `bench/run_tx.sh` against `proto_db` rc6 ("Commits per second"), `bench/run_cluster.sh`
  ("Cluster mode: commits per second"), `bench/run_semantic_read.sh` (workload (d) with 8 calls: one call takes
  about 4.7 s, so 1 000 under `perf stat -r 3` would take hours), and P4-75's quiet re-measure of the ScopedValue
  scopes (P4-100: -0.6 % cycles on the transaction bench, -19 % per guarded read and -22 % per extractor call
  against the P4-74 tree). No speed claim is made; no published `proto_db` figure measures the precondition model
  either (rc6 `performance.rst`).

- **Learner review of the precondition chapters** (phase 4, Task 23, decision P4-98). Two subagent personas
  reviewed the concept page and storage chapters 5 and 6; the maintainer has not. The pages gain a words list, the
  Writes row for a linked collection, the pitfalls of reads, nested values and collections carried across
  transactions, and each chapter's setup; "changed and changed back" holds for values stored in place, not for a
  record, a collection, or a string or byte array of 256 or more under a `PBDictionary` key (as in `proto_db`);
  chapter 6's program has 20 checks; chapter 5's program has 23 checks. Reports and dispositions:
  `docs/tutorial/reviews/2026-12-phase4.md`.
- **The precondition model, final pass** (phase 4, Task 22). The concept page and storage chapters 5 and 6
  are no longer drafts: their programs run (the pending guards are removed). Every page that still taught
  the merge, "last writer wins", conflicts per root, format-4-only writes or the lease sizing of an
  in-build IVF retrain now states the current behaviour: README, the tutorial, the query guide, the
  GemStone and Soil chapters, the examples' READMEs, `reference.md` (the closed list of writes under
  protoBaseST's selectors) and `not-done.md` (value classes, P4-3). It supersedes the pending-program
  note of the draft entry below.

- **Draft of the precondition model** (phase 4, Task 5). New concept page `docs/concepts/08-preconditions.md`
  (the model, the closed list of operations, the patterns and the limits). Tutorial chapters 5 and 6 rewritten
  as drafts for 0.6.0; chapter 6 is now "Writing without reading" (P4-18). Their programs skip as pending
  phase 4, so `05_transactions_and_conflicts.st` and `06_blind_writes.st` no longer check the 0.5.0
  behaviour until the guards are removed. Glossary: base version, current version, intention, linked
  collection, precondition, unit.

## 0.5.0 (2026-12-23)

protoBaseST 0.5.0 is phases 1 to 3 of the
[rc6 parity programme](docs/superpowers/specs/2026-12-18-rc6-parity-design.md): it reads every database
`proto_db` `v2.0.0rc6` writes (formats 2 to 8), the runtime registry and the semantic layer included, and the
semantic layer is read only. It writes format-4 spaces only; writing format-7 spaces waits for 0.6.0, semantic
writes for 0.7.0 and the agent's writing operations for 0.8.0. It is the FAST milestone. The 0.4.1 entry
reserved the number 0.5.0 for the explicit-state migration; the approved rc6 parity design (section 9) and the
maintainer's instruction of 2026-12-22 supersede that, and the migration takes a later number when protoST 0.18.0
ships.

### Requirements

- **protoST 0.17.0, protoCore 3.6.1 and protoIO 0.7.1**, unchanged from 0.4.1. Phases 1 to 3 add no probe to the
  floor check (`src/protobase/floor.st`); its refusal now reads "protoBaseST 0.5.0 requires protoST 0.17.0 or
  later (protoIO 0.7.1); this protoST lacks ...".
- **Tested on:** The full suite on the release's code (commit d7ddd52, before the version strings changed)
  passed 432, failed 0 and skipped 1 (the numpy interop test) on protoST 0.17.6 with protoCore 3.7.1. On the
  floor, protoST 0.17.0 built with protoIO 0.7.1 and run on protoCore 3.7.1, a subset passed (177, 0 failed):
  the unit tests phases 1 to 3 added or changed, the conformance files, the rc6 comparisons, and the model,
  query and tutorial examples. The full suite was not run on 0.17.0, and nothing was run on protoCore 3.6.1.
- **The rc6 comparisons** need a Python with sqlite3 and the rc6 venv (`tests/interop/setup_venv_rc6.sh`).

### The semantic layer, read side (rc6 parity, phase 3)

protoBaseST reads `proto_db` v2.0.0rc6's semantic layer: the catalog a version stores, its statements and
migrations, entity versions and their roles, valid time and lineage, semantic queries with their aggregates,
refusals, caveats and diagnostics, the agent's read operations and the model view the tutorial's model track
uses. Every answer is checked against rc6's: rc6's own tests and corpus are recorded with the pinned rc6 venv
(`tests/interop/setup_venv_rc6.sh`) and replayed here, compared strictly. Nothing in this release writes semantic
state: declaring, accepting, installing and the agent's writes are phase 5 (`docs/not-done.md`). Decisions P3-1
to P3-50 are in `docs/decisions.md`; every departure from rc6 is in `docs/deviations.md`.

**Values and evaluation.**

- **Exact Decimal arithmetic** (`PBDecimalMath`, `src/protobase/decimalmath.st`, P3-1, P3-10): `+`, `-` and `*`
  in rc6's exact context, `/` at 28 digits rounded half even, the rounding into Python's default context
  (`fixed:`, `negated:`), Integer coefficients only; a trapped condition is `PBDecimalTrap` with Python's class and
  text. An infinite, NaN or Float operand, or a decimal outside Python's range, is `PBValidationError`; an exact
  sum past 2,000,000 aligned digits is `PBNotSupportedError`. `tests/unit/decimal_math.st` checks 2624 cases
  recorded from Python (`tests/conformance/vectors-decimal/`).
- **Expression evaluation** (`PBExpressionEvaluator`, `PBExpressionReader`, `PBKinds`, `src/protobase/evaluate.st`):
  rc6's normative evaluation of a tree on one element: exact arithmetic ("division by zero in '/'", never an
  infinity), D28's comparisons, two-valued logic, paths through handles and version-bound references, `via` and
  bare roots, the five aggregates, absent, unknown and no value as rc6 propagates them, and the agent-query rule
  that refuses a comparison across kinds. `tests/conformance/rc6_expressions.st` passes the 119 expression vectors
  of the rc6 manifest; `tests/unit/expression_evaluate.st` ports rc6's evaluation tests.
- **Computed attributes and aggregates are evaluated when read** (P3-20, which ends P2-15): through a view, an
  entity version and `PBResolution`, their cells read through a `PBReadContext` (`src/protobase/resolution.st`),
  an attribute the record does not hold read through the registry's definitions as rc6's `RegistryReader.default`
  reads it (a Field without a default passed over, a cycle refused with rc6's text), under a query's periods
  (`reading_periods`) and the session's migrated names (`reading_migrated`: a field a migration moved, by storage
  key or alias, is read as rc6 reads it). A computed value defined in Python has a Smalltalk spelling
  (`PBComputedDescriptor named:languages:with:`, S3-P, P3-11) and reading it is `PBNotSupportedError` (P3-4).
  `tests/unit/descriptor_resolution.st` and `tests/conformance/vectors-computed/` compare every computed read with
  rc6's; `tests/interop/rc6_python_computed.sh` checks the refusal over rc6's fixtures.

**The catalog, statements and migrations.**

- **The catalog model, the composition and the canonical form** (`PBCatalogModel`, `src/protobase/catalogmodel.st`;
  `PBComposition`, `src/protobase/compose.st`): `fromAtoms:` reads a stored catalog as rc6's `from_atoms` and
  checks it as `check_model` (a malformed one is `PBCorruptionError`), `canonicalBytes:` writes rc6's canonical form
  byte for byte, and `composeModules:`, `compose:` and `describe:in:` compose and read a model with rc6's texts and
  key order (`PBItemMap`, `src/protobase/itemmap.st`; P3-12). `tests/unit/catalog_model.st` replays every call
  rc6's tests make into the composition (`tests/conformance/vectors-compose/`); `tests/conformance/rc6_canonical.st`
  reaches the canonical vectors of `catalog_database`, `uml`, `keys_lifecycles`, `statements`, `promote_note` and
  `data_extensions`; `tests/interop/rc6_compose_describe.sh` answers the corpus's 1646 describes.
- **Statements as of a version** (`PBStatements`, `src/protobase/statements.st`, P3-13): the statements in force,
  the qualified views (notes, conflicts, hidden labels) and their composition over a code model (data extensions and
  types, definitions, labels, defined concepts, rule levels, migrations), with rc6's corruption checks.
  `tests/unit/statements_read.st` replays the 804 calls rc6's tests make into these functions.
- **Migrations at read time** (`PBMigrations`, `PBConversionReader`, `src/protobase/migrations.st`, P3-14): a record
  is converted to the shape its type's migrations declare when it is read (rename, change_type, attribute_to_role,
  relation_to_relationship, promote_note); describe's `migrations` list, retired elements and the subject's type.
  `tests/unit/migrations_read.st` replays 455 recorded calls; `tests/conformance/rc6_migrations_read.st` reaches the
  `migrations` canonical vector.

**The semantic session and entity versions.**

- **The loading rule** (`PBSemanticStore`, `src/protobase/semstore.st`; `PBSemanticSession`,
  `src/protobase/semsession.st`; `aSnapshot semanticSession`): a version's catalog is verified as rc6's
  `verified_model` verifies it at the session's first read (F27). The session answers `catalog`, `describe:`,
  `describe:qualifiers:`, `statementView:`, `verifiedQueriesOf:`, `listEntities` and `listEntities:` (case folded as
  Python's `str.casefold`, `PBCaseFolding`, 1557 code points of Unicode 16.0.0), `version`, `reports`,
  `writeReports`, `verbalization:` and `validAt:` (a new session at a date, P3-22). `PBSemanticSession on:`
  refuses a database or a space with rc6's text; a transaction's session is phase 5. `tests/unit/semantic_loading.st`
  replays the 130 calls rc6's tests make into the store and session.
- **What is kept** (P3-18, P3-50): a verified model is kept in the space under the immutable roots it was verified
  from (rc6's `_VERIFIED`, 64 entries, a refusal never kept), and a session keeps its schema and migration items;
  every other answer is computed when asked (P3-13). `tests/unit/semantic_verified_memo.st` checks each kept value
  against a fresh one.
- **Entity versions** (`PBEntityReader`, `PBEntityVersion`, `PBSchema`, `src/protobase/entities.st`; P3-19, P3-20,
  P3-39, P3-44, P3-46): `versionAt:` reads a cell's record converted by the migrations in force; `attribute:of:` and
  the version's unary messages read in rc6's order (a retired name refused, an alias read as its element, a
  defined or data-declared concept evaluated, a field through the registry with its default, UNKNOWN and NO_VALUE
  as themselves), with rc6's implicit parents (D110). `at:` takes a String or a Symbol and refuses an empty or
  `_`-prefixed name with rc6's text, and `attribute:` checks the name as `at:` does. `navigate:from:` is rc6's
  `Operations.navigate`: a one end answers the version its stored value designates (a version-bound reference's
  bound version, `isBound`), a many end a `PBMembers` (1-based `at:` on an ordered end, rc6's position texts,
  P3-21). `cell` is the cell name; `=` and `hash` go by the entity and the stored record, the one a binding holds
  for a bound version, as rc6's equality holds within a session. A module's method or data default answers on the
  version's registry view, a method without the migrated-names hook, as rc6 runs it after `reading()` exits;
  `respondsTo:` lets a corruption propagate, as Python's `hasattr` does. An intent's name answers a
  `PBBoundIntent` (running it is phase 5). `tests/unit/entity_read_fields.st` and `entity_read_roles.st` replay rc6's
  entity and role reads; `tests/unit/registry_method_reads.st` checks the method view, bound versions, a query at
  a date over a registry computed attribute and the alias branch of the migrated-names read against reads
  recorded from rc6 (`tests/interop/py_rc6_registry_reads.py`); `tests/interop/rc6_corpus_implicit_parents.sh`
  compares the implicit parents of the corpus's 328 entity records.
- **Valid time and lineage** (`PBPeriods`, `PBLineage`, `src/protobase/validtime.st`; D108, D109, D111, P3-22): a
  one end bound by lineage follows the member that holds at the session's date (two holding are refused naming
  them), through navigation and an expression's path; at a date, a many end gives only the members whose period
  holds; `lineageOf:` lists a lineage in the order of its periods. `tests/unit/valid_time_read.st` compares members,
  positions and lineages at dates with rc6's (`tests/interop/py_rc6_valid_time.py` and
  `py_rc6_members_position.py`, pinned by count and SHA-256).

**Semantic queries.**

- `PBSemanticSession >> query:` and `query:members:` answer rc6's `SemanticSession.query` through
  `PBSemanticQueryEngine` (`src/protobase/semquery.st`, P3-23 to P3-25): `check:` is rc6's `check_query`; the
  origins `root`, `cell`, `via` and `extent` (D79); `where` (the conjuncts rc6 plans go to `PBQuery` and its indexes,
  so `explain` names them), `of_type`, `order_by`, `limit`, `select`, `valid_at`, `since`; aggregates and
  `group_by`, exact through `PBDecimalMath`, in the kind the catalog declares (D89), with the `skipped_unknown`
  caveat (D83). `src/protobase/semdiag.st` ports rc6's diagnostics, `kinds.query_refusals` and the rule caveats:
  what can never hold is refused before anything is read, the rest answered under `diagnostics`, and the caveats
  `rule`, `valid_time_unrestricted`, `definition_changed` and `skipped_unknown` come in rc6's order.
  `tests/unit/semantic_query_shape.st`, `semantic_query_aggregate.st`, `semantic_query_checks.st`,
  `semantic_query_diagnostics.st`, `semantic_query_enforced.st` and `semantic_query_checks_erp.st` replay the
  queries of rc6's tests and those the model track relies on, each recording pinned by count and SHA-256. History
  reads are checked over many versions and actors (`tests/unit/history_links.st`, `history_readers.st`;
  `PBFileStorage >> atomCacheMisses`).

**The agent's read operations** (step 6; `PBAgentRead`, `src/protobase/agentread.st`; `PBSemanticJson`,
`src/protobase/semjson.st`; P3-34 to P3-36, P3-42, P3-43, P3-49).

- `listEntities:`, `describe:` (qualified too) and catalog-mode `query:` and `checkQuery:` answer as rc6's agent
  operations: a personal or secret attribute is withheld from rows, terms, notes, reports and verified queries,
  and refused in any part of a query before anything is read. The boundary catches every failure, as rc6's
  `_boundary` does: an evaluation failure reaches the agent by part, kind and operand kind only, and any other
  failure keeps its class with a message naming only the operation and the kind (P3-49). `toJson:` and
  `fromJson:kind:` are rc6's JSON forms; a time keeps its UTC offset, `+HHMM` read as `+HH:MM`, and the
  parses inside the boundary catch only parse failures, as rc6's do.
  `tools/step6.sh` writes the step-6 output, which rc6's 11 cross-language tests pass (`tests/interop/rc6_step6.sh`).
- `tests/unit/agent_replay.st` compares strictly the catalog-mode agent calls rc6's tests make and the session calls
  they compare them with (a qualified describe with its qualifiers), in parts sized to the machine (P3-42),
  every other agent call a counted hold-out checked under its rc6 test's name; `agent_fail_closed.st`,
  `agent_withholding.st`, `agent_internals.st` and `agent_boundary.st` check the fail-closed paths of Review Focus 5, the withholding over the demo's database, the
  rc6 tests that call no agent operation and the boundary's catches. Raw mode, the baseline and
  `operations.history` stay deferred (each checklist row names its missing assertion); the operator's log is a
  permanent deviation.

**The model view and the model track.**

- `aSnapshot model` answers a `PBModelView` (`src/protobase/model.st`; P3-27, P3-28, P3-37 to P3-41) whose
  `entities`, `describe:`, `describe:qualifiers:`, `statementsAbout:`, `entityAt:`, `lineageOf:` and `validAt:`
  read the version's session; queries are spelled with `PBModelQuery`, `PBAttr` and `PBAggregate`
  (`src/protobase/modelquery.st`, P3-6) and answer a `PBModelAnswer`; descriptions are `PBDescription` and
  `PBDescribedElement` objects, lineage members `PBLineageMember`, all immutable. All 229 query records of the
  corpus answer as rc6's when spelled (`tests/interop/rc6_query_spelling.sh`); `tests/unit/model_view.st` compares
  the view's reads, three qualified describes among them, with rc6's.
- Chapters M0 to M6 and M8's example 2 run, against databases rc6 builds (P3-45): the test runner runs
  `examples/model/run_with_erp_database_00_03.sh` and `_04_06.sh` (each a slice of
  `examples/model/run_with_erp_database.sh`, which refuses an argument that is not a chapter number) and
  `run_with_modules_database.sh`. The learner review of M3 to M6 is recorded with a disposition for each of its 94
  findings (`docs/tutorial/model/reviews/2026-12-phase3.md`, P3-47).

**Verification.**

- The full rc6 semantic corpus replays whole (P3-26, P3-30, P3-31): over its 63 spaces, all 2279 recorded calls are
  replayed and compared strictly, every one equal to rc6's answer; no call is held out (gate Q4's list and gate
  Q5's `pending_writes` are both empty, pinned by `counts.json`). `library_model` and `erp_priced` have Smalltalk
  versions as test fixtures (`tests/fixtures/modules/`). The runner runs the replay as five parts
  (`tests/interop/rc6_semantic_replay_part1.sh` to `part5.sh`), which the replay checks are exactly its parts and
  partition every space.
- The closed phases' final modes are the default of `tests/run_tests.sh` (`PHASE2_FINAL`, `PHASE3_FINAL`,
  `STRICT`): no checklist row is deferred to a task of phase 2 or 3, and `tests/conformance/rc6_sections.sh` has
  no `planned:` row. Every recorder whose output a test compares is pinned by count and SHA-256
  (`tests/interop/rc6_pin.py` for the live ones).
- `bench/run_semantic_read.sh` measures four hot paths (entity reads, a kit query, describes, grouped queries),
  each run verified against `proto_db`'s answers (`docs/deviations.md`, "The semantic read layer").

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
