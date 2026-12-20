"""proto_db v2.0.0rc6's catalog Module items of one space of the rc6 corpus, stored and from code (plan phase 2,
Tasks 9c and 9d; tests/interop/rc6_corpus_module_items.sh).

Usage:
    python py_rc6_module_items.py SPACE MAPPING_JSON MODULES_TSV OUT

Run with the rc6 venv's Python and without -I, PYTHONPATH holding the archive root (PYTHONPATH_RC6 of
env_rc6.sh) and its examples/tutorial directory (the erp_* modules, Task 11). MAPPING_JSON is the modules_mapping
the space's writer passed (corpus.json's "mapping", as JSON text); MODULES_TSV is rc6_corpus_modules.tsv. The process holds the modules py_rc6_resolution.py holds (``base``, the
registry fixture's ``conformance.base`` and ``conformance.sales``; every module that is ``none`` in the TSV refused
by the same import finder) and the catalog fixture's ``conformance.catalog_base`` and ``conformance.catalog_sales``,
imported from rc6_catalog_fixture.py beside this script: a verbatim copy of proto_db's
tests/conformance/catalog_fixture.py at the tag (its SHA-256 is pinned below; rc6_corpus_module_items.sh compares it
with the tag when the protoBase checkout is there).

It writes OUT, a JSON object::

    {"databases": {db: {"stored": {"modules": {module name: item description}} or {"refused": {"error", "text"}},
                        "code_from": "listed" or "catalog",
                        "code": {"modules": {module name: item description}} or {"refused": {"error", "text"}},
                        "matches": {module name: bool}}}}

for the newest version of each database whose roots hold ``__semanticCatalog`` or that lists modules, read
through a snapshot (a database with neither is not listed):

- ``stored`` (only when the catalog is there): ``catalog.model.from_atoms(catalog)["modules"]`` (model.py:537-565),
  the catalog read by ``catalog.atoms.semantic_catalog_root`` (atoms.py:755-768);
- ``code``: ``semantic.compose.module_contributions(registry, name)`` (compose.py:395-414) of each module of the
  version's list, over the snapshot's registry (``code_from`` "listed"); for a version that lists no module, of each
  module of the catalog's ``module_set``, over ``Registry.build(module_set)`` (``code_from`` "catalog": the catalog
  vector's space lists none). A refusal (a registry this process cannot build: the rule MISSING_MODULE of
  compare_resolution.py; a module the registry does not hold) is the answer;
- ``matches`` (only when both are modules): for each stored module, whether the stored item without its install
  markers (keys_enforced, invariants_enforced, value_types_enforced) equals the code item, both plain
  (semantic/store.py:568-571, ``_plain``), or false when the code has no such module.

Each item is described by ``proto_db.tools.notation.describe``, so a dict is a ``map`` and a list a ``list`` (the
item's own fields, in insertion order: the comparison sorts every map's pairs). A refusal is ``{"error": class,
"text": str}`` (nested under its own key, so no module name can be read as one), ``class`` the first of
ProtoValidationError, ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError the raised class derives from.
"""
from __future__ import annotations

import hashlib
import json
import os
import sys
import tempfile

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from proto_db import FileStorage, ObjectSpace  # noqa: E402
from proto_db import registry as _registry  # noqa: E402
from proto_db.catalog.atoms import semantic_catalog_root  # noqa: E402
from proto_db.catalog.model import from_atoms  # noqa: E402
from proto_db.errors import ProtoDBError  # noqa: E402
from proto_db.semantic.compose import module_contributions  # noqa: E402
from proto_db.tools import notation  # noqa: E402

from py_rc6_resolution import Refuse, error_of, read_modules  # noqa: E402
from py_rc6_resolution_vectors import CONFORMANCE, CONFORMANCE_FIXTURE, CONFORMANCE_MODULE  # noqa: E402

CATALOG_FIXTURE = os.path.join(HERE, "rc6_catalog_fixture.py")
CATALOG_FIXTURE_SHA256 = "d736387c7a7bb239919dc77212508ffa2854e913bc60bb21f23b3d160835bd54"
MARKERS = ("keys_enforced", "invariants_enforced", "value_types_enforced")


def plain(value):
    """store.py _plain: tuples and lists as lists, dicts as dicts, at any depth."""
    if isinstance(value, dict):
        return {k: plain(v) for k, v in value.items()}
    if isinstance(value, (list, tuple)):
        return [plain(v) for v in value]
    return value


def code_items(registry, names) -> dict:
    try:
        return {"modules": {name: module_contributions(registry, name) for name in names}}
    except ProtoDBError as e:
        return {"refused": error_of(e)}


def described(answer: dict) -> dict:
    if "modules" not in answer:
        return answer
    return {"modules": {name: notation.describe(item) for name, item in answer["modules"].items()}}


def database(space, name: str, mapping: dict):
    db = space.open_database(name)
    snapshot = db.snapshot_at(db.history()[0])
    objects = snapshot._root.objects
    listed = list(_registry.listed_modules(objects))
    has_catalog = objects.get_at("__semanticCatalog", None) is not None
    if not has_catalog and not listed:
        return None
    entry, stored, module_set = {}, None, None
    if has_catalog:
        try:
            model = from_atoms(semantic_catalog_root(objects))
            stored = {"modules": model["modules"]}
            module_set = list(model["module_set"])
        except ProtoDBError as e:
            stored = {"refused": error_of(e)}
        entry["stored"] = described(stored)
    if listed:
        entry["code_from"] = "listed"
        try:
            registry = snapshot.registry
        except ProtoDBError as e:
            code = {"refused": error_of(e)}
        else:
            code = code_items(registry, listed)
    elif module_set is not None:
        entry["code_from"] = "catalog"
        try:
            registry = _registry.Registry.build(tuple(module_set), mapping=mapping)
        except ProtoDBError as e:
            code = {"refused": error_of(e)}
        else:
            code = code_items(registry, module_set)
    else:
        return entry                     # a refused catalog of a version that lists no module: nothing to build
    entry["code"] = described(code)
    if stored is not None and "modules" in stored and "modules" in code:
        entry["matches"] = {
            module: (module in code["modules"]
                     and plain({k: v for k, v in item.items() if k not in MARKERS}) == plain(code["modules"][module]))
            for module, item in stored["modules"].items()}
    return entry


def main(space_dir: str, mapping_text: str, tsv: str, out: str) -> int:
    with open(CATALOG_FIXTURE, "rb") as f:
        if hashlib.sha256(f.read()).hexdigest() != CATALOG_FIXTURE_SHA256:
            print(f"py_rc6_module_items: {CATALOG_FIXTURE} is not proto_db's catalog_fixture.py at the tag")
            return 1
    import rc6_catalog_fixture  # noqa: E402  (declares the two registry modules)
    modules = read_modules(tsv)
    mapping = dict(json.loads(mapping_text))
    for name in CONFORMANCE:
        mapping.setdefault(name, CONFORMANCE_MODULE)
    for name, path in rc6_catalog_fixture.MAPPING.items():
        mapping.setdefault(name, path)
    refused = {mapping.get(name, name): name for name, (kind, _) in modules.items() if kind == "none"}
    sys.meta_path.insert(0, Refuse(refused))
    found = {}
    space = None
    fixture = tempfile.mkdtemp(prefix="rc6items-")
    try:
        with open(os.path.join(fixture, CONFORMANCE_MODULE + ".py"), "w", encoding="utf-8") as f:
            f.write(CONFORMANCE_FIXTURE)
        sys.path.insert(0, fixture)
        space = ObjectSpace(FileStorage(space_dir), modules_mapping=mapping)
        for name in space.list_databases():
            entry = database(space, name, mapping)
            if entry is not None:
                found[name] = entry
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
