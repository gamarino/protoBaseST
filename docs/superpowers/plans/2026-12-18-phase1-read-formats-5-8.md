# Phase 1: Read Formats 5 to 8 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** protoBaseST opens, reads and dumps every space `proto_db` `v2.0.0rc6` writes (formats 5 to 8, acceptor log format 3), byte-faithfully and read only, refuses every commit to a space of version 5 or above naming the phase that lifts the refusal, and proves it with rc6's conformance vectors and an rc6 corpus dumped identically by `proto_db`'s `tools/notation.py`.

**Architecture:** Decoding grows in the layers that already exist: the alias table and two new read-only record families (registry 22-23, catalog 24-39, in a new `src/protobase/catalog.st`), two value kinds in `values.st`/`codec.st`/`keys.st`, the envelope key `"p"` in `framing.st`, version marks 5-8 in the segment and root readers, kind-7 entries in the acceptor log. Writing stays format 4: the refusal is placed at commit (spec section 11's choice, decided here: no new open mode). The rc6 vectors are vendored beside the rc4 ones (`tests/conformance/rc6/`), because protoBaseST still speaks protocol 14 and writes format 4, which the rc4 vectors keep testing until phase 4. A second Python environment, pinned at rc6, generates the corpus; the rc4 environment stays for write round trips.

**Tech Stack:** protoST 0.17.x (floor unchanged: 0.17.0; `ByteArray >> base64Encoded`, `String >> base64Decoded`, `lib/kernel/bytes.st:240-248`), protoCore unchanged, `proto_db` `v2.0.0rc6` (`3b81342be694578afee8a8b463ca6eccca1392b7`) under CPython >= 3.12 with msgpack 1.2.4.

**Spec:** `docs/superpowers/specs/2026-12-18-rc6-parity-design.md`, section 6 "Phase 1" (binding acceptance), sections 2.1, 4, 8, 11. Plan `docs/superpowers/plans/2026-12-18-phase0-docs-foundation.md` comes first (its Task 1 names `PBUnknown default` and `PBNoValue default`, which Task 3 here defines).

## What the reference says (read at the tag, cited)

All paths in `ProtoBase` at `v2.0.0rc6`; `FS` = `docs/source/format-spec.rst`.

- Versions: `FORMAT_VERSION = 8` (`proto_db/storage/format.py:62`), `WRITE_FORMAT_VERSION = 4` (:68), `FEATURE_VERSIONS = {parents: 5, registry: 5, catalog: 6, preconditions: 7, semantic_evolution: 8}` (:89), `ROOT_WRITE_VERSION = 7` (:92), `READABLE_FORMAT_VERSIONS = {2..8}` (:291). A segment header or root of another version is `ProtoNotSupportedError` "Unsupported segment format version N" (:346-347) / "Unsupported root format version N" (:467-468). A root of version below 4 is read as 4; a later one keeps its version (:470-471).
- Envelope: keys exactly `{t, oid, s}` or `{t, oid, s, p}`, `p` only for a type whose `_parented` is true (`proto_db/core/atom.py:137-138`, :962-963); parents: a non-empty tuple of non-empty `str` (registry names) or refs to parented atoms, none twice, else `ProtoCorruptionError` (atom.py:1260-1288). Parented types: `DBObject` and opaque atoms (atom.py:645-648, :1402-1403).
- Alias table, append-only (atom.py:261-302; manifest `builtin_type_aliases` has 40 entries; FS "Built-in type aliases"):

| Alias | Type name | Feature (format) | Source |
|---|---|---|---|
| 0-21 | unchanged from rc4 | - | atom.py:262-283 |
| 22 | `proto_db.registry.ModuleList` | registry (5) | format.py:97 |
| 23 | `proto_db.registry.Catalog` | registry (5) | format.py:97 |
| 24 | `proto_db.catalog.SemanticCatalog` | catalog (6) | format.py:101-106 |
| 25 | `proto_db.catalog.Module` | catalog (6) | " |
| 26 | `proto_db.catalog.Extension` | catalog (6) | " |
| 27 | `proto_db.catalog.Entity` | catalog (6) | " |
| 28 | `proto_db.catalog.Relationship` | catalog (6) | " |
| 29 | `proto_db.catalog.Attribute` | catalog (6) | " |
| 30 | `proto_db.catalog.Role` | catalog (6) | " |
| 31 | `proto_db.catalog.Intent` | catalog (6) | " |
| 32 | `proto_db.catalog.Constraint` | catalog (6) | " |
| 33 | `proto_db.catalog.Expression` | catalog (6) | " |
| 34 | `proto_db.catalog.IntentRecord` | catalog (6) | " |
| 35 | `proto_db.catalog.Attribution` | semantic_evolution (8) | format.py:111-113 |
| 36 | `proto_db.catalog.Statement` | semantic_evolution (8) | " |
| 37 | `proto_db.catalog.ValidationReport` | semantic_evolution (8) | " |
| 38 | `proto_db.catalog.Migration` | semantic_evolution (8) | " |
| 39 | `proto_db.catalog.Enumeration` | semantic_evolution (8) | " |

- Catalog record fields, in written order, with the required ones (`proto_db/catalog/atoms.py`): SemanticCatalog :324 (req. modules, module_set, entities; optional `code_entities`, `enumerations`, `code_enumerations`); Module :343 (req. name, version); Extension :360 (req. module, extends); Entity :375 (`_ENTITY_FIELDS` :217 + `_ENTITY_TAIL` :219 with `validity` before `ext`; req. type_name); Relationship :390 (req. type_name, roles; `identified`, `validity`); Attribute :412 (`_ATTRIBUTE_FIELDS` :226; req. name, kind); Role :429 (`_ROLE_OWN` :234; req. name, target, cardinality); Intent :438 (req. name); Constraint :456 (req. name, scope, expression); Expression :467 (req. ast); IntentRecord :479 (req. intent, target, arguments, transaction); Attribution :503 (agent, on_behalf_of, activity, source, ext; req. agent); Statement :558 (req. id, kind, subject, status, transaction, sequence); ValidationReport :629 (req. rule, kind, version, checked, conforming, exempted); Migration :682 (req. op, state); Enumeration :719 (req. name, values). The fields that make a catalog record format 8 (`_EVOLVED_FIELDS`, format.py:137-149), the Extension entity-map rule (:150-152), roles with a non-legacy cardinality or `binding = "lineage"` (:153-159), and `_ABSENCE_TAGS` (:163) decide `payload_features` (:171-205). **Required fields are checked by `_CatalogRecord.__init__` only (atoms.py:250-262), not when a record is loaded**: a reader that loads catalog records checks them in the semantic layer (atoms.py:751-920, `from_atoms`), which is phase 3. Phase 1 decodes them as Python's `Atom` load does.
- Values: `@unknown` and `@novalue`, body the integer 0, valid only as the direct value of a record attribute; inside a list, tuple or map, or a body other than int 0: `ProtoCorruptionError` on read (`proto_db/core/codec.py:23-24`, :51-56, :731-739, :772-775); refused on write as a root, cell, collection element/key/value (`proto_db/values.py:532-541`). Rank order: `MISSING < None < bool < number < str < bytes < date < time-naive < time-aware < datetime-naive < datetime-aware < timedelta < UUID < tuple < atom < mutable handle < UNKNOWN < NO_VALUE` (values.py:9-11); ranks 16 and 17, payload 0 (values.py:127, :769-772); hashed by `_feed_hash` like any int payload (values.py:868-900). Every comparison with either is false (`proto_db/query/terms.py:282-289`); a comparison operand that is one is refused (terms.py:144-148); a key path giving one extracts MISSING (`proto_db/indexing/keyspec.py:229-245`). Notation: `{"unknown": true}`, `{"no_value": true}` (`proto_db/tools/notation.py`, `_describe_leaf`).
- Notation kinds: `registry` for ModuleList/Catalog, `catalog` for the 16 catalog types, `parents` beside `attrs` for a record with parents (`tools/notation.py`, `_shape` and `_with_attrs`). `tools/` changed rc4->rc6 only in `notation.py` (11 lines); `verify.py` is unchanged.
- DatabaseRoot gains optional `attribution`, a ref to an Attribution; absent means unknown; a non-Attribution is `ProtoCorruptionError` when read; the fields come from `Attribution.as_dict` with `attribution_problem` (FS "Space and database roots"; `proto_db/transactions.py:586-597`; atoms.py:506-532).
- Acceptor log: framed-log versions 2 and 3 are read; kind 7 = `kind (u8) | storage format version (u16 LE) |` an entry of kind 1, 2, 5 or 6; version <= 4, another wrapped kind, or an entry of 3 bytes or fewer: `ProtoCorruptionError`; an unread version: `ProtoNotSupportedError` (FS "Framed log files", "The acceptor log (kind ROOT)", rows 7; `proto_db/cluster/rootlog.py:154-168`, :252-279). Manifest `cluster.roots_log_v5`: `log_version` 3, two kind-7 entries of version 5, `loaded.version` 5.
- Snapshot references: `encode_ref` packs `{"v": 1, "kind", "db", "origin", "root": [segment 16 bytes, offset]}` plus extra fields in the codec's wire form (`proto_db/query/pager.py:43`, :59-67); `decode_ref` (:70-98) refuses anything malformed with `ProtoReferenceError`, accepts kinds `snapshot` and `pager`, decodes extra fields and loads every atom they name. `snapshot_at` also takes the base64 text of a ref, decoded with `validate=True`; text that is not base64 is `ProtoReferenceError` "Malformed snapshot reference: text that is not base64" (`transactions.py:528-537`, :2873-2893).
- rc6 vectors: `vectors.sha256` digest `dbba65a25816e0da5a5b462f673868c5b36077fa052ccadaff0733cb28f357dd` (FS "Format stability"), 250 lines; directories `attribution catalog cluster database framing invalid legacy parents polyglot registry reports rules unknown values`, plus `../manifest.json`, `../concurrency_scenarios.json` and `../frozen/v6-catalog{.json,/…}`. Changed from rc4 (so the rc4 copy cannot be replaced in place): every `cluster/messages/*.frame` (protocol 17), `database/`, `legacy/`, `parents/`, `polyglot/`, `registry/`, four `invalid/message-*.bin`, `invalid/root-version-6.bin` and `segment-version-6.bin` replaced by `-9`. Manifest sections new in rc6: `catalog_database`, `attribution_database`, `unknown_database`, `statements`, `migrations`, `promote_note`, `data_extensions`, `uml`, `keys_lifecycles`, `identity_validity`, `lineage`, `rules_database`, `reports_database`, `expressions`; new values `unknown`, `novalue`; new invalid `value-unknown-not-zero`, `value-novalue-not-zero`, `value-unknown-in-a-list`, `value-novalue-in-a-tuple`, `value-unknown-as-a-map-key`, `root-version-9`, `segment-version-9`. The manifest also names `catalog_model.json` and the other `*_model.json` files (inputs of the canonical-form vectors), which `vectors.sha256` does not list.

**Not confirmed while planning** (each is checked by the step named): whether `proto_db.tools.verify` describes a database whose `__currentModules` lists modules when no `modules_mapping` is given (Task 11, Step 1); whether every `examples/tutorial` script runs with `MemoryStorage` replaced by a `FileStorage` (Task 11, Step 3); whether protoST's `String >> base64Decoded`, documented "stricter than CPython's" on a final group with nonzero pad bits, refuses text `b64decode(validate=True)` accepts (Task 9, Step 1).

## Global Constraints

- `ProtoBase` is read only, at `v2.0.0rc6`; protoCore and protoST are not changed; a need goes to the maintainer as a proposal (spec 4).
- Byte claims need a vector or a round trip in a test, else the text says "not verified" (spec 3.3).
- protoBaseST writes format 4 only in this phase. Every commit that writes to a space whose root is version 5 or above, and every `newDatabase:` there, is `PBNotSupportedError` with exactly the text of `PBFormat writeRefusalFor:` (Task 8): it names the root version and "phase 4 of the rc6 parity programme (the precondition model, protoBaseST 0.6.0)". Writes to version-4 spaces work as today.
- A space at version 9 (segment, root, log entry) is `PBNotSupportedError` whose text contains the number 9.
- Names: the `PB` prefix and the house style (class comment at the top of each module, immutable objects built by a class-side constructor and `_set...` once, `PBDBError` subclasses). Product name `proto_db`, never "ProtoDB".
- Documentation is updated in the task that changes the behaviour: `docs/reference.md` (new API), `docs/deviations.md` ("Reading", "Conformance vectors"), `docs/not-done.md`, `CHANGELOG.md` `## Unreleased` under `### Reading formats 5 to 8 (rc6 parity, phase 1)`.
- TDD: the failing test first, its failure recorded in the commit body. Each task runs its own tests; the full suite runs once in Task 12, without `--audit` (no timer is touched; if Task 7 changes `src/protobase/cluster/` beyond `rootlog.st` and `tier.st`, the audit runs too).
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No `rm -rf`, `git clean`, `pkill`; temporary files in the scratchpad (tests use `mktemp -d` under `trap`, as today).

## Review Focus

1. A format-4 write that would carry a phase-1 value: a record attribute set to `PBUnknown default` or `PBNoValue default`, a record with parents, or a record of a type of alias 22-39, saved into a version-4 space. Expected: refused before anything is written (`PBNotSupportedError` naming format 8, 5, or the type's format), never a format-4 record holding a format-8 value. Test in Task 3 (values) and Task 2 (catalog types), Task 4 (parents).
2. A race: `proto_db` upgrades a version-4 space to version 7 between a protoBaseST transaction's start and its publish. Expected: the publish refuses under the root lock with the Task-8 text, and the version-7 root is never replaced by a version-4 one. Test in Task 8 (`write_refused_race.st`, the root rewritten by the test between commit and publish through a test seam).
3. Hash and order of the new ranks have no rc6 vector (the `hashes` and `order` sections are unchanged in count). Expected: `PBKeys hashKey:` of both equals `proto_db`'s `hash_key`. Test in Task 3 against values computed by the rc6 venv when present (`tests/interop/rc6_absence_hashes.sh`, exit 77 without it) plus constants pinned in `tests/unit/absence_values.st` from one recorded run.
4. A snapshot reference forged or from another database: base64 text that is not base64, a msgpack body of another `v` or kind, a 15-byte segment, an origin of another database. Expected: `PBReferenceError` with `proto_db`'s texts. Test in Task 9.
5. A query over a version-8 collection whose element holds `UNKNOWN` in an indexed field: an index plan and a scan agree (the key reads as MISSING; every comparison with the value is false). Test in Task 3 (`tests/unit/absence_in_queries.st`).

---

## File Structure

| Path | Responsibility | Task |
|---|---|---|
| `tests/conformance/fetch_vectors.sh` | gains `rc6` mode: vendors into `tests/conformance/rc6/` | 1 |
| `tests/conformance/rc6/` | vendored rc6 data only: `manifest.json`, `vectors.sha256`, `README.md`, `.gitattributes`, `vectors/`, `frozen/`, `concurrency_scenarios.json`, `*_model.json` | 1 |
| `tests/conformance/_vectors.st` | `Vectors edition:` (rc4 default, rc6), alias-table check per edition | 1 |
| `tests/conformance/rc6_sections.tsv`, `rc6_sections.sh` | every manifest section with the phase that checks it | 1 |
| `src/protobase/registry.st` | alias table 0-39, `registryAliases`, `catalogAliases`, `evolutionAliases` | 2 |
| `src/protobase/catalog.st` (new) | `PBModuleList`, `PBRegistryCatalog`, `PBCatalogRecord` and its 16 subclasses, read only | 2 |
| `src/protobase/format.st` (new) | `PBFormat`: readable versions, the write floor, features of a payload, the write refusal text | 2, 5, 8 |
| `src/protobase/values.st`, `codec.st`, `keys.st`, `terms.st`, `keyspec.st` | `PBUnknown`, `PBNoValue`; codec, ranks, comparisons, extraction | 3 |
| `src/protobase/framing.st`, `registry.st`, `records.st` | envelope `p`, parents on records and opaque atoms | 4 |
| `src/protobase/framing.st`, `store.st` | versions 2-8 read, 9 refused | 5 |
| `src/protobase/notation.st`, `roots.st`, `space.st` | notation kinds `registry`, `catalog`, `unknown`, `no_value`, `parents`; DatabaseRoot `attribution` | 6 |
| `src/protobase/cluster/log.st`, `cluster/rootlog.st`, `cluster/tier.st` | log format 3, kind 7 | 7 |
| `src/protobase/space.st`, `publisher.st`, `transactions.st` | the write refusal | 8 |
| `src/protobase/space.st`, `transactions.st` (`PBSnapshotRef` in `space.st`) | refs as bytes and text | 9 |
| `tests/interop/setup_venv_rc6.sh`, `env_rc6.sh` | the pinned rc6 environment `tests/interop/.venv-rc6/` | 10 |
| `tests/interop/py_rc6_corpus.py`, `py_rc6_dump.py`, `_st_rc6_dump.st`, `rc6_corpus_dumps.sh` | the corpus and the dump comparison | 11 |

Directories the runner prunes: `tests/run_tests.sh` prunes `.venv`, `.venv-numpy`, `out`, `fixtures`; Task 10 adds `.venv-rc6` to that list and `tests/interop/setup_venv_rc6.sh`, `tests/interop/env_rc6.sh` to `TOOLING`. `tests/conformance/rc6/` holds no `.st` or `.sh` file, so nothing there runs.

---

### Task 1: Vendor the rc6 vectors beside the rc4 ones

**Files:**
- Modify: `tests/conformance/fetch_vectors.sh` (an optional first argument `rc6`; default behaviour unchanged), `tests/conformance/_vectors.st` (editions), `tests/conformance/README.md` (protoBaseST's own notes section, if present; else `docs/deviations.md#conformance-vectors`)
- Create: `tests/conformance/rc6/` (by running the script), `tests/conformance/rc6_sections.tsv`, `tests/conformance/rc6_sections.sh`, `tests/conformance/rc6_vectors_listed.st`
- Docs: `docs/deviations.md` ("Conformance vectors": two editions and why), `CHANGELOG.md`

**Interfaces:**
- Produces: `Vectors edition: 'rc6'` (class side; answers the receiver; resets the cached manifest; files are then read under `rc6/`, the pinned digest is rc6's, and the alias check is equality with `PBTypeRegistry builtinNames` once Task 2 lands, a prefix check before); `Vectors edition` answers `'rc4'` or `'rc6'`. Every existing call (`manifest`, `bytesOf:`, `copySpace:`, `copySegments:`, `segmentsOf:`) honours the edition. Tests of rc6 sections are `tests/conformance/rc6_*.st` and start with `Vectors edition: 'rc6'.`
- Produces: `rc6_sections.tsv`, columns `section<TAB>phase<TAB>checked by`, one row per top-level manifest key except `about`, `versions`, `builtin_type_aliases`. Phase-1 rows name their test file. Planned rows: `values values_read_not_rewritten values_decode_only values_depth invalid order hashes exact_tokens atom_hashes atom_tokens framing database legacy_database polyglot_database parents_database registry_database catalog_database attribution_database unknown_database rules_database reports_database identity_validity lineage` -> phase 1; `statements migrations promote_note data_extensions uml keys_lifecycles` -> phase 1 for their record files (`record`, `record_value`, `lifecycle-attribute-record`, `enumeration-record`) and phase 3 for `canonical`, split as two rows `statements.record_value 1 ...` / `statements.canonical 3 -`; `expressions` -> 3; `cluster` -> 1 for `segment`, the four logs and `roots_log_v5`, 4 for `messages` (protocol 17); `concurrency_scenarios.json` -> 4; `frozen/v6-catalog` -> 1 (read and dumped) and 4 (its upgrade).

- [ ] **Step 1: Failing checks.** Write `rc6_sections.sh` (`python3 -I`: every manifest key of `rc6/manifest.json` and every listed sub-key above has exactly one row per phase; a phase-1 row names an existing test file that contains the section name; exit 77 when `rc6/manifest.json` is absent and `PROTOBASE_REPO` was not given) and `rc6_vectors_listed.st` (`"EXPECT: rc6 vectors 250 listed, digest ok"`: `Vectors edition: 'rc6'; manifest` loads, and the count of listed lines is 250). Run `tests/run_tests.sh tests/conformance/rc6_sections.sh tests/conformance/rc6_vectors_listed.st`. Expected: the first SKIPs (77), the second FAILs (no `rc6/vectors.sha256`).
- [ ] **Step 2: Extend `fetch_vectors.sh`.** `fetch_vectors.sh` keeps `TAG=v2.0.0rc4`, its digest and its destination. `fetch_vectors.sh rc6`: `TAG=v2.0.0rc6`, `PINNED=dbba65a25816e0da5a5b462f673868c5b36077fa052ccadaff0733cb28f357dd`, destination `tests/conformance/rc6/`; it checks every listed path, including the `../` ones (`../manifest.json`, `../concurrency_scenarios.json`, `../frozen/...`), and that `vectors/` holds no unlisted file; copies `manifest.json vectors.sha256 README.md .gitattributes concurrency_scenarios.json *_model.json`, `vectors/` and `frozen/`. The `*_model.json` files are copied unpinned (not in `vectors.sha256`): the script prints their SHA-256 and `rc6_vectors_listed.st` pins those seven digests as constants taken from this run.
- [ ] **Step 3: Editions in `_vectors.st`.** Implement `edition:`; the rc4 alias check becomes "the manifest's list equals the first N names of `PBTypeRegistry builtinNames`" (append-only, D51), rc6's equality once Task 2 lands (until then the rc6 check is the same prefix rule; Task 2 Step 4 tightens it).
- [ ] **Step 4: Vendor and run.** `tests/conformance/fetch_vectors.sh rc6` (expected: `digest ok (250 listed files)`), write `rc6_sections.tsv`, run Step 1's command. Expected: PASS, PASS. Also `tests/run_tests.sh tests/conformance` (expected: every rc4 test unchanged).
- [ ] **Step 5:** Docs (deviations "Conformance vectors": two editions; rc4 stays for protocol 14 and format-4 writes until phase 4). Commit `Phase 1: vendor the rc6 conformance vectors beside rc4's`.

### Task 2: The alias table 22-39 and the read-only record types

**Files:**
- Modify: `src/protobase/registry.st` (`_builtinTable` 40 names, `builtinCount` 40; `registryAliases` `#(22 23)` kept; new `catalogAliases` `(24 to: 34)`, `evolutionAliases` `(35 to: 39)`; `register:` accepts the classes of `catalog.st` for those names; header comment "the 40 built-in aliases"), `src/protobase/framing.st` (`PBAtomEnvelope >> encode`: the refusal covers every alias >= 22), `src/protobase.st` or the package's import list (import `protobase/format`, `protobase/catalog`)
- Create: `src/protobase/format.st`, `src/protobase/catalog.st`, `tests/unit/catalog_records.st`, `tests/conformance/rc6_records.st`
- Docs: `docs/reference.md` (a section "Registry and catalog records (read only, 0.5.0)"), `docs/deviations.md` ("Reading"), `CHANGELOG.md`

**Interfaces:**
- Produces, `catalog.st`: `PBAtom subclass: #PBModuleList` (typeName `proto_db.registry.ModuleList`; `modules` answers the stored tuple), `PBAtom subclass: #PBRegistryCatalog` (`proto_db.registry.Catalog`; `entries`); `PBAtom subclass: #PBCatalogRecord` (abstract: `at: aName` answers the stored value or nil, `hasField: aName`, `fieldNames` sorted, `state`; `class >> fieldOrder` the Python `_fields` order, `class >> requiredFields`), and its subclasses with their type names, aliases 24-39 in order: `PBSemanticCatalog`, `PBCatalogModule`, `PBCatalogExtension`, `PBCatalogEntity`, `PBCatalogRelationship`, `PBCatalogAttribute`, `PBCatalogRole`, `PBCatalogIntent`, `PBCatalogConstraint`, `PBCatalogExpression`, `PBIntentRecord`, `PBAttribution`, `PBStatement`, `PBValidationReport`, `PBMigration`, `PBEnumeration`. `PBAttribution >> asDictionary` answers the fields `agent on_behalf_of activity source` present, refusing (`PBCorruptionError` "proto_db.catalog.Attribution at <pointer>: <problem>") a missing `agent` or a field that is not a non-empty String, as `as_dict` (atoms.py:506-532). None of them can be built or saved: `new`, `with:value:` are `PBNotSupportedError` "<type> is read only in protoBaseST 0.5.0; writing it waits for phase 5 of the rc6 parity programme".
- Produces, `format.st`: `PBFormat class >> readableVersions` (`#(2 3 4 5 6 7 8)`), `writeVersion` (4), `featureVersions` (a Dictionary, the five features), `featuresOfTag: aTag state: aPBFrozenDict hasParents: aBoolean` (a sorted Array of feature names, `payload_features`' rules, format.py:171-205; read side only, used to check the manifest's `features` and the segment-version rule in tests), `versionOfFeatures: anArray` (format.py:166-168).
- Loading a catalog record does **not** check required fields (Python does not: see "What the reference says").

- [ ] **Step 1: Failing tests.** `tests/unit/catalog_records.st` (`"EXPECT: catalog records ok (N checks)"`): `PBTypeRegistry builtinNames size = 40`; each alias 22-39 maps to its class and name (the table above); `PBTypeRegistry classForTag: 36` is `PBStatement`; `PBCatalogEntity new` refuses with the phase-5 text; an envelope of tag 27 refuses to encode with `PBNotSupportedError`; `PBFormat featuresOfTag: 32 state: (a state with 'level')` = `#('catalog' 'semantic_evolution')`, without it `#('catalog')`; a Role with cardinality `'2..5'` or binding `'lineage'` -> semantic_evolution; an Extension whose entity map has `identified` -> semantic_evolution; tag 35 -> `#('semantic_evolution')`; a DBObject state holding `PBUnknown default` -> `#('semantic_evolution')` (this check is added in Task 3; leave it out here). `tests/conformance/rc6_records.st`: for each record vector of the manifest (`statements.record_value`, `migrations.record`, `uml.record`, `keys_lifecycles.record`, `identity_validity.identified_relationship` and `.validity_entity`, `lineage.lineage_role`, `rules_database.constraint_level`, `reports_database.constraint_examples`): `PBAtomEnvelope decode: … expecting: tag` gives the listed `type`, `oid` and `state` (through `PBNotation describe:`), and `PBFormat featuresOfTag:state:hasParents:` equals the entry's `features` when listed. Run both. Expected: FAIL (`builtinNames size` 24; unknown alias).
- [ ] **Step 2: Implement** the table, `catalog.st`, `format.st`, the encode refusal.
- [ ] **Step 3: Run** the two tests, then `tests/run_tests.sh tests/unit tests/conformance`. Expected: PASS; rc4 tests unchanged.
- [ ] **Step 4:** In `_vectors.st`, the rc6 alias check becomes equality. Run `tests/conformance/rc6_vectors_listed.st`. Expected: PASS.
- [ ] **Step 5:** Docs; commit `Phase 1: aliases 22 to 39 and the read-only registry and catalog records`.

### Task 3: The value kinds UNKNOWN and NO_VALUE

**Files:**
- Modify: `src/protobase/values.st` (`PBUnknown`, `PBNoValue`, singletons as `PBMissing`), `codec.st` (`@unknown`/`@novalue` decode and encode at depth 0 only; refused inside a container with `PBCorruptionError` on read, `PBValidationError` on write; `canonical:for:` refuses them for a holder that is not a record attribute; a record attribute holding one, saved by protoBaseST, is `PBNotSupportedError` "… is format 8 (feature semantic_evolution); protoBaseST writes format 4 until phase 5"), `keys.st` (ranks 16 and 17, payload 0; `PBOrderKey` accepts ranks 0-17), `terms.st` (every comparison with either is false; an operand that is one is `PBValidationError` with terms.py:147's text), `keyspec.st` (extraction answers `PBMissing default` for either), `format.st` (the DBObject feature rule), `notation.st` (`unknown`/`no_value` describe and build)
- Create: `tests/unit/absence_values.st`, `tests/unit/absence_in_queries.st`, `tests/conformance/rc6_values.st`, `tests/interop/rc6_absence_hashes.sh`, `tests/interop/py_rc6_absence_hashes.py`
- Docs: `docs/reference.md` (Values), `docs/deviations.md` (none expected; if the hash pins differ the task stops), `CHANGELOG.md`

**Interfaces:**
- Produces: `PBUnknown default`, `PBNoValue default` (class side; `new` answers the singleton; `printOn:` `PBUnknown default` / `PBNoValue default`); `PBCodec` decodes them only as a top-level value (`fromWireValue:` at depth 0, the envelope's attribute values); `PBNotation describe: PBUnknown default` = `{'unknown' -> true}`.

- [ ] **Step 1: Failing tests.** `rc6_values.st`: under `Vectors edition: 'rc6'`, the sections `values` (ids `unknown`, `novalue`: decode, re-encode to the same bytes), `invalid` with layer `value` (the five new ids refused with `PBCorruptionError`), using the existing value runners' code paths (`values.st`, `invalid_value.st` are rc4's: factor their loops into `_vectors.st` helpers if needed, never copy them). `absence_values.st`: rank order (MISSING < nil < … < a PBMutableObject < UNKNOWN < NO_VALUE), each equal only to itself, `PBKeys hashKey:` of each equals the pinned constants (Step 4), a list holding one refuses to encode, a PBObject attribute holding one refuses to save into a version-4 space with the phase-5 text, `PBFormat featuresOfTag: 19 state: … hasParents: false` = `#('semantic_evolution')`. `absence_in_queries.st`: a collection read from `unknown/space` (the vector copy) whose record `held` has `tax_id` UNKNOWN and `score` NO_VALUE: `(PBField path: 'tax_id') eq: 'x'`, `ne: 'x'`, `isNone` all exclude it; an equality index built in memory over a copy answers the same rows as the scan. Run. Expected: FAIL (unknown tag `@unknown`).
- [ ] **Step 2: Implement** the values, codec, ranks, comparisons, extraction, notation, feature rule.
- [ ] **Step 3: Run** the three `.st` tests, then `tests/run_tests.sh tests/unit tests/conformance`. Expected: PASS, except the hash constants, still placeholders.
- [ ] **Step 4: Pin the hashes.** Write `py_rc6_absence_hashes.py` (prints `hash_key(UNKNOWN)`, `hash_key(NO_VALUE)` and `order_key` of each) and `rc6_absence_hashes.sh` (sources `env_rc6.sh`, which Task 10 writes: until then the test exits 77; compares protoBaseST's values to Python's). Compute the two constants once by hand now (`blake2b(digest_size=8)` of `bytes([16]) + (1).to_bytes(8,'little') + b'\x00'`, little-endian signed; the same with 17) with the system `python3 -I`, put them in `absence_values.st`, and say in its comment that `rc6_absence_hashes.sh` re-checks them against `proto_db` itself.
- [ ] **Step 5:** Docs; commit `Phase 1: UNKNOWN and NO_VALUE, read and ordered as proto_db`.

### Task 4: The envelope key "p" and parents

**Files:**
- Modify: `src/protobase/framing.st` (`PBAtomEnvelope decode:at:expecting:resolver:`: keys `{t, oid, s}` or `{t, oid, s, p}`; `p` decoded with `PBCodec fromWireValue:` into a `PBTuple`, checked as atom.py:1260-1288, and only for a parented class; else `PBCorruptionError` with the existing "the payload has the keys …" text extended to "not exactly t, oid and s, or t, oid, s and p"; a new `parents` accessor, nil when absent), `registry.st` (`PBAtom class >> isParented` false; `PBObject` and `PBOpaqueAtom` true; `PBAtom >> parents` answers the decoded tuple or nil), `records.st` (a record with parents loads; `with:value:` on it is `PBNotSupportedError` "a record with parents is format 5; writing it waits for phase 5"), `format.st` (`hasParents: true` adds `parents`)
- Create: `tests/unit/envelope_parents.st`, `tests/conformance/rc6_parents.st`
- Docs: `docs/reference.md` (PBObject `parents`), `docs/deviations.md` ("Reading"), `CHANGELOG.md`

**Interfaces:**
- Produces: `anAtom parents` (a `PBTuple` of Strings and atoms, or nil); `PBAtomEnvelope >> parents`.

- [ ] **Step 1: Failing tests.** `envelope_parents.st`: hand-built payloads (msgpack maps built with `MessagePackMap`): a DBObject with `p` = `('acme.sales.Order')` decodes; `p` empty tuple, `p` holding `''`, holding an int, holding the same name twice, `p` on a `proto_db.collections.List` record (not parented): each `PBCorruptionError`; a five-key payload refused. `rc6_parents.st`: the `parents_database` section's records: each record of each segment loads by pointer (`loadAt:expecting:`), and each record with `p` answers its parents as the manifest's segment listing gives them. Run. Expected: FAIL (four-key envelope refused).
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run** both and `tests/run_tests.sh tests/unit tests/conformance`. Expected: PASS.
- [ ] **Step 4:** Docs; commit `Phase 1: the envelope key p, parents read`.

### Task 5: Version marks 5 to 8, version 9 refused

**Files:**
- Modify: `src/protobase/framing.st` (`PBSegmentHeader decode:` and `PBRootRecord decode:` accept `PBFormat readableVersions`; any other version is `PBNotSupportedError` "unsupported segment format version 9" / "unsupported root format version 9"; a root below 4 keeps answering its version as read today; `PBRootRecord >> encode` refuses to write over a record whose version is above 4: it is only ever built at version 4 here), `src/protobase/store.st` (the per-segment version check that refused 5 now refuses only unreadable versions), `src/protobase/cluster/protocol.st` (comment at line 315 updated; the wire still refuses format above 4: protocol 14, unchanged)
- Replace: `tests/conformance/format5_refused.st` by `tests/conformance/rc6_formats_read.st` (git mv, then rewrite), `tests/conformance/_expected_differences.st` (its `format5` section removed)
- Create: `tests/conformance/rc6_framing.st`
- Docs: `docs/deviations.md` ("Reading": protoBaseST reads 2-8), `docs/not-done.md` (the rc5 refusal statement is replaced by "reads rc6, writes only version-4 spaces until 0.6.0"), `README.md` (compatibility line), `CHANGELOG.md`

**Interfaces:**
- Produces: `PBRootRecord >> version` answers 2-8; `PBFileStorage` opens spaces of any readable version for reading.

- [ ] **Step 1: Failing tests.** `rc6_framing.st` (rc6 edition): the `framing` section (headers, records, the five roots) decodes as listed; `invalid` ids `root-version-9` and `segment-version-9` refused with `PBNotSupportedError` whose text contains `9`. `rc6_formats_read.st`: for each of `parents_database`, `registry_database`, `catalog_database`, `attribution_database`, `unknown_database`, `rules_database`, `reports_database` and the frozen `v6-catalog` space (`rc6/frozen/v6-catalog/`, its digests from `v6-catalog.json` checked first): the space opens; `space.root` decodes with the manifest's `root` fields (version 7 or 8; 6 for the frozen space); every listed record of every segment loads at its offset with the listed tag, and when its manifest entry says `canonical: true`, re-encodes to its bytes (the re-encode check of `database_records.st`, reused) — records of tags 22-39, with parents, or holding the new value kinds re-encode through `PBAtomEnvelope` with the write refusal bypassed by a test-only `encodeForComparison` that never touches storage (name it so; it is used by tests only and says so in its comment). Run. Expected: FAIL (version 7 refused).
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run** both, then `tests/run_tests.sh tests/conformance`. Expected: PASS; the rc4 `format5_refused.st` is gone with its expected-differences section (its checks are now positive checks of the same vectors in rc6's edition).
- [ ] **Step 4:** Docs; commit `Phase 1: segments and roots of versions 5 to 8 read, 9 refused`.

### Task 6: Contents of the rc6 vector spaces through PBNotation; attribution

**Files:**
- Modify: `src/protobase/notation.st` (`describeObject:`: `{'registry': type, 'attrs': …}` for `PBModuleList`/`PBRegistryCatalog`, `{'catalog': type, 'attrs': …}` for `PBCatalogRecord`s, attributes sorted by name; `'parents'` after `'attrs'` for an atom with parents, each parent described as a stored object (records) or `{'str': name}`; the header comment's kind list), `src/protobase/roots.st` (`PBDatabaseRoot >> attribution` answers the stored atom or nil; a value that is not a `PBAttribution` is `PBCorruptionError` "DatabaseRoot at <pointer>: its attribution is a <class>, not a proto_db.catalog.Attribution", transactions.py:586-597), `src/protobase/space.st` (`_PBVersionView >> attribution`: nil or the Dictionary of `PBAttribution >> asDictionary`; so `PBHistoryEntry` and `PBSnapshot` answer it)
- Create: `tests/conformance/rc6_contents.st`
- Docs: `docs/reference.md` (`attribution` on history entries and snapshots), `CHANGELOG.md`

**Interfaces:**
- Produces: `anEntry attribution`, `aSnapshot attribution` (nil or a Dictionary of Strings).

- [ ] **Step 1: Failing test.** `rc6_contents.st` (rc6 edition): for each database section of Task 5 Step 1 and the frozen space, open a copy (`Vectors copySpace:`), open every database, and compare `PBNotation describeDatabase:` of a snapshot of its current version with the manifest's `contents` (for the frozen space, `v6-catalog.json`'s `contents`), as JSON values; `attribution_database`: the history entry of version 2 answers the manifest's `attribution.fields`, versions without one answer nil; `rules_database` `commit_report` / `write_reports` and `reports_database` `audit_reports`: the listed version's roots `__commitReport`, `__semanticWriteReports`, `__semanticReports` read as the listed reports (field by field from the `PBValidationReport` records; no interpretation beyond reading). Run. Expected: FAIL (no `catalog` kind).
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run** it and `tests/run_tests.sh tests/conformance tests/unit`. Expected: PASS.
- [ ] **Step 4:** Docs; commit `Phase 1: rc6 vector spaces dumped as the manifest describes them; attribution read`.

### Task 7: Acceptor log format 3 (kind 7)

**Files:**
- Modify: `src/protobase/cluster/log.st` (`PBFramedLog scan:kind:path:` reads header versions 2 and 3; another is the existing `PBNotSupportedError` text with "this version reads 2 and 3"; appends still write 2; appending to a log whose header is 3 is refused with the Task-8 refusal text), `src/protobase/cluster/rootlog.st` (`decode:path:` accepts kind 7: a payload of more than 3 bytes, version (u16 LE at bytes 2-3) above 4 and readable, wrapped kind 1, 2, 5 or 6, decoded as that entry; `PBLogEntry` gains `version` (4 for a plain entry); `PBLoggedRoots` gains `version`, the version of the highest accepted root, as the manifest's `loaded.version`), `src/protobase/cluster/tier.st` (`PBSharedTier storage:nodeId:` refuses a log holding a kind-7 entry, `PBNotSupportedError` with the Task-8 text: a protoBaseST node never runs over format-5+ roots in this phase)
- Modify: `tests/conformance/rootlog.st` or create `tests/conformance/rc6_rootlog.st` (rc6 edition: `roots_log`, `roots_log_v5`, `roots_log_torn`, `ranges_log`, `segments_log`, `segment`, the `invalid` vectors of layers `log` and `roots_log`)
- Create: `tests/unit/rootlog_versioned.st` (hand-built kind-7 payloads: version 4 -> `PBCorruptionError`; wrapped kind 3 -> `PBCorruptionError`; 3-byte entry -> `PBCorruptionError`; version 9 -> `PBNotSupportedError` naming 9)
- Docs: `docs/deviations.md` ("Cluster mode": log format 3 read, never written), `CHANGELOG.md`

**Interfaces:**
- Produces: `PBLogEntry >> version`, `PBLoggedRoots >> version`.

- [ ] **Step 1: Failing tests** (the two files). Run. Expected: FAIL ("this version reads 2").
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run** both and `tests/run_tests.sh tests/conformance tests/unit/rootlog_versioned.st tests/cluster` (the cluster tests that read logs; no simulator family changes behaviour). Expected: PASS.
- [ ] **Step 4:** Docs; commit `Phase 1: acceptor log format 3 read`.

### Task 8: Commits to a space of version 5 or above are refused

**Files:**
- Modify: `src/protobase/format.st` (`PBFormat class >> writeRefusalFor: aRootVersion` answers exactly: `'This space is format <v> (its root record is version <v>): protoBaseST 0.5 reads it but writes only format-4 spaces. Writing it waits for phase 4 of the rc6 parity programme (the precondition model, protoBaseST 0.6.0).'`), `src/protobase/space.st` (`_commitEntry:` and `newDatabase:` read the root and refuse before queueing when its version is above 4), `src/protobase/publisher.st` (step 2 of the round: a root read under the lock of version above 4 refuses every entry with the same text and publishes nothing)
- Create: `tests/unit/write_refused.st`, `tests/unit/write_refused_race.st`
- Docs: `docs/reference.md` (PBObjectSpace, PBTransaction: the refusal), `docs/deviations.md` ("Transactions and storage"), `docs/not-done.md`, `docs/tutorial/12-refusals.md` and its program `examples/tutorial/12_refusals.st` (one more refusal, with the chapter's block kept in sync), `CHANGELOG.md`

**Interfaces:**
- Consumes: `PBRootRecord >> version` (Task 5).
- Produces: `PBFormat writeRefusalFor:`; the refusal is raised where a commit or `newDatabase:` would write; a transaction that wrote nothing still commits (nothing is written).

- [ ] **Step 1: Failing tests.** `write_refused.st`: on a copy of `rc6/vectors/attribution/space` (version 8) and of `registry/` (version 7): a transaction that sets a root fails at `commit` with `PBNotSupportedError` whose text equals `PBFormat writeRefusalFor: 8` (resp. 7); `newDatabase: 'x'` the same; a read-only transaction commits; the directory's files are byte-identical before and after (SHA-256 of every file). A version-4 space (the rc4 `database` vector copy) still commits. `write_refused_race.st`: a version-4 copy; a transaction writes; before its round, the test replaces `space.root` with the version-7 root bytes of a prepared copy through the storage's test seam (name the seam after reading `store.st`; if none exists, add `PBFileStorage >> _testReplaceRootBytes:`, documented test-only); the commit fails with the refusal and `space.root` is still the version-7 one. Run. Expected: FAIL (the commit writes).
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run** both, `examples/tutorial/12_refusals.st`, `tests/docs/tutorial_chapters_sync.sh`, and `tests/run_tests.sh tests/unit`. Expected: PASS.
- [ ] **Step 4:** Docs; commit `Phase 1: commits to spaces of version 5 and above refused, naming phase 4`.

### Task 9: snapshotAt: a version reference, as bytes or text

**Files:**
- Modify: `src/protobase/space.st` (`PBSnapshotRef`: `class >> encodeKind: 'snapshot' database: aName root: aPointer origin: aByteArrayOrNil` answers the msgpack bytes of `{v: 1, kind, db, origin, root: [segment, offset]}` in that key order; `class >> decode: aByteArray loadingWith: aSpace` answers a Dictionary `kind db origin root` plus decoded extra fields, refusing as pager.py:70-98 with `PBReferenceError` and its texts; `PBDatabase >> snapshotAt:` also takes a ByteArray (a reference) and a String (its base64 text; not base64: `PBReferenceError` "Malformed snapshot reference: text that is not base64"), then checks name and origin as today; `PBSnapshot >> ref` answers the bytes), `src/protobase/transactions.st` (`PBTransaction >> snapshotRef`)
- Create: `tests/unit/snapshot_refs.st`, `tests/interop/rc6_snapshot_refs.sh`, `tests/interop/py_rc6_snapshot_refs.py`
- Docs: `docs/reference.md` (PBDatabase `snapshotAt:`, PBSnapshot `ref`, PBTransaction `snapshotRef`), `docs/deviations.md` (pager tokens: a `kind: 'pager'` reference opens its snapshot, as Python's does; protoBaseST makes none, IQ7), the space.st header comment ("the prototype has no snapshot references as bytes" goes), `CHANGELOG.md`

**Interfaces:**
- Produces: `aDatabase snapshotAt: aByteArrayOrBase64String`, `aSnapshot ref`, `aTransaction snapshotRef`.

- [ ] **Step 1: Failing tests.** `snapshot_refs.st`: a round trip on a version-4 space (ref of a snapshot opens the same version, as bytes and as `ref base64Encoded`); malformed inputs, each `PBReferenceError` with Python's text: `'not base64!'`, bytes that are not msgpack, `v: 2`, `kind: 'other'`, a 15-byte segment, a negative offset, an origin of 15 bytes, another database's name, another database's origin (a second database of the same space). Probe the base64 strictness noted above: `'QQ=='` and `'QR=='` (`b64decode(validate=True)` accepts both); if protoST refuses `'QR=='`, record it as a deviation in `docs/deviations.md` and assert the refusal is `PBReferenceError`, not `Error`. `rc6_snapshot_refs.sh` (rc6 venv, exit 77 without it): Python writes a database in a format-4 space through rc6 (no semantic data, so the root stays 7 and protoBaseST may only read), prints `base64(snapshot.ref)` for two versions and `semantic(...).version()["ref"]` for one when the semantic layer is installed; protoBaseST opens each by text and its `rootNames`/`version` equal Python's; protoBaseST's `ref` of the same version equals Python's bytes. Run. Expected: FAIL.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Run** `tests/unit/snapshot_refs.st` (PASS) and the interop test (SKIP until Task 10, PASS after; re-run it in Task 10 Step 4).
- [ ] **Step 4:** Docs; commit `Phase 1: snapshotAt: by reference bytes and base64 text`.

### Task 10: The pinned rc6 Python environment

**Files:**
- Create: `tests/interop/setup_venv_rc6.sh` (as `setup_venv.sh`: `TAG="v2.0.0rc6"`, `TAG_COMMIT="3b81342"`, `MSGPACK_VERSION="1.2.4"`, venv `tests/interop/.venv-rc6/` with `--system-site-packages`, `proto_db` from `git archive v2.0.0rc6 proto_db docs/kit examples/tutorial` into `.venv-rc6/protobase/`, `.commit` file; no other package: the corpus avoids the MCP steps, Task 11), `tests/interop/env_rc6.sh` (as `env.sh` for `.venv-rc6`; exit 77 without it, exit 1 on a stale commit; exports `PY_RC6`, `PYTHONPATH_RC6`)
- Modify: `tests/run_tests.sh` (prune `.venv-rc6`; the two scripts in `TOOLING`; the header comment), `tests/interop/README` section of `docs/deviations.md#conformance-vectors` or the interop notes where `setup_venv.sh` is documented (find it with `grep -rn setup_venv.sh docs README.md`)
- Docs: `README.md` (how to set up both venvs: rc4 for write round trips until 0.6.0, rc6 for the read corpus), `CHANGELOG.md`

- [ ] **Step 1:** Run `tests/run_tests.sh tests/interop/rc6_snapshot_refs.sh`. Expected: SKIP (no venv).
- [ ] **Step 2: Write both scripts**, run `tests/interop/setup_venv_rc6.sh`. Expected: `venv ok: msgpack (1, 2, 4) proto_db from …/.venv-rc6/protobase/proto_db/__init__.py`.
- [ ] **Step 3:** `tests/run_tests.sh tests/interop/rc6_snapshot_refs.sh tests/interop/rc6_absence_hashes.sh`. Expected: PASS. And `tests/interop/env.sh` users still find the rc4 venv (`tests/run_tests.sh tests/interop/py_to_st.sh`: PASS).
- [ ] **Step 4:** Docs; commit `Phase 1: a second interop venv pinned at proto_db v2.0.0rc6`.

### Task 11: The rc6 corpus, dumped identically

**Files:**
- Create: `tests/interop/py_rc6_corpus.py` (generator), `tests/interop/py_rc6_dump.py` (Python dumper), `tests/interop/_st_rc6_dump.st` (protoBaseST dumper), `tests/interop/rc6_corpus_dumps.sh` (the test), `tests/interop/rc6_corpus_scripts.tsv` (the scripts run, one per line, with the module mapping each needs and `run`/`excluded <reason>`)
- Docs: `docs/deviations.md` (any exclusion, with its reason), `docs/not-done.md` (what the corpus does not cover: spaces only the rc6 pytest suite writes, spec 6), `CHANGELOG.md`

**Interfaces:**
- Consumes: `env_rc6.sh` (Task 10); `PBNotation dumpSpace:to:` (Task 6's kinds); `compare_dumps.py --exact`.
- Produces: `py_rc6_corpus.py OUTDIR` writes `OUTDIR/<group>/<name>/` file-storage spaces and `OUTDIR/corpus.json` (`[{"space": rel path, "source": script or vector path, "mapping": {...}}]`). Groups, exactly spec 6's corpus: `vectors/<dir>` (copies of every space under `rc6/vectors/` with a `space.root`: `database legacy polyglot parents registry catalog/space attribution/space unknown/space rules/space reports/space`, and `frozen/v6-catalog`); `kit/semantic_demo` (`semantic_demo.build_database(dir)`, no MCP), `kit/erp` (`erp_experiment.build(dir/space)`); `tutorial/<script>` and `tutorial/semantic/<script>` (every `examples/tutorial/*.py` and `examples/tutorial/semantic/*.py` at the tag that is a chapter script, `NN_*.py` and `NNa_*.py`, the `queries/` scripts included; helper modules such as `erp_model.py` are not run).

- [ ] **Step 1: Check the unconfirmed point first.** In the rc6 venv, write the kit database (`semantic_demo.build_database`) to the scratchpad and run `python -m proto_db.tools.verify <dir>/space --out x.json`. If it reports `FAILED describing database`, `py_rc6_dump.py` opens `ObjectSpace(FileStorage(dir), modules_mapping=<corpus.json mapping>)` and writes `{"databases": {name: db.run(notation.describe_database)}, "opaque_types": [...]}`, as `verify` does (verify.py:224-230); otherwise it calls `verify.verify(dir)` and keeps `databases` and `opaque_types`. Record which in the script's docstring. Either way a FAILED line from the verifier fails the test.
- [ ] **Step 2: Write the generator.** Each script runs in a fresh subprocess (`$PY_RC6` without `-I`, because the scripts import their sibling modules; `PYTHONPATH` = the archive root plus `examples/tutorial`, cwd a fresh directory) through a small runner (`py_rc6_corpus.py --run-script PATH OUTDIR`) that, before `runpy.run_path(PATH, run_name="__main__")`, replaces `proto_db.MemoryStorage` (and `proto_db.storage.memory.MemoryStorage`, if that is where it lives: check the import in `proto_db/__init__.py`) by a factory returning `FileStorage(OUTDIR/mem-<n>)`, and wraps `FileStorage.__init__` so a path is mapped, by its real path, to `OUTDIR/file-<n>` (the same original path maps to the same directory, so a script that reopens `"erp-space"` reopens it). Scripts that start a cluster (`10_cluster.py`) or need the MCP SDK (`15_*`, `15a_*`) are run as well; one that fails only for a missing optional package is `excluded <package>` in the TSV and listed in `docs/not-done.md`; any other failure fails the generator. A space with no `space.root` after the run (never committed) is dropped and listed in `corpus.json` as `"empty"`.
- [ ] **Step 3: Run the generator** into the scratchpad. Expected: exit 0; `corpus.json` lists every TSV row with `run`. Fix the TSV until it does; an exclusion needs a reason a reviewer can check.
- [ ] **Step 4: Write the test.** `rc6_corpus_dumps.sh`: source `env_rc6.sh`; generate into `mktemp -d`; for each space, `py_rc6_dump.py` and `_st_rc6_dump.st` (`PBNotation dumpSpace: space to: out` over `PBObjectSpace storage: (PBFileStorage path: dir)`, read only: it must not change a byte, checked by SHA-256 before and after), then `compare_dumps.py py.json st.json --exact`; print one `NOTE:` line per group with its space count; exit 1 on the first difference with the space's path. Run it. Expected: PASS; every difference found is fixed in the code of Tasks 2-7 (the test of the task that owns it gets a case), or, when on purpose, recorded in `docs/deviations.md` with the space and the path of the difference and made an explicit allowance in `compare_dumps.py` (a named rule, as its `PYTHON_ONLY` rule).
- [ ] **Step 5:** Docs; commit `Phase 1: the rc6 corpus dumps identically from Python and protoBaseST`.

### Task 12: Phase 1 verification

**Files:**
- Modify: `CHANGELOG.md` (the phase-1 subsection read through: one line per behaviour, the protoST floor unchanged at 0.17.0, both venvs), `docs/not-done.md` ("Other `proto_db` releases": rc6 read; writes to rc5+ spaces wait for 0.6.0), `docs/reference.md` (read through against `tests/docs/reference_selectors.sh`)

- [ ] **Step 1:** `tests/conformance/rc6_sections.sh`. Expected: PASS: every phase-1 section checked by a named test; no rc6 vector skipped (`grep -c SKIP` over the runs of `tests/conformance/rc6_*.st` is 0).
- [ ] **Step 2:** The full default suite with both venvs present: `tests/run_tests.sh`. Expected: 0 failed; the skips are those of before this phase, less those the rc6 venv now runs. Record the totals in the commit body. No `--audit` (the cluster timers are untouched; if Task 7 touched more than `log.st`, `rootlog.st` and `tier.st`, run `tests/run_tests.sh --audit` serially as well).
- [ ] **Step 3:** The docs guards: `tests/run_tests.sh tests/docs`. Expected: PASS.
- [ ] **Step 4:** Commit `Phase 1 of the rc6 parity programme verified`.

---

## Self-review (done when the plan was written)

- Spec phase 1, item by item: envelope `p` (Task 4); aliases 22-23, 24-34, 35-39 (Task 2, table above); `@unknown`/`@novalue` with ranks (Task 3); new catalog-record fields (Task 2: the field table and the format-8 field rule, decoded generically; their meaning is phase 3); root marks 5-8 (Task 5); log format 3 (Task 7); v7/v8 spaces read with snapshots, history, roots, collections (Tasks 5, 6, 3's query test); `snapshot_at` by ref text (Task 9); commits refused naming the phase (Task 8); v9 refused naming the number (Task 5); vendored vectors with the listed directories (Task 1); corpus with a second pinned venv, rc4 venv kept (Tasks 10, 11); dumps equal to `tools/notation.py` (Task 11); docs at each task; final verification (Task 12).
- Acceptance "all vendored vectors decode, none skipped": every vector file is decoded at its layer in phase 1; the canonical-form comparisons, the expression evaluations, protocol-17 messages and the concurrency scenarios are checks of later phases, assigned in `rc6_sections.tsv`, not skips.
- Names checked across tasks: `PBFormat` (2, 3, 4, 5, 8), `PBUnknown`/`PBNoValue` (3, and phase 0 Task 1), `PBAttribution asDictionary` (2, 6), `PBLogEntry version` (7), `Vectors edition:` (1 onward).
