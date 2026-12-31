# Values, not mutables, phases 1 to 3: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** remove the transaction- and call-confined births that phases 1 to 3 of the mutable inventory name, about
1,850 to 2,500 of the ~6,000 protoCore mutable-table entries a bench commit creates. Stored bytes, public
behaviour and protoCore stay exactly as they are, and no new protoST feature is needed. The work follows the
maintainer's principle, which is binding: immutable values wherever no thread needs to coordinate, mutables only
where one does.

**Architecture:** three phases, each closed by a re-measurement.
1. **The save path** (Tasks 1-7). A deterministic count harness comes first. Then pure-function waste is removed:
   handler-free tag and feature functions over load-time constant tables, the record header by ByteArray
   concatenation, the push facts kept in the save's own call, one state per saved atom, trace events built only
   when tracing, and a cheaper delta plan.
2. **The schema value** (Tasks 8-13). One `PBSchema` per verified key, kept in the space-level verified memo (an
   existing C holder). Its per-type parts (element map, end indexes, keyed ends, subtypes and aggregates, enforced
   invariants and operands) are computed once and installed by compare-and-swap. The session holds one reference to
   it. The gate's answer becomes a load-time constant, and the concept reader's cycle stack becomes a ScopedValue
   over an immutable Array.
3. **Accumulation and rethreading** (Tasks 14-20). Immutable builders in one pass replace the
   OrderedCollection-and-Association builders of the entity writer, the transaction and the commit. `built`,
   `installCommit` and `prepared` travel in the values the round already hands back. Linked copies are looked up by
   root name. The per-transaction Atoms whose writers are all on the transaction's own call chain fold into the one
   bookkeeping state.

**Tech Stack:**
- protoST 0.19.3 (`/usr/bin/protost`, `libprotoCore.so.5`), unchanged, with no new feature. `ScopedValue` (0.19.0)
  is already the floor (P4-99).
- gdb (`/usr/bin/gdb`) for the count harness (`proto::generate_mutable_ref` breakpoints).
- `proto_db` v2.0.0rc6 as the reference, read only: `git -C ../ProtoBase show v2.0.0rc6:<path>`. Never the working
  tree, and nothing is ever run inside it.
- The rc6 venv (`tests/interop/env_rc6.sh`) for the crossed byte checks.
- bash test scripts under `tests/run_tests.sh`.

**Spec:** `docs/superpowers/specs/2026-12-30-values-phase-1-3-design.md`. Every section is binding. Section 11, the
decisions V-1 to V-15, is written into `docs/decisions.md` by Task 1. Section 3's calibration table gives the
**idiom rules** every task applies.

**Source:** the mutable inventory (`$WORK/mutable-inventory.md`, section 4 site rows, section 8 phases 1-3) and its
probes (`$WORK/scratch-inventory/`). `$WORK` is
`/home/gamarino/Documentos/proyectos/protoBaseST/.superpowers/sdd/2026-12-30-values-not-mutables/` (git-ignored).

---

## Global Constraints (every task, every subagent)

- **protoCore and protoST:** never change protoCore, nor break one of its invariants. Do not touch `../protoST`,
  `../protoIO` or `../protoCore`. A protoST need is a request for the maintainer, with a reproduction. Phases 1 to 3
  must need none: a task that finds it needs one stops and reports.
- **The reference is read only:** `git -C ../ProtoBase show v2.0.0rc6:<path>`.
- **Bytes:** stored bytes stay identical to rc6 at every task. `tests/unit/bytes_pinned.st` is never re-pinned in
  this plan.
- **Behaviour:** every public API answer, refusal class and text, read unit, conflict and trace event stays the
  same. A difference is a defect of the task, never an allowance.
- **Safety:**
  - Safety never depends on timing: ordering is by futures, compare-and-swaps and completed processes.
  - P-C: nothing but engine code runs with the space root held. No task moves work under the root (V-4).
  - C sites stay mutable (spec section 2).
  - No mutable process-wide state: constant tables are made once at load; a cache filled at run time lives only in
    the space-level verified memo (spec section 4, V-3, V-7).
  - Spec 12.6: a method that assigns a field or publishes by compare-and-swap is listed in
    `tests/unit/_ivar_allowlist.txt`, and the list is updated in the same commit.
- **No conceptual or technical debt:** no second path that computes the same answer stays in `src/`. Oracles of
  differential tests are copies of the pre-change methods inside the test file, named `Oracle...`.
- **Language and naming:** professional English in code, comments, error texts, documents and commit messages. The
  product is `proto_db`, never ProtoDB. "In the tradition GemStone opened", never "successor".
- **Commands:**
  - No deletion commands of any kind: no `rm` (any flag), `rmdir`, `git clean`, `find -delete`, `pkill`, `git
    worktree remove`, and no `trap ... rm` in new scripts. A file that should disappear is listed under "Deletions
    owed" in `$WORK/RESUME.md`; a file whose content becomes obsolete is rewritten in place.
  - No `run_in_background`, no `&`.
  - Each foreground command finishes in under 10 minutes; suites run in slices.
  - The full suite (about 6 hours) is not run in this plan.
  - New scripts create work directories with `mktemp -d` under `$WORK/scratch/` (or `bench/out/`) and never remove
    them.
- **Commits:**
  - every commit message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`;
  - push every commit (`git push origin feat/values-phase-1-3`);
  - `CHANGELOG.md` `## Unreleased` gets the task's entry in the same commit, under the subsection Task 1 opens.
- **Documentation moves with the code**, in the same commit:
  - `docs/decisions.md` section 7: the next free V row for each design decision the task takes;
  - `docs/deviations.md`, "Mutable-table entries per commit": the figures, at the re-measurement tasks;
  - `docs/reference.md`: only where a documented selector or test seam changes;
  - `tests/unit/_ivar_allowlist.txt`;
  - the source comments of every method whose mechanism changes. A comment that cites "lastPush", "the session's
    schema memo" and the like is rewritten.

## Testing rules (binding)

- **Fail-first, with evidence.** Each task's report pastes the red output of its new test:
  - for a count reduction, its site row in `tests/unit/mutable_entries_sites.tsv`, set to the target, run before
    the change;
  - for a memo or a rewritten builder, its differential test against an oracle that differs on purpose. Plant a
    one-character difference in the oracle, see the test fail, then restore the oracle.
- **Characterization pins.** Where behaviour is observable (refusal texts, trace events, read units, conflicts, the
  order of a sequence), the task first adds or names a test that pins today's behaviour. It passes before and after,
  and the report says so explicitly.
- **Counts, never time.** No timing assertion. The end-to-end ceiling (`tests/unit/mutable_entries_ceilings.tsv`) is
  lowered to the new seeded measurement in the task that lowers it. Raising a ceiling needs a V row with the reason.
- **Each task runs its own tests plus the regressions it names.** The phase re-measurement tasks (7, 13, 20) run the
  phase's regression set (spec section 8) in slices.
- **Conventions:** `.st` tests start with `"EXPECT: ..."`; `.sh` tests exit 0 to pass and 77 to skip; interop
  tests source `env_rc6.sh` and exit 77 without the venv.

## Review Focus (the five failure modes this plan must not ship; each has a test in the owning task)

1. **A stored byte that changes.** A different format version from the features (S12), a header byte (S13), a
   segment chosen for another version, an atom pushed twice or not at all (S17, S3).
   - Owners: Tasks 3, 4, 5, and the re-measurement tasks 7, 13, 20.
   - Tests: `bytes_pinned.st`, `avl_ops_identical.sh`, `st_every_record_to_py.sh`, `st_commit_to_py.sh`,
     `commit_work_log_growth.st`, and the bench's rc6 read-back (`bench/run_semantic_write.sh <dir> 50`).
2. **A memo that answers what a fresh computation would not.** A schema part read by a session that stages a
   catalog or holds statements of its own; a part keyed too coarsely (a type name where (owner, end) was meant); a
   shared constant that a caller mutates.
   - Owners: Tasks 3, 8-12.
   - Tests: the differential tests of each task (oracle = the pre-change method), `semantic_verified_memo.st`
     extended by Task 8, and `values_immutable.st`.
3. **A race introduced by moving state.** The shared schema's parts installed without compare-and-swap; a folded
   field updated outside `bookkeeping swap:`; `built` or `installCommit` read before the Future that carries them
   resolved; a cluster build that loses them.
   - Owners: Tasks 5, 8, 17, 18, 19.
   - Tests: `entity_writes_concurrency.st`, `semantic_history_group_*`, `semantic_history_cluster_*`,
     `round_group_commit.st`, `cluster_commit_path*.st`, `linked_collections.st`, `tx_states.st`, and the new
     concurrency cases each of these tasks adds.
4. **A behaviour change disguised as a count reduction.** A refusal now signalled at another moment or with
   another text (S10, S12, M5's `checkNotRetired:`), a trace event missing when tracing is on (T13), a sequence in
   another order (M6-M14), a read unit no longer recorded (T7).
   - Owners: Tasks 2, 3, 6, 9, 14-16.
   - Tests: the characterization pins those tasks name, `semantic_write_gate.st`, `prepass_behaviour.st`,
     `delta_equivalence_slice_*`, `tx_read_set.st`, and the semantic checklists' ported rows they touch.
5. **A count claim that is not measured.** A figure from an unseeded run, a probe whose workload silently failed,
   an estimate presented as a result.
   - Owners: Tasks 1, 7, 13, 20.
   - Test: `tests/unit/mutable_entries.sh` checks the workload's self-report (commits, customers read back, the
     credit-limit total) before it reads a count.

## File Structure

| Path | Responsibility | Task |
|---|---|---|
| `bench/mutable_entries/count_mutables.st`, `count_births.st`, `gdb_count.py`, `sites.st`, `README` | the seeded probes (V-1); `sites.st` one marked section per site | 1; `sites.st` extended by 2-6, 8-12, 14-19 |
| `bench/run_mutable_entries.sh` | runs the probes at any warm-up, prints per-phase entries and births per commit, checks the self-report | 1 |
| `tests/unit/mutable_entries.sh`, `mutable_entries_ceilings.tsv` | end-to-end ceilings at 20 + 10 commits, keyed by protoST version (V-2) | 1; lowered by every task that lowers a count |
| `tests/unit/mutable_entries_sites.sh`, `mutable_entries_sites.tsv` | per-site entries per call, the red test of each count reduction | 1; rows added by 2-6, 8-12, 14-19 |
| `src/protobase/registry.st` | `nameOfTagOrNil:`, handler-free `writerTag:` (2); `_push:into:` through `_pushAtom:saving:state:` (5); the oid pool reads `_PBFrame`'s byte table (4) | 2, 4, 5 |
| `src/protobase/format.st` | features from load-time tables (3); `versionOfFeatures:` without a capture (19a) | 3, 19a |
| `src/protobase/framing.st` | `_PBFrame u32le:` and the byte table, `PBRecordHeader encodeKind:payload:` (4) | 4 |
| `src/protobase/store.st` | `_pushAtom:saving:state:`, `lastRootPush`, `_checkRootRecordAt:` (5) | 5 |
| `src/protobase/cluster/persister.st` | its pushes go through the same entry point (5); the build result carries the rethreaded values (17) | 5, 17 |
| `src/protobase/space.st` | `isTracingCommits` (6) | 6 |
| `src/protobase/transactions.st` | trace guards (6); the semantic, prepare and observe builders (16); rethreading (17); linked copies (18); the folded state (19) | 6, 16-19 |
| `src/protobase/commitplan.st` | cheaper `PBDeltaPlan`; `PBCandidate` carries `prepared` (6, 17) | 6, 17 |
| `src/protobase/binding.st` | `PBSpaceRegistries` keeps `{ key. model. schema }` (8) | 8 |
| `src/protobase/semstore.st`, `semsession.st` | the shared schema read (8); the session's one reference (8); the gate's constant (12) | 8, 12 |
| `src/protobase/entities.st` | `PBSchema parts` and `_part:ifAbsent:` (8); element map (9); end index, keyed ends (10); subtypes, aggregates (11); concept reader's ScopedValue (12) | 8-12 |
| `src/protobase/entitywrites.st` | `_endIndex:`/`_keyedEnds:` read the schema (10); accumulation (14, 15) | 10, 14, 15 |
| `src/protobase/constraints.st`, `migrations.st`, `compose.st` | invariants, operands, subtypes from the schema (11); `checkCommit:` reuses the operation's schema (8) | 8, 11 |
| `src/protobase/semgate.st` | `PassingOperations` constant (12) | 12 |
| `src/protobase/round.st`, `publisher.st` | settled and results threaded through returns (16); the entry's result carries `built` and `installCommit` (17) | 16, 17 |
| `docs/decisions.md` | section 7, V-1 onward | 1; every task |
| `docs/deviations.md` | Performance, "Mutable-table entries per commit" | 1, 7, 13, 20 |
| `CHANGELOG.md` | `## Unreleased`, subsection "Values, not mutables (phases 1 to 3)" | 1; every task |
| `tests/unit/_ivar_allowlist.txt` | initialisers and compare-and-swap publications | 3-6, 8-12, 17-19 |

---

## Durability (the executing controller)

`$WORK` (above) holds:
- `RESUME.md`, with "Deletions owed" and "Waiting for the maintainer";
- `progress.md` (the ledger, already started);
- `context-common.md` (this plan's Global Constraints, Testing rules, Review Focus and the spec's idiom rules,
  written before Task 1 is dispatched);
- the briefs, reports, reviews and `scratch/`.

WIP commits are allowed; a WIP commit never breaks a test that passed before it. protoST's explicit-state II work
runs in parallel in another repository. If `/usr/bin/protost` changes version during this plan, the count tests
skip (V-2), and the next re-measurement task records both versions' figures, pinning the new version's ceilings in
a row of their own.

## Execution notes

- **Model split.** Opus implements and reviews the tasks that touch the commit, storage, cluster or concurrency
  paths: **5, 6, 8, 10, 14, 16, 17, 18, 19**. Sonnet implements 1, 2, 3, 4, 7, 9, 11, 12, 13, 15 and 20. Opus
  reviews 3 and 4 (bytes), 9 and 11 (semantic answers) and 12 (the ScopedValue). Sonnet reviews 1, 2, 7, 13 and 20.
- **Order:** numeric. Tasks 2-6 are independent of each other after Task 1, but run serially: each lowers the same
  ceilings file.
- **Review rule:** fix rounds for Critical and Important findings only. Minors go to the ledger for the phase-final
  review (Tasks 7, 13, 20).
- **Machine (DEV12):** gdb probes are profiling and run serially, one at a time. Builds and unit tests may run in
  parallel.

---

## Phase 1: the save path (Tasks 1-7)

### Task 1: The count harness, the ceilings and the decisions (Sonnet)

**Files:**
- Create: `bench/mutable_entries/count_mutables.st`, `count_births.st`, `gdb_count.py`, `sites.st`, `README`;
  `bench/run_mutable_entries.sh`; `tests/unit/mutable_entries.sh`, `mutable_entries_ceilings.tsv`;
  `tests/unit/mutable_entries_sites.sh`, `mutable_entries_sites.tsv`.
- Modify:
  - `docs/decisions.md`: a new section "7. Values, not mutables" with V-1 to V-15 copied from spec section 11, and
    the table of contents;
  - `docs/deviations.md`: Performance, a new subsection "Mutable-table entries per commit" with the method and the
    seeded baseline;
  - `CHANGELOG.md`: `## Unreleased` opens a subsection "Values, not mutables (phases 1 to 3)" above the phase-5
    entries.

**Interfaces:**
- `bench/mutable_entries/count_mutables.st <parent dir> <warm> <n>`: the bench transaction of
  `bench/semantic_write.st`, with phases marked by `Smalltalk getenv: 'PBMARK_<phase>'` (`1begin`, `2create`,
  `3update`, `4commit`, `5between`, `9end`). The oids are seeded by a probe-only redefinition of
  `_PBOidPool class >> _batch` (a linear congruential generator, seed 12345; the version and variant bits are still
  set by `_mark:`). After the measured commits it prints `WORK commits <n> customers <c> total <t>`, read back in a
  new snapshot, and the line `count_mutables ok`.
- `count_births.st`: the inventory's probe, seeded the same way, printing births per commit per phase. The figure
  tests read is pushes per commit.
- `sites.st <section>`: one section per site row, each calling the site 100 times on fixed inputs between
  `PBMARK_site-<name>` and `PBMARK_9end`. Task 1 creates the file with no sections, and later tasks add them.
- `bench/run_mutable_entries.sh [warm] [n]` (default 20 10): runs both probes under `$PROTOST` (default
  `protost`) and `STPATH=<repo>/src`. It fails (exit 1) when a `WORK` line is missing or wrong. It prints, per
  phase, the entries per commit (total / n, one decimal) and the pushes per commit, and writes the raw outputs to
  `bench/out/mutable_entries/`.
- `tests/unit/mutable_entries.sh`:
  - exits 77 without gdb, when a trivial gdb run cannot attach (ptrace refused), or when `protost --version` has no
    rows in the ceilings file;
  - otherwise runs `run_mutable_entries.sh 20 10` and fails when a phase's raw total exceeds its ceiling, or when
    the pushes per commit differ from the pinned value;
  - prints each figure as a `NOTE:` line.
- `mutable_entries_ceilings.tsv`: one row per (protost version, phase, raw total per 10 commits, task that pinned
  it), plus a `pushes` row.
- `tests/unit/mutable_entries_sites.sh`: for each row of `mutable_entries_sites.tsv` (since Task 13b, V-32: protoST
  version first; then site, at most per call,
  task), runs `sites.st` with that section under gdb and fails when entries / 100 exceed the row's figure. It skips
  as `mutable_entries.sh` does.

**Steps:**
- [ ] **Step 1: Copy the probes** from `$WORK/scratch-inventory/` (`count_mutables.st`, `count_births.st`,
  `gdb_count.py`), and add the seeding and the WORK line. The seeding is the version measured while planning
  (spec section 3). Run `bench/run_mutable_entries.sh 20 10` three times. Expected: three identical outputs, close to
  the seeded baseline (raw totals 20 / 17,894 / 8,010 / 32,782 / 1,296). Paste them in the report. If they differ
  from the baseline, record the measured figures. If the three runs differ from each other, stop and report: the
  harness is not deterministic and no later task can use it.
- [ ] **Step 2: Write `mutable_entries.sh` with a ceiling 1 below the measured create total.** Run it. Expected:
  FAIL, naming the phase and both figures (the test's own red). Set the ceilings to the measured totals and run it
  again. Expected: PASS, with the NOTE lines.
- [ ] **Step 3: Write `mutable_entries_sites.sh` and its TSV with one calibration row**, `calibrate-brace`: a
  section of `sites.st` that builds `{ k. k }` 100 times, at most 1.0 per call. Run it with the row at 0.5.
  Expected: FAIL. Run it at 1.0. Expected: PASS. Keep the row: it is the harness's own check that gdb counts.
- [ ] **Step 4: Run** `bench/run_mutable_entries.sh 200 10` once (about 1 minute) and record the figures in
  `deviations.md` beside the 20 + 10 figures. They are not asserted.
- [ ] **Step 5: Docs and commit.** Write V-1 to V-15 into decisions.md section 7, the deviations subsection and
  the CHANGELOG subsection. Run `tests/run_tests.sh tests/unit/mutable_entries.sh
  tests/unit/mutable_entries_sites.sh tests/unit/values_immutable.st`. Expected: PASS. Commit `Values phase 1, Task
  1: the seeded mutable-entry harness, ceilings and decisions V-1..V-15`.

### Task 2: The writer tag without a handler (S10) (Sonnet)

**Files:**
- Modify: `src/protobase/registry.st` (`nameOfTagOrNil:`; `nameOfTag:` written over it; `writerTag:`);
  `bench/mutable_entries/sites.st`; `tests/unit/mutable_entries_sites.tsv`, `mutable_entries_ceilings.tsv`;
  `docs/reference.md` (`PBTypeRegistry`: `nameOfTagOrNil:`); `docs/decisions.md` (next V); `CHANGELOG.md`.
- Test: create `tests/unit/writer_tag_texts.st`.

**Interfaces:**
- `PBTypeRegistry class >> nameOfTagOrNil: aTag`: the name `nameOfTag:` answers, or nil exactly where `nameOfTag:`
  signals. `nameOfTag:` becomes `(self nameOfTagOrNil: aTag) ifNil: [self _badTag: aTag]`, so there is one rule.
- `writerTag:` answers what it answers today and signals the same `PBValidationError` texts. The text quotes the
  corruption message; `_badTagText: aTag` answers that message without signalling, and `_badTag:` signals it.

**Steps:**
- [ ] **Step 1: Pin the behaviour.** `writer_tag_texts.st` covers every refusal of `writerTag:`: an Integer out of
  range, `true`, a Symbol, an empty String, a name outside the grammar, an unknown `proto_db.` name. It also covers
  the answers for every built-in alias, a registered application name and an unknown application name. Run.
  Expected: PASS (the pin, before the change).
- [ ] **Step 2: Red count.** Add the section `writer-tag` to `sites.st` (`writerTag:` on the alias of
  `PBKeyNode`'s tag and on a registered application name, 50 each) and its row, at most 0 per call. Run
  `mutable_entries_sites.sh`. Expected: FAIL at about 1.8.
- [ ] **Step 3: Implement.** Run both tests and `tests/unit/registry_*.st` (the registry slice). Expected: PASS.
- [ ] **Step 4: Lower the ceilings.** Run `bench/run_mutable_entries.sh 20 10` and set the commit ceiling to the new
  total. Expected removal: about 190 per commit. Commit `Values phase 1, Task 2: writerTag: without a handler
  (S10)`.

### Task 3: The format features from load-time tables (S12) (Sonnet; Opus review)

**Files:**
- Modify: `src/protobase/format.st` (`featuresOfTag:state:hasParents:` and its three predicates;
  `_initializeTables` gains the feature table and the predicate constants); `bench/mutable_entries/sites.st`; the
  two TSVs; `tests/unit/_ivar_allowlist.txt` if `_initializeTables` gains assignments of new class variables;
  `docs/decisions.md`; `CHANGELOG.md`.
- Test: create `tests/unit/format_features_oracle.st`.

**Interfaces:** `featuresOfTag:state:hasParents:` answers an Array equal to today's for every input. The Array is a
shared constant, and its comment says so: callers read it, never change it. Step 1 checks every caller.

**Steps:**
- [ ] **Step 1: Read every caller** of `featuresOfTag:state:hasParents:` and `featuresOf:` (`formatVersion`,
  `versionOfFeatures:`, the catalog writers). Confirm that none mutates the answer, and list them in the report. A
  caller that does is changed to copy, and the report says why.
- [ ] **Step 2: Differential test (red by planting).** `format_features_oracle.st` holds `OracleFormat`, a copy of
  today's method and predicates. It compares the two over:
  - every alias 0 to 39 with an empty state, a state holding each evolved field of its type, and with parents true
    and false;
  - the Extension entity-field cases;
  - the Role lineage and bound cases;
  - `PBUnknown default` and `PBNoValue default` as attribute values;
  - an unknown application tag;
  - a malformed tag (where today's `on: PBCorruptionError do:` gives a nil name);
  - every record of the vendored rc6 vectors of formats 5 to 8 (decoded, then re-asked).

  Plant a difference in the oracle and run. Expected: FAIL. Restore it and run. Expected: PASS (before the change).
- [ ] **Step 3: Red count.** Add the section `format-features` (a `PBKeyNode` record state, a `PBEntityRecord`
  state, a catalog record with an evolved field) and its row, at most 0 per call. Expected: FAIL at about 14.
- [ ] **Step 4: Implement** with the idiom rules: `nameOfTagOrNil:` (Task 2) instead of the handler; index loops
  over class-variable constant Arrays; the answer read from the table of at most 16 sorted Arrays. Run the oracle
  test, the sites test, `tests/unit/format_*.st`, `bytes_pinned.st`, `values_immutable.st`. Expected: PASS.
- [ ] **Step 5: Lower the ceilings** (expected removal about 300). Commit `Values phase 1, Task 3: format features
  from load-time tables (S12)`.

### Task 4: The record header by concatenation (S13) (Sonnet; Opus review)

**Files:**
- Modify: `src/protobase/framing.st` (`_PBFrame` gains the class-variable table of the 256 one-byte ByteArrays and
  `u32le:`; `PBRecordHeader encodeKind:payload:`); `src/protobase/registry.st` (`_PBOidPool` reads `_PBFrame`'s
  table instead of keeping its own: one table); the sites files; the ceilings; `tests/unit/_ivar_allowlist.txt`
  (the moved table initialiser); `CHANGELOG.md`.
- Test: create `tests/unit/record_header_bytes.st`.

**Interfaces:**
- `_PBFrame class >> u32le: anInteger`: four bytes, little-endian, as a ByteArray, for 0 to 4294967295. Anything
  else is `PBValidationError`, with the text `u32:on:` gives today.
- `encodeKind:payload:` answers identical bytes, with the same refusals.

**Steps:**
- [ ] **Step 1: Pin the bytes.** `record_header_bytes.st` compares `encodeKind:payload:` with a stream-built oracle
  (today's body, copied) for kinds 1 and 2, and payloads of 0, 1, 255, 256, 65536 bytes and one large random
  payload. It also checks the refusals (kind 3, a String payload). Run. Expected: PASS (the pin).
- [ ] **Step 2: Red count.** Add the section `record-header` (a 300-byte payload) and its row, at most 0. Expected:
  FAIL at about 10.
- [ ] **Step 3: Implement.** Run the pin, the sites test, `bytes_pinned.st`, `oid_pool.st`, `tests/unit/framing_*.st`
  and `tests/interop/st_every_record_to_py.sh`. Expected: PASS.
- [ ] **Step 4: Lower the ceilings** (expected about 220). Commit `Values phase 1, Task 4: the record header by
  ByteArray concatenation (S13)`.

### Task 5: Push facts kept in the save; one state per saved atom (S17, S3) (Opus) [storage and cluster path]

**Files:**
- Modify:
  - `src/protobase/store.st`: `PBFileStorage >> _pushAtom:saving:state:`; `pushAtom:` written over it; `lastPush`
    becomes `lastRootPush`, swapped for a SpaceRoot only; `_checkRootRecordAt:` reads it; `_pbSaved:state:at:`
    becomes `_cacheSaved:state:at:tag:size:`;
  - `src/protobase/registry.st`: `PBAtom >> _push:into:`, `_publishPlaceAt:in:`; `Object >> _pushAtom:saving:state:`
    replaces `Object >> _pbSaved:state:at:`; the `_state` callers Step 1 finds;
  - `src/protobase/cluster/persister.st`: if it pushes or subclasses the storage;
  - the sites files, the ceilings, `tests/unit/_ivar_allowlist.txt`, `docs/reference.md` (the storage protocol
    paragraph, if it names `_pbSaved:`), `docs/decisions.md`, `CHANGELOG.md`.
- Test: create `tests/unit/push_facts.st`.

**Interfaces:**
- `PBAtom >> _publishPlaceAt: aPointer in: aStorage`: makes the `_PBPlace`, publishes it (`_publishSaved:`) and
  answers whether this save's place won. It is today's lines 1152-1153, moved into one method.
- `PBFileStorage >> _pushAtom: anEnvelope saving: anAtomOrNil state: aStateOrNil`:
  - encodes and pushes the record, keeping the pointer, the writer tag and the payload size as locals;
  - when anAtomOrNil is not nil, calls `anAtomOrNil _publishPlaceAt: ptr in: self`, and only if that answers true,
    `self _cacheSaved: anAtomOrNil state: aStateOrNil at: ptr tag: tag size: size` (today's `_pbSaved:state:at:`
    body, with no `lastPush` read);
  - answers the pointer.

  So the order is unchanged: push, place, publication, then the cache insertion only for the winner. No brace and
  no Atom swap.
- `Object >> _pushAtom: anEnvelope saving: anAtomOrNil state: aStateOrNil` (every other storage): `pushAtom:`, then
  the publication, with no cache.
- `PBAtom >> _push:into:` calls it and answers `self _pointerIn: aStorage`. That is the winner's place, which is
  what today's two branches answer.
- `pushAtom: anEnvelope` keeps its public contract: `^ self _pushAtom: anEnvelope saving: nil state: nil`.
- `lastRootPush` is swapped only when the tag is the SpaceRoot writer tag, holding `{ ptr. payload }` for
  `_checkRootRecordAt:`.

**Steps:**
- [ ] **Step 1: Locate the extra `_state` calls** (S3). Run the stack attribution from `$WORK/scratch-inventory/`
  (`make_probe_src.py` to a new directory under `$WORK/scratch/`, then `gdb_stack.py` with `PBAtom >> _state`
  wrapped), seeded. List each caller of `_state` during the commit phase with its calls per commit. The walk's 22
  are kept; every other caller on the save and root-build path is given the walk's state, or the state its own
  caller already holds.
- [ ] **Step 2: Pin the behaviour.** `push_facts.st` covers:
  - the cache still holds each saved atom's record after a commit (`_PBAtomCache` entries by pointer, compared with
    a cold load);
  - a lost `saved` publication caches nothing: force it with a subclass whose `_publishSaved:` answers another
    place;
  - `replaceRoot:` still checks the SpaceRoot just pushed by bytes, and still decodes any other pointer in full
    (`_checkRootRecordAt:`);
  - a closed or failed storage caches nothing.

  Run. Expected: PASS (the pin, before the change).
- [ ] **Step 3: Red count.** Add the section `push-and-cache` (100 saves of fresh one-node atoms, each a new record)
  and its row, at most today's per-save figure minus 1 (the brace). Measure today's figure in this step and write
  both into the report. Expected: FAIL.
- [ ] **Step 4: Implement.** Run the pin, the sites test, `bytes_pinned.st`, `commit_work_log_growth.st`,
  `round_group_commit.st`, `round_lock_retry.st`, `cluster_commit_path.st`, `cluster_commit_path_interleaving.st`,
  `tests/interop/st_commit_to_py.sh`, `values_immutable.st`. Expected: PASS, and the births probe's pushes per commit
  unchanged.
- [ ] **Step 5: Lower the ceilings** (expected about 35 to 60 per commit). Commit `Values phase 1, Task 5: push facts
  kept in the save, one state per saved atom (S17, S3)`.

### Task 6: Trace events only when tracing; a cheaper delta plan (T13, P1) (Opus) [commit path]

**Files:**
- Modify:
  - `src/protobase/space.st`: `PBObjectSpace >> isTracingCommits`;
  - `src/protobase/transactions.st`: the ten `_traceCommit:` sites at lines 1889, 1921, 2007, 2133, 2151, 2171,
    2256, 2334, 2345 and 2778 (plan-time lines);
  - `src/protobase/space.st:522, 528`;
  - `src/protobase/commitplan.st`: `PBDeltaPlan _setPreconditions:ranges:`, its readers of `rank`, `diffedKinds`
    and `rootLevelKinds` as class-variable Sets, absent maps as one shared empty constant;
  - the sites files, the ceilings, `docs/reference.md` (`isTracingCommits`, beside `_traceCommits:`),
    `docs/decisions.md`, `CHANGELOG.md`.
- Test: extend `tests/unit/prepass_behaviour.st` with an `isTracingCommits` case if it has none.

**Interfaces:**
- `isTracingCommits`: whether `_traceCommits: true` is in force (`commitTrace value notNil`).
- Every site reads `space isTracingCommits ifTrue: [space _traceCommit: { ... }]`; the events are byte-for-byte the
  same tuples.
- `PBDeltaPlan` keeps every reader's answer.
- A rank is one SmallInteger, `tier * 4294967296 + position`. Every reader that compares ranks compares the
  integers. A position at or above 2^32 is `PBUnexpectedError` (a defect, never a wrap).
- The plan is still built in `_prepass:` (V-4).

**Steps:**
- [ ] **Step 1: Pin.** Name the tests that read the trace (`grep -l _commitTrace tests/unit`) and run them.
  Expected: PASS. Run `delta_equivalence_slice_1.st` to `_5.st`, `prepass.st` and `prepass_behaviour.st`. Expected:
  PASS (the pins).
- [ ] **Step 2: Red count.** Add the sections `delta-plan` (a plan over a fixed log of 12 units: 4 cells, 3 keys,
  2 roots, 1 index group, 2 ranges) and `trace-off` (a commit with tracing off; at most its measured figure minus
  the braces). Set the targets from Step 1's measurement of today's figures, and record them. Expected: FAIL.
- [ ] **Step 3: Implement.** Run the pins and the sites test. Expected: PASS.
- [ ] **Step 4: Lower the ceilings** (expected about 25 to 35). Commit `Values phase 1, Task 6: trace events built
  only when tracing, a cheaper delta plan (T13, P1)`.

### Task 7: Phase 1 re-measurement (Sonnet; controller-run)

**Files:**
- Modify:
  - `docs/deviations.md` "Mutable-table entries per commit": the phase 1 row at 20 + 10 and at 200 + 10, the births
    per commit, and the per-site table of the spec's section 9 with measured figures;
  - `CHANGELOG.md`;
  - `docs/decisions.md`: a V row if a measured figure falls outside the spec's estimate by more than 20 %, with the
    reason found.

**Steps:**
- [ ] **Step 1: Bytes and behaviour.** Run, one command at a time:
  - `tests/run_tests.sh tests/unit/bytes_pinned.st tests/unit/commit_work_log_growth.st`;
  - `tests/interop/avl_ops_identical.sh`, `st_every_record_to_py.sh`, `st_commit_to_py.sh`;
  - `bench/run_semantic_write.sh $WORK/scratch/bench-p1 50` (rc6 read-back and dumps);
  - the unit slices of the files Tasks 2-6 touched: `registry_*`, `format_*`, `framing_*`, `round_*`, `prepass*`,
    `delta_equivalence_*`, `cluster_commit_path*`, `values_immutable.st`.

  Expected: PASS everywhere.
- [ ] **Step 2: Counts.** Run `bench/run_mutable_entries.sh 20 10` and `200 10`. Record entries per commit per phase
  and the pushes (unchanged). Compare with the seeded baseline, and paste the figures.
- [ ] **Step 3: Review and commit.** The phase-final review of Tasks 2-6 runs (one Opus reviewer, against the
  spec's sections 4 and 5 and Review Focus 1, 4 and 5); fix rounds per the review rule. Commit `Values phase 1:
  re-measured (entries per commit <before> -> <after>)`.

## Phase 2: the schema value (Tasks 8-13)

### Task 8: One schema per verified key, held by the session (M1, M2) (Opus) [shared across threads]

**Files:**
- Modify:
  - `src/protobase/binding.st`: `PBSpaceRegistries` entries become `{ key. model. schema }`; `schemaAt:`;
    `keepVerified:schema:at:`;
  - `src/protobase/semstore.st`: `verifiedModelOf:` answers through the entry;
  - `src/protobase/semsession.st`: the session keeps `snapshot`, `validAt`, `verified` (the entry); `_schemaBuiltBy:`
    reads the shared schema when `_pendingCatalog` is false and the transaction has no statement items of its own,
    else builds as today; `migrationItems`, `migrated` and `schema` are removed;
  - `src/protobase/entities.st`: `PBSchema` gains `parts` (an Atom on `_PBNameMap empty`) and `_part:ifAbsent:`;
    `_migrationsOf:model:` becomes a schema part for the stored case;
  - `src/protobase/constraints.st:252-275`: `checkCommit:` reuses the schema of the session it is given, or of a
    session over the same transaction;
  - `tests/unit/_ivar_allowlist.txt`: remove the session's `_migrationItems` and `_schemaBuiltBy:` publications,
    add `PBSpaceRegistries` and `PBSchema` initialisers;
  - the sites files, the ceilings, `docs/decisions.md`, `CHANGELOG.md`.
- Test: extend `tests/unit/semantic_verified_memo.st`; create `tests/unit/schema_parts.st`.

**Interfaces:**
- `PBSchema >> _part: aString ifAbsent: aBlock`: the part kept under aString, or aBlock's value, computed outside
  any compare-and-swap and installed by `parts swap:` into whatever map is current. A lost swap leaves the winner's
  value; the answer is the kept value, so every caller of one key sees one value. A block that signals keeps
  nothing (P2-17).
- Part keys are Strings, `'<part> <type>[ <name>...]'`, built by concatenation (idiom rules).
- `PBSpaceRegistries >> schemaAt: aKey`: the schema kept for the key, or nil.
- `keepVerified: aModel schema: aSchema at: aKey`: one compare-and-swap, with the bound and eviction of today's
  `keepVerified:at:`.
- `PBSemanticSession >> _schema`: the shared schema, or a fresh build (pending catalog, own statements, nil key).

**Steps:**
- [ ] **Step 1: Read and list** every reader of the session's four memos and of `PBEntityReader >> schema`
  (`grep -n "_schemaBuiltBy:\|_migrationItems\|_migrationsOf:\|_verified" src/protobase/*.st`). For each reader,
  state which case it runs in (stored, pending catalog, own statements). Confirm that `PBSchema`'s inputs (model,
  registry, retirements, closed aliases) are functions of the verified key in the stored case. Write the argument
  into the report and into the method comment of `_schema`.
- [ ] **Step 2: Tests (red).** `semantic_verified_memo.st` gains:
  - two sessions over two transactions of one version share one schema (`==`);
  - a session over a transaction that stages an install gets a fresh schema, and so does one with its own
    statements;
  - a new statement commit (a new statements pointer) gets a new schema;
  - a refused verification keeps nothing.

  `schema_parts.st` covers:
  - `_part:ifAbsent:` computes once per key;
  - two actors racing one key agree on one value (a part block that waits on a Future the test resolves after both
    have started: ordered by the Future, not by time);
  - a signalling block keeps nothing.

  Add the section `second-session` (the bench's `checkCommit:` session reading the schema) to `sites.st`. Run.
  Expected: FAIL.
- [ ] **Step 3: Implement.** Run the new tests, `semantic_verified_memo.st`, `semantic_tx_reads.st`,
  `semantic_commit_checks.st`, `semantic_install.st`, `entity_writes.st`, `entity_writes_concurrency.st`,
  `semantic_history_group_1.st`, `semantic_history_cluster_1.st` and `values_immutable.st`. Expected: PASS.
- [ ] **Step 4: Lower the ceilings.** Commit `Values phase 2, Task 8: one schema per verified key, held by the
  session (M1, M2)`.

### Task 9: The element map per type (M5) (Sonnet; Opus review)

**Files:**
- Modify: `src/protobase/entities.st` (`PBSchema >> _elementsOf:` as a part; `_members:`, `element:name:`,
  `currentName:name:`, `lookup:name:`, `checkNotRetired:name:where:`, `moved:name:` read it); the sites files; the
  ceilings; `CHANGELOG.md`.
- Test: create `tests/unit/schema_elements_oracle.st`.

**Interfaces:** `_PBElementMap` is an immutable part. It holds the members (attributes, then roles, retired
included, catalog order), current element by name, current name by alias, retired element by name or alias, and the
storage key by current name. Every reader's answers and refusal texts are unchanged; `moved:name:` answers its
`{ name. key }` pair, or nil, as today.

**Steps:**
- [ ] **Step 1: Differential test (red by planting).** `OracleSchema` holds today's six methods. They are compared
  with the new ones for every type and every name and alias (and three absent names) of the ERP modules'
  catalog, the kit's `acme_sales` and `acme_delivery`, and a model with a retired attribute, an alias whose rename is
  complete and a moved storage key (the fixtures `tests/unit/semantic_*` already build; Step 1 names the one used).
  The refusals are compared by class and text. Plant a difference in the oracle, run (FAIL), restore it, run
  (PASS).
- [ ] **Step 2: Red count.** Add the section `element-lookup` (`element:name:` and `currentName:name:` 50 each) and
  its row, at most 0. Expected: FAIL.
- [ ] **Step 3: Implement.** Run the oracle test, the sites test, `entity_read_fields.st`, `entity_read_roles.st`,
  `entity_registry_names.st`, `semantic_query_shape.st` and `schema_kind_failures.st`. Expected: PASS.
- [ ] **Step 4: Lower the ceilings.** Commit `Values phase 2, Task 9: the element map per type (M5)`.

### Task 10: End indexes and keyed ends computed once (M3, M4) (Opus) [semantic write path]

**Files:**
- Modify: `src/protobase/entitywrites.st:318-337` (`_endIndex:end:`, `_keyedEnds:attribute:role:`) and
  `:1280-1352` (`PBEndIndex _setSchema:...`); `src/protobase/entities.st` (the parts); the sites files; the ceilings;
  `docs/decisions.md` (the PBEndIndex split, if any); `CHANGELOG.md`.
- Test: create `tests/unit/schema_ends_oracle.st`.

**Interfaces:**
- `PBSchema >> endIndexOf: anOwner end: anEnd`: the `PBEndIndex` part `'end <owner> <end>'`.
- `keyedEndsOf: aType attribute: anAttrOrNil role: aRoleOrNil`: the part `'keyed <type> <attr|-> <role|->'`, an
  immutable Array in today's order (rc6 `_keyed`).
- `PBEntityWriter >> _endIndex:end:` and `_keyedEnds:...` read them.

**Steps:**
- [ ] **Step 1: Read `PBEndIndex`** and list its fields. If any holds a session, a transaction, a reader or a
  version, split it: the part holds only the schema-derived fields, and the writer passes the rest per call. Record a
  V row for the split. If nothing needs splitting, say so in the report.
- [ ] **Step 2: Differential test (red by planting).** `OracleEnds` compares every `PBEndIndex` field and every
  keyed-ends answer, over every (owner, end) and (type, attribute, role) of the ERP and kit catalogs and of a model
  with maintained aggregates. The test uses the same planting procedure as Task 9.
- [ ] **Step 3: Red count.** Add the sections `end-index` and `keyed-ends`, each at most 0 per call after the first.
  Expected: FAIL at about 35 and about 280.
- [ ] **Step 4: Implement.** Run the oracle, the sites test, `entity_writes.st`, `entity_relations_write.st`,
  `entity_writes_concurrency.st`, `semantic_commit_checks.st`, `semantic_query_aggregate.st`,
  `semantic_history_group_2.st` and `semantic_history_cluster_2.st`. Expected: PASS.
- [ ] **Step 5: Lower the ceilings** (expected about 590 over create and update). Commit `Values phase 2, Task 10:
  end indexes and keyed ends computed once per schema (M3, M4)`.

### Task 11: Subtypes, aggregates, enforced invariants and operands (M13 memo half, M21, M22) (Sonnet; Opus review)

**Files:**
- Modify: `src/protobase/compose.st:1088-1102` (`subtypesOf:` callers on the write path);
  `src/protobase/entitywrites.st:173-186` (`_aggregatesOf:`, `_singleEnds:`); `src/protobase/constraints.st:652-697,
  800-822, 868-883`; `src/protobase/migrations.st:906-930, 2561-2563`; `src/protobase/entities.st` (the parts); the
  sites files; the ceilings; `CHANGELOG.md`.
- Test: create `tests/unit/schema_rules_oracle.st`.

**Interfaces:** these parts are added:
- `'subtypes <type>'`;
- `'aggregates <type>'`;
- `'singleEnds <type>'`;
- `'invariants <entity>'` (the `enforcedInvariants:` answer);
- `'relKeys <entity>'` (the keyed-ends lists `checkRelationshipKeys:` builds);
- `'operands <entity> <tree id>'`, where the tree id is the invariant's position in its entity's list, a value, not
  an identity.

`checkTightened:` tests `isEmpty` before its `select:`. Every answer's order is unchanged.

**Steps:**
- [ ] **Step 1: Differential test (red by planting)** over the ERP and kit catalogs and the invariant fixtures of
  `semantic_commit_checks.st` and `invariant_redeclaration.st`.
- [ ] **Step 2: Red count.** Add the sections `subtypes-aggregates` and `invariants-operands`, at most 0 after the
  first. Expected: FAIL.
- [ ] **Step 3: Implement.** Run the oracle, the sites test, `semantic_commit_checks.st`, `constraints_same_atoms.st`,
  `invariant_redeclaration.st`, `semantic_checks_crossed.st` and `concept_audit_write.st`. Expected: PASS.
- [ ] **Step 4: Lower the ceilings.** Commit `Values phase 2, Task 11: subtypes, aggregates, invariants and
  operands kept by the schema (M13, M21, M22)`.

### Task 12: The gate's constant; the cycle stack as a ScopedValue (M15, M7) (Sonnet; Opus review)

**Files:**
- Modify: `src/protobase/semgate.st` (`PassingOperations`, computed at load from `enabledKeys` and `_featureRows`
  by `check:`'s own rule); `src/protobase/entities.st:940-944, 1051-1069` (`PBEntityConceptReader`'s `active`
  removed; a class-variable `ScopedValue default: #()`); `tests/unit/_ivar_allowlist.txt`; the sites files; the
  ceilings; `docs/decisions.md` (V-10's outcome); `CHANGELOG.md`.
- Test: extend `tests/unit/semantic_write_gate.st`; create `tests/unit/concept_cycle_scope.st`.

**Interfaces:**
- `PBSemanticWriteGate class >> check: anOperation` answers `true` at once when `PassingOperations includes:
  anOperation`. Otherwise it runs today's walk, so refusal texts are unchanged.
- `check:table:` is unchanged.
- The concept reader's evaluation of a key binds the scope to `active copyWith: aKey` for its extent, and
  `active includes: aKey` (an index loop) detects the cycle. The cycle's refusal text is unchanged.

**Steps:**
- [ ] **Step 1: V-10's question.** Read every place a concept reader evaluates inside another reader's evaluation
  (`grep -n "conceptReader:" src/protobase/*.st`) and rc6 `entities.py:893-912`. State whether the shared scope
  answers differently from today's per-reader stack in any reachable case. If it does, write a test of that case
  and follow rc6. Record the outcome as a V row.
- [ ] **Step 2: Tests (red).** `semantic_write_gate.st` gains a case: `PassingOperations` equals the set of
  operations for which today's walk answers true over the shipped tables (computed in the test by the walk). The
  existing refusal cases are the pin. `concept_cycle_scope.st` covers a direct cycle, an indirect cycle, a diamond
  (not a cycle), and an evaluation that signals (the scope ends with the block). Add the sections `gate` and
  `concept-reader`. Run. Expected: FAIL (the counts; the cycle cases pass before, as pins).
- [ ] **Step 3: Implement.** Run both tests, the sites test, `concept_audit_write.st`, `concept_audit_write_2.st`,
  `semantic_query_checks.st`, `purity_under_root.st` and `values_immutable.st`. Expected: PASS.
- [ ] **Step 4: Lower the ceilings.** Commit `Values phase 2, Task 12: the gate's answer as a constant, the concept
  cycle stack as a ScopedValue (M15, M7)`.

### Task 13: Phase 2 re-measurement (Sonnet; controller-run)

**Files:** as Task 7, for the phase 2 row.

**Steps:**
- [ ] **Step 1: Bytes and behaviour.** Run Task 7 Step 1's byte set. Then run the semantic slices:
  - `semantic_loading_part1.sh` to `part3.sh`;
  - `semantic_*.st`, in slices of at most 10 files per command;
  - `entity_*.st`, `constraints_*.st`, `concept_audit_write*.st`;
  - `semantic_checklist.sh` and the statements, migrations and registry checklists;
  - `tests/interop/st_semantic_to_py.sh` over the bench space.

  Expected: PASS.
- [ ] **Step 2: Counts** at 20 + 10 and at 200 + 10, recorded.
- [ ] **Step 3: Phase-final review** (Opus, against spec section 6 and Review Focus 2 and 3) and commit `Values
  phase 2: re-measured (entries per commit <before> -> <after>)`.

## Phase 3: accumulation and rethreading (Tasks 14-20)

### Task 14: The entity writer's operation in one pass (M6, M8, M9) (Opus) [semantic operations and their undo]

**Files:**
- Modify: `src/protobase/entitywrites.st:84-110` (`_atomic:`, `_semanticOperation:`, `_checkOperation`), `:482-521`
  (`_fields:given:where:`), `:642-670` (`_create:`); `src/protobase/constraints.st:203` (`requiredMissing`); the
  sites files; the ceilings; `CHANGELOG.md`.
- Test: create `tests/unit/entity_write_builders_oracle.st`.

**Interfaces:** unchanged selectors and answers. `before` is an immutable map built in one pass, `touched` by
`collect:`, and the fields as key and value Arrays. The record's state is built by `PBFrozenDict
_keys:index:values:` or `withAssociations:` exactly as the decoder would give it: the order of keys equals today's.

**Steps:**
- [ ] **Step 1: Pin.**
  - The answers and the stored records of `entity_writes.st`, `entity_relations_write.st` and the semantic
    checklists' create rows are the pin; run them. Expected: PASS.
  - The oracle test compares, over the ERP and kit fixtures, the records `_create:` builds (keys in order, values,
    type, storage) and the `before` and `touched` contents with copies of today's methods.
  - The undo of a failed operation is pinned by `entity_writes.st`'s refusal rows (the transaction's state after a
    refused create equals the state before).
- [ ] **Step 2: Red count.** Add the sections `atomic-create` and `fields-create`, with targets set from today's
  figures minus the expected (record both). Expected: FAIL.
- [ ] **Step 3: Implement.** Run the pin, the oracle, `entity_writes_concurrency.st`, `semantic_history_group_1.st`,
  `semantic_history_cluster_1.st` and `tests/interop/st_semantic_to_py.sh`. Expected: PASS.
- [ ] **Step 4: Lower the ceilings.** Commit `Values phase 3, Task 14: the entity writer's operation built in one
  pass (M6, M8, M9)`.

### Task 15: Updates, members, keys and propagation in one pass (M10-M14) (Sonnet; Opus review)

**Files:**
- Modify: `src/protobase/entitywrites.st`:
  - `:678-745` (`_update:`);
  - `:371-428` (`_find:info:raw:`, `_withMember:...`);
  - `:169` (`_keys:fields:`, the storage key from Task 9's element map);
  - `:454-583` (`_target:`, `_initialAggregates:`, `_checkEnd:`, `_setEnd:`);
  - `:280-317` (`_moved:`, `_propagate:new:`);
  - `:218-227` (`_with:changes:`, `_withValues:` when the keys are unchanged).

  Also the sites files, the ceilings and `CHANGELOG.md`.
- Test: extend `tests/unit/entity_write_builders_oracle.st`.

**Interfaces:** unchanged. `_with:changes:` answers a record equal to today's (key order included). When the
changed keys are all present, it uses `PBFrozenDict _withValues:` over the record's own key index.

**Steps:**
- [ ] **Step 1: Oracle (red by planting)** for each rewritten method, over the update, link, unlink and aggregate
  fixtures. The rc6 order of changes is checked as part of the comparison.
- [ ] **Step 2: Red count.** Add the sections `update`, `with-member` and `keys`. Expected: FAIL.
- [ ] **Step 3: Implement.** Run the oracle, the sites test, `entity_writes.st`, `entity_relations_write.st`,
  `semantic_query_aggregate.st`, `semantic_history_group_2.st` and `st_semantic_to_py.sh`. Expected: PASS.
- [ ] **Step 4: Lower the ceilings.** Commit `Values phase 3, Task 15: updates, members, keys and propagation built
  in one pass (M10-M14)`.

### Task 16: The transaction's and the commit's builders (T7, T9, T12, T19, P8) (Opus) [commit path]

**Files:**
- Modify:
  - `src/protobase/transactions.st`: `:2584-2611` (`_cellObservation:`, `_observeCell:`), `:838-855`
    (`_semanticBefore`, `_semanticSucceeded:`), `:2015-2050` (`_prepareCommit`, `_prepareWrites`), `:2565-2574`
    (`_writtenAtoms`);
  - `src/protobase/round.st:336, 341`;
  - `src/protobase/publisher.st:118-121, 156-157`;
  - the sites files, the ceilings, `CHANGELOG.md`.
- Test: extend `tests/unit/tx_read_set.st` (the observation pin); create `tests/unit/commit_builders_oracle.st`.

**Interfaces:**
- `_cellObservation:` builds the unit and its token once, and builds neither when `mwrites` holds the cell. The
  units recorded are unchanged.
- `_prepareCommit` answers the catch-ups as a value (`_PBNameMap`), never a Dictionary filled in place.
- `_writtenAtoms` answers an Array in today's order.
- The round's settled and results Arrays and the publisher's live, kept and built collections are threaded through
  returns.

**Steps:**
- [ ] **Step 1: Pin.**
  - `tx_read_set.st` gains the read log after a read of a cell the transaction wrote, and after a read of one it
    did not. It is compared with rc6's units through the existing rc6 rows, or the checklist row that ports
    `test_read_paths.py`'s cell cases.
  - `commit_builders_oracle.st` compares `_writtenAtoms`, the catch-ups and the prepared names with oracle copies,
    over the fixtures of `prepass.st` and `round_group_commit.st`.

  Run. Expected: PASS (the pins).
- [ ] **Step 2: Red count.** Add the sections `get-mutable` (a `getMutable:` of a written and of an unwritten cell)
  and `prepare-commit`. Expected: FAIL.
- [ ] **Step 3: Implement.** Run the pins, the sites test, `tx_*.st` (in two slices), `round_*.st`, `prepass*.st`,
  `group_commit_standalone.st`, `cluster_commit_path*.st` and `purity_under_root.st`. Expected: PASS.
- [ ] **Step 4: Lower the ceilings.** Commit `Values phase 3, Task 16: the transaction's and the commit's builders
  in one pass (T7, T9, T12, T19, P8)`.

### Task 17: `built`, `installCommit` and `prepared` carried by the commit's own values (T15, T16) (Opus) [round runner, cluster]

**Files:**
- Modify:
  - `src/protobase/transactions.st`: `:2061` (`prepared`), `:2153-2159` (`built`), `:2318-2324` (`installCommit`),
    `:492-494` (`committedVersion`), `:1806-1820` (the adoption); `_setDatabase:` loses the three Atoms;
  - `src/protobase/commitplan.st`: `PBCandidate` carries the prepared keys;
  - `src/protobase/round.st` (`PBCommitEntry` carries them when there is no candidate; its result carries the built
    version and the install record);
  - `src/protobase/publisher.st`;
  - `src/protobase/cluster/persister.st` and whichever of `cluster/round.st`, `cluster/coordinator.st` and
    `cluster/owner.st` builds or settles an entry (Step 1 lists them);
  - `tests/unit/_ivar_allowlist.txt`, `docs/decisions.md`, `CHANGELOG.md`.
- Test: create `tests/unit/commit_result_values.st`.

**Interfaces:**
- `_buildOn:stamp:candidate:` answers its new root as today. The version it built and its install record travel in
  the entry's result: a value with fields `root`, `version`, `installRecord`.
- The caller reads them after the Future resolves.
- `committedVersion` answers the version carried into the `#committed` state: `PBTxState` gains `committedVersion`
  and `installRecord`, set by the transition the caller makes after the Future.
- A retry after `#locked` builds again, and the last build's values are the ones carried (rc6
  `_committed_version`: the last build).

**Steps:**
- [ ] **Step 1: List** every writer and reader of the three Atoms, with the thread each runs on: caller, round
  runner, cluster node, Future callback. List the cluster files that build or settle an entry. Show that each reader
  runs after the Future (or the round's settlement) that will carry the value. A reader that does not is a finding:
  stop and report it before any code.
- [ ] **Step 2: Tests (red).** `commit_result_values.st` covers:
  - `committedVersion` after a standalone commit, after each commit of a group-commit round of three (each its own
    version), after a retried `#locked` build (the last build's version), and in a 3-node cluster commit (the
    simulator);
  - the adoption after an install in each mode;
  - `prepared` keys used by the build in the uncontended and the contended path.

  Most pass today, as pins. The red is the sites row `tx-birth` (Atoms per transaction), at most today's figure
  minus 3.
- [ ] **Step 3: Implement.** Run the new test, `tx_states.st`, `tx_outcome.st`, `round_*.st`,
  `group_commit_standalone.st`, `cluster_commit_path*.st`, `semantic_install.st`, `semantic_history_group_3.st`,
  `semantic_history_cluster_3.st` and `values_immutable.st`. Expected: PASS.
- [ ] **Step 4: Lower the ceilings.** Commit `Values phase 3, Task 17: built, installCommit and prepared carried by
  the commit's own values (T15, T16)`.

### Task 18: Linked copies by root name (T17) (Opus) [transaction state]

**Files:**
- Modify: `src/protobase/transactions.st:1393-1406` (`_linkedCopyOf:`), `:1550` (`_isLinkedWrite:`), the `PBLink`
  comparison; `src/protobase/linking.st` if `PBLink` lives there; `docs/decisions.md`; `CHANGELOG.md`.
- Test: extend `tests/unit/linked_collections.st`.

**Interfaces:**
- `_linkedCopyOf: aName` answers the copy the state maps aName to, installing it by compare-and-swap when absent.
  The first installed wins, as today.
- `_isLinkedWrite: aName` is true when the write set's value for aName is the copy the state maps it to.
- `PBLink =` and `hash` compare by (transaction, root name).

**Steps:**
- [ ] **Step 1: Pin.** `linked_collections.st` gains:
  - two reads of one collection root answer one copy;
  - a racing first read from two actors installs one copy, and both get it (ordered by a Future);
  - a write of the linked copy is a linked write, and a write of another value to that root is not;
  - `PBLink` equality across two links of one (transaction, root).

  Run. Expected: PASS (the identity behaviour, before the change).
- [ ] **Step 2: Implement.** Run the test, `tx_blind_merge.st`, `tx_replace.st`, the rc6 linked rows of the
  checklists, and `tests/interop/st_py_interleaved.sh`. Expected: PASS.
- [ ] **Step 3: Commit** `Values phase 3, Task 18: linked copies looked up by root name (T17)`.

### Task 19: The per-transaction Atoms folded into the bookkeeping state (T1, M19) (Opus) [the transaction's coordination point]

**Files:**
- Modify:
  - `src/protobase/transactions.st`: `PBTxState` gains `semanticVersions`, `semanticTouched`, `retry`, `links`,
    `installs`, `statements`, `reports` and `pendingModel` (those Step 1 clears), with one `with...:` copy each;
    `_setDatabase:` makes only `bookkeeping`; every `swap:`, `value:ifCurrent:` and `value` of a folded Atom becomes
    a functional update or a read of `bookkeeping value`; `PBTxState states` becomes a class-variable Set
    (spec section 12, on the path this task touches);
  - `src/protobase/semcommit.st` and `src/protobase/install.st`: readers of `statements`, `reports` and `installs`;
  - `tests/unit/_ivar_allowlist.txt`, `docs/decisions.md` (V-11's outcome), `CHANGELOG.md`;
  - the tutorial and concept check of spec section 10 (only if a sentence describes the Atoms).
- Test: extend `tests/unit/tx_states.st`; create `tests/unit/tx_state_fold.st`.

**Interfaces:**
- `PBTxState` stays immutable. Every change makes one new state through one constructor
  (`_copy...`). `bookkeeping swap:` stays the only writer, and every lost compare-and-swap re-reads and
  re-applies, as the `installs` loops at `:1768-1803` do today.
- `semanticTouched` is an immutable Array appended inside the state (M19).

**Steps:**
- [ ] **Step 1: List** each of the eight Atoms' writers and readers with their thread and their state precondition
  (`#active`, `#preparing`, under the claim, under the root). A writer off the transaction's call chain (a round
  runner build, a cluster node, a Future callback) disqualifies that Atom from the fold. It is rethreaded like
  Task 17, or kept with its reason. Show the list to the reviewer before any code; the review of this step is a
  gate.
- [ ] **Step 2: Tests (red).** `tx_state_fold.st` covers:
  - a commit that writes statements, reports and installs (each folded field read back);
  - a semantic operation refused mid-way (its undo restores `semanticVersions` and `semanticTouched`);
  - two actors racing a `semanticVersions` CAS (`setSemanticFieldVersion:expected:record:`), where one wins;
  - a retry record set once.

  The red is the sites row `tx-birth`, at most today's figure minus the folded count.
- [ ] **Step 3: Implement.** Run the new tests, `tx_*.st` (two slices), `entity_writes_concurrency.st`,
  `semantic_install.st`, `semantic_commit_checks.st`, the semantic history in group and cluster modes
  (`semantic_history_group_1..3.st`, `semantic_history_cluster_1..3.st`), `purity_under_root.st` and
  `values_immutable.st`. Expected: PASS.
- [ ] **Step 4: Lower the ceilings.** Commit `Values phase 3, Task 19: the transaction-confined Atoms folded into
  the bookkeeping state (T1, M19)`.

### Task 19a: The format version of a record's features without a capture (`version-of-features`) (Sonnet; Opus review) [save path]

Added by the phase 2 review (deferred item 18): `PBFormat class >> versionOfFeatures:` is sent once by `PBAtomEnvelope
>> formatVersion` for every pushed record and costs about 4 entries per call (about 90 per commit at 20 + 10,
`docs/deviations.md`), a phase-final item since phase 1. It is on the save path, not a part of the schema, so it was
left out of phase 2, whose figures V-29 records.

**Files:**
- Modify: `src/protobase/format.st:115-121` (`versionOfFeatures:`); the sites files; the ceilings; `CHANGELOG.md`.
- Test: the site row `version-of-features` in `tests/unit/mutable_entries_sites.tsv`, and the format version pins
  (`bytes_pinned.st`, `format_features_oracle.st`, `format_parents_feature.st`, `root_format7.st`); no test pins the
  refusal text yet, so Step 1 adds one.

**Interfaces:** unchanged. The answer is the same version for every feature list, and the refusal of a name that is
no feature keeps its class and text (`PBValidationError`, `'PBFormat: ' , name printString , ' is not a feature of
the format'`).

**Steps:**
- [ ] **Step 1: Pin.** Add a check of the refusal of a name that is no feature (class and text) to
  `format_features_oracle.st`, and run it with the format version pins above. Expected: PASS.
- [ ] **Step 2: Red count.** Add the section `version-of-features` to `bench/mutable_entries/sites.st` and its row at
  target 0 to `mutable_entries_sites.tsv`. A row has four tab-separated columns, the first the version that
  `protost --version` prints (decision V-32), for example `protoST 0.20.0<TAB>version-of-features<TAB>0<TAB>Task
  19a`; a row of any other shape fails the test. This applies to the site rows of every task that runs after Task
  13b. Expected: FAIL (about 4 per call).
- [ ] **Step 3: Implement.** An index loop over the features, testing `FeatureVersions includesKey:` before `at:`, so
  no `ifAbsent:` block captures the name and no `^` leaves a block; the refusal text unchanged. Run the pin and the
  sites test. Expected: PASS.
- [ ] **Step 4: Lower the ceilings.** Commit `Values phase 3, Task 19a: the format version of a record's features
  without a capture`.

### Task 20: Phase 3 re-measurement and the effort's close (Sonnet; controller-run)

**Files:** as Task 7, for the phase 3 row. Also:
- `docs/deviations.md`: a closing paragraph (what is left, from spec section 12 and the inventory's phases 4 to 6);
- `$WORK/RESUME.md`: the deletions owed and the questions for the maintainer.

**Steps:**
- [ ] **Step 1: Bytes and behaviour.** Run:
  - Task 7 Step 1's byte set;
  - the phase 3 regression set of spec section 8, in slices: `tx_*.st`, `round_*.st`, `prepass*.st`,
    `delta_equivalence_slice_1..5.st`, `group_commit_standalone.st`, `cluster_commit_path*.st`,
    `linked_collections.st`, `purity_under_root.st`;
  - the semantic history in group and cluster modes;
  - `tests/interop/concurrency.sh`, and `concurrency_scenarios_crossed_part<n>.sh` one part per command.

  Expected: PASS.
- [ ] **Step 2: Counts** at 20 + 10 and at 200 + 10, recorded. Record the total removed over the three phases
  against the seeded baseline (6,000.2 and 7,401.0).
- [ ] **Step 3: Phase-final review** (Opus, the whole branch against the spec, every Review Focus item) and commit
  `Values phase 3: re-measured (entries per commit <baseline> -> <after>)`. The finishing of the branch (a pull
  request, the merge) is the maintainer's call (V-15).

---

## Self-review (planner)

- **Spec coverage:**
  - Phase 1 sites: S10 (Task 2), S12 (3), S13 (4), S17 and S3 (5), T13 and P1 (6).
  - Phase 2: M1 and M2 (8), M5 (9), M3 and M4 (10), M13 memo, M21 and M22 (11), M15 and M7 (12).
  - Phase 3: M6, M8 and M9 (14); M10 to M14 (15); T7, T9, T12, T19 and P8 (16); T15 and T16 (17); T17 (18); T1 and
    M19 (19).
  - Every site of the inventory's section 8, phases 1-3, has a task.
- **Re-measurement:** Tasks 7, 13 and 20 close the phases.
- **Opus implementation** (cluster, commit or concurrency): 5, 6, 8, 10, 14, 16, 17, 18, 19.
- **Names used across tasks:** `nameOfTagOrNil:` (2, used by 3); `_PBFrame u32le:` (4); `_pushAtom:saving:state:`
  (5); `isTracingCommits` (6); `PBSchema >> _part:ifAbsent:` (8, used by 9-11); `PassingOperations` (12);
  `PBTxState committedVersion` and `installRecord` (17, extended by 19).
