"""proto_db v2.0.0rc6's stored catalog Module items of one space of the rc6 corpus (plan phase 2, Task 9c;
tests/interop/rc6_corpus_module_items.sh).

Usage:
    python py_rc6_module_items.py SPACE OUT

Run with the rc6 venv's Python, PYTHONPATH holding the archive root only (PYTHONPATH_RC6 of env_rc6.sh). Reading
the catalog needs no module: the space is opened without a modules_mapping and no registry is built.

It writes OUT, a JSON object::

    {"databases": {db: {"stored": {"modules": {module name: item description}}
                             or {"refused": {"error": class, "text": str}}}}}

for the newest version of each database whose roots hold ``__semanticCatalog`` (a database without it is not
listed), read through a snapshot. ``stored["modules"]`` is ``catalog.model.from_atoms(catalog)["modules"]`` (model.py:537-565),
the catalog read by ``catalog.atoms.semantic_catalog_root`` (atoms.py:755-768); each item is described by
``proto_db.tools.notation.describe``, so a dict is a ``map`` and a list a ``list`` (the item's own fields, in
insertion order: the comparison sorts every map's pairs). A refusal is ``stored["refused"]``, ``{"error": class,
"text": str}`` (nested under its own key, so no module name can be read as one), ``class``
the first of ProtoValidationError, ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError the raised class
derives from. Task 9d adds ``"code"`` and ``"matches"``.
"""
from __future__ import annotations

import json
import sys

sys.dont_write_bytecode = True

from proto_db import FileStorage, ObjectSpace  # noqa: E402
from proto_db.catalog.atoms import semantic_catalog_root  # noqa: E402
from proto_db.catalog.model import from_atoms  # noqa: E402
from proto_db.errors import (ProtoCorruptionError, ProtoDBError, ProtoNotSupportedError,  # noqa: E402
                             ProtoUserError, ProtoValidationError)
from proto_db.tools import notation  # noqa: E402

ERROR_CLASSES = (ProtoValidationError, ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError)


def error_of(error: BaseException) -> dict:
    for cls in ERROR_CLASSES:
        if isinstance(error, cls):
            return {"error": cls.__name__, "text": str(error)}
    return {"error": type(error).__name__, "text": str(error)}


def main(space_dir: str, out: str) -> int:
    found = {}
    space = ObjectSpace(FileStorage(space_dir))
    try:
        for name in space.list_databases():
            db = space.open_database(name)
            snapshot = db.snapshot_at(db.history()[0])
            objects = snapshot._root.objects
            if objects.get_at("__semanticCatalog", None) is None:
                continue
            try:
                modules = from_atoms(semantic_catalog_root(objects))["modules"]
                stored = {"modules": {module: notation.describe(item) for module, item in modules.items()}}
            except ProtoDBError as e:
                stored = {"refused": error_of(e)}
            found[name] = {"stored": stored}
    finally:
        space.close()
    with open(out, "w", encoding="utf-8") as f:
        json.dump({"databases": found}, f, indent=1, sort_keys=True)
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    sys.exit(main(*sys.argv[1:]))
