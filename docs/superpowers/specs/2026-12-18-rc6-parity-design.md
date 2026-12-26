# protoBaseST at the functional level of proto_db 2.0.0rc6: design and documentation programme

- **Date:** 2026-12-18
- **Status:** APPROVED by the maintainer on 2026-12-18, with the instruction to implement every phase unattended, with tests and documentation updated at every step.
- **Scope in one line:** bring protoBaseST from `proto_db` `v2.0.0rc4` (format 4, protocol 14) to
  `proto_db` `v2.0.0rc6` (formats 5 to 8, protocol 17). This covers:
  - the runtime registry;
  - the precondition concurrency model;
  - the semantic layer with its evolution;
  - the agent operations.

  Alongside the code, it plans a complete documentation programme that teaches ontology concepts to
  readers who have never met them.
- **Why (maintainer, 2026-12-18):** to present protoBaseST to the FAST Smalltalk community as a
  **complete object database**, not as a storage-layer prototype.
- **Maintainer's rulings in the conversation of 2026-12-18 (binding):**
  - **R-P1, parity.** Byte parity for the core: everything written to disk or exchanged as records
    must be identical to `proto_db`'s and verified both ways. Behavioural parity for the rest:
    API-only features answer the same questions with the same results, in a Smalltalk spelling.
  - **R-P2, approach B ("read first, end to end").** protoBaseST first reads everything rc6 writes,
    up to the semantic layer, without writing it. Writes come after.
  - **R-P3, documentation.** A full documentation programme mixes usage tutorial and concept learning
    for people who do not know ontologies. It follows the proposal in section 7, which the
    maintainer accepted.
  - **R-P4, a database that lists a module with no Smalltalk code.** protoBaseST refuses to open
    it, as `proto_db`'s `Registry.build` does (`ProtoNotSupportedError`): behavioural parity, no
    deviation. protoBaseST ships Smalltalk versions of the modules the ERP and the kit use.
    The demonstration's extension from Smalltalk is made **as data**, so Python reads it back
    without code: a type declared in the database (D110) plus a proposal.
  - **R-P5, schedule.** There is no fixed date. The phases run in the strict order of section 6,
    and phase 3's acceptance is not cut.
- **Reference read:**
  - `ProtoBase` at `20bf8ef` (`v2.0.0rc6` plus one commit). `git diff --stat v2.0.0rc6 HEAD` touches
    only version strings, so **the normative tag is `v2.0.0rc6` (`3b81342`, 2026-12-13)**.
  - protoBaseST at `2315fa5` (`v0.4.1` plus seven docs commits).
  - protoST at `v0.17.6`.
  - The gap inventory behind this document was made on 2026-12-18 by reading both trees; section 2
    summarises it.
- **Not verified while writing:** nothing was built or run. The LOC figures are `wc -l` counts. Every
  statement marked *(inferred)* was not checked in source.

## Contents

1. Intent
2. Where protoBaseST stands: the gap
3. Goals, non-goals, anti-goals
4. Constraints
5. Approaches considered
6. The phases
7. The documentation programme
8. Conformance and verification
9. Versions and releases
10. Risks
11. What is left to the builder
12. Open questions for the maintainer

## 1. Intent

protoBaseST was shown at FAST (2026-12-03 and 2026-12-17) as a proposal prototype. It is the
storage layer of `proto_db`, ported to protoST: values, collections, transactions, cluster mode,
indexes, queries and vectors, all sharing one directory with Python byte for byte. Since then
`proto_db` moved two releases on:

- **rc5 (2026-11-26)** brought:
  - the precondition concurrency model (D73, root format 7);
  - the semantic catalog (format 6);
  - the first semantic layer.
- **rc6 (2026-12-13)** brought:
  - semantic evolution (format 8): statements, rules, migrations, attribution, unknown values;
  - relationship identity, valid time, entity types as data and lineage (D108 to D111).

The first commit any rc5 or later `proto_db` makes to a directory locks protoBaseST out. The
cross-language argument, the one that set protoBaseST apart, now holds only for databases nobody
has touched since rc4.

What FAST needs to see is an object database a Smalltalker would choose to use:

- the model of the business stored in the database as its source of truth;
- extension by modules;
- history and attribution of every change of meaning;
- the same database opened from Python and from Smalltalk with the same answers.

The point is not raw speed (see `docs/not-done.md` and [[feedback_protobase_not_a_panacea]]).
protoBaseST is presented "in the tradition GemStone opened", never as its successor.

## 2. Where protoBaseST stands: the gap

### 2.1 Formats

`proto_db` `storage/format.py` at rc6:

- `FORMAT_VERSION = 8`: the highest version it reads.
- `WRITE_FORMAT_VERSION = 4`: the floor.
- `FEATURE_VERSIONS = {parents: 5, registry: 5, catalog: 6, preconditions: 7, semantic_evolution: 8}`.
- `ROOT_WRITE_VERSION = 7`: every root it publishes is version 7 at least, one way.
- Segments carry the lowest version their records need.
- An rc6 semantic install writes format-8 `Module` records.
- Cluster: protocol 17, acceptor log format 3.

protoBaseST reads 2 to 4, writes 4, speaks protocol 14 and writes log format 2. It refuses version 5
and above with `PBNotSupportedError` (`src/protobase/framing.st`).

### 2.2 Inventory by area

| # | Area | proto_db source (LOC) | Since | protoBaseST today | Touches bytes |
|---|---|---|---|---|---|
| A1 | Formats 5 to 8, decoding: envelope `"p"`; aliases 22 to 23, 24 to 34, 35 and up; `@unknown`, `@novalue` | `storage/format.py` 484, `core/atom.py` 1469, `core/codec.py` 775, `values.py` 1057, `catalog/atoms.py` 953 | rc4 to rc6 | Refused | Yes |
| A2 | Precondition model (D73): units, intentions, delta validation by structural diff, escalation, `unique`, positional access, `after:` cursors; blind-write merge retired | `preconditions.py` 338, `collections/diff.py` 228, `collections/linking.py` 360, `purity.py` 100, `transactions.py` 5097 (part), every mutator | rc5 | A proposal only (`docs/proposals/2026-11-24-precondition-concurrency-model.md`) | Yes (root v7, protocol 16) |
| A3 | Runtime registry (D62): `DBObject` parents, C3, modules, `extends`, super sends, load order R253 to R257, `__currentModules`, `__catalog`, the `base` module | `registry.py` 1252, `resolution.py` 878, `modules/base.py` 223, `core/dbobject.py` 454 | rc4 | Refused; `registry.st` is the type-alias registry only | Yes |
| A4 | Semantic catalog (format 6): eleven record types, composition with provenance, canonical form, `__semanticCatalog` | `catalog/model.py` 746, `semantic/compose.py` 1239, `semantic/descriptors.py` 933 | rc5 | Not done | Yes |
| A5 | Semantic layer: `Field` … `Invariant` declarations, entity cells, the expression language with exact decimals and kinds, maintained aggregates, constraints, `describe` / `query` / `create` / `relate` / `unrelate` | `semantic/entities.py` 3080, `expressions.py` 1162, `constraints.py` 948, `session.py` 1262, `classes.py` 590, `store.py` 590, `kinds.py` 421, `verbalize.py` 132, `diagnostics.py` 508 | rc5, extended rc6 | Not done | Yes (entity data) |
| A6 | Semantic evolution (format 8). Records: statements and proposals (D74, D76), rule levels, audits and reports (D77, D99), notes (D82), unknown and no value (D83), attribution (D75). Migrations: declared, with read-time conversion (D78, D106). Model shape: ER/UML additions (D84), relationship identity (D108), valid time (D109), entity types as data (D110), lineage (D111). Queries: definition-change caveats (D105), `extent` queries (D79) | `semantic/statements.py` 1947, `migrations.py` 2498, `rules.py` 968, `notes.py` 110, parts of A5 | rc6 | Not done | Yes |
| A7 | Agent operations: `list_entities`, `describe`, `check_answerable`, `query`, `check_query`, `history`, `verified_queries`, `propose`, trust and caveats, withholding; MCP server; evaluator | `agent/` 3314 | rc5, rc6 | Not done | Only `propose` (statements) |
| A8 | Query operators cut by IQ3: `GroupBy`/`Agg`, `Join`, `Unnest`, `ValuesScan`; result cache; portable pager tokens | `query/plans.py` (about 220), `linq.py` 1189 (part), `query/cache.py` 631, `query/pager.py` 294 | 2.0 | Deferred | Tokens only |
| A9 | `RepeatedKeysDictionary` writes | `collections/dictionaries.py` (about 380) | 2.0 | Not a goal so far | Yes |
| A10 | IANA wall-clock conversion | `zoneinfo` use in codec, values, notation | 2.0 | Pinned key list only | No |
| A11 | `rebuilt()` of misfiled format-3 collections | `collections/base.py` | 2.0 | `validate` reports only | Repair |
| A12 | Cluster Phase D (peer fetch, tiered tier) and pipelined permits (DEPTH 1) | `cluster/coordinator.py` 4424 (part), `storage/tiered.py` 2500 | 2.0 | Not done | Protocol |
| A13 | Cloud storage (S3, GCS) | `storage/cloud.py` 970, `cache.py` 148 | 2.0 | Non-goal | Layout same |
| A14 | Stand-alone verifier and dump tool (registry and catalog included) | `tools/verify.py` 339, `tools/notation.py` 201 | 2.0, rc4, rc5 | Partial (`PBNotation`, `validate`) | No |

`proto_db` wrote a handoff for protoBaseST's read side:
`ProtoBase/docs/kit/semantic/protoBaseST-handoff.md`. Step 6 of the semantic demo goes alias by
alias for formats 6 to 8 and gives the declaration spelling `Customer class >> descriptors`. It is
an input to phases 2 and 3.

### 2.3 Not gaps

`proto_db` lacks these too: notify, TLS, a read-only barrier and symbol references (`@sym`). The
last was measured and deferred in rc4 (R153, Q7). "Perennial" in `proto_db` means perennial names in
migrations (D78) and "no uninstall" (NG2); there is no separate perennial-object subsystem.

## 3. Goals, non-goals, anti-goals

### 3.1 Goals

- **G1.** protoBaseST opens, reads and answers from any directory `proto_db` `v2.0.0rc6` writes,
  semantic installs included. Its answers equal Python's.
- **G2.** protoBaseST writes everything rc6 writes, byte for byte. `proto_db`'s verifier accepts its
  spaces, and the dumps of both are identical.
- **G3.** A Smalltalker declares a model in Smalltalk (`... class >> descriptors`), installs it,
  extends it with a module, evolves it, and asks it questions. The catalog is identical to the one
  the Python declaration produces.
- **G4.** The agent operations exist as a Smalltalk library that returns the same JSON-ready answers
  as `proto_db`'s.
- **G5.** The documentation in section 7 lets a reader who has never heard the word "ontology" use
  the model as the source of truth. Every example runs as a test.
- **G6.** The demonstration for FAST: one ERP database, written by Python, is opened, described,
  queried, extended and evolved from Smalltalk, and read back by Python. The extension is made as
  data (a type declared in the database and a proposal, R-P4), so Python needs no new code to read
  it.

### 3.2 Non-goals

Each non-goal comes with its reason.

- **hnsw search.** It stays refused: hnswlib is native and not deterministic (DV1, VQ1).
- **Evaluating Python callables.** This covers `Computed(lambda …)` and `PythonFilter`. They are
  described, never evaluated (R276, NG5). A Smalltalk module can carry its own Smalltalk computed
  values, which Python in turn describes and cannot evaluate.
- **Cross-language module code (NG5).** Each language has its own module version. Only what modules
  persist must match: the list, the catalog, the load order and the resolution.
- **Mixed clusters with `proto_db` nodes.** Both projects rule them out. Protocol 17 matters for an
  all-protoBaseST cluster and for the conformance vectors.
- **Python-only facilities:** Arrow and Parquet interop, `runtime/parallel` and FSM (protoST actors
  fill that role), the LLM agent experiment and its paid evaluation runs.
- **Speed.** It is measured and reported, never a goal (the existing performance sections apply).

### 3.3 Anti-goals: what would make this a failure even if it works

- **A copy of the Python API transliterated into Smalltalk.** The Smalltalk front end must read as
  Smalltalk, as the query front end does (`PBQuery`).
- **"Same bytes" claimed but not proven.** Every byte claim needs a vector or a round trip in a test.
  Otherwise the text says "not verified".
- **A semantic layer that is fast to show but silently accepts writes Python would refuse.** Under
  R-P1, a write path that enforces less than `proto_db` is worse than no write path. Until it is
  equal, protoBaseST refuses semantic writes.
- **Documentation that assumes the vocabulary.** If a reader needs to know what an ontology, a
  class or a role is before chapter 2, the documentation failed.
- **Technical or conceptual debt left as "can stay"** ([[feedback_protodb_no_conceptual_debt]]).
  Safety never depends on timing.

## 4. Constraints

- **protoST floor 0.17.x.** The builder declares a new floor when a phase needs one.
  - protoST already has `Decimal` (`lib/decimal.st`, used by `codec.st`).
  - JSON support is not established *(inferred)*: the agent operations need a JSON writer, and
    building one inside protoBaseST is acceptable.
  - Runtime class creation for D110 must be checked in protoST before phase 5.
- **protoCore is not changed.** Any need goes to the maintainer as a proposal
  ([[feedback_protocore_no_change_without_permission]]). A protoST or protoIO change is filed as an
  issue with a reproduction and waits for the maintainer.
- **`ProtoBase` is read only.** It is read through `git show` at `v2.0.0rc6`. The reference does not
  move during the work: a newer `proto_db` release is a new delta, specified separately (as
  `2026-11-15-rc4-delta.md` was).
- **Naming:** the product is `proto_db` ([[feedback_protobase_naming]]), never "ProtoDB". The
  framing is "in the tradition GemStone opened" ([[project_protobasest_gemstone_vision]]).
- **No mutable process-wide state in the Smalltalk layer** (spec 5.1 of the prototype design).
  Immutable values, actors for concurrency, and no `pthread`/native threads.
- **Documentation and code comments are in English.**
- **Audits run once, in each phase's final verification** ([[feedback_audits_once_in_final_phase]]).
  Each task runs its own tests.
- **Machine:** builds in parallel, profiling serial; deterministic soaks run in parallel, suites and
  timing audits serially.

## 5. Approaches considered

- **A. Bottom-up along the dependency chain:** formats, registry, preconditions, format 8, semantic
  read, semantic write, agent.
  - For: each layer is finished and verified before the next.
  - Against: the first thing a FAST reader can see ("ask the model") arrives after the heaviest work.
    The conceptual tutorial cannot run for months.
- **B. Read first, end to end (chosen, R-P2).** Decode formats 5 to 8, build the registry and the
  semantic layer read only, then the precondition model and writes, then semantic writes, then the
  agent operations.
  - Why it works: `proto_db`'s rules forbid writing a v7 root without the precondition model (R59);
    they do not forbid reading one.
  - The first milestone is the demonstration and runs the conceptual chapters early.
  - Cost: the write API is designed later, and some chapters stay "read only" for a while.
- **C. A native Smalltalk semantic layer first, bytes later.**
  - Rejected: it contradicts R-P1 for the core, and it would ship a model that cannot share a
    database with Python, which is the argument for FAST.

## 6. The phases

Each phase gets its own implementation plan (`docs/superpowers/plans/`), written when the previous
phase is done. Each ends in a release (section 9). Every phase writes its documentation drafts
first (section 7.6). The acceptance list of each phase is binding; how to reach it is the builder's.

### Phase 0: the documentation foundation (starts first, runs throughout)

Section 7 in full. This phase delivers:

- the concept guide;
- the glossary skeleton;
- chapters M0 to M2 drafted against the read API of phase 3, their samples marked *pending*;
- the learner-review protocol.

It needs no code.

### Phase 1: read formats 5 to 8

- **Decode:**
  - the envelope key `"p"` (parents);
  - aliases 22 and 23 (`ModuleList`, `Catalog`) and 24 to 34 (catalog types);
  - the format-8 aliases from 35 up;
  - the values `@unknown` and `@novalue`, with their place in the rank order (`values.py`);
  - the new fields of catalog records;
  - the root format marks 5 to 8;
  - acceptor log format 3.
- **Open v7 and v8 spaces read only:**
  - snapshots, history, roots and collections work;
  - `snapshot_at` by version `ref` text.
- **Writes and transactions:** every commit to a space at version 5 or above refuses with
  `PBNotSupportedError`. The text names the phase that lifts the refusal. Writes to version 4 spaces
  work as today.
- **Vectors:** vendor rc6's conformance vectors for every layer decoded here: `parents/`,
  `registry/`, `catalog/`, `attribution/`, `reports/`, `rules/`, `unknown/` and those rc6 adds.
- **Acceptance:**
  - All vendored vectors decode, none skipped. Any difference is on purpose and recorded in
    `deviations.md`.
  - `PBNotation` dumps every space of the **rc6 corpus** identically to `tools/notation.py`.
    The corpus is not every space the rc6 pytest suite writes. It is:
    - the spaces under `tests/conformance/vectors/` and `frozen/` at `v2.0.0rc6`;
    - the databases written by `docs/kit/semantic/`;
    - the databases written by the scripts of `examples/tutorial/` and `examples/tutorial/semantic/`,
      the ERP semantic tutorial's included.

    The corpus is generated by a script under `tests/interop/`, with a pinned rc6 Python
    environment. *(Builder check, settled by the designer.)*
  - A space at version 9 is refused with the format number in the text.

### Phase 2: the runtime registry, read side

- **Resolution:**
  - `DBObject` parents and C3 linearization;
  - attribute resolution through parents, with answers equal to `resolution.py`;
  - the module list and catalog roots;
  - the load order (R253 to R257);
  - the `base` module.
- **The Smalltalk module spelling:** how a Smalltalk program declares a registry module, its
  `extends`, and its super sends. The spelling is designed here (section 11) and reviewed with the
  maintainer before code.
- **Acceptance:**
  - Resolution vectors and the `registry/` vectors pass.
  - For every object of the corpus, every attribute read through parents equals Python's.
  - A Smalltalk declaration of the `base` module and of the tutorial's `erp_*` registry modules
    produces the same module records as Python's (compared as decoded data). Writing them waits for
    phase 5.
  - The same holds for the kit's `acme_sales` and `acme_delivery` modules (R-P4).
  - The catalog's `Module` records are phase-2 module records: a Smalltalk module's item equals
    `module_contributions` for the same registry, and stored items are read. This brings forward the
    declaration spelling (S1-D), the expression text form and static descriptor resolution
    (moved by the gate answers of 2026-12-19, decisions P2-9, P2-10).
  - The space binding, adopted lists, the mismatch error, `reloadRegistry:` and the fallback work on the
    read side (moved by the gate answers of 2026-12-19, decisions P2-9, P2-10).
  - A database listing a module with no Smalltalk version is refused with `PBNotSupportedError`.
    The text names the module, as Python's refusal does (R-P4).

### Phase 3: the semantic layer, read side (the FAST milestone)

- **The catalog:**
  - reading the eleven catalog types;
  - composition of the modules' contributions in load order, with provenance;
  - the **canonical form, byte for byte** (`vectors/catalog/canonical.msgpack`).
- **The data:**
  - entity data: cells `<type>#hex`, fields, `one` and `many` ends, bound references, entry records,
    maintained aggregates (read);
  - the expression language with exact decimals and kinds (D89);
  - `describe`, semantic queries (`group_by`, `order_by`, `limit`, `min`, `max`, `avg`, `/`, `in`,
    `is_missing`), `extent` queries (D79) and history.
- **The rc6 read rules:**
  - statements and definitions as of a version;
  - read-time migration conversion (D78; D106 is the audit when a migration is accepted);
  - notes, unknown and no value;
  - relationship identity, valid time `valid_at`;
  - lineage `~predecessors` / `~successors`;
  - definition-change caveats (D105).
- **Moved to phase 2** (moved by the gate answers of 2026-12-19, decisions P2-9, P2-10): the declaration spelling of the module records, the expression
  text form and static descriptor resolution. Evaluation, composition, the canonical form and the
  loading rule stay here.
- **Python computed values:** described, refused on evaluation with a text that names the language.
- **Records of types declared only in the database** (D110, `declare_type`, used by the semantic
  tutorial's chapter 12): read in phase 3 through one generic entity-record class that answers its
  fields from the catalog, with no image class behind it. Building a Smalltalk class per declared
  type is the write-side design of phase 5. Reading needs no protoST change. *(Builder check,
  settled by the designer.)*
- **The Smalltalk front end:** the generated accessors the handoff asks for (`order customer name`),
  plus a query spelling in the style of `PBQuery`.
- **Moved from phase 6** (moved by the gate answers of 2026-12-20, decision P3-29): the step-6 agent
  subset, that is the JSON reader, the agent `describe` with screening, verbalization, redaction and
  withholding, `list_entities` and catalog-mode `query`, as far as `proto_db/agent/step6.py` uses them.
  Every other agent operation stays in phase 6.
- **Acceptance:**
  - The handoff's step 6, extended to rc6: protoBaseST opens the database the Python demo wrote
    (`acme_sales`, `acme_delivery`, orders loaded) and the ERP semantic tutorial's databases.
  - It describes every entity, giving the same JSON as `describe`.
  - It answers every query of `docs/kit/semantic/queries.py` and every query the semantic tutorial
    prints, with Python's results, except a query recorded over writes its transaction has not
    committed: such a query is deferred to phase 5, listed call by call in `not-done.md` and pinned by
    count (measured 0 in the rc6 corpus) (moved by the gate answers of 2026-12-20, decision P3-31).
  - The expression vectors pass.
  - Chapters M0 to M6 (section 7) run.

### Phase 4: the precondition model and writes to v7 spaces

- Port D73 as the proposal describes it (`docs/proposals/2026-11-24-precondition-concurrency-model.md`,
  sections 3 and 5):
  - units, intentions reapplied at commit;
  - delta validation by structural diff of AVL and linked collections;
  - escalation above 1024 units;
  - indexes with no extractor under the root.
- **Retire** the blind-write merge and the intents mode, as `proto_db` did. Update every deviation
  and tutorial chapter that describes them (chapters 5 and 6 at least).
- **The rc5 API:**
  - `unique` equality indexes;
  - `keyAtPosition:` / `positionOf:`;
  - `keysAfter:` and root-name iteration after a name.
- **Root format 7 on publish:** one way, as in Python.
- **Cluster:** an all-protoBaseST cluster at protocol 16, then 17 (the rc6 additions), log format 3.
  The simulator families and the timer audit run again at the end of the phase.
- **Open question for the maintainer:** the proposal's section 8 lists them. They are answered when
  phase 4's plan is written, not now (section 12).
  *Note (2026-12-23): answered by decisions P4-1 to P4-7 (`docs/decisions.md`, section 6).*
- **Acceptance:**
  - The cross-runtime scenarios R1 to R70 (proposal section 7) pass with both roles.
  - Spaces written by each side pass the other's verifier with identical dumps.
  - The 27 existing concurrent scenarios are re-recorded against rc6 and pass.
    *Note (2026-12-23): these are today's 31 cases of `tests/interop/concurrency_cases.json`; all 31 are re-recorded (decision P4-9).*
  - The cluster soak and the audit pass.

### Phase 5: the registry and the semantic layer, write side

- **Moved to phase 2** (moved by the gate answers of 2026-12-19, decisions P2-9, P2-10): the space binding, adopted lists, the mismatch error,
  `reloadRegistry:` and the fallback. Installs' adoption (`committing`, `committed`, `rebind`) stays here.
- **Installing modules:**
  - add-if-absent merges of `__currentModules` and `__catalog`;
  - the semantic catalog root;
  - preconditions on catalog roots.
- **Session writes:** `create`, `relate`, `unrelate`, field writes, with every structural constraint
  and invariant Python enforces at commit.
- **Rules and reports:** rule levels, audits and commit reports.
- **Statements:** proposals, acceptance and definitions, with attribution on commits.
- **Migrations:** declared migrations and perennial names.
- **Time and identity:** valid time, relationship identity and lineage.
- **Entity types as data (D110):** declaring a type in the database from Smalltalk is required. It
  is how the G6 extension is made (R-P4). The type needs a Smalltalk design, not a translation of
  Python class synthesis. The design is written and reviewed with the maintainer at the start of the phase.
  *Note (2026-12-26):* the design is
  [`2026-12-27-phase5-d110-entity-types-as-data-design.md`](2026-12-27-phase5-d110-entity-types-as-data-design.md).
- **The refusal:** until a write path enforces everything Python enforces for that write, it refuses
  (anti-goal 3).
- **Acceptance:**
  - Every rc6 semantic test that writes is ported or listed as not applicable with a reason, using a
    checklist like `queries_checklist.tsv` with 0 deferred.
  - Every database written by Smalltalk opens in Python with identical answers and passes its
    verifier.
  - The queries over uncommitted writes deferred from phase 3 are answered with Python's results
    (moved by the gate answers of 2026-12-20, decision P3-31).
  - The G6 demonstration runs end to end.
  - Chapters M7 to M12 run.
    *Note (2026-12-26, phase-5 ruling P5-11):* read as M7 to M10 and M12; M11 runs in phase 6 (the 7.4 table
    and the acceptance of phase 6).

### Phase 6: the agent operations

- **Moved to phase 3** (moved by the gate answers of 2026-12-20, decision P3-29): the step-6 subset,
  that is the JSON reader, the agent `describe`, `list_entities` and catalog-mode `query`. The other
  operations stay here.
- The operations of A7 as a Smalltalk library returning JSON-ready values (`Dictionary`, `Array`,
  strings, numbers), with trust, caveats, withholding of personal and secret fields, raw and
  read-only modes, and `propose` writing statements.
- A JSON writer that produces the same text as Python's `json.dumps` for these values, or a stated
  comparison of decoded JSON. The choice is the builder's, stated in the plan.
- **The MCP server over stdio is optional:** done if protoST's stdio supports a JSON-RPC loop without
  new primitives, otherwise listed in `not-done.md`.
- **Acceptance:**
  - Each operation answers the `proto_db` agent tests' inputs with equal decoded JSON.
  - Chapter M11 runs.

### Phase 7: the remaining parity items (after phase 6, each optional on its own)

In the order the builder judges, each as a small plan:

- **In scope, with this parity in mind:**
  - **A8** operators `GroupBy`/`Agg`, `Join`, `Unnest`, `ValuesScan`: behaviour.
  - **A9** `RepeatedKeysDictionary` writes: bytes.
  - **A10** IANA wall-clock conversion: behaviour; it needs a tz database in protoST, which is a
    request to the maintainer.
  - **A11** `rebuilt()`.
  - **A14** a verifier command.
- **Respecify first:** the A8 result cache and portable pager tokens. The token digest is BLAKE2b of
  Python `repr()`, which cannot be matched safely. Proposal IQ7 (a canonical encoding) goes to
  `proto_db` first.
- **Out of this programme, kept in `not-done.md`:**
  - **A12** Phase D and pipelined permits;
  - **A13** cloud storage (HTTP, SigV4 and GCS authentication in protoST: new work, not a port).

## 7. The documentation programme

### 7.1 Readers

- **Primary:** a Smalltalker from the FAST community, fluent in classes, instances, messages and
  image-based development, who has never studied ontologies, conceptual modelling or the semantic
  web. They know GemStone or Soil, or neither.
- **Secondary:** a programmer who knows neither Smalltalk nor ontologies and comes from the Python
  side or from the course (ITBA, [[project_protobase_course_material]]).
- **Not assumed:** RDF, OWL, description logic, UML, ER diagrams. When the documentation uses an idea
  from them, it introduces the idea in plain words first and names the term after.

### 7.2 What the documentation teaches

The model is the source of truth ([[feedback_tutorials_teach_model_as_source_of_truth]]).

- The truth about a business lives in copies (code, reports, prompts, people) that drift.
  `proto_db`'s answer is to keep it in one place, in the database, next to the data.
- The habit trained throughout: **to answer a question about the business, ask the model first.**
- **Model-first** ([[feedback_protodb_positioning_model_first]]): the data is derived from the
  ontology. An ontology kept over a legacy system of record is possible, stated as secondary.
- **What the model is not authoritative for,** said honestly in chapter M0 and wherever it applies.

### 7.3 The pitfall for Smalltalkers, addressed head on

A Smalltalker hears "entity type" and thinks "class". The documentation separates the two early, in
chapter M2:

- An entity type is **data in the database**. It is described, versioned, attributed, and readable
  by Python and by an agent.
- A Smalltalk class is code in one image.
- protoBaseST links the two (the declaration spelling, the generated accessors, D110's types as
  data). They are not the same thing, and the documentation shows where confusing them goes wrong.

Modules and C3 meet the Smalltalker's knowledge of inheritance in the same way:

- what is familiar (super sends, method lookup);
- what is different (Odoo-style extension of someone else's type by a module, deterministic load
  order, extension stored in the database).

### 7.4 The structure

- **Concept guide:** `docs/concepts/`, short, read before or alongside the tutorial.
  - The ideas without code, with diagrams: copies and drift; things, kinds and facts; relations and
    roles; rules and how strongly they hold; meaning that changes over time; one truth, many
    consumers.
  - It ends with the map from each idea to the chapter that makes it run.
- **The model tutorial:** a new track, `docs/tutorial/model/`, which becomes the entry point of the
  tutorial README. Each chapter's concept is introduced through a problem before its name; the
  phase in brackets is the one that makes the chapter run.

| # | Chapter | Concept learned | Runs from |
|---|---|---|---|
| M0 | Why a model | Truth kept in copies; drift; source of truth; what the model is not | Phase 3 |
| M1 | Ask the model | Open the ERP database Python wrote, ask what a business term means, where it comes from, who uses it, before any vocabulary. The reader leaves able to open a database and ask `describe` and one query, knowing the definition lives in the database | Phase 3 |
| M2 | Things and kinds | Entities, attributes, values vs entities, identity; entity type vs Smalltalk class | Phase 3 |
| M3 | Relations and roles | Relations in both directions, roles, cardinality, relationships with identity | Phase 3 |
| M4 | What is computed | Computed values and maintained aggregates; why Python's lambdas are described and not run | Phase 3 |
| M5 | Asking well | The query language, `check_answerable`-style questions, unknown vs no value | Phase 3 |
| M6 | History | Versions, as-of reads, statements and definitions as of a version | Phase 3 |
| M7 | Declaring a model in Smalltalk | The declaration spelling, installing, the catalog it produces, the same model from Python | Phase 5 |
| M8 | Modules and extension | Registry modules, extending another module's type, C3, load order, compared with Smalltalk inheritance | Phase 5 |
| M9 | Rules and how strongly | Constraints, invariants, rule levels, audits and reports | Phase 5 |
| M10 | Meaning that changes | Proposals, attribution, migrations, perennial names, caveats on answers | Phase 5 |
| M11 | One truth, many consumers | Agent operations, reports and programs reading the same model | Phase 6 |
| M12 | Time and identity | Valid time, identity across periods, lineage, entity types as data | Phase 5 |
| M13 | Capstone | One definition changes; Python, Smalltalk, the agent operations and a report all follow it | Phase 6 |

- **The storage tutorial (chapters 1 to 20):** it remains the track for storage, concurrency,
  cluster and queries. Phase 4 rewrites chapters 5 and 6 for the precondition model, and the README
  says which track to read first.
- **Glossary:** `docs/tutorial/model/glossary.md`.
  - Columns: every term, its plain definition, the chapter that teaches it, and a **Smalltalk
    analogue or "no analogue"**.
  - It is built from phase 0 and grows with every chapter.
- **Reference:** `docs/reference.md` gains the registry, the semantic API and the agent operations,
  in the existing format.
- **FAST material:** the demonstration of G6 as a script in `examples/model/`, usable as is in a talk.
  A new deck is not part of this programme.

### 7.5 Every chapter follows the same pattern

The maintainer accepted it on 2026-12-18; it is the pattern of `proto_db`'s semantic tutorial,
adapted to these readers.

1. **The problem, then the concept.** A concrete situation in the ERP where the truth is in two
   places and they disagree. Then the idea that solves it, in plain words. Then its name.
2. **Examples, all runnable:** one simple, one realistic, one at an edge. Each is a program under
   `examples/model/`, self-checking (it asserts what it prints), run by `tests/run_tests.sh`. Its
   quoted code is checked by `tests/docs/tutorial_chapters_sync.sh`.
3. **Ask the model:** the question a person or an agent answers from the model, and the answer.
4. **The copy that drifts:** the tempting way of keeping this truth outside the model, what goes
   wrong, and how the model prevents it.
5. **Where Python sees the same thing:** the same database or definition from `proto_db`, briefly,
   so the reader sees one database and two languages.
6. **Exercises with worked solutions.**
7. **What this does not do:** the limits, honestly, with links to `not-done.md`.

The running example is the ERP of `examples/erp` and of `proto_db`'s tutorial (users, groups,
persons, opportunities, quotes), so one database serves both languages. Chapter M1 starts from a
database Python wrote, with nothing declared by the reader.

### 7.6 When documentation is written

Concepts come before code ([[feedback_tutorials_early_key]]).

- Phase 0 writes the concept guide, the glossary skeleton and drafts of M0 to M2 before phase 1
  starts.
- Each later phase first writes its chapters' drafts against the API its plan approves. Samples are
  marked *pending* until the code makes them run.
- Drafts are shown to the maintainer as soon as they exist.
- The tutorials live in the repository, linked from `README.md`. A Claude page is at most an
  optional reading copy.

### 7.7 Learner review

Fresh-reader reviews are done by subagents playing the two readers of 7.1.

- They review M0 to M2 at the end of phase 0 and every chapter at the end of its phase.
- Each review reports what the reader could not follow, where they had to know a term before it was
  taught, and what they could do at the end.
- A finding is fixed or answered in the text before the phase's release.
- The acceptance of G5: both personas can explain from M1 alone what "the definition lives in the
  database" means and why it matters.

## 8. Conformance and verification

The methods are those of 0.3.0 and 0.4.0, extended:

- **Vectors:** `proto_db`'s conformance vectors at `v2.0.0rc6`, vendored with their manifest, none
  skipped. Differences on purpose are recorded in `deviations.md`.
- **Round trips both ways:**
  - spaces written by Python are dumped identically by protoBaseST;
  - spaces written by protoBaseST pass `proto_db`'s verifier with an identical dump;
  - the catalog canonical form is compared byte for byte.
- **Recorded answers:** `describe` JSON, semantic queries, history and agent operations are recorded
  from Python at `v2.0.0rc6` and compared as decoded data.
- **Ported test checklists:**
  - one TSV per area (registry, semantic, statements, migrations, agent), like
    `tests/unit/queries_checklist.tsv`;
  - every `proto_db` test is ported or marked not applicable with a reason;
  - 0 deferred at a phase's release.
- **Cross-runtime concurrency:** the precondition scenarios R1 to R70 with both roles, and the
  existing scenarios re-recorded.
- **Cluster:** the simulator families and the timer audit run again in phase 4's final verification.
- **Performance:** self-reporting benchmarks that print the work done, compared with `proto_db`, and
  reported as indicative ([[feedback_benchmarks_must_self_report]]). No speed goal.

## 9. Versions and releases

Proposed, my call:

| Release | Content |
|---|---|
| 0.5.0 | Phases 1 to 3: reads every rc6 database, semantic layer read only. The FAST milestone. |
| 0.6.0 | Phase 4: precondition model, writes to v7 spaces. |
| 0.7.0 | Phase 5: semantic writes. |
| 0.8.0 | Phase 6: agent operations. |
| 0.8.x / 0.9.0 | Phase 7 items, as they land. |

Each release has its CHANGELOG, `not-done.md` and `deviations.md` updated, the tutorial README
updated, and the protoST floor stated.

## 10. Risks

- **The reference moves.** `proto_db` changed formats twice in a month. Mitigation: the reference is
  pinned at `v2.0.0rc6`. A newer release is a separate delta, assessed when it ships; the work is
  never re-based mid-phase.
- **Size.** Phases 3 and 5 port about 18,000 lines of Python semantics. The precondition model
  rewrites every mutator. Mitigation: each phase is its own plan and release, and phase 3 alone
  delivers the demonstration.
- **Decimal and expression semantics.** These must equal Python's `Decimal` in division, rounding,
  underflow refusals and kinds (D89). Mitigation: the expression vectors plus seeded property tests
  against recorded Python results *(the mismatch risk is inferred)*.
- **D110 in Smalltalk.** Building classes from catalog data at run time may need protoST support.
  Mitigation: check protoST before phase 5. A protoST change goes to the maintainer as a request.
- **Documentation outruns the code.** Drafts written against an approved API can drift if the API
  changes. Mitigation: samples marked pending until they run, and the sync check.

## 11. What is left to the builder

- **Class, file and package layout,** following the existing `src/protobase/` organisation.
- **The Smalltalk spelling** of registry modules (phase 2), of semantic queries (phase 3) and of D110
  (phase 5). Each is designed in the phase's plan and reviewed with the maintainer before code.
- **The split of each phase into tasks,** their order inside the phase, and which tests come first.
- **Phase 6:** whether the JSON comparison is textual or decoded (stated in the plan).
- **Phase 7:** the order of the items.
- **The interop harness during phases 1 to 3:** `tests/interop/setup_venv.sh` stays at rc4 for
  write round trips until 0.6.0. A second environment, pinned at rc6, serves the read corpus.
  The 0.5.0 release notes say that writing to a database rc5 or later Python has committed to waits
  for 0.6.0. *(Builder check, settled by the designer.)*
- **Whether read-only access to v7 spaces is exposed** as an explicit open mode or as a refusal at
  commit, with the refusal text in either case.

## 12. Open questions for the maintainer

Answered on 2026-12-18:
- a database that lists a module with no Smalltalk code (R-P4);
- the schedule (R-P5).

None of the remaining questions blocks approval. Each is asked when the plan of its phase is written:

- **Phase 4:** the open questions of the precondition proposal, its section 8.
- **Phase 5:** the D110 Smalltalk design.
- **Phase 7:** whether IQ7 (a canonical digest for tokens and the cache key) is proposed to
  `proto_db`.
