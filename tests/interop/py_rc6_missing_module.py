"""proto_db v2.0.0rc6's answer to Snapshot.registry for every database of a file-storage space (plan phase 2,
Task 6; tests/interop/rc6_missing_module.sh).

Usage:
    python py_rc6_missing_module.py SPACE OUT

Run with the rc6 venv's Python and without -I, PYTHONPATH holding the archive root and its examples/tutorial
directory (the modules a corpus chapter imports, as py_rc6_corpus.py's runner has them). It writes OUT, a JSON
object {"databases": {name: {"list": [module names, base first], "registry": {"key": [...]} or null, or
{"error": class name, "text": message}}}} for the newest version of each database, read through a snapshot only.
"""
from __future__ import annotations

import json
import sys

from proto_db import FileStorage, ObjectSpace
from proto_db import registry as _registry


def main(space_dir: str, out: str) -> int:
    space = ObjectSpace(FileStorage(space_dir))
    try:
        found = {}
        for name in space.list_databases():
            db = space.open_database(name)
            snapshot = db.snapshot_at(db.history()[0])
            entry = {"list": list(_registry.listed_modules(snapshot._root.objects))}
            try:
                registry = snapshot.registry
                entry["registry"] = None if registry is None else {"key": list(registry.key)}
            except Exception as e:                       # noqa: BLE001 - the refusal is the answer
                entry["registry"] = {"error": type(e).__name__, "text": str(e)}
            found[name] = entry
    finally:
        space.close()
    with open(out, "w", encoding="utf-8") as f:
        json.dump({"databases": found}, f, indent=1, sort_keys=True)
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2]))
