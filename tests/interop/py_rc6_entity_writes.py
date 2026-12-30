"""The rc6 half of the entity-write tests of phase 5, Task 9 (tests/unit/entity_writes.st,
tests/unit/entity_writes_concurrency.st, tests/unit/semantic_tx_reads.st).

Usage (the rc6 venv: PY_RC6, PYTHONPATH the archive root and tests/interop/rc6_entity_modules, as
_rc6_entity_writes.sh sets them):
    python py_rc6_entity_writes.py run CASES GROUP
        runs every case of the group GROUP of the case file CASES (tests/fixtures/entity_write_cases.json, whose
        'about' gives the step language) through proto_db v2.0.0rc6's semantic session, and prints one JSON line
        per case: {"name": the case, "outcomes": [the outcome of each step]}. An outcome is {"answer": form} or
        {"refusal": {"class", "text"}} (with {"unit": {"kind", "root", "key", "index"}} for a conflict, and
        {"constraint": {"constraint", "meaning", "entity", "values": the names of its values, sorted}} for a
        ProtoConstraintError), every cell
        name the case labelled replaced by '<label>'. The forms: null, booleans, ints and strings as themselves; a
        Decimal {"decimal": str}; a float {"float": repr}; a date {"date": isoformat}; UNKNOWN {"unknown": true};
        NO_VALUE {"no_value": true}; an entity (a handle or a version) {"cell": its label}; the members of a many end
        {"members": [forms]}; a query's answer {"rows": [forms]} (with "explain": also "indexed", the number of
        terms its plan answers through an index, and "indexes", the indexes it reads, sorted); a units step the read
        log's units, sorted; a lineage step [{entity, start, end, predecessors, successors}]; an entries step the
        [key or "<none>", member] of each element of an end, sorted; an index-names step the end's index names.
        A case runs over the database 'ew' with ew_base installed, or the case's "database" with its "module"
        installed; a case's "source" names the file of rc6's tests/unit/semantic_modules that declares that module,
        imported from the tag (RC6_REPO, RC6_TAG_COMMIT: git show, no file written).
    python py_rc6_entity_writes.py seed CASES NAME DIRECTORY
        writes, in a file space at DIRECTORY, the database the case NAME starts from (a case with 'earlier': the
        modules an earlier writer installed, which protoBaseST cannot install unmarked), for protoBaseST to open.
    python py_rc6_entity_writes.py probe NAME [WORKDIR]
        runs the probe NAME of py_rc6_task11_probes.py (a rc6 test's observations, as data).
Exit status 0 when every case ran (a refusal is an outcome, not a failure).
"""
import datetime
import json
import os
import re
import subprocess
import sys
import types
from decimal import Decimal

from unittest import mock

from proto_db import FileStorage, ObjectSpace
from proto_db.errors import ProtoConflictError, ProtoConstraintError, ProtoDBError
from proto_db.storage.memory import MemoryStorage
from proto_db.semantic import semantic
from proto_db.semantic.entities import Members, Version
from proto_db.values import MISSING, NO_VALUE, UNKNOWN, MutableObject
from proto_db.collections.lists import List


def _load_rc6_module(file_name: str) -> dict:
    """Import rc6's tests/unit/semantic_modules/<file_name>.py from the tag (git show, no file written) and answer the
    modules mapping of the registry modules it declares (each name -> that import path), as rc6's tests give their
    space tests.unit.semantic_modules.MAPPING. 'kit:<name>' is the demo module docs/kit/semantic/<name>.py of the
    rc6 archive on the path (rc6 MAPPING maps acme_sales there), 'tutorial:<name>' the tutorial's module
    examples/tutorial/<name>.py; a list is the union of its members' mappings."""
    if isinstance(file_name, list):
        out = {}
        for each in file_name:
            out.update(_load_rc6_module(each))
        return out
    if file_name.startswith("kit:"):
        name = file_name[len("kit:"):]
        return {name: f"docs.kit.semantic.{name}"}
    if file_name.startswith("lazy:"):               # the module's code imported only when an install needs it, as
        name = file_name[len("lazy:"):]               # rc6's MAPPING imports it (Task 14: a data type accepted before
        path = f"rc6_lazy_{name}"                     # the code that declares its name is loadable)
        if not any(isinstance(f, _LazySource) and f.path == path for f in sys.meta_path):
            sys.meta_path.insert(0, _LazySource(path, name))
        return {"acme_sales": "docs.kit.semantic.acme_sales", name: path}
    if file_name.startswith("tutorial-path:"):      # the same, imported by its bare name with examples/tutorial on
        name = file_name[len("tutorial-path:"):]      # sys.path, as rc6's docs/kit/semantic/erp_experiment.py imports
        import examples.tutorial                      # erp_model and erp_sales (erp_sales imports erp_model; Task 12)
        folder = list(examples.tutorial.__path__)[0]
        if folder not in sys.path:
            sys.path.insert(0, folder)
        return {name: name}
    if file_name.startswith("tutorial:"):           # the tutorial's module examples/tutorial/<name>.py
        name = file_name[len("tutorial:"):]
        return {name: f"examples.tutorial.{name}"}
    if file_name in sys.modules:
        return _MAPPINGS[file_name]
    source = subprocess.run(["git", "-C", os.environ["RC6_REPO"], "show",
                             f"{os.environ['RC6_TAG_COMMIT']}:tests/unit/semantic_modules/{file_name}.py"],
                            check=True, capture_output=True, text=True).stdout
    module = types.ModuleType(file_name)
    module.__file__ = f"<rc6>/tests/unit/semantic_modules/{file_name}.py"
    sys.modules[file_name] = module
    exec(compile(source, module.__file__, "exec"), module.__dict__)
    names = re.findall(r'module\("([a-z0-9_]+)"', source)
    for listed in re.findall(r'for _name in \(([^)]*)\)', source):     # module(_name, ...) over a tuple of names
        names += re.findall(r'"([a-z0-9_]+)"', listed)
    _MAPPINGS[file_name] = {name: file_name for name in names}
    return _MAPPINGS[file_name]


_MAPPINGS: dict = {}


class _LazySource:
    """A finder and loader of the import path ``path``: rc6's tests/unit/semantic_modules/<file_name>.py from the tag,
    executed when first imported (Task 14; no file written)."""

    def __init__(self, path: str, file_name: str):
        self.path, self.file_name = path, file_name

    def find_spec(self, fullname, path=None, target=None):
        import importlib.util
        return importlib.util.spec_from_loader(fullname, self) if fullname == self.path else None

    def create_module(self, spec):
        return None

    def exec_module(self, module):
        source = subprocess.run(["git", "-C", os.environ["RC6_REPO"], "show",
                                 f"{os.environ['RC6_TAG_COMMIT']}:tests/unit/semantic_modules/{self.file_name}.py"],
                                check=True, capture_output=True, text=True).stdout
        module.__file__ = f"<rc6>/tests/unit/semantic_modules/{self.file_name}.py"
        exec(compile(source, module.__file__, "exec"), module.__dict__)


def _unlabelled(text: str) -> str:
    """``text`` with the uuid of every cell name no step labelled ('<type>#<32 hex digits>', a refused write's new
    cell or an unlabelled one) written '#<new>': a new cell's name is random on each side.  Two different uuids in one
    text are told apart (ledger line 137): the first written '#<new>', the next '#<new2>', '#<new3>', ..., in order
    of first appearance, so a text naming two unlabelled cells never reads as one naming a single cell twice."""
    seen = []

    def number(match):
        uuid = match.group(0)
        if uuid not in seen:
            seen.append(uuid)
        n = seen.index(uuid) + 1
        return "#<new>" if n == 1 else f"#<new{n}>"
    return re.sub(r"#[0-9a-f]{32}", number, text)


def _built(storage, module, database, source, earlier, accept_policy=None):
    """A space over storage with the database 'database': 'module' installed (none when null), then each module of
    'earlier' installed as a writer of the revision before the install markers did (rc6's
    tests/support/semantic_statements.py installed_by_an_earlier_writer and test_semantic_relationship_rules.py
    installed_before_atom_rules: store.mark_enforcing patched to leave the Module item unmarked, so the value types
    and relationship invariants it states are described only; Task 11)."""
    from proto_db.semantic import store
    mapping = None if source is None else _load_rc6_module(source)
    options = {} if accept_policy is None else {"accept_policy": accept_policy}
    space = ObjectSpace(storage, **options) if mapping is None else ObjectSpace(storage, modules_mapping=mapping,
                                                                                **options)
    db = space.new_database(database)
    if module is not None:
        db.run(lambda tr: tr.install_module(module))
    for each in earlier or ():
        with mock.patch.object(store, "mark_enforcing", lambda item, *args, **kwargs: item):
            db.run(lambda tr, each=each: tr.install_module(each))
    return space, db


class Case:
    def __init__(self, name: str, module: str = "ew_base", database: str = "ew", source: str = None,
                 earlier: list = None, policy: str = None, storage=None, erp: bool = False, file: bool = False):
        self.name = name
        self.calls: list = []           # what the case's acceptance policy saw (Task 13)
        self.path = None                # the directory of a file space (a case with "erp" or "file"; Task 16)
        self.mapping = None if source is None else _load_rc6_module(source)
        self.database = database
        if erp:                         # rc6's erp_db fixture: erp_experiment.build, then the database opened
            from docs.kit.semantic import erp_experiment
            self.path = _work_dir("rc6-erp")
            erp_experiment.build(self.path)
            self.mapping = erp_experiment.MAPPING
            self.space = ObjectSpace(FileStorage(self.path), modules_mapping=self.mapping)
            self.db = self.space.open_database(erp_experiment.DATABASE)
        else:
            if file and storage is None:    # a file space, so that a reopen step reads it back (Task 16)
                self.path = _work_dir("rc6-file")
                storage = FileStorage(self.path)
            self.space, self.db = _built(MemoryStorage() if storage is None else storage, module, database, source,
                                         earlier, self._policy(policy))
        self.txs: dict = {}
        self.labels: dict = {}          # label -> cell name
        self.versions: dict = {}        # label -> a version relate answered (an atom without identity has no cell)
        self.oids: dict = {}            # label -> the oid of a version an oid step read (Task 11)
        self.marks: dict = {}           # label -> a record pointer or a catalog a mark step kept (Task 13)

    def other_writer_install(self, module: str) -> None:
        """Another writer of the case's file space installs module and commits, in a process of its own
        (py_rc6_other_writer.py): this process has not imported the module's code then (Task 19 fix round 1)."""
        helper = os.path.join(os.path.dirname(os.path.abspath(__file__)), "py_rc6_other_writer.py")
        env = dict(os.environ, PYTHONPATH=os.pathsep.join(each for each in sys.path if each))
        subprocess.run([sys.executable, helper, self.path, self.database, module], check=True, env=env)

    def tx(self, name: str):
        tr = self.txs.get(name)
        if tr is None or not tr.is_active:
            tr = self.txs[name] = self.db.new_transaction()
        return tr

    def _consts(self, tree):
        if isinstance(tree, list):
            if len(tree) == 2 and tree[0] == "const" and isinstance(tree[1], dict):
                return ["const", self.value(tree[1])]
            return [self._consts(each) for each in tree]
        return tree

    def text(self, text: str) -> str:
        for label, cell in sorted(self.labels.items(), key=lambda item: -len(item[1])):
            text = text.replace(cell, f"<{label}>")
        return _unlabelled(text)

    def label_of(self, cell: str) -> str:
        for label, name in self.labels.items():
            if name == cell:
                return label
        return _unlabelled(cell)

    def tree(self, spec):
        """An expression tree with each {"decimal": text} as that Decimal (Task 15)."""
        if isinstance(spec, dict) and set(spec) == {"decimal"}:
            return Decimal(spec["decimal"])
        if isinstance(spec, list):
            return [self.tree(x) for x in spec]
        if isinstance(spec, dict):
            return {k: self.tree(v) for k, v in spec.items()}
        return spec

    def value(self, spec):
        if isinstance(spec, dict):
            if "ref" in spec:
                return MutableObject(self.labels[spec["ref"]])
            if "cell" in spec:
                return MutableObject(spec["cell"])
            if "raw" in spec:
                return spec["raw"]
            if "name_of" in spec:           # that labelled cell's name, a text (Task 15)
                return self.labels[spec["name_of"]]
            if "decimal" in spec:
                return Decimal(spec["decimal"])
            if "date" in spec:
                return datetime.date.fromisoformat(spec["date"])
            if "float" in spec:
                return float(spec["float"])
            if spec == {"unknown": True}:
                return UNKNOWN
            if spec == {"no_value": True}:
                return NO_VALUE
            if "tuple" in spec:             # a tuple of values (Task 16)
                return tuple(self.value(each) for each in spec["tuple"])
            raise ValueError(f"unknown value form {spec!r}")
        return spec

    def entity(self, spec):
        if isinstance(spec, str):
            return MutableObject(self.labels[spec])
        return self.value(spec)

    def form(self, value):
        if isinstance(value, Version):
            return {"cell": self.label_of(value.entity.name)} if value.entity is not None else {"atom": True}
        if isinstance(value, MutableObject):
            return {"cell": self.label_of(value.name)}
        if isinstance(value, Members):
            return {"members": [self.form(member) for member in value]}
        if value is UNKNOWN:
            return {"unknown": True}
        if value is MISSING:
            return {"missing": True}
        if value is NO_VALUE:
            return {"no_value": True}
        if value is None or isinstance(value, (bool, int, str)):
            return value
        if isinstance(value, Decimal):
            return {"decimal": str(value)}
        if isinstance(value, float):
            return {"float": repr(value)}
        if isinstance(value, datetime.date):
            return {"date": value.isoformat()}
        if isinstance(value, dict):
            # a query row that selects: {"row": its paths' forms}
            return {"row": {key: self.form(v) for key, v in value.items()}}
        raise ValueError(f"no form for {type(value).__name__}")

    def unit_form(self, unit):
        key = unit.key
        if isinstance(key, str):
            key = self.text(key)
        return {"kind": unit.kind.value, "root": unit.root, "key": key, "index": unit.index}

    def _policy(self, name):
        """The acceptance policy a case's "policy" names (Task 13): None (the default policy), "always", "never",
        "recording" (records [status, supersedes, attribution] and accepts) or "root-free" (records and answers
        whether the space root is free)."""
        if name is None:
            return None
        if name == "always":
            return lambda statement, attribution: True
        if name == "never":
            return lambda statement, attribution: False
        if name == "recording":
            def recording(statement, attribution):
                self.calls.append([statement["status"], statement.get("supersedes"), attribution])
                return True
            return recording
        if name == "root-free":
            from proto_db.transactions import Transaction

            def root_free(statement, attribution):
                free = not Transaction._holding_root_lock()
                self.calls.append(free)
                return free
            return root_free
        if name == "reentrant":             # accepts the proposal once more from inside its own evaluation, through
            def reentrant(statement, attribution):   # the main transaction's session (Task 19 fix round 1)
                if statement["status"] == "accepted" and not self.calls:
                    self.calls.append(statement.get("supersedes"))
                    semantic(self.tx("main")).accept(statement["supersedes"])
                return True
            return reentrant
        raise ValueError(f"unknown policy {name!r}")

    def deep(self, value):
        """``value`` (statement views, describe answers: JSON data) with every labelled cell name and statement id
        written '<label>' and every other one '#<new>' (Task 13)."""
        if isinstance(value, str):
            return self.text(value)
        if isinstance(value, dict):
            return {(self.text(k) if isinstance(k, str) else k): self.deep(v) for k, v in value.items()}
        if isinstance(value, (list, tuple)):
            return [self.deep(v) for v in value]
        if isinstance(value, Decimal):
            return {"decimal": str(value)}
        return value

    def statement(self, step: dict, statement_id: str):
        """The answer of a statement write: its id as text, kept under the step's label when it has one."""
        if "label" in step:
            self.labels[step["label"]] = statement_id
        return self.text(statement_id)

    def note_form(self, value):
        """The form of a note's value: a sequence the forms of its items, a map the forms of its values."""
        from collections.abc import Mapping
        if isinstance(value, Mapping):
            return {str(k): self.note_form(v) for k, v in value.items()}
        if isinstance(value, (list, tuple)) or type(value).__name__ in ("FrozenList", "List"):
            return [self.note_form(v) for v in value]
        return self.form(value)

    def _named(self, value):
        """``value`` with each ``{"name_of": label}`` the name of that labelled cell (Task 12)."""
        if isinstance(value, dict):
            if set(value) == {"name_of"}:
                return self.labels[value["name_of"]]
            return {k: self._named(v) for k, v in value.items()}
        if isinstance(value, list):
            return [self._named(v) for v in value]
        return value

    def report_form(self, report: dict, step: dict) -> dict:
        """A report's form: its fields with the violators written '<label>' or '#<new>'; with "ordered" whether the
        violators are in code-point order, with "sort" their forms sorted (Task 12)."""
        out = self.deep(report)
        if step.get("ordered"):
            out["ordered"] = list(report["violators"]) == sorted(report["violators"])
        if step.get("sort"):
            out["violators"] = sorted(out["violators"])
        return out

    def _at(self, step: dict):
        """The session a report step reads: a snapshot's at the database's history position "at", else the step's
        transaction's."""
        return semantic(self.db.snapshot_at(self.db.history()[step["at"]]))

    def report_step(self, op: str, step: dict, tr, s):
        """The rule, audit and report steps of Task 12, or NotImplemented."""
        from proto_db.semantic import rules
        if op == "audit":
            return self.report_form(s.audit(step["rule"]), step)
        if op == "snapshot-audit":
            return self.report_form(semantic(self.db.snapshot_at(tr.snapshot_ref)).audit(step["rule"]), step)
        if op == "audit-at":
            return self.report_form(rules.audit_at(self.db.snapshot_at(self.db.history()[step["at"]]), step["rule"]),
                                    step)
        if op in ("commit-report", "reports", "write-reports"):
            session = self._at(step) if "at" in step else s
            if op == "commit-report":
                return [self.report_form(r, step) for r in session.commit_report()]
            found = session.reports() if op == "reports" else session.write_reports()
            return {self.text(rule): self.report_form(r, step) for rule, r in found.items()}
        if op == "history-version":
            return self.db.history()[step["at"]].version
        if op == "caveats":
            query = {"from": ["via", ["cell", self.labels[step["from"][1]]], *step["from"][2:]],
                     "aggregate": step["aggregate"]}
            return self.deep(s.query(query).get("caveats"))
        if op == "label-cell":              # the one cell whose name starts with "prefix", labelled
            found = [name for name in tr.mutable_names() if name.startswith(step["prefix"])]
            self.labels[step["label"]] = found[0]
            return len(found)
        if op == "stored-version":          # the format version of the cell's stored record, from its bytes
            from proto_db.storage import format as fmt
            record = tr.get_mutable(self.labels[step["target"]])
            payload = record.context.storage.get_atom(record.atom_pointer)
            return fmt.atom_version(payload, fmt.payload_features(payload))
        return NotImplemented

    def probe(self, step: dict, s):
        """The call a probe step asks (Task 17): describe {type}, list_entities {filter?}, catalog, notes {target} or
        query {query, members?}, made on the session ``s`` and answered as the session answers it."""
        call = step["call"]
        if call == "describe":
            return s.describe(step["type"])
        if call == "list_entities":
            return s.list_entities(step.get("filter"))
        if call == "catalog":
            return s.catalog()
        if call == "notes":
            return s.notes(self.entity(step["target"]))
        if call == "query":
            tree = dict(step["query"])
            if tree["from"][0] == "via":
                tree["from"] = ["via", ["cell", self.labels[tree["from"][1]]], *tree["from"][2:]]
            if "where" in tree:
                tree["where"] = self._consts(tree["where"])
            return s.query(tree, members=step.get("members", False))
        raise ValueError(f"unknown probe call {call!r}")

    def sid(self, spec: str) -> str:
        return self.labels.get(spec, spec)

    def type_step(self, op: str, step: dict, tr, s):
        """The data-type and reclassification steps of Task 14, or NotImplemented."""
        if op == "declare-type":
            options = {key: step[key] for key in ("supertypes", "elements", "entity", "module") if key in step}
            return self.statement(step, s.declare_type(step["type"], **options))
        if op == "reclassify":
            s.reclassify(self.entity(step["target"]), step["type"])
            return None
        if op == "record-type":             # the type name of the entity's record
            return type(s.get(self.entity(step["target"])).record).__type_name__
        if op == "import-code":             # the mapping imports the module's code at its install
            return None
        if op == "view-read":               # getattr on the record tr.get_mutable answers, tr the current reader
            from proto_db import resolution     # (protoBaseST's tr view: names its reader): its class's parents
            token = resolution.set_reader(tr)
            try:
                return self.form(getattr(tr.get_mutable(self.labels[step["target"]]), step["attr"]))
            finally:
                resolution.reset_reader(token)
        if op == "space-view-read":         # the same on the current version's record, no reader current
            snapshot = self.db.snapshot_at(self.db.history()[0])
            return self.form(getattr(snapshot.get_mutable(self.labels[step["target"]]), step["attr"]))
        if op == "agent-describe":
            from proto_db.agent import operations
            return self.deep(operations.describe(self.db, step["type"]).get(step["key"]))
        if op == "agent-list":
            from proto_db.agent import operations
            return step["type"] in [e["type_name"] for e in operations.list_entities(self.db)["entities"]]
        return NotImplemented

    def migration_step(self, op: str, step: dict, tr, s):
        """The migration, promotion, backfill, dry-run and data-extension steps of Task 15, or NotImplemented."""
        from proto_db.semantic import migrations
        if op == "declare-migration":       # declare_migration(step["migration"], subject, to=, conversion=, reason=)
            options = {key: step[key] for key in ("to", "conversion", "reason") if key in step}
            if "conversion" in options:     # a {"decimal": text} constant is that Decimal (Task 15)
                options["conversion"] = self.tree(options["conversion"])
            return self.statement(step, s.declare_migration(step["migration"], step["subject"], **options))
        if op == "replace-migration":       # the value in force with 'set' put over it (a map merged one level)
            sid = self.sid(step["id"])
            value = dict(next(item for item in s.statements() if item["id"] == sid)["value"])
            for key, change in step["set"].items():
                value[key] = {**value[key], **change} if isinstance(change, dict) and isinstance(value.get(key), dict) \
                    else change
            return self.statement(step, s.replace(sid, value, reason=step.get("reason")))
        if op == "promote":
            options = {"to": step["to"]} if "to" in step else {}
            return self.statement(step, s.promote(step["subject"], reason=step.get("reason"), **options))
        if op == "extend":
            options = {key: step[key] for key in ("entity", "module") if key in step}
            return self.statement(step, s.extend(step["type"], elements=step["elements"], **options))
        if op == "backfill":                # migrations.backfill(db, id, attribution=, batch=, on_batch=, _before_commit=)
            options = {"batch": step["batch"]} if "batch" in step else {}
            seen = []
            if "interrupt_after" in step:   # stopped after that many batches: {"interrupted": batches}
                def on_batch(converted):
                    seen.append(converted)
                    if len(seen) >= step["interrupt_after"]:
                        raise _Interrupted()
                options["on_batch"] = on_batch
            if "count_batches" in step:     # the batches run, kept as the answer's "batches"
                options["on_batch"] = lambda converted: seen.append(converted)
            if "raw_create" in step:        # before the first batch commits, another transaction writes a cell raw
                done, spec = [], step["raw_create"]

                def before_commit():
                    if not done:
                        done.append(True)
                        self.db.run(lambda other: other.new_mutable(spec["name"], other.get_mutable(
                            self.labels[spec["like"]]).with_(**{n: self.value(v) for n, v in spec["with"]})))
                        self.labels[spec["label"]] = spec["name"]
                options["_before_commit"] = before_commit
            if "concurrent_update" in step:     # before the first batch commits, another transaction updates
                done, spec = [], step["concurrent_update"]

                def before_commit():
                    if not done:
                        done.append(True)
                        self.db.run(lambda other: semantic(other).update(
                            self.entity(spec["target"]), **{n: self.value(v) for n, v in spec["with"]}))
                options["_before_commit"] = before_commit
            counts: dict = {}
            original = migrations.pending
            if "count_pending" in step:     # rc6 test_batches_visit_each_cell_once: pending's calls per cell
                def counted(record, found, target, reader):
                    name = getattr(reader, "entity", None).name
                    counts[name] = counts.get(name, 0) + 1
                    return original(record, found, target, reader)
                migrations.pending = counted
            try:
                answer = self.deep(migrations.backfill(self.db, self.sid(step["id"]),
                                                       attribution=step.get("attribution"), **options))
                if "count_batches" in step:
                    answer = {**answer, "batches": len(seen)}
                if "count_pending" in step:     # rc6's assertion: {max <= 4, sum <= 4 N, any call}
                    answer = {**answer, "pending": [max(counts.values(), default=0) <= 4,
                                                    sum(counts.values()) <= 4 * step["count_pending"], bool(counts)]}
                return answer
            except _Interrupted:
                return {"interrupted": len(seen)}
            finally:
                migrations.pending = original
        if op == "raw-new":                 # tr.new_mutable(name, like's record with_(with)), labelled (Task 15)
            tr.new_mutable(step["name"], tr.get_mutable(self.labels[step["like"]]).with_(
                **{n: self.value(v) for n, v in step["with"]}))
            self.labels[step["label"]] = step["name"]
            return None
        if op == "remove-cell":             # tr.remove_mutable(cell) (Task 15)
            tr.remove_mutable(self.labels[step["target"]])
            return None
        if op == "label-defined":           # labels the first target whose record in tr defines attr (Task 15)
            for label in step["targets"]:
                if tr.get_mutable(self.labels[label]).has_defined_attr(step["attr"]):
                    self.labels[step["label"]] = self.labels[label]
                    return True
            return False
        if op == "label-value":             # labels the cell an attribute of target's record names (Task 15)
            found = tr.get_mutable(self.labels[step["target"]])._own[step["attr"]]
            self.labels[step["label"]] = getattr(found, "name", found)
            return None
        if op == "still-to-convert":        # the labels of the cells the migration still converts (rc6
            from proto_db.semantic import migrations as m    # test_semantic_backfill.py still_to_convert)
            reading = self.db.new_transaction()
            try:
                rs = semantic(reading)
                item = m.in_force_migration(rs._statement_items()[0], self.sid(step["id"]))
                out = []
                for name in [n for n in reading.mutable_names() if "#" in n]:
                    record = reading.get_mutable(name)
                    type_name = getattr(type(record), "__type_name__", None)
                    if type_name is None or type_name not in rs._verified()["entities"]:
                        continue
                    found = rs._migrations(type_name)
                    if any(m._same_migration(x, item["value"]) for x in found) and m.pending(
                            record, found, item["value"], rs._conversion_reader(MutableObject(name))):
                        out.append(self.text(name))
                return sorted(out)
            finally:
                reading.abort()
        if op == "stored-count":            # how many of the targets' records store the attribute (Task 15)
            return sum(1 for label in step["targets"] if step["attr"] in tr.get_mutable(self.labels[label])._own)
        if op == "migration-state":         # the state of the migration in force the chain of id leads to
            return migrations.in_force_migration(semantic(self.db.new_transaction())._statement_items()[0],
                                                 self.sid(step["id"]))["value"]["state"]
        if op == "mark-version":            # the current version's history entry, kept under "label"
            self.marks[step["label"]] = self.db.history()[0]
            return None
        if op in ("read-at", "stored-at"):  # at the marked version: a read through its session, or its raw record
            snapshot = self.db.snapshot_at(self.marks[step["mark"]])
            if op == "stored-at":
                own = snapshot.get_mutable(self.labels[step["target"]])._own
                return self.form(own[step["attr"]]) if step["attr"] in own else {"absent": True}
            version = semantic(snapshot).get(self.entity(step["target"]))
            return self.form(semantic(snapshot)._operations().attribute(version, step["attr"]))
        if op == "backfill-batch":          # migrations.backfill_batch(tr, id, batch=, after=): [converted, state, cursor]
            options = {"batch": step["batch"]} if "batch" in step else {}
            if "after" in step:
                options["after"] = self.labels[step["after"]]
            converted, state, cursor = migrations.backfill_batch(tr, self.sid(step["id"]), **options)
            cursor = None if cursor is None else self.text(cursor)
            if cursor is not None and cursor[1:-1] in step.get("alike", ()):     # which is last is the uuids' order
                cursor = "<" + "|".join(step["alike"]) + ">"
            return [converted, state, cursor]
        if op == "dry-run":                 # migrations.dry_run(db, id, as_of=history()[at], sample=)
            options = {"sample": step["sample"]} if "sample" in step else {}
            if "mark" in step:
                options["as_of"] = self.marks[step["mark"]]
            report = migrations.dry_run(self.db, self.sid(step["id"]), **options)
            out = self.deep({key: (self._shown_form(value) if key == "sample" else value)
                             for key, value in report.items()})
            if step.get("sort"):            # the failures and the sample in a fixed order (theirs is the uuids')
                for key in ("failures", "sample"):
                    out[key] = sorted(out[key], key=lambda entry: json.dumps(entry, sort_keys=True))
            return out
        return NotImplemented

    def _shown_form(self, sample):
        """A dry run's sample with each shown value by its form (a value the sample shows as it is)."""
        def shown(value):
            if isinstance(value, dict):
                return {k: shown(v) for k, v in value.items()}
            if isinstance(value, list):
                return [shown(v) for v in value]
            if isinstance(value, str):
                return self.text(value)
            return self.form(value)
        return [{"cell": self.text(entry["cell"]), "before": shown(entry["before"]), "after": shown(entry["after"])}
                for entry in sample]

    def statement_step(self, op: str, step: dict, tr, s):
        """The statement and note steps of Task 13, or NotImplemented."""
        if op == "begin":                   # the named transaction, attributed with "attribution" (null: none)
            self.txs[step.get("tx", "main")] = self.db.new_transaction(attribution=step.get("attribution"))
            return None
        if op == "propose":
            options = {key: step[key] for key in ("qualifiers", "reason") if key in step}
            if "evidence" in step:          # "evidence_as_given": the value itself, a str too (Task 19)
                options["evidence"] = step["evidence"] if step.get("evidence_as_given") else tuple(step["evidence"])
            value = self._consts(step["value"]) if step.get("consts") else step["value"]
            if step.get("cells"):           # {"name_of": label} is that cell's name (Task 12)
                value = self._named(value)
            return self.statement(step, s.propose(step["kind"], step["subject"], value, **options))
        if op == "accept":
            return self.statement(step, s.accept(self.sid(step["id"]), reason=step.get("reason")))
        if op == "replace":
            return self.statement(step, s.replace(self.sid(step["id"]), step["value"], reason=step.get("reason")))
        if op == "retract":
            return self.statement(step, s.retract(self.sid(step["id"]), reason=step.get("reason")))
        if op == "withdraw":
            return self.statement(step, s.withdraw(self.sid(step["id"]), reason=step.get("reason")))
        if op == "label-statement":         # the id of the one statement listed with these fields, labelled
            found = [v for v in s.statements(subject=step.get("subject"), kind=step.get("kind"),
                                             status=step.get("status"))]
            self.labels[step["label"]] = found[-1 if step.get("last") else 0]["id"]    # "last": the latest (Task 15)
            return len(found)
        if op == "statements":
            return self.deep(s.statements(subject=step.get("subject"), kind=step.get("kind"),
                                          status=step.get("status")))
        if op == "describe-type":           # the value of "key" in the type's describe (null when absent)
            options = {"qualifiers": step["qualifiers"]} if "qualifiers" in step else {}
            return self.deep(s.describe(step["type"], **options).get(step["key"]))
        if op == "attribute":               # the field "key" of the described attribute "name" (or whether it is there)
            options = {"qualifiers": step["qualifiers"]} if "qualifiers" in step else {}
            found = next((a for a in s.describe(step["type"], **options)["attributes"] if a["name"] == step["name"]),
                         None)
            if "key" not in step:
                return found is not None
            return None if found is None else self.deep(found.get(step["key"]))
        if op == "note":                    # of an atom without identity by its "version" label (Task 16)
            target = self.versions[step["version"]] if "version" in step else self.entity(step["target"])
            s.note(target, step["name"], self.value(step["value"]))
            return None
        if op == "notes":
            return {name: self.note_form(v) for name, v in sorted(s.notes(self.entity(step["target"])).items())}
        # Fix round 1 (review, IMPORTANT 3): rc6 test_notes_never_touch_the_record_or_ext, _the_catalog,
        # test_a_note_through_a_snapshot_is_refused and test_version_note_is_a_method_..., step by step
        if op == "mark-record":             # the atom pointer of the entity's record, kept under "label"
            self.marks[step["label"]] = s.get(self.entity(step["target"])).record.atom_pointer
            return None
        if op == "same-record":
            return s.get(self.entity(step["target"])).record.atom_pointer == self.marks[step["label"]]
        if op == "mark-catalog":            # the session's catalog, kept under "label"
            self.marks[step["label"]] = s.catalog()
            return None
        if op == "same-catalog":            # [equal to the kept one, whether its repr names "contains"]
            after = s.catalog()
            return [after == self.marks[step["label"]], step["contains"] in repr(after)]
        if op == "snapshot-note":
            semantic(self.db.snapshot_at(tr.snapshot_ref)).note(self.entity(step["target"]), step["name"],
                                                                self.value(step["value"]))
            return None
        if op == "version-note":            # Version.note, a method of the version (a 'version' label: Task 19)
            version = self.versions[step["version"]] if "version" in step else s.get(self.entity(step["target"]))
            version.note(step["name"], self.value(step["value"]))
            return None
        if op == "version-notes":
            return {name: self.note_form(v) for name, v in sorted(s.get(self.entity(step["target"])).notes().items())}
        if op == "policy-calls":
            return self.deep(self.calls)
        if op == "policy-under-root":       # the default policy run with the space root held
            from proto_db.purity import HOLDING_ROOT
            from proto_db.semantic.statements import default_accept_policy, run_accept_policy
            with HOLDING_ROOT:
                run_accept_policy(default_accept_policy, {}, {"agent": "ann"})
            return None
        if op == "probe-migration":         # migrations.declared over the session's model with "patch" put over a
            import copy                     # copy of it (Task 19: what no fixture module declares)
            from proto_db.semantic import migrations as _migrations
            model = copy.deepcopy(s._verified())
            conversion = self.tree(step["conversion"]) if "conversion" in step else None
            item = None                     # "before": declared over the model as it is, checked over the patched one
            if step.get("before"):          # (a migration accepted after the model changed under it)
                item = _migrations.declared(copy.deepcopy(model), step["migration"], step["subject"],
                                            to=step.get("to"), conversion=conversion)
            for path, value in step.get("patch", ()):
                _put_at(model, path, value)
            if item is not None:
                _migrations.check_declarable(model, step["subject"], item)
                return None
            _migrations.declared(model, step["migration"], step["subject"], to=step.get("to"), conversion=conversion)
            return None
        if op == "validation-report":       # a ValidationReport record of the fields given (Task 19)
            from proto_db.catalog.atoms import ValidationReport
            ValidationReport(**{k: tuple(v) if isinstance(v, list) else v for k, v in step["fields"].items()})
            return None
        if op == "open-database":           # space.open_database(name): a database of the space (Task 19)
            self.db.space.open_database(step["name"])
            return None
        if op == "bad-policy":              # a space given an acceptance policy that is no callable
            ObjectSpace(MemoryStorage(), accept_policy=step["value"])
            return None
        answer = self.type_step(op, step, tr, s)
        if answer is not NotImplemented:
            return answer
        answer = self.migration_step(op, step, tr, s)
        if answer is not NotImplemented:
            return answer
        if op == "snapshot-propose":
            snapshot = semantic(self.db.snapshot_at(tr.snapshot_ref))
            return snapshot.propose(step["kind"], step["subject"], step["value"])
        answer = self.report_step(op, step, tr, s)
        if answer is not NotImplemented:
            return answer
        if op == "reserved-root":           # whether the version the database holds now holds the root "name"
            current = self.db.new_transaction()
            try:
                return current._objects.has(step["name"])
            finally:
                current.abort()
        return self.uml_step(op, step, tr, s)

    def uml_step(self, op: str, step: dict, tr, s):
        """The steps of the ER/UML cases of phase 5, Task 16 (tests/fixtures/uml_cases.json), or NotImplemented."""
        if op == "label-where":             # the one cell named for "type" whose "attr" equals "equals", labelled
            prefix = step["type"] + "#"
            found = [name for name in sorted(tr.mutable_names()) if name.startswith(prefix)
                     and getattr(s.get(MutableObject(name)), step["attr"]) == self.value(step["equals"])]
            if len(found) == 1:
                self.labels[step["label"]] = found[0]
            return len(found)
        if op == "linked":                  # the cells linked through each stored end of the record (rc6 linked_cells)
            out = {}
            for name, value in tr.get_mutable(self.labels[step["target"]])._state().items():
                if isinstance(value, MutableObject):
                    out[name] = [self.label_of(value.name)]
                elif hasattr(value, "elements"):
                    out[name] = sorted(self.label_of(e.name) for e in value.elements() if isinstance(e, MutableObject))
            return out
        if op == "update-members":          # every member of the end whose attr is not "unless" updated to "set"
            listed = s.query({"from": ["via", ["cell", self.labels[step["target"]]], step["end"]],
                              "select": [step["attr"]]}, members=True)
            count = 0
            for row, member in zip(listed["rows"], listed["members"]):
                if row[step["attr"]] != step["unless"]:
                    s.update(member, **{step["attr"]: self.value(step["set"])})
                    count += 1
            return count
        if op == "diagnosed-query":         # a query's rows and the [code, severity] of its diagnostics (null: none)
            query = {key: value for key, value in step.items() if key not in ("op", "tx")}
            if query["from"][0] == "via":
                query["from"] = ["via", ["cell", self.labels[query["from"][1]]], *query["from"][2:]]
            answer = s.query(query)
            found = answer.get("diagnostics")
            return {"rows": [self.form(row) for row in answer["rows"]],
                    "diagnostics": None if found is None else [[d["code"], d["severity"]] for d in found]}
        if op == "entity-key":              # a key of the catalog's entity (null when absent)
            return self.deep(s.catalog()["entities"][step["type"]].get(step["key"]))
        if op == "enumeration":             # a key of a catalog enumeration (its code layer with "code")
            table = "code_enumerations" if step.get("code") else "enumerations"
            return self.deep(s.catalog()[table][step["name"]].get(step["key"]))
        if op == "describe-enumeration":    # a key of describe_enumeration
            return self.deep(s.describe_enumeration(step["name"]).get(step["key"]))
        if op == "links":                   # [predecessors, successors] the record stores (rc6 test_semantic_lineage links)
            state = tr.get_mutable(self.labels[step["target"]])._state()
            return [[self.form(h) for h in state.get(key, ())] for key in ("~predecessors", "~successors")]
        if op == "reopen":                  # the file space closed and opened again (every transaction ended)
            self.space.close()
            self.space = ObjectSpace(FileStorage(self.path), modules_mapping=self.mapping)
            self.db = self.space.open_database(self.database)
            self.txs = {}
            return None
        if op == "read-at-date":            # an attribute path of the target read by a session at the date "valid_at"
            ref = self.db.new_transaction()
            try:
                at = ref.snapshot_ref
            finally:
                ref.abort()
            value = semantic(self.db.snapshot_at(at), valid_at=self.value(step["valid_at"])).get(
                self.entity(step["target"]))
            for name in step["path"]:
                value = getattr(value, name)
            return self.form(value)
        if op == "raw-add-atom":            # an engine write: the end's first atom, with_ "with", added to the end
            cell = self.labels[step["target"]]
            record = tr.get_mutable(cell)
            collection = getattr(record, step["end"])
            atom = next(iter(collection.elements()))
            changes = {name: self.value(v) for name, v in step["with"]}
            tr.set_mutable(cell, record.with_(**{step["end"]: collection.add(atom.with_(**changes))}))
            return None
        if op == "raw-elements":            # the elements of the end the record stores: a handle's form, or an
            out = []                        # entry's {"member", "key"} forms
            for e in getattr(tr.get_mutable(self.labels[step["target"]]), step["end"]).elements():
                if isinstance(e, MutableObject):
                    out.append(self.form(e))
                else:
                    out.append({"member": self.form(e.member), "key": self.form(e.key)})
            return sorted(out, key=lambda form: json.dumps(form, sort_keys=True))
        if op == "cell-exists":             # whether the transaction's version holds the labelled cell
            return self.labels[step["target"]] in tr.mutable_names()
        if op == "cells-named":             # how many cells of the transaction's version are named with the prefix
            return sum(1 for name in tr.mutable_names() if name.startswith(step["prefix"]))
        return NotImplemented

    def step(self, step: dict):
        patched = step.get("patched")
        if patched is not None:         # a seed step an earlier writer made, without one check (Task 13)
            with _patched(patched):
                return self._step({k: v for k, v in step.items() if k != "patched"})
        return self._step(step)

    def _step(self, step: dict):
        op = step["op"]
        tr = self.tx(step.get("tx", "main"))
        s = semantic(tr)
        if op == "create":
            handle = s.create(step["type"], **{name: self.value(v) for name, v in step["with"]})
            if "label" in step:
                self.labels[step["label"]] = handle.name
            return self.form(handle)
        if op == "update":
            target = self.versions[step["version"]] if "version" in step else self.entity(step["target"])
            s.update(target, **{name: self.value(v) for name, v in step["with"]})
            return None
        if op in ("link", "unlink"):
            method = s.link if op == "link" else s.unlink
            method(self.entity(step["source"]), step["role"], self.entity(step["target"]))
            return None
        if op == "relate":
            version = s.relate(step["type"], **{name: self.value(v) for name, v in step["with"]})
            if "label" in step:
                self.labels[step["label"]] = version.entity.name
            if "version" in step:
                self.versions[step["version"]] = version
            return self.form(version)
        if op == "unrelate":
            if "version" in step:           # with "with" too, which rc6 refuses for a version (Task 19)
                s.unrelate(self.versions[step["version"]], **{name: self.value(v) for name, v in step.get("with", [])})
            elif "stored" in step:          # the stored record of a labelled cell itself (Task 19 fix round 1)
                s.unrelate(tr.get_mutable(self.labels[step["stored"]]))
            elif "target" in step:
                s.unrelate(self.entity(step["target"]))
            else:
                s.unrelate(step["type"], **{name: self.value(v) for name, v in step["with"]})
            return None
        if op == "supersede":
            atom = self.versions[step["version"]] if "version" in step else self.entity(step["target"])
            version = s.supersede(atom, self.value(step["at"]), **{name: self.value(v) for name, v in step["with"]})
            if "label" in step:
                self.labels[step["label"]] = version.entity.name
            return self.form(version)
        if op == "lineage":
            # each member's entity, start, end and links, in the lineage's order
            return [{"entity": self.form(m["entity"]), "start": self.form(m["start"]), "end": self.form(m["end"]),
                     "predecessors": [self.form(h) for h in m["predecessors"]],
                     "successors": [self.form(h) for h in m["successors"]]}
                    for m in s.lineage(self.entity(step["target"]))]
        if op == "entries":
            # the end's stored elements: [key or "<none>", member] of each entry, sorted
            collection = s.navigate(self.entity(step["target"]), step["end"]).collection
            out = [[self.form(e.key) if e.has_defined_attr("key") else "<none>", self.form(e.member)]
                   for e in ([] if collection is None else collection.elements())]
            return sorted(out, key=lambda pair: json.dumps(pair, sort_keys=True))
        if op == "index-names":
            collection = s.navigate(self.entity(step["target"]), step["end"]).collection
            return None if collection is None else list(collection.index_names())
        if op == "stored":
            # the value the cell's record stores for the attribute, or {"absent": true} (rc6 _own)
            own = tr.get_mutable(self.labels[step["target"]])._own
            if step["attr"] not in own:
                return {"absent": True}
            value = own[step["attr"]]
            if hasattr(value, "__len__") and type(value).__module__.startswith("proto_db."):
                return {"collection": len(value)}       # a stored end's collection: its size (Task 11)
            if step.get("named") and isinstance(value, str):
                return self.text(value)                 # a stored cell name, written '<label>' (Task 15)
            return self.form(value)
        if op == "read":
            version = s.get(self.entity(step["target"]))
            if "each" in step:
                # the forms of the attribute 'each' of every member of the end, sorted (Task 11)
                members = s._operations().attribute(version, step["attr"]) or ()
                return sorted((self.form(getattr(m, step["each"])) for m in members),
                              key=lambda form: json.dumps(form, sort_keys=True))
            answer = self.form(s._operations().attribute(version, step["attr"]))
            if step.get("sorted") and isinstance(answer, dict) and "members" in answer:
                # the members of an unordered end, in label order (a set's order is its hash order: never compared)
                answer["members"].sort(key=lambda member: json.dumps(member, sort_keys=True))
            return answer
        if op == "oid":
            # the oid of the target's current version, kept under the step's label (Task 11)
            self.oids[step["label"]] = s.get(self.entity(step["target"])).oid
            return None
        if op == "bindings":
            # each member of the target's end, in its order: the version its role binds, as [its attr's form,
            # '<label>' when its oid is one an oid step kept, else '#<n>' (the order of first appearance), and with
            # 'count' the number of members of that end of the bound version] (Task 11, version binding)
            seen, out = [], []
            for member in getattr(s.get(self.entity(step["target"])), step["end"]):
                bound = getattr(member, step["role"])
                named = next((f"<{label}>" for label, oid in self.oids.items() if oid == bound.oid), None)
                if named is None:
                    if bound.oid not in seen:
                        seen.append(bound.oid)
                    named = f"#{seen.index(bound.oid)}"
                row = [self.form(getattr(bound, step["attr"])), named]
                if "count" in step:
                    row.append(len(getattr(bound, step["count"])))
                out.append(row)
            return out
        if op == "invoke":
            # an intent invoked through the session (session.invoke) or through a version (getattr(version, intent));
            # "with" holds its arguments by parameter name, the first parameter first (ST's positional argument)
            arguments = {name: self.value(v) for name, v in step.get("with", [])}
            if step.get("via") == "version":
                answer = getattr(s.get(self.entity(step["target"])), step["intent"])(**arguments)
            else:
                answer = s.invoke(self.entity(step["target"]), step["intent"], **arguments)
            if "label" in step:
                self.labels[step["label"]] = answer.entity.name if isinstance(answer, Version) else answer.name
            return self.form(answer)
        if op == "probe":
            # one of the five calls of Task 17 (tests/fixtures/pending_cases.json), its whole answer in the semantic
            # recorder's JSON form, cell names and statement ids written '<label>' or '#<new>'
            # (a query's 'explain' and 'terms' written '<present>': Python's planner output, compared by presence only,
            # as compare_semantic.py compares it; the ref of its version '<ref>')
            import py_rc6_semantic_record
            answer = py_rc6_semantic_record.answer_form(self.probe(step, s))
            if step["call"] == "query" and isinstance(answer, dict):
                answer = {k: "<present>" if k in ("explain", "terms") else v for k, v in answer.items()}
                if isinstance(answer.get("version"), dict):     # its ref names the database's random origin
                    answer["version"] = {k: "<ref>" if k == "ref" else v for k, v in answer["version"].items()}
            return self.deep(answer)
        if op == "describe":
            # the value of 'key' of the constraint named 'constraint' of the type's describe (Task 11)
            rule = next(c for c in s.describe(step["type"])["constraints"] if c["name"] == step["constraint"])
            return rule.get(step["key"])
        if op == "verbalization":
            # the number of the type's verbalization lines that contain 'contains' (Task 11)
            return sum(1 for line in s.verbalization(step["type"]) if step["contains"] in line)
        if op == "cells":
            return len(tr.mutable_names())
        if op == "commit":
            tr.commit()
            return "committed"
        if op == "report":
            tr.set_root_object("report", tr.new_object(done=True))
            return None
        if op == "root":
            tr.set_root_object(step["name"], tr.new_list().extend(
                [MutableObject(self.labels[label]) for label in step["refs"]]))
            return None
        if op in ("query", "snapshot-query"):
            query = {key: value for key, value in step.items() if key not in ("op", "tx", "count", "explain")}
            frm = query["from"]
            if frm[0] == "via":
                query["from"] = ["via", ["cell", self.labels[frm[1]]], *frm[2:]]
            if "where" in query:                # a const's {'date'|'decimal': text} is that value (Task 11)
                query["where"] = self._consts(query["where"])
            if op == "snapshot-query":
                snapshot = semantic(self.db.snapshot_at(tr.snapshot_ref))
                snapshot.describe("ew.Shop")
                rows = snapshot.query(query)["rows"]
                s.describe("ew.Shop")
            else:
                rows = s.query(query)["rows"]
            if step.get("count"):
                # the number of rows only: which rows a limit without an order keeps is not defined
                return {"count": len(rows)}
            if step.get("explain"):
                # with the number of terms the plan answers through an index, and the indexes it reads
                explain = s.query(query)["explain"]
                return {"rows": [self.form(row) for row in rows], "indexed": len(explain["indexed"]),
                        "indexes": sorted(_indexes_used(explain))}
            return {"rows": [self.form(row) for row in rows]}
        if op == "install":
            tr.install_module(step["module"])
            return None
        if op == "other-writer-install":    # another process installs "module" over the file space (Task 19)
            self.other_writer_install(step["module"])
            return None
        if op == "arm-chain":               # each import of ew_chain_<k> has another process install ew_chain_<k+1>
            import ew_chain
            ew_chain.arm(None if step.get("off") else
                         (lambda k: self.other_writer_install(f"ew_chain_{k + 1}")))
            return None
        if op == "installed":
            return sorted(tr.installed_modules())
        if op == "element":
            entity = s.catalog()["entities"][step["type"]]
            element = next(e for e in entity.get("attributes", []) + entity.get("roles", []) if e["name"] == step["name"])
            return element.get(step["key"])
        if op == "pick-atom":               # the atom of the end whose attribute equals the value, kept as "version"
            found = [atom for atom in getattr(s.get(self.entity(step["target"])), step["end"]) or ()
                     if "attr" not in step or getattr(atom, step["attr"]) == self.value(step["equals"])]
            if "attr" not in step:          # without "attr": the first atom the end yields (Task 16)
                found = found[:1]
            self.versions[step["version"]] = found[0]
            return len(found)
        if op in ("module-record", "field-record"):
            # [the marker the stored catalog record holds (null: none), its features] (rc6
            # test_an_install_of_this_revision_marks_its_module_and_no_field; Task 15)
            from proto_db.catalog.atoms import SEMANTIC_CATALOG_ROOT
            stored = tr.get_root_object(SEMANTIC_CATALOG_ROOT)
            if op == "module-record":
                record, marker = stored.modules.get_at(step["module"]), "value_types_enforced"
            else:
                entity = stored.entities.get_at(step["type"])
                record = next(a for a in entity.attributes if type(a).__name__ == "Attribute" and a.name == step["name"])
                marker = "value_type_enforced"
            return [getattr(record, marker, None), sorted(record._record_features())]
        if op == "entity-retired":          # [the catalog's retired flag of the type, whether list_entities lists it]
            return [s.catalog()["entities"][step["type"]].get("retired", False),
                    step["type"] in [e["type_name"] for e in s.list_entities()]]
        if op == "constraint":              # [its effective level, whether it states a level] (Task 15)
            from proto_db.semantic import rules
            found = next(c for c in s.catalog()["entities"][step["type"]]["constraints"] if c["name"] == step["name"])
            return [rules.effective_level(found), "level" in found]
        if op == "engine-with":
            # An engine write (rc6's tests write a record's undeclared state so): tr.set_mutable(cell,
            # tr.get_mutable(cell).with_(...)), a {"list": [labels]} value a new List of those handles.
            changes = {}
            for name, spec in step["with"]:
                if isinstance(spec, dict) and "list" in spec:
                    value = List(context=tr)
                    for label in spec["list"]:
                        value = value.append_last(MutableObject(self.labels[label]))
                    changes[name] = value
                else:
                    changes[name] = self.value(spec)
            cell = self.labels[step["target"]]
            tr.set_mutable(cell, tr.get_mutable(cell).with_(**changes))
            return None
        answer = self.statement_step(op, step, tr, s)
        if answer is not NotImplemented:
            return answer
        if op == "units":
            log = tr._read_log
            return sorted((self.unit_form(unit) for unit in log.preconditions()),
                          key=lambda u: json.dumps(u, sort_keys=True))
        raise ValueError(f"unknown step {op!r}")

    def run(self, steps: list) -> list:
        outcomes = []
        for step in steps:
            try:
                outcomes.append({"answer": self.step(step)})
            except ProtoDBError as error:
                outcome = {"refusal": {"class": type(error).__name__, "text": self.text(str(error))}}
                for label in step.get("alike", ()):     # labels the text may name either of (which is first is
                    outcome["refusal"]["text"] = outcome["refusal"]["text"].replace(     # the order of uuids)
                        f"<{label}>", "<" + "|".join(step["alike"]) + ">")
                if isinstance(error, ProtoConflictError):
                    outcome["unit"] = None if error.unit is None else self.unit_form(error.unit)
                if isinstance(error, ProtoConstraintError):
                    outcome["constraint"] = {"constraint": error.constraint, "meaning": error.meaning,
                                             "entity": None if error.entity is None else self.text(error.entity),
                                             "values": sorted(error.values)}
                    if step.get("forms"):
                        # the values the error carries, by their forms (a step that asks for them)
                        # (a cell name a value holds written '<label>', Task 16)
                        outcome["constraint"]["forms"] = {name: self.text(v) if isinstance(v, str) else self.form(v)
                                                          for name, v in error.values.items()}
                outcomes.append(outcome)
        return outcomes


class _Interrupted(Exception):
    """What a backfill step's on_batch raises to stop it (rc6 test_semantic_backfill.py Interrupted)."""


def _indexes_used(explain) -> set:
    """The names of the indexes a plan in ``explain`` reads (rc6 tests/unit/test_semantic_relations.py _indexes_used)."""
    found, stack = set(), [explain]
    while stack:
        node = stack.pop()
        if isinstance(node, dict):
            if isinstance(node.get("index"), dict):
                found.add(node["index"]["index"])
            stack.extend(node.values())
        elif isinstance(node, list):
            stack.extend(node)
    return found


def _patched(name: str):
    """The check an earlier writer did not make (Task 13): 'qualifiers', check_statement of a statement without its
    qualifiers (rc6 test_semantic_statement_kinds.py stored_qualified); 'concept_names', no concept-name check of an
    install (rc6 test_semantic_concept_names.py test_a_database_that_already_holds_the_clash_still_opens_and_installs);
    Task 12: 'required_missing', no required-field check of a write, and 'verified_reads', no catalog check of a
    verified query's reads."""
    from proto_db.semantic import migrations, statements
    if name == "qualifiers":
        original = statements.check_statement
        return mock.patch.object(statements, "check_statement", lambda model, item, **kw: original(
            model, {k: v for k, v in item.items() if k != "qualifiers"}, **kw))
    if name == "concept_names":
        return mock.patch.object(migrations, "concept_names", lambda *args: None)
    if name == "required_missing":      # rc6 test_a_required_field_judges_what_the_write_does_not_stored_data (Task 12)
        from proto_db.semantic.entities import Operations
        return mock.patch.object(Operations, "_required_missing", lambda self, *args, **kwargs: [])
    if name == "verified_reads":        # rc6 test_a_verified_query_that_can_never_hold_... [accepted] (Task 12)
        return mock.patch.object(statements, "check_verified_reads", lambda session, value: None)
    if name == "value_type":            # rc6 written_by_an_earlier_writer: a value stored as given (Task 15)
        from proto_db.semantic import entities
        return mock.patch.object(entities, "check_value_type", lambda model, type_name, element, value, *args: value)
    if name == "data_extension_unmarked":   # rc6 accepted_by_an_earlier_writer: no value_types_enforced (Task 15)
        from proto_db.semantic import session
        return mock.patch.object(session._statements, "mark_data_extension", lambda value: value)
    if name == "key_token":             # rc6 test_an_end_the_commit_did_not_change_is_not_recounted (Task 16): a
        from proto_db.errors import ProtoValidationError     # call of key_token refuses the step (the test's mock
        from proto_db.semantic import constraints            # raises AssertionError, which no outcome can carry)
        return mock.patch.object(constraints, "key_token", side_effect=ProtoValidationError("recounted"))
    raise ValueError(f"no such patch: {name}")


def _work_dir(prefix: str) -> str:
    """A new directory for a file space rc6 writes (Task 16): under $WORK/scratch when WORK is set, else under
    tests/interop/out; never removed (the run's cleanup is the maintainer's)."""
    import tempfile
    work = os.environ.get("WORK")
    base = os.path.join(work, "scratch") if work else os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
    os.makedirs(base, exist_ok=True)
    return tempfile.mkdtemp(prefix=prefix + ".", dir=base)


def _put_at(model, path, value):
    """Put value at path in the model (a list of keys; {"name": n} picks the element of a list named n)."""
    node = model
    for part in path[:-1]:
        node = next(e for e in node if e.get("name") == part["name"]) if isinstance(part, dict) else node[part]
    node[path[-1]] = value


def _seeded(case: dict) -> Case:
    """The case's runner after its 'seed_steps' ran (their outcomes are the seed's, never compared)."""
    runner = Case(case["name"], case.get("module", "ew_base"), case.get("database", "ew"),
                  case.get("source"), case.get("earlier"), case.get("policy"), erp=case.get("erp", False),
                  file=case.get("file", False))
    for outcome in runner.run(case.get("seed_steps", ())):
        if "refusal" in outcome:
            raise SystemExit(f"the seed of {case['name']} was refused: {outcome}")
    return runner


def run(cases_path: str, group: str) -> int:
    with open(cases_path, encoding="utf-8") as handle:
        cases = json.load(handle)["cases"]
    for case in cases:
        if case["group"] != group:
            continue
        outcomes = _seeded(case).run(case["steps"])
        print(json.dumps({"name": case["name"], "outcomes": outcomes}, sort_keys=True, ensure_ascii=False))
    return 0


def seed(cases_path: str, name: str, directory: str) -> int:
    """Write, in a file space at directory, the database the case 'name' starts from: what an earlier writer left
    (its 'earlier' installs), for protoBaseST to open and run the case's steps over (Task 11)."""
    with open(cases_path, encoding="utf-8") as handle:
        case = next(c for c in json.load(handle)["cases"] if c["name"] == name)
    if case.get("erp"):                 # Task 16: rc6's erp_db, the space erp_experiment.build writes
        from docs.kit.semantic import erp_experiment
        erp_experiment.build(directory)
        return 0
    if "seed_steps" in case:            # Task 13: what an earlier writer wrote with one check off
        runner = Case(case["name"], case.get("module", "ew_base"), case.get("database", "ew"), case.get("source"),
                      case.get("earlier"), storage=FileStorage(directory))
        for outcome in runner.run(case["seed_steps"]):
            if "refusal" in outcome:
                raise SystemExit(f"the seed of {name} was refused: {outcome}")
        runner.space.close()
        return 0
    space, _ = _built(FileStorage(directory), case.get("module", "ew_base"), case.get("database", "ew"),
                      case.get("source"), case.get("earlier"))
    space.close()
    return 0


if __name__ == "__main__":
    if len(sys.argv) == 4 and sys.argv[1] == "run":
        sys.exit(run(sys.argv[2], sys.argv[3]))
    if len(sys.argv) == 5 and sys.argv[1] == "seed":
        sys.exit(seed(sys.argv[2], sys.argv[3], sys.argv[4]))
    if len(sys.argv) in (3, 4) and sys.argv[1] == "probe":     # the probes of semantic_rows_probed.st (Task 11)
        import py_rc6_task11_probes
        sys.exit(py_rc6_task11_probes.main(*sys.argv[2:]))
    print(__doc__, file=sys.stderr)
    sys.exit(2)
