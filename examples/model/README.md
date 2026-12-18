# The programs of the model track

The programs quoted by the chapters of the [model track](../../docs/tutorial/model/README.md). Each is
self-checking: it asserts what it prints with the `Lesson` helper of `examples/tutorial/_lesson.st`
(each check adds to a failures count; the last line is `<label> ok (N checks)`, or `<label> FAILED` with
exit status 1), and `tests/run_tests.sh` compares that last line with the program's `EXPECT` line.

## The placeholder convention

The chapters are written before the code they show. Until the read API of
`docs/superpowers/specs/2026-12-18-read-api-sketch.md` exists (phase 3, protoBaseST 0.5.0), every
program starts with these four lines. Lines 2 to 4 are the same in every file; line 1's label and count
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

## The database they read

The programs read one ERP database, written by Python with `proto_db` 2.0.0rc6:
[`build_erp.py`](build_erp.py) builds it (call P0-8 of [`docs/decisions.md`](../../docs/decisions.md)). It
installs the tutorial ERP's registry modules `erp_model`, `erp_sales` and `erp_unknown`, writes
deterministic data (Ann with a won, a lost and two open deals, deal 1 moved on by a later commit, her
review; Bob with one; three customer companies with sales orders in both business units; an unknown and a
no-value `expected_close`) and accepts the
statements of `proto_db`'s `docs/kit/semantic/erp_experiment.py` (including what "sales" means in each
business unit, the defined concept `erp.BusinessUnit.booked_sales`, and what each order state code means). Its docstring lists the data and which chapter needs it. It
imports the modules and the statements from the `proto_db` checkout; it copies nothing.

`PROTOBASE_REPO` names that checkout: a clone or an export of `proto_db` at the tag `v2.0.0rc6`
(`git -C <clone> archive v2.0.0rc6 | tar -x -C <dir>` makes one). It defaults to `../ProtoBase`, as for
`tests/run_tests.sh`; the builder refuses any other `proto_db` release, and `proto_db`'s requirements must
be installed (it refuses msgpack older than 1.2.0). The programs take the space directory from the
environment variable `PROTOBASEST_MODEL_ERP`. Phase 1's corpus generator must write this database (P0-8); by hand:

```sh
PROTOBASE_REPO=<proto_db at v2.0.0rc6> python3 examples/model/build_erp.py /tmp/erp-space
PROTOBASEST_MODEL_ERP=/tmp/erp-space STPATH=src protost examples/model/00_why_a_model_1_simple.st
```

The `Import from: 'erp_model'.`, `'erp_sales'` and `'erp_unknown'` lines name the Smalltalk versions of the
registry modules the database lists; their spelling is phase 2's.

## The programs

| Program | Quoted by | Waits for |
| --- | --- | --- |
| [`00_why_a_model_1_simple.st`](00_why_a_model_1_simple.st) | [M0 Why a model](../../docs/tutorial/model/00-why-a-model.md), example 1 | Phase 3 (0.5.0) |
| [`00_why_a_model_2_realistic.st`](00_why_a_model_2_realistic.st) | [M0 Why a model](../../docs/tutorial/model/00-why-a-model.md), example 2 | Phase 3 (0.5.0) |
| [`00_why_a_model_3_edge.st`](00_why_a_model_3_edge.st) | [M0 Why a model](../../docs/tutorial/model/00-why-a-model.md), example 3 | Phase 3 (0.5.0) |
| [`00_why_a_model_exercises.st`](00_why_a_model_exercises.st) | [M0 Why a model](../../docs/tutorial/model/00-why-a-model.md), exercises | Phase 3 (0.5.0) |
| [`01_ask_the_model_1_simple.st`](01_ask_the_model_1_simple.st) | [M1 Ask the model](../../docs/tutorial/model/01-ask-the-model.md), example 1 | Phase 3 (0.5.0) |
| [`01_ask_the_model_2_realistic.st`](01_ask_the_model_2_realistic.st) | [M1 Ask the model](../../docs/tutorial/model/01-ask-the-model.md), example 2 | Phase 3 (0.5.0) |
| [`01_ask_the_model_3_edge.st`](01_ask_the_model_3_edge.st) | [M1 Ask the model](../../docs/tutorial/model/01-ask-the-model.md), example 3 | Phase 3 (0.5.0) |
| [`01_ask_the_model_exercises.st`](01_ask_the_model_exercises.st) | [M1 Ask the model](../../docs/tutorial/model/01-ask-the-model.md), exercises | Phase 3 (0.5.0) |
| [`02_things_and_kinds_1_simple.st`](02_things_and_kinds_1_simple.st) | [M2 Things and kinds](../../docs/tutorial/model/02-things-and-kinds.md), example 1 | Phase 3 (0.5.0) |
| [`02_things_and_kinds_2_realistic.st`](02_things_and_kinds_2_realistic.st) | [M2 Things and kinds](../../docs/tutorial/model/02-things-and-kinds.md), example 2 | Phase 3 (0.5.0) |
| [`02_things_and_kinds_3_edge.st`](02_things_and_kinds_3_edge.st) | [M2 Things and kinds](../../docs/tutorial/model/02-things-and-kinds.md), example 3 | Phase 3 (0.5.0) |
| [`02_things_and_kinds_exercises.st`](02_things_and_kinds_exercises.st) | [M2 Things and kinds](../../docs/tutorial/model/02-things-and-kinds.md), exercises | Phase 3 (0.5.0) |

`build_erp.py` is not a program of a chapter: the test runner does not run it. The programs of M3 to M6
wait for phase 3 as well; those of M7 to M13 for the phase of their chapter.
