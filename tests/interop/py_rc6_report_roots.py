"""The report roots and the verified queries of a space, as proto_db v2.0.0rc6 reads them (plan phase 5, Task 12).

Usage: python py_rc6_report_roots.py SPACE
       python py_rc6_report_roots.py --own-order

Run with the rc6 venv's Python ($PY_RC6), PYTHONPATH holding PYTHONPATH_RC6 (env_rc6.sh) and the directory of each
module the space lists (the tutorial's erp_model and erp_rules, by their bare names). SPACE is only read.

SPACE: prints one JSON line per database of SPACE (sorted by name): {"database": name, "history": [{"version",
"commit_report": SemanticSession.commit_report(), "reports": reports(), "write_reports": write_reports()} of every
version, oldest first], "verified": [[id, the keys of the stored value in the order rc6 reads them, the keys of its
'parameters' in that order] of each stored verified_query statement, in commit order]}.

--own-order: rc6 writes, in a memory space with erp_model installed, the verified_query proposal
tests/unit/rules_reports_to_py.st writes, whose value is {"tree", "question", "parameters": {"zeta", "alpha"}} (keys given out of code-point order) and prints the key orders it
reads back, as above: the order rc6's own write stores (its FrozenDict keeps insertion order). Exit 0 when the space
opened; 1 otherwise."""
from __future__ import annotations

import json
import os
import sys


def _plain(value):
    from collections.abc import Mapping
    if value is None or isinstance(value, (bool, int, str)):
        return value
    if isinstance(value, Mapping):
        return {str(k): _plain(v) for k, v in value.items()}
    if isinstance(value, (list, tuple)):
        return [_plain(v) for v in value]
    return str(value)


def _orders(snapshot) -> list:
    from proto_db.semantic.statements import _order, statement_items
    items = sorted(statement_items(snapshot.get_root_object("__semanticStatements")), key=_order)
    return [[i["id"], list(i["value"].keys()), list(i["value"].get("parameters", {}).keys())]
            for i in items if i["kind"] == "verified_query"]


VALUE = {"tree": {"from": ["extent", "erp.Opportunity"],
                  "where": ["and", [">", ["attr", "amount"], ["param", "zeta"]],
                            ["==", ["attr", "title"], ["param", "alpha"]]],
                  "aggregate": ["count"]},
         "question": "How many opportunities of a title are above an amount?",
         "parameters": {"zeta": "decimal", "alpha": "str"}}


def own_order() -> int:
    from proto_db import MemoryStorage, ObjectSpace
    from proto_db.semantic import semantic
    space = ObjectSpace(MemoryStorage())
    try:
        db = space.new_database("erp")
        db.run(lambda tr: tr.install_module("erp_model"))
        db.run(lambda tr: semantic(tr).propose("verified_query", "erp.Opportunity", VALUE),
               attribution={"agent": "ann"})
        print(json.dumps({"verified": [row[1:] for row in _orders(db.snapshot_at(db.history()[0]))]}))
    finally:
        space.close()
    return 0


def main(argv: list) -> int:
    if argv == ["--own-order"]:
        return own_order()
    if len(argv) != 1 or not os.path.isfile(os.path.join(argv[0], "space.root")):
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 1
    from proto_db import FileStorage, ObjectSpace
    from proto_db.semantic import semantic
    space = ObjectSpace(FileStorage(argv[0]))
    try:
        for name in sorted(space.list_databases()):
            db = space.open_database(name)
            history = []
            for entry in reversed(db.history()):
                session = semantic(db.snapshot_at(entry))
                history.append({"version": entry.version, "commit_report": _plain(session.commit_report()),
                                "reports": _plain(session.reports()), "write_reports": _plain(session.write_reports())})
            print(json.dumps({"database": name, "history": history,
                              "verified": _orders(db.snapshot_at(db.history()[0]))}, sort_keys=True))
    finally:
        space.close()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
