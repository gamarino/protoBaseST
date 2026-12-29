# The programs of the model track

The programs quoted by the chapters of the [model track](../../docs/tutorial/model/README.md). Each is
self-checking: it asserts what it prints with the `Lesson` helper of `examples/tutorial/_lesson.st`
(each check adds to a failures count; the last line is `<label> ok (N checks)`, or `<label> FAILED` with
exit status 1), and `tests/run_tests.sh` compares that last line with the program's `EXPECT` line.

## The placeholder convention

The chapters are written before the code they show. Until the API a program needs exists, the program
starts with these four lines (the programs of M0 to M6 and M8 carried them until phase 3, protoBaseST
0.5.0, brought the read API of `docs/superpowers/specs/2026-12-18-read-api-sketch.md`, and carry none now). Lines 2 to 4 are the same in every file; line 1's label and count
change with the program:

```smalltalk
"EXPECT: m00_1 ok (3 checks)"
"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'SKIP: pending phase 3' displayNl.
Smalltalk exit: 0.
```

then `Import from: 'protobase'.` and the program as phase 3 will run it. protoST resolves an undefined
global only when the statement runs, so the code after `Smalltalk exit: 0.` parses and never runs; a run
prints `SKIP: pending phase 3` as its last line, which `tests/run_tests.sh` counts as skipped. The label
of the `EXPECT` line is `mNN_<1|2|3|x>`: the chapter number, then the simple, realistic and edge
examples and the exercises' solutions. Phase 3's plan removes the two lines `'SKIP: ...' displayNl.` and
`Smalltalk exit: 0.` from every program whose API it delivers, and the `PENDING` comment with them.

A program that waits for an earlier step names that step instead (`"PENDING: phase 2 Task 14 ..."` and
`'SKIP: pending phase 2 Task 14' displayNl.`); `tests/docs/tutorial_chapters_sync.sh` checks the form: the
`PENDING` comment and the `SKIP` line name the same step. Chapter M8's programs 1, 3 and the exercises
carried that guard until phase 2's Task 14 removed it: they read only the runtime registry, which phase 2
brings. Example 2 kept the phase-3 guard until phase 3's Task 20 removed it.

## The database they read

The programs read one ERP database, written by Python with `proto_db` 2.0.0rc6:
[`build_erp.py`](build_erp.py) builds it (call P0-8 of [`docs/decisions.md`](../../docs/decisions.md)). It
installs the tutorial ERP's registry modules `erp_model`, `erp_sales`, `erp_unknown` and `erp_pricing`,
writes deterministic data (Ann with a won, a lost and two open deals, deal 1 moved on by a later commit, her
review; Bob with one; three customer companies with sales orders in both business units; an unknown and a
no-value `expected_close`; two quotes of deal 4 sent to a contact before and after she changed company; the
widget's price agreement, and the gadget's two, the second succeeding the first from a date) and accepts the
statements of `proto_db`'s `docs/kit/semantic/erp_experiment.py` (including what "sales" means in each
business unit, the defined concept `erp.BusinessUnit.booked_sales`, and what each order state code means),
with one migration, the rename of a product's `sku` to `code`. Its docstring lists the data and which chapter needs it. It
imports the modules and the statements from the `proto_db` checkout; it copies nothing.
[`run_with_erp_database.sh`](run_with_erp_database.sh) builds it, and chapter M4's second database below, with the
pinned rc6 venv and runs every program of M0 to M6 against them; `tests/run_tests.sh` runs that script, and not
the programs themselves (they are on its exclusion list, as the M8 programs are below).

`PROTOBASE_REPO` names that checkout: a clone or an export of `proto_db` at the tag `v2.0.0rc6`
(`git -C <clone> archive v2.0.0rc6 | tar -x -C <dir>` makes one). It defaults to `../ProtoBase`, as for
`tests/run_tests.sh`; the builder refuses any other `proto_db` release, and `proto_db`'s requirements must
be installed (it refuses msgpack older than 1.2.0). The programs take the space directory from the
environment variable `PROTOBASEST_MODEL_ERP`. Phase 1's corpus generator must write this database (P0-8). By
hand, from the repository's root, with the rc6 venv (`tests/interop/setup_venv_rc6.sh`), which holds the
export and the requirements; a program runs from `examples/model/`, because its
`Import from: '../tutorial/_lesson'.` is relative to that directory:

```sh
REPO=$PWD
SPACE=$(mktemp -d)
PROTOBASE_REPO=$REPO/tests/interop/.venv-rc6/protobase tests/interop/.venv-rc6/bin/python examples/model/build_erp.py $SPACE/erp
cd examples/model
PROTOBASEST_MODEL_ERP=$SPACE/erp STPATH=$REPO/src protost 00_why_a_model_1_simple.st
```

The `Import from: 'protobase/modules/erp_model'.`, `'protobase/modules/erp_sales'`,
`'protobase/modules/erp_unknown'` and `'protobase/modules/erp_pricing'` lines load the Smalltalk versions of the registry modules the database
lists, which protoBaseST ships in `src/protobase/modules/` (phase 2, decision P2-1). The path is resolved on
`STPATH`, like `'protobase'`, so it does not depend on the directory a program runs from.

Chapter M8 reads a second database, written the same way by [`build_modules.py`](build_modules.py): the
database of chapter 8 of `proto_db`'s storage tutorial, with the registry modules `erp_model`, `erp_labels`
and `erp_crm` installed (in that order, the data written after `erp_model`, so that no record was rewritten
when the later two were installed) and two of Ann's deals. Its docstring lists the data and the versions
the chapter reads. The M8 programs take its space directory from `PROTOBASEST_MODEL_MODULES`, and import
the Smalltalk versions of the three modules (`Import from: 'protobase/modules/erp_crm'.` and its two
dependencies). Phase 1's corpus writes this database too (`model/modules`):

```sh
REPO=$PWD
SPACE=$(mktemp -d)
PROTOBASE_REPO=$REPO/tests/interop/.venv-rc6/protobase tests/interop/.venv-rc6/bin/python examples/model/build_modules.py $SPACE/modules
cd examples/model
PROTOBASEST_MODEL_MODULES=$SPACE/modules STPATH=$REPO/src protost 08_modules_and_extension_1_simple.st
```

Without `PROTOBASEST_MODEL_MODULES` an M8 program prints a `SKIP:` line and stops, which helps when you run
one by hand. `tests/run_tests.sh` does not run the M8 programs that carry no pending guard itself: they are on
its exclusion list, as the ERP demo's step scripts are, and
[`run_with_modules_database.sh`](run_with_modules_database.sh) is their test. It builds the database with the
pinned rc6 venv (`tests/interop/setup_venv_rc6.sh`; it skips, exit 77, without it), sets the variable, runs
every M8 program that carries no pending guard and checks its `EXPECT` line, showing each result as a `NOTE:`
line; it fails when such a program is missing from the exclusion list, or a guarded one is on it. It also
stages the chapter's second writer (`proto_db` installs `erp_crm` over a space protoBaseST has open) and checks
the section "When another program installs a module": the mismatch text it quotes and `'USD'` after
`reloadRegistry:`. Example 2 joined the exclusion list when phase 3 removed its guard.

Chapter M4's edge example reads a third database, written by
[`build_python_rule.py`](build_python_rule.py): `erp_model` and the module `erp_python_rule`
([`erp_python_rule.py`](erp_python_rule.py)), whose computed value `python_expected` is a Python function, with
Ann and her deal 1. Its Smalltalk version is [`_erp_python_rule.st`](_erp_python_rule.st); the edge program
takes the space directory from `PROTOBASEST_MODEL_PYTHON_RULE`. The database is kept apart from the ERP one on
purpose: a reader without a module's Smalltalk version is refused that database (decision P2-2), and the other
chapters must not depend on a module that only Python can compute. Phase 1's corpus writes it too
(`model/python_rule`). By hand, from the repository's root, as for the ERP database:

```sh
REPO=$PWD
SPACE=$(mktemp -d)
PROTOBASE_REPO=$REPO/tests/interop/.venv-rc6/protobase tests/interop/.venv-rc6/bin/python examples/model/build_erp.py $SPACE/erp
PROTOBASE_REPO=$REPO/tests/interop/.venv-rc6/protobase tests/interop/.venv-rc6/bin/python examples/model/build_python_rule.py $SPACE/python_rule
cd examples/model
PROTOBASEST_MODEL_ERP=$SPACE/erp PROTOBASEST_MODEL_PYTHON_RULE=$SPACE/python_rule STPATH=$REPO/src protost 04_what_is_computed_3_edge.st
```

## The programs

| Program | Quoted by | Waits for |
| --- | --- | --- |
| [`00_why_a_model_1_simple.st`](00_why_a_model_1_simple.st) | [M0 Why a model](../../docs/tutorial/model/00-why-a-model.md), example 1 | Phase 3 (0.5.0; runs) |
| [`00_why_a_model_2_realistic.st`](00_why_a_model_2_realistic.st) | [M0 Why a model](../../docs/tutorial/model/00-why-a-model.md), example 2 | Phase 3 (0.5.0; runs) |
| [`00_why_a_model_3_edge.st`](00_why_a_model_3_edge.st) | [M0 Why a model](../../docs/tutorial/model/00-why-a-model.md), example 3 | Phase 3 (0.5.0; runs) |
| [`00_why_a_model_exercises.st`](00_why_a_model_exercises.st) | [M0 Why a model](../../docs/tutorial/model/00-why-a-model.md), exercises | Phase 3 (0.5.0; runs) |
| [`01_ask_the_model_1_simple.st`](01_ask_the_model_1_simple.st) | [M1 Ask the model](../../docs/tutorial/model/01-ask-the-model.md), example 1 | Phase 3 (0.5.0; runs) |
| [`01_ask_the_model_2_realistic.st`](01_ask_the_model_2_realistic.st) | [M1 Ask the model](../../docs/tutorial/model/01-ask-the-model.md), example 2 | Phase 3 (0.5.0; runs) |
| [`01_ask_the_model_3_edge.st`](01_ask_the_model_3_edge.st) | [M1 Ask the model](../../docs/tutorial/model/01-ask-the-model.md), example 3 | Phase 3 (0.5.0; runs) |
| [`01_ask_the_model_exercises.st`](01_ask_the_model_exercises.st) | [M1 Ask the model](../../docs/tutorial/model/01-ask-the-model.md), exercises | Phase 3 (0.5.0; runs) |
| [`02_things_and_kinds_1_simple.st`](02_things_and_kinds_1_simple.st) | [M2 Things and kinds](../../docs/tutorial/model/02-things-and-kinds.md), example 1 | Phase 3 (0.5.0; runs) |
| [`02_things_and_kinds_2_realistic.st`](02_things_and_kinds_2_realistic.st) | [M2 Things and kinds](../../docs/tutorial/model/02-things-and-kinds.md), example 2 | Phase 3 (0.5.0; runs) |
| [`02_things_and_kinds_3_edge.st`](02_things_and_kinds_3_edge.st) | [M2 Things and kinds](../../docs/tutorial/model/02-things-and-kinds.md), example 3 | Phase 3 (0.5.0; runs) |
| [`02_things_and_kinds_exercises.st`](02_things_and_kinds_exercises.st) | [M2 Things and kinds](../../docs/tutorial/model/02-things-and-kinds.md), exercises | Phase 3 (0.5.0; runs) |
| [`03_relations_and_roles_1_simple.st`](03_relations_and_roles_1_simple.st) | [M3 Relations and roles](../../docs/tutorial/model/03-relations-and-roles.md), example 1 | Phase 3 (0.5.0; runs) |
| [`03_relations_and_roles_2_realistic.st`](03_relations_and_roles_2_realistic.st) | [M3 Relations and roles](../../docs/tutorial/model/03-relations-and-roles.md), example 2 | Phase 3 (0.5.0; runs) |
| [`03_relations_and_roles_3_edge.st`](03_relations_and_roles_3_edge.st) | [M3 Relations and roles](../../docs/tutorial/model/03-relations-and-roles.md), example 3 | Phase 3 (0.5.0; runs) |
| [`03_relations_and_roles_exercises.st`](03_relations_and_roles_exercises.st) | [M3 Relations and roles](../../docs/tutorial/model/03-relations-and-roles.md), exercises | Phase 3 (0.5.0; runs) |
| [`04_what_is_computed_1_simple.st`](04_what_is_computed_1_simple.st) | [M4 What is computed](../../docs/tutorial/model/04-what-is-computed.md), example 1 | Phase 3 (0.5.0; runs) |
| [`04_what_is_computed_2_realistic.st`](04_what_is_computed_2_realistic.st) | [M4 What is computed](../../docs/tutorial/model/04-what-is-computed.md), example 2 | Phase 3 (0.5.0; runs) |
| [`04_what_is_computed_3_edge.st`](04_what_is_computed_3_edge.st) | [M4 What is computed](../../docs/tutorial/model/04-what-is-computed.md), example 3 | Phase 3 (0.5.0; runs) |
| [`04_what_is_computed_exercises.st`](04_what_is_computed_exercises.st) | [M4 What is computed](../../docs/tutorial/model/04-what-is-computed.md), exercises | Phase 3 (0.5.0; runs) |
| [`05_asking_well_1_simple.st`](05_asking_well_1_simple.st) | [M5 Asking well](../../docs/tutorial/model/05-asking-well.md), example 1 | Phase 3 (0.5.0; runs) |
| [`05_asking_well_2_realistic.st`](05_asking_well_2_realistic.st) | [M5 Asking well](../../docs/tutorial/model/05-asking-well.md), example 2 | Phase 3 (0.5.0; runs) |
| [`05_asking_well_3_edge.st`](05_asking_well_3_edge.st) | [M5 Asking well](../../docs/tutorial/model/05-asking-well.md), example 3 | Phase 3 (0.5.0; runs) |
| [`05_asking_well_exercises.st`](05_asking_well_exercises.st) | [M5 Asking well](../../docs/tutorial/model/05-asking-well.md), exercises | Phase 3 (0.5.0; runs) |
| [`06_history_1_simple.st`](06_history_1_simple.st) | [M6 History](../../docs/tutorial/model/06-history.md), example 1 | Phase 3 (0.5.0; runs) |
| [`06_history_2_realistic.st`](06_history_2_realistic.st) | [M6 History](../../docs/tutorial/model/06-history.md), example 2 | Phase 3 (0.5.0; runs) |
| [`06_history_3_edge.st`](06_history_3_edge.st) | [M6 History](../../docs/tutorial/model/06-history.md), example 3 | Phase 3 (0.5.0; runs) |
| [`06_history_exercises.st`](06_history_exercises.st) | [M6 History](../../docs/tutorial/model/06-history.md), exercises | Phase 3 (0.5.0; runs) |
| [`08_modules_and_extension_1_simple.st`](08_modules_and_extension_1_simple.st) | [M8 Modules and extension](../../docs/tutorial/model/08-modules-and-extension.md), example 1 | Phase 2 (runs) |
| [`08_modules_and_extension_2_realistic.st`](08_modules_and_extension_2_realistic.st) | [M8 Modules and extension](../../docs/tutorial/model/08-modules-and-extension.md), example 2 | Phase 3 (0.5.0; runs) |
| [`08_modules_and_extension_3_edge.st`](08_modules_and_extension_3_edge.st) | [M8 Modules and extension](../../docs/tutorial/model/08-modules-and-extension.md), example 3 | Phase 2 (runs) |
| [`08_modules_and_extension_exercises.st`](08_modules_and_extension_exercises.st) | [M8 Modules and extension](../../docs/tutorial/model/08-modules-and-extension.md), exercises | Phase 2 (runs) |

`build_erp.py`, `build_modules.py` and `build_python_rule.py` are not programs of a chapter, nor are the module
files `erp_python_rule.py` and `_erp_python_rule.st`: the test runner does not run them;
`run_with_erp_database.sh` and `run_with_modules_database.sh` are tests, not chapter programs; the runner runs the
first as two entries, `run_with_erp_database_00_03.sh` and `run_with_erp_database_04_06.sh`. The
programs of M7 and M9 to M13 will wait for the phase of their chapter.

## The drafts that write (phase 5)

`07_declaring_a_model_*.st`, `09_rules_and_how_strongly_*.st`, `10_meaning_that_changes_*.st`,
`12_time_and_identity_*.st` and `08_modules_and_extension_4_install.st` write the model from Smalltalk. Each
creates its own database in a new temporary directory, so none needs a builder. They run since phase 5 wrote
the model: M12's first two examples and its exercises last, since Task 16 (enforced enumerations).

## The G6 demonstration (phase 5)

[`G6.md`](G6.md) is the script of the demonstration for the FAST talk, and [`g6_demo.sh`](g6_demo.sh) runs it
and is its test (it needs the rc6 venv, exit 77 without it): `build_erp.py` writes the ERP database with
`proto_db`; [`g6_demo.st`](g6_demo.st) opens it from Smalltalk, describes two types, answers two questions,
proposes the data type `erp.SupportTicket` and a data extension of `erp.Person` in one attributed transaction,
accepts both and fills them in a second, evolves the model in a third (a migration renames the ticket's
`subject` to `title`), and asks about the result before and after each change; then
[`g6_python_reads_back.py`](g6_python_reads_back.py), with `proto_db` and no new model code, asks the same
questions of the same versions. The two answer sets are compared strictly (`tests/interop/compare_semantic.py
--strict`), and `proto_db`'s verifier accepts the space, with a dump equal to protoBaseST's. `g6_demo.st` takes
its arguments from `g6_demo.sh`, so it is on the runner's exclusion list.
