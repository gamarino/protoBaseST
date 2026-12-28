"""What proto_db v2.0.0rc6 answers over the rc6 corpus through its semantic session (plan phase 3, Task 2).

Usage (internal; rc6_semantic_corpus.sh runs ``py_rc6_corpus.py --record-semantic OUTDIR``, which uses this module):
    python py_rc6_semantic_record.py --sweep-space OUTDIR SPACE MAPPING_JSON OUT [--queries demo|erp]
    python py_rc6_semantic_record.py --check-refs OUTDIR
    python py_rc6_semantic_record.py --check-pending OUTDIR

Run with the rc6 venv's Python and without -I, PYTHONPATH holding the archive root (PYTHONPATH_RC6 of env_rc6.sh)
and its examples/tutorial directory, as the corpus generator runs its scripts.

**What is recorded.** In every ``--run-script`` and ``--run-kit`` process of the corpus generator, the eight
session methods ``describe``, ``list_entities``, ``catalog``, ``version``, ``verified_queries``, ``lineage``,
``query`` and ``notes`` (phase 5, Task 17; pre-flight F20) of ``proto_db.semantic.session.SemanticSession`` are
wrapped by a pass-through recorder: the wrapper
calls the method and returns its result, or raises its exception, unchanged, so every chapter still prints and
checks itself. Only the outermost call of a thread is recorded (a session method another one calls inside, or the
agent interface calls inside its own operation, is part of that call only when it is the outermost session call:
``proto_db.agent.operations`` calls the session, so an agent call made by a chapter records the session calls it
makes). Beside the scripts' own calls, the sweeps (below) call the same methods. Each call is one JSON line of
``OUTDIR/<space>/answers.jsonl``, ``<space>`` the space's path in corpus.json:

- ``space``, ``database``, ``ref`` (the base64 of the version's reference, as ``version()["ref"]``) and ``number``
  (the version number): the version the session reads (a transaction's session reads the version it started
  from, ``snapshot_ref``);
- ``call``: ``describe`` (without qualifiers), ``describe_qualified`` (``qualifiers`` given), ``list_entities``,
  ``catalog``, ``version``, ``verified_queries``, ``lineage``, ``query`` (pre-flight F24) or ``notes``;
- ``args``: the arguments by name, in the typed JSON forms the agent interface's ``from_json`` reads back (a
  ``Decimal`` ``{"decimal": text}``, a date, time or datetime ``{"date" | "time" | "datetime": ISO text}``, bytes
  ``{"bytes": base64}``, a handle ``{"cell": name}``; ``UNKNOWN`` ``{"unknown": true}``, ``NO_VALUE``
  ``{"no_value": true}``), so a query tree is replayed with the types it was asked with (``to_json`` writes a
  decimal or a date as bare text, which a replayed tree could not tell from a string). A ``Version`` given to
  ``lineage`` is recorded as the handle of its entity, which is what ``lineage`` reads of it. ``describe`` and
  ``describe_qualified``: ``type_name`` (and ``qualifiers``); ``list_entities``: ``filter`` (null when none);
  ``verified_queries``: ``type_name``; ``lineage`` and ``notes``: ``handle``; ``query``: ``tree`` and ``members``. A session
  opened with ``valid_at`` adds ``session_valid_at``. A ``query`` given a ``selection`` callable fails the run
  (nothing in the corpus passes one: the agent interface calls ``_query`` itself);
- ``members``: null, or, for a ``query`` asked with ``members=True``, the members it answered, each in the
  version form below;
- ``answer`` or ``refusal``: the answer in JSON form, or ``{"class": the exception's class name, "text": str(e)}``.
  The JSON form is the agent interface's ``_flat``/``to_json`` (``proto_db/agent/operations.py``): a ``Decimal`` as
  its text, dates and times in ISO 8601, a handle ``{"cell"}``, bytes ``{"bytes"}``, ``{"unknown": true}``,
  ``{"no_value": true}``, a record ``{"record": type}``, a collection ``{"collection": "list" | "set", "count"}``,
  a version-bound role ``{"entity": {"cell"}, "version": {"record": type}}``. A ``Version`` of the session (a row of
  a query without ``select`` or ``aggregate``, a member), which ``to_json`` refuses, takes the agent interface's row
  form (``operations.py``, module docstring "Rows", and ``_answer``) with its raw-mode values (``_answer``'s
  ``default and raw`` branch): ``{"entity": {"cell"} or null, "type_name", "values": {each stored attribute of its
  record, as read (after the migrations that apply; entities.Version.record): its _flat form}}``, plus
  ``"bound": true`` when the version is the one a role binds (``Version._bound``; absent otherwise). A
  version-bound role inside ``values`` keeps its ``_flat`` form ``{"entity", "version": {"record": type}}``, not
  the agent's ``_value`` expansion, which applies the withholding policy. A query answer's ``members`` is moved to
  the record's ``members``;
- ``source``: the archive path of the script or kit builder whose process made the call, or the sweep:
  ``sweep:head``, ``sweep:history``, ``sweep:queries.<TABLE>.<name>`` (``TABLE`` one of ``QUESTIONS``, ``STEP6``,
  ``ERP_QUESTIONS`` of ``docs/kit/semantic/queries.py``), and ``sweep:queries.<TABLE>.<name>@head`` for a tree with
  ``as_of`` asked at the newest version;
- ``pending_writes``: true when the session reads writes that are not in the version ``ref`` names (below);
- ``held_out``: ``"q4"`` when the database lists a module of ``HELD_OUT_MODULES`` at its newest version; absent
  otherwise. The set is empty since gate answer Q4 (decision P3-30): ``library_model`` and ``erp_priced``, which
  chapter scripts declare inside the script, have Smalltalk versions as test fixtures (``tests/fixtures/modules/``),
  so their databases are replayed like any other;
- ``after_writes``: ``true`` when the call ran on a transaction that had written cells through semantic operations
  (``semantic_touched()``) or installed modules (``installs_pending()``) before it; absent otherwise. Informational
  (gate Q5): such a call is replayable unless it is also ``pending_writes``; counts.json counts it;
- ``probe``: ``"<case>#<step>"`` when the call is the probe step ``<step>`` (its index in the case's steps) of the case
  ``<case>`` of ``tests/fixtures/pending_cases.json`` (phase 5, Task 17; the corpus group ``pending``, written by
  ``tests/interop/rc6_entity_modules/task17_scenario.py`` under ``Recorder.probing``); absent otherwise. A probe record is
  replayed by rebuilding its transaction: protoBaseST runs the case and asks the same call at the same step
  (``tests/interop/rc6_semantic_replay.sh``, decision P5-44), so a probe record that is ``pending_writes`` is answered,
  never held out.

**Pending writes (Not-confirmed item 3, settled).** ``session.py`` and ``transactions.py`` have no public test that
says whether a transaction's session sees writes of its own: ``Transaction.semantic_touched()`` lists the cells its
semantic operations wrote and ``installs_pending()`` its module installs, but statements (``propose``, ``accept``,
...), notes, ``set_root_object`` and ``set_mutable`` outside a semantic operation are pending only in private state
(``_statements_pending``, ``_statements_change``, ``_semantic_pending``, the transaction's objects). The rule is
therefore the plan's fallback, applied to what a replay needs: a call on a session over a ``Snapshot`` never has
pending writes; a call on a session over a ``Transaction`` is repeated on a fresh session over
``Database.snapshot_at(transaction.snapshot_ref)`` (with the same ``valid_at``), outside the recorder, and is
marked ``pending_writes`` when the two outcomes differ: a different answer, an answer against a refusal, or a
different refusal class or text. The answers are compared in their JSON form, ``explain`` and ``terms`` by
presence only (Not-confirmed item 4: Python's planner output). A transaction whose writes do not change the answer
is not marked: the replay opens ``ref`` with ``snapshotAt:`` and gets that answer. ``--check-pending`` is the
rule's standing control, run by every recording: over a copy of the demo space it records a count query on a
transaction before and after a staged ``create`` and fails unless only the second is marked ``pending_writes`` and
``after_writes``.

**Determinism (pre-flight F2, Step 3).** Two runs of the generator give different records: every entity cell is
``<type>#uuid4().hex`` (R260), every database a new ``origin``, so refs and cell names differ, and a ref of one run
names another incarnation in the other (``ProtoReferenceError``). Measured over two runs of the first recording
(1952 records each, in the same order; the corpus has grown since, to the 2279 calls counts.json pins): 11 identical;
after masking cell names and refs, 1940 identical, the other 12 differing in rows (a Set end is walked by
``hash_key``, which depends on the cell names), in the data the kit's demo writes (its order totals and committed
amounts) and in one version number of chapter 7's durability spaces. Records are therefore never vendored: every
semantic harness records and replays in one run over one generated corpus (``rc6_semantic_corpus.sh``), as
``rc6_corpus_dumps.sh`` dumps it, and
only the counts are pinned (``tests/conformance/vectors-semantic-answers/counts.json``, which
``tests/conformance/fetch_semantic_counts.sh`` checks: a count that varies between runs is a recorder bug).
``--check-refs`` opens every recorded ``ref`` with ``Database.snapshot_at`` in a fresh process over the final corpus
and checks its version number (Not-confirmed item 2); any ref that does not open fails the run.

**The sweeps.** Beside the calls the scripts make:

- at the newest version of every database of every corpus space: ``catalog()``, ``version()``, ``describe`` of every
  type of its catalog (``catalog()["entities"]``, retired types included, in name order) and ``list_entities()``
  (``sweep:head``);
- at every older version where a root ``describe`` reads changes (its stored pointer differs from the previous
  version's): ``__semanticCatalog``, ``__semanticStatements``, ``__semanticReports`` or ``__semanticWriteReports``:
  ``describe`` of every type of that version's catalog, or, when that version's catalog refuses, the refusal as a
  ``catalog`` call (``sweep:history``; pre-flight F9, fix round 1);
- every tree of ``docs/kit/semantic/queries.py`` at its database's newest version, from the starting cells the kit
  finds as the agent experiment does: ``QUESTIONS`` and ``STEP6`` on the demo database (``acme``; the company through
  ``list_entities``, each product through ``product_named``, as rc6's ``benchmarks/semantic/agent_experiment.py``
  ``starting_cells``) and ``ERP_QUESTIONS`` on the ERP database (``erp_experiment.question_cells``). A tree is
  ``from_json`` of the kit's JSON form, run with ``session.query`` (the session's data form, not the agent's). A
  tree with ``as_of`` is run as rc6's agent runs it (``operations._screened``): on
  ``semantic(db.snapshot_at(b64decode(as_of)))``, so its record's ``ref`` and ``number`` are that version's. It is
  also asked at the newest version, where rc6 refuses it (a session reads one version), recorded under the
  ``@head`` source (fix round 1, the controller's ruling over the brief's "at its database's head"). The demo's
  starting cells are computed by a copy of ``starting_cells``: the archive holds no ``benchmarks/``, and importing it
  would make the corpus depend on the ProtoBase checkout;
- the step-6 output, ``python -m proto_db.agent.step6`` on the demo space, into ``OUTDIR/step6/expected.json`` and
  its canonical form into ``OUTDIR/step6/canonical.msgpack`` (run by :func:`finish`; it reads the space only).

A space of the model group is swept with protoBaseST's ``examples/model`` on ``sys.path``, the builder's own directory,
so the modules a builder declares there (``erp_python_rule``) are importable as they were when it ran.
A space a chapter script wrote is swept in that script's process, after the script ends (a module the script
declares in a temporary directory, ``library_model`` or ``erp_priced``, is importable only there), through the
script's own ``ObjectSpace`` when it is still open, else by opening the corpus copy. A space of the vectors, kit or
model groups is swept by ``--sweep-space`` in a process of its own, with the space's ``modules_mapping`` from
corpus.json and the registry vector's ``conformance.*`` modules from ``py_rc6_resolution_vectors``.
"""
from __future__ import annotations

import base64
import collections
import datetime
import json
import os
import subprocess
import sys
import tempfile
import threading
from decimal import Decimal

HERE = os.path.dirname(os.path.abspath(__file__))
ARCHIVE = os.path.join(HERE, ".venv-rc6", "protobase")
ANSWERS = "answers.jsonl"
RECORDS = "_semantic.jsonl"
SWEPT = "_semantic_databases.json"
COUNTS = "semantic_counts.json"
KINDS = ("describe", "list_entities", "catalog", "version", "verified_queries", "lineage", "query", "notes")
CALLS = ("describe", "describe_qualified", "list_entities", "catalog", "version", "verified_queries", "lineage",
         "query", "notes")
#: The modules whose databases are held out for gate Q4: none since its answer (decision P3-30), the count stays pinned.
HELD_OUT_MODULES: frozenset = frozenset()
#: The kit spaces whose trees the queries sweep runs: corpus space -> (database, which tables).
KIT_QUERIES = {"kit/semantic_demo/space": ("acme", "demo"), "kit/erp/space": ("erp", "erp")}
#: The roots whose change makes a history version swept: what ``describe`` reads (session.py ``describe``).
DESCRIBED_ROOTS = ("__semanticCatalog", "__semanticStatements", "__semanticReports", "__semanticWriteReports")


class RecorderError(Exception):
    """The recorder cannot record a call faithfully: the run fails (never a silent gap)."""


# -- JSON forms ----------------------------------------------------------------------------------------------------

def _ops():
    from proto_db.agent import operations
    return operations


def answer_form(value):
    """``value`` (an answer, or part of one) in the JSON form the module docstring gives."""
    ops = _ops()
    from proto_db.semantic.entities import Version
    if isinstance(value, Version):
        record = value.record
        form = {"entity": None if value.entity is None else {"cell": value.entity.name},
                "type_name": ops._stored_type(record),
                "values": {ops._key(name, ops._flat): answer_form(item) for name, item in ops._own(record).items()}}
        if value._bound:
            form["bound"] = True
        return form
    if ops._bound(value):
        return ops._flat(value)
    if isinstance(value, dict):
        return {ops._key(key, ops._flat): answer_form(item) for key, item in value.items()}
    if isinstance(value, (list, tuple)):
        return [answer_form(item) for item in value]
    return ops._flat(value)


def arg_form(value):
    """An argument in the typed JSON form ``from_json`` reads back (see the module docstring)."""
    ops = _ops()
    from proto_db.semantic.entities import Version
    from proto_db.values import MutableObject
    if value is None or isinstance(value, (bool, int, float, str)):
        return value
    if value is ops.UNKNOWN:
        return {"unknown": True}
    if value is ops.NO_VALUE:
        return {"no_value": True}
    if isinstance(value, Decimal):
        return {"decimal": str(value)}
    if isinstance(value, datetime.datetime):
        return {"datetime": value.isoformat()}
    if isinstance(value, datetime.date):
        return {"date": value.isoformat()}
    if isinstance(value, datetime.time):
        return {"time": value.isoformat()}
    if isinstance(value, (bytes, bytearray)):
        return {"bytes": base64.b64encode(bytes(value)).decode("ascii")}
    if isinstance(value, MutableObject):
        return {"cell": value.name}
    if isinstance(value, Version):
        if value.entity is None:
            raise RecorderError("a Version without an entity given as an argument")
        return {"cell": value.entity.name}
    if isinstance(value, dict):
        out = {}
        for key, item in value.items():
            if not isinstance(key, str):
                raise RecorderError(f"an argument map with a {type(key).__name__} key")
            out[key] = arg_form(item)
        return out
    if isinstance(value, (list, tuple)):
        return [arg_form(item) for item in value]
    raise RecorderError(f"an argument of type {type(value).__name__} has no recorded form")


def _arguments(kind: str, args: tuple, kwargs: dict) -> tuple:
    """``(call, args)`` of a call of the session method ``kind`` (see the module docstring)."""
    import inspect
    bound = inspect.signature(_method(kind)).bind(None, *args, **kwargs)
    bound.apply_defaults()
    given = dict(bound.arguments)
    given.pop("self")
    call = kind
    if kind == "describe":
        if given["qualifiers"] is None:
            del given["qualifiers"]
        else:
            call = "describe_qualified"
    if kind == "query":
        if given.pop("selection") is not None:
            raise RecorderError("a query with a selection callable")
    return call, {name: arg_form(value) for name, value in given.items()}


def _outcome(kind: str, result, error) -> dict:
    """The record's ``answer``/``refusal`` and ``members`` of one call."""
    if error is not None:
        return {"refusal": {"class": type(error).__name__, "text": str(error)}, "members": None}
    members = None
    if kind == "query" and isinstance(result, dict) and "members" in result:
        members = answer_form(result["members"])
        result = {key: value for key, value in result.items() if key != "members"}
    return {"answer": answer_form(result), "members": members}


def _comparable(outcome: dict):
    """An outcome as the pending-writes rule compares it: ``explain`` and ``terms`` by presence only."""
    answer = outcome.get("answer")
    if isinstance(answer, dict):
        answer = {key: ("<present>" if key in ("explain", "terms") else value) for key, value in answer.items()}
    return json.dumps({"answer": answer, "refusal": outcome.get("refusal"), "members": outcome.get("members")},
                      sort_keys=True)


# -- the recorder ----------------------------------------------------------------------------------------------------

#: The unwrapped session methods, by name (filled by :meth:`Recorder.install`).
ORIGINAL: dict = {}
#: The recorder installed in this process (:meth:`Recorder.install`), or ``None``: the corpus's pending scenario
#: (rc6_entity_modules/task17_scenario.py) labels its probes and quiets its other steps through it.
ACTIVE = None


def _method(kind: str):
    """The session method ``kind`` itself: the unwrapped one where the recorder is installed."""
    from proto_db.semantic.session import SemanticSession
    return ORIGINAL.get(kind) or getattr(SemanticSession, kind)


class Recorder:
    """Records the session calls of one process (see the module docstring). ``space_of(storage)`` names the space
    of a storage (its directory under the run's target), or ``None``."""

    def __init__(self, space_of, source: str):
        self.space_of = space_of
        self.source = source
        self.records: list = []
        self.failures: list = []
        self.databases: dict = {}          # space -> {database: [modules listed at its newest version]}
        self.live = collections.defaultdict(list)   # space -> ObjectSpaces the script opened over it
        self._lock = threading.Lock()
        self._local = threading.local()
        self._swept = None                  # the space a sweep reads (its storage may be a copy no hook names)

    # -- installing ------------------------------------------------------------------------------------------------

    def install(self) -> None:
        global ACTIVE
        from proto_db import ObjectSpace
        from proto_db.semantic.session import SemanticSession
        ACTIVE = self
        for kind in KINDS:
            original = getattr(SemanticSession, kind)
            ORIGINAL[kind] = original
            setattr(SemanticSession, kind, self._wrapped(kind, original))
        space_init = ObjectSpace.__init__

        def space_wrapped(space, storage, *args, **kwargs):
            space_init(space, storage, *args, **kwargs)
            name = self.space_of(storage)
            if name is not None:
                with self._lock:
                    self.live[name].append(space)

        ObjectSpace.__init__ = space_wrapped

    def _wrapped(self, kind: str, original):
        recorder = self

        def wrapper(session, *args, **kwargs):
            if recorder._busy():
                return original(session, *args, **kwargs)
            recorder._local.depth = 1
            try:
                try:
                    result = original(session, *args, **kwargs)
                except Exception as error:
                    recorder._record_safely(kind, session, args, kwargs, None, error, recorder.source)
                    raise
                recorder._record_safely(kind, session, args, kwargs, result, None, recorder.source)
                return result
            finally:
                recorder._local.depth = 0

        wrapper.__name__, wrapper.__doc__ = original.__name__, original.__doc__
        wrapper.__wrapped__ = original
        return wrapper

    def _busy(self) -> bool:
        return bool(getattr(self._local, "depth", 0))

    # -- recording -------------------------------------------------------------------------------------------------

    def _record_safely(self, kind, session, args, kwargs, result, error, source) -> None:
        """Record one call; a failure of the recorder is kept and fails the run, never the script's call."""
        try:
            self._record(kind, session, args, kwargs, result, error, source)
        except Exception:                                # noqa: BLE001 - reported by the run
            import traceback
            with self._lock:
                self.failures.append(f"{source}: recording {kind}: {traceback.format_exc()}")

    def _record(self, kind, session, args, kwargs, result, error, source) -> None:
        from proto_db.semantic import semantic
        from proto_db.transactions import Snapshot
        origin = session._source
        db = origin.database
        space = self._swept if self._swept is not None else self.space_of(db.space.storage)
        if isinstance(origin, Snapshot):
            number, ref = origin.version, origin.ref
        else:
            number, ref = origin._db_root.version, origin.snapshot_ref
        call, arguments = _arguments(kind, args, kwargs)
        if session.valid_at is not None:
            arguments["session_valid_at"] = arg_form(session.valid_at)
        outcome = _outcome(kind, result, error)
        pending = after_writes = False
        if not isinstance(origin, Snapshot):
            after_writes = bool(origin.semantic_touched()) or origin.installs_pending()
            fresh = semantic(db.snapshot_at(origin.snapshot_ref), valid_at=session.valid_at)
            method = _method(kind)
            try:
                again, failed = method(fresh, *args, **kwargs), None
            except Exception as e:                          # noqa: BLE001 - an outcome like any other
                again, failed = None, e
            pending = _comparable(outcome) != _comparable(_outcome(kind, again, failed))
        record = {"space": space, "database": db.name, "ref": base64.b64encode(ref).decode("ascii"),
                  "number": number, "call": call, "args": arguments, **outcome, "source": source,
                  "pending_writes": pending}
        if after_writes:
            record["after_writes"] = True
        probe = getattr(self._local, "probe", None)
        if probe is not None:
            record["probe"] = probe
        if space is None:
            raise RecorderError(f"a {call} call on a storage that is no space of the corpus ({db.name!r})")
        with self._lock:
            self.records.append(record)

    def call(self, kind: str, session, source: str, *args, **kwargs) -> None:
        """A sweep's call: made and recorded here, its refusal (a ``ProtoDBError``) recorded and not raised. Any
        other exception fails the run: a sweep's call is the recorder's own, never a chapter's deliberate misuse."""
        from proto_db.errors import ProtoDBError
        method = _method(kind)
        self._local.depth = 1
        try:
            try:
                result, error = method(session, *args, **kwargs), None
            except ProtoDBError as e:
                result, error = None, e
            self._record(kind, session, args, kwargs, result, error, source)
        finally:
            self._local.depth = 0

    def probing(self, label: str, fn, *args, **kwargs):
        """Run ``fn``, whose outermost session call is recorded with ``"probe": label`` (see the module docstring)."""
        self._local.probe = label
        try:
            return fn(*args, **kwargs)
        finally:
            self._local.probe = None

    def quiet(self, fn, *args, **kwargs):
        """Run ``fn`` without recording the session calls it makes."""
        self._local.depth = 1
        try:
            return fn(*args, **kwargs)
        finally:
            self._local.depth = 0

    # -- the sweeps ------------------------------------------------------------------------------------------------

    def sweep(self, space_name: str, space, queries: str | None = None) -> None:
        """The sweeps of one space (an open ``ObjectSpace``), every database of it (see the module docstring)."""
        found = self.databases.setdefault(space_name, {})
        self._swept = space_name
        try:
            self._sweep(space, found, queries)
        finally:
            self._swept = None

    def _sweep(self, space, found: dict, queries: str | None) -> None:
        from proto_db.semantic import semantic
        for name in space.list_databases():
            db = space.open_database(name)
            history = db.history()                                  # newest first
            head = db.snapshot_at(history[0])
            modules = head.get_root_object("__currentModules")
            found[name] = list(modules.names()) if modules is not None else []
            session = semantic(head)
            self.call("catalog", session, "sweep:head")
            self.call("version", session, "sweep:head")
            for type_name in self._types(session) or ():
                self.call("describe", session, "sweep:head", type_name)
            self.call("list_entities", session, "sweep:head")
            previous = (None,) * len(DESCRIBED_ROOTS)
            for entry in reversed(history):                         # oldest first
                snapshot = db.snapshot_at(entry)
                key = tuple(_pointer(snapshot, root) for root in DESCRIBED_ROOTS)
                if key != previous and entry is not history[0]:
                    older = semantic(snapshot)
                    types = self._types(older)
                    if types is None:                               # the version's catalog refuses: record it
                        self.call("catalog", older, "sweep:history")
                    for type_name in types or ():
                        self.call("describe", older, "sweep:history", type_name)
                previous = key
            if queries is not None:
                self._queries(db, session, queries)

    def _types(self, session) -> list:
        """The type names of the session's catalog, or ``None`` when its catalog refuses (the caller records it)."""
        from proto_db.errors import ProtoDBError
        catalog = _method("catalog")
        try:
            return sorted(self.quiet(catalog, session)["entities"])
        except ProtoDBError:
            return None

    def _queries(self, db, session, which: str) -> None:
        """Every tree of the kit's queries.py for this database (see the module docstring)."""
        if ARCHIVE not in sys.path:
            sys.path.insert(0, ARCHIVE)
        from docs.kit.semantic import erp_experiment, queries
        ops = _ops()
        if which == "demo":
            def cells_of():
                cells = {"company": queries.company_cell(ops.list_entities(db, queries.COMPANY))}
                for product in queries.PRODUCT_NAMES:
                    found = ops.query(db, ops.from_json(queries.product_named(cells["company"], product)))
                    cells[product] = queries.widget_cell(found)
                return cells
            tables = (("QUESTIONS", queries.QUESTIONS), ("STEP6", queries.STEP6))
        else:
            def cells_of():
                return erp_experiment.question_cells(db)
            tables = (("ERP_QUESTIONS", queries.ERP_QUESTIONS),)
        cells = self.quiet(cells_of)
        from proto_db.semantic import semantic
        for table, trees in tables:
            for name, tree in trees.items():
                tree = ops.from_json(tree(cells))
                source = f"sweep:queries.{table}.{name}"
                if "as_of" in tree:                 # as rc6's agent runs it (operations._screened)
                    at = semantic(db.snapshot_at(base64.b64decode(tree["as_of"])))
                    self.call("query", at, source, tree)
                    source += "@head"
                self.call("query", session, source, tree)

    def write(self, target: str) -> None:
        """Write the records and the swept databases' module lists into the run's target."""
        with open(os.path.join(target, RECORDS), "w", encoding="utf-8") as f:
            for record in self.records:
                f.write(json.dumps(record, ensure_ascii=False, sort_keys=True) + "\n")
        with open(os.path.join(target, SWEPT), "w", encoding="utf-8") as f:
            json.dump(self.databases, f, indent=1, sort_keys=True)


def _pointer(snapshot, root: str):
    value = snapshot.get_root_object(root)
    if value is None:
        return None
    pointer = value.atom_pointer
    return None if pointer is None else (str(pointer.segment), pointer.offset)


# -- the hooks of the generator's processes -----------------------------------------------------------------------

def install_for_script(target: str, source: str) -> Recorder:
    """The recorder of a --run-script process (after py_rc6_corpus's capture is installed)."""
    recorder = Recorder(lambda storage: getattr(storage, "_corpus_name", None), source)
    recorder.install()
    return recorder


def sweep_script(recorder: Recorder, run: dict, target: str) -> None:
    """The sweeps of every space a chapter script wrote, in its process, after it ends."""
    from proto_db import FileStorage, ObjectSpace
    for name, space in sorted(run["spaces"].items()):
        live = [s for s in recorder.live.get(name, ()) if not s._closed]
        if live:
            recorder.sweep(name, live[-1])
            continue
        directory = os.path.join(target, name)
        if not os.path.isfile(os.path.join(directory, "space.root")):
            continue
        opened = ObjectSpace(FileStorage(directory), modules_mapping=space["mapping"])
        try:
            recorder.sweep(name, opened)
        finally:
            opened.close()


def install_for_kit(target: str, source: str) -> Recorder:
    """The recorder of a --run-kit process: the kit's space is TARGET/space."""
    root = os.path.realpath(target)

    def space_of(storage):
        path = getattr(storage, "_path", None)
        if path is None:
            return None
        rel = os.path.relpath(os.path.realpath(path), root)
        return None if rel.startswith(os.pardir) else rel
    recorder = Recorder(space_of, source)
    recorder.install()
    return recorder


def finish_run(recorder: Recorder, target: str) -> str | None:
    """Write the run's records; answer the recorder's failures as text, or ``None``."""
    recorder.write(target)
    return "\n".join(recorder.failures) or None


# -- the generator's last step ------------------------------------------------------------------------------------

def sweep_space_main(outdir: str, space: str, mapping_text: str, out: str, queries: str | None) -> int:
    """--sweep-space: the sweeps of one space of the vectors, kit or model groups, in this process."""
    from proto_db import FileStorage, ObjectSpace
    from py_rc6_resolution_vectors import CONFORMANCE, CONFORMANCE_FIXTURE, CONFORMANCE_MODULE
    mapping = dict(json.loads(mapping_text))
    for name in CONFORMANCE:
        mapping.setdefault(name, CONFORMANCE_MODULE)
    fixture = tempfile.mkdtemp(prefix="semrec-", dir=os.path.join(outdir, "_cwd"))
    with open(os.path.join(fixture, CONFORMANCE_MODULE + ".py"), "w", encoding="utf-8") as f:
        f.write(CONFORMANCE_FIXTURE)
    sys.path.insert(0, fixture)
    if space.startswith("model/"):
        # A model builder's own modules (examples/model/erp_python_rule.py) are importable as its run imported them:
        # from the builder's directory, its sys.path[0] (Task 11: without it the sweep recorded rc6's import
        # refusal of erp_python_rule, an artefact of this process, not what rc6 answers over the space).
        sys.path.insert(0, os.path.join(HERE, "..", "..", "examples", "model"))
    recorder = Recorder(lambda storage: space, f"sweep of {space}")
    opened = ObjectSpace(FileStorage(os.path.join(outdir, space)), modules_mapping=mapping)
    try:
        recorder.sweep(space, opened, queries)
    finally:
        opened.close()
    os.makedirs(out, exist_ok=True)
    recorder.write(out)
    return 0


def _subprocess(argv: list, cwd: str) -> subprocess.CompletedProcess:
    env = dict(os.environ)
    env["PYTHONPATH"] = os.pathsep.join([ARCHIVE, os.path.join(ARCHIVE, "examples", "tutorial")])
    return subprocess.run(argv, cwd=cwd, env=env, capture_output=True, text=True)


def finish(outdir: str, corpus: list) -> int:
    """The generator's last step with --record-semantic: sweep the spaces no hooked process swept, gather every
    run's records into OUTDIR/<space>/answers.jsonl, run step 6, check every ref, write OUTDIR/semantic_counts.json."""
    errors, records, databases = [], [], {}
    work = os.path.join(outdir, "_cwd")
    runs = {}                       # a directory holding a _semantic.jsonl -> the prefix of its records' spaces
    for entry in corpus:
        if entry.get("empty"):
            continue
        group, space = entry["group"], entry["space"]
        if group in ("vectors", "kit", "model"):
            out = os.path.join(work, "sweep-" + space.replace("/", "_"))
            argv = [sys.executable, os.path.abspath(__file__), "--sweep-space", outdir, space,
                    json.dumps(entry["mapping"]), out]
            if space in KIT_QUERIES:
                argv += ["--queries", KIT_QUERIES[space][1]]
            done = _subprocess(argv, tempfile.mkdtemp(prefix="sweep-", dir=work))
            if done.returncode != 0:
                errors.append(f"the sweep of {space} failed:\n{done.stdout[-2000:]}{done.stderr[-4000:]}")
                continue
            runs[out] = ""
        if group not in ("vectors", "model"):           # a model builder runs unhooked: it records nothing
            prefix = space.rsplit("/", 1)[0]
            runs[os.path.join(outdir, prefix)] = prefix + "/"
    for directory, prefix in runs.items():
        path = os.path.join(directory, RECORDS)
        if not os.path.isfile(path):
            errors.append(f"{directory} holds no {RECORDS}")
            continue
        with open(path, encoding="utf-8") as f:
            for line in f:
                record = json.loads(line)
                record["space"] = prefix + record["space"]
                records.append(record)
        swept = os.path.join(directory, SWEPT)
        if os.path.isfile(swept):
            with open(swept, encoding="utf-8") as f:
                for space, found in json.load(f).items():
                    databases[prefix + space] = found
    listed = {entry["space"] for entry in corpus if not entry.get("empty")}
    by_space = collections.defaultdict(list)
    for record in records:
        if record["space"] not in listed:
            errors.append(f"a record names {record['space']!r}, which is no space of the corpus ({record['source']})")
            continue
        modules = databases.get(record["space"], {}).get(record["database"])
        if modules is None:
            errors.append(f"{record['space']} database {record['database']!r} was not swept ({record['source']})")
            continue
        if HELD_OUT_MODULES & set(modules):
            record["held_out"] = "q4"
        by_space[record["space"]].append(record)
    unswept = sorted(listed - set(databases))
    if unswept:
        errors.append(f"spaces never swept: {unswept}")
    for space, found in sorted(by_space.items()):
        with open(os.path.join(outdir, space, ANSWERS), "w", encoding="utf-8") as f:
            for record in found:
                f.write(json.dumps(record, ensure_ascii=False, sort_keys=True) + "\n")
    step6 = os.path.join(outdir, "step6")
    os.makedirs(step6, exist_ok=True)
    done = _subprocess([sys.executable, "-m", "proto_db.agent.step6", "--path",
                        os.path.join(outdir, "kit", "semantic_demo", "space"), "--database", "acme",
                        "--out", os.path.join(step6, "expected.json"),
                        "--canonical", os.path.join(step6, "canonical.msgpack")],
                       tempfile.mkdtemp(prefix="step6-", dir=work))
    if done.returncode != 0:
        errors.append(f"python -m proto_db.agent.step6 failed:\n{done.stderr[-4000:]}")
    if not errors:
        for check in ("--check-refs", "--check-pending"):
            done = _subprocess([sys.executable, os.path.abspath(__file__), check, outdir],
                               tempfile.mkdtemp(prefix="check-", dir=work))
            print(done.stdout, end="")
            if done.returncode != 0:
                errors.append(f"{check} failed:\n{done.stderr[-4000:]}")
    if errors:
        for error in errors:
            print(f"py_rc6_semantic_record: FAILED {error}")
        return 1
    counts = count(records, step6)
    with open(os.path.join(outdir, COUNTS), "w", encoding="utf-8") as f:
        json.dump(counts, f, indent=1, sort_keys=True)
        f.write("\n")
    print(f"py_rc6_semantic_record: {counts['total']} calls in {len(counts['calls'])} spaces "
          f"({', '.join(f'{kind} {n}' for kind, n in counts['kinds'].items())}); {counts['refusals']} refusals, "
          f"{counts['pending_writes']} pending_writes ({counts['pending_writes_held_out']} held out, "
          f"{counts['after_writes']} after writes), "
          f"{counts['held_out_q4']} held out (q4); step 6: "
          f"{counts['step6']['describe']} types, {counts['step6']['queries']} queries")
    return 0


def count(records: list, step6: str) -> dict:
    """The pinned counts (counts.json): calls per space and kind, and the totals."""
    calls: dict = {}
    for record in records:
        per = calls.setdefault(record["space"], {})
        per[record["call"]] = per.get(record["call"], 0) + 1
    with open(os.path.join(step6, "expected.json"), encoding="utf-8") as f:
        expected = json.load(f)
    return {"calls": calls,
            "kinds": {kind: sum(per.get(kind, 0) for per in calls.values()) for kind in CALLS},
            "total": len(records),
            "refusals": sum(1 for r in records if "refusal" in r),
            "pending_writes": sum(1 for r in records if r["pending_writes"]),
            # the calls over uncommitted writes that no probe names, so that no replay can rebuild their transaction:
            # rc6_semantic_replay.sh holds them out on a pinned list (0 since Task 17, decision P5-44)
            "pending_writes_held_out": sum(1 for r in records if r["pending_writes"] and "probe" not in r),
            "after_writes": sum(1 for r in records if r.get("after_writes")),
            "held_out_q4": sum(1 for r in records if r.get("held_out") == "q4"),
            "step6": {"describe": len(expected["describe"]), "queries": len(expected["queries"])}}


def check_pending_main(outdir: str) -> int:
    """--check-pending: the standing control of the pending-writes rule (see the module docstring). Over a copy of
    the demo space, a count query on a transaction is recorded before and after a staged ``create``: only the
    second must be ``pending_writes`` and ``after_writes``, and its answer must count one more company."""
    import shutil
    from proto_db import FileStorage, ObjectSpace
    from proto_db.semantic import semantic
    if ARCHIVE not in sys.path:
        sys.path.insert(0, ARCHIVE)
    from docs.kit.semantic import queries
    copy = tempfile.mkdtemp(prefix="pending-", dir=os.path.join(outdir, "_cwd"))
    shutil.copytree(os.path.join(outdir, "kit", "semantic_demo", "space"), copy, dirs_exist_ok=True,
                    ignore=shutil.ignore_patterns(ANSWERS))
    recorder = Recorder(lambda storage: "pending-check", "check-pending")
    recorder.install()
    space = ObjectSpace(FileStorage(copy), modules_mapping=queries.MAPPING)
    tree = {"from": ["extent", queries.COMPANY], "aggregate": ["count"]}
    try:
        tr = space.open_database(queries.DATABASE).new_transaction()
        try:
            session = semantic(tr)
            session.query(tree)
            session.create(queries.COMPANY, name="Pending check")
            session.query(tree)
        finally:
            tr.abort()
    finally:
        space.close()
    found = [(r["pending_writes"], r.get("after_writes", False), r["answer"]["rows"]) for r in recorder.records]
    before, after = found if len(found) == 2 else (None, None)
    ok = (not recorder.failures and before is not None and before[:2] == (False, False)
          and after[:2] == (True, True) and len(before[2]) == 1 and len(after[2]) == 1
          and after[2][0]["count"] == before[2][0]["count"] + 1)
    print(f"py_rc6_semantic_record: pending-writes control {'fires' if ok else 'FAILED'}: {found} {recorder.failures}")
    return 0 if ok else 1


def check_refs_main(outdir: str) -> int:
    """--check-refs: open every recorded ref with Database.snapshot_at (Not-confirmed item 2)."""
    from proto_db import FileStorage, ObjectSpace
    with open(os.path.join(outdir, "corpus.json"), encoding="utf-8") as f:
        corpus = json.load(f)
    failures, opened = [], 0
    for entry in corpus:
        path = None if entry.get("empty") else os.path.join(outdir, entry["space"], ANSWERS)
        if path is None or not os.path.isfile(path):
            continue
        wanted = {}
        with open(path, encoding="utf-8") as f:
            for line in f:
                record = json.loads(line)
                wanted.setdefault((record["database"], record["ref"]), set()).add(record["number"])
        space = ObjectSpace(FileStorage(os.path.join(outdir, entry["space"])))
        try:
            for (database, ref), numbers in sorted(wanted.items()):
                try:
                    version = space.open_database(database).snapshot_at(ref).version
                except Exception as e:                      # noqa: BLE001 - reported
                    failures.append(f"{entry['space']} {database} {ref}: {type(e).__name__}: {e}")
                    continue
                if numbers != {version}:
                    failures.append(f"{entry['space']} {database} {ref}: version {version}, recorded {numbers}")
                opened += 1
        finally:
            space.close()
    for failure in failures:
        print(f"py_rc6_semantic_record: ref does not open: {failure}", file=sys.stderr)
    print(f"py_rc6_semantic_record: {opened} refs opened with Database.snapshot_at, {len(failures)} failed")
    return 1 if failures else 0


if __name__ == "__main__":
    args = sys.argv[1:]
    if len(args) in (5, 7) and args[0] == "--sweep-space":
        queries = None
        if len(args) == 7:
            if args[5] != "--queries" or args[6] not in ("demo", "erp"):
                sys.exit(2)
            queries = args[6]
        sys.exit(sweep_space_main(args[1], args[2], args[3], args[4], queries))
    if len(args) == 2 and args[0] == "--check-refs":
        sys.exit(check_refs_main(args[1]))
    if len(args) == 2 and args[0] == "--check-pending":
        sys.exit(check_pending_main(args[1]))
    print(__doc__.split("\n\n")[1])
    sys.exit(2)
