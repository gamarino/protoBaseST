# Phase 0: the Documentation Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Write the concept guide, the glossary skeleton, the model track's README and drafts of chapters M0 to M2 (samples pending, placeholder programs that skip), the guards that keep them honest, and a fresh-reader review of the result, before any code of the rc6 parity programme.

**Architecture:** Documentation only. A short design note first fixes the Smalltalk spelling of the read API of phases 2 and 3, so the drafts quote one API; an independent reviewer subagent stands in for the absent maintainer and is flagged in `docs/decisions.md`. Chapters quote placeholder programs under `examples/model/` that print `SKIP: pending phase 3` and stop, so `tests/run_tests.sh` stays green while the quoted code is still checked against them. Three guards: the existing link checker (`tests/docs/markdown_anchors.sh`), an extended `tests/docs/tutorial_chapters_sync.sh`, and a new glossary-order check.

**Tech Stack:** Markdown (diagrams in Mermaid or ASCII), bash + `python3 -I` for the guards (the house style of `tests/docs/*.sh`), protoST 0.17.x for the runner.

**Spec:** `docs/superpowers/specs/2026-12-18-rc6-parity-design.md` (section 6 "Phase 0" and section 7 in full). Read both before Task 1.

## Global Constraints

- English only, professional; the product is `proto_db`, never "ProtoDB"; protoBaseST stands "in the tradition GemStone opened", never as its successor (spec 4).
- `ProtoBase` is read only, at the tag `v2.0.0rc6` (`3b81342`): `git -C "$PROTOBASE_REPO" show v2.0.0rc6:<path>`.
- No code under `src/`; phase 0 "needs no code" (spec 6). Placeholder programs under `examples/model/` only.
- The documentation must not assume the vocabulary: a reader needs no term (ontology, class in the modelling sense, role, cardinality) before the chapter that teaches it (spec 3.3, 7.1). Ideas first in plain words, then the name.
- Every chapter follows the seven-part pattern of spec 7.5, in that order, with those headings: "The problem", "Examples", "Ask the model", "The copy that drifts", "Where Python sees the same thing", "Exercises", "What this does not do".
- The running example is the ERP of `examples/erp` and of `proto_db`'s tutorial (users, groups, persons, opportunities, quotes) (spec 7.5). M1 starts from a database Python wrote, nothing declared by the reader.
- Samples are marked *pending* until the code runs them (spec 7.6): every model chapter carries the line `> **Pending:** the code of this chapter runs from phase 3 (protoBaseST 0.5.0). Until then its programs skip.` under its title.
- The maintainer is absent; every review the spec gives the maintainer is done by an independent reviewer subagent and recorded as such in `docs/decisions.md` (section "6. The rc6 parity programme").
- Each task runs its own checks; the full `tests/run_tests.sh` runs once, in Task 11 (spec 4, audits once).
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No `rm -rf`, no `git clean`; temporary files in the session scratchpad.
- New Markdown files are `git add`ed before `tests/docs/markdown_anchors.sh` runs: it checks tracked files only (`git ls-files '*.md'`), and skips `docs/superpowers/`.

## Review Focus

1. A glossary term used in prose before its chapter (M0 says "entity type", taught in M2): caught by `model_glossary_order.sh` (Task 3), including plural forms and terms inside headings; not inside code.
2. A placeholder program that does not skip (a guard line deleted by an edit) fails the runner with an undefined global instead of skipping: Task 5 pins the exact guard lines and Task 8's sync check verifies every `examples/model/*.st` carries them while its chapter says *Pending*.
3. A Python block in a model chapter that is not `proto_db`'s real code: Task 8 checks each Python block against the rc6 file it names (`git show v2.0.0rc6:<path>`), never against a copy.
4. A relative link from a model chapter to a chapter not written yet (M3-M13): the README table shows those chapters as plain text, not links; `markdown_anchors.sh` catches any link left (Tasks 4 and 9).
5. A reader who can follow M1 but cannot say what "the definition lives in the database" means: Task 10's acceptance question, asked to both personas verbatim.

---

## File Structure

| Path | Responsibility |
|---|---|
| `docs/superpowers/specs/2026-12-18-read-api-sketch.md` | The Smalltalk spelling of the phase-2/3 read API the drafts quote (Task 1) |
| `docs/concepts/README.md` and six idea pages | The concept guide, no code (Task 2) |
| `docs/tutorial/model/glossary.md` | Term, plain definition, chapter, Smalltalk analogue (Task 3) |
| `tests/docs/model_glossary_order.sh` | No term before its chapter (Task 3) |
| `docs/tutorial/model/README.md` | The track's entry: M0-M13 table, "How each chapter works" (Task 4) |
| `docs/tutorial/model/00-why-a-model.md`, `01-ask-the-model.md`, `02-things-and-kinds.md` | Chapter drafts (Tasks 5-7) |
| `examples/model/NN_<slug>_{1_simple,2_realistic,3_edge,exercises}.st`, `examples/model/README.md` | Placeholder programs the chapters quote (Tasks 5-7) |
| `tests/docs/tutorial_chapters_sync.sh` | Extended to the model track (Task 8) |
| `docs/tutorial/README.md`, `README.md` | The model track as the entry point (Task 9) |
| `docs/decisions.md` | New section "6. The rc6 parity programme": the planner's and reviewer's calls (Tasks 1, 10) |
| `CHANGELOG.md` | `## Unreleased`, subsection "Documentation (rc6 parity, phase 0)" (every task adds its line) |

---

### Task 1: The read API sketch, reviewed

**Files:**
- Create: `docs/superpowers/specs/2026-12-18-read-api-sketch.md`
- Modify: `docs/decisions.md` (append section `## 6. The rc6 parity programme` with a table `| # | Call | Why | Cost if wrong |`, rows `P0-1` onward), `CHANGELOG.md`

**Interfaces:**
- Consumes: the handoff (`git show v2.0.0rc6:docs/kit/semantic/protoBaseST-handoff.md`, "Declaration spelling", "What to implement"), `proto_db/semantic/session.py` at the tag (`semantic(source)`, `describe` :457, `list_entities` :632, `version` :653, `get` :676, `query` :771, `statements` :1215, `lineage` :764), `docs/kit/semantic/queries.py` (the query trees), `src/protobase/space.st` (`PBObjectSpace storage:`, `openDatabase:`, `PBDatabase history`, `snapshotAt:`), `src/protobase/query.st` (PBQuery's style: immutable, `where:`, `orderBy:`, `take:`, `project:`; no `select:`, ruling IQ2; `=` not overridden, IC4).
- Produces: the names Tasks 5-7 quote. The note must fix exactly these (the spelling below is the planner's proposal, call P0-1; the note adopts it unless the review in Step 3 gives a reason, and then records the change as a ruling):

| Python (`proto_db` rc6) | Smalltalk spelling (phases 2/3) |
|---|---|
| `ObjectSpace(FileStorage(dir))`, `open_database("erp")` | `PBObjectSpace storage: (PBFileStorage path: dir)`, `space openDatabase: 'erp'` (unchanged; a v7/v8 space opens; a commit is refused, phase 1) |
| `semantic(tr)`, `semantic(snapshot)` | `aTransaction model`, `aSnapshot model`: a `PBModelView` over that version |
| `list_entities(filter)` | `aModelView entities`, `aModelView entitiesMatching: 'erp.'`: an Array of Dictionaries `type_name`, `cells`, as Python's |
| `describe(t)`, `describe(t, qualifiers=q)` | `aModelView describe: 'erp.Opportunity'`, `describe: t qualifiers: aDictionary`: the JSON-ready Dictionary Python answers |
| `version()` | `aModelView version`: Dictionary `number`, `ref` (base64 text) |
| `get(handle)`; `order.customer.name` | `aModelView entityAt: 'erp.Opportunity#<32 hex>'` answers a `PBEntityVersion`; accessors are the catalog names verbatim (`deal owner name`, `deal close_date`), plus `at: 'close_date'`; a catalogued attribute with no value answers `nil` (absent), `PBUnknown default`, `PBNoValue default` as stored |
| `query(tree)` | `(aModelView from: aCell via: 'opportunities') where: ((PBAttr named: 'stage') eq: 'won'); orderBy: 'amount' descending: true; take: 5; project: #('title' 'amount'); answer` (a `PBModelQuery`, immutable like PBQuery); `aModelView query: aTree` takes Python's JSON tree as Arrays and Dictionaries; `aModelQuery asTree` answers it |
| `db.history()`, `db.snapshot_at(entry)` / `snapshot_at(ref_text)` | `db history`, `db snapshotAt: anEntry`, `db snapshotAt: aRefText` (phase 1) |
| `statements(subject=, kind=)` as of a version | `(db snapshotAt: anEntry) model statementsAbout: 'erp.SalesOrder.total'`, `statementsAbout:kind:` |
| `UNKNOWN`, `NO_VALUE`; `is_unknown`, `has_no_value` | `PBUnknown default`, `PBNoValue default` (phase 1 values); in a query `(PBAttr named: 'tax_id') isUnknown`, `hasNoValue` |
| `lineage(handle)`, `valid_at` | `aModelView lineageOf: anEntity`, `aModelView validAt: aDate` (named only; chapters M0-M2 do not use them) |

- [ ] **Step 1: Write the note.** Sections, in order: 1 Purpose and status ("design note for documentation; binding on phases 2 and 3 unless their plans record a change"); 2 Sources read (the citations of Interfaces, with file:line); 3 The table above, one row per operation, each with a one-line example in ERP terms; 4 What the reader sees, per M0-M2, as five-line programs; 5 Where the spelling departs from Python and why (anti-goal 3.3: reads as Smalltalk; `project:` not `select:`, IQ2; accessor names verbatim, so `credit_limit` stays `credit_limit` and no name mapping exists to drift); 6 Open points left to phases 2 and 3 (registry module spelling, D110 classes, JSON writer), each named, none decided here; 7 Review record (filled in Step 4).
- [ ] **Step 2: Self-check.** Run `grep -n 'ProtoDB\|successor' docs/superpowers/specs/2026-12-18-read-api-sketch.md`. Expected: no line. Every Python name of section 3 exists at the tag: `for n in describe list_entities version query statements lineage get; do git -C ../ProtoBase show v2.0.0rc6:proto_db/semantic/session.py | grep -q "def $n(" || echo MISSING $n; done`. Expected: no output.
- [ ] **Step 3: Independent review.** Dispatch a fresh reviewer subagent (general-purpose, no context from this session) with this brief: "Review `docs/superpowers/specs/2026-12-18-read-api-sketch.md` in protoBaseST as the maintainer would. Read `docs/superpowers/specs/2026-12-18-rc6-parity-design.md` sections 3.3, 6 (phases 2, 3) and 7; the handoff `git -C ../ProtoBase show v2.0.0rc6:docs/kit/semantic/protoBaseST-handoff.md`; `src/protobase/query.st` header. Report: (a) a spelling that is Python transliterated rather than Smalltalk; (b) an operation M0-M2 need that the note lacks; (c) a name clashing with an existing protoBaseST selector or class (`grep -rn` in `src/protobase`); (d) anything stated about proto_db that the tag contradicts. One line per finding, with the line of the note." Do not give it this plan or your opinion.
- [ ] **Step 4: Fix or answer every finding** in the note; section 7 lists each finding, the fix or the reason it stands, and the line "Reviewed by an independent reviewer subagent on <date> in place of the maintainer (absent); the maintainer may overrule."
- [ ] **Step 5: Ledger.** Append to `docs/decisions.md` section 6 rows `P0-1` (the read API spelling, the note's path, "reviewed by subagent, not by the maintainer"), `P0-2` (placeholders skip with an unconditional guard, not a class probe: a probe could keep skipping after phase 3 without anyone noticing), `P0-3` (Python samples are quoted from `proto_db`'s own rc6 tutorial files, checked against the tag). CHANGELOG line. Commit `docs: read API sketch for the model tutorial, reviewed`.

### Task 2: The concept guide

**Files:**
- Create: `docs/concepts/README.md`, `docs/concepts/01-copies-and-drift.md`, `02-things-kinds-and-facts.md`, `03-relations-and-roles.md`, `04-rules-and-how-strongly.md`, `05-meaning-that-changes.md`, `06-one-truth-many-consumers.md`
- Modify: `CHANGELOG.md`

**Interfaces:**
- Consumes: spec 7.2-7.4; `proto_db`'s `docs/tutorial/semantic-model/00-why-a-model.md` at the tag for the argument (not to copy: these readers are Smalltalkers).
- Produces: the anchors Task 4's README and the chapters link to: each idea page has a level-1 heading equal to its idea name, and `README.md` has a section `## From idea to chapter`.

- [ ] **Step 1: Write the pages.** Each idea page: under 120 lines; a business situation from the ERP first; the idea in plain words; then its name; one diagram (a Mermaid block ```` ```mermaid ```` or an ASCII block ```` ```text ````); no Smalltalk and no Python code. `README.md`: who it is for (spec 7.1), the reading order, and `## From idea to chapter`, a table `| Idea | Plain words | Chapter that makes it run | Runs from |` with one row per idea mapped as spec 7.4 does (copies and drift: M0, M1; things, kinds and facts: M2; relations and roles: M3; rules and how strongly: M9; meaning that changes: M6, M10; one truth, many consumers: M11, M13), chapter names as plain text until they exist (only M0-M2 are links).
- [ ] **Step 2: Checks.** `git add docs/concepts && tests/docs/markdown_anchors.sh` (expected: exit 0). `grep -rnE '^```(smalltalk|python)' docs/concepts` (expected: no output: the guide has no code). `grep -c '^| ' docs/concepts/README.md` is at least 8 (header, rule, six ideas). `grep -rn 'ProtoDB' docs/concepts` (expected: no output).
- [ ] **Step 3:** CHANGELOG line. Commit `docs: concept guide of the model track`.

### Task 3: The glossary skeleton and the order guard

**Files:**
- Create: `docs/tutorial/model/glossary.md`, `tests/docs/model_glossary_order.sh`
- Modify: `CHANGELOG.md`

**Interfaces:**
- Consumes: `proto_db`'s `docs/tutorial/semantic-model/glossary.md` at the tag (the term list to start from), spec 7.4 (chapter table).
- Produces: the glossary format the guard reads and every later chapter extends: one Markdown table with header exactly `| Term | Plain definition | Taught in | Smalltalk analogue |`; `Taught in` is `M0` to `M13` or `concepts`; `Smalltalk analogue` is text or exactly `no analogue`; rows in alphabetical order by term; a term may list variants after a slash (`entity type / entity types`).

- [ ] **Step 1: Write the guard first.** `tests/docs/model_glossary_order.sh` (header comment in the style of `tests/docs/markdown_anchors.sh`; `python3 -I`; exit 1 with one line per problem, exit 0 printing `model glossary: <n> terms, <m> chapters checked`). Rules:
  1. The table parses: four columns, `Taught in` matches `^(M([0-9]|1[0-3])|concepts)$`, `Smalltalk analogue` non-empty, rows sorted case-insensitively, no duplicate term.
  2. For each chapter file `docs/tutorial/model/NN-*.md` (NN = 00..13, Mk with k = int(NN)), its prose is the text outside fenced blocks and inline code spans, HTML comments removed. A term taught in Mj with j > k that occurs in that prose (case-insensitive, whole words, the term or a listed variant, plus the forms ending in `s` or `es`) is an error `docs/tutorial/model/NN-x.md:<line>: "<term>" is taught in Mj`.
  3. A term taught in Mk whose chapter file exists must occur in that chapter's prose (error otherwise: "taught in Mk but not used there").
  4. `docs/tutorial/model/README.md` is checked as M0 (it is read first). `docs/concepts/` and the glossary itself are not checked.
- [ ] **Step 2: Run it before the glossary exists.** `tests/docs/model_glossary_order.sh`. Expected: FAIL, `docs/tutorial/model/glossary.md: no such file`.
- [ ] **Step 3: Write the glossary.** An introduction (four lines: what it is, how chapters link to it, the analogue column's meaning) and the table: at least these terms with their chapters from spec 7.4: source of truth, drift, model, catalog (M0); describe, definition, provenance, module (M1); entity, entity type, attribute, value, identity, cell (M2); relation, role, cardinality, relationship (M3); computed value, maintained aggregate (M4); query, unknown, no value (M5); version, as-of read, statement (M6); declaration (M7); extension, load order, C3 linearization (M8); constraint, rule level, audit (M9); proposal, attribution, migration (M10); agent operation (M11); valid time, lineage, type as data (M12). Analogue examples: entity type: "a class, but stored and versioned in the database, readable by Python; see M2"; role: "no analogue"; load order: "the order a Monticello/Metacello load applies packages, but stored and deterministic".
- [ ] **Step 4: Run it.** `git add docs/tutorial/model/glossary.md && tests/docs/model_glossary_order.sh && tests/docs/markdown_anchors.sh`. Expected: PASS (no chapter exists yet: rules 2 and 3 have nothing to check).
- [ ] **Step 5:** CHANGELOG line. Commit `docs: glossary skeleton of the model track and its order guard`.

### Task 4: The model track's README

**Files:**
- Create: `docs/tutorial/model/README.md`
- Modify: `CHANGELOG.md`

**Interfaces:**
- Consumes: spec 7.4 (table), 7.5 (pattern), 7.6, 7.7; Task 2's anchors; Task 3's glossary.
- Produces: the entry Task 9 links to.

- [ ] **Step 1: Write it.** Sections: what the track teaches (spec 7.2, the habit "ask the model first"), for whom (7.1), status (*pending*: the chapters run from phase 3, release 0.5.0; drafts today), `## The chapters`: the M0-M13 table of spec 7.4 with a column `Runs from`, chapter titles linked only for M0-M2, `## How each chapter works`: the seven parts of 7.5, one sentence each, and how examples are checked (programs under `examples/model/`, quoted code checked by `tests/docs/tutorial_chapters_sync.sh`, Python samples are `proto_db`'s own files at `v2.0.0rc6`), `## How the drafts are reviewed` (7.7, the two personas), links to `docs/concepts/README.md` and `glossary.md`, and which track to read first (this one; the storage tutorial `../README.md` for storage, concurrency, cluster and queries). It must use no glossary term taught after M0 (the guard checks it as M0).
- [ ] **Step 2: Checks.** `git add docs/tutorial/model/README.md && tests/docs/markdown_anchors.sh && tests/docs/model_glossary_order.sh`. Expected: PASS. If the guard flags a term, rephrase in plain words; never move the term's chapter to make it pass.
- [ ] **Step 3:** CHANGELOG line. Commit `docs: README of the model track`.

### Task 5: Chapter M0 draft, "Why a model", and the placeholder convention

**Files:**
- Create: `docs/tutorial/model/00-why-a-model.md`, `examples/model/README.md`, `examples/model/00_why_a_model_1_simple.st`, `00_why_a_model_2_realistic.st`, `00_why_a_model_3_edge.st`, `00_why_a_model_exercises.st`
- Modify: `docs/tutorial/model/glossary.md` (only if the chapter adds a term), `CHANGELOG.md`

**Interfaces:**
- Consumes: Task 1's note (sections 3, 4), Task 3's glossary.
- Produces: the placeholder convention every model program follows until phase 3 lifts it. Lines 1-4 of each `.st`, exactly:

```smalltalk
"EXPECT: m00_1 ok (3 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
```

  then `Import from: 'protobase'.` and the program as phase 3 will run it, self-checking (each check prints nothing and adds to a failures collection; the last line prints `m00_1 ok (N checks)` with the EXPECT text), written against the note's spelling. The EXPECT label is `mNN_<1|2|3|x>`. (Checked: protoST resolves an undefined global only when the statement runs, so the code after `Smalltalk exit: 0.` parses and never runs; a run prints `SKIP: pending phase 3` as its last line, which `tests/run_tests.sh` counts as skipped.)

- [ ] **Step 1: Write the four programs** with the guard. Run `tests/run_tests.sh examples/model`. Expected: 4 skipped, 0 failed.
- [ ] **Step 2: Write `examples/model/README.md`**: the convention above, the table `| Program | Quoted by | Waits for |` (phase 3 for M0-M6), and that phase 3's plan removes the guard lines.
- [ ] **Step 3: Write the chapter**: title, the *Pending* line of Global Constraints, the seven parts with spec 7.5's headings. M0 content (spec 7.4): the truth kept in copies (the ERP's "won opportunity" defined in a report's SQL, in the app, in an agent prompt), drift, source of truth, and an explicit "What the model is not authoritative for" (data that stays in another system; who wrote a commit is declared, not authenticated, D75). Every ```smalltalk block names its program `<!-- example: examples/model/00_why_a_model_1_simple.st -->` (one per program used). Python: `<!-- python: examples/tutorial/semantic/00_why_a_model.py -->` and a ```python block copied line for line from that file at the tag.
- [ ] **Step 4: Checks.** `git add docs/tutorial/model examples/model && tests/docs/model_glossary_order.sh && tests/docs/markdown_anchors.sh && tests/run_tests.sh examples/model`. Expected: PASS, PASS, 4 skipped.
- [ ] **Step 5: Block check by hand** (the guard comes in Task 8): every non-blank line of each ```smalltalk block appears, in order, in a program the chapter names: `python3 -I` one-liner or eye; Task 8 automates it.
- [ ] **Step 6:** CHANGELOG line. Commit `docs: draft of model chapter M0, placeholder programs`.

### Task 6: Chapter M1 draft, "Ask the model"

**Files:**
- Create: `docs/tutorial/model/01-ask-the-model.md`, `examples/model/01_ask_the_model_{1_simple,2_realistic,3_edge,exercises}.st`
- Modify: `examples/model/README.md` (rows), `docs/tutorial/model/glossary.md`, `CHANGELOG.md`

**Interfaces:**
- Consumes: Task 1's note; the database M1 opens is the one `docs/kit/semantic/erp_experiment.py` `build(space_path)` writes at the tag (database `erp`, modules `erp_model` and `erp_sales`, deterministic data, qualified `definition` statements of `erp.SalesOrder.total` per business unit and `value_meaning` statements; read its docstring, lines 1-20). Phase 1's corpus (plan `2026-12-18-phase1-read-formats-5-8.md`, Task 11) writes it; phase 3 points the programs at it. The programs take its directory from the environment variable `PROTOBASEST_MODEL_ERP` (documented in the chapter and in `examples/model/README.md`).
- Produces: M1 as spec 7.4 states it: "Open the ERP database Python wrote, ask what a business term means, where it comes from, who uses it, before any vocabulary. The reader leaves able to open a database and ask `describe` and one query, knowing the definition lives in the database."

- [ ] **Step 1: Programs.** simple: open the space, `model describe: 'erp.SalesOrder'`, print the `meaning` of `total`; realistic: the same with `qualifiers: {'business_unit' -> 'Retail'}` and its provenance (the statement id), then one query (the orders of one company, via a cell found through `model entities`); edge: a term the catalog does not name ("advertising spend"): `describe:` answers what Python answers (the note names it; Python raises `ProtoValidationError` for an unknown type, check `session.py:457-508` and state the Smalltalk error class the note chose). Guard lines as Task 5. Run `tests/run_tests.sh examples/model`. Expected: 8 skipped.
- [ ] **Step 2: Chapter.** Seven parts; no word of the glossary taught after M1 (entity, attribute, role: say "a kind of thing", "a field", "a link" in plain words); the closing sentence of "Ask the model" states, in one line, that the definition read lives in the database and changes there, not in the code. Python part: `<!-- python: docs/kit/semantic/erp_experiment.py -->` with a block quoted from it (the statements it writes).
- [ ] **Step 3: Checks** as Task 5 Step 4. Expected: PASS, PASS, 8 skipped.
- [ ] **Step 4:** CHANGELOG line. Commit `docs: draft of model chapter M1, ask the model`.

### Task 7: Chapter M2 draft, "Things and kinds"

**Files:**
- Create: `docs/tutorial/model/02-things-and-kinds.md`, `examples/model/02_things_and_kinds_{1_simple,2_realistic,3_edge,exercises}.st`
- Modify: `examples/model/README.md`, `docs/tutorial/model/glossary.md`, `CHANGELOG.md`

**Interfaces:**
- Consumes: Task 1's note (accessors, `entityAt:`, `PBEntityVersion`); spec 7.3 (entity type vs Smalltalk class, head on).
- Produces: the M2 terms of Task 3 (entity, entity type, attribute, value, identity, cell) taught in this chapter's prose.

- [ ] **Step 1: Programs.** simple: an opportunity read through accessors (`deal title`, `deal stage`, `deal owner login`); realistic: two versions of the same entity (its cell stays, its values change: identity vs value); edge: the pitfall of 7.3, shown, not told: the image has no class `Opportunity`, yet the entity reads; a Smalltalk class of that name added to the image changes nothing the database says (the type is data; D110 is named as phase 3/5 material, not used). Guards. Run `tests/run_tests.sh examples/model`. Expected: 12 skipped.
- [ ] **Step 2: Chapter.** Seven parts; a section inside "The problem" or "The copy that drifts" titled "An entity type is not a class", listing what is familiar (accessors, instances) and what differs (stored, versioned, attributed, readable by Python and an agent; a class is code in one image). Python: `<!-- python: examples/tutorial/erp_model.py -->` quoting the `Opportunity` declaration lines 61-74.
- [ ] **Step 3: Checks** as Task 5 Step 4. Expected: PASS, PASS, 12 skipped.
- [ ] **Step 4:** CHANGELOG line. Commit `docs: draft of model chapter M2, things and kinds`.

### Task 8: The sync guard covers the model track

**Files:**
- Modify: `tests/docs/tutorial_chapters_sync.sh` (header comment and the Python body)
- Test: the script itself, plus a negative check in Step 1

**Interfaces:**
- Consumes: the conventions of Tasks 5-7 (`<!-- example: examples/model/X -->`, `<!-- python: <path at the tag> -->`, the four guard lines).
- Produces: one guard for both tracks; Task 10 and phase 3 rely on it.

- [ ] **Step 1: Write the failing check.** Copy `docs/tutorial/model/01-ask-the-model.md` to the scratchpad, change one quoted Smalltalk line in the repository copy, run `tests/docs/tutorial_chapters_sync.sh`. Expected today: PASS (the model track is not checked: this is the gap). Restore the line.
- [ ] **Step 2: Extend the script.** Additions, keeping every current rule:
  1. Chapters also include `docs/tutorial/model/[0-9][0-9]-*.md`; their `example:` lines may name `examples/model/...`; each must name at least one existing program.
  2. Every `examples/model/[0-9][0-9]_*.st` (and `.sh`, `.py`) must be named by a model chapter.
  3. A model chapter's ```python blocks are checked against the file of its `<!-- python: <path> -->` lines at `v2.0.0rc6` (`git -C "$PROTOBASE_REPO" show v2.0.0rc6:<path>`, `PROTOBASE_REPO` defaulting to `../ProtoBase` as the runner's); when the checkout is missing and `PROTOBASE_REPO_EXPLICIT` is empty, print `SKIP: Python samples not checked (no ProtoBase checkout)` and go on; when it was named and is missing, fail.
  4. A model chapter that carries the *Pending* line: every program it names starts with the four guard lines of Task 5 (byte for byte, the EXPECT text aside). A chapter without the line: none of its programs carries them.
  5. The summary line counts model blocks separately: `... ; model track: <b> blocks in <c> chapters, <p> programs pending`.
- [ ] **Step 3: Run the negative check again** (the edited line from Step 1). Expected: FAIL naming `docs/tutorial/model/01-ask-the-model.md:<line>`. Restore; run again. Expected: PASS with the model counts (3 chapters, 12 programs pending).
- [ ] **Step 4:** Run `tests/run_tests.sh tests/docs`. Expected: PASS. CHANGELOG line. Commit `tests: the chapter sync guard covers the model track`.

### Task 9: The model track becomes the entry point

**Files:**
- Modify: `docs/tutorial/README.md` (a first section `## Start here: the model track` above "If you come from another object database"), `README.md` (the `## Tutorials` table at line 208: a first row for the model track and the concept guide; the documentation table near line 304: rows for `docs/concepts/` and `docs/tutorial/model/`), `CHANGELOG.md`

**Interfaces:**
- Consumes: Tasks 2, 4.
- Produces: the links readers follow.

- [ ] **Step 1: Edit.** The new rows say the track is drafted and runs from 0.5.0 (phase 3), and which track to read first (spec 7.4: the model track; the storage tutorial for storage, concurrency, cluster and queries). The README keeps its statement that protoBaseST reads `proto_db` up to `v2.0.0rc4` today.
- [ ] **Step 2: Checks.** `tests/docs/markdown_anchors.sh && tests/docs/reference_selectors.sh`. Expected: PASS (if `reference_selectors.sh` flags a backticked selector of the new text that the API sketch names, add it to `tests/docs/pending_selectors.tsv` with task `P3` and extend the script's task pattern to accept `P2`-`P3`, documenting it in its header; otherwise write the selector out of backticks).
- [ ] **Step 3:** CHANGELOG line. Commit `docs: the model track is the tutorial's entry point`.

### Task 10: Learner review by two fresh readers

**Files:**
- Create: `docs/tutorial/model/reviews/2026-12-phase0.md` (the two reports, verbatim, and the disposition of each finding)
- Modify: whatever the findings touch (chapters, concept guide, glossary, README), `docs/decisions.md` (row `P0-4`), `CHANGELOG.md`

**Interfaces:**
- Consumes: spec 7.7.
- Produces: the review protocol later phases repeat (the brief below is the protocol).

- [ ] **Step 1: Dispatch two reviewer subagents in parallel**, fresh, with no other context. Common brief: "You are reading a draft tutorial as a learner. Read, in order, `docs/concepts/README.md` and its pages, `docs/tutorial/model/README.md`, chapters `00`, `01`, `02` and the glossary, in protoBaseST. Do not read source code or specs. Report: (1) every place you could not follow, quoting the sentence; (2) every term you needed before it was explained, with where; (3) what you could do at the end, concretely; (4) answer in your own words, from M1 alone: what does 'the definition lives in the database' mean, and why does it matter?" Persona A: "You are a Smalltalker from the FAST community, fluent in classes, messages and image-based development, who knows GemStone or Soil and has never studied ontologies, conceptual modelling or UML." Persona B: "You are a programmer who knows neither Smalltalk nor ontologies; you know some Python and come from a university course."
- [ ] **Step 2: Record** both reports verbatim in the review file.
- [ ] **Step 3: Fix or answer every finding** in the text (spec 7.7: "fixed or answered in the text"); the review file lists, per finding, the change (file:line) or the sentence that answers it. A persona answer to question 4 that is wrong or vague is a finding against M1.
- [ ] **Step 4: Re-run the guards** `tests/docs/model_glossary_order.sh && tests/docs/tutorial_chapters_sync.sh && tests/docs/markdown_anchors.sh`. Expected: PASS.
- [ ] **Step 5:** Ledger row `P0-4`: "Learner review of M0-M2 done by two subagent personas (spec 7.7); acceptance of G5 for M1 recorded in the review file; the maintainer has not reviewed the drafts." CHANGELOG line. Commit `docs: learner review of the model track drafts, findings fixed`.

### Task 11: Phase 0 verification

**Files:**
- Modify: `CHANGELOG.md` (the phase-0 subsection read through once, one line per deliverable)

- [ ] **Step 1:** `tests/run_tests.sh` (the full default run; no `--audit`: phase 0 touches no cluster timer). Expected: every test PASS or SKIP as before this phase, plus 12 new skips under `examples/model`; 0 failed. Record the totals line in the commit body.
- [ ] **Step 2:** `git status --short` shows nothing untracked under `docs/` or `examples/model/`; `git diff --stat <phase-0 base>..HEAD -- src/` is empty (no code).
- [ ] **Step 3:** Commit `docs: phase 0 of the rc6 parity programme verified` (body: the runner's totals and the guards' summary lines).

---

## Self-review (done when the plan was written)

- Spec coverage: phase 0's four deliverables (concept guide: Task 2; glossary skeleton: Task 3; M0-M2 drafted against the phase-3 read API with samples pending: Tasks 1, 5-7; learner-review protocol: Task 10) and section 7 (7.4 structure: Tasks 2-4, 9; 7.5 pattern: Global Constraints and Tasks 5-7; 7.6 timing: the *Pending* line and the guard; 7.7: Task 10). The reference (`docs/reference.md`) and FAST material of 7.4 belong to later phases (they document code), not to phase 0.
- "Drafts are shown to the maintainer as soon as they exist" (7.6) cannot be done unattended: recorded in `P0-1` and `P0-4`; the drafts are in the repository for the maintainer.
- Names used across tasks: `PBModelView`, `PBEntityVersion`, `PBModelQuery`, `PBAttr`, `PBUnknown default`, `PBNoValue default` (Task 1) are the ones Tasks 5-7 quote; `PBUnknown`/`PBNoValue` match phase 1's plan Task 3.
