"""The rc6 read corpus: every space proto_db v2.0.0rc6's own examples write, as file-storage spaces.

Usage:
    python py_rc6_corpus.py OUTDIR
    python py_rc6_corpus.py --run-script PATH OUTDIR    (internal: one chapter script, see below)
    python py_rc6_corpus.py --run-kit NAME OUTDIR       (internal: one kit builder, see below)
    python py_rc6_corpus.py --record-semantic OUTDIR    (the corpus, plus what the semantic session answers)

Run with the rc6 venv's Python and without -I (the scripts import their sibling modules), PYTHONPATH holding
the archive root (tests/interop/.venv-rc6/protobase, PYTHONPATH_RC6 of env_rc6.sh). It writes OUTDIR/<group>/
<name>/... file-storage spaces and OUTDIR/corpus.json, a list of {"group", "space" (path relative to OUTDIR),
"source" (script, builder or vector path), "mapping" (the modules_mapping the writer passed), "extractors" (of a
chapter script, below)}; a space that holds
no space.root after its writer ran (never committed) has "empty": true and is not dumped. The groups:

- vectors: copies of the rc6 conformance spaces of tests/conformance/rc6 (VECTORS below), at vectors/<vector
  directory> (vectors/catalog/space, vectors/frozen/v6-catalog, ...);
- kit: docs/kit/semantic/semantic_demo.build_database (kit/semantic_demo/space, no MCP) and
  docs/kit/semantic/erp_experiment.build (kit/erp/space);
- model: protoBaseST's builders examples/model/build_<name>.py (build_erp.py, build_modules.py,
  build_python_rule.py), PROTOBASE_REPO the archive (model/<name>/space: model/erp/space, model/modules/space,
  model/python_rule/space);
- tutorial, tutorial/queries, tutorial/semantic: every chapter script (NN_*.py, NNa_*.py) of
  examples/tutorial, examples/tutorial/queries and examples/tutorial/semantic at the tag;
- pending (with --record-semantic only, status ``semantic``): protoBaseST's scenario of calls over uncommitted
  writes, tests/interop/rc6_entity_modules/task17_scenario.py (phase 5, Task 17; decisions P5-10 and P5-44), run as a
  chapter script is (--run-script): every case of tests/fixtures/pending_cases.json in a memory space of its own
  (pending/task17_scenario/mem-<n>). It is not an example of rc6's, so the read corpus (without --record-semantic)
  leaves it out: the semantic corpus holds it so that its calls over transactions are recorded, pinned and replayed.

Which scripts run, and which are excluded and why, is rc6_corpus_scripts.tsv: one row per script or builder
(source, group, mapping, status). The TSV must list every chapter script of the archive, no more; a row whose
status is ``excluded <package>`` must fail with ModuleNotFoundError for that package (on a host that has the
package it runs, and its spaces join the corpus), a row whose status is ``semantic`` runs only with --record-semantic
(and must then succeed), and any other failure of any row fails the generator (exit 1).

A chapter script runs in a fresh process (--run-script), its cwd a fresh directory, through runpy.run_path(PATH,
run_name="__main__") after two substitutions:

- proto_db.MemoryStorage (it lives in proto_db.storage.memory) becomes a FileStorage subclass whose every
  instance is a new directory OUTDIR/<group>/<name>/mem-<n> (durability "none", as memory has no fsync), so
  what a chapter writes in memory is on disk;
- proto_db.register_extractor records the name and version of every key extractor the script registers, listed
  as "extractors" of each of its spaces in corpus.json: the verifier validates an index over a registered
  extractor only in a process that registered it (py_rc6_dump.py --extractor);
- every FileStorage the script opens on a path of its own is recorded by its real path and copied, after each
  close of the storage and once more when the script ends, to OUTDIR/<group>/<name>/file-<n> (the same real
  path keeps its n, so a space that is reopened is one space). Each copy is exact: made afresh and swapped in,
  the earlier copy moved aside to file-<n>.replaced-<m>, which corpus.json does not list. The design brief
  asked that such a path be redirected instead; chapter 7 reads its spaces through the path itself
  (verify("erp-space"), shutil.copytree, a writer subprocess that opens "crash-space"), so a redirected path
  would break the chapter, while a copy keeps every chapter as it is. A FileStorage that a TieredStorage opens for its local tier (10_cluster.py) is
  not a file-storage space of its own and is not recorded; a path whose open fails (07's "erp-damaged") is not
  either.

With --record-semantic (plan phase 3, Task 2), the same corpus is written and, besides, py_rc6_semantic_record.py
records every call of the semantic session the --run-script and --run-kit processes make, sweeps every space, and
writes OUTDIR/<space>/answers.jsonl, OUTDIR/step6/ and OUTDIR/semantic_counts.json (its docstring). Without the
option nothing of that module is imported and the generator's output is what it was before the option existed.
"""
from __future__ import annotations

import csv
import itertools
import json
import os
import re
import runpy
import shutil
import subprocess
import sys
import tempfile
import threading
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, os.pardir, os.pardir))
ARCHIVE = os.path.join(HERE, ".venv-rc6", "protobase")
TSV = os.path.join(HERE, "rc6_corpus_scripts.tsv")
CONFORMANCE = os.path.join(REPO, "tests", "conformance", "rc6")
#: The rc6 conformance spaces (design spec 6): every space under rc6/vectors with a space.root that the format
#: spec names a space, and the frozen format-6 space. vectors/framing holds a root record, not a space.
VECTORS = ("vectors/database", "vectors/legacy", "vectors/polyglot", "vectors/parents", "vectors/registry",
           "vectors/catalog/space", "vectors/attribution/space", "vectors/unknown/space", "vectors/rules/space",
           "vectors/reports/space", "frozen/v6-catalog")
CHAPTER_DIRS = (("examples/tutorial", "tutorial"), ("examples/tutorial/queries", "tutorial/queries"),
                ("examples/tutorial/semantic", "tutorial/semantic"))
CHAPTER = re.compile(r"^\d\d[a-z]?_.*\.py$")
RUN_FILE = "_run.json"
#: The source prefix of protoBaseST's own model builders (examples/model/build_<name>.py), group model.
MODEL_BUILDER = "protoBaseST:examples/model/build_"
#: The source prefix of protoBaseST's own scenario scripts (tests/interop/rc6_entity_modules/<name>.py), run as a
#: chapter script is; group pending, status semantic (Task 17).
SCENARIO = "protoBaseST:tests/interop/rc6_entity_modules/"


# -- the runner: one script in this process -------------------------------------------------------------------

def _install_capture(target: str) -> dict:
    """Substitute MemoryStorage and watch FileStorage as the module docstring says; answer the run's record."""
    import proto_db
    import proto_db.storage.memory as memory_module
    from proto_db import FileStorage, ObjectSpace
    from proto_db.storage import tiered

    os.makedirs(target, exist_ok=True)
    target = os.path.realpath(target)
    counter = itertools.count()
    lock = threading.Lock()
    run = {"spaces": {}}            # space directory name -> {"origin": real path or None, "mapping": {...}}
    by_origin: dict = {}            # real path -> space directory name
    local = threading.local()

    class MemoryStorage(FileStorage):
        """proto_db's MemoryStorage, kept on disk in a new directory of the corpus (see the module docstring)."""

        def __init__(self, *, lock_timeout: float = 30.0):
            with lock:
                name = f"mem-{next(counter)}"
                run["spaces"][name] = {"origin": None, "mapping": {}}
            self._corpus_name = name
            super().__init__(os.path.join(target, name), durability="none", lock_timeout=lock_timeout)

    memory_module.MemoryStorage = MemoryStorage
    proto_db.MemoryStorage = MemoryStorage

    aside = itertools.count()

    def copy_exact(origin: str, name: str) -> None:
        """Make OUTDIR/<group>/<name>/<name> hold exactly the files of ``origin`` now: the copy is made into a fresh
        directory beside it and swapped in, so a file the origin has deleted since an earlier copy is not kept (a
        copy over the earlier one would keep it). The earlier copy is moved aside, to <name>.replaced-<n>, never
        deleted (the generator removes nothing); corpus.json lists the spaces by name, so it is not dumped."""
        dest = os.path.join(target, name)
        fresh = tempfile.mkdtemp(prefix=name + ".new-", dir=target)
        shutil.copytree(origin, fresh, dirs_exist_ok=True)          # fresh is empty: an exact copy
        with lock:
            if os.path.lexists(dest):
                while True:
                    old = os.path.join(target, f"{name}.replaced-{next(aside)}")
                    if not os.path.lexists(old):
                        break
                os.rename(dest, old)
            os.rename(fresh, dest)

    def copy_out(storage) -> None:
        origin = getattr(storage, "_corpus_origin", None)
        if origin is not None and os.path.isdir(origin):
            copy_exact(origin, storage._corpus_name)

    file_init, file_close = FileStorage.__init__, FileStorage.close

    def init(self, path, *args, **kwargs):
        file_init(self, path, *args, **kwargs)
        if getattr(local, "tiered", 0) or getattr(self, "_corpus_name", None):
            return
        origin = os.path.realpath(path)
        if origin == target or origin.startswith(target + os.sep):
            return
        with lock:
            name = by_origin.get(origin)
            if name is None:
                name = by_origin[origin] = f"file-{next(counter)}"
                run["spaces"][name] = {"origin": origin, "mapping": {}}
        self._corpus_name, self._corpus_origin = name, origin

    def close(self):
        file_close(self)
        copy_out(self)

    FileStorage.__init__, FileStorage.close = init, close

    tiered_init = tiered.TieredStorage.__init__

    def tiered_wrapped(self, *args, **kwargs):
        local.tiered = getattr(local, "tiered", 0) + 1
        try:
            tiered_init(self, *args, **kwargs)
        finally:
            local.tiered -= 1

    tiered.TieredStorage.__init__ = tiered_wrapped

    from proto_db.indexing import keyspec
    register = keyspec.register_extractor
    run["extractors"] = {}

    def register_wrapped(name, fn, *, version=None):
        register(name, fn, version=version)
        with lock:
            run["extractors"][name] = version

    keyspec.register_extractor = proto_db.register_extractor = register_wrapped

    space_init = ObjectSpace.__init__

    def space_wrapped(self, storage, *args, **kwargs):
        mapping = kwargs.get("modules_mapping")
        name = getattr(storage, "_corpus_name", None)
        if mapping and name is not None:
            with lock:
                run["spaces"][name]["mapping"].update({str(k): str(v) for k, v in dict(mapping).items()})
        space_init(self, storage, *args, **kwargs)

    ObjectSpace.__init__ = space_wrapped

    def final_sweep() -> None:
        """Copy every recorded path once more, as the script left it."""
        for origin, name in list(by_origin.items()):
            if os.path.isdir(origin):
                copy_exact(origin, name)

    run["_sweep"] = final_sweep
    return run


def _finish(run: dict, target: str, status: str, detail: str = "") -> int:
    run.pop("_sweep", None)
    run["status"], run["detail"] = status, detail
    with open(os.path.join(target, RUN_FILE), "w", encoding="utf-8") as f:
        json.dump(run, f, indent=1)
    return 0 if status == "ok" else 1


def run_script(path: str, target: str, record: bool = False) -> int:
    """--run-script: run one chapter script with the substitutions; write TARGET/_run.json. With ``record``
    (--record-semantic), also record its semantic session calls and sweep its spaces (py_rc6_semantic_record)."""
    run = _install_capture(target)
    recorder = None
    if record:
        import py_rc6_semantic_record as semantic_record
        recorder = semantic_record.install_for_script(target, os.path.relpath(os.path.abspath(path), ARCHIVE))
    path = os.path.abspath(path)
    sys.argv = [path]
    sys.path.insert(0, os.path.dirname(path))
    kept = None
    try:
        kept = runpy.run_path(path, run_name="__main__")   # its globals keep its TemporaryDirectory alive
    except SystemExit as e:
        if e.code not in (None, 0):
            run["_sweep"]()
            return _finish(run, target, "failed", f"SystemExit({e.code!r})")
    except ModuleNotFoundError as e:
        run["_sweep"]()
        return _finish(run, target, "missing", e.name or str(e))
    except BaseException:                                  # noqa: BLE001 - reported to the generator
        run["_sweep"]()
        return _finish(run, target, "failed", traceback.format_exc())
    run["_sweep"]()
    if recorder is not None:
        failed = _record_finish(recorder, target, lambda: semantic_record.sweep_script(recorder, run, target))
        if failed:
            return _finish(run, target, "failed", failed)
    del kept
    return _finish(run, target, "ok")


def _record_finish(recorder, target: str, sweep=None) -> str | None:
    """--record-semantic: run the process's sweeps and write its records; answer what failed, or ``None``."""
    import py_rc6_semantic_record as semantic_record
    try:
        if sweep is not None:
            sweep()
    except BaseException:                                  # noqa: BLE001 - reported to the generator
        recorder.failures.append("the sweeps failed: " + traceback.format_exc())
    return semantic_record.finish_run(recorder, target)


def run_kit(name: str, target: str, record: bool = False) -> int:
    """--run-kit: one kit builder (semantic_demo or erp), its space TARGET/space; write TARGET/_run.json. With
    ``record`` (--record-semantic), also record its semantic session calls (py_rc6_semantic_record)."""
    sys.path.insert(0, ARCHIVE)
    os.makedirs(target, exist_ok=True)
    run = {"spaces": {}}
    recorder = None
    if record:
        import py_rc6_semantic_record as semantic_record
        recorder = semantic_record.install_for_kit(target, {"semantic_demo": "docs/kit/semantic/semantic_demo.py",
                                                            "erp": "docs/kit/semantic/erp_experiment.py"}.get(name, name))
    try:
        if name == "semantic_demo":
            from docs.kit.semantic import semantic_demo
            from docs.kit.semantic.queries import MAPPING
            semantic_demo.build_database(target)
        elif name == "erp":
            from docs.kit.semantic import erp_experiment
            MAPPING = erp_experiment.MAPPING
            erp_experiment.build(os.path.join(target, "space"))
        else:
            return _finish(run, target, "failed", f"unknown kit builder {name!r}")
    except ModuleNotFoundError as e:
        return _finish(run, target, "missing", e.name or str(e))
    except BaseException:                                  # noqa: BLE001
        return _finish(run, target, "failed", traceback.format_exc())
    run["spaces"]["space"] = {"origin": None, "mapping": dict(MAPPING)}
    if recorder is not None:
        failed = _record_finish(recorder, target)
        if failed:
            return _finish(run, target, "failed", failed)
    return _finish(run, target, "ok")


# -- the generator ---------------------------------------------------------------------------------------------

def read_tsv() -> list[dict]:
    rows = []
    with open(TSV, encoding="utf-8", newline="") as f:
        for line in f:
            if not line.strip() or line.startswith("#"):
                continue
            fields = line.rstrip("\n").split("\t")
            if len(fields) != 4:
                raise SystemExit(f"py_rc6_corpus: {TSV}: not four tab-separated fields: {line!r}")
            source, group, mapping, status = fields
            rows.append({"source": source, "group": group, "mapping": json.loads(mapping), "status": status})
    return rows


def chapter_scripts() -> list[tuple[str, str]]:
    """(source relative to the archive, group) of every chapter script of the archive."""
    found = []
    for rel, group in CHAPTER_DIRS:
        for name in sorted(os.listdir(os.path.join(ARCHIVE, rel))):
            if CHAPTER.match(name):
                found.append((f"{rel}/{name}", group))
    return found


def _subprocess(argv: list[str], cwd: str, extra_env: dict | None = None) -> subprocess.CompletedProcess:
    env = dict(os.environ)
    env["PYTHONPATH"] = os.pathsep.join([ARCHIVE, os.path.join(ARCHIVE, "examples", "tutorial")])
    env.update(extra_env or {})
    return subprocess.run(argv, cwd=cwd, env=env, capture_output=True, text=True)


def generate(outdir: str, record: bool = False) -> int:
    outdir = os.path.abspath(outdir)
    os.makedirs(outdir, exist_ok=True)
    rows = read_tsv()
    errors = []
    listed = [(r["source"], r["group"]) for r in rows if r["source"].startswith("examples/tutorial/")]
    if sorted(listed) != sorted(chapter_scripts()):
        missing = sorted(set(chapter_scripts()) - set(listed))
        extra = sorted(set(listed) - set(chapter_scripts()))
        print(f"py_rc6_corpus: the TSV does not list the archive's chapter scripts: missing {missing}, extra {extra}")
        return 1
    corpus = []
    for vector in VECTORS:
        source = os.path.join(CONFORMANCE, vector)
        if not os.path.isfile(os.path.join(source, "space.root")):
            print(f"py_rc6_corpus: the vector {vector} holds no space.root")
            return 1
        rel = "vectors/" + vector.removeprefix("vectors/")
        shutil.copytree(source, os.path.join(outdir, rel))
        corpus.append({"group": "vectors", "space": rel, "source": f"tests/conformance/rc6/{vector}", "mapping": {}})
    work = os.path.join(outdir, "_cwd")
    os.makedirs(work, exist_ok=True)
    for row in rows:
        source, group, status = row["source"], row["group"], row["status"]
        if status == "semantic" and not record:     # a scenario of the semantic corpus only (see the docstring)
            continue
        name = os.path.splitext(os.path.basename(source.split(":")[0]))[0]
        if source.startswith("docs/kit/semantic/"):
            name = {"semantic_demo.py:build_database": "semantic_demo", "erp_experiment.py:build": "erp"}[
                os.path.basename(source)]
        elif source.startswith(MODEL_BUILDER):
            name = os.path.splitext(os.path.basename(source))[0].removeprefix("build_")
        elif source.startswith(SCENARIO):
            name = os.path.splitext(os.path.basename(source))[0]
        target = os.path.join(outdir, group, name)
        cwd = tempfile.mkdtemp(prefix=f"{name}-", dir=work)
        recording = ["--record-semantic"] if record else []
        if source.startswith("examples/tutorial/"):
            done = _subprocess([sys.executable, os.path.abspath(__file__), *recording, "--run-script",
                                os.path.join(ARCHIVE, source), target], cwd)
        elif source.startswith("docs/kit/semantic/"):
            done = _subprocess([sys.executable, os.path.abspath(__file__), *recording, "--run-kit", name, target], cwd)
        elif source.startswith(SCENARIO):
            done = _subprocess([sys.executable, os.path.abspath(__file__), *recording, "--run-script",
                                os.path.join(REPO, source.removeprefix("protoBaseST:")), target], cwd)
        elif source.startswith(MODEL_BUILDER):
            os.makedirs(target, exist_ok=True)
            done = _subprocess([sys.executable, os.path.join(REPO, source.removeprefix("protoBaseST:")),
                                os.path.join(target, "space")], cwd, {"PROTOBASE_REPO": ARCHIVE})
            with open(os.path.join(target, RUN_FILE), "w", encoding="utf-8") as f:
                json.dump({"spaces": {"space": {"origin": None, "mapping": row["mapping"]}},
                           "status": "ok" if done.returncode == 0 else "failed",
                           "detail": done.stderr[-4000:]}, f, indent=1)
        else:
            errors.append(f"{source}: unknown source")
            continue
        try:
            with open(os.path.join(target, RUN_FILE), encoding="utf-8") as f:
                run = json.load(f)
        except OSError:
            errors.append(f"{source}: the runner wrote no {RUN_FILE} (exit {done.returncode}):\n{done.stderr[-4000:]}")
            continue
        if status in ("run", "semantic"):
            if run["status"] != "ok":
                errors.append(f"{source}: {run['status']} {run['detail']}\n{done.stderr[-4000:]}")
                continue
        elif status.startswith("excluded "):
            package = status.split(" ", 1)[1]
            if run["status"] == "missing" and run["detail"].split(".")[0] == package:
                continue
            if run["status"] != "ok":
                errors.append(f"{source}: excluded for {package!r}, but the run ended {run['status']} "
                              f"{run['detail']!r}")
                continue
            # A host that has the package runs the script: its spaces join the corpus.
            print(f"py_rc6_corpus: NOTE {source} is excluded for {package!r}, which this host has: included")
        else:
            errors.append(f"{source}: unknown status {status!r}")
            continue
        mapping = {}
        for space in run["spaces"].values():
            mapping.update(space["mapping"])
        if mapping != row["mapping"]:
            errors.append(f"{source}: the TSV gives the mapping {row['mapping']}, the run passed {mapping}")
        if not run["spaces"]:
            corpus.append({"group": group, "space": None, "source": source, "mapping": row["mapping"],
                           "empty": True, "note": "the script opened no file or memory storage of its own"})
        for space_name, space in sorted(run["spaces"].items(), key=lambda kv: _natural(kv[0])):
            rel = f"{group}/{name}/{space_name}"
            entry = {"group": group, "space": rel, "source": source, "mapping": space["mapping"],
                     "extractors": run.get("extractors", {})}
            if space["origin"] is not None:
                entry["origin"] = space["origin"]
            if not os.path.isfile(os.path.join(outdir, rel, "space.root")):
                entry["empty"] = True
            corpus.append(entry)
    with open(os.path.join(outdir, "corpus.json"), "w", encoding="utf-8") as f:
        json.dump(corpus, f, indent=1)
    if errors:
        for error in errors:
            print(f"py_rc6_corpus: FAILED {error}")
        return 1
    counts: dict = {}
    for entry in corpus:
        if not entry.get("empty"):
            counts[entry["group"]] = counts.get(entry["group"], 0) + 1
    print("py_rc6_corpus: " + ", ".join(f"{g} {n}" for g, n in counts.items())
          + f"; {sum(1 for e in corpus if e.get('empty'))} empty")
    if record:
        import py_rc6_semantic_record as semantic_record
        sys.stdout.flush()
        return semantic_record.finish(outdir, corpus)
    return 0


def _natural(name: str):
    kind, _, n = name.partition("-")
    return (kind, int(n) if n.isdigit() else 0)


if __name__ == "__main__":
    args = sys.argv[1:]
    recording = bool(args) and args[0] == "--record-semantic"
    if recording and len(args) == 4 and args[1] == "--run-script":
        sys.exit(run_script(args[2], args[3], record=True))
    if recording and len(args) == 4 and args[1] == "--run-kit":
        sys.exit(run_kit(args[2], args[3], record=True))
    if recording and len(args) == 2 and not args[1].startswith("--"):
        sys.exit(generate(args[1], record=True))
    if len(args) == 3 and args[0] == "--run-script":
        sys.exit(run_script(args[1], args[2]))
    if len(args) == 3 and args[0] == "--run-kit":
        sys.exit(run_kit(args[1], args[2]))
    if len(args) == 1 and not args[0].startswith("--"):
        sys.exit(generate(args[0]))
    print(__doc__.split("\n\n")[1])
    sys.exit(2)
