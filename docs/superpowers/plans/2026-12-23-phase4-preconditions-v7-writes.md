# Phase 4: The Precondition Model and Writes to Format-7 Spaces (release 0.6.0), Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** protoBaseST commits under `proto_db`'s precondition concurrency model (D73) and publishes format-7 roots, so that it writes, as rc6 does, to every space rc6 writes. The work has five parts:
- the model: units, preconditions, intentions reapplied at commit, delta validation, escalation, no extractor under the root;
- the rc5 API: `unique` equality indexes, `keyAtPosition:` / `positionOf:`, `keysAfter:` and root-name iteration after a name;
- the version mark: every root protoBaseST publishes is version 7, one way;
- an all-protoBaseST cluster at protocol 16, then 17, writing acceptor log format 3;
- the end of the blind-write merge and of "the last writer wins", in the code and in every chapter that taught them.

**Architecture:** the model is data compared by engine code (P-C), so it is built bottom up and every layer is tested against rc6's data.
1. **Units and the read log** (`preconditions.st`): `PBUnit`, `PBKeyRange`, `PBReadLog`; the conflict carries its unit.
2. **Structural diff** (`treediff.st`) over the persistent AVL trees, skipping shared subtrees, plus positional access on keyed trees.
3. **The transaction** keeps a read log and the intentions of linked collections (`linking.st`): a collection read from a root is a linked copy that records reads in its transaction and intentions in each derived version.
4. **The commit protocol** moves the preparation and the pre-pass into the caller's actor, before `enqueue:` (P4-1). The round runner keeps only the publication step: the candidate when the root did not move, else delta validation and reapplication.
5. **Indexes** are maintained under the root from keys computed in the preparation. Extractors never run on the runner or in a cluster build.

The format-7 mark is switched on only once the whole closed list of operations is in place (Task 17, R59). Until then protoBaseST keeps writing format-4 spaces under the new model, and the crossed runs with Python wait, counted (P4-11).

**Tech Stack:**
- protoST 0.17.x with protoIO 0.7.1 (floor unchanged unless Task 21 runs).
- `proto_db` v2.0.0rc6 as the reference, read only: `/home/gamarino/Documentos/proyectos/ProtoBase`, tag `v2.0.0rc6`, commit `3b81342`. The working tree is one commit past the tag: read the tag, never the working tree, never run anything inside it.
- The rc6 venv (`tests/interop/env_rc6.sh`) for recorders and harnesses. The rc4 venv (`env.sh`) serves until Task 17, which moves every write round trip to rc6.
- bash test scripts under `tests/run_tests.sh`.

**Spec:** `docs/superpowers/specs/2026-12-18-rc6-parity-design.md`.
- Section 6 "Phase 4" (lines 345-368) is binding. Sections 3, 4, 7, 8, 9 (0.6.0), 10 and 11 also apply.
- The model to port: `docs/proposals/2026-11-24-precondition-concurrency-model.md`, sections 3, 5, 6 and 7. Its normative text is rc6's `docs/superpowers/specs/2026-11-24-precondition-concurrency-model-design.md` (rules P-A to P-G, R1 to R70, amendments A-1 to A-7). A copy read for this plan is in `.superpowers/sdd/2026-12-23-phase4-plan/scratch/rc6-precond-spec.md`; cite the tag, not the copy.
- Decisions: `docs/decisions.md`, section 6. The phase-4 rows are P4-1 onwards. Task 2 writes P4-1 to P4-22 (this plan's rulings, below). Every later task takes the next free P4 number at the moment it writes.

---

## Pre-flight rulings (2026-12-23)

The pre-flight scan is `.superpowers/sdd/2026-12-23-phase4-preconditions-v7-writes/preflight.md`. The controller adopted every ruling. Each edit below is marked "(pre-flight F<n>)".

| F | Ruling | Changed |
|---|---|---|
| F1 | The interim hold of the crossed runs is keyed on `PBFormat rootWriteVersion`, and Task 17 removes it. | Tasks 3, 17 |
| F2 | Task 8 rewrites every sender of the removed API. | Task 8 |
| F3 | `readSet` and `mutableReadSet` are retired under P4-22. | Tasks 2, 8 |
| F4 | Task 8 re-pends the rows that the merge removal breaks, routed to Task 9. | Tasks 8, 9 |
| F5 | The merge and opLog deviation entries are retired in Task 8. | Tasks 8, 13 |
| F6 | Task 17 also changes `store.st` and `framing.st`. | Task 17 |
| F7 | Cluster files and regressions in Tasks 8 and 10; cluster roots stay version 4 until Task 19, which owns the wire version and the cluster refusals. | Tasks 8, 10, 17, 19 |
| F8 | The rc4 message frames become decode-only history in Task 19. | Tasks 19, 20 |
| F9 | The checklist adds five rc6 model files and the rc4-to-rc6 test changes. | Tasks 2, 6, 8-15, 17, 19 |
| F10 | One owner per cluster test function; the file counts are corrected. | Tasks 2, 19 |
| F11 | The state notation is ported exactly, with rc6's extra assertions. | Tasks 3, 20 |
| F12 | A not-yet-understood operation counts as failing; the exactness rule is shown red. | Task 3 |
| F13 | The scenario pending list has a mode column. | Tasks 3, 8, 10, 20 |
| F14 | Test seams are per space; the fine-grained table is a constant. | Tasks 9, 10, 16 |
| F15 | Extractors are wrapped and guarded in `keyspec.st`. | Task 13 |
| F16 | `rootNamesAfter:` and `mutableNamesAfter:` are on the snapshot only. | Tasks 8, 15 |
| F17 | The positional reads are on `PBDictionary` only. | Tasks 7, 9, 15 |
| F18 | The unique-index change-by-the-other round trip moves to Task 17. | Tasks 13, 17 |
| F19 | Every unlisted read is `#whole`; per-class `changedUnits` and `changedIndexGroups` have owners. | Tasks 9-13 |
| F20 | The A-3 cases go in `precondition_sets.st`, written by Task 14. | Tasks 11, 14 |
| F21 | Task 8 defers the linked root tests to Task 9. | Tasks 8, 9 |
| F22 | The Task 6 regression glob is `tx_*.st`. | Task 6 |
| F23 | The workspace path is corrected; the controller writes `context-common.md` before Task 2. | Durability |
| F24 | The purity cost is measured in Task 13, Step 4. | Not-confirmed item 3, Task 13 |
| F25 | The constructor is `name:keySpec:unique:`. | Task 13 |
| F26 | `asDictionary` omits `key` for a range and a nil `index`. | Task 6 |
| F27 | The query-cache path of R22 is `n/a` (IQ3). | Tasks 2, 15 |
| F28 | A plain write of a value needing a format feature above 4 has a pinned outcome. | Task 17 |
| F29 | Task 5 records the drafts' paths for the maintainer. | Task 5 |
| F30 | The spec gets dated notes only; Task 24 keeps the phase-3 precedent. | Tasks 2, 24 |
| F31 | Task 10 takes the two carried questions and the generic no-candidate path; Task 19 adds the cluster cause. | Tasks 10, 19 |
| F32 | Task 8 updates the ivar allowlist and amends decision 11. | Task 8 |
| F33 | The v0.5.0 refusal is compared with the v0.5.0 text; unused `writeRefusalFor:` is retired. | Tasks 17, 19, Review Focus 5 |

---

## What the reference says (read while planning; cite these, do not paraphrase from memory)

Every path is in the ProtoBase checkout at the tag. Read it with `git -C ../ProtoBase show v2.0.0rc6:<path>`.

- **The rules** (`docs/superpowers/specs/2026-11-24-precondition-concurrency-model-design.md`):
  - principles P-A to P-G :100-133; definitions and R1-R13 :136-208;
  - writes :210-303 (R14-R17), reads :305-368 (R18-R23), indexes :370-424 (R24-R30, "check and add");
  - the commit protocol :426-491 (R31-R39), binding and recording :493-551 (R40-R49, what is retired);
  - compatibility :553-619 (R50-R55; the `intents` mode, R53-R55), protoBaseST :621-652 (R56-R61);
  - verification :654-706 (the ten required tests, the tests to rewrite);
  - amendments R62-R70 :763-852, A-1 to A-7 :854-908.
- **Data** (`proto_db/preconditions.py`, 338 LOC, nothing in it runs user code):
  - `UnitKind` :56-73, fourteen kinds, with the strings `root`, `root_presence`, `root_names`, `cell`, `cell_names`, `key`, `element`, `count`, `records`, `position`, `whole`, `index_defs`, `index_group` and `range`;
  - `_FINE_KINDS` :76-77 (what R66 counts), `Unit` :81-89, `token` :96-110, `same_token` :113-118;
  - `KeyRange` :121-138 (bounds are order keys), `PRECONDITION_ESCALATION_LIMIT = 1024` :142, `INDEX_CATCH_UP_ROUNDS = 3` :145;
  - `ReadLog` :151-284 (`record` :175, `_make_whole` :210, `record_range` :220, `caught_up` :255);
  - `range_violated` :297, `changed_keys` :304, `range_holds` :322.
- **Diff** (`proto_db/collections/diff.py`, 228 LOC): `same_subtree` :48, `_keyed_walk` :100, `changed_keys` :162, `changed_entries` :169, `changed_bucket_members` :175, `changed_positions` :194.
- **Linking** (`proto_db/collections/linking.py`, 360 LOC):
  - `Link` :59 (`persisted` :67), `linked_copy` :110, `link_of` :134;
  - `record_read` :162, `record_whole` :171, `record_persisted` :181 (A-7), `record_key` :202, `record_range` :234;
  - `wrote` :252, `written_with` :260, `unit_key` :298, `lookup_key` :304;
  - `register_fine_grained` :316 and `fine_grained` :342: a class whose MRO overrides a listed operation is not fine-grained.
- **Purity** (`proto_db/purity.py`, 100 LOC): `extracting` :49, `check_not_extracting` :55 (the text "... was called from inside a key extractor: extractors must be pure functions of the value they are given and may not read through a transaction"), `holding_root` :89, `check_not_holding_root` :94.
- **Collections:**
  - `proto_db/collections/base.py`: the record of intentions `_changes` and the link :22-61, :413; prepared index keys :757-794; declared fine removal units on indexed collections (A-3) :684; `ConcurrentOptimized` and `_replay_op` :1038-1098.
  - `dictionaries.py`: per-key reapplication :32, `key_at_position` :222-234 (whole recorded, negative counts from the end, out of range `ProtoValidationError`), `position_of` :236-250 (A-4), `keys(after=)` :252-262 (R68, the widening range), `_replay_op` :359.
  - `hash_dictionaries.py` `_replay_op` :276; `lists.py` intentions and reapplication :268-304; `sets.py` the composed counter transform (D26) :31-40.
  - `proto_db/indexing/equality.py` :15-69: `unique`, a bool, persisted only when true, part of `_definition`.
- **Transactions** (`proto_db/transactions.py`, 5097 LOC):
  - `_DeltaPlan` :287, `_Candidate` :346, `_CatchUp` :375;
  - `Database.run` :2936;
  - `get_root_object` :3224, `set_root_object` :3279, `remove_root_object` :3317;
  - `root_names` :3332-3355 (records `Unit(ROOT_NAMES)` with the base's name tuple), `_observe_root` :3357, `_record_root_read` :3364;
  - `new_mutable` :3412, `get_mutable` :3434, `set_mutable` :3626, `remove_mutable` :3648, `mutable_names` :3667;
  - `_commit` :4313, `_prepare_commit` :4367, `_record_linked_values` :4394, `_save_written` :4407 (A-7, with containers);
  - `_prepass` :4425, `_prepass_unavailable` :4449 (cluster: R0 unreadable, full check under the permit), `_prepass_on` :4464;
  - `_prepare_writes` :4494, `_catch_up` :4545-4603, `_build_root` :4627-4694;
  - `_applied_maps` :4696-4757, with R55 (a leftover `__intentLog` dropped, :4734) and D77 (a commit without a report drops `__commitReport`);
  - `_write_plan` :4790, `_check_roots` :4810, `_root_violation` :4826, `_range_violation` :4888, `_check_mutables` :4913;
  - `_delta_check` :4942, `_delta_check_collection` :5003, `_verify_delta` :5045 (the full-versus-delta check behind `_VERIFY_DELTA` :273).
- **Errors** (`proto_db/errors.py:173-185`): `ProtoConflictError(message, unit=, database=)`.
- **Format** (`proto_db/storage/format.py`):
  - `WRITE_FORMAT_VERSION = 4` :68, `ROOT_WRITE_VERSION = FEATURE_VERSIONS["preconditions"]` :92;
  - `write_version` :166, `root_version` :246-251 (never below 7), `next_root_version` :254-262.
  - Callers: `storage/file.py:748`, `storage/memory.py:129`, `cluster/persister.py:221`, `transactions.py:1644`, `:2154`, `:2409`.
- **Cluster:**
  - `proto_db/cluster/protocol.py:170-196`: protocol 16 is the model, every node validating alike (R38, R51, R63); 17 lets records be format 8. "The two versions must not exchange messages." `PROTOCOL_VERSION = 17` :196.
  - `proto_db/cluster/rootlog.py:70-75`, `:157-168`, `:255-294`: a root above `WRITE_FORMAT_VERSION` is logged in a versioned entry, and the first one raises the log header to log format 3 (`VERSIONED_LOG_VERSION = 3`).
  - The rc4..rc6 diff of the cluster tests has 14 entries: 12 modified, 1 deleted (`tests/concurrency/test_cluster_fairness.py`) and 1 added (`tests/concurrency/test_cluster_preconditions.py`). Five of the modified files and the deleted and added ones are in `tests/concurrency/`, so 7 modified files are in `tests/unit/` (pre-flight F10): `git diff --name-status v2.0.0rc4 v2.0.0rc6 -- 'tests/unit/test_cluster_*' 'tests/concurrency/test_cluster_*'`.
- **Contract data** (`tests/conformance/concurrency_scenarios.json`, 4662 lines):
  - 96 scenarios (the proposal's "86" was rc5), 37 rows, 56 expecting a conflict and 40 a state;
  - the `notation` entry defines the base, the operations, the order and the expectation;
  - its runner is `tests/conformance/test_concurrency_scenarios.py`: `build` :43, the state notation :81-129 (`json.dumps(value, sort_keys=True)` :91), `test_every_table_row_has_a_scenario` :237, `test_concurrency_scenarios` over `MODES` :247-249;
  - the modes are in `tests/support/modes.py` (standalone, group with two queued commits per round, a 3-node in-process cluster).
  - Five scenarios write a RepeatedKeysDictionary, measured while planning: `rkd_key_recreated_keeps_the_exact_form` (A), `rkd_records_compose` (A and B), and `rkd_get_at_conflicts_with_record_change`, `rkd_get_conflicts_with_record_removal`, `rkd_has_other_key_composes` (B only).
- **rc6 tests of the model** (functions measured with `grep -c '^def test_\|^    def test_'`; parametrization multiplies them, so Task 2 counts at collection):

  | File | Functions |
  |---|---|
  | `tests/unit/test_preconditions_core.py` | 13 |
  | `test_precondition_roots.py` | 20 |
  | `test_precondition_mutables.py` | 14 |
  | `test_precondition_dictionary.py` | 16 |
  | `test_precondition_sets.py` | 40 |
  | `test_precondition_list.py` | 33 |
  | `test_precondition_indexes.py` | 17 |
  | `test_precondition_ranges.py` | 12 |
  | `test_linked_collections.py` | 20 |
  | `test_tree_diff.py` | 5 |
  | `test_prepass.py` | 9 |
  | `test_extractor_purity.py` | 7 |
  | `test_index_catch_up.py` | 18 |
  | `test_unique_index.py` | 9 |
  | `test_transactions.py` | 82 |
  | `test_mutable_object.py` | 38 |
  | `test_transaction_contract.py` | 6 |
  | `test_transactions_snapshot_mutable.py` | 4 |
  | `test_cluster_transactions.py` | 15 |
  | `tests/concurrency/test_serializability.py` | 5 |
  | `tests/concurrency/test_cluster_preconditions.py` | 6 |
  | `tests/concurrency/test_counters.py` | 5 |

  Model tests the table leaves out, added or changed since rc4 (pre-flight F9): `test_read_paths.py` (16), `test_format_v7.py` (8), `test_no_user_code_under_lock.py` (6), `test_intents_removed.py` (4) and `tests/concurrency/test_standalone_group_commit.py` (4, modified).

  The support code is `tests/support/stale_prepass.py`, `serial_model.py` and `modes.py`.
- **The data-file read** (Task 21): `proto_db/modules/base.py:153-200`, open then verify.

**The rc6 test-extraction recipe.** It is phase 3's, with one change: no `trap rm`. Every task that imports rc6 test code uses it, and none runs code from the checkout's working tree.

```bash
RC6_TESTS="$(mktemp -d "$WORK/scratch/rc6-tests.XXXXXX")"      # kept; listed for the end-of-phase cleanup
git -C "$PROTOBASE_REPO" archive v2.0.0rc6 tests | tar -x -C "$RC6_TESTS"
export PYTHONDONTWRITEBYTECODE=1
# run with "$PY_RC6", PYTHONPATH="$PYTHONPATH_RC6:$RC6_TESTS", pytest with:
#   -p no:cacheprovider --basetemp "$RC6_TESTS/pytest" --rootdir "$RC6_TESTS"
```

`$WORK` is the execution workspace (see "Durability").

## What protoBaseST is today (read while planning, `main` at `acae4c6`)

- `src/protobase/transactions.st` (941 LOC). `PBTxState` holds `reads writes replaced mreads mwrites mexpected state`, and reads are recorded per root as name -> token (:218-330).
  - `_buildOn:stamp:` :687 compares the tokens per root. `_merged:onto:` :753 merges a blind write. `setRootObject:value:replace:` :537.
  - A blind `setMutable:value:` checks existence only (header :48-50). `rootNames` and `mutableNames` record nothing.
  - `_tokenOf:` :816 is the R6 token. Keep it, moved into `preconditions.st`.
- `src/protobase/collections.st` (1728 LOC): the opLog machinery to retire, namely `_PBOpLog` :349, and on `PBIndexedCollection` `opLog`, `logComplete`, `isMergeable`, `consumed`, `markConsumed`, `rebaseOnto:`, `_replayIndexOps:` and `_replay:` (:529-660). `PBList` positions are 0-based (:842).
- `src/protobase/round.st` and `src/protobase/publisher.st`. Every commit is a `PBCommitEntry` on the space's `PBRoundRunner`, an actor, and `PBPublisher >> publishGroup:` builds every entry under the root lock. Today the extractors of a merge run there (`publisher.st:75`).
- The format-4 write refusal:
  - `PBFormat writeVersion` 4 and `writeRefusalFor:` (`format.st:33-42`);
  - its senders: `publisher.st:158`, `space.st:345-353`, `cluster/log.st:309-313`, `cluster/tier.st:97`, `cluster/rootlog.st:299`.
- `PBClusterMessage protocolVersion` is 14 (`cluster/protocol.st:103`).
- `PBSemanticSession on:` refuses a transaction (`semsession.st:107-109`, "phase 5"). So R22's semantic path has nothing to record in this phase; its rows are `deferred phase-5`.
- `PBConflictError` has `permitHeld` and `cause`, and no unit (`errors.st:115-138`).
- The concurrency table:
  - `tests/interop/concurrency.sh` runs **31** cases of `concurrency_cases.json` with both roles against `proto_db` rc4 (`py_case.py` uses `set_root_object(..., replace=)`, which rc6 removed);
  - `tests/unit/concurrency_actors.st` runs the same 31 cases with two protoST actors;
  - the spec's "27" is the count published with 0.1.0 (README:27, not-done.md:115, tutorial 06:74, erp.md:457) before four cases were added (P4-9).
- About 26 interop scripts source `tests/interop/env.sh` (the rc4 venv): every `st_*_to_py`, `py_*_to_st`, `*_identical*` and `*_both_*` script, plus `concurrency.sh`, `crash_states_to_py.sh`, `lock_timeout.sh` and `standalone_into_cluster.sh`. Once protoBaseST publishes version-7 roots, rc4 cannot read what it writes (Task 17).
- **The commit-path flake.** Two fixes for "PBFileStorage: a write is in progress on this storage" are on `main`: `a075d2c` (check (2) of `cluster_commit_path.st` waits for `sync:`) and the `unlockRoot` release (`store.st` `_releaseBeside:`, `_endWrite:`; CHANGELOG 0.5.0 "Fixed"). The brief reports the failure as still intermittent. Task 1 starts from there.

## Not confirmed while planning (each is settled by the task named, before its code)

1. **Whether the commit-path flake still reproduces on `main`, and on which check.** Settled by Task 1, Step 1.
2. **What rc6 enforces on a plain write to a database that holds a semantic catalog.** A raw `setMutable:value:` of an entity cell, or a root write of a typed record: anything `check_commit`, `_check_semantic_commit` (`transactions.py:3580`) or the entity layer checks.
   - Task 17, Step 1 reads rc6 and lists each check.
   - A write rc6 checks semantically is refused by protoBaseST with `PBNotSupportedError` naming phase 5 (anti-goal 3, P4-19), and pinned by a test. Everything else commits.
3. **The cost of the purity check** (P4-13): a resumable notification per transaction read. Task 13, Step 4 measures it (pre-flight F24) with `bench/run_tx.sh` (`perf stat -r 3`).
   - A cost over 5 % of the read-heavy workload's cycles is a finding for the maintainer, recorded as a P4 row.
   - Global mutable state is never the fix (spec 4).
4. **The group-commit seam.** Task 10 forces two queued commits into one round, as rc6's `_grouped_round` does (`tests/support/modes.py`). It reuses `tests/unit/_round.st`'s seam if it has one, else adds one to the test-seam list in `_ivar_allowlist.txt`.
5. **Which rc4-venv harnesses compare behaviour rc6 changed** (planner, vector or index paths, not the model). Task 17, Step 4 runs each one under rc6 before switching it. A difference is a finding fixed in its owner or recorded in `deviations.md`, never a skip.
6. **Whether `tests/conformance/messages.st` compares rc6's frames or only rc4's.** Task 20, Step 1 settles it. At protocol 17 the vendored rc6 frames (`rc6/cluster/messages/*.frame`, `"v": 17`) become the byte vectors, and the rc4 frames stay as decode-only history.

## The model in Smalltalk (designed here; the rulings are P4 rows written by Task 2)

**Units.** `PBUnit kind: aSymbol root: aNameOrNil key: aKeyOrNil index: anIndexNameOrNil`.
- The kinds are `#root #rootPresence #rootNames #cell #cellNames #key #element #count #records #position #whole #indexDefs #indexGroup #range`.
- `kindName` answers rc6's string (`'root_presence'`), and `asDictionary` answers `{kind, root, key, index}` as the scenario notation spells a conflict, without `key` for a `#range` unit and without `index` when it is nil (pre-flight F26).
- Two units are equal when they have the same kind, root and index, and their keys have equal exact tokens (R6; corrected by P4-24: `10` and `10.0` are one unit, as rc6 keys compare by Python equality, and their different exact tokens make a change of form a conflict).

**Tokens.** `PBTokens of: aValue` answers `#absent`, a `PBAtomPointer` for an atom (never loaded), or the exact token (`PBKeys exactToken:`, with the atom pointers of a plain value that holds atoms). This is today's `PBTransaction >> _tokenOf:`, moved.

**The read log.** `PBReadLog` is immutable, held in the transaction's `PBTxState`, and replaced by `swap:` as the other maps are.
- `record: aUnit expected: aToken` answers a log that keeps the first observation (R8, R9).
- After `PBReadLog escalationLimit` (1024) fine units of one root (`_FINE_KINDS`), the next one replaces them all by `#whole` with the base's whole token (R66).
- `recordRange: aPBKeyRange` widens the root's last range (R68). `caughtUp: aUnit expected: aToken` serves the catch-up (R69).
- `includes: aUnit`, `isWhole: aRootName`, `preconditions` (unit -> token, a `PBFrozenDict` in first-observation order) and `ranges`.

**Linked collections (R40-R47).** `aTransaction getRootObject: n` on a collection root answers a linked copy:
- a `PBLink` (the transaction and `n`) is held in a runtime-only instance variable, never persisted, and listed in `_ivar_allowlist.txt`;
- each version derived from it carries the link and its own intentions (`_changes`, R43);
- reads made through it record into the transaction (R44);
- only a version assigned back to `n` in the same transaction publishes its intentions (R45, R46);
- the link ends with the transaction (R47);
- A-7: a linked version persisted anywhere else records `#whole` of its source root, when it is saved, during the transaction or its preparation, never in the pre-pass or the build.
- A class is fine-grained only when it is one of the six collection classes and does not override a listed operation (`linking.py:316-342`). Anything else is the whole value (P4-5).

**Conflicts (P4-6).**
- `PBConflictError >> unit` answers a `PBUnit` or nil.
- `database` answers a String or nil.
- `PBConflictError class >> text: aText unit: aUnitOrNil database: aNameOrNil` builds one.
- The text is rc6's, compared through `tests/interop/rc6_refusal_texts.tsv` where it names a Python spelling (P4-12).
- There is no re-derive hook.

**The commit (P4-1).** `aTransaction commit` runs in the caller's actor:
1. close: no intentions means nothing is published, and a read-only transaction never conflicts (R23);
2. preparation: A-7 records, index keys with the base's extractors (R24) under `PBPurity extracting:`, the catch-up (R69), every written atom saved;
3. pre-pass: read the last published root R0, validate every precondition against it (a failure is a `PBConflictError` before `enqueue:`), reapply on R0, save the candidate maps (R64).

It then queues a `PBCommitEntry` that carries the candidate (`PBCandidate`: R0's pointer, the maps, the `PBDeltaPlan`). The runner, under the root:
- builds on the candidate when R1 is R0 by pointer (A-6);
- otherwise diffs R0 -> R1 with `PBTreeDiff` and fails on any changed unit or range the plan covers (R65), then reapplies on R1 from the precomputed keys alone (R34, R49);
- in a round, each later entry diffs against the root the previous entry produced (R32);
- without a candidate (no published root; in a cluster, R0 unreadable: `_prepass_unavailable`), the full check runs against R1.

Engine code only. A test hook proves that no extractor runs while the runner is in a round (P4-14).

**Purity (P4-2, P4-13).**
- Every extractor call in `PBKeySpec >> extract:` also runs rc6's production guard: `PBPurity checkNotHoldingRoot:` then `PBPurity extracting:` (pre-flight F15).
- `PBPurity class >> extracting: aBlock` evaluates aBlock inside a handler for `PBExtractionProbe`, a resumable Notification.
- Every transaction read entry point (`getRootObject:`, `rootNames`, `getMutable:`, `mutableNames`, a linked collection's recorded reads) first sends `PBPurity checkNotExtracting: 'getRootObject:'`. It signals the probe: unhandled, it answers false; handled inside `extracting:`, it raises `PBUserError` with rc6's text (`purity.py:55-60`), the selector in place of the Python name.
- The scope is dynamic, and there is no process-wide state.

**The new reads.**
- `PBDictionary >> keyAtPosition: i` (Dictionary only, as rc6; pre-flight F17) is 0-based, as `PBList` (P4-8). A negative i counts from the end, and out of range is `PBValidationError` with rc6's text. It records `#whole`.
- `positionOf: aKey` answers the 0-based position. An absent key is `PBValidationError` (A-4). It records `#whole`.
- `keysAfter: aKey` answers the keys strictly after aKey, by order key, and records the range to the end. `keysAfter: aKey do: aBlock` records the widening range before each key it gives, so leaving the block early records only up to the last key given (R68).
- `PBSnapshot` (and the version view) `>> rootNamesAfter: aName` and `mutableNamesAfter: aName` answer the sorted names strictly after aName, as rc6's `iter_root_names(after=)` (:636, :810). A transaction has neither, as in rc6 (pre-flight F16).

**`unique`.**
- `PBEqualityIndex name: n keySpec: k unique: true` is the new constructor (pre-flight F25).
- `unique` is persisted only when true, as `equality.py:25-69`. An index written without it reads as not unique.
- A duplicate in one transaction is `PBValidationError`. A concurrent duplicate is a conflict on the key's `#indexGroup`, and its retry fails with `PBValidationError` (R29). Under catch-up the conflict is `#whole` (A-5).

**Removed API (P4-22).**
- `setRootObject:value:replace:` is gone, so a sender gets `doesNotUnderstand:`.
- `PBTransaction >> readSet` and `mutableReadSet` are gone (pre-flight F3).
- `isMergeable`, `rebaseOnto:`, `opLog`, `logComplete`, `consumed`, `markConsumed` and `_merged:onto:` are gone.
- The CHANGELOG lists each under "Changed (incompatible)".

## Rulings (P4-1 to P4-22, written to `docs/decisions.md` by Task 2; the 8.x rows carry "accepted by the maintainer 2026-12-23")

| Row | Ruling |
|---|---|
| P4-1 | 8.1: the preparation and the pre-pass run in the caller's actor, before `enqueue:`. The runner keeps only the publication step. *Accepted by the maintainer 2026-12-23.* |
| P4-2 | 8.2: extractor purity is the run-time check (reading through a transaction fails, `PBUserError`) plus the documented contract, as `proto_db`. No protoST dependency. *Accepted by the maintainer 2026-12-23.* |
| P4-3 | 8.3: no dependency on protoST value classes (0.18.0 is not released). Records stay immutable by convention, and a `not-done.md` entry says to revisit when 0.18.0 ships. *Accepted by the maintainer 2026-12-23.* |
| P4-4 | 8.4: settled. Formats 5 and 6 were read in phases 1 and 2. |
| P4-5 | 8.5: the closed list of fine-grained operations under `proto_db`'s names, mapped to protoBaseST's selectors in `docs/reference.md`. Anything unlisted takes the whole collection, and a subclass that overrides a listed operation is the whole value (`linking.py:342`). Smalltalk-favourite selectors (`at:ifAbsentPut:`, `removeKey:ifAbsent:`, `addAll:`, `detect:`) get rows only through scenarios shared with `proto_db`, not in 0.6.0. *Accepted by the maintainer 2026-12-23.* |
| P4-6 | 8.6: `PBConflictError >> unit` answers an inspectable `PBUnit` (kind, root, key, index), and `database` the name. No partial re-derive hook. *Accepted by the maintainer 2026-12-23.* |
| P4-7 | 8.7: "the last writer wins" is gone everywhere, blind cell writes included. The tutorial documents the replacements (a cell per writer, a counter through a CountedSet operation) in the chapters that change (5 and 6 at least). *Accepted by the maintainer 2026-12-23.* |
| P4-8 | `keyAtPosition:` and `positionOf:` are 0-based, as `PBList` and `proto_db`. |
| P4-9 | The "27 existing concurrent scenarios" of spec phase 4 are today's 31 cases of `concurrency_cases.json` (27 at 0.1.0, plus 2 `addIndex:` and 2 vector cases). All 31 are re-recorded against rc6, and the spec line gets a dated note. |
| P4-10 | `PBRepeatedKeysDictionary` stays read only (R58, phase 7 item A9). The five scenarios where protoBaseST would write one are not applicable in the protoBaseST-only modes. In the crossed runs, a role where protoBaseST only reads it runs. Pinned by count in Task 3. |
| P4-11 | Interim holds are counted. Until Task 17 publishes version-7 roots, the crossed runs of `concurrency.sh` are held (31 cases, two roles, pinned). The scenario runner and the case table run in protoBaseST against rc6's outcomes, and every case not yet passing is listed with the task that makes it pass. A listed case that passes fails the run, so the list is exact. Rows that the retired merge passed are listed again by Task 8 until Task 9 (pre-flight F4). Strict at Task 24. |
| P4-12 | Conflict texts are rc6's. A text naming a Python spelling is mapped through `rc6_refusal_texts.tsv`. A conflict is compared by unit (kind, root, key, index) always, and by text where a scenario or test asserts it. |
| P4-13 | The purity check is a resumable notification probed by every transaction read (dynamic scope, no global state). Its cost is measured in Task 13. |
| P4-14 | The "no user code under the root" hook: the runner keeps a round flag in its own `Atom`, set only on its actor during a round. The production guard of rc6 is separate (Task 13, pre-flight F15). The test extractor of `tests/unit/purity_under_root.st` reads it through a listed seam (`PBRoundRunner >> _inRound`). |
| P4-15 | Bench follow-up. `bench/semantic_read.st` query (b) (about 919 M cycles, about 100x an entity read, cause not isolated) goes to phase 7 as a `not-done.md` entry. Speed is not a goal (spec 3.2), the read path it measures is untouched here, and isolating it needs serial profiling that would compete with this phase's suites. Task 24 re-runs the bench to show this phase did not change it. `tests/unit/semantic_loading.st` (9m34 under load against the 600 s `RUN_TIMEOUT`) is fixed now, in Task 4. A test near the cap makes this phase's own final suite unreliable, and the cap is not raised. |
| P4-16 | The protoST floor. Task 21 runs only when a protoST release with `BinaryFile >> stat`, `realPath`, `isSameFileAs:` and the open option `#nonBlocking` (branch `feat/binaryfile-identity`, with `fix/string-lines-linear`; protoIO 0.8.0) exists. It blocks nothing. Without that release by Task 24, the five `protost-fd` rows stay deferred and 0.6.0 keeps the floor 0.17.0 with protoIO 0.7.1. |
| P4-17 | No deletion commands. A test whose subject ends (the merge, `replace:`, the opLog) is rewritten in place to test the rule that replaces it (rc6 spec section 12, "Existing tests to rewrite": no test without a replacement). A file that should disappear is listed under "Deletions owed" in `RESUME.md` and the phase report, for the maintainer. |
| P4-18 | Tutorial chapter 6 keeps its file name `06-blind-writes.md` (links stay valid) and changes its title and content: writing without reading, compared against the base. |
| P4-19 | Writes to spaces of format 5 to 8 are allowed for plain writes. A write rc6 checks semantically (Not-confirmed item 2) is refused with `PBNotSupportedError` naming phase 5 (anti-goal 3). Reserved roots stay refused (`__` names, R37). |
| P4-20 | The interop venv. From Task 17, `tests/interop/env.sh` exports the rc6 interpreter. `setup_venv.sh` (rc4) is kept only for harnesses that read spaces rc4 wrote (legacy reads), each listed in Task 17's commit. |
| P4-21 | The model holds in cluster mode unchanged (R38): validation and reapplication on the building node under its write permission, with the pre-pass outside it. |
| P4-22 | Removed API: `setRootObject:value:replace:`, `readSet`, `mutableReadSet` (pre-flight F3) and the opLog and merge selectors. No compatibility shim. |

## Global Constraints (every task, every subagent)

- **protoCore:** never change protoCore without permission. Runtimes use protoCore's public API only. protoBaseST is Smalltalk on protoST, plus test tooling in bash and Python.
- **Other projects:** do not touch `../protoST`, `../protoIO` or `../protoCore` (another agent works there). A protoST need is a request filed for the maintainer, with a reproduction.
- **The reference is read only:**
  - read with `git show`, `git ls-tree` or `git archive` at `v2.0.0rc6`;
  - rc6 test code runs only through the extraction recipe;
  - Python tooling runs with `$PY_RC6` (rc4's `$PY` only where P4-20 keeps it).
- **Language and naming:**
  - professional English in code, comments, error texts, documents and commit messages;
  - the product is `proto_db`, never ProtoDB;
  - "in the tradition GemStone opened", never "successor".
- **Safety:**
  - Safety never depends on timing. No sleep, delay or timeout orders a test or a protocol: ordering is by futures, compare-and-swaps and completed processes.
  - P-C: nothing but engine code and format comparisons runs while the space root is held.
  - No remembered failures (P2-17).
  - No mutable process-wide state (spec 4).
  - No allowance: a difference from rc6's data is fixed in the task that owns the code.
- **Commands:**
  - No deletion commands of any kind: no `rm` (any flag), `rmdir`, `git clean`, `find -delete`, `pkill` or `git worktree remove`, and no `trap ... rm` in new scripts.
  - New scripts create work directories with `mktemp -d` under `$WORK/scratch/` and never remove them. Existing scripts keep their traps unedited. Cleanup is listed for the end, with the maintainer present.
- **Commits:**
  - every commit message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`;
  - push every commit (`git push origin feat/phase4-preconditions`);
  - `CHANGELOG.md` `## Unreleased` gets the task's entry in the same commit.
- **Documentation moves with behaviour.** The task that changes behaviour updates:
  - `docs/reference.md`, `docs/deviations.md`, `docs/not-done.md`;
  - `docs/decisions.md` (section 6, the next free P4);
  - `CHANGELOG.md`;
  - `tests/unit/_ivar_allowlist.txt`;
  - and the checklist rows it ports.

## Testing rules (carried from phase 3; binding)

- **Red first, with evidence.** Write the new test file before the implementation, run it, and paste its failing output into the task report. Use a WIP commit if needed. A test never seen failing does not count.
- **"Ported" means rc6's own assertions are checked here.** Replaying an rc6 test's incidental calls does not port it. Such a row is deferred to the owning task, or `n/a` with its decision.
- **Expected values come only from rc6.** They come from rc6's data (the scenario file, recorded outcomes), pinned by count and SHA-256 in the fetch script that vendors them. A hold-out is counted and pinned, never silent.
- **`RUN_TIMEOUT` stays 600 s.** Each foreground command finishes in under 10 minutes. Suites run in slices (`--part i/n` or per directory), and long runs go to the background with their log under `$WORK/scratch/`.
- **The acceptance** (spec phase 4):
  - R1-R70 and A-1 to A-7 mapped and passing (`precondition_rules.tsv`), with the scenarios in both roles;
  - spaces written by each side pass the other's verifier with identical dumps;
  - the 31 cases (P4-9) re-recorded against rc6 and passing in both roles;
  - the cluster soak and the timer audit at phase end. Deterministic soaks (`sim_soak_seeds.sh`, seeded families) may run in parallel, one process each. The timer audit and timing-sensitive suites run serially.
- **Each task runs its own tests,** plus the regression tests it names. The full suite, the doc guards over the tree and `--audit` run only in Task 24.
- **Test conventions:** `.st` tests start with `"EXPECT: ..."`. Interop tests source `env_rc6.sh` and exit 77 without the venv. Checklist rows: `ported`, `deferred <task>`, `deferred phase-5|phase-7`, or `n/a <reason of at least six words>`.

## Review Focus (the five failure modes this phase must not ship; each has a test in the owning task)

1. **A lost update through a path that records nothing.** A read path (a query, a pager, a window, `keysAfter:`, `rootNames`) or a persist path (a linked version stored in a cell, a record field or a tuple, A-7) records no unit. The commit then publishes a state no serial order gives.
   - Owners: Tasks 9 (A-7), 15 (R22, R68).
   - Tests: `tests/unit/precondition_read_paths.st`, one case per path (a transaction reads, a concurrent commit changes what was read, the first commit conflicts naming the unit).
   - The Task 16 checker rerun over every operation.
2. **Delta validation misses a change.** A subtree skipped as shared that is not shared (equal by value, another pointer), or a change that lands only in a bucket or a count.
   - Owners: Tasks 7 and 10.
   - Tests: `tests/unit/tree_diff.st` (shared subtrees by pointer only, equal-by-value subtrees walked; checked against a full comparison) and `tests/unit/delta_equivalence.st`. That test re-validates fully after every delta check (`PBDatabase >> verifyDelta: true`, a per-space seam for rc6's `_VERIFY_DELTA`; pre-flight F14) and demands 0 mismatches over at least 10 000 delta checks (rc6 measured 11 492).
3. **User code under the root.** An extractor, a key block or a computed value running on the round runner or in a cluster build: in a reapplication, a catch-up or a vector index.
   - Owners: Tasks 13 and 14 (standalone and group), 19 (cluster).
   - Test: `tests/unit/purity_under_root.st` with the P4-14 hook, in all three modes, an indexed and a vector-indexed collection included.
4. **An exact form taken for an equal one.** `10` replaced by `10.0` (a key, an element, a counted member, an RKD key) treated as the same unit or member.
   - Owners: Tasks 6 (units), 11 (A-3) and 14.
   - Tests: `tests/unit/precondition_units.st` ("10 and 10.0 are one unit with two tokens", P4-24), a key-form change in Tasks 9 and 10 (remove `10`, set `10.0`: the concurrent commit conflicts; dictionary_preconditions and the delta diff), the scenarios `rkd_key_recreated_keeps_the_exact_form` (crossed) and the A-3 cases of `precondition_sets.st`.
5. **The version mark written wrong.** A root published below version 7, a segment raised to 7 when its records need 4, a v8 space's root lowered, a node logging a v7 root in an unversioned entry, or protoBaseST 0.5.0 able to write a 0.6.0 space.
   - Owner: Task 17 (standalone), Task 19 (log).
   - Tests: `tests/unit/root_format7.st` (root version = `max(7, previous, written segment version)`, `format.py:246-262`; segment headers unchanged at 4 for format-4 records) and `tests/interop/v050_refuses_v7.sh` (protoBaseST `v0.5.0`, extracted with `git archive v0.5.0 src` into `$WORK/scratch/`, refuses to commit to a space 0.6.0 wrote, with the text of the extracted v0.5.0 tree's `PBFormat writeRefusalFor: 7`; pre-flight F33).

## File Structure

| Path | Responsibility | Task |
|---|---|---|
| `tests/unit/preconditions_checklist.{tsv,sh}` | one row per rc6 test function of the model (the table above, counted at collection) | 2; rows ported 6-20 |
| `tests/conformance/precondition_rules.{tsv,sh}` | R1-R70 and A-1 to A-7, each mapped to its tests or `n/a` with a reason | 2; filled 6-20 |
| `tests/unit/cluster_checklist.{tsv,sh}` | re-pinned to `v2.0.0rc6` for the 7 modified `tests/unit` cluster files; `test_cluster_transactions.py` rows kept (pre-flight F10) | 19 |
| `tests/conformance/fetch_concurrency_scenarios.sh`, `vectors-concurrency/scenarios.json` | the 96 scenarios, pinned by count and SHA-256 | 3 |
| `tests/conformance/concurrency_scenarios.st`, `_scenario_ops.st`, `concurrency_scenarios_pending.tsv` | the protoBaseST scenario runner (standalone; `group` from 10; `cluster` from 20) and its exact pending list | 3; 10, 20 |
| `tests/interop/concurrency_cases.json`, `py_case.py`, `concurrency_pending.tsv` | the 31 cases re-recorded against rc6; the pending list of `concurrency_actors.st` | 3 |
| `tests/interop/concurrency.sh` | rc6 reference; crossed runs held until 17 | 3, 17 |
| `tests/interop/concurrency_scenarios_crossed.sh`, `py_scenario.py`, `_st_scenario.st` | the 96 scenarios, Python A / protoBaseST B and swapped, one directory | 18 |
| `src/protobase/preconditions.st` | `PBUnit`, `PBKeyRange`, `PBTokens`, `PBReadLog`, `PBPurity`, `PBExtractionProbe` | 6; `PBPurity` 13 |
| `src/protobase/treediff.st` | `PBTreeDiff` | 7 |
| `src/protobase/linking.st` | `PBLink`, `PBLinking` with its constant fine-grained table (pre-flight F14) | 9 |
| `src/protobase/commitplan.st` | `PBCandidate`, `PBDeltaPlan`, the delta check | 10 |
| `src/protobase/transactions.st` | the read log, the linked writes, preparation, pre-pass, R55/D77 | 8-15 |
| `src/protobase/collections.st` | linked versions, intentions, reapplication; opLog retired | 8-12 |
| `src/protobase/indexes.st`, `keygroups.st`, `vectors.st` | precomputed keys, `unique`, groups, catch-up, IVF whole | 13, 14 |
| `src/protobase/avl.st` | positional access on keyed trees | 7 |
| `src/protobase/keyspec.st` | extractor purity wrap and guard (pre-flight F15) | 13 |
| `src/protobase/store.st`, `framing.st` | the v7 root can be replaced and written (pre-flight F6) | 17 |
| `src/protobase/round.st`, `publisher.st` | the runner keeps the publication step; the round flag | 10 |
| `src/protobase/format.st`, `space.st`, `publisher.st` | root version 7, the refusal lifted, the write gate | 17 |
| `src/protobase/cluster/*.st` | protocol 16 then 17, R38, log format 3 | 19, 20 |
| `src/protobase/floor.st`, `modules/base.st` | the floor and the open-then-verify read | 21 (conditional) |
| `src/protobase.st` | import order: `preconditions`, `treediff` after `keys`; `linking` after `collections`; `commitplan` before `round` | 6, 7, 9, 10 |
| `docs/concepts/08-preconditions.md`, `docs/tutorial/05-*.md`, `06-blind-writes.md`, `examples/tutorial/05_*`, `06_*` | the concept page and chapters 5 and 6 | 5, 22 |
| `docs/tutorial/reviews/2026-12-phase4.md` | learner review | 23 |

---

## Durability (the executing controller; the run must survive a machine interruption)

- **The workspace** is `$WORK` = `/home/gamarino/Documentos/proyectos/protoBaseST/.superpowers/sdd/2026-12-23-phase4-preconditions-v7-writes/` (pre-flight F23). It is persistent and git-ignored. It holds:
  - `RESUME.md`: how to resume, the "Deletions owed" list, the leftovers;
  - `progress.md`: the ledger, one line per dispatch, completion, review and fix round, with the base commit;
  - `context-common.md`: this plan's Global Constraints, Testing rules and Review Focus, given to every subagent; the controller writes it before Task 2 is dispatched (pre-flight F23);
  - the briefs, reports and reviews;
  - `scratch/`.
- **Scratch.** Every recording, corpus (`RC6_CORPUS`), extracted rc6 tree, harness output or log worth keeping goes under `$WORK/scratch/<task>/`. `/tmp` is tmpfs on this machine and is lost on reboot. `mktemp -d` trees go under `$WORK/scratch/` too.
- **Checkpoints.**
  - Whenever a coherent step passes its tests, or a failing test is written and its red output pasted, commit `WIP Task N: <step>`, then push.
  - A WIP commit never breaks a test that passed before it. The pending lists of P4-11 are how an interim case is counted.
  - The task's last commit carries its own message.
- **Reports.** Each task report gets a "Progress" line after every checkpoint: done, next, the commit. The next implementer resumes from it and `git log`.
- **No deletion commands** (Global Constraints). Cleanup of scratch trees, retired files and worktrees happens only at the end, with the maintainer present, from the lists in `RESUME.md`.

## Execution notes

- **Model split.** Opus implements and reviews every cluster, safety or concurrency task (1, 3, 6-20, 24). Sonnet implements the mechanical tasks (2, 4, 21, 25) and the documentation tasks (5, 22, 23); an Opus review checks the model's semantics in 5 and 22. Sonnet does every re-review of a fix round.
- **Order.** Task 1 runs before any task that touches the commit path (6 onwards). Tasks 2-5 need no model code and may run in any order after 1. Tasks 6-16 are strictly ordered. Tasks 17 and 18 need 6-16. Tasks 19 and 20 need 17. Task 21 waits on the protoST release and blocks nothing (P4-16). Tasks 22-25 close the phase.
- **Erratum (2026-12-26, phase-final review; Task 2 re-review N3).** Task 2's checklist routing moved rows this plan assigns: of the five `test_tree_diff.py` functions Task 7 ports, one was routed to Task 12 (lists), and the `test_collection_base` and `test_collection_contract` rows Task 9 names were routed to Tasks 11 and 13. The task text below is kept as the briefs read it; the checklists (`tests/unit/preconditions_checklist.tsv`) are the record of which task ported each row.
- **Review rule** (phase-3 speed rules): fix rounds are for Critical and Important findings only. Minors go to the ledger for the phase-final review, but an implementer fixes the Minors they notice in their own code before committing.

---

## Tasks before the model (1-5)

### Task 1: The intermittent failure of `tests/unit/cluster_commit_path.st` (Opus; superpowers:systematic-debugging)

**Done:** commit 5aecabe (the reported failure is unreproduced; checks (5) and (9) fixed). Two questions are carried to Task 10: why all 60 retries conflicted in run 8, and which event ended round 516.

**Files:**
- Test: `tests/unit/cluster_commit_path.st` and a new deterministic reproduction, `tests/unit/cluster_commit_path_interleaving.st`, if Step 2 finds an interleaving.
- Modify: what the root cause names (expected in `src/protobase/store.st`, `cluster/persister.st` or the test).
- Docs: CHANGELOG `### Fixed`, `docs/deviations.md` if a contract changes.

**Interfaces:**
- Consumes: `PBFileStorage` `_writeOperation:` (`store.st:1138`: "PBFileStorage: a write is in progress on this storage: its writes are made by one actor at a time (the space's round runner)"), `_releaseBeside:`, `_endWrite:`, `space sync:`.
- Produces: a cause, stated with evidence. Then either a fix with a test red before it, or a proof that the failing check writes beside the storage's one writer (a test defect), fixed in the test by ordering, never by a delay.

**Steps:**
- [ ] **Step 1: Reproduce on `main` under load.**
  - Loop the test 200 times with `RUN_TIMEOUT` unchanged, beside a load of `nproc` CPU-bound protoST processes (a `[true] whileTrue: [...]` script, each run under `timeout 600`).
  - Log every failing run's stdout and stderr under `$WORK/scratch/task-1/`. Record the failure rate, the failing check number and the storage state in the text.
  - If 0 of 200 fail, run 600 more under a heavier load (`2 x nproc`) before concluding.
  - **A run that never fails is a finding, not a fix.** Report the measured rate, state the brief's report as unreproduced, and continue with Step 2 on code reading.
- [ ] **Step 2: Find the writer.** Read every sender of the storage's write operations that can run while a node's round runner writes:
  - the persister's `persist:` and `unlockRoot`;
  - the test's own `save:`, `pushAtom:` and builds;
  - the rejoin's writes and the close path.

  Which actor wrote, at which check? Instrument with a test-seam log of `{ actor. operation. state }` (listed seam), never with timing.
- [ ] **Step 3: Write the deterministic reproduction.** Order the two writers by futures and seams (no sleep), so the interleaving happens on every run. Run it. Expected: FAIL with the observed text, pasted.
- [ ] **Step 4: Fix the cause.**
  - If a protoBaseST writer violates "one writer per storage", fix the writer.
  - If the test writes beside the runner, order the test after the last writer's future (as `a075d2c` did with `sync:`) and add a check that states the precondition.
  - Re-run Step 3. Expected: PASS. Re-run the Step 1 loop. Expected: 0 failures in 200 under the same load.
- [ ] **Step 5: Run** the regression set:
  - `tests/unit/cluster_commit_path.st`, `cluster_persister.st`, `cluster_persister_recovery.st`;
  - `persister_releases_root_lock.st`, `store_close_race.st`, `store_unlock_beside.st`;
  - `cluster_close_inflight.st`.

  Expected: PASS.
- [ ] **Step 6: Commit** `Task 1: the commit-path write-in-progress failure: <cause>`. The body gives the rates before and after, the cause and the evidence.

### Task 2: The phase checklists, the rule map and the rulings (Sonnet)

**Files:**
- Create: `tests/unit/preconditions_checklist.{tsv,sh}`, `tests/conformance/precondition_rules.{tsv,sh}`.
- Modify:
  - `tests/lib/checklist_rows.sh` (`checklist_run_phase4`);
  - `tests/unit/queries_checklist.sh` and `declarations_checklist.sh`: they accept the phase-4 task ids for re-routed rows (pre-flight F9);
  - `tests/unit/queries_checklist.tsv` and `declarations_checklist.tsv`: rows whose rc4 subject rc6 replaced (merge, `replace=`) are re-routed to this plan's tasks;
  - `docs/decisions.md` (P4-1 to P4-22);
  - `docs/superpowers/specs/2026-12-18-rc6-parity-design.md` (a dated note at line 367, P4-9; "answered by P4-1..P4-7" at line 362).

**Interfaces:**
- Produces `preconditions_checklist.sh`:
  - `TAG=v2.0.0rc6`, plan = this file, task range 3..25;
  - final mode `PHASE4_FINAL=1`, under which rows deferred to a task of this plan are errors, and `deferred phase-5` and `phase-7` rows stay;
  - areas (pre-flight F9, F10):
    - 21 of the 22 files of the table in "What the reference says". `test_cluster_transactions.py` is left out: `cluster_checklist` owns it;
    - `tests/concurrency/test_cluster_preconditions.py` (6) and the 5 modified `tests/concurrency/test_cluster_*` files, all deferred to 19 (the deleted concurrency file had no rows);
    - `tests/conformance/test_concurrency_scenarios.py`;
    - `test_read_paths.py` (16), routed to 15;
    - `test_format_v7.py` (8), routed to 17;
    - `test_no_user_code_under_lock.py` (6), routed to 13, 14 and 19;
    - `test_intents_removed.py` (4): routed to 8 for R55, `n/a` for R53 and R54;
    - `tests/concurrency/test_standalone_group_commit.py` (4), routed to 10;
    - the functions added or changed rc4..rc6 (`git diff`) in `test_dictionary`, `test_hash_dictionary`, `test_list`, `test_set`, `test_counted_set`, `test_repeated_keys_dictionary`, `test_collection_base`, `test_collection_contract`, `test_errors`, `test_format`, `test_format_features` and `test_verify`, routed by subject;
  - re-pins to rc6 of the rc4-pinned `queries_checklist` rows of `test_pager`, `test_indexed_roots` and `test_format_neutral` where rc6 changed them (pre-flight F9).
- Produces `precondition_rules.sh`. Each row is `<rule> <status> <tests>`:
  - status `planned:<task>`, `covered`, `deferred phase-5 <reason>`, or `n/a <reason>`;
  - covered means `<tests>` names existing test files or scenario names;
  - rules R1-R70, A-1 to A-7, P-A to P-G;
  - under `PHASE4_FINAL=1` (default 0) no row is `planned` (controller ruling, Task 2 review I3).
- **Routing:**

  | Subject | Task |
  |---|---|
  | units, tokens, read log, escalation, conflict unit | 6 |
  | diff, positions | 7 |
  | roots, mutables, names, R55, D77 | 8 |
  | Dictionary, HashDictionary, linking, A-7 | 9 |
  | pre-pass, delta, candidate, group | 10 |
  | Set, CountedSet, RKD reads, A-3 for sets | 11 |
  | List, A-1 | 12 |
  | precomputed keys, purity, groups, unique | 13 |
  | catch-up, vectors, A-3 for indexes, A-5 | 14 |
  | ranges, windows, R22, A-2 | 15 |
  | checker | 16 |
  | mark | 17 |
  | crossed R61 | 18 |
  | cluster | 19, 20 |
  | semantic paths | phase-5 |
  | RKD writes | `n/a deviation: P4-10` |

- **Known `n/a` rules:**
  - R53 and R54: protoBaseST never had the intents mode;
  - R62: superseded by this port;
  - R57's file list: informative;
  - the query-cache path of R22 (rc6 required test 5): `n/a deviation: IQ3`, protoBaseST has no query result cache, in both the rule map and the checklist (pre-flight F27).
- R55's `__intentLog` drop is ported (Task 8).

**Steps:**
- [ ] **Step 1: Write both checkers.** Run each with an empty TSV. Expected: FAIL, listing every function or rule as missing.
- [ ] **Step 2: Fill both TSVs** by reading each rc6 test body at the tag. Run them. Expected: PASS, with the counts printed per status.
- [ ] **Step 3: Re-route** the rc4 rows of `queries_checklist.tsv` and `declarations_checklist.tsv` that assert the merge or `replace=`. Run those checkers. Expected: PASS.
- [ ] **Step 4: Write P4-1 to P4-22** from the table above, with their sources. P4-1 to P4-3 and P4-5 to P4-7 (the proposal's 8.1, 8.2, 8.3, 8.5, 8.6, 8.7) carry "accepted by the maintainer 2026-12-23". P4-22 lists `readSet` and `mutableReadSet` with the other removed selectors (pre-flight F3). Add the spec notes: dated notes only, the acceptance text stays unchanged (pre-flight F30).
- [ ] **Step 5: Commit** `Phase 4: model checklists, the rule map, rulings P4-1..P4-22`. The body gives the measured counts per checklist and status.

### Task 3: The contract data and the protoBaseST runners, with exact pending lists (Opus)

**Files:**
- Create:
  - `tests/conformance/fetch_concurrency_scenarios.sh`, `tests/conformance/vectors-concurrency/scenarios.json`, `SHA256SUMS`;
  - `tests/conformance/concurrency_scenarios.st`, `_scenario_ops.st`, `concurrency_scenarios_pending.tsv`;
  - `tests/conformance/vectors-concurrency/state_texts.tsv`: rc6's text of every expected state (pre-flight F11);
  - `tests/interop/concurrency_pending.tsv`.
- Modify:
  - `tests/interop/py_case.py`, which runs under rc6: the `replace` mode becomes "assign a new collection", which rc6 compares against the base (R11), and the `blind` and `replace` modes now differ only in the case's name;
  - `tests/interop/concurrency_cases.json`, re-recorded;
  - `tests/interop/concurrency.sh`, `tests/unit/concurrency_actors.st`, `tests/run_tests.sh` (`TOOLING`).

**Interfaces:**
- Produces:
  - `fetch_concurrency_scenarios.sh`: `git show v2.0.0rc6:tests/conformance/concurrency_scenarios.json`, with 96 scenarios and 37 rows pinned and the SHA-256 written. A second run must be byte-identical.
  - `state_texts.tsv`: written by the fetch script with rc6's `_text` under `$PY_RC6` from the test-extraction recipe (the rc6 tests extracted with `git archive v2.0.0rc6 tests` into `$WORK/scratch/`), pinned by count (the 40 state scenarios) and SHA-256 (pre-flight F11).
  - `concurrency_scenarios.st [--mode standalone|group|cluster]`. For each scenario it:
    1. builds the base in protoBaseST (`_scenario_ops.st`, ported from rc6's `build` :43);
    2. opens A and B on the base;
    3. runs A's operations, then B's;
    4. commits in `order`;
    5. compares the state as exact JSON text or the conflict's `{kind, root, key[, index]}` from `PBConflictError >> unit asDictionary`. `PBSemanticJson` is compact and keeps the Dictionary's order, so `_scenario_ops.st` ports rc6's `describe`, `_pairs` and `_text` (`test_concurrency_scenarios.py:81-129`) exactly: `json.dumps(sort_keys=True)` with the `", "` and `": "` separators, `ensure_ascii`, Python float repr, `_pairs` sorted by the key's `_text`, and the sorts of sets, counted sets and RepeatedKeysDictionaries. The writer is self-tested against `state_texts.tsv` before the scenarios run (pre-flight F11);
    6. on a conflict, also asserts rc6's `database` `'db'` and that the state is unchanged after the failed commit (rc6 :262-284; the cluster assertion "no recovery round ran" is Task 20's) (pre-flight F11).

    A scenario whose operation or `unit` is not yet understood (`keyAtPosition:`, `positionOf:`, `keysAfter:`, `unique`, `nest`, `PBConflictError >> unit`, produced by Tasks 6-15) counts as failing: it is pending and never crashes the run (pre-flight F12).

    Every row of the 37 must have a scenario (rc6 :237). It prints `ran N, pending P, n/a 5 of 96`.
  - `concurrency_scenarios_pending.tsv`, one row per scenario not passing: `<mode> <name> <task> <reason>` (pre-flight F13). This task writes the `standalone` rows; Task 10 adds `group` rows and Task 20 `cluster` rows. A pending scenario that passes, or a failing one not listed, fails the run. The `n/a` rows are the five P4-10 scenarios.
  - `concurrency_cases.json`: the 31 cases with rc6's outcomes, recorded by `py_case.py both` under `$PY_RC6`, pinned by count (31) and the SHA-256 of the outcomes in `concurrency.sh`.
  - `concurrency.sh`: run 1 (the rc6 reference) runs. Runs 2 and 3 (crossed) print `NOTE: held until Task 17: 62 crossed runs (31 cases x 2 roles)` until protoBaseST publishes version-7 roots, that is until `PBFormat respondsTo: #rootWriteVersion` and `PBFormat rootWriteVersion >= 7` (`writeVersion` stays 4, so it cannot key the hold; pre-flight F1), and fail if the held count differs. Task 17 removes the hold.
  - `concurrency_actors.st`: the 31 cases against rc6's outcomes, with `concurrency_pending.tsv` as the exact pending list.

**Steps:**
- [ ] **Step 1: Write the fetch script and the runners** with every scenario and case pending. Run them. Expected: PASS, listing 91 pending and 5 n/a for the scenarios and 31 pending for the cases, so the lists are exact.
  - Red run of the exactness rule (pre-flight F12): in copies of the lists under `$WORK/scratch/task-3/`, plant a pending row for a scenario that passes, and remove the row of a failing one. Expected: each fails the run. Paste the output.
- [ ] **Step 2: Remove from the pending lists, by editing rows, every case that already passes under the old code** (the table rows the old code got right, such as `set_root_other_root_composes`). Their outcome is unchanged by the model. Run again. Expected: PASS. Record which rows passed, with the reason.
- [ ] **Step 3: Assign each remaining pending row to its task** by the routing of Task 2.
- [ ] **Step 4: Commit** `Phase 4: the concurrency contract vendored; runners with exact pending lists; 31 cases re-recorded against rc6`.

### Task 4: `semantic_loading.st` under the cap (Sonnet)

**Files:**
- Modify: `tests/unit/semantic_loading.st`, plus `semantic_loading_part{1..n}.st` wrappers if the split needs them, as P3-26 split the replay.
- Docs: `docs/not-done.md` (the bench (b) entry under phase 7, P4-15).

**Steps:**
- [ ] **Step 1: Measure** the test alone on an idle machine and beside the suite's usual parallel load (`tests/run_tests.sh tests/unit` in the background). Record the wall time and how it splits between the corpus recording and the replay.
- [ ] **Step 2: Cut it into parts.** Use the parts of an exact partition (greedy by record count, P3-26's method), each part under 300 s beside the load (half the cap). Reuse one recording per run (`RC6_CORPUS`, the phase-3 speed rule). `RUN_TIMEOUT` is not raised. The parts must cover every call: pin the replayed total equal to the unsplit count.
- [ ] **Step 3: Run** the parts beside the load. Expected: PASS, each under 300 s, the same total of calls.
- [ ] **Step 4: Write the `not-done.md` entry** for bench (b) (P4-15). Commit `Task 4: semantic_loading in parts under the cap; bench (b) to phase 7`.

### Task 5: Draft the concept page and chapters 5 and 6 (Sonnet; Opus review of the model's semantics)

**Files:**
- Create: `docs/concepts/08-preconditions.md`.
- Modify:
  - `docs/concepts/README.md` (the map);
  - `docs/tutorial/05-transactions-and-conflicts.md`, `06-blind-writes.md` (P4-18);
  - `examples/tutorial/05_*.st`, `06_blind_writes.st`, guarded as pending (P0-2 guard lines);
  - `tests/docs/pending_selectors.tsv`, `docs/tutorial/model/glossary.md` (precondition, intention, unit, base, current, linked collection; each with a Smalltalk analogue or "no analogue").

**Content.** The proposal's section 3, for readers who do not know the model, problem first (spec 7.5):
- two clerks change two keys of one dictionary;
- a counter;
- a blind write that used to lose an update.

Then:
- the closed list as a table with protoBaseST's selectors;
- reading is declaring (P-E);
- the snapshot as the escape (R21);
- a `run:` block may run several times (R70);
- lock cells with an owner and an expiry (R70);
- identifiers without a shared counter (R70);
- "verify and add" and "verify reference" (R70);
- the known limits (hot keys, traversals, no fairness, one ordering point).

GemStone is compared as the proposal does: "in the tradition GemStone opened", reduced-conflict classes held loosely. Chapter 6 replaces "the last writer wins" with the two replacements of P4-7.

**Steps:**
- [ ] **Step 1: Write** the page and the two chapters, then the programs, which self-check and are guarded pending.
- [ ] **Step 2: Run** `tests/docs/model_glossary_order.sh`, `tutorial_chapters_sync.sh`, `markdown_anchors.sh` and `reference_selectors.sh`. Expected: PASS, with the programs reporting SKIP (pending).
- [ ] **Step 3: Commit** `docs: draft of the precondition model concept page and chapters 5 and 6`.
- [ ] **Step 4: Record the drafts for the maintainer** (spec 7.6, pre-flight F29): write their paths in `.superpowers/sdd/2026-12-23-phase4-preconditions-v7-writes/RESUME.md` and in the task report, which the phase report carries.

---

## The model (6-16)

### Task 6: Units, tokens, the read log and the conflict's unit (Opus)

**Files:**
- Create: `src/protobase/preconditions.st`, `tests/unit/precondition_units.st`, `tests/unit/read_log.st`.
- Modify: `src/protobase/errors.st` (`PBConflictError` `unit`, `database`), `src/protobase/transactions.st` (`_tokenOf:` -> `PBTokens of:`), `src/protobase.st`.

**Interfaces:**
- Produces:
  - `PBUnit kind:root:key:index:`, `kindName`, `asDictionary`, `=`, `hash`. `asDictionary` follows rc6's `_unit`: no `key` for a `#range` unit, no `index` when it is nil (pre-flight F26);
  - `PBKeyRange root:index:low:high:lowInclusive:highInclusive:`, `includesOrderKey:`;
  - `PBTokens of:`, `same:as:`;
  - `PBReadLog empty`, `record:expected:`, `recordRange:`, `caughtUp:expected:`, `includes:`, `isWhole:`, `preconditions`, `ranges`;
  - `PBReadLog class >> escalationLimit` (1024) and `indexCatchUpRounds` (3);
  - `PBConflictError class >> text:unit:database:`.
- The whole token for an escalation comes from a block the transaction gives (`PBReadLog wholeToken: aBlock`), as `ReadLog(whole_token=)` (:167).

**Steps:**
- [ ] **Step 1: Write the failing tests,** porting `test_preconditions_core.py` (13). They include:
  - "10 and 10.0 are one unit with two tokens" (P4-24);
  - "an atom's token is its pointer, never loaded" (a stub counts no load);
  - "first observation wins" (R9);
  - "the 1025th fine unit of one root replaces them all by `#whole` with the base's whole token", and 1024 does not;
  - "ranges widen";
  - "a unit's `asDictionary` is rc6's `{kind, root, key, index}`" (cluster units: `root` nil, `key` the cell name);
  - "a `#range` unit's `asDictionary` has no `key`" and "a unit with a nil index has no `index`", one test each (pre-flight F26).

  Run them. Expected: FAIL (no class), pasted.
- [ ] **Step 2: Implement.** Run. Expected: PASS. Run `tests/unit/tx_*.st` (pre-flight F22) and `concurrency_actors.st`. Expected: unchanged results, since `PBTokens` is the same token.
- [ ] **Step 3: Update** the checklist rows (13 ported, plus the `test_errors` rows Task 2 routed here from the rc4..rc6 changes; pre-flight F9) and the rule rows R6-R9 and R66 (the escalation itself). Commit `Task 6: units, tokens, the read log, the conflict's unit`.

### Task 7: Positional access on keyed trees and the structural diff (Opus)

**Files:**
- Create: `src/protobase/treediff.st`, `tests/unit/tree_diff.st`, `tests/unit/dict_positions.st`, `tests/interop/tree_diff_identical.sh`, `tests/interop/py_tree_diff.py`.
- Modify: `src/protobase/avl.st` (`keyAtPosition:`, `countBelow:` on `_PBTree` from the node counts), `src/protobase/collections.st` (`PBDictionary >> keyAtPosition:`, `positionOf:`, with no recording yet; Dictionary only, as rc6, because a hash order has no reference; pre-flight F17).

**Interfaces:**
- Produces:
  - `PBTreeDiff class >> sameSubtree: a as: b`: true only for the same object, or two saved nodes with equal `PBAtomPointer`s;
  - `changedKeysFrom: oldRoot to: newRoot` (an Array in key order);
  - `changedEntriesFrom:to:` (`{key. oldValueOrAbsent. newValueOrAbsent}`);
  - `changedPositionsFrom:to:stop:`;
  - `changedBucketMembersFrom:to:elementOf:` (HashDictionary buckets).

  They mirror `diff.py` :48-228.

**Steps:**
- [ ] **Step 1: Write the failing tests.**
  - Port `test_tree_diff.py` (5).
  - Add the Review Focus 2 cases: two trees equal by value with no shared node give every key; a tree and its path-copied successor give exactly the changed keys; a changed count, a changed bucket member and a `PBValueBox` change appear; the empty tree; `#absent` on both sides.
  - `dict_positions.st` (`PBDictionary` only; "`PBHashDictionary` does not understand `keyAtPosition:`", pre-flight F17): 0-based, negative from the end, out of range with rc6's text (`dictionaries.py:222-234`), `positionOf:` of an absent key with A-4's text.
  - `tree_diff_identical.sh`: 200 seeded pairs of trees built in Python with rc6 and written to a space; protoBaseST's changed keys equal rc6's `changed_keys` on the same pairs, pinned by count.

  Run. Expected: FAIL.
- [ ] **Step 2: Implement.** Run. Expected: PASS. Run `tests/unit/avl_*.st` and `tests/interop/avl_ops_identical.sh`. Expected: PASS, with tree shapes unchanged.
- [ ] **Step 3: Update rows** (`test_tree_diff.py`, R17, A-4). Commit `Task 7: positional access on keyed trees and the structural diff`.

### Task 8: Roots and mutables under the model; the merge retired (Opus)

**Files:**
- Modify:
  - `src/protobase/transactions.st`: the read log in `PBTxState` in place of `reads`, `mreads`, `replaced` and `mexpected`; `_merged:onto:` and `replace:` removed; `readSet` and `mutableReadSet` removed (pre-flight F3);
  - `src/protobase/space.st` (`PBSnapshot` and the version view: `rootNamesAfter:` and `mutableNamesAfter:`, pre-flight F16);
  - `src/protobase/collections.st` (the opLog machinery removed);
  - `src/protobase/publisher.st` (no merge);
  - `src/protobase/cluster/round.st`: the cluster build shares `_buildOn:stamp:` and sends `_markConsumed` (:295), removed here (pre-flight F7);
  - `tests/unit/_ivar_allowlist.txt`: the `log complete consumed` instance variables go (pre-flight F32).
- Rewrite in place (P4-17):
  - `tests/unit/rebase_{dictionary,hashdict,set,counted_set,counters}.st`, `oplog_complete.st`, `consumed_d33.st`;
  - `idx_merge.st`, `idx_merge_extractor.st`: each to the rule that replaces it (an unlinked collection assigned to a root replaces it, compared against the base, R11), with the rc6 test it matches named in its header.
- Rewrite in place also every other sender of the removed API (pre-flight F2):
  - unit tests: `tx_blind_merge.st`, `tx_replace.st`, `tx_refusals.st` (:27, :100-102), `tx_after_end.st` (:53), `tx_commit_basic.st` (:60, :71), `counted_set_ops.st` (:20, :41), `hashdict_set_ops.st` (:18, :67), `bucket_collisions.st` (:56), `indexed_refusal.st` (:77-78; the unknown-kind case moves to a write onto it), `vec_collections.st` (:348, :356);
  - interop helpers: `tests/interop/_case_ops.st` (:195), `_st_index_ops.st` (:136-139), `_st_vector_ops.st` (:158);
  - benches: `bench/tx_workload.st` (:20) and `query_workload.st` (:54). A blind write now conflicts, so their self-reported work is re-pinned in their runners;
  - `docs/tutorial/erp.md`: the blocks that taught the merge and the opLog are rewritten, and `tests/docs/tutorial_snippets.st` (:159-162) is regenerated with them. The rest of `erp.md` stays Task 22's.
- Readers of `readSet` and `mutableReadSet` move to the read log's `preconditions` (unit -> token) (pre-flight F3): `tx_read_set.st`, `tx_atom_depth.st`, `tx_commit_basic.st`, `tx_mutables.st`, `tx_states.st`, `tests/interop/_st_dump.st`. No shim (P4-22).
- A rewritten test keeps the check labels that checklist rows cite, or this task edits those rows: `queries_checklist.tsv:359-360` (`vec_collections.st`), `registry_checklist.tsv:155` (`tx_refusals.st`) (pre-flight F2).
- Create: `tests/unit/precondition_roots.st`, `tests/unit/precondition_mutables.st`.
- Docs: `docs/reference.md` (transactions; `readSet` and `mutableReadSet` removed), CHANGELOG "Changed (incompatible)" (including both, pre-flight F3).
- Docs, moved with the behaviour (pre-flight F5): `docs/deviations.md:125-167` ("Indexed collections are ... merged", "A mergeable log", "Counted-set logs") are retired, each with a line saying why (R58).
- Docs (pre-flight F32): a P4 row in `docs/decisions.md` amending decision 11's note on the `consumed` Atom.

**Interfaces:**
- Produces, rc6's `transactions.py:3224-3700` in Smalltalk:
  - an object root's read or write records `#root` with the base value (R2, R8);
  - an absent root records `#root` `#absent`;
  - a collection root's read records `#rootPresence` (linked copies come in Task 9; until then a collection root read records `#whole`, coarser and safe, P-A);
  - `rootNames` records `#rootNames` with the base's name tuple; `mutableNames` records `#cellNames`;
  - `rootNamesAfter:` and `mutableNamesAfter:` exist on the snapshot and the version view only; a transaction has neither (rc6 `iter_root_names(after=)` :636, :810; pre-flight F16);
  - `getMutable:` records `#cell`;
  - `newMutable:value:` records `#cell` `#absent`;
  - `setMutable:value:` and `removeMutable:` record `#cell` with the base value. A blind write is compared too.
- The full check under the root against R1 (the pre-pass comes in Task 10). The rc6 conflict texts come from `_root_violation` :4826 and `_cell_violation` :4922.
- A commit drops a leftover `__intentLog` (R55) and a `__commitReport` it does not write (D77), as `_applied_maps` :4734 does.

**Steps:**
- [ ] **Step 1: Write the failing tests:**
  - port the object, absent, names and mutables tests of `test_precondition_roots.py` (20), and `test_precondition_mutables.py` (14). Its tests that assert `root_presence` or linked behaviour need Task 9: mark their rows `deferred 9` (pre-flight F21);
  - port `test_intents_removed.py`'s rows for R55 (its R53 and R54 rows are `n/a`: protoBaseST never had the intents mode) (pre-flight F9);
  - add the snapshot and version-view cases of `rootNamesAfter:` and `mutableNamesAfter:` (strictly after, sorted) (pre-flight F16);
  - port the rows of `test_transactions.py` and `test_mutable_object.py` that Task 2 routed here;
  - add "a blind `setMutable:value:` over a concurrent change conflicts naming `#cell`";
  - add "removing a cell another transaction removed conflicts";
  - add "`setRootObject:value:replace:` is not understood";
  - add "a commit over a version holding `__intentLog` drops it" and the same for `__commitReport`, both read back by rc6 in a v4 space.

  Run. Expected: FAIL.
- [ ] **Step 2: Implement.** Run. Expected: PASS.
- [ ] **Step 3: Rewrite the old-behaviour tests, helpers and benches** listed under Files. Run them (the benches through their runners, with the re-pinned work), and `tests/docs/tutorial_snippets.st`. Expected: PASS. Run the scenario runner and `concurrency_actors.st`, and edit out the pending rows this task fixed.
  - The removal of the merge breaks cases that Task 3 removed from the lists because the old merge passed them (two writers of different keys), until Task 9 links collections. Add those rows back to `concurrency_scenarios_pending.tsv` (`<mode> <name> 9 <reason>`, pre-flight F13) and to `concurrency_pending.tsv`, with the reason "merge retired, linked copies in Task 9". P4-11 counts them (pre-flight F4).

  Expected: PASS with the exact lists.
  - Run `tests/unit/cluster_*.st` in slices, each under 10 minutes and the `_one_worker.sh` variants serially. Expected: PASS (pre-flight F7).
- [ ] **Step 4: Update rows** (R1-R3, R5, R10, R13, R23, R55, the roots and mutables table rows). Commit `Task 8: roots and mutables under the precondition model; the blind-write merge retired`.

### Task 9: Linked Dictionary and HashDictionary; persisted links (Opus)

**Files:**
- Create: `src/protobase/linking.st`, `tests/unit/precondition_dictionary.st`, `tests/unit/linked_collections.st`.
- Modify: `src/protobase/collections.st` (the link and `_changes` ivars, intentions per version, `_reapplied:on:prepared:`), `src/protobase/transactions.st` (linked writes, A-7 in the preparation's saves), `src/protobase/codec.st` (the encoder records a nested linked version while recording is on, A-7), `tests/unit/_ivar_allowlist.txt`.

**Interfaces:**
- Produces:
  - `PBLink transaction: aTx root: aName`;
  - `PBLinking class >> isFineGrained: aClass` (`linking.py:316-342`). The fine-grained table is a constant set at class initialization (the six collection classes), with no run-time registration selector: no mutable process-wide state (pre-flight F14);
  - `recordRead: aCollection unit: aUnit expected: aToken`, `recordWhole:` and `recordPersisted: aLink`;
  - `PBDictionary >> getAt:`, `has:`, `getAt:default:` record `#key` on a linked version (with the R18 rule: a key the version wrote reads its own value and adds none);
  - `setAt:value:` and `removeAt:` add an intention;
  - `size`, `do:`, `keys`, `items` and `keyAtPosition:` record `#whole`;
  - every read of a linked Dictionary or HashDictionary that is not in the closed list records `#whole` (P-B): `values`, `keysAndValuesDo:`, `count`, `isEmpty`, `notEmpty`, `elements`, `positionOf:` (Dictionary only, pre-flight F17), `asQueryPlan`, and any other (pre-flight F19).
- Reapplication per key on the current collection (R34) after `#rootPresence` (R12). A class change recorded as a conflict on `#rootPresence`.

**Steps:**
- [ ] **Step 1: Write the failing tests:**
  - port `test_precondition_dictionary.py` (16) and `test_linked_collections.py` (20);
  - port the `test_precondition_roots.py` rows marked `deferred 9` (`root_presence` and linked roots; pre-flight F21), and the rows Task 2 routed here from the rc4..rc6 changes to `test_dictionary`, `test_hash_dictionary`, `test_collection_base` and `test_collection_contract` (pre-flight F9);
  - one case per unlisted read above: it records `#whole` (pre-flight F19);
  - "two derived branches, one assigned: only its intentions publish" (rc6 required test 6);
  - "a linked version written to another root, a cell, a record field and inside a tuple records `#whole` of its source" (A-7, Review Focus 1);
  - "a linked copy of another transaction stored here records `#root` only".

  Run. Expected: FAIL.
- [ ] **Step 2: Implement.** Run. Expected: PASS. Run `tests/unit/dict_ops.st`, `hashdict_set_ops.st` and the scenario and case runners, editing their pending lists. The rows Task 8 added back with the reason "merge retired, linked copies in Task 9" are removed (pre-flight F4). Expected: PASS.
- [ ] **Step 3: Update rows** (R11, R12, R18, R40-R47, A-7, the dictionary rows). Commit `Task 9: linked dictionaries, intentions per version, persisted links`.

### Task 10: The commit protocol: preparation and pre-pass in the caller, delta validation, group commit (Opus)

**Files:**
- Create: `src/protobase/commitplan.st`, `tests/unit/prepass.st`, `tests/unit/delta_equivalence.st`.
- Modify: `src/protobase/transactions.st` (`commit`: close, prepare, pre-pass, `enqueue:`), `src/protobase/round.st` (`PBCommitEntry` carries the candidate; the round flag P4-14), `src/protobase/publisher.st` (`publishGroup:` keeps only step 4), `src/protobase/cluster/round.st` (the cluster build shares the path; pre-flight F7), `tests/conformance/concurrency_scenarios.st` (`--mode group`), `tests/conformance/concurrency_scenarios_pending.tsv` (the `group` rows, pre-flight F13), `tests/unit/_ivar_allowlist.txt` (the seams, pre-flight F14).

**Interfaces:**
- Produces:
  - `PBCandidate pointer:space:root:objects:mutables:plan:`;
  - `PBDeltaPlan preconditions:ranges:` with `checkFrom: r0 to: r1` (answers nil or a `PBConflictError`);
  - `PBTransaction >> _prepass` (answers a `PBCandidate` or nil);
  - `PBDatabase >> verifyDelta: aBoolean`, a per-space test seam, off by default (rc6's `_VERIFY_DELTA`): an `Atom` held by the space's round runner or `PBDatabase`, set by the test on its own space, in the manner of P4-14. There is no class-side switch (pre-flight F14);
  - `changedUnits` for `PBDictionary` and `PBHashDictionary`, the units the delta check compares (rc6 `changed_units`, `base.py:734`, called by `_delta_check_collection`, `transactions.py:5003-5029`). The default is `#whole` (pre-flight F19);
  - no candidate (no published root, or any other cause the pre-pass cannot read R0) means the full check against R1, implemented generically. Task 19 adds the cluster cause (`_prepassUnavailable`) (pre-flight F31);
  - `PBRoundRunner >> _inRound`, the listed seam.
- In a round, each entry after the first is validated against the round's current root (R32, R65). The candidate serves any entry whose current is still its R0 by pointer (A-6).

**Steps:**
- [ ] **Step 1: Write the failing tests:**
  - port `test_prepass.py` (9);
  - "with the root unchanged, the round does no storage read and no reapplication" (rc6 required test 8; a storage read counter seam);
  - "with the root changed, it validates by diff and reapplies once";
  - "a pre-pass conflict never enqueues" (the runner's queue stays empty);
  - `delta_equivalence.st`: 2 000 seeded transaction pairs over the operations Tasks 8-9 implement, with the space's `verifyDelta: true`, 0 mismatches, the checks counted (Task 16 raises it to at least 10 000);
  - the scenario runner in `group` mode, with its `group` pending rows (`group <name> <task> <reason>`, pre-flight F13);
  - port `tests/concurrency/test_standalone_group_commit.py` (4) (pre-flight F9);
  - "with no candidate, the full check runs against R1" (pre-flight F31).

  Run. Expected: FAIL.
- [ ] **Step 2: Implement.** Run. Expected: PASS. Run `tests/unit/round_*.st`, `concurrency_actors.st` and both scenario modes. Expected: PASS. Run `tests/unit/cluster_*.st` in slices, each under 10 minutes and the `_one_worker.sh` variants serially. Expected: PASS (pre-flight F7).
- [ ] **Step 3: Investigate the two questions carried from Task 1** (pre-flight F31; `task-1-report.md` in `$WORK`, evidence under `$WORK/scratch/task-1/`). Record each answer in the task report, or state that it was not reproduced and what was tried:
  - run 8 of the loaded loop after the fix (`scratch/task-1/loop4/`): why did all 60 retries of one commit to root `counter` conflict (`b2-1: PBConflictError ... was changed by a concurrent commit`)? It is not a lease-window refusal. Nothing was lost or applied twice;
  - run 516 (`scratch/task-1/loop2/`): which event ended n2's round between the noted `'send paused'` and the test's read? It was not the lease timer (`repro9/`); a close of the round or its last resort is the suspect.

  Also re-check, on the rewritten path, Task 1's finding that no sender writes to a storage beside the round runner (`task-1-review.md`).
- [ ] **Step 4: Update rows** (R31-R36, R39, R64, R65, A-6). Commit `Task 10: preparation and pre-pass in the caller, delta validation, group commit`.

### Task 11: Sets, counted sets and RepeatedKeysDictionary reads (Opus)

**Files:**
- Create: `tests/unit/precondition_sets.st`.
- Modify: `src/protobase/collections.st` (`PBSet`, `PBCountedSet` linked; `PBRepeatedKeysDictionary` reads record `#records`).

**Interfaces:**
- Produces, on linked versions:
  - `PBSet add:` (no precondition), `remove:` (`#element` present, or still absent), `union:` and `difference:` (one per element), `intersection:` (`#whole`), `has:` (`#element`);
  - `PBCountedSet add:` and `remove:` compose per element (`c -> max(c - removes, 0) + adds`, D26), and `countOf:` and `has:` record `#count`;
  - `PBRepeatedKeysDictionary getAt:` and `has:` record `#records` (reads only, P4-10).
- On an indexed collection, a removal records its declared fine unit at the write (A-3; the indexes come in Task 13, and this task leaves the hook). The A-3 rows stay `deferred 14`: Task 14 writes their cases into `precondition_sets.st` (pre-flight F20).
- `changedUnits` for `PBSet`, `PBCountedSet` and `PBRepeatedKeysDictionary`, the units the delta check compares (rc6 `changed_units`, `base.py:734`); the default is `#whole` (pre-flight F19).

**Steps:**
- [ ] **Step 1: Write the failing tests:** port `test_precondition_sets.py` (40) and `tests/concurrency/test_counters.py` (5) as seeded actor runs, the A-3 rows marked `deferred 14` (pre-flight F20). Port the rows Task 2 routed here from the rc4..rc6 changes to `test_set`, `test_counted_set` and `test_repeated_keys_dictionary` (pre-flight F9). Run. Expected: FAIL.
- [ ] **Step 2: Implement.** Run. Expected: PASS. Run `tests/unit/counted_set_ops.st`, `hashdict_set_ops.st` and the runners, editing the pending lists. Expected: PASS.
- [ ] **Step 3: Update rows. Commit** `Task 11: sets, counted sets and RepeatedKeysDictionary reads under the model`.

### Task 12: Lists (Opus)

**Files:**
- Create: `tests/unit/precondition_list.st`.
- Modify: `src/protobase/collections.st` (`PBList` linked, R48).

**Interfaces:**
- `appendLast:` and `extend:` need no precondition and are appended in commit order.
- `setAt:value:` of a base position records `#position` with its base value. `getAt:` of a base position records `#position`.
- A position at or past the base length, or a negative one, records `#whole` (A-1).
- `insertAt:value:`, `removeAt:`, `appendFirst:`, `sliceFrom:to:`, `head:` and `tail:` record `#whole`, and after them every operation reads the list as already whole (R14, R19).
- `changedUnits` for `PBList`, the units the delta check compares (rc6 `changed_units`, `base.py:734`); the default is `#whole` (pre-flight F19).

**Steps:**
- [ ] **Step 1: Write the failing tests:**
  - port `test_precondition_list.py` (33), and the rows Task 2 routed here from the rc4..rc6 changes to `test_list` (pre-flight F9);
  - A-1's case: base `#(1 2 3)`; A appends 7 and sets position 3 to 8; B appends 9 and commits first. A's commit conflicts on `#whole`, and the published state is a serial one.

  Run. Expected: FAIL.
- [ ] **Step 2: Implement.** Run. Expected: PASS. Run `tests/unit/list_ops.st`, `list_positions.st` and the runners. Expected: PASS.
- [ ] **Step 3: Update rows** (R14-R16, R19, R48, A-1). Commit `Task 12: lists under the precondition model`.

### Task 13: Indexes I: precomputed keys, pure extractors, equality groups, `unique` (Opus)

**Files:**
- Create: `tests/unit/precondition_indexes.st`, `tests/unit/extractor_purity.st`, `tests/unit/unique_index.st`, `tests/unit/purity_under_root.st`, `tests/interop/unique_index_bytes.sh` (pre-flight F18).
- Modify: `src/protobase/indexes.st` (maintenance from prepared keys; `unique`), `src/protobase/keygroups.st` (group units), `src/protobase/preconditions.st` (`PBPurity`, `PBExtractionProbe`), `src/protobase/keyspec.st` (the guard around every extractor call, pre-flight F15), `src/protobase/transactions.st` (`_prepareWrites`), `docs/queries.md` ("Extractors and their purity contract").

**Interfaces:**
- Produces:
  - `PBIndexedCollection >> _prepareChanges` answers the prepared keys (R24), computed in the caller under `PBPurity extracting:`;
  - `#indexDefs` is recorded for every transaction with intentions on an indexed collection (R25);
  - `addIndex:` and `removeIndex:` record `#whole` (R26);
  - an equality lookup through a query records `#indexGroup` (R28);
  - `PBEqualityIndex name:keySpec:unique:` (after `PBIndex class >> name:keySpec:`, pre-flight F25) and `isUnique` (R29);
  - every extractor call in `PBKeySpec >> extract:` (`keyspec.st:242`) is preceded by `PBPurity class >> checkNotHoldingRoot: 'The key extractor <name>'` and runs under `PBPurity extracting:`, as rc6's `KeySpec.extract` (`keyspec.py:236-237`, `purity.py:89-100`). The check is a resumable notification answered by the round runner's round (dynamic scope, no global state). It raises `PBUnexpectedError` with rc6's text (P4-12 mapping). The `_inRound` hook of P4-14 stays for the tests (pre-flight F15);
  - `#indexDefs` is recorded for `indexNames`, and `#whole` plus `#indexDefs` for `getIndex:` (pre-flight F19);
  - `changedIndexGroups`, the groups the delta check compares, with rc6's `EVERYTHING` (`base.py:742-753`) (pre-flight F19).
- Bytes: a unique index's state carries `unique` true. Its bytes equal rc6's, proved two ways by `tests/interop/unique_index_bytes.sh`: rc6 reads a protoBaseST-written (version-4 root) space holding a unique index, and protoBaseST reads an rc6-written one. The change-by-the-other round trip of `index_both_directions.sh` needs writes to format-7 spaces and is Task 17's (pre-flight F18).

**Steps:**
- [ ] **Step 1: Write the failing tests:**
  - port `test_precondition_indexes.py` (17), `test_extractor_purity.py` (7) and `test_unique_index.py` (9);
  - `purity_under_root.st`, in standalone and group modes: an extractor that fails the test when `_inRound` is true, over an indexed collection's reapplication (rc6 required test 3);
  - "an extractor that reads through a transaction fails with `PBUserError`" (required test 4);
  - "an extractor called while the root is held raises `PBUnexpectedError` with rc6's text" (pre-flight F15);
  - port `test_no_user_code_under_lock.py`'s rows routed here (pre-flight F9);
  - "`indexNames` records `#indexDefs`; `getIndex:` records `#whole` and `#indexDefs`" (pre-flight F19);
  - "two transactions insert different keys with one indexed value into a unique index: one commits, the retry fails with `PBValidationError`" (required test 7).
  - `unique_index_bytes.sh`, both directions (pre-flight F18).

  Run. Expected: FAIL.
- [ ] **Step 2: Implement.** Run. Expected: PASS. Run `tests/unit/idx_*.st`, `qry_*.st` and the runners. Expected: PASS.
- [ ] **Step 3: Write the rewritten deviations.** These are the extractor's cost inside the commit, the extractor's exception as a build error and the "Worth knowing" note (`deviations.md:139`, `:243`, `:1348-1361`, `:1569`): each entry is retired with a line saying why (R58). Keep to these extractor entries: the merge and opLog entries of `:125-167` were retired by Task 8 (pre-flight F5).
- [ ] **Step 4: Measure** the purity probe (Not-confirmed item 3, settled in this step; pre-flight F24) with `bench/run_tx.sh`, serially, `perf stat -r 3`, before and after. Record it in the report and, if over 5 %, as a P4 row.
- [ ] **Step 5: Update rows** (R24-R29, P-C). Commit `Task 13: indexes from precomputed keys, pure extractors, unique equality indexes`.

### Task 14: Indexes II: the `addIndex:` catch-up, vector indexes, indexed counters (Opus)

**Files:**
- Create: `tests/unit/index_catch_up.st`.
- Modify: `src/protobase/transactions.st` (`_catchUp:`, at most 3 rounds), `src/protobase/vectors.st` (exact and hnsw from the precomputed vector; IVF-Flat takes `#whole`, R30), `src/protobase/collections.st` (A-3 declared units), `tests/unit/purity_under_root.st` (a vector-indexed case), `tests/unit/precondition_sets.st` (the A-3 cases, pre-flight F20).

**Interfaces:**
- A transaction whose only operations on a collection are `addIndex:` or `removeIndex:`, with no other read, catches up: the changed elements from the base to R0 by diff, applied to the index under construction outside the lock, at most `PBReadLog indexCatchUpRounds` times (R69). Removals come before additions.
- A concurrent duplicate under a unique index is `#whole`, and its retry fails with `PBValidationError` (A-5).

**Steps:**
- [ ] **Step 1: Write the failing tests:**
  - port `test_index_catch_up.py` (18);
  - the A-3 cases ("10 replaced by 10.0 under an index: two removals of that element conflict"), in `tests/unit/precondition_sets.st`, turning the rows Task 11 left `deferred 14` to ported (pre-flight F20);
  - port `test_no_user_code_under_lock.py`'s rows routed here (pre-flight F9);
  - "an ivf_flat collection's write takes `#whole`";
  - the vector case of the root hook.

  Run. Expected: FAIL.
- [ ] **Step 2: Implement.** Run. Expected: PASS. Run `tests/unit/vec*.st`, `cluster_vector_retrain.st` and the runners. Expected: PASS.
- [ ] **Step 3: Rewrite** `tests/interop/concurrency_cases.json`'s two `index-add-*` and two `vector-indexed-*` expectations: they are rc6's re-recorded outcomes (Task 3), so this is only the pending-list edit. Update rows (R30, R69, A-3, A-5). Commit `Task 14: the addIndex: catch-up, vector indexes and indexed counters`.

### Task 15: Reads through queries, pagers and windows; ranges (Opus)

**Files:**
- Create: `tests/unit/precondition_ranges.st`, `tests/unit/precondition_read_paths.st`.
- Modify: `src/protobase/query.st`, `planner.st`, `plans.st`, `pager.st` (record what the plan read), `src/protobase/collections.st` (`keysAfter:`, `keysAfter:do:`, on `PBDictionary` only, as rc6; pre-flight F17).

**Interfaces:**
- What each read records (R22, R67, R68, A-2):
  - an equality-index plan records `#indexGroup`;
  - a range-index scan records a `PBKeyRange` over the index's keys;
  - a window of dictionary keys records a range from its start to the last key given, or to the end;
  - an offset window records from the first key (A-2);
  - an unindexed query, a vector search and a pager record `#whole`.
- The delta check fails a range when a changed key of the diff lies inside it.
- protoBaseST has no query result cache (ruling IQ3): the query-cache path of R22 is `n/a deviation: IQ3` in its rule-map and checklist rows (pre-flight F27).
- A transaction has no `rootNamesAfter:`; its root-name read path is `rootNames`, which already records `#rootNames` (pre-flight F16).
- The semantic layer's path is `deferred phase-5` (sessions over transactions are refused, `semsession.st:107`).

**Steps:**
- [ ] **Step 1: Write the failing tests:**
  - port `test_precondition_ranges.py` (12) and `test_read_paths.py` (16), the latter in `precondition_read_paths.st` (pre-flight F9);
  - `precondition_read_paths.st`, one case per path: query, pager, planner window, `keysAfter:`, `keysAfter:do:` left early, `rootNames` (no `rootNamesAfter:` case, pre-flight F16). Each case: a transaction reads, a concurrent commit changes what was read, and the first commit conflicts naming the unit or range (rc6 required test 5, Review Focus 1).
  - The same paths with the concurrent change outside what was read commit.

  Run. Expected: FAIL.
- [ ] **Step 2: Implement.** Run. Expected: PASS. Run `tests/unit/qry_*.st`, `qry_pager_*` (the `_one_worker.sh` variants serially) and the runners. Expected: PASS, with both pending lists holding only rows of Tasks 17-20 and the n/a rows.
- [ ] **Step 3: Update rows** (R20-R22, R67, R68, A-2). Commit `Task 15: reads through queries, pagers and windows record their units and ranges`.

### Task 16: The serializability checker and the delta equivalence at scale (Opus)

**Files:**
- Create: `tests/unit/serializability.st`, `tests/unit/_serial_model.st`.
- Modify: `tests/unit/delta_equivalence.st` (all operations, at least 10 000 delta checks, with the space's `verifyDelta: true`), `tests/unit/_ivar_allowlist.txt` (the plant seam, pre-flight F14), `src/protobase/transactions.st` (the plant seam).

**Interfaces:**
- The port of `tests/concurrency/test_serializability.py` (5 functions), built on `tests/support/serial_model.py`'s model:
  - actors run seeded random transactions over the closed list;
  - the commit order and each program are recorded;
  - the committed transactions are re-run serially, in commit order, on an in-memory model;
  - every value each read and the final state must match.
- The planted-defect seam is per space, never process-wide: an `Atom` held by the space's round runner or `PBDatabase`, set by the test on its own space. Port the plants of rc6's `tests/support/plant_defects.py` (pre-flight F14).
- Pinned seeds, with the counts printed (`transactions committed`, `conflicts`, `reads checked`).

**Steps:**
- [ ] **Step 1: Write the checker against a planted defect** (the per-space seam, for example one that skips one unit's recording, and each of rc6's plants; pre-flight F14). Expected: FAIL, naming the seed and the mismatch. This is the checker's own red run.
- [ ] **Step 2: Run without the plant.** Expected: PASS over the pinned seeds. Run `delta_equivalence.st`. Expected: 0 mismatches over at least 10 000 checks, with the count printed.
- [ ] **Step 3: Commit** `Task 16: the serializability checker and delta equivalence over every operation`.

---

## Writing format 7 and the cross-runtime contract (17-18)

### Task 17: Root format 7 on publish, the write gate, the interop harnesses on rc6 (Opus)

**Files:**
- Modify:
  - `src/protobase/format.st`: `rootWriteVersion` 7, `rootVersionOver: anArrayOfVersions` (`format.py:246-262`), `writeRefusalFor:` kept only while a sender remains (the cluster refusals until Task 19); retired if none does (pre-flight F33);
  - `src/protobase/publisher.st`, `space.st`: the refusal of 5-8 lifted, the P4-19 gate; `publisher.st:168` writes the root record with the new constructor;
  - `src/protobase/store.st`: `replaceRoot:` (:1017) refuses a current root above `writeVersion`, which would refuse the second commit on a v7 space; the check becomes "above `PBFormat readableVersions` max", or follows the P4-19 gate (pre-flight F6);
  - `src/protobase/framing.st`: `PBRootRecord class >> version:segment:offset:epoch:`, because `segment:offset:epoch:` (:221) writes version 4 (pre-flight F6);
  - `tests/interop/env.sh` (P4-20) and the harnesses Step 4 lists;
  - `tests/interop/concurrency.sh`: remove the hold explicitly (it is keyed on `PBFormat rootWriteVersion >= 7`; pre-flight F1);
  - `tests/interop/index_both_directions.sh`: gains a unique index, for the change-by-the-other round trip (pre-flight F18);
  - the conformance tests that compared a root record protoBaseST wrote with an rc4 vector (they compare with rc6's).
- Create: `tests/unit/root_format7.st`, `tests/interop/v050_refuses_v7.sh`, `tests/unit/semantic_write_gate.st`.

**Interfaces:**
- Every root protoBaseST publishes is version `max(7, the replaced root's version, the highest segment version it wrote)`.
- Segments keep the lowest version their records need: format-4 records are still written as 4 (Review Focus 5).
- The upgrade is one-way.
- Cluster roots stay version 4 until Task 19: leave `cluster/round.st:340` and `cluster/tier.st:196` alone (they keep `segment:offset:epoch:`), and keep the cluster refusals (pre-flight F7).
- A plain write never writes, at version 4, a value whose encoding needs a format feature above 4: it is kept by pointer, or refused with `PBNotSupportedError` naming phase 5 (G2, anti-goal 3; pre-flight F28).
- A write the P4-19 gate refuses answers `PBNotSupportedError` with the text "This write is checked by the semantic layer in proto_db (<rc6 check>); protoBaseST writes the semantic layer from phase 5 (0.7.0)".

**Steps:**
- [ ] **Step 1: Settle Not-confirmed item 2.** Read rc6's write-time semantic checks (`transactions.py:3580` `_check_semantic_commit`, `semantic/constraints.py` `check_commit`, and the entity layer's raw-write rules) and list each in the task report with its paths:lines. Then write `semantic_write_gate.st`: each listed write is refused by protoBaseST with the gate text, and a plain write to the same database commits and reads back in rc6. Add the case of a plain write of a value whose encoding needs a format feature above 4, and pin its outcome: kept by pointer, or `PBNotSupportedError` naming phase 5, never written at version 4 (pre-flight F28).
- [ ] **Step 2: Write the failing format tests:**
  - `root_format7.st`: new space, v4 space, v7 space and v8 space; root version, segment headers and the one-way rule; "a second commit on a v7 space is accepted" (pre-flight F6); "a cluster root stays version 4" (pre-flight F7);
  - port `test_format_v7.py` (8) and the rows Task 2 routed here from the rc4..rc6 changes to `test_format`, `test_format_features` and `test_verify` (pre-flight F9);
  - `v050_refuses_v7.sh`, comparing the refusal with the text of the extracted v0.5.0 tree's `PBFormat writeRefusalFor: 7` (pre-flight F33);
  - a v4 space written by rc4 Python, opened by protoBaseST, committed and read back by rc6 with an identical dump (R52).

  Run. Expected: FAIL.
- [ ] **Step 3: Implement.** Run. Expected: PASS. Retire `writeRefusalFor:` if no sender remains (pre-flight F33). Run `tests/unit/cluster_*.st` in slices (each under 10 minutes; the `_one_worker.sh` variants serially) and `tests/interop/standalone_into_cluster.sh`. Expected: PASS (pre-flight F7).
- [ ] **Step 4: Move the interop harnesses to rc6 (P4-20).** Run each script that sources `env.sh` under rc6, one at a time (Not-confirmed item 5), and classify it in the commit body:
  - moved and passing;
  - kept on rc4 as a legacy read;
  - a difference found and fixed in its owner, or recorded in `deviations.md` with the rc6 source.

  Run `index_both_directions.sh` with its unique index: each side changes the space the other wrote (pre-flight F18). Every protoBaseST-written space passes rc6's verifier (`tests/interop/_verify_space.sh`) with an identical dump.
- [ ] **Step 5: End the hold in `concurrency.sh`** by removing it (pre-flight F1). Run it. Expected: PASS, with the 31 cases in both roles against rc6's outcomes. Run `concurrency_actors.st`. Expected: PASS, with `concurrency_pending.tsv` empty of task rows.
- [ ] **Step 6: Update rows** (R50, R52, R59, R63). Commit `Task 17: format-7 roots on publish; writes to rc6 spaces; interop on rc6`.

### Task 18: The scenarios across runtimes, both roles (Opus)

**Files:**
- Create: `tests/interop/concurrency_scenarios_crossed.sh`, `tests/interop/py_scenario.py` (imports rc6's `build` and `state` from `test_concurrency_scenarios.py` through the extraction recipe), `tests/interop/_st_scenario.st`.
- Modify: `tests/interop/concurrency_cases.json` only if R61 needs one case per unit class not yet in it, recorded by rc6.

**Interfaces:**
- For each scenario, on one new directory built by rc6 Python:
  - run 1: Python A, protoBaseST B;
  - run 2: protoBaseST A, Python B.

  Each step is a process run to completion, in the scenario's order, as `concurrency.sh` does. The state (exact JSON text, read by rc6) or the conflict unit must be the scenario's.
- Pinned counts: 96 scenarios x 2 roles, minus the roles where protoBaseST would write an RKD (P4-10, measured: `rkd_records_compose` both roles, `rkd_key_recreated_keeps_the_exact_form` with protoBaseST as A, the other three with protoBaseST as B), printed per role.
- R61: the run's summary lists, per unit class (the 14 kinds), the crossed scenarios that exercise it. A kind with none fails.

**Steps:**
- [ ] **Step 1: Write the harness** with a deliberately wrong expectation in a copy of one scenario (a seam). Expected: FAIL on that scenario. Then run it properly. Expected: PASS, with the counts.
- [ ] **Step 2: Update rows** (R60, R61, all `5.*` and `6.*` rows of the rule map). Commit `Task 18: the 96 concurrency scenarios across runtimes in both roles`.

---

## The cluster (19-20)

### Task 19: Protocol 16, validation on the building node, acceptor log format 3 (Opus)

**Files:**
- Modify:
  - `src/protobase/cluster/protocol.st` (`protocolVersion` 16; the wire root version: `readableRootVersions` 2 to 8, today `#(2 3 4)`, and `rootFrom:` / `rootValue:` carry rc6's 5-element root form with the root version, `encode_root` / `decode_root`, `protocol.py:385-416`; pre-flight F7);
  - the version-7 mark at `cluster/round.st:340` and `cluster/tier.st:196`, with `PBRootRecord version:segment:offset:epoch:` (pre-flight F7);
  - the format-4 write refusals lifted at `cluster/round.st:329`, `cluster/tier.st:88-95`, `cluster/rootlog.st:300`, `cluster/log.st:313` and `cluster/coordinator.st` `_refuseWrites:`; `PBFormat writeRefusalFor:` retired if no sender remains (pre-flight F7, F33);
  - `tests/conformance/messages.st` and `cluster.st`: at protocol 16 `messages.st:51` fails on the rc4 frames (`v` 14), so they become decode-only history, compared against their recorded `v` (pre-flight F8);
  - `cluster/round.st` and `coordinator.st` (the pre-pass in the caller, validation and reapplication under the write permission, R38; `_prepassUnavailable`: in cluster mode only, a `PBUnexpectedError` reading R0 means the full check under the permit, `transactions.py:4449-4462`);
  - `cluster/rootlog.st` and `log.st` (versioned entries; the header raised to log format 3 before the first, synced, `rootlog.py:70-75`, `:157-168`, `:255-294`);
  - `tests/unit/cluster_checklist.{tsv,sh}` (TAG `v2.0.0rc6`): re-pin the rows of the 7 modified `tests/unit/test_cluster_*.py` files and keep `test_cluster_transactions.py`'s 15 rows (unchanged rc4..rc6). `test_cluster_preconditions.py` and the 5 modified `tests/concurrency/test_cluster_*` files have their rows in `preconditions_checklist`, deferred to 19; the deleted concurrency file had no rows. One owner per function (pre-flight F10);
  - `tests/unit/purity_under_root.st` (cluster mode).
- Create: `tests/unit/cluster_preconditions.st`, `tests/interop/rootlog_v3_both_ways.sh`.

**Steps:**
- [ ] **Step 1: Write the failing tests:**
  - port `test_cluster_preconditions.py` (6) and the `preconditions_checklist` rows of the 5 modified `tests/concurrency/test_cluster_*` files; assert that `test_cluster_transactions.py`'s 15 rows in `cluster_checklist` still hold under the model (pre-flight F10);
  - port `test_no_user_code_under_lock.py`'s rows routed here (pre-flight F9);
  - "a root's version crosses the wire in rc6's 5-element form", "the cluster publishes version-7 roots", and "a cluster node commits to a version 5-8 space" (pre-flight F7);
  - "with R0 unreadable, the full check runs under the permit" (the cluster cause `_prepassUnavailable` of Task 10's generic no-candidate path; pre-flight F31);
  - "a node of protocol 15 or 14 is refused by its version, both ways";
  - "the first v7 root raises the log header to 3, synced before the entry";
  - `rootlog_v3_both_ways.sh`: rc6 reads protoBaseST's log and the reverse, entry for entry;
  - the root hook in a 3-node in-process cluster.

  Run. Expected: FAIL.
- [ ] **Step 2: Implement.** Run. Expected: PASS. Run `tests/unit/cluster_*.st` in slices (each under 10 minutes; the `_one_worker.sh` variants serially) and `sim_round_rules.st`. Expected: PASS. Run `tests/conformance/messages.st` and `cluster.st`. Expected: PASS, the rc4 frames decode-only (pre-flight F8).
- [ ] **Step 3: Update rows** (R38, R51, P4-21). Commit `Task 19: cluster protocol 16 under the precondition model; acceptor log format 3`.

### Task 20: Protocol 17, rc6's cluster vectors, the cluster scenario mode (Opus)

**Files:**
- Modify: `src/protobase/cluster/protocol.st` (17: records may be format 8; a receiver writing records into a segment it did not create writes the header version of the segment's first record, as for 14), `tests/conformance/messages.st` and `cluster.st` (Not-confirmed item 6: the rc4 frames are already decode-only history since Task 19; this task adds rc6's frames at 17 as byte vectors; pre-flight F8), `tests/conformance/concurrency_scenarios_pending.tsv` (`cluster` rows, `cluster <name> <task> <reason>`; pre-flight F13), `tests/conformance/concurrency_scenarios.st` (`--mode cluster`, 3 in-process nodes over one directory, a frozen clock seam as rc6's `FakeClock`; on a conflict it also asserts that no recovery round ran, as rc6 `test_concurrency_scenarios.py:262-284`, pre-flight F11).

**Steps:**
- [ ] **Step 1: Settle Not-confirmed item 6.** Write the failing vector checks: every rc6 frame (`rc6/cluster/messages/*.frame`, `"v": 17`) decodes, and re-encodes byte for byte at 17; the rc4 frames stay decode-only, compared against their recorded `v` (pre-flight F8). Expected: FAIL at protocol 16.
- [ ] **Step 2: Implement.** Run the vectors, `cluster_*` in slices and the scenario runner in `cluster` mode. Expected: PASS, with the cluster pending list empty (`ran 91, n/a 5`).
- [ ] **Step 3: Run the deterministic simulator families** (`tests/unit/sim_*.st` and `sim_soak_seeds.sh`, one process each, in parallel). Expected: PASS. The timer audit waits for Task 24.
- [ ] **Step 4: Commit** `Task 20: cluster protocol 17; rc6's cluster vectors; the scenarios in cluster mode`.

---

## The protoST floor (21, conditional; blocks nothing)

### Task 21: Raise the floor and read data files by open-then-verify (Sonnet; only when the protoST release exists, P4-16)

**Precondition:** a tagged protoST release contains `feat/binaryfile-identity` and `fix/string-lines-linear`, with protoIO 0.8.0. Check `git -C ../protoST tag --contains <the merge commit>`, read only. Otherwise this task is reported as not run, and Task 24 records P4-16's fallback.

**Files:**
- Modify:
  - `src/protobase/floor.st` (`requirement`, the probes `BinaryFile >> stat`, `realPath`, `isSameFileAs:` and `BinaryFile class >> openOptions` including `#nonBlocking`);
  - `tests/unit/floor_*.st`;
  - `src/protobase/modules/base.st` (`PBDataFile`: the refusal replaced by rc6's open-then-verify read, `modules/base.py:153-200`);
  - `tests/unit/registry_checklist.tsv` (the five `protost-fd` rows ported), README, CHANGELOG "Requirements".

**Notes for the implementer:**
- `BinaryFile >> stat` elements 5 and 6 (readable, writable) answer the descriptor's access mode, not `access(2)`. Never use them as rc6's `os.access`.
- `ByteArray >> asString` prints the bytes. Decode text with `utf8Decoded`.

**Steps:**
- [ ] **Step 1: Write the failing tests:** port the five rows (`test_read_data_file_default_reads_the_file`, `test_read_data_file_refuses_what_is_not_a_regular_file`, `test_a_missing_data_file_raises`, `test_a_swap_between_the_check_and_the_open_is_refused`, `test_the_fallback_location_refuses_a_file_replaced_after_the_open`) with rc6's assertions. A FIFO is opened `#nonBlocking`. The swap is made between the check and the open by a seam, never by timing. Run on the new protoST. Expected: FAIL (refused).
- [ ] **Step 2: Implement.** Run. Expected: PASS. Run `floor_*.st` on the old protoST. Expected: the refusal names the missing probes.
- [ ] **Step 3: Commit** `Task 21: protoST floor <version>; data files read by open-then-verify`.

---

## Closing the phase (22-25)

### Task 22: The documentation, final (Sonnet; Opus review)

**Files:**
- Modify:
  - `docs/concepts/08-preconditions.md`, `docs/tutorial/05-*.md`, `06-blind-writes.md` and their programs (guards removed: they run);
  - every chapter and page the grep below finds;
  - `docs/reference.md` (the closed list with protoBaseST's selectors, P4-5; `unit`; the new reads; `unique`);
  - `docs/deviations.md` ("Format 5 is refused" rewritten; the entries of R58 retired; RKD and hnsw kept);
  - `docs/not-done.md` (P4-3's value-class entry; P4-15; "writing waits for 0.6.0" phrases now false);
  - `docs/tutorial/README.md`;
  - README (the polyglot claim back for rc6 spaces; "27" -> 31, P4-9).

**Steps:**
- [ ] **Step 1: Grep.** Run `grep -rn -i "blind\|merge\|last writer\|replace: true\|rebaseOnto\|isMergeable\|opLog\|intents mode\|27 \(concurrent\|scenarios\)\|writes only format-4\|waits for 0.6.0\|phase 4" docs README.md examples src --include=*.md --include=*.st --include=*.sh --include=*.py`. Classify every hit in the report: changed, or kept with a reason (history: CHANGELOG past entries, `decisions.md` rows, `docs/talks/**`, `docs/superpowers/**`, reviews). It includes chapters 4, 7, 9, 11, 13, 16, 17, 20, `erp.md`, `gemstone.md`, `soil.md`, `queries.md` and the `examples/` READMEs.
- [ ] **Step 2: Rewrite** each changed hit. Run the chapters' programs and `tests/docs/*`. Expected: PASS, with no pending samples left in chapters 5 and 6.
- [ ] **Step 3: Commit** `docs: the precondition model, chapters 5 and 6, every page that taught the merge`.

### Task 23: Learner review of the concept page and chapters 5 and 6 (Sonnet)

As P3-47: two fresh subagent personas (spec 7.7), a Smalltalker who knows GemStone or Soil, and a programmer who knows some Python and neither ontologies nor Smalltalk. Each reports:
- what they could not follow;
- the terms they needed before they were taught;
- what they could do at the end.

The acceptance: both can say why two clerks writing different keys no longer conflict and why a blind cell write now can. Findings are fixed or answered in the text. The file is `docs/tutorial/reviews/2026-12-phase4.md`, with a P4 row. Commit `docs: learner review of the precondition chapters`.

### Task 24: Phase 4 verification (Opus)

**Steps:**
- [ ] **Step 1: Run the strict checks.**
  - `PHASE4_FINAL=1 tests/unit/preconditions_checklist.sh`;
  - `PHASE4_FINAL=1 tests/conformance/precondition_rules.sh` (controller ruling, Task 2 review I3);
  - the closed phases' checklists in their final modes;
  - `cluster_checklist.sh`.

  Expected: PASS. Only `phase-5` and `phase-7` rows are deferred, and the commit body says spec 8's "0 deferred" is read as "0 deferred to this phase" (the F26 precedent of phase 3, kept and stated in the commit body; pre-flight F30). Both pending lists hold only the P4-10 `n/a` rows.
- [ ] **Step 2: Run the suite in slices with both venvs:** `tests/run_tests.sh tests/unit`, `tests/conformance`, `tests/interop` and `examples`, each in the background with its log under `$WORK/scratch/task-24/`. Expected: 0 failed. Record the totals and the skips.
- [ ] **Step 3: Run the acceptance list:**
  - the scenarios in three modes;
  - the crossed scenarios (Task 18);
  - the 31 cases in both roles;
  - verifier both ways with identical dumps over every protoBaseST-written interop space;
  - the cluster soak (`sim_soak_seeds.sh`) and the real-process tests (`tests/cluster/*.sh`), serially.
- [ ] **Step 4: Run the timer audit** `tests/run_tests.sh --audit tests/audit`, serially, in the background (about three hours). Expected: PASS.
- [ ] **Step 5: Measure.** Run `bench/run_tx.sh`, `run_cluster.sh` and `run_semantic_read.sh`, `perf stat -r 3`, serially, on an idle machine. The benches self-report their work and the runner verifies it. Record the figures in `docs/deviations.md` "Commits per second" with the note that no figure of `proto_db` measures the model either (rc6 `performance.rst`). Make no speed claim. Bench (b) unchanged (P4-15).
- [ ] **Step 6: Commit** `Phase 4 of the rc6 parity programme verified`.

### Task 25: Release 0.6.0 (Sonnet; spec section 9)

As the 0.5.0 release brief (`.superpowers/sdd/2026-12-22-release-050/brief.md`), on the branch:
- `CHANGELOG.md` `## Unreleased` becomes `## 0.6.0 (<date of publication>)`, with a lead paragraph (spec 9: "precondition model, writes to v7 spaces"), a "Changed (incompatible)" section (P4-22, P4-7), and "Requirements" (the floor actually probed: Task 21's, or 0.17.0 with protoIO 0.7.1 per P4-16; protoCore as tested; the rc6 venv);
- version strings `0.5.0` -> `0.6.0` in `floor.st` and its tests, and in every current-state mention (grep, classified);
- `not-done.md`, `deviations.md` and the tutorial README current as of 0.6.0.

Run the floor tests and `tests/docs/*`. Expected: PASS. Commit `Release 0.6.0: the precondition model and writes to format-7 spaces`. Do not tag or merge: the controller does that, with the maintainer.

---

## Out of scope (and where it goes)

- **Phase 5:**
  - semantic sessions over transactions and their read recording (R22's semantic path);
  - module installs (R37 merges);
  - attribution on commits;
  - every write the P4-19 gate refuses.
- **Phase 7:**
  - `RepeatedKeysDictionary` writes (A9, P4-10);
  - bench (b)'s cause (P4-15);
  - IANA, `rebuilt()`, the verifier command.
- **Not planned:**
  - pessimistic locks (P-D; documented as lock cells, R70);
  - per-attribute merge (R2);
  - parallel publication;
  - a dependency on protoST value classes (P4-3);
  - Smalltalk-favourite selectors as fine-grained rows (P4-5).

## Self-review (2026-12-23)

- **Spec phase 4, item by item:**

  | Item | Tasks |
  |---|---|
  | units, intentions reapplied | 6, 8-12 |
  | delta validation | 7, 10, 16 |
  | escalation above 1024 | 6 |
  | indexes without an extractor under the root | 13, 14 |
  | retire the merge | 8, 13 |
  | intents (docs) | 2, 22 |
  | chapters 5 and 6 and every other | 5, 22 |
  | `unique` | 13 |
  | `keyAtPosition:` / `positionOf:` | 7, 9 |
  | `keysAfter:` and root names after | 8, 15 |
  | root format 7, one way | 17 |
  | cluster 16, then 17, log format 3 | 19, 20 |
  | simulator families and the timer audit at the end | 20, 24 |

- **Acceptance:**

  | Item | Tasks |
  |---|---|
  | R1-R70 both roles | 2 (map), 18 (crossed), 24 (strict) |
  | verifier both ways, identical dumps | 17, 24 |
  | the 27 (31) re-recorded and passing | 3, 17 |
  | soak and audit | 20, 24 |

- **Spec 7.6** (drafts first): Task 5. **Spec 7.7:** Task 23. **Spec 8:** vectors and contract data in Task 3, checklists in Task 2 (strict in 24), the checker in Task 16. **Spec 9:** Task 25. **Spec 10** (reference pinned): every citation is at the tag.
- **The brief's required content:**

  | Required content | Where |
  |---|---|
  | (1) the flake | Task 1, before any commit-path task |
  | (2) bench (b) and `semantic_loading` | P4-15, Task 4 |
  | (3) the protoST floor | Task 21, conditional, P4-16 |
  | (4) durability | "Durability" |
  | (5) testing rules | "Testing rules" |
  | (6) docs | Tasks 5, 22, 23, 25 |
  | (7) model split | "Execution notes" |

- **Step scan.** Every implementation task writes its failing test first, runs it red, implements, runs green and commits. No step sleeps or orders by time. No step deletes. Task 23 is a review, Task 24 a verification, Task 25 a release.
- **Names across tasks:**
  - `PBUnit`, `PBKeyRange`, `PBTokens`, `PBReadLog` (6, then everywhere);
  - `PBTreeDiff` (7, 10, 14, 15);
  - `PBLink`, `PBLinking` (9, 11-15);
  - `PBCandidate`, `PBDeltaPlan` (10, 19);
  - `PBPurity`, `PBExtractionProbe` (13, 14, 19);
  - `PBRoundRunner >> _inRound` (10, 13, 14, 19);
  - `PBDatabase >> verifyDelta:` (10, 16; pre-flight F14);
  - `PBEqualityIndex name:keySpec:unique:` (13, 14; pre-flight F25);
  - `PBFormat rootWriteVersion`, `rootVersionOver:` (17, 19);
  - decision numbers: P4-1 to P4-22 in Task 2, the next free number afterwards.
- **Review Focus:** 1 in Tasks 9, 15 and 16; 2 in Tasks 7, 10 and 16; 3 in Tasks 13, 14 and 19; 4 in Tasks 6, 11, 14 and 18; 5 in Tasks 17 and 19.
- **Proportion.** The plan gives signatures, test names, assertions and values. Bodies are left to the implementer. The model's prose lives in the proposal and rc6's specification, cited by line.
