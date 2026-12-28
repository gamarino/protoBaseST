"""What a fresh proto_db v2.0.0rc6 process, with no code for them, reads of the data types a space stores (plan phase
5, Task 14; decision D110: a data type has no class in any process, rc6 builds one from the catalog).

Usage: python py_rc6_data_type_read.py SPACE DATABASE (TYPE:FIELD[,FIELD...] | @CELL)...

Run with the rc6 venv's Python ($PY_RC6), PYTHONPATH holding PYTHONPATH_RC6 (env_rc6.sh) and the code modules the
database lists (a data type's own code is never imported: there is none). SPACE is only read.

Prints one JSON line: {"rows": {TYPE: the rows of the query {"from": ["extent", TYPE], "select": FIELDS} as JSON
texts (sort_keys), sorted}, "describe": {TYPE: {"supertypes", "provenance" (statement ids written '<stmt>'),
"meaning"} of SemanticSession.describe}, "types": {CELL: the type name of the record the cell holds
(type(record).__type_name__, the class rc6 built for it)}}. Exit 0 when the space opened and every read ran; 1
otherwise.
"""
from __future__ import annotations

import json
import os
import re
import sys


def _plain(value):
    """value as JSON: None, bool, int and str as they are, a sequence by its members, anything else as its str."""
    if value is None or isinstance(value, (bool, int, str)):
        return value
    if isinstance(value, (list, tuple)):
        return [_plain(v) for v in value]
    return str(value)


def main(argv: list) -> int:
    if len(argv) < 3 or not os.path.isfile(os.path.join(argv[0], "space.root")):
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 1
    from proto_db import FileStorage, ObjectSpace
    from proto_db.semantic import semantic
    from proto_db.values import MutableObject
    space = ObjectSpace(FileStorage(argv[0]))
    try:
        db = space.open_database(argv[1])
        session = semantic(db.snapshot_at(db.history()[0]))
        rows, types, described = {}, {}, {}
        for spec in argv[2:]:
            if spec.startswith("@"):
                types[spec[1:]] = type(session.get(MutableObject(spec[1:])).record).__type_name__
                continue
            type_name, _, fields = spec.partition(":")
            found = session.query({"from": ["extent", type_name], "select": fields.split(",")})["rows"]
            rows[type_name] = sorted(json.dumps({k: _plain(v) for k, v in row.items()}, sort_keys=True)
                                     for row in found)
            d = session.describe(type_name)
            described[type_name] = {
                "supertypes": list(d.get("supertypes", ())),
                "provenance": [re.sub(r"^stmt#[0-9a-f]{32}$", "<stmt>", p) for p in d.get("provenance", ())],
                "meaning": d.get("meaning")}
        print(json.dumps({"rows": rows, "types": types, "describe": described}, sort_keys=True))
    finally:
        space.close()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
