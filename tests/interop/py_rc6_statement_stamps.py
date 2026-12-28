"""The stamps of the statements a space stores, as proto_db v2.0.0rc6 reads them (plan phase 5, Task 13; Review Focus 5).

Usage: python py_rc6_statement_stamps.py SPACE

Run with the rc6 venv's Python ($PY_RC6), PYTHONPATH holding PYTHONPATH_RC6 (env_rc6.sh). SPACE is only read.

Prints one JSON line per database of SPACE (sorted by name): {"database": name, "version": the current version,
"statements": [[id, transaction, sequence, attribution, status, supersedes] of each stored statement, in commit
order (rc6 statements._order)], "history": [[version, the Attribution fields of the version's commit or null] of
every version, oldest first], "items": [[id, kind, subject, value, qualifiers, evidence, reason, status,
supersedes] of each stored statement, in commit order, every value in its JSON form (fix round 1: rc6 reads every
field protoBaseST writes), "notes": {cell: {note name: value}} of every entity __semanticNotes holds, as rc6's
entity_notes reads it}. Exit 0 when the space opened; 1 otherwise.
"""
from __future__ import annotations

import json
import os
import sys


def _plain(value):
    """value as JSON: a map or a sequence (a List, a tuple) by its members, a Decimal or a date as its str."""
    from collections.abc import Mapping
    if value is None or isinstance(value, (bool, int, str)):
        return value
    if isinstance(value, Mapping):
        return {str(k): _plain(v) for k, v in value.items()}
    if hasattr(value, "items") and callable(value.items) and not isinstance(value, (list, tuple)):
        try:
            return {str(k): _plain(v) for k, v in value.items()}
        except TypeError:
            pass
    if isinstance(value, (list, tuple)) or hasattr(value, "__iter__"):
        return [_plain(v) for v in value]
    return str(value)


def main(argv: list) -> int:
    if len(argv) != 1 or not os.path.isfile(os.path.join(argv[0], "space.root")):
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 1
    from proto_db import FileStorage, ObjectSpace
    from proto_db.semantic.statements import _order, statement_items
    space = ObjectSpace(FileStorage(argv[0]))
    try:
        for name in sorted(space.list_databases()):
            db = space.open_database(name)
            history = list(reversed(db.history()))
            snapshot = db.snapshot_at(history[-1])
            items = sorted(statement_items(snapshot.get_root_object("__semanticStatements")), key=_order)
            stamps = [[i["id"], i["transaction"], i["sequence"], i.get("attribution"), i["status"], i.get("supersedes")]
                      for i in items]
            fields = [[i["id"], i["kind"], i["subject"], _plain(i.get("value")), _plain(i.get("qualifiers")),
                       _plain(i.get("evidence")), i.get("reason"), i["status"], i.get("supersedes")] for i in items]
            from proto_db.catalog.atoms import NOTES_ROOT, entity_notes, notes_value
            table = notes_value(snapshot.get_root_object(NOTES_ROOT))
            notes = {} if table is None else {cell: {k: _plain(v) for k, v in entity_notes(table, cell).items()}
                                              for cell in table.keys()}
            versions = []
            for entry in history:
                record = db.snapshot_at(entry).attribution
                versions.append([entry.version, None if record is None else dict(record)])
            print(json.dumps({"database": name, "version": history[-1].version, "statements": stamps,
                              "history": versions, "items": fields, "notes": notes}, sort_keys=True, default=str))
    finally:
        space.close()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
