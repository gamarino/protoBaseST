# Values, not mutables, phases 1 to 3: design

**Status:** draft, 2026-12-30. Written unattended. The open questions were decided with the recommended option and
are listed in [section 11](#11-decisions-taken-without-the-maintainer).

**Branch:** `feat/values-phase-1-3`, from `main` at `93192ca`.

**Plan:** `docs/superpowers/plans/2026-12-30-values-phase-1-3.md`.

**Source of truth:** the mutable inventory of 2026-12-30. It is in the effort's workspace
(`.superpowers/sdd/2026-12-30-values-not-mutables/mutable-inventory.md`, not tracked by git). Its probes are in
`scratch-inventory/` next to it. This spec covers its section 8, phases 1 to 3, and the site rows of its section 4
that those phases name. The rows this design depends on are restated in [section 5](#5-design-phase-1-the-save-path),
so this file can be read on its own.

## 1. Why

The proto family keeps as much as it can in immutable values. It uses mutables only where threads must coordinate.
Objects confined to a transaction or to a call do not need to be mutable. They can be immutable values, held in
automatic variables and rebound as they change. This is the maintainer's principle, and it is binding.

protoST 0.19.3 gives every ordinary object an entry in protoCore's global mutable table when the object is born:
- every `basicNew`;
- every Array, brace and Association;
- every result of `collect:`, `select:` and `copy`;
- every environment for captured variables;
- every exception handler.

A bench commit (`bench/semantic_write.st`: one Customer create, one credit-limit update, one commit) creates about
6,000 such entries with about 30 customers stored, and about 7,400 with about 210 stored. These are seeded figures,
from [section 3](#3-baseline-and-how-it-is-measured). Few of those births need cross-thread coordination; the
inventory classes 89 of its 111 site rows V (confined, or never changed after construction).

Phases 1 to 3 remove the V births that need no new protoST feature:
1. pure-function waste on the save path;
2. a schema value built once per verified model;
3. immutable accumulation and the rethreading of transaction state.

The phases never change protoCore, never weaken one of its invariants, and never change a stored byte.

## 2. Scope

**In scope** (inventory section 8):

| Phase | Sites | Inventory expectation | This design's estimate |
|---|---|---|---|
| 1. Save-path waste | S12, S10, T13, S13, S17, S3, P1 | −1,000 to −1,300 | −750 to −900 (section 9) |
| 2. The schema value | M1, M2, M3, M4, M5, M7, M13 (memo half), M15, M21, M22 | −700 to −900 | −700 to −900 |
| 3. Accumulation and rethreading | M6, M8 to M14, T9, T12, T19, P8, T15, T16, T17, T1, M19, T7 | −400 to −600 | −400 to −700 |

**Out of scope:**
- Phases 4 to 6 of the inventory: value classes (`valueSubclass:`), the direct record encoder, and atoms as values.
  They need protoST features (explicit state II, being built in parallel on protoST's `feat/explicit-state-ii`).
- S14 (the write operation's token and handler environments, about 290 entries per commit). It is not in phase 1's
  list; [section 12](#12-found-while-designing-not-in-scope) lists it as the next candidate.
- M28 (the runtime's captured environments). Only a protoST compiler change removes them. On the paths a task
  already touches, the task inlines blocks where the inlined form is equivalent.
- Every C site: the transaction's bookkeeping Atom, the commit Future and actor replies, the round runner's queue,
  the space root lock, the storage write state, the atom cache cell, the oid pool, the space-level verified-model
  memo and the lazily loaded stubs. They stay mutable. Their contents may become values where a task touches them.

## 3. Baseline and how it is measured

**Probes.** Each phase is measured with three probes:
- `count_mutables.st` with `gdb_count.py`, which counts `proto::generate_mutable_ref` per phase of the bench
  transaction;
- `count_births.st`, which counts protoBaseST's own constructors;
- the stack attribution (`make_probe_src.py`, `gdb_stack.py`), which runs on a copy of `src/`.

**Determinism.** Unseeded, `count_mutables.st` is not deterministic. Three runs at 20 + 10 commits gave create
17,711 to 17,970 and commit 31,481 to 32,924 (per 10 commits). The cause is random oids and cell names, which change
the shape of the trees and so the length of every path copy. One change makes it deterministic: the probe redefines
`_PBOidPool class >> _batch` to answer bytes from a linear congruential generator. The redefinition lives in the
probe file, never in `src/`. With it, three runs gave identical counts. This design adopts the seeded probe as the
measurement of record (decision V-1).

**Seeded baseline** (protoST 0.19.3, `libprotoCore.so.5`, `main` at `93192ca`, 2026-12-30). Figures are per
commit, with the raw totals per 10 commits in parentheses:

| Phase of the bench transaction | ~30 customers (20 warm-up + 10) | ~210 customers (200 warm-up + 10) |
|---|---|---|
| `tr semanticSession` | 2.0 (20) | 2.0 (20) |
| create | 1,789.4 (17,894) | 1,994.2 (19,942) |
| update | 801.0 (8,010) | 801.0 (8,010) |
| commit | 3,278.2 (32,782) | 4,474.2 (44,742) |
| between transactions | 129.6 (1,296) | 129.6 (1,296) |
| **total** | **6,000.2** | **7,401.0** |

The inventory's unseeded figures (5,835 and 7,476) lie inside the unseeded spread, so the two baselines agree. The
births probe gives 22.5 pushes per commit, unseeded. The plan's harness task pins the seeded figure.

**Calibration added by this design** (`gdb_count.py` over 1,000 evaluations; entries per evaluation):

| Idiom | Entries | Idiom | Entries |
|---|---|---|---|
| literal `#(#a #b #c)` evaluated | 1 | `#(...) includes: x` | 2 |
| `anArrayInAClassVariable includes: x` | 1 | `aSet includes: x` | 0 |
| `aDictionary at: k ifAbsent: [nil]` (no capture) | 0 | `... ifAbsent: [x]` (captures) | 1 |
| `do:` with a block that captures nothing | 0 | `do:` whose block captures, or returns from the method | 1 |
| `1 to: n do: [...]` with `^` inside | 0 | `anySatisfy:` with a capture | 2 |
| `ByteArray , ByteArray` | 0 | String concatenation | 0 |
| `WriteStream on: ByteArray new`, `nextPut:`, `contents` | 6 | `crc32` | 0 |
| `aScopedValue value: v during: [...]` | 0 | `k -> v` | 1 |

Consequences for every task (the **idiom rules**):
- A constant a hot path reads is a class variable, made once when its module loads (as `PBFormat
  _initializeTables` does). It is never a literal Array evaluated per call. A membership test on it uses a `Set`,
  or an index loop.
- A loop with an early answer is `1 to: n do:`, or an inlined `whileTrue:`. It is never `anySatisfy:`, `detect:`
  or `do:` with a capture.
- A composite key is a String built by concatenation (0 entries), never a brace (1 entry).
- Bytes are built by `ByteArray` concatenation, never through a `WriteStream`.

## 4. Invariants every phase keeps

1. **Stored bytes identical to rc6.** At the end of every phase these must pass:
   - `tests/unit/bytes_pinned.st` (the pinned SHA-256 of every segment and of `space.root`);
   - `tests/interop/avl_ops_identical.sh`;
   - `tests/interop/st_every_record_to_py.sh` and `tests/interop/st_commit_to_py.sh` (rc6 verifier and identical
     dumps through `tests/interop/_rc6_verify_dumps.sh`);
   - `bench/run_semantic_write.sh` at n = 50 (rc6 reads every space back; identical dumps for the last one);
   - `tests/unit/commit_work_log_growth.st` (the atoms a commit pushes are unchanged).

   No re-pin of `bytes_pinned.st` is allowed in phases 1 to 3: nothing here changes when or how an oid is drawn.
2. **Every public API behaviour unchanged.** That means the same answers, the same refusal classes and texts, the
   same read units and conflicts, and the same trace events when tracing is on. The unit and conformance suites
   that cover a touched file run in that task. The whole suite does not run in this plan (it takes about 6 hours);
   the phase re-measurement tasks run the slices named in the plan.
3. **Safety never depends on timing.** Ordering stays by futures, compare-and-swaps and completed processes. Moving
   state between threads (T15, T16) is done by values carried in what the receiving thread already waits on, the
   commit entry and the Future.
4. **No mutable process-wide state** (rc6 parity spec, section 4). Constant tables made once at load are allowed, as
   they already are (`EvolvedFields`, `PBFormat _initializeTables`). A cache filled at run time is allowed only
   inside an existing C holder, the space-level verified memo of `PBSpaceRegistries`. No new class-side cache is
   added.
5. **Spec 12.6 immutability.** Fields are assigned only by initialisers or by a compare-and-swap publication, both
   listed in `tests/unit/_ivar_allowlist.txt` (checked by `tests/unit/values_immutable.st`). A task that adds or
   removes such a method updates the allowlist in the same commit.
6. **P-C.** Nothing but engine code runs with the space root held. No task moves work under the root (decision
   V-4).
7. **No conceptual or technical debt.** A task does not leave a second path doing the same thing:
   - an old and a new way of computing one answer do not both stay in `src/`;
   - a reference copy of a pre-change method is kept only inside a test file, as the oracle of a differential
     test.

## 5. Design, phase 1: the save path

Each site is a pure function or a waste. None changes what is written.

**S12, `PBFormat featuresOfTag:state:hasParents:`** (format.st:129-145; called from `PBAtomEnvelope >>
formatVersion` inside `pushAtom:`; about 14 entries per push, about 317 per commit).

The answer depends on:
- the type's name, and from it its alias feature (`registry`, `catalog` or `semantic_evolution`) and its evolved
  fields;
- four predicates over the state (evolved field present, extension entity fields, a role's lineage binding or
  bound, an absence value);
- the parents flag.

The entries come from these:
- the `on: PBCorruptionError do:` handler and its environment;
- `Set new`;
- `_PBNames sorted:` (an `Array withAll:` and a `sorted:`);
- the literal arrays and `anySatisfy:` blocks of the predicates.

The design:
- The name is read without a handler. `PBTypeRegistry` gains `nameOfTagOrNil:`, the predicate half of `nameOfTag:`
  (its `_badTag:` signal split off), and `nameOfTag:` is written over it, so the two cannot disagree.
- The answer is drawn from four feature names (`catalog`, `parents`, `registry`, `semantic_evolution`). It is fixed
  by three facts: the alias feature (none or one of three), whether `semantic_evolution` is added, and whether
  `parents` is. So it is one of at most 16 sorted Arrays, made once at load in a class-variable table indexed by
  that combination. The caller receives the shared constant; every caller only
  reads it (the plan's Step 1 confirms this, and the comment says the answer is shared and read only).
- The predicates become index loops over class-variable constant Arrays and the state's keys and values.

The answer for every input is unchanged. A differential test holds the pre-change method as its oracle, over every
built-in alias and every vendored record of formats 5 to 8. The inventory proposed a per-class cache; decision V-3
replaces it, because a cache filled at run time would be process-wide mutable state.

**S10, `PBTypeRegistry writerTag:`** (registry.st:265-275; about 108 calls per commit, about 1.8 entries each).

The handler that turns `PBCorruptionError` into `PBValidationError` is replaced by the same predicate split: the
writer asks `nameOfTagOrNil:` and signals the validation error itself, with the unchanged text (which quotes the
corruption text `_badTag:` would have produced). No per-tag cache is added (V-3). Target: 0 entries per call for a
valid tag.

**T13, `_traceCommit: { ... }`** (transactions.st, ten call sites; space.st:514).

The event brace is built, and `PBRootHeld isHeld` evaluated, before `_traceCommit:` tests whether tracing is on.
`PBObjectSpace` gains `isTracingCommits`, and every call site becomes `space isTracingCommits ifTrue: [space
_traceCommit: { ... }]`. The event is identical when tracing is on, so the trace-reading tests (prepass,
delta_equivalence) are the behaviour pin.

**S13, `PBRecordHeader encodeKind:payload:`** (framing.st:168-184; about 10 entries per push, from two WriteStreams
and their contents).

The header is built by ByteArray concatenation:
- `_PBFrame u32le:` answers four one-byte ByteArrays concatenated, from a 256-entry class-variable table of
  one-byte ByteArrays (the oid pool keeps the same table; this design moves it to `_PBFrame`, and the pool reads it
  there, so the table is not duplicated);
- the body is `magic , kind byte , u32 size , u32 crc`;
- the record is `body , u32 body crc , payload`.

The bytes are identical, checked by `bytes_pinned.st` and a header test over fixed payloads, including the empty
one. Target: 0 entries.

**S17, `lastPush`** (store.st:766; one brace per push).

`lastPush` carries the push facts across calls for two readers:
- `_pbSaved:state:at:`, called by the save right after the push;
- `_checkRootRecordAt:`, called by `replaceRoot:` for the SpaceRoot just pushed.

The first is a confined hand-off: the push and the cache insertion run in one call chain. The second crosses calls
(save, then replace the root). The design (decision V-5):
- The save calls `aStorage _pushAtom: anEnvelope saving: anAtom state: aState`. That method pushes, publishes the
  place (`PBAtom >> _publishPlaceAt:in:`), and, only when the place won, inserts into the atom cache with the
  pointer, tag and size it holds as locals. No brace is made, no Atom is swapped.
- The public `pushAtom:` keeps its contract and answers the pointer.
- `lastPush` becomes `lastRootPush`, swapped only for a SpaceRoot record (one per commit), as the C hand-off to
  `replaceRoot:`.
- `Object >> _pbSaved:state:at:` (the no-op of a storage without a cache) becomes the default
  `Object >> _pushAtom:saving:state:`, which pushes and publishes the place, with no cache.

The order of events is unchanged: push, then the place published, then the cache insertion, done only by the
save that won the `saved` publication. Nothing is cached for a lost publication, as today. The storage, the cluster
persister and the publisher's ordering are touched, so this task gets an Opus review.

**S3, `PBAtom >> _state`** (34 calls per commit, about 26 entries).

The save walk builds each saved atom's state once and gives it to the envelope, the format features and the cache.
The design removes the other calls on the save and root-build path, about 12 per commit: the plan's Step 1 locates
them with the stack attribution. Each caller is given the state already built. The state-free encoding (encode from
the shape's keys and the slots) waits for phase 5's direct encoder (decision V-6).

**P1, `PBDeltaPlan _setPreconditions:ranges:`** (commitplan.st:143-207; about 27 entries per commit).

The inventory proposes building the plan lazily, only when the round root differs from the candidate's. That point
is `_deltaCheck:on:`, under the space root. In a group-commit round every entry after the first is on that path, so
a lazy plan would move its construction, and its engine-defect refusal (`PBUnexpectedError`), under the root for
most of a loaded round's entries. That lengthens the root hold, a delay every committer waits for. The design keeps
the plan in the pre-pass, outside the root, and makes its construction cheaper (decision V-4):
- the maps a log does not use are not made: absent kinds share one empty constant;
- the two kind tables (`diffedKinds`, `rootLevelKinds`) become class-variable Sets;
- the rank braces `{ 0|1|2. position }` become one SmallInteger, `tier * 2^32 + position`, compared as integers.
  Positions are below 2^32; a larger position is a `PBUnexpectedError`, not a silent wrap.

`delta_equivalence_slice_1..5.st` and `prepass_behaviour.st` are the behaviour pin. Target: −15 to −25 per commit.

## 6. Design, phase 2: the schema value

**Today.** `aTransaction semanticSession` makes a new `PBSemanticSession` at every call (transactions.st:593).
`PBConstraints checkCommit:` makes a second session at commit (constraints.st:260). Each session keeps write-once
memos: `verified`, `migrationItems`, `migrated` and `schema`. A `PBSchema` holds the verified model, the registry,
the retirements and the closed aliases. It recomputes everything else on every call:
- `_members:` concatenates two Arrays at every element lookup;
- `_endIndex:end:` rebuilds a `PBEndIndex` about 7 times per operation;
- `_keyedEnds:attribute:role:` walks every many end of the catalog;
- the subtype and aggregate lookups;
- the enforced invariants and their operands.

rc6's `Schema` (`proto_db/semantic/entities.py:437`) memoizes these in `_elements`, `_subtypes`, `_ends` and
`_keyed`.

**The schema is a pure function of the verified key.** The key is computed by `PBSemanticStore verifiedKeyOf:`:
{ the `__semanticCatalog` record pointer, the `__semanticStatements` pointer, the module directory, the sorted
module names }. A session that does not stage a catalog (`_pendingCatalog` false) and has no statements of its own
reads:
- the model, verified for that key;
- the registry, a function of the module directory and the names;
- the migration items, a function of the stored statements, whose root pointer is in the key.

So the schema is a function of the key.

**The design** (decisions V-7 and V-8):

1. **`PBSpaceRegistries` keeps a schema per verified key** beside the verified model. The memo entry becomes
   `{ key. model. schema }`, with the same bound (64), eviction and refusal rule as the model memo. A refusal keeps
   nothing (P2-17). The memo is the existing C holder: one compare-and-swap installs an entry.
2. **`PBSchema` gains one field, `parts`:** an `Atom` holding an immutable `_PBNameMap` from a String part key to
   an immutable part value. `PBSchema >> _part: aKey ifAbsent: aBlock` answers the kept part, or computes it outside
   any compare-and-swap and installs it by one compare-and-swap. A lost compare-and-swap installs into the winner's
   map, and the computed value stays the answer: two computations of a pure function are equal, so the answer does
   not depend on which one wins. The Atom is a C site, because the schema is shared by every transaction over the
   version. It is born once per verified key, never per commit.
3. **Per-type parts, computed on first use:**
   - **the element map** of a type (M5): the members once, as an Array; current element by name; current name by
     alias; retired element by name or alias; storage key by current name. `element:name:`, `currentName:name:`,
     `lookup:name:`, `checkNotRetired:name:where:` and `moved:name:` read it, and their answers are unchanged.
   - **the end index** per (owner, end) (M3): `PBEndIndex`, built once. The plan's Step 1 confirms that it holds
     only schema-derived data. If it holds a session or a transaction, it is split: the schema part keeps the
     derived data and the caller supplies the rest.
   - **the keyed ends** per (type, attribute, role) (M4), as rc6's `_keyed`.
   - **the subtypes and maintained aggregates** of a type (M13, the memo half; rc6 `_subtypes`).
   - **the enforced invariants** per entity and their operands (M21; M22 `operandsOf:`, with `checkTightened:`
     testing `isEmpty` first).
4. **The session** (M1, M2). It keeps `snapshot` and `validAt`, and one write-once reference `verified` to the shared
   entry. Its `migrationItems`, `migrated` and `schema` fields are removed. For the stored case they are parts of
   the shared schema (`migrationsOf:` per type is a part). For a session with statements of its own, or one that
   stages a catalog, they are computed per call, as today's code already does for those cases. The inventory's
   phrase "sessions become plain {snapshot, validAt} holders" is met in substance (decision V-8): a write on an
   existing object creates no table entry, and the single reference keeps today's race rule (two threads reading
   one session agree on one model).
5. **The gate** (M15). `PBSemanticWriteGate check:` builds `_featureRows` (a brace of braces) and runs
   `includes:` on literal arrays at every write. Its answer depends only on its constant tables, never on the model.
   It becomes a load-time constant: a class-variable `Set` of the operations that pass, computed once from
   `enabledKeys` and `_featureRows` by the same rule `check:` applies. `check:` tests that set first and falls back
   to the full walk for a refused operation, so a refusal text is unchanged. The `check:table:` test seam is
   unchanged. This takes the gate out of the schema value (decision V-9): it does not depend on the model.
6. **The concept reader's cycle stack** (M7). `PBEntityConceptReader`'s `active` OrderedCollection is pushed and
   popped across nested evaluations. It becomes a class-variable `ScopedValue` (protoST 0.19.0; `preconditions.st`
   and `intents.st` already use the pattern) bound to an immutable Array of the keys being evaluated. Each nested
   evaluation rebinds it with `copyWith:`. This is rc6's design: `_EVALUATING` is a ContextVar holding a frozenset
   (entities.py:893-912), shared by every reader on the thread (decision V-10). The plan's Step 1 checks the one
   case where the two designs could differ, a reader nested inside another reader's evaluation, and follows rc6.

**Correctness argument.** Every part is a function of the schema's immutable inputs. A part computed twice is equal.
A session that could see a different model (a pending catalog, its own statements) never reads the shared schema.
The verified key already names one verification forever (P2-25). The differential tests compare each part with a
fresh computation by the pre-change code over the ERP catalog, the kit's `acme_sales` and `acme_delivery`, and the
model-track examples. The semantic suites and the bench's rc6 read-back are the behaviour pin.

## 7. Design, phase 3: accumulation and rethreading

**Accumulation** (M6, M8 to M14, T9, T12, T19, P8, T7). These methods build OrderedCollections, Associations,
braces and Dictionaries to accumulate a result and then convert it (`asArray`, `withAssociations:`). The
replacement, method by method:
- one pass builds the final immutable form: an Array from `collect:` over a source of known size, or key and value
  Arrays of equal length for a `PBFrozenDict _keys:index:values:` or `_withValues:` (values.st:190) when the keys
  are unchanged;
- a membership test on a short Array uses an index loop, never a temporary `Set`;
- a lookup reads the schema value of phase 2 instead of recomputing;
- a block that captures on the hot path is inlined (`1 to: n do:`, `ifTrue:`).

The order of every produced sequence is unchanged, because rc6's keyword order and catalog order are observable.
The per-method changes:
- `_atomic:` / `_semanticOperation:` / `_checkOperation` (M6): `before` is built as one immutable map in a single
  pass, `touched` by `collect:`, and the constraint and invariant lists are read from the schema.
- `_fields:given:where:` (M8), `_create:` (M9), `_update:` (M10): fields and changes as key and value Arrays;
  `requiredMissing` by an index loop.
- `_find:info:raw:`, `_withMember:...` (M11): the `{ anEnd -> collection } , changes` concatenation becomes one
  Array of changes built at its final size.
- `_keys:fields:` (M12): the storage key comes from the element map part, so there is no `moved:` with a handler.
- `_setEnd:`, `_checkEnd:`, `_initialAggregates:`, `_target:` (M13, the accumulation half); `_propagate:new:`,
  `_moved:` (M14).
- `_semanticBefore`, `_semanticSucceeded:` (T9); `_prepareCommit`, `_prepareWrites` (T12; the catch-ups answered
  as a value); `_writtenAtoms` (T19); the round's settled and results Arrays and the publisher's live, kept and
  built collections (P8), threaded through returns.
- `_cellObservation:` / `_observeCell:` (T7): the unit and its token are built once per call, not twice, and not
  at all when `mwrites` already holds the cell (that early answer is already the semantics: a written cell is read
  from the write set).

**Rethreading** (T15, T16):
- `built` (transactions.st:2158) is written by the round runner and read by the caller through `committedVersion`.
  `installCommit` (:2324) is written by the build and read by the adoption (:1810-1819). The build returns both in
  the value the round already hands back: the commit entry's result, which resolves the Future the caller waits on.
  The caller reads them from the resolved value, so there is no shared cell. The happens-before order is the
  Future's, as it already is for the commit's outcome.
- `prepared` (:2061) is written in `#preparing` and read under the root (:2381). It is carried in the
  `PBCandidate`, or in the `PBCommitEntry` when there is no candidate. Both are made after the preparation and read
  by the build.
- In cluster mode the same values travel in the persister's build result. The plan's tasks name the cluster files.

**Linked copies** (T17). `links` maps a root name to the linked copy of a collection root. The first copy installed
must win (`_linkedCopyOf:`, :1393-1406), and `_isLinkedWrite:` compares copies by identity (:1550). The design keeps
the first-wins rule as a compare-and-swap on the transaction's state (after T1, the bookkeeping Atom). The
identity comparison becomes a lookup by root name: a write is a linked write when the write set's value for that
root is the copy the state maps that root to. This is rc6's `_linked` dict: by name, then by identity of the
looked-up copy. `PBLink` is compared by (transaction, root name) value. The PBLink identity cases of
`linked_collections.st` and the rc6 linked rows are the pin.

**Folding the per-transaction Atoms** (T1, M19). `_setDatabase:` makes 12 Atoms per transaction (transactions.st:
437-475): `bookkeeping` (C, kept) and eleven others.
- `built`, `installCommit` and `prepared` are rethreaded above.
- The remaining eight are `semanticVersions`, `semanticTouched`, `retry`, `links`, `installs`, `statements`,
  `reports` and `pendingModel`. They become fields of `PBTxState`, the value the bookkeeping Atom holds. Each
  change is one functional update in a `bookkeeping swap:`, which makes one new state.

This is a precondition: the plan's first step lists every writer of each Atom and the thread it runs on. An Atom
with a writer off the transaction's own call chain (a round runner, a cluster node, a Future callback) is not
folded: it is rethreaded, or kept as an Atom, and the commit body says which (decision V-11). The compare-and-swap
loops of `installs` (:1768-1803) become loops on `bookkeeping`, and they keep their re-read-on-loss form. Folding
`semanticTouched` replaces `#()` plus `copyWith:` with the same Array append inside the state (M19). Net effect: 11
Atoms fewer per transaction, plus about 1 new state per change. That is about −8 entries for the bench transaction.
The value is the model more than the count: the transaction's state is one value, rebound in its one coordination
point.

## 8. Testing strategy

**The count harness** (plan Task 1) is promoted from the workspace into the repository:
- `bench/mutable_entries/` holds `count_mutables.st` (seeded), `count_births.st` (seeded), `gdb_count.py`,
  `sites.st` and `README`;
- `bench/run_mutable_entries.sh [warm] [n]` prints per-phase entries per commit and the births per commit, and
  checks the workload's own report: commits counted, and the customers and the credit-limit total read back;
- `tests/unit/mutable_entries.sh` runs the seeded probe at 20 + 10 commits. It fails when any phase's total is above
  its ceiling in `tests/unit/mutable_entries_ceilings.tsv`, or when the pushes per commit differ from the pinned
  value. It prints the figures as `NOTE:` lines;
- `tests/unit/mutable_entries_sites.sh` runs `sites.st`, one marked section per site, each calling the site 100
  times on fixed inputs. It checks entries per call against `tests/unit/mutable_entries_sites.tsv` (site, at most
  per call, owning task).

Both tests exit 77 without gdb, or when ptrace is not permitted. The ceilings are keyed by `protost --version`: on
another version both tests skip and name the version, and a re-measurement task pins the new one (decision V-2).

**Fail-first, per task.**
- Where behaviour is observable (a refusal text, a trace event, a read unit, a conflict, a sequence's order), the
  task first writes a characterization test that pins today's behaviour. It passes before and after; it is a pin,
  not a red test.
- A memo or a rewritten builder gets a differential test, with the pre-change method copied into the test file as
  its oracle.
- The red test of a count reduction is its site row in `mutable_entries_sites.tsv`, set to the target. It fails
  before the change and passes after.
- The ceiling of the end-to-end test is lowered to the new measurement in the same commit. A ceiling is never
  raised without a decisions row that gives the reason.

**No timing assertion anywhere.** Counts are deterministic under the seeded probe. The bench timings are reported,
never asserted.

**The regression set of each phase** is in the plan's re-measurement tasks:
- the bytes suites of section 4;
- phase 2: the semantic suites (`semantic_*`, `entity_*`, `constraints_*`, `concept_audit_write*`,
  `semantic_write_gate.st`, `semantic_verified_memo.st`, the semantic history in group and cluster modes);
- phase 3: the transaction, conflict, group-commit and cluster-commit suites (`tx_*`, `round_*`, `prepass*`,
  `delta_equivalence_*`, `group_commit_standalone.st`, `cluster_commit_path*.st`, `linked_collections.st`,
  `purity_under_root.st`).

Each command finishes in under 10 minutes, and suites run in slices.

## 9. Expected results

Estimates per site, from the stack attribution's exclusive counts (`stack2-20-10.txt`, per commit):

| Site | Today | Target | Removed |
|---|---|---|---|
| S12 features | ~317 | ~0 | ~300 |
| S13 header | ~222 | 0 | ~220 |
| S10 writer tag | ~196 | ~0 | ~190 |
| S17 push facts | ~22 braces + capture | 1 | ~25 to 45 |
| S3 extra states | ~26 | ~16 | ~10 to 15 |
| P1 plan | ~27 | ~5 to 10 | ~15 to 25 |
| T13 trace braces | ~9 | 0 | ~9 |
| **Phase 1** | | | **~750 to 900** |
| M3 end index | ~492 | ~0 | ~470 |
| M4 keyed ends | ~126 | ~0 | ~120 |
| M15 gate | ~128 | ~10 | ~110 |
| M5, M13 memo, M21, M22, M1/M2, M7 | ~150 | ~40 | ~100 |
| **Phase 2** | | | **~700 to 900** |
| **Phase 3** (M6 ~250; M8 to M14 ~300; T7 ~60; T9, T12, T19, P8 ~60; T1, M19, T15 ~30) | | | **~400 to 700** |

The phase 1 estimate is below the inventory's −1,000 to −1,300. The inventory's bucket "per-push storage
bookkeeping" (~930) includes S14 (`_writeOperation:`, ~290), which phase 1 does not touch. Each phase's
re-measurement task records the measured figures in `docs/deviations.md` and `CHANGELOG.md`; the estimates here are
not claims. After the three phases the bench commit should be around 3,700 to 4,200 entries at ~30 customers
(from 6,000).

## 10. Documentation

- `docs/decisions.md` gains a section **"7. Values, not mutables"** with rows V-1 onward: the decisions of section 11
  first (plan Task 1), then one row per design decision a task takes. The table of contents at the top of the file
  lists the section.
- `docs/deviations.md`, section "Performance", gains **"Mutable-table entries per commit"**: the method, the seeded
  baseline, and the figures after each phase. It sits beside "Atom weight", which it continues.
- `CHANGELOG.md` `## Unreleased` gains a subsection for this effort, with one entry per task.
- `docs/reference.md` changes only where a documented selector or test seam changes: `PBObjectSpace
  isTracingCommits`, `PBTypeRegistry nameOfTagOrNil:`, and, if `pushAtom:` gains a sibling, the storage protocol's
  paragraph.
- No tutorial or concept page changes in phases 1 and 2: nothing user-visible changes. Phase 3 changes how the
  transaction holds its state. Task 20 checks `docs/tutorial/05-transactions-and-conflicts.md` and
  `07-mutables-and-history.md`, and `docs/concepts/08-preconditions.md`, for any sentence that describes the
  internal Atoms, and corrects it if one exists.
- Naming: the product is `proto_db`, never ProtoDB; "in the tradition GemStone opened", never "successor".
  Professional English throughout.

## 11. Decisions taken without the maintainer

Each was an open question with more than one reasonable answer. The recommended option was taken. Plan Task 1
records them as V-1 to V-15.

| Row | Decision | Alternative not taken |
|---|---|---|
| V-1 | The probes run with oids seeded by a probe-only redefinition of `_PBOidPool class >> _batch`; the seeded counts are the figures of record. | Unseeded medians over several runs: not deterministic, so no count test. |
| V-2 | The count tests assert ceilings, not exact figures, keyed by the protoST version, and skip on another version or without gdb. A ceiling is lowered by the task that lowers the count; raising one needs a V row. | Exact pins, which any unrelated change would break; or no test, only the bench. |
| V-3 | S10 and S12 get handler-free predicates and load-time constant tables, not per-tag or per-class caches filled at run time. | The inventory's caches: process-wide mutable state, forbidden by spec 4. |
| V-4 | P1 keeps the delta plan in the pre-pass, outside the root, and makes it cheaper. No task moves work under the root. | The inventory's lazy plan, built under the root in every group-commit entry after the first. |
| V-5 | S17: the save calls a storage-internal `_pushAtom:saving:state:`, which inserts into the cache with its own locals. `lastPush` stays only for SpaceRoot records (`lastRootPush`), the hand-off to `replaceRoot:`. Public `pushAtom:` keeps its contract. | Removing the Atom entirely, which needs `replaceRoot:`'s caller to carry the root push facts through the publisher (a wider change for one entry per commit). |
| V-6 | S3 in phase 1 removes only the redundant `_state` builds. Encoding without a state waits for phase 5's direct encoder. | A state view object, which is still one birth per atom. |
| V-7 | The schema value lives in the space-level verified memo, keyed by the verified key; per-type parts are filled lazily by compare-and-swap in one Atom per schema. | Eager construction of every part at verification, which costs every new version (each statement commit) the whole catalog. |
| V-8 | A session keeps one write-once reference to the shared entry beside `snapshot` and `validAt`. | A pure {snapshot, validAt} session that recomputes the verified key at every read (~4 entries plus root reads each time). |
| V-9 | The gate's answer is a load-time constant of `PBSemanticWriteGate`, not a part of the schema. | Inside the schema value, as the inventory proposed: the gate does not depend on the model. |
| V-10 | The concept reader's cycle stack is a ScopedValue bound to an immutable Array, shared by the readers of a thread, as rc6's ContextVar is. | One stack per reader (today's scope), if Step 1 finds a case where rc6's shared scope answers differently and protoBaseST's tests pin the per-reader answer; then that answer is kept and recorded. |
| V-11 | T1 folds only the Atoms whose every writer is on the transaction's own call chain, as flat fields of `PBTxState`. An Atom with another writer is rethreaded or kept, and the commit says which. | Folding all eleven into a nested side value (two births per change), or keeping them (11 births per transaction against the principle). |
| V-12 | T17 looks the linked copy up by root name in the transaction's state, and compares `PBLink` by (transaction, root name). | Keeping identity comparison of copies, which needs the copy held in a shared cell. |
| V-13 | Phase 1's estimate is stated as −750 to −900, below the inventory's, with the reason (S14 is out of scope). Measured figures replace every estimate. | Repeating the inventory's figure. |
| V-14 | Decision rows take the prefix `V-`, in a new section 7 of `docs/decisions.md`. | Continuing P5- (this is not rc6 parity work). |
| V-15 | No release and no version change in this plan: internal changes go under `## Unreleased`. The maintainer decides the release after phase 3, or after phase 4. | Tagging a 0.7.x after each phase. |

## 12. Found while designing (not in scope)

- **S14**, `_writeOperation:publish:` and `_write:what:` (~290 entries per commit): the `{ #writing. Object new }`
  token and the handler and `ensure:` environments. It is the next waste candidate after phase 1. The token needs
  fresh identity, so it waits for a non-interned value (phase 4) or a counter.
- **Literal arrays on hot paths.** Each evaluation of `#(...)` costs one entry on protoST 0.19.3, and `Array
  includes:` one more. `PBTxState >> _setLog:...` evaluates `PBTxState states includes:` at every state birth.
  The tasks fix the literals on the paths they touch. A sweep of the rest belongs with protoST's D76 question
  (read-only literals), which would make the sweep unnecessary.
- **`PBSpaceRegistries >> verifiedAt:`** uses `detect:` with a capture and `key:matches:` per entry. It runs once
  per session after phase 2. Leave it unless phase 2's measurement shows it.
