"""rc6's answers to the queries chapters M5 and M6 rely on, over the ERP database (plan phase 3, Task 14a).

Usage: PROTOBASE_REPO=<proto_db checkout at v2.0.0rc6> python3 py_rc6_query_erp.py SPACE OUTJSONL

SPACE is the space examples/model/build_erp.py wrote. Opened with build_erp.py's module mapping, rc6 runs each query
of QUERIES on a snapshot of the database's last version (Database.snapshot_at of its current root), in a session
opened at the query's valid_at when it has one, and writes one line per query to OUTJSONL:
``{"label", "ref" (the base64 of the version's reference), "valid_at" (a session date, {"date": ISO text}, when
the query has one), "tree" (in the corpus recorder's typed forms, py_rc6_semantic_record.arg_form), "members",
"answer" (in its answer form) or "refusal" ({"class", "text"})}``. A tree names cells by the names this space gave
them: Ann's user cell (her login 'ann') and the gadget's product cell (its name 'gadget'), found by queries that are
not recorded. Every expected value of tests/unit/semantic_query_shape.st's ERP part comes from this output.
"""
from __future__ import annotations

import base64
import datetime
import json
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, os.pardir, os.pardir, "examples", "model"))

import build_erp  # noqa: E402  (checks that proto_db is rc6 at PROTOBASE_REPO and sets its import path)
import py_rc6_semantic_record as record  # noqa: E402
from proto_db import FileStorage, ObjectSpace  # noqa: E402
from proto_db.errors import ProtoDBError  # noqa: E402
from proto_db.semantic import semantic  # noqa: E402

OPEN = ["lead", "qualified", "proposal"]


def queries(ann: str, gadget: str) -> list:
    """(label, valid_at or None, tree, members): the queries of M5 examples 1 and 3 and its exercises, and of M6's
    valid-time section."""
    deals = ["via", ["cell", ann], "opportunities"]
    close = ["attr", "expected_close"]
    agreements = ["via", ["cell", gadget], "agreements"]
    out = [
        ("Ann's open deals by amount", None,
         {"from": deals, "where": ["in", ["attr", "stage"], ["const", OPEN]],
          "order_by": [[["attr", "amount"], "desc"]], "select": ["title", "amount"]}, False),
        ("the two largest deals, by number", None,
         {"from": ["extent", "erp.Opportunity"], "order_by": [[["attr", "amount"], "desc"]], "limit": 2,
          "select": ["number"]}, False),
        ("Ann's deals whose close is unknown", None,
         {"from": deals, "where": ["is_unknown", close], "select": ["number"]}, False),
        ("Ann's deals whose close has no value", None,
         {"from": deals, "where": ["has_no_value", close], "select": ["number"]}, False),
        ("Ann's deals whose close is missing", None,
         {"from": deals, "where": ["is_missing", close], "select": ["number"]}, False),
        ("orders after a date constant", None,
         {"from": ["extent", "erp.SalesOrder"], "where": [">", ["attr", "date"], ["const", datetime.date(2026, 2, 1)]],
          "select": ["number"]}, False),
        ("the order lines' extent (a relationship without identity)", None,
         {"from": ["extent", "erp.OrderLine"]}, True),
        ("the price agreements' extent (an identified relationship)", None,
         {"from": ["extent", "erp.PriceAgreement"], "select": ["price"]}, True),
        ("the gadget's agreements without a date", None, {"from": agreements, "select": ["price"]}, False),
    ]
    for day in (datetime.date(2026, 3, 15), datetime.date(2026, 6, 30), datetime.date(2026, 7, 1),
                datetime.date(2026, 9, 1)):
        out.append((f"the gadget's agreements at {day.isoformat()}", day, {"from": agreements, "select": ["price"]},
                    False))
    return out


def main(space_dir: str, out: str, make=None) -> int:
    """Record the queries make(one) gives (QUERIES by default), one(type name, attribute, value) answering the cell
    of the one entity of the type whose attribute is value (py_rc6_query_aggregate.py gives its own)."""
    if make is None:
        def make(one):
            return queries(one("erp.User", "login", "ann"), one("erp.Product", "name", "gadget"))
    space = ObjectSpace(FileStorage(space_dir), modules_mapping=build_erp.MAPPING)
    try:
        db = space.open_database(build_erp.DATABASE)
        tr = db.new_transaction()
        ref = tr.snapshot_ref
        tr.abort()
        snapshot = db.snapshot_at(ref)
        finder = semantic(snapshot)

        def one(type_name, name, value):
            found = finder.query({"from": ["extent", type_name], "where": ["==", ["attr", name], ["const", value]]},
                                 members=True)["members"]
            if len(found) != 1:
                raise SystemExit(f"build_erp's database holds {len(found)} {type_name} whose {name} is {value!r}")
            return found[0].entity.name
        lines = []
        for label, day, tree, members in make(one):
            session = semantic(db.snapshot_at(ref), valid_at=day) if day is not None else semantic(db.snapshot_at(ref))
            line = {"label": label, "ref": base64.b64encode(ref).decode("ascii")}
            if day is not None:
                line["valid_at"] = {"date": day.isoformat()}
            line["tree"] = record.arg_form(tree)
            line["members"] = members
            try:
                line["answer"] = record.answer_form(session.query(tree, members=members))
            except ProtoDBError as e:
                line["refusal"] = {"class": type(e).__name__, "text": str(e)}
            lines.append(json.dumps(line, ensure_ascii=False))
    finally:
        space.close()
    with open(out, "w", encoding="utf-8") as f:
        f.write("".join(line + "\n" for line in lines))
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2]))
