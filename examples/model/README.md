# The programs of the model track

The programs quoted by the chapters of the [model track](../../docs/tutorial/model/README.md). Each is
self-checking: it asserts what it prints with the `Lesson` helper of `examples/tutorial/_lesson.st`
(each check adds to a failures count; the last line is `<label> ok (N checks)`, or `<label> FAILED` with
exit status 1), and `tests/run_tests.sh` compares that last line with the program's `EXPECT` line.

## The placeholder convention

The chapters are written before the code they show. Until the read API of
`docs/superpowers/specs/2026-12-18-read-api-sketch.md` exists (phase 3, protoBaseST 0.5.0), every
program starts with these four lines, the second and third of the guard being the same in every file:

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

Chapters M0 and M1 read the ERP database that `proto_db`'s `docs/kit/semantic/erp_experiment.py` writes
at the tag `v2.0.0rc6` (`build(space_path)`: database `erp`, registry modules `erp_model` and
`erp_sales`, deterministic data). The programs take the space directory from the environment variable
`PROTOBASEST_MODEL_ERP`. Phase 1's corpus writes it; to build it by hand from a `proto_db` checkout at
that tag, with `proto_db`'s requirements installed (it refuses msgpack older than 1.2.0):

```sh
PYTHONPATH="$PROTOBASE_REPO:$PROTOBASE_REPO/docs/kit/semantic" \
  python3 -c 'import erp_experiment, sys; erp_experiment.build(sys.argv[1])' /tmp/erp-space
PROTOBASEST_MODEL_ERP=/tmp/erp-space STPATH=src protost examples/model/00_why_a_model_1_simple.st
```

The `Import from: 'erp_model'.` and `Import from: 'erp_sales'.` lines name the Smalltalk versions of the
registry modules the database lists; their spelling is phase 2's.

## The programs

| Program | Quoted by | Waits for |
| --- | --- | --- |
| [`00_why_a_model_1_simple.st`](00_why_a_model_1_simple.st) | [M0 Why a model](../../docs/tutorial/model/00-why-a-model.md), example 1 | Phase 3 (0.5.0) |
| [`00_why_a_model_2_realistic.st`](00_why_a_model_2_realistic.st) | [M0 Why a model](../../docs/tutorial/model/00-why-a-model.md), example 2 | Phase 3 (0.5.0) |
| [`00_why_a_model_3_edge.st`](00_why_a_model_3_edge.st) | [M0 Why a model](../../docs/tutorial/model/00-why-a-model.md), example 3 | Phase 3 (0.5.0) |
| [`00_why_a_model_exercises.st`](00_why_a_model_exercises.st) | [M0 Why a model](../../docs/tutorial/model/00-why-a-model.md), exercises | Phase 3 (0.5.0) |

The programs of M1 to M6 wait for phase 3 as well; those of M7 to M13 for the phase of their chapter.
