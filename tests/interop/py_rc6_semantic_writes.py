"""The write scenarios of phase 5, recorded under proto_db v2.0.0rc6 (plan phase 5, Task 2; decision P5-3).

Usage (run with the rc6 venv's Python, $PY_RC6 of env_rc6.sh, PYTHONPATH holding PYTHONPATH_RC6, never -I):
    python py_rc6_semantic_writes.py --list
    python py_rc6_semantic_writes.py SCENARIO DIR [--unseeded]
    python py_rc6_semantic_writes.py --sweep SPACE OUT.jsonl [MAPPING_JSON]
    python py_rc6_semantic_writes.py --plant KIND SPACE
    python py_rc6_semantic_writes.py --run SCENARIO TARGET [--unseeded]      (internal: the scenario's own process)

**The scenarios** (Not-confirmed item 4): one per tutorial chapter whose code writes the semantic layer, 09 to 13a of
``examples/tutorial/semantic`` at the tag, plus the kit demo (``docs/kit/semantic/semantic_demo.py``
``build_database``). SCENARIOS below maps each name to its source; TASK_SCENARIOS adds the scenarios a write task
writes for its crossed half (Task 9: ``task9_entity_writes``; Task 10: ``task10_relationship_writes``; Task 11:
``task11_intents_and_invariants``; Task 17: ``task17_pending_calls``, the calls over uncommitted writes of
``tests/fixtures/pending_cases.json``, whose probe records rc6_pending_replay.sh answers over protoBaseST
transactions in the three modes), recorded alike but not listed by ``--list``. A scenario is the chapter script itself, run as
the phase-3 corpus generator runs it (``py_rc6_corpus.run_script``: ``MemoryStorage`` kept on disk, every
``FileStorage`` copied), so every write the chapter makes, and every refusal it shows, is the scenario's. The kit
demo runs ``build_database`` (its steps 3 and 4, the demo's only writes) and is then swept as a chapter's space is;
its step 4 places orders from several threads, a conflict retried: the recorder starts each thread and runs it to
its end before the next (``serial_threads``), one of the schedules the demo allows, so that its writes, and the
order its checks find refused, are the same at every run, seeded or not (with the threads concurrent, the number of
attempts varies: 155 and 157 writes in two runs, against 123 serially).

**SCENARIO DIR** records one scenario into DIR (which must not exist or be empty) and writes ``DIR/recording.json``:

- ``answers``: per space, every semantic session call the script made and the recorder's sweeps of the space after it
  ended (``sweep:head``, ``sweep:history``), in the phase-3 recorder format (``py_rc6_semantic_record.py``'s
  docstring; that module records them, unchanged);
- ``dump``: per space, the dump proto_db v2.0.0rc6's verifier writes of it (``py_verify.py``: the verifier must
  accept the space, exit 0);
- ``refusals``: every write that raised, in order: ``{"write", "class", "text"}`` (the write's name, below);
- ``writes``: the number of writes per name: the outermost call, per thread, of a session write
  (``SemanticSession``'s ``create``, ``update``, ``reclassify``, ``link``, ``unlink``, ``relate``, ``unrelate``,
  ``supersede``, ``invoke``, ``note``, ``propose``, ``accept``, ``promote``, ``replace``, ``retract``,
  ``withdraw``, ``declare_migration``, ``extend``, ``declare_type``), of ``Transaction.install_module`` and
  ``Transaction.set_catalog_object``, and of ``proto_db.semantic.migrations.backfill`` (a write made inside
  another, such as the ``propose`` that ``declare_type`` makes, is part of the outer one); and, as
  ``attributed_transaction``, every transaction begun with an attribution (its commit writes it in the
  DatabaseRoot), which is not counted among the writes of ``counts``;
- ``counts``: ``answers`` (the session calls recorded), ``refusals`` (the calls that answered a refusal), ``writes``
  (the writes made), ``write_refusals`` (the writes that raised), ``pending_writes`` (the calls over uncommitted
  writes: a call on a transaction's session whose outcome differs from the same call on the version the
  transaction started from, P3-31) and ``after_writes`` (calls on a transaction after its own semantic writes);
- ``spaces``: the spaces the script wrote (``mem-<n>``, ``file-<n>``, as the corpus generator names them), each with
  its ``modules_mapping``; DIR/spaces/<name> holds a copy of each.

**Seeding (Not-confirmed item 1, decision P5-25).** rc6's random ids all come from ``uuid.uuid4``, called through the
module attribute: statement ids (``statements.new_statement_id``), cell names (``SemanticSession._new_cell``), atom
oids (``Atom._oid_locked``), segment names (``FileStorage``) and database origins; commit times from
``transactions._utc_now``. The scenario's process replaces ``uuid.uuid4`` with a generator over
``random.Random(SEED)`` (version-4 UUIDs) and ``_utc_now`` with a clock that starts at CLOCK_START and advances
CLOCK_STEP per call, never the checkout; it runs with ``PYTHONHASHSEED=0``. Two recordings of a scenario are then
byte-identical, and recording.json is pinned by its SHA-256 (``fetch_semantic_write_counts.sh``). ``--unseeded``
leaves both as rc6 has them (the finding's control: two unseeded recordings differ; the kit's schedule stays serial,
a schedule is not an id): an unseeded recording writes the same data under other ids, which is what the harness's
selftest checks against a seeded one. protoBaseST draws its own ids,
so a Python run and a Smalltalk run of one scenario are still compared with the ids mapped (P5-3, P5-22:
``compare_semantic.py --map-ids``).

**--sweep SPACE OUT.jsonl**: rc6's sweeps of a space written elsewhere (by protoBaseST: ``st_semantic_to_py.sh``),
``sweep:head`` and ``sweep:history`` of every database, one record per line in the recorder format. MAPPING_JSON is the space's ``modules_mapping`` (the
recording's, ``spaces.<name>.modules_mapping``: the kit demo maps its modules to ``docs.kit.semantic``; ``{}`` when
not given). Seeded, so its records do not depend on the process.

**--plant KIND SPACE**: the harness's selftest (``st_semantic_to_py_selftest.sh``) plants one difference in SPACE (a
copy), by one more commit made by rc6 in this process:

- ``sequence``: the stored statement whose key sorts first gets its ``sequence`` plus one (the reserved-root check
  of ``set_root_object`` is lifted in this process only, to write ``__semanticStatements`` back);
- ``catalog``: the stored ``__semanticCatalog`` of the first database that has one is written back with the
  attributes of its first type that has two or more in reverse order (the cache no longer the composition of its
  modules and statements; the verifier, which reads records, still accepts it);
- ``value``: a plain root ``planted`` set to 1: a valid write, so the verifier accepts the space, whose dump differs.

Exit 0 on success; 1 with the reason on stderr otherwise; 2 on a usage error.
"""
from __future__ import annotations

import base64
import datetime
import hashlib
import json
import os
import random
import shutil
import subprocess
import sys
import threading
import uuid

HERE = os.path.dirname(os.path.abspath(__file__))
ARCHIVE = os.path.join(HERE, ".venv-rc6", "protobase")
#: scenario name -> (archive source, how it runs: "script" or "kit").
SCENARIOS = {
    "09_statements_and_attribution": ("examples/tutorial/semantic/09_statements_and_attribution.py", "script"),
    "10_rules_and_reports": ("examples/tutorial/semantic/10_rules_and_reports.py", "script"),
    "11_migrations": ("examples/tutorial/semantic/11_migrations.py", "script"),
    "12_data_modules_and_notes": ("examples/tutorial/semantic/12_data_modules_and_notes.py", "script"),
    "13_richer_models": ("examples/tutorial/semantic/13_richer_models.py", "script"),
    "13a_identity_and_valid_time": ("examples/tutorial/semantic/13a_identity_and_valid_time.py", "script"),
    "kit_semantic_demo": ("docs/kit/semantic/semantic_demo.py", "kit"),
}
#: The task scenarios (phase 5, Task 9 on): a write scenario a task writes for its crossed half, recorded by name like
#: a chapter's but never listed (--list names the chapter scenarios, whose counts fetch_semantic_write_counts.sh pins).
#: The source is relative to the archive root, as a chapter's is; ``task9_entity_writes`` imports ew_base from its
#: own directory (run_script puts the script's directory on sys.path), and the harness's sweeps from PYTHONPATH.
TASK_SCENARIOS = {
    "task9_entity_writes": ("../../rc6_entity_modules/task9_scenario.py", "script"),
    "task10_relationship_writes": ("../../rc6_entity_modules/task10_scenario.py", "script"),
    "task11_intents_and_invariants": ("../../rc6_entity_modules/task11_scenario.py", "script"),
    "task17_pending_calls": ("../../rc6_entity_modules/task17_scenario.py", "script"),
}
ALL_SCENARIOS = {**SCENARIOS, **TASK_SCENARIOS}
SESSION_WRITES = ("create", "update", "reclassify", "link", "unlink", "relate", "unrelate", "supersede", "invoke",
                  "note", "propose", "accept", "promote", "replace", "retract", "withdraw", "declare_migration",
                  "extend", "declare_type")
TRANSACTION_WRITES = ("install_module", "set_catalog_object")
#: The tally's name for a transaction begun with an attribution (``Database.new_transaction(attribution=...)``, which
#: ``Database.run`` calls): the attribution its commit writes in the DatabaseRoot.
ATTRIBUTED = "attributed_transaction"
SEED = 20261227
CLOCK_START = datetime.datetime(2026, 12, 27, tzinfo=datetime.timezone.utc)
CLOCK_STEP = datetime.timedelta(milliseconds=1)
RECORDING = "recording.json"
WRITES_FILE = "_writes.json"
PLANTS = ("sequence", "catalog", "value")


def fail(message: str) -> int:
    print(f"py_rc6_semantic_writes: {message}", file=sys.stderr)
    return 1


# -- the scenario's process ---------------------------------------------------------------------------------------

def install_seeding() -> None:
    """Replace rc6's id and clock sources in this process (see the module docstring, "Seeding")."""
    from proto_db import transactions
    rng = random.Random(SEED)
    lock = threading.Lock()
    ticks = [0]

    def uuid4():
        with lock:
            return uuid.UUID(int=rng.getrandbits(128), version=4)

    def utc_now():
        with lock:
            ticks[0] += 1
            return CLOCK_START + ticks[0] * CLOCK_STEP

    uuid.uuid4 = uuid4
    transactions._utc_now = utc_now


class WriteTally:
    """Counts the outermost writes per thread and keeps the ones that raised (see the module docstring)."""

    def __init__(self):
        self.writes: dict = {}
        self.refusals: list = []
        self._lock = threading.Lock()
        self._local = threading.local()

    def wrap(self, owner, name: str, label: str) -> None:
        original = getattr(owner, name)
        tally = self

        def wrapper(*args, **kwargs):
            if getattr(tally._local, "depth", 0):
                return original(*args, **kwargs)
            tally._local.depth = 1
            try:
                with tally._lock:
                    tally.writes[label] = tally.writes.get(label, 0) + 1
                try:
                    return original(*args, **kwargs)
                except Exception as error:
                    with tally._lock:
                        tally.refusals.append({"write": label, "class": type(error).__name__, "text": str(error)})
                    raise
            finally:
                tally._local.depth = 0

        wrapper.__name__, wrapper.__doc__, wrapper.__wrapped__ = original.__name__, original.__doc__, original
        setattr(owner, name, wrapper)

    def install(self) -> None:
        from proto_db.semantic import migrations
        from proto_db.semantic.session import SemanticSession
        from proto_db.transactions import Transaction
        for name in SESSION_WRITES:
            self.wrap(SemanticSession, name, name)
        for name in TRANSACTION_WRITES:
            self.wrap(Transaction, name, name)
        self.wrap(migrations, "backfill", "backfill")
        from proto_db.transactions import Database
        begin = Database.new_transaction
        tally = self

        def new_transaction(db, *, attribution=None):
            if attribution is not None:
                with tally._lock:
                    tally.writes[ATTRIBUTED] = tally.writes.get(ATTRIBUTED, 0) + 1
            return begin(db, attribution=attribution)

        new_transaction.__wrapped__ = begin
        Database.new_transaction = new_transaction

    def write(self, target: str) -> None:
        with open(os.path.join(target, WRITES_FILE), "w", encoding="utf-8") as f:
            json.dump({"writes": dict(sorted(self.writes.items())), "refusals": self.refusals}, f, indent=1,
                      sort_keys=True)


def run_main(scenario: str, target: str, seeded: bool) -> int:
    """--run: the scenario in this process, through the phase-3 corpus generator's runners."""
    sys.path.insert(0, HERE)
    if seeded:
        install_seeding()
    tally = WriteTally()
    tally.install()
    import py_rc6_corpus
    source, how = ALL_SCENARIOS[scenario]
    if how == "script":
        status = py_rc6_corpus.run_script(os.path.join(ARCHIVE, source), target, record=True)
    else:
        status = run_kit(target)
    tally.write(target)
    return status


def serial_threads() -> None:
    """Run every thread this process starts to its end inside ``start`` (the kit's step 4; see SCENARIOS)."""
    def start(thread):
        thread._serially_ran = True
        thread.run()

    def join(thread, timeout=None):
        if not getattr(thread, "_serially_ran", False):
            original_join(thread, timeout)

    original_join = threading.Thread.join
    threading.Thread.start, threading.Thread.join = start, join


def run_kit(target: str) -> int:
    """The kit demo's writes (``build_database``) and the sweeps of its space, as ``py_rc6_corpus.run_kit`` and
    ``py_rc6_semantic_record.sweep_space_main`` record them (without the queries sweep: a write scenario sweeps
    the catalog, never cells)."""
    import traceback
    import py_rc6_semantic_record as semantic_record
    from proto_db import FileStorage, ObjectSpace
    sys.path.insert(0, ARCHIVE)
    os.makedirs(target, exist_ok=True)
    serial_threads()
    recorder = semantic_record.install_for_kit(target, SCENARIOS["kit_semantic_demo"][0])
    run = {"spaces": {}}
    try:
        from docs.kit.semantic import semantic_demo
        from docs.kit.semantic.queries import MAPPING
        semantic_demo.build_database(target)
        run["spaces"]["space"] = {"origin": None, "mapping": dict(MAPPING)}
        opened = ObjectSpace(FileStorage(os.path.join(target, "space")), modules_mapping=dict(MAPPING))
        try:
            recorder.sweep("space", opened)
        finally:
            opened.close()
        failed = semantic_record.finish_run(recorder, target)
        run["status"], run["detail"] = ("failed", failed) if failed else ("ok", "")
    except BaseException:                                  # noqa: BLE001 - reported to the parent
        run["status"], run["detail"] = "failed", traceback.format_exc()
    with open(os.path.join(target, "_run.json"), "w", encoding="utf-8") as f:
        json.dump(run, f, indent=1)
    return 0 if run["status"] == "ok" else 1


# -- the recording ------------------------------------------------------------------------------------------------

def _env() -> dict:
    env = dict(os.environ)
    # The caller's PYTHONPATH follows the fixed entries: a module a swept space lists is imported from it
    # (st_semantic_to_py.sh --written; phase 5 Task 7's rc6 fixture modules), and it never shadows them.
    caller = [p for p in os.environ.get("PYTHONPATH", "").split(os.pathsep) if p]
    env["PYTHONPATH"] = os.pathsep.join([ARCHIVE, os.path.join(ARCHIVE, "examples", "tutorial"), HERE, *caller])
    env["PYTHONHASHSEED"] = "0"
    env["PYTHONDONTWRITEBYTECODE"] = "1"
    return env


def _python(argv: list, cwd: str) -> subprocess.CompletedProcess:
    return subprocess.run([sys.executable, *argv], cwd=cwd, env=_env(), capture_output=True, text=True)


def _fresh(path: str) -> str:
    os.makedirs(path, exist_ok=True)
    return path


def record_main(scenario: str, outdir: str, seeded: bool) -> int:
    if scenario not in ALL_SCENARIOS:
        return fail(f"no scenario {scenario!r} (--list names them)")
    if os.path.exists(outdir) and os.listdir(outdir):
        return fail(f"{outdir} is not empty")
    outdir = os.path.abspath(_fresh(outdir))
    target = os.path.join(outdir, "run")
    argv = [os.path.abspath(__file__), "--run", scenario, target] + ([] if seeded else ["--unseeded"])
    done = _python(argv, _fresh(os.path.join(outdir, "cwd")))
    with open(os.path.join(outdir, "run.log"), "w", encoding="utf-8") as f:
        f.write(done.stdout + done.stderr)
    if not os.path.isfile(os.path.join(target, "_run.json")):
        return fail(f"the scenario {scenario}'s process wrote no _run.json (exit {done.returncode}): "
                    f"{(done.stdout + done.stderr)[-2000:]}")
    with open(os.path.join(target, "_run.json"), encoding="utf-8") as f:
        run = json.load(f)
    if done.returncode != 0 or run.get("status") != "ok":
        return fail(f"the scenario {scenario} failed ({run.get('status')}): {run.get('detail', '')[-2000:]}"
                    f"{done.stderr[-2000:]}")
    with open(os.path.join(target, WRITES_FILE), encoding="utf-8") as f:
        writes = json.load(f)
    records = []
    with open(os.path.join(target, "_semantic.jsonl"), encoding="utf-8") as f:
        for line in f:
            records.append(json.loads(line))
    if ALL_SCENARIOS[scenario][1] == "kit":
        spaces = {"space": run["spaces"]["space"]}
    else:
        spaces = {name: info for name, info in sorted(run["spaces"].items())
                  if os.path.isfile(os.path.join(target, name, "space.root"))}
    if not spaces:
        return fail(f"the scenario {scenario} wrote no space")
    answers, dumps = {}, {}
    for name, info in spaces.items():
        directory = os.path.join(target, name)
        copy = os.path.join(outdir, "spaces", name)
        shutil.copytree(directory, copy)
        out = os.path.join(outdir, "dumps", name + ".json")
        os.makedirs(os.path.dirname(out), exist_ok=True)
        verified = _python([os.path.join(HERE, "py_verify.py"), copy, "--out", out], _fresh(os.path.join(outdir, "cwd")))
        if verified.returncode != 0:
            return fail(f"rc6's verifier refused {scenario}'s space {name} (exit {verified.returncode}): "
                        f"{(verified.stdout + verified.stderr)[-2000:]}")
        with open(out, encoding="utf-8") as f:
            dumps[name] = json.load(f)
        answers[name] = [r for r in records if r["space"] == name]
    stray = [r for r in records if r["space"] not in spaces]
    if stray:
        return fail(f"{len(stray)} recorded calls name no space the scenario kept: {sorted({r['space'] for r in stray})}")
    counts = {"answers": len(records),
              "refusals": sum(1 for r in records if "refusal" in r),
              "pending_writes": sum(1 for r in records if r["pending_writes"]),
              "after_writes": sum(1 for r in records if r.get("after_writes")),
              "writes": sum(n for name, n in writes["writes"].items() if name != ATTRIBUTED),
              "write_refusals": len(writes["refusals"])}
    recording = {"scenario": scenario, "source": ALL_SCENARIOS[scenario][0], "seeded": seeded,
                 "spaces": {name: {"modules_mapping": info.get("mapping", {})} for name, info in spaces.items()},
                 "answers": answers, "dump": dumps, "refusals": writes["refusals"], "writes": writes["writes"],
                 "counts": counts}
    text = json.dumps(recording, ensure_ascii=False, sort_keys=True, indent=1) + "\n"
    with open(os.path.join(outdir, RECORDING), "w", encoding="utf-8") as f:
        f.write(text)
    digest = hashlib.sha256(text.encode("utf-8")).hexdigest()
    print(f"{scenario}: {counts['answers']} answers ({counts['refusals']} refusals, {counts['pending_writes']} over "
          f"uncommitted writes), {counts['writes']} writes ({counts['write_refusals']} refused), "
          f"{len(spaces)} spaces; sha256 {digest}")
    return 0


# -- the sweep of a space written elsewhere ------------------------------------------------------------------------

def sweep_main(space: str, out: str, mapping_text: str) -> int:
    if not os.path.isfile(os.path.join(space, "space.root")):
        return fail(f"no space at {space}")
    mapping = json.loads(mapping_text)
    if not isinstance(mapping, dict):
        return fail(f"the modules mapping is not a JSON object: {mapping_text}")
    if os.environ.get("PYTHONHASHSEED") != "0":
        done = _python([os.path.abspath(__file__), "--sweep", space, out, mapping_text], os.getcwd())
        sys.stdout.write(done.stdout)
        sys.stderr.write(done.stderr)
        return done.returncode
    sys.path.insert(0, HERE)
    install_seeding()
    import py_rc6_semantic_record as semantic_record
    from proto_db import FileStorage, ObjectSpace
    recorder = semantic_record.Recorder(lambda storage: "space", "sweep")
    opened = ObjectSpace(FileStorage(space), modules_mapping=mapping)
    try:
        recorder.sweep("space", opened)
    finally:
        opened.close()
    if recorder.failures:
        return fail("\n".join(recorder.failures))
    with open(out, "w", encoding="utf-8") as f:
        for record in recorder.records:
            f.write(json.dumps(record, ensure_ascii=False, sort_keys=True) + "\n")
    return 0


# -- the planted differences of the selftest -------------------------------------------------------------------------

def plant_main(kind: str, space: str) -> int:
    if kind not in PLANTS:
        return fail(f"no plant {kind!r} (one of {', '.join(PLANTS)})")
    if not os.path.isfile(os.path.join(space, "space.root")):
        return fail(f"no space at {space}")
    from proto_db import FileStorage, ObjectSpace, transactions
    from proto_db.catalog import atoms
    from proto_db.catalog.model import from_atoms, to_atoms
    from proto_db.semantic import statements as _statements
    transactions._check_not_reserved = lambda name: None      # this process only: the plant writes __ roots
    opened = ObjectSpace(FileStorage(space))
    try:
        for name in opened.list_databases():
            db = opened.open_database(name)
            tr = db.new_transaction()
            objects = tr._objects
            if kind == "value":
                tr.set_root_object("planted", 1)
            elif kind == "sequence":
                root = atoms.statements_root(objects)
                if root is None:
                    tr.abort()
                    continue
                items = sorted(_statements.statement_items(root), key=lambda item: item["id"])
                item = dict(items[0], sequence=items[0]["sequence"] + 1)
                tr.set_root_object(atoms.STATEMENTS_ROOT, root.set_at(item["id"], _statements.statement_record(item, tr)))
            else:
                catalog = atoms.semantic_catalog_root(objects)
                if catalog is None:
                    tr.abort()
                    continue
                model = from_atoms(catalog)
                reordered = next((t for t, e in sorted(model["entities"].items()) if len(e.get("attributes", ())) > 1),
                                 None)
                if reordered is None:
                    tr.abort()
                    continue
                entity = dict(model["entities"][reordered])
                entity["attributes"] = list(reversed(entity["attributes"]))
                model["entities"] = dict(model["entities"], **{reordered: entity})
                tr.set_root_object(atoms.SEMANTIC_CATALOG_ROOT, to_atoms(model, tr))
            tr.commit()
            print(f"planted {kind} in database {name}")
            return 0
    finally:
        opened.close()
    return fail(f"nothing to plant ({kind}) in {space}")


def main(argv: list) -> int:
    if argv == ["--list"]:
        for name, (source, _) in SCENARIOS.items():
            print(f"{name}\t{source}")
        return 0
    if len(argv) in (3, 4) and argv[0] == "--run" and argv[1] in ALL_SCENARIOS and argv[3:] in ([], ["--unseeded"]):
        return run_main(argv[1], argv[2], seeded=not argv[3:])
    if len(argv) in (3, 4) and argv[0] == "--sweep":
        return sweep_main(os.path.abspath(argv[1]), os.path.abspath(argv[2]), argv[3] if len(argv) == 4 else "{}")
    if len(argv) == 3 and argv[0] == "--plant":
        return plant_main(argv[1], os.path.abspath(argv[2]))
    if len(argv) in (2, 3) and not argv[0].startswith("--") and argv[2:] in ([], ["--unseeded"]):
        return record_main(argv[0], argv[1], seeded=not argv[2:])
    print(__doc__.split("\n\n")[1], file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
