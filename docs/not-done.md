# What is not done

The text for the "what is not done" slide, and its detail. protoBaseST is a proposal prototype.
It is shown to start a discussion and to collect criticism, so the list of what it does not do is
as important as the list of what it does. Everything here is either a stated non-goal of the
design (spec section 2) or a cut made while building, with its reason.

## The slide

- Not a product, not production ready, and not fast.
- 0.6.0, the current release, is phases 1 to 4 of the
  [rc6 parity programme](superpowers/specs/2026-12-18-rc6-parity-design.md): it reads rc6 databases, the semantic
  layer read only (0.5.0, phases 1 to 3), and has the precondition model and writes to format-7 spaces (phase 4).
  Phase 5, the semantic writes, is in this source tree and not yet released (planned as 0.7.0). Not done: phase 6,
  the agent operations beyond the read side (0.8.0); and the phase-7 items (0.8.x or 0.9.0, as they land). The
  release numbers after 0.6.0 are plans.
- What is shown: one directory, opened by Python and by protoST, gives the same answers in the
  scenarios tested (below). Nothing outside those scenarios is claimed.
- Cluster mode (0.2.0) runs over **one shared directory** only: no tiered storage
  (Phase D), no pipelined permits (DEPTH 1), no mixed clusters with `proto_db` nodes (a
  non-goal), no TLS (frames are plaintext; an optional HMAC authenticates them), no read-only
  barrier, no notify. A three-member cluster commits about half as many small transactions per
  second as one standalone process on disjoint roots, and a third as many on one hot key ([deviations.md](deviations.md#cluster-mode-commits-per-second)).
- No cloud or tiered storage, no durability mode other than `fsync`, no Windows.
- Vector search (0.4.0, [chapter 20](tutorial/20-vector-search.md)) searches `'exact'` and
  `'ivf_flat'` indexes; an `'hnsw'` index is maintained but **its search is refused** (DV1: the
  graph is hnswlib's, native and not deterministic). No derived-structure cache (DV4). IVF centroids
  equal `proto_db`'s only for its pure-Python training on the same C library (DV3). Since Task 8 an IVF
  retrain runs inside the transaction that changes the collection, before its commit, so a
  cluster's lease no longer bounds it (re-measured in phase 4, Task 14).
  protoBaseST refuses to load on a protoST below its floor, 0.19.0 with protoIO 0.8.0 (`PBNotSupportedError`; `src/protobase/floor.st`). A collection holding an index of a kind protoBaseST does not know
  stays read only.
  Equality and range indexes are maintained by every write onto an indexed collection, queried through `PBQuery` and a cost-based planner, and paged in process (0.3.0;
  [chapters 17-19](tutorial/17-indexes.md), [queries.md](queries.md)).
- The model layer (semantic catalog, `describe`, model queries, statements) is read (phase 3, protoBaseST 0.5.0)
  and written (phase 5, unreleased); of the agent operations only the read side is done. The programs of the model
  track's chapters M0 to M10 and M12 run: those of M0 to M6 and most of M8 against databases `proto_db` 2.0.0rc6
  writes (`examples/model/run_with_erp_database.sh` and `run_with_modules_database.sh`, which need the rc6 venv),
  and those of M7, M9, M10, M12 and M8's install section against databases they write themselves, without Python;
  see [the rc6 parity design](superpowers/specs/2026-12-18-rc6-parity-design.md).
  Its expression text form is read (phase 2, Task 9b, brought forward by decision P2-9): a text parses
  into its tree, a tree is checked and its dependencies and invariant name computed, as `proto_db` does
  (`PBExpressionText`, `PBInvariant nameOf:`); evaluation, `to_planner(tree)` and composition came with phase 3
  (Tasks 7, 14a and 8).
  Since phase 3 (0.5.0) the statements of a version are read, put in force, viewed and composed over a code model
  (`PBStatements`, Task 9); they are written since phase 5, Task 13 (propose, accept, replace, retract, withdraw and
  the acceptance policy, decision P5-39; the rule kinds and `verified_query` with Task 12, `data_type` with
  Task 14, `migration` and `data_extension` with Task 15); the loading rule that checks a stored composition against its statements came with
  Task 11.
  Migrations are read: a record converts to the shape its migrations declare when it is read, and describe's
  migrations are answered (`PBMigrations`, Task 10); an entity version is read through them (the converted record, an
  alias read, the refusal of a retired name, `PBEntityReader`, Task 12a); the other session reads that use them
  (a query, the front end) came with Tasks 14a and 19 (the rc6 tests that assert them are routed there in the plan and in
  `tests/unit/migrations_checklist.tsv`), and a conversion that runs while a commit holds the space root (rc6's
  `test_a_conversion_never_runs_with_the_space_root_held`) came with the write path (phase 5,
  `tests/unit/migrations_write.st`). Of the entity reads
  rc6's own tests make (`tests/interop/py_rc6_entity_reads.py`), 65 are compared: 36 field reads, the two role reads
  that answer a version included (Task 12b), and 29 role reads; one is left out of that comparison (a transaction
  reading its own note before commit answers otherwise than its snapshot), counted in its output.
  Semantic queries are answered, aggregates and grouping included (Tasks 14a and 14b): of the queries,
  `check_query` and `to_planner` calls rc6's own tests make, 89 are compared, plans and terms included, and one
  reads writes its transaction has not committed, counted in the recording's output (the corpus's calls over
  uncommitted writes are replayed over transactions since phase 5, below); the 61 aggregate
  and grouped queries of Task 14b's rc6 tests are compared whole, diagnostics included. Refusals before reading,
  diagnostics, rule and definition caveats and `since` are answered (Task 15, P3-25): of the 131 query and
  diagnose calls rc6's tests of them make, all are compared but 3 over a computed attribute defined in Python
  (P3-4), whose definition caveats are compared instead, counted in `tests/unit/semantic_query_checks.st`; the
  tests that call `operations.query` or `check_query` through the agent surface belong to Task 18. The step-6 agent
  subset (Task 18, P3-29, P3-35: `PBAgentRead` `describe:`, `listEntities:`, catalog-mode `query:` and
  `checkQuery:`, `verifiedQueries:`) answers the 1063 calls rc6's tests of it make (their catalog-mode agent calls
  and the session calls they compare them with), all compared whole (`tests/unit/agent_replay.st`); the fail-closed
  paths (a mistyped member, a damaged sensitivity, a code difference, a corrupt store), the evaluator's operand
  descriptions, the audits' caveat screening, the `rel` fixture's describe and verbalization and the two
  `entities.query_stored` rows (P3-43) are compared over stores rc6 builds (`tests/unit/agent_fail_closed.st`); and
  the demo's step 6 equals rc6's (`tests/interop/rc6_step6.sh`, the 11 cross-language tests). Every call of another
  agent function a test makes is a counted hold-out named in `agent_replay.st`'s HOLDOUTS, never silent. Not done,
  40 checklist rows, each `deferred phase-6` naming its missing assertion: raw mode and the experiment's baseline
  (32 tests whose catalog-mode calls are compared, one with raw-mode calls only); the raw-mode halves of the
  mistyped-member and corrupt-store tests, the raw-mode and 'no code' halves of the damaged-sensitivity test, and
  the `check_answerable` call of the code-difference test (4 tests whose catalog-mode calls are compared in
  `agent_fail_closed.st`; the operator's log `proto_db.agent` they also assert is the permanent deviation P3-35
  (4)); `operations.history` (1 test); and two tests that plant a failure in rc6's `evaluate` by monkeypatching a Python
  function, a storage failure's `OSError` and a lookup failure's `KeyError`: the boundary withholds such a failure's
  message as rc6 does since P3-49 (`tests/unit/agent_boundary.st`), and the plant and the raw-mode halves are
  phase 6's. Of the corpus's
  229 queries, every one is replayed and compared whole
  (`rc6_semantic_replay.sh --kind query`). The full corpus replay (Task 16, P3-26) compares every recorded call of
  every kind over the 73 spaces: 2576 of 2576 replayed and equal (gate answer Q4, Task 17, P3-30: the 62
  records over the databases that list `library_model` or `erp_priced` are replayed through Smalltalk test
  fixtures; phase 5, Task 17, P5-44: the 132 calls of the pending group, 73 of them over uncommitted writes, are
  replayed over protoBaseST transactions), and both held-out lists are empty ([gate Q4](#held-out-for-gate-q4), [calls over uncommitted writes](#calls-over-uncommitted-writes-held-out)).
- No writes to `RepeatedKeysDictionary`.
- No IANA time zones: no wall-clock conversion; a fixed pinned list of zone keys.
- The runtime registry is read (phase 2) and installed from Smalltalk (phase 5): a database's module list, its
  registry, the resolution of records through it, the space binding with `reloadRegistry:`, `installModule:` and
  the space's adoption of the list of its own install. No symbol kind (`@sym`).
- No portable pager tokens, no `resumePager:`, no residency (snapshot references as bytes exist): a
  pager lives in one process ([chapter 19](tutorial/19-ordered-reads-and-pages.md)). No query
  result cache, no `GroupBy` / `Agg`, `Join`, `Unnest` or `ValuesScan`, no computed values,
  `startswith` / `endswith` or field-to-field terms (a block predicate does that job). Deferred by
  ruling IQ3; see [the cuts](#the-cuts).
- No `rebuilt()` of misfiled format-3 collections: `validate` reports them (`PBMisfiledError`),
  nothing repairs them (deferred, spec 3.2).
- No frozen instances: immutability is a convention, checked by a test, not enforced at run time.
- No business rules in the core: no constraints, schema checks or `ondelete` rules. Application
  classes keep them (the Odoo lesson).

## What was tested, and what was not

Tested, with the `proto_db` at `v2.0.0rc2` reference (re-run at `v2.0.0rc4`, at format 4, on the
cluster branch, and at `v2.0.0rc6` in phase 4: the round trip and the 31 cases):

- the conformance vectors of the tag, for every layer protoBaseST implements (no vector is skipped;
  three differences are on purpose, see [deviations.md](deviations.md));
- both directions of the round trip: spaces written by `proto_db` are dumped identically by
  protoBaseST, and spaces written by protoBaseST pass `proto_db`'s verifier with an identical dump,
  including values at the integer boundaries, the boxing threshold by code points, and nesting at
  1022 and 1023 containers;
- tree shapes: 1000 seeded list operations, a larger dictionary replay, and multi-entry hash
  buckets are compared with `proto_db` node by node, byte for byte;
- concurrent commits from both languages in 31 cases, each run with both roles, plus the same
  table driven by two protoST actors, with `proto_db`'s recorded outcomes (re-recorded against
  `v2.0.0rc6` in phase 4);
- the precondition model (0.6.0), against `proto_db` `v2.0.0rc6`: its 96 concurrency scenarios across
  runtimes, Python A with protoBaseST B and the reverse, on spaces rc6 builds, checked with rc6's own notation:
  186 crossed runs (92 and 94 per role), the six roles where protoBaseST would write a RepeatedKeysDictionary
  excluded (P4-10), every one of the 14 unit classes exercised (`tests/interop/concurrency_scenarios_crossed_*.sh`,
  P4-93);
- crash states a writer can leave on disk, read by both languages, and the root lock excluded in
  both directions;
- the ERP demo, a clean-clone run included;
- indexed queries (0.3.0), against `proto_db` `v2.0.0rc4`: the plans of 314 recorded queries,
  node for node and cost for cost, with 0 near ties; index trees node by node, byte for byte; the
  index contract over 200 seeds and the planned-equals-scan property over 5000 seeds (250,000
  queries over every collection kind, saved, reloaded and read by concurrent actors); `proto_db`'s
  query, index and planner tests, 301 in all: 202 ported, 99 not applicable, 0 deferred
  (`tests/unit/queries_checklist.tsv`);
- vector indexes and vector search (0.4.0), against `proto_db` `v2.0.0rc4`: 4021 vector-math cases
  bit for bit (fsum, scores, Python's `float()`, the Mersenne Twister, `random.sample`, k-means, on
  both kernels); index trees node by node and refusal texts byte for byte (101 indexes, every
  training of five growth histories); every collection mutator node for node (and, until Task 8, every merge); spaces
  handed both ways with `proto_db` in its numpy mode; 101 vector cases among the 415 recorded
  queries, 0 near ties; the index contract for eight vector registrations; tie order with injected
  oids; and the queries checklist, now 354 test functions: 284 ported, 70 not applicable, 0
  deferred.

Not tested, or not proven:

- **Anything outside those scenarios.** No fuzzing of the codec against `proto_db` beyond the
  vectors, the seeded sequences and a few dozen hand-picked edge values.
- **Other `proto_db` releases.** The reference is `proto_db` `v2.0.0rc6`, at its protocol 17 for the
  cluster. Other releases are not tested as writing partners: `v2.0.0rc4` and earlier refuse the version-7
  roots protoBaseST publishes. protoBaseST writes version-7 roots
  over format-4 segments (version 8 roots and segments of version 5 to 8 when a record of those formats is
  written, phase 5 Task 5), standalone and in a cluster (`tests/unit/root_format7.st`; the legacy rc4 reads
  keep `env_rc4.sh`, decision P4-92). A directory is shared for writing with rc6, the semantic
  layer's writes included (phase 5; the crossed tests of the write cases, below). A protoBaseST node and an rc6 node read each other's messages
  (`tests/interop/protocol_refusal_both_ways.sh`); a mixed cluster stays a non-goal, untested across
  implementations. The model was first proposed in
  [proposals/2026-11-24-precondition-concurrency-model.md](proposals/2026-11-24-precondition-concurrency-model.md).
- **The semantic history verifier, and a seeded experiment over seventeen families of enabled writes** (phase 5, Task 18;
  decision P5-45). The 22 rows of rc6's `test_semantic_history_verifier.py` pass
  (`tests/unit/semantic_history_verifier.st`). rc6's own verifier and reconciliation accept the histories protoBaseST
  writes, with identical dumps (`tests/interop/semantic_history_crossed.sh`). The history verifier is tested only
  against defects planted in the stored data by raw writes, never against an engine defect. Thirty-four seeded
  concurrent histories, two for each of seventeen families of enabled writes, run in three modes: the group mode, the
  group mode with a stale pre-pass (each round's delta validation meets the conflicts) and the cluster mode.
  Four enabled writes have no concurrent history: supersede, unrelate, a module install and setCatalogObject. A rule
  exception accepted against an audit of its rule is no history family either (fix wave, ledger line 308): rc6
  commits both in either order, so an audit that commits after the accept reports no exemption; the history is
  serializable with the audit first but not in commit order, the only order the serial model judges. The two
  orders are crossed cases instead, step by step against rc6 in the three modes (`rules_commit_orders.st`). A rule
  level cannot be structural in rc6 (ledger line 311: `proto_db/semantic/statements.py:287-290`, and
  `catalog/model.py:55` lists described, warned and audited), so rule_level_write keeps a described one; the
  strictest level, audited, against a concurrent update in both commit orders is crossed in the same file (the
  level committed first conflicts the update, as the described one does; the update committed first lets both
  commit).
  Each
  history is judged three ways: step by step against rc6, against its serial history in commit order, and through
  rc6's run of that serial history (`semantic_history_{group,stale,cluster}_{1,2,3}.st`). The plants
  `{#unrecorded. #cell}`, `{#unrecorded. #root}` and `{#deltaBlind. #cell}` turn the first two judgments red
  (`semantic_history_plants.st`). Not tested: longer or free-running schedules over these families (each history has
  two to five transactions, ordered by its steps); the standalone mode of the families (their single-writer
  outcomes are the earlier tasks' cases); and the plant `{#lostIntentions}`, which no semantic history reaches,
  because no semantic write reapplies a linked-collection intention here (`serializability_plants.st` keeps it).
  The credit experiment's timings support no performance claim.
- **The seeded semantic write cases in the cluster mode** (phase 5, Tasks 11 to 16; fix wave, ledger lines 205 and
  254; done in the closing round). The cases that start from a space rc6 wrote (`earlier`, `seed_steps`, `erp`: 9
  in Task 11, 2 in Task 12, 2 in Task 13, 14 in Task 15, 27 in Task 16) and Task 16's case over a file space it
  closes and opens again (`file`) now run under cluster commits too: the cluster converts the directory rc6 wrote
  (the first lease re-commits its root as the first cluster root), and the file case stops the whole cluster and
  starts it again (`seeded_modes_cluster.st`, `seeded_modes_cluster_erp_1.st`, `seeded_modes_cluster_erp_2.st`;
  every step compared with rc6's). The four seeded or file cases of the refusal audit
  (`tests/fixtures/refusal_audit_cases.json`, Task 19) run only in the crossed refusal run, standalone, as every
  case of that file does.
- **Formats 5 to 8 and the runtime registry** (`proto_db` 2.0.0rc4 to rc6, D62): protoBaseST reads rc6 spaces
  (segments and roots of versions 2 to 8; version 9 is refused) and writes segments under version-7 roots or above
  (phase 4 Task 17; in a cluster too since Task 19). Since phase 5 (Task 5) the 18 types of aliases 22 to 39
  (`PBModuleList`, `PBCatalogEntity` ...), records with parents and record attributes holding `UNKNOWN` or
  `NO_VALUE` are built and written too, byte for byte as rc6 writes them, each segment at the version of its first
  record (R151; decision P5-26); a commit's attribution is written since Task 6 (decision P5-27), module installs,
  the catalog objects and their updates since Task 7 (decision P5-28: `installModule:`, `setCatalogObject:to:`, the
  add-if-absent merges of the registry roots and the space's adoption of a committed list), and what writes the
  semantic catalog an install writes since Task 8 (decision P5-30: the `__semanticCatalog` root composed at the call,
  rc6's install checks, the merge under the root), and the later tasks of phase 5 write the rest as the semantic layer does (statements, data extensions, and the
  audit parts of an install that evaluate keys, invariants or identity over stored records). `PBResolution` keeps
  no linearization cache and no per-name position cache (`proto_db` caches linearizations per context and positions
  per linearization entry, `resolution.py` spec section 9; decision P2-17): each lookup past the own attributes
  computes its linearization and walks it again; a performance matter, not an answer. `proto_db`'s Python-members
  check (`resolution.py` `_check_python_members`, a class member that hides a registry definition, refused) is not
  run: the object view has no application members, and the definitions its own selectors hide are listed by
  `PBRegistry >> shadowedNames` and read through `at:` (decision P2-19). A semantic session over a transaction reads
  (phase 5, Task 6) and writes (Tasks 7 to 16), as do installs, catalog objects, the acceptance policy, backfills
  and `PBBoundIntent >> invoke:`; each passes the write gate (`PBSemanticWriteGate`, decisions P5-27 and P5-46),
  whose keys are all enabled. Of the
  runtime registry, the C3 resolution over object parents (`PBResolution`, phase 2 Task 3), the module declarations
  and the registry built from them (Task 4), and resolution through registry names, positions `{k. j}` and super-send
  starts (Task 5), the registry roots and a snapshot's registry (Task 6), and the module spelling with the object view
  (Task 9: module and extension classes, `aSnapshot view:`, `inherited`), and a transaction's registry and views
  through the space binding with `reloadRegistry:` and the fallback (Task 9a; installs' adoption since phase 5, Task 7) and the
  module `base` (Task 10, `PBBaseModule`) are supported (`base`'s `read_data_file` reads its file since phase 4, Task 21). The tutorial's twelve `erp_*` modules ship (Task 11, `src/protobase/modules/erp_*.st`): their
  declarations, data defaults and methods; their intents are refused through a view and run in a semantic session
  over a transaction since phase 5, Task 11. A Computed and
  an Aggregate are evaluated when read (phase 3, Tasks 7 and 12b; decision P3-20). Of the method answers, only those the method-answer vectors cover are verified
  against rc6 (`tests/conformance/rc6_method_answers.st`: `erp_labels`' `label` on 13 records, `erp_crm`'s `label`,
  which reads the Computed `expected`, on 13 more (Task 7), `move_to`'s refusal and two bind errors); what `move_to`
  answers when it runs is crossed with rc6 since phase 5, Task 11 (`tests/unit/intents_run.st`, the case
  `move_to_runs` over rc6's own `erp_model`). The
  intent refusal names the record's type, `proto_db.core.dbobject.DBObject` for a plain record as in rc6; a record
  of a declared type read as an entity version names its type (phase 3, Task 12a: `PBIntent` reads a `PBEntityRecord`'s
  type name; a stored record, an opaque atom, already did). The semantic
  kit's `acme_sales` and `acme_delivery` ship too (Task 12, `src/protobase/modules/acme_*.st`); neither builds a text
  answer. The refusals of `add_line` and `confirm` through a view, and their bind errors, are verified by the
  method-answer vectors; what they answer and write when they run is crossed with rc6 since phase 5, Task 11
  (`tests/unit/intents_run.st`, `tests/interop/st_intent_writes_to_py.sh`). Their blocks take the intent's context
  (`PBIntentContext`, decision P5-38) as their first argument, where `proto_db` reaches it through `self` and
  `intent_context()` (R278): `add_line` relates its `OrderLine` through it (`this relate: 'acme.sales.OrderLine'
  with: { 'order' -> this. ... }`, the context naming its target), and `confirm` answers `this with: { 'state' ->
  'confirmed' }`, a new record that updates the target. The module
  declarations do not port `proto_db`'s `check_text` on module, registry and definition names (`registry.py`
  `_check_name`): protoST Strings can hold a lone surrogate (`String with: (Character value: 16rD800)` has size 1), so
  such a name is accepted where `proto_db` refuses it. Where such a name is written, the codec
  refuses lone surrogates. Two modules of the corpus are not shipped; test fixtures only: `library_model`
  (`examples/tutorial/semantic/01a_your_first_model.py`) and `erp_priced`
  (`examples/tutorial/semantic/08_one_question_one_tree.py`) are declared inside a chapter script, not in a module
  file, so no module of `src/protobase/modules/` ports them. Their Smalltalk versions are test fixtures,
  `tests/fixtures/modules/library_model.st` and `erp_priced.st` (gate answer Q4, decision P3-30), which only the
  test harnesses load: the semantic replay, and since phase 3 Task 22 the three resolution harnesses. A program on
  protoBaseST that opens a database listing either is refused with `PBNotSupportedError` naming the module (R-P4;
  `tests/interop/rc6_missing_module.sh`), as `proto_db` refuses a database listing a module its process cannot
  import; its objects answer only their own attributes. Every module the corpus lists has a Smalltalk version
  (`tests/interop/rc6_corpus_modules.tsv`): `erp_python_rule` (`examples/model/erp_python_rule.py`, model chapter
  M4's computed value defined in Python) has had `examples/model/_erp_python_rule.st` since phase 3 Task 7
  (decision P3-11).
- **The rc6 read corpus** (`tests/interop/rc6_corpus_dumps.sh`, design spec 6) is what `proto_db` v2.0.0rc6's
  own examples write: its conformance spaces, the kit's databases, `examples/model/build_erp.py`'s and the chapter
  scripts of `examples/tutorial` (its `queries/` and `semantic/` chapters included). It does not cover:
  the spaces only the rc6 pytest suite writes (spec 6 leaves them out); a database a chapter writes through a
  storage it does not open itself, such as the local tiers of `10_cluster.py`'s `TieredStorage` nodes (the
  cluster's state is in an object store in memory, so the chapter leaves no file-storage space: `corpus.json`
  lists it as empty); the agent steps of `docs/kit/semantic/semantic_demo.py` (MCP; `build_database` writes what
  the full demo leaves). Every chapter script runs; none is excluded.
  The dump compares the current version of each database; older versions are walked (every atom decoded, its
  encoding checked by `proto_db`'s verifier), but their descriptions are not compared, and by default the
  verifier validates the collections of the current versions only: validating every version of the 200-version
  space of `queries/07_performance_pitfalls.py` takes it about 18 minutes, past the runner's 600-second limit.
  `PBST_RC6_CORPUS_FULL=1` validates every version (`py_rc6_dump.py --validate-history`).
- **The rc6 corpus resolution** (`tests/interop/rc6_corpus_resolution.sh`, phase 2 Task 7) compares
  `proto_db`'s and protoBaseST's resolution over the same corpus, for the newest version of each database
  and through snapshots only. It resolves the objects with persisted parents (the `__catalog` entries and
  the records of the `parents` and `registry` vector spaces) and the names `py_rc6_resolution.py`'s docstring lists. A
  descriptor hit is compared: its position, module, registry name and class, and its value, a Computed's and an
  Aggregate's included since phase 3 Task 12b (decision P3-20; rule `PYTHON_COMPUTED`: a Computed defined in Python
  is not evaluated by the recorder and must be protoBaseST's P3-4 refusal). Since phase 3 Task 12a it compares the entity records too (key `entities`): the record of every
  mutable cell rc6 decodes as an instance of a semantic class, resolved with its implicit parents
  (`tests/interop/rc6_corpus_implicit_parents.sh` runs the same comparison and counts them). It does not compare
  older versions. Since phase 3 Task 22 every module the corpus lists is held by both sides: `library_model` and
  `erp_priced` (not shipped, test fixtures only, see below) are imported by `proto_db` from their rc6 texts, read from
  the chapter scripts at the tag (`tests/interop/py_rc6_chapter_modules.py`), and loaded by protoBaseST from their
  fixtures, so their databases are compared in full. A database that lists a module one side lacks would be refused
  by both (rule `MISSING_MODULE`), its answers refusal texts matched by the rule, never answers compared: the NOTE
  lines count names compared and names refused apart; the harness checks the rule over one space resolved again with
  the two chapter modules withheld from both sides. `proto_db`'s refusal text
  must end with the import cause, optionally followed by R202's remembered suffix, which protoBaseST never writes
  (decision P2-17 (c)); the NOTE lines count the refusals that carry it. Since Task 11 the databases of the `erp_*`
  modules, and since Task 12 those of the `acme_*` modules (the kit's), are compared: their `__catalog` entries resolve
  every definition name of their registry, descriptor hits included (71 computed names in the run of 2026-12-20 after
  Task 12, their values not compared). Descriptor resolution is also checked on rc6_corpus_resolution.sh's synthetic
  pair, on the unit tests (`tests/unit/descriptor_resolution.st`) and on the
  catalog resolution vectors (`tests/conformance/rc6_catalog_resolution.st`: rc6's answers for 7 objects over the
  catalog fixture, 17 names each); a record of a declared type, as opposed to a catalog entry, is not resolved
  (phase 3, above). Since Task 9d the Python recorder walks as
  `resolution._walk` does, a Field without a default passed over, and checks each non-computed hit against
  `resolution.resolve`. `_st_rc6_resolution.st` reads every answer through the object view
  (`aSnapshot view:`, `linearization`, `resolve:`) over the snapshot's own registry, so the point where the
  registry is needed, and refused, is the library's (P2-2). Since Task 13 it also checks, on both sides, that the two
  databases listing one module set in two orders (`semantic/05_modules_and_composition` and `07_history`) build the
  same registry and that their objects answer alike; installing in two orders from Smalltalk is section 4 of chapter M8. The whole run takes about 3 minutes, so it needs no `PBST_RC6_CORPUS_FULL` gate.
- **Phase D of the cluster (peer fetch):** the fetch service, `commit_query`, their read capping
  after a lease expires (R212) and the `unknown` answers of a member that cannot tell (R240L,
  R234L-R245L) are not ported; the port ignores `fetched` and `commit_info` at DEPTH = 0. Nor
  are the local-records tier's rules: `await_records`, and `_BaseUnreachable` (I1, R133: a base
  whose records are on no reachable peer abandons the term).
- **Speed.** The AVL workload is many times slower than `proto_db`'s, and the indexed-query
  workloads are 3.5 to 35 times slower on every unit, an indexed commit spending most of its time
  on index work ([the final comparison](deviations.md#the-final-comparison-plan-task-10)). On
  protoST 0.16.0 an exact vector query over 10^4 vectors takes 3.4 to 5.1 times `proto_db`'s
  pure-Python search and 443 to 1206 times its numpy search, an IVF build 2.4 times its pure-Python
  build and about 100 times numpy's, and a commit to a vector-indexed collection 8.5 to 12.3 times
  ([Vectors](deviations.md#vectors)). The semantic read layer (phase 3, `bench/run_semantic_read.sh`, 2026-12-22):
  an `entityAt:` with three attribute reads costs about 9.7 M cycles (10.4 M instructions), a `describe:` about
  14.9 M cycles (14.0 M instructions) and the kit's query `widget_units_in_june` over 2000 orders about 919 M cycles
  (803 M instructions) a run, after a one-time first use of about 3 G cycles per snapshot; the query's cost is a
  finding for a follow-up task ([The semantic read layer](deviations.md#the-semantic-read-layer)). Re-measured
  at the end of phase 4 (Task 24): the two `group_by` trees of workload (d) over the same 2000 orders cost about
  17 G cycles (4.7 s) a run, a second finding for that task; a guarded root read inside a transaction costs about
  80 µs ([Commits per second](deviations.md#commits-per-second)). The semantic write side (phase 5,
  `bench/run_semantic_write.sh`): a transaction that creates and updates one customer costs about 185 M cycles with
  20 customers in the database and about 317 M with 500, as means over one process. That growth is not a cost linear
  in the extent (phase-final fix wave, final review F1): a commit's storage work grows with the logarithm of the
  extent, as rc6's (pinned by count in `tests/unit/commit_work_log_growth.st`; in a fresh process the cost is flat
  beyond a few thousand records), and the rest is allocation that slows down with what a long process has allocated,
  a runtime cost reproduced in pure protoST (suspected in protoCore's collector). It is not fixed here: protoCore and
  protoST are changed only with their maintainer's permission. The reproduction is `bench/runtime_alloc_slowdown.st`;
  it is to be reported to the protoCore and protoST maintainers, and what is done awaits the maintainer's decision
  ([Semantic writes](deviations.md#semantic-writes)). The
  dated figures, and how they were measured, are in [deviations.md](deviations.md#performance);
  they are indicative only. The space binding (phase 2, Task 9a) adds to every transaction start a
  read of the version's module list and the binding table's fast path, as `proto_db`'s start does. Since the
  list is read once per version (decision P2-25), a start costs about 0.17 M instructions more than before the
  binding (+5 %), where the binding as first shipped added 1.62 M (+52 %) on a database that lists no modules
  and 2.35 M (+76 %) on one that lists four (`bench/run_tx_start.sh`, `perf stat -r 3`, 1000 starts, protoST
  0.17.6; [the figures](deviations.md#transaction-starts-and-the-space-binding)). The first start on each new
  version still reads the list in full.
- **Memory and long runs.** A segment rolls over at 256 MiB as `proto_db`'s does; nothing was run
  near that size.
- **Heavy contention.** The lock backoff no longer blocks the caller's worker (CC10); the
  caller's single wait on its commit's `Future` still does, while the worker serves other actors
  (K23 in [deviations.md](deviations.md#known-protost-limits)). Hot keys were measured with four
  writers per process and at most three processes, nothing heavier.
- **Cluster mode, verified in a simulator, not proven.** *What covers the code of 0.6.0* (phase 4,
  Task 24, on protoST 0.19.0 and protoCore 3.7.1): every simulator family at 10 to 50 seeds
  (`PBST_SIM_SEEDS`; 10 for sim_leases, 50 for the others but one) and sim_round_rules at 4; then
  sim_round_rules and sim_permits at 300 seeds each, in disjoint slices (`PBST_SIM_SEED_SLICE`, 81
  slices); the full timer audit, 81 of 81 parts; and the four real-process tests of `tests/cluster` and its `verify_rules.sh`.
  All passed. The other families were not soaked deeper than that on this code. *Earlier history, on
  earlier code* (the 0.2.0 verification, Tasks 30 and 31 of the cluster plan, before phase 4 changed
  the cluster's round, commit path, protocol and log format): the long soak ran every simulator family
  at commit 02d9826 on protoCore 3.6.0 and protoST 0.12.0: sim_harness, sim_base_choice, sim_rejoin,
  sim_base_seeds_a, sim_base_seeds_b and sim_grants at 5000 seeds each, sim_leases_terms_a and
  sim_leases_terms_b at 2000, sim_acceptance and sim_permits at 1000, sim_round_rules at 400 and
  sim_leases at 100 (five families one after another, then the other seven at once; each run is
  deterministic per seed), and every one passed. A still earlier soak (Task 30) failed one check of
  sim_rejoin at 7 of its 5000 seeds, with no safety violation: the simulator let the acceptor's
  reports reach the dispatcher out of order, which no real shell does. It was fixed in 02d9826 and the
  whole soak ran again. Then the full timer audit of that code (81 parts, 3420 simulator runs) ran
  twice: the first run had no violation but missed 36 floors by 1 to 7 commits, because 02d9826
  changes every schedule (bisected), so the floors were re-measured from it (7cbac4a); the second run
  passed whole at 7cbac4a in 2 h 22 min, serially. So the claim that timers decide liveness only rests,
  for 0.6.0, on the phase-4 seeds and audit above, in one simulator. The real-process tests (Tasks 27
  and 28: `kill -9` of the owner, of a voter, of a holder at three points of its round, of the whole
  cluster, and a lost log) ran three times each with drawn seeds at 0.2.0: strong evidence, not a
  proof. Nothing ran on several hosts, on a network file system, with more than five members, or for
  hours. The cluster measurements are one machine's, indicative only.
- **The whole thing is one implementer's work, reviewed task by task.** It has not had outside
  review. That is what the workshop is for.

## The cuts

| Item | State | Why | Cost |
|---|---|---|---|
| The rewritten M3, VB5 and cluster m3 and vb5 bench profiles | **Not measured** | Phase 4, Task 8 retired the blind-write merge, so `bench/query_workload.st` M3 and VB5 and the cluster profiles m3 and vb5 are now read-modify-writes; their old figures in `docs/deviations.md` are marked historical, and the rewritten profiles have never been run (final review, docs Minor 13). | One `RUNS=1 bench/run_query.sh M3 VB5` and the cluster pair, on an idle machine. |
| The excluded crossed scenarios, measured (`tests/interop/concurrency_scenarios_crossed.sh --measure-excluded`) | **Runs by hand only**, not in the suite (decision P4-93) | The two RepeatedKeysDictionary scenarios it measures need protoBaseST to write a multimap as B, which P4-10 refuses; their exclusion is measured, not assumed. | Re-run `--measure-excluded` when `PBRepeatedKeysDictionary` gains writes (phase 7). |
| The rc6 write refusals the Task 19 audit did not reach | **Done: 0 of 586 open** (phase 5, Task 19, fix round 1; decision P5-46) | `tests/interop/rc6_refusal_map.tsv` maps every raise of proto_db rc6 that a semantic write reaches (a static, over-approximating call graph), each row with evidence `rc6_refusal_map.sh` checks: 307 reached by a recorded case crossed with protoBaseST (raised at or through the site, or quoting an inner refusal the site raised in the step), 113 by a ported rc6 test the committed rc6 suite capture shows raising there, 24 pinned by a test's text, 17 reached only through read selectors whose cut a probe proves closed, 12 shadowed by an earlier check whose premise a probe checks on the tag, 14 unreachable by a premise a probe checks, 99 re-raises, Python-only checks, engine refusals of phases 2 to 4, corruption guards or errors caught on the spot. Fix round 1 settled the 31 rows it had left open: 16 by new crossed cases (an end that is its own inverse; another process's install met at an import round, once and at every round; an intent a module's own extension shadows; a data extension's value type over a record the transaction wrote before it; a data type named like the element a migration or a rule level is about; a data type item outside `data:`; a defined concept retracted under a statement about its subtype copy; a promotion whose field the same transaction renames; engine writes that point a lineage role at a record without a period, leave a period without its start, or clear an identified atom's role; an install that gives a key over a field a change of type moved), 1 by the port of rc6 `test_kept_permit_window.py` (`tests/unit/cluster_kept_permit.st`), 12 shadowed and 2 unreachable by seven grouped probes in `tests/interop/py_rc6_refusal_probes.py`. Two earlier reasons were wrong and are retracted: `entities.py:1303` needs no second code version, and `migrations.py:2489` no catalog stored before value types were enforced. What stays a limit: a `shadowed` or `unreachable` row rests on a probe of the tag's source (syntax trees and calls of its functions), not on a crossed run, so it is as strong as the premise the probe checks. | `rc6_refusal_map.sh` pins the count of every status. |
| `CountedSet` | **Done** (ruling R22), first a stretch goal | Time allowed, and cutting it would have left `PBCountedSet` mutators refusing. | None. |
| Framed log reader (`PBFramedLog`) | Written, removed (ruling R14), **re-ported** with the linear search in cluster Task A1 (`cluster/log.st`) | The spec lists framed logs as a non-goal and nothing in protoBaseST reads them; an uncalled reader is debt. Its worst case was quadratic. | Done in cluster Task A1 (linear prefix-checksum search). |
| Protection of record values by protoST value classes | Not used (decision P4-3) | protoBaseST does not depend on them: records are immutable by convention (decision 3), which `tests/unit/values_immutable.st` scans for. Revisit when a protoST with value classes is the floor. | A program that mutates a record in place breaks the guarantee the precondition model relies on, without an error. |
| `asOf:` | Not added | `proto_db` has none. | A three-line helper in each program. |
| Fine units of lists | **Done** (phase 4, Task 12, decision P4-60) | A linked list records `#position` for `getAt:` and `setAt:value:` of a base position and nothing for `appendLast:` and `extend:`, and is reapplied at commit by position and by append; a length-dependent position and the structural operations take `#whole`, as in rc6. | None. |
| Reapplication over an index | **Done** (phase 4, Task 13, decisions P4-64 to P4-72; vector indexes Task 14, P4-80) | The commit's preparation computes, in the caller, the index keys of every element a linked write's intentions touch (rc6 R24); the reapplication under the space root takes them from there (R49); a unique index is checked on the reapplied state (R29). An `exact` or `hnsw` `PBVectorIndex` is maintained from the vectors the preparation computed (R30). | A linked write over a collection whose base holds an `ivf_flat` index takes `#whole`, as rc6's (R30, B7). |
| The `addIndex:` catch-up | **Done** (phase 4, Task 14, decisions P4-76 to P4-79) | A transaction whose only operations on a collection root are `addIndex:` and `removeIndex:` catches the indexes it built up with concurrent commits in its pre-pass, outside the space root, at most 3 rounds (rc6 R69, A-5). Standalone and in a group since Task 14; in a cluster since Task 19, whose commits run the pre-pass (before it, a cluster commit had none and such a commit conflicted on the whole root; `tests/unit/purity_under_root.st`, cluster mode). | None. |
| Symbolic link to the acceptor log file | **Done** (cluster Task 4 follow-up, protoST 0.12.0) | `proto_db`'s `RootsLog` resolves the log path with `os.path.realpath` before it names `<path>.lock` (8.3d re-review 12, M3). Before the fix `PBAcceptorLog path:` named the lock after the path as given, and review reproduced two live handles on one log through a symbolic link (two lock files, promises 5, 3, 4 appended). `path:` now resolves `FileReference >> realPath` (protoST 0.12.0) before it names the lock and uses the real path as the log's path; `tests/unit/cluster_acceptor_log.st` case 11 is the reproduction, refused. The space's `space.lock` needs no resolution, as in `proto_db`'s `FileStorage`: it lives inside the space directory (`tests/unit/store_root_lock_alias.st`). | protoST 0.12.0 was the floor then (0.19.0 now). The in-process inode registry of `OwnerLock` (`track`) is not ported: within one process the OS lock on the one lock file already refuses a second open. |
| Writing acceptor log format 3 (kind-7 entries) | **Done** (phase 4, Task 19, decision P4-94) | `proto_db` rc6 writes a root above format 4 as a kind-7 entry and raises the log header to 3, synced, before the first one. protoBaseST does the same since Task 19: every root a cluster round builds is version 7 or above, `PBAcceptorLog encode:label:root:` wraps it in a kind-7 entry and `PBAcceptorLog >> _append:sync:` raises and syncs the header first; it reads such logs as before (`PBAcceptorLog decode:path:`). Tests: `tests/unit/cluster_preconditions.st` (the order of the raise and the entry, a failed raise), `tests/interop/rootlog_v3_both_ways.sh` (rc6 and protoBaseST read each other's format-3 log, byte for byte). | A root above version 8 is still refused (a node stops writing once its persister meets one). |
| The rc6 message vectors at protocol 17 | **Done** (phase 4, Task 20, decision P4-97) | protoBaseST speaks rc6's protocol 17 since Task 20 (16 from Task 19, 14 before). `tests/conformance/messages.st` decodes every rc6 frame as a receiver does and re-encodes it byte for byte, and refuses each rc6 `invalid` message vector for its own fault with rc6's text (`message-unknown-type`, `message-ill-typed`, `message-missing-field`, `message-not-a-map`; `message-version`, a message at 16, by its version); the rc4 frames stay decode-only history at their recorded 14. | None. |
| Hard-link check of framed logs | **Done** in cluster Task 4 | `proto_db`'s `open_log` refuses a log file with more than one hard link (`ProtoLockingError`) before reading or repairing it (`logfile.py:283-290`), because the path-named `.lock` file only excludes a second opener when a log has exactly one name. protoST 0.11.0 added `BinaryFile >> linkCount`; `PBFramedLog openAppend:kind:` refuses such a file with `PBLockingError` at the same point, after `PBAcceptorLog` took its lock. | protoST 0.11.0 was the floor then (0.19.0 now). |
| Cluster held retries | **Done** (cluster Task 23) | Ported with the commit round. | |
| Phase D: tiered storage and peer fetch | Not done | Shared storage first (Q1); `fetch`, `commit_query`, read capping (R212), `unknown` answers, the local-records rules (`await_records`, R133's `_BaseUnreachable`) and log kinds 5 and 6 belong to it. So does rc6's rule for a receiver that writes records into a segment it did not create (it writes the header version of the segment's first record, protocol 14, and records may be format 8 since 17): at DEPTH 0 no record bytes are shipped, so no node has such a receiver (decision P4-97). Its options are refused. rc6's threaded and tiered cluster concurrency tests that need it (`tests/concurrency/test_cluster_*`: 13 overlapped-append rows, 4 records-with-roots rows, the object store, two pipelined permits, a tiered segment copy) wait for it; the others are ported to the shared-tier cluster (decision P4-95). | Multi-host needs a shared file system whose `flock` is reliable. |
| Pipelined permits (DEPTH 1) | Not done | Q3: DEPTH 0 first, pipelining after measurement. The measurement now exists (deviations, Performance). | One permission at a time: adding members does not add throughput. |
| Mixed clusters with `proto_db` nodes | Not a goal | Design spec section 4. The data is shared (Task 26); behaviour across implementations is not tested. | A cluster is all protoBaseST or all `proto_db`. |
| TLS | Not done | protoST has no TLS server; the optional HMAC (CC4) authenticates, it does not encrypt. | Trusted networks only. |
| Read-only barrier | Not done | `proto_db` has none either (CC9): a barrier is a commit that writes. | Every barrier is a version in `history`. |
| Notify | Not done | `proto_db`'s notify is not ported. | Readers learn new commits by reading. |
| The persister's timers at a tenth and ten times (final review M7) | Not done | The timer audit's persist row (`tests/audit/sim_timer_audit_persist_*`) scales `persistInterval` and `persistLag`, but the simulator reads neither, so those runs cannot exercise the persister's timers. The persister's liveness at those values is unaudited: its refresh period, and the lag write by a member that did not commit the root. | What would close it: count the persist parts out of the audit's run total (or drop them from the audit), and add a `tests/unit/cluster_persister.st` case at a tenth and at ten times the defaults that asserts `sync:` returns and that a non-committer persists a root once `persistLag` has passed. |
| A real-process pause test (final review M8) | Not done | `tests/cluster` kills members with `kill -9` but never pauses one (`kill -STOP`, then `kill -CONT`). That is the real-clock, real-TCP check of a stale holder or owner, the property "safety never depends on timing" rests on. It is covered only in the simulator (a stalled clock) and in one process (`cluster_commit_path.st` (9)). | What would close it: a `tests/cluster/real_pause_holder.sh` that stops the holder once its root is built, waits until the others' lease on it has passed, resumes it, and checks with the verifier that the counters are exact and that the resumed holder's commit ends `#none` or unknown and is never applied twice. |
| Portable pager tokens, `resumePager:` | Deferred (spec 3.2, ruling IQ3) | The token's plan digest is BLAKE2b-128 of Python's `repr()` of a nested tuple (`cache.py:264-303`); reproducing Python's `repr` of floats, strings, `Decimal` and nested tuples byte for byte is fragile and not a specified format, so a token from one language would be refused by the other. | A pager lives in one process. What would close it: a digest over a canonical encoding (proposal IQ7, not sent), then a small plan of its own. |
| Query result cache | Deferred (spec 3.2, ruling IQ3) | An optimisation whose soundness rests on the key covering everything a result depends on (`cache.py:1-49`); its value at protoST's speed is unmeasured, and a wrong key answers wrongly and silently. | Every query is planned and run. What would close it: a port with `proto_db`'s soundness property tests (`tests/property/test_query_cache_soundness.py`). |
| `GroupBy` / `Agg`, `Join`, `Unnest` (`select_many`), `ValuesScan` | Deferred (spec 3.2, ruling IQ3) | Execution operators, not optimisation: no index is involved and the planner never chooses them. | Programs aggregate or join the rows themselves. What would close it: a follow-up task list over the same plan classes. |
| Computed values, `startswith` / `endswith`, field-to-field comparison | Deferred (spec 3.2, ruling IQ3) | In `proto_db` they are not terms: they always become a `PythonFilter` (`linq.py:37-46`). | A block predicate through `where:` does the same job, as a `BlockFilter` that never uses an index. |
| The model layer (catalog, `describe`, model queries, statements, agent operations) | **Done**, the agent operations beyond the read side excepted (phase 6): read side in phase 3 (Tasks 11 to 19), writes in phase 5 | Phase 0 wrote the model track's chapters and placeholder programs; phase 3 (protoBaseST 0.5.0) reads the model: the semantic session (Tasks 11 to 15), the agent's read side (Task 18) and the model view `aSnapshot model` with its query spelling and description objects (Task 19, `src/protobase/model.st`, `modelquery.st`). Phase 2 wrote chapter M8 and the runtime registry its examples 1 and 3 and its exercises read. Design: [rc6 parity](superpowers/specs/2026-12-18-rc6-parity-design.md). | The programs of M0 to M6 and M8 run under `examples/model/run_with_erp_database.sh` and `run_with_modules_database.sh`, which build their databases with `proto_db` (decision P3-45); those of M7, M9, M10, M12 and M8's install program write their own. |
| `to_planner(tree)` and semantic queries | **Done** in phase 3, Tasks 14a, 14b and 15 | `PBExpressionEvaluator toPlanner:defaults:` translates a tree into planner terms as rc6's `to_planner` (decision P3-23), and `PBSemanticSession query:` answers rc6's `query` with the origins `root`, `cell`, `via` and `extent`, `where` (planned over a stored end's indexes where rc6 plans it), `of_type`, `order_by`, `limit` and `select`, at the session's or the query's own `valid_at` (`PBSemanticQueryEngine`, `src/protobase/semquery.st`), and `aggregate` (`sum`, `count`, `min`, `max`, `avg`, exact through `PBDecimalMath`) with `group_by` and the `skipped_unknown` caveat (Task 14b, P3-24). The evaluator (Task 7) evaluates every tree as in rc6, every computed attribute and aggregate is evaluated when read (Tasks 7 and 12b, P3-20), and valid time and lineage are read (Task 13). | `since`, the refusals before reading, the rule and definition caveats and `diagnostics` are answered too (Task 15, P3-25); the agent surface (`operations.query`, `check_query`) is Task 18's. A computed value defined in Python is refused for good (P3-4), in a query too. A record read under a registry alone (no session, no view) reaches no cell, as rc6 without a reader: `PBUserError` "... pass a reader that reads cells". |
| Intents run in a session; a semantic class's instance and its implicit parent | **Done**: the implicit parent in phase 3 (Task 12a); intents in phase 5, Task 11 | Phase 2 declares intents and types (S1-D, Task 9d) and resolves records that name a type in their persisted parents. An entity version of a semantic session is resolved with its implicit parents (Task 12a, decision P3-19); a record read outside a session (an object view) is not. Reading an intent off an entity version answers a `PBBoundIntent`, which binds a call's arguments as rc6 binds them (Task 19, decision P3-37); an intent runs in a session over a transaction since phase 5, Task 11 (decision P5-38). | An intent reached through a view is refused with `PBUserError` "The intent '<name>' of '<type name>' is invoked on a version obtained from a SemanticSession; this version was not". |
| The implicit parent of a record read outside a semantic session (an object view) | **Done** in phase 5, Task 14 (G4, decisions P5-16 and P5-41) | rc6 gives every instance of a semantic class its implicit parent in any read. A plain object view (`aSnapshot view:`, `aTransaction view:`, `aSpace view:`) now gives an entity record its type's implicit parents from the verified catalog of the version the reader reads: the type name, then a data type's supertypes; a `PBEntityRecord` of a type no catalog describes takes its type name, as `PBEntityReader class >> codeImplicitBlock` computes it. The catalog is the one rc6's record classes are built from: a transaction's view reads the catalog its session composes, its own accepted data types included (rc6 builds the data classes of the transaction's model, session.py:236); a snapshot's view its version's; a space's view those of the current versions of the databases bound to its fallback's module set (rc6's data classes are the process's). Crossed with rc6 in the declaring transaction and through the space (`tests/unit/data_types_write.st`, the case `implicit_parents_of_a_data_type_in_the_declaring_transaction_and_through_the_space`, in the three modes). | A space's view reads the current versions of the bound databases, where rc6's classes are those of the versions the process has read: the two differ only for a data type retired since (retirement is Task 15's). |
| The loading rule over a stored catalog | **Done** in phase 3, Task 11 (`PBSemanticStore`, `src/protobase/semstore.st`) | Phase 2 reads a version's `__semanticCatalog` as `proto_db`'s `from_atoms` reads it (P2-9, P2-16, Task 9c: `PBCatalogItems`), and Task 8 checks the model (`PBCatalogModel fromCatalog:`). Task 11 adds `verified_model`: the stored catalog checked without the code (its expressions, the composition of its modules, its code layer, its statements in force), the listed modules against its module set, and each module's stored item against the code of the module in this image, with D87's strength rules and R263's refusal. A semantic session (`aSnapshot semanticSession`) verifies at its first read and refuses a database listing a module with no Smalltalk version there (F27, P2-2). Checked against the 130 calls rc6's own tests make into it (`tests/unit/semantic_loading.st`) and every catalog, describe, list_entities, version and verified_queries call of the rc6 corpus, none held out since the Q4 list emptied (P3-30; `tests/interop/rc6_semantic_replay.sh`). | A verified model is kept in the space under the pointers it was verified from (P3-18), where rc6 keeps it per process, and a session keeps its schema and migration items (P3-50); `listEntities:` folds case with Python's full `str.casefold` (`PBCaseFolding`, a generated table). A transaction's session, which sees its own installs and statements, came with phase 5 (Task 6). |
| `RepeatedKeysDictionary` writes | Not a goal (unchanged) | A non-goal of the prototype; an indexed one is refused as before. | Its own task. |
| Collection `rebuilt` (misfiled format-3 repair) | Deferred (spec 3.2) | A repair tool for damage format 3 left; `validate` reports it (`PBMisfiledError`). | Nothing repairs a misfiled collection. What would close it: a port with `validate`'s misfiled checks, if a real format-3 database needs it. |
| Vector indexes and vector search | **Done** in 0.4.0 (Addendum V); excluded from 0.3.0 (spec 3.3) | In 0.3.0 a collection with a vector index was read only from protoST. | Such collections are written and searched since 0.4.0 ([chapter 20](tutorial/20-vector-search.md)). |
| hnsw search | Refused (ruling VQ1, DV1) | The graph is hnswlib's: native C++, rebuilt per process, not stored and not deterministic in `proto_db` either. A Smalltalk graph would be new and unreproducible against hnswlib. | A program searching an hnsw index from protoST gets `PBNotSupportedError`; the index is still maintained and validated. Use `'exact'` or `'ivf_flat'`. |
| The derived-structure cache (`DERIVED`) | Not ported (DV4) | No process-wide mutable state in the Smalltalk layer (spec 5.1); the store tree already gives per-list access. | Every exact search re-reads the tree (no first-query build either); measured in VB1. |
| A faster IVF retrain | Not done | A retrain is k-means plus a rebuild of every member's store entry; on protoST 0.16.0 about half of it is k-means, most of the rest the store walk and rebuild (indicative). | A write that crosses the retrain threshold of a large IVF index waits for the retrain in its transaction (the lease question, above, was re-measured in phase 4, Task 14: no rule is needed). What would come first: the store walk (its order-key recomputation), measured. |
| Lease sizing for an IVF index in a cluster (final review M6) | Premise retired (Task 8); re-measured (phase 4, Task 14): no sizing rule is needed for the retrain | The rule "a lease of more than four times the measured retrain" assumed the retrain ran in the round's build, under the write permission, where a blind write was merged. Since Task 8 a write goes through the mutators, so the retrain runs inside the transaction, before its commit, and since Task 14 a write to a collection holding an `ivf_flat` index takes the whole collection and is published as is (R30): the build does no index work. Measured on one cluster node with a throwaway bench that is not kept in the repository (a `PBDictionary` under an `'ivf_flat'` index of `nlist` 8 and `retrain_growth` 2.0, the round's build timed; 2026-12-24, one run per case, no other test of this task running): the build took 5 to 9 ms for a dictionary of 250 or 1000 members, whether the commit retrained or not, while the commits that retrained took 1.8 s (to 498 members) and 8.3 s (to 1998) in the caller. | A lease must fit the build only, which the default fits with room. A build that outlasts the permission is still refused as a retryable conflict that names `leaseDuration` and writes nothing (`tests/unit/cluster_vector_retrain.st`). |
| A sender's connect to a black-holed peer (final review M3) | Bounded, not tested | A sender's turn ends after its writes of at most `pollInterval`, or after one connect, which waits up to `requestTimeout` (1 s by default) for a peer whose SYN is dropped. A waiting actor buried under that turn resumes after it; with a crashed VM the connect is retried after every back-off (0.1 to 0.2 s), so the wait can recur. The tests' unreachable peer is a closed loopback port, which refuses at once, so the connect wait is never exercised. | What would close it: a connect bounded by `pollInterval` per turn, which needs a non-blocking connect in protoST, and a test against an address that drops SYNs. |
| A reader's turn under a trickling peer (final review M5) | Bounded, stated | A read waits until `readChunk` (1024) bytes came, and its timeout restarts with every byte, so a client that sends one byte just inside every `pollInterval` keeps one read, and the reader's turn, for up to 1024 times 50 ms, about 51 s. The HMAC is checked only once a whole frame arrived, so anyone who can reach the port can do this, on any number of connections. 0.3.0's turn had no bound at all. | Trusted networks only (as for TLS above). What would close it: a read that answers what has arrived (protoST has none: `nextBytes:` waits for the count), so a turn could end at its deadline whatever a peer sends. |
| The cost of reading a frame 1 KiB at a time (final review M4) | Measured, stated | `readChunk` keeps the bound above at 51 s; one read per body, as 0.3.0 did, would make it the body's size times 50 ms, 1024 times longer for a 1 MiB frame. `bench/run_tcp_frames.sh` (2026-11-23, protoST 0.16.1): delivering a 1 MiB frame takes 27 to 32 ms against 11 to 13 with one read per body, 2 MiB 58 to 67 against 20 to 24 (minima of three rounds; CHANGELOG 0.4.0, "Fixed"). | A large replicated record is delivered about 2 to 3 times slower on the wire, which the encoding's own cost dwarfs. Closed by the same read primitive as the item above. |
| A socket closed twice by two threads (final review M9) | **Fixed** in protoBaseST; filed for protoST ([protoST#24](https://github.com/gamarino/protoST/issues/24)) and protoIO ([protoIO#4](https://github.com/gamarino/protoIO/issues/4)) | The transport now closes each socket once (a compare-and-set between `stop` and the connection's own actor). The root cause is protoST's: `IOStream >> close` tests and sets a plain `closed` instance variable, so two threads can both pass it, and protoIO's close of a descriptor never read or written through a state shuts down and closes the raw descriptor while the first close's state still owns it. | Filed as [protoST#24](https://github.com/gamarino/protoST/issues/24) and [protoIO#4](https://github.com/gamarino/protoIO/issues/4): an atomic close. Any protoST program that closes one stream from two threads is exposed. |
| The TCP transport's endless turns (a hang, below) | **Fixed** in 0.4.0, which needs protoST 0.16.1 and protoIO 0.7.1 | Found in the vectors phase's final checks; the fix needed a protoST and a protoIO change ([Fixed issues](#fixed-issues)). | Programs on protoBaseST 0.2.0 to 0.3.0 follow the upgrade note there. |
| The cost of `bench/semantic_read.st` query (b) | Deferred to phase 7 (decision P4-15) | Query (b) (`widget_units_in_june` asked through the model view) costs about 919 M cycles per call, about 100 times an entity read, and the cause is not isolated. Speed is not a goal of the prototype (spec 3.2), re-measured at the end of phase 4: 879 M cycles against 919 M (`docs/deviations.md`, the semantic read re-measure), and isolating the cost needs serial profiling that would compete with the phase's suites. Phase 4's verification (plan Task 24) re-runs the bench to show that the phase did not change the figure. | A semantic query of this shape is far dearer than the reads it is made of. What would close it: a serial profile of query (b) on an idle machine that names the cause, then a fix or a measured statement of why the cost stays. |

## Held out for gate Q4

Empty since gate answer Q4 (decision P3-30; plan phase 3, Task 17 Step 5). Two chapter scripts declare their module
inside the script: `library_model` (`examples/tutorial/semantic/01a_your_first_model.py`) and `erp_priced`
(`examples/tutorial/semantic/08_one_question_one_tree.py`). They are not shipped; test fixtures only: their Smalltalk
versions are `tests/fixtures/modules/library_model.st` and `erp_priced.st`, which no file of `src/` imports and which
`tests/interop/rc6_semantic_replay.sh` loads. A program on protoBaseST that opens a database listing either is still
refused at the session's first use, with "Database '<name>' lists modules this process cannot load: ..." (decision
P2-2, F27). Until the gate's answer the replay held out the 62 records the rc6 corpus has over those databases
(11 in `01a_your_first_model/file-1`, 26 in `01a_your_first_model/mem-0`, 25 in `08_one_question_one_tree/mem-1`);
now each is replayed and compared, and the loading rule checks each fixture's Module item against the one `proto_db`
stored, so a fixture that differs from the chapter refuses the read. The list below stays, with its total pinned at
0: the harness fails when its total differs from `held_out_q4` in
`tests/conformance/vectors-semantic-answers/counts.json`, or when the records it holds out differ from the rows.

<!-- q4-holdouts begin -->
| Space | Database | Call kind | Records |
|---|---|---|---|
| Total | | | 0 |
<!-- q4-holdouts end -->

## Calls over uncommitted writes held out

Empty since phase 5, Task 17 (decisions P3-31, P5-10 and P5-44): the list stays so that a call over uncommitted
writes that no replay answers is counted and named, never dropped. rc6's semantic session over a transaction reads
the writes the transaction has staged and not committed; the rc6 corpus records such a call with `pending_writes`
true when its answer differs from the answer at the version its `ref` names
(`tests/interop/py_rc6_semantic_record.py`). Every such call is a probe of the corpus's pending group (the cases of
`tests/fixtures/pending_cases.json`), and `tests/interop/rc6_semantic_replay.sh` replays each over a protoBaseST
transaction that staged the same writes, in the standalone mode (`tests/interop/rc6_pending_replay.sh` in the group
and cluster modes): 73 calls of `describe`, `query`, `list_entities`, `notes` and `catalog`, compared whole. The harness reads
the list below, as it reads the Q4 list: it fails when its total differs from `pending_writes_held_out` in
`tests/conformance/vectors-semantic-answers/counts.json` (the calls over uncommitted writes that no probe names), or
when the records it holds out differ from the rows (plan phase 3, Task 16; decision P3-26).

<!-- pending-writes-holdouts begin -->
| Space | Database | Call kind | Records |
|---|---|---|---|
| Total | | | 0 |
<!-- pending-writes-holdouts end -->

## Limits of the model track

The limits the model track's chapters state under "What this does not do", one row each, so that a chapter
links the place that says why and what closes it. Some are gaps of protoBaseST; some are `proto_db`'s design,
which protoBaseST keeps on purpose, and the row says so.

| Limit | Chapters | Kind | Why, and what closes it |
|---|---|---|---|
| Running the programs needs Python | M0 to M6, and M8's examples 1 to 3 and exercises | By choice (decisions P0-8 and P3-7: the model track reads a database `proto_db` writes; P3-45 is how they run) | These chapters start from a database `proto_db` 2.0.0rc6 writes (`examples/model/build_erp.py`, `build_python_rule.py` and `build_modules.py`), to show one database read from two languages. `examples/model/run_with_erp_database.sh` and `run_with_modules_database.sh` build them with the pinned rc6 venv (`tests/interop/setup_venv_rc6.sh`) and skip without it. The programs of M7, M9, M10, M12 and M8's install program write their own database from Smalltalk and need no Python. |
| The programs of the reading chapters only read | M0 to M6 | By choice | Each shows a question over a database that already holds its history. Writing the model from Smalltalk is chapters M7 to M10 and M12 (phase 5). |
| A computed value written as a Python function is described, never evaluated | M4 | By design (decision P3-4) | protoBaseST runs no Python. A module declares it with `PBComputedDescriptor named:languages:with:` (decision P3-11), and `describe:` shows such a value as `proto_db` does (`languages` `python`, no `ast`); reading it is refused with `PBNotSupportedError`, which names Python. A value with a rule in the model's language is evaluated. |
| The programs do no decimal arithmetic themselves | M0, M1, M4 | Gap: protoST | protoST's `Decimal` parses, compares and prints, and has no arithmetic; protoBaseST's own arithmetic (decision P3-1, phase 3) serves the database's rules, and a protoST proposal follows. The M4 programs ask the database to add and divide, and compare printed digits; the M0 and M1 programs, which add their own copies of a figure, add and subtract with `PBDecimalMath exactAdd:to:` and `exactSubtract:from:`. |
| The rule language is small | M4 | By design (`proto_db`) | Attribute paths, constants, `+ - * /`, comparisons, `and`, `or`, `not`, sums and counts over a relation: `proto_db`'s language, which both implementations evaluate the same way. A figure that needs more is a function in one language, which only that language runs. |
| Two relations that state the same fact are not kept in step | M3 | By design (`proto_db`) | Each relation is its own fact; the model shows both and does not check that they agree. A rule that ties them is an invariant (chapter M9). |
| The order of an end that keeps none is not defined | M3 | By design (`proto_db`) | An unordered `many` end is a set. Sort what you read from it before you compare it; declare `ordered` when the order is part of the meaning. |
| A relationship's period is read at a date by navigation only | M3, M5 | Gap: a later chapter | The price agreements M3 and M5 read have periods; M5 shows the caveat of a question without a date. A session opened at a date (`validAt:`, Task 13) navigates the agreements that hold then and follows lineages; a query at a date, and the caveat of one without a date, came with Tasks 14a and 15 (0.5.0), and chapter M6 teaches them. |
| One figure per question | M5 | By design (`proto_db`) | A query holds one aggregate; two figures are two queries over one snapshot, and a ratio is two queries and one division (`proto_db`'s query reference; decision P3-6). |
| A question's checks cover what the model states | M5 | By design (`proto_db`) | A question that can never hold, or compares kinds that never compare, is refused; a value the model lists but does not enforce gets a warning. A well-formed question that asks the wrong thing is not caught: no model knows what the asker meant. |
| A currency the model does not record is not checked | M5 | By design (`proto_db`), a model choice | An order's total is in `currency:order`, a unit whose source the model does not store, so every sum of totals carries the `mixed_units` warning "unit not checked". Recording the currency is a change to the model. |
| The assistant's `history` operation | M6 | Gap: phase 6 | M6 reads the versioned history a program reads (`snapshotAt:`, `since:`, `validAt:`, `lineageOf:`, phase 3). The agent operation that lists the history of a term for an assistant is phase 6 (protoBaseST 0.8.0, planned). |
| Stored records are not rewritten after a migration | M6 | **Done** in phase 5, Task 15 (decision P5-42) | A migration is applied when a record is read (phase 3, Task 10); `aDatabase backfill: anId attributedTo: anAttribution batch: n` rewrites the records in the new shape, one commit per batch, and makes the migration `complete` when nothing is left to convert, as rc6's `migrations.backfill` (`tests/unit/backfill.st`). |
| A lineage is a chain | M6 | By design (`proto_db`) | One fact is succeeded by one fact (`supersede`); splitting or merging lineages is not built in `proto_db` 2.0.0rc6 either. |

## Fixed issues

**A TCP cluster node could hang a program that waits on its actors** (0.2.0 to 0.3.0; found during
the vectors phase's final checks, fixed in 0.4.0, which needs protoST 0.16.1 and protoIO 0.7.1). On
a cluster node whose transport was `PBTcpTransport`, each accepted connection was read by one actor
turn that lasted as long as the connection (`_PBTcpReader >> run`; the listener's `run` lasted as
long as the transport). protoST lets an actor that waits inside a block help while it waits: its
worker runs other actors' turns on top of the wait (protoST LANGUAGE 10.4, D56). When such a worker
picked up a reader's turn, the waiting actor stayed buried under it, after what it waited for had
settled, until the connection closed, which was normally when the transport stopped. A commit
waits inside a block (`PBTransaction commit` waits inside `ensure:`), so an actor that committed on
a TCP node was exposed whenever a connection was accepted during its commit: at a peer's first
message and after every reconnect. The cluster kept working and the commit itself was decided; what
did not happen was the actor's return, so a program that waited for that actor with no deadline
before it stopped the transport hung.

- **Evidence.** A probe with five TCP transports and eight actors waiting inside `ensure:` while 20
  connections were accepted: all eight buried after their Future was resolved, at one worker, two
  and the default pool on protoST 0.14.1 and at one worker and the default pool on 0.16.0; all
  eight returned once the transports stopped. It is now `tests/unit/cluster_transport_tcp_burial.st`
  (and its one-worker script), which hangs on protoST 0.16.0 and passes on 0.16.1.
- **Why it needed protoST and protoIO.** The first rewrite of the transport's turns as finite ones
  that re-send themselves did not help on 0.16.0: protoST's helping drained an actor's whole
  mailbox, the messages it sent itself included, before the helping waiter checked its own Future,
  so a self-re-sending reader still buried it (at one worker such an actor froze the whole program,
  timers included). And a protoIO socket timeout did not bound a large write (an 8 MiB write to a
  peer that did not read stayed blocked for more than 30 s with a 1 s timeout), so a sender could
  not be made finite either. protoST 0.16.1 makes a helping wait run one message and then check its
  Future (S48), and protoIO 0.7.1 bounds a whole write by its timeout and reports the bytes written
  (S49).
- **The fix** (`src/protobase/cluster/transport.st`). Every turn of the listener, of each reader
  and of each sender ends after at most `pollInterval` (50 ms) of network waiting, plus one connect
  for a sender; a frame read or written in part is kept for the next turn, and the actor sends
  itself that turn. `stop` chains on a Future each actor settles when its last turn ends. What
  travels and the counters are unchanged, and a frame's write still fails after `requestTimeout`
  of writing. A worker that is not waiting still runs every message an actor sends itself in one
  turn (protoST D59), but each of these turns blocks in I/O with a timeout, and the pool adds a
  worker while one does, so the transport starves no other actor:
  `cluster_transport_tcp_starvation.st` checks it at one worker.
- **Upgrade note for programs on protoBaseST 0.2.0 to 0.3.0** (or on a protoST older than 0.16.1,
  which 0.4.0 does not support). On a node with a TCP transport, do not wait with no deadline for
  an actor that waits inside a block (an actor that commits, for example) while the transport
  runs: stop the transport first (`stop`, and wait on its Future), then wait for the actor, which
  then returns. Or wait with a deadline (`waitWithin:`), which signals `TimeoutError` instead of
  hanging, though the actor may still be buried. Committing from the program thread is not
  exposed: the program thread's waits block it and run no actor turn. Checked on 2026-11-23
  against the probe: stopping the transports first, then waiting with no deadline, all eight
  actors returned in every run (three runs each at one worker and at the default pool, on protoST
  0.14.1 and 0.16.0), where the same wait before the stop hung.

## What would come next, if the workshop wants it

In the order the cost of the omission is felt:

1. Portable pager tokens, which another process can resume (deferred, spec 3.2: they need a
   plan digest both languages compute, proposal IQ7). Index maintenance on every write onto an indexed
   collection, index queries, the planner and in-process pagers are in 0.3.0
   ([queries.md](queries.md), [chapters 17-19](tutorial/17-indexes.md)).
2. The `@sym` kind, once format 5 defines it, with the explicit symbol wrapper in protoST.
3. A time-zone database in protoST, so zoned datetimes have a wall clock.
4. Speed of the record and node paths, which is protoST VM work more than library work.
5. For the cluster: Phase D (tiered storage), once Phases A-C are reviewed, and pipelined permits
   if the measured throughput matters to someone.

Carried to phase 3 from the reviews of phase 2 (each is phase-3 work, recorded here so it outlives the
phase-2 working notes):

- **The glossary-order guard in chapters M3-M7.** Chapter M8 made "parent", "base" and "inherited" glossary
  terms. M3-M7 come before it and their phase-3 drafts may use these words in their ordinary sense; where
  `tests/docs/model_glossary_order.sh` flags such a use, the draft needs a `glossary-ok` escape (or another
  word) when it is written. Checked in phase 3 (Task 20): the guard passes over M3-M6 as they run, with one escape
  (M5's ordinary "proposal"); M7 is not written yet.
- **The `6000.0` in chapter M8's example 2.** Checked in phase 3 (Task 20): example 2 runs and prints
  "#1 ERP licences (lead), expected 6000.0 USD", the text `proto_db` answers.
