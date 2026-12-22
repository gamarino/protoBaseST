"""proto_db v2.0.0rc6's resolution over one space of the rc6 corpus (plan phase 2, Task 7;
tests/interop/rc6_corpus_resolution.sh).

Usage:
    python py_rc6_resolution.py SPACE MAPPING_JSON MODULES_TSV OUT

Run with the rc6 venv's Python and without -I, PYTHONPATH holding the archive root (PYTHONPATH_RC6 of
env_rc6.sh) and its examples/tutorial directory, where the erp_* modules are importable by their names, as the
corpus runs them (plan Task 11: they have Smalltalk versions). MAPPING_JSON is the modules_mapping the space's
writer passed (corpus.json's "mapping", as JSON text). MODULES_TSV is rc6_corpus_modules.tsv: the modules the corpus lists, each either with a
Smalltalk version (``smalltalk <file>``) or without one (``none <reason>``).

The process holds exactly the modules protoBaseST's image holds, so that both sides answer the same questions:

- ``base`` is proto_db's own (proto_db.modules.base);
- the erp_* modules of examples/tutorial (Task 11), each a 'smalltalk' row of the TSV;
- the acme_* modules of docs/kit/semantic (Task 12), each a 'smalltalk' row of the TSV, imported by the dotted
  path the space's mapping gives (docs.kit.semantic.<name>, under the archive root);
- ``conformance.base`` and ``conformance.sales`` (the registry vector's modules) are imported from a copy of
  tests/conformance/registry_fixture.py at the tag (py_rc6_resolution_vectors.CONFORMANCE_FIXTURE, which
  tests/conformance/fetch_resolution_vectors.sh checks against the tag), written into a fresh directory;
- every module that is ``none`` in the TSV cannot be imported: an import finder refuses its import path (the
  space's mapping, else the name itself) with ModuleNotFoundError, so Snapshot.registry raises
  ProtoNotSupportedError "Database '<db>' lists modules this process cannot load: Module '<m>' cannot be
  imported from '<path>': ...", as for any module the process lacks (transactions.py:1250-1263).

A listed module the TSV does not name fails the script (exit 1): the TSV must name every module of the corpus.

It writes OUT, a JSON object::

    {"databases": {db: {
        "list": [module names, base first],
        "registry": {"key": [...]} or null or {"error", "text"},
        "objects": {oid hex: {
            "linearization": [{"oid": hex} or {"name": registry name}...] or {"error", "text"},
            "names": {name: {"position", "kind", "value", "module", "registry_name"} or {"error", "text"}}}}}}}

and, since phase 3 Task 12a, ``"entity_reader"`` (null when the version's semantic session reads its catalog, else
the refusal) and ``"entities": {cell name: {"linearization", "names"}}``: the record of every mutable
cell that is an instance of a semantic class (a code type's class, or the record class rc6 builds from the catalog
for a data type, D110), resolved with its implicit parents (resolution.py _parents_of: its type name after its
persisted parents; a data type's, its type name and then its supertypes), over the same names as an object;

for the newest version of each database, read through a snapshot only, every resolution inside ``with
snapshot:`` (the snapshot is the reader: resolution.registry_of builds the registry from the version's list at the
first lookup that needs it, decision P2-2's point of refusal). The objects are the atoms with persisted parents
(a ``_parents`` field) reachable from the version's roots and mutables, through attributes, persisted parents and
collection contents (proto_db.tools.notation's content walk), each atom visited once by pointer; keyed by oid in
hex. The names of an object: its own attributes, those of every atom among its persisted parents (transitively),
every definition name of every chain of the database's registry (when it builds), and ``zz_missing``.

A name is answered as ``resolution.resolve`` answers it: ``position`` 0 (own attribute), ``k`` (object node ``k``
of the linearization) or ``[k, j]`` (extension ``j`` of the chain of the registry name at ``k``), null for a miss;
``kind`` ``own``, ``data``, ``method`` or ``miss``; ``value`` the PBNotation description
(proto_db.tools.notation.describe) of an own attribute or a data default, null otherwise; ``module`` and
``registry_name`` the extension found. A descriptor hit (Task 9d) is recorded as resolution.resolve finds it
(resolution.py _walk, :424-448): a Field that states no default answers UNDECLARED and is passed over, the walk
going on to an older declaration's default, and when nothing after it answers, the hit is the first Field passed
over with the value None. ``{"kind": "descriptor", "descriptor": its class name, "position", "module",
"registry_name"}``, plus ``"value"``, the described value resolution.resolve answers, for a Field and for the
three ends (Relation, Role, RelationTo: None) and, since phase 3 Task 12b (decision P3-20, which ends P2-15), for a
Computed and an Aggregate: the value resolution.resolve answers, the expression evaluated for the object inside
``with snapshot:`` (its cells read through the snapshot); an evaluation that raises makes the answer the error. A
Computed defined in Python (a callable, catalogued with languages ["python"]) has ``"python": true`` instead of a
value: it is not evaluated, since protoBaseST refuses to evaluate it whatever it answers (decision P3-4). The walk that finds the hit is this script's ``walk``, the same as _walk
without evaluation, and resolve's position is checked against it. An intent is a method hit (kind ``method``). Since Task 11 the corpus
databases of the erp_* modules declare descriptors, so this branch runs over the corpus too (before, only
rc6_corpus_resolution.sh's synthetic check ran it), and errors are ``{"error": class, "text": str}``, ``class`` the first of
ProtoValidationError, ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError the raised class derives from.
Only a ProtoDBError is recorded: any other exception (a TypeError an evaluation raises outside proto_db's own
refusals, for one) stops the script with its traceback, so the corpus run fails where rc6 itself fails rather
than recording a failure protoBaseST could not be compared with (finding 12b #4; no corpus space raises one).
"""
from __future__ import annotations

import importlib.abc
import json
import os
import sys
import tempfile

sys.dont_write_bytecode = True

from proto_db import FileStorage, ObjectSpace, resolution  # noqa: E402
from proto_db import registry as _registry  # noqa: E402
from proto_db.core.atom import _ABSENT, Atom  # noqa: E402
from proto_db.errors import (ProtoCorruptionError, ProtoDBError, ProtoNotSupportedError,  # noqa: E402
                             ProtoUserError, ProtoValidationError)
from proto_db.semantic import semantic  # noqa: E402
from proto_db.tools import notation  # noqa: E402

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from py_rc6_resolution_vectors import CONFORMANCE, CONFORMANCE_FIXTURE, CONFORMANCE_MODULE  # noqa: E402

ERROR_CLASSES = (ProtoValidationError, ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError)
MISSING = "zz_missing"


def read_modules(path: str) -> dict:
    """name -> ("smalltalk", file) or ("none", reason), from rc6_corpus_modules.tsv."""
    modules = {}
    with open(path, encoding="utf-8") as f:
        for line in f:
            if not line.strip() or line.startswith("#"):
                continue
            name, _, status = line.rstrip("\n").partition("\t")
            kind, _, detail = status.partition(" ")
            if kind not in ("smalltalk", "none") or not detail or name in modules:
                raise SystemExit(f"py_rc6_resolution: {path}: a malformed line {line!r}")
            modules[name] = (kind, detail)
    return modules


class Refuse(importlib.abc.MetaPathFinder):
    """Refuses the import paths of the modules this process must lack (``none`` in the TSV)."""

    def __init__(self, paths: dict):
        self.paths = paths              # import path -> registry module name

    def find_spec(self, fullname, path=None, target=None):
        name = self.paths.get(fullname)
        if name is not None:
            raise ModuleNotFoundError(
                f"No module named {fullname!r} (registry module {name!r} has no Smalltalk version: "
                "rc6_corpus_modules.tsv)", name=fullname)
        return None


def error_of(error: BaseException) -> dict:
    for cls in ERROR_CLASSES:
        if isinstance(error, cls):
            return {"error": cls.__name__, "text": str(error)}
    return {"error": type(error).__name__, "text": str(error)}


def node_of(node) -> dict:
    return {"name": node} if type(node) is str else {"oid": node.oid.hex}


def persisted_parents(atom) -> tuple:
    found = atom._probe("_parents")
    return () if found is _ABSENT else tuple(found)


def parented_atoms(snapshot) -> dict:
    """oid hex -> atom: every atom with persisted parents reachable from the roots and mutables."""
    found, seen = {}, set()
    stack = [snapshot.get_root_object(n) for n in reversed(snapshot.root_names)]
    stack += [snapshot.get_mutable(n) for n in reversed(snapshot.mutable_names)]
    while stack:
        value = stack.pop()
        if isinstance(value, Atom):
            ptr = value.atom_pointer
            key = (ptr.segment, ptr.offset)
            if key in seen:
                continue
            seen.add(key)
            if value._probe("_parents") is not _ABSENT:
                oid = value.oid.hex
                if oid in found and found[oid].atom_pointer != ptr:
                    raise SystemExit(f"py_rc6_resolution: two records of the oid {oid} are reachable")
                found[oid] = value
        _, children = notation._shape(value)
        stack.extend(child for child, _, _ in reversed(children))
    return found


def own_names(atom) -> set:
    """The own attribute names of ``atom`` and of every atom among its persisted parents, transitively."""
    names, seen, stack = set(), set(), [atom]
    while stack:
        node = stack.pop()
        if type(node) is str or not isinstance(node, Atom):
            continue
        ptr = node.atom_pointer
        key = (ptr.segment, ptr.offset) if ptr is not None else id(node)
        if key in seen:
            continue
        seen.add(key)
        names.update(node._state().keys())
        stack.extend(persisted_parents(node))
    return names


def definition_names(registry) -> set:
    names = set()
    if registry is not None:
        for extension in registry.extensions:
            names.update(extension.definitions.keys())
    return names


EVALUATED = ("Computed", "Aggregate")


def walk(obj, name):
    """(position, kind, definition, extension) of the definition of ``name`` past ``obj``'s own attributes that
    resolution._walk answers with, unbound and unevaluated, or None for a miss; raises as resolution raises (the
    linearization, the registry). A descriptor that answers UNDECLARED for ``obj`` (a Field without a default) is
    passed over; when nothing after it answers, the first one passed over is the answer. A Computed or an
    Aggregate answers where it is met, never evaluated."""
    lin = resolution.linearize(obj)
    registry = resolution.registry_of(obj) if any(type(node) is str for node in lin[1:]) else None
    passed = None
    for k, node in enumerate(lin[1:], 1):
        if type(node) is str:
            for j, extension in enumerate(resolution._chain(node, registry)):
                definition = extension.definitions.get(name)
                if definition is None:
                    continue
                if definition[0] == _registry.DESCRIPTOR and type(definition[1]).__name__ not in EVALUATED \
                        and definition[1].value(obj) is resolution.UNDECLARED:
                    passed = passed or ([k, j], definition[0], definition[1], extension)
                    continue
                return [k, j], definition[0], definition[1], extension
            continue
        found = resolution._probe_node(node, name)
        if found is not _ABSENT:
            return k, "own", found, None
    return passed


def answer(obj, name) -> dict:
    try:
        own = resolution._probe_node(obj, name)
        if own is not _ABSENT:
            value, position = resolution.resolve(obj, name)
            assert position == 0, (name, position)
            return {"position": 0, "kind": "own", "value": notation.describe(value), "module": None,
                    "registry_name": None}
        first = walk(obj, name)
        if first is not None and first[1] == _registry.DESCRIPTOR:
            position, _, descriptor, extension = first
            kind = type(descriptor).__name__
            out = {"position": position, "kind": "descriptor", "descriptor": kind, "module": extension.module,
                   "registry_name": extension.registry_name}
            if getattr(descriptor, "function", None) is not None:
                out["python"] = True    # not evaluated: protoBaseST refuses it whatever it answers (P3-4)
                return out
            value, found = resolution.resolve(obj, name)
            assert list(found) == position, (name, found, position)
            out["value"] = notation.describe(value)
            return out
        value, position = resolution.resolve(obj, name)
    except ProtoDBError as e:
        return error_of(e)
    if position is None:
        assert first is None, (name, first)
        return {"position": None, "kind": "miss", "value": None, "module": None, "registry_name": None}
    expected, kind, _, extension = first
    assert list(position) == expected if type(position) is tuple else position == expected, (name, position, first)
    if type(position) is int:
        return {"position": position, "kind": "own", "value": notation.describe(value), "module": None,
                "registry_name": None}
    return {"position": list(position), "kind": kind,
            "value": notation.describe(value) if kind == _registry.DATA else None,
            "module": extension.module, "registry_name": extension.registry_name}


def database(snapshot, out: dict) -> None:
    out["list"] = list(_registry.listed_modules(snapshot._root.objects))
    try:
        registry = snapshot.registry
        out["registry"] = None if registry is None else {"key": list(registry.key)}
    except ProtoDBError as e:
        registry = None
        out["registry"] = error_of(e)
    objects = out["objects"] = {}
    with snapshot:
        for oid, obj in sorted(parented_atoms(snapshot).items()):
            entry = objects[oid] = {}
            try:
                entry["linearization"] = [node_of(node) for node in resolution.linearize(obj)]
            except ProtoDBError as e:
                entry["linearization"] = error_of(e)
            names = own_names(obj) | definition_names(registry) | {MISSING}
            entry["names"] = {name: answer(obj, name) for name in sorted(names)}
        # Whether the version's semantic session reads its catalog (session.py _verified): null, or the refusal.
        try:
            semantic(snapshot)._verified()
            out["entity_reader"] = None
        except ProtoDBError as e:
            out["entity_reader"] = error_of(e)
        entities = out["entities"] = {}
        for cell in sorted(snapshot.mutable_names):
            record = snapshot.get_mutable(cell)
            if not isinstance(record, Atom) or getattr(type(record), "_implicit_parent", None) is None:
                continue
            entry = entities[cell] = {}
            try:
                entry["linearization"] = [node_of(node) for node in resolution.linearize(record)]
            except ProtoDBError as e:
                entry["linearization"] = error_of(e)
            names = own_names(record) | definition_names(registry) | {MISSING}
            entry["names"] = {name: answer(record, name) for name in sorted(names)}


def main(space_dir: str, mapping_text: str, tsv: str, out: str) -> int:
    modules = read_modules(tsv)
    mapping = dict(json.loads(mapping_text))
    for name in CONFORMANCE:
        mapping.setdefault(name, CONFORMANCE_MODULE)
    refused = {mapping.get(name, name): name for name, (kind, _) in modules.items() if kind == "none"}
    sys.meta_path.insert(0, Refuse(refused))
    found = {}
    space = None
    # The fixture's directory is removed in every case: everything that may fail runs inside the try.
    fixture = tempfile.mkdtemp(prefix="rc6res-")
    try:
        with open(os.path.join(fixture, CONFORMANCE_MODULE + ".py"), "w", encoding="utf-8") as f:
            f.write(CONFORMANCE_FIXTURE)
        sys.path.insert(0, fixture)
        space = ObjectSpace(FileStorage(space_dir), modules_mapping=mapping)
        for name in space.list_databases():
            db = space.open_database(name)
            snapshot = db.snapshot_at(db.history()[0])
            unknown = [m for m in _registry.listed_modules(snapshot._root.objects) if m not in modules]
            if unknown:
                print(f"py_rc6_resolution: database {name!r} lists {unknown}, which rc6_corpus_modules.tsv does not name")
                return 1
            database(snapshot, found.setdefault(name, {}))
    finally:
        if space is not None:
            space.close()
        for leftover in os.listdir(fixture):
            os.unlink(os.path.join(fixture, leftover))
        os.rmdir(fixture)
    with open(out, "w", encoding="utf-8") as f:
        json.dump({"databases": found}, f, indent=1, sort_keys=True)
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 5:
        raise SystemExit(__doc__)
    sys.exit(main(*sys.argv[1:]))
