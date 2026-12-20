"""proto_db v2.0.0rc6's module records of registry modules, installed over an empty database (plan phase 2,
Task 11; tests/interop/rc6_module_records.sh).

Usage:
    python py_rc6_module_records.py NAME...

Run with the rc6 venv's Python and without -I, PYTHONPATH holding the archive root, its examples/tutorial
directory (where the tutorial's erp_* modules are importable by their names, as the corpus runs them) and its
docs/kit/semantic directory (where the kit's acme_* modules are importable by their names; the corpus imports them
by their dotted paths, docs.kit.semantic.<name>, through its modules_mapping). For each
module NAME it writes to standard output, in one JSON object keyed by NAME::

    {"install_plan": {"additions": [[name, depends]...], "introduced": [registry name...]},
     "module_list": [[name, depends]...],
     "catalog": [{"name": registry name, "parents": [...]}...],
     "registry": {"key": [...],
                  "extensions": [{"registry_name", "module", "position",
                                  "definitions": {name: "data" | "method" | "intent" | "descriptor"}}...],
                  "parents_of": {registry name: [...]}},
     "catalog_module": item}

- ``install_plan``: ``registry.install_plan(NAME, (), {}, None)`` (registry.py:1190-1239), what
  ``Transaction.install_module`` plans over a database that lists no module (transactions.py:3735);
- ``module_list``: the entries of ``registry.merged_module_list(None, additions, None)`` (registry.py:1141-1152),
  the ``__currentModules`` that install writes;
- ``catalog``: the ``__catalog`` that install writes (transactions.py:3780-3781, ``merged_catalog``,
  registry.py:1155-1187): a ``DBObject(parents=(rn,))`` for each introduced registry name, read back in the
  catalog's key order (``Catalog.names``) with each entry's persisted parents;
- ``registry``: ``Registry.build`` of the list's names: its key (load order), every extension in load order, a
  definition's kind ``intent`` for a method that is an intent (``registry._is_intent``), and ``parents_of`` of each
  registry name an extension extends;
- ``catalog_module``: ``semantic.compose.module_contributions(registry, NAME)`` (compose.py:395-414), described by
  ``proto_db.tools.notation.describe`` (a dict is ``{"map": [[key, value]...]}``: the comparison sorts the pairs).
"""
from __future__ import annotations

import json
import sys

sys.dont_write_bytecode = True

from proto_db import DBObject  # noqa: E402
from proto_db import registry as _registry  # noqa: E402
from proto_db.semantic.compose import module_contributions  # noqa: E402
from proto_db.tools import notation  # noqa: E402


def kind_of(kind: str, value) -> str:
    if kind == _registry.METHOD and _registry._is_intent(value):
        return "intent"
    return kind


def record(name: str) -> dict:
    additions, introduced = _registry.install_plan(name, (), {}, None)
    module_list = _registry.merged_module_list(None, dict(additions), None)
    entries = module_list.entries()
    catalog = _registry.merged_catalog(None, {rn: DBObject(parents=(rn,)) for rn in introduced}, (), None)
    registry = _registry.Registry.build(tuple(n for n, _ in entries))
    names = list(dict.fromkeys(e.registry_name for e in registry.extensions))
    return {
        "install_plan": {"additions": [[m, list(d)] for m, d in additions], "introduced": list(introduced)},
        "module_list": [[m, list(d)] for m, d in entries],
        "catalog": [{"name": rn, "parents": list(catalog.get(rn)._persisted_parents())} for rn in catalog.names()],
        "registry": {
            "key": list(registry.key),
            "extensions": [{"registry_name": e.registry_name, "module": e.module, "position": e.position,
                            "definitions": {d: kind_of(k, v) for d, (k, v) in e.definitions.items()}}
                           for e in registry.extensions],
            "parents_of": {rn: list(registry.parents_of(rn)) for rn in names},
        },
        "catalog_module": notation.describe(module_contributions(registry, name)),
    }


def main(names) -> int:
    json.dump({name: record(name) for name in names}, sys.stdout, indent=1, sort_keys=True)
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    sys.exit(main(sys.argv[1:]))
