"""proto_db v2.0.0rc6's answers to resolution questions: the resolution vectors of phase 2.

Usage: python py_rc6_resolution_vectors.py OUTDIR    (the rc6 venv: PY_RC6, PYTHONPATH_RC6)

Writes OUTDIR/cases.json, a JSON list of cases, and nothing else (tests/conformance/fetch_resolution_vectors.sh
writes the SHA-256 beside it). No vector of the tag covers resolution (its manifest has no resolution section),
so these answers are recorded from Python itself: rc6's ``resolution.linearize``, ``resolution.resolve``, the
item form ``o[name]`` and the ``_super`` walk, over objects built in memory with ``DBObject(parents=...)``, over
hand-built records where the API cannot build the shape (two records of one oid, a parent cycle, an opaque atom,
legacy fields), and over registries ``Registry.build`` builds from modules this script declares with
``proto_db.registry.module``. The sources are:

- one case (or a few variants, ids ``<source>#<n>``) per rc6 test function that
  tests/unit/registry_checklist.tsv defers to Task 3, 4 or 5 and whose subject is a linearization, a lookup or a
  super position; the modules mirror the test's fixture modules (tests/unit/registry_modules/*.py at the tag):
  the same module names, dependencies, registry names, parents and data defaults, and every method with its
  name and a body that returns a marker string (a method is recorded by its position and module only);
- the two vector spaces of the rc6 conformance manifest, read from tests/conformance/rc6/vectors/ (a copy):
  ``parents_database`` (the roots ``order``, ``named`` and ``base`` without a registry, then again with the
  conformance modules passed explicitly) and ``registry_database`` (the catalog objects, with the registry the
  database's own list builds). The conformance modules are tests/conformance/registry_fixture.py at the tag,
  copied verbatim below (CONFORMANCE_FIXTURE; fetch_resolution_vectors.sh compares the copy with the tag).

A case is::

    {"id": str, "source": "<rc6 test file>::<function>" or "parents_database" / "registry_database",
     "objects": [{"name": str, "attrs": [[name, value]...], "parents": [parent...],
                  optional "stored": true, "type": str, "same_oid_as": str, "path": [...]}],
     "modules": [{"name", "depends": [...], "extensions": [{"registry_name", "parents": [...],
                  "definitions": [[name, "data", value] or [name, "method"]]}]}] or null,
     "list": [module names] or null,
     "expect": {"linearization": [node...]} or {"error": class, "text": str},
     "lookups": [{"object", "name", "position", "kind", "value", "module", "registry_name"}
                 or {"object", "name", "error", "text"}],
     "super": [{"object", "registry_name", "module", "name", "position", "kind", "value", "found_module",
                "found_registry_name"}]}

The conventions:

- **Nodes.** A parent and a linearization node is either a registry name (a JSON string) or an object of the
  case, written ``{"object": "<name>"}``; the two never mix up, whatever the names.
- **Values** are in ``PBNotation``'s JSON form (``proto_db.tools.notation.describe``: ``{"str": "a"}``,
  ``{"int": "7"}``, ``{"decimal": "0.21"}``, ``{"nil": null}``...). Attributes are listed in name order.
- **Objects** are listed parents first (but for a cycle). ``stored``: the object is a record read through a
  storage (the case's objects that need records are all stored: a parent is then a reference); ``type``: its
  type name when it is not ``proto_db.core.dbobject.DBObject`` (an opaque atom); ``same_oid_as``: its oid is
  that object's (another record of one oid, R159). In a vector-space case ``path`` says where the object is:
  ``[root]``, ``[root, i, j...]`` (parent ``i`` of the root, then parent ``j`` of that...), or
  ``["__catalog", registry name]`` (a catalog object, ``catalog_object``).
- **expect** is about the case's subject, its last object: its linearization (computed under the case's
  registry: the subject itself first), or the error computing it raises.
- **Lookups** are ``o[name]`` with the case's registry current (``proto_db.registry.using``), their position
  ``resolution.resolve``'s, checked to agree. ``position`` is ``0`` (own attribute), ``k`` (object node ``k``
  of the linearization), ``[k, j]`` (extension ``j`` of the chain of the registry name at ``k``), or ``null``
  (a miss). ``kind`` is ``own`` for an attribute of the object or of an object node, ``data`` or ``method``
  for a registry definition, ``miss``; ``value`` is null for a method and a miss; ``module`` and
  ``registry_name`` name the extension found (null otherwise).
- **Super** records the walk ``_super()`` makes from the extension of ``registry_name`` declared by
  ``module`` (``resolution.py``: from ``(k, E.position + 1)``, ``k`` the index of that name in the object's
  linearization), for ``name``, with ``position``, ``kind`` and ``value`` as a lookup's. When the extension has a
  method, the walk is checked against ``resolution.super_proxy`` called with that method's code object.
  ``found_module`` and ``found_registry_name`` name the extension the walk reached (null for an own hit and a
  miss); ``registry_name`` and ``module`` stay those of the running extension.
- **Errors** are ``{"error": class, "text": str}``: ``class`` is the first of ProtoValidationError,
  ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError the raised class derives from (a
  ProtoAttributeNameError is a ProtoValidationError). Ruling R1 of phase 2's pre-flight: a text naming
  objects by oid (C3 and cycle errors describe a node as ``<type name> <oid>``, ``resolution.py:875-878``) is
  recorded with each oid replaced by the placeholder ``{o:<object name>}`` (``{o:left}``), so that protoBaseST
  substitutes its own oids; no oid is left in any text (checked).

The output is deterministic: two runs write the same bytes (oids, which are random, never appear).
"""
from __future__ import annotations

import json
import os
import re
import shutil
import sys
import tempfile
import types
import uuid

sys.dont_write_bytecode = True

from proto_db import FileStorage, ObjectSpace, resolution  # noqa: E402
from proto_db.core import codec  # noqa: E402
from proto_db.core.atom import Atom, AtomPointer, type_tag  # noqa: E402
from proto_db.core.dbobject import DBObject  # noqa: E402
from proto_db.errors import ProtoDBError  # noqa: E402
from proto_db.registry import _DECLARATIONS, BASE, Registry, using  # noqa: E402
from proto_db.tools.notation import describe  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
VECTORS = os.path.join(REPO, "tests", "conformance", "rc6", "vectors")
DBOBJECT = DBObject.__type_name__
ERROR_CLASSES = ("ProtoValidationError", "ProtoCorruptionError", "ProtoNotSupportedError", "ProtoUserError")
UUID_TEXT = re.compile(r"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}")

#: tests/conformance/registry_fixture.py at v2.0.0rc6, verbatim (the modules of the registry vector).
CONFORMANCE_FIXTURE = '''"""The registry modules the ``registry`` conformance vector installs (``generate.py``).

``conformance.sales`` depends on ``conformance.base``; both are mapped to this Python module
(:data:`MAPPING`).  Installing ``conformance.sales`` writes the module list, the catalog and a
catalog object for each of the registry names below.
"""
from proto_db.registry import module

#: Registry module name -> the import path of the Python module that declares it.
MAPPING = {"conformance.base": __name__, "conformance.sales": __name__}

base = module("conformance.base")
sales = module("conformance.sales", depends=("conformance.base",))


@base.extends("acme.Partner")
class Partner:
    kind = "partner"


@sales.extends("acme.sales.Order", parents=("acme.Partner",))
class Order:
    status = "draft"
'''
CONFORMANCE_MODULE = "rc6resvec_registry_fixture"

M = "method"


def data(value):
    return ("data", value)


#: The fixture modules of the rc6 tests, as declarations: name -> (depends, extensions); an extension is
#: (registry name, parents, [(definition name, data(value) or M)]). Each mirrors the file of the same name
#: in tests/unit/registry_modules/ at the tag (or, for reg9_files, test_base_module.py's _FILES), methods
#: reduced to their names.
LIBRARY = {
    # registry_modules/reg6_base.py, reg6_mid.py, reg6_top.py
    "reg6_base": ((), [
        ("reg6.Thread", (), [("channel", data("thread")), ("win", M)]),
        ("reg6.Opp", ("reg6.Thread",), [("stage", data("base-default")), ("level", data("base")), ("win", M),
                                        ("title", M), ("describe", M)]),
    ]),
    "reg6_mid": (("reg6_base",), [
        ("reg6.Opp", (), [("stage", data("mid-default")), ("win", M), ("title", M), ("promote", M), ("me", M)]),
    ]),
    "reg6_top": (("reg6_mid",), [
        ("reg6.Opp", (), [("level", data("top")), ("win", M), ("super_stage", M), ("super_items", M),
                          ("from_closure", M), ("from_genexpr", M), ("generator_method", M), ("on_other", M),
                          ("store_super", M), ("async_win", M)]),
    ]),
    # registry_modules/regtb_*.py, Regtb_upper.py, aaa_regtb.py
    "regtb_alpha": ((), [
        ("regtb.Item", ("regtb.FromAlpha",), [("tag", data("alpha")), ("who", M)]),
        ("regtb.FromAlpha", (), [("alpha_only", data(True))]),
    ]),
    "regtb_omega": ((), [
        ("regtb.Item", ("regtb.FromOmega",), [("tag", data("omega")), ("who", M)]),
        ("regtb.FromOmega", (), [("omega_only", data(True))]),
    ]),
    "regtb_zeta": ((), [("regtb.Item", (), [("tag", data("zeta")), ("who", M)])]),
    "regtb_first": (("regtb_zeta",), [("regtb.Item", (), [("tag", data("first")), ("who", M)])]),
    "Regtb_upper": ((), [("regtb.Item", (), [("tag", data("upper")), ("who", M)])]),
    "aaa_regtb": ((), [("regtb.Item", (), [("tag", data("aaa")), ("who", M)])]),
    # registry_modules/reg_base.py, reg_contacts.py, reg_notes.py, reg_crm.py
    "reg_base": ((), [
        ("reg.Partner", (), [("kind", data("partner")), ("tags", data(["a", ["b"]])),
                             ("settings", data({"lang": "en"})), ("label", M)]),
        ("mail.Thread", (), [("post", M)]),
    ]),
    "reg_contacts": (("reg_base",), [
        ("reg.Partner", ("mail.Thread",), [("label", M)]),
        ("reg.Contact", ("reg.Partner",), [("kind", data("contact"))]),
    ]),
    "reg_notes": (("reg_base",), [("reg.Partner", ("mail.Activity", "mail.Thread"), [("note", data(None))])]),
    "reg_crm": (("reg_base", "reg_contacts"), [("reg.Partner", (), [("stage", data("new")), ("label", M)])]),
    # test_base_module.py, _FILES
    "reg9_files": ((), [
        ("reg9.Thing", ("reg9.Named",), [("hello", M), ("via_helper", M), ("super_reads", M)]),
        ("reg9.Named", (), [("label", data("named"))]),
    ]),
}

CONFORMANCE = ("conformance.base", "conformance.sales")


def stem(name: str) -> str:
    return "rc6resvec_" + re.sub(r"[^A-Za-z0-9_]", "_", name)


def write_modules(directory: str) -> dict:
    """Write one Python module file per LIBRARY entry, and the conformance fixture, into ``directory``;
    answer the mapping registry module name -> import path."""
    mapping = {}
    for name, (depends, extensions) in LIBRARY.items():
        lines = ["from proto_db.registry import module", "",
                 "_handle = module(%r, depends=%r)" % (name, tuple(depends))]
        for index, (registry_name, parents, definitions) in enumerate(extensions):
            lines += ["", "", "@_handle.extends(%r, parents=%r)" % (registry_name, tuple(parents)),
                      "class Extension%d:" % index]
            for definition, kind in definitions:
                if kind == M:
                    lines += ["    def %s(self, *args, **kwargs):" % definition,
                              "        return %r" % ("marker %s %s %s" % (name, registry_name, definition))]
                else:
                    lines.append("    %s = %r" % (definition, kind[1]))
        with open(os.path.join(directory, stem(name) + ".py"), "w", encoding="utf-8") as out:
            out.write("\n".join(lines) + "\n")
        mapping[name] = stem(name)
    with open(os.path.join(directory, CONFORMANCE_MODULE + ".py"), "w", encoding="utf-8") as out:
        out.write(CONFORMANCE_FIXTURE)
    for name in CONFORMANCE:
        mapping[name] = CONFORMANCE_MODULE
    return mapping


# -- hand-built records ------------------------------------------------------------------------------

class Records:
    """A storage double whose records are written by hand at chosen offsets (two records may refer to each
    other), as test_resolution.py's _Records; read through a minimal context (tests/support/persistence.py's
    DirectContext)."""

    def __init__(self):
        self.records = {}
        self.segment = uuid.UUID(int=0x5eed_0000_0000_4000_8000_0000_0000_7001)
        self.storage = self

    def ptr(self, offset):
        return AtomPointer(self.segment, offset)

    def ref(self, offset, type_name=DBOBJECT):
        return {"@ref": [self.segment.bytes, offset, type_tag(type_name)]}

    def put(self, offset, oid, state, parents=None, type_name=DBOBJECT):
        payload = {"t": type_tag(type_name), "oid": oid.bytes,
                   "s": codec.encode_state(state, lambda a: a.atom_pointer)}
        if parents is not None:
            payload["p"] = {"@tup": parents}
        self.records[self.ptr(offset)] = payload

    def get_atom(self, ptr):
        return self.records[ptr]

    def load(self, ptr, type_name):
        """A lazy stub of the record at ``ptr`` (DirectContext.load: the context role)."""
        return Atom._stub(self, ptr, type_name)


class Obj:
    """A reference to an object of the case, by name, in a parents list."""

    def __init__(self, name):
        self.name = name


# -- the case under construction ----------------------------------------------------------------------

def error_class(error) -> str:
    for cls in type(error).__mro__:
        if cls.__name__ in ERROR_CLASSES:
            return cls.__name__
    raise AssertionError("unexpected error class %s: %s" % (type(error).__name__, error))


class Case:
    def __init__(self, ident, source, registry_list=None, mapping=None):
        self.ident, self.source = ident, source
        self.specs, self.live = [], {}
        self.ptr_names, self.id_names, self.oid_names = {}, {}, {}
        self.records, self.offsets = None, {}
        self.records_oids, self.types = {}, {}       # of the hand-built records, by object name
        self.list = None if registry_list is None else list(registry_list)
        self.registry = None
        if registry_list is not None:
            self.registry = Registry.build(tuple(registry_list), mapping=mapping)
        self.lookups, self.supers = [], []

    # objects
    def _remember(self, name, obj):
        self.live[name] = obj
        self.id_names.setdefault(id(obj), name)
        self.oid_names.setdefault(obj.oid, name)
        if obj.atom_pointer is not None:
            self.ptr_names.setdefault(obj.atom_pointer, name)

    def _parents_spec(self, parents):
        return [{"object": p.name} if isinstance(p, Obj) else p for p in parents]

    def obj(self, name, parents=(), /, **attrs):
        """An object built in memory: ``DBObject(parents=..., **attrs)``."""
        made = DBObject(parents=tuple(self.live[p.name] if isinstance(p, Obj) else p for p in parents), **attrs)
        self.specs.append({"name": name, "attrs": [[k, describe(v)] for k, v in sorted(attrs.items())],
                           "parents": self._parents_spec(parents)})
        self._remember(name, made)
        return made

    def _offset(self, name):
        return self.offsets.setdefault(name, len(self.offsets) + 1)

    def record(self, name, state, parents=None, type_name=DBOBJECT, same_oid_as=None):
        """A hand-built record, written now (its parents may be written later: a cycle)."""
        if self.records is None:
            self.records = Records()
        rec = self.records
        oid = self.records_oids[same_oid_as] if same_oid_as else uuid.uuid4()
        self.records_oids[name] = oid
        refs = None
        if parents is not None:
            refs = [rec.ref(self._offset(p.name), self.types.get(p.name, DBOBJECT)) if isinstance(p, Obj) else p
                    for p in parents]
        rec.put(self._offset(name), oid, state, refs, type_name)
        self.types[name] = type_name
        spec = {"name": name, "attrs": [[k, describe(v)] for k, v in sorted(state.items())],
                "parents": self._parents_spec(parents or ()), "stored": True}
        if type_name != DBOBJECT:
            spec["type"] = type_name
        if same_oid_as:
            spec["same_oid_as"] = same_oid_as
        self.specs.append(spec)

    def load(self, name):
        """Load the record ``name`` (after every record is written) and remember it."""
        loaded = self.records.load(self.records.ptr(self._offset(name)), self.types[name])
        self.ptr_names.setdefault(loaded.atom_pointer, name)
        self.oid_names.setdefault(loaded.oid, name)
        self.live[name] = loaded
        return loaded

    def loaded(self, name, obj, path):
        """An object of a vector space, reached by ``path``."""
        self._remember(name, obj)
        state = obj._state()
        parents = resolution._parents_of(obj)
        self.specs.append({"name": name, "attrs": [[k, describe(v)] for k, v in sorted(state.items())],
                           "parents": [p if type(p) is str else {"object": self.name_of(p)} for p in parents],
                           "stored": True, "path": path})

    # questions
    def lookup(self, obj, *names):
        self.lookups += [(obj, n) for n in names]

    def super(self, obj, registry_name, module, *names):
        self.supers += [(obj, registry_name, module, n) for n in names]

    # answers
    def name_of(self, node):
        ptr = node.atom_pointer
        if ptr is not None and ptr in self.ptr_names:
            return self.ptr_names[ptr]
        if id(node) in self.id_names:
            return self.id_names[id(node)]
        if node.oid in self.oid_names:
            return self.oid_names[node.oid]
        raise AssertionError("%s: a node that is no object of the case: %r" % (self.ident, node))

    def node(self, node):
        return node if type(node) is str else {"object": self.name_of(node)}

    def text(self, error) -> str:
        text = str(error)
        for oid, name in self.oid_names.items():
            text = text.replace(str(oid), "{o:%s}" % name)
        assert not UUID_TEXT.search(text), "%s: an oid left in %r" % (self.ident, text)
        return text

    def error(self, error) -> dict:
        return {"error": error_class(error), "text": self.text(error)}

    def found(self, lin, name, value, position) -> dict:
        """position, kind, value, module, registry_name of a definition found at ``position``."""
        if position is None:
            assert value is None
            return {"position": None, "kind": "miss", "value": None, "module": None, "registry_name": None}
        if type(position) is int:
            return {"position": position, "kind": "own", "value": describe(value), "module": None,
                    "registry_name": None}
        k, j = position
        registry_name = lin[k]
        extension = self.registry.chain(registry_name)[j]
        kind, _ = extension.definitions[name]
        if kind == "method":
            assert isinstance(value, types.MethodType), (self.ident, name, value)
        return {"position": [k, j], "kind": kind, "value": describe(value) if kind == "data" else None,
                "module": extension.module, "registry_name": registry_name}

    def answer_lookup(self, obj_name, name) -> dict:
        obj = self.live[obj_name]
        head = {"object": obj_name, "name": name}
        with using(self.registry):
            try:
                item = obj[name]
            except ProtoDBError as error:
                return dict(head, **self.error(error))
            value, position = resolution.resolve(obj, name, self.registry)
            # The linearization names the extension's registry name; an own hit needs none (and an
            # inconsistent hierarchy has none).
            lin = resolution.linearize(obj, self.registry) if type(position) is tuple else None
        if isinstance(item, types.MethodType):
            assert isinstance(value, types.MethodType) and item.__func__ is value.__func__
        else:
            assert describe(item) == describe(value), (self.ident, obj_name, name, item, value)
        return dict(head, **self.found(lin, name, value, position))

    def answer_super(self, obj_name, registry_name, module, name) -> dict:
        obj = self.live[obj_name]
        extension = next(e for e in self.registry.chain(registry_name) if e.module == module)
        parents = resolution._parents_of(obj)
        entry = resolution._entry(obj, self.registry, parents)
        index = next(i for i, node in enumerate(entry.tail, 1) if type(node) is str and node == registry_name)
        value, position = resolution._walk(obj, entry, name, self.registry, index, extension.position + 1)
        method = next((v for kind, v in extension.definitions.values() if kind == "method"), None)
        if method is not None:                      # the real _super(), from that method's code object
            proxy = resolution.super_proxy(obj, method.__code__, self.registry)
            check, check_position = proxy._find(name)
            assert check_position == position, (self.ident, obj_name, registry_name, module, name)
        lin = resolution.linearize(obj, self.registry)
        found = self.found(lin, name, value, position)
        return {"object": obj_name, "registry_name": registry_name, "module": module, "name": name,
                "position": found["position"], "kind": found["kind"], "value": found["value"],
                "found_module": found["module"], "found_registry_name": found["registry_name"]}

    def modules_spec(self):
        if self.list is None:
            return None
        out = []
        for name in self.list:
            handle = _DECLARATIONS[name]
            extensions = []
            for declared in handle._declared:
                definitions = []
                for definition, (kind, value) in declared.definitions.items():
                    definitions.append([definition, kind, describe(value)] if kind == "data" else [definition, kind])
                extensions.append({"registry_name": declared.registry_name, "parents": list(declared.parents),
                                   "definitions": definitions})
            out.append({"name": name, "depends": list(handle.depends), "extensions": extensions})
        return out

    def result(self) -> dict:
        subject = self.live[self.specs[-1]["name"]]
        try:
            with using(self.registry):
                expect = {"linearization": [self.node(n) for n in resolution.linearize(subject, self.registry)]}
        except ProtoDBError as error:
            expect = self.error(error)
        return {"id": self.ident, "source": self.source, "objects": self.specs, "modules": self.modules_spec(),
                "list": self.list, "expect": expect,
                "lookups": [self.answer_lookup(o, n) for o, n in self.lookups],
                "super": [self.answer_super(*s) for s in self.supers]}


# -- the cases ----------------------------------------------------------------------------------------

O = Obj
TR = "tests/unit/test_resolution.py::"
TP = "tests/unit/test_dbobject_parents.py::"
TRR = "tests/unit/test_registry_resolution.py::"
TLO = "tests/unit/test_registry_load_order.py::"
TRM = "tests/unit/test_registry_modules.py::"
TB = "tests/unit/test_base_module.py::"
REG6 = (BASE, "reg6_base", "reg6_mid", "reg6_top")


def hierarchy(case):
    case.obj("c", c="C", shared="C")
    case.obj("a", (O("c"),), a="A")
    case.obj("b", (O("c"),), b="B", shared="B")
    case.obj("o", (O("a"), O("b")), own="O")


def object_cases(cases):
    case = Case(TR + "test_own_then_parents_in_c3_order", TR + "test_own_then_parents_in_c3_order")
    hierarchy(case)
    case.lookup("o", "own", "a", "b", "c", "shared", "missing")
    cases.append(case)

    case = Case(TR + "test_c3_order_matches_python_mro", TR + "test_c3_order_matches_python_mro")
    shape = {"A": (), "B": (), "C": (), "D": (), "E": (), "K1": ("A", "B", "C"), "K2": ("D", "B", "E"),
             "K3": ("D", "A"), "Z": ("K1", "K2", "K3")}
    for name, bases in shape.items():
        case.obj(name, tuple(O(b) for b in bases), label=name)
    case.lookup("Z", "label")
    cases.append(case)

    case = Case(TR + "test_diamond_visits_each_node_once", TR + "test_diamond_visits_each_node_once")
    hierarchy(case)
    case.lookup("o", "nowhere")
    cases.append(case)

    case = Case(TR + "test_inconsistent_hierarchy_raises", TR + "test_inconsistent_hierarchy_raises")
    case.obj("a", n="a")
    case.obj("b", n="b")
    case.obj("x", (O("a"), O("b")), n="x")
    case.obj("y", (O("b"), O("a")), n="y")
    case.obj("z", (O("x"), O("y")), n="z")
    case.lookup("z", "missing", "n")
    cases.append(case)

    case = Case(TR + "test_miss_returns_none_in_both_forms", TR + "test_miss_returns_none_in_both_forms")
    hierarchy(case)
    case.obj("plain", n=1)
    case.lookup("o", "nothing_here")
    case.lookup("plain", "nothing_here", "n")
    cases.append(case)

    case = Case(TR + "test_in_tells_absent_from_explicit_none", TR + "test_in_tells_absent_from_explicit_none")
    case.obj("parent", inherited_none=None, inherited=1)
    case.obj("o", (O("parent"),), own_none=None)
    case.lookup("o", "own_none", "inherited_none", "inherited", "absent")
    cases.append(case)

    ident = TR + "test_two_stubs_of_one_oid_are_one_node_the_first_reachable"
    case = Case(ident, ident)
    case.record("d1", {"who": "d1", "only1": 1})
    case.record("d2", {"who": "d2", "only2": 2}, same_oid_as="d1")
    case.record("b", {"b": 1}, [O("d1")])
    case.record("c", {"c": 1}, [O("d2")])
    case.record("o", {}, [O("b"), O("c")])
    for name in ("d1", "d2", "b", "c", "o"):
        case.load(name)
    case.lookup("o", "who", "only1", "only2", "b", "c")
    cases.append(case)

    ident = TR + "test_one_parent_listing_two_records_of_one_oid_is_one_node"
    case = Case(ident, ident)
    case.record("d1", {"who": "d1", "only1": 1})
    case.record("d2", {"who": "d2", "only2": 2}, same_oid_as="d1")
    case.record("o", {}, [O("d1"), O("d2")])
    for name in ("d1", "d2", "o"):
        case.load(name)
    case.lookup("o", "who", "only2")
    cases.append(case)

    ident = TR + "test_a_parent_cycle_in_records_is_corruption"
    case = Case(ident, ident)
    case.record("A", {"a": 1}, [O("B")])
    case.record("B", {"b": 1}, [O("A")])
    case.record("o", {"own": 1}, [O("A")])
    for name in ("A", "B", "o"):
        case.load(name)
    case.lookup("o", "own", "missing")
    cases.append(case)

    ident = TR + "test_an_opaque_parent_contributes_its_fields_and_its_parents"
    case = Case(ident, ident)
    case.record("E", {"deep": "from dbobject"})
    case.record("F", {"st_field": 7}, [O("E")], type_name="polyglot.st.Order")
    case.record("o", {}, [O("F")])
    for name in ("E", "F", "o"):
        case.load(name)
    case.lookup("o", "st_field", "deep", "missing")
    cases.append(case)

    ident = TR + "test_legacy_fields_read_through_the_item_form"
    case = Case(ident, ident)
    case.record("legacy", {"name": "a", "parents": "old", "with_parents": (1, 2)})
    case.load("legacy")
    case.obj("child", (O("legacy"),))
    case.lookup("legacy", "parents", "with_parents", "name")
    case.lookup("child", "parents", "with_parents", "name")
    cases.append(case)

    ident = TP + "test_old_code_passing_parents_as_a_field_now_sets_resolution_parents"
    case = Case(ident, ident)
    case.obj("mom", surname="Smith", birthdate="1970")
    case.obj("dad", surname="Jones")
    case.obj("kid", (O("mom"), O("dad")), name="Leo")
    case.lookup("kid", "name", "surname", "birthdate", "parents")
    cases.append(case)


def name_cases(cases, mapping):
    ident = TR + "test_a_registry_name_without_a_registry_raises_only_when_reached"
    case = Case(ident, ident)
    case.obj("base", early="hit")
    case.obj("o", (O("base"), "acme.Base"), own=1)
    case.lookup("o", "own", "early", "late")
    cases.append(case)

    ident = TR + "test_a_registry_name_parent_never_raises_at_load"
    case = Case(ident, ident)
    case.obj("o", ("acme.Base",), n=1)
    case.lookup("o", "n")
    cases.append(case)

    ident = TR + "test_item_names_are_validated"
    case = Case(ident, ident)
    case.obj("o", n=1)
    case.lookup("o", "", "_n", "__class__", "oid", "context", "with_", "has_defined_attr", "n")
    cases.append(case)

    ident = TRR + "test_method_and_field_resolve_alike"
    case = Case(ident, ident, registry_list=REG6, mapping=mapping)
    case.obj("o", ("reg6.Opp",))
    case.lookup("o", "stage", "promote", "level", "channel", "win", "describe", "me", "absent")
    cases.append(case)

    ident = TRR + "test_super_walks_three_modules_once_in_load_order"
    for n, registry_list in enumerate((REG6, (BASE, "reg6_top", "reg6_mid", "reg6_base")), 1):
        case = Case("%s#%d" % (ident, n), ident, registry_list=registry_list, mapping=mapping)
        case.obj("o", ("reg6.Opp",))
        case.lookup("o", "win")
        case.super("o", "reg6.Opp", "reg6_top", "win", "stage")
        case.super("o", "reg6.Opp", "reg6_mid", "win", "stage")
        case.super("o", "reg6.Opp", "reg6_base", "win", "stage")
        case.super("o", "reg6.Thread", "reg6_base", "win")
        cases.append(case)

    ident = TRR + "test_catalog_object_before_its_registry_name"
    case = Case(ident, ident, registry_list=REG6, mapping=mapping)
    case.obj("catalog", ("reg6.Opp",), stage="catalog", label="Opportunity")
    case.obj("o", (O("catalog"),))
    case.lookup("o", "stage", "label", "level", "win", "me")
    case.super("o", "reg6.Opp", "reg6_top", "win", "stage")
    cases.append(case)

    ident = TRR + "test_data_default_overridden_by_later_module_and_by_instance"
    case = Case(ident + "#1", ident, registry_list=REG6, mapping=mapping)
    case.obj("o", ("reg6.Opp",))
    case.obj("own", ("reg6.Opp",), stage="own")
    case.lookup("o", "stage")
    case.lookup("own", "stage")
    case.super("own", "reg6.Opp", "reg6_top", "stage")
    cases.append(case)
    case = Case(ident + "#2", ident, registry_list=(BASE, "reg6_base"), mapping=mapping)
    case.obj("o", ("reg6.Opp",))
    case.lookup("o", "stage", "level")
    cases.append(case)

    ident = TRR + "test_a_registry_name_no_module_extends_is_an_empty_node"
    case = Case(ident + "#1", ident, registry_list=REG6, mapping=mapping)
    case.obj("o", ("reg6.Nobody", "reg6.Opp"))
    case.lookup("o", "stage", "win")
    case.super("o", "reg6.Opp", "reg6_base", "win")
    cases.append(case)
    case = Case(ident + "#2", ident, registry_list=REG6, mapping=mapping)
    case.obj("lone", ("reg6.Nobody",))
    case.lookup("lone", "late", "read_data_file")
    cases.append(case)

    ident = TRR + "test_explicit_registry_and_the_current_one"
    case = Case(ident + "#1", ident, registry_list=REG6, mapping=mapping)
    case.obj("o", ("reg6.Opp",))
    case.lookup("o", "stage")
    cases.append(case)
    case = Case(ident + "#2", ident)
    case.obj("o", ("reg6.Opp",))
    case.lookup("o", "stage")
    cases.append(case)

    ident = TRR + "test_positions_are_per_registry"
    for n, registry_list in enumerate((REG6, (BASE, "reg6_base")), 1):
        case = Case("%s#%d" % (ident, n), ident, registry_list=registry_list, mapping=mapping)
        case.obj("o", ("reg6.Opp",))
        case.lookup("o", "stage")
        cases.append(case)


def load_order_cases(cases, mapping):
    def item_case(ident, source, names, extension_modules):
        case = Case(ident, source, registry_list=(BASE,) + names, mapping=mapping)
        case.obj("item", ("regtb.Item",), label="i")
        case.lookup("item", "tag", "who", "alpha_only", "omega_only")
        for module in extension_modules:
            case.super("item", "regtb.Item", module, "who", "tag")
        cases.append(case)

    ident = TLO + "test_independent_modules_load_in_name_order_whatever_the_list_order"
    item_case(ident + "#1", ident, ("regtb_alpha", "regtb_omega"), ("regtb_alpha", "regtb_omega"))
    item_case(ident + "#2", ident, ("regtb_omega", "regtb_alpha"), ("regtb_alpha", "regtb_omega"))
    ident = TLO + "test_a_dependency_wins_over_the_name_order"
    item_case(ident + "#1", ident, ("regtb_first", "regtb_zeta"), ("regtb_first", "regtb_zeta"))
    item_case(ident + "#2", ident, ("regtb_zeta", "regtb_first"), ("regtb_first", "regtb_zeta"))
    ident = TLO + "test_the_name_order_is_code_point_order"
    item_case(ident + "#1", ident, ("regtb_alpha", "Regtb_upper"), ("regtb_alpha", "Regtb_upper"))
    item_case(ident + "#2", ident, ("Regtb_upper", "regtb_alpha"), ("regtb_alpha", "Regtb_upper"))
    ident = TLO + "test_base_is_first_even_when_a_name_sorts_before_it"
    item_case(ident + "#1", ident, ("aaa_regtb",), ("aaa_regtb",))
    item_case(ident + "#2", ident, ("regtb_omega", "aaa_regtb", "regtb_alpha"),
              ("aaa_regtb", "regtb_alpha", "regtb_omega"))

    ident = TRM + "test_topological_order_with_name_order_ties"
    for n, names in enumerate((("reg_crm", "reg_contacts", "reg_base"), ("reg_notes", "reg_contacts", "reg_base"),
                               ("reg_contacts", "reg_notes", "reg_base"),
                               ("reg_base", "reg_crm", "reg_contacts", "reg_notes")), 1):
        case = Case("%s#%d" % (ident, n), ident, registry_list=(BASE,) + names, mapping=mapping)
        case.obj("o", ("reg.Partner",))
        case.lookup("o", "label", "kind", "note", "stage")
        for module in sorted(names):
            if any(rn == "reg.Partner" for rn, _, _ in LIBRARY[module][1]):
                case.super("o", "reg.Partner", module, "label", "kind")
        cases.append(case)

    ident = TRM + "test_chain_is_newest_first"
    case = Case(ident + "#1", ident, registry_list=(BASE, "reg_crm", "reg_contacts", "reg_base"), mapping=mapping)
    case.obj("o", ("reg.Partner",))
    case.lookup("o", "label", "kind", "tags", "settings", "stage", "post")
    for module in ("reg_crm", "reg_contacts", "reg_base"):
        case.super("o", "reg.Partner", module, "label", "kind")
    cases.append(case)
    case = Case(ident + "#2", ident, registry_list=(BASE, "reg_crm", "reg_contacts", "reg_base"), mapping=mapping)
    case.obj("contact", ("reg.Contact",))
    case.lookup("contact", "kind", "label", "post")
    cases.append(case)
    case = Case(ident + "#3", ident, registry_list=(BASE, "reg_crm", "reg_contacts", "reg_base"), mapping=mapping)
    case.obj("thread", ("mail.Thread",))
    case.lookup("thread", "post", "label")
    cases.append(case)

    ident = TRM + "test_registry_name_parents_union"
    for n, names in enumerate((("reg_notes", "reg_contacts", "reg_base"), ("reg_contacts", "reg_notes", "reg_base")), 1):
        case = Case("%s#%d" % (ident, n), ident, registry_list=(BASE,) + names, mapping=mapping)
        case.obj("o", ("reg.Partner",))
        case.lookup("o", "note", "post", "label")
        cases.append(case)
    case = Case(ident + "#3", ident, registry_list=(BASE, "reg_contacts", "reg_notes", "reg_base"), mapping=mapping)
    case.obj("contact", ("reg.Contact",))
    case.lookup("contact", "kind", "note", "post")
    cases.append(case)

    ident = TB + "test_every_registry_name_ends_with_base"
    for n, name in enumerate(("reg9.Thing", "reg9.Named", "reg9.Nobody"), 1):
        case = Case("%s#%d" % (ident, n), ident, registry_list=(BASE, "reg9_files"), mapping=mapping)
        case.obj("o", (name,))
        case.lookup("o", "label", "read_data_file")
        cases.append(case)
    case = Case(ident + "#4", ident, registry_list=(), mapping=mapping)
    case.obj("o", ("reg9.Thing",))
    case.lookup("o", "label")
    cases.append(case)


def base_cases(cases, mapping):
    files = (BASE, "reg9_files")
    ident = TB + "test_a_definition_in_base_is_found_from_any_registry_name"
    for n, name in enumerate(("reg9.Thing", "reg9.Named", "reg9.Nobody"), 1):
        case = Case("%s#%d" % (ident, n), ident, registry_list=files, mapping=mapping)
        case.obj("o", (name,))
        case.lookup("o", "read_data_file")
        if name == "reg9.Thing":
            case.super("o", "reg9.Thing", "reg9_files", "read_data_file")
        cases.append(case)
    case = Case(ident + "#4", ident, registry_list=files, mapping=mapping)
    case.obj("named", ("reg9.Named",))
    case.obj("o", (O("named"), "reg9.Thing"))
    case.lookup("o", "read_data_file", "label")
    cases.append(case)

    ident = TB + "test_base_named_before_another_registry_name_has_no_c3_order"
    case = Case(ident + "#1", ident, registry_list=files, mapping=mapping)
    case.obj("o", ("reg9.Thing", BASE))
    case.lookup("o", "read_data_file")
    cases.append(case)
    case = Case(ident + "#2", ident, registry_list=files, mapping=mapping)
    case.obj("o", (BASE, "reg9.Thing"), own=1)
    case.lookup("o", "own", "read_data_file", "label")
    cases.append(case)

    ident = TB + "test_an_object_without_a_registry_name_does_not_reach_base"
    case = Case(ident, ident, registry_list=files, mapping=mapping)
    case.obj("parent", a=1)
    case.obj("o", (O("parent"),))
    case.lookup("o", "a", "read_data_file")
    cases.append(case)


def copy_space(name, scratch):
    target = os.path.join(scratch, "space-" + name)
    shutil.copytree(os.path.join(VECTORS, name), target)
    return target


def space_cases(cases, mapping, scratch):
    """The two vector spaces of the rc6 manifest, read through a copy."""
    conformance = (BASE,) + CONFORMANCE
    for registry_list in (None, conformance):
        for subject in ("order", "named", "base"):
            ident = "parents_database:%s:%s" % ("no-registry" if registry_list is None else "conformance", subject)
            space = ObjectSpace(FileStorage(copy_space("parents", os.path.join(scratch, ident.replace(":", "-")))))
            try:
                tx = space.open_database("db").new_transaction()
                case = Case(ident, "parents_database", registry_list=registry_list, mapping=mapping)
                root = tx.get_root_object(subject)
                for i, parent in enumerate(resolution._parents_of(root)):
                    if type(parent) is not str:
                        if parent.atom_pointer == tx.get_root_object("base").atom_pointer:
                            case.loaded("base", parent, ["base"])
                        else:
                            case.loaded("%s.%d" % (subject, i), parent, [subject, i])
                if subject not in case.live:
                    case.loaded(subject, root, [subject])
                case.lookup(subject, "number", "kind", "rate", "status", "read_data_file", "zz_missing")
                if registry_list is not None and subject == "order":
                    case.super("order", "acme.sales.Order", "conformance.sales", "kind", "status", "rate")
                    case.super("order", "acme.Partner", "conformance.base", "kind", "read_data_file")
                cases.append(case.result())
                tx.abort()
            finally:
                space.close()

    space = ObjectSpace(FileStorage(copy_space("registry", os.path.join(scratch, "registry"))),
                        modules_mapping=mapping)
    try:
        tx = space.open_database("db").new_transaction()
        installed = tx.installed_modules()
        for name in ("acme.sales.Order", "acme.Partner", "base"):
            case = Case("registry_database:%s" % name, "registry_database", registry_list=installed, mapping=mapping)
            assert case.registry.key == tx.registry.key
            case.registry = tx.registry                 # the database's own registry, as a reader resolves
            label = "catalog:" + name
            case.loaded(label, tx.catalog_object(name), ["__catalog", name])
            case.lookup(label, "status", "kind", "read_data_file", "zz_missing")
            cases.append(case.result())
        tx.abort()
    finally:
        space.close()


def main(outdir: str) -> int:
    os.makedirs(outdir, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="rc6resvec-") as scratch:
        modules_dir = os.path.join(scratch, "modules")
        os.mkdir(modules_dir)
        mapping = write_modules(modules_dir)
        sys.path.insert(0, modules_dir)
        pending = []
        object_cases(pending)
        name_cases(pending, mapping)
        load_order_cases(pending, mapping)
        base_cases(pending, mapping)
        done = [case.result() for case in pending]
        space_cases(done, mapping, scratch)
        sys.path.remove(modules_dir)
    ids = [case["id"] for case in done]
    assert len(ids) == len(set(ids)), "two cases of one id"
    with open(os.path.join(outdir, "cases.json"), "w", encoding="utf-8") as out:
        json.dump(done, out, indent=1, ensure_ascii=True)
        out.write("\n")
    print("resolution vectors: %d cases" % len(done))
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(__doc__.splitlines()[2], file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1]))
