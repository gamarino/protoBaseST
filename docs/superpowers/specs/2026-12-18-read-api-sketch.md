# The read API sketch: the Smalltalk spelling the model tutorial quotes

- **Date:** 2026-12-18.
- **Programme:** protoBaseST at the functional level of `proto_db` 2.0.0rc6
  (`docs/superpowers/specs/2026-12-18-rc6-parity-design.md`, the spec below), phase 0, call P0-1.
- **Reference:** `proto_db` at the tag `v2.0.0rc6` (commit `3b81342`), read only through
  `git -C ../ProtoBase show v2.0.0rc6:<path>`. Every `proto_db` citation is `file:line` at that tag.
  protoBaseST citations are at branch `feat/rc6-parity`, base `3f0a377`.
- **Review:** reviewed by an independent reviewer subagent in place of the maintainer (section 7).

## Contents

1. [Purpose and status](#1-purpose-and-status)
2. [Sources read](#2-sources-read)
3. [The spelling, operation by operation](#3-the-spelling-operation-by-operation)
4. [What the reader sees, chapter by chapter](#4-what-the-reader-sees-chapter-by-chapter)
5. [Where the spelling departs from Python, and why](#5-where-the-spelling-departs-from-python-and-why)
6. [Open points left to phases 1 to 3](#6-open-points-left-to-phases-1-to-3)
7. [Review record](#7-review-record)

## 1. Purpose and status

This is a design note for documentation. The model tutorial (spec section 7.4, chapters M0 to M2)
is drafted in phase 0, before any of the code it shows exists. Its programs must quote names that
the code will later answer to, or the drafts drift from the code the day phase 3 lands. This note
fixes those names: the Smalltalk spelling of reading a database that Python wrote, asking what its
model says, reading an entity, and asking one query.

Status: **binding on phases 2 and 3 unless their plans record a change.** A plan that changes a
name here records the change as a ruling, with its reason, and updates the chapters that quote it
in the same task. Nothing here is implemented; no file under `src/` changes in phase 0 (spec 6).

What this note does not fix: the declaration spelling (phase 5, chapter M7), writes of any kind
(phases 4 and 5), the agent operations (phase 6), and the points listed in section 6.

**The database M0 to M2 read.** One database, written by the model track's own builder,
`examples/model/build_erp.py`, with `proto_db` 2.0.0rc6 (call P0-8 of `docs/decisions.md`): the
tutorial ERP's registry modules `erp_model`, `erp_sales`, `erp_unknown` and (since decision P3-7, for M3)
`erp_pricing` installed (imported from the checkout at the tag, never copied), deterministic data in which the user whose `login` is `'ann'` has a
won, a lost and two open deals (deal 1 moved on by a later commit, for M2), and the accepted statements of `docs/kit/semantic/erp_experiment.py`
(including qualified `definition` statements of `erp.SalesOrder.total`, the `defined_concept` of
`erp.BusinessUnit.booked_sales` and `value_meaning` statements of `erp.SalesOrder.state`). The programs take its directory from the environment variable
`PROTOBASEST_MODEL_ERP`, not from `Smalltalk arguments` as this note first showed (P0-8). The
attribute `expected_close` exists only because `erp_unknown` is installed; `close_date` would need
`erp_forecast` (section 5).

## 2. Sources read

`proto_db` at `v2.0.0rc6`:

- `docs/kit/semantic/protoBaseST-handoff.md`: "Declaration spelling" (line 13), "What to
  implement" (line 34), in particular the generated accessors, "defaults for absent fields" and
  "absent and nil ends as empty" (:65-66), and the answer forms `query`, `rows`, `version`.
- `proto_db/semantic/session.py`:
  - `semantic(source, *, valid_at=None)` :112, a session over a `Transaction` or a `Snapshot`;
  - `SemanticSession.describe(type_name, *, qualifiers=None)` :457 (its answer carries
    `provenance`);
  - `SemanticSession.coverage` :518, `verbalization` :548, `verified_queries(type_name)` :554,
    `commit_report` :570;
  - `SemanticSession.list_entities(filter=None)` :632, answering `{"type_name", "label",
    "meaning"}` per type, the filter matched case-folded against the type name, label, synonyms
    and meaning;
  - `SemanticSession.version()` :653, answering `{"number", "ref"}`, `ref` the base64 text of the
    version's reference;
  - `SemanticSession.get(handle)` :676, answering a `Version`; it takes a handle;
  - `SemanticSession.lineage(handle)` :764;
  - `SemanticSession.query(tree, *, members=False, selection=None)` :771 (`members=True` also
    answers the `Version` each row reads);
  - `SemanticSession.statements(*, subject=None, kind=None, status=None)` :1215.
- `proto_db/semantic/entities.py`: "Versions and navigation" :105-120 (attribute access reads
  "fields, defaults, computed attributes"; a `many` end gives `Members`, with no collection while
  the end holds nothing); `class Version` :663, `entity` :686, attribute access `version.name`
  :696 and `version["name"]` :720, both through `Operations.attribute` :1293; `__eq__` and
  `__hash__` by entity and record oid :729-735; the query tree keys :124 and :196 (`from`,
  `of_type`, `where`, `select`, `aggregate`, `group_by`, `order_by`, `limit`, `as_of`, `since`,
  `valid_at`); a `from` may be `["extent", type name]`, every current entity of the type and its
  subtypes in cell-name order (:127-129); `order_by` items are `[term, "asc" | "desc"]` (:3023).
- `proto_db/agent/operations.py`: `list_entities(db, filter=None, *, limit, after, raw)` :704,
  answering `{"entities": [{"type_name", "label", "meaning", "cells"}], "next"}`: the agent
  operation, not the session, is the one that lists cells.
- `proto_db/agent/step6.py`: the step-6 output converts the agent operations' answers to JSON.
- `proto_db/transactions.py`: `class ObjectSpace` :2438, its `modules_mapping` argument :2496,
  `ObjectSpace.open_database` :2736, `class Database` :2790, `Database.history()` :2827 (newest
  first), `Database.snapshot_at(ref)` :2873 (a reference, a `HistoryEntry`, a `Snapshot`, or the
  base64 text a `version()` gives).
- `proto_db/storage/file.py`: `class FileStorage` :212.
- `proto_db/values.py`: `UNKNOWN` :120, `NO_VALUE` :123.
- `proto_db/semantic/expressions.py`: `PREDICATES` :78 (`is_missing`, `is_unknown`,
  `has_no_value`).
- `docs/kit/semantic/queries.py`: the named query trees (`widget_of`, `sold_in_june`,
  `customer_limits`), each `{"from": ["via", ["cell", name], role], "where"?, "select"?}`.
- `examples/tutorial/erp_model.py`: the ERP types quoted below (`erp.User` with `login` as its
  key, `name`, `opportunities`, `pipeline`; `erp.Opportunity` with `number`, `title`, `stage`
  default `'lead'`, `amount`, `probability` default `0.1`, `expected`, `owner`, `contact`,
  `quotes`, synonym `deal`).
- `examples/tutorial/erp_unknown.py`: the field `expected_close` of `erp.Opportunity`, which opts
  in to `UNKNOWN` and `NO_VALUE`; `examples/tutorial/erp_forecast.py:17-19`: the field
  `close_date`, a date, which `examples/tutorial/semantic/02a_query_reference.py:62` installs.

protoBaseST at `3f0a377`:

- `src/protobase/space.st`: `PBObjectSpace class >> storage:` :89, `PBObjectSpace >>
  openDatabase:` :401, `PBDatabase >> history` :452 (newest first), `PBDatabase >> snapshotAt:`
  :463 (today a `PBHistoryEntry` or a `PBSnapshot` only), `_PBVersionView >> version` :496 (an
  Integer, as `PBDatabaseRoot >> version` roots.st:139, `PBRootRecord >> version` framing.st:274
  and `PBSegmentHeader >> version` framing.st:108).
- `src/protobase/store.st`: `PBFileStorage class >> path:` :390.
- `src/protobase/records.st`: `PBObject >> at:` :185.
- `src/protobase/query.st`: the header (lines 1-78): `PBQuery` is immutable and lazy, "a cascade
  (q where: p; take: 5) keeps only its last answer"; the operators `where:`, `orderBy:`,
  `orderBy:descending:`, `take:`, `project:`, the terminals `asArray`, `do:`, `first`,
  `firstOrNil`; no `select:` (ruling IQ2); `=` not overridden (call IC4); `PBField class >>
  path:` :91.
- `src/protobase/values.st`: `PBMissing class >> default` :288, the pattern `PBUnknown default`
  and `PBNoValue default` follow.
- `examples/tutorial/_lesson.st`: `Lesson named:`, `check:is:equals:`, `finish`, the self-check
  idiom of the examples.

## 3. The spelling, operation by operation

One row per operation. Each example is in the terms of the ERP of `proto_db`'s tutorial; `db` is
the `PBDatabase`, `view` a `PBModelView`, `ann` the `PBEntityVersion` of the user `'ann'`. The
new classes are `PBModelView`, `PBEntityVersion`, `PBModelQuery`, `PBAttr`, `PBUnknown`,
`PBNoValue`. A search of `src/protobase` at `3f0a377` finds none of these names, nor any of the
new selectors (`model`, `entities`, `entitiesMatching:`, `describe:qualifiers:`, `entityAt:`,
`from:via:`, `extentOf:`, `query:`, `asTree`, `answer`, `members`, `versionRef`, `cell`,
`statementsAbout:`, `verifiedQueriesOf:`, `lineageOf:`, `validAt:`, `isMissing`, `isUnknown`,
`hasNoValue`). `describe:` exists only on other receivers (`PBNotation class` at notation.st:148,
`_PBNodeCells` at cluster/coordinator.st:222), `from:` only as `PBQuery class >> from:`
(query.st:266) and `PBRejoinAnswer class >> from:`. `version` and `at:` keep the meaning they
already have in protoBaseST (section 5).

| Python (`proto_db` rc6) | Smalltalk spelling (phases 2/3) | Example in ERP terms |
|---|---|---|
| `ObjectSpace(FileStorage(dir), modules_mapping=m)`, `open_database("erp")` | `PBObjectSpace storage: (PBFileStorage path: dir)`, `space openDatabase: 'erp'`, unchanged; the program imports the Smalltalk versions of the registry modules the database lists (R-P4, read as decision P2-2: without them the first resolution that needs the registry is refused, never the open, as Python's is without a mapping). An imported module is known to the space because its `PBModule` subclass is loaded (phase 2, decision P2-1). Whether a v7 or v8 space opens read-only or refuses at commit is phase 1's (point 5); the programs here read through `snapshotAt:` and commit nothing. | `db := (PBObjectSpace storage: (PBFileStorage path: dir)) openDatabase: 'erp'.` |
| `semantic(tr)`, `semantic(snapshot)` | `aTransaction model`, `aSnapshot model`: a `PBModelView` over that version. Over a transaction it reads only until phase 5. | `view := (db snapshotAt: db history first) model.` |
| `list_entities(filter)` | `aModelView entities`, `aModelView entitiesMatching: 'erp.'`: an Array of Dictionaries, one per type in type-name order, with Python's keys `type_name`, `label`, `meaning` (session.py:632) and `cells`, the cell names of entities of exactly that type in name order, as the agent's `list_entities` gives them (operations.py:704). The match is Python's: case-folded, against the type name, label, synonyms and meaning. | `(view entitiesMatching: 'deal') first at: 'type_name'` answers `'erp.Opportunity'` (`deal` is its synonym). |
| `describe(t)`, `describe(t, qualifiers=q)` | `aModelView describe: 'erp.Opportunity'`, `aModelView describe: t qualifiers: aDictionary`: the Dictionary Python's session answers, same keys and values; `provenance` in it says where each element comes from (its modules and statements). | `(view describe: 'erp.Opportunity') at: 'meaning'` answers `'A possible sale to a customer, owned by a user, moving through stages'`. |
| `verified_queries(t)` | `aModelView verifiedQueriesOf: 'erp.Opportunity'`: an Array of Dictionaries `id`, `question`, `tree`, `parameters`, in commit order. Named for M1's "who uses it"; the draft decides whether M1 shows it. | `(view verifiedQueriesOf: 'erp.Opportunity') size` |
| `version()` | `aModelView version` answers the version number, an Integer, as every `version` in protoBaseST does; `aModelView versionRef` answers the base64 text of its reference (Python's `ref`). | `view version` |
| `get(handle)`; `order.customer.name`; `version.entity`, `==` | `aModelView entityAt: 'erp.Opportunity#<32 hex>'` (a cell name) answers a `PBEntityVersion`, immutable. Its accessors are the catalog names verbatim, as unary messages, plus `at: 'name'` for any name and `record` for the record as read, converted by the version's migrations (rc6's `Version.record`, `proto_db/semantic/entities.py:675-683` at `v2.0.0rc6`; the stored record is `aSnapshot getMutable: aCell`; amended by decision P3-9). An alias a rename left answers as its element's current name does (rc6's `current_name`, :1297). A field read answers its value; an absent field answers its declared default (`stage` reads `'lead'`), or `nil` when it has none; `PBUnknown default` and `PBNoValue default` answer as stored. A `one` role answers a `PBEntityVersion` or `nil`; a `many` role answers its members, empty when the end holds nothing; a computed attribute answers its value. `cell` answers the cell name (`nil` for a relationship atom without one). `=` and `hash` are by entity and stored record, as Python's. | `deal := view entityAt: dealCell. deal owner name. deal owner = ann` |
| `query(tree)`, `query(tree, members=True)` | `aModelView from: aSource via: 'opportunities'` and `aModelView extentOf: 'erp.User'` answer a `PBModelQuery`, immutable and lazy like `PBQuery`. `aSource` is a `PBEntityVersion` or a cell name. Its operators `where:`, `orderBy:`, `orderBy:descending:`, `take:`, `project:` each answer a new query, so they chain with parentheses, never with a cascade. Its terminals are `PBQuery`'s: `asArray`, `do:`, `first`, `firstOrNil` answer the rows (each Python's row, `entity`, `type_name`, `values`); `members` answers the `PBEntityVersion` each row reads; `answer` answers Python's whole answer (`query`, `rows`, `version`), as step 6 compares it. `aModelView query: aTree` takes Python's JSON tree as Arrays and Dictionaries and answers a `PBModelQuery`; `aModelQuery asTree` answers the tree. | `ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.` then `((((view from: ann via: 'opportunities') where: ((PBAttr named: 'stage') eq: 'won')) orderBy: 'amount' descending: true) take: 5) project: #('title' 'amount')` |
| `db.history()`, `db.snapshot_at(entry)` / `snapshot_at(ref_text)` | `db history`, `db snapshotAt: anEntry`, `db snapshotAt: aRefText` (the text form is phase 1; today `snapshotAt:` takes a `PBHistoryEntry` or a `PBSnapshot`). | `(db snapshotAt: db history last) model` reads the first version. |
| `statements(subject=, kind=)` as of a version | `(db snapshotAt: anEntry) model statementsAbout: 'erp.User.pipeline'`, `statementsAbout: s kind: 'definition'`: an Array of Dictionaries, Python's statement view, in commit order. | `(view statementsAbout: 'erp.User.pipeline' kind: 'definition') size` |
| `UNKNOWN`, `NO_VALUE`; `is_missing`, `is_unknown`, `has_no_value` | `PBUnknown default`, `PBNoValue default` (phase 1 values); in a query `(PBAttr named: 'expected_close') isMissing`, `isUnknown`, `hasNoValue`. | `((view from: ann via: 'opportunities') where: (PBAttr named: 'expected_close') isUnknown) asArray` |
| `lineage(handle)`, `valid_at` | `aModelView lineageOf: anEntity` (an Array of `PBLineageMember`, the plan's S3-L, decision P3-9), `aModelView validAt: aDate` (a new `PBModelView` reading the world at that instant). Chapters M0 to M2 do not use them; M6 does. | `(view validAt: aDate) entityAt: dealCell` |

Rules every row keeps:

- **Answers about the model are Python's data.** `describe:`, `entities`, `verifiedQueriesOf:`,
  `statementsAbout:` and a query's rows answer the same data as Python's session, as
  Dictionaries, Arrays, Strings, Integers and Booleans, with the same keys. A value keeps its kind:
  a decimal stays an exact decimal, a date a date. The JSON forms of the handoff (a decimal as its
  text, `{"cell": name}` for an entity) are what the agent operations and the step-6 output write
  (`proto_db/agent/step6.py`); in Smalltalk they are the JSON writer's (section 6, point 3).
  Entities are objects: `entityAt:` and `members` answer `PBEntityVersion`s, as Python's `get`
  answers a `Version`. Why the descriptions stay data is section 5 and section 7, a1.
- **Immutable, like everything read.** `PBModelView`, `PBEntityVersion` and `PBModelQuery` answer
  new objects and never change. A `PBEntityVersion` refuses a setter: an entity changes through a
  write (phase 5), as Python's `Version.__setattr__` refuses.
- **`=` is not overridden on `PBAttr`** (call IC4): `(PBAttr named: 'stage') = 'won'` answers a
  Boolean, which `where:` refuses; the comparison is `eq:`.

## 4. What the reader sees, chapter by chapter

Each program is the shape of the chapter's first example, as a script run with `protost <file>`,
the database's directory in `PROTOBASEST_MODEL_ERP` (P0-8; this note first used the argument
convention of `examples/erp/4_report.st`). Each checks what it
prints with the `Lesson` idiom of `examples/tutorial/_lesson.st` (`check:is:equals:`, then
`finish`). The expected texts below are the tutorial ERP's; the drafts check them against the
database `examples/model/build_erp.py` writes. All are *pending* until phase 3 makes them run (spec 7.6).
The `Import from:` lines of the registry modules were named by phase 2 (section 6, point 1; decision
P2-1): a module's Smalltalk version is the file `src/protobase/modules/<module name>.st`, imported as
`'protobase/modules/erp_model'`, `'protobase/modules/erp_sales'` and `'protobase/modules/erp_unknown'`
(phase 2, Task 14, updated this note and the programs of `examples/model/`).

**M0, Why a model.** The meaning of "pipeline" lives in the database, and the figure is maintained
there. M0 states
what the model is not in prose; the operations that show it (`coverage`, `commit_report`,
`verbalization`) belong to later chapters (section 6, point 9).

```smalltalk
Import from: 'protobase'. Import from: 'protobase/modules/erp_model'. Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'. Import from: '../tutorial/_lesson'.
| lesson db view pipeline |
lesson := Lesson named: 'm00_1'.
db := (PBObjectSpace storage: (PBFileStorage path: (Smalltalk getenv: 'PROTOBASEST_MODEL_ERP'))) openDatabase: 'erp'.
view := (db snapshotAt: db history first) model.
pipeline := ((view describe: 'erp.User') at: 'attributes') detect: [:each | (each at: 'name') = 'pipeline'].
(pipeline at: 'meaning') displayNl.
lesson check: 'the meaning is stored' is: (pipeline at: 'meaning') equals: 'The total amount of the user''s opportunities that are not lost'.
lesson finish.
```

**M1, Ask the model.** Find what a business word names, what it means, and ask one question
(`lesson` and `db` as above):

```smalltalk
view := (db snapshotAt: db history first) model.
lesson check: 'deal names a kind' is: ((view entitiesMatching: 'deal') first at: 'type_name') equals: 'erp.Opportunity'.
ann := ((view extentOf: 'erp.User') where: ((PBAttr named: 'login') eq: 'ann')) members first.
won := (((view from: ann via: 'opportunities') where: ((PBAttr named: 'stage') eq: 'won')) project: #('title' 'amount')) asArray.
won do: [:row | (row at: 'values') printNl].
lesson check: 'every row is a deal of ann' isTrue: ((((view from: ann via: 'opportunities') where: ((PBAttr named: 'stage') eq: 'won')) members) allSatisfy: [:each | each owner = ann]).
```

**M1, the same question as Python's tree.** One query, two spellings, one answer:

```smalltalk
query := ((view from: ann via: 'opportunities') where: ((PBAttr named: 'stage') eq: 'won')) project: #('title' 'amount').
tree := Dictionary new.
tree at: 'from' put: {'via'. {'cell'. ann cell}. 'opportunities'}; at: 'where' put: {'=='. {'attr'. 'stage'}. {'const'. 'won'}}; at: 'select' put: #('title' 'amount').
lesson check: 'the query is the tree Python asks' is: query asTree equals: tree.
lesson check: 'both spellings answer the same rows' is: (view query: tree) asArray equals: query asArray.
```

**M2, Things and kinds.** A plain value and an entity, read through the names the catalog gives:

```smalltalk
deal := ((view from: ann via: 'opportunities') orderBy: 'number') members first.
deal title displayNl.                                   "a plain value: a String"
lesson check: 'the owner is an entity, the same one' is: deal owner equals: ann.
lesson check: 'an entity has a cell of its kind' isTrue: (deal cell beginsWith: 'erp.Opportunity#').
lesson check: 'a value has no identity of its own' is: deal owner login equals: 'ann'.
(deal at: 'expected_close') printNl.                    "nil, PBUnknown default or PBNoValue default"
```

## 5. Where the spelling departs from Python, and why

The anti-goal of spec 3.3 is "a copy of the Python API transliterated into Smalltalk": the front
end must read as Smalltalk, as `PBQuery` does. Each departure below has that reason or a stated
one.

- **`aSnapshot model`, not `semantic(snapshot)`.** A Smalltalk program asks the version for its
  model; a free function over the version is Python's module style. The word "semantic" is also
  vocabulary the reader of M0 and M1 has not met (spec 3.3, "documentation that assumes the
  vocabulary").
- **Keyword selectors that read as a sentence:** `describe:`, `entitiesMatching:`, `entityAt:`,
  `extentOf:`, `statementsAbout:kind:`, `verifiedQueriesOf:`, `lineageOf:`, `validAt:`,
  `from:via:`. Python's keyword arguments become keyword parts (`describe: t qualifiers: q`); its
  optional filter becomes a second selector (`entities`, `entitiesMatching:`), the Smalltalk way of
  an optional argument.
- **`entityAt:` takes a cell name, not a handle.** Python's `get` takes a handle (session.py:676),
  a `MutableObject`. The reader of M1 and M2 meets cells by their names (in `entities`, in a row's
  `entity`), never as handles, so the view is asked by name, as `PBDatabase` is asked by a name
  (`openDatabase:`). `from:via:` takes either a cell name or a `PBEntityVersion`.
- **`project:`, not `select:`** (ruling IQ2). Smalltalk's `select:` filters a collection; Python's
  `select` picks columns. The same word would read backwards. `PBQuery` already says `project:`;
  `PBModelQuery` follows it, and `where:` filters.
- **A chain, never a cascade.** `PBModelQuery` is immutable like `PBQuery`: a cascade
  (`q where: p; take: 5`) sends every message to the first receiver and keeps only the last answer
  (query.st header). The operators are chained with parentheses.
- **The query's terminals are `PBQuery`'s.** `asArray`, `do:`, `first`, `firstOrNil` answer rows,
  `members` the entities; Python's whole answer, a dictionary to unpack, is `answer`, kept for the
  step-6 comparison and for a reader who wants the version a query read.
- **`orderBy: 'amount' descending: true`, not `["amount", "desc"]`.** The selector `PBQuery` has
  (query.st:302).
- **`PBAttr named: 'stage'`, `eq:`, `isMissing`, `isUnknown`, `hasNoValue`.** A class that builds
  a term, as `PBField` builds a key term; `=` is not overridden (call IC4). The name `PBAttr` keeps
  the tree's own word (`["attr", ...]`) so that `asTree` reads back without a mapping. It is a
  separate class from `PBField` because the two terms differ: a `PBField` names a key of a stored
  collection, a `PBAttr` names a catalogued attribute, which may be computed, defaulted or reached
  through a role.
- **`version` answers the Integer.** Every `version` in protoBaseST answers a version number
  (space.st:496, roots.st:139, framing.st:108 and :274); `PBModelView` keeps that protocol, and the
  base64 reference Python's `version()` adds is `versionRef`.
- **Accessor names verbatim.** `deal expected_close`, `customer credit_limit`: the catalog's name
  is the selector, underscores included, so `credit_limit` stays `credit_limit` and no name mapping
  exists to drift between Python, Smalltalk and the catalog. protoST's lexer takes `_` inside an
  identifier (`src/frontend/Lexer.cpp:65`, entered from :360, in protoST), so every catalog name
  that is a Python identifier is a valid unary selector. A camel-case mapping (`creditLimit`)
  would be a second copy of every name, the very drift the tutorial teaches against. A name that
  `Object` or `PBEntityVersion` already understands (`value`, `printNl`, `displayNl` in protoST's
  kernel, `cell`, `record`) is read with `at:`, as Python reads `version["entity"]`
  (entities.py:720). This is the most visible choice of the note, and it is open to the
  maintainer (section 7, a3).
- **Absent values.** An absent field reads its declared default, else `nil`; `PBUnknown default`
  and `PBNoValue default` stay distinct from `nil` (values.py:120, :123; the handoff's D83 row:
  "never read either as nil"); an absent `many` end reads as no members (entities.py:105-120,
  handoff :65-66). The Smalltalk singletons follow `PBMissing default` (values.st:288).
- **`entities` answers `cells` beside Python's session keys.** Python's session `list_entities`
  answers `type_name`, `label`, `meaning` (session.py:632); the cells come from the agent operation
  `list_entities` (operations.py:704). The handoff requires starting cells "found through the
  catalog ... never hard-coded". The listing carries both: the session's three keys and the
  agent's `cells`, unpaged (paging by `limit` and `next` is the agent operation's, phase 6). A
  particular entity is found with `extentOf:` and its key, not by position in `cells`.
- **Examples use the tutorial's names.** The field that may be unknown is `expected_close`
  (`erp_unknown`). `close_date` exists too, from `erp_forecast` (erp_forecast.py:17-19), which
  semantic chapter 2a installs; M0 to M2 do not install it. No type of the tutorial's ERP has a
  `tax_id`. The statement example names `erp.User.pipeline`, a subject of the tutorial ERP, rather
  than `erp.SalesOrder.total`, which belongs to the agent experiment's database
  (`docs/kit/semantic/erp_experiment.py`).

## 6. Open points left to phases 1 to 3

Each is named here and decided in its phase's plan, reviewed before code (spec section 11). None is
decided by this note; a point marked **Answered** names the plan, gate and decision that settled it.

1. **The registry module spelling** (phase 2): how a Smalltalk program declares a registry module,
   its `extends` and its super sends, the file names the `Import from:` lines of section 4 use,
   and how an imported module becomes known to a space (Python's `modules_mapping`).
2. **The D110 classes** (phase 3 reads through one generic entity-record class; phase 5 designs a
   Smalltalk class per declared type).
3. **The JSON writer**: how `describe:` and `answer` are written as JSON for the step-6 comparison,
   and whether that comparison is textual or decoded (spec section 11, phase 6).
   **Answered** by the phase-3 plan and the gate of 2026-12-20 (`docs/superpowers/plans/2026-12-20-phase3-semantic-read.md`, S3-J):
   one writer, `PBSemanticJson`, writes the forms Python's `to_json` writes (Task 2b) and
   reads them back (`fromJson:kind:`, Task 18); every harness compares through the one strict comparator,
   `tests/interop/compare_semantic.py --strict` (decision P3-5).
4. **How accessors are provided**: generated methods from the catalog, or a `doesNotUnderstand:`
   that consults it; the reader sees the same names either way.
   **Answered** by the phase-3 plan and the gate of 2026-12-20 (`docs/superpowers/plans/2026-12-20-phase3-semantic-read.md`, S3-A, gate question Q1):
   `PBEntityVersion`'s `doesNotUnderstand:` answers the catalog's names verbatim, a name
   starting with `_` is no accessor, and any other selector raises the normal `doesNotUnderstand:` error,
   an explicit departure from P2-18 for entity versions (decision P3-27). A name a rename left answers as
   its element's current name, and `record` answers the record as read, converted by the version's
   migrations (decisions P3-9 and P3-32, gate item Q8, accepted by controller ruling pending the
   maintainer's confirmation).
   **Refined by decision P3-46** (follows rc6; plan Task 20, a controller ruling pending the maintainer's
   confirmation): after the catalog's names, a version answers what its registry defines for its record, as
   rc6's `record[name]` does: a unary message any definition (a module's method, a data default, a stored
   value), a keyword message a method only, and a method only at the arity its block takes; anything else is
   still the `doesNotUnderstand:` error. `aVersion resolve: aName` names the definition found.
5. **Read-only access to v7 and v8 spaces** (phase 1): an explicit open mode or a refusal at
   commit, with its text (spec section 11). The programs of section 4 read through `snapshotAt:`
   and need no commit either way.
6. **The query answer beyond `query`, `rows`, `version`**: whether `answer` carries `caveats` and
   `diagnostics` as Python does, and `explain`, `terms` and the version's `ref`, which the handoff
   calls "Python's own output, not defined by the format".
   **Answered** by the phase-3 plan and the gate of 2026-12-20 (`docs/superpowers/plans/2026-12-20-phase3-semantic-read.md`, S3-R, gate question Q2):
   `answer` answers a `PBModelAnswer` with `rows`, `query`, `version`, `versionRef`,
   `diagnostics`, `caveats`, `explain` and `terms` (an absent key answers an empty Array), and
   `asDictionary` for Python's dictionary (decision P3-28).
7. **The other query parts**: `of_type`, `aggregate`, `group_by`, `as_of`, `since`, `valid_at` in
   a tree (chapters M5 and M6, phase 3).
   **Answered** by the phase-3 plan and the gate of 2026-12-20 (`docs/superpowers/plans/2026-12-20-phase3-semantic-read.md`, S3-Q, gate question Q2):
   each is an operator of `PBModelQuery` that answers a new immutable query, chained with
   parentheses, never with a cascade (decision P3-28).
   **Amended** by decision P3-6 (2026-12-20): one aggregate per query, as rc6's tree has it
   (`["count"]` or `[op, term]`): `aggregate: PBAggregate count` or `aggregate: (PBAggregate sum: aTerm)`
   (`min:`, `max:`, `avg:` alike), the term a `PBAttr` expression or a path String; `groupBy:` takes
   terms; `orderBy: #aggregate descending: true` orders grouped rows by the aggregate. A row's key is
   the operation's name (`row at: 'sum'`). The builder `PBAggregates`, with several operations and
   `as:` names, is withdrawn: rc6 has no tree for it.
8. **The handoff's declaration spelling** uses `PBField named: 'credit_limit'`, while `PBField`
   already exists in `query.st` as the key-term builder (`PBField class >> path:`). Whether the
   declaration reuses that class or takes another name is the phase-5 declaration design (chapter
   M7). **Answered** by S1-D, approved by the maintainer on 2026-12-19 (decision P2-11): the declaration
   spelling is settled in phase 2, not phase 5.
9. **The operations that show the model's limits**: `coverage`, `commit_report`, `verbalization`
   (session.py:518, :570, :548), and the agent's `check_answerable`, spelled by the phases of the
   chapters that use them (M5, M9, M11).
   **Answered** by the phase-3 plan and the gate of 2026-12-20 (`docs/superpowers/plans/2026-12-20-phase3-semantic-read.md`, "Sketch point 9", gate question Q3):
   `verbalization` is ported in phase 3 (Task 18), because the agent `describe` contains
   it; `coverage`, `commit_report` and `check_answerable` stay in phase 6; `reports` and `write_reports`
   are read in phase 3 (Task 11), because `describe` contains them. The step-6 agent subset is brought
   forward to phase 3 as Task 18 (decision P3-29).
10. **Descriptions as objects**: whether phase 3 adds a description object over `describe:`'s
    data (section 7, a1).
    **Answered** by the phase-3 plan and the gate of 2026-12-20 (`docs/superpowers/plans/2026-12-20-phase3-semantic-read.md`, S3-D, gate question Q2):
    yes, accepted by the maintainer on 2026-12-18 (decision P3-3): `describe:` answers a
    `PBDescription`, with `attributeNamed:`, `roleNamed:` and `intentNamed:` answering a
    `PBDescribedElement` or nil, `at:` for every other key and `asDictionary` for Python's dictionary;
    chapters M0 to M2 use it. `describe:` of a name the catalog does not describe raises
    `PBValidationError` (decision P3-2). Gate answer Q2 approved it with S3-Q and S3-R (decision P3-28).
    A lineage answers `PBLineageMember` objects in the same way, with `asDictionary` for rc6's data form
    (spelling S3-L; decisions P3-9 and P3-33, gate item Q9, accepted by controller ruling pending the
    maintainer's confirmation).
11. **The model track's database in the corpus** (phase 1): phase 1's corpus generator must write
    the database of `examples/model/build_erp.py` (P0-8), so that phase 3 points the model programs
    at it through `PROTOBASEST_MODEL_ERP`.

## 7. Review record

Reviewed by an independent reviewer subagent on 2026-12-18 in place of the maintainer (absent); the
maintainer may overrule. The findings, by the reviewer's labels, with the fix or the reason each
stands:

| Finding | Summary | Fix, or why it stands |
|---|---|---|
| a1 | `describe:` and `entities` answer dictionaries walked with string keys: Python transliterated. | **Stands.** A description is the model's data, the one form every consumer reads (spec 7.4, "one truth, many consumers") and the one step 6 compares with Python's. A Smalltalk object over it would be a second representation of the catalog that can drift from the first, the failure the tutorial teaches. Its keys are the catalog's vocabulary, as accessor names are. Entities, the reader's objects, are objects. Phase 3 may add a description object over the data (section 6, point 10); the M0 and M1 lines that walk it would then change. |
| a2 | `answer` returns Python's dictionary; `version` a dictionary. | **Fixed.** `PBModelQuery` has `PBQuery`'s terminals (`asArray`, `do:`, `first`, `firstOrNil`) and `members`; `answer` stays for step 6. `version` answers the Integer (c1). |
| a3 | Underscore selectors are Python identifiers used as selectors; the maintainer should rule. | **Stands, for the maintainer.** The reason (no name mapping to drift) is in section 5; the call is recorded in `docs/decisions.md` section 6 as open to the maintainer's overruling. |
| b1 | No way to reach a particular entity; `cells first` is arbitrary; programs cannot assert. | **Fixed.** `extentOf:` (Python's `["extent", type]`) with `where:` on the key, and `members`; M1 and M2 start from `ann` by `login`. |
| b2 | Registry modules: R-P4 refuses the open without their Smalltalk versions; no spelling given. | **Fixed.** The first row and section 4 import the modules; their spelling and how a space learns them are phase 2's (section 6, point 1). |
| b3 | No identity operation, although M2 teaches identity. | **Fixed.** `cell`, and `=`/`hash` by entity and stored record, as Python's `Version`. M2 checks `deal owner = ann`. |
| b4 | M1's "where it comes from, who uses it": `provenance` not named; no "who uses it". | **Fixed.** `provenance` is named in the `describe:` row; `verifiedQueriesOf:` (Python's `verified_queries`) is spelled, the draft deciding whether M1 shows it. |
| b5 | M0's "what the model is not": no operation named. | **Fixed.** M0 states the limits in prose; the operations are section 6, point 9. |
| c1 | `version` answers an Integer on four receivers; a Dictionary breaks the protocol. | **Fixed.** `version` answers the Integer; `versionRef` the base64 text. |
| c2 | `PBEntityVersion` reads as a database-version class; its `at:` differs from `PBObject >> at:`. | **Stands.** It is a version: the entity as one database version holds it, immutable, as Python's `Version`; the database-version classes are views of the database, this one of an entity, and the name says which. `at:` answers the entity's attribute, stored, defaulted or computed, which is what the reader of the model asks; the record as read alone is `record at:`, the `PBObject` protocol unchanged; the stored state, before the version's migrations convert it, is `aSnapshot getMutable: aCell` (amended by decision P3-9, following rc6's `Version.record`, `entities.py:675-683`). |
| d1 | "`erp.Opportunity` has no `close_date`" is false: `erp_forecast` adds it. | **Fixed.** Section 5 cites erp_forecast.py:17-19 and says M0 to M2 do not install it. |
| d2 | "No value answers `nil`" is false for defaults and `many` ends. | **Fixed.** Defaults, `nil` only without one, empty members for an absent end (section 3, section 5). |
| o1 | "A v7/v8 space opens, a commit is refused" contradicts open point 5. | **Fixed.** The first row defers it to phase 1. |
| o2 | `entityAt:` takes a cell name, Python's `get` a handle; not recorded. | **Fixed.** Recorded in section 5. |
| o3 | Which database M0 to M2 read, and that it holds `erp_unknown`, is not said. | **Fixed.** Section 1, "The database M0 to M2 read". |
| o4 | Programs only print; `lesson` undeclared. | **Fixed.** Every program checks what it prints with `Lesson`, imported and declared. |
| o5 | `Lexer.cpp:242-246` is the symbol-literal path. | **Fixed.** Cites :65, entered from :360. |
| o6 | `PBAttr` lacks `isMissing`. | **Fixed.** Added. |

Departures from the planner's proposal (the plan's Task 1 table), each recorded in
`docs/decisions.md` section 6: the operators chain instead of cascading; `entities` answers the
session's keys plus `cells`; examples use `expected_close` and `erp.User.pipeline`; the answers
about the model keep Python's value kinds and leave the JSON forms to the writer. After review:
`version` answers the Integer and `versionRef` the text; `extentOf:`, `members`, `cell`,
`verifiedQueriesOf:`, `isMissing` and the query terminals are added; absent values follow
Python's defaults.
