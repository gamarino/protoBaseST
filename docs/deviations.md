# Deviations and refusals

Current as of the source tree after protoBaseST 0.6.0, with phase 5's semantic writes (not yet released; planned
as 0.7.0). Where protoBaseST differs from `proto_db`, and everything it refuses.
It writes as `proto_db` `v2.0.0rc6` does: segments of format 4, and of format 5, 6
or 8 for a record of those formats (phase 5, Task 5), and roots of version 7 or above (phase 4, Task 17),
standalone and in its cluster, which speaks rc6's protocol 17 (Task 20; 16 from Task 19). It reads the
spaces of `v2.0.0rc6` (formats 2 to 8), the runtime registry and the semantic layer included (see
[Reading](#reading)); those entries are stated against `v2.0.0rc6`. Entries first written against an
earlier release candidate (`v2.0.0rc2` for the single process, `v2.0.0rc3` for parts of the
cluster) say so where the release matters.
The rule behind the whole list is the design spec's: **refuse, never diverge**. A value, type,
version or operation the prototype cannot handle exactly signals an explicit error naming it. It
never stores something else in its place, and it never lets a commit through where `proto_db` would
refuse it. Until a collection's fine units landed (sets, counted sets and repeated-keys dictionary reads in phase 4's
Task 11, list positions in Task 12, index keys and groups in Task 13, ranges in Task 15) it could conflict
where `proto_db` composes (a coarser unit, rule P-A of `proto_db`'s precondition model: an extra conflict,
never a lost update).

Each entry says what differs, why, and what it costs. "Refusal" means an error; "divergence"
means a visible difference in behaviour that is not an error.

Contents:
[Names that mean something else](#names-that-mean-something-else) |
[Values refused when written](#values-refused-when-written) |
[Time and time zones](#time-and-time-zones) |
[Collections and records](#collections-and-records) |
[Transactions and storage](#transactions-and-storage) |
[Shapes protoBaseST cannot write](#shapes-protobasest-cannot-write) |
[Reading](#reading) |
[Conformance vectors](#conformance-vectors) |
[Cluster wire messages](#cluster-wire-messages) |
[Cluster mode](#cluster-mode) |
[Indexed queries](#indexed-queries) |
[Errors and messages](#errors-and-messages) |
[Performance](#performance) |
[Known protoST limits](#known-protost-limits)

## Names that mean something else

| What | Divergence | Why | Cost |
|---|---|---|---|
| `Set >> add:`, `Set >> remove:`, `List >> removeAt:` (and `Dictionary >> removeAt:`) | They answer a **new version**; Pharo's change the receiver in place and answer the element. | `proto_db`'s names are the documented API of the Python implementation, and one document should explain both languages (design spec 5.3). | `s add: 3.` with the result discarded changes nothing and nothing fails. Alternatives, if ever wanted: `copyWith:`, `copyWithout:`, `copyWithoutIndex:`. A protoST lint could warn on a discarded result; that is outside this prototype. |
| `PBList` positions | **Zero-based**, a negative one counts from the end. | The name is `proto_db`'s and the persisted `PosNode` counts are the same in both languages. | Smalltalk programmers expect 1. Every other collection a program builds (`Array`, `PBTuple`, `PBFrozenList`) stays 1-based. |
| `Dictionary` iteration | A `PBDictionary` iterates in key order, a `PBHashDictionary` in hash order. | The format's order. | Insertion order is not kept; `PBFrozenDict` keeps it. |
| Timeouts and backoffs | SmallInteger **milliseconds**, where Python uses float seconds (`lockTimeout`, `run:retries:backoff:`). | The protoST convention (STATUS D48). | A rounded delay: the jitter is rounded to whole milliseconds and never above the bound. |
| Class names in some error texts | `PBList element`, `PBSet element` where `proto_db` says `List element`, `Set element`. | They are protoST's class names. | None; the tests pin both sides. |
| No `asOf:` | None. | `proto_db` has none. As-of is a three-line helper ([tutorial/erp.md](tutorial/erp.md), section 12). | The helper is a block in a script. |

## Values refused when written

All are `PBValidationError`, raised by the call that receives the value, naming the class.

| Value | Why it is refused | What to do |
|---|---|---|
| A `Symbol` longer than six bytes (decision 2; format 4 has no symbol kind) | A symbol stored as a string would come back as a string; the value would change kind. | Store a `String`. When `@sym` lands (in a later format; `proto_db` deferred symbol references past format 5), protoST gets an explicit wrapper. |
| A short `Symbol`, such as `#paid` | **Not refused**, because in protoST it *is* the `String` `'paid'` (STATUS D35). It is stored as a string. | Nothing depends on telling them apart. |
| A protoST `Dictionary` | Its order is unspecified and the order of a map is part of its bytes. | `PBFrozenDict`, or a `PBDictionary`. |
| `Fraction`, `Character`, `Set`, `Bag`, `Interval`, a block, any other object | They have no kind in the format. Storing them under another kind would be a lie. | Convert explicitly. |
| A string with a lone surrogate | It has no UTF-8 encoding. | |
| A list, a map, a NaN as a key or set element | Not orderable (as in Python). | `PBTuple`. |
| A value nested deeper than 1022 msgpack containers (`PBCodec maxValueDepth`) | The normative limit of `v2.0.0rc2`. Reading deeper data is `PBCorruptionError`. | |
| A root name starting with `__`, written or removed (`removeRootObject:` too, since `proto_db` 2.0.0rc4) | Reserved for the format (the runtime registry's roots). | |
| An attribute name starting with `_`, or `oid`, `atom_pointer`, `context`, `with_`, `has_defined_attr`, or a name the class reserves | The format's rule for records. | |
| A change (`withAll:`, `with:value:`) naming `parents` or `with_parents` | Reserved for new fields by `proto_db` 2.0.0rc4 (format spec "Reserved names", R157, R158: DBObject's parents API). A stored field of either name, written before, still loads, reads and is carried unchanged by a new version. | Another name. |
| A `PBSet` element nested past 1020, a `PBHashDictionary` key or value past 1018 | The bucket tuple around it adds containers; refused when the mutator is called. | |
| A slice bound that is not an Integer or `nil` (including `true`) | Python's `slice.indices` takes `True` as 1; in Smalltalk a Boolean is not a number, and `proto_db`'s own positions refuse `bool`. `tests/unit/list_positions.st` records `proto_db`'s answers next to this one's. | |
| `PBList extend:` of a `String` | Python's `extend("abc")` appends three one-character strings; in Smalltalk a String's elements are Characters, which no format stores. | `appendLast:` for one string value. |

Host subclasses of a mapped class are stored as their base value, as the format spec says.

## Time and time zones

protoST has no IANA time-zone database. Everything below follows from that, and each case is
explicit.

- **Wall clock of a zoned instant (call C7).** The calendar classes signal protoST's own
  `TimeZoneUnavailable` (an `Error`, in protoST's `lib/calendar.st`) when asked for the wall clock
  of an instant-zone `DateTime`, and when asked to build a named-zone `DateTime` from a wall
  clock. They live in protoST `lib/`, which cannot depend on protoBaseST, so this is not
  `PBNotSupportedError`. protoBaseST's own refusals of the same family are `PBNotSupportedError`.
  *Cost:* store a UTC or fixed-offset datetime, or a naive datetime plus the zone's name.
- **A format-4 `["instant", key]` datetime** is read as its UTC instant plus the zone key. It
  orders, hashes, tokenizes and re-encodes exactly. Its wall clock is not available.
- **Instants near the ends of the calendar.** Reading presents the instant in UTC even if its
  wall clock in the zone might fall outside years 1 to 9999. Writing an instant within one day of
  year 1 or year 9999 is `PBNotSupportedError`, because `proto_db` refuses to read such a value
  back. *Cost:* a `datetime.max`-style sentinel in an IANA zone cannot be written from protoST; an
  atom that holds one, written by `proto_db`, can be read but not re-written by protoBaseST.
- **A format-3 `["zone", key]` datetime** (legacy data) is read lazily as a `PBLegacyZoneDateTime`
  (`isLegacyZone` true). Its wall clock and fold are kept. It is never given an offset; every use
  that needs one (hash, order, UTC instant, comparison with an aware value more than the window
  apart, a map with two keys that could conflict) is `PBNotSupportedError` naming the zone.
  Writing it is `PBValidationError`. *Why lazy:* old atoms whose other attributes are fine stay
  readable, and atoms that are never changed are kept byte for byte. `proto_db` would re-encode
  such a value as its instant, which needs a database, so this differs from it on purpose
  (see the conformance vectors, below).
- **Zone keys: a pinned list.** A key is valid when it is in `PBZoneKeys`, the Zone and Link
  names of IANA tzdata 2026e (`tools/gen_zone_keys.py`, committed). The same on every machine.
  A key outside the list is `PBCorruptionError` when read and `PBValidationError` when written;
  a key newer than the release is refused until the list is regenerated. *Cost:* `proto_db` checks
  against its host's tz database. On a host that lacks the backward-link names
  (a host without `tzdata-legacy`; `US/Eastern` is one), `proto_db` refuses those pinned keys. protoBaseST neither refuses nor
  rewrites such keys, because refusing them on write would make it unable to re-save an atom that
  `proto_db` wrote legitimately. Cross-implementation tests use canonical Zone names only.
- **`["zone", key]` inside a `@time`** is a wall clock without a date, fully supported.
- **Python's `str()` of a zoned datetime (Task 11, decision P2-22).** `PBCodec pyStr:` is
  `PBNotSupportedError` naming the zone for a datetime in an IANA zone, in both its forms (the
  format-4 instant, whose wall clock needs a database, and a format-3 `PBLegacyZoneDateTime`, which
  keeps its wall clock but has no offset). Python's `str()` writes the wall clock and the zone's UTC
  offset (`2026-01-01 01:02:00+01:00`). A time in an IANA zone has no offset in Python either, so
  its `str()` is answered. One caller does not refuse: the text of `near[]`'s unknown-key refusal
  lists the keys as `sorted(map(str, keys))`, and a key that is such a datetime is listed by its
  repr (`PBCodec _pyRepr:`: the instant form's `printString`, the format-3 form's
  `datetime.datetime(..., tzinfo=zoneinfo.ZoneInfo(key='Europe/Rome'))`) where `proto_db` lists
  its `str()`, so the refusal keeps `proto_db`'s class (`PBValidationError`). *Cost:* a module
  method that formats such a datetime fails where `proto_db` answers text; the `near[]` refusal's
  text differs in that one key, and its order among the keys may differ (`tests/unit/py_str.st`; the full
  refusal texts for a key of each form in `tests/unit/vec_terms.st`, "a format-3 zoned datetime key is listed
  by its repr" and "an instant-form zoned datetime key is listed by its printString"; the instant form can be
  such a key only in a Dictionary, since a PBFrozenDict refuses it as a map key).
- **The JSON form of a zoned datetime (phase 3, Task 2b).** `PBSemanticJson toJson:` writes a datetime
  as its ISO 8601 text, as `proto_db`'s `to_json` writes `isoformat()`, and is `PBNotSupportedError`
  naming the zone for a datetime in an IANA zone, in both forms, for the reason above: `isoformat()`
  writes the zone's UTC offset (`2026-01-01T01:02:00+01:00`). The same holds for such a datetime as a
  map key (`_key` writes its form). A time in an IANA zone is written without an offset, as Python
  writes it. *Cost:* a semantic answer that holds such a value (a row value, an argument echoed in an
  answer) is a refusal where `proto_db` answers; a replay shows it as a difference, never as a pass
  (`tests/unit/semantic_json.st`, "a datetime in an IANA zone is refused").
- **`TimeSpan`** counts microseconds (protoST's kernel `Duration` counts milliseconds).

## Collections and records

- **Indexed collections are written, queried and paged** (0.3.0, plan Tasks 4a to
  9). Every mutator maintains the collection's `PBEqualityIndex` and
  `PBRangeIndex` indexes in the same step, with the hook order of `proto_db`'s mutator, so one
  sequence of operations gives the same index nodes in both implementations
  (`tests/interop/index_ops_identical.sh`); a format-3 index is rebuilt before the first change;
  `addIndex:`, `removeIndex:` and `validate` are provided. What stays refused: a collection holding
  an index of a kind protoBaseST does not know is read only (`PBNotSupportedError` naming it; see
  the table below). A collection holding a `PBVectorIndex` is written since the vectors phase's V5
  (ruling IQ5a). `extend:` of nothing still answers the receiver, as `proto_db`'s. The term and
  expression language is provided (plan Task 5: `PBTerm`, `PBAnd`, `PBOr`, `PBNot`,
  `PBBlockPredicate`, `PBExpression compile:`): a condition is built, described and evaluated on one
  element. The planner (Task 7) and the query front end (Task 8: `PBField`, `PBQuery`) answer
  conditions with the collection's indexes, and pagers (Task 9: `pagerSize:`, `PBPager`) serve
  pages of one plan, by rank when it offers rank access.
  *Retired (phase 4, Task 8):* "and merged". Until then the index definitions were logged and a
  blind write onto an indexed current merged, running the index work and the extractors in the
  commit's build. `proto_db` rc6 retired the blind-write merge (R11: a collection assigned to a root
  replaces it, compared with the base), so protoBaseST did too; an extractor now runs only in the
  caller (P-C). *Updated (phase 4, Task 13):* in the caller's mutator and in the commit's preparation, which
  computes the keys the reapplication under the root takes (R24, R49; P4-64 to P4-66). Coverage: `tests/unit/idx_merge.st` and `idx_merge_extractor.st`.
- **`PBRepeatedKeysDictionary` is read only.** Its writes are a non-goal (R58, P4-10). The sentence
  about its merge (a new empty one was mergeable, its rebase answering `current` unchanged) is
  retired with the merge (phase 4, Task 8). Across runtimes (phase 4, Task 18, P4-93), rc6's concurrency scenarios
  run in both roles except the six where protoBaseST's side would write one (`rkd_records_compose` in both
  roles, `rkd_key_recreated_keeps_the_exact_form` with protoBaseST as A, the three `rkd_get*`/`rkd_has*`
  scenarios with protoBaseST as B); the four other multimap roles pass, protoBaseST reading the one rc6 wrote.
- **Immutability is by convention** (decision 3). No instance is frozen at run time: a method
  that assigns an instance variable after construction would compile. A test
  (`tests/unit/values_immutable.st`) scans for it. The runtime-only fields are the exceptions,
  none persisted: what a lazy load fills (the oid, the slots and the memo), the saved place, a
  keyed node's order key, an index's parsed key spec, each written once by a compare-and-swap
  from nil on its instance variable (plan Tasks 11 and 12). (The consumed mark of an operation
  log, an `Atom`, is gone with the log: phase 4, Task 8.)
- **Application records.** Accessors only answer the stored value (decision A4). A behaviour name
  that is also a stored attribute, in any implementation, is a defect: a record holding a
  reserved name is refused when loaded (`PBCorruptionError`). There are no generated setters.
- **Positional trees are not subclassable**, as in `proto_db`: a `PBPosNode` subclass is refused
  when registered, built or given to a positional operation. A keyed node class may be extended
  with fields, which every write carries into the copies.
- **Self-referencing records.** A record whose decoding needs the record itself (a map key that
  refers back to it) is `PBCorruptionError` naming its pointer. `proto_db` recurses until Python's
  `RecursionError`. `proto_db` saves every dependent before the record that refers to it, so such a
  record is damaged data or the work of a writer that breaks that invariant.
- *Retired (phase 4, Task 8):* **A mergeable log is a property of the version's history** (D33).
  There is no operation log any more, so no completeness to keep: `proto_db` rc6 retired the
  blind-write merge it served (R11), and protoBaseST with it (`tests/unit/oplog_complete.st` and
  `consumed_d33.st` now test that a reused or rebuilt version replaces the root against its base).
- *Retired (phase 4, Task 8):* **Counted-set logs** used `proto_db`'s op names. A counted set keeps
  no log any more, for the same reason (R11); its concurrent increments compose again through
  its linked version's record of intentions (Task 11, D26), not with a log.

## Transactions and storage

- **Linked collections: what differs from rc6** (phase 4, Task 9; decisions P4-35 to P4-45). The model
  is rc6's (R40-R47, A-7); these differ. (1) A repeated-keys dictionary stays read only (P4-10): its reads
  record `#records`, and no linked version of one is written. (Sets and counted sets have their own units
  since Task 11, lists their positions since Task 12, P4-60.)
  (2) *Retired (phase 4, Task 13):* "a linked write over a collection that holds an index records or
  conflicts on `#whole`". Its intentions are now reapplied from index keys prepared in the caller, as rc6's
  (R24, R49); what still takes `#whole` (an `ivf_flat` vector index, an index class of the application's, a
  format-3 index) is rc6's own rule (R30, B7, B8); an `exact` or `hnsw` vector index is reapplied from the
  vectors the preparation computed, as rc6's (phase 4, Task 14, P4-80). (3) The engine's own maps (a database root's roots and cells) keep no record of
  intentions (P4-36): rc6 keeps one, which here would grow with every commit. (4) A-7 runs in the commit's
  preparation, in the caller, walking the written values, not in the encoder (the saves stay on the round
  runner, P4-47), and only the committing transaction's links record (P4-42); rc6's "saved early"
  variant needs a transaction `save`, which protoBaseST has not (P4-44). (5) *Retired (phase 4, Task 15):* "a pager window
  over a linked version records `#whole` where rc6 records a range"; a window now records rc6's range (P4-84). (6) The commit validates `#rootPresence` by
  class identity with the base value's class, where rc6 compares the type name: a registered name belongs to
  one class, so the two agree, and no application code runs under the root (P4-39).
- **The commit protocol: what differs from rc6** (phase 4, Task 10; decisions P4-46 to P4-52). The protocol
  is rc6's (section 8, R31-R36, R39, R64, R65, A-6); these differ. (1) The pre-pass builds its candidate in the
  caller but does not save it: the round runner, the one writer of the space's storage, saves the candidate's
  maps with the written atoms before it takes the root lock (P4-47); rc6 persists them in the pre-pass. Same
  outcome, same bytes. (2) *Retired (phase 4, Task 19):* "a cluster commit has no pre-pass" (P4-48). A cluster
  commit's pre-pass runs in the caller against the newest committed root the node knows, as rc6's, and its round
  validates by the diff and reapplies under the write permission when its base is another root (P4-94). (3) *Retired (phase 4, Task 15):* "a range
  precondition has no delta validation". Ranges are validated by the diff and fully, as rc6's (P4-84).
- *Retired (phase 4, Task 8 fix round 1):* **An atom has no transaction context** (P4-34 as first
  written). An atom a transaction's factory makes now belongs to that space's storage, as rc6's
  `context`, and a new version of it to the same storage; committing it in another space is
  `PBUserError` ("... belongs to another storage; atoms cannot move between spaces"), as rc6's
  `ProtoUserError`, and so is a saved atom of another storage. Behaviour matches rc6 (P4-34 now
  records the mechanism; `tests/unit/precondition_transactions.st`).
- **Cluster mode only through a coordinator.** A plain storage (`PBFileStorage path:`) refuses a
  directory with `cluster/`, and a space without a coordinator a SpaceRoot that carries a
  `cluster_term` (`PBNotSupportedError`); a cluster node opens its directory with
  `PBFileStorage clusterPath:` and `PBObjectSpace storage:coordinator:` (see Cluster mode, the
  shared tier). `proto_db`'s "held retries" (an immediate retry without backoff under a kept
  permission, `permit_held`) are ported with the cluster round (Task 23). Mixed clusters of
  `proto_db` and protoBaseST nodes are a non-goal (see [Cluster mode](#cluster-mode)).
- **Spaces of format 5 to 8 are written (phase 4, Task 17; decision P4-92), and so are records of formats 5 to 8
  (phase 5, Task 5; decision P5-26).** Every root a space without a coordinator publishes is version 7 or above, as `proto_db` rc6 marks
  every root (R63, `ROOT_WRITE_VERSION` 7, `format.py` 246-262): `PBFormat rootVersionOver:` answers the
  highest of 7 (`PBFormat rootWriteVersion`), the version of the root it replaces and the highest segment
  version the storage wrote (`PBFileStorage >> writtenVersion`: 4, or 5, 6 or 8 once a record of those formats
  was saved; rc6 `written_version`), so a root is never lower than the root it replaces (a version-8 space
  stays 8) and never lower than a record it holds. The publisher
  computes it on the root it reads under the root lock, so a root `proto_db` upgraded after the commit's
  pre-pass is built on, never lowered. `PBFileStorage >> replaceRoot:` refuses a record of a lower version
  than the current root's (`PBValidationError`, nothing written), so no caller of the public publish API
  lowers it. A segment's header is the version of its first record, as rc6 ruling R151 makes it
  (`file.py` `_reserve`): 4 (`WRITE_FORMAT_VERSION`) for format-4 records, and a record of a higher version
  (`PBAtomEnvelope >> formatVersion`, rc6 `record_version`) seals the segment and starts one of its version,
  so a space without such a record keeps the bytes it always had. Since phase 5 (Task 5) protoBaseST writes
  a record with parents (format 5), the registry's records (aliases 22 and 23, format 5), the catalog's
  (24 to 34, format 6, or 8 with an evolved field) and those of the semantic evolution (35 to 39, format
  8), and a record attribute holding `UNKNOWN` or `NO_VALUE` (format 8), byte for byte as rc6 writes them
  (`tests/conformance/rc6_record_writers.st`); until then they were refused naming phase 5 (F28). Until
  Task 17 such a space was read and never written (P4-53, lifted).
  *The semantic layer's writes:* `proto_db` checks what its semantic layer writes at commit
  (`transactions.py` 3580 `_check_semantic_commit`, `semantic/constraints.py` 211 `check_commit`: cardinality,
  enforced invariants, relationship keys, lifecycles, periods, the statements in force); raw writes keep the
  raw rules (`constraints.py` 46-47). protoBaseST ported those checks task by task (phase 5, Tasks 7 to 16); every
  semantic write passes the write gate (`PBSemanticWriteGate`, decision P5-27), which refused each write until the
  task that ported its check: the writes of a transaction's
  semantic session, installs, catalog objects, the acceptance policy, backfills and `PBBoundIntent >> invoke:`.
  Since Task 16 every key of the gate is enabled, and since Task 19 the gate is its table alone (decision P5-46): no
  key is left refused, so none deviates. Task 19 crossed every recorded rc6 refusal of the phase's write cases
  (`tests/interop/semantic_refusals_crossed_part<n>.sh`: the same class and text, nothing written) and mapped every
  rc6 raise a write reaches (`tests/interop/rc6_refusal_map.tsv`); the raises it did not reach are listed in
  [not-done](not-done.md). Installs pass since Task 7 and
  write the semantic catalog since Task 8, which deviates from rc6 in one place (decision P5-30): rc6 recomposes
  the catalog under its commit lock from module declarations; protoBaseST computes every module's item outside the
  space root (a descriptor may be an application's subclass) and, under the root, composes plain items only, so a
  committed list another commit changed gets its items computed outside the root and the commit's lock step runs
  again, where rc6 composes them in place; the parts of rc6's install audit that evaluate keys, invariants or
  identity over stored records refuse under those features' gate texts until Tasks 10 and 11; and, stricter than
  rc6 (decision P5-31), a recomposition under the root that adds to a stored type what the call's audit did not
  read (a requirement, a value type, a key, an invariant, a change of identity or of period) is a retryable
  `PBConflictError`, whose retry audits it, where rc6 commits it unaudited. Entity create, update, link and unlink
  pass since Task 9 (decision P5-32), with rc6's checks and texts, for every type whose writes reach no feature a
  later task ports; they deviate from rc6 in two places: *concurrency within one transaction* (rc6 holds the
  transaction's lock for each of its calls, so another thread's operation, raw write, read, session read, commit or
  abort waits; protoBaseST takes no lock and refuses, with `PBUserError`, every call of another thread while an
  operation runs, and an operation, raw write, commit or abort of another thread while a session read runs, so the
  outcome is rc6's or a refusal and the application serialises its own threads or retries; an outer `Warning` handler
  inside an operation may read the transaction only within a `run:` of it, and never write it; an install or
  catalog change is refused under another thread's claim like any write), and *no class is needed* (rc6 refuses to create
  an entity of a type with no Python class in the process; protoBaseST makes the record of any catalog type from the
  catalog, P5-13, so that refusal does not exist). Relate, unrelate and supersede, with the relationship keys,
  periods, identity, lineages and end indexes they keep, pass since Task 10 (decision P5-33), with rc6's checks and
  texts and the same concurrency as the entity writes. Intents run, and the enforced invariants of entities and
  relationship atoms and the version binding of roles are checked, since Task 11 (decisions P5-37, P5-38), with
  rc6's checks and texts; they deviate from rc6 in three places: *the context is an argument* (an intent's block
  takes its `PBIntentContext` as its first argument, where rc6's method reaches it through `self` and
  `intent_context()`; a record answers no `with_` of its own, so a block changes a record it holds through
  `aContext with: changes on: aRecord`), *a catalog change inside an operation* (rc6 runs `set_catalog_object`
  inside a semantic operation without undoing it with the operation; protoBaseST refuses it there, as both refuse
  `install_module`), and *the root* (rc6 refuses an install audit that evaluates an invariant with the space root
  held at the audit; protoBaseST refuses the install at its call, its compilation being user code too). Two rc6
  rows that wait are refusals here (P5-32, tests/unit/semantic_rows_probed.st): another thread's member iteration
  during an operation is refused where rc6's waits for the operation (both never see the writes of an operation
  that then fails); and an operation's undo log is an empty map of its claim from its start, where rc6 makes it at
  the operation's first write (a session read makes none on either side). Two rows are crossed in part
  (tests/unit/semantic_rows_probed.st). *The retry bound of the extent schedule:* rc6's
  `test_every_committed_count_is_the_count_of_its_own_version_under_any_schedule` runs its 8 creators and 8 counters
  through `run` with its default 10 retries; the probe's protoBaseST half gives them 1000. Measured over six
  schedules on each side (Task 11 fix round 1, retries 1000, attempts counted per actor): rc6 needs at most 6
  attempts, its bodies taking about 10 ms; protoBaseST needs up to 12, its bodies taking about 50 ms. Every conflict
  is a real one, with another commit winning that round: each schedule publishes all its 16 commits (19 versions on
  both sides), so there is no livelock. The difference is in duration. protoBaseST's attempts run in parallel and
  last longer than the first retries' backoff (0.5 to 4 ms, the same `(1, 200)` ms schedule as rc6), so retried
  attempts start again almost together and overlap the next winning commit. rc6's threads take turns under the
  interpreter lock. Ten retries are a budget sized for rc6's timing. The property the row checks is the count each
  commit stored, and the retry budget does not change it. *The written bytes:* `test_the_session_writes_the_plain_workloads_bytes`
  is ported in its session half (a raw write of a cell an operation wrote is allowed, and no `__intentLog` is
  written). Its other half compares the SHA-256 of the bytes rc6's own writer stores for its plain workloads with a
  literal that commit b99285b recorded. That literal is an oracle of rc6's own encoder over its own allocation of
  pages and offsets. protoBaseST writes the same format through another writer, whose byte layout no rule fixes,
  so it has no counterpart. The format's compatibility is checked by rc6 reading the spaces protoBaseST writes
  (tests/interop/st_intent_writes_to_py.sh, st_semantic_to_py.sh).
  Statements, attribution and notes are written since Task 13 (decision P5-39), with rc6's checks and texts. They
  differ from rc6 in two places. *The acceptance policy is set once, before the space's first transaction:* rc6 takes
  it as an argument of the `ObjectSpace` constructor (`accept_policy=`). protoBaseST sets it with
  `PBObjectSpace >> acceptPolicy:`, so it refuses a second policy and refuses a policy after a transaction has begun.
  In both cases the policy cannot change while transactions run. *Another thread's statement or note write is
  refused:* rc6 waits for an operation of another thread, and protoBaseST refuses the write (P5-32). Data extensions
  and the audit of a statement change over the stored data are written since Task 15, as rc6 writes them (below).
  Rule levels, rule exceptions, verified queries, audits and the commit and write reports are written since Task 12
  (decision P5-40), with rc6's checks, texts and records; rc6 reads back and verifies every space they write
  (`tests/unit/rules_reports_to_py.st`). They differ from rc6 in two places. *Another thread's audit or rule
  statement is refused:* rc6's `audit` and statement writes wait for an operation of another thread on the same
  transaction; protoBaseST refuses them (P5-32), and records nothing of them (`tests/unit/rules_reports_p532.st`,
  ordered by futures). None of rc6's rule and audit rows run two threads on one
  transaction: their concurrent rows (an audit against a new entity, two audits of one rule or of two rules, an
  exception against a data write, two violating writes) use two transactions and are crossed as rc6's
  (`tests/unit/rules_reports.st`, and in group and cluster mode `rules_reports_group_*.st`,
  `rules_reports_cluster_*.st`). The four rows whose world accepts a data extension are crossed since Task 15
  (`tests/unit/concept_audit_write.st` and `concept_audit_write_2.st`, `tests/unit/data_modules_write.st`).
  *Entity types as data* (Task 14; decisions D110, P5-14 to P5-17, P5-24, P5-41): `proposeType:...`,
  `reclassify:as:` and the five statement operations of `data_type` pass, with rc6's checks and texts. They deviate
  from rc6 in three places. *No record class* (G3, P5-15): rc6 builds a Python class for a data type from the catalog
  (`semantic/classes.py` `data_class`) and answers a record's type by that class; protoBaseST builds none. Every
  entity record is a `PBEntityRecord` under its type name, a stored one of a type with no class here decodes as a
  `PBOpaqueAtom` (P3-19), and a type is a value of the model, `PBEntityType` (`aSession typeNamed:`,
  `aSession typeOf: aVersion`), the same for a code type and a data type. A program that asks `aVersion class` gets
  the record's class, never the type; `typeOf:` is the question. *The code agreement* (G5, P5-17): rc6 refuses a data
  type named like the type name of a Python class the code of the process registers; protoBaseST refuses one named
  like the type a module class of the space's module directory declares, or a class `PBTypeRegistry` registers,
  with the text naming the Smalltalk class and its module. A module class that is loaded but outside the space's
  directory does not count, as a Python class that was never imported does not. The audit at commit of every rule
  a statement change makes structural is rc6's since Task 15 (P5-42; Task 14 audited only a new type's rules).
  The reclassification is rc6's, its D84 checks (an abstract, complete or disjoint target) included since Task 16.
  The implicit parents of a record read through a plain view are rc6's (G4): they come from the catalog the view
  reads, the declaring transaction's own included, not from a class. One case differs (P5-41 (5), ledger line 244):
  two databases of one space that declare one data type name with different supertypes. A view the space makes,
  which names no database, takes the first catalog that describes the type in the fallback's order; rc6's process
  keeps one class per type name, the one built last (`proto_db/semantic/classes.py:508-551`). Neither lets the
  record's own database decide, and the two part when the databases are read in another order than they were last
  bound; a view through a transaction or a snapshot of the record's database reads that database's catalog, here
  as in rc6 (`tests/unit/same_name_data_types.st`, with rc6 run in both orders).
  Tests: `tests/unit/data_types_write.st` (and `_group`, `_cluster`, `_cluster_code_str`, `_cluster_code_int`,
  `_p532`), `tests/unit/data_types_one_transaction.st`, `tests/interop/st_data_type_to_py.sh`.
  *Migrations, promotion, backfill and data extensions* (Task 15; decision P5-42): `proposeMigration:...`,
  `promote:reason:` and `promote:reason:to:`, `backfill:attributedTo:batch:`, `dryRun:...`, `proposeExtensionOf:...`
  and the five statement operations of `migration` and `data_extension` pass, with rc6's checks and texts, and the
  commit audits every statement change over the stored data as rc6's `audit_transaction` does, first in
  `checkCommit:`. Every rc6 row is crossed step by step with rc6 in the standalone, group and cluster modes
  (`tests/fixtures/migration_cases.json`). They differ from rc6 in four places, none of them in what a write checks.
  *Another thread's write is refused:* as every semantic write since Task 13 (P5-32). *The dry run's spelling:*
  rc6's `dry_run(db, id, as_of=, sample=)` is `aDatabase dryRun: anId asOf: anEntryOrNil sample: n`. *Four rows check
  a property rc6 observes with a Python hook or hypothesis:* rc6's `test_promotion_audit_runs_outside_the_root_lock` and
  `test_the_audit_evaluates_outside_the_root_lock` spy on `rules.evaluate_rule` with `monkeypatch`; protoBaseST checks
  that the audit refuses with the space root held and that the commit audits outside it
  (`tests/unit/promotion_write.st`). rc6's property test `test_read_time_conversion_equals_backfill` draws its rows with
  hypothesis; protoBaseST crosses one fixed set of rows that holds its edges (negative, zero and large quantities,
  empty and non-ASCII labels, updated records) (`tests/unit/backfill_c.st`, as the next row). rc6's
  `test_batches_visit_each_cell_once` counts the calls of `migrations.pending` per cell with `monkeypatch`; it is
  crossed with rc6's own bounds through a test-only block the backfill takes (`onPending:`), and protoBaseST counts
  the calls of its backfill's selections, not those of the completing replacement's check_nothing_left, which rc6's
  count includes. *The schedule tests run actors:* rc6's threaded tests release
  threads with a barrier; protoBaseST starts actors on one Future and retries each write up to 1000 times (the
  actors run in parallel, with no interpreter lock to serialise them), and checks rc6's end state, which no retry
  budget changes (`tests/unit/promotion_concurrency.st`). *The cost of a backfill* (phase-final fix wave, F5;
  measured on DEV12 under load, 1000 records, batches of 100, `tests/unit/backfill_work_counted.st` counts the work):
  a batch took about 1.0 s, of which the selection of its records about 0.33 s (rc6 memoizes a type's migrations
  per session and model, `session._migrated`; protoBaseST computed them, a C3 linearization, for every record, 1.2 ms
  each), the rewrites about 0.43 s and the commit the rest; the completing batch took 11.8 s. The session now keeps
  them as rc6 does (`PBSemanticSession >> _migrationsOf:model:`), the second sort of every cell name at completion is
  gone (`mutableNames` answers them sorted, and answers the dictionary's own key order, with no sort, when no write
  adds or removes a name), and a batch takes about 0.75 s, the completing one 7.8 s. What is left is rc6's own
  shape: per record a read (0.44 ms), the `pending` check (0.68 ms) and the rewrite (2.9 ms); at completion the
  whole family is read twice, as rc6's `backfill_batch` and `check_nothing_left` read it; and each commit that
  changes the migration's state (two per backfill: `backfilling`, then `complete`) audits the statement change, about
  3 s whatever the number of records (the stored and final catalogs verified and compared, as rc6's
  `audit_transaction` does). Each batch's commit also carries the commit-path cost of
  [Semantic writes](#semantic-writes) below.
  *The semantic history verifier and experiment* (Task 18; decision P5-45) are rc6's `history_verifier.py` and
  `credit_experiment.py`, with these differences. The plan draws through protoST's Random (`SerialRandom`), so a
  seed gives a plan of rc6's distribution, not rc6's plan. `--storage memory` is refused, because protoBaseST has no
  memory storage. `--space standalone|group|cluster` and `--dump FILE` are protoBaseST's own. The commit timings
  come from harness-only seams (`_build:on:stamp:`, `_traceCommit:`), and in the cluster mode the build stages read 0
  (the build runs in the cluster round). rc6's verifier, `verify_history` and `reconcile` accept what protoBaseST
  writes and records (`tests/interop/semantic_history_crossed.sh`). The experiment over every enabled write, seeded,
  in the group and cluster modes, is protoBaseST's addition; it is crossed with rc6 step by step and through its
  serial histories (`tests/unit/semantic_history_{group,stale,cluster}_{1,2,3}.st`, `semantic_history_plants.st`).
  A plain write (a root, a mutable cell, a stored record by pointer) commits, and
  rc6 reads it back and verifies the space (`tests/unit/semantic_write_gate.st`). *Older readers:* `proto_db`
  rc4 and earlier refuse a version-7 root; protoBaseST 0.5.0 reads it and refuses to write it, with its
  `writeRefusalFor: 7` text (`tests/interop/v050_refuses_v7.sh`). *The cluster* writes version-7 roots too (Task 19;
  see Cluster mode, acceptor log format 3), and a standalone space protoBaseST 0.6.0 or rc6 wrote is brought into a
  cluster as it is (`tests/interop/standalone_into_cluster.sh`); `PBFormat writeRefusalFor:` is retired. Tests: `tests/unit/root_format7.st`, `tests/unit/write_refused.st`,
  `tests/unit/write_refused_race.st`, `tests/unit/store_replace_root_refused.st`,
  `tests/unit/semantic_write_gate.st`, `tests/interop/rc4_space_to_rc6.sh`, `tests/interop/v050_refuses_v7.sh`;
  the cluster's: `tests/unit/cluster_tier.st`, `tests/unit/cluster_persist_refused.st`,
  `tests/unit/cluster_reads_refused.st` and `tests/unit/cluster_standalone_into_cluster.st`.
- **Framed log files** (the `log` and `roots_log` layers) are read and written by the cluster
  modules (`PBFramedLog`, `PBAcceptorLog`); a space uses the acceptor log only through a
  coordinator (`PBSharedTier`). The acceptor log writes
  kinds 1 to 4 and reads 1 to 6 (it never writes kinds 5 and 6, which belong to `proto_db`'s
  tiered storage), and it is never compacted (`proto_db`'s `RootsLog` rewrites a log over 1 MiB).
  The lock file is named after the real path (`FileReference >> realPath`, as `proto_db`'s
  `os.path.realpath`). A symbolic link loop is refused when the path is resolved
  (`PBUnexpectedError`, nothing created): Python's non-strict `realpath` does not raise on a loop,
  so `proto_db` creates `<loop path>.lock` and then fails to open the log (`ELOOP`, also
  `ProtoUnexpectedError`). Same class, earlier refusal, no stray lock file. A lock held
  elsewhere is `PBUserError` naming the lock file (cluster plan, Review Focus 3), where `proto_db`
  raises `ProtoLockingError`; a log with two hard links is `PBLockingError`, as `proto_db`.
- **The round runner owns the lock retry (CC10).** `proto_db`'s round holds the root lock with
  `root_lock(lock_timeout)`, which blocks the runner's thread. Here neither the round runner nor
  the publisher ever waits (ruling R19): a round that finds the root lock held answers `#locked`
  at once, and the runner schedules the next round with `Future after:` (1 ms, doubling to
  50 ms, `proto_db`'s `_acquire_process_lock` steps). Each queued commit keeps its own
  `lockTimeout` deadline from the moment it was queued, and ends in `PBTimeoutError` with
  `proto_db`'s message once it has passed; `proto_db` measures one `lock_timeout` per round, from
  the start of the round's wait. The committing caller waits only on its commit's `Future`. The
  lock backoff no longer blocks the caller's worker (the deviation that it did is removed, and so
  is that part of K23): the caller's single `wait` is nested in `ensure:` and so still blocks its
  worker, as any `Future` wait inside a block does in protoST, while the worker serves other
  actors. *Cost:* a commit queued while a retry timer is pending starts at that timer (at most
  50 ms later), where `proto_db` would join the round after the one waiting for the lock.
- **Group commit** (`proto_db` D52, ruling R71) is implemented, as `_standalone_round` at
  v2.0.0rc3, which rc4 changes only in the root version, nothing at format 4 (cluster plan Task 22): one round takes every queued commit, saves each one's written
  atoms (a failure is that commit's alone, as each `proto_db` thread saves its own before it
  joins the group), holds the root lock once, reads the root once, builds each commit on the root
  the previous build saved (a build error is that commit's alone), and makes the last root
  durable with one flush and one publish; a failure of the lock, the root read, the flush or the
  publish reaches every built commit (each `wait` re-signals its own copy of the error, as
  `proto_db` raises a copy in each thread), and the step-8 outcome of a failed publish is the
  round's. A commit's own error, a build error included,
  also reaches its caller as a copy (`shallowCopy`: the same class, text and fields, not the same
  object, since a Future's `wait` re-signals a copy), where `proto_db` raises the object itself
  (`transactions.py:1121`). *Cost:* a caller that compares the exception it caught with `==`
  against one it kept (an extractor that records what it raised) finds them different; compare
  class and text. A commit alone in the queue runs exactly the single-commit protocol (the bytes of
  `tests/unit/bytes_pinned.st` are unchanged). The round is a message of the runner actor, so a
  group is what was queued while the previous round ran; `proto_db`'s group is what was queued
  while the previous runner held the group. The R148 change to `transactions.py` (`88ca21d`,
  the `_Ending` marker of a kept permission being ended) touches only the cluster round's kept
  permissions (`_take_kept`, `_keep`, `_drop_kept`, `_run_round`), not `_standalone_round`: it
  has no counterpart here (Task 23 owns the cluster half).
- **One storage failure ends writing through that storage** (`isFailed`), like `proto_db`'s, but triggered by any write error (see decisions, Task 17); reopen
  the space. Reads keep working.
- **Step 8 of a failed publish.** A root at a different epoch is `PBConflictError`, as
  `proto_db`'s `_publish`. A root that reappears at the same epoch, written by a writer that
  ignored the lock, cannot be told from "nothing published"; `proto_db` has the same limit.
- **`newTransactionDo:` commits on a non-local return** (`^`) and aborts exactly when an
  exception unwinds the block (ruling R20b), as Python's `with`. A resumable exception that an
  enclosing handler resumes does not end the block, and the block's writes are committed. This
  needed `Exception >> outer` in protoST.
- **Durability** is always `fsync`; there are no other modes. Windows is untested.
- **A non-aware previous `committedAt`** is `PBCorruptionError` (Python's `max` would raise
  `TypeError`).
- **Origin bytes** of a new database are a version-4 UUID's, as `proto_db`'s `uuid4().bytes`.

## Shapes protoBaseST cannot write

The round-trip tests (design spec 10.2) write a space from protoST and have `proto_db`'s verifier
accept it. The space cannot contain what protoBaseST cannot write:

- a collection holding an index of an unknown kind (read only, ruling IQ5a; a collection holding a
  vector index is written since the vectors phase's V5, `tests/interop/vector_ops_identical.sh`);
- `PBRepeatedKeysDictionary` writes (a non-goal);
- Python-only types such as `demo.erp.AuditNote`, which protoST reads as opaque atoms and never
  re-writes.

Hence the interop round trip compares dumps with `compare_dumps.py --exact` (no normalisation of
the opaque type), and `tests/interop/concurrency.sh` row 13 (a blind write onto an indexed root)
uses a copy of the conformance database in all four runs; from plan Task 4b to phase 4 Task 8
it expected `proto_db`'s merge from protoBaseST too, and since Task 8 it expects rc6's outcome
(the blind write conflicts, R11). Likewise `st_random_ops` covers the four
collections with writes, and `PBCountedSet` since Task 22.

## Reading

- **Opaque atoms.** A record whose type has no registered class is a `PBOpaqueAtom` (D59). It
  answers `typeName`, `tag`, `at:` and `attributeNames`; every other message is
  `PBNotSupportedError` naming the type. A reference to it is written back byte for byte at the
  original pointer; no record of its type is written.
- **Indexes** are decoded and kept (`name`, `keySpec`, `hasMemberTokens`...). Not queried yet.
- **Format-3 collections** are read; a format-3 key-group index is rebuilt with format-4 tokens
  before the collection's first change (a read or a blind write keeps it), and `validate` reports
  a misfiled entry with `PBMisfiledError`, as `proto_db`'s. `rebuilt()` (the repair) is not
  provided. A stale index that must order format-3 zone datetimes (IANA zones, which have no order
  key here) makes the collection unwritable: its first change is `PBNotSupportedError` naming the
  zone.
- **Portable pager tokens and residency** are not provided (in-process pagers are, plan Task 9).
  Snapshot references as bytes (`PBSnapshot >> ref`, `PBTransaction >> snapshotRef`) and as base64 text
  (`snapshotAt:`) are, byte for byte `proto_db`'s `encode_ref` (rc6 parity, phase 1). A reference of kind
  `pager` opens its snapshot, as Python's does; protoBaseST makes no pager token (IQ7). The base64 text
  is decoded by protoBaseST's own decoder, as CPython's `b64decode(validate=True)` does (`QR==` is accepted).
  One difference: the text of a malformed-msgpack refusal names the protoST class of the failure, where
  `proto_db`'s names the Python one (`Malformed snapshot reference: <class>`); that includes a map key that is not a
  str or a bin anywhere in the reference, which both refuse while unpacking (msgpack-python's `strict_map_key`). The
  extra fields are decoded in wire order, and every atom one names is loaded, descending into maps (keys and
  values), lists and tuples, as `proto_db`'s `_probe_atoms` does. The version `v` is accepted as Python's `!= 1`
  accepts it: 1, 1.0 and `true`.
- **Formats 5 to 8** (`proto_db` 2.0.0rc4 to rc6: the features `parents`, `registry`, `catalog`,
  `preconditions`, `semantic_evolution`). protoBaseST reads segments and roots of versions 2 to 8
  (`PBFormat readableVersions`) and writes each segment at the version of its first record (rc6 ruling R151: 4
  for data without a feature, 5 to 8 for a record with parents, a registry or catalog record, an attribution or
  an absence value, decision P5-26), and roots of version 7 or above, never below a segment version written (the `preconditions` feature, Task 17); a segment header or root record of version 9 is `PBNotSupportedError` naming 9. A
  space of version 5 to 8 opens, its root decodes (`PBRootRecord >> version` answers 2 to 8; a
  root of version 2 or 3 answers 2 or 3, where `proto_db`'s `decode_root` answers `max(version, 4)`:
  equivalent on write, as every root protoBaseST publishes is version 7 or above, see Transactions and
  storage), and every record loads at its pointer. *Types of aliases
  22 to 39:* the built-in table has all 40 names (rc6) and the 18 later types have their classes
  (`PBModuleList`, `PBRegistryCatalog` and the 16 catalog records of `catalog.st`): a record decodes to
  its stored state and its required fields are checked when it is loaded, as `Atom` load does. An
  application class declaring any of their names is refused when registered (`PBValidationError`).
  Since phase 5 (Task 5) they are built as rc6 builds them (`withFields:`, `PBModuleList modules:`,
  `PBRegistryCatalog entries:`, `PBAttribution agent:` and `fields:`, with rc6's refusals and texts) and
  written at their format; `with:value:` on one is rc6's `_Immutable` refusal (`PBUserError`). Where rc6's
  keyword arguments cannot express a refusal, protoBaseST words its own: a field given twice in the
  Associations of `withFields:` or `fields:` (`PBValidationError`), and `PBRegistryCatalog new` (rc6's
  `Catalog()` is a Python `TypeError` for the missing keyword; protoBaseST answers rc6's required-field text).
  A record's values are made canonical when it is built (as `PBObject withAll:` does), so a value the codec
  refuses is refused there, where rc6 refuses it when the record is saved. `PBFormat` gives the versions and
  the features of a record. *Value kinds `UNKNOWN` and `NO_VALUE`:* read, ordered, hashed and compared as
  `proto_db` does (ranks 16 and 17); a record attribute holding one is written (format 8; phase 5, Task 5);
  anywhere else (a root, a cell, a collection's element, inside a list, tuple or map) each is refused with
  rc6's texts. rc6's plain `DBObject` takes either in any attribute, as `PBObject` does; the opt-in of an
  attribute (the catalog's `unknown_allowed`) is a check of the semantic layer's writes.
  A key path that reaches one extracts MISSING, so `isNone` matches a record whose field holds one and
  no comparison does: the behaviour of `proto_db` (`terms.py`, `keyspec.py`), not a deviation.
  *Parents:* an atom record may carry the envelope key "p" (keys exactly t, oid, s, or t, oid, s, p),
  only for a type that may be parented (`PBObject` and its subclasses, opaque atoms:
  `PBAtom class >> isParented`): a non-empty tuple of non-empty registry names or references to
  parented atoms, none twice, else `PBCorruptionError` (`atom.py` `_decode_parents`; its order and
  texts: [Errors and messages](#errors-and-messages));
  `PBAtom >> parents` answers it. Records with parents are read and built
  (`PBObject withAll:parents:`, `withParents:`, and `with:value:` keeps them: phase 2, Task 3) and written
  (phase 5, Task 5): the save writes each stored parent before the record and the envelope key p last, as
  rc6's `Atom._save`; a record that is its own parent (by identity or by oid) is `PBValidationError` with
  rc6's text, checked before anything is written for it. Where `proto_db`'s texts for refused parents name a Python
  type (`not int`), protoBaseST names the Smalltalk class (`not SmallInteger`); a duplicate atom parent
  is quoted by its `printString` where Python prints its `repr`.
  *Resolution:* `PBResolution resolve:in:registry:` validates no name, as `resolution.resolve`
  (a name no attribute can have is a miss, checked in the rc6 venv); the item form
  `resolveItem:in:registry:` (`o[name]`) refuses a name that is not a String with `PBValidationError`
  ("DBObject attribute names are str, not …") where Python raises `TypeError` (`dbobject.py:320`):
  protoBaseST signals its own error classes only (decisions P2-7). Through registry names (phase 2,
  Task 5) three more departures stand, each for the same reason: the core of `inherited` (the super send),
  `resolve:in:registry:after:`, refuses a name that is not a String with `PBValidationError` ("attribute
  names are str, not …") where `SuperProxy._find` raises `TypeError` (`resolution.py:662`);
  `invoke:on:call:` refuses a call with arguments to a data default, an attribute or a miss with
  `PBValidationError` ("'<selector>' is not a method: …", "'<selector>' cannot be called with arguments:
  nothing defines it for …") where Python raises `TypeError` calling a value that is not callable, with no
  `proto_db` text; and the refusals of `inherited` read "inherited from <qualname> (registry name '…',
  module '…') …" where `super_proxy` says "_super() called from <code> (<file>:<line>) …"
  (`resolution.py:611-638`): protoST has no `thisContext`, so the view a method receives carries the
  running extension's `PBChainLink` (phase 2, Task 9), and the texts keep Python's structure (no registry
  current; an extension the current registry does not contain; a linearization that does not contain the
  registry name) and name the same things. The running extension is found in the current registry by
  module, qualname and definitions, as Python finds it by its code object, and the walk starts after its
  position there. Python's refusals of `_super()` from a closure, a helper or a generator have no
  counterpart: `inherited` is sent to the view the registry passed the method, which any block inside the
  method may use; a view made by a reader has no running extension, and its `inherited` is `PBUserError`
  "inherited outside a registry method: …" where Python says "_super() must be called directly in the body
  of a registry method; …". The inherited lookup stored in a record is refused by the codec ("PBCodec: a
  PBInheritedView cannot be stored …") where `proto_db` says "Unsupported value type: SuperProxy".
- **The object view** (phase 2, Task 9; the spelling S1, decision P2-1). A record is read through a reader
  (`aSnapshot view: aRecord`), never through the record's class, so `proto_db`'s members-first rule (a
  Python member of the object's class answers before resolution, and a member that hides a definition is
  `ProtoValidationError` at every resolution of the name, R240) has no counterpart: the view's own selectors
  (`PBObjectView`'s and Object's, such as `value` and `record`) hide a definition of their name, which is
  read through `at:` and listed by `aRegistry shadowedNames`, never refused (decision P2-19). They hide an
  own attribute of their name too: a field named `value` is read with `aView at: 'value'`, where Python's
  `o.value` reads the field. A unary send of
  a miss answers nil, as `o.name` does (decision P2-18). The same holds through `inherited` past the
  last definition, and there the two cases part. The read case matches: `this inherited label` answers nil
  where `self._super().label` reads `None`. The call case does not: Python's method calls the replaced
  method, `self._super().label()`, which past the end calls `None` and raises `TypeError` (the `_super`
  docstring, `proto_db/resolution.py:120-121` at `v2.0.0rc6`: "calling ``self._super().f(x)`` past the
  end raises ``TypeError``, as calling ``None`` does"), where protoBaseST answers nil and the method goes
  on, since a unary send cannot tell a read from a call (decision P2-18). A method that may be the last
  definition asks first with `this inherited at: 'label'` (nil past the end), the counterpart of
  Python's `if self._super().label:`. With an argument, `this inherited label: x` past the end is the
  `PBValidationError` above where Python raises `TypeError`. Tests: `tests/unit/object_view.st`
  ("inherited past the end is nil", "inherited at: past the end is nil", "inherited past the end with an
  argument is refused"). `this inherited includes: 'label'` answers what `"label" in self._super()` answers,
  and differs from `this includes: 'label'` where `SuperProxy.__contains__` differs from
  `DBObject.__contains__` (`resolution.py:660-681`, `core/dbobject.py:304-315` at `v2.0.0rc6`), kept as
  `proto_db` has them: besides starting after the running extension (an own attribute is never found), it
  refuses only `oid`, `atom_pointer` and `context` among the API names, so `with_` and `has_defined_attr` are
  looked up (false unless a parent node holds such a field) where `this includes:` answers false for every API
  name; and a `PBValidationError` raised while walking (a descriptor's refusal) answers false, where
  `this includes:` signals it (no descriptor of phase 2 refuses while walking, so no case shows it yet). The
  refusals of the running extension and of the linearization are signalled by both, as `_super()` raises them
  before the proxy exists. Tests: `tests/unit/object_view.st` ("inherited includes: …"),
  `tests/unit/descriptor_resolution.st` ("inherited includes: a field passed over …"). An extension class's definitions are ordered by
  selector code point, not by declaration (protoST keeps no method order); no answer depends on that order.
  A class-side method that is not a definition (a keyword or binary selector, a name starting with `_`) is
  refused, where a Python extension class may hold private helpers. A module class is compiled when a registry build needs its
  module name, as `proto_db` imports a listed module then; a broken class, or two classes of one module name,
  is refused at that point with the prefix "Database '<db>' lists modules this process cannot load: ", its
  class kept (`PBValidationError`), where `proto_db` raises the module's `ProtoValidationError` unprefixed
  (it adds a note naming the module path, `registry.py:736-738`) and prefixes only a failed import
  (`ProtoNotSupportedError`). Any other `Error` a listed module's classes signal while compiled (a method
  referring to a global that did not load) is `PBNotSupportedError` "Module '<m>' cannot be compiled from
  <class>: <error>", prefixed alike, as `proto_db` refuses an import that raises. Python never imports an
  unlisted module's file, whereas every loaded module class is in the image: a build reads the other classes'
  `moduleName`, `extensions`, `typeName` and `supertypes` without compiling them, and a class that signals
  there is taken to declare nothing, so only a database that lists its module meets the error. A class whose
  `moduleName` signals cannot be tied to a name; the refusal of a listed module that no class declares names
  it as possibly that module's class, where Python names the failed import of that module itself. Tests:
  `tests/unit/module_spelling.st` ("a database that does not list a module whose class signals builds its
  registry" and the checks around it). *Cost:* a module that names a
  definition like a view selector is read through `at:` only. The acceptor log of
  log format 3 is read and written since phase 4 Task 19 (see "Acceptor log format 3" below). The resolution is `PBResolution` (phase 2: C3 over object parents and registry
  names, positions `{k. j}`, the super-send core), the module declarations and the registry built from
  them are `PBModuleDeclaration` and `PBRegistry` (Task 4); the registry roots are read as registry
  state (`PBRegistryRoots`, `PBModuleList >> entries` and `names`, `PBRegistryCatalog >> at:` and `names`,
  Task 6) and a snapshot builds its registry from a directory it is given (`PBSnapshot >> registryFrom:`,
  below; `PBSnapshot >> registry` builds it from the space's own directory, Task 9), records are read
  through the object view in the Smalltalk module spelling (Task 9), and a transaction resolves through
  its space's binding (Task 9a, below); the registry of
  record classes is process-wide, as `proto_db`'s. The cluster wire
  carries a root of format 5 to 8 with its version, as a fifth item (protocol 16, Task 19; 17 since Task 20). Tests:
  `tests/conformance/rc6_formats_read.st` (the seven rc6 spaces and the frozen v6 space),
  `rc6_framing.st`, `rc6_parents.st`, `tests/unit/envelope_parents.st`. *Contents:* `PBNotation` dumps the ten
  database sections and the frozen space as the manifest's `contents` (kinds `registry`, `catalog`, `parents`
  beside `attrs`; `tests/conformance/rc6_contents.st`), and `PBHistoryEntry` / `PBSnapshot >> attribution`
  answers the stored attribution (`PBDatabaseRoot >> attribution`; a value that is not an Attribution is
  `PBCorruptionError`, naming the class protoST gives it, as `proto_db` names Python's: the class names differ
  and the sentence is the same). The three roots of `legacy_database` that hold a format-3 zone datetime stay
  the expected refusals of rc4's edition (design 4.3).
- **Declarations (S1-D)** (phase 2, Task 9d; decision P2-11, the spelling the maintainer approved; P2-15). Python
  declares a type with a class body (`class Order(DBObject): __type_name__ = ...; number = Field(int)`); protoBaseST
  with an extension class answering `typeName`, `supertypes`, `entity` and `descriptors`
  ([reference](reference.md#declarations-descriptors-intents-invariants-and-type-declarations)). What differs, by
  design: *names*: the entity fields are keyed by the catalog's names (`label`, `key`, `validity`), not Python's
  dunders (`__label__`), and Python's type objects are replaced by the catalog's value kinds (`'decimal'`,
  `'date'`); `Certified(by, on)` is `PBDeclarationChecks certifiedBy:on:`; a descriptor is named when it is built
  (`named:`), so the where of its refusals names it (`Field 'number', unit: ...`, where Python's unnamed descriptor
  says `Field, unit: ...`), and `proto_db`'s refusal of one descriptor object declared twice under two names
  becomes the refusal of a descriptor answered by a class-side method of its own; an intent's where is `intent
  '<name>'`; a validity is "a PBValidity (PBValidity start:end:kind:)" where Python says "a Validity(start=...,
  end=..., kind=...)"; a required argument missing is refused as nil (`a non-empty str, not None`) where Python
  raises `TypeError`; an unknown entity field is refused, where a Python class may hold any other dunder. Renamed in
  the refusal texts, the rest of each text being Python's: `Role`, `Relationship` and `Relation` are
  `PBRoleDescriptor`, "a PBRelationship subclass" and `PBRelationDescriptor` ("a PBRoleDescriptor is a role of a
  relationship; declare the class as a PBRelationship subclass, or use PBRelationDescriptor"); "the class X is not a
  type declaration" stands for Python's "... is not a semantic class with a declared __type_name__"; an intent
  parameter's type refusal drops "a type of Field" and "(declare it with parameters=)", which name Python spellings;
  a field's value_type is "one of [...] or a PBEnum" where Python says "or Enum(...)"; a period bound declared
  otherwise is to be declared "as PBFieldDescriptor named: 'valid_to' type: 'date'" where Python says "as
  Field(datetime.date)", the rest (the kind, "(a date)", the repr of the other declaration) as Python's. A
  class-side selector starting with two underscores is no definition and is not refused: protoST does not list it
  (`Behavior >> selectors`), where Python refuses `__init__` or `__extends__` as a data name ("a name starting with
  '_' is not a definition"); a selector with one leading underscore is refused as Python refuses it. *No
  callable Computed*: a block is refused where `proto_db` accepts a lambda and catalogues it as Python-only
  (`languages: ['python']`, R276): a callable cannot be catalogued for another language, so S1-D takes a text or a
  tree, and, for a value defined in Python, `PBComputedDescriptor named: aName languages: #('python') with:
  options`, whose catalog item is rc6's Python-only item (spelling S3-P, decision P3-11; phase 3, Task 7).
  *Python-defined values* (decision P3-4): reading a computed value that `proto_db` defines with a Python callable
  answers the callable's result in rc6 (deal 1's `python_expected` in the model track's python-rule database reads
  `6000.0`; the three rc6 fixtures `acme_lambda_total`, `acme_via_python` and `acme_deep_python` read 6, 5, 5, and 6
  and 12 through expressions that reach one); protoBaseST runs no Python, so the read is `PBNotSupportedError`
  "The computed attribute '<name>' of '<type>' is defined in Python; protoBaseST does not evaluate Python", raised
  at evaluation only (never at install, describe or resolve), also when an expression reaches the value through
  another computed attribute, whose read then names the Python-defined one
  (`tests/interop/rc6_python_computed.sh`; deal 1 itself, read as an entity version of the database's semantic
  session, refuses with the same text, plan Task 12a, and so does a semantic query that selects it, where rc6
  answers one row of `6000.0`, plan Task 14a, and an aggregate over it, where rc6 answers the sum `6000.0`, plan Task
  14b). *Semantic queries* (plan Tasks 14a and 14b, decisions P3-23 and P3-24): `since`, the refusals
  before reading, `diagnostics` and every caveat are rc6's (Task 15, P3-25), except that a `since` that is no
  reference quotes the decoder's refusal with protoST's class name (`Error` for rc6's `ExtraData`, as snapshot
  references above), and a session reads a snapshot, so no `since` compares a transaction's own catalog; an
  answer's `explain` and
  `terms` are protoBaseST's own (the plans and terms rc6's tests read are compared equal in
  `tests/unit/semantic_query_shape.st` and `semantic_query_aggregate.st`). Aggregates and `group_by` answer as
  rc6's. *Entity versions* (plan Task 12a, decision P3-19):
  `PBEntityReader attribute:of:` reads as rc6's `Operations.attribute`; an intent read off a version answers a
  `PBBoundIntent`, as rc6's answers a bound intent (plan Task 19, decision P3-37), whose `invoke:` runs the intent in a
  session over a transaction and is refused through a snapshot (phase 5, Task 11). *The model view* (plan Task 19, decisions P3-37 to P3-41): an entity version answers its
  catalog's names as unary messages (S3-A, P3-27), and a misspelt name raises `MessageNotUnderstood` where a
  registry view answers nil (P2-18) and rc6's version reads `None` (`record[name]`). A name the catalog does not
  describe but the version's registry defines for its record (a module's method, a data default) is answered as rc6
  answers it (decision P3-46, plan Task 20), with these differences, checked against rc6's answers by
  `tests/unit/entity_registry_names.st` (`tests/interop/py_rc6_registry_names.py`): `aVersion at: 'label'`
  answers the method itself, unbound (a `PBExtensionMethod`), where rc6's `version['label']` is a bound method
  (run it by sending the unary message); a keyword message is answered only when it names a module's method (a
  data default or a stored value sent a keyword is `doesNotUnderstand:`, where Python calls the value and raises
  `TypeError`); and a method is answered only at the arity its block takes (`deal label: 3`, or a keyword method
  sent unary, is `doesNotUnderstand:` and `respondsTo:` answers false, where rc6's `deal.label(3)` raises
  `TypeError` and `deal.read_data_file` reads the bound method). A name that is also a message of `PBEntityVersion` or `Object` (`record`,
  `entity`, `cell`, `notes`, `value`, ...) is read with `at:`, where rc6 reads such a name only with `version[name]`
  too. `cell` answers the cell name, `entity` the handle (P3-39). The class side `describe:` of a type declaration takes a
  `PBSnapshot` and words rc6's refusal with the Smalltalk class (P3-41). A role is navigated as rc6's `Operations.navigate` navigates it (plan
  Task 12b, decision P3-20), a one end bound by lineage (D111) included, which follows the member of the lineage
  that holds at the session's date (plan Task 13); the members of a many end are a `PBMembers`, which
  answers Smalltalk's collection messages (`size`, `isEmpty`, `notEmpty`, `first`, `do:`, `includes:`, `collect:`,
  `select:`, `detect:`, `detect:ifNone:`, `allSatisfy:`, `anySatisfy:`, `inject:into:`, `asArray`, `at:`) where
  rc6's `Members` answers Python's (`len`, iteration, `in`, an index); `first` of an end that holds no members is
  `PBUserError` 'The end holds no members', where Python's `next(iter(members))` raises `StopIteration`. A
  version-bound reference is a map of exactly the keys `entity` and `version` (`PBExpressionEvaluator
  _isBoundReference:`, rc6's `follow`), also where rc6's `version_of` takes any map whose `entity` is a handle: no
  stored value tells the two apart, since rc6's writer stores a binding with those two keys only (finding 12b #5). *Positions* (decision P3-21): `at:`
  takes a 1-based index, where rc6's takes a 0-based one and counts a negative one from the end; protoBaseST has no
  position from the end (0 and a negative index are out of range). Its refusals are rc6's `PBValidationError`
  texts with the index as the caller passed it: "List position <i> out of range for a list of <n>" and "A list
  position must be an int, not <Python type name>", so rc6's and protoBaseST's texts name the same number for the
  same index passed, but not for the same member (rc6's `quotes[1]` is protoBaseST's `quotes at: 2`). On an end
  that holds nothing rc6 raises Python's `IndexError` (whose text is the index), which has no counterpart:
  protoBaseST refuses as a list of 0 does ("List position 0 out of range for a list of 0", or the type refusal);
  checked by `tests/unit/entity_read_roles.st` (rc6's answers, the `IndexError`'s class and text, recorded by
  `tests/interop/py_rc6_members_position.py`). Read
  at a session date (`validAt:`, plan Task 13), a many end gives the members whose period holds then, and rc6's
  `Members` indexes them as a Python list (`list(self)[index]`), so past the last of them rc6 raises `IndexError`
  ("list index out of range"), again without a counterpart: protoBaseST refuses with P3-21's text, the count being
  that of the members that hold (`tests/unit/valid_time_read.st`, rc6's answers recorded by
  `tests/interop/py_rc6_valid_time.py`). *Retired (phase 5, Task 14, G4):* "a record read outside a semantic
  session (an object view) gets no implicit parent, where rc6 gives one to every instance of a semantic class"; a
  plain view now gives it its type's implicit parents, its inherited lookups included (P5-16, P5-41;
  `tests/unit/entity_registry_names.st`, `tests/unit/data_types_write.st`). A record decodes as an opaque atom whatever the catalog says, so a cell's record
  that is not of a type of the version's catalog is refused by `versionAt:` with rc6's text naming the opaque
  atom's class as the last part of its type name (rc6 names the Python class, usually the same word). The texts
  are equal whenever the Python class's name is the last part of the type name, as in every module rc6's tests and
  the corpus use, so `tests/interop/rc6_refusal_texts.tsv` has no row for it; one is added the first time a case
  differs (finding 12a M1). *Intents*: the parameters are declared (`parameters`), never read from a signature, so Python's
  refusals of positional-only, `*args` and `**kwargs` parameters have no counterpart; the block's arity follows
  S1's argument rule. Every parameter is required and may be given positionally or by keyword, so a Python
  intent's defaults and keyword-only parameters (`missing a required keyword-only argument`) have no counterpart.
  A call through a view binds as `inspect.Signature.bind` does, with its texts (`missing a required argument`,
  `too many positional arguments`, `multiple values for argument`, `got an unexpected keyword argument`, each
  after `Intent '<name>': `; checked against rc6 by `tests/conformance/rc6_method_answers.st`), for the calls a
  message can express: the first argument positional, the other keywords by name. A call with no positional
  argument and keywords, or with more than one positional argument, cannot be sent. A selector that repeats a
  keyword, which no Python call can express, is refused with its own text (`the keyword 'price' is given twice
  in #add_line:price:price:quantity:`). The receiver has no parameter name, so a keyword `self` is an unexpected
  keyword, where Python's `IntentInvoker.__call__` raises a `TypeError` naming itself (both
  `tests/unit/acme_modules.st`). *Relationship types*: Python's class is a relationship when it subclasses `Relationship`
  (`classes.py:265`), and `validity` without `identified` is accepted only when a base is a Relationship subclass
  (`:277`); protoBaseST takes a type's `supertypes` for its bases, so a type is a relationship when it is a
  `PBRelationship` subclass or a supertype is a relationship type, and the same rule refuses `validity` with Python's
  text (both checked against rc6 in `tests/unit/declarations.st`). A supertype is a relationship type when some
  loaded extension class declares it as one; a supertype no loaded class declares is not one, the conservative
  reading (Python cannot name a base it has no class for, so no rc6 case pins it: not verified). *Values*: a
  computed value and an aggregate's value are evaluated when read (phase 3, Tasks 7 and 12b; decision P3-20, which
  ends P2-15), as rc6 evaluates them (`tests/unit/descriptor_resolution.st` against the computed vectors); a cell
  the expression reaches is read through the snapshot or transaction the read runs in, which an object view and a
  semantic session give, where rc6 reads through the reader in force (a context variable); a record read under a
  registry alone reaches no cell, as rc6 without a reader; an intent reached through a view is refused, as
  `proto_db` refuses one called off a semantic session, the type name being the record class's (a parented
  `PBObject`'s is `proto_db.core.dbobject.DBObject`), and it runs in a session over a transaction (phase 5, Task 11). *Order*: the elements of an
  extension are the `descriptors` Array's order, the selector definitions follow in code-point order; Python's
  are the class body's order. *Tests:* `tests/unit/declarations.st`, `tests/unit/descriptor_resolution.st`,
  `tests/conformance/rc6_catalog_modules.st` (the catalog fixture's items equal rc6's),
  `tests/conformance/rc6_catalog_resolution.st` (the resolution of the catalog fixture's descriptors equals rc6's,
  on the recorded cases), `tests/interop/rc6_corpus_module_items.sh` (code items compared with rc6's
  `module_contributions`).
- **A reader's registry: no process cache, no remembered failure** (phase 2, Task 6; spec 4: no mutable
  process-wide state; decision P2-17 (b) and (c)). `proto_db` caches registries per process by the set of module names
  (R257, `registry.py:925-976`), so two snapshots, transactions or spaces of one list share one `Registry`,
  and it remembers a build that failed because a module could not be imported (R202, `:963-966`): later
  attempts fail at once, and their text ends "; ObjectSpace.reload_registry('<db>') retries it" until a
  reload forgets the failure. protoBaseST keeps neither. `PBSnapshot >> registryFrom:` keeps the registry it
  built for that snapshot only (with its directory); another snapshot, or another space, builds its own,
  equal in every answer (`=`) but not the same object. A failure is not kept anywhere: every call builds
  again, so a module whose Smalltalk version is loaded later is found by the next space made (a space's
  directory is built once, when it is made: `PBObjectSpace >> moduleDirectory`), and the refusal's
  text never carries the remembered suffix. The refusal itself reads "Database '<db>' lists modules this
  process cannot load: Module '<m>' has no Smalltalk version in this image: …" where `proto_db` says "…
  Module '<m>' cannot be imported from '<path>': No module named '<m>'" (decision P2-3: the cause differs,
  the structure and the module named are the same; `tests/interop/rc6_missing_module.sh`); the error
  answers `listedModules` where `proto_db` sets `listed_modules` (Task 9a). The rc6 tests that observe the
  cache or the remembered failure are `n/a deviation: P2-17` in `registry_checklist.tsv`. *Cost:* each
  snapshot that needs a registry builds one (a load order and the chains of its modules), where `proto_db`
  builds one per list per process; a failing build is retried, and fails again, on every call.
- **Intent equality and extension subclasses** (phase 2; decision P2-24). `proto_db` compares an intent by
  identity (it is the decorated function), imports a module once and caches a registry per module set, so the same
  declaration is one object and two declarations are never equal. protoBaseST evaluates an extension class's
  `descriptors` again on every registry build, and a closure has only identity, so an intent records the class
  that declared it (`PBIntent >> origin`): two intents are equal when they have the same name and element and the
  same declaring class, or, when neither has one, the same block. Two builds of one list therefore build equal
  registries, as rc6's cached registry is equal to itself. *Recompile gap:* a class whose `descriptors` is
  recompiled with a different block but the same spec keeps answering intents equal to those built before, where
  Python, after a reload, has a new function that equals no earlier one; it is observable only between a registry
  a program kept from before the recompile and one built after it (no registry is cached, P2-17), the trade
  `PBExtensionMethod` already makes for a recompiled class-side method. *Subclasses:* rc6 refuses an `Extension`
  subclass whose bases are not `(Extension,)` and reads a class's declarations from its own `__dict__`
  (`semantic/classes.py` `_extension_class`, `prepare_semantic_class`); a protoST subclass would inherit its
  superclass's `descriptors` and re-declare them, so an extension class or type declaration that is not a direct
  subclass of `PBExtension` or `PBRelationship` is refused when a registry is built ("Module '<m>', extension class
  <C>: an extension class is a direct subclass of PBExtension or PBRelationship, not of <S>; a subclass would
  inherit its superclass's declarations", and for a type declaration "; a type declaration names its supertypes
  with supertypes (here <C> class >> supertypes ^ #('<type name>'))"). For an extension this is rc6's rule with a Smalltalk text; a Python
  semantic class may subclass another semantic class (its bases become supertypes), which protoBaseST spells with
  `supertypes` instead (P2-21 (a)). *Tests:* `tests/unit/registry_equality.st`, `tests/unit/declarations.st`.
- **The module `base`: `read_data_file`** (phase 2, Task 10; the read since phase 4, Task 21, decision P4-99;
  `src/protobase/modules/base.st`). `PBBaseModule` declares `base` as `proto_db`'s `modules/base.py` does (no
  dependencies, one extension of the registry name `base`, one definition `read_data_file`), and
  `PBDataFile` runs its checks in its order with its texts: the asking module (R208), the module in the
  registry ("read_data_file(): module 'm' is not in the registry ('base', 'm')", the key as Python's tuple),
  its directory, and the path (not a non-empty str, a NUL character, absolute in POSIX or Windows form, a
  real path outside the directory: `base.py:123-150`'s texts, compared whole in `tests/unit/base_module.st`
  with the texts recorded from rc6). It then reads the file as `proto_db` does (`base.py:153-200`): opened
  without blocking (`#(#read #nonBlocking)`), refused unless the open file is a regular file, its real location
  taken from the descriptor (`BinaryFile >> realPath`; where that is `nil`, the real path after the open,
  accepted only when `isSameFileAs:` says it names the file opened) and checked again, and the content read
  from that descriptor. A missing file raises the open's `FileDoesNotExist` (Python's `FileNotFoundError`), and
  any other failure of the open its `FileSystemError` (Python's `OSError`): the class is protoST's, the moment
  the same. *Retired (phase 4, Task 21; P4-99):* the `PBNotSupportedError` that refused every path after the
  checks until protoST gave an open file's type, real path and identity (P2-4;
  [proposals/2026-12-19-protost-open-file-identity.md](proposals/2026-12-19-protost-open-file-identity.md)).
  Six more differences, each because the Smalltalk cause differs. (1) The asking module is found through
  the views the registry passes to methods, since protoST has no `thisContext`: a view a method runs on
  knows the view the message was sent to (`PBObjectView >> _caller`), and the walk skips frames running a
  definition named `read_data_file`, as `_asking_module` skips frames whose code is one. Such a view answers
  its running extension only while its method is active (it is marked returned in an `ensure:`), so a
  receiver that escapes its method (a method that answers `this`, a bound method's `receiver`) asks as no
  method once the method has returned, and `read_data_file` sent to it is `PBUserError`, as in `proto_db`.
  What remains: a helper that a method calls with its receiver *during* the method asks as that method,
  where `proto_db` stops at the helper's frame and raises `ProtoUserError`
  (`test_read_data_file_needs_a_registry_method_or_an_explicit_module`, `o.via_helper()`; only the immediate
  sender, which needs `thisContext`, tells the two apart); and a view a method makes of another record through
  a reader and sends `read_data_file` is `PBUserError`, where `proto_db`'s walk follows the call stack and
  asks as the running method (not reachable through the public API today: it needs the private `_reader`).
  (2) A call outside a registry method is `PBUserError` "read_data_file called outside a
  registry method: pass module: to name the registry module whose data file it reads", where `proto_db`
  names the calling code, "read_data_file() called from <qualname> (<file>:<line>), which is not a registry
  method: pass module= …". A reader with no registry is `PBUserError` "read_data_file() called with no
  registry current", `proto_db`'s text, checked first as `proto_db` does; it is reached only through
  `PBDataFile read:for:keywords:`, since a send to a view of a registry name needs a registry before base is
  found. (3) A module's directory is its class's `dataDirectory`, not the directory of a
  Python module file: none is `PBNotSupportedError` "read_data_file(): module '<m>' has no directory (its
  module class declares no dataDirectory)", where `proto_db` says "(its Python module '<p>' was not imported
  from a file)"; `base` declares none, where `proto_db`'s `base` reads from its package directory, which
  holds no data files. (4) A keyword `read_data_file` does not take is `PBValidationError`
  "read_data_file() got an unexpected keyword argument 'x'", where Python raises `TypeError`
  "Base.read_data_file() got an unexpected keyword argument 'x'" (the text differs: no qualname). (5) A
  Symbol path is not a str and is refused as one. (6) The real path follows CPython's non-strict
  `os.path.realpath` through `FileReference >> realPath`; where that signals `FileSystemError` (a
  symbolic-link loop, a component that cannot be examined), `PBDataFile realPathOf:in:` resolves component by
  component and keeps a component it cannot resolve unresolved, as `posixpath.realpath` keeps a link of a loop
  (`data/loopa`, `data/loopa/../../../outside/secret.txt` compared with rc6 in `base_module.st`). Not
  verified: a symbolic link whose own target passes through a loop is kept unresolved as a whole, where
  CPython resolves its target up to the loop; the containment answer can then differ (the not-supported
  refusal where `proto_db` says "leaves the directory"), and either way nothing is read.
- **The space binding: the mismatch and the fallback name Smalltalk entry points** (phase 2, Task 9a;
  decision P2-12). The mismatch keeps `proto_db`'s text and structure (`transactions.py:1098-1102`) with its
  one recovery spelled for Smalltalk: "Database 'db': registry built for modules ['base', 'm1'] but the
  database lists ['base', 'm1', 'm2']; there is no automatic rebuild: call PBObjectSpace >> reloadRegistry:
  'db' to rebuild it", where `proto_db` ends "call ObjectSpace.reload_registry('db') to rebuild it"
  (`tests/interop/rc6_binding_mismatch.sh` compares the rest whole). The fallback's refusal names the
  Smalltalk readers: "A record viewed through the space (PBObjectSpace >> view:, which names no database)
  needs a registry, and the databases of this space list different modules ('a', 'b'): view it through a
  transaction or a snapshot of the intended database (PBTransaction >> view:, PBSnapshot >> view:)", where
  `proto_db` says "A loaded object (read through this space's shared atom cache, which records no database)
  needs a registry outside any block, … resolve it inside a transaction or a block (with tr:, Database.run,
  with snapshot:) of the intended database" (`transactions.py:1465-1469`): protoBaseST has neither a shared
  atom cache that records no database nor reader blocks, so the cause and the remedy are those of its own
  API. Both answer `listedModules` where `proto_db` sets `listed_modules` (the fallback's `PBUserError`
  sets none, as `proto_db`'s). *Cost:* a program that matches `proto_db`'s remedy text does not match.
- **Resolution names its reader: no reader blocks, no registry kept by an object** (phase 2, Task 9a;
  decision P2-14). `proto_db` decides the registry of an object by the code doing the resolving (R201): an
  object created, derived or loaded in a transaction resolves with that transaction's registry for life
  (its `context`), a loaded object with the current reader block (`with tr:`, `Database.run`, `with
  snapshot:`, `contextvars`), else with the space's fallback; `_check_block` refuses an object of one
  database resolved inside a block of another whose list differs (`ProtoUserError` "An object of database
  … resolved inside a block of database …"). protoBaseST records name no transaction and there is no
  current reader: every lookup goes through a view that names its reader (`aTransaction view:`,
  `aSnapshot view:`, `aSpace view:`; decision P2-1), so the registry is always the named reader's, whatever
  transaction loaded or made the record: a transaction's view resolves with its binding's registry (the
  mismatch when its list was never adopted), a snapshot's with the registry of the version it reads (an as-of
  read, which never binds), and the space's own view with the fallback. The fallback, `proto_db`'s registry for
  an object resolved outside every reader block, is reached only through `PBObjectSpace >> view:`, the one
  reader that names no database; its refusal when the databases of the space list different modules is the
  bullet above. `_check_block` has nothing to check and is not ported; one record
  viewed through readers of two databases resolves with each reader's registry
  (`test_a_shared_record_resolves_by_the_reader_whatever_the_load_order`). The rc6 tests of reader blocks
  are `n/a` (Python-only API) in `registry_checklist.tsv`. *Cost:* a record of a transaction resolved
  through another database's reader uses that reader's registry, where `proto_db` refuses it inside a block
  or uses the record's transaction outside one.
- **reloadRegistry: invalidates nothing** (phase 2, Task 9a; decision P2-13). `proto_db`'s
  `reload_registry` drops every registry of the database its process cache held, so that later snapshots,
  installing transactions and later bindings build fresh for that database (`_reloaded`, R243). protoBaseST
  has no process cache (P2-17): every snapshot already builds its own registry, and the reload's fresh build
  is the new binding's registry, so there is nothing to invalidate; no failed build is remembered either, so
  the reload has no failure to forget. `test_reload_registry_invalidates_every_cached_registry_of_the_database`
  is `n/a deviation: P2-13` (a space adopts its own installs since phase 5). *Cost:* none in answers: a snapshot after a
  reload resolves with an equal registry, not the identical one.
- **The root record refusal** is `proto_db`'s `decode_root` sentence ("Undecodable root record"),
  without protoST's MessagePack detail. `proto_db` keeps that detail only as `__cause__`, and
  protoST has no exception chaining. *Cost:* a corrupt root is harder to diagnose.

## Conformance vectors

**Two editions.** `tests/conformance/` holds the vectors of `proto_db` `v2.0.0rc4` (this directory, protocol 14,
what protoBaseST writes: format 4) and, beside them, those of `v2.0.0rc6` (`tests/conformance/rc6/`, digest
`dbba65a2...`, 250 listed files: formats 5 to 8, protocol 17), vendored by `tests/conformance/fetch_vectors.sh rc6`.
They are two copies because rc6 changed the bytes of `cluster/messages`, `database/`, `legacy/`, `parents/`,
`polyglot/`, `registry/` and several `invalid/` files, so the rc4 copy cannot be replaced in place. rc4 stays for
the format-4 writes and as decode-only history of protocol 14: since Task 19 its message frames are
read at their recorded version (`PBClusterMessage decodeRecorded:protocol:`, `tests/conformance/messages.st`). Since
Task 20 (protocol 17) rc6's frames are the message vectors: each decodes as a receiver decodes and re-encodes byte for
byte, and each invalid `message-*` vector is refused for its own fault with rc6's text (`messages.st`,
`rc6_invalid.st`). A test selects the edition with
`Vectors edition: 'rc6'` (tests of rc6 sections are `tests/conformance/rc6_*.st`); `tests/conformance/rc6_sections.tsv`
assigns every rc6 manifest section to a phase and to the test that checks it. The seven `*_model.json` files rc6's
canonical-form vectors take as input are not listed by `vectors.sha256`; their digests are pinned in
`rc6_vectors_listed.st`. The alias check of the rc6 edition is equality with `PBTypeRegistry builtinNames` (40 names); rc4's 24 names
stay a prefix check, as the table is append-only. `tests/conformance/rc6_records.st` decodes the nine one-record
vectors of the manifest and checks their features and versions with `PBFormat`. `tests/conformance/rc6_values.st`
runs the value, depth, invalid (layer value), order, hash and token runners of rc4 under the rc6 edition (the
runners are imported, never copied). The hash and order of ranks 16 and 17 have no vector: they are pinned in
`tests/unit/absence_values.st` and re-checked against `proto_db` by `tests/interop/rc6_absence_hashes.sh`.

**Resolution vectors are recorded, not vendored.** `proto_db` ships no resolution vectors at `v2.0.0rc6`: its
manifest has no resolution section, and the `parents_database` and `registry_database` sections hold the records
and contents of two spaces, not the answers of a lookup. Phase 2 therefore records them from rc6 itself:
`tests/conformance/fetch_resolution_vectors.sh` runs `tests/interop/py_rc6_resolution_vectors.py` in the rc6
venv and writes `tests/conformance/vectors-resolution/cases.json` and `cases.sha256` (65 cases, digest
`ffcd9274…`, pinned in the script). The cases are rc6's linearizations, lookups (position, kind, value, module)
and super positions for one case or a few per rc6 test that `tests/unit/registry_checklist.tsv` defers to Task 3,
4 or 5, plus the two vector spaces read through a copy: `parents_database` without a registry and with the
conformance modules, `registry_database`'s catalog objects with the database's own list. The modules mirror
the rc6 tests' fixture modules with methods reduced to a marker (a method is compared by its position and
module only); the conformance modules are `registry_fixture.py` at the tag, verbatim. Error texts that name
objects by oid carry the placeholder `{o:<object name>}` instead (pre-flight ruling R1). The recording is
deterministic: running the script again records the same bytes and checks them against the vendored copy.
The catalog resolution vectors (Task 9d, decision P2-15) are recorded the same way:
`tests/conformance/fetch_catalog_resolution_vectors.sh` runs `tests/interop/py_rc6_catalog_resolution_vectors.py`
and writes `tests/conformance/vectors-catalog-resolution/` (7 cases, digest `29fe398a…`): rc6's answers for 17 names
on objects parented by the catalog fixture's types (`catalog_fixture.py` at the tag, whose vendored copy the
script compares with the tag) and one more module, whose Field states no default.
The method-answer vectors (Task 11, decision P2-22) are recorded the same way:
`tests/conformance/fetch_method_answer_vectors.sh` runs `tests/interop/py_rc6_method_answer_vectors.py` and writes
`tests/conformance/vectors-method-answers/` (101 cases, digest `c97c6d3c…`): rc6's answers of `erp_labels`' and
`erp_crm`'s `label` (the latter reads the computed `expected`; phase 3, Task 7) and of `erp_model`'s intent
`move_to` on records parented by `erp.Opportunity`, of `acme_sales`' intents `confirm`
and `add_line` on records parented by `acme.sales.Order` (well-formed calls and bind errors; Task 12, fix round 1),
and rc6's `str()` of one value per
leaf kind the codec decodes, which `PBCodec pyStr:` must equal. The computed vectors (phase 3, Task 7 fix round 1)
too: `tests/conformance/fetch_computed_vectors.sh` runs `tests/interop/py_rc6_computed_vectors.py` over the mirror
modules `tests/interop/rc6_computed_modules/` and writes `tests/conformance/vectors-computed/` (28 cases, digest
`4e121141…`): rc6's reads of the computed attributes of `tests/unit/descriptor_resolution.st`'s `res.Order` on three
records, aggregate folds whose terms include the String `'skip'`, and the catalog Module items of the two mirror
modules, which the Smalltalk declarations' items equal.

The vectors are those of `proto_db` at `v2.0.0rc4` (digest `37b286fd…`, recorded in
`tests/conformance/vectors.sha256`; `v2.0.0rc2` before cluster Task 22a). Where protoBaseST differs
from the manifest on purpose, the difference is a tracked table
(`tests/conformance/_expected_differences.st`) and the runner fails if a listed difference goes
away or an unlisted one appears. Five remain: three `permanent, design 4.3` (no time-zone
database) and two of rc4's edition only, `permanent, rc6 reads versions 5 to 8` (rc4's vectors of an
unknown version name 6, which protoBaseST reads since phase 1; rc6's equivalents name 9 and are refused,
`rc6_framing.st`):

| Section | Id | Difference |
|---|---|---|
| `values_decode_only` | `datetime-zone-format3` | Decodes to a `PBLegacyZoneDateTime` (the wall clock), not the instant; re-encoding it is `PBValidationError`. |
| `values_read_not_rewritten` | `map-zone-key-format3` | Re-encoding is refused, as listed; the decoded keys are format-3 wall clocks, not instants. |
| `invalid` | `value-instant-wall-out-of-range` | **Accepted** and presented in UTC. The wall-clock range needs the zone's rules; the format spec ("Known gaps") lets a reader without a database present the instant in UTC. Refusing would call valid data corrupt. |
| `invalid` (rc4 edition) | `root-version-6` | **Accepted**: a root of version 6 is read (versions 2 to 8). |
| `invalid` (rc4 edition) | `segment-version-6` | **Accepted**: a segment of version 6 is read (versions 2 to 8). |

The invalid `message-oversized` vector (a frame length, the frame layer's refusal) is verified by
`tests/conformance/cluster.st` with `PBClusterFrame lengthFrom:`; no vector is skipped.

### The rc6 read corpus

`tests/interop/rc6_corpus_dumps.sh` (phase 1, task 11) dumps every space of the rc6 corpus with `proto_db`'s
verifier (`py_rc6_dump.py`) and with `PBNotation dumpSpace:to:` (`_st_rc6_dump.st`), and `compare_dumps.py --exact`
compares the two. Every space compares as it is but one, the legacy conformance space (`vectors/legacy`, format 3),
whose two differences are deliberate, each a named rule that the test passes for that space only and that fails
when it is never used:

| Rule | Where | Difference |
|---|---|---|
| `FORMAT3_MISFILED` (`py_rc6_dump.py --allow`) | `vectors/legacy`, the roots `misfiled_*` | The vector holds collections that format 3 misfiled on purpose, so `proto_db`'s verifier reports each as `FAILED validating ... ProtoMisfiledError` (six lines). Exactly one such line for each of the six `misfiled_*` roots is expected, and any other `FAILED` line still fails. Not a protoBaseST difference: protoBaseST's `validate` reports the same entries (`PBMisfiledError`, "Reading" above), and its dump does not validate. |
| `FORMAT3_ZONE_DATETIME` (`_st_rc6_dump.st`, `compare_dumps.py --allow`) | `vectors/legacy`, the roots `invoice`, `maps` and `numbers` (`databases.db.roots`) | protoBaseST does not describe a format-3 zone datetime (design 4.3: its UTC instant needs the zone's rules), so the dumper writes each of the four (`invoice.issued`, the two keys of `maps.zone_keys`, one element of `numbers`) as the marker `{"format3_zone": [year, ..., microsecond, fold, ["zone", key]]}`, its stored wall clock, and describes everything around it as usual. The rule converts each marker with CPython's `zoneinfo` (the stored fold) to `proto_db`'s description, `{"datetime": [UTC fields, 0, ["instant", key]]}`, and compares the rest exactly; the markers must be in exactly these three roots. The test checks that a tampered number beside them, the invoice's number, or a stored wall clock fails the comparison, and that the rule fails on a space without format-3 zone datetimes. The same three roots are the expected refusals of `rc6_contents.st`. |

A record of a data type (D110) is described as `proto_db`'s verifier describes it, an object, from the stored
catalog (`PBNotation dataTypesOf:`). `proto_db` builds nothing for a catalog that `catalog/model.py` `from_atoms`
refuses (a field of the wrong kind, or `check_model`), catching the error and still describing the database.
protoBaseST reads the catalog the same way, `PBCatalogModel fromCatalog:` (phase 3, Task 8: every field's kind,
then `check_model`), so such a catalog gives no data type and the database is described, as in `proto_db`
(`tests/conformance/rc6_contents.st`). A catalog built in memory without one of the required parts `module_set`, `modules`
and `entities` is read by `PBCatalogItems` as if the part held nil, so the refusal is the type text
(`PBCorruptionError` "Malformed semantic catalog record at module_set: a tuple, not a NoneType"), where
`from_atoms` raises `KeyError` indexing the record's state (`catalog/model.py:546-548` at `v2.0.0rc6`). A
stored catalog cannot lack a required field (its load refuses it), so only a catalog built in memory reaches this
(`tests/unit/catalog_module_items.st`, "an in-memory catalog without module_set or modules reads them as nil"). No chapter is excluded: the rc6 venv needs an interpreter with the standard library's `sqlite3` (chapter
`semantic/14a`) and holds the MCP SDK (`mcp==1.30.0`, chapters 15 and 15a). What the corpus does not cover is in
[not-done.md](not-done.md).

### The loading rule and the semantic session (phase 3, Task 11)

`PBSemanticStore` and `PBSemanticSession` answer what `proto_db`'s `verified_model` and its session over a
snapshot answer, checked by the store vectors (`tests/unit/semantic_loading.st`) and the corpus replay
(`tests/interop/rc6_semantic_replay.sh`). The differences:

- **The memo of verified models is the space's, not the process's** (decision P3-18, amending P3-13). rc6
  memoizes a verified catalog per process (`_VERIFIED`, keyed by the catalog record's and the statements root's
  pointers and the registry; 64 entries). protoBaseST keeps the same memo, with the same bound, as an entry of the
  space (`PBSpaceRegistries`), keyed by the two pointers, the space's module directory and the listed module names:
  two spaces over one storage verify each once. rc6's `_CHECKED` (the checks without code, for a transaction's own
  catalog) has no counterpart: the pending model of a transaction whose installs write the semantic catalog is
  never memoized. A refusal is never kept, as in rc6.
  Measured (`perf stat -r 3`, DEV12, protoST 0.17.6): the replay of the chapter-14 space, 200 calls over 18
  sessions, takes 72.4 s (+-0.9 %) with the memo against 99.0 s (+-2.0 %) without it. The module directory in the
  key is the space's, and the image directory reads the loaded classes at each lookup: a file loaded after a model
  was kept that redefines or duplicates a listed module is not seen by the memo, which still answers the kept
  model, where a fresh verification would see the new class (and refuse a second class for one module name). rc6's
  `_VERIFIED` does not see a re-import of a module either (P3-18).
- **A module with no Smalltalk version.** A database that lists one gives a session whose first read refuses with
  the registry's text, "Database '<name>' lists modules this process cannot load: ..." (decision P2-2, pre-flight
  F27), where rc6, which imports the module, answers. The rc6 corpus has two such modules, `library_model` and
  `erp_priced`, declared inside chapter scripts; since gate answer Q4 (decision P3-30) they have Smalltalk test
  fixtures, not shipped, which only the semantic replay loads, so their databases are replayed and compared
  ([not-done.md](not-done.md#held-out-for-gate-q4)). A program on protoBaseST that opens such a database is still
  refused.
- **What a session reads.** `PBSemanticSession on:` takes a `PBSnapshot` or, since phase 5 (Task 6), a
  `PBTransaction`, whose session sees its own installs and statements. Anything else is refused as rc6 refuses it,
  with its text ("A semantic session reads a read snapshot (a Transaction or a Snapshot), not a Database").

### The agent's read side (phase 3, Task 18)

`PBAgentRead` answers what `proto_db`'s agent operations answer in catalog mode, checked over 1063 calls rc6's
tests make (`tests/unit/agent_replay.st`) and over the demo's step 6 (`tests/interop/rc6_step6.sh`). The
differences (decision P3-35):

- **The version read is the session's.** rc6's operations read the database's current version at each call;
  `PBAgentRead on: aSession` reads the version its session reads, and a caller opens that session over the current
  version.
- **No operator log.** rc6 writes what it withholds or scrubs to the logger `proto_db.agent`; protoBaseST withholds
  and scrubs the same and logs nothing. The texts still say the operator's log has the message, as rc6's do.
- **A Smalltalk defect is not scrubbed.** rc6 scrubs Python's evaluation failures (`TypeError`, `ValueError`,
  `ArithmeticError` and the like); protoBaseST scrubs the `PBDBError`s its evaluation raises and a `ZeroDivide`
  (reported as `ZeroDivisionError`). A `doesNotUnderstand:` or any other Smalltalk error is a defect of the port and
  is not scrubbed as an evaluation failure. The agent's boundary catches it as rc6's `_boundary` catches every
  failure (P3-49): its class is kept and its message withheld, the kind named by its Smalltalk class name where rc6
  names the Python class (`tests/unit/agent_boundary.st`).
- **The agent's `toJson:` and the session's.** `PBAgentRead toJson:` is rc6's agent `to_json` (a record refused, a
  collection an array of its elements); the rows and descriptions use `PBSemanticJson toJson:`, rc6's `_flat`
  (a record `{"record": type}`, a collection `{"collection", "count"}`), as rc6's rows do.
- **Raw mode, the baseline and the other agent operations** are phase 6
  ([not-done.md](not-done.md#what-was-tested-and-what-was-not)).

## Cluster wire messages

`PBClusterMessage` (`cluster/protocol.st`) decodes what `proto_db`'s `protocol.py` at
`v2.0.0rc6` decodes and refuses what it refuses, at rc6's protocol 17 (phase 4, Task 20; the precondition model of
16, and records that may be format 8). Nodes of different protocol versions (14, 16, 17) never
exchange messages: every message carries `v`, and another version drops the connection. Where `proto_db`'s format spec (and so the
cluster plan's brief and design spec 1.11, which quote it) words a rule differently from its
code, the code is followed (controller ruling, cluster Task 5 review), because a peer is judged
by the bytes `proto_db` accepts. Pinned by `tests/unit/cluster_messages.st`:

- **Map keys.** The format spec says a map key that is not a string drops the connection.
  `proto_db` decodes with msgpack-python's `strict_map_key=True`, which also admits bin keys, so
  protoBaseST decodes with `strictKeys: true`: an int, float or nil key is refused; a bin key
  never equals a field name, so a bin `v`, `type` or `from` is a missing one and an extra bin key
  is ignored. No honest peer writes bin keys (`packb(use_bin_type=True)`); the two readings
  differ only on garbage. The disagreement between `format-spec.rst` and `protocol.py` is a note
  for `proto_db` upstream.
- **Version.** `proto_db` refuses `msg.get('v') != 17` (rc6), and Python's `17.0 == 17`: a `v` written
  as the Float 17.0 (float64 or float32) is version 17. `true` is not (Python's `True == 1`).
- **A body that is not a map.** `proto_db`'s refusal names the Python type of what msgpack-python
  decoded (`A message must be a map, got list`); protoBaseST names the same type (`list`, `int`,
  `str`, `bytes`, `float`, `bool`, `NoneType`, `ExtType`, `Timestamp`), not its own class (phase 4,
  Task 20: the rc6 vector `message-not-a-map` found the difference; it said `got Array` before), and
  refuses an invalid timestamp ext first, as msgpack-python does while decoding.
- **Optional `unknown` (R240L).** `fetched` and `commit_info` may carry `unknown`, a Boolean:
  absent reads `false`, present and not a Boolean is refused, present is carried and re-encoded
  (`at:`, `includesField:`). On any other type it is an extra field, ignored. At DEPTH = 0 the
  port never sends `fetch` or `commit_query` and ignores the replies; answering `unknown` and the
  read capping of the fetch service (R212) are Phase D.
- **Five-item roots.** A root may carry its format version as a fifth item (above 4). Since phase 4,
  Task 19 (protocol 16) protoBaseST writes one for every root above version 4 (every root a
  cluster builds is 7 or above) and reads versions 2 to 8, as rc6 `encode_root` and
  `decode_labeled_root`; it refuses the rest with `proto_db`'s two reasons: a fifth item that is
  not an Integer above 4 is malformed; any other is a format version this node does not read
  (above 8). Before Task 19 it wrote none and read only 2 to 4.
- **Value lists.** The format spec lists the values of `done.outcome` (`committed`, `none`,
  `unknown`) and `answer.state` (`ok`, `empty`, `unknown`); `proto_db`'s `_check_field` checks
  only that they are strings, and so does protoBaseST. A message using another value is a
  protocol matter for the rules (later tasks), not a decoding refusal.
- **Timestamp exts.** msgpack-python turns every ext of type -1 into a `Timestamp` while
  decoding, and refuses data that is not 4, 8 or 12 bytes or whose nanoseconds reach 10^9, even
  inside an extra field that `proto_db` then ignores. protoST's MessagePack keeps exts as they
  are, so `PBClusterMessage decode:` checks every type -1 ext in the map the same way
  (`PBClusterProtocolError`).

A message protoBaseST builds (`type:from:fields:`) is stricter than `proto_db`'s
`make_message`: an integer of 2^64 or more and the 3-item root form (never written, CC17) are
`PBValidationError` when it is built, not a failure of `encode` or a form only a reader takes.

## Cluster mode

**In brief.** The entries after this list are the detail, rule by rule. What an operator must know
first:

- **Shared storage only (Phases A-C, design spec 8.4 Q1).** Every member opens the same
  `PBFileStorage` directory with `clusterPath:`, and keeps its acceptor log in
  `cluster/<id>.roots` inside it. `proto_db`'s tiered storage (local logs per node plus an object
  store, peer fetch, `warm`, log kinds 5 and 6) is Phase D, not ported: its options are refused
  (`PBNotSupportedError`, CC8) and so is a log written by a tiered node (CC15). The cluster
  protects commits from the failure of processes, not from the loss of the directory.
- **`flock` on network file systems.** The root lock (`space.lock`) and each acceptor log's lock
  are `flock`s, as `proto_db`'s. Members on several hosts need a shared file system whose `flock`
  is reliable across hosts; on one that silently grants a lock to two hosts, two processes can
  serve one acceptor log, which breaks the protocol's assumptions. Nothing here detects that.
  Members on one host are the tested deployment.
- **DEPTH = 0 (Q3).** One write permission at a time across the cluster. `proto_db`'s pipelined
  permits (DEPTH 1, D55, rules H1-H7) are not ported; a received permit naming a proposal
  (`after`) is held as uncertain (below). Throughput is bounded by one permission round trip plus
  the round's builds, its segment sync and its replication, whatever the number of members ([Performance](#cluster-mode-commits-per-second)).
- **The group bound (Q4, CC11, liveness only).** A round stops adding commits when the
  permission's time left falls below `sendReserve` plus the longest build of the round; the rest
  wait for the next permission. `proto_db` builds the whole batch and refuses it whole when the
  last build crosses the reserve.
- **HMAC frame authentication (Q5, CC4).** Optional (`#authKey`); with it the frames are not
  protocol 17 and cannot mix with `proto_db` nodes. Without it the bytes are protocol 17. Either
  way the transport is plaintext: run on a trusted network (entries below).
- **Each valid frame is delivered as it is read (CC5).** `proto_db` loses, with a bad frame, the
  other messages decoded from the same 64 KiB read; protoBaseST delivers them. The connection is
  dropped at the first invalid frame in both.
- **No node-id binding in the acceptor log (CC6).** Lesson L27 proposed recording the node id in
  the log; it needs a new entry kind, which would change the shared format, so it is not added.
  Over shared storage the file name `cluster/<name>.roots` binds the id. Copying one member's
  directory or log onto another member is forbidden, as in `proto_db`, and is not detected.
  Recorded as a proposal for `proto_db` ([decisions.md](decisions.md#proposals-to-proto_db)).
- **Message types never sent at DEPTH 0 (CC7).** `records`, `warm`, `store`, `propose`, `fetch`,
  `fetched`, `commit_query` and `commit_info` are decoded and validated like every type (an
  invalid one drops the connection), then ignored and counted in `stats` as
  `'ignored_messages'` (a `store` of another voter set counts `'config_mismatches'` only: the
  fingerprint is checked first, as in `proto_db`'s `_route`). `proto_db` handles these types; at
  DEPTH 0 over shared storage no protoBaseST member sends them. Not to be confused with
  `'messages_ignored'`, which counts messages whose sender is not another member.
- **About 16 members in practice.** Membership is static; `PBMembership` accepts at most 4096
  members (the rank's 12 bits). Every connection has its own reader actor and every peer its own
  sender actor, so a member of an N-member cluster runs about 2(N - 1) transport actors. "About
  16" is a planning estimate, **not measured**: the benchmark below runs 1 and 3 members.
- **Acceptor log format 3 (kind-7 entries): read and written (phase 4, Task 19).** `proto_db` rc6 writes an
  accepted or committed root of format 5 or above, or the records of such a commit, as a kind-7 entry
  (`7 | storage format version u16 LE | an entry of kind 1, 2, 5 or 6`) and raises the log header to version 3.
  `PBFramedLog scan:kind:path:` reads headers 2 and 3 (another version is `PBNotSupportedError`, "this version
  reads 2 and 3"); `PBAcceptorLog decode:path:` reads kind 7 as the entry it wraps (`PBLogEntry >> version`, 4 for
  a plain entry; `PBLoggedRoots >> version`, that of the highest accepted root) and refuses what `proto_db` refuses:
  a version of 4 or less, a wrapped kind other than 1, 2, 5, 6 and a payload of 3 bytes or fewer are
  `PBCorruptionError`, a version above 8 is `PBNotSupportedError` naming it. Since Task 19 every root a node builds
  is version 7 or above, so its accepted and committed entries are kind-7 entries around kinds 1 and 2 (rc6
  `_versioned`; a root of version 4, read from an older space, keeps the plain entry), and the first one raises the
  header of a log of format 2 to 3, in place and synced, before it is written (rc6 `rootlog._write`,
  `set_header_version`); a failed raise writes no entry and poisons the log. Byte for byte rc6's
  (`tests/interop/rootlog_v3_both_ways.sh`: both sides write the same sequence, the files are identical, each reads
  the other's). A node runs over a log of format 3 and over a storage root of any readable version; a header of log
  format 3 with no kind-7 entry yet (rc6's crash window: the header is synced first) is taken as it is. Kinds 5 and
  6 stay refused (CC15), wrapped or not. *The persisted root:* `persist:` publishes the highest of its root's version
  and the current root's, never below 7 (rc6 `publish_root`), and the same root held at a lower version is published
  again (the version is outside the order of roots). *What a node cannot write:* a `space.root`, or the segment of
  its `SpaceRoot`, above version 8 (one this version does not read). A cluster commit is acknowledged once it is
  logged by a majority and `space.root` is written afterwards, asynchronously, so no read of `space.root` before
  each commit could close the window in which another writer upgrades it, and a commit reads none
  (`tests/unit/cluster_reads.st`). The refusal is sticky instead, and the rule is general: any `PBNotSupportedError`
  raised in a persister pass, whatever raised it, is not retried; the first one records its own text in the
  coordinator, in memory (`PBClusterCoordinator >> _refuseWrites:`), and stops the persister as an internal failure
  does. A pass raises one when `persist:` or the persister's refresh (`readPersisted`) reads such a root or segment
  (the decoder's text, naming the version). From then on `sync:` is `PBUnexpectedError` at once ("The persister
  failed: PBNotSupportedError: ..." with that text), `persisterStats` `last_error` names it, the node reports
  `persisting` and `healthy` false, and every later commit and `newDatabase:` of the node is refused with that same
  text before anything is saved, built or logged: when it is queued (`PBClusterRound >> enqueue:`), and again by
  `PBClusterRound >> _build:`. Its reads go on (`tests/unit/cluster_reads_refused.st`). *Cost:* the commits made
  before the next persist pass are acknowledged and durable in the acceptor logs, and never reach `space.root`.
  Test: `tests/unit/cluster_persist_refused.st`. Before Task 19 (protoBaseST 0.5.0 and the phase-4 tasks before it)
  a node wrote format 2 only and refused every root of version 5 to 8 with the text of `PBFormat writeRefusalFor:`,
  now retired (P4-94). Checked by `tests/conformance/rc6_rootlog.st` (the rc6 `cluster` section but its messages, the
  `invalid` vectors of the layers `log` and `roots_log`; an append to rc6's log of format 3), `tests/unit/rootlog_versioned.st`,
  `tests/unit/cluster_tier.st` and `tests/unit/cluster_preconditions.st`.
- **A plain `proto_db` writer on a cluster space.** protoBaseST refuses to open a cluster
  directory without a coordinator (`PBFileStorage path:` refuses `cluster/`). `proto_db`'s
  `FileStorage` does not refuse it: a `proto_db` process that opens a member's directory without
  a coordinator can publish a root outside the cluster's order, which the next persisted cluster
  root replaces: its write is silently lost. Do not do it. Proposal Q7(a) asks `proto_db` to
  refuse it ([decisions.md](decisions.md#proposals-to-proto_db)).
- **Mixed clusters** of protoBaseST and `proto_db` nodes are a non-goal (design spec section 4).
  The on-disk format and, without a key, the frames are shared; behaviour across implementations
  is not tested. What is tested across implementations is the data: `proto_db` reads a space
  a protoBaseST cluster wrote, and the acceptor logs round-trip both ways (Task 26).

The detail:

- **Frame authentication (divergence, design spec 8.4 Q5, CC4).** `proto_db`'s cluster has no
  authentication: a frame is a 4-byte length and a msgpack map. protoBaseST offers optional HMAC
  frame authentication with a shared key (`PBClusterFrame`, a `ByteArray` of at least 32
  bytes). **Disabled** (no key), the frames are protocol 17 byte for byte and the message
  vectors are the test. **Enabled**, every frame body is the msgpack bytes followed by a 32-byte
  tag, HMAC-SHA-256(key, UTF-8(receiver id) ‖ 0x00 ‖ msgpack bytes), and the 4-byte length
  covers both: such frames are not protocol 17, and a `proto_db` node (or a protoBaseST node
  without the key) refuses them as undecodable, as protoBaseST with a key refuses an unkeyed
  frame. A missing or wrong tag drops the connection like an invalid message. The receiver id in
  the tag stops a frame from being delivered to another member; there is no replay counter,
  because duplicated and reordered messages are already inside the failure model. protoST has
  no constant-time comparison: the tag is compared by accumulating the XOR of all 32 byte pairs
  and testing the result once, with no early exit. *Cost:* a keyed cluster cannot mix with
  `proto_db` nodes; with the key, a frame costs 32 bytes and one HMAC each way.
- **Node ids (stricter than `proto_db`).** `proto_db`'s `Peer` takes any non-empty `str` as a
  node id, NUL included, and its frame layer names no receiver. protoBaseST refuses
  (`PBValidationError`) an id holding NUL in `PBPeer nodeId:host:port:`, and an empty id or one
  holding NUL as the receiver of `PBClusterFrame`. With no NUL in the id, the tag input
  UTF-8(id) ‖ 0x00 ‖ msgpack bytes names exactly one (id, message) pair, by construction rather
  than by an argument about msgpack's first byte. The cluster is protoBaseST-only, so no
  `proto_db` node is refused by this. *Cost:* none known; an id with NUL is not a useful id.
- **Trusted network (both cases).** The cluster transport is plaintext. Without a key it is
  unauthenticated, exactly as `proto_db`'s: anyone who can reach a member's port can send it any
  message, so the network must be trusted. With a key, frames are authenticated but **not
  encrypted**: a listener on the network reads every message (roots, records, data), so the
  network must still be trusted for confidentiality. Encrypted links would need a TLS server in
  protoST. `proto_db`'s documentation does not state the assumption; proposing that it does is
  Q7(b) of the design spec.
- **Plain queries on the acceptor lane (timing only, CC2).** `proto_db`'s dispatcher answers a
  plain query (`ballot` 0) at once from its in-memory state (`_route`); only a ballot query goes
  to the acceptor lane. protoBaseST's dispatcher holds no acceptor state (CC2), so the acceptor
  answers every query from its own state, after the steps queued before it. The fields are the
  same (`promised` is max(terms seen, accepted label)); the answer can come later, and it reports
  only what is durable, where `proto_db`'s may count a promise not yet synced. *Cost:* a recovery
  round or a rejoin may wait behind a node's queued syncs.
- **A release's fairness bookkeeping at dispatch (timing only).** `proto_db` notes a release's
  wake-ups, progress and the turn it names (`_note_release`) when its acceptor lane takes the
  release; protoBaseST's dispatcher notes them when it receives the release, before it hands the
  release to its acceptor (`receivedRelease:in:now:`, `cluster/proposer.st`). The acceptor still
  takes the release before any request of the same step, and no grant rule reads the hints.
  *Cost:* a back-off or a deferral may end one acceptor-lane latency earlier.
- **Permission waiters (timing only, `cluster/owner.st`).** `proto_db` runs one thread per
  commit, each asking an owner, backing off and timing out on its own. protoBaseST's waiters
  share the node's acquisition: a waiter refused or met with silence rejoins it, and the next
  round asks a known owner at once (`proto_db` backs off once first); a waiter that is not the
  head of the acquisition times out at the end of the first round after its deadline (`proto_db`'s
  thread, blocked on the node's local lock, at its deadline); a waiter queued at the node's own
  ownership while a renewal runs times out when the renewal closes. A waiter queued at its own
  node's ownership otherwise leaves the queue at its deadline with `PBTimeoutError`, as in
  `proto_db`. No safety rule reads these times. *Cost:* such a timeout may be reported up to
  one round late.
- **The done carries the committed root (representation only).** `proto_db`'s `finish` reads the
  committed root from the permission object, which the commit path set; protoBaseST's
  `PBDoneReport` carries it (`permission:outcome:root:`), since a `PBPermission` is immutable. The
  `done` message is the same. *Cost:* none.
- **Permits naming a proposal (`after`).** Mixed clusters with `proto_db` nodes are not a goal
  (design spec section 4), and a protoBaseST cluster never sends `after` (DEPTH 0). A received
  permit whose `after` is not nil is held as uncertain (H2, tested); its proposal and the gate
  H5 are not tracked, and that case is untested. *Cost:* none in a protoBaseST cluster.
- **The base issued twice (R79/L28), tested in its strict form.** `proto_db` keeps an owner
  issuing one base twice as a strict expected failure at convergence (S4). protoBaseST plants the
  same defect (`PlantBaseTwice`, O1's pipeline check dropped) over the real base choice and
  replication: the second holder's root commits, the first holder's higher-epoch sibling is ranked
  above it by phase 1, and the run must fail S4 at convergence (`sim_base_choice.st` (5)); the
  product passes the same schedule. Not a deviation; recorded because the stand-in form of
  Task 12 (caught earlier, by the sibling-roots rule) was one.
- **The dispatcher's suspicion clears one acceptor step later (timing only, CC2).** `proto_db`'s
  `_learn_label` clears the node's `suspect_term` in the one shared state the moment a committed
  label at or above it is observed. protoBaseST's suspicion has two halves: the acceptor's
  (cleared in the step that learns the label) and the dispatcher's, cleared when that step
  reaches it (`PBAcceptorStep learnt`, `_learnt:in:`, `cluster/holder.st`); a replication that
  commits clears it at once. Two effects follow. (1) A lease or release decided between the
  observation and its step's return is reported uncertain: freshness only. (2) When the
  acceptor observes label T and the dispatcher then abandons T (its suspicion T, the
  `PBSuspect` queued behind that step), the step's return clears the dispatcher's half,
  although in `proto_db`'s single variable that real-time order (learn, then abandon) leaves
  the node suspect; until the `PBSuspect` step returns, a release decided in that window is
  certain. That is still an execution `proto_db` admits: it clears the suspicion the same way
  when the observation is delivered after the abandon (`_learn_label` has no ordering guard),
  and a message delayed past the abandon is inside the failure model. It is transient: once the
  `PBSuspect` step lands, the acceptor's half holds the suspicion again, more conservatively
  than `proto_db`. *Cost:* uncertainty reported a little longer in (1); in (2) a certainty
  `proto_db` also reports under a delayed observation, never one it could not.
- **The replicate's pred is named by the commit path and checked by the core (representation
  only).** `proto_db`'s `replicate` takes the pred from the lease (`lease.sent`, else the lease
  root, which `bind_root` sets to the base, then to the re-committed root and to each root a
  round commits); protoBaseST's commit path names it in
  `PBReplicateWanted permission:root:pred:waiter:`, since a `PBPermission` is immutable. The
  `replicate` message is the same. Acceptors trust the pred (V2' cannot detect one that lies
  about the build base), so the core keeps `proto_db`'s rule itself: `PBHolder permits` records,
  per permission held, the base bound (the base choice's, then each root committed under the
  permission, as `bind_root`), the root last sent and the root last committed, and
  `dispatchReplicateWanted:` refuses (`PBValidationError`) a pred other than `predFor:in:` (the
  root last sent, even when its outcome was `#unknown`; else the base bound; else the
  permission's root; a round that sent nothing does not move it). A record is forgotten when
  the permission's done report is made; at most `permitsSeenLimit` (64) are kept, the oldest
  dropped first. After an eviction `predFor:in:` falls back to the permission's root, so a root
  built on it would be accepted even if another root had been sent under that permission: the
  check would no longer hold for it. At DEPTH 0 or 1 at most two permissions are live at once
  and every update re-appends a record at the end, so an eviction cannot reach a live
  permission. *Cost:* none on the wire; a commit path holding more than 64 permissions at once
  would lose the check for the oldest.
- **The base choice runs as values on the dispatcher (representation and timing, CC2).**
  `proto_db`'s `_lease_base` and `recover_root` block a commit thread on the recovery round and
  on the storage read. protoBaseST's `leaseBase:waiter:in:now:` (`cluster/holder.st`) records a
  `PBBaseChoice` in the holder and goes on at each answer (`receivedAnswer:in:now:`), at the
  recovery timer (`requestTimeout`), at the persisted-root read (`PBReadPersisted`, answered by
  `PBStorageRead`); the
  waiter is settled with a `PBBaseDecision` (`#ok`, `#stale`) or with an error
  value: the `PBConflictError` of a recovery that no majority of witnesses answered (retryable:
  the permission ends `none`, as `proto_db`'s raising), the hard guard's `PBCorruptionError`, or
  the failure of a refound read. This node's own accepted and committed roots and its witness
  state are the acceptor's last report (`acceptorView`), not the one shared state `proto_db`
  reads: they can lag one acceptor step. A lagging accepted root can only lower the recovery
  result (the phase-1 floor and the hard guard still apply); a lagging committed root (other than
  one committed under the same permission, which the holder records itself) can give
  an extra re-commit (`needsCommit` where `proto_db` would not) or miss a `#stale` supersession,
  whose replicate the acceptors then refuse by the chain rule like any stale one. The suspicion
  held when the query was sent is cleared on both halves: the dispatcher's at once, the
  acceptor's by `PBRecovered`, which keeps a higher one raised meanwhile (`proto_db`'s single
  variable has the same rule: cleared only when at most the one held at the send). *Cost:* the
  lag only; no safety rule reads a value the acceptor has not made durable.
- **`proto_db`'s I1 rule (`_BaseUnreachable`, R133) is Phase D.** It arises only on a
  local-records tier (`commit_records` answering that the base's records are on no reachable
  peer). Over shared storage the port follows rc4: a base that must be committed first is read
  by the round's re-commit build (`_commit_base`'s `_load_space`), and a failed read there sent
  nothing (R233): the permission ends `none`, the owner keeps its term, and the commits get the
  read error, or R212's retryable conflict once the permission expired.
- **A base read failing after the permission expired (rc4 C3: R212, R231, R233; representation
  only).** `proto_db`'s `_check_expired_read` reads the tier's `failure` and raises
  `ProtoConflictError(...) from error`. The core reads no tier: `PBBuildFailed
  entry:error:tierFailed:` carries whether the commit's tier had failed, which the shell passes
  (`PBFileStorage isFailed`, Task 23; there is no constructor without it, so a shell cannot
  leave it out), and the conflict carries its cause as `PBConflictError cause`
  (`text:cause:`), protoST errors having no `__cause__`. `proto_db` marks the re-commit sent
  with a `sending()` callback just before its replicate; here the split is structural: the
  re-commit's build answers `PBBuildFailed` (nothing sent) and its replication answers
  `PBReplicated`, whose unknown outcome carries only a `PBOutcomeUnknownError`, so a re-commit
  whose root left the node can never be converted (R238L), whatever the error. A commit whose
  read is converted joins the round's conflicts, as `proto_db`'s `conflicted`; the permission
  is no longer valid, so it is never held. The tiered half (`TieredStorage.failure` reporting a
  poisoned tier, R237L, plant `lease_read_failure_hidden`) is Phase D; its counterpart here is
  the event's flag (`HiddenTierFailure`, `tests/unit/_round.st`). *Cost:* none.
- **The renewal back-off and the fenced term: adopted from `proto_db` `88ca21d` (post-rc3,
  R149/R149a).** gamarino/ProtoDB#1 (an owner whose renewal a majority refused renewed again
  once per round trip until its lease ended) was fixed upstream after `v2.0.0rc3` (merge
  `88ca21d`, CHANGELOG 2.0.0rc4, the D50 amendment); the core follows it
  (`PBAttempt isTermFenced`, `cluster/lease.st`; `_ownLoop:now:effects:` and
  `_closeRenewal:now:effects:`, `cluster/proposer.st`; `receivedPermitReq:in:now:`,
  `cluster/owner.st`; `PBClusterConfig renewBackoffFloor`, the timer row `renewBackoff`). It is
  not a deviation from `proto_db` at `88ca21d`, and rc4 (`v2.0.0rc4`) ships it unchanged; the
  checklist is pinned to rc4 since Task 22a, its seven renewal back-off rows ported. The rejoin families' workarounds for the storm are gone: the `r78a`
  schedule no longer cuts the holder off before its timer resumes, and `lagged:` (1 ms links)
  is no longer applied (`tests/unit/_rejoin.st`); the acceptance families' guard that skipped a
  wrong rule's continuation is gone too. `AcceptFamilies idle:` (`tests/unit/_accept.st`) is
  kept, for another reason, a liveness property shared with `proto_db` (rc3 and `88ca21d`):
  committed knowledge of an acknowledged commit whose holder crashed before its done is learnt
  only by a later term's phase 1 or a recovery round a commit or a read asks for, never at
  quiescence, so its crashes fall between terms. Its companion `powerLossInTerm:` (Task 30)
  crashes inside a term and then commits once more, so a new term settles what the crash left,
  as `proto_db`'s power-loss tests keep their load running after the revive. A local commit that asks while its own node's
  term is fenced waits for that term to end, then acquires, and times out at its
  `acquireTimeout` deadline meanwhile, as `proto_db`'s `_become_owner` blocks on `_local`
  until `release()` with that timeout (the ownership loop arms the waiter's deadline). One
  representation difference, read by no safety rule: `proto_db`'s ownership thread is woken by
  a notify when a fenced term's permission ends; here `_permitOutcome:` re-evaluates the
  ownership in the same step, and the fenced term's timer is the lease's end (or a waiter's
  deadline). *Cost:* none beyond `proto_db`'s.
- **The rejoin-ballot refusal is made twice (L14).** `proto_db`'s `replicate` refuses
  (`ProtoConflictError`) a term below the node's rejoin ballot, read under its lock at the send.
  protoBaseST refuses first in the commit round (`mayReplicate:now:`, `cluster/holder.st`), from
  the ballot the shell hands the `PBRoundState` (`withRejoinBallot:`, never lowered): nothing is
  sent and the commits get a retryable conflict naming the ballot, as `proto_db`'s. Because the
  shell performs the `PBReplicate` later, `dispatchReplicateWanted:` checks again against its
  acceptor's ballot at the send, and then sends nothing (`#none`: the same retryable conflict,
  with the generic text). The ballot is set when the node's rejoin completes (the acceptor's
  adoption, `acceptRejoinLearnt:in:now:`, `cluster/rejoin.st`, never lowered); a node that never
  rejoined by ballot has ballot 0. *Cost:* none: the second check refuses only what the first
  would have refused had the ballot been known when the round asked.
- **The rejoin is a state machine (representation and timing, CC2, L13).** `proto_db`'s `_rejoin`
  is a thread that blocks on its gathers and sleeps `request_timeout` between rounds. protoBaseST's
  rejoin (`cluster/rejoin.st`) is a `PBRejoin` value in the node state: each gather attempt is a
  `PBTimer` of `requestTimeout`, each retry another; the rules, the decision, the ballot round,
  the order of the three appends and what is adopted are `proto_db`'s. No wait makes anything
  safe: a timer only retries a query (L13). *Cost:* none.
- **A rejoin probes the root it adopts (protoBaseST addition).** `proto_db`'s `_secure_chain`
  fetches the chain of the adopted root from a peer for a local tier and is a no-op on a shared
  storage. protoBaseST has only shared storage (L11), so it fetches nothing, and it probes the
  adopted root's SpaceRoot (`PBProbeRoot`) before it logs it: an unreadable one leaves the node
  rejoining, with the reason in `rejoinBlockedIn:` (`proto_db`'s `rejoin_blocked`), and the round
  is retried. Under the failure model it does not arise (records are synced before a round
  replicates). *Cost:* one storage probe per rejoin that adopts a root; a damaged storage object
  keeps a wiped node rejoining instead of serving with an unreadable accepted root.
- **The witness raises its hint on the dispatcher (timing).** `proto_db`'s `_on_ballot_query`
  raises the fairness hint to the ballot on the acceptor lane. Here the hint is dispatcher state
  (CC2): the dispatcher raises it when it hands a ballot query to an acceptor it last saw 'ok'
  and not fenced (`_queryHint:in:`), before the acceptor promises. *Cost:* none: the hint only
  steers which term this node asks for next.
- **forceRejoin before the first attach report (representation).** `proto_db`'s `force_rejoin`
  on a node not attached yet sets `_rejoin_forced` for the next attach, and `detach` drops it
  with the rest of the rejoin (coordinator.py 1644). protoBaseST's `PBRejoinWanted` marks the
  rejoin forced whenever the acceptor's last report (or none yet) is not rejoined, and the
  forced flag is dropped at detach, as in `proto_db`: `PBLogDetached` drops the rejoin
  (`rejoinDetached:`, leaving a marker of the detached log, so a late report of it starts
  nothing), a report over another log than the one a rejoin ran on starts a fresh, unforced
  rejoin (`rejoinCheck:now:effects:`), and an adoption in flight for the detached log is
  refused by an acceptor over another log (`PBRejoinLearnt log`, `proto_db`'s `self._tier is
  not tier` in `_complete_rejoin`); the shell's attach and detach are Task 20's
  (carry-over (k)). On a survivor the acceptor forgets a committed root above its accepted
  root (memory only: such a root was learnt, never logged) and asks for a confirmation again;
  the readers' root is dropped with it (`PBPublishCommitted root: nil`), and the space checks
  `needsConfirmation` on every snapshot, as `proto_db`'s `_read_storage_root` (Task 24, review
  I2), so the next snapshot confirms first and never starts from the lost root.
- **The commit round is a state machine (representation and timing, CC2, CC10).** `proto_db`'s
  `_run_round` is a thread that blocks on the permit, the base, each build and the replication,
  and waits on a condition for held retries. protoBaseST's `round:in:now:` is pure: each answer
  is an event and each wait a `PBTimer` (`PBHoldExpired`). Two refinements, timing only: the
  group bound (CC11, `groupBoundAllows:now:`) is protoBaseST's addition (`proto_db` builds the
  whole batch, so a round whose last build crosses `sendReserve` is refused whole); and the
  reserve refusal's text also names the round's longest build, the belief and `leaseDuration`
  (CC18), so a transaction whose build alone exceeds a permission says why it never commits.
  `proto_db`'s held-retry test that the outcome is not unknown is not written: here an unknown
  outcome ends the permission before a round can hold anything. Held retries are awaited by
  caller, as `_await_retries` (`held <= queued`); `proto_db` leaves out the runner's own thread,
  which cannot wait for the retry it must run itself and keeps the permission for "that retry,
  or any commit queued meanwhile" (`_keep`). The state machine has no runner thread, so it
  waits for every held caller, the runner's included: a commit of another caller never takes
  the round a held retry was promised. The reserve refusal of a permission that already expired
  keeps the CC18 text (`proto_db` raises "lease expired") and, as `proto_db`, is not counted.
  *Cost:* none on the wire; a round under the group bound commits fewer entries per permission
  than its batch.
- **proto_db's cluster tests, ported or justified (Task 18, re-pinned to rc4 in Task 22a, to rc6 in phase 4
  Task 19).** `tests/unit/cluster_checklist.tsv` gives each of the 299 test functions of `proto_db`
  `v2.0.0rc6`'s `tests/unit/test_cluster_*.py` a row: ported (the protoBaseST file and the
  check that covers it) or not applicable (32 tiered storage, 32 DEPTH = 1, 10 a Python-only API
  such as `FencingToken`, which the port does not have: the fencing token is the term). After
  phase 4 Task 20, 225 rows are ported and 74 are n/a (Task 20 ported
  `test_replicate_no_longer_carries_pred_committed`, which asserts protocol 17, in `cluster_messages.st`); rc6 added the round-robin
  fairness test, `sim_leases.st`, and renamed a renewal test that no longer needs tiered storage,
  `sim_grants.st` (decision P4-94). `tests/unit/cluster_checklist.sh`
  checks the table against the tag (it needs the protoBase checkout, `PROTOBASE_REPO`); the final
  gate (phase 4 Task 24) runs it with `CHECKLIST_FINAL=1`, which fails on any deferred row. *Cost:* none
  in the code. A ported row means a protoBaseST check of the same property, not the same test
  code: the port's checks are its own.
- **The transports are actors (representation and timing, `cluster/transport.st`, Task 19).**
  `proto_db`'s `TcpTransport` has one listener thread multiplexing every accepted connection with
  a selector and one sender thread per peer; protoST has no `select`, so `PBTcpTransport` has
  one listener actor, one reader actor per accepted connection and one sender actor per peer,
  all in the high band. Consequences: (1) the handler is called on the reader of each
  connection, so concurrently when several peers send, where `proto_db` calls it on its one
  listener thread; it must be safe to call from several threads (the coordinator forwards each
  message to its dispatcher actor). (2) Each valid frame is delivered as it is read (CC5);
  `proto_db` loses, with a bad frame, the other messages decoded from the same 64 KiB read.
  (3) `stop` answers a `Future` that settles once nothing more is delivered and every actor has
  finished, where `proto_db`'s `stop` joins its threads: an actor must not wait (R19), so the
  caller chooses whether to wait. *Cost:* none known; delivery and loss are both inside the
  failure model.
- **The sender's queue and back-off (`cluster/transport.st`).** `proto_db` bounds a peer's control
  lane at 10 000 frames (`max_queue`, a send beyond it is dropped) and has a second, best-effort
  lane for `warm` frames bounded by bytes. protoBaseST has the control lane only (`warm` is
  tiered-only, never sent at depth 0 over shared storage) and bounds it by bytes, at
  `PBClusterFrame maxFrameBytes`: a frame that does not fit makes room by dropping the oldest
  queued frames, counted in `frames_dropped`, and is always queued itself. Failures follow
  `proto_db`'s `_send_loop`: a failed write closes the connection and the same frame is written
  once more on a fresh one, at once (`tests/unit/cluster_transport_tcp.st` check 11: a peer
  restart loses only the frames written into the dead connection); only a failed connect starts
  a back-off, during which the frames to that peer are dropped. The back-off is drawn from 100
  to 200 ms where `proto_db`'s is a fixed 0.1 s (the jitter is protoBaseST's). The connect and
  write timeouts are one value, `requestTimeout` (default 1000 ms, `proto_db`'s
  `connect_timeout` and `send_timeout` with which its coordinator builds the transport; a
  coordinator may pass another). The sender reads the monotonic clock for the back-off:
  `transport.st` is a shell, outside the no-clock check of the core (`tests/unit/sim_harness.st`,
  check 12). *Cost:* an old frame may be lost to a burst where `proto_db` would drop the new
  one; both are losses the protocol tolerates.
- **The transport's stats (`cluster/transport.st`).** `frames_dropped` is `proto_db`'s
  `TcpTransport.dropped`; `frames_sent`, `frames_rejected` and `connections_dropped` are
  protoBaseST's own (the plan's names), as `proto_db`'s TCP transport counts nothing else. The
  in-process network's own `stats` (`sent`, `dropped`, `duplicated`, `delivered`) are not
  ported: each endpoint counts its frames.
- **Accept errors (`proto_db` behaviour, kept).** An `accept` that fails while the transport runs
  is written to stderr and the listener tries again at once, as `proto_db`'s selector loop does:
  a persistent error (no file descriptor left) keeps the high-band listener busy and stderr
  full until it clears. An actor cannot wait to back off (R19).
- **The in-process network's faults (`cluster/transport.st`).** `PBInProcessNetwork` drops and
  duplicates frames with probabilities drawn from a seeded generator, partitions the members into
  groups and treats a stopped endpoint as a crashed node, as `proto_db`'s `InProcessNetwork`;
  it has no delays (`set_faults(delay=...)`, `set_link_delay`): delays and reordering are the
  simulator's (`PBSimFaults delay:reorder:`, in virtual time), so no test depends on wall-clock
  timing. The checklist row `test_in_process_delays_reorder_messages` is ported there
  (`tests/unit/sim_harness.st` check 13: with seed 11 all 50 messages arrive, out of send
  order, and with `reorder: false` in order). The network has no `stats` of its own and no `close` (nothing is in flight outside the
  endpoints); the endpoints count their frames (`stats`).
- **The coordinator shell (`cluster/coordinator.st`, Task 20).** Actors stand for `proto_db`'s
  threads and locks: the dispatcher and the acceptor are one high-band actor each, and attach,
  detach and every acceptor step are messages of the acceptor actor, so they never interleave
  (`proto_db` serialises them with `_log_lock`; the checklist rows that test those interleavings
  are `n/a`, Python-only API). Differences, timing or reporting only unless stated:
  - A message whose sender is not another member, or is the node itself, is dropped as
    `proto_db` `_route` does and also **counted** in `stats` `'messages_ignored'` (`proto_db`
    only logs it). The transport cannot check the sender (one-way connections, an HMAC that
    binds the receiver, CC4), so the count is the operator's only sign of it.
  - A tier write fails the tier (R57) when it signals a `PBDBError` or a `FileSystemError`
    (`proto_db`'s `ProtoDBError` or `OSError`). A `PBDBError` a rule's decision signals while handling
    a message (a protocol violation in a peer's message, a malformed value), before anything
    changed, is written to stderr and the message dropped, the node kept, as `proto_db`'s `_work`
    and `_route` do; a local request it interrupts (`_replicate:under:` of a root not labelled
    with its term, for one) is rejected with it, as `proto_db` raises it to its caller, and the
    acceptor hands the dispatcher the error of its decision on this node's own message
    (`PBOwnStepFailed`), matched to the current attempt, renewal, replication or last lost
    attempt (a late one is ignored). For a request, `proto_db` raises from `_open_attempt` into the one
    `permit()` caller driving the acquisition and sends nothing; as there, one waiter, the
    oldest, is rejected with the error, nothing is counted lost and the next waiter asks at once
    (no back-off), but the attempt's request is already out (CC1), so its cancel is broadcast (a
    failure of that cancel rejects nobody). A replication ends unknown, or in the violation. A
    renewal fails as `proto_db`'s ownership thread does (`_own_loop`): the ownership abandoned,
    its queue refused `'ending'`, no release, the node fenced. A failed held release is logged,
    as `proto_db` (3545). A failed cancel of the last lost attempt rejects the oldest waiter, as
    `proto_db`'s `_close_attempt` raises it to the driving caller; the cancel is broadcast
    already here, where `proto_db` raises before broadcasting it, and when it rejects the last
    waiter while the next attempt is open, that attempt is cancelled too (no requested term is
    left without its cancel). **A cancel failure that arrives after the acquisition ended is
    only logged.** In `proto_db` the driving caller raises inside `_close_attempt`, before it
    could open another attempt, so it never receives a permit for that acquisition. Here the
    own acceptor decides the cancel after it was sent, and the failure can come back after the
    next attempt has already won (or after every waiter left): the acquisition it belongs to
    is gone, and the waiter it would have been reported to now holds a permit of a valid term,
    so there is no caller left to raise it to. Cost: that waiter commits where `proto_db`'s
    caller would have seen the error; the error is still written to stderr, and nothing is
    unsafe (the cancel was broadcast, the won term is a regular one). An error while the effects
    of a decided step are performed (its state already published) fences the node whatever its
    class, where `proto_db` would leave the step half done: here a lost timer would strand a
    waiter; a replication whose root was sent then settles `#unknown`. Any other error fences the node, as
    `proto_db`'s lanes do; the acceptor reads the fence before each step (`proto_db`'s
    `_refusal` reads `_failure` at decision time), so a message queued before a dispatcher fence
    is never granted nor acknowledged ok. A peer's replication whose accepted append failed is decided again over the
    failed tier and refused with `ack(ok = false)` (`proto_db`'s behaviour); a grant whose promise
    append failed is never answered, as `proto_db`.
  - A fence settles a replication in flight `#unknown` (its root may have left the node) and
    rejects every other waiter with `PBUnexpectedError` (`'Node n is fenced after an internal
    failure: ...'`). A replication whose majority acknowledged a root that clashes (same label
    and epoch, another record) with the root the holder's acceptor reported accepted, or
    committed (`proto_db` `_observe_committed` compares with both, 1708 and 1725), is rejected `PBCorruptionError` (`'Protocol violation: ...'`), counted
    `replication_failures`, nothing learnt committed (`proto_db` `replicate`'s
    `except ProtoCorruptionError`, `test_x4_...`). `proto_db` raises it from its own acceptance
    or from `_observe_committed`; here the own acceptor refuses the sibling (D50, S3) and the
    holder compares when the majority is reached, so the replicator gets the violation, never an
    unknown outcome.
  - The attach of a tier follows `proto_db` `_attach_locked`: the tier attached already, or a
    tier whose `storage` is the same object as the attached tier's (`proto_db`
    `self._tier.storage is tier.storage`), is a no-op answering `true`; another is refused
    `PBValidationError` (`'This coordinator already serves another storage'`) before its roots
    are loaded. Two `PBFileStorage` objects over one directory are two storages, as two
    `FileStorage` objects are in `proto_db`. A second `PBSharedTier` of the same node over the
    same directory never reaches the attach: opening its acceptor log is `PBUserError` naming
    `cluster/<name>.roots.lock` (Review Focus 3). `_detach: aTier` (what `PBObjectSpace close`
    calls) follows `proto_db` `detach(tier)`: it detaches only that tier or one over its
    storage; the test-only `_detach` detaches whatever is attached.
  - An own acceptance queued in the acceptor's mailbox behind a detach and an attach is decided
    and logged on the new log, where `proto_db` refuses it (the tier changed under the
    replicate, ruling R55) and the replication ends unknown; the outcome reported is the
    majority's either way (`n1_a_holder_moved_to_another_disk_mid_commit...`, `n/a`).
  - `stop` finishes the acceptor step in progress; the steps queued behind it are dropped, as
    `proto_db`'s lanes return once the node is not running.
  - `stats` `'rejoining'` is derived from the published acceptor state (attached, no rejoined
    marker, healthy) rather than from a thread flag, so it turns `false`, and
    `'rejoin_blocked'` `nil`, once the tier failed or the node is fenced, where `proto_db` keeps
    `_rejoining` true (its rejoin thread stops; nothing completes the rejoin either way);
    `'persisting'` turns `false` when the persister of the node's space stops after an
    unexpected error (`_persistenceFailed:`, Task 25), and `'failure'` then names it, as
    `proto_db`'s; `'rejoining'` does not depend on it (`proto_db`'s does not either); `'dispatch_seconds_max'` is
    the longest single dispatcher step and `'dispatch_slow'` counts the steps over 10 ms
    (`proto_db` `DISPATCH_SLOW`), both measured with `Time microsecondClockValue`.
  - The L17 refusal of a short `#startupGrace` states the durations in milliseconds, the unit of
    the options, where `proto_db` states seconds.
  - Before a tier is attached the acceptor is `PBAcceptorState config:detachedAt:`: requests are
    refused `no_storage` after `learner` (`proto_db` `_refusal`'s order, `fenced` aside: a
    fenced node sends nothing), counted `grants_refused_no_storage` for a peer; a plain query
    is answered `'unknown'`.
- **Commits through the coordinator (Task 23, `cluster/round.st`, `proto_db` `_run_round`,
  `_permit_round`, `Database.run`).**
  - The round runs on the space's round runner, an actor, as messages; `proto_db` runs it on the
    thread of the commit that leads the group (the runner thread waits on its own retry, so it
    leaves the kept permission in `group.kept`). Here the runner never waits: a held caller's
    retry is a later message, and `Database.run`'s caller is an object made for each `run:`
    (`proto_db` uses the thread id).
  - `stats` `'critical'` has two stages, `'build'` (validation and path copy together; until Task 8 the merge too)
    and `'replication'`; `proto_db` has four (`validation`, `replay`, `path_copy`,
    `replication`). `critical_commits` is the same count.
  - A replicate that fails with an error (`PBReplicateFailed`) is decided by the error's class,
    as `proto_db`'s `nothing_sent`: a conflict, validation (`PBClosedError` included) or user
    error sent nothing; any other error, a failed flush included, leaves the outcome unknown.
  - **An entry's build error in a cluster round fails only that commit** (indexed queries
    ruling IQ1; the maintainer's decision of 2026-11-19). An error that one entry's build raises,
    of any class, even one that is not a `PBDBError`, fails that commit alone, and the round builds the next entry
    (`PBCoordinatorCore >> roundBuildFailed:in:now:`). `proto_db` rc4's `_permit_round`
    (`transactions.py:1660-1717`) catches only `ProtoConflictError` and `ProtoDBError` per entry
    and fails the whole round on any other error. *Why:* the maintainer's decision, for one rule in
    every mode: rc4's standalone and group-commit round already fails only the commit whose build
    raised (`_standalone_round`, `transactions.py:1149-1157`, review M2), and the same program
    should not fail its neighbours' commits in a cluster only. It is safe: nothing of the round's own root is sent before its builds end; a re-commit, if any, has already committed
    (every entry's build comes before the round's replicate), so failing one entry sends nothing of
    it.
    Unchanged: a base read that failed with `PBUnexpectedError` after the permission expired is
    still a retryable conflict (R212), and the re-commit's error still ends the round. *Cost:* a
    commit whose round-mate's build failed with, say, a `ZeroDivide` commits here where `proto_db`
    rc4 would fail it with that error (`tests/unit/cluster_round_rules.st` case 30). *Retired (phase 4,
    Task 13):* "an extractor's exception in a build" as an example of such an error. No extractor runs in a
    build any more (rc6 R24, P-C): the commit's preparation computes the keys in the caller, where an
    exception fails that commit before it is queued, and an extractor reached under the root is
    `PBUnexpectedError` (`tests/unit/purity_under_root.st`); `tests/unit/idx_merge_extractor.st` case (c)
    keeps the round rule with a non-extractor error.
  - A permission that arrives after the round closed is ended `#none` at once; `proto_db`'s
    closing thread never asked for one.
  - rc4's R148 texts ('its kept permission is still being ended', '... s of it spent waiting
    for its kept permission to be ended') and its misuse error ('already holds a write
    permission') have no counterpart: the done of a permission and the next permit request are
    posted in that order into the one dispatcher mailbox, so a commit never meets a permission
    still being ended. Its wait counts inside the permit's own bound (the space's `lockTimeout`
    when one was given, else `acquireTimeout`, as rc4's), and the `PBTimeoutError` names that
    bound in milliseconds ('within 8000 ms'), never what is left of it (rc4 C1). rc6's `test_kept_permit_window.py`
    is ported on this mapping (phase 5, Task 19 fix round 1; `tests/unit/cluster_kept_permit.st`): a seam of the test
    holds the done (`RoundSeam doneGate`), and a commit asked meanwhile waits for it, bounded by its permit timeout
    once (`transactions.py:1852`'s refusal: rc6's sentence 'Node <id> could not obtain a write permission within
    <bound>', checked up to its reason, with the bound in milliseconds and protoBaseST's reason). Each of rc6's three
    tests of that wait has its own check there: the timeout, the one deadline the waiting runner holds (500 ms after
    it asked: the wait is never given a new budget), and the bound named, never 0 ms.
  - `'replication'` in `stats` `'critical'` runs from the send of the replicate to the settle of
    the commit on the runner (it includes the time the answer waits in the runner's mailbox);
    rc4 times the `replicate` call.
  - Whether an attempt of `run:` will retry is the attempt transaction's own (its commit entry);
    a commit made by another transaction inside the block does not inherit it, as every commit
    inside `fn` inherits rc4's thread-local `retry_left`.
  - A space closed while its replicate is in flight posts the permission's done `#unknown` at
    once, while the coordinator's replication may still be running; rc4's closing thread never
    ends a permission a runner is still replicating under. The owner forgets the permit on the
    done and abandons the term (safe); the replication then ends as any other.
  - The public reads (final review M2). `proto_db`'s `healthy`, `owner`, `cluster_size`,
    `voters`, `is_voter` and `majority` are `isHealthy`, `owner`, `clusterSize`, `voters`,
    `isVoter` and `majority`, and `persister.stats()` is the space's `persisterStats` (the
    persister belongs to the space here). Left out, each with its reason:
    `wait_committed_change` (protoBaseST's committed root is an Atom the acceptor publishes, with
    no version counter or condition to wait on; a reader polls `committedEpoch`, and `sync:` is
    the durability wait); the `persister` and `tier` objects (owned by the space; `_persister`
    and `_tier` stay private); `transport`, `lease_duration`, `acquire_timeout` and
    `restart_grace` (read from `config`: `leaseDuration`, `acquireTimeout`, and `leaseDuration +
    driftMargin`; the transport is an option, not state to read back); `known_root`,
    `accepted_root` and `committed_root` (`committedRoot` and `acceptorState`); and the commit
    path's members (`permit`, `finish`, `replicate`, `acquire`, `release`, `lease` and the
    others), which the commit round calls through private selectors (`_permit`, `_done:outcome:`,
    and so on) and an application never calls (chapter 14).
  - Reads (Task 24, `space.st`). `proto_db`'s readers read the coordinator's `_committed`
    under its lock, which the commit thread sets before `commit()` returns. protoBaseST's
    committed knowledge is the acceptor's (an actor), so the readers' root is an Atom the
    acceptor publishes to, and the commit round publishes its root there too, before the commit
    settles (`_publishCommitted:`): the Atom keeps the higher root (`PBRootOrder`), so the
    acceptor's later publish of an older root never lowers it; only the acceptor's drop
    (`forceRejoin` on a survivor) and an attach (which resets it to the new log's committed root,
    as `proto_db`'s attach resets `_committed`) clear it. A recovery round publishes the committed
    roots it learnt there before it answers, as `proto_db`'s `recover_root` observes them under
    its lock before it returns. *Cost:* none; the readers see what `proto_db`'s do.
  - A persisted root read but not learnt (final review M5, `_committedRecord`). A read that
    knows no committed root, and whose recovery failed, reads the persisted root and has the
    acceptor learn it. Two things can stop the learn. The first is a fence that lands between
    the read and the learn: a fenced acceptor learns nothing (`acceptLearnCommitted:`), while
    `proto_db`'s `_observe_committed` does not check the fence and learns it. The second is a tier
    detached meanwhile: `proto_db`'s `current_root` then says nothing and answers `None`, the
    empty space. In both cases protoBaseST answers the persisted root it read, which is a
    committed root, and never the empty space. For the fence, this is what `proto_db` reads. For
    the detach, it differs from rc4: rc4 reads the empty space (`listDatabases` would answer
    `#()`, `openDatabase:` "does not exist"), which is a wrong state, not an older one. *Cost:*
    on a fenced node that learnt no root, every snapshot reads the storage root again.
  - A fenced node's recovery is refused at once (`PBUnexpectedError`). `proto_db`'s fenced node
    sends its query, gets no answer, and ends in `ProtoConflictError`. Either way the read falls
    back to the persisted root: `_committedRecord` treats the fenced refusal as a failed
    recovery. *Cost:* none (the fenced node answers sooner).
  - The confirmation's check (`needsConfirmation`) and its record that it started (`_confirmed`)
    are two steps in both: `proto_db` takes the coordinator's lock for each, protoBaseST reads the
    acceptor's published state and posts `_confirmed` to the dispatcher, which hands it to the
    acceptor. Two snapshots that pass the check before the record both confirm in either; the
    window here is wider by that hop. *Cost:* an extra empty round, never a weaker read.
- **The persister (Task 25, `cluster/persister.st`, `proto_db` `Persister` at v2.0.0rc4).**
  - Every storage write of the persister goes through the space's round runner
    (`PBRoundRunner >> persist:`), the actor that makes the commit round's `pushAtom:` and
    `flushSegment` on the same storage; `proto_db`'s persister thread calls `PlainTier.persist`
    itself, whose storage serialises writes with its own lock. protoBaseST's storage takes no
    lock to serialise its writes and its root lock is per storage object and not re-entrant
    (Task 21 review I1): run side by side, a persist refused inside a commit's write in progress
    would keep the root lock for good. *Cost:* a persist waits behind the commit work queued on
    the runner before it; commits never wait for a persist longer than one `persist:`.
  - A write made beside the runner anyway (a contract violation) refuses the persist's
    `replaceRoot:` at once; `unlockRoot` then releases the root lock at once (the write in
    progress is not a publish) or, when that write is a publish, owes the release to it, which
    performs it when it ends (Dec 2026, the maintainer's decision; before, the lock was kept for
    good). The refusal is a stderr message and a counted, retried persister error, never an
    error surfaced to users. `proto_db` has no counterpart: its `publish_root` waits for the
    storage's locks and releases the root lock in a `finally`, so its persister never retries
    holding it. *Cost:* none; the next pass retries one backoff later.
  - The persister belongs to the space: `PBObjectSpace storage:coordinator:` starts it after the
    attach and `close` stops it before the detach (a write in flight finishes first). `proto_db`'s
    coordinator starts it in `attach` and stops it in `detach` and `stop`; here a coordinator
    stopped under an open space stops the persister at its next pass (its waiters then end
    `PBTimeoutError`, 'The persister stopped before the root was persisted', as `proto_db`'s).
  - "This node committed it" (`proto_db`'s `committed_root()` committer `== node_id`) is the
    readers' committed root being the highest root this node's commit round published at its
    commit point (`PBClusterCoordinator >> _committedHere:`); a drop or an attach forgets it, as
    `proto_db`'s `_committed_by` is replaced by the next root observed. *Cost:* none.
  - `#busy` (another holder has the root lock; `persist:` never waits) is counted `'roots_busy'`,
    a protoBaseST counter, and retried at the next pass, one `persistInterval` later; `proto_db`
    waits for the lock inside `publish_root`.
  - DEPTH = 0: nothing is shipped, verified, uploaded or released, and `check_backlog` has no
    counterpart, as `proto_db`'s `PlainTier` answers each of them with a no-op (`_persistable` is
    true for a tier that is not a cluster tier). The persister never calls `flushLocal`, as
    `proto_db`'s does not: the commit round flushes before its replicate (L11).
  - `sync:` takes milliseconds (a SmallInteger >= 0, or `nil` for no deadline), `proto_db`'s
    `sync` seconds; `PBDatabase >> sync:` is the space's. The persister's counters are its own
    (`aSpace persisterStats`: cycles, roots_written, roots_behind, roots_busy, errors,
    refreshes, persisted_epoch, last_error), as `proto_db`'s `persister.stats()`. The lag is
    measured on the node's clock (the `#clock` option's when set), `proto_db`'s on
    `time.monotonic`. An unexpected error is written to stderr and kept, not re-raised: no
    thread dies with it.
  - A refresh hands the root it read to the acceptor (`_learnPersisted:from:`, a message never
    waited) and records it persisted at once, so a waiter may return a moment before the
    readers' committed root shows that root; `proto_db` does both under its lock. *Cost:* none
    for `sync:`, which promises durability, not visibility.
- **The shared tier and cluster storage mode (Task 21, `cluster/tier.st`, `proto_db`
  `PlainTier`).**
  - Cluster mode is chosen when the storage opens (`PBFileStorage clusterPath:`, CC20), not
    inferred: `proto_db`'s `FileStorage` has no mode, and its `ObjectSpace` takes any storage
    with a coordinator. protoBaseST refuses `PBObjectSpace storage:` of a cluster-mode storage,
    `PBObjectSpace storage:coordinator:` of a plain one and `PBSharedTier storage:nodeId:` of a
    plain one (`PBValidationError`), and `PBFileStorage path:` keeps refusing a directory holding
    `cluster/` (`PBNotSupportedError`). In cluster mode `replaceRoot:` publishes only a SpaceRoot
    that carries a `cluster_term` (`PBValidationError`, nothing written), a check `proto_db`
    does not make: a plain commit through a cluster node's storage would publish a root the
    cluster's order cannot place. *Cost:* none for a cluster; a plain process must not open a
    node's directory, as before.
  - `persist:` (CC19) takes the root lock without waiting (`tryLockRoot`) and answers `#busy`
    when another holder has it; the root is read and compared under the lock, then published
    with `replaceRoot:` (storage epoch + 1). `proto_db` reads outside the lock and retries a
    lost compare-and-swap up to 100 times inside a waiting `publish_root`. Under the lock no
    lock-respecting writer can move the root between the read and the publish, so there is no
    retry loop: a `PBConflictError` (a writer that ignores the lock) is signalled to the
    caller. The persister reschedules a busy attempt (Task 25), so it never waits. The
    comparison has rc4's shape (delta C4): the storage's root makes the persist a no-op when it
    orders after the new one, or is the same root at a version at or above the new one's (the
    version is outside the order of roots), and `readPersisted` keeps the version read; at
    format 4 every root is version 4, so this is the old comparison. `proto_db`
    also retries a `ProtoOutcomeUnknownError` (reading the root again decides) and raises
    `ProtoUnexpectedError` after 100 lost races; here neither exists: a file-system failure
    inside `replaceRoot:` is `PBUnexpectedError`, leaves the storage failed (every later write
    refused) and is signalled to the persister, and no re-read decides it.
  - `persist:` refuses (`PBValidationError`, nothing written, the lock released) a
    `PBLabeledRoot` whose label or epoch differs from the `cluster_term` or `cluster_epoch` of
    the SpaceRoot it points to (a protoBaseST addition; `proto_db` trusts the caller). Without
    it the persisted root would be ordered by one key and reported by `readPersisted` with
    another, which can look like the persisted root went backwards. *Cost:* one SpaceRoot read
    per persist.
  - `PBObjectSpace close` on a node whose coordinator is stopping closes the tier's log only
    once the stop has settled (`_detach:` chains on `stop`'s `Future`), so the acceptor step in
    progress has finished; `proto_db`'s `detach` takes the log lock instead.
  - A log holding entries of kind 5 or 6 (written by a node of a tiered storage) is refused
    `PBNotSupportedError` when the tier opens (CC15); `proto_db` `PlainTier` reads it.
  - The log name follows `proto_db` `_node_log` (CC21): an id outside `[A-Za-z0-9._-]{1,64}`
    is not refused, its file is `cluster/<lowercase hex of its UTF-8 bytes>.roots`. A storage
    without a directory (`proto_db`'s in-memory logs over `MemoryStorage`) does not exist here.
  - `canRead:` (the rejoin's probe of its adopted root) answers whether the storage can load the SpaceRoot
    record (a closed storage is `PBClosedError`, not false); `proto_db`'s `PlainTier` has no such method (the probe is a protoBaseST addition,
    see the rejoin entry above).
  - The ported power-loss check (`test_a_new_acceptor_log_and_its_directories_survive_a_power_loss`,
    kind `plain`) observes the directory syncs through the `PBAcceptorLog _syncDirectory:` seam
    and reloads the log; protoST cannot simulate a power loss. The `tiered` kind is not ported
    (DEPTH = 0).

## Indexed queries

> **0.3.0.** These are the differences from `proto_db` of the
> [indexed-queries spec](superpowers/specs/2026-11-18-indexed-queries-design.md), as shipped; the
> chapters ([17](tutorial/17-indexes.md), [18](tutorial/18-queries-and-plans.md),
> [19](tutorial/19-ordered-reads-and-pages.md)) and the guide ([queries.md](queries.md)) link
> here. The entry "Indexed collections are written, queried and paged" above says what
> the collections do. Every row is in force.

| What | Difference from `proto_db` | Why | Cost |
|---|---|---|---|
| Opaque predicates in `explain` | A block condition is the node `BlockFilter` with `description`, where `proto_db` has `PythonFilter` (call IC6). | The node runs a protoST block; naming it after Python would mislead. | A one-name difference in `explain`; the query vectors hold no opaque predicate. |
| Equality on the field builder | `eq:` and `ne:` build `==` and `!=`; `=` is not overridden on `PBField` (IC4, ruling IQ2). | `=` must stay an equality for collections and tests. | Less like Python's `F.city == "Oslo"`; `aField = v` answers a Boolean, which `where:` refuses. |
| Index constructors | `name:keySpec:` takes a `PBKeySpec` only (a String is `PBValidationError`); one path is `name:path:` (controller ruling CR3). `proto_db`'s `KeyGroupIndex(name, key_spec)` accepts a `KeySpec` or a str path. | One argument, one type: a keyword selector names the convenience instead of overloading the argument. | A path is written `name: 'by_city' path: 'city'`, not `name: 'by_city' keySpec: 'city'`. |
| Extractor blocks | `registerExtractor:block:version:` takes a `BlockClosure` only (anything else is `PBValidationError`); `proto_db`'s `register_extractor` takes any callable. | An extractor is `[:element \| key]`; one type keeps the identity test (`==`, `proto_db`'s `is`) and the purity contract simple. | An object that answers `value:` must be wrapped in a block. |
| `isExtractorRegistered:` | A protoBaseST addition: `proto_db` has no such function (its programs call `extractor_version` and catch the error). | Asking needs no exception handler. | None: one more message. |
| Projection | `project:` and `collect:`; `PBQuery` has **no** `select:` (ruling IQ2). | Smalltalk's `select:` filters; `proto_db`'s `select` projects, and would read backwards. | A name to learn. |
| Selection blocks | Not in the first release (ruling IQ2): a block condition is opaque and never uses an index. | Translating a block by running it on a recording object fails silently (`30 < (p at: 'age')`, inlined `ifTrue:` and `==`, methods of the element). | Index-using conditions are written with `PBField`. |
| Plan choice on near ties (R2) | The descent term `log2 (G + 2)` and a sort's `n log2 n` are computed by `PBCost class >> log2:` (`src/protobase/plans.st`, the one place a logarithm is computed, plan call IP7) as `ln x / ln 2` (protoST has no `log2`; ruling IQ4: protoST is not changed), which can differ from C's `log2` in the last bit. Two candidates whose costs are within a relative 1e-12 may be ranked differently: the same answer by another plan. | No protoST change for plan parity (IQ4). | The query vectors (`tests/conformance/queries.st`) report such a plan difference by name and do not fail on it; it counts as a near tie only when the choice differs (the node and index names) and the root costs agree within plan call IP8; any other plan difference, and every result difference, fails. Measured at Task 7: 0 near ties in the 314 recorded queries, every plan node for node and cost for cost `proto_db`'s. **Vector plans (DV6; vectors V6, V7):** the hnsw estimate's descent `log2 (members + 2)` is `PBCost class >> log2:` too (`vector_backends.py:815-821`), so an hnsw candidate can rank otherwise on a near tie in the same way; the vector query cases (vectors V7, 101 of the 415 recorded queries, 16 over an hnsw index, 13 of them planned and their execution refused, DV1) have 0 near ties, every vector plan node for node and cost for cost within IP8 `proto_db`'s. |
| Unknown index kinds (Task 4a; narrowed by vectors V5) | A collection holding an index of a kind protoBaseST does not know (an opaque atom, such as a custom `proto_db` index kind) stays read only: every change of it is `PBNotSupportedError` naming it (IC2, ruling IQ5 as narrowed by IQ5a). A collection holding a `PBVectorIndex` is not refused since V5: its mutators maintain it as `proto_db`'s do (Addendum V, 2.10). | Maintaining the other indexes but not that one would write a stale index, and an unknown kind cannot be maintained. | Such a collection is changed from Python only. |
| Python's own errors (DV7; vectors V1, V2, V3, V6) | Where `proto_db` fails with an exception Python raises itself, not a `ProtoError`, protoBaseST refuses at the same call, and at the same point of its checks, with `PBValidationError` carrying CPython's message. In force: (a) an `ip` or cosine score whose exact sum overflows (`OverflowError`, `vector_backends.py:128`, `136`; `PBVectorMath`, V1), and so, since V6, the execution of a search plan or a `nearOracle:...` that scores such a vector, when it is scored (the IVF probe count and the ranking score each entry they reach; `PBVectorMath` computes every score of a search); (b) a signalling-NaN `Decimal` as a vector component of a stored element, in `withAdded:`, `withRemoved:`, `build:` and `validate:` ("cannot convert signaling NaN to float", the `ValueError` of `float()` in `canonical_vector`; V3; a component that already made the key invalid, a Boolean before it, masks it as in Python; `nearOracle:...` too, since V6, as `near_oracle`'s `canonical_vector`); (c) a signalling-NaN `Decimal` as a `PBNearQuery` component or threshold ("cannot convert signaling NaN to float", `ValueError`, `terms.py:93`; V2); (d) an Integer beyond the Float range as a `PBNearQuery` component or threshold ("int too large to convert to float", the `OverflowError` of `math.isfinite`, `terms.py:93`; V2); (f) a metric Python cannot hash, such as a list (the `TypeError` of `metric not in NEAR_METRICS`, `terms.py:123`; V2), refused with `proto_db`'s metric sentence, since CPython's ("unhashable type: 'list'") names a Python type. (e) an Integer `retrain_growth` beyond the Float range ("int too large to convert to float", the `OverflowError` of `math.isfinite` in `_growth`, `vector_backends.py:320`; V3, checked by `tests/unit/vec_index.st`). Filing an element with a signalling-NaN component under `invalid` would write a space whose `validate` crashes in `proto_db`, so it is refused. The term vector records `proto_db`'s class for (c), (d) and (f) (`tests/interop/py_term_cases.py`, cases named DV7). | The host's exception classes; "refuse, never diverge": the operation fails at the same point in both, and nothing is written. | Only the class differs (and, for (f), the text). |
| hnsw search (DV1; vectors V6, ruling VQ1) | An `'hnsw'` index is maintained, validated, explained, estimated and planned as `proto_db`'s, but the execution of its plan (alone, under a `PBVectorSearch`, or restricted to a condition) is `PBNotSupportedError` naming the index, at the first execution and never at planning: `proto_db` answers it when `hnswlib` is installed and refuses it the same way, at the same moment, when it is not (`vector_backends.py:290-302`; `tests/unit/test_vector_index.py:520-531`). | The graph is hnswlib's (native C++, built per process, `deterministic = False`, `vector_backends.py:755`): it is not part of the format, and `proto_db` does not promise the same graph twice. | A program querying an hnsw index from protoST gets an error; the index can still be changed. Checked by `tests/unit/vec_plans.st`. |
| The text of the hnsw refusal (DV8; vectors V6) | "Index 'v' (VectorIndex on vec): the 'hnsw' vector backend needs hnswlib, which protoST cannot load; use the 'exact' or 'ivf_flat' backend", where `proto_db` says to `pip install hnswlib` and warns about free-threaded CPython (`vector_backends.py:298-301`). Every other text of the vector port is `proto_db`'s. | The advice would be wrong in protoST. | Text only. |
| The exact backend's `numpy` (DV2; vectors V3, V6) | `'numpy'` is validated, kept and written as `proto_db`'s, and has no effect: an exact search scores every member exactly (`PBVectorMath`), where `proto_db` with numpy screens candidates in float64 and re-scores them exactly (`vector_backends.py:22-27`, `433-439`). | The screening is an optimisation whose result is, by construction, the exact answer. | None on answers (both modes of `proto_db` give VB1's checksums); only speed. |
| No derived-structure cache (DV4; vectors V6) | A search reads the version's store tree itself: `proto_db` caches, per index version, a flat snapshot (exact), the grouped lists (ivf_flat) and the hnsw graph in a process-wide `DERIVED` cache (`vector_backends.py:200-272`). protoBaseST has none: an exact search walks the store; an ivf_flat search reads only the lists it reaches in probe order, each by a key range of the store tree bounded on the list number (an Integer compare), and skips an empty one as it reaches it (`proto_db` filters the probe order against its cached lists first: the same lists are probed). | No process-wide mutable state in the Smalltalk layer (spec 5.1); the tree already gives per-list access. | No first-query build cost and nothing to release when a space closes; every exact search re-reads the tree (bench VB1 has the first query and the repeated ones). `test_closing_a_space_releases_its_derived_vector_structures` is n/a. |
| IVF training (DV3; vectors V4) | An `'ivf_flat'` index is trained by `proto_db`'s pure-Python k-means (`vector_backends.py:527-563`, `644-661`), operation for operation: the vectors sorted by their big-endian IEEE bytes, normalised for cosine, the initial centroids at `random.Random(seed).sample(range(n), nlist)` (CPython's Mersenne Twister, ported), Lloyd iterations whose distances sum `(a - b) ** 2` terms, ties to the lowest list, sums added in data order (each distance is one call of protoST's `Float fsumOfPowSquaredDifferences:with:` (0.16.0), bit for bit the Smalltalk loop of `raisedTo: 2` and `sumNonNegative:`). `proto_db` trains with numpy instead when numpy is importable (`531-543`). CPython's `float ** 2` is the C library's `pow`, which is not correctly rounded (it differs from `(a - b) * (a - b)` on half-way squares, Addendum V 2.5); protoBaseST squares with `raisedTo: 2`, the same `pow`, and sums centroids with plain `+` (on protoST 0.15.0 only the correctly rounded sums, the distances' `_sum_nonnegative` and the cosine normalisation's norm, run in protoST's fsum primitive, bit for bit the Smalltalk kernel's; the squares stay `raisedTo: 2`), so its centroids and lists equal those of `proto_db` without numpy byte for byte, on the same host's libm (CPython 3.14 and glibc 2.43 on the reference host: `tests/interop/vector_index_identical.sh`, every training of four growth histories crossing `nlist` and `retrain_growth`; `tests/unit/vec_ivf.st`, a subnormal-square and a half-way case). **The libm note:** the centroids of `proto_db`'s pure path are a function of the host's `pow`; another libm (musl, Apple's, Microsoft's) may round some squares differently, for `proto_db` against itself as for protoBaseST, and a libm that set `ERANGE` on a subnormal square would make CPython's `**` raise `OverflowError`, which `_sum_nonnegative` turns into an infinite distance, where protoST's `raisedTo:` answers the subnormal: training would not fail on either side, but another centroid could be nearest, so the centroids would differ (glibc does not set it: 300,000 such squares raised nothing). Identity is claimed and tested on one host, both sides on its libm (RV7). **Two differences in how the square is reached, neither changing a byte:** (1) an overflowing square makes CPython's `**` raise `OverflowError` inside `fsum`, which `_sum_nonnegative` answers as an infinite distance; protoST's `raisedTo: 2` and the 0.16.0 primitive answer an infinite term, and the msum of an infinite term among finite ones is infinity, so the distance is infinite in both. That needs no term to be a NaN, and none can be: a canonical vector is finite with a finite squared norm (`canonical_vector`), and a centroid is a mean of such vectors, so every difference is finite or infinite, never a NaN (`tests/unit/vec_math.st` 16 pins an overflowing square and an overflowing sum on both paths); (2) CPython's `float_pow` squares the absolute value of a negative base, while `raisedTo: 2` and the primitive pass the signed difference to `pow(d, 2.0)`; glibc's `pow` with exponent 2 depends only on the magnitude, so the bytes are the same (`tests/unit/vec_math.st` 10 and 16 square a half-way difference of either sign). **Platforms:** protoST's deviation D58 (0.16.0) records that MSVC's `pow(x, 2.0)` rounds some half-way squares differently from glibc's, for CPython there as well; protoBaseST's tests pin k-means and pow-square bytes computed by CPython on glibc, so they hold on that libm only. protoBaseST has no Windows CI; on another libm those pinned bytes are expected to differ in the last bit, not the two paths from each other. | Only the pure path is specified operation by operation; numpy's results depend on its BLAS, and the format leaves the centroids to the writer (`format-spec.rst:65`, `1448-1456`). | On one stored database both answer identically: list numbers, probes and rankings are computed from the stored centroids, whoever trained them, and `validate:` accepts either side's index. What differs is the centroids after a (re)training of the same history: protoBaseST's may differ in the last bits from those of `proto_db` with numpy installed. |
| Symbols in `near[]` (vectors V2) | A Symbol is accepted wherever a `near[]` query takes a String: as its metric (`#l2`) and as a key of the mapping form (`#vector -> ...`). Python has no Symbols, and `proto_db` takes a `str` only. | In protoST a Symbol is a String (`#l2 isSymbol` answers false, its class is `String`), so the two cannot be told apart, and refusing one would refuse the other. | None: `#l2` names the metric `'l2'`, as the String does. |
| Atoms and instant-form IANA datetimes in `describe` (Task 5) and in the vector port's messages (vectors V2, V3) | `describe` (so `explain`) renders an atom as `<type name oid=...>`, and so do the texts of `PBNearQuery`, `PBVectorBackend` and `PBVectorIndex` that quote a value (one helper, `PBCodec _pyRepr:`, renders every value they quote: `withRemoved:` of a record the index does not hold, a tampered element in `validate:`) and an instant-form datetime in an IANA zone by its `printString`; `proto_db`'s `display_value` prints Python's `repr`: a record's fields (`DBObject(r=1)`), a collection's count, a stub's storage pointer (`<type stub at ...>`), a zone datetime's wall clock. Every other value is rendered as Python renders it, checked by `tests/unit/qry_terms.st`: against `proto_db` for the case operands (numbers, `Decimal('1.50')`, `inf`, strings, `b'\x00'`, dates, naive and fixed-offset datetimes, times, timedeltas, UUIDs, tuples), and against CPython's text for the rest (`Decimal('Infinity')`, `Decimal('NaN')` and the other specials, named offsets, `fold=1`, a time or a format-3 datetime in an IANA zone, `zoneinfo.ZoneInfo(key='Europe/Rome')`, `MutableObject('cell')`, maps as `{'@dict': ...}`). | Python's `repr` of a record walks its fields with Python's rules; an instant-form datetime holds only its UTC instant, and its wall clock in the zone needs a time-zone database (design 4.3). A time and a format-3 datetime keep their wall clock, so they are rendered. | The `explain` of a term whose operand is an atom, or of a key that is an instant-form zone datetime, differs in that one value, and so does a vector refusal that quotes a record (`does not hold <proto_db.core.dbobject.DBObject oid=...>` where `proto_db` says `does not hold DBObject(vec=(1.0, 0.0))`); results do not. |
| Boolean counts in a tampered vector index (vectors V3) | `validate:` compares a vector index's stored totals (`'total_count'`, the invalid group's total) and counts as Python's `==` does (`true` is 1, `6.0` is 6), so it judges a tampered space as `proto_db` does. A hook that does arithmetic on such a stored value does not: `withRemoved:` computes `count - 1` and `total - 1` in Smalltalk, so a stored `true` fails there (`doesNotUnderstand: -`), where Python computes `True - 1` as 0 and goes on. | A Python `bool` is an `int`; a protoST Boolean is not a number, and emulating Python's arithmetic in every hook would serve only data that no writer of either implementation produces. | Only on a space already tampered with (both writers store Integers): `validate:` answers as `proto_db` does, and a change to such a collection fails where `proto_db` would continue. |
| `in` over a `Set` (Task 5) | A protoST `Set` keeps `true` and `1` as two operands; a Python `set` holds one of them, since `True == 1` there. Both sort their operands by order key. | The difference is the host's set, not the term: `PBTerm` keeps what it is given, as `proto_db`'s `Term` does. | `in: (Set withAll: { true. 1 })` also matches 1, where `{True, 1}` in Python matches only `True`; a sequence (an `Array`) is the same in both. |
| Block predicates (Task 5; DV5, vectors V7) | `PBBlockPredicate` (`proto_db`'s `PythonPredicate`) describes itself as `{ 'block' -> description }`, where `proto_db` writes `{'python': description}`; it takes a block of one argument (`proto_db`: any callable). Since the vectors phase's V7 a `VectorSearch`'s `'where'` can hold one: `near(k)` with a block given to the leading `where:` steps (ruling R27) puts the block into the search's predicate, and its `explain` describes it so (DV5). A block's description is the one it was given (`'block'` for a `where:` block), where `proto_db` describes a lambda by its qualified name, file and line. Its refusal of the 0.1 list form (`asList`) reads `PythonPredicate('d') wraps a block and has no 0.1 list form`, where `proto_db` writes `... wraps a Python callable and ...`: the predicate is quoted as `proto_db`'s repr, only the noun differs. | Named after the language that runs it, as `BlockFilter` (call IC6). | A one-key difference in the description of a condition holding a block, and so in a `VectorSearch`'s `'where'`; one noun in the `asList` refusal; the query vectors hold none. |
| `near[]` inside an OR or a NOT holding a block: the text (vectors V7) | `where:` refuses a `near[]` term inside an OR or a NOT holding a block with `proto_db`'s class and text template (`linq.py:344-353`), the part rendered as `render:` renders it. In two shapes the rendering differs: `(a | near) | aBlock` reads `(a == 1) | (v near[] ...) | (block)`, where `proto_db` writes `((a == 1) | (v near[] ...)) | (block)`; and `(near | aBlock) not not` reads `(v near[] ...) | (block)`, where `proto_db` writes `~(~((v near[] ...) | (block)))`. And `proto_db` describes a lambda by its qualified name, file and line, which no block has (row above). | One layer here: a block is a `PBBlockPredicate`, an expression node, so `PBOr withAll:` flattens a nested OR and `PBNot of:` collapses a double negation (`expressions.py`'s `Not` rule). `proto_db` has two layers: its `Predicate` wrappers (`_Pure`, `_AnyOf`, `_Negation`) keep a pure OR as one part and do not collapse a negation. | The refusal and its class are `proto_db`'s; the text's parenthesisation differs in those two shapes (11 shapes compared in review 2 of task V7: 8 identical, these 2 different, 1 not buildable in Python). |
| `(near & aBlock) not not` (vectors V7) | Accepted, and answered as `near & aBlock`: the k nearest among the elements the block accepts (ruling R27), where `proto_db`'s front end refuses `~~(near & fn)` (`ProtoNotSupportedError`, `_check_no_near`). | `PBNot of:` collapses a double negation, so `where:` receives the logically equal `near & aBlock`; this is what `proto_db`'s own expression layer does with `Not(Not(And(near, PythonPredicate)))`, which it collapses and accepts. Matching the front end's refusal would need a second, non-collapsing negation for a contrived input. | A condition `proto_db`'s front end refuses is answered here, with the answer of its logically equal form. |
| The 0.1 list syntax (Task 5) | `PBExpression compile:` takes an `Array`, an `OrderedCollection` or a `PBFrozenList` as a list (`proto_db`: a Python `list`); a `PBTuple` is refused, as a Python tuple is. | A list in protoST is any of the three, and a decoded MessagePack list is a `PBFrozenList`. | None. |
| Lists in `explain` (Task 6) | Every list in an `explain` (`'indexes'`, `'children'`, `'keys'`, the operands of a term) is a `PBFrozenList`, where `proto_db` answers Python lists and tuples. | A decoded MessagePack list is a `PBFrozenList`, so an `explain` compares with `proto_db`'s as decoded, and `PBNotation describe:` prints it (it cannot print an `Array`). | `at:` and `do:` work; `first` is spelled `asArray first`. |
| Blocks in `explain` (Task 6) | A `PBSortKey` or `PBProject` block is described by its description, `'block'` by default (`key:descending:description:`, `source:fields:description:`); `proto_db` describes a callable by its `__qualname__`. | A protoST block has no qualified name; the caller names it. | The `'key'` or `'function'` of a block differs; no vector holds one. |
| Atom operands in an index plan's `explain` (Task 6) | The `'term'` of an index plan whose operand is an atom is rendered by `describe` (the Task 5 row above); everything else of that `explain`, and its estimate, equals `proto_db`'s (checked for every single-term case of the conformance vector by `tests/unit/qry_index_plans.st`). | As the Task 5 row. | As the Task 5 row. |
| Ordered index plans (Task 6; key check order, Task 7) | `orderedPlan: aKey descending: aBoolean` takes the key to order by and checks it as `plans.py`'s `ordered_index_scan` does, in its order: the key (a `PBKeySpec`, or a term path through `PBKeySpec forTermPath:`, `PBValidationError` for anything else), then the direction (`PBValidationError` unless a Boolean), then `supportsOrder:` (`PBNotSupportedError` for another key); `proto_db`'s `ordered_plan(descending)` takes the direction only, and `ordered_index_scan` checks the key. | One message carries both checks of `proto_db`'s pair, so no caller can ask an index for an order it does not have. | One argument more; its refusal is `ordered_index_scan`'s sentence ("Index 'n' cannot iterate in the order of k") for every kind, `base.py`'s "does not provide ordered iteration" having no entry point here. |
| `windowFrom:to:` (Task 6) | Always answers an `Array`: by rank when the plan offers rank access, otherwise read through `do:` and stopped after the window. `proto_db`'s `window(start, stop)` answers `None` without rank access; `byRank` answers whether it does here. | A caller asking for rows wants rows; whether they were sought is a separate question. | None for results; a caller that needs the cost bound asks `byRank`. |
| The count node (Task 6) | `Count` is built by `PBCountPlan source:`; the class `PBCount` is the cluster coordinator's counter effect (0.2.0). | protoST classes share one namespace. | A name to learn: `explain` still says `'Count'`. |
| Pagers (Task 9) | In-process only: no portable token, no `resumePager:` (ruling IQ3). The pager's `explain` has no `'portable'` key, which `proto_db`'s `Pager.explain` has (`pager.py:221-224`); a pager here is never portable (ruling CR7). | The token's plan digest is over Python's `repr` of the plan, which protoST cannot reproduce byte for byte (spec 3.2; a portable digest is proposal IQ7, not sent). | A page sequence cannot be resumed by another process or language. |
| A pager's materialised result (Task 9) | A pager whose plan has no rank access runs the plan when a page or `rows` first needs it and keeps the result in an `Atom` set once from nil; two actors asking at the same moment may both run the plan, and every page is then served from the one result installed. `proto_db`'s `Pager._materialized` takes a `threading.Lock`, so it runs the plan once; it also accepts a `cache=` (the query result cache), deferred here (row "Deferred"). | No lock is held across allocation (Global Constraints); the plan reads immutable versions, so both runs answer the same rows. | Under a race on the first page, the plan's work is done twice, once wasted; the pages are the same. |
| `pagerSize:` (Task 9) | `aQuery pagerSize: n` is `proto_db`'s `Queryable.pager(n)`; `PBPager on: aSource pageSize: n` its `Pager(source, n)`, with the same sources (a plan, a query, a collection) and the same refusals (a page size an Integer ≥ 1, a page number an Integer ≥ 0, `PBValidationError` for `ProtoValidationError`). | A keyword selector names its argument. | None. |
| `where:` and the list syntax (Task 8) | `where:` takes a `PBExpression` or a one-argument block only (ruling CR6); the 0.1 list syntax is `PBExpression compile:`'s (and `PBPlanner`'s), so `q where: #('city' '==' 'Oslo')` is `PBValidationError` with the text `where: expects a PBExpression or a one-argument block, got a Array`. `proto_db`'s `Queryable.where` accepts a list too (`test_where_accepts_expressions_and_the_list_syntax`). | An Array is also a Smalltalk collection value: one way in keeps the refusal of a Boolean (`aField = v`) exact, and the list syntax stays one message away. | `where: (PBExpression compile: aList)`. |
| Single-value projection (Task 8) | `project:` always answers maps (a `PBFrozenDict` per row), from an Array of paths or `PBField`s or a map of output names; `proto_db`'s `select("name")` answers the bare values. A single value is `collect: [:e \| e at: 'name']`. | `project:` has one result shape; a block names a computed answer. | One message more for a bare value. |
| Query sources (Task 8) | `PBQuery from:` takes a `PBIndexedCollection`, a `PBQueryPlan` or a `PBQuery` (answered as is); a protoST collection (an `Array`, an `OrderedCollection`) is `PBValidationError`. `proto_db`'s `from_collection` also takes any iterable, through `ValuesScan` (deferred, row below). | `ValuesScan` is deferred (ruling IQ3). | Host collections are filtered with Smalltalk's own `select:`. |
| First of nothing (Task 8) | `first` of an empty query is `PBUserError` ("first of an empty query; use firstOrNil when no row is expected"); `proto_db` raises `ProtoUserError` too, with its own text. | The hierarchy maps one to one; the text names the protoST message. | None. |
| Benchmark sizes (Task 8) | Bench Q1 measures 10^2 to 10^4 records by default, not the spec's 10^2 to 10^5 (spec 7.3); Q5 (Task 9) measures 2000 and 10^4. | At Task 8 a 10^5 process with only the one index Q1 uses took 336 s and peaked at 5.4 GB in protoST (the budget is about 5 GB), and a run needs ten per size ([Q1-Q4](#q1-q4-queries-indexed-against-a-forced-scan)). Since the atom weight work (Tasks 11 and 12) one run at 10^5 is feasible: at Task 10 both implementations' index and scan units together took 6 minutes and verified ([the final comparison](#the-final-comparison-plan-task-10)); five interleaved runs would add about half an hour to Q1. | The default largest size is 10^4; `QUERY_Q1_SIZES` adds 10^5, measured once at Task 10. |
| Deferred | No query result cache, and so no `extractor_generation` (the registration generation that keys it); no `GroupBy`, `Agg`, `Join`, `Unnest` (`select_many`) or `ValuesScan`; no computed values, `startswith` / `endswith` or field-to-field comparisons; no collection `rebuilt` (misfiled format-3 repair) (ruling IQ3, spec 3.2). | Each is either not portable today or not an optimisation; a block condition covers computed values meanwhile. | Programs that need them wait, or use a block. |

*Retired (phase 4, Task 21; P4-100):* "The purity and root-held probes are resumable notifications" (Task 13,
P4-73, with the loud interception of P4-74). The extractor purity scope and the root-held flag are now
`ScopedValue` bindings (protoST 0.19.0), read without a signal, as rc6 keeps them in a `ContextVar` and a
thread-local that no `except` clause sees: an application's `on: Exception do:` around a read, a mutation, an
index build or a query sees nothing of them, and the safe idiom `[:e | e isResumable ifTrue: [e pass]. ...]`
is not needed.

*Retired (phase 4, Task 15; P4-83):* "`PBCollectionScan on:` records `#whole` when it is built". It now records
nothing, as rc6's `CollectionScanPlan`: its window, `exactRows`, `do:` and `explain` record what they read, and a
`PBDictionary` window records the range of keys it reveals (R68).

*Retired (phase 4, Task 21; P4-100):* "`PBInterceptionError` has no `proto_db` counterpart". The class is gone
with the probes it reported.

*Retired (phase 4, Task 13):* the note "Worth knowing: an extractor runs in the caller, in the mutator
that changes the collection, and never inside a commit". It is no difference from `proto_db` any more:
rc6 runs extractors in the caller too, in the mutator and in the commit's preparation (R24), refuses a
transaction read from inside one (R27, `PBUserError`) and an extractor reached with the space root held
(P-C, `PBUnexpectedError`), as protoBaseST now does
([queries.md](queries.md#extractors-and-their-purity-contract)). *Retired earlier (phase 4, Task 8):*
the merge of a blind write, which ran extractors inside the commit and failed only that commit on their
exception (ruling IQ1; plan call IP2); rc6 retired it (R11).

## Errors and messages

- The error classes mirror `proto_db/errors.py` with `PB` for `Proto`. `proto_db`'s extra classes
  that a prototype of this size never raises (`StalePager`, `NotAuthorized`, `BacklogFull`,
  `WriteRefused`) are omitted; `PBMisfiledError` exists (indexed queries, 0.3.0). `PBDBError` has no `code` API yet. `PBReferenceError`
  exists.
- Error texts quote names as Python's `repr` does (`PBCodec repr:`). One known imperfection:
  `repr:` leaves non-printable code points at or above U+0100 unescaped, where Python escapes
  them. It affects error text only.
- `PBTimeoutError` is not protoST's `TimeoutError`.
- The expression text form (`PBExpressionText`, phase 2 Task 9b) keeps `proto_db`'s texts and columns, compared
  whole by the expression text vectors. Three texts name a Smalltalk class where `proto_db` names a Python
  type: "An expression text is a str, not <class>" (`parse:` of a non-String), "an expression holds no atoms,
  not a <class>" (`PBInvariant nameOf:`; `PBObject` where Python says `DBObject`), and a `'const'` node whose
  value is not canonical, refused with `PBCodec canonical:`'s text where `proto_db` says "Unsupported value
  type: <type>". A tree's other values are quoted with `PBCodec`'s Python repr (the imperfection above applies
  to a String inside a refused tree; the parser's own texts escape as Python does, through
  `PBUnicodeClasses isPrintable:`). `proto_db`'s own answers on non-ASCII text depend on the Unicode version of the Python running
  it (rc6 requires Python >= 3.12 and lists 3.12, 3.13 and 3.14: Unicode 15.0, 15.1 and
  16.0); protoBaseST pins Unicode 16.0.0, the
  version of the Python 3.14.6 the vectors were recorded with (decision P2-20).
- Decimal arithmetic (`PBDecimalMath`, phase 3 Task 6, decision P3-1) answers and traps as Python's `decimal`
  does in rc6's contexts, checked by the Decimal vectors, with two differences (decision P3-10). A trap is
  `PBDecimalTrap`, an `Error` that is not a `PBDBError`, as Python's is the `decimal` module's own exception.
  (a) Its operands are finite `Decimal`s and Integers: an infinity, a NaN or a Float is `PBValidationError`,
  where Python's context would compute with the special values. rc6's evaluator refuses them before any
  context sees them, so no answer of the semantic layer differs. So is a `Decimal` Python cannot construct:
  an exponent below libmpdec's `MIN_ETINY` (-1999999999999999997 on 64 bits) or an adjusted exponent above
  `MAX_EMAX` (999999999999999999), zeros included (`PBDecimalMath minEtiny`, `maxEmax`). `Decimal(text)` is
  InvalidOperation for them in the rc6 venv, so rc6 never holds one; protoST's `Decimal` parses them, and
  computing with one would answer where Python could not even start.
  (b) An exact sum or difference whose aligned coefficient would have more than
  `PBDecimalMath exactDigitsBound` (2,000,000) digits is `PBNotSupportedError`, never attempted; rc6 answers it
  (up to about 10^8 digits, where memory runs out). This answer of the semantic layer does differ, and one
  stored value reaches it: rc6's `sum` folds from the int 0, so a `sum` over a single stored `1E+2000000`, or
  `amount + 1` on it, is refused here while rc6 answers in about 2 ms. Aligning builds 10^gap, and protoCore
  multiplies large Integers schoolbook-style, so the cost grows with the square of the gap (5.0 s at
  2,000,000 digits); the bound is where a sum stops finishing within a few seconds.
- Key specs and the extractor registry (`PBKeySpec`) speak protoST's nouns where `proto_db`'s
  messages speak Python's: "String" for str, "nil" for None, "a block" for a function, "PBKeySpec
  element takes no argument" for "KeySpec.element() takes no argument". The text for an
  unregistered extractor names protoBaseST's remedy, "call PBKeySpec registerExtractor: 'x' block:
  aBlock version: aStringOrNil", where `proto_db` says `register_extractor('x', fn)`. A path or
  extractor name holding a lone surrogate is refused with the codec's own text (`PBCodec`, "a String
  holding the lone surrogate U+... cannot be stored"), not with `check_text`'s sentence.
- Terms and expressions (`PBTerm`, `PBExpression compile:`) keep `proto_db`'s sentences and positions
  (counted from 0) with protoST's names: "PBAnd operands must be PBExpression instances ... use
  PBExpression compile: for the list syntax", an `in` operand "needs a list, tuple or set of values
  (an Array, an OrderedCollection, a PBFrozenList, a PBTuple or a Set)". The list of operators in
  "Unknown operator" is `proto_db`'s, `'near[]'` included. The `near[]` texts (`PBNearQuery`, the
  mapping form, the 0.1 list form, `PBFilter`, `normalize:`) are `proto_db`'s word for word, its
  Python nouns included ("k must be an int >= 1", "or None"), as the reference promises; the value
  they quote is protoST's (`PBKeySpec _repr:`: `true`, `#(1 2)`), except the keys of a refused
  mapping, which are listed as Python's `str` renders them (`'None'`, `'1e+16'`, `"b'\x01'"`,
  `"(1, 't')"`), so that text is `proto_db`'s whole. Where `proto_db` fails with one of Python's
  own errors, the text is CPython's (DV7, row "Python's own errors" above).
- Atom envelopes (`PBAtomEnvelope decode:`, formats 2 to 8) are refused in `proto_db`'s order: the
  key set (`p` allowed only when the type expected may be parented), the type, the oid, the state,
  then the parents (`atom.py` `_load`), so a record bad in two places reports the same first fault.
  One difference in order: `proto_db` checks the class's required fields between the state and the
  parents; protoBaseST checks them when the record is loaded into its class, after the parents. The
  texts carry the prefix `PBAtomEnvelope:`. A key set `proto_db` refuses with "Malformed atom payload
  at <pointer>" is, here, "the payload has the keys <keys>, not exactly t, oid and s, or t, oid, s and
  p (p only for a type that may be parented)", the same text for a `p` on a type that may not carry
  it. The parents texts are `_decode_parents`'s: "Malformed parents in the atom at <pointer>: a
  non-empty tuple is required", "Malformed parent in the atom at <pointer>: a parent is a DBObject
  reference or a registry name (a non-empty str), not <description>" with `_describe_parent`'s
  description ("an atom of type 'proto_db.collections.List'", "an empty str", "a int", "a FrozenList"),
  and "... <parent> appears more than once", where a duplicated name is quoted as Python's `repr`
  and a duplicated reference by its protoST `printString` (`proto_db` prints the atom's `repr`).
  "the atom at <pointer>" is "the payload" when the decoder is not given the record's pointer. Test:
  `tests/unit/envelope_parents.st`.

- The data-default refusal (`PBDefinition data:`, `registry.py:533-535`) names the atom found as
  Python's `type(found).__name__` does only in part. An opaque atom is `Opaque[<type name>]`, as
  `core/atom.py:1465` names its stand-in class, and a `PBObject` is `DBObject`. For a registered
  application class protoBaseST answers the last segment of its type name (`acme.Partner` gives
  `Partner`), which is Python's class name only when the type name ends with it; Python names the
  application's own Python class, which protoBaseST cannot know. A `PBUnresolvedRef` (a reference decoded
  without a resolver) is named by the last segment of its class name; Python would have resolved the
  reference to an atom of its class. Not verified against rc6 for either case.
- The registry roots' refusals (`PBRegistryRoots`, `PBModuleList >> entries`, `PBRegistryCatalog >> at:`,
  `registry.py:1034-1129`) name the type of a stored value as Python's `type(value).__name__` does. The names
  compared with rc6's texts in `tests/unit/registry_roots.st` are `NoneType`, `str`, `int`, `FrozenList`,
  `FrozenDict`, `DBObject`, `ModuleList` and `Catalog`; `bool`, `float`, `tuple`, `bytes`, `Decimal`,
  `datetime`, `_Missing`, `_Unknown` and `_NoValue` were read from rc6 but are not compared in a test. An
  atom is named as the data-default refusal names it (above), and a value of any other class by its
  protoST class name. Not verified for those.

## Performance

The prototype need not be fast, and it is not. This is where the figures are recorded,
with how they were measured; the documents that quote one (the tutorial's cluster chapters) link
here.

The single-process figures below ([AVL operations](#avl-operations),
[Commits per second](#commits-per-second)) were measured 2026-11-13 on the same machine, at a load
average of about 9 to 14 (other work was running), so they are indicative only; instruction counts hold better than wall
time on a busy machine. The binary is protoST 0.10.0 built at `build_rel0100` (protoST with S37 to
S40 merged), the same binary for every column, against `proto_db` `v2.0.0rc2` on Python 3.14.6.
Re-run the scripts on your binary before quoting any figure. No claim of speed is made.

An earlier table (2026-11-12, `RUNS=3`, a pre-release protoST build, load about 3.5) gave
`check:` at 52x / 54x. It is superseded by the figures below: every re-measurement on later
protoST builds gave about half that ratio; which protoST change caused it was not isolated.

### AVL operations

`bench/run_avl.sh` (`RUNS=5`), ratio of the minimum time to `proto_db`'s minimum; "before" is
protoBaseST at `7ef11d7`, "after" at `36f2579` (the commit work below changed the commit path
only):

| Operation | before | after |
|---|---|---|
| `posAppend` | 21x | 24x |
| `keyPut`, new key / replacing a key | 12x / 18x | 13x / 22x |
| `posAt` / `keyAt` | 19x / 14x | 17x / 14x |
| `check:` of a positional / of a keyed tree | 22x / 31x | 22x / 30x |

So the AVL structures are roughly 12 to 31 times slower. The before/after differences are within
the noise of this load (the medians moved the other way for several rows); the remaining cost is
protoST's interpreter and node building, not the format.

### Commits per second

`bench/run_tx.sh` (`RUNS=5`, interleaved, `TX_SCALE=1`). Segments on ZFS (`sync=standard`),
`fsync` durability on both sides. "Before" is protoBaseST at `7ef11d7`; "after" is `36f2579`,
after the commit performance work (decisions R23 to R29: each value made canonical once, the new
root checked by its bytes, an atom cache bounded in entries and bytes, batched oids, codec fast
paths) and its first review fixes (values the writer must refuse are refused again at save). The
bytes written are the same (`tests/unit/bytes_pinned.st`). Commits per second from the minimum /
median wall time:

| Profile | `proto_db` | before | after | after / `proto_db` |
|---|---|---|---|---|
| tiny (one key) | 152 / 130 | 18.3 / 16.4 | 31.9 / 29.3 | 0.21x |
| small-record (3 fields of a record) | 148 / 122 | 13.6 / 12.8 | 26.2 / 22.0 | 0.18x |
| batch-100 (100 keys per commit) | 55.2 / 49.5 | 2.2 / 2.0 | 3.2 / 2.6 | 0.06x |
| conc-disjoint, 1 / 2 / 4 writers (min) | 141 / 134 / 226 | 14.6 / 15.7 / 15.0 | 25.2 / 27.5 / 31.3 | 0.18x / 0.21x / 0.14x |
| conc-merge, 1 / 2 / 4 writers (min) | 145 / 128 / 207 | 10.8 / 10.4 / 10.3 | 22.3 / 22.4 / 18.7 | 0.15x / 0.18x / 0.09x |
| conc-hot, 1 / 2 / 4 writers (min) | 153 / 151 / 114 | 21.5 / 21.7 / 16.0 | 32.9 / 29.1 / 25.3 | 0.22x / 0.19x / 0.22x |

User-space instructions per committed transaction (`bench/run_tx_instr.sh`): tiny 119 M before,
53 M after, 3.6 M for `proto_db`; small-record 140 M, 61 M and 4.0 M; batch-100 1,335 M, 904 M
and 61 M. The I/O is the same on both sides (about 2.4 KB and three `fsync` per small commit), so
the remaining gap is CPU: protoST's interpreter, node building and record encoding. A batch commit
is dominated by the 100 in-memory tree inserts, which this work did not change.

**Re-measured at the end of phase 4** (Task 24, 2026-12-26, protoBaseST `aca0585`, protoST 0.19.0, `proto_db`
v2.0.0rc6 as the interop reference; the machine otherwise idle, load average 2.0 before and 2.4 after, the
desktop's own). Since phase 4 every write is a precondition checked at commit (rc6 R11 and the linked roots), and
the blind profile, which phase 1 merged, now replaces the root and is retried when overtaken, on both sides (it
was `conc-merge` above). Commits per second from the minimum / median wall time, `RUNS=5`:

| Profile | `proto_db` rc6 | protoBaseST | protoBaseST / `proto_db` | retries (`proto_db` / protoBaseST, min-max) |
|---|---|---|---|---|
| tiny | 152.0 / 147.4 | 45.3 / 44.2 | 0.30x | 0 / 0 |
| small-record | 146.6 / 142.8 | 40.1 / 39.3 | 0.27x | 0 / 0 |
| batch-100 | 66.0 / 64.4 | 5.3 / 5.1 | 0.08x | 0 / 0 |
| conc-disjoint, 1 / 2 / 4 writers (min) | 154.7 / 127.1 / 203.3 | 39.5 / 34.2 / 36.5 | 0.26x / 0.27x / 0.18x | 0 / 0 |
| conc-blind, 1 / 2 / 4 writers (min) | 155.5 / 146.8 / 133.2 | 48.7 / 44.4 / 38.2 | 0.31x / 0.30x / 0.29x | 0, 10-51, 55-110 / 0, 16-55, 43-80 |
| conc-hot, 1 / 2 / 4 writers (min) | 157.1 / 144.7 / 130.4 | 43.4 / 41.7 / 32.8 | 0.28x / 0.29x / 0.25x | 0, 19-54, 41-72 / 0, 14-40, 63-106 |

Every run verified its count and checksum after reopening the space, on both sides. The run of Task 24 first
found the bench broken: its `proto_db` side still passed rc4's `replace=True`, which rc6 removed; it is fixed and
guarded by `tests/interop/bench_py_tx_workload.sh`. No speed claim follows from the table, in either direction:
these figures are a transaction loop on one machine, and no published `proto_db` figure measures the
precondition model either (rc6 `docs/source/performance.rst`: "No figure on this page measures the precondition
concurrency model"; whether the model makes a figure better or worse is, there too, not measured). The ratios are higher than the phase-1 "after"
column, but the two tables differ in protoST (0.19.0 against 0.12), in the reference (`proto_db` rc6 against
rc4) and in the commit rules, so the difference is not attributed to any one of them.

The cost of the ScopedValue scopes (P4-100), re-measured in the same idle window (P4-75's quiet re-measure):
`perf stat -r 3` over one `bench/tx_workload.st` run per repetition, the P4-74 tree against this one, interleaved
(this, P4-74, this, P4-74): cycles 166.0 G and 160.2 G against 163.0 G and 165.1 G, -0.6 % on the means; user
instructions 125.8 G and 124.6 G against 124.9 G and 126.3 G, -0.3 %: the transaction workload does not separate
the two. The micro-benchmark of Task 21 (200 000 guarded root reads, then 200 000 extractor calls, on one
transaction; three interleaved pairs, the wall time agreeing with the per-call figures) measured 81.8, 78.9 and
80.7 µs per read against 97.4, 100.2 and 99.3 for the P4-74 tree (-19 %), and 73.4, 74.4 and 72.4 µs per extractor
call against 94.8, 93.5 and 93.8 (-22 %). That a guarded read costs about 80 µs at all is a property of the read
path, not of the scope, and is not analysed here.

### Cluster mode: commits per second

`bench/run_cluster.sh` (`RUNS=5`, interleaved, `CLUSTER_SCALE=1`: 120 transactions per run, split
evenly over the members). **Indicative only.** Measured 2026-11-16 on an AMD Ryzen 5 5500U (6
cores, 12 threads, Linux 7.0.0), protoST 0.12.0 (`build_rel0100`, used as built), protoBaseST at
`f5ec4b2` (cluster plan Task 29, fix round 1); the run directories on ZFS (`sync=standard`, lz4),
`fsync` durability. The machine ran nothing else heavy; the desktop's own load average was 2.9
before and 5.7 after. Each member is a protost process of its own on 127.0.0.1 with `proto_db`'s
default options (a 2000 ms lease: belief 667 ms, send reserve 167 ms). Every run self-reports:
each process counts the transactions it committed (one per `run:` that returned normally), a
verifier reads the space afterwards (in a cluster: member n0, after a read barrier, through the
cluster) and compares a checksum, and the runner refuses a run whose members' commits do not add up
to the run's total, whose verifier counts another number, or whose coordinators counted another
number of commits (`critical_commits`). All 30 runs passed. Two hand mutants were refused: a member
that left one commit uncounted (the members' sum 119, not 120) and a member that skipped one commit
(the verifier's checksum).

- **tiny**: one writer per process; each member writes its own root, one new key per transaction.
  No two transactions conflict on data, but every one needs a write permission.
- **conc-hot**: four writers (actors) per process, every writer of every member incrementing one
  key of one shared root: read-modify-write, conflicts retried by `run:`.

Commits per second from the minimum / median wall time (the first process's start to the last
one's end). Per commit, the medians of the runs, in milliseconds: *save*, the root-independent work
(the commit's atoms saved before the permission is asked, design spec 7.2), timed inside one
message of the space's round runner; *build*, the root-dependent work under the permission
(validation, path copy, the new root saved; the merge too when this was measured, before Task 8); *replication*, from the replicate's send to the
commit settled (the acceptors' synced appends and the acknowledgements). Step 4 of the commit path,
the one sync of the shared segment before the replicate, is in no column:

| Profile | Mode | Commits/s | Retries (min-max) | Save | Build | Replication | Reserve refusals (5 runs) |
|---|---|---|---|---|---|---|---|
| tiny | standalone | 46.3 / 44.8 | 0 | | | | |
| tiny | 1 member | 27.8 / 25.7 | 0 | 7.3 | 7.4 | 9.3 | 0 |
| tiny | 3 members | 25.9 / 23.5 | 0-2 | 6.3 | 18.0 | 11.8 | 2 |
| conc-hot | standalone | 51.3 / 46.4 | 86-106 | | | | |
| conc-hot | 1 member | 29.9 / 26.2 | 128-238 | 5.3 | 8.8 | 9.6 | 1 |
| conc-hot | 3 members | 17.1 / 14.8 | 392-446 | 9.4 | 11.5 | 12.7 | 51 |

Each column is the mean, over the committed transactions, of that stage's duration on the member
that committed it. The replication stage spans actor messages and includes their waits; it charges
every commit of a round the round's whole send-to-settle time. The columns do not add up to a
commit's latency: the wait for a permission, the queueing, and the segment sync of step 4 are in no
column. End-to-end latency was not measured.

What the figures say, and what they do not:

- **A cluster costs throughput; it buys survival of a member's failure.** Three members commit
  0.56 times as many tiny transactions per second as one standalone process, and 0.33 times as
  many hot ones. A one-member cluster already pays most of it (0.60 on tiny). The design's
  expectation, not measured separately, is that the acceptor log's synced appends and the round's
  actor messages come on top of the same segment `fsync`.
- **Adding members does not add throughput.** One permission at a time across the cluster
  (DEPTH 0): three members on disjoint roots reach 0.93 times the commits of one member, and on
  one hot key 0.57 times.
- **The build under the permission is the cluster's critical section** (spec 7.2). At three
  members it is 11 to 18 ms per commit, against 7.4 to 8.8 ms at one. Why the tiny build more
  than doubles is **not established**; the likely cause, unmeasured, is that a member builds on
  roots other members wrote, whose records are not in its atom cache and are decoded from the
  segment.
- **Hot keys hurt more in a cluster.** Retries rise from 86-106 (standalone) to 392-446 per 120
  commits at three members, and 51 rounds in 600 commits were refused by the send reserve
  (retryable conflicts, nothing sent, retried by `run:`; two such refusals also occurred on tiny,
  which is what its 0-2 retries are). A reserve refusal is a round that reached the send with
  less than `sendReserve` plus its longest build left on its permission. Why permissions ran that
  short under contention was not measured.
- The figures vary between runs of the whole benchmark: an earlier run with the benchmark files of `3f5aa19` (the
  same workload, before the members counted their own commits) gave 44.3, 26.3 and 23.8 commits/s on
  tiny and 50.2, 26.0 and 14.9 on conc-hot. Read differences of 10 % as noise.
- **No `proto_db` figure is shown**: `proto_db`'s cluster was not run on this workload shape, so
  no ratio to it is claimed. Memory was not measured.

**Re-measured at the end of phase 4** (Task 24, 2026-12-26, protoBaseST `aca0585`, protoST 0.19.0, the same
machine otherwise idle, load average 1.3 before and 2.7 after; every one of the 30 runs verified, the members'
commits, the verifier's count and `critical_commits` all 120). Medians in microseconds; *permits* is the permit
requests sent to another member per commit:

| Profile | Mode | Commits/s | Retries (min-max) | Save | Build | Replication | Permits | Reserve refusals (5 runs) |
|---|---|---|---|---|---|---|---|---|
| tiny | standalone | 44.5 / 43.0 | 0 | | | | | |
| tiny | 1 member | 30.6 / 30.4 | 0 | 7297 | 4278 | 7198 | 0.00 | 0 |
| tiny | 3 members | 25.3 / 24.1 | 0 | 7464 | 20482 | 10415 | 0.67 | 0 |
| conc-hot | standalone | 48.1 / 47.4 | 60-74 | | | | | |
| conc-hot | 1 member | 24.5 / 21.5 | 188-232 | 12274 | 4728 | 8252 | 0.00 | 1 |
| conc-hot | 3 members | 13.6 / 12.1 | 394-484 | 25596 | 6306 | 10963 | 0.52 | 94 |

The build no longer merges (Task 8). The conc-hot save is two to three times its earlier figure and the 3-member
conc-hot run met 94 reserve refusals against 51; why is not measured. The shape of the earlier findings holds (three members commit about 0.57 times the tiny transactions of
one standalone process and 0.28 times the hot ones; the three-member tiny build is again several times the
one-member one, still unexplained). As above, no `proto_db` figure is shown and no claim is made.

### Queries and indexes

0.3.0 (spec section 7.3, `bench/run_query.sh`, `bench/run_atom_weight.sh`). The headline is
[the final comparison](#the-final-comparison-plan-task-10) of plan Task 10, every workload on one
quiet machine from one clean commit; the sections after it are the runs of the tasks that built
each part (Q1-Q4 at Task 8, Q5 at Task 9, M1 at Task 4a, M3 at Task 4b, P1-P3 at Task 7, M2 at
Task 3, the atom weight at Tasks 11 and 12), kept as dated history.

#### The final comparison (plan Task 10)

**The headline figures for 0.3.0.** Every workload of spec 7.3, run once more on one quiet
machine from one committed, clean tree, one workload after another. The sections after this one
are the earlier runs of plan Tasks 3 to 12, kept as dated history; where they differ, this run
holds.

- **Date and machine**: 2026-11-20, 05:37 to 07:24 UTC; AMD Ryzen 5 5500U (6 cores, 12 threads),
  62 GB, Linux 7.0.0-43, DEV12. No other benchmark or build ran (the desktop only); the 1-minute
  load average was checked below 3 before each workload.
- **Commits**: protoBaseST `0fbed55`, clean (`git status` of `src` and `bench` empty; every
  provenance line reads `protoBaseST 0fbed55; protoST 0.12.0`, none "modified"); `proto_db`
  v2.0.0rc4 (`8e6127f`) in the interop venv, CPython 3.14.0.
- **Binaries**: the `pinned-360` release builds, protoST 0.12.0 (`b7e206a`) at
  `worktrees/pinned-360/protoST/build_release/protost` on protoCore 3.6.0 (`799d7615`); `ldd`
  resolves `libprotoCore.so.5` to `worktrees/pinned-360/protoCore/build_release/libprotoCore.so.5`.
- **Protocol** (unchanged from the earlier runs): `RUNS=5 bench/run_query.sh <workload>` for each
  of M1 M2 M3 P1 P2 P3 Q1 Q2 Q3 Q4 Q5, then `bench/run_atom_weight.sh`; default sizes; one
  process per unit, five rounds interleaved with `proto_db`; heap budget
  `PROTOCORE_HEAP_LIMIT_CELLS=80000000` (cluster members 32000000). Every workload printed
  `verified`: all ten runs of every unit reported `proto_db`'s first run's work (rows, queries,
  plan, checksum, and for P2 and P3 the model costs). Nothing is asserted about time; differences
  under about 15 % are noise.

| Workload | load before | load after | wall time |
|---|---|---|---|
| M1 | 2.32 | 2.18 | 6 min |
| M2 | 2.18 | 2.73 | 24 min |
| M3 | 2.73 | 2.82 | 13 min |
| P1 | 2.82 | 2.55 | 4 min |
| P2 | 2.55 | 1.61 | 9 min |
| P3 | 1.61 | 1.60 | 1 min |
| Q1 | 1.60 | 1.84 | 3 min |
| Q2 | 1.84 | 1.83 | 6 min |
| Q3 | 1.83 | 3.18 | 4 min |
| Q4 | 2.18 | 2.24 | 2 min |
| Q5 | 2.24 | 2.13 | 17 min |
| atom weight | 2.13 | 2.13 | 17 min |

Times are microseconds for the whole unit, minimum / median of five; the ratio is protoBaseST's
minimum over `proto_db`'s; peak RSS is the largest over a unit's runs. protoBaseST's peak RSS is
the heap budget being used, not the live set: protoCore keeps memory until it needs it. The units
are those of the sections below (M1 and M3: 200 and 120 commits on 600 records; M2: the build and
the fold of n elements; P1: 200 plans; P2: five executions per forced plan; Q1-Q4: 20 queries;
Q5: every page of 50, or 20 counts). M3's `-c3` units are the three-member cluster, which has no
`proto_db` run.

| Workload | size | plan | `proto_db` µs min / median | protoBaseST µs min / median | ratio (min) | peak RSS MB `proto_db` / protoBaseST |
|---|---|---|---|---|---|---|
| M1 | 600 | idx0 | 1361419 / 1389430 | 4760302 / 4795291 | 3.5x | 29 / 1368 |
| M1 | 600 | idx1 | 1752649 / 1758518 | 13782804 / 13906999 | 7.9x | 35 / 5090 |
| M1 | 600 | idx3 | 2534663 / 2542191 | 31722795 / 32289038 | 12.5x | 47 / 5114 |
| M2 | 100 | build | 2479 / 2509 | 39912 / 41045 | 16.1x | 25 / 113 |
| M2 | 100 | fold | 6525 / 6751 | 46614 / 48189 | 7.1x | 25 / 113 |
| M2 | 1000 | build | 23459 / 23747 | 463499 / 475349 | 19.8x | 26 / 328 |
| M2 | 1000 | fold | 83882 / 86473 | 689131 / 697204 | 8.2x | 26 / 312 |
| M2 | 10000 | build | 266201 / 275133 | 5612292 / 5672401 | 21.1x | 40 / 2942 |
| M2 | 10000 | fold | 1052880 / 1075352 | 9908198 / 9989066 | 9.4x | 37 / 2938 |
| M2 | 100000 | build | 3335620 / 3348963 | 63844880 / 64245469 | 19.1x | 173 / 5282 |
| M2 | 100000 | fold | 13772465 / 14023286 | 129458655 / 130095804 | 9.4x | 145 / 5276 |
| M3 | 600 | idx0 | 854501 / 874127 | 3091701 / 3128468 | 3.6x | 28 / 1072 |
| M3 | 600 | idx1 | 1082173 / 1096577 | 8485569 / 8491757 | 7.8x | 33 / 3628 |
| M3 | 600 | idx3 | 1480988 / 1541217 | 20030802 / 20349629 | 13.5x | 41 / 5126 |
| M3 | 600 | idx0-c3 | - | 6166511 / 6219983 | - | - / 1426 (largest member) |
| M3 | 600 | idx1-c3 | - | 14944095 / 15158879 | - | - / 2073 (largest member) |
| M3 | 600 | idx3-c3 | - | 42853972 / 47126251 | - | - / 2083 (largest member) |
| P1 | 1 | idx0 | 7467 / 7615 | 135510 / 138534 | 18.1x | 26 / 489 |
| P1 | 1 | idx2 | 15005 / 15197 | 332864 / 350358 | 22.2x | 27 / 944 |
| P1 | 1 | idx8 | 17628 / 18427 | 438140 / 453995 | 24.9x | 32 / 2182 |
| P1 | 8 | idx0 | 20601 / 21533 | 466262 / 481526 | 22.6x | 26 / 729 |
| P1 | 8 | idx2 | 50478 / 52914 | 895232 / 919840 | 17.7x | 28 / 1249 |
| P1 | 8 | idx8 | 127856 / 130143 | 1897269 / 1942618 | 14.8x | 33 / 2722 |
| P1 | 32 | idx0 | 58070 / 58980 | 1707790 / 1718854 | 29.4x | 29 / 1526 |
| P1 | 32 | idx2 | 248709 / 261183 | 3236054 / 3267989 | 13.0x | 31 / 2398 |
| P1 | 32 | idx8 | 825239 / 843934 | 7683493 / 7766873 | 9.3x | 35 / 4924 |
| P2 | 2000 | r0001-index | 69 / 72 | 1408 / 1423 | 20.4x | 33 / 1764 |
| P2 | 2000 | r0001-scan | 24403 / 26659 | 503909 / 522335 | 20.6x | 33 / 1932 |
| P2 | 2000 | r0010-index | 220 / 232 | 5339 / 7922 | 24.3x | 33 / 1768 |
| P2 | 2000 | r0010-scan | 25558 / 26195 | 506797 / 519046 | 19.8x | 33 / 1932 |
| P2 | 2000 | r0100-index | 1687 / 1712 | 58269 / 59033 | 34.5x | 33 / 1796 |
| P2 | 2000 | r0100-scan | 24599 / 26170 | 483620 / 507511 | 19.7x | 33 / 1933 |
| P2 | 2000 | r0500-index | 8312 / 8675 | 281191 / 286937 | 33.8x | 33 / 1860 |
| P2 | 2000 | r0500-scan | 25144 / 25722 | 492224 / 537609 | 19.6x | 33 / 1929 |
| P2 | 2000 | r0900-index | 14915 / 15364 | 522426 / 529533 | 35.0x | 33 / 1933 |
| P2 | 2000 | r0900-scan | 25569 / 26178 | 524057 / 527785 | 20.5x | 33 / 1945 |
| P2 | 2000 | r0990-index | 16223 / 17025 | 569247 / 577303 | 35.1x | 33 / 1960 |
| P2 | 2000 | r0990-scan | 25660 / 26001 | 517984 / 529938 | 20.2x | 33 / 1936 |
| P2 | 2000 | r1000-index | 16627 / 16978 | 564385 / 577525 | 33.9x | 33 / 1956 |
| P2 | 2000 | r1000-scan | 26201 / 26518 | 523437 / 533829 | 20.0x | 33 / 1936 |
| P2 | 2000 | ne-few-index | 3243 / 3296 | 94251 / 95608 | 29.1x | 33 / 1800 |
| P2 | 2000 | ne-few-scan | 25771 / 26114 | 449805 / 461988 | 17.5x | 33 / 1916 |
| P2 | 2000 | ne-many-index | 19380 / 20278 | 357185 / 364190 | 18.4x | 33 / 1892 |
| P2 | 2000 | ne-many-scan | 24666 / 25443 | 458427 / 466040 | 18.6x | 33 / 1909 |
| P3 | 2000 | intersect | 10302 / 10685 | 59400 / 60666 | 5.8x | 29 / 1584 |
| P3 | 2000 | filter | 2804 / 2882 | 54216 / 55097 | 19.3x | 29 / 1571 |
| Q1 | 100 | index | 1729 / 1774 | 13202 / 14582 | 7.6x | 25 / 133 |
| Q1 | 100 | scan | 5938 / 6077 | 78773 / 81026 | 13.3x | 25 / 136 |
| Q1 | 1000 | index | 1949 / 2018 | 15807 / 17640 | 8.1x | 26 / 488 |
| Q1 | 1000 | scan | 51928 / 52279 | 815972 / 827975 | 15.7x | 25 / 544 |
| Q1 | 10000 | index | 2072 / 2126 | 17009 / 19128 | 8.2x | 39 / 4780 |
| Q1 | 10000 | scan | 513312 / 525933 | 9653716 / 9916435 | 18.8x | 29 / 5063 |
| Q2 | 2000 | in1-index | 2317 / 2345 | 23533 / 25039 | 10.2x | 32 / 1768 |
| Q2 | 2000 | in1-scan | 118240 / 120928 | 1751588 / 1768493 | 14.8x | 26 / 1065 |
| Q2 | 2000 | in10-index | 4566 / 4633 | 77740 / 82060 | 17.0x | 31 / 1788 |
| Q2 | 2000 | in10-scan | 272352 / 275811 | 2398401 / 2442435 | 8.8x | 26 / 1073 |
| Q2 | 2000 | in100-index | 24865 / 25948 | 576064 / 577847 | 23.2x | 31 / 1964 |
| Q2 | 2000 | in100-scan | 1394862 / 1438012 | 6804113 / 6877480 | 4.9x | 26 / 1133 |
| Q2 | 2000 | r0001-index | 2346 / 2369 | 22042 / 24124 | 9.4x | 31 / 1764 |
| Q2 | 2000 | r0001-scan | 122873 / 128973 | 2086058 / 2107700 | 17.0x | 26 / 1157 |
| Q2 | 2000 | r0010-index | 3026 / 3066 | 40250 / 41839 | 13.3x | 31 / 1780 |
| Q2 | 2000 | r0010-scan | 126039 / 128473 | 2080236 / 2093710 | 16.5x | 26 / 1161 |
| Q2 | 2000 | r0100-index | 8832 / 9238 | 187780 / 197136 | 21.3x | 31 / 1820 |
| Q2 | 2000 | r0100-scan | 122676 / 125527 | 2102076 / 2124809 | 17.1x | 26 / 1165 |
| Q2 | 2000 | r0500-index | 36048 / 38196 | 831151 / 855426 | 23.1x | 32 / 2045 |
| Q2 | 2000 | r0500-scan | 123605 / 126814 | 2096585 / 2126679 | 17.0x | 26 / 1197 |
| Q3 | 2000 | and-index | 3879 / 3935 | 39644 / 40170 | 10.2x | 32 / 1772 |
| Q3 | 2000 | and-scan | 128047 / 129326 | 2362938 / 2398895 | 18.5x | 25 / 1117 |
| Q3 | 2000 | or2-index | 51645 / 54558 | 353553 / 364397 | 6.8x | 31 / 1928 |
| Q3 | 2000 | or2-scan | 229365 / 236688 | 3310989 / 3321893 | 14.4x | 26 / 1570 |
| Q3 | 2000 | ormix-index | 233970 / 238591 | 3281410 / 3361715 | 14.0x | 31 / 2817 |
| Q3 | 2000 | ormix-scan | 231262 / 233746 | 3193386 / 3211591 | 13.8x | 26 / 1561 |
| Q3 | 2000 | not-index | 137646 / 138575 | 1838130 / 1881847 | 13.4x | 32 / 2361 |
| Q3 | 2000 | not-scan | 134358 / 136171 | 1747321 / 1803522 | 13.0x | 26 / 1105 |
| Q4 | 2000 | all-index | 2056 / 2090 | 16138 / 17070 | 7.8x | 31 / 1764 |
| Q4 | 2000 | all-scan | 84025 / 90272 | 2602089 / 2652995 | 31.0x | 26 / 1178 |
| Q4 | 2000 | sel-index | 4153 / 4333 | 42767 / 44532 | 10.3x | 31 / 1773 |
| Q4 | 2000 | sel-scan | 103118 / 107250 | 1696583 / 1725388 | 16.5x | 26 / 1045 |
| Q4 | 2000 | unsel-index | 30332 / 32074 | 892045 / 903837 | 29.4x | 32 / 1952 |
| Q4 | 2000 | unsel-scan | 123607 / 125280 | 2217912 / 2252461 | 17.9x | 26 / 1189 |
| Q5 | 2000 | page-rank | 5198 / 5398 | 76170 / 77834 | 14.7x | 31 / 1784 |
| Q5 | 2000 | page-mat | 5176 / 5493 | 144722 / 151420 | 28.0x | 26 / 589 |
| Q5 | 2000 | page-skip | 52839 / 53496 | 1401843 / 1412060 | 26.5x | 32 / 2289 |
| Q5 | 2000 | count-index | 1988 / 2046 | 32662 / 35970 | 16.4x | 31 / 3628 |
| Q5 | 2000 | count-scan | 115372 / 121872 | 2084085 / 2160619 | 18.1x | 26 / 1690 |
| Q5 | 10000 | page-rank | 24399 / 24788 | 321440 / 326633 | 13.2x | 59 / 5099 |
| Q5 | 10000 | page-mat | 30883 / 32100 | 866604 / 883393 | 28.1x | 32 / 2915 |
| Q5 | 10000 | page-skip | 1416701 / 1464857 | 29488169 / 29523500 | 20.8x | 59 / 5099 |
| Q5 | 10000 | count-index | 1988 / 2032 | 44563 / 46973 | 22.4x | 59 / 5113 |
| Q5 | 10000 | count-scan | 571553 / 587083 | 8776353 / 8891148 | 15.4x | 29 / 5087 |

**Atom weight** (`bench/run_atom_weight.sh`, `src` at `0fbed55` clean, n = 10^5 kept, 200
allocated, empty run's interquartile range 1.77 cells per object), cells per object: retained
(median) / allocated. `tuple2` 13.2 / 54.9; `tupletrusted` 9.4 / 30.9; `atomshell` 3.0 / 12.0;
`nodeshell` 13.4 / 51.9; `nodeown` 33.6 / 136.4; `nodeoid` 15.4 / 82.2; `build` 41.7 / 110.5;
`oiddraw` 1.2 / 30.8; `loaded` 48.3 / 1397.5; `loadedcache` 51.6 / 307.1. The retained figures
equal stage 2's "after" ([below](#atom-weight-stage-2-shaped-atoms-keep-only-their-slots)) within
their interquartile ranges; the allocations differ from it by 0.5 to 15 cells per object (up 2.4
for `nodeown` and 14.7 for `loaded`, down 7.2 for `loadedcache`), not analysed.

**Q1 at 10^5, one run** (`QUERY_Q1_SIZES=100000 RUNS=1 bench/run_query.sh Q1`, right after,
07:24 to 07:31 UTC, load 1.66 before and 2.87 after, same commit and binaries, `verified`): the
20 lookups by index took 2.0 ms in `proto_db` and 40.4 ms in protoBaseST (20.2x); the 20 scans
5.48 s and 105.4 s (19.2x); peak RSS 166 / 5220 MB (index) and 71 / 5100 MB (scan). A single run
is not a minimum of five, and it did not run in the five-round interleaving.

What it shows.

- **protoBaseST is 3.5 to 35 times slower than `proto_db`**, minimum against minimum, on every
  unit: commits 3.5x to 13.5x (M1, M3), index builds 7x to 21x (M2), planning 9x to 29x (P1),
  queries 5x to 35x (P2, P3, Q1-Q5). No speed claim is made.
- **R1, whether indexed writes dominate a commit: they do, in protoBaseST.** One element per
  commit on 600 records: 42.0, 14.5 and 6.3 commits/s with 0, 1 and 3 indexes (23.8, 68.9 and
  158.6 ms per commit), against `proto_db`'s 147, 114 and 79 (6.8, 8.8 and 12.7 ms). Each index
  costs about 45 ms per commit here and 2.0 ms in `proto_db`, so index work is 65 % of an
  indexed commit's time with one index and 85 % with three (`proto_db`: 22 % and 46 %). At Task
  4a it was 55 to 58 ms per index (38, 11.9 and 5.2 commits/s); the atom weight work (Tasks 11
  and 12) cut it by about a fifth.
- **A merged blind write cost what a read-modify-write costs** (measured before Task 8, which retired the merge; M3 standalone: 38.8,
  14.1 and 6.0 commits/s, M1's within noise). In the three-member cluster: 19.5, 8.0 and 2.8
  commits/s, 2.0x, 1.8x and 2.1x slower than standalone; at Task 4b the three-index cluster
  committed 1.1 times per second, 4.4x slower than standalone. Its builds are shorter now, so
  fewer rounds are refused for lack of permission time: 119 to 151 retries per run of 120
  commits (309 to 450 at Task 4b), 30 to 35 with one index, 0 or 1 with none.
- **The bulk build is 1.2x (10^2) to 2.0x (10^5) faster than the fold** in protoBaseST, 2.6x to
  4.1x in `proto_db`. protoBaseST's build is 16x to 21x `proto_db`'s time and its fold 7x to 9x;
  at Task 3 the gap grew with n to 38x, it no longer does (10^4 build 5.6 s, fold 9.9 s, against
  10.0 s and 30.6 s at Task 3).
- **Planning costs grow with conjuncts times indexes** (P1): 0.68 ms to 38 ms per query in
  protoBaseST, 0.04 to 4.1 ms in `proto_db`.
- **The cost model against timings** (P2; both implementations computed the same model costs at
  every point). In `proto_db` the model switches early at both switch points: the forced index
  plan is still 37 % faster at `r < 2000` and 21 % at `many != 0`. In protoBaseST the range plans
  cross between 90 % and 99 % (index against scan 1.00x at 90 %, 1.10x at 99 %, 1.08x at 100 %),
  so the model, which switches between 99 % and 100 %, is late by under 10 %, within noise; on
  `many != 0` the complement is 22 % faster than the scan the model chooses, early as in
  `proto_db`. On `few != 0` the complement is 4.8x faster than the scan (`proto_db` 7.9x).
- **The intersection** (P3): 3.7x the filter plan's time in `proto_db`, so the model's claim
  holds there; 1.10x in protoBaseST (59.4 against 54.2 ms), within noise, so inconclusive at
  protoST's speed. Both planners choose the filter.
- **A point lookup by an index does not grow with the collection** (Q1): 0.66, 0.79 and 0.85 ms
  per query at 10^2, 10^3 and 10^4 records (`proto_db` 0.09 to 0.10 ms), against 3.9, 41 and
  483 ms for the scan (`proto_db` 0.30, 2.6 and 26 ms); at 10^4 the index answers 568 times
  faster than the scan. The single 10^5 run gave 2.0 ms per indexed query and 5.3 s per scan.
- **Q2-Q4, per query** (2000 records, protoBaseST; `proto_db` in parentheses): `in:` 1, 10, 100
  values 1.2, 3.9, 29 ms by index against 88, 120, 340 ms scanned (0.12, 0.23, 1.2 against 5.9,
  14, 70); ranges of 0.1 %, 1 %, 10 %, 50 % 1.1, 2.0, 9.4, 42 ms against about 104 ms (0.12, 0.15,
  0.44, 1.8 against about 6.2); AND 2.0 against 118 ms (0.19 against 6.4); the Union of two
  lookups 18 against 166 ms (2.6 against 11.5); an OR with an unindexed branch and a NOT are
  scans either way (about 160 and 90 ms; 11.6 and 6.8); an ordered index scan with `take: 5`
  0.81 ms against 130 ms for a sort of the scan (0.10 against 4.2); the selective and unselective
  sorts over a lookup 2.1 and 45 ms against 85 and 111 ms (0.21 and 1.5 against 5.2 and 6.2).
- **A page by rank costs the same at every size** (Q5): 1.9 ms per page of 50 at 2000 records and
  1.6 ms at 10^4 (`proto_db` 0.13 and 0.12). Skipping costs 35 and 147 ms per page on average, so
  reading every page by skipping costs 18x and 92x the pager's time (`proto_db` 10x and 58x).
  Materialising once costs 1.9x and 2.7x the pager by rank (`proto_db` 1.0x and 1.3x). A count by
  rank takes 1.6 and 2.2 ms against 104 and 439 ms for counting a filtered scan, 64x and 197x
  (`proto_db` 0.10 ms against 5.8 and 29 ms, 58x and 288x).
- **The Task 12 residual** (stage 2 below: steady Q1 queries about 1.5 times slower after
  `69e6888` in two of three driver pairs, possibly the load). Q1 at 10^4 by index now takes
  17,009 / 19,128 µs (minimum / median) at load 1.6 to 1.8: 8.7 % above the pre-Task-12 minimum
  (15,653 at `f95b09f`, load 3.0) and 6.7 % below the post-Task-12 one (18,236 at `69e6888`), both
  within the 15 % noise, and 0.9 % above Task 8's (16,854 at `90bad75`). So on a quiet machine
  the bench shows no Q1 index regression from Task 12; a per-row regression smaller than the
  noise is not excluded, since this run has no before side. The scan at 10^4 (9.65 s) is faster
  than every earlier run (11.1 s at Task 8; 11.5 s and 13.1 s in stage 2). Settled as noise
  unless a quiet, alternating A/B run shows otherwise.

#### Q1-Q4: queries, indexed against a forced scan

`RUNS=5 bench/run_query.sh Q1 Q2 Q3 Q4 P3`, plan Task 8, re-run after its fix round 1 on a clean,
committed tree. The runner's provenance line, unmodified:
`2026-11-19T15:38Z; protoBaseST 90bad75; protoST 0.12.0`. The run took 23 minutes; load average
2.07 before and 2.77 after, with no other heavy process, on the machine of M1 to M3 (AMD Ryzen 5
5500U, 6 cores, 12 threads, Linux 7.0.0-43, DEV12); the `pinned-360` build (protoST 0.12.0 on
protoCore 3.6.0); `proto_db` v2.0.0rc4 on CPython 3.14.0. One process per unit, five rounds
interleaved, heap budget `PROTOCORE_HEAP_LIMIT_CELLS=80000000`. The data and the units are
`bench/_query_bench.st` (`QueryUnits`) and `bench/py_query_workload.py`: records with `g` (ten
records per value), `r` (unique), `few` (four values) and `x` (ten values, never indexed). Plan
`-index` queries them with an equality index on `g` (Q1: that index only) and, for Q2-Q4, an
equality index on `few` and a range index on `r`, and the planner chooses; plan `-scan` queries the
same records without indexes. Each unit times 20 queries, each built, planned and run to an
`Array` through the query front end (`PBQuery`, `from_collection`). Every run self-reports its rows,
queries, checksum and the plan's node names; all ten runs of every unit agreed with `proto_db`'s
first (the runner printed `verified`), so both planners chose the same plan everywhere, and each
`-index` unit answered the rows of its `-scan`. Times are microseconds for the 20 queries, minimum
/ median of five; peak RSS is the largest over a unit's runs, in MB, `proto_db` / protoBaseST.
Q4's point `all` (no condition) is an addition to spec 7.3: with a condition both implementations
sort over a lookup, so `all` is the only Q4 point where the planner streams an ordered index.

| Unit | Plan chosen (`-index`) | `proto_db` index | protoBaseST index | `proto_db` scan | protoBaseST scan | Peak RSS index; scan |
|---|---|---|---|---|---|---|
| Q1, 10^2 records, `g == v` | `IndexLookup` | 1785 / 1931 | 14329 / 15158 | 6345 / 6504 | 117643 / 120145 | 25 / 148; 24 / 152 |
| Q1, 10^3 | `IndexLookup` | 2065 / 2214 | 16614 / 17862 | 55044 / 56536 | 1253409 / 1297072 | 26 / 744; 25 / 832 |
| Q1, 10^4 | `IndexLookup` | 2147 / 2204 | 16854 / 18694 | 545171 / 550601 | 11073528 / 11757011 | 39 / 5088; 29 / 5088 |
| Q2, `in:` 1 value (2000 records) | `IndexLookup` | 2555 / 2598 | 29200 / 29713 | 132556 / 135944 | 2496193 / 2644884 | 31 / 2626; 25 / 1701 |
| Q2, `in:` 10 values | `IndexLookup` | 4889 / 4983 | 87886 / 91332 | 303499 / 307919 | 3232368 / 3372979 | 31 / 2654; 25 / 1705 |
| Q2, `in:` 100 values | `IndexLookup` | 27768 / 28914 | 642911 / 655602 | 1541370 / 1650731 | 8026655 / 8254401 | 31 / 2822; 25 / 1773 |
| Q2, range 0.1 % | `IndexRange` | 2475 / 2621 | 24743 / 26337 | 132992 / 138976 | 2886970 / 2893763 | 31 / 2626; 25 / 1785 |
| Q2, range 1 % | `IndexRange` | 3177 / 3258 | 45674 / 48758 | 133402 / 144826 | 2896411 / 2908670 | 31 / 2634; 25 / 1785 |
| Q2, range 10 % | `IndexRange` | 9543 / 9600 | 213744 / 218714 | 137104 / 143286 | 2848140 / 2968641 | 31 / 2674; 25 / 1801 |
| Q2, range 50 % | `IndexRange` | 39988 / 43190 | 973328 / 991265 | 136358 / 141660 | 2896923 / 2985878 | 31 / 2910; 25 / 1837 |
| Q3, AND (`g == v & x < 5`) | `Filter <- IndexLookup` | 4103 / 4197 | 47227 / 49104 | 139702 / 147769 | 3222087 / 3323021 | 31 / 2630; 25 / 1757 |
| Q3, OR of two indexed branches | `Union` of two `IndexLookup` | 54714 / 57769 | 382118 / 386269 | 252187 / 253677 | 4693198 / 4795787 | 31 / 2786; 25 / 2406 |
| Q3, OR with an unindexed branch | `Filter <- CollectionScan` | 250269 / 260422 | 4681005 / 4757859 | 247941 / 259061 | 4583162 / 4739753 | 31 / 4091; 25 / 2398 |
| Q3, NOT (`not (few == v)`) | `Filter <- CollectionScan` | 147109 / 147684 | 2599471 / 2730049 | 150480 / 152606 | 2554866 / 2693507 | 31 / 3407; 25 / 1745 |
| Q4, `orderBy: r` `take: 5`, no condition | `Limit <- IndexOrderedScan` | 2300 / 2462 | 19977 / 20685 | 98970 / 99285 | 3442564 / 3571788 | 31 / 2626; 26 / 1806 |
| Q4, selective (`g == v`, ten rows) | `Limit <- Sort <- IndexLookup` | 4568 / 4896 | 51278 / 52218 | 115025 / 117884 | 2499579 / 2635541 | 31 / 2630; 25 / 1693 |
| Q4, unselective (`few == v`, 500 rows) | `Limit <- Sort <- IndexLookup` | 36205 / 38321 | 1136992 / 1158193 | 129762 / 137303 | 3236612 / 3262506 | 31 / 2862; 26 / 1877 |

What it shows.

- **A point lookup by an index does not grow with the collection.** In protoBaseST it takes about
  0.8 ms per query from 10^2 to 10^4 records, and `proto_db` about 0.1 ms. The scan grows with the
  collection: 5.9 ms to 554 ms per query in protoBaseST, 0.3 to 27 ms in `proto_db`. At 10^4 records
  protoBaseST's index answers about 650 times faster than its scan.
- **protoBaseST is 5 to 35 times slower than `proto_db`** on every unit (minimum against minimum),
  by kind:
  - point lookups and ordered streams: 8x to 12x (Q1 index, Q2 `in:` 1 value, Q3 AND, Q4 `all`
    and selective);
  - the Union of two lookups: 7x;
  - index plans that answer many rows: 14x to 24x (Q2 `in:` 10 and 100 values, ranges of 1 % to
    50 %), and 31x for the unselective Q4 (a sort of 500 rows);
  - the 0.1 % range: 10x;
  - scans, forced or chosen: 17x to 25x, and 35x for Q4's sort over the whole scan;
  - the `in:` scans of 10 and 100 values: 11x and 5x, because `proto_db` tests a long `in` slowly
    on a scan.
- **The Union is now cheap.** The first run of Task 8 measured the Union of two lookups at 107x
  `proto_db`'s time, slower than its own scan. The cause was the identity key of `PBUnion`,
  `PBIntersect` and `PBDistinct`: a constant cost of about 430 µs per row, from a member tuple built
  and dropped, a nested tuple order key, and four dictionary operations each recomputing that key's
  uncached hash. Fix round 1 keys an atom by its oid's bytes, builds no member tuple, and looks each
  row up once. The Union is now 7.0x `proto_db`, and 12x faster than its own scan; `proto_db`'s is
  4.6x faster than its scan.
- **The planner's choices are `proto_db`'s.** Both implementations sort the unselective Q4 over a
  lookup rather than filter an ordered scan, as the model says.

**Sizes.** Q1 stops at 10^4 records, not at the spec's 10^5. With every index, a 10^5 probe was
stopped after more than 5 CPU minutes and 5 GB, before its first query. With only the `by_g` index
the index plan uses, one 10^5 process took 336 s and peaked at 5.4 GB (the budget is about 5 GB),
and answered its 20 lookups in 32.5 ms against `proto_db`'s 2.0 ms. Outputs are in
`bench/out/q1-probe/`, which git ignores. Q1 needs ten such processes per size, so 10^5 is not run
by default (`QUERY_Q1_SIZES` sets the sizes); see "Benchmark sizes" in the table of indexed-query
deviations. Peak resident sets of protost (up to 5 GB) are not a figure of the work: protoCore
keeps memory until it needs it.

#### Q5: pages by rank, materialised and by skipping; counts by rank

`RUNS=5 bench/run_query.sh Q5`, plan Task 9, on a clean, committed tree with no other heavy
process. The runner's provenance line, unmodified:
`2026-11-19T16:59Z; protoBaseST f7d3da7; protoST 0.12.0`. The run took 24 minutes; load average
3.08 before and 2.64 after (the desktop only), on the machine of M1 to M3 (AMD Ryzen 5 5500U, 6
cores, 12 threads, Linux 7.0.0-43, DEV12); the `pinned-360` build (protoST 0.12.0 on protoCore
3.6.0); `proto_db` v2.0.0rc4 on CPython 3.14.0. One process per unit, five rounds interleaved,
heap budget `PROTOCORE_HEAP_LIMIT_CELLS=80000000`. The records are Q1-Q4's (`QueryUnits` in
`bench/_query_bench.st`, `bench/py_query_workload.py`), at 2000 and 10^4. Every page of 50 of the
records ordered by `r` is read, from page 0 to the last (40 and 200 pages): `page-rank` by a pager
over the indexed records (an `IndexOrderedScan`, by rank); `page-mat` by a pager over the same
records without indexes (a `Sort` over the scan, run once and sliced); `page-skip` the obvious way,
each page read from the indexed query by producing and dropping the rows before it and stopping
after it. `count-index` and `count-scan` time 20 counts of `r >= n (q + 1) // 21`, by rank over
the indexes and by walking a filtered scan without them. Each unit checks before timing that its
pager or every count is by rank (or is not) and fails otherwise; every run self-reported its rows,
pages, plan and checksum, all ten runs of every unit agreed with `proto_db`'s first, and the three
page units of a size, and the two count units, reported the same rows and checksum (the runner
printed `verified`). Times are microseconds for the whole unit, minimum / median of five; per page
and per count are the minimum divided by the pages or the counts. Peak RSS is the largest over a
unit's runs, in MB, `proto_db` / protoBaseST; protoBaseST's (up to 5 GB, the heap budget) is not a
figure of the work: protoCore keeps memory until it needs it.

| Unit | `proto_db` | protoBaseST | Per page or count, `proto_db`; protoBaseST | Ratio st/py | Peak RSS |
|---|---|---|---|---|---|
| 2000, `page-rank` (40 pages) | 5450 / 5662 | 85097 / 97592 | 0.14; 2.1 ms | 15.6x | 31 / 2646 |
| 2000, `page-mat` | 5596 / 6029 | 188960 / 205331 | 0.14; 4.7 ms | 33.8x | 26 / 1033 |
| 2000, `page-skip` | 56258 / 60756 | 1554057 / 1652503 | 1.4; 38.9 ms | 27.6x | 31 / 3151 |
| 2000, `count-index` (20 counts) | 2067 / 2197 | 34440 / 39398 | 0.10; 1.7 ms | 16.7x | 31 / 5067 |
| 2000, `count-scan` | 123359 / 126130 | 2850606 / 2862384 | 6.2; 143 ms | 23.1x | 26 / 2818 |
| 10^4, `page-rank` (200 pages) | 25956 / 27426 | 385390 / 420313 | 0.13; 1.9 ms | 14.8x | 59 / 5088 |
| 10^4, `page-mat` | 32289 / 34284 | 910807 / 1041215 | 0.16; 4.6 ms | 28.2x | 32 / 5088 |
| 10^4, `page-skip` | 1467964 / 1502836 | 39002927 / 39571531 | 7.3; 195 ms | 26.6x | 59 / 5088 |
| 10^4, `count-index` | 2094 / 2173 | 43907 / 48654 | 0.10; 2.2 ms | 21.0x | 58 / 5126 |
| 10^4, `count-scan` | 618763 / 629753 | 13082681 / 13310845 | 31; 654 ms | 21.1x | 29 / 5088 |

What it shows.

- **A page by rank costs the same at every size.** About 2 ms per page of 50 in protoBaseST at
  2000 and at 10^4 records (0.13 ms in `proto_db`): one descent of the weighted index, then the
  page. Skipping grows with the page number: on average 39 ms per page at 2000 and 195 ms at 10^4,
  so reading every page by skipping costs 18x the pager's time at 2000 and 101x at 10^4
  (`proto_db`: 10x and 57x). The gap grows with n, as O(n² / s) against O(n + (n / s) log n) says.
- **Materialising once is close to rank.** A pager over a plan without rank access runs its sort
  once and slices it: 2.2x to 2.4x the pager by rank in protoBaseST, over every page
  (`proto_db`: 1.0x to 1.2x). Its cost is the plan's, paid once, not per page.
- **A count by rank does not grow with the collection.** 1.7 and 2.2 ms per count at 2000 and
  10^4 (`proto_db` 0.10 ms at both, which includes building and planning each query), against
  143 and 654 ms for counting a filtered scan: 83x and 298x (`proto_db`: 60x and 295x).
- **protoBaseST is 15x to 34x slower than `proto_db`** (minimum against minimum): 15x to 21x for
  the rank units, 21x to 28x for the walks, and 28x to 34x for the materialised pager, whose
  `Sort` dominates (Q4 measured a sort over a scan at 35x).

The first run of Q5 (at `d7e5a25`, also `verified`) counted `r >= n q // 20`. For q = 0 that bound
covers every row, and both planners answer it by a scan, so `count-index` was not all by rank and
grew with n (98 % of `proto_db`'s 10^4 unit was that one walk, by profile). The bounds were changed
and each count unit now checks its plans before timing (`f7d3da7`); the table is the second run.
Sizes: Q5 runs 2000 and 10^4 records, not 10^5, for the reason given for Q1 ("Benchmark sizes" in
the table of indexed-query deviations); `QUERY_Q5_SIZES` sets them.

#### M1: commits per second with 0, 1 and 3 indexes

`RUNS=5 bench/run_query.sh M1`. **Indicative only.** Measured 2026-11-19 (05:05-05:13 local) on
the same machine as M2 below (AMD Ryzen 5 5500U, 6 cores, 12 threads, Linux 7.0.0, DEV12), load
average 3.0 before and 3.1 after (other desktop sessions open, not controlled); protoBaseST at the
Task 4a commit `82572e9` (on `b9ec393`; the
benchmark ran on that working tree), protoST 0.12.0 (`b7e206a`) on protoCore 3.6.0 (`799d7615`),
the `pinned-360` release build; `proto_db` v2.0.0rc4 (`8e6127f`) on CPython 3.14.0. Each unit (a
plan) ran in a process of its own, five rounds interleaved, every protost process with the heap
budget `PROTOCORE_HEAP_LIMIT_CELLS=80000000` (about 5 GB). The workload: a `PBDictionary` of 600
records committed once, then 200 transactions, timed together, each reading the dictionary and
committing it with one record replaced (one replace event per index), on a file space under
`bench/out`. Plans: no index (idx0); a `PBEqualityIndex` on `city` (idx1); that one, a
`PBRangeIndex` on `age` and a `PBRangeIndex` on an extractor (the name's length) (idx3). Every run
self-reports the count read back and an ordered checksum over the values and every index; the
read-back version must pass `validate`; all ten runs of each plan agreed with `proto_db`'s first.

| Indexes | `proto_db` commits/s | protoBaseST commits/s | protoBaseST / `proto_db` time (min) | peak RSS MB `proto_db` / protoBaseST |
|---|---|---|---|---|
| 0 | 150 (6.7 ms per commit) | 38 (26.3 ms) | 3.9x | 27 / 1902 |
| 1 | 115 (8.7 ms) | 11.9 (84.1 ms) | 9.7x | 33 / 5077 |
| 3 | 83 (12.1 ms) | 5.2 (192.3 ms) | 15.9x | 45 / 5078 |

Commits per second from the minimum of five runs of 200 commits (medians within 7 %: protoBaseST
5.28 s, 18.0 s, 39.6 s; `proto_db` 1.34 s, 1.76 s, 2.48 s).

- **The extra cost per index**: about 2.0 ms per commit for the first index and 1.8 ms each on
  average over three in `proto_db`; about 58 ms for the first and 55 ms each over three in
  protoBaseST. A commit without an index is 3.9x slower than `proto_db`'s; each index is about
  30x slower than `proto_db`'s, which is what the per-element costs of the key-group trees
  measured in M2 predict (member key, order key, depth check), not a cost of the maintenance
  order itself.
- **Peak RSS is the heap budget, not the live set**: protoCore keeps memory until it reaches its
  budget, so 5 GB is the budget being used, and 1.9 GB for idx0 is where that run stopped growing.
  `proto_db` stays under 50 MB. Not a measure of what the workload needs.
- Not measured: commits per second under contention (M3 below measures merges onto indexed
  roots), and sizes other than 600.

#### M3: a blind write merged onto an indexed current, standalone and in a cluster

> Measured before phase 4, Task 8, which retired the blind-write merge: `bench/query_workload.st`
> M3, VB5 and the cluster profiles m3 and vb5 are now read-modify-writes, so the figures below
> describe the merge as it was, not today's workload.

`RUNS=5 bench/run_query.sh M3`. **Indicative only.** Measured 2026-11-19 (09:20-09:49 UTC) on the
machine of M1 and M2 (AMD Ryzen 5 5500U, 6 cores, 12 threads, Linux 7.0.0, DEV12), load average
2.5 before and 4.6 after (other desktop sessions open, not controlled); protoBaseST at `6437d90`
with the Task 4b working tree (committed as the Task 4b commit), the `pinned-360` build of M1
(protoST 0.12.0 on protoCore 3.6.0); `proto_db` v2.0.0rc4 (`8e6127f`) on CPython 3.14.0. The
workload: M1's dictionary of 600 records and plans (0, 1 and 3 indexes, one of them on an
extractor), then 120 transactions, timed together, each committing **a new dictionary holding one
record and never reading the root**, so every commit rebases it onto the current version, whose
mutators maintain its indexes (`rebaseOnto:`, plan Task 4b). The 120 keys are distinct, so the
final content does not depend on the order of the commits. Standalone: one process per unit, five
rounds interleaved with `proto_db`, protost heap budget `PROTOCORE_HEAP_LIMIT_CELLS=80000000`.
Cluster: `bench/run_cluster.sh`'s profile (three protost member processes on 127.0.0.1 over one
shared directory on ZFS, `proto_db`'s default options: a 2000 ms lease), one writer per member,
40 commits each, `run:retries: 1000`; every member with the budget 32000000 cells (about 2 GB).
Every run self-reports the rows read back, the commits and M1's ordered checksum over the values
and every index, and the read-back version must pass `validate`; all five standalone runs of
each implementation and all five cluster runs agreed with `proto_db`'s standalone run of the same
plan (there is no `proto_db` cluster run of this workload: its cluster is not driven here).

| Indexes | `proto_db` commits/s | protoBaseST commits/s | protoBaseST / `proto_db` time (min) | protoBaseST, 3-member cluster, commits/s | peak RSS MB `proto_db` / protoBaseST / largest member |
|---|---|---|---|---|---|
| 0 | 141 (7.1 ms per commit) | 34.2 (29.3 ms) | 4.1x | 17.4 (57.6 ms) | 27 / 1481 / 1743 |
| 1 | 110 (9.1 ms) | 11.9 (84.2 ms) | 9.2x | 6.8 (146 ms) | 31 / 4613 / 2060 |
| 3 | 81 (12.4 ms) | 5.1 (197.6 ms) | 16.0x | 1.1 (879 ms) | 39 / 5077 / 2067 |

Commits per second from the minimum of five runs (medians: standalone within 5 %; cluster 17.0,
6.1 and 0.96 commits/s).

- **A merged blind write costs what a read-modify-write costs**: the standalone figures are M1's
  within a few per cent (34.2 against 38, 11.9 against 11.9, 5.1 against 5.2 commits/s). The
  merge replays one `setAt:value:` through the current version's mutator, which does the same
  index work as the writer's own `setAt:value:` in M1; it moves that work into the commit's
  build, it does not add to it. The same holds in `proto_db` (141, 110, 81 against 150, 115, 83).
- **In the cluster the build runs under the write permission, and with three indexes it no
  longer fits.** The median build per commit was 34, 91 and 189 ms for 0, 1 and 3 indexes
  (replication about 11 ms in every plan). A permission lasts at most 667 ms here (the 2000 ms
  lease less the drift margin) and a send needs 167 ms of it (sendReserve); a group commit builds
  a second entry only while sendReserve plus the longest build is left (CC11), and a round whose
  builds leave less than sendReserve is refused and retried (R121). With 189 ms builds that
  happened 135 to 210 times per run of 120 commits, and the block ran 309 to 450 times more than
  once per commit, so the three-index cluster commits 1.1 times per second, 4.4 times slower
  than standalone; with 0 and 1 index it is 2.0x and 1.7x slower (0 to 5 and 28 to 82 retries
  per run). This is the cost queries.md names: an indexed root lengthens the build, which runs
  under the cluster-wide permission. A longer `leaseDuration` raises the ceiling (not measured).
- **Two limits follow, in cluster mode only.** A single build longer than the permission less
  sendReserve (about 500 ms at the default 2000 ms lease: 667 ms less 167 ms) never commits: every
  attempt is refused before its send (CC18 says so in the conflict's text), so a merge onto a
  large or heavily indexed current can be impossible at the default lease. And retries this heavy
  can exhaust the default `run:` retry budget (10), where M3 passed `run:retries: 1000`. The remedy is a
  longer `leaseDuration` (with its drift margin), not more retries.
- **Peak RSS is the heap budget, not the live set** (as M1): the standalone protost processes
  grow to their 5 GB budget, the cluster members to their 2 GB one. Not a measure of what the
  workload needs.
- Not measured: `proto_db`'s cluster on this workload, a longer lease, more writers per member,
  sizes other than 600.

#### P1, P2, P3: the planner's overhead, the cost model against timings, the intersection

`RUNS=5 bench/run_query.sh P1 P2 P3`. **Indicative only, and noisy**: measured on a committed tree
under a heavy desktop load. The runner's provenance line, unmodified:
`2026-11-19T13:31Z; protoBaseST b68bec7; protoST 0.12.0` (the run ended then; it took about 20
minutes). Machine of M1 to M3 (AMD Ryzen 5 5500U, 6 cores, 12 threads, Linux 7.0.0-43, DEV12); load
average 5.5 before and 8.9 after (other sessions running, not controlled); the `pinned-360` build
(protoST 0.12.0 on protoCore 3.6.0); `proto_db` v2.0.0rc4 (`8e6127f`) on CPython 3.14.0. One process
per unit, five rounds interleaved, protost heap budget `PROTOCORE_HEAP_LIMIT_CELLS=80000000`. The
data and work are `bench/_query_bench.st` (`PlannerBench`) and `bench/py_query_workload.py`. Every
run self-reports its rows, queries, checksum and `model=`, the node names of the plan the planner
chooses, and P2 and P3 runs a MODEL line with the model costs of the plans compared; all ten runs of
every unit agreed with `proto_db`'s first run on both (the runner compares them), so on every unit
the two planners chose the same plan at the same model costs; the two forced plans of a P2 point,
and P3's two plans, answered the same rows and checksum. Times are the minimum of five; the medians
are up to 50 % above it in this run (load), so differences under about 15 % are noise.

**Sizes.** The workloads use 1000 records (P1) and 2000 (P2, P3), not the 10^4 first drafted:
building a 10^4-record `PBList` with three indexes took about 30 s per process in protoST (untimed
setup, paid by every one of the 330 processes of a run). Size is not the variable of P2 (ruling CR2);
P3 is measured at one size and one selectivity only.

**P1, planner overhead**: `plan` and `explain` of 200 conditions, no execution, on a `PBList` of
1000 records with 0, 2 or 8 indexes (alternately range and equality on eight fields).

| Conjuncts | Indexes | `proto_db` ms per query | protoBaseST ms per query | ratio |
|---|---|---|---|---|
| 1 | 0 | 0.04 | 0.71 | 16.8x |
| 1 | 2 | 0.08 | 1.94 | 24.0x |
| 1 | 8 | 0.09 | 2.53 | 27.3x |
| 8 | 0 | 0.11 | 2.70 | 23.8x |
| 8 | 2 | 0.27 | 4.95 | 18.1x |
| 8 | 8 | 0.71 | 11.0 | 15.5x |
| 32 | 0 | 0.33 | 9.11 | 27.4x |
| 32 | 2 | 1.41 | 18.2 | 12.9x |
| 32 | 8 | 4.52 | 47.0 | 10.4x |

The cost grows with conjuncts times indexes, as `planner.py`'s design says (one candidate per
supported conjunct, each estimated): 32 conjuncts over 8 indexes cost protoBaseST 47 ms a query,
`proto_db` 4.5 ms.

**P2, the cost model against timings**: 2000 records; a `PBRangeIndex` on a unique key `r`,
`PBEqualityIndex`es on `few` (4 key groups) and `many` (2000 groups). Each point runs the index's
own plan and a `Filter` over the scan, both forced, five executions timed together. The model costs
are compared by the runner: `proto_db`'s and protoBaseST's are equal (in thousandths).

| Term | rows | model: index / scan cost | planner chooses | `proto_db` ms index / scan | protoBaseST ms index / scan |
|---|---|---|---|---|---|
| `r < 2` | 2 | 15.0 / 4000 | IndexRange | 0.08 / 28.7 | 1.5 / 693 |
| `r < 20` | 20 | 51.0 / 4000 | IndexRange | 0.24 / 28.5 | 6.8 / 767 |
| `r < 200` | 200 | 411 / 4000 | IndexRange | 1.9 / 27.1 | 73 / 782 |
| `r < 1000` | 1000 | 2011 / 4000 | IndexRange | 9.5 / 27.9 | 341 / 817 |
| `r < 1800` | 1800 | 3611 / 4000 | IndexRange | 19.5 / 29.6 | 693 / 761 |
| `r < 1980` | 1980 | 3971 / 4000 | IndexRange | 18.7 / 31.8 | 850 / 728 |
| `r < 2000` | 2000 | 4011 / 4000 | scan + Filter | 21.4 / 30.8 | 883 / 800 |
| `few != 0` (4 groups) | 1500 | 2005 / 4000 | IndexComplement | 4.2 / 30.5 | 111 / 760 |
| `many != 0` (2000 groups) | 1999 | 4001 / 4000 | scan + Filter | 26.2 / 32.3 | 492 / 708 |

- **The model switches** to the scan between 99 % and 100 % selectivity on the unique range
  index, and for `!=` when the index has n groups (CR1: the complement wins below n − 1 groups).
- **In `proto_db` the model switches early**: at both switch points it chooses the scan while the
  forced index plan is still faster, by 31 % (range, `r < 2000`) and 19 % (`!=` on n groups).
- **In protoBaseST the range point converges and is within noise**: near the switch the two plans
  take about the same time (index against scan 0.91x at 90 %, 1.17x at 99 %, 1.10x at 100 % in
  this run; 0.83x, 0.96x and 0.96x in an earlier run on an uncommitted tree under lighter load), so
  no crossing is resolved there. For `!=` on n groups the model switches early in protoBaseST too:
  the complement is 30 % faster than the scan it rejects (and was in the earlier run).
- Below the switch the index wins in proportion to the rows (about 460x at 2 rows in protoBaseST).
  Why a full index pass beats a scan with a filter that the model prices 0.3 % cheaper in
  `proto_db` was not measured; the model charges a scanned element 2 units (read, test) and an
  index row 1 plus its group's share.
- Ruling CR2, verbatim: "P2 measures whether real timings cross where the cost model says; the model's crossover for a tiny collection is only one or two elements." So collection size is
  not the variable swept.

**P3, intersect** (one size, one selectivity): 2000 records, `x == 3` on a `PBEqualityIndex`
(200 rows) and `y == 2` on a `PBRangeIndex` (286 rows); 29 rows answer. The hand-built
`PBIntersect` of both index plans costs 978.8 in the model, the planner's plan
(`Filter <- IndexLookup` of `x`) 403.6.

| Plan | `proto_db` ms (5 runs) | protoBaseST ms (5 runs), Task 7 | protoBaseST ms (5 runs), Task 8 fix round 1 |
|---|---|---|---|
| `Intersect (IndexLookup x, IndexRange y)` | 12.2 (re-run: 11.1 / 12.0) | 1139 | 65.5 / 67.7 |
| `Filter <- IndexLookup` (planner) | 3.1 (re-run: 3.0 / 3.1) | 86 | 71.9 / 74.5 |

At Task 7 the model's claim held at both speeds on this data. The intersection was 3.9x slower
than the filter in `proto_db` and 13.2x in protoBaseST (model: 2.4x).

Task 8's fix round 1 made the intersection's identity keys cheap, and P3 was re-run in the Q1-Q4
run above (provenance `90bad75`, all runs verified; the re-run cells are minimum / median of five,
ms). In `proto_db` the intersection is still 3.7x slower than the filter plan. **In protoBaseST
the two plans are now within noise of each other** (65.5 / 67.7 against 71.9 / 74.5 ms, a 9 %
difference, under the about 15 % this section counts as noise): the run is inconclusive on the
model's claim at protoST's speed. The filter evaluates `y == 2` on each of the 200 rows of the
lookup, and a term evaluation in protoST costs about as much per row as an identity key now does.

The planner still chooses the filter plan, as `proto_db`'s does: plans are ported, not retuned
(spec 5.6). Other sizes and selectivities were not measured.

**Peak RSS** (0.7 to 5 GB for protoBaseST against about 30 MB) is the heap budget being used, not
the live set (see M1).

#### M2: the bulk build against the fold of single additions

`QUERY_M2_SIZES="100 1000 10000" RUNS=3 bench/run_query.sh M2`. **Indicative only.** Measured
2026-11-19 (03:55-03:58 local) on an AMD Ryzen 5 5500U (6 cores, 12 threads, Linux 7.0.0, DEV12),
load average 2.6 before and 2.9 after (other desktop sessions open; their load was not controlled); protoBaseST at
`e52b691` (the Task 3 commit; the fix round changed no code the benchmark runs), protoST 0.12.0
(`b7e206a`, tag v0.12.0) on protoCore 3.6.0 (`799d7615`, tag v3.6.0), the `pinned-360` release
builds (`build_release/protost`, as built; their sources match the tags file for file);
`proto_db` v2.0.0rc4 (`8e6127f`) in the interop venv on CPython 3.14.0. The workload is an `EqualityIndex` on the path `age` over n records (about a quarter as many
distinct ages as records, Integers and Floats, some absent, some nil), built by `build:` and by the
fold of `withAdded:` from `empty`. Every run self-reports its rows and an ordered checksum over the
stored occurrences; the runner refuses any run whose work differs from `proto_db`'s first run, and
all six runs (three each, interleaved) agreed. Times in microseconds, minimum / median of 3:

| n | plan | `proto_db` | protoBaseST | protoBaseST / `proto_db` (min) |
|---|---|---|---|---|
| 100 | build | 3884 / 4189 | 64771 / 73068 | 16.7x |
| 100 | fold | 5695 / 6141 | 105419 / 146660 | 18.5x |
| 1000 | build | 23831 / 24365 | 691942 / 709918 | 29.0x |
| 1000 | fold | 76950 / 78559 | 1807449 / 1838218 | 23.5x |
| 10000 | build | 261664 / 275029 | 10011607 / 10200266 | 38.3x |
| 10000 | fold | 1007979 / 1051734 | 30599201 / 30720372 | 30.4x |

- The bulk build is 3.1x faster than the fold at 10^4 in protoBaseST (1.6x at 10^2) and 3.9x in
  `proto_db`: the build is what `rebuiltStale:` and a first change to a stale collection pay.
- protoBaseST is 17x to 38x slower than `proto_db` here, and the gap grows with n. Not analysed
  in Task 3 beyond a probe on 4000 records: each element costs about 0.17 ms for its member key
  (`memberKeyOf:`), 0.11 ms for the order key of that member key, 0.07 ms per hash of it (not
  cached; a `Dictionary` rehash recomputes it) and 0.24 ms for the depth check (`checkDepth:`), all
  of which `proto_db` does in C-backed MessagePack and tuples. These are the first candidates.
- **n = 10^5, measured in Task 4a** with the runner's new isolation: each plan in a process of
  its own with the heap budget `PROTOCORE_HEAP_LIMIT_CELLS=80000000` (about 5 GB),
  `QUERY_M2_SIZES=100000 RUNS=1 bench/run_query.sh M2`, 2026-11-19 05:13-05:24 local, same
  machine and binaries as M1 above, load average 2.8 before (13 GB of 62 free). One run each,
  verified (same rows and checksum in both implementations and both plans): build 3.53 s
  (`proto_db`) against 95.6 s (protoBaseST), 27.1x; fold 15.4 s against 470.4 s, 30.5x. The build
  is 4.9x faster than the fold in protoBaseST, 4.4x in `proto_db`. Peak RSS: `proto_db` 172 MB
  (build) and 143 MB (fold); protoBaseST 5301 MB and 5307 MB, that is, the budget (protoCore keeps
  memory until it reaches it; the earlier attempt without a budget, in Task 3, was stopped by the
  machine's out-of-memory guard at 14 GB, during the 10^5 step, with every size in one process). The
  ratio does not keep growing past 10^4 (38.3x there, 27.1x here, single runs on a busy machine).

#### Atom weight, stage 1: construction cleanup, write-once fields by compare-and-swap

Plan Task 11 (the maintainer's question of 2026-11-19, "why so many cells?", answered without
breaking immutability; [decisions.md](decisions.md), row Queries 11). An atom's runtime-only
fields (oid, saved place, load memo, a keyed node's order key, an index's parsed key spec) were
one `Atom` each; they are now instance variables written once by a compare-and-swap from nil, and
a constructor writes its fields in one write group without writing nil. A counted node builds its
slots with one brace instead of `copyWith:`, the built-in node classes read their record shape
from a class variable, and `PBTuple _trustedOn:` keeps a fresh brace Array instead of copying it.
Bytes on disk and tree node identity with `proto_db` are unchanged
(`tests/interop/*identical*.sh` pass).

**Cells**, `bench/run_atom_weight.sh` (protoCore's cell allocator counted under gdb; live cells
from `PROTOCORE_HEAP_TRACE` after a churn, 10^5 objects kept, minus an empty run, heap budget
`PROTOCORE_HEAP_LIMIT_CELLS=32000000`), 2026-11-19, same machine and binary as below, load
average 2.8 to 3.6 (the bench's own processes included); before at `138730d`, after at `70a4969`,
both clean. Retained is the object run's median live count minus the empty run's median, per
object; the interquartile range of a run's live counts is 0.5 to 2.3 cells per object (the empty
run's 1.6), re-derived from the recorded raw outputs;
allocated is the cells allocated per object built:

| object | retained before | retained after | allocated before | allocated after |
|---|---|---|---|---|
| a `PBCountedKeyNode`, own key and value tuple (`key:orderKey:value:left:right:`) | 80.1 | 51.6 | 518.6 | 200.7 |
| the same node, key, order key and value shared (the node's own cells) | 58.4 | 31.2 | 406.9 | 111.2 |
| a node of a 10^5-node tree built by `PBAvl keyFromSorted:` (per node) | 88.3 | 59.9 | 481.6 | 173.2 |
| a blank atom after `_setOid: nil pointer: nil storage: nil` | 33.3 | 3.8 | 121.4 | 13.0 |
| a `PBTuple` of 2, `withAll:` (copies) / `_trustedOn:` (new) | 13.2 | 13.5 / 10.0 | 53.4 | 54.0 / 30.0 |

Drawing a node's oid still allocates about 315 cells (the oid pool's slice and the
publication); it retains about 2.

**Wall time and memory**, `QUERY_M2_SIZES="2000 10000" QUERY_Q1_SIZES=10000 RUNS=3
bench/run_query.sh M2 Q1`, before (`138730d`, from a clean worktree of that commit) then after
(`70a4969`), one after the other on the machine of M1 to M3 (AMD Ryzen 5 5500U, Linux 7.0.0-43,
DEV12), the `pinned-360` build (protoST 0.12.0 on protoCore 3.6.0), `proto_db` v2.0.0rc4 on
CPython 3.14.0, heap budget `PROTOCORE_HEAP_LIMIT_CELLS=80000000`. Runner provenance lines,
unmodified: `2026-11-19T17:59Z; protoBaseST 138730d; protoST 0.12.0` and
`2026-11-19T18:03Z; protoBaseST 70a4969; protoST 0.12.0`. Load average 3.6 before and 4.2 after
the first run, 3.2 and 3.6 for the second (desktop sessions open, not controlled). Every run was
verified (same rows, queries, plan and checksum as `proto_db`'s). Microseconds, minimum / median
of 3; peak RSS in MB (the largest over the runs):

| unit | protoBaseST before | protoBaseST after | change (min) | peak RSS before / after | `proto_db` (after run) |
|---|---|---|---|---|---|
| M2, 2000, build | 1292462 / 1399337 | 1074495 / 1171899 | -17% | 765 / 665 | 51765 / 52791 |
| M2, 2000, fold | 3513430 / 3933494 | 1827802 / 2145897 | -48% | 1393 / 749 | 185683 / 201873 |
| M2, 10^4, build | 7343821 / 7446686 | 6043123 / 6266610 | -18% | 3928 / 3368 | 279660 / 282305 |
| M2, 10^4, fold | 19711389 / 20012678 | 12322533 / 12649148 | -37% | 5070 / 4141 | 1083321 / 1083536 |
| Q1, 10^4, index | 17606 / 17693 | 15616 / 16167 | -11% | 5087 / 5086 | 2127 / 2169 |
| Q1, 10^4, scan | 10731204 / 12457996 | 11392206 / 11475968 | +6% | 5088 / 5086 | 542515 / 558608 |

- The fold of single additions gains most (about a third to a half): every addition copies a
  path of nodes, and each node cost four `Atom` creations and several publications before.
  The build gains about a sixth. Differences under about 15% (Q1) are noise on this machine.
- Q1's processes peak at the heap budget either way (protoCore keeps memory until it reaches
  it), so their RSS says nothing about the live set; the M2 peaks below the budget dropped by
  13% to 46%.
- Stage 2 (plan Task 12: no envelope or state dictionary for a shaped atom, a decode fast path,
  a cheaper oid draw) follows.

#### Atom weight, stage 2: shaped atoms keep only their slots

Plan Task 12 ([decisions.md](decisions.md), row Queries 12). An atom whose class has a record
shape whose slots are its persisted fields, in order, and whose record holds exactly those
fields, keeps its slots and its oid; its memo is the class's shape, shared, and `state` builds a
`PBFrozenDict` over the slots on each call (equal, never identical, to the dictionary it was
built or decoded from). Every other atom keeps the envelope as before: `PBObject` (no shape),
a record whose fields are in another order or with a field absent, a subclass that reorders its
slot fields, an opaque atom. The atom cache keeps the oid and values Array of a shaped record,
else the envelope. The decoder reads the payload keys in one pass, reads a record whose names
equal its shape's persisted fields straight into one values Array (`persistedNamesValid` keeps
classes declaring an invalid name on the checked path, with their errors), and decodes a list or
a `@tup` of scalars on the wire Array itself. The oid pool keeps the unused rest of its batch as
one immutable ByteArray and marks a batch by concatenating slices: the old batch built an
Array of 1024 oids by `at:put:`, about 276 of the ~303 cells of a draw. Bytes on disk, tree node
identity with `proto_db` and every error text are unchanged.

**Cells**, `bench/run_atom_weight.sh` as in stage 1, 2026-11-19, load average 2.4 to 3.1; before
at `f95b09f`, after at `69e6888`, both clean (`515cd86`, a key path fix, does not touch these
kinds). The loaded kinds read a stored tree of n nodes written by a process of their own:
retained is per loaded node, allocated is per record load (the decode included; with the cache,
a load the cache serves). Interquartile ranges 0.3 to 2.0 cells per object (empty runs 1.9 and
1.7):

| object | retained before | retained after | allocated before | allocated after |
|---|---|---|---|---|
| a `PBCountedKeyNode`, own key and value tuple | 51.2 | 33.7 | 200.1 | 134.0 |
| the same node, key, order key and value shared | 30.7 | 13.4 | 111.2 | 49.5 |
| the same, its oid drawn | 32.6 | 15.1 | 426.3 | 80.3 |
| a node of a 10^5-node tree built by `PBAvl keyFromSorted:` | 60.2 | 41.6 | 173.3 | 110.0 |
| a node loaded from storage, atom cache off | 69.6 | 48.2 | 2338.6 | 1382.8 |
| a node loaded from storage, atom cache on (entry included) | 75.8 | 51.4 | 384.6 | 314.3 |
| one oid drawn (`_PBOidPool next`) | 1.0 | 1.0 | 296.6 | 31.8 |

A diagnostic split of a record load (200 records of such a tree, after the change): reading the
record 302 cells, msgpack 587, the envelope decode 908 (1,620 before), the class's check and
publication 106.

**Wall time and memory**, as in stage 1 (`QUERY_M2_SIZES="2000 10000" QUERY_Q1_SIZES=10000
RUNS=3 bench/run_query.sh M2 Q1`, heap budget `PROTOCORE_HEAP_LIMIT_CELLS=80000000`), before
(`f95b09f`, a clean worktree of it) then after (`69e6888`). Runner provenance lines, unmodified:
`2026-11-19T19:53Z; protoBaseST f95b09f; protoST 0.12.0` and
`2026-11-19T19:56Z; protoBaseST 69e6888; protoST 0.12.0`. Load average 3.0 before and 2.3
after the first run, 2.3 and 3.9 for the second. Every run verified. Microseconds, minimum /
median of 3; peak RSS in MB:

| unit | protoBaseST before | protoBaseST after | change (min) | peak RSS before / after | `proto_db` (after run) |
|---|---|---|---|---|---|
| M2, 2000, build | 1090222 / 1118948 | 1003718 / 1030832 | -8% | 665 / 611 | 50058 / 52619 |
| M2, 2000, fold | 1909006 / 1963684 | 1526953 / 1599246 | -20% | 749 / 583 | 192044 / 205883 |
| M2, 10^4, build | 6234040 / 6547333 | 5816012 / 5982705 | -7% | 3352 / 3038 | 273432 / 274016 |
| M2, 10^4, fold | 12474643 / 12511415 | 10318996 / 11059922 | -17% | 4141 / 3034 | 1043149 / 1080007 |
| Q1, 10^4, index | 15653 / 15656 | 18236 / 18316 | +17% | 5086 / 4952 | 2123 / 2195 |
| Q1, 10^4, scan | 11535203 / 11586151 | 13090513 / 13539523 | +13% | 5086 / 5082 | 507110 / 530351 |

- M2's fold gains about a fifth and its peak RSS drops by a fifth to a quarter; the build gains
  under 10% (noise level).
- **Q1's index gap: a fresh-page fault mechanism is shown; a smaller per-row regression is not
  excluded** (review fix rounds 1 and 2). Two alternating pairs of Q1 alone (before `f95b09f`,
  after `515cd86`, load 2.4 to 3.8) had given index 17614 and 15935 before against 18568 and 19621
  after (minimums). A driver runs the 20 queries as the bench does and times each, and reads the heap
  trace (`PROTOCORE_HEAP_TRACE=1`) and the process's minor faults (`/proc/self/stat`) around each
  one, at the bench's heap budget, `f95b09f` against `a89cbae`, both clean, one process per run,
  alternating, 2026-11-19T21:06Z to about 21:30Z, load 2.5 to 4.8. Its window totals include the
  `/proc` reads and the marker writes, so only its per-query times compare with the bench; it
  verifies the rows (200), not the bench's checksum.
  - No collection lands in the index window on either side (after: no cycle in the whole
    process; before: one, finished before the window). On the after side one or two of the 20
    queries per run take 2.7 to 4.6 ms, each with 1,025 to 1,029 minor faults (one 4 MB chunk of
    fresh pages); the whole before window has 64 to 73 faults. The after side builds Q1 with
    fewer cells, reaches the timer before its first collection and allocates into memory the
    kernel has not mapped yet; the before side reuses cells its first collection swept. One
    faulting query of an earlier run was not slow (1,190 us with 1,027 faults).
  - The queries that do not fault are level only in the first of the three pairs; in the other
    two the after side's are about 1.5 times slower, unexplained (possibly the load; steady is
    every query but the first, which takes 1.3 to 2.7 ms on both sides):

    | pair | before: window / steady queries | after: window / steady queries | after: faulting queries |
    |---|---|---|---|
    | 1 | 19.5 ms / 0.75 to 0.88 ms | 22.3 ms / 0.76 to 1.04 ms | 1 (2.76 ms) |
    | 2 | 21.4 ms / 0.80 to 1.03 ms | 36.4 ms / 1.31 to 1.56 ms | 1 (3.69 ms) |
    | 3 | 31.1 ms / 1.13 to 1.38 ms | 50.1 ms / 1.72 to 1.96 ms | 2 (4.50, 4.57 ms) |

  - The control: 2 x 10^7 short-lived Arrays made after the build and before the timer (both
    sides then run 20 to 22 collections first) take the after side's window faults to 3 to 5 and
    its faulting queries go; six pairs then give windows of 27 to 48 ms on both sides (minimum
    27.3 ms before, 27.6 ms after; median about 35 and 31 ms), with queries over 2 ms and no
    faults on both sides as the load rose to 4.
  - So the fault mechanism is shown (the fault and collection counts do not depend on the load)
    and accounts for a gap of the bench's size (about 2.6 ms); the control is too noisy to
    exclude a per-row regression smaller than that. The final comparison of plan Task 10 (quiet, five
    interleaved runs) shows no Q1 index regression beyond noise
    ([above](#the-final-comparison-plan-task-10)). Where the heap stands when the timer starts depends on how many
    cells the build allocates (protoCore's heap policy), so Q1's index figures move whenever the
    build's cells change.
  - The scan: the table's +13% comes from a pass that ran every before unit, then every after
    unit (not alternating), so drift is the likely cause; the alternating driver pairs give
    11.60 and 12.10 s before against 11.18 and 10.56 s after (one collection in each window,
    pauses under 0.1 ms), and with the control 16.3 s against 12.9 s (one pair, load 4.8).
  - The driver, its runner and the raw outputs are in the task's working notes (`.superpowers/`,
    not in the repository).

#### Headline benchmarks re-measured on protoST 0.14.1 (V-pin, 2026-11-20)

The stack moved to protoST 0.14.1 on protoCore 3.6.1 (task V-pin of the vectors plan). The three
headline benchmarks were re-run, serially, on a quiet machine, as new runs beside the protoST 0.12.0
ones above; **no earlier figure is rewritten and nothing is asserted about time**. Every query run
ended `verified: 5 runs of each implementation report the same work (rows, queries, plan,
checksum)`, and every AVL and transaction run self-reported and passed its check. Indicative only: one
machine, one session, five rounds each.

- **Provenance.** The runner's line, unmodified: `2026-11-20T11:14Z; protoBaseST 119584a; protoST 0.14.1`.
  Commits: `7fbd139` (the pin move) and `119584a` (the primitive adoption), a clean tree for every
  run. The binaries: protoST 0.14.1 (`v0.14.1`, `15157d7`) on protoCore 3.6.1 (`v3.6.1`,
  `00a90df3`) and protoIO 0.7.0, the `pinned-361` release builds (`ldd` shows the pinned
  `libprotoCore.so.5`, never `/usr`'s); `proto_db` v2.0.0rc4 on CPython 3.14.6. The earlier
  figures above are `pinned-360` (protoST 0.12.0 on protoCore 3.6.0) at older protoBaseST commits.
- **Machine and load.** AMD Ryzen 5 5500U, 12 CPUs, Linux 7.0.0-43 (DEV12). Load average before
  and after: AVL 2.38 before (the runner prints no after figure); query run 2.38 before and 2.08 after (a short build by another
  session had just ended: the one-minute load was 2.5 when the AVL run started, the five-minute
  average 7.4); transactions 1.84 before and 2.10 after. The query run took 54 minutes
  (10:20Z to 11:14Z).
- **Commands.** `RUNS=5 bench/run_avl.sh pinned361=<protost>`, `RUNS=5 bench/run_tx.sh
  pinned361=<protost>`, `RUNS=5 bench/run_query.sh M1 M2 M3 P1 P2 P3`, with `PROTOST` and
  `PROTOBASE_REPO` set.

**AVL operations** (microseconds per operation, minimum / median):

| operation | ops | ProtoBase | pinned361 | ratio pinned361 |
|---|---|---|---|---|
| posAppend | 1000 | 17.0 / 17.2 | 147.2 / 150.5 | 9x |
| keyPut-new | 1000 | 26.1 / 26.4 | 181.5 / 189.0 | 7x |
| posAt | 2000 | 0.8 / 0.8 | 15.3 / 15.4 | 20x |
| keyAt | 2000 | 1.8 / 1.9 | 27.7 / 28.1 | 15x |
| keyPut-replace | 500 | 19.2 / 19.3 | 172.3 / 172.9 | 9x |
| check-pos | 3 | 678.5 / 686.6 | 18167.7 / 18561.3 | 27x |
| check-key | 3 | 1025.0 / 1038.7 | 31033.7 / 31948.3 | 30x |

**Commits per second** (`TX_SCALE=1`, minimum / median wall time; segments on ZFS, `fsync`):

| profile | transactions | ProtoBase commits/s | ProtoBase retries | pinned361 commits/s | pinned361 retries | ratio pinned361 |
|---|---|---|---|---|---|---|
| tiny | 100 | 163.9 / 155.3 | 0-0 | 54.1 / 53.6 | 0-0 | 0.330x |
| small-record | 100 | 159.1 / 156.5 | 0-0 | 51.1 / 50.2 | 0-0 | 0.321x |
| batch-100 | 10 | 75.7 / 74.2 | 0-0 | 8.9 / 8.7 | 0-0 | 0.118x |
| conc-disjoint-1 | 120 | 160.1 / 157.4 | 0-0 | 47.1 / 47.1 | 0-0 | 0.294x |
| conc-disjoint-2 | 120 | 152.9 / 151.3 | 0-0 | 49.6 / 49.0 | 0-0 | 0.325x |
| conc-disjoint-4 | 120 | 256.8 / 246.9 | 0-0 | 52.7 / 51.6 | 0-0 | 0.205x |
| conc-merge-1 | 120 | 155.4 / 152.2 | 0-0 | 38.3 / 37.2 | 0-0 | 0.246x |
| conc-merge-2 | 120 | 144.8 / 143.7 | 0-0 | 45.7 / 41.8 | 0-0 | 0.315x |
| conc-merge-4 | 120 | 238.2 / 232.8 | 0-0 | 46.1 / 45.3 | 0-0 | 0.193x |
| conc-hot-1 | 120 | 168.3 / 163.4 | 0-0 | 56.1 / 55.4 | 0-0 | 0.334x |
| conc-hot-2 | 120 | 156.0 / 152.2 | 9-38 | 53.1 / 50.4 | 14-56 | 0.340x |
| conc-hot-4 | 120 | 135.8 / 133.9 | 57-117 | 44.9 / 43.5 | 41-144 | 0.330x |

The `conc-merge-1/2/4` rows were measured before phase 4, Task 8, when this profile was the blind-write merge
(retired since; the profile now replaces the root and is retried when overtaken).

**M1, M2, M3 (commits with indexes, bulk build against fold, the cluster) and P1, P2, P3 (the
planner)**, microseconds, minimum / median; protoBaseST peak RSS in MB:

| id | size | plan | proto_db us min / median | protoBaseST us min / median | ratio st/py (min) | peak RSS MB py / st |
|---|---|---|---|---|---|---|
| M1 | 600 | idx0 | 1287521 / 1343151 | 4759445 / 4821141 | 3.7x | 27 / 1085 |
| M1 | 600 | idx1 | 1533237 / 1563797 | 13755653 / 13890551 | 9.0x | 34 / 4128 |
| M1 | 600 | idx3 | 2060544 / 2120526 | 32500847 / 33015599 | 15.8x | 46 / 5140 |
| M2 | 100 | build | 1882 / 1900 | 36571 / 38469 | 19.4x | 23 / 97 |
| M2 | 100 | fold | 5022 / 5065 | 44404 / 45836 | 8.8x | 24 / 97 |
| M2 | 1000 | build | 19122 / 20021 | 434696 / 454779 | 22.7x | 25 / 264 |
| M2 | 1000 | fold | 66717 / 67293 | 628485 / 650177 | 9.4x | 24 / 240 |
| M2 | 10000 | build | 204316 / 212870 | 5024412 / 5198421 | 24.6x | 38 / 2326 |
| M2 | 10000 | fold | 838089 / 858723 | 8746668 / 8985768 | 10.4x | 35 / 2186 |
| M2 | 100000 | build | 2709895 / 2783515 | 53778817 / 54455202 | 19.8x | 172 / 5299 |
| M2 | 100000 | fold | 12838432 / 12946482 | 110909792 / 114651304 | 8.6x | 142 / 5270 |
| M3 | 600 | idx0 | 800313 / 813732 | 3074622 / 3103652 | 3.8x | 27 / 837 |
| M3 | 600 | idx1 | 936415 / 938474 | 8448352 / 8662500 | 9.0x | 31 / 2988 |
| M3 | 600 | idx3 | 1210178 / 1234176 | 20858878 / 21063507 | 17.2x | 40 / 5140 |
| M3 | 600 | idx0-c3 | - | 5903094 / 6014560 | - | - / 1165 (largest member) |
| M3 | 600 | idx1-c3 | - | 14380158 / 14797360 | - | - / 1889 (largest member) |
| M3 | 600 | idx3-c3 | - | 44074416 / 54417679 | - | - / 2088 (largest member) |
| P1 | 1 | idx0 | 5417 / 5482 | 139080 / 141630 | 25.7x | 24 / 401 |
| P1 | 1 | idx2 | 11966 / 12177 | 321127 / 331124 | 26.8x | 26 / 773 |
| P1 | 1 | idx8 | 14110 / 14200 | 405612 / 428468 | 28.7x | 30 / 1821 |
| P1 | 8 | idx0 | 15780 / 15862 | 485019 / 489978 | 30.7x | 25 / 593 |
| P1 | 8 | idx2 | 37029 / 39161 | 855204 / 885951 | 23.1x | 27 / 1025 |
| P1 | 8 | idx8 | 95436 / 98021 | 1766945 / 1822154 | 18.5x | 31 / 2246 |
| P1 | 32 | idx0 | 43683 / 45439 | 1762051 / 1782438 | 40.3x | 27 / 1254 |
| P1 | 32 | idx2 | 188884 / 191905 | 3126482 / 3153748 | 16.6x | 29 / 1954 |
| P1 | 32 | idx8 | 600098 / 615330 | 7322972 / 7444189 | 12.2x | 34 / 3996 |
| P2 | 2000 | r0001-index | 59 / 60 | 741 / 780 | 12.6x | 31 / 1465 |
| P2 | 2000 | r0001-scan | 20738 / 21605 | 495952 / 507682 | 23.9x | 31 / 1580 |
| P2 | 2000 | r0010-index | 186 / 195 | 3530 / 3800 | 19.0x | 31 / 1464 |
| P2 | 2000 | r0010-scan | 21222 / 21514 | 506282 / 509462 | 23.9x | 31 / 1577 |
| P2 | 2000 | r0100-index | 1401 / 1416 | 41026 / 44082 | 29.3x | 31 / 1476 |
| P2 | 2000 | r0100-scan | 20418 / 21779 | 484237 / 495626 | 23.7x | 31 / 1577 |
| P2 | 2000 | r0500-index | 6894 / 7029 | 207523 / 211418 | 30.1x | 31 / 1517 |
| P2 | 2000 | r0500-scan | 20393 / 21371 | 507889 / 530196 | 24.9x | 31 / 1584 |
| P2 | 2000 | r0900-index | 12441 / 12631 | 364170 / 370748 | 29.3x | 31 / 1561 |
| P2 | 2000 | r0900-scan | 20652 / 21105 | 515007 / 531713 | 24.9x | 31 / 1589 |
| P2 | 2000 | r0990-index | 13967 / 14663 | 405322 / 420817 | 29.0x | 31 / 1569 |
| P2 | 2000 | r0990-scan | 20682 / 21308 | 530426 / 534371 | 25.6x | 31 / 1589 |
| P2 | 2000 | r1000-index | 13753 / 13814 | 406428 / 422988 | 29.6x | 31 / 1569 |
| P2 | 2000 | r1000-scan | 21132 / 21582 | 527112 / 540162 | 24.9x | 31 / 1589 |
| P2 | 2000 | ne-few-index | 2950 / 3047 | 91996 / 95407 | 31.2x | 31 / 1493 |
| P2 | 2000 | ne-few-scan | 20315 / 20780 | 450156 / 460804 | 22.2x | 31 / 1565 |
| P2 | 2000 | ne-many-index | 15475 / 16171 | 357701 / 358948 | 23.1x | 31 / 1569 |
| P2 | 2000 | ne-many-scan | 20897 / 21042 | 449763 / 458561 | 21.5x | 31 / 1569 |
| P3 | 2000 | intersect | 7815 / 7839 | 56360 / 57203 | 7.2x | 27 / 1324 |
| P3 | 2000 | filter | 2234 / 2309 | 52184 / 55121 | 23.4x | 27 / 1316 |

M3 cluster retries per run (block runs beyond one per commit): idx0-c3 27, 1, 0, 0, 0; idx1-c3 31,
26, 29, 28, 25; idx3-c3 172, 153, 174, 115, 171.

### Vectors

**VB0, the vector math kernel** (vectors phase task V1; an input to ruling VQ2). `RUNS=5
bench/run_query.sh VB0`, measured 2026-11-20 12:29-12:41 UTC on an AMD Ryzen 5 5500U (12 CPUs, Linux
7.0.0-43-generic), load average 1.35 before and 2.39 after; protoBaseST `a36dc7f`, protoST 0.14.1
(`worktrees/pinned-361/protoST/build_release/protost`, protoCore 3.6.1), `proto_db` `v2.0.0rc4` on
CPython 3.14.6 and glibc 2.43 in its reference mode (numpy and hnswlib blocked, every score its
pure-Python `exact_score`; the default mode, with numpy, was skipped: `tests/interop/.venv-numpy` does
not exist yet). Data: `proto_db`'s clustered benchmark set (`benchmarks/workloads/vector.py:18-26`,
seed 51, 16 centres), 10^4 vectors and one query, read by both sides from one MessagePack file
(`bench/py_vector_data.py`). Each unit times one operation over the 10^4 vectors (`bench/vector_workload.st`
states them): `products` the dim products of each vector, `naive` a plain left-to-right sum of
precomputed products, `fsum` CPython's `math.fsum` of the same products, and the three scores. The
runner printed `verified`: every run of both sides reported the same CRC-32 of the results' bytes,
so every product, sum and score is `proto_db`'s to the bit. Times in microseconds, minimum and median
of 5 interleaved runs; nothing is asserted about time.

| dim | op | proto_db us min / median | protoBaseST us min / median | ratio st/py (min) | peak RSS MB py / st |
|---|---|---|---|---|---|
| 8 | products | 8298 / 8788 | 169151 / 173085 | 20.4x | 31 / 413 |
| 8 | naive | 2006 / 2028 | 90532 / 94478 | 45.1x | 27 / 334 |
| 8 | fsum | 2139 / 2259 | 443275 / 468377 | 207.2x | 27 / 474 |
| 8 | ip | 8434 / 8826 | 653086 / 664258 | 77.4x | 27 / 554 |
| 8 | l2 | 10306 / 10893 | 716641 / 731393 | 69.5x | 27 / 578 |
| 8 | cosine | 20571 / 20644 | 1716774 / 1786196 | 83.5x | 27 / 1063 |
| 32 | products | 32169 / 32620 | 444381 / 467272 | 13.8x | 64 / 1135 |
| 32 | naive | 5862 / 5977 | 278608 / 287513 | 47.5x | 47 / 868 |
| 32 | fsum | 7539 / 7910 | 2445678 / 2505955 | 324.4x | 47 / 1856 |
| 32 | ip | 23599 / 24997 | 2916613 / 3032046 | 123.6x | 47 / 2036 |
| 32 | l2 | 27712 / 29318 | 3132586 / 3248288 | 113.0x | 47 / 2144 |
| 32 | cosine | 55337 / 58146 | 8916927 / 9178626 | 161.1x | 47 / 4943 |
| 128 | products | 107690 / 108909 | 1584645 / 1618040 | 14.7x | 197 / 4155 |
| 128 | naive | 21180 / 22011 | 1010019 / 1033946 | 47.7x | 128 / 3092 |
| 128 | fsum | 28192 / 29459 | 10128024 / 10540129 | 359.3x | 128 / 4964 |
| 128 | ip | 83195 / 87900 | 11630306 / 12140643 | 139.8x | 128 / 4966 |
| 128 | l2 | 103367 / 106770 | 13340647 / 13612491 | 129.1x | 128 / 4966 |
| 128 | cosine | 210111 / 214950 | 33496258 / 34064568 | 159.4x | 128 / 4964 |

What the table says, and what it does not:

- **The sum dominates a score.** An `ip` score is the products plus one fsum; the fsum alone takes
  68% (dim 8), 84% (32) and 87% (128) of the `ip` time in protoBaseST, against 25%, 32% and 34% in
  `proto_db`, whose `math.fsum` is C. The correctly rounded sum costs 4.9, 8.8 and 10.0 times a naive
  interpreted sum: the ratio grows with the dimension (more partials per sum).
- **A score per vector** (the minimum divided by 10^4) costs 65, 292 and 1163 us for `ip` at dim 8,
  32 and 128, 72, 313 and 1334 us for `l2`, and 2.63, 3.06 and 2.88 times the `ip` time for cosine (two
  norms and a dot product, three fsums); the scores are 69.5 (`l2`, dim 8) to 161.1 (cosine, dim 32)
  times `proto_db`'s pure-Python scores. An exact search over 10^4 vectors of dim 32 would spend about 3 s in
  the kernel alone; V8 measures searches, and ruling VQ2 decides on those figures whether the protoST
  fsum primitive (Addendum V, 2.2.4) is built.
- **Peak resident set** is not determinant: protoCore keeps memory until it needs it, up to the heap
  budget (`PROTOCORE_HEAP_LIMIT_CELLS`, 80,000,000 cells here), which the dim-128 units reach; it is
  reported, not compared.

**VB0 on protoST 0.15.0, with the fsum primitives** (task VP-adopt; the run above is kept as the
0.14.1 baseline). `RUNS=5 bench/run_query.sh VB0`, measured 2026-11-20 14:42-14:47 UTC on the same
machine, load average 2.95 / 3.34 / 3.36 (1, 5 and 15 minutes) before and 2.64 / 3.17 / 3.30 after;
protoBaseST `2f6ab44` (committed tree), protoST 0.15.0
(`worktrees/pinned-0150/protoST/build_release/protost`, protoCore 3.6.1 per `ldd`, protoIO 0.7.0),
`PBVectorMath usesFsumPrimitive` true; `proto_db` and the data as above. The runner printed
`verified`: every result is `proto_db`'s to the bit, as with the Smalltalk kernel.

| dim | op | proto_db us min / median | protoBaseST us min / median | ratio st/py (min) | 0.14.1 / 0.15.0 (min) | peak RSS MB py / st |
|---|---|---|---|---|---|---|
| 8 | products | 8740 / 9304 | 188261 / 191055 | 21.5x | 0.9x | 31 / 414 |
| 8 | naive | 2168 / 2252 | 97419 / 98238 | 44.9x | 0.9x | 27 / 335 |
| 8 | fsum | 2369 / 2388 | 49839 / 50811 | 21.0x | 8.9x | 27 / 291 |
| 8 | ip | 9359 / 9930 | 171323 / 176481 | 18.3x | 3.8x | 27 / 335 |
| 8 | l2 | 11546 / 11712 | 163151 / 167690 | 14.1x | 4.4x | 27 / 331 |
| 8 | cosine | 21178 / 23966 | 354295 / 387420 | 16.7x | 4.8x | 27 / 431 |
| 32 | products | 33268 / 34371 | 483211 / 509456 | 14.5x | 0.9x | 64 / 1136 |
| 32 | naive | 6451 / 6593 | 288522 / 306205 | 44.7x | 1.0x | 47 / 869 |
| 32 | fsum | 8553 / 8958 | 66501 / 69425 | 7.8x | 36.8x | 47 / 673 |
| 32 | ip | 27924 / 28833 | 205215 / 212894 | 7.3x | 14.2x | 47 / 717 |
| 32 | l2 | 34016 / 34498 | 192865 / 203766 | 5.7x | 16.2x | 47 / 713 |
| 32 | cosine | 63935 / 69025 | 396953 / 410627 | 6.2x | 22.5x | 47 / 813 |
| 128 | products | 113340 / 116277 | 1717960 / 1768144 | 15.2x | 0.9x | 197 / 4156 |
| 128 | naive | 23999 / 24983 | 1090660 / 1136748 | 45.4x | 0.9x | 128 / 3093 |
| 128 | fsum | 31106 / 33546 | 134054 / 137761 | 4.3x | 75.6x | 128 / 2297 |
| 128 | ip | 100361 / 102443 | 298788 / 310040 | 3.0x | 38.9x | 128 / 2345 |
| 128 | l2 | 113650 / 118571 | 297544 / 301457 | 2.6x | 44.8x | 128 / 2337 |
| 128 | cosine | 235901 / 236327 | 597312 / 601554 | 2.5x | 56.1x | 128 / 2441 |

What changed, and what did not:

- **The sum no longer dominates a score.** The primitive fsum of precomputed products costs 0.51,
  0.23 and 0.12 times the naive interpreted sum at dim 8, 32 and 128 (it was 4.9, 8.8 and 10.0
  times). An `ip` score is now one `fsumOfProducts:with:` call, products and sum in C; the `fsum`
  unit (the same sum over Arrays of products) is 29%, 32% and 45% of the `ip` time, and the rest of
  a score is interpreted overhead: the call, the dispatch on the metric and the copy of each
  `PBTuple` vector to an Array (below). A score per vector costs 17.1, 20.5 and 29.9 us for `ip`,
  16.3, 19.3 and 29.8 us for `l2`, and 35.4, 39.7 and 59.7 us for cosine; the scores are 2.5 (cosine,
  dim 128) to 18.3 (`ip`, dim 8) times `proto_db`'s pure-Python scores (69.5 to 161.1 times on 0.14.1).
- **products and naive** run no primitive; their 0.9x to 1.0x against the 0.14.1 run is the noise
  between the two runs, not a regression.
- **PBTuple against Array.** The primitives read Arrays and OrderedCollections directly, any other
  sequence through `size` and `at:`; the indexes hold vectors as `PBTuple`s. Measured on the same
  data, one process per dim, minimum of 5 (`score:query:vector:` over the 10^4 vectors, us): `ip`
  with the `PBTuple`s handed to the primitive 175566, 355939 and 1117629 at dim 8, 32 and 128;
  with each operand copied to an Array first 151814, 176236 and 296936; with Arrays held beforehand
  (no copy, a bound) 107284, 134877 and 234988. Cosine: 529291, 1080980 and 3083632; copied 377236,
  438701 and 578321; bound 323380, 377313 and 498554. `fsumOfProducts:with:` alone, `PBTuple`s
  against Arrays: 77939 against 15954, 264050 against 40180, 1004944 against 168326. The copy is one
  Array per operand per score, and it is a net win at every dim and metric (1.2 to 5.3 times), so
  `score:query:vector:` copies a `PBTuple` or `PBFrozenList` operand to an Array when the primitives
  are in use (`2f6ab44`); the table above is measured with it. A first run without the copy
  (`cd89a2e`, same day) measured `ip` at 160858, 348247 and 1054215 us.
- The figures are one machine's, under a load average near 3; nothing is asserted about time.

**VB3 and VB5, vector index maintenance** (vectors phase task V5). `RUNS=5 bench/run_query.sh VB3
VB5`, measured 2026-11-20 17:11-18:06 UTC on the same machine, load average 2.58 before and 2.37
after (the runner starts only below 3); protoBaseST `880127e` (clean tree), protoST 0.15.0
(`worktrees/pinned-0150/protoST/build_release/protost`, the benchmark binary; the tests of the
same commit pass on the floor, protoST 0.14.1 at `worktrees/pinned-361/protoST/build_release/protost`),
`proto_db` `v2.0.0rc4` on CPython 3.14.6 and glibc 2.43 in its reference mode (numpy and hnswlib
blocked; `tests/interop/.venv-numpy` exists, but `proto_db`'s numpy centroids cannot be verified
against protoBaseST's, DV3, so that mode is not measured). Data: `proto_db`'s clustered set at dim
8 (`bench/py_vector_data.py`); indexes on the element, l2: exact, or `ivf_flat` with nlist 16,
train_iters 10, seed 51 and retrain_growth 1.03 (`bench/_vector_bench.st`). Every run of both
implementations reported the same work, `verified`: rows, commits and a CRC-32 over the elements,
the index counts and, for VB3, every IVF centroid; each run with an IVF index is refused unless the
index retrained past its start. Commits per second are the commits divided by the minimum time over
5 runs (the median is within 3 % of it everywhere):

| unit | proto_db | protoBaseST | peak RSS MB py / st |
|---|---|---|---|
| VB3, 600 + 200 appends, no index | 157.3 | 36.7 | 26 / 1106 |
| VB3, 600 + 200 appends, exact | 132.6 | 16.6 | 36 / 5102 |
| VB3, 600 + 200 appends, IVF (nine retrains, at 618 to 787) | 51.1 | 3.3 | 45 / 5082 |
| VB3, 5000 + 200 appends, no index | 151.9 | 32.2 | 34 / 2480 |
| VB3, 5000 + 200 appends, exact | 126.4 | 15.1 | 64 / 5137 |
| VB3, 5000 + 200 appends, IVF (one retrain, at 5150) | 56.9 | 3.3 | 83 / 5161 |
| VB5, 120 blind writes merged onto 600, exact | 129.7 | 16.2 | 32 / 3929 |
| VB5, the same, IVF (six retrains, at 618 to 719) | 48.7 | 3.2 | 39 / 5082 |
| VB5, the same in a three-member cluster, exact | - | 8.4 | - / 2074 (largest member) |
| VB5, the same in a three-member cluster, IVF (90 s lease) | - | 2.7 | - / 2090 (largest member) |

- **A retrain is the cost.** Each VB3 commit reads the list and appends one vector; with an exact
  index protoBaseST commits 2.2 times slower than with none, `proto_db` 1.2 times. An IVF retrain
  is k-means over every member on the pure-Python path, which protoBaseST runs operation for
  operation: each distance's sum is `sumNonNegative:`, which is the fsum primitive on protoST
  0.15.0 and the Smalltalk msum on 0.14.1 (where it is about 78 % of a distance); the `pow` squares
  (`raisedTo: 2`, a primitive call each) and the boxed Floats they allocate stay in Smalltalk on
  both. That is why VB3's IVF rate is the same at 600 (nine retrains, over 618 to 787 vectors) and
  at 5000 (one retrain over 5150 vectors). One training, `build:` of the VB data at dim 8, nlist 16,
  10 iterations, each size in a fresh process (indicative: single runs, load about 1.6, after the
  fix-round-1 k-means below):

  | | 631 vectors | 696 vectors |
  |---|---|---|
  | protoBaseST, protoST 0.14.1 (the floor) | 7752 ms | 8421 ms |
  | protoBaseST, protoST 0.15.0 (the bench binary) | 2799 ms | 3058 ms |
  | `proto_db`, pure path, `build:` | 193 ms | 214 ms |
  | `proto_db`, pure path, `_kmeans` alone (the reviewer's figures) | 153 ms | 173 ms |
  | `proto_db`, numpy 2.3.5 (its default mode), `_kmeans` alone (the reviewer's figures) | 4.4 ms | 4.3 ms |

  The VB3/VB5 figures above were measured before that fix (V5 fix round 1:
  `kmeans:nlist:iterations:seed:` copies each vector to an Array once, reuses one squares buffer
  and adds the sums in place, the same operations in the same order, so the centroids are the same
  bytes); the review measured that k-means at 3835 ms (631) on 0.15.0 and 9547 ms on 0.14.1. A
  first figure of this section, 10.6 s over 631 and 15.2 s over 696, was 0.14.1, both sizes in one
  process: a retrain gets slower as the process ages (the review timed four in one 0.15.0 process at
  2.3, 2.7, 3.5 and 3.4 s, whatever the size), which made 696 look much dearer than 631.
- **In a cluster a retrain needed a long lease** (until phase 4, Task 8 retired the merge; the
  retrain now runs in the caller's mutator). The merge of a blind write, and its retrain, ran
  in the round's build, under the write permission, which a member believes for a third of the
  lease (the drift margin is two thirds): 667 ms with `proto_db`'s default 2000 ms. A retrain that
  takes longer outlasts its permission at every attempt (a truthful retryable conflict, R121), so it
  never commits. Measured with retrain_growth 1.05 and the default lease (protoST 0.14.1): no member
  of the IVF cluster unit finished its 40 commits within 1700 s, while the exact unit finishes in
  15 s. VB5's IVF cluster unit therefore runs with `leaseDuration` 90000 ms (a 30 s permission;
  `bench/run_query.sh`, `QUERY_VB5_IVF_LEASE_MS`) and an acquire timeout of three leases (the new
  members' startup grace grows to 150 s, untimed): it then commits with no retry in 5 of 5 runs.
  The exact cluster unit, on the default lease, retried 33, 31, 28, 27 and 28 times per 120
  commits. `proto_db`'s own k-means fits the default permission at this size; at a few thousand
  members it would not either. Safety is not affected: a refused attempt writes nothing. A longer
  lease has a price: when the holder of the write permission dies, no member can write until its
  lease and drift margin have passed (with 90 s, two and a half minutes), and a starting member
  grants nothing for the same span. The advice stands until the k-means distance gets a protoST
  primitive (planned for protoST 0.16.0), when the retrain will be measured again against the
  default 667 ms permission. (Measured on 0.16.0 in the run below: the retrain still does not fit,
  so the advice stays, with a sizing rule.)
- The peak resident set of a protoBaseST unit is mostly the heap budget it is allowed
  (`QUERY_HEAP_LIMIT_CELLS`, about 5 GB), which protoCore keeps until it needs it; it is not a
  measure of the working set.

**VB3 and VB5 on protoST 0.16.0, with `proto_db`'s default mode** (task V5, fix round 2).
`RUNS=5 bench/run_query.sh VB3 VB5`, measured 2026-11-21, ending 17:01 UTC, on the same machine,
load average 1.62 before and 3.10 after (the machine was also building other projects at times);
protoBaseST `97e25e4` (clean tree), protoST 0.16.0
(`worktrees/pinned-0160/protoST/build_release/protost`, protoCore 3.6.1 per `ldd`, now the
benchmark binary: its `Float fsumOfPowSquaredDifferences:with:` computes every k-means distance,
DV3), the same data, indexes and verification as the run above. `proto_db` `v2.0.0rc4` ran in
both of its modes: the reference mode (numpy and hnswlib blocked, CPython 3.14.6), whose work every
protoBaseST run equals (`verified`), and its default mode (numpy 2.3.5 in
`tests/interop/.venv-numpy`, CPython 3.14.0), whose counts (contents, members, invalid
occurrences, trained sizes, centroid counts) and, except for VB3's IVF checksum, which covers the
centroids, whole work equal the reference mode's. Its centroids are numpy's and are not compared
(DV3): that column is a timing of the same commits, not of the same training. Commits per second,
the commits over the minimum time of 5 runs (every median within 6 % of it):

| unit | proto_db, reference | proto_db, numpy | protoBaseST | peak RSS MB py / st |
|---|---|---|---|---|
| VB3, 600 + 200 appends, no index | 156.2 | 142.3 | 35.9 | 27 / 1105 |
| VB3, 600 + 200 appends, exact | 133.0 | 119.3 | 16.2 | 36 / 5118 |
| VB3, 600 + 200 appends, IVF | 51.6 | 69.8 | 5.0 | 45 / 5093 |
| VB3, 5000 + 200 appends, no index | 147.3 | 136.6 | 32.1 | 34 / 2484 |
| VB3, 5000 + 200 appends, exact | 129.2 | 108.7 | 15.1 | 64 / 5136 |
| VB3, 5000 + 200 appends, IVF | 57.4 | 75.4 | 5.1 | 83 / 5131 |
| VB5, 120 blind writes merged onto 600, exact | 132.3 | 114.1 | 16.1 | 32 / 3929 |
| VB5, the same, IVF | 50.8 | 73.1 | 4.7 | 39 / 5093 |
| VB5, the same in a three-member cluster, exact | - | - | 8.1 | - / 2074 (largest member) |
| VB5, the same in a three-member cluster, IVF (90 s lease) | - | - | 3.7 | - / 2075 (largest member) |

- **The primitive's gain.** An IVF commit rate rose from 3.3 to 5.0 (VB3 at 600), 3.3 to 5.1 (VB3
  at 5000) and 3.2 to 4.7 (VB5) commits per second against 0.15.0, 2.7 to 3.7 in the cluster
  (these two runs also differ in fix round 1's k-means buffers, which only 0.16.0's run has). The
  units without an IVF index are unchanged (35.9 against 36.7, 16.2 against 16.6: noise of the
  load). `proto_db` commits 10 to 11 times faster than protoBaseST with an IVF index in its reference
  mode, 14 to 16 times with numpy; its default mode is slower than its reference mode where nothing trains (other CPython
  patch release in that venv; not investigated), faster where an IVF index retrains.
- **The retrain against the default permission.** One training, each size in a fresh process
  (`build:` of the VB data, then `_retrained` of the result, which is what a merge crossing the
  threshold runs; dim 8, nlist 16, 10 iterations), measured before the run above under the bench
  marker at load 2.3 rising to 4.0 (indicative: single runs, three at the two VB sizes):

  | members | `build:` | retrain (`_retrained`) |
  |---|---|---|
  | 631 | 2047 to 2151 ms | 1555 to 1636 ms |
  | 696 | 2200 to 2353 ms | 1747 to 1935 ms |
  | 1000 | 3874 ms | 3404 ms |
  | 2000 | 9182 ms | 6941 ms |
  | 5150 | 26535 ms | 19080 ms |

  Per member, the retrain costs 2.5 to 2.6 ms at 631, 2.5 to 2.8 ms at 696, 3.4 ms at 1000, 3.5 ms
  at 2000 and 3.7 ms at 5150: it grows with the size. k-means is about half of a retrain; the rest is rebuilding the members: the store walk (each
  member's order key recomputed, then a sort) about 20 %, the store rebuild about 15 %, and the
  assignment of every member to its list (`listFor:`) about 10 %, the smallest part (the V5 review's
  split at 631 members, each part timed alone, load about 3.5, indicative). A later speed pass
  should start from the store walk. A retrain is still 2.3 to 2.9 times the 667 ms a member believes a permission under
  the default 2000 ms lease, so the long-lease requirement of a cluster that retrains an IVF index
  stays, and VB5's IVF cluster unit keeps its 90 s lease (it retried 0 times in 5 runs; the exact
  unit, on the default lease, 34, 31, 28, 30 and 30). **Sizing rule:** a build must fit in the
  believed permission less the send reserve, a third of the lease less a twelfth, so the lease
  must exceed four times the measured retrain for the index's size. On protoST 0.16.0 at
  dim 8 (nlist 16, 10 iterations) a retrain costs a growing amount per member, 2.5 ms at 631 members
  rising to 3.7 ms at 5150, so up to about 4 ms per member over the measured range: a lease above
  16 ms per member, about 11 s for 700 members and 80 s for 5000, with headroom for load. The lease bounds the write outage after a holder dies,
  which is the price.

**VB1 and VB2, vector search** (vectors phase task V6). `RUNS=5 bench/run_query.sh VB1 VB2`,
measured 2026-11-21, ending 19:58 UTC, on an AMD Ryzen 5 5500U (12 CPUs, Linux 7.0.0-43-generic),
load average 1.78 before and 2.08 after; protoBaseST `09e9d4f` (the clean committed tree), protoST
0.16.0 (`worktrees/pinned-0160/protoST/build_release/protost`), `proto_db` `v2.0.0rc4` in its
reference mode (CPython 3.14.6, glibc 2.43, numpy and hnswlib blocked) and its default mode (column
numpy: numpy 2.3.5, CPython 3.14.0, `tests/interop/.venv-numpy`). Data: `proto_db`'s clustered
benchmark set (seed 51, 16 centres) with 10 query points (`bench/py_vector_data.py`); k = 10; the
records `{ 'i'. 'vec' }` searched through a `PBVectorSearch` (`proto_db`: `VectorSearch`) over the
index's plan, built by the program: the plan both planners build for near(k) on an indexed collection. `-first` is the first query after the
index is built, `-knn` the 10 queries (the first among them again); VB2's `-build` is the
`ivf_flat` build (nlist 100, k-means on 10^4 vectors of dim 32), `-nprobe<p>` the 10 queries on the
same trained index with that nprobe. The runner printed `verified`: every run of every
implementation reported `proto_db`'s first run's work, so VB1's answers are `proto_db`'s in both of
its modes (exact answers do not depend on numpy), and VB2's centroids and answers are those of its
reference mode; its numpy mode trains its own centroids (DV3) and is verified by its counts only.
Recall at 10 against the exact answer, over the 10 queries, was the same in all three: 46 of 100 at
nprobe 1, 85 at nprobe 4, 100 at nprobe 100. Times in microseconds, minimum and median of 5
interleaved runs; nothing is asserted about time.

| id | size | plan | proto_db us min / median | protoBaseST us min / median | ratio st/py (min) | peak RSS MB py / st | proto_db numpy us min / median |
|---|---|---|---|---|---|---|---|
| VB1 | 1000 | d8-cosine-first | 7218 / 7355 | 57825 / 61184 | 8.0x | 25 / 690 | 2359 / 2597 |
| VB1 | 1000 | d8-cosine-knn | 62024 / 67962 | 586644 / 630240 | 9.5x | 25 / 690 | 3148 / 3496 |
| VB1 | 1000 | d8-l2-first | 5699 / 6348 | 41481 / 44389 | 7.3x | 25 / 566 | 1758 / 2411 |
| VB1 | 1000 | d8-l2-knn | 52120 / 55621 | 416098 / 435433 | 8.0x | 25 / 566 | 2291 / 3163 |
| VB1 | 1000 | d32-cosine-first | 10443 / 11806 | 62752 / 64007 | 6.0x | 26 / 775 | 3007 / 3092 |
| VB1 | 1000 | d32-cosine-knn | 100088 / 112890 | 638561 / 661812 | 6.4x | 26 / 775 | 3862 / 3983 |
| VB1 | 1000 | d32-l2-first | 7624 / 8688 | 42381 / 45254 | 5.6x | 26 / 650 | 2945 / 3238 |
| VB1 | 1000 | d32-l2-knn | 72244 / 78409 | 451270 / 452496 | 6.2x | 26 / 650 | 3289 / 3469 |
| VB1 | 10000 | d8-cosine-first | 132369 / 133825 | 597254 / 616935 | 4.5x | 48 / 5092 | 15630 / 16188 |
| VB1 | 10000 | d8-cosine-knn | 900436 / 915571 | 6320614 / 6346510 | 7.0x | 48 / 5092 | 3604 / 3779 |
| VB1 | 10000 | d8-l2-first | 123199 / 124910 | 436108 / 459867 | 3.5x | 48 / 5092 | 15219 / 15500 |
| VB1 | 10000 | d8-l2-knn | 787593 / 801469 | 4461892 / 4727204 | 5.7x | 48 / 5092 | 4482 / 4629 |
| VB1 | 10000 | d32-cosine-first | 173640 / 176979 | 666384 / 675408 | 3.8x | 61 / 5089 | 26370 / 27713 |
| VB1 | 10000 | d32-cosine-knn | 1289632 / 1298917 | 6954950 / 7155001 | 5.4x | 61 / 5089 | 6200 / 6816 |
| VB1 | 10000 | d32-l2-first | 154145 / 164234 | 479321 / 484646 | 3.1x | 61 / 5089 | 27739 / 28208 |
| VB1 | 10000 | d32-l2-knn | 1016612 / 1034286 | 4944847 / 4997425 | 4.9x | 61 / 5089 | 9880 / 10261 |
| VB2 | 10000 | d32-ivf-build | 56686826 / 56950388 | 163933587 / 167256841 | 2.9x | 79 / 5089 | 1245128 / 1312498 |
| VB2 | 10000 | d32-ivf-nprobe1 | 21920 / 22080 | 617364 / 768519 | 28.2x | 79 / 5089 | 11798 / 11945 |
| VB2 | 10000 | d32-ivf-nprobe4 | 144924 / 149445 | 1095917 / 1159150 | 7.6x | 79 / 5089 | 11414 / 11716 |
| VB2 | 10000 | d32-ivf-nprobe100 | 1362887 / 1393694 | 14563864 / 14671563 | 10.7x | 79 / 5089 | 21535 / 22158 |

Observed: protoBaseST's first query costs what every later one costs (no derived cache, DV4),
where `proto_db`'s first query builds its flat snapshot (in the reference mode 1.0 to 1.2 times
a later query at 10^3 and 1.3 to 1.6 times at 10^4; with numpy, its matrix too: 7.5 to 9 times at
10^3, 28 to 43 times at 10^4). An exact
query over 10^4 vectors takes about 0.45 to 0.7 s on protoST 0.16.0: 4.9 to 7.0 times
`proto_db`'s pure-Python search (6.2 to 9.5 times at 10^3) and 500 to 1800 times its numpy
search. The `ivf_flat` build is 2.9 times the pure-Python one, and its probes of 1 and 4
lists take 0.06 and 0.11 s per query. A full probe (nprobe 100) takes about twice an exact search
of the same index size (1.46 s against 0.70 s per query), where `proto_db`'s costs about the same
as its exact search. (Review I1 of task V6 measured the cause: every node a bounded range walk
reached was compared with tuple order keys, and before the first list was read every list was
probed for emptiness; the run below follows the fix.) The peak resident
set of protoBaseST (about 5 GB at 10^4) is protoCore's heap budget being used, not a working set
(memory figures are not a headline).

**VB1 and VB2 after fix round 1 of task V6** (2026-11-22). The same command, data and
implementations as the run above, measured 2026-11-21 23:40 to 2026-11-22 00:17 UTC on the same
machine, load average 2.91 before and 4.20 after (the machine grew busier during the run: the
exact rows are up to 18 per cent slower than in the run above, on both sides, a few unchanged); protoBaseST `605d991`
(the clean committed tree), protoST 0.16.0. The change: a list of the store is read by a walk
bounded on the key's Integer list number instead of tuple order-key compares (the same nodes in
the same order), and the probe order is walked lazily, an empty list skipped as it is reached
instead of every list probed for emptiness before the first is read. The runner printed
`verified`; recall was again 46, 85 and 100 of 100 in all three implementations.

| id | size | plan | proto_db us min / median | protoBaseST us min / median | ratio st/py (min) | peak RSS MB py / st | proto_db numpy us min / median |
| VB1 | 1000 | d8-cosine-first | 7206 / 7830 | 65412 / 72164 | 9.1x | 23 / 677 | 2125 / 2426 |
| VB1 | 1000 | d8-cosine-knn | 64601 / 71960 | 649090 / 687743 | 10.0x | 23 / 677 | 2964 / 3283 |
| VB1 | 1000 | d8-l2-first | 5920 / 6751 | 41772 / 50358 | 7.1x | 23 / 552 | 2478 / 2539 |
| VB1 | 1000 | d8-l2-knn | 56116 / 57051 | 445971 / 497645 | 7.9x | 23 / 552 | 2909 / 3233 |
| VB1 | 1000 | d32-cosine-first | 11409 / 12758 | 71043 / 80317 | 6.2x | 24 / 761 | 3403 / 3528 |
| VB1 | 1000 | d32-cosine-knn | 117568 / 120242 | 737200 / 762394 | 6.3x | 24 / 761 | 4179 / 4439 |
| VB1 | 1000 | d32-l2-first | 8848 / 9236 | 41987 / 44891 | 4.7x | 24 / 637 | 3075 / 3858 |
| VB1 | 1000 | d32-l2-knn | 80905 / 88394 | 447870 / 506858 | 5.5x | 24 / 637 | 3536 / 3946 |
| VB1 | 10000 | d8-cosine-first | 145916 / 159315 | 637732 / 678338 | 4.4x | 46 / 5090 | 17523 / 18679 |
| VB1 | 10000 | d8-cosine-knn | 991296 / 1064982 | 7178765 / 7598329 | 7.2x | 46 / 5090 | 4202 / 4415 |
| VB1 | 10000 | d8-l2-first | 133622 / 156345 | 477171 / 499942 | 3.6x | 46 / 5090 | 17264 / 20089 |
| VB1 | 10000 | d8-l2-knn | 913492 / 929489 | 5012334 / 5256932 | 5.5x | 46 / 5090 | 5145 / 6494 |
| VB1 | 10000 | d32-cosine-first | 191877 / 198957 | 715685 / 738710 | 3.7x | 59 / 5087 | 28399 / 28975 |
| VB1 | 10000 | d32-cosine-knn | 1442574 / 1467884 | 7692983 / 7865632 | 5.3x | 59 / 5087 | 7258 / 7565 |
| VB1 | 10000 | d32-l2-first | 161067 / 168489 | 526005 / 549272 | 3.3x | 59 / 5087 | 30944 / 32275 |
| VB1 | 10000 | d32-l2-knn | 1116438 / 1154995 | 5361926 / 5497977 | 4.8x | 59 / 5087 | 11874 / 12719 |
| VB2 | 10000 | d32-ivf-build | 62846341 / 64271246 | 191839295 / 196962247 | 3.1x | 76 / 5087 | 1627480 / 1730075 |
| VB2 | 10000 | d32-ivf-nprobe1 | 23766 / 25579 | 194128 / 240887 | 8.2x | 76 / 5087 | 12183 / 13260 |
| VB2 | 10000 | d32-ivf-nprobe4 | 151692 / 167521 | 535111 / 681444 | 3.5x | 76 / 5087 | 11797 / 12852 |
| VB2 | 10000 | d32-ivf-nprobe100 | 1499394 / 1588079 | 10769764 / 10789113 | 7.2x | 76 / 5087 | 25151 / 25316 |

Observed: the IVF queries are cheaper; the exact ones do not use the bounded walk. The table's
microseconds cover the 10 queries of each unit; per query, nprobe 1 takes 19 ms instead of 62 ms
(8.2 times `proto_db`'s pure-Python search instead of 28.2 times), nprobe 4 54 ms instead of
110 ms (3.5 times instead of 7.6), and the full probe (nprobe 100) 1.08 s instead of 1.46 s. The
full probe now costs 1.40 times an exact search of the same index size (10769764 against 7692983
microseconds for the 10 queries; it was 2.09 times), where `proto_db`'s costs 1.04 times its own.
The remaining gap is not measured. Candidates only: the per-list collections (one
OrderedCollection per probed list, its `asArray`, and `probed addAll:`; the per-member entry
Arrays are not one, since the exact search builds them too) and the 101 bounded descents (review 1
measured the walks bounded on the list number at about 6 per cent of an exact search, too little
alone for 40 per cent). Nor is what remains at nprobe 1 and 4 against `proto_db` (8.2 and 3.5
times) measured; the interpreted kernel and the store walk, where `proto_db` reads its cached
lists, are candidates only.

**VB4, filtered kNN** (vectors phase task V7). `RUNS=5 bench/run_query.sh VB4`, measured
2026-11-22 08:23 to 08:32 UTC on an AMD Ryzen 5 5500U (12 CPUs, Linux 7.0.0-43-generic), load
average 2.57 before and 3.41 after (4.02 a moment later: the machine grew busier during the run);
protoBaseST `1fd30d8` (the clean committed tree), protoST 0.16.0
(`worktrees/pinned-0160/protoST/build_release/protost`), `proto_db` `v2.0.0rc4` in its reference
mode (CPython 3.14.6, glibc 2.43, numpy and hnswlib blocked; an exact answer does not depend on
numpy, so its default mode is not run). Data: `proto_db`'s clustered benchmark set (seed 51, 16
centres), 10^4 vectors of dim 8 and its 10 query points (`bench/py_vector_data.py`), as the
records `{ 'i'. 's' -> i mod 100. 'vec' }` under an exact l2 index; the condition `s < p` keeps p
per cent of them. `-filtered` is near(k = 10) AND `s < p` planned by each planner (checked first,
untimed, to be one `VectorSearch` whose `'where'` is the condition, ruling R27) and executed;
`-post` is near(k = 10) planned and executed alone, then the condition applied to its 10 rows.
Planning is timed with the execution. The runner printed `verified`: every run of both sides
reported the same rows and the same CRC-32 of the answers' positions, so both answers are
`proto_db`'s. The rows of the 10 queries: 100 for `-filtered` at every selectivity, and 1, 17 and
60 for `-post` at 1, 10 and 50 per cent. Times in microseconds for the 10 queries, minimum and
median of 5 interleaved runs; nothing is asserted about time.

| id | size | plan | proto_db us min / median | protoBaseST us min / median | ratio st/py (min) | peak RSS MB py / st | proto_db numpy us min / median |
|---|---|---|---|---|---|---|---|
| VB4 | 10000 | d8-s01-filtered | 209863 / 214527 | 6401987 / 6539876 | 30.5x | 48 / 5093 | - |
| VB4 | 10000 | d8-s01-post | 894956 / 925393 | 4793909 / 4975721 | 5.4x | 48 / 5093 | - |
| VB4 | 10000 | d8-s10-filtered | 328825 / 343666 | 6632641 / 6883538 | 20.2x | 48 / 5093 | - |
| VB4 | 10000 | d8-s10-post | 864738 / 872740 | 4896461 / 4936969 | 5.7x | 48 / 5093 | - |
| VB4 | 10000 | d8-s50-filtered | 677686 / 698571 | 7943173 / 8400157 | 11.7x | 47 / 5093 | - |
| VB4 | 10000 | d8-s50-post | 865546 / 882906 | 4795003 / 5098400 | 5.5x | 47 / 5093 | - |

Observed, per query (the table's figures divided by 10): the filtered search answers 10 rows at
every selectivity, the post-filter 0.1, 1.7 and 6 on average, so the two do not answer the same
question, and only the filtered one answers near(k) AND P. Both implementations do the same work
for each: the filtered search evaluates the condition on every member of the index and scores
only the members it accepts (`ExactBackend.search`, `PBVectorExact search:`), the post-filter
scores every member. Which is cheaper depends on the ratio of the two costs. In `proto_db` the
filtered search is the cheaper: 21, 33 and 68 ms against 86 to 89 ms for the post-filter. In
protoBaseST it was the dearer: 640, 663 and 794 ms against 479 to 490 ms, 1.3 to 1.7 times the
post-filter, and 11.7 to 30.5 times `proto_db`'s filtered search (the post-filter is 5.4 to 5.7
times). Review 1 of task V7 decomposed the cost per member in single-process probes (load 3 to 5,
figures within about 20 per cent; not a bench): walking the store about 15 microseconds in
protoBaseST (about 0 in `proto_db`, which reads a cached snapshot, DV4), evaluating `s < p` about
47 to 55 against 1.8 (about 28 times), ranking about 43 against 8.6 (about 5 times: the scores
have a primitive, the term evaluator was generic interpreted code). The filtered search wins when
evaluating one member costs less than ranking the members it rejects: 1.8 < 8.6 in `proto_db`, 50
> 43 here, so here it lost at every selectivity. Fix round 1 of task V7 made the term evaluator
cheaper with the same answers (the run below).

**VB4 after fix round 1 of task V7** (2026-11-22). The same command, data and implementations as
the run above, measured 2026-11-22 09:58 to 10:05 UTC on the same machine, load average 2.19
before and 3.13 after; protoBaseST `88c5eea` (the clean committed tree), protoST 0.16.0. The
change: `PBTerm >> matches:` reads its operator once, an Integer's order key is built without a
handler or a fold, and a key path checks the names a record may carry once, when it is built;
every answer is the same (an old-against-new comparison of 377223 evaluations printed the same
bytes). The runner printed `verified`, with the run above's rows and checksums.

| id | size | plan | proto_db us min / median | protoBaseST us min / median | ratio st/py (min) | peak RSS MB py / st | proto_db numpy us min / median |
|---|---|---|---|---|---|---|---|
| VB4 | 10000 | d8-s01-filtered | 203490 / 212512 | 3957297 / 4251096 | 19.4x | 48 / 5093 | - |
| VB4 | 10000 | d8-s01-post | 857910 / 890668 | 4698480 / 4823124 | 5.5x | 48 / 5093 | - |
| VB4 | 10000 | d8-s10-filtered | 314379 / 341253 | 4279142 / 4351815 | 13.6x | 48 / 5093 | - |
| VB4 | 10000 | d8-s10-post | 849991 / 875895 | 4660537 / 4705372 | 5.5x | 48 / 5093 | - |
| VB4 | 10000 | d8-s50-filtered | 651796 / 672604 | 5574189 / 5679563 | 8.6x | 48 / 5093 | - |
| VB4 | 10000 | d8-s50-post | 829676 / 847748 | 4583279 / 4677532 | 5.5x | 48 / 5093 | - |

Observed, per query (the table's figures divided by 10): the filtered search takes 396, 428 and
557 ms against 466 to 470 ms for the post-filter (458 at 50 per cent), so it is now the cheaper at
1 and 10 per cent (0.84 and 0.92 times the post-filter) and still the dearer at 50 (1.22 times),
where it evaluates every member and scores half of them; it was 640, 663 and 794 ms. Against
`proto_db`'s filtered search (20, 31 and 65 ms) it is 19.4, 13.6 and 8.6 times; the post-filter
is unchanged (5.5 times: it evaluates the condition on its 10 rows only). One probe on protoST
0.16.0 (not a bench): evaluating `s < 1` over the 10^4 records took 260 ms instead of 470 ms, about
26 microseconds per member, still about 14 times `proto_db`'s 1.8. With 26 against about 43 to rank
a member, the filtered search saves more than it spends while it rejects more than about 60 per
cent of the members (26 / 43): it does at 1 and 10 per cent, not at 50.

**The full vector comparison (vectors phase task V8, 2026-11-22).** `RUNS=5 bench/run_query.sh
VB0 VB1 VB2 VB3 VB4 VB5`, measured 2026-11-22 11:27 to 13:06 UTC on an AMD Ryzen 5 5500U (12 CPUs,
Linux 7.0.0-43-generic), serially (nothing else of the task running; started with the 1-minute
load below 3), load average 1.44 / 1.89 / 2.60 (1, 5 and 15 minutes) before and 3.05 / 2.85 / 2.91
after (sampled at the two ends only, not during the 100-minute run; a load of 1.4 to 3.1 on 12 CPUs
is not the quiet machine plan Step 1 asks for, and what else ran on the machine is not known);
protoBaseST `a230436` (the clean committed tree), protoST 0.16.0
(`worktrees/pinned-0160/protoST/build_release/protost`, protoCore 3.6.1 of `worktrees/pinned-0160`
per `ldd`, the benchmark binary: every score through the fsum primitives, every k-means distance
through `fsumOfPowSquaredDifferences:with:`). `proto_db` `v2.0.0rc4` ran in both of its modes: the
reference mode (CPython 3.14.6, glibc 2.43, numpy and hnswlib blocked), whose work every
protoBaseST run equals, and its default mode (column numpy: numpy 2.3.5, CPython 3.14.0,
`tests/interop/.venv-numpy`) for VB1, VB2, VB3 and VB5, verified by its counts and, where no
centroid is checksummed, its whole work (DV3). VB4 runs the reference mode only (an exact answer
does not depend on numpy). The data, units and checksums are those of the runs above. The runner
printed `verified`; VB2's recall at 10 was 46, 85 and 100 of 100 (nprobe 1, 4, 100) in all three
implementations; VB5's IVF cluster unit ran with the 90 s lease and retried 0 times in 5 runs, the
exact cluster unit (default lease) 32, 31, 23, 31 and 38 times per 120 commits. Times in
microseconds **summed over the unit's work** (a VB0 unit: 10^4 scored vectors; a VB1 or VB4 `-knn`,
`-filtered`, `-post` unit and a VB2 `-nprobe` unit: 10 queries; a `-first` unit: 1 query; a VB2
`-build`: one build; a VB3 unit: 200 commits; a VB5 unit: 120 commits), minimum and median of 5
interleaved runs; peak resident set per implementation is the largest over its runs; nothing is
asserted about time.

| id | size | plan | proto_db us min / median | protoBaseST us min / median | ratio st/py (min) | peak RSS MB py / st | proto_db numpy us min / median |
|---|---|---|---|---|---|---|---|
| VB0 | 10000 | d8-products | 6855 / 9056 | 173347 / 185071 | 25.3x | 34 / 414 | - |
| VB0 | 10000 | d8-naive | 1980 / 2206 | 91056 / 98078 | 46.0x | 30 / 339 | - |
| VB0 | 10000 | d8-fsum | 2161 / 2356 | 51472 / 53025 | 23.8x | 30 / 290 | - |
| VB0 | 10000 | d8-ip | 8643 / 9924 | 159784 / 174946 | 18.5x | 30 / 335 | - |
| VB0 | 10000 | d8-l2 | 10588 / 12265 | 172019 / 179988 | 16.2x | 30 / 331 | - |
| VB0 | 10000 | d8-cosine | 21060 / 23654 | 340662 / 377007 | 16.2x | 30 / 435 | - |
| VB0 | 10000 | d32-products | 24133 / 27218 | 480192 / 496874 | 19.9x | 68 / 1136 | - |
| VB0 | 10000 | d32-naive | 5840 / 6155 | 286587 / 306270 | 49.1x | 51 / 868 | - |
| VB0 | 10000 | d32-fsum | 7893 / 8362 | 63404 / 68214 | 8.0x | 51 / 672 | - |
| VB0 | 10000 | d32-ip | 26039 / 27762 | 190930 / 197703 | 7.3x | 51 / 716 | - |
| VB0 | 10000 | d32-l2 | 30057 / 30517 | 187570 / 201450 | 6.2x | 51 / 713 | - |
| VB0 | 10000 | d32-cosine | 59433 / 66858 | 394966 / 404832 | 6.6x | 51 / 816 | - |
| VB0 | 10000 | d128-products | 91424 / 97008 | 1679754 / 1696725 | 18.4x | 201 / 4156 | - |
| VB0 | 10000 | d128-naive | 21827 / 23251 | 1049529 / 1089802 | 48.1x | 132 / 3097 | - |
| VB0 | 10000 | d128-fsum | 29336 / 32288 | 134960 / 137851 | 4.6x | 132 / 2297 | - |
| VB0 | 10000 | d128-ip | 92203 / 97824 | 294230 / 298258 | 3.2x | 132 / 2345 | - |
| VB0 | 10000 | d128-l2 | 111195 / 116039 | 277493 / 302188 | 2.5x | 132 / 2337 | - |
| VB0 | 10000 | d128-cosine | 220588 / 232417 | 582368 / 590891 | 2.6x | 132 / 2441 | - |
| VB1 | 1000 | d8-cosine-first | 6627 / 7595 | 58895 / 63312 | 8.9x | 24 / 677 | 2057 / 2657 |
| VB1 | 1000 | d8-cosine-knn | 61076 / 66685 | 611677 / 618955 | 10.0x | 24 / 677 | 2854 / 3173 |
| VB1 | 1000 | d8-l2-first | 6040 / 6388 | 39154 / 40645 | 6.5x | 24 / 553 | 1908 / 2549 |
| VB1 | 1000 | d8-l2-knn | 52853 / 58708 | 402780 / 425423 | 7.6x | 24 / 553 | 2599 / 3209 |
| VB1 | 1000 | d32-cosine-first | 11115 / 11349 | 63110 / 65751 | 5.7x | 25 / 762 | 3040 / 3360 |
| VB1 | 1000 | d32-cosine-knn | 104700 / 110367 | 644898 / 664002 | 6.2x | 25 / 762 | 3684 / 4184 |
| VB1 | 1000 | d32-l2-first | 7758 / 8717 | 44198 / 48935 | 5.7x | 25 / 633 | 3358 / 3444 |
| VB1 | 1000 | d32-l2-knn | 77473 / 78373 | 435317 / 494966 | 5.6x | 25 / 633 | 3574 / 3636 |
| VB1 | 10000 | d8-cosine-first | 134973 / 137827 | 587929 / 693003 | 4.4x | 47 / 5091 | 15189 / 16750 |
| VB1 | 10000 | d8-cosine-knn | 913885 / 948790 | 6330640 / 6383317 | 6.9x | 47 / 5091 | 3515 / 4039 |
| VB1 | 10000 | d8-l2-first | 124094 / 128079 | 441921 / 475060 | 3.6x | 47 / 5091 | 16327 / 16450 |
| VB1 | 10000 | d8-l2-knn | 800978 / 812562 | 4554625 / 4754050 | 5.7x | 47 / 5091 | 4458 / 4892 |
| VB1 | 10000 | d32-cosine-first | 171209 / 183228 | 661035 / 686638 | 3.9x | 60 / 5087 | 26446 / 27316 |
| VB1 | 10000 | d32-cosine-knn | 1287763 / 1378429 | 6924777 / 7027394 | 5.4x | 60 / 5087 | 6719 / 6794 |
| VB1 | 10000 | d32-l2-first | 144414 / 151597 | 477665 / 489945 | 3.3x | 60 / 5088 | 28010 / 29481 |
| VB1 | 10000 | d32-l2-knn | 1029813 / 1051106 | 4990833 / 5056483 | 4.8x | 60 / 5088 | 10473 / 11460 |
| VB2 | 10000 | d32-ivf-build | 58082795 / 59559286 | 172819414 / 175993639 | 3.0x | 77 / 5088 | 1474684 / 1553441 |
| VB2 | 10000 | d32-ivf-nprobe1 | 23046 / 24186 | 186563 / 234631 | 8.1x | 77 / 5088 | 11598 / 12131 |
| VB2 | 10000 | d32-ivf-nprobe4 | 151531 / 155191 | 458393 / 563681 | 3.0x | 77 / 5088 | 11814 / 11869 |
| VB2 | 10000 | d32-ivf-nprobe100 | 1397837 / 1482949 | 9648239 / 10164257 | 6.9x | 77 / 5088 | 22908 / 23191 |
| VB3 | 600 | d8-none | 1311799 / 1332336 | 5797020 / 5854103 | 4.4x | 25 / 1109 | 1438574 / 1456327 |
| VB3 | 600 | d8-exact | 1536511 / 1551914 | 13148741 / 13779561 | 8.6x | 34 / 5118 | 1717853 / 1906684 |
| VB3 | 600 | d8-ivf | 4055560 / 4300202 | 43401866 / 44690271 | 10.7x | 44 / 5092 | 2998420 / 3160283 |
| VB3 | 5000 | d8-none | 1325584 / 1349468 | 6623248 / 6679575 | 5.0x | 33 / 2483 | 1470955 / 1498538 |
| VB3 | 5000 | d8-exact | 1596101 / 1602957 | 14492278 / 14627310 | 9.1x | 63 / 5135 | 1903748 / 1933483 |
| VB3 | 5000 | d8-ivf | 3527658 / 3784142 | 43541052 / 43794666 | 12.3x | 82 / 5138 | 2713799 / 2778473 |
| VB4 | 10000 | d8-s01-filtered | 203582 / 212442 | 3990058 / 4359389 | 19.6x | 48 / 5093 | - |
| VB4 | 10000 | d8-s01-post | 860295 / 888590 | 4775171 / 4854722 | 5.6x | 48 / 5093 | - |
| VB4 | 10000 | d8-s10-filtered | 325535 / 342113 | 4297609 / 4401339 | 13.2x | 48 / 5093 | - |
| VB4 | 10000 | d8-s10-post | 851094 / 893625 | 4651778 / 4802355 | 5.5x | 48 / 5093 | - |
| VB4 | 10000 | d8-s50-filtered | 638304 / 666439 | 5639049 / 5823765 | 8.8x | 48 / 5093 | - |
| VB4 | 10000 | d8-s50-post | 828853 / 849642 | 4692166 / 4784947 | 5.7x | 48 / 5093 | - |
| VB5 | 600 | d8-exact | 916169 / 936031 | 7770469 / 7962942 | 8.5x | 31 / 3924 | 1049513 / 1070374 |
| VB5 | 600 | d8-ivf | 2421297 / 2518957 | 28066516 / 28578355 | 11.6x | 38 / 5092 | 1663984 / 1701882 |
| VB5 | 600 | d8-exact-c3 | - | 15625547 / 16229295 | - | - / 2074 (largest member) | - |
| VB5 | 600 | d8-ivf-c3 | - | 35817441 / 37004420 | - | - / 2075 (largest member) | - |

Observed (each derived figure names its divisor):

- **Exact search** (VB1 `-knn`, divided by its 10 queries): over 10^4 vectors a query takes 633 ms
  (dim 8, cosine), 455 ms (dim 8, l2), 692 ms (dim 32, cosine) and 499 ms (dim 32, l2): 4.8 to 6.9
  times `proto_db`'s pure-Python search, 477 to 1801 times its numpy search (the ratio of the
  minima). Over 10^3 vectors: 40 to 64 ms per query, 5.6 to 10.0 times. The figures agree with the
  V6 run within the load's noise.
- **IVF** (VB2): the `ivf_flat` build over 10^4 vectors of dim 32 takes 172.8 s (one build), 3.0
  times the pure-Python build and 117 times numpy's 1.47 s. Per query (divided by 10): 18.7 ms at
  nprobe 1, 45.8 ms at nprobe 4 and 965 ms for the full probe; the full probe is 1.39 times the
  exact cosine search of the same size (9648239 against 6924777 us, both for 10 queries), where
  `proto_db`'s is 1.09 times its own.
- **Maintenance** (VB3, VB5; commits per second = the unit's commits, 200 or 120, over its minimum
  time in seconds): no index 34.5 (600) and 30.2 (5000) against `proto_db`'s 152.5 and 150.9; exact
  15.2 and 13.8 against 130.2 and 125.3; IVF 4.6 and 4.6 against 49.3 and 56.7 (numpy 66.7 and
  73.7). VB5: exact 15.4 against 131.0, IVF 4.3 against 49.6 (numpy 72.1); in a three-member
  cluster 7.7 (exact) and 3.4 (IVF, 90 s lease). Each IVF rate is 0.35 to 0.5 below the V5 round-2
  run's (4.61, 4.59, 4.28 and 3.35 against 5.0, 5.1, 4.7 and 3.7), at a similar load (that run:
  1.62 before, 3.10 after). The maintenance path did change since (`keyspec.st` in V7's fix round 1,
  `88c5eea`; `avl.st` and `indexes.st` in V6 and V7). An A/B of the sources, outside the bench
  protocol and indicative (one protoST 0.16.0 binary, only the protoBaseST side, the trees
  `6d72eb0`, the V5 round-2 commit, and `a230436`, alternated over 5 rounds, load 2.1 to 6.3), found
  no regression: VB3 600 IVF 4.88 against 4.86 commits per second (200 commits over the minimum of
  40.98 and 41.19 s), VB5 IVF 4.46 against 4.50 (120 over 26.91 and 26.67 s), with the same
  checksums. `6d72eb0` itself ran at 4.88, not its recorded 5.0, so the difference against the V5
  round-2 run is the machine's state on the two days, not the source; what in the machine's state
  differs is not known.
- **Filtered search** (VB4, divided by 10): the filtered search takes 399, 430 and 564 ms per query
  at 1, 10 and 50 per cent against 465 to 478 ms for the post-filter, as in V7's fix-round-1 run.
- **Peak resident set** is mostly protoCore's heap budget (`QUERY_HEAP_LIMIT_CELLS`, about 5 GB),
  kept until needed; it is reported, not compared.

**The same VB0 and VB1 on protoST 0.14.1 (no primitives, the Smalltalk kernel), for ruling VQ2.**
`RUNS=5 bench/run_query.sh VB0 VB1` right after the run above, 2026-11-22 13:06 to 13:45 UTC, the
same machine, load average 2.88 / 2.82 / 2.90 before and 2.24 / 2.87 / 3.07 after; protoBaseST
`a230436`, protoST 0.14.1 (`worktrees/pinned-361/protoST/build_release/protost`, protoCore 3.6.1 of
`worktrees/pinned-361` per `ldd`; `PBVectorMath`'s probes find no primitive, so every sum is the
Smalltalk msum); `proto_db` in both modes as above. The runner printed `verified`: the same answers,
scores and sums to the bit as on 0.16.0 and in `proto_db`. Units as in the table above.

| id | size | plan | proto_db us min / median | protoBaseST us min / median | ratio st/py (min) | peak RSS MB py / st | proto_db numpy us min / median |
|---|---|---|---|---|---|---|---|
| VB0 | 10000 | d8-products | 7884 / 8533 | 174488 / 181186 | 22.1x | 35 / 414 | - |
| VB0 | 10000 | d8-naive | 1976 / 2131 | 94936 / 97029 | 48.0x | 30 / 339 | - |
| VB0 | 10000 | d8-fsum | 2226 / 2397 | 517899 / 535535 | 232.7x | 30 / 491 | - |
| VB0 | 10000 | d8-ip | 8798 / 9371 | 763899 / 812207 | 86.8x | 30 / 599 | - |
| VB0 | 10000 | d8-l2 | 10805 / 11273 | 811182 / 823195 | 75.1x | 30 / 615 | - |
| VB0 | 10000 | d8-cosine | 20650 / 22354 | 2281766 / 2346671 | 110.5x | 30 / 1304 | - |
| VB0 | 10000 | d32-products | 25847 / 26796 | 484883 / 494417 | 18.8x | 68 / 1136 | - |
| VB0 | 10000 | d32-naive | 5830 / 6265 | 291590 / 297778 | 50.0x | 51 / 869 | - |
| VB0 | 10000 | d32-fsum | 8170 / 8322 | 2641776 / 2684689 | 323.4x | 51 / 1868 | - |
| VB0 | 10000 | d32-ip | 25011 / 26453 | 3226875 / 3312041 | 129.0x | 51 / 2072 | - |
| VB0 | 10000 | d32-l2 | 29213 / 30626 | 3438690 / 3523756 | 117.7x | 51 / 2177 | - |
| VB0 | 10000 | d32-cosine | 58417 / 60926 | 10814506 / 10962752 | 185.1x | 51 / 4947 | - |
| VB0 | 10000 | d128-products | 94693 / 97662 | 1702489 / 1754935 | 18.0x | 201 / 4156 | - |
| VB0 | 10000 | d128-naive | 21885 / 22639 | 1070816 / 1105887 | 48.9x | 132 / 3097 | - |
| VB0 | 10000 | d128-fsum | 31001 / 31452 | 11158792 / 11307546 | 359.9x | 132 / 4964 | - |
| VB0 | 10000 | d128-ip | 89876 / 90664 | 12900801 / 13042229 | 143.5x | 132 / 4967 | - |
| VB0 | 10000 | d128-l2 | 107266 / 114453 | 14662298 / 14710796 | 136.7x | 132 / 4967 | - |
| VB0 | 10000 | d128-cosine | 218616 / 228381 | 38601825 / 39508782 | 176.6x | 132 / 4967 | - |
| VB1 | 1000 | d8-cosine-first | 6903 / 7272 | 243703 / 248055 | 35.3x | 24 / 1738 | 2284 / 2555 |
| VB1 | 1000 | d8-cosine-knn | 62357 / 67147 | 2672173 / 2705446 | 42.9x | 24 / 1738 | 3097 / 3279 |
| VB1 | 1000 | d8-l2-first | 5848 / 5952 | 107478 / 119900 | 18.4x | 24 / 929 | 2520 / 2880 |
| VB1 | 1000 | d8-l2-knn | 55175 / 57825 | 1119541 / 1128776 | 20.3x | 24 / 929 | 3361 / 3808 |
| VB1 | 1000 | d32-cosine-first | 10664 / 12186 | 1028079 / 1053133 | 96.4x | 25 / 4959 | 3141 / 3446 |
| VB1 | 1000 | d32-cosine-knn | 101375 / 116696 | 10277285 / 10425575 | 101.4x | 25 / 4959 | 3991 / 4303 |
| VB1 | 1000 | d32-l2-first | 8411 / 9112 | 376807 / 387984 | 44.8x | 25 / 2487 | 3353 / 3455 |
| VB1 | 1000 | d32-l2-knn | 71307 / 79126 | 3825194 / 3961142 | 53.6x | 25 / 2487 | 3696 / 3793 |
| VB1 | 10000 | d8-cosine-first | 134238 / 137294 | 2374214 / 2396825 | 17.7x | 47 / 5090 | 15511 / 16306 |
| VB1 | 10000 | d8-cosine-knn | 912612 / 946962 | 24947190 / 25078922 | 27.3x | 47 / 5090 | 3643 / 3893 |
| VB1 | 10000 | d8-l2-first | 125302 / 135844 | 1050843 / 1125433 | 8.4x | 47 / 5090 | 16087 / 16918 |
| VB1 | 10000 | d8-l2-knn | 824294 / 843421 | 11094980 / 11216994 | 13.5x | 47 / 5090 | 4547 / 4710 |
| VB1 | 10000 | d32-cosine-first | 177618 / 180722 | 9367209 / 9678755 | 52.7x | 60 / 5036 | 25792 / 26366 |
| VB1 | 10000 | d32-cosine-knn | 1299858 / 1346467 | 91809858 / 92500821 | 70.6x | 60 / 5036 | 6323 / 6430 |
| VB1 | 10000 | d32-l2-first | 143335 / 152740 | 3535229 / 3660160 | 24.7x | 60 / 5035 | 27710 / 28844 |
| VB1 | 10000 | d32-l2-knn | 1022072 / 1051087 | 33703686 / 33973167 | 33.0x | 60 / 5035 | 10378 / 10513 |

The primitives' effect, 0.14.1 over 0.16.0 (minima of the two tables): a VB0 score is 4.7 (l2, dim
8) to 66.3 (cosine, dim 128) times faster; an exact query (VB1 `-knn`) 2.4 (l2, 10^4, dim 8) to 15.9
(cosine, 10^3, dim 32) times faster. On 0.14.1 an exact query over 10^4 vectors of dim 32 took 9.18
s (cosine) and 3.37 s (l2) per query (divided by 10), 70.6 and 33.0 times `proto_db`'s pure-Python
search; on 0.16.0, 0.69 s and 0.50 s, 5.4 and 4.8 times.

**Ruling VQ2's computation** (plan Task 10, Step 3; recorded as a measurement: the maintainer
decided the primitive on 2026-11-20, ahead of this task, `docs/decisions.md`, VQ2). For each VB1
unit: the kernel cost per scored vector is VB0's protoBaseST minimum for the same dim and metric
divided by its 10^4 vectors (VB0 times `PBVectorMath score:query:vector:` with a `PBTuple` query and
`PBTuple` vectors; an exact search, `rank:`, made the same call once per member with the query
already copied to an Array once per ranking, so per score only the stored vector was copied; the
V8 review measured the two call shapes within noise of each other, 0 to 20 per cent either way);
an exact query scores every member, so the kernel's time per
query is that cost times n; the measured query time is VB1's `-knn` minimum divided by its 10
queries (and, as a check, the `-first` minimum, one query). Share = kernel per query / measured per
query. VB0 has no unit for n: the per-vector cost is taken at 10^4 for both sizes.

On protoST 0.14.1 (the Smalltalk kernel):

| n | dim | metric | VB0 st score us/vector (min/10^4) | kernel us/query (x n) | VB1 -knn us/query (min/10) | share knn | VB1 -first us (min/1) | share first |
|---|---|---|---|---|---|---|---|---|
| 1000 | 8 | cosine | 228.2 | 228177 | 267217 | 85% | 243703 | 94% |
| 1000 | 8 | l2 | 81.1 | 81118 | 111954 | 72% | 107478 | 75% |
| 1000 | 32 | cosine | 1081.5 | 1081451 | 1027728 | 105% | 1028079 | 105% |
| 1000 | 32 | l2 | 343.9 | 343869 | 382519 | 90% | 376807 | 91% |
| 10000 | 8 | cosine | 228.2 | 2281766 | 2494719 | 91% | 2374214 | 96% |
| 10000 | 8 | l2 | 81.1 | 811182 | 1109498 | 73% | 1050843 | 77% |
| 10000 | 32 | cosine | 1081.5 | 10814506 | 9180986 | 118% | 9367209 | 115% |
| 10000 | 32 | l2 | 343.9 | 3438690 | 3370369 | 102% | 3535229 | 97% |

On protoST 0.16.0 (the primitives):

| n | dim | metric | VB0 st score us/vector (min/10^4) | kernel us/query (x n) | VB1 -knn us/query (min/10) | share knn | VB1 -first us (min/1) | share first |
|---|---|---|---|---|---|---|---|---|
| 1000 | 8 | cosine | 34.1 | 34066 | 61168 | 56% | 58895 | 58% |
| 1000 | 8 | l2 | 17.2 | 17202 | 40278 | 43% | 39154 | 44% |
| 1000 | 32 | cosine | 39.5 | 39497 | 64490 | 61% | 63110 | 63% |
| 1000 | 32 | l2 | 18.8 | 18757 | 43532 | 43% | 44198 | 42% |
| 10000 | 8 | cosine | 34.1 | 340662 | 633064 | 54% | 587929 | 58% |
| 10000 | 8 | l2 | 17.2 | 172019 | 455462 | 38% | 441921 | 39% |
| 10000 | 32 | cosine | 39.5 | 394966 | 692478 | 57% | 661035 | 60% |
| 10000 | 32 | l2 | 18.8 | 187570 | 499083 | 38% | 477665 | 39% |

Outcome:

- **On 0.14.1 the interpreted kernel dominates:** the share is 72 to 118 per cent of a `-knn` query
  (75 to 115 per cent of a `-first` one), above one half on every VB1 unit. The rule would have
  triggered VP on its own, on all eight units. Shares above 100 per cent (dim 32, up to 118 per
  cent at cosine, 10^4) mean the estimate exceeds the measured query; why VB0's per-score cost
  exceeds the in-search one there is not measured (on 0.14.1 no copy is made). It is an estimate of
  the share, not a decomposition, and every unit is far enough above one half for the outcome not
  to depend on it.
- **On 0.16.0 the share falls to 38 to 61 per cent** (39 to 63 per cent of a `-first` query): below
  one half for every l2 unit (38 to 43), still above it for every cosine unit (54 to 61). What
  stays above one half is not the interpreted sum: VB0's `fsum` unit (the primitive sum alone over
  Arrays of products) is 32, 33 and 46 per cent of an `ip` score at dim 8, 32 and 128 (on 0.14.1 the
  interpreted sum was 68, 82 and 86 per cent). The V8 review measured the rest (single-process
  probes on 0.16.0, dim 8, the query already an Array, load about 2; not a bench): a cosine score
  cost 26.4 us and an l2 score 11.5 us, of which the three raw primitive calls, two `sqrt` and the
  stored vector's copy take 6.5 us (the copy 3.1 us); one primitive call through its error wrapper
  (`_primitive:overflow:otherwise:`, an `on: Error do:` and three or four closures) cost 9.9 us
  against 4.6 us for the raw call with the copy. So each wrapped call pays about 5 us, and a cosine
  score makes three wrapped calls, about 15 of its 26 us; one of the three, the query's norm, is the
  same for every score of a query and was recomputed at each (as `proto_db`'s `exact_score` also
  recomputes it). The metric dispatch and the copy are small. Fix round 1 of task V8 removes both
  costs with the same results (`PBVectorMath scorerFor:query:`, the run below).
- **What is not the kernel** (the measured `-knn` query divided by 10, minus the kernel estimate,
  per query): on 0.16.0 it is 23.1 to 27.1 ms at 10^3 and 283.4 to 311.5 ms at 10^4 over the eight
  units (divided by n, about 23 to 31 us per member: the store walk, the entries and the ranking).
  On 0.14.1 it is 30.8 to 39.0 ms at 10^3 except dim 32 cosine (-53.7 ms), and 213.0 and 298.3 ms
  at 10^4, dim 8, against -1633.5 (cosine) and -68.3 ms (l2) at dim 32: negative where the estimate
  overshoots. So it is not compared across the binaries, except at dim 8, l2, 10^4: 298.3 ms on
  0.14.1 against 283.4 ms on 0.16.0.
- The figures are one machine's, at a load average between 1.4 and 3.1; nothing is asserted about
  time.

**After fix round 1 of task V8: one scorer per query** (2026-11-22). The change (`c3428c2`):
`PBVectorMath scorerFor:query:` answers a block that scores many vectors against one query, with
the metric dispatch, the query's copy and, for cosine, the query's norm done once (the norm at the
first score, so a refusal comes at the score where it came before), and the primitives called
directly under one error handler per score; any fsum failure, and operands of unequal sizes, fall
back to `score:query:vector:`. The same sums in the same order, the same `sqrt` and the same
`(dot / nq) / nv`. `rank:`, the IVF probe loop, `listFor:vector:` and `probeOrder:query:` use it.
Evidence of the same results: `tests/unit/vec_math.st` case 17 (written first, and failing on
`doesNotUnderstand: scorerFor:query:`); every one of the 418 score cases of
`tests/conformance/vector_math.st` through the scorer three ways (a first score, a second score of
the same scorer, `PBTuple` operands), with the primitives and with the Smalltalk kernel forced, on
protoST 0.14.1 and 0.16.0; and an old-against-new comparison on protoST 0.16.0 (`a230436` against
the new source, one process each): the answers of exact (cosine, l2, ip) and IVF (cosine, l2;
nlist 54, nprobe 1, 4 and 54) searches over the 10^4 VB vectors plus a zero vector and four scaled
ones, dims 8 and 32, 11 queries each, the IVF centroids, 200 list assignments and every probe order:
the same 251 lines; and the scorer against `score:query:vector:` over 720360 scores (zero query
included): 0 byte differences. (A zero query ties every member. Ties among atoms are ordered by the atom's oid, as in
`proto_db`; a new atom's oid is a random version-4 UUID drawn on first need in both implementations
(ProtoBase D21), so fresh records tie differently in every process in both, with the old source as
with the new, and answers are the same on one database (Addendum V, 2.5). That query is therefore
compared by its scores only; `tests/interop/vector_ties_identical.sh` pins the tie rule against
`proto_db` with injected oids.)

Two runs, serial, under the bench marker, each started with the 1-minute load below 3, on the same
machine as above (load sampled at the ends only; not a quiet machine, other processes unknown):
`RUNS=5 bench/run_query.sh VB0 VB1 VB2 VB4` on 2026-11-22 16:22 to 17:05 UTC, load 2.01 / 3.60 /
4.36 before and 2.08 / 2.91 / 3.19 after, protoBaseST `6479330` (the clean committed tree: the fix
and the rewording above); then, after VB0 gained the scorer units (`1af211c`: `ip-scorer`,
`l2-scorer`, `cosine-scorer`, the same scores through one `scorerFor:query:` made once and timed;
`proto_db`'s side is `exact_score` again, so the checksums are the same scores'), `RUNS=5
bench/run_query.sh VB0` on 17:06 to 17:13 UTC, load 1.98 / 2.69 / 3.09 before and 2.63 / 2.81 /
3.04 after, protoBaseST `1af211c` (clean; the same `src` as `6479330`). protoST 0.16.0
(`worktrees/pinned-0160`), `proto_db` in both modes as above. Both runs printed `verified`; VB2's
recall was again 46, 85 and 100 of 100 in all three implementations. Units as in the first table
of the V8 run (microseconds summed over each unit's work).

VB0 (the second run):

| id | size | plan | proto_db us min / median | protoBaseST us min / median | ratio st/py (min) | peak RSS MB py / st | proto_db numpy us min / median |
|---|---|---|---|---|---|---|---|
| VB0 | 10000 | d8-products | 7410 / 7591 | 166308 / 190962 | 22.4x | 34 / 410 | - |
| VB0 | 10000 | d8-naive | 2013 / 2097 | 92289 / 103131 | 45.8x | 30 / 338 | - |
| VB0 | 10000 | d8-fsum | 2150 / 2201 | 46923 / 48460 | 21.8x | 30 / 290 | - |
| VB0 | 10000 | d8-ip | 9105 / 10139 | 159054 / 174130 | 17.5x | 30 / 334 | - |
| VB0 | 10000 | d8-l2 | 10340 / 10952 | 166501 / 180796 | 16.1x | 30 / 330 | - |
| VB0 | 10000 | d8-cosine | 20726 / 21824 | 326906 / 343219 | 15.8x | 30 / 434 | - |
| VB0 | 10000 | d8-ip-scorer | 9085 / 10283 | 82162 / 84431 | 9.0x | 30 / 294 | - |
| VB0 | 10000 | d8-l2-scorer | 11189 / 11325 | 92860 / 99038 | 8.3x | 30 / 298 | - |
| VB0 | 10000 | d8-cosine-scorer | 20264 / 21167 | 99136 / 107469 | 4.9x | 30 / 298 | - |
| VB0 | 10000 | d32-products | 23698 / 25233 | 469351 / 500373 | 19.8x | 67 / 1115 | - |
| VB0 | 10000 | d32-naive | 5802 / 5917 | 285354 / 295572 | 49.2x | 50 / 868 | - |
| VB0 | 10000 | d32-fsum | 7634 / 7921 | 63309 / 74737 | 8.3x | 50 / 672 | - |
| VB0 | 10000 | d32-ip | 25150 / 27924 | 202190 / 209618 | 8.0x | 50 / 716 | - |
| VB0 | 10000 | d32-l2 | 29521 / 29879 | 185367 / 191367 | 6.3x | 50 / 712 | - |
| VB0 | 10000 | d32-cosine | 59734 / 60679 | 381518 / 384155 | 6.4x | 50 / 816 | - |
| VB0 | 10000 | d32-ip-scorer | 25967 / 26999 | 108716 / 118398 | 4.2x | 50 / 676 | - |
| VB0 | 10000 | d32-l2-scorer | 29041 / 30810 | 108253 / 115398 | 3.7x | 50 / 680 | - |
| VB0 | 10000 | d32-cosine-scorer | 57501 / 58832 | 136877 / 149816 | 2.4x | 50 / 680 | - |
| VB0 | 10000 | d128-products | 90961 / 95344 | 1677509 / 1742987 | 18.4x | 200 / 4080 | - |
| VB0 | 10000 | d128-naive | 22334 / 22559 | 1024827 / 1067026 | 45.9x | 131 / 3097 | - |
| VB0 | 10000 | d128-fsum | 30315 / 30900 | 133693 / 138958 | 4.4x | 131 / 2297 | - |
| VB0 | 10000 | d128-ip | 87812 / 94056 | 288611 / 304066 | 3.3x | 131 / 2344 | - |
| VB0 | 10000 | d128-l2 | 108163 / 110328 | 287601 / 292645 | 2.7x | 131 / 2337 | - |
| VB0 | 10000 | d128-cosine | 210202 / 220838 | 561811 / 619359 | 2.7x | 131 / 2440 | - |
| VB0 | 10000 | d128-ip-scorer | 87957 / 90173 | 216972 / 238640 | 2.5x | 131 / 2305 | - |
| VB0 | 10000 | d128-l2-scorer | 110284 / 115104 | 207740 / 214245 | 1.9x | 131 / 2304 | - |
| VB0 | 10000 | d128-cosine-scorer | 218363 / 223379 | 277321 / 296324 | 1.3x | 131 / 2308 | - |

VB1, VB2 and VB4 (the first run; its VB0 rows, without the scorer units, are left out: they repeat
the second run's score rows within 8.6 per cent on the protoBaseST side and 9.2 per cent on
the `proto_db` side):

| id | size | plan | proto_db us min / median | protoBaseST us min / median | ratio st/py (min) | peak RSS MB py / st | proto_db numpy us min / median |
|---|---|---|---|---|---|---|---|
| VB1 | 1000 | d8-cosine-first | 6974 / 7252 | 35354 / 36148 | 5.1x | 23 / 529 | 2041 / 2872 |
| VB1 | 1000 | d8-cosine-knn | 64359 / 70631 | 378648 / 434425 | 5.9x | 23 / 529 | 2673 / 2750 |
| VB1 | 1000 | d8-l2-first | 6331 / 6571 | 34068 / 38333 | 5.4x | 23 / 525 | 2508 / 2781 |
| VB1 | 1000 | d8-l2-knn | 57290 / 60957 | 355686 / 386971 | 6.2x | 23 / 525 | 3448 / 3624 |
| VB1 | 1000 | d32-cosine-first | 10734 / 11146 | 40112 / 41911 | 3.7x | 24 / 609 | 3205 / 3374 |
| VB1 | 1000 | d32-cosine-knn | 105060 / 109385 | 418612 / 432796 | 4.0x | 24 / 609 | 3927 / 4177 |
| VB1 | 1000 | d32-l2-first | 8022 / 8579 | 38141 / 39404 | 4.8x | 24 / 609 | 3315 / 3584 |
| VB1 | 1000 | d32-l2-knn | 75077 / 78747 | 389218 / 417816 | 5.2x | 24 / 609 | 3523 / 3764 |
| VB1 | 10000 | d8-cosine-first | 137678 / 145357 | 416156 / 438382 | 3.0x | 46 / 5091 | 15660 / 16136 |
| VB1 | 10000 | d8-cosine-knn | 931361 / 974873 | 4293329 / 4493476 | 4.6x | 46 / 5091 | 3561 / 3828 |
| VB1 | 10000 | d8-l2-first | 125450 / 132626 | 416388 / 430983 | 3.3x | 46 / 5091 | 15783 / 15914 |
| VB1 | 10000 | d8-l2-knn | 816237 / 839234 | 4171258 / 4211577 | 5.1x | 46 / 5091 | 4494 / 4698 |
| VB1 | 10000 | d32-cosine-first | 178004 / 182972 | 451420 / 460077 | 2.5x | 59 / 5087 | 26038 / 27557 |
| VB1 | 10000 | d32-cosine-knn | 1386591 / 1416734 | 4661320 / 4877082 | 3.4x | 59 / 5087 | 6140 / 6584 |
| VB1 | 10000 | d32-l2-first | 145400 / 149937 | 442929 / 447064 | 3.0x | 59 / 5087 | 26819 / 28566 |
| VB1 | 10000 | d32-l2-knn | 1023704 / 1111224 | 4525471 / 4621082 | 4.4x | 59 / 5087 | 10226 / 10386 |
| VB2 | 10000 | d32-ivf-build | 58424745 / 59365278 | 139670590 / 145109267 | 2.4x | 77 / 5095 | 1433512 / 1548172 |
| VB2 | 10000 | d32-ivf-nprobe1 | 21959 / 22990 | 116127 / 132360 | 5.3x | 77 / 5095 | 12140 / 12832 |
| VB2 | 10000 | d32-ivf-nprobe4 | 151235 / 153345 | 265997 / 322397 | 1.8x | 77 / 5095 | 11826 / 12419 |
| VB2 | 10000 | d32-ivf-nprobe100 | 1398321 / 1484371 | 5764022 / 6100883 | 4.1x | 77 / 5095 | 22698 / 23695 |
| VB4 | 10000 | d8-s01-filtered | 207332 / 214099 | 4099428 / 4250791 | 19.8x | 47 / 5093 | - |
| VB4 | 10000 | d8-s01-post | 883985 / 907817 | 4238205 / 4276800 | 4.8x | 47 / 5093 | - |
| VB4 | 10000 | d8-s10-filtered | 341450 / 351832 | 4262626 / 4457897 | 12.5x | 47 / 5093 | - |
| VB4 | 10000 | d8-s10-post | 842926 / 877615 | 4205058 / 4372436 | 5.0x | 47 / 5093 | - |
| VB4 | 10000 | d8-s50-filtered | 649864 / 668718 | 5346801 / 5467586 | 8.2x | 48 / 5093 | - |
| VB4 | 10000 | d8-s50-post | 850094 / 898323 | 4255117 / 4408285 | 5.0x | 48 / 5093 | - |

Observed (each derived figure names its divisor):

- **Exact search** (VB1 `-knn`, divided by its 10 queries): over 10^4 vectors a query takes 429 ms
  (dim 8, cosine), 417 ms (dim 8, l2), 466 ms (dim 32, cosine) and 453 ms (dim 32, l2), against
  633, 455, 692 and 499 ms in the V8 run: cosine 1.47 to 1.49 times faster, l2 1.09 to 1.10 times
  (l2 gained only the hoisted dispatch and the single handler); 3.4 to 5.1 times `proto_db`'s
  pure-Python search (4.8 to 6.9 before), 443 to 1206 times its numpy search. Over 10^3 vectors:
  36 to 42 ms per query, 1.54 to 1.62 times faster at cosine and 1.12 to 1.13 at l2. Cosine queries
  now cost about what l2 queries cost.
- **IVF** (VB2): the build takes 139.7 s (one build; 172.8 s in the V8 run: its member assignment,
  `listFor:vector:`, scores every member against the 100 centroids by cosine), 2.4 times
  `proto_db`'s pure-Python build. Per query (divided by 10): 11.6 ms at nprobe 1, 26.6 ms at nprobe
  4 and 576 ms for the full probe (18.7, 45.8 and 965 ms before); the full probe is 1.24 times the
  exact cosine search of the same size (5764022 against 4661320 us, both for 10 queries), where
  `proto_db`'s is 1.01 times its own.
- **Filtered search** (VB4, l2, divided by 10): 410, 426 and 535 ms per query at 1, 10 and 50 per
  cent against 421 to 426 ms for the post-filter (399, 430 and 564 against 465 to 478 before).
- **VB0:** a score through the scorer costs, per vector (the minimum divided by 10^4), 8.2, 9.3 and
  9.9 us (`ip`, `l2`, cosine) at dim 8, 10.9, 10.8 and 13.7 us at dim 32, 21.7, 20.8 and 27.7 us at
  dim 128, against 15.9, 16.7 and 32.7 us at dim 8 through `score:query:vector:` in the same run; a
  cosine score is 2.4 times `proto_db`'s pure-Python one at dim 32 and 4.9 at dim 8.
- **Maintenance** (VB3, VB5) is not re-run: the bench's indexes are l2, where the scorer only
  hoists the dispatch, and the indicative A/B above measured the new tree at 4.93 (VB3 600 IVF) and
  4.48 (VB5 IVF) commits per second against 4.86 and 4.50 for `a230436`, with the same checksums.

**VQ2's share after the fix** (the same computation as in the V8 run, with the kernel cost taken
from VB0's `-scorer` unit, the call an exact search now makes once per member: its minimum divided
by 10^4, times n, over VB1's `-knn` minimum divided by 10 and the `-first` minimum; VB0 from the
second run, VB1 from the first):

| n | dim | metric | VB0 st scorer us/vector (min/10^4) | kernel us/query (x n) | VB1 -knn us/query (min/10) | share knn | VB1 -first us (min/1) | share first |
|---|---|---|---|---|---|---|---|---|
| 1000 | 8 | cosine | 9.9 | 9914 | 37865 | 26% | 35354 | 28% |
| 1000 | 8 | l2 | 9.3 | 9286 | 35569 | 26% | 34068 | 27% |
| 1000 | 32 | cosine | 13.7 | 13688 | 41861 | 33% | 40112 | 34% |
| 1000 | 32 | l2 | 10.8 | 10825 | 38922 | 28% | 38141 | 28% |
| 10000 | 8 | cosine | 9.9 | 99136 | 429333 | 23% | 416156 | 24% |
| 10000 | 8 | l2 | 9.3 | 92860 | 417126 | 22% | 416388 | 22% |
| 10000 | 32 | cosine | 13.7 | 136877 | 466132 | 29% | 451420 | 30% |
| 10000 | 32 | l2 | 10.8 | 108253 | 452547 | 24% | 442929 | 24% |

The share is 22 to 33 per cent of a `-knn` query (22 to 34 per cent of a `-first` one): below one
half on every VB1 unit, cosine (23 to 33) and l2 (22 to 28) alike; it was 38 to 61 per cent on
0.16.0 before the fix and 72 to 118 per cent on 0.14.1. (The V8 run's formula with VB0's
`score:query:vector:` units, the second run's published rows above, would now give 40 to 91 per
cent of a `-knn` query and 40 to 95 per cent of a `-first` one: that call is no longer what a
search makes, so its figure overstates the kernel.) What is not the kernel, per query (the `-knn`
minimum divided by 10, minus the kernel estimate), is 26.3 to 28.2 ms at 10^3 and 324 to 344 ms at
10^4 (divided by n, about 26 to 34 us per member: the store walk, the entries and the ranking), now
67 to 78 per cent of an exact query (`-knn`). The figures are one machine's, at a 1-minute load average
between 1.98 and 2.63 at the two runs' ends; nothing is asserted about time.

### Transaction starts and the space binding

Since the space binding (phase 2 Task 9a, `d33b298`), every `PBDatabase >> newTransaction`
(`PBTransaction _on:`) reads the version's module list (`__currentModules`) and binds the database
(`PBSpaceRegistries >> started:...`), as `proto_db`'s start does (`transactions.py:3136-3146`: the list is read
and `started` called in the `Transaction` constructor, an empty list included). `bench/run_tx_start.sh`
measures that cost: `bench/tx_start.st` starts 1000 transactions on the database `erp` of two spaces written
by `proto_db` rc6 (`bench/build_tx_start_spaces.py`): `plain`, whose database has no `__currentModules` (the
start reads an empty list), and `modules`, chapter M8's database, which lists four modules. Each figure is the
mean of `perf stat -r 3 -e cycles,instructions,task-clock` at 1000 starts less the same at 0 starts (start-up,
loading and opening), divided by 1000; each of the three runs must report its 1000 starts, or the script fails.
"Before" is protoBaseST at `7cc1d82` (`d33b298^`), "binding" at `4a08a67` (the binding as `d33b298` shipped
it), "now" with the list read once per version (decision P2-25), all on protoST 0.17.6 (`/usr/bin/protost`),
measured serially on 2026-12-20 on an AMD Ryzen 5 5500U at a 1-minute load average of 3.3 to 5.8 (the
desktop's steady load; the machine never became idle). Instruction counts hold; cycles and time are
indicative at that load.

Every run of the bench also checks what the starts bound: the space's binding of `erp` and the last
transaction's list (`[]` on `plain`, the four modules on `modules`; none before the binding).

| Space | Loop | Before: instructions | Binding: instructions (added) | Now: instructions (added) |
|---|---|---|---|---|
| `plain` | start | 3.10 M | 4.72 M (+1.62 M, +52 %) | 3.27 M (+0.17 M, +5 %) |
| `modules` | start | 3.10 M | 5.45 M (+2.35 M, +76 %) | 3.25 M (+0.15 M, +5 %) |
| `plain` | start, then read one absent root | 5.16 M | 6.06 M (+0.91 M) | 5.35 M (+0.19 M) |
| `modules` | start, then read one absent root | 4.56 M | 6.16 M (+1.60 M) | 4.75 M (+0.19 M) |

In cycles, a start costs 2.94 M before, 4.44 M with the binding and 3.22 M now (`plain`), and 2.70 M,
6.13 M and 2.76 M (`modules`); about 1.04 ms, 1.54 ms and 1.08 ms of task-clock on `plain`.
After fix round 1 of P2-25 (a `nil` read never kept, copies at the public edges, the bench's binding
check), re-measured the same day against `7cc1d82` at a load average of 5.4 to 5.8: 3.26 M and 3.27 M
instructions per start (+0.16 M and +0.17 M), the same cost within the noise.

Where the binding's 1.6 M to 2.4 M instructions went (`perf stat` of each piece run 300 times in a loop, less
the same at 0, on the bench spaces; `perf record` shows only protoST's interpreter, so the pieces were timed
from Smalltalk). Every start reads its version afresh: the space root, the database root and every node under
them are new stubs, so the lookup of `__currentModules` loaded the roots dictionary and the two or three key
nodes on its path from the storage's atom cache, each a rebuilt envelope with new stubs and the class's load
checks, about 0.39 M instructions per record; the lookup itself, on a loaded dictionary, cost 0.26 M to
0.34 M, half of it the canonical form of the key String (`PBCodec canonical:`, 0.14 M); `PBModuleList >>
names` 0.43 M on the four-module list; and `started:`'s fast path 0.17 M, mostly a return from inside the
block of its compare-and-set loop. The binding table was not the cost.

The fix (decision P2-25) reads the list once per version. A version's roots dictionary is a stored record,
which never changes, at a pointer never reused: protoBaseST's file storage never truncates or rewrites what it
appended, and `proto_db`'s `FileStorage`, which writes the same directory, writes each segment once, created
with `O_EXCL`, and never trims it (`storage/file.py:25-31`; only its `TieredStorage` trims, unpublished tails of
its own, and this port runs no tiered node). So `PBSpaceRegistries >> _listedIn:database:` keeps, per database,
the pointer of the last roots dictionary whose list was read and that list; a start whose version has that
pointer reads nothing, and a start on any other version reads its own list, so a foreign install is seen at the
next start as before. Only a list is kept: a read that answers `nil` (a `__currentModules` that is not registry
state, or a segment that could not be opened at that moment) keeps nothing and is read again at the next start,
as `proto_db` reads at every start. The entry is right whenever it is read, whatever the order of the starts;
nothing depends on timing. The kept Array is shared by the starts on a version and their binding, which only
read it; every public edge (`listedIn:database:`, `PBBinding >> names`, `PBDBError >> listedModules`) answers a
copy. `started:`'s fast path
compares the list by identity first (a version's list is one Array) and no longer returns from inside its
loop. What remains, about 0.15 M to 0.19 M instructions, is the work a start must do to bind as rc6 does:
read the version's roots-dictionary pointer and compare it (0.06 M, of which 0.04 M is reading the field
`objects` again), the binding table's fast path (about 0.05 M) and the version's order key (0.01 M), each a
few dozen protoST sends. The first start on each new version still pays the full lookup, as a first root read
would. The figures are one machine's; nothing is asserted beyond them.

### The semantic read layer

`bench/run_semantic_read.sh` (phase 3 Task 22; decision P3-48) measures the three hot paths of the semantic read
layer on a database `proto_db` v2.0.0rc6 writes (`bench/py_semantic_read_data.py`: the demo's module `acme_sales`,
500 customers, 2000 orders with one to three lines each, seed 20261222). `bench/semantic_read.st` runs each
workload through one model view of the last version (`aSnapshot model`) with 0 calls, 1 call and n calls, each
under `perf stat -r 3 -e cycles,instructions,task-clock`, serially. Every one of perf's runs prints the work it did
(entities read, names' lengths and an exact Decimal total for (a), rows and the exact Decimal sum of the rows' sums
for (b), descriptions with their attributes and constraints for (c)), and the runner checks it against `proto_db`'s
answers for the same version, multiplied out over the calls: every run below was verified. The workloads:

- (a) 10 000 `entityAt:` calls, the customers in turn, each followed by three attribute reads (`name`,
  `credit_limit`, the maintained aggregate `committed`);
- (b) 1 000 runs of `QUESTIONS['widget_units_in_june']` (`docs/kit/semantic/queries.py`: the widget's order lines
  of June 2026, through `order.date`, summed by quantity; QUESTIONS has no grouped tree, decision P3-48);
- (c) 1 000 `describe:` calls, the five types of `acme_sales` in turn.

Measured 2026-12-22 at `63e89b7` (the bench's commit, library unchanged since `393d73e`), protoST 0.17 as installed
in `/usr`, the load average before each measurement between 1.6 and 2.2 (a read-only review agent was working on the
machine). Means of perf's three repetitions:

| Workload | n | load (1 min) | cycles at n | instructions at n | first call (cycles / instructions) | each further call (cycles / instructions / time) |
|---|---|---|---|---|---|---|
| (a) `entityAt:` + 3 reads | 10 000 | 1.71 | 102.19 G | 111.28 G | 3.08 G / 4.72 G | 9.70 M / 10.35 M / 2.6 ms |
| (b) the QUESTIONS query | 1 000 | 2.15 | 928.28 G | 816.32 G | 8.37 G / 11.09 G | 918.75 M / 802.97 M / 249 ms |
| (c) `describe:` | 1 000 | 2.04 | 19.85 G | 21.72 G | 2.93 G / 4.68 G | 14.85 M / 14.00 M / 3.9 ms |

The fixed cost of a run (n = 0: start-up, loading the library, opening the space and the view) is about 2.09 G
cycles and 3.06 G instructions. The first call holds the one-time work of the view's first use (the session verifies
the version's catalog against its modules and builds its model, once per snapshot): about 3 G cycles, the same for
(a) and (c). No call rebuilds the model: a further call costs about 1/300 of the first (a) and 1/200 (c), so the
model build does not dominate (a) or (c) (the cache rule's finding the plan asks about is absent). Query (b) costs
about 0.9 G cycles a run, a hundred times an entity read; why (the path read of `order.date` for each of the
widget's lines, the planner's index over `order.date` or the session's checks before reading) is not isolated, and
is a finding for a follow-up task. The figures are one machine's, indicative only; no comparison with `proto_db` is
made: `proto_db` answers the work, it is not timed.

The final fix wave of phase 3 added (d), 1 000 runs of two `group_by` trees over the orders (by `state`: a count,
and the sum of `total`), the planner's group path, whose counts and exact sums per state the runner checks against
`proto_db`'s rows (finding L273); and (c) now prints the names of each description's attributes and constraints
as a digest the runner checks against `proto_db`'s, not only their counts (finding L278). Both were verified by a
smoke run (`SEMANTIC_READ_SPECS="c:7 d:3"`, 20 customers, 60 orders). The table above was not re-measured: the
wave found no idle window (its own test runs kept the load average between 6 and 13), so the figures keep their
disclosure (finding L276), and (d) has no measured figure yet.

Re-measured at the end of phase 4 (Task 24, 2026-12-26, protoBaseST `aca0585`, protoST 0.19.0, load average 1.1
to 2.2 before each measurement, the desktop's own), every run verified; per further call (cycles / instructions /
time) and the first call (cycles / instructions): (a) 7.77 M / 7.84 M / 2.0 ms and 3.24 G / 5.00 G; (b) 879 M /
719 M / 235 ms and 8.53 G / 11.18 G; (c) 16.3 M / 14.4 M / 4.3 ms and 3.08 G / 4.96 G. (d) ran with 8 calls, not
1 000: a call costs 17.0 G cycles, 23.3 G instructions and 4.7 s (first call 34.6 G / 44.8 G), so 1 000 calls under
`perf stat -r 3` would take about four hours; the default run was stopped in its (d) step and (d) measured alone
(`SEMANTIC_READ_SPECS="d:8"`). Two `group_by` trees over 2 000 orders costing 4.7 s is a finding for a follow-up
task, like (b); why is not isolated.

Re-measured at the end of phase 5 (Task 23, 2026-12-29, protoBaseST `354aea0`, protoST 0.19.3). The load average was
3.3 to 4.3 before each measurement: the desktop and other work on the machine, so it was not idle. Every run was
verified, one workload per command: (a) with 10 000 calls, (b) with 40 instead of 1 000 (one run costs about half a
second, so 1 000 calls under `perf stat -r 3` would take about half an hour), (c) with 1 000, (d) with 8.

| Workload | Each further call (cycles / instructions / time) | First call (cycles / instructions) |
|---|---|---|
| (a) | 6.10 M / 7.28 M / 2.1 ms | 2.78 G / 4.49 G |
| (b) | 540 M / 650 M / 168 ms | 7.03 G / 9.86 G |
| (c) | 9.39 M / 12.05 M / 3.3 ms | 2.85 G / 4.47 G |
| (d) | 13.9 G / 21.2 G / 4.7 s | 26.6 G / 39.9 G |

The two findings stand: (b) costs about ninety entity reads, and (d) costs seconds.

### Semantic writes

`bench/run_semantic_write.sh` (phase 5, Task 23) measures the write side of the semantic layer. `bench/semantic_write.st`
writes a new space whose database `acme` has the demo's module `acme_sales` installed and a company. It then runs n
transactions. Each transaction creates an `acme.sales.Customer` (name, credit_limit i, the company), then updates its
credit_limit to i + 1, and commits. The program runs with 0, 1 and n transactions, each under
`perf stat -r 3 -e cycles,instructions,task-clock`, serially.

Every run reopens its space with a new object space and prints the work it did. The runner checks:
- that the transactions committed, and the exact totals of the n customers' credit limits (n(n + 3)/2);
- that `proto_db` v2.0.0rc6 reads each space (version n + 2, n customers, the same total);
- for the last space, that rc6's verifier accepts it, with identical dumps.

Measured at `354aea0` (protoST 0.19.3, load average 3.0 to 4.0, not idle). The first transaction costs 0.11 to 0.19 G
cycles. The mean cost of each further transaction (two writes and a commit, as cycles / instructions / time) depends on n:

| n | Each further transaction |
|---|---|
| 20 | 185 M / 207 M / 58 ms |
| 200 | 254 M / 272 M / 88 ms |
| 500 | 317 M / 310 M / 104 ms |

These are means over the n transactions of one process, so they mix two causes, isolated in the phase-final fix wave
(final review F1; the probes and figures are in that wave's report). Neither is a cost linear in the extent that
protoBaseST could remove, and neither lies in the semantic layer: the semantic commit checks cost about 1.7 ms and
stay flat, and the same slope appears without semantics, on the code before phase 5.

- **The storage work of a commit grows with the logarithm of the extent, as rc6's does.** A commit writes the path from
  each changed leaf to the root of each persistent tree it changes (the cell map; here also the set the company record
  holds). Counted, the atoms a commit pushes grow from 25 at 100 cells to 41 at 6400, about 5 more per fourfold growth
  (`tests/unit/commit_work_log_growth.st` pins that shape without timing). rc6, counted the same way for the same
  workload (`tests/interop/py_rc6_commit_work.py`, its `FileStorage.push_atom`), pushes the same numbers: 25.25, 30.5,
  36.75 and 41.25 atoms per commit at 100, 400, 1600 and 6400 cells; the test checks the two counts equal. Timed in a fresh
  process over a database built beforehand, the bench's transaction costs 16 ms (create), 6 ms (update) and 34 ms
  (commit) with no customer stored, 25, 6 and 54 ms with 1000, 29, 6 and 66 ms with 4000, and 30, 6 and 65 ms with
  8000: beyond a few thousand records the cost no longer grows.
- **In one long process, allocation slows down with what the process has allocated: a runtime cost.** The same commit
  keeps slowing as one process runs on (a plain commit of the review's probe: 53 ms after 600 commits, 62 to 71 ms
  after 3000, where a fresh process over a database four times larger takes 53 ms), and a fixed loop of 200 000
  `Array new: 4` that does no database work slows with it (107 to about 160 ms; 55 ms in a bare protoST process). It
  reproduces in pure protoST with nothing retained: after millions of writes into freshly created Arrays that are
  dropped, the same allocations take 75 to 128 ms instead of 55, and the collector's sweep takes the extra time. The
  reproduction is `bench/runtime_alloc_slowdown.st` (run by `bench/run_runtime_alloc_slowdown.sh`, with a control
  whose Arrays are dropped unwritten and whose times stay flat; on 0.19.3: 93.7 to 173.6 ms over 3 M dropped writes,
  ratio 1.85, the control 0.98). A `perf record -F 1999` of the same loop, without and after 4 000 000 dropped writes:

  | Symbol | no churn | 4 000 000 dropped writes |
  |---|---|---|
  | `proto::sweep::sweepLoop<false, true, false>` | 9.0 % | 23.8 % |
  | `protoST::ExecutionEngine::runLoop` | 23.2 % | 14.2 % |
  | `std::__introsort_loop<... releaseFinalizedMutableEntries ...>` | 14.0 % | 4.9 % |
  | `proto::ProtoMutableObjectCell::finalize` | 1.2 % | 2.7 % |
  | `proto::sweep::finalizedRefSink` | below 1 % | 2.1 % |
  | `proto::ProtoSparseListImplementation::ProtoSparseListImplementation` | below 1 % | 2.9 % |

  The cause is outside this repository (protoCore's collector, suspected). The reading, not proven: a sweep whose
  cost follows the heap's high-water mark (the churn raises the peak resident set from 148 to 215 MB and leaves it
  there) rather than the live heap, together with the per-cycle cost of retiring the global mutable table's entries
  of the objects that were written once and died. Confirming it needs the collector's own counters: a protoCore
  build with `PROTOCORE_GC_INSTRUMENT` running the reproduction, comparing sweep time and segments visited per cycle
  with the live cells, before and after the churn; the installed build does not carry them. It is to be reported to
  the protoCore and protoST maintainers with that reproduction; nothing has been filed yet, and what is done about it
  awaits the maintainer's decision (see [not-done.md](not-done.md)).

The figures are one machine's and indicative only. No comparison with `proto_db` is made: `proto_db` reads the result,
it is not timed.

### Mutable-table entries per commit

Every mutable object protoST makes is born with an entry in protoCore's global mutable table. The values, not
mutables work ([decisions.md section 7](decisions.md#7-values-not-mutables)) counts those entries per commit, and
lowers them.

**Method** (`bench/mutable_entries/`, run by `bench/run_mutable_entries.sh <warm> <n>`; decisions V-1, V-2):

- the transaction of `bench/semantic_write.st` (create an `acme.sales.Customer`, update its credit limit, commit),
  `warm` times uncounted and then `n` times counted;
- gdb counts the calls of `proto::generate_mutable_ref` per phase; no counting code runs in Smalltalk;
- the oids are seeded by a probe-only redefinition of `_PBOidPool class >> _batch`, so that three runs give the
  same counts (unseeded, the figures spread by several percent);
- the pushes are the `pushAtom:` calls, counted by `count_births.st`;
- a figure is reported only after the workload's self-report was checked: one commit per measured transaction, the
  customers read back through a new space and their exact credit-limit total.

Entries do not depend on the load of the machine; no time is measured.

**Seeded baseline**, protoST 0.19.3 (`libprotoCore.so.5`, protocore 3.7.2), `src` at `93192ca`, 2026-12-30. Per
commit, with the raw totals of the 10 counted commits in parentheses:

| Phase of the transaction | 20 warm-up + 10 (about 30 customers) | 200 warm-up + 10 (about 210 customers) |
|---|---|---|
| `tr semanticSession` | 2.0 (20) | 2.0 (20) |
| create | 1,789.4 (17,894) | 1,994.2 (19,942) |
| update | 801.0 (8,010) | 801.0 (8,010) |
| commit | 3,278.2 (32,782) | 4,474.2 (44,742) |
| between transactions | 129.6 (1,296) | 129.6 (1,296) |
| **total** | **6,000.2** | **7,401.0** |
| pushes | 22.6 (226) | 31.1 (311) |

The 20 + 10 column is asserted, as ceilings, by `tests/unit/mutable_entries.sh`
(`mutable_entries_ceilings.tsv`); single sites have their own ceilings in `tests/unit/mutable_entries_sites.sh`.
Both tests skip without gdb or on a protoST version that has no ceilings. The 200 + 10 column is recorded only.

**After phase 1** (the save path: sites S10, S12, S13, S17, S3, P1, T13), the same method, binary and seed, at
`29bd574`, 2026-12-30. Per commit, raw totals of the 10 counted commits in parentheses; the baseline is above:

| Phase of the transaction | 20 + 10, before | 20 + 10, after | 200 + 10, before | 200 + 10, after |
|---|---|---|---|---|
| `tr semanticSession` | 2.0 (20) | 2.0 (20) | 2.0 (20) | 2.0 (20) |
| create | 1,789.4 (17,894) | 1,706.1 (17,061) | 1,994.2 (19,942) | 1,873.8 (18,738) |
| update | 801.0 (8,010) | 794.0 (7,940) | 801.0 (8,010) | 794.0 (7,940) |
| commit | 3,278.2 (32,782) | 2,385.1 (23,851) | 4,474.2 (44,742) | 3,200.7 (32,007) |
| between transactions | 129.6 (1,296) | 129.6 (1,296) | 129.6 (1,296) | 129.6 (1,296) |
| **total** | **6,000.2** | **5,016.8** | **7,401.0** | **6,000.1** |
| pushes | 22.6 (226) | 22.6 (226) | 31.1 (311) | 31.1 (311) |

The births of protoBaseST's own objects (`count_births.st`) are unchanged at both sizes: phase 1 removes entries
made by protoST around them, not the objects. Per commit, for the whole transaction and the step after it:

| Births per commit | 20 + 10 | 200 + 10 |
|---|---|---|
| `PBFrozenDict` | 94.9 | 132.4 |
| `PBAtomEnvelope` | 69.5 | 95.3 |
| atoms of all classes | 29.1 | 37.0 |
| atoms pushed | 22.6 | 31.1 |

Per site, at 20 + 10. "Measured" is the change of the seeded end-to-end totals in the commit of the task that
changed the site; the rows (the two "of it" rows apart) add up to the difference of the totals (983.4). The two
"of it" rows split Task 2's figure by a probe at `4520b4b` (decision V-22). The estimates are those of the
[design](superpowers/specs/2026-12-30-values-phase-1-3-design.md#9-expected-results):

| Site | Estimate, removed per commit | Measured | Where |
|---|---|---|---|
| S10 + V-16 grammar | ~190 (S10) | 386.8 | create 83.3, update 7.0, commit 296.5 |
| of it: `writerTag:`'s own share | | 199.9 | commit: handler 109.6, grammar 90.3 |
| of it: V-16 `isValidName:` under `checkOpaqueName:` (the check of an application type name, on the write path (the entity writer's create and update) and at commit) | | 186.9 | create 83.3, update 7.0, commit 96.6 |
| S12, format features | ~300 | 323.0 | commit |
| S13, record header | ~220 | 230.0 | commit |
| S17, push facts | ~25 to 45 | 21.6 | commit |
| S3, extra states | ~10 to 15 | 0 | no redundant state build on the save path (V-19) |
| P1, delta plan | ~15 to 25 | 20.0 | commit |
| T13, trace braces | ~9 | 2.0 | commit |
| **Phase 1** | **~750 to 900** | **983.4** | |

P1 and T13 landed in one commit (22.0 together); the split takes the two events the bench commit traces
(`#prepass`, `#candidate`) as T13's share. The figures that fall more than 20 % outside their estimate are
explained in decision V-22.

Still on the commit path: `PBFormat class >> versionOfFeatures:`, sent once by `PBAtomEnvelope >> formatVersion`
for every pushed record (22.6 per commit at 20 + 10). It was measured at 4.00 entries per call on a
three-feature answer (not separately on the bench's records), which would be about 90 entries per commit. No
phase 1 or phase 2 site covers it; it is the phase 3 site `version-of-features` (plan, Task 19a), at 0 entries per
call.

Also still on the commit path, on every `_prepass:`: `PBReadLog >> preconditions` and `ranges` make a brace per
read unit and sort the result to build the delta plan's input. Not measured separately; no phase 1 site covers it.

**After phase 2** (the schema value: sites M1, M2, M3, M4, M5, M7, M13 (memo half), M15, M21, M22), the same
method, binary and seed, at `658d2f7`, 2026-12-31. Per commit, raw totals of the 10 counted commits in parentheses;
"before" is the end of phase 1:

| Phase of the transaction | 20 + 10, before | 20 + 10, after | 200 + 10, before | 200 + 10, after |
|---|---|---|---|---|
| `tr semanticSession` | 2.0 (20) | 2.0 (20) | 2.0 (20) | 2.0 (20) |
| create | 1,706.1 (17,061) | 1,037.1 (10,371) | 1,873.8 (18,738) | 1,204.8 (12,048) |
| update | 794.0 (7,940) | 242.0 (2,420) | 794.0 (7,940) | 242.0 (2,420) |
| commit | 2,385.1 (23,851) | 2,329.1 (23,291) | 3,200.7 (32,007) | 3,144.7 (31,447) |
| between transactions | 129.6 (1,296) | 129.6 (1,296) | 129.6 (1,296) | 129.6 (1,296) |
| **total** | **5,016.8** | **3,739.8** | **6,000.1** | **4,723.1** |
| pushes | 22.6 (226) | 22.6 (226) | 31.1 (311) | 31.1 (311) |

Phase 2 removes 1,277.0 entries per commit at both sizes. From the seeded baseline, phases 1 and 2 together go from
6,000.2 to 3,739.8 (20 + 10) and from 7,401.0 to 4,723.1 (200 + 10). The births per commit (`count_births.st`) are
identical to phase 1's at both sizes (the table above).

Per site, at 20 + 10. "Measured" is the change of the seeded end-to-end totals in the commit of the task that
changed the sites; sites that landed in one commit have one row. The rows add up to 1,277.0:

| Site | Estimate, removed per commit | Measured | Where |
|---|---|---|---|
| M1, M2, one schema per verified key (Task 8) | part of ~100 | 83.0 | create 39.0, commit 44.0 |
| M5, the element map (Task 9) | part of ~100 | 476.0 | create 295.0, update 181.0 |
| M3, M4, end indexes and keyed ends (Task 10) | ~590 (~470 and ~120) | 340.0 | create 188.0, update 152.0 |
| M13 (memo half), M21, M22, the rules of a type (Task 11) | part of ~100 | 249.0 | create 83.0, update 155.0, commit 11.0 |
| M15, the gate (Task 12) | ~110 | ~128 | create and update, 64 per operation |
| M7, the concept cycle stack (Task 12) | part of ~100 | ~1 | commit |
| **Phase 2** | **~700 to 900** | **1,277.0** | |

Task 12 removed 129.0 in one commit (create 64.0, update 64.0, commit 1.0); the split between M15 and M7 is an
attribution, which gives the gate the 64 entries per operation that the stack attribution of the design measured in
it. The figures that fall more than 20 % outside their estimate are explained in decision V-29.

**Re-keyed to protoST 0.20.0** (decision V-32), the same method and seed, `src` at `ca7e576` (no engine change),
`libprotoCore.so.5` from protocore 3.7.2, 2026-12-31. protoST 0.20.0 makes fewer mutable objects for the same
program, so this is a new baseline for the same code, not work of these phases. Per commit, raw totals of the 10
counted commits in parentheses:

| Phase of the transaction | 20 + 10, 0.19.3 | 20 + 10, 0.20.0 | 200 + 10, 0.19.3 | 200 + 10, 0.20.0 |
|---|---|---|---|---|
| `tr semanticSession` | 2.0 (20) | 2.0 (20) | 2.0 (20) | 2.0 (20) |
| create | 1,037.1 (10,371) | 612.9 (6,129) | 1,204.8 (12,048) | 717.0 (7,170) |
| update | 242.0 (2,420) | 133.0 (1,330) | 242.0 (2,420) | 133.0 (1,330) |
| commit | 2,329.1 (23,291) | 1,504.6 (15,046) | 3,144.7 (31,447) | 2,070.2 (20,702) |
| between transactions | 129.6 (1,296) | 76.5 (765) | 129.6 (1,296) | 76.5 (765) |
| **total** | **3,739.8** | **2,329.0** | **4,723.1** | **2,998.7** |
| pushes | 22.6 (226) | 22.6 (226) | 31.1 (311) | 31.1 (311) |

The births per commit (`count_births.st`) are line for line those of the 0.19.3 runs at both sizes, and so are the
pushes: protoBaseST builds and pushes the same objects, and the difference is what the runtime makes around them.
Entries per evaluation on 0.20.0 (`gdb_count.py` over 1,000 evaluations of each idiom; the 0.19.3 figures are the
design's [calibration](superpowers/specs/2026-12-30-values-phase-1-3-design.md#3-baseline-and-how-it-is-measured)
and its section 1):

| Idiom | 0.19.3 | 0.20.0 |
|---|---|---|
| literal Array `#(1 2 3)` | 1 | 0 |
| Association `k -> k` | 1 | 0 |
| a block's captured variables, never assigned after the capture | 1 | 0 |
| exception handler `on:do:` whose blocks assign no captured variable | 1 | 0 |
| a captured variable that is assigned after the capture | 1 | 1 |
| brace, `copy`, `collect:` result, `Object new` | 1 | 1 |
| integer Interval `1 to: k` | not measured | 0 |

How much of each phase's difference each idiom accounts for was not measured.

Per site, entries per call (`tests/unit/mutable_entries_sites.sh`; the other sites are the same on both versions:
`calibrate-brace` 1, `concept-reader` 2, `delta-plan` 75, and 0 for `writer-tag`, `format-features`,
`record-header`, `element-lookup`, `end-index`, `keyed-ends`, `subtypes-aggregates`, `invariants-operands` and
`gate`):

| Site | 0.19.3 | 0.20.0 |
|---|---|---|
| `push-and-cache` | 40 | 28 |
| `trace-off` | 722.18 | 418.18 |
| `second-session` | 35 | 22 |

The ceilings of both files are keyed by `protost --version`. The 0.19.3 rows stay as history; from here on a count
is lowered against the 0.20.0 rows.

**The verified model as a value** (Task 13c, V-30, V-33), same method and seed on 0.20.0: commit goes from 15,046 to
15,036 entries per 10 commits at about 30 customers (1,504.6 to 1,503.6 per commit; total 2,329.0 to 2,328.0) and
from 20,702 to 20,692 at about 210 (total 2,998.7 to 2,997.7); begin, create, update, between, the pushes (226 and
311) and the births are unchanged, and every site keeps its 0.20.0 figure. The 0.20.0 commit ceiling is lowered to
15,036. Which of the commit's reads lost the entry was not measured.

**protoST 0.20.1** (Task 13d, V-34), the same `src` and seed on the installed 0.20.1: commit goes from 15,036 to
15,026 entries per 10 commits at about 30 customers (total 2,328.0 to 2,327.0 per commit) and from 20,692 to 20,682
at about 210 (total 2,997.7 to 2,996.7); begin, create, update, between, the pushes (226 and 311) and the births are
unchanged. Two sites move by one entry per call: push-and-cache 28 to 27 and trace-off 418.18 to 417.18; the
others keep their 0.20.0 figure. The cause visible in the 0.20.1 CHANGELOG is that a `NumericInterval` is born
immutable: a single-element or empty range such as `1 to: 1` is a `NumericInterval`, and 0.20.0 registered each one
as a mutable. push-and-cache saves atoms of one attribute, whose `PBAtomEnvelope >> encode` builds its wire state over
`(1 to: ks size)`, one such range per save. That the commit's and trace-off's entry are the same range was not
isolated. 0.20.0 rows are kept as history; the floor stays at 0.20.0, since nothing in `src` needs 0.20.1.
Task 13c fix round 1 (V-27, V-34) makes the schema's parts and element maps values: create goes from 6,129 to 6,109
and update from 1,330 to 1,320 per 10 commits at about 30 customers (7,170 to 7,150 and 1,330 to 1,320 at about
210); the other phases, the pushes, the births and every site keep their figure. A count with only `entities.st`
taken back to its Task 13d form gives the old figures back, one with only `PBEndIndex`'s file taken back does not.
Task 13c fix round 2 (V-34, V-35) makes the canonical containers, their key index and ids, and the schema value
classes: create goes from 6,109 to 5,298, update from 1,320 to 1,190, commit from 15,026 to 14,490 and between from
765 to 738 per 10 commits at about 30 customers (7,150 to 6,251, 1,320 to 1,190, 20,682 to 20,030 and 765 to 738 at
about 210); begin, the pushes and the births keep their figure; push-and-cache goes from 27 to 26 entries per call,
trace-off from 417.18 to 398.18 and second-session from 22 to 19. Which change saves which entries was not isolated.
Task 13c fix round 3 (V-34, V-35) makes the content of the shared cells, the atom pointer, the handle and the registry
values: create goes from 5,298 to 5,028, update from 1,190 to 1,080, commit from 14,490 to 14,184 and between from 738
to 648 per 10 commits at about 30 customers (6,251 to 5,981, 1,190 to 1,080, 20,030 to 19,639 and 738 to 648 at about
210); begin, the pushes and the births keep their figure; push-and-cache goes from 26 to 25 entries per call and
trace-off from 398.18 to 386.18. Which change saves which entries was not isolated.

#### Maintainer report: values, not mutables

Changes of phase 1 that the maintainer should know of; none changes stored bytes.

- **Storage extension point** (Task 5, ruling C3). A save pushes through `_pushAtom:saving:state:` and no longer
  sends `pushAtom:`. A `PBFileStorage` subclass that overrides only `pushAtom:` to count, trace or gate writes no
  longer sees saves; it overrides `_pushAtom:saving:state:`.
- **Trace observer contract** (Task 6, V-21). A space subclass that overrides `_traceCommit:` receives events only
  if it also answers `isTracingCommits` with true, or the trace is on. Before, it received every event.
- **One refusal text differs** (Task 5, V-20), against the rule that every refusal text stays the same. A record at
  an appended SpaceRoot pointer that passes its CRC but differs from the bytes written (a storage fault) is now
  refused with `... does not hold the bytes of the SpaceRoot written there` instead of the decode's text. The class,
  `PBCorruptionError`, is the same.

## Known protoST limits

Defects found in protoST while building this were fixed in protoST, with a test, and are recorded
in its issue ledger (K14 class and instance methods sharing a slot, K15 deep nesting, K16
subnormal float literals, K17 JSON `\u` escapes, K20 and others). Four more observations were
filed in protoST as S37 to S40 and are fixed in protoST 0.10.0, the version this repository
required then (0.19.0 now); one question is still open and one observation was not a bug:

- **protoST S37, fixed in protoST 0.10.0:** the instance variables a class inherits from an
  imported superclass were not declared when a method of a program's main file was compiled, so
  such a method could not reference them. `PBObject` subclasses defined in a script still use
  `at:` accessors, because that is the design, not because of this defect.
- **protoST S38, fixed in protoST 0.10.0:** `Atom on:` ignored the receiver class, and `swap:`
  bypassed an `Atom` subclass's `#value` override, so a test seam could not intercept an `Atom`
  read.
- **protoST S39, fixed in protoST 0.10.0:** `Atom new swap:` spun forever.
- **protoST S40, fixed in protoST 0.10.0:** a silent hang past the helping cap of 16 nested
  `Future` waits. protoST now grows its worker pool and raises `deadlock: too many nested waits`
  only on provable pool-wide quiescence. protoBaseST's design (ruling R19: no waits inside
  actors) never exercised it.
- **K23 (open question for protoST, not yet filed):** an actor that blocks its worker in a
  `Future` wait can raise `deadlock:` while another actor on that worker waits for it. Whether
  the detection is a false positive is not settled. The pattern that raised it here was a
  publisher backing off inside its actor (now removed, ruling R19). The caller's lock backoff
  that followed is gone too (cluster plan Task 22, CC10: the round runner retries with timers);
  what remains is the committing caller's single wait on its commit's `Future`, nested in
  `ensure:`, which blocks its worker while the worker still serves other actors. **Not reproduced with Futures settled by network
  events** (Task 1 of the cluster plan, 2026-11-13, protoST 0.10.0 on protoCore 3.6.0):
  `tests/week0/k23_network_settled_futures.st` has 64 actors waiting nested (blocking their
  worker) and 64 waiting at the top level of their method on Futures a hub actor hands out and a
  socket reader actor settles; all 128 answer and no `deadlock:` is raised, also with
  `PROTOST_WORKERS=1`. **Limit of that evidence:** the interleaving the check targets (a caller
  already in its second `wait` when the reader settles its Future) is likely but not forced; a
  caller that gets there late waits on a settled Future and cannot show the defect. 40 runs (10 of
  them with one worker) never raised `deadlock:`: an absence of observed failure, not a proof.
  The question stays open, for this pattern too and for the pattern that first raised it.
- **protoST 0.12.0, not yet filed:** `asSortedCollection:` of an empty collection signals "sort:
  needs an Array or an OrderedCollection (use sorted)" (`SortedCollection >> addAll:` sorts the
  receiver, which `sort:` refuses), and `Array new collect:` recurses. protoBaseST sorts with
  `sorted:` and builds with `Array new: n`; the property soak of plan Task 10 found the first, in
  an `in` with no operand ordered by an index key.
- **Module resolution is documented protoST behaviour, not a bug.** The working directory is
  searched before the library, as in Python, so a stray `calendar.st` in the current directory
  shadows the library's calendar module. **Security note:** an untrusted working directory's
  `.st` files replace library modules of the same name. Run protoBaseST programs and tests from a
  trusted directory.
